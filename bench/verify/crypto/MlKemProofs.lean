/-
  MlKemProofs: Hand-modelled proofs for Alien's pure FIPS 203 ML-KEM-768/1024 implementation
  (`lib/exp/crypto_mlkem_ntt.aln` and `lib/exp/crypto_mlkem.aln`), per `docs/ALIEN-CRYPTO-DESIGN.md` S4.2.
  This is not an extracted source bridge or a proof of compiled constant-time execution.
  Init-only Lean 4.36.0 (no Mathlib, no Lake, zero sorry, zero axiom, zero opaque, 100% `#print axioms`).

  What is proved:
  1. Alien 61-bit signed fixnum model (`fxWrap`, `fxAdd`, `fxSub`, `fxMul`, `fxShr`, `fxShl`, `fxAnd`,
     `fxOr`, `fxXor`) matching the compiler runtime.
  2. Field Z_q (`q = 3329`): primality of `3329` (both bounded-factor and full-divisor forms) and proof
     that `17` is a primitive 256th root of unity mod `3329` (`17^128 = -1 mod 3329`, `17^256 = 1 mod 3329`,
     and `17^k != 1 mod 3329` for all `0 < k < 256`).
  3. Modular reductions:
     - `mont-red` (`qinv = 62209`, `q * 62209 = 1 mod 2^16`): outputs `r in (-q, q)` with
       `r * 2^16 = a mod q` for all `|a| < q * 2^15`, with zero 61-bit fixnum overflow.
     - `barrett-red` (`v = 20159`, `>> 26`): exact congruence mod `q` and tight centered range
       `[-1664, 1664]` for all `|a| < 2^15` (including worst-case `invntt-pass1` layer-8 sums
       `8q = 26,632`), zero overflow.
     - `cadd-q`: maps `[-q, q)` into `[0, q)` branch-free with exact congruence mod `q`.
  4. All 128 NTT zetas & NTT/INTT invertibility + layer growth bounds:
     - Every one of Alien's 128 table entries equals `17^BitRev7(i) * 2^16 mod 3329` (centered in `[-1664, 1664]`).
     - Cooley-Tukey / Gentleman-Sande butterfly cancellation and all 127 zeta-pair inverse identities.
     - Full 7-layer NTT/INTT invertibility for both the per-layer reference model (`invnttPoly`) and
       Alien's shipped 3-pass fused `invntt-at` (`invnttFused`: `invntt-pass1`/`invntt-r8-body`,
       `invntt-pass2`/`invntt-r4`, `invntt-pass3`): `invnttFused(nttPoly(f)) = 2^16 * f mod q` and
       `montRed(invnttFused(nttPoly(f))) = f mod q` on `R_q = Z_q[X]/(X^256 + 1)`.
     - `basemul` computes exact multiplication in `Z_q[X]/(X^2 - gamma_p)` scaled by `2^-16 mod q`, with
       all 128 signed gammas `+-alienZeta(64 + p/2)` verified equal to `17^(2*BitRev7(p)+1) * 2^16 mod q`.
       This is componentwise algebra, not a proof that the NTT maps negacyclic multiplication to `basemul`.
     - Layer growth and overflow bounds: `ntt` (`ntt-pass1/2/3`) stays `< 7q < 2^15` through all seven layers
       before Barrett reduction; shipped fused `invntt-at` (`invnttFused`) stays within `(-2q, 2q)` / `(-4q, 4q)`
       at unreduced layers (Barrett inputs `< 8q = 26,632 < 2^15`, Montgomery inputs `< 1664 * 8q < q * 2^15`)
       and strictly in `(-q, q)` after each pass; shipped `basemul-acc-at` deferred-reduction paths
       (`bm-k3-{row,col}`, `bm-pairs-k{1,3,4}`) and per-step Barrett fallback (`bm-acc-term`) stay strictly in
       `(-q, q)` with zero overflow even for unchecked 12-bit decapsulation secret keys (`[0, 4095]`).
  5. Division-free Barrett `Compress_d` / `Decompress_d` (anti-KyberSlash):
     - Exact multiply-shift `(y * 330282857) >> 40 = y / 3329` for all `y < 346,086,168` (tight bound!).
     - Exact equivalence of Alien's fixnum `compress-d` / `decompress-d` with FIPS 203 for all `x < 3329`,
       `d in {1, 4, 5, 10, 11}`, zero fixnum overflow.
     - v4.1 circular-distance bound: `distQ (decompressD (compressD x d) d) x <= round(q / 2^(d+1))`
       for every `x in [0, 3328]` and `d in {1, 4, 5, 10, 11}`.
  6. FIPS 203 S7.2 encapsulation key modulus check, S7.3 lengths & `X25519MLKEM768` combiner:
     - Exact equivalence of Alien's fast-path `enc-d12` / `dec-d12` (whole-key composition `fxDecD12`) and
       generic bit-accumulator `enc-loop` / `dec-loop` for `d = 12` with `ByteEncode_12` / `ByteDecode_12`,
       round-trip, and `count-ge-q` exactness.
     - `ekValid ek k` accepts iff `len(ek) = 384*k + 32` and every 12-bit coefficient of `ek[0..384*k]` is `< 3329`,
       preserving arbitrary 32-byte trailing seed `rho`.
     - Parameter set lengths and decapsulation guards (with a supplied digest),
       `X25519MLKEM768` concatenation injectivity, and all-zero X25519 shared secret rejection.
  7. Constant-time FO implicit rejection (`diff-loop`, `ct-diff-mask`, `select-loop`, `ct-select-bytes`):
     - Exact 4-byte-word + 1-byte-tail models of `diff-loop` and `select-loop` (32-bit word accumulator).
     - `fxCtDiffMask a b = 0` iff `a = b`, else `-1`.
     - `fxSelectLoopW (fxCtDiffMask ct ct') kbar kprime = if ct = ct' then kprime else kbar`, branch-free.
-/

namespace MlKemProofs

/-! ## Section 1: Alien 61-bit Signed Fixnum Model & Basic Helpers -/

def Q : Int := 3329
def Q_NAT : Nat := 3329
def QINV : Int := 62209
def BARRETT_V : Int := 20159
def COMPRESS_M : Nat := 330282857
def F_INVNTT : Int := 1441
def R2_MOD_Q : Int := 1353

def fxWrap (x : Int) : Int := (x + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
def fxAdd (a b : Int) : Int := fxWrap (a + b)
def fxSub (a b : Int) : Int := fxWrap (a - b)
def fxMul (a b : Int) : Int := fxWrap (a * b)
def fxShr (a : Int) (n : Nat) : Int := a / (2 ^ n : Int)
def fxShl (a : Int) (n : Nat) : Int := fxWrap (a * (2 ^ n : Int))
def toU (a : Int) : Nat := (a % 2 ^ 61).toNat
def fromU (u : Nat) : Int := fxWrap (u : Int)
def fxAnd (a b : Int) : Int := fromU (toU a &&& toU b)
def fxOr (a b : Int) : Int := fromU (toU a ||| toU b)
def fxXor (a b : Int) : Int := fromU (toU a ^^^ toU b)

theorem fxWrap_of_range (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    fxWrap x = x := by
  unfold fxWrap; omega

theorem fxWrap_emod (x : Int) : fxWrap x % 2 ^ 61 = x % 2 ^ 61 := by
  unfold fxWrap; omega

theorem fxAdd_eq (a b : Int) (h1 : -(2 ^ 60 : Int) ≤ a + b) (h2 : a + b < 2 ^ 60) :
    fxAdd a b = a + b := by
  unfold fxAdd; exact fxWrap_of_range _ h1 h2

theorem fxSub_eq (a b : Int) (h1 : -(2 ^ 60 : Int) ≤ a - b) (h2 : a - b < 2 ^ 60) :
    fxSub a b = a - b := by
  unfold fxSub; exact fxWrap_of_range _ h1 h2

theorem fxMul_eq (a b : Int) (h1 : -(2 ^ 60 : Int) ≤ a * b) (h2 : a * b < 2 ^ 60) :
    fxMul a b = a * b := by
  unfold fxMul; exact fxWrap_of_range _ h1 h2

theorem fxShl_eq (a : Int) (n : Nat) (h1 : -(2 ^ 60 : Int) ≤ a * (2 ^ n : Int))
    (h2 : a * (2 ^ n : Int) < 2 ^ 60) :
    fxShl a n = a * (2 ^ n : Int) := by
  unfold fxShl; exact fxWrap_of_range _ h1 h2

theorem toU_nat (a : Nat) (h : a < 2 ^ 61) : toU (a : Int) = a := by
  unfold toU; omega

theorem fromU_small (u : Nat) (h : u < 2 ^ 60) : fromU u = (u : Int) := by
  unfold fromU; exact fxWrap_of_range (u : Int) (by omega) (by omega)

theorem toU_neg1 : toU (-1 : Int) = 2 ^ 61 - 1 := by
  unfold toU; decide

theorem fxAnd_zero_left (b : Int) : fxAnd 0 b = 0 := by
  unfold fxAnd toU fromU fxWrap; simp

theorem fxAnd_neg1_small (b : Nat) (hb : b < 2 ^ 60) : fxAnd (-1) (b : Int) = (b : Int) := by
  unfold fxAnd
  rw [toU_neg1, toU_nat b (by omega), Nat.and_comm, Nat.and_two_pow_sub_one_eq_mod,
      Nat.mod_eq_of_lt (by omega)]
  exact fromU_small b hb

theorem fxXor_nat_small (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    fxXor (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  unfold fxXor
  rw [toU_nat a (by omega), toU_nat b (by omega)]
  have hlt : a ^^^ b < 2 ^ 60 := Nat.xor_lt_two_pow ha hb
  exact fromU_small _ hlt

theorem fxOr_nat_small (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    fxOr (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  unfold fxOr
  rw [toU_nat a (by omega), toU_nat b (by omega)]
  have hlt : a ||| b < 2 ^ 60 := Nat.or_lt_two_pow ha hb
  exact fromU_small _ hlt

theorem fxAnd_mask_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k ≤ 60) :
    fxAnd (a : Int) ((2 ^ k - 1 : Nat) : Int) = ((a % 2 ^ k : Nat) : Int) := by
  have hp : 2 ^ k ≤ 2 ^ 60 := Nat.pow_le_pow_right (by decide) hk
  have hp0 : 0 < 2 ^ k := Nat.two_pow_pos k
  unfold fxAnd
  rw [toU_nat a (by omega), toU_nat (2 ^ k - 1) (by omega), Nat.and_two_pow_sub_one_eq_mod]
  exact fromU_small _ (Nat.lt_of_lt_of_le (Nat.mod_lt a hp0) hp)

theorem fxAnd_65535 (x : Int) : fxAnd x 65535 = x % 65536 := by
  unfold fxAnd
  rw [show toU 65535 = 2 ^ 16 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod]
  have hlt : toU x % 2 ^ 16 < 2 ^ 16 := Nat.mod_lt _ (by decide)
  rw [fromU_small _ (by omega)]
  unfold toU
  omega

/-- Structurally-recursive binary tree range checker over `[lo, lo + 2^level)` (depth `level <= 8`,
    kernel-reducible in `decide` with zero `maxRecDepth` issues). -/
def checkTree (p : Nat → Bool) (lo : Nat) : Nat → Bool
  | 0 => p lo
  | l + 1 => checkTree p lo l && checkTree p (lo + 2 ^ l) l

theorem checkTree_spec (p : Nat → Bool) (lo level : Nat) (h : checkTree p lo level = true) :
    ∀ k, lo ≤ k → k < lo + 2 ^ level → p k = true := by
  induction level generalizing lo with
  | zero =>
    intro k h1 h2
    have heq : k = lo := by omega
    subst heq; simpa [checkTree] using h
  | succ l ih =>
    intro k h1 h2
    simp only [checkTree, Bool.and_eq_true] at h
    have hpow : 2 ^ (l + 1) = 2 ^ l + 2 ^ l := by rw [Nat.pow_succ]; omega
    by_cases hlt : k < lo + 2 ^ l
    · exact ih lo h.1 k h1 hlt
    · exact ih (lo + 2 ^ l) h.2 k (by omega) (by omega)

/-- Structurally-recursive binary modular exponentiation (`fuel` = bit-width, kernel-reducible in `decide`). -/
def powModAux (a : Nat) : Nat → Nat → Nat → Nat
  | _, 0, m => 1 % m
  | 0, _, m => 1 % m
  | fuel + 1, k, m =>
    let h := powModAux a fuel (k / 2) m
    let sq := (h * h) % m
    if k % 2 = 0 then sq else (a * sq) % m

def powMod (a k m : Nat) : Nat := powModAux a 10 k m

private theorem powModAux_eq (a fuel k m : Nat) (hk : k < 2 ^ fuel) :
    powModAux a fuel k m = a ^ k % m := by
  induction fuel generalizing k with
  | zero =>
    have hk0 : k = 0 := by omega
    subst hk0; simp [powModAux]
  | succ fuel ih =>
    cases k with
    | zero => simp [powModAux]
    | succ k' =>
      simp only [powModAux]
      have hhalf : (k' + 1) / 2 < 2 ^ fuel := by
        rw [Nat.pow_succ] at hk; omega
      rw [ih ((k' + 1) / 2) hhalf]
      have hsq : (a ^ ((k' + 1) / 2) % m * (a ^ ((k' + 1) / 2) % m)) % m =
          a ^ (2 * ((k' + 1) / 2)) % m := by
        rw [← Nat.mul_mod, ← Nat.pow_add, show (k' + 1) / 2 + (k' + 1) / 2 = 2 * ((k' + 1) / 2) by omega]
      rw [hsq]
      by_cases hev : (k' + 1) % 2 = 0
      · simp only [hev, ↓reduceIte]
        have : 2 * ((k' + 1) / 2) = k' + 1 := by omega
        rw [this]
      · simp only [hev, ↓reduceIte]
        rw [Nat.mul_mod, Nat.mod_mod, ← Nat.mul_mod, ← Nat.pow_succ']
        have : (2 * ((k' + 1) / 2)).succ = k' + 1 := by omega
        rw [this]

theorem powMod_eq (a k m : Nat) (hk : k < 1024) : powMod a k m = a ^ k % m :=
  powModAux_eq a 10 k m hk

/-! ## Section 2: Field Z_q (q = 3329 prime) & Primitive 256th Root of Unity (17) -/

/-- Bounded-factor primality predicate on `Nat`. -/
def IsPrime (n : Nat) : Prop :=
  n ≥ 2 ∧ ∀ d : Nat, 2 ≤ d → d * d ≤ n → n % d ≠ 0

theorem q_prime_bounded : IsPrime 3329 := by
  refine ⟨by decide, fun d hd hsq => ?_⟩
  have hlt : d < 64 := by
    by_cases hge : 64 ≤ d
    · have : 64 * 64 ≤ d * d := Nat.mul_le_mul hge hge
      omega
    · omega
  have hcheck : checkTree (fun x => decide (x < 2 ∨ 3329 % x ≠ 0)) 0 6 = true := by decide
  have h := checkTree_spec _ 0 6 hcheck d (Nat.zero_le d) (by omega)
  simp only [decide_eq_true_eq] at h
  rcases h with h1 | h2
  · omega
  · exact h2

/-- Full-divisor primality: the only natural divisors of `3329` are `1` and `3329`. -/
theorem q_prime_divisors (d : Nat) (hd : d ∣ 3329) : d = 1 ∨ d = 3329 := by
  rcases hd with ⟨k, hk⟩
  by_cases h1 : d = 0
  · subst h1; simp at hk
  by_cases h2 : d = 1
  · exact Or.inl h2
  by_cases h3 : d = 3329
  · exact Or.inr h3
  exfalso
  have hd2 : 2 ≤ d := by omega
  have hk2 : 2 ≤ k := by
    by_cases hk0 : k = 0
    · subst hk0; simp at hk
    by_cases hk1 : k = 1
    · subst hk1; simp at hk; omega
    omega
  by_cases hle : d ≤ k
  · have hsq : d * d ≤ 3329 := by
      calc d * d ≤ d * k := Nat.mul_le_mul_left d hle
        _ = 3329 := hk.symm
    have hmod : 3329 % d = 0 := by rw [hk]; exact Nat.mul_mod_right d k
    exact q_prime_bounded.2 d hd2 hsq hmod
  · have hsq : k * k ≤ 3329 := by
      calc k * k ≤ d * k := Nat.mul_le_mul_right k (by omega)
        _ = 3329 := hk.symm
    have hmod : 3329 % k = 0 := by rw [hk]; exact Nat.mul_mod_left d k
    exact q_prime_bounded.2 k hk2 hsq hmod

theorem zeta_pow_128 : powMod 17 128 3329 = 3328 := by decide

theorem zeta_pow_128_eq_neg1 : ((17 ^ 128 : Nat) : Int) % 3329 = (-1 : Int) % 3329 := by
  have h := zeta_pow_128
  rw [powMod_eq 17 128 3329 (by decide)] at h
  omega

theorem zeta_pow_256 : 17 ^ 256 % 3329 = 1 := by
  rw [← powMod_eq 17 256 3329 (by decide)]; decide

/-- `17` is a primitive 256th root of unity modulo `3329`. -/
theorem zeta_primitive_256 :
    17 ^ 128 % 3329 = 3328 ∧ 17 ^ 256 % 3329 = 1 ∧
    ∀ k : Nat, 0 < k → k < 256 → 17 ^ k % 3329 ≠ 1 := by
  refine ⟨by rw [← powMod_eq 17 128 3329 (by decide)]; exact zeta_pow_128, zeta_pow_256, fun k hk1 hk2 => ?_⟩
  rw [← powMod_eq 17 k 3329 (by omega)]
  have hcheck : checkTree (fun x => decide (x = 0 ∨ powMod 17 x 3329 ≠ 1)) 0 8 = true := by decide
  have h := checkTree_spec _ 0 8 hcheck k (Nat.zero_le k) (by omega)
  simp only [decide_eq_true_eq] at h
  rcases h with h0 | hne
  · omega
  · exact hne

/-! ## Section 3: Montgomery Reduction, Barrett Reduction, and `cadd-q` -/

theorem q_mul_qinv_mod : (Q * QINV) % 65536 = 1 := by decide

/-- Exact Alien fixnum model of `(mont-red a)` from `lib/exp/crypto_mlkem_ntt.aln`. -/
def fxMontRed (a : Int) : Int :=
  let mt := fxSub (fxXor (fxAnd (fxMul a QINV) 65535) 32768) 32768
  fxShr (fxSub a (fxMul mt Q)) 16

/-- Mathematical Montgomery reduction (exact integer arithmetic). -/
def montRed (a : Int) : Int :=
  let u := (a * QINV) % 65536
  let mt := if u < 32768 then u else u - 65536
  (a - mt * Q) / 65536

private theorem xor_32768_of_lt (u : Nat) (hu : u < 32768) : u ^^^ 32768 = u + 32768 := by
  have h1 : u ^^^ 2 ^ 15 = u + 2 ^ 15 := by
    apply Nat.eq_of_testBit_eq
    intro i
    rw [Nat.testBit_xor, Nat.testBit_two_pow]
    by_cases hi : i < 15
    · have hne : decide (15 = i) = false := by simp; omega
      rw [hne, Bool.xor_false]
      have htb : (u + 2 ^ 15).testBit i = u.testBit i := by
        simp only [Nat.testBit, Nat.shiftRight_eq_div_pow]
        have hd : 2 ^ (i + 1) ∣ 2 ^ 15 := Nat.pow_dvd_pow 2 (by omega)
        rcases hd with ⟨d, hd2⟩
        have h15 : 2 ^ 15 = 2 ^ i * (2 * d) := by
          rw [hd2, Nat.pow_succ, Nat.mul_assoc]
        rw [h15, Nat.add_mul_div_left _ _ (Nat.two_pow_pos i)]
        have hmod : (u / 2 ^ i + 2 * d) % 2 = u / 2 ^ i % 2 := by omega
        simp [hmod]
      exact htb.symm
    · by_cases heq : i = 15
      · subst heq
        simp only [Nat.testBit, Nat.shiftRight_eq_div_pow]
        have hu0 : u / 2 ^ 15 = 0 := Nat.div_eq_of_lt hu
        have hu1 : (u + 2 ^ 15) / 2 ^ 15 = 1 := by omega
        rw [hu0, hu1]; decide
      · have hne : decide (15 = i) = false := by simp; omega
        rw [hne, Bool.xor_false]
        have hp : 2 ^ 16 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega)
        simp only [Nat.testBit, Nat.shiftRight_eq_div_pow]
        have hu0 : u / 2 ^ i = 0 := Nat.div_eq_of_lt (by omega)
        have hu1 : (u + 2 ^ 15) / 2 ^ i = 0 := Nat.div_eq_of_lt (by omega)
        rw [hu0, hu1]
  exact h1

theorem xor_32768_sub_32768 (u : Nat) (hu : u < 65536) :
    fxSub (fxXor (u : Int) ((32768 : Nat) : Int)) 32768 =
      if (u : Int) < 32768 then (u : Int) else (u : Int) - 65536 := by
  rw [fxXor_nat_small u 32768 (by omega) (by omega)]
  by_cases hlt : u < 32768
  · rw [xor_32768_of_lt u hlt]
    have hltI : (u : Int) < 32768 := by omega
    have hif : (if (u : Int) < 32768 then (u : Int) else (u : Int) - 65536) = (u : Int) := by
      simp only [hltI, ↓reduceIte]
    rw [hif, fxSub_eq ((u + 32768 : Nat) : Int) 32768 (by omega) (by omega)]
    omega
  · have hr : u - 32768 < 32768 := by omega
    have hxor : u ^^^ 32768 = u - 32768 := by
      have heq : u = (u - 32768) + 32768 := by omega
      conv => lhs; rw [heq, ← xor_32768_of_lt (u - 32768) hr, Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]
    rw [hxor]
    have hltI : ¬ ((u : Int) < 32768) := by omega
    have hif : (if (u : Int) < 32768 then (u : Int) else (u : Int) - 65536) = (u : Int) - 65536 := by
      simp only [hltI, ↓reduceIte]
    rw [hif, fxSub_eq ((u - 32768 : Nat) : Int) 32768 (by omega) (by omega)]
    omega

/-- Zero 61-bit fixnum overflow: `fxMontRed` equals `montRed` for all `|a| < q * 2^15`. -/
theorem fxMontRed_eq (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    fxMontRed a = montRed a := by
  unfold fxMontRed montRed Q QINV at *
  dsimp only
  rw [fxMul_eq a 62209 (by omega) (by omega)]
  rw [fxAnd_65535 (a * 62209)]
  let u := (a * 62209) % 65536
  have hu0 : 0 ≤ u := Int.emod_nonneg _ (by decide)
  have hu1 : u < 65536 := Int.emod_lt_of_pos _ (by decide)
  have hnat : u = (u.toNat : Int) := by omega
  have hxor : fxSub (fxXor u 32768) 32768 = if u < 32768 then u else u - 65536 := by
    have h := xor_32768_sub_32768 u.toNat (by omega)
    rw [← hnat] at h
    exact h
  change fxShr (fxSub a (fxMul (fxSub (fxXor u 32768) 32768) 3329)) 16 =
    (a - (if u < 32768 then u else u - 65536) * 3329) / 65536
  rw [hxor]
  let mt := if u < 32768 then u else u - 65536
  have hmt : -32768 ≤ mt ∧ mt ≤ 32767 := by
    dsimp [mt]; split <;> omega
  change fxShr (fxSub a (fxMul mt 3329)) 16 = (a - mt * 3329) / 65536
  rw [fxMul_eq mt 3329 (by omega) (by omega)]
  rw [fxSub_eq a (mt * 3329) (by omega) (by omega)]
  rfl

/-- `montRed a` divides `a - mt * q` exactly by `65536`. -/
theorem montRed_exact_div (a : Int) :
    let u := (a * QINV) % 65536
    let mt := if u < 32768 then u else u - 65536
    (a - mt * Q) % 65536 = 0 := by
  dsimp only [Q, QINV]
  let u := (a * 62209) % 65536
  change (a - (if u < 32768 then u else u - 65536) * 3329) % 65536 = 0
  have h1 : (a - u * 3329) % 65536 = 0 := by
    have hmul : (u * 3329) % 65536 = ((a * 62209) * 3329) % 65536 := by
      dsimp [u]; rw [Int.mul_emod, Int.emod_emod, ← Int.mul_emod]
    have hkey : (a * 62209) * 3329 = a + a * (3160 * 65536) := by omega
    omega
  split
  · exact h1
  · have : a - (u - 65536) * 3329 = (a - u * 3329) + 3329 * 65536 := by omega
    omega

/-- `montRed a * 2^16 = a (mod q)` for every integer `a`. -/
theorem montRed_cong (a : Int) : (montRed a * 65536) % Q = a % Q := by
  have hdiv := montRed_exact_div a
  unfold montRed
  dsimp only at hdiv ⊢
  have hmul : (a - (if a * QINV % 65536 < 32768 then a * QINV % 65536 else a * QINV % 65536 - 65536) * Q) /
      65536 * 65536 =
      a - (if a * QINV % 65536 < 32768 then a * QINV % 65536 else a * QINV % 65536 - 65536) * Q := by
    omega
  rw [hmul]
  unfold Q; omega

/-- Tight range bound: `montRed a in (-q, q)` for all `|a| < q * 2^15`. -/
theorem montRed_bounds (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    -Q < montRed a ∧ montRed a < Q := by
  unfold montRed Q QINV at *
  dsimp only
  have hu0 : 0 ≤ (a * 62209) % 65536 := Int.emod_nonneg _ (by decide)
  have hu1 : (a * 62209) % 65536 < 65536 := Int.emod_lt_of_pos _ (by decide)
  split <;> omega

/-- Tighter Montgomery bound for all forward twiddle and base-multiply products. -/
private theorem montRed_small (a : Int) (hlo : -(1664 * (7 * Q)) ≤ a) (hhi : a ≤ 1664 * (7 * Q)) :
    -2300 < montRed a ∧ montRed a < 2300 := by
  unfold montRed Q QINV at *
  dsimp only
  have hu0 : 0 ≤ (a * 62209) % 65536 := Int.emod_nonneg _ (by decide)
  have hu1 : (a * 62209) % 65536 < 65536 := Int.emod_lt_of_pos _ (by decide)
  split <;> omega

/-- Combined specification for Alien's `fxMontRed` on `|a| < q * 2^15`. -/
theorem fxMontRed_spec (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    -Q < fxMontRed a ∧ fxMontRed a < Q ∧ (fxMontRed a * 65536) % Q = a % Q := by
  rw [fxMontRed_eq a hlo hhi]
  have hb := montRed_bounds a hlo hhi
  exact ⟨hb.1, hb.2, montRed_cong a⟩

/-- Exact Alien fixnum model of `(fqmul a b)`. -/
def fxFqmul (a b : Int) : Int := fxMontRed (fxMul a b)

theorem fxFqmul_spec (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768) :
    -Q < fxFqmul a b ∧ fxFqmul a b < Q ∧ (fxFqmul a b * 65536) % Q = (a * b) % Q := by
  unfold fxFqmul
  rw [fxMul_eq a b (by unfold Q at hlo; omega) (by unfold Q at hhi; omega)]
  exact fxMontRed_spec (a * b) hlo hhi

/-- Exact Alien fixnum model of `(barrett-red a)` from `lib/exp/crypto_mlkem_ntt.aln`. -/
def fxBarrettRed (a : Int) : Int :=
  let bt := fxShr (fxAdd (fxMul a BARRETT_V) 33554432) 26
  fxSub a (fxMul bt Q)

/-- Mathematical Barrett reduction. -/
def barrettRed (a : Int) : Int :=
  let bt := (a * BARRETT_V + 33554432) / 67108864
  a - bt * Q

/-- Zero 61-bit fixnum overflow: `fxBarrettRed` equals `barrettRed` for all `|a| < 2^15`. -/
theorem fxBarrettRed_eq (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    fxBarrettRed a = barrettRed a := by
  unfold fxBarrettRed barrettRed BARRETT_V Q fxShr
  dsimp only
  rw [fxMul_eq a 20159 (by omega) (by omega)]
  rw [fxAdd_eq (a * 20159) 33554432 (by omega) (by omega)]
  let bt := (a * 20159 + 33554432) / 67108864
  have hbt : -11 ≤ bt ∧ bt ≤ 11 := by omega
  change fxSub a (fxMul bt 3329) = a - bt * 3329
  rw [fxMul_eq bt 3329 (by omega) (by omega)]
  rw [fxSub_eq a (bt * 3329) (by omega) (by omega)]

/-- Exact congruence `barrettRed a = a (mod q)` for all integers `a`. -/
theorem barrettRed_cong (a : Int) : barrettRed a % Q = a % Q := by
  unfold barrettRed BARRETT_V Q; dsimp only; omega

/-- Tight centered range: `barrettRed a in [-1664, 1664]` for all `|a| < 2^15`. -/
theorem barrettRed_bounds (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    -1664 ≤ barrettRed a ∧ barrettRed a ≤ 1664 := by
  unfold barrettRed BARRETT_V Q; dsimp only; omega

/-- Combined specification for `fxBarrettRed` covering `|a| < 2^15` (including worst-case `invntt-pass1` layer-8 sums `8q = 26,632`). -/
theorem fxBarrettRed_spec (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    -1664 ≤ fxBarrettRed a ∧ fxBarrettRed a ≤ 1664 ∧ fxBarrettRed a % Q = a % Q := by
  rw [fxBarrettRed_eq a hlo hhi]
  have hb := barrettRed_bounds a hlo hhi
  exact ⟨hb.1, hb.2, barrettRed_cong a⟩

theorem fxBarrettRed_bm_pairs_worst (a : Int) (hlo : -26632 ≤ a) (hhi : a ≤ 26632) :
    -1664 ≤ fxBarrettRed a ∧ fxBarrettRed a ≤ 1664 ∧ fxBarrettRed a % Q = a % Q :=
  fxBarrettRed_spec a (by omega) (by omega)

/-- Exact Alien fixnum model of `(cadd-q a)` from `lib/exp/crypto_mlkem_ntt.aln`. -/
def fxCaddQ (a : Int) : Int :=
  fxAdd a (fxAnd (fxShr a 60) Q)

/-- `fxCaddQ` maps `[-q, q)` into `[0, q)` branch-free with exact congruence `mod q`. -/
theorem fxCaddQ_spec (a : Int) (hlo : -Q ≤ a) (hhi : a < Q) :
    0 ≤ fxCaddQ a ∧ fxCaddQ a < Q ∧ fxCaddQ a % Q = a % Q ∧ fxCaddQ a = a % Q := by
  unfold fxCaddQ fxShr Q at *
  by_cases hneg : a < 0
  · have hshr : a / (2 ^ 60 : Int) = -1 := by omega
    have hand : fxAnd (-1) 3329 = 3329 := fxAnd_neg1_small 3329 (by omega)
    rw [hshr, hand, fxAdd_eq a 3329 (by omega) (by omega)]
    omega
  · have hshr : a / (2 ^ 60 : Int) = 0 := by omega
    rw [hshr, fxAnd_zero_left 3329, fxAdd_eq a 0 (by omega) (by omega)]
    omega

/-- `freeze` = `cadd-q (barrett-red a)` canonicalizes any `|a| < 2^15` into `[0, q)`. -/
theorem fxFreeze_spec (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    0 ≤ fxCaddQ (fxBarrettRed a) ∧ fxCaddQ (fxBarrettRed a) < Q ∧
    fxCaddQ (fxBarrettRed a) = a % Q := by
  have hb := fxBarrettRed_spec a hlo hhi
  have hc := fxCaddQ_spec (fxBarrettRed a) (by unfold Q at *; omega) (by unfold Q at *; omega)
  refine ⟨hc.1, hc.2.1, ?_⟩
  rw [hc.2.2.2, hb.2.2]

/-! ## Section 4: All 128 NTT Zetas, Butterfly Algebra, NTT/INTT Invertibility & Layer Bounds -/

/-- Reverse the low 7 bits of `i` (FIPS 203 `BitRev_7`). -/
def bitRev7 (i : Nat) : Nat :=
  ((i &&& 1) <<< 6) |||
  (((i >>> 1) &&& 1) <<< 5) |||
  (((i >>> 2) &&& 1) <<< 4) |||
  (((i >>> 3) &&& 1) <<< 3) |||
  (((i >>> 4) &&& 1) <<< 2) |||
  (((i >>> 5) &&& 1) <<< 1) |||
  ((i >>> 6) &&& 1)

/-- Centered representative modulo `q = 3329` in `[-1664, 1664]`. -/
def centeredModQ (x : Int) : Int :=
  let r := x % 3329
  if r > 1664 then r - 3329 else r

/-- Exact 128-entry zeta table from `lib/exp/crypto_mlkem_ntt.aln` (`zeta`), split into 4 chunks of 32
    for fast kernel reduction without hitting recursion depth limits. -/
def alienZetas0 : List Int :=
  [-1044, -758, -359, -1517, 1493, 1422, 287, 202, -171, 622, 1577, 182, 962, -1202, -1474, 1468,
   573, -1325, 264, 383, -829, 1458, -1602, -130, -681, 1017, 732, 608, -1542, 411, -205, -1571]

def alienZetas1 : List Int :=
  [1223, 652, -552, 1015, -1293, 1491, -282, -1544, 516, -8, -320, -666, -1618, -1162, 126, 1469,
   -853, -90, -271, 830, 107, -1421, -247, -951, -398, 961, -1508, -725, 448, -1065, 677, -1275]

def alienZetas2 : List Int :=
  [-1103, 430, 555, 843, -1251, 871, 1550, 105, 422, 587, 177, -235, -291, -460, 1574, 1653,
   -246, 778, 1159, -147, -777, 1483, -602, 1119, -1590, 644, -872, 349, 418, 329, -156, -75]

def alienZetas3 : List Int :=
  [817, 1097, 603, 610, 1322, -1285, -1465, 384, -1215, -136, 1218, -1335, -874, 220, -1187, -1659,
   -1185, -1530, -1278, 794, -1510, -854, -870, 478, -108, -308, 996, 991, 958, -1460, 1522, 1628]

def alienZetas : List Int := alienZetas0 ++ alienZetas1 ++ alienZetas2 ++ alienZetas3

def zetaAt (i : Nat) : Int :=
  if i < 32 then alienZetas0.getD i 0
  else if i < 64 then alienZetas1.getD (i - 32) 0
  else if i < 96 then alienZetas2.getD (i - 64) 0
  else alienZetas3.getD (i - 96) 0

theorem alienZetas_length : alienZetas.length = 128 := by
  unfold alienZetas
  simp only [List.length_append]
  decide

private theorem list_getD_append {α : Type} (xs ys : List α) (i : Nat) (d : α) :
    (xs ++ ys).getD i d = if i < xs.length then xs.getD i d else ys.getD (i - xs.length) d := by
  induction xs generalizing i with
  | nil => simp [List.getD]
  | cons x xs ih =>
    cases i with
    | zero => simp [List.getD]
    | succ i =>
      simp only [List.cons_append, List.getD_cons_succ, List.length_cons, Nat.add_lt_add_iff_right,
                 Nat.succ_sub_succ_eq_sub]
      exact ih i

theorem zetaAt_eq_alienZetas (i : Nat) : zetaAt i = alienZetas.getD i 0 := by
  unfold zetaAt alienZetas
  have h0 : alienZetas0.length = 32 := by decide
  have h1 : alienZetas1.length = 32 := by decide
  have h2 : alienZetas2.length = 32 := by decide
  rw [list_getD_append, list_getD_append, list_getD_append]
  simp only [List.length_append, h0, h1, h2]
  by_cases c1 : i < 32
  · have c2 : i < 64 := by omega
    have c3 : i < 96 := by omega
    simp [c1, c2, c3]
  · by_cases c2 : i < 64
    · have c1' : ¬ (i < 32) := c1
      have c3 : i < 96 := by omega
      simp [c1', c2, c3]
    · by_cases c3 : i < 96
      · have c1' : ¬ (i < 32) := c1
        have c2' : ¬ (i < 64) := c2
        simp [c1', c2', c3]
      · have c1' : ¬ (i < 32) := c1
        have c2' : ¬ (i < 64) := c2
        have c3' : ¬ (i < 96) := c3
        simp [c1', c2', c3']

/-- Every single one of Alien's 128 table entries equals `17^BitRev7(i) * 2^16 mod 3329` (centered). -/
theorem alienZetas_exact_all (i : Nat) (hi : i < 128) :
    zetaAt i = centeredModQ ((powMod 17 (bitRev7 i) 3329 : Int) * 65536) := by
  have hcheck : checkTree
      (fun k => decide (zetaAt k = centeredModQ ((powMod 17 (bitRev7 k) 3329 : Int) * 65536)))
      0 7 = true := by decide
  have h := checkTree_spec _ 0 7 hcheck i (Nat.zero_le i) (by omega)
  simp only [decide_eq_true_eq] at h
  exact h

/-- Every zeta entry lies in `[-1664, 1664]`. -/
theorem alienZetas_bounds_all (i : Nat) (hi : i < 128) :
    -1664 ≤ zetaAt i ∧ zetaAt i ≤ 1664 := by
  have hcheck : checkTree (fun k => decide (-1664 ≤ zetaAt k ∧ zetaAt k ≤ 1664)) 0 7 = true := by
    decide
  have h := checkTree_spec _ 0 7 hcheck i (Nat.zero_le i) (by omega)
  simp only [decide_eq_true_eq] at h
  exact h

theorem invntt_factor_spec : (F_INVNTT * 128) % Q = (65536 * 65536) % Q := by decide

/-- Pre-fused inverse-NTT scale constant `1397 = mont-red(1441 * -758)` used in `invntt-pass3`
    (`lib/exp/crypto_mlkem_ntt.aln`). -/
def F_INVNTT_Z1 : Int := 1397

/-- Exact equivalence and zero-overflow bound for `invntt-pass3`'s fused `1397` scale factor:
    `fxMontRed (1441 * zetaAt 1) = 1397`, and for any `|x| < 4q` (the layer-64 butterfly difference),
    `fxMontRed (1397 * x)` matches `montRed (1441 * montRed (zetaAt 1 * x))` mod `q` in `(-q, q)`. -/
theorem invntt_fused_scale_spec (x : Int) (hlo : -(4 * Q) < x) (hhi : x < 4 * Q) :
    fxMontRed (fxMul F_INVNTT (zetaAt 1)) = F_INVNTT_Z1 ∧
    fxMontRed (fxMul F_INVNTT_Z1 x) = montRed (F_INVNTT_Z1 * x) ∧
    montRed (F_INVNTT_Z1 * x) % Q = montRed (F_INVNTT * montRed (zetaAt 1 * x)) % Q ∧
    -Q < montRed (F_INVNTT_Z1 * x) ∧ montRed (F_INVNTT_Z1 * x) < Q := by
  have hconst : fxMontRed (fxMul F_INVNTT (zetaAt 1)) = F_INVNTT_Z1 := by decide
  have hm1 : montRed (F_INVNTT * zetaAt 1) = F_INVNTT_Z1 := by decide
  have hmul : fxMul F_INVNTT_Z1 x = F_INVNTT_Z1 * x :=
    fxMul_eq F_INVNTT_Z1 x (by unfold F_INVNTT_Z1 Q at *; omega) (by unfold F_INVNTT_Z1 Q at *; omega)
  have hprod : -(Q * 32768) < F_INVNTT_Z1 * x ∧ F_INVNTT_Z1 * x < Q * 32768 := by
    unfold F_INVNTT_Z1 Q at *; omega
  have hfx : fxMontRed (fxMul F_INVNTT_Z1 x) = montRed (F_INVNTT_Z1 * x) := by
    rw [hmul]
    exact fxMontRed_eq (F_INVNTT_Z1 * x) hprod.1 hprod.2
  have hbnd := montRed_bounds (F_INVNTT_Z1 * x) hprod.1 hprod.2
  have hcong : montRed (F_INVNTT_Z1 * x) % Q = montRed (F_INVNTT * montRed (zetaAt 1 * x)) % Q := by
    have h1 : (montRed (F_INVNTT_Z1 * x) * 65536) % Q = (F_INVNTT_Z1 * x) % Q :=
      montRed_cong (F_INVNTT_Z1 * x)
    have h2 : (F_INVNTT_Z1 * 65536) % Q = (F_INVNTT * zetaAt 1) % Q := by
      rw [← hm1]; exact montRed_cong (F_INVNTT * zetaAt 1)
    have h3 : (montRed (F_INVNTT * montRed (zetaAt 1 * x)) * 65536) % Q =
        (F_INVNTT * montRed (zetaAt 1 * x)) % Q :=
      montRed_cong (F_INVNTT * montRed (zetaAt 1 * x))
    have h4 : (montRed (zetaAt 1 * x) * 65536) % Q = (zetaAt 1 * x) % Q :=
      montRed_cong (zetaAt 1 * x)
    have hcancel : ∀ a b : Int, (a * 65536) % Q = (b * 65536) % Q → a % Q = b % Q := by
      intro a b hab
      have hinv : (65536 * 169 : Int) % 3329 = 1 := by decide
      unfold Q at *
      have h1' : ((a * 65536) * 169) % 3329 = ((b * 65536) * 169) % 3329 := by
        rw [Int.mul_emod, hab, ← Int.mul_emod]
      have h2' : ((a * 65536) * 169) % 3329 = a % 3329 := by
        rw [Int.mul_assoc, Int.mul_emod, hinv, Int.mul_one, Int.emod_emod]
      have h3' : ((b * 65536) * 169) % 3329 = b % 3329 := by
        rw [Int.mul_assoc, Int.mul_emod, hinv, Int.mul_one, Int.emod_emod]
      omega
    apply hcancel
    rw [h1, h3]
    apply hcancel
    calc ((F_INVNTT_Z1 * x) * 65536) % Q
        = ((F_INVNTT_Z1 * 65536) * x) % Q := by
            congr 1; rw [Int.mul_right_comm]
      _ = ((F_INVNTT * zetaAt 1) * x) % Q := by
            rw [Int.mul_emod, h2, ← Int.mul_emod]
      _ = (F_INVNTT * (zetaAt 1 * x)) % Q := by
            rw [Int.mul_assoc]
      _ = (F_INVNTT * (montRed (zetaAt 1 * x) * 65536)) % Q := by
            rw [Int.mul_emod, ← h4, ← Int.mul_emod]
      _ = ((F_INVNTT * montRed (zetaAt 1 * x)) * 65536) % Q := by
            rw [Int.mul_assoc]
  exact ⟨hconst, hfx, hcong, hbnd.1, hbnd.2⟩

theorem tomont_factor_spec : R2_MOD_Q = (65536 * 65536) % Q := by decide

/-- Cooley-Tukey forward butterfly `(a, b) -> (a + montRed(z * b), a - montRed(z * b))`. -/
def ctButterfly (a b z : Int) : Int × Int :=
  let t := montRed (z * b)
  (a + t, a - t)

/-- Gentleman-Sande inverse butterfly `(u, v) -> (barrettRed(u + v), montRed(z * (v - u)))`. -/
def gsButterfly (u v z : Int) : Int × Int :=
  (barrettRed (u + v), montRed (z * (v - u)))

private theorem emod_mul_cancel_65536 (x y : Int) (h : (x * 65536) % Q = (y * 65536) % Q) :
    x % Q = y % Q := by
  have hinv : (65536 * 169 : Int) % 3329 = 1 := by decide
  unfold Q at *
  have h1 : ((x * 65536) * 169) % 3329 = ((y * 65536) * 169) % 3329 := by
    rw [Int.mul_emod, h, ← Int.mul_emod]
  have hx : ((x * 65536) * 169) % 3329 = x % 3329 := by
    rw [Int.mul_assoc, Int.mul_emod, hinv, Int.mul_one, Int.emod_emod]
  have hy : ((y * 65536) * 169) % 3329 = y % 3329 := by
    rw [Int.mul_assoc, Int.mul_emod, hinv, Int.mul_one, Int.emod_emod]
  rw [← hx, ← hy, h1]

/-- Exact butterfly cancellation: `gsButterfly (ctButterfly a b z_fwd) z_inv = (2a, 2b) mod q`
    whenever `z_fwd * z_inv = -2^32 (mod q)`. -/
theorem ct_gs_butterfly_cancel (a b z_fwd z_inv : Int)
    (hpair : (z_fwd * z_inv) % Q = (-(65536 * 65536)) % Q) :
    let (u, v) := ctButterfly a b z_fwd
    let (a', b') := gsButterfly u v z_inv
    a' % Q = (2 * a) % Q ∧ b' % Q = (2 * b) % Q := by
  dsimp only [ctButterfly, gsButterfly]
  let t := montRed (z_fwd * b)
  change barrettRed ((a + t) + (a - t)) % Q = (2 * a) % Q ∧
    montRed (z_inv * ((a - t) - (a + t))) % Q = (2 * b) % Q
  constructor
  · rw [barrettRed_cong]
    have : (a + t) + (a - t) = 2 * a := by omega
    rw [this]
  · apply emod_mul_cancel_65536
    rw [montRed_cong]
    have hsub : (a - t) - (a + t) = -(2 * t) := by omega
    rw [hsub]
    apply emod_mul_cancel_65536
    have ht : (t * 65536) % Q = (z_fwd * b) % Q := montRed_cong (z_fwd * b)
    have hL : (z_inv * -(2 * t) * 65536) % Q = (-(2 * b) * (z_fwd * z_inv)) % Q := by
      have heq1 : z_inv * -(2 * t) * 65536 = (-(2 * z_inv)) * (t * 65536) := by
        rw [Int.mul_neg, Int.neg_mul, Int.neg_mul]
        congr 1
        rw [← Int.mul_assoc z_inv 2 t, Int.mul_comm z_inv 2, Int.mul_assoc (2 * z_inv) t 65536]
      have heq2 : (-(2 * z_inv)) * (z_fwd * b) = -(2 * b) * (z_fwd * z_inv) := by
        rw [Int.neg_mul, Int.neg_mul]
        congr 1
        rw [Int.mul_assoc 2 z_inv (z_fwd * b), Int.mul_comm z_inv (z_fwd * b),
            Int.mul_assoc z_fwd b z_inv, Int.mul_comm z_fwd (b * z_inv),
            Int.mul_assoc b z_inv z_fwd, Int.mul_comm z_inv z_fwd,
            ← Int.mul_assoc 2 b (z_fwd * z_inv)]
      rw [heq1, Int.mul_emod, ht, ← Int.mul_emod, heq2]
    rw [hL, Int.mul_emod, hpair, ← Int.mul_emod]
    have hR : -(2 * b) * -(65536 * 65536) = 2 * b * 65536 * 65536 := by
      rw [Int.neg_mul_neg, ← Int.mul_assoc]
    rw [hR]

/-- All 7 NTT layers and all 127 block pairs satisfy `zeta(k_fwd) * zeta(k_inv) = -2^32 (mod 3329)`. -/
theorem ntt_zeta_pair_product_all (s m : Nat) (hs : s < 7)
    (hm : m < 128 / 2 ^ (s + 1)) :
    let numBlocks := 128 / 2 ^ (s + 1)
    (zetaAt (numBlocks + m) * zetaAt (2 * numBlocks - 1 - m)) % Q = (-(65536 * 65536)) % Q := by
  have hcheck : checkTree (fun s' =>
      if s' < 7 then
        let nb := 128 / 2 ^ (s' + 1)
        checkTree (fun m' =>
          if m' < nb then
            decide ((zetaAt (nb + m') * zetaAt (2 * nb - 1 - m')) % Q = (-(65536 * 65536)) % Q)
          else true) 0 6
      else true) 0 3 = true := by decide
  have hs' := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
  simp only [hs, ↓reduceIte] at hs'
  have hm_lt64 : m < 64 := by
    have hle : 128 / 2 ^ (s + 1) ≤ 64 := by
      have : 2 ≤ 2 ^ (s + 1) := by
        have := Nat.pow_le_pow_right (by decide : 1 ≤ 2) (show 1 ≤ s + 1 by omega)
        simpa using this
      exact Nat.div_le_div_left this (by decide)
    omega
  have hm' := checkTree_spec _ 0 6 hs' m (Nat.zero_le m) (by omega)
  simp only [hm, ↓reduceIte, decide_eq_true_eq] at hm'
  exact hm'

/-- Single forward NTT layer of block half-size `len` (arithmetically equivalent to the fused
    `ntt-pass1`, `ntt-pass2`/`ntt-r4-16`, and `ntt-pass3`/`ntt-r8-body` passes in `lib/exp/crypto_mlkem_ntt.aln`,
    which perform no intermediate reductions and apply one final `barrett-red`). -/
def nttLayer (len : Nat) (f : Nat → Int) (i : Nat) : Int :=
  let block := i / (2 * len)
  let off := i % (2 * len)
  let z := zetaAt (128 / len + block)
  if off < len then
    f i + montRed (z * f (i + len))
  else
    f (i - len) - montRed (z * f i)

/-- Per-layer Barrett-reduced inverse NTT reference layer of block half-size `len`.
    Shipped `invntt-at` uses the 3-pass fused model `invnttFused` below (`invntt-pass1`/`invntt-r8-body`,
    `invntt-pass2`/`invntt-r4`, `invntt-pass3`), which is proved congruent to this reference and
    overflow-safe under its actual intermediate bounds (`2q`, `4q`, `8q`). -/
def invnttLayer (len : Nat) (f : Nat → Int) (i : Nat) : Int :=
  let block := i / (2 * len)
  let off := i % (2 * len)
  let z := zetaAt (256 / len - 1 - block)
  if off < len then
    barrettRed (f i + f (i + len))
  else
    montRed (z * (f i - f (i - len)))

/-- Unreduced inverse NTT layer of block half-size `len`, matching the unreduced sum layers
    in Alien's shipped `invntt-r8-body` (layers 2, 4), `invntt-r4` (layer 16), and `invntt-pass3` (layer 64). -/
def invnttLayerUnred (len : Nat) (f : Nat → Int) (i : Nat) : Int :=
  let block := i / (2 * len)
  let off := i % (2 * len)
  let z := zetaAt (256 / len - 1 - block)
  if off < len then
    f i + f (i + len)
  else
    montRed (z * (f i - f (i - len)))

/-- All 7 forward NTT layers (`len = 128, 64, 32, 16, 8, 4, 2`). -/
def nttLayers (f : Nat → Int) : Nat → Int :=
  nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))))

/-- Forward NTT (`ntt-at`): 7 Cooley-Tukey layers (`ntt-pass1/2/3`) followed by Barrett reduction. -/
def nttPoly (f : Nat → Int) (i : Nat) : Int :=
  barrettRed (nttLayers f i)

/-- Per-layer Barrett-reduced reference for all 7 inverse NTT layers (`len = 2, 4, 8, 16, 32, 64, 128`). -/
def invnttLayers (f : Nat → Int) : Nat → Int :=
  invnttLayer 128 (invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))))))

/-- Per-layer reference inverse NTT: 7 Barrett-reduced Gentleman-Sande layers followed by `scale-mont` with `1441`. -/
def invnttPoly (f : Nat → Int) (i : Nat) : Int :=
  montRed (F_INVNTT * invnttLayers f i)

/-- Exact functional model of shipped `invntt-pass1` (`invntt-r8-body`): layers 2 and 4 unreduced,
    layer 8 Barrett-reduced on sums. -/
def invnttPass1 (f : Nat → Int) : Nat → Int :=
  invnttLayer 8 (invnttLayerUnred 4 (invnttLayerUnred 2 f))

/-- Exact functional model of shipped `invntt-pass2` (`invntt-r4`): layer 16 unreduced,
    layer 32 Barrett-reduced on sums. -/
def invnttPass2 (f : Nat → Int) : Nat → Int :=
  invnttLayer 32 (invnttLayerUnred 16 f)

/-- Exact functional model of layer 128 fused with Montgomery scaling in shipped `invntt-pass3`:
    top half `mont-red(1441 * (u0 + u2))`, bottom half `mont-red(1397 * (u2 - u0))`
    where `1397 = mont-red(1441 * zetaAt 1)`. -/
def invnttLayer128Fused (f : Nat → Int) (i : Nat) : Int :=
  if i < 128 then
    montRed (F_INVNTT * (f i + f (i + 128)))
  else
    montRed (F_INVNTT_Z1 * (f i - f (i - 128)))

/-- Exact functional model of shipped `invntt-pass3`: layer 64 unreduced (literal twiddles
    `zetaAt 3 = -1517`, `zetaAt 2 = -359`), followed by fused layer 128 + Montgomery scale. -/
def invnttPass3 (f : Nat → Int) : Nat → Int :=
  invnttLayer128Fused (invnttLayerUnred 64 f)

/-- Exact functional model of Alien's shipped 3-pass fused `invntt-at`
    (`invntt-pass1`, `invntt-pass2`, `invntt-pass3` in `lib/exp/crypto_mlkem_ntt.aln`). -/
def invnttFused (f : Nat → Int) : Nat → Int :=
  invnttPass3 (invnttPass2 (invnttPass1 f))

private theorem block_end_le_256 (len i : Nat) (hlen : 0 < len) (hi : i < 256)
    (hdiv : 2 * len ∣ 256) :
    i / (2 * len) * (2 * len) + 2 * len ≤ 256 := by
  rcases hdiv with ⟨c, hc⟩
  have h2pos : 0 < 2 * len := by omega
  have hq : i / (2 * len) < c := by
    have hlt : i < (2 * len) * c := by omega
    exact Nat.div_lt_of_lt_mul hlt
  have hle : (i / (2 * len) + 1) * (2 * len) ≤ c * (2 * len) := Nat.mul_le_mul_right (2 * len) hq
  rw [Nat.add_mul, Nat.one_mul] at hle
  rw [Nat.mul_comm c (2 * len)] at hle
  omega

/-- Congruence preservation of `invnttLayer` under pointwise `mod Q` equivalence. -/
theorem invnttLayer_congr (len : Nat) (f g : Nat → Int) (hlen : 0 < len)
    (hfg : ∀ j < 256, f j % Q = g j % Q) (i : Nat) (hi : i < 256)
    (hdiv : 2 * len ∣ 256) :
    invnttLayer len f i % Q = invnttLayer len g i % Q := by
  have hbound := block_end_le_256 len i hlen hi hdiv
  have hdm : i = i / (2 * len) * (2 * len) + i % (2 * len) := by
    rw [Nat.mul_comm]; exact (Nat.div_add_mod i (2 * len)).symm
  unfold invnttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    rw [barrettRed_cong, barrettRed_cong, Int.add_emod, hfg i hi, hfg (i + len) hi2, ← Int.add_emod]
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    apply emod_mul_cancel_65536
    rw [montRed_cong, montRed_cong, Int.mul_emod, Int.sub_emod, hfg i hi, hfg (i - len) hi2,
        ← Int.sub_emod, ← Int.mul_emod]

/-- Single-layer inversion: `invnttLayer len (nttLayer len f) i = 2 * f i (mod q)` for each of the 7 layers. -/
theorem invnttLayer_nttLayer_cancel (s : Nat) (hs : s < 7) (f : Nat → Int) (i : Nat) (hi : i < 256) :
    let len := 2 ^ (s + 1)
    invnttLayer len (nttLayer len f) i % Q = (2 * f i) % Q := by
  intro len
  have hprops : 0 < len ∧ (128 / len) * (2 * len) = 256 ∧ 256 / len = 2 * (128 / len) := by
    have hcheck : checkTree (fun s' =>
        if s' < 7 then
          let l := 2 ^ (s' + 1)
          decide (0 < l ∧ (128 / l) * (2 * l) = 256 ∧ 256 / l = 2 * (128 / l))
        else true) 0 3 = true := by decide
    have h := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
    simp only [hs, ↓reduceIte, decide_eq_true_eq] at h
    exact h
  have hlen_pos := hprops.1
  have hmul256 := hprops.2.1
  have hnum2 := hprops.2.2
  have hblock_lt : i / (2 * len) < 128 / len := by
    have hlt : i < (2 * len) * (128 / len) := by rw [Nat.mul_comm]; omega
    exact Nat.div_lt_of_lt_mul hlt
  have hpair := ntt_zeta_pair_product_all s (i / (2 * len)) hs hblock_lt
  dsimp only at hpair
  rw [← hnum2] at hpair
  unfold invnttLayer nttLayer
  dsimp only
  let block := i / (2 * len)
  let off := i % (2 * len)
  have hdm : i = (2 * len) * block + off := (Nat.div_add_mod i (2 * len)).symm
  by_cases hoff : off < len
  · have hb2 : (i + len) / (2 * len) = block := by
      have : i + len = (2 * len) * block + (off + len) := by omega
      rw [this, Nat.mul_add_div (by omega), Nat.div_eq_of_lt (by omega), Nat.add_zero]
    have ho2 : (i + len) % (2 * len) = off + len := by
      have : i + len = (2 * len) * block + (off + len) := by omega
      rw [this, Nat.mul_add_mod, Nat.mod_eq_of_lt (by omega)]
    have hnot : ¬ (off + len < len) := by omega
    have hsub : i + len - len = i := by omega
    change (if off < len then
      barrettRed ((if off < len then f i + montRed (zetaAt (128 / len + block) * f (i + len))
                   else f (i - len) - montRed (zetaAt (128 / len + block) * f i)) +
                  (if (i + len) % (2 * len) < len then f (i + len) + montRed (zetaAt (128 / len + (i + len) / (2 * len)) * f (i + len + len))
                   else f (i + len - len) - montRed (zetaAt (128 / len + (i + len) / (2 * len)) * f (i + len))))
      else montRed _) % Q = (2 * f i) % Q
    simp only [hoff, hb2, ho2, hnot, hsub, ↓reduceIte]
    exact (ct_gs_butterfly_cancel (f i) (f (i + len))
      (zetaAt (128 / len + block)) (zetaAt (256 / len - 1 - block)) hpair).1
  · have hoff_lt : off < 2 * len := Nat.mod_lt i (by omega)
    have hb2 : (i - len) / (2 * len) = block := by
      have : i - len = (2 * len) * block + (off - len) := by omega
      rw [this, Nat.mul_add_div (by omega), Nat.div_eq_of_lt (by omega), Nat.add_zero]
    have ho2 : (i - len) % (2 * len) = off - len := by
      have : i - len = (2 * len) * block + (off - len) := by omega
      rw [this, Nat.mul_add_mod, Nat.mod_eq_of_lt (by omega)]
    have hlt2 : off - len < len := by omega
    have hadd : i - len + len = i := by omega
    change (if off < len then barrettRed _
      else montRed (zetaAt (256 / len - 1 - block) *
        ((if off < len then f i + montRed (zetaAt (128 / len + block) * f (i + len))
          else f (i - len) - montRed (zetaAt (128 / len + block) * f i)) -
         (if (i - len) % (2 * len) < len then f (i - len) + montRed (zetaAt (128 / len + (i - len) / (2 * len)) * f (i - len + len))
          else f (i - len - len) - montRed (zetaAt (128 / len + (i - len) / (2 * len)) * f (i - len)))))) % Q = (2 * f i) % Q
    simp only [hoff, hb2, ho2, hlt2, hadd, ↓reduceIte]
    exact (ct_gs_butterfly_cancel (f (i - len)) (f i)
      (zetaAt (128 / len + block)) (zetaAt (256 / len - 1 - block)) hpair).2

/-- Scaling by a constant commutes with `invnttLayer` modulo `q`. -/
theorem invnttLayer_scale (len : Nat) (c : Int) (f : Nat → Int) (i : Nat) :
    invnttLayer len (fun j => c * f j) i % Q = (c * invnttLayer len f i) % Q := by
  unfold invnttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    rw [barrettRed_cong, Int.mul_emod, barrettRed_cong, ← Int.mul_emod, ← Int.mul_add]
  · simp only [hoff, ↓reduceIte]
    apply emod_mul_cancel_65536
    rw [montRed_cong]
    have hR : (c * montRed (zetaAt (256 / len - 1 - i / (2 * len)) * (f i - f (i - len))) * 65536) % Q =
        (c * (zetaAt (256 / len - 1 - i / (2 * len)) * (f i - f (i - len)))) % Q := by
      rw [Int.mul_assoc, Int.mul_emod, montRed_cong, ← Int.mul_emod]
    rw [hR]
    rw [← Int.mul_sub, ← Int.mul_assoc, Int.mul_comm (zetaAt _) c, Int.mul_assoc]

/-- Full 7-layer inversion: `invnttLayers (nttLayers f) i = 128 * f i (mod 3329)`. -/
theorem invnttLayers_nttLayers_cancel (f : Nat → Int) (i : Nat) (hi : i < 256) :
    invnttLayers (nttLayers f) i % Q = (128 * f i) % Q := by
  unfold invnttLayers nttLayers
  have h0 : ∀ j < 256,
      invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))))) j % Q =
      (2 * nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j) % Q :=
    fun j hj => invnttLayer_nttLayer_cancel 0 (by decide) _ j hj
  have h1 : ∀ j < 256,
      invnttLayer 4 (invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))))))) j % Q =
      (4 * nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j) % Q := by
    intro j hj
    rw [invnttLayer_congr 4 _ _ (by decide) h0 j hj (by decide), invnttLayer_scale]
    have hc : invnttLayer 4 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))))) j % Q =
        (2 * nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j) % Q :=
      invnttLayer_nttLayer_cancel 1 (by decide) _ j hj
    rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl
  have h2 : ∀ j < 256,
      invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))))))) j % Q =
      (8 * nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j) % Q := by
    intro j hj
    rw [invnttLayer_congr 8 _ _ (by decide) h1 j hj (by decide), invnttLayer_scale]
    have hc : invnttLayer 8 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j % Q =
        (2 * nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j) % Q :=
      invnttLayer_nttLayer_cancel 2 (by decide) _ j hj
    rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl
  have h3 : ∀ j < 256,
      invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))))))))) j % Q =
      (16 * nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j) % Q := by
    intro j hj
    rw [invnttLayer_congr 16 _ _ (by decide) h2 j hj (by decide), invnttLayer_scale]
    have hc : invnttLayer 16 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j % Q =
        (2 * nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j) % Q :=
      invnttLayer_nttLayer_cancel 3 (by decide) _ j hj
    rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl
  have h4 : ∀ j < 256,
      invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))))))))) j % Q =
      (32 * nttLayer 64 (nttLayer 128 f) j) % Q := by
    intro j hj
    rw [invnttLayer_congr 32 _ _ (by decide) h3 j hj (by decide), invnttLayer_scale]
    have hc : invnttLayer 32 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j % Q =
        (2 * nttLayer 64 (nttLayer 128 f) j) % Q :=
      invnttLayer_nttLayer_cancel 4 (by decide) _ j hj
    rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl
  have h5 : ∀ j < 256,
      invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))))))))))) j % Q =
      (64 * nttLayer 128 f j) % Q := by
    intro j hj
    rw [invnttLayer_congr 64 _ _ (by decide) h4 j hj (by decide), invnttLayer_scale]
    have hc : invnttLayer 64 (nttLayer 64 (nttLayer 128 f)) j % Q = (2 * nttLayer 128 f j) % Q :=
      invnttLayer_nttLayer_cancel 5 (by decide) _ j hj
    rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl
  rw [invnttLayer_congr 128 _ _ (by decide) h5 i hi (by decide), invnttLayer_scale]
  have hc : invnttLayer 128 (nttLayer 128 f) i % Q = (2 * f i) % Q :=
    invnttLayer_nttLayer_cancel 6 (by decide) _ i hi
  rw [Int.mul_emod, hc, ← Int.mul_emod, ← Int.mul_assoc]; rfl

/-- Per-layer reference `invntt(ntt(f))` theorem: `invnttPoly (nttPoly f)` computes `2^16 * f (mod 3329)`,
    so `montRed (invnttPoly (nttPoly f) i) = f i (mod 3329)`. See `invnttFused_ntt_invertible` below for
    Alien's shipped 3-pass fused `invntt-at`. -/
theorem invntt_ntt_invertible (f : Nat → Int) (i : Nat) (hi : i < 256) :
    invnttPoly (nttPoly f) i % Q = (65536 * f i) % Q ∧
    montRed (invnttPoly (nttPoly f) i) % Q = f i % Q := by
  have hbar : ∀ j < 256, nttPoly f j % Q = nttLayers f j % Q :=
    fun j _ => barrettRed_cong (nttLayers f j)
  have hinv_congr : invnttLayers (nttPoly f) i % Q = invnttLayers (nttLayers f) i % Q := by
    unfold invnttLayers
    have c1 : ∀ j < 256, invnttLayer 2 (nttPoly f) j % Q = invnttLayer 2 (nttLayers f) j % Q :=
      fun j hj => invnttLayer_congr 2 _ _ (by decide) hbar j hj (by decide)
    have c2 : ∀ j < 256, invnttLayer 4 (invnttLayer 2 (nttPoly f)) j % Q = invnttLayer 4 (invnttLayer 2 (nttLayers f)) j % Q :=
      fun j hj => invnttLayer_congr 4 _ _ (by decide) c1 j hj (by decide)
    have c3 : ∀ j < 256, invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttPoly f))) j % Q = invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayers f))) j % Q :=
      fun j hj => invnttLayer_congr 8 _ _ (by decide) c2 j hj (by decide)
    have c4 : ∀ j < 256, invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttPoly f)))) j % Q = invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayers f)))) j % Q :=
      fun j hj => invnttLayer_congr 16 _ _ (by decide) c3 j hj (by decide)
    have c5 : ∀ j < 256, invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttPoly f))))) j % Q = invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayers f))))) j % Q :=
      fun j hj => invnttLayer_congr 32 _ _ (by decide) c4 j hj (by decide)
    have c6 : ∀ j < 256, invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttPoly f)))))) j % Q = invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 (nttLayers f)))))) j % Q :=
      fun j hj => invnttLayer_congr 64 _ _ (by decide) c5 j hj (by decide)
    exact invnttLayer_congr 128 _ _ (by decide) c6 i hi (by decide)
  have h1 : invnttPoly (nttPoly f) i % Q = (65536 * f i) % Q := by
    unfold invnttPoly
    apply emod_mul_cancel_65536
    rw [montRed_cong, Int.mul_emod, hinv_congr, invnttLayers_nttLayers_cancel f i hi, ← Int.mul_emod]
    rw [← Int.mul_assoc, Int.mul_emod, invntt_factor_spec, ← Int.mul_emod]
    rw [Int.mul_assoc 65536 65536 (f i), Int.mul_comm 65536 (f i), ← Int.mul_assoc,
        Int.mul_comm 65536 (f i)]
  refine ⟨h1, ?_⟩
  apply emod_mul_cancel_65536
  rw [montRed_cong, h1, Int.mul_comm 65536 (f i)]

/-- An unreduced inverse NTT layer is congruent mod `q` to the Barrett-reduced reference layer. -/
theorem invnttLayerUnred_congr_invnttLayer (len : Nat) (f : Nat → Int) (i : Nat) :
    invnttLayerUnred len f i % Q = invnttLayer len f i % Q := by
  unfold invnttLayerUnred invnttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    exact (barrettRed_cong _).symm
  · simp only [hoff, ↓reduceIte]

private theorem montRed_fused_z1_cong (x : Int) :
    montRed (F_INVNTT_Z1 * x) % Q = montRed (F_INVNTT * montRed (zetaAt 1 * x)) % Q := by
  have hm1 : montRed (F_INVNTT * zetaAt 1) = F_INVNTT_Z1 := by decide
  have h1 : (montRed (F_INVNTT_Z1 * x) * 65536) % Q = (F_INVNTT_Z1 * x) % Q :=
    montRed_cong (F_INVNTT_Z1 * x)
  have h2 : (F_INVNTT_Z1 * 65536) % Q = (F_INVNTT * zetaAt 1) % Q := by
    rw [← hm1]; exact montRed_cong (F_INVNTT * zetaAt 1)
  have h3 : (montRed (F_INVNTT * montRed (zetaAt 1 * x)) * 65536) % Q =
      (F_INVNTT * montRed (zetaAt 1 * x)) % Q :=
    montRed_cong (F_INVNTT * montRed (zetaAt 1 * x))
  have h4 : (montRed (zetaAt 1 * x) * 65536) % Q = (zetaAt 1 * x) % Q :=
    montRed_cong (zetaAt 1 * x)
  apply emod_mul_cancel_65536
  rw [h1, h3]
  apply emod_mul_cancel_65536
  calc ((F_INVNTT_Z1 * x) * 65536) % Q
      = ((F_INVNTT_Z1 * 65536) * x) % Q := by congr 1; rw [Int.mul_right_comm]
    _ = ((F_INVNTT * zetaAt 1) * x) % Q := by rw [Int.mul_emod, h2, ← Int.mul_emod]
    _ = (F_INVNTT * (zetaAt 1 * x)) % Q := by rw [Int.mul_assoc]
    _ = (F_INVNTT * (montRed (zetaAt 1 * x) * 65536)) % Q := by
          rw [Int.mul_emod, ← h4, ← Int.mul_emod]
    _ = ((F_INVNTT * montRed (zetaAt 1 * x)) * 65536) % Q := by rw [Int.mul_assoc]

/-- Fused layer 128 + Montgomery scale in `invntt-pass3` is congruent mod `q` to
    `montRed (1441 * invnttLayer 128 f i)` for all `i < 256` (also verifying `invntt-pass3`'s
    literal twiddles `zetaAt 3 = -1517`, `zetaAt 2 = -359`, `zetaAt 1 = -758`). -/
theorem invnttLayer128Fused_congr (f : Nat → Int) (i : Nat) (hi : i < 256) :
    invnttLayer128Fused f i % Q = montRed (F_INVNTT * invnttLayer 128 f i) % Q := by
  unfold invnttLayer128Fused invnttLayer
  dsimp only
  have hmod : i % (2 * 128) = i := Nat.mod_eq_of_lt (by omega)
  have hdiv : i / (2 * 128) = 0 := Nat.div_eq_of_lt (by omega)
  have hidx : 256 / 128 - 1 - 0 = 1 := by decide
  rw [hmod, hdiv, hidx]
  by_cases hlt : i < 128
  · simp only [hlt, ↓reduceIte]
    apply emod_mul_cancel_65536
    rw [montRed_cong, montRed_cong, Int.mul_emod F_INVNTT (barrettRed _), barrettRed_cong, ← Int.mul_emod]
  · simp only [hlt, ↓reduceIte]
    exact montRed_fused_z1_cong (f i - f (i - 128))

/-- Alien's shipped 3-pass fused `invntt-at` (`invntt-pass1`, `invntt-pass2`, `invntt-pass3`) is
    congruent mod `3329` to the per-layer reference `invnttPoly` for every input polynomial `f`. -/
theorem invnttFused_congr_invnttPoly (f : Nat → Int) (i : Nat) (hi : i < 256) :
    invnttFused f i % Q = invnttPoly f i % Q := by
  unfold invnttFused invnttPass3 invnttPass2 invnttPass1 invnttPoly invnttLayers
  have c2 : ∀ j < 256, invnttLayerUnred 2 f j % Q = invnttLayer 2 f j % Q :=
    fun j _ => invnttLayerUnred_congr_invnttLayer 2 f j
  have c4 : ∀ j < 256,
      invnttLayerUnred 4 (invnttLayerUnred 2 f) j % Q =
      invnttLayer 4 (invnttLayer 2 f) j % Q := fun j hj => by
    rw [invnttLayerUnred_congr_invnttLayer]
    exact invnttLayer_congr 4 _ _ (by decide) c2 j hj (by decide)
  have c8 : ∀ j < 256,
      invnttLayer 8 (invnttLayerUnred 4 (invnttLayerUnred 2 f)) j % Q =
      invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)) j % Q :=
    fun j hj => invnttLayer_congr 8 _ _ (by decide) c4 j hj (by decide)
  have c16 : ∀ j < 256,
      invnttLayerUnred 16 (invnttLayer 8 (invnttLayerUnred 4 (invnttLayerUnred 2 f))) j % Q =
      invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))) j % Q := fun j hj => by
    rw [invnttLayerUnred_congr_invnttLayer]
    exact invnttLayer_congr 16 _ _ (by decide) c8 j hj (by decide)
  have c32 : ∀ j < 256,
      invnttLayer 32 (invnttLayerUnred 16 (invnttLayer 8 (invnttLayerUnred 4 (invnttLayerUnred 2 f)))) j % Q =
      invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)))) j % Q :=
    fun j hj => invnttLayer_congr 32 _ _ (by decide) c16 j hj (by decide)
  have c64 : ∀ j < 256,
      invnttLayerUnred 64 (invnttLayer 32 (invnttLayerUnred 16 (invnttLayer 8 (invnttLayerUnred 4 (invnttLayerUnred 2 f))))) j % Q =
      invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))))) j % Q := fun j hj => by
    rw [invnttLayerUnred_congr_invnttLayer]
    exact invnttLayer_congr 64 _ _ (by decide) c32 j hj (by decide)
  rw [invnttLayer128Fused_congr _ i hi]
  apply emod_mul_cancel_65536
  rw [montRed_cong, montRed_cong, Int.mul_emod,
      invnttLayer_congr 128 _ _ (by decide) c64 i hi (by decide), ← Int.mul_emod]

/-- Full `invntt-at (ntt-at f)` invertibility for Alien's shipped 3-pass fused `invntt-at`:
    `invnttFused (nttPoly f) i = 2^16 * f i (mod 3329)` and `montRed (invnttFused (nttPoly f) i) = f i (mod 3329)`. -/
theorem invnttFused_ntt_invertible (f : Nat → Int) (i : Nat) (hi : i < 256) :
    invnttFused (nttPoly f) i % Q = (65536 * f i) % Q ∧
    montRed (invnttFused (nttPoly f) i) % Q = f i % Q := by
  have hcongr := invnttFused_congr_invnttPoly (nttPoly f) i hi
  have hinv := invntt_ntt_invertible f i hi
  refine ⟨by rw [hcongr]; exact hinv.1, ?_⟩
  apply emod_mul_cancel_65536
  rw [montRed_cong, hcongr, hinv.1, Int.mul_comm 65536 (f i)]

/-- Exact signed zeta used by `bm-pairs-k{1,3,4}`, `bm-k3-{row,col}`, and `bm-acc-term` in `lib/exp/crypto_mlkem_ntt.aln`:
    `z = +zeta(64 + p/2)` for even `p`, `-zeta(64 + p/2)` for odd `p`. -/
def basemulZeta (p : Nat) : Int :=
  let z0 := zetaAt (64 + p / 2)
  if p % 2 = 0 then z0 else -z0

/-- Every one of the 128 signed gammas used by `basemul-acc-at` equals
    `17^(2 * bitRev7(p) + 1) * 2^16 (mod 3329)` and lies in `[-1664, 1664]`. -/
theorem basemulZeta_spec (p : Nat) (hp : p < 128) :
    basemulZeta p % Q = ((powMod 17 (2 * bitRev7 p + 1) Q_NAT : Int) * 65536) % Q ∧
    -1664 ≤ basemulZeta p ∧ basemulZeta p ≤ 1664 := by
  have hcheck : checkTree (fun i =>
      decide (basemulZeta i % Q = ((powMod 17 (2 * bitRev7 i + 1) Q_NAT : Int) * 65536) % Q ∧
              -1664 ≤ basemulZeta i ∧ basemulZeta i ≤ 1664)) 0 7 = true := by
    decide
  have h := checkTree_spec _ 0 7 hcheck p (Nat.zero_le p) hp
  simpa only [decide_eq_true_eq] using h

/-- `basemul` single pair `(a0 + a1 X)(b0 + b1 X) mod (X^2 - gamma_p)` scaled by `2^-16 mod q`. -/
def basemulPair (a0 a1 b0 b1 z : Int) : Int × Int :=
  (montRed (montRed (a1 * b1) * z) + montRed (a0 * b0),
   montRed (a0 * b1) + montRed (a1 * b0))

/-- Exact algebra of `basemul` in `Z_3329[X]/(X^2 - gamma)` where `z = gamma * 2^16 (mod 3329)`. -/
theorem basemulPair_spec (a0 a1 b0 b1 gamma z : Int)
    (hz : z % Q = (gamma * 65536) % Q) :
    let (r0, r1) := basemulPair a0 a1 b0 b1 z
    (r0 * 65536) % Q = (a0 * b0 + a1 * b1 * gamma) % Q ∧
    (r1 * 65536) % Q = (a0 * b1 + a1 * b0) % Q := by
  dsimp only [basemulPair]
  constructor
  · rw [Int.add_mul, Int.add_emod, montRed_cong (a0 * b0)]
    have ht1 : (montRed (montRed (a1 * b1) * z) * 65536) % Q = (a1 * b1 * gamma) % Q := by
      rw [montRed_cong]
      apply emod_mul_cancel_65536
      have heq1 : montRed (a1 * b1) * z * 65536 = (montRed (a1 * b1) * 65536) * z := by
        rw [Int.mul_assoc, Int.mul_comm z 65536, ← Int.mul_assoc]
      rw [heq1, Int.mul_emod, montRed_cong, hz, ← Int.mul_emod]
      rw [← Int.mul_assoc (a1 * b1) gamma 65536]
    rw [ht1, ← Int.add_emod, Int.add_comm]
  · rw [Int.add_mul, Int.add_emod, montRed_cong, montRed_cong, ← Int.add_emod]

/-- Exact algebra of `basemulPair` at pair index `p < 128` using Alien's `basemulZeta p`. -/
theorem basemulPair_spec_at (p : Nat) (hp : p < 128) (a0 a1 b0 b1 : Int) :
    let gamma : Int := (powMod 17 (2 * bitRev7 p + 1) Q_NAT : Int)
    let (r0, r1) := basemulPair a0 a1 b0 b1 (basemulZeta p)
    (r0 * 65536) % Q = (a0 * b0 + a1 * b1 * gamma) % Q ∧
    (r1 * 65536) % Q = (a0 * b1 + a1 * b0) % Q :=
  basemulPair_spec a0 a1 b0 b1 _ (basemulZeta p) (basemulZeta_spec p hp).1

private theorem int_mul_bound (a b A B : Int) (hA : 0 ≤ A)
    (ha1 : -A ≤ a) (ha2 : a ≤ A) (hb1 : -B ≤ b) (hb2 : b ≤ B) :
    -(A * B) ≤ a * b ∧ a * b ≤ A * B := by
  by_cases ha : 0 ≤ a
  · by_cases hb : 0 ≤ b
    · have h1 : a * b ≤ A * B := Int.mul_le_mul ha2 hb2 hb hA
      have h2 : 0 ≤ a * b := Int.mul_nonneg ha hb
      omega
    · have h1 : a * (-b) ≤ A * B := Int.mul_le_mul ha2 (by omega) (by omega) hA
      have h2 : 0 ≤ a * (-b) := Int.mul_nonneg ha (by omega)
      have : a * (-b) = -(a * b) := Int.mul_neg a b
      omega
  · by_cases hb : 0 ≤ b
    · have h1 : (-a) * b ≤ A * B := Int.mul_le_mul (by omega) hb2 hb hA
      have h2 : 0 ≤ (-a) * b := Int.mul_nonneg (by omega) hb
      have : (-a) * b = -(a * b) := Int.neg_mul a b
      omega
    · have h1 : (-a) * (-b) ≤ A * B := Int.mul_le_mul (by omega) (by omega) (by omega) hA
      have h2 : 0 ≤ (-a) * (-b) := Int.mul_nonneg (by omega) (by omega)
      have : (-a) * (-b) = a * b := Int.neg_mul_neg a b
      omega

/-- Layer growth bound for one forward NTT layer: `|f i| < B` (with `B <= 7q`) implies `|nttLayer len f i| < B + 2300`. -/
theorem nttLayer_bound (s : Nat) (hs : s < 7) (f : Nat → Int) (B : Int)
    (hB : B ≤ 7 * Q) (hf : ∀ j < 256, -B < f j ∧ f j < B) (i : Nat) (hi : i < 256) :
    -(B + 2300) < nttLayer (2 ^ (s + 1)) f i ∧ nttLayer (2 ^ (s + 1)) f i < B + 2300 := by
  let len := 2 ^ (s + 1)
  have hprops : 0 < len ∧ 2 * len ∣ 256 ∧ (128 / len) * (2 * len) = 256 ∧ 128 / len + 128 / len ≤ 128 := by
    have hcheck : checkTree (fun s' =>
        if s' < 7 then
          let l := 2 ^ (s' + 1)
          decide (0 < l ∧ 256 % (2 * l) = 0 ∧ (128 / l) * (2 * l) = 256 ∧ 128 / l + 128 / l ≤ 128)
        else true) 0 3 = true := by decide
    have h := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
    simp only [hs, ↓reduceIte, decide_eq_true_eq] at h
    exact ⟨h.1, Nat.dvd_of_mod_eq_zero h.2.1, h.2.2.1, h.2.2.2⟩
  have hblock_lt : i / (2 * len) < 128 / len := by
    have hlt : i < (2 * len) * (128 / len) := by rw [Nat.mul_comm]; omega
    exact Nat.div_lt_of_lt_mul hlt
  have hk_lt : 128 / len + i / (2 * len) < 128 := by omega
  have hz := alienZetas_bounds_all (128 / len + i / (2 * len)) hk_lt
  have hbound := block_end_le_256 len i hprops.1 hi hprops.2.1
  have hdm : i = i / (2 * len) * (2 * len) + i % (2 * len) := by
    rw [Nat.mul_comm]; exact (Nat.div_add_mod i (2 * len)).symm
  change -(B + 2300) < nttLayer len f i ∧ nttLayer len f i < B + 2300
  unfold nttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i + len) hi2
    have hprod := int_mul_bound (zetaAt (128 / len + i / (2 * len))) (f (i + len)) 1664 (7 * Q)
      (by decide) hz.1 hz.2 (by omega) (by omega)
    have hm := montRed_small (zetaAt (128 / len + i / (2 * len)) * f (i + len)) hprod.1 hprod.2
    omega
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i - len) hi2
    have hprod := int_mul_bound (zetaAt (128 / len + i / (2 * len))) (f i) 1664 (7 * Q)
      (by decide) hz.1 hz.2 (by omega) (by omega)
    have hm := montRed_small (zetaAt (128 / len + i / (2 * len)) * f i) hprod.1 hprod.2
    omega

/-- Inputs in `(-q, q)` grow by at most 2300 per layer, staying below `7q` in magnitude
    through all seven layers. `nttPoly` then reduces to `[-1664, 1664]`. -/
theorem nttPoly_bounds (f : Nat → Int) (hf : ∀ j < 256, -Q < f j ∧ f j < Q) (i : Nat) (hi : i < 256) :
    -(7 * Q) < nttLayers f i ∧ nttLayers f i < 7 * Q ∧
    -1664 ≤ nttPoly f i ∧ nttPoly f i ≤ 1664 := by
  have b6 : ∀ j < 256, -(Q + 2300) < nttLayer 128 f j ∧ nttLayer 128 f j < Q + 2300 := by
    intro j hj
    have h := nttLayer_bound 6 (by decide) f Q (by unfold Q; omega) hf j hj
    have heq : 2 ^ (6 + 1) = 128 := by decide
    rw [heq] at h; omega
  have b5 : ∀ j < 256, -(Q + 4600) < nttLayer 64 (nttLayer 128 f) j ∧
      nttLayer 64 (nttLayer 128 f) j < Q + 4600 := by
    intro j hj
    have h := nttLayer_bound 5 (by decide) _ (Q + 2300) (by decide) b6 j hj
    have heq : 2 ^ (5 + 1) = 64 := by decide
    rw [heq] at h; omega
  have b4 : ∀ j < 256, -(Q + 6900) < nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j ∧
      nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j < Q + 6900 := by
    intro j hj
    have h := nttLayer_bound 4 (by decide) _ (Q + 4600) (by decide) b5 j hj
    have heq : 2 ^ (4 + 1) = 32 := by decide
    rw [heq] at h; omega
  have b3 : ∀ j < 256, -(Q + 9200) < nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j ∧
      nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j < Q + 9200 := by
    intro j hj
    have h := nttLayer_bound 3 (by decide) _ (Q + 6900) (by decide) b4 j hj
    have heq : 2 ^ (3 + 1) = 16 := by decide
    rw [heq] at h; omega
  have b2 : ∀ j < 256, -(Q + 11500) < nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j ∧
      nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j < Q + 11500 := by
    intro j hj
    have h := nttLayer_bound 2 (by decide) _ (Q + 9200) (by decide) b3 j hj
    have heq : 2 ^ (2 + 1) = 8 := by decide
    rw [heq] at h; omega
  have b1 : ∀ j < 256, -(Q + 13800) < nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j ∧
      nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j < Q + 13800 := by
    intro j hj
    have h := nttLayer_bound 1 (by decide) _ (Q + 11500) (by decide) b2 j hj
    have heq : 2 ^ (1 + 1) = 4 := by decide
    rw [heq] at h; omega
  have b0 : -(7 * Q) < nttLayers f i ∧ nttLayers f i < 7 * Q := by
    unfold nttLayers
    have h := nttLayer_bound 0 (by decide) _ (Q + 13800) (by decide) b1 i hi
    have heq : 2 ^ (0 + 1) = 2 := by decide
    rw [heq] at h
    unfold Q at h ⊢
    omega
  have hbar := barrettRed_bounds (nttLayers f i) (by unfold Q at b0; omega) (by unfold Q at b0; omega)
  exact ⟨b0.1, b0.2, hbar.1, hbar.2⟩

/-- Per-layer Barrett-reduced reference inverse NTT layer preserves strict `(-q, q)` bounds.
    See `invnttFused_bounds` below for the real intermediate bounds (`2q`, `4q`, `8q`) of Alien's
    shipped 3-pass fused `invntt-at`. -/
theorem invnttLayer_bound (s : Nat) (hs : s < 7) (f : Nat → Int)
    (hf : ∀ j < 256, -Q < f j ∧ f j < Q) (i : Nat) (hi : i < 256) :
    -Q < invnttLayer (2 ^ (s + 1)) f i ∧ invnttLayer (2 ^ (s + 1)) f i < Q := by
  let len := 2 ^ (s + 1)
  have hprops : 0 < len ∧ 2 * len ∣ 256 ∧ 1 ≤ 256 / len ∧ 256 / len ≤ 128 := by
    have hcheck : checkTree (fun s' =>
        if s' < 7 then
          let l := 2 ^ (s' + 1)
          decide (0 < l ∧ 256 % (2 * l) = 0 ∧ 1 ≤ 256 / l ∧ 256 / l ≤ 128)
        else true) 0 3 = true := by decide
    have h := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
    simp only [hs, ↓reduceIte, decide_eq_true_eq] at h
    exact ⟨h.1, Nat.dvd_of_mod_eq_zero h.2.1, h.2.2.1, h.2.2.2⟩
  have hbound := block_end_le_256 len i hprops.1 hi hprops.2.1
  have hdm : i = i / (2 * len) * (2 * len) + i % (2 * len) := by
    rw [Nat.mul_comm]; exact (Nat.div_add_mod i (2 * len)).symm
  change -Q < invnttLayer len f i ∧ invnttLayer len f i < Q
  unfold invnttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i + len) hi2
    have hb := barrettRed_bounds (f i + f (i + len)) (by unfold Q at *; omega) (by unfold Q at *; omega)
    unfold Q; omega
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i - len) hi2
    have hk_lt : 256 / len - 1 - i / (2 * len) < 128 := by
      have h1 := hprops.2.2.1
      have h2 := hprops.2.2.2
      have h3 : 256 / len - 1 < 128 := by omega
      exact Nat.lt_of_le_of_lt (Nat.sub_le _ _) h3
    have hz := alienZetas_bounds_all (256 / len - 1 - i / (2 * len)) hk_lt
    have hprod := int_mul_bound (zetaAt (256 / len - 1 - i / (2 * len))) (f i - f (i - len))
      1664 (2 * Q) (by decide) hz.1 hz.2 (by omega) (by omega)
    exact montRed_bounds (zetaAt (256 / len - 1 - i / (2 * len)) * (f i - f (i - len)))
      (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)

/-- Per-layer reference inverse NTT output lies strictly in `(-q, q)`. -/
theorem invnttPoly_bounds (f : Nat → Int) (hf : ∀ j < 256, -Q < f j ∧ f j < Q) (i : Nat) (hi : i < 256) :
    -Q < invnttPoly f i ∧ invnttPoly f i < Q := by
  have c0 : ∀ j < 256, -Q < invnttLayer 2 f j ∧ invnttLayer 2 f j < Q :=
    fun j hj => invnttLayer_bound 0 (by decide) f hf j hj
  have c1 : ∀ j < 256, -Q < invnttLayer 4 (invnttLayer 2 f) j ∧ invnttLayer 4 (invnttLayer 2 f) j < Q :=
    fun j hj => invnttLayer_bound 1 (by decide) _ c0 j hj
  have c2 : ∀ j < 256, -Q < invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)) j ∧
      invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)) j < Q :=
    fun j hj => invnttLayer_bound 2 (by decide) _ c1 j hj
  have c3 : ∀ j < 256, -Q < invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))) j ∧
      invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))) j < Q :=
    fun j hj => invnttLayer_bound 3 (by decide) _ c2 j hj
  have c4 : ∀ j < 256, -Q < invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)))) j ∧
      invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f)))) j < Q :=
    fun j hj => invnttLayer_bound 4 (by decide) _ c3 j hj
  have c5 : ∀ j < 256, -Q < invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))))) j ∧
      invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))))) j < Q :=
    fun j hj => invnttLayer_bound 5 (by decide) _ c4 j hj
  have c6 : -Q < invnttLayers f i ∧ invnttLayers f i < Q :=
    invnttLayer_bound 6 (by decide) _ c5 i hi
  unfold invnttPoly
  have hprod := int_mul_bound F_INVNTT (invnttLayers f i) 1441 Q
    (by decide) (by unfold F_INVNTT; omega) (by unfold F_INVNTT; omega) (by omega) (by omega)
  exact montRed_bounds _ (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)

/-- Unreduced inverse NTT layer bound: if `|f j| < B` with `Q <= B` and `2*B <= 8*Q`, then every
    Montgomery input satisfies `|z * (f i - f (i - len))| < 1664 * 8*Q = 44,315,648 < Q * 2^15`
    (zero overflow) and every output lies strictly in `(-2*B, 2*B)`. -/
theorem invnttLayerUnred_bound (s : Nat) (hs : s < 7) (f : Nat → Int) (B : Int)
    (hBQ : Q ≤ B) (hB : 2 * B ≤ 8 * Q)
    (hf : ∀ j < 256, -B < f j ∧ f j < B) (i : Nat) (hi : i < 256) :
    -(2 * B) < invnttLayerUnred (2 ^ (s + 1)) f i ∧ invnttLayerUnred (2 ^ (s + 1)) f i < 2 * B := by
  let len := 2 ^ (s + 1)
  have hprops : 0 < len ∧ 2 * len ∣ 256 ∧ 1 ≤ 256 / len ∧ 256 / len ≤ 128 := by
    have hcheck : checkTree (fun s' =>
        if s' < 7 then
          let l := 2 ^ (s' + 1)
          decide (0 < l ∧ 256 % (2 * l) = 0 ∧ 1 ≤ 256 / l ∧ 256 / l ≤ 128)
        else true) 0 3 = true := by decide
    have h := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
    simp only [hs, ↓reduceIte, decide_eq_true_eq] at h
    exact ⟨h.1, Nat.dvd_of_mod_eq_zero h.2.1, h.2.2.1, h.2.2.2⟩
  have hbound := block_end_le_256 len i hprops.1 hi hprops.2.1
  have hdm : i = i / (2 * len) * (2 * len) + i % (2 * len) := by
    rw [Nat.mul_comm]; exact (Nat.div_add_mod i (2 * len)).symm
  change -(2 * B) < invnttLayerUnred len f i ∧ invnttLayerUnred len f i < 2 * B
  unfold invnttLayerUnred
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i + len) hi2
    omega
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i - len) hi2
    have hk_lt : 256 / len - 1 - i / (2 * len) < 128 := by
      have h1 := hprops.2.2.1
      have h2 := hprops.2.2.2
      have h3 : 256 / len - 1 < 128 := by omega
      exact Nat.lt_of_le_of_lt (Nat.sub_le _ _) h3
    have hz := alienZetas_bounds_all (256 / len - 1 - i / (2 * len)) hk_lt
    have hprod := int_mul_bound (zetaAt (256 / len - 1 - i / (2 * len))) (f i - f (i - len))
      1664 (8 * Q) (by decide) hz.1 hz.2 (by omega) (by omega)
    have hm := montRed_bounds (zetaAt (256 / len - 1 - i / (2 * len)) * (f i - f (i - len)))
      (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)
    omega

/-- Generalized Barrett-reduced inverse NTT layer bound for unreduced inputs `|f j| < B` with `2*B <= 8*Q`:
    Barrett sum inputs are `< 8*Q = 26,632 < 2^15`, Montgomery inputs are `< 1664 * 8*Q < Q * 2^15`,
    and all outputs return strictly to `(-Q, Q)`. -/
theorem invnttLayer_bound_gen (s : Nat) (hs : s < 7) (f : Nat → Int) (B : Int)
    (hB : 2 * B ≤ 8 * Q)
    (hf : ∀ j < 256, -B < f j ∧ f j < B) (i : Nat) (hi : i < 256) :
    -Q < invnttLayer (2 ^ (s + 1)) f i ∧ invnttLayer (2 ^ (s + 1)) f i < Q := by
  let len := 2 ^ (s + 1)
  have hprops : 0 < len ∧ 2 * len ∣ 256 ∧ 1 ≤ 256 / len ∧ 256 / len ≤ 128 := by
    have hcheck : checkTree (fun s' =>
        if s' < 7 then
          let l := 2 ^ (s' + 1)
          decide (0 < l ∧ 256 % (2 * l) = 0 ∧ 1 ≤ 256 / l ∧ 256 / l ≤ 128)
        else true) 0 3 = true := by decide
    have h := checkTree_spec _ 0 3 hcheck s (Nat.zero_le s) (by omega)
    simp only [hs, ↓reduceIte, decide_eq_true_eq] at h
    exact ⟨h.1, Nat.dvd_of_mod_eq_zero h.2.1, h.2.2.1, h.2.2.2⟩
  have hbound := block_end_le_256 len i hprops.1 hi hprops.2.1
  have hdm : i = i / (2 * len) * (2 * len) + i % (2 * len) := by
    rw [Nat.mul_comm]; exact (Nat.div_add_mod i (2 * len)).symm
  change -Q < invnttLayer len f i ∧ invnttLayer len f i < Q
  unfold invnttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i + len) hi2
    have hb := barrettRed_bounds (f i + f (i + len)) (by unfold Q at *; omega) (by unfold Q at *; omega)
    unfold Q; omega
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i - len) hi2
    have hk_lt : 256 / len - 1 - i / (2 * len) < 128 := by
      have h1 := hprops.2.2.1
      have h2 := hprops.2.2.2
      have h3 : 256 / len - 1 < 128 := by omega
      exact Nat.lt_of_le_of_lt (Nat.sub_le _ _) h3
    have hz := alienZetas_bounds_all (256 / len - 1 - i / (2 * len)) hk_lt
    have hprod := int_mul_bound (zetaAt (256 / len - 1 - i / (2 * len))) (f i - f (i - len))
      1664 (8 * Q) (by decide) hz.1 hz.2 (by omega) (by omega)
    exact montRed_bounds (zetaAt (256 / len - 1 - i / (2 * len)) * (f i - f (i - len)))
      (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)

/-- Complete intermediate and output bounds for Alien's shipped 3-pass fused `invntt-at`
    (`invntt-pass1`/`invntt-r8-body`, `invntt-pass2`/`invntt-r4`, `invntt-pass3`):
    proves exact layer growth (`2q`, `4q`, `8q` before layer-8 Barrett, `2q`/`4q` in passes 2 and 3),
    zero Barrett or Montgomery overflow at every operation, and final output strictly in `(-q, q)`. -/
theorem invnttFused_bounds (f : Nat → Int) (hf : ∀ j < 256, -Q < f j ∧ f j < Q) (i : Nat) (hi : i < 256) :
    -(2 * Q) < invnttLayerUnred 2 f i ∧ invnttLayerUnred 2 f i < 2 * Q ∧
    -(4 * Q) < invnttLayerUnred 4 (invnttLayerUnred 2 f) i ∧
      invnttLayerUnred 4 (invnttLayerUnred 2 f) i < 4 * Q ∧
    -Q < invnttPass1 f i ∧ invnttPass1 f i < Q ∧
    -(2 * Q) < invnttLayerUnred 16 (invnttPass1 f) i ∧
      invnttLayerUnred 16 (invnttPass1 f) i < 2 * Q ∧
    -Q < invnttPass2 (invnttPass1 f) i ∧ invnttPass2 (invnttPass1 f) i < Q ∧
    -(2 * Q) < invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) i ∧
      invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) i < 2 * Q ∧
    -Q < invnttFused f i ∧ invnttFused f i < Q := by
  have b2 : ∀ j < 256, -(2 * Q) < invnttLayerUnred 2 f j ∧ invnttLayerUnred 2 f j < 2 * Q :=
    fun j hj => invnttLayerUnred_bound 0 (by decide) f Q (Int.le_refl Q) (by unfold Q; omega) hf j hj
  have b4 : ∀ j < 256, -(4 * Q) < invnttLayerUnred 4 (invnttLayerUnred 2 f) j ∧
      invnttLayerUnred 4 (invnttLayerUnred 2 f) j < 4 * Q := fun j hj => by
    have h := invnttLayerUnred_bound 1 (by decide) (invnttLayerUnred 2 f) (2 * Q)
      (by unfold Q; omega) (by unfold Q; omega) b2 j hj
    have heq : 2 ^ (1 + 1) = 4 := by decide
    rw [heq] at h; omega
  have bp1 : ∀ j < 256, -Q < invnttPass1 f j ∧ invnttPass1 f j < Q := fun j hj => by
    unfold invnttPass1
    have h := invnttLayer_bound_gen 2 (by decide) _ (4 * Q) (by unfold Q; omega) b4 j hj
    have heq : 2 ^ (2 + 1) = 8 := by decide
    rw [heq] at h; exact h
  have b16 : ∀ j < 256, -(2 * Q) < invnttLayerUnred 16 (invnttPass1 f) j ∧
      invnttLayerUnred 16 (invnttPass1 f) j < 2 * Q := fun j hj => by
    have h := invnttLayerUnred_bound 3 (by decide) (invnttPass1 f) Q
      (Int.le_refl Q) (by unfold Q; omega) bp1 j hj
    have heq : 2 ^ (3 + 1) = 16 := by decide
    rw [heq] at h; exact h
  have bp2 : ∀ j < 256, -Q < invnttPass2 (invnttPass1 f) j ∧ invnttPass2 (invnttPass1 f) j < Q := fun j hj => by
    unfold invnttPass2
    have h := invnttLayer_bound_gen 4 (by decide) _ (2 * Q) (by unfold Q; omega) b16 j hj
    have heq : 2 ^ (4 + 1) = 32 := by decide
    rw [heq] at h; exact h
  have b64 : ∀ j < 256, -(2 * Q) < invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) j ∧
      invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) j < 2 * Q := fun j hj => by
    have h := invnttLayerUnred_bound 5 (by decide) (invnttPass2 (invnttPass1 f)) Q
      (Int.le_refl Q) (by unfold Q; omega) bp2 j hj
    have heq : 2 ^ (5 + 1) = 64 := by decide
    rw [heq] at h; exact h
  have bp3 : -Q < invnttFused f i ∧ invnttFused f i < Q := by
    unfold invnttFused invnttPass3 invnttLayer128Fused
    by_cases hlt : i < 128
    · simp only [hlt, ↓reduceIte]
      have h1 := b64 i hi
      have h2 := b64 (i + 128) (by omega)
      have hprod := int_mul_bound F_INVNTT
        (invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) i +
         invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) (i + 128))
        1441 (4 * Q) (by decide)
        (by unfold F_INVNTT; omega) (by unfold F_INVNTT; omega) (by omega) (by omega)
      exact montRed_bounds _ (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)
    · simp only [hlt, ↓reduceIte]
      have h1 := b64 i hi
      have h2 := b64 (i - 128) (by omega)
      have hprod := int_mul_bound F_INVNTT_Z1
        (invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) i -
         invnttLayerUnred 64 (invnttPass2 (invnttPass1 f)) (i - 128))
        1397 (4 * Q) (by decide)
        (by unfold F_INVNTT_Z1; omega) (by unfold F_INVNTT_Z1; omega) (by omega) (by omega)
      exact montRed_bounds _ (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)
  exact ⟨(b2 i hi).1, (b2 i hi).2, (b4 i hi).1, (b4 i hi).2, (bp1 i hi).1, (bp1 i hi).2,
         (b16 i hi).1, (b16 i hi).2, (bp2 i hi).1, (bp2 i hi).2, (b64 i hi).1, (b64 i hi).2,
         bp3.1, bp3.2⟩

/-- `basemulPair` output lies strictly in `(-4600, 4600)` even for raw 12-bit inputs `|a|, |b| < 4096`
    (covering both canonical/NTT polynomials in `(-q, q)` and unchecked 12-bit decapsulation secret keys
    `s-hat` in `[0, 4095]`). -/
theorem basemulPair_bounds (a0 a1 b0 b1 z : Int)
    (ha0 : -4096 < a0 ∧ a0 < 4096) (ha1 : -4096 < a1 ∧ a1 < 4096)
    (hb0 : -4096 < b0 ∧ b0 < 4096) (hb1 : -4096 < b1 ∧ b1 < 4096)
    (hz : -1664 ≤ z ∧ z ≤ 1664) :
    -4600 < (basemulPair a0 a1 b0 b1 z).1 ∧ (basemulPair a0 a1 b0 b1 z).1 < 4600 ∧
    -4600 < (basemulPair a0 a1 b0 b1 z).2 ∧ (basemulPair a0 a1 b0 b1 z).2 < 4600 := by
  dsimp only [basemulPair]
  have p11 := int_mul_bound a1 b1 4096 4096 (by decide) (by omega) (by omega) (by omega) (by omega)
  have m11 := montRed_bounds (a1 * b1) (by unfold Q; omega) (by unfold Q; omega)
  have pz := int_mul_bound (montRed (a1 * b1)) z Q 1664 (by unfold Q; omega)
      (by omega) (by omega) hz.1 hz.2
  have mz := montRed_small (montRed (a1 * b1) * z) (by unfold Q at pz ⊢; omega) (by unfold Q at pz ⊢; omega)
  have p00 := int_mul_bound a0 b0 4096 4096 (by decide) (by omega) (by omega) (by omega) (by omega)
  have m00 := montRed_small (a0 * b0) (by unfold Q; omega) (by unfold Q; omega)
  have p01 := int_mul_bound a0 b1 4096 4096 (by decide) (by omega) (by omega) (by omega) (by omega)
  have m01 := montRed_small (a0 * b1) (by unfold Q; omega) (by unfold Q; omega)
  have p10 := int_mul_bound a1 b0 4096 4096 (by decide) (by omega) (by omega) (by omega) (by omega)
  have m10 := montRed_small (a1 * b0) (by unfold Q; omega) (by unfold Q; omega)
  omega

/-- Reference unreduced `k`-term accumulation of `basemulPair` (bound envelope `< 7q` for `k <= 4`).
    Shipped `basemul-acc-at` uses `basemulDeferred` for `k in {1, 3, 4}` (`bm-k3-row`, `bm-k3-col`,
    `bm-pairs-k{1,3,4}`) and `basemulGenAcc` (`bm-acc-term` + `bm-gen-loop`, per-step Barrett) for other `k`. -/
def basemulAcc (k : Nat) (a0 a1 b0 b1 : Nat → Int) (z : Int) : Int × Int :=
  match k with
  | 0 => (0, 0)
  | j + 1 =>
    let (acc0, acc1) := basemulAcc j a0 a1 b0 b1 z
    let (r0, r1) := basemulPair (a0 j) (a1 j) (b0 j) (b1 j) z
    (acc0 + r0, acc1 + r1)

/-- Reference unreduced accumulation bound for any rank `k <= 4`: even with unchecked 12-bit
    secret keys (`[0, 4095]`), the accumulator has magnitude at most `4600*k < 7q < 2^15`, so a
    final `barrett-red` has zero overflow and outputs in `[-1664, 1664]`. -/
theorem basemulAcc_bounds (k : Nat) (hk : k ≤ 4) (a0 a1 b0 b1 : Nat → Int) (z : Int)
    (ha0 : ∀ j < k, -4096 < a0 j ∧ a0 j < 4096) (ha1 : ∀ j < k, -4096 < a1 j ∧ a1 j < 4096)
    (hb0 : ∀ j < k, -4096 < b0 j ∧ b0 j < 4096) (hb1 : ∀ j < k, -4096 < b1 j ∧ b1 j < 4096)
    (hz : -1664 ≤ z ∧ z ≤ 1664) :
    -(7 * Q) < (basemulAcc k a0 a1 b0 b1 z).1 ∧ (basemulAcc k a0 a1 b0 b1 z).1 < 7 * Q ∧
    -(7 * Q) < (basemulAcc k a0 a1 b0 b1 z).2 ∧ (basemulAcc k a0 a1 b0 b1 z).2 < 7 * Q ∧
    -1664 ≤ barrettRed (basemulAcc k a0 a1 b0 b1 z).1 ∧ barrettRed (basemulAcc k a0 a1 b0 b1 z).1 ≤ 1664 ∧
    -1664 ≤ barrettRed (basemulAcc k a0 a1 b0 b1 z).2 ∧ barrettRed (basemulAcc k a0 a1 b0 b1 z).2 ≤ 1664 := by
  have hgen : ∀ m, m ≤ k →
      -(4600 * (m : Int)) ≤ (basemulAcc m a0 a1 b0 b1 z).1 ∧
      (basemulAcc m a0 a1 b0 b1 z).1 ≤ 4600 * (m : Int) ∧
      -(4600 * (m : Int)) ≤ (basemulAcc m a0 a1 b0 b1 z).2 ∧
      (basemulAcc m a0 a1 b0 b1 z).2 ≤ 4600 * (m : Int) := by
    intro m hm
    induction m with
    | zero => simp [basemulAcc]
    | succ j ih =>
      have ih' := ih (by omega)
      have hp := basemulPair_bounds (a0 j) (a1 j) (b0 j) (b1 j) z
        (ha0 j (by omega)) (ha1 j (by omega)) (hb0 j (by omega)) (hb1 j (by omega)) hz
      simp only [basemulAcc]
      omega
  have hm := hgen k (Nat.le_refl k)
  have hstrict : -(7 * Q) < (basemulAcc k a0 a1 b0 b1 z).1 ∧ (basemulAcc k a0 a1 b0 b1 z).1 < 7 * Q ∧
      -(7 * Q) < (basemulAcc k a0 a1 b0 b1 z).2 ∧ (basemulAcc k a0 a1 b0 b1 z).2 < 7 * Q := by
    unfold Q
    omega
  have hb0' := barrettRed_bounds (basemulAcc k a0 a1 b0 b1 z).1
    (by unfold Q at hstrict; omega) (by unfold Q at hstrict; omega)
  have hb1' := barrettRed_bounds (basemulAcc k a0 a1 b0 b1 z).2
    (by unfold Q at hstrict; omega) (by unfold Q at hstrict; omega)
  exact ⟨hstrict.1, hstrict.2.1, hstrict.2.2.1, hstrict.2.2.2, hb0'.1, hb0'.2, hb1'.1, hb1'.2⟩

/-- Exact inner product `sum_{j < k} a(j) * b(j)` used by Alien's deferred-reduction `bm-pairs-k{1,3,4}`
    and `bm-k3-{row,col}` fast paths in `lib/exp/crypto_mlkem_ntt.aln`. -/
def sumProd (k : Nat) (a b : Nat → Int) : Int :=
  match k with
  | 0 => 0
  | j + 1 => sumProd j a b + a j * b j

private theorem sumProd_bound (k : Nat) (a b : Nat → Int) (A B : Int) (hA : 0 ≤ A) (hB : 0 ≤ B)
    (ha : ∀ j < k, -A ≤ a j ∧ a j ≤ A) (hb : ∀ j < k, -B ≤ b j ∧ b j ≤ B) :
    -((k : Int) * (A * B)) ≤ sumProd k a b ∧ sumProd k a b ≤ (k : Int) * (A * B) := by
  induction k with
  | zero => simp [sumProd]
  | succ j ih =>
    have ih' := ih (fun i hi => ha i (by omega)) (fun i hi => hb i (by omega))
    have hp := int_mul_bound (a j) (b j) A B hA (ha j (by omega)).1 (ha j (by omega)).2
      (hb j (by omega)).1 (hb j (by omega)).2
    have hAB : 0 ≤ A * B := Int.mul_nonneg hA hB
    have hcast : ((j + 1 : Nat) : Int) * (A * B) = (j : Int) * (A * B) + A * B := by
      rw [Int.natCast_add, Int.natCast_one, Int.add_mul, Int.one_mul]
    simp only [sumProd]
    rw [hcast]
    omega

/-- Deferred-`mont-red` BaseCaseMultiply inner product from `bm-pairs-k1`, `bm-pairs-k3`, `bm-pairs-k4`,
    `bm-k3-row`, and `bm-k3-col` in `lib/exp/crypto_mlkem_ntt.aln`:
    `r0 = mont-red(s00 + mont-red(s11) * z)`, `r1 = mont-red(s01)`. -/
def basemulDeferred (k : Nat) (a0 a1 b0 b1 : Nat → Int) (z : Int) : Int × Int :=
  let s00 := sumProd k a0 b0
  let s11 := sumProd k a1 b1
  let s01 := sumProd k a0 b1 + sumProd k a1 b0
  (fxMontRed (fxAdd s00 (fxMul (fxMontRed s11) z)), fxMontRed s01)

/-- Exact `Z_q[X]/(X^2 - gamma)` inner-product congruence, zero 61-bit/Montgomery overflow, and tight
    `(-q, q)` output bounds for Alien's shipped deferred-`mont-red` `basemul-acc-at` (`k <= 4`),
    even with unchecked 12-bit decoded `a` (`|a| < 4096`) and NTT-domain `b` (`|b| < q`). -/
theorem basemulDeferred_spec (k : Nat) (hk : k ≤ 4) (a0 a1 b0 b1 : Nat → Int) (gamma z : Int)
    (ha0 : ∀ j < k, -4096 < a0 j ∧ a0 j < 4096) (ha1 : ∀ j < k, -4096 < a1 j ∧ a1 j < 4096)
    (hb0 : ∀ j < k, -Q < b0 j ∧ b0 j < Q) (hb1 : ∀ j < k, -Q < b1 j ∧ b1 j < Q)
    (hz : -1664 ≤ z ∧ z ≤ 1664) (hgz : (gamma * 65536) % Q = z % Q) :
    ((basemulDeferred k a0 a1 b0 b1 z).1 * 65536) % Q =
      (sumProd k a0 b0 + sumProd k a1 b1 * gamma) % Q ∧
    ((basemulDeferred k a0 a1 b0 b1 z).2 * 65536) % Q =
      (sumProd k a0 b1 + sumProd k a1 b0) % Q ∧
    -Q < (basemulDeferred k a0 a1 b0 b1 z).1 ∧ (basemulDeferred k a0 a1 b0 b1 z).1 < Q ∧
    -Q < (basemulDeferred k a0 a1 b0 b1 z).2 ∧ (basemulDeferred k a0 a1 b0 b1 z).2 < Q := by
  have h00 := sumProd_bound k a0 b0 4095 3328 (by decide) (by decide)
    (fun j hj => by have := ha0 j hj; omega) (fun j hj => by have := hb0 j hj; unfold Q at this; omega)
  have h11 := sumProd_bound k a1 b1 4095 3328 (by decide) (by decide)
    (fun j hj => by have := ha1 j hj; omega) (fun j hj => by have := hb1 j hj; unfold Q at this; omega)
  have h01a := sumProd_bound k a0 b1 4095 3328 (by decide) (by decide)
    (fun j hj => by have := ha0 j hj; omega) (fun j hj => by have := hb1 j hj; unfold Q at this; omega)
  have h10a := sumProd_bound k a1 b0 4095 3328 (by decide) (by decide)
    (fun j hj => by have := ha1 j hj; omega) (fun j hj => by have := hb0 j hj; unfold Q at this; omega)
  have hk4 : (k : Int) * (4095 * 3328 : Int) ≤ 4 * (4095 * 3328 : Int) := by omega
  have hs11_lo : -(Q * 32768) < sumProd k a1 b1 := by unfold Q; omega
  have hs11_hi : sumProd k a1 b1 < Q * 32768 := by unfold Q; omega
  have hm11_eq : fxMontRed (sumProd k a1 b1) = montRed (sumProd k a1 b1) :=
    fxMontRed_eq _ hs11_lo hs11_hi
  have hm11_bnd := montRed_bounds (sumProd k a1 b1) hs11_lo hs11_hi
  have hpz := int_mul_bound (montRed (sumProd k a1 b1)) z Q 1664 (by unfold Q; omega)
    (by omega) (by omega) hz.1 hz.2
  have hmul_eq : fxMul (montRed (sumProd k a1 b1)) z = montRed (sumProd k a1 b1) * z :=
    fxMul_eq _ _ (by unfold Q at hpz; omega) (by unfold Q at hpz; omega)
  have hadd_eq : fxAdd (sumProd k a0 b0) (montRed (sumProd k a1 b1) * z) =
      sumProd k a0 b0 + montRed (sumProd k a1 b1) * z :=
    fxAdd_eq _ _ (by unfold Q at hpz; omega) (by unfold Q at hpz; omega)
  have hr0_lo : -(Q * 32768) < sumProd k a0 b0 + montRed (sumProd k a1 b1) * z := by
    unfold Q at hpz ⊢; omega
  have hr0_hi : sumProd k a0 b0 + montRed (sumProd k a1 b1) * z < Q * 32768 := by
    unfold Q at hpz ⊢; omega
  have hr0_eq : fxMontRed (sumProd k a0 b0 + montRed (sumProd k a1 b1) * z) =
      montRed (sumProd k a0 b0 + montRed (sumProd k a1 b1) * z) :=
    fxMontRed_eq _ hr0_lo hr0_hi
  have hr0_bnd := montRed_bounds _ hr0_lo hr0_hi
  have hs01_lo : -(Q * 32768) < sumProd k a0 b1 + sumProd k a1 b0 := by unfold Q; omega
  have hs01_hi : sumProd k a0 b1 + sumProd k a1 b0 < Q * 32768 := by unfold Q; omega
  have hr1_eq : fxMontRed (sumProd k a0 b1 + sumProd k a1 b0) =
      montRed (sumProd k a0 b1 + sumProd k a1 b0) :=
    fxMontRed_eq _ hs01_lo hs01_hi
  have hr1_bnd := montRed_bounds _ hs01_lo hs01_hi
  have hsimp : basemulDeferred k a0 a1 b0 b1 z =
      (montRed (sumProd k a0 b0 + montRed (sumProd k a1 b1) * z),
       montRed (sumProd k a0 b1 + sumProd k a1 b0)) := by
    unfold basemulDeferred
    dsimp only
    rw [hm11_eq, hmul_eq, hadd_eq, hr0_eq, hr1_eq]
  rw [hsimp]
  have hc1 : (montRed (sumProd k a0 b1 + sumProd k a1 b0) * 65536) % Q =
      (sumProd k a0 b1 + sumProd k a1 b0) % Q := montRed_cong _
  have hc0 : (montRed (sumProd k a0 b0 + montRed (sumProd k a1 b1) * z) * 65536) % Q =
      (sumProd k a0 b0 + sumProd k a1 b1 * gamma) % Q := by
    rw [montRed_cong]
    have hprod_z : (montRed (sumProd k a1 b1) * z) % Q = (sumProd k a1 b1 * gamma) % Q := by
      have hm11_c : (montRed (sumProd k a1 b1) * 65536) % Q = (sumProd k a1 b1) % Q :=
        montRed_cong _
      calc (montRed (sumProd k a1 b1) * z) % Q
          = (montRed (sumProd k a1 b1) * (gamma * 65536)) % Q := by
              rw [Int.mul_emod, ← hgz, ← Int.mul_emod]
        _ = ((montRed (sumProd k a1 b1) * 65536) * gamma) % Q := by
              congr 1; rw [Int.mul_comm gamma 65536, ← Int.mul_assoc]
        _ = (sumProd k a1 b1 * gamma) % Q := by
              rw [Int.mul_emod, hm11_c, ← Int.mul_emod]
    rw [Int.add_emod, hprod_z, ← Int.add_emod]
  exact ⟨hc0, hc1, hr0_bnd.1, hr0_bnd.2, hr1_bnd.1, hr1_bnd.2⟩

/-- Exact model of Alien's general-`k` fallback `bm-gen-loop` + `bm-acc-term` (`k not in {1, 3, 4}`
    in `basemul-acc-at`): computes each single term via `basemulDeferred 1` and applies `barrettRed`
    after each addition. -/
def basemulGenAcc (k : Nat) (a0 a1 b0 b1 : Nat → Int) (z : Int) : Int × Int :=
  match k with
  | 0 => (0, 0)
  | 1 => basemulDeferred 1 a0 a1 b0 b1 z
  | j + 1 =>
    let (acc0, acc1) := basemulGenAcc j a0 a1 b0 b1 z
    let (r0, r1) := basemulDeferred 1 (fun _ => a0 j) (fun _ => a1 j) (fun _ => b0 j) (fun _ => b1 j) z
    (barrettRed (acc0 + r0), barrettRed (acc1 + r1))

/-- Exact congruence and zero-overflow bounds for `bm-gen-loop` + `bm-acc-term` for ANY `k >= 1`:
    every `barrettRed` input is in `(-2q, 2q) < 2^15`, and the output lies strictly in `(-q, q)`. -/
theorem basemulGenAcc_spec (k : Nat) (hk : 1 ≤ k) (a0 a1 b0 b1 : Nat → Int) (gamma z : Int)
    (ha0 : ∀ j < k, -4096 < a0 j ∧ a0 j < 4096) (ha1 : ∀ j < k, -4096 < a1 j ∧ a1 j < 4096)
    (hb0 : ∀ j < k, -Q < b0 j ∧ b0 j < Q) (hb1 : ∀ j < k, -Q < b1 j ∧ b1 j < Q)
    (hz : -1664 ≤ z ∧ z ≤ 1664) (hgz : (gamma * 65536) % Q = z % Q) :
    ((basemulGenAcc k a0 a1 b0 b1 z).1 * 65536) % Q =
      (sumProd k a0 b0 + sumProd k a1 b1 * gamma) % Q ∧
    ((basemulGenAcc k a0 a1 b0 b1 z).2 * 65536) % Q =
      (sumProd k a0 b1 + sumProd k a1 b0) % Q ∧
    -Q < (basemulGenAcc k a0 a1 b0 b1 z).1 ∧ (basemulGenAcc k a0 a1 b0 b1 z).1 < Q ∧
    -Q < (basemulGenAcc k a0 a1 b0 b1 z).2 ∧ (basemulGenAcc k a0 a1 b0 b1 z).2 < Q := by
  induction k with
  | zero => omega
  | succ m ih =>
    cases m with
    | zero =>
      exact basemulDeferred_spec 1 (by decide) a0 a1 b0 b1 gamma z ha0 ha1 hb0 hb1 hz hgz
    | succ j =>
      have ih' := ih (by omega)
        (fun i hi => ha0 i (by omega)) (fun i hi => ha1 i (by omega))
        (fun i hi => hb0 i (by omega)) (fun i hi => hb1 i (by omega))
      have hterm := basemulDeferred_spec 1 (by decide)
        (fun _ => a0 (j + 1)) (fun _ => a1 (j + 1)) (fun _ => b0 (j + 1)) (fun _ => b1 (j + 1))
        gamma z
        (fun _ _ => ha0 (j + 1) (by omega)) (fun _ _ => ha1 (j + 1) (by omega))
        (fun _ _ => hb0 (j + 1) (by omega)) (fun _ _ => hb1 (j + 1) (by omega)) hz hgz
      let r := basemulDeferred 1 (fun _ => a0 (j + 1)) (fun _ => a1 (j + 1))
        (fun _ => b0 (j + 1)) (fun _ => b1 (j + 1)) z
      let acc := basemulGenAcc (j + 1) a0 a1 b0 b1 z
      have hstep : basemulGenAcc (j + 2) a0 a1 b0 b1 z =
          (barrettRed (acc.1 + r.1), barrettRed (acc.2 + r.2)) := rfl
      rw [hstep]
      have hb0' := barrettRed_bounds (acc.1 + r.1)
        (by dsimp only [acc, r]; unfold Q at *; omega) (by dsimp only [acc, r]; unfold Q at *; omega)
      have hb1' := barrettRed_bounds (acc.2 + r.2)
        (by dsimp only [acc, r]; unfold Q at *; omega) (by dsimp only [acc, r]; unfold Q at *; omega)
      refine ⟨?_, ?_, by unfold Q; omega, by unfold Q; omega, by unfold Q; omega, by unfold Q; omega⟩
      · rw [Int.mul_emod, barrettRed_cong, ← Int.mul_emod, Int.add_mul, Int.add_emod,
            ih'.1, hterm.1, ← Int.add_emod]
        have hs00 : sumProd (j + 2) a0 b0 = sumProd (j + 1) a0 b0 + a0 (j + 1) * b0 (j + 1) := rfl
        have hs11 : sumProd (j + 2) a1 b1 = sumProd (j + 1) a1 b1 + a1 (j + 1) * b1 (j + 1) := rfl
        have hr00 : sumProd 1 (fun _ => a0 (j + 1)) (fun _ => b0 (j + 1)) = a0 (j + 1) * b0 (j + 1) := by
          simp [sumProd]
        have hr11 : sumProd 1 (fun _ => a1 (j + 1)) (fun _ => b1 (j + 1)) = a1 (j + 1) * b1 (j + 1) := by
          simp [sumProd]
        rw [hs00, hs11, hr00, hr11, Int.add_mul]
        congr 1; omega
      · rw [Int.mul_emod, barrettRed_cong, ← Int.mul_emod, Int.add_mul, Int.add_emod,
            ih'.2.1, hterm.2.1, ← Int.add_emod]
        have hs01 : sumProd (j + 2) a0 b1 = sumProd (j + 1) a0 b1 + a0 (j + 1) * b1 (j + 1) := rfl
        have hs10 : sumProd (j + 2) a1 b0 = sumProd (j + 1) a1 b0 + a1 (j + 1) * b0 (j + 1) := rfl
        have hr01 : sumProd 1 (fun _ => a0 (j + 1)) (fun _ => b1 (j + 1)) = a0 (j + 1) * b1 (j + 1) := by
          simp [sumProd]
        have hr10 : sumProd 1 (fun _ => a1 (j + 1)) (fun _ => b0 (j + 1)) = a1 (j + 1) * b0 (j + 1) := by
          simp [sumProd]
        rw [hs01, hs10, hr01, hr10]
        congr 1; omega

/-! ## Section 5: Division-Free Barrett `Compress_d` / `Decompress_d` (anti-KyberSlash!) -/

/-- Exact division-free Barrett quotient `(y * 330282857) >> 40 = y / 3329` for ALL `y < 346,086,168`. -/
theorem barrett_div_q_exact (y : Nat) (hy : y < 346086168) :
    (y * COMPRESS_M) / 2 ^ 40 = y / 3329 := by
  unfold COMPRESS_M
  omega

/-- `346,086,168` is the exact tight boundary where the Barrett multiply-shift first diverges. -/
theorem barrett_div_q_tight :
    (346086168 * COMPRESS_M) / 2 ^ 40 ≠ 346086168 / 3329 := by
  decide

/-- FIPS 203 `Compress_d(x) = round((2^d / q) * x) mod 2^d` for canonical `x in [0, q)`. -/
def compressD (x d : Nat) : Nat :=
  ((x * 2 ^ d + 1664) / 3329) % 2 ^ d

/-- FIPS 203 `Decompress_d(y) = round((q / 2^d) * y)` for `y in [0, 2^d)`. -/
def decompressD (y d : Nat) : Nat :=
  (y * 3329 + 2 ^ (d - 1)) / 2 ^ d

/-- Exact Alien fixnum model of `(compress-d x d)` from `lib/exp/crypto_mlkem_ntt.aln`. -/
def fxCompressD (x : Int) (d : Nat) : Int :=
  fxAnd (fxShr (fxMul (fxAdd (fxShl x d) 1664) (COMPRESS_M : Int)) 40)
    (fxSub (fxShl 1 d) 1)

/-- Exact Alien fixnum model of `(decompress-d y d)` from `lib/exp/crypto_mlkem_ntt.aln`. -/
def fxDecompressD (y : Int) (d : Nat) : Int :=
  fxShr (fxAdd (fxMul y Q) (fxShl 1 (d - 1))) d

/-- Exact FIPS rounding identity: `floor((2 * a + 3329) / (2 * 3329)) = floor((a + 1664) / 3329)`. -/
theorem fips_round_div_q (a : Nat) : (2 * a + 3329) / (2 * 3329) = (a + 1664) / 3329 := by
  omega

/-- Alien's division-free `fxCompressD` matches FIPS 203 `compressD` for all `x < 3329` and `1 <= d <= 11`,
    with zero 61-bit fixnum overflow and zero division instructions. -/
theorem fxCompressD_eq_fips (x d : Nat) (hx : x < 3329) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    fxCompressD (x : Int) d = (compressD x d : Int) := by
  have hp : 2 ^ d ≤ 2 ^ 11 := Nat.pow_le_pow_right (by decide) hd2
  have hmul : x * 2 ^ d ≤ 3328 * 2048 := Nat.mul_le_mul (by omega) hp
  have hy_lt : x * 2 ^ d + 1664 < 346086168 := by omega
  have hprod_lt : (x * 2 ^ d + 1664) * COMPRESS_M < 2 ^ 60 := by
    have h1 : (x * 2 ^ d + 1664) * COMPRESS_M < 346086168 * COMPRESS_M :=
      Nat.mul_lt_mul_of_pos_right hy_lt (by unfold COMPRESS_M; decide)
    have h2 : 346086168 * COMPRESS_M < 2 ^ 60 := by unfold COMPRESS_M; decide
    exact Nat.lt_trans h1 h2
  have hpow_int : (2 : Int) ^ d = ((2 ^ d : Nat) : Int) := (Int.natCast_pow 2 d).symm
  have hcast1 : (x : Int) * (2 : Int) ^ d = ((x * 2 ^ d : Nat) : Int) := by
    rw [hpow_int]; exact (Int.natCast_mul x (2 ^ d)).symm
  unfold fxCompressD compressD
  rw [fxShl_eq (x : Int) d (by rw [hcast1]; omega) (by rw [hcast1]; omega), hcast1]
  rw [fxAdd_eq _ 1664 (by omega) (by omega)]
  have hcast2 : ((x * 2 ^ d : Nat) : Int) + 1664 = ((x * 2 ^ d + 1664 : Nat) : Int) := by omega
  rw [hcast2]
  have hcast3 : ((x * 2 ^ d + 1664 : Nat) : Int) * (COMPRESS_M : Int) =
      (((x * 2 ^ d + 1664) * COMPRESS_M : Nat) : Int) := (Int.natCast_mul _ _).symm
  rw [fxMul_eq _ (COMPRESS_M : Int) (by rw [hcast3]; omega) (by rw [hcast3]; omega), hcast3]
  unfold fxShr
  have hshr : (((x * 2 ^ d + 1664) * COMPRESS_M : Nat) : Int) / ((2 : Int) ^ 40) =
      ((((x * 2 ^ d + 1664) * COMPRESS_M) / 2 ^ 40 : Nat) : Int) := by
    rw [show (2 : Int) ^ 40 = ((2 ^ 40 : Nat) : Int) by decide]
    exact (Int.natCast_ediv _ _).symm
  rw [hshr, barrett_div_q_exact (x * 2 ^ d + 1664) hy_lt]
  have hpI : ((2 ^ d : Nat) : Int) ≤ 2048 := Int.ofNat_le.mpr hp
  have hpI0 : (0 : Int) ≤ ((2 ^ d : Nat) : Int) := Int.natCast_nonneg (2 ^ d)
  have h1 : (1 : Int) * (2 : Int) ^ d = ((2 ^ d : Nat) : Int) := by
    rw [Int.one_mul, hpow_int]
  have h1lo : -(2 ^ 60 : Int) ≤ (1 : Int) * (2 : Int) ^ d := by rw [h1]; omega
  have h1hi : (1 : Int) * (2 : Int) ^ d < 2 ^ 60 := by rw [h1]; omega
  rw [fxShl_eq 1 d h1lo h1hi, h1]
  have hsublo : -(2 ^ 60 : Int) ≤ ((2 ^ d : Nat) : Int) - 1 := by omega
  have hsubhi : ((2 ^ d : Nat) : Int) - 1 < 2 ^ 60 := by omega
  rw [fxSub_eq _ 1 hsublo hsubhi]
  have hmask : ((2 ^ d : Nat) : Int) - 1 = ((2 ^ d - 1 : Nat) : Int) := by
    have : 1 ≤ 2 ^ d := Nat.two_pow_pos d
    omega
  rw [hmask]
  exact fxAnd_mask_nat ((x * 2 ^ d + 1664) / 3329) d (by omega) (by omega)

/-- Alien's `fxDecompressD` matches FIPS 203 `decompressD` and stays strictly below `3329`, zero overflow. -/
theorem fxDecompressD_eq_fips (y d : Nat) (hy : y < 2 ^ d) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    fxDecompressD (y : Int) d = (decompressD y d : Int) ∧ decompressD y d < 3329 := by
  have hp : 2 ^ d ≤ 2 ^ 11 := Nat.pow_le_pow_right (by decide) hd2
  have hp1 : 2 ^ (d - 1) ≤ 2 ^ 10 := Nat.pow_le_pow_right (by decide) (by omega)
  have hhalf : 2 * 2 ^ (d - 1) = 2 ^ d := by
    conv => rhs; rw [show d = (d - 1) + 1 by omega, Nat.pow_succ, Nat.mul_comm]
  constructor
  · unfold fxDecompressD decompressD Q fxShr
    have hpow_d : (2 : Int) ^ d = ((2 ^ d : Nat) : Int) := (Int.natCast_pow 2 d).symm
    have hpow_d1 : (2 : Int) ^ (d - 1) = ((2 ^ (d - 1) : Nat) : Int) := (Int.natCast_pow 2 (d - 1)).symm
    have h1 : (1 : Int) * (2 : Int) ^ (d - 1) = ((2 ^ (d - 1) : Nat) : Int) := by
      rw [Int.one_mul, hpow_d1]
    rw [fxMul_eq (y : Int) 3329 (by omega) (by omega)]
    rw [fxShl_eq 1 (d - 1) (by rw [h1]; omega) (by rw [h1]; omega), h1]
    have hm : (y : Int) * 3329 = ((y * 3329 : Nat) : Int) := (Int.natCast_mul y 3329).symm
    rw [hm, fxAdd_eq _ _ (by omega) (by omega)]
    have ha : ((y * 3329 : Nat) : Int) + ((2 ^ (d - 1) : Nat) : Int) =
        ((y * 3329 + 2 ^ (d - 1) : Nat) : Int) := by omega
    rw [ha, hpow_d]
    exact (Int.natCast_ediv _ _).symm
  · unfold decompressD
    have hle : y * 3329 + 2 ^ (d - 1) < 2 ^ d * 3329 := by
      have h1 : (y + 1) * 3329 ≤ 2 ^ d * 3329 := Nat.mul_le_mul_right 3329 (by omega)
      rw [Nat.add_mul, Nat.one_mul] at h1
      omega
    exact Nat.div_lt_of_lt_mul hle

/-- Circular distance modulo `q = 3329`: `d_q(a, b) = min((a - b) mod q, (b - a) mod q)`. -/
def distQ (a b : Nat) : Nat :=
  min ((a + Q_NAT - b % Q_NAT) % Q_NAT) ((b + Q_NAT - a % Q_NAT) % Q_NAT)

/-- `round(q / 2^(d+1))` as an exact natural number. -/
def roundQDivPow (d : Nat) : Nat :=
  (Q_NAT + 2 ^ d) / 2 ^ (d + 1)

theorem roundQDivPow_values :
    roundQDivPow 1 = 832 ∧ roundQDivPow 4 = 104 ∧ roundQDivPow 5 = 52 ∧
    roundQDivPow 10 = 2 ∧ roundQDivPow 11 = 1 := by
  decide

private theorem distQ_le_of_bounds (a b k : Nat) (ha : a < 3329) (hb : b < 3329)
    (h : (a ≤ b ∧ b - a ≤ k) ∨ (b ≤ a ∧ a - b ≤ k) ∨ (a + 3329 - b ≤ k) ∨ (b + 3329 - a ≤ k)) :
    distQ a b ≤ k := by
  unfold distQ Q_NAT
  have hma : a % 3329 = a := Nat.mod_eq_of_lt ha
  have hmb : b % 3329 = b := Nat.mod_eq_of_lt hb
  rw [hma, hmb]
  rcases h with ⟨h1, h2⟩ | ⟨h1, h2⟩ | h3 | h4
  · exact Nat.le_trans (Nat.min_le_right _ _) (by
      have : (b + 3329 - a) % 3329 = b - a := by omega
      omega)
  · exact Nat.le_trans (Nat.min_le_left _ _) (by
      have : (a + 3329 - b) % 3329 = a - b := by omega
      omega)
  · exact Nat.le_trans (Nat.min_le_left _ _) (by
      have : (a + 3329 - b) % 3329 ≤ a + 3329 - b := Nat.mod_le _ _
      omega)
  · exact Nat.le_trans (Nat.min_le_right _ _) (by
      have : (b + 3329 - a) % 3329 ≤ b + 3329 - a := Nat.mod_le _ _
      omega)

/-- v4.1 circular-distance bound for `d = 1`: `d_q(Decompress_1(Compress_1(x)), x) <= 832`. -/
theorem compress_decompress_dist_d1 (x : Nat) (hx : x < 3329) :
    distQ (decompressD (compressD x 1) 1) x ≤ roundQDivPow 1 := by
  apply distQ_le_of_bounds _ _ _ (fxDecompressD_eq_fips _ 1 (Nat.mod_lt _ (by decide)) (by decide) (by decide)).2 hx
  by_cases hwrap : (x * 2 ^ 1 + 1664) / 3329 = 2 ^ 1
  · right; right; left; unfold decompressD roundQDivPow Q_NAT; omega
  · have hmod : (x * 2 ^ 1 + 1664) / 3329 % 2 ^ 1 = (x * 2 ^ 1 + 1664) / 3329 := Nat.mod_eq_of_lt (by omega)
    rw [hmod]
    by_cases hle : decompressD ((x * 2 ^ 1 + 1664) / 3329) 1 ≤ x
    · left; refine ⟨hle, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega
    · right; left; refine ⟨by omega, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega

/-- v4.1 circular-distance bound for `d = 4`: `d_q(Decompress_4(Compress_4(x)), x) <= 104`. -/
theorem compress_decompress_dist_d4 (x : Nat) (hx : x < 3329) :
    distQ (decompressD (compressD x 4) 4) x ≤ roundQDivPow 4 := by
  apply distQ_le_of_bounds _ _ _ (fxDecompressD_eq_fips _ 4 (Nat.mod_lt _ (by decide)) (by decide) (by decide)).2 hx
  by_cases hwrap : (x * 2 ^ 4 + 1664) / 3329 = 2 ^ 4
  · right; right; left; unfold decompressD roundQDivPow Q_NAT; omega
  · have hmod : (x * 2 ^ 4 + 1664) / 3329 % 2 ^ 4 = (x * 2 ^ 4 + 1664) / 3329 := Nat.mod_eq_of_lt (by omega)
    rw [hmod]
    by_cases hle : decompressD ((x * 2 ^ 4 + 1664) / 3329) 4 ≤ x
    · left; refine ⟨hle, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega
    · right; left; refine ⟨by omega, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega

/-- v4.1 circular-distance bound for `d = 5`: `d_q(Decompress_5(Compress_5(x)), x) <= 52`. -/
theorem compress_decompress_dist_d5 (x : Nat) (hx : x < 3329) :
    distQ (decompressD (compressD x 5) 5) x ≤ roundQDivPow 5 := by
  apply distQ_le_of_bounds _ _ _ (fxDecompressD_eq_fips _ 5 (Nat.mod_lt _ (by decide)) (by decide) (by decide)).2 hx
  by_cases hwrap : (x * 2 ^ 5 + 1664) / 3329 = 2 ^ 5
  · right; right; left; unfold decompressD roundQDivPow Q_NAT; omega
  · have hmod : (x * 2 ^ 5 + 1664) / 3329 % 2 ^ 5 = (x * 2 ^ 5 + 1664) / 3329 := Nat.mod_eq_of_lt (by omega)
    rw [hmod]
    by_cases hle : decompressD ((x * 2 ^ 5 + 1664) / 3329) 5 ≤ x
    · left; refine ⟨hle, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega
    · right; left; refine ⟨by omega, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega

/-- v4.1 circular-distance bound for `d = 10`: `d_q(Decompress_10(Compress_10(x)), x) <= 2`. -/
theorem compress_decompress_dist_d10 (x : Nat) (hx : x < 3329) :
    distQ (decompressD (compressD x 10) 10) x ≤ roundQDivPow 10 := by
  apply distQ_le_of_bounds _ _ _ (fxDecompressD_eq_fips _ 10 (Nat.mod_lt _ (by decide)) (by decide) (by decide)).2 hx
  by_cases hwrap : (x * 2 ^ 10 + 1664) / 3329 = 2 ^ 10
  · right; right; left; unfold decompressD roundQDivPow Q_NAT; omega
  · have hmod : (x * 2 ^ 10 + 1664) / 3329 % 2 ^ 10 = (x * 2 ^ 10 + 1664) / 3329 := Nat.mod_eq_of_lt (by omega)
    rw [hmod]
    by_cases hle : decompressD ((x * 2 ^ 10 + 1664) / 3329) 10 ≤ x
    · left; refine ⟨hle, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega
    · right; left; refine ⟨by omega, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega

/-- v4.1 circular-distance bound for `d = 11`: `d_q(Decompress_11(Compress_11(x)), x) <= 1`. -/
theorem compress_decompress_dist_d11 (x : Nat) (hx : x < 3329) :
    distQ (decompressD (compressD x 11) 11) x ≤ roundQDivPow 11 := by
  apply distQ_le_of_bounds _ _ _ (fxDecompressD_eq_fips _ 11 (Nat.mod_lt _ (by decide)) (by decide) (by decide)).2 hx
  by_cases hwrap : (x * 2 ^ 11 + 1664) / 3329 = 2 ^ 11
  · right; right; left; unfold decompressD roundQDivPow Q_NAT; omega
  · have hmod : (x * 2 ^ 11 + 1664) / 3329 % 2 ^ 11 = (x * 2 ^ 11 + 1664) / 3329 := Nat.mod_eq_of_lt (by omega)
    rw [hmod]
    by_cases hle : decompressD ((x * 2 ^ 11 + 1664) / 3329) 11 ≤ x
    · left; refine ⟨hle, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega
    · right; left; refine ⟨by omega, ?_⟩; unfold decompressD at hle ⊢; unfold roundQDivPow Q_NAT; omega

/-- Combined v4.1 circular-distance bound for all FIPS 203 ML-KEM-768/1024 compression parameters
    `d in {1, 4, 5, 10, 11}` and every canonical `x in [0, 3328]`. -/
theorem compress_decompress_circular_dist (x d : Nat) (hx : x < 3329)
    (hd : d = 1 ∨ d = 4 ∨ d = 5 ∨ d = 10 ∨ d = 11) :
    distQ (decompressD (compressD x d) d) x ≤ roundQDivPow d := by
  rcases hd with rfl | rfl | rfl | rfl | rfl
  · exact compress_decompress_dist_d1 x hx
  · exact compress_decompress_dist_d4 x hx
  · exact compress_decompress_dist_d5 x hx
  · exact compress_decompress_dist_d10 x hx
  · exact compress_decompress_dist_d11 x hx

/-! ## Section 6: FIPS 203 S7.2 Encapsulation Key Modulus Check, S7.3 Lengths & Hybrid Combiner -/

/-- Exact Alien branch-free indicator `(fxand (fxshr (fx- 3328 x) 60) 1)` from `ge-q-loop`. -/
def fxIsGeQ (x : Int) : Int :=
  fxAnd (fxShr (fxSub 3328 x) 60) 1

theorem fxIsGeQ_spec (x : Nat) (hx : x < 4096) :
    fxIsGeQ (x : Int) = if x ≥ 3329 then 1 else 0 := by
  unfold fxIsGeQ fxShr
  rw [fxSub_eq 3328 (x : Int) (by omega) (by omega)]
  by_cases hge : x ≥ 3329
  · have hshr : (3328 - (x : Int)) / (2 ^ 60 : Int) = -1 := by omega
    have hand : fxAnd (-1) 1 = 1 := fxAnd_neg1_small 1 (by omega)
    simp only [hshr, hand, hge, ↓reduceIte]
  · have hshr : (3328 - (x : Int)) / (2 ^ 60 : Int) = 0 := by omega
    simp only [hshr, fxAnd_zero_left 1, hge, ↓reduceIte]

/-- Mathematical count of 12-bit decoded coefficients at or above the modulus. -/
def countGeQ : List Nat → Nat
  | [] => 0
  | c :: cs => (if c ≥ 3329 then 1 else 0) + countGeQ cs

theorem countGeQ_zero_iff (cs : List Nat) :
    countGeQ cs = 0 ↔ ∀ c ∈ cs, c < 3329 := by
  induction cs with
  | nil => simp [countGeQ]
  | cons c cs ih =>
    simp only [countGeQ, List.mem_cons]
    constructor
    · intro h x hx
      rcases hx with rfl | hmem
      · split at h <;> omega
      · exact ih.mp (by split at h <;> omega) x hmem
    · intro h
      have hc : c < 3329 := h c (Or.inl rfl)
      have hcs : countGeQ cs = 0 := ih.mpr (fun x hx => h x (Or.inr hx))
      split <;> omega

/-- Tail accumulator for Alien's `ge-q-loop` on a decoded coefficient slice. -/
def fxCountGeQLoop : List Nat → Int → Int
  | [], acc => acc
  | c :: cs, acc => fxCountGeQLoop cs (fxAdd acc (fxIsGeQ (c : Int)))

/-- The accumulator cannot wrap if there is room to count every remaining coefficient. -/
theorem fxCountGeQLoop_eq (cs : List Nat) (acc : Int) (hacc : 0 ≤ acc)
    (hroom : acc + (cs.length : Int) < 2 ^ 60) (h12 : ∀ c ∈ cs, c < 4096) :
    fxCountGeQLoop cs acc = acc + (countGeQ cs : Int) := by
  induction cs generalizing acc with
  | nil => simp [fxCountGeQLoop, countGeQ]
  | cons c cs ih =>
    simp only [List.length_cons, Int.natCast_add, Int.natCast_one] at hroom
    have h12c := h12 c (by simp)
    have h12cs : ∀ x ∈ cs, x < 4096 := fun x hx => h12 x (List.mem_cons_of_mem _ hx)
    simp only [fxCountGeQLoop, countGeQ, fxIsGeQ_spec c h12c]
    by_cases hc : c ≥ 3329 <;> simp only [hc, ↓reduceIte, Int.natCast_add, Int.natCast_one,
      Int.natCast_zero] <;> rw [fxAdd_eq _ _ (by omega) (by omega), ih _ (by omega) (by omega) h12cs] <;> omega

/-- `ByteDecode_12` closed-form specification: unpack 3 bytes into two 12-bit little-endian coefficients. -/
def byteDecode12 : List Nat → List Nat
  | b0 :: b1 :: b2 :: rest =>
    (b0 % 256 + (b1 % 16) * 256) :: ((b1 / 16) % 16 + (b2 % 256) * 16) :: byteDecode12 rest
  | _ => []

/-- `ByteEncode_12` closed-form specification: pack two 12-bit coefficients into 3 bytes. -/
def byteEncode12 : List Nat → List Nat
  | c0 :: c1 :: rest =>
    (c0 % 256) :: ((c0 / 256) % 16 + (c1 % 16) * 16) :: ((c1 / 16) % 256) :: byteEncode12 rest
  | _ => []

private theorem nat_or_mul_two_pow (a b k : Nat) (ha : a < 2 ^ k) :
    a ||| (b * 2 ^ k) = a + b * 2 ^ k := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_or]
  have hshl : (b * 2 ^ k).testBit i = (decide (k ≤ i) && b.testBit (i - k)) := by
    rw [← Nat.shiftLeft_eq]
    rw [Nat.testBit_shiftLeft]
  rw [hshl]
  by_cases hi : i < k
  · have hge : ¬(k ≤ i) := by omega
    simp only [hge, decide_false, Bool.false_and, Bool.or_false]
    have hdiv : (a + b * 2 ^ k) / 2 ^ i = a / 2 ^ i + b * 2 ^ (k - i) := by
      have hsplit : b * 2 ^ k = (b * 2 ^ (k - i)) * 2 ^ i := by
        rw [Nat.mul_assoc, ← Nat.pow_add, Nat.sub_add_cancel (by omega)]
      rw [hsplit, Nat.add_mul_div_right _ _ (Nat.two_pow_pos i)]
    have hev : (b * 2 ^ (k - i)) % 2 = 0 := by
      have h2 : 2 ^ (k - i) = 2 ^ (k - i - 1) * 2 := by
        have hk : k - i = (k - i - 1) + 1 := by omega
        conv => lhs; rw [hk]
        exact Nat.pow_succ 2 (k - i - 1)
      rw [h2, ← Nat.mul_assoc]
      exact Nat.mul_mod_left _ 2
    rw [Nat.testBit_eq_decide_div_mod_eq, Nat.testBit_eq_decide_div_mod_eq, hdiv]
    have hmod : (a / 2 ^ i + b * 2 ^ (k - i)) % 2 = (a / 2 ^ i) % 2 := by omega
    rw [hmod]
  · have hge : k ≤ i := by omega
    have ha0 : a.testBit i = false := Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le ha (Nat.pow_le_pow_right (by decide) hge))
    simp only [hge, decide_true, Bool.true_and, ha0, Bool.false_or]
    have hdiv : (a + b * 2 ^ k) / 2 ^ i = b / 2 ^ (i - k) := by
      have hsplit : 2 ^ i = 2 ^ k * 2 ^ (i - k) := by
        rw [← Nat.pow_add, Nat.add_sub_cancel' hge]
      rw [hsplit, ← Nat.div_div_eq_div_mul]
      rw [Nat.add_mul_div_right _ _ (Nat.two_pow_pos k), Nat.div_eq_of_lt ha, Nat.zero_add]
    rw [Nat.testBit_eq_decide_div_mod_eq, Nat.testBit_eq_decide_div_mod_eq, hdiv]

/-- Exact bit-accumulator step loop for `enc-loop` from `lib/exp/crypto_mlkem_ntt.aln` (including `cadd-q`
    and fixnum `fxAnd`, `fxShl`, `fxOr`, `fxShr`), structurally recursive on step budget `fuel`. -/
def fxEncLoopFuel : Nat → List Int → Nat → Nat → Int → Nat → List Nat
  | 0, _, _, _, _, _ => []
  | fuel + 1, cs, d, mask, acc, nb =>
    if 8 ≤ nb then
      (fxAnd acc 255).toNat :: fxEncLoopFuel fuel cs d mask (fxShr acc 8) (nb - 8)
    else
      match cs with
      | [] => []
      | c :: rest =>
        let v := fxAnd (fxCaddQ c) (mask : Int)
        let acc' := fxOr acc (fxShl v nb)
        fxEncLoopFuel fuel rest d mask acc' (nb + d)

/-- `enc-loop` entry point with sufficient step budget (`cs.length * (d + 1) + 1`). -/
def fxEncLoop (cs : List Int) (d mask : Nat) : List Nat :=
  fxEncLoopFuel (cs.length * (d + 1) + 1) cs d mask 0 0

/-- Exact bit-accumulator step loop for `dec-loop` from `lib/exp/crypto_mlkem_ntt.aln` (with fixnum
    `fxShl`, `fxOr`, `fxAnd`, `fxShr`), structurally recursive on step budget `fuel`. -/
def fxDecLoopFuel : Nat → List Nat → Nat → Nat → Nat → Int → Nat → List Nat
  | 0, _, _, _, _, _, _ => []
  | fuel + 1, bs, n, d, mask, acc, nb =>
    if n = 0 then []
    else if nb < d then
      match bs with
      | [] => []
      | b :: rest =>
        fxDecLoopFuel fuel rest n d mask (fxOr acc (fxShl (b : Int) nb)) (nb + 8)
    else
      (fxAnd acc (mask : Int)).toNat :: fxDecLoopFuel fuel bs (n - 1) d mask (fxShr acc d) (nb - d)

/-- `dec-loop` entry point with sufficient step budget (`n + bs.length + 1`). -/
def fxDecLoop (bs : List Nat) (n d mask : Nat) : List Nat :=
  fxDecLoopFuel (n + bs.length + 1) bs n d mask 0 0

private theorem fxShl_nat_small (a n : Nat) (h : a * 2 ^ n < 2 ^ 60) :
    fxShl (a : Int) n = ((a * 2 ^ n : Nat) : Int) := by
  have hcast : (a : Int) * (2 ^ n : Int) = ((a * 2 ^ n : Nat) : Int) := by
    rw [show (2 ^ n : Int) = ((2 ^ n : Nat) : Int) from (Int.natCast_pow 2 n).symm]
    exact (Int.natCast_mul a (2 ^ n)).symm
  rw [fxShl_eq (a : Int) n (by rw [hcast]; omega) (by rw [hcast]; omega), hcast]

private theorem fxShr_nat (a n : Nat) :
    fxShr (a : Int) n = ((a / 2 ^ n : Nat) : Int) := by
  unfold fxShr
  rw [show (2 ^ n : Int) = ((2 ^ n : Nat) : Int) from (Int.natCast_pow 2 n).symm]
  exact (Int.natCast_ediv a (2 ^ n)).symm

private theorem fxOr_zero_left_nat (a : Nat) (ha : a < 2 ^ 60) :
    fxOr 0 (a : Int) = (a : Int) := by
  have h := fxOr_nat_small 0 a (by decide) ha
  rw [Nat.zero_or, Int.natCast_zero] at h
  exact h

private theorem fxAnd_255_nat (a : Nat) (ha : a < 2 ^ 60) :
    (fxAnd (a : Int) 255).toNat = a % 256 := by
  rw [show (255 : Int) = ((2 ^ 8 - 1 : Nat) : Int) by decide,
      fxAnd_mask_nat a 8 ha (by decide), Int.toNat_natCast]

private theorem fxAnd_4095_nat (a : Nat) (ha : a < 2 ^ 60) :
    (fxAnd (a : Int) 4095).toNat = a % 4096 := by
  rw [show (4095 : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide,
      fxAnd_mask_nat a 12 ha (by decide), Int.toNat_natCast]

private theorem fxOr_mul_two_pow (a b k : Nat) (ha : a < 2 ^ k) (hb : b * 2 ^ k < 2 ^ 60) (hk : k ≤ 60) :
    fxOr (a : Int) ((b * 2 ^ k : Nat) : Int) = ((a + b * 2 ^ k : Nat) : Int) := by
  have ha60 : a < 2 ^ 60 := Nat.lt_of_lt_of_le ha (Nat.pow_le_pow_right (by decide) hk)
  rw [fxOr_nat_small a (b * 2 ^ k) ha60 hb, nat_or_mul_two_pow a b k ha]

private theorem fxEncLoopFuel_step (fuel : Nat) (cs : List Int) (d mask : Nat) (acc : Int) (nb : Nat) :
    fxEncLoopFuel (fuel + 1) cs d mask acc nb =
      if 8 ≤ nb then
        (fxAnd acc 255).toNat :: fxEncLoopFuel fuel cs d mask (fxShr acc 8) (nb - 8)
      else
        match cs with
        | [] => []
        | c :: rest =>
          let v := fxAnd (fxCaddQ c) (mask : Int)
          let acc' := fxOr acc (fxShl v nb)
          fxEncLoopFuel fuel rest d mask acc' (nb + d) := rfl

private theorem fxDecLoopFuel_step (fuel : Nat) (bs : List Nat) (n d mask : Nat) (acc : Int) (nb : Nat) :
    fxDecLoopFuel (fuel + 1) bs n d mask acc nb =
      if n = 0 then []
      else if nb < d then
        match bs with
        | [] => []
        | b :: rest =>
          fxDecLoopFuel fuel rest n d mask (fxOr acc (fxShl (b : Int) nb)) (nb + 8)
      else
        (fxAnd acc (mask : Int)).toNat :: fxDecLoopFuel fuel bs (n - 1) d mask (fxShr acc d) (nb - d) := rfl

private theorem fxEncPair12 (v0 v1 : Nat) (hv0 : v0 < 3329) (hv1 : v1 < 3329)
    (f' : Nat) (c0 c1 : Int) (rest : List Int)
    (hc0 : fxCaddQ c0 = (v0 : Int)) (hc1 : fxCaddQ c1 = (v1 : Int)) :
    fxEncLoopFuel (f' + 5) (c0 :: c1 :: rest) 12 4095 0 0 =
      (v0 % 256) :: ((v0 / 256) % 16 + (v1 % 16) * 16) :: ((v1 / 16) % 256) ::
        fxEncLoopFuel f' rest 12 4095 0 0 := by
  -- Prove all pure Nat arithmetic bounds FIRST (before introducing fx* hypotheses into context).
  have h_v0_60 : v0 < 2 ^ 60 := by omega
  have h_v1_60 : v1 < 2 ^ 60 := by omega
  have h_v0_12 : v0 < 2 ^ 12 := by omega
  have h_v1_12 : v1 < 2 ^ 12 := by omega
  have h_v0_shl0 : v0 * 2 ^ 0 < 2 ^ 60 := by omega
  have h_v1_shl4 : v1 * 2 ^ 4 < 2 ^ 60 := by omega
  have h_v0_div16 : v0 / 256 < 2 ^ 4 := by omega
  have h_sum_60 : v0 / 256 + v1 * 16 < 2 ^ 60 := by omega
  have h_v1_div16_60 : v1 / 16 < 2 ^ 60 := by omega
  have h_b1_eq : (v0 / 256 + v1 * 16) % 256 = (v0 / 256) % 16 + (v1 % 16) * 16 := by omega
  have h_shr1_eq : (v0 / 256 + v1 * 16) / 2 ^ 8 = v1 / 16 := by omega
  have h_shr2_eq : (v1 / 16) / 2 ^ 8 = 0 := by omega
  have hand0 : fxAnd (fxCaddQ c0) ((4095 : Nat) : Int) = (v0 : Int) := by
    rw [hc0, show ((4095 : Nat) : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide]
    rw [fxAnd_mask_nat v0 12 h_v0_60 (by decide), Nat.mod_eq_of_lt h_v0_12]
  have hand1 : fxAnd (fxCaddQ c1) ((4095 : Nat) : Int) = (v1 : Int) := by
    rw [hc1, show ((4095 : Nat) : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide]
    rw [fxAnd_mask_nat v1 12 h_v1_60 (by decide), Nat.mod_eq_of_lt h_v1_12]
  have hshl0 : fxShl (v0 : Int) 0 = (v0 : Int) := by
    rw [fxShl_nat_small v0 0 h_v0_shl0, Nat.pow_zero, Nat.mul_one]
  have hor0 : fxOr 0 (v0 : Int) = (v0 : Int) := fxOr_zero_left_nat v0 h_v0_60
  have hb0 : (fxAnd (v0 : Int) 255).toNat = v0 % 256 := fxAnd_255_nat v0 h_v0_60
  have hshr0 : fxShr (v0 : Int) 8 = ((v0 / 256 : Nat) : Int) := fxShr_nat v0 8
  have hshl1 : fxShl (v1 : Int) 4 = ((v1 * 16 : Nat) : Int) := fxShl_nat_small v1 4 h_v1_shl4
  have hor1 : fxOr ((v0 / 256 : Nat) : Int) ((v1 * 16 : Nat) : Int) =
      ((v0 / 256 + v1 * 16 : Nat) : Int) := by
    rw [show (16 : Nat) = 2 ^ 4 by decide]
    exact fxOr_mul_two_pow (v0 / 256) v1 4 h_v0_div16 h_v1_shl4 (by decide)
  have hb1 : (fxAnd ((v0 / 256 + v1 * 16 : Nat) : Int) 255).toNat = (v0 / 256) % 16 + (v1 % 16) * 16 := by
    rw [fxAnd_255_nat (v0 / 256 + v1 * 16) h_sum_60, h_b1_eq]
  have hshr1 : fxShr ((v0 / 256 + v1 * 16 : Nat) : Int) 8 = ((v1 / 16 : Nat) : Int) := by
    rw [fxShr_nat (v0 / 256 + v1 * 16) 8, h_shr1_eq]
  have hb2 : (fxAnd ((v1 / 16 : Nat) : Int) 255).toNat = (v1 / 16) % 256 :=
    fxAnd_255_nat (v1 / 16) h_v1_div16_60
  have hshr2 : fxShr ((v1 / 16 : Nat) : Int) 8 = 0 := by
    rw [fxShr_nat (v1 / 16) 8, h_shr2_eq, Int.natCast_zero]
  rw [show f' + 5 = (f' + 4) + 1 from rfl, fxEncLoopFuel_step]
  simp only [show ¬(8 ≤ 0) by decide, ↓reduceIte, hand0, hshl0, hor0, show 0 + 12 = 12 by decide]
  rw [show f' + 4 = (f' + 3) + 1 from rfl, fxEncLoopFuel_step]
  simp only [show 8 ≤ 12 by decide, ↓reduceIte, hb0, hshr0, show 12 - 8 = 4 by decide]
  rw [show f' + 3 = (f' + 2) + 1 from rfl, fxEncLoopFuel_step]
  simp only [show ¬(8 ≤ 4) by decide, ↓reduceIte, hand1, hshl1, hor1, show 4 + 12 = 16 by decide]
  rw [show f' + 2 = (f' + 1) + 1 from rfl, fxEncLoopFuel_step]
  simp only [show 8 ≤ 16 by decide, ↓reduceIte, hb1, hshr1, show 16 - 8 = 8 by decide]
  rw [fxEncLoopFuel_step]
  simp only [show 8 ≤ 8 by decide, ↓reduceIte, hb2, hshr2, show 8 - 8 = 0 by decide]

private theorem fxEncLoopFuel12_eq_byteEncode12 (cs : List Int) (fuel : Nat)
    (h2 : cs.length % 2 = 0) (hfuel : 5 * (cs.length / 2) + 1 ≤ fuel)
    (hrange : ∀ c ∈ cs, -Q ≤ c ∧ c < Q) :
    fxEncLoopFuel fuel cs 12 4095 0 0 = byteEncode12 (cs.map (fun c => (fxCaddQ c).toNat)) := by
  match cs with
  | [] =>
    cases fuel with
    | zero => omega
    | succ f => simp [fxEncLoopFuel, byteEncode12]
  | [_] => simp at h2
  | c0 :: c1 :: rest =>
    simp only [List.length_cons] at h2 hfuel
    have hf5 : ∃ f', fuel = f' + 5 ∧ 5 * (rest.length / 2) + 1 ≤ f' :=
      ⟨fuel - 5, by omega, by omega⟩
    rcases hf5 with ⟨f', rfl, hf'⟩
    have hc0 := hrange c0 (by simp)
    have hc1 := hrange c1 (by simp)
    have hrest : ∀ c ∈ rest, -Q ≤ c ∧ c < Q := fun c hc => hrange c (by simp [hc])
    have hq0 := fxCaddQ_spec c0 hc0.1 hc0.2
    have hq1 := fxCaddQ_spec c1 hc1.1 hc1.2
    have hv0_ex : ∃ v0 : Nat, fxCaddQ c0 = (v0 : Int) ∧ v0 < 3329 :=
      ⟨(fxCaddQ c0).toNat, by omega, by unfold Q at hq0; omega⟩
    have hv1_ex : ∃ v1 : Nat, fxCaddQ c1 = (v1 : Int) ∧ v1 < 3329 :=
      ⟨(fxCaddQ c1).toNat, by omega, by unfold Q at hq1; omega⟩
    rcases hv0_ex with ⟨v0, hv0_eq, hv0_lt⟩
    rcases hv1_ex with ⟨v1, hv1_eq, hv1_lt⟩
    rw [fxEncPair12 v0 v1 hv0_lt hv1_lt f' c0 c1 rest hv0_eq hv1_eq]
    rw [fxEncLoopFuel12_eq_byteEncode12 rest f' (by omega) hf' hrest]
    have ht0 : (fxCaddQ c0).toNat = v0 := by rw [hv0_eq]; exact Int.toNat_natCast v0
    have ht1 : (fxCaddQ c1).toNat = v1 := by rw [hv1_eq]; exact Int.toNat_natCast v1
    simp only [List.map_cons, byteEncode12, ht0, ht1]

/-- Exact equivalence between Alien's bit-accumulator `enc-loop` (with `cadd-q`, `d = 12`, `mask = 4095`)
    and `byteEncode12` for every even-length list of coefficients in `[-q, q)`. -/
theorem fxEncLoop12_eq_byteEncode12 (cs : List Int) (h2 : cs.length % 2 = 0)
    (hrange : ∀ c ∈ cs, -Q ≤ c ∧ c < Q) :
    fxEncLoop cs 12 4095 = byteEncode12 (cs.map (fun c => (fxCaddQ c).toNat)) :=
  fxEncLoopFuel12_eq_byteEncode12 cs (cs.length * 13 + 1) h2 (by omega) hrange

/-- For canonical coefficients `cs` in `[0, q)`, `fxEncLoop` with `d = 12` equals `byteEncode12 cs`. -/
theorem fxEncLoop12_canonical_eq_byteEncode12 (cs : List Nat) (h2 : cs.length % 2 = 0)
    (hq : ∀ c ∈ cs, c < 3329) :
    fxEncLoop (cs.map (fun x : Nat => (x : Int))) 12 4095 = byteEncode12 cs := by
  have hlen : (cs.map (fun x : Nat => (x : Int))).length % 2 = 0 := by simpa using h2
  have hrange : ∀ c ∈ cs.map (fun x : Nat => (x : Int)), -Q ≤ c ∧ c < Q := by
    intro c hc
    simp only [List.mem_map] at hc
    rcases hc with ⟨x, hx, rfl⟩
    have hx' := hq x hx
    unfold Q; omega
  rw [fxEncLoop12_eq_byteEncode12 (cs.map (fun x : Nat => (x : Int))) hlen hrange]
  have hmap : ∀ (ys : List Nat), (∀ c ∈ ys, c < 3329) →
      (ys.map (fun x : Nat => (x : Int))).map (fun c => (fxCaddQ c).toNat) = ys := by
    intro ys hys
    induction ys with
    | nil => rfl
    | cons x xs ih =>
      simp only [List.map_cons, List.cons.injEq]
      have hx := hys x (by simp)
      have hc := fxCaddQ_spec (x : Int) (by unfold Q; omega) (by unfold Q; omega)
      have heq : (fxCaddQ (x : Int)).toNat = x := by
        rw [hc.2.2.2]; unfold Q; omega
      exact ⟨heq, ih (fun y hy => hys y (by simp [hy]))⟩
  rw [hmap cs hq]

private theorem fxDecPair12 (b0 b1 b2 : Nat) (hb0 : b0 < 256) (hb1 : b1 < 256) (hb2 : b2 < 256)
    (m' f' : Nat) (rest : List Nat) :
    fxDecLoopFuel (f' + 5) (b0 :: b1 :: b2 :: rest) (2 * (m' + 1)) 12 4095 0 0 =
      (b0 % 256 + (b1 % 16) * 256) :: ((b1 / 16) % 16 + (b2 % 256) * 16) ::
        fxDecLoopFuel f' rest (2 * m') 12 4095 0 0 := by
  have h_b0_60 : b0 < 2 ^ 60 := by omega
  have h_b0_shl0 : b0 * 2 ^ 0 < 2 ^ 60 := by omega
  have h_b1_shl8 : b1 * 2 ^ 8 < 2 ^ 60 := by omega
  have h_b0_8 : b0 < 2 ^ 8 := by omega
  have h_s1_60 : b0 + b1 * 256 < 2 ^ 60 := by omega
  have h_b2_shl4 : b2 * 2 ^ 4 < 2 ^ 60 := by omega
  have h_b1_div16 : b1 / 16 < 2 ^ 4 := by omega
  have h_s2_60 : b1 / 16 + b2 * 16 < 2 ^ 60 := by omega
  have h_c0_eq : (b0 + b1 * 256) % 4096 = b0 % 256 + (b1 % 16) * 256 := by
    have : b0 % 256 = b0 := Nat.mod_eq_of_lt hb0
    omega
  have h_shr0_eq : (b0 + b1 * 256) / 2 ^ 12 = b1 / 16 := by
    clear h_c0_eq; omega
  have h_c1_eq : (b1 / 16 + b2 * 16) % 4096 = (b1 / 16) % 16 + (b2 % 256) * 16 := by
    have h1 : b1 / 16 < 16 := by omega
    rw [Nat.mod_eq_of_lt (by omega : b1 / 16 + b2 * 16 < 4096),
        Nat.mod_eq_of_lt h1, Nat.mod_eq_of_lt hb2]
  have h_shr1_eq : (b1 / 16 + b2 * 16) / 2 ^ 12 = 0 :=
    Nat.div_eq_of_lt (by omega)
  have hn1 : 2 * (m' + 1) ≠ 0 := by omega
  have hn2 : 2 * (m' + 1) - 1 ≠ 0 := by omega
  have hn3 : 2 * (m' + 1) - 1 - 1 = 2 * m' := by omega
  have hshl0 : fxShl (b0 : Int) 0 = (b0 : Int) := by
    rw [fxShl_nat_small b0 0 h_b0_shl0, Nat.pow_zero, Nat.mul_one]
  have hor0 : fxOr 0 (b0 : Int) = (b0 : Int) := fxOr_zero_left_nat b0 h_b0_60
  have hshl1 : fxShl (b1 : Int) 8 = ((b1 * 256 : Nat) : Int) := fxShl_nat_small b1 8 h_b1_shl8
  have hor1 : fxOr (b0 : Int) ((b1 * 256 : Nat) : Int) = ((b0 + b1 * 256 : Nat) : Int) := by
    rw [show (256 : Nat) = 2 ^ 8 by decide]
    exact fxOr_mul_two_pow b0 b1 8 h_b0_8 h_b1_shl8 (by decide)
  have hc0 : (fxAnd ((b0 + b1 * 256 : Nat) : Int) ((4095 : Nat) : Int)).toNat = b0 % 256 + (b1 % 16) * 256 := by
    rw [show ((4095 : Nat) : Int) = (4095 : Int) from rfl, fxAnd_4095_nat (b0 + b1 * 256) h_s1_60, h_c0_eq]
  have hshr0 : fxShr ((b0 + b1 * 256 : Nat) : Int) 12 = ((b1 / 16 : Nat) : Int) := by
    rw [fxShr_nat (b0 + b1 * 256) 12, h_shr0_eq]
  have hshl2 : fxShl (b2 : Int) 4 = ((b2 * 16 : Nat) : Int) := fxShl_nat_small b2 4 h_b2_shl4
  have hor2 : fxOr ((b1 / 16 : Nat) : Int) ((b2 * 16 : Nat) : Int) =
      ((b1 / 16 + b2 * 16 : Nat) : Int) := by
    rw [show (16 : Nat) = 2 ^ 4 by decide]
    exact fxOr_mul_two_pow (b1 / 16) b2 4 h_b1_div16 h_b2_shl4 (by decide)
  have hc1 : (fxAnd ((b1 / 16 + b2 * 16 : Nat) : Int) ((4095 : Nat) : Int)).toNat = (b1 / 16) % 16 + (b2 % 256) * 16 := by
    rw [show ((4095 : Nat) : Int) = (4095 : Int) from rfl, fxAnd_4095_nat (b1 / 16 + b2 * 16) h_s2_60, h_c1_eq]
  have hshr1 : fxShr ((b1 / 16 + b2 * 16 : Nat) : Int) 12 = 0 := by
    rw [fxShr_nat (b1 / 16 + b2 * 16) 12, h_shr1_eq, Int.natCast_zero]
  rw [show f' + 5 = (f' + 4) + 1 from rfl, fxDecLoopFuel_step]
  simp only [hn1, show 0 < 12 by decide, ↓reduceIte, hshl0, hor0, show 0 + 8 = 8 by decide]
  rw [show f' + 4 = (f' + 3) + 1 from rfl, fxDecLoopFuel_step]
  simp only [hn1, show 8 < 12 by decide, ↓reduceIte, hshl1, hor1, show 8 + 8 = 16 by decide]
  rw [show f' + 3 = (f' + 2) + 1 from rfl, fxDecLoopFuel_step]
  simp only [hn1, show ¬(16 < 12) by decide, ↓reduceIte, hc0, hshr0, show 16 - 12 = 4 by decide]
  rw [show f' + 2 = (f' + 1) + 1 from rfl, fxDecLoopFuel_step]
  simp only [hn2, show 4 < 12 by decide, ↓reduceIte, hshl2, hor2, show 4 + 8 = 12 by decide]
  rw [fxDecLoopFuel_step]
  simp only [hn2, show ¬(12 < 12) by decide, ↓reduceIte, hc1, hshr1, hn3, show 12 - 12 = 0 by decide]

private theorem fxDecLoopFuel12_eq_byteDecode12 (bs suffix : List Nat) (m fuel : Nat)
    (hlen : bs.length = 3 * m) (hfuel : 5 * m + 1 ≤ fuel)
    (hbytes : ∀ b ∈ bs, b < 256) :
    fxDecLoopFuel fuel (bs ++ suffix) (2 * m) 12 4095 0 0 = byteDecode12 bs := by
  match bs, m with
  | [], 0 =>
    cases fuel with
    | zero => omega
    | succ f => simp [fxDecLoopFuel, byteDecode12]
  | b0 :: b1 :: b2 :: rest, m' + 1 =>
    have hrestLen : rest.length = 3 * m' := by simp only [List.length_cons] at hlen; omega
    have hf5 : ∃ f', fuel = f' + 5 ∧ 5 * m' + 1 ≤ f' := ⟨fuel - 5, by omega, by omega⟩
    rcases hf5 with ⟨f', rfl, hf'⟩
    have hb0 : b0 < 256 := hbytes b0 (by simp)
    have hb1 : b1 < 256 := hbytes b1 (by simp)
    have hb2 : b2 < 256 := hbytes b2 (by simp)
    have hrest : ∀ b ∈ rest, b < 256 := fun b hb => hbytes b (by simp [hb])
    simp only [List.cons_append]
    rw [fxDecPair12 b0 b1 b2 hb0 hb1 hb2 m' f' (rest ++ suffix)]
    rw [fxDecLoopFuel12_eq_byteDecode12 rest suffix m' f' hrestLen hf' hrest]
    rfl
  | [], _ + 1 => simp at hlen
  | [_], _ => simp at hlen; omega
  | [_, _], _ => simp at hlen; omega
  | _ :: _ :: _ :: _, 0 => simp at hlen

/-- Exact equivalence between Alien's bit-accumulator `dec-loop` (`d = 12`, `mask = 4095`)
    and `byteDecode12` for every byte list of length `3 * m`. -/
theorem fxDecLoop12_eq_byteDecode12 (bs : List Nat) (m : Nat) (hlen : bs.length = 3 * m)
    (hbytes : ∀ b ∈ bs, b < 256) :
    fxDecLoop bs (2 * m) 12 4095 = byteDecode12 bs :=
  by simpa only [List.append_nil, fxDecLoop] using
    fxDecLoopFuel12_eq_byteDecode12 bs [] m (2 * m + bs.length + 1) hlen (by omega) hbytes

/-- Decoding stops once the requested coefficients are produced, without reading the suffix. -/
theorem fxDecLoop12_prefix (bs suffix : List Nat) (m : Nat) (hlen : bs.length = 3 * m)
    (hbytes : ∀ b ∈ bs, b < 256) :
    fxDecLoop (bs ++ suffix) (2 * m) 12 4095 = byteDecode12 bs := by
  unfold fxDecLoop
  apply fxDecLoopFuel12_eq_byteDecode12 bs suffix m _ hlen _ hbytes
  rw [List.length_append]
  omega

/-- Exact 4-coefficient, 6-byte fast-path block from `enc-d12` in `lib/exp/crypto_mlkem_ntt.aln`
    (dispatched by `byte-encode` when `d = 12`): packs 4 coefficients into `w0` (u32) + `w1` (u16). -/
def fxEncD12Block (c0 c1 c2 c3 : Int) : List Nat :=
  let v0 := fxAnd (fxCaddQ c0) 4095
  let v1 := fxAnd (fxCaddQ c1) 4095
  let v2 := fxAnd (fxCaddQ c2) 4095
  let v3 := fxAnd (fxCaddQ c3) 4095
  let w0 := fxOr v0 (fxOr (fxShl v1 12) (fxShl (fxAnd v2 255) 24))
  let w1 := fxOr (fxShr v2 8) (fxShl v3 4)
  let u0 := w0.toNat
  let u1 := w1.toNat
  [u0 % 256, (u0 / 256) % 256, (u0 / 65536) % 256, (u0 / 16777216) % 256,
   u1 % 256, (u1 / 256) % 256]

private theorem encD12_nat_eq (n0 n1 n2 n3 : Nat)
    (hn0 : n0 < 4096) (hn1 : n1 < 4096) (hn2 : n2 < 4096) :
    let u0 := n0 + (n1 + (n2 % 256) * 2 ^ 12) * 2 ^ 12
    let u1 := n2 / 2 ^ 8 + n3 * 2 ^ 4
    [u0 % 256, (u0 / 256) % 256, (u0 / 65536) % 256, (u0 / 16777216) % 256,
     u1 % 256, (u1 / 256) % 256] = byteEncode12 [n0, n1, n2, n3] := by
  simp only [byteEncode12, List.cons.injEq, and_true]
  refine ⟨by omega, by omega, by omega, by omega, by omega, by omega⟩

private theorem fxEncD12Block_of_nat (n0 n1 n2 n3 : Nat)
    (hn0 : n0 < 4096) (hn1 : n1 < 4096) (hn2 : n2 < 4096) (hn3 : n3 < 4096) :
    let v0 := fxAnd (n0 : Int) 4095
    let v1 := fxAnd (n1 : Int) 4095
    let v2 := fxAnd (n2 : Int) 4095
    let v3 := fxAnd (n3 : Int) 4095
    let w0 := fxOr v0 (fxOr (fxShl v1 12) (fxShl (fxAnd v2 255) 24))
    let w1 := fxOr (fxShr v2 8) (fxShl v3 4)
    let u0 := w0.toNat
    let u1 := w1.toNat
    [u0 % 256, (u0 / 256) % 256, (u0 / 65536) % 256, (u0 / 16777216) % 256,
     u1 % 256, (u1 / 256) % 256] = byteEncode12 [n0, n1, n2, n3] := by
  dsimp only
  have hv0 : fxAnd (n0 : Int) 4095 = (n0 : Int) := by
    rw [show (4095 : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat n0 12 (by omega) (by decide), Nat.mod_eq_of_lt (by omega)]
  have hv1 : fxAnd (n1 : Int) 4095 = (n1 : Int) := by
    rw [show (4095 : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat n1 12 (by omega) (by decide), Nat.mod_eq_of_lt (by omega)]
  have hv2 : fxAnd (n2 : Int) 4095 = (n2 : Int) := by
    rw [show (4095 : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat n2 12 (by omega) (by decide), Nat.mod_eq_of_lt (by omega)]
  have hv3 : fxAnd (n3 : Int) 4095 = (n3 : Int) := by
    rw [show (4095 : Int) = ((2 ^ 12 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat n3 12 (by omega) (by decide), Nat.mod_eq_of_lt (by omega)]
  have hv2_lo : fxAnd (n2 : Int) 255 = ((n2 % 256 : Nat) : Int) := by
    rw [show (255 : Int) = ((2 ^ 8 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat n2 8 (by omega) (by decide)]
  rw [hv0, hv1, hv2, hv3, hv2_lo,
      fxShl_nat_small n1 12 (by omega),
      fxShl_nat_small (n2 % 256) 24 (by omega),
      fxShr_nat n2 8,
      fxShl_nat_small n3 4 (by omega)]
  have hor_inner : fxOr ((n1 * 2 ^ 12 : Nat) : Int) (((n2 % 256) * 2 ^ 24 : Nat) : Int) =
      ((n1 * 2 ^ 12 + (n2 % 256) * 2 ^ 24 : Nat) : Int) :=
    fxOr_mul_two_pow (n1 * 2 ^ 12) (n2 % 256) 24 (by omega) (by omega) (by decide)
  have hor_w0 : fxOr (n0 : Int) ((n1 * 2 ^ 12 + (n2 % 256) * 2 ^ 24 : Nat) : Int) =
      ((n0 + (n1 + (n2 % 256) * 2 ^ 12) * 2 ^ 12 : Nat) : Int) := by
    have heq : n1 * 2 ^ 12 + (n2 % 256) * 2 ^ 24 = (n1 + (n2 % 256) * 2 ^ 12) * 2 ^ 12 := by omega
    rw [heq]
    exact fxOr_mul_two_pow n0 (n1 + (n2 % 256) * 2 ^ 12) 12 (by omega) (by omega) (by decide)
  have hor_w1 : fxOr ((n2 / 2 ^ 8 : Nat) : Int) ((n3 * 2 ^ 4 : Nat) : Int) =
      ((n2 / 2 ^ 8 + n3 * 2 ^ 4 : Nat) : Int) :=
    fxOr_mul_two_pow (n2 / 2 ^ 8) n3 4 (by omega) (by omega) (by decide)
  rw [hor_inner, hor_w0, hor_w1, Int.toNat_natCast, Int.toNat_natCast]
  exact encD12_nat_eq n0 n1 n2 n3 hn0 hn1 hn2

/-- Exact equivalence between Alien's fast 6-byte `enc-d12` block and `byteEncode12` for all
    4 coefficients in `[-q, q)`. -/
theorem fxEncD12Block_eq_byteEncode12 (c0 c1 c2 c3 : Int)
    (h0 : -Q ≤ c0 ∧ c0 < Q) (h1 : -Q ≤ c1 ∧ c1 < Q)
    (h2 : -Q ≤ c2 ∧ c2 < Q) (h3 : -Q ≤ c3 ∧ c3 < Q) :
    fxEncD12Block c0 c1 c2 c3 =
      byteEncode12 [(fxCaddQ c0).toNat, (fxCaddQ c1).toNat, (fxCaddQ c2).toNat, (fxCaddQ c3).toNat] := by
  have r0 := fxCaddQ_spec c0 h0.1 h0.2
  have r1 := fxCaddQ_spec c1 h1.1 h1.2
  have r2 := fxCaddQ_spec c2 h2.1 h2.2
  have r3 := fxCaddQ_spec c3 h3.1 h3.2
  have hc0 : fxCaddQ c0 = ((fxCaddQ c0).toNat : Int) := by omega
  have hc1 : fxCaddQ c1 = ((fxCaddQ c1).toNat : Int) := by omega
  have hc2 : fxCaddQ c2 = ((fxCaddQ c2).toNat : Int) := by omega
  have hc3 : fxCaddQ c3 = ((fxCaddQ c3).toNat : Int) := by omega
  unfold fxEncD12Block
  dsimp only
  rw [hc0, hc1, hc2, hc3]
  exact fxEncD12Block_of_nat (fxCaddQ c0).toNat (fxCaddQ c1).toNat (fxCaddQ c2).toNat (fxCaddQ c3).toNat
    (by unfold Q at r0; omega) (by unfold Q at r1; omega)
    (by unfold Q at r2; omega) (by unfold Q at r3; omega)

/-- Exact 6-byte, 4-coefficient fast-path block from `dec-d12` in `lib/exp/crypto_mlkem_ntt.aln`
    (dispatched by `byte-decode` when `d = 12`): unpacks `w0` (u32) + `w1` (u16) into 4 coefficients. -/
def fxDecD12Block (b0 b1 b2 b3 b4 b5 : Nat) : List Nat :=
  let w0 : Int := ((b0 + b1 * 256 + b2 * 65536 + b3 * 16777216 : Nat) : Int)
  let w1 : Int := ((b4 + b5 * 256 : Nat) : Int)
  [(fxAnd w0 4095).toNat,
   (fxAnd (fxShr w0 12) 4095).toNat,
   (fxOr (fxShr w0 24) (fxShl (fxAnd w1 15) 8)).toNat,
   (fxShr w1 4).toNat]

private theorem decD12_nat_eq (b0 b1 b2 b3 b4 b5 : Nat)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256)
    (h3 : b3 < 256) (h4 : b4 < 256) (h5 : b5 < 256) :
    let u0 := b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
    let u1 := b4 + b5 * 256
    [u0 % 4096, (u0 / 2 ^ 12) % 4096, u0 / 2 ^ 24 + (u1 % 16) * 2 ^ 8, u1 / 2 ^ 4] =
      byteDecode12 [b0, b1, b2, b3, b4, b5] := by
  have hp12 : (2 ^ 12 : Nat) = 4096 := by decide
  have hp24 : (2 ^ 24 : Nat) = 16777216 := by decide
  have hp8 : (2 ^ 8 : Nat) = 256 := by decide
  have hp4 : (2 ^ 4 : Nat) = 16 := by decide
  simp only [byteDecode12, List.cons.injEq, and_true, hp12, hp24, hp8, hp4]
  refine ⟨by omega, by omega, by omega, by omega⟩

/-- Exact equivalence between Alien's fast 6-byte `dec-d12` block and `byteDecode12` for every
    6-byte input. -/
theorem fxDecD12Block_eq_byteDecode12 (b0 b1 b2 b3 b4 b5 : Nat)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256)
    (h3 : b3 < 256) (h4 : b4 < 256) (h5 : b5 < 256) :
    fxDecD12Block b0 b1 b2 b3 b4 b5 = byteDecode12 [b0, b1, b2, b3, b4, b5] := by
  unfold fxDecD12Block
  dsimp only
  let u0 : Nat := b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
  let u1 : Nat := b4 + b5 * 256
  have hu0 : u0 < 2 ^ 32 := by omega
  have hu1 : u1 < 2 ^ 16 := by omega
  have h15 : fxAnd (u1 : Int) 15 = ((u1 % 16 : Nat) : Int) := by
    rw [show (15 : Int) = ((2 ^ 4 - 1 : Nat) : Int) by decide,
        fxAnd_mask_nat u1 4 (by omega) (by decide)]
  change [(fxAnd (u0 : Int) 4095).toNat,
          (fxAnd (fxShr (u0 : Int) 12) 4095).toNat,
          (fxOr (fxShr (u0 : Int) 24) (fxShl (fxAnd (u1 : Int) 15) 8)).toNat,
          (fxShr (u1 : Int) 4).toNat] = byteDecode12 [b0, b1, b2, b3, b4, b5]
  rw [fxAnd_4095_nat u0 (by omega),
      fxShr_nat u0 12, fxAnd_4095_nat (u0 / 2 ^ 12) (by omega),
      fxShr_nat u0 24, h15, fxShl_nat_small (u1 % 16) 8 (by omega),
      fxOr_mul_two_pow (u0 / 2 ^ 24) (u1 % 16) 8 (by omega) (by omega) (by decide),
      fxShr_nat u1 4, Int.toNat_natCast, Int.toNat_natCast]
  exact decD12_nat_eq b0 b1 b2 b3 b4 b5 h0 h1 h2 h3 h4 h5

/-- Exact whole-key fast-path `ByteDecode_12` loop (`dec-d12` in `lib/exp/crypto_mlkem_ntt.aln`,
    dispatched by `byte-decode` when `d = 12`): unpacks `4 * m` coefficients from `6 * m` bytes
    using `fxDecD12Block` per 6-byte chunk. -/
def fxDecD12 (bs : List Nat) (m : Nat) : List Nat :=
  match m, bs with
  | 0, _ => []
  | m' + 1, b0 :: b1 :: b2 :: b3 :: b4 :: b5 :: rest =>
    fxDecD12Block b0 b1 b2 b3 b4 b5 ++ fxDecD12 rest m'
  | _ + 1, _ => []

/-- Whole-key prefix equivalence: `dec-d12` over `bs ++ rest` (reading `4 * m` coefficients from
    the `6 * m`-byte prefix `bs`, leaving trailing `rest` untouched) equals `byteDecode12 bs`. -/
theorem fxDecD12_prefix (bs rest : List Nat) (m : Nat)
    (hlen : bs.length = 6 * m) (hbytes : ∀ b ∈ bs, b < 256) :
    fxDecD12 (bs ++ rest) m = byteDecode12 bs := by
  induction m generalizing bs with
  | zero =>
    cases bs with
    | nil => simp [fxDecD12, byteDecode12]
    | cons _ _ => simp at hlen
  | succ m' ih =>
    match bs with
    | b0 :: b1 :: b2 :: b3 :: b4 :: b5 :: tl =>
      simp only [List.length_cons] at hlen
      have htl : tl.length = 6 * m' := by omega
      have h0 : b0 < 256 := hbytes b0 (by simp)
      have h1 : b1 < 256 := hbytes b1 (by simp)
      have h2 : b2 < 256 := hbytes b2 (by simp)
      have h3 : b3 < 256 := hbytes b3 (by simp)
      have h4 : b4 < 256 := hbytes b4 (by simp)
      have h5 : b5 < 256 := hbytes b5 (by simp)
      have htlb : ∀ b ∈ tl, b < 256 := fun b hb => hbytes b (by simp [hb])
      simp only [List.cons_append, fxDecD12]
      rw [fxDecD12Block_eq_byteDecode12 b0 b1 b2 b3 b4 b5 h0 h1 h2 h3 h4 h5, ih tl htl htlb]
      simp only [byteDecode12, List.cons_append, List.nil_append]
    | [] | [_] | [_, _] | [_, _, _] | [_, _, _, _] | [_, _, _, _, _] =>
      simp only [List.length_cons, List.length_nil] at hlen; omega

theorem byteDecode12_range (bs : List Nat) :
    ∀ c ∈ byteDecode12 bs, c < 4096 := by
  match bs with
  | [] => simp [byteDecode12]
  | [_] => simp [byteDecode12]
  | [_, _] => simp [byteDecode12]
  | b0 :: b1 :: b2 :: rest =>
    intro c hc
    simp only [byteDecode12, List.mem_cons] at hc
    rcases hc with rfl | rfl | hrest
    · omega
    · omega
    · exact byteDecode12_range rest c hrest

theorem byteDecode12_length (bs : List Nat) (h3 : bs.length % 3 = 0) :
    (byteDecode12 bs).length = 2 * (bs.length / 3) := by
  match bs with
  | [] => simp [byteDecode12]
  | [_] => simp at h3
  | [_, _] => simp at h3
  | b0 :: b1 :: b2 :: rest =>
    simp only [List.length_cons] at h3 ⊢
    have hrest : rest.length % 3 = 0 := by omega
    simp only [byteDecode12, List.length_cons]
    have ih := byteDecode12_length rest hrest
    omega

/-- Exact `ByteEncode_12 (ByteDecode_12 bs) = bs` round-trip for every valid byte list of length `3m`. -/
theorem byteEncode12_byteDecode12_eq (bs : List Nat) (h3 : bs.length % 3 = 0)
    (hbytes : ∀ b ∈ bs, b < 256) :
    byteEncode12 (byteDecode12 bs) = bs := by
  match bs with
  | [] => rfl
  | [_] => simp at h3
  | [_, _] => simp at h3
  | b0 :: b1 :: b2 :: rest =>
    simp only [List.length_cons] at h3
    have hb0 : b0 < 256 := hbytes b0 (by simp)
    have hb1 : b1 < 256 := hbytes b1 (by simp)
    have hb2 : b2 < 256 := hbytes b2 (by simp)
    have hrest : ∀ b ∈ rest, b < 256 := fun b hb => hbytes b (by simp [hb])
    simp only [byteDecode12, byteEncode12]
    have ih := byteEncode12_byteDecode12_eq rest (by omega) hrest
    rw [ih]
    congr 1; omega
    congr 1; omega
    congr 1; omega

/-- Exact `ByteDecode_12 (ByteEncode_12 cs) = cs` round-trip for every list of 12-bit coefficients of even length. -/
theorem byteDecode12_byteEncode12_eq (cs : List Nat) (h2 : cs.length % 2 = 0)
    (h12 : ∀ c ∈ cs, c < 4096) :
    byteDecode12 (byteEncode12 cs) = cs := by
  match cs with
  | [] => rfl
  | [_] => simp at h2
  | c0 :: c1 :: rest =>
    simp only [List.length_cons] at h2
    have hc0 : c0 < 4096 := h12 c0 (by simp)
    have hc1 : c1 < 4096 := h12 c1 (by simp)
    have hrest : ∀ c ∈ rest, c < 4096 := fun c hc => h12 c (by simp [hc])
    simp only [byteEncode12, byteDecode12]
    have ih := byteDecode12_byteEncode12_eq rest (by omega) hrest
    rw [ih]
    congr 1; omega
    congr 1; omega

/-- FIPS 203 S7.2 encapsulation key validation (`ek-valid` in `lib/exp/crypto_mlkem.aln`). -/
def ekValid (ek : List Nat) (k : Nat) : Bool :=
  decide (ek.length = 384 * k + 32) && decide (countGeQ (byteDecode12 (ek.take (384 * k))) = 0)

/-- `ekValid` accepts iff `ek.length = 384 * k + 32` and every decoded 12-bit coefficient of `ek[0..384*k]`
    is strictly `< 3329`. -/
theorem ekValid_iff (ek : List Nat) (k : Nat) :
    ekValid ek k = true ↔
      ek.length = 384 * k + 32 ∧ ∀ c ∈ byteDecode12 (ek.take (384 * k)), c < 3329 := by
  unfold ekValid
  simp only [Bool.and_eq_true, decide_eq_true_eq, countGeQ_zero_iff]

private theorem ekDecode_prefix (ek : List Nat) (k : Nat) (hlen : 384 * k ≤ ek.length)
    (hbytes : ∀ b ∈ ek, b < 256) :
    fxDecLoop ek (256 * k) 12 4095 = byteDecode12 (ek.take (384 * k)) := by
  have htlen : (ek.take (384 * k)).length = 3 * (128 * k) := by
    rw [List.length_take]; omega
  have htbytes : ∀ b ∈ ek.take (384 * k), b < 256 := fun b hb => hbytes b (List.mem_of_mem_take hb)
  have heq := fxDecLoop12_prefix (ek.take (384 * k)) (ek.drop (384 * k)) (128 * k) htlen htbytes
  rw [List.take_append_drop, show 2 * (128 * k) = 256 * k by omega] at heq
  exact heq

/-- Generic `dec-loop` fallback equivalence: passing the whole key (including `rho`) to `fxDecLoop`.
    See `ekValid_fxDecD12_iff` below for the production `d = 12` fast path `dec-d12`. -/
theorem ekValid_fxDecLoop_iff (ek : List Nat) (k : Nat) (hbytes : ∀ b ∈ ek, b < 256) :
    ekValid ek k = true ↔
      ek.length = 384 * k + 32 ∧ ∀ c ∈ fxDecLoop ek (256 * k) 12 4095, c < 3329 := by
  rw [ekValid_iff]
  by_cases hlen : ek.length = 384 * k + 32
  · rw [ekDecode_prefix ek k (by omega) hbytes]
  · simp [hlen]

/-- Generic `dec-loop` fallback + `ge-q-loop` modulus check equivalence for `k <= 4`.
    See `ekValid_fxDecD12_countGeQ_iff` below for the production `dec-d12` + `ge-q-loop` composition. -/
theorem ekValid_fxCountGeQ_iff (ek : List Nat) (k : Nat) (hk : k ≤ 4)
    (hbytes : ∀ b ∈ ek, b < 256) :
    ekValid ek k = true ↔ ek.length = 384 * k + 32 ∧
      fxCountGeQLoop (fxDecLoop ek (256 * k) 12 4095) 0 = 0 := by
  rw [ekValid_iff]
  by_cases hlen : ek.length = 384 * k + 32
  · let bs := ek.take (384 * k)
    have htlen : bs.length = 384 * k := by dsimp [bs]; rw [List.length_take]; omega
    have hdecLen := byteDecode12_length bs (by omega)
    rw [ekDecode_prefix ek k (by omega) hbytes]
    change (_ ∧ ∀ c ∈ byteDecode12 bs, c < 3329) ↔ (_ ∧ fxCountGeQLoop (byteDecode12 bs) 0 = 0)
    rw [fxCountGeQLoop_eq _ 0 (by decide) (by omega) (byteDecode12_range bs), Int.zero_add,
      Int.natCast_eq_zero, countGeQ_zero_iff]
  · simp [hlen]

/-- Production whole-key `dec-d12` equivalence: `byte-decode` for `d = 12` dispatches to `dec-d12`
    over `64 * k` 6-byte blocks (`384 * k` bytes, `256 * k` coefficients), leaving trailing `rho` untouched. -/
theorem ekValid_fxDecD12_iff (ek : List Nat) (k : Nat) (hbytes : ∀ b ∈ ek, b < 256) :
    ekValid ek k = true ↔
      ek.length = 384 * k + 32 ∧ ∀ c ∈ fxDecD12 ek (64 * k), c < 3329 := by
  rw [ekValid_iff]
  by_cases hlen : ek.length = 384 * k + 32
  · have htlen : (ek.take (384 * k)).length = 6 * (64 * k) := by rw [List.length_take]; omega
    have htbytes : ∀ b ∈ ek.take (384 * k), b < 256 := fun b hb => hbytes b (List.mem_of_mem_take hb)
    have heq := fxDecD12_prefix (ek.take (384 * k)) (ek.drop (384 * k)) (64 * k) htlen htbytes
    rw [List.take_append_drop] at heq
    rw [heq]
  · simp [hlen]

/-- Production whole-key `dec-d12` + `ge-q-loop` modulus check equivalence for `k <= 4`
    (exact composition of `byte-decode` for `d = 12` and `count-ge-q` in `ek-valid`). -/
theorem ekValid_fxDecD12_countGeQ_iff (ek : List Nat) (k : Nat) (hk : k ≤ 4)
    (hbytes : ∀ b ∈ ek, b < 256) :
    ekValid ek k = true ↔ ek.length = 384 * k + 32 ∧
      fxCountGeQLoop (fxDecD12 ek (64 * k)) 0 = 0 := by
  rw [ekValid_iff]
  by_cases hlen : ek.length = 384 * k + 32
  · let bs := ek.take (384 * k)
    have htlen : bs.length = 384 * k := by dsimp [bs]; rw [List.length_take]; omega
    have hdecLen := byteDecode12_length bs (by omega)
    have htbytes : ∀ b ∈ bs, b < 256 := fun b hb => hbytes b (List.mem_of_mem_take hb)
    have heq := fxDecD12_prefix bs (ek.drop (384 * k)) (64 * k) (by omega) htbytes
    rw [List.take_append_drop] at heq
    rw [heq]
    change (_ ∧ ∀ c ∈ byteDecode12 bs, c < 3329) ↔ (_ ∧ fxCountGeQLoop (byteDecode12 bs) 0 = 0)
    rw [fxCountGeQLoop_eq _ 0 (by decide) (by omega) (byteDecode12_range bs), Int.zero_add,
      Int.natCast_eq_zero, countGeQ_zero_iff]
  · simp [hlen]

/-- For an accepted key, the modeled Alien loops reproduce the polynomial prefix byte for byte,
    and appending the untouched 32-byte `rho` reproduces the whole key. -/
theorem ekValid_reencode (ek : List Nat) (k : Nat) (hbytes : ∀ b ∈ ek, b < 256)
    (hok : ekValid ek k = true) :
    let decoded := fxDecLoop ek (256 * k) 12 4095
    let rho := ek.drop (384 * k)
    rho.length = 32 ∧ fxEncLoop (decoded.map (fun x : Nat => (x : Int))) 12 4095 ++ rho = ek := by
  have ⟨hlen, hcoeff⟩ := (ekValid_iff ek k).mp hok
  have htlen : (ek.take (384 * k)).length = 384 * k := by rw [List.length_take]; omega
  have h3 : (ek.take (384 * k)).length % 3 = 0 := by omega
  have hdecLen := byteDecode12_length (ek.take (384 * k)) h3
  have htbytes : ∀ b ∈ ek.take (384 * k), b < 256 := fun b hb => hbytes b (List.mem_of_mem_take hb)
  dsimp only
  rw [ekDecode_prefix ek k (by omega) hbytes,
    fxEncLoop12_canonical_eq_byteEncode12 _ (by omega) hcoeff,
    byteEncode12_byteDecode12_eq _ h3 htbytes, List.take_append_drop, List.length_drop]
  exact ⟨by omega, rfl⟩

/-- `ekValid` is completely independent of the trailing 32-byte seed `rho`. -/
theorem ekValid_rho_independent (ekPrefix rho1 rho2 : List Nat) (k : Nat)
    (hpre : ekPrefix.length = 384 * k) (h1 : rho1.length = 32) (h2 : rho2.length = 32) :
    ekValid (ekPrefix ++ rho1) k = ekValid (ekPrefix ++ rho2) k := by
  unfold ekValid
  have ht1 : (ekPrefix ++ rho1).take (384 * k) = ekPrefix := by
    rw [← hpre]; exact List.take_left
  have ht2 : (ekPrefix ++ rho2).take (384 * k) = ekPrefix := by
    rw [← hpre]; exact List.take_left
  simp only [List.length_append, hpre, h1, h2, ht1, ht2]

/-- FIPS 203 S7.2/S7.3 parameter lengths for ML-KEM-768 and ML-KEM-1024. -/
def ekLen (k : Nat) : Nat := 384 * k + 32
def dkLen (k : Nat) : Nat := 768 * k + 96
def ctLen (k du dv : Nat) : Nat := 32 * (du * k + dv)

theorem fips203_param_lengths :
    ekLen 3 = 1184 ∧ dkLen 3 = 2400 ∧ ctLen 3 10 4 = 1088 ∧
    ekLen 4 = 1568 ∧ dkLen 4 = 3168 ∧ ctLen 4 11 5 = 1568 := by
  decide

/-- Fixed-length concatenation injectivity (used by TLS 1.3 `X25519MLKEM768` `0x11EC` and SSH hybrid combiners:
    `1184+32=1216`, `1088+32=1120`, `32+32=64`). -/
theorem hybrid_concat_injective {α : Type} (n : Nat) (a1 b1 a2 b2 : List α)
    (ha1 : a1.length = n) (ha2 : a2.length = n) (heq : a1 ++ b1 = a2 ++ b2) :
    a1 = a2 ∧ b1 = b2 := by
  have h1 : (a1 ++ b1).take n = a1 := by rw [← ha1]; exact List.take_left
  have h2 : (a2 ++ b2).take n = a2 := by rw [← ha2]; exact List.take_left
  have h3 : (a1 ++ b1).drop n = b1 := by rw [← ha1]; exact List.drop_left
  have h4 : (a2 ++ b2).drop n = b2 := by rw [← ha2]; exact List.drop_left
  exact ⟨by rw [← h1, ← h2, heq], by rw [← h3, ← h4, heq]⟩

theorem x25519_mlkem768_lengths :
    ekLen 3 + 32 = 1216 ∧ ctLen 3 10 4 + 32 = 1120 ∧ 32 + 32 = 64 := by
  decide

/-! ## Section 7: Constant-Time FO Implicit Rejection (`diff-loop`, `ct-diff-mask`, `select-loop`, `ct-select-bytes`)
    and `X25519MLKEM768` All-Zero X25519 Rejection -/

/-- Little-endian 32-bit word pack (`bytes-u32-at`). -/
def u32Le (b0 b1 b2 b3 : Nat) : Nat :=
  b0 + b1 * 256 + b2 * 65536 + b3 * 16777216

/-- Little-endian 32-bit word unpack (`strbuf-push-u32!`). -/
def u32ToBytes (w : Nat) : List Nat :=
  [w % 256, (w / 256) % 256, (w / 65536) % 256, (w / 16777216) % 256]

theorem u32Le_lt (b0 b1 b2 b3 : Nat) (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    u32Le b0 b1 b2 b3 < 2 ^ 32 := by
  unfold u32Le; omega

theorem u32ToBytes_u32Le (b0 b1 b2 b3 : Nat) (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    u32ToBytes (u32Le b0 b1 b2 b3) = [b0, b1, b2, b3] := by
  unfold u32ToBytes u32Le
  simp only [List.cons.injEq, and_true]
  omega

theorem u32Le_inj (a0 a1 a2 a3 b0 b1 b2 b3 : Nat)
    (ha0 : a0 < 256) (ha1 : a1 < 256) (ha2 : a2 < 256) (_ha3 : a3 < 256)
    (hb0 : b0 < 256) (hb1 : b1 < 256) (hb2 : b2 < 256) (_hb3 : b3 < 256)
    (heq : u32Le a0 a1 a2 a3 = u32Le b0 b1 b2 b3) :
    a0 = b0 ∧ a1 = b1 ∧ a2 = b2 ∧ a3 = b3 := by
  unfold u32Le at heq; omega

/-- 4-byte-word + 1-byte-tail OR-of-XOR accumulator over zipped byte pairs
    (exact `Nat` model of `diff-loop` in `lib/exp/crypto_mlkem.aln`). -/
def diffLoopPairs (ps : List (Nat × Nat)) (acc : Nat) : Nat :=
  match ps with
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    diffLoopPairs rest (acc ||| (u32Le a0 a1 a2 a3 ^^^ u32Le b0 b1 b2 b3))
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    ((acc ||| (a0 ^^^ b0)) ||| (a1 ^^^ b1)) ||| (a2 ^^^ b2)
  | [(a0, b0), (a1, b1)] =>
    (acc ||| (a0 ^^^ b0)) ||| (a1 ^^^ b1)
  | [(a, b)] =>
    acc ||| (a ^^^ b)
  | [] => acc
termination_by ps.length

/-- Exact Alien fixnum model of `diff-loop` from `lib/exp/crypto_mlkem.aln` (4-byte `bytes-u32-at` words +
    1-byte tail, using `fxOr` and `fxXor`). -/
def fxDiffLoopPairs (ps : List (Nat × Nat)) (acc : Int) : Int :=
  match ps with
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    fxDiffLoopPairs rest (fxOr acc (fxXor (u32Le a0 a1 a2 a3 : Int) (u32Le b0 b1 b2 b3 : Int)))
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    fxOr (fxOr (fxOr acc (fxXor (a0 : Int) (b0 : Int))) (fxXor (a1 : Int) (b1 : Int))) (fxXor (a2 : Int) (b2 : Int))
  | [(a0, b0), (a1, b1)] =>
    fxOr (fxOr acc (fxXor (a0 : Int) (b0 : Int))) (fxXor (a1 : Int) (b1 : Int))
  | [(a, b)] =>
    fxOr acc (fxXor (a : Int) (b : Int))
  | [] => acc
termination_by ps.length

def diffLoopW (as bs : List Nat) (acc : Nat) : Nat := diffLoopPairs (as.zip bs) acc
def fxDiffLoopW (as bs : List Nat) (acc : Int) : Int := fxDiffLoopPairs (as.zip bs) acc

private theorem mem_zip_lt {as bs : List Nat}
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    ∀ p ∈ as.zip bs, p.1 < 256 ∧ p.2 < 256 := by
  intro p hp
  exact ⟨ha p.1 (List.of_mem_zip hp).1, hb p.2 (List.of_mem_zip hp).2⟩

private theorem diffLoopPairs_lt (ps : List (Nat × Nat)) (acc : Nat) (hacc : acc < 2 ^ 32)
    (hp : ∀ p ∈ ps, p.1 < 256 ∧ p.2 < 256) :
    diffLoopPairs ps acc < 2 ^ 32 := by
  match ps with
  | [] => simpa [diffLoopPairs] using hacc
  | [(a, b)] =>
    simp only [diffLoopPairs]
    have h0 := hp (a, b) (by simp)
    have hxor : a ^^^ b < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    exact Nat.or_lt_two_pow (n := 32) hacc hxor
  | [(a0, b0), (a1, b1)] =>
    simp only [diffLoopPairs]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have hxor0 : a0 ^^^ b0 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    have hor0 : acc ||| (a0 ^^^ b0) < 2 ^ 32 := Nat.or_lt_two_pow (n := 32) hacc hxor0
    have hxor1 : a1 ^^^ b1 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    exact Nat.or_lt_two_pow (n := 32) hor0 hxor1
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    simp only [diffLoopPairs]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp); have h2 := hp (a2, b2) (by simp)
    have hxor0 : a0 ^^^ b0 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    have hor0 : acc ||| (a0 ^^^ b0) < 2 ^ 32 := Nat.or_lt_two_pow (n := 32) hacc hxor0
    have hxor1 : a1 ^^^ b1 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    have hor1 : (acc ||| (a0 ^^^ b0)) ||| (a1 ^^^ b1) < 2 ^ 32 := Nat.or_lt_two_pow (n := 32) hor0 hxor1
    have hxor2 : a2 ^^^ b2 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
    exact Nat.or_lt_two_pow (n := 32) hor1 hxor2
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    simp only [diffLoopPairs]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have h2 := hp (a2, b2) (by simp); have h3 := hp (a3, b3) (by simp)
    have hwa := u32Le_lt a0 a1 a2 a3 h0.1 h1.1 h2.1 h3.1
    have hwb := u32Le_lt b0 b1 b2 b3 h0.2 h1.2 h2.2 h3.2
    have hxor : u32Le a0 a1 a2 a3 ^^^ u32Le b0 b1 b2 b3 < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) hwa hwb
    have hor : acc ||| (u32Le a0 a1 a2 a3 ^^^ u32Le b0 b1 b2 b3) < 2 ^ 32 :=
      Nat.or_lt_two_pow (n := 32) hacc hxor
    exact diffLoopPairs_lt rest _ hor (fun q hq => hp q (by simp [hq]))
termination_by ps.length

theorem diffLoopW_lt (as bs : List Nat) (acc : Nat) (hacc : acc < 2 ^ 32)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    diffLoopW as bs acc < 2 ^ 32 :=
  diffLoopPairs_lt (as.zip bs) acc hacc (mem_zip_lt ha hb)

private theorem fxOrXor_nat_u32 (acc x y : Nat)
    (hacc : acc < 2 ^ 32) (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    fxOr (acc : Int) (fxXor (x : Int) (y : Int)) = ((acc ||| (x ^^^ y) : Nat) : Int) := by
  have hxor : x ^^^ y < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) hx hy
  have h1 : x < 2 ^ 60 := by omega
  have h2 : y < 2 ^ 60 := by omega
  have h3 : acc < 2 ^ 60 := by omega
  have h4 : x ^^^ y < 2 ^ 60 := by omega
  rw [fxXor_nat_small x y h1 h2, fxOr_nat_small acc (x ^^^ y) h3 h4]

private theorem fxDiffLoopPairs_eq (ps : List (Nat × Nat)) (acc : Nat) (hacc : acc < 2 ^ 32)
    (hp : ∀ p ∈ ps, p.1 < 256 ∧ p.2 < 256) :
    fxDiffLoopPairs ps (acc : Int) = (diffLoopPairs ps acc : Int) := by
  match ps with
  | [] =>
    unfold fxDiffLoopPairs diffLoopPairs; rfl
  | [(a, b)] =>
    unfold fxDiffLoopPairs diffLoopPairs
    have h0 := hp (a, b) (by simp)
    exact fxOrXor_nat_u32 acc a b hacc (by omega) (by omega)
  | [(a0, b0), (a1, b1)] =>
    unfold fxDiffLoopPairs diffLoopPairs
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    have hor0 : acc ||| (a0 ^^^ b0) < 2 ^ 32 :=
      Nat.or_lt_two_pow (n := 32) hacc (Nat.xor_lt_two_pow (n := 32) ha0 hb0)
    have s0 := fxOrXor_nat_u32 acc a0 b0 hacc ha0 hb0
    have s1 := fxOrXor_nat_u32 (acc ||| (a0 ^^^ b0)) a1 b1 hor0 ha1 hb1
    exact (congrArg (fun x => fxOr x (fxXor (a1 : Int) (b1 : Int))) s0).trans s1
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    unfold fxDiffLoopPairs diffLoopPairs
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp); have h2 := hp (a2, b2) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    have ha2 : a2 < 2 ^ 32 := by omega
    have hb2 : b2 < 2 ^ 32 := by omega
    have hor0 : acc ||| (a0 ^^^ b0) < 2 ^ 32 :=
      Nat.or_lt_two_pow (n := 32) hacc (Nat.xor_lt_two_pow (n := 32) ha0 hb0)
    have hor1 : (acc ||| (a0 ^^^ b0)) ||| (a1 ^^^ b1) < 2 ^ 32 :=
      Nat.or_lt_two_pow (n := 32) hor0 (Nat.xor_lt_two_pow (n := 32) ha1 hb1)
    have s0 := fxOrXor_nat_u32 acc a0 b0 hacc ha0 hb0
    have s1 := fxOrXor_nat_u32 (acc ||| (a0 ^^^ b0)) a1 b1 hor0 ha1 hb1
    have s2 := fxOrXor_nat_u32 ((acc ||| (a0 ^^^ b0)) ||| (a1 ^^^ b1)) a2 b2 hor1 ha2 hb2
    exact (congrArg (fun x => fxOr (fxOr x (fxXor (a1 : Int) (b1 : Int))) (fxXor (a2 : Int) (b2 : Int))) s0).trans
      ((congrArg (fun x => fxOr x (fxXor (a2 : Int) (b2 : Int))) s1).trans s2)
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    unfold fxDiffLoopPairs diffLoopPairs
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have h2 := hp (a2, b2) (by simp); have h3 := hp (a3, b3) (by simp)
    have hwa := u32Le_lt a0 a1 a2 a3 h0.1 h1.1 h2.1 h3.1
    have hwb := u32Le_lt b0 b1 b2 b3 h0.2 h1.2 h2.2 h3.2
    have hor : acc ||| (u32Le a0 a1 a2 a3 ^^^ u32Le b0 b1 b2 b3) < 2 ^ 32 :=
      Nat.or_lt_two_pow (n := 32) hacc (Nat.xor_lt_two_pow (n := 32) hwa hwb)
    have ih := fxDiffLoopPairs_eq rest (acc ||| (u32Le a0 a1 a2 a3 ^^^ u32Le b0 b1 b2 b3)) hor
      (fun q hq => hp q (by simp [hq]))
    have s0 := fxOrXor_nat_u32 acc (u32Le a0 a1 a2 a3) (u32Le b0 b1 b2 b3) hacc hwa hwb
    exact (congrArg (fxDiffLoopPairs rest) s0).trans ih
termination_by ps.length

theorem fxDiffLoopW_eq (as bs : List Nat) (acc : Nat) (hacc : acc < 2 ^ 32)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxDiffLoopW as bs (acc : Int) = (diffLoopW as bs acc : Int) :=
  fxDiffLoopPairs_eq (as.zip bs) acc hacc (mem_zip_lt ha hb)

private theorem nat_or_eq_zero_iff (x y : Nat) : (x ||| y) = 0 ↔ x = 0 ∧ y = 0 := by
  constructor
  · intro h
    constructor
    · apply Nat.eq_of_testBit_eq; intro i
      have hi := congrArg (fun n => n.testBit i) h
      simp only [Nat.testBit_or, Nat.zero_testBit, Bool.or_eq_false_iff] at hi
      rw [Nat.zero_testBit]; exact hi.1
    · apply Nat.eq_of_testBit_eq; intro i
      have hi := congrArg (fun n => n.testBit i) h
      simp only [Nat.testBit_or, Nat.zero_testBit, Bool.or_eq_false_iff] at hi
      rw [Nat.zero_testBit]; exact hi.2
  · rintro ⟨rfl, rfl⟩; simp

private theorem nat_xor_eq_zero_iff (x y : Nat) : (x ^^^ y) = 0 ↔ x = y := by
  constructor
  · intro h
    apply Nat.eq_of_testBit_eq; intro i
    have hi := congrArg (fun n => n.testBit i) h
    simp only [Nat.testBit_xor, Nat.zero_testBit] at hi
    cases hx : x.testBit i <;> cases hy : y.testBit i <;> simp_all
  · rintro rfl; exact Nat.xor_self x

private theorem diffLoopPairs_eq_zero_iff (ps : List (Nat × Nat)) (acc : Nat)
    (hp : ∀ p ∈ ps, p.1 < 256 ∧ p.2 < 256) :
    diffLoopPairs ps acc = 0 ↔ acc = 0 ∧ ∀ p ∈ ps, p.1 = p.2 := by
  match ps with
  | [] => simp [diffLoopPairs]
  | [(a, b)] =>
    simp [diffLoopPairs, nat_xor_eq_zero_iff]
  | [(a0, b0), (a1, b1)] =>
    simp [diffLoopPairs, nat_xor_eq_zero_iff, and_assoc]
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    simp [diffLoopPairs, nat_xor_eq_zero_iff, and_assoc]
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    simp only [diffLoopPairs]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have h2 := hp (a2, b2) (by simp); have h3 := hp (a3, b3) (by simp)
    rw [diffLoopPairs_eq_zero_iff rest _ (fun q hq => hp q (by simp [hq]))]
    rw [nat_or_eq_zero_iff, nat_xor_eq_zero_iff]
    constructor
    · rintro ⟨⟨hacc, hw⟩, hrest⟩
      have hinj := u32Le_inj a0 a1 a2 a3 b0 b1 b2 b3 h0.1 h1.1 h2.1 h3.1 h0.2 h1.2 h2.2 h3.2 hw
      refine ⟨hacc, ?_⟩
      intro p hmem
      simp only [List.mem_cons] at hmem
      rcases hmem with rfl | rfl | rfl | rfl | hr
      · exact hinj.1
      · exact hinj.2.1
      · exact hinj.2.2.1
      · exact hinj.2.2.2
      · exact hrest p hr
    · rintro ⟨hacc, hall⟩
      have he0 : a0 = b0 := hall (a0, b0) (by simp)
      have he1 : a1 = b1 := hall (a1, b1) (by simp)
      have he2 : a2 = b2 := hall (a2, b2) (by simp)
      have he3 : a3 = b3 := hall (a3, b3) (by simp)
      subst he0; subst he1; subst he2; subst he3
      exact ⟨⟨hacc, rfl⟩, fun p hr => hall p (by simp [hr])⟩
termination_by ps.length

private theorem zip_eq_iff (as bs : List Nat) (hlen : as.length = bs.length) :
    (∀ p ∈ as.zip bs, p.1 = p.2) ↔ as = bs := by
  match as, bs with
  | [], [] => simp
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | a :: as, b :: bs =>
    simp only [List.length_cons] at hlen
    simp only [List.zip_cons_cons, List.mem_cons, forall_eq_or_imp, List.cons.injEq]
    rw [zip_eq_iff as bs (by omega)]

theorem diffLoopW_eq_zero_iff (as bs : List Nat) (acc : Nat) (hlen : as.length = bs.length)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    diffLoopW as bs acc = 0 ↔ acc = 0 ∧ as = bs := by
  unfold diffLoopW
  rw [diffLoopPairs_eq_zero_iff (as.zip bs) acc (mem_zip_lt ha hb), zip_eq_iff as bs hlen]

/-- Exact Alien fixnum model of `(ct-diff-mask a b)` from `lib/exp/crypto_mlkem.aln` (using the
    4-byte-word + 1-byte-tail `fxDiffLoopW` and arithmetic shift `>> 60`). -/
def fxCtDiffMask (as bs : List Nat) : Int :=
  if as.length ≠ bs.length then -1
  else fxShr (fxSub 0 (fxDiffLoopW as bs 0)) 60

/-- `fxCtDiffMask a b = 0` iff `a = b`, and `-1` otherwise (branch-free for equal-length inputs,
    covering full 32-bit word differences up to `2^32 - 1`). -/
theorem fxCtDiffMask_spec (as bs : List Nat) (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxCtDiffMask as bs = if as = bs then 0 else -1 := by
  unfold fxCtDiffMask
  by_cases hlen : as.length ≠ bs.length
  · have hne : as ≠ bs := fun h => hlen (congrArg List.length h)
    have h1 : (if as.length ≠ bs.length then (-1 : Int) else fxShr (fxSub 0 (fxDiffLoopW as bs 0)) 60) = -1 := by
      simp [hlen]
    have h2 : (if as = bs then (0 : Int) else -1) = -1 := by simp [hne]
    rw [h1, h2]
  · simp only [hlen, ↓reduceIte]
    have heqLen : as.length = bs.length := by omega
    have hdiff := fxDiffLoopW_eq as bs 0 (by decide) ha hb
    rw [Int.natCast_zero] at hdiff
    rw [hdiff]
    have hlt : diffLoopW as bs 0 < 2 ^ 32 := diffLoopW_lt as bs 0 (by decide) ha hb
    unfold fxShr
    rw [fxSub_eq 0 (diffLoopW as bs 0 : Int) (by omega) (by omega)]
    by_cases heq : as = bs
    · have hz : diffLoopW as bs 0 = 0 := (diffLoopW_eq_zero_iff as bs 0 heqLen ha hb).mpr ⟨rfl, heq⟩
      rw [hz]; simp [heq]
    · simp only [heq, ↓reduceIte]
      have hnz : diffLoopW as bs 0 ≠ 0 := fun hz => heq ((diffLoopW_eq_zero_iff as bs 0 heqLen ha hb).mp hz).2
      omega

/-- Model the S7.3 guards in `decaps-checked`. The caller supplies the digest of the
    embedded encapsulation key; SHA3-256 itself is outside this model. -/
def decapsGuards (dk ct digest : List Nat) (k du dv : Nat) : Bool :=
  decide (ct.length = ctLen k du dv) && decide (dk.length = dkLen k) &&
    decide (fxCtDiffMask digest ((dk.drop (768 * k + 32)).take 32) = 0)

/-- Wrong public lengths or a mismatched stored hash cannot pass the decapsulation guards. -/
theorem decapsGuards_spec (dk ct digest : List Nat) (k du dv : Nat)
    (hdk : ∀ b ∈ dk, b < 256) (hdigest : ∀ b ∈ digest, b < 256) :
    decapsGuards dk ct digest k du dv = true ↔
      ct.length = ctLen k du dv ∧ dk.length = dkLen k ∧
      digest = (dk.drop (768 * k + 32)).take 32 := by
  have hstored : ∀ b ∈ (dk.drop (768 * k + 32)).take 32, b < 256 :=
    fun b hb => hdk b (List.mem_of_mem_drop (List.mem_of_mem_take hb))
  unfold decapsGuards
  rw [fxCtDiffMask_spec _ _ hdigest hstored]
  by_cases h : digest = (dk.drop (768 * k + 32)).take 32 <;> simp [h]

/-- Regression: compare a high-byte word mismatch and a mismatch in the one-byte tail. -/
theorem fxCtDiffMask_word_and_tail :
    fxCtDiffMask [0, 0, 0, 255, 0] [0, 0, 0, 0, 0] = -1 ∧
    fxCtDiffMask [0, 0, 0, 0, 1] [0, 0, 0, 0, 0] = -1 := by
  decide +kernel

/-- Single-word/byte branch-free select `wb ^ (mask & (wa ^ wb))` from `select-loop`. -/
def fxSelectWord (mask : Int) (wa wb : Nat) : Int :=
  fxXor (wb : Int) (fxAnd mask (fxXor (wa : Int) (wb : Int)))

theorem fxSelectWord_zero (wa wb : Nat) (_ha : wa < 2 ^ 32) (hb : wb < 2 ^ 32) :
    fxSelectWord 0 wa wb = (wb : Int) := by
  unfold fxSelectWord
  rw [fxAnd_zero_left]
  have hz : fxXor (wb : Int) ((0 : Nat) : Int) = ((wb ^^^ 0 : Nat) : Int) :=
    fxXor_nat_small wb 0 (by omega) (by omega)
  simpa [Nat.xor_zero] using hz

theorem fxSelectWord_neg1 (wa wb : Nat) (ha : wa < 2 ^ 32) (hb : wb < 2 ^ 32) :
    fxSelectWord (-1) wa wb = (wa : Int) := by
  unfold fxSelectWord
  rw [fxXor_nat_small wa wb (by omega) (by omega)]
  have hlt : wa ^^^ wb < 2 ^ 32 := Nat.xor_lt_two_pow (n := 32) ha hb
  rw [fxAnd_neg1_small (wa ^^^ wb) (by omega)]
  rw [fxXor_nat_small wb (wa ^^^ wb) (by omega) (by omega)]
  rw [Nat.xor_comm wa wb, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor]

/-- Exact Alien model of `(select-loop mask a b)` over zipped byte pairs:
    4-byte `bytes-u32-at` / `strbuf-push-u32!` words plus 1-byte tail. -/
def fxSelectLoopPairs (mask : Int) (ps : List (Nat × Nat)) : List Nat :=
  match ps with
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    let wa := u32Le a0 a1 a2 a3
    let wb := u32Le b0 b1 b2 b3
    u32ToBytes (fxSelectWord mask wa wb).toNat ++ fxSelectLoopPairs mask rest
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    [(fxSelectWord mask a0 b0).toNat, (fxSelectWord mask a1 b1).toNat, (fxSelectWord mask a2 b2).toNat]
  | [(a0, b0), (a1, b1)] =>
    [(fxSelectWord mask a0 b0).toNat, (fxSelectWord mask a1 b1).toNat]
  | [(a, b)] =>
    [(fxSelectWord mask a b).toNat]
  | [] => []
termination_by ps.length

/-- Exact Alien model of `(ct-select-bytes mask a b)` from `lib/exp/crypto_mlkem.aln`
    (4-byte `bytes-u32-at` / `strbuf-push-u32!` words plus 1-byte tail). -/
def fxSelectLoopW (mask : Int) (as bs : List Nat) : List Nat :=
  fxSelectLoopPairs mask (as.zip bs)

private theorem fxSelectLoopPairs_zero (ps : List (Nat × Nat))
    (hp : ∀ p ∈ ps, p.1 < 256 ∧ p.2 < 256) :
    fxSelectLoopPairs 0 ps = ps.map Prod.snd := by
  match ps with
  | [] => simp [fxSelectLoopPairs]
  | [(a, b)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a, b) (by simp)
    rw [fxSelectWord_zero a b (by omega) (by omega), Int.toNat_natCast]
  | [(a0, b0), (a1, b1)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    rw [fxSelectWord_zero a0 b0 ha0 hb0, fxSelectWord_zero a1 b1 ha1 hb1, Int.toNat_natCast, Int.toNat_natCast]
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp); have h2 := hp (a2, b2) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    have ha2 : a2 < 2 ^ 32 := by omega
    have hb2 : b2 < 2 ^ 32 := by omega
    rw [fxSelectWord_zero a0 b0 ha0 hb0, fxSelectWord_zero a1 b1 ha1 hb1, fxSelectWord_zero a2 b2 ha2 hb2,
        Int.toNat_natCast, Int.toNat_natCast, Int.toNat_natCast]
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have h2 := hp (a2, b2) (by simp); have h3 := hp (a3, b3) (by simp)
    have hwa := u32Le_lt a0 a1 a2 a3 h0.1 h1.1 h2.1 h3.1
    have hwb := u32Le_lt b0 b1 b2 b3 h0.2 h1.2 h2.2 h3.2
    have ih := fxSelectLoopPairs_zero rest (fun q hq => hp q (by simp [hq]))
    rw [fxSelectWord_zero _ _ hwa hwb, Int.toNat_natCast,
        u32ToBytes_u32Le b0 b1 b2 b3 h0.2 h1.2 h2.2 h3.2, ih]
    rfl
termination_by ps.length

private theorem fxSelectLoopPairs_neg1 (ps : List (Nat × Nat))
    (hp : ∀ p ∈ ps, p.1 < 256 ∧ p.2 < 256) :
    fxSelectLoopPairs (-1) ps = ps.map Prod.fst := by
  match ps with
  | [] => simp [fxSelectLoopPairs]
  | [(a, b)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a, b) (by simp)
    rw [fxSelectWord_neg1 a b (by omega) (by omega), Int.toNat_natCast]
  | [(a0, b0), (a1, b1)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    rw [fxSelectWord_neg1 a0 b0 ha0 hb0, fxSelectWord_neg1 a1 b1 ha1 hb1, Int.toNat_natCast, Int.toNat_natCast]
  | [(a0, b0), (a1, b1), (a2, b2)] =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons, List.map_nil]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp); have h2 := hp (a2, b2) (by simp)
    have ha0 : a0 < 2 ^ 32 := by omega
    have hb0 : b0 < 2 ^ 32 := by omega
    have ha1 : a1 < 2 ^ 32 := by omega
    have hb1 : b1 < 2 ^ 32 := by omega
    have ha2 : a2 < 2 ^ 32 := by omega
    have hb2 : b2 < 2 ^ 32 := by omega
    rw [fxSelectWord_neg1 a0 b0 ha0 hb0, fxSelectWord_neg1 a1 b1 ha1 hb1, fxSelectWord_neg1 a2 b2 ha2 hb2,
        Int.toNat_natCast, Int.toNat_natCast, Int.toNat_natCast]
  | (a0, b0) :: (a1, b1) :: (a2, b2) :: (a3, b3) :: rest =>
    rw [fxSelectLoopPairs]
    simp only [List.map_cons]
    have h0 := hp (a0, b0) (by simp); have h1 := hp (a1, b1) (by simp)
    have h2 := hp (a2, b2) (by simp); have h3 := hp (a3, b3) (by simp)
    have hwa := u32Le_lt a0 a1 a2 a3 h0.1 h1.1 h2.1 h3.1
    have hwb := u32Le_lt b0 b1 b2 b3 h0.2 h1.2 h2.2 h3.2
    have ih := fxSelectLoopPairs_neg1 rest (fun q hq => hp q (by simp [hq]))
    rw [fxSelectWord_neg1 _ _ hwa hwb, Int.toNat_natCast,
        u32ToBytes_u32Le a0 a1 a2 a3 h0.1 h1.1 h2.1 h3.1, ih]
    rfl
termination_by ps.length

private theorem map_snd_zip (as bs : List Nat) (hlen : as.length = bs.length) :
    (as.zip bs).map Prod.snd = bs := by
  match as, bs with
  | [], [] => rfl
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | _ :: as, b :: bs =>
    simp only [List.length_cons] at hlen
    simp only [List.zip_cons_cons, List.map_cons, map_snd_zip as bs (by omega)]

private theorem map_fst_zip (as bs : List Nat) (hlen : as.length = bs.length) :
    (as.zip bs).map Prod.fst = as := by
  match as, bs with
  | [], [] => rfl
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | a :: as, _ :: bs =>
    simp only [List.length_cons] at hlen
    simp only [List.zip_cons_cons, List.map_cons, map_fst_zip as bs (by omega)]

theorem fxSelectLoopW_zero (as bs : List Nat) (hlen : as.length = bs.length)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxSelectLoopW 0 as bs = bs := by
  unfold fxSelectLoopW
  rw [fxSelectLoopPairs_zero (as.zip bs) (mem_zip_lt ha hb), map_snd_zip as bs hlen]

theorem fxSelectLoopW_neg1 (as bs : List Nat) (hlen : as.length = bs.length)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxSelectLoopW (-1) as bs = as := by
  unfold fxSelectLoopW
  rw [fxSelectLoopPairs_neg1 (as.zip bs) (mem_zip_lt ha hb), map_fst_zip as bs hlen]

/-- Functional correctness of the masked Fujisaki-Okamoto selection modeled on `kem-decaps`.
    The loop cases depend only on public lengths; the selection uses bitwise operations. The `if`
    on the right is the specification, not a branch in the modeled algorithm. `kbar` and `kprime`
    stand for the precomputed `J(z || ct)` and `K'`, respectively; they need not differ. -/
theorem fo_implicit_rejection_exact (ct ct' kbar kprime : List Nat)
    (hct : ∀ x ∈ ct, x < 256) (hct' : ∀ x ∈ ct', x < 256)
    (hklen : kbar.length = kprime.length)
    (hkbar : ∀ x ∈ kbar, x < 256) (hkprime : ∀ x ∈ kprime, x < 256) :
    fxSelectLoopW (fxCtDiffMask ct ct') kbar kprime =
      if ct = ct' then kprime else kbar := by
  rw [fxCtDiffMask_spec ct ct' hct hct']
  by_cases heq : ct = ct'
  · simp only [heq, ↓reduceIte]
    exact fxSelectLoopW_zero kbar kprime hklen hkbar hkprime
  · simp only [heq, ↓reduceIte]
    exact fxSelectLoopW_neg1 kbar kprime hklen hkbar hkprime

/-- `ct-eq` in `lib/exp/crypto.aln` uses the same word/byte scan, but tests the final
    accumulator for zero directly and returns false on a length mismatch. -/
def fxCtEq (as bs : List Nat) : Bool :=
  if as.length ≠ bs.length then false else decide (fxDiffLoopW as bs 0 = 0)

theorem fxCtEq_spec (as bs : List Nat) (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxCtEq as bs = true ↔ as = bs := by
  unfold fxCtEq
  by_cases hlen : as.length = bs.length
  · rw [ite_eq_right (not_not_intro hlen), decide_eq_true_eq]
    have hdiff := fxDiffLoopW_eq as bs 0 (by decide) ha hb
    rw [Int.natCast_zero] at hdiff
    rw [hdiff, Int.natCast_eq_zero, diffLoopW_eq_zero_iff as bs 0 hlen ha hb]
    simp
  · have hne : as ≠ bs := fun h => hlen (congrArg List.length h)
    simp [hlen, hne]

/-- Model the rejection gate in `c/x25519` after the raw X25519 computation.
    `none` represents the error that the hybrid server and client propagate. -/
def x25519RejectAllZero (out : List Nat) : Option (List Nat) :=
  if fxCtEq out (List.replicate 32 0) then none else some out

theorem x25519_all_zero_rejected (out : List Nat) (hlen : out.length = 32)
    (hbytes : ∀ b ∈ out, b < 256) :
    x25519RejectAllZero out = none ↔ ∀ b ∈ out, b = 0 := by
  unfold x25519RejectAllZero
  have hzbytes : ∀ b ∈ List.replicate 32 0, b < 256 := by
    intro b hb
    rw [List.mem_replicate] at hb
    omega
  have hct := fxCtEq_spec out (List.replicate 32 0) hbytes hzbytes
  cases h : fxCtEq out (List.replicate 32 0) <;> simp only [h, Bool.false_eq_true,
    ↓reduceIte, reduceCtorEq, false_iff, true_iff] at hct ⊢
  · intro hall
    exact hct (List.eq_replicate_iff.mpr ⟨hlen, hall⟩)
  · exact (List.eq_replicate_iff.mp hct).2

/-- `X25519MLKEM768` hybrid shared secret combiner (`ss_mlkem || ss_x25519`):
    rejects all-zero X25519 shared secrets (fail closed) and otherwise produces the 64-byte concatenation. -/
def x25519Mlkem768Combine (ssMlkem ssX25519 : List Nat) : Option (List Nat) :=
  match x25519RejectAllZero ssX25519 with
  | none => none
  | some xss => some (ssMlkem ++ xss)

theorem x25519_mlkem768_hybrid_rejects_all_zero (ssMlkem ssX25519 : List Nat)
    (hml : ssMlkem.length = 32) (hx : ssX25519.length = 32)
    (hxbytes : ∀ b ∈ ssX25519, b < 256) :
    (x25519Mlkem768Combine ssMlkem ssX25519 = none ↔ ∀ b ∈ ssX25519, b = 0) ∧
    (∀ out, x25519Mlkem768Combine ssMlkem ssX25519 = some out →
      out = ssMlkem ++ ssX25519 ∧ out.length = 64) := by
  unfold x25519Mlkem768Combine
  have hrej := x25519_all_zero_rejected ssX25519 hx hxbytes
  cases h : x25519RejectAllZero ssX25519 with
  | none =>
    simp only [true_iff, reduceCtorEq, false_implies, forall_const, and_true]
    exact hrej.mp h
  | some xss =>
    have hxss : xss = ssX25519 := by
      unfold x25519RejectAllZero at h
      split at h <;> simp_all
    subst hxss
    constructor
    · simp only [reduceCtorEq, false_iff]
      intro hall
      have hnone := hrej.mpr hall
      rw [h] at hnone
      contradiction
    · intro out hout
      simp only [Option.some.injEq] at hout
      subst hout
      exact ⟨rfl, by simp [List.length_append, hml, hx]⟩

end MlKemProofs

#print axioms MlKemProofs.fxWrap_of_range
#print axioms MlKemProofs.fxWrap_emod
#print axioms MlKemProofs.fxAdd_eq
#print axioms MlKemProofs.fxSub_eq
#print axioms MlKemProofs.fxMul_eq
#print axioms MlKemProofs.fxShl_eq
#print axioms MlKemProofs.toU_nat
#print axioms MlKemProofs.fromU_small
#print axioms MlKemProofs.toU_neg1
#print axioms MlKemProofs.fxAnd_zero_left
#print axioms MlKemProofs.fxAnd_neg1_small
#print axioms MlKemProofs.fxXor_nat_small
#print axioms MlKemProofs.fxOr_nat_small
#print axioms MlKemProofs.fxAnd_mask_nat
#print axioms MlKemProofs.fxAnd_65535
#print axioms MlKemProofs.checkTree_spec
#print axioms MlKemProofs.powMod_eq
#print axioms MlKemProofs.q_prime_bounded
#print axioms MlKemProofs.q_prime_divisors
#print axioms MlKemProofs.zeta_pow_128
#print axioms MlKemProofs.zeta_pow_128_eq_neg1
#print axioms MlKemProofs.zeta_pow_256
#print axioms MlKemProofs.zeta_primitive_256
#print axioms MlKemProofs.q_mul_qinv_mod
#print axioms MlKemProofs.xor_32768_sub_32768
#print axioms MlKemProofs.fxMontRed_eq
#print axioms MlKemProofs.montRed_exact_div
#print axioms MlKemProofs.montRed_cong
#print axioms MlKemProofs.montRed_bounds
#print axioms MlKemProofs.fxMontRed_spec
#print axioms MlKemProofs.fxFqmul_spec
#print axioms MlKemProofs.fxBarrettRed_eq
#print axioms MlKemProofs.barrettRed_cong
#print axioms MlKemProofs.barrettRed_bounds
#print axioms MlKemProofs.fxBarrettRed_spec
#print axioms MlKemProofs.fxBarrettRed_bm_pairs_worst
#print axioms MlKemProofs.fxCaddQ_spec
#print axioms MlKemProofs.fxFreeze_spec
#print axioms MlKemProofs.alienZetas_length
#print axioms MlKemProofs.zetaAt_eq_alienZetas
#print axioms MlKemProofs.alienZetas_exact_all
#print axioms MlKemProofs.alienZetas_bounds_all
#print axioms MlKemProofs.invntt_factor_spec
#print axioms MlKemProofs.invntt_fused_scale_spec
#print axioms MlKemProofs.tomont_factor_spec
#print axioms MlKemProofs.ct_gs_butterfly_cancel
#print axioms MlKemProofs.ntt_zeta_pair_product_all
#print axioms MlKemProofs.invnttLayer_congr
#print axioms MlKemProofs.invnttLayer_nttLayer_cancel
#print axioms MlKemProofs.invnttLayer_scale
#print axioms MlKemProofs.invnttLayers_nttLayers_cancel
#print axioms MlKemProofs.invntt_ntt_invertible
#print axioms MlKemProofs.invnttLayerUnred_congr_invnttLayer
#print axioms MlKemProofs.invnttLayer128Fused_congr
#print axioms MlKemProofs.invnttFused_congr_invnttPoly
#print axioms MlKemProofs.invnttFused_ntt_invertible
#print axioms MlKemProofs.basemulZeta_spec
#print axioms MlKemProofs.basemulPair_spec
#print axioms MlKemProofs.basemulPair_spec_at
#print axioms MlKemProofs.nttLayer_bound
#print axioms MlKemProofs.nttPoly_bounds
#print axioms MlKemProofs.invnttLayer_bound
#print axioms MlKemProofs.invnttPoly_bounds
#print axioms MlKemProofs.invnttLayerUnred_bound
#print axioms MlKemProofs.invnttLayer_bound_gen
#print axioms MlKemProofs.invnttFused_bounds
#print axioms MlKemProofs.basemulPair_bounds
#print axioms MlKemProofs.basemulAcc_bounds
#print axioms MlKemProofs.basemulDeferred_spec
#print axioms MlKemProofs.basemulGenAcc_spec
#print axioms MlKemProofs.barrett_div_q_exact
#print axioms MlKemProofs.barrett_div_q_tight
#print axioms MlKemProofs.fips_round_div_q
#print axioms MlKemProofs.fxCompressD_eq_fips
#print axioms MlKemProofs.fxDecompressD_eq_fips
#print axioms MlKemProofs.roundQDivPow_values
#print axioms MlKemProofs.compress_decompress_dist_d1
#print axioms MlKemProofs.compress_decompress_dist_d4
#print axioms MlKemProofs.compress_decompress_dist_d5
#print axioms MlKemProofs.compress_decompress_dist_d10
#print axioms MlKemProofs.compress_decompress_dist_d11
#print axioms MlKemProofs.compress_decompress_circular_dist
#print axioms MlKemProofs.fxIsGeQ_spec
#print axioms MlKemProofs.countGeQ_zero_iff
#print axioms MlKemProofs.fxCountGeQLoop_eq
#print axioms MlKemProofs.fxEncLoop12_eq_byteEncode12
#print axioms MlKemProofs.fxEncLoop12_canonical_eq_byteEncode12
#print axioms MlKemProofs.fxDecLoop12_eq_byteDecode12
#print axioms MlKemProofs.fxDecLoop12_prefix
#print axioms MlKemProofs.fxEncD12Block_eq_byteEncode12
#print axioms MlKemProofs.fxDecD12Block_eq_byteDecode12
#print axioms MlKemProofs.fxDecD12_prefix
#print axioms MlKemProofs.byteDecode12_range
#print axioms MlKemProofs.byteDecode12_length
#print axioms MlKemProofs.byteEncode12_byteDecode12_eq
#print axioms MlKemProofs.byteDecode12_byteEncode12_eq
#print axioms MlKemProofs.ekValid_iff
#print axioms MlKemProofs.ekValid_fxDecLoop_iff
#print axioms MlKemProofs.ekValid_fxCountGeQ_iff
#print axioms MlKemProofs.ekValid_fxDecD12_iff
#print axioms MlKemProofs.ekValid_fxDecD12_countGeQ_iff
#print axioms MlKemProofs.ekValid_reencode
#print axioms MlKemProofs.ekValid_rho_independent
#print axioms MlKemProofs.fips203_param_lengths
#print axioms MlKemProofs.hybrid_concat_injective
#print axioms MlKemProofs.x25519_mlkem768_lengths
#print axioms MlKemProofs.u32Le_lt
#print axioms MlKemProofs.u32ToBytes_u32Le
#print axioms MlKemProofs.u32Le_inj
#print axioms MlKemProofs.diffLoopW_lt
#print axioms MlKemProofs.fxDiffLoopW_eq
#print axioms MlKemProofs.diffLoopW_eq_zero_iff
#print axioms MlKemProofs.fxCtDiffMask_spec
#print axioms MlKemProofs.decapsGuards_spec
#print axioms MlKemProofs.fxCtDiffMask_word_and_tail
#print axioms MlKemProofs.fxSelectWord_zero
#print axioms MlKemProofs.fxSelectWord_neg1
#print axioms MlKemProofs.fxSelectLoopW_zero
#print axioms MlKemProofs.fxSelectLoopW_neg1
#print axioms MlKemProofs.fo_implicit_rejection_exact
#print axioms MlKemProofs.fxCtEq_spec
#print axioms MlKemProofs.x25519_all_zero_rejected
#print axioms MlKemProofs.x25519_mlkem768_hybrid_rejects_all_zero
