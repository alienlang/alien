/-
  Field25519ExtractedProof: [Extracted Source Bridge] for the GF(2^255 - 19) arithmetic of
  `lib/exp/crypto_field25519.aln`.

  `Field25519Extracted` is NOT hand-written: `run_verify.aln --crypto-extract` (make crypto-extract) produces it with
  `alien --expand-macros` and `alien-lean --roots fp-add,fp-sub,fp-mul,fp-square,fp-a24,fp-select,fp-chain250,fp-inv,
  ct-eq-mask`, and `--verify-acr-file` regenerates it and rejects any byte of drift before Lean runs. The theorems
  below are about those extracted `AVal` definitions, for EVERY `AValModel` interpretation (no model is chosen):

  1. Fixnum layer. Each extracted 61-bit operation (`aFxAdd`, `aFxSub`, `aFxMul`, `aFxAnd`, `aFxXor`, `aFxShr`,
     `aFxShl`, `aFxMulHi`) on fixnum operands returns `.int` of the hand model's operation from
     `Field25519Proofs` (`fxAdd`, ..., `fxMulHi`), so no extracted guard, trap or wrap is silently dropped.
  2. Line-for-line bridges. The extracted `fp-add`, `fp-sub`, `fp-mul`, `fp-square`, `fp-a24` (the `fp-carry`,
     `fp-binop` and `fp-wide` macro expansions with all 25 / 15 / 5 split products), `fp-select` and
     `ct-eq-mask` equal the hand fixnum models `fxFpAdd`, `fxFpSub`, `fxFpWide`, `fxFpSelect`, `ctEqMask` on
     fixnum limbs, and the fuel-indexed `fp-squares`, `fp-chain250` and `fp-inv` equal `squaresG`, `chain250G`
     and `invG` once the fuel covers the 100-step chain.
  3. Source-to-spec. Composed with `Field25519Proofs`, on `BoundedField` inputs the extracted functions return
     `BoundedField` limbs congruent to `a + b`, `a + 2p - b`, `a * b`, `a * a`, `121665 * a` and `z^(p - 2)`
     modulo `p = 2^255 - 19`, `fp-select` selects without a branch, and `ct-eq-mask` is the exact equality mask.

  Scope: the byte encodings (`fp-load`, `fp-to-bytes`) and the comb table are not part of this slice.
-/

import Field25519Extracted
import Field25519Proofs

namespace Field25519ExtractedProof

open Field25519Extracted
open Field25519Proofs (FieldI fxWrap fxAdd fxSub fxMul fxMulHi fxShr fxShl fxAnd fxOr fxXor toU fromU fxCarry fxFpAdd
  fxFpSub fxFpWide fxWideLo fxWideHi fxSumL fxSumFrom termIdx skipTerm fxTermX fxTermY fxLimb pairIdx WideMode fpMask
  fxFpSelect ctEqMask Field51 BoundedField fieldVal P25519 R fp_add fp_sub fp_mul fp_square fp_a24 fp_select fp_inv
  fp_chain250 squaresG chain250G invG fxFpAdd_exact fxFpSub_exact fxFpMul_exact fxFpSquare_exact fxFpA24_exact
  fxFpSelect_exact fp_add_bounded fp_sub_bounded fp_mul_bounded fp_square_bounded fp_a24_bounded fp_add_val
  fp_sub_val fp_mul_val fp_square_val fp_a24_val fp_inv_val fp_chain250_val Rep ct_eq_mask_spec)

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
variable [AValModel]

/-! ## Fixnum operations of the extracted prelude agree with the hand model -/

theorem wrap_eq (n : Int) : aFxWrap n = fxWrap n := by
  show (if n % 2305843009213693952 ≥ 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952
    else n % 2305843009213693952) = (n + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
  split <;> omega

theorem fix_iff (x : Int) : aIsFix x = true ↔ -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60 := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

theorem wrap_fix (x : Int) (h : aIsFix x = true) : aFxWrap x = x := by
  rw [wrap_eq]; rw [fix_iff] at h; unfold fxWrap; omega

theorem fix_fxWrap (x : Int) : aIsFix (fxWrap x) = true := by
  rw [fix_iff]; unfold fxWrap; omega

theorem fix_fxAdd (x y : Int) : aIsFix (fxAdd x y) = true := fix_fxWrap _
theorem fix_fxSub (x y : Int) : aIsFix (fxSub x y) = true := fix_fxWrap _
theorem fix_fxMul (x y : Int) : aIsFix (fxMul x y) = true := fix_fxWrap _
theorem fix_fxAnd (x y : Int) : aIsFix (fxAnd x y) = true := fix_fxWrap _
theorem fix_fxXor (x y : Int) : aIsFix (fxXor x y) = true := fix_fxWrap _
theorem fix_fxShl (x : Int) (n : Nat) : aIsFix (fxShl x n) = true := fix_fxWrap _
theorem fix_fxMulHi (x y : Int) : aIsFix (fxMulHi x y) = true := fix_fxWrap _
theorem fix_fxShr8 (x : Int) (h : aIsFix x = true) : aIsFix (fxShr x 8) = true := by
  rw [fix_iff] at *; unfold fxShr; omega
theorem fix_fxShr51 (x : Int) (h : aIsFix x = true) : aIsFix (fxShr x 51) = true := by
  rw [fix_iff] at *; unfold fxShr; omega

theorem andInt_eq (a b : Int) : aFxAndInt a b = fxAnd a b := by
  simp only [aFxAndInt, wrap_eq, fxAnd, fromU, toU, aFxModVal]; rfl

theorem xorInt_eq (a b : Int) : aFxXorInt a b = fxXor a b := by
  simp only [aFxXorInt, wrap_eq, fxXor, fromU, toU, aFxModVal]; rfl

theorem subInt_eq (a b : Int) : aFxSubInt a b = fxSub a b := by
  simp only [aFxSubInt, wrap_eq, fxSub]; unfold fxWrap; omega

theorem aFxXor_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxXor (.int x) (.int y) = .int (fxXor x y) := by
  simp only [aFxXor, hx, hy, Bool.and_self, ite_true, xorInt_eq]

theorem aFxMulHi_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxMulHi (.int x) (.int y) = .int (fxMulHi x y) := by
  simp only [aFxMulHi, hx, hy, Bool.and_self, ite_true, aFxMulHiInt, wrap_fix x hx, wrap_fix y hy, wrap_eq,
    fxMulHi, aFxHalf, Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0 : Int) ≤ 1152921504606846976)]
  rfl

theorem shlInt9 (x : Int) : aFxShlInt x 9 = fxShl x 9 := by
  have he : (Int.emod (aFxWrap 9) 64).toNat = 9 := by decide
  have h0 : 0 ≤ Int.emod x 2305843009213693952 := Int.emod_nonneg _ (by decide)
  have hc : (Int.ofNat ((Int.emod x 2305843009213693952).toNat <<< 9) : Int)
      = Int.emod x 2305843009213693952 * 512 := by
    rw [Nat.shiftLeft_eq, Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg h0]; rfl
  unfold aFxShlInt
  simp only [he, aFxModVal]
  rw [hc, wrap_eq]
  show (Int.emod x 2305843009213693952 * 512 + 2 ^ 60) % 2 ^ 61 - 2 ^ 60 = (x * 2 ^ 9 + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
  have : Int.emod x 2305843009213693952 = x % 2305843009213693952 := rfl
  rw [this]; omega

theorem aFxShl_fix9 (x : Int) (hx : aIsFix x = true) :
    aFxShl (.int x) (.int 9) = .int (fxShl x 9) := by
  have h9 : aIsFix 9 = true := by decide
  simp only [aFxShl, hx, h9, Bool.and_self, ite_true, shlInt9]

theorem aFxShr_fix8 (x : Int) (hx : aIsFix x = true) :
    aFxShr (.int x) (.int 8) = .int (fxShr x 8) := by
  have h8 : aIsFix 8 = true := by decide
  simp only [aFxShr, hx, h8, Bool.and_self, ite_true, aFxShrInt, wrap_fix x hx, wrap_fix 8 h8, fxShr]
  rw [fix_iff] at hx
  rw [Int.fdiv_eq_ediv_of_nonneg _ (by decide), wrap_eq]
  have he : (Int.emod 8 64).toNat = 8 := by decide
  rw [he]; congr 1; unfold fxWrap; omega

theorem aFxAdd_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxAdd (.int x) (.int y) = .int (fxAdd x y) := by
  simp only [aFxAdd, hx, hy, Bool.and_self, ite_true, aFxAddInt, wrap_fix x hx, wrap_fix y hy, wrap_eq, fxAdd]

theorem aFxSub_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxSub (.int x) (.int y) = .int (fxSub x y) := by
  simp only [aFxSub, hx, hy, Bool.and_self, ite_true, aFxSubInt, wrap_fix x hx, wrap_fix y hy, wrap_eq, fxSub]

theorem aFxMul_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxMul (.int x) (.int y) = .int (fxMul x y) := by
  simp only [aFxMul, hx, hy, Bool.and_self, ite_true, aFxMulInt, wrap_fix x hx, wrap_fix y hy, wrap_eq, fxMul]

theorem aFxAnd_fix (x y : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) :
    aFxAnd (.int x) (.int y) = .int (fxAnd x y) := by
  simp only [aFxAnd, hx, hy, Bool.and_self, ite_true, andInt_eq]

theorem aFxShr_fix51 (x : Int) (hx : aIsFix x = true) :
    aFxShr (.int x) (.int 51) = .int (fxShr x 51) := by
  have h51 : aIsFix 51 = true := by decide
  simp only [aFxShr, hx, h51, Bool.and_self, ite_true, aFxShrInt, wrap_fix x hx, wrap_fix 51 h51, fxShr]
  rw [fix_iff] at hx
  rw [Int.fdiv_eq_ediv_of_nonneg _ (by decide), wrap_eq]
  have he : (Int.emod 51 64).toNat = 51 := by decide
  rw [he]; congr 1; unfold fxWrap; omega

theorem fix_0 : aIsFix 0 = true := by decide
theorem fix_1 : aIsFix 1 = true := by decide
theorem fix_2 : aIsFix 2 = true := by decide
theorem fix_511 : aIsFix 511 = true := by decide
theorem fix_121665 : aIsFix 121665 = true := by decide
theorem fix_19 : aIsFix 19 = true := by decide
theorem fix_m51 : aIsFix 2251799813685247 = true := by decide
theorem fix_b0 : aIsFix 4503599627370458 = true := by decide
theorem fix_b1 : aIsFix 4503599627370494 = true := by decide

/-! ## Struct encoding -/

abbrev fieldTag : String := "__struct_exp.crypto_field25519/field"

def mkF (a : FieldI) : AVal := AVal.rawStruct 0 fieldTag [.int a.v0, .int a.v1, .int a.v2, .int a.v3, .int a.v4]

def FixField (a : FieldI) : Prop :=
  aIsFix a.v0 = true ∧ aIsFix a.v1 = true ∧ aIsFix a.v2 = true ∧ aIsFix a.v3 = true ∧ aIsFix a.v4 = true

theorem guard_mkF (a : FieldI) (x : AVal) : aGuardTy (aIsRawStruct 0 fieldTag 5 (mkF a)) (mkF a) x = x := by
  simp [mkF, aGuardTy, aIsRawStruct]

theorem v0_mkF (a : FieldI) : exp_crypto_field25519_field_v0 (mkF a) = .int a.v0 := by
  simp [exp_crypto_field25519_field_v0, mkF, aGuardTy, aIsRawStruct, aVecRef, aVecRaw]
theorem v1_mkF (a : FieldI) : exp_crypto_field25519_field_v1 (mkF a) = .int a.v1 := by
  simp [exp_crypto_field25519_field_v1, mkF, aGuardTy, aIsRawStruct, aVecRef, aVecRaw]
theorem v2_mkF (a : FieldI) : exp_crypto_field25519_field_v2 (mkF a) = .int a.v2 := by
  simp [exp_crypto_field25519_field_v2, mkF, aGuardTy, aIsRawStruct, aVecRef, aVecRaw]
theorem v3_mkF (a : FieldI) : exp_crypto_field25519_field_v3 (mkF a) = .int a.v3 := by
  simp [exp_crypto_field25519_field_v3, mkF, aGuardTy, aIsRawStruct, aVecRef, aVecRaw]
theorem v4_mkF (a : FieldI) : exp_crypto_field25519_field_v4 (mkF a) = .int a.v4 := by
  simp [exp_crypto_field25519_field_v4, mkF, aGuardTy, aIsRawStruct, aVecRef, aVecRaw]

theorem in64_of_fix (x : Int) (h : aIsFix x = true) : aIn64 (.int x) = true := by
  rw [fix_iff] at h; simp only [aIn64, decide_eq_true_eq]; omega

theorem make_field_fix (x0 x1 x2 x3 x4 : Int) (h0 : aIsFix x0 = true) (h1 : aIsFix x1 = true)
    (h2 : aIsFix x2 = true) (h3 : aIsFix x3 = true) (h4 : aIsFix x4 = true) :
    exp_crypto_field25519_make_field (.int x0) (.int x1) (.int x2) (.int x3) (.int x4) = mkF ⟨x0, x1, x2, x3, x4⟩ := by
  simp only [exp_crypto_field25519_make_field, in64_of_fix _ h0, in64_of_fix _ h1, in64_of_fix _ h2,
    in64_of_fix _ h3, in64_of_fix _ h4, aGuard, ite_true, mkF]

theorem in61_of_fix (x : Int) (h : aIsFix x = true) : aIn61 (.int x) = true := by
  rw [fix_iff] at h; simp only [aIn61, decide_eq_true_eq]; omega

theorem fp_add_bridge (a b : FieldI) (ha : FixField a) (hb : FixField b) :
    exp_crypto_field25519_fp_add (mkF a) (mkF b) = mkF (fxFpAdd a b) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp (disch := simp only [fix_fxAdd, fix_fxSub, fix_fxMul, fix_fxAnd, fix_fxXor, fix_fxShl, fix_fxMulHi,
      fix_fxShr51, fix_fxShr8, fix_0, fix_1, fix_2, fix_19, fix_511, fix_121665, fix_m51, fix_b0, fix_b1, *]) only
    [exp_crypto_field25519_fp_add, exp_crypto_field25519_fp_sub, exp_crypto_field25519_fp_mul,
     exp_crypto_field25519_fp_square, exp_crypto_field25519_fp_a24, guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF,
     v4_mkF, aFxAdd_fix, aFxSub_fix, aFxMul_fix, aFxAnd_fix, aFxXor_fix, aFxMulHi_fix, aFxShr_fix51, aFxShr_fix8,
     aFxShl_fix9, make_field_fix]
  simp only [fxFpAdd, fxCarry]

theorem fp_sub_bridge (a b : FieldI) (ha : FixField a) (hb : FixField b) :
    exp_crypto_field25519_fp_sub (mkF a) (mkF b) = mkF (fxFpSub a b) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp (disch := simp only [fix_fxAdd, fix_fxSub, fix_fxMul, fix_fxAnd, fix_fxXor, fix_fxShl, fix_fxMulHi,
      fix_fxShr51, fix_fxShr8, fix_0, fix_1, fix_2, fix_19, fix_511, fix_121665, fix_m51, fix_b0, fix_b1, *]) only
    [exp_crypto_field25519_fp_add, exp_crypto_field25519_fp_sub, exp_crypto_field25519_fp_mul,
     exp_crypto_field25519_fp_square, exp_crypto_field25519_fp_a24, guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF,
     v4_mkF, aFxAdd_fix, aFxSub_fix, aFxMul_fix, aFxAnd_fix, aFxXor_fix, aFxMulHi_fix, aFxShr_fix51, aFxShr_fix8,
     aFxShl_fix9, make_field_fix]
  simp only [fxFpSub, fxCarry]

theorem fp_mul_bridge (a b : FieldI) (ha : FixField a) (hb : FixField b) :
    exp_crypto_field25519_fp_mul (mkF a) (mkF b) = mkF (fxFpWide .mul a b) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp (disch := simp only [fix_fxAdd, fix_fxSub, fix_fxMul, fix_fxAnd, fix_fxXor, fix_fxShl, fix_fxMulHi,
      fix_fxShr51, fix_fxShr8, fix_0, fix_1, fix_2, fix_19, fix_511, fix_121665, fix_m51, fix_b0, fix_b1, *]) only
    [exp_crypto_field25519_fp_add, exp_crypto_field25519_fp_sub, exp_crypto_field25519_fp_mul,
     exp_crypto_field25519_fp_square, exp_crypto_field25519_fp_a24, guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF,
     v4_mkF, aFxAdd_fix, aFxSub_fix, aFxMul_fix, aFxAnd_fix, aFxXor_fix, aFxMulHi_fix, aFxShr_fix51, aFxShr_fix8,
     aFxShl_fix9, make_field_fix]
  rfl

theorem fp_square_bridge (a : FieldI) (ha : FixField a) :
    exp_crypto_field25519_fp_square (mkF a) = mkF (fxFpWide .sq a a) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  simp (disch := simp only [fix_fxAdd, fix_fxSub, fix_fxMul, fix_fxAnd, fix_fxXor, fix_fxShl, fix_fxMulHi,
      fix_fxShr51, fix_fxShr8, fix_0, fix_1, fix_2, fix_19, fix_511, fix_121665, fix_m51, fix_b0, fix_b1, *]) only
    [exp_crypto_field25519_fp_add, exp_crypto_field25519_fp_sub, exp_crypto_field25519_fp_mul,
     exp_crypto_field25519_fp_square, exp_crypto_field25519_fp_a24, guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF,
     v4_mkF, aFxAdd_fix, aFxSub_fix, aFxMul_fix, aFxAnd_fix, aFxXor_fix, aFxMulHi_fix, aFxShr_fix51, aFxShr_fix8,
     aFxShl_fix9, make_field_fix]
  rfl

theorem fp_a24_bridge (a : FieldI) (ha : FixField a) :
    exp_crypto_field25519_fp_a24 (mkF a) = mkF (fxFpWide .scale a a) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  simp (disch := simp only [fix_fxAdd, fix_fxSub, fix_fxMul, fix_fxAnd, fix_fxXor, fix_fxShl, fix_fxMulHi,
      fix_fxShr51, fix_fxShr8, fix_0, fix_1, fix_2, fix_19, fix_511, fix_121665, fix_m51, fix_b0, fix_b1, *]) only
    [exp_crypto_field25519_fp_add, exp_crypto_field25519_fp_sub, exp_crypto_field25519_fp_mul,
     exp_crypto_field25519_fp_square, exp_crypto_field25519_fp_a24, guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF,
     v4_mkF, aFxAdd_fix, aFxSub_fix, aFxMul_fix, aFxAnd_fix, aFxXor_fix, aFxMulHi_fix, aFxShr_fix51, aFxShr_fix8,
     aFxShl_fix9, make_field_fix]
  rfl

theorem fp_mask_bridge (x y m : Int) (hx : aIsFix x = true) (hy : aIsFix y = true) (hm : aIsFix m = true) :
    exp_crypto_field25519_fp_mask (.int x) (.int y) (.int m) = .int (fpMask x y m) := by
  simp (disch := simp only [fix_fxAnd, fix_fxXor, *]) only [exp_crypto_field25519_fp_mask, in61_of_fix, aGuard,
    ite_true, aFxXor_fix, aFxAnd_fix, aRet61, fpMask]

theorem fp_select_bridge (a b : FieldI) (bit : Int) (ha : FixField a) (hb : FixField b) (hbit : aIsFix bit = true) :
    exp_crypto_field25519_fp_select (mkF a) (mkF b) (.int bit) = mkF (fxFpSelect a b bit) := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha
  obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  have hm : aIsFix (fxSub 0 bit) = true := fix_fxSub _ _
  simp (disch := simp only [fix_0, fix_fxSub, fpMask, fix_fxXor, *]) only [exp_crypto_field25519_fp_select,
    guard_mkF, v0_mkF, v1_mkF, v2_mkF, v3_mkF, v4_mkF, in61_of_fix, aGuard, ite_true, aFxSub_fix, fp_mask_bridge,
    make_field_fix]
  rfl

theorem ct_eq_mask_bridge (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true) :
    exp_crypto_field25519_ct_eq_mask (.int a) (.int b) = .int (ctEqMask a b) := by
  simp (disch := simp only [fix_0, fix_1, fix_fxXor, fix_fxSub, fix_fxAnd, fix_fxShr8, *]) only
    [exp_crypto_field25519_ct_eq_mask, in61_of_fix, aGuard, ite_true, aFxXor_fix, aFxSub_fix, aFxShr_fix8,
     aFxAnd_fix, aRet61, ctEqMask]

theorem ct_eq_mask_typed_eq (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true) :
    exp_crypto_field25519_ct_eq_mask_typed a b = ctEqMask a b := by
  have h1 := ct_eq_mask_bridge a b ha hb
  simp only [exp_crypto_field25519_ct_eq_mask_typed, ctEqMask, subInt_eq, xorInt_eq, andInt_eq]
  have hs : aIsFix (fxSub (fxXor a b) 1) = true := fix_fxSub _ _
  have hshr : aFxShrInt (fxSub (fxXor a b) 1) 8 = fxShr (fxSub (fxXor a b) 1) 8 := by
    have := aFxShr_fix8 _ hs
    simp only [aFxShr, hs, show aIsFix 8 = true by decide, Bool.and_self, ite_true, AVal.int.injEq] at this
    exact this
  rw [hshr]

/-! ## Source-to-spec theorems over bounded field elements -/

theorem fix_of_bounded (a : Field51) (h : BoundedField a) : FixField a.toI := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  simp only [R] at *
  refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> rw [fix_iff] <;> simp only [Field51.toI] <;> omega

/-- [Extracted Source Bridge] `fp-add` of `lib/exp/crypto_field25519.aln` adds modulo p on bounded limbs. -/
theorem fp_add_extracted (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    exp_crypto_field25519_fp_add (mkF a.toI) (mkF b.toI) = mkF (fp_add a b).toI ∧ BoundedField (fp_add a b) ∧
      fieldVal (fp_add a b) % P25519 = (fieldVal a + fieldVal b) % P25519 := by
  refine ⟨?_, fp_add_bounded a b ha hb, fp_add_val a b⟩
  rw [fp_add_bridge _ _ (fix_of_bounded a ha) (fix_of_bounded b hb), fxFpAdd_exact a b ha hb]

/-- [Extracted Source Bridge] `fp-sub` (with its `2p` limb biases) subtracts modulo p on bounded limbs. -/
theorem fp_sub_extracted (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    exp_crypto_field25519_fp_sub (mkF a.toI) (mkF b.toI) = mkF (fp_sub a b).toI ∧ BoundedField (fp_sub a b) ∧
      fieldVal (fp_sub a b) % P25519 = (fieldVal a + 2 * P25519 - fieldVal b) % P25519 := by
  refine ⟨?_, fp_sub_bounded a b ha hb, fp_sub_val a b ha hb⟩
  rw [fp_sub_bridge _ _ (fix_of_bounded a ha) (fix_of_bounded b hb), fxFpSub_exact a b ha hb]

/-- [Extracted Source Bridge] `fp-mul` (25 `fx*`/`fxmulhi` split products) multiplies modulo p. -/
theorem fp_mul_extracted (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    exp_crypto_field25519_fp_mul (mkF a.toI) (mkF b.toI) = mkF (fp_mul a b).toI ∧ BoundedField (fp_mul a b) ∧
      fieldVal (fp_mul a b) % P25519 = (fieldVal a * fieldVal b) % P25519 := by
  refine ⟨?_, fp_mul_bounded a b ha hb, fp_mul_val a b⟩
  rw [fp_mul_bridge _ _ (fix_of_bounded a ha) (fix_of_bounded b hb), fxFpMul_exact a b ha hb]

/-- [Extracted Source Bridge] `fp-square` (15 split products) squares modulo p. -/
theorem fp_square_extracted (a : Field51) (ha : BoundedField a) :
    exp_crypto_field25519_fp_square (mkF a.toI) = mkF (fp_square a).toI ∧ BoundedField (fp_square a) ∧
      fieldVal (fp_square a) % P25519 = (fieldVal a * fieldVal a) % P25519 := by
  refine ⟨?_, fp_square_bounded a ha, fp_square_val a⟩
  rw [fp_square_bridge _ (fix_of_bounded a ha), fxFpSquare_exact a ha]

/-- [Extracted Source Bridge] `fp-a24` multiplies by 121665 modulo p. -/
theorem fp_a24_extracted (a : Field51) (ha : BoundedField a) :
    exp_crypto_field25519_fp_a24 (mkF a.toI) = mkF (fp_a24 a).toI ∧ BoundedField (fp_a24 a) ∧
      fieldVal (fp_a24 a) % P25519 = (121665 * fieldVal a) % P25519 := by
  refine ⟨?_, fp_a24_bounded a ha, fp_a24_val a⟩
  rw [fp_a24_bridge _ (fix_of_bounded a ha), fxFpA24_exact a ha]

/-- [Extracted Source Bridge] `fp-select` returns `a` for bit 0 and `b` for bit 1 without branching. -/
theorem fp_select_extracted (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (bit : Nat) (hbit : bit ≤ 1) :
    exp_crypto_field25519_fp_select (mkF a.toI) (mkF b.toI) (.int bit) = mkF (fp_select a b bit).toI := by
  have hf : aIsFix (bit : Int) = true := by rw [fix_iff]; omega
  rw [fp_select_bridge _ _ _ (fix_of_bounded a ha) (fix_of_bounded b hb) hf, fxFpSelect_exact a b ha hb bit hbit]

/-- [Extracted Source Bridge] `ct-eq-mask` is all-ones exactly on equal nibbles. -/
theorem ct_eq_mask_extracted (a b : Nat) (ha : a < 16) (hb : b < 16) :
    exp_crypto_field25519_ct_eq_mask (.int a) (.int b) = .int (if a = b then -1 else 0) := by
  rw [ct_eq_mask_bridge _ _ (by rw [fix_iff]; omega) (by rw [fix_iff]; omega), ct_eq_mask_spec a ha b hb]

/-! ## Fuel-indexed squaring chain and Fermat inversion -/

theorem fx_eq_zero (n : Nat) (h : n < 2 ^ 60) :
    aFxEq (.int (n : Int)) (.int 0) = aBool (decide ((n : Int) = 0)) := by
  have hf : aIsFix (n : Int) = true := by rw [fix_iff]; omega
  simp only [aFxEq, hf, fix_0, Bool.and_self, ite_true]

theorem fx_eq_zero0 : aFxEq (.int 0) (.int 0) = aTrue := by decide

theorem squares_bridge (n : Nat) : ∀ (a : Field51) (f : Nat), BoundedField a → n < f → n < 2 ^ 60 →
    exp_crypto_field25519_fp_squares f (mkF a.toI) (.int (n : Int)) = mkF (squaresG fp_square a n).toI := by
  induction n with
  | zero =>
    intro a f ha hf _
    obtain ⟨f, rfl⟩ : ∃ g, f = g + 1 := ⟨f - 1, by omega⟩
    simp only [exp_crypto_field25519_fp_squares, guard_mkF, aGuard, fx_eq_zero0, squaresG,
      Int.natCast_zero, ite_true, aTruth, in61_of_fix 0 fix_0]
  | succ n ih =>
    intro a f ha hf hn
    obtain ⟨f, rfl⟩ : ∃ g, f = g + 1 := ⟨f - 1, by omega⟩
    have hfix : aIsFix ((n + 1 : Nat) : Int) = true := by rw [fix_iff]; omega
    have hsub : aFxSub (.int ((n + 1 : Nat) : Int)) (.int 1) = .int (n : Int) := by
      rw [aFxSub_fix _ _ hfix fix_1]; apply congrArg; unfold fxSub fxWrap; omega
    have hsq := (fp_square_extracted a ha).1
    simp only [exp_crypto_field25519_fp_squares, guard_mkF, in61_of_fix _ hfix, aGuard, ite_true,
      fx_eq_zero (n + 1) hn, hsub, hsq]
    have hne : decide (((n + 1 : Nat) : Int) = 0) = false := by simp; omega
    simp only [hne, aBool, aTruth, Bool.false_eq_true, ite_false]
    rw [ih (fp_square a) f (fp_square_bounded a ha) (by omega) (by omega)]
    simp only [guard_mkF, squaresG]

theorem squares_bounded (n : Nat) : ∀ (a : Field51), BoundedField a → BoundedField (squaresG fp_square a n) := by
  induction n with
  | zero => intro a ha; exact ha
  | succ n ih => intro a ha; exact ih _ (fp_square_bounded a ha)

theorem chain250_bridge (z : Field51) (hz : BoundedField z) (f : Nat) (hf : 100 < f) :
    exp_crypto_field25519_fp_chain250 f (mkF z.toI)
      = .pair (mkF (fp_chain250 z).1.toI) (mkF (fp_chain250 z).2.toI) := by
  have sqb := fun (x : Field51) (hx : BoundedField x) => (fp_square_extracted x hx).1
  have mulb := fun (x y : Field51) (hx : BoundedField x) (hy : BoundedField y) => (fp_mul_extracted x y hx hy).1
  have sqsb := fun (k : Nat) (x : Field51) (hx : BoundedField x) (hk : k < f) (hk2 : k < 2 ^ 60) =>
    squares_bridge k x f hx hk hk2
  simp (disch := first | omega | (repeat (first | assumption | apply fp_mul_bounded | apply fp_square_bounded |
      apply squares_bounded)) ) only
    [exp_crypto_field25519_fp_chain250, guard_mkF, sqb, mulb,
     show (AVal.int 2) = .int ((2 : Nat) : Int) from rfl, show (AVal.int 5) = .int ((5 : Nat) : Int) from rfl,
     show (AVal.int 10) = .int ((10 : Nat) : Int) from rfl, show (AVal.int 20) = .int ((20 : Nat) : Int) from rfl,
     show (AVal.int 50) = .int ((50 : Nat) : Int) from rfl, show (AVal.int 100) = .int ((100 : Nat) : Int) from rfl,
     sqsb, aCons]
  simp [aGuardTy, aIsPair, fp_chain250, chain250G]

theorem chain250_extracted (z : Field51) (hz : BoundedField z) (f : Nat) (hf : 100 < f) :
    exp_crypto_field25519_fp_chain250 f (mkF z.toI)
      = .pair (mkF (fp_chain250 z).1.toI) (mkF (fp_chain250 z).2.toI) ∧
    Rep z (2 ^ 250 - 1) (fp_chain250 z).1 ∧ Rep z 11 (fp_chain250 z).2 :=
  ⟨chain250_bridge z hz f hf, fp_chain250_val z hz⟩

theorem chain250_bounded (z : Field51) (hz : BoundedField z) :
    BoundedField (fp_chain250 z).1 ∧ BoundedField (fp_chain250 z).2 :=
  ⟨(fp_chain250_val z hz).1.1, (fp_chain250_val z hz).2.1⟩

theorem aCar_pair (x y : AVal) : aCar (.pair x y) = x := rfl
theorem aCdr_pair (x y : AVal) : aCdr (.pair x y) = y := rfl

theorem inv_bridge (z : Field51) (hz : BoundedField z) (f : Nat) (hf : 100 < f) :
    exp_crypto_field25519_fp_inv f (mkF z.toI) = mkF (fp_inv z).toI := by
  have hb := chain250_bounded z hz
  have hsq : exp_crypto_field25519_fp_squares f (mkF (fp_chain250 z).1.toI) (.int 5)
      = mkF (squaresG fp_square (fp_chain250 z).1 5).toI :=
    squares_bridge 5 (fp_chain250 z).1 f hb.1 (by omega) (by decide)
  have hmul := (fp_mul_extracted _ _ (squares_bounded 5 _ hb.1) hb.2).1
  have hc := chain250_bridge z hz f hf
  have e : fp_inv z = fp_mul (squaresG fp_square (fp_chain250 z).1 5) (fp_chain250 z).2 := by
    unfold fp_inv invG fp_chain250; rfl
  rw [e, exp_crypto_field25519_fp_inv]
  generalize fp_chain250 z = c at hc hsq hmul hb ⊢
  simp only [hc, aCar_pair, aCdr_pair, hsq, hmul, guard_mkF]

/-- [Extracted Source Bridge] `fp-inv` computes `z^(p-2)` modulo p (so zero maps to zero) on bounded limbs. -/
theorem fp_inv_extracted (z : Field51) (hz : BoundedField z) (f : Nat) (hf : 100 < f) :
    exp_crypto_field25519_fp_inv f (mkF z.toI) = mkF (fp_inv z).toI ∧ BoundedField (fp_inv z) ∧
      fieldVal (fp_inv z) % P25519 = fieldVal z ^ (P25519 - 2) % P25519 :=
  ⟨inv_bridge z hz f hf, fp_inv_val z hz⟩

#print axioms wrap_eq
#print axioms fix_iff
#print axioms wrap_fix
#print axioms fix_fxWrap
#print axioms fix_fxAdd
#print axioms fix_fxSub
#print axioms fix_fxMul
#print axioms fix_fxAnd
#print axioms fix_fxXor
#print axioms fix_fxShl
#print axioms fix_fxMulHi
#print axioms fix_fxShr8
#print axioms fix_fxShr51
#print axioms andInt_eq
#print axioms xorInt_eq
#print axioms subInt_eq
#print axioms aFxXor_fix
#print axioms aFxMulHi_fix
#print axioms shlInt9
#print axioms aFxShl_fix9
#print axioms aFxShr_fix8
#print axioms aFxAdd_fix
#print axioms aFxSub_fix
#print axioms aFxMul_fix
#print axioms aFxAnd_fix
#print axioms aFxShr_fix51
#print axioms fix_0
#print axioms fix_1
#print axioms fix_2
#print axioms fix_511
#print axioms fix_121665
#print axioms fix_19
#print axioms fix_m51
#print axioms fix_b0
#print axioms fix_b1
#print axioms guard_mkF
#print axioms v0_mkF
#print axioms v1_mkF
#print axioms v2_mkF
#print axioms v3_mkF
#print axioms v4_mkF
#print axioms in64_of_fix
#print axioms make_field_fix
#print axioms in61_of_fix
#print axioms fp_add_bridge
#print axioms fp_sub_bridge
#print axioms fp_mul_bridge
#print axioms fp_square_bridge
#print axioms fp_a24_bridge
#print axioms fp_mask_bridge
#print axioms fp_select_bridge
#print axioms ct_eq_mask_bridge
#print axioms ct_eq_mask_typed_eq
#print axioms fix_of_bounded
#print axioms fp_add_extracted
#print axioms fp_sub_extracted
#print axioms fp_mul_extracted
#print axioms fp_square_extracted
#print axioms fp_a24_extracted
#print axioms fp_select_extracted
#print axioms ct_eq_mask_extracted
#print axioms fx_eq_zero
#print axioms fx_eq_zero0
#print axioms squares_bridge
#print axioms squares_bounded
#print axioms chain250_bridge
#print axioms chain250_extracted
#print axioms chain250_bounded
#print axioms aCar_pair
#print axioms aCdr_pair
#print axioms inv_bridge
#print axioms fp_inv_extracted

end Field25519ExtractedProof
