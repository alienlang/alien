-- @alien-proof: design-spec
/-
  Poly1305Proofs: GF(2^130 - 5) arithmetic of `lib/crypto.aln` and `lib/acr_tls_mods/acr_tls_poly1305.aln`
  (`poly1305-run`, `poly1305-loop`, `poly1305-finish`), modelled line for line.
  Init-only Lean 4 (no Mathlib, no Lake).

  What is proved:
  1. Fixnums. Alien `i64` values are 61-bit signed fixnums: `fxWrap` reduces into `[-2^60, 2^60)`,
     `fxAdd`/`fxSub`/`fxMul`/`fxShl` wrap, `fxShr` is an arithmetic (floor) shift, and
     `fxAnd`/`fxOr`/`fxXor` act on the 61-bit two's complement pattern.
  2. RFC 8439 §2.5 clamping. `clampRLimbs` / `fxClampRLimbs` restrict each limb (`r0 <= 0x03ffffff`,
     `r1 <= 0x03ffff03`, `r2 <= 0x03ffc0ff`, `r3 <= 0x03f03fff`, `r4 <= 0x000fffff < 2^20`), match
     the exact RFC 8439 128-bit clamp mask `0x0ffffffc0ffffffc0ffffffc0fffffff` and byte-level
     clamping, and avoid 61-bit overflow.
  3. Block step & 61-bit fixnum safety. On `LoopInv h` (`h0,h2,h3,h4 < B`, `h1 < B + 38` where
     `B = 2^26`), every intermediate sum and product (`s1..s4`, `d0..d4`, carries, `a0`) stays
     strictly below `2^58 < 2^60`, `fxPolyStep` equals the exact natural-number step `polyStep`,
     `polyStep` preserves `LoopInv` (and therefore `ReachableDomain`: `h0,h2,h3,h4 < B`,
     `h1 < 2*B - 1`), and computes `((h + m) * r) mod (2^130 - 5)`.
  4. Final reduction (`poly1305-finish`) on BOTH `acr_tls_poly1305.aln` (1-carry) and
     `lib/crypto.aln` (2-carry):
     - On `ReachableDomain` (`h0,h2,h3,h4 < B`, `h1 < 2*B - 1`), both finalizers agree, produce
       all five limbs strictly `< B`, and compute canonical `h mod (2^130 - 5)` via branch-free
       mask selection (`keep = fxShr g4 26` in `{0, -1}`, `reduce = fxXor keep (-1)`), followed
       by exact `+ s mod 2^128` 32-bit word packing with zero 61-bit overflow.
     - On the wider standalone domain (`h0 < 2*B, h1 < 2*B - 1, h2 < B - 1, h3 < B, h4 < B`),
       `lib/crypto.aln`'s 2-carry finalizer still produces canonical limbs `< B` and exact
       `(h mod (2^130 - 5) + s) mod 2^128`.
  5. Explicit out-of-domain regression witnesses:
     - `(B, 2*B - 1, B - 2, 1, 0)` violates BOTH `acr_tls_poly1305.aln` (1-carry) and
       `lib/crypto.aln` (2-carry) on both canonical limb bounds and packed 128-bit output.
     - `(B, B - 1, 1, 0, 0)` lies in `lib/crypto.aln`'s standalone domain (passes 2-carry),
       yet violates `acr_tls_poly1305.aln` (1-carry) on both limb bounds and packed output.
     - `(B - 1, 2*B - 1, B - 1, B - 1, B - 1)` has `h0,h2,h3,h4 < B` and `h1 = 2*B - 1`, yet
       violates `acr_tls_poly1305.aln`'s canonical limb postcondition, proving `h1 < 2*B - 1` is sharp.
  6. Full RFC 8439 §2.5.2 test vector: kernel-checked exact 16-byte tag
     `a8061dc1305136c6c22b8baf0c0127a9` for `"Cryptographic Forum Research Group"`.
-/

namespace Poly1305Proofs

-- ============================================================================
-- 1. Constants & 61-bit Signed Fixnum Model
-- ============================================================================

def FX_MOD : Nat := 2 ^ 61
def FX_HALF : Nat := 2 ^ 60
def B : Nat := 2 ^ 26
def MASK26 : Nat := 2 ^ 26 - 1
def MASK32 : Nat := 2 ^ 32 - 1
def P1305 : Nat := 2 ^ 130 - 5

def CLAMP_R0 : Nat := 67108863   -- 0x03ffffff
def CLAMP_R1 : Nat := 67108611   -- 0x03ffff03
def CLAMP_R2 : Nat := 67092735   -- 0x03ffc0ff
def CLAMP_R3 : Nat := 66076671   -- 0x03f03fff
def CLAMP_R4 : Nat := 1048575    -- 0x000fffff
def CLAMP_MASK128 : Nat := 0x0ffffffc0ffffffc0ffffffc0fffffff

theorem constants_eq :
    B = 67108864 ∧ MASK26 = 67108863 ∧ MASK32 = 4294967295 ∧
    P1305 = B ^ 5 - 5 ∧ B ^ 5 = 2 ^ 130 := by
  decide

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
def fxU32 (a : Int) : Int := fxAnd a (MASK32 : Int)

theorem fxWrap_of_range (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    fxWrap x = x := by
  unfold fxWrap; omega

theorem fxWrap_emod (x : Int) : fxWrap x % 2 ^ 61 = x % 2 ^ 61 := by
  unfold fxWrap; omega

theorem fxAdd_nat (a b : Nat) (h : a + b < 2 ^ 60) :
    fxAdd a b = ((a + b : Nat) : Int) := by
  unfold fxAdd; rw [fxWrap_of_range] <;> omega

theorem fxSub_range (a b : Int) (h1 : -(2 ^ 60 : Int) ≤ a - b) (h2 : a - b < 2 ^ 60) :
    fxSub a b = a - b := by
  unfold fxSub; exact fxWrap_of_range (a - b) h1 h2

theorem fxMul_nat (a b : Nat) (h : a * b < 2 ^ 60) :
    fxMul a b = ((a * b : Nat) : Int) := by
  unfold fxMul; rw [fxWrap_of_range] <;> push_cast <;> omega

theorem fxShr_nat (a n : Nat) :
    fxShr a n = ((a / 2 ^ n : Nat) : Int) := by
  unfold fxShr; push_cast; rfl

theorem fxShl_nat (a n : Nat) (h : a * 2 ^ n < 2 ^ 60) :
    fxShl a n = ((a * 2 ^ n : Nat) : Int) := by
  unfold fxShl
  have hc : (a : Int) * (2 ^ n : Int) = ((a * 2 ^ n : Nat) : Int) := by push_cast; rfl
  rw [hc, fxWrap_of_range] <;> omega

theorem toU_nat (a : Nat) (h : a < 2 ^ 61) : toU a = a := by
  unfold toU; omega

theorem fromU_small (u : Nat) (h : u < 2 ^ 60) : fromU u = u := by
  unfold fromU; rw [fxWrap_of_range] <;> omega

theorem fxAnd_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    fxAnd a b = ((a &&& b : Nat) : Int) := by
  unfold fxAnd
  rw [toU_nat a (by omega), toU_nat b (by omega)]
  have hle : a &&& b ≤ a := Nat.and_le_left
  exact fromU_small _ (by omega)

theorem fxAnd_mask (a k : Nat) (ha : a < 2 ^ 61) (hk : k ≤ 60) :
    fxAnd a ((2 ^ k - 1 : Nat) : Int) = ((a % 2 ^ k : Nat) : Int) := by
  have hp : 2 ^ k ≤ 2 ^ 60 := Nat.pow_le_pow_right (by decide) hk
  have hp0 : 0 < 2 ^ k := Nat.two_pow_pos k
  unfold fxAnd
  rw [toU_nat a ha, toU_nat _ (by omega), Nat.and_two_pow_sub_one_eq_mod]
  have : a % 2 ^ k < 2 ^ k := Nat.mod_lt _ hp0
  exact fromU_small _ (by omega)

theorem fxOr_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    fxOr a b = ((a ||| b : Nat) : Int) := by
  unfold fxOr
  rw [toU_nat a (by omega), toU_nat b (by omega)]
  have hlt : a ||| b < 2 ^ 60 := Nat.or_lt_two_pow ha hb
  exact fromU_small _ hlt

theorem fxU32_nat (a : Nat) (ha : a < 2 ^ 61) :
    fxU32 a = ((a % 2 ^ 32 : Nat) : Int) := by
  unfold fxU32 MASK32
  exact fxAnd_mask a 32 ha (by decide)

theorem fxShr_neg1_26 : fxShr (-1) 26 = -1 := by decide
theorem fxShr_zero_26 : fxShr 0 26 = 0 := by decide
theorem fxXor_neg1_neg1 : fxXor (-1) (-1) = 0 := by decide
theorem fxXor_zero_neg1 : fxXor 0 (-1) = -1 := by decide

theorem fxAnd_zero_right (a : Nat) (ha : a < 2 ^ 60) : fxAnd a 0 = 0 := by
  have h := fxAnd_nat a 0 ha (by decide)
  simpa using h

theorem fxAnd_neg1_right (a : Nat) (ha : a < 2 ^ 60) : fxAnd a (-1) = (a : Int) := by
  unfold fxAnd
  rw [toU_nat a (by omega), show toU (-1) = 2 ^ 61 - 1 by decide,
      Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt (by omega)]
  exact fromU_small a ha

theorem fxOr_zero_right (a : Nat) (ha : a < 2 ^ 60) : fxOr a 0 = (a : Int) := by
  have h := fxOr_nat a 0 ha (by decide)
  simpa using h

theorem fxOr_zero_left (a : Nat) (ha : a < 2 ^ 60) : fxOr 0 a = (a : Int) := by
  have h := fxOr_nat 0 a (by decide) ha
  simpa using h

theorem or_shift_eq_add (lo hi k : Nat) (hlo : lo < 2 ^ k) :
    lo ||| (hi * 2 ^ k) = lo + hi * 2 ^ k := by
  rw [show lo + hi * 2 ^ k = 2 ^ k * hi + lo by rw [Nat.add_comm, Nat.mul_comm],
      show hi * 2 ^ k = hi <<< k by rw [Nat.shiftLeft_eq]]
  apply Nat.eq_of_testBit_eq
  intro j
  rw [Nat.testBit_or, Nat.testBit_shiftLeft, Nat.testBit_two_pow_mul_add _ hlo]
  by_cases hj : j < k
  · simp [hj, Nat.not_le.mpr hj]
  · have hnj : k ≤ j := Nat.le_of_not_lt hj
    have hx : lo.testBit j = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hlo (Nat.pow_le_pow_right (by decide) hnj))
    simp [hj, hnj, hx]

-- ============================================================================
-- 2. 5x26-bit Limb Representation & Little-Endian Byte Decoding
-- ============================================================================

structure Limbs5 where
  h0 : Nat
  h1 : Nat
  h2 : Nat
  h3 : Nat
  h4 : Nat
deriving Repr, DecidableEq

structure FxLimbs5 where
  h0 : Int
  h1 : Int
  h2 : Int
  h3 : Int
  h4 : Int
deriving Repr, DecidableEq

def limbsVal (h : Limbs5) : Nat :=
  h.h0 + h.h1 * B + h.h2 * B ^ 2 + h.h3 * B ^ 3 + h.h4 * B ^ 4

def toFx (h : Limbs5) : FxLimbs5 :=
  ⟨h.h0, h.h1, h.h2, h.h3, h.h4⟩

def AllLtB (h : Limbs5) : Prop :=
  h.h0 < B ∧ h.h1 < B ∧ h.h2 < B ∧ h.h3 < B ∧ h.h4 < B

def byteAt (bs : List Nat) (i : Nat) : Nat :=
  bs.getD i 0

def u32At (bs : List Nat) (off : Nat) : Nat :=
  byteAt bs off + byteAt bs (off + 1) * 2 ^ 8 +
  byteAt bs (off + 2) * 2 ^ 16 + byteAt bs (off + 3) * 2 ^ 24

def leBytesVal : List Nat → Nat
  | [] => 0
  | b :: rest => b + 256 * leBytesVal rest

def le16Val (bs : List Nat) : Nat :=
  byteAt bs 0 + byteAt bs 1 * 2 ^ 8 + byteAt bs 2 * 2 ^ 16 + byteAt bs 3 * 2 ^ 24 +
  byteAt bs 4 * 2 ^ 32 + byteAt bs 5 * 2 ^ 40 + byteAt bs 6 * 2 ^ 48 + byteAt bs 7 * 2 ^ 56 +
  byteAt bs 8 * 2 ^ 64 + byteAt bs 9 * 2 ^ 72 + byteAt bs 10 * 2 ^ 80 + byteAt bs 11 * 2 ^ 88 +
  byteAt bs 12 * 2 ^ 96 + byteAt bs 13 * 2 ^ 104 + byteAt bs 14 * 2 ^ 112 + byteAt bs 15 * 2 ^ 120

def ValidBytes16 (bs : List Nat) : Prop :=
  ∀ i, i < 16 → byteAt bs i < 256

theorem u32At_lt (bs : List Nat) (off : Nat)
    (h0 : byteAt bs off < 256) (h1 : byteAt bs (off + 1) < 256)
    (h2 : byteAt bs (off + 2) < 256) (h3 : byteAt bs (off + 3) < 256) :
    u32At bs off < 2 ^ 32 := by
  unfold u32At; omega

def loadBlockLimbs (blk : List Nat) (hibit : Nat) : Limbs5 :=
  { h0 := u32At blk 0 % B
    h1 := (u32At blk 3 / 4) % B
    h2 := (u32At blk 6 / 16) % B
    h3 := (u32At blk 9 / 64) % B
    h4 := u32At blk 12 / 256 + hibit }

def fxLoadBlockLimbs (blk : List Nat) (hibit : Nat) : FxLimbs5 :=
  { h0 := fxAnd (u32At blk 0) MASK26
    h1 := fxAnd (fxShr (u32At blk 3) 2) MASK26
    h2 := fxAnd (fxShr (u32At blk 6) 4) MASK26
    h3 := fxAnd (fxShr (u32At blk 9) 6) MASK26
    h4 := fxAdd (fxShr (u32At blk 12) 8) hibit }

def BlockBound (m : Limbs5) : Prop :=
  m.h0 < B ∧ m.h1 < B ∧ m.h2 < B ∧ m.h3 < B ∧ m.h4 < 2 ^ 25

theorem loadBlock_bounds (blk : List Nat) (hibit : Nat)
    (hv : ValidBytes16 blk) (hhi : hibit ≤ 2 ^ 24) :
    BlockBound (loadBlockLimbs blk hibit) := by
  have hb : ∀ i, i < 16 → byteAt blk i < 256 := hv
  have h12 : u32At blk 12 < 2 ^ 32 := u32At_lt blk 12 (hb 12 (by omega)) (hb 13 (by omega)) (hb 14 (by omega)) (hb 15 (by omega))
  simp only [BlockBound, loadBlockLimbs, B]
  refine ⟨Nat.mod_lt _ (by decide), Nat.mod_lt _ (by decide),
          Nat.mod_lt _ (by decide), Nat.mod_lt _ (by decide), ?_⟩
  omega

theorem loadBlock_val (blk : List Nat) (hibit : Nat) (hv : ValidBytes16 blk) :
    limbsVal (loadBlockLimbs blk hibit) = le16Val blk + hibit * 2 ^ 104 := by
  have h0 := hv 0 (by omega); have h1 := hv 1 (by omega)
  have h2 := hv 2 (by omega); have h3 := hv 3 (by omega)
  have h4 := hv 4 (by omega); have h5 := hv 5 (by omega)
  have h6 := hv 6 (by omega); have h7 := hv 7 (by omega)
  have h8 := hv 8 (by omega); have h9 := hv 9 (by omega)
  have h10 := hv 10 (by omega); have h11 := hv 11 (by omega)
  have h12 := hv 12 (by omega); have h13 := hv 13 (by omega)
  have h14 := hv 14 (by omega); have h15 := hv 15 (by omega)
  simp only [limbsVal, loadBlockLimbs, le16Val, u32At, B, Nat.zero_add, Nat.reduceAdd]
  omega

theorem fxLoadBlock_exact (blk : List Nat) (hibit : Nat)
    (hv : ValidBytes16 blk) (hhi : hibit ≤ 2 ^ 24) :
    fxLoadBlockLimbs blk hibit = toFx (loadBlockLimbs blk hibit) := by
  have hb := hv
  have hu0 : u32At blk 0 < 2 ^ 32 := u32At_lt blk 0 (hb 0 (by omega)) (hb 1 (by omega)) (hb 2 (by omega)) (hb 3 (by omega))
  have hu3 : u32At blk 3 < 2 ^ 32 := u32At_lt blk 3 (hb 3 (by omega)) (hb 4 (by omega)) (hb 5 (by omega)) (hb 6 (by omega))
  have hu6 : u32At blk 6 < 2 ^ 32 := u32At_lt blk 6 (hb 6 (by omega)) (hb 7 (by omega)) (hb 8 (by omega)) (hb 9 (by omega))
  have hu9 : u32At blk 9 < 2 ^ 32 := u32At_lt blk 9 (hb 9 (by omega)) (hb 10 (by omega)) (hb 11 (by omega)) (hb 12 (by omega))
  have hu12 : u32At blk 12 < 2 ^ 32 := u32At_lt blk 12 (hb 12 (by omega)) (hb 13 (by omega)) (hb 14 (by omega)) (hb 15 (by omega))
  unfold fxLoadBlockLimbs toFx loadBlockLimbs MASK26 B
  rw [fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat _ _ (by omega)]

-- ============================================================================
-- 3. RFC 8439 §2.5 Key Clamping (r0..r4)
-- ============================================================================

def ClampedR (r : Limbs5) : Prop :=
  r.h0 ≤ CLAMP_R0 ∧ r.h1 ≤ CLAMP_R1 ∧ r.h2 ≤ CLAMP_R2 ∧ r.h3 ≤ CLAMP_R3 ∧ r.h4 ≤ CLAMP_R4

def clampRLimbs (key : List Nat) : Limbs5 :=
  { h0 := u32At key 0 &&& CLAMP_R0
    h1 := (u32At key 3 / 4) &&& CLAMP_R1
    h2 := (u32At key 6 / 16) &&& CLAMP_R2
    h3 := (u32At key 9 / 64) &&& CLAMP_R3
    h4 := (u32At key 12 / 256) &&& CLAMP_R4 }

def fxClampRLimbs (key : List Nat) : FxLimbs5 :=
  { h0 := fxAnd (u32At key 0) CLAMP_R0
    h1 := fxAnd (fxShr (u32At key 3) 2) CLAMP_R1
    h2 := fxAnd (fxShr (u32At key 6) 4) CLAMP_R2
    h3 := fxAnd (fxShr (u32At key 9) 6) CLAMP_R3
    h4 := fxAnd (fxShr (u32At key 12) 8) CLAMP_R4 }

def rfcClampBytes16 (key : List Nat) : List Nat :=
  [ byteAt key 0,
    byteAt key 1,
    byteAt key 2,
    byteAt key 3 &&& 15,
    byteAt key 4 &&& 252,
    byteAt key 5,
    byteAt key 6,
    byteAt key 7 &&& 15,
    byteAt key 8 &&& 252,
    byteAt key 9,
    byteAt key 10,
    byteAt key 11 &&& 15,
    byteAt key 12 &&& 252,
    byteAt key 13,
    byteAt key 14,
    byteAt key 15 &&& 15 ]

theorem clampR_bounds (key : List Nat) : ClampedR (clampRLimbs key) := by
  unfold ClampedR clampRLimbs
  exact ⟨Nat.and_le_right, Nat.and_le_right, Nat.and_le_right, Nat.and_le_right, Nat.and_le_right⟩

theorem clampedR_lt_B (r : Limbs5) (hr : ClampedR r) :
    r.h0 < B ∧ r.h1 < B ∧ r.h2 < B ∧ r.h3 < B ∧ r.h4 < 2 ^ 20 ∧ r.h4 < B := by
  rcases hr with ⟨h0, h1, h2, h3, h4⟩
  unfold CLAMP_R0 CLAMP_R1 CLAMP_R2 CLAMP_R3 CLAMP_R4 B at *
  omega

theorem clampedR_s_bounds (r : Limbs5) (hr : ClampedR r) :
    5 * r.h1 < 5 * B ∧ 5 * r.h2 < 5 * B ∧ 5 * r.h3 < 5 * B ∧ 5 * r.h4 < 5 * 2 ^ 20 ∧
    5 * r.h1 < 2 ^ 60 ∧ 5 * r.h2 < 2 ^ 60 ∧ 5 * r.h3 < 2 ^ 60 ∧ 5 * r.h4 < 2 ^ 60 := by
  have hb := clampedR_lt_B r hr
  unfold B at *
  omega

theorem fxClampR_exact (key : List Nat) (hv : ValidBytes16 key) :
    fxClampRLimbs key = toFx (clampRLimbs key) := by
  have hb := hv
  have hu0 : u32At key 0 < 2 ^ 32 := u32At_lt key 0 (hb 0 (by omega)) (hb 1 (by omega)) (hb 2 (by omega)) (hb 3 (by omega))
  have hu3 : u32At key 3 < 2 ^ 32 := u32At_lt key 3 (hb 3 (by omega)) (hb 4 (by omega)) (hb 5 (by omega)) (hb 6 (by omega))
  have hu6 : u32At key 6 < 2 ^ 32 := u32At_lt key 6 (hb 6 (by omega)) (hb 7 (by omega)) (hb 8 (by omega)) (hb 9 (by omega))
  have hu9 : u32At key 9 < 2 ^ 32 := u32At_lt key 9 (hb 9 (by omega)) (hb 10 (by omega)) (hb 11 (by omega)) (hb 12 (by omega))
  have hu12 : u32At key 12 < 2 ^ 32 := u32At_lt key 12 (hb 12 (by omega)) (hb 13 (by omega)) (hb 14 (by omega)) (hb 15 (by omega))
  unfold fxClampRLimbs toFx clampRLimbs CLAMP_R0 CLAMP_R1 CLAMP_R2 CLAMP_R3 CLAMP_R4
  rw [fxAnd_nat _ _ (by omega) (by decide),
      fxShr_nat, fxAnd_nat _ _ (by omega) (by decide),
      fxShr_nat, fxAnd_nat _ _ (by omega) (by decide),
      fxShr_nat, fxAnd_nat _ _ (by omega) (by decide),
      fxShr_nat, fxAnd_nat _ _ (by omega) (by decide)]

-- Helper: testBit of a 5x26-bit limb sum where each limb is < 2^26
theorem testBit_limbsVal (h : Limbs5) (hb : AllLtB h) (i : Nat) :
    (limbsVal h).testBit i =
      if i < 26 then h.h0.testBit i
      else if i < 52 then h.h1.testBit (i - 26)
      else if i < 78 then h.h2.testBit (i - 52)
      else if i < 104 then h.h3.testBit (i - 78)
      else h.h4.testBit (i - 104) := by
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold B at h0 h1 h2 h3 h4
  have hval : limbsVal h =
      2 ^ 26 * (2 ^ 26 * (2 ^ 26 * (2 ^ 26 * h.h4 + h.h3) + h.h2) + h.h1) + h.h0 := by
    unfold limbsVal B; omega
  rw [hval, Nat.testBit_two_pow_mul_add _ h0]
  by_cases c0 : i < 26
  · simp [c0]
  · simp only [c0, ↓reduceIte]
    rw [Nat.testBit_two_pow_mul_add _ h1]
    by_cases c1 : i < 52
    · have : i - 26 < 26 := by omega
      simp [c1, this]
    · have hc1 : ¬ (i - 26 < 26) := by omega
      simp only [c1, hc1, ↓reduceIte]
      rw [Nat.testBit_two_pow_mul_add _ h2]
      by_cases c2 : i < 78
      · have heq : i - 26 - 26 = i - 52 := by omega
        have hlt2 : i - 52 < 26 := by omega
        simp only [c2, heq, hlt2, ↓reduceIte]
      · have hc2 : ¬ (i - 26 - 26 < 26) := by omega
        simp only [c2, hc2, ↓reduceIte]
        rw [Nat.testBit_two_pow_mul_add _ h3]
        by_cases c3 : i < 104
        · have heq : i - 26 - 26 - 26 = i - 78 := by omega
          have hlt3 : i - 78 < 26 := by omega
          simp only [c3, heq, hlt3, ↓reduceIte]
        · have hc3 : ¬ (i - 26 - 26 - 26 < 26) := by omega
          have heq : i - 26 - 26 - 26 - 26 = i - 104 := by omega
          simp only [c3, hc3, heq, ↓reduceIte]

theorem testBit_u32At (bs : List Nat) (off : Nat) (i : Nat)
    (h0 : byteAt bs off < 256) (h1 : byteAt bs (off + 1) < 256)
    (h2 : byteAt bs (off + 2) < 256) (h3 : byteAt bs (off + 3) < 256) :
    (u32At bs off).testBit i =
      if i < 32 then (byteAt bs (off + i / 8)).testBit (i % 8) else false := by
  have hu : u32At bs off =
      2 ^ 8 * (2 ^ 8 * (2 ^ 8 * byteAt bs (off + 3) + byteAt bs (off + 2)) + byteAt bs (off + 1)) +
      byteAt bs off := by
    unfold u32At; omega
  rw [hu, Nat.testBit_two_pow_mul_add _ h0]
  by_cases c0 : i < 8
  · simp [c0, show i < 32 by omega, Nat.div_eq_of_lt c0, Nat.mod_eq_of_lt c0]
  · simp only [c0, ↓reduceIte]
    rw [Nat.testBit_two_pow_mul_add _ h1]
    by_cases c1 : i < 16
    · have : i - 8 < 8 := by omega
      simp [this, show i < 32 by omega, show i / 8 = 1 by omega, show i % 8 = i - 8 by omega]
    · have hc1 : ¬ (i - 8 < 8) := by omega
      simp only [hc1, ↓reduceIte]
      rw [Nat.testBit_two_pow_mul_add _ h2]
      by_cases c2 : i < 24
      · have : i - 8 - 8 < 8 := by omega
        simp [this, show i < 32 by omega, show i / 8 = 2 by omega, show i % 8 = i - 8 - 8 by omega]
      · have hc2 : ¬ (i - 8 - 8 < 8) := by omega
        simp only [hc2, ↓reduceIte]
        by_cases c3 : i < 32
        · simp [c3, show i / 8 = 3 by omega, show i % 8 = i - 8 - 8 - 8 by omega]
        · simp only [c3, ↓reduceIte]
          have hge8 : 8 ≤ i - 8 - 8 - 8 := by omega
          have hpow : (2 : Nat) ^ 8 ≤ 2 ^ (i - 8 - 8 - 8) := Nat.pow_le_pow_right (by decide) hge8
          exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le h3 hpow)

theorem testBit_le16Val (bs : List Nat) (hv : ValidBytes16 bs) (i : Nat) :
    (le16Val bs).testBit i =
      if i < 128 then (byteAt bs (i / 8)).testBit (i % 8) else false := by
  have hle : le16Val bs =
      2 ^ 32 * (2 ^ 32 * (2 ^ 32 * u32At bs 12 + u32At bs 8) + u32At bs 4) + u32At bs 0 := by
    simp only [le16Val, u32At, Nat.zero_add, Nat.reduceAdd]; omega
  have hu0 : u32At bs 0 < 2 ^ 32 := u32At_lt bs 0 (hv 0 (by omega)) (hv 1 (by omega)) (hv 2 (by omega)) (hv 3 (by omega))
  have hu4 : u32At bs 4 < 2 ^ 32 := u32At_lt bs 4 (hv 4 (by omega)) (hv 5 (by omega)) (hv 6 (by omega)) (hv 7 (by omega))
  have hu8 : u32At bs 8 < 2 ^ 32 := u32At_lt bs 8 (hv 8 (by omega)) (hv 9 (by omega)) (hv 10 (by omega)) (hv 11 (by omega))
  have hu12 : u32At bs 12 < 2 ^ 32 := u32At_lt bs 12 (hv 12 (by omega)) (hv 13 (by omega)) (hv 14 (by omega)) (hv 15 (by omega))
  rw [hle, Nat.testBit_two_pow_mul_add _ hu0]
  by_cases c0 : i < 32
  · simp only [c0, show i < 128 by omega, ↓reduceIte]
    rw [testBit_u32At bs 0 i (hv 0 (by omega)) (hv 1 (by omega)) (hv 2 (by omega)) (hv 3 (by omega))]
    simp [c0]
  · simp only [c0, ↓reduceIte]
    rw [Nat.testBit_two_pow_mul_add _ hu4]
    by_cases c1 : i < 64
    · have h1 : i - 32 < 32 := by omega
      simp only [h1, show i < 128 by omega, ↓reduceIte]
      rw [testBit_u32At bs 4 (i - 32) (hv 4 (by omega)) (hv 5 (by omega)) (hv 6 (by omega)) (hv 7 (by omega))]
      simp [h1, show 4 + (i - 32) / 8 = i / 8 by omega, show (i - 32) % 8 = i % 8 by omega]
    · have h1 : ¬ (i - 32 < 32) := by omega
      simp only [h1, ↓reduceIte]
      rw [Nat.testBit_two_pow_mul_add _ hu8]
      by_cases c2 : i < 96
      · have h2 : i - 32 - 32 < 32 := by omega
        simp only [h2, show i < 128 by omega, ↓reduceIte]
        rw [testBit_u32At bs 8 (i - 32 - 32) (hv 8 (by omega)) (hv 9 (by omega)) (hv 10 (by omega)) (hv 11 (by omega))]
        simp [h2, show 8 + (i - 32 - 32) / 8 = i / 8 by omega, show (i - 32 - 32) % 8 = i % 8 by omega]
      · have h2 : ¬ (i - 32 - 32 < 32) := by omega
        simp only [h2, ↓reduceIte]
        rw [testBit_u32At bs 12 (i - 32 - 32 - 32) (hv 12 (by omega)) (hv 13 (by omega)) (hv 14 (by omega)) (hv 15 (by omega))]
        by_cases c3 : i < 128
        · have h3 : i - 32 - 32 - 32 < 32 := by omega
          simp [c3, h3, show 12 + (i - 32 - 32 - 32) / 8 = i / 8 by omega, show (i - 32 - 32 - 32) % 8 = i % 8 by omega]
        · have h3 : ¬ (i - 32 - 32 - 32 < 32) := by omega
          simp [c3, h3]

theorem clamp_mask_bits :
    (∀ i, i < 26 → CLAMP_R0.testBit i = CLAMP_MASK128.testBit i) ∧
    (∀ i, i < 26 → CLAMP_R1.testBit i = CLAMP_MASK128.testBit (i + 26)) ∧
    (∀ i, i < 26 → CLAMP_R2.testBit i = CLAMP_MASK128.testBit (i + 52)) ∧
    (∀ i, i < 26 → CLAMP_R3.testBit i = CLAMP_MASK128.testBit (i + 78)) ∧
    (∀ i, i < 24 → CLAMP_R4.testBit i = CLAMP_MASK128.testBit (i + 104)) := by
  decide

theorem clampR_eq_rfc_mask (key : List Nat) (hv : ValidBytes16 key) :
    limbsVal (clampRLimbs key) = le16Val key &&& CLAMP_MASK128 := by
  have hcl := clampedR_lt_B (clampRLimbs key) (clampR_bounds key)
  have hall : AllLtB (clampRLimbs key) := ⟨hcl.1, hcl.2.1, hcl.2.2.1, hcl.2.2.2.1, hcl.2.2.2.2.2⟩
  have hmb := clamp_mask_bits
  apply Nat.eq_of_testBit_eq; intro i
  rw [testBit_limbsVal _ hall i, Nat.testBit_and, testBit_le16Val key hv i]
  by_cases hi : i < 128
  · simp only [hi, ↓reduceIte]
    unfold clampRLimbs
    by_cases h0 : i < 26
    · simp only [h0, ↓reduceIte, Nat.testBit_and]
      rw [testBit_u32At key 0 i (hv 0 (by omega)) (hv 1 (by omega)) (hv 2 (by omega)) (hv 3 (by omega))]
      have hi32 : i < 32 := by omega
      simp only [hi32, ↓reduceIte, Nat.zero_add, hmb.1 i h0]
    · by_cases h1 : i < 52
      · simp only [h0, h1, ↓reduceIte, Nat.testBit_and,
          show (4 : Nat) = 2 ^ 2 by decide, Nat.testBit_div_two_pow]
        rw [testBit_u32At key 3 (i - 26 + 2) (hv 3 (by omega)) (hv 4 (by omega)) (hv 5 (by omega)) (hv 6 (by omega))]
        have hi32 : i - 26 + 2 < 32 := by omega
        have hidx : 3 + (i - 26 + 2) / 8 = i / 8 := by omega
        have hmod : (i - 26 + 2) % 8 = i % 8 := by omega
        have hm : CLAMP_R1.testBit (i - 26) = CLAMP_MASK128.testBit i := by
          have := hmb.2.1 (i - 26) (by omega); rwa [show i - 26 + 26 = i by omega] at this
        simp only [hi32, ↓reduceIte, hidx, hmod, hm]
      · by_cases h2 : i < 78
        · simp only [h0, h1, h2, ↓reduceIte, Nat.testBit_and,
            show (16 : Nat) = 2 ^ 4 by decide, Nat.testBit_div_two_pow]
          rw [testBit_u32At key 6 (i - 52 + 4) (hv 6 (by omega)) (hv 7 (by omega)) (hv 8 (by omega)) (hv 9 (by omega))]
          have hi32 : i - 52 + 4 < 32 := by omega
          have hidx : 6 + (i - 52 + 4) / 8 = i / 8 := by omega
          have hmod : (i - 52 + 4) % 8 = i % 8 := by omega
          have hm : CLAMP_R2.testBit (i - 52) = CLAMP_MASK128.testBit i := by
            have := hmb.2.2.1 (i - 52) (by omega); rwa [show i - 52 + 52 = i by omega] at this
          simp only [hi32, ↓reduceIte, hidx, hmod, hm]
        · by_cases h3 : i < 104
          · simp only [h0, h1, h2, h3, ↓reduceIte, Nat.testBit_and,
              show (64 : Nat) = 2 ^ 6 by decide, Nat.testBit_div_two_pow]
            rw [testBit_u32At key 9 (i - 78 + 6) (hv 9 (by omega)) (hv 10 (by omega)) (hv 11 (by omega)) (hv 12 (by omega))]
            have hi32 : i - 78 + 6 < 32 := by omega
            have hidx : 9 + (i - 78 + 6) / 8 = i / 8 := by omega
            have hmod : (i - 78 + 6) % 8 = i % 8 := by omega
            have hm : CLAMP_R3.testBit (i - 78) = CLAMP_MASK128.testBit i := by
              have := hmb.2.2.2.1 (i - 78) (by omega); rwa [show i - 78 + 78 = i by omega] at this
            simp only [hi32, ↓reduceIte, hidx, hmod, hm]
          · simp only [h0, h1, h2, h3, ↓reduceIte, Nat.testBit_and,
              show (256 : Nat) = 2 ^ 8 by decide, Nat.testBit_div_two_pow]
            rw [testBit_u32At key 12 (i - 104 + 8) (hv 12 (by omega)) (hv 13 (by omega)) (hv 14 (by omega)) (hv 15 (by omega))]
            have hi32 : i - 104 + 8 < 32 := by omega
            have hidx : 12 + (i - 104 + 8) / 8 = i / 8 := by omega
            have hmod : (i - 104 + 8) % 8 = i % 8 := by omega
            have hm : CLAMP_R4.testBit (i - 104) = CLAMP_MASK128.testBit i := by
              have := hmb.2.2.2.2 (i - 104) (by omega); rwa [show i - 104 + 104 = i by omega] at this
            simp only [hi32, ↓reduceIte, hidx, hmod, hm]
  · simp only [hi, ↓reduceIte, Bool.false_and]
    have h104 : ¬ (i < 104) := by omega
    have h78 : ¬ (i < 78) := by omega
    have h52 : ¬ (i < 52) := by omega
    have h26 : ¬ (i < 26) := by omega
    simp only [h26, h52, h78, h104, ↓reduceIte]
    have hr4 : (clampRLimbs key).h4 < 2 ^ 20 := hcl.2.2.2.2.1
    exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hr4 (Nat.pow_le_pow_right (by decide) (by omega)))

def rfcByteMask (k : Nat) : Nat :=
  if k = 3 ∨ k = 7 ∨ k = 11 ∨ k = 15 then 15
  else if k = 4 ∨ k = 8 ∨ k = 12 then 252
  else 255

theorem rfcByteMask_bits :
    ∀ k < 16, ∀ r < 8, (rfcByteMask k).testBit r = CLAMP_MASK128.testBit (8 * k + r) := by
  decide

theorem byteAt_rfcClampBytes16 (key : List Nat) (hv : ValidBytes16 key) (k : Nat) (hk : k < 16) :
    byteAt (rfcClampBytes16 key) k = byteAt key k &&& rfcByteMask k := by
  have h255 : ∀ b < 256, b &&& 255 = b := by
    intro b hb
    rw [show (255 : Nat) = 2 ^ 8 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt hb]
  have hbk := hv k hk
  unfold rfcClampBytes16 rfcByteMask byteAt at *
  match k, hk, hbk with
  | 0, _, hbk | 1, _, hbk | 2, _, hbk | 5, _, hbk | 6, _, hbk | 9, _, hbk | 10, _, hbk | 13, _, hbk | 14, _, hbk =>
    simp only [List.getD, List.getElem?_cons_zero, List.getElem?_cons_succ, Option.getD_some]
    exact (h255 _ hbk).symm
  | 3, _, _ | 7, _, _ | 11, _, _ | 15, _, _ =>
    simp [List.getD]
  | 4, _, _ | 8, _, _ | 12, _, _ =>
    simp [List.getD]
  | n + 16, hk, _ => omega

theorem rfcClampBytes16_valid (key : List Nat) (hv : ValidBytes16 key) :
    ValidBytes16 (rfcClampBytes16 key) := by
  intro i hi
  rw [byteAt_rfcClampBytes16 key hv i hi]
  exact Nat.lt_of_le_of_lt Nat.and_le_left (hv i hi)

theorem clampR_eq_rfc_bytes (key : List Nat) (hv : ValidBytes16 key) :
    limbsVal (clampRLimbs key) = le16Val (rfcClampBytes16 key) := by
  rw [clampR_eq_rfc_mask key hv]
  apply Nat.eq_of_testBit_eq; intro i
  rw [Nat.testBit_and, testBit_le16Val key hv i,
      testBit_le16Val (rfcClampBytes16 key) (rfcClampBytes16_valid key hv) i]
  by_cases hi : i < 128
  · simp only [hi, ↓reduceIte]
    rw [byteAt_rfcClampBytes16 key hv (i / 8) (by omega), Nat.testBit_and]
    have hm := rfcByteMask_bits (i / 8) (by omega) (i % 8) (by omega)
    rw [show 8 * (i / 8) + i % 8 = i by omega] at hm
    rw [hm]
  · simp only [hi, ↓reduceIte, Bool.false_and]

-- ============================================================================
-- 4. Multiply-Accumulate + Carry Pass (`poly1305-loop` block step)
-- ============================================================================

def LoopInv (h : Limbs5) : Prop :=
  h.h0 < B ∧ h.h1 < B + 38 ∧ h.h2 < B ∧ h.h3 < B ∧ h.h4 < B

def ReachableDomain (h : Limbs5) : Prop :=
  h.h0 < B ∧ h.h1 < 2 * B - 1 ∧ h.h2 < B ∧ h.h3 < B ∧ h.h4 < B

def StandaloneDomain (h : Limbs5) : Prop :=
  h.h0 < 2 * B ∧ h.h1 < 2 * B - 1 ∧ h.h2 < B - 1 ∧ h.h3 < B ∧ h.h4 < B

theorem zero_satisfies_loopInv : LoopInv ⟨0, 0, 0, 0, 0⟩ := by
  unfold LoopInv B; dsimp only; omega

theorem loopInv_implies_reachableDomain (h : Limbs5) (hi : LoopInv h) :
    ReachableDomain h := by
  rcases hi with ⟨h0, h1, h2, h3, h4⟩
  unfold ReachableDomain B at *
  omega

def polyStep (r h m : Limbs5) : Limbs5 :=
  let h0 := h.h0 + m.h0
  let h1 := h.h1 + m.h1
  let h2 := h.h2 + m.h2
  let h3 := h.h3 + m.h3
  let h4 := h.h4 + m.h4
  let s1 := r.h1 * 5
  let s2 := r.h2 * 5
  let s3 := r.h3 * 5
  let s4 := r.h4 * 5
  let d0 := h0 * r.h0 + h1 * s4 + h2 * s3 + h3 * s2 + h4 * s1
  let d1 := h0 * r.h1 + h1 * r.h0 + h2 * s4 + h3 * s3 + h4 * s2
  let d2 := h0 * r.h2 + h1 * r.h1 + h2 * r.h0 + h3 * s4 + h4 * s3
  let d3 := h0 * r.h3 + h1 * r.h2 + h2 * r.h1 + h3 * r.h0 + h4 * s4
  let d4 := h0 * r.h4 + h1 * r.h3 + h2 * r.h2 + h3 * r.h1 + h4 * r.h0
  let d1' := d1 + d0 / B
  let d2' := d2 + d1' / B
  let d3' := d3 + d2' / B
  let d4' := d4 + d3' / B
  let a0 := d0 % B + (d4' / B) * 5
  { h0 := a0 % B
    h1 := d1' % B + a0 / B
    h2 := d2' % B
    h3 := d3' % B
    h4 := d4' % B }

def fxPolyStep (r h m : FxLimbs5) : FxLimbs5 :=
  let h0 := fxAdd h.h0 m.h0
  let h1 := fxAdd h.h1 m.h1
  let h2 := fxAdd h.h2 m.h2
  let h3 := fxAdd h.h3 m.h3
  let h4 := fxAdd h.h4 m.h4
  let s1 := fxMul r.h1 5
  let s2 := fxMul r.h2 5
  let s3 := fxMul r.h3 5
  let s4 := fxMul r.h4 5
  let d0 := fxAdd (fxAdd (fxMul h0 r.h0) (fxMul h1 s4))
                  (fxAdd (fxMul h2 s3) (fxAdd (fxMul h3 s2) (fxMul h4 s1)))
  let d1 := fxAdd (fxAdd (fxMul h0 r.h1) (fxMul h1 r.h0))
                  (fxAdd (fxMul h2 s4) (fxAdd (fxMul h3 s3) (fxMul h4 s2)))
  let d2 := fxAdd (fxAdd (fxMul h0 r.h2) (fxMul h1 r.h1))
                  (fxAdd (fxMul h2 r.h0) (fxAdd (fxMul h3 s4) (fxMul h4 s3)))
  let d3 := fxAdd (fxAdd (fxMul h0 r.h3) (fxMul h1 r.h2))
                  (fxAdd (fxMul h2 r.h1) (fxAdd (fxMul h3 r.h0) (fxMul h4 s4)))
  let d4 := fxAdd (fxAdd (fxMul h0 r.h4) (fxMul h1 r.h3))
                  (fxAdd (fxMul h2 r.h2) (fxAdd (fxMul h3 r.h1) (fxMul h4 r.h0)))
  let d1' := fxAdd d1 (fxShr d0 26)
  let d2' := fxAdd d2 (fxShr d1' 26)
  let d3' := fxAdd d3 (fxShr d2' 26)
  let d4' := fxAdd d4 (fxShr d3' 26)
  let a0 := fxAdd (fxAnd d0 MASK26) (fxMul (fxShr d4' 26) 5)
  { h0 := fxAnd a0 MASK26
    h1 := fxAdd (fxAnd d1' MASK26) (fxShr a0 26)
    h2 := fxAnd d2' MASK26
    h3 := fxAnd d3' MASK26
    h4 := fxAnd d4' MASK26 }

theorem nat_mul_le_mul {a b c d : Nat} (h1 : a ≤ b) (h2 : c ≤ d) : a * c ≤ b * d :=
  Nat.mul_le_mul h1 h2

theorem polyStep_bounds (r h m : Limbs5)
    (hr : ClampedR r) (hh : LoopInv h) (hm : BlockBound m) :
    let h0 := h.h0 + m.h0
    let h1 := h.h1 + m.h1
    let h2 := h.h2 + m.h2
    let h3 := h.h3 + m.h3
    let h4 := h.h4 + m.h4
    let s1 := r.h1 * 5
    let s2 := r.h2 * 5
    let s3 := r.h3 * 5
    let s4 := r.h4 * 5
    let d0 := h0 * r.h0 + h1 * s4 + h2 * s3 + h3 * s2 + h4 * s1
    let d1 := h0 * r.h1 + h1 * r.h0 + h2 * s4 + h3 * s3 + h4 * s2
    let d2 := h0 * r.h2 + h1 * r.h1 + h2 * r.h0 + h3 * s4 + h4 * s3
    let d3 := h0 * r.h3 + h1 * r.h2 + h2 * r.h1 + h3 * r.h0 + h4 * s4
    let d4 := h0 * r.h4 + h1 * r.h3 + h2 * r.h2 + h3 * r.h1 + h4 * r.h0
    let d1' := d1 + d0 / B
    let d2' := d2 + d1' / B
    let d3' := d3 + d2' / B
    let d4' := d4 + d3' / B
    let a0 := d0 % B + (d4' / B) * 5
    d0 < 2 ^ 58 ∧ d1' < 2 ^ 58 ∧ d2' < 2 ^ 58 ∧ d3' < 2 ^ 58 ∧ d4' < 2 ^ 58 ∧
    a0 < 39 * B ∧ a0 / B ≤ 38 := by
  rcases hr with ⟨hr0, hr1, hr2, hr3, hr4⟩
  rcases hh with ⟨hh0, hh1, hh2, hh3, hh4⟩
  rcases hm with ⟨hm0, hm1, hm2, hm3, hm4⟩
  unfold CLAMP_R0 CLAMP_R1 CLAMP_R2 CLAMP_R3 CLAMP_R4 B at *
  have hp0 : h.h0 + m.h0 ≤ 2 * 2 ^ 26 - 2 := by omega
  have hp1 : h.h1 + m.h1 ≤ 2 * 2 ^ 26 + 36 := by omega
  have hp2 : h.h2 + m.h2 ≤ 2 * 2 ^ 26 - 2 := by omega
  have hp3 : h.h3 + m.h3 ≤ 2 * 2 ^ 26 - 2 := by omega
  have hp4 : h.h4 + m.h4 ≤ 2 ^ 26 + 2 ^ 25 - 2 := by omega
  have m00 := nat_mul_le_mul hp0 hr0
  have m14 := nat_mul_le_mul hp1 (show r.h4 * 5 ≤ 1048575 * 5 by omega)
  have m23 := nat_mul_le_mul hp2 (show r.h3 * 5 ≤ 66076671 * 5 by omega)
  have m32 := nat_mul_le_mul hp3 (show r.h2 * 5 ≤ 67092735 * 5 by omega)
  have m41 := nat_mul_le_mul hp4 (show r.h1 * 5 ≤ 67108611 * 5 by omega)
  have m01 := nat_mul_le_mul hp0 hr1
  have m10 := nat_mul_le_mul hp1 hr0
  have m24 := nat_mul_le_mul hp2 (show r.h4 * 5 ≤ 1048575 * 5 by omega)
  have m33 := nat_mul_le_mul hp3 (show r.h3 * 5 ≤ 66076671 * 5 by omega)
  have m42 := nat_mul_le_mul hp4 (show r.h2 * 5 ≤ 67092735 * 5 by omega)
  have m02 := nat_mul_le_mul hp0 hr2
  have m11 := nat_mul_le_mul hp1 hr1
  have m20 := nat_mul_le_mul hp2 hr0
  have m34 := nat_mul_le_mul hp3 (show r.h4 * 5 ≤ 1048575 * 5 by omega)
  have m43 := nat_mul_le_mul hp4 (show r.h3 * 5 ≤ 66076671 * 5 by omega)
  have m03 := nat_mul_le_mul hp0 hr3
  have m12 := nat_mul_le_mul hp1 hr2
  have m21 := nat_mul_le_mul hp2 hr1
  have m30 := nat_mul_le_mul hp3 hr0
  have m44 := nat_mul_le_mul hp4 (show r.h4 * 5 ≤ 1048575 * 5 by omega)
  have m04 := nat_mul_le_mul hp0 hr4
  have m13 := nat_mul_le_mul hp1 hr3
  have m22 := nat_mul_le_mul hp2 hr2
  have m31 := nat_mul_le_mul hp3 hr1
  have m40 := nat_mul_le_mul hp4 hr0
  dsimp only
  omega

theorem polyStep_preserves_inv (r h m : Limbs5)
    (hr : ClampedR r) (hh : LoopInv h) (hm : BlockBound m) :
    LoopInv (polyStep r h m) := by
  have hb := polyStep_bounds r h m hr hh hm
  dsimp only at hb
  unfold LoopInv polyStep
  dsimp only
  refine ⟨Nat.mod_lt _ (by decide), ?_, Nat.mod_lt _ (by decide),
          Nat.mod_lt _ (by decide), Nat.mod_lt _ (by decide)⟩
  have hlt : ((h.h0 + m.h0) * r.h1 + (h.h1 + m.h1) * r.h0 + (h.h2 + m.h2) * (r.h4 * 5) +
      (h.h3 + m.h3) * (r.h3 * 5) + (h.h4 + m.h4) * (r.h2 * 5) +
      ((h.h0 + m.h0) * r.h0 + (h.h1 + m.h1) * (r.h4 * 5) + (h.h2 + m.h2) * (r.h3 * 5) +
       (h.h3 + m.h3) * (r.h2 * 5) + (h.h4 + m.h4) * (r.h1 * 5)) / B) % B < B :=
    Nat.mod_lt _ (by decide)
  omega

theorem fxPolyStep_exact (r h m : Limbs5)
    (hr : ClampedR r) (hh : LoopInv h) (hm : BlockBound m) :
    fxPolyStep (toFx r) (toFx h) (toFx m) = toFx (polyStep r h m) := by
  have hb := polyStep_bounds r h m hr hh hm
  dsimp only at hb
  unfold B at hb
  have hrlt := clampedR_lt_B r hr
  rcases hh with ⟨hh0, hh1, hh2, hh3, hh4⟩
  rcases hm with ⟨hm0, hm1, hm2, hm3, hm4⟩
  unfold B at hrlt hh0 hh1 hh2 hh3 hh4 hm0 hm1 hm2 hm3
  unfold fxPolyStep polyStep toFx MASK26 B
  dsimp only
  have h5 : (5 : Int) = ((5 : Nat) : Int) := rfl
  rw [h5,
      fxAdd_nat h.h0 m.h0 (by omega),
      fxAdd_nat h.h1 m.h1 (by omega),
      fxAdd_nat h.h2 m.h2 (by omega),
      fxAdd_nat h.h3 m.h3 (by omega),
      fxAdd_nat h.h4 m.h4 (by omega),
      fxMul_nat r.h1 5 (by omega),
      fxMul_nat r.h2 5 (by omega),
      fxMul_nat r.h3 5 (by omega),
      fxMul_nat r.h4 5 (by omega)]
  have h58 : 2 ^ 58 < 2 ^ 60 := by decide
  -- d0 terms
  rw [fxMul_nat (h.h0 + m.h0) r.h0 (by omega),
      fxMul_nat (h.h1 + m.h1) (r.h4 * 5) (by omega),
      fxAdd_nat _ _ (by omega),
      fxMul_nat (h.h2 + m.h2) (r.h3 * 5) (by omega),
      fxMul_nat (h.h3 + m.h3) (r.h2 * 5) (by omega),
      fxMul_nat (h.h4 + m.h4) (r.h1 * 5) (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega)]
  -- d1 terms
  rw [fxMul_nat (h.h0 + m.h0) r.h1 (by omega),
      fxMul_nat (h.h1 + m.h1) r.h0 (by omega),
      fxAdd_nat _ _ (by omega),
      fxMul_nat (h.h2 + m.h2) (r.h4 * 5) (by omega),
      fxMul_nat (h.h3 + m.h3) (r.h3 * 5) (by omega),
      fxMul_nat (h.h4 + m.h4) (r.h2 * 5) (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega)]
  -- d2 terms
  rw [fxMul_nat (h.h0 + m.h0) r.h2 (by omega),
      fxMul_nat (h.h1 + m.h1) r.h1 (by omega),
      fxAdd_nat _ _ (by omega),
      fxMul_nat (h.h2 + m.h2) r.h0 (by omega),
      fxMul_nat (h.h3 + m.h3) (r.h4 * 5) (by omega),
      fxMul_nat (h.h4 + m.h4) (r.h3 * 5) (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega)]
  -- d3 terms
  rw [fxMul_nat (h.h0 + m.h0) r.h3 (by omega),
      fxMul_nat (h.h1 + m.h1) r.h2 (by omega),
      fxAdd_nat _ _ (by omega),
      fxMul_nat (h.h2 + m.h2) r.h1 (by omega),
      fxMul_nat (h.h3 + m.h3) r.h0 (by omega),
      fxMul_nat (h.h4 + m.h4) (r.h4 * 5) (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega)]
  -- d4 terms
  rw [fxMul_nat (h.h0 + m.h0) r.h4 (by omega),
      fxMul_nat (h.h1 + m.h1) r.h3 (by omega),
      fxAdd_nat _ _ (by omega),
      fxMul_nat (h.h2 + m.h2) r.h2 (by omega),
      fxMul_nat (h.h3 + m.h3) r.h1 (by omega),
      fxMul_nat (h.h4 + m.h4) r.h0 (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega),
      fxAdd_nat _ _ (by omega)]
  -- d0..d4 are identical to Nat left-associated sums
  have eq_d0 : (h.h0 + m.h0) * r.h0 + (h.h1 + m.h1) * (r.h4 * 5) +
      ((h.h2 + m.h2) * (r.h3 * 5) + ((h.h3 + m.h3) * (r.h2 * 5) + (h.h4 + m.h4) * (r.h1 * 5))) =
      (h.h0 + m.h0) * r.h0 + (h.h1 + m.h1) * (r.h4 * 5) + (h.h2 + m.h2) * (r.h3 * 5) +
      (h.h3 + m.h3) * (r.h2 * 5) + (h.h4 + m.h4) * (r.h1 * 5) := by omega
  have eq_d1 : (h.h0 + m.h0) * r.h1 + (h.h1 + m.h1) * r.h0 +
      ((h.h2 + m.h2) * (r.h4 * 5) + ((h.h3 + m.h3) * (r.h3 * 5) + (h.h4 + m.h4) * (r.h2 * 5))) =
      (h.h0 + m.h0) * r.h1 + (h.h1 + m.h1) * r.h0 + (h.h2 + m.h2) * (r.h4 * 5) +
      (h.h3 + m.h3) * (r.h3 * 5) + (h.h4 + m.h4) * (r.h2 * 5) := by omega
  have eq_d2 : (h.h0 + m.h0) * r.h2 + (h.h1 + m.h1) * r.h1 +
      ((h.h2 + m.h2) * r.h0 + ((h.h3 + m.h3) * (r.h4 * 5) + (h.h4 + m.h4) * (r.h3 * 5))) =
      (h.h0 + m.h0) * r.h2 + (h.h1 + m.h1) * r.h1 + (h.h2 + m.h2) * r.h0 +
      (h.h3 + m.h3) * (r.h4 * 5) + (h.h4 + m.h4) * (r.h3 * 5) := by omega
  have eq_d3 : (h.h0 + m.h0) * r.h3 + (h.h1 + m.h1) * r.h2 +
      ((h.h2 + m.h2) * r.h1 + ((h.h3 + m.h3) * r.h0 + (h.h4 + m.h4) * (r.h4 * 5))) =
      (h.h0 + m.h0) * r.h3 + (h.h1 + m.h1) * r.h2 + (h.h2 + m.h2) * r.h1 +
      (h.h3 + m.h3) * r.h0 + (h.h4 + m.h4) * (r.h4 * 5) := by omega
  have eq_d4 : (h.h0 + m.h0) * r.h4 + (h.h1 + m.h1) * r.h3 +
      ((h.h2 + m.h2) * r.h2 + ((h.h3 + m.h3) * r.h1 + (h.h4 + m.h4) * r.h0)) =
      (h.h0 + m.h0) * r.h4 + (h.h1 + m.h1) * r.h3 + (h.h2 + m.h2) * r.h2 +
      (h.h3 + m.h3) * r.h1 + (h.h4 + m.h4) * r.h0 := by omega
  rw [eq_d0, eq_d1, eq_d2, eq_d3, eq_d4]
  -- Carry chain d0 -> d1 -> d2 -> d3 -> d4 -> a0 -> h1
  rw [fxShr_nat, fxAdd_nat _ _ (by omega),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxMul_nat _ 5 (by omega),
      fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxAnd_mask _ 26 (by omega) (by decide)]

theorem mod_P1305_B5 : B ^ 5 % P1305 = 5 := by decide

theorem poly_mul_mod_P1305 (a0 a1 a2 a3 a4 r0 r1 r2 r3 r4 : Nat) :
    let d0 := a0 * r0 + a1 * (r4 * 5) + a2 * (r3 * 5) + a3 * (r2 * 5) + a4 * (r1 * 5)
    let d1 := a0 * r1 + a1 * r0 + a2 * (r4 * 5) + a3 * (r3 * 5) + a4 * (r2 * 5)
    let d2 := a0 * r2 + a1 * r1 + a2 * r0 + a3 * (r4 * 5) + a4 * (r3 * 5)
    let d3 := a0 * r3 + a1 * r2 + a2 * r1 + a3 * r0 + a4 * (r4 * 5)
    let d4 := a0 * r4 + a1 * r3 + a2 * r2 + a3 * r1 + a4 * r0
    (d0 + d1 * B + d2 * B ^ 2 + d3 * B ^ 3 + d4 * B ^ 4) % P1305 =
      ((a0 + a1 * B + a2 * B ^ 2 + a3 * B ^ 3 + a4 * B ^ 4) *
       (r0 + r1 * B + r2 * B ^ 2 + r3 * B ^ 3 + r4 * B ^ 4)) % P1305 := by
  dsimp only
  let Q := a1 * r4 + a2 * r3 + a3 * r2 + a4 * r1 +
           (a2 * r4 + a3 * r3 + a4 * r2) * B +
           (a3 * r4 + a4 * r3) * B ^ 2 +
           (a4 * r4) * B ^ 3
  have hdiff :
      (a0 + a1 * B + a2 * B ^ 2 + a3 * B ^ 3 + a4 * B ^ 4) *
      (r0 + r1 * B + r2 * B ^ 2 + r3 * B ^ 3 + r4 * B ^ 4) =
      (a0 * r0 + a1 * (r4 * 5) + a2 * (r3 * 5) + a3 * (r2 * 5) + a4 * (r1 * 5) +
       (a0 * r1 + a1 * r0 + a2 * (r4 * 5) + a3 * (r3 * 5) + a4 * (r2 * 5)) * B +
       (a0 * r2 + a1 * r1 + a2 * r0 + a3 * (r4 * 5) + a4 * (r3 * 5)) * B ^ 2 +
       (a0 * r3 + a1 * r2 + a2 * r1 + a3 * r0 + a4 * (r4 * 5)) * B ^ 3 +
       (a0 * r4 + a1 * r3 + a2 * r2 + a3 * r1 + a4 * r0) * B ^ 4) +
      Q * P1305 := by
    have hpull : ∀ (x y c : Nat), x * (y * c) = (x * y) * c := fun x y c => (Nat.mul_assoc x y c).symm
    have hpull2 : ∀ (x c y : Nat), (x * c) * y = (x * y) * c := fun x c y => by
      rw [Nat.mul_assoc, Nat.mul_comm c y, ← Nat.mul_assoc]
    have hpull3 : ∀ (x c1 y c2 : Nat), (x * c1) * (y * c2) = (x * y) * (c1 * c2) := fun x c1 y c2 => by
      rw [Nat.mul_assoc, ← Nat.mul_assoc c1 y c2, Nat.mul_comm c1 y, Nat.mul_assoc y c1 c2, ← Nat.mul_assoc]
    simp only [Q, Nat.add_mul, Nat.mul_add, hpull2, hpull]
    simp only [B, P1305]
    omega
  rw [hdiff, Nat.add_mul_mod_self_right]

theorem poly_carry_mod_P1305 (d0 d1 d2 d3 d4 : Nat) :
    let d1' := d1 + d0 / B
    let d2' := d2 + d1' / B
    let d3' := d3 + d2' / B
    let d4' := d4 + d3' / B
    let a0 := d0 % B + (d4' / B) * 5
    limbsVal ⟨a0 % B, d1' % B + a0 / B, d2' % B, d3' % B, d4' % B⟩ % P1305 =
      (d0 + d1 * B + d2 * B ^ 2 + d3 * B ^ 3 + d4 * B ^ 4) % P1305 := by
  dsimp only
  let d1' := d1 + d0 / B
  let d2' := d2 + d1' / B
  let d3' := d3 + d2' / B
  let d4' := d4 + d3' / B
  let a0 := d0 % B + (d4' / B) * 5
  have hrel :
      d0 + d1 * B + d2 * B ^ 2 + d3 * B ^ 3 + d4 * B ^ 4 =
      limbsVal ⟨a0 % B, d1' % B + a0 / B, d2' % B, d3' % B, d4' % B⟩ + (d4' / B) * P1305 := by
    unfold limbsVal B P1305
    dsimp only
    have h0 : d0 = d0 % 2 ^ 26 + 2 ^ 26 * (d0 / 2 ^ 26) := (Nat.mod_add_div d0 (2 ^ 26)).symm
    have h1 : d1' = d1' % 2 ^ 26 + 2 ^ 26 * (d1' / 2 ^ 26) := (Nat.mod_add_div d1' (2 ^ 26)).symm
    have h2 : d2' = d2' % 2 ^ 26 + 2 ^ 26 * (d2' / 2 ^ 26) := (Nat.mod_add_div d2' (2 ^ 26)).symm
    have h3 : d3' = d3' % 2 ^ 26 + 2 ^ 26 * (d3' / 2 ^ 26) := (Nat.mod_add_div d3' (2 ^ 26)).symm
    have h4 : d4' = d4' % 2 ^ 26 + 2 ^ 26 * (d4' / 2 ^ 26) := (Nat.mod_add_div d4' (2 ^ 26)).symm
    have ha : a0 = a0 % 2 ^ 26 + 2 ^ 26 * (a0 / 2 ^ 26) := (Nat.mod_add_div a0 (2 ^ 26)).symm
    dsimp only [d1', d2', d3', d4', a0, B] at h1 h2 h3 h4 ha ⊢
    omega
  rw [hrel, Nat.add_mul_mod_self_right]

theorem polyStep_mod_p (r h m : Limbs5) :
    limbsVal (polyStep r h m) % P1305 = ((limbsVal h + limbsVal m) * limbsVal r) % P1305 := by
  unfold polyStep
  rw [poly_carry_mod_P1305, poly_mul_mod_P1305]
  have hsum : (h.h0 + m.h0) + (h.h1 + m.h1) * B + (h.h2 + m.h2) * B ^ 2 +
      (h.h3 + m.h3) * B ^ 3 + (h.h4 + m.h4) * B ^ 4 = limbsVal h + limbsVal m := by
    unfold limbsVal B; omega
  rw [hsum]
  rfl

-- Multi-block fold over a list of blocks
def polyBlocks (r : Limbs5) (h : Limbs5) : List Limbs5 → Limbs5
  | [] => h
  | m :: ms => polyBlocks r (polyStep r h m) ms

def polySpec (rVal : Nat) (acc : Nat) : List Limbs5 → Nat
  | [] => acc % P1305
  | m :: ms => polySpec rVal (((acc + limbsVal m) * rVal) % P1305) ms

theorem polyBlocks_spec (r h : Limbs5) (ms : List Limbs5)
    (hr : ClampedR r) (hh : LoopInv h) (hms : ∀ m ∈ ms, BlockBound m) :
    LoopInv (polyBlocks r h ms) ∧
    ReachableDomain (polyBlocks r h ms) ∧
    limbsVal (polyBlocks r h ms) % P1305 = polySpec (limbsVal r) (limbsVal h) ms := by
  induction ms generalizing h with
  | nil =>
    exact ⟨hh, loopInv_implies_reachableDomain h hh, rfl⟩
  | cons m ms ih =>
    have hm : BlockBound m := hms m (List.Mem.head _)
    have hms' : ∀ m' ∈ ms, BlockBound m' := fun m' hmem => hms m' (List.Mem.tail _ hmem)
    have hh' : LoopInv (polyStep r h m) := polyStep_preserves_inv r h m hr hh hm
    have ⟨hinv, hreach, hmod⟩ := ih (polyStep r h m) hh' hms'
    refine ⟨hinv, hreach, ?_⟩
    unfold polyBlocks polySpec
    rw [hmod]
    have hstep := polyStep_mod_p r h m
    -- Show polySpec depends on acc only mod P1305
    have hcong : ∀ (xs : List Limbs5) (a b : Nat), a % P1305 = b % P1305 →
        polySpec (limbsVal r) a xs = polySpec (limbsVal r) b xs := by
      intro xs
      induction xs with
      | nil => intro a b hab; exact hab
      | cons x xs' ihx =>
        intro a b hab
        unfold polySpec
        apply ihx
        have : ((a + limbsVal x) * limbsVal r) % P1305 = ((b + limbsVal x) * limbsVal r) % P1305 := by
          rw [Nat.mul_mod, Nat.add_mod a, hab, ← Nat.add_mod b, ← Nat.mul_mod]
        rw [this]
    exact hcong ms _ _ (by rw [hstep, Nat.mod_mod])

-- ============================================================================
-- 5. Final Reduction (`poly1305-finish`): BOTH `acr_tls` (1-carry) & `crypto` (2-carry)
-- ============================================================================

-- 5-step carry chain (shared prefix; complete carry chain of `poly1305-finish` in `acr_tls_poly1305.aln`)
def carry1 (h : Limbs5) : Limbs5 :=
  let h2 := h.h2 + h.h1 / B
  let h1 := h.h1 % B
  let h3 := h.h3 + h2 / B
  let h2 := h2 % B
  let h4 := h.h4 + h3 / B
  let h3 := h3 % B
  let h0 := h.h0 + (h4 / B) * 5
  let h4 := h4 % B
  let h1 := h1 + h0 / B
  let h0 := h0 % B
  ⟨h0, h1, h2, h3, h4⟩

-- 6-step carry chain (`lib/crypto.aln:1058-1063`, adds final `h1 -> h2` carry)
def carry2 (h : Limbs5) : Limbs5 :=
  let c := carry1 h
  ⟨c.h0, c.h1 % B, c.h2 + c.h1 / B, c.h3, c.h4⟩

def fxCarry1 (h : FxLimbs5) : FxLimbs5 :=
  let h2 := fxAdd h.h2 (fxShr h.h1 26)
  let h1 := fxAnd h.h1 MASK26
  let h3 := fxAdd h.h3 (fxShr h2 26)
  let h2 := fxAnd h2 MASK26
  let h4 := fxAdd h.h4 (fxShr h3 26)
  let h3 := fxAnd h3 MASK26
  let h0 := fxAdd h.h0 (fxMul (fxShr h4 26) 5)
  let h4 := fxAnd h4 MASK26
  let h1 := fxAdd h1 (fxShr h0 26)
  let h0 := fxAnd h0 MASK26
  ⟨h0, h1, h2, h3, h4⟩

def fxCarry2 (h : FxLimbs5) : FxLimbs5 :=
  let c := fxCarry1 h
  let h2 := fxAdd c.h2 (fxShr c.h1 26)
  let h1 := fxAnd c.h1 MASK26
  ⟨c.h0, h1, h2, c.h3, c.h4⟩

theorem carry1_mod_p (h : Limbs5) :
    limbsVal (carry1 h) % P1305 = limbsVal h % P1305 := by
  unfold carry1 limbsVal
  dsimp only
  let h2a := h.h2 + h.h1 / B
  let h1a := h.h1 % B
  let h3a := h.h3 + h2a / B
  let h2b := h2a % B
  let h4a := h.h4 + h3a / B
  let h3b := h3a % B
  let h0a := h.h0 + (h4a / B) * 5
  let h4b := h4a % B
  let h1b := h1a + h0a / B
  let h0b := h0a % B
  have hrel :
      h.h0 + h.h1 * B + h.h2 * B ^ 2 + h.h3 * B ^ 3 + h.h4 * B ^ 4 =
      (h0b + h1b * B + h2b * B ^ 2 + h3b * B ^ 3 + h4b * B ^ 4) + (h4a / B) * P1305 := by
    unfold B P1305
    dsimp only [h2a, h1a, h3a, h2b, h4a, h3b, h0a, h4b, h1b, h0b, B]
    omega
  rw [hrel, Nat.add_mul_mod_self_right]

theorem carry2_mod_p (h : Limbs5) :
    limbsVal (carry2 h) % P1305 = limbsVal h % P1305 := by
  have hval : limbsVal (carry2 h) = limbsVal (carry1 h) := by
    unfold carry2 limbsVal B
    dsimp only
    omega
  rw [hval, carry1_mod_p]

theorem carry1_canonical_on_reachable (h : Limbs5) (hr : ReachableDomain h) :
    AllLtB (carry1 h) := by
  rcases hr with ⟨h0, h1, h2, h3, h4⟩
  unfold AllLtB carry1 B at *
  dsimp only
  omega

theorem carry2_eq_carry1_on_reachable (h : Limbs5) (hr : ReachableDomain h) :
    carry2 h = carry1 h := by
  have hall := carry1_canonical_on_reachable h hr
  rcases hall with ⟨c0, c1, c2, c3, c4⟩
  unfold carry2
  have hdiv : (carry1 h).h1 / B = 0 := Nat.div_eq_of_lt c1
  have hmod : (carry1 h).h1 % B = (carry1 h).h1 := Nat.mod_eq_of_lt c1
  cases hc : carry1 h
  simp only [hc] at hdiv hmod ⊢
  simp [hdiv, hmod]

theorem carry2_canonical_on_standalone (h : Limbs5) (hs : StandaloneDomain h) :
    AllLtB (carry2 h) := by
  rcases hs with ⟨h0, h1, h2, h3, h4⟩
  unfold AllLtB carry2 carry1 B at *
  dsimp only
  by_cases hc1 : h.h1 < 2 ^ 26 <;> omega

theorem fxCarry1_exact_on_bounds (h : Limbs5)
    (h0 : h.h0 < 2 * B) (h1 : h.h1 < 2 * B) (h2 : h.h2 < B) (h3 : h.h3 < B) (h4 : h.h4 < B) :
    fxCarry1 (toFx h) = toFx (carry1 h) := by
  unfold B at h0 h1 h2 h3 h4
  unfold fxCarry1 carry1 toFx MASK26 B
  dsimp only
  have h5 : (5 : Int) = ((5 : Nat) : Int) := rfl
  rw [h5,
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxMul_nat _ 5 (by omega),
      fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat _ _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide)]

theorem fxCarry2_exact_on_bounds (h : Limbs5)
    (h0 : h.h0 < 2 * B) (h1 : h.h1 < 2 * B) (h2 : h.h2 < B) (h3 : h.h3 < B) (h4 : h.h4 < B) :
    fxCarry2 (toFx h) = toFx (carry2 h) := by
  unfold fxCarry2 carry2
  rw [fxCarry1_exact_on_bounds h h0 h1 h2 h3 h4]
  have hc1 : (carry1 h).h1 < 2 * B := by
    unfold carry1 B at *; dsimp only; omega
  have hc2 : (carry1 h).h2 < B := by
    unfold carry1 B at *; dsimp only; omega
  unfold toFx MASK26 B at *
  dsimp only
  rw [fxShr_nat, fxAdd_nat _ _ (by omega), fxAnd_mask _ 26 (by omega) (by decide)]

-- Branch-free final subtraction & mask selection (exact line-for-line match to BOTH files)
def fxSelectCanon (h : FxLimbs5) : FxLimbs5 :=
  let g0 := fxAdd h.h0 5
  let g1 := fxAdd h.h1 (fxShr g0 26)
  let g0m := fxAnd g0 MASK26
  let g2 := fxAdd h.h2 (fxShr g1 26)
  let g1m := fxAnd g1 MASK26
  let g3 := fxAdd h.h3 (fxShr g2 26)
  let g2m := fxAnd g2 MASK26
  let g4 := fxSub (fxAdd h.h4 (fxShr g3 26)) B
  let g3m := fxAnd g3 MASK26
  let keep := fxShr g4 26
  let red := fxXor keep (-1)
  { h0 := fxOr (fxAnd h.h0 keep) (fxAnd g0m red)
    h1 := fxOr (fxAnd h.h1 keep) (fxAnd g1m red)
    h2 := fxOr (fxAnd h.h2 keep) (fxAnd g2m red)
    h3 := fxOr (fxAnd h.h3 keep) (fxAnd g3m red)
    h4 := fxOr (fxAnd h.h4 keep) (fxAnd g4 red) }

def selectCanonNat (h : Limbs5) : Limbs5 :=
  let g0 := h.h0 + 5
  let g1 := h.h1 + g0 / B
  let g2 := h.h2 + g1 / B
  let g3 := h.h3 + g2 / B
  let g4sum := h.h4 + g3 / B
  if g4sum < B then h
  else ⟨g0 % B, g1 % B, g2 % B, g3 % B, g4sum - B⟩

theorem allLtB_lt_B5 (h : Limbs5) (hb : AllLtB h) :
    limbsVal h < 2 ^ 130 := by
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold limbsVal B at *
  omega

theorem selectCanon_g4_iff (h : Limbs5) (hb : AllLtB h) :
    let g0 := h.h0 + 5
    let g1 := h.h1 + g0 / B
    let g2 := h.h2 + g1 / B
    let g3 := h.h3 + g2 / B
    let g4sum := h.h4 + g3 / B
    (g4sum < B ↔ limbsVal h < P1305) ∧
    (g4sum ≤ B) ∧
    (g4sum = B ↔ limbsVal h ≥ P1305) := by
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold limbsVal B P1305 at *
  dsimp only
  omega

theorem selectCanonNat_spec (h : Limbs5) (hb : AllLtB h) :
    AllLtB (selectCanonNat h) ∧
    limbsVal (selectCanonNat h) = limbsVal h % P1305 ∧
    limbsVal (selectCanonNat h) < P1305 := by
  have hiff := selectCanon_g4_iff h hb
  dsimp only at hiff
  have hlt2p : limbsVal h < 2 * P1305 := by
    have := allLtB_lt_B5 h hb
    unfold P1305 at *; omega
  unfold selectCanonNat
  dsimp only
  split
  · rename_i hlt
    have hltp : limbsVal h < P1305 := hiff.1.mp hlt
    exact ⟨hb, (Nat.mod_eq_of_lt hltp).symm, hltp⟩
  · rename_i hge
    have hgep : limbsVal h ≥ P1305 := hiff.2.2.mp (by omega)
    rcases hb with ⟨h0, h1, h2, h3, h4⟩
    have hall : AllLtB ⟨(h.h0 + 5) % B, (h.h1 + (h.h0 + 5) / B) % B,
                        (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) % B,
                        (h.h3 + (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) / B) % B,
                        h.h4 + (h.h3 + (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) / B) / B - B⟩ := by
      unfold AllLtB B at *; dsimp only; omega
    have hsub : limbsVal ⟨(h.h0 + 5) % B, (h.h1 + (h.h0 + 5) / B) % B,
                          (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) % B,
                          (h.h3 + (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) / B) % B,
                          h.h4 + (h.h3 + (h.h2 + (h.h1 + (h.h0 + 5) / B) / B) / B) / B - B⟩ =
                limbsVal h - P1305 := by
      unfold limbsVal B P1305 at *; dsimp only; omega
    have hmod : limbsVal h % P1305 = limbsVal h - P1305 := by
      rw [Nat.mod_eq_sub_mod hgep, Nat.mod_eq_of_lt (by omega)]
    exact ⟨hall, by omega, by omega⟩

theorem fxSelectCanon_exact (h : Limbs5) (hb : AllLtB h) :
    fxSelectCanon (toFx h) = toFx (selectCanonNat h) := by
  have hiff := selectCanon_g4_iff h hb
  dsimp only at hiff
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold B at h0 h1 h2 h3 h4
  unfold fxSelectCanon selectCanonNat toFx MASK26 B
  dsimp only
  have h5 : (5 : Int) = ((5 : Nat) : Int) := rfl
  rw [h5,
      fxAdd_nat h.h0 5 (by omega),
      fxShr_nat, fxAdd_nat h.h1 _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat h.h2 _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat h.h3 _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide),
      fxShr_nat, fxAdd_nat h.h4 _ (by omega),
      fxAnd_mask _ 26 (by omega) (by decide)]
  let g0 := h.h0 + 5
  let g1 := h.h1 + g0 / 2 ^ 26
  let g2 := h.h2 + g1 / 2 ^ 26
  let g3 := h.h3 + g2 / 2 ^ 26
  let g4sum := h.h4 + g3 / 2 ^ 26
  have hB : ((2 ^ 26 : Nat) : Int) = (2 ^ 26 : Int) := by decide
  rw [hB, fxSub_range (g4sum : Int) (2 ^ 26 : Int) (by omega) (by omega)]
  split
  · rename_i hlt
    have hg4 : (g4sum : Int) - (2 ^ 26 : Int) < 0 := by omega
    have hg4ge : -(2 ^ 26 : Int) ≤ (g4sum : Int) - (2 ^ 26 : Int) := by omega
    have hkeep : fxShr ((g4sum : Int) - (2 ^ 26 : Int)) 26 = -1 := by
      unfold fxShr; omega
    rw [hkeep, fxXor_neg1_neg1]
    have hg4and : fxAnd ((g4sum : Int) - (2 ^ 26 : Int)) 0 = 0 := by
      unfold fxAnd; rw [show toU 0 = 0 by decide]; simp [fromU]; unfold fxWrap; decide
    rw [fxAnd_neg1_right h.h0 (by omega), fxAnd_zero_right _ (by omega), fxOr_zero_right h.h0 (by omega),
        fxAnd_neg1_right h.h1 (by omega), fxAnd_zero_right _ (by omega), fxOr_zero_right h.h1 (by omega),
        fxAnd_neg1_right h.h2 (by omega), fxAnd_zero_right _ (by omega), fxOr_zero_right h.h2 (by omega),
        fxAnd_neg1_right h.h3 (by omega), fxAnd_zero_right _ (by omega), fxOr_zero_right h.h3 (by omega),
        fxAnd_neg1_right h.h4 (by omega), hg4and, fxOr_zero_right h.h4 (by omega)]
  · rename_i hge
    have hg4eq : g4sum = 2 ^ 26 := by omega
    have hsub0 : (g4sum : Int) - (2 ^ 26 : Int) = 0 := by omega
    have hsub0n : g4sum - 2 ^ 26 = 0 := by omega
    rw [hsub0, fxShr_zero_26, fxXor_zero_neg1, hsub0n]
    rw [fxAnd_zero_right h.h0 (by omega), fxAnd_neg1_right _ (by omega), fxOr_zero_left _ (by omega),
        fxAnd_zero_right h.h1 (by omega), fxAnd_neg1_right _ (by omega), fxOr_zero_left _ (by omega),
        fxAnd_zero_right h.h2 (by omega), fxAnd_neg1_right _ (by omega), fxOr_zero_left _ (by omega),
        fxAnd_zero_right h.h3 (by omega), fxAnd_neg1_right _ (by omega), fxOr_zero_left _ (by omega),
        fxAnd_zero_right h.h4 (by omega), show fxOr 0 (fxAnd 0 (-1)) = 0 by decide]
    rfl

-- Final 32-bit packing & `+ s mod 2^128` (identical in BOTH `lib/crypto.aln` and `acr_tls_poly1305.aln`)
def fxPackTag (h : FxLimbs5) (s0 s1 s2 s3 : Int) : Int × Int × Int × Int :=
  let f0 := fxAdd (fxU32 (fxOr h.h0 (fxShl h.h1 26))) s0
  let f1 := fxAdd (fxAdd (fxU32 (fxOr (fxShr h.h1 6) (fxShl h.h2 20))) s1) (fxShr f0 32)
  let f2 := fxAdd (fxAdd (fxU32 (fxOr (fxShr h.h2 12) (fxShl h.h3 14))) s2) (fxShr f1 32)
  let f3 := fxAdd (fxAdd (fxU32 (fxOr (fxShr h.h3 18) (fxShl h.h4 8))) s3) (fxShr f2 32)
  (fxU32 f0, fxU32 f1, fxU32 f2, fxU32 f3)

def packTagNat (h : Limbs5) (s0 s1 s2 s3 : Nat) : Nat :=
  let w0 := (h.h0 ||| (h.h1 * 2 ^ 26)) % 2 ^ 32
  let w1 := ((h.h1 / 2 ^ 6) ||| (h.h2 * 2 ^ 20)) % 2 ^ 32
  let w2 := ((h.h2 / 2 ^ 12) ||| (h.h3 * 2 ^ 14)) % 2 ^ 32
  let w3 := ((h.h3 / 2 ^ 18) ||| (h.h4 * 2 ^ 8)) % 2 ^ 32
  let f0 := w0 + s0
  let f1 := w1 + s1 + f0 / 2 ^ 32
  let f2 := w2 + s2 + f1 / 2 ^ 32
  let f3 := w3 + s3 + f2 / 2 ^ 32
  (f0 % 2 ^ 32) + (f1 % 2 ^ 32) * 2 ^ 32 + (f2 % 2 ^ 32) * 2 ^ 64 + (f3 % 2 ^ 32) * 2 ^ 96

def fxTagVal (t : Int × Int × Int × Int) : Int :=
  t.1 + t.2.1 * 2 ^ 32 + t.2.2.1 * 2 ^ 64 + t.2.2.2 * 2 ^ 96

theorem packTagNat_exact (h : Limbs5) (hb : AllLtB h)
    (s0 s1 s2 s3 : Nat) :
    packTagNat h s0 s1 s2 s3 =
      (limbsVal h + (s0 + s1 * 2 ^ 32 + s2 * 2 ^ 64 + s3 * 2 ^ 96)) % 2 ^ 128 := by
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold B at h0 h1 h2 h3 h4
  unfold packTagNat limbsVal B
  dsimp only
  rw [or_shift_eq_add h.h0 h.h1 26 h0,
      or_shift_eq_add (h.h1 / 2 ^ 6) h.h2 20 (by omega),
      or_shift_eq_add (h.h2 / 2 ^ 12) h.h3 14 (by omega),
      or_shift_eq_add (h.h3 / 2 ^ 18) h.h4 8 (by omega)]
  have hw0 : (h.h0 + h.h1 * 2 ^ 26) / 2 ^ 32 = h.h1 / 2 ^ 6 := by omega
  have hw1 : (h.h1 / 2 ^ 6 + h.h2 * 2 ^ 20) / 2 ^ 32 = h.h2 / 2 ^ 12 := by omega
  have hw2 : (h.h2 / 2 ^ 12 + h.h3 * 2 ^ 14) / 2 ^ 32 = h.h3 / 2 ^ 18 := by omega
  have hw3 : (h.h3 / 2 ^ 18 + h.h4 * 2 ^ 8) / 2 ^ 32 = h.h4 / 2 ^ 24 := by omega
  omega

theorem fxPackTag_exact (h : Limbs5) (hb : AllLtB h)
    (s0 s1 s2 s3 : Nat) (hs0 : s0 < 2 ^ 32) (hs1 : s1 < 2 ^ 32) (hs2 : s2 < 2 ^ 32) (hs3 : s3 < 2 ^ 32) :
    fxTagVal (fxPackTag (toFx h) s0 s1 s2 s3) =
      ((packTagNat h s0 s1 s2 s3 : Nat) : Int) := by
  rcases hb with ⟨h0, h1, h2, h3, h4⟩
  unfold B at h0 h1 h2 h3 h4
  unfold fxPackTag fxTagVal packTagNat toFx
  dsimp only
  have hor0 : h.h0 ||| h.h1 * 2 ^ 26 < 2 ^ 60 := Nat.or_lt_two_pow (by omega) (by omega)
  have hor1 : h.h1 / 2 ^ 6 ||| h.h2 * 2 ^ 20 < 2 ^ 60 := Nat.or_lt_two_pow (by omega) (by omega)
  have hor2 : h.h2 / 2 ^ 12 ||| h.h3 * 2 ^ 14 < 2 ^ 60 := Nat.or_lt_two_pow (by omega) (by omega)
  have hor3 : h.h3 / 2 ^ 18 ||| h.h4 * 2 ^ 8 < 2 ^ 60 := Nat.or_lt_two_pow (by omega) (by omega)
  rw [fxShl_nat h.h1 26 (by omega), fxOr_nat h.h0 _ (by omega) (by omega),
      fxU32_nat (h.h0 ||| h.h1 * 2 ^ 26) (by omega), fxAdd_nat _ s0 (by omega),
      fxShr_nat h.h1 6, fxShl_nat h.h2 20 (by omega), fxOr_nat _ _ (by omega) (by omega),
      fxU32_nat (h.h1 / 2 ^ 6 ||| h.h2 * 2 ^ 20) (by omega), fxAdd_nat _ s1 (by omega),
      fxShr_nat _ 32, fxAdd_nat _ _ (by omega),
      fxShr_nat h.h2 12, fxShl_nat h.h3 14 (by omega), fxOr_nat _ _ (by omega) (by omega),
      fxU32_nat (h.h2 / 2 ^ 12 ||| h.h3 * 2 ^ 14) (by omega), fxAdd_nat _ s2 (by omega),
      fxShr_nat _ 32, fxAdd_nat _ _ (by omega),
      fxShr_nat h.h3 18, fxShl_nat h.h4 8 (by omega), fxOr_nat _ _ (by omega) (by omega),
      fxU32_nat (h.h3 / 2 ^ 18 ||| h.h4 * 2 ^ 8) (by omega), fxAdd_nat _ s3 (by omega),
      fxShr_nat _ 32, fxAdd_nat _ _ (by omega),
      fxU32_nat _ (by omega), fxU32_nat _ (by omega),
      fxU32_nat _ (by omega), fxU32_nat _ (by omega)]
  simp only [Int.natCast_add, Int.natCast_mul]
  rfl

-- End-to-end finalizer models for BOTH `acr_tls_poly1305.aln` (1-carry) and `lib/crypto.aln` (2-carry)
def fxFinishTls (h : FxLimbs5) (s0 s1 s2 s3 : Int) : Int × Int × Int × Int :=
  fxPackTag (fxSelectCanon (fxCarry1 h)) s0 s1 s2 s3

def fxFinishCrypto (h : FxLimbs5) (s0 s1 s2 s3 : Int) : Int × Int × Int × Int :=
  fxPackTag (fxSelectCanon (fxCarry2 h)) s0 s1 s2 s3

theorem poly1305_finish_tls_reachable (h : Limbs5) (hr : ReachableDomain h)
    (s0 s1 s2 s3 : Nat) (hs0 : s0 < 2 ^ 32) (hs1 : s1 < 2 ^ 32) (hs2 : s2 < 2 ^ 32) (hs3 : s3 < 2 ^ 32) :
    fxTagVal (fxFinishTls (toFx h) s0 s1 s2 s3) =
      (((limbsVal h % P1305 + (s0 + s1 * 2 ^ 32 + s2 * 2 ^ 64 + s3 * 2 ^ 96)) % 2 ^ 128 : Nat) : Int) := by
  have hall1 := carry1_canonical_on_reachable h hr
  have ⟨hallS, hvalS, _⟩ := selectCanonNat_spec (carry1 h) hall1
  unfold fxFinishTls
  rcases hr with ⟨h0, h1, h2, h3, h4⟩
  rw [fxCarry1_exact_on_bounds h (by omega) (by omega) h2 h3 h4,
      fxSelectCanon_exact (carry1 h) hall1,
      fxPackTag_exact _ hallS s0 s1 s2 s3 hs0 hs1 hs2 hs3,
      packTagNat_exact _ hallS s0 s1 s2 s3,
      hvalS, carry1_mod_p]

theorem poly1305_finish_crypto_reachable (h : Limbs5) (hr : ReachableDomain h)
    (s0 s1 s2 s3 : Nat) (hs0 : s0 < 2 ^ 32) (hs1 : s1 < 2 ^ 32) (hs2 : s2 < 2 ^ 32) (hs3 : s3 < 2 ^ 32) :
    fxTagVal (fxFinishCrypto (toFx h) s0 s1 s2 s3) =
      (((limbsVal h % P1305 + (s0 + s1 * 2 ^ 32 + s2 * 2 ^ 64 + s3 * 2 ^ 96)) % 2 ^ 128 : Nat) : Int) := by
  have heq := carry2_eq_carry1_on_reachable h hr
  have hall2 : AllLtB (carry2 h) := by rw [heq]; exact carry1_canonical_on_reachable h hr
  have ⟨hallS, hvalS, _⟩ := selectCanonNat_spec (carry2 h) hall2
  unfold fxFinishCrypto
  rcases hr with ⟨h0, h1, h2, h3, h4⟩
  rw [fxCarry2_exact_on_bounds h (by omega) (by omega) h2 h3 h4,
      fxSelectCanon_exact (carry2 h) hall2,
      fxPackTag_exact _ hallS s0 s1 s2 s3 hs0 hs1 hs2 hs3,
      packTagNat_exact _ hallS s0 s1 s2 s3,
      hvalS, carry2_mod_p]

theorem poly1305_finish_crypto_standalone (h : Limbs5) (hs : StandaloneDomain h)
    (s0 s1 s2 s3 : Nat) (hs0 : s0 < 2 ^ 32) (hs1 : s1 < 2 ^ 32) (hs2 : s2 < 2 ^ 32) (hs3 : s3 < 2 ^ 32) :
    fxTagVal (fxFinishCrypto (toFx h) s0 s1 s2 s3) =
      (((limbsVal h % P1305 + (s0 + s1 * 2 ^ 32 + s2 * 2 ^ 64 + s3 * 2 ^ 96)) % 2 ^ 128 : Nat) : Int) := by
  have hall2 := carry2_canonical_on_standalone h hs
  have ⟨hallS, hvalS, _⟩ := selectCanonNat_spec (carry2 h) hall2
  unfold fxFinishCrypto
  rcases hs with ⟨h0, h1, h2, h3, h4⟩
  rw [fxCarry2_exact_on_bounds h h0 (by omega) (by omega) h3 h4,
      fxSelectCanon_exact (carry2 h) hall2,
      fxPackTag_exact _ hallS s0 s1 s2 s3 hs0 hs1 hs2 hs3,
      packTagNat_exact _ hallS s0 s1 s2 s3,
      hvalS, carry2_mod_p]

-- ============================================================================
-- 6. Explicit Out-of-Domain Regression Witnesses
-- ============================================================================

-- Witness 1 (v4.1 converged requirement): (B, 2*B - 1, B - 2, 1, 0)
-- Violates BOTH 1-carry (`acr_tls_poly1305.aln`) and 2-carry (`lib/crypto.aln`)!
def witnessOutOfDomain : Limbs5 := ⟨B, 2 * B - 1, B - 2, 1, 0⟩

theorem witness_out_of_domain_not_in_domains :
    ¬ ReachableDomain witnessOutOfDomain ∧ ¬ StandaloneDomain witnessOutOfDomain := by
  unfold ReachableDomain StandaloneDomain witnessOutOfDomain B
  dsimp only
  omega

theorem witness_out_of_domain_breaks_both :
    ¬ AllLtB (carry1 witnessOutOfDomain) ∧
    ¬ AllLtB (carry2 witnessOutOfDomain) ∧
    (fxSelectCanon (fxCarry1 (toFx witnessOutOfDomain))).h1 = (B : Int) ∧
    (fxSelectCanon (fxCarry2 (toFx witnessOutOfDomain))).h2 = (B : Int) ∧
    fxTagVal (fxFinishTls (toFx witnessOutOfDomain) 0 0 0 0) ≠
      (((limbsVal witnessOutOfDomain % P1305) % 2 ^ 128 : Nat) : Int) ∧
    fxTagVal (fxFinishCrypto (toFx witnessOutOfDomain) 0 0 0 0) ≠
      (((limbsVal witnessOutOfDomain % P1305) % 2 ^ 128 : Nat) : Int) := by
  unfold AllLtB
  decide

-- Witness 2 (`acr_tls_poly1305.aln` vs `lib/crypto.aln` separation): (B, B - 1, 1, 0, 0)
-- Passes 2-carry (`StandaloneDomain`), FAILS 1-carry (`acr_tls_poly1305.aln`)!
def witnessAcrTlsFail : Limbs5 := ⟨B, B - 1, 1, 0, 0⟩

theorem witness_acr_tls_fails_crypto_passes :
    ¬ ReachableDomain witnessAcrTlsFail ∧
    StandaloneDomain witnessAcrTlsFail ∧
    ¬ AllLtB (carry1 witnessAcrTlsFail) ∧
    AllLtB (carry2 witnessAcrTlsFail) ∧
    fxTagVal (fxFinishTls (toFx witnessAcrTlsFail) 0 0 0 0) ≠
      (((limbsVal witnessAcrTlsFail % P1305) % 2 ^ 128 : Nat) : Int) ∧
    fxTagVal (fxFinishCrypto (toFx witnessAcrTlsFail) 0 0 0 0) =
      (((limbsVal witnessAcrTlsFail % P1305) % 2 ^ 128 : Nat) : Int) := by
  unfold ReachableDomain StandaloneDomain AllLtB
  decide

-- Witness 3 (sharpness of `h1 < 2*B - 1` on ReachableDomain): (B - 1, 2*B - 1, B - 1, B - 1, B - 1)
-- Satisfies `h0, h2, h3, h4 < B`, violates ONLY `h1 < 2*B - 1` by 1, and breaks 1-carry canonical limbs!
def witnessSharpH1 : Limbs5 := ⟨B - 1, 2 * B - 1, B - 1, B - 1, B - 1⟩

theorem witness_sharp_h1_bound_acr_tls :
    witnessSharpH1.h0 < B ∧ witnessSharpH1.h2 < B ∧ witnessSharpH1.h3 < B ∧ witnessSharpH1.h4 < B ∧
    witnessSharpH1.h1 = 2 * B - 1 ∧
    ¬ AllLtB (carry1 witnessSharpH1) ∧
    (fxSelectCanon (fxCarry1 (toFx witnessSharpH1))).h1 = (B : Int) := by
  unfold AllLtB
  decide

-- ============================================================================
-- 7. Full End-to-End RFC 8439 §2.5.2 Test Vector (Kernel-Checked, Zero `native_decide`)
-- ============================================================================

def u32ToBytesLE (w : Nat) : List Nat :=
  [w % 256, (w / 256) % 256, (w / 65536) % 256, (w / 16777216) % 256]

def fxTagToBytesLE (t : Int × Int × Int × Int) : List Nat :=
  u32ToBytesLE t.1.toNat ++ u32ToBytesLE t.2.1.toNat ++
  u32ToBytesLE t.2.2.1.toNat ++ u32ToBytesLE t.2.2.2.toNat

def padShortBlock (chunk : List Nat) : List Nat :=
  chunk ++ [1] ++ List.replicate (15 - chunk.length) 0

def fxPolyLoopFuel (fuel : Nat) (r h : FxLimbs5) (msg : List Nat) : FxLimbs5 :=
  match fuel, msg with
  | 0, _ => h
  | _, [] => h
  | fuel' + 1, _ =>
    if msg.length ≥ 16 then
      let blk := msg.take 16
      let rest := msg.drop 16
      let m := fxLoadBlockLimbs blk (2 ^ 24)
      fxPolyLoopFuel fuel' r (fxPolyStep r h m) rest
    else
      let blk := padShortBlock msg
      let m := fxLoadBlockLimbs blk 0
      fxPolyStep r h m

def fxPolyLoop (r h : FxLimbs5) (msg : List Nat) : FxLimbs5 :=
  fxPolyLoopFuel (msg.length / 16 + 1) r h msg

def poly1305MacCrypto (key msg : List Nat) : List Nat :=
  let r := fxClampRLimbs key
  let h := fxPolyLoop r ⟨0, 0, 0, 0, 0⟩ msg
  let tag := fxFinishCrypto h (u32At key 16) (u32At key 20) (u32At key 24) (u32At key 28)
  fxTagToBytesLE tag

def poly1305MacTls (key msg : List Nat) : List Nat :=
  let r := fxClampRLimbs key
  let h := fxPolyLoop r ⟨0, 0, 0, 0, 0⟩ msg
  let tag := fxFinishTls h (u32At key 16) (u32At key 20) (u32At key 24) (u32At key 28)
  fxTagToBytesLE tag

-- RFC 8439 Section 2.5.2 test vector:
-- Key: 85:d6:be:78:57:55:6d:33:7f:44:52:fe:42:d5:06:a8:01:03:80:8a:fb:0d:b2:fd:4a:bf:f6:af:41:49:f5:1b
def rfc8439Key : List Nat :=
  [0x85, 0xd6, 0xbe, 0x78, 0x57, 0x55, 0x6d, 0x33,
   0x7f, 0x44, 0x52, 0xfe, 0x42, 0xd5, 0x06, 0xa8,
   0x01, 0x03, 0x80, 0x8a, 0xfb, 0x0d, 0xb2, 0xfd,
   0x4a, 0xbf, 0xf6, 0xaf, 0x41, 0x49, 0xf5, 0x1b]

-- Message: "Cryptographic Forum Research Group" (34 bytes)
def rfc8439Msg : List Nat :=
  [0x43, 0x72, 0x79, 0x70, 0x74, 0x6f, 0x67, 0x72,
   0x61, 0x70, 0x68, 0x69, 0x63, 0x20, 0x46, 0x6f,
   0x72, 0x75, 0x6d, 0x20, 0x52, 0x65, 0x73, 0x65,
   0x61, 0x72, 0x63, 0x68, 0x20, 0x47, 0x72, 0x6f,
   0x75, 0x70]

-- Expected Tag: a8:06:1d:c1:30:51:36:c6:c2:2b:8b:af:0c:01:27:a9
def rfc8439ExpectedTag : List Nat :=
  [0xa8, 0x06, 0x1d, 0xc1, 0x30, 0x51, 0x36, 0xc6,
   0xc2, 0x2b, 0x8b, 0xaf, 0x0c, 0x01, 0x27, 0xa9]

theorem rfc8439_blocks_step :
    let r := clampRLimbs rfc8439Key
    let m0 := loadBlockLimbs (rfc8439Msg.take 16) (2 ^ 24)
    let m1 := loadBlockLimbs ((rfc8439Msg.drop 16).take 16) (2 ^ 24)
    let m2 := loadBlockLimbs (padShortBlock ((rfc8439Msg.drop 16).drop 16)) 0
    fxClampRLimbs rfc8439Key = toFx r ∧
    fxLoadBlockLimbs (rfc8439Msg.take 16) (2 ^ 24) = toFx m0 ∧
    fxLoadBlockLimbs ((rfc8439Msg.drop 16).take 16) (2 ^ 24) = toFx m1 ∧
    fxLoadBlockLimbs (padShortBlock ((rfc8439Msg.drop 16).drop 16)) 0 = toFx m2 := by
  decide

theorem rfc8439_loop_eq_nat :
    let r := clampRLimbs rfc8439Key
    let m0 := loadBlockLimbs (rfc8439Msg.take 16) (2 ^ 24)
    let m1 := loadBlockLimbs ((rfc8439Msg.drop 16).take 16) (2 ^ 24)
    let m2 := loadBlockLimbs (padShortBlock ((rfc8439Msg.drop 16).drop 16)) 0
    let h1 := polyStep r ⟨0, 0, 0, 0, 0⟩ m0
    let h2 := polyStep r h1 m1
    let h3 := polyStep r h2 m2
    fxPolyLoop (fxClampRLimbs rfc8439Key) ⟨0, 0, 0, 0, 0⟩ rfc8439Msg = toFx h3 := by
  have ⟨hr, hm0, hm1, hm2⟩ := rfc8439_blocks_step
  dsimp only at hr hm0 hm1 hm2 ⊢
  have hclr : ClampedR (clampRLimbs rfc8439Key) := clampR_bounds rfc8439Key
  have hbm0 : BlockBound (loadBlockLimbs (rfc8439Msg.take 16) (2 ^ 24)) := by
    unfold BlockBound; decide
  have hbm1 : BlockBound (loadBlockLimbs ((rfc8439Msg.drop 16).take 16) (2 ^ 24)) := by
    unfold BlockBound; decide
  have hbm2 : BlockBound (loadBlockLimbs (padShortBlock ((rfc8439Msg.drop 16).drop 16)) 0) := by
    unfold BlockBound; decide
  have hi0 : LoopInv ⟨0, 0, 0, 0, 0⟩ := zero_satisfies_loopInv
  have hi1 := polyStep_preserves_inv _ _ _ hclr hi0 hbm0
  have hi2 := polyStep_preserves_inv _ _ _ hclr hi1 hbm1
  have hlen0 : rfc8439Msg.length / 16 + 1 = 3 := by decide
  unfold fxPolyLoop
  rw [hlen0]
  have hunf : ∀ (r h : FxLimbs5),
      fxPolyLoopFuel 3 r h rfc8439Msg =
      fxPolyStep r
        (fxPolyStep r
          (fxPolyStep r h (fxLoadBlockLimbs (rfc8439Msg.take 16) (2 ^ 24)))
          (fxLoadBlockLimbs ((rfc8439Msg.drop 16).take 16) (2 ^ 24)))
        (fxLoadBlockLimbs (padShortBlock ((rfc8439Msg.drop 16).drop 16)) 0) := by
    intro r h
    rfl
  rw [hunf, hr, hm0, hm1, hm2]
  change fxPolyStep (toFx _) (fxPolyStep (toFx _) (fxPolyStep (toFx _) (toFx ⟨0, 0, 0, 0, 0⟩) (toFx _)) (toFx _)) (toFx _) = _
  rw [fxPolyStep_exact _ _ _ hclr hi0 hbm0,
      fxPolyStep_exact _ _ _ hclr hi1 hbm1,
      fxPolyStep_exact _ _ _ hclr hi2 hbm2]

theorem rfc8439_sec252_test_vector :
    poly1305MacCrypto rfc8439Key rfc8439Msg = rfc8439ExpectedTag := by
  unfold poly1305MacCrypto
  dsimp only
  rw [rfc8439_loop_eq_nat]
  decide

theorem rfc8439_sec252_tls_agrees :
    poly1305MacTls rfc8439Key rfc8439Msg = rfc8439ExpectedTag := by
  unfold poly1305MacTls
  dsimp only
  rw [rfc8439_loop_eq_nat]
  decide

end Poly1305Proofs

#print axioms Poly1305Proofs.constants_eq
#print axioms Poly1305Proofs.fxWrap_of_range
#print axioms Poly1305Proofs.fxWrap_emod
#print axioms Poly1305Proofs.fxAdd_nat
#print axioms Poly1305Proofs.fxSub_range
#print axioms Poly1305Proofs.fxMul_nat
#print axioms Poly1305Proofs.fxShr_nat
#print axioms Poly1305Proofs.fxShl_nat
#print axioms Poly1305Proofs.toU_nat
#print axioms Poly1305Proofs.fromU_small
#print axioms Poly1305Proofs.fxAnd_nat
#print axioms Poly1305Proofs.fxAnd_mask
#print axioms Poly1305Proofs.fxOr_nat
#print axioms Poly1305Proofs.fxU32_nat
#print axioms Poly1305Proofs.fxShr_neg1_26
#print axioms Poly1305Proofs.fxShr_zero_26
#print axioms Poly1305Proofs.fxXor_neg1_neg1
#print axioms Poly1305Proofs.fxXor_zero_neg1
#print axioms Poly1305Proofs.fxAnd_zero_right
#print axioms Poly1305Proofs.fxAnd_neg1_right
#print axioms Poly1305Proofs.fxOr_zero_right
#print axioms Poly1305Proofs.fxOr_zero_left
#print axioms Poly1305Proofs.or_shift_eq_add
#print axioms Poly1305Proofs.u32At_lt
#print axioms Poly1305Proofs.loadBlock_bounds
#print axioms Poly1305Proofs.loadBlock_val
#print axioms Poly1305Proofs.fxLoadBlock_exact
#print axioms Poly1305Proofs.clampR_bounds
#print axioms Poly1305Proofs.clampedR_lt_B
#print axioms Poly1305Proofs.clampedR_s_bounds
#print axioms Poly1305Proofs.fxClampR_exact
#print axioms Poly1305Proofs.testBit_limbsVal
#print axioms Poly1305Proofs.testBit_u32At
#print axioms Poly1305Proofs.testBit_le16Val
#print axioms Poly1305Proofs.clamp_mask_bits
#print axioms Poly1305Proofs.clampR_eq_rfc_mask
#print axioms Poly1305Proofs.rfcByteMask_bits
#print axioms Poly1305Proofs.byteAt_rfcClampBytes16
#print axioms Poly1305Proofs.rfcClampBytes16_valid
#print axioms Poly1305Proofs.clampR_eq_rfc_bytes
#print axioms Poly1305Proofs.zero_satisfies_loopInv
#print axioms Poly1305Proofs.loopInv_implies_reachableDomain
#print axioms Poly1305Proofs.nat_mul_le_mul
#print axioms Poly1305Proofs.polyStep_bounds
#print axioms Poly1305Proofs.polyStep_preserves_inv
#print axioms Poly1305Proofs.fxPolyStep_exact
#print axioms Poly1305Proofs.mod_P1305_B5
#print axioms Poly1305Proofs.poly_mul_mod_P1305
#print axioms Poly1305Proofs.poly_carry_mod_P1305
#print axioms Poly1305Proofs.polyStep_mod_p
#print axioms Poly1305Proofs.polyBlocks_spec
#print axioms Poly1305Proofs.carry1_mod_p
#print axioms Poly1305Proofs.carry2_mod_p
#print axioms Poly1305Proofs.carry1_canonical_on_reachable
#print axioms Poly1305Proofs.carry2_eq_carry1_on_reachable
#print axioms Poly1305Proofs.carry2_canonical_on_standalone
#print axioms Poly1305Proofs.fxCarry1_exact_on_bounds
#print axioms Poly1305Proofs.fxCarry2_exact_on_bounds
#print axioms Poly1305Proofs.allLtB_lt_B5
#print axioms Poly1305Proofs.selectCanon_g4_iff
#print axioms Poly1305Proofs.selectCanonNat_spec
#print axioms Poly1305Proofs.fxSelectCanon_exact
#print axioms Poly1305Proofs.packTagNat_exact
#print axioms Poly1305Proofs.fxPackTag_exact
#print axioms Poly1305Proofs.poly1305_finish_tls_reachable
#print axioms Poly1305Proofs.poly1305_finish_crypto_reachable
#print axioms Poly1305Proofs.poly1305_finish_crypto_standalone
#print axioms Poly1305Proofs.witness_out_of_domain_not_in_domains
#print axioms Poly1305Proofs.witness_out_of_domain_breaks_both
#print axioms Poly1305Proofs.witness_acr_tls_fails_crypto_passes
#print axioms Poly1305Proofs.witness_sharp_h1_bound_acr_tls
#print axioms Poly1305Proofs.rfc8439_blocks_step
#print axioms Poly1305Proofs.rfc8439_loop_eq_nat
#print axioms Poly1305Proofs.rfc8439_sec252_test_vector
#print axioms Poly1305Proofs.rfc8439_sec252_tls_agrees
