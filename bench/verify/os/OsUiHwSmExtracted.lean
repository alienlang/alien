-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsUiHwSmExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (sub_id : Int) -> (last_hw_latched_sub : Int) -> (pinned_match : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p3_can_release_sub (__xal_var_sub_45_id : AVal) (__xal_var_last_45_hw_45_latched_45_sub : AVal) (__xal_var_pinned_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sub_45_id) (aGuard (aIn61 __xal_var_last_45_hw_45_latched_45_sub) (aGuard (aIn61 __xal_var_pinned_45_match) (aRet61 (if aTruth (if aTruth (aFxGt __xal_var_sub_45_id (AVal.int 0)) then (if aTruth (aNot (aFxEq __xal_var_sub_45_id __xal_var_last_45_hw_45_latched_45_sub)) then (aFxEq __xal_var_pinned_45_match (AVal.int 0)) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p3_can_release_sub_typed (__xal_var_sub_45_id : Int) (__xal_var_last_45_hw_45_latched_45_sub : Int) (__xal_var_pinned_45_match : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_sub_45_id) > (aFxWrap 0))) && (!(decide ((aFxWrap __xal_var_sub_45_id) = (aFxWrap __xal_var_last_45_hw_45_latched_45_sub))))) && (decide ((aFxWrap __xal_var_pinned_45_match) = (aFxWrap 0)))) then 1 else 0)

/-- Alien type: (cur_latched_gen : Int) -> (event_kind : Int) -> (ev_gen : Int) -> (fence_gen : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen (__xal_var_cur_45_latched_45_gen : AVal) (__xal_var_event_45_kind : AVal) (__xal_var_ev_45_gen : AVal) (__xal_var_fence_45_gen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_latched_45_gen) (aGuard (aIn61 __xal_var_event_45_kind) (aGuard (aIn61 __xal_var_ev_45_gen) (aGuard (aIn61 __xal_var_fence_45_gen) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_event_45_kind (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_event_45_kind (AVal.int 2))) then (AVal.int 0) else (if aTruth (if aTruth (aFxEq __xal_var_event_45_kind (AVal.int 3)) then (if aTruth (aFxEq __xal_var_ev_45_gen __xal_var_fence_45_gen) then (aFxGt __xal_var_fence_45_gen (AVal.int 0)) else AVal.nil) else AVal.nil) then __xal_var_fence_45_gen else __xal_var_cur_45_latched_45_gen)))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed (__xal_var_cur_45_latched_45_gen : Int) (__xal_var_event_45_kind : Int) (__xal_var_ev_45_gen : Int) (__xal_var_fence_45_gen : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_event_45_kind) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_event_45_kind) = (aFxWrap 2)))) then 0 else (if _h : (((decide ((aFxWrap __xal_var_event_45_kind) = (aFxWrap 3))) && (decide ((aFxWrap __xal_var_ev_45_gen) = (aFxWrap __xal_var_fence_45_gen)))) && (decide ((aFxWrap __xal_var_fence_45_gen) > (aFxWrap 0)))) then __xal_var_fence_45_gen else __xal_var_cur_45_latched_45_gen))

/-- Alien type: (session_state : Int) -> (fence_gen : Int) -> (lock_latched_gen : Int) -> (ks_acked_gen : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p3_can_complete_lock (__xal_var_session_45_state : AVal) (__xal_var_fence_45_gen : AVal) (__xal_var_lock_45_latched_45_gen : AVal) (__xal_var_ks_45_acked_45_gen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_session_45_state) (aGuard (aIn61 __xal_var_fence_45_gen) (aGuard (aIn61 __xal_var_lock_45_latched_45_gen) (aGuard (aIn61 __xal_var_ks_45_acked_45_gen) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_session_45_state (AVal.int 3)) then (if aTruth (aFxGt __xal_var_fence_45_gen (AVal.int 0)) then (if aTruth (aFxEq __xal_var_lock_45_latched_45_gen __xal_var_fence_45_gen) then (aFxEq __xal_var_ks_45_acked_45_gen __xal_var_fence_45_gen) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed (__xal_var_session_45_state : Int) (__xal_var_fence_45_gen : Int) (__xal_var_lock_45_latched_45_gen : Int) (__xal_var_ks_45_acked_45_gen : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_session_45_state) = (aFxWrap 3))) && (decide ((aFxWrap __xal_var_fence_45_gen) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_lock_45_latched_45_gen) = (aFxWrap __xal_var_fence_45_gen)))) && (decide ((aFxWrap __xal_var_ks_45_acked_45_gen) = (aFxWrap __xal_var_fence_45_gen)))) then 1 else 0)

/-- Alien type: (cur_qstate : Int) -> (cur_qgen : Int) -> (enter_quar : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen (__xal_var_cur_45_qstate : AVal) (__xal_var_cur_45_qgen : AVal) (__xal_var_enter_45_quar : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_qstate) (aGuard (aIn61 __xal_var_cur_45_qgen) (aGuard (aIn61 __xal_var_enter_45_quar) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_enter_45_quar (AVal.int 1)) then (if aTruth (aNot (aFxEq __xal_var_cur_45_qstate (AVal.int 2))) then (aNot (aFxEq __xal_var_cur_45_qstate (AVal.int 3))) else AVal.nil) else AVal.nil) then (if aTruth (if aTruth (aFxGe __xal_var_cur_45_qgen (AVal.int 0)) then (aFxLt __xal_var_cur_45_qgen (AVal.int 4503599627370495)) else AVal.nil) then (aFxAdd __xal_var_cur_45_qgen (AVal.int 1)) else (AVal.int 0)) else __xal_var_cur_45_qgen)))))

@[simp] def os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed (__xal_var_cur_45_qstate : Int) (__xal_var_cur_45_qgen : Int) (__xal_var_enter_45_quar : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_enter_45_quar) = (aFxWrap 1))) && (!(decide ((aFxWrap __xal_var_cur_45_qstate) = (aFxWrap 2))))) && (!(decide ((aFxWrap __xal_var_cur_45_qstate) = (aFxWrap 3))))) then (if _h : ((decide ((aFxWrap __xal_var_cur_45_qgen) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_cur_45_qgen) < (aFxWrap 4503599627370495)))) then (aFxAddInt __xal_var_cur_45_qgen 1) else 0) else __xal_var_cur_45_qgen)

/-- Alien type: (target_class : Int) -> (latched_class : Int) -> (qstate : Int) -> (recovery_token : Int) -> (expected_token : Int) -> (now_ms : Int) -> (deadline_ms : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p3_recovery_allowed (__xal_var_target_45_class : AVal) (__xal_var_latched_45_class : AVal) (__xal_var_qstate : AVal) (__xal_var_recovery_45_token : AVal) (__xal_var_expected_45_token : AVal) (__xal_var_now_45_ms : AVal) (__xal_var_deadline_45_ms : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_target_45_class) (aGuard (aIn61 __xal_var_latched_45_class) (aGuard (aIn61 __xal_var_qstate) (aGuard (aIn61 __xal_var_recovery_45_token) (aGuard (aIn61 __xal_var_expected_45_token) (aGuard (aIn61 __xal_var_now_45_ms) (aGuard (aIn61 __xal_var_deadline_45_ms) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_qstate (AVal.int 3)) then (if aTruth (aFxGt __xal_var_target_45_class (AVal.int 0)) then (if aTruth (aFxEq __xal_var_latched_45_class __xal_var_target_45_class) then (if aTruth (aFxGt __xal_var_recovery_45_token (AVal.int 0)) then (if aTruth (aFxEq __xal_var_recovery_45_token __xal_var_expected_45_token) then (aFxLe __xal_var_now_45_ms __xal_var_deadline_45_ms) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p3_recovery_allowed_typed (__xal_var_target_45_class : Int) (__xal_var_latched_45_class : Int) (__xal_var_qstate : Int) (__xal_var_recovery_45_token : Int) (__xal_var_expected_45_token : Int) (__xal_var_now_45_ms : Int) (__xal_var_deadline_45_ms : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_qstate) = (aFxWrap 3))) && (decide ((aFxWrap __xal_var_target_45_class) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_latched_45_class) = (aFxWrap __xal_var_target_45_class)))) && (decide ((aFxWrap __xal_var_recovery_45_token) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_recovery_45_token) = (aFxWrap __xal_var_expected_45_token)))) && (decide ((aFxWrap __xal_var_now_45_ms) <= (aFxWrap __xal_var_deadline_45_ms)))) then 1 else 0)

/-- Alien type: (ev_kind : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating (__xal_var_ev_45_kind : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ev_45_kind) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_ev_45_kind (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_ev_45_kind (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ev_45_kind (AVal.int 8)))) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed (__xal_var_ev_45_kind : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_ev_45_kind) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_ev_45_kind) = (aFxWrap 3)))) || (decide ((aFxWrap __xal_var_ev_45_kind) = (aFxWrap 8)))) then 1 else 0)

/-- Alien type: (ev_kind : Int) -> (lock_state : Int) -> (t_lo : Int) -> (t_hi : Int) -> (delay_us : Int) -> (trunc_floor : Int) -> (watermark_ok : Int) -> (auth_ok : Int) -> (auth_gen_ok : Int) -> (att_ep : Int) -> (active_att_ep : Int) -> (held_mask : Int) -> (act_seq : Int) -> (bound_seq : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p7_can_activate (__xal_var_ev_45_kind : AVal) (__xal_var_lock_45_state : AVal) (__xal_var_t_45_lo : AVal) (__xal_var_t_45_hi : AVal) (__xal_var_delay_45_us : AVal) (__xal_var_trunc_45_floor : AVal) (__xal_var_watermark_45_ok : AVal) (__xal_var_auth_45_ok : AVal) (__xal_var_auth_45_gen_45_ok : AVal) (__xal_var_att_45_ep : AVal) (__xal_var_active_45_att_45_ep : AVal) (__xal_var_held_45_mask : AVal) (__xal_var_act_45_seq : AVal) (__xal_var_bound_45_seq : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ev_45_kind) (aGuard (aIn61 __xal_var_lock_45_state) (aGuard (aIn61 __xal_var_t_45_lo) (aGuard (aIn61 __xal_var_t_45_hi) (aGuard (aIn61 __xal_var_delay_45_us) (aGuard (aIn61 __xal_var_trunc_45_floor) (aGuard (aIn61 __xal_var_watermark_45_ok) (aGuard (aIn61 __xal_var_auth_45_ok) (aGuard (aIn61 __xal_var_auth_45_gen_45_ok) (aGuard (aIn61 __xal_var_att_45_ep) (aGuard (aIn61 __xal_var_active_45_att_45_ep) (aGuard (aIn61 __xal_var_held_45_mask) (aGuard (aIn61 __xal_var_act_45_seq) (aGuard (aIn61 __xal_var_bound_45_seq) (aRet61 (if aTruth (if aTruth (aFxEq (os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating __xal_var_ev_45_kind) (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lock_45_state (AVal.int 1)) then (if aTruth (aFxLe __xal_var_t_45_lo __xal_var_t_45_hi) then (if aTruth (aFxGe __xal_var_delay_45_us (AVal.int 0)) then (if aTruth (let __xal_or := (aFxLe __xal_var_trunc_45_floor (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt (aFxSub __xal_var_t_45_lo __xal_var_delay_45_us) __xal_var_trunc_45_floor)) then (if aTruth (aFxEq __xal_var_watermark_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_auth_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_auth_45_gen_45_ok (AVal.int 1)) then (if aTruth (aFxGt __xal_var_att_45_ep (AVal.int 0)) then (if aTruth (aFxEq __xal_var_att_45_ep __xal_var_active_45_att_45_ep) then (if aTruth (aFxEq __xal_var_held_45_mask (AVal.int 0)) then (if aTruth (aFxGt __xal_var_act_45_seq (AVal.int 0)) then (aFxEq __xal_var_act_45_seq __xal_var_bound_45_seq) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))))))))))

def os_ui_hw_sm_os_ui_sm_p7_can_activate_typed (__xal_var_ev_45_kind : Int) (__xal_var_lock_45_state : Int) (__xal_var_t_45_lo : Int) (__xal_var_t_45_hi : Int) (__xal_var_delay_45_us : Int) (__xal_var_trunc_45_floor : Int) (__xal_var_watermark_45_ok : Int) (__xal_var_auth_45_ok : Int) (__xal_var_auth_45_gen_45_ok : Int) (__xal_var_att_45_ep : Int) (__xal_var_active_45_att_45_ep : Int) (__xal_var_held_45_mask : Int) (__xal_var_act_45_seq : Int) (__xal_var_bound_45_seq : Int) : Int :=
  (if _h : (((((((((((((decide ((aFxWrap (os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed __xal_var_ev_45_kind)) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_lock_45_state) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_t_45_lo) <= (aFxWrap __xal_var_t_45_hi)))) && (decide ((aFxWrap __xal_var_delay_45_us) >= (aFxWrap 0)))) && ((decide ((aFxWrap __xal_var_trunc_45_floor) <= (aFxWrap 0))) || (decide ((aFxWrap (aFxSubInt __xal_var_t_45_lo __xal_var_delay_45_us)) > (aFxWrap __xal_var_trunc_45_floor))))) && (decide ((aFxWrap __xal_var_watermark_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_auth_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_auth_45_gen_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_att_45_ep) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_att_45_ep) = (aFxWrap __xal_var_active_45_att_45_ep)))) && (decide ((aFxWrap __xal_var_held_45_mask) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_act_45_seq) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_act_45_seq) = (aFxWrap __xal_var_bound_45_seq)))) then 1 else 0)

/-- Alien type: (cur_active : Int) -> (sak_state : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p7_sak_reclaim_active (__xal_var_cur_45_active : AVal) (__xal_var_sak_45_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_active) (aGuard (aIn61 __xal_var_sak_45_state) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_sak_45_state (AVal.int 1)) then (if aTruth (aFxLe __xal_var_sak_45_state (AVal.int 7)) then (aNot (aFxEq __xal_var_sak_45_state (AVal.int 3))) else AVal.nil) else AVal.nil) then (AVal.int 0) else __xal_var_cur_45_active))))

@[simp] def os_ui_hw_sm_os_ui_sm_p7_sak_reclaim_active_typed (__xal_var_cur_45_active : Int) (__xal_var_sak_45_state : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_sak_45_state) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_sak_45_state) <= (aFxWrap 7)))) && (!(decide ((aFxWrap __xal_var_sak_45_state) = (aFxWrap 3))))) then 0 else __xal_var_cur_45_active)

/-- Alien type: (cur_floor : Int) -> (evicted_t_lo : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor (__xal_var_cur_45_floor : AVal) (__xal_var_evicted_45_t_45_lo : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_floor) (aGuard (aIn61 __xal_var_evicted_45_t_45_lo) (aRet61 (if aTruth (aFxGt __xal_var_evicted_45_t_45_lo __xal_var_cur_45_floor) then __xal_var_evicted_45_t_45_lo else __xal_var_cur_45_floor))))

def os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_int (__xal_var_cur_45_floor : Int) (__xal_var_evicted_45_t_45_lo : Int) : Int :=
  (if (aFxWrap __xal_var_evicted_45_t_45_lo) > (aFxWrap __xal_var_cur_45_floor) then __xal_var_evicted_45_t_45_lo else __xal_var_cur_45_floor)

@[simp] def os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed (__xal_var_cur_45_floor : Int) (__xal_var_evicted_45_t_45_lo : Int) : Int :=
  (if _h : (aFxWrap __xal_var_evicted_45_t_45_lo) > (aFxWrap __xal_var_cur_45_floor) then __xal_var_evicted_45_t_45_lo else __xal_var_cur_45_floor)

/-- Alien type: (cur_power_epoch : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch (__xal_var_cur_45_power_45_epoch : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_power_45_epoch) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_cur_45_power_45_epoch (AVal.int 0)) then (aFxLt __xal_var_cur_45_power_45_epoch (AVal.int 4503599627370495)) else AVal.nil) then (aFxAdd __xal_var_cur_45_power_45_epoch (AVal.int 1)) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed (__xal_var_cur_45_power_45_epoch : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_cur_45_power_45_epoch) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_cur_45_power_45_epoch) < (aFxWrap 4503599627370495)))) then (aFxAddInt __xal_var_cur_45_power_45_epoch 1) else 0)

/-- Alien type: (reported_state : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_resync_valid_state (__xal_var_reported_45_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_reported_45_state) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_reported_45_state (AVal.int 0)) then (aFxLe __xal_var_reported_45_state (AVal.int 3)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_p6_resync_valid_state_typed (__xal_var_reported_45_state : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_reported_45_state) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_reported_45_state) <= (aFxWrap 3)))) then 1 else 0)

/-- Alien type: (reported_state : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_hw_power_state_valid (__xal_var_reported_45_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_reported_45_state) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_reported_45_state (AVal.int 0)) then (aFxLe __xal_var_reported_45_state (AVal.int 2)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_p6_hw_power_state_valid_typed (__xal_var_reported_45_state : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_reported_45_state) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_reported_45_state) <= (aFxWrap 2)))) then 1 else 0)

/-- Alien type: (qstate : Int) -> (renewal_enabled : Int) -> (latched_ind : Int) -> (power_epoch : Int) -> (permit_power_epoch : Int) -> (hb_fresh : Int) -> (rev_gen_ok : Int) -> (power_resolved : Int) -> (led_fresh : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_can_renew_permit (__xal_var_qstate : AVal) (__xal_var_renewal_45_enabled : AVal) (__xal_var_latched_45_ind : AVal) (__xal_var_power_45_epoch : AVal) (__xal_var_permit_45_power_45_epoch : AVal) (__xal_var_hb_45_fresh : AVal) (__xal_var_rev_45_gen_45_ok : AVal) (__xal_var_power_45_resolved : AVal) (__xal_var_led_45_fresh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_qstate) (aGuard (aIn61 __xal_var_renewal_45_enabled) (aGuard (aIn61 __xal_var_latched_45_ind) (aGuard (aIn61 __xal_var_power_45_epoch) (aGuard (aIn61 __xal_var_permit_45_power_45_epoch) (aGuard (aIn61 __xal_var_hb_45_fresh) (aGuard (aIn61 __xal_var_rev_45_gen_45_ok) (aGuard (aIn61 __xal_var_power_45_resolved) (aGuard (aIn61 __xal_var_led_45_fresh) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_qstate (AVal.int 0)) then (if aTruth (aFxEq __xal_var_renewal_45_enabled (AVal.int 1)) then (if aTruth (aFxEq __xal_var_latched_45_ind (AVal.int 1)) then (if aTruth (aFxGt __xal_var_power_45_epoch (AVal.int 0)) then (if aTruth (aFxEq __xal_var_permit_45_power_45_epoch __xal_var_power_45_epoch) then (if aTruth (aFxEq __xal_var_hb_45_fresh (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rev_45_gen_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_power_45_resolved (AVal.int 1)) then (aFxEq __xal_var_led_45_fresh (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))))))

def os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed (__xal_var_qstate : Int) (__xal_var_renewal_45_enabled : Int) (__xal_var_latched_45_ind : Int) (__xal_var_power_45_epoch : Int) (__xal_var_permit_45_power_45_epoch : Int) (__xal_var_hb_45_fresh : Int) (__xal_var_rev_45_gen_45_ok : Int) (__xal_var_power_45_resolved : Int) (__xal_var_led_45_fresh : Int) : Int :=
  (if _h : (((((((((decide ((aFxWrap __xal_var_qstate) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_renewal_45_enabled) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_latched_45_ind) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_power_45_epoch) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_permit_45_power_45_epoch) = (aFxWrap __xal_var_power_45_epoch)))) && (decide ((aFxWrap __xal_var_hb_45_fresh) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rev_45_gen_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_power_45_resolved) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_led_45_fresh) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (delivery_enabled : Int) -> (sample_epoch : Int) -> (cur_power_epoch : Int) -> (permit_active : Int) -> (power_resolved : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample (__xal_var_delivery_45_enabled : AVal) (__xal_var_sample_45_epoch : AVal) (__xal_var_cur_45_power_45_epoch : AVal) (__xal_var_permit_45_active : AVal) (__xal_var_power_45_resolved : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_delivery_45_enabled) (aGuard (aIn61 __xal_var_sample_45_epoch) (aGuard (aIn61 __xal_var_cur_45_power_45_epoch) (aGuard (aIn61 __xal_var_permit_45_active) (aGuard (aIn61 __xal_var_power_45_resolved) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_delivery_45_enabled (AVal.int 1)) then (if aTruth (aFxEq __xal_var_permit_45_active (AVal.int 1)) then (if aTruth (aFxEq __xal_var_power_45_resolved (AVal.int 1)) then (if aTruth (aFxGt __xal_var_cur_45_power_45_epoch (AVal.int 0)) then (aFxEq __xal_var_sample_45_epoch __xal_var_cur_45_power_45_epoch) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed (__xal_var_delivery_45_enabled : Int) (__xal_var_sample_45_epoch : Int) (__xal_var_cur_45_power_45_epoch : Int) (__xal_var_permit_45_active : Int) (__xal_var_power_45_resolved : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_delivery_45_enabled) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_permit_45_active) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_power_45_resolved) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cur_45_power_45_epoch) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_sample_45_epoch) = (aFxWrap __xal_var_cur_45_power_45_epoch)))) then 1 else 0)

/-- Alien type: (session_state : Int) -> (flush_active : Int) -> (framed_ro : Int) -> (spk_quarantined : Int) -> (output_confined : Int) -> (spk_gen : Int) -> (cur_spk_gen : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker (__xal_var_session_45_state : AVal) (__xal_var_flush_45_active : AVal) (__xal_var_framed_45_ro : AVal) (__xal_var_spk_45_quarantined : AVal) (__xal_var_output_45_confined : AVal) (__xal_var_spk_45_gen : AVal) (__xal_var_cur_45_spk_45_gen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_session_45_state) (aGuard (aIn61 __xal_var_flush_45_active) (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_spk_45_quarantined) (aGuard (aIn61 __xal_var_output_45_confined) (aGuard (aIn61 __xal_var_spk_45_gen) (aGuard (aIn61 __xal_var_cur_45_spk_45_gen) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_session_45_state (AVal.int 1)) then (if aTruth (aFxEq __xal_var_flush_45_active (AVal.int 0)) then (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (if aTruth (aFxEq __xal_var_spk_45_quarantined (AVal.int 0)) then (if aTruth (aFxEq __xal_var_output_45_confined (AVal.int 1)) then (if aTruth (aFxGt __xal_var_cur_45_spk_45_gen (AVal.int 0)) then (aFxEq __xal_var_spk_45_gen __xal_var_cur_45_spk_45_gen) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))))

@[simp] def os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker_typed (__xal_var_session_45_state : Int) (__xal_var_flush_45_active : Int) (__xal_var_framed_45_ro : Int) (__xal_var_spk_45_quarantined : Int) (__xal_var_output_45_confined : Int) (__xal_var_spk_45_gen : Int) (__xal_var_cur_45_spk_45_gen : Int) : Int :=
  (if _h : (((((((decide ((aFxWrap __xal_var_session_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_flush_45_active) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_spk_45_quarantined) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_output_45_confined) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cur_45_spk_45_gen) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_spk_45_gen) = (aFxWrap __xal_var_cur_45_spk_45_gen)))) then 1 else 0)

/-- Alien type: (seq : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle (__xal_var_seq : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_seq) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_seq (AVal.int 0)) then (aFxLt __xal_var_seq (AVal.int 1099511627776)) else AVal.nil) then (aFxAdd (AVal.int 1099511627776) __xal_var_seq) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed (__xal_var_seq : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_seq) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_seq) < (aFxWrap 1099511627776)))) then (aFxAddInt 1099511627776 __xal_var_seq) else 0)

/-- Alien type: (h : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (aFxLt __xal_var_h (AVal.int 1099511627776)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed (__xal_var_h : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_h) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_h) < (aFxWrap 1099511627776)))) then 1 else 0)

/-- Alien type: (raw52 : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_mac_host_handle (__xal_var_raw52 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw52) (aRet61 (if aTruth (aFxLt __xal_var_raw52 (AVal.int 2)) then (AVal.int 3) else (if aTruth (aFxGt __xal_var_raw52 (AVal.int 4503599627370495)) then (AVal.int 4503599627370495) else (aFxAdd (aFxMul (AVal.int 2) (aFxDiv __xal_var_raw52 (AVal.int 2))) (AVal.int 1))))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed (__xal_var_raw52 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_raw52) < (aFxWrap 2) then 3 else (if _h : (aFxWrap __xal_var_raw52) > (aFxWrap 4503599627370495) then 4503599627370495 else (aFxAddInt (aFxMulInt 2 (aFxDivInt __xal_var_raw52 2)) 1)))

/-- Alien type: (raw52 : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_mac_app_handle (__xal_var_raw52 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw52) (aRet61 (if aTruth (aFxLt __xal_var_raw52 (AVal.int 2)) then (AVal.int 2) else (if aTruth (aFxGt __xal_var_raw52 (AVal.int 4503599627370495)) then (AVal.int 4503599627370494) else (aFxMul (AVal.int 2) (aFxDiv __xal_var_raw52 (AVal.int 2)))))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed (__xal_var_raw52 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_raw52) < (aFxWrap 2) then 2 else (if _h : (aFxWrap __xal_var_raw52) > (aFxWrap 4503599627370495) then 4503599627370494 else (aFxMulInt 2 (aFxDivInt __xal_var_raw52 2))))

/-- Alien type: (session_state : Int) -> (qstate : Int) -> (framed_ro : Int) -> (receipt_valid : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt (__xal_var_session_45_state : AVal) (__xal_var_qstate : AVal) (__xal_var_framed_45_ro : AVal) (__xal_var_receipt_45_valid : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_session_45_state) (aGuard (aIn61 __xal_var_qstate) (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_receipt_45_valid) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_session_45_state (AVal.int 1)) then (if aTruth (aFxEq __xal_var_qstate (AVal.int 0)) then (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (aFxEq __xal_var_receipt_45_valid (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt_typed (__xal_var_session_45_state : Int) (__xal_var_qstate : Int) (__xal_var_framed_45_ro : Int) (__xal_var_receipt_45_valid : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_session_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_qstate) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_receipt_45_valid) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (session_state : Int) -> (qstate : Int) -> (framed_ro : Int) -> (owner_match : Int) -> (gen_match : Int) -> (dom_id : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome (__xal_var_session_45_state : AVal) (__xal_var_qstate : AVal) (__xal_var_framed_45_ro : AVal) (__xal_var_owner_45_match : AVal) (__xal_var_gen_45_match : AVal) (__xal_var_dom_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_session_45_state) (aGuard (aIn61 __xal_var_qstate) (aGuard (aIn61 __xal_var_framed_45_ro) (aGuard (aIn61 __xal_var_owner_45_match) (aGuard (aIn61 __xal_var_gen_45_match) (aGuard (aIn61 __xal_var_dom_45_id) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_session_45_state (AVal.int 1)) then (if aTruth (aFxEq __xal_var_qstate (AVal.int 0)) then (if aTruth (aFxEq __xal_var_framed_45_ro (AVal.int 0)) then (if aTruth (aFxEq __xal_var_owner_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_gen_45_match (AVal.int 1)) then (aNot (aFxEq __xal_var_dom_45_id (AVal.int 17))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed (__xal_var_session_45_state : Int) (__xal_var_qstate : Int) (__xal_var_framed_45_ro : Int) (__xal_var_owner_45_match : Int) (__xal_var_gen_45_match : Int) (__xal_var_dom_45_id : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_session_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_qstate) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_framed_45_ro) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_owner_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_gen_45_match) = (aFxWrap 1)))) && (!(decide ((aFxWrap __xal_var_dom_45_id) = (aFxWrap 17))))) then 1 else 0)

/-- Alien type: (session_state : Int) -> (qstate : Int) -> (secure_mode : Int) -> (target_visible : Int) -> (gesture_ok : Int) -> Int -/
def os_ui_hw_sm_os_ui_sm_lf_can_focus_request (__xal_var_session_45_state : AVal) (__xal_var_qstate : AVal) (__xal_var_secure_45_mode : AVal) (__xal_var_target_45_visible : AVal) (__xal_var_gesture_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_session_45_state) (aGuard (aIn61 __xal_var_qstate) (aGuard (aIn61 __xal_var_secure_45_mode) (aGuard (aIn61 __xal_var_target_45_visible) (aGuard (aIn61 __xal_var_gesture_45_ok) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_session_45_state (AVal.int 1)) then (if aTruth (aFxEq __xal_var_qstate (AVal.int 0)) then (if aTruth (aFxEq __xal_var_secure_45_mode (AVal.int 0)) then (if aTruth (aFxEq __xal_var_target_45_visible (AVal.int 1)) then (aFxEq __xal_var_gesture_45_ok (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))))

@[simp] def os_ui_hw_sm_os_ui_sm_lf_can_focus_request_typed (__xal_var_session_45_state : Int) (__xal_var_qstate : Int) (__xal_var_secure_45_mode : Int) (__xal_var_target_45_visible : Int) (__xal_var_gesture_45_ok : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_session_45_state) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_qstate) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_secure_45_mode) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_target_45_visible) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_gesture_45_ok) = (aFxWrap 1)))) then 1 else 0)

end OsUiHwSmExtracted
