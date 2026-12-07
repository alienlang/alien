import ChaChaGhashExtracted
import ChaChaGhashAesProofs

/-
  Proofs over the alien-lean extraction of the live quarter-round macro in lib/exp/crypto.aln and the
  software GHASH arithmetic in lib/exp/crypto_hpke.aln. The ChaCha20 proof covers every u32 input,
  including the 61-bit fixnum bounds and both inverse laws. The 20-round composition uses the RFC
  round schedule from ChaChaGhashAesProofs; block I/O and round scheduling are not extracted.

  For GHASH, the extraction reduces every degree-at-most-254 polynomial product to its exact
  remainder modulo x^128 + x^7 + x^2 + x + 1 in NIST bit order. The proof uses a symbolic fixnum
  bridge and XOR-linearity to lift the 255 kernel-checked basis cases. The extracted multiplier
  has universal zero laws and kernel-checked NIST and boundary vectors, but the carry-less
  Karatsuba multiplication itself is not yet proved equivalent to the polynomial product for
  all operands. Thus the vectors do not imply universal field laws for the extracted multiplier.
-/

set_option maxRecDepth 100000
set_option linter.unusedSimpArgs false

namespace ChaChaGhashExtractedProof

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
  have e9 := or_nat _ _ h3 h4
  have e10 := or_nat _ _ (Nat.or_lt_two_pow h1 h2) (Nat.or_lt_two_pow h3 h4)
  simp only [Int.ofNat_eq_natCast, Int.cast_ofNat_Int] at e1 e2 e3 e4 e5 e6 e7 e8 e9 e10 ⊢
  simp only [e1, e2, e3, e4, e5, e6, e7, e8, e9, e10, Nat.or_assoc]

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

/-- All degree-at-most-254 products reduce exactly to the reflected polynomial remainder. The 255
basis checks extend to arbitrary inputs by the proved XOR-linearity of the extracted reducer. -/
theorem ghash_reduce_exact (p : Nat) (hp : p < 2 ^ 255) : ghashReduceExt p = rev128 (polyRemainder p) := by
  conv => lhs; arg 1; rw [← reconN p 255 hp]
  unfold polyRemainder
  rw [xsum_lin _ ghash_reduce_xor (by decide), xsum_lin _ reverse_xor (by decide)]
  apply xsum_congr
  intro j hj
  cases hb : p.testBit j
  · simp only [hb, Bool.false_eq_true, ite_false]; decide
  · have h := ghash_reduce_monomial (254 - j) (by omega)
    rw [show 254 - (254 - j) = j by omega, monomial_reflect] at h
    simpa only [hb, ite_true] using h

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

end ChaChaGhashExtractedProof
