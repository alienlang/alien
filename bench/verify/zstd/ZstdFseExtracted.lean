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
  tab : AVal
  tab2 : AVal
  meta2 : AVal
  deriving Repr, DecidableEq

@[simp] def zstd_huff_make_huff (__xal_var_depth : AVal) (__xal_var_tab : AVal) (__xal_var_tab2 : AVal) (__xal_var_meta2 : AVal) : AVal := (aGuard (aIn61 __xal_var_depth) (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab) __xal_var_tab (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_var_tab2) __xal_var_tab2 (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_var_meta2) __xal_var_meta2 (AVal.vec [AVal.sym "__struct_zstd_huff/huff", __xal_var_depth, __xal_var_tab, __xal_var_tab2, __xal_var_meta2])))))
@[simp] def zstd_huff_huff_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_zstd_huff/huff", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def zstd_huff_huff_depth (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def zstd_huff_huff_with_depth (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def zstd_huff_huff_tab (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def zstd_huff_huff_tab2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsOpt (aIsI32VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_tab2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsI32VecLen 2048) nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def zstd_huff_huff_meta2 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsOpt (aIsU8VecLen 2048) __xal_ret) __xal_ret __xal_ret))
@[simp] def zstd_huff_huff_with_meta2 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_zstd_huff/huff" 4) v) v (aGuardTy (aIsOpt (aIsU8VecLen 2048) nv) nv (aVecSet v (AVal.int 4) nv))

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

/-- Alien type: (k : Int) -> (left : Int) -> (low : Int) -> Int -/
def zstd_fse_fse_prob_nb_fn (__xal_var_k : AVal) (__xal_var_left : AVal) (__xal_var_low : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_left) (aGuard (aIn61 __xal_var_low) (aRet61 (let __xal_var_half := (aFxShl (AVal.int 1) __xal_var_k); (let __xal_var_short := (aFxSub (aFxSub (aFxShl __xal_var_half (AVal.int 1)) (AVal.int 2)) __xal_var_left); (if aTruth (aFxLt __xal_var_low __xal_var_short) then __xal_var_k else (aFxAdd __xal_var_k (AVal.int 1)))))))))

def zstd_fse_fse_prob_nb_fn_int (__xal_var_k : Int) (__xal_var_left : Int) (__xal_var_low : Int) : Int :=
  (let __xal_var_half := (aFxShlInt 1 __xal_var_k); (let __xal_var_short := (aFxSubInt (aFxSubInt (aFxShlInt __xal_var_half 1) 2) __xal_var_left); (if (aFxWrap __xal_var_low) < (aFxWrap __xal_var_short) then __xal_var_k else (aFxAddInt __xal_var_k 1))))

@[simp] def zstd_fse_fse_prob_nb_fn_typed (__xal_var_k : Int) (__xal_var_left : Int) (__xal_var_low : Int) : Int :=
  (let __xal_var_half := (aFxShlInt 1 __xal_var_k); (let __xal_var_short := (aFxSubInt (aFxSubInt (aFxShlInt __xal_var_half 1) 2) __xal_var_left); (if _h : (aFxWrap __xal_var_low) < (aFxWrap __xal_var_short) then __xal_var_k else (aFxAddInt __xal_var_k 1))))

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
  (aGuard (aIn61 __xal_var_ow) (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aRet61 (let __xal_var_pow19 := (AVal.vec [(AVal.int 524288), (AVal.int 1048576), (AVal.int 2097152), (AVal.int 4194304), (AVal.int 8388608), (AVal.int 16777216), (AVal.int 33554432), (AVal.int 67108864), (AVal.int 134217728), (AVal.int 268435456), (AVal.int 536870912), (AVal.int 1073741824), (AVal.int 2147483648), (AVal.int 4294967296), (AVal.int 8589934592), (AVal.int 17179869184), (AVal.int 34359738368), (AVal.int 68719476736), (AVal.int 137438953472), (AVal.int 274877906944), (AVal.int 549755813888), (AVal.int 1099511627776), (AVal.int 2199023255552), (AVal.int 4398046511104), (AVal.int 8796093022208), (AVal.int 17592186044416), (AVal.int 35184372088832), (AVal.int 70368744177664), (AVal.int 140737488355328), (AVal.int 281474976710656), (AVal.int 562949953421312), (AVal.int 1125899906842624)]); (aFxOr (aFxAdd __xal_var_ow __xal_var_width) (aFxOr (aFxShl __xal_var_width (AVal.int 7)) (aFxOr (aFxShl __xal_var_base (AVal.int 11)) (aVecRef __xal_var_pow19 (aFxAnd __xal_var_ow (AVal.int 31)))))))))))

/-- Alien type: (width : Int) -> (base : Int) -> (code : Int) -> Int -/
def zstd_fse_pack_len_1280 (__xal_var_width : AVal) (__xal_var_base : AVal) (__xal_var_code : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_code) (aRet61 ((fun __xal_var_ew __xal_var_bl => (aFxOr (aFxAdd __xal_var_width __xal_var_ew) (aFxOr (aFxShl __xal_var_width (AVal.int 7)) (aFxOr (aFxShl __xal_var_ew (AVal.int 11)) (aFxOr (aFxShl __xal_var_base (AVal.int 16)) (aFxShl __xal_var_bl (AVal.int 42))))))) (aFxAnd __xal_var_code (AVal.int 31)) (aFxShr __xal_var_code (AVal.int 5)))))))

def zstd_fse_pack_len_1280_int (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  ((fun __xal_var_ew __xal_var_bl => (aFxOrInt (aFxAddInt __xal_var_width __xal_var_ew) (aFxOrInt (aFxShlInt __xal_var_width 7) (aFxOrInt (aFxShlInt __xal_var_ew 11) (aFxOrInt (aFxShlInt __xal_var_base 16) (aFxShlInt __xal_var_bl 42)))))) (aFxAndInt __xal_var_code 31) (aFxShrInt __xal_var_code 5))

@[simp] def zstd_fse_pack_len_1280_typed (__xal_var_width : Int) (__xal_var_base : Int) (__xal_var_code : Int) : Int :=
  (let __xal_pb_0 := (aFxAndInt __xal_var_code 31); (let __xal_pb_1 := (aFxShrInt __xal_var_code 5); (let __xal_var_ew := __xal_pb_0; (let __xal_var_bl := __xal_pb_1; (aFxOrInt (aFxAddInt __xal_var_width __xal_var_ew) (aFxOrInt (aFxShlInt __xal_var_width 7) (aFxOrInt (aFxShlInt __xal_var_ew 11) (aFxOrInt (aFxShlInt __xal_var_base 16) (aFxShlInt __xal_var_bl 42)))))))))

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
  (let __xal_ret := (AVal.vec [(AVal.int 0), (AVal.int 4398046511104), (AVal.int 8796093022208), (AVal.int 13194139533312), (AVal.int 17592186044416), (AVal.int 21990232555520), (AVal.int 26388279066624), (AVal.int 30786325577728), (AVal.int 35184372088832), (AVal.int 39582418599936), (AVal.int 43980465111040), (AVal.int 48378511622144), (AVal.int 52776558133248), (AVal.int 57174604644352), (AVal.int 61572651155456), (AVal.int 65970697666560), (AVal.int 70368744179713), (AVal.int 79164837201921), (AVal.int 87960930224129), (AVal.int 96757023246337), (AVal.int 105553116270594), (AVal.int 123145302315010), (AVal.int 140737488361475), (AVal.int 175921860450307), (AVal.int 211106232541188), (AVal.int 281474976722950), (AVal.int 562949953435655), (AVal.int 1125899906859016), (AVal.int 2251799813703689), (AVal.int 4503599627390986), (AVal.int 9007199254763531), (AVal.int 18014398509506572), (AVal.int 36028797018990605), (AVal.int 72057594037956622), (AVal.int 144115188075886607), (AVal.int 288230376151744528), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 13194139533312), (AVal.int 17592186044416), (AVal.int 21990232555520), (AVal.int 26388279066624), (AVal.int 30786325577728), (AVal.int 35184372088832), (AVal.int 39582418599936), (AVal.int 43980465111040), (AVal.int 48378511622144), (AVal.int 52776558133248), (AVal.int 57174604644352), (AVal.int 61572651155456), (AVal.int 65970697666560), (AVal.int 70368744177664), (AVal.int 74766790688768), (AVal.int 79164837199872), (AVal.int 83562883710976), (AVal.int 87960930222080), (AVal.int 92358976733184), (AVal.int 96757023244288), (AVal.int 101155069755392), (AVal.int 105553116266496), (AVal.int 109951162777600), (AVal.int 114349209288704), (AVal.int 118747255799808), (AVal.int 123145302310912), (AVal.int 127543348822016), (AVal.int 131941395333120), (AVal.int 136339441844224), (AVal.int 140737488355328), (AVal.int 145135534866432), (AVal.int 149533581377536), (AVal.int 153931627890689), (AVal.int 162727720912897), (AVal.int 171523813935105), (AVal.int 180319906957313), (AVal.int 189115999981570), (AVal.int 206708186025986), (AVal.int 224300372072451), (AVal.int 259484744161283), (AVal.int 294669116252164), (AVal.int 365037860429828), (AVal.int 435406604609541), (AVal.int 576144092968967), (AVal.int 1139094046392328), (AVal.int 2264993953237001), (AVal.int 4516793766924298), (AVal.int 9020393394296843), (AVal.int 18027592649039884), (AVal.int 36041991158523917), (AVal.int 72070788177489934), (AVal.int 144128382215419919), (AVal.int 288243570291277840), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0)]); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))

/-- Alien type: (sz : Int) -> (n : Int) -> Int -/
def zstd_fse_fse_wbt_off_fn (__xal_var_sz : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sz) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxAdd (aFxShl __xal_var_sz (AVal.int 3)) (aFxShl __xal_var_n (AVal.int 2))))))

def zstd_fse_fse_wbt_off_fn_int (__xal_var_sz : Int) (__xal_var_n : Int) : Int :=
  (aFxAddInt (aFxShlInt __xal_var_sz 3) (aFxShlInt __xal_var_n 2))

@[simp] def zstd_fse_fse_wbt_off_fn_typed (__xal_var_sz : Int) (__xal_var_n : Int) : Int :=
  (aFxAddInt (aFxShlInt __xal_var_sz 3) (aFxShlInt __xal_var_n 2))

/-- Alien type: (x : Int) -> Int -/
def zstd_fse_fse_hi_stamp_sentinel (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxOr __xal_var_x (AVal.int 549755813888))))

def zstd_fse_fse_hi_stamp_sentinel_int (__xal_var_x : Int) : Int :=
  (aFxOrInt __xal_var_x 549755813888)

@[simp] def zstd_fse_fse_hi_stamp_sentinel_typed (__xal_var_x : Int) : Int :=
  (aFxOrInt __xal_var_x 549755813888)

/-- Alien type: (x : Int) -> Int -/
def zstd_fse_fse_hi_clear (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxAnd __xal_var_x (AVal.int 576459652825350143))))

def zstd_fse_fse_hi_clear_int (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 576459652825350143)

@[simp] def zstd_fse_fse_hi_clear_typed (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 576459652825350143)

/-- Alien type: (x : Int) -> Bool -/
def zstd_fse_fse_hi_test_sentinel (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aNot (aFxEq (aFxAnd __xal_var_x (AVal.int 549755813888)) (AVal.int 0))))

@[simp] def zstd_fse_fse_hi_test_sentinel_typed (__xal_var_x : Int) : Bool :=
  (!(decide ((aFxWrap (aFxAndInt __xal_var_x 549755813888)) = (aFxWrap 0))))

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
  (let __xal_ret := (AVal.vec [(AVal.int 516), (AVal.int 1049092), (AVal.int 4398048608901), (AVal.int 13194139533957), (AVal.int 17592186045061), (AVal.int 26388279067269), (AVal.int 30786325578373), (AVal.int 39582418600581), (AVal.int 43980465111685), (AVal.int 52776558133893), (AVal.int 61572651156230), (AVal.int 70368744180358), (AVal.int 87960930224774), (AVal.int 96757023246982), (AVal.int 123145302315655), (AVal.int 140737488362120), (AVal.int 211106232541833), (AVal.int 281474978820747), (AVal.int 562949953436300), (AVal.int 1125899906859790), (AVal.int 4503599627391760), (AVal.int 18014398509507346), (AVal.int 2097668), (AVal.int 4398046511620), (AVal.int 8796093022853), (AVal.int 17592188142213), (AVal.int 21990232556165), (AVal.int 30786327675525), (AVal.int 35184372089477), (AVal.int 43980467208837), (AVal.int 48378511622789), (AVal.int 57174604645126), (AVal.int 70368746277510), (AVal.int 79164837202566), (AVal.int 96757025344134), (AVal.int 105553116271239), (AVal.int 140737490459272), (AVal.int 175921860450952), (AVal.int 281474976723466), (AVal.int 281474977772042), (AVal.int 562949955533452), (AVal.int 2251799813704463), (AVal.int 9007199254764305), (AVal.int 3146244), (AVal.int 4398047560196), (AVal.int 8796095120005), (AVal.int 13194141631109), (AVal.int 21990234653317), (AVal.int 26388281164421), (AVal.int 35184374186629), (AVal.int 39582420697733), (AVal.int 48378513719941), (AVal.int 52776560231045), (AVal.int 65970697667334), (AVal.int 79164839299718), (AVal.int 87960932321926), (AVal.int 105553118368391), (AVal.int 123145304412807), (AVal.int 175921862548104), (AVal.int 211106234638985), (AVal.int 288230376151745302), (AVal.int 144115188075887381), (AVal.int 72057594037957396), (AVal.int 36028797018991379), (AVal.int 524933), (AVal.int 33554954), (AVal.int 268436110), (AVal.int 17179869844), (AVal.int 1099511628442), (AVal.int 4194952), (AVal.int 67109387), (AVal.int 2147484305), (AVal.int 137438954135), (AVal.int 4398046511772), (AVal.int 16777866), (AVal.int 134218252), (AVal.int 8589935251), (AVal.int 549755814553), (AVal.int 2097799), (AVal.int 67142155), (AVal.int 1073742480), (AVal.int 68719477398), (AVal.int 2199023256219), (AVal.int 8389257), (AVal.int 134251020), (AVal.int 4294967954), (AVal.int 274877907608), (AVal.int 1049222), (AVal.int 33587722), (AVal.int 536871567), (AVal.int 34359739029), (AVal.int 140737488356001), (AVal.int 70368744178336), (AVal.int 35184372089503), (AVal.int 17592186045086), (AVal.int 8796093022877), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 13194139534086), (AVal.int 17592186044932), (AVal.int 21990234653317), (AVal.int 26388279067269), (AVal.int 35184372089477), (AVal.int 39582418600581), (AVal.int 48378511622789), (AVal.int 57174604645126), (AVal.int 70368744178438), (AVal.int 83562883711750), (AVal.int 96757023245062), (AVal.int 109951162778374), (AVal.int 123145302311686), (AVal.int 136339441844998), (AVal.int 149533581378310), (AVal.int 162727720913671), (AVal.int 180319906958087), (AVal.int 206708186026760), (AVal.int 259484744162057), (AVal.int 365037860430602), (AVal.int 576144092969741), (AVal.int 2264993953237775), (AVal.int 17592187093508), (AVal.int 21990232556036), (AVal.int 26388281164421), (AVal.int 30786325578373), (AVal.int 39582420697733), (AVal.int 43980465111685), (AVal.int 52776558134022), (AVal.int 65970697667334), (AVal.int 79164837200646), (AVal.int 92358976733958), (AVal.int 105553116267270), (AVal.int 118747255800582), (AVal.int 131941395333894), (AVal.int 145135534867206), (AVal.int 153931627891463), (AVal.int 171523813935879), (AVal.int 189115999982344), (AVal.int 224300372073225), (AVal.int 294669116252938), (AVal.int 435406604610315), (AVal.int 1139094046393102), (AVal.int 17592188142084), (AVal.int 17592189190660), (AVal.int 21990233604612), (AVal.int 30786327675525), (AVal.int 35184374186629), (AVal.int 43980467208837), (AVal.int 48378513719941), (AVal.int 61572651156230), (AVal.int 74766790689542), (AVal.int 87960930222854), (AVal.int 101155069756166), (AVal.int 114349209289478), (AVal.int 127543348822790), (AVal.int 140737488356102), (AVal.int 288243570291278614), (AVal.int 144128382215420693), (AVal.int 72070788177490708), (AVal.int 36041991158524691), (AVal.int 18027592649040658), (AVal.int 9020393394297617), (AVal.int 4516793766925072), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0), (AVal.int 0)]); (aGuardTy (aIsVec __xal_ret) __xal_ret __xal_ret))

/-- Alien type: (rank1 : Int) -> (gap : Int) -> Bool -/
def zstd_huff_huff_gap_valid_p (__xal_var_rank1 : AVal) (__xal_var_gap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rank1) (aGuard (aIn61 __xal_var_gap) (if aTruth (aFxGe __xal_var_rank1 (AVal.int 2)) then (if aTruth (aFxEq (aFxAnd __xal_var_rank1 (AVal.int 1)) (AVal.int 0)) then (if aTruth (aFxGt __xal_var_gap (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_gap (aFxSub __xal_var_gap (AVal.int 1))) (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def zstd_huff_huff_gap_valid_p_typed (__xal_var_rank1 : Int) (__xal_var_gap : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_rank1) >= (aFxWrap 2))) && (decide ((aFxWrap (aFxAndInt __xal_var_rank1 1)) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_gap) > (aFxWrap 0)))) && (decide ((aFxWrap (aFxAndInt __xal_var_gap (aFxSubInt __xal_var_gap 1))) = (aFxWrap 0))))

/-- Alien type: (nb : Int) -> (s1 : Int) -> (s2 : Int) -> (s3 : Int) -> (nbytes : Int) -> Int -/
def zstd_huff_pack_tab3_word (__xal_var_nb : AVal) (__xal_var_s1 : AVal) (__xal_var_s2 : AVal) (__xal_var_s3 : AVal) (__xal_var_nbytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nb) (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_s2) (aGuard (aIn61 __xal_var_s3) (aGuard (aIn61 __xal_var_nbytes) (aRet61 (if aTruth (aFxEq __xal_var_nbytes (AVal.int 1)) then (aFxOr (AVal.int 1073741824) (aFxOr (aFxShl __xal_var_s1 (AVal.int 6)) __xal_var_nb)) else (aFxOr (aFxShl (aFxSub __xal_var_nbytes (AVal.int 4)) (AVal.int 30)) (aFxOr (aFxShl __xal_var_s3 (AVal.int 22)) (aFxOr (aFxShl __xal_var_s2 (AVal.int 14)) (aFxOr (aFxShl __xal_var_s1 (AVal.int 6)) __xal_var_nb)))))))))))

def zstd_huff_pack_tab3_word_int (__xal_var_nb : Int) (__xal_var_s1 : Int) (__xal_var_s2 : Int) (__xal_var_s3 : Int) (__xal_var_nbytes : Int) : Int :=
  (if (aFxWrap __xal_var_nbytes) = (aFxWrap 1) then (aFxOrInt 1073741824 (aFxOrInt (aFxShlInt __xal_var_s1 6) __xal_var_nb)) else (aFxOrInt (aFxShlInt (aFxSubInt __xal_var_nbytes 4) 30) (aFxOrInt (aFxShlInt __xal_var_s3 22) (aFxOrInt (aFxShlInt __xal_var_s2 14) (aFxOrInt (aFxShlInt __xal_var_s1 6) __xal_var_nb)))))

@[simp] def zstd_huff_pack_tab3_word_typed (__xal_var_nb : Int) (__xal_var_s1 : Int) (__xal_var_s2 : Int) (__xal_var_s3 : Int) (__xal_var_nbytes : Int) : Int :=
  (if _h : (aFxWrap __xal_var_nbytes) = (aFxWrap 1) then (aFxOrInt 1073741824 (aFxOrInt (aFxShlInt __xal_var_s1 6) __xal_var_nb)) else (aFxOrInt (aFxShlInt (aFxSubInt __xal_var_nbytes 4) 30) (aFxOrInt (aFxShlInt __xal_var_s3 22) (aFxOrInt (aFxShlInt __xal_var_s2 14) (aFxOrInt (aFxShlInt __xal_var_s1 6) __xal_var_nb)))))

/-- Alien type: (limit : Int) -> Int -/
def zstd_huff_u8_x2_lim16_fn (__xal_var_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_limit) (aRet61 (aFxSub __xal_var_limit (AVal.int 16))))

def zstd_huff_u8_x2_lim16_fn_int (__xal_var_limit : Int) : Int :=
  (aFxSubInt __xal_var_limit 16)

@[simp] def zstd_huff_u8_x2_lim16_fn_typed (__xal_var_limit : Int) : Int :=
  (aFxSubInt __xal_var_limit 16)

/-- Alien type: (sh : Int) -> Int -/
def zstd_huff_quad4_x1_mult (__xal_var_sh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sh) (aRet61 (if aTruth (aFxLe __xal_var_sh (AVal.int 53)) then (AVal.int 1191) else (if aTruth (aFxEq __xal_var_sh (AVal.int 54)) then (AVal.int 1310) else (AVal.int 1456)))))

@[simp] def zstd_huff_quad4_x1_mult_typed (__xal_var_sh : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sh) <= (aFxWrap 53) then 1191 else (if _h : (aFxWrap __xal_var_sh) = (aFxWrap 54) then 1310 else 1456))

/-- Alien type: (md : Int) -> (mult : Int) -> Int -/
def zstd_huff_quad4_x1_est (__xal_var_md : AVal) (__xal_var_mult : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_md) (aGuard (aIn61 __xal_var_mult) (aRet61 (aFxAdd (AVal.int 1) (aFxShr (aFxMul __xal_var_md __xal_var_mult) (AVal.int 16))))))

def zstd_huff_quad4_x1_est_int (__xal_var_md : Int) (__xal_var_mult : Int) : Int :=
  (aFxAddInt 1 (aFxShrInt (aFxMulInt __xal_var_md __xal_var_mult) 16))

@[simp] def zstd_huff_quad4_x1_est_typed (__xal_var_md : Int) (__xal_var_mult : Int) : Int :=
  (aFxAddInt 1 (aFxShrInt (aFxMulInt __xal_var_md __xal_var_mult) 16))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def zstd_huff_quad4_x1_min (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def zstd_huff_quad4_x1_min_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def zstd_huff_quad4_x1_min_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (md : Int) -> (ma : Int) -> (sh : Int) -> Int -/
def zstd_huff_quad4_x1_nb (__xal_var_md : AVal) (__xal_var_ma : AVal) (__xal_var_sh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_md) (aGuard (aIn61 __xal_var_ma) (aGuard (aIn61 __xal_var_sh) (aRet61 (if aTruth (aFxLt __xal_var_md (AVal.int 0)) then (AVal.int 0) else (zstd_huff_quad4_x1_min (aFxShr __xal_var_ma (AVal.int 6)) (zstd_huff_quad4_x1_est __xal_var_md (zstd_huff_quad4_x1_mult __xal_var_sh))))))))

@[simp] def zstd_huff_quad4_x1_nb_typed (__xal_var_md : Int) (__xal_var_ma : Int) (__xal_var_sh : Int) : Int :=
  (if _h : (aFxWrap __xal_var_md) < (aFxWrap 0) then 0 else (zstd_huff_quad4_x1_min_typed (aFxShrInt __xal_var_ma 6) (zstd_huff_quad4_x1_est_typed __xal_var_md (zstd_huff_quad4_x1_mult_typed __xal_var_sh))))

/-- Alien type: (mo : Int) -> Int -/
def zstd_huff_quad4_x2_no0_fn (__xal_var_mo : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mo) (aRet61 (let __xal_var__95__95_mg_95_157_95_mo := __xal_var_mo; (if aTruth (aFxLt __xal_var__95__95_mg_95_157_95_mo (AVal.int 19)) then (AVal.int 0) else (aFxShr (aFxSub __xal_var__95__95_mg_95_157_95_mo (AVal.int 3)) (AVal.int 4))))))

def zstd_huff_quad4_x2_no0_fn_int (__xal_var_mo : Int) : Int :=
  (let __xal_var__95__95_mg_95_157_95_mo := __xal_var_mo; (if (aFxWrap __xal_var__95__95_mg_95_157_95_mo) < (aFxWrap 19) then 0 else (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_157_95_mo 3) 4)))

@[simp] def zstd_huff_quad4_x2_no0_fn_typed (__xal_var_mo : Int) : Int :=
  (let __xal_var__95__95_mg_95_157_95_mo := __xal_var_mo; (if _h : (aFxWrap __xal_var__95__95_mg_95_157_95_mo) < (aFxWrap 19) then 0 else (aFxShrInt (aFxSubInt __xal_var__95__95_mg_95_157_95_mo 3) 4)))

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
