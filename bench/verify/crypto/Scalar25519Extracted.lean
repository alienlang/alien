-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace Scalar25519Extracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (v : List Int) -> List Int -/
def crypto_scalar25519_cond_add_l (__xal_var_v : AVal) : AVal :=
  (aGuardTy ((aIsI64VecLen 25) __xal_var_v) __xal_var_v (let __xal_ret := (let __xal_var_s12 := (aAt __xal_var_v (AVal.int 12)); (let __xal_var_mask := (aFxShr __xal_var_s12 (AVal.int 60)); (let __xal_var_v0 := (aFxAdd (aAt __xal_var_v (AVal.int 0)) (aFxAnd __xal_var_mask (AVal.int 1430509))); (let __xal_var_v1 := (aFxAdd (aAt __xal_var_v (AVal.int 1)) (aFxAnd __xal_var_mask (AVal.int 1626855))); (let __xal_var_v2 := (aFxAdd (aAt __xal_var_v (AVal.int 2)) (aFxAnd __xal_var_mask (AVal.int 1442968))); (let __xal_var_v3 := (aFxAdd (aAt __xal_var_v (AVal.int 3)) (aFxAnd __xal_var_mask (AVal.int 997804))); (let __xal_var_v4 := (aFxAdd (aAt __xal_var_v (AVal.int 4)) (aFxAnd __xal_var_mask (AVal.int 1960495))); (let __xal_var_v5 := (aFxAdd (aAt __xal_var_v (AVal.int 5)) (aFxAnd __xal_var_mask (AVal.int 683900))); (let __xal_var_v12 := (aFxAdd __xal_var_s12 (aFxAnd __xal_var_mask (AVal.int 1))); (let __xal_var_v := (aPut __xal_var_v (AVal.int 0) __xal_var_v0); (let __xal_var_v := (aPut __xal_var_v (AVal.int 1) __xal_var_v1); (let __xal_var_v := (aPut __xal_var_v (AVal.int 2) __xal_var_v2); (let __xal_var_v := (aPut __xal_var_v (AVal.int 3) __xal_var_v3); (let __xal_var_v := (aPut __xal_var_v (AVal.int 4) __xal_var_v4); (let __xal_var_v := (aPut __xal_var_v (AVal.int 5) __xal_var_v5); (aPut __xal_var_v (AVal.int 12) __xal_var_v12)))))))))))))))); (aGuardTy ((aIsI64VecLen 25) __xal_ret) __xal_ret __xal_ret)))

mutual
/-- Alien type: (k : List Int) -> (a : List Int) -> (i : Int) -> (j : Int) -> (hi : Int) -> (acc : Int) -> Int -/
def crypto_scalar25519_muladd_inner (fuel : Nat) (__xal_var_k : AVal) (__xal_var_a : AVal) (__xal_var_i : AVal) (__xal_var_j : AVal) (__xal_var_hi : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy ((aIsI64VecLen 13) __xal_var_k) __xal_var_k (aGuardTy ((aIsI64VecLen 13) __xal_var_a) __xal_var_a (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_j) (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_acc) (aRet61 (if aTruth (aFxGt __xal_var_j __xal_var_hi) then __xal_var_acc else (crypto_scalar25519_muladd_inner fuel __xal_var_k __xal_var_a __xal_var_i (aFxAdd __xal_var_j (AVal.int 1)) __xal_var_hi (aFxAdd __xal_var_acc (aFxMul (aAt __xal_var_k __xal_var_j) (aAt __xal_var_a (aFxSub __xal_var_i __xal_var_j)))))))))))))

/-- Alien type: (s : List Int) -> (i : Int) -> (borrow : Int) -> Int -/
def crypto_scalar25519_sub_l_borrow (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_borrow : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy ((aIsI64VecLen 13) __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_borrow) (aRet61 (if aTruth (aFxEq __xal_var_i (AVal.int 13)) then __xal_var_borrow else (let __xal_var_li := (if aTruth (aFxEq __xal_var_i (AVal.int 0)) then (AVal.int 1430509) else (if aTruth (aFxEq __xal_var_i (AVal.int 1)) then (AVal.int 1626855) else (if aTruth (aFxEq __xal_var_i (AVal.int 2)) then (AVal.int 1442968) else (if aTruth (aFxEq __xal_var_i (AVal.int 3)) then (AVal.int 997804) else (if aTruth (aFxEq __xal_var_i (AVal.int 4)) then (AVal.int 1960495) else (if aTruth (aFxEq __xal_var_i (AVal.int 5)) then (AVal.int 683900) else (if aTruth (aFxEq __xal_var_i (AVal.int 12)) then (AVal.int 1) else (AVal.int 0)))))))); (let __xal_var_diff := (aFxAdd (aFxSub (aAt __xal_var_s __xal_var_i) __xal_var_li) __xal_var_borrow); (crypto_scalar25519_sub_l_borrow fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) (aFxShr __xal_var_diff (AVal.int 21))))))))))

end

namespace AlienNative

-- [alien-lean --typed] omitted Scalar25519Extracted.AlienNative.crypto_scalar25519_cond_add_l: unsupported parameter or return type
-- [alien-lean --typed] omitted Scalar25519Extracted.AlienNative.crypto_scalar25519_muladd_inner: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted Scalar25519Extracted.AlienNative.crypto_scalar25519_sub_l_borrow: unclassified or unsupported recursive def
end AlienNative

end Scalar25519Extracted
