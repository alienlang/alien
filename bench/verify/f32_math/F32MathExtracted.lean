-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace F32MathExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (b : Int) -> Int -/
def f32_math_ziv_exp_bits (__xal_var_b : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_b) __xal_var_b (let __xal_ret := (aU64And (aU64Shr __xal_var_b (AVal.int 52)) (AVal.int 2047)); (aGuardTy (aIsInt __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (exp : Int) -> Bool -/
def f32_math_ziv_normal_exp_p (__xal_var_exp : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_exp) (aU64Lt (aU64Sub __xal_var_exp (AVal.int 897)) (AVal.int 254)))

/-- Alien type: (exp : Int) -> Bool -/
def f32_math_ziv_scalar_exp_p (__xal_var_exp : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_exp) (aU64Lt (aU64Sub __xal_var_exp (AVal.int 897)) (AVal.int 253)))

/-- Alien type: (err : Int) -> Bool -/
def f32_math_ziv_binade_safe_err_p (__xal_var_err : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_err) (if aTruth (aFxGe __xal_var_err (AVal.int 0)) then (aFxLt __xal_var_err (AVal.int 134217728)) else AVal.nil))

@[simp] def f32_math_ziv_binade_safe_err_p_typed (__xal_var_err : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_err) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_err) < (aFxWrap 134217728))))

/-- Alien type: (low29 : Int) -> (err : Int) -> Bool -/
def f32_math_ziv_low_safe_p (__xal_var_low29 : AVal) (__xal_var_err : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_low29) (aGuard (aIn61 __xal_var_err) (if aTruth (f32_math_ziv_binade_safe_err_p __xal_var_err) then (aU64Gt (aU64And (aU64Add __xal_var_low29 (aU64Add (AVal.int 268435456) __xal_var_err)) (AVal.int 536870911)) (aU64Add __xal_var_err __xal_var_err)) else AVal.nil)))

/-- Alien type: (exp : Int) -> (low29 : Int) -> (err : Int) -> Bool -/
def f32_math_ziv_safe_p (__xal_var_exp : AVal) (__xal_var_low29 : AVal) (__xal_var_err : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_exp) (aGuard (aIn61 __xal_var_low29) (aGuard (aIn61 __xal_var_err) (if aTruth (f32_math_ziv_normal_exp_p __xal_var_exp) then (f32_math_ziv_low_safe_p __xal_var_low29 __xal_var_err) else AVal.nil))))

/-- Alien type: (exp : Int) -> (low29 : Int) -> (err : Int) -> Bool -/
def f32_math_ziv_safe_scalar_p (__xal_var_exp : AVal) (__xal_var_low29 : AVal) (__xal_var_err : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_exp) (aGuard (aIn61 __xal_var_low29) (aGuard (aIn61 __xal_var_err) (if aTruth (f32_math_ziv_scalar_exp_p __xal_var_exp) then (f32_math_ziv_low_safe_p __xal_var_low29 __xal_var_err) else AVal.nil))))

/-- Alien type: (b : Int) -> Int -/
def f32_math_ziv_round_bits (__xal_var_b : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_b) __xal_var_b (let __xal_ret := (aU64And (aU64Add __xal_var_b (AVal.int 268435456)) (AVal.int 18446744073172680704)); (aGuardTy (aIsInt __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (sig : Int) -> Int -/
def f32_math_ziv_round_fast_sig (__xal_var_sig : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sig) (aRet61 (let __xal_var_q := (aU64Shr (aU64And (aU64Add __xal_var_sig (AVal.int 268435456)) (AVal.int 18446744073172680704)) (AVal.int 29)); (if aTruth (aIsFix61 __xal_var_q) then __xal_var_q else (AVal.int 0)))))

/-- Alien type: (b : Int) -> (err : Int) -> (exact_bits : Int) -> Int -/
def f32_math_ziv_scalar_bits_select (__xal_var_b : AVal) (__xal_var_err : AVal) (__xal_var_exact_45_bits : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_err) (aGuardTy (aIsInt __xal_var_exact_45_bits) __xal_var_exact_45_bits (let __xal_ret := (if aTruth (if aTruth (f32_math_ziv_binade_safe_err_p __xal_var_err) then (if aTruth (aU64Lt (aU64Sub (aU64And (aU64Shr __xal_var_b (AVal.int 52)) (AVal.int 2047)) (AVal.int 897)) (AVal.int 253)) then (aU64Gt (aU64And (aU64Add __xal_var_b (aU64Add (AVal.int 268435456) __xal_var_err)) (AVal.int 536870911)) (aU64Add __xal_var_err __xal_var_err)) else AVal.nil) else AVal.nil) then (aU64And (aU64Add __xal_var_b (AVal.int 268435456)) (AVal.int 18446744073172680704)) else __xal_var_exact_45_bits); (aGuardTy (aIsInt __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (b : Int) -> (err : Int) -> Bool -/
def f32_math_ziv_raw_bits_ok_p (__xal_var_b : AVal) (__xal_var_err : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_err) (if aTruth (f32_math_ziv_binade_safe_err_p __xal_var_err) then (if aTruth (aU64Lt (aU64Sub (aU64And (aU64Shr __xal_var_b (AVal.int 52)) (AVal.int 2047)) (AVal.int 897)) (AVal.int 254)) then (aU64Gt (aU64And (aU64Add __xal_var_b (aU64Add (AVal.int 268435456) __xal_var_err)) (AVal.int 536870911)) (aU64Add __xal_var_err __xal_var_err)) else AVal.nil) else AVal.nil)))

/-- Alien type: (exp : Int) -> (approx_sig : Int) -> (err : Int) -> (exact_res : Int) -> Int -/
def f32_math_ziv_dual_select (__xal_var_exp : AVal) (__xal_var_approx_45_sig : AVal) (__xal_var_err : AVal) (__xal_var_exact_45_res : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_exp) (aGuard (aIn61 __xal_var_approx_45_sig) (aGuard (aIn61 __xal_var_err) (aGuard (aIn61 __xal_var_exact_45_res) (aRet61 (if aTruth (f32_math_ziv_safe_p __xal_var_exp (aFxAnd __xal_var_approx_45_sig (AVal.int 536870911)) __xal_var_err) then (f32_math_ziv_round_fast_sig __xal_var_approx_45_sig) else __xal_var_exact_45_res))))))

end F32MathExtracted
