-- @alien-proof: extracted
/-
  OsAccessObligations: Independent elaborated statement-type obligation checker for
  AlienFS Proven Access safety theorems (A1..A16, incl. A10b, A13e universal list proofs,
  and A15c/d unpack corollaries) and all 9 non-vacuity / mode witnesses (W1..W6c) using
  independently pinned local witness fixtures. Any weakening of OsAccessSafety fails Lean 4.
  Init-only Lean 4, zero sorry, zero axiom, 100% #print axioms audited.
-/

import AlienPrelude
import OsAccessExtracted
import OsAccessSafety
open AlienPrelude

namespace OsAccessObligations

open OsAccessExtracted
open OsAccessSafety

-- Independently pinned witness constructors & rows (NEVER imported from OsAccessSafety)
def obl_encodeProperList : List AVal -> AVal
  | [] => AVal.nil
  | e :: es => AVal.pair e (obl_encodeProperList es)

def obl_mkEntry10 (oid sid cls sld own ty sk pep er sc : Int) : AVal :=
  AVal.pair (AVal.int oid) (AVal.pair (AVal.int sid) (AVal.pair (AVal.int cls)
    (AVal.pair (AVal.int sld) (AVal.pair (AVal.int own) (AVal.pair (AVal.int ty)
      (AVal.pair (AVal.int sk) (AVal.pair (AVal.int pep) (AVal.pair (AVal.int er) (AVal.int sc)))))))))

def obl_w5_e1 : AVal := obl_mkEntry10 1 2 1 0 3 32 27 1 0 1
def obl_w5_e2 : AVal := obl_mkEntry10 2 2 3 0 3 32 27 1 0 1
def obl_w5_e3 : AVal := obl_mkEntry10 3 2 1 0 3 32 27 1 1 1
def obl_w5_e4 : AVal := obl_mkEntry10 4 2 1 0 3 32 27 1 0 1
def obl_w6_row : AVal := obl_mkEntry10 7 2 2 0 3 32 3 1 0 1

theorem Obl_A1_space_isolation
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op
     now_ms lease_exp : Int)
    (hcd : inFix61 caller_dom) (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcty : inFix61 cap_types)
    (hcfl : inFix61 cap_flags) (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls)
    (hse : inFix61 sealed) (hoo : inFix61 obj_owner) (hso : inFix61 scope_ok) :
    (os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = true ->
      cap_space = target_space /\ 1 <= cap_space /\ cap_space <= ACC_MAX_ID) /\
    (os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = true ->
      cap_space = target_space /\ 1 <= cap_space /\ cap_space <= ACC_MAX_ID) := OsAccessSafety.A1_space_isolation cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp hcd hcs hts hcoi htoi hcgr hcpe hope hcty hcfl hcmc hcc hse hoo hso

theorem Obl_A2_sensitive_owner_only
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     now_ms lease_exp : Int)
    (hcd : inFix61 caller_dom) (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcty : inFix61 cap_types)
    (hcfl : inFix61 cap_flags) (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls)
    (hse : inFix61 sealed) (hoo : inFix61 obj_owner) (hso : inFix61 scope_ok)
    (hcls3 : conf_cls = 3) :
    (os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = true \/
     os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = true \/
     os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
      cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
      scope_ok req_sink now_ms lease_exp = true) ->
    caller_dom = obj_owner /\ 1 <= caller_dom /\ caller_dom <= ACC_MAX_ID := OsAccessSafety.A2_sensitive_owner_only cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink now_ms lease_exp hcd hcs hts hcoi htoi hcgr hcpe hope hcty hcfl hcmc hcc hse hoo hso hcls3

theorem Obl_A3_non_exfil_and_write_down
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     now_ms lease_exp : Int)
    (hcd : inFix61 caller_dom) (hcop : inFix61 cap_ops) (hcsk : inFix61 cap_sinks)
    (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls) (hse : inFix61 sealed)
    (hnc : inFix61 new_cls) (hns : inFix61 new_sealed) (hos : inFix61 old_sinks)
    (hnsk : inFix61 new_sinks) (hof : inFix61 old_foreign) (hnf : inFix61 new_foreign)
    (hsmc : inFix61 space_min_cls) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hoo : inFix61 obj_owner) (hro : inFix61 req_op)
    (hrs : inFix61 req_sink) :
    let flowRes := os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot
      cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
      cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
      cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed old_foreign
      dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks scope_ok req_sink now_ms lease_exp
    let fsRes := os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot
      cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
      cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
      cap_ops cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed
      old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil
      obj_owner obj_type scope_ok req_op now_ms lease_exp
    (conf_cls = 3 /\ (req_sink = 4 \/ req_sink = 8 \/ req_sink = 16 \/ req_sink = 32) -> flowRes = false) /\
    (conf_cls = 2 /\ (req_sink = 16 \/ req_sink = 32) -> flowRes = false) /\
    ((dom_hwm >= 3 \/ dom_fhwm >= 2 \/ (old_foreign = 1 /\ conf_cls >= 2)) /\
      (req_sink = 4 \/ req_sink = 8 \/ req_sink = 16 \/ req_sink = 32) -> flowRes = false) /\
    (dom_hwm = 2 /\ (req_sink = 16 \/ req_sink = 32) -> flowRes = false) /\
    (dom_hwm >= 2 /\ (((req_op = 2 \/ req_op = 4) /\ new_cls < dom_hwm) \/
      (req_op = 8 /\ conf_cls < dom_hwm)) -> fsRes = false) /\
    (req_op = 2 /\ new_cls >= 2 /\ Not (caller_dom = obj_owner) -> fsRes = false) /\
    (((req_op = 2 \/ req_op = 4) /\ Not (aFxAndInt new_sinks (aFxAndInt old_sinks dom_sinks_ceil) = new_sinks)) \/
     ((req_op = 2 \/ req_op = 4) /\ dom_fhwm >= 2 /\ Not (new_foreign = 1)) \/
     (req_op = 2 /\ old_foreign = 1 /\ Not (new_foreign = 1)) -> fsRes = false) /\
    (conf_cls = 2 /\ Not (caller_dom = obj_owner) /\
      (req_sink = 4 \/ req_sink = 8 \/ req_sink = 16 \/ req_sink = 32) -> flowRes = false) /\
    (req_op = 2 /\ new_cls < conf_cls -> fsRes = false) := OsAccessSafety.A3_non_exfil_and_write_down cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink now_ms lease_exp hcd hcop hcsk hcmc hcc hse hnc hns hos hnsk hof hnf hsmc hdh hdf hdsc hoo hro hrs

theorem Obl_A4_sealed_immutable
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op
     now_ms lease_exp : Int)
    (hcd : inFix61 caller_dom) (hcop : inFix61 cap_ops) (hcsk : inFix61 cap_sinks)
    (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls) (hse : inFix61 sealed)
    (hnc : inFix61 new_cls) (hns : inFix61 new_sealed) (hos : inFix61 old_sinks)
    (hnsk : inFix61 new_sinks) (hof : inFix61 old_foreign) (hnf : inFix61 new_foreign)
    (hsmc : inFix61 space_min_cls) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hoo : inFix61 obj_owner) (hro : inFix61 req_op)
    (hseal : sealed = 1 \/ new_sealed = 1)
    (hmut : req_op = 2 \/ req_op = 4 \/ req_op = 8) :
    os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false := OsAccessSafety.A4_sealed_immutable cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp hcd hcop hcsk hcmc hcc hse hnc hns hos hnsk hof hnf hsmc hdh hdf hdsc hoo hro hseal hmut

theorem Obl_A5_epoch_revoke_and_erasure
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     s_oneshot slot_active quarantined now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (hoe : inFix61 obj_erased) (haa : inFix61 anc_alive)
    (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot) (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom)
    (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen) (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep)
    (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hso1 : inFix61 s_oneshot) (hsa : inFix61 slot_active) (hcpe : inFix61 cap_pol_ep)
    (hope : inFix61 obj_pol_ep) (hso : inFix61 scope_ok) (hq : inFix61 quarantined)
    (hnm : inFix61 now_ms) (hle : inFix61 lease_exp) :
    ((Not (cap_obj_ep = live_obj_ep) \/ Not (cap_slot_ep = live_slot_ep) \/ Not (cap_active = 1)) ->
      os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
        cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
        space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false /\
      os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
        cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = false /\
      os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
        cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
        scope_ok req_sink now_ms lease_exp = false /\
      os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
        dom_sinks_ceil req_sink now_ms lease_exp = false) /\
    (Not (obj_erased = 0) ->
      os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
        cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
        space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false /\
      os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
        cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = false /\
      os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
        cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
        cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
        scope_ok req_sink now_ms lease_exp = false /\
      os_acc_stream_chunk_ok_typed obj_erased anc_alive s_oneshot slot_active cap_slot_ep live_slot_ep
        cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_pol_ep obj_pol_ep
        scope_ok quarantined now_ms lease_exp = false) := OsAccessSafety.A5_epoch_revoke_and_erasure cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink s_oneshot slot_active quarantined now_ms lease_exp hca hoe haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hso1 hsa hcpe hope hso hq hnm hle

theorem Obl_A6_stale_gen_or_boot_denied
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     s_oneshot slot_active quarantined now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (hoe : inFix61 obj_erased) (haa : inFix61 anc_alive)
    (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot) (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom)
    (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen) (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep)
    (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hso1 : inFix61 s_oneshot) (hsa : inFix61 slot_active) (hcpe : inFix61 cap_pol_ep)
    (hope : inFix61 obj_pol_ep) (hso : inFix61 scope_ok) (hq : inFix61 quarantined)
    (hnm : inFix61 now_ms) (hle : inFix61 lease_exp)
    (hbad : Not (cap_gen = caller_gen) \/ Not (cap_boot = live_boot) \/ Not (cap_owner = caller_dom)) :
    os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false /\
    os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = false /\
    os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
      cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
      scope_ok req_sink now_ms lease_exp = false /\
    os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
      dom_sinks_ceil req_sink now_ms lease_exp = false /\
    os_acc_stream_chunk_ok_typed obj_erased anc_alive s_oneshot slot_active cap_slot_ep live_slot_ep
      cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_pol_ep obj_pol_ep
      scope_ok quarantined now_ms lease_exp = false := OsAccessSafety.A6_stale_gen_or_boot_denied cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink s_oneshot slot_active quarantined now_ms lease_exp hca hoe haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hso1 hsa hcpe hope hso hq hnm hle hbad

theorem Obl_A7_derive_monotonic
    (p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
     p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep
     p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped
     t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
     c_grantor c_pol_ep
     p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
     c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth
     c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms : Int)
    (h1 : inFix61 p_active) (h2 : inFix61 p_anc_alive) (h3 : inFix61 p_boot) (h4 : inFix61 live_boot)
    (h5 : inFix61 p_owner) (h6 : inFix61 caller_dom) (h7 : inFix61 c_owner)
    (h8 : inFix61 p_gen) (h9 : inFix61 caller_gen) (h10 : inFix61 p_obj_ep) (h11 : inFix61 live_obj_ep)
    (h12 : inFix61 p_slot_ep) (h13 : inFix61 live_slot_ep) (h14 : inFix61 p_space) (h15 : inFix61 c_space)
    (h16 : inFix61 p_obj_id) (h17 : inFix61 c_obj_id) (h18 : inFix61 p_kind) (h19 : inFix61 c_kind)
    (h20 : inFix61 c_scoped) (h21 : inFix61 t_obj_exists) (h22 : inFix61 t_obj_owner)
    (h23 : inFix61 t_obj_cls) (h24 : inFix61 t_obj_type) (h25 : inFix61 t_obj_pol_ep)
    (h26 : inFix61 t_obj_foreign) (h27 : inFix61 c_grantor) (h28 : inFix61 c_pol_ep)
    (h29 : inFix61 p_ops) (h30 : inFix61 p_types) (h31 : inFix61 p_sinks) (h32 : inFix61 p_meta)
    (h33 : inFix61 p_flags) (h34 : inFix61 p_max_cls) (h35 : inFix61 p_lease) (h36 : inFix61 p_depth)
    (h37 : inFix61 c_ops) (h38 : inFix61 c_types) (h39 : inFix61 c_sinks) (h40 : inFix61 c_meta)
    (h41 : inFix61 c_flags) (h42 : inFix61 c_max_cls) (h43 : inFix61 c_lease) (h44 : inFix61 c_depth)
    (h45 : inFix61 c_obj_ep) (h46 : inFix61 scope_narrow_ok) (h47 : inFix61 dom_slots)
    (h49 : inFix61 now_ms)
    (hok : os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
            p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id
            p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
            c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
            c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok
            dom_slots target_untrusted now_ms = true) :
    p_active = 1 /\ p_anc_alive = 1 /\ p_boot = live_boot /\ p_owner = caller_dom /\ p_gen = caller_gen /\
    p_obj_ep = live_obj_ep /\ p_slot_ep = live_slot_ep /\
    (p_lease = 0 \/ (1 <= now_ms /\ now_ms <= p_lease)) /\
    dom_slots < 128 /\ p_depth < 8 /\ c_depth = p_depth + 1 /\
    c_space = p_space /\ c_obj_ep = p_obj_ep /\ p_flags = 0 /\
    0 <= p_kind /\ p_kind <= 2 /\ 0 <= c_kind /\ c_kind <= 2 /\ c_kind >= p_kind /\
    (c_scoped = 1 -> c_kind >= 1) /\
    (aFxAndInt c_flags 2 = 2 <-> c_kind = 2) /\
    (aFxAndInt c_flags 2 = 0 -> c_pol_ep = 1) /\
    (aFxAndInt c_meta 4 = 4 -> p_kind = 0 /\ c_kind = 0 /\ aFxAndInt p_meta 5 = 5) /\
    scope_narrow_ok = 1 /\
    aFxAndInt c_ops p_ops = c_ops /\ aFxAndInt c_types p_types = c_types /\
    aFxAndInt c_sinks p_sinks = c_sinks /\ aFxAndInt c_meta p_meta = c_meta /\
    c_max_cls <= p_max_cls /\
    (p_lease = 0 \/ (1 <= c_lease /\ c_lease <= p_lease)) := OsAccessSafety.A7_derive_monotonic p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 h31 h32 h33 h34 h35 h36 h37 h38 h39 h40 h41 h42 h43 h44 h45 h46 h47 h49 hok

theorem Obl_A8_untrusted_and_oneshot_confinement
    (p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
     p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep
     p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped
     t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
     c_grantor c_pol_ep
     p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
     c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth
     c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms : Int)
    (h40 : inFix61 c_meta) (h41 : inFix61 c_flags) (h48 : inFix61 target_untrusted)
    (hok : os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
            p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id
            p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
            c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
            c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok
            dom_slots target_untrusted now_ms = true) :
    ((target_untrusted = 1 \/ Not (c_flags = 0)) -> c_meta = 0) /\
    (target_untrusted = 1 ->
      aFxAndInt c_sinks 16 = 0 /\ aFxAndInt c_sinks 32 = 0 /\ aFxAndInt c_flags 4 = 4 /\
      (Not (aFxAndInt c_ops 14 = 0) -> aFxAndInt c_flags 1 = 1) /\
      (Not (aFxAndInt c_ops 10 = 0) -> aFxAndInt c_flags 2 = 2)) := OsAccessSafety.A8_untrusted_and_oneshot_confinement p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms h40 h41 h48 hok

theorem Obl_A9a_lease_bounds (now_ms lease_exp : Int)
    (hnow : inFix61 now_ms) (hlease : inFix61 lease_exp)
    (hbad : now_ms < 0 \/ now_ms > ACC_MAX_ID \/ lease_exp < 0 \/ lease_exp > ACC_MAX_ID \/
            (lease_exp > 0 /\ (now_ms < 1 \/ now_ms > lease_exp))) :
    os_acc_lease_ok_typed now_ms lease_exp = false := OsAccessSafety.A9a_lease_bounds now_ms lease_exp hnow hlease hbad

theorem Obl_A9b_lifecycle_bounds
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep : Int)
    (h1 : inFix61 cap_active) (h2 : inFix61 obj_erased) (h3 : inFix61 anc_alive)
    (h4 : inFix61 cap_boot) (h5 : inFix61 live_boot) (h6 : inFix61 cap_owner) (h7 : inFix61 caller_dom)
    (h8 : inFix61 cap_gen) (h9 : inFix61 caller_gen) (h10 : inFix61 cap_obj_ep) (h11 : inFix61 live_obj_ep)
    (h12 : inFix61 cap_slot_ep) (h13 : inFix61 live_slot_ep)
    (hbad : Not (cap_active = 1) \/ Not (obj_erased = 0) \/ Not (anc_alive = 1) \/
            cap_boot < 1 \/ cap_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            cap_owner < 1 \/ cap_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            cap_gen < 1 \/ cap_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            cap_obj_ep < 1 \/ cap_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            cap_slot_ep < 1 \/ cap_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_lifecycle_ok_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep = false := OsAccessSafety.A9b_lifecycle_bounds cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hbad

theorem Obl_A9c_entry_visible_bounds
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (hoe : inFix61 obj_erased) (haa : inFix61 anc_alive)
    (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot) (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom)
    (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen) (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep)
    (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcop : inFix61 cap_ops)
    (hrom : inFix61 req_ops_mask) (hcty : inFix61 cap_types) (hcsk : inFix61 cap_sinks)
    (hcfl : inFix61 cap_flags) (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls)
    (hse : inFix61 sealed) (hoo : inFix61 obj_owner) (hot : inFix61 obj_type)
    (hos : inFix61 obj_sinks) (hso : inFix61 scope_ok) (hnm : inFix61 now_ms) (hle : inFix61 lease_exp)
    (hbad : conf_cls < 0 \/ conf_cls > 3 \/ (Not (sealed = 0) /\ Not (sealed = 1)) \/
            Not (singleType obj_type) \/ Not (scope_ok = 1) \/ cap_types < 1 \/ cap_types > 4095 \/
            cap_ops < 0 \/ cap_ops > 63 \/ cap_sinks < 0 \/ cap_sinks > 63 \/
            obj_sinks < 0 \/ obj_sinks > 63 \/
            Not (aFxAndInt cap_sinks 1 = 1) \/ Not (aFxAndInt obj_sinks 1 = 1) \/
            (Not (req_ops_mask = 1) /\ Not (req_ops_mask = 33)) \/
            cap_flags < 0 \/ cap_flags > 7 \/ cap_max_cls < 0 \/ cap_max_cls > 3 \/
            now_ms < 0 \/ now_ms > ACC_MAX_ID \/ lease_exp < 0 \/ lease_exp > ACC_MAX_ID \/
            (Not (aFxAndInt cap_flags 2 = 2) /\ Not (cap_obj_id = 0)) \/
            target_obj_id < 1 \/ target_obj_id > ACC_MAX_ID \/
            cap_space < 1 \/ cap_space > ACC_MAX_ID \/ target_space < 1 \/ target_space > ACC_MAX_ID \/
            cap_grantor < 1 \/ cap_grantor > ACC_MAX_ID \/ cap_pol_ep < 1 \/ cap_pol_ep > ACC_MAX_ID \/
            obj_pol_ep < 1 \/ obj_pol_ep > ACC_MAX_ID \/ obj_owner < 1 \/ obj_owner > ACC_MAX_ID \/
            cap_boot < 1 \/ cap_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            cap_owner < 1 \/ cap_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            cap_gen < 1 \/ cap_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            cap_obj_ep < 1 \/ cap_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            cap_slot_ep < 1 \/ cap_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms lease_exp = false := OsAccessSafety.A9c_entry_visible_bounds cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms lease_exp hca hoe haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hcs hts hcoi htoi hcgr hcpe hope hcop hrom hcty hcsk hcfl hcmc hcc hse hoo hot hos hso hnm hle hbad

theorem Obl_A9d_fs_bounds
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op
     now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (hoe : inFix61 obj_erased) (haa : inFix61 anc_alive)
    (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot) (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom)
    (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen) (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep)
    (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcop : inFix61 cap_ops)
    (hcty : inFix61 cap_types) (hcsk : inFix61 cap_sinks) (hcfl : inFix61 cap_flags)
    (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls) (hse : inFix61 sealed)
    (hnc : inFix61 new_cls) (hns : inFix61 new_sealed) (hos : inFix61 old_sinks)
    (hnsk : inFix61 new_sinks) (hof : inFix61 old_foreign) (hnf : inFix61 new_foreign)
    (hsmc : inFix61 space_min_cls) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hoo : inFix61 obj_owner) (hot : inFix61 obj_type)
    (hso : inFix61 scope_ok) (hro : inFix61 req_op) (hnm : inFix61 now_ms) (hle : inFix61 lease_exp)
    (hbad : Not (singleBit6 req_op) \/
            (req_op = 1 /\ (Not (aFxAndInt cap_sinks 1 = 1) \/ Not (aFxAndInt old_sinks 1 = 1))) \/
            (target_obj_id = 0 /\ (req_op = 1 \/ req_op = 4 \/ req_op = 32 \/ Not (obj_type = 0))) \/
            (Not (target_obj_id = 0) /\ (target_obj_id < 1 \/ target_obj_id > ACC_MAX_ID \/ Not (singleType obj_type))) \/
            (Not (aFxAndInt cap_flags 2 = 2) /\ Not (cap_obj_id = 0)) \/
            cap_ops < 0 \/ cap_ops > 63 \/ cap_sinks < 0 \/ cap_sinks > 63 \/
            old_sinks < 0 \/ old_sinks > 63 \/ new_sinks < 0 \/ new_sinks > 63 \/
            dom_sinks_ceil < 0 \/ dom_sinks_ceil > 63 \/
            new_cls < 0 \/ new_cls > 3 \/ space_min_cls < 0 \/ space_min_cls > 3 \/
            (Not (new_sealed = 0) /\ Not (new_sealed = 1)) \/
            (Not (old_foreign = 0) /\ Not (old_foreign = 1)) \/
            (Not (new_foreign = 0) /\ Not (new_foreign = 1)) \/
            dom_hwm < 0 \/ dom_hwm > 4 \/ dom_fhwm < 0 \/ dom_fhwm > 4 \/
            conf_cls < 0 \/ conf_cls > 3 \/ (Not (sealed = 0) /\ Not (sealed = 1)) \/
            Not (scope_ok = 1) \/ cap_types < 1 \/ cap_types > 4095 \/
            cap_flags < 0 \/ cap_flags > 7 \/ cap_max_cls < 0 \/ cap_max_cls > 3 \/
            now_ms < 0 \/ now_ms > ACC_MAX_ID \/ lease_exp < 0 \/ lease_exp > ACC_MAX_ID \/
            cap_space < 1 \/ cap_space > ACC_MAX_ID \/ target_space < 1 \/ target_space > ACC_MAX_ID \/
            cap_grantor < 1 \/ cap_grantor > ACC_MAX_ID \/ cap_pol_ep < 1 \/ cap_pol_ep > ACC_MAX_ID \/
            obj_pol_ep < 1 \/ obj_pol_ep > ACC_MAX_ID \/ obj_owner < 1 \/ obj_owner > ACC_MAX_ID \/
            cap_boot < 1 \/ cap_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            cap_owner < 1 \/ cap_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            cap_gen < 1 \/ cap_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            cap_obj_ep < 1 \/ cap_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            cap_slot_ep < 1 \/ cap_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false := OsAccessSafety.A9d_fs_bounds cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp hca hoe haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hcs hts hcoi htoi hcgr hcpe hope hcop hcty hcsk hcfl hcmc hcc hse hnc hns hos hnsk hof hnf hsmc hdh hdf hdsc hoo hot hso hro hnm hle hbad

theorem Obl_A9e_flow_bounds
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops cap_sinks cap_types cap_flags cap_max_cls
     conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil
     obj_owner obj_type obj_sinks scope_ok req_sink now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (hoe : inFix61 obj_erased) (haa : inFix61 anc_alive)
    (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot) (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom)
    (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen) (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep)
    (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcop : inFix61 cap_ops)
    (hcsk : inFix61 cap_sinks) (hcty : inFix61 cap_types) (hcfl : inFix61 cap_flags)
    (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls) (hse : inFix61 sealed)
    (hof : inFix61 obj_foreign) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hoo : inFix61 obj_owner) (hot : inFix61 obj_type)
    (hos : inFix61 obj_sinks) (hso : inFix61 scope_ok) (hrs : inFix61 req_sink)
    (hnm : inFix61 now_ms) (hle : inFix61 lease_exp)
    (hbad : Not (singleBit6 req_sink) \/ Not (singleType obj_type) \/ Not (scope_ok = 1) \/
            (Not (aFxAndInt cap_flags 2 = 2) /\ Not (cap_obj_id = 0)) \/
            dom_sinks_ceil < 0 \/ dom_sinks_ceil > 63 \/
            (Not (obj_foreign = 0) /\ Not (obj_foreign = 1)) \/
            (Not (sealed = 0) /\ Not (sealed = 1)) \/
            cap_types < 1 \/ cap_types > 4095 \/ cap_ops < 0 \/ cap_ops > 63 \/
            cap_flags < 0 \/ cap_flags > 7 \/ cap_max_cls < 0 \/ cap_max_cls > 3 \/
            dom_hwm < 0 \/ dom_hwm > 4 \/ dom_fhwm < 0 \/ dom_fhwm > 4 \/
            conf_cls < 0 \/ conf_cls > 3 \/ obj_sinks < 0 \/ obj_sinks > 63 \/
            cap_sinks < 0 \/ cap_sinks > 63 \/ now_ms < 0 \/ now_ms > ACC_MAX_ID \/
            lease_exp < 0 \/ lease_exp > ACC_MAX_ID \/
            target_obj_id < 1 \/ target_obj_id > ACC_MAX_ID \/
            cap_space < 1 \/ cap_space > ACC_MAX_ID \/ target_space < 1 \/ target_space > ACC_MAX_ID \/
            cap_grantor < 1 \/ cap_grantor > ACC_MAX_ID \/ cap_pol_ep < 1 \/ cap_pol_ep > ACC_MAX_ID \/
            obj_pol_ep < 1 \/ obj_pol_ep > ACC_MAX_ID \/ obj_owner < 1 \/ obj_owner > ACC_MAX_ID \/
            cap_boot < 1 \/ cap_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            cap_owner < 1 \/ cap_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            cap_gen < 1 \/ cap_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            cap_obj_ep < 1 \/ cap_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            cap_slot_ep < 1 \/ cap_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
      cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks
      scope_ok req_sink now_ms lease_exp = false := OsAccessSafety.A9e_flow_bounds cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok req_sink now_ms lease_exp hca hoe haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hcs hts hcoi htoi hcgr hcpe hope hcop hcsk hcty hcfl hcmc hcc hse hof hdh hdf hdsc hoo hot hos hso hrs hnm hle hbad

theorem Obl_A9f_egress_bounds
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_sinks dom_hwm dom_fhwm dom_sinks_ceil req_sink now_ms lease_exp : Int)
    (hca : inFix61 cap_active) (haa : inFix61 anc_alive) (hcb : inFix61 cap_boot) (hlb : inFix61 live_boot)
    (hco : inFix61 cap_owner) (hcd : inFix61 caller_dom) (hcg : inFix61 cap_gen) (hlg : inFix61 caller_gen)
    (hcoe : inFix61 cap_obj_ep) (hloe : inFix61 live_obj_ep) (hcse : inFix61 cap_slot_ep) (hlse : inFix61 live_slot_ep)
    (hcsk : inFix61 cap_sinks) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hrs : inFix61 req_sink) (hnm : inFix61 now_ms) (hle : inFix61 lease_exp)
    (hbad : Not (singleBit6 req_sink) \/ cap_sinks < 0 \/ cap_sinks > 63 \/
            dom_sinks_ceil < 0 \/ dom_sinks_ceil > 63 \/
            dom_hwm < 0 \/ dom_hwm > 4 \/ dom_fhwm < 0 \/ dom_fhwm > 4 \/
            now_ms < 0 \/ now_ms > ACC_MAX_ID \/ lease_exp < 0 \/ lease_exp > ACC_MAX_ID \/
            cap_boot < 1 \/ cap_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            cap_owner < 1 \/ cap_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            cap_gen < 1 \/ cap_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            cap_obj_ep < 1 \/ cap_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            cap_slot_ep < 1 \/ cap_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
      dom_sinks_ceil req_sink now_ms lease_exp = false := OsAccessSafety.A9f_egress_bounds cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm dom_sinks_ceil req_sink now_ms lease_exp hca haa hcb hlb hco hcd hcg hlg hcoe hloe hcse hlse hcsk hdh hdf hdsc hrs hnm hle hbad

theorem Obl_A9g_derive_bounds
    (p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
     p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep
     p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped
     t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
     c_grantor c_pol_ep
     p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
     c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth
     c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms : Int)
    (h1 : inFix61 p_active) (h2 : inFix61 p_anc_alive) (h3 : inFix61 p_boot) (h4 : inFix61 live_boot)
    (h5 : inFix61 p_owner) (h6 : inFix61 caller_dom) (h7 : inFix61 c_owner)
    (h8 : inFix61 p_gen) (h9 : inFix61 caller_gen) (h10 : inFix61 p_obj_ep) (h11 : inFix61 live_obj_ep)
    (h12 : inFix61 p_slot_ep) (h13 : inFix61 live_slot_ep)
    (h14 : inFix61 p_space) (h15 : inFix61 c_space) (h16 : inFix61 p_obj_id) (h17 : inFix61 c_obj_id)
    (h18 : inFix61 p_kind) (h19 : inFix61 c_kind) (h20 : inFix61 c_scoped)
    (h21 : inFix61 t_obj_exists) (h22 : inFix61 t_obj_owner) (h23 : inFix61 t_obj_cls)
    (h24 : inFix61 t_obj_type) (h25 : inFix61 t_obj_pol_ep) (h26 : inFix61 t_obj_foreign)
    (h27 : inFix61 c_grantor) (h28 : inFix61 c_pol_ep)
    (h29 : inFix61 p_ops) (h30 : inFix61 p_types) (h31 : inFix61 p_sinks) (h32 : inFix61 p_meta)
    (h33 : inFix61 p_flags) (h34 : inFix61 p_max_cls) (h35 : inFix61 p_lease) (h36 : inFix61 p_depth)
    (h37 : inFix61 c_ops) (h38 : inFix61 c_types) (h39 : inFix61 c_sinks) (h40 : inFix61 c_meta)
    (h41 : inFix61 c_flags) (h42 : inFix61 c_max_cls) (h43 : inFix61 c_lease) (h44 : inFix61 c_depth)
    (h45 : inFix61 c_obj_ep) (h46 : inFix61 scope_narrow_ok) (h47 : inFix61 dom_slots)
    (h48 : inFix61 target_untrusted) (h49 : inFix61 now_ms)
    (hbad : (aFxAndInt c_flags 2 = 2 /\ (Not (singleType t_obj_type) \/ Not (c_pol_ep = t_obj_pol_ep) \/
              c_obj_id < 1 \/ c_obj_id > ACC_MAX_ID \/ t_obj_owner < 1 \/ t_obj_owner > ACC_MAX_ID \/
              t_obj_pol_ep < 1 \/ t_obj_pol_ep > ACC_MAX_ID)) \/
            (Not (aFxAndInt c_flags 2 = 2) /\
              (Not (c_obj_id = 0) \/ Not (t_obj_exists = 0) \/ Not (t_obj_owner = 0) \/
               Not (t_obj_cls = 0) \/ Not (t_obj_type = 0) \/ Not (t_obj_pol_ep = 0) \/
               Not (t_obj_foreign = 0) \/ Not (c_pol_ep = 1))) \/
            Not (scope_narrow_ok = 1) \/
            p_kind < 0 \/ p_kind > 2 \/ c_kind < 0 \/ c_kind > 2 \/
            (Not (c_scoped = 0) /\ Not (c_scoped = 1)) \/ c_flags < 0 \/ c_flags > 7 \/
            p_max_cls < 0 \/ p_max_cls > 3 \/ c_max_cls < 0 \/ c_max_cls > 3 \/
            (Not (t_obj_exists = 0) /\ Not (t_obj_exists = 1)) \/ t_obj_cls < 0 \/ t_obj_cls > 4 \/
            p_meta < 0 \/ p_meta > 7 \/ c_meta < 0 \/ c_meta > 7 \/
            p_ops < 0 \/ p_ops > 63 \/ c_ops < 0 \/ c_ops > 63 \/
            p_sinks < 0 \/ p_sinks > 63 \/ c_sinks < 0 \/ c_sinks > 63 \/
            p_types < 0 \/ p_types > 4095 \/ c_types < 0 \/ c_types > 4095 \/
            p_depth < 0 \/ p_depth > 7 \/ dom_slots < 0 \/ dom_slots > 127 \/
            (Not (target_untrusted = 0) /\ Not (target_untrusted = 1)) \/
            (Not (t_obj_foreign = 0) /\ Not (t_obj_foreign = 1)) \/
            p_space < 1 \/ p_space > ACC_MAX_ID \/ c_space < 1 \/ c_space > ACC_MAX_ID \/
            c_owner < 1 \/ c_owner > ACC_MAX_ID \/ c_pol_ep < 1 \/ c_pol_ep > ACC_MAX_ID \/
            p_lease < 0 \/ p_lease > ACC_MAX_ID \/ c_lease < 0 \/ c_lease > ACC_MAX_ID \/
            now_ms < 0 \/ now_ms > ACC_MAX_ID \/
            p_boot < 1 \/ p_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            p_owner < 1 \/ p_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            p_gen < 1 \/ p_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            p_obj_ep < 1 \/ p_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            p_slot_ep < 1 \/ p_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID) :
    os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
      p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id
      p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
      c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
      c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok
      dom_slots target_untrusted now_ms = false := OsAccessSafety.A9g_derive_bounds p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 h31 h32 h33 h34 h35 h36 h37 h38 h39 h40 h41 h42 h43 h44 h45 h46 h47 h48 h49 hbad

theorem Obl_A9h_chain_alive_bounds (depth h0 h1 h2 h3 h4 h5 h6 h7 : Int)
    (hd : inFix61 depth) (x0 : inFix61 h0) (x1 : inFix61 h1) (x2 : inFix61 h2) (x3 : inFix61 h3)
    (x4 : inFix61 h4) (x5 : inFix61 h5) (x6 : inFix61 h6) (x7 : inFix61 h7)
    (hbad : depth < 0 \/ depth > 8 \/ h0 < 0 \/ h0 > 31 \/ h1 < 0 \/ h1 > 31 \/
            h2 < 0 \/ h2 > 31 \/ h3 < 0 \/ h3 > 31 \/ h4 < 0 \/ h4 > 31 \/
            h5 < 0 \/ h5 > 31 \/ h6 < 0 \/ h6 > 31 \/ h7 < 0 \/ h7 > 31) :
    os_acc_chain_alive_typed depth h0 h1 h2 h3 h4 h5 h6 h7 = false := OsAccessSafety.A9h_chain_alive_bounds depth h0 h1 h2 h3 h4 h5 h6 h7 hd x0 x1 x2 x3 x4 x5 x6 x7 hbad

theorem Obl_A9i_stream_chunk_bounds
    (obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep s_boot live_boot
     s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep
     s_scope_ok quarantined now_ms s_lease : Int)
    (h1 : inFix61 obj_erased) (h2 : inFix61 anc_alive) (h3 : inFix61 s_oneshot) (h4 : inFix61 slot_active)
    (h5 : inFix61 s_slot_ep) (h6 : inFix61 live_slot_ep) (h7 : inFix61 s_boot) (h8 : inFix61 live_boot)
    (h9 : inFix61 s_owner) (h10 : inFix61 caller_dom) (h11 : inFix61 s_gen) (h12 : inFix61 caller_gen)
    (h13 : inFix61 s_obj_ep) (h14 : inFix61 live_obj_ep) (h15 : inFix61 s_pol_ep) (h16 : inFix61 live_pol_ep)
    (h17 : inFix61 s_scope_ok) (h18 : inFix61 quarantined) (h19 : inFix61 now_ms) (h20 : inFix61 s_lease)
    (hbad : Not (obj_erased = 0) \/ Not (anc_alive = 1) \/
            (Not (s_oneshot = 0) /\ Not (s_oneshot = 1)) \/
            (Not (slot_active = 0) /\ Not (slot_active = 1)) \/
            Not (s_scope_ok = 1) \/ Not (quarantined = 0) \/
            now_ms < 0 \/ now_ms > ACC_MAX_ID \/ s_lease < 0 \/ s_lease > ACC_MAX_ID \/
            s_slot_ep < 1 \/ s_slot_ep > ACC_MAX_ID \/ live_slot_ep < 1 \/ live_slot_ep > ACC_MAX_ID \/
            s_boot < 1 \/ s_boot > ACC_MAX_ID \/ live_boot < 1 \/ live_boot > ACC_MAX_ID \/
            s_owner < 1 \/ s_owner > ACC_MAX_ID \/ caller_dom < 1 \/ caller_dom > ACC_MAX_ID \/
            s_gen < 1 \/ s_gen > ACC_MAX_ID \/ caller_gen < 1 \/ caller_gen > ACC_MAX_ID \/
            s_obj_ep < 1 \/ s_obj_ep > ACC_MAX_ID \/ live_obj_ep < 1 \/ live_obj_ep > ACC_MAX_ID \/
            s_pol_ep < 1 \/ s_pol_ep > ACC_MAX_ID \/ live_pol_ep < 1 \/ live_pol_ep > ACC_MAX_ID) :
    os_acc_stream_chunk_ok_typed obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep
      s_boot live_boot s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep
      s_scope_ok quarantined now_ms s_lease = false := OsAccessSafety.A9i_stream_chunk_bounds obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep s_boot live_boot s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep s_scope_ok quarantined now_ms s_lease h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 hbad

theorem Obl_A10_projection_exact_filter [AValModel]
    (xs : List AVal) (fuel : Nat) (hfuel : fuel >= xs.length + 1)
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space cap_obj_id cap_grantor cap_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp : Int)
    (h1 : inFix61 cap_active) (h3 : inFix61 anc_alive) (h4 : inFix61 cap_boot) (h5 : inFix61 live_boot)
    (h6 : inFix61 cap_owner) (h7 : inFix61 caller_dom) (h8 : inFix61 cap_gen) (h9 : inFix61 caller_gen)
    (h10 : inFix61 cap_obj_ep) (h11 : inFix61 live_obj_ep) (h12 : inFix61 cap_slot_ep) (h13 : inFix61 live_slot_ep)
    (h14 : inFix61 cap_space) (h16 : inFix61 cap_obj_id) (h18 : inFix61 cap_grantor) (h19 : inFix61 cap_pol_ep)
    (h21 : inFix61 cap_ops) (h22 : inFix61 req_ops_mask) (h23 : inFix61 cap_types) (h24 : inFix61 cap_sinks)
    (h25 : inFix61 cap_flags) (h26 : inFix61 cap_max_cls) (h33 : inFix61 now_ms) (h34 : inFix61 lease_exp) :
    os_acc_filter_object_entries fuel (encodeProperList xs) (AVal.int cap_active) (AVal.int anc_alive)
      (AVal.int cap_boot) (AVal.int live_boot) (AVal.int cap_owner) (AVal.int caller_dom)
      (AVal.int cap_gen) (AVal.int caller_gen) (AVal.int cap_obj_ep) (AVal.int live_obj_ep)
      (AVal.int cap_slot_ep) (AVal.int live_slot_ep) (AVal.int cap_space) (AVal.int cap_obj_id)
      (AVal.int cap_grantor) (AVal.int cap_pol_ep) (AVal.int cap_ops) (AVal.int req_ops_mask)
      (AVal.int cap_types) (AVal.int cap_sinks) (AVal.int cap_flags) (AVal.int cap_max_cls)
      (AVal.int now_ms) (AVal.int lease_exp) =
    encodeProperList (xs.filter (fun e =>
      match decodeEntry10 e with
      | some r => os_acc_entry_visible_core_typed cap_active r.obj_erased anc_alive cap_boot live_boot
          cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
          cap_space r.space_id cap_obj_id r.obj_id cap_grantor cap_pol_ep r.obj_pol_ep
          cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
          r.conf_cls r.sealed r.owner_dom r.type_bit r.obj_sinks r.scope_ok now_ms lease_exp
      | none => false)) := OsAccessSafety.A10_projection_exact_filter xs fuel hfuel cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space cap_obj_id cap_grantor cap_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp h1 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h16 h18 h19 h21 h22 h23 h24 h25 h26 h33 h34

theorem Obl_A10b_filter_invalid_lifecycle_or_lease_nil [AValModel]
    (xs : List AVal) (fuel : Nat) (hfuel : fuel >= xs.length + 1)
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space cap_obj_id cap_grantor cap_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp : Int)
    (h1 : inFix61 cap_active) (h3 : inFix61 anc_alive) (h4 : inFix61 cap_boot) (h5 : inFix61 live_boot)
    (h6 : inFix61 cap_owner) (h7 : inFix61 caller_dom) (h8 : inFix61 cap_gen) (h9 : inFix61 caller_gen)
    (h10 : inFix61 cap_obj_ep) (h11 : inFix61 live_obj_ep) (h12 : inFix61 cap_slot_ep) (h13 : inFix61 live_slot_ep)
    (h14 : inFix61 cap_space) (h16 : inFix61 cap_obj_id) (h18 : inFix61 cap_grantor) (h19 : inFix61 cap_pol_ep)
    (h21 : inFix61 cap_ops) (h22 : inFix61 req_ops_mask) (h23 : inFix61 cap_types) (h24 : inFix61 cap_sinks)
    (h25 : inFix61 cap_flags) (h26 : inFix61 cap_max_cls) (h33 : inFix61 now_ms) (h34 : inFix61 lease_exp)
    (_hmask : req_ops_mask = 1 \/ req_ops_mask = 33)
    (hbad : os_acc_lifecycle_ok_typed cap_active 0 anc_alive cap_boot live_boot cap_owner caller_dom
              cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep = false \/
            os_acc_lease_ok_typed now_ms lease_exp = false) :
    os_acc_filter_object_entries fuel (encodeProperList xs) (AVal.int cap_active) (AVal.int anc_alive)
      (AVal.int cap_boot) (AVal.int live_boot) (AVal.int cap_owner) (AVal.int caller_dom)
      (AVal.int cap_gen) (AVal.int caller_gen) (AVal.int cap_obj_ep) (AVal.int live_obj_ep)
      (AVal.int cap_slot_ep) (AVal.int live_slot_ep) (AVal.int cap_space) (AVal.int cap_obj_id)
      (AVal.int cap_grantor) (AVal.int cap_pol_ep) (AVal.int cap_ops) (AVal.int req_ops_mask)
      (AVal.int cap_types) (AVal.int cap_sinks) (AVal.int cap_flags) (AVal.int cap_max_cls)
      (AVal.int now_ms) (AVal.int lease_exp) = AVal.nil := OsAccessSafety.A10b_filter_invalid_lifecycle_or_lease_nil xs fuel hfuel cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space cap_obj_id cap_grantor cap_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp h1 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h16 h18 h19 h21 h22 h23 h24 h25 h26 h33 h34 _hmask hbad

theorem Obl_A11_ancestor_chain_revoke
    (depth h0 h1 h2 h3 h4 h5 h6 h7 : Int)
    (hd : inFix61 depth) (x0 : inFix61 h0) (x1 : inFix61 h1) (x2 : inFix61 h2) (x3 : inFix61 h3)
    (x4 : inFix61 h4) (x5 : inFix61 h5) (x6 : inFix61 h6) (x7 : inFix61 h7)
    (hbad : depth < 0 \/ depth > 8 \/
            (0 < depth /\ Not (h0 = 31)) \/ (1 < depth /\ Not (h1 = 31)) \/
            (2 < depth /\ Not (h2 = 31)) \/ (3 < depth /\ Not (h3 = 31)) \/
            (4 < depth /\ Not (h4 = 31)) \/ (5 < depth /\ Not (h5 = 31)) \/
            (6 < depth /\ Not (h6 = 31)) \/ (7 < depth /\ Not (h7 = 31))) :
    os_acc_chain_alive_typed depth h0 h1 h2 h3 h4 h5 h6 h7 = false := OsAccessSafety.A11_ancestor_chain_revoke depth h0 h1 h2 h3 h4 h5 h6 h7 hd x0 x1 x2 x3 x4 x5 x6 x7 hbad

theorem Obl_A11b_anc_dead_denies_all [AValModel]
    (xs : List AVal) (fuel : Nat) (hfuel : fuel >= xs.length + 1)
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom c_owner
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_meta cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     s_oneshot slot_active quarantined now_ms lease_exp
     p_kind c_kind c_scoped t_ex t_own t_cls t_ty t_pep t_fg c_ops c_types c_sinks c_meta c_flags
     c_max_cls c_lease p_depth c_depth c_obj_ep snok dslots tuntr : Int)
    (h1 : inFix61 cap_active) (h2 : inFix61 obj_erased) (h3 : inFix61 anc_alive)
    (h4 : inFix61 cap_boot) (h5 : inFix61 live_boot) (h6 : inFix61 cap_owner) (h7 : inFix61 caller_dom)
    (h8 : inFix61 cap_gen) (h9 : inFix61 caller_gen) (h10 : inFix61 cap_obj_ep) (h11 : inFix61 live_obj_ep)
    (h12 : inFix61 cap_slot_ep) (h13 : inFix61 live_slot_ep) (h14 : inFix61 cap_space) (h16 : inFix61 cap_obj_id)
    (h18 : inFix61 cap_grantor) (h19 : inFix61 cap_pol_ep) (h20 : inFix61 obj_pol_ep)
    (h21 : inFix61 cap_ops) (h22 : inFix61 req_ops_mask) (h23 : inFix61 cap_types) (h24 : inFix61 cap_sinks)
    (h25 : inFix61 cap_flags) (h26 : inFix61 cap_max_cls) (hso1 : inFix61 s_oneshot) (hsa : inFix61 slot_active)
    (hso : inFix61 scope_ok) (hq : inFix61 quarantined) (h33 : inFix61 now_ms) (h34 : inFix61 lease_exp)
    (hdead : Not (anc_alive = 1)) :
    os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false /\
    os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = false /\
    os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
      cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
      scope_ok req_sink now_ms lease_exp = false /\
    os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
      dom_sinks_ceil req_sink now_ms lease_exp = false /\
    os_acc_derive_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom c_owner
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id p_kind c_kind c_scoped t_ex t_own t_cls t_ty t_pep t_fg cap_grantor cap_pol_ep
      cap_ops cap_types cap_sinks cap_meta cap_flags cap_max_cls lease_exp p_depth
      c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep snok dslots tuntr now_ms = false /\
    os_acc_stream_chunk_ok_typed obj_erased anc_alive s_oneshot slot_active cap_slot_ep live_slot_ep
      cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_pol_ep obj_pol_ep
      scope_ok quarantined now_ms lease_exp = false /\
    os_acc_filter_object_entries fuel (encodeProperList xs) (AVal.int cap_active) (AVal.int anc_alive)
      (AVal.int cap_boot) (AVal.int live_boot) (AVal.int cap_owner) (AVal.int caller_dom)
      (AVal.int cap_gen) (AVal.int caller_gen) (AVal.int cap_obj_ep) (AVal.int live_obj_ep)
      (AVal.int cap_slot_ep) (AVal.int live_slot_ep) (AVal.int cap_space) (AVal.int cap_obj_id)
      (AVal.int cap_grantor) (AVal.int cap_pol_ep) (AVal.int cap_ops) (AVal.int req_ops_mask)
      (AVal.int cap_types) (AVal.int cap_sinks) (AVal.int cap_flags) (AVal.int cap_max_cls)
      (AVal.int now_ms) (AVal.int lease_exp) = AVal.nil := OsAccessSafety.A11b_anc_dead_denies_all xs fuel hfuel cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom c_owner cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_meta cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink s_oneshot slot_active quarantined now_ms lease_exp p_kind c_kind c_scoped t_ex t_own t_cls t_ty t_pep t_fg c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease p_depth c_depth c_obj_ep snok dslots tuntr h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h16 h18 h19 h20 h21 h22 h23 h24 h25 h26 hso1 hsa hso hq h33 h34 hdead

theorem Obl_A12_scoped_obj_confinement
    (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep
     cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls
     conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink
     now_ms lease_exp : Int)
    (hcd : inFix61 caller_dom) (hcs : inFix61 cap_space) (hts : inFix61 target_space)
    (hcoi : inFix61 cap_obj_id) (htoi : inFix61 target_obj_id) (hcgr : inFix61 cap_grantor)
    (hcpe : inFix61 cap_pol_ep) (hope : inFix61 obj_pol_ep) (hcty : inFix61 cap_types)
    (hcfl : inFix61 cap_flags) (hcmc : inFix61 cap_max_cls) (hcc : inFix61 conf_cls)
    (hse : inFix61 sealed) (hoo : inFix61 obj_owner) (hot : inFix61 obj_type)
    (hso : inFix61 scope_ok) (hro : inFix61 req_op)
    (hscoped : aFxAndInt cap_flags 2 = 2) :
    (os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags
      cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
      space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = true \/
     os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks
      cap_flags cap_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms lease_exp = true \/
     os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space
      cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags
      cap_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
      scope_ok req_sink now_ms lease_exp = true) ->
    cap_obj_id = target_obj_id /\ cap_pol_ep = obj_pol_ep /\
    1 <= cap_obj_id /\ cap_obj_id <= ACC_MAX_ID := OsAccessSafety.A12_scoped_obj_confinement cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink now_ms lease_exp hcd hcs hts hcoi htoi hcgr hcpe hope hcty hcfl hcmc hcc hse hoo hot hso hro hscoped

theorem Obl_A13_scoped_obj_owner_and_temporal
    (p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
     p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep
     p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped
     t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
     c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
     c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth
     c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms
     obj_erased target_space target_obj_id obj_pol_ep req_ops_mask conf_cls sealed
     new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
     space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink : Int)
    (hcd : inFix61 caller_dom) (hco2 : inFix61 c_owner) (hpoe : inFix61 p_obj_ep)
    (hps : inFix61 p_space) (hcs : inFix61 c_space) (hpoi : inFix61 p_obj_id) (hcoi : inFix61 c_obj_id)
    (hpk : inFix61 p_kind) (hck : inFix61 c_kind) (hcsc : inFix61 c_scoped)
    (htex : inFix61 t_obj_exists) (htow : inFix61 t_obj_owner) (htcl : inFix61 t_obj_cls)
    (htty : inFix61 t_obj_type) (htpe : inFix61 t_obj_pol_ep) (htfg : inFix61 t_obj_foreign)
    (hcgr : inFix61 c_grantor) (hcpe : inFix61 c_pol_ep)
    (hpf : inFix61 p_flags) (hpmc : inFix61 p_max_cls) (hpl : inFix61 p_lease) (hpd : inFix61 p_depth)
    (hcop : inFix61 c_ops) (hcty : inFix61 c_types) (hcsk : inFix61 c_sinks)
    (hcfl : inFix61 c_flags) (hcmc : inFix61 c_max_cls) (hcl : inFix61 c_lease) (hcd2 : inFix61 c_depth)
    (hcoe2 : inFix61 c_obj_ep) (hsn : inFix61 scope_narrow_ok) (hds : inFix61 dom_slots)
    (hts : inFix61 target_space) (htoi : inFix61 target_obj_id) (hope : inFix61 obj_pol_ep)
    (hrom : inFix61 req_ops_mask) (hcc : inFix61 conf_cls) (hse : inFix61 sealed)
    (hnc : inFix61 new_cls) (hns : inFix61 new_sealed) (hos : inFix61 old_sinks)
    (hnsk : inFix61 new_sinks) (hof : inFix61 old_foreign) (hnf : inFix61 new_foreign)
    (hsmc : inFix61 space_min_cls) (hdh : inFix61 dom_hwm) (hdf : inFix61 dom_fhwm)
    (hdsc : inFix61 dom_sinks_ceil) (hoo : inFix61 obj_owner) (hso : inFix61 scope_ok) (hro : inFix61 req_op) :
    -- (a) Derive-time owner & policy-epoch pinning on SCOPED-OBJ for class >= 2
    (os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
      p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id
      p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
      c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
      c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok
      dom_slots target_untrusted now_ms = true ->
      aFxAndInt c_flags 2 = 2 -> t_obj_cls >= 2 ->
      t_obj_exists = 1 /\ caller_dom = t_obj_owner /\ c_grantor = caller_dom /\
      c_pol_ep = t_obj_pol_ep /\ (t_obj_cls = 3 -> c_owner = caller_dom)) /\
    -- (b) Use-time non-owner class >= 2 requires owner-granted SCOPED-OBJ at live policy_epoch
    (conf_cls >= 2 -> Not (caller_dom = obj_owner) ->
      (os_acc_fs_allowed_core_typed p_active obj_erased p_anc_alive p_boot live_boot p_owner caller_dom
        p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep c_space target_space
        c_obj_id target_obj_id c_grantor c_pol_ep obj_pol_ep c_ops c_types c_sinks c_flags
        c_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
        space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms c_lease = true \/
       os_acc_entry_visible_core_typed p_active obj_erased p_anc_alive p_boot live_boot p_owner caller_dom
        p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep c_space target_space
        c_obj_id target_obj_id c_grantor c_pol_ep obj_pol_ep c_ops req_ops_mask c_types c_sinks
        c_flags c_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms c_lease = true \/
       os_acc_flow_allowed_core_typed p_active obj_erased p_anc_alive p_boot live_boot p_owner caller_dom
        p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep c_space target_space
        c_obj_id target_obj_id c_grantor c_pol_ep obj_pol_ep c_ops c_sinks c_types c_flags
        c_max_cls conf_cls sealed old_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type old_sinks
        scope_ok req_sink now_ms c_lease = true) ->
      aFxAndInt c_flags 2 = 2 /\ c_grantor = obj_owner /\ c_pol_ep = obj_pol_ep) /\
    -- (c) Foreign anti-redistribution on derive
    (os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner
      p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id
      p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign
      c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth
      c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok
      dom_slots target_untrusted now_ms = true ->
      aFxAndInt c_flags 2 = 2 -> t_obj_foreign = 1 -> t_obj_cls >= 2 -> c_owner = caller_dom) /\
    -- (d) Non-owner class-2 storage read-only
    (conf_cls = 2 -> Not (caller_dom = obj_owner) ->
      os_acc_fs_allowed_core_typed p_active obj_erased p_anc_alive p_boot live_boot p_owner caller_dom
        p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep c_space target_space
        c_obj_id target_obj_id c_grantor c_pol_ep obj_pol_ep c_ops c_types c_sinks c_flags
        c_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign
        space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms c_lease = true ->
      req_op = 1) /\
    -- (e) Non-owner class-2 inspection read-only (req_ops_mask = 1; never survives READ|QUERY = 33)
    (conf_cls = 2 -> Not (caller_dom = obj_owner) ->
      os_acc_entry_visible_core_typed p_active obj_erased p_anc_alive p_boot live_boot p_owner caller_dom
        p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep c_space target_space
        c_obj_id target_obj_id c_grantor c_pol_ep obj_pol_ep c_ops req_ops_mask c_types c_sinks
        c_flags c_max_cls conf_cls sealed obj_owner obj_type old_sinks scope_ok now_ms c_lease = true ->
      req_ops_mask = 1) := OsAccessSafety.A13_scoped_obj_owner_and_temporal p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms obj_erased target_space target_obj_id obj_pol_ep req_ops_mask conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op req_sink hcd hco2 hpoe hps hcs hpoi hcoi hpk hck hcsc htex htow htcl htty htpe htfg hcgr hcpe hpf hpmc hpl hpd hcop hcty hcsk hcfl hcmc hcl hcd2 hcoe2 hsn hds hts htoi hope hrom hcc hse hnc hns hos hnsk hof hnf hsmc hdh hdf hdsc hoo hso hro

theorem Obl_A13e_filter_query_no_nonowner_cls2
    (xs : List AVal) (e : AVal) (r : Entry10)
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space cap_obj_id cap_grantor cap_pol_ep
     cap_ops cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp : Int)
    (h7 : inFix61 caller_dom) (h21 : inFix61 cap_ops) (h24 : inFix61 cap_sinks)
    (hmem : List.Mem e (xs.filter (fun x =>
      match decodeEntry10 x with
      | some row => os_acc_entry_visible_core_typed cap_active row.obj_erased anc_alive cap_boot live_boot
          cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
          cap_space row.space_id cap_obj_id row.obj_id cap_grantor cap_pol_ep row.obj_pol_ep
          cap_ops 33 cap_types cap_sinks cap_flags cap_max_cls
          row.conf_cls row.sealed row.owner_dom row.type_bit row.obj_sinks row.scope_ok now_ms lease_exp
      | none => false)))
    (hdec : decodeEntry10 e = some r)
    (hcls2 : r.conf_cls = 2) :
    r.owner_dom = caller_dom := OsAccessSafety.A13e_filter_query_no_nonowner_cls2 xs e r cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space cap_obj_id cap_grantor cap_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp h7 h21 h24 hmem hdec hcls2

theorem Obl_A13e_filter_scoped_query_nonowner_cls2_nil [AValModel]
    (xs : List AVal) (fuel : Nat) (hfuel : fuel >= xs.length + 1)
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_space cap_obj_id cap_grantor cap_pol_ep
     cap_ops cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp : Int)
    (h1 : inFix61 cap_active) (h3 : inFix61 anc_alive) (h4 : inFix61 cap_boot) (h5 : inFix61 live_boot)
    (h6 : inFix61 cap_owner) (h7 : inFix61 caller_dom) (h8 : inFix61 cap_gen) (h9 : inFix61 caller_gen)
    (h10 : inFix61 cap_obj_ep) (h11 : inFix61 live_obj_ep) (h12 : inFix61 cap_slot_ep) (h13 : inFix61 live_slot_ep)
    (h14 : inFix61 cap_space) (h16 : inFix61 cap_obj_id) (h18 : inFix61 cap_grantor) (h19 : inFix61 cap_pol_ep)
    (h21 : inFix61 cap_ops) (h23 : inFix61 cap_types) (h24 : inFix61 cap_sinks)
    (h25 : inFix61 cap_flags) (h26 : inFix61 cap_max_cls) (h33 : inFix61 now_ms) (h34 : inFix61 lease_exp)
    (hscoped : aFxAndInt cap_flags 2 = 2)
    (htgt : ∀ e r, List.Mem e xs -> decodeEntry10 e = some r -> r.obj_id = cap_obj_id ->
            r.conf_cls = 2 /\ Not (r.owner_dom = caller_dom)) :
    os_acc_filter_object_entries fuel (encodeProperList xs) (AVal.int cap_active) (AVal.int anc_alive)
      (AVal.int cap_boot) (AVal.int live_boot) (AVal.int cap_owner) (AVal.int caller_dom)
      (AVal.int cap_gen) (AVal.int caller_gen) (AVal.int cap_obj_ep) (AVal.int live_obj_ep)
      (AVal.int cap_slot_ep) (AVal.int live_slot_ep) (AVal.int cap_space) (AVal.int cap_obj_id)
      (AVal.int cap_grantor) (AVal.int cap_pol_ep) (AVal.int cap_ops) (AVal.int 33)
      (AVal.int cap_types) (AVal.int cap_sinks) (AVal.int cap_flags) (AVal.int cap_max_cls)
      (AVal.int now_ms) (AVal.int lease_exp) = AVal.nil := OsAccessSafety.A13e_filter_scoped_query_nonowner_cls2_nil xs fuel hfuel cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space cap_obj_id cap_grantor cap_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls now_ms lease_exp h1 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h16 h18 h19 h21 h23 h24 h25 h26 h33 h34 hscoped htgt

theorem Obl_A14_egress_hwm
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep
     cap_sinks dom_hwm dom_fhwm dom_sinks_ceil req_sink now_ms lease_exp : Int)
    (h1 : inFix61 cap_active) (h2 : inFix61 anc_alive) (h3 : inFix61 cap_boot) (h4 : inFix61 live_boot)
    (h5 : inFix61 cap_owner) (h6 : inFix61 caller_dom) (h7 : inFix61 cap_gen) (h8 : inFix61 caller_gen)
    (h9 : inFix61 cap_obj_ep) (h10 : inFix61 live_obj_ep) (h11 : inFix61 cap_slot_ep) (h12 : inFix61 live_slot_ep)
    (h13 : inFix61 cap_sinks) (h14 : inFix61 dom_hwm) (h15 : inFix61 dom_fhwm) (h16 : inFix61 dom_sinks_ceil)
    (h17 : inFix61 req_sink) (h18 : inFix61 now_ms) (h19 : inFix61 lease_exp) :
    (os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
      cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
      dom_sinks_ceil req_sink now_ms lease_exp = true ->
      cap_active = 1 /\ anc_alive = 1 /\ cap_boot = live_boot /\ cap_owner = caller_dom /\
      cap_gen = caller_gen /\ cap_obj_ep = live_obj_ep /\ cap_slot_ep = live_slot_ep /\
      (lease_exp = 0 \/ (1 <= now_ms /\ now_ms <= lease_exp)) /\
      aFxAndInt dom_sinks_ceil req_sink = req_sink) /\
    ((dom_hwm >= 3 \/ dom_fhwm >= 2) /\
      (req_sink = 4 \/ req_sink = 8 \/ req_sink = 16 \/ req_sink = 32) ->
      os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
        dom_sinks_ceil req_sink now_ms lease_exp = false) /\
    (dom_hwm = 2 /\ (req_sink = 16 \/ req_sink = 32) ->
      os_acc_egress_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom
        cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm
        dom_sinks_ceil req_sink now_ms lease_exp = false) := OsAccessSafety.A14_egress_hwm cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_sinks dom_hwm dom_fhwm dom_sinks_ceil req_sink now_ms lease_exp h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19

theorem Obl_A15a_hwm_next_exact
    (cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner : Int)
    (h1 : inFix61 cur_hwm) (h2 : inFix61 cur_fhwm) (h3 : inFix61 cur_sinks) (h4 : inFix61 obj_cls)
    (h5 : inFix61 origin_foreign) (h6 : inFix61 obj_sinks) (h7 : inFix61 caller_dom) (h8 : inFix61 obj_owner) :
    (0 <= cur_hwm /\ cur_hwm <= 4 /\ 0 <= cur_fhwm /\ cur_fhwm <= 4 /\
     0 <= cur_sinks /\ cur_sinks <= 63 /\ 0 <= obj_cls /\ obj_cls <= 4 /\
     0 <= origin_foreign /\ origin_foreign <= 1 /\ 0 <= obj_sinks /\ obj_sinks <= 63 /\
     1 <= caller_dom /\ caller_dom <= ACC_MAX_ID /\ 1 <= obj_owner /\ obj_owner <= ACC_MAX_ID ->
      let nh := if cur_hwm >= obj_cls then cur_hwm else obj_cls
      let fc := if obj_cls >= 2 /\ (Not (caller_dom = obj_owner) \/ origin_foreign = 1) then obj_cls else 0
      let nf := if cur_fhwm >= fc then cur_fhwm else fc
      let ns := aFxAndInt cur_sinks obj_sinks
      os_acc_hwm_next_typed cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner =
      nh + nf * 16 + ns * 256) /\
    (Not (0 <= cur_hwm /\ cur_hwm <= 4 /\ 0 <= cur_fhwm /\ cur_fhwm <= 4 /\
          0 <= cur_sinks /\ cur_sinks <= 63 /\ 0 <= obj_cls /\ obj_cls <= 4 /\
          0 <= origin_foreign /\ origin_foreign <= 1 /\ 0 <= obj_sinks /\ obj_sinks <= 63 /\
          1 <= caller_dom /\ caller_dom <= ACC_MAX_ID /\ 1 <= obj_owner /\ obj_owner <= ACC_MAX_ID) ->
      os_acc_hwm_next_typed cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner = -1) := OsAccessSafety.A15a_hwm_next_exact cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner h1 h2 h3 h4 h5 h6 h7 h8

theorem Obl_A15b_hwm_recv_exact
    (recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom : Int)
    (h1 : inFix61 recv_hwm) (h2 : inFix61 recv_fhwm) (h3 : inFix61 recv_sinks) (h4 : inFix61 snd_hwm)
    (h5 : inFix61 snd_fhwm) (h6 : inFix61 snd_sinks) (h7 : inFix61 snd_dom) (h8 : inFix61 recv_dom) :
    (0 <= recv_hwm /\ recv_hwm <= 4 /\ 0 <= recv_fhwm /\ recv_fhwm <= 4 /\
     0 <= recv_sinks /\ recv_sinks <= 63 /\ 0 <= snd_hwm /\ snd_hwm <= 4 /\
     0 <= snd_fhwm /\ snd_fhwm <= 4 /\ 0 <= snd_sinks /\ snd_sinks <= 63 /\
     1 <= snd_dom /\ snd_dom <= ACC_MAX_ID /\ 1 <= recv_dom /\ recv_dom <= ACC_MAX_ID ->
      let nh := if recv_hwm >= snd_hwm then recv_hwm else snd_hwm
      let fc := if Not (snd_dom = recv_dom) /\ snd_hwm >= 2 then snd_hwm else 0
      let f1 := if snd_fhwm >= fc then snd_fhwm else fc
      let nf := if recv_fhwm >= f1 then recv_fhwm else f1
      let ns := aFxAndInt recv_sinks snd_sinks
      os_acc_hwm_recv_typed recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom =
      nh + nf * 16 + ns * 256) /\
    (Not (0 <= recv_hwm /\ recv_hwm <= 4 /\ 0 <= recv_fhwm /\ recv_fhwm <= 4 /\
          0 <= recv_sinks /\ recv_sinks <= 63 /\ 0 <= snd_hwm /\ snd_hwm <= 4 /\
          0 <= snd_fhwm /\ snd_fhwm <= 4 /\ 0 <= snd_sinks /\ snd_sinks <= 63 /\
          1 <= snd_dom /\ snd_dom <= ACC_MAX_ID /\ 1 <= recv_dom /\ recv_dom <= ACC_MAX_ID) ->
      os_acc_hwm_recv_typed recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom = -1) := OsAccessSafety.A15b_hwm_recv_exact recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom h1 h2 h3 h4 h5 h6 h7 h8

theorem Obl_A15c_hwm_next_unpack_exact
    (cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner : Int)
    (h1 : inFix61 cur_hwm) (h2 : inFix61 cur_fhwm) (h3 : inFix61 cur_sinks) (h4 : inFix61 obj_cls)
    (h5 : inFix61 origin_foreign) (h6 : inFix61 obj_sinks) (h7 : inFix61 caller_dom) (h8 : inFix61 obj_owner)
    (hv : 0 <= cur_hwm /\ cur_hwm <= 4 /\ 0 <= cur_fhwm /\ cur_fhwm <= 4 /\
          0 <= cur_sinks /\ cur_sinks <= 63 /\ 0 <= obj_cls /\ obj_cls <= 4 /\
          0 <= origin_foreign /\ origin_foreign <= 1 /\ 0 <= obj_sinks /\ obj_sinks <= 63 /\
          1 <= caller_dom /\ caller_dom <= ACC_MAX_ID /\ 1 <= obj_owner /\ obj_owner <= ACC_MAX_ID) :
    let p := os_acc_hwm_next_typed cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner
    let nh := if cur_hwm >= obj_cls then cur_hwm else obj_cls
    let fc := if obj_cls >= 2 /\ (Not (caller_dom = obj_owner) \/ origin_foreign = 1) then obj_cls else 0
    let nf := if cur_fhwm >= fc then cur_fhwm else fc
    let ns := aFxAndInt cur_sinks obj_sinks
    unpackHwm p = nh /\ unpackFhwm p = nf /\ unpackSinks p = ns := OsAccessSafety.A15c_hwm_next_unpack_exact cur_hwm cur_fhwm cur_sinks obj_cls origin_foreign obj_sinks caller_dom obj_owner h1 h2 h3 h4 h5 h6 h7 h8 hv

theorem Obl_A15d_hwm_recv_unpack_exact
    (recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom : Int)
    (h1 : inFix61 recv_hwm) (h2 : inFix61 recv_fhwm) (h3 : inFix61 recv_sinks) (h4 : inFix61 snd_hwm)
    (h5 : inFix61 snd_fhwm) (h6 : inFix61 snd_sinks) (h7 : inFix61 snd_dom) (h8 : inFix61 recv_dom)
    (hv : 0 <= recv_hwm /\ recv_hwm <= 4 /\ 0 <= recv_fhwm /\ recv_fhwm <= 4 /\
          0 <= recv_sinks /\ recv_sinks <= 63 /\ 0 <= snd_hwm /\ snd_hwm <= 4 /\
          0 <= snd_fhwm /\ snd_fhwm <= 4 /\ 0 <= snd_sinks /\ snd_sinks <= 63 /\
          1 <= snd_dom /\ snd_dom <= ACC_MAX_ID /\ 1 <= recv_dom /\ recv_dom <= ACC_MAX_ID) :
    let p := os_acc_hwm_recv_typed recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom
    let nh := if recv_hwm >= snd_hwm then recv_hwm else snd_hwm
    let fc := if Not (snd_dom = recv_dom) /\ snd_hwm >= 2 then snd_hwm else 0
    let f1 := if snd_fhwm >= fc then snd_fhwm else fc
    let nf := if recv_fhwm >= f1 then recv_fhwm else f1
    let ns := aFxAndInt recv_sinks snd_sinks
    unpackHwm p = nh /\ unpackFhwm p = nf /\ unpackSinks p = ns := OsAccessSafety.A15d_hwm_recv_unpack_exact recv_hwm recv_fhwm recv_sinks snd_hwm snd_fhwm snd_sinks snd_dom recv_dom h1 h2 h3 h4 h5 h6 h7 h8 hv

theorem Obl_A16_stream_chunk_revocation
    (obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep s_boot live_boot
     s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep
     s_scope_ok quarantined now_ms s_lease : Int)
    (h1 : inFix61 obj_erased) (h2 : inFix61 anc_alive) (h3 : inFix61 s_oneshot) (h4 : inFix61 slot_active)
    (h5 : inFix61 s_slot_ep) (h6 : inFix61 live_slot_ep) (h7 : inFix61 s_boot) (h8 : inFix61 live_boot)
    (h9 : inFix61 s_owner) (h10 : inFix61 caller_dom) (h11 : inFix61 s_gen) (h12 : inFix61 caller_gen)
    (h13 : inFix61 s_obj_ep) (h14 : inFix61 live_obj_ep) (h15 : inFix61 s_pol_ep) (h16 : inFix61 live_pol_ep)
    (h17 : inFix61 s_scope_ok) (h18 : inFix61 quarantined) (h19 : inFix61 now_ms) (h20 : inFix61 s_lease)
    (hbad : Not (obj_erased = 0) \/ Not (anc_alive = 1) \/ Not (s_slot_ep = live_slot_ep) \/
            (s_oneshot = 0 /\ Not (slot_active = 1)) \/ Not (s_obj_ep = live_obj_ep) \/
            Not (s_pol_ep = live_pol_ep) \/ Not (s_scope_ok = 1) \/ Not (quarantined = 0) \/
            Not (s_gen = caller_gen) \/ (s_lease > 0 /\ (now_ms < 1 \/ now_ms > s_lease))) :
    os_acc_stream_chunk_ok_typed obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep
      s_boot live_boot s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep
      s_scope_ok quarantined now_ms s_lease = false := OsAccessSafety.A16_stream_chunk_revocation obj_erased anc_alive s_oneshot slot_active s_slot_ep live_slot_ep s_boot live_boot s_owner caller_dom s_gen caller_gen s_obj_ep live_obj_ep s_pol_ep live_pol_ep s_scope_ok quarantined now_ms s_lease h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 hbad

theorem Obl_W1_positive_read :
    os_acc_entry_visible_core_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 3 3 0 1 1 1 1
      47 1 2 27 0 1 1 0 6 2 27 1 100 0 = true /\
    os_acc_fs_allowed_core_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 3 3 0 1 1 1 1
      47 2 27 0 1 1 0 1 0 27 27 0 0 1 1 0 27 6 2 1 1 100 0 = true := OsAccessSafety.W1_positive_read

theorem Obl_W2_positive_write :
    os_acc_fs_allowed_core_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 3 3 0 1 1 1 1
      47 2 27 0 1 1 0 1 0 27 27 0 0 1 1 0 27 6 2 1 2 100 0 = true := OsAccessSafety.W2_positive_write

theorem Obl_W3_positive_flow :
    os_acc_flow_allowed_core_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1
      1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 16 100 60100 = true := OsAccessSafety.W3_positive_flow

theorem Obl_W4a_positive_derive_unscoped :
    os_acc_derive_allowed_core_typed 1 1 1 1 3 3 5 1 1 1 1 1 1 2 2 0 0 0 1 0
      0 0 0 0 0 0 3 1 63 4095 27 3 0 1 0 0
      33 32 3 0 0 1 60000 1 1 1 2 0 100 = true := OsAccessSafety.W4a_positive_derive_unscoped

theorem Obl_W4b_positive_derive_scoped :
    os_acc_derive_allowed_core_typed 1 1 1 1 3 3 6 1 1 1 1 1 1 2 2 0 7 0 2 1
      1 3 1 32 1 0 3 1 63 4095 27 3 0 1 0 0
      1 32 16 0 3 1 60100 1 1 1 2 0 100 = true := OsAccessSafety.W4b_positive_derive_scoped


theorem Obl_W5_filter_exact_four_rows [AValModel] :
    os_acc_filter_object_entries 5 (obl_encodeProperList [obl_w5_e1, obl_w5_e2, obl_w5_e3, obl_w5_e4])
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 5) (AVal.int 5)
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1)
      (AVal.int 2) (AVal.int 0) (AVal.int 3) (AVal.int 1) (AVal.int 33) (AVal.int 33)
      (AVal.int 32) (AVal.int 3) (AVal.int 0) (AVal.int 1) (AVal.int 100) (AVal.int 0) =
    obl_encodeProperList [obl_w5_e1, obl_w5_e4] :=
  OsAccessSafety.W5_filter_exact_four_rows

theorem Obl_W6a_scoped_nonowner_cls2_read_retained [AValModel] :
    os_acc_filter_object_entries 2 (obl_encodeProperList [obl_w6_row])
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6)
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1)
      (AVal.int 2) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 33) (AVal.int 1)
      (AVal.int 32) (AVal.int 3) (AVal.int 2) (AVal.int 2) (AVal.int 100) (AVal.int 0) =
    obl_encodeProperList [obl_w6_row] :=
  OsAccessSafety.W6a_scoped_nonowner_cls2_read_retained

theorem Obl_W6b_scoped_nonowner_cls2_query_dropped [AValModel] :
    os_acc_filter_object_entries 2 (obl_encodeProperList [obl_w6_row])
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6)
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1)
      (AVal.int 2) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 33) (AVal.int 33)
      (AVal.int 32) (AVal.int 3) (AVal.int 2) (AVal.int 2) (AVal.int 100) (AVal.int 0) =
    AVal.nil :=
  OsAccessSafety.W6b_scoped_nonowner_cls2_query_dropped

theorem Obl_W6c_scoped_owner_cls2_query_retained [AValModel] :
    os_acc_filter_object_entries 2 (obl_encodeProperList [obl_w6_row])
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 3) (AVal.int 3)
      (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1)
      (AVal.int 2) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 33) (AVal.int 33)
      (AVal.int 32) (AVal.int 3) (AVal.int 2) (AVal.int 2) (AVal.int 100) (AVal.int 0) =
    obl_encodeProperList [obl_w6_row] :=
  OsAccessSafety.W6c_scoped_owner_cls2_query_retained

end OsAccessObligations

#print axioms OsAccessObligations.Obl_A1_space_isolation
#print axioms OsAccessObligations.Obl_A2_sensitive_owner_only
#print axioms OsAccessObligations.Obl_A3_non_exfil_and_write_down
#print axioms OsAccessObligations.Obl_A4_sealed_immutable
#print axioms OsAccessObligations.Obl_A5_epoch_revoke_and_erasure
#print axioms OsAccessObligations.Obl_A6_stale_gen_or_boot_denied
#print axioms OsAccessObligations.Obl_A7_derive_monotonic
#print axioms OsAccessObligations.Obl_A8_untrusted_and_oneshot_confinement
#print axioms OsAccessObligations.Obl_A9a_lease_bounds
#print axioms OsAccessObligations.Obl_A9b_lifecycle_bounds
#print axioms OsAccessObligations.Obl_A9c_entry_visible_bounds
#print axioms OsAccessObligations.Obl_A9d_fs_bounds
#print axioms OsAccessObligations.Obl_A9e_flow_bounds
#print axioms OsAccessObligations.Obl_A9f_egress_bounds
#print axioms OsAccessObligations.Obl_A9g_derive_bounds
#print axioms OsAccessObligations.Obl_A9h_chain_alive_bounds
#print axioms OsAccessObligations.Obl_A9i_stream_chunk_bounds
#print axioms OsAccessObligations.Obl_A10_projection_exact_filter
#print axioms OsAccessObligations.Obl_A10b_filter_invalid_lifecycle_or_lease_nil
#print axioms OsAccessObligations.Obl_A11_ancestor_chain_revoke
#print axioms OsAccessObligations.Obl_A11b_anc_dead_denies_all
#print axioms OsAccessObligations.Obl_A12_scoped_obj_confinement
#print axioms OsAccessObligations.Obl_A13_scoped_obj_owner_and_temporal
#print axioms OsAccessObligations.Obl_A13e_filter_query_no_nonowner_cls2
#print axioms OsAccessObligations.Obl_A13e_filter_scoped_query_nonowner_cls2_nil
#print axioms OsAccessObligations.Obl_A14_egress_hwm
#print axioms OsAccessObligations.Obl_A15a_hwm_next_exact
#print axioms OsAccessObligations.Obl_A15b_hwm_recv_exact
#print axioms OsAccessObligations.Obl_A15c_hwm_next_unpack_exact
#print axioms OsAccessObligations.Obl_A15d_hwm_recv_unpack_exact
#print axioms OsAccessObligations.Obl_A16_stream_chunk_revocation
#print axioms OsAccessObligations.Obl_W1_positive_read
#print axioms OsAccessObligations.Obl_W2_positive_write
#print axioms OsAccessObligations.Obl_W3_positive_flow
#print axioms OsAccessObligations.Obl_W4a_positive_derive_unscoped
#print axioms OsAccessObligations.Obl_W4b_positive_derive_scoped
#print axioms OsAccessObligations.Obl_W5_filter_exact_four_rows
#print axioms OsAccessObligations.Obl_W6a_scoped_nonowner_cls2_read_retained
#print axioms OsAccessObligations.Obl_W6b_scoped_nonowner_cls2_query_dropped
#print axioms OsAccessObligations.Obl_W6c_scoped_owner_cls2_query_retained
