-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace MlDsaNttExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure Parts where
  hi : Int
  lo : Int
  deriving Repr, DecidableEq

@[simp] def make_parts (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal := (aGuard (aIn64 __xal_var_hi) (aGuard (aIn64 __xal_var_lo) (AVal.rawStruct 0 "__struct_parts" [__xal_var_hi, __xal_var_lo])))
@[simp] def parts_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_parts" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def parts_hi (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def parts_with_hi (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def parts_lo (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def parts_with_lo (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

/-- Alien type: Int -/
def mldsa_q : AVal :=
  (aRet61 (AVal.int 8380417))

def mldsa_q_int : Int :=
  8380417

@[simp] def mldsa_q_typed : Int :=
  8380417

/-- Alien type: (x : Int) -> Int -/
def sign_mask (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxShr __xal_var_x (AVal.int 60))))

def sign_mask_int (__xal_var_x : Int) : Int :=
  (aFxShrInt __xal_var_x 60)

@[simp] def sign_mask_typed (__xal_var_x : Int) : Int :=
  (aFxShrInt __xal_var_x 60)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def eq_mask (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (let __xal_var_x := (aFxXor __xal_var_a __xal_var_b); (aFxXor (AVal.int (-1)) (sign_mask (aFxOr __xal_var_x (aFxSub (AVal.int 0) __xal_var_x))))))))

@[simp] def eq_mask_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var_x := (aFxXorInt __xal_var_a __xal_var_b); (aFxXorInt (-1) (sign_mask_typed (aFxOrInt __xal_var_x (aFxSubInt 0 __xal_var_x)))))

/-- Alien type: (m : Int) -> (a : Int) -> (b : Int) -> Int -/
def select_mask (__xal_var_m : AVal) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (aFxXor __xal_var_b (aFxAnd __xal_var_m (aFxXor __xal_var_a __xal_var_b)))))))

def select_mask_int (__xal_var_m : Int) (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (aFxXorInt __xal_var_b (aFxAndInt __xal_var_m (aFxXorInt __xal_var_a __xal_var_b)))

@[simp] def select_mask_typed (__xal_var_m : Int) (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (aFxXorInt __xal_var_b (aFxAndInt __xal_var_m (aFxXorInt __xal_var_a __xal_var_b)))

/-- Alien type: (x : Int) -> Int -/
def signed32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxSub (aFxXor (aFxAnd __xal_var_x (AVal.int 4294967295)) (AVal.int 2147483648)) (AVal.int 2147483648))))

def signed32_int (__xal_var_x : Int) : Int :=
  (aFxSubInt (aFxXorInt (aFxAndInt __xal_var_x 4294967295) 2147483648) 2147483648)

@[simp] def signed32_typed (__xal_var_x : Int) : Int :=
  (aFxSubInt (aFxXorInt (aFxAndInt __xal_var_x 4294967295) 2147483648) 2147483648)

/-- Alien type: (a : Int) -> Int -/
def montgomery_reduce (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (let __xal_var_t0 := (signed32 (aFxMul (signed32 __xal_var_a) (AVal.int 58728449))); (aFxShr (aFxSub __xal_var_a (aFxMul __xal_var_t0 (AVal.int 8380417))) (AVal.int 32)))))

@[simp] def montgomery_reduce_typed (__xal_var_a : Int) : Int :=
  (let __xal_var_t0 := (signed32_typed (aFxMulInt (signed32_typed __xal_var_a) 58728449)); (aFxShrInt (aFxSubInt __xal_var_a (aFxMulInt __xal_var_t0 8380417)) 32))

/-- Alien type: (a : Int) -> Int -/
def reduce32 (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (aFxSub __xal_var_a (aFxMul (aFxShr (aFxAdd __xal_var_a (AVal.int 4194304)) (AVal.int 23)) (AVal.int 8380417)))))

def reduce32_int (__xal_var_a : Int) : Int :=
  (aFxSubInt __xal_var_a (aFxMulInt (aFxShrInt (aFxAddInt __xal_var_a 4194304) 23) 8380417))

@[simp] def reduce32_typed (__xal_var_a : Int) : Int :=
  (aFxSubInt __xal_var_a (aFxMulInt (aFxShrInt (aFxAddInt __xal_var_a 4194304) 23) 8380417))

/-- Alien type: (a : Int) -> Int -/
def caddq (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (aFxAdd __xal_var_a (aFxAnd (sign_mask __xal_var_a) (AVal.int 8380417)))))

@[simp] def caddq_typed (__xal_var_a : Int) : Int :=
  (aFxAddInt __xal_var_a (aFxAndInt (sign_mask_typed __xal_var_a) 8380417))

/-- Alien type: (a : Int) -> Int -/
def freeze (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (caddq (reduce32 __xal_var_a))))

@[simp] def freeze_typed (__xal_var_a : Int) : Int :=
  (caddq_typed (reduce32_typed __xal_var_a))

/-- Alien type: (r : Int) -> Int -/
def power_high (__xal_var_r : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aRet61 (aFxShr (aFxAdd __xal_var_r (AVal.int 4095)) (AVal.int 13))))

def power_high_int (__xal_var_r : Int) : Int :=
  (aFxShrInt (aFxAddInt __xal_var_r 4095) 13)

@[simp] def power_high_typed (__xal_var_r : Int) : Int :=
  (aFxShrInt (aFxAddInt __xal_var_r 4095) 13)

/-- Alien type: (r : Int) -> (hi : Int) -> Int -/
def power_low (__xal_var_r : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_hi) (aRet61 (aFxSub __xal_var_r (aFxShl __xal_var_hi (AVal.int 13))))))

def power_low_int (__xal_var_r : Int) (__xal_var_hi : Int) : Int :=
  (aFxSubInt __xal_var_r (aFxShlInt __xal_var_hi 13))

@[simp] def power_low_typed (__xal_var_r : Int) (__xal_var_hi : Int) : Int :=
  (aFxSubInt __xal_var_r (aFxShlInt __xal_var_hi 13))

/-- Alien type: (r : Int) -> Parts -/
def power2_round (__xal_var_r : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (let __xal_ret := (make_parts (power_high __xal_var_r) (power_low __xal_var_r (power_high __xal_var_r))); (aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) __xal_ret) __xal_ret __xal_ret)))

@[simp] def power2_round_typed (__xal_var_r : Int) : Parts :=
  (Parts.mk (power_high_typed __xal_var_r) (power_low_typed __xal_var_r (power_high_typed __xal_var_r)))

/-- Alien type: (r : Int) -> (gamma2 : Int) -> Int -/
def raw_high (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (aRet61 (let __xal_var_a := (aFxShl __xal_var_gamma2 (AVal.int 1)); (let __xal_var_x := (aFxAdd __xal_var_r (aFxSub __xal_var_gamma2 (AVal.int 1))); (let __xal_var_m := (if aTruth (aFxEq __xal_var_gamma2 (AVal.int 95232)) then (AVal.int 22550) else (AVal.int 8200)); (let __xal_var_h := (aFxShr (aFxMul __xal_var_x __xal_var_m) (AVal.int 32)); (aFxSub __xal_var_h (sign_mask (aFxSub (aFxMul (aFxAdd __xal_var_h (AVal.int 1)) __xal_var_a) (aFxAdd __xal_var_x (AVal.int 1))))))))))))

@[simp] def raw_high_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_a := (aFxShlInt __xal_var_gamma2 1); (let __xal_var_x := (aFxAddInt __xal_var_r (aFxSubInt __xal_var_gamma2 1)); (let __xal_var_m := (if _h : (aFxWrap __xal_var_gamma2) = (aFxWrap 95232) then 22550 else 8200); (let __xal_var_h := (aFxShrInt (aFxMulInt __xal_var_x __xal_var_m) 32); (aFxSubInt __xal_var_h (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt __xal_var_h 1) __xal_var_a) (aFxAddInt __xal_var_x 1))))))))

/-- Alien type: (gamma2 : Int) -> Int -/
def high_modulus (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_gamma2) (aRet61 (if aTruth (aFxEq __xal_var_gamma2 (AVal.int 95232)) then (AVal.int 44) else (AVal.int 16))))

def high_modulus_int (__xal_var_gamma2 : Int) : Int :=
  (if (aFxWrap __xal_var_gamma2) = (aFxWrap 95232) then 44 else 16)

@[simp] def high_modulus_typed (__xal_var_gamma2 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_gamma2) = (aFxWrap 95232) then 44 else 16)

/-- Alien type: (r : Int) -> (gamma2 : Int) -> Int -/
def high_bits (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (aRet61 (let __xal_var_h := (raw_high __xal_var_r __xal_var_gamma2); (aFxAnd __xal_var_h (aFxXor (AVal.int (-1)) (eq_mask __xal_var_h (high_modulus __xal_var_gamma2))))))))

@[simp] def high_bits_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_h := (raw_high_typed __xal_var_r __xal_var_gamma2); (aFxAndInt __xal_var_h (aFxXorInt (-1) (eq_mask_typed __xal_var_h (high_modulus_typed __xal_var_gamma2)))))

/-- Alien type: (r : Int) -> (gamma2 : Int) -> Int -/
def low_bits (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (aRet61 (let __xal_var_h := (raw_high __xal_var_r __xal_var_gamma2); (aFxAdd (aFxSub __xal_var_r (aFxMul __xal_var_h (aFxShl __xal_var_gamma2 (AVal.int 1)))) (eq_mask __xal_var_h (high_modulus __xal_var_gamma2)))))))

@[simp] def low_bits_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_h := (raw_high_typed __xal_var_r __xal_var_gamma2); (aFxAddInt (aFxSubInt __xal_var_r (aFxMulInt __xal_var_h (aFxShlInt __xal_var_gamma2 1))) (eq_mask_typed __xal_var_h (high_modulus_typed __xal_var_gamma2))))

/-- Alien type: (r : Int) -> (gamma2 : Int) -> Parts -/
def decompose (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (let __xal_ret := (make_parts (high_bits __xal_var_r __xal_var_gamma2) (low_bits __xal_var_r __xal_var_gamma2)); (aGuardTy ((aIsRawStruct 0 "__struct_parts" 2) __xal_ret) __xal_ret __xal_ret))))

@[simp] def decompose_typed (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Parts :=
  (Parts.mk (high_bits_typed __xal_var_r __xal_var_gamma2) (low_bits_typed __xal_var_r __xal_var_gamma2))

/-- Alien type: (z : Int) -> (r : Int) -> (gamma2 : Int) -> Int -/
def make_hint (__xal_var_z : AVal) (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (aRet61 (aFxAnd (AVal.int 1) (aFxXor (AVal.int (-1)) (eq_mask (high_bits __xal_var_r __xal_var_gamma2) (high_bits (freeze (aFxAdd __xal_var_r __xal_var_z)) __xal_var_gamma2))))))))

@[simp] def make_hint_typed (__xal_var_z : Int) (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (aFxAndInt 1 (aFxXorInt (-1) (eq_mask_typed (high_bits_typed __xal_var_r __xal_var_gamma2) (high_bits_typed (freeze_typed (aFxAddInt __xal_var_r __xal_var_z)) __xal_var_gamma2))))

/-- Alien type: (h : Int) -> (r : Int) -> (gamma2 : Int) -> Int -/
def use_hint (__xal_var_h : AVal) (__xal_var_r : AVal) (__xal_var_gamma2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_gamma2) (aRet61 (let __xal_var_m := (high_modulus __xal_var_gamma2); (let __xal_var_d := (aFxAdd (AVal.int 1) (aFxShl (sign_mask (aFxSub (low_bits __xal_var_r __xal_var_gamma2) (AVal.int 1))) (AVal.int 1))); (let __xal_var_x := (aFxAdd (high_bits __xal_var_r __xal_var_gamma2) (aFxMul __xal_var_h __xal_var_d)); (aFxSub (aFxAdd __xal_var_x (aFxAnd (sign_mask __xal_var_x) __xal_var_m)) (aFxAnd (eq_mask __xal_var_x __xal_var_m) __xal_var_m)))))))))

@[simp] def use_hint_typed (__xal_var_h : Int) (__xal_var_r : Int) (__xal_var_gamma2 : Int) : Int :=
  (let __xal_var_m := (high_modulus_typed __xal_var_gamma2); (let __xal_var_d := (aFxAddInt 1 (aFxShlInt (sign_mask_typed (aFxSubInt (low_bits_typed __xal_var_r __xal_var_gamma2) 1)) 1)); (let __xal_var_x := (aFxAddInt (high_bits_typed __xal_var_r __xal_var_gamma2) (aFxMulInt __xal_var_h __xal_var_d)); (aFxSubInt (aFxAddInt __xal_var_x (aFxAndInt (sign_mask_typed __xal_var_x) __xal_var_m)) (aFxAndInt (eq_mask_typed __xal_var_x __xal_var_m) __xal_var_m)))))

/-- Alien type: (m : Int) -> (x : Int) -> (b : Int) -> Int -/
def norm_step (__xal_var_m : AVal) (__xal_var_x : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_b) (aRet61 (let __xal_var_s := (sign_mask __xal_var_x); (let __xal_var_ax := (aFxSub (aFxXor __xal_var_x __xal_var_s) __xal_var_s); (aFxOr __xal_var_m (sign_mask (aFxSub (aFxSub __xal_var_b (AVal.int 1)) __xal_var_ax)))))))))

@[simp] def norm_step_typed (__xal_var_m : Int) (__xal_var_x : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var_s := (sign_mask_typed __xal_var_x); (let __xal_var_ax := (aFxSubInt (aFxXorInt __xal_var_x __xal_var_s) __xal_var_s); (aFxOrInt __xal_var_m (sign_mask_typed (aFxSubInt (aFxSubInt __xal_var_b 1) __xal_var_ax)))))

/-- Alien type: (mz : Int) -> (mr : Int) -> (mt : Int) -> (w : Int) -> (omega : Int) -> Int -/
def reject_combine (__xal_var_mz : AVal) (__xal_var_mr : AVal) (__xal_var_mt : AVal) (__xal_var_w : AVal) (__xal_var_omega : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mz) (aGuard (aIn61 __xal_var_mr) (aGuard (aIn61 __xal_var_mt) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_omega) (aRet61 (aFxOr (aFxOr __xal_var_mz __xal_var_mr) (aFxOr __xal_var_mt (sign_mask (aFxSub __xal_var_omega __xal_var_w))))))))))

@[simp] def reject_combine_typed (__xal_var_mz : Int) (__xal_var_mr : Int) (__xal_var_mt : Int) (__xal_var_w : Int) (__xal_var_omega : Int) : Int :=
  (aFxOrInt (aFxOrInt __xal_var_mz __xal_var_mr) (aFxOrInt __xal_var_mt (sign_mask_typed (aFxSubInt __xal_var_omega __xal_var_w))))

end MlDsaNttExtracted
