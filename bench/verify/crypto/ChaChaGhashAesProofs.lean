-- @alien-proof: design-spec
/-
  ChaChaGhashAesProofs: mathematical foundations of Alien's symmetric AEADs, ChaCha20 (lib/crypto.aln,
  RFC 8439), AES-128 and AES-128-GCM (lib/acr_tls.aln, FIPS 197 and NIST SP 800-38D). Init-only Lean 4
  (no Mathlib, no Lake); every finite check is a kernel-checked `decide +kernel`.

  What is proved:
  1. ChaCha20. The quarter-round `qr` on `UInt32^4` has the explicit inverse `invQr` (`invQr_qr`,
     `qr_invQr`), so it is a bijection. The Alien fixnum model `qrN` (`u32`, `rotl32` of lib/crypto.aln)
     equals `qr` word for word (`qrN_toNat`), every intermediate stays below 2^48 < 2^60
     (`add_no_overflow`, `rotl_no_overflow`), and the double round and the 20-round core stay in
     `[0, 2^32)` (`chacha_core_nat`, `chacha_core_bounds_nat`). RFC 8439 2.1.1 (quarter round) and 2.3.2
     (block function, before and after the feed-forward) hold. `chacha20-check-inputs` is modelled
     exactly: under it the payload counters of seal/open are `1 .. 2^32 - 1`, distinct, never the
     Poly1305 one-time-key block 0 (`chacha_seal_counter_separation`, `chacha_seal_counters_distinct`), and
     the accepted length is exactly `<= 64 (2^32 - 1)` bytes (`chacha_seal_len_iff`, fail closed beyond).
     AES-GCM counters (`aes-gcm-inputs-ok`, `aes-gcm-ctr`) never wrap and never hit `J0 = 1`. The
     constant-time tag compare is sound and complete (`ctEq_iff`) and open is verify-before-decrypt.
  2. GHASH. `gfmul` is NIST SP 800-38D Algorithm 1 written as a sum over the set bits of X, with the
     reduction constant `R = 0xE1 << 120`. It is commutative, associative, distributes over XOR, has
     identity `0x80 << 120` and zero `0` (`gf_comm`, `gf_assoc`, `gf_xor_left/right`, `gf_one_left/right`,
     `gf_zero_left/right`). `mulX` is multiplication by `x` modulo `x^128 + x^7 + x^2 + x + 1` on the
     bit-reflected representation (`mulX_is_mul_x_mod_P`). The bit-serial loop (`gfmulBits_eq`) and the
     Shoup 4-bit table method with its 16-entry reduction table (`gfmulShoup_eq`) equal `gfmul` for all
     inputs. The Alien branch-free Karatsuba step (`clmul-32x16`, `ghash-karatsuba-step`, 61-bit fixnum
     semantics) agrees with `gfmul` on the NIST data and on corner operands, and its GHASH loop
     reproduces the NIST GHASH values (`karatsuba_step_vectors`, `ghash_alien_test_cases`).
  3. AES. The branch-free `aes-xtime` (fixnum and `UInt8` forms) is multiplication by `x` in
     `GF(2^8) = GF(2)[x]/(x^8 + x^4 + x^3 + x + 1)` on all 256 bytes (`xtime_exact`). The S-box table of
     lib/acr_tls.aln and InvSBox are mutual inverses on all 256 bytes (`sbox_inverse`). MixColumns and
     InvMixColumns are XOR-linear and the circulant matrices satisfy `M^-1 M = M M^-1 = I` over GF(2^8)
     (`mix_matrix_inverse`), hence `invMix_mix` / `mix_invMix` on all of `GF(2^8)^4`. Every AES round, the
     final round and the whole cipher are bijections on byte states (`aesRound_bijective`,
     `cipher_bijective`, `aes128_bijective`). FIPS 197 Appendix B and C.1 hold.
  4. Alien AES bridge. The SWAR `aes-mix-column` equals MixColumns + AddRoundKey on every 32-bit column
     (`aes_mix_column_swar`, carry-free `* 27` in `mul27_swar`), and the packed-word key schedule plus the
     unrolled 10-round block of lib/acr_tls.aln equal the FIPS 197 cipher for every key and block
     (`aes_alien_block_spec`); all packed intermediates stay below 2^57 (`aes_packed_no_overflow`).
  5. AES-128-GCM. GCM Test Cases 1, 2 and 3 (ciphertext and tag) and their hash subkeys hold.

  Model scope: strings are modelled as byte lists or little-endian words; `byte` bounds checks and the
  `i64-vec` round-key vector are modelled as total lookups. The generic carry-free correctness of
  `clmul-32x16` and the Karatsuba recombination for ALL operands is checked here on test vectors only (the
  extracted bridge is scheduled for M2). The tree has no AES-256 implementation, so AES-256 is out of scope.
-/

set_option maxRecDepth 100000
set_option linter.unusedSimpArgs false

namespace ChaChaGhashAesProofs

/-! ## Part 1: ChaCha20 (RFC 8439) -/

def rotl (x n : UInt32) : UInt32 := (x <<< n) ||| (x >>> (32 - n))
def rotr (x n : UInt32) : UInt32 := (x >>> n) ||| (x <<< (32 - n))

theorem bv_rot (x : BitVec 32) (n : Nat) (h1 : 0 < n) (h2 : n < 32) :
    (((x <<< n) ||| (x >>> (32 - n))) >>> n) ||| (((x <<< n) ||| (x >>> (32 - n))) <<< (32 - n)) = x := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  simp only [BitVec.getLsbD_or, BitVec.getLsbD_shiftLeft, BitVec.getLsbD_ushiftRight]
  have e1 : x.getLsbD (32 - n + (n + i)) = false := BitVec.getLsbD_of_ge x _ (by omega)
  by_cases b : i < 32 - n
  · have : n + i < 32 := by omega
    have : ¬ (n + i < n) := by omega
    simp [*]
  · have : ¬ (n + i < 32) := by omega
    have : i - (32 - n) < 32 := by omega
    have : i - (32 - n) < n := by omega
    have e2 : 32 - n + (i - (32 - n)) = i := by omega
    simp [*]

theorem bv_rot' (x : BitVec 32) (n : Nat) (h1 : 0 < n) (h2 : n < 32) :
    (((x >>> n) ||| (x <<< (32 - n))) <<< n) ||| (((x >>> n) ||| (x <<< (32 - n))) >>> (32 - n)) = x := by
  have h := bv_rot x (32 - n) (by omega) (by omega)
  have e : 32 - (32 - n) = n := by omega
  rw [e] at h
  rw [BitVec.or_comm (x >>> n), BitVec.or_comm]
  exact h

theorem rot_shift_amt (n : Nat) (h2 : n < 32) (hn : (UInt32.ofNat n).toBitVec % 32 = BitVec.ofNat 32 n)
    (hm : (32 - UInt32.ofNat n).toBitVec % 32 = BitVec.ofNat 32 (32 - n)) (x : BitVec 32) :
    x <<< ((UInt32.ofNat n).toBitVec % 32) = x <<< n ∧ x >>> ((UInt32.ofNat n).toBitVec % 32) = x >>> n ∧
    x <<< ((32 - UInt32.ofNat n).toBitVec % 32) = x <<< (32 - n) ∧
    x >>> ((32 - UInt32.ofNat n).toBitVec % 32) = x >>> (32 - n) := by
  have e1 : n % 2 ^ 32 = n := Nat.mod_eq_of_lt (by omega)
  have e2 : (32 - n) % 2 ^ 32 = 32 - n := Nat.mod_eq_of_lt (by omega)
  refine ⟨?_, ?_, ?_, ?_⟩ <;>
    simp only [hn, hm, BitVec.shiftLeft_eq', BitVec.ushiftRight_eq', BitVec.toNat_ofNat, e1, e2]

theorem rot_inv (x : UInt32) (n : Nat) (h1 : 0 < n) (h2 : n < 32)
    (hn : (UInt32.ofNat n).toBitVec % 32 = BitVec.ofNat 32 n)
    (hm : (32 - UInt32.ofNat n).toBitVec % 32 = BitVec.ofNat 32 (32 - n)) :
    rotr (rotl x (UInt32.ofNat n)) (UInt32.ofNat n) = x ∧ rotl (rotr x (UInt32.ofNat n)) (UInt32.ofNat n) = x := by
  constructor <;> apply UInt32.eq_of_toBitVec_eq <;>
    simp only [rotr, rotl, UInt32.toBitVec_or, UInt32.toBitVec_shiftLeft, UInt32.toBitVec_shiftRight,
      rot_shift_amt n h2 hn hm]
  · exact bv_rot _ n h1 h2
  · exact bv_rot' _ n h1 h2

theorem rot16 (x : UInt32) : rotr (rotl x 16) 16 = x ∧ rotl (rotr x 16) 16 = x :=
  rot_inv x 16 (by decide) (by decide) (by decide) (by decide)
theorem rot12 (x : UInt32) : rotr (rotl x 12) 12 = x ∧ rotl (rotr x 12) 12 = x :=
  rot_inv x 12 (by decide) (by decide) (by decide) (by decide)
theorem rot8 (x : UInt32) : rotr (rotl x 8) 8 = x ∧ rotl (rotr x 8) 8 = x :=
  rot_inv x 8 (by decide) (by decide) (by decide) (by decide)
theorem rot7 (x : UInt32) : rotr (rotl x 7) 7 = x ∧ rotl (rotr x 7) 7 = x :=
  rot_inv x 7 (by decide) (by decide) (by decide) (by decide)

abbrev Q (α : Type) := α × α × α × α

def qr : Q UInt32 → Q UInt32
  | (a, b, c, d) =>
    let a := a + b; let d := rotl (d ^^^ a) 16
    let c := c + d; let b := rotl (b ^^^ c) 12
    let a := a + b; let d := rotl (d ^^^ a) 8
    let c := c + d; let b := rotl (b ^^^ c) 7
    (a, b, c, d)

def invQr : Q UInt32 → Q UInt32
  | (a, b, c, d) =>
    let b := rotr b 7 ^^^ c; let c := c - d
    let d := rotr d 8 ^^^ a; let a := a - b
    let b := rotr b 12 ^^^ c; let c := c - d
    let d := rotr d 16 ^^^ a; let a := a - b
    (a, b, c, d)

theorem invQr_qr (s : Q UInt32) : invQr (qr s) = s := by
  obtain ⟨a, b, c, d⟩ := s
  simp [qr, invQr, (rot16 _).1, (rot12 _).1, (rot8 _).1, (rot7 _).1, UInt32.xor_assoc]

theorem qr_invQr (s : Q UInt32) : qr (invQr s) = s := by
  obtain ⟨a, b, c, d⟩ := s
  simp [qr, invQr, (rot16 _).2, (rot12 _).2, (rot8 _).2, (rot7 _).2, UInt32.xor_assoc]

theorem qr_rfc8439_2_1_1 : qr (0x11111111, 0x01020304, 0x9b8d6f43, 0x01234567) =
    (0xea2a92f4, 0xcb1cf8ce, 0x4581472e, 0x5881c4bb) := by decide

/-- Alien `u32`: mask to the low 32 bits. -/
def u32 (x : Nat) : Nat := x &&& 4294967295
/-- Alien `rotl32` from `lib/crypto.aln`. -/
def rotlN (x n : Nat) : Nat := ((x <<< n) ||| (x >>> (32 - n))) &&& 4294967295

def qrN : Q Nat → Q Nat
  | (a, b, c, d) =>
    let a := u32 (a + b); let d := rotlN (d ^^^ a) 16
    let c := u32 (c + d); let b := rotlN (b ^^^ c) 12
    let a := u32 (a + b); let d := rotlN (d ^^^ a) 8
    let c := u32 (c + d); let b := rotlN (b ^^^ c) 7
    (a, b, c, d)

theorem mask32 (x : Nat) : x &&& 4294967295 = x % 2 ^ 32 := Nat.and_two_pow_sub_one_eq_mod x 32

theorem u32_toNat (a b : UInt32) : u32 (a.toNat + b.toNat) = (a + b).toNat := by
  rw [u32, mask32, UInt32.toNat_add]

theorem or_mod32 (x n m : Nat) (hx : x < 2 ^ 32) :
    ((x <<< n) ||| (x >>> m)) % 2 ^ 32 = (x <<< n) % 2 ^ 32 ||| (x >>> m) := by
  apply Nat.eq_of_testBit_eq
  intro i
  simp only [Nat.testBit_mod_two_pow, Nat.testBit_or]
  by_cases h : i < 32
  · simp [h]
  · have : (x >>> m).testBit i = false := by
      rw [Nat.testBit_shiftRight]
      exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by omega) (by omega)))
    simp [h, this]

theorem rotlN_toNat (x : UInt32) (n : Nat) (h1 : 0 < n) (h2 : n < 32)
    (hn : (UInt32.ofNat n).toNat % 32 = n) (hm : (32 - UInt32.ofNat n).toNat = 32 - n) :
    rotlN x.toNat n = (rotl x (UInt32.ofNat n)).toNat := by
  rw [rotlN, mask32, or_mod32 _ _ _ x.toNat_lt, rotl, UInt32.toNat_or, UInt32.toNat_shiftLeft,
    UInt32.toNat_shiftRight, hn, hm]
  have : (32 - n) % 32 = 32 - n := Nat.mod_eq_of_lt (by omega)
  rw [this]

theorem qrN_toNat (a b c d : UInt32) :
    qrN (a.toNat, b.toNat, c.toNat, d.toNat) =
      let r := qr (a, b, c, d); (r.1.toNat, r.2.1.toNat, r.2.2.1.toNat, r.2.2.2.toNat) := by
  simp only [qrN, qr, u32_toNat, ← UInt32.toNat_xor,
    rotlN_toNat _ 16 (by decide) (by decide) (by decide) (by decide),
    rotlN_toNat _ 12 (by decide) (by decide) (by decide) (by decide),
    rotlN_toNat _ 8 (by decide) (by decide) (by decide) (by decide),
    rotlN_toNat _ 7 (by decide) (by decide) (by decide) (by decide)]
  rfl

def FX_MAX : Nat := 2 ^ 60

theorem add_no_overflow (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) :
    a + b < 2 ^ 33 ∧ 2 ^ 33 < FX_MAX ∧ u32 (a + b) < 2 ^ 32 := by
  refine ⟨by omega, by decide, ?_⟩
  rw [u32, mask32]; exact Nat.mod_lt _ (by decide)

theorem xor_no_overflow (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) : a ^^^ b < 2 ^ 32 :=
  Nat.xor_lt_two_pow ha hb

theorem rotl_no_overflow (x n : Nat) (hx : x < 2 ^ 32) (hn : n ≤ 16) :
    x <<< n < 2 ^ 48 ∧ 2 ^ 48 < FX_MAX ∧ x >>> (32 - n) < 2 ^ 32 ∧ rotlN x n < 2 ^ 32 := by
  refine ⟨?_, by decide, ?_, ?_⟩
  · rw [Nat.shiftLeft_eq]
    calc x * 2 ^ n < 2 ^ 32 * 2 ^ n := Nat.mul_lt_mul_of_pos_right hx (Nat.two_pow_pos n)
      _ = 2 ^ (32 + n) := (Nat.pow_add 2 32 n).symm
      _ ≤ 2 ^ 48 := Nat.pow_le_pow_right (by decide) (by omega)
  · rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) hx
  · rw [rotlN, mask32]; exact Nat.mod_lt _ (by decide)

structure S16 (α : Type) where
  (x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 x10 x11 x12 x13 x14 x15 : α)
deriving DecidableEq, Repr

def S16.map {α β : Type} (f : α → β) (s : S16 α) : S16 β :=
  ⟨f s.x0, f s.x1, f s.x2, f s.x3, f s.x4, f s.x5, f s.x6, f s.x7,
   f s.x8, f s.x9, f s.x10, f s.x11, f s.x12, f s.x13, f s.x14, f s.x15⟩

/-- One ChaCha20 double round: the four column quarter-rounds then the four diagonal quarter-rounds,
  in the order emitted by the `chacha20-double-round` macro. -/
def dround {α : Type} (q : Q α → Q α) (s : S16 α) : S16 α :=
  let c0 := q (s.x0, s.x4, s.x8, s.x12)
  let c1 := q (s.x1, s.x5, s.x9, s.x13)
  let c2 := q (s.x2, s.x6, s.x10, s.x14)
  let c3 := q (s.x3, s.x7, s.x11, s.x15)
  let d0 := q (c0.1, c1.2.1, c2.2.2.1, c3.2.2.2)
  let d1 := q (c1.1, c2.2.1, c3.2.2.1, c0.2.2.2)
  let d2 := q (c2.1, c3.2.1, c0.2.2.1, c1.2.2.2)
  let d3 := q (c3.1, c0.2.1, c1.2.2.1, c2.2.2.2)
  ⟨d0.1, d1.1, d2.1, d3.1, d3.2.1, d0.2.1, d1.2.1, d2.2.1,
   d2.2.2.1, d3.2.2.1, d0.2.2.1, d1.2.2.1, d1.2.2.2, d2.2.2.2, d3.2.2.2, d0.2.2.2⟩

def rounds {α : Type} (q : Q α → Q α) : Nat → S16 α → S16 α
  | 0, s => s
  | n + 1, s => rounds q n (dround q s)

theorem dround_map {α β : Type} (f : α → β) (qa : Q α → Q α) (qb : Q β → Q β)
    (h : ∀ a b c d, qb (f a, f b, f c, f d) =
      let r := qa (a, b, c, d); (f r.1, f r.2.1, f r.2.2.1, f r.2.2.2)) (s : S16 α) :
    dround qb (s.map f) = (dround qa s).map f := by
  simp only [dround, S16.map, h]

theorem rounds_map {α β : Type} (f : α → β) (qa : Q α → Q α) (qb : Q β → Q β)
    (h : ∀ a b c d, qb (f a, f b, f c, f d) =
      let r := qa (a, b, c, d); (f r.1, f r.2.1, f r.2.2.1, f r.2.2.2)) :
    ∀ n (s : S16 α), rounds qb n (s.map f) = (rounds qa n s).map f
  | 0, _ => rfl
  | n + 1, s => by simp only [rounds, dround_map f qa qb h, rounds_map f qa qb h n]

/-- The Alien fixnum ChaCha20 core (20 rounds) equals the `UInt32` core word for word, so every word it
  produces is below 2^32. -/
theorem chacha_core_nat (s : S16 UInt32) :
    rounds qrN 10 (s.map UInt32.toNat) = (rounds qr 10 s).map UInt32.toNat :=
  rounds_map UInt32.toNat qr qrN qrN_toNat 10 s

def S16.All {α : Type} (p : α → Prop) (s : S16 α) : Prop :=
  p s.x0 ∧ p s.x1 ∧ p s.x2 ∧ p s.x3 ∧ p s.x4 ∧ p s.x5 ∧ p s.x6 ∧ p s.x7 ∧
  p s.x8 ∧ p s.x9 ∧ p s.x10 ∧ p s.x11 ∧ p s.x12 ∧ p s.x13 ∧ p s.x14 ∧ p s.x15

theorem map_toNat_bound (s : S16 UInt32) : (s.map UInt32.toNat).All (· < 2 ^ 32) := by
  simp only [S16.All, S16.map, UInt32.toNat_lt, and_self]

theorem chacha_core_bounds (s : S16 UInt32) (n : Nat) :
    (rounds qrN n (s.map UInt32.toNat)).All (· < 2 ^ 32) := by
  rw [rounds_map UInt32.toNat qr qrN qrN_toNat]; exact map_toNat_bound _

theorem toNat_ofNat_of_lt (x : Nat) (h : x < 2 ^ 32) : (UInt32.ofNat x).toNat = x := by
  rw [UInt32.toNat_ofNat']; exact Nat.mod_eq_of_lt h

/-- On Alien `i64` words already below 2^32, the 20-round fixnum core never leaves `[0, 2^32)`. -/
theorem chacha_core_bounds_nat (s : S16 Nat) (hs : s.All (· < 2 ^ 32)) (n : Nat) :
    (rounds qrN n s).All (· < 2 ^ 32) := by
  have e : (s.map UInt32.ofNat).map UInt32.toNat = s := by
    obtain ⟨h0, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, h13, h14, h15⟩ := hs
    simp only [S16.map, toNat_ofNat_of_lt _ h0, toNat_ofNat_of_lt _ h1, toNat_ofNat_of_lt _ h2,
      toNat_ofNat_of_lt _ h3, toNat_ofNat_of_lt _ h4, toNat_ofNat_of_lt _ h5, toNat_ofNat_of_lt _ h6,
      toNat_ofNat_of_lt _ h7, toNat_ofNat_of_lt _ h8, toNat_ofNat_of_lt _ h9, toNat_ofNat_of_lt _ h10,
      toNat_ofNat_of_lt _ h11, toNat_ofNat_of_lt _ h12, toNat_ofNat_of_lt _ h13, toNat_ofNat_of_lt _ h14,
      toNat_ofNat_of_lt _ h15]
  rw [← e]; exact chacha_core_bounds _ n

/-- `chacha20-xor-out` adds the input word without masking (sum below 2^33, no fixnum wrap) and XORs the
  data word; `strbuf-push-u32!` keeps the low 32 bits, which are the RFC 8439 keystream word XOR data. -/
theorem chacha_out_word (x i d : UInt32) :
    x.toNat + i.toNat < 2 ^ 33 ∧ ((x.toNat + i.toNat) ^^^ d.toNat) % 2 ^ 32 = ((x + i) ^^^ d).toNat := by
  refine ⟨by have := x.toNat_lt; have := i.toNat_lt; omega, ?_⟩
  rw [UInt32.toNat_xor, UInt32.toNat_add]
  apply Nat.eq_of_testBit_eq; intro j
  simp only [Nat.testBit_mod_two_pow, Nat.testBit_xor]
  by_cases h : j < 32
  · simp [h]
  · have : d.toNat.testBit j = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le d.toNat_lt (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [h, this]

def S16.add (a b : S16 UInt32) : S16 UInt32 :=
  ⟨a.x0 + b.x0, a.x1 + b.x1, a.x2 + b.x2, a.x3 + b.x3, a.x4 + b.x4, a.x5 + b.x5, a.x6 + b.x6, a.x7 + b.x7,
   a.x8 + b.x8, a.x9 + b.x9, a.x10 + b.x10, a.x11 + b.x11, a.x12 + b.x12, a.x13 + b.x13, a.x14 + b.x14,
   a.x15 + b.x15⟩

def chachaInit (k : List UInt32) (ctr : UInt32) (n : List UInt32) : S16 UInt32 :=
  ⟨1634760805, 857760878, 2036477234, 1797285236, k.getD 0 0, k.getD 1 0, k.getD 2 0, k.getD 3 0,
   k.getD 4 0, k.getD 5 0, k.getD 6 0, k.getD 7 0, ctr, n.getD 0 0, n.getD 1 0, n.getD 2 0⟩

def chachaBlock (k : List UInt32) (ctr : UInt32) (n : List UInt32) : S16 UInt32 :=
  (rounds qr 10 (chachaInit k ctr n)).add (chachaInit k ctr n)

def rfcKey : List UInt32 :=
  [0x03020100, 0x07060504, 0x0b0a0908, 0x0f0e0d0c, 0x13121110, 0x17161514, 0x1b1a1918, 0x1f1e1d1c]
def rfcNonce : List UInt32 := [0x09000000, 0x4a000000, 0x00000000]

theorem chacha_rfc8439_2_3_2_rounds : rounds qr 10 (chachaInit rfcKey 1 rfcNonce) =
    ⟨0x837778ab, 0xe238d763, 0xa67ae21e, 0x5950bb2f, 0xc4f2d0c7, 0xfc62bb2f, 0x8fa018fc, 0x3f5ec7b7,
     0x335271c2, 0xf29489f3, 0xeabda8fc, 0x82e46ebd, 0xd19c12b4, 0xb04e16de, 0x9e83d0cb, 0x4e3c50a2⟩ := by
  decide

theorem chacha_rfc8439_2_3_2 : chachaBlock rfcKey 1 rfcNonce =
    ⟨0xe4e7f110, 0x15593bd1, 0x1fdd0f50, 0xc47120a3, 0xc7f4d1c7, 0x0368c033, 0x9aaa2204, 0x4e6cd4c3,
     0x466482d2, 0x09aa9f07, 0x05d7c214, 0xa2028bd9, 0xd19c12b5, 0xb94e16de, 0xe883d0cb, 0x4e3c50a2⟩ := by
  decide

/-! Counter domains. -/

def nBlocks64 (n : Nat) : Nat := (n + 63) / 64

/-- `chacha20-check-inputs` (lib/crypto.aln): key/nonce sizes, u32 counter range, no 32-bit wrap. -/
def chachaCheck (keyLen nonceLen : Nat) (ctr : Int) (dataLen : Nat) : Bool :=
  if keyLen ≠ 32 then false
  else if nonceLen ≠ 12 then false
  else if ctr < 0 ∨ ctr > 4294967295 then false
  else if dataLen > 0 ∧ ctr + (nBlocks64 dataLen : Int) > 4294967296 then false
  else true

theorem chachaCheck_sound (k nl : Nat) (ctr : Int) (n : Nat) (h : chachaCheck k nl ctr n = true) :
    k = 32 ∧ nl = 12 ∧ 0 ≤ ctr ∧ ctr ≤ 2 ^ 32 - 1 ∧
      ∀ i : Nat, i < nBlocks64 n → 0 ≤ ctr + i ∧ ctr + i ≤ 2 ^ 32 - 1 := by
  unfold chachaCheck at h
  split at h; · exact absurd h (by decide)
  split at h; · exact absurd h (by decide)
  split at h; · exact absurd h (by decide)
  split at h; · exact absurd h (by decide)
  rename_i h1 h2 h3 h4
  refine ⟨by omega, by omega, by omega, by omega, fun i hi => ?_⟩
  have : n > 0 := by unfold nBlocks64 at hi; omega
  omega

/-- Seal/open run the payload stream from counter 1 after `chachaCheck 32 12 1 n`: every payload block
  counter is in `[1, 2^32 - 1]`, so it never equals the Poly1305 one-time-key block 0 and never wraps. -/
theorem chacha_seal_counter_separation (n : Nat) (h : chachaCheck 32 12 1 n = true) :
    ∀ i : Nat, i < nBlocks64 n → (1 + i : Int) ≠ 0 ∧ 1 ≤ (1 + i : Int) ∧ (1 + i : Int) ≤ 2 ^ 32 - 1 := by
  intro i hi
  have := (chachaCheck_sound 32 12 1 n h).2.2.2.2 i hi
  omega

/-- Payload counters are pairwise distinct (no wrap), hence each keystream block is used once. -/
theorem chacha_seal_counters_distinct (n i j : Nat) (h : chachaCheck 32 12 1 n = true)
    (hi : i < nBlocks64 n) (hj : j < nBlocks64 n) (hij : (1 + i) % 2 ^ 32 = (1 + j) % 2 ^ 32) : i = j := by
  have a := (chachaCheck_sound 32 12 1 n h).2.2.2.2 i hi
  have b := (chachaCheck_sound 32 12 1 n h).2.2.2.2 j hj
  omega

/-- Exact accepted payload range for seal: at most `64 * (2^32 - 1)` bytes (fail-closed beyond it). -/
theorem chacha_seal_len_iff (n : Nat) : chachaCheck 32 12 1 n = true ↔ n ≤ 64 * (2 ^ 32 - 1) := by
  unfold chachaCheck nBlocks64
  constructor
  · intro h
    split at h; · exact absurd h (by decide)
    split at h; · exact absurd h (by decide)
    split at h; · exact absurd h (by decide)
    split at h; · exact absurd h (by decide)
    omega
  · intro h
    simp only [ne_eq, not_true_eq_false, ↓reduceIte, Int.reduceLT, Int.reduceGT, or_self]
    split
    · omega
    · rfl

theorem chacha_counter_wrap_witnesses :
    chachaCheck 32 12 4294967295 64 = true ∧ chachaCheck 32 12 4294967295 65 = false ∧
    chachaCheck 32 12 4294967296 0 = false ∧ chachaCheck 32 12 (-1) 0 = false ∧
    chachaCheck 32 12 1 (64 * (2 ^ 32 - 1)) = true ∧ chachaCheck 32 12 1 (64 * (2 ^ 32 - 1) + 1) = false := by
  decide

/-- `aes-gcm-inputs-ok` (lib/acr_tls.aln). -/
def gcmInputsOk (keyLen nonceLen : Nat) (n : Int) : Bool :=
  keyLen == 16 && nonceLen == 12 && decide (0 ≤ n) && decide (n ≤ 68719476704)

/-- `aes-gcm-ctr` counter sequence: starts at 2 (J0 + 1) and steps by `(ctr + 1) & 0xffffffff`. -/
def gcmCtr : Nat → Nat
  | 0 => 2
  | i + 1 => (gcmCtr i + 1) &&& 4294967295

theorem gcmCtr_eq (i : Nat) (h : i + 2 < 2 ^ 32) : gcmCtr i = i + 2 := by
  induction i with
  | zero => rfl
  | succ k ih => rw [gcmCtr, ih (by omega), mask32, Nat.mod_eq_of_lt (by omega)]

/-- Under `aes-gcm-inputs-ok`, every CTR block counter is `i + 2 < 2^32`: it never wraps and never
  equals the tag block counter `J0 = 1` (or 0). -/
theorem gcm_counter_separation (k nl : Nat) (n : Int) (h : gcmInputsOk k nl n = true) :
    ∀ i : Nat, (i : Int) < (n + 15) / 16 → gcmCtr i = i + 2 ∧ gcmCtr i ≠ 1 ∧ gcmCtr i ≠ 0 ∧ gcmCtr i < 2 ^ 32 := by
  intro i hi
  simp only [gcmInputsOk, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at h
  have hb : i + 2 < 2 ^ 32 := by omega
  rw [gcmCtr_eq i hb]
  omega

theorem gcm_len_fail_closed (n : Int) (h : 68719476704 < n) : gcmInputsOk 16 12 n = false := by
  simp only [gcmInputsOk]
  have : decide (n ≤ 68719476704) = false := decide_eq_false (by omega)
  rw [this]; simp

theorem xor_eq_zero_iff (x y : Nat) : x ^^^ y = 0 ↔ x = y := by
  constructor
  · intro h
    apply Nat.eq_of_testBit_eq; intro i
    have := congrArg (fun v => Nat.testBit v i) h
    simp only [Nat.testBit_xor, Nat.zero_testBit] at this
    revert this; cases x.testBit i <;> cases y.testBit i <;> decide
  · intro h; subst h; exact Nat.xor_self x

/-! Constant-time tag comparison (`bytes-ct-eq`): OR-accumulated XOR differences. -/

def ctDiff : List Nat → List Nat → Nat → Nat
  | x :: xs, y :: ys, acc => ctDiff xs ys (acc ||| (x ^^^ y))
  | _, _, acc => acc

def ctEq (a b : List Nat) : Bool := a.length == b.length && ctDiff a b 0 == 0

theorem ctDiff_zero (a b : List Nat) (acc : Nat) (hl : a.length = b.length) :
    ctDiff a b acc = 0 ↔ acc = 0 ∧ a = b := by
  induction a generalizing b acc with
  | nil => cases b with
    | nil => simp [ctDiff]
    | cons _ _ => simp at hl
  | cons x xs ih => cases b with
    | nil => simp at hl
    | cons y ys =>
      simp only [List.length_cons, Nat.add_right_cancel_iff] at hl
      rw [ctDiff, ih ys _ hl, Nat.or_eq_zero_iff, xor_eq_zero_iff, List.cons.injEq]
      constructor
      · intro ⟨⟨h1, h2⟩, h3⟩; exact ⟨h1, h2, h3⟩
      · intro ⟨h1, h2, h3⟩; exact ⟨⟨h1, h2⟩, h3⟩

/-- `ct-eq` soundness and completeness: accepts exactly equal tags. -/
theorem ctEq_iff (a b : List Nat) : ctEq a b = true ↔ a = b := by
  unfold ctEq
  constructor
  · intro h
    simp only [Bool.and_eq_true, beq_iff_eq] at h
    exact ((ctDiff_zero a b 0 h.1).1 h.2).2
  · intro h; subst h
    simp only [Bool.and_eq_true, beq_iff_eq, true_and]
    exact (ctDiff_zero a a 0 rfl).2 ⟨rfl, rfl⟩

/-- Verify-before-decrypt: `open` yields plaintext only when the recomputed tag equals the received one. -/
def aeadOpen {α : Type} (recv calcd : List Nat) (decrypt : Unit → α) : Option α :=
  if ctEq recv calcd then some (decrypt ()) else none

theorem aeadOpen_none_of_ne {α : Type} (recv calcd : List Nat) (decrypt : Unit → α) (h : recv ≠ calcd) :
    aeadOpen recv calcd decrypt = none := by
  unfold aeadOpen
  have : ctEq recv calcd = false := by
    cases e : ctEq recv calcd
    · rfl
    · exact absurd ((ctEq_iff _ _).1 e) h
  rw [this]; rfl

/-! ## Part 2: GHASH over GF(2^128) (NIST SP 800-38D) -/

theorem xor_cancel_mid (z t s u : Nat) : (z ^^^ t) ^^^ (s ^^^ (u ^^^ t)) = z ^^^ (s ^^^ u) := by
  apply Nat.eq_of_testBit_eq; intro i
  simp only [Nat.testBit_xor]
  cases z.testBit i <;> cases t.testBit i <;> cases s.testBit i <;> cases u.testBit i <;> rfl

theorem xor_xor_cancel (a b r : Nat) : (a ^^^ r) ^^^ (b ^^^ r) = a ^^^ b := by
  apply Nat.eq_of_testBit_eq; intro i
  simp only [Nat.testBit_xor]
  cases a.testBit i <;> cases b.testBit i <;> cases r.testBit i <;> rfl

theorem ite_xor (b : Bool) (v w : Nat) :
    (if b then v ^^^ w else 0) = (if b then v else 0) ^^^ (if b then w else 0) := by
  cases b <;> simp

def R128 : Nat := 0xE1 <<< 120
def ONE128 : Nat := 0x80 <<< 120

theorem ONE128_eq : ONE128 = 2 ^ 127 := by decide

/-- Multiplication by `x` in the reflected representation of NIST SP 800-38D. -/
def mulX (v : Nat) : Nat := if v.testBit 0 then (v >>> 1) ^^^ R128 else v >>> 1

def mulXn : Nat → Nat → Nat
  | 0, v => v
  | k + 1, v => mulX (mulXn k v)

def xsum (f : Nat → Nat) : Nat → Nat
  | 0 => 0
  | n + 1 => xsum f n ^^^ f n

def gfTerm (X Y i : Nat) : Nat := if X.testBit (127 - i) then mulXn i Y else 0

/-- Specification GF(2^128) product: `X * Y = sum_{i < 128, x_i = 1} Y * x^i` where `x_i` is bit `i`
  counted from the most significant end (NIST SP 800-38D, Algorithm 1). -/
def gfmul (X Y : Nat) : Nat := xsum (gfTerm X Y) 128

theorem mulX_eq (v : Nat) : mulX v = (v >>> 1) ^^^ (if v.testBit 0 then R128 else 0) := by
  unfold mulX; cases v.testBit 0 <;> simp

theorem mulX_xor (a b : Nat) : mulX (a ^^^ b) = mulX a ^^^ mulX b := by
  rw [mulX_eq, mulX_eq, mulX_eq, Nat.testBit_xor, Nat.shiftRight_xor_distrib]
  have : (if (a.testBit 0 ^^ b.testBit 0) then R128 else 0) =
      (if a.testBit 0 then R128 else 0) ^^^ (if b.testBit 0 then R128 else 0) := by
    cases a.testBit 0 <;> cases b.testBit 0 <;> simp
  rw [this]; ac_rfl

theorem mulX_zero : mulX 0 = 0 := by decide

theorem mulXn_xor (k a b : Nat) : mulXn k (a ^^^ b) = mulXn k a ^^^ mulXn k b := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [mulXn, ih, mulX_xor]

theorem mulXn_zero (k : Nat) : mulXn k 0 = 0 := by
  induction k with
  | zero => rfl
  | succ k ih => simp only [mulXn, ih, mulX_zero]

theorem mulXn_add (i j v : Nat) : mulXn (i + j) v = mulXn i (mulXn j v) := by
  induction i with
  | zero => simp [mulXn]
  | succ i ih => rw [show i + 1 + j = (i + j) + 1 by omega]; simp only [mulXn, ih]

theorem mulXn_mulX (k v : Nat) : mulXn k (mulX v) = mulX (mulXn k v) := by
  have h := mulXn_add k 1 v
  simp only [mulXn] at h
  exact h.symm

theorem mulX_lt (v : Nat) (h : v < 2 ^ 128) : mulX v < 2 ^ 128 := by
  have h1 : v >>> 1 < 2 ^ 128 := by
    rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) h
  unfold mulX
  split
  · exact Nat.xor_lt_two_pow h1 (by decide)
  · exact h1

theorem mulXn_lt (k v : Nat) (h : v < 2 ^ 128) : mulXn k v < 2 ^ 128 := by
  induction k with
  | zero => exact h
  | succ k ih => exact mulX_lt _ ih

theorem mulX_pow (m : Nat) (h : 1 ≤ m) : mulX (2 ^ m) = 2 ^ (m - 1) := by
  unfold mulX
  have : (2 ^ m).testBit 0 = false := by rw [Nat.testBit_two_pow]; simp; omega
  rw [this]
  simp only [Bool.false_eq_true, ↓reduceIte, Nat.shiftRight_eq_div_pow, Nat.pow_one]
  rw [Nat.pow_div h (by decide)]

theorem mulXn_pow127 (k : Nat) (h : k ≤ 127) : mulXn k (2 ^ 127) = 2 ^ (127 - k) := by
  induction k with
  | zero => rfl
  | succ k ih =>
    rw [mulXn, ih (by omega), mulX_pow _ (by omega)]
    congr 1

/-! Finite XOR sums. -/

theorem xsum_xor (f g : Nat → Nat) (n : Nat) :
    xsum (fun i => f i ^^^ g i) n = xsum f n ^^^ xsum g n := by
  induction n with
  | zero => simp [xsum]
  | succ n ih => simp only [xsum, ih]; ac_rfl

theorem xsum_congr (f g : Nat → Nat) (n : Nat) (h : ∀ i, i < n → f i = g i) : xsum f n = xsum g n := by
  induction n with
  | zero => rfl
  | succ n ih => rw [xsum, xsum, ih (fun i hi => h i (by omega)), h n (by omega)]

theorem xsum_lin (φ : Nat → Nat) (hl : ∀ a b, φ (a ^^^ b) = φ a ^^^ φ b) (h0 : φ 0 = 0)
    (f : Nat → Nat) (n : Nat) : φ (xsum f n) = xsum (fun i => φ (f i)) n := by
  induction n with
  | zero => exact h0
  | succ n ih => rw [xsum, hl, ih, xsum]

theorem xsum_lt (f : Nat → Nat) (n w : Nat) (h : ∀ i, i < n → f i < 2 ^ w) : xsum f n < 2 ^ w := by
  induction n with
  | zero => exact Nat.two_pow_pos w
  | succ n ih => exact Nat.xor_lt_two_pow (ih (fun i hi => h i (by omega))) (h n (by omega))

theorem xsum_single (f : Nat → Nat) (n j : Nat) (hj : j < n) (h : ∀ i, i < n → i ≠ j → f i = 0) :
    xsum f n = f j := by
  induction n with
  | zero => omega
  | succ n ih =>
    rw [xsum]
    by_cases e : j = n
    · subst e
      have : xsum f j = 0 := by
        have z : ∀ m, m ≤ j → xsum f m = 0 := by
          intro m hm
          induction m with
          | zero => rfl
          | succ m ihm => rw [xsum, ihm (by omega), h m (by omega) (by omega)]; rfl
        exact z j (Nat.le_refl _)
      rw [this, Nat.zero_xor]
    · rw [ih (by omega) (fun i hi hne => h i (by omega) hne), h n (by omega) (fun h' => e h'.symm), Nat.xor_zero]

theorem tb_ite_pow (b : Bool) (j k : Nat) : (if b then 2 ^ j else 0).testBit k = (b && decide (j = k)) := by
  cases b <;> simp [Nat.testBit_two_pow]

theorem testBit_xsum (f : Nat → Nat) (n k : Nat) :
    (xsum f n).testBit k = (xsum (fun i => if (f i).testBit k then 2 ^ k else 0) n).testBit k := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [xsum, Nat.testBit_xor, ih]
    congr 1
    rw [tb_ite_pow]; simp

/-- Every `X < 2^128` is the XOR of its set bits, indexed from the most significant end. -/
theorem recon (X : Nat) (hX : X < 2 ^ 128) :
    xsum (fun i => if X.testBit (127 - i) then 2 ^ (127 - i) else 0) 128 = X := by
  apply Nat.eq_of_testBit_eq
  intro k
  rw [testBit_xsum]
  simp only [tb_ite_pow]
  by_cases hk : k < 128
  · rw [xsum_single _ 128 (127 - k) (by omega)]
    · have e : 127 - (127 - k) = k := by omega
      rw [e]
      cases X.testBit k <;> simp
    · intro i _ hne
      have : 127 - i ≠ k := by omega
      simp [this]
  · rw [xsum_single _ 128 0 (by omega)]
    · have : 127 ≠ k := by omega
      have hx : X.testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hX (Nat.pow_le_pow_right (by decide) (by omega)))
      simp [this, hx]
    · intro i _ _
      have : 127 - i ≠ k := by omega
      simp [this]

/-! GF(2^128) field laws. -/

theorem gf_xor_right (X Y Z : Nat) : gfmul X (Y ^^^ Z) = gfmul X Y ^^^ gfmul X Z := by
  unfold gfmul
  rw [← xsum_xor]
  apply xsum_congr; intro i _
  simp only [gfTerm, mulXn_xor, ite_xor]

theorem gf_xor_left (X1 X2 Y : Nat) : gfmul (X1 ^^^ X2) Y = gfmul X1 Y ^^^ gfmul X2 Y := by
  unfold gfmul
  rw [← xsum_xor]
  apply xsum_congr; intro i _
  simp only [gfTerm, Nat.testBit_xor]
  cases X1.testBit (127 - i) <;> cases X2.testBit (127 - i) <;> simp

theorem gf_zero_left (Y : Nat) : gfmul 0 Y = 0 := by
  unfold gfmul
  have : ∀ n, xsum (gfTerm 0 Y) n = 0 := by
    intro n; induction n with
    | zero => rfl
    | succ n ih => simp [xsum, ih, gfTerm]
  exact this 128

theorem gf_zero_right (X : Nat) : gfmul X 0 = 0 := by
  unfold gfmul
  have : ∀ n, xsum (gfTerm X 0) n = 0 := by
    intro n; induction n with
    | zero => rfl
    | succ n ih => simp [xsum, ih, gfTerm, mulXn_zero]
  exact this 128

theorem gf_lt (X Y : Nat) (hY : Y < 2 ^ 128) : gfmul X Y < 2 ^ 128 := by
  apply xsum_lt; intro i _
  unfold gfTerm; split
  · exact mulXn_lt _ _ hY
  · exact Nat.two_pow_pos _

theorem gf_mulX_right (X Y : Nat) : gfmul X (mulX Y) = mulX (gfmul X Y) := by
  unfold gfmul
  rw [xsum_lin mulX mulX_xor mulX_zero]
  apply xsum_congr; intro i _
  simp only [gfTerm, mulXn_mulX]
  split <;> simp [mulX_zero]

theorem gf_mulXn_right (k X Y : Nat) : gfmul X (mulXn k Y) = mulXn k (gfmul X Y) := by
  induction k with
  | zero => rfl
  | succ k ih => rw [mulXn, gf_mulX_right, ih, mulXn]

/-- `0x80 << 120` is a left identity. -/
theorem gf_one_left (Y : Nat) : gfmul ONE128 Y = Y := by
  unfold gfmul
  rw [xsum_single _ 128 0 (by decide)]
  · rfl
  · intro i hi hne
    have : ONE128.testBit (127 - i) = false := by
      rw [ONE128_eq, Nat.testBit_two_pow]; simp; omega
    simp [gfTerm, this]

/-- `0x80 << 120` is a right identity on field elements. -/
theorem gf_one_right (X : Nat) (hX : X < 2 ^ 128) : gfmul X ONE128 = X := by
  conv => rhs; rw [← recon X hX]
  unfold gfmul
  apply xsum_congr; intro i hi
  simp only [gfTerm, ONE128_eq, mulXn_pow127 i (by omega)]

theorem gf_pow_right (X j : Nat) (hX : X < 2 ^ 128) (hj : j < 128) : gfmul X (2 ^ j) = mulXn (127 - j) X := by
  have e : 2 ^ j = mulXn (127 - j) ONE128 := by
    rw [ONE128_eq, mulXn_pow127 _ (by omega)]; congr 1; omega
  rw [e, gf_mulXn_right, gf_one_right X hX]

theorem gf_comm_aux (X : Nat) (hX : X < 2 ^ 128) (b : Bool) (j : Nat) (hj : j < 128) :
    gfmul X (if b then 2 ^ j else 0) = if b then mulXn (127 - j) X else 0 := by
  cases b
  · simp [gf_zero_right]
  · simp [gf_pow_right X j hX hj]

/-- Commutativity of the GF(2^128) product. -/
theorem gf_comm (X Y : Nat) (hX : X < 2 ^ 128) (hY : Y < 2 ^ 128) : gfmul X Y = gfmul Y X := by
  have e : gfmul X Y = gfmul X (xsum (fun i => if Y.testBit (127 - i) then 2 ^ (127 - i) else 0) 128) :=
    congrArg (gfmul X) (recon Y hY).symm
  rw [e, xsum_lin (gfmul X) (gf_xor_right X) (gf_zero_right X)]
  unfold gfmul
  apply xsum_congr; intro i hi
  rw [← gfmul, gf_comm_aux X hX _ _ (by omega)]
  simp only [gfTerm]
  congr 2; omega

theorem gf_ite_right (Z : Nat) (b : Bool) (v : Nat) :
    gfmul Z (if b then v else 0) = if b then gfmul Z v else 0 := by
  cases b <;> simp [gf_zero_right]

/-- Associativity of the GF(2^128) product. -/
theorem gf_assoc (X Y Z : Nat) (hY : Y < 2 ^ 128) (hZ : Z < 2 ^ 128) :
    gfmul (gfmul X Y) Z = gfmul X (gfmul Y Z) := by
  rw [gf_comm _ _ (gf_lt X Y hY) hZ]
  conv => lhs; rw [gfmul.eq_def X Y]
  rw [xsum_lin (gfmul Z) (gf_xor_right Z) (gf_zero_right Z)]
  show _ = xsum (gfTerm X (gfmul Y Z)) 128
  apply xsum_congr; intro i _
  simp only [gfTerm]
  rw [gf_ite_right, gf_mulXn_right, gf_comm Z Y hZ hY]

theorem gf_distrib (X Y Z : Nat) : gfmul X (Y ^^^ Z) = gfmul X Y ^^^ gfmul X Z := gf_xor_right X Y Z

/-! Bit-serial NIST SP 800-38D Algorithm 1 (`Z ^= V` on set bits, `V := V * x`). -/

def alg1 (X : Nat) : Nat → Nat → Nat → Nat → Nat
  | 0, _, z, _ => z
  | n + 1, i, z, v => alg1 X n (i + 1) (if X.testBit (127 - i) then z ^^^ v else z) (mulX v)

def gfmulBits (X Y : Nat) : Nat := alg1 X 128 0 0 Y

theorem alg1_inv (X Y : Nat) : ∀ n i z,
    alg1 X n i z (mulXn i Y) = z ^^^ (xsum (gfTerm X Y) (i + n) ^^^ xsum (gfTerm X Y) i)
  | 0, i, z => by simp [alg1]
  | n + 1, i, z => by
    have h1 : (if X.testBit (127 - i) then z ^^^ mulXn i Y else z) = z ^^^ gfTerm X Y i := by
      unfold gfTerm; split <;> simp
    rw [alg1, h1, show mulX (mulXn i Y) = mulXn (i + 1) Y from rfl, alg1_inv X Y n (i + 1),
      show i + 1 + n = i + (n + 1) by omega, xsum]
    exact xor_cancel_mid _ _ _ _

/-- The bit-by-bit GHASH multiplier equals the specification product for all inputs. -/
theorem gfmulBits_eq (X Y : Nat) : gfmulBits X Y = gfmul X Y := by
  have h := alg1_inv X Y 128 0 0
  simp only [mulXn, Nat.zero_add, Nat.zero_xor] at h
  rw [gfmulBits, h]
  simp [xsum, gfmul]

/-! Shoup 4-bit table method: a 16-entry multiple table of `H` and a 16-entry reduction table. -/

def r4tab : List Nat :=
  [0x0000 <<< 112, 0x1C20 <<< 112, 0x3840 <<< 112, 0x2460 <<< 112,
   0x7080 <<< 112, 0x6CA0 <<< 112, 0x48C0 <<< 112, 0x54E0 <<< 112,
   0xE100 <<< 112, 0xFD20 <<< 112, 0xD940 <<< 112, 0xC560 <<< 112,
   0x9180 <<< 112, 0x8DA0 <<< 112, 0xA9C0 <<< 112, 0xB5E0 <<< 112]

def mulX4 (v : Nat) : Nat := (v >>> 4) ^^^ r4tab.getD (v &&& 15) 0

theorem r4tab_spec : ∀ m, m < 16 → mulXn 4 m = r4tab.getD m 0 := by decide

theorem mulX_shl (w k : Nat) : mulX (w <<< (k + 1)) = w <<< k := by
  unfold mulX
  have : (w <<< (k + 1)).testBit 0 = false := by
    rw [Nat.testBit_shiftLeft]; simp
  rw [this]
  simp only [Bool.false_eq_true, ↓reduceIte, Nat.shiftLeft_eq, Nat.shiftRight_eq_div_pow,
    Nat.pow_succ, ← Nat.mul_assoc]
  exact Nat.mul_div_cancel _ (by decide)

theorem split_nibble (v : Nat) : v = ((v >>> 4) <<< 4) ^^^ (v &&& 15) := by
  apply Nat.eq_of_testBit_eq; intro i
  simp only [Nat.testBit_xor, Nat.testBit_shiftLeft, Nat.testBit_shiftRight, Nat.testBit_and]
  have h15 : ∀ j, (15 : Nat).testBit j = decide (j < 4) := by
    intro j
    have : (15 : Nat) = 2 ^ 4 - 1 := rfl
    rw [this, Nat.testBit_two_pow_sub_one]
  rw [h15]
  by_cases h : i < 4
  · have h4 : decide (4 ≤ i) = false := by simp; omega
    simp [h, h4]
  · have : 4 + (i - 4) = i := by omega
    simp [h, this]; omega

theorem mulX4_eq (v : Nat) : mulX4 v = mulXn 4 v := by
  conv => rhs; rw [split_nibble v]
  rw [mulXn_xor, r4tab_spec _ (Nat.lt_of_le_of_lt (Nat.and_le_right) (by decide)), mulX4]
  congr 1
  simp only [mulXn, show (4 : Nat) = 3 + 1 from rfl, mulX_shl]
  exact Nat.shiftLeft_zero

def nib (X q : Nat) : Nat := (X >>> (124 - 4 * q)) &&& 15

def shoupT (Y m : Nat) : Nat := xsum (fun r => if m.testBit (3 - r) then mulXn r Y else 0) 4

/-- The 16-entry table `M[m] = m * H` (m placed in the top nibble) precomputed once per key. -/
def shoupTable (Y : Nat) : List Nat := (List.range 16).map (shoupT Y)

def shoupGo (X : Nat) (tbl : List Nat) : Nat → Nat → Nat
  | 0, z => z
  | n + 1, z => shoupGo X tbl n (mulX4 z ^^^ tbl.getD (nib X n) 0)

/-- Shoup's 4-bit GHASH multiplier: nibbles of `X` from least to most significant (in NIST order), one
  table lookup and one 4-bit reduction-table shift per nibble. -/
def gfmulShoup (X Y : Nat) : Nat := shoupGo X (shoupTable Y) 32 0

theorem table_get (Y m : Nat) (hm : m < 16) : (shoupTable Y).getD m 0 = shoupT Y m := by
  simp [shoupTable, hm]

theorem nib_lt (X q : Nat) : nib X q < 16 := Nat.lt_of_le_of_lt Nat.and_le_right (by decide)

theorem shoupGo_eq (X Y : Nat) : ∀ n z, shoupGo X (shoupTable Y) n z =
    mulXn (4 * n) z ^^^ xsum (fun q => mulXn (4 * q) (shoupT Y (nib X q))) n
  | 0, z => by simp [shoupGo, mulXn, xsum]
  | n + 1, z => by
    rw [shoupGo, shoupGo_eq X Y n, mulX4_eq, table_get _ _ (nib_lt X n), mulXn_xor, ← mulXn_add, xsum,
      show 4 * n + 4 = 4 * (n + 1) by omega]
    ac_rfl

theorem xsum_block (F : Nat → Nat) : ∀ n,
    xsum F (4 * n) = xsum (fun q => xsum (fun r => F (4 * q + r)) 4) n
  | 0 => rfl
  | n + 1 => by
    rw [show 4 * (n + 1) = 4 * n + 3 + 1 by omega]
    have ih := xsum_block F n
    simp only [xsum, Nat.add_zero, Nat.zero_xor] at ih ⊢
    rw [ih]
    ac_rfl

theorem h15 (j : Nat) : (15 : Nat).testBit j = decide (j < 4) := by
  have : (15 : Nat) = 2 ^ 4 - 1 := rfl
  rw [this, Nat.testBit_two_pow_sub_one]

theorem shoup_term (X Y q : Nat) (hq : q < 32) :
    mulXn (4 * q) (shoupT Y (nib X q)) = xsum (fun r => gfTerm X Y (4 * q + r)) 4 := by
  unfold shoupT
  rw [xsum_lin (mulXn (4 * q)) (mulXn_xor _) (mulXn_zero _)]
  apply xsum_congr; intro r hr
  have e : (nib X q).testBit (3 - r) = X.testBit (127 - (4 * q + r)) := by
    simp only [nib, Nat.testBit_and, Nat.testBit_shiftRight, h15]
    rw [show 124 - 4 * q + (3 - r) = 127 - (4 * q + r) by omega]
    simp; omega
  simp only [gfTerm, e]
  split
  · rw [mulXn_add]
  · exact mulXn_zero _

/-- Shoup's 4-bit table GHASH multiplier equals the specification product for all inputs. -/
theorem gfmulShoup_eq (X Y : Nat) : gfmulShoup X Y = gfmul X Y := by
  rw [gfmulShoup, shoupGo_eq, mulXn_zero, Nat.zero_xor, gfmul, show 128 = 4 * 32 from rfl, xsum_block]
  apply xsum_congr; intro q hq
  exact shoup_term X Y q hq

/-! ## Part 3: AES-128 (FIPS 197) -/

def sboxTab : List Nat :=
  [0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7, 0xab, 0x76,
   0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf, 0x9c, 0xa4, 0x72, 0xc0,
   0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5, 0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15,
   0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a, 0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75,
   0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e, 0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84,
   0x53, 0xd1, 0x00, 0xed, 0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf,
   0xd0, 0xef, 0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
   0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff, 0xf3, 0xd2,
   0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d, 0x64, 0x5d, 0x19, 0x73,
   0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee, 0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb,
   0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c, 0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79,
   0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5, 0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08,
   0xba, 0x78, 0x25, 0x2e, 0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a,
   0x70, 0x3e, 0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
   0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55, 0x28, 0xdf,
   0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f, 0xb0, 0x54, 0xbb, 0x16]

def invSboxTab : List Nat :=
  [0x52, 0x09, 0x6a, 0xd5, 0x30, 0x36, 0xa5, 0x38, 0xbf, 0x40, 0xa3, 0x9e, 0x81, 0xf3, 0xd7, 0xfb,
   0x7c, 0xe3, 0x39, 0x82, 0x9b, 0x2f, 0xff, 0x87, 0x34, 0x8e, 0x43, 0x44, 0xc4, 0xde, 0xe9, 0xcb,
   0x54, 0x7b, 0x94, 0x32, 0xa6, 0xc2, 0x23, 0x3d, 0xee, 0x4c, 0x95, 0x0b, 0x42, 0xfa, 0xc3, 0x4e,
   0x08, 0x2e, 0xa1, 0x66, 0x28, 0xd9, 0x24, 0xb2, 0x76, 0x5b, 0xa2, 0x49, 0x6d, 0x8b, 0xd1, 0x25,
   0x72, 0xf8, 0xf6, 0x64, 0x86, 0x68, 0x98, 0x16, 0xd4, 0xa4, 0x5c, 0xcc, 0x5d, 0x65, 0xb6, 0x92,
   0x6c, 0x70, 0x48, 0x50, 0xfd, 0xed, 0xb9, 0xda, 0x5e, 0x15, 0x46, 0x57, 0xa7, 0x8d, 0x9d, 0x84,
   0x90, 0xd8, 0xab, 0x00, 0x8c, 0xbc, 0xd3, 0x0a, 0xf7, 0xe4, 0x58, 0x05, 0xb8, 0xb3, 0x45, 0x06,
   0xd0, 0x2c, 0x1e, 0x8f, 0xca, 0x3f, 0x0f, 0x02, 0xc1, 0xaf, 0xbd, 0x03, 0x01, 0x13, 0x8a, 0x6b,
   0x3a, 0x91, 0x11, 0x41, 0x4f, 0x67, 0xdc, 0xea, 0x97, 0xf2, 0xcf, 0xce, 0xf0, 0xb4, 0xe6, 0x73,
   0x96, 0xac, 0x74, 0x22, 0xe7, 0xad, 0x35, 0x85, 0xe2, 0xf9, 0x37, 0xe8, 0x1c, 0x75, 0xdf, 0x6e,
   0x47, 0xf1, 0x1a, 0x71, 0x1d, 0x29, 0xc5, 0x89, 0x6f, 0xb7, 0x62, 0x0e, 0xaa, 0x18, 0xbe, 0x1b,
   0xfc, 0x56, 0x3e, 0x4b, 0xc6, 0xd2, 0x79, 0x20, 0x9a, 0xdb, 0xc0, 0xfe, 0x78, 0xcd, 0x5a, 0xf4,
   0x1f, 0xdd, 0xa8, 0x33, 0x88, 0x07, 0xc7, 0x31, 0xb1, 0x12, 0x10, 0x59, 0x27, 0x80, 0xec, 0x5f,
   0x60, 0x51, 0x7f, 0xa9, 0x19, 0xb5, 0x4a, 0x0d, 0x2d, 0xe5, 0x7a, 0x9f, 0x93, 0xc9, 0x9c, 0xef,
   0xa0, 0xe0, 0x3b, 0x4d, 0xae, 0x2a, 0xf5, 0xb0, 0xc8, 0xeb, 0xbb, 0x3c, 0x83, 0x53, 0x99, 0x61,
   0x17, 0x2b, 0x04, 0x7e, 0xba, 0x77, 0xd6, 0x26, 0xe1, 0x69, 0x14, 0x63, 0x55, 0x21, 0x0c, 0x7d]

def sb (b : Nat) : Nat := sboxTab.getD b 0
def isb (b : Nat) : Nat := invSboxTab.getD b 0

theorem sbox_len : sboxTab.length = 256 ∧ invSboxTab.length = 256 := by decide +kernel

/-- `InvSBox[SBox[b]] = b` and `SBox[InvSBox[b]] = b` for all 256 bytes. -/
theorem sbox_inverse : ∀ b, b < 256 → isb (sb b) = b ∧ sb (isb b) = b := by decide +kernel

theorem sbox_lt : ∀ b, b < 256 → sb b < 256 ∧ isb b < 256 := by decide +kernel

/-! GF(2^8) = GF(2)[x] / (x^8 + x^4 + x^3 + x + 1). -/

def clmul8 (a b : Nat) : Nat := xsum (fun i => if b.testBit i then a <<< i else 0) 8

def pmodStep (x d : Nat) : Nat := if x.testBit d then x ^^^ (0x11B <<< (d - 8)) else x

/-- Reduce a polynomial of degree at most 15 modulo the AES polynomial `0x11B`. -/
def pmod8 (x : Nat) : Nat := [15, 14, 13, 12, 11, 10, 9, 8].foldl pmodStep x

def gf8mul (a b : Nat) : Nat := pmod8 (clmul8 a b)

/-- Alien fixnum semantics (61-bit two's complement), as in `Field25519Proofs`. -/
def fxWrap (x : Int) : Int := (x + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
def fxSub (a b : Int) : Int := fxWrap (a - b)
def fxShl (a : Int) (n : Nat) : Int := fxWrap (a * (2 ^ n : Int))
def fxShr (a : Int) (n : Nat) : Int := a / (2 ^ n : Int)
def toU (a : Int) : Nat := (a % 2 ^ 61).toNat
def fromU (u : Nat) : Int := fxWrap (u : Int)
def fxAnd (a b : Int) : Int := fromU (toU a &&& toU b)
def fxXor (a b : Int) : Int := fromU (toU a ^^^ toU b)

/-- `aes-xtime` of `lib/acr_tls.aln`, line for line in fixnum semantics. -/
def aesXtimeFx (a : Int) : Int := fxXor (fxAnd (fxShl a 1) 255) (fxAnd 27 (fxSub 0 (fxShr a 7)))

/-- The same branch-free formula on bytes. -/
def xtimeU8 (b : UInt8) : UInt8 := ((b <<< (1 : UInt8)) &&& (0xFF : UInt8)) ^^^ ((0x1B : UInt8) &&& ((0 : UInt8) - (b >>> (7 : UInt8))))

/-- Structural doubling used by the linear-algebra proofs. -/
def xt (b : Nat) : Nat := ((b <<< 1) &&& 255) ^^^ (if b.testBit 7 then 27 else 0)

/-- The branch-free `xtime` is exactly multiplication by `x` in GF(2^8), for all 256 bytes. -/
theorem xtime_exact : ∀ b : Nat, b < 256 →
    aesXtimeFx (b : Int) = (gf8mul 2 b : Int) ∧ (xtimeU8 b.toUInt8).toNat = gf8mul 2 b ∧ xt b = gf8mul 2 b := by
  decide +kernel

theorem xt_xor (a b : Nat) : xt (a ^^^ b) = xt a ^^^ xt b := by
  unfold xt
  rw [Nat.shiftLeft_xor_distrib, Nat.and_xor_distrib_right, Nat.testBit_xor]
  have : (if (a.testBit 7 ^^ b.testBit 7) then 27 else 0) =
      (if a.testBit 7 then 27 else 0) ^^^ (if b.testBit 7 then (27 : Nat) else 0) := by
    cases a.testBit 7 <;> cases b.testBit 7 <;> decide
  rw [this]; ac_rfl

theorem xt_lt (a : Nat) : xt a < 256 :=
  Nat.xor_lt_two_pow (n := 8) (Nat.lt_of_le_of_lt Nat.and_le_right (by decide)) (by split <;> decide)

def m2 (a : Nat) : Nat := xt a
def m3 (a : Nat) : Nat := xt a ^^^ a
def m9 (a : Nat) : Nat := xt (xt (xt a)) ^^^ a
def m11 (a : Nat) : Nat := xt (xt (xt a)) ^^^ xt a ^^^ a
def m13 (a : Nat) : Nat := xt (xt (xt a)) ^^^ xt (xt a) ^^^ a
def m14 (a : Nat) : Nat := xt (xt (xt a)) ^^^ xt (xt a) ^^^ xt a

/-- The Horner forms are the GF(2^8) products by the MixColumns / InvMixColumns constants. -/
theorem mconst_spec : ∀ a, a < 256 → m2 a = gf8mul 2 a ∧ m3 a = gf8mul 3 a ∧ m9 a = gf8mul 9 a ∧
    m11 a = gf8mul 11 a ∧ m13 a = gf8mul 13 a ∧ m14 a = gf8mul 14 a := by decide +kernel

theorem m2_xor (a b : Nat) : m2 (a ^^^ b) = m2 a ^^^ m2 b := xt_xor a b
theorem m3_xor (a b : Nat) : m3 (a ^^^ b) = m3 a ^^^ m3 b := by simp only [m3, xt_xor]; ac_rfl
theorem m9_xor (a b : Nat) : m9 (a ^^^ b) = m9 a ^^^ m9 b := by simp only [m9, xt_xor]; ac_rfl
theorem m11_xor (a b : Nat) : m11 (a ^^^ b) = m11 a ^^^ m11 b := by simp only [m11, xt_xor]; ac_rfl
theorem m13_xor (a b : Nat) : m13 (a ^^^ b) = m13 a ^^^ m13 b := by simp only [m13, xt_xor]; ac_rfl
theorem m14_xor (a b : Nat) : m14 (a ^^^ b) = m14 a ^^^ m14 b := by simp only [m14, xt_xor]; ac_rfl

/-- `M^-1 * M = I` and `M * M^-1 = I` over GF(2^8) for the circulant matrices `circ(2,3,1,1)` and
  `circ(14,11,13,9)`, entry by entry (row 0; the other rows are rotations). -/
theorem mix_matrix_inverse :
    (gf8mul 14 2 ^^^ gf8mul 11 1 ^^^ gf8mul 13 1 ^^^ gf8mul 9 3 = 1 ∧
     gf8mul 14 3 ^^^ gf8mul 11 2 ^^^ gf8mul 13 1 ^^^ gf8mul 9 1 = 0 ∧
     gf8mul 14 1 ^^^ gf8mul 11 3 ^^^ gf8mul 13 2 ^^^ gf8mul 9 1 = 0 ∧
     gf8mul 14 1 ^^^ gf8mul 11 1 ^^^ gf8mul 13 3 ^^^ gf8mul 9 2 = 0) ∧
    (gf8mul 2 14 ^^^ gf8mul 3 9 ^^^ gf8mul 1 13 ^^^ gf8mul 1 11 = 1 ∧
     gf8mul 2 11 ^^^ gf8mul 3 14 ^^^ gf8mul 1 9 ^^^ gf8mul 1 13 = 0 ∧
     gf8mul 2 13 ^^^ gf8mul 3 11 ^^^ gf8mul 1 14 ^^^ gf8mul 1 9 = 0 ∧
     gf8mul 2 9 ^^^ gf8mul 3 13 ^^^ gf8mul 1 11 ^^^ gf8mul 1 14 = 0) := by decide +kernel

def mixCol : Q Nat → Q Nat
  | (a0, a1, a2, a3) =>
    (m2 a0 ^^^ m3 a1 ^^^ a2 ^^^ a3, a0 ^^^ m2 a1 ^^^ m3 a2 ^^^ a3,
     a0 ^^^ a1 ^^^ m2 a2 ^^^ m3 a3, m3 a0 ^^^ a1 ^^^ a2 ^^^ m2 a3)

def invMixCol : Q Nat → Q Nat
  | (b0, b1, b2, b3) =>
    (m14 b0 ^^^ m11 b1 ^^^ m13 b2 ^^^ m9 b3, m9 b0 ^^^ m14 b1 ^^^ m11 b2 ^^^ m13 b3,
     m13 b0 ^^^ m9 b1 ^^^ m14 b2 ^^^ m11 b3, m11 b0 ^^^ m13 b1 ^^^ m9 b2 ^^^ m14 b3)

/-- Column coefficients of `InvMix(Mix(a))`: entries of `M^-1 M` applied to one byte. -/
def c0 (a : Nat) : Nat := m14 (m2 a) ^^^ m11 a ^^^ m13 a ^^^ m9 (m3 a)
def c1 (a : Nat) : Nat := m14 (m3 a) ^^^ m11 (m2 a) ^^^ m13 a ^^^ m9 a
def c2 (a : Nat) : Nat := m14 a ^^^ m11 (m3 a) ^^^ m13 (m2 a) ^^^ m9 a
def c3 (a : Nat) : Nat := m14 a ^^^ m11 a ^^^ m13 (m3 a) ^^^ m9 (m2 a)
/-- Column coefficients of `Mix(InvMix(b))`: entries of `M M^-1` applied to one byte. -/
def d0 (a : Nat) : Nat := m2 (m14 a) ^^^ m3 (m9 a) ^^^ m13 a ^^^ m11 a
def d1 (a : Nat) : Nat := m2 (m11 a) ^^^ m3 (m14 a) ^^^ m9 a ^^^ m13 a
def d2 (a : Nat) : Nat := m2 (m13 a) ^^^ m3 (m11 a) ^^^ m14 a ^^^ m9 a
def d3 (a : Nat) : Nat := m2 (m9 a) ^^^ m3 (m13 a) ^^^ m11 a ^^^ m14 a

theorem coeff_values : ∀ a, a < 256 →
    c0 a = a ∧ c1 a = 0 ∧ c2 a = 0 ∧ c3 a = 0 ∧ d0 a = a ∧ d1 a = 0 ∧ d2 a = 0 ∧ d3 a = 0 := by
  decide +kernel

theorem invMix_mix (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    invMixCol (mixCol (a0, a1, a2, a3)) = (a0, a1, a2, a3) := by
  have e : invMixCol (mixCol (a0, a1, a2, a3)) =
      (c0 a0 ^^^ c1 a1 ^^^ c2 a2 ^^^ c3 a3, c3 a0 ^^^ c0 a1 ^^^ c1 a2 ^^^ c2 a3,
       c2 a0 ^^^ c3 a1 ^^^ c0 a2 ^^^ c1 a3, c1 a0 ^^^ c2 a1 ^^^ c3 a2 ^^^ c0 a3) := by
    simp only [invMixCol, mixCol, m9_xor, m11_xor, m13_xor, m14_xor, c0, c1, c2, c3]
    refine Prod.ext ?_ (Prod.ext ?_ (Prod.ext ?_ ?_)) <;> dsimp only <;> ac_rfl
  rw [e]
  have v0 := coeff_values a0 h0
  have v1 := coeff_values a1 h1
  have v2 := coeff_values a2 h2
  have v3 := coeff_values a3 h3
  simp only [v0.1, v0.2.1, v0.2.2.1, v0.2.2.2.1, v1.1, v1.2.1, v1.2.2.1, v1.2.2.2.1,
    v2.1, v2.2.1, v2.2.2.1, v2.2.2.2.1, v3.1, v3.2.1, v3.2.2.1, v3.2.2.2.1, Nat.xor_zero, Nat.zero_xor]

theorem mix_invMix (b0 b1 b2 b3 : Nat) (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    mixCol (invMixCol (b0, b1, b2, b3)) = (b0, b1, b2, b3) := by
  have e : mixCol (invMixCol (b0, b1, b2, b3)) =
      (d0 b0 ^^^ d1 b1 ^^^ d2 b2 ^^^ d3 b3, d3 b0 ^^^ d0 b1 ^^^ d1 b2 ^^^ d2 b3,
       d2 b0 ^^^ d3 b1 ^^^ d0 b2 ^^^ d1 b3, d1 b0 ^^^ d2 b1 ^^^ d3 b2 ^^^ d0 b3) := by
    simp only [invMixCol, mixCol, m2_xor, m3_xor, d0, d1, d2, d3]
    refine Prod.ext ?_ (Prod.ext ?_ (Prod.ext ?_ ?_)) <;> dsimp only <;> ac_rfl
  rw [e]
  have v0 := coeff_values b0 h0
  have v1 := coeff_values b1 h1
  have v2 := coeff_values b2 h2
  have v3 := coeff_values b3 h3
  simp only [v0.2.2.2.2.1, v0.2.2.2.2.2.1, v0.2.2.2.2.2.2.1, v0.2.2.2.2.2.2.2,
    v1.2.2.2.2.1, v1.2.2.2.2.2.1, v1.2.2.2.2.2.2.1, v1.2.2.2.2.2.2.2,
    v2.2.2.2.2.1, v2.2.2.2.2.2.1, v2.2.2.2.2.2.2.1, v2.2.2.2.2.2.2.2,
    v3.2.2.2.2.1, v3.2.2.2.2.2.1, v3.2.2.2.2.2.2.1, v3.2.2.2.2.2.2.2, Nat.xor_zero, Nat.zero_xor]

/-! AES-128 state (column-major, `x(r + 4c)` = row r of column c), round functions and cipher. -/

abbrev St := S16 Nat

def subBytes (s : St) : St := s.map sb
def invSubBytes (s : St) : St := s.map isb

def shiftRows (s : St) : St :=
  ⟨s.x0, s.x5, s.x10, s.x15, s.x4, s.x9, s.x14, s.x3, s.x8, s.x13, s.x2, s.x7, s.x12, s.x1, s.x6, s.x11⟩
def invShiftRows (s : St) : St :=
  ⟨s.x0, s.x13, s.x10, s.x7, s.x4, s.x1, s.x14, s.x11, s.x8, s.x5, s.x2, s.x15, s.x12, s.x9, s.x6, s.x3⟩

def onCols (f : Q Nat → Q Nat) (s : St) : St :=
  let a := f (s.x0, s.x1, s.x2, s.x3)
  let b := f (s.x4, s.x5, s.x6, s.x7)
  let c := f (s.x8, s.x9, s.x10, s.x11)
  let d := f (s.x12, s.x13, s.x14, s.x15)
  ⟨a.1, a.2.1, a.2.2.1, a.2.2.2, b.1, b.2.1, b.2.2.1, b.2.2.2,
   c.1, c.2.1, c.2.2.1, c.2.2.2, d.1, d.2.1, d.2.2.1, d.2.2.2⟩

def mixColumns (s : St) : St := onCols mixCol s
def invMixColumns (s : St) : St := onCols invMixCol s

def addRoundKey (s k : St) : St :=
  ⟨s.x0 ^^^ k.x0, s.x1 ^^^ k.x1, s.x2 ^^^ k.x2, s.x3 ^^^ k.x3, s.x4 ^^^ k.x4, s.x5 ^^^ k.x5,
   s.x6 ^^^ k.x6, s.x7 ^^^ k.x7, s.x8 ^^^ k.x8, s.x9 ^^^ k.x9, s.x10 ^^^ k.x10, s.x11 ^^^ k.x11,
   s.x12 ^^^ k.x12, s.x13 ^^^ k.x13, s.x14 ^^^ k.x14, s.x15 ^^^ k.x15⟩

def aesRound (k s : St) : St := addRoundKey (mixColumns (shiftRows (subBytes s))) k
def invAesRound (k t : St) : St := invSubBytes (invShiftRows (invMixColumns (addRoundKey t k)))
def finalRound (k s : St) : St := addRoundKey (shiftRows (subBytes s)) k
def invFinalRound (k t : St) : St := invSubBytes (invShiftRows (addRoundKey t k))

abbrev Bytes (s : St) : Prop := s.All (· < 256)

theorem addRoundKey_invol (s k : St) : addRoundKey (addRoundKey s k) k = s := by
  simp only [addRoundKey, Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]

theorem addRoundKey_bytes (s k : St) (hs : Bytes s) (hk : Bytes k) : Bytes (addRoundKey s k) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, b12, b13, b14, b15⟩ := hk
  exact ⟨Nat.xor_lt_two_pow (n := 8) a0 b0, Nat.xor_lt_two_pow (n := 8) a1 b1, Nat.xor_lt_two_pow (n := 8) a2 b2,
    Nat.xor_lt_two_pow (n := 8) a3 b3, Nat.xor_lt_two_pow (n := 8) a4 b4, Nat.xor_lt_two_pow (n := 8) a5 b5,
    Nat.xor_lt_two_pow (n := 8) a6 b6, Nat.xor_lt_two_pow (n := 8) a7 b7, Nat.xor_lt_two_pow (n := 8) a8 b8,
    Nat.xor_lt_two_pow (n := 8) a9 b9, Nat.xor_lt_two_pow (n := 8) a10 b10,
    Nat.xor_lt_two_pow (n := 8) a11 b11, Nat.xor_lt_two_pow (n := 8) a12 b12,
    Nat.xor_lt_two_pow (n := 8) a13 b13, Nat.xor_lt_two_pow (n := 8) a14 b14,
    Nat.xor_lt_two_pow (n := 8) a15 b15⟩

theorem subBytes_bytes (s : St) (hs : Bytes s) : Bytes (subBytes s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  exact ⟨(sbox_lt _ a0).1, (sbox_lt _ a1).1, (sbox_lt _ a2).1, (sbox_lt _ a3).1, (sbox_lt _ a4).1,
    (sbox_lt _ a5).1, (sbox_lt _ a6).1, (sbox_lt _ a7).1, (sbox_lt _ a8).1, (sbox_lt _ a9).1,
    (sbox_lt _ a10).1, (sbox_lt _ a11).1, (sbox_lt _ a12).1, (sbox_lt _ a13).1, (sbox_lt _ a14).1,
    (sbox_lt _ a15).1⟩

theorem invSubBytes_bytes (s : St) (hs : Bytes s) : Bytes (invSubBytes s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  exact ⟨(sbox_lt _ a0).2, (sbox_lt _ a1).2, (sbox_lt _ a2).2, (sbox_lt _ a3).2, (sbox_lt _ a4).2,
    (sbox_lt _ a5).2, (sbox_lt _ a6).2, (sbox_lt _ a7).2, (sbox_lt _ a8).2, (sbox_lt _ a9).2,
    (sbox_lt _ a10).2, (sbox_lt _ a11).2, (sbox_lt _ a12).2, (sbox_lt _ a13).2, (sbox_lt _ a14).2,
    (sbox_lt _ a15).2⟩

theorem shiftRows_bytes (s : St) (hs : Bytes s) : Bytes (shiftRows s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  exact ⟨a0, a5, a10, a15, a4, a9, a14, a3, a8, a13, a2, a7, a12, a1, a6, a11⟩

theorem invShiftRows_bytes (s : St) (hs : Bytes s) : Bytes (invShiftRows s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  exact ⟨a0, a13, a10, a7, a4, a1, a14, a11, a8, a5, a2, a15, a12, a9, a6, a3⟩

theorem subBytes_inv (s : St) (hs : Bytes s) : invSubBytes (subBytes s) = s := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  simp only [invSubBytes, subBytes, S16.map, (sbox_inverse _ a0).1, (sbox_inverse _ a1).1,
    (sbox_inverse _ a2).1, (sbox_inverse _ a3).1, (sbox_inverse _ a4).1, (sbox_inverse _ a5).1,
    (sbox_inverse _ a6).1, (sbox_inverse _ a7).1, (sbox_inverse _ a8).1, (sbox_inverse _ a9).1,
    (sbox_inverse _ a10).1, (sbox_inverse _ a11).1, (sbox_inverse _ a12).1, (sbox_inverse _ a13).1,
    (sbox_inverse _ a14).1, (sbox_inverse _ a15).1]

theorem invSubBytes_inv (s : St) (hs : Bytes s) : subBytes (invSubBytes s) = s := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  simp only [invSubBytes, subBytes, S16.map, (sbox_inverse _ a0).2, (sbox_inverse _ a1).2,
    (sbox_inverse _ a2).2, (sbox_inverse _ a3).2, (sbox_inverse _ a4).2, (sbox_inverse _ a5).2,
    (sbox_inverse _ a6).2, (sbox_inverse _ a7).2, (sbox_inverse _ a8).2, (sbox_inverse _ a9).2,
    (sbox_inverse _ a10).2, (sbox_inverse _ a11).2, (sbox_inverse _ a12).2, (sbox_inverse _ a13).2,
    (sbox_inverse _ a14).2, (sbox_inverse _ a15).2]

theorem shiftRows_inv (s : St) : invShiftRows (shiftRows s) = s ∧ shiftRows (invShiftRows s) = s :=
  ⟨rfl, rfl⟩

theorem mixColumns_inv (s : St) (hs : Bytes s) : invMixColumns (mixColumns s) = s := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  simp only [invMixColumns, mixColumns, onCols, invMix_mix _ _ _ _ a0 a1 a2 a3,
    invMix_mix _ _ _ _ a4 a5 a6 a7, invMix_mix _ _ _ _ a8 a9 a10 a11, invMix_mix _ _ _ _ a12 a13 a14 a15]

theorem invMixColumns_inv (s : St) (hs : Bytes s) : mixColumns (invMixColumns s) = s := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  simp only [invMixColumns, mixColumns, onCols, mix_invMix _ _ _ _ a0 a1 a2 a3,
    mix_invMix _ _ _ _ a4 a5 a6 a7, mix_invMix _ _ _ _ a8 a9 a10 a11, mix_invMix _ _ _ _ a12 a13 a14 a15]

theorem xor8 {a b : Nat} (ha : a < 256) (hb : b < 256) : a ^^^ b < 256 := Nat.xor_lt_two_pow (n := 8) ha hb

theorem mconst_lt (a : Nat) (h : a < 256) :
    m2 a < 256 ∧ m3 a < 256 ∧ m9 a < 256 ∧ m11 a < 256 ∧ m13 a < 256 ∧ m14 a < 256 := by
  have x1 := xt_lt a
  have x2 := xt_lt (xt a)
  have x3 := xt_lt (xt (xt a))
  exact ⟨x1, xor8 x1 h, xor8 x3 h, xor8 (xor8 x3 x1) h, xor8 (xor8 x3 x2) h, xor8 (xor8 x3 x2) x1⟩

theorem mixCol_bytes (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    let r := mixCol (a0, a1, a2, a3); r.1 < 256 ∧ r.2.1 < 256 ∧ r.2.2.1 < 256 ∧ r.2.2.2 < 256 := by
  have v0 := mconst_lt a0 h0
  have v1 := mconst_lt a1 h1
  have v2 := mconst_lt a2 h2
  have v3 := mconst_lt a3 h3
  exact ⟨xor8 (xor8 (xor8 v0.1 v1.2.1) h2) h3, xor8 (xor8 (xor8 h0 v1.1) v2.2.1) h3,
    xor8 (xor8 (xor8 h0 h1) v2.1) v3.2.1, xor8 (xor8 (xor8 v0.2.1 h1) h2) v3.1⟩

theorem invMixCol_bytes (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    let r := invMixCol (a0, a1, a2, a3); r.1 < 256 ∧ r.2.1 < 256 ∧ r.2.2.1 < 256 ∧ r.2.2.2 < 256 := by
  have v0 := mconst_lt a0 h0
  have v1 := mconst_lt a1 h1
  have v2 := mconst_lt a2 h2
  have v3 := mconst_lt a3 h3
  exact ⟨xor8 (xor8 (xor8 v0.2.2.2.2.2 v1.2.2.2.1) v2.2.2.2.2.1) v3.2.2.1,
    xor8 (xor8 (xor8 v0.2.2.1 v1.2.2.2.2.2) v2.2.2.2.1) v3.2.2.2.2.1,
    xor8 (xor8 (xor8 v0.2.2.2.2.1 v1.2.2.1) v2.2.2.2.2.2) v3.2.2.2.1,
    xor8 (xor8 (xor8 v0.2.2.2.1 v1.2.2.2.2.1) v2.2.2.1) v3.2.2.2.2.2⟩

theorem mixColumns_bytes (s : St) (hs : Bytes s) : Bytes (mixColumns s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  have c0 := mixCol_bytes _ _ _ _ a0 a1 a2 a3
  have c1 := mixCol_bytes _ _ _ _ a4 a5 a6 a7
  have c2 := mixCol_bytes _ _ _ _ a8 a9 a10 a11
  have c3 := mixCol_bytes _ _ _ _ a12 a13 a14 a15
  exact ⟨c0.1, c0.2.1, c0.2.2.1, c0.2.2.2, c1.1, c1.2.1, c1.2.2.1, c1.2.2.2,
    c2.1, c2.2.1, c2.2.2.1, c2.2.2.2, c3.1, c3.2.1, c3.2.2.1, c3.2.2.2⟩

theorem invMixColumns_bytes (s : St) (hs : Bytes s) : Bytes (invMixColumns s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  have c0 := invMixCol_bytes _ _ _ _ a0 a1 a2 a3
  have c1 := invMixCol_bytes _ _ _ _ a4 a5 a6 a7
  have c2 := invMixCol_bytes _ _ _ _ a8 a9 a10 a11
  have c3 := invMixCol_bytes _ _ _ _ a12 a13 a14 a15
  exact ⟨c0.1, c0.2.1, c0.2.2.1, c0.2.2.2, c1.1, c1.2.1, c1.2.2.1, c1.2.2.2,
    c2.1, c2.2.1, c2.2.2.1, c2.2.2.2, c3.1, c3.2.1, c3.2.2.1, c3.2.2.2⟩

theorem aesRound_bytes (k s : St) (hk : Bytes k) (hs : Bytes s) : Bytes (aesRound k s) :=
  addRoundKey_bytes _ _ (mixColumns_bytes _ (shiftRows_bytes _ (subBytes_bytes _ hs))) hk

/-- One full AES round is a bijection on byte states: explicit inverse in both directions. -/
theorem aesRound_bijective (k : St) (hk : Bytes k) :
    (∀ s, Bytes s → invAesRound k (aesRound k s) = s) ∧ (∀ t, Bytes t → aesRound k (invAesRound k t) = t) := by
  constructor
  · intro s hs
    simp only [invAesRound, aesRound, addRoundKey_invol]
    rw [mixColumns_inv _ (shiftRows_bytes _ (subBytes_bytes _ hs)), (shiftRows_inv _).1, subBytes_inv _ hs]
  · intro t ht
    have hw := addRoundKey_bytes t k ht hk
    simp only [invAesRound, aesRound]
    rw [invSubBytes_inv _ (invShiftRows_bytes _ (invMixColumns_bytes _ hw)), (shiftRows_inv _).2,
      invMixColumns_inv _ hw, addRoundKey_invol]

theorem finalRound_bijective (k : St) (hk : Bytes k) :
    (∀ s, Bytes s → invFinalRound k (finalRound k s) = s) ∧
    (∀ t, Bytes t → finalRound k (invFinalRound k t) = t) := by
  constructor
  · intro s hs
    simp only [invFinalRound, finalRound, addRoundKey_invol]
    rw [(shiftRows_inv _).1, subBytes_inv _ hs]
  · intro t ht
    have hw := addRoundKey_bytes t k ht hk
    simp only [invFinalRound, finalRound]
    rw [invSubBytes_inv _ (invShiftRows_bytes _ hw), (shiftRows_inv _).2, addRoundKey_invol]

def core : List St → St → St
  | [], s => s
  | k :: ks, s => core ks (aesRound k s)

def invCore : List St → St → St
  | [], t => t
  | k :: ks, t => invAesRound k (invCore ks t)

theorem core_bytes : ∀ (ks : List St) (s : St), (∀ k ∈ ks, Bytes k) → Bytes s → Bytes (core ks s)
  | [], _, _, hs => hs
  | k :: ks, s, hk, hs =>
    core_bytes ks _ (fun k' h => hk k' (List.mem_cons_of_mem _ h)) (aesRound_bytes k s (hk k (List.mem_cons_self ..)) hs)

theorem invCore_bytes : ∀ (ks : List St) (t : St), (∀ k ∈ ks, Bytes k) → Bytes t → Bytes (invCore ks t)
  | [], _, _, ht => ht
  | k :: ks, t, hk, ht => by
    have hk0 := hk k (List.mem_cons_self ..)
    have := invCore_bytes ks t (fun k' h => hk k' (List.mem_cons_of_mem _ h)) ht
    exact invSubBytes_bytes _ (invShiftRows_bytes _ (invMixColumns_bytes _ (addRoundKey_bytes _ _ this hk0)))

theorem core_inv : ∀ (ks : List St) (s : St), (∀ k ∈ ks, Bytes k) → Bytes s → invCore ks (core ks s) = s
  | [], _, _, _ => rfl
  | k :: ks, s, hk, hs => by
    have hk0 := hk k (List.mem_cons_self ..)
    have hks : ∀ k' ∈ ks, Bytes k' := fun k' h => hk k' (List.mem_cons_of_mem _ h)
    simp only [core, invCore]
    rw [core_inv ks _ hks (aesRound_bytes k s hk0 hs), (aesRound_bijective k hk0).1 s hs]

theorem invCore_inv : ∀ (ks : List St) (t : St), (∀ k ∈ ks, Bytes k) → Bytes t → core ks (invCore ks t) = t
  | [], _, _, _ => rfl
  | k :: ks, t, hk, ht => by
    have hk0 := hk k (List.mem_cons_self ..)
    have hks : ∀ k' ∈ ks, Bytes k' := fun k' h => hk k' (List.mem_cons_of_mem _ h)
    simp only [core, invCore]
    rw [(aesRound_bijective k hk0).2 _ (invCore_bytes ks t hks ht), invCore_inv ks t hks ht]

/-- AES encryption under explicit round keys `rk0`, `mid` (rounds 1..Nr-1) and `rkN`. -/
def cipherWith (rk0 : St) (mid : List St) (rkN : St) (pt : St) : St :=
  finalRound rkN (core mid (addRoundKey pt rk0))

def invCipherWith (rk0 : St) (mid : List St) (rkN : St) (ct : St) : St :=
  addRoundKey (invCore mid (invFinalRound rkN ct)) rk0

/-- The AES block cipher is a permutation of byte blocks for every byte-valued key schedule. -/
theorem cipher_bijective (rk0 : St) (mid : List St) (rkN : St) (h0 : Bytes rk0) (hm : ∀ k ∈ mid, Bytes k)
    (hN : Bytes rkN) :
    (∀ pt, Bytes pt → invCipherWith rk0 mid rkN (cipherWith rk0 mid rkN pt) = pt) ∧
    (∀ ct, Bytes ct → cipherWith rk0 mid rkN (invCipherWith rk0 mid rkN ct) = ct) := by
  constructor
  · intro pt hp
    have h1 := addRoundKey_bytes pt rk0 hp h0
    simp only [invCipherWith, cipherWith]
    rw [(finalRound_bijective rkN hN).1 _ (core_bytes mid _ hm h1), core_inv mid _ hm h1, addRoundKey_invol]
  · intro ct hc
    have h1 : Bytes (invFinalRound rkN ct) :=
      invSubBytes_bytes _ (invShiftRows_bytes _ (addRoundKey_bytes _ _ hc hN))
    simp only [invCipherWith, cipherWith, addRoundKey_invol]
    rw [invCore_inv mid _ hm h1, (finalRound_bijective rkN hN).2 ct hc]

/-! FIPS 197 5.2 AES-128 key expansion. -/

def subWord (w : Q Nat) : Q Nat := (sb w.1, sb w.2.1, sb w.2.2.1, sb w.2.2.2)
def rotWord (w : Q Nat) : Q Nat := (w.2.1, w.2.2.1, w.2.2.2, w.1)
def xorW (a b : Q Nat) : Q Nat := (a.1 ^^^ b.1, a.2.1 ^^^ b.2.1, a.2.2.1 ^^^ b.2.2.1, a.2.2.2 ^^^ b.2.2.2)

/-- Words `w[i]` for `i = 4 .. 43`, carrying `w[i-4] .. w[i-1]` and `Rcon[i/4]`. -/
def expandGo : Nat → Nat → Nat → Q Nat → Q Nat → Q Nat → Q Nat → List (Q Nat)
  | 0, _, _, _, _, _, _ => []
  | n + 1, i, rc, w0, w1, w2, w3 =>
    let w := if i % 4 = 0 then xorW w0 (xorW (subWord (rotWord w3)) (rc, 0, 0, 0)) else xorW w0 w3
    w :: expandGo n (i + 1) (if i % 4 = 0 then xt rc else rc) w1 w2 w3 w

def toRk : List (Q Nat) → List St
  | a :: b :: c :: d :: rest =>
    ⟨a.1, a.2.1, a.2.2.1, a.2.2.2, b.1, b.2.1, b.2.2.1, b.2.2.2,
     c.1, c.2.1, c.2.2.1, c.2.2.2, d.1, d.2.1, d.2.2.1, d.2.2.2⟩ :: toRk rest
  | _ => []

def keyWords (k : St) : List (Q Nat) :=
  let w0 := (k.x0, k.x1, k.x2, k.x3)
  let w1 := (k.x4, k.x5, k.x6, k.x7)
  let w2 := (k.x8, k.x9, k.x10, k.x11)
  let w3 := (k.x12, k.x13, k.x14, k.x15)
  w0 :: w1 :: w2 :: w3 :: expandGo 40 4 1 w0 w1 w2 w3

def roundKeys (k : St) : List St := toRk (keyWords k)

def rkS (k : St) (r : Nat) : St := (roundKeys k).getD r k

def aes128Encrypt (k pt : St) : St :=
  cipherWith (rkS k 0) ([1, 2, 3, 4, 5, 6, 7, 8, 9].map (rkS k)) (rkS k 10) pt

def ofList (l : List Nat) : St :=
  ⟨l.getD 0 0, l.getD 1 0, l.getD 2 0, l.getD 3 0, l.getD 4 0, l.getD 5 0, l.getD 6 0, l.getD 7 0,
   l.getD 8 0, l.getD 9 0, l.getD 10 0, l.getD 11 0, l.getD 12 0, l.getD 13 0, l.getD 14 0, l.getD 15 0⟩

/-- FIPS 197 Appendix C.1 (AES-128). -/
theorem fips197_c1 :
    aes128Encrypt (ofList [0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f])
      (ofList [0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88, 0x99, 0xaa, 0xbb, 0xcc, 0xdd, 0xee, 0xff]) =
    ofList [0x69, 0xc4, 0xe0, 0xd8, 0x6a, 0x7b, 0x04, 0x30, 0xd8, 0xcd, 0xb7, 0x80, 0x70, 0xb4, 0xc5, 0x5a] := by
  decide +kernel

/-- FIPS 197 Appendix B (AES-128). -/
theorem fips197_b :
    aes128Encrypt (ofList [0x2b, 0x7e, 0x15, 0x16, 0x28, 0xae, 0xd2, 0xa6, 0xab, 0xf7, 0x15, 0x88, 0x09, 0xcf, 0x4f, 0x3c])
      (ofList [0x32, 0x43, 0xf6, 0xa8, 0x88, 0x5a, 0x30, 0x8d, 0x31, 0x31, 0x98, 0xa2, 0xe0, 0x37, 0x07, 0x34]) =
    ofList [0x39, 0x25, 0x84, 0x1d, 0x02, 0xdc, 0x09, 0xfb, 0xdc, 0x11, 0x85, 0x97, 0x19, 0x6a, 0x0b, 0x32] := by
  decide +kernel

/-! Alien packed-word AES (`lib/acr_tls.aln`): little-endian 32-bit columns. -/

def M32 : Nat := 4294967295

/-- `aes-mix-column`: SWAR MixColumns of one packed column, then AddRoundKey. -/
def aesMixColumn (u rk : Nat) : Nat :=
  let r1 := ((u >>> 8) ||| (u <<< 24)) &&& M32
  let t0 := u ^^^ r1
  let x := ((t0 &&& 2139062143) <<< 1) ^^^ (((t0 >>> 7) &&& 16843009) * 27)
  let r2 := ((t0 >>> 16) ||| (t0 <<< 16)) &&& M32
  (x ^^^ r1) ^^^ (r2 ^^^ rk)

def pack (a : Q Nat) : Nat := a.1 ^^^ (a.2.1 <<< 8) ^^^ (a.2.2.1 <<< 16) ^^^ (a.2.2.2 <<< 24)
def byteAt (u k : Nat) : Nat := (u >>> (8 * k)) &&& 255
def unpack (u : Nat) : Q Nat := (byteAt u 0, byteAt u 1, byteAt u 2, byteAt u 3)

theorem reconN (X n : Nat) (hX : X < 2 ^ n) : xsum (fun j => if X.testBit j then 2 ^ j else 0) n = X := by
  apply Nat.eq_of_testBit_eq
  intro k
  have tb : ∀ (f : Nat → Nat) (m : Nat), (xsum f m).testBit k =
      (xsum (fun i => if (f i).testBit k then 2 ^ k else 0) m).testBit k := by
    intro f m
    induction m with
    | zero => rfl
    | succ m ih =>
      simp only [xsum, Nat.testBit_xor, ih]
      congr 1
      cases (f m).testBit k <;> simp [Nat.testBit_two_pow]
  rw [tb]
  have single : ∀ m, xsum (fun i => if (if X.testBit i then 2 ^ i else 0).testBit k then 2 ^ k else 0) m =
      if k < m ∧ X.testBit k then 2 ^ k else 0 := by
    intro m
    induction m with
    | zero => simp [xsum]
    | succ m ih =>
      rw [xsum, ih]
      by_cases hkm : k = m
      · subst hkm
        cases hb : X.testBit k <;> simp [hb, Nat.testBit_two_pow]
      · have : (if X.testBit m then 2 ^ m else 0).testBit k = false := by
          cases X.testBit m <;> simp [Nat.testBit_two_pow]; omega
        rw [this]
        have e : (k < m) ↔ (k < m + 1) := by omega
        simp only [Bool.false_eq_true, ↓reduceIte, Nat.xor_zero, e]
  rw [single]
  by_cases hk : k < n
  · cases hb : X.testBit k <;> simp [hb, hk, Nat.testBit_two_pow]
  · have : X.testBit k = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hX (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [this, hk]

/-- Two XOR-linear maps that agree on the basis `2^j` (`j < n`) agree on every `X < 2^n`. -/
theorem lin_ext (φ ψ : Nat → Nat) (hφ : ∀ a b, φ (a ^^^ b) = φ a ^^^ φ b) (hψ : ∀ a b, ψ (a ^^^ b) = ψ a ^^^ ψ b)
    (h0 : φ 0 = 0) (h0' : ψ 0 = 0) (n : Nat) (hb : ∀ j, j < n → φ (2 ^ j) = ψ (2 ^ j)) (X : Nat)
    (hX : X < 2 ^ n) : φ X = ψ X := by
  have hlin : ∀ (f : Nat → Nat) (hf : ∀ a b, f (a ^^^ b) = f a ^^^ f b) (hf0 : f 0 = 0) (m : Nat),
      f (xsum (fun j => if X.testBit j then 2 ^ j else 0) m) =
        xsum (fun j => if X.testBit j then f (2 ^ j) else 0) m := by
    intro f hf hf0 m
    induction m with
    | zero => exact hf0
    | succ m ih =>
      rw [xsum, hf, ih, xsum]
      cases X.testBit m <;> simp [hf0]
  rw [← reconN X n hX, hlin φ hφ h0, hlin ψ hψ h0']
  apply xsum_congr ; intro j hj
  rw [hb j hj]

theorem rot_or_xor (u n : Nat) (hu : u < 2 ^ 32) :
    ((u >>> n) ||| (u <<< (32 - n))) &&& M32 = ((u >>> n) ^^^ (u <<< (32 - n))) &&& M32 := by
  apply Nat.eq_of_testBit_eq; intro i
  simp only [Nat.testBit_and, Nat.testBit_or, Nat.testBit_xor, Nat.testBit_shiftRight]
  by_cases h : 32 ≤ i + n
  · have : u.testBit (n + i) = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hu (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [this]
  · have : (u <<< (32 - n)).testBit i = false := by
      rw [Nat.testBit_shiftLeft]; simp; omega
    simp [this]

theorem mask01_bits (i : Nat) : (16843009 : Nat).testBit i = (decide (i = 0) || decide (i = 8) || decide (i = 16) || decide (i = 24)) := by
  by_cases h : i < 32
  · have : ∀ j, j < 32 → (16843009 : Nat).testBit j =
        (decide (j = 0) || decide (j = 8) || decide (j = 16) || decide (j = 24)) := by decide +kernel
    exact this i h
  · have : (16843009 : Nat).testBit i = false := Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide)
      (Nat.pow_le_pow_right (by decide) (by omega : 32 ≤ i)))
    rw [this]
    have : i ≠ 0 ∧ i ≠ 8 ∧ i ≠ 16 ∧ i ≠ 24 := by omega
    simp [this]

theorem mask01_split (y : Nat) : y &&& 16843009 =
    (if y.testBit 0 then 2 ^ 0 else 0) ^^^ (if y.testBit 8 then 2 ^ 8 else 0) ^^^
    (if y.testBit 16 then 2 ^ 16 else 0) ^^^ (if y.testBit 24 then 2 ^ 24 else 0) := by
  apply Nat.eq_of_testBit_eq; intro i
  simp only [Nat.testBit_and, Nat.testBit_xor, tb_ite_pow, mask01_bits]
  by_cases h0 : i = 0
  · subst h0; simp
  by_cases h8 : i = 8
  · subst h8; simp
  by_cases h16 : i = 16
  · subst h16; simp
  by_cases h24 : i = 24
  · subst h24; simp
  have : (0 = i) = False := by simp; omega
  have : (8 = i) = False := by simp; omega
  have : (16 = i) = False := by simp; omega
  have : (24 = i) = False := by simp; omega
  simp [*]

/-- The SWAR multiply by 27 of the spread top bits is carry-free: it equals four XORed shifts. -/
theorem mul27_swar (y : Nat) : (y &&& 16843009) * 27 =
    (y &&& 16843009) ^^^ ((y &&& 16843009) <<< 1) ^^^ ((y &&& 16843009) <<< 3) ^^^ ((y &&& 16843009) <<< 4) := by
  rw [mask01_split]
  cases y.testBit 0 <;> cases y.testBit 8 <;> cases y.testBit 16 <;> cases y.testBit 24 <;> decide +kernel

def rotA (n u : Nat) : Nat := ((u >>> n) ^^^ (u <<< (32 - n))) &&& M32
def spread (v : Nat) : Nat := (v >>> 7) &&& 16843009
def xt4 (v : Nat) : Nat :=
  ((v &&& 2139062143) <<< 1) ^^^ (spread v ^^^ (spread v <<< 1) ^^^ (spread v <<< 3) ^^^ (spread v <<< 4))

/-- Carry-free XOR form of `aes-mix-column` (with a zero round key). -/
def mixLin (u : Nat) : Nat := (xt4 (u ^^^ rotA 8 u) ^^^ rotA 8 u) ^^^ rotA 16 (u ^^^ rotA 8 u)

theorem and_M32_lt (x : Nat) : x &&& M32 < 2 ^ 32 := Nat.lt_of_le_of_lt Nat.and_le_right (by decide)

theorem aesMixColumn_lin (u rk : Nat) (hu : u < 2 ^ 32) : aesMixColumn u rk = mixLin u ^^^ rk := by
  have h8 : ((u >>> 8) ||| (u <<< 24)) &&& M32 = rotA 8 u := rot_or_xor u 8 hu
  have ht : u ^^^ rotA 8 u < 2 ^ 32 := Nat.xor_lt_two_pow hu (and_M32_lt _)
  have h16 : (((u ^^^ rotA 8 u) >>> 16) ||| ((u ^^^ rotA 8 u) <<< 16)) &&& M32 = rotA 16 (u ^^^ rotA 8 u) :=
    rot_or_xor _ 16 ht
  have hm : ((u ^^^ rotA 8 u) >>> 7 &&& 16843009) * 27 = spread (u ^^^ rotA 8 u) ^^^
      (spread (u ^^^ rotA 8 u) <<< 1) ^^^ (spread (u ^^^ rotA 8 u) <<< 3) ^^^ (spread (u ^^^ rotA 8 u) <<< 4) :=
    mul27_swar _
  unfold aesMixColumn
  simp only []
  rw [h8, h16, hm, mixLin, xt4]
  ac_rfl

theorem shr_xor (a b n : Nat) : (a ^^^ b) >>> n = (a >>> n) ^^^ (b >>> n) := Nat.shiftRight_xor_distrib
theorem shl_xor (a b n : Nat) : (a ^^^ b) <<< n = (a <<< n) ^^^ (b <<< n) := Nat.shiftLeft_xor_distrib
theorem and_xor (a b c : Nat) : (a ^^^ b) &&& c = (a &&& c) ^^^ (b &&& c) := Nat.and_xor_distrib_right

theorem rotA_xor (n a b : Nat) : rotA n (a ^^^ b) = rotA n a ^^^ rotA n b := by
  simp only [rotA, shr_xor, shl_xor, and_xor]; ac_rfl
theorem spread_xor (a b : Nat) : spread (a ^^^ b) = spread a ^^^ spread b := by
  simp only [spread, shr_xor, and_xor]
theorem xt4_xor (a b : Nat) : xt4 (a ^^^ b) = xt4 a ^^^ xt4 b := by
  simp only [xt4, spread_xor, and_xor, shl_xor]; ac_rfl

theorem mixLin_xor (a b : Nat) : mixLin (a ^^^ b) = mixLin a ^^^ mixLin b := by
  have e : a ^^^ b ^^^ rotA 8 (a ^^^ b) = (a ^^^ rotA 8 a) ^^^ (b ^^^ rotA 8 b) := by
    rw [rotA_xor]; ac_rfl
  unfold mixLin
  rw [e, xt4_xor, rotA_xor, rotA_xor 16]
  ac_rfl

def mixSpecW (u : Nat) : Nat := pack (mixCol (unpack u))

theorem byteAt_xor (a b k : Nat) : byteAt (a ^^^ b) k = byteAt a k ^^^ byteAt b k := by
  simp only [byteAt, shr_xor, and_xor]

theorem pack_xor (a0 a1 a2 a3 b0 b1 b2 b3 : Nat) :
    pack (a0 ^^^ b0, a1 ^^^ b1, a2 ^^^ b2, a3 ^^^ b3) = pack (a0, a1, a2, a3) ^^^ pack (b0, b1, b2, b3) := by
  simp only [pack, shl_xor]
  generalize a0 = x0, b0 = y0, a1 <<< 8 = x1, b1 <<< 8 = y1, a2 <<< 16 = x2, b2 <<< 16 = y2,
    a3 <<< 24 = x3, b3 <<< 24 = y3
  ac_rfl

theorem mixCol_xor (a0 a1 a2 a3 b0 b1 b2 b3 : Nat) :
    mixCol (a0 ^^^ b0, a1 ^^^ b1, a2 ^^^ b2, a3 ^^^ b3) =
      let x := mixCol (a0, a1, a2, a3); let y := mixCol (b0, b1, b2, b3)
      (x.1 ^^^ y.1, x.2.1 ^^^ y.2.1, x.2.2.1 ^^^ y.2.2.1, x.2.2.2 ^^^ y.2.2.2) := by
  show (m2 (a0 ^^^ b0) ^^^ m3 (a1 ^^^ b1) ^^^ (a2 ^^^ b2) ^^^ (a3 ^^^ b3),
      (a0 ^^^ b0) ^^^ m2 (a1 ^^^ b1) ^^^ m3 (a2 ^^^ b2) ^^^ (a3 ^^^ b3),
      (a0 ^^^ b0) ^^^ (a1 ^^^ b1) ^^^ m2 (a2 ^^^ b2) ^^^ m3 (a3 ^^^ b3),
      m3 (a0 ^^^ b0) ^^^ (a1 ^^^ b1) ^^^ (a2 ^^^ b2) ^^^ m2 (a3 ^^^ b3)) =
    ((m2 a0 ^^^ m3 a1 ^^^ a2 ^^^ a3) ^^^ (m2 b0 ^^^ m3 b1 ^^^ b2 ^^^ b3),
     (a0 ^^^ m2 a1 ^^^ m3 a2 ^^^ a3) ^^^ (b0 ^^^ m2 b1 ^^^ m3 b2 ^^^ b3),
     (a0 ^^^ a1 ^^^ m2 a2 ^^^ m3 a3) ^^^ (b0 ^^^ b1 ^^^ m2 b2 ^^^ m3 b3),
     (m3 a0 ^^^ a1 ^^^ a2 ^^^ m2 a3) ^^^ (m3 b0 ^^^ b1 ^^^ b2 ^^^ m2 b3))
  rw [m2_xor, m2_xor, m2_xor, m2_xor, m3_xor, m3_xor, m3_xor, m3_xor]
  refine Prod.ext ?_ (Prod.ext ?_ (Prod.ext ?_ ?_)) <;> dsimp only <;> ac_rfl

theorem mixSpecW_xor (a b : Nat) : mixSpecW (a ^^^ b) = mixSpecW a ^^^ mixSpecW b := by
  unfold mixSpecW unpack
  rw [byteAt_xor, byteAt_xor, byteAt_xor, byteAt_xor, mixCol_xor]
  exact pack_xor _ _ _ _ _ _ _ _

theorem mix_basis : ∀ j, j < 32 → mixLin (2 ^ j) = mixSpecW (2 ^ j) := by decide +kernel

/-- `aes-mix-column` is exactly FIPS 197 MixColumns on the little-endian packed column, followed by
  AddRoundKey, for every 32-bit column. -/
theorem aes_mix_column_swar (u rk : Nat) (hu : u < 2 ^ 32) :
    aesMixColumn u rk = pack (mixCol (unpack u)) ^^^ rk := by
  rw [aesMixColumn_lin u rk hu]
  congr 1
  exact lin_ext mixLin mixSpecW mixLin_xor mixSpecW_xor (by decide) (by decide) 32 mix_basis u hu

/-! ## Part 4: AES-128-GCM (NIST SP 800-38D) and the Alien Karatsuba GHASH -/

def S16.toList {α : Type} (s : S16 α) : List α :=
  [s.x0, s.x1, s.x2, s.x3, s.x4, s.x5, s.x6, s.x7, s.x8, s.x9, s.x10, s.x11, s.x12, s.x13, s.x14, s.x15]

/-- Big-endian integer value of a byte string (the NIST block-to-field-element map). -/
def be (l : List Nat) : Nat := l.foldl (fun a b => a * 256 + b) 0

def toBytes16 (x : Nat) : List Nat := (List.range 16).map (fun i => (x >>> (8 * (15 - i))) &&& 255)

def be32 (c : Nat) : List Nat := [(c >>> 24) &&& 255, (c >>> 16) &&& 255, (c >>> 8) &&& 255, c &&& 255]

def aesBytes (k b : List Nat) : List Nat := (aes128Encrypt (ofList k) (ofList b)).toList

def zeros (n : Nat) : List Nat := List.replicate n 0

/-- Split into 16-byte blocks, zero-padding the last one, as big-endian field elements. -/
def blocksGo : Nat → List Nat → List Nat
  | 0, _ => []
  | n + 1, l => if l = [] then [] else be (l.take 16 ++ zeros (16 - (l.take 16).length)) :: blocksGo n (l.drop 16)

def blocks (l : List Nat) : List Nat := blocksGo l.length l

/-- GHASH_H over a list of field elements, with the specification product. -/
def ghashSpec (H : Nat) (bs : List Nat) : Nat := bs.foldl (fun y x => gfmul (y ^^^ x) H) 0

def xorBytes : List Nat → List Nat → List Nat
  | a :: as, b :: bs => (a ^^^ b) :: xorBytes as bs
  | _, _ => []

/-- CTR keystream from block counter `c` (inc32 on the low word), one block per 16 data bytes. -/
def gctrGo (k iv : List Nat) : Nat → Nat → List Nat → List Nat
  | 0, _, _ => []
  | n + 1, c, l => if l = [] then [] else
      xorBytes (l.take 16) (aesBytes k (iv ++ be32 c)) ++ gctrGo k iv n ((c + 1) % 2 ^ 32) (l.drop 16)

def lenBlock (a c : List Nat) : Nat := ((8 * a.length) <<< 64) ||| (8 * c.length)

/-- AES-128-GCM with a 96-bit IV: returns `(C, T)`. -/
def gcmEncrypt (k iv aad pt : List Nat) : List Nat × List Nat :=
  let H := be (aesBytes k (zeros 16))
  let c := gctrGo k iv pt.length 2 pt
  let S := ghashSpec H (blocks aad ++ blocks c ++ [lenBlock aad c])
  (c, toBytes16 (S ^^^ be (aesBytes k (iv ++ [0, 0, 0, 1]))))

def hexK3 : List Nat := [0xfe, 0xff, 0xe9, 0x92, 0x86, 0x65, 0x73, 0x1c, 0x6d, 0x6a, 0x8f, 0x94, 0x67, 0x30, 0x83, 0x08]
def hexIV3 : List Nat := [0xca, 0xfe, 0xba, 0xbe, 0xfa, 0xce, 0xdb, 0xad, 0xde, 0xca, 0xf8, 0x88]
def hexP3 : List Nat :=
  [0xd9, 0x31, 0x32, 0x25, 0xf8, 0x84, 0x06, 0xe5, 0xa5, 0x59, 0x09, 0xc5, 0xaf, 0xf5, 0x26, 0x9a,
   0x86, 0xa7, 0xa9, 0x53, 0x15, 0x34, 0xf7, 0xda, 0x2e, 0x4c, 0x30, 0x3d, 0x8a, 0x31, 0x8a, 0x72,
   0x1c, 0x3c, 0x0c, 0x95, 0x95, 0x68, 0x09, 0x53, 0x2f, 0xcf, 0x0e, 0x24, 0x49, 0xa6, 0xb5, 0x25,
   0xb1, 0x6a, 0xed, 0xf5, 0xaa, 0x0d, 0xe6, 0x57, 0xba, 0x63, 0x7b, 0x39, 0x1a, 0xaf, 0xd2, 0x55]
def hexC3 : List Nat :=
  [0x42, 0x83, 0x1e, 0xc2, 0x21, 0x77, 0x74, 0x24, 0x4b, 0x72, 0x21, 0xb7, 0x84, 0xd0, 0xd4, 0x9c,
   0xe3, 0xaa, 0x21, 0x2f, 0x2c, 0x02, 0xa4, 0xe0, 0x35, 0xc1, 0x7e, 0x23, 0x29, 0xac, 0xa1, 0x2e,
   0x21, 0xd5, 0x14, 0xb2, 0x54, 0x66, 0x93, 0x1c, 0x7d, 0x8f, 0x6a, 0x5a, 0xac, 0x84, 0xaa, 0x05,
   0x1b, 0xa3, 0x0b, 0x39, 0x6a, 0x0a, 0xac, 0x97, 0x3d, 0x58, 0xe0, 0x91, 0x47, 0x3f, 0x59, 0x85]

/-- Hash subkeys `H = E_K(0^128)` of GCM Test Cases 1-3. -/
theorem gcm_hash_subkeys :
    be (aesBytes (zeros 16) (zeros 16)) = 0x66e94bd4ef8a2c3b884cfa59ca342b2e ∧
    be (aesBytes hexK3 (zeros 16)) = 0xb83b533708bf535d0aa6e52980d53b78 := by decide +kernel

/-- GCM Test Case 1: empty plaintext under the zero key. -/
theorem gcm_test_case_1 : gcmEncrypt (zeros 16) (zeros 12) [] [] =
    ([], toBytes16 0x58e2fccefa7e3061367f1d57a4e7455a) := by decide +kernel

/-- GCM Test Case 2: one zero block under the zero key. -/
theorem gcm_test_case_2 : gcmEncrypt (zeros 16) (zeros 12) [] (zeros 16) =
    (toBytes16 0x0388dace60b6a392f328c2b971b2fe78, toBytes16 0xab6e47d42cec13bdf53a67b21257bddf) := by
  decide +kernel

/-- GCM Test Case 3: four blocks, no AAD. -/
theorem gcm_test_case_3 : gcmEncrypt hexK3 hexIV3 [] hexP3 =
    (hexC3, toBytes16 0x4d5c2af327cd64a62cf35abd2ba6fab4) := by
  decide +kernel

/-- GHASH values of Test Cases 2 and 3. -/
theorem ghash_test_cases_2_3 :
    ghashSpec 0x66e94bd4ef8a2c3b884cfa59ca342b2e
      (blocks [] ++ blocks (toBytes16 0x0388dace60b6a392f328c2b971b2fe78) ++ [lenBlock [] (zeros 16)]) =
      0xf38cbb1ad69223dcc3457ae5b6b0f885 ∧
    ghashSpec 0xb83b533708bf535d0aa6e52980d53b78 (blocks [] ++ blocks hexC3 ++ [lenBlock [] hexC3]) =
      0x7f1b32b81b820d02614f8895ac1d4eac := by
  decide +kernel

/-! The Alien branch-free Karatsuba GHASH step (`clmul-32x16`, `ghash-karatsuba-step` in
  `lib/acr_tls.aln`), modelled line for line in 61-bit fixnum semantics. -/

def fxOr (a b : Int) : Int := fromU (toU a ||| toU b)
def fxMul (a b : Int) : Int := fxWrap (a * b)
def fxM32 : Int := 4294967295

def clmul3216 (xa xb xc y : Int) : Int :=
  let ya := fxAnd y 37449
  let yb := fxAnd y 9362
  let yc := fxAnd y 18724
  fxOr (fxOr (fxAnd (fxXor (fxXor (fxMul xa ya) (fxMul xb yc)) (fxMul xc yb)) 40210710958665)
             (fxAnd (fxXor (fxXor (fxMul xa yb) (fxMul xb ya)) (fxMul xc yc)) 80421421917330))
       (fxAnd (fxXor (fxXor (fxMul xa yc) (fxMul xb yb)) (fxMul xc ya)) 160842843834660)

/-- 32x32 carry-less product as (low word, high word). -/
def clmul32 (x y : Int) : Int × Int :=
  let xa := fxAnd x 1227133513
  let xb := fxAnd x 2454267026
  let xc := fxAnd x 613566756
  let rl := clmul3216 xa xb xc (fxAnd y 65535)
  let rh := clmul3216 xa xb xc (fxShr y 16)
  (fxAnd (fxXor rl (fxShl rh 16)) fxM32, fxXor (fxShr rh 16) (fxShr rl 32))

/-- 64x64 Karatsuba product of `u1:u0` and `v1:v0` as four words, least significant first. -/
def clmul64 (u1 u0 v1 v0 : Int) : Q Int :=
  let l := clmul32 u0 v0
  let h := clmul32 u1 v1
  let m := clmul32 (fxXor u0 u1) (fxXor v0 v1)
  (l.1, fxXor l.2 (fxXor m.1 (fxXor l.1 h.1)), fxXor h.1 (fxXor m.2 (fxXor l.2 h.2)), h.2)

def shr128w (hi lo : Int) (s : Nat) : Int := fxAnd (fxOr (fxShr lo s) (fxShl hi (32 - s))) fxM32

def shrMix (hi lo : Int) : Int := fxXor (fxXor lo (shr128w hi lo 1)) (fxXor (shr128w hi lo 2) (shr128w hi lo 7))

/-- One `ghash-karatsuba-step`: `(y xor block) * h` on big-endian 32-bit lanes (lane 0 most significant). -/
def ghashStepFx (y blk h : Q Int) : Q Int :=
  let a0 := fxXor y.1 blk.1
  let a1 := fxXor y.2.1 blk.2.1
  let a2 := fxXor y.2.2.1 blk.2.2.1
  let a3 := fxXor y.2.2.2 blk.2.2.2
  let pl := clmul64 a2 a3 h.2.2.1 h.2.2.2
  let ph := clmul64 a0 a1 h.1 h.2.1
  let pm := clmul64 (fxXor a0 a2) (fxXor a1 a3) (fxXor h.1 h.2.2.1) (fxXor h.2.1 h.2.2.2)
  let p2 := fxXor pl.2.2.1 (fxXor pm.1 (fxXor pl.1 ph.1))
  let p3 := fxXor pl.2.2.2 (fxXor pm.2.1 (fxXor pl.2.1 ph.2.1))
  let p4 := fxXor ph.1 (fxXor pm.2.2.1 (fxXor pl.2.2.1 ph.2.2.1))
  let p5 := fxXor ph.2.1 (fxXor pm.2.2.2 (fxXor pl.2.2.2 ph.2.2.2))
  let d0 := fxAnd (fxShl pl.1 1) fxM32
  let d1 := fxAnd (fxOr (fxShl pl.2.1 1) (fxShr pl.1 31)) fxM32
  let d2 := fxAnd (fxOr (fxShl p2 1) (fxShr pl.2.1 31)) fxM32
  let d3 := fxAnd (fxOr (fxShl p3 1) (fxShr p2 31)) fxM32
  let e3 := fxAnd (fxXor (fxXor (fxShl d0 31) (fxShl d0 30)) (fxShl d0 25)) fxM32
  let f0 := fxXor (fxXor e3 (fxShr e3 1)) (fxXor (fxShr e3 2) (fxShr e3 7))
  let z0 := fxXor (fxXor (fxAnd (fxOr (fxShl ph.2.2.2 1) (fxShr ph.2.2.1 31)) fxM32) f0)
                  (fxXor (fxXor d3 (fxShr d3 1)) (fxXor (fxShr d3 2) (fxShr d3 7)))
  let z1 := fxXor (fxAnd (fxOr (fxShl ph.2.2.1 1) (fxShr p5 31)) fxM32) (shrMix d3 d2)
  let z2 := fxXor (fxAnd (fxOr (fxShl p5 1) (fxShr p4 31)) fxM32) (shrMix d2 d1)
  let z3 := fxXor (fxAnd (fxOr (fxShl p4 1) (fxShr p3 31)) fxM32) (shrMix d1 d0)
  (z0, z1, z2, z3)

def lanes (x : Nat) : Q Int :=
  (((x >>> 96) &&& 4294967295 : Nat), ((x >>> 64) &&& 4294967295 : Nat), ((x >>> 32) &&& 4294967295 : Nat),
   (x &&& 4294967295 : Nat))

def unlanes (q : Q Int) : Nat :=
  (q.1.toNat <<< 96) ||| (q.2.1.toNat <<< 64) ||| (q.2.2.1.toNat <<< 32) ||| q.2.2.2.toNat

/-- The Alien GHASH loop over field elements: one Karatsuba step per block. -/
def ghashAlien (H : Nat) (bs : List Nat) : Nat :=
  unlanes (bs.foldl (fun y x => ghashStepFx y (lanes x) (lanes H)) (0, 0, 0, 0))

def mulAlien (X Y : Nat) : Nat := unlanes (ghashStepFx (lanes X) (0, 0, 0, 0) (lanes Y))

/-- The Karatsuba step agrees with the specification product on the GCM Test Case 2/3/4 data, on the
  identity and on all-ones / single-bit corner operands. -/
theorem karatsuba_step_vectors :
    mulAlien 0x0388dace60b6a392f328c2b971b2fe78 0x66e94bd4ef8a2c3b884cfa59ca342b2e =
      gfmul 0x0388dace60b6a392f328c2b971b2fe78 0x66e94bd4ef8a2c3b884cfa59ca342b2e ∧
    mulAlien 0x42831ec2217774244b7221b784d0d49c 0xb83b533708bf535d0aa6e52980d53b78 =
      gfmul 0x42831ec2217774244b7221b784d0d49c 0xb83b533708bf535d0aa6e52980d53b78 ∧
    mulAlien ONE128 0xb83b533708bf535d0aa6e52980d53b78 = 0xb83b533708bf535d0aa6e52980d53b78 ∧
    mulAlien (2 ^ 128 - 1) (2 ^ 128 - 1) = gfmul (2 ^ 128 - 1) (2 ^ 128 - 1) ∧
    mulAlien 1 1 = gfmul 1 1 ∧ mulAlien 1 (2 ^ 127) = gfmul 1 (2 ^ 127) ∧
    mulAlien (2 ^ 128 - 1) 1 = gfmul (2 ^ 128 - 1) 1 := by
  decide +kernel

/-- The Alien GHASH loop reproduces the NIST GHASH values of Test Cases 2 and 3. -/
theorem ghash_alien_test_cases :
    ghashAlien 0x66e94bd4ef8a2c3b884cfa59ca342b2e
      (blocks (toBytes16 0x0388dace60b6a392f328c2b971b2fe78) ++ [lenBlock [] (zeros 16)]) =
      0xf38cbb1ad69223dcc3457ae5b6b0f885 ∧
    ghashAlien 0xb83b533708bf535d0aa6e52980d53b78 (blocks hexC3 ++ [lenBlock [] hexC3]) =
      0x7f1b32b81b820d02614f8895ac1d4eac := by
  decide +kernel

/-! ## Part 5: the Alien packed-word AES-128 block equals FIPS 197 -/

theorem xor_shl_eq_add (a b n : Nat) (ha : a < 2 ^ n) : a ^^^ (b <<< n) = a + b * 2 ^ n := by
  have hd : a ||| (b <<< n) = a ^^^ (b <<< n) := by
    apply Nat.eq_of_testBit_eq; intro i
    simp only [Nat.testBit_or, Nat.testBit_xor, Nat.testBit_shiftLeft]
    by_cases h : i < n
    · simp [show ¬ (i ≥ n) by omega]
    · have : a.testBit i = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le ha (Nat.pow_le_pow_right (by decide) (by omega)))
      simp [this]
  rw [← hd, Nat.or_comm, ← Nat.shiftLeft_add_eq_or_of_lt ha, Nat.shiftLeft_eq, Nat.add_comm]

theorem or_shl_eq_add (a b n : Nat) (ha : a < 2 ^ n) : a ||| (b <<< n) = a + b * 2 ^ n := by
  rw [Nat.or_comm, ← Nat.shiftLeft_add_eq_or_of_lt ha, Nat.shiftLeft_eq, Nat.add_comm]

theorem pack_eq (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) :
    pack (a0, a1, a2, a3) = a0 + 256 * a1 + 65536 * a2 + 16777216 * a3 := by
  unfold pack
  simp only []
  rw [xor_shl_eq_add a0 a1 8 h0, xor_shl_eq_add _ a2 16 (by omega), xor_shl_eq_add _ a3 24 (by omega)]
  omega

theorem byteAt_eq (u k : Nat) : byteAt u k = u / 2 ^ (8 * k) % 256 := by
  rw [byteAt, Nat.shiftRight_eq_div_pow, show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod]

theorem unpack_pack (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    unpack (pack (a0, a1, a2, a3)) = (a0, a1, a2, a3) ∧ pack (a0, a1, a2, a3) < 2 ^ 32 := by
  rw [pack_eq _ _ _ _ h0 h1 h2]
  simp only [unpack, byteAt_eq]
  refine ⟨?_, by omega⟩
  refine Prod.ext ?_ (Prod.ext ?_ (Prod.ext ?_ ?_)) <;> dsimp only <;> omega

/-- `aes-sub-shift`: S-box lookups of byte 0 of `a`, byte 1 of `b`, byte 2 of `c`, byte 3 of `d`. -/
def aesSubShift (a b c d : Nat) : Nat :=
  (sb (a &&& 255) ||| (sb ((b >>> 8) &&& 255) <<< 8)) ||| ((sb ((c >>> 16) &&& 255) <<< 16) ||| (sb (d >>> 24) <<< 24))

theorem aesSubShift_eq (a b c d : Nat) (hd : d < 2 ^ 32) :
    aesSubShift a b c d = pack (sb (byteAt a 0), sb (byteAt b 1), sb (byteAt c 2), sb (byteAt d 3)) := by
  have l0 := (sbox_lt (byteAt a 0) (Nat.lt_of_le_of_lt Nat.and_le_right (by decide))).1
  have l1 := (sbox_lt (byteAt b 1) (Nat.lt_of_le_of_lt Nat.and_le_right (by decide))).1
  have l2 := (sbox_lt (byteAt c 2) (Nat.lt_of_le_of_lt Nat.and_le_right (by decide))).1
  have e3 : d >>> 24 = byteAt d 3 := by
    rw [byteAt_eq, Nat.shiftRight_eq_div_pow]; omega
  have l3 := (sbox_lt (byteAt d 3) (Nat.lt_of_le_of_lt Nat.and_le_right (by decide))).1
  have ea : a &&& 255 = byteAt a 0 := rfl
  have eb : (b >>> 8) &&& 255 = byteAt b 1 := rfl
  have ec : (c >>> 16) &&& 255 = byteAt c 2 := rfl
  unfold aesSubShift
  rw [ea, eb, ec, e3, pack_eq _ _ _ _ l0 l1 l2, or_shl_eq_add _ _ 8 l0]
  have : sb (byteAt c 2) <<< 16 ||| sb (byteAt d 3) <<< 24 =
      sb (byteAt c 2) * 65536 + sb (byteAt d 3) * 16777216 := by
    rw [show sb (byteAt d 3) <<< 24 = (sb (byteAt d 3) <<< 8) <<< 16 by simp only [Nat.shiftLeft_eq]; omega,
      ← Nat.shiftLeft_or_distrib, or_shl_eq_add _ _ 8 l2, Nat.shiftLeft_eq]
    omega
  rw [this, Nat.or_comm, show sb (byteAt c 2) * 65536 + sb (byteAt d 3) * 16777216 =
      ((sb (byteAt c 2) + sb (byteAt d 3) * 256) <<< 16) by rw [Nat.shiftLeft_eq]; omega,
    ← Nat.shiftLeft_add_eq_or_of_lt (by omega), Nat.shiftLeft_eq]
  omega

theorem byteAt_pack (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    byteAt (pack (a0, a1, a2, a3)) 0 = a0 ∧ byteAt (pack (a0, a1, a2, a3)) 1 = a1 ∧
    byteAt (pack (a0, a1, a2, a3)) 2 = a2 ∧ byteAt (pack (a0, a1, a2, a3)) 3 = a3 := by
  have := (unpack_pack a0 a1 a2 a3 h0 h1 h2 h3).1
  simp only [unpack, Prod.mk.injEq] at this
  exact this

def packCols (s : St) : Q Nat :=
  (pack (s.x0, s.x1, s.x2, s.x3), pack (s.x4, s.x5, s.x6, s.x7), pack (s.x8, s.x9, s.x10, s.x11),
   pack (s.x12, s.x13, s.x14, s.x15))

/-- One unrolled middle round of `aes128-unrolled-xor` on the packed state `s0..s3`. -/
def roundW (k s : Q Nat) : Q Nat :=
  (aesMixColumn (aesSubShift s.1 s.2.1 s.2.2.1 s.2.2.2) k.1,
   aesMixColumn (aesSubShift s.2.1 s.2.2.1 s.2.2.2 s.1) k.2.1,
   aesMixColumn (aesSubShift s.2.2.1 s.2.2.2 s.1 s.2.1) k.2.2.1,
   aesMixColumn (aesSubShift s.2.2.2 s.1 s.2.1 s.2.2.1) k.2.2.2)

/-- The final round (`final-word`): SubBytes + ShiftRows + AddRoundKey, no MixColumns. -/
def finalW (k s : Q Nat) : Q Nat :=
  (aesSubShift s.1 s.2.1 s.2.2.1 s.2.2.2 ^^^ k.1, aesSubShift s.2.1 s.2.2.1 s.2.2.2 s.1 ^^^ k.2.1,
   aesSubShift s.2.2.1 s.2.2.2 s.1 s.2.1 ^^^ k.2.2.1, aesSubShift s.2.2.2 s.1 s.2.1 s.2.2.1 ^^^ k.2.2.2)

def xorQ (a b : Q Nat) : Q Nat := (a.1 ^^^ b.1, a.2.1 ^^^ b.2.1, a.2.2.1 ^^^ b.2.2.1, a.2.2.2 ^^^ b.2.2.2)

theorem col_step (a0 a1 a2 a3 k0 k1 k2 k3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256)
    (h3 : a3 < 256) :
    aesMixColumn (pack (sb a0, sb a1, sb a2, sb a3)) (pack (k0, k1, k2, k3)) =
      pack ((mixCol (sb a0, sb a1, sb a2, sb a3)).1 ^^^ k0, (mixCol (sb a0, sb a1, sb a2, sb a3)).2.1 ^^^ k1,
        (mixCol (sb a0, sb a1, sb a2, sb a3)).2.2.1 ^^^ k2, (mixCol (sb a0, sb a1, sb a2, sb a3)).2.2.2 ^^^ k3) := by
  have s0 := (sbox_lt a0 h0).1
  have s1 := (sbox_lt a1 h1).1
  have s2 := (sbox_lt a2 h2).1
  have s3 := (sbox_lt a3 h3).1
  have up := unpack_pack _ _ _ _ s0 s1 s2 s3
  rw [aes_mix_column_swar _ _ up.2, up.1, pack_xor]

theorem roundW_spec (k s : St) (hs : Bytes s) :
    roundW (packCols k) (packCols s) = packCols (aesRound k s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  have p0 := byteAt_pack _ _ _ _ a0 a1 a2 a3
  have p1 := byteAt_pack _ _ _ _ a4 a5 a6 a7
  have p2 := byteAt_pack _ _ _ _ a8 a9 a10 a11
  have p3 := byteAt_pack _ _ _ _ a12 a13 a14 a15
  have q0 := (unpack_pack _ _ _ _ a0 a1 a2 a3).2
  have q1 := (unpack_pack _ _ _ _ a4 a5 a6 a7).2
  have q2 := (unpack_pack _ _ _ _ a8 a9 a10 a11).2
  have q3 := (unpack_pack _ _ _ _ a12 a13 a14 a15).2
  simp only [roundW, packCols, aesSubShift_eq _ _ _ _ q0, aesSubShift_eq _ _ _ _ q1, aesSubShift_eq _ _ _ _ q2,
    aesSubShift_eq _ _ _ _ q3, p0, p1, p2, p3, col_step _ _ _ _ _ _ _ _ a0 a5 a10 a15,
    col_step _ _ _ _ _ _ _ _ a4 a9 a14 a3, col_step _ _ _ _ _ _ _ _ a8 a13 a2 a7,
    col_step _ _ _ _ _ _ _ _ a12 a1 a6 a11]
  rfl

theorem finalW_spec (k s : St) (hs : Bytes s) :
    finalW (packCols k) (packCols s) = packCols (finalRound k s) := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hs
  have p0 := byteAt_pack _ _ _ _ a0 a1 a2 a3
  have p1 := byteAt_pack _ _ _ _ a4 a5 a6 a7
  have p2 := byteAt_pack _ _ _ _ a8 a9 a10 a11
  have p3 := byteAt_pack _ _ _ _ a12 a13 a14 a15
  have q0 := (unpack_pack _ _ _ _ a0 a1 a2 a3).2
  have q1 := (unpack_pack _ _ _ _ a4 a5 a6 a7).2
  have q2 := (unpack_pack _ _ _ _ a8 a9 a10 a11).2
  have q3 := (unpack_pack _ _ _ _ a12 a13 a14 a15).2
  simp only [finalW, packCols, aesSubShift_eq _ _ _ _ q0, aesSubShift_eq _ _ _ _ q1, aesSubShift_eq _ _ _ _ q2,
    aesSubShift_eq _ _ _ _ q3, p0, p1, p2, p3, ← pack_xor]
  rfl

theorem xorQ_spec (s k : St) : xorQ (packCols s) (packCols k) = packCols (addRoundKey s k) := by
  simp only [xorQ, packCols, ← pack_xor]
  rfl

/-! Key schedule (`aes128-expand`, `aes128-key-schedule`). -/

/-- `aes128-expand`: RotWord is a one-byte right rotation of the little-endian word, Rcon lands in the low
  byte (`aes-xtime` on the Rcon byte is `xt`, see `xtime_exact`). -/
def aesExpandW : Nat → Nat → Nat → Nat → Nat → Nat → Nat → List Nat
  | 0, _, _, _, _, _, _ => []
  | n + 1, i, rc, w0, w1, w2, w3 =>
    let rot := (w3 >>> 8) ||| ((w3 &&& 255) <<< 24)
    let w := if i % 4 = 0 then (w0 ^^^ rc) ^^^ aesSubShift rot rot rot rot else w0 ^^^ w3
    w :: aesExpandW n (i + 1) (if i % 4 = 0 then xt rc else rc) w1 w2 w3 w

def aesKS (k0 k1 k2 k3 : Nat) : List Nat := k0 :: k1 :: k2 :: k3 :: aesExpandW 40 4 1 k0 k1 k2 k3

def WB (w : Q Nat) : Prop := w.1 < 256 ∧ w.2.1 < 256 ∧ w.2.2.1 < 256 ∧ w.2.2.2 < 256

theorem xorW_bytes (a b : Q Nat) (ha : WB a) (hb : WB b) : WB (xorW a b) :=
  ⟨xor8 ha.1 hb.1, xor8 ha.2.1 hb.2.1, xor8 ha.2.2.1 hb.2.2.1, xor8 ha.2.2.2 hb.2.2.2⟩

theorem subWord_bytes (a : Q Nat) (ha : WB a) : WB (subWord a) :=
  ⟨(sbox_lt _ ha.1).1, (sbox_lt _ ha.2.1).1, (sbox_lt _ ha.2.2.1).1, (sbox_lt _ ha.2.2.2).1⟩

theorem expandGo_bytes : ∀ n i rc (w0 w1 w2 w3 : Q Nat), rc < 256 → WB w0 → WB w1 → WB w2 → WB w3 →
    ∀ w ∈ expandGo n i rc w0 w1 w2 w3, WB w
  | 0, _, _, _, _, _, _, _, _, _, _, _ => fun _ h => absurd h (List.not_mem_nil)
  | n + 1, i, rc, w0, w1, w2, w3, hr, h0, h1, h2, h3 => by
    have hw : WB (if i % 4 = 0 then xorW w0 (xorW (subWord (rotWord w3)) (rc, 0, 0, 0)) else xorW w0 w3) := by
      split
      · exact xorW_bytes _ _ h0 (xorW_bytes _ _ (subWord_bytes _ ⟨h3.2.1, h3.2.2.1, h3.2.2.2, h3.1⟩)
          ⟨hr, Nat.zero_lt_succ _, Nat.zero_lt_succ _, Nat.zero_lt_succ _⟩)
      · exact xorW_bytes _ _ h0 h3
    have hr' : (if i % 4 = 0 then xt rc else rc) < 256 := by split; exact xt_lt rc; exact hr
    intro w hm
    simp only [expandGo, List.mem_cons] at hm
    rcases hm with e | e
    · rw [e]; exact hw
    · exact expandGo_bytes n (i + 1) _ w1 w2 w3 _ hr' h1 h2 h3 hw w e

theorem rot_spec (w : Q Nat) (h : WB w) :
    (pack w >>> 8) ||| ((pack w &&& 255) <<< 24) = pack (rotWord w) := by
  obtain ⟨a0, a1, a2, a3⟩ := w
  obtain ⟨h0, h1, h2, h3⟩ := h
  dsimp only at h0 h1 h2 h3
  simp only [rotWord]
  rw [pack_eq _ _ _ _ h1 h2 h3, pack_eq _ _ _ _ h0 h1 h2]
  rw [Nat.shiftRight_eq_div_pow, show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod,
    or_shl_eq_add _ _ 24 (by omega)]
  omega

theorem pack_low (rc : Nat) : pack (rc, 0, 0, 0) = rc := by simp [pack]

theorem expand_step_spec (i rc : Nat) (w0 w3 : Q Nat) (h3 : WB w3) :
    (let rot := (pack w3 >>> 8) ||| ((pack w3 &&& 255) <<< 24)
     if i % 4 = 0 then (pack w0 ^^^ rc) ^^^ aesSubShift rot rot rot rot else pack w0 ^^^ pack w3) =
    pack (if i % 4 = 0 then xorW w0 (xorW (subWord (rotWord w3)) (rc, 0, 0, 0)) else xorW w0 w3) := by
  have hrot := rot_spec w3 h3
  obtain ⟨b0, b1, b2, b3⟩ := w3
  obtain ⟨g0, g1, g2, g3⟩ := h3
  simp only [rotWord] at hrot
  have up := unpack_pack _ _ _ _ g1 g2 g3 g0
  have bp := byteAt_pack _ _ _ _ g1 g2 g3 g0
  simp only []
  rw [hrot]
  split
  · rw [aesSubShift_eq _ _ _ _ up.2, bp.1, bp.2.1, bp.2.2.1, bp.2.2.2]
    obtain ⟨c0, c1, c2, c3⟩ := w0
    simp only [xorW, subWord, rotWord, pack_xor, pack_low]
    ac_rfl
  · obtain ⟨c0, c1, c2, c3⟩ := w0
    simp only [xorW, pack_xor]

theorem aesExpandW_spec : ∀ n i rc (w0 w1 w2 w3 : Q Nat), rc < 256 → WB w0 → WB w1 → WB w2 → WB w3 →
    aesExpandW n i rc (pack w0) (pack w1) (pack w2) (pack w3) = (expandGo n i rc w0 w1 w2 w3).map pack
  | 0, _, _, _, _, _, _, _, _, _, _, _ => rfl
  | n + 1, i, rc, w0, w1, w2, w3, hr, h0, h1, h2, h3 => by
    have hw : WB (if i % 4 = 0 then xorW w0 (xorW (subWord (rotWord w3)) (rc, 0, 0, 0)) else xorW w0 w3) := by
      split
      · exact xorW_bytes _ _ h0 (xorW_bytes _ _ (subWord_bytes _ ⟨h3.2.1, h3.2.2.1, h3.2.2.2, h3.1⟩)
          ⟨hr, Nat.zero_lt_succ _, Nat.zero_lt_succ _, Nat.zero_lt_succ _⟩)
      · exact xorW_bytes _ _ h0 h3
    have hr' : (if i % 4 = 0 then xt rc else rc) < 256 := by split; exact xt_lt rc; exact hr
    have e := expand_step_spec i rc w0 w3 h3
    simp only [] at e
    simp only [aesExpandW, expandGo, List.map_cons]
    rw [e, aesExpandW_spec n (i + 1) _ w1 w2 w3 _ hr' h1 h2 h3 hw]

def rkW (ks : List Nat) (r : Nat) : Q Nat :=
  (ks.getD (4 * r) 0, ks.getD (4 * r + 1) 0, ks.getD (4 * r + 2) 0, ks.getD (4 * r + 3) 0)

def coreW (ks : List Nat) : List Nat → Q Nat → Q Nat
  | [], s => s
  | r :: rs, s => coreW ks rs (roundW (rkW ks r) s)

/-- `aes-xor-block` with zero data (`aes128-block`): AddRoundKey 0, rounds 1..9, final round 10. -/
def aesBlockAlien (ks : List Nat) (w : Q Nat) : Q Nat :=
  finalW (rkW ks 10) (coreW ks [1, 2, 3, 4, 5, 6, 7, 8, 9] (xorQ w (rkW ks 0)))

theorem expandGo_length : ∀ n i rc (w0 w1 w2 w3 : Q Nat), (expandGo n i rc w0 w1 w2 w3).length = n
  | 0, _, _, _, _, _, _ => rfl
  | n + 1, i, rc, w0, w1, w2, w3 => by simp [expandGo, expandGo_length n]

theorem toRk_get : ∀ (r : Nat) (ws : List (Q Nat)) (d : St), 4 * r + 4 ≤ ws.length →
    rkW (ws.map pack) r = packCols ((toRk ws).getD r d) ∧
    ∃ a b c e, (toRk ws).getD r d = ⟨a.1, a.2.1, a.2.2.1, a.2.2.2, b.1, b.2.1, b.2.2.1, b.2.2.2,
      c.1, c.2.1, c.2.2.1, c.2.2.2, e.1, e.2.1, e.2.2.1, e.2.2.2⟩ ∧ a ∈ ws ∧ b ∈ ws ∧ c ∈ ws ∧ e ∈ ws
  | r, a :: b :: c :: e :: rest, d, hl => by
    cases r with
    | zero =>
      refine ⟨?_, a, b, c, e, rfl, by simp, by simp, by simp, by simp⟩
      simp [rkW, toRk, packCols]
    | succ r =>
      have ih := toRk_get r rest d (by simp at hl; omega)
      obtain ⟨h1, a', b', c', e', h2, m1, m2, m3, m4⟩ := ih
      refine ⟨?_, a', b', c', e', ?_, by simp [m1], by simp [m2], by simp [m3], by simp [m4]⟩
      · have e1 : (toRk (a :: b :: c :: e :: rest)).getD (r + 1) d = (toRk rest).getD r d := by
          simp only [toRk, List.getD_cons_succ]
        rw [e1, ← h1]
        simp only [rkW, List.map_cons, show 4 * (r + 1) = 4 * r + 3 + 1 by omega,
          show 4 * r + 3 + 1 + 1 = 4 * r + 1 + 3 + 1 by omega, show 4 * r + 3 + 1 + 2 = 4 * r + 2 + 3 + 1 by omega,
          show 4 * r + 3 + 1 + 3 = 4 * r + 3 + 3 + 1 by omega, List.getD_cons_succ]
      · simp only [toRk, List.getD_cons_succ]; exact h2
  | r, [], d, hl => by simp at hl
  | r, [_], d, hl => by simp at hl
  | r, [_, _], d, hl => by simp at hl
  | r, [_, _, _], d, hl => by simp at hl

theorem coreW_spec (ks : List Nat) (rk : Nat → St) :
    ∀ (rs : List Nat) (s : St), Bytes s → (∀ r ∈ rs, rkW ks r = packCols (rk r) ∧ Bytes (rk r)) →
      coreW ks rs (packCols s) = packCols (core (rs.map rk) s)
  | [], _, _, _ => rfl
  | r :: rs, s, hs, h => by
    have hr := h r (List.mem_cons_self ..)
    simp only [coreW, List.map_cons, core]
    rw [hr.1, roundW_spec _ _ hs]
    exact coreW_spec ks rk rs _ (aesRound_bytes _ _ hr.2 hs) (fun r' m => h r' (List.mem_cons_of_mem _ m))

theorem keyWords_bytes (k : St) (hk : Bytes k) : ∀ w ∈ keyWords k, WB w := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hk
  intro w hm
  simp only [keyWords, List.mem_cons] at hm
  rcases hm with e | e | e | e | e
  · rw [e]; exact ⟨a0, a1, a2, a3⟩
  · rw [e]; exact ⟨a4, a5, a6, a7⟩
  · rw [e]; exact ⟨a8, a9, a10, a11⟩
  · rw [e]; exact ⟨a12, a13, a14, a15⟩
  · exact expandGo_bytes 40 4 1 _ _ _ _ (by decide) ⟨a0, a1, a2, a3⟩ ⟨a4, a5, a6, a7⟩ ⟨a8, a9, a10, a11⟩
      ⟨a12, a13, a14, a15⟩ w e

theorem aesKS_spec (k : St) (hk : Bytes k) :
    aesKS (packCols k).1 (packCols k).2.1 (packCols k).2.2.1 (packCols k).2.2.2 = (keyWords k).map pack := by
  obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15⟩ := hk
  simp only [aesKS, packCols, keyWords, List.map_cons]
  rw [aesExpandW_spec 40 4 1 _ _ _ _ (by decide) ⟨a0, a1, a2, a3⟩ ⟨a4, a5, a6, a7⟩ ⟨a8, a9, a10, a11⟩
    ⟨a12, a13, a14, a15⟩]

theorem rkS_spec (k : St) (hk : Bytes k) (r : Nat) (hr : r ≤ 10) :
    rkW ((keyWords k).map pack) r = packCols (rkS k r) ∧ Bytes (rkS k r) := by
  have hl : (keyWords k).length = 44 := by simp [keyWords, expandGo_length]
  obtain ⟨h1, a, b, c, e, h2, m1, m2, m3, m4⟩ := toRk_get r (keyWords k) k (by omega)
  refine ⟨h1, ?_⟩
  have wa := keyWords_bytes k hk a m1
  have wb := keyWords_bytes k hk b m2
  have wc := keyWords_bytes k hk c m3
  have we := keyWords_bytes k hk e m4
  unfold rkS roundKeys
  rw [h2]
  exact ⟨wa.1, wa.2.1, wa.2.2.1, wa.2.2.2, wb.1, wb.2.1, wb.2.2.1, wb.2.2.2,
    wc.1, wc.2.1, wc.2.2.1, wc.2.2.2, we.1, we.2.1, we.2.2.1, we.2.2.2⟩

/-- The Alien packed-word AES-128 block (`aes128-key-schedule` + `aes128-block` of `lib/acr_tls.aln`, with
  little-endian `bytes-u32-at` loads and `bytes-u32` stores) equals the FIPS 197 cipher for every key and
  every plaintext block. -/
theorem aes_alien_block_spec (k pt : St) (hk : Bytes k) (hp : Bytes pt) :
    aesBlockAlien (aesKS (packCols k).1 (packCols k).2.1 (packCols k).2.2.1 (packCols k).2.2.2) (packCols pt) =
      packCols (aes128Encrypt k pt) := by
  rw [aesKS_spec k hk]
  have r0 := rkS_spec k hk 0 (by decide)
  have r10 := rkS_spec k hk 10 (by decide)
  have hmid : ∀ r ∈ [1, 2, 3, 4, 5, 6, 7, 8, 9], rkW ((keyWords k).map pack) r = packCols (rkS k r) ∧
      Bytes (rkS k r) := by
    intro r hm
    have : r ≤ 10 := by simp at hm; omega
    exact rkS_spec k hk r this
  have h1 := addRoundKey_bytes pt _ hp r0.2
  have hmb : ∀ x ∈ [1, 2, 3, 4, 5, 6, 7, 8, 9].map (rkS k), Bytes x := by
    intro x hx
    simp only [List.mem_map] at hx
    obtain ⟨r, hm, e⟩ := hx
    rw [← e]; exact (hmid r hm).2
  unfold aesBlockAlien aes128Encrypt cipherWith
  rw [r0.1, xorQ_spec, coreW_spec _ (rkS k) _ _ h1 hmid, r10.1, finalW_spec _ _ (core_bytes _ _ hmb h1)]

/-- FIPS 197 Appendix C.1 on the Alien packed-word model directly. -/
theorem fips197_c1_alien :
    aesBlockAlien (aesKS 0x03020100 0x07060504 0x0b0a0908 0x0f0e0d0c) (0x33221100, 0x77665544, 0xbbaa9988, 0xffeeddcc) =
      (0xd8e0c469, 0x30047b6a, 0x80b7cdd8, 0x5ac5b470) := by
  decide +kernel

/-- AES-128 under any byte key is a permutation of byte blocks, with explicit inverse cipher. -/
theorem aes128_bijective (k : St) (hk : Bytes k) :
    (∀ pt, Bytes pt → invCipherWith (rkS k 0) ([1, 2, 3, 4, 5, 6, 7, 8, 9].map (rkS k)) (rkS k 10)
      (aes128Encrypt k pt) = pt) ∧
    (∀ ct, Bytes ct → aes128Encrypt k (invCipherWith (rkS k 0) ([1, 2, 3, 4, 5, 6, 7, 8, 9].map (rkS k))
      (rkS k 10) ct) = ct) := by
  have hmb : ∀ x ∈ [1, 2, 3, 4, 5, 6, 7, 8, 9].map (rkS k), Bytes x := by
    intro x hx
    simp only [List.mem_map] at hx
    obtain ⟨r, hm, e⟩ := hx
    have : r ≤ 10 := by simp at hm; omega
    rw [← e]; exact (rkS_spec k hk r this).2
  exact cipher_bijective _ _ _ (rkS_spec k hk 0 (by decide)).2 hmb (rkS_spec k hk 10 (by decide)).2

/-! GHASH reflected representation vs. polynomials modulo `x^128 + x^7 + x^2 + x + 1`. -/

/-- Bit reversal: coefficient `j` of a polynomial (normal order) becomes bit `127 - j`. -/
def rev128 (a : Nat) : Nat := xsum (fun j => if a.testBit j then 2 ^ (127 - j) else 0) 128

/-- Multiplication by `x` modulo `P(x) = x^128 + x^7 + x^2 + x + 1` in normal bit order. -/
def xtime128 (a : Nat) : Nat := if a.testBit 127 then ((a <<< 1) % 2 ^ 128) ^^^ 0x87 else a <<< 1

theorem testBit_rev128 (a k : Nat) : (rev128 a).testBit k = (decide (k < 128) && a.testBit (127 - k)) := by
  unfold rev128
  rw [testBit_xsum]
  simp only [tb_ite_pow]
  by_cases hk : k < 128
  · rw [xsum_single _ 128 (127 - k) (by omega)]
    · have e : 127 - (127 - k) = k := by omega
      cases a.testBit (127 - k) <;> simp [e, hk]
    · intro i _ hne
      have : 127 - i ≠ k := by omega
      simp [this]
  · rw [xsum_single _ 128 0 (by omega)]
    · have : 127 ≠ k := by omega
      simp [this, hk]
    · intro i _ _
      have : 127 - i ≠ k := by omega
      simp [this]

theorem R128_bits : ∀ k, k < 128 → R128.testBit k = (0x87 : Nat).testBit (127 - k) := by decide +kernel

/-- `mulX` on the reflected representation is multiplication by `x` modulo `P(x)`. -/
theorem mulX_is_mul_x_mod_P (a : Nat) : mulX (rev128 a) = rev128 (xtime128 a) := by
  apply Nat.eq_of_testBit_eq; intro k
  rw [mulX_eq, Nat.testBit_xor, Nat.testBit_shiftRight, testBit_rev128, testBit_rev128, testBit_rev128]
  simp only [show (0 : Nat) < 128 from by decide, decide_true, Bool.true_and, Nat.sub_zero]
  unfold xtime128
  by_cases h127 : a.testBit 127
  · simp only [h127, ↓reduceIte, Nat.testBit_xor, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
    by_cases hk : k < 128
    · rw [R128_bits k hk]
      by_cases hk1 : 1 + k < 128
      · have e : 127 - (1 + k) = 127 - k - 1 := by omega
        simp [hk, hk1, e, show 127 - k ≥ 1 by omega, show 127 - k < 128 by omega]
      · have e : k = 127 := by omega
        subst e
        simp
    · have h1 : ¬ (1 + k < 128) := by omega
      have hR : R128.testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide) (Nat.pow_le_pow_right (by decide) (by omega : 128 ≤ k)))
      simp [hk, h1, hR]
  · simp only [h127, Bool.false_eq_true, ↓reduceIte, Nat.zero_testBit, Bool.xor_false, Nat.testBit_shiftLeft]
    by_cases hk1 : 1 + k < 128
    · have e : 127 - (1 + k) = 127 - k - 1 := by omega
      simp [hk1, e, show 127 - k ≥ 1 by omega, show k < 128 by omega]
    · by_cases hk : k < 128
      · have e : k = 127 := by omega
        subst e
        simp [h127]
      · simp [hk, hk1]

theorem shl_lt (x n m : Nat) (hx : x < 2 ^ m) : x <<< n < 2 ^ (m + n) := by
  rw [Nat.shiftLeft_eq, Nat.pow_add]
  exact Nat.mul_lt_mul_of_pos_right hx (Nat.two_pow_pos n)

/-- Fixnum safety of the packed AES model: for 32-bit columns every intermediate of `aes-mix-column`,
  `aes-sub-shift` and the RotWord of `aes128-expand` is below 2^57, so the natural-number model above is
  the exact 61-bit fixnum semantics. -/
theorem aes_packed_no_overflow (u b : Nat) (hu : u < 2 ^ 32) (hb : b < 256) :
    u <<< 24 < 2 ^ 56 ∧ (u ^^^ rotA 8 u) <<< 16 < 2 ^ 48 ∧ ((u ^^^ rotA 8 u) &&& 2139062143) <<< 1 < 2 ^ 33 ∧
    (((u ^^^ rotA 8 u) >>> 7) &&& 16843009) * 27 < 2 ^ 35 ∧ b <<< 24 < 2 ^ 32 ∧
    (u &&& 255) <<< 24 < 2 ^ 32 := by
  have ht : u ^^^ rotA 8 u < 2 ^ 32 := Nat.xor_lt_two_pow hu (and_M32_lt _)
  have hm : ((u ^^^ rotA 8 u) >>> 7) &&& 16843009 ≤ 16843009 := Nat.and_le_right
  have h255 : u &&& 255 < 2 ^ 8 := Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  refine ⟨shl_lt u 24 32 hu, shl_lt _ 16 32 ht,
    shl_lt _ 1 32 (Nat.lt_of_le_of_lt Nat.and_le_left ht), by omega, shl_lt b 24 8 hb, shl_lt _ 24 8 h255⟩
end ChaChaGhashAesProofs

#print axioms ChaChaGhashAesProofs.bv_rot
#print axioms ChaChaGhashAesProofs.bv_rot'
#print axioms ChaChaGhashAesProofs.rot_shift_amt
#print axioms ChaChaGhashAesProofs.rot_inv
#print axioms ChaChaGhashAesProofs.rot16
#print axioms ChaChaGhashAesProofs.rot12
#print axioms ChaChaGhashAesProofs.rot8
#print axioms ChaChaGhashAesProofs.rot7
#print axioms ChaChaGhashAesProofs.invQr_qr
#print axioms ChaChaGhashAesProofs.qr_invQr
#print axioms ChaChaGhashAesProofs.qr_rfc8439_2_1_1
#print axioms ChaChaGhashAesProofs.mask32
#print axioms ChaChaGhashAesProofs.u32_toNat
#print axioms ChaChaGhashAesProofs.or_mod32
#print axioms ChaChaGhashAesProofs.rotlN_toNat
#print axioms ChaChaGhashAesProofs.qrN_toNat
#print axioms ChaChaGhashAesProofs.add_no_overflow
#print axioms ChaChaGhashAesProofs.xor_no_overflow
#print axioms ChaChaGhashAesProofs.rotl_no_overflow
#print axioms ChaChaGhashAesProofs.dround_map
#print axioms ChaChaGhashAesProofs.rounds_map
#print axioms ChaChaGhashAesProofs.chacha_core_nat
#print axioms ChaChaGhashAesProofs.map_toNat_bound
#print axioms ChaChaGhashAesProofs.chacha_core_bounds
#print axioms ChaChaGhashAesProofs.toNat_ofNat_of_lt
#print axioms ChaChaGhashAesProofs.chacha_core_bounds_nat
#print axioms ChaChaGhashAesProofs.chacha_out_word
#print axioms ChaChaGhashAesProofs.chacha_rfc8439_2_3_2_rounds
#print axioms ChaChaGhashAesProofs.chacha_rfc8439_2_3_2
#print axioms ChaChaGhashAesProofs.chachaCheck_sound
#print axioms ChaChaGhashAesProofs.chacha_seal_counter_separation
#print axioms ChaChaGhashAesProofs.chacha_seal_counters_distinct
#print axioms ChaChaGhashAesProofs.chacha_seal_len_iff
#print axioms ChaChaGhashAesProofs.chacha_counter_wrap_witnesses
#print axioms ChaChaGhashAesProofs.gcmCtr_eq
#print axioms ChaChaGhashAesProofs.gcm_counter_separation
#print axioms ChaChaGhashAesProofs.gcm_len_fail_closed
#print axioms ChaChaGhashAesProofs.xor_eq_zero_iff
#print axioms ChaChaGhashAesProofs.ctDiff_zero
#print axioms ChaChaGhashAesProofs.ctEq_iff
#print axioms ChaChaGhashAesProofs.aeadOpen_none_of_ne
#print axioms ChaChaGhashAesProofs.xor_cancel_mid
#print axioms ChaChaGhashAesProofs.xor_xor_cancel
#print axioms ChaChaGhashAesProofs.ite_xor
#print axioms ChaChaGhashAesProofs.ONE128_eq
#print axioms ChaChaGhashAesProofs.mulX_eq
#print axioms ChaChaGhashAesProofs.mulX_xor
#print axioms ChaChaGhashAesProofs.mulX_zero
#print axioms ChaChaGhashAesProofs.mulXn_xor
#print axioms ChaChaGhashAesProofs.mulXn_zero
#print axioms ChaChaGhashAesProofs.mulXn_add
#print axioms ChaChaGhashAesProofs.mulXn_mulX
#print axioms ChaChaGhashAesProofs.mulX_lt
#print axioms ChaChaGhashAesProofs.mulXn_lt
#print axioms ChaChaGhashAesProofs.mulX_pow
#print axioms ChaChaGhashAesProofs.mulXn_pow127
#print axioms ChaChaGhashAesProofs.xsum_xor
#print axioms ChaChaGhashAesProofs.xsum_congr
#print axioms ChaChaGhashAesProofs.xsum_lin
#print axioms ChaChaGhashAesProofs.xsum_lt
#print axioms ChaChaGhashAesProofs.xsum_single
#print axioms ChaChaGhashAesProofs.tb_ite_pow
#print axioms ChaChaGhashAesProofs.testBit_xsum
#print axioms ChaChaGhashAesProofs.recon
#print axioms ChaChaGhashAesProofs.gf_xor_right
#print axioms ChaChaGhashAesProofs.gf_xor_left
#print axioms ChaChaGhashAesProofs.gf_zero_left
#print axioms ChaChaGhashAesProofs.gf_zero_right
#print axioms ChaChaGhashAesProofs.gf_lt
#print axioms ChaChaGhashAesProofs.gf_mulX_right
#print axioms ChaChaGhashAesProofs.gf_mulXn_right
#print axioms ChaChaGhashAesProofs.gf_one_left
#print axioms ChaChaGhashAesProofs.gf_one_right
#print axioms ChaChaGhashAesProofs.gf_pow_right
#print axioms ChaChaGhashAesProofs.gf_comm_aux
#print axioms ChaChaGhashAesProofs.gf_comm
#print axioms ChaChaGhashAesProofs.gf_ite_right
#print axioms ChaChaGhashAesProofs.gf_assoc
#print axioms ChaChaGhashAesProofs.gf_distrib
#print axioms ChaChaGhashAesProofs.alg1_inv
#print axioms ChaChaGhashAesProofs.gfmulBits_eq
#print axioms ChaChaGhashAesProofs.r4tab_spec
#print axioms ChaChaGhashAesProofs.mulX_shl
#print axioms ChaChaGhashAesProofs.split_nibble
#print axioms ChaChaGhashAesProofs.mulX4_eq
#print axioms ChaChaGhashAesProofs.table_get
#print axioms ChaChaGhashAesProofs.nib_lt
#print axioms ChaChaGhashAesProofs.shoupGo_eq
#print axioms ChaChaGhashAesProofs.xsum_block
#print axioms ChaChaGhashAesProofs.h15
#print axioms ChaChaGhashAesProofs.shoup_term
#print axioms ChaChaGhashAesProofs.gfmulShoup_eq
#print axioms ChaChaGhashAesProofs.sbox_len
#print axioms ChaChaGhashAesProofs.sbox_inverse
#print axioms ChaChaGhashAesProofs.sbox_lt
#print axioms ChaChaGhashAesProofs.xtime_exact
#print axioms ChaChaGhashAesProofs.xt_xor
#print axioms ChaChaGhashAesProofs.xt_lt
#print axioms ChaChaGhashAesProofs.mconst_spec
#print axioms ChaChaGhashAesProofs.m2_xor
#print axioms ChaChaGhashAesProofs.m3_xor
#print axioms ChaChaGhashAesProofs.m9_xor
#print axioms ChaChaGhashAesProofs.m11_xor
#print axioms ChaChaGhashAesProofs.m13_xor
#print axioms ChaChaGhashAesProofs.m14_xor
#print axioms ChaChaGhashAesProofs.mix_matrix_inverse
#print axioms ChaChaGhashAesProofs.coeff_values
#print axioms ChaChaGhashAesProofs.invMix_mix
#print axioms ChaChaGhashAesProofs.mix_invMix
#print axioms ChaChaGhashAesProofs.addRoundKey_invol
#print axioms ChaChaGhashAesProofs.addRoundKey_bytes
#print axioms ChaChaGhashAesProofs.subBytes_bytes
#print axioms ChaChaGhashAesProofs.invSubBytes_bytes
#print axioms ChaChaGhashAesProofs.shiftRows_bytes
#print axioms ChaChaGhashAesProofs.invShiftRows_bytes
#print axioms ChaChaGhashAesProofs.subBytes_inv
#print axioms ChaChaGhashAesProofs.invSubBytes_inv
#print axioms ChaChaGhashAesProofs.shiftRows_inv
#print axioms ChaChaGhashAesProofs.mixColumns_inv
#print axioms ChaChaGhashAesProofs.invMixColumns_inv
#print axioms ChaChaGhashAesProofs.xor8
#print axioms ChaChaGhashAesProofs.mconst_lt
#print axioms ChaChaGhashAesProofs.mixCol_bytes
#print axioms ChaChaGhashAesProofs.invMixCol_bytes
#print axioms ChaChaGhashAesProofs.mixColumns_bytes
#print axioms ChaChaGhashAesProofs.invMixColumns_bytes
#print axioms ChaChaGhashAesProofs.aesRound_bytes
#print axioms ChaChaGhashAesProofs.aesRound_bijective
#print axioms ChaChaGhashAesProofs.finalRound_bijective
#print axioms ChaChaGhashAesProofs.core_bytes
#print axioms ChaChaGhashAesProofs.invCore_bytes
#print axioms ChaChaGhashAesProofs.core_inv
#print axioms ChaChaGhashAesProofs.invCore_inv
#print axioms ChaChaGhashAesProofs.cipher_bijective
#print axioms ChaChaGhashAesProofs.fips197_c1
#print axioms ChaChaGhashAesProofs.fips197_b
#print axioms ChaChaGhashAesProofs.reconN
#print axioms ChaChaGhashAesProofs.lin_ext
#print axioms ChaChaGhashAesProofs.rot_or_xor
#print axioms ChaChaGhashAesProofs.mask01_bits
#print axioms ChaChaGhashAesProofs.mask01_split
#print axioms ChaChaGhashAesProofs.mul27_swar
#print axioms ChaChaGhashAesProofs.and_M32_lt
#print axioms ChaChaGhashAesProofs.aesMixColumn_lin
#print axioms ChaChaGhashAesProofs.shr_xor
#print axioms ChaChaGhashAesProofs.shl_xor
#print axioms ChaChaGhashAesProofs.and_xor
#print axioms ChaChaGhashAesProofs.rotA_xor
#print axioms ChaChaGhashAesProofs.spread_xor
#print axioms ChaChaGhashAesProofs.xt4_xor
#print axioms ChaChaGhashAesProofs.mixLin_xor
#print axioms ChaChaGhashAesProofs.byteAt_xor
#print axioms ChaChaGhashAesProofs.pack_xor
#print axioms ChaChaGhashAesProofs.mixCol_xor
#print axioms ChaChaGhashAesProofs.mixSpecW_xor
#print axioms ChaChaGhashAesProofs.mix_basis
#print axioms ChaChaGhashAesProofs.aes_mix_column_swar
#print axioms ChaChaGhashAesProofs.gcm_hash_subkeys
#print axioms ChaChaGhashAesProofs.gcm_test_case_1
#print axioms ChaChaGhashAesProofs.gcm_test_case_2
#print axioms ChaChaGhashAesProofs.gcm_test_case_3
#print axioms ChaChaGhashAesProofs.ghash_test_cases_2_3
#print axioms ChaChaGhashAesProofs.karatsuba_step_vectors
#print axioms ChaChaGhashAesProofs.ghash_alien_test_cases
#print axioms ChaChaGhashAesProofs.xor_shl_eq_add
#print axioms ChaChaGhashAesProofs.or_shl_eq_add
#print axioms ChaChaGhashAesProofs.pack_eq
#print axioms ChaChaGhashAesProofs.byteAt_eq
#print axioms ChaChaGhashAesProofs.unpack_pack
#print axioms ChaChaGhashAesProofs.aesSubShift_eq
#print axioms ChaChaGhashAesProofs.byteAt_pack
#print axioms ChaChaGhashAesProofs.col_step
#print axioms ChaChaGhashAesProofs.roundW_spec
#print axioms ChaChaGhashAesProofs.finalW_spec
#print axioms ChaChaGhashAesProofs.xorQ_spec
#print axioms ChaChaGhashAesProofs.xorW_bytes
#print axioms ChaChaGhashAesProofs.subWord_bytes
#print axioms ChaChaGhashAesProofs.expandGo_bytes
#print axioms ChaChaGhashAesProofs.rot_spec
#print axioms ChaChaGhashAesProofs.pack_low
#print axioms ChaChaGhashAesProofs.expand_step_spec
#print axioms ChaChaGhashAesProofs.aesExpandW_spec
#print axioms ChaChaGhashAesProofs.expandGo_length
#print axioms ChaChaGhashAesProofs.toRk_get
#print axioms ChaChaGhashAesProofs.coreW_spec
#print axioms ChaChaGhashAesProofs.keyWords_bytes
#print axioms ChaChaGhashAesProofs.aesKS_spec
#print axioms ChaChaGhashAesProofs.rkS_spec
#print axioms ChaChaGhashAesProofs.aes_alien_block_spec
#print axioms ChaChaGhashAesProofs.fips197_c1_alien
#print axioms ChaChaGhashAesProofs.aes128_bijective
#print axioms ChaChaGhashAesProofs.testBit_rev128
#print axioms ChaChaGhashAesProofs.R128_bits
#print axioms ChaChaGhashAesProofs.mulX_is_mul_x_mod_P
#print axioms ChaChaGhashAesProofs.shl_lt
#print axioms ChaChaGhashAesProofs.aes_packed_no_overflow
