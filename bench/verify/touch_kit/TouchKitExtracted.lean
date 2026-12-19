-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace TouchKitExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure TouchKitKernelCollapsestate where
  expanded_h_q4 : Int
  collapsed_h_q4 : Int
  header_offset_q4 : Int
  feed_scroll_q4 : Int
  max_feed_scroll_q4 : Int
  geom_gen : Int
  jump_gen : Int
  deriving Repr, DecidableEq

@[simp] def touch_kit_kernel_make_collapsestate (__xal_var_expanded_45_h_45_q4 : AVal) (__xal_var_collapsed_45_h_45_q4 : AVal) (__xal_var_header_45_offset_45_q4 : AVal) (__xal_var_feed_45_scroll_45_q4 : AVal) (__xal_var_max_45_feed_45_scroll_45_q4 : AVal) (__xal_var_geom_45_gen : AVal) (__xal_var_jump_45_gen : AVal) : AVal := (aGuard (aIn61 __xal_var_expanded_45_h_45_q4) (aGuard (aIn61 __xal_var_collapsed_45_h_45_q4) (aGuard (aIn61 __xal_var_header_45_offset_45_q4) (aGuard (aIn61 __xal_var_feed_45_scroll_45_q4) (aGuard (aIn61 __xal_var_max_45_feed_45_scroll_45_q4) (aGuard (aIn61 __xal_var_geom_45_gen) (aGuard (aIn61 __xal_var_jump_45_gen) (AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestate", __xal_var_expanded_45_h_45_q4, __xal_var_collapsed_45_h_45_q4, __xal_var_header_45_offset_45_q4, __xal_var_feed_45_scroll_45_q4, __xal_var_max_45_feed_45_scroll_45_q4, __xal_var_geom_45_gen, __xal_var_jump_45_gen]))))))))
@[simp] def touch_kit_kernel_collapsestate_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestate", _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def touch_kit_kernel_collapsestate_expanded_h_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def touch_kit_kernel_collapsestate_with_expanded_h_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def touch_kit_kernel_collapsestate_collapsed_h_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def touch_kit_kernel_collapsestate_with_collapsed_h_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def touch_kit_kernel_collapsestate_header_offset_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def touch_kit_kernel_collapsestate_with_header_offset_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def touch_kit_kernel_collapsestate_feed_scroll_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def touch_kit_kernel_collapsestate_with_feed_scroll_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def touch_kit_kernel_collapsestate_max_feed_scroll_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def touch_kit_kernel_collapsestate_with_max_feed_scroll_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def touch_kit_kernel_collapsestate_geom_gen (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def touch_kit_kernel_collapsestate_with_geom_gen (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def touch_kit_kernel_collapsestate_jump_gen (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def touch_kit_kernel_collapsestate_with_jump_gen (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))

structure TouchKitKernelCollapsestep where
  state : TouchKitKernelCollapsestate
  consumer : Int
  header_delta_q4 : Int
  feed_delta_q4 : Int
  deferred_remainder_q4 : Int
  discarded_q4 : Int
  deriving Repr, DecidableEq

@[simp] def touch_kit_kernel_make_collapsestep (__xal_var_state : AVal) (__xal_var_consumer : AVal) (__xal_var_header_45_delta_45_q4 : AVal) (__xal_var_feed_45_delta_45_q4 : AVal) (__xal_var_deferred_45_remainder_45_q4 : AVal) (__xal_var_discarded_45_q4 : AVal) : AVal := (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_state) __xal_var_state (aGuard (aIn61 __xal_var_consumer) (aGuard (aIn61 __xal_var_header_45_delta_45_q4) (aGuard (aIn61 __xal_var_feed_45_delta_45_q4) (aGuard (aIn61 __xal_var_deferred_45_remainder_45_q4) (aGuard (aIn61 __xal_var_discarded_45_q4) (AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestep", __xal_var_state, __xal_var_consumer, __xal_var_header_45_delta_45_q4, __xal_var_feed_45_delta_45_q4, __xal_var_deferred_45_remainder_45_q4, __xal_var_discarded_45_q4])))))))
@[simp] def touch_kit_kernel_collapsestep_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestep", _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def touch_kit_kernel_collapsestep_state (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_ret) __xal_ret __xal_ret))
@[simp] def touch_kit_kernel_collapsestep_with_state (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def touch_kit_kernel_collapsestep_consumer (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def touch_kit_kernel_collapsestep_with_consumer (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def touch_kit_kernel_collapsestep_header_delta_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def touch_kit_kernel_collapsestep_with_header_delta_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def touch_kit_kernel_collapsestep_feed_delta_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def touch_kit_kernel_collapsestep_with_feed_delta_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def touch_kit_kernel_collapsestep_deferred_remainder_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def touch_kit_kernel_collapsestep_with_deferred_remainder_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def touch_kit_kernel_collapsestep_discarded_q4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def touch_kit_kernel_collapsestep_with_discarded_q4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))

structure TouchKitKernelPageconsumeresult where
  accepted : Bool
  next_req_active : Bool
  deriving Repr, DecidableEq

@[simp] def touch_kit_kernel_make_pageconsumeresult (__xal_var_accepted : AVal) (__xal_var_next_45_req_45_active : AVal) : AVal := (AVal.vec [AVal.sym "__struct_touch_kit.kernel/pageconsumeresult", __xal_var_accepted, __xal_var_next_45_req_45_active])
@[simp] def touch_kit_kernel_pageconsumeresult_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_touch_kit.kernel/pageconsumeresult", _, _] => aTrue
  | _ => AVal.nil
@[simp] def touch_kit_kernel_pageconsumeresult_accepted (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def touch_kit_kernel_pageconsumeresult_with_accepted (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2) v) v (aVecSet v (AVal.int 1) nv)
@[simp] def touch_kit_kernel_pageconsumeresult_next_req_active (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def touch_kit_kernel_pageconsumeresult_with_next_req_active (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2) v) v (aVecSet v (AVal.int 2) nv)

/-- Alien type: Int -/
def touch_proto_ids_am_i_mob_max : AVal :=
  (aRet61 (AVal.int 288230376151711743))

def touch_proto_ids_am_i_mob_max_int : Int :=
  288230376151711743

@[simp] def touch_proto_ids_am_i_mob_max_typed : Int :=
  288230376151711743

/-- Alien type: Int -/
def touch_proto_ids_am_q4_coord_max : AVal :=
  (aRet61 (AVal.int 536870911))

def touch_proto_ids_am_q4_coord_max_int : Int :=
  536870911

@[simp] def touch_proto_ids_am_q4_coord_max_typed : Int :=
  536870911

/-- Alien type: Int -/
def touch_proto_ids_am_max_present_depth : AVal :=
  (aRet61 (AVal.int 8))

def touch_proto_ids_am_max_present_depth_int : Int :=
  8

@[simp] def touch_proto_ids_am_max_present_depth_typed : Int :=
  8

/-- Alien type: Int -/
def touch_proto_ids_am_max_lazy_total : AVal :=
  (aRet61 (AVal.int 16777216))

def touch_proto_ids_am_max_lazy_total_int : Int :=
  16777216

@[simp] def touch_proto_ids_am_max_lazy_total_typed : Int :=
  16777216

/-- Alien type: Int -/
def touch_proto_ids_am_lazy_item_h_max : AVal :=
  (aRet61 (AVal.int 65536))

def touch_proto_ids_am_lazy_item_h_max_int : Int :=
  65536

@[simp] def touch_proto_ids_am_lazy_item_h_max_typed : Int :=
  65536

/-- Alien type: Int -/
def touch_proto_ids_am_pres_nav : AVal :=
  (aRet61 (AVal.int 1))

def touch_proto_ids_am_pres_nav_int : Int :=
  1

@[simp] def touch_proto_ids_am_pres_nav_typed : Int :=
  1

/-- Alien type: Int -/
def touch_proto_ids_am_pres_sheet : AVal :=
  (aRet61 (AVal.int 2))

def touch_proto_ids_am_pres_sheet_int : Int :=
  2

@[simp] def touch_proto_ids_am_pres_sheet_typed : Int :=
  2

/-- Alien type: Int -/
def touch_proto_ids_am_pres_alert : AVal :=
  (aRet61 (AVal.int 3))

def touch_proto_ids_am_pres_alert_int : Int :=
  3

@[simp] def touch_proto_ids_am_pres_alert_typed : Int :=
  3

/-- Alien type: (x : Int) -> (lo : Int) -> (hi : Int) -> Int -/
def touch_proto_ids_am_clamp_i64 (__xal_var_x : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aRet61 (if aTruth (aLt __xal_var_x __xal_var_lo) then __xal_var_lo else (if aTruth (aGt __xal_var_x __xal_var_hi) then __xal_var_hi else __xal_var_x))))))

@[simp] def touch_proto_ids_am_clamp_i64_typed (__xal_var_x : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (if _h : __xal_var_x < __xal_var_lo then __xal_var_lo else (if _h : __xal_var_x > __xal_var_hi then __xal_var_hi else __xal_var_x))

/-- Alien type: Int -/
def touch_kit_kernel_tk_lazy_scroll_max_q4 : AVal :=
  (aRet61 (aFxMul touch_proto_ids_am_max_lazy_total touch_proto_ids_am_lazy_item_h_max))

@[simp] def touch_kit_kernel_tk_lazy_scroll_max_q4_typed : Int :=
  (aFxMulInt touch_proto_ids_am_max_lazy_total_typed touch_proto_ids_am_lazy_item_h_max_typed)

/-- Alien type: Int -/
def touch_kit_kernel_consume_none : AVal :=
  (aRet61 (AVal.int 0))

def touch_kit_kernel_consume_none_int : Int :=
  0

@[simp] def touch_kit_kernel_consume_none_typed : Int :=
  0

/-- Alien type: Int -/
def touch_kit_kernel_consume_header : AVal :=
  (aRet61 (AVal.int 1))

def touch_kit_kernel_consume_header_int : Int :=
  1

@[simp] def touch_kit_kernel_consume_header_typed : Int :=
  1

/-- Alien type: Int -/
def touch_kit_kernel_consume_feed : AVal :=
  (aRet61 (AVal.int 2))

def touch_kit_kernel_consume_feed_int : Int :=
  2

@[simp] def touch_kit_kernel_consume_feed_typed : Int :=
  2

/-- Alien type: (c : Int) -> Int -/
def touch_kit_kernel_rgba_r (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (aFxAnd (aFxShr __xal_var_c (AVal.int 24)) (AVal.int 255))))

def touch_kit_kernel_rgba_r_int (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 24) 255)

@[simp] def touch_kit_kernel_rgba_r_typed (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 24) 255)

/-- Alien type: (c : Int) -> Int -/
def touch_kit_kernel_rgba_g (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (aFxAnd (aFxShr __xal_var_c (AVal.int 16)) (AVal.int 255))))

def touch_kit_kernel_rgba_g_int (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 16) 255)

@[simp] def touch_kit_kernel_rgba_g_typed (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 16) 255)

/-- Alien type: (c : Int) -> Int -/
def touch_kit_kernel_rgba_b (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (aFxAnd (aFxShr __xal_var_c (AVal.int 8)) (AVal.int 255))))

def touch_kit_kernel_rgba_b_int (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 8) 255)

@[simp] def touch_kit_kernel_rgba_b_typed (__xal_var_c : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_c 8) 255)

/-- Alien type: (c : Int) -> Int -/
def touch_kit_kernel_rgba_a (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (aFxAnd __xal_var_c (AVal.int 255))))

def touch_kit_kernel_rgba_a_int (__xal_var_c : Int) : Int :=
  (aFxAndInt __xal_var_c 255)

@[simp] def touch_kit_kernel_rgba_a_typed (__xal_var_c : Int) : Int :=
  (aFxAndInt __xal_var_c 255)

/-- Alien type: (r : Int) -> (g : Int) -> (b : Int) -> (a : Int) -> Int -/
def touch_kit_kernel_rgba_pack (__xal_var_r : AVal) (__xal_var_g : AVal) (__xal_var_b : AVal) (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_g) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_a) (aRet61 (aFxOr (aFxShl (aFxAnd __xal_var_r (AVal.int 255)) (AVal.int 24)) (aFxOr (aFxShl (aFxAnd __xal_var_g (AVal.int 255)) (AVal.int 16)) (aFxOr (aFxShl (aFxAnd __xal_var_b (AVal.int 255)) (AVal.int 8)) (aFxAnd __xal_var_a (AVal.int 255))))))))))

def touch_kit_kernel_rgba_pack_int (__xal_var_r : Int) (__xal_var_g : Int) (__xal_var_b : Int) (__xal_var_a : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_r 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_g 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_b 255) 8) (aFxAndInt __xal_var_a 255))))

@[simp] def touch_kit_kernel_rgba_pack_typed (__xal_var_r : Int) (__xal_var_g : Int) (__xal_var_b : Int) (__xal_var_a : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_r 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_g 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_b 255) 8) (aFxAndInt __xal_var_a 255))))

/-- Alien type: (fg : Int) -> (bg : Int) -> Int -/
def touch_kit_kernel_blend_rgba_over (__xal_var_fg : AVal) (__xal_var_bg : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fg) (aGuard (aIn61 __xal_var_bg) (aRet61 (let __xal_var_a := (touch_kit_kernel_rgba_a __xal_var_fg); (let __xal_var_inv := (aFxSub (AVal.int 255) __xal_var_a); (let __xal_var_r := (aFxDiv (aFxAdd (aFxAdd (aFxMul (touch_kit_kernel_rgba_r __xal_var_fg) __xal_var_a) (aFxMul (touch_kit_kernel_rgba_r __xal_var_bg) __xal_var_inv)) (AVal.int 127)) (AVal.int 255)); (let __xal_var_g := (aFxDiv (aFxAdd (aFxAdd (aFxMul (touch_kit_kernel_rgba_g __xal_var_fg) __xal_var_a) (aFxMul (touch_kit_kernel_rgba_g __xal_var_bg) __xal_var_inv)) (AVal.int 127)) (AVal.int 255)); (let __xal_var_b := (aFxDiv (aFxAdd (aFxAdd (aFxMul (touch_kit_kernel_rgba_b __xal_var_fg) __xal_var_a) (aFxMul (touch_kit_kernel_rgba_b __xal_var_bg) __xal_var_inv)) (AVal.int 127)) (AVal.int 255)); (touch_kit_kernel_rgba_pack __xal_var_r __xal_var_g __xal_var_b (AVal.int 255))))))))))

def touch_kit_kernel_blend_rgba_over_typed (__xal_var_fg : Int) (__xal_var_bg : Int) : Int :=
  (let __xal_var_a := (touch_kit_kernel_rgba_a_typed __xal_var_fg); (let __xal_var_inv := (aFxSubInt 255 __xal_var_a); (let __xal_var_r := (aFxDivInt (aFxAddInt (aFxAddInt (aFxMulInt (touch_kit_kernel_rgba_r_typed __xal_var_fg) __xal_var_a) (aFxMulInt (touch_kit_kernel_rgba_r_typed __xal_var_bg) __xal_var_inv)) 127) 255); (let __xal_var_g := (aFxDivInt (aFxAddInt (aFxAddInt (aFxMulInt (touch_kit_kernel_rgba_g_typed __xal_var_fg) __xal_var_a) (aFxMulInt (touch_kit_kernel_rgba_g_typed __xal_var_bg) __xal_var_inv)) 127) 255); (let __xal_var_b := (aFxDivInt (aFxAddInt (aFxAddInt (aFxMulInt (touch_kit_kernel_rgba_b_typed __xal_var_fg) __xal_var_a) (aFxMulInt (touch_kit_kernel_rgba_b_typed __xal_var_bg) __xal_var_inv)) 127) 255); (touch_kit_kernel_rgba_pack_typed __xal_var_r __xal_var_g __xal_var_b 255))))))

/-- Alien type: (c : Int) -> Int -/
def touch_kit_kernel_srgb_chan_lin_q16 (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 ((fun __xal_var_idx __xal_var_lut => (aAt __xal_var_lut __xal_var_idx)) (touch_proto_ids_am_clamp_i64 __xal_var_c (AVal.int 0) (AVal.int 255)) (AVal.vec [(AVal.int 0), (AVal.int 20), (AVal.int 40), (AVal.int 60), (AVal.int 80), (AVal.int 99), (AVal.int 119), (AVal.int 139), (AVal.int 159), (AVal.int 179), (AVal.int 199), (AVal.int 219), (AVal.int 241), (AVal.int 264), (AVal.int 288), (AVal.int 313), (AVal.int 340), (AVal.int 367), (AVal.int 396), (AVal.int 427), (AVal.int 458), (AVal.int 491), (AVal.int 526), (AVal.int 562), (AVal.int 599), (AVal.int 637), (AVal.int 677), (AVal.int 718), (AVal.int 761), (AVal.int 805), (AVal.int 851), (AVal.int 898), (AVal.int 947), (AVal.int 997), (AVal.int 1048), (AVal.int 1101), (AVal.int 1156), (AVal.int 1212), (AVal.int 1270), (AVal.int 1330), (AVal.int 1391), (AVal.int 1453), (AVal.int 1517), (AVal.int 1583), (AVal.int 1651), (AVal.int 1720), (AVal.int 1790), (AVal.int 1863), (AVal.int 1937), (AVal.int 2013), (AVal.int 2090), (AVal.int 2170), (AVal.int 2250), (AVal.int 2333), (AVal.int 2418), (AVal.int 2504), (AVal.int 2592), (AVal.int 2681), (AVal.int 2773), (AVal.int 2866), (AVal.int 2961), (AVal.int 3058), (AVal.int 3157), (AVal.int 3258), (AVal.int 3360), (AVal.int 3464), (AVal.int 3570), (AVal.int 3678), (AVal.int 3788), (AVal.int 3900), (AVal.int 4014), (AVal.int 4129), (AVal.int 4247), (AVal.int 4366), (AVal.int 4488), (AVal.int 4611), (AVal.int 4736), (AVal.int 4864), (AVal.int 4993), (AVal.int 5124), (AVal.int 5257), (AVal.int 5392), (AVal.int 5530), (AVal.int 5669), (AVal.int 5810), (AVal.int 5953), (AVal.int 6099), (AVal.int 6246), (AVal.int 6395), (AVal.int 6547), (AVal.int 6700), (AVal.int 6856), (AVal.int 7014), (AVal.int 7174), (AVal.int 7335), (AVal.int 7500), (AVal.int 7666), (AVal.int 7834), (AVal.int 8004), (AVal.int 8177), (AVal.int 8352), (AVal.int 8528), (AVal.int 8708), (AVal.int 8889), (AVal.int 9072), (AVal.int 9258), (AVal.int 9445), (AVal.int 9635), (AVal.int 9828), (AVal.int 10022), (AVal.int 10219), (AVal.int 10417), (AVal.int 10619), (AVal.int 10822), (AVal.int 11028), (AVal.int 11235), (AVal.int 11446), (AVal.int 11658), (AVal.int 11873), (AVal.int 12090), (AVal.int 12309), (AVal.int 12530), (AVal.int 12754), (AVal.int 12980), (AVal.int 13209), (AVal.int 13440), (AVal.int 13673), (AVal.int 13909), (AVal.int 14146), (AVal.int 14387), (AVal.int 14629), (AVal.int 14874), (AVal.int 15122), (AVal.int 15371), (AVal.int 15623), (AVal.int 15878), (AVal.int 16135), (AVal.int 16394), (AVal.int 16656), (AVal.int 16920), (AVal.int 17187), (AVal.int 17456), (AVal.int 17727), (AVal.int 18001), (AVal.int 18277), (AVal.int 18556), (AVal.int 18837), (AVal.int 19121), (AVal.int 19407), (AVal.int 19696), (AVal.int 19987), (AVal.int 20281), (AVal.int 20577), (AVal.int 20876), (AVal.int 21177), (AVal.int 21481), (AVal.int 21787), (AVal.int 22096), (AVal.int 22407), (AVal.int 22721), (AVal.int 23038), (AVal.int 23357), (AVal.int 23678), (AVal.int 24002), (AVal.int 24329), (AVal.int 24658), (AVal.int 24990), (AVal.int 25325), (AVal.int 25662), (AVal.int 26001), (AVal.int 26344), (AVal.int 26688), (AVal.int 27036), (AVal.int 27386), (AVal.int 27739), (AVal.int 28094), (AVal.int 28452), (AVal.int 28813), (AVal.int 29176), (AVal.int 29542), (AVal.int 29911), (AVal.int 30282), (AVal.int 30656), (AVal.int 31033), (AVal.int 31412), (AVal.int 31794), (AVal.int 32179), (AVal.int 32567), (AVal.int 32957), (AVal.int 33350), (AVal.int 33745), (AVal.int 34143), (AVal.int 34544), (AVal.int 34948), (AVal.int 35355), (AVal.int 35764), (AVal.int 36176), (AVal.int 36591), (AVal.int 37008), (AVal.int 37429), (AVal.int 37852), (AVal.int 38278), (AVal.int 38706), (AVal.int 39138), (AVal.int 39572), (AVal.int 40009), (AVal.int 40449), (AVal.int 40891), (AVal.int 41337), (AVal.int 41785), (AVal.int 42236), (AVal.int 42690), (AVal.int 43147), (AVal.int 43606), (AVal.int 44069), (AVal.int 44534), (AVal.int 45002), (AVal.int 45473), (AVal.int 45947), (AVal.int 46423), (AVal.int 46903), (AVal.int 47385), (AVal.int 47871), (AVal.int 48359), (AVal.int 48850), (AVal.int 49344), (AVal.int 49841), (AVal.int 50341), (AVal.int 50844), (AVal.int 51349), (AVal.int 51858), (AVal.int 52369), (AVal.int 52884), (AVal.int 53401), (AVal.int 53921), (AVal.int 54445), (AVal.int 54971), (AVal.int 55500), (AVal.int 56032), (AVal.int 56567), (AVal.int 57105), (AVal.int 57646), (AVal.int 58190), (AVal.int 58737), (AVal.int 59287), (AVal.int 59840), (AVal.int 60396), (AVal.int 60955), (AVal.int 61517), (AVal.int 62082), (AVal.int 62650), (AVal.int 63221), (AVal.int 63795), (AVal.int 64372), (AVal.int 64952), (AVal.int 65535)]))))

/-- Alien type: (rgba : Int) -> Int -/
def touch_kit_kernel_wcag_lum_q16 (__xal_var_rgba : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rgba) (aRet61 ((fun __xal_var_lr __xal_var_lg __xal_var_lb => (aFxDiv (aFxAdd (aFxAdd (aFxMul (AVal.int 2126) __xal_var_lr) (aFxMul (AVal.int 7152) __xal_var_lg)) (aFxMul (AVal.int 722) __xal_var_lb)) (AVal.int 10000))) (touch_kit_kernel_srgb_chan_lin_q16 (touch_kit_kernel_rgba_r __xal_var_rgba)) (touch_kit_kernel_srgb_chan_lin_q16 (touch_kit_kernel_rgba_g __xal_var_rgba)) (touch_kit_kernel_srgb_chan_lin_q16 (touch_kit_kernel_rgba_b __xal_var_rgba)))))

/-- Alien type: (c1 : Int) -> (c2 : Int) -> Int -/
def touch_kit_kernel_wcag_contrast_q8 (__xal_var_c1 : AVal) (__xal_var_c2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c1) (aGuard (aIn61 __xal_var_c2) (aRet61 (if aTruth (let __xal_or := (aNot (aFxEq (touch_kit_kernel_rgba_a __xal_var_c1) (AVal.int 255))); if aTruth __xal_or then __xal_or else (aNot (aFxEq (touch_kit_kernel_rgba_a __xal_var_c2) (AVal.int 255)))) then (AVal.int 0) else (let __xal_var_la := (touch_kit_kernel_wcag_lum_q16 __xal_var_c1); (let __xal_var_lb := (touch_kit_kernel_wcag_lum_q16 __xal_var_c2); (let __xal_var_hi := (if aTruth (aFxGe __xal_var_la __xal_var_lb) then __xal_var_la else __xal_var_lb); (let __xal_var_lo := (if aTruth (aFxGe __xal_var_la __xal_var_lb) then __xal_var_lb else __xal_var_la); (aFxDiv (aFxMul (AVal.int 256) (aFxAdd (aFxMul (AVal.int 20) __xal_var_hi) (AVal.int 65535))) (aFxAdd (aFxMul (AVal.int 20) __xal_var_lo) (AVal.int 65535)))))))))))

/-- Alien type: (sid : Int) -> Bool -/
def touch_kit_kernel_present_id_valid_p (__xal_var_sid : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sid) (if aTruth (aFxGe __xal_var_sid (AVal.int 1)) then (aFxLe __xal_var_sid (AVal.int 4294967295)) else AVal.nil))

@[simp] def touch_kit_kernel_present_id_valid_p_typed (__xal_var_sid : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_sid) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_sid) <= (aFxWrap 4294967295))))

/-- Alien type: (depth : Int) -> (top_kind : Int) -> (new_kind : Int) -> (has_dup : Bool) -> Bool -/
def touch_kit_kernel_present_can_push_p (__xal_var_depth : AVal) (__xal_var_top_45_kind : AVal) (__xal_var_new_45_kind : AVal) (__xal_var_has_45_dup : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_top_45_kind) (aGuard (aIn61 __xal_var_new_45_kind) (if aTruth (aFxGe __xal_var_depth (AVal.int 0)) then (if aTruth (aFxLt __xal_var_depth touch_proto_ids_am_max_present_depth) then (if aTruth (aNot __xal_var_has_45_dup) then (if aTruth (let __xal_or := (aFxEq __xal_var_new_45_kind touch_proto_ids_am_pres_nav); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_new_45_kind touch_proto_ids_am_pres_sheet); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_new_45_kind touch_proto_ids_am_pres_alert))) then (let __xal_or := (aFxEq __xal_var_depth (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_top_45_kind touch_proto_ids_am_pres_nav)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def touch_kit_kernel_present_can_push_p_typed (__xal_var_depth : Int) (__xal_var_top_45_kind : Int) (__xal_var_new_45_kind : Int) (__xal_var_has_45_dup : Bool) : Bool :=
  (if _h : (aFxWrap __xal_var_depth) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_depth) < (aFxWrap touch_proto_ids_am_max_present_depth_typed) then (if _h : (!__xal_var_has_45_dup) then (if _h : (if _h : (aFxWrap __xal_var_new_45_kind) = (aFxWrap touch_proto_ids_am_pres_nav_typed) then true else (if _h : (aFxWrap __xal_var_new_45_kind) = (aFxWrap touch_proto_ids_am_pres_sheet_typed) then true else (decide ((aFxWrap __xal_var_new_45_kind) = (aFxWrap touch_proto_ids_am_pres_alert_typed))))) then (if _h : (aFxWrap __xal_var_depth) = (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_top_45_kind) = (aFxWrap touch_proto_ids_am_pres_nav_typed)))) else false) else false) else false) else false)

/-- Alien type: (depth : Int) -> (host_resulting_depth : Int) -> Int -/
def touch_kit_kernel_present_pop_depth (__xal_var_depth : AVal) (__xal_var_host_45_resulting_45_depth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_host_45_resulting_45_depth) (aRet61 ((fun __xal_var_d __xal_var_h => (if aTruth (aFxLe __xal_var_d __xal_var_h) then __xal_var_d else __xal_var_h)) (touch_proto_ids_am_clamp_i64 __xal_var_depth (AVal.int 0) touch_proto_ids_am_max_present_depth) (touch_proto_ids_am_clamp_i64 __xal_var_host_45_resulting_45_depth (AVal.int 0) (aFxSub touch_proto_ids_am_max_present_depth (AVal.int 1)))))))

@[simp] def touch_kit_kernel_present_pop_depth_typed (__xal_var_depth : Int) (__xal_var_host_45_resulting_45_depth : Int) : Int :=
  (let __xal_pb_0 := (touch_proto_ids_am_clamp_i64_typed __xal_var_depth 0 touch_proto_ids_am_max_present_depth_typed); (let __xal_pb_1 := (touch_proto_ids_am_clamp_i64_typed __xal_var_host_45_resulting_45_depth 0 (aFxSubInt touch_proto_ids_am_max_present_depth_typed 1)); (let __xal_var_d := __xal_pb_0; (let __xal_var_h := __xal_pb_1; (if _h : (aFxWrap __xal_var_d) <= (aFxWrap __xal_var_h) then __xal_var_d else __xal_var_h)))))

/-- Alien type: (depth : Int) -> Int -/
def touch_kit_kernel_present_pop_to_root_depth (__xal_var_depth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_depth) (aRet61 (if aTruth (aFxGe __xal_var_depth (AVal.int 0)) then (AVal.int 0) else (AVal.int 0))))

def touch_kit_kernel_present_pop_to_root_depth_int (__xal_var_depth : Int) : Int :=
  (if (aFxWrap __xal_var_depth) >= (aFxWrap 0) then 0 else 0)

@[simp] def touch_kit_kernel_present_pop_to_root_depth_typed (__xal_var_depth : Int) : Int :=
  (if _h : (aFxWrap __xal_var_depth) >= (aFxWrap 0) then 0 else 0)

/-- Alien type: (st : TouchKitKernelCollapsestate) -> (hoff : Int) -> (fscr : Int) -> TouchKitKernelCollapsestate -/
def touch_kit_kernel_cs_with (__xal_var_st : AVal) (__xal_var_hoff : AVal) (__xal_var_fscr : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_st) __xal_var_st (aGuard (aIn61 __xal_var_hoff) (aGuard (aIn61 __xal_var_fscr) (let __xal_ret := (touch_kit_kernel_make_collapsestate (touch_kit_kernel_collapsestate_expanded_h_q4 __xal_var_st) (touch_kit_kernel_collapsestate_collapsed_h_q4 __xal_var_st) __xal_var_hoff __xal_var_fscr (touch_kit_kernel_collapsestate_max_feed_scroll_q4 __xal_var_st) (touch_kit_kernel_collapsestate_geom_gen __xal_var_st) (touch_kit_kernel_collapsestate_jump_gen __xal_var_st)); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_ret) __xal_ret __xal_ret)))))

@[simp] def touch_kit_kernel_cs_with_typed (__xal_var_st : TouchKitKernelCollapsestate) (__xal_var_hoff : Int) (__xal_var_fscr : Int) : TouchKitKernelCollapsestate :=
  (TouchKitKernelCollapsestate.mk __xal_var_st.expanded_h_q4 __xal_var_st.collapsed_h_q4 __xal_var_hoff __xal_var_fscr __xal_var_st.max_feed_scroll_q4 __xal_var_st.geom_gen __xal_var_st.jump_gen)

/-- Alien type: (st : TouchKitKernelCollapsestate) -> (delta_q4 : Int) -> TouchKitKernelCollapsestep -/
def touch_kit_kernel_collapse_step (__xal_var_st : AVal) (__xal_var_delta_45_q4 : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_st) __xal_var_st (aGuard (aIn61 __xal_var_delta_45_q4) (let __xal_ret := (let __xal_var_span := (aFxSub (touch_kit_kernel_collapsestate_expanded_h_q4 __xal_var_st) (touch_kit_kernel_collapsestate_collapsed_h_q4 __xal_var_st)); (let __xal_var_hoff := (touch_kit_kernel_collapsestate_header_offset_q4 __xal_var_st); (let __xal_var_fscr := (touch_kit_kernel_collapsestate_feed_scroll_q4 __xal_var_st); (let __xal_var_fmax := (touch_kit_kernel_collapsestate_max_feed_scroll_q4 __xal_var_st); (if aTruth (aFxEq __xal_var_delta_45_q4 (AVal.int 0)) then (touch_kit_kernel_make_collapsestep __xal_var_st touch_kit_kernel_consume_none (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0)) else (if aTruth (aFxGt __xal_var_delta_45_q4 (AVal.int 0)) then (let __xal_var_rem_45_h := (aFxSub __xal_var_span __xal_var_hoff); (if aTruth (aFxGt __xal_var_rem_45_h (AVal.int 0)) then (let __xal_var_h_45_step := (if aTruth (aFxLe __xal_var_delta_45_q4 __xal_var_rem_45_h) then __xal_var_delta_45_q4 else __xal_var_rem_45_h); (touch_kit_kernel_make_collapsestep (touch_kit_kernel_cs_with __xal_var_st (aFxAdd __xal_var_hoff __xal_var_h_45_step) __xal_var_fscr) touch_kit_kernel_consume_header __xal_var_h_45_step (AVal.int 0) (aFxSub __xal_var_delta_45_q4 __xal_var_h_45_step) (AVal.int 0))) else (let __xal_var_rem_45_f := (aFxSub __xal_var_fmax __xal_var_fscr); (if aTruth (aFxGt __xal_var_rem_45_f (AVal.int 0)) then (let __xal_var_f_45_step := (if aTruth (aFxLe __xal_var_delta_45_q4 __xal_var_rem_45_f) then __xal_var_delta_45_q4 else __xal_var_rem_45_f); (touch_kit_kernel_make_collapsestep (touch_kit_kernel_cs_with __xal_var_st __xal_var_hoff (aFxAdd __xal_var_fscr __xal_var_f_45_step)) touch_kit_kernel_consume_feed (AVal.int 0) __xal_var_f_45_step (AVal.int 0) (aFxSub __xal_var_delta_45_q4 __xal_var_f_45_step))) else (touch_kit_kernel_make_collapsestep __xal_var_st touch_kit_kernel_consume_none (AVal.int 0) (AVal.int 0) (AVal.int 0) __xal_var_delta_45_q4))))) else (if aTruth (aFxGt __xal_var_fscr (AVal.int 0)) then (let __xal_var_neg_45_f := (aFxSub (AVal.int 0) __xal_var_fscr); (let __xal_var_f_45_step := (if aTruth (aFxGe __xal_var_delta_45_q4 __xal_var_neg_45_f) then __xal_var_delta_45_q4 else __xal_var_neg_45_f); (touch_kit_kernel_make_collapsestep (touch_kit_kernel_cs_with __xal_var_st __xal_var_hoff (aFxAdd __xal_var_fscr __xal_var_f_45_step)) touch_kit_kernel_consume_feed (AVal.int 0) __xal_var_f_45_step (aFxSub __xal_var_delta_45_q4 __xal_var_f_45_step) (AVal.int 0)))) else (if aTruth (aFxGt __xal_var_hoff (AVal.int 0)) then (let __xal_var_neg_45_h := (aFxSub (AVal.int 0) __xal_var_hoff); (let __xal_var_h_45_step := (if aTruth (aFxGe __xal_var_delta_45_q4 __xal_var_neg_45_h) then __xal_var_delta_45_q4 else __xal_var_neg_45_h); (touch_kit_kernel_make_collapsestep (touch_kit_kernel_cs_with __xal_var_st (aFxAdd __xal_var_hoff __xal_var_h_45_step) __xal_var_fscr) touch_kit_kernel_consume_header __xal_var_h_45_step (AVal.int 0) (AVal.int 0) (aFxSub __xal_var_delta_45_q4 __xal_var_h_45_step)))) else (touch_kit_kernel_make_collapsestep __xal_var_st touch_kit_kernel_consume_none (AVal.int 0) (AVal.int 0) (AVal.int 0) __xal_var_delta_45_q4))))))))); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (st : TouchKitKernelCollapsestate) -> (new_exp : Int) -> (new_col : Int) -> (new_max_feed : Int) -> TouchKitKernelCollapsestate -/
def touch_kit_kernel_collapse_rebound (__xal_var_st : AVal) (__xal_var_new_45_exp : AVal) (__xal_var_new_45_col : AVal) (__xal_var_new_45_max_45_feed : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_st) __xal_var_st (aGuard (aIn61 __xal_var_new_45_exp) (aGuard (aIn61 __xal_var_new_45_col) (aGuard (aIn61 __xal_var_new_45_max_45_feed) (let __xal_ret := (let __xal_var_exp_45_c := (touch_proto_ids_am_clamp_i64 __xal_var_new_45_exp (AVal.int 0) touch_proto_ids_am_q4_coord_max); (let __xal_var_col_45_c := (touch_proto_ids_am_clamp_i64 __xal_var_new_45_col (AVal.int 0) __xal_var_exp_45_c); (let __xal_var_span := (aFxSub __xal_var_exp_45_c __xal_var_col_45_c); (let __xal_var_fmax := (touch_proto_ids_am_clamp_i64 __xal_var_new_45_max_45_feed (AVal.int 0) touch_kit_kernel_tk_lazy_scroll_max_q4); (touch_kit_kernel_make_collapsestate __xal_var_exp_45_c __xal_var_col_45_c (touch_proto_ids_am_clamp_i64 (touch_kit_kernel_collapsestate_header_offset_q4 __xal_var_st) (AVal.int 0) __xal_var_span) (touch_proto_ids_am_clamp_i64 (touch_kit_kernel_collapsestate_feed_scroll_q4 __xal_var_st) (AVal.int 0) __xal_var_fmax) __xal_var_fmax (aFxAdd (touch_kit_kernel_collapsestate_geom_gen __xal_var_st) (AVal.int 1)) (touch_kit_kernel_collapsestate_jump_gen __xal_var_st)))))); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (st : TouchKitKernelCollapsestate) -> (target_feed_q4 : Int) -> (expand_header : Bool) -> TouchKitKernelCollapsestate -/
def touch_kit_kernel_collapse_sync_jump (__xal_var_st : AVal) (__xal_var_target_45_feed_45_q4 : AVal) (__xal_var_expand_45_header : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_st) __xal_var_st (aGuard (aIn61 __xal_var_target_45_feed_45_q4) (let __xal_ret := (let __xal_var_fmax := (touch_kit_kernel_collapsestate_max_feed_scroll_q4 __xal_var_st); (touch_kit_kernel_make_collapsestate (touch_kit_kernel_collapsestate_expanded_h_q4 __xal_var_st) (touch_kit_kernel_collapsestate_collapsed_h_q4 __xal_var_st) (if aTruth __xal_var_expand_45_header then (AVal.int 0) else (touch_kit_kernel_collapsestate_header_offset_q4 __xal_var_st)) (touch_proto_ids_am_clamp_i64 __xal_var_target_45_feed_45_q4 (AVal.int 0) __xal_var_fmax) __xal_var_fmax (touch_kit_kernel_collapsestate_geom_gen __xal_var_st) (aFxAdd (touch_kit_kernel_collapsestate_jump_gen __xal_var_st) (AVal.int 1)))); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (st : TouchKitKernelCollapsestate) -> TouchKitKernelCollapsestate -/
def touch_kit_kernel_collapse_expand_explicit (__xal_var_st : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_var_st) __xal_var_st (let __xal_ret := (touch_kit_kernel_cs_with __xal_var_st (AVal.int 0) (touch_kit_kernel_collapsestate_feed_scroll_q4 __xal_var_st)); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7) __xal_ret) __xal_ret __xal_ret)))

@[simp] def touch_kit_kernel_collapse_expand_explicit_typed (__xal_var_st : TouchKitKernelCollapsestate) : TouchKitKernelCollapsestate :=
  (touch_kit_kernel_cs_with_typed __xal_var_st 0 __xal_var_st.feed_scroll_q4)

/-- Alien type: (am_mask : Int) -> (kit_mask : Int) -> (req_am : Int) -> (req_kit : Int) -> Bool -/
def touch_kit_kernel_kit_cap_allowed_p (__xal_var_am_45_mask : AVal) (__xal_var_kit_45_mask : AVal) (__xal_var_req_45_am : AVal) (__xal_var_req_45_kit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_am_45_mask) (aGuard (aIn61 __xal_var_kit_45_mask) (aGuard (aIn61 __xal_var_req_45_am) (aGuard (aIn61 __xal_var_req_45_kit) (if aTruth (aFxEq (aFxAnd __xal_var_am_45_mask __xal_var_req_45_am) __xal_var_req_45_am) then (aFxEq (aFxAnd __xal_var_kit_45_mask __xal_var_req_45_kit) __xal_var_req_45_kit) else AVal.nil)))))

@[simp] def touch_kit_kernel_kit_cap_allowed_p_typed (__xal_var_am_45_mask : Int) (__xal_var_kit_45_mask : Int) (__xal_var_req_45_am : Int) (__xal_var_req_45_kit : Int) : Bool :=
  ((decide ((aFxWrap (aFxAndInt __xal_var_am_45_mask __xal_var_req_45_am)) = (aFxWrap __xal_var_req_45_am))) && (decide ((aFxWrap (aFxAndInt __xal_var_kit_45_mask __xal_var_req_45_kit)) = (aFxWrap __xal_var_req_45_kit))))

/-- Alien type: (val : Int) -> (lo : Int) -> (hi : Int) -> (step : Int) -> Int -/
def touch_kit_kernel_slider_snap_q4 (__xal_var_val : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) (__xal_var_step : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_val) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_step) (aRet61 ((fun __xal_var_cmax __xal_var_cmin => (if aTruth (let __xal_or := (aFxLt __xal_var_lo __xal_var_cmin); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_hi __xal_var_cmax); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_lo __xal_var_hi); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_step (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_step __xal_var_cmax))))) then __xal_var_lo else (let __xal_var_clamped := (touch_proto_ids_am_clamp_i64 __xal_var_val __xal_var_lo __xal_var_hi); (let __xal_var_span := (aFxSub __xal_var_hi __xal_var_lo); (let __xal_var_last_45_tick := (aFxAdd __xal_var_lo (aFxMul (aFxDiv __xal_var_span __xal_var_step) __xal_var_step)); (if aTruth (aFxLe __xal_var_clamped __xal_var_last_45_tick) then (let __xal_var_rem := (aFxMod (aFxSub __xal_var_clamped __xal_var_lo) __xal_var_step); (let __xal_var_base := (aFxSub __xal_var_clamped __xal_var_rem); (if aTruth (aFxGe (aFxMul __xal_var_rem (AVal.int 2)) __xal_var_step) then (aFxAdd __xal_var_base __xal_var_step) else __xal_var_base))) else (if aTruth (aFxGe (aFxSub __xal_var_clamped __xal_var_last_45_tick) (aFxSub __xal_var_hi __xal_var_clamped)) then __xal_var_hi else __xal_var_last_45_tick))))))) touch_proto_ids_am_q4_coord_max (aFxSub (AVal.int 0) touch_proto_ids_am_q4_coord_max)))))))

def touch_kit_kernel_slider_snap_q4_typed (__xal_var_val : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) (__xal_var_step : Int) : Int :=
  (let __xal_pb_0 := touch_proto_ids_am_q4_coord_max_typed; (let __xal_pb_1 := (aFxSubInt 0 touch_proto_ids_am_q4_coord_max_typed); (let __xal_var_cmax := __xal_pb_0; (let __xal_var_cmin := __xal_pb_1; (if _h : (((((decide ((aFxWrap __xal_var_lo) < (aFxWrap __xal_var_cmin))) || (decide ((aFxWrap __xal_var_hi) > (aFxWrap __xal_var_cmax)))) || (decide ((aFxWrap __xal_var_lo) > (aFxWrap __xal_var_hi)))) || (decide ((aFxWrap __xal_var_step) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_step) > (aFxWrap __xal_var_cmax)))) then __xal_var_lo else (let __xal_var_clamped := (touch_proto_ids_am_clamp_i64_typed __xal_var_val __xal_var_lo __xal_var_hi); (let __xal_var_span := (aFxSubInt __xal_var_hi __xal_var_lo); (let __xal_var_last_45_tick := (aFxAddInt __xal_var_lo (aFxMulInt (aFxDivInt __xal_var_span __xal_var_step) __xal_var_step)); (if _h : (aFxWrap __xal_var_clamped) <= (aFxWrap __xal_var_last_45_tick) then (let __xal_var_rem := (aFxModInt (aFxSubInt __xal_var_clamped __xal_var_lo) __xal_var_step); (let __xal_var_base := (aFxSubInt __xal_var_clamped __xal_var_rem); (if _h : (aFxWrap (aFxMulInt __xal_var_rem 2)) >= (aFxWrap __xal_var_step) then (aFxAddInt __xal_var_base __xal_var_step) else __xal_var_base))) else (if _h : (aFxWrap (aFxSubInt __xal_var_clamped __xal_var_last_45_tick)) >= (aFxWrap (aFxSubInt __xal_var_hi __xal_var_clamped)) then __xal_var_hi else __xal_var_last_45_tick))))))))))

/-- Alien type: (total_items : Int) -> (cols : Int) -> Int -/
def touch_kit_kernel_grid_row_count (__xal_var_total_45_items : AVal) (__xal_var_cols : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_total_45_items) (aGuard (aIn61 __xal_var_cols) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_total_45_items (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_cols (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_cols (AVal.int 6)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_total_45_items touch_proto_ids_am_max_lazy_total)))) then (AVal.int 0) else (aFxDiv (aFxAdd __xal_var_total_45_items (aFxSub __xal_var_cols (AVal.int 1))) __xal_var_cols)))))

@[simp] def touch_kit_kernel_grid_row_count_typed (__xal_var_total_45_items : Int) (__xal_var_cols : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_total_45_items) <= (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_cols) < (aFxWrap 1) then true else (if _h : (aFxWrap __xal_var_cols) > (aFxWrap 6) then true else (decide ((aFxWrap __xal_var_total_45_items) > (aFxWrap touch_proto_ids_am_max_lazy_total_typed)))))) then 0 else (aFxDivInt (aFxAddInt __xal_var_total_45_items (aFxSubInt __xal_var_cols 1)) __xal_var_cols))

/-- Alien type: (req_active : Bool) -> (cur_gen : Int) -> (cur_tok : Int) -> (req_gen : Int) -> (req_tok : Int) -> Bool -/
def touch_kit_kernel_page_can_consume_p (__xal_var_req_45_active : AVal) (__xal_var_cur_45_gen : AVal) (__xal_var_cur_45_tok : AVal) (__xal_var_req_45_gen : AVal) (__xal_var_req_45_tok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_gen) (aGuard (aIn61 __xal_var_cur_45_tok) (aGuard (aIn61 __xal_var_req_45_gen) (aGuard (aIn61 __xal_var_req_45_tok) (if aTruth __xal_var_req_45_active then (if aTruth (aFxEq __xal_var_req_45_gen __xal_var_cur_45_gen) then (aFxEq __xal_var_req_45_tok __xal_var_cur_45_tok) else AVal.nil) else AVal.nil)))))

@[simp] def touch_kit_kernel_page_can_consume_p_typed (__xal_var_req_45_active : Bool) (__xal_var_cur_45_gen : Int) (__xal_var_cur_45_tok : Int) (__xal_var_req_45_gen : Int) (__xal_var_req_45_tok : Int) : Bool :=
  ((__xal_var_req_45_active && (decide ((aFxWrap __xal_var_req_45_gen) = (aFxWrap __xal_var_cur_45_gen)))) && (decide ((aFxWrap __xal_var_req_45_tok) = (aFxWrap __xal_var_cur_45_tok))))

/-- Alien type: (req_active : Bool) -> (cur_gen : Int) -> (cur_tok : Int) -> (req_gen : Int) -> (req_tok : Int) -> TouchKitKernelPageconsumeresult -/
def touch_kit_kernel_page_consume_terminal (__xal_var_req_45_active : AVal) (__xal_var_cur_45_gen : AVal) (__xal_var_cur_45_tok : AVal) (__xal_var_req_45_gen : AVal) (__xal_var_req_45_tok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_gen) (aGuard (aIn61 __xal_var_cur_45_tok) (aGuard (aIn61 __xal_var_req_45_gen) (aGuard (aIn61 __xal_var_req_45_tok) (let __xal_ret := (if aTruth (touch_kit_kernel_page_can_consume_p __xal_var_req_45_active __xal_var_cur_45_gen __xal_var_cur_45_tok __xal_var_req_45_gen __xal_var_req_45_tok) then (touch_kit_kernel_make_pageconsumeresult aTrue AVal.nil) else (touch_kit_kernel_make_pageconsumeresult AVal.nil __xal_var_req_45_active)); (aGuardTy ((aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2) __xal_ret) __xal_ret __xal_ret))))))

@[simp] def touch_kit_kernel_page_consume_terminal_typed (__xal_var_req_45_active : Bool) (__xal_var_cur_45_gen : Int) (__xal_var_cur_45_tok : Int) (__xal_var_req_45_gen : Int) (__xal_var_req_45_tok : Int) : TouchKitKernelPageconsumeresult :=
  (if _h : (touch_kit_kernel_page_can_consume_p_typed __xal_var_req_45_active __xal_var_cur_45_gen __xal_var_cur_45_tok __xal_var_req_45_gen __xal_var_req_45_tok) then (TouchKitKernelPageconsumeresult.mk true false) else (TouchKitKernelPageconsumeresult.mk false __xal_var_req_45_active))

/-- Alien type: (s : List UInt8) -> (i : Int) -> (n : Int) -> (acc : Int) -> Int -/
def touch_kit_kernel_dl_parse_loop (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_n : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_acc) (aRet61 (if aTruth (aFxGe __xal_var_i __xal_var_n) then (if aTruth (aFxGt __xal_var_acc (AVal.int 0)) then __xal_var_acc else (AVal.int (-1))) else (let __xal_var_b := (aCharCodeAt __xal_var_s __xal_var_i); (if aTruth (let __xal_or := (aFxLt __xal_var_b (AVal.int 48)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_b (AVal.int 57))) then (AVal.int (-1)) else (let __xal_var_d := (aFxSub __xal_var_b (AVal.int 48)); (if aTruth (aFxGt __xal_var_acc (aFxDiv (aFxSub touch_proto_ids_am_i_mob_max __xal_var_d) (AVal.int 10))) then (AVal.int (-1)) else (touch_kit_kernel_dl_parse_loop fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n (aFxAdd (aFxMul __xal_var_acc (AVal.int 10)) __xal_var_d))))))))))))

/-- Alien type: (s : List UInt8) -> Int -/
def touch_kit_kernel_deep_link_parse_pos_id (fuel : Nat) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aRet61 (let __xal_var_n := (aLen __xal_var_s); (if aTruth (let __xal_or := (aFxLt __xal_var_n (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_n (AVal.int 18)); if aTruth __xal_or then __xal_or else (aFxEq (aCharCodeAt __xal_var_s (AVal.int 0)) (AVal.int 48)))) then (AVal.int (-1)) else (touch_kit_kernel_dl_parse_loop fuel __xal_var_s (AVal.int 0) __xal_var_n (AVal.int 0))))))

end TouchKitExtracted
