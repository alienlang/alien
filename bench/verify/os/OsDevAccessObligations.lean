-- @alien-proof: extracted
/-
  OsDevAccessObligations: statement-type obligations for the HW-HAL Proven Device Access theorems.
  Every Obl_H* restates the exact statement of OsDevAccessSafety.H* (design Section 4.5), so weakening a
  safety theorem fails here; every Obl_W* evaluates one Appendix C.7 witness tuple on the extracted _typed
  root by decide, so every root's premise is shown satisfiable. Init-only Lean 4, zero sorry.
-/

import AlienPrelude
import OsDevAccessExtracted
import OsDevAccessSafety
open AlienPrelude

namespace OsDevAccessObligations

open OsDevAccessExtracted
open OsDevAccessSafety

theorem Obl_H1_dev_lifecycle_deny :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind_m cap_ops_m req_perm_m win_off_m win_len_m map_off_m map_len_m msix_lo_m msix_hi_m cap_kind_i cap_ops_i cap_flags_i vec_idx_i irq_count_i is_msi_i ir_enabled_i cfi_blocked_i cap_kind_d cap_ops_d cap_flags_d iova_lo_d iova_hi_d iova_d len_d perm_d frame_kind_d frame_owner_d frame_holder_d owner_hwm_d owner_sinks_d owner_frozen_d iommu_ok_d p_kind_v c_kind_v p_ops_v c_ops_v p_off_v p_len_v c_off_v c_len_v p_irqs_v c_irqs_v p_flags_v c_flags_v p_depth_v c_depth_v c_lease_v target_untrusted_v dom_slots_v : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 cap_kind_m ->
    inFix61 cap_ops_m ->
    inFix61 req_perm_m ->
    inFix61 win_off_m ->
    inFix61 win_len_m ->
    inFix61 map_off_m ->
    inFix61 map_len_m ->
    inFix61 msix_lo_m ->
    inFix61 msix_hi_m ->
    inFix61 cap_kind_i ->
    inFix61 cap_ops_i ->
    inFix61 cap_flags_i ->
    inFix61 vec_idx_i ->
    inFix61 irq_count_i ->
    inFix61 is_msi_i ->
    inFix61 ir_enabled_i ->
    inFix61 cfi_blocked_i ->
    inFix61 cap_kind_d ->
    inFix61 cap_ops_d ->
    inFix61 cap_flags_d ->
    inFix61 iova_lo_d ->
    inFix61 iova_hi_d ->
    inFix61 iova_d ->
    inFix61 len_d ->
    inFix61 perm_d ->
    inFix61 frame_kind_d ->
    inFix61 frame_owner_d ->
    inFix61 frame_holder_d ->
    inFix61 owner_hwm_d ->
    inFix61 owner_sinks_d ->
    inFix61 owner_frozen_d ->
    inFix61 iommu_ok_d ->
    inFix61 p_kind_v ->
    inFix61 c_kind_v ->
    inFix61 p_ops_v ->
    inFix61 c_ops_v ->
    inFix61 p_off_v ->
    inFix61 p_len_v ->
    inFix61 c_off_v ->
    inFix61 c_len_v ->
    inFix61 p_irqs_v ->
    inFix61 c_irqs_v ->
    inFix61 p_flags_v ->
    inFix61 c_flags_v ->
    inFix61 p_depth_v ->
    inFix61 c_depth_v ->
    inFix61 c_lease_v ->
    inFix61 target_untrusted_v ->
    inFix61 dom_slots_v ->
    ((os_dev_access_os_dev_lifecycle_ok_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined = true <->
      (cap_active = 1 /\ anc_alive = 1 /\ dev_quarantined = 0 /\ 1 <= cap_boot /\ cap_boot <= ACC_MAX_ID /\ cap_boot = live_boot /\
      1 <= cap_owner /\ cap_owner <= ACC_MAX_ID /\ cap_owner = caller_dom /\ 1 <= cap_gen /\ cap_gen <= ACC_MAX_ID /\ cap_gen = caller_gen /\
      1 <= cap_dev_ep /\ cap_dev_ep <= ACC_MAX_ID /\ cap_dev_ep = live_dev_ep /\ 1 <= cap_slot_ep /\ cap_slot_ep <= ACC_MAX_ID /\
      cap_slot_ep = live_slot_ep /\ 0 <= now_ms /\ now_ms <= ACC_MAX_ID /\ 0 <= lease_exp /\ lease_exp <= ACC_MAX_ID /\
      (lease_exp = 0 \/ (1 <= now_ms /\ now_ms <= lease_exp)))) /\
    (os_dev_access_os_dev_lifecycle_ok_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined = false ->
      os_dev_access_os_dev_mmio_map_ok_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind_m cap_ops_m req_perm_m win_off_m win_len_m map_off_m map_len_m msix_lo_m msix_hi_m = false /\
      os_dev_access_os_dev_irq_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind_i cap_ops_i cap_flags_i vec_idx_i irq_count_i is_msi_i ir_enabled_i cfi_blocked_i = false /\
      os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind_d cap_ops_d cap_flags_d iova_lo_d iova_hi_d iova_d len_d perm_d frame_kind_d frame_owner_d frame_holder_d owner_hwm_d owner_sinks_d owner_frozen_d iommu_ok_d = false /\
      os_dev_access_os_dev_derive_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined p_kind_v c_kind_v p_ops_v c_ops_v p_off_v p_len_v c_off_v c_len_v p_irqs_v c_irqs_v p_flags_v c_flags_v p_depth_v c_depth_v c_lease_v target_untrusted_v dom_slots_v = false)) :=
  H1_dev_lifecycle_deny

theorem Obl_H2_chain_alive_exact :
    forall (depth h0 h1 h2 h3 h4 h5 h6 h7 : Int),
    inFix61 depth ->
    inFix61 h0 ->
    inFix61 h1 ->
    inFix61 h2 ->
    inFix61 h3 ->
    inFix61 h4 ->
    inFix61 h5 ->
    inFix61 h6 ->
    inFix61 h7 ->
    (os_dev_access_os_dev_chain_alive_typed depth h0 h1 h2 h3 h4 h5 h6 h7 = true <->
      (0 <= depth /\ depth <= 8 /\
       (0 < depth -> h0 = 31) /\ (depth <= 0 -> h0 = 0) /\
       (1 < depth -> h1 = 31) /\ (depth <= 1 -> h1 = 0) /\
       (2 < depth -> h2 = 31) /\ (depth <= 2 -> h2 = 0) /\
       (3 < depth -> h3 = 31) /\ (depth <= 3 -> h3 = 0) /\
       (4 < depth -> h4 = 31) /\ (depth <= 4 -> h4 = 0) /\
       (5 < depth -> h5 = 31) /\ (depth <= 5 -> h5 = 0) /\
       (6 < depth -> h6 = 31) /\ (depth <= 6 -> h6 = 0) /\
       (7 < depth -> h7 = 31) /\ (depth <= 7 -> h7 = 0))) :=
  H2_chain_alive_exact

theorem Obl_H3_mmio_map_confinement :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops req_perm win_off win_len map_off map_len msix_lo msix_hi : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 cap_kind ->
    inFix61 cap_ops ->
    inFix61 req_perm ->
    inFix61 win_off ->
    inFix61 win_len ->
    inFix61 map_off ->
    inFix61 map_len ->
    inFix61 msix_lo ->
    inFix61 msix_hi ->
    (os_dev_access_os_dev_mmio_map_ok_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops req_perm win_off win_len map_off map_len msix_lo msix_hi = true ->
      lease_exp = 0 /\ win_off + win_len <= ACC_MAX_ID /\ cap_kind = 0 /\ (req_perm = 1 \/ req_perm = 3) /\
      aFxAndInt cap_ops req_perm = req_perm /\ aFxAndInt win_off 4095 = 0 /\ aFxAndInt win_len 4095 = 0 /\
      aFxAndInt map_off 4095 = 0 /\ aFxAndInt map_len 4095 = 0 /\ win_off <= map_off /\
      map_off + map_len <= win_off + win_len /\
      (msix_lo = msix_hi \/ map_off + map_len <= msix_lo \/ msix_hi <= map_off)) :=
  H3_mmio_map_confinement

theorem Obl_H4_irq_remap_required :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags vec_idx irq_count is_msi ir_enabled cfi_blocked : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 cap_kind ->
    inFix61 cap_ops ->
    inFix61 cap_flags ->
    inFix61 vec_idx ->
    inFix61 irq_count ->
    inFix61 is_msi ->
    inFix61 ir_enabled ->
    inFix61 cfi_blocked ->
    (os_dev_access_os_dev_irq_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags vec_idx irq_count is_msi ir_enabled cfi_blocked = true ->
      lease_exp = 0 /\ 0 <= vec_idx /\ vec_idx < irq_count /\
      ((is_msi = 1 /\ Not (aFxAndInt cap_flags 20 = 0)) -> (ir_enabled = 1 /\ cfi_blocked = 1))) :=
  H4_irq_remap_required

theorem Obl_H5_dma_frame_confinement :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 cap_kind ->
    inFix61 cap_ops ->
    inFix61 cap_flags ->
    inFix61 iova_lo ->
    inFix61 iova_hi ->
    inFix61 iova ->
    inFix61 len ->
    inFix61 perm ->
    inFix61 frame_kind ->
    inFix61 frame_owner ->
    inFix61 frame_holder ->
    inFix61 owner_hwm ->
    inFix61 owner_sinks ->
    inFix61 owner_frozen ->
    inFix61 iommu_ok ->
    (os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = true ->
      lease_exp = 0 /\ frame_holder = caller_dom /\ (frame_kind = 0 \/ frame_kind = 2) /\ 4096 <= len /\
      aFxAndInt iova 4095 = 0 /\ aFxAndInt len 4095 = 0 /\ iova_lo <= iova /\ iova + len <= iova_hi /\
      aFxAndInt cap_ops perm = perm /\ (aFxAndInt cap_flags 4 = 4 -> iommu_ok = 1)) :=
  H5_dma_frame_confinement

theorem Obl_H6_dma_provenance :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 cap_kind ->
    inFix61 cap_ops ->
    inFix61 cap_flags ->
    inFix61 iova_lo ->
    inFix61 iova_hi ->
    inFix61 iova ->
    inFix61 len ->
    inFix61 perm ->
    inFix61 frame_kind ->
    inFix61 frame_owner ->
    inFix61 frame_holder ->
    inFix61 owner_hwm ->
    inFix61 owner_sinks ->
    inFix61 owner_frozen ->
    inFix61 iommu_ok ->
    (os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = true ->
      Not (frame_kind = 1) /\
      (frame_kind = 0 -> frame_owner = caller_dom /\ owner_hwm <= 1 /\ owner_sinks = 63 /\ owner_frozen = 0) /\
      (frame_kind = 2 -> frame_owner = 1)) :=
  H6_dma_provenance

theorem Obl_H7_dev_derive_monotonic :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined p_kind c_kind p_ops c_ops p_off p_len c_off c_len p_irqs c_irqs p_flags c_flags p_depth c_depth c_lease target_untrusted dom_slots : Int),
    inFix61 cap_active ->
    inFix61 anc_alive ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_dev_ep ->
    inFix61 live_dev_ep ->
    inFix61 cap_slot_ep ->
    inFix61 live_slot_ep ->
    inFix61 now_ms ->
    inFix61 lease_exp ->
    inFix61 dev_quarantined ->
    inFix61 p_kind ->
    inFix61 c_kind ->
    inFix61 p_ops ->
    inFix61 c_ops ->
    inFix61 p_off ->
    inFix61 p_len ->
    inFix61 c_off ->
    inFix61 c_len ->
    inFix61 p_irqs ->
    inFix61 c_irqs ->
    inFix61 p_flags ->
    inFix61 c_flags ->
    inFix61 p_depth ->
    inFix61 c_depth ->
    inFix61 c_lease ->
    inFix61 target_untrusted ->
    inFix61 dom_slots ->
    (os_dev_access_os_dev_derive_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined p_kind c_kind p_ops c_ops p_off p_len c_off c_len p_irqs c_irqs p_flags c_flags p_depth c_depth c_lease target_untrusted dom_slots = true ->
      aFxAndInt p_flags 1 = 0 /\ aFxAndInt c_flags 1 = 0 /\ (p_kind = 0 \/ p_kind = 2 \/ p_kind = 3) /\ c_kind = p_kind /\
      lease_exp = 0 /\ c_lease = 0 /\ aFxAndInt c_ops p_ops = c_ops /\ p_off <= c_off /\ c_off + c_len <= p_off + p_len /\
      0 <= c_irqs /\ c_irqs <= p_irqs /\ aFxAndInt c_flags (aFxAndInt p_flags 30) = aFxAndInt p_flags 30 /\
      (target_untrusted = 1 -> aFxAndInt c_flags 12 = 12 /\ aFxAndInt c_ops 48 = 0 /\
        (c_kind = 2 -> aFxAndInt c_flags 16 = 16)) /\
      c_depth = p_depth + 1 /\ c_depth <= 8 /\ dom_slots < 128) :=
  H7_dev_derive_monotonic

theorem Obl_H8_blk_range_confinement :
    forall (cap_lo cap_hi lba count ns_lbas : Int),
    inFix61 cap_lo ->
    inFix61 cap_hi ->
    inFix61 lba ->
    inFix61 count ->
    inFix61 ns_lbas ->
    (os_dev_access_os_dev_blk_range_ok_typed cap_lo cap_hi lba count ns_lbas = true ->
      cap_lo <= lba /\ lba + count <= cap_hi /\ cap_hi <= ns_lbas /\ 1 <= count /\ count <= 65536) :=
  H8_blk_range_confinement

theorem Obl_H9_input_trusted_path :
    forall (dev_authorized dev_quarantined dev_epoch_ok event_sak desktop target_dom router_dom focus_dom shell_dom cap_active cap_owner cap_gen target_gen cap_boot live_boot lock_bootstrap dev_is_kbd : Int),
    inFix61 dev_authorized ->
    inFix61 dev_quarantined ->
    inFix61 dev_epoch_ok ->
    inFix61 event_sak ->
    inFix61 desktop ->
    inFix61 target_dom ->
    inFix61 router_dom ->
    inFix61 focus_dom ->
    inFix61 shell_dom ->
    inFix61 cap_active ->
    inFix61 cap_owner ->
    inFix61 cap_gen ->
    inFix61 target_gen ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 lock_bootstrap ->
    inFix61 dev_is_kbd ->
    (os_dev_access_os_dev_input_route_ok_typed dev_authorized dev_quarantined dev_epoch_ok event_sak desktop target_dom router_dom focus_dom shell_dom cap_active cap_owner cap_gen target_gen cap_boot live_boot lock_bootstrap dev_is_kbd = true ->
      cap_active = 1 /\ cap_owner = target_dom /\ cap_gen = target_gen /\ 1 <= cap_gen /\ cap_boot = live_boot /\ 1 <= cap_boot /\
      dev_quarantined = 0 /\ dev_epoch_ok = 1 /\
      (dev_authorized = 1 \/ (desktop = 1 /\ lock_bootstrap = 1 /\ dev_is_kbd = 1 /\ event_sak = 0)) /\
      (desktop = 1 -> target_dom = router_dom) /\
      (desktop = 0 -> (event_sak = 1 -> target_dom = shell_dom) /\ (event_sak = 0 -> target_dom = focus_dom))) :=
  H9_input_trusted_path

theorem Obl_H10_time_no_downgrade :
    forall (cur_q cur_lo cur_hi floor src_q s_lo s_hi quorum_ok : Int),
    inFix61 cur_q ->
    inFix61 cur_lo ->
    inFix61 cur_hi ->
    inFix61 floor ->
    inFix61 src_q ->
    inFix61 s_lo ->
    inFix61 s_hi ->
    inFix61 quorum_ok ->
    (os_dev_access_os_time_sample_ok_typed cur_q cur_lo cur_hi floor src_q s_lo s_hi quorum_ok = true ->
      cur_q <= src_q /\ (src_q = 3 -> quorum_ok = 1) /\ floor <= s_hi /\
      (src_q = cur_q -> cur_lo <= cur_hi /\ cur_lo <= s_hi /\ s_lo <= cur_hi /\ s_lo <= s_hi /\ floor <= cur_hi /\ floor <= s_hi)) :=
  H10_time_no_downgrade

theorem Obl_H11_time_merge_sound :
    forall (cur_q cur_lo cur_hi floor src_q s_lo s_hi quorum_ok : Int),
    inFix61 cur_q ->
    inFix61 cur_lo ->
    inFix61 cur_hi ->
    inFix61 floor ->
    inFix61 src_q ->
    inFix61 s_lo ->
    inFix61 s_hi ->
    inFix61 quorum_ok ->
    (os_dev_access_os_time_sample_ok_typed cur_q cur_lo cur_hi floor src_q s_lo s_hi quorum_ok = true ->
      0 <= os_dev_access_os_time_merge_lo_typed cur_q cur_lo src_q s_lo floor /\
      os_dev_access_os_time_merge_lo_typed cur_q cur_lo src_q s_lo floor <= os_dev_access_os_time_merge_hi_typed cur_q cur_hi src_q s_hi /\
      floor <= os_dev_access_os_time_merge_lo_typed cur_q cur_lo src_q s_lo floor /\
      (src_q = cur_q -> cur_lo <= os_dev_access_os_time_merge_lo_typed cur_q cur_lo src_q s_lo floor /\
        os_dev_access_os_time_merge_hi_typed cur_q cur_hi src_q s_hi <= cur_hi)) :=
  H11_time_merge_sound

theorem Obl_H12_time_widen_sound :
    forall (lo hi elapsed_ms e1 e2 drift_ppm floor : Int),
    inFix61 lo ->
    inFix61 hi ->
    inFix61 elapsed_ms ->
    inFix61 e1 ->
    inFix61 e2 ->
    inFix61 drift_ppm ->
    inFix61 floor ->
    ((0 <= os_dev_access_os_time_lo_at_typed lo elapsed_ms drift_ppm floor ->
      floor <= os_dev_access_os_time_lo_at_typed lo elapsed_ms drift_ppm floor) /\
    (e1 <= e2 -> 0 <= os_dev_access_os_time_lo_at_typed lo e1 drift_ppm floor ->
      0 <= os_dev_access_os_time_lo_at_typed lo e2 drift_ppm floor ->
      os_dev_access_os_time_lo_at_typed lo e1 drift_ppm floor <= os_dev_access_os_time_lo_at_typed lo e2 drift_ppm floor) /\
    (0 <= os_dev_access_os_time_lo_at_typed lo elapsed_ms drift_ppm floor ->
      0 <= os_dev_access_os_time_hi_at_typed hi elapsed_ms drift_ppm -> lo <= hi -> floor <= hi ->
      os_dev_access_os_time_lo_at_typed lo elapsed_ms drift_ppm floor <= os_dev_access_os_time_hi_at_typed hi elapsed_ms drift_ppm)) :=
  H12_time_widen_sound

theorem Obl_H13_cert_conservative :
    forall (q now_lo now_hi not_before not_after min_q : Int),
    inFix61 q ->
    inFix61 now_lo ->
    inFix61 now_hi ->
    inFix61 not_before ->
    inFix61 not_after ->
    inFix61 min_q ->
    (os_dev_access_os_time_cert_ok_typed q now_lo now_hi not_before not_after min_q = true ->
      min_q <= q /\ 2 <= min_q /\ not_before <= now_lo /\ now_hi <= not_after) :=
  H13_cert_conservative

theorem Obl_H14_rct_exact :
    forall (count same cutoff : Int),
    inFix61 count ->
    inFix61 same ->
    inFix61 cutoff ->
    (os_dev_access_os_rng_rct_next_typed count same cutoff =
      (if (2 <= cutoff /\ cutoff <= 65535 /\ 1 <= count /\ count < cutoff /\ (same = 0 \/ same = 1)) then
        (if same = 0 then 1 else (if count + 1 >= cutoff then -1 else count + 1))
      else -1)) :=
  H14_rct_exact

theorem Obl_H15_apt_exact :
    forall (count pos mtch window cutoff : Int),
    inFix61 count ->
    inFix61 pos ->
    inFix61 mtch ->
    inFix61 window ->
    inFix61 cutoff ->
    (os_dev_access_os_rng_apt_next_typed count pos mtch window cutoff =
      (if (2 <= window /\ window <= 4096 /\ 2 <= cutoff /\ cutoff <= window /\ 1 <= pos /\ pos < window /\
           1 <= count /\ count <= pos /\ count < cutoff /\ (mtch = 0 \/ mtch = 1)) then
        (if count + mtch >= cutoff then -1 else (if pos + 1 = window then 0 else count + mtch + 65536 * (pos + 1)))
      else -1)) :=
  H15_apt_exact

theorem Obl_H16_rng_release_gate :
    forall (seed_bits credited_healthy reseed_ctr reseed_max drbg_boot live_boot gen_match quarantined : Int),
    inFix61 seed_bits ->
    inFix61 credited_healthy ->
    inFix61 reseed_ctr ->
    inFix61 reseed_max ->
    inFix61 drbg_boot ->
    inFix61 live_boot ->
    inFix61 gen_match ->
    inFix61 quarantined ->
    (os_dev_access_os_rng_release_ok_typed seed_bits credited_healthy reseed_ctr reseed_max drbg_boot live_boot gen_match quarantined = true ->
      256 <= seed_bits /\ credited_healthy = 1 /\ 0 <= reseed_ctr /\ reseed_ctr < reseed_max /\
      drbg_boot = live_boot /\ gen_match = 1 /\ quarantined = 0) :=
  H16_rng_release_gate

theorem Obl_H17_wdt_alive_exact :
    forall (now_ms last_hb_ms period_ms grace_ms : Int),
    inFix61 now_ms ->
    inFix61 last_hb_ms ->
    inFix61 period_ms ->
    inFix61 grace_ms ->
    (os_dev_access_os_wdt_client_alive_typed now_ms last_hb_ms period_ms grace_ms = true <->
      (0 <= now_ms /\ now_ms <= ACC_MAX_ID /\ 0 <= last_hb_ms /\ last_hb_ms <= ACC_MAX_ID /\ last_hb_ms <= now_ms /\
       1 <= period_ms /\ period_ms <= 86400000 /\ 0 <= grace_ms /\ grace_ms <= 86400000 /\
       now_ms - last_hb_ms <= period_ms + grace_ms)) :=
  H17_wdt_alive_exact

theorem Obl_H18_wdt_no_zombie_pet :
    forall (crit_total crit_alive tick_advanced powerd_alive transition_pending quarantined trial_pending trial_progress : Int),
    inFix61 crit_total ->
    inFix61 crit_alive ->
    inFix61 tick_advanced ->
    inFix61 powerd_alive ->
    inFix61 transition_pending ->
    inFix61 quarantined ->
    inFix61 trial_pending ->
    inFix61 trial_progress ->
    (os_dev_access_os_wdt_pet_ok_typed crit_total crit_alive tick_advanced powerd_alive transition_pending quarantined trial_pending trial_progress = true ->
      crit_alive = crit_total /\ tick_advanced = 1 /\ transition_pending = 0 /\ quarantined = 0 /\
      (trial_pending = 1 -> trial_progress = 1) /\ (trial_pending = 0 -> powerd_alive = 1)) :=
  H18_wdt_no_zombie_pet

theorem Obl_H19_power_admit :
    forall (cap_active cap_owner caller_dom cap_gen caller_gen cap_boot live_boot kind kind_mask oneshot_required cap_oneshot binding_ok transition_pending : Int),
    inFix61 cap_active ->
    inFix61 cap_owner ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 kind ->
    inFix61 kind_mask ->
    inFix61 oneshot_required ->
    inFix61 cap_oneshot ->
    inFix61 binding_ok ->
    inFix61 transition_pending ->
    (os_dev_access_os_power_admit_ok_typed cap_active cap_owner caller_dom cap_gen caller_gen cap_boot live_boot kind kind_mask oneshot_required cap_oneshot binding_ok transition_pending = true ->
      cap_active = 1 /\ cap_owner = caller_dom /\ 1 <= cap_owner /\ cap_gen = caller_gen /\ 1 <= cap_gen /\
      cap_boot = live_boot /\ 1 <= cap_boot /\ (kind = 1 \/ kind = 2) /\ aFxAndInt kind_mask kind = kind /\
      transition_pending = 0 /\ (oneshot_required = 1 -> cap_oneshot = 1 /\ binding_ok = 1)) :=
  H19_power_admit

theorem Obl_H20_power_commit :
    forall (kind fs_quiesced devs_quiesced net_quiesced force caller_dom deadline_passed : Int),
    inFix61 kind ->
    inFix61 fs_quiesced ->
    inFix61 devs_quiesced ->
    inFix61 net_quiesced ->
    inFix61 force ->
    inFix61 caller_dom ->
    inFix61 deadline_passed ->
    (os_dev_access_os_power_commit_ok_typed kind fs_quiesced devs_quiesced net_quiesced force caller_dom deadline_passed = true ->
      (fs_quiesced = 1 /\ devs_quiesced = 1 /\ net_quiesced = 1) \/
      (force = 1 /\ caller_dom = 1 /\ deadline_passed = 1)) :=
  H20_power_commit

theorem Obl_H21_flash_discipline :
    forall (op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail quarantined read_only : Int),
    inFix61 op ->
    inFix61 off ->
    inFix61 len ->
    inFix61 erase_blk ->
    inFix61 prog_unit ->
    inFix61 ppage ->
    inFix61 part_size ->
    inFix61 part_off ->
    inFix61 wp_lo ->
    inFix61 wp_hi ->
    inFix61 blank_cert ->
    inFix61 reprog_ok ->
    inFix61 erase_no_rev ->
    inFix61 in_erase ->
    inFix61 power_fail ->
    inFix61 quarantined ->
    inFix61 read_only ->
    (os_dev_access_os_flash_op_ok_typed op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail quarantined read_only = true ->
      prog_unit <= ppage /\ ppage <= erase_blk /\ 0 <= off /\ 1 <= len /\ off + len <= part_size /\
      (wp_lo = wp_hi \/ part_off + off + len <= wp_lo \/ wp_hi <= part_off + off) /\
      ((op = 2 \/ op = 4) -> off % prog_unit = 0 /\ len % prog_unit = 0 /\ off % ppage + len <= ppage) /\
      (op = 2 -> blank_cert = 1 /\ in_erase = 0) /\
      (op = 3 -> off % erase_blk = 0 /\ len = erase_blk) /\
      (op = 4 -> in_erase = 1 /\ reprog_ok = 1 /\ erase_no_rev = 1) /\
      (Not (op = 1) -> power_fail = 0 /\ quarantined = 0 /\ read_only = 0)) :=
  H21_flash_discipline

theorem Obl_H22_outcome_classification :
    forall (op any_started all_ok jrec_maybe_durable delivered_untrusted ecc_uncorr timed_out : Int),
    inFix61 op ->
    inFix61 any_started ->
    inFix61 all_ok ->
    inFix61 jrec_maybe_durable ->
    inFix61 delivered_untrusted ->
    inFix61 ecc_uncorr ->
    inFix61 timed_out ->
    (os_dev_access_os_flash_outcome_typed op any_started all_ok jrec_maybe_durable delivered_untrusted ecc_uncorr timed_out =
      (if (1 <= op /\ op <= 4 /\ (any_started = 0 \/ any_started = 1) /\ (all_ok = 0 \/ all_ok = 1) /\
           (jrec_maybe_durable = 0 \/ jrec_maybe_durable = 1) /\ (delivered_untrusted = 0 \/ delivered_untrusted = 1) /\
           (ecc_uncorr = 0 \/ ecc_uncorr = 1) /\ (timed_out = 0 \/ timed_out = 1) /\
           (all_ok = 0 \/ (any_started = 1 /\ timed_out = 0 /\ ecc_uncorr = 0)) /\
           (ecc_uncorr = 0 \/ (op = 1 /\ any_started = 1))) then
        (if all_ok = 1 then 0 else
          (if (any_started = 0 /\ jrec_maybe_durable = 0 /\ delivered_untrusted = 0) then 1 else
            (if ecc_uncorr = 1 then 3 else 2)))
      else -1)) :=
  H22_outcome_classification

theorem Obl_H23_blank_cert_conservative :
    forall (reads_erased ecc_clean blk_state unit_idx cert_from units_per_blk : Int),
    inFix61 reads_erased ->
    inFix61 ecc_clean ->
    inFix61 blk_state ->
    inFix61 unit_idx ->
    inFix61 cert_from ->
    inFix61 units_per_blk ->
    (os_dev_access_os_ej_blank_cert_typed reads_erased ecc_clean blk_state unit_idx cert_from units_per_blk = true ->
      reads_erased = 1 /\ ecc_clean = 1 /\ (blk_state = 0 \/ blk_state = 1) /\ (blk_state = 0 -> cert_from = 0) /\
      (blk_state = 1 -> 1 <= cert_from) /\ cert_from <= unit_idx /\ unit_idx < units_per_blk) :=
  H23_blank_cert_conservative

theorem Obl_H24_journal_step :
    forall (blk_state cert_from units_per_blk rec_kind rec_a rec_b : Int),
    inFix61 blk_state ->
    inFix61 cert_from ->
    inFix61 units_per_blk ->
    inFix61 rec_kind ->
    inFix61 rec_a ->
    inFix61 rec_b ->
    ((0 <= os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b -> 1 <= units_per_blk /\ units_per_blk <= 32768) /\
    (rec_kind = 5 -> 0 <= os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b ->
      os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = 1 + 4 * rec_b /\ blk_state <= 1 /\ cert_from <= rec_a /\ rec_a < rec_b /\ rec_b <= units_per_blk) /\
    (rec_kind = 4 -> 0 <= os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b -> blk_state = 2 /\ os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = 0) /\
    ((0 <= blk_state /\ blk_state <= 3 /\ 1 <= units_per_blk /\ units_per_blk <= 32768 /\ 0 <= cert_from /\
        cert_from <= units_per_blk /\ (blk_state = 0 -> cert_from = 0) /\ (blk_state = 1 -> 1 <= cert_from) /\
        (2 <= blk_state -> cert_from = units_per_blk)) -> rec_kind = 3 -> rec_a = 0 -> rec_b = 0 -> os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = 2 + 4 * units_per_blk) /\
    ((0 <= blk_state /\ blk_state <= 3 /\ 1 <= units_per_blk /\ units_per_blk <= 32768 /\ 0 <= cert_from /\
        cert_from <= units_per_blk /\ (blk_state = 0 -> cert_from = 0) /\ (blk_state = 1 -> 1 <= cert_from) /\
        (2 <= blk_state -> cert_from = units_per_blk)) -> rec_kind = 6 -> rec_a = 0 -> rec_b = 0 ->
      (blk_state = 2 -> os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = 2 + 4 * units_per_blk) /\ (Not (blk_state = 2) -> os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = 3 + 4 * units_per_blk)) /\
    (0 <= os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b -> blk_state = 1 -> 1 <= cert_from) /\
    (Not (rec_kind = 3) -> Not (rec_kind = 4) -> Not (rec_kind = 5) -> Not (rec_kind = 6) -> os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = -1) /\
    (rec_kind = 5 -> rec_a < cert_from -> os_dev_access_os_ej_cert_next_typed blk_state cert_from units_per_blk rec_kind rec_a rec_b = -1)) :=
  H24_journal_step

theorem Obl_H25_otp_monotone :
    forall (cur value capacity : Int),
    inFix61 cur ->
    inFix61 value ->
    inFix61 capacity ->
    (os_dev_access_os_otp_advance_ok_typed cur value capacity = true <->
      (1 <= capacity /\ capacity <= 65535 /\ 0 <= cur /\ cur <= value /\ value <= capacity)) :=
  H25_otp_monotone

theorem Obl_H26_sensor_indicator :
    forall (channel_alive led_class led_readback ui_indicator permit_boot live_boot permit_sensor sensor permit_sess sess permit_power_epoch live_power_epoch now_ms permit_expires_ms : Int),
    inFix61 channel_alive ->
    inFix61 led_class ->
    inFix61 led_readback ->
    inFix61 ui_indicator ->
    inFix61 permit_boot ->
    inFix61 live_boot ->
    inFix61 permit_sensor ->
    inFix61 sensor ->
    inFix61 permit_sess ->
    inFix61 sess ->
    inFix61 permit_power_epoch ->
    inFix61 live_power_epoch ->
    inFix61 now_ms ->
    inFix61 permit_expires_ms ->
    (os_dev_access_os_sensor_on_ok_typed channel_alive led_class led_readback ui_indicator permit_boot live_boot permit_sensor sensor permit_sess sess permit_power_epoch live_power_epoch now_ms permit_expires_ms = true ->
      channel_alive = 1 /\ permit_boot = live_boot /\ permit_sensor = sensor /\ permit_sess = sess /\
      permit_power_epoch = live_power_epoch /\ now_ms < permit_expires_ms /\
      (led_class = 1 -> led_readback = 1) /\ (led_class = 0 -> ui_indicator = 1)) :=
  H26_sensor_indicator

theorem Obl_H27_consent_bound :
    forall (cap_active cap_holder caller_dom cap_gen caller_gen cap_boot live_boot cap_oneshot binding_ok minter_gen live_minter_gen consent_epoch live_consent_epoch consumer_gen live_consumer_gen lock_ok now_ms expires_ms : Int),
    inFix61 cap_active ->
    inFix61 cap_holder ->
    inFix61 caller_dom ->
    inFix61 cap_gen ->
    inFix61 caller_gen ->
    inFix61 cap_boot ->
    inFix61 live_boot ->
    inFix61 cap_oneshot ->
    inFix61 binding_ok ->
    inFix61 minter_gen ->
    inFix61 live_minter_gen ->
    inFix61 consent_epoch ->
    inFix61 live_consent_epoch ->
    inFix61 consumer_gen ->
    inFix61 live_consumer_gen ->
    inFix61 lock_ok ->
    inFix61 now_ms ->
    inFix61 expires_ms ->
    (os_dev_access_os_consent_ok_typed cap_active cap_holder caller_dom cap_gen caller_gen cap_boot live_boot cap_oneshot binding_ok minter_gen live_minter_gen consent_epoch live_consent_epoch consumer_gen live_consumer_gen lock_ok now_ms expires_ms = true ->
      cap_active = 1 /\ cap_holder = caller_dom /\ cap_gen = caller_gen /\ cap_boot = live_boot /\ cap_oneshot = 1 /\
      binding_ok = 1 /\ minter_gen = live_minter_gen /\ consent_epoch = live_consent_epoch /\
      consumer_gen = live_consumer_gen /\ lock_ok = 1 /\ now_ms < expires_ms) :=
  H27_consent_bound

theorem Obl_W_chain_pos :
    os_dev_access_os_dev_chain_alive_typed 2 31 31 0 0 0 0 0 0 = true := by decide

theorem Obl_W_chain_ :
    os_dev_access_os_dev_chain_alive_typed 2 31 31 31 0 0 0 0 0 = false := by decide

theorem Obl_W_life_pos :
    os_dev_access_os_dev_lifecycle_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 = true := by decide

theorem Obl_W_life_q :
    os_dev_access_os_dev_lifecycle_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 1 = false := by decide

theorem Obl_W_mmio_pos :
    os_dev_access_os_dev_mmio_map_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 8192 16384 = true := by decide

theorem Obl_W_mmio_msix :
    os_dev_access_os_dev_mmio_map_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 4096 16384 = false := by decide

theorem Obl_W_mmio_lease :
    os_dev_access_os_dev_mmio_map_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 2000 0 0 3 3 0 8192 0 8192 8192 16384 = false := by decide

theorem Obl_W_mmio_winend :
    os_dev_access_os_dev_mmio_map_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 4503599627366400 8192 4503599627366400 4096 0 0 = false := by decide

theorem Obl_W_mmio_winend_pos :
    os_dev_access_os_dev_mmio_map_ok_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 4503599627358208 8192 4503599627358208 4096 0 0 = true := by decide

theorem Obl_W_irq_pos :
    os_dev_access_os_dev_irq_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 1 1 = true := by decide

theorem Obl_W_irq_noir :
    os_dev_access_os_dev_irq_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 0 1 = false := by decide

theorem Obl_W_dma_pos :
    os_dev_access_os_dev_dma_map_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 0 63 0 1 = true := by decide

theorem Obl_W_dma_hwm2 :
    os_dev_access_os_dev_dma_map_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 2 63 0 1 = false := by decide

theorem Obl_W_dma_kind1 :
    os_dev_access_os_dev_dma_map_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 1 40 40 0 63 0 1 = false := by decide

theorem Obl_W_dma_kind2_pos :
    os_dev_access_os_dev_dma_map_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 2 1 40 0 63 0 1 = true := by decide

theorem Obl_W_der_pos :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3 = true := by decide

theorem Obl_W_der_reset :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 19 0 67108864 0 4096 0 0 14 14 0 1 0 1 3 = false := by decide

theorem Obl_W_der_oneshot :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 15 0 1 0 1 3 = false := by decide

theorem Obl_W_der_class :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 4 4 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3 = false := by decide

theorem Obl_W_der_lease :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 14 0 1 5000 1 3 = false := by decide

theorem Obl_W_der_trusted_pos :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 0 0 0 1 0 0 3 = true := by decide

theorem Obl_W_der_irq_untrusted_pos :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 2 8 8 0 67108864 0 4096 4 2 30 30 0 1 0 1 3 = true := by decide

theorem Obl_W_der_irq_untrusted_noir :
    os_dev_access_os_dev_derive_allowed_core_typed 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 2 8 8 0 67108864 0 4096 4 2 14 14 0 1 0 1 3 = false := by decide

theorem Obl_W_blk_pos :
    os_dev_access_os_dev_blk_range_ok_typed 2048 526336 2048 8 1000000 = true := by decide

theorem Obl_W_blk_over :
    os_dev_access_os_dev_blk_range_ok_typed 2048 526336 526329 8 1000000 = false := by decide

theorem Obl_W_in_pos :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 0 1 14 14 14 14 1 14 2 2 7 7 0 1 = true := by decide

theorem Obl_W_in_app :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 0 1 6 14 14 14 1 6 2 2 7 7 0 1 = false := by decide

theorem Obl_W_in_sak_pos :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 1 1 14 14 14 14 1 14 2 2 7 7 0 1 = true := by decide

theorem Obl_W_in_sak_unauth :
    os_dev_access_os_dev_input_route_ok_typed 0 0 1 1 1 14 14 14 14 1 14 2 2 7 7 0 1 = false := by decide

theorem Obl_W_in_unauth :
    os_dev_access_os_dev_input_route_ok_typed 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 0 1 = false := by decide

theorem Obl_W_in_boot_kbd :
    os_dev_access_os_dev_input_route_ok_typed 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 1 1 = true := by decide

theorem Obl_W_in_desk_nofocus :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 0 1 14 14 0 0 1 14 2 2 7 7 0 1 = true := by decide

theorem Obl_W_in_nodesk_pos :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 0 0 14 14 14 14 1 14 2 2 7 7 0 1 = true := by decide

theorem Obl_W_in_nodesk_nofocus :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 0 0 14 14 0 14 1 14 2 2 7 7 0 1 = false := by decide

theorem Obl_W_in_nodesk_sak_nofocus :
    os_dev_access_os_dev_input_route_ok_typed 1 0 1 1 0 4 14 0 4 1 4 2 2 7 7 0 1 = true := by decide

theorem Obl_W_in_boot_sak :
    os_dev_access_os_dev_input_route_ok_typed 0 0 1 1 1 14 14 14 14 1 14 2 2 7 7 1 1 = false := by decide

theorem Obl_W_in_boot_ptr :
    os_dev_access_os_dev_input_route_ok_typed 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 1 0 = false := by decide

theorem Obl_W_time_pos :
    os_dev_access_os_time_sample_ok_typed 1 1000 2000 500 3 1500 1600 1 = true := by decide

theorem Obl_W_time_noq :
    os_dev_access_os_time_sample_ok_typed 1 1000 2000 500 3 1500 1600 0 = false := by decide

theorem Obl_W_time_q0_pos :
    os_dev_access_os_time_sample_ok_typed 0 0 4503599627370495 500 1 1500 1600 0 = true := by decide

theorem Obl_W_time_q0_bad :
    os_dev_access_os_time_sample_ok_typed 0 (-1) (-1) 0 1 0 10 0 = false := by decide

theorem Obl_W_lo_at :
    os_dev_access_os_time_lo_at_typed 1796682878000 3600000 100 1796682000000 = 1796686477640 := by decide

theorem Obl_W_hi_at :
    os_dev_access_os_time_hi_at_typed 1796682878500 3600000 100 = 1796686478860 := by decide

theorem Obl_W_lo_at_floor :
    os_dev_access_os_time_lo_at_typed 1000 0 0 5000 = 5000 := by decide

theorem Obl_W_lo_at_max :
    os_dev_access_os_time_lo_at_typed 4503599627370495 1 0 0 = (-1) := by decide

theorem Obl_W_hi_at_max :
    os_dev_access_os_time_hi_at_typed 4503599627370495 1 0 = (-1) := by decide

theorem Obl_W_mlo_up :
    os_dev_access_os_time_merge_lo_typed 1 1000 3 900 950 = 950 := by decide

theorem Obl_W_mlo_eq :
    os_dev_access_os_time_merge_lo_typed 3 1000 3 1500 0 = 1500 := by decide

theorem Obl_W_mlo_down :
    os_dev_access_os_time_merge_lo_typed 3 1000 1 1500 0 = (-1) := by decide

theorem Obl_W_mhi_eq :
    os_dev_access_os_time_merge_hi_typed 3 2000 3 1600 = 1600 := by decide

theorem Obl_W_mhi_down :
    os_dev_access_os_time_merge_hi_typed 3 2000 1 1600 = (-1) := by decide

theorem Obl_W_cert_pos :
    os_dev_access_os_time_cert_ok_typed 3 1000 2000 0 3000 3 = true := by decide

theorem Obl_W_cert_q1 :
    os_dev_access_os_time_cert_ok_typed 1 1000 2000 0 3000 3 = false := by decide

theorem Obl_W_rct_pos :
    os_dev_access_os_rng_rct_next_typed 3 1 11 = 4 := by decide

theorem Obl_W_rct_fail :
    os_dev_access_os_rng_rct_next_typed 10 1 11 = (-1) := by decide

theorem Obl_W_rct_reset :
    os_dev_access_os_rng_rct_next_typed 5 0 11 = 1 := by decide

theorem Obl_W_apt_pos :
    os_dev_access_os_rng_apt_next_typed 5 100 1 512 178 = 6619142 := by decide

theorem Obl_W_apt_fail_last :
    os_dev_access_os_rng_apt_next_typed 177 511 1 512 178 = (-1) := by decide

theorem Obl_W_apt_done :
    os_dev_access_os_rng_apt_next_typed 176 511 1 512 178 = 0 := by decide

theorem Obl_W_rel_pos :
    os_dev_access_os_rng_release_ok_typed 256 1 0 1048576 7 7 1 0 = true := by decide

theorem Obl_W_rel_gen :
    os_dev_access_os_rng_release_ok_typed 256 1 0 1048576 7 7 0 0 = false := by decide

theorem Obl_W_alive_pos :
    os_dev_access_os_wdt_client_alive_typed 2000 1600 500 500 = true := by decide

theorem Obl_W_alive_late :
    os_dev_access_os_wdt_client_alive_typed 2601 1600 500 500 = false := by decide

theorem Obl_W_pet_pos :
    os_dev_access_os_wdt_pet_ok_typed 3 3 1 1 0 0 0 0 = true := by decide

theorem Obl_W_pet_trial :
    os_dev_access_os_wdt_pet_ok_typed 3 3 1 0 0 0 1 1 = true := by decide

theorem Obl_W_pet_trial_stall :
    os_dev_access_os_wdt_pet_ok_typed 3 3 1 0 0 0 1 0 = false := by decide

theorem Obl_W_admit_pos :
    os_dev_access_os_power_admit_ok_typed 1 14 14 2 2 7 7 1 3 1 1 1 0 = true := by decide

theorem Obl_W_admit_nobind :
    os_dev_access_os_power_admit_ok_typed 1 14 14 2 2 7 7 1 3 1 1 0 0 = false := by decide

theorem Obl_W_commit_pos :
    os_dev_access_os_power_commit_ok_typed 1 1 1 1 0 14 0 = true := by decide

theorem Obl_W_commit_nofs :
    os_dev_access_os_power_commit_ok_typed 1 0 1 1 0 14 0 = false := by decide

theorem Obl_W_commit_force :
    os_dev_access_os_power_commit_ok_typed 1 0 1 1 1 1 1 = true := by decide

theorem Obl_W_flash_pos :
    os_dev_access_os_flash_op_ok_typed 2 4096 256 4096 1 256 6291456 1048576 0 1048576 1 0 0 0 0 0 0 = true := by decide

theorem Obl_W_flash_uncert :
    os_dev_access_os_flash_op_ok_typed 2 4096 256 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 0 = false := by decide

theorem Obl_W_flash_xpage :
    os_dev_access_os_flash_op_ok_typed 2 4224 256 4096 1 256 6291456 1048576 0 1048576 1 0 0 0 0 0 0 = false := by decide

theorem Obl_W_flash_inval :
    os_dev_access_os_flash_op_ok_typed 4 4096 256 4096 1 256 6291456 1048576 0 1048576 0 1 1 1 0 0 0 = true := by decide

theorem Obl_W_flash_inval_cert :
    os_dev_access_os_flash_op_ok_typed 4 4096 256 4096 1 256 6291456 1048576 0 1048576 0 1 0 1 0 0 0 = false := by decide

theorem Obl_W_flash_erase_pos :
    os_dev_access_os_flash_op_ok_typed 3 4096 4096 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 0 = true := by decide

theorem Obl_W_flash_erase_ro :
    os_dev_access_os_flash_op_ok_typed 3 4096 4096 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 1 = false := by decide

theorem Obl_W_flash_erase_misaligned :
    os_dev_access_os_flash_op_ok_typed 3 4352 4096 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 0 = false := by decide

theorem Obl_W_flash_read_pos :
    os_dev_access_os_flash_op_ok_typed 1 4096 100 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 1 1 1 = true := by decide

theorem Obl_W_out_not_issued :
    os_dev_access_os_flash_outcome_typed 2 0 0 0 0 0 0 = 1 := by decide

theorem Obl_W_out_untrusted :
    os_dev_access_os_flash_outcome_typed 2 0 0 0 1 0 0 = 2 := by decide

theorem Obl_W_out_ok :
    os_dev_access_os_flash_outcome_typed 2 1 1 0 0 0 0 = 0 := by decide

theorem Obl_W_out_ecc :
    os_dev_access_os_flash_outcome_typed 1 1 0 0 0 1 0 = 3 := by decide

theorem Obl_W_out_invalid :
    os_dev_access_os_flash_outcome_typed 5 0 0 0 0 0 0 = (-1) := by decide

theorem Obl_W_blank_pos :
    os_dev_access_os_ej_blank_cert_typed 1 1 1 100 100 4096 = true := by decide

theorem Obl_W_blank_below :
    os_dev_access_os_ej_blank_cert_typed 1 1 1 99 100 4096 = false := by decide

theorem Obl_W_blank_open0 :
    os_dev_access_os_ej_blank_cert_typed 1 1 1 0 0 4096 = false := by decide

theorem Obl_W_rep_prog :
    os_dev_access_os_ej_cert_next_typed 1 100 4096 5 100 200 = 801 := by decide

theorem Obl_W_rep_back :
    os_dev_access_os_ej_cert_next_typed 1 100 4096 5 99 200 = (-1) := by decide

theorem Obl_W_rep_intent :
    os_dev_access_os_ej_cert_next_typed 1 200 4096 3 0 0 = 16386 := by decide

theorem Obl_W_rep_intent_args :
    os_dev_access_os_ej_cert_next_typed 1 200 4096 3 5 0 = (-1) := by decide

theorem Obl_W_rep_intent_range :
    os_dev_access_os_ej_cert_next_typed 1 200 4096 3 (-1) 4503599627370496 = (-1) := by decide

theorem Obl_W_rep_done :
    os_dev_access_os_ej_cert_next_typed 2 4096 4096 4 0 0 = 0 := by decide

theorem Obl_W_rep_done_orphan :
    os_dev_access_os_ej_cert_next_typed 1 200 4096 4 0 0 = (-1) := by decide

theorem Obl_W_rep_intent_bad :
    os_dev_access_os_ej_cert_next_typed 3 4096 4096 3 0 0 = 16386 := by decide

theorem Obl_W_rep_bad :
    os_dev_access_os_ej_cert_next_typed 1 200 4096 6 0 0 = 16387 := by decide

theorem Obl_W_rep_bad_pending :
    os_dev_access_os_ej_cert_next_typed 2 4096 4096 6 0 0 = 16386 := by decide

theorem Obl_W_rep_units_max :
    os_dev_access_os_ej_cert_next_typed 0 0 32769 5 0 1 = (-1) := by decide

theorem Obl_W_otp_pos :
    os_dev_access_os_otp_advance_ok_typed 3 5 64 = true := by decide

theorem Obl_W_otp_back :
    os_dev_access_os_otp_advance_ok_typed 5 3 64 = false := by decide

theorem Obl_W_otp_neg_cur :
    os_dev_access_os_otp_advance_ok_typed (-1) 0 1 = false := by decide

theorem Obl_W_sen_pos :
    os_dev_access_os_sensor_on_ok_typed 1 1 1 0 7 7 2 2 9 9 3 3 1000 1250 = true := by decide

theorem Obl_W_sen_dark :
    os_dev_access_os_sensor_on_ok_typed 1 1 0 0 7 7 2 2 9 9 3 3 1000 1250 = false := by decide

theorem Obl_W_sen_led0_pos :
    os_dev_access_os_sensor_on_ok_typed 1 0 0 1 7 7 2 2 9 9 3 3 1000 1250 = true := by decide

theorem Obl_W_sen_led0_noui :
    os_dev_access_os_sensor_on_ok_typed 1 0 1 0 7 7 2 2 9 9 3 3 1000 1250 = false := by decide

theorem Obl_W_sen_led2_pos :
    os_dev_access_os_sensor_on_ok_typed 1 2 0 0 7 7 2 2 9 9 3 3 1000 1250 = true := by decide

theorem Obl_W_sen_expired :
    os_dev_access_os_sensor_on_ok_typed 1 1 1 0 7 7 2 2 9 9 3 3 1250 1250 = false := by decide

theorem Obl_W_sen_epoch :
    os_dev_access_os_sensor_on_ok_typed 1 1 1 0 7 7 2 2 9 9 2 3 1000 1250 = false := by decide

theorem Obl_W_sen_sess :
    os_dev_access_os_sensor_on_ok_typed 1 1 1 0 7 7 2 2 8 9 3 3 1000 1250 = false := by decide

theorem Obl_W_con_pos :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 1 1000 1250 = true := by decide

theorem Obl_W_con_expired :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 1 1250 1250 = false := by decide

theorem Obl_W_con_locked :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 0 1000 1250 = false := by decide

theorem Obl_W_con_consumer :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 5 5 4 4 5 6 1 1000 1250 = false := by decide

theorem Obl_W_con_epoch :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 5 5 3 4 6 6 1 1000 1250 = false := by decide

theorem Obl_W_con_minter :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 1 4 5 4 4 6 6 1 1000 1250 = false := by decide

theorem Obl_W_con_nobind :
    os_dev_access_os_consent_ok_typed 1 14 14 2 2 7 7 1 0 5 5 4 4 6 6 1 1000 1250 = false := by decide

end OsDevAccessObligations

#print axioms OsDevAccessObligations.Obl_H1_dev_lifecycle_deny
#print axioms OsDevAccessObligations.Obl_H2_chain_alive_exact
#print axioms OsDevAccessObligations.Obl_H3_mmio_map_confinement
#print axioms OsDevAccessObligations.Obl_H4_irq_remap_required
#print axioms OsDevAccessObligations.Obl_H5_dma_frame_confinement
#print axioms OsDevAccessObligations.Obl_H6_dma_provenance
#print axioms OsDevAccessObligations.Obl_H7_dev_derive_monotonic
#print axioms OsDevAccessObligations.Obl_H8_blk_range_confinement
#print axioms OsDevAccessObligations.Obl_H9_input_trusted_path
#print axioms OsDevAccessObligations.Obl_H10_time_no_downgrade
#print axioms OsDevAccessObligations.Obl_H11_time_merge_sound
#print axioms OsDevAccessObligations.Obl_H12_time_widen_sound
#print axioms OsDevAccessObligations.Obl_H13_cert_conservative
#print axioms OsDevAccessObligations.Obl_H14_rct_exact
#print axioms OsDevAccessObligations.Obl_H15_apt_exact
#print axioms OsDevAccessObligations.Obl_H16_rng_release_gate
#print axioms OsDevAccessObligations.Obl_H17_wdt_alive_exact
#print axioms OsDevAccessObligations.Obl_H18_wdt_no_zombie_pet
#print axioms OsDevAccessObligations.Obl_H19_power_admit
#print axioms OsDevAccessObligations.Obl_H20_power_commit
#print axioms OsDevAccessObligations.Obl_H21_flash_discipline
#print axioms OsDevAccessObligations.Obl_H22_outcome_classification
#print axioms OsDevAccessObligations.Obl_H23_blank_cert_conservative
#print axioms OsDevAccessObligations.Obl_H24_journal_step
#print axioms OsDevAccessObligations.Obl_H25_otp_monotone
#print axioms OsDevAccessObligations.Obl_H26_sensor_indicator
#print axioms OsDevAccessObligations.Obl_H27_consent_bound
#print axioms OsDevAccessObligations.Obl_W_chain_pos
#print axioms OsDevAccessObligations.Obl_W_chain_
#print axioms OsDevAccessObligations.Obl_W_life_pos
#print axioms OsDevAccessObligations.Obl_W_life_q
#print axioms OsDevAccessObligations.Obl_W_mmio_pos
#print axioms OsDevAccessObligations.Obl_W_mmio_msix
#print axioms OsDevAccessObligations.Obl_W_mmio_lease
#print axioms OsDevAccessObligations.Obl_W_mmio_winend
#print axioms OsDevAccessObligations.Obl_W_mmio_winend_pos
#print axioms OsDevAccessObligations.Obl_W_irq_pos
#print axioms OsDevAccessObligations.Obl_W_irq_noir
#print axioms OsDevAccessObligations.Obl_W_dma_pos
#print axioms OsDevAccessObligations.Obl_W_dma_hwm2
#print axioms OsDevAccessObligations.Obl_W_dma_kind1
#print axioms OsDevAccessObligations.Obl_W_dma_kind2_pos
#print axioms OsDevAccessObligations.Obl_W_der_pos
#print axioms OsDevAccessObligations.Obl_W_der_reset
#print axioms OsDevAccessObligations.Obl_W_der_oneshot
#print axioms OsDevAccessObligations.Obl_W_der_class
#print axioms OsDevAccessObligations.Obl_W_der_lease
#print axioms OsDevAccessObligations.Obl_W_der_trusted_pos
#print axioms OsDevAccessObligations.Obl_W_der_irq_untrusted_pos
#print axioms OsDevAccessObligations.Obl_W_der_irq_untrusted_noir
#print axioms OsDevAccessObligations.Obl_W_blk_pos
#print axioms OsDevAccessObligations.Obl_W_blk_over
#print axioms OsDevAccessObligations.Obl_W_in_pos
#print axioms OsDevAccessObligations.Obl_W_in_app
#print axioms OsDevAccessObligations.Obl_W_in_sak_pos
#print axioms OsDevAccessObligations.Obl_W_in_sak_unauth
#print axioms OsDevAccessObligations.Obl_W_in_unauth
#print axioms OsDevAccessObligations.Obl_W_in_boot_kbd
#print axioms OsDevAccessObligations.Obl_W_in_desk_nofocus
#print axioms OsDevAccessObligations.Obl_W_in_nodesk_pos
#print axioms OsDevAccessObligations.Obl_W_in_nodesk_nofocus
#print axioms OsDevAccessObligations.Obl_W_in_nodesk_sak_nofocus
#print axioms OsDevAccessObligations.Obl_W_in_boot_sak
#print axioms OsDevAccessObligations.Obl_W_in_boot_ptr
#print axioms OsDevAccessObligations.Obl_W_time_pos
#print axioms OsDevAccessObligations.Obl_W_time_noq
#print axioms OsDevAccessObligations.Obl_W_time_q0_pos
#print axioms OsDevAccessObligations.Obl_W_time_q0_bad
#print axioms OsDevAccessObligations.Obl_W_lo_at
#print axioms OsDevAccessObligations.Obl_W_hi_at
#print axioms OsDevAccessObligations.Obl_W_lo_at_floor
#print axioms OsDevAccessObligations.Obl_W_lo_at_max
#print axioms OsDevAccessObligations.Obl_W_hi_at_max
#print axioms OsDevAccessObligations.Obl_W_mlo_up
#print axioms OsDevAccessObligations.Obl_W_mlo_eq
#print axioms OsDevAccessObligations.Obl_W_mlo_down
#print axioms OsDevAccessObligations.Obl_W_mhi_eq
#print axioms OsDevAccessObligations.Obl_W_mhi_down
#print axioms OsDevAccessObligations.Obl_W_cert_pos
#print axioms OsDevAccessObligations.Obl_W_cert_q1
#print axioms OsDevAccessObligations.Obl_W_rct_pos
#print axioms OsDevAccessObligations.Obl_W_rct_fail
#print axioms OsDevAccessObligations.Obl_W_rct_reset
#print axioms OsDevAccessObligations.Obl_W_apt_pos
#print axioms OsDevAccessObligations.Obl_W_apt_fail_last
#print axioms OsDevAccessObligations.Obl_W_apt_done
#print axioms OsDevAccessObligations.Obl_W_rel_pos
#print axioms OsDevAccessObligations.Obl_W_rel_gen
#print axioms OsDevAccessObligations.Obl_W_alive_pos
#print axioms OsDevAccessObligations.Obl_W_alive_late
#print axioms OsDevAccessObligations.Obl_W_pet_pos
#print axioms OsDevAccessObligations.Obl_W_pet_trial
#print axioms OsDevAccessObligations.Obl_W_pet_trial_stall
#print axioms OsDevAccessObligations.Obl_W_admit_pos
#print axioms OsDevAccessObligations.Obl_W_admit_nobind
#print axioms OsDevAccessObligations.Obl_W_commit_pos
#print axioms OsDevAccessObligations.Obl_W_commit_nofs
#print axioms OsDevAccessObligations.Obl_W_commit_force
#print axioms OsDevAccessObligations.Obl_W_flash_pos
#print axioms OsDevAccessObligations.Obl_W_flash_uncert
#print axioms OsDevAccessObligations.Obl_W_flash_xpage
#print axioms OsDevAccessObligations.Obl_W_flash_inval
#print axioms OsDevAccessObligations.Obl_W_flash_inval_cert
#print axioms OsDevAccessObligations.Obl_W_flash_erase_pos
#print axioms OsDevAccessObligations.Obl_W_flash_erase_ro
#print axioms OsDevAccessObligations.Obl_W_flash_erase_misaligned
#print axioms OsDevAccessObligations.Obl_W_flash_read_pos
#print axioms OsDevAccessObligations.Obl_W_out_not_issued
#print axioms OsDevAccessObligations.Obl_W_out_untrusted
#print axioms OsDevAccessObligations.Obl_W_out_ok
#print axioms OsDevAccessObligations.Obl_W_out_ecc
#print axioms OsDevAccessObligations.Obl_W_out_invalid
#print axioms OsDevAccessObligations.Obl_W_blank_pos
#print axioms OsDevAccessObligations.Obl_W_blank_below
#print axioms OsDevAccessObligations.Obl_W_blank_open0
#print axioms OsDevAccessObligations.Obl_W_rep_prog
#print axioms OsDevAccessObligations.Obl_W_rep_back
#print axioms OsDevAccessObligations.Obl_W_rep_intent
#print axioms OsDevAccessObligations.Obl_W_rep_intent_args
#print axioms OsDevAccessObligations.Obl_W_rep_intent_range
#print axioms OsDevAccessObligations.Obl_W_rep_done
#print axioms OsDevAccessObligations.Obl_W_rep_done_orphan
#print axioms OsDevAccessObligations.Obl_W_rep_intent_bad
#print axioms OsDevAccessObligations.Obl_W_rep_bad
#print axioms OsDevAccessObligations.Obl_W_rep_bad_pending
#print axioms OsDevAccessObligations.Obl_W_rep_units_max
#print axioms OsDevAccessObligations.Obl_W_otp_pos
#print axioms OsDevAccessObligations.Obl_W_otp_back
#print axioms OsDevAccessObligations.Obl_W_otp_neg_cur
#print axioms OsDevAccessObligations.Obl_W_sen_pos
#print axioms OsDevAccessObligations.Obl_W_sen_dark
#print axioms OsDevAccessObligations.Obl_W_sen_led0_pos
#print axioms OsDevAccessObligations.Obl_W_sen_led0_noui
#print axioms OsDevAccessObligations.Obl_W_sen_led2_pos
#print axioms OsDevAccessObligations.Obl_W_sen_expired
#print axioms OsDevAccessObligations.Obl_W_sen_epoch
#print axioms OsDevAccessObligations.Obl_W_sen_sess
#print axioms OsDevAccessObligations.Obl_W_con_pos
#print axioms OsDevAccessObligations.Obl_W_con_expired
#print axioms OsDevAccessObligations.Obl_W_con_locked
#print axioms OsDevAccessObligations.Obl_W_con_consumer
#print axioms OsDevAccessObligations.Obl_W_con_epoch
#print axioms OsDevAccessObligations.Obl_W_con_minter
#print axioms OsDevAccessObligations.Obl_W_con_nobind
