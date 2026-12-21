-- @alien-proof: extracted
/-
  OsWholeSystemObligations: independent restatements of every W1a..W6d theorem of OsWholeSystemSafety (and the
  inFix61 pin), each proved only by the corresponding OsWholeSystemSafety theorem. The linear-form definitions are
  restated here, so weakening, renaming or deleting a Safety theorem or definition fails Lean
  (docs/ALIEN-OS-PROVEN-ACCESS-COMPOSED-DESIGN.md Section 5.3). Init-only Lean 4, zero sorry, zero axiom.
-/

import AlienPrelude
import OsWholeSystemExtracted
import OsAccessExtracted
import OsNetAccessExtracted
import OsUiAccessExtracted
import OsDevAccessExtracted
import OsBootAccessExtracted
import OsAccessSafety
import OsNetAccessSafety
import OsNetAccessBridge
import OsUiAccessSafety
import OsDevAccessSafety
import OsBootAccessSafety
import OsWholeSystemSafety
open AlienPrelude

namespace OsWholeSystemObligations

open OsWholeSystemExtracted
open OsWholeSystemSafety (FsProj NetProj UiProj DevProj FsAux NetAux UiAux DevAux)

set_option linter.unusedVariables false
set_option maxHeartbeats 4000000

def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

-- An app domain: a valid id outside the trusted set {1, 2, 14, 16}.
def AppDom (d : Int) : Prop :=
  1 <= d /\ d <= 4503599627370495 /\ Not (d = 1) /\ Not (d = 2) /\ Not (d = 14) /\ Not (d = 16)

-- A held-authority mask with no privileged bit (WC-HELD-PRIV = 192544).
def NoPriv (h : Int) : Prop :=
  0 <= h /\ h <= 262143 /\ aFxAndInt h 192544 = 0

-- The packed provenance of Root 2 and Root 3 (the merge applied to the read wrapper's effective object sinks).
def post (cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner : Int) : Int :=
  OsAccessExtracted.os_acc_hwm_next_typed cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign (aFxAndInt obj_sinks r_sinks)
    caller_dom obj_owner

-- One Root 6 participant in linear form: a set bit binds the cap to the live counters and the caller incarnation,
-- a clear bit requires the zero sentinel and valid live counters.
def partR (bit subs b o g e s lb le ls cd cg : Int) : Prop :=
  (aFxAndInt subs bit = bit /\ b = lb /\ 1 <= b /\ b <= 4503599627370495 /\ o = cd /\ 1 <= o /\ o <= 4503599627370495 /\ g = cg /\
    1 <= g /\ g <= 4503599627370495 /\ e = le /\ 1 <= e /\ e <= 4503599627370495 /\ s = ls /\ 1 <= s /\ s <= 4503599627370495) \/
  (Not (aFxAndInt subs bit = bit) /\ b = 0 /\ o = 0 /\ g = 0 /\ e = 0 /\ s = 0 /\ 1 <= lb /\ lb <= 4503599627370495 /\
    1 <= le /\ le <= 4503599627370495 /\ 1 <= ls /\ ls <= 4503599627370495)

-- Root 6 in linear form.
def cohR (subs caller_dom caller_gen live_boot launch_boot launch_gen fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep : Int) : Prop :=
  0 <= subs /\ subs <= 15 /\ 1 <= caller_dom /\ caller_dom <= 4503599627370495 /\ 1 <= caller_gen /\ caller_gen <= 4503599627370495 /\
  1 <= live_boot /\ live_boot <= 4503599627370495 /\ launch_boot = live_boot /\ launch_gen = caller_gen /\
  partR 1 subs fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep caller_dom caller_gen /\
  partR 2 subs net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep caller_dom caller_gen /\
  partR 4 subs ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep caller_dom caller_gen /\
  partR 8 subs dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep caller_dom caller_gen

-- A legal step of one subsystem's live triple.
def tripR (b e s b2 e2 s2 : Int) : Prop := b2 >= b /\ (b2 > b \/ (e2 >= e /\ s2 >= s))

-- Some component of one live triple strictly increases.
def upR (b e s b2 e2 s2 : Int) : Prop := b2 > b \/ e2 > e \/ s2 > s

-- A valid id.
def vid (x : Int) : Prop := 1 <= x /\ x <= 4503599627370495

-- Root 7 in linear form.
def stepR (boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 : Int) : Prop :=
  vid boot /\ vid gen /\ vid boot2 /\ vid gen2 /\
  vid fb /\ vid fe /\ vid fs /\ vid fb2 /\ vid fe2 /\ vid fs2 /\ vid nb /\ vid ne /\ vid ns /\ vid nb2 /\ vid ne2 /\ vid ns2 /\
  vid ub /\ vid ue /\ vid us /\ vid ub2 /\ vid ue2 /\ vid us2 /\ vid db /\ vid de /\ vid ds /\ vid db2 /\ vid de2 /\ vid ds2 /\
  boot2 >= boot /\ (boot2 > boot \/ gen2 >= gen) /\
  tripR fb fe fs fb2 fe2 fs2 /\ tripR nb ne ns nb2 ne2 ns2 /\ tripR ub ue us ub2 ue2 us2 /\ tripR db de ds db2 de2 ds2

-- Root 8 in linear form.
def revR (subs boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 : Int) : Prop :=
  0 <= subs /\ subs <= 15 /\ stepR boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 /\
  (boot2 > boot \/ gen2 > gen \/ (aFxAndInt subs 1 = 1 /\ upR fb fe fs fb2 fe2 fs2) \/
    (aFxAndInt subs 2 = 2 /\ upR nb ne ns nb2 ne2 ns2) \/ (aFxAndInt subs 4 = 4 /\ upR ub ue us ub2 ue2 us2) \/
    (aFxAndInt subs 8 = 8 /\ upR db de ds db2 de2 ds2))

-- Root 17 in linear form.
def fsWR (cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls : Int) : Prop :=
  0 <= cap_kind /\ cap_kind <= 2 /\ 1 <= cap_space /\ cap_space <= 4503599627370495 /\ 1 <= ceil_space /\ ceil_space <= 4503599627370495 /\
  1 <= ceil_kinds /\ ceil_kinds <= 7 /\
  0 <= cap_ops /\ cap_ops <= 63 /\ 0 <= cap_types /\ cap_types <= 4095 /\ 0 <= cap_sinks /\ cap_sinks <= 63 /\
  0 <= cap_meta /\ cap_meta <= 7 /\ 0 <= cap_max_cls /\ cap_max_cls <= 3 /\
  0 <= ceil_ops /\ ceil_ops <= 63 /\ 0 <= ceil_types /\ ceil_types <= 4095 /\ 0 <= ceil_sinks /\ ceil_sinks <= 63 /\
  0 <= ceil_meta /\ ceil_meta <= 7 /\ 0 <= ceil_max_cls /\ ceil_max_cls <= 3 /\
  cap_space = ceil_space /\
  (aFxAndInt ceil_kinds 1 = 1 \/ (aFxAndInt ceil_kinds 2 = 2 /\ cap_kind >= 1) \/ (aFxAndInt ceil_kinds 4 = 4 /\ cap_kind = 2)) /\
  aFxAndInt cap_ops ceil_ops = cap_ops /\ aFxAndInt cap_types ceil_types = cap_types /\
  aFxAndInt cap_sinks ceil_sinks = cap_sinks /\ aFxAndInt cap_meta ceil_meta = cap_meta /\ cap_max_cls <= ceil_max_cls

-- Root 18 in linear form.
def netWR (cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow : Int) : Prop :=
  cap_kind = 0 /\
    1 <= ops /\ ops <= 3 /\ 1 <= sinks /\ sinks <= 63 /\ aFxAndInt sinks 39 = 0 /\ 1 <= zones /\ zones <= 7 /\
    1 <= schemes /\ schemes <= 63 /\ 0 <= tls /\ tls <= 3 /\
    ((Not (tls = 0) /\ aFxAndInt schemes 56 = 0) \/ (tls = 0 /\ aFxAndInt schemes 7 = 0)) /\ 0 <= nmeta /\ nmeta <= 3 /\
    0 <= req /\ req <= 4503599627370495 /\ 0 <= resp /\ resp <= 4503599627370495 /\ 0 <= flow /\ flow <= 2 /\
    1 <= c_ops /\ c_ops <= 3 /\ 1 <= c_sinks /\ c_sinks <= 63 /\ aFxAndInt c_sinks 39 = 0 /\ 1 <= c_zones /\ c_zones <= 7 /\
    1 <= c_schemes /\ c_schemes <= 63 /\ 0 <= c_tls /\ c_tls <= 3 /\
    ((Not (c_tls = 0) /\ aFxAndInt c_schemes 56 = 0) \/ (c_tls = 0 /\ aFxAndInt c_schemes 7 = 0)) /\ 0 <= c_nmeta /\ c_nmeta <= 3 /\
    0 <= c_req /\ c_req <= 4503599627370495 /\ 0 <= c_resp /\ c_resp <= 4503599627370495 /\ 0 <= c_flow /\ c_flow <= 2 /\
  c_pmin >= 1 /\ c_pmax <= 65535 /\ conns >= 1 /\ c_conns <= 65535 /\ redir >= 0 /\ c_redir <= 5 /\
  aFxAndInt ops c_ops = ops /\ aFxAndInt sinks c_sinks = sinks /\ aFxAndInt zones c_zones = zones /\
  aFxAndInt schemes c_schemes = schemes /\ aFxAndInt nmeta c_nmeta = nmeta /\ tls = c_tls /\ flow = c_flow /\
  c_pmin <= pmin /\ pmin <= pmax /\ pmax <= c_pmax /\ conns <= c_conns /\ redir <= c_redir /\ req <= c_req /\ resp <= c_resp

-- Root 19 in linear form (the kind bit kept as the ladder Root 16).
def uiWR (cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights : Int) : Prop :=
  0 <= cap_kind /\ cap_kind <= 5 /\ 0 <= ceil_kinds /\ ceil_kinds <= 63 /\ 0 <= ceil_surf_rights /\ ceil_surf_rights <= 15 /\
  0 <= ceil_in_mask /\ ceil_in_mask <= 31 /\ 0 <= ceil_cam_rights /\ ceil_cam_rights <= 3 /\
  (cap_kind = 1 -> 0 <= cap_rights /\ cap_rights <= 15) /\ (cap_kind = 2 -> 0 <= cap_rights /\ cap_rights <= 31) /\
  (cap_kind = 3 -> 0 <= cap_rights /\ cap_rights <= 3) /\
  ((Not (cap_kind = 1) /\ Not (cap_kind = 2) /\ Not (cap_kind = 3)) -> 0 <= cap_rights /\ cap_rights <= 1) /\
  aFxAndInt ceil_kinds (os_whole_access_os_wc_kind_bit_typed cap_kind) = os_whole_access_os_wc_kind_bit_typed cap_kind /\
  (cap_kind = 1 -> aFxAndInt cap_rights ceil_surf_rights = cap_rights) /\
  (cap_kind = 2 -> aFxAndInt cap_rights ceil_in_mask = cap_rights) /\
  (cap_kind = 3 -> aFxAndInt cap_rights ceil_cam_rights = cap_rights)

-- Root 20 in linear form (the kind bit kept as the ladder Root 16).
def devWR (cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs : Int) : Prop :=
  (cap_kind = 0 \/ cap_kind = 2 \/ cap_kind = 3 \/ cap_kind = 4) /\ 1 <= ceil_kinds /\ ceil_kinds <= 29 /\
  aFxAndInt ceil_kinds 2 = 0 /\ 1 <= cap_class /\ cap_class <= 4503599627370495 /\ 1 <= ceil_class /\ ceil_class <= 4503599627370495 /\
  0 <= cap_ops /\ cap_ops <= 63 /\ 0 <= ceil_ops /\ ceil_ops <= 63 /\ 0 <= cap_off /\ cap_off <= 4503599627370495 /\
  0 <= cap_len /\ cap_len <= 4503599627370495 /\ 0 <= ceil_off /\ ceil_off <= 4503599627370495 /\ 0 <= ceil_len /\ ceil_len <= 4503599627370495 /\
  cap_irqs >= 0 /\ cap_irqs <= ceil_irqs /\ ceil_irqs <= 2048 /\
  aFxAndInt ceil_kinds (os_whole_access_os_wc_kind_bit_typed cap_kind) = os_whole_access_os_wc_kind_bit_typed cap_kind /\
  cap_class = ceil_class /\ aFxAndInt cap_ops ceil_ops = cap_ops /\
  cap_off >= ceil_off /\ cap_off - ceil_off <= ceil_len /\ cap_len <= ceil_len - (cap_off - ceil_off)

-- The closed per-field ranges of fsWR (every range conjunct of the root, no cross-field relation).
def fsRange (cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls : Int) : Prop :=
  0 <= cap_kind /\
  cap_kind <= 2 /\
  1 <= cap_space /\
  cap_space <= 4503599627370495 /\
  1 <= ceil_space /\
  ceil_space <= 4503599627370495 /\
  1 <= ceil_kinds /\
  ceil_kinds <= 7 /\
  0 <= cap_ops /\
  cap_ops <= 63 /\
  0 <= cap_types /\
  cap_types <= 4095 /\
  0 <= cap_sinks /\
  cap_sinks <= 63 /\
  0 <= cap_meta /\
  cap_meta <= 7 /\
  0 <= cap_max_cls /\
  cap_max_cls <= 3 /\
  0 <= ceil_ops /\
  ceil_ops <= 63 /\
  0 <= ceil_types /\
  ceil_types <= 4095 /\
  0 <= ceil_sinks /\
  ceil_sinks <= 63 /\
  0 <= ceil_meta /\
  ceil_meta <= 7 /\
  0 <= ceil_max_cls /\
  ceil_max_cls <= 3

-- The closed per-field ranges of netWR (every range conjunct of the root, no cross-field relation).
def netRange (cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow : Int) : Prop :=
  cap_kind = 0 /\
  1 <= ops /\
  ops <= 3 /\
  1 <= sinks /\
  sinks <= 63 /\
  aFxAndInt sinks 39 = 0 /\
  1 <= zones /\
  zones <= 7 /\
  1 <= schemes /\
  schemes <= 63 /\
  0 <= tls /\
  tls <= 3 /\
  ((Not (tls = 0) /\ aFxAndInt schemes 56 = 0) \/ (tls = 0 /\ aFxAndInt schemes 7 = 0)) /\
  0 <= nmeta /\
  nmeta <= 3 /\
  0 <= req /\
  req <= 4503599627370495 /\
  0 <= resp /\
  resp <= 4503599627370495 /\
  0 <= flow /\
  flow <= 2 /\
  1 <= c_ops /\
  c_ops <= 3 /\
  1 <= c_sinks /\
  c_sinks <= 63 /\
  aFxAndInt c_sinks 39 = 0 /\
  1 <= c_zones /\
  c_zones <= 7 /\
  1 <= c_schemes /\
  c_schemes <= 63 /\
  0 <= c_tls /\
  c_tls <= 3 /\
  ((Not (c_tls = 0) /\ aFxAndInt c_schemes 56 = 0) \/ (c_tls = 0 /\ aFxAndInt c_schemes 7 = 0)) /\
  0 <= c_nmeta /\
  c_nmeta <= 3 /\
  0 <= c_req /\
  c_req <= 4503599627370495 /\
  0 <= c_resp /\
  c_resp <= 4503599627370495 /\
  0 <= c_flow /\
  c_flow <= 2 /\
  c_pmin >= 1 /\
  c_pmax <= 65535 /\
  conns >= 1 /\
  c_conns <= 65535 /\
  redir >= 0 /\
  c_redir <= 5

-- The closed per-field ranges of uiWR (every range conjunct of the root, no cross-field relation).
def uiRange (cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights : Int) : Prop :=
  0 <= cap_kind /\
  cap_kind <= 5 /\
  0 <= ceil_kinds /\
  ceil_kinds <= 63 /\
  0 <= ceil_surf_rights /\
  ceil_surf_rights <= 15 /\
  0 <= ceil_in_mask /\
  ceil_in_mask <= 31 /\
  0 <= ceil_cam_rights /\
  ceil_cam_rights <= 3 /\
  (cap_kind = 1 -> 0 <= cap_rights /\ cap_rights <= 15) /\
  (cap_kind = 2 -> 0 <= cap_rights /\ cap_rights <= 31) /\
  (cap_kind = 3 -> 0 <= cap_rights /\ cap_rights <= 3) /\
  ((Not (cap_kind = 1) /\ Not (cap_kind = 2) /\ Not (cap_kind = 3)) -> 0 <= cap_rights /\ cap_rights <= 1)

-- The closed per-field ranges of devWR (every range conjunct of the root, no cross-field relation).
def devRange (cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs : Int) : Prop :=
  (cap_kind = 0 \/ cap_kind = 2 \/ cap_kind = 3 \/ cap_kind = 4) /\
  1 <= ceil_kinds /\
  ceil_kinds <= 29 /\
  aFxAndInt ceil_kinds 2 = 0 /\
  1 <= cap_class /\
  cap_class <= 4503599627370495 /\
  1 <= ceil_class /\
  ceil_class <= 4503599627370495 /\
  0 <= cap_ops /\
  cap_ops <= 63 /\
  0 <= ceil_ops /\
  ceil_ops <= 63 /\
  0 <= cap_off /\
  cap_off <= 4503599627370495 /\
  0 <= cap_len /\
  cap_len <= 4503599627370495 /\
  0 <= ceil_off /\
  ceil_off <= 4503599627370495 /\
  0 <= ceil_len /\
  ceil_len <= 4503599627370495 /\
  cap_irqs >= 0 /\
  ceil_irqs <= 2048

-- Independent restatements of the W4f chain vocabulary over the shared Safety projection structures: every
-- predicate and relation (field ranges, derivation steps, chains, chain ends) is restated here, and the link_*
-- lemmas below hold only while Safety's definitions agree with these, so weakening fsStep, chainOk, lastOf or a
-- projection predicate in OsWholeSystemSafety fails this file.
def fsFix (a : FsProj) : Prop :=
  inFix61 a.kind /\ inFix61 a.space /\ inFix61 a.ops /\ inFix61 a.types /\ inFix61 a.sinks /\ inFix61 a.meta_mask /\ inFix61 a.max_cls

def netFix (a : NetProj) : Prop :=
  inFix61 a.ops /\ inFix61 a.sinks /\ inFix61 a.zones /\ inFix61 a.schemes /\ inFix61 a.tls /\ inFix61 a.nmeta /\ inFix61 a.pmin /\ inFix61 a.pmax /\ inFix61 a.conns /\ inFix61 a.redir /\ inFix61 a.req /\ inFix61 a.resp /\ inFix61 a.flow

def uiFix (a : UiProj) : Prop :=
  inFix61 a.rights /\ inFix61 a.in_mask

def devFix (a : DevProj) : Prop :=
  inFix61 a.kind /\ inFix61 a.cls /\ inFix61 a.ops /\ inFix61 a.off /\ inFix61 a.len /\ inFix61 a.irqs

def fsAuxFix (a : FsAux) : Prop :=
  inFix61 a.p_active /\ inFix61 a.p_anc_alive /\ inFix61 a.p_boot /\ inFix61 a.live_boot /\ inFix61 a.p_owner /\ inFix61 a.caller_dom /\ inFix61 a.c_owner /\ inFix61 a.p_gen /\ inFix61 a.caller_gen /\ inFix61 a.p_obj_ep /\ inFix61 a.live_obj_ep /\ inFix61 a.p_slot_ep /\ inFix61 a.live_slot_ep /\ inFix61 a.p_obj_id /\ inFix61 a.c_obj_id /\ inFix61 a.c_scoped /\ inFix61 a.t_obj_exists /\ inFix61 a.t_obj_owner /\ inFix61 a.t_obj_cls /\ inFix61 a.t_obj_type /\ inFix61 a.t_obj_pol_ep /\ inFix61 a.t_obj_foreign /\ inFix61 a.c_grantor /\ inFix61 a.c_pol_ep /\ inFix61 a.p_flags /\ inFix61 a.p_lease /\ inFix61 a.p_depth /\ inFix61 a.c_flags /\ inFix61 a.c_lease /\ inFix61 a.c_depth /\ inFix61 a.c_obj_ep /\ inFix61 a.scope_narrow_ok /\ inFix61 a.dom_slots /\ inFix61 a.target_untrusted /\ inFix61 a.now_ms

def netAuxFix (a : NetAux) : Prop :=
  inFix61 a.p_active /\ inFix61 a.anc_alive /\ inFix61 a.p_boot /\ inFix61 a.live_boot /\ inFix61 a.p_owner /\ inFix61 a.caller_dom /\ inFix61 a.p_gen /\ inFix61 a.caller_gen /\ inFix61 a.p_net_ep /\ inFix61 a.live_net_ep /\ inFix61 a.p_slot_ep /\ inFix61 a.live_slot_ep /\ inFix61 a.now_ms /\ inFix61 a.p_lease /\ inFix61 a.quarantined /\ inFix61 a.target_untrusted /\ inFix61 a.target_net_ok /\ inFix61 a.target_slots /\ inFix61 a.p_depth /\ inFix61 a.p_kind /\ inFix61 a.p_flags /\ inFix61 a.c_flags /\ inFix61 a.c_lease /\ inFix61 a.host_narrow_ok /\ inFix61 a.c_host_exact

def uiAuxFix (a : UiAux) : Prop :=
  inFix61 a.cap_active /\ inFix61 a.tgt_dead /\ inFix61 a.anc_alive /\ inFix61 a.cap_boot /\ inFix61 a.live_boot /\ inFix61 a.cap_owner /\ inFix61 a.caller_dom /\ inFix61 a.cap_gen /\ inFix61 a.caller_gen /\ inFix61 a.cap_tgt_ep /\ inFix61 a.live_tgt_ep /\ inFix61 a.cap_slot_ep /\ inFix61 a.live_slot_ep /\ inFix61 a.p_cap_kind /\ inFix61 a.p_kind /\ inFix61 a.p_depth /\ inFix61 a.p_flags /\ inFix61 a.p_lease /\ inFix61 a.c_depth /\ inFix61 a.c_flags /\ inFix61 a.c_lease /\ inFix61 a.tgt_holder /\ inFix61 a.tgt_untrusted /\ inFix61 a.tgt_live /\ inFix61 a.tgt_allowed /\ inFix61 a.dom_slots /\ inFix61 a.now_ms /\ inFix61 a.quarantined

def devAuxFix (a : DevAux) : Prop :=
  inFix61 a.cap_active /\ inFix61 a.anc_alive /\ inFix61 a.cap_boot /\ inFix61 a.live_boot /\ inFix61 a.cap_owner /\ inFix61 a.caller_dom /\ inFix61 a.cap_gen /\ inFix61 a.caller_gen /\ inFix61 a.cap_dev_ep /\ inFix61 a.live_dev_ep /\ inFix61 a.cap_slot_ep /\ inFix61 a.live_slot_ep /\ inFix61 a.now_ms /\ inFix61 a.lease_exp /\ inFix61 a.dev_quarantined /\ inFix61 a.p_flags /\ inFix61 a.c_flags /\ inFix61 a.p_depth /\ inFix61 a.c_depth /\ inFix61 a.c_lease /\ inFix61 a.target_untrusted /\ inFix61 a.dom_slots

def obFsStep (a b : FsProj) : Prop :=
  fsFix b /\ exists x : FsAux, fsAuxFix x /\
    OsAccessExtracted.os_acc_derive_allowed_core_typed x.p_active x.p_anc_alive x.p_boot x.live_boot x.p_owner x.caller_dom x.c_owner x.p_gen x.caller_gen x.p_obj_ep x.live_obj_ep x.p_slot_ep x.live_slot_ep a.space b.space x.p_obj_id x.c_obj_id a.kind b.kind x.c_scoped x.t_obj_exists x.t_obj_owner x.t_obj_cls x.t_obj_type x.t_obj_pol_ep x.t_obj_foreign x.c_grantor x.c_pol_ep a.ops a.types a.sinks a.meta_mask x.p_flags a.max_cls x.p_lease x.p_depth b.ops b.types b.sinks b.meta_mask x.c_flags b.max_cls x.c_lease x.c_depth x.c_obj_ep x.scope_narrow_ok x.dom_slots x.target_untrusted x.now_ms = true

def obNetStep (a b : NetProj) : Prop :=
  netFix b /\ b.tls = a.tls /\ b.flow = a.flow /\ exists x : NetAux, netAuxFix x /\
    OsNetAccessExtracted.os_net_access_os_net_derive_allowed_core_typed x.p_active x.anc_alive x.p_boot x.live_boot x.p_owner x.caller_dom x.p_gen x.caller_gen x.p_net_ep x.live_net_ep x.p_slot_ep x.live_slot_ep x.now_ms x.p_lease x.quarantined x.target_untrusted x.target_net_ok x.target_slots x.p_depth x.p_kind a.ops b.ops a.sinks b.sinks a.zones b.zones a.schemes b.schemes a.tls a.nmeta b.nmeta x.p_flags x.c_flags a.pmin a.pmax b.pmin b.pmax a.conns b.conns a.redir b.redir a.req b.req a.resp b.resp x.c_lease x.host_narrow_ok x.c_host_exact = true

def obUiStep (a b : UiProj) : Prop :=
  uiFix b /\ exists x : UiAux, uiAuxFix x /\
    OsUiAccessExtracted.os_ui_access_os_ui_derive_sub_ok_core_typed x.cap_active x.tgt_dead x.anc_alive x.cap_boot x.live_boot x.cap_owner x.caller_dom x.cap_gen x.caller_gen x.cap_tgt_ep x.live_tgt_ep x.cap_slot_ep x.live_slot_ep x.p_cap_kind x.p_kind a.rights a.in_mask x.p_depth x.p_flags x.p_lease b.rights b.in_mask x.c_depth x.c_flags x.c_lease x.tgt_holder x.tgt_untrusted x.tgt_live x.tgt_allowed x.dom_slots x.now_ms x.quarantined = true

def obDevStep (a b : DevProj) : Prop :=
  devFix b /\ b.cls = a.cls /\ exists x : DevAux, devAuxFix x /\
    OsDevAccessExtracted.os_dev_access_os_dev_derive_allowed_core_typed x.cap_active x.anc_alive x.cap_boot x.live_boot x.cap_owner x.caller_dom x.cap_gen x.caller_gen x.cap_dev_ep x.live_dev_ep x.cap_slot_ep x.live_slot_ep x.now_ms x.lease_exp x.dev_quarantined a.kind b.kind a.ops b.ops a.off a.len b.off b.len a.irqs b.irqs x.p_flags x.c_flags x.p_depth x.c_depth x.c_lease x.target_untrusted x.dom_slots = true

-- A derivation chain from a through the list for a step relation.
def chainR {t : Type} (step : t -> t -> Prop) : t -> List t -> Prop
  | _, [] => True
  | x, y :: rest => step x y /\ chainR step y rest

-- The last element of a chain.
def lastR {t : Type} : t -> List t -> t
  | x, [] => x
  | _, y :: rest => lastR y rest

theorem link_fs_step (a b : FsProj) : OsWholeSystemSafety.fsStep a b <-> obFsStep a b := Iff.rfl

theorem link_net_step (a b : NetProj) : OsWholeSystemSafety.netStep a b <-> obNetStep a b := Iff.rfl

theorem link_ui_step (a b : UiProj) : OsWholeSystemSafety.uiStep a b <-> obUiStep a b := Iff.rfl

theorem link_dev_step (a b : DevProj) : OsWholeSystemSafety.devStep a b <-> obDevStep a b := Iff.rfl

theorem link_chain {t : Type} (s1 s2 : t -> t -> Prop) (h : forall a b, s1 a b <-> s2 a b) :
    forall (l : List t) (x : t), OsWholeSystemSafety.chainOk s1 x l <-> chainR s2 x l := by
  intro l
  induction l with
  | nil =>
    intro x
    show True <-> True
    exact Iff.rfl
  | cons y rest ih =>
    intro x
    show (s1 x y /\ OsWholeSystemSafety.chainOk s1 y rest) <-> (s2 x y /\ chainR s2 y rest)
    exact Iff.intro (fun hc => And.intro ((h x y).mp hc.1) ((ih y).mp hc.2))
      (fun hc => And.intro ((h x y).mpr hc.1) ((ih y).mpr hc.2))

theorem link_last {t : Type} : forall (l : List t) (x : t), OsWholeSystemSafety.lastOf x l = lastR x l := by
  intro l
  induction l with
  | nil =>
    intro x
    rfl
  | cons y rest ih =>
    intro x
    show OsWholeSystemSafety.lastOf y rest = lastR y rest
    exact ih y

theorem Obl_inFix61_pin : inFix61 = fun n => -1152921504606846976 <= n /\ n <= 1152921504606846975 := rfl

theorem Obl_W1a_sensitive_render_only :
    forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep
    live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int)
    (h_path : inFix61 path) (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased)
    (h_r_anc_alive : inFix61 r_anc_alive) (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot)
    (h_r_owner : inFix61 r_owner) (h_caller_dom : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen
    : inFix61 caller_gen) (h_r_obj_ep : inFix61 r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep
    : inFix61 r_slot_ep) (h_live_r_slot_ep : inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space)
    (h_target_space : inFix61 target_space) (h_r_obj_id : inFix61 r_obj_id) (h_target_obj_id : inFix61
    target_obj_id) (h_r_grantor : inFix61 r_grantor) (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types : inFix61 r_types) (h_r_sinks : inFix61 r_sinks)
    (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61 r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed
    : inFix61 sealed) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks :
    inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok) (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61
    r_lease) (h_obj_foreign : inFix61 obj_foreign) (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61
    cur_fhwm) (h_cur_sinks : inFix61 cur_sinks) (h_e_active : inFix61 e_active) (h_e_anc_alive : inFix61
    e_anc_alive) (h_e_boot : inFix61 e_boot) (h_e_owner : inFix61 e_owner) (h_e_gen : inFix61 e_gen)
    (h_e_obj_ep : inFix61 e_obj_ep) (h_live_e_obj_ep : inFix61 live_e_obj_ep) (h_e_slot_ep : inFix61
    e_slot_ep) (h_live_e_slot_ep : inFix61 live_e_slot_ep) (h_e_sinks : inFix61 e_sinks) (h_e_lease : inFix61
    e_lease)
    (hc : conf_cls = 3) (hp2 : 2 <= path) (hp5 : path <= 5),
    os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = false :=
  OsWholeSystemSafety.W1a_sensitive_render_only

theorem Obl_W1b_private_never_off_device :
    forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep
    live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int)
    (h_path : inFix61 path) (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased)
    (h_r_anc_alive : inFix61 r_anc_alive) (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot)
    (h_r_owner : inFix61 r_owner) (h_caller_dom : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen
    : inFix61 caller_gen) (h_r_obj_ep : inFix61 r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep
    : inFix61 r_slot_ep) (h_live_r_slot_ep : inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space)
    (h_target_space : inFix61 target_space) (h_r_obj_id : inFix61 r_obj_id) (h_target_obj_id : inFix61
    target_obj_id) (h_r_grantor : inFix61 r_grantor) (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types : inFix61 r_types) (h_r_sinks : inFix61 r_sinks)
    (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61 r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed
    : inFix61 sealed) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks :
    inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok) (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61
    r_lease) (h_obj_foreign : inFix61 obj_foreign) (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61
    cur_fhwm) (h_cur_sinks : inFix61 cur_sinks) (h_e_active : inFix61 e_active) (h_e_anc_alive : inFix61
    e_anc_alive) (h_e_boot : inFix61 e_boot) (h_e_owner : inFix61 e_owner) (h_e_gen : inFix61 e_gen)
    (h_e_obj_ep : inFix61 e_obj_ep) (h_live_e_obj_ep : inFix61 live_e_obj_ep) (h_e_slot_ep : inFix61
    e_slot_ep) (h_live_e_slot_ep : inFix61 live_e_slot_ep) (h_e_sinks : inFix61 e_sinks) (h_e_lease : inFix61
    e_lease),
    (conf_cls = 2 -> (path = 3 \/ path = 4) ->
      os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = false) /\
    (conf_cls = 2 -> (Not (caller_dom = obj_owner) \/ obj_foreign = 1) -> (path = 2 \/ path = 5) ->
      os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = false) :=
  OsWholeSystemSafety.W1b_private_never_off_device

theorem Obl_W1c_sink_mask_monotone :
    forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep
    live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int)
    (h_path : inFix61 path) (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased)
    (h_r_anc_alive : inFix61 r_anc_alive) (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot)
    (h_r_owner : inFix61 r_owner) (h_caller_dom : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen
    : inFix61 caller_gen) (h_r_obj_ep : inFix61 r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep
    : inFix61 r_slot_ep) (h_live_r_slot_ep : inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space)
    (h_target_space : inFix61 target_space) (h_r_obj_id : inFix61 r_obj_id) (h_target_obj_id : inFix61
    target_obj_id) (h_r_grantor : inFix61 r_grantor) (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types : inFix61 r_types) (h_r_sinks : inFix61 r_sinks)
    (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61 r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed
    : inFix61 sealed) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks :
    inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok) (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61
    r_lease) (h_obj_foreign : inFix61 obj_foreign) (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61
    cur_fhwm) (h_cur_sinks : inFix61 cur_sinks) (h_e_active : inFix61 e_active) (h_e_anc_alive : inFix61
    e_anc_alive) (h_e_boot : inFix61 e_boot) (h_e_owner : inFix61 e_owner) (h_e_gen : inFix61 e_gen)
    (h_e_obj_ep : inFix61 e_obj_ep) (h_live_e_obj_ep : inFix61 live_e_obj_ep) (h_e_slot_ep : inFix61
    e_slot_ep) (h_live_e_slot_ep : inFix61 live_e_slot_ep) (h_e_sinks : inFix61 e_sinks) (h_e_lease : inFix61
    e_lease)
    (h : os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = true),
    ((os_whole_access_os_wc_path_sink_typed path) = 4 \/ (os_whole_access_os_wc_path_sink_typed path) = 8 \/ (os_whole_access_os_wc_path_sink_typed path) = 16 \/ (os_whole_access_os_wc_path_sink_typed path) = 32) /\
    aFxAndInt obj_sinks (os_whole_access_os_wc_path_sink_typed path) = (os_whole_access_os_wc_path_sink_typed path) /\ aFxAndInt r_sinks (os_whole_access_os_wc_path_sink_typed path) = (os_whole_access_os_wc_path_sink_typed path) /\
    aFxAndInt cur_sinks (os_whole_access_os_wc_path_sink_typed path) = (os_whole_access_os_wc_path_sink_typed path) /\ aFxAndInt e_sinks (os_whole_access_os_wc_path_sink_typed path) = (os_whole_access_os_wc_path_sink_typed path) /\ conf_cls <= 3 /\
    OsAccessExtracted.os_acc_entry_visible_core_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops 1 r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease = true /\
    (((os_whole_access_os_wc_path_sink_typed path) = 16 \/ (os_whole_access_os_wc_path_sink_typed path) = 32) -> cur_hwm <= 1 /\ conf_cls <= 1 /\ OsAccessSafety.unpackFhwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) <= 1) /\
    (((os_whole_access_os_wc_path_sink_typed path) = 4 \/ (os_whole_access_os_wc_path_sink_typed path) = 8) -> cur_hwm <= 2 /\ conf_cls <= 2 /\ OsAccessSafety.unpackFhwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) <= 1) :=
  OsWholeSystemSafety.W1c_sink_mask_monotone

theorem Obl_W1d_render_respects_sinks :
    forall (r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot
    s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder
    frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease : Int)
    (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased) (h_r_anc_alive : inFix61 r_anc_alive)
    (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot) (h_r_owner : inFix61 r_owner) (h_caller_dom
    : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen : inFix61 caller_gen) (h_r_obj_ep : inFix61
    r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep : inFix61 r_slot_ep) (h_live_r_slot_ep :
    inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space) (h_target_space : inFix61 target_space) (h_r_obj_id
    : inFix61 r_obj_id) (h_target_obj_id : inFix61 target_obj_id) (h_r_grantor : inFix61 r_grantor)
    (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61 obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types
    : inFix61 r_types) (h_r_sinks : inFix61 r_sinks) (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61
    r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed : inFix61 sealed) (h_obj_owner : inFix61 obj_owner)
    (h_obj_type : inFix61 obj_type) (h_obj_sinks : inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok)
    (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61 r_lease) (h_obj_foreign : inFix61 obj_foreign)
    (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61 cur_fhwm) (h_cur_sinks : inFix61 cur_sinks)
    (h_s_active : inFix61 s_active) (h_s_tgt_dead : inFix61 s_tgt_dead) (h_s_anc_alive : inFix61 s_anc_alive)
    (h_s_boot : inFix61 s_boot) (h_live_ui_boot : inFix61 live_ui_boot) (h_s_owner : inFix61 s_owner)
    (h_s_gen : inFix61 s_gen) (h_s_tgt_ep : inFix61 s_tgt_ep) (h_live_s_tgt_ep : inFix61 live_s_tgt_ep)
    (h_s_slot_ep : inFix61 s_slot_ep) (h_live_s_slot_ep : inFix61 live_s_slot_ep) (h_s_cap_kind : inFix61
    s_cap_kind) (h_s_rights : inFix61 s_rights) (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder :
    inFix61 holder) (h_frame_seq : inFix61 frame_seq) (h_last_seq : inFix61 last_seq) (h_frame_bytes :
    inFix61 frame_bytes) (h_max_frame_bytes : inFix61 max_frame_bytes) (h_s_sinks : inFix61 s_sinks)
    (h_quarantined : inFix61 quarantined) (h_s_lease : inFix61 s_lease)
    (h : os_whole_access_os_wc_render_ok_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease = true),
    OsAccessExtracted.os_acc_entry_visible_core_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops 1 r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease = true /\
    aFxAndInt obj_sinks 2 = 2 /\ aFxAndInt r_sinks 2 = 2 /\ aFxAndInt cur_sinks 2 = 2 /\ aFxAndInt s_sinks 2 = 2 /\
    conf_cls <= 3 /\
    os_ui_access_os_ui_commit_allowed_core_typed s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner caller_dom s_gen caller_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks (aFxAndInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 15) (aFxAndInt (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 4) 15) (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 8) quarantined now_ms s_lease = true :=
  OsWholeSystemSafety.W1d_render_respects_sinks

theorem Obl_W1e_ipc_loopback_no_laundering :
    forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep
    live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int)
    (h_path : inFix61 path) (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased)
    (h_r_anc_alive : inFix61 r_anc_alive) (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot)
    (h_r_owner : inFix61 r_owner) (h_caller_dom : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen
    : inFix61 caller_gen) (h_r_obj_ep : inFix61 r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep
    : inFix61 r_slot_ep) (h_live_r_slot_ep : inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space)
    (h_target_space : inFix61 target_space) (h_r_obj_id : inFix61 r_obj_id) (h_target_obj_id : inFix61
    target_obj_id) (h_r_grantor : inFix61 r_grantor) (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types : inFix61 r_types) (h_r_sinks : inFix61 r_sinks)
    (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61 r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed
    : inFix61 sealed) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks :
    inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok) (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61
    r_lease) (h_obj_foreign : inFix61 obj_foreign) (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61
    cur_fhwm) (h_cur_sinks : inFix61 cur_sinks) (h_e_active : inFix61 e_active) (h_e_anc_alive : inFix61
    e_anc_alive) (h_e_boot : inFix61 e_boot) (h_e_owner : inFix61 e_owner) (h_e_gen : inFix61 e_gen)
    (h_e_obj_ep : inFix61 e_obj_ep) (h_live_e_obj_ep : inFix61 live_e_obj_ep) (h_e_slot_ep : inFix61
    e_slot_ep) (h_live_e_slot_ep : inFix61 live_e_slot_ep) (h_e_sinks : inFix61 e_sinks) (h_e_lease : inFix61
    e_lease)
    (rh rf rs b : Int) (h_rh : inFix61 rh) (h_rf : inFix61 rf) (h_rs : inFix61 rs) (h_b : inFix61 b)
    (hb : Not (b = caller_dom))
    (htr : os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = true) (hpath : path = 2 \/ path = 5) (hc : conf_cls = 2)
    (hq0 : 0 <= OsAccessExtracted.os_acc_hwm_recv_typed rh rf rs (OsAccessSafety.unpackHwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner)) (OsAccessSafety.unpackFhwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner))
      (OsAccessSafety.unpackSinks (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner)) caller_dom b),
    let q := OsAccessExtracted.os_acc_hwm_recv_typed rh rf rs (OsAccessSafety.unpackHwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner)) (OsAccessSafety.unpackFhwm (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner))
      (OsAccessSafety.unpackSinks (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner)) caller_dom b
    (forall (ca aa cb lb co cd cg cgg coe loe cse lse cs rq nw le : Int), inFix61 cs -> inFix61 rq ->
      (rq = 4 \/ rq = 8 \/ rq = 16 \/ rq = 32) ->
      OsAccessExtracted.os_acc_egress_allowed_core_typed ca aa cb lb co cd cg cgg coe loe cse lse cs
        (OsAccessSafety.unpackHwm q) (OsAccessSafety.unpackFhwm q) (OsAccessSafety.unpackSinks q) rq nw le = false) /\
    (forall (cl fo osk own : Int), inFix61 cl -> inFix61 fo -> inFix61 osk -> inFix61 own ->
      0 <= OsAccessExtracted.os_acc_hwm_next_typed (OsAccessSafety.unpackHwm q) (OsAccessSafety.unpackFhwm q)
        (OsAccessSafety.unpackSinks q) cl fo osk b own ->
      OsAccessSafety.unpackFhwm (OsAccessExtracted.os_acc_hwm_next_typed (OsAccessSafety.unpackHwm q)
        (OsAccessSafety.unpackFhwm q) (OsAccessSafety.unpackSinks q) cl fo osk b own) >= 2) /\
    (forall (sh sf ss sd : Int), inFix61 sh -> inFix61 sf -> inFix61 ss -> inFix61 sd ->
      0 <= OsAccessExtracted.os_acc_hwm_recv_typed (OsAccessSafety.unpackHwm q) (OsAccessSafety.unpackFhwm q)
        (OsAccessSafety.unpackSinks q) sh sf ss sd b ->
      OsAccessSafety.unpackFhwm (OsAccessExtracted.os_acc_hwm_recv_typed (OsAccessSafety.unpackHwm q)
        (OsAccessSafety.unpackFhwm q) (OsAccessSafety.unpackSinks q) sh sf ss sd b) >= 2) :=
  OsWholeSystemSafety.W1e_ipc_loopback_no_laundering

theorem Obl_W1f_consent_export_bound :
    forall (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep
    live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor
    cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign
    dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind
    cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot
    cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id
    oc_minted_slot : Int)
    (h_cap_active : inFix61 cap_active) (h_obj_erased : inFix61 obj_erased) (h_anc_alive : inFix61 anc_alive)
    (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner)
    (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen)
    (h_cap_obj_ep : inFix61 cap_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_cap_slot_ep : inFix61
    cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_space : inFix61 cap_space) (h_target_space :
    inFix61 target_space) (h_cap_obj_id : inFix61 cap_obj_id) (h_target_obj_id : inFix61 target_obj_id)
    (h_cap_grantor : inFix61 cap_grantor) (h_cap_pol_ep : inFix61 cap_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_cap_ops : inFix61 cap_ops) (h_cap_sinks : inFix61 cap_sinks) (h_cap_types : inFix61
    cap_types) (h_cap_flags : inFix61 cap_flags) (h_cap_max_cls : inFix61 cap_max_cls) (h_conf_cls : inFix61
    conf_cls) (h_sealed : inFix61 sealed) (h_obj_foreign : inFix61 obj_foreign) (h_dom_hwm : inFix61 dom_hwm)
    (h_dom_fhwm : inFix61 dom_fhwm) (h_dom_sinks_ceil : inFix61 dom_sinks_ceil) (h_obj_owner : inFix61
    obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks : inFix61 obj_sinks) (h_scope_ok : inFix61
    scope_ok) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp) (h_fs_cap_kind : inFix61
    fs_cap_kind) (h_cid_pinned : inFix61 cid_pinned) (h_req_scheme : inFix61 req_scheme) (h_obj_size :
    inFix61 obj_size) (h_max_req_bytes : inFix61 max_req_bytes) (h_flow_method : inFix61 flow_method)
    (h_path_match : inFix61 path_match) (h_max_redirects : inFix61 max_redirects) (h_live_ui_boot : inFix61
    live_ui_boot) (h_cap_slot_id : inFix61 cap_slot_id) (h_tk_state : inFix61 tk_state) (h_tk_boot : inFix61
    tk_boot) (h_tk_req_dom : inFix61 tk_req_dom) (h_tk_req_gen : inFix61 tk_req_gen) (h_tk_owner_dom :
    inFix61 tk_owner_dom) (h_tk_child_ref : inFix61 tk_child_ref) (h_oc_space : inFix61 oc_space)
    (h_oc_obj_id : inFix61 oc_obj_id) (h_oc_minted_slot : inFix61 oc_minted_slot)
    (h : os_whole_access_os_wc_consent_export_ok_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id oc_minted_slot = true),
    conf_cls <= 1 /\ fs_cap_kind = 2 /\ aFxAndInt cap_flags 3 = 3 /\ cid_pinned = 1 /\
    cap_obj_id = target_obj_id /\ cap_pol_ep = obj_pol_ep /\ req_scheme = 1 /\ max_redirects = 0 /\
    obj_size <= max_req_bytes /\ tk_state = 1 /\ tk_boot = live_ui_boot /\
    tk_req_dom = caller_dom /\ tk_req_gen = caller_gen /\ tk_owner_dom = cap_grantor /\ tk_child_ref = cap_slot_id /\
    oc_minted_slot = cap_slot_id /\ oc_space = target_space /\ oc_obj_id = target_obj_id :=
  OsWholeSystemSafety.W1f_consent_export_bound

theorem Obl_W1g_mint_export_roles :
    forall (caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot
    owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms
    owner_limit_ms page_visible framed_ro quarantined : Int)
    (h_caller_dom : inFix61 caller_dom) (h_owner_dom : inFix61 owner_dom) (h_req_dom : inFix61 req_dom)
    (h_kind : inFix61 kind) (h_state : inFix61 state) (h_decision : inFix61 decision) (h_req_live : inFix61
    req_live) (h_req_gen : inFix61 req_gen) (h_live_req_gen : inFix61 live_req_gen) (h_req_boot : inFix61
    req_boot) (h_live_boot : inFix61 live_boot) (h_owner_gen : inFix61 owner_gen) (h_live_owner_gen : inFix61
    live_owner_gen) (h_req_win_live : inFix61 req_win_live) (h_obj_id : inFix61 obj_id) (h_bound_match :
    inFix61 bound_match) (h_eligible : inFix61 eligible) (h_now_ms : inFix61 now_ms) (h_deadline_ms : inFix61
    deadline_ms) (h_confirm_ms : inFix61 confirm_ms) (h_owner_limit_ms : inFix61 owner_limit_ms)
    (h_page_visible : inFix61 page_visible) (h_framed_ro : inFix61 framed_ro) (h_quarantined : inFix61
    quarantined)
    (hk : kind = 1) (h : os_whole_access_os_wc_consent_mint_ok_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined = true),
    (caller_dom = owner_dom /\ Not (owner_dom = req_dom) /\ obj_id >= 1 /\ bound_match = 1 /\ eligible = 1 /\
      confirm_ms <= now_ms /\ now_ms <= deadline_ms /\ now_ms <= confirm_ms + owner_limit_ms) /\
    (forall (x_cap_active x_obj_erased x_anc_alive x_cap_boot x_live_boot x_cap_owner x_caller_dom x_cap_gen x_caller_gen x_cap_obj_ep x_live_obj_ep x_cap_slot_ep x_live_slot_ep x_cap_space x_target_space x_cap_obj_id x_target_obj_id x_cap_grantor x_cap_pol_ep x_obj_pol_ep x_cap_ops x_cap_sinks x_cap_types x_cap_flags x_cap_max_cls x_conf_cls x_sealed x_obj_foreign x_dom_hwm x_dom_fhwm x_dom_sinks_ceil x_obj_owner x_obj_type x_obj_sinks x_scope_ok x_now_ms x_lease_exp x_fs_cap_kind x_cid_pinned x_req_scheme x_obj_size x_max_req_bytes x_flow_method x_path_match x_max_redirects x_live_ui_boot x_cap_slot_id x_tk_state x_tk_boot x_tk_req_dom x_tk_req_gen x_tk_owner_dom x_tk_child_ref x_oc_space x_oc_obj_id x_oc_minted_slot : Int),
      inFix61 x_cap_active -> inFix61 x_obj_erased -> inFix61 x_anc_alive -> inFix61 x_cap_boot -> inFix61 x_live_boot -> inFix61 x_cap_owner -> inFix61 x_caller_dom -> inFix61 x_cap_gen -> inFix61 x_caller_gen -> inFix61 x_cap_obj_ep -> inFix61 x_live_obj_ep -> inFix61 x_cap_slot_ep -> inFix61 x_live_slot_ep -> inFix61 x_cap_space -> inFix61 x_target_space -> inFix61 x_cap_obj_id -> inFix61 x_target_obj_id -> inFix61 x_cap_grantor -> inFix61 x_cap_pol_ep -> inFix61 x_obj_pol_ep -> inFix61 x_cap_ops -> inFix61 x_cap_sinks -> inFix61 x_cap_types -> inFix61 x_cap_flags -> inFix61 x_cap_max_cls -> inFix61 x_conf_cls -> inFix61 x_sealed -> inFix61 x_obj_foreign -> inFix61 x_dom_hwm -> inFix61 x_dom_fhwm -> inFix61 x_dom_sinks_ceil -> inFix61 x_obj_owner -> inFix61 x_obj_type -> inFix61 x_obj_sinks -> inFix61 x_scope_ok -> inFix61 x_now_ms -> inFix61 x_lease_exp -> inFix61 x_fs_cap_kind -> inFix61 x_cid_pinned -> inFix61 x_req_scheme -> inFix61 x_obj_size -> inFix61 x_max_req_bytes -> inFix61 x_flow_method -> inFix61 x_path_match -> inFix61 x_max_redirects -> inFix61 x_live_ui_boot -> inFix61 x_cap_slot_id -> inFix61 x_tk_state -> inFix61 x_tk_boot -> inFix61 x_tk_req_dom -> inFix61 x_tk_req_gen -> inFix61 x_tk_owner_dom -> inFix61 x_tk_child_ref -> inFix61 x_oc_space -> inFix61 x_oc_obj_id -> inFix61 x_oc_minted_slot ->
      os_whole_access_os_wc_consent_export_ok_typed x_cap_active x_obj_erased x_anc_alive x_cap_boot x_live_boot x_cap_owner x_caller_dom x_cap_gen x_caller_gen x_cap_obj_ep x_live_obj_ep x_cap_slot_ep x_live_slot_ep x_cap_space x_target_space x_cap_obj_id x_target_obj_id x_cap_grantor x_cap_pol_ep x_obj_pol_ep x_cap_ops x_cap_sinks x_cap_types x_cap_flags x_cap_max_cls x_conf_cls x_sealed x_obj_foreign x_dom_hwm x_dom_fhwm x_dom_sinks_ceil x_obj_owner x_obj_type x_obj_sinks x_scope_ok x_now_ms x_lease_exp x_fs_cap_kind x_cid_pinned x_req_scheme x_obj_size x_max_req_bytes x_flow_method x_path_match x_max_redirects x_live_ui_boot x_cap_slot_id x_tk_state x_tk_boot x_tk_req_dom x_tk_req_gen x_tk_owner_dom x_tk_child_ref x_oc_space x_oc_obj_id x_oc_minted_slot = true -> x_tk_req_dom = req_dom -> x_tk_owner_dom = owner_dom ->
      x_caller_dom = req_dom /\ x_cap_grantor = owner_dom /\ Not (x_caller_dom = x_cap_grantor)) :=
  OsWholeSystemSafety.W1g_mint_export_roles

theorem Obl_W2a_gate_denies_privileged :
    forall (caller_dom held : Int) (h_caller_dom : inFix61 caller_dom) (h_held : inFix61 held),
    (AppDom caller_dom -> forall op, inFix61 op -> (op = 1 \/ op = 2 \/ op = 3 \/ op = 5) ->
      os_whole_access_os_wc_held_gate_p_typed op caller_dom held = false) /\
    (NoPriv held -> forall op, inFix61 op -> (op = 2 \/ op = 3 \/ op = 6 \/ op = 7 \/ op = 8) ->
      os_whole_access_os_wc_held_gate_p_typed op caller_dom held = false) /\
    (aFxAndInt held 4 = 0 -> os_whole_access_os_wc_held_gate_p_typed 9 caller_dom held = false) /\
    (aFxAndInt held 8 = 0 -> os_whole_access_os_wc_held_gate_p_typed 4 caller_dom held = false) :=
  OsWholeSystemSafety.W2a_gate_denies_privileged

theorem Obl_W2b_boot_and_keystore_contained :
    forall (held caller_dom n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema : Int)
    (h_held : inFix61 held) (h_caller_dom : inFix61 caller_dom)
    (h_n_valid : inFix61 n_valid) (h_thr : inFix61 thr) (h_rotating : inFix61 rotating) (h_n_cur : inFix61
    n_cur) (h_thr_cur : inFix61 thr_cur) (h_rel_kind : inFix61 rel_kind) (h_want_kind : inFix61 want_kind)
    (h_rel_epoch : inFix61 rel_epoch) (h_eff_epoch : inFix61 eff_epoch) (h_rel_svn : inFix61 rel_svn)
    (h_floor : inFix61 floor) (h_max_svn : inFix61 max_svn) (h_rel_class : inFix61 rel_class) (h_dev_class :
    inFix61 dev_class) (h_rel_tier : inFix61 rel_tier) (h_dev_tier : inFix61 dev_tier) (h_rel_min_s1 :
    inFix61 rel_min_s1) (h_s1_ver : inFix61 s1_ver) (h_rel_seq : inFix61 rel_seq) (h_run_seq : inFix61
    run_seq) (h_run_svn : inFix61 run_svn) (h_rel_schema : inFix61 rel_schema) (h_run_schema : inFix61
    run_schema)
    (key_class lock_state afu auth_ok key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen
     cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence : Int)
    (h_key_class : inFix61 key_class) (h_lock_state : inFix61 lock_state) (h_afu : inFix61 afu) (h_auth_ok :
    inFix61 auth_ok) (h_key_owner : inFix61 key_owner) (h_cap_active : inFix61 cap_active) (h_anc_alive :
    inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner :
    inFix61 cap_owner) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_slot_ep :
    inFix61 cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_classes : inFix61 cap_classes)
    (h_cap_ops : inFix61 cap_ops) (h_req_op : inFix61 req_op) (h_presence : inFix61 presence),
    (AppDom caller_dom ->
      os_whole_access_os_wc_policy_update_ok_typed held caller_dom n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema = false /\
      os_whole_access_os_wc_ks_priv_ok_typed held key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence = false) /\
    (thr > n_valid -> os_boot_access_os_ba_update_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema = false) /\
    (((Not (caller_dom = 1) /\ Not (caller_dom = 2) /\ (req_op = 8 \/ req_op = 16)) \/
      (Not (caller_dom = 1) /\ req_op = 32)) ->
      os_boot_access_os_ba_ks_use_ok_typed key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence = false) :=
  OsWholeSystemSafety.W2b_boot_and_keystore_contained

theorem Obl_W2c_device_contained :
    forall (held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only : Int)
    (h_held : inFix61 held)
    (h_cap_active : inFix61 cap_active) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot)
    (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom)
    (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_dev_ep : inFix61 cap_dev_ep)
    (h_live_dev_ep : inFix61 live_dev_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61
    live_slot_ep) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp) (h_dev_quarantined : inFix61
    dev_quarantined) (h_cap_kind : inFix61 cap_kind) (h_cap_ops : inFix61 cap_ops) (h_cap_dev_id : inFix61
    cap_dev_id) (h_part_dev_id : inFix61 part_dev_id) (h_part_dom : inFix61 part_dom) (h_op : inFix61 op)
    (h_off : inFix61 off) (h_len : inFix61 len) (h_erase_blk : inFix61 erase_blk) (h_prog_unit : inFix61
    prog_unit) (h_ppage : inFix61 ppage) (h_part_size : inFix61 part_size) (h_part_off : inFix61 part_off)
    (h_wp_lo : inFix61 wp_lo) (h_wp_hi : inFix61 wp_hi) (h_blank_cert : inFix61 blank_cert) (h_reprog_ok :
    inFix61 reprog_ok) (h_erase_no_rev : inFix61 erase_no_rev) (h_in_erase : inFix61 in_erase) (h_power_fail
    : inFix61 power_fail) (h_read_only : inFix61 read_only)
    (cap_flags iova_lo iova_hi iova perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen
     iommu_ok : Int)
    (h_cap_flags : inFix61 cap_flags) (h_iova_lo : inFix61 iova_lo) (h_iova_hi : inFix61 iova_hi) (h_iova : inFix61 iova)
    (h_perm : inFix61 perm) (h_frame_kind : inFix61 frame_kind) (h_frame_owner : inFix61 frame_owner)
    (h_frame_holder : inFix61 frame_holder) (h_owner_hwm : inFix61 owner_hwm) (h_owner_sinks : inFix61 owner_sinks)
    (h_owner_frozen : inFix61 owner_frozen) (h_iommu_ok : inFix61 iommu_ok),
    (NoPriv held ->
      os_whole_access_os_wc_dma_map_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = false /\
      os_whole_access_os_wc_flash_write_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only = false) /\
    (Not (cap_owner = caller_dom) ->
      os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = false /\
      os_whole_access_os_wc_flash_write_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only = false) /\
    (Not (cap_kind = 3) -> os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = false) /\
    ((read_only = 1 \/ Not (cap_dev_id = part_dev_id) \/ Not (part_dom = caller_dom)) ->
      os_whole_access_os_wc_flash_write_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only = false) :=
  OsWholeSystemSafety.W2c_device_contained

theorem Obl_W2d_foreign_space_contained :
    forall (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep
    live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor
    cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed
    new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm
    dom_sinks_ceil obj_owner obj_type obj_sinks obj_foreign scope_ok req_op req_sink now_ms lease_exp : Int)
    (h_cap_active : inFix61 cap_active) (h_obj_erased : inFix61 obj_erased) (h_anc_alive : inFix61 anc_alive)
    (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner)
    (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen)
    (h_cap_obj_ep : inFix61 cap_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_cap_slot_ep : inFix61
    cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_cap_space : inFix61 cap_space) (h_target_space :
    inFix61 target_space) (h_cap_obj_id : inFix61 cap_obj_id) (h_target_obj_id : inFix61 target_obj_id)
    (h_cap_grantor : inFix61 cap_grantor) (h_cap_pol_ep : inFix61 cap_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_cap_ops : inFix61 cap_ops) (h_req_ops_mask : inFix61 req_ops_mask) (h_cap_types : inFix61
    cap_types) (h_cap_sinks : inFix61 cap_sinks) (h_cap_flags : inFix61 cap_flags) (h_cap_max_cls : inFix61
    cap_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed : inFix61 sealed) (h_new_cls : inFix61 new_cls)
    (h_new_sealed : inFix61 new_sealed) (h_old_sinks : inFix61 old_sinks) (h_new_sinks : inFix61 new_sinks)
    (h_old_foreign : inFix61 old_foreign) (h_new_foreign : inFix61 new_foreign) (h_space_min_cls : inFix61
    space_min_cls) (h_dom_hwm : inFix61 dom_hwm) (h_dom_fhwm : inFix61 dom_fhwm) (h_dom_sinks_ceil : inFix61
    dom_sinks_ceil) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks : inFix61
    obj_sinks) (h_obj_foreign : inFix61 obj_foreign) (h_scope_ok : inFix61 scope_ok) (h_req_op : inFix61
    req_op) (h_req_sink : inFix61 req_sink) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp)
    (hb : ((conf_cls = 3 /\ Not (caller_dom = obj_owner)) \/
      (conf_cls = 2 /\ Not (caller_dom = obj_owner) /\
        Not (aFxAndInt cap_flags 2 = 2 /\ cap_grantor = obj_owner /\ cap_pol_ep = obj_pol_ep)) \/
      Not (cap_space = target_space))),
    OsAccessExtracted.os_acc_entry_visible_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops req_ops_mask cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms lease_exp = false /\
    OsAccessExtracted.os_acc_fs_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_types cap_sinks cap_flags cap_max_cls conf_cls sealed new_cls new_sealed old_sinks new_sinks old_foreign new_foreign space_min_cls dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type scope_ok req_op now_ms lease_exp = false /\
    OsAccessExtracted.os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok req_sink now_ms lease_exp = false :=
  OsWholeSystemSafety.W2d_foreign_space_contained

theorem Obl_W2e_net_admin_and_secure_layer_contained :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_net_ep live_net_ep
    cap_slot_ep live_slot_ep now_ms lease_exp quarantined dom_untrusted cap_kind cap_ops cap_flags req_op
    reset_op : Int)
    (h_cap_active : inFix61 cap_active) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot)
    (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom)
    (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_net_ep : inFix61 cap_net_ep)
    (h_live_net_ep : inFix61 live_net_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61
    live_slot_ep) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp) (h_quarantined : inFix61
    quarantined) (h_dom_untrusted : inFix61 dom_untrusted) (h_cap_kind : inFix61 cap_kind) (h_cap_ops :
    inFix61 cap_ops) (h_cap_flags : inFix61 cap_flags) (h_req_op : inFix61 req_op) (h_reset_op : inFix61
    reset_op)
    (kind layer holder q held : Int) (h_kind : inFix61 kind) (h_layer : inFix61 layer) (h_holder : inFix61 holder)
    (h_q : inFix61 q) (h_held : inFix61 held),
    (Not (caller_dom = 1) -> Not (caller_dom = 2) ->
      OsNetAccessExtracted.os_net_access_os_net_admin_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_net_ep live_net_ep cap_slot_ep live_slot_ep now_ms lease_exp quarantined dom_untrusted cap_kind cap_ops cap_flags req_op reset_op = false) /\
    ((holder = 3 \/ holder = 4) -> (kind = 4 \/ kind = 5) ->
      OsUiAccessExtracted.os_ui_access_os_ui_layer_allowed_core_typed kind layer holder q = false) /\
    (Not (caller_dom = 14) -> os_whole_access_os_wc_held_gate_p_typed 5 caller_dom held = false) :=
  OsWholeSystemSafety.W2e_net_admin_and_secure_layer_contained

theorem Obl_W3a_shared_identity :
    forall (subs cd launch_boot launch_gen sfb sfo sfg sfe sfs snb sno sng sne sns sub suo sug sue sus sdb sdo sdg
    sde sds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds : Int)
    (h_subs : inFix61 subs) (h_cd : inFix61 cd) (h_launch_boot : inFix61 launch_boot) (h_launch_gen : inFix61
    launch_gen) (h_sfb : inFix61 sfb) (h_sfo : inFix61 sfo) (h_sfg : inFix61 sfg) (h_sfe : inFix61 sfe)
    (h_sfs : inFix61 sfs) (h_snb : inFix61 snb) (h_sno : inFix61 sno) (h_sng : inFix61 sng) (h_sne : inFix61
    sne) (h_sns : inFix61 sns) (h_sub : inFix61 sub) (h_suo : inFix61 suo) (h_sug : inFix61 sug) (h_sue :
    inFix61 sue) (h_sus : inFix61 sus) (h_sdb : inFix61 sdb) (h_sdo : inFix61 sdo) (h_sdg : inFix61 sdg)
    (h_sde : inFix61 sde) (h_sds : inFix61 sds) (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb)
    (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs) (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61
    lns) (h_lub : inFix61 lub) (h_lue : inFix61 lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde :
    inFix61 lde) (h_lds : inFix61 lds)
    (h : os_whole_access_os_wc_coherent_p_typed subs cd lg lb launch_boot launch_gen sfb sfo sfg sfe sfs lfb lfe lfs snb sno sng sne sns lnb lne lns sub suo sug sue sus lub lue lus sdb sdo sdg sde sds ldb lde lds = true),
    launch_boot = lb /\ launch_gen = lg /\
    partR 1 subs sfb sfo sfg sfe sfs lfb lfe lfs cd lg /\ partR 2 subs snb sno sng sne sns lnb lne lns cd lg /\
    partR 4 subs sub suo sug sue sus lub lue lus cd lg /\ partR 8 subs sdb sdo sdg sde sds ldb lde lds cd lg :=
  OsWholeSystemSafety.W3a_shared_identity

theorem Obl_W3b_stale_stamp_denied :
    forall (subs cd launch_boot launch_gen sfb sfo sfg sfe sfs snb sno sng sne sns sub suo sug sue sus sdb sdo sdg
    sde sds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds : Int)
    (h_subs : inFix61 subs) (h_cd : inFix61 cd) (h_launch_boot : inFix61 launch_boot) (h_launch_gen : inFix61
    launch_gen) (h_sfb : inFix61 sfb) (h_sfo : inFix61 sfo) (h_sfg : inFix61 sfg) (h_sfe : inFix61 sfe)
    (h_sfs : inFix61 sfs) (h_snb : inFix61 snb) (h_sno : inFix61 sno) (h_sng : inFix61 sng) (h_sne : inFix61
    sne) (h_sns : inFix61 sns) (h_sub : inFix61 sub) (h_suo : inFix61 suo) (h_sug : inFix61 sug) (h_sue :
    inFix61 sue) (h_sus : inFix61 sus) (h_sdb : inFix61 sdb) (h_sdo : inFix61 sdo) (h_sdg : inFix61 sdg)
    (h_sde : inFix61 sde) (h_sds : inFix61 sds) (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb)
    (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs) (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61
    lns) (h_lub : inFix61 lub) (h_lue : inFix61 lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde :
    inFix61 lde) (h_lds : inFix61 lds)
    (hb : Not (lb = launch_boot) \/ Not (lg = launch_gen) \/ (aFxAndInt subs 1 = 1 /\ Not (sfb = lfb)) \/
      (aFxAndInt subs 2 = 2 /\ Not (snb = lnb)) \/ (aFxAndInt subs 4 = 4 /\ Not (sub = lub)) \/
      (aFxAndInt subs 8 = 8 /\ Not (sdb = ldb))),
    os_whole_access_os_wc_coherent_p_typed subs cd lg lb launch_boot launch_gen sfb sfo sfg sfe sfs lfb lfe lfs snb sno sng sne sns lnb lne lns sub suo sug sue sus lub lue lus sdb sdo sdg sde sds ldb lde lds = false :=
  OsWholeSystemSafety.W3b_stale_stamp_denied

theorem Obl_W3c_no_resurrection :
    forall (subs cd launch_boot launch_gen sfb sfo sfg sfe sfs snb sno sng sne sns sub suo sug sue sus sdb sdo sdg
    sde sds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus
    mdb mde mds : Int)
    (h_subs : inFix61 subs) (h_cd : inFix61 cd) (h_launch_boot : inFix61 launch_boot) (h_launch_gen : inFix61
    launch_gen) (h_sfb : inFix61 sfb) (h_sfo : inFix61 sfo) (h_sfg : inFix61 sfg) (h_sfe : inFix61 sfe)
    (h_sfs : inFix61 sfs) (h_snb : inFix61 snb) (h_sno : inFix61 sno) (h_sng : inFix61 sng) (h_sne : inFix61
    sne) (h_sns : inFix61 sns) (h_sub : inFix61 sub) (h_suo : inFix61 suo) (h_sug : inFix61 sug) (h_sue :
    inFix61 sue) (h_sus : inFix61 sus) (h_sdb : inFix61 sdb) (h_sdo : inFix61 sdo) (h_sdg : inFix61 sdg)
    (h_sde : inFix61 sde) (h_sds : inFix61 sds) (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb)
    (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs) (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61
    lns) (h_lub : inFix61 lub) (h_lue : inFix61 lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde :
    inFix61 lde) (h_lds : inFix61 lds) (h_mb : inFix61 mb) (h_mg : inFix61 mg) (h_mfb : inFix61 mfb) (h_mfe :
    inFix61 mfe) (h_mfs : inFix61 mfs) (h_mnb : inFix61 mnb) (h_mne : inFix61 mne) (h_mns : inFix61 mns)
    (h_mub : inFix61 mub) (h_mue : inFix61 mue) (h_mus : inFix61 mus) (h_mdb : inFix61 mdb) (h_mde : inFix61
    mde) (h_mds : inFix61 mds)
    (hs : os_whole_access_os_wc_epoch_step_ok_typed lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds = true)
    (hf : aFxAndInt subs 1 = 1 -> sfb <= lfb /\ sfe <= lfe /\ sfs <= lfs)
    (hn : aFxAndInt subs 2 = 2 -> snb <= lnb /\ sne <= lne /\ sns <= lns)
    (hu : aFxAndInt subs 4 = 4 -> sub <= lub /\ sue <= lue /\ sus <= lus)
    (hd : aFxAndInt subs 8 = 8 -> sdb <= ldb /\ sde <= lde /\ sds <= lds)
    (hlb : launch_boot <= lb) (hlg : launch_gen <= lg)
    (h : os_whole_access_os_wc_coherent_p_typed subs cd mg mb launch_boot launch_gen sfb sfo sfg sfe sfs mfb mfe mfs snb sno sng sne sns mnb mne mns sub suo sug sue sus mub mue mus sdb sdo sdg sde sds mdb mde mds = true),
    os_whole_access_os_wc_coherent_p_typed subs cd lg lb launch_boot launch_gen sfb sfo sfg sfe sfs lfb lfe lfs snb sno sng sne sns lnb lne lns sub suo sug sue sus lub lue lus sdb sdo sdg sde sds ldb lde lds = true :=
  OsWholeSystemSafety.W3c_no_resurrection

theorem Obl_W3d_recheck_after_revocation_fails :
    forall (subs cd launch_boot launch_gen sfb sfo sfg sfe sfs snb sno sng sne sns sub suo sug sue sus sdb sdo sdg
    sde sds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus
    mdb mde mds : Int)
    (h_subs : inFix61 subs) (h_cd : inFix61 cd) (h_launch_boot : inFix61 launch_boot) (h_launch_gen : inFix61
    launch_gen) (h_sfb : inFix61 sfb) (h_sfo : inFix61 sfo) (h_sfg : inFix61 sfg) (h_sfe : inFix61 sfe)
    (h_sfs : inFix61 sfs) (h_snb : inFix61 snb) (h_sno : inFix61 sno) (h_sng : inFix61 sng) (h_sne : inFix61
    sne) (h_sns : inFix61 sns) (h_sub : inFix61 sub) (h_suo : inFix61 suo) (h_sug : inFix61 sug) (h_sue :
    inFix61 sue) (h_sus : inFix61 sus) (h_sdb : inFix61 sdb) (h_sdo : inFix61 sdo) (h_sdg : inFix61 sdg)
    (h_sde : inFix61 sde) (h_sds : inFix61 sds) (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb)
    (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs) (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61
    lns) (h_lub : inFix61 lub) (h_lue : inFix61 lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde :
    inFix61 lde) (h_lds : inFix61 lds) (h_mb : inFix61 mb) (h_mg : inFix61 mg) (h_mfb : inFix61 mfb) (h_mfe :
    inFix61 mfe) (h_mfs : inFix61 mfs) (h_mnb : inFix61 mnb) (h_mne : inFix61 mne) (h_mns : inFix61 mns)
    (h_mub : inFix61 mub) (h_mue : inFix61 mue) (h_mus : inFix61 mus) (h_mdb : inFix61 mdb) (h_mde : inFix61
    mde) (h_mds : inFix61 mds)
    (h : os_whole_access_os_wc_coherent_p_typed subs cd lg lb launch_boot launch_gen sfb sfo sfg sfe sfs lfb lfe lfs snb sno sng sne sns lnb lne lns sub suo sug sue sus lub lue lus sdb sdo sdg sde sds ldb lde lds = true)
    (hr : os_whole_access_os_wc_epoch_revokes_p_typed subs lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds = true),
    os_whole_access_os_wc_coherent_p_typed subs cd mg mb launch_boot launch_gen sfb sfo sfg sfe sfs mfb mfe mfs snb sno sng sne sns mnb mne mns sub suo sug sue sus mub mue mus sdb sdo sdg sde sds mdb mde mds = false :=
  OsWholeSystemSafety.W3d_recheck_after_revocation_fails

theorem Obl_W3e_step_preorder :
    forall (lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde
    mds nb ng nfb nfe nfs nnb nne nns nub nue nus ndb nde nds : Int)
    (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb) (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs)
    (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61 lns) (h_lub : inFix61 lub) (h_lue : inFix61
    lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde : inFix61 lde) (h_lds : inFix61 lds) (h_mb :
    inFix61 mb) (h_mg : inFix61 mg) (h_mfb : inFix61 mfb) (h_mfe : inFix61 mfe) (h_mfs : inFix61 mfs) (h_mnb
    : inFix61 mnb) (h_mne : inFix61 mne) (h_mns : inFix61 mns) (h_mub : inFix61 mub) (h_mue : inFix61 mue)
    (h_mus : inFix61 mus) (h_mdb : inFix61 mdb) (h_mde : inFix61 mde) (h_mds : inFix61 mds) (h_nb : inFix61
    nb) (h_ng : inFix61 ng) (h_nfb : inFix61 nfb) (h_nfe : inFix61 nfe) (h_nfs : inFix61 nfs) (h_nnb :
    inFix61 nnb) (h_nne : inFix61 nne) (h_nns : inFix61 nns) (h_nub : inFix61 nub) (h_nue : inFix61 nue)
    (h_nus : inFix61 nus) (h_ndb : inFix61 ndb) (h_nde : inFix61 nde) (h_nds : inFix61 nds),
    (vid lb /\ vid lg /\ vid lfb /\ vid lfe /\ vid lfs /\ vid lnb /\ vid lne /\ vid lns /\ vid lub /\ vid lue /\ vid lus /\
      vid ldb /\ vid lde /\ vid lds -> os_whole_access_os_wc_epoch_step_ok_typed lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds = true) /\
    (os_whole_access_os_wc_epoch_step_ok_typed lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds = true ->
      os_whole_access_os_wc_epoch_step_ok_typed mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds nb ng nfb nfe nfs nnb nne nns nub nue nus ndb nde nds = true ->
      os_whole_access_os_wc_epoch_step_ok_typed lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds nb ng nfb nfe nfs nnb nne nns nub nue nus ndb nde nds = true) :=
  OsWholeSystemSafety.W3e_step_preorder

theorem Obl_W3f_respawn_denies_old_stamp :
    forall (subs cd launch_boot launch_gen sfb sfo sfg sfe sfs snb sno sng sne sns sub suo sug sue sus sdb sdo sdg
    sde sds lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds : Int)
    (h_subs : inFix61 subs) (h_cd : inFix61 cd) (h_launch_boot : inFix61 launch_boot) (h_launch_gen : inFix61
    launch_gen) (h_sfb : inFix61 sfb) (h_sfo : inFix61 sfo) (h_sfg : inFix61 sfg) (h_sfe : inFix61 sfe)
    (h_sfs : inFix61 sfs) (h_snb : inFix61 snb) (h_sno : inFix61 sno) (h_sng : inFix61 sng) (h_sne : inFix61
    sne) (h_sns : inFix61 sns) (h_sub : inFix61 sub) (h_suo : inFix61 suo) (h_sug : inFix61 sug) (h_sue :
    inFix61 sue) (h_sus : inFix61 sus) (h_sdb : inFix61 sdb) (h_sdo : inFix61 sdo) (h_sdg : inFix61 sdg)
    (h_sde : inFix61 sde) (h_sds : inFix61 sds) (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb)
    (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs) (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61
    lns) (h_lub : inFix61 lub) (h_lue : inFix61 lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde :
    inFix61 lde) (h_lds : inFix61 lds)
    (digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified
     quarantined scope lock_state tier_code tier_mask trust_class install_classes live_boot prev_gen new_gen : Int)
    (h_prev_gen : inFix61 prev_gen) (h_new_gen : inFix61 new_gen)
    (hl : os_whole_access_os_wc_launch_record_ok_typed digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn
      os_svn arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class
      install_classes live_boot prev_gen new_gen = true)
    (hg : launch_gen <= prev_gen) (hlg : lg = new_gen),
    os_whole_access_os_wc_coherent_p_typed subs cd lg lb launch_boot launch_gen sfb sfo sfg sfe sfs lfb lfe lfs snb sno sng sne sns lnb lne lns sub suo sug sue sus lub lue lus sdb sdo sdg sde sds ldb lde lds = false :=
  OsWholeSystemSafety.W3f_respawn_denies_old_stamp

theorem Obl_W3g_reboot_revokes :
    forall (lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde
    mds : Int)
    (h_lb : inFix61 lb) (h_lg : inFix61 lg) (h_lfb : inFix61 lfb) (h_lfe : inFix61 lfe) (h_lfs : inFix61 lfs)
    (h_lnb : inFix61 lnb) (h_lne : inFix61 lne) (h_lns : inFix61 lns) (h_lub : inFix61 lub) (h_lue : inFix61
    lue) (h_lus : inFix61 lus) (h_ldb : inFix61 ldb) (h_lde : inFix61 lde) (h_lds : inFix61 lds) (h_mb :
    inFix61 mb) (h_mg : inFix61 mg) (h_mfb : inFix61 mfb) (h_mfe : inFix61 mfe) (h_mfs : inFix61 mfs) (h_mnb
    : inFix61 mnb) (h_mne : inFix61 mne) (h_mns : inFix61 mns) (h_mub : inFix61 mub) (h_mue : inFix61 mue)
    (h_mus : inFix61 mus) (h_mdb : inFix61 mdb) (h_mde : inFix61 mde) (h_mds : inFix61 mds)
    (hv : vid lb /\ vid lg /\ vid lfb /\ vid lfe /\ vid lfs /\ vid lnb /\ vid lne /\ vid lns /\ vid lub /\ vid lue /\
      vid lus /\ vid ldb /\ vid lde /\ vid lds /\ vid mb /\ vid mg /\ vid mfb /\ vid mfe /\ vid mfs /\ vid mnb /\ vid mne /\
      vid mns /\ vid mub /\ vid mue /\ vid mus /\ vid mdb /\ vid mde /\ vid mds)
    (hb : mb > lb)
    (hf : mfb > lfb \/ (mfb = lfb /\ mfe >= lfe /\ mfs >= lfs))
    (hn : mnb > lnb \/ (mnb = lnb /\ mne >= lne /\ mns >= lns))
    (hu : mub > lub \/ (mub = lub /\ mue >= lue /\ mus >= lus))
    (hd : mdb > ldb \/ (mdb = ldb /\ mde >= lde /\ mds >= lds)),
    os_whole_access_os_wc_epoch_step_ok_typed lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds = true /\
    (forall subs, inFix61 subs -> 0 <= subs -> subs <= 15 ->
      os_whole_access_os_wc_epoch_revokes_p_typed subs lb lg lfb lfe lfs lnb lne lns lub lue lus ldb lde lds mb mg mfb mfe mfs mnb mne mns mub mue mus mdb mde mds = true) :=
  OsWholeSystemSafety.W3g_reboot_revokes

theorem Obl_W4a_within_exact :
    forall (cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops
    ceil_types ceil_sinks ceil_meta ceil_max_cls ops sinks zones schemes tls nmeta pmin pmax conns redir req
    resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow
    cap_rights ceil_surf_rights ceil_in_mask ceil_cam_rights cap_class cap_off cap_len cap_irqs ceil_class
    ceil_off ceil_len ceil_irqs : Int)
    (h_cap_kind : inFix61 cap_kind) (h_cap_space : inFix61 cap_space) (h_cap_ops : inFix61 cap_ops)
    (h_cap_types : inFix61 cap_types) (h_cap_sinks : inFix61 cap_sinks) (h_cap_meta : inFix61 cap_meta)
    (h_cap_max_cls : inFix61 cap_max_cls) (h_ceil_space : inFix61 ceil_space) (h_ceil_kinds : inFix61
    ceil_kinds) (h_ceil_ops : inFix61 ceil_ops) (h_ceil_types : inFix61 ceil_types) (h_ceil_sinks : inFix61
    ceil_sinks) (h_ceil_meta : inFix61 ceil_meta) (h_ceil_max_cls : inFix61 ceil_max_cls) (h_ops : inFix61
    ops) (h_sinks : inFix61 sinks) (h_zones : inFix61 zones) (h_schemes : inFix61 schemes) (h_tls : inFix61
    tls) (h_nmeta : inFix61 nmeta) (h_pmin : inFix61 pmin) (h_pmax : inFix61 pmax) (h_conns : inFix61 conns)
    (h_redir : inFix61 redir) (h_req : inFix61 req) (h_resp : inFix61 resp) (h_flow : inFix61 flow) (h_c_ops
    : inFix61 c_ops) (h_c_sinks : inFix61 c_sinks) (h_c_zones : inFix61 c_zones) (h_c_schemes : inFix61
    c_schemes) (h_c_tls : inFix61 c_tls) (h_c_nmeta : inFix61 c_nmeta) (h_c_pmin : inFix61 c_pmin) (h_c_pmax
    : inFix61 c_pmax) (h_c_conns : inFix61 c_conns) (h_c_redir : inFix61 c_redir) (h_c_req : inFix61 c_req)
    (h_c_resp : inFix61 c_resp) (h_c_flow : inFix61 c_flow) (h_cap_rights : inFix61 cap_rights)
    (h_ceil_surf_rights : inFix61 ceil_surf_rights) (h_ceil_in_mask : inFix61 ceil_in_mask)
    (h_ceil_cam_rights : inFix61 ceil_cam_rights) (h_cap_class : inFix61 cap_class) (h_cap_off : inFix61
    cap_off) (h_cap_len : inFix61 cap_len) (h_cap_irqs : inFix61 cap_irqs) (h_ceil_class : inFix61
    ceil_class) (h_ceil_off : inFix61 ceil_off) (h_ceil_len : inFix61 ceil_len) (h_ceil_irqs : inFix61
    ceil_irqs),
    (os_whole_access_os_wc_fs_within_p_typed cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls = true <-> fsWR cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls) /\
    (os_whole_access_os_wc_net_within_p_typed cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow = true <-> netWR cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow) /\
    (os_whole_access_os_wc_ui_within_p_typed cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = true <-> uiWR cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights) /\
    (os_whole_access_os_wc_dev_within_p_typed cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs = true <-> devWR cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs) :=
  OsWholeSystemSafety.W4a_within_exact

theorem Obl_W4b_fs_derive_preserves_ceiling :
    forall (p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep
    p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner
    t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags
    p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep
    scope_narrow_ok dom_slots target_untrusted now_ms ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks
    ceil_meta ceil_max_cls : Int)
    (h_p_active : inFix61 p_active) (h_p_anc_alive : inFix61 p_anc_alive) (h_p_boot : inFix61 p_boot)
    (h_live_boot : inFix61 live_boot) (h_p_owner : inFix61 p_owner) (h_caller_dom : inFix61 caller_dom)
    (h_c_owner : inFix61 c_owner) (h_p_gen : inFix61 p_gen) (h_caller_gen : inFix61 caller_gen) (h_p_obj_ep :
    inFix61 p_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_p_slot_ep : inFix61 p_slot_ep) (h_live_slot_ep
    : inFix61 live_slot_ep) (h_p_space : inFix61 p_space) (h_c_space : inFix61 c_space) (h_p_obj_id : inFix61
    p_obj_id) (h_c_obj_id : inFix61 c_obj_id) (h_p_kind : inFix61 p_kind) (h_c_kind : inFix61 c_kind)
    (h_c_scoped : inFix61 c_scoped) (h_t_obj_exists : inFix61 t_obj_exists) (h_t_obj_owner : inFix61
    t_obj_owner) (h_t_obj_cls : inFix61 t_obj_cls) (h_t_obj_type : inFix61 t_obj_type) (h_t_obj_pol_ep :
    inFix61 t_obj_pol_ep) (h_t_obj_foreign : inFix61 t_obj_foreign) (h_c_grantor : inFix61 c_grantor)
    (h_c_pol_ep : inFix61 c_pol_ep) (h_p_ops : inFix61 p_ops) (h_p_types : inFix61 p_types) (h_p_sinks :
    inFix61 p_sinks) (h_p_meta : inFix61 p_meta) (h_p_flags : inFix61 p_flags) (h_p_max_cls : inFix61
    p_max_cls) (h_p_lease : inFix61 p_lease) (h_p_depth : inFix61 p_depth) (h_c_ops : inFix61 c_ops)
    (h_c_types : inFix61 c_types) (h_c_sinks : inFix61 c_sinks) (h_c_meta : inFix61 c_meta) (h_c_flags :
    inFix61 c_flags) (h_c_max_cls : inFix61 c_max_cls) (h_c_lease : inFix61 c_lease) (h_c_depth : inFix61
    c_depth) (h_c_obj_ep : inFix61 c_obj_ep) (h_scope_narrow_ok : inFix61 scope_narrow_ok) (h_dom_slots :
    inFix61 dom_slots) (h_target_untrusted : inFix61 target_untrusted) (h_now_ms : inFix61 now_ms)
    (h_ceil_space : inFix61 ceil_space) (h_ceil_kinds : inFix61 ceil_kinds) (h_ceil_ops : inFix61 ceil_ops)
    (h_ceil_types : inFix61 ceil_types) (h_ceil_sinks : inFix61 ceil_sinks) (h_ceil_meta : inFix61 ceil_meta)
    (h_ceil_max_cls : inFix61 ceil_max_cls)
    (hw : os_whole_access_os_wc_fs_within_p_typed p_kind p_space p_ops p_types p_sinks p_meta p_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls = true)
    (hd : OsAccessExtracted.os_acc_derive_allowed_core_typed p_active p_anc_alive p_boot live_boot p_owner caller_dom c_owner p_gen caller_gen p_obj_ep live_obj_ep p_slot_ep live_slot_ep p_space c_space p_obj_id c_obj_id p_kind c_kind c_scoped t_obj_exists t_obj_owner t_obj_cls t_obj_type t_obj_pol_ep t_obj_foreign c_grantor c_pol_ep p_ops p_types p_sinks p_meta p_flags p_max_cls p_lease p_depth c_ops c_types c_sinks c_meta c_flags c_max_cls c_lease c_depth c_obj_ep scope_narrow_ok dom_slots target_untrusted now_ms = true),
    os_whole_access_os_wc_fs_within_p_typed c_kind c_space c_ops c_types c_sinks c_meta c_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls = true :=
  OsWholeSystemSafety.W4b_fs_derive_preserves_ceiling

theorem Obl_W4c_net_derive_preserves_ceiling :
    forall (p_active anc_alive p_boot live_boot p_owner caller_dom p_gen caller_gen p_net_ep live_net_ep p_slot_ep
    live_slot_ep now_ms p_lease quarantined target_untrusted target_net_ok target_slots p_depth p_kind p_ops
    c_ops p_sinks c_sinks p_zones c_zones p_schemes c_schemes p_tls p_meta c_meta p_flags c_flags p_pmin
    p_pmax c_pmin c_pmax p_conns c_conns p_redir c_redir p_req c_req p_resp c_resp c_lease host_narrow_ok
    c_host_exact p_flow k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req
    k_resp k_flow : Int)
    (h_p_active : inFix61 p_active) (h_anc_alive : inFix61 anc_alive) (h_p_boot : inFix61 p_boot)
    (h_live_boot : inFix61 live_boot) (h_p_owner : inFix61 p_owner) (h_caller_dom : inFix61 caller_dom)
    (h_p_gen : inFix61 p_gen) (h_caller_gen : inFix61 caller_gen) (h_p_net_ep : inFix61 p_net_ep)
    (h_live_net_ep : inFix61 live_net_ep) (h_p_slot_ep : inFix61 p_slot_ep) (h_live_slot_ep : inFix61
    live_slot_ep) (h_now_ms : inFix61 now_ms) (h_p_lease : inFix61 p_lease) (h_quarantined : inFix61
    quarantined) (h_target_untrusted : inFix61 target_untrusted) (h_target_net_ok : inFix61 target_net_ok)
    (h_target_slots : inFix61 target_slots) (h_p_depth : inFix61 p_depth) (h_p_kind : inFix61 p_kind)
    (h_p_ops : inFix61 p_ops) (h_c_ops : inFix61 c_ops) (h_p_sinks : inFix61 p_sinks) (h_c_sinks : inFix61
    c_sinks) (h_p_zones : inFix61 p_zones) (h_c_zones : inFix61 c_zones) (h_p_schemes : inFix61 p_schemes)
    (h_c_schemes : inFix61 c_schemes) (h_p_tls : inFix61 p_tls) (h_p_meta : inFix61 p_meta) (h_c_meta :
    inFix61 c_meta) (h_p_flags : inFix61 p_flags) (h_c_flags : inFix61 c_flags) (h_p_pmin : inFix61 p_pmin)
    (h_p_pmax : inFix61 p_pmax) (h_c_pmin : inFix61 c_pmin) (h_c_pmax : inFix61 c_pmax) (h_p_conns : inFix61
    p_conns) (h_c_conns : inFix61 c_conns) (h_p_redir : inFix61 p_redir) (h_c_redir : inFix61 c_redir)
    (h_p_req : inFix61 p_req) (h_c_req : inFix61 c_req) (h_p_resp : inFix61 p_resp) (h_c_resp : inFix61
    c_resp) (h_c_lease : inFix61 c_lease) (h_host_narrow_ok : inFix61 host_narrow_ok) (h_c_host_exact :
    inFix61 c_host_exact) (h_p_flow : inFix61 p_flow) (h_k_ops : inFix61 k_ops) (h_k_sinks : inFix61 k_sinks)
    (h_k_zones : inFix61 k_zones) (h_k_schemes : inFix61 k_schemes) (h_k_tls : inFix61 k_tls) (h_k_meta :
    inFix61 k_meta) (h_k_pmin : inFix61 k_pmin) (h_k_pmax : inFix61 k_pmax) (h_k_conns : inFix61 k_conns)
    (h_k_redir : inFix61 k_redir) (h_k_req : inFix61 k_req) (h_k_resp : inFix61 k_resp) (h_k_flow : inFix61
    k_flow)
    (hw : os_whole_access_os_wc_net_within_p_typed 0 p_ops p_sinks p_zones p_schemes p_tls p_meta p_pmin p_pmax p_conns p_redir p_req p_resp p_flow k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow = true)
    (hd : OsNetAccessExtracted.os_net_access_os_net_derive_allowed_core_typed p_active anc_alive p_boot live_boot p_owner caller_dom p_gen caller_gen p_net_ep live_net_ep p_slot_ep live_slot_ep now_ms p_lease quarantined target_untrusted target_net_ok target_slots p_depth p_kind p_ops c_ops p_sinks c_sinks p_zones c_zones p_schemes c_schemes p_tls p_meta c_meta p_flags c_flags p_pmin p_pmax c_pmin c_pmax p_conns c_conns p_redir c_redir p_req c_req p_resp c_resp c_lease host_narrow_ok c_host_exact = true),
    os_whole_access_os_wc_net_within_p_typed 0 c_ops c_sinks c_zones c_schemes p_tls c_meta c_pmin c_pmax c_conns c_redir c_req c_resp p_flow k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow = true :=
  OsWholeSystemSafety.W4c_net_derive_preserves_ceiling

theorem Obl_W4d_ui_derive_preserves_ceiling :
    forall (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep
    live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease
    c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms
    quarantined ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights : Int)
    (h_cap_active : inFix61 cap_active) (h_tgt_dead : inFix61 tgt_dead) (h_anc_alive : inFix61 anc_alive)
    (h_cap_boot : inFix61 cap_boot) (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner)
    (h_caller_dom : inFix61 caller_dom) (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen)
    (h_cap_tgt_ep : inFix61 cap_tgt_ep) (h_live_tgt_ep : inFix61 live_tgt_ep) (h_cap_slot_ep : inFix61
    cap_slot_ep) (h_live_slot_ep : inFix61 live_slot_ep) (h_p_cap_kind : inFix61 p_cap_kind) (h_p_kind :
    inFix61 p_kind) (h_p_rights : inFix61 p_rights) (h_p_in_mask : inFix61 p_in_mask) (h_p_depth : inFix61
    p_depth) (h_p_flags : inFix61 p_flags) (h_p_lease : inFix61 p_lease) (h_c_rights : inFix61 c_rights)
    (h_c_in_mask : inFix61 c_in_mask) (h_c_depth : inFix61 c_depth) (h_c_flags : inFix61 c_flags) (h_c_lease
    : inFix61 c_lease) (h_tgt_holder : inFix61 tgt_holder) (h_tgt_untrusted : inFix61 tgt_untrusted)
    (h_tgt_live : inFix61 tgt_live) (h_tgt_allowed : inFix61 tgt_allowed) (h_dom_slots : inFix61 dom_slots)
    (h_now_ms : inFix61 now_ms) (h_quarantined : inFix61 quarantined) (h_ceil_kinds : inFix61 ceil_kinds)
    (h_ceil_surf_rights : inFix61 ceil_surf_rights) (h_ceil_in_mask : inFix61 ceil_in_mask)
    (h_ceil_cam_rights : inFix61 ceil_cam_rights)
    (hs : os_whole_access_os_wc_ui_within_p_typed 1 p_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = true)
    (hi : os_whole_access_os_wc_ui_within_p_typed 2 p_in_mask ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = true)
    (hd : OsUiAccessExtracted.os_ui_access_os_ui_derive_sub_ok_core_typed cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep p_cap_kind p_kind p_rights p_in_mask p_depth p_flags p_lease c_rights c_in_mask c_depth c_flags c_lease tgt_holder tgt_untrusted tgt_live tgt_allowed dom_slots now_ms quarantined = true),
    os_whole_access_os_wc_ui_within_p_typed 1 c_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = true /\
    (c_in_mask > 0 -> os_whole_access_os_wc_ui_within_p_typed 2 c_in_mask ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = true) :=
  OsWholeSystemSafety.W4d_ui_derive_preserves_ceiling

theorem Obl_W4e_dev_derive_preserves_ceiling :
    forall (cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep
    cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined p_kind c_kind p_ops c_ops p_off p_len c_off
    c_len p_irqs c_irqs p_flags c_flags p_depth c_depth c_lease target_untrusted dom_slots cls ceil_kinds
    ceil_class ceil_ops ceil_off ceil_len ceil_irqs : Int)
    (h_cap_active : inFix61 cap_active) (h_anc_alive : inFix61 anc_alive) (h_cap_boot : inFix61 cap_boot)
    (h_live_boot : inFix61 live_boot) (h_cap_owner : inFix61 cap_owner) (h_caller_dom : inFix61 caller_dom)
    (h_cap_gen : inFix61 cap_gen) (h_caller_gen : inFix61 caller_gen) (h_cap_dev_ep : inFix61 cap_dev_ep)
    (h_live_dev_ep : inFix61 live_dev_ep) (h_cap_slot_ep : inFix61 cap_slot_ep) (h_live_slot_ep : inFix61
    live_slot_ep) (h_now_ms : inFix61 now_ms) (h_lease_exp : inFix61 lease_exp) (h_dev_quarantined : inFix61
    dev_quarantined) (h_p_kind : inFix61 p_kind) (h_c_kind : inFix61 c_kind) (h_p_ops : inFix61 p_ops)
    (h_c_ops : inFix61 c_ops) (h_p_off : inFix61 p_off) (h_p_len : inFix61 p_len) (h_c_off : inFix61 c_off)
    (h_c_len : inFix61 c_len) (h_p_irqs : inFix61 p_irqs) (h_c_irqs : inFix61 c_irqs) (h_p_flags : inFix61
    p_flags) (h_c_flags : inFix61 c_flags) (h_p_depth : inFix61 p_depth) (h_c_depth : inFix61 c_depth)
    (h_c_lease : inFix61 c_lease) (h_target_untrusted : inFix61 target_untrusted) (h_dom_slots : inFix61
    dom_slots) (h_cls : inFix61 cls) (h_ceil_kinds : inFix61 ceil_kinds) (h_ceil_class : inFix61 ceil_class)
    (h_ceil_ops : inFix61 ceil_ops) (h_ceil_off : inFix61 ceil_off) (h_ceil_len : inFix61 ceil_len)
    (h_ceil_irqs : inFix61 ceil_irqs)
    (hw : os_whole_access_os_wc_dev_within_p_typed p_kind cls p_ops p_off p_len p_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs = true)
    (hd : OsDevAccessExtracted.os_dev_access_os_dev_derive_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined p_kind c_kind p_ops c_ops p_off p_len c_off c_len p_irqs c_irqs p_flags c_flags p_depth c_depth c_lease target_untrusted dom_slots = true),
    os_whole_access_os_wc_dev_within_p_typed c_kind cls c_ops c_off c_len c_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs = true :=
  OsWholeSystemSafety.W4e_dev_derive_preserves_ceiling

theorem Obl_W4f_chain_preserves_ceiling :
    forall (ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls : Int)
    (h_ceil_space : inFix61 ceil_space) (h_ceil_kinds : inFix61 ceil_kinds) (h_ceil_ops : inFix61 ceil_ops)
    (h_ceil_types : inFix61 ceil_types) (h_ceil_sinks : inFix61 ceil_sinks) (h_ceil_meta : inFix61 ceil_meta)
    (h_ceil_max_cls : inFix61 ceil_max_cls)
    (k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow : Int)
    (h_k_ops : inFix61 k_ops) (h_k_sinks : inFix61 k_sinks) (h_k_zones : inFix61 k_zones) (h_k_schemes :
    inFix61 k_schemes) (h_k_tls : inFix61 k_tls) (h_k_meta : inFix61 k_meta) (h_k_pmin : inFix61 k_pmin)
    (h_k_pmax : inFix61 k_pmax) (h_k_conns : inFix61 k_conns) (h_k_redir : inFix61 k_redir) (h_k_req :
    inFix61 k_req) (h_k_resp : inFix61 k_resp) (h_k_flow : inFix61 k_flow)
    (u_kinds u_surf u_in u_cam : Int) (h_u_kinds : inFix61 u_kinds) (h_u_surf : inFix61 u_surf)
    (h_u_in : inFix61 u_in) (h_u_cam : inFix61 u_cam)
    (d_kinds d_class d_ops d_off d_len d_irqs : Int) (h_d_kinds : inFix61 d_kinds) (h_d_class : inFix61 d_class)
    (h_d_ops : inFix61 d_ops) (h_d_off : inFix61 d_off) (h_d_len : inFix61 d_len) (h_d_irqs : inFix61 d_irqs),
    (forall (l : List FsProj) (m0 : FsProj), fsFix m0 -> chainR obFsStep m0 l ->
      os_whole_access_os_wc_fs_within_p_typed m0.kind m0.space m0.ops m0.types m0.sinks m0.meta_mask m0.max_cls ceil_space
        ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls = true ->
      os_whole_access_os_wc_fs_within_p_typed (lastR m0 l).kind (lastR m0 l).space (lastR m0 l).ops (lastR m0 l).types
        (lastR m0 l).sinks (lastR m0 l).meta_mask (lastR m0 l).max_cls ceil_space ceil_kinds ceil_ops ceil_types
        ceil_sinks ceil_meta ceil_max_cls = true) /\
    (forall (l : List NetProj) (m0 : NetProj), netFix m0 -> chainR obNetStep m0 l ->
      os_whole_access_os_wc_net_within_p_typed 0 m0.ops m0.sinks m0.zones m0.schemes m0.tls m0.nmeta m0.pmin m0.pmax m0.conns m0.redir m0.req m0.resp m0.flow k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow = true ->
      os_whole_access_os_wc_net_within_p_typed 0 (lastR m0 l).ops (lastR m0 l).sinks (lastR m0 l).zones (lastR m0 l).schemes (lastR m0 l).tls (lastR m0 l).nmeta (lastR m0 l).pmin (lastR m0 l).pmax (lastR m0 l).conns (lastR m0 l).redir (lastR m0 l).req (lastR m0 l).resp (lastR m0 l).flow
        k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow = true) /\
    (forall (l : List UiProj) (m0 : UiProj), uiFix m0 -> chainR obUiStep m0 l ->
      os_whole_access_os_wc_ui_within_p_typed 1 m0.rights u_kinds u_surf u_in u_cam = true ->
      os_whole_access_os_wc_ui_within_p_typed 2 m0.in_mask u_kinds u_surf u_in u_cam = true ->
      os_whole_access_os_wc_ui_within_p_typed 1 (lastR m0 l).rights u_kinds u_surf u_in u_cam = true /\
      os_whole_access_os_wc_ui_within_p_typed 2 (lastR m0 l).in_mask u_kinds u_surf u_in u_cam = true) /\
    (forall (l : List DevProj) (m0 : DevProj), devFix m0 -> chainR obDevStep m0 l ->
      os_whole_access_os_wc_dev_within_p_typed m0.kind m0.cls m0.ops m0.off m0.len m0.irqs d_kinds d_class d_ops d_off d_len
        d_irqs = true ->
      os_whole_access_os_wc_dev_within_p_typed (lastR m0 l).kind (lastR m0 l).cls (lastR m0 l).ops (lastR m0 l).off
        (lastR m0 l).len (lastR m0 l).irqs d_kinds d_class d_ops d_off d_len d_irqs = true) := by
  intro ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls h_ceil_space h_ceil_kinds h_ceil_ops h_ceil_types h_ceil_sinks h_ceil_meta h_ceil_max_cls k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow h_k_ops h_k_sinks h_k_zones h_k_schemes h_k_tls h_k_meta h_k_pmin h_k_pmax h_k_conns h_k_redir h_k_req h_k_resp h_k_flow u_kinds u_surf u_in u_cam h_u_kinds h_u_surf h_u_in h_u_cam d_kinds d_class d_ops d_off d_len d_irqs h_d_kinds h_d_class h_d_ops h_d_off h_d_len h_d_irqs
  have s := OsWholeSystemSafety.W4f_chain_preserves_ceiling ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls h_ceil_space h_ceil_kinds h_ceil_ops h_ceil_types h_ceil_sinks h_ceil_meta h_ceil_max_cls k_ops k_sinks k_zones k_schemes k_tls k_meta k_pmin k_pmax k_conns k_redir k_req k_resp k_flow h_k_ops h_k_sinks h_k_zones h_k_schemes h_k_tls h_k_meta h_k_pmin h_k_pmax h_k_conns h_k_redir h_k_req h_k_resp h_k_flow u_kinds u_surf u_in u_cam h_u_kinds h_u_surf h_u_in h_u_cam d_kinds d_class d_ops d_off d_len d_irqs h_d_kinds h_d_class h_d_ops h_d_off h_d_len h_d_irqs
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  . intro l m0 hf hc hw
    rw [<- link_last l m0]
    exact s.1 l m0 hf ((link_chain _ _ link_fs_step l m0).mpr hc) hw
  . intro l m0 hf hc hw
    rw [<- link_last l m0]
    exact s.2.1 l m0 hf ((link_chain _ _ link_net_step l m0).mpr hc) hw
  . intro l m0 hf hc hw1 hw2
    rw [<- link_last l m0]
    exact s.2.2.1 l m0 hf ((link_chain _ _ link_ui_step l m0).mpr hc) hw1 hw2
  . intro l m0 hf hc hw
    rw [<- link_last l m0]
    exact s.2.2.2 l m0 hf ((link_chain _ _ link_dev_step l m0).mpr hc) hw

theorem Obl_W5c_bridges :
    OsWholeSystemExtracted.os_access_os_acc_valid_id_p_typed = OsAccessExtracted.os_acc_valid_id_p_typed /\
    OsWholeSystemExtracted.os_access_os_acc_valid_masks_p_typed = OsAccessExtracted.os_acc_valid_masks_p_typed /\
    OsWholeSystemExtracted.os_access_os_acc_lease_ok_typed = OsAccessExtracted.os_acc_lease_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_lifecycle_ok_typed = OsAccessExtracted.os_acc_lifecycle_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_hwm_next_typed = OsAccessExtracted.os_acc_hwm_next_typed /\
    OsWholeSystemExtracted.os_access_os_acc_sink_gate_ok_typed = OsAccessExtracted.os_acc_sink_gate_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_egress_allowed_core_typed = OsAccessExtracted.os_acc_egress_allowed_core_typed /\
    OsWholeSystemExtracted.os_access_os_acc_obj_common_ok_typed = OsAccessExtracted.os_acc_obj_common_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_obj_target_ok_typed = OsAccessExtracted.os_acc_obj_target_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_visible_mode_ok_typed = OsAccessExtracted.os_acc_visible_mode_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_entry_visible_core_typed = OsAccessExtracted.os_acc_entry_visible_core_typed /\
    OsWholeSystemExtracted.os_access_os_acc_flow_obj_ok_typed = OsAccessExtracted.os_acc_flow_obj_ok_typed /\
    OsWholeSystemExtracted.os_access_os_acc_flow_allowed_core_typed = OsAccessExtracted.os_acc_flow_allowed_core_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_valid_id_p_typed = OsNetAccessExtracted.os_net_access_os_net_valid_id_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_valid_ts_p_typed = OsNetAccessExtracted.os_net_access_os_net_valid_ts_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_mask_p_typed = OsNetAccessExtracted.os_net_access_os_net_mask_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_lease_ok_typed = OsNetAccessExtracted.os_net_access_os_net_lease_ok_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_prov_ok_typed = OsNetAccessExtracted.os_net_access_os_net_prov_ok_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_ops_shape_p_typed = OsNetAccessExtracted.os_net_access_os_net_ops_shape_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_sinks_shape_p_typed = OsNetAccessExtracted.os_net_access_os_net_sinks_shape_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_cap_scheme_tls_p_typed = OsNetAccessExtracted.os_net_access_os_net_cap_scheme_tls_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_cap_live_nq_p_typed = OsNetAccessExtracted.os_net_access_os_net_cap_live_nq_p_typed /\
    OsWholeSystemExtracted.os_net_access_os_net_flow_pair_ok_typed = OsNetAccessExtracted.os_net_access_os_net_flow_pair_ok_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_flag_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_flag_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_in_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_in_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_valid_id_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_valid_id_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_valid_ts_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_valid_ts_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_lease_ok_typed = OsUiAccessExtracted.os_ui_access_os_ui_lease_ok_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_lifecycle_ok_typed = OsUiAccessExtracted.os_ui_access_os_ui_lifecycle_ok_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_layer_table_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_layer_table_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_layer_allowed_core_typed = OsUiAccessExtracted.os_ui_access_os_ui_layer_allowed_core_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_commit_allowed_core_typed = OsUiAccessExtracted.os_ui_access_os_ui_commit_allowed_core_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_complete_domain_p_typed = OsUiAccessExtracted.os_ui_access_os_ui_complete_domain_p_typed /\
    OsWholeSystemExtracted.os_ui_access_os_ui_consent_complete_ok_core_typed = OsUiAccessExtracted.os_ui_access_os_ui_consent_complete_ok_core_typed /\
    OsWholeSystemExtracted.os_dev_access_id_p_typed = OsDevAccessExtracted.os_dev_access_id_p_typed /\
    OsWholeSystemExtracted.os_dev_access_nat_p_typed = OsDevAccessExtracted.os_dev_access_nat_p_typed /\
    OsWholeSystemExtracted.os_dev_access_bit_p_typed = OsDevAccessExtracted.os_dev_access_bit_p_typed /\
    OsWholeSystemExtracted.os_dev_access_in_p_typed = OsDevAccessExtracted.os_dev_access_in_p_typed /\
    OsWholeSystemExtracted.os_dev_access_pow2_p_typed = OsDevAccessExtracted.os_dev_access_pow2_p_typed /\
    OsWholeSystemExtracted.os_dev_access_page_p_typed = OsDevAccessExtracted.os_dev_access_page_p_typed /\
    OsWholeSystemExtracted.os_dev_access_lease_ok_typed = OsDevAccessExtracted.os_dev_access_lease_ok_typed /\
    OsWholeSystemExtracted.os_dev_access_os_dev_lifecycle_ok_typed = OsDevAccessExtracted.os_dev_access_os_dev_lifecycle_ok_typed /\
    OsWholeSystemExtracted.os_dev_access_dma_frame_ok_typed = OsDevAccessExtracted.os_dev_access_dma_frame_ok_typed /\
    OsWholeSystemExtracted.os_dev_access_os_dev_dma_map_allowed_core_typed = OsDevAccessExtracted.os_dev_access_os_dev_dma_map_allowed_core_typed /\
    OsWholeSystemExtracted.os_dev_access_flash_geom_ok_typed = OsDevAccessExtracted.os_dev_access_flash_geom_ok_typed /\
    OsWholeSystemExtracted.os_dev_access_os_flash_op_ok_typed = OsDevAccessExtracted.os_dev_access_os_flash_op_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_valid_id_p_typed = OsBootAccessExtracted.os_boot_access_os_ba_valid_id_p_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_valid_ctr_p_typed = OsBootAccessExtracted.os_boot_access_os_ba_valid_ctr_p_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_tier_bit_typed = OsBootAccessExtracted.os_boot_access_os_ba_tier_bit_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_release_admit_core_typed = OsBootAccessExtracted.os_boot_access_os_ba_release_admit_core_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_update_admit_core_typed = OsBootAccessExtracted.os_boot_access_os_ba_update_admit_core_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_tier_in_mask_typed = OsBootAccessExtracted.os_boot_access_os_ba_tier_in_mask_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_arch_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_arch_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_image_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_image_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_launch_dom_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_launch_dom_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_launch_sem_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_launch_sem_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_launch_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_launch_ok_typed /\
    OsWholeSystemExtracted.os_boot_access_os_ba_ks_use_ok_typed = OsBootAccessExtracted.os_boot_access_os_ba_ks_use_ok_typed :=
  OsWholeSystemSafety.W5c_bridges

theorem Obl_W5a_composed_implies_constituents :
    (forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int), inFix61 path -> inFix61 r_active -> inFix61 obj_erased -> inFix61 r_anc_alive -> inFix61 r_boot -> inFix61 live_boot -> inFix61 r_owner -> inFix61 caller_dom -> inFix61 r_gen -> inFix61 caller_gen -> inFix61 r_obj_ep -> inFix61 live_obj_ep -> inFix61 r_slot_ep -> inFix61 live_r_slot_ep -> inFix61 r_space -> inFix61 target_space -> inFix61 r_obj_id -> inFix61 target_obj_id -> inFix61 r_grantor -> inFix61 r_pol_ep -> inFix61 obj_pol_ep -> inFix61 r_ops -> inFix61 r_types -> inFix61 r_sinks -> inFix61 r_flags -> inFix61 r_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 r_lease -> inFix61 obj_foreign -> inFix61 cur_hwm -> inFix61 cur_fhwm -> inFix61 cur_sinks -> inFix61 e_active -> inFix61 e_anc_alive -> inFix61 e_boot -> inFix61 e_owner -> inFix61 e_gen -> inFix61 e_obj_ep -> inFix61 live_e_obj_ep -> inFix61 e_slot_ep -> inFix61 live_e_slot_ep -> inFix61 e_sinks -> inFix61 e_lease ->
      os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = true ->
      OsAccessExtracted.os_acc_entry_visible_core_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops 1 r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease = true /\
      OsAccessExtracted.os_acc_egress_allowed_core_typed e_active e_anc_alive e_boot live_boot e_owner caller_dom e_gen caller_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks (aFxAndInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 15) (aFxAndInt (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 4) 15) (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 8) (os_whole_access_os_wc_path_sink_typed path) now_ms e_lease = true /\
      (((os_whole_access_os_wc_path_sink_typed path) = 8 \/ (os_whole_access_os_wc_path_sink_typed path) = 16) ->
        OsNetAccessExtracted.os_net_access_os_net_prov_ok_typed (aFxAndInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 15) (aFxAndInt (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 4) 15)
          (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 8) (os_whole_access_os_wc_path_sink_typed path) = true)) /\
    (forall (r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease : Int), inFix61 r_active -> inFix61 obj_erased -> inFix61 r_anc_alive -> inFix61 r_boot -> inFix61 live_boot -> inFix61 r_owner -> inFix61 caller_dom -> inFix61 r_gen -> inFix61 caller_gen -> inFix61 r_obj_ep -> inFix61 live_obj_ep -> inFix61 r_slot_ep -> inFix61 live_r_slot_ep -> inFix61 r_space -> inFix61 target_space -> inFix61 r_obj_id -> inFix61 target_obj_id -> inFix61 r_grantor -> inFix61 r_pol_ep -> inFix61 obj_pol_ep -> inFix61 r_ops -> inFix61 r_types -> inFix61 r_sinks -> inFix61 r_flags -> inFix61 r_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 r_lease -> inFix61 obj_foreign -> inFix61 cur_hwm -> inFix61 cur_fhwm -> inFix61 cur_sinks -> inFix61 s_active -> inFix61 s_tgt_dead -> inFix61 s_anc_alive -> inFix61 s_boot -> inFix61 live_ui_boot -> inFix61 s_owner -> inFix61 s_gen -> inFix61 s_tgt_ep -> inFix61 live_s_tgt_ep -> inFix61 s_slot_ep -> inFix61 live_s_slot_ep -> inFix61 s_cap_kind -> inFix61 s_rights -> inFix61 kind -> inFix61 layer -> inFix61 holder -> inFix61 frame_seq -> inFix61 last_seq -> inFix61 frame_bytes -> inFix61 max_frame_bytes -> inFix61 s_sinks -> inFix61 quarantined -> inFix61 s_lease ->
      os_whole_access_os_wc_render_ok_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease = true ->
      OsAccessExtracted.os_acc_entry_visible_core_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops 1 r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease = true /\
      os_ui_access_os_ui_commit_allowed_core_typed s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner caller_dom s_gen caller_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks (aFxAndInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 15) (aFxAndInt (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 4) 15) (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 8) quarantined now_ms s_lease = true) /\
    (forall (caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined : Int), inFix61 caller_dom -> inFix61 owner_dom -> inFix61 req_dom -> inFix61 kind -> inFix61 state -> inFix61 decision -> inFix61 req_live -> inFix61 req_gen -> inFix61 live_req_gen -> inFix61 req_boot -> inFix61 live_boot -> inFix61 owner_gen -> inFix61 live_owner_gen -> inFix61 req_win_live -> inFix61 obj_id -> inFix61 bound_match -> inFix61 eligible -> inFix61 now_ms -> inFix61 deadline_ms -> inFix61 confirm_ms -> inFix61 owner_limit_ms -> inFix61 page_visible -> inFix61 framed_ro -> inFix61 quarantined ->
      os_whole_access_os_wc_consent_mint_ok_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined = true ->
      os_ui_access_os_ui_consent_complete_ok_core_typed caller_dom owner_dom req_dom kind state decision req_live req_gen live_req_gen req_boot live_boot owner_gen live_owner_gen req_win_live obj_id bound_match eligible now_ms deadline_ms confirm_ms owner_limit_ms page_visible framed_ro quarantined = 1) /\
    (forall (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id oc_minted_slot : Int), inFix61 cap_active -> inFix61 obj_erased -> inFix61 anc_alive -> inFix61 cap_boot -> inFix61 live_boot -> inFix61 cap_owner -> inFix61 caller_dom -> inFix61 cap_gen -> inFix61 caller_gen -> inFix61 cap_obj_ep -> inFix61 live_obj_ep -> inFix61 cap_slot_ep -> inFix61 live_slot_ep -> inFix61 cap_space -> inFix61 target_space -> inFix61 cap_obj_id -> inFix61 target_obj_id -> inFix61 cap_grantor -> inFix61 cap_pol_ep -> inFix61 obj_pol_ep -> inFix61 cap_ops -> inFix61 cap_sinks -> inFix61 cap_types -> inFix61 cap_flags -> inFix61 cap_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_foreign -> inFix61 dom_hwm -> inFix61 dom_fhwm -> inFix61 dom_sinks_ceil -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 lease_exp -> inFix61 fs_cap_kind -> inFix61 cid_pinned -> inFix61 req_scheme -> inFix61 obj_size -> inFix61 max_req_bytes -> inFix61 flow_method -> inFix61 path_match -> inFix61 max_redirects -> inFix61 live_ui_boot -> inFix61 cap_slot_id -> inFix61 tk_state -> inFix61 tk_boot -> inFix61 tk_req_dom -> inFix61 tk_req_gen -> inFix61 tk_owner_dom -> inFix61 tk_child_ref -> inFix61 oc_space -> inFix61 oc_obj_id -> inFix61 oc_minted_slot ->
      os_whole_access_os_wc_consent_export_ok_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id oc_minted_slot = true ->
      OsAccessExtracted.os_acc_flow_allowed_core_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok 16 now_ms lease_exp = true /\
      os_net_access_os_net_flow_pair_ok_typed fs_cap_kind cap_flags cid_pinned 16 16 req_scheme obj_size max_req_bytes
        flow_method path_match max_redirects = true) /\
    (forall (subs caller_dom caller_gen live_boot launch_boot launch_gen fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep : Int), inFix61 subs -> inFix61 caller_dom -> inFix61 caller_gen -> inFix61 live_boot -> inFix61 launch_boot -> inFix61 launch_gen -> inFix61 fs_boot -> inFix61 fs_owner -> inFix61 fs_gen -> inFix61 fs_ep -> inFix61 fs_slot_ep -> inFix61 live_fs_boot -> inFix61 live_fs_ep -> inFix61 live_fs_slot_ep -> inFix61 net_boot -> inFix61 net_owner -> inFix61 net_gen -> inFix61 net_ep -> inFix61 net_slot_ep -> inFix61 live_net_boot -> inFix61 live_net_ep -> inFix61 live_net_slot_ep -> inFix61 ui_boot -> inFix61 ui_owner -> inFix61 ui_gen -> inFix61 ui_ep -> inFix61 ui_slot_ep -> inFix61 live_ui_boot -> inFix61 live_ui_ep -> inFix61 live_ui_slot_ep -> inFix61 dev_boot -> inFix61 dev_owner -> inFix61 dev_gen -> inFix61 dev_ep -> inFix61 dev_slot_ep -> inFix61 live_dev_boot -> inFix61 live_dev_ep -> inFix61 live_dev_slot_ep ->
      os_whole_access_os_wc_coherent_p_typed subs caller_dom caller_gen live_boot launch_boot launch_gen fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep = true ->
      (aFxAndInt subs 1 = 1 -> OsAccessExtracted.os_acc_lifecycle_ok_typed 1 0 1 fs_boot live_fs_boot fs_owner caller_dom fs_gen caller_gen fs_ep live_fs_ep fs_slot_ep live_fs_slot_ep = true) /\
      (aFxAndInt subs 2 = 2 -> os_net_access_os_net_cap_live_nq_p_typed 1 1 net_boot live_net_boot net_owner caller_dom net_gen caller_gen net_ep live_net_ep net_slot_ep live_net_slot_ep 0 0 = true) /\
      (aFxAndInt subs 4 = 4 -> os_ui_access_os_ui_lifecycle_ok_typed 1 0 1 ui_boot live_ui_boot ui_owner caller_dom ui_gen caller_gen ui_ep live_ui_ep ui_slot_ep live_ui_slot_ep = true) /\
      (aFxAndInt subs 8 = 8 -> os_dev_access_os_dev_lifecycle_ok_typed 1 1 dev_boot live_dev_boot dev_owner caller_dom dev_gen caller_gen dev_ep live_dev_ep dev_slot_ep live_dev_slot_ep 0 0 0 = true)) /\
    (forall (held caller_dom n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema : Int), inFix61 held -> inFix61 caller_dom -> inFix61 n_valid -> inFix61 thr -> inFix61 rotating -> inFix61 n_cur -> inFix61 thr_cur -> inFix61 rel_kind -> inFix61 want_kind -> inFix61 rel_epoch -> inFix61 eff_epoch -> inFix61 rel_svn -> inFix61 floor -> inFix61 max_svn -> inFix61 rel_class -> inFix61 dev_class -> inFix61 rel_tier -> inFix61 dev_tier -> inFix61 rel_min_s1 -> inFix61 s1_ver -> inFix61 rel_seq -> inFix61 run_seq -> inFix61 run_svn -> inFix61 rel_schema -> inFix61 run_schema ->
      os_whole_access_os_wc_policy_update_ok_typed held caller_dom n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema = true ->
      os_boot_access_os_ba_update_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema = true) /\
    (forall (held key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence : Int), inFix61 held -> inFix61 key_class -> inFix61 lock_state -> inFix61 afu -> inFix61 auth_ok -> inFix61 caller_dom -> inFix61 key_owner -> inFix61 cap_active -> inFix61 anc_alive -> inFix61 cap_boot -> inFix61 live_boot -> inFix61 cap_owner -> inFix61 cap_gen -> inFix61 caller_gen -> inFix61 cap_slot_ep -> inFix61 live_slot_ep -> inFix61 cap_classes -> inFix61 cap_ops -> inFix61 req_op -> inFix61 presence ->
      os_whole_access_os_wc_ks_priv_ok_typed held key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence = true ->
      os_boot_access_os_ba_ks_use_ok_typed key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence = true) /\
    (forall (held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok : Int), inFix61 held -> inFix61 cap_active -> inFix61 anc_alive -> inFix61 cap_boot -> inFix61 live_boot -> inFix61 cap_owner -> inFix61 caller_dom -> inFix61 cap_gen -> inFix61 caller_gen -> inFix61 cap_dev_ep -> inFix61 live_dev_ep -> inFix61 cap_slot_ep -> inFix61 live_slot_ep -> inFix61 now_ms -> inFix61 lease_exp -> inFix61 dev_quarantined -> inFix61 cap_kind -> inFix61 cap_ops -> inFix61 cap_flags -> inFix61 iova_lo -> inFix61 iova_hi -> inFix61 iova -> inFix61 len -> inFix61 perm -> inFix61 frame_kind -> inFix61 frame_owner -> inFix61 frame_holder -> inFix61 owner_hwm -> inFix61 owner_sinks -> inFix61 owner_frozen -> inFix61 iommu_ok ->
      os_whole_access_os_wc_dma_map_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = true ->
      os_dev_access_os_dev_dma_map_allowed_core_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_flags iova_lo iova_hi iova len perm frame_kind frame_owner frame_holder owner_hwm owner_sinks owner_frozen iommu_ok = true) /\
    (forall (held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only : Int), inFix61 held -> inFix61 cap_active -> inFix61 anc_alive -> inFix61 cap_boot -> inFix61 live_boot -> inFix61 cap_owner -> inFix61 caller_dom -> inFix61 cap_gen -> inFix61 caller_gen -> inFix61 cap_dev_ep -> inFix61 live_dev_ep -> inFix61 cap_slot_ep -> inFix61 live_slot_ep -> inFix61 now_ms -> inFix61 lease_exp -> inFix61 dev_quarantined -> inFix61 cap_kind -> inFix61 cap_ops -> inFix61 cap_dev_id -> inFix61 part_dev_id -> inFix61 part_dom -> inFix61 op -> inFix61 off -> inFix61 len -> inFix61 erase_blk -> inFix61 prog_unit -> inFix61 ppage -> inFix61 part_size -> inFix61 part_off -> inFix61 wp_lo -> inFix61 wp_hi -> inFix61 blank_cert -> inFix61 reprog_ok -> inFix61 erase_no_rev -> inFix61 in_erase -> inFix61 power_fail -> inFix61 read_only ->
      os_whole_access_os_wc_flash_write_ok_typed held cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined cap_kind cap_ops cap_dev_id part_dev_id part_dom op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail read_only = true ->
      os_dev_access_os_dev_lifecycle_ok_typed cap_active anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_dev_ep live_dev_ep cap_slot_ep live_slot_ep now_ms lease_exp dev_quarantined = true /\
      os_dev_access_os_flash_op_ok_typed op off len erase_blk prog_unit ppage part_size part_off wp_lo wp_hi blank_cert reprog_ok erase_no_rev in_erase power_fail dev_quarantined read_only = true) /\
    (forall (digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class install_classes live_boot prev_gen new_gen : Int), inFix61 digest_ok -> inFix61 cid_ok -> inFix61 signer_ok -> inFix61 reg_state -> inFix61 app_svn -> inFix61 app_floor -> inFix61 min_os_svn -> inFix61 os_svn -> inFix61 arch_bit -> inFix61 entry_mask -> inFix61 iso -> inFix61 sip_verified -> inFix61 quarantined -> inFix61 scope -> inFix61 lock_state -> inFix61 tier_code -> inFix61 tier_mask -> inFix61 trust_class -> inFix61 install_classes -> inFix61 live_boot -> inFix61 prev_gen -> inFix61 new_gen ->
      os_whole_access_os_wc_launch_record_ok_typed digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class install_classes live_boot prev_gen new_gen = true ->
      os_boot_access_os_ba_launch_ok_typed digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class install_classes = true) :=
  OsWholeSystemSafety.W5a_composed_implies_constituents

theorem Obl_W5b_transfer_scalar_equiv :
    forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep
    live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep
    obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok
    now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep
    live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int)
    (h_path : inFix61 path) (h_r_active : inFix61 r_active) (h_obj_erased : inFix61 obj_erased)
    (h_r_anc_alive : inFix61 r_anc_alive) (h_r_boot : inFix61 r_boot) (h_live_boot : inFix61 live_boot)
    (h_r_owner : inFix61 r_owner) (h_caller_dom : inFix61 caller_dom) (h_r_gen : inFix61 r_gen) (h_caller_gen
    : inFix61 caller_gen) (h_r_obj_ep : inFix61 r_obj_ep) (h_live_obj_ep : inFix61 live_obj_ep) (h_r_slot_ep
    : inFix61 r_slot_ep) (h_live_r_slot_ep : inFix61 live_r_slot_ep) (h_r_space : inFix61 r_space)
    (h_target_space : inFix61 target_space) (h_r_obj_id : inFix61 r_obj_id) (h_target_obj_id : inFix61
    target_obj_id) (h_r_grantor : inFix61 r_grantor) (h_r_pol_ep : inFix61 r_pol_ep) (h_obj_pol_ep : inFix61
    obj_pol_ep) (h_r_ops : inFix61 r_ops) (h_r_types : inFix61 r_types) (h_r_sinks : inFix61 r_sinks)
    (h_r_flags : inFix61 r_flags) (h_r_max_cls : inFix61 r_max_cls) (h_conf_cls : inFix61 conf_cls) (h_sealed
    : inFix61 sealed) (h_obj_owner : inFix61 obj_owner) (h_obj_type : inFix61 obj_type) (h_obj_sinks :
    inFix61 obj_sinks) (h_scope_ok : inFix61 scope_ok) (h_now_ms : inFix61 now_ms) (h_r_lease : inFix61
    r_lease) (h_obj_foreign : inFix61 obj_foreign) (h_cur_hwm : inFix61 cur_hwm) (h_cur_fhwm : inFix61
    cur_fhwm) (h_cur_sinks : inFix61 cur_sinks) (h_e_active : inFix61 e_active) (h_e_anc_alive : inFix61
    e_anc_alive) (h_e_boot : inFix61 e_boot) (h_e_owner : inFix61 e_owner) (h_e_gen : inFix61 e_gen)
    (h_e_obj_ep : inFix61 e_obj_ep) (h_live_e_obj_ep : inFix61 live_e_obj_ep) (h_e_slot_ep : inFix61
    e_slot_ep) (h_live_e_slot_ep : inFix61 live_e_slot_ep) (h_e_sinks : inFix61 e_sinks) (h_e_lease : inFix61
    e_lease),
    os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease =
    (decide (2 <= path) && decide (path <= 5) && decide (0 <= conf_cls) && decide (conf_cls <= 3) &&
      decide (0 <= r_sinks) && decide (r_sinks <= 63) && decide (0 <= obj_sinks) && decide (obj_sinks <= 63) &&
      OsAccessExtracted.os_acc_entry_visible_core_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops 1 r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease &&
      decide (0 <= (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner)) && decide ((post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) < 16384) &&
      OsAccessExtracted.os_acc_egress_allowed_core_typed e_active e_anc_alive e_boot live_boot e_owner caller_dom e_gen caller_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks (aFxAndInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 15) (aFxAndInt (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 4) 15) (aFxShrInt (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) 8) (os_whole_access_os_wc_path_sink_typed path) now_ms e_lease) :=
  OsWholeSystemSafety.W5b_transfer_scalar_equiv

theorem Obl_W6a_deny_by_default :
    (forall (path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease : Int), inFix61 path -> inFix61 r_active -> inFix61 obj_erased -> inFix61 r_anc_alive -> inFix61 r_boot -> inFix61 live_boot -> inFix61 r_owner -> inFix61 caller_dom -> inFix61 r_gen -> inFix61 caller_gen -> inFix61 r_obj_ep -> inFix61 live_obj_ep -> inFix61 r_slot_ep -> inFix61 live_r_slot_ep -> inFix61 r_space -> inFix61 target_space -> inFix61 r_obj_id -> inFix61 target_obj_id -> inFix61 r_grantor -> inFix61 r_pol_ep -> inFix61 obj_pol_ep -> inFix61 r_ops -> inFix61 r_types -> inFix61 r_sinks -> inFix61 r_flags -> inFix61 r_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 r_lease -> inFix61 obj_foreign -> inFix61 cur_hwm -> inFix61 cur_fhwm -> inFix61 cur_sinks -> inFix61 e_active -> inFix61 e_anc_alive -> inFix61 e_boot -> inFix61 e_owner -> inFix61 e_gen -> inFix61 e_obj_ep -> inFix61 live_e_obj_ep -> inFix61 e_slot_ep -> inFix61 live_e_slot_ep -> inFix61 e_sinks -> inFix61 e_lease ->
      (path < 2 \/ path > 5 \/ conf_cls < 0 \/ conf_cls > 3 \/ r_sinks < 0 \/ r_sinks > 63 \/ obj_sinks < 0 \/ obj_sinks > 63 \/
        (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) < 0 \/ (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) >= 16384) ->
      os_whole_access_os_wc_flow_transfer_ok_typed path r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks e_active e_anc_alive e_boot e_owner e_gen e_obj_ep live_e_obj_ep e_slot_ep live_e_slot_ep e_sinks e_lease = false) /\
    (forall (r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease : Int), inFix61 r_active -> inFix61 obj_erased -> inFix61 r_anc_alive -> inFix61 r_boot -> inFix61 live_boot -> inFix61 r_owner -> inFix61 caller_dom -> inFix61 r_gen -> inFix61 caller_gen -> inFix61 r_obj_ep -> inFix61 live_obj_ep -> inFix61 r_slot_ep -> inFix61 live_r_slot_ep -> inFix61 r_space -> inFix61 target_space -> inFix61 r_obj_id -> inFix61 target_obj_id -> inFix61 r_grantor -> inFix61 r_pol_ep -> inFix61 obj_pol_ep -> inFix61 r_ops -> inFix61 r_types -> inFix61 r_sinks -> inFix61 r_flags -> inFix61 r_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 r_lease -> inFix61 obj_foreign -> inFix61 cur_hwm -> inFix61 cur_fhwm -> inFix61 cur_sinks -> inFix61 s_active -> inFix61 s_tgt_dead -> inFix61 s_anc_alive -> inFix61 s_boot -> inFix61 live_ui_boot -> inFix61 s_owner -> inFix61 s_gen -> inFix61 s_tgt_ep -> inFix61 live_s_tgt_ep -> inFix61 s_slot_ep -> inFix61 live_s_slot_ep -> inFix61 s_cap_kind -> inFix61 s_rights -> inFix61 kind -> inFix61 layer -> inFix61 holder -> inFix61 frame_seq -> inFix61 last_seq -> inFix61 frame_bytes -> inFix61 max_frame_bytes -> inFix61 s_sinks -> inFix61 quarantined -> inFix61 s_lease ->
      (conf_cls < 0 \/ conf_cls > 3 \/ r_sinks < 0 \/ r_sinks > 63 \/ obj_sinks < 0 \/ obj_sinks > 63 \/
        (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) < 0 \/ (post cur_hwm cur_fhwm cur_sinks conf_cls obj_foreign obj_sinks r_sinks caller_dom obj_owner) >= 16384) ->
      os_whole_access_os_wc_render_ok_typed r_active obj_erased r_anc_alive r_boot live_boot r_owner caller_dom r_gen caller_gen r_obj_ep live_obj_ep r_slot_ep live_r_slot_ep r_space target_space r_obj_id target_obj_id r_grantor r_pol_ep obj_pol_ep r_ops r_types r_sinks r_flags r_max_cls conf_cls sealed obj_owner obj_type obj_sinks scope_ok now_ms r_lease obj_foreign cur_hwm cur_fhwm cur_sinks s_active s_tgt_dead s_anc_alive s_boot live_ui_boot s_owner s_gen s_tgt_ep live_s_tgt_ep s_slot_ep live_s_slot_ep s_cap_kind s_rights kind layer holder frame_seq last_seq frame_bytes max_frame_bytes s_sinks quarantined s_lease = false) /\
    (forall (cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id oc_minted_slot : Int), inFix61 cap_active -> inFix61 obj_erased -> inFix61 anc_alive -> inFix61 cap_boot -> inFix61 live_boot -> inFix61 cap_owner -> inFix61 caller_dom -> inFix61 cap_gen -> inFix61 caller_gen -> inFix61 cap_obj_ep -> inFix61 live_obj_ep -> inFix61 cap_slot_ep -> inFix61 live_slot_ep -> inFix61 cap_space -> inFix61 target_space -> inFix61 cap_obj_id -> inFix61 target_obj_id -> inFix61 cap_grantor -> inFix61 cap_pol_ep -> inFix61 obj_pol_ep -> inFix61 cap_ops -> inFix61 cap_sinks -> inFix61 cap_types -> inFix61 cap_flags -> inFix61 cap_max_cls -> inFix61 conf_cls -> inFix61 sealed -> inFix61 obj_foreign -> inFix61 dom_hwm -> inFix61 dom_fhwm -> inFix61 dom_sinks_ceil -> inFix61 obj_owner -> inFix61 obj_type -> inFix61 obj_sinks -> inFix61 scope_ok -> inFix61 now_ms -> inFix61 lease_exp -> inFix61 fs_cap_kind -> inFix61 cid_pinned -> inFix61 req_scheme -> inFix61 obj_size -> inFix61 max_req_bytes -> inFix61 flow_method -> inFix61 path_match -> inFix61 max_redirects -> inFix61 live_ui_boot -> inFix61 cap_slot_id -> inFix61 tk_state -> inFix61 tk_boot -> inFix61 tk_req_dom -> inFix61 tk_req_gen -> inFix61 tk_owner_dom -> inFix61 tk_child_ref -> inFix61 oc_space -> inFix61 oc_obj_id -> inFix61 oc_minted_slot ->
      (tk_state < 0 \/ tk_state > 2 \/ Not (vid live_ui_boot) \/ Not (vid cap_slot_id) \/ Not (vid tk_boot) \/ Not (vid tk_req_dom) \/ Not (vid tk_req_gen) \/ Not (vid tk_owner_dom) \/ Not (vid tk_child_ref) \/ Not (vid oc_space) \/ Not (vid oc_obj_id) \/ Not (vid oc_minted_slot)) ->
      os_whole_access_os_wc_consent_export_ok_typed cap_active obj_erased anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen cap_obj_ep live_obj_ep cap_slot_ep live_slot_ep cap_space target_space cap_obj_id target_obj_id cap_grantor cap_pol_ep obj_pol_ep cap_ops cap_sinks cap_types cap_flags cap_max_cls conf_cls sealed obj_foreign dom_hwm dom_fhwm dom_sinks_ceil obj_owner obj_type obj_sinks scope_ok now_ms lease_exp fs_cap_kind cid_pinned req_scheme obj_size max_req_bytes flow_method path_match max_redirects live_ui_boot cap_slot_id tk_state tk_boot tk_req_dom tk_req_gen tk_owner_dom tk_child_ref oc_space oc_obj_id oc_minted_slot = false) /\
    (forall (op caller_dom held : Int), inFix61 op -> inFix61 caller_dom -> inFix61 held ->
      (op < 1 \/ op > 9 \/ Not (vid caller_dom) \/ held < 0 \/ held > 262143) ->
      os_whole_access_os_wc_held_gate_p_typed op caller_dom held = false) /\
    (forall (subs caller_dom caller_gen live_boot launch_boot launch_gen fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep : Int), inFix61 subs -> inFix61 caller_dom -> inFix61 caller_gen -> inFix61 live_boot -> inFix61 launch_boot -> inFix61 launch_gen -> inFix61 fs_boot -> inFix61 fs_owner -> inFix61 fs_gen -> inFix61 fs_ep -> inFix61 fs_slot_ep -> inFix61 live_fs_boot -> inFix61 live_fs_ep -> inFix61 live_fs_slot_ep -> inFix61 net_boot -> inFix61 net_owner -> inFix61 net_gen -> inFix61 net_ep -> inFix61 net_slot_ep -> inFix61 live_net_boot -> inFix61 live_net_ep -> inFix61 live_net_slot_ep -> inFix61 ui_boot -> inFix61 ui_owner -> inFix61 ui_gen -> inFix61 ui_ep -> inFix61 ui_slot_ep -> inFix61 live_ui_boot -> inFix61 live_ui_ep -> inFix61 live_ui_slot_ep -> inFix61 dev_boot -> inFix61 dev_owner -> inFix61 dev_gen -> inFix61 dev_ep -> inFix61 dev_slot_ep -> inFix61 live_dev_boot -> inFix61 live_dev_ep -> inFix61 live_dev_slot_ep ->
      (subs < 0 \/ subs > 15 \/ (Not (aFxAndInt subs 1 = 1) /\ (Not (fs_boot = 0) \/ Not (fs_owner = 0) \/ Not (fs_gen = 0) \/ Not (fs_ep = 0) \/ Not (fs_slot_ep = 0) \/ Not (vid live_fs_boot) \/ Not (vid live_fs_ep) \/ Not (vid live_fs_slot_ep))) \/
        (Not (aFxAndInt subs 2 = 2) /\ (Not (net_boot = 0) \/ Not (net_owner = 0) \/ Not (net_gen = 0) \/ Not (net_ep = 0) \/ Not (net_slot_ep = 0) \/ Not (vid live_net_boot) \/ Not (vid live_net_ep) \/ Not (vid live_net_slot_ep))) \/
        (Not (aFxAndInt subs 4 = 4) /\ (Not (ui_boot = 0) \/ Not (ui_owner = 0) \/ Not (ui_gen = 0) \/ Not (ui_ep = 0) \/ Not (ui_slot_ep = 0) \/ Not (vid live_ui_boot) \/ Not (vid live_ui_ep) \/ Not (vid live_ui_slot_ep))) \/
        (Not (aFxAndInt subs 8 = 8) /\ (Not (dev_boot = 0) \/ Not (dev_owner = 0) \/ Not (dev_gen = 0) \/ Not (dev_ep = 0) \/ Not (dev_slot_ep = 0) \/ Not (vid live_dev_boot) \/ Not (vid live_dev_ep) \/ Not (vid live_dev_slot_ep)))) ->
      os_whole_access_os_wc_coherent_p_typed subs caller_dom caller_gen live_boot launch_boot launch_gen fs_boot fs_owner fs_gen fs_ep fs_slot_ep live_fs_boot live_fs_ep live_fs_slot_ep net_boot net_owner net_gen net_ep net_slot_ep live_net_boot live_net_ep live_net_slot_ep ui_boot ui_owner ui_gen ui_ep ui_slot_ep live_ui_boot live_ui_ep live_ui_slot_ep dev_boot dev_owner dev_gen dev_ep dev_slot_ep live_dev_boot live_dev_ep live_dev_slot_ep = false) /\
    (forall (boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 : Int), inFix61 boot -> inFix61 gen -> inFix61 fb -> inFix61 fe -> inFix61 fs -> inFix61 nb -> inFix61 ne -> inFix61 ns -> inFix61 ub -> inFix61 ue -> inFix61 us -> inFix61 db -> inFix61 de -> inFix61 ds -> inFix61 boot2 -> inFix61 gen2 -> inFix61 fb2 -> inFix61 fe2 -> inFix61 fs2 -> inFix61 nb2 -> inFix61 ne2 -> inFix61 ns2 -> inFix61 ub2 -> inFix61 ue2 -> inFix61 us2 -> inFix61 db2 -> inFix61 de2 -> inFix61 ds2 ->
      Not (vid boot /\ vid gen /\ vid boot2 /\ vid gen2 /\ vid fb /\ vid fe /\ vid fs /\ vid fb2 /\ vid fe2 /\ vid fs2 /\ vid nb /\ vid ne /\ vid ns /\ vid nb2 /\ vid ne2 /\ vid ns2 /\ vid ub /\ vid ue /\ vid us /\ vid ub2 /\ vid ue2 /\ vid us2 /\ vid db /\ vid de /\ vid ds /\ vid db2 /\ vid de2 /\ vid ds2) ->
      os_whole_access_os_wc_epoch_step_ok_typed boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 = false) /\
    (forall (subs boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 : Int), inFix61 subs -> inFix61 boot -> inFix61 gen -> inFix61 fb -> inFix61 fe -> inFix61 fs -> inFix61 nb -> inFix61 ne -> inFix61 ns -> inFix61 ub -> inFix61 ue -> inFix61 us -> inFix61 db -> inFix61 de -> inFix61 ds -> inFix61 boot2 -> inFix61 gen2 -> inFix61 fb2 -> inFix61 fe2 -> inFix61 fs2 -> inFix61 nb2 -> inFix61 ne2 -> inFix61 ns2 -> inFix61 ub2 -> inFix61 ue2 -> inFix61 us2 -> inFix61 db2 -> inFix61 de2 -> inFix61 ds2 ->
      (subs < 0 \/ subs > 15) -> os_whole_access_os_wc_epoch_revokes_p_typed subs boot gen fb fe fs nb ne ns ub ue us db de ds boot2 gen2 fb2 fe2 fs2 nb2 ne2 ns2 ub2 ue2 us2 db2 de2 ds2 = false) /\
    (forall (cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls : Int), inFix61 cap_kind -> inFix61 cap_space -> inFix61 cap_ops -> inFix61 cap_types -> inFix61 cap_sinks -> inFix61 cap_meta -> inFix61 cap_max_cls -> inFix61 ceil_space -> inFix61 ceil_kinds -> inFix61 ceil_ops -> inFix61 ceil_types -> inFix61 ceil_sinks -> inFix61 ceil_meta -> inFix61 ceil_max_cls ->
      Not (fsRange cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls) -> os_whole_access_os_wc_fs_within_p_typed cap_kind cap_space cap_ops cap_types cap_sinks cap_meta cap_max_cls ceil_space ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls = false) /\
    (forall (cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow : Int), inFix61 cap_kind -> inFix61 ops -> inFix61 sinks -> inFix61 zones -> inFix61 schemes -> inFix61 tls -> inFix61 nmeta -> inFix61 pmin -> inFix61 pmax -> inFix61 conns -> inFix61 redir -> inFix61 req -> inFix61 resp -> inFix61 flow -> inFix61 c_ops -> inFix61 c_sinks -> inFix61 c_zones -> inFix61 c_schemes -> inFix61 c_tls -> inFix61 c_nmeta -> inFix61 c_pmin -> inFix61 c_pmax -> inFix61 c_conns -> inFix61 c_redir -> inFix61 c_req -> inFix61 c_resp -> inFix61 c_flow ->
      Not (netRange cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow) -> os_whole_access_os_wc_net_within_p_typed cap_kind ops sinks zones schemes tls nmeta pmin pmax conns redir req resp flow c_ops c_sinks c_zones c_schemes c_tls c_nmeta c_pmin c_pmax c_conns c_redir c_req c_resp c_flow = false) /\
    (forall (cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights : Int), inFix61 cap_kind -> inFix61 cap_rights -> inFix61 ceil_kinds -> inFix61 ceil_surf_rights -> inFix61 ceil_in_mask -> inFix61 ceil_cam_rights ->
      Not (uiRange cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights) -> os_whole_access_os_wc_ui_within_p_typed cap_kind cap_rights ceil_kinds ceil_surf_rights ceil_in_mask ceil_cam_rights = false) /\
    (forall (cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs : Int), inFix61 cap_kind -> inFix61 cap_class -> inFix61 cap_ops -> inFix61 cap_off -> inFix61 cap_len -> inFix61 cap_irqs -> inFix61 ceil_kinds -> inFix61 ceil_class -> inFix61 ceil_ops -> inFix61 ceil_off -> inFix61 ceil_len -> inFix61 ceil_irqs ->
      Not (devRange cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs) -> os_whole_access_os_wc_dev_within_p_typed cap_kind cap_class cap_ops cap_off cap_len cap_irqs ceil_kinds ceil_class ceil_ops ceil_off ceil_len ceil_irqs = false) /\
    (forall path, inFix61 path -> (path < 1 \/ path > 5) -> os_whole_access_os_wc_path_sink_typed path = 0) /\
    (forall k, inFix61 k -> (k < 0 \/ k > 5) -> os_whole_access_os_wc_kind_bit_typed k = 0) :=
  OsWholeSystemSafety.W6a_deny_by_default

theorem Obl_W6b_positive_witnesses :
    os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0 = true /\
    os_whole_access_os_wc_flow_transfer_ok_typed 2 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0 = true /\
    os_whole_access_os_wc_flow_transfer_ok_typed 5 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0 = true /\
    os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 3 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0 = true /\
    os_whole_access_os_wc_consent_mint_ok_typed 3 3 6 1 3 1 1 1 1 1 1 1 1 1 7 1 1 100 200 50 1000 1 0 0 = true /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 9 = true /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = true /\
    os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1 = true /\
    os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 8 1 1 8 1 1 8 1 1 = true /\
    os_whole_access_os_wc_epoch_revokes_p_typed 0 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 8 1 1 8 1 1 8 1 1 = true /\
    os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 2 1 8 1 1 7 1 1 = true /\
    os_whole_access_os_wc_epoch_revokes_p_typed 0 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 2 1 8 1 1 7 1 1 = true /\
    os_whole_access_os_wc_epoch_revokes_p_typed 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 6 1 7 2 1 7 4 1 7 1 1 = true /\
    os_whole_access_os_wc_launch_record_ok_typed 1 1 1 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 0 1 = true /\
    os_whole_access_os_wc_held_gate_p_typed 4 5 2504 = true /\
    os_whole_access_os_wc_held_gate_p_typed 5 14 0 = true /\
    os_whole_access_os_wc_supervisor_p_typed 2 = true /\
    os_whole_access_os_wc_fs_within_p_typed 0 2 4 32 27 0 1 2 1 4 32 27 0 1 = true /\
    os_whole_access_os_wc_fs_within_p_typed 2 2 1 32 16 0 1 2 4 1 32 16 0 1 = true /\
    os_whole_access_os_wc_ui_within_p_typed 1 13 47 13 31 3 = true /\
    os_whole_access_os_wc_ui_within_p_typed 2 31 47 13 31 3 = true /\
    os_whole_access_os_wc_dev_within_p_typed 3 1 7 268435456 67108864 0 8 1 7 268435456 67108864 0 = true /\
    os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 = true /\
    os_whole_access_os_wc_net_within_p_typed 0 2 16 4 1 1 0 443 443 2 0 16777216 65536 1 2 16 4 1 1 0 443 443 2 0 16777216 65536 1 = true /\
    os_whole_access_os_wc_net_within_p_typed 0 1 16 4 1 1 3 443 443 16 0 4194304 33554432 0 1 16 4 1 1 3 443 443 16 0 4194304 33554432 0 = true /\
    os_whole_access_os_wc_path_sink_typed 3 = 16 /\
    os_whole_access_os_wc_kind_bit_typed 4 = 16 :=
  OsWholeSystemSafety.W6b_positive_witnesses

theorem Obl_W6c_paired_negative_witnesses :
    os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 2 27 0 = false /\
    os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 2 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0 = false /\
    os_whole_access_os_wc_flow_transfer_ok_typed 4 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0 = false /\
    os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0 = false /\
    os_whole_access_os_wc_flow_transfer_ok_typed 2 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 1 0 0 63 1 1 7 3 1 1 1 1 1 31 0 = false /\
    os_whole_access_os_wc_flow_transfer_ok_typed 1 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0 = false /\
    os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 1 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0 = false /\
    os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 3 1 100 0 0 0 0 1 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0 = false /\
    os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 1 0 3 3 0 3 32 3 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 8 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 0 1 6 1 3 9 2 7 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 5 9 2 7 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 10 2 7 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 8 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 8 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 2 3 9 2 7 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 3 7 9 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 10 = false /\
    os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 2 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 9 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 8 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 7 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 6 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 3 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 2 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 2 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 2 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1 = false /\
    os_whole_access_os_wc_epoch_revokes_p_typed 7 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1 = false /\
    os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 1 1 8 1 1 7 1 1 = false /\
    os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 2 9 5 1 7 2 1 7 4 1 7 1 1 = false /\
    os_whole_access_os_wc_launch_record_ok_typed 1 1 0 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 0 1 = false /\
    os_whole_access_os_wc_launch_record_ok_typed 1 1 1 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 1 1 = false /\
    os_whole_access_os_wc_held_gate_p_typed 7 5 2504 = false /\
    os_whole_access_os_wc_held_gate_p_typed 1 5 2504 = false /\
    os_whole_access_os_wc_held_gate_p_typed 5 3 64 = false /\
    os_whole_access_os_wc_fs_within_p_typed 2 2 1 32 16 0 1 2 1 4 32 27 0 1 = false /\
    os_whole_access_os_wc_fs_within_p_typed 1 2 1 32 16 0 1 2 4 1 32 16 0 1 = false /\
    os_whole_access_os_wc_fs_within_p_typed 2 3 1 32 16 0 1 2 4 1 32 16 0 1 = false /\
    os_whole_access_os_wc_fs_within_p_typed 0 2 5 32 27 0 1 2 1 4 32 27 0 1 = false /\
    os_whole_access_os_wc_ui_within_p_typed 1 15 47 13 31 3 = false /\
    os_whole_access_os_wc_ui_within_p_typed 4 1 47 13 31 3 = false /\
    os_whole_access_os_wc_dev_within_p_typed 3 1 7 268439552 67108864 0 8 1 7 268435456 67108864 0 = false /\
    os_whole_access_os_wc_net_within_p_typed 0 1 16 6 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 = false /\
    os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 = false /\
    os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0 = false /\
    os_whole_access_os_wc_net_within_p_typed 2 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 = false /\
    os_whole_access_os_wc_path_sink_typed 6 = 0 /\
    os_whole_access_os_wc_kind_bit_typed 6 = 0 :=
  OsWholeSystemSafety.W6c_paired_negative_witnesses

theorem Obl_W6d_boxed_agreement_on_witnesses :
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 3) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 27) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 3) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 27) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 2 27 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 3) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 27) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 2 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 27) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 4 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 2) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 31) (AVal.int 0) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 31) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 31) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 2 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 5) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 31) (AVal.int 0) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 31) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 31) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 5 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 3) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 31) (AVal.int 0) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 31) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 31) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 3 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 31 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 2) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 31) (AVal.int 0) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 31) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 31) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 2 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 31 0 2 2 0 3 32 31 1 100 0 1 0 0 63 1 1 7 3 1 1 1 1 1 31 0) /\
    os_whole_access_os_wc_flow_transfer_ok (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 27) (AVal.int 0) = aBool (os_whole_access_os_wc_flow_transfer_ok_typed 1 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 27 0 1 1 0 3 32 27 1 100 0 0 0 0 63 1 1 7 3 1 1 1 1 1 27 0) /\
    os_whole_access_os_wc_render_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 5) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 4096) (AVal.int 4096000) (AVal.int 2) (AVal.int 0) (AVal.int 0) = aBool (os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 3 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0) /\
    os_whole_access_os_wc_render_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 1) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 5) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 4096) (AVal.int 4096000) (AVal.int 2) (AVal.int 0) (AVal.int 0) = aBool (os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 1 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0) /\
    os_whole_access_os_wc_render_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 5) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 4096) (AVal.int 4096000) (AVal.int 2) (AVal.int 0) (AVal.int 0) = aBool (os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 3 0 3 3 0 3 32 3 1 100 0 0 0 0 1 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0) /\
    os_whole_access_os_wc_render_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 63) (AVal.int 4095) (AVal.int 1) (AVal.int 0) (AVal.int 3) (AVal.int 3) (AVal.int 0) (AVal.int 3) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 100) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 63) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 5) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 4096) (AVal.int 4096000) (AVal.int 2) (AVal.int 0) (AVal.int 0) = aBool (os_whole_access_os_wc_render_ok_typed 1 0 1 7 7 3 3 1 1 1 1 1 1 2 2 0 7 1 1 1 63 4095 1 0 3 3 0 3 32 3 1 100 0 0 0 0 63 1 0 1 5 5 3 1 1 1 1 1 1 1 0 1 3 2 1 4096 4096000 2 0 0) /\
    os_whole_access_os_wc_consent_mint_ok (AVal.int 3) (AVal.int 3) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 100) (AVal.int 200) (AVal.int 50) (AVal.int 1000) (AVal.int 1) (AVal.int 0) (AVal.int 0) = aBool (os_whole_access_os_wc_consent_mint_ok_typed 3 3 6 1 3 1 1 1 1 1 1 1 1 1 7 1 1 100 200 50 1000 1 0 0) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 8) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 8 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 0) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 0 1 6 1 3 9 2 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 5) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 5 9 2 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 10) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 10 2 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 8) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 8) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 8 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 8 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 2) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 2 3 9 2 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 3) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 3 7 9) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 10) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 1 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 10) /\
    os_whole_access_os_wc_consent_export_ok (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 6) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 16) (AVal.int 32) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 27) (AVal.int 3) (AVal.int 32) (AVal.int 27) (AVal.int 1) (AVal.int 100) (AVal.int 60100) (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 260) (AVal.int 16777216) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 9) (AVal.int 1) (AVal.int 1) (AVal.int 6) (AVal.int 1) (AVal.int 3) (AVal.int 9) (AVal.int 2) (AVal.int 7) (AVal.int 9) = aBool (os_whole_access_os_wc_consent_export_ok_typed 1 0 1 1 1 6 6 1 1 1 1 1 1 2 2 7 7 3 1 2 1 16 32 3 1 1 0 0 1 0 27 3 32 27 1 100 60100 2 1 1 260 16777216 1 1 0 1 9 1 1 6 1 3 9 2 7 9) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 8) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 8 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 7 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 6) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 6 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 3 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 2) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 2 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 2) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 3 9 6 3 5 1 9 5 2 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_coherent_p (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 7) (AVal.int 7) (AVal.int 2) (AVal.int 9) (AVal.int 6) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 6) (AVal.int 3) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_coherent_p_typed 7 6 3 7 7 2 9 6 3 5 1 9 5 1 7 6 3 2 1 7 2 1 7 6 3 4 1 7 4 1 0 0 0 0 0 7 1 1) /\
    os_whole_access_os_wc_epoch_step_ok (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1) /\
    os_whole_access_os_wc_epoch_revokes_p (AVal.int 7) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_revokes_p_typed 7 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1) /\
    os_whole_access_os_wc_epoch_step_ok (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 10) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 8 1 1 8 1 1 8 1 1) /\
    os_whole_access_os_wc_epoch_revokes_p (AVal.int 0) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 10) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_revokes_p_typed 0 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 8 1 1 8 1 1 8 1 1) /\
    os_whole_access_os_wc_epoch_step_ok (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 10) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 2 1 8 1 1 7 1 1) /\
    os_whole_access_os_wc_epoch_revokes_p (AVal.int 0) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 10) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_revokes_p_typed 0 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 2 1 8 1 1 7 1 1) /\
    os_whole_access_os_wc_epoch_step_ok (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 10) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 8) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 8 1 10 1 1 7 1 1 8 1 1 7 1 1) /\
    os_whole_access_os_wc_epoch_step_ok (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_step_ok_typed 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 2 9 5 1 7 2 1 7 4 1 7 1 1) /\
    os_whole_access_os_wc_epoch_revokes_p (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 5) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) (AVal.int 7) (AVal.int 3) (AVal.int 9) (AVal.int 6) (AVal.int 1) (AVal.int 7) (AVal.int 2) (AVal.int 1) (AVal.int 7) (AVal.int 4) (AVal.int 1) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_epoch_revokes_p_typed 1 7 3 9 5 1 7 2 1 7 4 1 7 1 1 7 3 9 6 1 7 2 1 7 4 1 7 1 1) /\
    os_whole_access_os_wc_launch_record_ok (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 127) (AVal.int 2) (AVal.int 15) (AVal.int 7) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_launch_record_ok_typed 1 1 1 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 0 1) /\
    os_whole_access_os_wc_launch_record_ok (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 2) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 127) (AVal.int 2) (AVal.int 15) (AVal.int 7) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_launch_record_ok_typed 1 1 0 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 0 1) /\
    os_whole_access_os_wc_launch_record_ok (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 5) (AVal.int 127) (AVal.int 2) (AVal.int 15) (AVal.int 7) (AVal.int 1) (AVal.int 1) = aBool (os_whole_access_os_wc_launch_record_ok_typed 1 1 1 2 1 0 0 0 1 1 1 0 0 0 1 5 127 2 15 7 1 1) /\
    os_whole_access_os_wc_held_gate_p (AVal.int 4) (AVal.int 5) (AVal.int 2504) = aBool (os_whole_access_os_wc_held_gate_p_typed 4 5 2504) /\
    os_whole_access_os_wc_held_gate_p (AVal.int 5) (AVal.int 14) (AVal.int 0) = aBool (os_whole_access_os_wc_held_gate_p_typed 5 14 0) /\
    os_whole_access_os_wc_held_gate_p (AVal.int 7) (AVal.int 5) (AVal.int 2504) = aBool (os_whole_access_os_wc_held_gate_p_typed 7 5 2504) /\
    os_whole_access_os_wc_held_gate_p (AVal.int 1) (AVal.int 5) (AVal.int 2504) = aBool (os_whole_access_os_wc_held_gate_p_typed 1 5 2504) /\
    os_whole_access_os_wc_held_gate_p (AVal.int 5) (AVal.int 3) (AVal.int 64) = aBool (os_whole_access_os_wc_held_gate_p_typed 5 3 64) /\
    os_whole_access_os_wc_supervisor_p (AVal.int 2) = aBool (os_whole_access_os_wc_supervisor_p_typed 2) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 0) (AVal.int 2) (AVal.int 4) (AVal.int 32) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 4) (AVal.int 32) (AVal.int 27) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 0 2 4 32 27 0 1 2 1 4 32 27 0 1) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 2) (AVal.int 2) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 4) (AVal.int 32) (AVal.int 27) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 2 2 1 32 16 0 1 2 1 4 32 27 0 1) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 2) (AVal.int 2) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 4) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 2 2 1 32 16 0 1 2 4 1 32 16 0 1) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 4) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 1 2 1 32 16 0 1 2 4 1 32 16 0 1) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 2) (AVal.int 3) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 4) (AVal.int 1) (AVal.int 32) (AVal.int 16) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 2 3 1 32 16 0 1 2 4 1 32 16 0 1) /\
    os_whole_access_os_wc_fs_within_p (AVal.int 0) (AVal.int 2) (AVal.int 5) (AVal.int 32) (AVal.int 27) (AVal.int 0) (AVal.int 1) (AVal.int 2) (AVal.int 1) (AVal.int 4) (AVal.int 32) (AVal.int 27) (AVal.int 0) (AVal.int 1) = aBool (os_whole_access_os_wc_fs_within_p_typed 0 2 5 32 27 0 1 2 1 4 32 27 0 1) /\
    os_whole_access_os_wc_ui_within_p (AVal.int 1) (AVal.int 13) (AVal.int 47) (AVal.int 13) (AVal.int 31) (AVal.int 3) = aBool (os_whole_access_os_wc_ui_within_p_typed 1 13 47 13 31 3) /\
    os_whole_access_os_wc_ui_within_p (AVal.int 1) (AVal.int 15) (AVal.int 47) (AVal.int 13) (AVal.int 31) (AVal.int 3) = aBool (os_whole_access_os_wc_ui_within_p_typed 1 15 47 13 31 3) /\
    os_whole_access_os_wc_ui_within_p (AVal.int 4) (AVal.int 1) (AVal.int 47) (AVal.int 13) (AVal.int 31) (AVal.int 3) = aBool (os_whole_access_os_wc_ui_within_p_typed 4 1 47 13 31 3) /\
    os_whole_access_os_wc_ui_within_p (AVal.int 2) (AVal.int 31) (AVal.int 47) (AVal.int 13) (AVal.int 31) (AVal.int 3) = aBool (os_whole_access_os_wc_ui_within_p_typed 2 31 47 13 31 3) /\
    os_whole_access_os_wc_dev_within_p (AVal.int 3) (AVal.int 1) (AVal.int 7) (AVal.int 268435456) (AVal.int 67108864) (AVal.int 0) (AVal.int 8) (AVal.int 1) (AVal.int 7) (AVal.int 268435456) (AVal.int 67108864) (AVal.int 0) = aBool (os_whole_access_os_wc_dev_within_p_typed 3 1 7 268435456 67108864 0 8 1 7 268435456 67108864 0) /\
    os_whole_access_os_wc_dev_within_p (AVal.int 3) (AVal.int 1) (AVal.int 7) (AVal.int 268439552) (AVal.int 67108864) (AVal.int 0) (AVal.int 8) (AVal.int 1) (AVal.int 7) (AVal.int 268435456) (AVal.int 67108864) (AVal.int 0) = aBool (os_whole_access_os_wc_dev_within_p_typed 3 1 7 268439552 67108864 0 8 1 7 268435456 67108864 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 6) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 0 1 16 6 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int (-1)) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int (-1)) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int (-1)) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0 1 16 2 32 0 0 9000 9000 1 (-1) 65536 65536 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 2) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 2) (AVal.int 32) (AVal.int 0) (AVal.int 0) (AVal.int 9000) (AVal.int 9000) (AVal.int 1) (AVal.int 0) (AVal.int 65536) (AVal.int 65536) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 2 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0 1 16 2 32 0 0 9000 9000 1 0 65536 65536 0) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 2) (AVal.int 16) (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 443) (AVal.int 443) (AVal.int 2) (AVal.int 0) (AVal.int 16777216) (AVal.int 65536) (AVal.int 1) (AVal.int 2) (AVal.int 16) (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 443) (AVal.int 443) (AVal.int 2) (AVal.int 0) (AVal.int 16777216) (AVal.int 65536) (AVal.int 1) = aBool (os_whole_access_os_wc_net_within_p_typed 0 2 16 4 1 1 0 443 443 2 0 16777216 65536 1 2 16 4 1 1 0 443 443 2 0 16777216 65536 1) /\
    os_whole_access_os_wc_net_within_p (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 3) (AVal.int 443) (AVal.int 443) (AVal.int 16) (AVal.int 0) (AVal.int 4194304) (AVal.int 33554432) (AVal.int 0) (AVal.int 1) (AVal.int 16) (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 3) (AVal.int 443) (AVal.int 443) (AVal.int 16) (AVal.int 0) (AVal.int 4194304) (AVal.int 33554432) (AVal.int 0) = aBool (os_whole_access_os_wc_net_within_p_typed 0 1 16 4 1 1 3 443 443 16 0 4194304 33554432 0 1 16 4 1 1 3 443 443 16 0 4194304 33554432 0) /\
    os_whole_access_os_wc_path_sink (AVal.int 3) = AVal.int (os_whole_access_os_wc_path_sink_typed 3) /\
    os_whole_access_os_wc_path_sink (AVal.int 6) = AVal.int (os_whole_access_os_wc_path_sink_typed 6) /\
    os_whole_access_os_wc_kind_bit (AVal.int 4) = AVal.int (os_whole_access_os_wc_kind_bit_typed 4) /\
    os_whole_access_os_wc_kind_bit (AVal.int 6) = AVal.int (os_whole_access_os_wc_kind_bit_typed 6) /\
    aIsErr (os_whole_access_os_wc_path_sink (AVal.sym "x")) = true /\
    aIsErr (os_whole_access_os_wc_path_sink (AVal.int 1152921504606846976)) = true /\
    aIsErr (os_whole_access_os_wc_kind_bit (AVal.sym "x")) = true /\
    aIsErr (os_whole_access_os_wc_kind_bit (AVal.int 1152921504606846976)) = true :=
  OsWholeSystemSafety.W6d_boxed_agreement_on_witnesses

end OsWholeSystemObligations
#print axioms OsWholeSystemObligations.link_fs_step
#print axioms OsWholeSystemObligations.link_net_step
#print axioms OsWholeSystemObligations.link_ui_step
#print axioms OsWholeSystemObligations.link_dev_step
#print axioms OsWholeSystemObligations.link_chain
#print axioms OsWholeSystemObligations.link_last
#print axioms OsWholeSystemObligations.Obl_inFix61_pin
#print axioms OsWholeSystemObligations.Obl_W1a_sensitive_render_only
#print axioms OsWholeSystemObligations.Obl_W1b_private_never_off_device
#print axioms OsWholeSystemObligations.Obl_W1c_sink_mask_monotone
#print axioms OsWholeSystemObligations.Obl_W1d_render_respects_sinks
#print axioms OsWholeSystemObligations.Obl_W1e_ipc_loopback_no_laundering
#print axioms OsWholeSystemObligations.Obl_W1f_consent_export_bound
#print axioms OsWholeSystemObligations.Obl_W1g_mint_export_roles
#print axioms OsWholeSystemObligations.Obl_W2a_gate_denies_privileged
#print axioms OsWholeSystemObligations.Obl_W2b_boot_and_keystore_contained
#print axioms OsWholeSystemObligations.Obl_W2c_device_contained
#print axioms OsWholeSystemObligations.Obl_W2d_foreign_space_contained
#print axioms OsWholeSystemObligations.Obl_W2e_net_admin_and_secure_layer_contained
#print axioms OsWholeSystemObligations.Obl_W3a_shared_identity
#print axioms OsWholeSystemObligations.Obl_W3b_stale_stamp_denied
#print axioms OsWholeSystemObligations.Obl_W3c_no_resurrection
#print axioms OsWholeSystemObligations.Obl_W3d_recheck_after_revocation_fails
#print axioms OsWholeSystemObligations.Obl_W3e_step_preorder
#print axioms OsWholeSystemObligations.Obl_W3f_respawn_denies_old_stamp
#print axioms OsWholeSystemObligations.Obl_W3g_reboot_revokes
#print axioms OsWholeSystemObligations.Obl_W4a_within_exact
#print axioms OsWholeSystemObligations.Obl_W4b_fs_derive_preserves_ceiling
#print axioms OsWholeSystemObligations.Obl_W4c_net_derive_preserves_ceiling
#print axioms OsWholeSystemObligations.Obl_W4d_ui_derive_preserves_ceiling
#print axioms OsWholeSystemObligations.Obl_W4e_dev_derive_preserves_ceiling
#print axioms OsWholeSystemObligations.Obl_W4f_chain_preserves_ceiling
#print axioms OsWholeSystemObligations.Obl_W5c_bridges
#print axioms OsWholeSystemObligations.Obl_W5a_composed_implies_constituents
#print axioms OsWholeSystemObligations.Obl_W5b_transfer_scalar_equiv
#print axioms OsWholeSystemObligations.Obl_W6a_deny_by_default
#print axioms OsWholeSystemObligations.Obl_W6b_positive_witnesses
#print axioms OsWholeSystemObligations.Obl_W6c_paired_negative_witnesses
#print axioms OsWholeSystemObligations.Obl_W6d_boxed_agreement_on_witnesses
