-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace ZstdFseExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure ZstdFseFse where
  log : Int
  tab : List Int
  deriving Repr, DecidableEq

@[simp] def zstd_fse_make_fse (__xal_var_log : AVal) (__xal_var_tab : AVal) : AVal := (aGuard (aIn61 __xal_var_log) (aGuardTy (aIsI64Vec __xal_var_tab) __xal_var_tab (AVal.vec [AVal.sym "__struct_zstd_fse/fse", __xal_var_log, __xal_var_tab])))
@[simp] def zstd_fse_fse_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_fse/fse", _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_fse_fse_log (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_fse_fse_with_log (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_fse_fse_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_fse_fse_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_fse/fse" 2) v) v (aGuardTy (aIsI64Vec nv) nv (aVecSet v (AVal.int 2) nv))

structure ZstdHuffHuff where
  depth : Int
  tab : List Int
  tab2 : AVal
  meta2 : AVal
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_huff (__xal_var_depth : AVal) (__xal_var_tab : AVal) (__xal_var_tab2 : AVal) (__xal_var_meta2 : AVal) : AVal := (aGuard (aIn61 __xal_var_depth) (aGuardTy (aIsI32Vec __xal_var_tab) __xal_var_tab (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab2) __xal_var_tab2 (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_var_meta2) __xal_var_meta2 (AVal.vec [AVal.sym "__struct_zstd_huff/huff", __xal_var_depth, __xal_var_tab, __xal_var_tab2, __xal_var_meta2])))))
@[simp] def zstd_huff_huff_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/huff", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_huff_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_huff_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_huff_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsI32Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsI32Vec nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_huff_tab2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_huff_huff_meta2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_meta2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsU8VecLen 2048) nv) nv (aVecSet v (AVal.int 4) nv))

structure ZstdHuffQuadend where
  a : Int
  c : Int
  d : Int
  e : Int
  end_v : Int
  left : Int
  last : Int
  depth : Int
  mask : Int
  orig : List Int
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_quadend (__xal_var_a : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) (__xal_var_e : AVal) (__xal_var_end : AVal) (__xal_var_left : AVal) (__xal_var_last : AVal) (__xal_var_depth : AVal) (__xal_var_mask : AVal) (__xal_var_orig : AVal) : AVal := (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_left) (aGuard (aIn61 __xal_var_last) (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_mask) (aGuardTy (aIsI32Vec __xal_var_orig) __xal_var_orig (AVal.vec [AVal.sym "__struct_zstd_huff/quadend", __xal_var_a, __xal_var_c, __xal_var_d, __xal_var_e, __xal_var_end, __xal_var_left, __xal_var_last, __xal_var_depth, __xal_var_mask, __xal_var_orig])))))))))))
@[simp] def zstd_huff_quadend_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/quadend", _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_quadend_a (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_quadend_with_a (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_quadend_c (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def zstd_huff_quadend_with_c (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_quadend_d (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def zstd_huff_quadend_with_d (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_huff_quadend_e (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def zstd_huff_quadend_with_e (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def zstd_huff_quadend_end (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def zstd_huff_quadend_with_end (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def zstd_huff_quadend_left (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def zstd_huff_quadend_with_left (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def zstd_huff_quadend_last (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def zstd_huff_quadend_with_last (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def zstd_huff_quadend_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def zstd_huff_quadend_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))
@[simp] def zstd_huff_quadend_mask (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aRet61 (aVecRef v (AVal.int 9)))
@[simp] def zstd_huff_quadend_with_mask (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 9) nv))
@[simp] def zstd_huff_quadend_orig (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (let __xal_ret := (aVecRef v (AVal.int 10)); (aGuardTy (aIsI32Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_quadend_with_orig (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/quadend" 10) v) v (aGuardTy (aIsI32Vec nv) nv (aVecSet v (AVal.int 10) nv))

/-- Alien type: (entry : Int) -> Int -/
def zstd_fse_fse_symbol (__xal_var_entry : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_entry) (aRet61 (aFxAnd __xal_var_entry (AVal.int 255))))

def zstd_fse_fse_symbol_int (__xal_var_entry : Int) : Int :=
  (aFxAndInt __xal_var_entry 255)

@[simp] def zstd_fse_fse_symbol_typed (__xal_var_entry : Int) : Int :=
  (aFxAndInt __xal_var_entry 255)

/-- Alien type: (entry : Int) -> Int -/
def zstd_fse_fse_width (__xal_var_entry : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_entry) (aRet61 (aFxAnd (aFxShr __xal_var_entry (AVal.int 8)) (AVal.int 15))))

def zstd_fse_fse_width_int (__xal_var_entry : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_entry 8) 15)

@[simp] def zstd_fse_fse_width_typed (__xal_var_entry : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_entry 8) 15)

/-- Alien type: (entry : Int) -> Int -/
def zstd_fse_fse_base (__xal_var_entry : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_entry) (aRet61 (aFxShr __xal_var_entry (AVal.int 12))))

def zstd_fse_fse_base_int (__xal_var_entry : Int) : Int :=
  (aFxShrInt __xal_var_entry 12)

@[simp] def zstd_fse_fse_base_typed (__xal_var_entry : Int) : Int :=
  (aFxShrInt __xal_var_entry 12)

/-- Alien type: (x : Int) -> Int -/
def zstd_fse_literal_code (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (if aTruth (aFxLt __xal_var_x (AVal.int 16)) then (aFxShl __xal_var_x (AVal.int 5)) else (aAt (AVal.vec [(AVal.int 513), (AVal.int 577), (AVal.int 641), (AVal.int 705), (AVal.int 770), (AVal.int 898), (AVal.int 1027), (AVal.int 1283), (AVal.int 1540), (AVal.int 2054), (AVal.int 4103), (AVal.int 8200), (AVal.int 16393), (AVal.int 32778), (AVal.int 65547), (AVal.int 131084), (AVal.int 262157), (AVal.int 524302), (AVal.int 1048591), (AVal.int 2097168)]) (aFxSub __xal_var_x (AVal.int 16))))))

/-- Alien type: (x : Int) -> Int -/
def zstd_fse_match_code (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (if aTruth (aFxLt __xal_var_x (AVal.int 32)) then (aFxShl (aFxAdd __xal_var_x (AVal.int 3)) (AVal.int 5)) else (aAt (AVal.vec [(AVal.int 1121), (AVal.int 1185), (AVal.int 1249), (AVal.int 1313), (AVal.int 1378), (AVal.int 1506), (AVal.int 1635), (AVal.int 1891), (AVal.int 2148), (AVal.int 2660), (AVal.int 3173), (AVal.int 4199), (AVal.int 8296), (AVal.int 16489), (AVal.int 32874), (AVal.int 65643), (AVal.int 131180), (AVal.int 262253), (AVal.int 524398), (AVal.int 1048687), (AVal.int 2097264)]) (aFxSub __xal_var_x (AVal.int 32))))))

/-- Alien type: (width : Int) -> (base : Int) -> (code : Int) -> Int -/
def zstd_fse_pack_len_entry (__xal_var_width : AVal) (__xal_var_base : AVal) (__xal_var_code : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_code) (aRet61 (let __xal_var_ew := (aFxAnd __xal_var_code (AVal.int 31)); (let __xal_var_bl := (aFxShr __xal_var_code (AVal.int 5)); (let __xal_var_ew_45_mask := (aFxSub (aFxShl (AVal.int 1) __xal_var_ew) (AVal.int 1)); (let __xal_var_nw_45_mask := (aFxSub (aFxShl (AVal.int 1) __xal_var_width) (AVal.int 1)); (aFxOr __xal_var_width (aFxOr (aFxShl __xal_var_base (AVal.int 4)) (aFxOr (aFxShl __xal_var_ew (AVal.int 13)) (aFxOr (aFxShl __xal_var_bl (AVal.int 18)) (aFxOr (aFxShl __xal_var_ew_45_mask (AVal.int 35)) (aFxShl __xal_var_nw_45_mask (AVal.int 51)))))))))))))))

def zstd_fse_pack_len_entry_int (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  (let __xal_var_ew := (aFxAndInt __xal_var_code 31); (let __xal_var_bl := (aFxShrInt __xal_var_code 5); (let __xal_var_ew_45_mask := (aFxSubInt (aFxShlInt 1 __xal_var_ew) 1); (let __xal_var_nw_45_mask := (aFxSubInt (aFxShlInt 1 __xal_var_width) 1); (aFxOrInt __xal_var_width (aFxOrInt (aFxShlInt __xal_var_base 4) (aFxOrInt (aFxShlInt __xal_var_ew 13) (aFxOrInt (aFxShlInt __xal_var_bl 18) (aFxOrInt (aFxShlInt __xal_var_ew_45_mask 35) (aFxShlInt __xal_var_nw_45_mask 51))))))))))

@[simp] def zstd_fse_pack_len_entry_typed (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  (let __xal_var_ew := (aFxAndInt __xal_var_code 31); (let __xal_var_bl := (aFxShrInt __xal_var_code 5); (let __xal_var_ew_45_mask := (aFxSubInt (aFxShlInt 1 __xal_var_ew) 1); (let __xal_var_nw_45_mask := (aFxSubInt (aFxShlInt 1 __xal_var_width) 1); (aFxOrInt __xal_var_width (aFxOrInt (aFxShlInt __xal_var_base 4) (aFxOrInt (aFxShlInt __xal_var_ew 13) (aFxOrInt (aFxShlInt __xal_var_bl 18) (aFxOrInt (aFxShlInt __xal_var_ew_45_mask 35) (aFxShlInt __xal_var_nw_45_mask 51))))))))))

/-- Alien type: (ow : Int) -> (width : Int) -> (base : Int) -> Int -/
def zstd_fse_pack_off_entry (__xal_var_ow : AVal) (__xal_var_width : AVal) (__xal_var_base : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ow) (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aRet61 ((fun __xal_var_ob __xal_var_nw_45_mask => (aFxOr __xal_var_ow (aFxOr (aFxShl __xal_var_width (AVal.int 5)) (aFxOr (aFxShl __xal_var_base (AVal.int 9)) (aFxOr (aFxShl __xal_var_ob (AVal.int 18)) (aFxShl __xal_var_nw_45_mask (AVal.int 50))))))) (aFxShl (AVal.int 1) __xal_var_ow) (aFxSub (aFxShl (AVal.int 1) __xal_var_width) (AVal.int 1)))))))

def zstd_fse_pack_off_entry_int (__xal_var_ow : Int) (__xal_var_width : Int) (__xal_var_base : Int) : Int :=
  ((fun __xal_var_ob __xal_var_nw_45_mask => (aFxOrInt __xal_var_ow (aFxOrInt (aFxShlInt __xal_var_width 5) (aFxOrInt (aFxShlInt __xal_var_base 9) (aFxOrInt (aFxShlInt __xal_var_ob 18) (aFxShlInt __xal_var_nw_45_mask 50)))))) (aFxShlInt 1 __xal_var_ow) (aFxSubInt (aFxShlInt 1 __xal_var_width) 1))

@[simp] def zstd_fse_pack_off_entry_typed (__xal_var_ow : Int) (__xal_var_width : Int) (__xal_var_base : Int) : Int :=
  (let __xal_pb_0 := (aFxShlInt 1 __xal_var_ow); (let __xal_pb_1 := (aFxSubInt (aFxShlInt 1 __xal_var_width) 1); (let __xal_var_ob := __xal_pb_0; (let __xal_var_nw_45_mask := __xal_pb_1; (aFxOrInt __xal_var_ow (aFxOrInt (aFxShlInt __xal_var_width 5) (aFxOrInt (aFxShlInt __xal_var_base 9) (aFxOrInt (aFxShlInt __xal_var_ob 18) (aFxShlInt __xal_var_nw_45_mask 50)))))))))

/-- Alien type: (ow : Int) -> (width : Int) -> (base : Int) -> Int -/
def zstd_fse_pack_off_1280 (__xal_var_ow : AVal) (__xal_var_width : AVal) (__xal_var_base : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ow) (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aRet61 (let __xal_var_pow18 := (AVal.vec [(AVal.int 262144), (AVal.int 524288), (AVal.int 1048576), (AVal.int 2097152), (AVal.int 4194304), (AVal.int 8388608), (AVal.int 16777216), (AVal.int 33554432), (AVal.int 67108864), (AVal.int 134217728), (AVal.int 268435456), (AVal.int 536870912), (AVal.int 1073741824), (AVal.int 2147483648), (AVal.int 4294967296), (AVal.int 8589934592), (AVal.int 17179869184), (AVal.int 34359738368), (AVal.int 68719476736), (AVal.int 137438953472), (AVal.int 274877906944), (AVal.int 549755813888), (AVal.int 1099511627776), (AVal.int 2199023255552), (AVal.int 4398046511104), (AVal.int 8796093022208), (AVal.int 17592186044416), (AVal.int 35184372088832), (AVal.int 70368744177664), (AVal.int 140737488355328), (AVal.int 281474976710656), (AVal.int 562949953421312)]); (aFxOr (aFxAdd __xal_var_ow __xal_var_width) (aFxOr (aFxShl __xal_var_width (AVal.int 6)) (aFxOr (aFxShl __xal_var_base (AVal.int 10)) (aVecRef __xal_var_pow18 (aFxAnd __xal_var_ow (AVal.int 31)))))))))))

/-- Alien type: (width : Int) -> (base : Int) -> (code : Int) -> Int -/
def zstd_fse_pack_len_1280 (__xal_var_width : AVal) (__xal_var_base : AVal) (__xal_var_code : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_code) (aRet61 ((fun __xal_var_ew __xal_var_bl => (aFxOr (aFxAdd __xal_var_width __xal_var_ew) (aFxOr (aFxShl __xal_var_width (AVal.int 5)) (aFxOr (aFxShl __xal_var_ew (AVal.int 9)) (aFxOr (aFxShl __xal_var_base (AVal.int 14)) (aFxShl __xal_var_bl (AVal.int 23))))))) (aFxAnd __xal_var_code (AVal.int 31)) (aFxShr __xal_var_code (AVal.int 5)))))))

def zstd_fse_pack_len_1280_int (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  ((fun __xal_var_ew __xal_var_bl => (aFxOrInt (aFxAddInt __xal_var_width __xal_var_ew) (aFxOrInt (aFxShlInt __xal_var_width 5) (aFxOrInt (aFxShlInt __xal_var_ew 9) (aFxOrInt (aFxShlInt __xal_var_base 14) (aFxShlInt __xal_var_bl 23)))))) (aFxAndInt __xal_var_code 31) (aFxShrInt __xal_var_code 5))

@[simp] def zstd_fse_pack_len_1280_typed (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  (let __xal_pb_0 := (aFxAndInt __xal_var_code 31); (let __xal_pb_1 := (aFxShrInt __xal_var_code 5); (let __xal_var_ew := __xal_pb_0; (let __xal_var_bl := __xal_pb_1; (aFxOrInt (aFxAddInt __xal_var_width __xal_var_ew) (aFxOrInt (aFxShlInt __xal_var_width 5) (aFxOrInt (aFxShlInt __xal_var_ew 9) (aFxOrInt (aFxShlInt __xal_var_base 14) (aFxShlInt __xal_var_bl 23)))))))))

/-- Alien type: (sym : Int) -> (kind : Int) -> Int -/
def zstd_fse_decorate_entry_1280 (__xal_var_sym : AVal) (__xal_var_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sym) (aGuard (aIn61 __xal_var_kind) (aRet61 (if aTruth (aFxEq __xal_var_kind (AVal.int 0)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 36))) then (AVal.int 0) else (zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code __xal_var_sym))) else (if aTruth (aFxEq __xal_var_kind (AVal.int 1)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 32))) then (AVal.int 0) else (zstd_fse_pack_off_1280 __xal_var_sym (AVal.int 0) (AVal.int 0))) else (if aTruth (aFxEq __xal_var_kind (AVal.int 2)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 53))) then (AVal.int 0) else (zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code __xal_var_sym))) else (AVal.int 0)))))))

/-- Alien type: (entry : Int) -> (sym : Int) -> (kind : Int) -> Int -/
def zstd_fse_decorate_entry (__xal_var_entry : AVal) (__xal_var_sym : AVal) (__xal_var_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_entry) (aGuard (aIn61 __xal_var_sym) (aGuard (aIn61 __xal_var_kind) (aRet61 ((fun __xal_var_w __xal_var_b => (if aTruth (aFxEq __xal_var_kind (AVal.int 0)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 36))) then (AVal.int 0) else (zstd_fse_pack_len_entry __xal_var_w __xal_var_b (zstd_fse_literal_code __xal_var_sym))) else (if aTruth (aFxEq __xal_var_kind (AVal.int 1)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 32))) then (AVal.int 0) else (zstd_fse_pack_off_entry __xal_var_sym __xal_var_w __xal_var_b)) else (if aTruth (aFxEq __xal_var_kind (AVal.int 2)) then (if aTruth (let __xal_or := (aFxLt __xal_var_sym (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_sym (AVal.int 53))) then (AVal.int 0) else (zstd_fse_pack_len_entry __xal_var_w __xal_var_b (zstd_fse_match_code __xal_var_sym))) else __xal_var_entry)))) (aFxAnd (zstd_fse_fse_width __xal_var_entry) (AVal.int 15)) (aFxAnd (zstd_fse_fse_base __xal_var_entry) (AVal.int 511)))))))

/-- Alien type: (size : Int) -> Int -/
def zstd_fse_fse_spread_step (__xal_var_size : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_size) (aRet61 (aFxAdd (aFxAdd (aFxShr __xal_var_size (AVal.int 1)) (aFxShr __xal_var_size (AVal.int 3))) (AVal.int 3))))

def zstd_fse_fse_spread_step_int (__xal_var_size : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxShrInt __xal_var_size 1) (aFxShrInt __xal_var_size 3)) 3)

@[simp] def zstd_fse_fse_spread_step_typed (__xal_var_size : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxShrInt __xal_var_size 1) (aFxShrInt __xal_var_size 3)) 3)

/-- Alien type: AVal -/
def zstd_fse_len_code_1280_vec : AVal :=
  (let __xal_ret := (AVal.vec [(AVal.int 0), (AVal.int 8388608), (AVal.int 16777216), (AVal.int 25165824), (AVal.int 33554432), (AVal.int 41943040), (AVal.int 50331648), (AVal.int 58720256), (AVal.int 67108864), (AVal.int 75497472), (AVal.int 83886080), (AVal.int 92274688), (AVal.int 100663296), (AVal.int 109051904), (AVal.int 117440512), (AVal.int 125829120), (AVal.int 134218241), (AVal.int 150995457), (AVal.int 167772673), (AVal.int 184549889), (AVal.int 201327618), (AVal.int 234882050), (AVal.int 268436995), (AVal.int 335545859), (AVal.int 402655236), (AVal.int 536873990), (AVal.int 1073745415), (AVal.int 2147487752), (AVal.int 4294971913), (AVal.int 8589939722), (AVal.int 17179874827), (AVal.int 34359744524), (AVal.int 68719483405), (AVal.int 137438960654), (AVal.int 274877914639), (AVal.int 549755822096), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 25165824), (AVal.int 33554432), (AVal.int 41943040), (AVal.int 50331648), (AVal.int 58720256), (AVal.int 67108864), (AVal.int 75497472), (AVal.int 83886080), (AVal.int 92274688), (AVal.int 100663296), (AVal.int 109051904), (AVal.int 117440512), (AVal.int 125829120), (AVal.int 134217728), (AVal.int 142606336), (AVal.int 150994944), (AVal.int 159383552), (AVal.int 167772160), (AVal.int 176160768), (AVal.int 184549376), (AVal.int 192937984), (AVal.int 201326592), (AVal.int 209715200), (AVal.int 218103808), (AVal.int 226492416), (AVal.int 234881024), (AVal.int 243269632), (AVal.int 251658240), (AVal.int 260046848), (AVal.int 268435456), (AVal.int 276824064), (AVal.int 285212672), (AVal.int 293601793), (AVal.int 310379009), (AVal.int 327156225), (AVal.int 343933441), (AVal.int 360711170), (AVal.int 394265602), (AVal.int 427820547), (AVal.int 494929411), (AVal.int 562038788), (AVal.int 696256516), (AVal.int 830474757), (AVal.int 1098911239), (AVal.int 2172653576), (AVal.int 4320137737), (AVal.int 8615105546), (AVal.int 17205040651), (AVal.int 34384910348), (AVal.int 68744649229), (AVal.int 137464126478), (AVal.int 274903080463), (AVal.int 549780987920), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0)]); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))

/-- Alien type: (kind : Int) -> Int -/
def zstd_fse_max_log_for_kind (__xal_var_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aRet61 (if aTruth (aFxEq __xal_var_kind (AVal.int (-1))) then (AVal.int 15) else (if aTruth (aFxEq __xal_var_kind (AVal.int 1)) then (AVal.int 8) else (if aTruth (let __xal_or := (aFxEq __xal_var_kind (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_kind (AVal.int 2))) then (AVal.int 9) else (AVal.int (-1)))))))

@[simp] def zstd_fse_max_log_for_kind_typed (__xal_var_kind : Int) : Int :=
  (if _h : (aFxWrap __xal_var_kind) = (aFxWrap (-1)) then 15 else (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 1) then 8 else (if _h : ((decide ((aFxWrap __xal_var_kind) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_kind) = (aFxWrap 2)))) then 9 else (-1))))

/-- Alien type: (kind : Int) -> (symbols : Int) -> Bool -/
def zstd_fse_valid_fse_kind_p (__xal_var_kind : AVal) (__xal_var_symbols : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aGuard (aIn61 __xal_var_symbols) (if aTruth (aFxEq __xal_var_kind (AVal.int (-1))) then (if aTruth (aFxGe __xal_var_symbols (AVal.int 1)) then (aFxLe __xal_var_symbols (AVal.int 256)) else AVal.nil) else (if aTruth (aFxEq __xal_var_kind (AVal.int 0)) then (if aTruth (aFxGe __xal_var_symbols (AVal.int 1)) then (aFxLe __xal_var_symbols (AVal.int 36)) else AVal.nil) else (if aTruth (aFxEq __xal_var_kind (AVal.int 1)) then (if aTruth (aFxGe __xal_var_symbols (AVal.int 1)) then (aFxLe __xal_var_symbols (AVal.int 32)) else AVal.nil) else (if aTruth (aFxEq __xal_var_kind (AVal.int 2)) then (if aTruth (aFxGe __xal_var_symbols (AVal.int 1)) then (aFxLe __xal_var_symbols (AVal.int 53)) else AVal.nil) else AVal.nil))))))

def zstd_fse_valid_fse_kind_p_typed (__xal_var_kind : Int) (__xal_var_symbols : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_kind) = (aFxWrap (-1)) then ((decide ((aFxWrap __xal_var_symbols) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_symbols) <= (aFxWrap 256)))) else (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 0) then ((decide ((aFxWrap __xal_var_symbols) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_symbols) <= (aFxWrap 36)))) else (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 1) then ((decide ((aFxWrap __xal_var_symbols) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_symbols) <= (aFxWrap 32)))) else (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 2) then ((decide ((aFxWrap __xal_var_symbols) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_symbols) <= (aFxWrap 53)))) else false))))

/-- Alien type: (kind : Int) -> AVal -/
def zstd_fse_default_raw_vec (__xal_var_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (let __xal_ret := (if aTruth (aFxEq __xal_var_kind (AVal.int 0)) then (AVal.vec [(AVal.int 1024), (AVal.int 66560), (AVal.int 132353), (AVal.int 1283), (AVal.int 1284), (AVal.int 1286), (AVal.int 1287), (AVal.int 1289), (AVal.int 1290), (AVal.int 1292), (AVal.int 1550), (AVal.int 1296), (AVal.int 1298), (AVal.int 1299), (AVal.int 1301), (AVal.int 1302), (AVal.int 1304), (AVal.int 132377), (AVal.int 1306), (AVal.int 1563), (AVal.int 1565), (AVal.int 1567), (AVal.int 132096), (AVal.int 1025), (AVal.int 1282), (AVal.int 132356), (AVal.int 1285), (AVal.int 132359), (AVal.int 1288), (AVal.int 132362), (AVal.int 1291), (AVal.int 1549), (AVal.int 132368), (AVal.int 1297), (AVal.int 132371), (AVal.int 1300), (AVal.int 132374), (AVal.int 1303), (AVal.int 1049), (AVal.int 66585), (AVal.int 132378), (AVal.int 1564), (AVal.int 1566), (AVal.int 197632), (AVal.int 66561), (AVal.int 132354), (AVal.int 132355), (AVal.int 132357), (AVal.int 132358), (AVal.int 132360), (AVal.int 132361), (AVal.int 132363), (AVal.int 132364), (AVal.int 1551), (AVal.int 132369), (AVal.int 132370), (AVal.int 132372), (AVal.int 132373), (AVal.int 132375), (AVal.int 132376), (AVal.int 1571), (AVal.int 1570), (AVal.int 1569), (AVal.int 1568)]) else (if aTruth (aFxEq __xal_var_kind (AVal.int 1)) then (AVal.vec [(AVal.int 1280), (AVal.int 1030), (AVal.int 1289), (AVal.int 1295), (AVal.int 1301), (AVal.int 1283), (AVal.int 1031), (AVal.int 1292), (AVal.int 1298), (AVal.int 1303), (AVal.int 1285), (AVal.int 1032), (AVal.int 1294), (AVal.int 1300), (AVal.int 1282), (AVal.int 66567), (AVal.int 1291), (AVal.int 1297), (AVal.int 1302), (AVal.int 1284), (AVal.int 66568), (AVal.int 1293), (AVal.int 1299), (AVal.int 1281), (AVal.int 66566), (AVal.int 1290), (AVal.int 1296), (AVal.int 1308), (AVal.int 1307), (AVal.int 1306), (AVal.int 1305), (AVal.int 1304)]) else (AVal.vec [(AVal.int 1536), (AVal.int 1025), (AVal.int 132354), (AVal.int 1283), (AVal.int 1285), (AVal.int 1286), (AVal.int 1288), (AVal.int 1546), (AVal.int 1549), (AVal.int 1552), (AVal.int 1555), (AVal.int 1558), (AVal.int 1561), (AVal.int 1564), (AVal.int 1567), (AVal.int 1569), (AVal.int 1571), (AVal.int 1573), (AVal.int 1575), (AVal.int 1577), (AVal.int 1579), (AVal.int 1581), (AVal.int 66561), (AVal.int 1026), (AVal.int 132355), (AVal.int 1284), (AVal.int 132358), (AVal.int 1287), (AVal.int 1545), (AVal.int 1548), (AVal.int 1551), (AVal.int 1554), (AVal.int 1557), (AVal.int 1560), (AVal.int 1563), (AVal.int 1566), (AVal.int 1568), (AVal.int 1570), (AVal.int 1572), (AVal.int 1574), (AVal.int 1576), (AVal.int 1578), (AVal.int 1580), (AVal.int 132097), (AVal.int 197633), (AVal.int 66562), (AVal.int 132356), (AVal.int 132357), (AVal.int 132359), (AVal.int 132360), (AVal.int 1547), (AVal.int 1550), (AVal.int 1553), (AVal.int 1556), (AVal.int 1559), (AVal.int 1562), (AVal.int 1565), (AVal.int 1588), (AVal.int 1587), (AVal.int 1586), (AVal.int 1585), (AVal.int 1584), (AVal.int 1583), (AVal.int 1582)]))); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: AVal -/
def zstd_fse_default_lut_1280_vec : AVal :=
  (let __xal_ret := (AVal.vec [(AVal.int 132), (AVal.int 262276), (AVal.int 8913061), (AVal.int 25165989), (AVal.int 33554597), (AVal.int 50331813), (AVal.int 58720421), (AVal.int 75497637), (AVal.int 83886245), (AVal.int 100663461), (AVal.int 117440710), (AVal.int 134218406), (AVal.int 167772838), (AVal.int 184550054), (AVal.int 234882215), (AVal.int 268437160), (AVal.int 402655401), (AVal.int 537398443), (AVal.int 1073745580), (AVal.int 2147487950), (AVal.int 8589939920), (AVal.int 34359744722), (AVal.int 524420), (AVal.int 8388740), (AVal.int 16777381), (AVal.int 34078885), (AVal.int 41943205), (AVal.int 59244709), (AVal.int 67109029), (AVal.int 84410533), (AVal.int 92274853), (AVal.int 109052102), (AVal.int 134742694), (AVal.int 150995622), (AVal.int 185074342), (AVal.int 201327783), (AVal.int 268961448), (AVal.int 335546024), (AVal.int 536874122), (AVal.int 537136266), (AVal.int 1074269868), (AVal.int 4294972111), (AVal.int 17179875025), (AVal.int 786564), (AVal.int 8650884), (AVal.int 17301669), (AVal.int 25690277), (AVal.int 42467493), (AVal.int 50856101), (AVal.int 67633317), (AVal.int 76021925), (AVal.int 92799141), (AVal.int 101187749), (AVal.int 125829318), (AVal.int 151519910), (AVal.int 168297126), (AVal.int 201852071), (AVal.int 235406503), (AVal.int 336070312), (AVal.int 403179689), (AVal.int 549755822294), (AVal.int 274877914837), (AVal.int 137438960852), (AVal.int 68719483603), (AVal.int 262469), (AVal.int 16777482), (AVal.int 134218062), (AVal.int 8589934932), (AVal.int 549755814234), (AVal.int 2097480), (AVal.int 33554699), (AVal.int 1073742161), (AVal.int 68719477079), (AVal.int 2199023255900), (AVal.int 8388938), (AVal.int 67109132), (AVal.int 4294967635), (AVal.int 274877907289), (AVal.int 1048903), (AVal.int 33571083), (AVal.int 536871248), (AVal.int 34359738710), (AVal.int 1099511628123), (AVal.int 4194633), (AVal.int 67125516), (AVal.int 2147483986), (AVal.int 137438953816), (AVal.int 524614), (AVal.int 16793866), (AVal.int 268435791), (AVal.int 17179869525), (AVal.int 70368744178017), (AVal.int 35184372089184), (AVal.int 17592186044767), (AVal.int 8796093022558), (AVal.int 4398046511453), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 25166022), (AVal.int 33554564), (AVal.int 42467493), (AVal.int 50331813), (AVal.int 67109029), (AVal.int 75497637), (AVal.int 92274853), (AVal.int 109052102), (AVal.int 134217926), (AVal.int 159383750), (AVal.int 184549574), (AVal.int 209715398), (AVal.int 234881222), (AVal.int 260047046), (AVal.int 285212870), (AVal.int 310379207), (AVal.int 343933639), (AVal.int 394265800), (AVal.int 494929609), (AVal.int 696256714), (AVal.int 1098911437), (AVal.int 4320137935), (AVal.int 33816708), (AVal.int 41943172), (AVal.int 50856101), (AVal.int 58720421), (AVal.int 76021925), (AVal.int 83886245), (AVal.int 100663494), (AVal.int 125829318), (AVal.int 150995142), (AVal.int 176160966), (AVal.int 201326790), (AVal.int 226492614), (AVal.int 251658438), (AVal.int 276824262), (AVal.int 293601991), (AVal.int 327156423), (AVal.int 360711368), (AVal.int 427820745), (AVal.int 562038986), (AVal.int 830474955), (AVal.int 2172653774), (AVal.int 34078852), (AVal.int 34340996), (AVal.int 42205316), (AVal.int 59244709), (AVal.int 67633317), (AVal.int 84410533), (AVal.int 92799141), (AVal.int 117440710), (AVal.int 142606534), (AVal.int 167772358), (AVal.int 192938182), (AVal.int 218104006), (AVal.int 243269830), (AVal.int 268435654), (AVal.int 549780988118), (AVal.int 274903080661), (AVal.int 137464126676), (AVal.int 68744649427), (AVal.int 34384910546), (AVal.int 17205040849), (AVal.int 8615105744), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0)]); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))

/-- Alien type: (rank1 : Int) -> (gap : Int) -> Bool -/
def zstd_huff_huff_gap_valid_p (__xal_var_rank1 : AVal) (__xal_var_gap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rank1) (aGuard (aIn61 __xal_var_gap) (if aTruth (aFxGe __xal_var_rank1 (AVal.int 2)) then (if aTruth (aFxEq (aFxAnd __xal_var_rank1 (AVal.int 1)) (AVal.int 0)) then (if aTruth (aFxGt __xal_var_gap (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_gap (aFxSub __xal_var_gap (AVal.int 1))) (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def zstd_huff_huff_gap_valid_p_typed (__xal_var_rank1 : Int) (__xal_var_gap : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_rank1) >= (aFxWrap 2))) && (decide ((aFxWrap (aFxAndInt __xal_var_rank1 1)) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_gap) > (aFxWrap 0)))) && (decide ((aFxWrap (aFxAndInt __xal_var_gap (aFxSubInt __xal_var_gap 1))) = (aFxWrap 0))))

/-- Alien type: (s1 : Int) -> (w1 : Int) -> (s2 : Int) -> (w2 : Int) -> Int -/
def zstd_huff_pack_tab2_entry (__xal_var_s1 : AVal) (__xal_var_w1 : AVal) (__xal_var_s2 : AVal) (__xal_var_w2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_w1) (aGuard (aIn61 __xal_var_s2) (aGuard (aIn61 __xal_var_w2) (aRet61 (let __xal_var_tot := (aFxAdd __xal_var_w1 __xal_var_w2); (if aTruth (aFxLe __xal_var_tot (AVal.int 11)) then (aFxOr __xal_var_s1 (aFxOr (aFxShl __xal_var_s2 (AVal.int 8)) (aFxOr (aFxShl __xal_var_tot (AVal.int 16)) (AVal.int 268435456)))) else (aFxOr __xal_var_s1 (aFxOr (aFxShl __xal_var_w1 (AVal.int 16)) (AVal.int 134217728))))))))))

def zstd_huff_pack_tab2_entry_int (__xal_var_s1 : Int) (__xal_var_w1 : Int) (__xal_var_s2 : Int) (__xal_var_w2 : Int) : Int :=
  (let __xal_var_tot := (aFxAddInt __xal_var_w1 __xal_var_w2); (if (aFxWrap __xal_var_tot) <= (aFxWrap 11) then (aFxOrInt __xal_var_s1 (aFxOrInt (aFxShlInt __xal_var_s2 8) (aFxOrInt (aFxShlInt __xal_var_tot 16) 268435456))) else (aFxOrInt __xal_var_s1 (aFxOrInt (aFxShlInt __xal_var_w1 16) 134217728))))

@[simp] def zstd_huff_pack_tab2_entry_typed (__xal_var_s1 : Int) (__xal_var_w1 : Int) (__xal_var_s2 : Int) (__xal_var_w2 : Int) : Int :=
  (let __xal_var_tot := (aFxAddInt __xal_var_w1 __xal_var_w2); (if _h : (aFxWrap __xal_var_tot) <= (aFxWrap 11) then (aFxOrInt __xal_var_s1 (aFxOrInt (aFxShlInt __xal_var_s2 8) (aFxOrInt (aFxShlInt __xal_var_tot 16) 268435456))) else (aFxOrInt __xal_var_s1 (aFxOrInt (aFxShlInt __xal_var_w1 16) 134217728))))

mutual
/-- Alien type: (s : List UInt8) -> (p : Int) -> (n : Int) -> (sh : Int) -> (acc : Int) -> Int -/
def compress_bytes_le_tail (fuel : Nat) (__xal_var_s : AVal) (__xal_var_p : AVal) (__xal_var_n : AVal) (__xal_var_sh : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_sh) (aGuard (aIn61 __xal_var_acc) (aRet61 (if aTruth (aFxLe __xal_var_n (AVal.int 0)) then __xal_var_acc else (compress_bytes_le_tail fuel __xal_var_s (aFxAdd __xal_var_p (AVal.int 1)) (aFxSub __xal_var_n (AVal.int 1)) (aFxAdd __xal_var_sh (AVal.int 8)) (aFxOr __xal_var_acc (aFxShl (aCharCodeAt __xal_var_s __xal_var_p) __xal_var_sh))))))))))

/-- Alien type: (pos : Int) -> (step : Int) -> (mask : Int) -> (top : Int) -> Int -/
def zstd_fse_step_to (fuel : Nat) (__xal_var_pos : AVal) (__xal_var_step : AVal) (__xal_var_mask : AVal) (__xal_var_top : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuard (aIn61 __xal_var_pos) (aGuard (aIn61 __xal_var_step) (aGuard (aIn61 __xal_var_mask) (aGuard (aIn61 __xal_var_top) (aRet61 (let __xal_var_next := (aFxAnd (aFxAdd __xal_var_pos __xal_var_step) __xal_var_mask); (if aTruth (aFxLe __xal_var_next __xal_var_top) then __xal_var_next else (zstd_fse_step_to fuel __xal_var_next __xal_var_step __xal_var_mask __xal_var_top))))))))

end

/-- Alien type: (s : List UInt8) -> (p : Int) -> (n : Int) -> Int -/
def compress_bytes_le (fuel : Nat) (__xal_var_s : AVal) (__xal_var_p : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_n) (aRet61 (let __xal_sc := __xal_var_n; (if aTruth (aCaseHit __xal_sc [(AVal.int 0)]) then (AVal.int 0) else (if aTruth (aCaseHit __xal_sc [(AVal.int 1)]) then (aCharCodeAt __xal_var_s __xal_var_p) else (if aTruth (aCaseHit __xal_sc [(AVal.int 2)]) then (aBytesU16At __xal_var_s __xal_var_p) else (if aTruth (aCaseHit __xal_sc [(AVal.int 3)]) then (aFxOr (aBytesU16At __xal_var_s __xal_var_p) (aFxShl (aCharCodeAt __xal_var_s (aFxAdd __xal_var_p (AVal.int 2))) (AVal.int 16))) else (if aTruth (aCaseHit __xal_sc [(AVal.int 4)]) then (aBytesU32At __xal_var_s __xal_var_p) else (if aTruth (aCaseHit __xal_sc [(AVal.int 5)]) then (aFxOr (aBytesU32At __xal_var_s __xal_var_p) (aFxShl (aCharCodeAt __xal_var_s (aFxAdd __xal_var_p (AVal.int 4))) (AVal.int 32))) else (compress_bytes_le_tail fuel __xal_var_s __xal_var_p __xal_var_n (AVal.int 0) (AVal.int 0)))))))))))))

/-- Alien type: (s : List UInt8) -> (end_v : Int) -> (bit : Int) -> (n : Int) -> Int -/
def zstd_fse_bits_at (fuel : Nat) (__xal_var_s : AVal) (__xal_var_end : AVal) (__xal_var_bit : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_bit) (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_n (AVal.int 32)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_bit (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_p := (aFxShr __xal_var_bit (AVal.int 3)); (let __xal_var_sh := (aFxAnd __xal_var_bit (AVal.int 7)); (let __xal_var_count := (aFxAdd __xal_var_sh __xal_var_n); (let __xal_var_need := (aFxShr (aFxAdd __xal_var_count (AVal.int 7)) (AVal.int 3)); (if aTruth (let __xal_or := (aFxGt __xal_var_end (aLen __xal_var_s)); if aTruth __xal_or then __xal_or else (aFxGt (aFxAdd __xal_var_p __xal_var_need) __xal_var_end)) then (AVal.int 0) else (let __xal_var_word := (if aTruth (aFxGt __xal_var_count (AVal.int 32)) then (aFxOr (aBytesU32At __xal_var_s __xal_var_p) (aFxShl (aCharCodeAt __xal_var_s (aFxAdd __xal_var_p (AVal.int 4))) (AVal.int 32))) else (if aTruth (aFxLe (aFxAdd __xal_var_p (AVal.int 4)) __xal_var_end) then (aBytesU32At __xal_var_s __xal_var_p) else (compress_bytes_le fuel __xal_var_s __xal_var_p __xal_var_need))); (aFxAnd (aFxShr __xal_var_word __xal_var_sh) (aFxSub (aFxShl (AVal.int 1) __xal_var_n) (AVal.int 1)))))))))))))))

end ZstdFseExtracted
