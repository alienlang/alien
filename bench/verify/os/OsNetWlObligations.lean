-- @alien-proof: extracted
/-
  OsNetWlObligations: exact-type obligation restatements for all 15 safety theorems in
  OsNetWlSafety (WL1..WL12 + WL5 first-accept companions) plus accepting and 1-field-mutated
  rejecting witnesses for all 23 extracted roots (R01..R23, 46 witness theorems).
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetWlExtracted
import OsNetWlSafety

open AlienPrelude
open OsNetWlExtracted
open OsNetWlSafety

namespace OsNetWlObligations

set_option linter.unusedVariables false

-- ===========================================================================
-- 1. Exact-type Obligation Restatements (WL1..WL12 + WL5 companions)
-- ===========================================================================

theorem Obl_WL1_no_downgrade_floor :
    (∀ auth_mode akm rsnxe_h2e sae_status mfpr mfpc pw_cipher grp_cipher bip_cipher
        owe_transition qual_ext_auth entropy_ok rfkill quarantined : Int,
      inFix61 auth_mode -> inFix61 akm -> inFix61 rsnxe_h2e -> inFix61 sae_status ->
      inFix61 mfpr -> inFix61 mfpc -> inFix61 pw_cipher -> inFix61 grp_cipher ->
      inFix61 bip_cipher -> inFix61 owe_transition -> inFix61 qual_ext_auth ->
      inFix61 entropy_ok -> inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_wifi_auth_ok_typed auth_mode akm rsnxe_h2e sae_status mfpr mfpc
        pw_cipher grp_cipher bip_cipher owe_transition qual_ext_auth entropy_ok rfkill quarantined = true ->
      qual_ext_auth = 1 /\ mfpr = 1 /\ mfpc = 1 /\ pw_cipher = 4 /\ grp_cipher = 4 /\
      bip_cipher = 6 /\ owe_transition = 0 /\ entropy_ok = 1 /\ rfkill = 0 /\ quarantined = 0 /\
      ((auth_mode = 1 /\ akm = 8 /\ rsnxe_h2e = 1 /\ sae_status = 126) \/
       (auth_mode = 2 /\ akm = 18))) /\
    (∀ sc_flag mitm_flag bonding_flag key_size hci_key_size pubkey_on_curve peer_x_diff
        dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok : Int,
      inFix61 sc_flag -> inFix61 mitm_flag -> inFix61 bonding_flag -> inFix61 key_size ->
      inFix61 hci_key_size -> inFix61 pubkey_on_curve -> inFix61 peer_x_diff ->
      inFix61 dhkey_nonzero -> inFix61 consent_ok -> inFix61 peer_eb_ok ->
      inFix61 rfkill -> inFix61 quarantined -> inFix61 entropy_ok ->
      os_net_wl_access_os_wl_ble_pair_ok_typed sc_flag mitm_flag bonding_flag key_size hci_key_size
        pubkey_on_curve peer_x_diff dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok = true ->
      sc_flag = 1 /\ mitm_flag = 1 /\ bonding_flag = 0 /\ key_size = 16 /\ hci_key_size = 16 /\
      pubkey_on_curve = 1 /\ peer_x_diff = 1 /\ dhkey_nonzero = 1 /\ consent_ok = 1 /\
      peer_eb_ok = 1 /\ entropy_ok = 1 /\ rfkill = 0 /\ quarantined = 0) /\
    (∀ sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
        rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 tx_fc -> inFix61 persistent_tx_ctr_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 rfkill ->
      inFix61 quarantined ->
      os_net_wl_access_os_wl_wpan_tx_ok_typed sec_level req_sec_level tx_fc persistent_tx_ctr_ok
        key_prov_ok pan_match peer_known rfkill quarantined = true ->
      (req_sec_level = 6 \/ req_sec_level = 7) /\ sec_level = req_sec_level /\
      0 <= tx_fc /\ tx_fc < 4294967294 /\ persistent_tx_ctr_ok = 1 /\ key_prov_ok = 1 /\
      pan_match = 1 /\ peer_known = 1 /\ rfkill = 0 /\ quarantined = 0) /\
    (∀ sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
        key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 mic_ok -> inFix61 has_rx_fc ->
      inFix61 rx_fc -> inFix61 last_rx_fc -> inFix61 persistent_rx_floor_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 src_ipv6_match ->
      inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_wpan_rx_ok_typed sec_level req_sec_level mic_ok has_rx_fc rx_fc
        last_rx_fc persistent_rx_floor_ok key_prov_ok pan_match peer_known src_ipv6_match
        rfkill quarantined = true ->
      (req_sec_level = 6 \/ req_sec_level = 7) /\ sec_level = req_sec_level /\ mic_ok = 1 /\
      persistent_rx_floor_ok = 1 /\ key_prov_ok = 1 /\ pan_match = 1 /\ peer_known = 1 /\
      src_ipv6_match = 1 /\ rfkill = 0 /\ quarantined = 0) :=
  WL1_no_downgrade_floor

theorem Obl_WL2_scan_indicator_and_privacy :
    (∀ boot live_boot radio live_radio att live_att pgen live_pgen sess live_sess
        sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
        led_class led_hw_qual led_rb ui_ind rfkill quarantined : Int,
      inFix61 boot -> inFix61 live_boot -> inFix61 radio -> inFix61 live_radio ->
      inFix61 att -> inFix61 live_att -> inFix61 pgen -> inFix61 live_pgen ->
      inFix61 sess -> inFix61 live_sess -> inFix61 sep -> inFix61 live_sep ->
      inFix61 rpep -> inFix61 live_rpep -> inFix61 dep -> inFix61 live_dep ->
      inFix61 now_ms -> inFix61 exp_ms -> inFix61 led_class -> inFix61 led_hw_qual ->
      inFix61 led_rb -> inFix61 ui_ind -> inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_scan_admit_ok_typed boot live_boot radio live_radio att live_att
        pgen live_pgen sess live_sess sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
        led_class led_hw_qual led_rb ui_ind rfkill quarantined = true ->
      boot = live_boot /\ radio = live_radio /\ att = live_att /\ pgen = live_pgen /\
      sess = live_sess /\ sep = live_sep /\ rpep = live_rpep /\ dep = live_dep /\
      now_ms < exp_ms /\ rfkill = 0 /\ quarantined = 0 /\
      ((led_class = 2 /\ led_hw_qual = 1) \/
       (led_class = 1 /\ led_rb = 1) \/
       (led_class = 0 /\ ui_ind = 1))) /\
    (∀ t_boot live_boot t_radio live_radio t_att live_att t_rpep live_rpep t_pgen live_pgen
        t_sess live_sess t_sep live_sep t_dep live_dep t_owner live_owner t_ogen live_ogen
        now_ms exp_ms led_class led_hw_qual led_rb ui_ind out_cls out_sinks rfkill quarantined : Int,
      inFix61 t_boot -> inFix61 live_boot -> inFix61 t_radio -> inFix61 live_radio ->
      inFix61 t_att -> inFix61 live_att -> inFix61 t_rpep -> inFix61 live_rpep ->
      inFix61 t_pgen -> inFix61 live_pgen -> inFix61 t_sess -> inFix61 live_sess ->
      inFix61 t_sep -> inFix61 live_sep -> inFix61 t_dep -> inFix61 live_dep ->
      inFix61 t_owner -> inFix61 live_owner -> inFix61 t_ogen -> inFix61 live_ogen ->
      inFix61 now_ms -> inFix61 exp_ms -> inFix61 led_class -> inFix61 led_hw_qual ->
      inFix61 led_rb -> inFix61 ui_ind -> inFix61 out_cls -> inFix61 out_sinks ->
      inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_scan_deliver_ok_typed t_boot live_boot t_radio live_radio t_att live_att
        t_rpep live_rpep t_pgen live_pgen t_sess live_sess t_sep live_sep t_dep live_dep
        t_owner live_owner t_ogen live_ogen now_ms exp_ms led_class led_hw_qual led_rb ui_ind
        out_cls out_sinks rfkill quarantined = true ->
      t_boot = live_boot /\ t_radio = live_radio /\ t_att = live_att /\ t_rpep = live_rpep /\
      t_pgen = live_pgen /\ t_sess = live_sess /\ t_sep = live_sep /\ t_dep = live_dep /\
      t_owner = live_owner /\ t_ogen = live_ogen /\ now_ms < exp_ms /\
      ((led_class = 2 /\ led_hw_qual = 1) \/
       (led_class = 1 /\ led_rb = 1) \/
       (led_class = 0 /\ ui_ind = 1)) /\
      out_cls = 3 /\ 1 <= out_sinks /\ out_sinks <= 3 /\ aFxAndInt out_sinks 60 = 0 /\
      rfkill = 0 /\ quarantined = 0) :=
  WL2_scan_indicator_and_privacy

theorem Obl_WL3_rfkill_total_dominance :
    (∀ global_rfkill radio_state quarantined term_latch : Int,
      inFix61 global_rfkill -> inFix61 radio_state -> inFix61 quarantined -> inFix61 term_latch ->
      (global_rfkill = 1 \/ radio_state != 0 \/ quarantined = 1 \/ term_latch = 1) ->
      os_net_wl_access_os_wl_rfkill_clear_p_typed global_rfkill radio_state quarantined term_latch = false) /\
    (∀ fw_mode qual_host_lock qual_onboard_signed fw_match fw_len fw_max hash_match immutable_buf
        bus_unreleased upload_lock_done attested_match reset_inc_eq radio_state term_latch quarantined : Int,
      inFix61 fw_mode -> inFix61 qual_host_lock -> inFix61 qual_onboard_signed -> inFix61 fw_match ->
      inFix61 fw_len -> inFix61 fw_max -> inFix61 hash_match -> inFix61 immutable_buf ->
      inFix61 bus_unreleased -> inFix61 upload_lock_done -> inFix61 attested_match ->
      inFix61 reset_inc_eq -> inFix61 radio_state -> inFix61 term_latch -> inFix61 quarantined ->
      (radio_state != 2 \/ quarantined = 1 \/ term_latch = 1) ->
      os_net_wl_access_os_wl_fw_stage_ok_typed fw_mode qual_host_lock qual_onboard_signed fw_match
        fw_len fw_max hash_match immutable_buf bus_unreleased upload_lock_done attested_match
        reset_inc_eq radio_state term_latch quarantined = false) /\
    (∀ tx_phase cmd_class radio_state fw_qualified reset_inc_eq att_eq rf_ep_eq link_gen_eq
        link_up scan_permit_ok uses_entropy ent_restore_match ent_reseed_match len_ok
        term_latch quarantined : Int,
      inFix61 tx_phase -> inFix61 cmd_class -> inFix61 radio_state -> inFix61 fw_qualified ->
      inFix61 reset_inc_eq -> inFix61 att_eq -> inFix61 rf_ep_eq -> inFix61 link_gen_eq ->
      inFix61 link_up -> inFix61 scan_permit_ok -> inFix61 uses_entropy ->
      inFix61 ent_restore_match -> inFix61 ent_reseed_match -> inFix61 len_ok ->
      inFix61 term_latch -> inFix61 quarantined ->
      (quarantined = 1 \/ term_latch = 1 \/
       (tx_phase = 0 /\ (radio_state != 2 \/ fw_qualified != 0 \/ reset_inc_eq = 0)) \/
       ((tx_phase = 1 \/ tx_phase = 2) /\ (radio_state != 0 \/ fw_qualified = 0))) ->
      os_net_wl_access_os_wl_tx_emit_ok_typed tx_phase cmd_class radio_state fw_qualified
        reset_inc_eq att_eq rf_ep_eq link_gen_eq link_up scan_permit_ok uses_entropy
        ent_restore_match ent_reseed_match len_ok term_latch quarantined = false) /\
    (∀ boot live_boot radio live_radio att live_att pgen live_pgen sess live_sess
        sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
        led_class led_hw_qual led_rb ui_ind rfkill quarantined : Int,
      inFix61 boot -> inFix61 live_boot -> inFix61 radio -> inFix61 live_radio ->
      inFix61 att -> inFix61 live_att -> inFix61 pgen -> inFix61 live_pgen ->
      inFix61 sess -> inFix61 live_sess -> inFix61 sep -> inFix61 live_sep ->
      inFix61 rpep -> inFix61 live_rpep -> inFix61 dep -> inFix61 live_dep ->
      inFix61 now_ms -> inFix61 exp_ms -> inFix61 led_class -> inFix61 led_hw_qual ->
      inFix61 led_rb -> inFix61 ui_ind -> inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_scan_admit_ok_typed boot live_boot radio live_radio att live_att
        pgen live_pgen sess live_sess sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
        led_class led_hw_qual led_rb ui_ind rfkill quarantined = false) /\
    (∀ t_boot live_boot t_radio live_radio t_att live_att t_rpep live_rpep t_pgen live_pgen
        t_sess live_sess t_sep live_sep t_dep live_dep t_owner live_owner t_ogen live_ogen
        now_ms exp_ms led_class led_hw_qual led_rb ui_ind out_cls out_sinks rfkill quarantined : Int,
      inFix61 t_boot -> inFix61 live_boot -> inFix61 t_radio -> inFix61 live_radio ->
      inFix61 t_att -> inFix61 live_att -> inFix61 t_rpep -> inFix61 live_rpep ->
      inFix61 t_pgen -> inFix61 live_pgen -> inFix61 t_sess -> inFix61 live_sess ->
      inFix61 t_sep -> inFix61 live_sep -> inFix61 t_dep -> inFix61 live_dep ->
      inFix61 t_owner -> inFix61 live_owner -> inFix61 t_ogen -> inFix61 live_ogen ->
      inFix61 now_ms -> inFix61 exp_ms -> inFix61 led_class -> inFix61 led_hw_qual ->
      inFix61 led_rb -> inFix61 ui_ind -> inFix61 out_cls -> inFix61 out_sinks ->
      inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_scan_deliver_ok_typed t_boot live_boot t_radio live_radio t_att live_att
        t_rpep live_rpep t_pgen live_pgen t_sess live_sess t_sep live_sep t_dep live_dep
        t_owner live_owner t_ogen live_ogen now_ms exp_ms led_class led_hw_qual led_rb ui_ind
        out_cls out_sinks rfkill quarantined = false) /\
    (∀ auth_mode akm rsnxe_h2e sae_status mfpr mfpc pw_cipher grp_cipher bip_cipher
        owe_transition qual_ext_auth entropy_ok rfkill quarantined : Int,
      inFix61 auth_mode -> inFix61 akm -> inFix61 rsnxe_h2e -> inFix61 sae_status ->
      inFix61 mfpr -> inFix61 mfpc -> inFix61 pw_cipher -> inFix61 grp_cipher ->
      inFix61 bip_cipher -> inFix61 owe_transition -> inFix61 qual_ext_auth ->
      inFix61 entropy_ok -> inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_wifi_auth_ok_typed auth_mode akm rsnxe_h2e sae_status mfpr mfpc
        pw_cipher grp_cipher bip_cipher owe_transition qual_ext_auth entropy_ok rfkill quarantined = false) /\
    (∀ msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
        pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
        anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
        rfkill quarantined : Int,
      inFix61 msg_kind -> inFix61 phase -> inFix61 desc_type -> inFix61 desc_ver ->
      inFix61 req_bit -> inFix61 err_bit -> inFix61 key_info_extra_zero -> inFix61 hdr_len_ok ->
      inFix61 pairwise -> inFix61 key_ack -> inFix61 key_mic -> inFix61 install_bit ->
      inFix61 secure_bit -> inFix61 enc_kd -> inFix61 attempt_eq -> inFix61 mic_ok ->
      inFix61 rsne_match -> inFix61 anonce_match -> inFix61 kde_valid -> inFix61 has_last_rc ->
      inFix61 rx_hi -> inFix61 rx_lo -> inFix61 last_hi -> inFix61 last_lo ->
      inFix61 ptk_installed -> inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_eapol_rx_ok_typed msg_kind phase desc_type desc_ver req_bit err_bit
        key_info_extra_zero hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd
        attempt_eq mic_ok rsne_match anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo
        ptk_installed rfkill quarantined = false) /\
    (∀ key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
        rfkill quarantined : Int,
      inFix61 key_kind -> inFix61 key_len -> inFix61 key_nonzero -> inFix61 already_installed ->
      inFix61 key_rsc_valid -> inFix61 eapol_accepted -> inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_key_install_ok_typed key_kind key_len key_nonzero already_installed
        key_rsc_valid eapol_accepted rfkill quarantined = false) /\
    (∀ addr_hi addr_kind rand_valid allow_static last_rot_ms now_ms entropy_ok
        rfkill quarantined : Int,
      inFix61 addr_hi -> inFix61 addr_kind -> inFix61 rand_valid -> inFix61 allow_static ->
      inFix61 last_rot_ms -> inFix61 now_ms -> inFix61 entropy_ok -> inFix61 rfkill ->
      inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_ble_rpa_ok_typed addr_hi addr_kind rand_valid allow_static
        last_rot_ms now_ms entropy_ok rfkill quarantined = false) /\
    (∀ sc_flag mitm_flag bonding_flag key_size hci_key_size pubkey_on_curve peer_x_diff
        dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok : Int,
      inFix61 sc_flag -> inFix61 mitm_flag -> inFix61 bonding_flag -> inFix61 key_size ->
      inFix61 hci_key_size -> inFix61 pubkey_on_curve -> inFix61 peer_x_diff ->
      inFix61 dhkey_nonzero -> inFix61 consent_ok -> inFix61 peer_eb_ok ->
      inFix61 rfkill -> inFix61 quarantined -> inFix61 entropy_ok ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_ble_pair_ok_typed sc_flag mitm_flag bonding_flag key_size hci_key_size
        pubkey_on_curve peer_x_diff dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok = false) /\
    (∀ dir cap_active anc_alive boot_eq att_eq conn_eq sec_gen_eq db_eq owner_eq gen_eq
        slot_ep_eq req_match now_ms lease_exp enc_link enc_key_size link_sec cap_min_sec
        op_bit cap_ops svc_match mtu cap_max_mtu bytes_used req_len byte_quota
        dom_hwm dom_fhwm dom_sinks rfkill quarantined : Int,
      inFix61 dir -> inFix61 cap_active -> inFix61 anc_alive -> inFix61 boot_eq ->
      inFix61 att_eq -> inFix61 conn_eq -> inFix61 sec_gen_eq -> inFix61 db_eq ->
      inFix61 owner_eq -> inFix61 gen_eq -> inFix61 slot_ep_eq -> inFix61 req_match ->
      inFix61 now_ms -> inFix61 lease_exp -> inFix61 enc_link -> inFix61 enc_key_size ->
      inFix61 link_sec -> inFix61 cap_min_sec -> inFix61 op_bit -> inFix61 cap_ops ->
      inFix61 svc_match -> inFix61 mtu -> inFix61 cap_max_mtu -> inFix61 bytes_used ->
      inFix61 req_len -> inFix61 byte_quota -> inFix61 dom_hwm -> inFix61 dom_fhwm ->
      inFix61 dom_sinks -> inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_ble_att_ok_typed dir cap_active anc_alive boot_eq att_eq conn_eq
        sec_gen_eq db_eq owner_eq gen_eq slot_ep_eq req_match now_ms lease_exp enc_link
        enc_key_size link_sec cap_min_sec op_bit cap_ops svc_match mtu cap_max_mtu bytes_used
        req_len byte_quota dom_hwm dom_fhwm dom_sinks rfkill quarantined = false) /\
    (∀ sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
        rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 tx_fc -> inFix61 persistent_tx_ctr_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 rfkill ->
      inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_wpan_tx_ok_typed sec_level req_sec_level tx_fc persistent_tx_ctr_ok
        key_prov_ok pan_match peer_known rfkill quarantined = false) /\
    (∀ sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
        key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 mic_ok -> inFix61 has_rx_fc ->
      inFix61 rx_fc -> inFix61 last_rx_fc -> inFix61 persistent_rx_floor_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 src_ipv6_match ->
      inFix61 rfkill -> inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_wpan_rx_ok_typed sec_level req_sec_level mic_ok has_rx_fc rx_fc
        last_rx_fc persistent_rx_floor_ok key_prov_ok pan_match peer_known src_ipv6_match
        rfkill quarantined = false) /\
    (∀ is_new_slot slot_count dgram_size frag_off frag_len is_frag1 overlap stateless_ok
        udp_csum_elided now_ms slot_exp_ms rfkill quarantined : Int,
      inFix61 is_new_slot -> inFix61 slot_count -> inFix61 dgram_size -> inFix61 frag_off ->
      inFix61 frag_len -> inFix61 is_frag1 -> inFix61 overlap -> inFix61 stateless_ok ->
      inFix61 udp_csum_elided -> inFix61 now_ms -> inFix61 slot_exp_ms -> inFix61 rfkill ->
      inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_6lo_frag_ok_typed is_new_slot slot_count dgram_size frag_off frag_len
        is_frag1 overlap stateless_ok udp_csum_elided now_ms slot_exp_ms rfkill quarantined = false) /\
    (∀ apn_match basic_connect_cid reg_state roaming_allowed roaming_consent plmn_consent_match
        reg_gen_eq pdn_gen_eq pkt_family_ok bytes_used pkt_len metered_quota mtu
        rfkill quarantined : Int,
      inFix61 apn_match -> inFix61 basic_connect_cid -> inFix61 reg_state ->
      inFix61 roaming_allowed -> inFix61 roaming_consent -> inFix61 plmn_consent_match ->
      inFix61 reg_gen_eq -> inFix61 pdn_gen_eq -> inFix61 pkt_family_ok -> inFix61 bytes_used ->
      inFix61 pkt_len -> inFix61 metered_quota -> inFix61 mtu -> inFix61 rfkill ->
      inFix61 quarantined ->
      (rfkill = 1 \/ quarantined = 1) ->
      os_net_wl_access_os_wl_wwan_pdn_ok_typed apn_match basic_connect_cid reg_state
        roaming_allowed roaming_consent plmn_consent_match reg_gen_eq pdn_gen_eq pkt_family_ok
        bytes_used pkt_len metered_quota mtu rfkill quarantined = false) :=
  WL3_rfkill_total_dominance

theorem Obl_WL4_driver_role_and_key_confinement :
    (∀ dom_id has_net_cap has_fs_cap has_ks_cap net_recv_ok single_iso_grp : Int,
      inFix61 dom_id -> inFix61 has_net_cap -> inFix61 has_fs_cap ->
      inFix61 has_ks_cap -> inFix61 net_recv_ok -> inFix61 single_iso_grp ->
      os_net_wl_access_os_wl_driver_role_ok_typed dom_id has_net_cap has_fs_cap has_ks_cap
        net_recv_ok single_iso_grp = true ->
      1 <= dom_id /\ dom_id <= 4503599627370495 /\ dom_id != 1 /\ dom_id != 17 /\
      has_net_cap = 0 /\ has_fs_cap = 0 /\ has_ks_cap = 0 /\ net_recv_ok = 0 /\
      single_iso_grp = 1) /\
    (∀ key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
        rfkill quarantined : Int,
      inFix61 key_kind -> inFix61 key_len -> inFix61 key_nonzero -> inFix61 already_installed ->
      inFix61 key_rsc_valid -> inFix61 eapol_accepted -> inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_key_install_ok_typed key_kind key_len key_nonzero already_installed
        key_rsc_valid eapol_accepted rfkill quarantined = true ->
      1 <= key_kind /\ key_kind <= 3 /\ key_len = 16 /\ key_nonzero = 1 /\
      already_installed = 0 /\ key_rsc_valid = 1 /\ eapol_accepted = 1 /\
      rfkill = 0 /\ quarantined = 0) :=
  WL4_driver_role_and_key_confinement

theorem Obl_WL5_replay_krack_and_nonce_safety :
    (∀ msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
        pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
        anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
        rfkill quarantined : Int,
      inFix61 msg_kind -> inFix61 phase -> inFix61 desc_type -> inFix61 desc_ver ->
      inFix61 req_bit -> inFix61 err_bit -> inFix61 key_info_extra_zero -> inFix61 hdr_len_ok ->
      inFix61 pairwise -> inFix61 key_ack -> inFix61 key_mic -> inFix61 install_bit ->
      inFix61 secure_bit -> inFix61 enc_kd -> inFix61 attempt_eq -> inFix61 mic_ok ->
      inFix61 rsne_match -> inFix61 anonce_match -> inFix61 kde_valid -> inFix61 has_last_rc ->
      inFix61 rx_hi -> inFix61 rx_lo -> inFix61 last_hi -> inFix61 last_lo ->
      inFix61 ptk_installed -> inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_eapol_rx_ok_typed msg_kind phase desc_type desc_ver req_bit err_bit
        key_info_extra_zero hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd
        attempt_eq mic_ok rsne_match anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo
        ptk_installed rfkill quarantined = true ->
      (msg_kind = 2 \/ msg_kind = 3) ->
      has_last_rc = 1 ->
      (rx_hi > last_hi \/ (rx_hi = last_hi /\ rx_lo > last_lo))) /\
    (∀ sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
        key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 mic_ok -> inFix61 has_rx_fc ->
      inFix61 rx_fc -> inFix61 last_rx_fc -> inFix61 persistent_rx_floor_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 src_ipv6_match ->
      inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_wpan_rx_ok_typed sec_level req_sec_level mic_ok has_rx_fc rx_fc
        last_rx_fc persistent_rx_floor_ok key_prov_ok pan_match peer_known src_ipv6_match
        rfkill quarantined = true ->
      has_rx_fc = 1 ->
      (0 <= last_rx_fc /\ last_rx_fc < rx_fc /\ rx_fc < 4294967295)) /\
    (∀ key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
        rfkill quarantined : Int,
      inFix61 key_kind -> inFix61 key_len -> inFix61 key_nonzero -> inFix61 already_installed ->
      inFix61 key_rsc_valid -> inFix61 eapol_accepted -> inFix61 rfkill -> inFix61 quarantined ->
      os_net_wl_access_os_wl_key_install_ok_typed key_kind key_len key_nonzero already_installed
        key_rsc_valid eapol_accepted rfkill quarantined = true ->
      already_installed = 0) /\
    (∀ sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
        rfkill quarantined : Int,
      inFix61 sec_level -> inFix61 req_sec_level -> inFix61 tx_fc -> inFix61 persistent_tx_ctr_ok ->
      inFix61 key_prov_ok -> inFix61 pan_match -> inFix61 peer_known -> inFix61 rfkill ->
      inFix61 quarantined ->
      os_net_wl_access_os_wl_wpan_tx_ok_typed sec_level req_sec_level tx_fc persistent_tx_ctr_ok
        key_prov_ok pan_match peer_known rfkill quarantined = true ->
      0 <= tx_fc /\ tx_fc < 4294967294 /\ persistent_tx_ctr_ok = 1) :=
  WL5_replay_krack_and_nonce_safety

theorem Obl_WL5_eapol_m3_first_accept
    (msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
      pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
      anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
      rfkill quarantined : Int)
    (h1 : inFix61 msg_kind) (h2 : inFix61 phase) (h3 : inFix61 desc_type) (h4 : inFix61 desc_ver)
    (h5 : inFix61 req_bit) (h6 : inFix61 err_bit) (h7 : inFix61 key_info_extra_zero)
    (h8 : inFix61 hdr_len_ok) (h9 : inFix61 pairwise) (h10 : inFix61 key_ack)
    (h11 : inFix61 key_mic) (h12 : inFix61 install_bit) (h13 : inFix61 secure_bit)
    (h14 : inFix61 enc_kd) (h15 : inFix61 attempt_eq) (h16 : inFix61 mic_ok)
    (h17 : inFix61 rsne_match) (h18 : inFix61 anonce_match) (h19 : inFix61 kde_valid)
    (h20 : inFix61 has_last_rc) (h21 : inFix61 rx_hi) (h22 : inFix61 rx_lo)
    (h23 : inFix61 last_hi) (h24 : inFix61 last_lo) (h25 : inFix61 ptk_installed)
    (h26 : inFix61 rfkill) (h27 : inFix61 quarantined)
    (hmk : msg_kind = 2) (hrc : has_last_rc = 0)
    (hok : os_net_wl_access_os_wl_eapol_rx_ok_typed msg_kind phase desc_type desc_ver req_bit err_bit
      key_info_extra_zero hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd
      attempt_eq mic_ok rsne_match anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo
      ptk_installed rfkill quarantined = true) :
    desc_type = 2 /\ desc_ver = 0 /\ key_info_extra_zero = 1 /\ hdr_len_ok = 1 /\
    attempt_eq = 1 /\ enc_kd = 1 /\ mic_ok = 1 /\ rsne_match = 1 /\ anonce_match = 1 /\
    kde_valid = 1 :=
  WL5_eapol_m3_first_accept msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero
    hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
    anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25
    h26 h27 hmk hrc hok

theorem Obl_WL5_eapol_gtk_first_accept
    (msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
      pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
      anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
      rfkill quarantined : Int)
    (h1 : inFix61 msg_kind) (h2 : inFix61 phase) (h3 : inFix61 desc_type) (h4 : inFix61 desc_ver)
    (h5 : inFix61 req_bit) (h6 : inFix61 err_bit) (h7 : inFix61 key_info_extra_zero)
    (h8 : inFix61 hdr_len_ok) (h9 : inFix61 pairwise) (h10 : inFix61 key_ack)
    (h11 : inFix61 key_mic) (h12 : inFix61 install_bit) (h13 : inFix61 secure_bit)
    (h14 : inFix61 enc_kd) (h15 : inFix61 attempt_eq) (h16 : inFix61 mic_ok)
    (h17 : inFix61 rsne_match) (h18 : inFix61 anonce_match) (h19 : inFix61 kde_valid)
    (h20 : inFix61 has_last_rc) (h21 : inFix61 rx_hi) (h22 : inFix61 rx_lo)
    (h23 : inFix61 last_hi) (h24 : inFix61 last_lo) (h25 : inFix61 ptk_installed)
    (h26 : inFix61 rfkill) (h27 : inFix61 quarantined)
    (hmk : msg_kind = 3) (hrc : has_last_rc = 0)
    (hok : os_net_wl_access_os_wl_eapol_rx_ok_typed msg_kind phase desc_type desc_ver req_bit err_bit
      key_info_extra_zero hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd
      attempt_eq mic_ok rsne_match anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo
      ptk_installed rfkill quarantined = true) :
    key_info_extra_zero = 1 /\ hdr_len_ok = 1 /\ ptk_installed = 1 /\ enc_kd = 1 /\
    mic_ok = 1 /\ kde_valid = 1 :=
  WL5_eapol_gtk_first_accept msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero
    hdr_len_ok pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
    anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25
    h26 h27 hmk hrc hok

theorem Obl_WL5_wpan_rx_first_accept
    (sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
      key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined : Int)
    (h1 : inFix61 sec_level) (h2 : inFix61 req_sec_level) (h3 : inFix61 mic_ok)
    (h4 : inFix61 has_rx_fc) (h5 : inFix61 rx_fc) (h6 : inFix61 last_rx_fc)
    (h7 : inFix61 persistent_rx_floor_ok) (h8 : inFix61 key_prov_ok) (h9 : inFix61 pan_match)
    (h10 : inFix61 peer_known) (h11 : inFix61 src_ipv6_match) (h12 : inFix61 rfkill)
    (h13 : inFix61 quarantined)
    (hfc : has_rx_fc = 0)
    (hok : os_net_wl_access_os_wl_wpan_rx_ok_typed sec_level req_sec_level mic_ok has_rx_fc rx_fc
      last_rx_fc persistent_rx_floor_ok key_prov_ok pan_match peer_known src_ipv6_match
      rfkill quarantined = true) :
    (req_sec_level = 6 \/ req_sec_level = 7) /\ sec_level = req_sec_level /\ mic_ok = 1 /\
    persistent_rx_floor_ok = 1 /\ src_ipv6_match = 1 :=
  WL5_wpan_rx_first_accept sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc
    persistent_rx_floor_ok key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hfc hok

theorem Obl_WL6_anti_tracking_address_hygiene :
    (∀ mac0 all_zero all_ff allow_hw_mac : Int,
      inFix61 mac0 -> inFix61 all_zero -> inFix61 all_ff -> inFix61 allow_hw_mac ->
      os_net_wl_access_os_wl_mac_addr_ok_typed mac0 all_zero all_ff allow_hw_mac = true ->
      0 <= mac0 /\ mac0 <= 255 /\ all_zero = 0 /\ all_ff = 0 /\
      aFxAndInt mac0 1 = 0 /\ (allow_hw_mac = 0 -> aFxAndInt mac0 3 = 2)) /\
    (∀ addr_hi addr_kind rand_valid allow_static last_rot_ms now_ms entropy_ok
        rfkill quarantined : Int,
      inFix61 addr_hi -> inFix61 addr_kind -> inFix61 rand_valid -> inFix61 allow_static ->
      inFix61 last_rot_ms -> inFix61 now_ms -> inFix61 entropy_ok -> inFix61 rfkill ->
      inFix61 quarantined ->
      os_net_wl_access_os_wl_ble_rpa_ok_typed addr_hi addr_kind rand_valid allow_static
        last_rot_ms now_ms entropy_ok rfkill quarantined = true ->
      0 <= addr_hi /\ addr_hi <= 255 /\ entropy_ok = 1 /\ rfkill = 0 /\ quarantined = 0 /\
      (allow_static = 0 ->
        addr_kind = 2 /\ aFxAndInt addr_hi 192 = 64 /\ rand_valid = 1 /\
        last_rot_ms <= now_ms /\ now_ms - last_rot_ms <= 900000) /\
      (allow_static = 1 ->
        addr_kind = 0 \/ (addr_kind = 1 /\ aFxAndInt addr_hi 192 = 192 /\ rand_valid = 1))) :=
  WL6_anti_tracking_address_hygiene

theorem Obl_WL7_phase_tx_cut_and_bidirectional_route_isolation :
    (∀ tx_phase cmd_class radio_state fw_qualified reset_inc_eq att_eq rf_ep_eq link_gen_eq
        link_up scan_permit_ok uses_entropy ent_restore_match ent_reseed_match len_ok
        term_latch quarantined : Int,
      inFix61 tx_phase -> inFix61 cmd_class -> inFix61 radio_state -> inFix61 fw_qualified ->
      inFix61 reset_inc_eq -> inFix61 att_eq -> inFix61 rf_ep_eq -> inFix61 link_gen_eq ->
      inFix61 link_up -> inFix61 scan_permit_ok -> inFix61 uses_entropy ->
      inFix61 ent_restore_match -> inFix61 ent_reseed_match -> inFix61 len_ok ->
      inFix61 term_latch -> inFix61 quarantined ->
      os_net_wl_access_os_wl_tx_emit_ok_typed tx_phase cmd_class radio_state fw_qualified
        reset_inc_eq att_eq rf_ep_eq link_gen_eq link_up scan_permit_ok uses_entropy
        ent_restore_match ent_reseed_match len_ok term_latch quarantined = true ->
      term_latch = 0 /\ quarantined = 0 /\ att_eq = 1 /\ len_ok = 1 /\
      (uses_entropy = 1 -> ent_restore_match = 1 /\ ent_reseed_match = 1) /\
      ((tx_phase = 0 /\ cmd_class = 6 /\ radio_state = 2 /\ fw_qualified = 0 /\ reset_inc_eq = 1) \/
       (tx_phase = 1 /\ 1 <= cmd_class /\ cmd_class <= 4 /\
        (cmd_class = 1 -> scan_permit_ok = 1) /\
        radio_state = 0 /\ fw_qualified = 1 /\ rf_ep_eq = 1 /\ link_gen_eq = 1) \/
       (tx_phase = 2 /\ cmd_class = 5 /\ radio_state = 0 /\ fw_qualified = 1 /\
        rf_ep_eq = 1 /\ link_gen_eq = 1 /\ link_up = 1))) /\
    (∀ ifc_owe ifc_wwan dir_inbound_new req_zone req_tls_mode : Int,
      inFix61 ifc_owe -> inFix61 ifc_wwan -> inFix61 dir_inbound_new ->
      inFix61 req_zone -> inFix61 req_tls_mode ->
      os_net_wl_access_os_wl_route_ifc_ok_typed ifc_owe ifc_wwan dir_inbound_new req_zone req_tls_mode = true ->
      0 <= req_zone /\ req_zone <= 3 /\ 0 <= req_tls_mode /\ req_tls_mode <= 3 /\
      ((ifc_owe = 1 \/ ifc_wwan = 1) ->
        dir_inbound_new = 0 /\ req_zone = 3 /\ req_tls_mode >= 1)) :=
  WL7_phase_tx_cut_and_bidirectional_route_isolation

theorem Obl_WL8_ble_cap_and_universal_egress_provenance
    (dir cap_active anc_alive boot_eq att_eq conn_eq sec_gen_eq db_eq owner_eq gen_eq
      slot_ep_eq req_match now_ms lease_exp enc_link enc_key_size link_sec cap_min_sec
      op_bit cap_ops svc_match mtu cap_max_mtu bytes_used req_len byte_quota
      dom_hwm dom_fhwm dom_sinks rfkill quarantined : Int)
    (h1 : inFix61 dir) (h2 : inFix61 cap_active) (h3 : inFix61 anc_alive) (h4 : inFix61 boot_eq)
    (h5 : inFix61 att_eq) (h6 : inFix61 conn_eq) (h7 : inFix61 sec_gen_eq) (h8 : inFix61 db_eq)
    (h9 : inFix61 owner_eq) (h10 : inFix61 gen_eq) (h11 : inFix61 slot_ep_eq)
    (h12 : inFix61 req_match) (h13 : inFix61 now_ms) (h14 : inFix61 lease_exp)
    (h15 : inFix61 enc_link) (h16 : inFix61 enc_key_size) (h17 : inFix61 link_sec)
    (h18 : inFix61 cap_min_sec) (h19 : inFix61 op_bit) (h20 : inFix61 cap_ops)
    (h21 : inFix61 svc_match) (h22 : inFix61 mtu) (h23 : inFix61 cap_max_mtu)
    (h24 : inFix61 bytes_used) (h25 : inFix61 req_len) (h26 : inFix61 byte_quota)
    (h27 : inFix61 dom_hwm) (h28 : inFix61 dom_fhwm) (h29 : inFix61 dom_sinks)
    (h30 : inFix61 rfkill) (h31 : inFix61 quarantined)
    (hok : os_net_wl_access_os_wl_ble_att_ok_typed dir cap_active anc_alive boot_eq att_eq conn_eq
      sec_gen_eq db_eq owner_eq gen_eq slot_ep_eq req_match now_ms lease_exp enc_link
      enc_key_size link_sec cap_min_sec op_bit cap_ops svc_match mtu cap_max_mtu bytes_used
      req_len byte_quota dom_hwm dom_fhwm dom_sinks rfkill quarantined = true) :
    (dir = 1 \/ dir = 2) /\ cap_active = 1 /\ anc_alive = 1 /\ boot_eq = 1 /\ att_eq = 1 /\
    conn_eq = 1 /\ sec_gen_eq = 1 /\ db_eq = 1 /\ owner_eq = 1 /\ gen_eq = 1 /\ slot_ep_eq = 1 /\
    (dir = 2 -> req_match = 1) /\
    (lease_exp = 0 \/ (1 <= now_ms /\ now_ms <= lease_exp)) /\
    enc_link = 1 /\ enc_key_size = 16 /\ cap_min_sec = 4 /\ link_sec >= 4 /\
    aFxAndInt cap_ops op_bit = op_bit /\ svc_match = 1 /\
    23 <= mtu /\ mtu <= cap_max_mtu /\ cap_max_mtu <= 517 /\
    0 <= req_len /\ bytes_used + req_len <= byte_quota /\
    (dir = 1 -> dom_hwm <= 1 /\ dom_fhwm <= 1 /\ aFxAndInt dom_sinks 16 = 16) /\
    rfkill = 0 /\ quarantined = 0 :=
  WL8_ble_cap_and_universal_egress_provenance dir cap_active anc_alive boot_eq att_eq conn_eq
    sec_gen_eq db_eq owner_eq gen_eq slot_ep_eq req_match now_ms lease_exp enc_link enc_key_size
    link_sec cap_min_sec op_bit cap_ops svc_match mtu cap_max_mtu bytes_used req_len byte_quota
    dom_hwm dom_fhwm dom_sinks rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25
    h26 h27 h28 h29 h30 h31 hok

theorem Obl_WL9_6lowpan_frag1_first_uncompressed
    (is_new_slot slot_count dgram_size frag_off frag_len is_frag1 overlap stateless_ok
      udp_csum_elided now_ms slot_exp_ms rfkill quarantined : Int)
    (h1 : inFix61 is_new_slot) (h2 : inFix61 slot_count) (h3 : inFix61 dgram_size)
    (h4 : inFix61 frag_off) (h5 : inFix61 frag_len) (h6 : inFix61 is_frag1)
    (h7 : inFix61 overlap) (h8 : inFix61 stateless_ok) (h9 : inFix61 udp_csum_elided)
    (h10 : inFix61 now_ms) (h11 : inFix61 slot_exp_ms) (h12 : inFix61 rfkill)
    (h13 : inFix61 quarantined)
    (hok : os_net_wl_access_os_wl_6lo_frag_ok_typed is_new_slot slot_count dgram_size frag_off
      frag_len is_frag1 overlap stateless_ok udp_csum_elided now_ms slot_exp_ms
      rfkill quarantined = true) :
    40 <= dgram_size /\ dgram_size <= 1280 /\ 0 <= slot_count /\ slot_count <= 4 /\
    (is_new_slot = 1 -> is_frag1 = 1 /\ slot_count < 4) /\
    0 <= frag_off /\ frag_off < dgram_size /\
    ((is_frag1 = 1 /\ frag_off = 0) \/ (is_frag1 = 0 /\ aFxAndInt frag_off 7 = 0)) /\
    1 <= frag_len /\ frag_off + frag_len <= dgram_size /\
    overlap = 0 /\ stateless_ok = 1 /\ udp_csum_elided = 0 /\
    now_ms <= slot_exp_ms /\ rfkill = 0 /\ quarantined = 0 :=
  WL9_6lowpan_frag1_first_uncompressed is_new_slot slot_count dgram_size frag_off frag_len
    is_frag1 overlap stateless_ok udp_csum_elided now_ms slot_exp_ms rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hok

theorem Obl_WL10_wwan_mbim_positive_roaming_and_quota
    (apn_match basic_connect_cid reg_state roaming_allowed roaming_consent plmn_consent_match
      reg_gen_eq pdn_gen_eq pkt_family_ok bytes_used pkt_len metered_quota mtu
      rfkill quarantined : Int)
    (h1 : inFix61 apn_match) (h2 : inFix61 basic_connect_cid) (h3 : inFix61 reg_state)
    (h4 : inFix61 roaming_allowed) (h5 : inFix61 roaming_consent)
    (h6 : inFix61 plmn_consent_match) (h7 : inFix61 reg_gen_eq) (h8 : inFix61 pdn_gen_eq)
    (h9 : inFix61 pkt_family_ok) (h10 : inFix61 bytes_used) (h11 : inFix61 pkt_len)
    (h12 : inFix61 metered_quota) (h13 : inFix61 mtu) (h14 : inFix61 rfkill)
    (h15 : inFix61 quarantined)
    (hok : os_net_wl_access_os_wl_wwan_pdn_ok_typed apn_match basic_connect_cid reg_state
      roaming_allowed roaming_consent plmn_consent_match reg_gen_eq pdn_gen_eq pkt_family_ok
      bytes_used pkt_len metered_quota mtu rfkill quarantined = true) :
    apn_match = 1 /\ basic_connect_cid = 1 /\ reg_gen_eq = 1 /\ pdn_gen_eq = 1 /\
    pkt_family_ok = 1 /\ (reg_state = 3 \/ reg_state = 4 \/ reg_state = 5) /\
    ((reg_state = 4 \/ reg_state = 5) ->
      roaming_allowed = 1 /\ roaming_consent = 1 /\ plmn_consent_match = 1) /\
    1 <= pkt_len /\ bytes_used + pkt_len <= metered_quota /\
    1280 <= mtu /\ mtu <= 1500 /\ rfkill = 0 /\ quarantined = 0 :=
  WL10_wwan_mbim_positive_roaming_and_quota apn_match basic_connect_cid reg_state roaming_allowed
    roaming_consent plmn_consent_match reg_gen_eq pdn_gen_eq pkt_family_ok bytes_used pkt_len
    metered_quota mtu rfkill quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 hok

theorem Obl_WL11_firmware_reset_bound_modes
    (fw_mode qual_host_lock qual_onboard_signed fw_match fw_len fw_max hash_match immutable_buf
      bus_unreleased upload_lock_done attested_match reset_inc_eq radio_state term_latch
      quarantined : Int)
    (h1 : inFix61 fw_mode) (h2 : inFix61 qual_host_lock) (h3 : inFix61 qual_onboard_signed)
    (h4 : inFix61 fw_match) (h5 : inFix61 fw_len) (h6 : inFix61 fw_max)
    (h7 : inFix61 hash_match) (h8 : inFix61 immutable_buf) (h9 : inFix61 bus_unreleased)
    (h10 : inFix61 upload_lock_done) (h11 : inFix61 attested_match) (h12 : inFix61 reset_inc_eq)
    (h13 : inFix61 radio_state) (h14 : inFix61 term_latch) (h15 : inFix61 quarantined)
    (hok : os_net_wl_access_os_wl_fw_stage_ok_typed fw_mode qual_host_lock qual_onboard_signed
      fw_match fw_len fw_max hash_match immutable_buf bus_unreleased upload_lock_done
      attested_match reset_inc_eq radio_state term_latch quarantined = true) :
    fw_match = 1 /\ reset_inc_eq = 1 /\ 1 <= fw_len /\ fw_len <= fw_max /\
    fw_max <= 4194304 /\ radio_state = 2 /\ term_latch = 0 /\ quarantined = 0 /\
    ((fw_mode = 1 /\ qual_host_lock = 1 /\ hash_match = 1 /\ immutable_buf = 1 /\
      bus_unreleased = 1 /\ upload_lock_done = 1) \/
     (fw_mode = 2 /\ qual_onboard_signed = 1 /\ attested_match = 1)) :=
  WL11_firmware_reset_bound_modes fw_mode qual_host_lock qual_onboard_signed fw_match fw_len
    fw_max hash_match immutable_buf bus_unreleased upload_lock_done attested_match reset_inc_eq
    radio_state term_latch quarantined
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 hok

theorem Obl_WL12_policy_profile_matrix
    (profile_id wl_flags : Int)
    (h1 : inFix61 profile_id) (h2 : inFix61 wl_flags)
    (hok : os_net_wl_access_os_wl_profile_matrix_ok_typed profile_id wl_flags = true) :
    0 <= profile_id /\ profile_id <= 9 /\ 0 <= wl_flags /\ wl_flags <= 15 /\
    (profile_id <= 4 -> wl_flags = 0) :=
  WL12_policy_profile_matrix profile_id wl_flags h1 h2 hok

-- ===========================================================================
-- 2. Accepting and 1-Field-Mutated Rejecting Witnesses for All 23 Roots
-- ===========================================================================

-- R01: os_wl_valid_id_p
theorem Witness_R01_accept :
    os_net_wl_access_os_wl_valid_id_p_typed 1 = true := by decide

theorem Witness_R01_reject :
    os_net_wl_access_os_wl_valid_id_p_typed 0 = false := by decide

-- R02: os_wl_valid_ts_p
theorem Witness_R02_accept :
    os_net_wl_access_os_wl_valid_ts_p_typed 0 = true := by decide

theorem Witness_R02_reject :
    os_net_wl_access_os_wl_valid_ts_p_typed (-1) = false := by decide

-- R03: os_wl_flag_p
theorem Witness_R03_accept :
    os_net_wl_access_os_wl_flag_p_typed 1 = true := by decide

theorem Witness_R03_reject :
    os_net_wl_access_os_wl_flag_p_typed 2 = false := by decide

-- R04: os_wl_lease_ok
theorem Witness_R04_accept :
    os_net_wl_access_os_wl_lease_ok_typed 100 200 = true := by decide

theorem Witness_R04_reject :
    os_net_wl_access_os_wl_lease_ok_typed 201 200 = false := by decide

-- R05: os_wl_rfkill_clear_p
theorem Witness_R05_accept :
    os_net_wl_access_os_wl_rfkill_clear_p_typed 0 0 0 0 = true := by decide

theorem Witness_R05_reject :
    os_net_wl_access_os_wl_rfkill_clear_p_typed 1 0 0 0 = false := by decide

-- R06: os_wl_driver_role_ok
theorem Witness_R06_accept :
    os_net_wl_access_os_wl_driver_role_ok_typed 42 0 0 0 0 1 = true := by decide

theorem Witness_R06_reject :
    os_net_wl_access_os_wl_driver_role_ok_typed 1 0 0 0 0 1 = false := by decide

-- R07: os_wl_fw_stage_ok
theorem Witness_R07_accept :
    os_net_wl_access_os_wl_fw_stage_ok_typed 1 1 0 1 1024 4096 1 1 1 1 0 1 2 0 0 = true := by decide

theorem Witness_R07_reject :
    os_net_wl_access_os_wl_fw_stage_ok_typed 1 1 0 1 1024 4096 1 1 1 1 0 1 0 0 0 = false := by decide

-- R08: os_wl_scan_admit_ok
theorem Witness_R08_accept :
    os_net_wl_access_os_wl_scan_admit_ok_typed
      1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 100 200 2 1 0 0 0 0 = true := by decide

theorem Witness_R08_reject :
    os_net_wl_access_os_wl_scan_admit_ok_typed
      1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 100 200 2 1 0 0 1 0 = false := by decide

-- R09: os_wl_scan_deliver_ok
theorem Witness_R09_accept :
    os_net_wl_access_os_wl_scan_deliver_ok_typed
      1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 100 200 2 1 0 0 3 1 0 0 = true := by decide

theorem Witness_R09_reject :
    os_net_wl_access_os_wl_scan_deliver_ok_typed
      1 1 2 2 3 3 4 4 5 5 6 6 7 7 8 8 9 9 10 10 100 200 2 1 0 0 3 4 0 0 = false := by decide

-- R10: os_wl_mac_addr_ok
theorem Witness_R10_accept :
    os_net_wl_access_os_wl_mac_addr_ok_typed 2 0 0 0 = true := by decide

theorem Witness_R10_reject :
    os_net_wl_access_os_wl_mac_addr_ok_typed 0 0 0 0 = false := by decide

-- R11: os_wl_wifi_auth_ok
theorem Witness_R11_accept :
    os_net_wl_access_os_wl_wifi_auth_ok_typed 1 8 1 126 1 1 4 4 6 0 1 1 0 0 = true := by decide

theorem Witness_R11_reject :
    os_net_wl_access_os_wl_wifi_auth_ok_typed 1 8 1 126 0 1 4 4 6 0 1 1 0 0 = false := by decide

-- R12: os_wl_eapol_rx_ok
theorem Witness_R12_accept :
    os_net_wl_access_os_wl_eapol_rx_ok_typed
      2 2 2 0 0 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 2 0 1 0 0 0 = true := by decide

theorem Witness_R12_reject :
    os_net_wl_access_os_wl_eapol_rx_ok_typed
      2 2 2 0 0 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 1 0 1 0 0 0 = false := by decide

-- R13: os_wl_key_install_ok
theorem Witness_R13_accept :
    os_net_wl_access_os_wl_key_install_ok_typed 1 16 1 0 1 1 0 0 = true := by decide

theorem Witness_R13_reject :
    os_net_wl_access_os_wl_key_install_ok_typed 1 16 1 1 1 1 0 0 = false := by decide

-- R14: os_wl_ble_rpa_ok
theorem Witness_R14_accept :
    os_net_wl_access_os_wl_ble_rpa_ok_typed 64 2 1 0 1000 5000 1 0 0 = true := by decide

theorem Witness_R14_reject :
    os_net_wl_access_os_wl_ble_rpa_ok_typed 64 2 1 0 1000 901001 1 0 0 = false := by decide

-- R15: os_wl_ble_pair_ok
theorem Witness_R15_accept :
    os_net_wl_access_os_wl_ble_pair_ok_typed 1 1 0 16 16 1 1 1 1 1 0 0 1 = true := by decide

theorem Witness_R15_reject :
    os_net_wl_access_os_wl_ble_pair_ok_typed 1 1 0 7 16 1 1 1 1 1 0 0 1 = false := by decide

-- R16: os_wl_ble_att_ok
theorem Witness_R16_accept :
    os_net_wl_access_os_wl_ble_att_ok_typed
      1 1 1 1 1 1 1 1 1 1 1 1 100 200 1 16 4 4 1 31 1 23 517 10 20 100 1 1 16 0 0 = true := by decide

theorem Witness_R16_reject :
    os_net_wl_access_os_wl_ble_att_ok_typed
      1 1 1 1 1 1 1 1 1 1 1 1 100 200 1 16 4 4 1 31 1 23 517 10 20 100 2 1 16 0 0 = false := by decide

-- R17: os_wl_wpan_tx_ok
theorem Witness_R17_accept :
    os_net_wl_access_os_wl_wpan_tx_ok_typed 6 6 100 1 1 1 1 0 0 = true := by decide

theorem Witness_R17_reject :
    os_net_wl_access_os_wl_wpan_tx_ok_typed 6 6 4294967294 1 1 1 1 0 0 = false := by decide

-- R18: os_wl_wpan_rx_ok
theorem Witness_R18_accept :
    os_net_wl_access_os_wl_wpan_rx_ok_typed 6 6 1 1 10 9 1 1 1 1 1 0 0 = true := by decide

theorem Witness_R18_reject :
    os_net_wl_access_os_wl_wpan_rx_ok_typed 6 6 1 1 9 9 1 1 1 1 1 0 0 = false := by decide

-- R19: os_wl_6lo_frag_ok
theorem Witness_R19_accept :
    os_net_wl_access_os_wl_6lo_frag_ok_typed 1 0 128 0 64 1 0 1 0 100 200 0 0 = true := by decide

theorem Witness_R19_reject :
    os_net_wl_access_os_wl_6lo_frag_ok_typed 1 0 128 0 64 0 0 1 0 100 200 0 0 = false := by decide

-- R20: os_wl_wwan_pdn_ok
theorem Witness_R20_accept :
    os_net_wl_access_os_wl_wwan_pdn_ok_typed 1 1 3 0 0 0 1 1 1 100 50 1000 1280 0 0 = true := by decide

theorem Witness_R20_reject :
    os_net_wl_access_os_wl_wwan_pdn_ok_typed 1 1 4 0 0 0 1 1 1 100 50 1000 1280 0 0 = false := by decide

-- R21: os_wl_route_ifc_ok
theorem Witness_R21_accept :
    os_net_wl_access_os_wl_route_ifc_ok_typed 1 0 0 3 1 = true := by decide

theorem Witness_R21_reject :
    os_net_wl_access_os_wl_route_ifc_ok_typed 1 0 1 3 1 = false := by decide

-- R22: os_wl_tx_emit_ok
theorem Witness_R22_accept :
    os_net_wl_access_os_wl_tx_emit_ok_typed 1 1 0 1 1 1 1 1 0 1 1 1 1 1 0 0 = true := by decide

theorem Witness_R22_reject :
    os_net_wl_access_os_wl_tx_emit_ok_typed 1 1 0 1 1 1 1 1 0 0 1 1 1 1 0 0 = false := by decide

-- R23: os_wl_profile_matrix_ok
theorem Witness_R23_accept :
    os_net_wl_access_os_wl_profile_matrix_ok_typed 4 0 = true := by decide

theorem Witness_R23_reject :
    os_net_wl_access_os_wl_profile_matrix_ok_typed 4 1 = false := by decide

end OsNetWlObligations

#print axioms OsNetWlObligations.Obl_WL1_no_downgrade_floor
#print axioms OsNetWlObligations.Obl_WL2_scan_indicator_and_privacy
#print axioms OsNetWlObligations.Obl_WL3_rfkill_total_dominance
#print axioms OsNetWlObligations.Obl_WL4_driver_role_and_key_confinement
#print axioms OsNetWlObligations.Obl_WL5_replay_krack_and_nonce_safety
#print axioms OsNetWlObligations.Obl_WL5_eapol_m3_first_accept
#print axioms OsNetWlObligations.Obl_WL5_eapol_gtk_first_accept
#print axioms OsNetWlObligations.Obl_WL5_wpan_rx_first_accept
#print axioms OsNetWlObligations.Obl_WL6_anti_tracking_address_hygiene
#print axioms OsNetWlObligations.Obl_WL7_phase_tx_cut_and_bidirectional_route_isolation
#print axioms OsNetWlObligations.Obl_WL8_ble_cap_and_universal_egress_provenance
#print axioms OsNetWlObligations.Obl_WL9_6lowpan_frag1_first_uncompressed
#print axioms OsNetWlObligations.Obl_WL10_wwan_mbim_positive_roaming_and_quota
#print axioms OsNetWlObligations.Obl_WL11_firmware_reset_bound_modes
#print axioms OsNetWlObligations.Obl_WL12_policy_profile_matrix
#print axioms OsNetWlObligations.Witness_R01_accept
#print axioms OsNetWlObligations.Witness_R01_reject
#print axioms OsNetWlObligations.Witness_R02_accept
#print axioms OsNetWlObligations.Witness_R02_reject
#print axioms OsNetWlObligations.Witness_R03_accept
#print axioms OsNetWlObligations.Witness_R03_reject
#print axioms OsNetWlObligations.Witness_R04_accept
#print axioms OsNetWlObligations.Witness_R04_reject
#print axioms OsNetWlObligations.Witness_R05_accept
#print axioms OsNetWlObligations.Witness_R05_reject
#print axioms OsNetWlObligations.Witness_R06_accept
#print axioms OsNetWlObligations.Witness_R06_reject
#print axioms OsNetWlObligations.Witness_R07_accept
#print axioms OsNetWlObligations.Witness_R07_reject
#print axioms OsNetWlObligations.Witness_R08_accept
#print axioms OsNetWlObligations.Witness_R08_reject
#print axioms OsNetWlObligations.Witness_R09_accept
#print axioms OsNetWlObligations.Witness_R09_reject
#print axioms OsNetWlObligations.Witness_R10_accept
#print axioms OsNetWlObligations.Witness_R10_reject
#print axioms OsNetWlObligations.Witness_R11_accept
#print axioms OsNetWlObligations.Witness_R11_reject
#print axioms OsNetWlObligations.Witness_R12_accept
#print axioms OsNetWlObligations.Witness_R12_reject
#print axioms OsNetWlObligations.Witness_R13_accept
#print axioms OsNetWlObligations.Witness_R13_reject
#print axioms OsNetWlObligations.Witness_R14_accept
#print axioms OsNetWlObligations.Witness_R14_reject
#print axioms OsNetWlObligations.Witness_R15_accept
#print axioms OsNetWlObligations.Witness_R15_reject
#print axioms OsNetWlObligations.Witness_R16_accept
#print axioms OsNetWlObligations.Witness_R16_reject
#print axioms OsNetWlObligations.Witness_R17_accept
#print axioms OsNetWlObligations.Witness_R17_reject
#print axioms OsNetWlObligations.Witness_R18_accept
#print axioms OsNetWlObligations.Witness_R18_reject
#print axioms OsNetWlObligations.Witness_R19_accept
#print axioms OsNetWlObligations.Witness_R19_reject
#print axioms OsNetWlObligations.Witness_R20_accept
#print axioms OsNetWlObligations.Witness_R20_reject
#print axioms OsNetWlObligations.Witness_R21_accept
#print axioms OsNetWlObligations.Witness_R21_reject
#print axioms OsNetWlObligations.Witness_R22_accept
#print axioms OsNetWlObligations.Witness_R22_reject
#print axioms OsNetWlObligations.Witness_R23_accept
#print axioms OsNetWlObligations.Witness_R23_reject
