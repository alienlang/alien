-- @alien-proof: extracted
/-
  OsNetWlSafety: universal Lean 4 safety theorems (WL1..WL12 + WL5 first-accept companions)
  of the AlienOS Wireless decision kernel, proved directly over the `_typed` companions of
  the mechanically extracted OsNetWlExtracted.
  Every theorem carries an explicit inFix61 hypothesis on every Int parameter.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetWlExtracted

open AlienPrelude

namespace OsNetWlSafety

open OsNetWlExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-- 61-bit fixnum range of every Int parameter of the extracted kernel. -/
def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

-- ===========================================================================
-- 1. Fixnum wrap, literal reduction, and boolean flattening helpers
-- ===========================================================================

private theorem W {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h
  unfold aFxWrap aFxModVal aFxHalf
  dsimp only
  by_cases hge : 0 <= n
  · have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]
    split
    · omega
    · rfl
  · have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 = n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [← h1]
      exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]
    split
    · omega
    · omega

private theorem and_fix (a b : Int) : inFix61 (aFxAndInt a b) := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf inFix61
  dsimp only
  have h1 : 0 <= Int.emod (Int.ofNat ((Int.emod a 2305843009213693952).toNat &&&
      (Int.emod b 2305843009213693952).toNat)) 2305843009213693952 :=
    Int.emod_nonneg _ (by decide)
  have h2 : Int.emod (Int.ofNat ((Int.emod a 2305843009213693952).toNat &&&
      (Int.emod b 2305843009213693952).toNat)) 2305843009213693952 < 2305843009213693952 :=
    Int.emod_lt_of_pos _ (by decide)
  split <;> omega

private theorem W_and (a b : Int) : aFxWrap (aFxAndInt a b) = aFxAndInt a b := W (and_fix a b)

private theorem W_sub {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hd : inFix61 (a - b)) :
    aFxWrap (aFxSubInt a b) = a - b := by
  unfold aFxSubInt
  rw [W ha, W hb, W hd, W hd]

private theorem and_60_eq_zero {x : Int} (h1 : 1 <= x) (h2 : x <= 3) : aFxAndInt x 60 = 0 := by
  have hx : x = 1 \/ x = 2 \/ x = 3 := by omega
  rcases hx with rfl | rfl | rfl <;> decide

private theorem dite_const_false_eq_true {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then e else false) = true) <-> (p /\ e = true) := by
  by_cases hp : p <;> simp [hp]

private theorem dite_const_false_eq_false {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then e else false) = false) <-> (p -> e = false) := by
  by_cases hp : p <;> simp [hp]

private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w1 : aFxWrap 1 = 1 := rfl
private theorem w2 : aFxWrap 2 = 2 := rfl
private theorem w3 : aFxWrap 3 = 3 := rfl
private theorem w4 : aFxWrap 4 = 4 := rfl
private theorem w5 : aFxWrap 5 = 5 := rfl
private theorem w6 : aFxWrap 6 = 6 := rfl
private theorem w7 : aFxWrap 7 = 7 := rfl
private theorem w8 : aFxWrap 8 = 8 := rfl
private theorem w9 : aFxWrap 9 = 9 := rfl
private theorem w15 : aFxWrap 15 = 15 := rfl
private theorem w16 : aFxWrap 16 = 16 := rfl
private theorem w17 : aFxWrap 17 = 17 := rfl
private theorem w18 : aFxWrap 18 = 18 := rfl
private theorem w23 : aFxWrap 23 = 23 := rfl
private theorem w31 : aFxWrap 31 = 31 := rfl
private theorem w40 : aFxWrap 40 = 40 := rfl
private theorem w63 : aFxWrap 63 = 63 := rfl
private theorem w64 : aFxWrap 64 = 64 := rfl
private theorem w126 : aFxWrap 126 = 126 := rfl
private theorem w192 : aFxWrap 192 = 192 := rfl
private theorem w255 : aFxWrap 255 = 255 := rfl
private theorem w517 : aFxWrap 517 = 517 := rfl
private theorem w1280 : aFxWrap 1280 = 1280 := rfl
private theorem w1500 : aFxWrap 1500 = 1500 := rfl
private theorem w900000 : aFxWrap 900000 = 900000 := rfl
private theorem w4194304 : aFxWrap 4194304 = 4194304 := rfl
private theorem w4294967294 : aFxWrap 4294967294 = 4294967294 := rfl
private theorem w4294967295 : aFxWrap 4294967295 = 4294967295 := rfl
private theorem w4503599627370495 : aFxWrap 4503599627370495 = 4503599627370495 := rfl

-- ===========================================================================
-- 2. WL1..WL12 Safety Theorems (+ WL5 first-accept companions)
-- ===========================================================================

/-- WL1: Cryptographic floor and no-downgrade invariant across Wi-Fi, BLE pairing, and 802.15.4 WPAN. -/
theorem WL1_no_downgrade_floor :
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
      src_ipv6_match = 1 /\ rfkill = 0 /\ quarantined = 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro auth_mode akm rsnxe_h2e sae_status mfpr mfpc pw_cipher grp_cipher bip_cipher
      owe_transition qual_ext_auth entropy_ok rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 hok
    unfold os_net_wl_access_os_wl_wifi_auth_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
      W h8, W h9, W h10, W h11, W h12, W h13, W h14, w0, w1, w2, w4, w6, w8, w18, w126,
      Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega
  · intro sc_flag mitm_flag bonding_flag key_size hci_key_size pubkey_on_curve peer_x_diff
      dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hok
    unfold os_net_wl_access_os_wl_ble_pair_ok_typed at hok
    simp only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9, W h10, W h11, W h12, W h13,
      w0, w1, w16, Bool.and_eq_true, decide_eq_true_eq] at hok
    omega
  · intro sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 h9 hok
    unfold os_net_wl_access_os_wl_wpan_tx_ok_typed at hok
    simp only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9,
      w0, w1, w6, w7, w4294967294, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega
  · intro sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
      key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hok
    unfold os_net_wl_access_os_wl_wpan_rx_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
      W h8, W h9, W h10, W h11, W h12, W h13, w0, w1, w6, w7, w4294967295,
      dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega

/-- WL2: Wireless scan admission and result delivery require live epoch/owner binding, indicator proof, and privacy sink confinement. -/
theorem WL2_scan_indicator_and_privacy :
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
      rfkill = 0 /\ quarantined = 0) := by
  refine ⟨?_, ?_⟩
  · intro boot live_boot radio live_radio att live_att pgen live_pgen sess live_sess
      sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
      led_class led_hw_qual led_rb ui_ind rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 hok
    unfold os_net_wl_access_os_wl_scan_admit_ok_typed at hok
    simp only [os_net_wl_access_os_wl_valid_id_p_typed, os_net_wl_access_os_wl_valid_ts_p_typed,
      os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9,
      W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20, W h21, W h22,
      W h23, W h24, w0, w1, w2, w4503599627370495, dite_const_false_eq_true, Bool.and_eq_true,
      Bool.or_eq_true, decide_eq_true_eq] at hok
    omega
  · intro t_boot live_boot t_radio live_radio t_att live_att t_rpep live_rpep t_pgen live_pgen
      t_sess live_sess t_sep live_sep t_dep live_dep t_owner live_owner t_ogen live_ogen
      now_ms exp_ms led_class led_hw_qual led_rb ui_ind out_cls out_sinks rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20
      h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 hok
    unfold os_net_wl_access_os_wl_scan_deliver_ok_typed at hok
    simp only [os_net_wl_access_os_wl_valid_id_p_typed, os_net_wl_access_os_wl_valid_ts_p_typed,
      os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9,
      W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20, W h21, W h22,
      W h23, W h24, W h25, W h26, W h27, W h28, W h29, W h30, w0, w1, w2, w3, w4503599627370495,
      dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    have hs1 : 1 <= out_sinks := by omega
    have hs3 : out_sinks <= 3 := by omega
    have hs60 : aFxAndInt out_sinks 60 = 0 := and_60_eq_zero hs1 hs3
    simp only [hs60, true_and]
    omega

/-- WL3: RFKILL, radio-state, quarantine, and termination-latch dominance over all 15 gated roots. -/
theorem WL3_rfkill_total_dominance :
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
        bytes_used pkt_len metered_quota mtu rfkill quarantined = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro global_rfkill radio_state quarantined term_latch h1 h2 h3 h4 hkill
    unfold os_net_wl_access_os_wl_rfkill_clear_p_typed
    simp only [W h1, W h2, W h3, W h4, w0, w3, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ hr hs hq ht
    rcases hkill with h | h | h | h
    · omega
    · simp [hs] at h
    · omega
    · omega
  · intro fw_mode qual_host_lock qual_onboard_signed fw_match fw_len fw_max hash_match immutable_buf
      bus_unreleased upload_lock_done attested_match reset_inc_eq radio_state term_latch quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 hkill
    unfold os_net_wl_access_os_wl_fw_stage_ok_typed
    simp only [dite_const_false_eq_false]
    intro _ _ _ _ _ _ _ _ _ _ _ _ hr ht hq
    rw [W h13, w2] at hr
    rw [W h14, w0] at ht
    rw [W h15, w0] at hq
    rcases hkill with h | h | h
    · simp [hr] at h
    · omega
    · omega
  · intro tx_phase cmd_class radio_state fw_qualified reset_inc_eq att_eq rf_ep_eq link_gen_eq
      link_up scan_permit_ok uses_entropy ent_restore_match ent_reseed_match len_ok
      term_latch quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 hkill
    unfold os_net_wl_access_os_wl_tx_emit_ok_typed
    simp only [W h1, W h3, W h4, W h5, W h15, W h16, w0, w1, w2, dite_const_false_eq_false]
    intro _ _ _ _ _ _ _ _ _ _ _ ht hq _ _ _
    rcases hkill with h | h | ⟨hp0, hbad0⟩ | ⟨hp12, hbad12⟩
    · omega
    · omega
    · simp only [hp0, Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
      refine ⟨⟨?_, ?_⟩, ?_⟩
      · rcases hbad0 with hr2 | hfw | hri
        · left; left; right; intro heq; simp [heq] at hr2
        · left; right; intro heq; simp [heq] at hfw
        · right; omega
      · left; left; left; left; left; left; left; omega
      · left; left; left; left; left; left; omega
    · simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
      refine ⟨⟨?_, ?_⟩, ?_⟩
      · left; left; left; left; omega
      · rcases hbad12 with hr0 | hfw0
        · left; left; left; right; intro heq; simp [heq] at hr0
        · left; left; right; omega
      · rcases hbad12 with hr0 | hfw0
        · left; left; left; left; right; intro heq; simp [heq] at hr0
        · left; left; left; right; omega
  · intro boot live_boot radio live_radio att live_att pgen live_pgen sess live_sess
      sep live_sep rpep live_rpep dep live_dep now_ms exp_ms
      led_class led_hw_qual led_rb ui_ind rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 hkill
    unfold os_net_wl_access_os_wl_scan_admit_ok_typed
    simp only [W h23, W h24, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega
  · intro t_boot live_boot t_radio live_radio t_att live_att t_rpep live_rpep t_pgen live_pgen
      t_sess live_sess t_sep live_sep t_dep live_dep t_owner live_owner t_ogen live_ogen
      now_ms exp_ms led_class led_hw_qual led_rb ui_ind out_cls out_sinks rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20
      h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 hkill
    unfold os_net_wl_access_os_wl_scan_deliver_ok_typed
    simp only [W h29, W h30, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega
  · intro auth_mode akm rsnxe_h2e sae_status mfpr mfpc pw_cipher grp_cipher bip_cipher
      owe_transition qual_ext_auth entropy_ok rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 hkill
    unfold os_net_wl_access_os_wl_wifi_auth_ok_typed
    simp only [W h13, W h14, w0]
    rcases hkill with h | h <;> simp [h]
  · intro msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
      pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
      anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
      rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24
      h25 h26 h27 hkill
    unfold os_net_wl_access_os_wl_eapol_rx_ok_typed
    simp only [dite_const_false_eq_false]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    rw [W h26, w0] at hr
    rw [W h27, w0] at hq
    omega
  · intro key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 hkill
    unfold os_net_wl_access_os_wl_key_install_ok_typed
    simp only [W h7, W h8, w0]
    rcases hkill with h | h <;> simp [h]
  · intro addr_hi addr_kind rand_valid allow_static last_rot_ms now_ms entropy_ok
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 h9 hkill
    unfold os_net_wl_access_os_wl_ble_rpa_ok_typed
    simp only [dite_const_false_eq_false]
    intro _ _ _ _ _ _ _ _ _ hr hq
    rw [W h8, w0] at hr
    rw [W h9, w0] at hq
    omega
  · intro sc_flag mitm_flag bonding_flag key_size hci_key_size pubkey_on_curve peer_x_diff
      dhkey_nonzero consent_ok peer_eb_ok rfkill quarantined entropy_ok
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hkill
    unfold os_net_wl_access_os_wl_ble_pair_ok_typed
    simp only [W h11, W h12, w0]
    rcases hkill with h | h <;> simp [h]
  · intro dir cap_active anc_alive boot_eq att_eq conn_eq sec_gen_eq db_eq owner_eq gen_eq
      slot_ep_eq req_match now_ms lease_exp enc_link enc_key_size link_sec cap_min_sec
      op_bit cap_ops svc_match mtu cap_max_mtu bytes_used req_len byte_quota
      dom_hwm dom_fhwm dom_sinks rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20
      h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 h31 hkill
    unfold os_net_wl_access_os_wl_ble_att_ok_typed
    simp only [W h30, W h31, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega
  · intro sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 h9 hkill
    unfold os_net_wl_access_os_wl_wpan_tx_ok_typed
    simp only [W h8, W h9, w0]
    rcases hkill with h | h <;> simp [h]
  · intro sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
      key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hkill
    unfold os_net_wl_access_os_wl_wpan_rx_ok_typed
    simp only [W h12, W h13, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega
  · intro is_new_slot slot_count dgram_size frag_off frag_len is_frag1 overlap stateless_ok
      udp_csum_elided now_ms slot_exp_ms rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hkill
    unfold os_net_wl_access_os_wl_6lo_frag_ok_typed
    simp only [W h12, W h13, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega
  · intro apn_match basic_connect_cid reg_state roaming_allowed roaming_consent plmn_consent_match
      reg_gen_eq pdn_gen_eq pkt_family_ok bytes_used pkt_len metered_quota mtu
      rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 hkill
    unfold os_net_wl_access_os_wl_wwan_pdn_ok_typed
    simp only [W h14, W h15, w0, dite_const_false_eq_false, decide_eq_false_iff_not]
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hr hq
    omega

/-- WL4: Wireless driver role confinement and hardware key installation preconditions. -/
theorem WL4_driver_role_and_key_confinement :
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
      rfkill = 0 /\ quarantined = 0) := by
  refine ⟨?_, ?_⟩
  · intro dom_id has_net_cap has_fs_cap has_ks_cap net_recv_ok single_iso_grp
      h1 h2 h3 h4 h5 h6 hok
    unfold os_net_wl_access_os_wl_driver_role_ok_typed at hok
    simp only [os_net_wl_access_os_wl_valid_id_p_typed, W h1, W h2, W h3, W h4, W h5, W h6,
      w0, w1, w17, w4503599627370495, Bool.and_eq_true, Bool.not_eq_true',
      decide_eq_true_eq, decide_eq_false_iff_not] at hok
    rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨hd1, hd2⟩, hne1⟩, hne17⟩, hnet⟩, hfs⟩, hks⟩, hrecv⟩, hiso⟩
    refine ⟨hd1, hd2, ?_, ?_, hnet, hfs, hks, hrecv, hiso⟩
    · simp [bne, hne1]
    · simp [bne, hne17]
  · intro key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 hok
    unfold os_net_wl_access_os_wl_key_install_ok_typed at hok
    simp only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8,
      w0, w1, w3, w16, Bool.and_eq_true, decide_eq_true_eq] at hok
    omega

/-- WL5: Strict 64-bit EAPOL M3/GTK replay counter growth, strict WPAN RX counter growth, KRACK non-reinstall, and WPAN TX nonce cap. -/
theorem WL5_replay_krack_and_nonce_safety :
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
      0 <= tx_fc /\ tx_fc < 4294967294 /\ persistent_tx_ctr_ok = 1) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro msg_kind phase desc_type desc_ver req_bit err_bit key_info_extra_zero hdr_len_ok
      pairwise key_ack key_mic install_bit secure_bit enc_kd attempt_eq mic_ok rsne_match
      anonce_match kde_valid has_last_rc rx_hi rx_lo last_hi last_lo ptk_installed
      rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24
      h25 h26 h27 hok hmk hrc
    unfold os_net_wl_access_os_wl_eapol_rx_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
      W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20,
      W h21, W h22, W h23, W h24, W h25, W h26, W h27, w0, w1, w2, w3, w4294967295,
      dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega
  · intro sec_level req_sec_level mic_ok has_rx_fc rx_fc last_rx_fc persistent_rx_floor_ok
      key_prov_ok pan_match peer_known src_ipv6_match rfkill quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hok hfc
    unfold os_net_wl_access_os_wl_wpan_rx_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
      W h8, W h9, W h10, W h11, W h12, W h13, w0, w1, w6, w7, w4294967295,
      dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega
  · intro key_kind key_len key_nonzero already_installed key_rsc_valid eapol_accepted
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 hok
    unfold os_net_wl_access_os_wl_key_install_ok_typed at hok
    simp only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8,
      w0, w1, w3, w16, Bool.and_eq_true, decide_eq_true_eq] at hok
    omega
  · intro sec_level req_sec_level tx_fc persistent_tx_ctr_ok key_prov_ok pan_match peer_known
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 h9 hok
    unfold os_net_wl_access_os_wl_wpan_tx_ok_typed at hok
    simp only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9,
      w0, w1, w6, w7, w4294967294, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    omega

/-- WL5 companion: EAPOL M3 first-accept branch (`has_last_rc = 0`) preserves all header, MIC, RSNE, ANonce, and KDE invariants. -/
theorem WL5_eapol_m3_first_accept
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
    kde_valid = 1 := by
  unfold os_net_wl_access_os_wl_eapol_rx_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
    W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20,
    W h21, W h22, W h23, W h24, W h25, W h26, W h27, w0, w1, w2, w3, w4294967295,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  omega

/-- WL5 companion: EAPOL GTK first-accept branch (`has_last_rc = 0`) preserves header, PTK, encrypted Key Data, MIC, and KDE invariants. -/
theorem WL5_eapol_gtk_first_accept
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
    mic_ok = 1 /\ kde_valid = 1 := by
  unfold os_net_wl_access_os_wl_eapol_rx_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
    W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20,
    W h21, W h22, W h23, W h24, W h25, W h26, W h27, w0, w1, w2, w3, w4294967295,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  omega

/-- WL5 companion: WPAN RX first-accept branch (`has_rx_fc = 0`) preserves security level, MIC, persistent floor, and source IPv6 binding. -/
theorem WL5_wpan_rx_first_accept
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
    persistent_rx_floor_ok = 1 /\ src_ipv6_match = 1 := by
  unfold os_net_wl_access_os_wl_wpan_rx_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
    W h8, W h9, W h10, W h11, W h12, W h13, w0, w1, w6, w7, w4294967295,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  omega

/-- WL6: Anti-tracking MAC address hygiene and BLE RPA rotation / static-address gating. -/
theorem WL6_anti_tracking_address_hygiene :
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
        addr_kind = 0 \/ (addr_kind = 1 /\ aFxAndInt addr_hi 192 = 192 /\ rand_valid = 1))) := by
  refine ⟨?_, ?_⟩
  · intro mac0 all_zero all_ff allow_hw_mac h1 h2 h3 h4 hok
    unfold os_net_wl_access_os_wl_mac_addr_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W_and,
      w0, w1, w2, w255, dite_const_false_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    rcases hok with ⟨hge, hle, hflag, hz, hff, hm1, hor⟩
    refine ⟨hge, hle, hz, hff, hm1, ?_⟩
    intro h0
    rcases hor with hhw | hloc
    · omega
    · exact hloc
  · intro addr_hi addr_kind rand_valid allow_static last_rot_ms now_ms entropy_ok
      rfkill quarantined h1 h2 h3 h4 h5 h6 h7 h8 h9 hok
    unfold os_net_wl_access_os_wl_ble_rpa_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, os_net_wl_access_os_wl_valid_ts_p_typed,
      W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9, W_and,
      w0, w1, w2, w64, w192, w255, w900000, w4503599627370495,
      dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
    rcases hok with ⟨hhi0, hhi255, hk0, hk2, hrv, has, ⟨hl0, hlmax⟩, ⟨hn0, hnmax⟩, hent, hrf, hq, hbr⟩
    have hdiff_fix : inFix61 (now_ms - last_rot_ms) := by unfold inFix61; omega
    rw [W_sub h6 h5 hdiff_fix] at hbr
    refine ⟨hhi0, hhi255, hent, hrf, hq, ?_, ?_⟩
    · intro hs0
      rcases hbr with ⟨⟨⟨⟨⟨_, hk⟩, ha⟩, hr⟩, hle⟩, hsub⟩ | ⟨hs1, _⟩
      · exact ⟨hk, ha, hr, hle, of_decide_eq_true hsub⟩
      · omega
    · intro hs1
      rcases hbr with ⟨⟨⟨⟨⟨hs0, _⟩, _⟩, _⟩, _⟩, _⟩ | ⟨_, hkind⟩
      · omega
      · rcases hkind with hk0' | ⟨⟨hk1', ha⟩, hr⟩
        · exact Or.inl hk0'
        · exact Or.inr ⟨hk1', ha, hr⟩

/-- WL7: Phase-cut TX emission enforcement and bidirectional route/zone/TLS isolation for OWE and WWAN interfaces. -/
theorem WL7_phase_tx_cut_and_bidirectional_route_isolation :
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
        dir_inbound_new = 0 /\ req_zone = 3 /\ req_tls_mode >= 1)) := by
  refine ⟨?_, ?_⟩
  · intro tx_phase cmd_class radio_state fw_qualified reset_inc_eq att_eq rf_ep_eq link_gen_eq
      link_up scan_permit_ok uses_entropy ent_restore_match ent_reseed_match len_ok
      term_latch quarantined
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 hok
    unfold os_net_wl_access_os_wl_tx_emit_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
      W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15, W h16,
      w0, w1, w2, w3, w4, w5, w6, dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at hok
    rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, ht, hq, hatt, hlen, hent, hph⟩
    refine ⟨ht, hq, hatt, hlen, ?_, ?_⟩
    · intro hue
      rcases hent with hue0 | ⟨hr1, hr2⟩
      · omega
      · exact ⟨hr1, hr2⟩
    · rcases hph with (⟨⟨⟨⟨hp0, hc6⟩, hr2⟩, hfw0⟩, hri⟩ |
                       ⟨⟨⟨⟨⟨⟨⟨hp1, hc1⟩, hc4⟩, hsc⟩, hr0⟩, hfw1⟩, hrf⟩, hlg⟩) |
                      ⟨⟨⟨⟨⟨⟨hp2, hc5⟩, hr0⟩, hfw1⟩, hrf⟩, hlg⟩, hlu⟩
      · exact Or.inl ⟨hp0, hc6, hr2, hfw0, hri⟩
      · refine Or.inr (Or.inl ⟨hp1, hc1, hc4, ?_, hr0, hfw1, hrf, hlg⟩)
        intro hcc1
        rcases hsc with hne | hsp
        · exact absurd hcc1 hne
        · exact hsp
      · exact Or.inr (Or.inr ⟨hp2, hc5, hr0, hfw1, hrf, hlg, hlu⟩)
  · intro ifc_owe ifc_wwan dir_inbound_new req_zone req_tls_mode h1 h2 h3 h4 h5 hok
    unfold os_net_wl_access_os_wl_route_ifc_ok_typed at hok
    simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5,
      w0, w1, w3, dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true,
      decide_eq_true_eq] at hok
    rcases hok with ⟨_, _, _, hz0, hz3, ht0, ht3, hor⟩
    refine ⟨hz0, hz3, ht0, ht3, ?_⟩
    intro hifc
    rcases hor with ⟨ho0, hw0⟩ | ⟨⟨hdir, hz⟩, htls⟩
    · omega
    · exact ⟨hdir, hz, htls⟩

/-- WL8: BLE ATT capability liveness, security-generation/encryption floor, quota bound, and universal egress provenance. -/
theorem WL8_ble_cap_and_universal_egress_provenance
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
    rfkill = 0 /\ quarantined = 0 := by
  unfold os_net_wl_access_os_wl_ble_att_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, os_net_wl_access_os_wl_lease_ok_typed,
    os_net_wl_access_os_wl_valid_ts_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9,
    W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20, W h21, W h22,
    W h23, W h24, W h25, W h26, W h27, W h28, W h29, W h30, W h31, W_and,
    w0, w1, w2, w4, w8, w16, w23, w31, w63, w517, w4503599627370495,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨hdir, hca, haa, hbe, hae, hce, hsge, hdbe, hoe, hge, hse, _, hreq,
    ⟨_, _, hlease⟩, hel, heks, hcms, hls, _, _, _, hop, hsvc, hm23, hmm, hm517,
    ⟨hbu0, hbum⟩, ⟨hbq0, hbqm⟩, hbuq, hrl0, hrlsub, _, _, _, _, _, _, heg, hrf, hq⟩
  have hdiff_fix : inFix61 (byte_quota - bytes_used) := by unfold inFix61; omega
  rw [W_sub h26 h24 hdiff_fix] at hrlsub
  refine ⟨hdir, hca, haa, hbe, hae, hce, hsge, hdbe, hoe, hge, hse, ?_, hlease, hel, heks, hcms,
    by omega, hop, hsvc, hm23, hmm, hm517, hrl0, by omega, ?_, hrf, hq⟩
  · intro hd2
    rcases hreq with hd1 | hrm
    · omega
    · exact hrm
  · intro hd1
    rcases heg with hd2 | ⟨⟨hhwm, hfhwm⟩, hsinks⟩
    · omega
    · exact ⟨hhwm, hfhwm, hsinks⟩

/-- WL9: 6LoWPAN FRAG1-first reassembly, uncompressed bounds, no overlap, stateless header check, and non-elided UDP checksum. -/
theorem WL9_6lowpan_frag1_first_uncompressed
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
    now_ms <= slot_exp_ms /\ rfkill = 0 /\ quarantined = 0 := by
  unfold os_net_wl_access_os_wl_6lo_frag_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, os_net_wl_access_os_wl_valid_ts_p_typed,
    W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9, W h10, W h11, W h12, W h13, W_and,
    w0, w1, w4, w40, w1280, w4503599627370495,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨_, _, _, _, hdg40, hdg1280, hsc0, hsc4, hnew, hfo0, hfodg, halign,
    hfl1, hflsub, hov, hst, hudp, hts, hrf, hq⟩
  have hdiff_fix : inFix61 (dgram_size - frag_off) := by unfold inFix61; omega
  rw [W_sub h3 h4 hdiff_fix] at hflsub
  refine ⟨hdg40, hdg1280, hsc0, hsc4, ?_, hfo0, hfodg, halign, hfl1, by omega,
    hov, hst, hudp, hts, hrf, hq⟩
  intro hns1
  rcases hnew with hns0 | ⟨hf1, hlt4⟩
  · omega
  · exact ⟨hf1, hlt4⟩

/-- WL10: WWAN MBIM Basic Connect PDN admission, positive roaming consent, and metered byte quota. -/
theorem WL10_wwan_mbim_positive_roaming_and_quota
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
    1280 <= mtu /\ mtu <= 1500 /\ rfkill = 0 /\ quarantined = 0 := by
  unfold os_net_wl_access_os_wl_wwan_pdn_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, os_net_wl_access_os_wl_valid_ts_p_typed,
    W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15,
    w0, w1, w3, w4, w5, w7, w1280, w1500, w4503599627370495,
    dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨_, _, _, hapn, hcid, hrge, hpge, hpf, _, _, hreg,
    ⟨hbu0, hbum⟩, ⟨hmq0, hmqm⟩, hbuq, hpl1, hplsub, hmtu1, hmtu2, hrf, hq⟩
  have hdiff_fix : inFix61 (metered_quota - bytes_used) := by unfold inFix61; omega
  rw [W_sub h12 h10 hdiff_fix] at hplsub
  refine ⟨hapn, hcid, hrge, hpge, hpf, ?_, ?_, hpl1, by omega, hmtu1, hmtu2, hrf, hq⟩
  · rcases hreg with hr3 | ⟨⟨⟨hr45, _⟩, _⟩, _⟩
    · exact Or.inl hr3
    · exact Or.inr hr45
  · intro hr45
    rcases hreg with hr3 | ⟨⟨⟨_, hra⟩, hrc⟩, hpm⟩
    · omega
    · exact ⟨hra, hrc, hpm⟩

/-- WL11: Firmware staging requires reset state, matching reset incarnation, bounded image length, and qualified mode 1 or 2. -/
theorem WL11_firmware_reset_bound_modes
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
     (fw_mode = 2 /\ qual_onboard_signed = 1 /\ attested_match = 1)) := by
  unfold os_net_wl_access_os_wl_fw_stage_ok_typed at hok
  simp only [os_net_wl_access_os_wl_flag_p_typed, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
    W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15,
    w0, w1, w2, w4194304, dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq] at hok
  omega

/-- WL12: Wireless policy profile matrix enforces profile bounds and zero wireless flags for profiles 0..4. -/
theorem WL12_policy_profile_matrix
    (profile_id wl_flags : Int)
    (h1 : inFix61 profile_id) (h2 : inFix61 wl_flags)
    (hok : os_net_wl_access_os_wl_profile_matrix_ok_typed profile_id wl_flags = true) :
    0 <= profile_id /\ profile_id <= 9 /\ 0 <= wl_flags /\ wl_flags <= 15 /\
    (profile_id <= 4 -> wl_flags = 0) := by
  unfold os_net_wl_access_os_wl_profile_matrix_ok_typed at hok
  simp only [W h1, W h2, w0, w4, w9, w15, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨hp0, hp9⟩, hf0⟩, hf15⟩, hor⟩
  refine ⟨hp0, hp9, hf0, hf15, ?_⟩
  intro hle4
  rcases hor with hgt4 | hfzero
  · omega
  · exact hfzero

end OsNetWlSafety

#print axioms OsNetWlSafety.WL1_no_downgrade_floor
#print axioms OsNetWlSafety.WL2_scan_indicator_and_privacy
#print axioms OsNetWlSafety.WL3_rfkill_total_dominance
#print axioms OsNetWlSafety.WL4_driver_role_and_key_confinement
#print axioms OsNetWlSafety.WL5_replay_krack_and_nonce_safety
#print axioms OsNetWlSafety.WL5_eapol_m3_first_accept
#print axioms OsNetWlSafety.WL5_eapol_gtk_first_accept
#print axioms OsNetWlSafety.WL5_wpan_rx_first_accept
#print axioms OsNetWlSafety.WL6_anti_tracking_address_hygiene
#print axioms OsNetWlSafety.WL7_phase_tx_cut_and_bidirectional_route_isolation
#print axioms OsNetWlSafety.WL8_ble_cap_and_universal_egress_provenance
#print axioms OsNetWlSafety.WL9_6lowpan_frag1_first_uncompressed
#print axioms OsNetWlSafety.WL10_wwan_mbim_positive_roaming_and_quota
#print axioms OsNetWlSafety.WL11_firmware_reset_bound_modes
#print axioms OsNetWlSafety.WL12_policy_profile_matrix
