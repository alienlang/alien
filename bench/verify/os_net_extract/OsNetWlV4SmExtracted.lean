-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetWlV4SmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure Dualstackifcctx where
  ifc_id : Int
  ifc_epoch : Int
  state : Int
  link_kind : Int
  owe_unauth_ap : Bool
  own_ip4 : List UInt8
  prefix_len : Int
  gw_ip4 : List UInt8
  pinned_gw_mac : List UInt8
  rx_accepted : Int
  rx_dropped_stale : Int
  deriving Repr, DecidableEq

@[simp] def make_dualstackifcctx (__xal_var_ifc_45_id : AVal) (__xal_var_ifc_45_epoch : AVal) (__xal_var_state : AVal) (__xal_var_link_45_kind : AVal) (__xal_var_owe_45_unauth_45_ap : AVal) (__xal_var_own_45_ip4 : AVal) (__xal_var_prefix_45_len : AVal) (__xal_var_gw_45_ip4 : AVal) (__xal_var_pinned_45_gw_45_mac : AVal) (__xal_var_rx_45_accepted : AVal) (__xal_var_rx_45_dropped_45_stale : AVal) : AVal := (aGuard (aIn61 __xal_var_ifc_45_id) (aGuard (aIn61 __xal_var_ifc_45_epoch) (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_link_45_kind) (aGuardTy (aIsStr __xal_var_own_45_ip4) __xal_var_own_45_ip4 (aGuard (aIn61 __xal_var_prefix_45_len) (aGuardTy (aIsStr __xal_var_gw_45_ip4) __xal_var_gw_45_ip4 (aGuardTy (aIsStr __xal_var_pinned_45_gw_45_mac) __xal_var_pinned_45_gw_45_mac (aGuard (aIn61 __xal_var_rx_45_accepted) (aGuard (aIn61 __xal_var_rx_45_dropped_45_stale) (AVal.vec [AVal.sym "__struct_dualstackifcctx", __xal_var_ifc_45_id, __xal_var_ifc_45_epoch, __xal_var_state, __xal_var_link_45_kind, __xal_var_owe_45_unauth_45_ap, __xal_var_own_45_ip4, __xal_var_prefix_45_len, __xal_var_gw_45_ip4, __xal_var_pinned_45_gw_45_mac, __xal_var_rx_45_accepted, __xal_var_rx_45_dropped_45_stale])))))))))))
@[simp] def dualstackifcctx_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_dualstackifcctx", _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def dualstackifcctx_ifc_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def dualstackifcctx_with_ifc_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def dualstackifcctx_ifc_epoch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def dualstackifcctx_with_ifc_epoch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def dualstackifcctx_state (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def dualstackifcctx_with_state (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def dualstackifcctx_link_kind (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def dualstackifcctx_with_link_kind (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def dualstackifcctx_owe_unauth_ap (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aVecRef v (AVal.int 5))
@[simp] def dualstackifcctx_with_owe_unauth_ap (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aVecSet v (AVal.int 5) nv)
@[simp] def dualstackifcctx_own_ip4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (let __xal_ret := (aVecRef v (AVal.int 6)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def dualstackifcctx_with_own_ip4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 6) nv))
@[simp] def dualstackifcctx_prefix_len (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def dualstackifcctx_with_prefix_len (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def dualstackifcctx_gw_ip4 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (let __xal_ret := (aVecRef v (AVal.int 8)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def dualstackifcctx_with_gw_ip4 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 8) nv))
@[simp] def dualstackifcctx_pinned_gw_mac (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (let __xal_ret := (aVecRef v (AVal.int 9)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def dualstackifcctx_with_pinned_gw_mac (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 9) nv))
@[simp] def dualstackifcctx_rx_accepted (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 10)))
@[simp] def dualstackifcctx_with_rx_accepted (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 10) nv))
@[simp] def dualstackifcctx_rx_dropped_stale (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aRet61 (aVecRef v (AVal.int 11)))
@[simp] def dualstackifcctx_with_rx_dropped_stale (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 11) nv))

/-- Alien type: Int -/
def aoswl1_version_v2 : AVal :=
  (aRet61 (AVal.int 2))

def aoswl1_version_v2_int : Int :=
  2

@[simp] def aoswl1_version_v2_typed : Int :=
  2

/-- Alien type: Int -/
def max_ble_conns_v4 : AVal :=
  (aRet61 (AVal.int 4))

def max_ble_conns_v4_int : Int :=
  4

@[simp] def max_ble_conns_v4_typed : Int :=
  4

/-- Alien type: Int -/
def vlt_kind_os_ble_bond : AVal :=
  (aRet61 (AVal.int 12))

def vlt_kind_os_ble_bond_int : Int :=
  12

@[simp] def vlt_kind_os_ble_bond_typed : Int :=
  12

/-- Alien type: Int -/
def ble_v4_slot_free : AVal :=
  (aRet61 (AVal.int 0))

def ble_v4_slot_free_int : Int :=
  0

@[simp] def ble_v4_slot_free_typed : Int :=
  0

/-- Alien type: Int -/
def ble_v4_slot_active : AVal :=
  (aRet61 (AVal.int 1))

def ble_v4_slot_active_int : Int :=
  1

@[simp] def ble_v4_slot_active_typed : Int :=
  1

/-- Alien type: Int -/
def ble_v4_slot_retiring : AVal :=
  (aRet61 (AVal.int 2))

def ble_v4_slot_retiring_int : Int :=
  2

@[simp] def ble_v4_slot_retiring_typed : Int :=
  2

/-- Alien type: Int -/
def vlt_lock_unlocked : AVal :=
  (aRet61 (AVal.int 0))

def vlt_lock_unlocked_int : Int :=
  0

@[simp] def vlt_lock_unlocked_typed : Int :=
  0

/-- Alien type: Int -/
def vlt_lock_locking : AVal :=
  (aRet61 (AVal.int 1))

def vlt_lock_locking_int : Int :=
  1

@[simp] def vlt_lock_locking_typed : Int :=
  1

/-- Alien type: Int -/
def vlt_lock_locked : AVal :=
  (aRet61 (AVal.int 2))

def vlt_lock_locked_int : Int :=
  2

@[simp] def vlt_lock_locked_typed : Int :=
  2

/-- Alien type: Int -/
def vlt_lock_terminal : AVal :=
  (aRet61 (AVal.int 3))

def vlt_lock_terminal_int : Int :=
  3

@[simp] def vlt_lock_terminal_typed : Int :=
  3

/-- Alien type: Int -/
def bond_owner_none : AVal :=
  (aRet61 (AVal.int 0))

def bond_owner_none_int : Int :=
  0

@[simp] def bond_owner_none_typed : Int :=
  0

/-- Alien type: Int -/
def bond_owner_save : AVal :=
  (aRet61 (AVal.int 1))

def bond_owner_save_int : Int :=
  1

@[simp] def bond_owner_save_typed : Int :=
  1

/-- Alien type: Int -/
def bond_owner_revoke : AVal :=
  (aRet61 (AVal.int 2))

def bond_owner_revoke_int : Int :=
  2

@[simp] def bond_owner_revoke_typed : Int :=
  2

/-- Alien type: Int -/
def bond_dur_empty : AVal :=
  (aRet61 (AVal.int 0))

def bond_dur_empty_int : Int :=
  0

@[simp] def bond_dur_empty_typed : Int :=
  0

/-- Alien type: Int -/
def bond_dur_active : AVal :=
  (aRet61 (AVal.int 1))

def bond_dur_active_int : Int :=
  1

@[simp] def bond_dur_active_typed : Int :=
  1

/-- Alien type: Int -/
def bond_dur_revoked : AVal :=
  (aRet61 (AVal.int 2))

def bond_dur_revoked_int : Int :=
  2

@[simp] def bond_dur_revoked_typed : Int :=
  2

/-- Alien type: Int -/
def fo_ifc_up : AVal :=
  (aRet61 (AVal.int 0))

def fo_ifc_up_int : Int :=
  0

@[simp] def fo_ifc_up_typed : Int :=
  0

/-- Alien type: Int -/
def fo_ifc_fencing : AVal :=
  (aRet61 (AVal.int 1))

def fo_ifc_fencing_int : Int :=
  1

@[simp] def fo_ifc_fencing_typed : Int :=
  1

/-- Alien type: Int -/
def fo_ifc_down : AVal :=
  (aRet61 (AVal.int 2))

def fo_ifc_down_int : Int :=
  2

@[simp] def fo_ifc_down_typed : Int :=
  2

/-- Alien type: Int -/
def fo_ifc_starting : AVal :=
  (aRet61 (AVal.int 3))

def fo_ifc_starting_int : Int :=
  3

@[simp] def fo_ifc_starting_typed : Int :=
  3

/-- Alien type: Int -/
def fo_ifc_dead : AVal :=
  (aRet61 (AVal.int 4))

def fo_ifc_dead_int : Int :=
  4

@[simp] def fo_ifc_dead_typed : Int :=
  4

/-- Alien type: (old_st : Int) -> (new_st : Int) -> Bool -/
def valid_transition_p (__xal_var_old_45_st : AVal) (__xal_var_new_45_st : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_old_45_st) (aGuard (aIn61 __xal_var_new_45_st) (if aTruth (aFxEq __xal_var_old_45_st fo_ifc_dead) then AVal.nil else (if aTruth (aFxEq __xal_var_new_45_st fo_ifc_dead) then aTrue else (if aTruth (aFxEq __xal_var_old_45_st fo_ifc_starting) then (let __xal_or := (aFxEq __xal_var_new_45_st fo_ifc_up); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_new_45_st fo_ifc_down)) else (if aTruth (aFxEq __xal_var_old_45_st fo_ifc_up) then (aFxEq __xal_var_new_45_st fo_ifc_fencing) else (if aTruth (aFxEq __xal_var_old_45_st fo_ifc_fencing) then (aFxEq __xal_var_new_45_st fo_ifc_down) else (if aTruth (aFxEq __xal_var_old_45_st fo_ifc_down) then (let __xal_or := (aFxEq __xal_var_new_45_st fo_ifc_starting); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_new_45_st fo_ifc_up)) else AVal.nil))))))))

def valid_transition_p_typed (__xal_var_old_45_st : Int) (__xal_var_new_45_st : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_old_45_st) = (aFxWrap fo_ifc_dead_typed) then false else (if _h : (aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_dead_typed) then true else (if _h : (aFxWrap __xal_var_old_45_st) = (aFxWrap fo_ifc_starting_typed) then (if _h : (aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_up_typed) then true else (decide ((aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_down_typed)))) else (if _h : (aFxWrap __xal_var_old_45_st) = (aFxWrap fo_ifc_up_typed) then (decide ((aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_fencing_typed))) else (if _h : (aFxWrap __xal_var_old_45_st) = (aFxWrap fo_ifc_fencing_typed) then (decide ((aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_down_typed))) else (if _h : (aFxWrap __xal_var_old_45_st) = (aFxWrap fo_ifc_down_typed) then (if _h : (aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_starting_typed) then true else (decide ((aFxWrap __xal_var_new_45_st) = (aFxWrap fo_ifc_up_typed)))) else false))))))

/-- Alien type: (p : Dualstackifcctx) -> (b : Dualstackifcctx) -> Int -/
def compute_active_id (__xal_var_p : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) __xal_var_p) __xal_var_p (aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) __xal_var_b) __xal_var_b (aRet61 (if aTruth (aFxEq (dualstackifcctx_state __xal_var_p) fo_ifc_up) then (dualstackifcctx_ifc_id __xal_var_p) else (if aTruth (aFxEq (dualstackifcctx_state __xal_var_b) fo_ifc_up) then (dualstackifcctx_ifc_id __xal_var_b) else (AVal.int 0))))))

/-- Alien type: (c : Dualstackifcctx) -> Bool -/
def ctx_is_unauth_p (__xal_var_c : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_dualstackifcctx" 11) __xal_var_c) __xal_var_c (let __xal_or := (aFxEq (dualstackifcctx_link_kind __xal_var_c) (AVal.int 2)); if aTruth __xal_or then __xal_or else (dualstackifcctx_owe_unauth_ap __xal_var_c)))

end OsNetWlV4SmExtracted
