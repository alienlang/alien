import AesCtExtracted
import ChaChaGhashAesProofs

/-
  AesCtExtractedProof: proofs about the alien-lean extraction of the bitsliced constant-time AES core of
  lib/exp/crypto_aes_ct.aln (`AesCtExtracted.lean`: `aes-ct-sub-word`, `shift-rows`, `rot-r1`, `rot-r2`,
  `mix-out`, `rcon-next`), stated directly over the extracted `_typed` definitions and their 61-bit fixnum
  operations (`aFxAndInt`, `aFxShrInt`, ... with `aFxWrap`). Init-only Lean 4; every finite check is a
  kernel-checked `decide +kernel` (no `native_decide`). The FIPS 197 table `sb`, GF(2^8) multiplication
  `gf8mul`, `xt`, `mixCol` / `invMixCol` and `lin_ext` come from `ChaChaGhashAesProofs`.

  What is proved:
  1. SubBytes. `sboxSpec b = affine (b^254)` (GF(2^8) inverse modulo x^8 + x^4 + x^3 + x + 1, then the
     FIPS 197 affine map) equals the FIPS 197 table on all 256 bytes (`sbox_spec_table`, `ginv_inverse`).
     The extracted 113-gate Boyar-Peralta circuit `aes-ct-sub-word` maps every byte in every lane to its
     S-box image, with the other lanes idle (`sub_word_lanes`, 1024 inputs) or busy with three other
     bytes (`sub_word_mixed`); byte form `sub_word_sbox`.
  2. xtime. The extracted `rcon-next` is multiplication by x in GF(2^8) on every byte (`rcon_next_gf`),
     GF(2)-linear (`rcon_next_linear`) and a bijection with explicit inverse (`rcon_next_bijective`).
  3. MixColumns. On the 3-lane plane state (eight 48-bit planes, byte (lane l, row r, column c) at bit
     16l + 4r + c), the `ct-mix-round` body composed from the extracted `rot-r1` and `mix-out` gives, for
     every state and round key, plane k of FIPS 197 MixColumns XOR the round-key plane
     (`ct_mix_round_spec`). The plane map is GF(2)-linear (`phi_xor`) and inverted by InvMixColumns
     (`phi_invertible`); column MixColumns is invertible over GF(2^8) (`mixColumn_invertible`).
  4. ShiftRows. The extracted `shift-rows` is exactly the FIPS 197 ShiftRows bit permutation on every
     48-bit plane (`shift_rows_spec`).
  5. No fixnum wrap. On 48-bit planes every extracted shift, mask, OR and XOR equals the exact Nat
     operation (`rot_r1_exact`, `rot_r2_exact`, `mix_out_exact`, `shift_rows_spec`, `ctMixRound_nat`), so
     `aFxWrap` never changes a value; `aes-ct-sub-word` and `rcon-next` are checked exhaustively.

  Model scope: `ct-rounds` / `ct-mix-round` return eight values, which alien-lean models only inside
  `bind`, so their wiring (`ctMixRound`) is transcribed over the extracted helpers; the round counter
  recursion, key schedule and byte packing (`gather`, `spread`, `lane-push`) are not covered here. The
  48-lane S-box in `ct-rounds` is the same macro as `aes-ct-sub-word` but is not itself extracted. Lane
  independence of `aes-ct-sub-word` is checked on the inputs above, not proved for all 2^32 words.
-/

set_option maxRecDepth 100000

namespace AesCtExtractedProof

open AesCtExtracted
open ChaChaGhashAesProofs (xsum xsum_xor xsum_congr lin_ext xt xt_xor xt_lt gf8mul sb xtime_exact mixCol invMixCol
  m2 m3 m9 m11 m13 m14 m2_xor m3_xor m9_xor m11_xor m13_xor m14_xor invMix_mix mix_invMix tb_ite_pow)

theorem wrap_nat (n : Nat) (h : n < 2 ^ 60) : aFxWrap (n : Int) = n := by
  change (if (n : Int) % 2305843009213693952 ≥ 1152921504606846976 then
    (n : Int) % 2305843009213693952 - 2305843009213693952 else (n : Int) % 2305843009213693952) = n
  have : (2 : Nat) ^ 60 = 1152921504606846976 := by decide
  split <;> omega

theorem emod_nat (n : Nat) (h : n < 2 ^ 60) : (Int.emod (n : Int) aFxModVal).toNat = n := by
  change ((n : Int) % aFxModVal).toNat = n
  have : (2 : Nat) ^ 60 = 1152921504606846976 := by decide
  rw [Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)]
  rfl

theorem and_nat (a : Nat) (b : Int) (ha : a < 2 ^ 60) (hb0 : 0 ≤ b) (hb : b < 2 ^ 60) :
    aFxAndInt (a : Int) b = ((a &&& b.toNat : Nat) : Int) := by
  have e : b = ((b.toNat : Nat) : Int) := (Int.toNat_of_nonneg hb0).symm
  have hb' : b.toNat < 2 ^ 60 := by omega
  rw [e]
  unfold aFxAndInt
  rw [emod_nat a ha, emod_nat _ hb', Int.toNat_natCast, Int.ofNat_eq_natCast]
  exact wrap_nat _ (Nat.and_lt_two_pow _ hb')

theorem or_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  unfold aFxOrInt
  rw [emod_nat a ha, emod_nat b hb, Int.ofNat_eq_natCast]
  exact wrap_nat _ (Nat.or_lt_two_pow ha hb)

theorem xor_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  unfold aFxXorInt
  rw [emod_nat a ha, emod_nat b hb, Int.ofNat_eq_natCast]
  exact wrap_nat _ (Nat.xor_lt_two_pow ha hb)

theorem shr_nat (a : Nat) (k : Int) (ha : a < 2 ^ 60) (hk0 : 0 ≤ k) (hk : k < 64) :
    aFxShrInt (a : Int) k = ((a >>> k.toNat : Nat) : Int) := by
  have e : k = ((k.toNat : Nat) : Int) := (Int.toNat_of_nonneg hk0).symm
  have hk' : k.toNat < 64 := by omega
  rw [e]
  unfold aFxShrInt
  rw [wrap_nat _ (by omega), wrap_nat _ ha, Int.toNat_natCast]
  have hm : (Int.emod ((k.toNat : Nat) : Int) 64).toNat = k.toNat := by
    change ((((k.toNat : Nat) : Int) % 64)).toNat = k.toNat
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  simp only [hm]
  have hp : (0 : Int) ≤ 2 ^ k.toNat := Int.pow_nonneg (by decide)
  rw [Int.fdiv_eq_ediv, ite_eq_left_iff.mpr (fun h => absurd (Or.inl hp) h), Int.sub_zero, Nat.shiftRight_eq_div_pow]
  have : ((2 : Int) ^ k.toNat) = ((2 ^ k.toNat : Nat) : Int) := by rw [Int.natCast_pow]; rfl
  rw [this, ← Int.natCast_ediv]
  exact wrap_nat _ (Nat.lt_of_le_of_lt (Nat.div_le_self _ _) ha)

theorem shl_nat (a : Nat) (k : Int) (ha : a < 2 ^ 60) (hk0 : 0 ≤ k) (hk : k < 64)
    (hs : a <<< k.toNat < 2 ^ 60) :
    aFxShlInt (a : Int) k = ((a <<< k.toNat : Nat) : Int) := by
  have e : k = ((k.toNat : Nat) : Int) := (Int.toNat_of_nonneg hk0).symm
  have hk' : k.toNat < 64 := by omega
  rw [e] at hs ⊢
  rw [Int.toNat_natCast] at hs ⊢
  unfold aFxShlInt
  rw [wrap_nat _ (by omega), emod_nat a ha]
  have hm : (Int.emod ((k.toNat : Nat) : Int) 64).toNat = k.toNat := by
    change ((((k.toNat : Nat) : Int) % 64)).toNat = k.toNat
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  simp only [hm, Int.ofNat_eq_natCast]
  exact wrap_nat _ hs


/-! ## Nat models of the extracted plane helpers -/

def R1n (p : Nat) : Nat := ((p >>> 4) &&& 17588159451135) ||| ((p <<< 12) &&& 263886817259520)
def R2n (p : Nat) : Nat := ((p >>> 8) &&& 1095233372415) ||| ((p <<< 8) &&& 280379743338240)

theorem lt60 (p : Nat) (hp : p < 2 ^ 48) : p < 2 ^ 60 :=
  Nat.lt_of_lt_of_le hp (Nat.pow_le_pow_right (by decide) (by decide))

theorem shr_lt (p k : Nat) (hp : p < 2 ^ 60) : p >>> k < 2 ^ 60 := by
  rw [Nat.shiftRight_eq_div_pow]; exact Nat.lt_of_le_of_lt (Nat.div_le_self _ _) hp

theorem shl_lt (p k n : Nat) (hp : p < 2 ^ n) : p <<< k < 2 ^ (n + k) := by
  rw [Nat.shiftLeft_eq, Nat.pow_add]; exact Nat.mul_lt_mul_of_pos_right hp (Nat.two_pow_pos k)

theorem shl_lt60 (p k : Nat) (hk : k ≤ 12) (hp : p < 2 ^ 48) : p <<< k < 2 ^ 60 :=
  Nat.lt_of_lt_of_le (shl_lt p k 48 hp) (Nat.pow_le_pow_right (by decide) (by omega))

theorem and_lt (x m n : Nat) (hm : m < 2 ^ n) : x &&& m < 2 ^ n := Nat.and_lt_two_pow x hm

theorem R1n_lt (p : Nat) : R1n p < 2 ^ 48 :=
  Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))

theorem R2n_lt (p : Nat) : R2n p < 2 ^ 48 :=
  Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))

/-- `rot-r1` never wraps on a 48-bit plane: every extracted fixnum step is the exact Nat operation. -/
theorem rot_r1_exact (p : Nat) (hp : p < 2 ^ 48) : exp_crypto_aes_ct_rot_r1_typed (p : Int) = (R1n p : Int) := by
  have h60 := lt60 p hp
  unfold exp_crypto_aes_ct_rot_r1_typed
  rw [shr_nat p 4 h60 (by decide) (by decide), and_nat _ _ (shr_lt _ _ h60) (by decide) (by decide),
    shl_nat p 12 h60 (by decide) (by decide) (shl_lt60 _ _ (by decide) hp),
    and_nat _ _ (shl_lt60 _ _ (by decide) hp) (by decide) (by decide),
    or_nat _ _ (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))]
  rfl

theorem rot_r2_exact (p : Nat) (hp : p < 2 ^ 48) : exp_crypto_aes_ct_rot_r2_typed (p : Int) = (R2n p : Int) := by
  have h60 := lt60 p hp
  unfold exp_crypto_aes_ct_rot_r2_typed
  rw [shr_nat p 8 h60 (by decide) (by decide), and_nat _ _ (shr_lt _ _ h60) (by decide) (by decide),
    shl_nat p 8 h60 (by decide) (by decide) (shl_lt60 _ _ (by decide) hp),
    and_nat _ _ (shl_lt60 _ _ (by decide) hp) (by decide) (by decide),
    or_nat _ _ (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))]
  rfl

/-- `mix-out` is three exact XORs on 48-bit planes. -/
theorem mix_out_exact (xt v tt rk : Nat) (hx : xt < 2 ^ 48) (hv : v < 2 ^ 48) (ht : tt < 2 ^ 48)
    (hr : rk < 2 ^ 48) :
    exp_crypto_aes_ct_mix_out_typed xt v tt rk = ((xt ^^^ v) ^^^ (R2n tt ^^^ rk) : Nat) := by
  unfold exp_crypto_aes_ct_mix_out_typed
  rw [rot_r2_exact tt ht, xor_nat _ _ (lt60 _ hx) (lt60 _ hv), xor_nat _ _ (lt60 _ (R2n_lt tt)) (lt60 _ hr),
    xor_nat _ _ (lt60 _ (Nat.xor_lt_two_pow hx hv)) (lt60 _ (Nat.xor_lt_two_pow (R2n_lt tt) hr))]

/-! ## OR of disjoint masks is XOR, so the row rotations are GF(2)-linear -/

theorem or_disjoint (x y m n : Nat) (h : m &&& n = 0) : (x &&& m) ||| (y &&& n) = (x &&& m) ^^^ (y &&& n) := by
  apply Nat.eq_of_testBit_eq
  intro i
  have hi : (m &&& n).testBit i = false := by rw [h]; exact Nat.zero_testBit i
  rw [Nat.testBit_and] at hi
  simp only [Nat.testBit_or, Nat.testBit_and, Nat.testBit_xor]
  cases x.testBit i <;> cases y.testBit i <;> cases hm : m.testBit i <;> cases hn : n.testBit i <;>
    simp_all

def R1x (p : Nat) : Nat := ((p >>> 4) &&& 17588159451135) ^^^ ((p <<< 12) &&& 263886817259520)
def R2x (p : Nat) : Nat := ((p >>> 8) &&& 1095233372415) ^^^ ((p <<< 8) &&& 280379743338240)

theorem R1n_eq (p : Nat) : R1n p = R1x p := or_disjoint _ _ _ _ (by decide)
theorem R2n_eq (p : Nat) : R2n p = R2x p := or_disjoint _ _ _ _ (by decide)

theorem shr_xor (a b n : Nat) : (a ^^^ b) >>> n = (a >>> n) ^^^ (b >>> n) := Nat.shiftRight_xor_distrib
theorem shl_xor (a b n : Nat) : (a ^^^ b) <<< n = (a <<< n) ^^^ (b <<< n) := Nat.shiftLeft_xor_distrib
theorem and_xor (a b c : Nat) : (a ^^^ b) &&& c = (a &&& c) ^^^ (b &&& c) := Nat.and_xor_distrib_right

theorem R1x_xor (a b : Nat) : R1x (a ^^^ b) = R1x a ^^^ R1x b := by
  simp only [R1x, shr_xor, shl_xor, and_xor]; ac_rfl
theorem R2x_xor (a b : Nat) : R2x (a ^^^ b) = R2x a ^^^ R2x b := by
  simp only [R2x, shr_xor, shl_xor, and_xor]; ac_rfl


/-! ## Bitsliced MixColumns on the 3-lane plane state -/

abbrev Q := ChaChaGhashAesProofs.Q

/-- Plane `k` (bits `48k .. 48k+47`) of a 384-bit plane state. -/
def pl (S k : Nat) : Nat := (S >>> (48 * k)) &&& 281474976710655

/-- The XOR form of one output plane of the `ct-mix-round` body (zero round key). -/
def mixK (S k : Nat) : Nat :=
  let v := fun j => R1x (pl S j)
  let t := fun j => pl S j ^^^ v j
  let mo := fun xt j => (xt ^^^ v j) ^^^ R2x (t j)
  match k with
  | 0 => mo (t 7) 0
  | 1 => mo (t 0 ^^^ t 7) 1
  | 2 => mo (t 1) 2
  | 3 => mo (t 2 ^^^ t 7) 3
  | 4 => mo (t 3 ^^^ t 7) 4
  | 5 => mo (t 4) 5
  | 6 => mo (t 5) 6
  | _ => mo (t 6) 7

def phi (S : Nat) : Nat := xsum (fun k => mixK S k <<< (48 * k)) 8

theorem pl_xor (a b k : Nat) : pl (a ^^^ b) k = pl a k ^^^ pl b k := by
  simp only [pl, shr_xor, and_xor]

theorem mixK_xor (a b k : Nat) : mixK (a ^^^ b) k = mixK a k ^^^ mixK b k := by
  unfold mixK
  split <;> simp only [pl_xor, R1x_xor, R2x_xor] <;> ac_rfl

theorem phi_xor (a b : Nat) : phi (a ^^^ b) = phi a ^^^ phi b := by
  unfold phi
  rw [← xsum_xor]
  apply xsum_congr
  intro k _
  rw [mixK_xor, shl_xor]

/-- Byte at plane position `p` (`p = 16 lane + 4 row + column`): bit `k` is bit `p` of plane `k`. -/
def byteOf (S p : Nat) : Nat := xsum (fun k => ((S >>> (48 * k + p)) &&& 1) <<< k) 8

def colOf (S l c : Nat) : Q Nat :=
  (byteOf S (16 * l + c), byteOf S (16 * l + 4 + c), byteOf S (16 * l + 8 + c), byteOf S (16 * l + 12 + c))

def selQ (q : Q Nat) (r : Nat) : Nat :=
  match r with
  | 0 => q.1
  | 1 => q.2.1
  | 2 => q.2.2.1
  | _ => q.2.2.2

def qx (x y : Q Nat) : Q Nat := (x.1 ^^^ y.1, x.2.1 ^^^ y.2.1, x.2.2.1 ^^^ y.2.2.1, x.2.2.2 ^^^ y.2.2.2)

/-- The four bytes of a column, written back at lane `l`, column `c` (row `r` at plane bit `16l + 4r + c`). -/
def encCol (q : Q Nat) (l c : Nat) : Nat :=
  xsum (fun r => xsum (fun k => ((selQ q r >>> k) &&& 1) <<< (48 * k + (16 * l + 4 * r + c))) 8) 4

/-- The plane state whose bytes are the column map `f` applied to every column of every lane of `S`. -/
def bsMap (f : Q Nat → Q Nat) (S : Nat) : Nat := xsum (fun l => xsum (fun c => encCol (f (colOf S l c)) l c) 4) 3

theorem byteOf_xor (a b p : Nat) : byteOf (a ^^^ b) p = byteOf a p ^^^ byteOf b p := by
  unfold byteOf
  rw [← xsum_xor]
  exact xsum_congr _ _ _ (fun k _ => by rw [shr_xor, and_xor, shl_xor])

theorem colOf_xor (a b l c : Nat) : colOf (a ^^^ b) l c = qx (colOf a l c) (colOf b l c) := by
  simp only [colOf, qx, byteOf_xor]

theorem selQ_xor (x y : Q Nat) (r : Nat) : selQ (qx x y) r = selQ x r ^^^ selQ y r := by
  unfold selQ qx
  split <;> rfl

theorem encCol_xor (x y : Q Nat) (l c : Nat) : encCol (qx x y) l c = encCol x l c ^^^ encCol y l c := by
  unfold encCol
  rw [← xsum_xor]
  apply xsum_congr
  intro r _
  rw [← xsum_xor]
  apply xsum_congr
  intro k _
  rw [selQ_xor, shr_xor, and_xor, shl_xor]

theorem bsMap_xor (f : Q Nat → Q Nat) (hf : ∀ x y, f (qx x y) = qx (f x) (f y)) (a b : Nat) :
    bsMap f (a ^^^ b) = bsMap f a ^^^ bsMap f b := by
  unfold bsMap
  rw [← xsum_xor]
  apply xsum_congr
  intro l _
  rw [← xsum_xor]
  apply xsum_congr
  intro c _
  rw [colOf_xor, hf, encCol_xor]

theorem mixCol_lin (x y : Q Nat) : mixCol (qx x y) = qx (mixCol x) (mixCol y) := by
  obtain ⟨a0, a1, a2, a3⟩ := x
  obtain ⟨b0, b1, b2, b3⟩ := y
  exact ChaChaGhashAesProofs.mixCol_xor a0 a1 a2 a3 b0 b1 b2 b3

theorem invMixCol_lin (x y : Q Nat) : invMixCol (qx x y) = qx (invMixCol x) (invMixCol y) := by
  obtain ⟨a0, a1, a2, a3⟩ := x
  obtain ⟨b0, b1, b2, b3⟩ := y
  show (m14 (a0 ^^^ b0) ^^^ m11 (a1 ^^^ b1) ^^^ m13 (a2 ^^^ b2) ^^^ m9 (a3 ^^^ b3),
      m9 (a0 ^^^ b0) ^^^ m14 (a1 ^^^ b1) ^^^ m11 (a2 ^^^ b2) ^^^ m13 (a3 ^^^ b3),
      m13 (a0 ^^^ b0) ^^^ m9 (a1 ^^^ b1) ^^^ m14 (a2 ^^^ b2) ^^^ m11 (a3 ^^^ b3),
      m11 (a0 ^^^ b0) ^^^ m13 (a1 ^^^ b1) ^^^ m9 (a2 ^^^ b2) ^^^ m14 (a3 ^^^ b3)) =
    ((m14 a0 ^^^ m11 a1 ^^^ m13 a2 ^^^ m9 a3) ^^^ (m14 b0 ^^^ m11 b1 ^^^ m13 b2 ^^^ m9 b3),
     (m9 a0 ^^^ m14 a1 ^^^ m11 a2 ^^^ m13 a3) ^^^ (m9 b0 ^^^ m14 b1 ^^^ m11 b2 ^^^ m13 b3),
     (m13 a0 ^^^ m9 a1 ^^^ m14 a2 ^^^ m11 a3) ^^^ (m13 b0 ^^^ m9 b1 ^^^ m14 b2 ^^^ m11 b3),
     (m11 a0 ^^^ m13 a1 ^^^ m9 a2 ^^^ m14 a3) ^^^ (m11 b0 ^^^ m13 b1 ^^^ m9 b2 ^^^ m14 b3))
  simp only [m9_xor, m11_xor, m13_xor, m14_xor]
  refine Prod.ext ?_ (Prod.ext ?_ (Prod.ext ?_ ?_)) <;> dsimp only <;> ac_rfl

theorem mix_basis : ∀ j, j < 384 → phi (2 ^ j) = bsMap mixCol (2 ^ j) := by decide +kernel

theorem inv_basis : ∀ j, j < 384 → bsMap invMixCol (phi (2 ^ j)) = 2 ^ j := by decide +kernel


theorem phi_zero : phi 0 = 0 := by decide
theorem bsMap_zero : bsMap mixCol 0 = 0 := by decide
theorem bsMapInv_zero : bsMap invMixCol 0 = 0 := by decide

/-- The XOR form of the plane MixColumns equals FIPS 197 MixColumns on every column of every lane. -/
theorem phi_spec (S : Nat) (hS : S < 2 ^ 384) : phi S = bsMap mixCol S :=
  lin_ext phi (bsMap mixCol) phi_xor (bsMap_xor mixCol mixCol_lin) phi_zero bsMap_zero 384 mix_basis S hS

/-- The plane MixColumns is inverted by FIPS 197 InvMixColumns on every 384-bit plane state. -/
theorem phi_invertible (S : Nat) (hS : S < 2 ^ 384) : bsMap invMixCol (phi S) = S :=
  lin_ext (fun S => bsMap invMixCol (phi S)) (fun S => S)
    (fun a b => by simp only [phi_xor, bsMap_xor invMixCol invMixCol_lin])
    (fun _ _ => rfl) (by decide) rfl 384 inv_basis S hS

theorem pl_basis : ∀ k, k < 8 → ∀ j, j < 384 → pl (phi (2 ^ j)) k = mixK (2 ^ j) k := by decide +kernel

theorem pl_phi (k : Nat) (hk : k < 8) (S : Nat) (hS : S < 2 ^ 384) : pl (phi S) k = mixK S k :=
  lin_ext (fun S => pl (phi S) k) (fun S => mixK S k) (fun a b => by simp only [phi_xor, pl_xor])
    (fun a b => mixK_xor a b k) (by simp [pl, phi_zero]) (by unfold mixK; split <;> simp [pl, R1x, R2x]) 384 (pl_basis k hk) S hS


/-! ## The extracted helpers compose to the `ct-mix-round` planes -/

/-- The MixColumns + AddRoundKey body of `ct-mix-round` in lib/exp/crypto_aes_ct.aln, over the extracted
  `rot-r1`, `mix-out` and the extracted `fxxor` semantics. `ct-mix-round` itself returns eight values, which
  alien-lean models only inside `bind`, so its eight-way wiring is written out here line for line. -/
def ctMixRound (u rk : Nat → Int) (k : Nat) : Int :=
  let v := fun j => exp_crypto_aes_ct_rot_r1_typed (u j)
  let t := fun j => aFxXorInt (u j) (v j)
  let mo := fun xt j => exp_crypto_aes_ct_mix_out_typed xt (v j) (t j) (rk j)
  match k with
  | 0 => mo (t 7) 0
  | 1 => mo (aFxXorInt (t 0) (t 7)) 1
  | 2 => mo (t 1) 2
  | 3 => mo (aFxXorInt (t 2) (t 7)) 3
  | 4 => mo (aFxXorInt (t 3) (t 7)) 4
  | 5 => mo (t 4) 5
  | 6 => mo (t 5) 6
  | _ => mo (t 6) 7

theorem pl_lt (S k : Nat) : pl S k < 2 ^ 48 := and_lt _ _ _ (by decide)

theorem R1x_lt (p : Nat) : R1x p < 2 ^ 48 := by rw [← R1n_eq]; exact R1n_lt p

theorem ctMixRound_nat (S : Nat) (rk : Nat → Nat) (hrk : ∀ j, rk j < 2 ^ 48) (k : Nat) (hk : k < 8) :
    ctMixRound (fun j => (pl S j : Int)) (fun j => (rk j : Int)) k = ((mixK S k ^^^ rk k : Nat) : Int) := by
  have hv : ∀ j, exp_crypto_aes_ct_rot_r1_typed (pl S j : Int) = (R1x (pl S j) : Int) := fun j => by
    rw [rot_r1_exact _ (pl_lt S j), R1n_eq]
  have htl : ∀ j, pl S j ^^^ R1x (pl S j) < 2 ^ 48 := fun j => Nat.xor_lt_two_pow (pl_lt S j) (R1x_lt _)
  have ht : ∀ j, aFxXorInt (pl S j : Int) (R1x (pl S j) : Int) = ((pl S j ^^^ R1x (pl S j) : Nat) : Int) :=
    fun j => xor_nat _ _ (lt60 _ (pl_lt S j)) (lt60 _ (R1x_lt _))
  have h7 : ∀ j, aFxXorInt ((pl S j ^^^ R1x (pl S j) : Nat) : Int) ((pl S 7 ^^^ R1x (pl S 7) : Nat) : Int) =
      (((pl S j ^^^ R1x (pl S j)) ^^^ (pl S 7 ^^^ R1x (pl S 7)) : Nat) : Int) :=
    fun j => xor_nat _ _ (lt60 _ (htl j)) (lt60 _ (htl 7))
  have hmo : ∀ (x : Nat), x < 2 ^ 48 → ∀ j, exp_crypto_aes_ct_mix_out_typed (x : Int) (R1x (pl S j) : Int)
      ((pl S j ^^^ R1x (pl S j) : Nat) : Int) (rk j : Int) =
      (((x ^^^ R1x (pl S j)) ^^^ R2x (pl S j ^^^ R1x (pl S j))) ^^^ rk j : Nat) := fun x hx j => by
    rw [mix_out_exact _ _ _ _ hx (R1x_lt _) (htl j) (hrk j), R2n_eq, Nat.xor_assoc (x ^^^ _)]
  have hk8 : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 := by omega
  rcases hk8 with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> unfold ctMixRound mixK <;>
    simp only [hv, ht, h7] <;>
    rw [hmo _ (by first | exact htl _ | exact Nat.xor_lt_two_pow (htl _) (htl 7))]

/-- Every output plane of the extracted `ct-mix-round` body is plane `k` of FIPS 197 MixColumns applied to
  the input planes, XORed with the round-key plane, with no fixnum wrap (inputs are 48-bit planes). -/
theorem ct_mix_round_spec (S : Nat) (hS : S < 2 ^ 384) (rk : Nat → Nat) (hrk : ∀ j, rk j < 2 ^ 48)
    (k : Nat) (hk : k < 8) :
    ctMixRound (fun j => (pl S j : Int)) (fun j => (rk j : Int)) k = ((pl (bsMap mixCol S) k ^^^ rk k : Nat) : Int) := by
  rw [ctMixRound_nat S rk hrk k hk, ← phi_spec S hS, pl_phi k hk S hS]


/-! ## ShiftRows on one plane -/

def SRn (p : Nat) : Nat :=
  (((p &&& 64425492495) ||| ((p >>> 1) &&& 481043677296)) |||
    (((p <<< 3) &&& 549764202624) ||| ((p >>> 2) &&& 3298585215744))) |||
  ((((p <<< 2) &&& 13194340862976) ||| ((p >>> 3) &&& 17592454483968)) ||| ((p <<< 1) &&& 246294362775552))

def SRx (p : Nat) : Nat :=
  (((p &&& 64425492495) ^^^ ((p >>> 1) &&& 481043677296)) ^^^
    (((p <<< 3) &&& 549764202624) ^^^ ((p >>> 2) &&& 3298585215744))) ^^^
  ((((p <<< 2) &&& 13194340862976) ^^^ ((p >>> 3) &&& 17592454483968)) ^^^ ((p <<< 1) &&& 246294362775552))

theorem sub_and (a m : Nat) : (a &&& m) &&& m = a &&& m := by rw [Nat.and_assoc, Nat.and_self]

theorem sub_xor (x y m n : Nat) (hx : x &&& m = x) (hy : y &&& n = y) (h : m &&& n = 0) :
    (x ^^^ y) &&& (m ||| n) = x ^^^ y := by
  apply Nat.eq_of_testBit_eq
  intro i
  have ex := congrArg (fun z => Nat.testBit z i) hx
  have ey := congrArg (fun z => Nat.testBit z i) hy
  have ei := congrArg (fun z => Nat.testBit z i) h
  simp only [Nat.testBit_and, Nat.testBit_or, Nat.testBit_xor, Nat.zero_testBit] at ex ey ei ⊢
  cases hxi : x.testBit i <;> cases hyi : y.testBit i <;> cases hmi : m.testBit i <;> cases hni : n.testBit i <;>
    simp_all

theorem disj_or (x y m n : Nat) (hx : x &&& m = x) (hy : y &&& n = y) (h : m &&& n = 0) :
    x ||| y = x ^^^ y := by
  apply Nat.eq_of_testBit_eq
  intro i
  have ex := congrArg (fun z => Nat.testBit z i) hx
  have ey := congrArg (fun z => Nat.testBit z i) hy
  have ei := congrArg (fun z => Nat.testBit z i) h
  simp only [Nat.testBit_and, Nat.testBit_or, Nat.testBit_xor, Nat.zero_testBit] at ex ey ei ⊢
  cases hxi : x.testBit i <;> cases hyi : y.testBit i <;> cases hmi : m.testBit i <;> cases hni : n.testBit i <;>
    simp_all

theorem SRn_eq (p : Nat) : SRn p = SRx p := by
  have hab := disj_or _ _ _ _ (sub_and p 64425492495) (sub_and (p >>> 1) 481043677296) (by decide)
  have sab := sub_xor _ _ _ _ (sub_and p 64425492495) (sub_and (p >>> 1) 481043677296) (by decide)
  have hcd := disj_or _ _ _ _ (sub_and (p <<< 3) 549764202624) (sub_and (p >>> 2) 3298585215744) (by decide)
  have scd := sub_xor _ _ _ _ (sub_and (p <<< 3) 549764202624) (sub_and (p >>> 2) 3298585215744) (by decide)
  have hef := disj_or _ _ _ _ (sub_and (p <<< 2) 13194340862976) (sub_and (p >>> 3) 17592454483968) (by decide)
  have sef := sub_xor _ _ _ _ (sub_and (p <<< 2) 13194340862976) (sub_and (p >>> 3) 17592454483968) (by decide)
  have habcd := disj_or _ _ _ _ sab scd (by decide)
  have sabcd := sub_xor _ _ _ _ sab scd (by decide)
  have hefg := disj_or _ _ _ _ sef (sub_and (p <<< 1) 246294362775552) (by decide)
  have sefg := sub_xor _ _ _ _ sef (sub_and (p <<< 1) 246294362775552) (by decide)
  have hall := disj_or _ _ _ _ sabcd sefg (by decide)
  unfold SRn SRx
  rw [hab, hcd, hef, habcd, hefg, hall]

/-- FIPS 197 ShiftRows source position of plane bit `16 l + 4 r + c`: column `c + r mod 4` of the same row. -/
def srcSR (q : Nat) : Nat := 16 * (q / 16) + 4 * (q % 16 / 4) + (q % 4 + q % 16 / 4) % 4

def srSpec (p : Nat) : Nat := xsum (fun q => ((p >>> srcSR q) &&& 1) <<< q) 48

theorem SRx_xor (a b : Nat) : SRx (a ^^^ b) = SRx a ^^^ SRx b := by
  simp only [SRx, shr_xor, shl_xor, and_xor]; ac_rfl

theorem srSpec_xor (a b : Nat) : srSpec (a ^^^ b) = srSpec a ^^^ srSpec b := by
  unfold srSpec
  rw [← xsum_xor]
  exact xsum_congr _ _ _ (fun q _ => by rw [shr_xor, and_xor, shl_xor])

theorem sr_basis : ∀ j, j < 48 → SRx (2 ^ j) = srSpec (2 ^ j) := by decide +kernel

/-- The extracted `shift-rows` is exactly the FIPS 197 ShiftRows bit permutation on every 48-bit plane, and
  none of its fixnum shifts, masks or ORs wraps. -/
theorem shift_rows_spec (p : Nat) (hp : p < 2 ^ 48) :
    exp_crypto_aes_ct_shift_rows_typed (p : Int) = (srSpec p : Int) := by
  have h60 := lt60 p hp
  have hand : ∀ (x : Nat) (m : Int), x < 2 ^ 60 → 0 ≤ m → m < 2 ^ 48 →
      aFxAndInt (x : Int) m = ((x &&& m.toNat : Nat) : Int) :=
    fun x m hx h0 hm => and_nat x m hx h0 (Int.lt_of_lt_of_le hm (by decide))
  unfold exp_crypto_aes_ct_shift_rows_typed
  rw [hand p _ h60 (by decide) (by decide),
    shr_nat p 1 h60 (by decide) (by decide), hand _ _ (shr_lt _ _ h60) (by decide) (by decide),
    shl_nat p 3 h60 (by decide) (by decide) (shl_lt60 _ _ (by decide) hp),
    hand _ _ (shl_lt60 _ _ (by decide) hp) (by decide) (by decide),
    shr_nat p 2 h60 (by decide) (by decide), hand _ _ (shr_lt _ _ h60) (by decide) (by decide),
    shl_nat p 2 h60 (by decide) (by decide) (shl_lt60 _ _ (by decide) hp),
    hand _ _ (shl_lt60 _ _ (by decide) hp) (by decide) (by decide),
    shr_nat p 3 h60 (by decide) (by decide), hand _ _ (shr_lt _ _ h60) (by decide) (by decide),
    shl_nat p 1 h60 (by decide) (by decide) (shl_lt60 _ _ (by decide) hp),
    hand _ _ (shl_lt60 _ _ (by decide) hp) (by decide) (by decide)]
  have a60 : ∀ (x : Nat) (m : Int), m.toNat < 2 ^ 48 → x &&& m.toNat < 2 ^ 60 :=
    fun x m hm => lt60 _ (and_lt _ _ _ hm)
  rw [or_nat _ _ (a60 _ _ (by decide)) (a60 _ _ (by decide)),
    or_nat _ _ (a60 _ _ (by decide)) (a60 _ _ (by decide)),
    or_nat _ _ (lt60 _ (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))))
      (lt60 _ (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide)))),
    or_nat _ _ (a60 _ _ (by decide)) (a60 _ _ (by decide)),
    or_nat _ _ (lt60 _ (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide))))
      (a60 _ _ (by decide)),
    or_nat _ _ (lt60 _ (Nat.or_lt_two_pow (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide)))
        (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide)))))
      (lt60 _ (Nat.or_lt_two_pow (Nat.or_lt_two_pow (and_lt _ _ _ (by decide)) (and_lt _ _ _ (by decide)))
        (and_lt _ _ _ (by decide))))]
  have e : SRn p = srSpec p := by
    rw [SRn_eq]
    exact lin_ext SRx srSpec SRx_xor srSpec_xor (by decide) (by decide) 48 sr_basis p hp
  rw [← e]
  rfl


/-! ## SubBytes: the bitsliced Boyar-Peralta circuit is the FIPS 197 S-box -/

/-- Inversion in GF(2^8) as `b^254` (so `0 ↦ 0`), by the addition chain 2, 3, 6, 12, 15, 30, 60, 120, 240,
  252, 254. -/
def ginv (b : Nat) : Nat :=
  let x2 := gf8mul b b
  let x3 := gf8mul x2 b
  let x6 := gf8mul x3 x3
  let x12 := gf8mul x6 x6
  let x15 := gf8mul x12 x3
  let x30 := gf8mul x15 x15
  let x60 := gf8mul x30 x30
  let x120 := gf8mul x60 x60
  let x240 := gf8mul x120 x120
  let x252 := gf8mul x240 x12
  gf8mul x252 x2

def rotl8 (b n : Nat) : Nat := ((b <<< n) ||| (b >>> (8 - n))) &&& 255

/-- The FIPS 197 5.1.1 affine map over GF(2): `b ^ rotl 1 ^ rotl 2 ^ rotl 3 ^ rotl 4 ^ 0x63`. -/
def affine (b : Nat) : Nat := b ^^^ rotl8 b 1 ^^^ rotl8 b 2 ^^^ rotl8 b 3 ^^^ rotl8 b 4 ^^^ 99

/-- The canonical algebraic S-box: multiplicative inverse in GF(2^8), then the affine map. -/
def sboxSpec (b : Nat) : Nat := affine (ginv b)

/-- `ginv` is the multiplicative inverse modulo `x^8 + x^4 + x^3 + x + 1` of every nonzero byte. -/
theorem ginv_inverse : ∀ b, b < 256 → b ≠ 0 → gf8mul b (ginv b) = 1 ∧ ginv b < 256 := by decide +kernel

/-- The algebraic S-box equals the FIPS 197 Figure 7 table on all 256 bytes. -/
theorem sbox_spec_table : ∀ b, b < 256 → sboxSpec b = sb b := by decide +kernel

/-- FIPS 197 SubWord: the S-box applied to each of the four bytes of a 32-bit word. -/
def subWordSpec (w : Nat) : Nat := xsum (fun i => sb ((w >>> (8 * i)) &&& 255) <<< (8 * i)) 4

/-- Every byte value in every lane (other lanes zero) goes through the extracted 113-gate circuit to its
  S-box image, including `S(0) = 0x63` in the idle lanes. Kernel-checked for all 1024 inputs. -/
theorem sub_word_lanes : ∀ i, i < 4 → ∀ b, b < 256 →
    exp_crypto_aes_ct_aes_ct_sub_word_typed ((b <<< (8 * i) : Nat) : Int) = (subWordSpec (b <<< (8 * i)) : Int) := by
  decide +kernel

/-- Four distinct bytes per word (`b`, `b ^ 0x55`, `b ^ 0xAA`, `b ^ 0xFF`): every lane sees all 256 values
  while the other three lanes are busy. -/
def mixW (b : Nat) : Nat := b ||| ((b ^^^ 85) <<< 8) ||| ((b ^^^ 170) <<< 16) ||| ((b ^^^ 255) <<< 24)

theorem sub_word_mixed : ∀ b, b < 256 →
    exp_crypto_aes_ct_aes_ct_sub_word_typed (mixW b : Int) = (subWordSpec (mixW b) : Int) := by
  decide +kernel

/-- Byte form: the extracted circuit maps every byte `b` (lane 0) to the algebraic `affine (b^-1)`. -/
theorem sub_word_sbox (b : Nat) (hb : b < 256) :
    exp_crypto_aes_ct_aes_ct_sub_word_typed (b : Int) % 256 = (sboxSpec b : Int) := by
  have h := sub_word_lanes 0 (by decide) b hb
  have hs : ∀ c, c < 256 → (subWordSpec c : Int) % 256 = (sboxSpec c : Int) := by decide +kernel
  simp only [Nat.mul_zero, Nat.shiftLeft_zero] at h
  rw [h, hs b hb]

/-! ## xtime (`rcon-next`): multiplication by x in GF(2^8) -/

/-- Inverse of `xtime`: an odd image came from a byte with its top bit set. -/
def xtInv (c : Nat) : Nat := if c % 2 = 1 then ((c ^^^ 27) >>> 1) ||| 128 else c >>> 1

theorem rcon_next_xt : ∀ a : Nat, a < 256 → exp_crypto_aes_ct_rcon_next_typed (a : Int) = (xt a : Int) := by
  decide +kernel

/-- The extracted branch-free `xtime` is multiplication by `x` modulo `x^8 + x^4 + x^3 + x + 1` on every byte. -/
theorem rcon_next_gf (a : Nat) (ha : a < 256) : exp_crypto_aes_ct_rcon_next_typed (a : Int) = (gf8mul 2 a : Int) := by
  rw [rcon_next_xt a ha, (xtime_exact a ha).2.2]

/-- The extracted `xtime` is GF(2)-linear on bytes. -/
theorem rcon_next_linear (a b : Nat) (ha : a < 256) (hb : b < 256) :
    exp_crypto_aes_ct_rcon_next_typed ((a ^^^ b : Nat) : Int) =
      aFxXorInt (exp_crypto_aes_ct_rcon_next_typed a) (exp_crypto_aes_ct_rcon_next_typed b) := by
  rw [rcon_next_xt _ (Nat.xor_lt_two_pow (n := 8) ha hb), rcon_next_xt a ha, rcon_next_xt b hb, xt_xor,
    xor_nat _ _ (Nat.lt_trans (xt_lt a) (by decide)) (Nat.lt_trans (xt_lt b) (by decide))]

theorem xt_bijective : ∀ a, a < 256 → xtInv (xt a) = a ∧ xt (xtInv a) = a ∧ xtInv a < 256 := by decide +kernel

/-- The extracted `xtime` is a bijection on bytes (multiplication by the unit `x`). -/
theorem rcon_next_bijective (a b : Nat) (ha : a < 256) (hb : b < 256)
    (h : exp_crypto_aes_ct_rcon_next_typed (a : Int) = exp_crypto_aes_ct_rcon_next_typed (b : Int)) : a = b := by
  rw [rcon_next_xt a ha, rcon_next_xt b hb] at h
  have h' : xt a = xt b := Int.ofNat.inj h
  rw [← (xt_bijective a ha).1, ← (xt_bijective b hb).1, h']

/-- Column MixColumns is invertible over GF(2^8) (the circulant matrices are inverse). -/
theorem mixColumn_invertible (a0 a1 a2 a3 : Nat) (h0 : a0 < 256) (h1 : a1 < 256) (h2 : a2 < 256) (h3 : a3 < 256) :
    invMixCol (mixCol (a0, a1, a2, a3)) = (a0, a1, a2, a3) ∧ mixCol (invMixCol (a0, a1, a2, a3)) = (a0, a1, a2, a3) :=
  ⟨invMix_mix a0 a1 a2 a3 h0 h1 h2 h3, mix_invMix a0 a1 a2 a3 h0 h1 h2 h3⟩

#print axioms wrap_nat
#print axioms emod_nat
#print axioms and_nat
#print axioms or_nat
#print axioms xor_nat
#print axioms shr_nat
#print axioms shl_nat
#print axioms lt60
#print axioms shr_lt
#print axioms shl_lt
#print axioms shl_lt60
#print axioms and_lt
#print axioms R1n_lt
#print axioms R2n_lt
#print axioms rot_r1_exact
#print axioms rot_r2_exact
#print axioms mix_out_exact
#print axioms or_disjoint
#print axioms R1n_eq
#print axioms R2n_eq
#print axioms shr_xor
#print axioms shl_xor
#print axioms and_xor
#print axioms R1x_xor
#print axioms R2x_xor
#print axioms pl_xor
#print axioms mixK_xor
#print axioms phi_xor
#print axioms byteOf_xor
#print axioms colOf_xor
#print axioms selQ_xor
#print axioms encCol_xor
#print axioms bsMap_xor
#print axioms mixCol_lin
#print axioms invMixCol_lin
#print axioms mix_basis
#print axioms inv_basis
#print axioms phi_zero
#print axioms bsMap_zero
#print axioms bsMapInv_zero
#print axioms phi_spec
#print axioms phi_invertible
#print axioms pl_basis
#print axioms pl_phi
#print axioms pl_lt
#print axioms R1x_lt
#print axioms ctMixRound_nat
#print axioms ct_mix_round_spec
#print axioms sub_and
#print axioms sub_xor
#print axioms disj_or
#print axioms SRn_eq
#print axioms SRx_xor
#print axioms srSpec_xor
#print axioms sr_basis
#print axioms shift_rows_spec
#print axioms ginv_inverse
#print axioms sbox_spec_table
#print axioms sub_word_lanes
#print axioms sub_word_mixed
#print axioms sub_word_sbox
#print axioms rcon_next_xt
#print axioms rcon_next_gf
#print axioms rcon_next_linear
#print axioms xt_bijective
#print axioms rcon_next_bijective
#print axioms mixColumn_invertible

end AesCtExtractedProof
