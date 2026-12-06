/-
  MlKemProofs: Formal verification of Alien's pure FIPS 203 ML-KEM-768/1024 implementation
  (`lib/exp/crypto_mlkem_ntt.aln` and `lib/exp/crypto_mlkem.aln`), per `docs/ALIEN-CRYPTO-DESIGN.md` S4.2.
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
       `[-1664, 1664]` for all `|a| < 2^15` (including worst-case `bm-pairs` `8q = 26,632`), zero overflow.
     - `cadd-q`: maps `[-q, q)` into `[0, q)` branch-free with exact congruence mod `q`.
  4. All 128 NTT zetas & NTT/INTT invertibility + layer growth bounds:
     - Every one of Alien's 128 table entries equals `17^BitRev7(i) * 2^16 mod 3329` (centered in `[-1664, 1664]`).
     - Cooley-Tukey / Gentleman-Sande butterfly cancellation and all 127 zeta-pair inverse identities.
     - Full 7-layer NTT/INTT invertibility: `invntt(ntt(f)) = 2^16 * f mod q` and
       `montRed(invntt(ntt(f))) = f mod q` on `R_q = Z_q[X]/(X^256 + 1)`.
     - `basemul` computes exact multiplication in `Z_q[X]/(X^2 - gamma_p)` scaled by `2^-16 mod q`.
     - Layer growth bounds: `ntt` stays `< 7q` before layer 7 and `< 8q < 2^15` before Barrett reduction;
       `invntt` stays strictly in `(-q, q)` at every layer; `basemul-acc-at` (`k <= 4`) stays `< 8q < 2^15`.
  5. Division-free Barrett `Compress_d` / `Decompress_d` (anti-KyberSlash):
     - Exact multiply-shift `(y * 330282857) >> 40 = y / 3329` for all `y < 346,086,168` (tight bound!).
     - Exact equivalence of Alien's fixnum `compress-d` / `decompress-d` with FIPS 203 for all `x < 3329`,
       `d in {1, 4, 5, 10, 11}`, zero fixnum overflow.
     - v4.1 circular-distance bound: `distQ (decompressD (compressD x d) d) x <= round(q / 2^(d+1))`
       for every `x in [0, 3328]` and `d in {1, 4, 5, 10, 11}`.
  6. FIPS 203 S7.2 encapsulation key modulus check, S7.3 lengths & `X25519MLKEM768` combiner:
     - `ByteDecode_12` / `ByteEncode_12` round-trip and `count-ge-q` exactness.
     - `ekValid ek k` accepts iff `len(ek) = 384*k + 32` and every 12-bit coefficient of `ek[0..384*k]` is `< 3329`,
       preserving arbitrary 32-byte trailing seed `rho`.
     - Parameter set lengths (ML-KEM-768 / ML-KEM-1024) and `X25519MLKEM768` concatenation injectivity.
  7. Constant-time FO implicit rejection (`ct-diff-mask` & `ct-select-bytes`):
     - `ctDiffMask a b = 0` iff `a = b`, else `-1`.
     - `ctSelectBytes (ctDiffMask ct ct') kbar kprime = if ct = ct' then kprime else kbar`, branch-free.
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

/-- Combined specification for `fxBarrettRed` covering `|a| < 2^15` (including worst-case `bm-pairs` `8q = 26,632`). -/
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

/-- Single forward NTT layer of block half-size `len` (exact functional model of `ntt-blocks` + `ntt-bf`). -/
def nttLayer (len : Nat) (f : Nat → Int) (i : Nat) : Int :=
  let block := i / (2 * len)
  let off := i % (2 * len)
  let z := zetaAt (128 / len + block)
  if off < len then
    f i + montRed (z * f (i + len))
  else
    f (i - len) - montRed (z * f i)

/-- Single inverse NTT layer of block half-size `len` (exact functional model of `invntt-blocks` + `invntt-bf`). -/
def invnttLayer (len : Nat) (f : Nat → Int) (i : Nat) : Int :=
  let block := i / (2 * len)
  let off := i % (2 * len)
  let z := zetaAt (256 / len - 1 - block)
  if off < len then
    barrettRed (f i + f (i + len))
  else
    montRed (z * (f i - f (i - len)))

/-- All 7 forward NTT layers (`len = 128, 64, 32, 16, 8, 4, 2`). -/
def nttLayers (f : Nat → Int) : Nat → Int :=
  nttLayer 2 (nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))))

/-- Forward NTT (`ntt-at`): 7 Cooley-Tukey layers followed by Barrett reduction (`reduce-at`). -/
def nttPoly (f : Nat → Int) (i : Nat) : Int :=
  barrettRed (nttLayers f i)

/-- All 7 inverse NTT layers (`len = 2, 4, 8, 16, 32, 64, 128`). -/
def invnttLayers (f : Nat → Int) : Nat → Int :=
  invnttLayer 128 (invnttLayer 64 (invnttLayer 32 (invnttLayer 16 (invnttLayer 8 (invnttLayer 4 (invnttLayer 2 f))))))

/-- Inverse NTT (`invntt-at`): 7 Gentleman-Sande layers followed by `scale-mont` with `1441`. -/
def invnttPoly (f : Nat → Int) (i : Nat) : Int :=
  montRed (F_INVNTT * invnttLayers f i)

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

/-- Full `invntt(ntt(f))` theorem: Alien's `invntt-at (ntt-at f)` computes `2^16 * f (mod 3329)`,
    so `montRed (invnttPoly (nttPoly f) i) = f i (mod 3329)`. -/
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

/-- Layer growth bound for one forward NTT layer: `|f i| < B` (with `B <= 7q`) implies `|nttLayer len f i| < B + q`. -/
theorem nttLayer_bound (s : Nat) (hs : s < 7) (f : Nat → Int) (B : Int)
    (hB : B ≤ 7 * Q) (hf : ∀ j < 256, -B < f j ∧ f j < B) (i : Nat) (hi : i < 256) :
    -(B + Q) < nttLayer (2 ^ (s + 1)) f i ∧ nttLayer (2 ^ (s + 1)) f i < B + Q := by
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
  change -(B + Q) < nttLayer len f i ∧ nttLayer len f i < B + Q
  unfold nttLayer
  dsimp only
  by_cases hoff : i % (2 * len) < len
  · simp only [hoff, ↓reduceIte]
    have hi2 : i + len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i + len) hi2
    have hprod := int_mul_bound (zetaAt (128 / len + i / (2 * len))) (f (i + len)) 1664 (7 * Q)
      (by decide) hz.1 hz.2 (by omega) (by omega)
    have hm := montRed_bounds (zetaAt (128 / len + i / (2 * len)) * f (i + len))
      (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)
    omega
  · simp only [hoff, ↓reduceIte]
    have hi2 : i - len < 256 := by omega
    have hfi := hf i hi
    have hfi2 := hf (i - len) hi2
    have hprod := int_mul_bound (zetaAt (128 / len + i / (2 * len))) (f i) 1664 (7 * Q)
      (by decide) hz.1 hz.2 (by omega) (by omega)
    have hm := montRed_bounds (zetaAt (128 / len + i / (2 * len)) * f i)
      (by unfold Q at hprod ⊢; omega) (by unfold Q at hprod ⊢; omega)
    omega

/-- Full 7-layer forward NTT bound: inputs in `(-q, q)` grow by at most `+q` per layer (`< 7q` before layer 7,
    `< 8q = 26,632 < 2^15` before Barrett reduction), and `nttPoly` outputs in `[-1664, 1664]`. -/
theorem nttPoly_bounds (f : Nat → Int) (hf : ∀ j < 256, -Q < f j ∧ f j < Q) (i : Nat) (hi : i < 256) :
    -(8 * Q) < nttLayers f i ∧ nttLayers f i < 8 * Q ∧
    -1664 ≤ nttPoly f i ∧ nttPoly f i ≤ 1664 := by
  have b6 : ∀ j < 256, -(2 * Q) < nttLayer 128 f j ∧ nttLayer 128 f j < 2 * Q := by
    intro j hj
    have h := nttLayer_bound 6 (by decide) f Q (by unfold Q; omega) hf j hj
    have heq : 2 ^ (6 + 1) = 128 := by decide
    rw [heq] at h; omega
  have b5 : ∀ j < 256, -(3 * Q) < nttLayer 64 (nttLayer 128 f) j ∧ nttLayer 64 (nttLayer 128 f) j < 3 * Q := by
    intro j hj
    have h := nttLayer_bound 5 (by decide) _ (2 * Q) (by unfold Q; omega) b6 j hj
    have heq : 2 ^ (5 + 1) = 64 := by decide
    rw [heq] at h; omega
  have b4 : ∀ j < 256, -(4 * Q) < nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j ∧
      nttLayer 32 (nttLayer 64 (nttLayer 128 f)) j < 4 * Q := by
    intro j hj
    have h := nttLayer_bound 4 (by decide) _ (3 * Q) (by unfold Q; omega) b5 j hj
    have heq : 2 ^ (4 + 1) = 32 := by decide
    rw [heq] at h; omega
  have b3 : ∀ j < 256, -(5 * Q) < nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j ∧
      nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))) j < 5 * Q := by
    intro j hj
    have h := nttLayer_bound 3 (by decide) _ (4 * Q) (by unfold Q; omega) b4 j hj
    have heq : 2 ^ (3 + 1) = 16 := by decide
    rw [heq] at h; omega
  have b2 : ∀ j < 256, -(6 * Q) < nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j ∧
      nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f)))) j < 6 * Q := by
    intro j hj
    have h := nttLayer_bound 2 (by decide) _ (5 * Q) (by unfold Q; omega) b3 j hj
    have heq : 2 ^ (2 + 1) = 8 := by decide
    rw [heq] at h; omega
  have b1 : ∀ j < 256, -(7 * Q) < nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j ∧
      nttLayer 4 (nttLayer 8 (nttLayer 16 (nttLayer 32 (nttLayer 64 (nttLayer 128 f))))) j < 7 * Q := by
    intro j hj
    have h := nttLayer_bound 1 (by decide) _ (6 * Q) (by unfold Q; omega) b2 j hj
    have heq : 2 ^ (1 + 1) = 4 := by decide
    rw [heq] at h; omega
  have b0 : -(8 * Q) < nttLayers f i ∧ nttLayers f i < 8 * Q := by
    unfold nttLayers
    have h := nttLayer_bound 0 (by decide) _ (7 * Q) (by unfold Q; omega) b1 i hi
    have heq : 2 ^ (0 + 1) = 2 := by decide
    rw [heq] at h; omega
  have hbar := barrettRed_bounds (nttLayers f i) (by unfold Q at b0; omega) (by unfold Q at b0; omega)
  exact ⟨b0.1, b0.2, hbar.1, hbar.2⟩

/-- Every inverse NTT layer preserves strict `(-q, q)` bounds (zero overflow at every layer). -/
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

/-- Full 7-layer inverse NTT output lies strictly in `(-q, q)`. -/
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

/-- `basemulPair` output lies strictly in `(-2q, 2q)`, so summing `k <= 4` pairs in `bm-pairs`
    stays strictly below `8q = 26,632 < 2^15` (zero overflow before Barrett reduction). -/
theorem basemulPair_bounds (a0 a1 b0 b1 z : Int)
    (ha0 : -Q < a0 ∧ a0 < Q) (ha1 : -Q < a1 ∧ a1 < Q)
    (hb0 : -Q < b0 ∧ b0 < Q) (hb1 : -Q < b1 ∧ b1 < Q)
    (hz : -1664 ≤ z ∧ z ≤ 1664) :
    -(2 * Q) < (basemulPair a0 a1 b0 b1 z).1 ∧ (basemulPair a0 a1 b0 b1 z).1 < 2 * Q ∧
    -(2 * Q) < (basemulPair a0 a1 b0 b1 z).2 ∧ (basemulPair a0 a1 b0 b1 z).2 < 2 * Q := by
  dsimp only [basemulPair]
  have p11 := int_mul_bound a1 b1 Q Q (by unfold Q; omega) (by omega) (by omega) (by omega) (by omega)
  have m11 := montRed_bounds (a1 * b1) (by unfold Q at p11 ⊢; omega) (by unfold Q at p11 ⊢; omega)
  have pz := int_mul_bound (montRed (a1 * b1)) z Q 1664 (by unfold Q; omega)
      (by omega) (by omega) hz.1 hz.2
  have mz := montRed_bounds (montRed (a1 * b1) * z) (by unfold Q at pz ⊢; omega) (by unfold Q at pz ⊢; omega)
  have p00 := int_mul_bound a0 b0 Q Q (by unfold Q; omega) (by omega) (by omega) (by omega) (by omega)
  have m00 := montRed_bounds (a0 * b0) (by unfold Q at p00 ⊢; omega) (by unfold Q at p00 ⊢; omega)
  have p01 := int_mul_bound a0 b1 Q Q (by unfold Q; omega) (by omega) (by omega) (by omega) (by omega)
  have m01 := montRed_bounds (a0 * b1) (by unfold Q at p01 ⊢; omega) (by unfold Q at p01 ⊢; omega)
  have p10 := int_mul_bound a1 b0 Q Q (by unfold Q; omega) (by omega) (by omega) (by omega) (by omega)
  have m10 := montRed_bounds (a1 * b0) (by unfold Q at p10 ⊢; omega) (by unfold Q at p10 ⊢; omega)
  omega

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

/-- `count-ge-q` over a list of 12-bit decoded coefficients. -/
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

/-- `ByteDecode_12`: unpack 3 bytes into two 12-bit little-endian coefficients (matching `dec-loop`). -/
def byteDecode12 : List Nat → List Nat
  | b0 :: b1 :: b2 :: rest =>
    (b0 % 256 + (b1 % 16) * 256) :: ((b1 / 16) % 16 + (b2 % 256) * 16) :: byteDecode12 rest
  | _ => []

/-- `ByteEncode_12`: pack two 12-bit coefficients into 3 bytes (matching `enc-loop`). -/
def byteEncode12 : List Nat → List Nat
  | c0 :: c1 :: rest =>
    (c0 % 256) :: ((c0 / 256) % 16 + (c1 % 16) * 16) :: ((c1 / 16) % 256) :: byteEncode12 rest
  | _ => []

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

/-! ## Section 7: Constant-Time FO Implicit Rejection (`ct-diff-mask` & `ct-select-bytes`) -/

/-- Constant-time OR-of-XOR accumulator over byte lists (exact model of `diff-loop`). -/
def diffAcc : List Nat → List Nat → Nat
  | a :: as, b :: bs => (a ^^^ b) ||| diffAcc as bs
  | _, _ => 0

theorem diffAcc_lt (as bs : List Nat) (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    diffAcc as bs < 256 := by
  match as, bs with
  | [], _ => simp [diffAcc]
  | _ :: _, [] => simp [diffAcc]
  | a :: as, b :: bs =>
    simp only [diffAcc]
    have ha0 : a < 256 := ha a (by simp)
    have hb0 : b < 256 := hb b (by simp)
    have hxor : a ^^^ b < 256 := Nat.xor_lt_two_pow (n := 8) ha0 hb0
    have hrec : diffAcc as bs < 256 :=
      diffAcc_lt as bs (fun x hx => ha x (by simp [hx])) (fun x hx => hb x (by simp [hx]))
    exact Nat.or_lt_two_pow (n := 8) hxor hrec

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

theorem diffAcc_eq_zero_iff (as bs : List Nat) (hlen : as.length = bs.length) :
    diffAcc as bs = 0 ↔ as = bs := by
  match as, bs with
  | [], [] => simp [diffAcc]
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | a :: as, b :: bs =>
    simp only [List.length_cons] at hlen
    simp only [diffAcc, nat_or_eq_zero_iff, nat_xor_eq_zero_iff, List.cons.injEq]
    rw [diffAcc_eq_zero_iff as bs (by omega)]

/-- Exact Alien fixnum model of `(ct-diff-mask a b)` from `lib/exp/crypto_mlkem.aln`. -/
def fxCtDiffMask (as bs : List Nat) : Int :=
  if as.length ≠ bs.length then -1
  else fxShr (fxSub 0 (diffAcc as bs : Int)) 60

/-- `fxCtDiffMask a b = 0` iff `a = b`, and `-1` otherwise (branch-free for equal-length inputs). -/
theorem fxCtDiffMask_spec (as bs : List Nat) (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxCtDiffMask as bs = if as = bs then 0 else -1 := by
  unfold fxCtDiffMask
  by_cases hlen : as.length ≠ bs.length
  · have hne : as ≠ bs := fun h => hlen (congrArg List.length h)
    have h1 : (if as.length ≠ bs.length then (-1 : Int) else fxShr (fxSub 0 (diffAcc as bs : Int)) 60) = -1 := by
      simp [hlen]
    have h2 : (if as = bs then (0 : Int) else -1) = -1 := by simp [hne]
    rw [h1, h2]
  · simp only [hlen, ↓reduceIte]
    have heqLen : as.length = bs.length := by omega
    have hlt : diffAcc as bs < 256 := diffAcc_lt as bs ha hb
    unfold fxShr
    rw [fxSub_eq 0 (diffAcc as bs : Int) (by omega) (by omega)]
    by_cases heq : as = bs
    · have hz : diffAcc as bs = 0 := (diffAcc_eq_zero_iff as bs heqLen).mpr heq
      rw [hz]; simp [heq]
    · simp only [heq, ↓reduceIte]
      have hnz : diffAcc as bs ≠ 0 := fun hz => heq ((diffAcc_eq_zero_iff as bs heqLen).mp hz)
      omega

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

/-- Exact Alien model of `(ct-select-bytes mask a b)` over equal-length byte lists. -/
def fxCtSelectBytes (mask : Int) : List Nat → List Nat → List Int
  | a :: as, b :: bs => fxSelectWord mask a b :: fxCtSelectBytes mask as bs
  | _, _ => []

theorem fxCtSelectBytes_zero (as bs : List Nat) (hlen : as.length = bs.length)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxCtSelectBytes 0 as bs = bs.map Int.ofNat := by
  match as, bs with
  | [], [] => rfl
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | a :: as, b :: bs =>
    simp only [List.length_cons] at hlen
    simp only [fxCtSelectBytes, List.map_cons]
    have ha0 : a < 256 := ha a (by simp)
    have hb0 : b < 256 := hb b (by simp)
    rw [fxSelectWord_zero a b (by omega) (by omega)]
    rw [fxCtSelectBytes_zero as bs (by omega)
      (fun x hx => ha x (by simp [hx])) (fun x hx => hb x (by simp [hx]))]
    rfl

theorem fxCtSelectBytes_neg1 (as bs : List Nat) (hlen : as.length = bs.length)
    (ha : ∀ x ∈ as, x < 256) (hb : ∀ x ∈ bs, x < 256) :
    fxCtSelectBytes (-1) as bs = as.map Int.ofNat := by
  match as, bs with
  | [], [] => rfl
  | [], _ :: _ => simp at hlen
  | _ :: _, [] => simp at hlen
  | a :: as, b :: bs =>
    simp only [List.length_cons] at hlen
    simp only [fxCtSelectBytes, List.map_cons]
    have ha0 : a < 256 := ha a (by simp)
    have hb0 : b < 256 := hb b (by simp)
    rw [fxSelectWord_neg1 a b (by omega) (by omega)]
    rw [fxCtSelectBytes_neg1 as bs (by omega)
      (fun x hx => ha x (by simp [hx])) (fun x hx => hb x (by simp [hx]))]
    rfl

/-- Full constant-time Fujisaki-Okamoto implicit rejection theorem (`kem-decaps` in `lib/exp/crypto_mlkem.aln`):
    `ct-select-bytes (ct-diff-mask ct ct') kbar kprime` returns `kprime` (`K'`) iff `ct = ct'`,
    and `kbar` (`J(z || ct)`) otherwise, with zero secret-dependent branch. -/
theorem fo_implicit_rejection_exact (ct ct' kbar kprime : List Nat)
    (hct : ∀ x ∈ ct, x < 256) (hct' : ∀ x ∈ ct', x < 256)
    (hklen : kbar.length = kprime.length)
    (hkbar : ∀ x ∈ kbar, x < 256) (hkprime : ∀ x ∈ kprime, x < 256) :
    fxCtSelectBytes (fxCtDiffMask ct ct') kbar kprime =
      if ct = ct' then kprime.map Int.ofNat else kbar.map Int.ofNat := by
  rw [fxCtDiffMask_spec ct ct' hct hct']
  by_cases heq : ct = ct'
  · simp only [heq, ↓reduceIte]
    exact fxCtSelectBytes_zero kbar kprime hklen hkbar hkprime
  · simp only [heq, ↓reduceIte]
    exact fxCtSelectBytes_neg1 kbar kprime hklen hkbar hkprime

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
#print axioms MlKemProofs.tomont_factor_spec
#print axioms MlKemProofs.ct_gs_butterfly_cancel
#print axioms MlKemProofs.ntt_zeta_pair_product_all
#print axioms MlKemProofs.invnttLayer_congr
#print axioms MlKemProofs.invnttLayer_nttLayer_cancel
#print axioms MlKemProofs.invnttLayer_scale
#print axioms MlKemProofs.invnttLayers_nttLayers_cancel
#print axioms MlKemProofs.invntt_ntt_invertible
#print axioms MlKemProofs.basemulPair_spec
#print axioms MlKemProofs.nttLayer_bound
#print axioms MlKemProofs.nttPoly_bounds
#print axioms MlKemProofs.invnttLayer_bound
#print axioms MlKemProofs.invnttPoly_bounds
#print axioms MlKemProofs.basemulPair_bounds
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
#print axioms MlKemProofs.byteDecode12_range
#print axioms MlKemProofs.byteDecode12_length
#print axioms MlKemProofs.byteEncode12_byteDecode12_eq
#print axioms MlKemProofs.byteDecode12_byteEncode12_eq
#print axioms MlKemProofs.ekValid_iff
#print axioms MlKemProofs.ekValid_rho_independent
#print axioms MlKemProofs.fips203_param_lengths
#print axioms MlKemProofs.hybrid_concat_injective
#print axioms MlKemProofs.x25519_mlkem768_lengths
#print axioms MlKemProofs.diffAcc_lt
#print axioms MlKemProofs.diffAcc_eq_zero_iff
#print axioms MlKemProofs.fxCtDiffMask_spec
#print axioms MlKemProofs.fxSelectWord_zero
#print axioms MlKemProofs.fxSelectWord_neg1
#print axioms MlKemProofs.fxCtSelectBytes_zero
#print axioms MlKemProofs.fxCtSelectBytes_neg1
#print axioms MlKemProofs.fo_implicit_rejection_exact
