-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetWlSmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure Scanpubcommit where
  quarantined : Bool
  term_latch : Bool
  rfkill_or_requal : Bool
  permit_invalid : Bool
  seq_exhausted : Bool
  pub_seq : Int
  deriving Repr, DecidableEq

@[simp] def make_scanpubcommit (__xal_var_quarantined : AVal) (__xal_var_term_45_latch : AVal) (__xal_var_rfkill_45_or_45_requal : AVal) (__xal_var_permit_45_invalid : AVal) (__xal_var_seq_45_exhausted : AVal) (__xal_var_pub_45_seq : AVal) : AVal := (aGuard (aIn61 __xal_var_pub_45_seq) (AVal.vec [AVal.sym "__struct_scanpubcommit", __xal_var_quarantined, __xal_var_term_45_latch, __xal_var_rfkill_45_or_45_requal, __xal_var_permit_45_invalid, __xal_var_seq_45_exhausted, __xal_var_pub_45_seq]))
@[simp] def scanpubcommit_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_scanpubcommit", _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def scanpubcommit_quarantined (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecRef v (AVal.int 1))
@[simp] def scanpubcommit_with_quarantined (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecSet v (AVal.int 1) nv)
@[simp] def scanpubcommit_term_latch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecRef v (AVal.int 2))
@[simp] def scanpubcommit_with_term_latch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecSet v (AVal.int 2) nv)
@[simp] def scanpubcommit_rfkill_or_requal (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecRef v (AVal.int 3))
@[simp] def scanpubcommit_with_rfkill_or_requal (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecSet v (AVal.int 3) nv)
@[simp] def scanpubcommit_permit_invalid (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecRef v (AVal.int 4))
@[simp] def scanpubcommit_with_permit_invalid (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecSet v (AVal.int 4) nv)
@[simp] def scanpubcommit_seq_exhausted (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecRef v (AVal.int 5))
@[simp] def scanpubcommit_with_seq_exhausted (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aVecSet v (AVal.int 5) nv)
@[simp] def scanpubcommit_pub_seq (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def scanpubcommit_with_pub_seq (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))

structure Radiogateword where
  gate_closed : Bool
  pending_closes : Int
  gate_dead : Bool
  gate_epoch : Int
  active_cuts : Int
  deriving Repr, DecidableEq

@[simp] def make_radiogateword (__xal_var_gate_45_closed : AVal) (__xal_var_pending_45_closes : AVal) (__xal_var_gate_45_dead : AVal) (__xal_var_gate_45_epoch : AVal) (__xal_var_active_45_cuts : AVal) : AVal := (aGuard (aIn61 __xal_var_pending_45_closes) (aGuard (aIn61 __xal_var_gate_45_epoch) (aGuard (aIn61 __xal_var_active_45_cuts) (AVal.vec [AVal.sym "__struct_radiogateword", __xal_var_gate_45_closed, __xal_var_pending_45_closes, __xal_var_gate_45_dead, __xal_var_gate_45_epoch, __xal_var_active_45_cuts]))))
@[simp] def radiogateword_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_radiogateword", _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def radiogateword_gate_closed (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aVecRef v (AVal.int 1))
@[simp] def radiogateword_with_gate_closed (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aVecSet v (AVal.int 1) nv)
@[simp] def radiogateword_pending_closes (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def radiogateword_with_pending_closes (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def radiogateword_gate_dead (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aVecRef v (AVal.int 3))
@[simp] def radiogateword_with_gate_dead (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aVecSet v (AVal.int 3) nv)
@[simp] def radiogateword_gate_epoch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def radiogateword_with_gate_epoch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def radiogateword_active_cuts (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def radiogateword_with_active_cuts (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))

structure Blehandleword where
  fencing : Bool
  seq_exhausted : Bool
  handle_epoch : Int
  att_pub_seq : Int
  deriving Repr, DecidableEq

@[simp] def make_blehandleword (__xal_var_fencing : AVal) (__xal_var_seq_45_exhausted : AVal) (__xal_var_handle_45_epoch : AVal) (__xal_var_att_45_pub_45_seq : AVal) : AVal := (aGuard (aIn61 __xal_var_handle_45_epoch) (aGuard (aIn61 __xal_var_att_45_pub_45_seq) (AVal.vec [AVal.sym "__struct_blehandleword", __xal_var_fencing, __xal_var_seq_45_exhausted, __xal_var_handle_45_epoch, __xal_var_att_45_pub_45_seq])))
@[simp] def blehandleword_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_blehandleword", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def blehandleword_fencing (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aVecRef v (AVal.int 1))
@[simp] def blehandleword_with_fencing (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aVecSet v (AVal.int 1) nv)
@[simp] def blehandleword_seq_exhausted (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aVecRef v (AVal.int 2))
@[simp] def blehandleword_with_seq_exhausted (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aVecSet v (AVal.int 2) nv)
@[simp] def blehandleword_handle_epoch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def blehandleword_with_handle_epoch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def blehandleword_att_pub_seq (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def blehandleword_with_att_pub_seq (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))

/-- Alien type: Int -/
def wl_radio_active : AVal :=
  (aRet61 (AVal.int 0))

def wl_radio_active_int : Int :=
  0

@[simp] def wl_radio_active_typed : Int :=
  0

/-- Alien type: Int -/
def wl_radio_rfkill_reserved : AVal :=
  (aRet61 (AVal.int 1))

def wl_radio_rfkill_reserved_int : Int :=
  1

@[simp] def wl_radio_rfkill_reserved_typed : Int :=
  1

/-- Alien type: Int -/
def wl_radio_requalifying : AVal :=
  (aRet61 (AVal.int 2))

def wl_radio_requalifying_int : Int :=
  2

@[simp] def wl_radio_requalifying_typed : Int :=
  2

/-- Alien type: Int -/
def wl_radio_dead : AVal :=
  (aRet61 (AVal.int 3))

def wl_radio_dead_int : Int :=
  3

@[simp] def wl_radio_dead_typed : Int :=
  3

/-- Alien type: Int -/
def wl_pub_seq_max : AVal :=
  (aRet61 (AVal.int 576460752303423487))

def wl_pub_seq_max_int : Int :=
  576460752303423487

@[simp] def wl_pub_seq_max_typed : Int :=
  576460752303423487

/-- Alien type: Int -/
def wl_gate_epoch_max : AVal :=
  (aRet61 (AVal.int 8388607))

def wl_gate_epoch_max_int : Int :=
  8388607

@[simp] def wl_gate_epoch_max_typed : Int :=
  8388607

/-- Alien type: Int -/
def wl_pending_closes_max : AVal :=
  (aRet61 (AVal.int 127))

def wl_pending_closes_max_int : Int :=
  127

@[simp] def wl_pending_closes_max_typed : Int :=
  127

/-- Alien type: Int -/
def wl_handle_epoch_max : AVal :=
  (aRet61 (AVal.int 1073741822))

def wl_handle_epoch_max_int : Int :=
  1073741822

@[simp] def wl_handle_epoch_max_typed : Int :=
  1073741822

/-- Alien type: Int -/
def wl_tx_gate_epoch_max : AVal :=
  (aRet61 (AVal.int 1073741823))

def wl_tx_gate_epoch_max_int : Int :=
  1073741823

@[simp] def wl_tx_gate_epoch_max_typed : Int :=
  1073741823

/-- Alien type: (c : Scanpubcommit) -> Bool -/
def wl_pub_word_exhausted_p (__xal_var_c : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) __xal_var_c) __xal_var_c (let __xal_or := (scanpubcommit_seq_exhausted __xal_var_c); if aTruth __xal_or then __xal_or else (aFxGe (scanpubcommit_pub_seq __xal_var_c) wl_pub_seq_max)))

/-- Alien type: (c : Scanpubcommit) -> (g : Radiogateword) -> Int -/
def wl_radio_state_project (__xal_var_c : AVal) (__xal_var_g : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_scanpubcommit" 6) __xal_var_c) __xal_var_c (aGuardTy ((aIsBoxedStruct "__struct_radiogateword" 5) __xal_var_g) __xal_var_g (aRet61 (if aTruth (let __xal_or := (scanpubcommit_term_latch __xal_var_c); if aTruth __xal_or then __xal_or else (let __xal_or := (wl_pub_word_exhausted_p __xal_var_c); if aTruth __xal_or then __xal_or else (radiogateword_gate_dead __xal_var_g))) then wl_radio_dead else (if aTruth (let __xal_or := (scanpubcommit_rfkill_or_requal __xal_var_c); if aTruth __xal_or then __xal_or else (radiogateword_gate_closed __xal_var_g)) then wl_radio_requalifying else wl_radio_active)))))

/-- Alien type: (ep : Int) -> Bool -/
def wl_ble_handle_encrypted_p (__xal_var_ep : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ep) (if aTruth (aFxGt __xal_var_ep (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_ep (AVal.int 1)) (AVal.int 0)) else AVal.nil))

@[simp] def wl_ble_handle_encrypted_p_typed (__xal_var_ep : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_ep) > (aFxWrap 0))) && (decide ((aFxWrap (aFxAndInt __xal_var_ep 1)) = (aFxWrap 0))))

/-- Alien type: (w : Blehandleword) -> Int -/
def wl_ble_live_sec_gen (__xal_var_w : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_blehandleword" 4) __xal_var_w) __xal_var_w (aRet61 (let __xal_var_ep := (blehandleword_handle_epoch __xal_var_w); (if aTruth (if aTruth (aNot (blehandleword_fencing __xal_var_w)) then (if aTruth (aNot (blehandleword_seq_exhausted __xal_var_w)) then (wl_ble_handle_encrypted_p __xal_var_ep) else AVal.nil) else AVal.nil) then __xal_var_ep else (AVal.int 0)))))

@[simp] def wl_ble_live_sec_gen_typed (__xal_var_w : Blehandleword) : Int :=
  (let __xal_var_ep := __xal_var_w.handle_epoch; (if _h : (if _h : (!__xal_var_w.fencing) then (if _h : (!__xal_var_w.seq_exhausted) then (wl_ble_handle_encrypted_p_typed __xal_var_ep) else false) else false) then __xal_var_ep else 0))

/-- Alien type: Int -/
def wpan_tx_fc_max : AVal :=
  (aRet61 (AVal.int 4294967294))

def wpan_tx_fc_max_int : Int :=
  4294967294

@[simp] def wpan_tx_fc_max_typed : Int :=
  4294967294

/-- Alien type: Int -/
def wpan_rx_fc_max : AVal :=
  (aRet61 (AVal.int 4294967295))

def wpan_rx_fc_max_int : Int :=
  4294967295

@[simp] def wpan_rx_fc_max_typed : Int :=
  4294967295

/-- Alien type: Int -/
def wpan_tx_block_stride : AVal :=
  (aRet61 (AVal.int 256))

def wpan_tx_block_stride_int : Int :=
  256

@[simp] def wpan_tx_block_stride_typed : Int :=
  256

end OsNetWlSmExtracted
