-- @alien-proof: extracted
/-
  OsNetTcpSrvSafety: universal Lean 4 safety theorems NS1..NS8 for the zero-import
  AlienNet v3 scalar TCP server decision kernel
  (lib/os/net_tcp_srv_access.aln -> bench/verify/os/OsNetTcpSrvExtracted.lean).
  Specification: docs/ALIEN-OS-NETWORKING-V3-DESIGN.md Section 7.1.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetTcpSrvExtracted

open AlienPrelude
open OsNetTcpSrvExtracted

namespace OsNetTcpSrvSafety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

private theorem aFxWrap_of_inFix61 {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h
  unfold aFxWrap aFxModVal aFxHalf
  dsimp only
  by_cases hge : 0 <= n
  . have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]
    split <;> omega
  . have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 =
          n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [<- h1]
      exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]
    split <;> omega

private theorem aFxAddInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem wl (n : Nat) (h : n < 1152921504606846976) :
    aFxWrap (no_index (OfNat.ofNat n : Int)) = OfNat.ofNat n := by
  show aFxWrap (n : Int) = (n : Int)
  have h1 : Int.emod (n : Int) aFxModVal = n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (Int.ofNat_lt.mpr (Nat.lt_trans h (by decide)))
  unfold aFxWrap
  rw [h1]
  exact ite_eq_right_iff.mpr (fun hc => absurd (Int.ofNat_le.mp hc) (Nat.not_le.mpr h))


private theorem dite_false_true {P : Prop} [Decidable P] {b : Bool} :
    ((if _ : P then b else false) = true) <-> (P /\ b = true) := by
  by_cases h : P <;> simp [h]

private theorem dite_bounds {P : Prop} [Decidable P] {a b lo hi : Int}
    (ha : lo <= a /\ a <= hi) (hb : lo <= b /\ b <= hi) :
    lo <= (if _ : P then a else b) /\ (if _ : P then a else b) <= hi := by
  by_cases h : P <;> simp [h, ha, hb]

private theorem state_step_bounds (state ev sub : Int) :
    0 <= os_net_tcp_srv_access_os_net_tcp_srv_state_step_typed state ev sub /\
    os_net_tcp_srv_access_os_net_tcp_srv_state_step_typed state ev sub <= 9 := by
  unfold os_net_tcp_srv_access_os_net_tcp_srv_state_step_typed
  repeat (first | apply dite_bounds | exact ⟨by omega, by omega⟩)

-- ---------------------------------------------------------------------------
-- NS1: 10-State Server FSM Domain Totality & Generation Bump
-- ---------------------------------------------------------------------------

theorem NS1_server_fsm_domain_totality_and_gen_bump (state ev sub : Int)
    (hs : inFix61 state) (he : inFix61 ev) (hsub : inFix61 sub) :
    let nxt := os_net_tcp_srv_access_os_net_tcp_srv_state_step_typed state ev sub
    (0 <= nxt /\ nxt <= 9) /\
    (state = 0 -> nxt = 0 \/ (nxt = 1 /\ ev = 0 /\ sub = 1)) /\
    (0 <= state /\ state <= 8 /\ ev = 8 -> nxt = 0) /\
    (forall g : Int, inFix61 g ->
      (g >= 4503599627370495 ->
        os_net_tcp_srv_access_os_net_tcp_srv_gen_saturated_p_typed g = true /\
        os_net_tcp_srv_access_os_net_tcp_srv_gen_next_typed g = 4503599627370495) /\
      (1 <= g /\ g < 4503599627370495 ->
        os_net_tcp_srv_access_os_net_tcp_srv_gen_saturated_p_typed g = false /\
        os_net_tcp_srv_access_os_net_tcp_srv_gen_next_typed g = g + 1)) := by
  dsimp only
  refine And.intro (state_step_bounds state ev sub) ?_
  unfold os_net_tcp_srv_access_os_net_tcp_srv_state_step_typed
    os_net_tcp_srv_access_os_net_tcp_srv_gen_saturated_p_typed os_net_tcp_srv_access_os_net_tcp_srv_gen_next_typed
  simp +decide only [os_net_tcp_srv_access_os_net_tcp_srv_state_ok_typed, wl, aFxWrap_of_inFix61 hs,
    aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hsub, dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not]
  refine And.intro (by grind) (And.intro (by grind) (fun g hg => ?_))
  have := aFxAddInt_of_inFix61 hg (show inFix61 1 by unfold inFix61; omega)
  simp only [aFxWrap_of_inFix61 hg]
  grind [inFix61]

-- ---------------------------------------------------------------------------
-- NS2: ListenGrant & Accept Permits (Family Mask, Zone in {1, 2}, Pre-Reserved, TTL)
-- ---------------------------------------------------------------------------

theorem NS2a_listen_permit_family_zone_and_uniqueness
    (listen_core_ok family_mask req_family_bit bind_zone active_listeners max_listeners row_count : Int)
    (hl : inFix61 listen_core_ok) (hfm : inFix61 family_mask) (hrf : inFix61 req_family_bit)
    (hbz : inFix61 bind_zone) (ha : inFix61 active_listeners)
    (hm : inFix61 max_listeners) (hrc : inFix61 row_count) :
    os_net_tcp_srv_access_os_net_tcp_srv_listen_ok_typed
      listen_core_ok family_mask req_family_bit bind_zone active_listeners max_listeners row_count = true ->
    listen_core_ok = 1 /\
    (1 <= family_mask /\ family_mask <= 3) /\
    (req_family_bit = 1 \/ req_family_bit = 2) /\
    aFxWrap (aFxAndInt family_mask req_family_bit) = req_family_bit /\
    (bind_zone = 1 \/ bind_zone = 2) /\
    (0 <= active_listeners /\ active_listeners < max_listeners /\ max_listeners <= 8) /\
    row_count = 0 := by
  intro h
  unfold os_net_tcp_srv_access_os_net_tcp_srv_listen_ok_typed at h
  simp +decide only [aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 hfm, aFxWrap_of_inFix61 hrf,
      aFxWrap_of_inFix61 hbz, aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hm,
      aFxWrap_of_inFix61 hrc, wl] at h
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
  rcases h with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩
  exact ⟨h1, ⟨h2, h3⟩, h4, h5, h6, ⟨h9, h10, h8⟩, h11⟩

theorem NS2b_accept_permit_pre_reserved_and_ttl
    (accept_core_ok family_mask peer_family_bit peer_zone pre_reserved live_conn_room
     accept_age_ms accept_ttl_ms : Int)
    (ha : inFix61 accept_core_ok) (hfm : inFix61 family_mask) (hpf : inFix61 peer_family_bit)
    (hpz : inFix61 peer_zone) (hpr : inFix61 pre_reserved) (hlcr : inFix61 live_conn_room)
    (hage : inFix61 accept_age_ms) (httl : inFix61 accept_ttl_ms) :
    (os_net_tcp_srv_access_os_net_tcp_srv_accept_ok_typed
      accept_core_ok family_mask peer_family_bit peer_zone pre_reserved live_conn_room
      accept_age_ms accept_ttl_ms = true ->
      accept_core_ok = 1 /\
      (1 <= family_mask /\ family_mask <= 3) /\
      (peer_family_bit = 1 \/ peer_family_bit = 2) /\
      aFxWrap (aFxAndInt family_mask peer_family_bit) = peer_family_bit /\
      (peer_zone = 1 \/ peer_zone = 2) /\
      os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed pre_reserved live_conn_room >= 1 /\
      0 <= accept_age_ms /\ accept_age_ms <= accept_ttl_ms /\ accept_ttl_ms <= 30000) /\
    os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed 1 0 = 1 := by
  constructor
  . intro h
    unfold os_net_tcp_srv_access_os_net_tcp_srv_accept_ok_typed at h
    simp +decide only [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hfm, aFxWrap_of_inFix61 hpf,
        aFxWrap_of_inFix61 hpz, aFxWrap_of_inFix61 hage, aFxWrap_of_inFix61 httl, wl] at h
    simp only [dite_false_true, Bool.or_eq_true, decide_eq_true_eq] at h
    rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11⟩
    have heff_in : inFix61 (os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed pre_reserved live_conn_room) := by
      unfold os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed
      by_cases hbad : ((if _h : (!(os_net_tcp_srv_access_os_net_tcp_srv_flag_p_typed pre_reserved)) = true then true
                        else !(os_net_tcp_srv_access_os_net_tcp_srv_valid_ts_p_typed live_conn_room)) = true)
      . simp only [hbad, ↓reduceDIte]; unfold inFix61; omega
      . simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
        by_cases hpr1 : ((decide (aFxWrap pre_reserved = aFxWrap 1) && decide (aFxWrap live_conn_room < aFxWrap 1)) = true)
        . simp only [hpr1, ↓reduceDIte]; unfold inFix61; omega
        . simp only [hpr1, Bool.false_eq_true, ↓reduceDIte]; exact hlcr
    rw [aFxWrap_of_inFix61 heff_in] at h7
    exact ⟨h1, ⟨h2, h3⟩, h4, h5, h6, h7, h10, h11, h9⟩
  . rfl

-- ---------------------------------------------------------------------------
-- NS3: SYN Admission Bounds (64/s Bucket, Per-Source <= 4, Backlog <= 32)
-- ---------------------------------------------------------------------------

theorem NS3_syn_admit_bounds_and_per_source_cap
    (syn_bucket_rem src_half_open backlog_cnt max_backlog zone_ok listen_live : Int)
    (hsb : inFix61 syn_bucket_rem) (hsh : inFix61 src_half_open)
    (hbc : inFix61 backlog_cnt) (hmb : inFix61 max_backlog)
    (hzo : inFix61 zone_ok) (hll : inFix61 listen_live) :
    os_net_tcp_srv_access_os_net_tcp_srv_syn_admit_ok_typed
      syn_bucket_rem src_half_open backlog_cnt max_backlog zone_ok listen_live = true <->
    (1 <= syn_bucket_rem /\ syn_bucket_rem <= 64 /\
     0 <= src_half_open /\ src_half_open < 4 /\
     1 <= max_backlog /\ max_backlog <= 32 /\
     0 <= backlog_cnt /\ backlog_cnt < max_backlog /\
     zone_ok = 1 /\ listen_live = 1) := by
  simp +decide only [os_net_tcp_srv_access_os_net_tcp_srv_syn_admit_ok_typed, wl, aFxWrap_of_inFix61 hsb,
    aFxWrap_of_inFix61 hsh, aFxWrap_of_inFix61 hbc, aFxWrap_of_inFix61 hmb, aFxWrap_of_inFix61 hzo,
    aFxWrap_of_inFix61 hll, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

-- ---------------------------------------------------------------------------
-- NS4: Stateless SYN-Cookie Ledger & Final-ACK Promotion Permit
-- ---------------------------------------------------------------------------

theorem NS4a_cookie_ledger_bounded_and_two_epoch
    (consumed_cnt max_consumed secret_epoch cur_epoch prev_epoch : Int)
    (hc : inFix61 consumed_cnt) (hm : inFix61 max_consumed)
    (hs : inFix61 secret_epoch) (hcur : inFix61 cur_epoch) (hp : inFix61 prev_epoch) :
    os_net_tcp_srv_access_os_net_tcp_srv_cookie_ledger_ok_typed
      consumed_cnt max_consumed secret_epoch cur_epoch prev_epoch = true ->
    0 <= consumed_cnt /\ consumed_cnt < max_consumed /\ max_consumed <= 256 /\
    (secret_epoch = cur_epoch \/ (prev_epoch >= 1 /\ secret_epoch = prev_epoch)) := by
  intro h
  unfold os_net_tcp_srv_access_os_net_tcp_srv_cookie_ledger_ok_typed at h
  simp +decide only [aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hm, aFxWrap_of_inFix61 hs,
      aFxWrap_of_inFix61 hcur, aFxWrap_of_inFix61 hp, wl] at h
  simp only [dite_false_true, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
  omega

theorem NS4b_cookie_promote_one_use_and_bindings
    (ack_bucket_rem cookie_valid cookie_unconsumed ifc_ep_match listen_gen_match
     accept_room conn_room : Int)
    (hab : inFix61 ack_bucket_rem) (hcv : inFix61 cookie_valid)
    (hcu : inFix61 cookie_unconsumed) (hie : inFix61 ifc_ep_match)
    (hlg : inFix61 listen_gen_match) (har : inFix61 accept_room) (hcr : inFix61 conn_room) :
    os_net_tcp_srv_access_os_net_tcp_srv_cookie_promote_ok_typed
      ack_bucket_rem cookie_valid cookie_unconsumed ifc_ep_match listen_gen_match
      accept_room conn_room = true ->
    1 <= ack_bucket_rem /\ ack_bucket_rem <= 64 /\
    cookie_valid = 1 /\ cookie_unconsumed = 1 /\
    ifc_ep_match = 1 /\ listen_gen_match = 1 /\
    1 <= accept_room /\ accept_room <= 16 /\
    1 <= conn_room /\ conn_room <= 4503599627370495 := by
  intro h
  unfold os_net_tcp_srv_access_os_net_tcp_srv_cookie_promote_ok_typed at h
  simp +decide only [aFxWrap_of_inFix61 hab, aFxWrap_of_inFix61 hcv, aFxWrap_of_inFix61 hcu,
      aFxWrap_of_inFix61 hie, aFxWrap_of_inFix61 hlg, aFxWrap_of_inFix61 har,
      aFxWrap_of_inFix61 hcr, wl] at h
  simp +decide only [dite_false_true, os_net_tcp_srv_access_os_net_tcp_srv_valid_ts_p_typed,
             aFxWrap_of_inFix61 hcr, Bool.and_eq_true, decide_eq_true_eq, wl] at h
  omega

-- ---------------------------------------------------------------------------
-- NS5: Zero TX / RX Publication After Revocation, Lease Expiry, Epoch, or Quarantine
-- ---------------------------------------------------------------------------

theorem NS5_live_authority_tx_and_rx_cutoff
    (state cap_live anc_alive lease_ok ifc_ep_match quarantined : Int)
    (hs : inFix61 state) (hc : inFix61 cap_live) (ha : inFix61 anc_alive)
    (hl : inFix61 lease_ok) (hi : inFix61 ifc_ep_match) (hq : inFix61 quarantined) :
    (os_net_tcp_srv_access_os_net_tcp_srv_tx_ok_typed
      state cap_live anc_alive lease_ok ifc_ep_match quarantined = true <->
      (1 <= state /\ state <= 8 /\ cap_live = 1 /\ anc_alive = 1 /\
       lease_ok = 1 /\ ifc_ep_match = 1 /\ quarantined = 0)) /\
    (os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok_typed
      state cap_live anc_alive lease_ok ifc_ep_match quarantined = true <->
      (3 <= state /\ state <= 8 /\ cap_live = 1 /\ anc_alive = 1 /\
       lease_ok = 1 /\ ifc_ep_match = 1 /\ quarantined = 0)) := by
  simp +decide only [os_net_tcp_srv_access_os_net_tcp_srv_tx_ok_typed,
    os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok_typed, wl, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 hc,
    aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 hi, aFxWrap_of_inFix61 hq, aFxAddInt, aFxSubInt,
    dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

-- ---------------------------------------------------------------------------
-- NS6: Passive (SYN-RCVD) vs Synchronized (3..8) RFC 5961 RST/SYN/ACK & Data Validation
-- ---------------------------------------------------------------------------

theorem NS6_passive_vs_synchronized_rfc5961
    (state is_rst is_syn is_ack seg_seq rcv_nxt rcv_wnd seg_ack snd_una snd_nxt max_snd_wnd plen : Int)
    (hs : inFix61 state) (hr : inFix61 is_rst) (hy : inFix61 is_syn) (ha : inFix61 is_ack)
    (hw : inFix61 rcv_wnd) (hmw : inFix61 max_snd_wnd) (hpl : inFix61 plen) :
    let act := os_net_tcp_srv_access_os_net_tcp_srv_seg_ok_typed
      state is_rst is_syn is_ack seg_seq rcv_nxt rcv_wnd seg_ack snd_una snd_nxt max_snd_wnd plen
    (0 <= act /\ act <= 2) /\
    ((state = 4 \/ state = 5 \/ state = 8 \/ state = 9) /\ plen > 0 -> act = 0) /\
    (state = 2 /\ is_rst = 1 /\ (is_syn = 0 \/ is_syn = 1) /\ (is_ack = 0 \/ is_ack = 1) /\
     0 <= rcv_wnd /\ rcv_wnd <= 65535 /\ 0 <= max_snd_wnd /\ max_snd_wnd <= 65535 /\
     0 <= plen /\ plen <= 65535 ->
      (act = 2 <-> aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed seg_seq) =
                   aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed rcv_nxt))) /\
    (3 <= state /\ state <= 8 /\ is_rst = 1 /\ (is_syn = 0 \/ is_syn = 1) /\ (is_ack = 0 \/ is_ack = 1) /\
     0 <= rcv_wnd /\ rcv_wnd <= 65535 /\ 0 <= max_snd_wnd /\ max_snd_wnd <= 65535 /\
     0 <= plen /\ plen <= 65535 /\ (plen = 0 \/ state = 3 \/ state = 6 \/ state = 7) ->
      (act = 2 <-> aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed seg_seq) =
                   aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed rcv_nxt))) /\
    (3 <= state /\ state <= 8 /\ is_rst = 0 /\ is_syn = 0 /\ (is_ack = 0 \/ is_ack = 1) /\
     0 <= rcv_wnd /\ rcv_wnd <= 65535 /\ 0 <= max_snd_wnd /\ max_snd_wnd <= 65535 /\
     0 <= plen /\ plen <= 65535 ->
      (is_ack = 0 -> act = 0) /\
      (is_ack = 1 /\ (plen = 0 \/ state = 3 \/ state = 6 \/ state = 7) /\
       os_net_tcp_srv_access_os_net_tcp_srv_ack_plausible_typed seg_ack snd_una snd_nxt max_snd_wnd = false ->
       act = 1) /\
      (act = 2 ->
       is_ack = 1 /\
       (plen = 0 \/ state = 3 \/ state = 6 \/ state = 7) /\
       os_net_tcp_srv_access_os_net_tcp_srv_ack_plausible_typed seg_ack snd_una snd_nxt max_snd_wnd = true /\
       aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed seg_seq) =
         aFxWrap (os_net_tcp_srv_access_os_net_tcp_srv_u32_typed rcv_nxt) /\
       plen <= rcv_wnd)) := by
  dsimp only
  refine And.intro ?_ ?_
  . unfold os_net_tcp_srv_access_os_net_tcp_srv_seg_ok_typed
    repeat (first | apply dite_bounds | exact And.intro (by omega) (by omega))
  unfold os_net_tcp_srv_access_os_net_tcp_srv_seg_ok_typed
  simp +decide only [os_net_tcp_srv_access_os_net_tcp_srv_state_ok_typed,
    os_net_tcp_srv_access_os_net_tcp_srv_flag_p_typed, wl, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 hr,
    aFxWrap_of_inFix61 hy, aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hw, aFxWrap_of_inFix61 hmw,
    aFxWrap_of_inFix61 hpl, dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
    decide_eq_false_iff_not]
  grind (splits := 40)

-- ---------------------------------------------------------------------------
-- NS7: Loopback Sink Selection, 4-Class Partition & os-acc-hwm-recv Confinement
-- ---------------------------------------------------------------------------

theorem NS7a_loopback_zone_sink_and_event_partition
    (ev_class data_len has_fin data_ok terminal_ok : Int)
    (he : inFix61 ev_class) (hd : inFix61 data_len) (hf : inFix61 has_fin)
    (hdo : inFix61 data_ok) (hto : inFix61 terminal_ok) :
    os_net_tcp_srv_access_os_net_tcp_srv_zone_sink_typed 1 = 8 /\
    os_net_tcp_srv_access_os_net_tcp_srv_zone_sink_typed 2 = 16 /\
    os_net_tcp_srv_access_os_net_tcp_srv_zone_sink_typed 3 = 0 /\
    (os_net_tcp_srv_access_os_net_loopback_event_class_ok_typed
      ev_class data_len has_fin data_ok terminal_ok = true ->
      (ev_class = 1 \/ ev_class = 2 \/ ev_class = 3 \/ ev_class = 4) /\
      (ev_class = 3 -> 1 <= data_len /\ data_len <= 65536 /\ data_ok = 1 /\
        (has_fin = 1 -> terminal_ok = 1)) /\
      (ev_class = 4 -> data_len = 0 /\ has_fin = 1 /\ terminal_ok = 1)) := by
  simp +decide only [os_net_tcp_srv_access_os_net_tcp_srv_zone_sink_typed,
    os_net_tcp_srv_access_os_net_loopback_event_class_ok_typed, wl, aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hd,
    aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hdo, aFxWrap_of_inFix61 hto, aFxAddInt, aFxSubInt, dite_eq_ite,
    Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

theorem NS7b_loopback_join_hwm_recv_confinement
    (packed_r src_hwm src_fhwm src_sinks src_dom dst_dom anc_alive lease_ok : Int)
    (hp : inFix61 packed_r) (hsh : inFix61 src_hwm) (hsf : inFix61 src_fhwm)
    (hss : inFix61 src_sinks) (hsd : inFix61 src_dom) (hdd : inFix61 dst_dom)
    (ha : inFix61 anc_alive) (hl : inFix61 lease_ok) :
    (packed_r = -1 ->
      os_net_tcp_srv_access_os_net_loopback_join_ok_typed
        packed_r src_hwm src_fhwm src_sinks src_dom dst_dom anc_alive lease_ok = false) /\
    (os_net_tcp_srv_access_os_net_loopback_join_ok_typed
      packed_r src_hwm src_fhwm src_sinks src_dom dst_dom anc_alive lease_ok = true ->
      0 <= packed_r /\ packed_r <= 16383 /\
      anc_alive = 1 /\ lease_ok = 1 /\
      0 <= src_hwm /\
      (src_dom = dst_dom -> src_hwm <= 2 /\ aFxWrap (aFxAndInt packed_r 15) <= 2) /\
      (src_dom ≠ dst_dom -> src_hwm <= 1 /\ aFxWrap (aFxAndInt packed_r 15) <= 1) /\
      0 <= src_fhwm /\ src_fhwm <= 1 /\
      aFxWrap (aFxAndInt src_sinks 8) = 8 /\
      0 <= aFxWrap (aFxAndInt packed_r 15) /\
      0 <= aFxWrap (aFxAndInt (aFxShrInt packed_r 4) 15) /\
      aFxWrap (aFxAndInt (aFxShrInt packed_r 4) 15) < 2 /\
      aFxWrap (aFxAndInt (aFxShrInt packed_r 8) 8) = 8) := by
  constructor
  . intro hm1
    subst hm1
    unfold os_net_tcp_srv_access_os_net_loopback_join_ok_typed
    rfl
  . intro h
    unfold os_net_tcp_srv_access_os_net_loopback_join_ok_typed at h
    simp +decide only [aFxWrap_of_inFix61 hp, wl] at h
    by_cases hbad : (decide (packed_r < 0) || decide (packed_r > 16383)) = true
    . simp only [hbad, ↓reduceDIte] at h
      exact Bool.noConfusion h
    . simp only [hbad, Bool.false_eq_true, ↓reduceDIte] at h
      have hpr : 0 <= packed_r /\ packed_r <= 16383 := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
        omega
      simp +decide only [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 hsh,
          aFxWrap_of_inFix61 hsf, aFxWrap_of_inFix61 hss,
          aFxWrap_of_inFix61 hsd, aFxWrap_of_inFix61 hdd, wl] at h
      rw [dite_false_true, dite_false_true, dite_false_true, dite_false_true,
          dite_false_true, dite_false_true, dite_false_true, dite_false_true,
          dite_false_true, dite_false_true, dite_false_true, dite_false_true,
          dite_false_true, dite_false_true, dite_false_true, dite_false_true,
          dite_false_true] at h
      rcases h with ⟨_, _, hanc, hle, hsh0, hsh_cap, hsf0, hsf1, _, _, hss8, hd0, hd_cap, hfd0, hfd1, _, _, hds8⟩
      simp only [decide_eq_true_eq] at hds8
      have hsame : src_dom = dst_dom -> src_hwm <= 2 /\ aFxWrap (aFxAndInt packed_r 15) <= 2 := by
        intro heq
        simp +decide only [heq, reduceDIte, wl] at hsh_cap hd_cap
        exact ⟨hsh_cap, hd_cap⟩
      have hdiff : src_dom ≠ dst_dom -> src_hwm <= 1 /\ aFxWrap (aFxAndInt packed_r 15) <= 1 := by
        intro hne
        simp +decide only [hne, reduceDIte, wl] at hsh_cap hd_cap
        exact ⟨hsh_cap, hd_cap⟩
      exact ⟨hpr.1, hpr.2, hanc, hle, hsh0, hsame, hdiff, hsf0, hsf1, hss8, hd0, hfd0, hfd1, hds8⟩

-- ---------------------------------------------------------------------------
-- NS8: Server MSS Floor & TIME-WAIT Tombstone Table Non-Overflow
-- ---------------------------------------------------------------------------

theorem NS8_mss_floor_and_time_wait_non_overflow
    (family mss tw_reserved tw_active max_tw : Int)
    (hf : inFix61 family) (hm : inFix61 mss)
    (hr : inFix61 tw_reserved) (ha : inFix61 tw_active) (hmt : inFix61 max_tw) :
    os_net_tcp_srv_access_os_net_tcp_srv_mss_tw_ok_typed family mss tw_reserved tw_active max_tw = true ->
    ((family = 4 /\ 536 <= mss /\ mss <= 1460) \/
     (family = 6 /\ 1220 <= mss /\ mss <= 1440)) /\
    0 <= tw_reserved /\ 0 <= tw_active /\
    tw_reserved + tw_active < max_tw /\ max_tw <= 4503599627370495 := by
  intro h
  unfold os_net_tcp_srv_access_os_net_tcp_srv_mss_tw_ok_typed at h
  simp +decide only [aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hm, aFxWrap_of_inFix61 hr,
      aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hmt, wl] at h
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h
  rcases h with ⟨⟨⟨⟨⟨⟨⟨hfam, hmt1⟩, hmt2⟩, hr0⟩, ha0⟩, hrle⟩, hale⟩, hsum⟩
  have hsum_in : inFix61 (tw_reserved + tw_active) := by unfold inFix61; omega
  rw [aFxAddInt_of_inFix61 hr ha hsum_in, aFxWrap_of_inFix61 hsum_in] at hsum
  exact ⟨by omega, hr0, ha0, hsum, hmt2⟩

end OsNetTcpSrvSafety
