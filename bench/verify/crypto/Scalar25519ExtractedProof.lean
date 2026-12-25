-- @alien-proof: extracted
/-
  Scalar25519ExtractedProof: [Extracted Source Bridge] for the constant-time Ed25519 scalar arithmetic modulo
  `L = 2^252 + 27742317777372353535851937790883648493` of `lib/crypto_scalar25519.aln`.

  `Scalar25519Extracted` is NOT hand-written: `alien --expand-macros` followed by `alien-lean --roots
  cond-add-l,sub-l-borrow,muladd-inner` produces it byte for byte from the unchanged production module, and both
  `run_verify.aln --verify-acr-file` and `check-crypto-extraction.aln --check` regenerate it and reject any drift.
  The theorems are about the guarded, fuel-indexed `AVal` definitions the extractor emits, for EVERY `AValModel`
  interpretation, with the exact 61-bit fixnum semantics (`aFxWrap`) of each operation:

  1. Fixnum layer. On the stated limb ranges every extracted `fx+`, `fx-`, `fx*` is exact (`aFxWrap` is the
     identity), `fxshr x 21` is the floor carry `x / 2^21`, and `fxshr x 60` is the branch-free sign mask.
  2. `sub-l-borrow` (behind `ed-scalar-lt-l-ct`). On canonical radix-`2^21` limbs it computes the
     arithmetic-shift borrow chain of `s - L` (`Ed25519Proofs.borrow`), every intermediate borrow stays in
     `{-1, 0}`, and on the limbs of any `0 <= a < 2^256` the final borrow is negative exactly when `a < L`, so
     `s + L` is never accepted (Ed25519 malleability check).
  3. `cond-add-l` (the last stage of `reduce-limbs25`). It adds `L` exactly when limb 12 is negative, using the
     sign mask and `fxand` instead of a branch, and equals the reference step `Ed25519Proofs.scalarStep .addL`.
     On the stage contract (limbs `0..11` in `[0, 2^21)`, limb 12 in `{-1, 0}`, folded limbs zero) its result
     has value `v mod L` in the canonical range `[0, L)`.
  4. `muladd-inner` (behind `ed-scalar-muladd-ct`). On canonical 13-limb operands it returns exactly
     `base + sum_j k[j] * a[i - j]` for each of the 25 output limbs with every index in bounds, and the sum is
     below `2^46`, so no 61-bit fixnum can overflow.

  Scope: the carry and fold loops (`carry-floor-loop`, `carry-centered-loop`, `fold-one`), the byte loads and
  `pack-limbs13` update vectors with `put` at computed indices or build byte strings, which `alien-lean` rejects;
  their congruence modulo `L` is the hand model of `Ed25519Proofs` (`carryAt`, `foldAt`, `scalar_schedule_mod`).
  Factoring their arithmetic into typed helpers was measured to add secret-dependent call-boundary range guards
  (rejected by `tests/crypto/constant_time/ct_taint_test.aln`), so the production module is left unchanged. No claim is made
  about compiled machine code or timing.
-/

import Scalar25519Extracted
import Ed25519Proofs

namespace Scalar25519ExtractedProof

open AlienPrelude
open Scalar25519Extracted
open Ed25519Proofs (R L value unsignedL addLimbs borrow digits scalarLtL ed_scalar_lt_l_ct scalarStep)

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
variable [AValModel]

/-! ## Fixnum layer -/

/-- Comfortably inside the 61-bit fixnum range, so one more radix-`2^21` add cannot leave it. -/
def Small (x : Int) : Prop := -(2 ^ 59 : Int) ≤ x ∧ x < 2 ^ 59

theorem wrap_id (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) : aFxWrap x = x := by
  show (if x % 2305843009213693952 ≥ 1152921504606846976 then x % 2305843009213693952 - 2305843009213693952
    else x % 2305843009213693952) = x
  split <;> omega

theorem fix_of (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) : aIsFix x = true := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

theorem in61_of (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) : aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; omega

theorem fix_small (x : Int) (h : Small x) : aIsFix x = true := by
  unfold Small at h; exact fix_of x (by omega)

theorem add_exact (a b : Int) (h : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) (hb : -(2 ^ 60 : Int) ≤ b ∧ b < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ a + b ∧ a + b < 2 ^ 60) : aFxAddInt a b = a + b := by
  unfold aFxAddInt; rw [wrap_id a h, wrap_id b hb, wrap_id _ hs]

theorem sub_exact (a b : Int) (h : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) (hb : -(2 ^ 60 : Int) ≤ b ∧ b < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ a - b ∧ a - b < 2 ^ 60) : aFxSubInt a b = a - b := by
  unfold aFxSubInt; rw [wrap_id a h, wrap_id b hb, wrap_id _ hs]

theorem mul_exact (a b : Int) (h : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) (hb : -(2 ^ 60 : Int) ≤ b ∧ b < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ a * b ∧ a * b < 2 ^ 60) : aFxMulInt a b = a * b := by
  unfold aFxMulInt; rw [wrap_id a h, wrap_id b hb, wrap_id _ hs]

/-- `fxshr x 21` is the floor quotient by `R = 2^21` (the carry of a radix limb). -/
theorem shr21_exact (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) : aFxShrInt x 21 = x / R := by
  change aFxWrap (Int.fdiv (aFxWrap x) (2 ^ (aFxWrap 21 % 64).toNat)) = x / 2097152
  rw [wrap_id x h, show (aFxWrap 21 % 64).toNat = 21 by decide, Int.fdiv_eq_ediv_of_nonneg _ (by decide),
    wrap_id _ (by omega)]
  rfl

/-- `fxshr x 60` is the branch-free sign mask: `-1` for a negative fixnum, `0` otherwise. -/
theorem shr60_mask (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) :
    aFxShrInt x 60 = if x < 0 then -1 else 0 := by
  change aFxWrap (Int.fdiv (aFxWrap x) (2 ^ (aFxWrap 60 % 64).toNat)) = _
  rw [wrap_id x h, show (aFxWrap 60 % 64).toNat = 60 by decide, Int.fdiv_eq_ediv_of_nonneg _ (by decide),
    wrap_id _ (by omega)]
  split <;> omega

/-! ## Vector access in the extracted model -/

theorem at_i64 (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h : i < xs.length) :
    aAt (AVal.i64vec xs) (AVal.int i) = AVal.int (xs.getD i.toNat 0) := by
  have hn : i.toNat < xs.length := by omega
  simp only [aAt, aI64VecRef, show ¬ i < 0 by omega, ite_false, List.getElem?_eq_getElem hn,
    List.getD_eq_getElem?_getD, Option.getD_some]

theorem getD_mem (xs : List Int) (i : Nat) (h : i < xs.length) : xs.getD i 0 ∈ xs := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h, Option.getD_some]
  exact List.getElem_mem h

/-! ## `sub-l-borrow`: the constant-time `s < L` test -/

theorem borrow_range (ds : List Int) (b : Int) (hd : ∀ d ∈ ds, -R < d ∧ d < R) (hb : -1 ≤ b ∧ b ≤ 0) :
    -1 ≤ borrow ds b ∧ borrow ds b ≤ 0 := by
  induction ds generalizing b with
  | nil => exact hb
  | cons d ds ih =>
    have h := hd d (by simp)
    rw [borrow]
    apply ih _ (fun e he => hd e (by simp [he]))
    unfold R at *
    omega

/-- The `cond` table of `sub-l-borrow` selects limb `i` of `L` in unsigned radix `2^21`. -/
theorem l_limb (i : Int) (h0 : 0 ≤ i) (h : i < 13) :
    (if aTruth (aFxEq (AVal.int i) (AVal.int 0)) then AVal.int 1430509
      else if aTruth (aFxEq (AVal.int i) (AVal.int 1)) then AVal.int 1626855
      else if aTruth (aFxEq (AVal.int i) (AVal.int 2)) then AVal.int 1442968
      else if aTruth (aFxEq (AVal.int i) (AVal.int 3)) then AVal.int 997804
      else if aTruth (aFxEq (AVal.int i) (AVal.int 4)) then AVal.int 1960495
      else if aTruth (aFxEq (AVal.int i) (AVal.int 5)) then AVal.int 683900
      else if aTruth (aFxEq (AVal.int i) (AVal.int 12)) then AVal.int 1 else AVal.int 0) =
    AVal.int (unsignedL.getD i.toNat 0) := by
  have : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 ∨ i = 8 ∨ i = 9 ∨ i = 10 ∨
      i = 11 ∨ i = 12 := by omega
  rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

/-- The extracted fuel-indexed `sub-l-borrow` from limb `i` with incoming borrow `b` computes the
    arithmetic-shift borrow chain of `s - L` (`Ed25519Proofs.borrow`) on canonical radix-`2^21` limbs. -/
theorem sub_l_borrow_eq (xs : List Int) (hlen : xs.length = 13) (hx : ∀ x ∈ xs, 0 ≤ x ∧ x < R) :
    ∀ (n : Nat) (i : Int) (b : Int) (fuel : Nat), 0 ≤ i → i + n = 13 → n + 1 ≤ fuel → -1 ≤ b ∧ b ≤ 0 →
      crypto_scalar25519_sub_l_borrow fuel (AVal.i64vec xs) (AVal.int i) (AVal.int b) =
        AVal.int (borrow ((List.zipWith (· - ·) xs unsignedL).drop i.toNat) b) := by
  have hzl : (List.zipWith (· - ·) xs unsignedL).length = 13 := by
    rw [List.length_zipWith, hlen]; rfl
  have hzd : ∀ d ∈ List.zipWith (· - ·) xs unsignedL, -R < d ∧ d < R := by
    intro d hd
    rw [List.mem_iff_getElem] at hd
    obtain ⟨k, hk, rfl⟩ := hd
    rw [List.getElem_zipWith]
    have hk1 : k < xs.length := by omega
    have hk2 : k < unsignedL.length := by rw [hzl] at hk; exact hk
    have h1 := hx _ (List.getElem_mem hk1)
    have h2 : 0 ≤ unsignedL[k] ∧ unsignedL[k] < R := by
      have hu : ∀ u ∈ unsignedL, 0 ≤ u ∧ u < R := by decide
      exact hu _ (List.getElem_mem hk2)
    omega
  intro n
  induction n with
  | zero =>
    intro i b fuel h0 hi hf hb
    obtain ⟨f, rfl⟩ : ∃ f, fuel = f + 1 := ⟨fuel - 1, by omega⟩
    have hi13 : i = 13 := by omega
    subst hi13
    rw [crypto_scalar25519_sub_l_borrow]
    simp only [aGuardTy, aIsI64VecLen, hlen, decide_true, ite_true, aGuard, in61_of 13 (by decide),
      in61_of b (by omega), aRet61, aFxEq, fix_of 13 (by decide), Bool.and_self, aTruth_aBool, decide_true]
    rw [List.drop_eq_nil_of_le (by rw [hzl]; decide), borrow]
  | succ n ih =>
    intro i b fuel h0 hi hf hb
    obtain ⟨f, rfl⟩ : ∃ f, fuel = f + 1 := ⟨fuel - 1, by omega⟩
    have hil : i < 13 := by omega
    have hxi := hx _ (getD_mem xs i.toNat (by omega))
    have hui : 0 ≤ unsignedL.getD i.toNat 0 ∧ unsignedL.getD i.toNat 0 < R := by
      have hu : ∀ k : Nat, k < 13 → 0 ≤ unsignedL.getD k 0 ∧ unsignedL.getD k 0 < R := by decide
      exact hu _ (by omega)
    unfold R at hxi hui
    have hd : xs.getD i.toNat 0 - unsignedL.getD i.toNat 0 + b =
        (List.zipWith (· - ·) xs unsignedL)[i.toNat]'(by omega) + b := by
      rw [List.getElem_zipWith, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by omega),
        List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by rw [show unsignedL.length = 13 from rfl]; omega)]
      rfl
    have hrec := ih (i + 1) ((xs.getD i.toNat 0 - unsignedL.getD i.toNat 0 + b) / R) f (by omega) (by omega)
      (by omega) (by unfold R; omega)
    have hdrop := List.drop_eq_getElem_cons (l := List.zipWith (· - ·) xs unsignedL) (i := i.toNat)
      (by omega)
    have hbr := borrow_range ((List.zipWith (· - ·) xs unsignedL).drop i.toNat) b
      (fun d hd => hzd d (List.mem_of_mem_drop hd)) hb
    have e13 : aFxEq (AVal.int i) (AVal.int 13) = AVal.nil := by
      simp only [aFxEq, fix_of i (by omega), fix_of 13 (by decide), Bool.and_self, ite_true, aBool,
        show ¬ i = 13 by omega, decide_false, Bool.false_eq_true, ite_false]
    let x := xs.getD i.toNat 0
    let l := unsignedL.getD i.toNat 0
    have hsub : aFxSub (AVal.int x) (AVal.int l) = AVal.int (x - l) := by
      simp only [aFxSub, fix_of x (by omega), fix_of l (by omega), Bool.and_self, ite_true,
        sub_exact x l (by omega) (by omega) (by omega)]
    have hadd : aFxAdd (AVal.int (x - l)) (AVal.int b) = AVal.int (x - l + b) := by
      simp only [aFxAdd, fix_of (x - l) (by omega), fix_of b (by omega), Bool.and_self, ite_true,
        add_exact (x - l) b (by omega) (by omega) (by omega)]
    have hshr : aFxShr (AVal.int (x - l + b)) (AVal.int 21) = AVal.int ((x - l + b) / R) := by
      simp only [aFxShr, fix_of (x - l + b) (by omega), fix_of 21 (by decide), Bool.and_self, ite_true,
        shr21_exact (x - l + b) (by omega)]
    have hinc : aFxAdd (AVal.int i) (AVal.int 1) = AVal.int (i + 1) := by
      simp only [aFxAdd, fix_of i (by omega), fix_of 1 (by decide), Bool.and_self, ite_true,
        add_exact i 1 (by omega) (by decide) (by omega)]
    rw [crypto_scalar25519_sub_l_borrow]
    simp only [aGuardTy, aIsI64VecLen, hlen, decide_true, ite_true, aGuard, in61_of i (by omega),
      in61_of b (by omega), e13, show aTruth AVal.nil = false from rfl, Bool.false_eq_true, ite_false,
      l_limb i h0 hil,
      at_i64 xs i h0 (by omega)]
    rw [hsub, hadd, hshr, hinc, hrec, hdrop, borrow, ← hd,
      show (i + 1).toNat = i.toNat + 1 by omega]
    have hbr' := hbr
    rw [hdrop, borrow, ← hd] at hbr'
    rw [aRet61]
    split
    · rfl
    · rename_i hneg
      exact absurd (in61_of _ ⟨by omega, by omega⟩) hneg

theorem digits_range (n : Nat) (a : Int) : ∀ x ∈ digits n a, 0 ≤ x ∧ x < R := by
  induction n generalizing a with
  | zero => intro x hx; simp [digits] at hx
  | succ n ih =>
    intro x hx
    rw [digits, List.mem_cons] at hx
    rcases hx with rfl | hx
    · unfold R; omega
    · exact ih _ x hx

/-- Source-to-spec for the constant-time `s < L` test: on the radix-`2^21` limbs of any `0 <= a < 2^256`, the
    extracted `sub-l-borrow` (from limb 0, borrow 0, with the 14 steps the 13 limbs need) returns a final
    borrow that is negative exactly when `a < L`. -/
theorem extracted_scalar_lt_l (a : Int) (ha : 0 ≤ a) (hb : a < 2 ^ 256) :
    crypto_scalar25519_sub_l_borrow 14 (AVal.i64vec (digits 13 a)) (AVal.int 0) (AVal.int 0) =
      AVal.int (borrow (List.zipWith (· - ·) (digits 13 a) unsignedL) 0) ∧
    (borrow (List.zipWith (· - ·) (digits 13 a) unsignedL) 0 < 0 ↔ a < L) := by
  have h := sub_l_borrow_eq (digits 13 a) (Ed25519Proofs.digits_length 13 a) (digits_range 13 a) 13 0 0 14
    (by decide) (by decide) (by decide) (by decide)
  refine ⟨h, ?_⟩
  have hc := ed_scalar_lt_l_ct a ha hb
  unfold scalarLtL at hc
  rw [decide_eq_true_eq] at hc
  exact hc

/-- Signature malleability guard over the extracted test: `s + L` is never accepted as a canonical scalar. -/
theorem extracted_reject_s_plus_l (s : Int) (hs : 0 ≤ s) (hb : s + L < 2 ^ 256) :
    ¬ borrow (List.zipWith (· - ·) (digits 13 (s + L)) unsignedL) 0 < 0 := by
  have hL : 0 < L := by decide
  rw [(extracted_scalar_lt_l (s + L) (by omega) hb).2]
  omega

/-! ## `cond-add-l`: the branch-free final `+ L` correction -/

/-- The reference final correction step of `Ed25519Proofs` (`ScalarStep.addL`) on a limb list. -/
def condAddL (xs : List Int) : List Int := if xs.getD 12 0 < 0 then addLimbs xs unsignedL else xs

theorem condAddL_step (xs : List Int) : condAddL xs = scalarStep xs .addL := by
  unfold condAddL scalarStep
  rw [List.getD_eq_getElem?_getD]

/-- The extracted `cond-add-l` adds `L` to the 25-limb vector exactly when limb 12 is negative, computing the
    mask with an arithmetic shift and `fxand` instead of a branch; on fixnum-safe limbs it equals `condAddL`. -/
theorem extracted_cond_add_l (x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 x10 x11 x12 x13 x14 x15 x16 x17 x18 x19 x20 x21 x22
    x23 x24 : Int)
    (h0 : Small x0) (h1 : Small x1) (h2 : Small x2) (h3 : Small x3) (h4 : Small x4) (h5 : Small x5)
    (h12 : Small x12) :
    crypto_scalar25519_cond_add_l (AVal.i64vec [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12, x13,
      x14, x15, x16, x17, x18, x19, x20, x21, x22, x23, x24]) =
    AVal.i64vec (condAddL [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12, x13, x14, x15, x16, x17, x18,
      x19, x20, x21, x22, x23, x24]) := by
  have hs (x c : Int) (hx : Small x) (hc : 0 ≤ c ∧ c < 2 ^ 21) : aFxAddInt x c = x + c := by
    unfold Small at hx; exact add_exact x c (by omega) (by omega) (by omega)
  have hm := shr60_mask x12 (by unfold Small at h12; omega)
  unfold condAddL
  by_cases hn : x12 < 0
  · simp only [hn, ↓reduceIte] at hm
    simp [crypto_scalar25519_cond_add_l, -aFxAddInt, -aFxAndInt, -aFxShrInt, -aIsFix, fix_small _ h12,
      fix_small _ h0, fix_small _ h1, fix_small _ h2, fix_small _ h3, fix_small _ h4, fix_small _ h5, hm, hn,
      fix_of 60 (by decide), fix_of (-1) (by decide), fix_of 1430509 (by decide), fix_of 1626855 (by decide),
      fix_of 1442968 (by decide), fix_of 997804 (by decide), fix_of 1960495 (by decide),
      fix_of 683900 (by decide), fix_of 1 (by decide),
      show aFxAndInt (-1) 1430509 = 1430509 by decide, show aFxAndInt (-1) 1626855 = 1626855 by decide,
      show aFxAndInt (-1) 1442968 = 1442968 by decide, show aFxAndInt (-1) 997804 = 997804 by decide,
      show aFxAndInt (-1) 1960495 = 1960495 by decide, show aFxAndInt (-1) 683900 = 683900 by decide,
      show aFxAndInt (-1) 1 = 1 by decide, addLimbs, unsignedL]
    exact ⟨hs _ _ h0 (by decide), hs _ _ h1 (by decide), hs _ _ h2 (by decide), hs _ _ h3 (by decide),
      hs _ _ h4 (by decide), hs _ _ h5 (by decide), hs _ _ h12 (by decide)⟩
  · simp only [hn, ↓reduceIte] at hm
    simp [crypto_scalar25519_cond_add_l, -aFxAddInt, -aFxAndInt, -aFxShrInt, -aIsFix, fix_small _ h12,
      fix_small _ h0, fix_small _ h1, fix_small _ h2, fix_small _ h3, fix_small _ h4, fix_small _ h5, hm, hn,
      fix_of 60 (by decide), fix_of 0 (by decide), fix_of 1430509 (by decide), fix_of 1626855 (by decide),
      fix_of 1442968 (by decide), fix_of 997804 (by decide), fix_of 1960495 (by decide),
      fix_of 683900 (by decide), fix_of 1 (by decide),
      show aFxAndInt 0 1430509 = 0 by decide, show aFxAndInt 0 1626855 = 0 by decide,
      show aFxAndInt 0 1442968 = 0 by decide, show aFxAndInt 0 997804 = 0 by decide,
      show aFxAndInt 0 1960495 = 0 by decide, show aFxAndInt 0 683900 = 0 by decide,
      show aFxAndInt 0 1 = 0 by decide]
    have hz (x : Int) (hx : Small x) : aFxAddInt x 0 = x := by rw [hs x 0 hx (by decide), Int.add_zero]
    exact ⟨hz _ h0, hz _ h1, hz _ h2, hz _ h3, hz _ h4, hz _ h5, hz _ h12⟩

/-- Canonical output of the final correction: after the carries leave limbs `0..11` in `[0, 2^21)`, limb 12 in
    `{-1, 0}` and the folded limbs `13..24` zero, the extracted `cond-add-l` returns limbs whose radix-`2^21`
    value is the canonical representative `value v mod L`, inside `[0, L)`. -/
theorem extracted_cond_add_l_canonical (l0 l1 l2 l3 l4 l5 l6 l7 l8 l9 l10 l11 top : Int)
    (hl : ∀ x ∈ [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11], 0 ≤ x ∧ x < R) (ht : top = -1 ∨ top = 0) :
    crypto_scalar25519_cond_add_l (AVal.i64vec [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) =
      AVal.i64vec (condAddL [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0]) ∧
    value (condAddL [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) =
      value [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] % L ∧
    0 ≤ value (condAddL [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0]) ∧
    value (condAddL [l0, l1, l2, l3, l4, l5, l6, l7, l8, l9, l10, l11, top, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) <
      L := by
  simp only [List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq] at hl
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11⟩ := hl
  unfold R at *
  have sm (x : Int) (h : 0 ≤ x ∧ x < 2097152) : Small x := by unfold Small; omega
  refine ⟨extracted_cond_add_l _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (sm _ b0) (sm _ b1) (sm _ b2)
    (sm _ b3) (sm _ b4) (sm _ b5) (by unfold Small; omega), ?_⟩
  unfold condAddL
  rcases ht with rfl | rfl
  · simp only [List.getD_cons_succ, List.getD_cons_zero, show (-1 : Int) < 0 by decide, ↓reduceIte, addLimbs,
      unsignedL, value, R, L]
    omega
  · simp only [List.getD_cons_succ, List.getD_cons_zero, show ¬ (0 : Int) < 0 by decide, ↓reduceIte, value, R, L]
    omega

/-! ## `muladd-inner`: one schoolbook diagonal of `r + k * a` -/

/-- `diag k a i j n = sum_{t < n} k[j + t] * a[i - j - t]`, the diagonal that `muladd-inner` accumulates. -/
def diag (k a : List Int) (i : Int) : Int → Nat → Int
  | _, 0 => 0
  | j, n + 1 => k.getD j.toNat 0 * a.getD (i - j).toNat 0 + diag k a i (j + 1) n

theorem diag_range (k a : List Int) (hk : ∀ x ∈ k, 0 ≤ x ∧ x < R) (ha : ∀ x ∈ a, 0 ≤ x ∧ x < R) (i : Int) :
    ∀ (n : Nat) (j : Int), 0 ≤ diag k a i j n ∧ diag k a i j n ≤ n * (R * R) := by
  have hg (xs : List Int) (hx : ∀ x ∈ xs, 0 ≤ x ∧ x < R) (t : Nat) : 0 ≤ xs.getD t 0 ∧ xs.getD t 0 < R := by
    by_cases ht : t < xs.length
    · exact hx _ (getD_mem xs t ht)
    · rw [List.getD_eq_getElem?_getD, List.getElem?_eq_none (by omega)]; unfold R; decide
  intro n
  induction n with
  | zero => intro j; simp [diag]
  | succ n ih =>
    intro j
    have h1 := hg k hk j.toNat
    have h2 := hg a ha (i - j).toNat
    have hp : k.getD j.toNat 0 * a.getD (i - j).toNat 0 ≤ R * R :=
      Int.mul_le_mul (Int.le_of_lt h1.2) (Int.le_of_lt h2.2) h2.1 (by unfold R; decide)
    have hq : 0 ≤ k.getD j.toNat 0 * a.getD (i - j).toNat 0 := Int.mul_nonneg h1.1 h2.1
    have := ih (j + 1)
    rw [diag, Int.natCast_succ, Int.add_mul, Int.one_mul]
    omega

/-- The extracted fuel-indexed `muladd-inner` accumulates the exact diagonal sum `acc + diag` on canonical
    13-limb operands: every index stays inside both vectors and no partial sum leaves the fixnum range. -/
theorem muladd_inner_eq (ks as : List Int) (hlk : ks.length = 13) (hla : as.length = 13)
    (hk : ∀ x ∈ ks, 0 ≤ x ∧ x < R) (ha : ∀ x ∈ as, 0 ≤ x ∧ x < R) (i hi : Int)
    (hi0 : 0 ≤ i ∧ i ≤ 24) (hh : hi ≤ 12 ∧ hi ≤ i) :
    ∀ (n : Nat) (j acc : Int) (fuel : Nat), 0 ≤ j → j + n = hi + 1 → i - j ≤ 12 → n + 1 ≤ fuel →
      0 ≤ acc → acc + n * (R * R) < 2 ^ 60 →
      crypto_scalar25519_muladd_inner fuel (AVal.i64vec ks) (AVal.i64vec as) (AVal.int i) (AVal.int j)
        (AVal.int hi) (AVal.int acc) = AVal.int (acc + diag ks as i j n) := by
  intro n
  induction n with
  | zero =>
    intro j acc fuel hj hjn _ hf ha0 hab
    obtain ⟨f, rfl⟩ : ∃ f, fuel = f + 1 := ⟨fuel - 1, by omega⟩
    rw [crypto_scalar25519_muladd_inner]
    simp only [aGuardTy, aIsI64VecLen, hlk, hla, decide_true, ite_true, aGuard, in61_of i (by omega),
      in61_of j (by omega), in61_of hi (by omega), in61_of acc (by unfold R at hab; omega), aFxGt,
      fix_of j (by omega), fix_of hi (by omega), Bool.and_self, aTruth_aBool,
      show j > hi by omega, decide_true, diag, Int.add_zero, aRet61]
  | succ n ih =>
    intro j acc fuel hj hjn hij hf ha0 hab
    obtain ⟨f, rfl⟩ : ∃ f, fuel = f + 1 := ⟨fuel - 1, by omega⟩
    have hgk := hk _ (getD_mem ks j.toNat (by omega))
    have hga := ha _ (getD_mem as (i - j).toNat (by omega))
    let p := ks.getD j.toNat 0 * as.getD (i - j).toNat 0
    have hp : p ≤ R * R := Int.mul_le_mul (Int.le_of_lt hgk.2) (Int.le_of_lt hga.2) hga.1 (by unfold R; decide)
    have hq : 0 ≤ p := Int.mul_nonneg hgk.1 hga.1
    have hab' : acc + p + n * (R * R) < 2 ^ 60 := by
      rw [Int.natCast_succ, Int.add_mul, Int.one_mul] at hab; omega
    unfold R at hgk hga hp hab'
    have hsub : aFxSub (AVal.int i) (AVal.int j) = AVal.int (i - j) := by
      simp only [aFxSub, fix_of i (by omega), fix_of j (by omega), Bool.and_self, ite_true,
        sub_exact i j (by omega) (by omega) (by omega)]
    have hmul : aFxMul (AVal.int (ks.getD j.toNat 0)) (AVal.int (as.getD (i - j).toNat 0)) = AVal.int p := by
      simp only [aFxMul, fix_of _ (by omega : -(2 ^ 60 : Int) ≤ ks.getD j.toNat 0 ∧ ks.getD j.toNat 0 < 2 ^ 60),
        fix_of _ (by omega : -(2 ^ 60 : Int) ≤ as.getD (i - j).toNat 0 ∧ as.getD (i - j).toNat 0 < 2 ^ 60),
        Bool.and_self, ite_true]
      rw [mul_exact _ _ (by omega) (by omega) (by omega)]
    have hadd : aFxAdd (AVal.int acc) (AVal.int p) = AVal.int (acc + p) := by
      simp only [aFxAdd, fix_of acc (by omega), fix_of p (by omega), Bool.and_self, ite_true,
        add_exact acc p (by omega) (by omega) (by omega)]
    have hinc : aFxAdd (AVal.int j) (AVal.int 1) = AVal.int (j + 1) := by
      simp only [aFxAdd, fix_of j (by omega), fix_of 1 (by decide), Bool.and_self, ite_true,
        add_exact j 1 (by omega) (by decide) (by omega)]
    have hrec := ih (j + 1) (acc + p) f (by omega) (by omega) (by omega) (by omega) (by omega)
      (by unfold R; omega)
    have hd := diag_range ks as hk ha i n (j + 1)
    rw [crypto_scalar25519_muladd_inner]
    simp only [aGuardTy, aIsI64VecLen, hlk, hla, decide_true, ite_true, aGuard, in61_of i (by omega),
      in61_of j (by omega), in61_of hi (by omega), in61_of acc (by omega), aFxGt,
      fix_of j (by omega), fix_of hi (by omega), Bool.and_self, aTruth_aBool,
      show ¬ j > hi by omega, decide_false, Bool.false_eq_true, ite_false]
    rw [hsub, at_i64 ks j hj (by omega), at_i64 as (i - j) (by omega) (by omega), hmul, hadd, hinc, hrec, diag]
    unfold R at hd
    rw [aRet61]
    split
    · congr 1; omega
    · rename_i hneg
      exact absurd (in61_of _ ⟨by omega, by omega⟩) hneg

/-- Output limb `i` of `muladd-outer` (`lo = max 0 (i - 12)`, `hi = min i 12`, base limb `< 2^21`): the
    extracted `muladd-inner` returns `base + diag`, which stays below `2^46` (the module's stated bound). -/
theorem extracted_muladd_coeff (ks as : List Int) (hlk : ks.length = 13) (hla : as.length = 13)
    (hk : ∀ x ∈ ks, 0 ≤ x ∧ x < R) (ha : ∀ x ∈ as, 0 ≤ x ∧ x < R) (i base : Int)
    (hi : 0 ≤ i ∧ i ≤ 24) (hb : 0 ≤ base ∧ base < R) :
    crypto_scalar25519_muladd_inner 14 (AVal.i64vec ks) (AVal.i64vec as) (AVal.int i)
        (AVal.int (max 0 (i - 12))) (AVal.int (min i 12)) (AVal.int base) =
      AVal.int (base + diag ks as i (max 0 (i - 12)) (min i 12 - max 0 (i - 12) + 1).toNat) ∧
    0 ≤ base + diag ks as i (max 0 (i - 12)) (min i 12 - max 0 (i - 12) + 1).toNat ∧
    base + diag ks as i (max 0 (i - 12)) (min i 12 - max 0 (i - 12) + 1).toNat < 2 ^ 46 := by
  have hn : (min i 12 - max 0 (i - 12) + 1).toNat ≤ 13 := by omega
  have hd := diag_range ks as hk ha i (min i 12 - max 0 (i - 12) + 1).toNat (max 0 (i - 12))
  have hn' : ((min i 12 - max 0 (i - 12) + 1).toNat : Int) ≤ 13 := by omega
  have hm : ((min i 12 - max 0 (i - 12) + 1).toNat : Int) * (R * R) ≤ 13 * (R * R) :=
    Int.mul_le_mul_of_nonneg_right hn' (by unfold R; decide)
  unfold R at hb hd hm
  refine ⟨muladd_inner_eq ks as hlk hla hk ha i (min i 12) hi (by omega) _ _ base 14 (by omega) (by omega)
    (by omega) (by omega) hb.1 (by unfold R; omega), by omega, by omega⟩

#print axioms wrap_id
#print axioms fix_of
#print axioms in61_of
#print axioms fix_small
#print axioms add_exact
#print axioms sub_exact
#print axioms mul_exact
#print axioms shr21_exact
#print axioms shr60_mask
#print axioms at_i64
#print axioms getD_mem
#print axioms borrow_range
#print axioms l_limb
#print axioms sub_l_borrow_eq
#print axioms digits_range
#print axioms extracted_scalar_lt_l
#print axioms extracted_reject_s_plus_l
#print axioms condAddL_step
#print axioms extracted_cond_add_l
#print axioms extracted_cond_add_l_canonical
#print axioms diag_range
#print axioms muladd_inner_eq
#print axioms extracted_muladd_coeff

end Scalar25519ExtractedProof
