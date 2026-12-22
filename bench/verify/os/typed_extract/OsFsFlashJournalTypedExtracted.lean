-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace OsFsFlashJournalTypedExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

structure Ejgeometry where
  blocks : Int
  physical : Int
  units : Int
  unit : Int
  segment_blocks : Int
  segments : Int
  stride : Int
  media : List UInt8
  store_off : Int
  pool_off : Int
  device_size : Int
  scan_limit : Int
  deriving Repr, DecidableEq

@[simp] def make_ejgeometry (__xal_var_blocks : AVal) (__xal_var_physical : AVal) (__xal_var_units : AVal) (__xal_var_unit : AVal) (__xal_var_segment_45_blocks : AVal) (__xal_var_segments : AVal) (__xal_var_stride : AVal) (__xal_var_media : AVal) (__xal_var_store_45_off : AVal) (__xal_var_pool_45_off : AVal) (__xal_var_device_45_size : AVal) (__xal_var_scan_45_limit : AVal) : AVal := (aGuard (aIn61 __xal_var_blocks) (aGuard (aIn61 __xal_var_physical) (aGuard (aIn61 __xal_var_units) (aGuard (aIn61 __xal_var_unit) (aGuard (aIn61 __xal_var_segment_45_blocks) (aGuard (aIn61 __xal_var_segments) (aGuard (aIn61 __xal_var_stride) (aGuardTy (aIsStr __xal_var_media) __xal_var_media (aGuard (aIn61 __xal_var_store_45_off) (aGuard (aIn61 __xal_var_pool_45_off) (aGuard (aIn61 __xal_var_device_45_size) (aGuard (aIn61 __xal_var_scan_45_limit) (AVal.vec [AVal.sym "__struct_ejgeometry", __xal_var_blocks, __xal_var_physical, __xal_var_units, __xal_var_unit, __xal_var_segment_45_blocks, __xal_var_segments, __xal_var_stride, __xal_var_media, __xal_var_store_45_off, __xal_var_pool_45_off, __xal_var_device_45_size, __xal_var_scan_45_limit])))))))))))))
@[simp] def ejgeometry_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_ejgeometry", _, _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def ejgeometry_blocks (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def ejgeometry_with_blocks (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def ejgeometry_physical (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def ejgeometry_with_physical (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def ejgeometry_units (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def ejgeometry_with_units (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def ejgeometry_unit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def ejgeometry_with_unit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def ejgeometry_segment_blocks (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def ejgeometry_with_segment_blocks (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def ejgeometry_segments (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def ejgeometry_with_segments (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def ejgeometry_stride (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def ejgeometry_with_stride (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def ejgeometry_media (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (let __xal_ret := (aVecRef v (AVal.int 8)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def ejgeometry_with_media (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 8) nv))
@[simp] def ejgeometry_store_off (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 9)))
@[simp] def ejgeometry_with_store_off (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 9) nv))
@[simp] def ejgeometry_pool_off (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 10)))
@[simp] def ejgeometry_with_pool_off (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 10) nv))
@[simp] def ejgeometry_device_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 11)))
@[simp] def ejgeometry_with_device_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 11) nv))
@[simp] def ejgeometry_scan_limit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 12) | _ => aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aRet61 (aVecRef v (AVal.int 12)))
@[simp] def ejgeometry_with_scan_limit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 12) nv))

structure Revocationfloor where
  epoch : Int
  fenced : Bool
  owner : Int
  deriving Repr, DecidableEq

@[simp] def make_revocationfloor (__xal_var_epoch : AVal) (__xal_var_fenced : AVal) (__xal_var_owner : AVal) : AVal := (aGuard (aIn61 __xal_var_epoch) (aGuard (aIn61 __xal_var_owner) (AVal.vec [AVal.sym "__struct_revocationfloor", __xal_var_epoch, __xal_var_fenced, __xal_var_owner])))
@[simp] def revocationfloor_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_revocationfloor", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def revocationfloor_epoch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def revocationfloor_with_epoch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def revocationfloor_fenced (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aVecRef v (AVal.int 2))
@[simp] def revocationfloor_with_fenced (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aVecSet v (AVal.int 2) nv)
@[simp] def revocationfloor_owner (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def revocationfloor_with_owner (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))

structure Quiescefence where
  dev_id : List UInt8
  attach_gen : Int
  latched : Bool
  deriving Repr, DecidableEq

@[simp] def make_quiescefence (__xal_var_dev_45_id : AVal) (__xal_var_attach_45_gen : AVal) (__xal_var_latched : AVal) : AVal := (aGuardTy (aIsStr __xal_var_dev_45_id) __xal_var_dev_45_id (aGuard (aIn61 __xal_var_attach_45_gen) (AVal.vec [AVal.sym "__struct_quiescefence", __xal_var_dev_45_id, __xal_var_attach_45_gen, __xal_var_latched])))
@[simp] def quiescefence_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_quiescefence", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def quiescefence_dev_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def quiescefence_with_dev_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def quiescefence_attach_gen (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def quiescefence_with_attach_gen (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def quiescefence_latched (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (aVecRef v (AVal.int 3))
@[simp] def quiescefence_with_latched (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) v) v (aVecSet v (AVal.int 3) nv)

/-- Alien type: (x : Int) -> (max : Int) -> Bool -/
def ej_nat_p (__xal_var_x : AVal) (__xal_var_max : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_max) (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (aFxLe __xal_var_x __xal_var_max) else AVal.nil)))

@[simp] def ej_nat_p_typed (__xal_var_x : Int) (__xal_var_max : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap __xal_var_max))))

/-- Alien type: (g : Ejgeometry) -> Bool -/
def ej_geometry_ok_p (__xal_var_g : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) __xal_var_g) __xal_var_g ((fun __xal_var_n __xal_var_p __xal_var_u __xal_var_pu __xal_var_j __xal_var_nj __xal_var_st __xal_var_so __xal_var_po __xal_var_ds => (if aTruth (aFxGe __xal_var_n (AVal.int 4)) then (if aTruth (aFxLe __xal_var_n (AVal.int 16384)) then (if aTruth (aFxGe __xal_var_p __xal_var_n) then (if aTruth (aFxLe __xal_var_p (AVal.int 32768)) then (if aTruth (aFxGt __xal_var_u (AVal.int 0)) then (if aTruth (aFxLe __xal_var_u (AVal.int 32768)) then (if aTruth (aFxGt __xal_var_pu (AVal.int 0)) then (if aTruth (aFxLe __xal_var_pu (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_j (AVal.int 2)) then (if aTruth (aFxLe __xal_var_j (AVal.int 16384)) then (if aTruth (aFxEq (aFxAnd __xal_var_j (AVal.int 1)) (AVal.int 0)) then (if aTruth (aFxGe __xal_var_nj (AVal.int 4)) then (if aTruth (aFxLe __xal_var_nj (AVal.int 65535)) then (if aTruth (let __xal_or := (if aTruth (aFxEq __xal_var_st (AVal.int 32)) then (if aTruth (aFxEq __xal_var_p __xal_var_n) then (aFxEq (aFxMod __xal_var_st __xal_var_pu) (AVal.int 0)) else AVal.nil) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_st (AVal.int 32)) then (aFxEq __xal_var_st __xal_var_pu) else AVal.nil)) then (if aTruth (aFxEq (aLen (ejgeometry_media __xal_var_g)) (AVal.int 16)) then (if aTruth (ej_nat_p __xal_var_ds (AVal.int 4503599627370495)) then (if aTruth (ej_nat_p __xal_var_so __xal_var_ds) then (if aTruth (ej_nat_p __xal_var_po __xal_var_ds) then (let __xal_var_eb := (aFxMul __xal_var_u __xal_var_pu); (let __xal_var_ss := (aFxMul __xal_var_p __xal_var_eb); (let __xal_var_ps := (aFxMul (aFxMul __xal_var_j __xal_var_nj) __xal_var_eb); (if aTruth (ej_nat_p (ejgeometry_scan_limit __xal_var_g) (AVal.int 1048576)) then (if aTruth (aFxLe (aFxDiv __xal_var_ps __xal_var_st) (ejgeometry_scan_limit __xal_var_g)) then (if aTruth (aFxEq (aFxMod __xal_var_eb __xal_var_st) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_so __xal_var_eb) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_po __xal_var_eb) (AVal.int 0)) then (if aTruth (aFxLe __xal_var_ss (aFxSub __xal_var_ds __xal_var_so)) then (if aTruth (aFxLe __xal_var_ps (aFxSub __xal_var_ds __xal_var_po)) then (let __xal_or := (aFxLe (aFxAdd __xal_var_so __xal_var_ss) __xal_var_po); if aTruth __xal_or then __xal_or else (aFxLe (aFxAdd __xal_var_po __xal_var_ps) __xal_var_so)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)) (ejgeometry_blocks __xal_var_g) (ejgeometry_physical __xal_var_g) (ejgeometry_units __xal_var_g) (ejgeometry_unit __xal_var_g) (ejgeometry_segment_blocks __xal_var_g) (ejgeometry_segments __xal_var_g) (ejgeometry_stride __xal_var_g) (ejgeometry_store_off __xal_var_g) (ejgeometry_pool_off __xal_var_g) (ejgeometry_device_size __xal_var_g)))

/-- Alien type: (kind : Int) -> (seq : Int) -> (n : Int) -> Bool -/
def record_shape_p (__xal_var_kind : AVal) (__xal_var_seq : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_kind (AVal.int 1)) then (if aTruth (aFxLe __xal_var_kind (AVal.int 13)) then (if aTruth (aFxGt __xal_var_seq (AVal.int 0)) then (if aTruth (ej_nat_p __xal_var_seq (AVal.int 281474976710655)) then (if aTruth (aFxLe __xal_var_kind (AVal.int 2)) then (if aTruth (aFxGe __xal_var_n (AVal.int 116)) then (aFxLe __xal_var_n (AVal.int 65535)) else AVal.nil) else (aFxEq __xal_var_n (AVal.int 0))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def record_shape_p_typed (__xal_var_kind : Int) (__xal_var_seq : Int) (__xal_var_n : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_kind) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_kind) <= (aFxWrap 13) then (if _h : (aFxWrap __xal_var_seq) > (aFxWrap 0) then (if _h : (ej_nat_p_typed __xal_var_seq 281474976710655) then (if _h : (aFxWrap __xal_var_kind) <= (aFxWrap 2) then ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 116))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 65535)))) else (decide ((aFxWrap __xal_var_n) = (aFxWrap 0)))) else false) else false) else false) else false)

/-- Alien type: (g : Ejgeometry) -> Int -/
def ej_block_bytes (__xal_var_g : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) __xal_var_g) __xal_var_g (aRet61 (aFxMul (ejgeometry_units __xal_var_g) (ejgeometry_unit __xal_var_g))))

/-- Alien type: (g : Ejgeometry) -> Int -/
def snapshot_limit (__xal_var_g : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_ejgeometry" 12) __xal_var_g) __xal_var_g (aRet61 (let __xal_var_n := (ejgeometry_blocks __xal_var_g); (let __xal_var_sp := (aFxSub (ejgeometry_physical __xal_var_g) __xal_var_n); (let __xal_var_sz := (aFxAdd (AVal.int 116) (aFxAdd (aFxDiv (aFxAdd __xal_var_n (AVal.int 3)) (AVal.int 4)) (aFxAdd (aFxMul __xal_var_n (AVal.int 2)) (aFxAdd (aFxMul __xal_var_sp (AVal.int 16)) (aFxAdd (aFxMul (ejgeometry_segments __xal_var_g) (AVal.int 2)) (AVal.int 768)))))); (if aTruth (aFxLt __xal_var_sz (AVal.int 65535)) then __xal_var_sz else (AVal.int 65535)))))))

/-- Alien type: (n : Int) -> (st : Int) -> Int -/
def stride_span (__xal_var_n : AVal) (__xal_var_st : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_st) (aRet61 (aFxMul (aFxDiv (aFxAdd __xal_var_n (aFxSub __xal_var_st (AVal.int 1))) __xal_var_st) __xal_var_st))))

/-- Alien type: (x : Int) -> (q : Int) -> (lim : Int) -> Int -/
def ej_round_up (__xal_var_x : AVal) (__xal_var_q : AVal) (__xal_var_lim : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_q) (aGuard (aIn61 __xal_var_lim) (aRet61 (if aTruth (aFxLe __xal_var_q (AVal.int 0)) then (if aTruth (aFxGt __xal_var_x __xal_var_lim) then __xal_var_lim else __xal_var_x) else (if aTruth (aFxLe __xal_var_x (AVal.int 0)) then (if aTruth (aFxGt (AVal.int 0) __xal_var_lim) then __xal_var_lim else (AVal.int 0)) else (let __xal_var_k := (aFxAdd (aFxDiv (aFxSub __xal_var_x (AVal.int 1)) __xal_var_q) (AVal.int 1)); (if aTruth (aFxGt __xal_var_k (aFxDiv __xal_var_lim __xal_var_q)) then __xal_var_lim else (aFxMul __xal_var_q __xal_var_k)))))))))

@[simp] def ej_round_up_typed (__xal_var_x : Int) (__xal_var_q : Int) (__xal_var_lim : Int) : Int :=
  (if _h : (aFxWrap __xal_var_q) <= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_x) > (aFxWrap __xal_var_lim) then __xal_var_lim else __xal_var_x) else (if _h : (aFxWrap __xal_var_x) <= (aFxWrap 0) then (if _h : (aFxWrap 0) > (aFxWrap __xal_var_lim) then __xal_var_lim else 0) else (let __xal_var_k := (aFxAddInt (aFxDivInt (aFxSubInt __xal_var_x 1) __xal_var_q) 1); (if _h : (aFxWrap __xal_var_k) > (aFxWrap (aFxDivInt __xal_var_lim __xal_var_q)) then __xal_var_lim else (aFxMulInt __xal_var_q __xal_var_k)))))

/-- Alien type: (epoch : Int) -> Revocationfloor -/
def ej_rev_floor_new (__xal_var_epoch : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_epoch) (let __xal_ret := (make_revocationfloor __xal_var_epoch AVal.nil (AVal.int 0)); (aGuardTy ((aIsBoxedStruct "__struct_revocationfloor" 3) __xal_ret) __xal_ret __xal_ret)))

@[simp] def ej_rev_floor_new_typed (__xal_var_epoch : Int) : Revocationfloor :=
  (Revocationfloor.mk __xal_var_epoch false 0)

/-- Alien type: (off : Int) -> (n : Int) -> (eb : Int) -> Int -/
def range_end_blk (__xal_var_off : AVal) (__xal_var_n : AVal) (__xal_var_eb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_eb) (aRet61 (if aTruth (aFxGt (aFxSub __xal_var_n (AVal.int 1)) (aFxSub (AVal.int 1152921504606846975) __xal_var_off)) then (AVal.int (-1)) else (aFxDiv (aFxAdd __xal_var_off (aFxSub __xal_var_n (AVal.int 1))) __xal_var_eb))))))

/-- Alien type: (target_blk : Int) -> (active_intent_blk : Int) -> (intent_verified : Bool) -> Bool -/
def ej_key_op4_ok_p (__xal_var_target_45_blk : AVal) (__xal_var_active_45_intent_45_blk : AVal) (__xal_var_intent_45_verified : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_target_45_blk) (aGuard (aIn61 __xal_var_active_45_intent_45_blk) (if aTruth __xal_var_intent_45_verified then (if aTruth (aFxGe __xal_var_target_45_blk (AVal.int 0)) then (aFxEq __xal_var_target_45_blk __xal_var_active_45_intent_45_blk) else AVal.nil) else AVal.nil)))

@[simp] def ej_key_op4_ok_p_typed (__xal_var_target_45_blk : Int) (__xal_var_active_45_intent_45_blk : Int) (__xal_var_intent_45_verified : Bool) : Bool :=
  ((__xal_var_intent_45_verified && (decide ((aFxWrap __xal_var_target_45_blk) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_target_45_blk) = (aFxWrap __xal_var_active_45_intent_45_blk))))

/-- Alien type: (step3_below_floor : Bool) -> (attach_changed : Bool) -> List UInt8 -/
def ej_step4_below_floor_code (__xal_var_step3_45_below_45_floor : AVal) (__xal_var_attach_45_changed : AVal) : AVal :=
  (let __xal_ret := (if aTruth __xal_var_step3_45_below_45_floor then (AVal.str ([69, 82, 82, 95, 82, 79] : List UInt8)) else (if aTruth __xal_var_attach_45_changed then (AVal.str ([69, 82, 82, 95, 83, 84, 65, 76, 69] : List UInt8)) else (AVal.str ([] : List UInt8)))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))

@[simp] def ej_step4_below_floor_code_typed (__xal_var_step3_45_below_45_floor : Bool) (__xal_var_attach_45_changed : Bool) : List UInt8 :=
  (if _h : __xal_var_step3_45_below_45_floor then ([69, 82, 82, 95, 82, 79] : List UInt8) else (if _h : __xal_var_attach_45_changed then ([69, 82, 82, 95, 83, 84, 65, 76, 69] : List UInt8) else ([] : List UInt8)))

/-- Alien type: (dev_id : List UInt8) -> (attach_gen : Int) -> Quiescefence -/
def ej_quiesce_fence_latch (__xal_var_dev_45_id : AVal) (__xal_var_attach_45_gen : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_dev_45_id) __xal_var_dev_45_id (aGuard (aIn61 __xal_var_attach_45_gen) (let __xal_ret := (make_quiescefence __xal_var_dev_45_id __xal_var_attach_45_gen aTrue); (aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) __xal_ret) __xal_ret __xal_ret))))

@[simp] def ej_quiesce_fence_latch_typed (__xal_var_dev_45_id : List UInt8) (__xal_var_attach_45_gen : Int) : Quiescefence :=
  (Quiescefence.mk __xal_var_dev_45_id __xal_var_attach_45_gen true)

/-- Alien type: (f : Quiescefence) -> (dev_id : List UInt8) -> (verified_drain_reset : Bool) -> Bool -/
def ej_quiesce_can_attach_p (__xal_var_f : AVal) (__xal_var_dev_45_id : AVal) (__xal_var_verified_45_drain_45_reset : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_quiescefence" 3) __xal_var_f) __xal_var_f (aGuardTy (aIsStr __xal_var_dev_45_id) __xal_var_dev_45_id (let __xal_or := (aNot (quiescefence_latched __xal_var_f)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNot (aEqual (quiescefence_dev_id __xal_var_f) __xal_var_dev_45_id)); if aTruth __xal_or then __xal_or else __xal_var_verified_45_drain_45_reset))))

/-- Alien type: (s : List UInt8) -> (lo : Int) -> (i : Int) -> Int -/
def ej_used_len (fuel : Nat) (__xal_var_s : AVal) (__xal_var_lo : AVal) (__xal_var_i : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_i) (aRet61 (if aTruth (aFxLe __xal_var_i __xal_var_lo) then __xal_var_lo else (if aTruth (aNot (aFxEq (aCharCodeAt __xal_var_s (aFxSub __xal_var_i (AVal.int 1))) (AVal.int 255))) then __xal_var_i else (ej_used_len fuel __xal_var_s __xal_var_lo (aFxSub __xal_var_i (AVal.int 1)))))))))

namespace AlienNative

structure Ejgeometry where
  blocks : _root_.Int64
  physical : _root_.Int64
  units : _root_.Int64
  unit : _root_.Int64
  segment_blocks : _root_.Int64
  segments : _root_.Int64
  stride : _root_.Int64
  media : (_root_.Array _root_.UInt8)
  store_off : _root_.Int64
  pool_off : _root_.Int64
  device_size : _root_.Int64
  scan_limit : _root_.Int64

def Ejgeometry_valid (s : Ejgeometry) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.blocks /\ _root_.AlienTypedPrelude.alienInFix61I64 s.physical /\ _root_.AlienTypedPrelude.alienInFix61I64 s.units /\ _root_.AlienTypedPrelude.alienInFix61I64 s.unit /\ _root_.AlienTypedPrelude.alienInFix61I64 s.segment_blocks /\ _root_.AlienTypedPrelude.alienInFix61I64 s.segments /\ _root_.AlienTypedPrelude.alienInFix61I64 s.stride /\ _root_.AlienTypedPrelude.alienInFix61I64 s.store_off /\ _root_.AlienTypedPrelude.alienInFix61I64 s.pool_off /\ _root_.AlienTypedPrelude.alienInFix61I64 s.device_size /\ _root_.AlienTypedPrelude.alienInFix61I64 s.scan_limit
def aOf_Ejgeometry (s : Ejgeometry) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_ejgeometry" :: [_root_.AlienTypedPrelude.aOfI64 s.blocks, _root_.AlienTypedPrelude.aOfI64 s.physical, _root_.AlienTypedPrelude.aOfI64 s.units, _root_.AlienTypedPrelude.aOfI64 s.unit, _root_.AlienTypedPrelude.aOfI64 s.segment_blocks, _root_.AlienTypedPrelude.aOfI64 s.segments, _root_.AlienTypedPrelude.aOfI64 s.stride, _root_.AlienTypedPrelude.aOfStr s.media, _root_.AlienTypedPrelude.aOfI64 s.store_off, _root_.AlienTypedPrelude.aOfI64 s.pool_off, _root_.AlienTypedPrelude.aOfI64 s.device_size, _root_.AlienTypedPrelude.aOfI64 s.scan_limit])

structure Revocationfloor where
  epoch : _root_.Int64
  fenced : _root_.Bool
  owner : _root_.Int64

def Revocationfloor_valid (s : Revocationfloor) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.epoch /\ _root_.AlienTypedPrelude.alienInFix61I64 s.owner
def aOf_Revocationfloor (s : Revocationfloor) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_revocationfloor" :: [_root_.AlienTypedPrelude.aOfI64 s.epoch, _root_.AlienTypedPrelude.aOfBool s.fenced, _root_.AlienTypedPrelude.aOfI64 s.owner])

structure Quiescefence where
  dev_id : (_root_.Array _root_.UInt8)
  attach_gen : _root_.Int64
  latched : _root_.Bool

def Quiescefence_valid (s : Quiescefence) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.attach_gen
def aOf_Quiescefence (s : Quiescefence) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_quiescefence" :: [_root_.AlienTypedPrelude.aOfStr s.dev_id, _root_.AlienTypedPrelude.aOfI64 s.attach_gen, _root_.AlienTypedPrelude.aOfBool s.latched])

def ej_nat_p (__xal_var_x : _root_.Int64) (__xal_var_max : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_x) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_x) (__xal_var_max))))

theorem ej_nat_p_aval_bridge (__xal_var_x : _root_.Int64) (__xal_var_max : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_x) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_max) :
    _root_.OsFsFlashJournalTypedExtracted.ej_nat_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_x) (_root_.AlienTypedPrelude.aOfI64 __xal_var_max) = _root_.AlienTypedPrelude.aOfBool (ej_nat_p __xal_var_x __xal_var_max) := by
  have _he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.OsFsFlashJournalTypedExtracted.ej_nat_p, ej_nat_p, _hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ej_geometry_ok_p (__xal_var_g : Ejgeometry) : _root_.Bool :=
  ((fun __xal_var_n __xal_var_p __xal_var_u __xal_var_pu __xal_var_j __xal_var_nj __xal_var_st __xal_var_so __xal_var_po __xal_var_ds => (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((4 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_n) ((_root_.Int64.ofInt ((16384 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_p) (__xal_var_n))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_p) ((_root_.Int64.ofInt ((32768 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_u) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_u) ((_root_.Int64.ofInt ((32768 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_pu) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_pu) ((_root_.Int64.ofInt ((32768 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_j) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_j) ((_root_.Int64.ofInt ((16384 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_j) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_nj) ((_root_.Int64.ofInt ((4 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_nj) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))) && (((((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_st) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_p) (__xal_var_n))) && ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_st) (__xal_var_pu))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))))) || ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_st) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_st) (__xal_var_pu))))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat ((__xal_var_g).media).size)))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) && (((_root_.OsFsFlashJournalTypedExtracted.AlienNative.ej_nat_p __xal_var_ds (_root_.Int64.ofInt ((4503599627370495 : _root_.Int))))) && (((_root_.OsFsFlashJournalTypedExtracted.AlienNative.ej_nat_p __xal_var_so __xal_var_ds)) && (((_root_.OsFsFlashJournalTypedExtracted.AlienNative.ej_nat_p __xal_var_po __xal_var_ds)) && (let __xal_var_eb := (_root_.AlienTypedPrelude.aFx61Mul (__xal_var_u) (__xal_var_pu)); let __xal_var_ss := (_root_.AlienTypedPrelude.aFx61Mul (__xal_var_p) (__xal_var_eb)); let __xal_var_ps := (_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_j) (__xal_var_nj))) (__xal_var_eb)); (((_root_.OsFsFlashJournalTypedExtracted.AlienNative.ej_nat_p (__xal_var_g).scan_limit (_root_.Int64.ofInt ((1048576 : _root_.Int))))) && (((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61Div (__xal_var_ps) (__xal_var_st))) ((__xal_var_g).scan_limit))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_eb) (__xal_var_st))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_so) (__xal_var_eb))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_po) (__xal_var_eb))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_ss) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_ds) (__xal_var_so))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_ps) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_ds) (__xal_var_po))))) && ((((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_so) (__xal_var_ss))) (__xal_var_po))) || ((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_po) (__xal_var_ps))) (__xal_var_so)))))))))))))))))))))))))))))))) ((__xal_var_g).blocks) ((__xal_var_g).physical) ((__xal_var_g).units) ((__xal_var_g).unit) ((__xal_var_g).segment_blocks) ((__xal_var_g).segments) ((__xal_var_g).stride) ((__xal_var_g).store_off) ((__xal_var_g).pool_off) ((__xal_var_g).device_size))

-- [unbridged: manual conditional AVal bridge required; reason: ej_geometry_ok_p outside total auto-bridge fragment]

def record_shape_p (__xal_var_kind : _root_.Int64) (__xal_var_seq : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_kind) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_kind) ((_root_.Int64.ofInt ((13 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_seq) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.OsFsFlashJournalTypedExtracted.AlienNative.ej_nat_p __xal_var_seq (_root_.Int64.ofInt ((281474976710655 : _root_.Int))))) && ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_kind) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) then ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((116 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_n) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))))) else ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: record_shape_p outside total auto-bridge fragment]

def ej_block_bytes (__xal_var_g : Ejgeometry) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((__xal_var_g).units) ((__xal_var_g).unit))

-- [unbridged: manual conditional AVal bridge required; reason: ej_block_bytes outside total auto-bridge fragment]

def snapshot_limit (__xal_var_g : Ejgeometry) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_n := (__xal_var_g).blocks; let __xal_var_sp := (_root_.AlienTypedPrelude.aFx61Sub ((__xal_var_g).physical) (__xal_var_n)); let __xal_var_sz := (_root_.AlienTypedPrelude.aFx61Add ((_root_.Int64.ofInt ((116 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.Int64.ofInt ((3 : _root_.Int)))))) ((_root_.Int64.ofInt ((4 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_n) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_sp) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Mul ((__xal_var_g).segments) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) ((_root_.Int64.ofInt ((768 : _root_.Int))))))))))))); (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_sz) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))) then ((__xal_var_sz).toInt) else ((65535 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: snapshot_limit outside total auto-bridge fragment]

def stride_span (__xal_var_n : _root_.Int64) (__xal_var_st : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_st) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))) (__xal_var_st))) (__xal_var_st))

-- [unbridged: manual conditional AVal bridge required; reason: stride_span outside total auto-bridge fragment]

def ej_round_up (__xal_var_x : _root_.Int64) (__xal_var_q : _root_.Int64) (__xal_var_lim : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_q) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then (((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_x) (__xal_var_lim))) then (__xal_var_lim) else (__xal_var_x))).toInt) else ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_x) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((if ((_root_.AlienTypedPrelude.aFx61Gt ((_root_.Int64.ofInt ((0 : _root_.Int)))) (__xal_var_lim))) then ((__xal_var_lim).toInt) else ((0 : _root_.Int)))) else ((let __xal_var_k := (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_x) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) (__xal_var_q))) ((_root_.Int64.ofInt ((1 : _root_.Int))))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_k) ((_root_.AlienTypedPrelude.aFx61Div (__xal_var_lim) (__xal_var_q))))) then (__xal_var_lim) else ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_q) (__xal_var_k))))).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ej_round_up outside total auto-bridge fragment]

-- [alien-lean --typed] omitted OsFsFlashJournalTypedExtracted.AlienNative.ej_rev_floor_new: unsupported body expression or callee
def range_end_blk (__xal_var_off : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_eb : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Gt ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_n) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61Sub ((_root_.Int64.ofInt ((1152921504606846975 : _root_.Int)))) (__xal_var_off))))) then (((-1) : _root_.Int)) else (((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_off) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_n) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))) (__xal_var_eb))).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: range_end_blk outside total auto-bridge fragment]

def ej_key_op4_ok_p (__xal_var_target_45_blk : _root_.Int64) (__xal_var_active_45_intent_45_blk : _root_.Int64) (__xal_var_intent_45_verified : _root_.Bool) : _root_.Bool :=
  ((__xal_var_intent_45_verified) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_target_45_blk) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_target_45_blk) (__xal_var_active_45_intent_45_blk)))))

-- [unbridged: manual conditional AVal bridge required; reason: ej_key_op4_ok_p outside total auto-bridge fragment]

-- [alien-lean --typed] omitted OsFsFlashJournalTypedExtracted.AlienNative.ej_step4_below_floor_code: unsupported body expression or callee
def ej_quiesce_fence_latch (__xal_var_dev_45_id : (_root_.Array _root_.UInt8)) (__xal_var_attach_45_gen : _root_.Int64) : Quiescefence :=
  (Quiescefence.mk __xal_var_dev_45_id __xal_var_attach_45_gen true)

-- [unbridged: manual conditional AVal bridge required; reason: ej_quiesce_fence_latch outside total auto-bridge fragment]

-- [alien-lean --typed] omitted OsFsFlashJournalTypedExtracted.AlienNative.ej_quiesce_can_attach_p: unsupported body expression or callee
-- [alien-lean --typed] omitted OsFsFlashJournalTypedExtracted.AlienNative.ej_used_len: unclassified or mutual recursive loop
end AlienNative

end OsFsFlashJournalTypedExtracted
