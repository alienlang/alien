-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace MlDsaNttExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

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

mutual
/-- Alien type: (s : List UInt8) -> (pos : Int) -> (end_v : Int) -> (prev : Int) -> Bool -/
def hint_row_strict_p (fuel : Nat) (__xal_var_s : AVal) (__xal_var_pos : AVal) (__xal_var_end : AVal) (__xal_var_prev : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_pos) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_prev) (if aTruth (aFxGe __xal_var_pos __xal_var_end) then aTrue else (let __xal_var_j := (aCharCodeAt __xal_var_s __xal_var_pos); (if aTruth (aFxLe __xal_var_j __xal_var_prev) then AVal.nil else (hint_row_strict_p fuel __xal_var_s (aFxAdd __xal_var_pos (AVal.int 1)) __xal_var_end __xal_var_j))))))))

/-- Alien type: (s : List UInt8) -> (i : Int) -> (end_v : Int) -> Bool -/
def zero_tail (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_end : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_end) (if aTruth (aFxGe __xal_var_i __xal_var_end) then aTrue else (if aTruth (aFxEq (aCharCodeAt __xal_var_s __xal_var_i) (AVal.int 0)) then (zero_tail fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_end) else AVal.nil)))))

/-- Alien type: (s : List UInt8) -> (i : Int) -> (k : Int) -> (omega : Int) -> (used : Int) -> (row_ok : Bool) -> Int -/
def hint_scan_code (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_k : AVal) (__xal_var_omega : AVal) (__xal_var_used : AVal) (__xal_var_row_45_ok : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_omega) (aGuard (aIn61 __xal_var_used) (aRet61 (if aTruth (aFxGe __xal_var_i __xal_var_k) then (if aTruth (if aTruth __xal_var_row_45_ok then (zero_tail fuel __xal_var_s __xal_var_used __xal_var_omega) else AVal.nil) then (AVal.int 0) else (AVal.int 3)) else (let __xal_var_end := (aCharCodeAt __xal_var_s (aFxAdd __xal_var_omega __xal_var_i)); (if aTruth (aFxGt __xal_var_end __xal_var_omega) then (AVal.int 1) else (if aTruth (aFxLt __xal_var_end __xal_var_used) then (AVal.int 2) else (hint_scan_code fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_k __xal_var_omega __xal_var_end (if aTruth __xal_var_row_45_ok then (hint_row_strict_p fuel __xal_var_s __xal_var_used __xal_var_end (AVal.int (-1))) else AVal.nil))))))))))))

end

namespace AlienNative

structure Parts where
  hi : _root_.Int64
  lo : _root_.Int64

def Parts_valid (s : Parts) : Prop := True
def aOf_Parts (s : Parts) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.rawStruct 0 "__struct_parts" [_root_.AlienTypedPrelude.aOfI64 s.hi, _root_.AlienTypedPrelude.aOfI64 s.lo]

def mldsa_q : _root_.Int64 :=
  (_root_.Int64.ofInt ((8380417 : _root_.Int)))

theorem mldsa_q_aval_bridge :
    _root_.MlDsaNttExtracted.mldsa_q = _root_.AlienTypedPrelude.aOfI64 (mldsa_q) := by
  have _he0 : (_root_.Int64.ofInt 8380417).toInt = 8380417 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 8380417 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8380417) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8380417) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.mldsa_q, mldsa_q, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def sign_mask (__xal_var_x : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_x) 60)

theorem sign_mask_aval_bridge (__xal_var_x : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_x) :
    _root_.MlDsaNttExtracted.sign_mask (_root_.AlienTypedPrelude.aOfI64 __xal_var_x) = _root_.AlienTypedPrelude.aOfI64 (sign_mask __xal_var_x) := by
  have _he0 : (_root_.Int64.ofInt 60).toInt = 60 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 60 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 60) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 60) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.sign_mask, sign_mask, _hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def eq_mask (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  let __xal_var_x := (_root_.AlienTypedPrelude.aFx61Xor (__xal_var_a) (__xal_var_b)); (_root_.AlienTypedPrelude.aFx61Xor ((_root_.Int64.ofInt (((-1) : _root_.Int)))) ((_root_.MlDsaNttExtracted.AlienNative.sign_mask (_root_.AlienTypedPrelude.aFx61Or (__xal_var_x) ((_root_.AlienTypedPrelude.aFx61Sub ((_root_.Int64.ofInt ((0 : _root_.Int)))) (__xal_var_x)))))))

-- [unbridged: manual conditional AVal bridge required; reason: eq_mask outside total auto-bridge fragment]

def select_mask (__xal_var_m : _root_.Int64) (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Xor (__xal_var_b) ((_root_.AlienTypedPrelude.aFx61And (__xal_var_m) ((_root_.AlienTypedPrelude.aFx61Xor (__xal_var_a) (__xal_var_b))))))

theorem select_mask_aval_bridge (__xal_var_m : _root_.Int64) (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_m) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_a) (_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_b) :
    _root_.MlDsaNttExtracted.select_mask (_root_.AlienTypedPrelude.aOfI64 __xal_var_m) (_root_.AlienTypedPrelude.aOfI64 __xal_var_a) (_root_.AlienTypedPrelude.aOfI64 __xal_var_b) = _root_.AlienTypedPrelude.aOfI64 (select_mask __xal_var_m __xal_var_a __xal_var_b) := by
  all_goals simp only [_root_.MlDsaNttExtracted.select_mask, select_mask, _hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def signed32 (__xal_var_x : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Xor ((_root_.AlienTypedPrelude.aFx61And (__xal_var_x) ((_root_.Int64.ofInt ((4294967295 : _root_.Int)))))) ((_root_.Int64.ofInt ((2147483648 : _root_.Int)))))) ((_root_.Int64.ofInt ((2147483648 : _root_.Int)))))

theorem signed32_aval_bridge (__xal_var_x : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_x) :
    _root_.MlDsaNttExtracted.signed32 (_root_.AlienTypedPrelude.aOfI64 __xal_var_x) = _root_.AlienTypedPrelude.aOfI64 (signed32 __xal_var_x) := by
  have _he0 : (_root_.Int64.ofInt 4294967295).toInt = 4294967295 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4294967295 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4294967295) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4294967295) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 2147483648).toInt = 2147483648 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 2147483648 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 2147483648) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 2147483648) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.signed32, signed32, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def montgomery_reduce (__xal_var_a : _root_.Int64) : _root_.Int64 :=
  let __xal_var_t0 := (_root_.MlDsaNttExtracted.AlienNative.signed32 (_root_.AlienTypedPrelude.aFx61Mul ((_root_.MlDsaNttExtracted.AlienNative.signed32 __xal_var_a)) ((_root_.Int64.ofInt ((58728449 : _root_.Int)))))); (_root_.AlienTypedPrelude.aFx61ShrLit ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_t0) ((_root_.Int64.ofInt ((8380417 : _root_.Int)))))))) 32)

-- [unbridged: manual conditional AVal bridge required; reason: montgomery_reduce outside total auto-bridge fragment]

def reduce32 (__xal_var_a : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61ShrLit ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) ((_root_.Int64.ofInt ((4194304 : _root_.Int)))))) 23)) ((_root_.Int64.ofInt ((8380417 : _root_.Int)))))))

theorem reduce32_aval_bridge (__xal_var_a : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_a) :
    _root_.MlDsaNttExtracted.reduce32 (_root_.AlienTypedPrelude.aOfI64 __xal_var_a) = _root_.AlienTypedPrelude.aOfI64 (reduce32 __xal_var_a) := by
  have _he0 : (_root_.Int64.ofInt 4194304).toInt = 4194304 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4194304 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4194304) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4194304) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 23).toInt = 23 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 23 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 23) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 23) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 8380417).toInt = 8380417 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 8380417 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8380417) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8380417) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.reduce32, reduce32, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def caddq (__xal_var_a : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61And ((_root_.MlDsaNttExtracted.AlienNative.sign_mask __xal_var_a)) ((_root_.Int64.ofInt ((8380417 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: caddq outside total auto-bridge fragment]

def freeze (__xal_var_a : _root_.Int64) : _root_.Int64 :=
  (_root_.MlDsaNttExtracted.AlienNative.caddq (_root_.MlDsaNttExtracted.AlienNative.reduce32 __xal_var_a))

-- [unbridged: manual conditional AVal bridge required; reason: freeze outside total auto-bridge fragment]

def power_high (__xal_var_r : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61ShrLit ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_r) ((_root_.Int64.ofInt ((4095 : _root_.Int)))))) 13)

theorem power_high_aval_bridge (__xal_var_r : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_r) :
    _root_.MlDsaNttExtracted.power_high (_root_.AlienTypedPrelude.aOfI64 __xal_var_r) = _root_.AlienTypedPrelude.aOfI64 (power_high __xal_var_r) := by
  have _he0 : (_root_.Int64.ofInt 4095).toInt = 4095 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4095 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4095) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4095) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 13).toInt = 13 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 13 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 13) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 13) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.power_high, power_high, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def power_low (__xal_var_r : _root_.Int64) (__xal_var_hi : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_r) ((_root_.AlienTypedPrelude.aFx61ShlLit (__xal_var_hi) 13)))

theorem power_low_aval_bridge (__xal_var_r : _root_.Int64) (__xal_var_hi : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_r) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_hi) :
    _root_.MlDsaNttExtracted.power_low (_root_.AlienTypedPrelude.aOfI64 __xal_var_r) (_root_.AlienTypedPrelude.aOfI64 __xal_var_hi) = _root_.AlienTypedPrelude.aOfI64 (power_low __xal_var_r __xal_var_hi) := by
  have _he0 : (_root_.Int64.ofInt 13).toInt = 13 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 13 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 13) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 13) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.power_low, power_low, _hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def power2_round (__xal_var_r : _root_.Int64) : Parts :=
  (Parts.mk (_root_.MlDsaNttExtracted.AlienNative.power_high __xal_var_r) (_root_.MlDsaNttExtracted.AlienNative.power_low __xal_var_r (_root_.MlDsaNttExtracted.AlienNative.power_high __xal_var_r)))

-- [unbridged: manual conditional AVal bridge required; reason: power2_round outside total auto-bridge fragment]

def raw_high (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  let __xal_var_a := (_root_.AlienTypedPrelude.aFx61ShlLit (__xal_var_gamma2) 1); let __xal_var_x := (_root_.AlienTypedPrelude.aFx61Add (__xal_var_r) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_gamma2) ((_root_.Int64.ofInt ((1 : _root_.Int))))))); let __xal_var_m := (if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_gamma2) ((_root_.Int64.ofInt ((95232 : _root_.Int)))))) then ((22550 : _root_.Int)) else ((8200 : _root_.Int))); let __xal_var_h := (_root_.AlienTypedPrelude.aFx61ShrLit ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_x) ((_root_.Int64.ofInt (__xal_var_m))))) 32); (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_h) ((_root_.MlDsaNttExtracted.AlienNative.sign_mask (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_h) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) (__xal_var_a))) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_x) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: raw_high outside total auto-bridge fragment]

def high_modulus (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_gamma2) ((_root_.Int64.ofInt ((95232 : _root_.Int)))))) then ((44 : _root_.Int)) else ((16 : _root_.Int)))))

theorem high_modulus_aval_bridge (__xal_var_gamma2 : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_gamma2) :
    _root_.MlDsaNttExtracted.high_modulus (_root_.AlienTypedPrelude.aOfI64 __xal_var_gamma2) = _root_.AlienTypedPrelude.aOfI64 (high_modulus __xal_var_gamma2) := by
  have _he0 : (_root_.Int64.ofInt 95232).toInt = 95232 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 95232 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 95232) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 95232) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 44).toInt = 44 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 44 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 44) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 44) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.MlDsaNttExtracted.high_modulus, high_modulus, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def high_bits (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  let __xal_var_h := (_root_.MlDsaNttExtracted.AlienNative.raw_high __xal_var_r __xal_var_gamma2); (_root_.AlienTypedPrelude.aFx61And (__xal_var_h) ((_root_.AlienTypedPrelude.aFx61Xor ((_root_.Int64.ofInt (((-1) : _root_.Int)))) ((_root_.MlDsaNttExtracted.AlienNative.eq_mask __xal_var_h (_root_.MlDsaNttExtracted.AlienNative.high_modulus __xal_var_gamma2))))))

-- [unbridged: manual conditional AVal bridge required; reason: high_bits outside total auto-bridge fragment]

def low_bits (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  let __xal_var_h := (_root_.MlDsaNttExtracted.AlienNative.raw_high __xal_var_r __xal_var_gamma2); (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_r) ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_h) ((_root_.AlienTypedPrelude.aFx61ShlLit (__xal_var_gamma2) 1)))))) ((_root_.MlDsaNttExtracted.AlienNative.eq_mask __xal_var_h (_root_.MlDsaNttExtracted.AlienNative.high_modulus __xal_var_gamma2))))

-- [unbridged: manual conditional AVal bridge required; reason: low_bits outside total auto-bridge fragment]

def decompose (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : Parts :=
  (Parts.mk (_root_.MlDsaNttExtracted.AlienNative.high_bits __xal_var_r __xal_var_gamma2) (_root_.MlDsaNttExtracted.AlienNative.low_bits __xal_var_r __xal_var_gamma2))

-- [unbridged: manual conditional AVal bridge required; reason: decompose outside total auto-bridge fragment]

def make_hint (__xal_var_z : _root_.Int64) (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61And ((_root_.Int64.ofInt ((1 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Xor ((_root_.Int64.ofInt (((-1) : _root_.Int)))) ((_root_.MlDsaNttExtracted.AlienNative.eq_mask (_root_.MlDsaNttExtracted.AlienNative.high_bits __xal_var_r __xal_var_gamma2) (_root_.MlDsaNttExtracted.AlienNative.high_bits (_root_.MlDsaNttExtracted.AlienNative.freeze (_root_.AlienTypedPrelude.aFx61Add (__xal_var_r) (__xal_var_z))) __xal_var_gamma2))))))

-- [unbridged: manual conditional AVal bridge required; reason: make_hint outside total auto-bridge fragment]

def use_hint (__xal_var_h : _root_.Int64) (__xal_var_r : _root_.Int64) (__xal_var_gamma2 : _root_.Int64) : _root_.Int64 :=
  let __xal_var_m := (_root_.MlDsaNttExtracted.AlienNative.high_modulus __xal_var_gamma2); let __xal_var_d := (_root_.AlienTypedPrelude.aFx61Add ((_root_.Int64.ofInt ((1 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.MlDsaNttExtracted.AlienNative.sign_mask (_root_.AlienTypedPrelude.aFx61Sub ((_root_.MlDsaNttExtracted.AlienNative.low_bits __xal_var_r __xal_var_gamma2)) ((_root_.Int64.ofInt ((1 : _root_.Int))))))) 1))); let __xal_var_x := (_root_.AlienTypedPrelude.aFx61Add ((_root_.MlDsaNttExtracted.AlienNative.high_bits __xal_var_r __xal_var_gamma2)) ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_h) (__xal_var_d)))); (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_x) ((_root_.AlienTypedPrelude.aFx61And ((_root_.MlDsaNttExtracted.AlienNative.sign_mask __xal_var_x)) (__xal_var_m))))) ((_root_.AlienTypedPrelude.aFx61And ((_root_.MlDsaNttExtracted.AlienNative.eq_mask __xal_var_x __xal_var_m)) (__xal_var_m))))

-- [unbridged: manual conditional AVal bridge required; reason: use_hint outside total auto-bridge fragment]

def norm_step (__xal_var_m : _root_.Int64) (__xal_var_x : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  let __xal_var_s := (_root_.MlDsaNttExtracted.AlienNative.sign_mask __xal_var_x); let __xal_var_ax := (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Xor (__xal_var_x) (__xal_var_s))) (__xal_var_s)); (_root_.AlienTypedPrelude.aFx61Or (__xal_var_m) ((_root_.MlDsaNttExtracted.AlienNative.sign_mask (_root_.AlienTypedPrelude.aFx61Sub ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_b) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) (__xal_var_ax)))))

-- [unbridged: manual conditional AVal bridge required; reason: norm_step outside total auto-bridge fragment]

def reject_combine (__xal_var_mz : _root_.Int64) (__xal_var_mr : _root_.Int64) (__xal_var_mt : _root_.Int64) (__xal_var_w : _root_.Int64) (__xal_var_omega : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61Or (__xal_var_mz) (__xal_var_mr))) ((_root_.AlienTypedPrelude.aFx61Or (__xal_var_mt) ((_root_.MlDsaNttExtracted.AlienNative.sign_mask (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_omega) (__xal_var_w)))))))

-- [unbridged: manual conditional AVal bridge required; reason: reject_combine outside total auto-bridge fragment]

-- [alien-lean --typed] omitted MlDsaNttExtracted.AlienNative.hint_row_strict_p: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted MlDsaNttExtracted.AlienNative.zero_tail: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted MlDsaNttExtracted.AlienNative.hint_scan_code: unclassified or mutual recursive loop
end AlienNative

end MlDsaNttExtracted
