-- @alien-proof: extracted
/-
  OsUiAccessObligations: independent elaborated statement-type obligations for the desktop safety theorems
  U0..U16 of OsUiAccessSafety and all 34 Appendix D witnesses (UW1..UW11). Each obligation restates the
  pinned statement and is proved only by the corresponding OsUiAccessSafety theorem, so weakening or
  renaming any of them fails Lean 4. Init-only Lean 4, zero sorry, zero axiom, zero native_decide.
-/

import AlienPrelude
import OsUiAccessExtracted
import OsAccessExtracted
import OsUiAccessSafety
open AlienPrelude

namespace OsUiAccessObligations

open OsUiAccessExtracted
open OsAccessExtracted
open OsUiAccessSafety (inFix61)

-- Every obligation below states its hypotheses with OsUiAccessSafety.inFix61; pinning that predicate to its
-- literal bounds here means a weakened definition in the audited file fails this one.
theorem Obl_inFix61_pin : OsUiAccessSafety.inFix61 = fun n => -1152921504606846976 <= n /\ n <= 1152921504606846975 :=
  rfl

theorem Obl_U0_lifecycle_equiv_alienfs
    (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep : Int) :
    os_ui_access_os_ui_lifecycle_ok_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep =
    os_acc_lifecycle_ok_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep :=
  OsUiAccessSafety.U0_lifecycle_equiv_alienfs cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep

theorem Obl_U1_layer_confinement (kind layer holder quarantined : Int)
    (hk : inFix61 kind) (hl : inFix61 layer) (hh : inFix61 holder) (hq : inFix61 quarantined)
    (hok : os_ui_access_os_ui_layer_allowed_core_typed kind layer holder quarantined = true) :
    layer ≠ 4 ∧ kind ≠ 2 ∧ holder ≠ 1 ∧
    (layer = 3 ↔ (holder = 0 ∧ kind = 4)) ∧
    ((layer = 0 ∨ layer = 2) ↔ (holder = 0 ∧ kind = 5)) ∧
    (holder = 4 → kind = 1 ∧ layer = 1) ∧
    (kind = 3 → holder = 2) ∧
    (quarantined = 1 → holder = 0) :=
  OsUiAccessSafety.U1_layer_confinement kind layer holder quarantined hk hl hh hq hok

theorem Obl_U2_commit_sound (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_rights : inFix61 rights) (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder : inFix61 holder) (h_frame_seq : inFix61 frame_seq) (h_last_seq : inFix61 last_seq) (h_frame_bytes : inFix61 frame_bytes) (h_max_frame_bytes : inFix61 max_frame_bytes) (h_cap_sinks : inFix61 cap_sinks) (h_dom_hwm : inFix61 dom_hwm) (h_dom_fhwm : inFix61 dom_fhwm) (h_dom_sinks_ceil : inFix61 dom_sinks_ceil) (h_quarantined : inFix61 quarantined) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp)
    (hok : os_ui_access_os_ui_commit_allowed_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp = true) :
    cap_active = 1 ∧ tgt_dead = 0 ∧ anc_alive = 1 ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ cap_boot = live_boot ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ cap_owner = caller_dom ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ cap_gen = caller_gen ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ cap_tgt_ep = live_tgt_ep ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ cap_slot_ep = live_slot_ep ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧ (lease_exp = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ lease_exp)) ∧
    0 ≤ cap_kind ∧ cap_kind ≤ 5 ∧ 0 ≤ rights ∧ rights ≤ 15 ∧ 0 ≤ kind ∧ kind ≤ 5 ∧ 0 ≤ layer ∧ layer ≤ 4 ∧ 0 ≤ holder ∧ holder ≤ 4 ∧ (quarantined = 0 ∨ quarantined = 1) ∧
    1 ≤ frame_seq ∧ frame_seq ≤ 4503599627370495 ∧ 0 ≤ last_seq ∧ last_seq ≤ 4503599627370495 ∧ 1 ≤ max_frame_bytes ∧ max_frame_bytes ≤ 33177600 ∧ 0 ≤ frame_bytes ∧ frame_bytes ≤ 4503599627370495 ∧
    0 ≤ cap_sinks ∧ cap_sinks ≤ 63 ∧ 0 ≤ dom_sinks_ceil ∧ dom_sinks_ceil ≤ 63 ∧ 0 ≤ dom_hwm ∧ dom_hwm ≤ 4 ∧ 0 ≤ dom_fhwm ∧ dom_fhwm ≤ 4 ∧
    cap_kind = 1 ∧ aFxAndInt rights 1 = 1 ∧ ((kind = 0 ∧ layer = 1 ∧ holder = 3) ∨ (kind = 1 ∧ layer = 1 ∧ (holder = 3 ∨ holder = 4)) ∨ (kind = 3 ∧ layer = 1 ∧ holder = 2) ∨ (kind = 4 ∧ layer = 3 ∧ holder = 0) ∨ (kind = 5 ∧ (layer = 0 ∨ layer = 2) ∧ holder = 0)) ∧ quarantined = 0 ∧
    frame_seq > last_seq ∧ 1 ≤ frame_bytes ∧ frame_bytes ≤ max_frame_bytes ∧ aFxAndInt cap_sinks 2 = 2 ∧ aFxAndInt dom_sinks_ceil 2 = 2 :=
  OsUiAccessSafety.U2_commit_sound cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_rights h_kind h_layer h_holder h_frame_seq h_last_seq h_frame_bytes h_max_frame_bytes h_cap_sinks h_dom_hwm h_dom_fhwm h_dom_sinks_ceil h_quarantined h_now_ms h_lease_exp hok

theorem Obl_U5_no_focus_steal (origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok : Int)
    (h_origin : inFix61 origin) (h_secure_mode : inFix61 secure_mode) (h_tgt_live : inFix61 tgt_live) (h_tgt_visible : inFix61 tgt_visible) (h_tgt_owner : inFix61 tgt_owner) (h_requester : inFix61 requester) (h_req_has_focus : inFix61 req_has_focus) (h_gesture_ok : inFix61 gesture_ok) (h_gesture_latest : inFix61 gesture_latest) (h_grant_ok : inFix61 grant_ok)
    (hok : os_ui_access_os_ui_focus_allowed_core_typed origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok = true) :
    0 ≤ origin ∧ origin ≤ 3 ∧ (secure_mode = 0 ∨ secure_mode = 1) ∧ (tgt_live = 0 ∨ tgt_live = 1) ∧ (tgt_visible = 0 ∨ tgt_visible = 1) ∧ (req_has_focus = 0 ∨ req_has_focus = 1) ∧ (gesture_ok = 0 ∨ gesture_ok = 1) ∧ (gesture_latest = 0 ∨ gesture_latest = 1) ∧ (grant_ok = 0 ∨ grant_ok = 1) ∧ 1 ≤ tgt_owner ∧ tgt_owner ≤ 4503599627370495 ∧ 0 ≤ requester ∧ requester ≤ 4503599627370495 ∧
    tgt_live = 1 ∧ tgt_visible = 1 ∧ (secure_mode = 1 → origin = 1) ∧
    (origin = 3 → requester ≥ 1 ∧ tgt_owner = requester ∧ req_has_focus = 1 ∧ gesture_ok = 1) ∧
    (origin = 2 → grant_ok = 1 ∧ gesture_latest = 1 ∧ requester ≥ 1 ∧ tgt_owner = requester) :=
  OsUiAccessSafety.U5_no_focus_steal origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok h_origin h_secure_mode h_tgt_live h_tgt_visible h_tgt_owner h_requester h_req_has_focus h_gesture_ok h_gesture_latest h_grant_ok hok

theorem Obl_U6_gesture_fresh_bound (tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed : Int)
    (h_tok_boot : inFix61 tok_boot) (h_live_boot : inFix61 live_boot) (h_tok_dom : inFix61 tok_dom) (h_caller_dom : inFix61 caller_dom) (h_tok_gen : inFix61 tok_gen) (h_caller_gen : inFix61 caller_gen) (h_tok_fep : inFix61 tok_fep) (h_live_fep : inFix61 live_fep) (h_tok_dep : inFix61 tok_dep) (h_live_dep : inFix61 live_dep) (h_tok_ms : inFix61 tok_ms) (h_now_ms : inFix61 now_ms) (h_ttl_ms : inFix61 ttl_ms) (h_consumed : inFix61 consumed)
    (hok : os_ui_access_os_ui_gesture_ok_core_typed tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed = true) :
    1 ≤ tok_boot ∧ tok_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ tok_dom ∧ tok_dom ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ tok_gen ∧ tok_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ tok_fep ∧ tok_fep ≤ 4503599627370495 ∧ 1 ≤ live_fep ∧ live_fep ≤ 4503599627370495 ∧ 1 ≤ tok_dep ∧ tok_dep ≤ 4503599627370495 ∧ 1 ≤ live_dep ∧ live_dep ≤ 4503599627370495 ∧
    0 ≤ tok_ms ∧ tok_ms ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 1 ≤ ttl_ms ∧ ttl_ms ≤ 5000 ∧ (consumed = 0 ∨ consumed = 1) ∧
    tok_boot = live_boot ∧ tok_dom = caller_dom ∧ tok_gen = caller_gen ∧ tok_fep = live_fep ∧ tok_dep = live_dep ∧
    consumed = 0 ∧ 0 ≤ now_ms - tok_ms ∧ now_ms - tok_ms ≤ ttl_ms ∧ ttl_ms ≤ 5000 :=
  OsUiAccessSafety.U6_gesture_fresh_bound tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed h_tok_boot h_live_boot h_tok_dom h_caller_dom h_tok_gen h_caller_gen h_tok_fep h_live_fep h_tok_dep h_live_dep h_tok_ms h_now_ms h_ttl_ms h_consumed hok

theorem Obl_U7_activation_after_enable (presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth : Int)
    (h_presented : inFix61 presented) (h_presented_us : inFix61 presented_us) (h_presented_input_seq : inFix61 presented_input_seq) (h_delay_us : inFix61 delay_us) (h_geom_ep : inFix61 geom_ep) (h_live_geom_ep : inFix61 live_geom_ep) (h_content_ep : inFix61 content_ep) (h_live_content_ep : inFix61 live_content_ep) (h_visible : inFix61 visible) (h_evidence_ok : inFix61 evidence_ok) (h_ev_kind : inFix61 ev_kind) (h_ev_us : inFix61 ev_us) (h_ev_seq : inFix61 ev_seq) (h_ev_lag_us : inFix61 ev_lag_us) (h_press_us : inFix61 press_us) (h_press_seq : inFix61 press_seq) (h_entered_us : inFix61 entered_us) (h_entered_seq : inFix61 entered_seq) (h_same_target : inFix61 same_target) (h_quiet_ok : inFix61 quiet_ok) (h_need_auth_dev : inFix61 need_auth_dev) (h_ev_dev_auth : inFix61 ev_dev_auth)
    (hok : os_ui_access_os_ui_activation_ok_core_typed presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth = true) :
    (ev_kind = 3 ∨ ev_kind = 6) ∧ presented = 1 ∧ visible = 1 ∧ evidence_ok = 1 ∧ quiet_ok = 1 ∧
    geom_ep = live_geom_ep ∧ content_ep = live_content_ep ∧ delay_us ≥ 400000 ∧ delay_us ≤ 2000000 ∧ ev_lag_us ≤ 100000 ∧
    ev_seq > presented_input_seq ∧ ev_us ≥ presented_us + delay_us ∧ 0 ≤ presented_us ∧ presented_us ≤ 4503599623370495 ∧
    (ev_kind = 3 → presented_us + delay_us ≤ entered_us ∧ entered_us ≤ press_us ∧ press_us ≤ ev_us ∧ ev_us ≤ press_us + 2000000 ∧
      presented_input_seq < entered_seq ∧ entered_seq ≤ press_seq ∧ press_seq < ev_seq ∧ same_target = 1) ∧
    (need_auth_dev = 1 → ev_kind = 6 ∧ ev_dev_auth = 1) :=
  OsUiAccessSafety.U7_activation_after_enable presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth h_presented h_presented_us h_presented_input_seq h_delay_us h_geom_ep h_live_geom_ep h_content_ep h_live_content_ep h_visible h_evidence_ok h_ev_kind h_ev_us h_ev_seq h_ev_lag_us h_press_us h_press_seq h_entered_us h_entered_seq h_same_target h_quiet_ok h_need_auth_dev h_ev_dev_auth hok

theorem Obl_U8_consent_admission (req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined : Int)
    (h_req_class : inFix61 req_class) (h_req_live : inFix61 req_live) (h_req_holder : inFix61 req_holder) (h_req_untrusted : inFix61 req_untrusted) (h_req_focused : inFix61 req_focused) (h_gesture_ok : inFix61 gesture_ok) (h_kind : inFix61 kind) (h_consent_mask : inFix61 consent_mask) (h_owner_role_ok : inFix61 owner_role_ok) (h_pending : inFix61 pending) (h_global_recent : inFix61 global_recent) (h_global_max : inFix61 global_max) (h_cooldown_until : inFix61 cooldown_until) (h_now_ms : inFix61 now_ms) (h_framed_ro : inFix61 framed_ro) (h_page_visible : inFix61 page_visible) (h_quarantined : inFix61 quarantined)
    (hok : os_ui_access_os_ui_consent_admit_core_typed req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined = true) :
    (req_class = 0 ∨ req_class = 1) ∧ 0 ≤ req_holder ∧ req_holder ≤ 4 ∧ (kind = 1 ∨ kind = 2 ∨ kind = 4 ∨ kind = 8 ∨ kind = 16) ∧ 0 ≤ consent_mask ∧ consent_mask ≤ 31 ∧
    0 ≤ global_recent ∧ global_recent ≤ 4503599627370495 ∧ 1 ≤ global_max ∧ global_max ≤ 60 ∧ 0 ≤ cooldown_until ∧ cooldown_until ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧
    (req_live = 0 ∨ req_live = 1) ∧ (req_untrusted = 0 ∨ req_untrusted = 1) ∧ (req_focused = 0 ∨ req_focused = 1) ∧ (gesture_ok = 0 ∨ gesture_ok = 1) ∧ (owner_role_ok = 0 ∨ owner_role_ok = 1) ∧ (pending = 0 ∨ pending = 1) ∧ (framed_ro = 0 ∨ framed_ro = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (quarantined = 0 ∨ quarantined = 1) ∧
    owner_role_ok = 1 ∧ pending = 0 ∧ framed_ro = 0 ∧ page_visible = 1 ∧ quarantined = 0 ∧
    (req_class = 0 → req_live = 1 ∧ req_holder = 3 ∧ req_untrusted = 0 ∧ req_focused = 1 ∧ gesture_ok = 1 ∧
      (kind = 1 ∨ kind = 2 ∨ kind = 4) ∧ aFxAndInt consent_mask kind = kind ∧ global_recent < global_max ∧ now_ms ≥ cooldown_until) ∧
    (req_class = 1 → (kind = 8 ∨ kind = 16)) :=
  OsUiAccessSafety.U8_consent_admission req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined h_req_class h_req_live h_req_holder h_req_untrusted h_req_focused h_gesture_ok h_kind h_consent_mask h_owner_role_ok h_pending h_global_recent h_global_max h_cooldown_until h_now_ms h_framed_ro h_page_visible h_quarantined hok

theorem Obl_U10_indicator_before_data (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_rights : inFix61 rights) (h_sess_state : inFix61 sess_state) (h_latest_ind : inFix61 latest_ind) (h_ind_seq : inFix61 ind_seq) (h_presented_frame_seq : inFix61 presented_frame_seq) (h_ind_ep : inFix61 ind_ep) (h_sess_ep : inFix61 sess_ep) (h_last_present_ms : inFix61 last_present_ms) (h_now_ms : inFix61 now_ms) (h_stall_ms : inFix61 stall_ms) (h_win_shown : inFix61 win_shown) (h_page_visible : inFix61 page_visible) (h_evidence_ok : inFix61 evidence_ok) (h_permit_ok : inFix61 permit_ok) (h_items_left : inFix61 items_left) (h_quarantined : inFix61 quarantined) (h_lease_exp : inFix61 lease_exp)
    (hok : os_ui_access_os_ui_media_deliver_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp = true) :
    cap_active = 1 ∧ tgt_dead = 0 ∧ anc_alive = 1 ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ cap_boot = live_boot ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ cap_owner = caller_dom ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ cap_gen = caller_gen ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ cap_tgt_ep = live_tgt_ep ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ cap_slot_ep = live_slot_ep ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧ (lease_exp = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ lease_exp)) ∧
    0 ≤ cap_kind ∧ cap_kind ≤ 5 ∧ 0 ≤ rights ∧ rights ≤ 3 ∧ (permit_ok = 0 ∨ permit_ok = 1) ∧ 0 ≤ items_left ∧ items_left ≤ 4503599627370495 ∧
    ((cap_kind = 3 ∧ aFxAndInt rights 2 = 2) ∨ (cap_kind = 4 ∧ aFxAndInt rights 1 = 1)) ∧
    sess_state = 2 ∧ latest_ind = 1 ∧ 1 ≤ ind_seq ∧ ind_seq ≤ presented_frame_seq ∧ ind_ep = sess_ep ∧
    0 ≤ now_ms - last_present_ms ∧ now_ms - last_present_ms ≤ stall_ms ∧ stall_ms ≤ 1000 ∧ 100 ≤ stall_ms ∧
    win_shown = 1 ∧ page_visible = 1 ∧ evidence_ok = 1 ∧ quarantined = 0 ∧
    permit_ok = 1 ∧ items_left ≥ 1 :=
  OsUiAccessSafety.U10_indicator_before_data cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_rights h_sess_state h_latest_ind h_ind_seq h_presented_frame_seq h_ind_ep h_sess_ep h_last_present_ms h_now_ms h_stall_ms h_win_shown h_page_visible h_evidence_ok h_permit_ok h_items_left h_quarantined h_lease_exp hok

theorem Obl_U11_power_follows_indicator (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_sess_state : inFix61 sess_state) (h_latest_ind : inFix61 latest_ind) (h_ind_seq : inFix61 ind_seq) (h_presented_frame_seq : inFix61 presented_frame_seq) (h_ind_ep : inFix61 ind_ep) (h_sess_ep : inFix61 sess_ep) (h_last_present_ms : inFix61 last_present_ms) (h_now_ms : inFix61 now_ms) (h_stall_ms : inFix61 stall_ms) (h_win_shown : inFix61 win_shown) (h_page_visible : inFix61 page_visible) (h_evidence_ok : inFix61 evidence_ok) (h_quarantined : inFix61 quarantined) (h_lease_exp : inFix61 lease_exp)
    (hok : os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp = true) :
    cap_active = 1 ∧ tgt_dead = 0 ∧ anc_alive = 1 ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ cap_boot = live_boot ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ cap_owner = caller_dom ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ cap_gen = caller_gen ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ cap_tgt_ep = live_tgt_ep ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ cap_slot_ep = live_slot_ep ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧ (lease_exp = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ lease_exp)) ∧
    (cap_kind = 3 ∨ cap_kind = 4) ∧
    sess_state = 2 ∧ latest_ind = 1 ∧ 1 ≤ ind_seq ∧ ind_seq ≤ presented_frame_seq ∧ ind_ep = sess_ep ∧
    0 ≤ now_ms - last_present_ms ∧ now_ms - last_present_ms ≤ stall_ms ∧ stall_ms ≤ 1000 ∧ 100 ≤ stall_ms ∧
    win_shown = 1 ∧ page_visible = 1 ∧ evidence_ok = 1 ∧ quarantined = 0 :=
  OsUiAccessSafety.U11_power_follows_indicator cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_sess_state h_latest_ind h_ind_seq h_presented_frame_seq h_ind_ep h_sess_ep h_last_present_ms h_now_ms h_stall_ms h_win_shown h_page_visible h_evidence_ok h_quarantined h_lease_exp hok

theorem Obl_U13_derive_monotonic_confined (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_p_cap_kind : inFix61 p_cap_kind) (h_p_kind : inFix61 p_kind) (h_p_rights : inFix61 p_rights) (h_p_in_mask : inFix61 p_in_mask) (h_p_depth : inFix61 p_depth) (h_p_flags : inFix61 p_flags) (h_p_lease : inFix61 p_lease) (h_c_rights : inFix61 c_rights) (h_c_in_mask : inFix61 c_in_mask) (h_c_depth : inFix61 c_depth) (h_c_flags : inFix61 c_flags) (h_c_lease : inFix61 c_lease) (h_tgt_holder : inFix61 tgt_holder) (h_tgt_untrusted : inFix61 tgt_untrusted) (h_tgt_live : inFix61 tgt_live) (h_tgt_allowed : inFix61 tgt_allowed) (h_dom_slots : inFix61 dom_slots) (h_now_ms : inFix61 now_ms) (h_quarantined : inFix61 quarantined)
    (hok : os_ui_access_os_ui_derive_sub_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined = true) :
    cap_active = 1 ∧ tgt_dead = 0 ∧ anc_alive = 1 ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ cap_boot = live_boot ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ cap_owner = caller_dom ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ cap_gen = caller_gen ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ cap_tgt_ep = live_tgt_ep ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ cap_slot_ep = live_slot_ep ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ p_lease ∧ p_lease ≤ 4503599627370495 ∧ (p_lease = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ p_lease)) ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ c_lease ∧ c_lease ≤ 4503599627370495 ∧ (c_lease = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ c_lease)) ∧
    p_cap_kind = 1 ∧ (p_kind = 0 ∨ p_kind = 1) ∧ aFxAndInt p_rights 2 = 2 ∧ p_flags = 0 ∧
    aFxAndInt c_rights p_rights = c_rights ∧ aFxAndInt c_in_mask p_in_mask = c_in_mask ∧ (p_lease = 0 ∨ (1 ≤ c_lease ∧ c_lease ≤ p_lease)) ∧
    c_depth = p_depth + 1 ∧ c_depth ≤ 2 ∧ tgt_live = 1 ∧ tgt_allowed = 1 ∧ dom_slots < 128 ∧ quarantined = 0 ∧
    0 ≤ p_rights ∧ p_rights ≤ 15 ∧ 0 ≤ c_rights ∧ c_rights ≤ 15 ∧ 0 ≤ p_in_mask ∧ p_in_mask ≤ 31 ∧ 0 ≤ c_in_mask ∧ c_in_mask ≤ 31 ∧ 0 ≤ c_flags ∧ c_flags ≤ 7 ∧ 0 ≤ tgt_holder ∧ tgt_holder ≤ 4 ∧
    (tgt_holder = 3 ∨ tgt_holder = 4) ∧ (tgt_untrusted = 1 ↔ tgt_holder = 4) ∧ aFxAndInt c_flags 3 = 0 ∧
    (tgt_untrusted = 1 → tgt_holder = 4 ∧ aFxAndInt c_rights 14 = 0 ∧ c_in_mask = 0 ∧ aFxAndInt c_flags 4 = 4) ∧
    (tgt_untrusted ≠ 1 → c_flags = 0) :=
  OsUiAccessSafety.U13_derive_monotonic_confined cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_p_cap_kind h_p_kind h_p_rights h_p_in_mask h_p_depth h_p_flags h_p_lease h_c_rights h_c_in_mask h_c_depth h_c_flags h_c_lease h_tgt_holder h_tgt_untrusted h_tgt_live h_tgt_allowed h_dom_slots h_now_ms h_quarantined hok

theorem Obl_U16_system_decision (kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined : Int)
    (h_kind : inFix61 kind) (h_state : inFix61 state) (h_source_ok : inFix61 source_ok) (h_args_match : inFix61 args_match) (h_presented_match : inFix61 presented_match) (h_target_ok : inFix61 target_ok) (h_consumer_ok : inFix61 consumer_ok) (h_now_ms : inFix61 now_ms) (h_deadline_ms : inFix61 deadline_ms) (h_framed_ro : inFix61 framed_ro) (h_page_visible : inFix61 page_visible) (h_quarantined : inFix61 quarantined)
    (hok : os_ui_access_os_ui_sys_decide_ok_core_typed kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined = true) :
    (kind = 8 ∨ kind = 16) ∧ 0 ≤ state ∧ state ≤ 4 ∧ (source_ok = 0 ∨ source_ok = 1) ∧ (args_match = 0 ∨ args_match = 1) ∧ (presented_match = 0 ∨ presented_match = 1) ∧ (target_ok = 0 ∨ target_ok = 1) ∧ (consumer_ok = 0 ∨ consumer_ok = 1) ∧ (framed_ro = 0 ∨ framed_ro = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (quarantined = 0 ∨ quarantined = 1) ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ deadline_ms ∧ deadline_ms ≤ 4503599627370495 ∧
    state = 3 ∧ source_ok = 1 ∧ args_match = 1 ∧ presented_match = 1 ∧ target_ok = 1 ∧ consumer_ok = 1 ∧
    now_ms ≤ deadline_ms ∧ framed_ro = 0 ∧ page_visible = 1 ∧ quarantined = 0 :=
  OsUiAccessSafety.U16_system_decision kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined h_kind h_state h_source_ok h_args_match h_presented_match h_target_ok h_consumer_ok h_now_ms h_deadline_ms h_framed_ro h_page_visible h_quarantined hok

theorem Obl_U3_pointer_route (dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb : Int)
    (h_dev_auth : inFix61 dev_auth) (h_in_strip : inFix61 in_strip) (h_secure_mode : inFix61 secure_mode) (h_in_decor : inFix61 in_decor) (h_grab_match : inFix61 grab_match) (h_grab_live : inFix61 grab_live) (h_hit_found : inFix61 hit_found) (h_hit_input_ok : inFix61 hit_input_ok) (h_hit_stable : inFix61 hit_stable) (h_hit_is_tcb : inFix61 hit_is_tcb)
    (v_dev_auth : dev_auth = 0 ∨ dev_auth = 1) (v_in_strip : in_strip = 0 ∨ in_strip = 1) (v_secure_mode : secure_mode = 0 ∨ secure_mode = 1) (v_in_decor : in_decor = 0 ∨ in_decor = 1) (v_grab_match : grab_match = 0 ∨ grab_match = 1) (v_grab_live : grab_live = 0 ∨ grab_live = 1) (v_hit_found : hit_found = 0 ∨ hit_found = 1) (v_hit_input_ok : hit_input_ok = 0 ∨ hit_input_ok = 1) (v_hit_stable : hit_stable = 0 ∨ hit_stable = 1) (v_hit_is_tcb : hit_is_tcb = 0 ∨ hit_is_tcb = 1) :
    (dev_auth = 0 → os_ui_access_os_ui_ptr_route_core_typed dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb = 0) ∧
    (dev_auth = 1 → in_strip = 1 → os_ui_access_os_ui_ptr_route_core_typed dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb = 1) ∧
    (dev_auth = 1 → secure_mode = 1 → os_ui_access_os_ui_ptr_route_core_typed dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb = 1) ∧
    (os_ui_access_os_ui_ptr_route_core_typed dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb = 2 → dev_auth = 1 ∧ in_strip = 0 ∧ secure_mode = 0 ∧
      ((grab_match = 1 ∧ grab_live = 1) ∨
       (grab_match = 0 ∧ in_decor = 0 ∧ hit_found = 1 ∧ hit_is_tcb = 0 ∧ hit_input_ok = 1 ∧ hit_stable = 1))) :=
  OsUiAccessSafety.U3_pointer_route dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb h_dev_auth h_in_strip h_secure_mode h_in_decor h_grab_match h_grab_live h_hit_found h_hit_input_ok h_hit_stable h_hit_is_tcb v_dev_auth v_in_strip v_secure_mode v_in_decor v_grab_match v_grab_live v_hit_found v_hit_input_ok v_hit_stable v_hit_is_tcb

theorem Obl_U4_key_route (dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us : Int)
    (h_dev_auth : inFix61 dev_auth) (h_lock_bootstrap : inFix61 lock_bootstrap) (h_is_sak : inFix61 is_sak) (h_secure_mode : inFix61 secure_mode) (h_focus_live : inFix61 focus_live) (h_focus_key_ok : inFix61 focus_key_ok) (h_focus_shown : inFix61 focus_shown) (h_label_ok : inFix61 label_ok) (h_ev_lag_us : inFix61 ev_lag_us)
    (v_dev_auth : dev_auth = 0 ∨ dev_auth = 1) (v_lock_bootstrap : lock_bootstrap = 0 ∨ lock_bootstrap = 1) (v_is_sak : is_sak = 0 ∨ is_sak = 1) (v_secure_mode : secure_mode = 0 ∨ secure_mode = 1) (v_focus_live : focus_live = 0 ∨ focus_live = 1) (v_focus_key_ok : focus_key_ok = 0 ∨ focus_key_ok = 1) (v_focus_shown : focus_shown = 0 ∨ focus_shown = 1) (v_label_ok : label_ok = 0 ∨ label_ok = 1) (v_ev_lag_us : 0 ≤ ev_lag_us ∧ ev_lag_us ≤ 4503599627370495) :
    (dev_auth = 0 → os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us ≠ 2) ∧
    (dev_auth = 0 → os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us = 1 → lock_bootstrap = 1 ∧ secure_mode = 1 ∧ is_sak = 0) ∧
    (dev_auth = 1 → is_sak = 1 → os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us = 1) ∧
    (dev_auth = 1 → secure_mode = 1 → os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us = 1) ∧
    (os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us = 2 → dev_auth = 1 ∧ is_sak = 0 ∧ secure_mode = 0 ∧ focus_live = 1 ∧ focus_key_ok = 1 ∧
      focus_shown = 1 ∧ label_ok = 1 ∧ ev_lag_us ≤ 100000) :=
  OsUiAccessSafety.U4_key_route dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us h_dev_auth h_lock_bootstrap h_is_sak h_secure_mode h_focus_live h_focus_key_ok h_focus_shown h_label_ok h_ev_lag_us v_dev_auth v_lock_bootstrap v_is_sak v_secure_mode v_focus_live v_focus_key_ok v_focus_shown v_label_ok v_ev_lag_us

theorem Obl_U9_completion_bound (caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined : Int)
    (h_caller_dom : inFix61 caller_dom) (h_owner_dom : inFix61 owner_dom) (h_req_dom : inFix61 req_dom) (h_kind : inFix61 kind) (h_state : inFix61 state) (h_decision : inFix61 decision) (h_req_live : inFix61 req_live) (h_req_gen : inFix61 req_gen) (h_live_req_gen : inFix61 live_req_gen) (h_req_boot : inFix61 req_boot) (h_live_boot : inFix61 live_boot) (h_owner_gen : inFix61 owner_gen) (h_live_owner_gen : inFix61 live_owner_gen) (h_req_win_live : inFix61 req_win_live) (h_obj_id : inFix61 obj_id) (h_bound_match : inFix61 bound_match) (h_eligible : inFix61 eligible) (h_now_ms : inFix61 now_ms) (h_deadline_ms : inFix61 deadline_ms) (h_confirm_ms : inFix61 confirm_ms) (h_owner_limit_ms : inFix61 owner_limit_ms) (h_page_visible : inFix61 page_visible) (h_framed_ro : inFix61 framed_ro) (h_quarantined : inFix61 quarantined) :
    (os_ui_access_os_ui_consent_complete_ok_core_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined ≠ 0 → caller_dom = owner_dom ∧ caller_dom ≠ req_dom ∧ 1 ≤ state ∧ state ≤ 3) ∧
    (os_ui_access_os_ui_consent_complete_ok_core_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined = 1 → decision = 1 ∧ state = 3 ∧ req_live = 1 ∧ req_gen = live_req_gen ∧ req_boot = live_boot ∧
      owner_gen = live_owner_gen ∧ req_win_live = 1 ∧ now_ms ≤ deadline_ms ∧ confirm_ms ≤ now_ms ∧
      now_ms ≤ confirm_ms + owner_limit_ms ∧ page_visible = 1 ∧ framed_ro = 0 ∧ quarantined = 0 ∧
      (kind = 1 → obj_id ≥ 1 ∧ bound_match = 1 ∧ eligible = 1) ∧ (kind ≠ 1 → obj_id = 0)) :=
  OsUiAccessSafety.U9_completion_bound caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined h_caller_dom h_owner_dom h_req_dom h_kind h_state h_decision h_req_live h_req_gen h_live_req_gen h_req_boot h_live_boot h_owner_gen h_live_owner_gen h_req_win_live h_obj_id h_bound_match h_eligible h_now_ms h_deadline_ms h_confirm_ms h_owner_limit_ms h_page_visible h_framed_ro h_quarantined

theorem Obl_U12_indicator_linger (sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms : Int)
    (h_sensor_state : inFix61 sensor_state) (h_sess_state : inFix61 sess_state) (h_now_ms : inFix61 now_ms) (h_last_capture_ms : inFix61 last_capture_ms) (h_off_ack_ms : inFix61 off_ack_ms) (h_linger_ms : inFix61 linger_ms) :
    (sensor_state ≠ 0 → os_ui_access_os_ui_indicator_on_core_typed sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms = true) ∧
    (sess_state = 1 ∨ sess_state = 2 → os_ui_access_os_ui_indicator_on_core_typed sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms = true) ∧
    (now_ms < (if last_capture_ms ≥ off_ack_ms then last_capture_ms else off_ack_ms) + linger_ms → os_ui_access_os_ui_indicator_on_core_typed sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms = true) ∧
    (¬(0 ≤ sensor_state ∧ sensor_state ≤ 3 ∧ 0 ≤ sess_state ∧ sess_state ≤ 3 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧
      0 ≤ last_capture_ms ∧ last_capture_ms ≤ 4503599627370495 ∧ 0 ≤ off_ack_ms ∧ off_ack_ms ≤ 4503599627370495 ∧
      last_capture_ms ≤ now_ms ∧ off_ack_ms ≤ now_ms ∧ now_ms ≤ 4503599627340495 ∧ 3000 ≤ linger_ms ∧ linger_ms ≤ 30000) → os_ui_access_os_ui_indicator_on_core_typed sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms = true) ∧
    (os_ui_access_os_ui_indicator_on_core_typed sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms = false → sensor_state = 0 ∧ (sess_state = 0 ∨ sess_state = 3) ∧ linger_ms ≥ 3000 ∧
      now_ms ≥ (if last_capture_ms ≥ off_ack_ms then last_capture_ms else off_ack_ms) + linger_ms) :=
  OsUiAccessSafety.U12_indicator_linger sensor_state sess_state now_ms last_capture_ms off_ack_ms linger_ms h_sensor_state h_sess_state h_now_ms h_last_capture_ms h_off_ack_ms h_linger_ms

theorem Obl_U2b_commit_implies_alienfs_egress (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_rights : inFix61 rights) (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder : inFix61 holder) (h_frame_seq : inFix61 frame_seq) (h_last_seq : inFix61 last_seq) (h_frame_bytes : inFix61 frame_bytes) (h_max_frame_bytes : inFix61 max_frame_bytes) (h_cap_sinks : inFix61 cap_sinks) (h_dom_hwm : inFix61 dom_hwm) (h_dom_fhwm : inFix61 dom_fhwm) (h_dom_sinks_ceil : inFix61 dom_sinks_ceil) (h_quarantined : inFix61 quarantined) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp)
    (hok : os_ui_access_os_ui_commit_allowed_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp = true) :
    os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm dom_sinks_ceil 2 now_ms lease_exp = true :=
  OsUiAccessSafety.U2b_commit_implies_alienfs_egress cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_rights h_kind h_layer h_holder h_frame_seq h_last_seq h_frame_bytes h_max_frame_bytes h_cap_sinks h_dom_hwm h_dom_fhwm h_dom_sinks_ceil h_quarantined h_now_ms h_lease_exp hok

theorem Obl_U15_r6_deny (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_rights : inFix61 rights) (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder : inFix61 holder) (h_frame_seq : inFix61 frame_seq) (h_last_seq : inFix61 last_seq) (h_frame_bytes : inFix61 frame_bytes) (h_max_frame_bytes : inFix61 max_frame_bytes) (h_cap_sinks : inFix61 cap_sinks) (h_dom_hwm : inFix61 dom_hwm) (h_dom_fhwm : inFix61 dom_fhwm) (h_dom_sinks_ceil : inFix61 dom_sinks_ceil) (h_quarantined : inFix61 quarantined) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp)
    (hbad : ¬((cap_active = 0 ∨ cap_active = 1) ∧ (tgt_dead = 0 ∨ tgt_dead = 1) ∧ (anc_alive = 0 ∨ anc_alive = 1) ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ live_tgt_ep ∧ live_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ 1 ≤ live_slot_ep ∧ live_slot_ep ≤ 4503599627370495 ∧
    0 ≤ cap_kind ∧ cap_kind ≤ 5 ∧ 0 ≤ rights ∧ rights ≤ 15 ∧ 0 ≤ kind ∧ kind ≤ 5 ∧ 0 ≤ layer ∧ layer ≤ 4 ∧ 0 ≤ holder ∧ holder ≤ 4 ∧
    1 ≤ frame_seq ∧ frame_seq ≤ 4503599627370495 ∧ 0 ≤ last_seq ∧ last_seq ≤ 4503599627370495 ∧ 0 ≤ frame_bytes ∧ frame_bytes ≤ 4503599627370495 ∧ 1 ≤ max_frame_bytes ∧ max_frame_bytes ≤ 33177600 ∧
    0 ≤ cap_sinks ∧ cap_sinks ≤ 63 ∧ 0 ≤ dom_hwm ∧ dom_hwm ≤ 4 ∧ 0 ≤ dom_fhwm ∧ dom_fhwm ≤ 4 ∧ 0 ≤ dom_sinks_ceil ∧ dom_sinks_ceil ≤ 63 ∧
    (quarantined = 0 ∨ quarantined = 1) ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495)) :
    os_ui_access_os_ui_commit_allowed_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp = false :=
  OsUiAccessSafety.U15_r6_deny cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_rights h_kind h_layer h_holder h_frame_seq h_last_seq h_frame_bytes h_max_frame_bytes h_cap_sinks h_dom_hwm h_dom_fhwm h_dom_sinks_ceil h_quarantined h_now_ms h_lease_exp hbad

theorem Obl_U15_r9_deny (origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok : Int)
    (h_origin : inFix61 origin) (h_secure_mode : inFix61 secure_mode) (h_tgt_live : inFix61 tgt_live) (h_tgt_visible : inFix61 tgt_visible) (h_tgt_owner : inFix61 tgt_owner) (h_requester : inFix61 requester) (h_req_has_focus : inFix61 req_has_focus) (h_gesture_ok : inFix61 gesture_ok) (h_gesture_latest : inFix61 gesture_latest) (h_grant_ok : inFix61 grant_ok)
    (hbad : ¬(0 ≤ origin ∧ origin ≤ 3 ∧ (secure_mode = 0 ∨ secure_mode = 1) ∧ (tgt_live = 0 ∨ tgt_live = 1) ∧ (tgt_visible = 0 ∨ tgt_visible = 1) ∧ (req_has_focus = 0 ∨ req_has_focus = 1) ∧ (gesture_ok = 0 ∨ gesture_ok = 1) ∧ (gesture_latest = 0 ∨ gesture_latest = 1) ∧ (grant_ok = 0 ∨ grant_ok = 1) ∧ 1 ≤ tgt_owner ∧ tgt_owner ≤ 4503599627370495 ∧ 0 ≤ requester ∧ requester ≤ 4503599627370495)) :
    os_ui_access_os_ui_focus_allowed_core_typed origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok = false :=
  OsUiAccessSafety.U15_r9_deny origin secure_mode tgt_live tgt_visible tgt_owner requester req_has_focus gesture_ok gesture_latest grant_ok h_origin h_secure_mode h_tgt_live h_tgt_visible h_tgt_owner h_requester h_req_has_focus h_gesture_ok h_gesture_latest h_grant_ok hbad

theorem Obl_U15_r10_deny (tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed : Int)
    (h_tok_boot : inFix61 tok_boot) (h_live_boot : inFix61 live_boot) (h_tok_dom : inFix61 tok_dom) (h_caller_dom : inFix61 caller_dom) (h_tok_gen : inFix61 tok_gen) (h_caller_gen : inFix61 caller_gen) (h_tok_fep : inFix61 tok_fep) (h_live_fep : inFix61 live_fep) (h_tok_dep : inFix61 tok_dep) (h_live_dep : inFix61 live_dep) (h_tok_ms : inFix61 tok_ms) (h_now_ms : inFix61 now_ms) (h_ttl_ms : inFix61 ttl_ms) (h_consumed : inFix61 consumed)
    (hbad : ¬(1 ≤ tok_boot ∧ tok_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ tok_dom ∧ tok_dom ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ tok_gen ∧ tok_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ tok_fep ∧ tok_fep ≤ 4503599627370495 ∧ 1 ≤ live_fep ∧ live_fep ≤ 4503599627370495 ∧ 1 ≤ tok_dep ∧ tok_dep ≤ 4503599627370495 ∧ 1 ≤ live_dep ∧ live_dep ≤ 4503599627370495 ∧
    0 ≤ tok_ms ∧ tok_ms ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 1 ≤ ttl_ms ∧ ttl_ms ≤ 5000 ∧ (consumed = 0 ∨ consumed = 1))) :
    os_ui_access_os_ui_gesture_ok_core_typed tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed = false :=
  OsUiAccessSafety.U15_r10_deny tok_boot live_boot tok_dom caller_dom tok_gen caller_gen tok_fep live_fep tok_dep live_dep tok_ms now_ms ttl_ms consumed h_tok_boot h_live_boot h_tok_dom h_caller_dom h_tok_gen h_caller_gen h_tok_fep h_live_fep h_tok_dep h_live_dep h_tok_ms h_now_ms h_ttl_ms h_consumed hbad

theorem Obl_U15_r12_deny (req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined : Int)
    (h_req_class : inFix61 req_class) (h_req_live : inFix61 req_live) (h_req_holder : inFix61 req_holder) (h_req_untrusted : inFix61 req_untrusted) (h_req_focused : inFix61 req_focused) (h_gesture_ok : inFix61 gesture_ok) (h_kind : inFix61 kind) (h_consent_mask : inFix61 consent_mask) (h_owner_role_ok : inFix61 owner_role_ok) (h_pending : inFix61 pending) (h_global_recent : inFix61 global_recent) (h_global_max : inFix61 global_max) (h_cooldown_until : inFix61 cooldown_until) (h_now_ms : inFix61 now_ms) (h_framed_ro : inFix61 framed_ro) (h_page_visible : inFix61 page_visible) (h_quarantined : inFix61 quarantined)
    (hbad : ¬((req_class = 0 ∨ req_class = 1) ∧ 0 ≤ req_holder ∧ req_holder ≤ 4 ∧ (kind = 1 ∨ kind = 2 ∨ kind = 4 ∨ kind = 8 ∨ kind = 16) ∧ 0 ≤ consent_mask ∧ consent_mask ≤ 31 ∧
    0 ≤ global_recent ∧ global_recent ≤ 4503599627370495 ∧ 1 ≤ global_max ∧ global_max ≤ 60 ∧ 0 ≤ cooldown_until ∧ cooldown_until ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧
    (req_live = 0 ∨ req_live = 1) ∧ (req_untrusted = 0 ∨ req_untrusted = 1) ∧ (req_focused = 0 ∨ req_focused = 1) ∧ (gesture_ok = 0 ∨ gesture_ok = 1) ∧ (owner_role_ok = 0 ∨ owner_role_ok = 1) ∧ (pending = 0 ∨ pending = 1) ∧ (framed_ro = 0 ∨ framed_ro = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (quarantined = 0 ∨ quarantined = 1))) :
    os_ui_access_os_ui_consent_admit_core_typed req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined = false :=
  OsUiAccessSafety.U15_r12_deny req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined h_req_class h_req_live h_req_holder h_req_untrusted h_req_focused h_gesture_ok h_kind h_consent_mask h_owner_role_ok h_pending h_global_recent h_global_max h_cooldown_until h_now_ms h_framed_ro h_page_visible h_quarantined hbad

theorem Obl_U15_r14_deny (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_rights : inFix61 rights) (h_sess_state : inFix61 sess_state) (h_latest_ind : inFix61 latest_ind) (h_ind_seq : inFix61 ind_seq) (h_presented_frame_seq : inFix61 presented_frame_seq) (h_ind_ep : inFix61 ind_ep) (h_sess_ep : inFix61 sess_ep) (h_last_present_ms : inFix61 last_present_ms) (h_now_ms : inFix61 now_ms) (h_stall_ms : inFix61 stall_ms) (h_win_shown : inFix61 win_shown) (h_page_visible : inFix61 page_visible) (h_evidence_ok : inFix61 evidence_ok) (h_permit_ok : inFix61 permit_ok) (h_items_left : inFix61 items_left) (h_quarantined : inFix61 quarantined) (h_lease_exp : inFix61 lease_exp)
    (hbad : ¬((cap_active = 0 ∨ cap_active = 1) ∧ (tgt_dead = 0 ∨ tgt_dead = 1) ∧ (anc_alive = 0 ∨ anc_alive = 1) ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ live_tgt_ep ∧ live_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ 1 ≤ live_slot_ep ∧ live_slot_ep ≤ 4503599627370495 ∧
    0 ≤ cap_kind ∧ cap_kind ≤ 5 ∧ 0 ≤ rights ∧ rights ≤ 3 ∧ (permit_ok = 0 ∨ permit_ok = 1) ∧ 0 ≤ items_left ∧ items_left ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧
    0 ≤ sess_state ∧ sess_state ≤ 3 ∧ (latest_ind = 0 ∨ latest_ind = 1) ∧ 0 ≤ ind_seq ∧ ind_seq ≤ 4503599627370495 ∧ 0 ≤ presented_frame_seq ∧ presented_frame_seq ≤ 4503599627370495 ∧ 1 ≤ ind_ep ∧ ind_ep ≤ 4503599627370495 ∧ 1 ≤ sess_ep ∧ sess_ep ≤ 4503599627370495 ∧
    0 ≤ last_present_ms ∧ last_present_ms ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 100 ≤ stall_ms ∧ stall_ms ≤ 1000 ∧ (win_shown = 0 ∨ win_shown = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (evidence_ok = 0 ∨ evidence_ok = 1) ∧ (quarantined = 0 ∨ quarantined = 1))) :
    os_ui_access_os_ui_media_deliver_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp = false :=
  OsUiAccessSafety.U15_r14_deny cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_rights h_sess_state h_latest_ind h_ind_seq h_presented_frame_seq h_ind_ep h_sess_ep h_last_present_ms h_now_ms h_stall_ms h_win_shown h_page_visible h_evidence_ok h_permit_ok h_items_left h_quarantined h_lease_exp hbad

theorem Obl_U15_r15_deny (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_kind : inFix61 cap_kind) (h_sess_state : inFix61 sess_state) (h_latest_ind : inFix61 latest_ind) (h_ind_seq : inFix61 ind_seq) (h_presented_frame_seq : inFix61 presented_frame_seq) (h_ind_ep : inFix61 ind_ep) (h_sess_ep : inFix61 sess_ep) (h_last_present_ms : inFix61 last_present_ms) (h_now_ms : inFix61 now_ms) (h_stall_ms : inFix61 stall_ms) (h_win_shown : inFix61 win_shown) (h_page_visible : inFix61 page_visible) (h_evidence_ok : inFix61 evidence_ok) (h_quarantined : inFix61 quarantined) (h_lease_exp : inFix61 lease_exp)
    (hbad : ¬((cap_active = 0 ∨ cap_active = 1) ∧ (tgt_dead = 0 ∨ tgt_dead = 1) ∧ (anc_alive = 0 ∨ anc_alive = 1) ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ live_tgt_ep ∧ live_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ 1 ≤ live_slot_ep ∧ live_slot_ep ≤ 4503599627370495 ∧
    (cap_kind = 3 ∨ cap_kind = 4) ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧
    0 ≤ sess_state ∧ sess_state ≤ 3 ∧ (latest_ind = 0 ∨ latest_ind = 1) ∧ 0 ≤ ind_seq ∧ ind_seq ≤ 4503599627370495 ∧ 0 ≤ presented_frame_seq ∧ presented_frame_seq ≤ 4503599627370495 ∧ 1 ≤ ind_ep ∧ ind_ep ≤ 4503599627370495 ∧ 1 ≤ sess_ep ∧ sess_ep ≤ 4503599627370495 ∧
    0 ≤ last_present_ms ∧ last_present_ms ≤ 4503599627370495 ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 100 ≤ stall_ms ∧ stall_ms ≤ 1000 ∧ (win_shown = 0 ∨ win_shown = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (evidence_ok = 0 ∨ evidence_ok = 1) ∧ (quarantined = 0 ∨ quarantined = 1))) :
    os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp = false :=
  OsUiAccessSafety.U15_r15_deny cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_cap_kind h_sess_state h_latest_ind h_ind_seq h_presented_frame_seq h_ind_ep h_sess_ep h_last_present_ms h_now_ms h_stall_ms h_win_shown h_page_visible h_evidence_ok h_quarantined h_lease_exp hbad

theorem Obl_U15_r17_deny (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_p_cap_kind : inFix61 p_cap_kind) (h_p_kind : inFix61 p_kind) (h_p_rights : inFix61 p_rights) (h_p_in_mask : inFix61 p_in_mask) (h_p_depth : inFix61 p_depth) (h_p_flags : inFix61 p_flags) (h_p_lease : inFix61 p_lease) (h_c_rights : inFix61 c_rights) (h_c_in_mask : inFix61 c_in_mask) (h_c_depth : inFix61 c_depth) (h_c_flags : inFix61 c_flags) (h_c_lease : inFix61 c_lease) (h_tgt_holder : inFix61 tgt_holder) (h_tgt_untrusted : inFix61 tgt_untrusted) (h_tgt_live : inFix61 tgt_live) (h_tgt_allowed : inFix61 tgt_allowed) (h_dom_slots : inFix61 dom_slots) (h_now_ms : inFix61 now_ms) (h_quarantined : inFix61 quarantined)
    (hbad : ¬((cap_active = 0 ∨ cap_active = 1) ∧ (tgt_dead = 0 ∨ tgt_dead = 1) ∧ (anc_alive = 0 ∨ anc_alive = 1) ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ 1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ 1 ≤ caller_gen ∧ caller_gen ≤ 4503599627370495 ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ live_tgt_ep ∧ live_tgt_ep ≤ 4503599627370495 ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ 1 ≤ live_slot_ep ∧ live_slot_ep ≤ 4503599627370495 ∧
    0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ p_cap_kind ∧ p_cap_kind ≤ 5 ∧ 0 ≤ p_kind ∧ p_kind ≤ 5 ∧ 0 ≤ p_rights ∧ p_rights ≤ 15 ∧ 0 ≤ c_rights ∧ c_rights ≤ 15 ∧
    0 ≤ p_in_mask ∧ p_in_mask ≤ 31 ∧ 0 ≤ c_in_mask ∧ c_in_mask ≤ 31 ∧ 0 ≤ p_depth ∧ p_depth ≤ 2 ∧ 0 ≤ c_depth ∧ c_depth ≤ 2 ∧ 0 ≤ p_flags ∧ p_flags ≤ 7 ∧ 0 ≤ c_flags ∧ c_flags ≤ 7 ∧
    0 ≤ p_lease ∧ p_lease ≤ 4503599627370495 ∧ 0 ≤ c_lease ∧ c_lease ≤ 4503599627370495 ∧ 0 ≤ tgt_holder ∧ tgt_holder ≤ 4 ∧ (tgt_untrusted = 0 ∨ tgt_untrusted = 1) ∧ (tgt_live = 0 ∨ tgt_live = 1) ∧ (tgt_allowed = 0 ∨ tgt_allowed = 1) ∧ (quarantined = 0 ∨ quarantined = 1) ∧ 0 ≤ dom_slots ∧ dom_slots ≤ 4503599627370495)) :
    os_ui_access_os_ui_derive_sub_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined = false :=
  OsUiAccessSafety.U15_r17_deny cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep h_p_cap_kind h_p_kind h_p_rights h_p_in_mask h_p_depth h_p_flags h_p_lease h_c_rights h_c_in_mask h_c_depth h_c_flags h_c_lease h_tgt_holder h_tgt_untrusted h_tgt_live h_tgt_allowed h_dom_slots h_now_ms h_quarantined hbad

theorem Obl_U15_r18_deny (kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined : Int)
    (h_kind : inFix61 kind) (h_state : inFix61 state) (h_source_ok : inFix61 source_ok) (h_args_match : inFix61 args_match) (h_presented_match : inFix61 presented_match) (h_target_ok : inFix61 target_ok) (h_consumer_ok : inFix61 consumer_ok) (h_now_ms : inFix61 now_ms) (h_deadline_ms : inFix61 deadline_ms) (h_framed_ro : inFix61 framed_ro) (h_page_visible : inFix61 page_visible) (h_quarantined : inFix61 quarantined)
    (hbad : ¬((kind = 8 ∨ kind = 16) ∧ 0 ≤ state ∧ state ≤ 4 ∧ (source_ok = 0 ∨ source_ok = 1) ∧ (args_match = 0 ∨ args_match = 1) ∧ (presented_match = 0 ∨ presented_match = 1) ∧ (target_ok = 0 ∨ target_ok = 1) ∧ (consumer_ok = 0 ∨ consumer_ok = 1) ∧ (framed_ro = 0 ∨ framed_ro = 1) ∧ (page_visible = 0 ∨ page_visible = 1) ∧ (quarantined = 0 ∨ quarantined = 1) ∧ 0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ deadline_ms ∧ deadline_ms ≤ 4503599627370495)) :
    os_ui_access_os_ui_sys_decide_ok_core_typed kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined = false :=
  OsUiAccessSafety.U15_r18_deny kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined h_kind h_state h_source_ok h_args_match h_presented_match h_target_ok h_consumer_ok h_now_ms h_deadline_ms h_framed_ro h_page_visible h_quarantined hbad

theorem Obl_U15_r11_deny (presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth : Int)
    (h_presented : inFix61 presented) (h_presented_us : inFix61 presented_us) (h_presented_input_seq : inFix61 presented_input_seq) (h_delay_us : inFix61 delay_us) (h_geom_ep : inFix61 geom_ep) (h_live_geom_ep : inFix61 live_geom_ep) (h_content_ep : inFix61 content_ep) (h_live_content_ep : inFix61 live_content_ep) (h_visible : inFix61 visible) (h_evidence_ok : inFix61 evidence_ok) (h_ev_kind : inFix61 ev_kind) (h_ev_us : inFix61 ev_us) (h_ev_seq : inFix61 ev_seq) (h_ev_lag_us : inFix61 ev_lag_us) (h_press_us : inFix61 press_us) (h_press_seq : inFix61 press_seq) (h_entered_us : inFix61 entered_us) (h_entered_seq : inFix61 entered_seq) (h_same_target : inFix61 same_target) (h_quiet_ok : inFix61 quiet_ok) (h_need_auth_dev : inFix61 need_auth_dev) (h_ev_dev_auth : inFix61 ev_dev_auth)
    (hbad : ¬((presented = 0 ∨ presented = 1) ∧ (visible = 0 ∨ visible = 1) ∧ (evidence_ok = 0 ∨ evidence_ok = 1) ∧ (same_target = 0 ∨ same_target = 1) ∧ (quiet_ok = 0 ∨ quiet_ok = 1) ∧ (need_auth_dev = 0 ∨ need_auth_dev = 1) ∧ (ev_dev_auth = 0 ∨ ev_dev_auth = 1) ∧     0 ≤ presented_us ∧ presented_us ≤ 4503599623370495 ∧ 0 ≤ presented_input_seq ∧ presented_input_seq ≤ 4503599627370495 ∧ 400000 ≤ delay_us ∧ delay_us ≤ 2000000 ∧     1 ≤ geom_ep ∧ geom_ep ≤ 4503599627370495 ∧ 1 ≤ live_geom_ep ∧ live_geom_ep ≤ 4503599627370495 ∧ 1 ≤ content_ep ∧ content_ep ≤ 4503599627370495 ∧ 1 ≤ live_content_ep ∧ live_content_ep ≤ 4503599627370495 ∧     (ev_kind = 3 ∨ ev_kind = 6) ∧ 0 ≤ ev_us ∧ ev_us ≤ 4503599627370495 ∧ 1 ≤ ev_seq ∧ ev_seq ≤ 4503599627370495 ∧ 0 ≤ ev_lag_us ∧ ev_lag_us ≤ 4503599627370495 ∧     (ev_kind = 3 → (0 ≤ press_us ∧ press_us ≤ 4503599627370495 ∧ 0 ≤ entered_us ∧ entered_us ≤ 4503599627370495 ∧ 1 ≤ press_seq ∧ press_seq ≤ 4503599627370495 ∧ 1 ≤ entered_seq ∧ entered_seq ≤ 4503599627370495 ∧ need_auth_dev = 0)) ∧     (ev_kind ≠ 3 → (press_us = 0 ∧ press_seq = 0 ∧ entered_us = 0 ∧ entered_seq = 0 ∧ same_target = 0)))) :
    os_ui_access_os_ui_activation_ok_core_typed presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth = false :=
  OsUiAccessSafety.U15_r11_deny presented presented_us presented_input_seq delay_us geom_ep live_geom_ep content_ep live_content_ep visible evidence_ok ev_kind ev_us ev_seq ev_lag_us press_us press_seq entered_us entered_seq same_target quiet_ok need_auth_dev ev_dev_auth h_presented h_presented_us h_presented_input_seq h_delay_us h_geom_ep h_live_geom_ep h_content_ep h_live_content_ep h_visible h_evidence_ok h_ev_kind h_ev_us h_ev_seq h_ev_lag_us h_press_us h_press_seq h_entered_us h_entered_seq h_same_target h_quiet_ok h_need_auth_dev h_ev_dev_auth hbad

theorem Obl_U15_r5_deny (kind layer holder quarantined : Int)
    (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder : inFix61 holder) (h_quarantined : inFix61 quarantined)
    (hbad : ¬(0 ≤ kind ∧ kind ≤ 5 ∧ 0 ≤ layer ∧ layer ≤ 4 ∧ 0 ≤ holder ∧ holder ≤ 4 ∧ (quarantined = 0 ∨ quarantined = 1))) :
    os_ui_access_os_ui_layer_allowed_core_typed kind layer holder quarantined = false :=
  OsUiAccessSafety.U15_r5_deny kind layer holder quarantined h_kind h_layer h_holder h_quarantined hbad

theorem Obl_U15_r7_deny (dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb : Int)
    (h_dev_auth : inFix61 dev_auth) (h_in_strip : inFix61 in_strip) (h_secure_mode : inFix61 secure_mode) (h_in_decor : inFix61 in_decor) (h_grab_match : inFix61 grab_match) (h_grab_live : inFix61 grab_live) (h_hit_found : inFix61 hit_found) (h_hit_input_ok : inFix61 hit_input_ok) (h_hit_stable : inFix61 hit_stable) (h_hit_is_tcb : inFix61 hit_is_tcb)
    (hbad : ¬((dev_auth = 0 ∨ dev_auth = 1) ∧ (in_strip = 0 ∨ in_strip = 1) ∧ (secure_mode = 0 ∨ secure_mode = 1) ∧ (in_decor = 0 ∨ in_decor = 1) ∧ (grab_match = 0 ∨ grab_match = 1) ∧ (grab_live = 0 ∨ grab_live = 1) ∧ (hit_found = 0 ∨ hit_found = 1) ∧ (hit_input_ok = 0 ∨ hit_input_ok = 1) ∧ (hit_stable = 0 ∨ hit_stable = 1) ∧ (hit_is_tcb = 0 ∨ hit_is_tcb = 1))) :
    os_ui_access_os_ui_ptr_route_core_typed dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb = 0 :=
  OsUiAccessSafety.U15_r7_deny dev_auth in_strip secure_mode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb h_dev_auth h_in_strip h_secure_mode h_in_decor h_grab_match h_grab_live h_hit_found h_hit_input_ok h_hit_stable h_hit_is_tcb hbad

theorem Obl_U15_r8_deny (dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us : Int)
    (h_dev_auth : inFix61 dev_auth) (h_lock_bootstrap : inFix61 lock_bootstrap) (h_is_sak : inFix61 is_sak) (h_secure_mode : inFix61 secure_mode) (h_focus_live : inFix61 focus_live) (h_focus_key_ok : inFix61 focus_key_ok) (h_focus_shown : inFix61 focus_shown) (h_label_ok : inFix61 label_ok) (h_ev_lag_us : inFix61 ev_lag_us)
    (hbad : ¬((dev_auth = 0 ∨ dev_auth = 1) ∧ (lock_bootstrap = 0 ∨ lock_bootstrap = 1) ∧ (is_sak = 0 ∨ is_sak = 1) ∧ (secure_mode = 0 ∨ secure_mode = 1) ∧ (focus_live = 0 ∨ focus_live = 1) ∧ (focus_key_ok = 0 ∨ focus_key_ok = 1) ∧ (focus_shown = 0 ∨ focus_shown = 1) ∧ (label_ok = 0 ∨ label_ok = 1) ∧ 0 ≤ ev_lag_us ∧ ev_lag_us ≤ 4503599627370495)) :
    os_ui_access_os_ui_key_route_core_typed dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us = 0 :=
  OsUiAccessSafety.U15_r8_deny dev_auth lock_bootstrap is_sak secure_mode focus_live focus_key_ok focus_shown label_ok ev_lag_us h_dev_auth h_lock_bootstrap h_is_sak h_secure_mode h_focus_live h_focus_key_ok h_focus_shown h_label_ok h_ev_lag_us hbad

theorem Obl_U15_r13_deny (caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined : Int)
    (h_caller_dom : inFix61 caller_dom) (h_owner_dom : inFix61 owner_dom) (h_req_dom : inFix61 req_dom) (h_kind : inFix61 kind) (h_state : inFix61 state) (h_decision : inFix61 decision) (h_req_live : inFix61 req_live) (h_req_gen : inFix61 req_gen) (h_live_req_gen : inFix61 live_req_gen) (h_req_boot : inFix61 req_boot) (h_live_boot : inFix61 live_boot) (h_owner_gen : inFix61 owner_gen) (h_live_owner_gen : inFix61 live_owner_gen) (h_req_win_live : inFix61 req_win_live) (h_obj_id : inFix61 obj_id) (h_bound_match : inFix61 bound_match) (h_eligible : inFix61 eligible) (h_now_ms : inFix61 now_ms) (h_deadline_ms : inFix61 deadline_ms) (h_confirm_ms : inFix61 confirm_ms) (h_owner_limit_ms : inFix61 owner_limit_ms) (h_page_visible : inFix61 page_visible) (h_framed_ro : inFix61 framed_ro) (h_quarantined : inFix61 quarantined)
    (hbad : ¬(1 ≤ caller_dom ∧ caller_dom ≤ 4503599627370495 ∧ 1 ≤ owner_dom ∧ owner_dom ≤ 4503599627370495 ∧ 1 ≤ req_dom ∧ req_dom ≤ 4503599627370495 ∧     (kind = 1 ∨ kind = 2 ∨ kind = 4) ∧ 0 ≤ state ∧ state ≤ 4 ∧ 1 ≤ decision ∧ decision ≤ 2 ∧     (req_live = 0 ∨ req_live = 1) ∧ 1 ≤ req_gen ∧ req_gen ≤ 4503599627370495 ∧ 1 ≤ live_req_gen ∧ live_req_gen ≤ 4503599627370495 ∧ 1 ≤ req_boot ∧ req_boot ≤ 4503599627370495 ∧ 1 ≤ live_boot ∧ live_boot ≤ 4503599627370495 ∧ 1 ≤ owner_gen ∧ owner_gen ≤ 4503599627370495 ∧ 1 ≤ live_owner_gen ∧ live_owner_gen ≤ 4503599627370495 ∧     (req_win_live = 0 ∨ req_win_live = 1) ∧ 0 ≤ obj_id ∧ obj_id ≤ 4503599627370495 ∧ (kind = 1 ∨ obj_id = 0) ∧ (bound_match = 0 ∨ bound_match = 1) ∧ (eligible = 0 ∨ eligible = 1) ∧     0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ deadline_ms ∧ deadline_ms ≤ 4503599627370495 ∧ 0 ≤ confirm_ms ∧ confirm_ms ≤ 4503599627370495 ∧ 1 ≤ owner_limit_ms ∧ owner_limit_ms ≤ 60000 ∧     (page_visible = 0 ∨ page_visible = 1) ∧ (framed_ro = 0 ∨ framed_ro = 1) ∧ (quarantined = 0 ∨ quarantined = 1))) :
    os_ui_access_os_ui_consent_complete_ok_core_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined = 0 :=
  OsUiAccessSafety.U15_r13_deny caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined h_caller_dom h_owner_dom h_req_dom h_kind h_state h_decision h_req_live h_req_gen h_live_req_gen h_req_boot h_live_boot h_owner_gen h_live_owner_gen h_req_win_live h_obj_id h_bound_match h_eligible h_now_ms h_deadline_ms h_confirm_ms h_owner_limit_ms h_page_visible h_framed_ro h_quarantined hbad

theorem Obl_U15_r1_deny (id : Int) (h_id : inFix61 id) (hbad : id < 1 ∨ id > 4503599627370495) :
    os_ui_access_os_ui_valid_id_p_typed id = false :=
  OsUiAccessSafety.U15_r1_deny id h_id hbad

theorem Obl_U15_r2_deny (ts : Int) (h_ts : inFix61 ts) (hbad : ts < 0 ∨ ts > 4503599627370495) :
    os_ui_access_os_ui_valid_ts_p_typed ts = false :=
  OsUiAccessSafety.U15_r2_deny ts h_ts hbad

theorem Obl_U15_r3_deny (now_ms lease_exp : Int) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp)
    (hbad : ¬(0 ≤ now_ms ∧ now_ms ≤ 4503599627370495 ∧ 0 ≤ lease_exp ∧ lease_exp ≤ 4503599627370495 ∧ (lease_exp = 0 ∨ (1 ≤ now_ms ∧ now_ms ≤ lease_exp)))) :
    os_ui_access_os_ui_lease_ok_typed now_ms lease_exp = false :=
  OsUiAccessSafety.U15_r3_deny now_ms lease_exp h_now_ms h_lease_exp hbad

theorem Obl_U15_r4_deny (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep)
    (hbad : ¬(cap_active = 1 ∧ tgt_dead = 0 ∧ anc_alive = 1 ∧ 1 ≤ cap_boot ∧ cap_boot ≤ 4503599627370495 ∧ cap_boot = live_boot ∧ 1 ≤ cap_owner ∧ cap_owner ≤ 4503599627370495 ∧ cap_owner = caller_dom ∧ 1 ≤ cap_gen ∧ cap_gen ≤ 4503599627370495 ∧ cap_gen = caller_gen ∧ 1 ≤ cap_tgt_ep ∧ cap_tgt_ep ≤ 4503599627370495 ∧ cap_tgt_ep = live_tgt_ep ∧ 1 ≤ cap_slot_ep ∧ cap_slot_ep ≤ 4503599627370495 ∧ cap_slot_ep = live_slot_ep)) :
    os_ui_access_os_ui_lifecycle_ok_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep = false :=
  OsUiAccessSafety.U15_r4_deny cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep h_cap_active h_tgt_dead h_anc_alive h_cap_boot h_live_boot h_cap_owner h_caller_dom h_cap_gen h_caller_gen h_cap_tgt_ep h_live_tgt_ep h_cap_slot_ep h_live_slot_ep hbad

theorem Obl_U14_quarantine_dominance :
    (∀ cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp : Int, inFix61 cap_active → inFix61 tgt_dead → inFix61 anc_alive → inFix61 cap_boot → inFix61 live_boot → inFix61 cap_owner → inFix61 caller_dom → inFix61 cap_gen → inFix61 caller_gen → inFix61 cap_tgt_ep → inFix61 live_tgt_ep → inFix61 cap_slot_ep → inFix61 live_slot_ep → inFix61 cap_kind → inFix61 rights → inFix61 kind → inFix61 layer → inFix61 holder → inFix61 frame_seq → inFix61 last_seq → inFix61 frame_bytes → inFix61 max_frame_bytes → inFix61 cap_sinks → inFix61 dom_hwm → inFix61 dom_fhwm → inFix61 dom_sinks_ceil → inFix61 quarantined → inFix61 now_ms → inFix61 lease_exp → quarantined = 1 → os_ui_access_os_ui_commit_allowed_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes cap_sinks dom_hwm dom_fhwm dom_sinks_ceil quarantined now_ms lease_exp = false) ∧
    (∀ req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined : Int, inFix61 req_class → inFix61 req_live → inFix61 req_holder → inFix61 req_untrusted → inFix61 req_focused → inFix61 gesture_ok → inFix61 kind → inFix61 consent_mask → inFix61 owner_role_ok → inFix61 pending → inFix61 global_recent → inFix61 global_max → inFix61 cooldown_until → inFix61 now_ms → inFix61 framed_ro → inFix61 page_visible → inFix61 quarantined → quarantined = 1 → os_ui_access_os_ui_consent_admit_core_typed req_class req_live req_holder req_untrusted req_focused gesture_ok kind consent_mask owner_role_ok pending global_recent global_max cooldown_until now_ms framed_ro page_visible quarantined = false) ∧
    (∀ cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp : Int, inFix61 cap_active → inFix61 tgt_dead → inFix61 anc_alive → inFix61 cap_boot → inFix61 live_boot → inFix61 cap_owner → inFix61 caller_dom → inFix61 cap_gen → inFix61 caller_gen → inFix61 cap_tgt_ep → inFix61 live_tgt_ep → inFix61 cap_slot_ep → inFix61 live_slot_ep → inFix61 cap_kind → inFix61 rights → inFix61 sess_state → inFix61 latest_ind → inFix61 ind_seq → inFix61 presented_frame_seq → inFix61 ind_ep → inFix61 sess_ep → inFix61 last_present_ms → inFix61 now_ms → inFix61 stall_ms → inFix61 win_shown → inFix61 page_visible → inFix61 evidence_ok → inFix61 permit_ok → inFix61 items_left → inFix61 quarantined → inFix61 lease_exp → quarantined = 1 → os_ui_access_os_ui_media_deliver_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind rights sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok permit_ok items_left quarantined lease_exp = false) ∧
    (∀ cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp : Int, inFix61 cap_active → inFix61 tgt_dead → inFix61 anc_alive → inFix61 cap_boot → inFix61 live_boot → inFix61 cap_owner → inFix61 caller_dom → inFix61 cap_gen → inFix61 caller_gen → inFix61 cap_tgt_ep → inFix61 live_tgt_ep → inFix61 cap_slot_ep → inFix61 live_slot_ep → inFix61 cap_kind → inFix61 sess_state → inFix61 latest_ind → inFix61 ind_seq → inFix61 presented_frame_seq → inFix61 ind_ep → inFix61 sess_ep → inFix61 last_present_ms → inFix61 now_ms → inFix61 stall_ms → inFix61 win_shown → inFix61 page_visible → inFix61 evidence_ok → inFix61 quarantined → inFix61 lease_exp → quarantined = 1 → os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep cap_kind sess_state latest_ind ind_seq presented_frame_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible evidence_ok quarantined lease_exp = false) ∧
    (∀ cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined : Int, inFix61 cap_active → inFix61 tgt_dead → inFix61 anc_alive → inFix61 cap_boot → inFix61 live_boot → inFix61 cap_owner → inFix61 caller_dom → inFix61 cap_gen → inFix61 caller_gen → inFix61 cap_tgt_ep → inFix61 live_tgt_ep → inFix61 cap_slot_ep → inFix61 live_slot_ep → inFix61 p_cap_kind → inFix61 p_kind → inFix61 p_rights → inFix61 p_in_mask → inFix61 p_depth → inFix61 p_flags → inFix61 p_lease → inFix61 c_rights → inFix61 c_in_mask → inFix61 c_depth → inFix61 c_flags → inFix61 c_lease → inFix61 tgt_holder → inFix61 tgt_untrusted → inFix61 tgt_live → inFix61 tgt_allowed → inFix61 dom_slots → inFix61 now_ms → inFix61 quarantined → quarantined = 1 → os_ui_access_os_ui_derive_sub_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined = false) ∧
    (∀ kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined : Int, inFix61 kind → inFix61 state → inFix61 source_ok → inFix61 args_match → inFix61 presented_match → inFix61 target_ok → inFix61 consumer_ok → inFix61 now_ms → inFix61 deadline_ms → inFix61 framed_ro → inFix61 page_visible → inFix61 quarantined → quarantined = 1 → os_ui_access_os_ui_sys_decide_ok_core_typed kind state source_ok args_match presented_match target_ok consumer_ok now_ms deadline_ms framed_ro page_visible quarantined = false) ∧
    (∀ caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined : Int, inFix61 caller_dom → inFix61 owner_dom → inFix61 req_dom → inFix61 kind → inFix61 state → inFix61 decision → inFix61 req_live → inFix61 req_gen → inFix61 live_req_gen → inFix61 req_boot → inFix61 live_boot → inFix61 owner_gen → inFix61 live_owner_gen → inFix61 req_win_live → inFix61 obj_id → inFix61 bound_match → inFix61 eligible → inFix61 now_ms → inFix61 deadline_ms → inFix61 confirm_ms → inFix61 owner_limit_ms → inFix61 page_visible → inFix61 framed_ro → inFix61 quarantined → quarantined = 1 → os_ui_access_os_ui_consent_complete_ok_core_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined ≠ 1) ∧
    (∀ kind layer holder quarantined : Int, inFix61 kind → inFix61 layer → inFix61 holder → inFix61 quarantined → quarantined = 1 → os_ui_access_os_ui_layer_allowed_core_typed kind layer holder quarantined = true → holder = 0) :=
  OsUiAccessSafety.U14_quarantine_dominance

theorem Obl_UW1a_commit_accepted : os_ui_access_os_ui_commit_allowed_core_typed 1 0 1 7 7 6 6 2 2 3 3 1 1 1 1 0 1 3 5 4 4096000 4096000 2 1 0 27 0 1000 0 = true :=
  OsUiAccessSafety.UW1a_commit_accepted

theorem Obl_UW1b_commit_no_bit2_rejected : os_ui_access_os_ui_commit_allowed_core_typed 1 0 1 7 7 6 6 2 2 3 3 1 1 1 1 0 1 3 5 4 4096000 4096000 2 1 0 25 0 1000 0 = false :=
  OsUiAccessSafety.UW1b_commit_no_bit2_rejected

theorem Obl_UW2a_owner_routing : os_ui_access_os_ui_ptr_route_core_typed 1 0 0 0 0 0 1 1 1 0 = 2 :=
  OsUiAccessSafety.UW2a_owner_routing

theorem Obl_UW2b_secure_mode_display : os_ui_access_os_ui_ptr_route_core_typed 1 0 1 0 0 0 1 1 1 0 = 1 :=
  OsUiAccessSafety.UW2b_secure_mode_display

theorem Obl_UW2c_unauthorized_dropped : os_ui_access_os_ui_ptr_route_core_typed 0 0 0 0 0 0 1 1 1 0 = 0 :=
  OsUiAccessSafety.UW2c_unauthorized_dropped

theorem Obl_UW3a_key_delivered : os_ui_access_os_ui_key_route_core_typed 1 0 0 0 1 1 1 1 10000 = 2 :=
  OsUiAccessSafety.UW3a_key_delivered

theorem Obl_UW3b_label_dropped : os_ui_access_os_ui_key_route_core_typed 1 0 0 0 1 1 1 0 10000 = 0 :=
  OsUiAccessSafety.UW3b_label_dropped

theorem Obl_UW3c_unauthorized_dropped : os_ui_access_os_ui_key_route_core_typed 0 0 0 0 1 1 1 1 10000 = 0 :=
  OsUiAccessSafety.UW3c_unauthorized_dropped

theorem Obl_UW3d_lock_bootstrap_tcb : os_ui_access_os_ui_key_route_core_typed 0 1 0 1 1 1 1 1 10000 = 1 :=
  OsUiAccessSafety.UW3d_lock_bootstrap_tcb

theorem Obl_UW4a_pointer_at_enable : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 10450000 60 5000 10400000 58 10400000 55 1 1 0 0 = true :=
  OsUiAccessSafety.UW4a_pointer_at_enable

theorem Obl_UW4b_press_before_enable : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 10450000 60 5000 10399999 58 10399999 55 1 1 0 0 = false :=
  OsUiAccessSafety.UW4b_press_before_enable

theorem Obl_UW4c_entry_before_enable : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 10450000 60 5000 10400000 58 10399999 55 1 1 0 0 = false :=
  OsUiAccessSafety.UW4c_entry_before_enable

theorem Obl_UW4d_entry_after_press : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 10450000 60 5000 10410000 58 10420000 55 1 1 0 0 = false :=
  OsUiAccessSafety.UW4d_entry_after_press

theorem Obl_UW4e_not_quiet : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 10450000 60 5000 10400000 58 10400000 55 1 0 0 0 = false :=
  OsUiAccessSafety.UW4e_not_quiet

theorem Obl_UW4f_press_held_too_long : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 3 12400001 60 5000 10400000 58 10400000 55 1 1 0 0 = false :=
  OsUiAccessSafety.UW4f_press_held_too_long

theorem Obl_UW5a_completion_mints : os_ui_access_os_ui_consent_complete_ok_core_typed 3 3 6 1 3 1 1 2 2 7 7 1 1 1 7 1 1 20000 130000 19000 5000 1 0 0 = 1 :=
  OsUiAccessSafety.UW5a_completion_mints

theorem Obl_UW5b_generation_change_closes : os_ui_access_os_ui_consent_complete_ok_core_typed 3 3 6 1 3 1 1 2 3 7 7 1 1 1 7 1 1 20000 130000 19000 5000 1 0 0 = 2 :=
  OsUiAccessSafety.UW5b_generation_change_closes

theorem Obl_UW5c_self_owner_rejected : os_ui_access_os_ui_consent_complete_ok_core_typed 3 3 3 1 3 1 1 2 2 7 7 1 1 1 7 1 1 20000 130000 19000 5000 1 0 0 = 0 :=
  OsUiAccessSafety.UW5c_self_owner_rejected

theorem Obl_UW5d_minting_rejected : os_ui_access_os_ui_consent_complete_ok_core_typed 3 3 6 1 4 1 1 2 2 7 7 1 1 1 7 1 1 20000 130000 19000 5000 1 0 0 = 0 :=
  OsUiAccessSafety.UW5d_minting_rejected

theorem Obl_UW6a_delivery_at_stall : os_ui_access_os_ui_media_deliver_ok_core_typed 1 0 1 7 7 6 6 2 2 3 3 1 1 3 3 2 1 10 12 4 4 30000 31000 1000 1 1 1 1 5 0 300000 = true :=
  OsUiAccessSafety.UW6a_delivery_at_stall

theorem Obl_UW6b_delivery_past_stall : os_ui_access_os_ui_media_deliver_ok_core_typed 1 0 1 7 7 6 6 2 2 3 3 1 1 3 3 2 1 10 12 4 4 30000 31001 1000 1 1 1 1 5 0 300000 = false :=
  OsUiAccessSafety.UW6b_delivery_past_stall

theorem Obl_UW6c_delivery_without_permit : os_ui_access_os_ui_media_deliver_ok_core_typed 1 0 1 7 7 6 6 2 2 3 3 1 1 3 3 2 1 10 12 4 4 30000 31000 1000 1 1 1 0 5 0 300000 = false :=
  OsUiAccessSafety.UW6c_delivery_without_permit

theorem Obl_UW7a_indicator_lingers : os_ui_access_os_ui_indicator_on_core_typed 0 3 44999 40000 42000 3000 = true :=
  OsUiAccessSafety.UW7a_indicator_lingers

theorem Obl_UW7b_indicator_off : os_ui_access_os_ui_indicator_on_core_typed 0 3 45000 40000 42000 3000 = false :=
  OsUiAccessSafety.UW7b_indicator_off

theorem Obl_UW8a_tab_derive_accepted : os_ui_access_os_ui_derive_sub_ok_core_typed 1 0 1 7 7 5 5 1 1 2 2 1 1 1 0 3 15 0 0 0 1 0 1 4 0 4 1 1 1 0 5000 0 = true :=
  OsUiAccessSafety.UW8a_tab_derive_accepted

theorem Obl_UW8b_tab_derive_mask_rejected : os_ui_access_os_ui_derive_sub_ok_core_typed 1 0 1 7 7 5 5 1 1 2 2 1 1 1 0 3 15 0 0 0 1 1 1 4 0 4 1 1 1 0 5000 0 = false :=
  OsUiAccessSafety.UW8b_tab_derive_mask_rejected

theorem Obl_UW8c_trusted_derive_accepted : os_ui_access_os_ui_derive_sub_ok_core_typed 1 0 1 7 7 5 5 1 1 2 2 1 1 1 0 3 1 0 0 0 1 1 1 0 0 3 0 1 1 0 5000 0 = true :=
  OsUiAccessSafety.UW8c_trusted_derive_accepted

theorem Obl_UW8d_trusted_derive_mask_rejected : os_ui_access_os_ui_derive_sub_ok_core_typed 1 0 1 7 7 5 5 1 1 2 2 1 1 1 0 3 0 0 0 0 1 1 1 0 0 3 0 1 1 0 5000 0 = false :=
  OsUiAccessSafety.UW8d_trusted_derive_mask_rejected

theorem Obl_UW9a_launch_grant_focus : os_ui_access_os_ui_focus_allowed_core_typed 2 0 1 1 6 6 0 0 1 1 = true :=
  OsUiAccessSafety.UW9a_launch_grant_focus

theorem Obl_UW9b_launch_grant_stale : os_ui_access_os_ui_focus_allowed_core_typed 2 0 1 1 6 6 0 0 0 1 = false :=
  OsUiAccessSafety.UW9b_launch_grant_stale

theorem Obl_UW10a_keyboard_authorized : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 6 10500000 70 3000 0 0 0 0 0 1 1 1 = true :=
  OsUiAccessSafety.UW10a_keyboard_authorized

theorem Obl_UW10b_keyboard_unauthorized : os_ui_access_os_ui_activation_ok_core_typed 1 10000000 50 400000 3 3 2 2 1 1 6 10500000 70 3000 0 0 0 0 0 1 1 0 = false :=
  OsUiAccessSafety.UW10b_keyboard_unauthorized

theorem Obl_UW11a_system_decision : os_ui_access_os_ui_sys_decide_ok_core_typed 16 3 1 1 1 1 1 5000 125000 0 1 0 = true :=
  OsUiAccessSafety.UW11a_system_decision

theorem Obl_UW11b_system_args_mismatch : os_ui_access_os_ui_sys_decide_ok_core_typed 16 3 1 0 1 1 1 5000 125000 0 1 0 = false :=
  OsUiAccessSafety.UW11b_system_args_mismatch

end OsUiAccessObligations

#print axioms OsUiAccessObligations.Obl_inFix61_pin
#print axioms OsUiAccessObligations.Obl_U0_lifecycle_equiv_alienfs
#print axioms OsUiAccessObligations.Obl_U1_layer_confinement
#print axioms OsUiAccessObligations.Obl_U2_commit_sound
#print axioms OsUiAccessObligations.Obl_U5_no_focus_steal
#print axioms OsUiAccessObligations.Obl_U6_gesture_fresh_bound
#print axioms OsUiAccessObligations.Obl_U7_activation_after_enable
#print axioms OsUiAccessObligations.Obl_U8_consent_admission
#print axioms OsUiAccessObligations.Obl_U10_indicator_before_data
#print axioms OsUiAccessObligations.Obl_U11_power_follows_indicator
#print axioms OsUiAccessObligations.Obl_U13_derive_monotonic_confined
#print axioms OsUiAccessObligations.Obl_U16_system_decision
#print axioms OsUiAccessObligations.Obl_U3_pointer_route
#print axioms OsUiAccessObligations.Obl_U4_key_route
#print axioms OsUiAccessObligations.Obl_U9_completion_bound
#print axioms OsUiAccessObligations.Obl_U12_indicator_linger
#print axioms OsUiAccessObligations.Obl_U2b_commit_implies_alienfs_egress
#print axioms OsUiAccessObligations.Obl_U15_r6_deny
#print axioms OsUiAccessObligations.Obl_U15_r9_deny
#print axioms OsUiAccessObligations.Obl_U15_r10_deny
#print axioms OsUiAccessObligations.Obl_U15_r12_deny
#print axioms OsUiAccessObligations.Obl_U15_r14_deny
#print axioms OsUiAccessObligations.Obl_U15_r15_deny
#print axioms OsUiAccessObligations.Obl_U15_r17_deny
#print axioms OsUiAccessObligations.Obl_U15_r18_deny
#print axioms OsUiAccessObligations.Obl_U15_r11_deny
#print axioms OsUiAccessObligations.Obl_U15_r5_deny
#print axioms OsUiAccessObligations.Obl_U15_r7_deny
#print axioms OsUiAccessObligations.Obl_U15_r8_deny
#print axioms OsUiAccessObligations.Obl_U15_r13_deny
#print axioms OsUiAccessObligations.Obl_U15_r1_deny
#print axioms OsUiAccessObligations.Obl_U15_r2_deny
#print axioms OsUiAccessObligations.Obl_U15_r3_deny
#print axioms OsUiAccessObligations.Obl_U15_r4_deny
#print axioms OsUiAccessObligations.Obl_U14_quarantine_dominance
#print axioms OsUiAccessObligations.Obl_UW1a_commit_accepted
#print axioms OsUiAccessObligations.Obl_UW1b_commit_no_bit2_rejected
#print axioms OsUiAccessObligations.Obl_UW2a_owner_routing
#print axioms OsUiAccessObligations.Obl_UW2b_secure_mode_display
#print axioms OsUiAccessObligations.Obl_UW2c_unauthorized_dropped
#print axioms OsUiAccessObligations.Obl_UW3a_key_delivered
#print axioms OsUiAccessObligations.Obl_UW3b_label_dropped
#print axioms OsUiAccessObligations.Obl_UW3c_unauthorized_dropped
#print axioms OsUiAccessObligations.Obl_UW3d_lock_bootstrap_tcb
#print axioms OsUiAccessObligations.Obl_UW4a_pointer_at_enable
#print axioms OsUiAccessObligations.Obl_UW4b_press_before_enable
#print axioms OsUiAccessObligations.Obl_UW4c_entry_before_enable
#print axioms OsUiAccessObligations.Obl_UW4d_entry_after_press
#print axioms OsUiAccessObligations.Obl_UW4e_not_quiet
#print axioms OsUiAccessObligations.Obl_UW4f_press_held_too_long
#print axioms OsUiAccessObligations.Obl_UW5a_completion_mints
#print axioms OsUiAccessObligations.Obl_UW5b_generation_change_closes
#print axioms OsUiAccessObligations.Obl_UW5c_self_owner_rejected
#print axioms OsUiAccessObligations.Obl_UW5d_minting_rejected
#print axioms OsUiAccessObligations.Obl_UW6a_delivery_at_stall
#print axioms OsUiAccessObligations.Obl_UW6b_delivery_past_stall
#print axioms OsUiAccessObligations.Obl_UW6c_delivery_without_permit
#print axioms OsUiAccessObligations.Obl_UW7a_indicator_lingers
#print axioms OsUiAccessObligations.Obl_UW7b_indicator_off
#print axioms OsUiAccessObligations.Obl_UW8a_tab_derive_accepted
#print axioms OsUiAccessObligations.Obl_UW8b_tab_derive_mask_rejected
#print axioms OsUiAccessObligations.Obl_UW8c_trusted_derive_accepted
#print axioms OsUiAccessObligations.Obl_UW8d_trusted_derive_mask_rejected
#print axioms OsUiAccessObligations.Obl_UW9a_launch_grant_focus
#print axioms OsUiAccessObligations.Obl_UW9b_launch_grant_stale
#print axioms OsUiAccessObligations.Obl_UW10a_keyboard_authorized
#print axioms OsUiAccessObligations.Obl_UW10b_keyboard_unauthorized
#print axioms OsUiAccessObligations.Obl_UW11a_system_decision
#print axioms OsUiAccessObligations.Obl_UW11b_system_args_mismatch
