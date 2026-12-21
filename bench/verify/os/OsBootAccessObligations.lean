-- @alien-proof: extracted
/-
  OsBootAccessObligations: independent elaborated statement-type obligations for the AlienOS boot, package
  and keystore safety theorems B0..B22 of OsBootAccessSafety, all 161 Appendix D witnesses and the 10
  supplementary witnesses, stated over independent restatements of inFix61 and of every sequence-model
  transition function. Each obligation restates its theorem in full, so any weakening of OsBootAccessSafety
  fails Lean 4. Init-only Lean 4, zero sorry, zero axiom, 100% #print axioms audited.
-/

import AlienPrelude
import OsBootAccessExtracted
import OsBootAccessSafety
open AlienPrelude

namespace OsBootAccessObligations

open OsBootAccessExtracted
open OsBootAccessSafety

-- Independent restatements of the sequence-model transition functions (the obligations below are stated
-- over these, so weakening a Safety model breaks the definitional match and fails Lean 4).

/-- Independent restatement of `OsBootAccessSafety.inFix61`. -/
def obl_inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

/-- Independent restatement of `OsBootAccessSafety.allocStep`. -/
def obl_allocStep (st : Int × List Int) (cand : Int) : Int × List Int :=
  if os_boot_access_os_ba_dom_alloc_ok_typed cand st.1 = true then (cand, cand :: st.2) else st

/-- Independent restatement of `OsBootAccessSafety.candBit`. -/
def obl_candBit (fk : Int) : Int :=
  if fk = 0 then 1 else 0

/-- Independent restatement of `OsBootAccessSafety.badBit`. -/
def obl_badBit (fk : Int) : Int :=
  if fk = 2 then 0 else 1

/-- Independent restatement of `OsBootAccessSafety.trChoice`. -/
def obl_trChoice (s : TrSt) (e : BootEnv) : Int :=
  os_boot_access_os_ba_slot_choice_typed e.force_rec s.active s.st_a s.tr_a (obl_candBit e.fk_a) s.st_b s.tr_b (obl_candBit e.fk_b)
    e.rec_pref e.rok_a e.rok_b

/-- Independent restatement of `OsBootAccessSafety.markBad`. -/
def obl_markBad (st tr fk : Int) : Int :=
  if os_boot_access_os_ba_slot_mark_bad_typed st tr (obl_badBit fk) = true then 3 else st

/-- Independent restatement of `OsBootAccessSafety.trStep`. -/
def obl_trStep (s : TrSt) (e : BootEnv) : TrSt :=
  if e.outcome = 0 then s
  else if obl_trChoice s e = 0 then
    TrSt.mk (obl_markBad s.st_a s.tr_a e.fk_a) (s.tr_a - 1) (obl_markBad s.st_b s.tr_b e.fk_b) s.tr_b 0
      (s.ha + (if e.outcome = 1 then 1 else 0)) s.hb
  else if obl_trChoice s e = 1 then
    TrSt.mk (obl_markBad s.st_a s.tr_a e.fk_a) s.tr_a (obl_markBad s.st_b s.tr_b e.fk_b) (s.tr_b - 1) 1 s.ha
      (s.hb + (if e.outcome = 1 then 1 else 0))
  else
    TrSt.mk (obl_markBad s.st_a s.tr_a e.fk_a) s.tr_a (obl_markBad s.st_b s.tr_b e.fk_b) s.tr_b s.active s.ha s.hb

/-- Independent restatement of `OsBootAccessSafety.EnvOk`. -/
def obl_EnvOk (e : BootEnv) : Prop :=
  obl_inFix61 e.force_rec /\ obl_inFix61 e.rec_pref /\ obl_inFix61 e.rok_a /\ obl_inFix61 e.rok_b

/-- Independent restatement of `OsBootAccessSafety.loopRun`. -/
def obl_loopRun (fr ac sa ta sb tb rp : Int) : Int -> Int -> Int -> Int -> List LoopEnv -> Nat × Nat
  | a, b, ra, rb, envs =>
    if os_boot_access_os_ba_slot_choice_typed fr ac sa ta a sb tb b rp ra rb = 4 \/
       os_boot_access_os_ba_slot_choice_typed fr ac sa ta a sb tb b rp ra rb < 0 then (1, 0)
    else match envs with
      | [] => (1, 1)
      | e :: es =>
        if e.usable = true then (1, 1)
        else
          let c := os_boot_access_os_ba_slot_choice_typed fr ac sa ta a sb tb b rp ra rb
          let r := obl_loopRun fr ac sa ta sb tb rp (if c = 0 \/ e.drop_a = true then 0 else a)
            (if c = 1 \/ e.drop_b = true then 0 else b) (if c = 2 \/ e.drop_ra = true then 0 else ra)
            (if c = 3 \/ e.drop_rb = true then 0 else rb) es
          (r.1 + 1, r.2 + 1)

/-- Independent restatement of `OsBootAccessSafety.rwStep`. -/
def obl_rwStep (policy crit trial win maxr t0 : Int) (s : RwSt) (e : Int × Int) : RwSt :=
  RwSt.mk (os_boot_access_os_ba_win_count_next_typed s.n s.start e.1 win) (os_boot_access_os_ba_win_start_next_typed s.n s.start e.1 win)
    ((if os_boot_access_os_ba_win_start_next_typed s.n s.start e.1 win = s.start then s.r else 0) +
     (if os_boot_access_os_ba_restart_action_typed policy e.2 crit trial (os_boot_access_os_ba_win_count_next_typed s.n s.start e.1 win) maxr = 0
      then 1 else 0))
    (s.c + (if t0 <= e.1 /\ e.1 < t0 + win /\
        os_boot_access_os_ba_restart_action_typed policy e.2 crit trial (os_boot_access_os_ba_win_count_next_typed s.n s.start e.1 win) maxr = 0
      then 1 else 0))
    (s.k + (if t0 <= e.1 /\ e.1 < t0 + win /\ Not (os_boot_access_os_ba_win_start_next_typed s.n s.start e.1 win = s.start)
      then 1 else 0))
    e.1

/-- Independent restatement of `OsBootAccessSafety.EvsOk`. -/
def obl_EvsOk : Int -> List (Int × Int) -> Prop
  | _, [] => True
  | t, e :: es => t <= e.1 /\ e.1 <= 4503599627370495 /\ 0 <= e.2 /\ e.2 <= 4 /\ obl_EvsOk e.1 es

/-- The recursive restatements agree with the Safety models (by induction, not by unfolding). -/
theorem obl_EvsOk_eq (t : Int) (evs : List (Int × Int)) : obl_EvsOk t evs = EvsOk t evs := by
  induction evs generalizing t with
  | nil => rfl
  | cons e es ih => simp only [obl_EvsOk, EvsOk, ih]

theorem obl_loopRun_eq (fr ac sa ta sb tb rp : Int) (envs : List LoopEnv) :
    forall a b ra rb : Int, obl_loopRun fr ac sa ta sb tb rp a b ra rb envs =
      loopRun fr ac sa ta sb tb rp a b ra rb envs := by
  induction envs with
  | nil =>
    intro a b ra rb
    simp only [obl_loopRun, loopRun]
  | cons e es ih =>
    intro a b ra rb
    simp only [obl_loopRun, loopRun, ih]

theorem Obl_B0_deny_by_default :
   (forall x : Int, obl_inFix61 x -> (x < 1 \/ x > 4503599627370495) -> os_boot_access_os_ba_valid_id_p_typed x
    = false) /\ (forall x : Int, obl_inFix61 x -> (x < 0 \/ x > 4503599627370495) ->
    os_boot_access_os_ba_valid_ctr_p_typed x = false) /\ (forall n_valid thr rotating n_cur thr_cur rel_kind
    want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1
    s1_ver : Int, obl_inFix61 n_valid -> obl_inFix61 thr -> obl_inFix61 rotating -> obl_inFix61 n_cur -> obl_inFix61 thr_cur ->
    obl_inFix61 rel_kind -> obl_inFix61 want_kind -> obl_inFix61 rel_epoch -> obl_inFix61 eff_epoch -> obl_inFix61 rel_svn ->
    obl_inFix61 floor -> obl_inFix61 max_svn -> obl_inFix61 rel_class -> obl_inFix61 dev_class -> obl_inFix61 rel_tier ->
    obl_inFix61 dev_tier -> obl_inFix61 rel_min_s1 -> obl_inFix61 s1_ver -> (n_valid < 0 \/ n_valid > 16 \/ thr < 0 \/ thr > 8
    \/ rotating < 0 \/ rotating > 1 \/ n_cur < 0 \/ n_cur > 16 \/ thr_cur < 0 \/ thr_cur > 8 \/ rel_kind < 1
    \/ rel_kind > 2 \/ want_kind < 1 \/ want_kind > 2 \/ rel_epoch < 1 \/ rel_epoch > 4294967295 \/ eff_epoch < 1
    \/ eff_epoch > 4294967295 \/ rel_svn < 1 \/ rel_svn > 4294967295 \/ floor < 0 \/ floor > 4294967295
    \/ max_svn < 1 \/ max_svn > 4294967295 \/ rel_class < 1 \/ rel_class > 4294967295 \/ dev_class < 1
    \/ dev_class > 4294967295 \/ rel_tier < 0 \/ rel_tier > 6 \/ dev_tier < 0 \/ dev_tier > 6 \/ rel_min_s1 < 0
    \/ rel_min_s1 > 4294967295 \/ s1_ver < 0 \/ s1_ver > 4294967295) ->
    os_boot_access_os_ba_release_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch
    eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver = false) /\ (forall
    n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class
    dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema : Int,
    obl_inFix61 n_valid -> obl_inFix61 thr -> obl_inFix61 rotating -> obl_inFix61 n_cur -> obl_inFix61 thr_cur -> obl_inFix61 rel_kind ->
    obl_inFix61 want_kind -> obl_inFix61 rel_epoch -> obl_inFix61 eff_epoch -> obl_inFix61 rel_svn -> obl_inFix61 floor ->
    obl_inFix61 max_svn -> obl_inFix61 rel_class -> obl_inFix61 dev_class -> obl_inFix61 rel_tier -> obl_inFix61 dev_tier ->
    obl_inFix61 rel_min_s1 -> obl_inFix61 s1_ver -> obl_inFix61 rel_seq -> obl_inFix61 run_seq -> obl_inFix61 run_svn ->
    obl_inFix61 rel_schema -> obl_inFix61 run_schema -> (n_valid < 0 \/ n_valid > 16 \/ thr < 0 \/ thr > 8 \/ rotating < 0
    \/ rotating > 1 \/ n_cur < 0 \/ n_cur > 16 \/ thr_cur < 0 \/ thr_cur > 8 \/ rel_kind < 1 \/ rel_kind > 2
    \/ want_kind < 1 \/ want_kind > 2 \/ rel_epoch < 1 \/ rel_epoch > 4294967295 \/ eff_epoch < 1
    \/ eff_epoch > 4294967295 \/ rel_svn < 1 \/ rel_svn > 4294967295 \/ floor < 0 \/ floor > 4294967295
    \/ max_svn < 1 \/ max_svn > 4294967295 \/ rel_class < 1 \/ rel_class > 4294967295 \/ dev_class < 1
    \/ dev_class > 4294967295 \/ rel_tier < 0 \/ rel_tier > 6 \/ dev_tier < 0 \/ dev_tier > 6 \/ rel_min_s1 < 0
    \/ rel_min_s1 > 4294967295 \/ s1_ver < 0 \/ s1_ver > 4294967295 \/ rel_seq < 1 \/ rel_seq > 4503599627370495
    \/ run_seq < 1 \/ run_seq > 4503599627370495 \/ run_svn < 1 \/ run_svn > 4294967295 \/ rel_schema < 0
    \/ rel_schema > 4294967295 \/ run_schema < 0 \/ run_schema > 4294967295) ->
    os_boot_access_os_ba_update_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch
    eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn
    rel_schema run_schema = false) /\ (forall st tr ok : Int, obl_inFix61 st -> obl_inFix61 tr -> obl_inFix61 ok -> (st < 0
    \/ st > 3 \/ tr < 0 \/ tr > 7 \/ ok < 0 \/ ok > 1) -> os_boot_access_os_ba_slot_bootable_typed st tr ok
    = false) /\ (forall force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b : Int,
    obl_inFix61 force_rec -> obl_inFix61 active -> obl_inFix61 st_a -> obl_inFix61 tr_a -> obl_inFix61 ok_a -> obl_inFix61 st_b ->
    obl_inFix61 tr_b -> obl_inFix61 ok_b -> obl_inFix61 rec_pref -> obl_inFix61 rok_a -> obl_inFix61 rok_b -> (force_rec < 0
    \/ force_rec > 1 \/ active < 0 \/ active > 1 \/ st_a < 0 \/ st_a > 3 \/ tr_a < 0 \/ tr_a > 7 \/ ok_a < 0
    \/ ok_a > 1 \/ st_b < 0 \/ st_b > 3 \/ tr_b < 0 \/ tr_b > 7 \/ ok_b < 0 \/ ok_b > 1 \/ rec_pref < 0
    \/ rec_pref > 1 \/ rok_a < 0 \/ rok_a > 1 \/ rok_b < 0 \/ rok_b > 1) -> os_boot_access_os_ba_slot_choice_typed
    force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = -1) /\ (forall st tr ok : Int,
    obl_inFix61 st -> obl_inFix61 tr -> obl_inFix61 ok -> (st < 0 \/ st > 3 \/ tr < 0 \/ tr > 7 \/ ok < 0 \/ ok > 1) ->
    os_boot_access_os_ba_slot_mark_bad_typed st tr ok = false) /\ (forall st_run n_crit n_ready exits_since now
    ready_since settle_ms : Int, obl_inFix61 st_run -> obl_inFix61 n_crit -> obl_inFix61 n_ready -> obl_inFix61 exits_since ->
    obl_inFix61 now -> obl_inFix61 ready_since -> obl_inFix61 settle_ms -> (st_run < 0 \/ st_run > 3 \/ n_crit < 1
    \/ n_crit > 4096 \/ n_ready < 0 \/ n_ready > 4096 \/ exits_since < 0 \/ exits_since > 65535 \/ now < 1
    \/ now > 4503599627370495 \/ ready_since < 1 \/ ready_since > 4503599627370495 \/ settle_ms < 0
    \/ settle_ms > 4294967295) -> os_boot_access_os_ba_confirm_ok_typed st_run n_crit n_ready exits_since now
    ready_since settle_ms = false) /\ (forall floor healthy writable run_svn max_svn : Int, obl_inFix61 floor ->
    obl_inFix61 healthy -> obl_inFix61 writable -> obl_inFix61 run_svn -> obl_inFix61 max_svn -> (floor < 0 \/ floor > 4294967295
    \/ healthy < 0 \/ healthy > 1 \/ writable < 0 \/ writable > 1 \/ run_svn < 1 \/ run_svn > 4294967295
    \/ max_svn < 1 \/ max_svn > 4294967295 \/ floor > max_svn \/ run_svn > max_svn) ->
    os_boot_access_os_ba_floor_next_typed floor healthy writable run_svn max_svn = -1) /\ (forall n_old thr_old
    n_new thr_new new_epoch hw_epoch max_epoch new_class dev_class bind_ok pin_eq : Int, obl_inFix61 n_old ->
    obl_inFix61 thr_old -> obl_inFix61 n_new -> obl_inFix61 thr_new -> obl_inFix61 new_epoch -> obl_inFix61 hw_epoch ->
    obl_inFix61 max_epoch -> obl_inFix61 new_class -> obl_inFix61 dev_class -> obl_inFix61 bind_ok -> obl_inFix61 pin_eq -> (n_old < 0
    \/ n_old > 16 \/ thr_old < 0 \/ thr_old > 8 \/ n_new < 0 \/ n_new > 16 \/ thr_new < 0 \/ thr_new > 8
    \/ new_epoch < 1 \/ new_epoch > 4294967295 \/ hw_epoch < 1 \/ hw_epoch > 4294967295 \/ max_epoch < 1
    \/ max_epoch > 4294967295 \/ new_class < 1 \/ new_class > 4294967295 \/ dev_class < 1 \/ dev_class > 4294967295
    \/ bind_ok < 0 \/ bind_ok > 1 \/ pin_eq < 0 \/ pin_eq > 1) -> os_boot_access_os_ba_rotate_ok_typed n_old thr_old
    n_new thr_new new_epoch hw_epoch max_epoch new_class dev_class bind_ok pin_eq = false) /\ (forall role req_kind
    req_ops req_types req_sinks req_meta req_max_cls ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta
    ceil_max_cls consent_ops consent_sinks granted_ops granted_sinks untrusted : Int, obl_inFix61 role ->
    obl_inFix61 req_kind -> obl_inFix61 req_ops -> obl_inFix61 req_types -> obl_inFix61 req_sinks -> obl_inFix61 req_meta ->
    obl_inFix61 req_max_cls -> obl_inFix61 ceil_kinds -> obl_inFix61 ceil_ops -> obl_inFix61 ceil_types -> obl_inFix61 ceil_sinks ->
    obl_inFix61 ceil_meta -> obl_inFix61 ceil_max_cls -> obl_inFix61 consent_ops -> obl_inFix61 consent_sinks ->
    obl_inFix61 granted_ops -> obl_inFix61 granted_sinks -> obl_inFix61 untrusted -> (role < 1 \/ role > 2 \/ req_kind < 0
    \/ req_kind > 1 \/ req_ops < 0 \/ req_ops > 63 \/ req_types < 1 \/ req_types > 4095 \/ req_sinks < 0
    \/ req_sinks > 63 \/ req_meta < 0 \/ req_meta > 7 \/ req_max_cls < 0 \/ req_max_cls > 3 \/ ceil_kinds < 0
    \/ ceil_kinds > 3 \/ ceil_ops < 0 \/ ceil_ops > 63 \/ ceil_types < 0 \/ ceil_types > 4095 \/ ceil_sinks < 0
    \/ ceil_sinks > 63 \/ ceil_meta < 0 \/ ceil_meta > 7 \/ ceil_max_cls < 0 \/ ceil_max_cls > 3 \/ consent_ops < 0
    \/ consent_ops > 63 \/ consent_sinks < 0 \/ consent_sinks > 63 \/ granted_ops < 0 \/ granted_ops > 63
    \/ granted_sinks < 0 \/ granted_sinks > 63 \/ untrusted < 0 \/ untrusted > 1) ->
    os_boot_access_os_ba_fs_grant_ok_typed role req_kind req_ops req_types req_sinks req_meta req_max_cls ceil_kinds
    ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls consent_ops consent_sinks granted_ops granted_sinks
    untrusted = false) /\ (forall req_ops req_sinks req_zones req_schemes req_tls req_kex req_pmin req_pmax
    req_conns req_redir req_req req_resp req_flow ceil_ops ceil_sinks ceil_zones ceil_schemes ceil_tls ceil_kex
    ceil_pmin ceil_pmax ceil_conns ceil_redir ceil_req ceil_resp ceil_flow ceil_meta str_ok exact_host
    consent_needed consented untrusted : Int, obl_inFix61 req_ops -> obl_inFix61 req_sinks -> obl_inFix61 req_zones ->
    obl_inFix61 req_schemes -> obl_inFix61 req_tls -> obl_inFix61 req_kex -> obl_inFix61 req_pmin -> obl_inFix61 req_pmax ->
    obl_inFix61 req_conns -> obl_inFix61 req_redir -> obl_inFix61 req_req -> obl_inFix61 req_resp -> obl_inFix61 req_flow ->
    obl_inFix61 ceil_ops -> obl_inFix61 ceil_sinks -> obl_inFix61 ceil_zones -> obl_inFix61 ceil_schemes -> obl_inFix61 ceil_tls ->
    obl_inFix61 ceil_kex -> obl_inFix61 ceil_pmin -> obl_inFix61 ceil_pmax -> obl_inFix61 ceil_conns -> obl_inFix61 ceil_redir ->
    obl_inFix61 ceil_req -> obl_inFix61 ceil_resp -> obl_inFix61 ceil_flow -> obl_inFix61 ceil_meta -> obl_inFix61 str_ok ->
    obl_inFix61 exact_host -> obl_inFix61 consent_needed -> obl_inFix61 consented -> obl_inFix61 untrusted -> (req_ops < 1
    \/ req_ops > 3 \/ req_sinks < 16 \/ req_sinks > 16 \/ req_zones < 1 \/ req_zones > 7 \/ req_schemes < 1
    \/ req_schemes > 63 \/ req_tls < 0 \/ req_tls > 3 \/ req_kex < 0 \/ req_kex > 1 \/ req_pmin < 1
    \/ req_pmin > 65535 \/ req_pmax < 1 \/ req_pmax > 65535 \/ req_conns < 1 \/ req_conns > 65535 \/ req_redir < 0
    \/ req_redir > 5 \/ req_req < 0 \/ req_req > 4503599627370495 \/ req_resp < 0 \/ req_resp > 4503599627370495
    \/ req_flow < 0 \/ req_flow > 2 \/ ceil_ops < 1 \/ ceil_ops > 3 \/ ceil_sinks < 16 \/ ceil_sinks > 16
    \/ ceil_zones < 1 \/ ceil_zones > 7 \/ ceil_schemes < 1 \/ ceil_schemes > 63 \/ ceil_tls < 0 \/ ceil_tls > 3
    \/ ceil_kex < 0 \/ ceil_kex > 1 \/ ceil_pmin < 1 \/ ceil_pmin > 65535 \/ ceil_pmax < 1 \/ ceil_pmax > 65535
    \/ ceil_conns < 1 \/ ceil_conns > 65535 \/ ceil_redir < 0 \/ ceil_redir > 5 \/ ceil_req < 0
    \/ ceil_req > 4503599627370495 \/ ceil_resp < 0 \/ ceil_resp > 4503599627370495 \/ ceil_flow < 0
    \/ ceil_flow > 2 \/ ceil_meta < 0 \/ ceil_meta > 3 \/ str_ok < 0 \/ str_ok > 1 \/ exact_host < 0
    \/ exact_host > 1 \/ consent_needed < 0 \/ consent_needed > 1 \/ consented < 0 \/ consented > 1 \/ untrusted < 0
    \/ untrusted > 1) -> os_boot_access_os_ba_net_grant_ok_typed req_ops req_sinks req_zones req_schemes req_tls
    req_kex req_pmin req_pmax req_conns req_redir req_req req_resp req_flow ceil_ops ceil_sinks ceil_zones
    ceil_schemes ceil_tls ceil_kex ceil_pmin ceil_pmax ceil_conns ceil_redir ceil_req ceil_resp ceil_flow ceil_meta
    str_ok exact_host consent_needed consented untrusted = false) /\ (forall sig_pol n_store thr_store n_pub thr_pub
    has_row row_state row_class pin_present pub_present pub_equal rotation_ok app_svn app_floor max_app_svn
    min_os_svn os_svn tier_code tier_mask arch_bit entry_mask ceil_ok trust_class install_classes : Int,
    obl_inFix61 sig_pol -> obl_inFix61 n_store -> obl_inFix61 thr_store -> obl_inFix61 n_pub -> obl_inFix61 thr_pub ->
    obl_inFix61 has_row -> obl_inFix61 row_state -> obl_inFix61 row_class -> obl_inFix61 pin_present -> obl_inFix61 pub_present ->
    obl_inFix61 pub_equal -> obl_inFix61 rotation_ok -> obl_inFix61 app_svn -> obl_inFix61 app_floor -> obl_inFix61 max_app_svn ->
    obl_inFix61 min_os_svn -> obl_inFix61 os_svn -> obl_inFix61 tier_code -> obl_inFix61 tier_mask -> obl_inFix61 arch_bit ->
    obl_inFix61 entry_mask -> obl_inFix61 ceil_ok -> obl_inFix61 trust_class -> obl_inFix61 install_classes -> (sig_pol < 1
    \/ sig_pol > 3 \/ n_store < 0 \/ n_store > 16 \/ thr_store < 0 \/ thr_store > 8 \/ n_pub < 0 \/ n_pub > 16
    \/ thr_pub < 0 \/ thr_pub > 8 \/ has_row < 0 \/ has_row > 1 \/ row_state < 0 \/ row_state > 5 \/ row_class < 0
    \/ row_class > 8 \/ pin_present < 0 \/ pin_present > 1 \/ pub_present < 0 \/ pub_present > 1 \/ pub_equal < 0
    \/ pub_equal > 1 \/ rotation_ok < 0 \/ rotation_ok > 1 \/ app_svn < 1 \/ app_svn > 4294967295 \/ app_floor < 0
    \/ app_floor > 4294967295 \/ max_app_svn < 1 \/ max_app_svn > 4294967295 \/ min_os_svn < 0
    \/ min_os_svn > 4294967295 \/ os_svn < 0 \/ os_svn > 4294967295 \/ tier_code < 0 \/ tier_code > 6
    \/ tier_mask < 0 \/ tier_mask > 127 \/ arch_bit < 1 \/ arch_bit > 16 \/ entry_mask < 0 \/ entry_mask > 31
    \/ ceil_ok < 0 \/ ceil_ok > 1 \/ trust_class < 2 \/ trust_class > 8 \/ install_classes < 0
    \/ install_classes > 15) -> os_boot_access_os_ba_install_admit_core_typed sig_pol n_store thr_store n_pub
    thr_pub has_row row_state row_class pin_present pub_present pub_equal rotation_ok app_svn app_floor max_app_svn
    min_os_svn os_svn tier_code tier_mask arch_bit entry_mask ceil_ok trust_class install_classes = false) /\
    (forall digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso
    sip_verified quarantined scope lock_state tier_code tier_mask trust_class install_classes : Int,
    obl_inFix61 digest_ok -> obl_inFix61 cid_ok -> obl_inFix61 signer_ok -> obl_inFix61 reg_state -> obl_inFix61 app_svn ->
    obl_inFix61 app_floor -> obl_inFix61 min_os_svn -> obl_inFix61 os_svn -> obl_inFix61 arch_bit -> obl_inFix61 entry_mask ->
    obl_inFix61 iso -> obl_inFix61 sip_verified -> obl_inFix61 quarantined -> obl_inFix61 scope -> obl_inFix61 lock_state ->
    obl_inFix61 tier_code -> obl_inFix61 tier_mask -> obl_inFix61 trust_class -> obl_inFix61 install_classes -> (digest_ok < 0
    \/ digest_ok > 1 \/ cid_ok < 0 \/ cid_ok > 1 \/ signer_ok < 0 \/ signer_ok > 1 \/ reg_state < 0 \/ reg_state > 5
    \/ app_svn < 1 \/ app_svn > 4294967295 \/ app_floor < 0 \/ app_floor > 4294967295 \/ min_os_svn < 0
    \/ min_os_svn > 4294967295 \/ os_svn < 0 \/ os_svn > 4294967295 \/ arch_bit < 1 \/ arch_bit > 16
    \/ entry_mask < 0 \/ entry_mask > 31 \/ iso < 0 \/ iso > 2 \/ sip_verified < 0 \/ sip_verified > 1
    \/ quarantined < 0 \/ quarantined > 1 \/ scope < 0 \/ scope > 1 \/ lock_state < 0 \/ lock_state > 4
    \/ tier_code < 0 \/ tier_code > 6 \/ tier_mask < 0 \/ tier_mask > 127 \/ trust_class < 1 \/ trust_class > 8
    \/ install_classes < 0 \/ install_classes > 15) -> os_boot_access_os_ba_launch_ok_typed digest_ok cid_ok
    signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified quarantined scope
    lock_state tier_code tier_mask trust_class install_classes = false) /\ (forall cand hwm : Int, obl_inFix61 cand ->
    obl_inFix61 hwm -> (cand < 0 \/ cand > 4503599627370495 \/ hwm < 63 \/ hwm > 1048574) ->
    os_boot_access_os_ba_dom_alloc_ok_typed cand hwm = false) /\ (forall state event act : Int, obl_inFix61 state ->
    obl_inFix61 event -> obl_inFix61 act -> (state < 0 \/ state > 6 \/ event < 1 \/ event > 7 \/ act < 0 \/ act > 3) ->
    os_boot_access_os_ba_svc_step_typed state event act = -1) /\ (forall policy exit_kind crit trial n_after
    max_restarts : Int, obl_inFix61 policy -> obl_inFix61 exit_kind -> obl_inFix61 crit -> obl_inFix61 trial -> obl_inFix61 n_after ->
    obl_inFix61 max_restarts -> (policy < 0 \/ policy > 2 \/ exit_kind < 0 \/ exit_kind > 4 \/ crit < 0 \/ crit > 1
    \/ trial < 0 \/ trial > 1 \/ n_after < 1 \/ n_after > 65535 \/ max_restarts < 0 \/ max_restarts > 1000) ->
    os_boot_access_os_ba_restart_action_typed policy exit_kind crit trial n_after max_restarts = -1) /\ (forall n
    start now win : Int, obl_inFix61 n -> obl_inFix61 start -> obl_inFix61 now -> obl_inFix61 win -> (n < 0 \/ n > 65535
    \/ start < 0 \/ start > 4503599627370495 \/ now < 1 \/ now > 4503599627370495 \/ win < 1 \/ win > 4294967295
    \/ start > now) -> os_boot_access_os_ba_win_count_next_typed n start now win = -1) /\ (forall n start now
    win : Int, obl_inFix61 n -> obl_inFix61 start -> obl_inFix61 now -> obl_inFix61 win -> (n < 0 \/ n > 65535 \/ start < 0
    \/ start > 4503599627370495 \/ now < 1 \/ now > 4503599627370495 \/ win < 1 \/ win > 4294967295
    \/ start > now) -> os_boot_access_os_ba_win_start_next_typed n start now win = -1) /\ (forall attempt base
    cap : Int, obl_inFix61 attempt -> obl_inFix61 base -> obl_inFix61 cap -> (attempt < 0 \/ attempt > 65535 \/ base < 1
    \/ base > 4294967295 \/ cap < 1 \/ cap > 4294967295 \/ base > cap) -> os_boot_access_os_ba_backoff_ms_typed
    attempt base cap = -1) /\ (forall key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive
    cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op
    presence : Int, obl_inFix61 key_class -> obl_inFix61 lock_state -> obl_inFix61 afu -> obl_inFix61 auth_ok ->
    obl_inFix61 caller_dom -> obl_inFix61 key_owner -> obl_inFix61 cap_active -> obl_inFix61 anc_alive -> obl_inFix61 cap_boot ->
    obl_inFix61 live_boot -> obl_inFix61 cap_owner -> obl_inFix61 cap_gen -> obl_inFix61 caller_gen -> obl_inFix61 cap_slot_ep ->
    obl_inFix61 live_slot_ep -> obl_inFix61 cap_classes -> obl_inFix61 cap_ops -> obl_inFix61 req_op -> obl_inFix61 presence ->
    (key_class < 1 \/ key_class > 4 \/ lock_state < 0 \/ lock_state > 4 \/ afu < 0 \/ afu > 1 \/ auth_ok < 0
    \/ auth_ok > 1 \/ caller_dom < 1 \/ caller_dom > 4503599627370495 \/ key_owner < 0
    \/ key_owner > 4503599627370495 \/ cap_active < 0 \/ cap_active > 1 \/ anc_alive < 0 \/ anc_alive > 1
    \/ cap_boot < 1 \/ cap_boot > 4503599627370495 \/ live_boot < 1 \/ live_boot > 4503599627370495 \/ cap_owner < 1
    \/ cap_owner > 4503599627370495 \/ cap_gen < 1 \/ cap_gen > 4503599627370495 \/ caller_gen < 1
    \/ caller_gen > 4503599627370495 \/ cap_slot_ep < 1 \/ cap_slot_ep > 4503599627370495 \/ live_slot_ep < 1
    \/ live_slot_ep > 4503599627370495 \/ cap_classes < 0 \/ cap_classes > 7 \/ cap_ops < 0 \/ cap_ops > 63
    \/ req_op < 1 \/ req_op > 32 \/ presence < 0 \/ presence > 1) -> os_boot_access_os_ba_ks_use_ok_typed key_class
    lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen
    cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence = false) /\ (forall fails max_fails now last_fail
    base cap wipe : Int, obl_inFix61 fails -> obl_inFix61 max_fails -> obl_inFix61 now -> obl_inFix61 last_fail -> obl_inFix61 base ->
    obl_inFix61 cap -> obl_inFix61 wipe -> (fails < 0 \/ fails > 4503599627370495 \/ max_fails < 1 \/ max_fails > 1024
    \/ now < 1 \/ now > 4503599627370495 \/ last_fail < 0 \/ last_fail > 4503599627370495 \/ base < 1
    \/ base > 4294967295 \/ cap < 1 \/ cap > 4294967295 \/ wipe < 0 \/ wipe > 1 \/ last_fail > now
    \/ (fails >= 1 /\ last_fail < 1) \/ base > cap) -> os_boot_access_os_ba_unlock_gate_typed fails max_fails now
    last_fail base cap wipe = -1) /\ (forall rec_gen cur_eq pend_eq hw_gen : Int, obl_inFix61 rec_gen ->
    obl_inFix61 cur_eq -> obl_inFix61 pend_eq -> obl_inFix61 hw_gen -> (rec_gen < 0 \/ rec_gen > 4503599627370495 \/ cur_eq < 0
    \/ cur_eq > 1 \/ pend_eq < 0 \/ pend_eq > 1 \/ hw_gen < 0 \/ hw_gen > 4503599627370495) ->
    os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = -1) /\ (forall code : Int,
    obl_inFix61 code -> (code < 0 \/ code > 6) -> os_boot_access_os_ba_tier_bit_typed code = -1) :=
  OsBootAccessSafety.B0_deny_by_default

theorem Obl_B1_release_admission
    (n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class
     dev_class rel_tier dev_tier rel_min_s1 s1_ver : Int)
    (h1 : obl_inFix61 n_valid) (h2 : obl_inFix61 thr) (h3 : obl_inFix61 rotating) (h4 : obl_inFix61 n_cur) (h5 : obl_inFix61 thr_cur)
    (h6 : obl_inFix61 rel_kind) (h7 : obl_inFix61 want_kind) (h8 : obl_inFix61 rel_epoch) (h9 : obl_inFix61 eff_epoch)
    (h10 : obl_inFix61 rel_svn) (h11 : obl_inFix61 floor) (h12 : obl_inFix61 max_svn) (h13 : obl_inFix61 rel_class)
    (h14 : obl_inFix61 dev_class) (h15 : obl_inFix61 rel_tier) (h16 : obl_inFix61 dev_tier) (h17 : obl_inFix61 rel_min_s1)
    (h18 : obl_inFix61 s1_ver)
    (hok : os_boot_access_os_ba_release_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch
             eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver = true) :
    1 <= thr /\ thr <= n_valid /\
    ((rotating = 1 /\ 1 <= thr_cur /\ thr_cur <= n_cur) \/ (rotating = 0 /\ n_cur = 0 /\ thr_cur = 0)) /\
    rel_kind = want_kind /\ rel_epoch = eff_epoch /\ eff_epoch >= 1 /\ floor <= rel_svn /\ rel_svn <= max_svn /\
    rel_class = dev_class /\ rel_tier = dev_tier /\ rel_min_s1 <= s1_ver :=
  OsBootAccessSafety.B1_release_admission n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 hok

theorem Obl_B2_update_newer_and_schema
    (n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class
     dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema : Int)
    (h1 : obl_inFix61 n_valid) (h2 : obl_inFix61 thr) (h3 : obl_inFix61 rotating) (h4 : obl_inFix61 n_cur) (h5 : obl_inFix61 thr_cur)
    (h6 : obl_inFix61 rel_kind) (h7 : obl_inFix61 want_kind) (h8 : obl_inFix61 rel_epoch) (h9 : obl_inFix61 eff_epoch)
    (h10 : obl_inFix61 rel_svn) (h11 : obl_inFix61 floor) (h12 : obl_inFix61 max_svn) (h13 : obl_inFix61 rel_class)
    (h14 : obl_inFix61 dev_class) (h15 : obl_inFix61 rel_tier) (h16 : obl_inFix61 dev_tier) (h17 : obl_inFix61 rel_min_s1)
    (h18 : obl_inFix61 s1_ver) (h19 : obl_inFix61 rel_seq) (h20 : obl_inFix61 run_seq) (h21 : obl_inFix61 run_svn)
    (h22 : obl_inFix61 rel_schema) (h23 : obl_inFix61 run_schema)
    (hok : os_boot_access_os_ba_update_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch
             eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver
             rel_seq run_seq run_svn rel_schema run_schema = true) :
    os_boot_access_os_ba_release_admit_core_typed n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch
      eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver = true /\
    run_seq < rel_seq /\ run_svn <= rel_svn /\ run_schema <= rel_schema /\
    (rel_schema > run_schema -> rel_svn > run_svn) :=
  OsBootAccessSafety.B2_update_newer_and_schema n_valid thr rotating n_cur thr_cur rel_kind want_kind rel_epoch eff_epoch rel_svn floor max_svn rel_class dev_class rel_tier dev_tier rel_min_s1 s1_ver rel_seq run_seq run_svn rel_schema run_schema h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 hok

theorem Obl_B3_choice_sound
    (force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b : Int)
    (h0 : obl_inFix61 force_rec) (h1 : obl_inFix61 active) (h2 : obl_inFix61 st_a) (h3 : obl_inFix61 tr_a) (h4 : obl_inFix61 ok_a)
    (h5 : obl_inFix61 st_b) (h6 : obl_inFix61 tr_b) (h7 : obl_inFix61 ok_b) (h8 : obl_inFix61 rec_pref) (h9 : obl_inFix61 rok_a)
    (h10 : obl_inFix61 rok_b) :
    (os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 0 ->
      force_rec = 0 /\ os_boot_access_os_ba_slot_bootable_typed st_a tr_a ok_a = true) /\
    (os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 1 ->
      force_rec = 0 /\ os_boot_access_os_ba_slot_bootable_typed st_b tr_b ok_b = true) /\
    (os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 2 ->
      rok_a = 1) /\
    (os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 3 ->
      rok_b = 1) /\
    (os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 4 ->
      rok_a = 0 /\ rok_b = 0) :=
  OsBootAccessSafety.B3_choice_sound force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10

theorem Obl_B4_tries_bounded (st_a tr_a st_b tr_b active : Int) (envs : List BootEnv)
    (hs : 0 <= st_a /\ st_a <= 3 /\ 0 <= st_b /\ st_b <= 3 /\ 0 <= active /\ active <= 1)
    (ha : 0 <= tr_a /\ tr_a <= 7) (hb : 0 <= tr_b /\ tr_b <= 7) (he : forall e, e ∈ envs -> obl_EnvOk e) :
    (envs.foldl obl_trStep (TrSt.mk st_a tr_a st_b tr_b active 0 0)).ha <= tr_a /\
    (envs.foldl obl_trStep (TrSt.mk st_a tr_a st_b tr_b active 0 0)).hb <= tr_b :=
  OsBootAccessSafety.B4_tries_bounded st_a tr_a st_b tr_b active envs hs ha hb he

theorem Obl_B5_active_preferred
    (force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b : Int)
    (h0 : obl_inFix61 force_rec) (h1 : obl_inFix61 active) (h2 : obl_inFix61 st_a) (h3 : obl_inFix61 tr_a) (h4 : obl_inFix61 ok_a)
    (h5 : obl_inFix61 st_b) (h6 : obl_inFix61 tr_b) (h7 : obl_inFix61 ok_b) (h8 : obl_inFix61 rec_pref) (h9 : obl_inFix61 rok_a)
    (h10 : obl_inFix61 rok_b)
    (hv : 0 <= force_rec /\ force_rec <= 1 /\ 0 <= active /\ active <= 1 /\ 0 <= st_a /\ st_a <= 3 /\
      0 <= tr_a /\ tr_a <= 7 /\ 0 <= ok_a /\ ok_a <= 1 /\ 0 <= st_b /\ st_b <= 3 /\ 0 <= tr_b /\ tr_b <= 7 /\
      0 <= ok_b /\ ok_b <= 1 /\ 0 <= rec_pref /\ rec_pref <= 1 /\ 0 <= rok_a /\ rok_a <= 1 /\
      0 <= rok_b /\ rok_b <= 1)
    (hf : force_rec = 0) :
    (active = 0 -> os_boot_access_os_ba_slot_bootable_typed st_a tr_a ok_a = true ->
      os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 0) /\
    (active = 1 -> os_boot_access_os_ba_slot_bootable_typed st_b tr_b ok_b = true ->
      os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 1) :=
  OsBootAccessSafety.B5_active_preferred force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 hv hf

theorem Obl_B6_fallback_complete
    (force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b : Int)
    (h0 : obl_inFix61 force_rec) (h1 : obl_inFix61 active) (h2 : obl_inFix61 st_a) (h3 : obl_inFix61 tr_a) (h4 : obl_inFix61 ok_a)
    (h5 : obl_inFix61 st_b) (h6 : obl_inFix61 tr_b) (h7 : obl_inFix61 ok_b) (h8 : obl_inFix61 rec_pref) (h9 : obl_inFix61 rok_a)
    (h10 : obl_inFix61 rok_b)
    (hv : 0 <= force_rec /\ force_rec <= 1 /\ 0 <= active /\ active <= 1 /\ 0 <= st_a /\ st_a <= 3 /\
      0 <= tr_a /\ tr_a <= 7 /\ 0 <= ok_a /\ ok_a <= 1 /\ 0 <= st_b /\ st_b <= 3 /\ 0 <= tr_b /\ tr_b <= 7 /\
      0 <= ok_b /\ ok_b <= 1 /\ 0 <= rec_pref /\ rec_pref <= 1 /\ 0 <= rok_a /\ rok_a <= 1 /\
      0 <= rok_b /\ rok_b <= 1) :
    (force_rec = 0 -> active = 0 -> os_boot_access_os_ba_slot_bootable_typed st_a tr_a ok_a = false ->
      os_boot_access_os_ba_slot_bootable_typed st_b tr_b ok_b = true ->
      os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 1) /\
    (force_rec = 0 -> active = 1 -> os_boot_access_os_ba_slot_bootable_typed st_b tr_b ok_b = false ->
      os_boot_access_os_ba_slot_bootable_typed st_a tr_a ok_a = true ->
      os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 0) /\
    ((force_rec = 1 \/ (os_boot_access_os_ba_slot_bootable_typed st_a tr_a ok_a = false /\
        os_boot_access_os_ba_slot_bootable_typed st_b tr_b ok_b = false)) ->
      (rec_pref = 0 -> rok_a = 1 ->
        os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 2) /\
      (rec_pref = 0 -> rok_a = 0 -> rok_b = 1 ->
        os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 3) /\
      (rec_pref = 1 -> rok_b = 1 ->
        os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 3) /\
      (rec_pref = 1 -> rok_b = 0 -> rok_a = 1 ->
        os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 2) /\
      (rok_a = 0 -> rok_b = 0 ->
        os_boot_access_os_ba_slot_choice_typed force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b = 4)) :=
  OsBootAccessSafety.B6_fallback_complete force_rec active st_a tr_a ok_a st_b tr_b ok_b rec_pref rok_a rok_b h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 hv

theorem Obl_B7_bad_only_failed_trial (st tr ok : Int) (h0 : obl_inFix61 st) (h1 : obl_inFix61 tr) (h2 : obl_inFix61 ok) :
    (os_boot_access_os_ba_slot_mark_bad_typed st tr ok = true ->
      st = 1 /\ os_boot_access_os_ba_slot_bootable_typed st tr ok = false) /\
    (st = 2 -> os_boot_access_os_ba_slot_mark_bad_typed st tr ok = false) :=
  OsBootAccessSafety.B7_bad_only_failed_trial st tr ok h0 h1 h2

theorem Obl_B8_health (st_run n_crit n_ready exits_since now ready_since settle_ms : Int)
    (h0 : obl_inFix61 st_run) (h1 : obl_inFix61 n_crit) (h2 : obl_inFix61 n_ready) (h3 : obl_inFix61 exits_since)
    (h4 : obl_inFix61 now) (h5 : obl_inFix61 ready_since) (h6 : obl_inFix61 settle_ms)
    (hok : os_boot_access_os_ba_confirm_ok_typed st_run n_crit n_ready exits_since now ready_since settle_ms = true) :
    n_crit >= 1 /\ n_ready = n_crit /\ exits_since = 0 /\ now - ready_since >= settle_ms :=
  OsBootAccessSafety.B8_health st_run n_crit n_ready exits_since now ready_since settle_ms h0 h1 h2 h3 h4 h5 h6 hok

theorem Obl_B9_floor (floor healthy writable run_svn max_svn : Int)
    (h0 : obl_inFix61 floor) (h1 : obl_inFix61 healthy) (h2 : obl_inFix61 writable) (h3 : obl_inFix61 run_svn)
    (h4 : obl_inFix61 max_svn)
    (hv : 0 <= floor /\ floor <= max_svn /\ 1 <= max_svn /\ max_svn <= 4294967295 /\ 1 <= run_svn /\
      run_svn <= max_svn /\ 0 <= healthy /\ healthy <= 1 /\ 0 <= writable /\ writable <= 1) :
    os_boot_access_os_ba_floor_next_typed floor healthy writable run_svn max_svn >= floor /\
    (os_boot_access_os_ba_floor_next_typed floor healthy writable run_svn max_svn > floor ->
      healthy = 1 /\ writable = 1 /\ os_boot_access_os_ba_floor_next_typed floor healthy writable run_svn max_svn = run_svn /\
      run_svn <= max_svn) :=
  OsBootAccessSafety.B9_floor floor healthy writable run_svn max_svn h0 h1 h2 h3 h4 hv

theorem Obl_B10_rotation (n_old thr_old n_new thr_new new_epoch hw_epoch max_epoch new_class dev_class bind_ok
     pin_eq : Int)
    (h0 : obl_inFix61 n_old) (h1 : obl_inFix61 thr_old) (h2 : obl_inFix61 n_new) (h3 : obl_inFix61 thr_new)
    (h4 : obl_inFix61 new_epoch) (h5 : obl_inFix61 hw_epoch) (h6 : obl_inFix61 max_epoch) (h7 : obl_inFix61 new_class)
    (h8 : obl_inFix61 dev_class) (h9 : obl_inFix61 bind_ok) (h10 : obl_inFix61 pin_eq)
    (hok : os_boot_access_os_ba_rotate_ok_typed n_old thr_old n_new thr_new new_epoch hw_epoch max_epoch new_class dev_class
             bind_ok pin_eq = true) :
    1 <= thr_old /\ thr_old <= n_old /\ 1 <= thr_new /\ thr_new <= n_new /\ new_epoch = hw_epoch + 1 /\
    new_epoch <= max_epoch /\ new_class = dev_class /\ bind_ok = 1 /\ pin_eq = 1 :=
  OsBootAccessSafety.B10_rotation n_old thr_old n_new thr_new new_epoch hw_epoch max_epoch new_class dev_class bind_ok pin_eq h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 hok

theorem Obl_B11_fs_grant (role req_kind req_ops req_types req_sinks req_meta req_max_cls ceil_kinds ceil_ops
     ceil_types ceil_sinks ceil_meta ceil_max_cls consent_ops consent_sinks granted_ops granted_sinks
     untrusted : Int)
    (h0 : obl_inFix61 role) (h1 : obl_inFix61 req_kind) (h2 : obl_inFix61 req_ops) (h3 : obl_inFix61 req_types)
    (h4 : obl_inFix61 req_sinks) (h5 : obl_inFix61 req_meta) (h6 : obl_inFix61 req_max_cls) (h7 : obl_inFix61 ceil_kinds)
    (h8 : obl_inFix61 ceil_ops) (h9 : obl_inFix61 ceil_types) (h10 : obl_inFix61 ceil_sinks) (h11 : obl_inFix61 ceil_meta)
    (h12 : obl_inFix61 ceil_max_cls) (h13 : obl_inFix61 consent_ops) (h14 : obl_inFix61 consent_sinks)
    (h15 : obl_inFix61 granted_ops) (h16 : obl_inFix61 granted_sinks) (h17 : obl_inFix61 untrusted)
    (hok : os_boot_access_os_ba_fs_grant_ok_typed role req_kind req_ops req_types req_sinks req_meta req_max_cls ceil_kinds
             ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls consent_ops consent_sinks granted_ops
             granted_sinks untrusted = true) :
    ((req_kind = 0 /\ aFxAndInt ceil_kinds 1 = 1) \/ (req_kind = 1 /\ aFxAndInt ceil_kinds 2 = 2)) /\
    aFxAndInt req_ops ceil_ops = req_ops /\ aFxAndInt req_types ceil_types = req_types /\
    aFxAndInt req_sinks ceil_sinks = req_sinks /\ aFxAndInt req_meta ceil_meta = req_meta /\
    req_max_cls <= ceil_max_cls /\ aFxAndInt req_meta 4 = 0 /\
    (aFxAndInt req_meta 1 = 1 -> role = 1) /\
    aFxAndInt (aFxAndInt req_ops consent_ops) granted_ops = aFxAndInt req_ops consent_ops /\
    aFxAndInt (aFxAndInt req_sinks consent_sinks) granted_sinks = aFxAndInt req_sinks consent_sinks /\
    (untrusted = 1 ->
      role = 2 /\ req_meta = 0 /\ aFxAndInt req_sinks 48 = 0 /\ aFxAndInt req_ops 14 = 0) :=
  OsBootAccessSafety.B11_fs_grant role req_kind req_ops req_types req_sinks req_meta req_max_cls ceil_kinds ceil_ops ceil_types ceil_sinks ceil_meta ceil_max_cls consent_ops consent_sinks granted_ops granted_sinks untrusted h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 hok

theorem Obl_B12_net_grant (req_ops req_sinks req_zones req_schemes req_tls req_kex req_pmin req_pmax req_conns
     req_redir req_req req_resp req_flow ceil_ops ceil_sinks ceil_zones ceil_schemes ceil_tls ceil_kex ceil_pmin
     ceil_pmax ceil_conns ceil_redir ceil_req ceil_resp ceil_flow ceil_meta str_ok exact_host consent_needed
     consented untrusted : Int)
    (h0 : obl_inFix61 req_ops) (h1 : obl_inFix61 req_sinks) (h2 : obl_inFix61 req_zones) (h3 : obl_inFix61 req_schemes)
    (h4 : obl_inFix61 req_tls) (h5 : obl_inFix61 req_kex) (h6 : obl_inFix61 req_pmin) (h7 : obl_inFix61 req_pmax)
    (h8 : obl_inFix61 req_conns) (h9 : obl_inFix61 req_redir) (h10 : obl_inFix61 req_req) (h11 : obl_inFix61 req_resp)
    (h12 : obl_inFix61 req_flow) (h13 : obl_inFix61 ceil_ops) (h14 : obl_inFix61 ceil_sinks) (h15 : obl_inFix61 ceil_zones)
    (h16 : obl_inFix61 ceil_schemes) (h17 : obl_inFix61 ceil_tls) (h18 : obl_inFix61 ceil_kex) (h19 : obl_inFix61 ceil_pmin)
    (h20 : obl_inFix61 ceil_pmax) (h21 : obl_inFix61 ceil_conns) (h22 : obl_inFix61 ceil_redir) (h23 : obl_inFix61 ceil_req)
    (h24 : obl_inFix61 ceil_resp) (h25 : obl_inFix61 ceil_flow) (h26 : obl_inFix61 ceil_meta) (h27 : obl_inFix61 str_ok)
    (h28 : obl_inFix61 exact_host) (h29 : obl_inFix61 consent_needed) (h30 : obl_inFix61 consented) (h31 : obl_inFix61 untrusted)
    (hok : os_boot_access_os_ba_net_grant_ok_typed req_ops req_sinks req_zones req_schemes req_tls req_kex req_pmin req_pmax
             req_conns req_redir req_req req_resp req_flow ceil_ops ceil_sinks ceil_zones ceil_schemes ceil_tls
             ceil_kex ceil_pmin ceil_pmax ceil_conns ceil_redir ceil_req ceil_resp ceil_flow ceil_meta str_ok
             exact_host consent_needed consented untrusted = true) :
    (aFxAndInt req_ops ceil_ops = req_ops /\ aFxAndInt req_zones ceil_zones = req_zones /\
     aFxAndInt req_schemes ceil_schemes = req_schemes /\ req_sinks = 16 /\ ceil_sinks = 16 /\
     ceil_pmin <= req_pmin /\ req_pmin <= req_pmax /\ req_pmax <= ceil_pmax /\ req_conns <= ceil_conns /\
     req_redir <= ceil_redir /\ req_req <= ceil_req /\ req_resp <= ceil_resp) /\
    (aFxAndInt ceil_zones 1 = 0 /\ aFxAndInt ceil_schemes 6 = 0 /\
     (ceil_tls = 0 -> aFxAndInt ceil_schemes 7 = 0 /\ aFxAndInt ceil_zones 4 = 0 /\ ceil_kex = 0) /\
     (ceil_tls >= 1 -> aFxAndInt ceil_schemes 56 = 0) /\
     (ceil_flow = 0 <-> aFxAndInt ceil_ops 2 = 0) /\
     (aFxAndInt ceil_ops 2 = 2 -> ceil_schemes = 1 /\ ceil_redir = 0 /\ ceil_zones = 4)) /\
    (1 <= req_schemes /\ req_schemes <= 63 /\ 0 <= req_tls /\ req_tls <= 3 /\
     (req_tls = 0 -> aFxAndInt req_schemes 7 = 0) /\ (req_tls >= 1 -> aFxAndInt req_schemes 56 = 0) /\
     (aFxAndInt req_schemes 56 = 0 \/ aFxAndInt req_zones 4 = 0)) /\
    (req_tls = ceil_tls /\ req_kex = ceil_kex /\ req_flow = ceil_flow /\ str_ok = 1) /\
    ((req_flow = 0 <-> aFxAndInt req_ops 2 = 0) /\
     (aFxAndInt req_ops 2 = 2 -> req_schemes = 1 /\ req_redir = 0 /\ req_zones = 4)) /\
    exact_host = 1 /\ aFxAndInt ceil_meta 1 = 1 /\ (consent_needed = 1 -> consented = 1) /\
    (untrusted = 1 -> req_ops = 1 /\ req_zones = 4 /\ req_sinks = 16 /\ req_tls >= 1) :=
  OsBootAccessSafety.B12_net_grant req_ops req_sinks req_zones req_schemes req_tls req_kex req_pmin req_pmax req_conns req_redir req_req req_resp req_flow ceil_ops ceil_sinks ceil_zones ceil_schemes ceil_tls ceil_kex ceil_pmin ceil_pmax ceil_conns ceil_redir ceil_req ceil_resp ceil_flow ceil_meta str_ok exact_host consent_needed consented untrusted h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 h24 h25 h26 h27 h28 h29 h30 h31 hok

theorem Obl_B13_install_policy (sig_pol n_store thr_store n_pub thr_pub has_row row_state row_class pin_present
     pub_present pub_equal rotation_ok app_svn app_floor max_app_svn min_os_svn os_svn tier_code tier_mask
     arch_bit entry_mask ceil_ok trust_class install_classes : Int)
    (h0 : obl_inFix61 sig_pol) (h1 : obl_inFix61 n_store) (h2 : obl_inFix61 thr_store) (h3 : obl_inFix61 n_pub)
    (h4 : obl_inFix61 thr_pub) (h5 : obl_inFix61 has_row) (h6 : obl_inFix61 row_state) (h7 : obl_inFix61 row_class)
    (h8 : obl_inFix61 pin_present) (h9 : obl_inFix61 pub_present) (h10 : obl_inFix61 pub_equal) (h11 : obl_inFix61 rotation_ok)
    (h12 : obl_inFix61 app_svn) (h13 : obl_inFix61 app_floor) (h14 : obl_inFix61 max_app_svn) (h15 : obl_inFix61 min_os_svn)
    (h16 : obl_inFix61 os_svn) (h17 : obl_inFix61 tier_code) (h18 : obl_inFix61 tier_mask) (h19 : obl_inFix61 arch_bit)
    (h20 : obl_inFix61 entry_mask) (h21 : obl_inFix61 ceil_ok) (h22 : obl_inFix61 trust_class)
    (h23 : obl_inFix61 install_classes)
    (hok : os_boot_access_os_ba_install_admit_core_typed sig_pol n_store thr_store n_pub thr_pub has_row row_state row_class
             pin_present pub_present pub_equal rotation_ok app_svn app_floor max_app_svn min_os_svn os_svn
             tier_code tier_mask arch_bit entry_mask ceil_ok trust_class install_classes = true) :
    (sig_pol = 1 \/ sig_pol = 3) /\ 1 <= thr_store /\ thr_store <= n_store /\
    (aFxAndInt sig_pol 2 = 2 -> 1 <= thr_pub /\ thr_pub <= n_pub) /\
    (trust_class = 2 \/ trust_class = 8) /\ aFxAndInt trust_class install_classes = trust_class /\
    (has_row = 1 ->
      (row_state = 2 \/ row_state = 5) /\ row_class = trust_class /\
      (pin_present = 1 -> pub_present = 1 /\ (pub_equal = 1 \/ rotation_ok = 1)) /\ app_floor <= app_svn) :=
  OsBootAccessSafety.B13_install_policy sig_pol n_store thr_store n_pub thr_pub has_row row_state row_class pin_present pub_present pub_equal rotation_ok app_svn app_floor max_app_svn min_os_svn os_svn tier_code tier_mask arch_bit entry_mask ceil_ok trust_class install_classes h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 h19 h20 h21 h22 h23 hok

theorem Obl_B14_launch (digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit
     entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class
     install_classes : Int)
    (h0 : obl_inFix61 digest_ok) (h1 : obl_inFix61 cid_ok) (h2 : obl_inFix61 signer_ok) (h3 : obl_inFix61 reg_state)
    (h4 : obl_inFix61 app_svn) (h5 : obl_inFix61 app_floor) (h6 : obl_inFix61 min_os_svn) (h7 : obl_inFix61 os_svn)
    (h8 : obl_inFix61 arch_bit) (h9 : obl_inFix61 entry_mask) (h10 : obl_inFix61 iso) (h11 : obl_inFix61 sip_verified)
    (h12 : obl_inFix61 quarantined) (h13 : obl_inFix61 scope) (h14 : obl_inFix61 lock_state) (h15 : obl_inFix61 tier_code)
    (h16 : obl_inFix61 tier_mask) (h17 : obl_inFix61 trust_class) (h18 : obl_inFix61 install_classes)
    (hok : os_boot_access_os_ba_launch_ok_typed digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn
             arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class
             install_classes = true) :
    digest_ok = 1 /\ cid_ok = 1 /\ signer_ok = 1 /\ reg_state = 2 /\ app_floor <= app_svn /\
    min_os_svn <= os_svn /\ quarantined = 0 /\ (iso = 2 -> sip_verified = 1) /\ (scope = 1 -> lock_state = 1) /\
    os_boot_access_os_ba_tier_bit_typed tier_code > 0 /\ Not (aFxAndInt tier_mask (os_boot_access_os_ba_tier_bit_typed tier_code) = 0) /\
    (arch_bit = 1 \/ arch_bit = 2 \/ arch_bit = 4 \/ arch_bit = 8 \/ arch_bit = 16) /\
    aFxAndInt arch_bit entry_mask = arch_bit /\
    (Not (trust_class = 1) -> aFxAndInt trust_class install_classes = trust_class) :=
  OsBootAccessSafety.B14_launch digest_ok cid_ok signer_ok reg_state app_svn app_floor min_os_svn os_svn arch_bit entry_mask iso sip_verified quarantined scope lock_state tier_code tier_mask trust_class install_classes h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 hok

theorem Obl_B15_app_ids_never_reused (cands : List Int) (hwm0 : Int) (h0 : 63 <= hwm0) (h1 : hwm0 <= 1048574)
    (hc : forall c, c ∈ cands -> obl_inFix61 c) :
    List.Pairwise (fun a b => a > b) (cands.foldl obl_allocStep (hwm0, [])).2 /\
    (forall x, x ∈ (cands.foldl obl_allocStep (hwm0, [])).2 -> 64 <= x /\ x <= 1048575) :=
  OsBootAccessSafety.B15_app_ids_never_reused cands hwm0 h0 h1 hc

theorem Obl_B16_restart_and_quarantine (policy crit trial win maxr t0 : Int) (evs : List (Int × Int))
    (hp : 0 <= policy /\ policy <= 2) (hcr : 0 <= crit /\ crit <= 1) (htr : 0 <= trial /\ trial <= 1)
    (hw : 1 <= win /\ win <= 4294967295) (hm : 0 <= maxr /\ maxr <= 1000) (hok : obl_EvsOk 1 evs) :
    ((evs.foldl (obl_rwStep policy crit trial win maxr t0) (RwSt.mk 0 0 0 0 0 1)).r <= maxr /\
     (evs.foldl (obl_rwStep policy crit trial win maxr t0) (RwSt.mk 0 0 0 0 0 1)).c <= 2 * maxr) /\
    (forall exit_kind n_after : Int, obl_inFix61 exit_kind -> obl_inFix61 n_after -> 0 <= exit_kind -> exit_kind <= 4 ->
      1 <= n_after -> n_after <= 65535 -> (policy = 1 \/ policy = 2) -> Not (exit_kind = 0) -> n_after > maxr ->
      (os_boot_access_os_ba_restart_action_typed policy exit_kind crit trial n_after maxr = 2 \/
       os_boot_access_os_ba_restart_action_typed policy exit_kind crit trial n_after maxr = 3)) /\
    (forall state event act : Int, obl_inFix61 state -> obl_inFix61 event -> obl_inFix61 act ->
      (state = 4 -> Not (os_boot_access_os_ba_svc_step_typed state event act = -1) ->
        Not (os_boot_access_os_ba_svc_step_typed state event act = 4) ->
        (event = 6 /\ os_boot_access_os_ba_svc_step_typed state event act = 0) \/
        (event = 7 /\ os_boot_access_os_ba_svc_step_typed state event act = 5)) /\
      (state = 5 -> 1 <= event -> event <= 7 -> 0 <= act -> act <= 3 ->
        os_boot_access_os_ba_svc_step_typed state event act = 5) /\
      (os_boot_access_os_ba_svc_step_typed state event act = 2 -> Not (state = 2) -> state = 1 /\ event = 2)) :=
  OsBootAccessSafety.B16_restart_and_quarantine policy crit trial win maxr t0 evs hp hcr htr hw hm (Eq.mp (obl_EvsOk_eq 1 evs) hok)

theorem Obl_B17_backoff (attempt base cap : Int) (h0 : obl_inFix61 attempt) (h1 : obl_inFix61 base) (h2 : obl_inFix61 cap)
    (hv : 0 <= attempt /\ attempt <= 65535 /\ 1 <= base /\ base <= cap /\ cap <= 4294967295) :
    base <= os_boot_access_os_ba_backoff_ms_typed attempt base cap /\ os_boot_access_os_ba_backoff_ms_typed attempt base cap <= cap /\
    os_boot_access_os_ba_backoff_ms_typed 0 base cap = base /\
    (forall a2 : Int, obl_inFix61 a2 -> attempt <= a2 -> a2 <= 65535 ->
       os_boot_access_os_ba_backoff_ms_typed attempt base cap <= os_boot_access_os_ba_backoff_ms_typed a2 base cap) :=
  OsBootAccessSafety.B17_backoff attempt base cap h0 h1 h2 hv

theorem Obl_B18_keystore_gate (key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot
     live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence : Int)
    (h0 : obl_inFix61 key_class) (h1 : obl_inFix61 lock_state) (h2 : obl_inFix61 afu) (h3 : obl_inFix61 auth_ok)
    (h4 : obl_inFix61 caller_dom) (h5 : obl_inFix61 key_owner) (h6 : obl_inFix61 cap_active) (h7 : obl_inFix61 anc_alive)
    (h8 : obl_inFix61 cap_boot) (h9 : obl_inFix61 live_boot) (h10 : obl_inFix61 cap_owner) (h11 : obl_inFix61 cap_gen)
    (h12 : obl_inFix61 caller_gen) (h13 : obl_inFix61 cap_slot_ep) (h14 : obl_inFix61 live_slot_ep)
    (h15 : obl_inFix61 cap_classes) (h16 : obl_inFix61 cap_ops) (h17 : obl_inFix61 req_op) (h18 : obl_inFix61 presence)
    (hok : os_boot_access_os_ba_ks_use_ok_typed key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive
             cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op
             presence = true) :
    cap_active = 1 /\ anc_alive = 1 /\ auth_ok = 1 /\ cap_boot = live_boot /\ cap_owner = caller_dom /\
    cap_gen = caller_gen /\ cap_slot_ep = live_slot_ep /\
    (key_class = 1 \/ key_class = 2 \/ key_class = 4) /\ aFxAndInt key_class cap_classes = key_class /\
    (req_op = 1 \/ req_op = 2 \/ req_op = 4 \/ req_op = 8 \/ req_op = 16 \/ req_op = 32) /\
    aFxAndInt req_op cap_ops = req_op /\ (key_class = 2 -> afu = 1) /\ (key_class = 4 -> lock_state = 1) /\
    (key_owner = caller_dom \/ (key_owner = 0 /\ (caller_dom = 1 \/ caller_dom = 2))) /\
    ((req_op = 8 \/ req_op = 16) -> (caller_dom = 1 \/ caller_dom = 2)) /\
    (req_op = 32 -> caller_dom = 1 /\ presence = 1) :=
  OsBootAccessSafety.B18_keystore_gate key_class lock_state afu auth_ok caller_dom key_owner cap_active anc_alive cap_boot live_boot cap_owner cap_gen caller_gen cap_slot_ep live_slot_ep cap_classes cap_ops req_op presence h0 h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 h15 h16 h17 h18 hok

theorem Obl_B19_unlock_gate (fails max_fails now last_fail base cap wipe : Int)
    (h0 : obl_inFix61 fails) (h1 : obl_inFix61 max_fails) (h2 : obl_inFix61 now) (h3 : obl_inFix61 last_fail)
    (h4 : obl_inFix61 base) (h5 : obl_inFix61 cap) (h6 : obl_inFix61 wipe)
    (hv : 0 <= fails /\ fails <= 4503599627370495 /\ 1 <= max_fails /\ max_fails <= 1024 /\ 1 <= now /\
      now <= 4503599627370495 /\ 0 <= last_fail /\ last_fail <= now /\ 1 <= base /\ base <= cap /\
      cap <= 4294967295 /\ 0 <= wipe /\ wipe <= 1 /\ (fails >= 1 -> last_fail >= 1)) :
    (os_boot_access_os_ba_unlock_gate_typed fails max_fails now last_fail base cap wipe = 0 ->
      fails < max_fails /\ (fails >= 1 -> now - last_fail >= os_boot_access_os_ba_backoff_ms_typed (fails - 1) base cap)) /\
    (fails >= max_fails ->
      ((wipe = 1 /\ os_boot_access_os_ba_unlock_gate_typed fails max_fails now last_fail base cap wipe = 3) \/
       (wipe = 0 /\ os_boot_access_os_ba_unlock_gate_typed fails max_fails now last_fail base cap wipe = 2))) :=
  OsBootAccessSafety.B19_unlock_gate fails max_fails now last_fail base cap wipe h0 h1 h2 h3 h4 h5 h6 hv

theorem Obl_B20_freshness (rec_gen cur_eq pend_eq hw_gen : Int)
    (h0 : obl_inFix61 rec_gen) (h1 : obl_inFix61 cur_eq) (h2 : obl_inFix61 pend_eq) (h3 : obl_inFix61 hw_gen) :
    (os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = 0 -> rec_gen = hw_gen /\ cur_eq = 1) /\
    (os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = 1 ->
      hw_gen < 4503599627370495 /\ rec_gen = hw_gen + 1 /\ pend_eq = 1) /\
    (rec_gen < hw_gen -> os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = -1) /\
    (rec_gen = hw_gen -> cur_eq = 0 -> os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = -1) /\
    (rec_gen = hw_gen + 1 -> pend_eq = 0 -> os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = -1) /\
    (rec_gen >= hw_gen + 2 -> os_boot_access_os_ba_fresh_accept_typed rec_gen cur_eq pend_eq hw_gen = -1) :=
  OsBootAccessSafety.B20_freshness rec_gen cur_eq pend_eq hw_gen h0 h1 h2 h3

theorem Obl_B21_tier_bit :
    (forall c : Int, 0 <= c -> c <= 6 ->
      os_boot_access_os_ba_tier_bit_typed c = 1 \/ os_boot_access_os_ba_tier_bit_typed c = 2 \/ os_boot_access_os_ba_tier_bit_typed c = 4 \/
      os_boot_access_os_ba_tier_bit_typed c = 8 \/ os_boot_access_os_ba_tier_bit_typed c = 16 \/ os_boot_access_os_ba_tier_bit_typed c = 32 \/
      os_boot_access_os_ba_tier_bit_typed c = 64) /\
    (forall c1 c2 : Int, 0 <= c1 -> c1 <= 6 -> 0 <= c2 -> c2 <= 6 ->
      os_boot_access_os_ba_tier_bit_typed c1 = os_boot_access_os_ba_tier_bit_typed c2 -> c1 = c2) /\
    (forall v : Int, (v = 1 \/ v = 2 \/ v = 4 \/ v = 8 \/ v = 16 \/ v = 32 \/ v = 64) ->
      exists c : Int, 0 <= c /\ c <= 6 /\ os_boot_access_os_ba_tier_bit_typed c = v) :=
  OsBootAccessSafety.B21_tier_bit

theorem Obl_B22_choice_calls_bounded (fr ac sa ta sb tb rp a b ra rb : Int) (envs : List LoopEnv)
    (h0 : obl_inFix61 fr) (h1 : obl_inFix61 ac) (h2 : obl_inFix61 sa) (h3 : obl_inFix61 ta) (h4 : obl_inFix61 sb)
    (h5 : obl_inFix61 tb) (h6 : obl_inFix61 rp) (ha : 0 <= a /\ a <= 1) (hb : 0 <= b /\ b <= 1)
    (hra : 0 <= ra /\ ra <= 1) (hrb : 0 <= rb /\ rb <= 1) :
    (obl_loopRun fr ac sa ta sb tb rp a b ra rb envs).1 <= 5 /\
    (obl_loopRun fr ac sa ta sb tb rp a b ra rb envs).2 <= 4 := by
  rw [obl_loopRun_eq]
  exact OsBootAccessSafety.B22_choice_calls_bounded fr ac sa ta sb tb rp a b ra rb envs h0 h1 h2 h3 h4 h5 h6 ha hb hra hrb

-- Every Appendix D and supplementary witness, restated at its exact statement and proved by the Safety theorem
-- of the same name (a Safety theorem of any other type fails here).

theorem Obl_D1_1 :
    os_boot_access_os_ba_valid_id_p_typed 1 = true :=
  OsBootAccessSafety.D1_1
theorem Obl_D1_2 :
    os_boot_access_os_ba_valid_id_p_typed 4503599627370495 = true :=
  OsBootAccessSafety.D1_2
theorem Obl_D1_3 :
    os_boot_access_os_ba_valid_id_p_typed 0 = false :=
  OsBootAccessSafety.D1_3
theorem Obl_D1_4 :
    os_boot_access_os_ba_valid_id_p_typed 4503599627370496 = false :=
  OsBootAccessSafety.D1_4
theorem Obl_D2_1 :
    os_boot_access_os_ba_valid_ctr_p_typed 0 = true :=
  OsBootAccessSafety.D2_1
theorem Obl_D2_2 :
    os_boot_access_os_ba_valid_ctr_p_typed 4503599627370495 = true :=
  OsBootAccessSafety.D2_2
theorem Obl_D2_3 :
    os_boot_access_os_ba_valid_ctr_p_typed (-1) = false :=
  OsBootAccessSafety.D2_3
theorem Obl_D3_1 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 0 0 0 1 1 1 1 1 1 64 1 1 1 1 1 1 = true :=
  OsBootAccessSafety.D3_1
theorem Obl_D3_2 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 0 0 0 1 1 1 1 1 2 64 1 1 1 1 1 1 = false :=
  OsBootAccessSafety.D3_2
theorem Obl_D3_3 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 1 1 1 1 1 2 2 1 1 64 1 1 1 1 1 1 = true :=
  OsBootAccessSafety.D3_3
theorem Obl_D3_4 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 1 0 1 1 1 2 2 1 1 64 1 1 1 1 1 1 = false :=
  OsBootAccessSafety.D3_4
theorem Obl_D3_5 :
    os_boot_access_os_ba_release_admit_core_typed 1 0 0 0 0 1 1 1 1 1 1 64 1 1 1 1 1 1 = false :=
  OsBootAccessSafety.D3_5
theorem Obl_D3_6 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 0 0 0 1 2 1 1 1 1 64 1 1 1 1 1 1 = false :=
  OsBootAccessSafety.D3_6
theorem Obl_D3_7 :
    os_boot_access_os_ba_release_admit_core_typed 1 1 0 0 0 1 1 1 1 1 1 64 1 1 1 2 1 1 = false :=
  OsBootAccessSafety.D3_7
theorem Obl_D4_1 :
    os_boot_access_os_ba_update_admit_core_typed 1 1 0 0 0 1 1 1 1 1 1 64 1 1 1 1 1 1 2 1 1 1 1 = true :=
  OsBootAccessSafety.D4_1
theorem Obl_D4_2 :
    os_boot_access_os_ba_update_admit_core_typed 1 1 0 0 0 1 1 1 1 1 1 64 1 1 1 1 1 1 1 1 1 1 1 = false :=
  OsBootAccessSafety.D4_2
theorem Obl_D4_3 :
    os_boot_access_os_ba_update_admit_core_typed 1 1 0 0 0 1 1 1 1 2 1 64 1 1 1 1 1 1 2 1 1 2 1 = true :=
  OsBootAccessSafety.D4_3
theorem Obl_D4_4 :
    os_boot_access_os_ba_update_admit_core_typed 1 1 0 0 0 1 1 1 1 1 1 64 1 1 1 1 1 1 2 1 1 2 1 = false :=
  OsBootAccessSafety.D4_4
theorem Obl_D5_1 :
    os_boot_access_os_ba_slot_bootable_typed 2 3 1 = true :=
  OsBootAccessSafety.D5_1
theorem Obl_D5_2 :
    os_boot_access_os_ba_slot_bootable_typed 1 1 1 = true :=
  OsBootAccessSafety.D5_2
theorem Obl_D5_3 :
    os_boot_access_os_ba_slot_bootable_typed 2 3 0 = false :=
  OsBootAccessSafety.D5_3
theorem Obl_D5_4 :
    os_boot_access_os_ba_slot_bootable_typed 1 0 1 = false :=
  OsBootAccessSafety.D5_4
theorem Obl_D5_5 :
    os_boot_access_os_ba_slot_bootable_typed 3 3 1 = false :=
  OsBootAccessSafety.D5_5
theorem Obl_D6_1 :
    os_boot_access_os_ba_slot_choice_typed 0 0 2 3 1 0 0 0 0 1 1 = 0 :=
  OsBootAccessSafety.D6_1
theorem Obl_D6_2 :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 2 3 1 0 1 1 = 1 :=
  OsBootAccessSafety.D6_2
theorem Obl_D6_3 :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 0 0 0 0 1 1 = 2 :=
  OsBootAccessSafety.D6_3
theorem Obl_D6_4 :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 0 0 0 1 1 1 = 3 :=
  OsBootAccessSafety.D6_4
theorem Obl_D6_5 :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 0 0 0 0 0 1 = 3 :=
  OsBootAccessSafety.D6_5
theorem Obl_D6_6 :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 0 0 0 0 0 0 = 4 :=
  OsBootAccessSafety.D6_6
theorem Obl_D6_7 :
    os_boot_access_os_ba_slot_choice_typed 1 0 2 3 1 0 0 0 0 1 0 = 2 :=
  OsBootAccessSafety.D6_7
theorem Obl_D6_8 :
    os_boot_access_os_ba_slot_choice_typed 0 2 2 3 1 0 0 0 0 1 1 = (-1) :=
  OsBootAccessSafety.D6_8
theorem Obl_D7_1 :
    os_boot_access_os_ba_slot_mark_bad_typed 1 0 1 = true :=
  OsBootAccessSafety.D7_1
theorem Obl_D7_2 :
    os_boot_access_os_ba_slot_mark_bad_typed 1 3 0 = true :=
  OsBootAccessSafety.D7_2
theorem Obl_D7_3 :
    os_boot_access_os_ba_slot_mark_bad_typed 2 0 1 = false :=
  OsBootAccessSafety.D7_3
theorem Obl_D7_4 :
    os_boot_access_os_ba_slot_mark_bad_typed 1 3 1 = false :=
  OsBootAccessSafety.D7_4
theorem Obl_D8_1 :
    os_boot_access_os_ba_confirm_ok_typed 1 2 2 0 31000 1000 30000 = true :=
  OsBootAccessSafety.D8_1
theorem Obl_D8_2 :
    os_boot_access_os_ba_confirm_ok_typed 1 2 2 1 31000 1000 30000 = false :=
  OsBootAccessSafety.D8_2
theorem Obl_D8_3 :
    os_boot_access_os_ba_confirm_ok_typed 1 2 2 0 30999 1000 30000 = false :=
  OsBootAccessSafety.D8_3
theorem Obl_D8_4 :
    os_boot_access_os_ba_confirm_ok_typed 1 0 0 0 31000 1000 30000 = false :=
  OsBootAccessSafety.D8_4
theorem Obl_D8_5 :
    os_boot_access_os_ba_confirm_ok_typed 1 2 1 0 31000 1000 30000 = false :=
  OsBootAccessSafety.D8_5
theorem Obl_D9_1 :
    os_boot_access_os_ba_floor_next_typed 1 1 1 2 64 = 2 :=
  OsBootAccessSafety.D9_1
theorem Obl_D9_2 :
    os_boot_access_os_ba_floor_next_typed 1 0 1 2 64 = 1 :=
  OsBootAccessSafety.D9_2
theorem Obl_D9_3 :
    os_boot_access_os_ba_floor_next_typed 1 1 0 2 64 = 1 :=
  OsBootAccessSafety.D9_3
theorem Obl_D9_4 :
    os_boot_access_os_ba_floor_next_typed 3 1 1 2 64 = 3 :=
  OsBootAccessSafety.D9_4
theorem Obl_D9_5 :
    os_boot_access_os_ba_floor_next_typed 65 1 1 2 64 = (-1) :=
  OsBootAccessSafety.D9_5
theorem Obl_D10_1 :
    os_boot_access_os_ba_rotate_ok_typed 1 1 1 1 2 1 16 1 1 1 1 = true :=
  OsBootAccessSafety.D10_1
theorem Obl_D10_2 :
    os_boot_access_os_ba_rotate_ok_typed 1 1 1 1 3 1 16 1 1 1 1 = false :=
  OsBootAccessSafety.D10_2
theorem Obl_D10_3 :
    os_boot_access_os_ba_rotate_ok_typed 1 1 1 1 2 1 16 2 1 1 1 = false :=
  OsBootAccessSafety.D10_3
theorem Obl_D10_4 :
    os_boot_access_os_ba_rotate_ok_typed 1 1 1 1 2 1 16 1 1 0 1 = false :=
  OsBootAccessSafety.D10_4
theorem Obl_D10_5 :
    os_boot_access_os_ba_rotate_ok_typed 1 1 1 1 2 1 16 1 1 1 0 = false :=
  OsBootAccessSafety.D10_5
theorem Obl_D11_1 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 0 4 32 3 0 1 1 4 32 3 0 1 4 0 4 0 0 = true :=
  OsBootAccessSafety.D11_1
theorem Obl_D11_2 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 1 1 32 3 0 1 2 1 32 3 0 1 0 0 0 0 1 = true :=
  OsBootAccessSafety.D11_2
theorem Obl_D11_3 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 0 4 32 3 0 1 1 4 32 3 0 1 4 0 0 0 0 = false :=
  OsBootAccessSafety.D11_3
theorem Obl_D11_4 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 0 4 32 3 0 1 1 4 32 3 0 1 4 0 4 0 1 = false :=
  OsBootAccessSafety.D11_4
theorem Obl_D11_5 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 0 4 32 3 4 1 1 4 32 3 4 1 4 0 4 0 0 = false :=
  OsBootAccessSafety.D11_5
theorem Obl_D11_6 :
    os_boot_access_os_ba_fs_grant_ok_typed 2 0 4 32 3 1 1 1 4 32 3 1 1 4 0 4 0 0 = false :=
  OsBootAccessSafety.D11_6
theorem Obl_D12_1 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = true :=
  OsBootAccessSafety.D12_1
theorem Obl_D12_2 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 1 = true :=
  OsBootAccessSafety.D12_2
theorem Obl_D12_3 :
    os_boot_access_os_ba_net_grant_ok_typed 3 16 4 1 1 0 443 443 2 0 16777216 65536 1 3 16 4 1 1 0 443 443 4 0 16777216 16777216 1 1 1 1 1 1 0 = true :=
  OsBootAccessSafety.D12_3
theorem Obl_D12_4 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 0 1 1 1 = false :=
  OsBootAccessSafety.D12_4
theorem Obl_D12_5 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 0 0 = false :=
  OsBootAccessSafety.D12_5
theorem Obl_D12_6 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 2 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_6
theorem Obl_D12_7 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 9 1 0 443 443 2 0 16777216 65536 0 1 16 4 9 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_7
theorem Obl_D12_8 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 1 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_8
theorem Obl_D12_9 :
    os_boot_access_os_ba_net_grant_ok_typed 3 16 4 1 1 0 443 443 2 0 16777216 65536 1 3 16 4 1 1 0 443 443 4 0 16777216 16777216 2 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_9
theorem Obl_D12_10 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 0 1 1 1 0 = false :=
  OsBootAccessSafety.D12_10
theorem Obl_D12_11 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 2 8 0 0 8080 8080 2 0 16777216 65536 0 1 16 2 8 0 0 8080 8080 4 3 16777216 16777216 0 1 1 1 1 1 0 = true :=
  OsBootAccessSafety.D12_11
theorem Obl_D12_12 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 2 8 0 0 8080 8080 2 0 16777216 65536 0 1 16 6 8 0 0 8080 8080 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_12
theorem Obl_D12_13 :
    os_boot_access_os_ba_net_grant_ok_typed 3 16 4 1 1 0 443 443 2 0 16777216 65536 1 3 16 4 1 1 0 443 443 4 3 16777216 16777216 1 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_13
theorem Obl_D12_14 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 2 1 0 443 443 2 0 16777216 65536 0 1 16 4 2 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_14
theorem Obl_D12_15 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 0 16777216 65536 0 1 16 5 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_15
theorem Obl_D12_16 :
    os_boot_access_os_ba_net_grant_ok_typed 1 16 4 1 1 0 443 443 2 4 16777216 65536 0 1 16 4 1 1 0 443 443 4 3 16777216 16777216 0 1 1 1 1 1 0 = false :=
  OsBootAccessSafety.D12_16
theorem Obl_D13_1 :
    os_boot_access_os_ba_install_admit_core_typed 1 1 1 0 0 0 0 0 0 0 0 0 1 0 1000 1 1 4 16 1 1 1 2 10 = true :=
  OsBootAccessSafety.D13_1
theorem Obl_D13_2 :
    os_boot_access_os_ba_install_admit_core_typed 1 1 1 0 0 0 0 0 0 0 0 0 1 0 1000 1 1 4 16 1 1 1 8 10 = true :=
  OsBootAccessSafety.D13_2
theorem Obl_D13_3 :
    os_boot_access_os_ba_install_admit_core_typed 1 1 0 0 0 0 0 0 0 0 0 0 1 0 1000 1 1 4 16 1 1 1 2 10 = false :=
  OsBootAccessSafety.D13_3
theorem Obl_D13_4 :
    os_boot_access_os_ba_install_admit_core_typed 3 1 1 1 1 1 2 2 1 1 1 0 2 1 1000 1 1 4 16 1 1 1 2 10 = true :=
  OsBootAccessSafety.D13_4
theorem Obl_D13_5 :
    os_boot_access_os_ba_install_admit_core_typed 3 1 1 1 1 1 2 2 1 1 0 0 2 1 1000 1 1 4 16 1 1 1 2 10 = false :=
  OsBootAccessSafety.D13_5
theorem Obl_D13_6 :
    os_boot_access_os_ba_install_admit_core_typed 3 1 1 1 1 1 2 8 1 1 1 0 2 1 1000 1 1 4 16 1 1 1 2 10 = false :=
  OsBootAccessSafety.D13_6
theorem Obl_D13_7 :
    os_boot_access_os_ba_install_admit_core_typed 3 1 1 1 1 1 4 2 1 1 1 0 2 1 1000 1 1 4 16 1 1 1 2 10 = false :=
  OsBootAccessSafety.D13_7
theorem Obl_D13_8 :
    os_boot_access_os_ba_install_admit_core_typed 3 1 1 1 1 1 2 2 1 1 0 1 2 1 1000 1 1 4 16 1 1 1 2 10 = true :=
  OsBootAccessSafety.D13_8
theorem Obl_D13_9 :
    os_boot_access_os_ba_install_admit_core_typed 1 1 1 0 0 0 0 0 0 0 0 0 1 0 1000 1 1 4 16 1 1 1 8 2 = false :=
  OsBootAccessSafety.D13_9
theorem Obl_D13_10 :
    os_boot_access_os_ba_install_admit_core_typed 1 1 1 0 0 0 0 0 0 0 0 0 1 0 1000 1 1 4 16 1 1 1 4 14 = false :=
  OsBootAccessSafety.D13_10
theorem Obl_D14_1 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 0 0 4 16 2 6 = true :=
  OsBootAccessSafety.D14_1
theorem Obl_D14_2 :
    os_boot_access_os_ba_launch_ok_typed 1 1 0 2 1 1 1 1 1 1 0 0 0 0 0 4 16 2 6 = false :=
  OsBootAccessSafety.D14_2
theorem Obl_D14_3 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 1 2 4 16 2 6 = false :=
  OsBootAccessSafety.D14_3
theorem Obl_D14_4 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 1 1 4 16 2 6 = true :=
  OsBootAccessSafety.D14_4
theorem Obl_D14_5 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 0 0 4 8 2 6 = false :=
  OsBootAccessSafety.D14_5
theorem Obl_D14_6 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 0 0 4 16 2 4 = false :=
  OsBootAccessSafety.D14_6
theorem Obl_D14_7 :
    os_boot_access_os_ba_launch_ok_typed 1 1 1 2 1 1 1 1 1 1 0 0 0 0 0 4 16 1 0 = true :=
  OsBootAccessSafety.D14_7
theorem Obl_D15_1 :
    os_boot_access_os_ba_dom_alloc_ok_typed 64 63 = true :=
  OsBootAccessSafety.D15_1
theorem Obl_D15_2 :
    os_boot_access_os_ba_dom_alloc_ok_typed 1048575 1048574 = true :=
  OsBootAccessSafety.D15_2
theorem Obl_D15_3 :
    os_boot_access_os_ba_dom_alloc_ok_typed 64 64 = false :=
  OsBootAccessSafety.D15_3
theorem Obl_D15_4 :
    os_boot_access_os_ba_dom_alloc_ok_typed 1048576 1048575 = false :=
  OsBootAccessSafety.D15_4
theorem Obl_D16_1 :
    os_boot_access_os_ba_svc_step_typed 0 1 0 = 1 :=
  OsBootAccessSafety.D16_1
theorem Obl_D16_2 :
    os_boot_access_os_ba_svc_step_typed 1 2 0 = 2 :=
  OsBootAccessSafety.D16_2
theorem Obl_D16_3 :
    os_boot_access_os_ba_svc_step_typed 2 2 0 = 2 :=
  OsBootAccessSafety.D16_3
theorem Obl_D16_4 :
    os_boot_access_os_ba_svc_step_typed 2 3 0 = 3 :=
  OsBootAccessSafety.D16_4
theorem Obl_D16_5 :
    os_boot_access_os_ba_svc_step_typed 2 3 1 = 0 :=
  OsBootAccessSafety.D16_5
theorem Obl_D16_6 :
    os_boot_access_os_ba_svc_step_typed 2 3 2 = 4 :=
  OsBootAccessSafety.D16_6
theorem Obl_D16_7 :
    os_boot_access_os_ba_svc_step_typed 1 3 3 = 5 :=
  OsBootAccessSafety.D16_7
theorem Obl_D16_8 :
    os_boot_access_os_ba_svc_step_typed 3 4 0 = 1 :=
  OsBootAccessSafety.D16_8
theorem Obl_D16_9 :
    os_boot_access_os_ba_svc_step_typed 2 5 0 = 6 :=
  OsBootAccessSafety.D16_9
theorem Obl_D16_10 :
    os_boot_access_os_ba_svc_step_typed 3 5 0 = 0 :=
  OsBootAccessSafety.D16_10
theorem Obl_D16_11 :
    os_boot_access_os_ba_svc_step_typed 6 3 0 = 0 :=
  OsBootAccessSafety.D16_11
theorem Obl_D16_12 :
    os_boot_access_os_ba_svc_step_typed 4 6 0 = 0 :=
  OsBootAccessSafety.D16_12
theorem Obl_D16_13 :
    os_boot_access_os_ba_svc_step_typed 4 7 0 = 5 :=
  OsBootAccessSafety.D16_13
theorem Obl_D16_14 :
    os_boot_access_os_ba_svc_step_typed 5 6 0 = 5 :=
  OsBootAccessSafety.D16_14
theorem Obl_D16_15 :
    os_boot_access_os_ba_svc_step_typed 0 3 0 = (-1) :=
  OsBootAccessSafety.D16_15
theorem Obl_D16_16 :
    os_boot_access_os_ba_svc_step_typed 7 1 0 = (-1) :=
  OsBootAccessSafety.D16_16
theorem Obl_D17_1 :
    os_boot_access_os_ba_restart_action_typed 1 1 0 0 3 3 = 0 :=
  OsBootAccessSafety.D17_1
theorem Obl_D17_2 :
    os_boot_access_os_ba_restart_action_typed 1 1 0 0 4 3 = 2 :=
  OsBootAccessSafety.D17_2
theorem Obl_D17_3 :
    os_boot_access_os_ba_restart_action_typed 1 1 1 1 4 3 = 3 :=
  OsBootAccessSafety.D17_3
theorem Obl_D17_4 :
    os_boot_access_os_ba_restart_action_typed 0 1 0 0 1 3 = 1 :=
  OsBootAccessSafety.D17_4
theorem Obl_D17_5 :
    os_boot_access_os_ba_restart_action_typed 0 1 1 1 1 3 = 3 :=
  OsBootAccessSafety.D17_5
theorem Obl_D17_6 :
    os_boot_access_os_ba_restart_action_typed 1 0 0 0 1 3 = 1 :=
  OsBootAccessSafety.D17_6
theorem Obl_D17_7 :
    os_boot_access_os_ba_restart_action_typed 2 0 0 0 1 3 = 0 :=
  OsBootAccessSafety.D17_7
theorem Obl_D17_8 :
    os_boot_access_os_ba_restart_action_typed 1 4 0 0 1 3 = 2 :=
  OsBootAccessSafety.D17_8
theorem Obl_D17_9 :
    os_boot_access_os_ba_restart_action_typed 1 1 0 0 1 1001 = (-1) :=
  OsBootAccessSafety.D17_9
theorem Obl_D18_1 :
    os_boot_access_os_ba_win_count_next_typed 0 0 1000 60000 = 1 :=
  OsBootAccessSafety.D18_1
theorem Obl_D18_2 :
    os_boot_access_os_ba_win_count_next_typed 1 1000 2000 60000 = 2 :=
  OsBootAccessSafety.D18_2
theorem Obl_D18_3 :
    os_boot_access_os_ba_win_count_next_typed 2 1000 61000 60000 = 1 :=
  OsBootAccessSafety.D18_3
theorem Obl_D18_4 :
    os_boot_access_os_ba_win_count_next_typed 65535 1000 2000 60000 = 65535 :=
  OsBootAccessSafety.D18_4
theorem Obl_D18_5 :
    os_boot_access_os_ba_win_count_next_typed 1 3000 2000 60000 = (-1) :=
  OsBootAccessSafety.D18_5
theorem Obl_D19_1 :
    os_boot_access_os_ba_win_start_next_typed 0 0 1000 60000 = 1000 :=
  OsBootAccessSafety.D19_1
theorem Obl_D19_2 :
    os_boot_access_os_ba_win_start_next_typed 1 1000 2000 60000 = 1000 :=
  OsBootAccessSafety.D19_2
theorem Obl_D19_3 :
    os_boot_access_os_ba_win_start_next_typed 2 1000 61000 60000 = 61000 :=
  OsBootAccessSafety.D19_3
theorem Obl_D19_4 :
    os_boot_access_os_ba_win_start_next_typed 1 3000 2000 60000 = (-1) :=
  OsBootAccessSafety.D19_4
theorem Obl_D20_1 :
    os_boot_access_os_ba_backoff_ms_typed 0 100 10000 = 100 :=
  OsBootAccessSafety.D20_1
theorem Obl_D20_2 :
    os_boot_access_os_ba_backoff_ms_typed 3 100 10000 = 800 :=
  OsBootAccessSafety.D20_2
theorem Obl_D20_3 :
    os_boot_access_os_ba_backoff_ms_typed 7 100 10000 = 10000 :=
  OsBootAccessSafety.D20_3
theorem Obl_D20_4 :
    os_boot_access_os_ba_backoff_ms_typed 20 1 4294967295 = 1024 :=
  OsBootAccessSafety.D20_4
theorem Obl_D20_5 :
    os_boot_access_os_ba_backoff_ms_typed 0 10 5 = (-1) :=
  OsBootAccessSafety.D20_5
theorem Obl_D21_1 :
    os_boot_access_os_ba_ks_use_ok_typed 4 1 1 1 64 64 1 1 7 7 64 3 3 1 1 4 2 2 0 = true :=
  OsBootAccessSafety.D21_1
theorem Obl_D21_2 :
    os_boot_access_os_ba_ks_use_ok_typed 4 2 1 1 64 64 1 1 7 7 64 3 3 1 1 4 2 2 0 = false :=
  OsBootAccessSafety.D21_2
theorem Obl_D21_3 :
    os_boot_access_os_ba_ks_use_ok_typed 1 1 0 1 1 0 1 1 7 7 1 3 3 1 1 1 32 32 1 = true :=
  OsBootAccessSafety.D21_3
theorem Obl_D21_4 :
    os_boot_access_os_ba_ks_use_ok_typed 1 1 0 1 1 0 1 1 7 7 1 3 3 1 1 1 32 32 0 = false :=
  OsBootAccessSafety.D21_4
theorem Obl_D21_5 :
    os_boot_access_os_ba_ks_use_ok_typed 4 1 1 1 64 65 1 1 7 7 64 3 3 1 1 4 2 2 0 = false :=
  OsBootAccessSafety.D21_5
theorem Obl_D21_6 :
    os_boot_access_os_ba_ks_use_ok_typed 1 1 0 1 64 64 1 1 7 7 64 3 3 1 1 1 16 16 0 = false :=
  OsBootAccessSafety.D21_6
theorem Obl_D22_1 :
    os_boot_access_os_ba_unlock_gate_typed 0 10 5000 0 1000 600000 0 = 0 :=
  OsBootAccessSafety.D22_1
theorem Obl_D22_2 :
    os_boot_access_os_ba_unlock_gate_typed 3 10 5000 1000 1000 600000 0 = 0 :=
  OsBootAccessSafety.D22_2
theorem Obl_D22_3 :
    os_boot_access_os_ba_unlock_gate_typed 3 10 4999 1000 1000 600000 0 = 1 :=
  OsBootAccessSafety.D22_3
theorem Obl_D22_4 :
    os_boot_access_os_ba_unlock_gate_typed 10 10 5000 1000 1000 600000 1 = 3 :=
  OsBootAccessSafety.D22_4
theorem Obl_D22_5 :
    os_boot_access_os_ba_unlock_gate_typed 10 10 5000 1000 1000 600000 0 = 2 :=
  OsBootAccessSafety.D22_5
theorem Obl_D22_6 :
    os_boot_access_os_ba_unlock_gate_typed 1 10 5000 0 1000 600000 0 = (-1) :=
  OsBootAccessSafety.D22_6
theorem Obl_D23_1 :
    os_boot_access_os_ba_fresh_accept_typed 5 1 0 5 = 0 :=
  OsBootAccessSafety.D23_1
theorem Obl_D23_2 :
    os_boot_access_os_ba_fresh_accept_typed 6 0 1 5 = 1 :=
  OsBootAccessSafety.D23_2
theorem Obl_D23_3 :
    os_boot_access_os_ba_fresh_accept_typed 4503599627370495 1 0 4503599627370495 = 0 :=
  OsBootAccessSafety.D23_3
theorem Obl_D23_4 :
    os_boot_access_os_ba_fresh_accept_typed 5 0 1 5 = (-1) :=
  OsBootAccessSafety.D23_4
theorem Obl_D23_5 :
    os_boot_access_os_ba_fresh_accept_typed 6 0 0 5 = (-1) :=
  OsBootAccessSafety.D23_5
theorem Obl_D23_6 :
    os_boot_access_os_ba_fresh_accept_typed 7 0 1 5 = (-1) :=
  OsBootAccessSafety.D23_6
theorem Obl_D23_7 :
    os_boot_access_os_ba_fresh_accept_typed 4 1 0 5 = (-1) :=
  OsBootAccessSafety.D23_7
theorem Obl_D23_8 :
    os_boot_access_os_ba_fresh_accept_typed 0 0 1 4503599627370495 = (-1) :=
  OsBootAccessSafety.D23_8
theorem Obl_D24_1 :
    os_boot_access_os_ba_tier_bit_typed 0 = 1 :=
  OsBootAccessSafety.D24_1
theorem Obl_D24_2 :
    os_boot_access_os_ba_tier_bit_typed 1 = 2 :=
  OsBootAccessSafety.D24_2
theorem Obl_D24_3 :
    os_boot_access_os_ba_tier_bit_typed 2 = 4 :=
  OsBootAccessSafety.D24_3
theorem Obl_D24_4 :
    os_boot_access_os_ba_tier_bit_typed 3 = 8 :=
  OsBootAccessSafety.D24_4
theorem Obl_D24_5 :
    os_boot_access_os_ba_tier_bit_typed 4 = 16 :=
  OsBootAccessSafety.D24_5
theorem Obl_D24_6 :
    os_boot_access_os_ba_tier_bit_typed 5 = 32 :=
  OsBootAccessSafety.D24_6
theorem Obl_D24_7 :
    os_boot_access_os_ba_tier_bit_typed 6 = 64 :=
  OsBootAccessSafety.D24_7
theorem Obl_D24_8 :
    os_boot_access_os_ba_tier_bit_typed 7 = (-1) :=
  OsBootAccessSafety.D24_8
theorem Obl_D24_9 :
    os_boot_access_os_ba_tier_bit_typed (-1) = (-1) :=
  OsBootAccessSafety.D24_9
theorem Obl_W6_active_b :
    os_boot_access_os_ba_slot_choice_typed 0 1 2 3 1 2 3 1 0 1 1 = 1 :=
  OsBootAccessSafety.W6_active_b
theorem Obl_W6_fallback_a :
    os_boot_access_os_ba_slot_choice_typed 0 1 2 3 1 0 0 0 0 1 1 = 0 :=
  OsBootAccessSafety.W6_fallback_a
theorem Obl_W6_fallback_recovery_a :
    os_boot_access_os_ba_slot_choice_typed 0 1 1 0 1 0 0 0 0 1 1 = 2 :=
  OsBootAccessSafety.W6_fallback_recovery_a
theorem Obl_W6_force_recovery_pref_b :
    os_boot_access_os_ba_slot_choice_typed 1 0 2 3 1 2 3 1 1 1 1 = 3 :=
  OsBootAccessSafety.W6_force_recovery_pref_b
theorem Obl_W6_recovery_other_a :
    os_boot_access_os_ba_slot_choice_typed 0 0 1 0 1 0 0 0 1 1 0 = 2 :=
  OsBootAccessSafety.W6_recovery_other_a
theorem Obl_W6_active_a_over_b :
    os_boot_access_os_ba_slot_choice_typed 0 0 2 3 1 2 3 1 0 1 1 = 0 :=
  OsBootAccessSafety.W6_active_a_over_b
theorem Obl_W6_fallback_recovery_halt :
    os_boot_access_os_ba_slot_choice_typed 0 1 1 0 1 0 0 0 1 0 0 = 4 :=
  OsBootAccessSafety.W6_fallback_recovery_halt
theorem Obl_W16_range_state_kfailed :
    os_boot_access_os_ba_svc_step_typed 7 7 0 = (-1) :=
  OsBootAccessSafety.W16_range_state_kfailed
theorem Obl_W3_floor_zero :
    os_boot_access_os_ba_release_admit_core_typed 1 1 0 0 0 1 1 1 1 1 0 64 1 1 1 1 1 1 = true :=
  OsBootAccessSafety.W3_floor_zero
theorem Obl_W4_floor_zero :
    os_boot_access_os_ba_update_admit_core_typed 1 1 0 0 0 1 1 1 1 1 0 64 1 1 1 1 1 1 2 1 1 1 1 = true :=
  OsBootAccessSafety.W4_floor_zero

#print axioms OsBootAccessObligations.obl_EvsOk_eq
#print axioms OsBootAccessObligations.obl_loopRun_eq
#print axioms OsBootAccessObligations.Obl_B0_deny_by_default
#print axioms OsBootAccessObligations.Obl_B1_release_admission
#print axioms OsBootAccessObligations.Obl_B2_update_newer_and_schema
#print axioms OsBootAccessObligations.Obl_B3_choice_sound
#print axioms OsBootAccessObligations.Obl_B4_tries_bounded
#print axioms OsBootAccessObligations.Obl_B5_active_preferred
#print axioms OsBootAccessObligations.Obl_B6_fallback_complete
#print axioms OsBootAccessObligations.Obl_B7_bad_only_failed_trial
#print axioms OsBootAccessObligations.Obl_B8_health
#print axioms OsBootAccessObligations.Obl_B9_floor
#print axioms OsBootAccessObligations.Obl_B10_rotation
#print axioms OsBootAccessObligations.Obl_B11_fs_grant
#print axioms OsBootAccessObligations.Obl_B12_net_grant
#print axioms OsBootAccessObligations.Obl_B13_install_policy
#print axioms OsBootAccessObligations.Obl_B14_launch
#print axioms OsBootAccessObligations.Obl_B15_app_ids_never_reused
#print axioms OsBootAccessObligations.Obl_B16_restart_and_quarantine
#print axioms OsBootAccessObligations.Obl_B17_backoff
#print axioms OsBootAccessObligations.Obl_B18_keystore_gate
#print axioms OsBootAccessObligations.Obl_B19_unlock_gate
#print axioms OsBootAccessObligations.Obl_B20_freshness
#print axioms OsBootAccessObligations.Obl_B21_tier_bit
#print axioms OsBootAccessObligations.Obl_B22_choice_calls_bounded
#print axioms OsBootAccessObligations.Obl_D1_1
#print axioms OsBootAccessObligations.Obl_D1_2
#print axioms OsBootAccessObligations.Obl_D1_3
#print axioms OsBootAccessObligations.Obl_D1_4
#print axioms OsBootAccessObligations.Obl_D2_1
#print axioms OsBootAccessObligations.Obl_D2_2
#print axioms OsBootAccessObligations.Obl_D2_3
#print axioms OsBootAccessObligations.Obl_D3_1
#print axioms OsBootAccessObligations.Obl_D3_2
#print axioms OsBootAccessObligations.Obl_D3_3
#print axioms OsBootAccessObligations.Obl_D3_4
#print axioms OsBootAccessObligations.Obl_D3_5
#print axioms OsBootAccessObligations.Obl_D3_6
#print axioms OsBootAccessObligations.Obl_D3_7
#print axioms OsBootAccessObligations.Obl_D4_1
#print axioms OsBootAccessObligations.Obl_D4_2
#print axioms OsBootAccessObligations.Obl_D4_3
#print axioms OsBootAccessObligations.Obl_D4_4
#print axioms OsBootAccessObligations.Obl_D5_1
#print axioms OsBootAccessObligations.Obl_D5_2
#print axioms OsBootAccessObligations.Obl_D5_3
#print axioms OsBootAccessObligations.Obl_D5_4
#print axioms OsBootAccessObligations.Obl_D5_5
#print axioms OsBootAccessObligations.Obl_D6_1
#print axioms OsBootAccessObligations.Obl_D6_2
#print axioms OsBootAccessObligations.Obl_D6_3
#print axioms OsBootAccessObligations.Obl_D6_4
#print axioms OsBootAccessObligations.Obl_D6_5
#print axioms OsBootAccessObligations.Obl_D6_6
#print axioms OsBootAccessObligations.Obl_D6_7
#print axioms OsBootAccessObligations.Obl_D6_8
#print axioms OsBootAccessObligations.Obl_D7_1
#print axioms OsBootAccessObligations.Obl_D7_2
#print axioms OsBootAccessObligations.Obl_D7_3
#print axioms OsBootAccessObligations.Obl_D7_4
#print axioms OsBootAccessObligations.Obl_D8_1
#print axioms OsBootAccessObligations.Obl_D8_2
#print axioms OsBootAccessObligations.Obl_D8_3
#print axioms OsBootAccessObligations.Obl_D8_4
#print axioms OsBootAccessObligations.Obl_D8_5
#print axioms OsBootAccessObligations.Obl_D9_1
#print axioms OsBootAccessObligations.Obl_D9_2
#print axioms OsBootAccessObligations.Obl_D9_3
#print axioms OsBootAccessObligations.Obl_D9_4
#print axioms OsBootAccessObligations.Obl_D9_5
#print axioms OsBootAccessObligations.Obl_D10_1
#print axioms OsBootAccessObligations.Obl_D10_2
#print axioms OsBootAccessObligations.Obl_D10_3
#print axioms OsBootAccessObligations.Obl_D10_4
#print axioms OsBootAccessObligations.Obl_D10_5
#print axioms OsBootAccessObligations.Obl_D11_1
#print axioms OsBootAccessObligations.Obl_D11_2
#print axioms OsBootAccessObligations.Obl_D11_3
#print axioms OsBootAccessObligations.Obl_D11_4
#print axioms OsBootAccessObligations.Obl_D11_5
#print axioms OsBootAccessObligations.Obl_D11_6
#print axioms OsBootAccessObligations.Obl_D12_1
#print axioms OsBootAccessObligations.Obl_D12_2
#print axioms OsBootAccessObligations.Obl_D12_3
#print axioms OsBootAccessObligations.Obl_D12_4
#print axioms OsBootAccessObligations.Obl_D12_5
#print axioms OsBootAccessObligations.Obl_D12_6
#print axioms OsBootAccessObligations.Obl_D12_7
#print axioms OsBootAccessObligations.Obl_D12_8
#print axioms OsBootAccessObligations.Obl_D12_9
#print axioms OsBootAccessObligations.Obl_D12_10
#print axioms OsBootAccessObligations.Obl_D12_11
#print axioms OsBootAccessObligations.Obl_D12_12
#print axioms OsBootAccessObligations.Obl_D12_13
#print axioms OsBootAccessObligations.Obl_D12_14
#print axioms OsBootAccessObligations.Obl_D12_15
#print axioms OsBootAccessObligations.Obl_D12_16
#print axioms OsBootAccessObligations.Obl_D13_1
#print axioms OsBootAccessObligations.Obl_D13_2
#print axioms OsBootAccessObligations.Obl_D13_3
#print axioms OsBootAccessObligations.Obl_D13_4
#print axioms OsBootAccessObligations.Obl_D13_5
#print axioms OsBootAccessObligations.Obl_D13_6
#print axioms OsBootAccessObligations.Obl_D13_7
#print axioms OsBootAccessObligations.Obl_D13_8
#print axioms OsBootAccessObligations.Obl_D13_9
#print axioms OsBootAccessObligations.Obl_D13_10
#print axioms OsBootAccessObligations.Obl_D14_1
#print axioms OsBootAccessObligations.Obl_D14_2
#print axioms OsBootAccessObligations.Obl_D14_3
#print axioms OsBootAccessObligations.Obl_D14_4
#print axioms OsBootAccessObligations.Obl_D14_5
#print axioms OsBootAccessObligations.Obl_D14_6
#print axioms OsBootAccessObligations.Obl_D14_7
#print axioms OsBootAccessObligations.Obl_D15_1
#print axioms OsBootAccessObligations.Obl_D15_2
#print axioms OsBootAccessObligations.Obl_D15_3
#print axioms OsBootAccessObligations.Obl_D15_4
#print axioms OsBootAccessObligations.Obl_D16_1
#print axioms OsBootAccessObligations.Obl_D16_2
#print axioms OsBootAccessObligations.Obl_D16_3
#print axioms OsBootAccessObligations.Obl_D16_4
#print axioms OsBootAccessObligations.Obl_D16_5
#print axioms OsBootAccessObligations.Obl_D16_6
#print axioms OsBootAccessObligations.Obl_D16_7
#print axioms OsBootAccessObligations.Obl_D16_8
#print axioms OsBootAccessObligations.Obl_D16_9
#print axioms OsBootAccessObligations.Obl_D16_10
#print axioms OsBootAccessObligations.Obl_D16_11
#print axioms OsBootAccessObligations.Obl_D16_12
#print axioms OsBootAccessObligations.Obl_D16_13
#print axioms OsBootAccessObligations.Obl_D16_14
#print axioms OsBootAccessObligations.Obl_D16_15
#print axioms OsBootAccessObligations.Obl_D16_16
#print axioms OsBootAccessObligations.Obl_D17_1
#print axioms OsBootAccessObligations.Obl_D17_2
#print axioms OsBootAccessObligations.Obl_D17_3
#print axioms OsBootAccessObligations.Obl_D17_4
#print axioms OsBootAccessObligations.Obl_D17_5
#print axioms OsBootAccessObligations.Obl_D17_6
#print axioms OsBootAccessObligations.Obl_D17_7
#print axioms OsBootAccessObligations.Obl_D17_8
#print axioms OsBootAccessObligations.Obl_D17_9
#print axioms OsBootAccessObligations.Obl_D18_1
#print axioms OsBootAccessObligations.Obl_D18_2
#print axioms OsBootAccessObligations.Obl_D18_3
#print axioms OsBootAccessObligations.Obl_D18_4
#print axioms OsBootAccessObligations.Obl_D18_5
#print axioms OsBootAccessObligations.Obl_D19_1
#print axioms OsBootAccessObligations.Obl_D19_2
#print axioms OsBootAccessObligations.Obl_D19_3
#print axioms OsBootAccessObligations.Obl_D19_4
#print axioms OsBootAccessObligations.Obl_D20_1
#print axioms OsBootAccessObligations.Obl_D20_2
#print axioms OsBootAccessObligations.Obl_D20_3
#print axioms OsBootAccessObligations.Obl_D20_4
#print axioms OsBootAccessObligations.Obl_D20_5
#print axioms OsBootAccessObligations.Obl_D21_1
#print axioms OsBootAccessObligations.Obl_D21_2
#print axioms OsBootAccessObligations.Obl_D21_3
#print axioms OsBootAccessObligations.Obl_D21_4
#print axioms OsBootAccessObligations.Obl_D21_5
#print axioms OsBootAccessObligations.Obl_D21_6
#print axioms OsBootAccessObligations.Obl_D22_1
#print axioms OsBootAccessObligations.Obl_D22_2
#print axioms OsBootAccessObligations.Obl_D22_3
#print axioms OsBootAccessObligations.Obl_D22_4
#print axioms OsBootAccessObligations.Obl_D22_5
#print axioms OsBootAccessObligations.Obl_D22_6
#print axioms OsBootAccessObligations.Obl_D23_1
#print axioms OsBootAccessObligations.Obl_D23_2
#print axioms OsBootAccessObligations.Obl_D23_3
#print axioms OsBootAccessObligations.Obl_D23_4
#print axioms OsBootAccessObligations.Obl_D23_5
#print axioms OsBootAccessObligations.Obl_D23_6
#print axioms OsBootAccessObligations.Obl_D23_7
#print axioms OsBootAccessObligations.Obl_D23_8
#print axioms OsBootAccessObligations.Obl_D24_1
#print axioms OsBootAccessObligations.Obl_D24_2
#print axioms OsBootAccessObligations.Obl_D24_3
#print axioms OsBootAccessObligations.Obl_D24_4
#print axioms OsBootAccessObligations.Obl_D24_5
#print axioms OsBootAccessObligations.Obl_D24_6
#print axioms OsBootAccessObligations.Obl_D24_7
#print axioms OsBootAccessObligations.Obl_D24_8
#print axioms OsBootAccessObligations.Obl_D24_9
#print axioms OsBootAccessObligations.Obl_W6_active_b
#print axioms OsBootAccessObligations.Obl_W6_fallback_a
#print axioms OsBootAccessObligations.Obl_W6_fallback_recovery_a
#print axioms OsBootAccessObligations.Obl_W6_force_recovery_pref_b
#print axioms OsBootAccessObligations.Obl_W6_recovery_other_a
#print axioms OsBootAccessObligations.Obl_W6_active_a_over_b
#print axioms OsBootAccessObligations.Obl_W6_fallback_recovery_halt
#print axioms OsBootAccessObligations.Obl_W16_range_state_kfailed
#print axioms OsBootAccessObligations.Obl_W3_floor_zero
#print axioms OsBootAccessObligations.Obl_W4_floor_zero

end OsBootAccessObligations
