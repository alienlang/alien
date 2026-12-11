-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsVaultV2SmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (enrolled : Int) -> (rec_pend : Int) -> (ob : Int) -> Bool -/
def os_vault_v2_sm_os_vlt_v2_sm_can_emit (__xal_var_enrolled : AVal) (__xal_var_rec_45_pend : AVal) (__xal_var_ob : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_rec_45_pend) (aGuard (aIn61 __xal_var_ob) (if aTruth (aFxEq __xal_var_enrolled (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rec_45_pend (AVal.int 0)) then (if aTruth (aFxGe __xal_var_ob (AVal.int 0)) then (aFxLt __xal_var_ob (AVal.int 32)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed (__xal_var_enrolled : Int) (__xal_var_rec_45_pend : Int) (__xal_var_ob : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_enrolled) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_rec_45_pend) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ob) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ob) < (aFxWrap 32))))

/-- Alien type: (enrolled : Int) -> (fin : Int) -> (ack_sent : Int) -> (cand_dig : Int) -> Bool -/
def os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack (__xal_var_enrolled : AVal) (__xal_var_fin : AVal) (__xal_var_ack_45_sent : AVal) (__xal_var_cand_45_dig : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_ack_45_sent) (aGuard (aIn61 __xal_var_cand_45_dig) (if aTruth (aFxEq __xal_var_enrolled (AVal.int 1)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 0)) then (if aTruth (aFxEq __xal_var_ack_45_sent (AVal.int 0)) then (if aTruth (aFxGe __xal_var_cand_45_dig (AVal.int 1)) then (aFxLe __xal_var_cand_45_dig (AVal.int 4503599627370495)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack_typed (__xal_var_enrolled : Int) (__xal_var_fin : Int) (__xal_var_ack_45_sent : Int) (__xal_var_cand_45_dig : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_enrolled) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ack_45_sent) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cand_45_dig) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cand_45_dig) <= (aFxWrap 4503599627370495))))

/-- Alien type: (fin : Int) -> (floor_ms : Int) -> (new_floor : Int) -> (tomb : Int) -> Bool -/
def os_vault_v2_sm_os_vlt_v2_sm_can_compact (__xal_var_fin : AVal) (__xal_var_floor_45_ms : AVal) (__xal_var_new_45_floor : AVal) (__xal_var_tomb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_floor_45_ms) (aGuard (aIn61 __xal_var_new_45_floor) (aGuard (aIn61 __xal_var_tomb) (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (if aTruth (aFxGe __xal_var_floor_45_ms (AVal.int 0)) then (if aTruth (aFxGe __xal_var_new_45_floor __xal_var_floor_45_ms) then (if aTruth (aFxLe __xal_var_new_45_floor (AVal.int 4503599627370495)) then (aFxGe __xal_var_tomb (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_can_compact_typed (__xal_var_fin : Int) (__xal_var_floor_45_ms : Int) (__xal_var_new_45_floor : Int) (__xal_var_tomb : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_fin) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_floor_45_ms) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_new_45_floor) >= (aFxWrap __xal_var_floor_45_ms)))) && (decide ((aFxWrap __xal_var_new_45_floor) <= (aFxWrap 4503599627370495)))) && (decide ((aFxWrap __xal_var_tomb) >= (aFxWrap 1))))

/-- Alien type: (hw_act : Int) -> (hw_vmk : Int) -> (hw_sc : Int) -> (sc_new : Int) -> Bool -/
def os_vault_v2_sm_os_vlt_v2_sm_hw_unlock_ok (__xal_var_hw_45_act : AVal) (__xal_var_hw_45_vmk : AVal) (__xal_var_hw_45_sc : AVal) (__xal_var_sc_45_new : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hw_45_act) (aGuard (aIn61 __xal_var_hw_45_vmk) (aGuard (aIn61 __xal_var_hw_45_sc) (aGuard (aIn61 __xal_var_sc_45_new) (if aTruth (aFxEq __xal_var_hw_45_act (AVal.int 1)) then (if aTruth (aFxEq __xal_var_hw_45_vmk (AVal.int 48)) then (if aTruth (aFxGe __xal_var_hw_45_sc (AVal.int 0)) then (if aTruth (aFxGt __xal_var_sc_45_new __xal_var_hw_45_sc) then (aFxLe __xal_var_sc_45_new (AVal.int 4294967295)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_hw_unlock_ok_typed (__xal_var_hw_45_act : Int) (__xal_var_hw_45_vmk : Int) (__xal_var_hw_45_sc : Int) (__xal_var_sc_45_new : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_hw_45_act) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_hw_45_vmk) = (aFxWrap 48)))) && (decide ((aFxWrap __xal_var_hw_45_sc) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_sc_45_new) > (aFxWrap __xal_var_hw_45_sc)))) && (decide ((aFxWrap __xal_var_sc_45_new) <= (aFxWrap 4294967295))))

/-- Alien type: (op : Int) -> (ep : Int) -> (fin : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_ep (__xal_var_op : AVal) (__xal_var_ep : AVal) (__xal_var_fin : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_ep) (aGuard (aIn61 __xal_var_fin) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 6)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (if aTruth (aFxGe __xal_var_ep (AVal.int 0)) then (aFxLt __xal_var_ep (AVal.int 4503599627370495)) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_ep (AVal.int 1)) else __xal_var_ep)))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_ep_typed (__xal_var_op : Int) (__xal_var_ep : Int) (__xal_var_fin : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_op) = (aFxWrap 6))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ep) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ep) < (aFxWrap 4503599627370495)))) then (aFxAddInt __xal_var_ep 1) else __xal_var_ep)

/-- Alien type: (op : Int) -> (ep : Int) -> (fin : Int) -> (cert_ok : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_fin (__xal_var_op : AVal) (__xal_var_ep : AVal) (__xal_var_fin : AVal) (__xal_var_cert_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_ep) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_cert_45_ok) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 6)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (if aTruth (aFxGe __xal_var_ep (AVal.int 0)) then (aFxLt __xal_var_ep (AVal.int 4503599627370495)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 7)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 0)) then (aFxEq __xal_var_cert_45_ok (AVal.int 1)) else AVal.nil) else AVal.nil) then (AVal.int 1) else __xal_var_fin)))))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_fin_typed (__xal_var_op : Int) (__xal_var_ep : Int) (__xal_var_fin : Int) (__xal_var_cert_45_ok : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_op) = (aFxWrap 6))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ep) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ep) < (aFxWrap 4503599627370495)))) then 0 else (if _h : (((decide ((aFxWrap __xal_var_op) = (aFxWrap 7))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cert_45_ok) = (aFxWrap 1)))) then 1 else __xal_var_fin))

/-- Alien type: (op : Int) -> (ep : Int) -> (fin : Int) -> (enrolled : Int) -> (ack_sent : Int) -> (cand_dig : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_ack_sent (__xal_var_op : AVal) (__xal_var_ep : AVal) (__xal_var_fin : AVal) (__xal_var_enrolled : AVal) (__xal_var_ack_45_sent : AVal) (__xal_var_cand_45_dig : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_ep) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_ack_45_sent) (aGuard (aIn61 __xal_var_cand_45_dig) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 6)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (if aTruth (aFxGe __xal_var_ep (AVal.int 0)) then (aFxLt __xal_var_ep (AVal.int 4503599627370495)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 5)) then (os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack __xal_var_enrolled __xal_var_fin __xal_var_ack_45_sent __xal_var_cand_45_dig) else AVal.nil) then (AVal.int 1) else __xal_var_ack_45_sent)))))))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_ack_sent_typed (__xal_var_op : Int) (__xal_var_ep : Int) (__xal_var_fin : Int) (__xal_var_enrolled : Int) (__xal_var_ack_45_sent : Int) (__xal_var_cand_45_dig : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_op) = (aFxWrap 6))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ep) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ep) < (aFxWrap 4503599627370495)))) then 0 else (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 5) then (os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack_typed __xal_var_enrolled __xal_var_fin __xal_var_ack_45_sent __xal_var_cand_45_dig) else false) then 1 else __xal_var_ack_45_sent))

/-- Alien type: (op : Int) -> (ep : Int) -> (fin : Int) -> (enrolled : Int) -> (ack_sent : Int) -> (ack_dig : Int) -> (cand_dig : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_ack_dig (__xal_var_op : AVal) (__xal_var_ep : AVal) (__xal_var_fin : AVal) (__xal_var_enrolled : AVal) (__xal_var_ack_45_sent : AVal) (__xal_var_ack_45_dig : AVal) (__xal_var_cand_45_dig : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_ep) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_ack_45_sent) (aGuard (aIn61 __xal_var_ack_45_dig) (aGuard (aIn61 __xal_var_cand_45_dig) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 6)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (if aTruth (aFxGe __xal_var_ep (AVal.int 0)) then (aFxLt __xal_var_ep (AVal.int 4503599627370495)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 5)) then (os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack __xal_var_enrolled __xal_var_fin __xal_var_ack_45_sent __xal_var_cand_45_dig) else AVal.nil) then __xal_var_cand_45_dig else __xal_var_ack_45_dig))))))))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_ack_dig_typed (__xal_var_op : Int) (__xal_var_ep : Int) (__xal_var_fin : Int) (__xal_var_enrolled : Int) (__xal_var_ack_45_sent : Int) (__xal_var_ack_45_dig : Int) (__xal_var_cand_45_dig : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_op) = (aFxWrap 6))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ep) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ep) < (aFxWrap 4503599627370495)))) then 0 else (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 5) then (os_vault_v2_sm_os_vlt_v2_sm_can_sign_ack_typed __xal_var_enrolled __xal_var_fin __xal_var_ack_45_sent __xal_var_cand_45_dig) else false) then __xal_var_cand_45_dig else __xal_var_ack_45_dig))

/-- Alien type: (op : Int) -> (fin : Int) -> (floor_ms : Int) -> (new_floor : Int) -> (tomb : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_floor (__xal_var_op : AVal) (__xal_var_fin : AVal) (__xal_var_floor_45_ms : AVal) (__xal_var_new_45_floor : AVal) (__xal_var_tomb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_floor_45_ms) (aGuard (aIn61 __xal_var_new_45_floor) (aGuard (aIn61 __xal_var_tomb) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 3)) then (os_vault_v2_sm_os_vlt_v2_sm_can_compact __xal_var_fin __xal_var_floor_45_ms __xal_var_new_45_floor __xal_var_tomb) else AVal.nil) then __xal_var_new_45_floor else __xal_var_floor_45_ms)))))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_floor_typed (__xal_var_op : Int) (__xal_var_fin : Int) (__xal_var_floor_45_ms : Int) (__xal_var_new_45_floor : Int) (__xal_var_tomb : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 3) then (os_vault_v2_sm_os_vlt_v2_sm_can_compact_typed __xal_var_fin __xal_var_floor_45_ms __xal_var_new_45_floor __xal_var_tomb) else false) then __xal_var_new_45_floor else __xal_var_floor_45_ms)

/-- Alien type: (op : Int) -> (rec_pend : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_rec_pend (__xal_var_op : AVal) (__xal_var_rec_45_pend : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_rec_45_pend) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 4)) then (AVal.int 1) else __xal_var_rec_45_pend))))

def os_vault_v2_sm_os_vlt_v2_sm_next_rec_pend_int (__xal_var_op : Int) (__xal_var_rec_45_pend : Int) : Int :=
  (if (aFxWrap __xal_var_op) = (aFxWrap 4) then 1 else __xal_var_rec_45_pend)

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_rec_pend_typed (__xal_var_op : Int) (__xal_var_rec_45_pend : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 4) then 1 else __xal_var_rec_45_pend)

/-- Alien type: (op : Int) -> (enrolled : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_enrolled (__xal_var_op : AVal) (__xal_var_enrolled : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_enrolled) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 4)) then (AVal.int 0) else __xal_var_enrolled))))

def os_vault_v2_sm_os_vlt_v2_sm_next_enrolled_int (__xal_var_op : Int) (__xal_var_enrolled : Int) : Int :=
  (if (aFxWrap __xal_var_op) = (aFxWrap 4) then 0 else __xal_var_enrolled)

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_enrolled_typed (__xal_var_op : Int) (__xal_var_enrolled : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 4) then 0 else __xal_var_enrolled)

/-- Alien type: (op : Int) -> (hw_act : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_hw_act (__xal_var_op : AVal) (__xal_var_hw_45_act : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_hw_45_act) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 9)) then (AVal.int 0) else __xal_var_hw_45_act))))

def os_vault_v2_sm_os_vlt_v2_sm_next_hw_act_int (__xal_var_op : Int) (__xal_var_hw_45_act : Int) : Int :=
  (if (aFxWrap __xal_var_op) = (aFxWrap 9) then 0 else __xal_var_hw_45_act)

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_hw_act_typed (__xal_var_op : Int) (__xal_var_hw_45_act : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 9) then 0 else __xal_var_hw_45_act)

/-- Alien type: (op : Int) -> (hw_vmk : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_hw_vmk (__xal_var_op : AVal) (__xal_var_hw_45_vmk : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_hw_45_vmk) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 9)) then (AVal.int 0) else __xal_var_hw_45_vmk))))

def os_vault_v2_sm_os_vlt_v2_sm_next_hw_vmk_int (__xal_var_op : Int) (__xal_var_hw_45_vmk : Int) : Int :=
  (if (aFxWrap __xal_var_op) = (aFxWrap 9) then 0 else __xal_var_hw_45_vmk)

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_hw_vmk_typed (__xal_var_op : Int) (__xal_var_hw_45_vmk : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 9) then 0 else __xal_var_hw_45_vmk)

/-- Alien type: (op : Int) -> (hw_act : Int) -> (hw_vmk : Int) -> (hw_sc : Int) -> (sc_new : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_hw_sc (__xal_var_op : AVal) (__xal_var_hw_45_act : AVal) (__xal_var_hw_45_vmk : AVal) (__xal_var_hw_45_sc : AVal) (__xal_var_sc_45_new : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_hw_45_act) (aGuard (aIn61 __xal_var_hw_45_vmk) (aGuard (aIn61 __xal_var_hw_45_sc) (aGuard (aIn61 __xal_var_sc_45_new) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 8)) then (os_vault_v2_sm_os_vlt_v2_sm_hw_unlock_ok __xal_var_hw_45_act __xal_var_hw_45_vmk __xal_var_hw_45_sc __xal_var_sc_45_new) else AVal.nil) then __xal_var_sc_45_new else __xal_var_hw_45_sc)))))))

@[simp] def os_vault_v2_sm_os_vlt_v2_sm_next_hw_sc_typed (__xal_var_op : Int) (__xal_var_hw_45_act : Int) (__xal_var_hw_45_vmk : Int) (__xal_var_hw_45_sc : Int) (__xal_var_sc_45_new : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 8) then (os_vault_v2_sm_os_vlt_v2_sm_hw_unlock_ok_typed __xal_var_hw_45_act __xal_var_hw_45_vmk __xal_var_hw_45_sc __xal_var_sc_45_new) else false) then __xal_var_sc_45_new else __xal_var_hw_45_sc)

/-- Alien type: (op : Int) -> (enrolled : Int) -> (rec_pend : Int) -> (ob : Int) -> (live : Int) -> (tomb : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_live (__xal_var_op : AVal) (__xal_var_enrolled : AVal) (__xal_var_rec_45_pend : AVal) (__xal_var_ob : AVal) (__xal_var_live : AVal) (__xal_var_tomb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_rec_45_pend) (aGuard (aIn61 __xal_var_ob) (aGuard (aIn61 __xal_var_live) (aGuard (aIn61 __xal_var_tomb) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 1)) then (if aTruth (os_vault_v2_sm_os_vlt_v2_sm_can_emit __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if aTruth (aFxGe __xal_var_live (AVal.int 0)) then (if aTruth (aFxGe __xal_var_tomb (AVal.int 0)) then (aFxLt (aFxAdd __xal_var_live __xal_var_tomb) (AVal.int 192)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_live (AVal.int 1)) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 2)) then (if aTruth (os_vault_v2_sm_os_vlt_v2_sm_can_emit __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if aTruth (aFxGe __xal_var_live (AVal.int 1)) then (if aTruth (aFxGe __xal_var_tomb (AVal.int 0)) then (aFxLt __xal_var_tomb (AVal.int 256)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxSub __xal_var_live (AVal.int 1)) else __xal_var_live)))))))))

def os_vault_v2_sm_os_vlt_v2_sm_next_live_typed (__xal_var_op : Int) (__xal_var_enrolled : Int) (__xal_var_rec_45_pend : Int) (__xal_var_ob : Int) (__xal_var_live : Int) (__xal_var_tomb : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 1) then (if _h : (os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if _h : (aFxWrap __xal_var_live) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_tomb) >= (aFxWrap 0) then (decide ((aFxWrap (aFxAddInt __xal_var_live __xal_var_tomb)) < (aFxWrap 192))) else false) else false) else false) else false) then (aFxAddInt __xal_var_live 1) else (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 2) then (if _h : (os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if _h : (aFxWrap __xal_var_live) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_tomb) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_tomb) < (aFxWrap 256))) else false) else false) else false) else false) then (aFxSubInt __xal_var_live 1) else __xal_var_live))

/-- Alien type: (op : Int) -> (enrolled : Int) -> (rec_pend : Int) -> (fin : Int) -> (ob : Int) -> (floor_ms : Int) -> (new_floor : Int) -> (live : Int) -> (tomb : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_tomb (__xal_var_op : AVal) (__xal_var_enrolled : AVal) (__xal_var_rec_45_pend : AVal) (__xal_var_fin : AVal) (__xal_var_ob : AVal) (__xal_var_floor_45_ms : AVal) (__xal_var_new_45_floor : AVal) (__xal_var_live : AVal) (__xal_var_tomb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_rec_45_pend) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_ob) (aGuard (aIn61 __xal_var_floor_45_ms) (aGuard (aIn61 __xal_var_new_45_floor) (aGuard (aIn61 __xal_var_live) (aGuard (aIn61 __xal_var_tomb) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 2)) then (if aTruth (os_vault_v2_sm_os_vlt_v2_sm_can_emit __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if aTruth (aFxGe __xal_var_live (AVal.int 1)) then (if aTruth (aFxGe __xal_var_tomb (AVal.int 0)) then (aFxLt __xal_var_tomb (AVal.int 256)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_tomb (AVal.int 1)) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 3)) then (os_vault_v2_sm_os_vlt_v2_sm_can_compact __xal_var_fin __xal_var_floor_45_ms __xal_var_new_45_floor __xal_var_tomb) else AVal.nil) then (aFxSub __xal_var_tomb (AVal.int 1)) else __xal_var_tomb))))))))))))

def os_vault_v2_sm_os_vlt_v2_sm_next_tomb_typed (__xal_var_op : Int) (__xal_var_enrolled : Int) (__xal_var_rec_45_pend : Int) (__xal_var_fin : Int) (__xal_var_ob : Int) (__xal_var_floor_45_ms : Int) (__xal_var_new_45_floor : Int) (__xal_var_live : Int) (__xal_var_tomb : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 2) then (if _h : (os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if _h : (aFxWrap __xal_var_live) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_tomb) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_tomb) < (aFxWrap 256))) else false) else false) else false) else false) then (aFxAddInt __xal_var_tomb 1) else (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 3) then (os_vault_v2_sm_os_vlt_v2_sm_can_compact_typed __xal_var_fin __xal_var_floor_45_ms __xal_var_new_45_floor __xal_var_tomb) else false) then (aFxSubInt __xal_var_tomb 1) else __xal_var_tomb))

/-- Alien type: (op : Int) -> (enrolled : Int) -> (rec_pend : Int) -> (fin : Int) -> (ob : Int) -> (live : Int) -> (tomb : Int) -> Int -/
def os_vault_v2_sm_os_vlt_v2_sm_next_ob (__xal_var_op : AVal) (__xal_var_enrolled : AVal) (__xal_var_rec_45_pend : AVal) (__xal_var_fin : AVal) (__xal_var_ob : AVal) (__xal_var_live : AVal) (__xal_var_tomb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_enrolled) (aGuard (aIn61 __xal_var_rec_45_pend) (aGuard (aIn61 __xal_var_fin) (aGuard (aIn61 __xal_var_ob) (aGuard (aIn61 __xal_var_live) (aGuard (aIn61 __xal_var_tomb) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 1)) then (if aTruth (os_vault_v2_sm_os_vlt_v2_sm_can_emit __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if aTruth (aFxGe __xal_var_live (AVal.int 0)) then (if aTruth (aFxGe __xal_var_tomb (AVal.int 0)) then (aFxLt (aFxAdd __xal_var_live __xal_var_tomb) (AVal.int 192)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_ob (AVal.int 1)) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 2)) then (if aTruth (os_vault_v2_sm_os_vlt_v2_sm_can_emit __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if aTruth (aFxGe __xal_var_live (AVal.int 1)) then (if aTruth (aFxGe __xal_var_tomb (AVal.int 0)) then (aFxLt __xal_var_tomb (AVal.int 256)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_ob (AVal.int 1)) else (if aTruth (aFxEq __xal_var_op (AVal.int 4)) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_op (AVal.int 10)) then (if aTruth (aFxEq __xal_var_fin (AVal.int 1)) then (aFxGe __xal_var_ob (AVal.int 1)) else AVal.nil) else AVal.nil) then (aFxSub __xal_var_ob (AVal.int 1)) else __xal_var_ob))))))))))))

def os_vault_v2_sm_os_vlt_v2_sm_next_ob_typed (__xal_var_op : Int) (__xal_var_enrolled : Int) (__xal_var_rec_45_pend : Int) (__xal_var_fin : Int) (__xal_var_ob : Int) (__xal_var_live : Int) (__xal_var_tomb : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 1) then (if _h : (os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if _h : (aFxWrap __xal_var_live) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_tomb) >= (aFxWrap 0) then (decide ((aFxWrap (aFxAddInt __xal_var_live __xal_var_tomb)) < (aFxWrap 192))) else false) else false) else false) else false) then (aFxAddInt __xal_var_ob 1) else (if _h : (if _h : (aFxWrap __xal_var_op) = (aFxWrap 2) then (if _h : (os_vault_v2_sm_os_vlt_v2_sm_can_emit_typed __xal_var_enrolled __xal_var_rec_45_pend __xal_var_ob) then (if _h : (aFxWrap __xal_var_live) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_tomb) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_tomb) < (aFxWrap 256))) else false) else false) else false) else false) then (aFxAddInt __xal_var_ob 1) else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 4) then 0 else (if _h : (((decide ((aFxWrap __xal_var_op) = (aFxWrap 10))) && (decide ((aFxWrap __xal_var_fin) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ob) >= (aFxWrap 1)))) then (aFxSubInt __xal_var_ob 1) else __xal_var_ob))))

end OsVaultV2SmExtracted
