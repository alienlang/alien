-- @alien-proof: extracted
import ChaChaGhashExtracted
import ChaChaGhashAesProofs

/-
  Proofs over the alien-lean extraction of the live quarter-round macro in lib/crypto.aln and the
  software GHASH arithmetic in lib/crypto_hpke.aln. The ChaCha20 proof covers every u32 input,
  including the 61-bit fixnum bounds and both inverse laws. The 20-round composition uses the RFC
  round schedule from ChaChaGhashAesProofs; block I/O and round scheduling are not extracted.

  For GHASH, the extracted radix-eight leaf and both Karatsuba levels compute the carry-less
  polynomial product on every pair of 128-bit operands. The extracted reducer then computes
  the exact remainder modulo x^128 + x^7 + x^2 + x + 1 in NIST bit order. Its proof uses a
  symbolic fixnum bridge and XOR-linearity to lift the 255 kernel-checked basis cases. The
  complete multiplication also agrees with NIST SP 800-38D Algorithm 1.
-/

set_option linter.unusedSimpArgs false

namespace ChaChaGhashExtractedProof

open AlienPrelude
open ChaChaGhashExtracted
open ChaChaGhashAesProofs (Q S16 qr invQr qrN qrN_toNat invQr_qr qr_invQr
  rounds chachaInit rfcKey rfcNonce chacha_rfc8439_2_3_2_rounds
  ONE128 mulXn gfmul mask32)

/-! ## Part 1: 61-bit fixnum bridge -/

def InR (x : Int) : Prop := -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60

def toU61 (x : Int) : Nat := (Int.emod x aFxModVal).toNat

theorem wrap_id (x : Int) (h : InR x) : aFxWrap x = x := by
  unfold aFxWrap aFxModVal aFxHalf InR at *
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

theorem wrap_nat (a : Nat) (h : a < 2 ^ 60) : aFxWrap (Int.ofNat a) = Int.ofNat a :=
  wrap_id (Int.ofNat a) (by change -(2 ^ 60 : Int) ≤ (a : Int) ∧ (a : Int) < 2 ^ 60; omega)

theorem toU61_nat (a : Nat) (h : a < 2 ^ 61) : toU61 (Int.ofNat a) = a := by
  unfold toU61 aFxModVal
  change (((a : Int) % 2305843009213693952).toNat) = a
  omega

theorem toU61_wrap (n : Nat) : toU61 (aFxWrap (Int.ofNat n)) = n % 2 ^ 61 := by
  unfold toU61 aFxWrap aFxModVal aFxHalf
  change ((if (n : Int) % 2305843009213693952 ≥ 1152921504606846976 then
    (n : Int) % 2305843009213693952 - 2305843009213693952 else
    (n : Int) % 2305843009213693952) % 2305843009213693952).toNat = n % 2 ^ 61
  split <;> omega

theorem add_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a + b < 2 ^ 60) :
    aFxAddInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a + b) := by
  unfold aFxAddInt
  rw [wrap_nat a ha, wrap_nat b hb]
  exact wrap_nat (a + b) hab

theorem sub_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b ≤ a) :
    aFxSubInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a - b) := by
  unfold aFxSubInt
  rw [wrap_nat a ha, wrap_nat b (by omega)]
  have heq : (a : Int) - (b : Int) = ((a - b : Nat) : Int) := by omega
  change aFxWrap ((a : Int) - (b : Int)) = _
  rw [heq]
  exact wrap_nat (a - b) (by omega)

theorem mul_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a * b < 2 ^ 60) :
    aFxMulInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a * b) := by
  unfold aFxMulInt
  rw [wrap_nat a ha, wrap_nat b hb]
  exact wrap_nat (a * b) hab

theorem and_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxAndInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a &&& b) := by
  unfold aFxAndInt
  have h1 : (Int.emod (Int.ofNat a) aFxModVal).toNat = a := toU61_nat a (by omega)
  have h2 : (Int.emod (Int.ofNat b) aFxModVal).toNat = b := toU61_nat b (by omega)
  rw [h1, h2]
  exact wrap_nat (a &&& b) (Nat.lt_of_le_of_lt Nat.and_le_left ha)

theorem or_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxOrInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a ||| b) := by
  unfold aFxOrInt
  have h1 : (Int.emod (Int.ofNat a) aFxModVal).toNat = a := toU61_nat a (by omega)
  have h2 : (Int.emod (Int.ofNat b) aFxModVal).toNat = b := toU61_nat b (by omega)
  rw [h1, h2]
  exact wrap_nat (a ||| b) (Nat.or_lt_two_pow ha hb)

theorem xor_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxXorInt (Int.ofNat a) (Int.ofNat b) = Int.ofNat (a ^^^ b) := by
  unfold aFxXorInt
  have h1 : (Int.emod (Int.ofNat a) aFxModVal).toNat = a := toU61_nat a (by omega)
  have h2 : (Int.emod (Int.ofNat b) aFxModVal).toNat = b := toU61_nat b (by omega)
  rw [h1, h2]
  exact wrap_nat (a ^^^ b) (Nat.xor_lt_two_pow ha hb)

theorem shl_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hsh : a <<< k < 2 ^ 60) :
    aFxShlInt (Int.ofNat a) (Int.ofNat k) = Int.ofNat (a <<< k) := by
  unfold aFxShlInt
  dsimp only
  rw [wrap_nat k (by omega)]
  have hs : ((k : Int) % 64).toNat = k := by omega
  have h1 : (Int.emod (Int.ofNat a) aFxModVal).toNat = a := toU61_nat a (by omega)
  change aFxWrap (Int.ofNat (((Int.ofNat a).emod aFxModVal).toNat <<< ((k : Int) % 64).toNat)) = _
  rw [hs, h1]
  exact wrap_nat (a <<< k) hsh

theorem shr_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) :
    aFxShrInt (Int.ofNat a) (Int.ofNat k) = Int.ofNat (a >>> k) := by
  unfold aFxShrInt
  dsimp only
  rw [wrap_nat k (by omega), wrap_nat a ha]
  have hs : ((k : Int) % 64).toNat = k := by omega
  change aFxWrap (Int.fdiv (Int.ofNat a) (2 ^ ((k : Int) % 64).toNat)) = _
  rw [hs]
  have hdiv : Int.fdiv (Int.ofNat a) ((2 : Int) ^ k) = Int.ofNat (a >>> k) := by
    rw [Nat.shiftRight_eq_div_pow]
    change Int.fdiv (a : Int) (((2 ^ k : Nat) : Int)) = ((a / 2 ^ k : Nat) : Int)
    rw [Int.fdiv_eq_ediv]
    simp [Int.pow_nonneg (by decide : (0 : Int) ≤ 2)]
  rw [hdiv]
  have hlt : a >>> k < 2 ^ 60 := by
    rw [Nat.shiftRight_eq_div_pow]
    exact Nat.lt_of_le_of_lt (Nat.div_le_self a _) ha
  exact wrap_nat (a >>> k) hlt

/-! ## Part 2: Extracted ChaCha20 Quarter Round (`chacha20_qr_word_typed`) -/

private theorem fx_add_mask32 (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) :
    aFxAndInt (aFxAddInt (Int.ofNat a) (Int.ofNat b)) 4294967295 = Int.ofNat ((a + b) &&& 4294967295) := by
  rw [add_nat a b (by omega) (by omega) (by omega)]
  exact and_nat (a + b) 4294967295 (by omega) (by decide)

private theorem fx_rotl32 (x r : Nat) (hx : x < 2 ^ 32) (hr1 : 0 < r) (hr2 : r ≤ 16) :
    aFxAndInt (aFxOrInt (aFxShlInt (Int.ofNat x) (Int.ofNat r))
      (aFxShrInt (Int.ofNat x) (Int.ofNat (32 - r)))) 4294967295 =
    Int.ofNat (((x <<< r) ||| (x >>> (32 - r))) &&& 4294967295) := by
  have hsh : x <<< r < 2 ^ 60 := by
    rw [Nat.shiftLeft_eq]
    have hpow : 2 ^ r ≤ 2 ^ 16 := Nat.pow_le_pow_right (by decide) hr2
    have h1 : x * 2 ^ r < 2 ^ 32 * 2 ^ 16 := by
      have : x * 2 ^ r ≤ x * 2 ^ 16 := Nat.mul_le_mul_left x hpow
      omega
    omega
  have hsr : x >>> (32 - r) < 2 ^ 60 := by
    rw [Nat.shiftRight_eq_div_pow]
    exact Nat.lt_of_le_of_lt (Nat.div_le_self x _) (by omega)
  rw [shl_nat x r (by omega) (by omega) hsh, shr_nat x (32 - r) (by omega) (by omega),
      or_nat _ _ hsh hsr]
  exact and_nat _ 4294967295 (Nat.or_lt_two_pow hsh hsr) (by decide)

/-- Extracted quarter-round packed into a 4-tuple of `UInt32`s. -/
def chachaQrExt (s : Q UInt32) : Q UInt32 :=
  let (a, b, c, d) := s
  (UInt32.ofNat (chacha20_qr_word_typed 0 a.toNat b.toNat c.toNat d.toNat).toNat,
   UInt32.ofNat (chacha20_qr_word_typed 1 a.toNat b.toNat c.toNat d.toNat).toNat,
   UInt32.ofNat (chacha20_qr_word_typed 2 a.toNat b.toNat c.toNat d.toNat).toNat,
   UInt32.ofNat (chacha20_qr_word_typed 3 a.toNat b.toNat c.toNat d.toNat).toNat)

/-- Core theorem: on any four u32 words, the extracted `chacha20_qr_word_typed` computes the exact
natural-number quarter round `qrN` with zero 61-bit fixnum overflow. -/
theorem chacha20_qr_word_exact (a b c d : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) (hc : c < 2 ^ 32)
    (hd : d < 2 ^ 32) :
    let (a', b', c', d') := qrN (a, b, c, d)
    chacha20_qr_word_typed 0 (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) = Int.ofNat a' ∧
    chacha20_qr_word_typed 1 (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) = Int.ofNat b' ∧
    chacha20_qr_word_typed 2 (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) = Int.ofNat c' ∧
    chacha20_qr_word_typed 3 (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) = Int.ofNat d' := by
  dsimp only [chacha20_qr_word_typed, qrN, ChaChaGhashAesProofs.u32, ChaChaGhashAesProofs.rotlN]
  have hlt32 : ∀ n, n &&& 4294967295 < 2 ^ 32 := fun n => Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  have h1 := fx_add_mask32 a b ha hb
  let a1 := (a + b) &&& 4294967295
  have ha1 : a1 < 2 ^ 32 := hlt32 _
  have h2 := xor_nat d a1 (by omega) (by omega)
  let q1 := d ^^^ a1
  have hq1 : q1 < 2 ^ 32 := Nat.xor_lt_two_pow hd ha1
  have h3 := fx_rotl32 q1 16 hq1 (by decide) (by decide)
  let d1 := ((q1 <<< 16) ||| (q1 >>> 16)) &&& 4294967295
  have hd1 : d1 < 2 ^ 32 := hlt32 _
  have h4 := fx_add_mask32 c d1 hc hd1
  let c1 := (c + d1) &&& 4294967295
  have hc1 : c1 < 2 ^ 32 := hlt32 _
  have h5 := xor_nat b c1 (by omega) (by omega)
  let q2 := b ^^^ c1
  have hq2 : q2 < 2 ^ 32 := Nat.xor_lt_two_pow hb hc1
  have h6 := fx_rotl32 q2 12 hq2 (by decide) (by decide)
  let b1 := ((q2 <<< 12) ||| (q2 >>> 20)) &&& 4294967295
  have hb1 : b1 < 2 ^ 32 := hlt32 _
  have h7 := fx_add_mask32 a1 b1 ha1 hb1
  let a2 := (a1 + b1) &&& 4294967295
  have ha2 : a2 < 2 ^ 32 := hlt32 _
  have h8 := xor_nat d1 a2 (by omega) (by omega)
  let q3 := d1 ^^^ a2
  have hq3 : q3 < 2 ^ 32 := Nat.xor_lt_two_pow hd1 ha2
  have h9 := fx_rotl32 q3 8 hq3 (by decide) (by decide)
  let d2 := ((q3 <<< 8) ||| (q3 >>> 24)) &&& 4294967295
  have hd2 : d2 < 2 ^ 32 := hlt32 _
  have h10 := fx_add_mask32 c1 d2 hc1 hd2
  let c2 := (c1 + d2) &&& 4294967295
  have hc2 : c2 < 2 ^ 32 := hlt32 _
  have h11 := xor_nat b1 c2 (by omega) (by omega)
  let q4 := b1 ^^^ c2
  have hq4 : q4 < 2 ^ 32 := Nat.xor_lt_two_pow hb1 hc2
  have h12 := fx_rotl32 q4 7 hq4 (by decide) (by decide)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int, Nat.reduceSub, a1, q1, d1, c1, q2, b1, a2, q3, d2, c2, q4] at h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 ⊢
  simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12,
    show aFxWrap 0 = 0 by decide, show aFxWrap 1 = 1 by decide, show aFxWrap 2 = 2 by decide,
    show aFxWrap 3 = 3 by decide, Int.reduceEq, dite_true, dite_false, true_and]
  <;> rfl

/-- Every output word of `chacha20_qr_word_typed` on u32 inputs is a non-negative 32-bit word (`< 2^32 < 2^60`). -/
theorem chacha20_qr_word_bounds (i a b c d : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) (hc : c < 2 ^ 32)
    (hd : d < 2 ^ 32) (hi : i < 4) :
    0 ≤ chacha20_qr_word_typed (Int.ofNat i) (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) ∧
    chacha20_qr_word_typed (Int.ofNat i) (Int.ofNat a) (Int.ofNat b) (Int.ofNat c) (Int.ofNat d) < 2 ^ 32 := by
  have h := chacha20_qr_word_exact a b c d ha hb hc hd
  have hq : ∀ x, x &&& 4294967295 < 2 ^ 32 := fun x => Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  have hbnds : (qrN (a, b, c, d)).1 < 2 ^ 32 ∧ (qrN (a, b, c, d)).2.1 < 2 ^ 32 ∧
               (qrN (a, b, c, d)).2.2.1 < 2 ^ 32 ∧ (qrN (a, b, c, d)).2.2.2 < 2 ^ 32 := by
    unfold qrN ChaChaGhashAesProofs.u32 ChaChaGhashAesProofs.rotlN
    exact ⟨hq _, hq _, hq _, hq _⟩
  have hi' : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 := by omega
  rcases hi' with rfl | rfl | rfl | rfl
  · change 0 ≤ chacha20_qr_word_typed 0 _ _ _ _ ∧ chacha20_qr_word_typed 0 _ _ _ _ < _
    rw [h.1]; exact ⟨Int.natCast_nonneg _, Int.ofNat_lt.mpr hbnds.1⟩
  · change 0 ≤ chacha20_qr_word_typed 1 _ _ _ _ ∧ chacha20_qr_word_typed 1 _ _ _ _ < _
    rw [h.2.1]; exact ⟨Int.natCast_nonneg _, Int.ofNat_lt.mpr hbnds.2.1⟩
  · change 0 ≤ chacha20_qr_word_typed 2 _ _ _ _ ∧ chacha20_qr_word_typed 2 _ _ _ _ < _
    rw [h.2.2.1]; exact ⟨Int.natCast_nonneg _, Int.ofNat_lt.mpr hbnds.2.2.1⟩
  · change 0 ≤ chacha20_qr_word_typed 3 _ _ _ _ ∧ chacha20_qr_word_typed 3 _ _ _ _ < _
    rw [h.2.2.2]; exact ⟨Int.natCast_nonneg _, Int.ofNat_lt.mpr hbnds.2.2.2⟩

/-- Exact equivalence of the extracted ChaCha20 quarter round to the RFC 8439 2.1 `UInt32` specification `qr`. -/
theorem chachaQrExt_eq_qr (s : Q UInt32) : chachaQrExt s = qr s := by
  rcases s with ⟨a, b, c, d⟩
  have he := chacha20_qr_word_exact a.toNat b.toNat c.toNat d.toNat a.toNat_lt b.toNat_lt c.toNat_lt d.toNat_lt
  have hq := qrN_toNat a b c d
  rcases hr : qr (a, b, c, d) with ⟨a', b', c', d'⟩
  rw [hr] at hq
  dsimp only [chachaQrExt]
  simp only [Int.ofNat_eq_natCast] at he
  rw [he.1, he.2.1, he.2.2.1, he.2.2.2]
  have h0 : (qrN (a.toNat, b.toNat, c.toNat, d.toNat)).1 = a'.toNat := congrArg Prod.fst hq
  have h1 : (qrN (a.toNat, b.toNat, c.toNat, d.toNat)).2.1 = b'.toNat := congrArg (fun x => x.2.1) hq
  have h2 : (qrN (a.toNat, b.toNat, c.toNat, d.toNat)).2.2.1 = c'.toNat := congrArg (fun x => x.2.2.1) hq
  have h3 : (qrN (a.toNat, b.toNat, c.toNat, d.toNat)).2.2.2 = d'.toNat := congrArg (fun x => x.2.2.2) hq
  simp only [Int.toNat_natCast, h0, h1, h2, h3, UInt32.ofNat_toNat]

/-- Left invertibility of the extracted ChaCha20 quarter round. -/
theorem invQr_chachaQrExt (s : Q UInt32) : invQr (chachaQrExt s) = s := by
  rw [chachaQrExt_eq_qr]; exact invQr_qr s

/-- Right invertibility of the extracted ChaCha20 quarter round. -/
theorem chachaQrExt_invQr (s : Q UInt32) : chachaQrExt (invQr s) = s := by
  rw [chachaQrExt_eq_qr]; exact qr_invQr s

/-- Bijectivity (injective + surjective) of the extracted ChaCha20 quarter round. -/
theorem chachaQrExt_bijective : (∀ x y, chachaQrExt x = chachaQrExt y → x = y) ∧ (∀ y, ∃ x, chachaQrExt x = y) :=
  ⟨fun x y h => by have := congrArg invQr h; simpa [invQr_chachaQrExt] using this,
   fun y => ⟨invQr y, chachaQrExt_invQr y⟩⟩

/-- RFC 8439 Section 2.1.1 test vector verified directly on the extracted `chacha20_qr_word_typed`. -/
theorem chacha20_qr_word_rfc8439_2_1_1 :
    chacha20_qr_word_typed 0 0x11111111 0x01020304 0x9b8d6f43 0x01234567 = 0xea2a92f4 ∧
    chacha20_qr_word_typed 1 0x11111111 0x01020304 0x9b8d6f43 0x01234567 = 0xcb1cf8ce ∧
    chacha20_qr_word_typed 2 0x11111111 0x01020304 0x9b8d6f43 0x01234567 = 0x4581472e ∧
    chacha20_qr_word_typed 3 0x11111111 0x01020304 0x9b8d6f43 0x01234567 = 0x5881c4bb := by
  decide

/-- Full 20-round ChaCha20 core using the extracted quarter round matches the RFC 8439 2.3.2 specification. -/
theorem chacha_rounds_ext_eq (s : S16 UInt32) (n : Nat) : rounds chachaQrExt n s = rounds qr n s := by
  have heq : chachaQrExt = qr := funext chachaQrExt_eq_qr
  rw [heq]

/-- RFC 8439 Section 2.3.2 20-round state vector via the extracted quarter round. -/
theorem chacha_rfc8439_2_3_2_ext :
    rounds chachaQrExt 10 (chachaInit rfcKey 1 rfcNonce) =
      ⟨0x837778ab, 0xe238d763, 0xa67ae21e, 0x5950bb2f, 0xc4f2d0c7, 0xfc62bb2f, 0x8fa018fc, 0x3f5ec7b7,
       0x335271c2, 0xf29489f3, 0xeabda8fc, 0x82e46ebd, 0xd19c12b4, 0xb04e16de, 0x9e83d0cb, 0x4e3c50a2⟩ := by
  rw [chacha_rounds_ext_eq]
  exact chacha_rfc8439_2_3_2_rounds

/-! ## Part 3: Extracted `bswap32_typed` -/

def bswap32Nat (v : Nat) : Nat :=
  ((v &&& 255) <<< 24) ||| ((v &&& 65280) <<< 8) ||| ((v >>> 8) &&& 65280) ||| (v >>> 24)

theorem bswap32_exact (v : Nat) (hv : v < 2 ^ 32) :
    bswap32_typed (Int.ofNat v) = Int.ofNat (bswap32Nat v) := by
  unfold bswap32_typed bswap32Nat
  have h1 : (v &&& 255) <<< 24 < 2 ^ 60 := by
    have : v &&& 255 ≤ 255 := Nat.and_le_right
    rw [Nat.shiftLeft_eq]; omega
  have h2 : (v &&& 65280) <<< 8 < 2 ^ 60 := by
    have : v &&& 65280 ≤ 65280 := Nat.and_le_right
    rw [Nat.shiftLeft_eq]; omega
  have h3 : (v >>> 8) &&& 65280 < 2 ^ 60 := Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  have h4 : v >>> 24 < 2 ^ 60 := by
    rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self v _) (by omega)
  have h4m : (v >>> 24) &&& 255 = v >>> 24 := by
    have hb : v >>> 24 < 256 := by rw [Nat.shiftRight_eq_div_pow]; omega
    exact (Nat.and_two_pow_sub_one_eq_mod (v >>> 24) 8).trans (Nat.mod_eq_of_lt hb)
  have hs : v >>> 8 < 2 ^ 60 := by
    rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self v _) (by omega)
  have e1 := and_nat v 255 (by omega) (by decide)
  have e2 := shl_nat _ 24 (Nat.lt_of_le_of_lt Nat.and_le_right (by decide)) (by decide) h1
  have e3 := and_nat v 65280 (by omega) (by decide)
  have e4 := shl_nat _ 8 (Nat.lt_of_le_of_lt Nat.and_le_right (by decide)) (by decide) h2
  have e5 := or_nat _ _ h1 h2
  have e6 := shr_nat v 8 (by omega) (by decide)
  have e7 := and_nat _ 65280 hs (by decide)
  have e8 := shr_nat v 24 (by omega) (by decide)
  have e8m := and_nat _ 255 h4 (by decide)
  have e9 := or_nat _ _ h3 h4
  have e10 := or_nat _ _ (Nat.or_lt_two_pow h1 h2) (Nat.or_lt_two_pow h3 h4)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int] at e1 e2 e3 e4 e5 e6 e7 e8 e8m e9 e10 |-
  simp only [e1, e2, e3, e4, e5, e6, e7, e8, e8m, h4m, e9, e10, Nat.or_assoc]

theorem bswap32Nat_lt (v : Nat) (hv : v < 2 ^ 32) : bswap32Nat v < 2 ^ 32 := by
  unfold bswap32Nat
  have h1 : (v &&& 255) <<< 24 < 2 ^ 32 := by
    have : v &&& 255 ≤ 255 := Nat.and_le_right
    rw [Nat.shiftLeft_eq]; omega
  have h2 : (v &&& 65280) <<< 8 < 2 ^ 32 := by
    have : v &&& 65280 ≤ 65280 := Nat.and_le_right
    rw [Nat.shiftLeft_eq]; omega
  have h3 : (v >>> 8) &&& 65280 < 2 ^ 32 := Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  have h4 : v >>> 24 < 2 ^ 32 := by
    rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self v _) hv
  exact Nat.or_lt_two_pow (Nat.or_lt_two_pow (Nat.or_lt_two_pow h1 h2) h3) h4


/-! ## GHASH: extracted arithmetic and NIST representation -/

open ChaChaGhashAesProofs (lanes unlanes)

/-- Inputs and result in NIST bit order, packed from the extracted big-endian words. -/
def ghashMulExt (a h : Nat) : Nat :=
  let (a0,a1,a2,a3) := lanes a
  let (h0,h1,h2,h3) := lanes h
  let w i := ghash_mul_word_typed i a0 a1 a2 a3 h0 h1 h2 h3
  unlanes (w 0, w 1, w 2, w 3)

private theorem nat_mod61 (a : Nat) : toU61 (a : Int) = a % 2 ^ 61 := by
  change (((a : Int) % 2305843009213693952).toNat) = _
  omega

/-- Masking any extracted fixnum with `4294967295` (`2^32 - 1`) recovers its low 32 bits as a Nat fixnum,
even when an intermediate shift left (such as `d0 <<< 31`) wrapped modulo `2^61`. -/
theorem and_mask32_toU61 (x : Int) : aFxAndInt x 4294967295 = Int.ofNat (toU61 x &&& 4294967295) := by
  unfold aFxAndInt
  have hm : (Int.emod (4294967295 : Int) aFxModVal).toNat = 4294967295 := by decide
  rw [hm]
  have hlt : toU61 x &&& 4294967295 < 2 ^ 60 :=
    Nat.lt_of_le_of_lt Nat.and_le_right (by decide)
  exact wrap_nat _ hlt

private theorem mod61_and_mask32 (n : Nat) : (n % 2 ^ 61) &&& 4294967295 = n &&& 4294967295 := by
  rw [mask32, mask32]
  have hdiv : 2 ^ 32 ∣ 2 ^ 61 := Nat.pow_dvd_pow 2 (by decide)
  exact Nat.mod_mod_of_dvd n hdiv

private theorem low_wrap_nat (a : Nat) : toU61 (aFxWrap (a : Int)) = a % 2 ^ 61 := toU61_wrap a

private theorem low_shl (a s : Nat) (h : s < 64) :
    toU61 (aFxShlInt (a : Int) (s : Int)) = ((a % 2 ^ 61) <<< s) % 2 ^ 61 := by
  unfold aFxShlInt
  have hwrap := wrap_nat s (by omega)
  rw [Int.ofNat_eq_natCast] at hwrap
  rw [hwrap]
  have hs : (((s : Int) % 64).toNat) = s := by omega
  change toU61 (aFxWrap (((toU61 (a : Int)) <<< ((s : Int) % 64).toNat) : Nat)) = _
  rw [hs, nat_mod61, low_wrap_nat]

private theorem toU61_lt (x : Int) : toU61 x < 2 ^ 61 := by
  change (x % 2305843009213693952).toNat < _
  omega

private theorem low_or (x y : Int) : toU61 (aFxOrInt x y) = toU61 x ||| toU61 y := by
  change toU61 (aFxWrap ((toU61 x ||| toU61 y : Nat) : Int)) = _
  rw [low_wrap_nat, Nat.mod_eq_of_lt (Nat.or_lt_two_pow (toU61_lt _) (toU61_lt _))]

/-- A word crossing a limb boundary, including shifts whose discarded high bits wrap as fixnums. -/
def shiftWord (hi lo s : Nat) : Nat := ((lo >>> s) ||| (hi <<< (32 - s))) &&& 4294967295

theorem shr128_word_exact (hi lo s : Nat) (hh : hi < 2 ^ 32) (hl : lo < 2 ^ 32) (hs : s ≤ 32) :
    shr128_word_typed (hi : Int) (lo : Int) (s : Int) = (shiftWord hi lo s : Int) := by
  unfold shr128_word_typed shiftWord
  rw [and_mask32_toU61, low_or]
  have hsub := sub_nat 32 s (by decide) hs
  have hshr := shr_nat lo s (by omega) (by omega)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int] at hsub hshr ⊢
  rw [hsub, hshr, low_shl _ _ (by omega)]
  have hlt : lo >>> s < 2 ^ 61 := by
    rw [Nat.shiftRight_eq_div_pow]
    exact Nat.lt_of_le_of_lt (Nat.div_le_self lo _) (by omega)
  rw [nat_mod61, Nat.mod_eq_of_lt hlt,
    Nat.mod_eq_of_lt (by omega : hi < 2 ^ 61), Nat.and_or_distrib_right, mod61_and_mask32,
    ← Nat.and_or_distrib_right]

theorem shiftWord_lt (hi lo s : Nat) : shiftWord hi lo s < 2 ^ 32 :=
  Nat.lt_of_le_of_lt Nat.and_le_right (by decide)

def mixWord (hi lo : Nat) : Nat :=
  (lo ^^^ shiftWord hi lo 1) ^^^ (shiftWord hi lo 2 ^^^ shiftWord hi lo 7)

theorem mixWord_lt (hi lo : Nat) (hl : lo < 2 ^ 32) : mixWord hi lo < 2 ^ 32 :=
  Nat.xor_lt_two_pow (Nat.xor_lt_two_pow hl (shiftWord_lt ..))
    (Nat.xor_lt_two_pow (shiftWord_lt ..) (shiftWord_lt ..))

theorem ghash_mix_exact (hi lo : Nat) (hh : hi < 2 ^ 32) (hl : lo < 2 ^ 32) :
    ghash_shr_mix_typed (hi : Int) (lo : Int) = (mixWord hi lo : Int) := by
  unfold ghash_shr_mix_typed mixWord
  have s1 := shr128_word_exact hi lo 1 hh hl (by decide)
  have s2 := shr128_word_exact hi lo 2 hh hl (by decide)
  have s7 := shr128_word_exact hi lo 7 hh hl (by decide)
  have h1 : shiftWord hi lo 1 < 2 ^ 60 := Nat.lt_trans (shiftWord_lt ..) (by decide)
  have h2 : shiftWord hi lo 2 < 2 ^ 60 := Nat.lt_trans (shiftWord_lt ..) (by decide)
  have h7 : shiftWord hi lo 7 < 2 ^ 60 := Nat.lt_trans (shiftWord_lt ..) (by decide)
  have h0 : lo < 2 ^ 60 := by omega
  have e1 := xor_nat lo _ h0 h1
  have e2 := xor_nat _ _ h2 h7
  have e3 := xor_nat _ _ (Nat.xor_lt_two_pow h0 h1) (Nat.xor_lt_two_pow h2 h7)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int] at s1 s2 s7 e1 e2 e3
  rw [s1, s2, s7, e1, e2, e3]

private theorem wrap_zero : aFxWrap 0 = 0 := by decide
private theorem wrap_ofNat_zero : aFxWrap (Int.ofNat 0) = 0 := by decide
private theorem mod_zero : (0 : Int).emod aFxModVal = 0 := by decide
private theorem mul_zero (x : Int) : aFxMulInt x 0 = 0 := by simp only [aFxMulInt, wrap_zero, Int.mul_zero]
private theorem zero_mul (x : Int) : aFxMulInt 0 x = 0 := by simp only [aFxMulInt, wrap_zero, Int.zero_mul]

private theorem and_zero (x : Int) : aFxAndInt x 0 = 0 := by
  simp only [aFxAndInt, mod_zero, Int.toNat_zero, Nat.and_zero, wrap_zero, wrap_ofNat_zero]

private theorem zero_and (x : Int) : aFxAndInt 0 x = 0 := by
  simp only [aFxAndInt, mod_zero, Int.toNat_zero, Nat.zero_and, wrap_zero, wrap_ofNat_zero]

theorem clmul_32x16_left_zero (y : Int) : clmul_32x16_typed 0 0 0 y = 0 := by
  unfold clmul_32x16_typed
  simp only [zero_mul, aFxXorInt, mod_zero, Int.toNat_zero, Nat.xor_zero, wrap_zero, zero_and, aFxOrInt, Nat.or_zero, wrap_ofNat_zero]

theorem clmul_32x16_right_zero (xa xb xc : Int) : clmul_32x16_typed xa xb xc 0 = 0 := by
  unfold clmul_32x16_typed
  simp only [zero_and, mul_zero, aFxXorInt, mod_zero, Int.toNat_zero, Nat.xor_zero, wrap_zero, aFxOrInt, Nat.or_zero, wrap_ofNat_zero]

private theorem xor_zero_zero : aFxXorInt 0 0 = 0 := by decide
private theorem shr_zero (s : Int) : aFxShrInt 0 s = 0 := by
  unfold aFxShrInt
  simp only [wrap_zero, Int.zero_fdiv]
private theorem shl_zero (s : Int) : aFxShlInt 0 s = 0 := by
  unfold aFxShlInt
  simp only [mod_zero, Int.toNat_zero, Nat.zero_shiftLeft, wrap_zero, wrap_ofNat_zero]

theorem clmul_32x32_left_zero (i y : Int) : clmul_32x32_word_typed i 0 y = 0 := by
  simp only [clmul_32x32_word_typed, zero_and, clmul_32x16_left_zero, shr_zero, shl_zero, xor_zero_zero, dite_eq_ite, ite_self]

theorem clmul_32x32_right_zero (i x : Int) : clmul_32x32_word_typed i x 0 = 0 := by
  simp only [clmul_32x32_word_typed, zero_and, clmul_32x16_right_zero, shr_zero, shl_zero, xor_zero_zero, dite_eq_ite, ite_self]

private theorem reduce_zero (i : Int) : ghash_reduce_word_typed i 0 0 0 0 0 0 0 0 = 0 := by
  simp only [ghash_reduce_word_typed, zero_and, shr_zero, shl_zero, xor_zero_zero, ghash_shr_mix_typed,
    shr128_word_typed, show aFxOrInt 0 0 = 0 by decide, dite_eq_ite, ite_self]

theorem ghash_mul_word_left_zero (i h0 h1 h2 h3 : Int) :
    ghash_mul_word_typed i 0 0 0 0 h0 h1 h2 h3 = 0 := by
  simp only [ghash_mul_word_typed, zero_and, clmul_32x16_left_zero, shr_zero, shl_zero, xor_zero_zero,
    ghash_shr_mix_typed, shr128_word_typed, show aFxOrInt 0 0 = 0 by decide, dite_eq_ite, ite_self]

theorem ghash_mul_word_right_zero (i a0 a1 a2 a3 : Int) :
    ghash_mul_word_typed i a0 a1 a2 a3 0 0 0 0 = 0 := by
  simp only [ghash_mul_word_typed, zero_and, clmul_32x16_right_zero, shr_zero, shl_zero, xor_zero_zero,
    ghash_shr_mix_typed, shr128_word_typed, show aFxOrInt 0 0 = 0 by decide, dite_eq_ite, ite_self]

theorem ghash_ext_zero_left (a : Nat) : ghashMulExt 0 a = 0 := by
  simp only [ghashMulExt, lanes, unlanes, Nat.zero_shiftRight, Nat.zero_and, Int.cast_ofNat_Int, ghash_mul_word_left_zero]
  rfl

theorem ghash_ext_zero_right (a : Nat) : ghashMulExt a 0 = 0 := by
  simp only [ghashMulExt, lanes, unlanes, Nat.zero_shiftRight, Nat.zero_and, Int.cast_ofNat_Int, ghash_mul_word_right_zero]
  rfl

theorem ghash_gcm_case2 :
    ghashMulExt 0x0388dace60b6a392f328c2b971b2fe78 0x66e94bd4ef8a2c3b884cfa59ca342b2e =
    gfmul 0x0388dace60b6a392f328c2b971b2fe78 0x66e94bd4ef8a2c3b884cfa59ca342b2e := by decide +kernel

theorem ghash_gcm_case3 :
    ghashMulExt 0x42831ec2217774244b7221b784d0d49c 0xb83b533708bf535d0aa6e52980d53b78 =
    gfmul 0x42831ec2217774244b7221b784d0d49c 0xb83b533708bf535d0aa6e52980d53b78 := by decide +kernel

theorem ghash_gcm_case3_commuted :
    ghashMulExt 0xb83b533708bf535d0aa6e52980d53b78 0x42831ec2217774244b7221b784d0d49c =
    ghashMulExt 0x42831ec2217774244b7221b784d0d49c 0xb83b533708bf535d0aa6e52980d53b78 := by decide +kernel

theorem ghash_all_ones : ghashMulExt (2 ^ 128 - 1) (2 ^ 128 - 1) = gfmul (2 ^ 128 - 1) (2 ^ 128 - 1) := by
  decide +kernel

/-- In reflected representation the low bit is x^127; squaring reaches degree 254. -/
theorem ghash_degree254 : ghashMulExt 1 1 = gfmul 1 1 := by decide +kernel

theorem ghash_high_bit_is_one : ghashMulExt (2 ^ 127) 1 = 1 ∧ ghashMulExt 1 (2 ^ 127) = 1 := by decide +kernel

/-- The monomial x^128 reduces to x^7 + x^2 + x + 1. Its unreduced bit is bit 126 of the 255-bit product. -/
theorem ghash_reduce_monomial128 :
    ghash_reduce_word_typed 0 0 0 0 0x40000000 0 0 0 0 = 0xe1000000 ∧
    ghash_reduce_word_typed 1 0 0 0 0x40000000 0 0 0 0 = 0 ∧
    ghash_reduce_word_typed 2 0 0 0 0x40000000 0 0 0 0 = 0 ∧
    ghash_reduce_word_typed 3 0 0 0 0x40000000 0 0 0 0 = 0 := by decide +kernel

private def ghashReduceLaneExt (p : Nat) (i : Int) : Nat :=
  let limb i := (((p >>> (32 * i)) &&& 4294967295 : Nat) : Int)
  (ghash_reduce_word_typed i (limb 0) (limb 1) (limb 2) (limb 3) (limb 4) (limb 5) (limb 6) (limb 7)).toNat

/-- Pack the extracted reducer's disjoint 32-bit words in NIST order. -/
def ghashReduceExt (p : Nat) : Nat :=
  ((ghashReduceLaneExt p 0 <<< 96 ^^^ ghashReduceLaneExt p 1 <<< 64) ^^^
    ghashReduceLaneExt p 2 <<< 32) ^^^ ghashReduceLaneExt p 3

/-- The reduction of x^i is `mulXn i ONE128` in NIST representation. Exhaustively check every basis
monomial of a carry-less 128-by-128 product, including the feedback at the maximum degree 254. -/
theorem ghash_reduce_basis_table :
    (List.range 255).all (fun i => ghashReduceExt (2 ^ (254 - i)) == mulXn i ONE128) = true := by
  decide +kernel

theorem ghash_reduce_monomial (i : Nat) (hi : i < 255) :
    ghashReduceExt (2 ^ (254 - i)) = mulXn i ONE128 := by
  exact beq_iff_eq.mp ((List.all_eq_true.mp ghash_reduce_basis_table) i (List.mem_range.mpr hi))

/-- In-range bits of the extracted cross-word shift come from exactly one of the two adjacent limbs. -/
theorem shr128_word_bit (hi lo s j : Nat) (hh : hi < 2 ^ 32) (hl : lo < 2 ^ 32) (hs : s ≤ 32) (hj : j < 32) :
    (shr128_word_typed (hi : Int) (lo : Int) (s : Int)).toNat.testBit j =
      if j + s < 32 then lo.testBit (j + s) else hi.testBit (j + s - 32) := by
  rw [shr128_word_exact hi lo s hh hl hs, Int.toNat_natCast]
  simp only [shiftWord, mask32, Nat.testBit_mod_two_pow, Nat.testBit_or, Nat.testBit_shiftRight,
    Nat.testBit_shiftLeft, hj, decide_true, Bool.true_and]
  by_cases h : j + s < 32
  · simp [h, show s + j = j + s by omega, show ¬ j ≥ 32 - s by omega]
  · have hlo : lo.testBit (j + s) = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hl (Nat.pow_le_pow_right (by decide) (by omega)))
    rw [show j - (32 - s) = j + s - 32 by omega]
    simp [h, hlo, show s + j = j + s by omega, show j ≥ 32 - s by omega]

private theorem low_xor (x y : Int) : toU61 (aFxXorInt x y) = toU61 x ^^^ toU61 y := by
  change toU61 (aFxWrap ((toU61 x ^^^ toU61 y : Nat) : Int)) = _
  rw [low_wrap_nat, Nat.mod_eq_of_lt (Nat.xor_lt_two_pow (toU61_lt _) (toU61_lt _))]

private def maskW (x : Nat) : Nat := x &&& 4294967295

private theorem maskW_lt (x : Nat) : maskW x < 2 ^ 32 :=
  Nat.lt_of_le_of_lt Nat.and_le_right (by decide)

private def spill (x : Nat) : Nat := maskW (((x <<< 31) ^^^ (x <<< 30)) ^^^ (x <<< 25))

private def taps (x : Nat) : Nat := (x ^^^ (x >>> 1)) ^^^ ((x >>> 2) ^^^ (x >>> 7))

private theorem shr_lt (x n : Nat) (h : x < 2 ^ 32) : x >>> n < 2 ^ 32 := by
  rw [Nat.shiftRight_eq_div_pow]
  exact Nat.lt_of_le_of_lt (Nat.div_le_self ..) h

private theorem taps_lt (x : Nat) (hx : x < 2 ^ 32) : taps x < 2 ^ 32 :=
  Nat.xor_lt_two_pow (Nat.xor_lt_two_pow hx (shr_lt _ _ hx)) (Nat.xor_lt_two_pow (shr_lt _ _ hx) (shr_lt _ _ hx))

private theorem cast_xor (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) :=
  xor_nat _ _ (by omega) (by omega)

private theorem cast_taps (x : Nat) (hx : x < 2 ^ 32) :
    aFxXorInt (aFxXorInt (x : Int) (aFxShrInt (x : Int) 1))
      (aFxXorInt (aFxShrInt (x : Int) 2) (aFxShrInt (x : Int) 7)) = (taps x : Int) := by
  have e1 := shr_nat x 1 (by omega) (by decide)
  have e2 := shr_nat x 2 (by omega) (by decide)
  have e7 := shr_nat x 7 (by omega) (by decide)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int] at e1 e2 e7
  simp (disch := first | assumption | apply shr_lt; assumption | apply Nat.xor_lt_two_pow <;> first | assumption | apply shr_lt; assumption)
    only [e1, e2, e7, cast_xor, taps]

private theorem cast_spill (x : Nat) (hx : x < 2 ^ 32) :
    aFxAndInt (aFxXorInt (aFxXorInt (aFxShlInt (x : Int) 31) (aFxShlInt (x : Int) 30))
      (aFxShlInt (x : Int) 25)) 4294967295 = (spill x : Int) := by
  have e31 := low_shl x 31 (by decide)
  have e30 := low_shl x 30 (by decide)
  have e25 := low_shl x 25 (by decide)
  simp only [Int.cast_ofNat_Int, Nat.mod_eq_of_lt (by omega : x < 2 ^ 61)] at e31 e30 e25
  simp only [and_mask32_toU61, low_xor, e31, e30, e25, Nat.and_xor_distrib_right, mod61_and_mask32, spill, maskW, Int.ofNat_eq_natCast]

private theorem cast_lshift1 (x : Nat) (h : x < 2 ^ 32) :
    aFxAndInt (aFxShlInt (x : Int) 1) 4294967295 = (shiftWord x 0 31 : Int) := by
  have e := low_shl x 1 (by decide)
  simp only [Int.cast_ofNat_Int, Nat.mod_eq_of_lt (by omega : x < 2 ^ 61)] at e
  simp only [and_mask32_toU61, e, mod61_and_mask32, shiftWord, Nat.zero_shiftRight, Nat.zero_or, Nat.reduceSub, Int.ofNat_eq_natCast]

private theorem cast_lshift_join (hi lo : Nat) (hh : hi < 2 ^ 32) (hl : lo < 2 ^ 32) :
    aFxAndInt (aFxOrInt (aFxShlInt (hi : Int) 1) (aFxShrInt (lo : Int) 31)) 4294967295 =
      (shiftWord hi lo 31 : Int) := by
  rw [← shr128_word_exact hi lo 31 hh hl (by decide)]
  have e : aFxSubInt 32 31 = 1 := by decide
  unfold shr128_word_typed
  simp only [Int.cast_ofNat_Int, e]
  congr 1
  simp only [aFxOrInt, Nat.or_comm]

/-- Word-level folding formula for reduction of a bit-reflected product, before packing. -/
private def reduceWordSpec (i : Int) (p0 p1 p2 p3 p4 p5 p6 p7 : Nat) : Nat :=
  let d0 := shiftWord p0 0 31
  let d1 := shiftWord p1 p0 31
  let d2 := shiftWord p2 p1 31
  let d3 := shiftWord p3 p2 31
  if aFxWrap i = aFxWrap 0 then (shiftWord p7 p6 31 ^^^ taps (spill d0)) ^^^ taps d3
  else if aFxWrap i = aFxWrap 1 then shiftWord p6 p5 31 ^^^ mixWord d3 d2
  else if aFxWrap i = aFxWrap 2 then shiftWord p5 p4 31 ^^^ mixWord d2 d1
  else shiftWord p4 p3 31 ^^^ mixWord d1 d0

private theorem reduce_word_exact (i : Int) (p0 p1 p2 p3 p4 p5 p6 p7 : Nat)
    (h0 : p0 < 2 ^ 32) (h1 : p1 < 2 ^ 32) (h2 : p2 < 2 ^ 32) (h3 : p3 < 2 ^ 32)
    (h4 : p4 < 2 ^ 32) (h5 : p5 < 2 ^ 32) (h6 : p6 < 2 ^ 32) (h7 : p7 < 2 ^ 32) :
    ghash_reduce_word_typed i (p0 : Int) (p1 : Int) (p2 : Int) (p3 : Int) (p4 : Int) (p5 : Int) (p6 : Int) (p7 : Int) =
      (reduceWordSpec i p0 p1 p2 p3 p4 p5 p6 p7 : Int) := by
  have d0 := cast_lshift1 p0 h0
  have d1 := cast_lshift_join p1 p0 h1 h0
  have d2 := cast_lshift_join p2 p1 h2 h1
  have d3 := cast_lshift_join p3 p2 h3 h2
  have f := cast_spill _ (shiftWord_lt p0 0 31)
  have hspill : spill (shiftWord p0 0 31) < 2 ^ 32 := maskW_lt _
  have t0 := cast_taps _ hspill
  have t3 := cast_taps _ (shiftWord_lt p3 p2 31)
  have m3 := ghash_mix_exact _ _ (shiftWord_lt p3 p2 31) (shiftWord_lt p2 p1 31)
  have m2 := ghash_mix_exact _ _ (shiftWord_lt p2 p1 31) (shiftWord_lt p1 p0 31)
  have m1 := ghash_mix_exact _ _ (shiftWord_lt p1 p0 31) (shiftWord_lt p0 0 31)
  have x0 := cast_xor (shiftWord p7 p6 31) (taps (spill (shiftWord p0 0 31))) (shiftWord_lt ..)
    (taps_lt _ (maskW_lt _))
  have x0' := cast_xor _ (taps (shiftWord p3 p2 31))
    (Nat.xor_lt_two_pow (shiftWord_lt p7 p6 31) (taps_lt (spill (shiftWord p0 0 31)) (maskW_lt _)))
    (taps_lt _ (shiftWord_lt ..))
  have x1 := cast_xor (shiftWord p6 p5 31) (mixWord (shiftWord p3 p2 31) (shiftWord p2 p1 31))
    (shiftWord_lt ..) (mixWord_lt _ _ (shiftWord_lt ..))
  have x2 := cast_xor (shiftWord p5 p4 31) (mixWord (shiftWord p2 p1 31) (shiftWord p1 p0 31))
    (shiftWord_lt ..) (mixWord_lt _ _ (shiftWord_lt ..))
  have x3 := cast_xor (shiftWord p4 p3 31) (mixWord (shiftWord p1 p0 31) (shiftWord p0 0 31))
    (shiftWord_lt ..) (mixWord_lt _ _ (shiftWord_lt ..))
  simp only [ghash_reduce_word_typed, reduceWordSpec, d0, d1, d2, d3, f, t0, t3,
    cast_lshift_join p7 p6 h7 h6, cast_lshift_join p6 p5 h6 h5, cast_lshift_join p5 p4 h5 h4,
    cast_lshift_join p4 p3 h4 h3, m3, m2, m1, x0, x0', x1, x2, x3, dite_eq_ite]
  by_cases e0 : aFxWrap i = aFxWrap 0
  · simp only [ite_eq_left e0]
  · by_cases e1 : aFxWrap i = aFxWrap 1
    · simp only [ite_eq_right e0, ite_eq_left e1]
    · by_cases e2 : aFxWrap i = aFxWrap 2
      · simp only [ite_eq_right e0, ite_eq_right e1, ite_eq_left e2]
      · simp only [ite_eq_right e0, ite_eq_right e1, ite_eq_right e2]

private theorem shl_join_xor (hi lo s : Nat) (hl : lo < 2 ^ 32) (hs : s ≤ 32) :
    shiftWord hi lo s = maskW ((lo >>> s) ^^^ (hi <<< (32 - s))) := by
  unfold shiftWord maskW
  apply Nat.eq_of_testBit_eq
  intro j
  simp only [mask32, Nat.testBit_mod_two_pow, Nat.testBit_or, Nat.testBit_xor, Nat.testBit_shiftRight,
    Nat.testBit_shiftLeft]
  by_cases hj : j ≥ 32 - s
  · have hlo : lo.testBit (s + j) = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hl (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [hj, hlo]
  · simp [hj]

private theorem xor_shuffle (a b c d : Nat) : (a ^^^ b) ^^^ (c ^^^ d) = (a ^^^ c) ^^^ (b ^^^ d) := by
  ac_rfl

private theorem shiftWord_xor (h h' l l' s : Nat) (hl : l < 2 ^ 32) (hl' : l' < 2 ^ 32) (hs : s ≤ 32) :
    shiftWord (h ^^^ h') (l ^^^ l') s = shiftWord h l s ^^^ shiftWord h' l' s := by
  simp only [shl_join_xor _ _ _ (Nat.xor_lt_two_pow hl hl') hs, shl_join_xor h l s hl hs,
    shl_join_xor h' l' s hl' hs, Nat.shiftRight_xor_distrib, Nat.shiftLeft_xor_distrib, xor_shuffle,
    maskW, Nat.and_xor_distrib_right]

private theorem spill_xor (a b : Nat) : spill (a ^^^ b) = spill a ^^^ spill b := by
  simp only [spill, maskW, Nat.shiftLeft_xor_distrib, xor_shuffle, Nat.and_xor_distrib_right]

private theorem taps_xor (a b : Nat) : taps (a ^^^ b) = taps a ^^^ taps b := by
  simp only [taps, Nat.shiftRight_xor_distrib, xor_shuffle]

private theorem mixWord_xor (h h' l l' : Nat) (hl : l < 2 ^ 32) (hl' : l' < 2 ^ 32) :
    mixWord (h ^^^ h') (l ^^^ l') = mixWord h l ^^^ mixWord h' l' := by
  simp only [mixWord, shiftWord_xor _ _ _ _ 1 hl hl' (by decide), shiftWord_xor _ _ _ _ 2 hl hl' (by decide),
    shiftWord_xor _ _ _ _ 7 hl hl' (by decide), xor_shuffle]

private def pword (p i : Nat) : Nat := maskW (p >>> (32 * i))

private theorem pword_lt (p i : Nat) : pword p i < 2 ^ 32 := maskW_lt _

private theorem pword_xor (p q i : Nat) : pword (p ^^^ q) i = pword p i ^^^ pword q i := by
  simp only [pword, maskW, Nat.shiftRight_xor_distrib, Nat.and_xor_distrib_right]

private def reduceLane (i : Int) (p : Nat) : Nat :=
  reduceWordSpec i (pword p 0) (pword p 1) (pword p 2) (pword p 3) (pword p 4) (pword p 5) (pword p 6) (pword p 7)

private theorem reduceLane_exact (p : Nat) (i : Int) : ghashReduceLaneExt p i = reduceLane i p := by
  unfold reduceLane ghashReduceLaneExt
  change (ghash_reduce_word_typed i (pword p 0 : Int) (pword p 1 : Int) (pword p 2 : Int) (pword p 3 : Int)
      (pword p 4 : Int) (pword p 5 : Int) (pword p 6 : Int) (pword p 7 : Int)).toNat = _
  rw [reduce_word_exact _ _ _ _ _ _ _ _ _ (pword_lt p 0) (pword_lt p 1) (pword_lt p 2) (pword_lt p 3)
    (pword_lt p 4) (pword_lt p 5) (pword_lt p 6) (pword_lt p 7), Int.toNat_natCast]

private theorem reduceLane_xor (i : Int) (p q : Nat) :
    reduceLane i (p ^^^ q) = reduceLane i p ^^^ reduceLane i q := by
  unfold reduceLane reduceWordSpec
  simp only [pword_xor]
  have ds (n m : Nat) := shiftWord_xor (pword p n) (pword q n) (pword p m) (pword q m) 31
    (maskW_lt _) (maskW_lt _) (by decide)
  have dz := shiftWord_xor (pword p 0) (pword q 0) 0 0 31 (by decide) (by decide) (by decide)
  simp only [Nat.xor_zero] at dz
  simp only [ds, dz, taps_xor, spill_xor,
    mixWord_xor _ _ _ _ (shiftWord_lt ..) (shiftWord_lt ..), xor_shuffle]
  by_cases e0 : aFxWrap i = aFxWrap 0
  · simp only [ite_eq_left e0]; ac_rfl
  · by_cases e1 : aFxWrap i = aFxWrap 1
    · simp only [ite_eq_right e0, ite_eq_left e1]
    · by_cases e2 : aFxWrap i = aFxWrap 2
      · simp only [ite_eq_right e0, ite_eq_right e1, ite_eq_left e2]
      · simp only [ite_eq_right e0, ite_eq_right e1, ite_eq_right e2]

theorem ghash_reduce_xor (p q : Nat) : ghashReduceExt (p ^^^ q) = ghashReduceExt p ^^^ ghashReduceExt q := by
  simp only [ghashReduceExt, reduceLane_exact, reduceLane_xor, Nat.shiftLeft_xor_distrib, xor_shuffle]

open ChaChaGhashAesProofs (xsum xsum_lin xsum_congr reconN rev128 testBit_rev128 xtime128 mulX_is_mul_x_mod_P)

/-- The coefficient of x^j in the unreduced product is bit (254 - j), since each input is
reflected across 128 bits. `polyMonomial` computes x^j mod (x^128 + x^7 + x^2 + x + 1). -/
def polyMonomial : Nat → Nat
  | 0 => 1
  | n+1 => xtime128 (polyMonomial n)

private theorem monomial_reflect (j : Nat) : mulXn j ONE128 = rev128 (polyMonomial j) := by
  induction j with
  | zero => decide +kernel
  | succ j ih => simp only [mulXn, polyMonomial, ih, mulX_is_mul_x_mod_P]

private theorem reverse_xor (a b : Nat) : rev128 (a ^^^ b) = rev128 a ^^^ rev128 b := by
  apply Nat.eq_of_testBit_eq
  intro j
  simp only [testBit_rev128, Nat.testBit_xor]
  cases decide (j < 128) <;> rfl

/-- Polynomial remainder in ordinary coefficient order from a bit-reflected, 255-bit input. -/
def polyRemainder (p : Nat) : Nat := xsum (fun j => if p.testBit j then polyMonomial (254 - j) else 0) 255

private theorem ghash_reduce_zero : ghashReduceExt 0 = 0 := by
  have h := ghash_reduce_xor 0 0
  simp only [Nat.xor_self] at h
  exact h

/-- All degree-at-most-254 products reduce exactly to the reflected polynomial remainder. The 255
basis checks extend to arbitrary inputs by the proved XOR-linearity of the extracted reducer. -/
theorem ghash_reduce_exact (p : Nat) (hp : p < 2 ^ 255) : ghashReduceExt p = rev128 (polyRemainder p) := by
  have rev128_zero : rev128 0 = 0 := by
    apply Nat.eq_of_testBit_eq
    intro j
    simp only [testBit_rev128, Nat.zero_testBit]
    cases decide (j < 128) <;> rfl
  conv => lhs; arg 1; rw [<- reconN p 255 hp]
  unfold polyRemainder
  rw [xsum_lin _ ghash_reduce_xor ghash_reduce_zero, xsum_lin _ reverse_xor rev128_zero]
  apply xsum_congr
  intro j hj
  cases hb : p.testBit j
  . simp only [hb, Bool.false_eq_true, ite_false, ghash_reduce_zero, rev128_zero]
  . have h := ghash_reduce_monomial (254 - j) (by omega)
    rw [show 254 - (254 - j) = j by omega, monomial_reflect] at h
    simpa only [hb, ite_true] using h


/-! ## Carry-less polynomial multiplication -/

/-- Multiply by the low `n` coefficients of `y` over GF(2), with bit zero as the constant term. -/
def polyProduct (n x y : Nat) : Nat :=
  xsum (fun j => if y.testBit j then x <<< j else 0) n

private theorem poly_zero_right (n x : Nat) : polyProduct n x 0 = 0 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change polyProduct n x 0 ^^^ (if (0 : Nat).testBit n then x <<< n else 0) = 0
    simp [ih]

private theorem poly_xor_left (n a b y : Nat) :
    polyProduct n (a ^^^ b) y = polyProduct n a y ^^^ polyProduct n b y := by
  unfold polyProduct
  rw [← ChaChaGhashAesProofs.xsum_xor]
  apply xsum_congr
  intro j _
  cases y.testBit j <;> simp [Nat.shiftLeft_xor_distrib]

private theorem poly_xor_right (n x a b : Nat) :
    polyProduct n x (a ^^^ b) = polyProduct n x a ^^^ polyProduct n x b := by
  unfold polyProduct
  rw [← ChaChaGhashAesProofs.xsum_xor]
  apply xsum_congr
  intro j _
  simp only [Nat.testBit_xor]
  cases a.testBit j <;> cases b.testBit j <;> simp

private theorem poly_shift_left (n x y k : Nat) :
    polyProduct n (x <<< k) y = polyProduct n x y <<< k := by
  unfold polyProduct
  rw [xsum_lin (· <<< k) (fun _ _ => Nat.shiftLeft_xor_distrib) (Nat.zero_shiftLeft _)]
  apply xsum_congr
  intro j _
  cases y.testBit j <;> simp [Nat.shiftLeft_add, Nat.add_comm, ← Nat.shiftLeft_add]

private theorem poly_step (n x y : Nat) :
    polyProduct (n + 1) x y =
      (if y.testBit 0 then x else 0) ^^^ (polyProduct n x (y >>> 1) <<< 1) := by
  induction n with
  | zero => simp [polyProduct, xsum]
  | succ n ih =>
    change (polyProduct (n + 1) x y ^^^ (if y.testBit (n + 1) then x <<< (n + 1) else 0)) = _
    change _ = _ ^^^ ((polyProduct n x (y >>> 1) ^^^
      (if (y >>> 1).testBit n then x <<< n else 0)) <<< 1)
    rw [ih, Nat.shiftLeft_xor_distrib, ← Nat.xor_assoc, Nat.testBit_shiftRight, Nat.add_comm 1 n]
    congr 1
    by_cases h : y.testBit (n + 1) <;> simp [h, Nat.shiftLeft_add]

private theorem poly_width (m n x y : Nat) (hm : y < 2 ^ m) (hmn : m ≤ n) :
    polyProduct n x y = polyProduct m x y := by
  induction n with
  | zero => rw [show m = 0 by omega]
  | succ n ih =>
    by_cases h : m ≤ n
    · change polyProduct n x y ^^^ (if y.testBit n then x <<< n else 0) = _
      rw [ih h, Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hm (Nat.pow_le_pow_right (by decide) h))]
      simp
    · rw [show m = n + 1 by omega]

private theorem poly_shift_right (n x y k : Nat) :
    polyProduct (n + k) x (y <<< k) = polyProduct n x y <<< k := by
  induction k with
  | zero => simp
  | succ k ih =>
    rw [Nat.add_succ, poly_step, Nat.shiftLeft_add y k 1]
    have h : ((y <<< k) <<< 1) >>> 1 = y <<< k := by
      simp [Nat.shiftRight_eq_div_pow, Nat.shiftLeft_eq]
    have hb : ((y <<< k) <<< 1).testBit 0 = false := by simp
    rw [h, ih, hb]
    simp only [Bool.false_eq_true, ite_false, Nat.zero_xor, ← Nat.shiftLeft_add]

private theorem poly_split (n k x y : Nat) :
    polyProduct (n + k) x y = polyProduct k x (y % 2 ^ k) ^^^
      (polyProduct n x (y >>> k) <<< k) := by
  have splitY : y % 2 ^ k ^^^ ((y >>> k) <<< k) = y := by
    apply Nat.eq_of_testBit_eq
    intro i
    simp only [Nat.testBit_xor, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft, Nat.testBit_shiftRight]
    by_cases h : i < k
    · simp [h, show ¬ k ≤ i by omega]
    · simp [h, show i ≥ k by omega, show k + (i - k) = i by omega]
  conv => lhs; rw [← splitY]
  rw [poly_xor_right, poly_shift_right, poly_width k (n + k) x _ (Nat.mod_lt _ (Nat.two_pow_pos _)) (by omega)]

private theorem poly_lt (n m x y : Nat) (hx : x < 2 ^ m) : polyProduct n x y < 2 ^ (m + n - 1) := by
  apply ChaChaGhashAesProofs.xsum_lt
  intro j hj
  split
  · rw [Nat.shiftLeft_eq, show m + n - 1 = m + j + (n - 1 - j) by omega, Nat.pow_add]
    calc
      x * 2 ^ j < 2 ^ m * 2 ^ j := Nat.mul_lt_mul_of_pos_right hx (Nat.two_pow_pos _)
      _ ≤ 2 ^ (m + j) * 2 ^ (n - 1 - j) := by
        rw [Nat.pow_add]
        exact Nat.le_mul_of_pos_right _ (Nat.two_pow_pos _)
  · exact Nat.two_pow_pos _

/-! ### The radix-eight 32-by-16 leaf -/

/-- A base-eight digit, using blocks of three binary coefficients. -/
private def digit8 (x i : Nat) : Nat := (x / 8 ^ i) % 8

private theorem digit8_succ (x i : Nat) : digit8 x (i + 1) = digit8 (x / 8) i := by
  simp only [digit8, Nat.div_div_eq_div_mul, Nat.pow_succ, Nat.mul_comm (8 ^ i) 8]

private theorem digit8_add (x y : Nat) (h : ∀ i, digit8 x i + digit8 y i < 8) (i : Nat) :
    digit8 (x + y) i = digit8 x i + digit8 y i := by
  have h0 : x % 8 + y % 8 < 8 := by simpa [digit8] using h 0
  induction i generalizing x y with
  | zero => simp [digit8, Nat.add_mod x y 8, Nat.mod_eq_of_lt h0]
  | succ i ih =>
    have hd : (x + y) / 8 = x / 8 + y / 8 := by omega
    rw [digit8_succ, digit8_succ, digit8_succ, hd]
    exact ih _ _ (fun j => by simpa only [← digit8_succ] using h (j + 1)) (h (1 : Nat))

private theorem digit8_shl_zero (x : Nat) : digit8 (x <<< 3) 0 = 0 := by
  rw [Nat.shiftLeft_eq]
  simp [digit8]

private theorem digit8_shl_succ (x i : Nat) : digit8 (x <<< 3) (i + 1) = digit8 x i := by
  rw [digit8_succ, Nat.shiftLeft_eq]
  simp

private theorem bit_digit8 (x i : Nat) :
    x.testBit (3 * i) = decide (digit8 x i % 2 = 1) := by
  rw [Nat.testBit_eq_decide_div_mod_eq, digit8, Nat.pow_mul, Nat.mod_mod_of_dvd _ (by decide : 2 ∣ 8)]

private theorem poly_radix_step (n x y : Nat) (hy : y % 8 ≤ 1) :
    polyProduct (3 * (n + 1)) x y =
      (if y % 8 = 1 then x else 0) ^^^ (polyProduct (3 * n) x (y / 8) <<< 3) := by
  have h0 : y.testBit 0 = decide (y % 8 = 1) := by
    rw [Nat.testBit_zero]
    by_cases h : y % 8 = 1
    · simp [h, show y % 2 = 1 by omega]
    · simp [h, show y % 2 = 0 by omega]
  have h1 : (y >>> 1).testBit 0 = false := by
    rw [Nat.testBit_shiftRight, Nat.testBit_eq_decide_div_mod_eq]
    exact decide_eq_false (by omega)
  have h2 : ((y >>> 1) >>> 1).testBit 0 = false := by
    rw [Nat.testBit_shiftRight, Nat.testBit_shiftRight, Nat.testBit_eq_decide_div_mod_eq]
    exact decide_eq_false (by omega)
  rw [show 3 * (n + 1) = 3 * n + 1 + 1 + 1 by omega, poly_step, poly_step, poly_step, h0, h1, h2]
  simp [Nat.shiftRight_add, ← Nat.shiftLeft_add, Nat.shiftRight_eq_div_pow, Nat.div_div_eq_div_mul]

/-- The radix-eight multiplication has at most `n` summands in each digit. For `n < 8`, each
digit retains its parity independently, exactly the corresponding carry-less coefficient. -/
private theorem radix_product (n x y : Nat) (hn : n < 8) (hy : y < 8 ^ n)
    (sx : ∀ i, digit8 x i ≤ 1) (sy : ∀ i, digit8 y i ≤ 1) :
    (∀ i, digit8 (x * y) i ≤ n) ∧
    (∀ i, (x * y).testBit (3 * i) = (polyProduct (3 * n) x y).testBit (3 * i)) := by
  induction n generalizing y with
  | zero =>
    have : y = 0 := by simpa using hy
    subst y
    simp [poly_zero_right, digit8]
  | succ n ih =>
    have hy0 : y % 8 ≤ 1 := by simpa [digit8] using sy 0
    have hy' : y / 8 < 8 ^ n := by
      rw [Nat.div_lt_iff_lt_mul (by decide), ← Nat.pow_succ]
      exact hy
    obtain ⟨hb, he⟩ := ih (y / 8) (by omega) hy' (fun i => digit8_succ y i ▸ sy (i + 1))
    let lo := if y % 8 = 1 then x else 0
    let hi := (x * (y / 8)) <<< 3
    let ph := polyProduct (3 * n) x (y / 8) <<< 3
    have hm : x * y = lo + hi := by
      have e : y = y % 8 + 8 * (y / 8) := by omega
      conv => lhs; rw [e]
      simp only [lo, hi, Nat.mul_add, Nat.shiftLeft_eq, Nat.reducePow]
      have en : x * (8 * (y / 8)) = x * (y / 8) * 8 := by ac_rfl
      rw [en]
      by_cases h : y % 8 = 1
      · simp [h]
      · simp [h, show y % 8 = 0 by omega]
    have hl (i : Nat) : digit8 lo i ≤ 1 := by
      by_cases h : y % 8 = 1
      · simpa only [lo, h, ite_true] using sx i
      · simp [lo, h, digit8]
    have hh (i : Nat) : digit8 hi i ≤ n := by
      cases i with
      | zero => simp [hi, digit8_shl_zero]
      | succ i => simpa only [hi, digit8_shl_succ] using hb i
    have hbit (i : Nat) : hi.testBit (3 * i) = ph.testBit (3 * i) := by
      cases i with
      | zero => simp [hi, ph]
      | succ i =>
        simp only [hi, ph, Nat.testBit_shiftLeft, show 3 ≤ 3 * (i + 1) by omega,
          decide_true, Bool.true_and, show 3 * (i + 1) - 3 = 3 * i by omega, he]
    have hd i := digit8_add lo hi (fun j => by have := hl j; have := hh j; omega) i
    refine ⟨fun i => ?_, fun i => ?_⟩
    · rw [hm, hd]; have := hl i; have := hh i; omega
    · rw [hm, poly_radix_step _ _ _ hy0]
      change (lo + hi).testBit (3 * i) = (lo ^^^ ph).testBit (3 * i)
      rw [Nat.testBit_xor, ← hbit, bit_digit8, hd, bit_digit8 lo, bit_digit8 hi]
      generalize digit8 lo i = a
      generalize digit8 hi i = b
      have parity (z : Nat) : z % 2 = 0 ∨ z % 2 = 1 := by omega
      rcases parity a with ha | ha <;> rcases parity b with hb | hb <;>
        simp [Nat.add_mod a b 2, ha, hb]

/-- Mask of the binary coefficient positions congruent to `r` modulo three. -/
private def stripeMask (r : Nat) : Nat → Nat
  | 0 => 0
  | w + 1 => stripeMask r w ^^^ (if w % 3 = r then 2 ^ w else 0)

private theorem stripeMask_bit (w r k : Nat) :
    (stripeMask r w).testBit k = (decide (k < w) && decide (k % 3 = r)) := by
  induction w with
  | zero => simp [stripeMask]
  | succ w ih =>
    rw [stripeMask, Nat.testBit_xor, ih]
    have hb : (if w % 3 = r then 2 ^ w else 0).testBit k =
        (decide (w % 3 = r) && decide (w = k)) := by
      by_cases h : w % 3 = r <;> simp [h, Nat.testBit_two_pow]
    rw [hb]
    by_cases e : w = k
    · subst w
      simp
    · have h : (k < w + 1) = (k < w) := propext (by omega)
      simp [e, h]

private def stripe (w r x : Nat) : Nat := x &&& stripeMask r w

private theorem stripe_bit (w r x k : Nat) :
    (stripe w r x).testBit k = (x.testBit k && (decide (k < w) && decide (k % 3 = r))) := by
  rw [stripe, Nat.testBit_and, stripeMask_bit]

private theorem stripe_lt (w r x : Nat) : stripe w r x < 2 ^ w := by
  apply Nat.lt_pow_two_of_testBit
  intro k hk
  simp [stripe_bit, show ¬ k < w by omega]

private theorem stripe_xor (w r x y : Nat) : stripe w r (x ^^^ y) = stripe w r x ^^^ stripe w r y := by
  exact Nat.and_xor_distrib_right

private theorem stripe_split (w x : Nat) (hx : x < 2 ^ w) :
    stripe w 0 x ^^^ stripe w 1 x ^^^ stripe w 2 x = x := by
  apply Nat.eq_of_testBit_eq
  intro k
  simp only [Nat.testBit_xor, stripe_bit]
  by_cases h : k < w
  · have hr : k % 3 = 0 ∨ k % 3 = 1 ∨ k % 3 = 2 := by omega
    rcases hr with hr | hr | hr <;> cases x.testBit k <;> simp [h, hr]
  · have hb : x.testBit k = false := Nat.testBit_lt_two_pow
      (Nat.lt_of_lt_of_le hx (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [hb]

private theorem stripe_shift (w r x : Nat) (hr : r < 3) :
    ((stripe w r x >>> r) <<< r) = stripe w r x := by
  apply Nat.eq_of_testBit_eq
  intro k
  simp only [Nat.testBit_shiftLeft, Nat.testBit_shiftRight]
  by_cases hk : r ≤ k
  · simp [hk, show r + (k - r) = k by omega]
  · simp [hk, stripe_bit, show k % 3 ≠ r by omega]

private theorem stripe_shift_bit (w r x k : Nat) (hk : k % 3 ≠ 0) :
    (stripe w r x >>> r).testBit k = false := by
  simp [Nat.testBit_shiftRight, stripe_bit, show (r + k) % 3 ≠ r by omega]

private theorem stripe_digits (w r x i : Nat) :
    digit8 (stripe w r x >>> r) i ≤ 1 := by
  suffices digit8 (stripe w r x >>> r) i < 2 ^ 1 by omega
  apply Nat.lt_pow_two_of_testBit
  intro k hk
  unfold digit8
  rw [show 8 ^ i = 2 ^ (3 * i) by rw [Nat.pow_mul]]
  change (((stripe w r x >>> r) / 2 ^ (3 * i)) % 2 ^ 3).testBit k = false
  rw [Nat.testBit_mod_two_pow, Nat.testBit_div_two_pow]
  by_cases h : k < 3
  · simp [h, stripe_shift_bit _ _ _ _ (by omega : (k + 3 * i) % 3 ≠ 0)]
  · simp [h]

private theorem stripe_poly_off (x y r s k : Nat) (hk : k % 3 ≠ (r + s) % 3) :
    (polyProduct 16 (stripe 32 r x) (stripe 16 s y)).testBit k = false := by
  unfold polyProduct
  rw [ChaChaGhashAesProofs.testBit_xsum]
  have hz : xsum (fun _ => 0) 16 = 0 := by decide
  rw [xsum_congr _ (fun _ => 0) _ ?_, hz, Nat.zero_testBit]
  intro j _
  by_cases hs : j % 3 = s
  · by_cases ht : (stripe 16 s y).testBit j
    · rw [ite_eq_left ht, Nat.testBit_shiftLeft]
      by_cases h : j ≤ k
      · have hr : (k - j) % 3 ≠ r := by omega
        simp [stripe_bit, hr]
      · simp [h]
    · simp [ht]
  · simp [stripe_bit, hs]

/-- A stripe of the ordinary integer product retains the carry-less terms of that residue.
The right input has at most six base-eight digits after its residue shift. -/
private theorem stripe_product (x y r s : Nat) (hr : r < 3) (hs : s < 3) :
    stripe 48 ((r + s) % 3) (stripe 32 r x * stripe 16 s y) =
      polyProduct 16 (stripe 32 r x) (stripe 16 s y) := by
  apply Nat.eq_of_testBit_eq
  intro k
  by_cases hk : k % 3 = (r + s) % 3
  · by_cases hw : k < 48
    · simp only [stripe_bit, hk, hw, decide_true, Bool.and_true]
      let a := stripe 32 r x >>> r
      let b := stripe 16 s y >>> s
      have ha : a <<< r = stripe 32 r x := stripe_shift _ _ _ hr
      have hb : b <<< s = stripe 16 s y := stripe_shift _ _ _ hs
      have hbnd : b < 8 ^ 6 := by
        unfold b
        rw [Nat.shiftRight_eq_div_pow]
        exact Nat.lt_trans (Nat.lt_of_le_of_lt (Nat.div_le_self ..) (stripe_lt 16 s y)) (by decide)
      have e := (radix_product 6 a b (by decide) hbnd
        (stripe_digits _ _ _) (stripe_digits _ _ _)).2
      rw [← ha, ← hb, ← poly_width 16 (18 + s) _ _ (show b <<< s < 2 ^ 16 by rw [hb]; exact stripe_lt 16 s y) (by omega),
        poly_shift_right, poly_shift_left, ← Nat.shiftLeft_add]
      have hm : (a <<< r) * (b <<< s) = (a * b) <<< (r + s) := by
        simp only [Nat.shiftLeft_eq, Nat.pow_add]
        ac_rfl
      rw [hm]
      by_cases h : r + s ≤ k
      · have he : k - (r + s) = 3 * ((k - (r + s)) / 3) := by omega
        simp only [Nat.testBit_shiftLeft, h, decide_true, Bool.true_and]
        rw [he]
        exact e _
      · simp [Nat.testBit_shiftLeft, h]
    · have hp : polyProduct 16 (stripe 32 r x) (stripe 16 s y) < 2 ^ 47 :=
        poly_lt _ _ _ _ (stripe_lt 32 r x)
      have hpk : (polyProduct 16 (stripe 32 r x) (stripe 16 s y)).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hp (Nat.pow_le_pow_right (by decide) (by omega)))
      simp [stripe_bit, hw, hpk]
  · simp [stripe_bit, hk, stripe_poly_off _ _ _ _ _ hk]

private theorem stripe_or_three (a b c : Nat) :
    stripe 48 0 a ||| stripe 48 1 b ||| stripe 48 2 c =
      stripe 48 0 a ^^^ stripe 48 1 b ^^^ stripe 48 2 c := by
  apply Nat.eq_of_testBit_eq
  intro k
  simp only [Nat.testBit_or, Nat.testBit_xor, stripe_bit]
  have hr : k % 3 = 0 ∨ k % 3 = 1 ∨ k % 3 = 2 := by omega
  rcases hr with hr | hr | hr <;> simp [hr]

private theorem stripe_product_join (x y : Nat) (hx : x < 2 ^ 32) (hy : y < 2 ^ 16) :
    let xa := stripe 32 0 x
    let xb := stripe 32 1 x
    let xc := stripe 32 2 x
    let ya := stripe 16 0 y
    let yb := stripe 16 1 y
    let yc := stripe 16 2 y
    stripe 48 0 (xa * ya ^^^ xb * yc ^^^ xc * yb) |||
      stripe 48 1 (xa * yb ^^^ xb * ya ^^^ xc * yc) |||
      stripe 48 2 (xa * yc ^^^ xb * yb ^^^ xc * ya) = polyProduct 16 x y := by
  dsimp only
  rw [stripe_or_three]
  simp only [stripe_xor,
    stripe_product x y 0 0 (by decide) (by decide),
    stripe_product x y 1 2 (by decide) (by decide),
    stripe_product x y 2 1 (by decide) (by decide),
    stripe_product x y 0 1 (by decide) (by decide),
    stripe_product x y 1 0 (by decide) (by decide),
    stripe_product x y 2 2 (by decide) (by decide),
    stripe_product x y 0 2 (by decide) (by decide),
    stripe_product x y 1 1 (by decide) (by decide),
    stripe_product x y 2 0 (by decide) (by decide)]
  conv => rhs; rw [← stripe_split 32 x hx, ← stripe_split 16 y hy]
  simp only [poly_xor_left, poly_xor_right]
  ac_rfl

private theorem leaf_mul_bound (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 16) : a * b < 2 ^ 48 := by
  exact Nat.mul_lt_mul_of_lt_of_lt (c := 2 ^ 32) (d := 2 ^ 16) ha hb

private theorem leaf_mul_cast (a b : Nat) (ha : a < 2 ^ 32) (hb : b < 2 ^ 16) :
    aFxMulInt (a : Int) (b : Int) = (a * b : Nat) := by
  have := leaf_mul_bound a b ha hb
  exact mul_nat _ _ (by omega) (by omega) (by omega)

private theorem leaf_and_cast (a b : Nat) (ha : a < 2 ^ 48) (hb : b < 2 ^ 48) :
    aFxAndInt (a : Int) (b : Int) = (a &&& b : Nat) := and_nat _ _ (by omega) (by omega)

private theorem leaf_xor_cast (a b : Nat) (ha : a < 2 ^ 48) (hb : b < 2 ^ 48) :
    aFxXorInt (a : Int) (b : Int) = (a ^^^ b : Nat) := xor_nat _ _ (by omega) (by omega)

private theorem leaf_or_cast (a b : Nat) (ha : a < 2 ^ 48) (hb : b < 2 ^ 48) :
    aFxOrInt (a : Int) (b : Int) = (a ||| b : Nat) := or_nat _ _ (by omega) (by omega)

private theorem clmul_leaf_stripe (x y : Nat) (hx : x < 2 ^ 32) (hy : y < 2 ^ 16) :
    clmul_32x16_typed (stripe 32 0 x : Int) (stripe 32 1 x : Int) (stripe 32 2 x : Int) (y : Int) =
      (polyProduct 16 x y : Int) := by
  have hy48 : y < 2 ^ 48 := by omega
  have e0 : aFxAndInt (y : Int) 37449 = (stripe 16 0 y : Int) := leaf_and_cast _ 37449 hy48 (by decide)
  have e1 : aFxAndInt (y : Int) 9362 = (stripe 16 1 y : Int) := leaf_and_cast _ 9362 hy48 (by decide)
  have e2 : aFxAndInt (y : Int) 18724 = (stripe 16 2 y : Int) := leaf_and_cast _ 18724 hy48 (by decide)
  have eo0 (a : Nat) (ha : a < 2 ^ 48) :
      aFxAndInt (a : Int) 40210710958665 = (stripe 48 0 a : Int) := leaf_and_cast _ 40210710958665 ha (by decide)
  have eo1 (a : Nat) (ha : a < 2 ^ 48) :
      aFxAndInt (a : Int) 80421421917330 = (stripe 48 1 a : Int) := leaf_and_cast _ 80421421917330 ha (by decide)
  have eo2 (a : Nat) (ha : a < 2 ^ 48) :
      aFxAndInt (a : Int) 160842843834660 = (stripe 48 2 a : Int) := leaf_and_cast _ 160842843834660 ha (by decide)
  simp only [clmul_32x16_typed, e0, e1, e2, leaf_mul_cast _ _ (stripe_lt 32 ..) (stripe_lt 16 ..)]
  simp (disch := (repeat' first
      | apply stripe_lt
      | apply leaf_mul_bound
      | apply Nat.xor_lt_two_pow
      | apply Nat.or_lt_two_pow))
    only [leaf_xor_cast, eo0, eo1, eo2, leaf_or_cast]
  exact congrArg (fun n : Nat => (n : Int)) (stripe_product_join x y hx hy)

/-- The extracted radix-eight leaf computes all 47 coefficients of a 32-by-16 carry-less product.
The three pre-masked first arguments are the coefficient stripes of the same input. -/
theorem clmul_32x16_exact (x y : Nat) (hx : x < 2 ^ 32) (hy : y < 2 ^ 16) :
    clmul_32x16_typed ((x &&& 1227133513 : Nat) : Int) ((x &&& 2454267026 : Nat) : Int)
      ((x &&& 613566756 : Nat) : Int) (y : Int) = (polyProduct 16 x y : Int) :=
  clmul_leaf_stripe x y hx hy

/-! ### Word assembly and Karatsuba -/

private theorem shr_bound (w k x : Nat) (hx : x < 2 ^ (w + k)) : x >>> k < 2 ^ w := by
  rwa [Nat.shiftRight_eq_div_pow, Nat.div_lt_iff_lt_mul (Nat.two_pow_pos _), ← Nat.pow_add]

private theorem shr_shl_cancel (x k : Nat) : (x <<< k) >>> k = x := by
  simp [Nat.shiftLeft_eq, Nat.shiftRight_eq_div_pow, Nat.two_pow_pos]

private theorem shift_16_32 (x : Nat) : (x <<< 16) >>> 32 = x >>> 16 := by
  calc
    _ = ((x <<< 16) >>> 16) >>> 16 := Nat.shiftRight_add _ _ _
    _ = _ := by rw [shr_shl_cancel]

/-- The leaf calls and product-word assembly that are inlined by the extractor. -/
private def clmul32Words (x y : Int) : Int × Int :=
  let xa := aFxAndInt x 1227133513
  let xb := aFxAndInt x 2454267026
  let xc := aFxAndInt x 613566756
  let lo := clmul_32x16_typed xa xb xc (aFxAndInt y 65535)
  let hi := clmul_32x16_typed xa xb xc (aFxShrInt y 16)
  (aFxAndInt (aFxXorInt lo (aFxShlInt hi 16)) 4294967295,
    aFxXorInt (aFxShrInt hi 16) (aFxShrInt lo 32))

private theorem clmul32Words_exact (x y : Nat) (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    clmul32Words (x : Int) (y : Int) =
      ((pword (polyProduct 32 x y) 0 : Int), (pword (polyProduct 32 x y) 1 : Int)) := by
  have exa : aFxAndInt (x : Int) 1227133513 = (stripe 32 0 x : Int) :=
    leaf_and_cast x 1227133513 (by omega) (by decide)
  have exb : aFxAndInt (x : Int) 2454267026 = (stripe 32 1 x : Int) :=
    leaf_and_cast x 2454267026 (by omega) (by decide)
  have exc : aFxAndInt (x : Int) 613566756 = (stripe 32 2 x : Int) :=
    leaf_and_cast x 613566756 (by omega) (by decide)
  have elo : aFxAndInt (y : Int) 65535 = ((y % 2 ^ 16 : Nat) : Int) := by
    rw [← Nat.and_two_pow_sub_one_eq_mod]
    exact leaf_and_cast y 65535 (by omega) (by decide)
  have ehi : aFxShrInt (y : Int) 16 = ((y >>> 16 : Nat) : Int) :=
    shr_nat y 16 (by omega) (by decide)
  let lo := polyProduct 16 x (y % 2 ^ 16)
  let hi := polyProduct 16 x (y >>> 16)
  have hlo : lo < 2 ^ 47 := poly_lt _ _ _ _ hx
  have hhi : hi < 2 ^ 47 := poly_lt _ _ _ _ hx
  have heq : polyProduct 32 x y = lo ^^^ (hi <<< 16) := poly_split 16 16 x y
  simp only [clmul32Words, exa, exb, exc, elo, ehi, clmul_leaf_stripe _ _ hx (Nat.mod_lt _ (by decide)),
    clmul_leaf_stripe _ _ hx (shr_bound 16 16 y hy), heq]
  congr 1
  · change aFxAndInt (aFxXorInt (lo : Int) (aFxShlInt (hi : Int) 16)) 4294967295 =
      (maskW (lo ^^^ (hi <<< 16)) : Int)
    have es : toU61 (aFxShlInt (hi : Int) 16) = (hi <<< 16) % 2 ^ 61 := by
      change toU61 (aFxShlInt (hi : Int) ((16 : Nat) : Int)) = _
      simpa only [Nat.mod_eq_of_lt (by omega : hi < 2 ^ 61)] using low_shl hi 16 (by decide)
    simp only [and_mask32_toU61, low_xor, nat_mod61 lo, Nat.mod_eq_of_lt (by omega : lo < 2 ^ 61),
      es, Nat.and_xor_distrib_right, mod61_and_mask32, maskW, Int.ofNat_eq_natCast]
  · change aFxXorInt (aFxShrInt (hi : Int) 16) (aFxShrInt (lo : Int) 32) =
      (maskW ((lo ^^^ (hi <<< 16)) >>> 32) : Int)
    have hl : lo >>> 32 < 2 ^ 32 := shr_bound 32 32 lo (by omega)
    have hh : hi >>> 16 < 2 ^ 32 := shr_bound 32 16 hi (by omega)
    have sl : aFxShrInt (lo : Int) 32 = ((lo >>> 32 : Nat) : Int) :=
      shr_nat _ _ (by omega) (by decide)
    have sh : aFxShrInt (hi : Int) 16 = ((hi >>> 16 : Nat) : Int) :=
      shr_nat _ _ (by omega) (by decide)
    rw [sl, sh, cast_xor _ _ hh hl, Nat.shiftRight_xor_distrib, shift_16_32,
      maskW, mask32, Nat.mod_eq_of_lt (Nat.xor_lt_two_pow hl hh), Nat.xor_comm]

/-- Both limbs of the extracted 32-by-32 product, on all 32-bit operands. -/
theorem clmul_32x32_word_exact (i x y : Nat) (hi : i < 2) (hx : x < 2 ^ 32) (hy : y < 2 ^ 32) :
    clmul_32x32_word_typed (i : Int) (x : Int) (y : Int) =
      (((polyProduct 32 x y >>> (32 * i)) &&& 4294967295 : Nat) : Int) := by
  have ex := clmul32Words_exact x y hx hy
  have h : i = 0 ∨ i = 1 := by omega
  rcases h with rfl | rfl
  · change (clmul32Words (x : Int) (y : Int)).1 = _
    exact congrArg Prod.fst ex
  · change (clmul32Words (x : Int) (y : Int)).2 = _
    exact congrArg Prod.snd ex

private def join (k lo hi : Nat) : Nat := lo ^^^ (hi <<< k)

private theorem join_mod (k lo hi : Nat) (h : lo < 2 ^ k) : join k lo hi % 2 ^ k = lo := by
  apply Nat.eq_of_testBit_eq
  intro i
  simp only [join, Nat.testBit_mod_two_pow, Nat.testBit_xor, Nat.testBit_shiftLeft]
  by_cases hi : i < k
  · simp [hi, show ¬ k ≤ i by omega]
  · have hb : lo.testBit i = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le h (Nat.pow_le_pow_right (by decide) (by omega)))
    simp [hi, hb]

private theorem join_shr (k lo hi : Nat) (h : lo < 2 ^ k) : join k lo hi >>> k = hi := by
  rw [join, Nat.shiftRight_xor_distrib, shr_shl_cancel, Nat.shiftRight_eq_div_pow, Nat.div_eq_of_lt h, Nat.zero_xor]

private theorem join_lt (k lo hi : Nat) (hl : lo < 2 ^ k) (hh : hi < 2 ^ k) : join k lo hi < 2 ^ (k + k) :=
  Nat.xor_lt_two_pow (Nat.lt_of_lt_of_le hl (Nat.pow_le_pow_right (by decide) (by omega))) (ChaChaGhashAesProofs.shl_lt _ _ _ hh)

private theorem join_xor (k a b c d : Nat) : join k (a ^^^ b) (c ^^^ d) = join k a c ^^^ join k b d := by
  simp only [join, Nat.shiftLeft_xor_distrib]
  ac_rfl

/-- Karatsuba in coefficient order, valid independently of the size of the extracted limbs. -/
private theorem poly_karatsuba (k a b c d : Nat) (hc : c < 2 ^ k) :
    let lo := polyProduct k a c
    let hi := polyProduct k b d
    let mid := polyProduct k (a ^^^ b) (c ^^^ d)
    polyProduct (k + k) (join k a b) (join k c d) =
      lo ^^^ ((mid ^^^ (lo ^^^ hi)) <<< k) ^^^ (hi <<< (k + k)) := by
  dsimp only
  rw [poly_split, join_mod _ _ _ hc, join_shr _ _ _ hc]
  simp only [join, poly_xor_left, poly_xor_right, poly_shift_left, Nat.shiftLeft_xor_distrib, ← Nat.shiftLeft_add]
  have h (l u v r : Nat) : (l ^^^ u) ^^^ (v ^^^ r) ^^^ (l ^^^ r) = v ^^^ u := by
    calc
      _ = (v ^^^ u) ^^^ (l ^^^ l) ^^^ (r ^^^ r) := by ac_rfl
      _ = _ := by simp
  rw [h]
  ac_rfl

private theorem pword_shl (p k i : Nat) :
    pword (p <<< (32 * k)) i = if k ≤ i then pword p (i - k) else 0 := by
  apply Nat.eq_of_testBit_eq
  intro j
  by_cases hk : k ≤ i
  · simp only [hk, ite_true, pword, maskW, mask32, Nat.testBit_mod_two_pow, Nat.testBit_shiftRight,
      Nat.testBit_shiftLeft, show 32 * k ≤ 32 * i + j by omega, decide_true, Bool.true_and,
      show 32 * i + j - 32 * k = 32 * (i - k) + j by omega]
  · rw [ite_eq_right hk]
    simp only [pword, maskW, mask32, Nat.testBit_mod_two_pow, Nat.testBit_shiftRight, Nat.testBit_shiftLeft,
      Nat.zero_testBit]
    by_cases hj : j < 32
    · simp [show ¬ 32 * k ≤ 32 * i + j by omega]
    · simp [hj]

private theorem pword_zero_above (p n i : Nat) (hp : p < 2 ^ (32 * n)) (hi : n ≤ i) : pword p i = 0 := by
  have h : p < 2 ^ (32 * i) := Nat.lt_of_lt_of_le hp (Nat.pow_le_pow_right (by decide) (by omega))
  simp [pword, maskW, Nat.shiftRight_eq_div_pow, Nat.div_eq_of_lt h]

/-- Select a limb of the Karatsuba reconstruction. Each limb function covers two halves. -/
private def karatsubaWord (n : Nat) (lo hi mid : Nat → Int) (i : Nat) : Int :=
  if i < n then lo i
  else if i < 2 * n then
    aFxXorInt (lo i) (aFxXorInt (mid (i - n)) (aFxXorInt (lo (i - n)) (hi (i - n))))
  else if i < 3 * n then
    aFxXorInt (hi (i - 2 * n)) (aFxXorInt (mid (i - n)) (aFxXorInt (lo (i - n)) (hi (i - n))))
  else hi (i - 2 * n)

private theorem karatsubaWord_exact (n i lo hi mid : Nat) (l h m : Nat → Int) (hi' : i < 4 * n)
    (hlo : lo < 2 ^ (32 * (2 * n))) (hhi : hi < 2 ^ (32 * (2 * n))) (hmid : mid < 2 ^ (32 * (2 * n)))
    (el : ∀ j, j < 2 * n → l j = (pword lo j : Int))
    (eh : ∀ j, j < 2 * n → h j = (pword hi j : Int))
    (em : ∀ j, j < 2 * n → m j = (pword mid j : Int)) :
    karatsubaWord n l h m i =
      (pword (lo ^^^ ((mid ^^^ (lo ^^^ hi)) <<< (32 * n)) ^^^ (hi <<< (32 * (2 * n)))) i : Int) := by
  rw [pword_xor, pword_xor, pword_shl, pword_shl]
  by_cases h1 : i < n
  · simp [karatsubaWord, h1, show ¬ n ≤ i by omega, show ¬ 2 * n ≤ i by omega, el i (by omega : i < 2 * n)]
  · by_cases h2 : i < 2 * n
    · have il : i - n < 2 * n := by omega
      simp (disch := repeat' first | apply pword_lt | apply Nat.xor_lt_two_pow)
        only [karatsubaWord, h1, h2, ite_false, ite_true, show n ≤ i by omega, show ¬ 2 * n ≤ i by omega,
          el i h2, el (i - n) il, eh (i - n) il, em (i - n) il, Nat.xor_zero, pword_xor, cast_xor]
    · have hz := pword_zero_above _ _ _ hlo (by omega : 2 * n ≤ i)
      by_cases h3 : i < 3 * n
      · have im : i - n < 2 * n := by omega
        have ih : i - 2 * n < 2 * n := by omega
        simp (disch := repeat' first | apply pword_lt | apply Nat.xor_lt_two_pow)
          only [karatsubaWord, h1, h2, h3, ite_false, ite_true, show n ≤ i by omega, show 2 * n ≤ i by omega,
            em (i - n) im, el (i - n) im, eh (i - n) im, eh (i - 2 * n) ih, hz, Nat.zero_xor, pword_xor, cast_xor]
        rw [Nat.xor_comm]
      · have ih : i - 2 * n < 2 * n := by omega
        have im : 2 * n ≤ i - n := by omega
        simp [karatsubaWord, h1, h2, h3, show n ≤ i by omega, show 2 * n ≤ i by omega, eh _ ih, hz,
          pword_xor, pword_zero_above _ _ _ hlo im, pword_zero_above _ _ _ hhi im, pword_zero_above _ _ _ hmid im]

private def clmul64Reconstructed (i : Nat) (a b c d : Int) : Int :=
  karatsubaWord 1
    (fun j => clmul_32x32_word_typed (j : Int) a c)
    (fun j => clmul_32x32_word_typed (j : Int) b d)
    (fun j => clmul_32x32_word_typed (j : Int) (aFxXorInt a b) (aFxXorInt c d)) i

private theorem clmul64_reconstructed (i : Nat) (a b c d : Int) (hi : i < 4) :
    clmul_64x64_word_typed (i : Int) b a d c = clmul64Reconstructed i a b c d := by
  have h : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 := by omega
  rcases h with rfl | rfl | rfl | rfl <;> rfl

private theorem clmul64Word_eq (i a b c d : Nat) (hi : i < 4)
    (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) (hc : c < 2 ^ 32) (hd : d < 2 ^ 32) :
    clmul_64x64_word_typed (i : Int) (b : Int) (a : Int) (d : Int) (c : Int) =
      (pword (polyProduct 64 (join 32 a b) (join 32 c d)) i : Int) := by
  rw [clmul64_reconstructed _ _ _ _ _ hi, clmul64Reconstructed, poly_karatsuba 32 _ _ _ _ hc,
    cast_xor _ _ ha hb, cast_xor _ _ hc hd]
  apply karatsubaWord_exact 1
  · exact hi
  · exact Nat.lt_trans (poly_lt 32 32 _ _ ha) (by decide)
  · exact Nat.lt_trans (poly_lt 32 32 _ _ hb) (by decide)
  · exact Nat.lt_trans (poly_lt 32 32 _ _ (Nat.xor_lt_two_pow ha hb)) (by decide)
  · exact fun j hj => clmul_32x32_word_exact j a c hj ha hc
  · exact fun j hj => clmul_32x32_word_exact j b d hj hb hd
  · exact fun j hj => clmul_32x32_word_exact j _ _ hj (Nat.xor_lt_two_pow ha hb) (Nat.xor_lt_two_pow hc hd)

/-- Each of the four words of the extracted 64-by-64 Karatsuba product, least significant first. -/
theorem clmul_64x64_word_exact (i a b c d : Nat) (hi : i < 4)
    (ha : a < 2 ^ 32) (hb : b < 2 ^ 32) (hc : c < 2 ^ 32) (hd : d < 2 ^ 32) :
    clmul_64x64_word_typed (i : Int) (b : Int) (a : Int) (d : Int) (c : Int) =
      (((polyProduct 64 (a ^^^ (b <<< 32)) (c ^^^ (d <<< 32)) >>> (32 * i)) &&& 4294967295 : Nat) : Int) :=
  clmul64Word_eq i a b c d hi ha hb hc hd

/-! ### The inlined 128-by-128 product and reduction -/

/-- Select a little-endian word of the extracted GHASH product from two big-endian limb tuples. -/
def ghashProductWord (i : Nat) (a0 a1 a2 a3 b0 b1 b2 b3 : Int) : Int :=
  karatsubaWord 2
    (fun j => clmul_64x64_word_typed (j : Int) a2 a3 b2 b3)
    (fun j => clmul_64x64_word_typed (j : Int) a0 a1 b0 b1)
    (fun j => clmul_64x64_word_typed (j : Int)
      (aFxXorInt a0 a2) (aFxXorInt a1 a3) (aFxXorInt b0 b2) (aFxXorInt b1 b3)) i

private theorem ghashWord_reconstructed (i a0 a1 a2 a3 b0 b1 b2 b3 : Int) :
    ghash_mul_word_typed i a0 a1 a2 a3 b0 b1 b2 b3 =
      ghash_reduce_word_typed i
        (ghashProductWord 0 a0 a1 a2 a3 b0 b1 b2 b3) (ghashProductWord 1 a0 a1 a2 a3 b0 b1 b2 b3)
        (ghashProductWord 2 a0 a1 a2 a3 b0 b1 b2 b3) (ghashProductWord 3 a0 a1 a2 a3 b0 b1 b2 b3)
        (ghashProductWord 4 a0 a1 a2 a3 b0 b1 b2 b3) (ghashProductWord 5 a0 a1 a2 a3 b0 b1 b2 b3)
        (ghashProductWord 6 a0 a1 a2 a3 b0 b1 b2 b3) (ghashProductWord 7 a0 a1 a2 a3 b0 b1 b2 b3) := rfl

private theorem join_pword_pair (p i : Nat) :
    join 32 (pword p i) (pword p (i + 1)) = (p >>> (32 * i)) % 2 ^ 64 := by
  apply Nat.eq_of_testBit_eq
  intro j
  simp only [join, pword, maskW, mask32, Nat.testBit_xor, Nat.testBit_shiftLeft, Nat.testBit_mod_two_pow,
    Nat.testBit_shiftRight]
  by_cases h1 : j < 32
  · simp [h1, show j < 64 by omega, show ¬ 32 ≤ j by omega]
  · by_cases h2 : j < 64
    · simp [h1, h2, show 32 ≤ j by omega, show j - 32 < 32 by omega, show 32 * (i + 1) + (j - 32) = 32 * i + j by omega]
    · simp [h1, h2, show ¬ j - 32 < 32 by omega]

private theorem join_four_words (p : Nat) (hp : p < 2 ^ 128) :
    join 64 (join 32 (pword p 0) (pword p 1)) (join 32 (pword p 2) (pword p 3)) = p := by
  rw [join_pword_pair p 0, join_pword_pair p 2]
  change join 64 (p % 2 ^ 64) ((p >>> 64) % 2 ^ 64) = p
  rw [Nat.mod_eq_of_lt (shr_bound 64 64 p hp)]
  apply Nat.eq_of_testBit_eq
  intro j
  simp only [join, Nat.testBit_xor, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft, Nat.testBit_shiftRight]
  by_cases hj : j < 64
  · simp [hj, show ¬ 64 ≤ j by omega]
  · simp [hj, show 64 ≤ j by omega, show 64 + (j - 64) = j by omega]

private theorem ghashProductWord_exact (i a b : Nat) (hi : i < 8) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    ghashProductWord i (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0) = (pword (polyProduct 128 a b) i : Int) := by
  let al := join 32 (pword a 0) (pword a 1)
  let ah := join 32 (pword a 2) (pword a 3)
  let bl := join 32 (pword b 0) (pword b 1)
  let bh := join 32 (pword b 2) (pword b 3)
  have ba : al < 2 ^ 64 := join_lt _ _ _ (pword_lt ..) (pword_lt ..)
  have bh' : ah < 2 ^ 64 := join_lt _ _ _ (pword_lt ..) (pword_lt ..)
  have bb : bl < 2 ^ 64 := join_lt _ _ _ (pword_lt ..) (pword_lt ..)
  have e : polyProduct 128 a b = polyProduct (64 + 64) (join 64 al ah) (join 64 bl bh) := by
    rw [show join 64 al ah = a from join_four_words a ha, show join 64 bl bh = b from join_four_words b hb]
  rw [e, poly_karatsuba _ _ _ _ _ bb]
  simp only [ghashProductWord, cast_xor _ _ (pword_lt ..) (pword_lt ..)]
  apply karatsubaWord_exact 2
  · exact hi
  · exact Nat.lt_trans (poly_lt 64 64 _ _ ba) (by decide)
  · exact Nat.lt_trans (poly_lt 64 64 _ _ bh') (by decide)
  · exact Nat.lt_trans (poly_lt 64 64 _ _ (Nat.xor_lt_two_pow ba bh')) (by decide)
  · intro j hj
    exact clmul64Word_eq j _ _ _ _ hj (pword_lt ..) (pword_lt ..) (pword_lt ..) (pword_lt ..)
  · intro j hj
    exact clmul64Word_eq j _ _ _ _ hj (pword_lt ..) (pword_lt ..) (pword_lt ..) (pword_lt ..)
  · intro j hj
    simp only [al, ah, bl, bh, ← join_xor, Nat.xor_comm (pword a 3), Nat.xor_comm (pword a 2),
      Nat.xor_comm (pword b 3), Nat.xor_comm (pword b 2)]
    exact clmul64Word_eq j _ _ _ _ hj
      (Nat.xor_lt_two_pow (pword_lt ..) (pword_lt ..)) (Nat.xor_lt_two_pow (pword_lt ..) (pword_lt ..))
      (Nat.xor_lt_two_pow (pword_lt ..) (pword_lt ..)) (Nat.xor_lt_two_pow (pword_lt ..) (pword_lt ..))

/-- Every word of the unreduced 128-by-128 product matches the carry-less coefficient
convolution on the NIST-ordered operand bits. -/
theorem ghash_product_word_exact (i a b : Nat) (hi : i < 8) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    let (a0, a1, a2, a3) := lanes a
    let (b0, b1, b2, b3) := lanes b
    ghashProductWord i a0 a1 a2 a3 b0 b1 b2 b3 =
      (((polyProduct 128 a b >>> (32 * i)) &&& 4294967295 : Nat) : Int) :=
  ghashProductWord_exact i a b hi ha hb

private theorem ghash_ext_lane (i : Int) (a b : Nat) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    (ghash_mul_word_typed i (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0)).toNat =
        ghashReduceLaneExt (polyProduct 128 a b) i := by
  rw [ghashWord_reconstructed]
  simp only [ghashProductWord_exact _ _ _ (by decide : 0 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 1 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 2 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 3 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 4 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 5 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 6 < 8) ha hb,
    ghashProductWord_exact _ _ _ (by decide : 7 < 8) ha hb]
  rfl

private theorem reduce_lane_lt (p : Nat) (i : Int) : ghashReduceLaneExt p i < 2 ^ 32 := by
  rw [reduceLane_exact, reduceLane, reduceWordSpec]
  split
  · exact Nat.xor_lt_two_pow (Nat.xor_lt_two_pow (shiftWord_lt ..) (taps_lt _ (maskW_lt _)))
      (taps_lt _ (shiftWord_lt ..))
  · split
    · exact Nat.xor_lt_two_pow (shiftWord_lt ..) (mixWord_lt _ _ (shiftWord_lt ..))
    · split <;> exact Nat.xor_lt_two_pow (shiftWord_lt ..) (mixWord_lt _ _ (shiftWord_lt ..))

private theorem pack_or_xor (a b k : Nat) (hb : b < 2 ^ k) :
    (a <<< k) ||| b = (a <<< k) ^^^ b := by
  apply Nat.eq_of_testBit_eq
  intro j
  simp only [Nat.testBit_or, Nat.testBit_xor, Nat.testBit_shiftLeft]
  by_cases h : k ≤ j
  · simp [Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hb (Nat.pow_le_pow_right (by decide) h))]
  · simp [h]

private theorem pack_reduction (a b c d : Nat) (hb : b < 2 ^ 32) (hc : c < 2 ^ 32) (hd : d < 2 ^ 32) :
    (a <<< 96) ||| (b <<< 64) ||| (c <<< 32) ||| d = ((a <<< 96 ^^^ b <<< 64) ^^^ c <<< 32) ^^^ d := by
  have hc' : (c <<< 32) ||| d < 2 ^ 64 :=
    Nat.or_lt_two_pow (ChaChaGhashAesProofs.shl_lt c 32 32 hc) (by omega)
  have hb' : (b <<< 64) ||| ((c <<< 32) ||| d) < 2 ^ 96 :=
    Nat.or_lt_two_pow (ChaChaGhashAesProofs.shl_lt b 64 32 hb) (by omega)
  rw [Nat.or_assoc ((a <<< 96) ||| (b <<< 64)) (c <<< 32) d,
    Nat.or_assoc (a <<< 96) (b <<< 64) ((c <<< 32) ||| d),
    pack_or_xor a _ 96 hb', pack_or_xor b _ 64 hc', pack_or_xor c d 32 hd,
    Nat.xor_assoc (a <<< 96 ^^^ b <<< 64) (c <<< 32) d,
    Nat.xor_assoc (a <<< 96) (b <<< 64) (c <<< 32 ^^^ d)]

/-- All eight words passed by the extracted multiplier to the reducer are the unreduced
carry-less product of the two NIST-ordered operands. -/
theorem ghash_mul_reduce_product (a b : Nat) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    ghashMulExt a b = ghashReduceExt (polyProduct 128 a b) := by
  change
    ((ghash_mul_word_typed 0 (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0)).toNat <<< 96) |||
    ((ghash_mul_word_typed 1 (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0)).toNat <<< 64) |||
    ((ghash_mul_word_typed 2 (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0)).toNat <<< 32) |||
    (ghash_mul_word_typed 3 (pword a 3) (pword a 2) (pword a 1) (pword a 0)
      (pword b 3) (pword b 2) (pword b 1) (pword b 0)).toNat = _
  simp only [ghash_ext_lane _ a b ha hb, ghashReduceExt]
  exact pack_reduction _ _ _ _ (reduce_lane_lt ..) (reduce_lane_lt ..) (reduce_lane_lt ..)

/-- On every pair of 128-bit NIST-ordered operands, the extracted GHASH result is the exact
remainder of their polynomial product modulo `x^128 + x^7 + x^2 + x + 1`. -/
theorem ghash_mul_exact (a b : Nat) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    ghashMulExt a b = rev128 (polyRemainder (polyProduct 128 a b)) := by
  rw [ghash_mul_reduce_product a b ha hb, ghash_reduce_exact _ (poly_lt 128 128 _ _ ha)]

private theorem poly_basis (n i j : Nat) (hj : j < n) : polyProduct n (2 ^ i) (2 ^ j) = 2 ^ (i + j) := by
  unfold polyProduct
  rw [ChaChaGhashAesProofs.xsum_single _ n j hj]
  · simp [Nat.testBit_two_pow, Nat.shiftLeft_eq, Nat.pow_add]
  · intro k _ hk
    simp [Nat.testBit_two_pow, Ne.symm hk]

private theorem reduce_poly_gfmul (a b : Nat) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    ghashReduceExt (polyProduct 128 a b) = gfmul a b := by
  open ChaChaGhashAesProofs (gf_xor_left gf_xor_right gf_zero_left gf_zero_right gf_pow_right
    mulXn_pow127 mulXn_add ONE128_eq) in
  have rz : ghashReduceExt 0 = 0 := by decide
  have plz (y : Nat) : polyProduct 128 0 y = 0 := by
    have h := poly_xor_left 128 0 0 y
    simpa using h
  have bl (i j : Nat) (hi : i < 128) (hj : j < 128) :
      ghashReduceExt (polyProduct 128 (2 ^ i) (2 ^ j)) = gfmul (2 ^ i) (2 ^ j) := by
    have he := ghash_reduce_monomial (254 - (i + j)) (by omega)
    rw [show 254 - (254 - (i + j)) = i + j by omega] at he
    have hi' : mulXn (127 - i) ONE128 = 2 ^ i := by
      rw [ONE128_eq, mulXn_pow127 _ (by omega), show 127 - (127 - i) = i by omega]
    rw [poly_basis _ _ _ hj, he, gf_pow_right _ _ (Nat.pow_lt_pow_right (by decide) hi) hj]
    conv => rhs; arg 2; rw [← hi']
    rw [← mulXn_add, show 127 - j + (127 - i) = 254 - (i + j) by omega]
  refine ChaChaGhashAesProofs.lin_ext (fun x => ghashReduceExt (polyProduct 128 x b))
    (fun x => gfmul x b) ?_ ?_ ?_ ?_ 128 ?_ a ha
  · intro x y
    rw [poly_xor_left, ghash_reduce_xor]
  · exact fun x y => gf_xor_left x y b
  · rw [plz, rz]
  · exact gf_zero_left b
  · intro i hi
    refine ChaChaGhashAesProofs.lin_ext (fun x => ghashReduceExt (polyProduct 128 (2 ^ i) x))
      (gfmul (2 ^ i)) ?_ ?_ ?_ ?_ 128 ?_ b hb
    · intro x y
      rw [poly_xor_right, ghash_reduce_xor]
    · exact gf_xor_right _
    · rw [poly_zero_right, rz]
    · exact gf_zero_right _
    · exact fun j hj => bl i j hi hj

/-- The extracted multiplier also agrees with NIST SP 800-38D Algorithm 1 for all pairs of
128-bit inputs. -/
theorem ghash_mul_eq_gfmul (a b : Nat) (ha : a < 2 ^ 128) (hb : b < 2 ^ 128) :
    ghashMulExt a b = gfmul a b := by
  rw [ghash_mul_reduce_product a b ha hb, reduce_poly_gfmul a b ha hb]

#print axioms wrap_id
#print axioms wrap_nat
#print axioms toU61_nat
#print axioms toU61_wrap
#print axioms add_nat
#print axioms sub_nat
#print axioms mul_nat
#print axioms and_nat
#print axioms or_nat
#print axioms xor_nat
#print axioms shl_nat
#print axioms shr_nat
#print axioms chacha20_qr_word_exact
#print axioms chacha20_qr_word_bounds
#print axioms chachaQrExt_eq_qr
#print axioms invQr_chachaQrExt
#print axioms chachaQrExt_invQr
#print axioms chachaQrExt_bijective
#print axioms chacha20_qr_word_rfc8439_2_1_1
#print axioms chacha_rounds_ext_eq
#print axioms chacha_rfc8439_2_3_2_ext
#print axioms bswap32_exact
#print axioms bswap32Nat_lt
#print axioms and_mask32_toU61
#print axioms shr128_word_exact
#print axioms shiftWord_lt
#print axioms mixWord_lt
#print axioms ghash_mix_exact
#print axioms clmul_32x16_left_zero
#print axioms clmul_32x16_right_zero
#print axioms clmul_32x32_left_zero
#print axioms clmul_32x32_right_zero
#print axioms ghash_mul_word_left_zero
#print axioms ghash_mul_word_right_zero
#print axioms ghash_ext_zero_left
#print axioms ghash_ext_zero_right
#print axioms ghash_gcm_case2
#print axioms ghash_gcm_case3
#print axioms ghash_gcm_case3_commuted
#print axioms ghash_all_ones
#print axioms ghash_degree254
#print axioms ghash_high_bit_is_one
#print axioms ghash_reduce_monomial128
#print axioms ghash_reduce_basis_table
#print axioms ghash_reduce_monomial
#print axioms shr128_word_bit
#print axioms ghash_reduce_xor
#print axioms ghash_reduce_exact
#print axioms clmul_32x16_exact
#print axioms clmul_32x32_word_exact
#print axioms clmul_64x64_word_exact
#print axioms ghash_product_word_exact
#print axioms ghash_mul_reduce_product
#print axioms ghash_mul_exact
#print axioms ghash_mul_eq_gfmul

end ChaChaGhashExtractedProof
