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
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_huff (__xal_var_depth : AVal) (__xal_var_tab : AVal) (__xal_var_tab2 : AVal) : AVal := (aGuard (aIn61 __xal_var_depth) (aGuardTy (aIsI32Vec __xal_var_tab) __xal_var_tab (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab2) __xal_var_tab2 (AVal.vec [AVal.sym "__struct_zstd_huff/huff", __xal_var_depth, __xal_var_tab, __xal_var_tab2]))))
@[simp] def zstd_huff_huff_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/huff", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_huff_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_huff_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_huff_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsI32Vec __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (aGuardTy (aIsI32Vec nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_huff_tab2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 3) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 3) nv))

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
