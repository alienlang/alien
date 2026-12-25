-- @alien-proof: extracted
import NoiseExtracted

/-!
# Noise Protocol Framework (rev 34) Extracted Proofs

Machine-checked proofs directly over the compiler-extracted definitions in
`NoiseExtracted` (mechanically generated from shipped `lib/noise.aln` via
`alien --expand-macros` + `alien-lean --roots`).

Proved invariants (Init-only Lean 4, zero `sorry`, zero `sorryAx`):
- Exact Noise rev 34 Section 3 message / tag budget (`65519 + 16 = 65535`, prologue cap `65536`)
- Exact cipher-algorithm allowlist (`'chachapoly | 'aesgcm`), hash lengths (`32 | 64`), and SecretSlot AEAD IDs (`2 | 3`)
- Exact 64-bit nonce validity (`0 <= hi, lo < 2^32`) and Section 5.1 exhaustion sentinel (`hi * 2^32 + lo = 2^64 - 1`)
- Exact `bswap32` byte-permutation formula, `[0, 2^32)` range closure, involution (`bswap32 (bswap32 x) = x`),
  injectivity, zero-branch equivalence (`bswap32 0 = 0`), and 64-bit `(hi, lo)` big-endian word-pair injectivity
  (`make-aesgcm-nonce` byte serialization and `CipherState` `advance-nonce` wrapper are covered by differential tests)
- Raw `AVal` theorem that `bswap32 (AVal.int x) = AVal.int (bswap32_typed x)` for all `0 <= x < 2^32`
- Raw `AVal` proof that `inc_nonce_pair` is the exact 64-bit arithmetic successor (`hi' * 2^32 + lo' = hi * 2^32 + lo + 1`),
  preserves validity, is strictly increasing and injective across the 32-bit carry boundary, preventing wrap-around
- Raw `AVal` exact handshake wire overhead proofs over extracted `pattern_tokens` and `write_overhead`
  for all 3 patterns: XX (`32 / 96 / 64 B`), IK (`96 / 48 B`), and NK (`48 / 48 B`)
- Raw `AVal` bridge lemmas lifting `_typed` invariants to the untyped Alien runtime value semantics
-/

namespace NoiseExtractedProof

open AlienPrelude
open NoiseExtracted

private theorem aFxWrap_eq_of_in61 (x : Int) (h : -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975) :
    aFxWrap x = x := by
  unfold aFxWrap
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

private theorem aFxWrap_in61 (y : Int) :
    -1152921504606846976 ≤ aFxWrap y ∧ aFxWrap y ≤ 1152921504606846975 := by
  unfold aFxWrap
  change -1152921504606846976 ≤ (if y % 2305843009213693952 ≥ 1152921504606846976 then
      y % 2305843009213693952 - 2305843009213693952 else y % 2305843009213693952) ∧
    (if y % 2305843009213693952 ≥ 1152921504606846976 then
      y % 2305843009213693952 - 2305843009213693952 else y % 2305843009213693952) ≤ 1152921504606846975
  split <;> omega

private theorem aIsFix_of_in61 (x : Int) (h : -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975) :
    aIsFix x = true := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

private theorem aIn61_of_in61 (x : Int) (h : -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975) :
    aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; omega

private theorem aFxWrap_nat_lt_u32 (n : Nat) (hn : n < 4294967296) :
    aFxWrap (n : Int) = (n : Int) :=
  aFxWrap_eq_of_in61 (n : Int) ⟨by omega, by omega⟩

private theorem emod_nat_lt_u32_toNat (n : Nat) (hn : n < 4294967296) :
    (Int.emod (n : Int) aFxModVal).toNat = n := by
  have heq : Int.emod (n : Int) aFxModVal = (n : Int) := by
    change (n : Int) % 2305843009213693952 = (n : Int)
    omega
  rw [heq]
  omega

private theorem fdiv_nat_pow2 (n k : Nat) :
    Int.fdiv (n : Int) ((2 : Int) ^ k) = ((n / 2 ^ k : Nat) : Int) := by
  have hpos : (0 : Int) ≤ (2 : Int) ^ k := Int.pow_nonneg (by decide)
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
  · have hge : ¬(j ≥ k) := by omega
    simp [hj, hge]
  · have hge : j ≥ k := by omega
    have hbj : b.testBit j = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hb (Nat.pow_le_pow_right (by decide) hge))
    simp [hj, hge, hbj]

/-- Valid unsigned 32-bit half invariant for Noise 64-bit nonce pairs. -/
def isValidU32 (x : Int) : Prop :=
  0 ≤ x ∧ x < 4294967296

/-- Exact Noise rev 34 Section 3 message ceiling (`65535`), transport plaintext ceiling (`65519`),
    16-byte AEAD tag budget, prologue cap (`65536`), and `u32-max = 2^32 - 1`. -/
theorem noise_constants_rfc_exact :
    noise_max_message_len_typed = 65535 ∧
    noise_max_transport_plaintext_typed = 65519 ∧
    noise_max_transport_plaintext_typed + 16 = noise_max_message_len_typed ∧
    noise_max_prologue_len_typed = 65536 ∧
    u32_max_typed = 2 ^ 32 - 1 := by
  decide

/-- Exact Noise rev 34 HASHLEN mapping: `32` for SHA-256 and `64` for BLAKE2b. -/
theorem hash_len_exact :
    hash_len_typed (AVal.sym "sha256") = 32 ∧
    hash_len_typed (AVal.sym "blake2b") = 64 := by
  decide

/-- `hash-len` is closed over `{32, 64}` for every runtime value. -/
theorem hash_len_closed (alg : AVal) :
    hash_len_typed alg = 32 ∨ hash_len_typed alg = 64 := by
  simp only [hash_len_typed]
  split <;> omega

/-- Exact cipher-algorithm allowlist: `cipher-alg-valid?` accepts `'chachapoly` and `'aesgcm` exclusively. -/
theorem cipher_alg_valid_iff (alg : AVal) :
    cipher_alg_valid_p_typed alg = true ↔
      alg = AVal.sym "chachapoly" ∨ alg = AVal.sym "aesgcm" := by
  simp only [cipher_alg_valid_p_typed, Bool.or_eq_true, decide_eq_true_eq]

/-- Weak or unknown cipher symbols fail closed under `cipher-alg-valid?`. -/
theorem cipher_alg_rejects_weak :
    cipher_alg_valid_p_typed (AVal.sym "none") = false ∧
    cipher_alg_valid_p_typed (AVal.sym "rc4") = false ∧
    cipher_alg_valid_p_typed (AVal.sym "aes128") = false ∧
    cipher_alg_valid_p_typed (AVal.sym "") = false := by
  decide

/-- Exact SecretSlot AEAD algorithm mapping: `'aesgcm -> 2` (AES-256-GCM) and `'chachapoly -> 3`, distinct. -/
theorem slot_aead_alg_exact :
    slot_aead_alg_typed (AVal.sym "aesgcm") = 2 ∧
    slot_aead_alg_typed (AVal.sym "chachapoly") = 3 ∧
    slot_aead_alg_typed (AVal.sym "aesgcm") ≠ slot_aead_alg_typed (AVal.sym "chachapoly") := by
  decide

/-- `slot-aead-alg` is closed over `{2, 3}` for every input. -/
theorem slot_aead_alg_closed (alg : AVal) :
    slot_aead_alg_typed alg = 2 ∨ slot_aead_alg_typed alg = 3 := by
  simp only [slot_aead_alg_typed]
  split <;> omega

/-- Exact Noise rev 34 handshake message counts: XX has 3 messages, IK and NK have 2 messages. -/
theorem pattern_msg_count_exact :
    pattern_msg_count_typed (AVal.sym "xx") = 3 ∧
    pattern_msg_count_typed (AVal.sym "ik") = 2 ∧
    pattern_msg_count_typed (AVal.sym "nk") = 2 := by
  decide

/-- Exact 64-bit nonce-half validity guard over 61-bit fixnums: accepts iff `0 <= hi, lo < 2^32`. -/
theorem nonce_halves_valid_iff (hi lo : Int)
    (hhi : -1152921504606846976 ≤ hi ∧ hi ≤ 1152921504606846975)
    (hlo : -1152921504606846976 ≤ lo ∧ lo ≤ 1152921504606846975) :
    nonce_halves_valid_p_typed hi lo = true ↔ isValidU32 hi ∧ isValidU32 lo := by
  have whi := aFxWrap_eq_of_in61 hi hhi
  have wlo := aFxWrap_eq_of_in61 lo hlo
  have w0 : aFxWrap 0 = 0 := by decide
  have wm : aFxWrap u32_max_typed = 4294967295 := by decide
  simp only [nonce_halves_valid_p_typed, isValidU32, whi, wlo, w0, wm]
  constructor
  · intro h
    by_cases h1 : hi ≥ 0
    · by_cases h2 : hi ≤ 4294967295
      · by_cases h3 : lo ≥ 0
        · simp [h1, h2, h3] at h; omega
        · simp [h1, h2, h3] at h
      · simp [h1, h2] at h
    · simp [h1] at h
  · intro ⟨⟨h1, h2⟩, ⟨h3, h4⟩⟩
    have g1 : hi ≥ 0 := by omega
    have g2 : hi ≤ 4294967295 := by omega
    have g3 : lo ≥ 0 := by omega
    have g4 : lo ≤ 4294967295 := by omega
    simp [g1, g2, g3, g4]

/-- Exact Noise rev 34 Section 5.1 nonce exhaustion guard: for valid `(hi, lo)`,
    `nonce-exhausted?` holds iff the 64-bit counter equals `2^64 - 1`. -/
theorem nonce_exhausted_iff_max_u64 (hi lo : Int)
    (hhi : isValidU32 hi) (hlo : isValidU32 lo) :
    nonce_exhausted_p_typed hi lo = true ↔ hi * 4294967296 + lo = 2 ^ 64 - 1 := by
  rcases hhi with ⟨hhi0, hhilt⟩
  rcases hlo with ⟨hlo0, hlol⟩
  have whi := aFxWrap_eq_of_in61 hi ⟨by omega, by omega⟩
  have wlo := aFxWrap_eq_of_in61 lo ⟨by omega, by omega⟩
  have wm : aFxWrap u32_max_typed = 4294967295 := by decide
  simp only [nonce_exhausted_p_typed, whi, wlo, wm]
  constructor
  · intro h
    by_cases h1 : hi = 4294967295
    · simp [h1] at h; omega
    · simp [h1] at h
  · intro h
    have h1 : hi = 4294967295 := by omega
    have h2 : lo = 4294967295 := by omega
    simp [h1, h2]

/-- Every valid 64-bit counter strictly below `2^64 - 1` is accepted (non-exhausted). -/
theorem nonce_usable_below_max (hi lo : Int)
    (hhi : isValidU32 hi) (hlo : isValidU32 lo)
    (hlt : hi * 4294967296 + lo < 2 ^ 64 - 1) :
    nonce_exhausted_p_typed hi lo = false := by
  cases h : nonce_exhausted_p_typed hi lo with
  | false => rfl
  | true =>
    have heq := (nonce_exhausted_iff_max_u64 hi lo hhi hlo).mp h
    omega

/-- Closed-form byte-reversal formula for extracted `bswap32_typed` on all `0 <= n < 2^32`. -/
theorem bswap32_nat_formula (n : Nat) (hn : n < 4294967296) :
    bswap32_typed (n : Int) =
      (((n % 256) * 16777216 + ((n / 256) % 256) * 65536 +
        ((n / 65536) % 256) * 256 + (n / 16777216) : Nat) : Int) := by
  have h8 : (Int.emod (aFxWrap 8) 64).toNat = 8 := by decide
  have h16 : (Int.emod (aFxWrap 16) 64).toNat = 16 := by decide
  have h24 : (Int.emod (aFxWrap 24) 64).toNat = 24 := by decide
  have h255 : (Int.emod 255 aFxModVal).toNat = 255 := by decide
  have w_n := aFxWrap_nat_lt_u32 n hn
  have e_n := emod_nat_lt_u32_toNat n hn
  have fd8 : Int.fdiv (n : Int) ((2 : Int) ^ 8) = ((n / 256 : Nat) : Int) := fdiv_nat_pow2 n 8
  have fd16 : Int.fdiv (n : Int) ((2 : Int) ^ 16) = ((n / 65536 : Nat) : Int) := fdiv_nat_pow2 n 16
  have fd24 : Int.fdiv (n : Int) ((2 : Int) ^ 24) = ((n / 16777216 : Nat) : Int) := fdiv_nat_pow2 n 24
  have hn8 : n / 256 < 4294967296 := by omega
  have hn16 : n / 65536 < 4294967296 := by omega
  have hn24 : n / 16777216 < 256 := by omega
  have hb3 : (n / 16777216) % 256 = n / 16777216 := Nat.mod_eq_of_lt hn24
  have hsh0 : (n % 256) <<< 24 < 4294967296 := by rw [Nat.shiftLeft_eq]; omega
  have hsh1 : ((n / 256) % 256) <<< 16 < 4294967296 := by rw [Nat.shiftLeft_eq]; omega
  have hsh2 : ((n / 65536) % 256) <<< 8 < 4294967296 := by rw [Nat.shiftLeft_eq]; omega
  have ha1 : (((n / 65536) % 256) <<< 8) ||| (n / 16777216) =
      256 * ((n / 65536) % 256) + (n / 16777216) :=
    nat_shift_or_add ((n / 65536) % 256) (n / 16777216) 8 (by omega)
  have hlow1 : 256 * ((n / 65536) % 256) + (n / 16777216) < 2 ^ 16 := by omega
  have ha2 : (((n / 256) % 256) <<< 16) ||| (256 * ((n / 65536) % 256) + (n / 16777216)) =
      65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + (n / 16777216)) :=
    nat_shift_or_add ((n / 256) % 256) (256 * ((n / 65536) % 256) + (n / 16777216)) 16 hlow1
  have hlow2 : 65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + (n / 16777216)) < 2 ^ 24 := by omega
  have ha3 : ((n % 256) <<< 24) ||| (65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + (n / 16777216))) =
      16777216 * (n % 256) + (65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + (n / 16777216))) :=
    nat_shift_or_add (n % 256) (65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + (n / 16777216))) 24 hlow2
  have hor2_lt : (((n / 65536) % 256) <<< 8) ||| (n / 16777216) < 4294967296 := by rw [ha1]; omega
  have hor1_lt : (((n / 256) % 256) <<< 16) ||| ((((n / 65536) % 256) <<< 8) ||| (n / 16777216)) < 4294967296 := by
    rw [ha1, ha2]; omega
  simp only [bswap32_typed, aFxOrInt, aFxShlInt, aFxAndInt, aFxShrInt, Int.ofNat_eq_natCast,
             h8, h16, h24, h255, w_n, e_n, fd8, fd16, fd24,
             aFxWrap_nat_lt_u32 _ hn8, aFxWrap_nat_lt_u32 _ hn16,
             aFxWrap_nat_lt_u32 _ (by omega : n / 16777216 < 4294967296),
             emod_nat_lt_u32_toNat _ hn8, emod_nat_lt_u32_toNat _ hn16,
             emod_nat_lt_u32_toNat _ (by omega : n / 16777216 < 4294967296),
             nat_and_255, hb3,
             aFxWrap_nat_lt_u32 _ (by omega : n % 256 < 4294967296),
             aFxWrap_nat_lt_u32 _ (by omega : (n / 256) % 256 < 4294967296),
             aFxWrap_nat_lt_u32 _ (by omega : (n / 65536) % 256 < 4294967296),
             emod_nat_lt_u32_toNat _ (by omega : n % 256 < 4294967296),
             emod_nat_lt_u32_toNat _ (by omega : (n / 256) % 256 < 4294967296),
             emod_nat_lt_u32_toNat _ (by omega : (n / 65536) % 256 < 4294967296),
             aFxWrap_nat_lt_u32 _ hsh0, aFxWrap_nat_lt_u32 _ hsh1, aFxWrap_nat_lt_u32 _ hsh2,
             emod_nat_lt_u32_toNat _ hsh0, emod_nat_lt_u32_toNat _ hsh1, emod_nat_lt_u32_toNat _ hsh2,
             aFxWrap_nat_lt_u32 _ hor2_lt, emod_nat_lt_u32_toNat _ hor2_lt,
             aFxWrap_nat_lt_u32 _ hor1_lt, emod_nat_lt_u32_toNat _ hor1_lt]
  rw [ha1, ha2, ha3]
  have hrew : 16777216 * (n % 256) + (65536 * ((n / 256) % 256) + (256 * ((n / 65536) % 256) + n / 16777216)) =
      (n % 256) * 16777216 + ((n / 256) % 256) * 65536 + ((n / 65536) % 256) * 256 + n / 16777216 := by omega
  rw [hrew]
  exact aFxWrap_nat_lt_u32 _ (by omega)

/-- `bswap32_typed` maps every unsigned 32-bit integer into `[0, 2^32)`. -/
theorem bswap32_bounds (x : Int) (hx : isValidU32 x) :
    isValidU32 (bswap32_typed x) := by
  rcases hx with ⟨h0, hlt⟩
  have hxn : x = (x.toNat : Int) := by omega
  rw [hxn, bswap32_nat_formula x.toNat (by omega)]
  unfold isValidU32
  omega

private theorem bswap32_bytes_recombine (b0 b1 b2 b3 : Nat)
    (_h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    let m := b0 * 16777216 + b1 * 65536 + b2 * 256 + b3
    (m % 256) * 16777216 + ((m / 256) % 256) * 65536 + ((m / 65536) % 256) * 256 + (m / 16777216) =
      b0 + b1 * 256 + b2 * 65536 + b3 * 16777216 := by
  intro m
  have hm0 : m % 256 = b3 := by omega
  have hm1 : (m / 256) % 256 = b2 := by omega
  have hm2 : (m / 65536) % 256 = b1 := by omega
  have hm3 : m / 16777216 = b0 := by omega
  omega

private theorem bswap32_nat_inv (n : Nat) (hn : n < 4294967296) :
    let m := (n % 256) * 16777216 + ((n / 256) % 256) * 65536 + ((n / 65536) % 256) * 256 + (n / 16777216)
    (m % 256) * 16777216 + ((m / 256) % 256) * 65536 + ((m / 65536) % 256) * 256 + (m / 16777216) = n := by
  have hdec : (n % 256) + ((n / 256) % 256) * 256 + ((n / 65536) % 256) * 65536 + (n / 16777216) * 16777216 = n := by
    have hd1 : n / 256 / 256 = n / 65536 := Nat.div_div_eq_div_mul n 256 256
    have hd2 : n / 65536 / 256 = n / 16777216 := Nat.div_div_eq_div_mul n 65536 256
    omega
  have hrec := bswap32_bytes_recombine (n % 256) ((n / 256) % 256) ((n / 65536) % 256) (n / 16777216)
    (Nat.mod_lt _ (by decide)) (Nat.mod_lt _ (by decide)) (Nat.mod_lt _ (by decide)) (by omega)
  exact hrec.trans hdec

/-- Involution theorem: `bswap32 (bswap32 x) = x` for EVERY unsigned 32-bit integer `0 <= x < 2^32`. -/
theorem bswap32_involutive (x : Int) (hx : isValidU32 x) :
    bswap32_typed (bswap32_typed x) = x := by
  rcases hx with ⟨h0, hlt⟩
  have hxn : x = (x.toNat : Int) := by omega
  rw [hxn]
  have hn : x.toNat < 4294967296 := by omega
  rw [bswap32_nat_formula x.toNat hn]
  have hm : (x.toNat % 256) * 16777216 + ((x.toNat / 256) % 256) * 65536 +
            ((x.toNat / 65536) % 256) * 256 + (x.toNat / 16777216) < 4294967296 := by omega
  rw [bswap32_nat_formula _ hm, bswap32_nat_inv x.toNat hn]

/-- Injectivity of `bswap32_typed` on `[0, 2^32)`: distinct u32 inputs never collide after byte-swap. -/
theorem bswap32_injective (x y : Int) (hx : isValidU32 x) (hy : isValidU32 y)
    (heq : bswap32_typed x = bswap32_typed y) : x = y := by
  have h1 := bswap32_involutive x hx
  have h2 := bswap32_involutive y hy
  rw [← h1, ← h2, heq]

/-- `bswap32_typed 0 = 0`, proving `make-aesgcm-nonce`'s fast-path `(if (fx= n-hi 0) 0 (bswap32 n-hi))`
    is identically equal to `bswap32 n-hi` for all inputs. -/
theorem bswap32_zero_fastpath (hi : Int) :
    (if hi = 0 then 0 else bswap32_typed hi) = bswap32_typed hi := by
  by_cases h : hi = 0
  · subst h; decide
  · simp [h]

/-- 64-bit word-pair injectivity over extracted `bswap32_typed`: distinct valid `(hi, lo)` counters produce
    distinct big-endian `(w1, w2)` word pairs (`make-aesgcm-nonce` byte serialization is covered differentially). -/
theorem aesgcm_nonce_words_injective (hi1 lo1 hi2 lo2 : Int)
    (h1 : isValidU32 hi1) (l1 : isValidU32 lo1) (h2 : isValidU32 hi2) (l2 : isValidU32 lo2)
    (hw1 : (if hi1 = 0 then 0 else bswap32_typed hi1) = (if hi2 = 0 then 0 else bswap32_typed hi2))
    (hw2 : bswap32_typed lo1 = bswap32_typed lo2) :
    hi1 = hi2 ∧ lo1 = lo2 := by
  rw [bswap32_zero_fastpath hi1, bswap32_zero_fastpath hi2] at hw1
  exact ⟨bswap32_injective hi1 hi2 h1 h2 hw1, bswap32_injective lo1 lo2 l1 l2 hw2⟩

/-- Raw `AVal` theorem: `bswap32 (AVal.int x) = AVal.int (bswap32_typed x)` for EVERY `0 <= x < 2^32`. -/
theorem aval_bswap32_eq_typed [AValModel] (x : Int) (hx : isValidU32 x) :
    bswap32 (AVal.int x) = AVal.int (bswap32_typed x) := by
  rcases hx with ⟨h0, hlt⟩
  have hf_x := aIsFix_of_in61 x ⟨by omega, by omega⟩
  have hin_x := aIn61_of_in61 x ⟨by omega, by omega⟩
  have hf_8 : aIsFix 8 = true := by decide
  have hf_16 : aIsFix 16 = true := by decide
  have hf_24 : aIsFix 24 = true := by decide
  have hf_255 : aIsFix 255 = true := by decide
  have hfx_wrap : ∀ y, aIsFix (aFxWrap y) = true := fun y => aIsFix_of_in61 (aFxWrap y) (aFxWrap_in61 y)
  have hfx_shr8 : aIsFix (aFxShrInt x 8) = true := hfx_wrap _
  have hfx_shr16 : aIsFix (aFxShrInt x 16) = true := hfx_wrap _
  have hfx_shr24 : aIsFix (aFxShrInt x 24) = true := hfx_wrap _
  have hfx_and0 : aIsFix (aFxAndInt x 255) = true := hfx_wrap _
  have hfx_and1 : aIsFix (aFxAndInt (aFxShrInt x 8) 255) = true := hfx_wrap _
  have hfx_and2 : aIsFix (aFxAndInt (aFxShrInt x 16) 255) = true := hfx_wrap _
  have hfx_and3 : aIsFix (aFxAndInt (aFxShrInt x 24) 255) = true := hfx_wrap _
  have hfx_shl0 : aIsFix (aFxShlInt (aFxAndInt x 255) 24) = true := hfx_wrap _
  have hfx_shl1 : aIsFix (aFxShlInt (aFxAndInt (aFxShrInt x 8) 255) 16) = true := hfx_wrap _
  have hfx_shl2 : aIsFix (aFxShlInt (aFxAndInt (aFxShrInt x 16) 255) 8) = true := hfx_wrap _
  have hfx_or2 : aIsFix (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt x 16) 255) 8) (aFxAndInt (aFxShrInt x 24) 255)) = true := hfx_wrap _
  have hfx_or1 : aIsFix (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt x 8) 255) 16)
      (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt x 16) 255) 8) (aFxAndInt (aFxShrInt x 24) 255))) = true := hfx_wrap _
  have hin_res : aIn61 (AVal.int (bswap32_typed x)) = true :=
    aIn61_of_in61 (bswap32_typed x) (aFxWrap_in61 _)
  unfold bswap32
  simp only [aGuard, aRet61, hin_x, aFxShr, aFxAnd, aFxShl, aFxOr,
             hf_x, hf_8, hf_16, hf_24, hf_255,
             hfx_shr8, hfx_shr16, hfx_shr24,
             hfx_and0, hfx_and1, hfx_and2, hfx_and3,
             hfx_shl0, hfx_shl1, hfx_shl2, hfx_or2, hfx_or1, Bool.and_self, ↓reduceIte]
  change (if aIn61 (AVal.int (bswap32_typed x)) = true then AVal.int (bswap32_typed x) else AVal.err "i64-range") =
    AVal.int (bswap32_typed x)
  simp only [hin_res, ↓reduceIte]

/-- Raw `AVal` theorem: `inc_nonce_pair` on any valid non-exhausted 64-bit nonce `(hi, lo)` returns a valid
    pair `(hi', lo')` equal to the exact 64-bit arithmetic successor `hi' * 2^32 + lo' = hi * 2^32 + lo + 1`. -/
theorem aval_inc_nonce_pair_exact_succ [AValModel] (hi lo : Int)
    (hhi : isValidU32 hi) (hlo : isValidU32 lo)
    (hnotmax : hi * 4294967296 + lo < 2 ^ 64 - 1) :
    ∃ hi' lo',
      inc_nonce_pair (AVal.int hi) (AVal.int lo) = AVal.pair (AVal.int hi') (AVal.int lo') ∧
      isValidU32 hi' ∧ isValidU32 lo' ∧
      hi' * 4294967296 + lo' = hi * 4294967296 + lo + 1 := by
  rcases hhi with ⟨hhi0, hhilt⟩
  rcases hlo with ⟨hlo0, hlol⟩
  have hfix_hi := aIsFix_of_in61 hi ⟨by omega, by omega⟩
  have hfix_lo := aIsFix_of_in61 lo ⟨by omega, by omega⟩
  have hin_hi := aIn61_of_in61 hi ⟨by omega, by omega⟩
  have hin_lo := aIn61_of_in61 lo ⟨by omega, by omega⟩
  have hfix_1 : aIsFix 1 = true := by decide
  have hfix_m : aIsFix 4294967295 = true := by decide
  have hu32 : u32_max = AVal.int 4294967295 := by decide
  have hwhi := aFxWrap_eq_of_in61 hi ⟨by omega, by omega⟩
  have hwlo := aFxWrap_eq_of_in61 lo ⟨by omega, by omega⟩
  have hwm : aFxWrap 4294967295 = 4294967295 := by decide
  have hw1 : aFxWrap 1 = 1 := by decide
  by_cases hcarry : lo = 4294967295
  · refine ⟨hi + 1, 0, ?_, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, by omega⟩
    have hw_hi1 := aFxWrap_eq_of_in61 (hi + 1) ⟨by omega, by omega⟩
    have hlo_eq : aFxEq (AVal.int lo) u32_max = aTrue := by
      rw [hcarry, hu32]; decide
    simp only [inc_nonce_pair, aGuard, aGuardTy, hin_hi, hin_lo, hlo_eq, aTruth, aTrue,
               aCons, aFxAdd, aFxAddInt, hfix_hi, hfix_1, hwhi, hw1, hw_hi1, aIsPair,
               Bool.and_self, ↓reduceIte]
  · refine ⟨hi, lo + 1, ?_, ⟨hhi0, hhilt⟩, ⟨by omega, by omega⟩, by omega⟩
    have hw_lo1 := aFxWrap_eq_of_in61 (lo + 1) ⟨by omega, by omega⟩
    have hlo_ne : aFxEq (AVal.int lo) u32_max = AVal.nil := by
      simp only [hu32, aFxEq, hfix_lo, hfix_m, Bool.and_self, ↓reduceIte, aBool, hcarry, decide_false, Bool.false_eq_true]
    simp only [inc_nonce_pair, aGuard, aGuardTy, hin_hi, hin_lo, hlo_ne, aTruth,
               aCons, aFxAdd, aFxAddInt, hfix_lo, hfix_1, hwlo, hw1, hw_lo1, aIsPair,
               Bool.and_self, ↓reduceIte, Bool.false_eq_true]

/-- Raw `AVal` theorem: `inc_nonce_pair` strictly increases the 64-bit counter (no wrap-around or nonce reuse). -/
theorem aval_inc_nonce_pair_strictly_increasing [AValModel] (hi lo : Int)
    (hhi : isValidU32 hi) (hlo : isValidU32 lo)
    (hnotmax : hi * 4294967296 + lo < 2 ^ 64 - 1) :
    ∃ hi' lo',
      inc_nonce_pair (AVal.int hi) (AVal.int lo) = AVal.pair (AVal.int hi') (AVal.int lo') ∧
      hi * 4294967296 + lo < hi' * 4294967296 + lo' := by
  rcases aval_inc_nonce_pair_exact_succ hi lo hhi hlo hnotmax with ⟨hi', lo', hstep, _, _, hsucc⟩
  exact ⟨hi', lo', hstep, by omega⟩

/-- Raw `AVal` theorem: `inc_nonce_pair` is injective on all valid non-exhausted 64-bit counters. -/
theorem aval_inc_nonce_pair_injective [AValModel] (hi1 lo1 hi2 lo2 : Int)
    (h1 : isValidU32 hi1) (l1 : isValidU32 lo1) (hm1 : hi1 * 4294967296 + lo1 < 2 ^ 64 - 1)
    (h2 : isValidU32 hi2) (l2 : isValidU32 lo2) (hm2 : hi2 * 4294967296 + lo2 < 2 ^ 64 - 1)
    (heq : inc_nonce_pair (AVal.int hi1) (AVal.int lo1) = inc_nonce_pair (AVal.int hi2) (AVal.int lo2)) :
    hi1 = hi2 ∧ lo1 = lo2 := by
  rcases aval_inc_nonce_pair_exact_succ hi1 lo1 h1 l1 hm1 with ⟨hi1', lo1', hs1, _, _, hsucc1⟩
  rcases aval_inc_nonce_pair_exact_succ hi2 lo2 h2 l2 hm2 with ⟨hi2', lo2', hs2, _, _, hsucc2⟩
  rw [hs1, hs2] at heq
  injection heq with hh hl
  injection hh with hh'
  injection hl with hl'
  rcases h1 with ⟨_, _⟩
  rcases l1 with ⟨_, _⟩
  rcases h2 with ⟨_, _⟩
  rcases l2 with ⟨_, _⟩
  omega

/-- Raw `AVal` carry-boundary check: `(hi, 2^32 - 1)` advances cleanly to `(hi + 1, 0)` for `0 <= hi < 2^32 - 1`. -/
theorem aval_inc_nonce_pair_carry_boundary [AValModel] (hi : Int)
    (hhi : 0 ≤ hi ∧ hi < 4294967295) :
    inc_nonce_pair (AVal.int hi) (AVal.int 4294967295) = AVal.pair (AVal.int (hi + 1)) (AVal.int 0) := by
  rcases aval_inc_nonce_pair_exact_succ hi 4294967295 ⟨hhi.1, by omega⟩ ⟨by omega, by omega⟩ (by omega)
    with ⟨hi', lo', hs, hhi', hlo', hsucc⟩
  rcases hhi' with ⟨_, _⟩
  rcases hlo' with ⟨_, _⟩
  have h1 : hi' = hi + 1 := by omega
  have h2 : lo' = 0 := by omega
  rw [hs, h1, h2]

private theorem fxadd_int_small (a b : Int) (ha : 0 ≤ a ∧ a ≤ 1000) (hb : 0 ≤ b ∧ b ≤ 1000) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  have hfa := aIsFix_of_in61 a ⟨by omega, by omega⟩
  have hfb := aIsFix_of_in61 b ⟨by omega, by omega⟩
  have hwa := aFxWrap_eq_of_in61 a ⟨by omega, by omega⟩
  have hwb := aFxWrap_eq_of_in61 b ⟨by omega, by omega⟩
  have hwab := aFxWrap_eq_of_in61 (a + b) ⟨by omega, by omega⟩
  simp only [aFxAdd, aFxAddInt, hfa, hfb, hwa, hwb, hwab, Bool.and_self, ↓reduceIte]

private theorem wo_step_nil_false [AValModel] (f : Nat) (a : Int) (ha : 0 ≤ a ∧ a ≤ 500) :
    write_overhead (f + 1) AVal.nil AVal.nil (AVal.int a) = AVal.int a := by
  have hin := aIn61_of_in61 a ⟨by omega, by omega⟩
  have hadd : aFxAdd (AVal.int a) (AVal.int 0) = AVal.int a := by
    simpa using fxadd_int_small a 0 ⟨by omega, by omega⟩ ⟨by decide, by decide⟩
  unfold write_overhead
  simp only [aIsList, aGuardTy, aGuard, hin, aNull, aTruth, Bool.false_eq_true, ↓reduceIte, hadd, aRet61]

private theorem wo_step_nil_true [AValModel] (f : Nat) (a : Int) (ha : 0 ≤ a ∧ a ≤ 500) :
    write_overhead (f + 1) AVal.nil aTrue (AVal.int a) = AVal.int (a + 16) := by
  have hin := aIn61_of_in61 a ⟨by omega, by omega⟩
  have hin2 := aIn61_of_in61 (a + 16) ⟨by omega, by omega⟩
  have hadd := fxadd_int_small a 16 ⟨by omega, by omega⟩ ⟨by decide, by decide⟩
  unfold write_overhead
  simp only [aIsList, aGuardTy, aGuard, hin, aNull, aTruth, aTrue, ↓reduceIte, hadd, aRet61, hin2]

private theorem wo_step_e [AValModel] (f : Nat) (tl k : AVal) (a : Int)
    (ha : 0 ≤ a ∧ a ≤ 500) :
    write_overhead (f + 1) (AVal.pair (AVal.sym "e") tl) k (AVal.int a) =
      aRet61 (write_overhead f tl k (AVal.int (a + 32))) := by
  have hin := aIn61_of_in61 a ⟨by omega, by omega⟩
  have hadd := fxadd_int_small a 32 ⟨by omega, by omega⟩ ⟨by decide, by decide⟩
  have heq : aEq (AVal.sym "e") (AVal.sym "e") = aTrue := by decide
  conv => lhs; unfold write_overhead
  simp only [aIsList, aGuardTy, aGuard, hin, aNull, aCar, aCdr, heq, aTruth, aTrue,
             Bool.false_eq_true, ↓reduceIte, hadd]

private theorem wo_step_s_true [AValModel] (f : Nat) (tl : AVal) (a : Int)
    (ha : 0 ≤ a ∧ a ≤ 500) :
    write_overhead (f + 1) (AVal.pair (AVal.sym "s") tl) aTrue (AVal.int a) =
      aRet61 (write_overhead f tl aTrue (AVal.int (a + 48))) := by
  have hin := aIn61_of_in61 a ⟨by omega, by omega⟩
  have hadd := fxadd_int_small a 48 ⟨by omega, by omega⟩ ⟨by decide, by decide⟩
  have hne : aEq (AVal.sym "s") (AVal.sym "e") = AVal.nil := by decide
  have heq : aEq (AVal.sym "s") (AVal.sym "s") = aTrue := by decide
  conv => lhs; unfold write_overhead
  simp only [aIsList, aGuardTy, aGuard, hin, aNull, aCar, aCdr, hne, heq, aTruth, aTrue,
             Bool.false_eq_true, ↓reduceIte, hadd]

private theorem wo_step_dh [AValModel] (f : Nat) (s : String) (tl k : AVal) (a : Int)
    (hs1 : s ≠ "e") (hs2 : s ≠ "s") (ha : 0 ≤ a ∧ a ≤ 500) :
    write_overhead (f + 1) (AVal.pair (AVal.sym s) tl) k (AVal.int a) =
      aRet61 (write_overhead f tl aTrue (AVal.int a)) := by
  have hin := aIn61_of_in61 a ⟨by omega, by omega⟩
  have hne1 : aEq (AVal.sym s) (AVal.sym "e") = AVal.nil := by
    simp only [aEq, aBool, hs1, decide_false, Bool.false_eq_true, ↓reduceIte]
  have hne2 : aEq (AVal.sym s) (AVal.sym "s") = AVal.nil := by
    simp only [aEq, aBool, hs2, decide_false, Bool.false_eq_true, ↓reduceIte]
  conv => lhs; unfold write_overhead
  simp only [aIsList, aGuardTy, aGuard, hin, aNull, aCar, aCdr, hne1, hne2, aTruth,
             Bool.false_eq_true, ↓reduceIte]

/-- Raw `AVal` exact Noise_XX rev 34 handshake wire overheads:
    msg 0 (`e`): 32 B; msg 1 (`e, ee, s, es`): 96 B; msg 2 (`s, se`): 64 B. -/
theorem aval_write_overhead_xx_exact [AValModel] :
    write_overhead 8 (pattern_tokens (AVal.sym "xx") (AVal.int 0)) AVal.nil (AVal.int 0) = AVal.int 32 ∧
    write_overhead 8 (pattern_tokens (AVal.sym "xx") (AVal.int 1)) AVal.nil (AVal.int 0) = AVal.int 96 ∧
    write_overhead 8 (pattern_tokens (AVal.sym "xx") (AVal.int 2)) aTrue (AVal.int 0) = AVal.int 64 := by
  have ht0 : pattern_tokens (AVal.sym "xx") (AVal.int 0) = AVal.pair (AVal.sym "e") AVal.nil := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  have ht1 : pattern_tokens (AVal.sym "xx") (AVal.int 1) =
      AVal.pair (AVal.sym "e") (AVal.pair (AVal.sym "ee") (AVal.pair (AVal.sym "s") (AVal.pair (AVal.sym "es") AVal.nil))) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  have ht2 : pattern_tokens (AVal.sym "xx") (AVal.int 2) =
      AVal.pair (AVal.sym "s") (AVal.pair (AVal.sym "se") AVal.nil) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  rw [ht0, ht1, ht2]
  refine ⟨?_, ?_, ?_⟩
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩, wo_step_nil_false _ _ ⟨by decide, by decide⟩]; decide
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "ee" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_s_true _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "es" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide
  · rw [wo_step_s_true _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "se" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide

/-- Raw `AVal` exact Noise_IK rev 34 handshake wire overheads:
    msg 0 (`e, es, s, ss`): 96 B; msg 1 (`e, ee, se`): 48 B. -/
theorem aval_write_overhead_ik_exact [AValModel] :
    write_overhead 8 (pattern_tokens (AVal.sym "ik") (AVal.int 0)) AVal.nil (AVal.int 0) = AVal.int 96 ∧
    write_overhead 8 (pattern_tokens (AVal.sym "ik") (AVal.int 1)) aTrue (AVal.int 0) = AVal.int 48 := by
  have ht0 : pattern_tokens (AVal.sym "ik") (AVal.int 0) =
      AVal.pair (AVal.sym "e") (AVal.pair (AVal.sym "es") (AVal.pair (AVal.sym "s") (AVal.pair (AVal.sym "ss") AVal.nil))) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  have ht1 : pattern_tokens (AVal.sym "ik") (AVal.int 1) =
      AVal.pair (AVal.sym "e") (AVal.pair (AVal.sym "ee") (AVal.pair (AVal.sym "se") AVal.nil)) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  rw [ht0, ht1]
  refine ⟨?_, ?_⟩
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "es" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_s_true _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "ss" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "ee" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_dh _ "se" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide

/-- Raw `AVal` exact Noise_NK rev 34 handshake wire overheads:
    msg 0 (`e, es`): 48 B; msg 1 (`e, ee`): 48 B. -/
theorem aval_write_overhead_nk_exact [AValModel] :
    write_overhead 8 (pattern_tokens (AVal.sym "nk") (AVal.int 0)) AVal.nil (AVal.int 0) = AVal.int 48 ∧
    write_overhead 8 (pattern_tokens (AVal.sym "nk") (AVal.int 1)) aTrue (AVal.int 0) = AVal.int 48 := by
  have ht0 : pattern_tokens (AVal.sym "nk") (AVal.int 0) =
      AVal.pair (AVal.sym "e") (AVal.pair (AVal.sym "es") AVal.nil) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  have ht1 : pattern_tokens (AVal.sym "nk") (AVal.int 1) =
      AVal.pair (AVal.sym "e") (AVal.pair (AVal.sym "ee") AVal.nil) := by
    simp [pattern_tokens, aGuardTy, aIsSym, aGuard, aIn61, aEq, aFxEq, aFxHalf, aIsFix, aTruth, aList, aIsList]
  rw [ht0, ht1]
  refine ⟨?_, ?_⟩
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "es" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide
  · rw [wo_step_e _ _ _ _ ⟨by decide, by decide⟩,
        wo_step_dh _ "ee" _ _ _ (by decide) (by decide) ⟨by decide, by decide⟩,
        wo_step_nil_true _ _ ⟨by decide, by decide⟩]; decide

/-- Raw `AVal` bridge: `nonce_exhausted_p` fires at `(2^32-1, 2^32-1)` and accepts `(0, 0)` and `(2^32-1, 2^32-2)`. -/
theorem aval_nonce_exhausted_bridge [AValModel] :
    nonce_exhausted_p (AVal.int 4294967295) (AVal.int 4294967295) = aTrue ∧
    nonce_exhausted_p (AVal.int 0) (AVal.int 0) = AVal.nil ∧
    nonce_exhausted_p (AVal.int 4294967295) (AVal.int 4294967294) = AVal.nil := by
  simp [nonce_exhausted_p, u32_max, aGuard, aIn61, aRet61, aFxEq, aFxHalf, aIsFix, aTruth]

/-- Raw `AVal` bridge: `cipher_alg_valid_p`, `slot_aead_alg`, and `hash_len` agree on all Noise rev 34 suites. -/
theorem aval_suite_dispatch_bridge [AValModel] :
    cipher_alg_valid_p (AVal.sym "aesgcm") = aTrue ∧
    cipher_alg_valid_p (AVal.sym "chachapoly") = aTrue ∧
    cipher_alg_valid_p (AVal.sym "none") = AVal.nil ∧
    slot_aead_alg (AVal.sym "aesgcm") = AVal.int 2 ∧
    slot_aead_alg (AVal.sym "chachapoly") = AVal.int 3 ∧
    hash_len (AVal.sym "sha256") = AVal.int 32 ∧
    hash_len (AVal.sym "blake2b") = AVal.int 64 := by
  simp [cipher_alg_valid_p, slot_aead_alg, hash_len, aGuardTy, aIsSym, aRet61, aIn61, aEq, aTruth]

/-- Raw `AVal` bridge: `bswap32` matches concrete canonical big-endian / little-endian vectors. -/
theorem aval_bswap32_vectors_bridge [AValModel] :
    bswap32 (AVal.int 0) = AVal.int 0 ∧
    bswap32 (AVal.int 1) = AVal.int 16777216 ∧
    bswap32 (AVal.int 16909060) = AVal.int 67305985 ∧
    bswap32 (AVal.int 4294967295) = AVal.int 4294967295 := by
  rw [aval_bswap32_eq_typed 0 ⟨by decide, by decide⟩,
      aval_bswap32_eq_typed 1 ⟨by decide, by decide⟩,
      aval_bswap32_eq_typed 16909060 ⟨by decide, by decide⟩,
      aval_bswap32_eq_typed 4294967295 ⟨by decide, by decide⟩]
  exact ⟨by decide, by decide, by decide, by decide⟩

end NoiseExtractedProof
