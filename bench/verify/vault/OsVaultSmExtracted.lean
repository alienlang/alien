-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsVaultSmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (used : Int) -> (unlocked : Int) -> (base_ok : Int) -> (recip_ok : Int) -> (ep_ok : Int) -> Int -/
def os_vault_sm_os_vlt_sm_receipt_consume_allow (__xal_var_used : AVal) (__xal_var_unlocked : AVal) (__xal_var_base_45_ok : AVal) (__xal_var_recip_45_ok : AVal) (__xal_var_ep_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_unlocked) (aGuard (aIn61 __xal_var_base_45_ok) (aGuard (aIn61 __xal_var_recip_45_ok) (aGuard (aIn61 __xal_var_ep_45_ok) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_used (AVal.int 0)) then (if aTruth (aFxEq __xal_var_unlocked (AVal.int 1)) then (if aTruth (aFxEq __xal_var_base_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_recip_45_ok (AVal.int 1)) then (aFxEq __xal_var_ep_45_ok (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))

@[simp] def os_vault_sm_os_vlt_sm_receipt_consume_allow_typed (__xal_var_used : Int) (__xal_var_unlocked : Int) (__xal_var_base_45_ok : Int) (__xal_var_recip_45_ok : Int) (__xal_var_ep_45_ok : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_used) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_unlocked) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_base_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_recip_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ep_45_ok) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (used : Int) -> (tok_exists : Int) -> Int -/
def os_vault_sm_os_vlt_sm_receipt_consume_next_used (__xal_var_used : AVal) (__xal_var_tok_45_exists : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_tok_45_exists) (aRet61 (if aTruth (aFxEq __xal_var_used (AVal.int 1)) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_used (AVal.int 0)) then (aFxEq __xal_var_tok_45_exists (AVal.int 1)) else AVal.nil) then (AVal.int 1) else __xal_var_used)))))

@[simp] def os_vault_sm_os_vlt_sm_receipt_consume_next_used_typed (__xal_var_used : Int) (__xal_var_tok_45_exists : Int) : Int :=
  (if _h : (aFxWrap __xal_var_used) = (aFxWrap 1) then 1 else (if _h : ((decide ((aFxWrap __xal_var_used) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_tok_45_exists) = (aFxWrap 1)))) then 1 else __xal_var_used))

/-- Alien type: (cur_state : Int) -> (custody_ok : Int) -> (root17_ok : Int) -> Int -/
def os_vault_sm_os_vlt_sm_pub_allow (__xal_var_cur_45_state : AVal) (__xal_var_custody_45_ok : AVal) (__xal_var_root17_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_custody_45_ok) (aGuard (aIn61 __xal_var_root17_45_ok) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 1)) then (if aTruth (aFxEq __xal_var_custody_45_ok (AVal.int 1)) then (aFxEq __xal_var_root17_45_ok (AVal.int 1)) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def os_vault_sm_os_vlt_sm_pub_allow_typed (__xal_var_cur_45_state : Int) (__xal_var_custody_45_ok : Int) (__xal_var_root17_45_ok : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_custody_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_root17_45_ok) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (cur_state : Int) -> (custody_ok : Int) -> (root17_ok : Int) -> Int -/
def os_vault_sm_os_vlt_sm_pub_next_state (__xal_var_cur_45_state : AVal) (__xal_var_custody_45_ok : AVal) (__xal_var_root17_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_custody_45_ok) (aGuard (aIn61 __xal_var_root17_45_ok) (aRet61 (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 2)) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 3)) then (AVal.int 3) else (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 1)) then (if aTruth (if aTruth (aFxEq __xal_var_custody_45_ok (AVal.int 1)) then (aFxEq __xal_var_root17_45_ok (AVal.int 1)) else AVal.nil) then (AVal.int 2) else (AVal.int 3)) else (AVal.int 3))))))))

@[simp] def os_vault_sm_os_vlt_sm_pub_next_state_typed (__xal_var_cur_45_state : Int) (__xal_var_custody_45_ok : Int) (__xal_var_root17_45_ok : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap 2) then 2 else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap 3) then 3 else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap 1) then (if _h : ((decide ((aFxWrap __xal_var_custody_45_ok) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_root17_45_ok) = (aFxWrap 1)))) then 2 else 3) else 3)))

/-- Alien type: (active : Int) -> (revoked : Int) -> (used : Int) -> (max_uses : Int) -> Int -/
def os_vault_sm_os_vlt_sm_lease_debit_used (__xal_var_active : AVal) (__xal_var_revoked : AVal) (__xal_var_used : AVal) (__xal_var_max_45_uses : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_active) (aGuard (aIn61 __xal_var_revoked) (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_max_45_uses) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_active (AVal.int 1)) then (if aTruth (aFxEq __xal_var_revoked (AVal.int 0)) then (if aTruth (aFxGe __xal_var_used (AVal.int 0)) then (if aTruth (aFxGe __xal_var_max_45_uses (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_uses (AVal.int 8)) then (aFxLt __xal_var_used __xal_var_max_45_uses) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_used (AVal.int 1)) else __xal_var_used))))))

@[simp] def os_vault_sm_os_vlt_sm_lease_debit_used_typed (__xal_var_active : Int) (__xal_var_revoked : Int) (__xal_var_used : Int) (__xal_var_max_45_uses : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_active) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_revoked) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_used) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_max_45_uses) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_max_45_uses) <= (aFxWrap 8)))) && (decide ((aFxWrap __xal_var_used) < (aFxWrap __xal_var_max_45_uses)))) then (aFxAddInt __xal_var_used 1) else __xal_var_used)

/-- Alien type: (active : Int) -> (revoked : Int) -> (used : Int) -> (max_uses : Int) -> Int -/
def os_vault_sm_os_vlt_sm_lease_debit_active (__xal_var_active : AVal) (__xal_var_revoked : AVal) (__xal_var_used : AVal) (__xal_var_max_45_uses : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_active) (aGuard (aIn61 __xal_var_revoked) (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_max_45_uses) (aRet61 (if aTruth (aNot (aFxEq __xal_var_revoked (AVal.int 0))) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_active (AVal.int 1)) then (if aTruth (aFxGe __xal_var_used (AVal.int 0)) then (if aTruth (aFxGe __xal_var_max_45_uses (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_uses (AVal.int 8)) then (aFxLt __xal_var_used __xal_var_max_45_uses) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (if aTruth (aFxLt (aFxAdd __xal_var_used (AVal.int 1)) __xal_var_max_45_uses) then (AVal.int 1) else (AVal.int 0)) else (AVal.int 0))))))))

@[simp] def os_vault_sm_os_vlt_sm_lease_debit_active_typed (__xal_var_active : Int) (__xal_var_revoked : Int) (__xal_var_used : Int) (__xal_var_max_45_uses : Int) : Int :=
  (if _h : (!(decide ((aFxWrap __xal_var_revoked) = (aFxWrap 0)))) then 0 else (if _h : (((((decide ((aFxWrap __xal_var_active) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_used) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_max_45_uses) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_max_45_uses) <= (aFxWrap 8)))) && (decide ((aFxWrap __xal_var_used) < (aFxWrap __xal_var_max_45_uses)))) then (if _h : (aFxWrap (aFxAddInt __xal_var_used 1)) < (aFxWrap __xal_var_max_45_uses) then 1 else 0) else 0))

/-- Alien type: (cur_state : Int) -> (ev : Int) -> Int -/
def os_vault_sm_os_vlt_sm_unlock_next_state (__xal_var_cur_45_state : AVal) (__xal_var_ev : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_ev) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 0)) then (aFxEq __xal_var_ev (AVal.int 1)) else AVal.nil) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 1)) then (aFxEq __xal_var_ev (AVal.int 2)) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 2)) then (aFxEq __xal_var_ev (AVal.int 3)) else AVal.nil) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_ev (AVal.int 4)) then (AVal.int 0) else __xal_var_cur_45_state)))))))

@[simp] def os_vault_sm_os_vlt_sm_unlock_next_state_typed (__xal_var_cur_45_state : Int) (__xal_var_ev : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 1)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 2)))) then 2 else (if _h : ((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 3)))) then 0 else (if _h : (aFxWrap __xal_var_ev) = (aFxWrap 4) then 0 else __xal_var_cur_45_state))))

/-- Alien type: (cur_state : Int) -> (broker_eq : Int) -> (lock_ep_eq : Int) -> (dig_eq : Int) -> Int -/
def os_vault_sm_os_vlt_sm_unlock_install_allow (__xal_var_cur_45_state : AVal) (__xal_var_broker_45_eq : AVal) (__xal_var_lock_45_ep_45_eq : AVal) (__xal_var_dig_45_eq : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_broker_45_eq) (aGuard (aIn61 __xal_var_lock_45_ep_45_eq) (aGuard (aIn61 __xal_var_dig_45_eq) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_cur_45_state (AVal.int 2)) then (if aTruth (aFxEq __xal_var_broker_45_eq (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lock_45_ep_45_eq (AVal.int 1)) then (aFxEq __xal_var_dig_45_eq (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_vault_sm_os_vlt_sm_unlock_install_allow_typed (__xal_var_cur_45_state : Int) (__xal_var_broker_45_eq : Int) (__xal_var_lock_45_ep_45_eq : Int) (__xal_var_dig_45_eq : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_broker_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_lock_45_ep_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_dig_45_eq) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (status : Int) -> Int -/
def os_vault_sm_os_vlt_sm_store_mut_allow (__xal_var_status : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_status) (aRet61 (if aTruth (aFxEq __xal_var_status (AVal.int 1)) then (AVal.int 1) else (AVal.int 0))))

def os_vault_sm_os_vlt_sm_store_mut_allow_int (__xal_var_status : Int) : Int :=
  (if (aFxWrap __xal_var_status) = (aFxWrap 1) then 1 else 0)

@[simp] def os_vault_sm_os_vlt_sm_store_mut_allow_typed (__xal_var_status : Int) : Int :=
  (if _h : (aFxWrap __xal_var_status) = (aFxWrap 1) then 1 else 0)

/-- Alien type: (status : Int) -> (ev : Int) -> Int -/
def os_vault_sm_os_vlt_sm_store_next_status (__xal_var_status : AVal) (__xal_var_ev : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_status) (aGuard (aIn61 __xal_var_ev) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_status (AVal.int 0)) then (aFxEq __xal_var_ev (AVal.int 1)) else AVal.nil) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_status (AVal.int 1)) then (aFxEq __xal_var_ev (AVal.int 2)) else AVal.nil) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_status (AVal.int 1)) then (aFxEq __xal_var_ev (AVal.int 3)) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth (aFxEq __xal_var_status (AVal.int 2)) then (aFxEq __xal_var_ev (AVal.int 4)) else AVal.nil) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_ev (AVal.int 5)) then (AVal.int 3) else __xal_var_status))))))))

def os_vault_sm_os_vlt_sm_store_next_status_typed (__xal_var_status : Int) (__xal_var_ev : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_status) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 1)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_status) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 2)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_status) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 3)))) then 2 else (if _h : ((decide ((aFxWrap __xal_var_status) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_ev) = (aFxWrap 4)))) then 1 else (if _h : (aFxWrap __xal_var_ev) = (aFxWrap 5) then 3 else __xal_var_status)))))

/-- Alien type: (sc : Int) -> Int -/
def os_vault_sm_os_vlt_sm_passkey_next_sc (__xal_var_sc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sc) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_sc (AVal.int 0)) then (aFxLt __xal_var_sc (AVal.int 4294967295)) else AVal.nil) then (aFxAdd __xal_var_sc (AVal.int 1)) else (AVal.int (-1)))))

@[simp] def os_vault_sm_os_vlt_sm_passkey_next_sc_typed (__xal_var_sc : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_sc) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_sc) < (aFxWrap 4294967295)))) then (aFxAddInt __xal_var_sc 1) else (-1))

/-- Alien type: (cur_state : Int) -> (lock_ep : Int) -> Int -/
def os_vault_sm_os_vlt_sm_lock_next_state (__xal_var_cur_45_state : AVal) (__xal_var_lock_45_ep : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_lock_45_ep) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_cur_45_state (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_lock_45_ep (AVal.int 4503599627370495))) then (AVal.int 4) else (AVal.int 3)))))

@[simp] def os_vault_sm_os_vlt_sm_lock_next_state_typed (__xal_var_cur_45_state : Int) (__xal_var_lock_45_ep : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_cur_45_state) = (aFxWrap 4))) || (decide ((aFxWrap __xal_var_lock_45_ep) >= (aFxWrap 4503599627370495)))) then 4 else 3)

/-- Alien type: (lock_ep : Int) -> Int -/
def os_vault_sm_os_vlt_sm_lock_next_ep (__xal_var_lock_45_ep : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_lock_45_ep) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_lock_45_ep (AVal.int 1)) then (aFxLt __xal_var_lock_45_ep (AVal.int 4503599627370495)) else AVal.nil) then (aFxAdd __xal_var_lock_45_ep (AVal.int 1)) else (AVal.int 4503599627370495))))

@[simp] def os_vault_sm_os_vlt_sm_lock_next_ep_typed (__xal_var_lock_45_ep : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_lock_45_ep) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_lock_45_ep) < (aFxWrap 4503599627370495)))) then (aFxAddInt __xal_var_lock_45_ep 1) else 4503599627370495)

end OsVaultSmExtracted
