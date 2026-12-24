-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace MlKemNttExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

inductive ResultOption (a : Type) where
  | result_none : ResultOption a
  | result_some (val : a) : ResultOption a
  deriving Repr, DecidableEq

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

structure CryptoSha3Xof where
  st : List UInt8
  rate : Int
  fresh : Bool
  out : List UInt8
  deriving Repr, DecidableEq

@[simp] def crypto_sha3_make_xof (__xal_var_st : AVal) (__xal_var_rate : AVal) (__xal_var_fresh : AVal) (__xal_var_out : AVal) : AVal := (aGuardTy (aIsStr __xal_var_st) __xal_var_st (aGuard (aIn61 __xal_var_rate) (aGuardTy (aIsStr __xal_var_out) __xal_var_out (AVal.vec [AVal.sym "__struct_crypto_sha3/xof", __xal_var_st, __xal_var_rate, __xal_var_fresh, __xal_var_out]))))
@[simp] def crypto_sha3_xof_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_crypto_sha3/xof", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def crypto_sha3_xof_st (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def crypto_sha3_xof_with_st (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def crypto_sha3_xof_rate (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def crypto_sha3_xof_with_rate (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def crypto_sha3_xof_fresh (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aVecRef v (AVal.int 3))
@[simp] def crypto_sha3_xof_with_fresh (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aVecSet v (AVal.int 3) nv)
@[simp] def crypto_sha3_xof_out (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def crypto_sha3_xof_with_out (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_crypto_sha3/xof" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 4) nv))

/-- Alien type: Int -/
def crypto_mlkem_ntt_mlkem_q : AVal :=
  (aRet61 (AVal.int 3329))

def crypto_mlkem_ntt_mlkem_q_int : Int :=
  3329

@[simp] def crypto_mlkem_ntt_mlkem_q_typed : Int :=
  3329

/-- Alien type: (a : Int) -> Int -/
def crypto_mlkem_ntt_montgomery_reduce (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (let __xal_var__95__95_mg_95_1_95_ma := __xal_var_a; (let __xal_var__95__95_mg_95_1_95_mt := (aFxSub (aFxXor (aFxAnd (aFxMul __xal_var__95__95_mg_95_1_95_ma (AVal.int 62209)) (AVal.int 65535)) (AVal.int 32768)) (AVal.int 32768)); (aFxShr (aFxSub __xal_var__95__95_mg_95_1_95_ma (aFxMul __xal_var__95__95_mg_95_1_95_mt (AVal.int 3329))) (AVal.int 16))))))

def crypto_mlkem_ntt_montgomery_reduce_int (__xal_var_a : Int) : Int :=
  (let __xal_var__95__95_mg_95_1_95_ma := __xal_var_a; (let __xal_var__95__95_mg_95_1_95_mt := (aFxSubInt (aFxXorInt (aFxAndInt (aFxMulInt __xal_var__95__95_mg_95_1_95_ma 62209) 65535) 32768) 32768); (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_1_95_ma (aFxMulInt __xal_var__95__95_mg_95_1_95_mt 3329)) 16)))

@[simp] def crypto_mlkem_ntt_montgomery_reduce_typed (__xal_var_a : Int) : Int :=
  (let __xal_var__95__95_mg_95_1_95_ma := __xal_var_a; (let __xal_var__95__95_mg_95_1_95_mt := (aFxSubInt (aFxXorInt (aFxAndInt (aFxMulInt __xal_var__95__95_mg_95_1_95_ma 62209) 65535) 32768) 32768); (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_1_95_ma (aFxMulInt __xal_var__95__95_mg_95_1_95_mt 3329)) 16)))

/-- Alien type: (a : Int) -> Int -/
def crypto_mlkem_ntt_barrett_reduce (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (let __xal_var__95__95_mg_95_2_95_ba := __xal_var_a; (let __xal_var__95__95_mg_95_2_95_bt := (aFxShr (aFxAdd (aFxMul __xal_var__95__95_mg_95_2_95_ba (AVal.int 20159)) (AVal.int 33554432)) (AVal.int 26)); (aFxSub __xal_var__95__95_mg_95_2_95_ba (aFxMul __xal_var__95__95_mg_95_2_95_bt (AVal.int 3329)))))))

def crypto_mlkem_ntt_barrett_reduce_int (__xal_var_a : Int) : Int :=
  (let __xal_var__95__95_mg_95_2_95_ba := __xal_var_a; (let __xal_var__95__95_mg_95_2_95_bt := (aFxShrInt (aFxAddInt (aFxMulInt __xal_var__95__95_mg_95_2_95_ba 20159) 33554432) 26); (aFxSubInt __xal_var__95__95_mg_95_2_95_ba (aFxMulInt __xal_var__95__95_mg_95_2_95_bt 3329))))

@[simp] def crypto_mlkem_ntt_barrett_reduce_typed (__xal_var_a : Int) : Int :=
  (let __xal_var__95__95_mg_95_2_95_ba := __xal_var_a; (let __xal_var__95__95_mg_95_2_95_bt := (aFxShrInt (aFxAddInt (aFxMulInt __xal_var__95__95_mg_95_2_95_ba 20159) 33554432) 26); (aFxSubInt __xal_var__95__95_mg_95_2_95_ba (aFxMulInt __xal_var__95__95_mg_95_2_95_bt 3329))))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def crypto_mlkem_ntt_fqmul (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (let __xal_var__95__95_mg_95_3_95_ma := (aFxMul __xal_var_a __xal_var_b); (let __xal_var__95__95_mg_95_3_95_mt := (aFxSub (aFxXor (aFxAnd (aFxMul __xal_var__95__95_mg_95_3_95_ma (AVal.int 62209)) (AVal.int 65535)) (AVal.int 32768)) (AVal.int 32768)); (aFxShr (aFxSub __xal_var__95__95_mg_95_3_95_ma (aFxMul __xal_var__95__95_mg_95_3_95_mt (AVal.int 3329))) (AVal.int 16)))))))

def crypto_mlkem_ntt_fqmul_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var__95__95_mg_95_3_95_ma := (aFxMulInt __xal_var_a __xal_var_b); (let __xal_var__95__95_mg_95_3_95_mt := (aFxSubInt (aFxXorInt (aFxAndInt (aFxMulInt __xal_var__95__95_mg_95_3_95_ma 62209) 65535) 32768) 32768); (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_3_95_ma (aFxMulInt __xal_var__95__95_mg_95_3_95_mt 3329)) 16)))

@[simp] def crypto_mlkem_ntt_fqmul_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var__95__95_mg_95_3_95_ma := (aFxMulInt __xal_var_a __xal_var_b); (let __xal_var__95__95_mg_95_3_95_mt := (aFxSubInt (aFxXorInt (aFxAndInt (aFxMulInt __xal_var__95__95_mg_95_3_95_ma 62209) 65535) 32768) 32768); (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_3_95_ma (aFxMulInt __xal_var__95__95_mg_95_3_95_mt 3329)) 16)))

/-- Alien type: (x : Int) -> (d : Int) -> Int -/
def crypto_mlkem_ntt_compress_d (__xal_var_x : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_d) (aRet61 (aFxAnd (aFxShr (aFxMul (aFxAdd (aFxShl __xal_var_x __xal_var_d) (AVal.int 1664)) (AVal.int 330282857)) (AVal.int 40)) (aFxSub (aFxShl (AVal.int 1) __xal_var_d) (AVal.int 1))))))

def crypto_mlkem_ntt_compress_d_int (__xal_var_x : Int) (__xal_var_d : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxMulInt (aFxAddInt (aFxShlInt __xal_var_x __xal_var_d) 1664) 330282857) 40) (aFxSubInt (aFxShlInt 1 __xal_var_d) 1))

@[simp] def crypto_mlkem_ntt_compress_d_typed (__xal_var_x : Int) (__xal_var_d : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxMulInt (aFxAddInt (aFxShlInt __xal_var_x __xal_var_d) 1664) 330282857) 40) (aFxSubInt (aFxShlInt 1 __xal_var_d) 1))

/-- Alien type: (y : Int) -> (d : Int) -> Int -/
def crypto_mlkem_ntt_decompress_d (__xal_var_y : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_d) (aRet61 (aFxShr (aFxAdd (aFxMul __xal_var_y (AVal.int 3329)) (aFxShl (AVal.int 1) (aFxSub __xal_var_d (AVal.int 1)))) __xal_var_d))))

def crypto_mlkem_ntt_decompress_d_int (__xal_var_y : Int) (__xal_var_d : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_y 3329) (aFxShlInt 1 (aFxSubInt __xal_var_d 1))) __xal_var_d)

@[simp] def crypto_mlkem_ntt_decompress_d_typed (__xal_var_y : Int) (__xal_var_d : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_y 3329) (aFxShlInt 1 (aFxSubInt __xal_var_d 1))) __xal_var_d)

end MlKemNttExtracted
