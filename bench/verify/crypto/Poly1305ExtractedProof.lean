-- @alien-proof: extracted
import Poly1305Extracted
import Poly1305Proofs

/-
  Poly1305ExtractedProof: proofs about the alien-lean extraction of the Poly1305 5 x 26-bit limb arithmetic of
  lib/crypto.aln (`Poly1305Extracted.lean`: `poly1305-clamp-limb`, `poly1305-mulred-limb`,
  `poly1305-freeze-limb`), stated directly over the extracted `_typed` definitions and their 61-bit fixnum
  operations. `poly1305-mulred-limb` is the `poly1305-mulred` macro body that the full-block loop
  (`poly1305-step16` in `poly1305-fast`) expands inline, so the theorems cover the hot loop's arithmetic.
  Init-only Lean 4. The natural-number models and their congruence proofs come from `Poly1305Proofs`.

  What is proved:
  1. Fixnum bridge. On fixnums every extracted operation (`aFxAddInt`, `aFxMulInt`, `aFxShrInt`, ...,
     `aFxWrap`) equals the hand model's operation (`add_br`, `mul_br`, `shr26`, `and_br`, ...).
  2. Clamping (RFC 8439 2.5). The extracted limbs read from the key words at bytes 0, 3, 6, 9, 12 are the
     clamped `r`: each limb is within its mask, the value is the little-endian key AND
     `0x0ffffffc0ffffffc0ffffffc0fffffff`, equal to the RFC byte-wise clamp (`clamp_exact`).
  3. Multiply-reduce. For a clamped `r`, an accumulator in the loop invariant and a message block, the five
     extracted limbs equal the exact natural-number step: no product, sum, shift or mask wraps
     (`mulred_exact`); the result is congruent to `(h + m) * r` modulo `p = 2^130 - 5` and again satisfies
     the loop invariant (`extracted_block_step`).
  4. Freeze. The extracted carry and branch-free select return the canonical limbs (each `< 2^26`) of
     `h mod p`, with no wrap, on the loop's reachable domain and on the standalone domain (`freeze_exact`).
  5. End to end: clamp, one block step from zero and freeze give `(m * r) mod p`
     (`extracted_clamp_step_freeze`).

  Model scope: the key and message byte loads (`bytes-u32-at`, `bytes-u56-at`), the message-limb additions
  and the final `+ s mod 2^128` packing in `poly1305-finish` are outside the extracted functions; their
  arithmetic is modelled in `Poly1305Proofs`.
-/

set_option linter.unusedSimpArgs false

namespace Poly1305ExtractedProof

open AlienPrelude
open Poly1305Extracted
open Poly1305Proofs (fxWrap fxAdd fxSub fxMul fxShr fxAnd fxOr fxXor toU fromU Limbs5 FxLimbs5 toFx limbsVal
  B P1305 MASK26 ClampedR LoopInv BlockBound ReachableDomain StandaloneDomain AllLtB polyStep fxPolyStep
  fxCarry2 carry2 fxSelectCanon selectCanonNat clampRLimbs fxClampRLimbs u32At ValidBytes16 le16Val
  CLAMP_MASK128 CLAMP_R0 CLAMP_R1 CLAMP_R2 CLAMP_R3 CLAMP_R4)

/-! ## The extracted fixnum operations are the hand model's fixnum operations on fixnums -/

def InR (x : Int) : Prop := -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60

theorem wrap_fx (x : Int) : aFxWrap x = fxWrap x := by
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = (x + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
  split <;> omega

theorem wrap_id (x : Int) (h : InR x) : aFxWrap x = x := by
  rw [wrap_fx]; unfold fxWrap InR at *; omega

theorem inR_wrap (x : Int) : InR (fxWrap x) := by unfold InR fxWrap; omega

theorem inR_add (a b : Int) : InR (fxAdd a b) := inR_wrap _
theorem inR_sub (a b : Int) : InR (fxSub a b) := inR_wrap _
theorem inR_mul (a b : Int) : InR (fxMul a b) := inR_wrap _
theorem inR_and (a b : Int) : InR (fxAnd a b) := inR_wrap _
theorem inR_or (a b : Int) : InR (fxOr a b) := inR_wrap _
theorem inR_xor (a b : Int) : InR (fxXor a b) := inR_wrap _

theorem add_br (a b : Int) (ha : InR a) (hb : InR b) : aFxAddInt a b = fxAdd a b := by
  unfold aFxAddInt; rw [wrap_id a ha, wrap_id b hb, wrap_fx]; rfl
theorem sub_br (a b : Int) (ha : InR a) (hb : InR b) : aFxSubInt a b = fxSub a b := by
  unfold aFxSubInt; rw [wrap_id a ha, wrap_id b hb, wrap_fx]; rfl
theorem mul_br (a b : Int) (ha : InR a) (hb : InR b) : aFxMulInt a b = fxMul a b := by
  unfold aFxMulInt; rw [wrap_id a ha, wrap_id b hb, wrap_fx]; rfl
theorem and_br (a b : Int) : aFxAndInt a b = fxAnd a b := by
  unfold aFxAndInt; rw [wrap_fx]; rfl
theorem or_br (a b : Int) : aFxOrInt a b = fxOr a b := by
  unfold aFxOrInt; rw [wrap_fx]; rfl
theorem xor_br (a b : Int) : aFxXorInt a b = fxXor a b := by
  unfold aFxXorInt; rw [wrap_fx]; rfl

theorem shr_br (a k : Int) (ha : InR a) (hk0 : 0 ≤ k) (hk : k < 64) (hq : InR (a / 2 ^ k.toNat)) :
    aFxShrInt a k = fxShr a k.toNat := by
  unfold aFxShrInt fxShr
  rw [wrap_id k (by unfold InR; omega), wrap_id a ha]
  have hm : (Int.emod k 64).toNat = k.toNat := by
    change (k % 64).toNat = k.toNat
    rw [Int.emod_eq_of_lt hk0 hk]
  simp only [hm]
  have hp : (0 : Int) ≤ 2 ^ k.toNat := Int.pow_nonneg (by decide)
  rw [Int.fdiv_eq_ediv, ite_eq_left_iff.mpr (fun h => absurd (Or.inl hp) h), Int.sub_zero]
  exact wrap_id _ hq

theorem shr26 (a : Int) (ha : InR a) : aFxShrInt a 26 = fxShr a 26 :=
  shr_br a 26 ha (by decide) (by decide) (by
    rw [show (2 : Int) ^ (26 : Int).toNat = 67108864 from rfl]; unfold InR at *; omega)

theorem inR_shr26 (a : Int) (ha : InR a) : InR (fxShr a 26) := by
  unfold fxShr; rw [show (2 : Int) ^ (26 : Nat) = 67108864 from rfl]; unfold InR at *; omega

theorem shr2 (a : Int) (ha : InR a) : aFxShrInt a 2 = fxShr a 2 :=
  shr_br a 2 ha (by decide) (by decide) (by
    rw [show (2 : Int) ^ (2 : Int).toNat = 4 from rfl]; unfold InR at *; omega)

theorem shr4 (a : Int) (ha : InR a) : aFxShrInt a 4 = fxShr a 4 :=
  shr_br a 4 ha (by decide) (by decide) (by
    rw [show (2 : Int) ^ (4 : Int).toNat = 16 from rfl]; unfold InR at *; omega)

theorem shr6 (a : Int) (ha : InR a) : aFxShrInt a 6 = fxShr a 6 :=
  shr_br a 6 ha (by decide) (by decide) (by
    rw [show (2 : Int) ^ (6 : Int).toNat = 64 from rfl]; unfold InR at *; omega)

theorem shr8 (a : Int) (ha : InR a) : aFxShrInt a 8 = fxShr a 8 :=
  shr_br a 8 ha (by decide) (by decide) (by
    rw [show (2 : Int) ^ (8 : Int).toNat = 256 from rfl]; unfold InR at *; omega)

theorem mask26 : ((MASK26 : Nat) : Int) = 67108863 := by decide

theorem inR5 : InR 5 := by unfold InR; omega

theorem wv : aFxWrap 0 = 0 ∧ aFxWrap 1 = 1 ∧ aFxWrap 2 = 2 ∧ aFxWrap 3 = 3 ∧ aFxWrap 4 = 4 := by decide

/-! ## Multiply-reduce (`poly1305-mulred-limb`, the body shared with the full-block loop) -/

/-- The five extracted output limbs of one multiply-reduce step. -/
def mulredE (r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4 : Int) : FxLimbs5 :=
  ⟨poly1305_mulred_limb_typed 0 r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4,
   poly1305_mulred_limb_typed 1 r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4,
   poly1305_mulred_limb_typed 2 r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4,
   poly1305_mulred_limb_typed 3 r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4,
   poly1305_mulred_limb_typed 4 r0 r1 r2 r3 r4 s1 s2 s3 s4 h0 h1 h2 h3 h4⟩

theorem mulredE_fx (r h m : FxLimbs5) (hr0 : InR r.h0) (hr1 : InR r.h1) (hr2 : InR r.h2) (hr3 : InR r.h3)
    (hr4 : InR r.h4) :
    mulredE r.h0 r.h1 r.h2 r.h3 r.h4 (fxMul r.h1 5) (fxMul r.h2 5) (fxMul r.h3 5) (fxMul r.h4 5)
      (fxAdd h.h0 m.h0) (fxAdd h.h1 m.h1) (fxAdd h.h2 m.h2) (fxAdd h.h3 m.h3) (fxAdd h.h4 m.h4) =
    fxPolyStep r h m := by
  unfold mulredE poly1305_mulred_limb_typed fxPolyStep
  simp only [add_br, mul_br, shr26, and_br, inR_add, inR_mul, inR_and, inR_shr26, inR5, wv,
    hr0, hr1, hr2, hr3, hr4, dite_true, dite_false,
    Int.reduceEq, mask26]

theorem inR_nat (n : Nat) (h : n < 2 ^ 60) : InR (n : Int) := by unfold InR; omega

/-- The extracted multiply-reduce limbs are the exact natural-number block step of `Poly1305Proofs`
  (no 61-bit wrap anywhere), for a clamped `r`, an accumulator in the loop invariant and a message block. -/
theorem mulred_exact (r h m : Limbs5) (hr : ClampedR r) (hh : LoopInv h) (hm : BlockBound m) :
    mulredE r.h0 r.h1 r.h2 r.h3 r.h4 ((r.h1 * 5 : Nat) : Int) ((r.h2 * 5 : Nat) : Int) ((r.h3 * 5 : Nat) : Int)
      ((r.h4 * 5 : Nat) : Int) ((h.h0 + m.h0 : Nat) : Int) ((h.h1 + m.h1 : Nat) : Int) ((h.h2 + m.h2 : Nat) : Int)
      ((h.h3 + m.h3 : Nat) : Int) ((h.h4 + m.h4 : Nat) : Int) = toFx (polyStep r h m) := by
  have hb := Poly1305Proofs.clampedR_lt_B r hr
  have hh' := hh
  have hm' := hm
  rcases hh' with ⟨h0, h1, h2, h3, h4⟩
  rcases hm' with ⟨m0, m1, m2, m3, m4⟩
  unfold B at hb h0 h1 h2 h3 h4 m0 m1 m2 m3
  have e5 : (5 : Int) = ((5 : Nat) : Int) := rfl
  have es : ∀ x : Nat, x < 2 ^ 26 → ((x * 5 : Nat) : Int) = fxMul (x : Int) 5 := fun x hx => by
    rw [e5, Poly1305Proofs.fxMul_nat _ _ (by omega)]
  have ea : ∀ x y : Nat, x + y < 2 ^ 60 → ((x + y : Nat) : Int) = fxAdd (x : Int) (y : Int) := fun x y hxy => by
    rw [Poly1305Proofs.fxAdd_nat _ _ hxy]
  rw [es _ hb.2.1, es _ hb.2.2.1, es _ hb.2.2.2.1, es _ hb.2.2.2.2.2, ea _ _ (by omega), ea _ _ (by omega),
    ea _ _ (by omega), ea _ _ (by omega), ea _ _ (by omega)]
  have hx := mulredE_fx (toFx r) (toFx h) (toFx m) (inR_nat _ (by omega)) (inR_nat _ (by omega))
    (inR_nat _ (by omega)) (inR_nat _ (by omega)) (inR_nat _ (by omega))
  exact hx.trans (Poly1305Proofs.fxPolyStep_exact r h m hr hh hm)

/-- One extracted block step: its limbs are the natural limbs of a value congruent to `(h + m) * r` modulo
  `p = 2^130 - 5`, and they stay in the loop invariant, so the step can be iterated. -/
theorem extracted_block_step (r h m : Limbs5) (hr : ClampedR r) (hh : LoopInv h) (hm : BlockBound m) :
    ∃ L : Limbs5,
      mulredE r.h0 r.h1 r.h2 r.h3 r.h4 ((r.h1 * 5 : Nat) : Int) ((r.h2 * 5 : Nat) : Int) ((r.h3 * 5 : Nat) : Int)
        ((r.h4 * 5 : Nat) : Int) ((h.h0 + m.h0 : Nat) : Int) ((h.h1 + m.h1 : Nat) : Int) ((h.h2 + m.h2 : Nat) : Int)
        ((h.h3 + m.h3 : Nat) : Int) ((h.h4 + m.h4 : Nat) : Int) = toFx L ∧
      LoopInv L ∧ limbsVal L % P1305 = ((limbsVal h + limbsVal m) * limbsVal r) % P1305 :=
  ⟨polyStep r h m, mulred_exact r h m hr hh hm, Poly1305Proofs.polyStep_preserves_inv r h m hr hh hm,
    Poly1305Proofs.polyStep_mod_p r h m⟩

/-! ## Final freeze (`poly1305-freeze-limb`) -/

def freezeE (h0 h1 h2 h3 h4 : Int) : FxLimbs5 :=
  ⟨poly1305_freeze_limb_typed 0 h0 h1 h2 h3 h4, poly1305_freeze_limb_typed 1 h0 h1 h2 h3 h4,
   poly1305_freeze_limb_typed 2 h0 h1 h2 h3 h4, poly1305_freeze_limb_typed 3 h0 h1 h2 h3 h4,
   poly1305_freeze_limb_typed 4 h0 h1 h2 h3 h4⟩

theorem bB : ((B : Nat) : Int) = 67108864 := by decide
theorem inR_B : InR 67108864 := by unfold InR; omega
theorem inR_m1 : InR (-1) := by unfold InR; omega

theorem freezeE_fx (h : FxLimbs5) (h0 : InR h.h0) (h1 : InR h.h1) (h2 : InR h.h2) (h3 : InR h.h3)
    (h4 : InR h.h4) :
    freezeE h.h0 h.h1 h.h2 h.h3 h.h4 = fxSelectCanon (fxCarry2 h) := by
  unfold freezeE poly1305_freeze_limb_typed fxSelectCanon fxCarry2 Poly1305Proofs.fxCarry1
  simp only [add_br, sub_br, mul_br, shr26, and_br, or_br, xor_br, inR_add, inR_sub, inR_mul, inR_and,
    inR_shr26, inR5, inR_B, inR_m1, wv, h0, h1, h2, h3, h4, dite_true, dite_false, Int.reduceEq, mask26, bB]

/-- The extracted freeze returns the canonical limbs of `h mod (2^130 - 5)`, with no 61-bit wrap, on both
  accumulator domains of `Poly1305Proofs` (the loop's reachable domain and the standalone domain). -/
theorem freeze_exact (h : Limbs5) (hd : ReachableDomain h ∨ StandaloneDomain h) :
    freezeE h.h0 h.h1 h.h2 h.h3 h.h4 = toFx (selectCanonNat (carry2 h)) ∧
      AllLtB (selectCanonNat (carry2 h)) ∧ limbsVal (selectCanonNat (carry2 h)) = limbsVal h % P1305 ∧
      limbsVal (selectCanonNat (carry2 h)) < P1305 := by
  have hb : h.h0 < 2 * B ∧ h.h1 < 2 * B ∧ h.h2 < B ∧ h.h3 < B ∧ h.h4 < B := by
    rcases hd with ⟨a, b, c, d, e⟩ | ⟨a, b, c, d, e⟩ <;> unfold B at * <;> omega
  have hall : AllLtB (carry2 h) := by
    rcases hd with hr | hs
    · rw [Poly1305Proofs.carry2_eq_carry1_on_reachable h hr]
      exact Poly1305Proofs.carry1_canonical_on_reachable h hr
    · exact Poly1305Proofs.carry2_canonical_on_standalone h hs
  have hbB := hb
  unfold B at hbB
  have hx := freezeE_fx (toFx h) (inR_nat _ (by omega)) (inR_nat _ (by omega)) (inR_nat _ (by omega))
    (inR_nat _ (by omega)) (inR_nat _ (by omega))
  rw [Poly1305Proofs.fxCarry2_exact_on_bounds h hb.1 hb.2.1 hb.2.2.1 hb.2.2.2.1 hb.2.2.2.2,
    Poly1305Proofs.fxSelectCanon_exact _ hall] at hx
  have hs := Poly1305Proofs.selectCanonNat_spec _ hall
  refine ⟨hx, hs.1, ?_, hs.2.2⟩
  rw [hs.2.1, Poly1305Proofs.carry2_mod_p]

/-! ## Clamping (`poly1305-clamp-limb`) -/

/-- The five extracted clamped limbs of `r`, read from the little-endian key words at bytes 0, 3, 6, 9, 12. -/
def clampE (key : List Nat) : FxLimbs5 :=
  ⟨poly1305_clamp_limb_typed (u32At key 0) 0, poly1305_clamp_limb_typed (u32At key 3) 1,
   poly1305_clamp_limb_typed (u32At key 6) 2, poly1305_clamp_limb_typed (u32At key 9) 3,
   poly1305_clamp_limb_typed (u32At key 12) 4⟩

theorem clampE_fx (key : List Nat) (hv : ValidBytes16 key) : clampE key = fxClampRLimbs key := by
  have hu : ∀ off, off ≤ 12 → InR (u32At key off : Int) := fun off ho =>
    inR_nat _ (Nat.lt_trans (Poly1305Proofs.u32At_lt key off (hv _ (by omega)) (hv _ (by omega)) (hv _ (by omega))
      (hv _ (by omega))) (by decide))
  unfold clampE poly1305_clamp_limb_typed fxClampRLimbs
  simp only [and_br, shr2 _ (hu 3 (by decide)), shr4 _ (hu 6 (by decide)), shr6 _ (hu 9 (by decide)),
    shr8 _ (hu 12 (by decide)), wv, dite_true, dite_false, Int.reduceEq,
    CLAMP_R0, CLAMP_R1, CLAMP_R2, CLAMP_R3, CLAMP_R4, Int.reduceNatCast']

/-- RFC 8439 2.5: the extracted limbs are the clamped `r` (each limb within its mask, so `r < 2^124` and
  every later product stays below 2^58), their value is the 128-bit little-endian key with the RFC mask
  `0x0ffffffc0ffffffc0ffffffc0fffffff`, and no fixnum operation wraps. -/
theorem clamp_exact (key : List Nat) (hv : ValidBytes16 key) :
    clampE key = toFx (clampRLimbs key) ∧ ClampedR (clampRLimbs key) ∧
      limbsVal (clampRLimbs key) = le16Val key &&& CLAMP_MASK128 ∧
      limbsVal (clampRLimbs key) = le16Val (Poly1305Proofs.rfcClampBytes16 key) :=
  ⟨(clampE_fx key hv).trans (Poly1305Proofs.fxClampR_exact key hv), Poly1305Proofs.clampR_bounds key,
    Poly1305Proofs.clampR_eq_rfc_mask key hv, Poly1305Proofs.clampR_eq_rfc_bytes key hv⟩

/-- End to end over the extracted functions: limbs clamped from a key, one multiply-reduce step from the zero
  accumulator after any message block, and the freeze give the canonical `(m * r) mod p`. -/
theorem extracted_clamp_step_freeze (key : List Nat) (hv : ValidBytes16 key) (m : Limbs5) (hm : BlockBound m) :
    let r := clampRLimbs key
    let L := polyStep r ⟨0, 0, 0, 0, 0⟩ m
    clampE key = toFx r ∧
    mulredE r.h0 r.h1 r.h2 r.h3 r.h4 ((r.h1 * 5 : Nat) : Int) ((r.h2 * 5 : Nat) : Int) ((r.h3 * 5 : Nat) : Int)
      ((r.h4 * 5 : Nat) : Int) ((0 + m.h0 : Nat) : Int) ((0 + m.h1 : Nat) : Int) ((0 + m.h2 : Nat) : Int)
      ((0 + m.h3 : Nat) : Int) ((0 + m.h4 : Nat) : Int) = toFx L ∧
    freezeE L.h0 L.h1 L.h2 L.h3 L.h4 = toFx (selectCanonNat (carry2 L)) ∧
    limbsVal (selectCanonNat (carry2 L)) = (limbsVal m * limbsVal r) % P1305 := by
  intro r L
  have hr : ClampedR r := Poly1305Proofs.clampR_bounds key
  have h0 := Poly1305Proofs.zero_satisfies_loopInv
  have hL := Poly1305Proofs.polyStep_preserves_inv r ⟨0, 0, 0, 0, 0⟩ m hr h0 hm
  have hf := freeze_exact L (Or.inl (Poly1305Proofs.loopInv_implies_reachableDomain L hL))
  refine ⟨(clamp_exact key hv).1, mulred_exact r ⟨0, 0, 0, 0, 0⟩ m hr h0 hm, hf.1, ?_⟩
  rw [hf.2.2.1, Poly1305Proofs.polyStep_mod_p]
  simp [limbsVal]

#print axioms wrap_fx
#print axioms wrap_id
#print axioms inR_wrap
#print axioms inR_add
#print axioms inR_sub
#print axioms inR_mul
#print axioms inR_and
#print axioms inR_or
#print axioms inR_xor
#print axioms add_br
#print axioms sub_br
#print axioms mul_br
#print axioms and_br
#print axioms or_br
#print axioms xor_br
#print axioms shr_br
#print axioms shr26
#print axioms inR_shr26
#print axioms shr2
#print axioms shr4
#print axioms shr6
#print axioms shr8
#print axioms mask26
#print axioms inR5
#print axioms wv
#print axioms mulredE_fx
#print axioms inR_nat
#print axioms mulred_exact
#print axioms extracted_block_step
#print axioms bB
#print axioms inR_B
#print axioms inR_m1
#print axioms freezeE_fx
#print axioms freeze_exact
#print axioms clampE_fx
#print axioms clamp_exact
#print axioms extracted_clamp_step_freeze

end Poly1305ExtractedProof
