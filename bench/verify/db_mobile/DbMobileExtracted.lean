-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace DbMobileExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure Hlc where
  ms : Int
  counter : Int
  deriving Repr, DecidableEq

@[simp] def make_hlc (__xal_var_ms : AVal) (__xal_var_counter : AVal) : AVal := (aGuard (aIn64 __xal_var_ms) (aGuard (aIn64 __xal_var_counter) (AVal.rawStruct 0 "__struct_hlc" [__xal_var_ms, __xal_var_counter])))
@[simp] def hlc_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_hlc" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def hlc_ms (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def hlc_with_ms (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def hlc_counter (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def hlc_with_counter (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

structure Regver where
  hlc : Int
  replica : Int
  deriving Repr, DecidableEq

@[simp] def make_regver (__xal_var_hlc : AVal) (__xal_var_replica : AVal) : AVal := (aGuard (aIn64 __xal_var_hlc) (aGuard (aIn64 __xal_var_replica) (AVal.rawStruct 0 "__struct_regver" [__xal_var_hlc, __xal_var_replica])))
@[simp] def regver_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_regver" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def regver_hlc (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def regver_with_hlc (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def regver_replica (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def regver_with_replica (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

inductive Liveness where
  | livealive : Liveness
  | livedeleted : Liveness
  deriving Repr, DecidableEq

structure Livereg where
  ver : Regver
  state : Liveness
  deriving Repr, DecidableEq

@[simp] def make_livereg (__xal_var_ver : AVal) (__xal_var_state : AVal) : AVal := (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_var_ver) __xal_var_ver (aGuardTy ((fun __xal_v => aIsDataTag "__data_8:liveness:livealive" __xal_v || aIsDataTag "__data_8:liveness:livedeleted" __xal_v) __xal_var_state) __xal_var_state (AVal.vec [AVal.sym "__struct_livereg", __xal_var_ver, __xal_var_state])))
@[simp] def livereg_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_livereg", _, _] => aTrue
  | _ => AVal.nil
@[simp] def livereg_ver (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def livereg_with_ver (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) v) v (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def livereg_state (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy ((fun __xal_v => aIsDataTag "__data_8:liveness:livealive" __xal_v || aIsDataTag "__data_8:liveness:livedeleted" __xal_v) __xal_ret) __xal_ret __xal_ret))
@[simp] def livereg_with_state (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) v) v (aGuardTy ((fun __xal_v => aIsDataTag "__data_8:liveness:livealive" __xal_v || aIsDataTag "__data_8:liveness:livedeleted" __xal_v) nv) nv (aVecSet v (AVal.int 2) nv))

structure Rowdigest where
  hi60 : Int
  lo60 : Int
  deriving Repr, DecidableEq

@[simp] def make_rowdigest (__xal_var_hi60 : AVal) (__xal_var_lo60 : AVal) : AVal := (aGuard (aIn64 __xal_var_hi60) (aGuard (aIn64 __xal_var_lo60) (AVal.rawStruct 0 "__struct_rowdigest" [__xal_var_hi60, __xal_var_lo60])))
@[simp] def rowdigest_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_rowdigest" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def rowdigest_hi60 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def rowdigest_with_hi60 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def rowdigest_lo60 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def rowdigest_with_lo60 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

structure Mixedkey where
  hi31 : Int
  lo30 : Int
  deriving Repr, DecidableEq

@[simp] def make_mixedkey (__xal_var_hi31 : AVal) (__xal_var_lo30 : AVal) : AVal := (aGuard (aIn64 __xal_var_hi31) (aGuard (aIn64 __xal_var_lo30) (AVal.rawStruct 0 "__struct_mixedkey" [__xal_var_hi31, __xal_var_lo30])))
@[simp] def mixedkey_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_mixedkey" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def mixedkey_hi31 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def mixedkey_with_hi31 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def mixedkey_lo30 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def mixedkey_with_lo30 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

/-- Alien type: Int -/
def dbm_u60_max : AVal :=
  (aRet61 (AVal.int 1152921504606846975))

def dbm_u60_max_int : Int :=
  1152921504606846975

@[simp] def dbm_u60_max_typed : Int :=
  1152921504606846975

/-- Alien type: Int -/
def dbm_i61_max : AVal :=
  (aRet61 (AVal.int 1152921504606846975))

def dbm_i61_max_int : Int :=
  1152921504606846975

@[simp] def dbm_i61_max_typed : Int :=
  1152921504606846975

/-- Alien type: Int -/
def dbm_i61_min : AVal :=
  (aRet61 (aSub (AVal.int (-1152921504606846975)) (AVal.int 1)))

def dbm_i61_min_int : Int :=
  ((-1152921504606846975) - 1)

@[simp] def dbm_i61_min_typed : Int :=
  ((-1152921504606846975) - 1)

/-- Alien type: (n : Int) -> Bool -/
def dbm_u60_valid_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n dbm_u60_max) else AVal.nil))

@[simp] def dbm_u60_valid_p_typed (__xal_var_n : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_n) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_n) <= (aFxWrap dbm_u60_max_typed))) else false)

/-- Alien type: Int -/
def hlc_ceiling_ms : AVal :=
  (aRet61 (AVal.int 17523466567680))

def hlc_ceiling_ms_int : Int :=
  17523466567680

@[simp] def hlc_ceiling_ms_typed : Int :=
  17523466567680

/-- Alien type: Int -/
def hlc_max_counter : AVal :=
  (aRet61 (AVal.int 65535))

def hlc_max_counter_int : Int :=
  65535

@[simp] def hlc_max_counter_typed : Int :=
  65535

/-- Alien type: Int -/
def hlc_default_max_skew_ms : AVal :=
  (aRet61 (AVal.int 86400000))

def hlc_default_max_skew_ms_int : Int :=
  86400000

@[simp] def hlc_default_max_skew_ms_typed : Int :=
  86400000

/-- Alien type: Hlc -/
def hlc_zero : AVal :=
  (let __xal_ret := (make_hlc (AVal.int 0) (AVal.int 0)); (aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) __xal_ret) __xal_ret __xal_ret))

@[simp] def hlc_zero_typed : Hlc :=
  (Hlc.mk 0 0)

/-- Alien type: (h : Hlc) -> Bool -/
def hlc_valid_p (__xal_var_h : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) __xal_var_h) __xal_var_h ((fun __xal_var_ms __xal_var_c => (if aTruth (aFxGe __xal_var_ms (AVal.int 0)) then (if aTruth (aFxLt __xal_var_ms hlc_ceiling_ms) then (if aTruth (aFxGe __xal_var_c (AVal.int 0)) then (aFxLe __xal_var_c hlc_max_counter) else AVal.nil) else AVal.nil) else AVal.nil)) (hlc_ms __xal_var_h) (hlc_counter __xal_var_h)))

/-- Alien type: (a0 : Int) -> (a1 : Int) -> (b0 : Int) -> (b1 : Int) -> Int -/
def cmp_pair (__xal_var_a0 : AVal) (__xal_var_a1 : AVal) (__xal_var_b0 : AVal) (__xal_var_b1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a0) (aGuard (aIn61 __xal_var_a1) (aGuard (aIn61 __xal_var_b0) (aGuard (aIn61 __xal_var_b1) (aRet61 (if aTruth (aFxLt __xal_var_a0 __xal_var_b0) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_a0 __xal_var_b0) then (AVal.int 1) else (if aTruth (aFxLt __xal_var_a1 __xal_var_b1) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_a1 __xal_var_b1) then (AVal.int 1) else (AVal.int 0))))))))))

@[simp] def cmp_pair_typed (__xal_var_a0 : Int) (__xal_var_a1 : Int) (__xal_var_b0 : Int) (__xal_var_b1 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a0) < (aFxWrap __xal_var_b0) then (-1) else (if _h : (aFxWrap __xal_var_a0) > (aFxWrap __xal_var_b0) then 1 else (if _h : (aFxWrap __xal_var_a1) < (aFxWrap __xal_var_b1) then (-1) else (if _h : (aFxWrap __xal_var_a1) > (aFxWrap __xal_var_b1) then 1 else 0))))

/-- Alien type: (a : Hlc) -> (b : Hlc) -> Int -/
def hlc_cmp (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_hlc" 2) __xal_var_b) __xal_var_b (aRet61 (cmp_pair (hlc_ms __xal_var_a) (hlc_counter __xal_var_a) (hlc_ms __xal_var_b) (hlc_counter __xal_var_b)))))

@[simp] def hlc_cmp_typed (__xal_var_a : Hlc) (__xal_var_b : Hlc) : Int :=
  (cmp_pair_typed __xal_var_a.ms __xal_var_a.counter __xal_var_b.ms __xal_var_b.counter)

/-- Alien type: Regver -/
def regver_bottom : AVal :=
  (let __xal_ret := (make_regver (AVal.int 0) (AVal.int 0)); (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_ret) __xal_ret __xal_ret))

@[simp] def regver_bottom_typed : Regver :=
  (Regver.mk 0 0)

/-- Alien type: (v : Regver) -> Bool -/
def regver_bottom_p (__xal_var_v : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_var_v) __xal_var_v (if aTruth (aFxEq (regver_hlc __xal_var_v) (AVal.int 0)) then (aFxEq (regver_replica __xal_var_v) (AVal.int 0)) else AVal.nil))

/-- Alien type: (a : Regver) -> (b : Regver) -> Int -/
def regver_cmp (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_regver" 2) __xal_var_b) __xal_var_b (aRet61 (cmp_pair (regver_hlc __xal_var_a) (regver_replica __xal_var_a) (regver_hlc __xal_var_b) (regver_replica __xal_var_b)))))

@[simp] def regver_cmp_typed (__xal_var_a : Regver) (__xal_var_b : Regver) : Int :=
  (cmp_pair_typed __xal_var_a.hlc __xal_var_a.replica __xal_var_b.hlc __xal_var_b.replica)

/-- Alien type: (l : Liveness) -> Int -/
def liveness_rank (__xal_var_l : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_8:liveness:livealive" __xal_v || aIsDataTag "__data_8:liveness:livedeleted" __xal_v) __xal_var_l) __xal_var_l (aRet61 (let __xal_m := __xal_var_l; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_8:liveness:livealive")) (aUnmodelled "match:150-12-290-272112618-3132591160-3505687144-440615314" __xal_m)) then (AVal.int 0) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_8:liveness:livedeleted")) (aUnmodelled "match:152-12-8-1362535342-3304002804-3108267622-2279441230" __xal_m)) then (AVal.int 1) else AVal.nil)))))

@[simp] def liveness_rank_typed (__xal_var_l : Liveness) : Int :=
  (match __xal_var_l with | .livealive => 0 | .livedeleted => 1)

/-- Alien type: Livereg -/
def livereg_bottom : AVal :=
  (let __xal_ret := (make_livereg regver_bottom ((AVal.vec [AVal.err "__data_8:liveness:livealive"]))); (aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) __xal_ret) __xal_ret __xal_ret))

@[simp] def livereg_bottom_typed : Livereg :=
  (Livereg.mk regver_bottom_typed Liveness.livealive)

/-- Alien type: (a : Livereg) -> (b : Livereg) -> Livereg -/
def live_reg_join (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) __xal_var_b) __xal_var_b (let __xal_ret := (let __xal_var_vc := (regver_cmp (livereg_ver __xal_var_a) (livereg_ver __xal_var_b)); (if aTruth (aFxGt __xal_var_vc (AVal.int 0)) then __xal_var_a else (if aTruth (aFxLt __xal_var_vc (AVal.int 0)) then __xal_var_b else (if aTruth (aFxGe (liveness_rank (livereg_state __xal_var_a)) (liveness_rank (livereg_state __xal_var_b))) then __xal_var_a else __xal_var_b)))); (aGuardTy ((aIsBoxedStruct "__struct_livereg" 2) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: Rowdigest -/
def rowdigest_zero : AVal :=
  (let __xal_ret := (make_rowdigest (AVal.int 0) (AVal.int 0)); (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_ret) __xal_ret __xal_ret))

@[simp] def rowdigest_zero_typed : Rowdigest :=
  (Rowdigest.mk 0 0)

/-- Alien type: (a : Rowdigest) -> (b : Rowdigest) -> Rowdigest -/
def digest_xor (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_var_b) __xal_var_b (let __xal_ret := (make_rowdigest (aFxXor (rowdigest_hi60 __xal_var_a) (rowdigest_hi60 __xal_var_b)) (aFxXor (rowdigest_lo60 __xal_var_a) (rowdigest_lo60 __xal_var_b))); (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (a : Rowdigest) -> (b : Rowdigest) -> Bool -/
def digest_eq (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_rowdigest" 2) __xal_var_b) __xal_var_b (if aTruth (aFxEq (rowdigest_hi60 __xal_var_a) (rowdigest_hi60 __xal_var_b)) then (aFxEq (rowdigest_lo60 __xal_var_a) (rowdigest_lo60 __xal_var_b)) else AVal.nil)))

/-- Alien type: (hi31 : Int) -> (lo30 : Int) -> (m2 : Int) -> (m1 : Int) -> (m0 : Int) -> Mixedkey -/
def mul_mod_2p61 (__xal_var_hi31 : AVal) (__xal_var_lo30 : AVal) (__xal_var_m2 : AVal) (__xal_var_m1 : AVal) (__xal_var_m0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi31) (aGuard (aIn61 __xal_var_lo30) (aGuard (aIn61 __xal_var_m2) (aGuard (aIn61 __xal_var_m1) (aGuard (aIn61 __xal_var_m0) (let __xal_ret := (let __xal_var_a0 := (aFxAnd __xal_var_lo30 (AVal.int 1048575)); (let __xal_var_a1 := (aFxOr (aFxShr __xal_var_lo30 (AVal.int 20)) (aFxShl (aFxAnd __xal_var_hi31 (AVal.int 1023)) (AVal.int 10))); (let __xal_var_a2 := (aFxShr __xal_var_hi31 (AVal.int 10)); (let __xal_var_p0 := (aFxMul __xal_var_a0 __xal_var_m0); (let __xal_var_r0 := (aFxAnd __xal_var_p0 (AVal.int 1048575)); (let __xal_var_c0 := (aFxShr __xal_var_p0 (AVal.int 20)); (let __xal_var_p1 := (aFxAdd __xal_var_c0 (aFxAdd (aFxMul __xal_var_a0 __xal_var_m1) (aFxMul __xal_var_a1 __xal_var_m0))); (let __xal_var_r1 := (aFxAnd __xal_var_p1 (AVal.int 1048575)); (let __xal_var_c1 := (aFxShr __xal_var_p1 (AVal.int 20)); (let __xal_var_p2 := (aFxAdd __xal_var_c1 (aFxAdd (aFxMul __xal_var_a0 __xal_var_m2) (aFxAdd (aFxMul __xal_var_a1 __xal_var_m1) (aFxMul __xal_var_a2 __xal_var_m0)))); (let __xal_var_b60 := (aFxAnd (aFxXor (aFxAnd __xal_var_a1 __xal_var_m2) (aFxAnd __xal_var_a2 __xal_var_m1)) (AVal.int 1)); (let __xal_var_r2 := (aFxAnd (aFxAdd __xal_var_p2 (aFxShl __xal_var_b60 (AVal.int 20))) (AVal.int 2097151)); (let __xal_var_out_45_lo30 := (aFxOr __xal_var_r0 (aFxShl (aFxAnd __xal_var_r1 (AVal.int 1023)) (AVal.int 20))); (let __xal_var_out_45_hi31 := (aFxOr (aFxShr __xal_var_r1 (AVal.int 10)) (aFxShl __xal_var_r2 (AVal.int 10))); (make_mixedkey __xal_var_out_45_hi31 __xal_var_out_45_lo30))))))))))))))); (aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) __xal_ret) __xal_ret __xal_ret)))))))

def mul_mod_2p61_typed (__xal_var_hi31 : Int) (__xal_var_lo30 : Int) (__xal_var_m2 : Int) (__xal_var_m1 : Int) (__xal_var_m0 : Int) : Mixedkey :=
  (let __xal_var_a0 := (aFxAndInt __xal_var_lo30 1048575); (let __xal_var_a1 := (aFxOrInt (aFxShrInt __xal_var_lo30 20) (aFxShlInt (aFxAndInt __xal_var_hi31 1023) 10)); (let __xal_var_a2 := (aFxShrInt __xal_var_hi31 10); (let __xal_var_p0 := (aFxMulInt __xal_var_a0 __xal_var_m0); (let __xal_var_r0 := (aFxAndInt __xal_var_p0 1048575); (let __xal_var_c0 := (aFxShrInt __xal_var_p0 20); (let __xal_var_p1 := (aFxAddInt __xal_var_c0 (aFxAddInt (aFxMulInt __xal_var_a0 __xal_var_m1) (aFxMulInt __xal_var_a1 __xal_var_m0))); (let __xal_var_r1 := (aFxAndInt __xal_var_p1 1048575); (let __xal_var_c1 := (aFxShrInt __xal_var_p1 20); (let __xal_var_p2 := (aFxAddInt __xal_var_c1 (aFxAddInt (aFxMulInt __xal_var_a0 __xal_var_m2) (aFxAddInt (aFxMulInt __xal_var_a1 __xal_var_m1) (aFxMulInt __xal_var_a2 __xal_var_m0)))); (let __xal_var_b60 := (aFxAndInt (aFxXorInt (aFxAndInt __xal_var_a1 __xal_var_m2) (aFxAndInt __xal_var_a2 __xal_var_m1)) 1); (let __xal_var_r2 := (aFxAndInt (aFxAddInt __xal_var_p2 (aFxShlInt __xal_var_b60 20)) 2097151); (let __xal_var_out_45_lo30 := (aFxOrInt __xal_var_r0 (aFxShlInt (aFxAndInt __xal_var_r1 1023) 20)); (let __xal_var_out_45_hi31 := (aFxOrInt (aFxShrInt __xal_var_r1 10) (aFxShlInt __xal_var_r2 10)); (Mixedkey.mk __xal_var_out_45_hi31 __xal_var_out_45_lo30)))))))))))))))

/-- Alien type: (mk : Mixedkey) -> Mixedkey -/
def xorshr31 (__xal_var_mk : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) __xal_var_mk) __xal_var_mk (let __xal_ret := ((fun __xal_var_hi __xal_var_lo => (make_mixedkey __xal_var_hi (aFxXor __xal_var_lo (aFxShr __xal_var_hi (AVal.int 1))))) (mixedkey_hi31 __xal_var_mk) (mixedkey_lo30 __xal_var_mk)); (aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (a : Mixedkey) -> (b : Mixedkey) -> Int -/
def mixedkey_cmp (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_mixedkey" 2) __xal_var_b) __xal_var_b (aRet61 (cmp_pair (mixedkey_hi31 __xal_var_a) (mixedkey_lo30 __xal_var_a) (mixedkey_hi31 __xal_var_b) (mixedkey_lo30 __xal_var_b)))))

@[simp] def mixedkey_cmp_typed (__xal_var_a : Mixedkey) (__xal_var_b : Mixedkey) : Int :=
  (cmp_pair_typed __xal_var_a.hi31 __xal_var_a.lo30 __xal_var_b.hi31 __xal_var_b.lo30)

/-- Alien type: Int -/
def fpt_leaf_max : AVal :=
  (aRet61 (AVal.int 64))

def fpt_leaf_max_int : Int :=
  64

@[simp] def fpt_leaf_max_typed : Int :=
  64

/-- Alien type: Int -/
def fpt_merge_max : AVal :=
  (aRet61 (AVal.int 32))

def fpt_merge_max_int : Int :=
  32

@[simp] def fpt_merge_max_typed : Int :=
  32

/-- Alien type: Int -/
def fpt_max_depth : AVal :=
  (aRet61 (AVal.int 16))

def fpt_max_depth_int : Int :=
  16

@[simp] def fpt_max_depth_typed : Int :=
  16

/-- Alien type: Int -/
def adml_version : AVal :=
  (aRet61 (AVal.int 1))

def adml_version_int : Int :=
  1

@[simp] def adml_version_typed : Int :=
  1

/-- Alien type: Int -/
def adml_header_bytes : AVal :=
  (aRet61 (AVal.int 36))

def adml_header_bytes_int : Int :=
  36

@[simp] def adml_header_bytes_typed : Int :=
  36

/-- Alien type: Int -/
def adml_frame_overhead : AVal :=
  (aRet61 (AVal.int 24))

def adml_frame_overhead_int : Int :=
  24

@[simp] def adml_frame_overhead_typed : Int :=
  24

/-- Alien type: Int -/
def adml_max_frame_bytes : AVal :=
  (aRet61 (AVal.int 3670016))

def adml_max_frame_bytes_int : Int :=
  3670016

@[simp] def adml_max_frame_bytes_typed : Int :=
  3670016

/-- Alien type: Int -/
def adml_max_log_bytes : AVal :=
  (aRet61 (AVal.int 16777216))

def adml_max_log_bytes_int : Int :=
  16777216

@[simp] def adml_max_log_bytes_typed : Int :=
  16777216

/-- Alien type: Int -/
def adml_op_write : AVal :=
  (aRet61 (AVal.int 1))

def adml_op_write_int : Int :=
  1

@[simp] def adml_op_write_typed : Int :=
  1

/-- Alien type: Int -/
def adml_op_migrate : AVal :=
  (aRet61 (AVal.int 2))

def adml_op_migrate_int : Int :=
  2

@[simp] def adml_op_migrate_typed : Int :=
  2

/-- Alien type: Int -/
def adml_op_sync_merge : AVal :=
  (aRet61 (AVal.int 3))

def adml_op_sync_merge_int : Int :=
  3

@[simp] def adml_op_sync_merge_typed : Int :=
  3

/-- Alien type: Int -/
def adml_op_group : AVal :=
  (aRet61 (AVal.int 4))

def adml_op_group_int : Int :=
  4

@[simp] def adml_op_group_typed : Int :=
  4

/-- Alien type: Int -/
def adml_op_checkpoint_marker : AVal :=
  (aRet61 (AVal.int 5))

def adml_op_checkpoint_marker_int : Int :=
  5

@[simp] def adml_op_checkpoint_marker_typed : Int :=
  5

/-- Alien type: (op : Int) -> Bool -/
def adml_op_valid_p (__xal_var_op : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (if aTruth (aFxGe __xal_var_op adml_op_write) then (aFxLe __xal_var_op adml_op_checkpoint_marker) else AVal.nil))

@[simp] def adml_op_valid_p_typed (__xal_var_op : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_op) >= (aFxWrap adml_op_write_typed) then (decide ((aFxWrap __xal_var_op) <= (aFxWrap adml_op_checkpoint_marker_typed))) else false)

/-- Alien type: Int -/
def admp_version : AVal :=
  (aRet61 (AVal.int 1))

def admp_version_int : Int :=
  1

@[simp] def admp_version_typed : Int :=
  1

/-- Alien type: Int -/
def admp_header_bytes : AVal :=
  (aRet61 (AVal.int 16))

def admp_header_bytes_int : Int :=
  16

@[simp] def admp_header_bytes_typed : Int :=
  16

/-- Alien type: Int -/
def admp_min_bytes : AVal :=
  (aRet61 (AVal.int 21))

def admp_min_bytes_int : Int :=
  21

@[simp] def admp_min_bytes_typed : Int :=
  21

/-- Alien type: Int -/
def admq_max_bytes : AVal :=
  (aRet61 (AVal.int 16777216))

def admq_max_bytes_int : Int :=
  16777216

@[simp] def admq_max_bytes_typed : Int :=
  16777216

/-- Alien type: Int -/
def admr_max_bytes : AVal :=
  (aRet61 (AVal.int 4194304))

def admr_max_bytes_int : Int :=
  4194304

@[simp] def admr_max_bytes_typed : Int :=
  4194304

/-- Alien type: Int -/
def admp_max_depth : AVal :=
  (aRet61 (AVal.int 8))

def admp_max_depth_int : Int :=
  8

@[simp] def admp_max_depth_typed : Int :=
  8

/-- Alien type: Int -/
def admp_max_list_items : AVal :=
  (aRet61 (AVal.int 65536))

def admp_max_list_items_int : Int :=
  65536

@[simp] def admp_max_list_items_typed : Int :=
  65536

/-- Alien type: Int -/
def admp_value_charge : AVal :=
  (aRet61 (AVal.int 64))

def admp_value_charge_int : Int :=
  64

@[simp] def admp_value_charge_typed : Int :=
  64

/-- Alien type: Int -/
def admp_slot_charge : AVal :=
  (aRet61 (AVal.int 32))

def admp_slot_charge_int : Int :=
  32

@[simp] def admp_slot_charge_typed : Int :=
  32

/-- Alien type: Int -/
def admp_max_heap_bytes : AVal :=
  (aRet61 (AVal.int 25165824))

def admp_max_heap_bytes_int : Int :=
  25165824

@[simp] def admp_max_heap_bytes_typed : Int :=
  25165824

/-- Alien type: Int -/
def admp_max_total_bytes : AVal :=
  (aRet61 (AVal.int 35651584))

def admp_max_total_bytes_int : Int :=
  35651584

@[simp] def admp_max_total_bytes_typed : Int :=
  35651584

/-- Alien type: Int -/
def admp_wasm_total_cap : AVal :=
  (aRet61 (AVal.int 12582912))

def admp_wasm_total_cap_int : Int :=
  12582912

@[simp] def admp_wasm_total_cap_typed : Int :=
  12582912

/-- Alien type: (raw_len : Int) -> (caller_budget : Int) -> Int -/
def admq_wasm_budget (__xal_var_raw_45_len : AVal) (__xal_var_caller_45_budget : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_len) (aGuard (aIn61 __xal_var_caller_45_budget) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_raw_45_len (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_caller_45_budget (AVal.int 0))) then (AVal.int 0) else (let __xal_var_rem := (aFxSub admp_wasm_total_cap __xal_var_raw_45_len); (let __xal_var_cap := (if aTruth (aFxLt __xal_var_rem (AVal.int 0)) then (AVal.int 0) else __xal_var_rem); (if aTruth (aFxLt __xal_var_caller_45_budget __xal_var_cap) then __xal_var_caller_45_budget else __xal_var_cap)))))))

@[simp] def admq_wasm_budget_typed (__xal_var_raw_45_len : Int) (__xal_var_caller_45_budget : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_raw_45_len) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_caller_45_budget) < (aFxWrap 0)))) then 0 else (let __xal_var_rem := (aFxSubInt admp_wasm_total_cap_typed __xal_var_raw_45_len); (let __xal_var_cap := (if _h : (aFxWrap __xal_var_rem) < (aFxWrap 0) then 0 else __xal_var_rem); (if _h : (aFxWrap __xal_var_caller_45_budget) < (aFxWrap __xal_var_cap) then __xal_var_caller_45_budget else __xal_var_cap))))

/-- Alien type: (op : Int) -> Bool -/
def admq_op_valid_p (__xal_var_op : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (let __xal_or := (if aTruth (aFxGe __xal_var_op (AVal.int 1)) then (aFxLe __xal_var_op (AVal.int 10)) else AVal.nil); if aTruth __xal_or then __xal_or else (let __xal_or := (if aTruth (aFxGe __xal_var_op (AVal.int 16)) then (aFxLe __xal_var_op (AVal.int 21)) else AVal.nil); if aTruth __xal_or then __xal_or else (let __xal_or := (if aTruth (aFxGe __xal_var_op (AVal.int 32)) then (aFxLe __xal_var_op (AVal.int 34)) else AVal.nil); if aTruth __xal_or then __xal_or else (let __xal_or := (if aTruth (aFxGe __xal_var_op (AVal.int 48)) then (aFxLe __xal_var_op (AVal.int 52)) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_op (AVal.int 64)) then (aFxLe __xal_var_op (AVal.int 72)) else AVal.nil))))))

def admq_op_valid_p_typed (__xal_var_op : Int) : Bool :=
  ((((((decide ((aFxWrap __xal_var_op) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_op) <= (aFxWrap 10)))) || ((decide ((aFxWrap __xal_var_op) >= (aFxWrap 16))) && (decide ((aFxWrap __xal_var_op) <= (aFxWrap 21))))) || ((decide ((aFxWrap __xal_var_op) >= (aFxWrap 32))) && (decide ((aFxWrap __xal_var_op) <= (aFxWrap 34))))) || ((decide ((aFxWrap __xal_var_op) >= (aFxWrap 48))) && (decide ((aFxWrap __xal_var_op) <= (aFxWrap 52))))) || ((decide ((aFxWrap __xal_var_op) >= (aFxWrap 64))) && (decide ((aFxWrap __xal_var_op) <= (aFxWrap 72)))))

/-- Alien type: (status : Int) -> Bool -/
def admr_status_valid_p (__xal_var_status : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_status) (if aTruth (aFxGe __xal_var_status (AVal.int 0)) then (aFxLt __xal_var_status (AVal.int 65536)) else AVal.nil))

@[simp] def admr_status_valid_p_typed (__xal_var_status : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_status) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_status) < (aFxWrap 65536))))

/-- Alien type: Int -/
def admit_max_frame_bytes : AVal :=
  (aRet61 (AVal.int 3670016))

def admit_max_frame_bytes_int : Int :=
  3670016

@[simp] def admit_max_frame_bytes_typed : Int :=
  3670016

/-- Alien type: Int -/
def admit_max_staged_txns : AVal :=
  (aRet61 (AVal.int 64))

def admit_max_staged_txns_int : Int :=
  64

@[simp] def admit_max_staged_txns_typed : Int :=
  64

/-- Alien type: Int -/
def admit_max_staged_bytes : AVal :=
  (aRet61 (AVal.int 4194304))

def admit_max_staged_bytes_int : Int :=
  4194304

@[simp] def admit_max_staged_bytes_typed : Int :=
  4194304

/-- Alien type: Int -/
def admit_normal_max_frame : AVal :=
  (aRet61 (AVal.int 262144))

def admit_normal_max_frame_int : Int :=
  262144

@[simp] def admit_normal_max_frame_typed : Int :=
  262144

/-- Alien type: Int -/
def admit_normal_window_bytes : AVal :=
  (aRet61 (AVal.int 1048576))

def admit_normal_window_bytes_int : Int :=
  1048576

@[simp] def admit_normal_window_bytes_typed : Int :=
  1048576

/-- Alien type: Int -/
def admit_normal_window_txns : AVal :=
  (aRet61 (AVal.int 256))

def admit_normal_window_txns_int : Int :=
  256

@[simp] def admit_normal_window_txns_typed : Int :=
  256

/-- Alien type: Int -/
def admit_log_rotate_bytes : AVal :=
  (aRet61 (AVal.int 8388608))

def admit_log_rotate_bytes_int : Int :=
  8388608

@[simp] def admit_log_rotate_bytes_typed : Int :=
  8388608

/-- Alien type: Int -/
def admit_log_hard_bytes : AVal :=
  (aRet61 (AVal.int 16777216))

def admit_log_hard_bytes_int : Int :=
  16777216

@[simp] def admit_log_hard_bytes_typed : Int :=
  16777216

/-- Alien type: Int -/
def admit_max_op_logs : AVal :=
  (aRet61 (AVal.int 12))

def admit_max_op_logs_int : Int :=
  12

@[simp] def admit_max_op_logs_typed : Int :=
  12

/-- Alien type: Int -/
def admit_max_total_logs : AVal :=
  (aRet61 (AVal.int 16))

def admit_max_total_logs_int : Int :=
  16

@[simp] def admit_max_total_logs_typed : Int :=
  16

/-- Alien type: Int -/
def admit_max_segs : AVal :=
  (aRet61 (AVal.int 448))

def admit_max_segs_int : Int :=
  448

@[simp] def admit_max_segs_typed : Int :=
  448

/-- Alien type: Int -/
def admit_max_table_rows : AVal :=
  (aRet61 (AVal.int 2147483647))

def admit_max_table_rows_int : Int :=
  2147483647

@[simp] def admit_max_table_rows_typed : Int :=
  2147483647

/-- Alien type: Int -/
def admit_search_delta_docs : AVal :=
  (aRet61 (AVal.int 4096))

def admit_search_delta_docs_int : Int :=
  4096

@[simp] def admit_search_delta_docs_typed : Int :=
  4096

/-- Alien type: Int -/
def admit_search_delta_bytes : AVal :=
  (aRet61 (AVal.int 4194304))

def admit_search_delta_bytes_int : Int :=
  4194304

@[simp] def admit_search_delta_bytes_typed : Int :=
  4194304

/-- Alien type: Int -/
def admit_manifest_slot_bytes : AVal :=
  (aRet61 (AVal.int 65536))

def admit_manifest_slot_bytes_int : Int :=
  65536

@[simp] def admit_manifest_slot_bytes_typed : Int :=
  65536

/-- Alien type: Int -/
def admit_rotation_overhead : AVal :=
  (aRet61 (AVal.int 69632))

def admit_rotation_overhead_int : Int :=
  69632

@[simp] def admit_rotation_overhead_typed : Int :=
  69632

/-- Alien type: (ckpt_sz : Int) -> (avail_post : Int) -> (gross_drop : Int) -> Int -/
def fresh_ckpt_net_gain (__xal_var_ckpt_45_sz : AVal) (__xal_var_avail_45_post : AVal) (__xal_var_gross_45_drop : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ckpt_45_sz) (aGuard (aIn61 __xal_var_avail_45_post) (aGuard (aIn61 __xal_var_gross_45_drop) (aRet61 (if aTruth (if aTruth (aFxLe __xal_var_ckpt_45_sz __xal_var_avail_45_post) then (aFxGt __xal_var_gross_45_drop __xal_var_ckpt_45_sz) else AVal.nil) then (aFxSub __xal_var_gross_45_drop __xal_var_ckpt_45_sz) else (AVal.int 0))))))

@[simp] def fresh_ckpt_net_gain_typed (__xal_var_ckpt_45_sz : Int) (__xal_var_avail_45_post : Int) (__xal_var_gross_45_drop : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_ckpt_45_sz) <= (aFxWrap __xal_var_avail_45_post))) && (decide ((aFxWrap __xal_var_gross_45_drop) > (aFxWrap __xal_var_ckpt_45_sz)))) then (aFxSubInt __xal_var_gross_45_drop __xal_var_ckpt_45_sz) else 0)

/-- Alien type: Int -/
def sync_proto_version : AVal :=
  (aRet61 (AVal.int 1))

def sync_proto_version_int : Int :=
  1

@[simp] def sync_proto_version_typed : Int :=
  1

/-- Alien type: Int -/
def sync_max_tables : AVal :=
  (aRet61 (AVal.int 256))

def sync_max_tables_int : Int :=
  256

@[simp] def sync_max_tables_typed : Int :=
  256

/-- Alien type: Int -/
def sync_max_batch_items : AVal :=
  (aRet61 (AVal.int 16))

def sync_max_batch_items_int : Int :=
  16

@[simp] def sync_max_batch_items_typed : Int :=
  16

/-- Alien type: Int -/
def sync_max_slice_keys : AVal :=
  (aRet61 (AVal.int 64))

def sync_max_slice_keys_int : Int :=
  64

@[simp] def sync_max_slice_keys_typed : Int :=
  64

/-- Alien type: Int -/
def sync_max_msg_rows : AVal :=
  (aRet61 (AVal.int 10000))

def sync_max_msg_rows_int : Int :=
  10000

@[simp] def sync_max_msg_rows_typed : Int :=
  10000

/-- Alien type: Int -/
def sync_max_row_bytes : AVal :=
  (aRet61 (AVal.int 2621440))

def sync_max_row_bytes_int : Int :=
  2621440

@[simp] def sync_max_row_bytes_typed : Int :=
  2621440

/-- Alien type: Int -/
def sync_max_fp_keys : AVal :=
  (aRet61 (AVal.int 4096))

def sync_max_fp_keys_int : Int :=
  4096

@[simp] def sync_max_fp_keys_typed : Int :=
  4096

/-- Alien type: Int -/
def sync_max_passes : AVal :=
  (aRet61 (AVal.int 4))

def sync_max_passes_int : Int :=
  4

@[simp] def sync_max_passes_typed : Int :=
  4

end DbMobileExtracted
