-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsUiSessionSmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (id : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_id_ok (__xal_var_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_id) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_id (AVal.int 1)) then (aFxLe __xal_var_id (AVal.int 4503599627370495)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_session_sm_os_ui_ssm_id_ok_typed (__xal_var_id : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_id) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_id) <= (aFxWrap 4503599627370495)))) then 1 else 0)

/-- Alien type: (ts : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_ts_ok (__xal_var_ts : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ts) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_ts (AVal.int 0)) then (aFxLe __xal_var_ts (AVal.int 4503599627370495)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_session_sm_os_ui_ssm_ts_ok_typed (__xal_var_ts : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_ts) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_ts) <= (aFxWrap 4503599627370495)))) then 1 else 0)

/-- Alien type: (v : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_flag_p (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_v (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_v (AVal.int 1))) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_session_sm_os_ui_ssm_flag_p_typed (__xal_var_v : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_v) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_v) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (b : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_hex_lower_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (let __xal_or := (if aTruth (aFxGe __xal_var_b (AVal.int 48)) then (aFxLe __xal_var_b (AVal.int 57)) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_b (AVal.int 97)) then (aFxLe __xal_var_b (AVal.int 102)) else AVal.nil)) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_session_sm_os_ui_ssm_hex_lower_p_typed (__xal_var_b : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_b) >= (aFxWrap 48))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 57)))) || ((decide ((aFxWrap __xal_var_b) >= (aFxWrap 97))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 102))))) then 1 else 0)

/-- Alien type: (hid : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_host_handle_ok (__xal_var_hid : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hid) (aRet61 (if aTruth (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_hid) (AVal.int 1)) then (aFxEq (aFxAnd __xal_var_hid (AVal.int 1)) (AVal.int 1)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_session_sm_os_ui_ssm_host_handle_ok_typed (__xal_var_hid : Int) : Int :=
  (if _h : ((decide ((aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_hid)) = (aFxWrap 1))) && (decide ((aFxWrap (aFxAndInt __xal_var_hid 1)) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (nonce_len : Int) -> (all_lower_hex : Int) -> (has_two_distinct : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_boot_nonce_ok (__xal_var_nonce_45_len : AVal) (__xal_var_all_45_lower_45_hex : AVal) (__xal_var_has_45_two_45_distinct : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nonce_45_len) (aGuard (aIn61 __xal_var_all_45_lower_45_hex) (aGuard (aIn61 __xal_var_has_45_two_45_distinct) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_nonce_45_len (AVal.int 64)) then (if aTruth (aFxLe __xal_var_nonce_45_len (AVal.int 524288)) then (if aTruth (aFxEq __xal_var_all_45_lower_45_hex (AVal.int 1)) then (aFxEq __xal_var_has_45_two_45_distinct (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def os_ui_session_sm_os_ui_ssm_boot_nonce_ok_typed (__xal_var_nonce_45_len : Int) (__xal_var_all_45_lower_45_hex : Int) (__xal_var_has_45_two_45_distinct : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_nonce_45_len) >= (aFxWrap 64))) && (decide ((aFxWrap __xal_var_nonce_45_len) <= (aFxWrap 524288)))) && (decide ((aFxWrap __xal_var_all_45_lower_45_hex) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_has_45_two_45_distinct) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (already : Int) -> (boot_id : Int) -> (prev_boot_id : Int) -> (now_ms : Int) -> (prev_now_ms : Int) -> (nonce_ok : Int) -> (tok_ok : Int) -> (live_mode : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_boot_ok (__xal_var_already : AVal) (__xal_var_boot_45_id : AVal) (__xal_var_prev_45_boot_45_id : AVal) (__xal_var_now_45_ms : AVal) (__xal_var_prev_45_now_45_ms : AVal) (__xal_var_nonce_45_ok : AVal) (__xal_var_tok_45_ok : AVal) (__xal_var_live_45_mode : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_already) (aGuard (aIn61 __xal_var_boot_45_id) (aGuard (aIn61 __xal_var_prev_45_boot_45_id) (aGuard (aIn61 __xal_var_now_45_ms) (aGuard (aIn61 __xal_var_prev_45_now_45_ms) (aGuard (aIn61 __xal_var_nonce_45_ok) (aGuard (aIn61 __xal_var_tok_45_ok) (aGuard (aIn61 __xal_var_live_45_mode) (aRet61 (if aTruth (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_flag_p __xal_var_already) (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_boot_45_id) (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_now_45_ms) (AVal.int 1)) then (if aTruth (aFxEq __xal_var_nonce_45_ok (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_flag_p __xal_var_tok_45_ok) (AVal.int 1)) then (aFxEq (os_ui_session_sm_os_ui_ssm_flag_p __xal_var_live_45_mode) (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (if aTruth (aFxEq __xal_var_already (AVal.int 0)) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_tok_45_ok (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_prev_45_now_45_ms) (AVal.int 1)) then (if aTruth (aFxGe __xal_var_now_45_ms __xal_var_prev_45_now_45_ms) then (let __xal_or := (aFxEq __xal_var_live_45_mode (AVal.int 0)); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_prev_45_boot_45_id) (AVal.int 1)) then (aFxGt __xal_var_boot_45_id __xal_var_prev_45_boot_45_id) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))) else (AVal.int 0)))))))))))

def os_ui_session_sm_os_ui_ssm_boot_ok_typed (__xal_var_already : Int) (__xal_var_boot_45_id : Int) (__xal_var_prev_45_boot_45_id : Int) (__xal_var_now_45_ms : Int) (__xal_var_prev_45_now_45_ms : Int) (__xal_var_nonce_45_ok : Int) (__xal_var_tok_45_ok : Int) (__xal_var_live_45_mode : Int) : Int :=
  (if _h : (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_flag_p_typed __xal_var_already)) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_boot_45_id)) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_now_45_ms)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_nonce_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_flag_p_typed __xal_var_tok_45_ok)) = (aFxWrap 1) then (decide ((aFxWrap (os_ui_session_sm_os_ui_ssm_flag_p_typed __xal_var_live_45_mode)) = (aFxWrap 1))) else false) else false) else false) else false) else false) then (if _h : (aFxWrap __xal_var_already) = (aFxWrap 0) then 1 else (if _h : (if _h : (aFxWrap __xal_var_tok_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_prev_45_now_45_ms)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_now_45_ms) >= (aFxWrap __xal_var_prev_45_now_45_ms) then (if _h : (aFxWrap __xal_var_live_45_mode) = (aFxWrap 0) then true else ((decide ((aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_prev_45_boot_45_id)) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_boot_45_id) > (aFxWrap __xal_var_prev_45_boot_45_id))))) else false) else false) else false) then 1 else 0)) else 0)

/-- Alien type: (already : Int) -> (prev_framed : Int) -> (req_framed : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_next_framed_ro (__xal_var_already : AVal) (__xal_var_prev_45_framed : AVal) (__xal_var_req_45_framed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_already) (aGuard (aIn61 __xal_var_prev_45_framed) (aGuard (aIn61 __xal_var_req_45_framed) (aRet61 (if aTruth (let __xal_or := (if aTruth (aFxEq __xal_var_already (AVal.int 1)) then (aFxEq __xal_var_prev_45_framed (AVal.int 1)) else AVal.nil); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_req_45_framed (AVal.int 1))) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def os_ui_session_sm_os_ui_ssm_next_framed_ro_typed (__xal_var_already : Int) (__xal_var_prev_45_framed : Int) (__xal_var_req_45_framed : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_already) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_prev_45_framed) = (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_req_45_framed) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (next_framed : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_boot_next_handoff (__xal_var_next_45_framed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_next_45_framed) (aRet61 (if aTruth (aFxEq __xal_var_next_45_framed (AVal.int 1)) then (AVal.int 0) else (AVal.int 1))))

def os_ui_session_sm_os_ui_ssm_boot_next_handoff_int (__xal_var_next_45_framed : Int) : Int :=
  (if (aFxWrap __xal_var_next_45_framed) = (aFxWrap 1) then 0 else 1)

@[simp] def os_ui_session_sm_os_ui_ssm_boot_next_handoff_typed (__xal_var_next_45_framed : Int) : Int :=
  (if _h : (aFxWrap __xal_var_next_45_framed) = (aFxWrap 1) then 0 else 1)

/-- Alien type: (already : Int) -> (prev_ind : Int) -> (media_ind : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_boot_preserve_ind (__xal_var_already : AVal) (__xal_var_prev_45_ind : AVal) (__xal_var_media_45_ind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_already) (aGuard (aIn61 __xal_var_prev_45_ind) (aGuard (aIn61 __xal_var_media_45_ind) (aRet61 (if aTruth (let __xal_or := (if aTruth (aFxEq __xal_var_already (AVal.int 1)) then (aFxEq __xal_var_prev_45_ind (AVal.int 1)) else AVal.nil); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_media_45_ind (AVal.int 1))) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def os_ui_session_sm_os_ui_ssm_boot_preserve_ind_typed (__xal_var_already : Int) (__xal_var_prev_45_ind : Int) (__xal_var_media_45_ind : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_already) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_prev_45_ind) = (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_media_45_ind) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (tok_ok : Int) -> (cur_now : Int) -> (req_now : Int) -> (req_wall : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_clock_ok (__xal_var_tok_45_ok : AVal) (__xal_var_cur_45_now : AVal) (__xal_var_req_45_now : AVal) (__xal_var_req_45_wall : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tok_45_ok) (aGuard (aIn61 __xal_var_cur_45_now) (aGuard (aIn61 __xal_var_req_45_now) (aGuard (aIn61 __xal_var_req_45_wall) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_tok_45_ok (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_cur_45_now) (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_req_45_now) (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_req_45_wall) (AVal.int 1)) then (aFxGe __xal_var_req_45_now __xal_var_cur_45_now) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_ui_session_sm_os_ui_ssm_clock_ok_typed (__xal_var_tok_45_ok : Int) (__xal_var_cur_45_now : Int) (__xal_var_req_45_now : Int) (__xal_var_req_45_wall : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_tok_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_cur_45_now)) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_req_45_now)) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_req_45_wall)) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_req_45_now) >= (aFxWrap __xal_var_cur_45_now))) else false) else false) else false) else false) then 1 else 0)

/-- Alien type: (tok_ok : Int) -> (cur_now : Int) -> (req_now : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_clock_next_now (__xal_var_tok_45_ok : AVal) (__xal_var_cur_45_now : AVal) (__xal_var_req_45_now : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tok_45_ok) (aGuard (aIn61 __xal_var_cur_45_now) (aGuard (aIn61 __xal_var_req_45_now) (aRet61 (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_clock_ok __xal_var_tok_45_ok __xal_var_cur_45_now __xal_var_req_45_now __xal_var_req_45_now) (AVal.int 1)) then __xal_var_req_45_now else __xal_var_cur_45_now)))))

@[simp] def os_ui_session_sm_os_ui_ssm_clock_next_now_typed (__xal_var_tok_45_ok : Int) (__xal_var_cur_45_now : Int) (__xal_var_req_45_now : Int) : Int :=
  (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_clock_ok_typed __xal_var_tok_45_ok __xal_var_cur_45_now __xal_var_req_45_now __xal_var_req_45_now)) = (aFxWrap 1) then __xal_var_req_45_now else __xal_var_cur_45_now)

/-- Alien type: (framed_ro : Int) -> (lock_state : Int) -> (quarantined : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_fenced_p (__xal_var_framed_45_ro : AVal) (__xal_var_lock_45_state : AVal) (__xal_var_quarantined : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_lock_45_state) (aGuard (aIn61 __xal_var_quarantined) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (if aTruth (aFxEq __xal_var_lock_45_state (AVal.int 1)) then (aFxEq __xal_var_quarantined (AVal.int 0)) else AVal.nil) else AVal.nil) then (AVal.int 0) else (AVal.int 1))))))

@[simp] def os_ui_session_sm_os_ui_ssm_fenced_p_typed (__xal_var_framed_45_ro : Int) (__xal_var_lock_45_state : Int) (__xal_var_quarantined : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_quarantined) = (aFxWrap 0)))) then 0 else 1)

/-- Alien type: (framed_ro : Int) -> (lock_state : Int) -> (quarantined : Int) -> (pending_handoff : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_unlocked_live_p (__xal_var_framed_45_ro : AVal) (__xal_var_lock_45_state : AVal) (__xal_var_quarantined : AVal) (__xal_var_pending_45_handoff : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_lock_45_state) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_pending_45_handoff) (aRet61 (if aTruth (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_fenced_p __xal_var_framed_45_ro __xal_var_lock_45_state __xal_var_quarantined) (AVal.int 0)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 0)) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed (__xal_var_framed_45_ro : Int) (__xal_var_lock_45_state : Int) (__xal_var_quarantined : Int) (__xal_var_pending_45_handoff : Int) : Int :=
  (if _h : ((decide ((aFxWrap (os_ui_session_sm_os_ui_ssm_fenced_p_typed __xal_var_framed_45_ro __xal_var_lock_45_state __xal_var_quarantined)) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 0)))) then 1 else 0)

/-- Alien type: (framed_ro : Int) -> (op_kind : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_host_op_allowed (__xal_var_framed_45_ro : AVal) (__xal_var_op_45_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_op_45_kind) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_op_45_kind (AVal.int 1)) then (aFxLe __xal_var_op_45_kind (AVal.int 5)) else AVal.nil) then (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (AVal.int 1) else (if aTruth (let __xal_or := (aFxEq __xal_var_op_45_kind (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_op_45_kind (AVal.int 2))) then (AVal.int 1) else (AVal.int 0))) else (AVal.int 0)))))

@[simp] def os_ui_session_sm_os_ui_ssm_host_op_allowed_typed (__xal_var_framed_45_ro : Int) (__xal_var_op_45_kind : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_op_45_kind) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_op_45_kind) <= (aFxWrap 5)))) then (if _h : (aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0) then 1 else (if _h : ((decide ((aFxWrap __xal_var_op_45_kind) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_op_45_kind) = (aFxWrap 2)))) then 1 else 0)) else 0)

/-- Alien type: (framed_ro : Int) -> (quarantined : Int) -> (lock_state : Int) -> (live_ready : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_unlock_begin_ok (__xal_var_framed_45_ro : AVal) (__xal_var_quarantined : AVal) (__xal_var_lock_45_state : AVal) (__xal_var_live_45_ready : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_lock_45_state) (aGuard (aIn61 __xal_var_live_45_ready) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (if aTruth (aFxEq __xal_var_quarantined (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq __xal_var_lock_45_state (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_lock_45_state (AVal.int 2))) then (aFxEq __xal_var_live_45_ready (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_ui_session_sm_os_ui_ssm_unlock_begin_ok_typed (__xal_var_framed_45_ro : Int) (__xal_var_quarantined : Int) (__xal_var_lock_45_state : Int) (__xal_var_live_45_ready : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_quarantined) = (aFxWrap 0)))) && ((decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 2))))) && (decide ((aFxWrap __xal_var_live_45_ready) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (verified : Int) -> (sub_id : Int) -> (handoff_sub : Int) -> (auth_gen : Int) -> (handoff_ag : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_present_match_p (__xal_var_verified : AVal) (__xal_var_sub_45_id : AVal) (__xal_var_handoff_45_sub : AVal) (__xal_var_auth_45_gen : AVal) (__xal_var_handoff_45_ag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_verified) (aGuard (aIn61 __xal_var_sub_45_id) (aGuard (aIn61 __xal_var_handoff_45_sub) (aGuard (aIn61 __xal_var_auth_45_gen) (aGuard (aIn61 __xal_var_handoff_45_ag) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_verified (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_sub_45_id) (AVal.int 1)) then (if aTruth (aFxEq __xal_var_sub_45_id __xal_var_handoff_45_sub) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_auth_45_gen) (AVal.int 1)) then (aFxEq __xal_var_auth_45_gen __xal_var_handoff_45_ag) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))

@[simp] def os_ui_session_sm_os_ui_ssm_present_match_p_typed (__xal_var_verified : Int) (__xal_var_sub_45_id : Int) (__xal_var_handoff_45_sub : Int) (__xal_var_auth_45_gen : Int) (__xal_var_handoff_45_ag : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_verified) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_sub_45_id)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_sub_45_id) = (aFxWrap __xal_var_handoff_45_sub) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_auth_45_gen)) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_auth_45_gen) = (aFxWrap __xal_var_handoff_45_ag))) else false) else false) else false) else false) then 1 else 0)

/-- Alien type: (verified : Int) -> (sub_id : Int) -> (handoff_sub : Int) -> (auth_gen : Int) -> (handoff_ag : Int) -> (frame_class : Int) -> (pending_handoff : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_handoff_latch_kind (__xal_var_verified : AVal) (__xal_var_sub_45_id : AVal) (__xal_var_handoff_45_sub : AVal) (__xal_var_auth_45_gen : AVal) (__xal_var_handoff_45_ag : AVal) (__xal_var_frame_45_class : AVal) (__xal_var_pending_45_handoff : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_verified) (aGuard (aIn61 __xal_var_sub_45_id) (aGuard (aIn61 __xal_var_handoff_45_sub) (aGuard (aIn61 __xal_var_auth_45_gen) (aGuard (aIn61 __xal_var_handoff_45_ag) (aGuard (aIn61 __xal_var_frame_45_class) (aGuard (aIn61 __xal_var_pending_45_handoff) (aRet61 (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_present_match_p __xal_var_verified __xal_var_sub_45_id __xal_var_handoff_45_sub __xal_var_auth_45_gen __xal_var_handoff_45_ag) (AVal.int 1)) then (if aTruth (if aTruth (aFxEq __xal_var_frame_45_class (AVal.int 1)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 1)) else AVal.nil) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq __xal_var_frame_45_class (AVal.int 2)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 2)) else AVal.nil) then (AVal.int 2) else (AVal.int 0))) else (AVal.int 0))))))))))

@[simp] def os_ui_session_sm_os_ui_ssm_handoff_latch_kind_typed (__xal_var_verified : Int) (__xal_var_sub_45_id : Int) (__xal_var_handoff_45_sub : Int) (__xal_var_auth_45_gen : Int) (__xal_var_handoff_45_ag : Int) (__xal_var_frame_45_class : Int) (__xal_var_pending_45_handoff : Int) : Int :=
  (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_present_match_p_typed __xal_var_verified __xal_var_sub_45_id __xal_var_handoff_45_sub __xal_var_auth_45_gen __xal_var_handoff_45_ag)) = (aFxWrap 1) then (if _h : ((decide ((aFxWrap __xal_var_frame_45_class) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 1)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_frame_45_class) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 2)))) then 2 else 0)) else 0)

/-- Alien type: (lock_state : Int) -> (latch_kind : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_handoff_next_lock (__xal_var_lock_45_state : AVal) (__xal_var_latch_45_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_lock_45_state) (aGuard (aIn61 __xal_var_latch_45_kind) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_latch_45_kind (AVal.int 1)) then (aFxEq __xal_var_lock_45_state (AVal.int 3)) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth (aFxEq __xal_var_latch_45_kind (AVal.int 2)) then (aFxEq __xal_var_lock_45_state (AVal.int 4)) else AVal.nil) then (AVal.int 1) else __xal_var_lock_45_state)))))

@[simp] def os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed (__xal_var_lock_45_state : Int) (__xal_var_latch_45_kind : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_latch_45_kind) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 3)))) then 2 else (if _h : ((decide ((aFxWrap __xal_var_latch_45_kind) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 4)))) then 1 else __xal_var_lock_45_state))

/-- Alien type: (pending_handoff : Int) -> (latch_kind : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_handoff_next_pending (__xal_var_pending_45_handoff : AVal) (__xal_var_latch_45_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pending_45_handoff) (aGuard (aIn61 __xal_var_latch_45_kind) (aRet61 (if aTruth (let __xal_or := (if aTruth (aFxEq __xal_var_latch_45_kind (AVal.int 1)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 1)) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq __xal_var_latch_45_kind (AVal.int 2)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 2)) else AVal.nil)) then (AVal.int 0) else __xal_var_pending_45_handoff))))

@[simp] def os_ui_session_sm_os_ui_ssm_handoff_next_pending_typed (__xal_var_pending_45_handoff : Int) (__xal_var_latch_45_kind : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_latch_45_kind) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 1)))) || ((decide ((aFxWrap __xal_var_latch_45_kind) = (aFxWrap 2))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 2))))) then 0 else __xal_var_pending_45_handoff)

/-- Alien type: (pending_handoff : Int) -> (req_lock_handoff : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_recompose_lock_handoff_ok (__xal_var_pending_45_handoff : AVal) (__xal_var_req_45_lock_45_handoff : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pending_45_handoff) (aGuard (aIn61 __xal_var_req_45_lock_45_handoff) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_req_45_lock_45_handoff (AVal.int 1)) then (aFxEq __xal_var_pending_45_handoff (AVal.int 2)) else AVal.nil) then (AVal.int 0) else (AVal.int 1)))))

@[simp] def os_ui_session_sm_os_ui_ssm_recompose_lock_handoff_ok_typed (__xal_var_pending_45_handoff : Int) (__xal_var_req_45_lock_45_handoff : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_req_45_lock_45_handoff) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_pending_45_handoff) = (aFxWrap 2)))) then 0 else 1)

/-- Alien type: (overlay_active : Int) -> (is_cancel : Int) -> (now_ms : Int) -> (last_alive_ms : Int) -> (pres_ms : Int) -> (pres_ag : Int) -> (cur_ag : Int) -> (req_ve : Int) -> (pres_ve : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_overlay_action_ok (__xal_var_overlay_45_active : AVal) (__xal_var_is_45_cancel : AVal) (__xal_var_now_45_ms : AVal) (__xal_var_last_45_alive_45_ms : AVal) (__xal_var_pres_45_ms : AVal) (__xal_var_pres_45_ag : AVal) (__xal_var_cur_45_ag : AVal) (__xal_var_req_45_ve : AVal) (__xal_var_pres_45_ve : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_overlay_45_active) (aGuard (aIn61 __xal_var_is_45_cancel) (aGuard (aIn61 __xal_var_now_45_ms) (aGuard (aIn61 __xal_var_last_45_alive_45_ms) (aGuard (aIn61 __xal_var_pres_45_ms) (aGuard (aIn61 __xal_var_pres_45_ag) (aGuard (aIn61 __xal_var_cur_45_ag) (aGuard (aIn61 __xal_var_req_45_ve) (aGuard (aIn61 __xal_var_pres_45_ve) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_overlay_45_active (AVal.int 1)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_now_45_ms) (AVal.int 1)) then (aFxEq (os_ui_session_sm_os_ui_ssm_flag_p __xal_var_is_45_cancel) (AVal.int 1)) else AVal.nil) else AVal.nil) then (if aTruth (aFxEq __xal_var_is_45_cancel (AVal.int 1)) then (AVal.int 1) else (if aTruth (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_ts_ok __xal_var_last_45_alive_45_ms) (AVal.int 1)) then (if aTruth (aFxGe __xal_var_now_45_ms __xal_var_last_45_alive_45_ms) then (if aTruth (aFxLe (aFxSub __xal_var_now_45_ms __xal_var_last_45_alive_45_ms) (AVal.int 1000)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_pres_45_ms) (AVal.int 1)) then (if aTruth (aFxGe __xal_var_now_45_ms __xal_var_pres_45_ms) then (if aTruth (aFxGe (aFxSub __xal_var_now_45_ms __xal_var_pres_45_ms) (AVal.int 400)) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_cur_45_ag) (AVal.int 1)) then (if aTruth (aFxEq __xal_var_pres_45_ag __xal_var_cur_45_ag) then (if aTruth (aFxEq (os_ui_session_sm_os_ui_ssm_id_ok __xal_var_req_45_ve) (AVal.int 1)) then (aFxEq __xal_var_req_45_ve __xal_var_pres_45_ve) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))) else (AVal.int 0))))))))))))

def os_ui_session_sm_os_ui_ssm_overlay_action_ok_typed (__xal_var_overlay_45_active : Int) (__xal_var_is_45_cancel : Int) (__xal_var_now_45_ms : Int) (__xal_var_last_45_alive_45_ms : Int) (__xal_var_pres_45_ms : Int) (__xal_var_pres_45_ag : Int) (__xal_var_cur_45_ag : Int) (__xal_var_req_45_ve : Int) (__xal_var_pres_45_ve : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_overlay_45_active) = (aFxWrap 1) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_now_45_ms)) = (aFxWrap 1) then (decide ((aFxWrap (os_ui_session_sm_os_ui_ssm_flag_p_typed __xal_var_is_45_cancel)) = (aFxWrap 1))) else false) else false) then (if _h : (aFxWrap __xal_var_is_45_cancel) = (aFxWrap 1) then 1 else (if _h : (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_ts_ok_typed __xal_var_last_45_alive_45_ms)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_now_45_ms) >= (aFxWrap __xal_var_last_45_alive_45_ms) then (if _h : (aFxWrap (aFxSubInt __xal_var_now_45_ms __xal_var_last_45_alive_45_ms)) <= (aFxWrap 1000) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_pres_45_ms)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_now_45_ms) >= (aFxWrap __xal_var_pres_45_ms) then (if _h : (aFxWrap (aFxSubInt __xal_var_now_45_ms __xal_var_pres_45_ms)) >= (aFxWrap 400) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_cur_45_ag)) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_pres_45_ag) = (aFxWrap __xal_var_cur_45_ag) then (if _h : (aFxWrap (os_ui_session_sm_os_ui_ssm_id_ok_typed __xal_var_req_45_ve)) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_req_45_ve) = (aFxWrap __xal_var_pres_45_ve))) else false) else false) else false) else false) else false) else false) else false) else false) else false) then 1 else 0)) else 0)

/-- Alien type: (prev_lock_state : Int) -> (cur_lock_state : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_sak_barrier_needed (__xal_var_prev_45_lock_45_state : AVal) (__xal_var_cur_45_lock_45_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_lock_45_state) (aGuard (aIn61 __xal_var_cur_45_lock_45_state) (aRet61 (if aTruth (if aTruth (aNot (aFxEq __xal_var_prev_45_lock_45_state (AVal.int 3))) then (aFxEq __xal_var_cur_45_lock_45_state (AVal.int 3)) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))

@[simp] def os_ui_session_sm_os_ui_ssm_sak_barrier_needed_typed (__xal_var_prev_45_lock_45_state : Int) (__xal_var_cur_45_lock_45_state : Int) : Int :=
  (if _h : ((!(decide ((aFxWrap __xal_var_prev_45_lock_45_state) = (aFxWrap 3)))) && (decide ((aFxWrap __xal_var_cur_45_lock_45_state) = (aFxWrap 3)))) then 1 else 0)

/-- Alien type: (prev_ls : Int) -> (framed_ro : Int) -> Int -/
def os_ui_session_sm_os_ui_ssm_sak_next_lock (__xal_var_prev_45_ls : AVal) (__xal_var_framed_45_ro : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_ls) (aGuard (aIn61 __xal_var_framed_45_ro) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 1)) then (aFxEq __xal_var_prev_45_ls (AVal.int 2)) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth (aFxGe __xal_var_prev_45_ls (AVal.int 1)) then (if aTruth (aFxLe __xal_var_prev_45_ls (AVal.int 4)) then (aFxEq __xal_var_framed_45_ro (AVal.int 0)) else AVal.nil) else AVal.nil) then (AVal.int 3) else (AVal.int 3))))))

@[simp] def os_ui_session_sm_os_ui_ssm_sak_next_lock_typed (__xal_var_prev_45_ls : Int) (__xal_var_framed_45_ro : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_prev_45_ls) = (aFxWrap 2)))) then 2 else (if _h : (((decide ((aFxWrap __xal_var_prev_45_ls) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_prev_45_ls) <= (aFxWrap 4)))) && (decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0)))) then 3 else 3))

end OsUiSessionSmExtracted
