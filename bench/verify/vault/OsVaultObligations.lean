-- @alien-proof: design-model-only
-- Only some theorems in this file detect regressions in shipped .aln code.
-- Mixed file, so it takes the weaker class. Every theorem but one is about extracted definitions and can catch a
-- change there. Obl_LockDag is about the hand-written lock graph of OsVaultLockDag.
/-
  OsVaultObligations: obligation theorem exports (Obl_V1..Obl_V14 + Obl_LockDag) plus
  60 executable accept/reject witnesses proved `by decide` directly over OsVaultExtracted
  across all 18 roots.
  Init-only Lean 4.36.0, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
  Specification: docs/ALIEN-OS-VAULT-DESIGN.md Section 6.3.
-/

import AlienPrelude
import OsVaultExtracted
import OsVaultSafety
import OsVaultLockDag

namespace OsVaultObligations

open AlienPrelude
open OsVaultExtracted
open OsVaultSafety
open OsVaultLockDag

set_option linter.unusedVariables false

-- ===========================================================================
-- 1. Proof Obligations Obl_V1..Obl_V14 + Lock DAG Obligation
-- ===========================================================================

/-- Obl_V1: Agent zero reveal & CRUD confinement obligation. -/
theorem Obl_V1 :
    (∀ cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cd -> inFix61 cu -> (cd ≠ 19 \/ cu ≠ 0) ->
      os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) /\
    (∀ cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cd -> inFix61 cu -> (cd ≠ 19 \/ cu ≠ 0) ->
      os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) :=
  V1_agent_zero_reveal_and_crud

/-- Obl_V2: OS secret and Passkey non-exportable reveal denial obligation. -/
theorem Obl_V2 :
    ∀ cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 ck -> (ck = 1 \/ ck = 2 \/ ck = 3 \/ ck = 4 \/ ck = 9) ->
      os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false :=
  V2_non_exportable_and_os_no_reveal

/-- Obl_V3: Zero CAT-OS agent delegation and sink exclusion obligation. -/
theorem Obl_V3 :
    (∀ ad aa ais cat ed ck am ru rt tl uk tot al : Int,
      inFix61 ad -> inFix61 ais -> inFix61 cat -> (cat = 1 \/ ad = 5 \/ ais ≠ 0) ->
      os_vault_access_os_vlt_consent_admit_ok_typed ad aa ais cat ed ck am ru rt tl uk tot al = false) /\
    (∀ cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cat -> inFix61 del -> cat = 1 -> del = 1 ->
      os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) :=
  V3_no_os_agent_delegation_and_sink_exclusion

/-- Obl_V4: TCB receipt and DECISION-ALLOW requirement across Roots 7, 8, 10, and 15. -/
theorem Obl_V4 :
    (∀ cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 rv -> inFix61 ru -> inFix61 rcd -> inFix61 rtk -> inFix61 ro -> inFix61 ram ->
      inFix61 rem -> inFix61 rbe -> inFix61 rle -> inFix61 rde -> inFix61 rdec -> inFix61 nm -> inFix61 rexp ->
      os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = true ->
      rdec = 1 /\ ro = 16 /\ rcd = 18 /\ rtk = 7 /\ ru = 1 /\ nm <= rexp) /\
    (∀ cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 oc -> inFix61 cat -> inFix61 op -> inFix61 od -> inFix61 del ->
      inFix61 rv -> inFix61 ru -> inFix61 rcd -> inFix61 rtk -> inFix61 ro -> inFix61 ram ->
      inFix61 rem -> inFix61 rbe -> inFix61 rle -> inFix61 rde -> inFix61 rdec -> inFix61 nm -> inFix61 rexp ->
      (oc = 1 \/ cat = 1 \/ op = 4 \/ op = 8 \/ op = 64 \/ od = 1 \/ del = 1) ->
      os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = true ->
      rdec = 1 /\ ro = op /\ rcd = 18 /\ rtk = 7 /\ ru = 1 /\ nm <= rexp) /\
    (∀ cd uk ck oim oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 ck -> inFix61 rv -> inFix61 ru -> inFix61 rcd -> inFix61 rtk -> inFix61 ro -> inFix61 ram ->
      inFix61 rem -> inFix61 rbe -> inFix61 rle -> inFix61 rde -> inFix61 rdec -> inFix61 nm -> inFix61 rexp ->
      ck = 4 ->
      os_vault_access_os_vlt_os_cred_use_ok_typed cd uk ck oim oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = true ->
      rdec = 1 /\ ro = 32 /\ rcd = 18 /\ rtk = 7 /\ ru = 1 /\ nm <= rexp) /\
    (∀ rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al : Int,
      inFix61 rv -> inFix61 ru -> inFix61 rcd -> inFix61 rtk -> inFix61 ram -> inFix61 rbe ->
      inFix61 rle -> inFix61 rde -> inFix61 rdec -> inFix61 nm -> inFix61 rexp ->
      os_vault_access_os_vlt_lease_mint_ok_typed rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp
        pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al = true ->
      rdec = 1 /\ rcd = 18 /\ rtk = 6 /\ ru = 1 /\ ram = 1 /\ rbe = 1 /\ rle = 1 /\ rde = 1 /\ nm <= rexp) /\
    (forall x y : Int, inFix61 x -> inFix61 y ->
      (os_vault_access_os_vlt_valid_id_p_typed x = true <-> 1 <= x /\ x <= 4503599627370495) /\
      (os_vault_access_os_vlt_valid_ts_p_typed x = true <-> 0 <= x /\ x <= 4503599627370495) /\
      (os_vault_access_os_vlt_flag_p_typed x = true <-> x = 0 \/ x = 1) /\
      (os_vault_access_os_vlt_lease_time_ok_typed x y = true <-> 1 <= x /\ x <= y /\ y <= 4503599627370495)) :=
  V4_consent_and_allow_decision_required

/-- Obl_V5: Finite narrowed leases and overflow-free mint expiry obligation. -/
theorem Obl_V5 :
    ∀ rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al : Int,
      inFix61 rst -> inFix61 nm -> inFix61 mexp -> inFix61 pmu -> inFix61 pmt -> inFix61 am ->
      inFix61 rqU -> inFix61 rqT -> inFix61 cU -> inFix61 cT ->
      os_vault_access_os_vlt_lease_mint_ok_typed rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp
        pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al = true ->
      1 <= cU /\ cU <= pmu /\ cU <= 8 /\
      1 <= cT /\ cT <= pmt /\ cT <= rqT /\ cT <= 900000 /\
      mexp = nm + cT /\ mexp <= 4503599627370495 /\
      ((rst = 1 /\ cU = 1 /\ cT <= 300000) \/ (rst = 2 /\ am ≠ 2 /\ cU <= rqU /\ cU <= 3)) :=
  V5_finite_narrowed_leases

/-- Obl_V6: Lock, quarantine, framed_ro, revocation, and epoch fence obligation. -/
theorem Obl_V6 :
    ∀ b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro : Int,
      inFix61 le -> inFix61 lle -> inFix61 de -> inFix61 lde ->
      inFix61 pe -> inFix61 lpe -> inFix61 la ->
      inFix61 ds -> inFix61 vs -> inFix61 qs -> inFix61 fro ->
      inFix61 nm -> inFix61 em -> inFix61 uc -> inFix61 mu ->
      (ds ≠ 1 \/ vs ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ la ≠ 1 \/ le ≠ lle \/ de ≠ lde \/ pe ≠ lpe \/ nm > em \/ uc >= mu) ->
      (os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro = false) /\
      (∀ d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 : Int,
        os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
          d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 = false) /\
      (∀ n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 : Int,
        os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
          n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 = false) /\
      (∀ a1 a2 a3 a4 a5 a6 a7 a8 a9 : Int,
        os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
          a1 a2 a3 a4 a5 a6 a7 a8 a9 = false) :=
  V6_lock_quarantine_framed_ro_fence

/-- Obl_V7: Respawn, credential rotation, and mode pinning obligation. -/
theorem Obl_V7 :
    ∀ b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro : Int,
      inFix61 ad -> inFix61 lad -> inFix61 ag -> inFix61 lag ->
      inFix61 eid -> inFix61 leid -> inFix61 pv -> inFix61 lpv ->
      inFix61 lm -> inFix61 am ->
      (ad ≠ lad \/ ag ≠ lag \/ eid ≠ leid \/ pv ≠ lpv \/ lm ≠ am) ->
      (os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro = false) /\
      (∀ d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 : Int,
        os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
          d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 = false) :=
  V7_respawn_rotation_and_mode_pin

/-- Obl_V8: Blind browser HTTPS, top-level, origin/path/ctl, and Passkey ceremony obligation. -/
theorem Obl_V8 :
    ∀ b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
      ddh ih tlf tv om tsm ntm dgm td ck aom apm mip cm tio rim cdcb cdm : Int,
      inFix61 am -> inFix61 ddh -> inFix61 ih -> inFix61 tlf ->
      inFix61 tv -> inFix61 om -> inFix61 tsm -> inFix61 ntm ->
      inFix61 dgm -> inFix61 td -> inFix61 ck -> inFix61 aom ->
      inFix61 apm -> inFix61 mip -> inFix61 cm -> inFix61 tio ->
      inFix61 rim -> inFix61 cdcb -> inFix61 cdm ->
      os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
        eid leid pv lpv lm am uc mu nm em ds vs qs fro
        ddh ih tlf tv om tsm ntm dgm td ck aom apm mip cm tio rim cdcb cdm = true ->
      ddh = 1 /\ ih = 1 /\ tlf = 1 /\ tv = 1 /\ om = 1 /\ tsm = 1 /\ ntm = 1 /\ dgm = 1 /\ td = 0 /\
      ((am = 1 /\ ck = 1 /\ aom = 1 /\ apm = 1 /\ mip = 1 /\ cm = 1) \/
       (am = 3 /\ ck = 2 /\ aom = 1 /\ apm = 1 /\ mip = 1 /\ cm = 1 /\ tio = 1) \/
       (am = 2 /\ rim = 1 /\ cdcb = 1 /\ cdm = 1)) :=
  V8_browser_origin_path_and_ctl_pin

/-- Obl_V9: Blind AlienNet TLS, dial+session, no-redirect, and header-hygiene obligation. -/
theorem Obl_V9 :
    ∀ b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
      tm sni dial sess rhop mred om pcm ma caha bab : Int,
      inFix61 am -> inFix61 tm -> inFix61 sni -> inFix61 dial ->
      inFix61 sess -> inFix61 rhop -> inFix61 mred -> inFix61 om ->
      inFix61 pcm -> inFix61 ma -> inFix61 caha -> inFix61 bab ->
      os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
        eid leid pv lpv lm am uc mu nm em ds vs qs fro
        tm sni dial sess rhop mred om pcm ma caha bab = true ->
      am = 4 /\ (tm = 1 \/ tm = 2) /\ sni = 1 /\ dial = 1 /\ sess = 1 /\ rhop = 0 /\ mred = 0 /\
      om = 1 /\ pcm = 1 /\ ma = 1 /\ caha = 1 /\ bab = 1 :=
  V9_net_tls_no_redirect_and_hdr_pin

/-- Obl_V10: Blind native app handoff certified non-agent sink isolation obligation. -/
theorem Obl_V10 :
    ∀ b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
      td ltd tg ltg tu tsc aim sreg cfb : Int,
      inFix61 ad -> inFix61 am -> inFix61 td -> inFix61 ltd ->
      inFix61 tg -> inFix61 ltg -> inFix61 tu -> inFix61 tsc ->
      inFix61 aim -> inFix61 sreg -> inFix61 cfb ->
      os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
        eid leid pv lpv lm am uc mu nm em ds vs qs fro
        td ltd tg ltg tu tsc aim sreg cfb = true ->
      am = 5 /\ ((3 <= td /\ td <= 13) \/ (64 <= td /\ td <= 1048575)) /\
      td = ltd /\ td ≠ ad /\ td ≠ 18 /\ td ≠ 19 /\ tg = ltg /\
      tu = 0 /\ tsc = 1 /\ aim = 1 /\ sreg = 1 /\ cfb = 1 :=
  V10_app_handoff_isolation

/-- Obl_V11: Zero vaultd NetCap and zero-vault headless/Browser-Cold profile obligation. -/
theorem Obl_V11 :
    ∀ pid hvm hngv tpm wd : Int,
      inFix61 pid -> inFix61 hvm -> inFix61 hngv -> inFix61 tpm -> inFix61 wd ->
      os_vault_access_os_vlt_profile_matrix_ok_typed pid hvm hngv tpm wd = true ->
      hngv = 0 /\
      ((pid = 0 \/ pid = 1 \/ pid = 2 \/ pid = 3 \/ pid = 7 \/ pid = 8 \/ pid = 9) -> hvm = 0) /\
      (pid = 5 -> hvm = 1 /\ tpm = 0 /\ wd = 1) :=
  V11_vaultd_zero_network_and_profile_tiering

/-- Obl_V12: Unlock anti-hammering backoff and terminal clock obligation. -/
theorem Obl_V12 :
    ∀ nm bu fs pl ds vs qs fro : Int,
      inFix61 nm -> inFix61 bu -> inFix61 fs -> inFix61 pl ->
      inFix61 ds -> inFix61 vs -> inFix61 qs -> inFix61 fro ->
      (nm < bu \/ nm >= 4503599627370495 \/ pl < 1 \/ pl > 128 \/ ds ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ (vs ≠ 0 /\ vs ≠ 2)) ->
      os_vault_access_os_vlt_unlock_admit_ok_typed nm bu fs pl ds vs qs fro = false :=
  V12_unlock_backoff_and_clock_gate

/-- Obl_V13: Phase-3 final PermitLock publication cut obligation. -/
theorem Obl_V13 :
    ∀ ps b lb le lle de lde ds vs qs fro lr nm em ad lad ag lag bg lbg eid leid pv lpv pe lpe td ltd tg ltg se lse lm rm tse : Int,
      inFix61 ps -> inFix61 b -> inFix61 lb -> inFix61 le -> inFix61 lle ->
      inFix61 de -> inFix61 lde -> inFix61 ds -> inFix61 vs -> inFix61 qs ->
      inFix61 fro -> inFix61 lr -> inFix61 nm -> inFix61 em ->
      inFix61 ad -> inFix61 lad -> inFix61 ag -> inFix61 lag ->
      inFix61 bg -> inFix61 lbg -> inFix61 eid -> inFix61 leid ->
      inFix61 pv -> inFix61 lpv -> inFix61 pe -> inFix61 lpe ->
      inFix61 td -> inFix61 ltd -> inFix61 tg -> inFix61 ltg ->
      inFix61 se -> inFix61 lse -> inFix61 lm -> inFix61 rm -> inFix61 tse ->
      (ps ≠ 1 \/ ds ≠ 1 \/ vs ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ lr ≠ 0 \/ nm > em \/ lm ≠ rm \/
       b ≠ lb \/ le ≠ lle \/ de ≠ lde \/ ad ≠ lad \/ ag ≠ lag \/ bg ≠ lbg \/
       eid ≠ leid \/ pv ≠ lpv \/ pe ≠ lpe \/ td ≠ ltd \/ tg ≠ ltg \/ se ≠ lse \/
       (lm = 3 /\ tse ≠ 1)) ->
      os_vault_access_os_vlt_publish_commit_ok_typed ps b lb le lle de lde ds vs qs fro lr nm em
        ad lad ag lag bg lbg eid leid pv lpv pe lpe td ltd tg ltg se lse lm rm tse = false :=
  V13_phase3_publish_fence

/-- Obl_V14: Post-Argon2id VMK-installation attempt fence obligation. -/
theorem Obl_V14 :
    ∀ aid laid ast au b lb le lle de lde ieg lieg bg lbg vg lvg ide ds vs qs fro : Int,
      inFix61 aid -> inFix61 laid -> inFix61 ast -> inFix61 au ->
      inFix61 b -> inFix61 lb -> inFix61 le -> inFix61 lle ->
      inFix61 de -> inFix61 lde -> inFix61 ieg -> inFix61 lieg ->
      inFix61 bg -> inFix61 lbg -> inFix61 vg -> inFix61 lvg ->
      inFix61 ide -> inFix61 ds -> inFix61 vs -> inFix61 qs -> inFix61 fro ->
      (ast ≠ 1 \/ au ≠ 1 \/ ide ≠ 1 \/ ds ≠ 1 \/ (vs ≠ 0 /\ vs ≠ 2) \/ qs ≠ 0 \/ fro ≠ 0 \/
       aid ≠ laid \/ b ≠ lb \/ le ≠ lle \/ de ≠ lde \/ ieg ≠ lieg \/ bg ≠ lbg \/ vg ≠ lvg) ->
      os_vault_access_os_vlt_unlock_install_ok_typed aid laid ast au b lb le lle de lde ieg lieg bg lbg vg lvg ide ds vs qs fro = false :=
  V14_unlock_install_fence

/-- Obl_LockDag: Strict lock DAG acyclicity, zero kernel acquisition of VaultStoreLock, and MediaSessionLock disjointness. -/
theorem Obl_LockDag :
    (∀ l : VaultLock, ¬ Reaches l l) /\
    (∀ k : VaultLock, isKernelLock k = true -> ¬ Reaches k .vaultStore) /\
    (¬ Reaches .vaultLease .mediaSession /\ ¬ Reaches .mediaSession .vaultLease) :=
  ⟨lock_dag_acyclic, kernel_never_acquires_vault_store, vault_lease_media_disjoint⟩

-- ===========================================================================
-- 2. 60 Executable Accept/Reject Witnesses Across All 18 Roots (by decide)
-- ===========================================================================

theorem Witness_R01_accept : os_vault_access_os_vlt_valid_id_p_typed 1 = true := by decide
theorem Witness_R01_max    : os_vault_access_os_vlt_valid_id_p_typed 4503599627370495 = true := by decide
theorem Witness_R01_reject : os_vault_access_os_vlt_valid_id_p_typed 0 = false := by decide

theorem Witness_R02_accept : os_vault_access_os_vlt_valid_ts_p_typed 0 = true := by decide
theorem Witness_R02_reject : os_vault_access_os_vlt_valid_ts_p_typed (-1) = false := by decide

theorem Witness_R03_accept : os_vault_access_os_vlt_flag_p_typed 1 = true := by decide
theorem Witness_R03_reject : os_vault_access_os_vlt_flag_p_typed 2 = false := by decide

theorem Witness_R04_accept     : os_vault_access_os_vlt_lease_time_ok_typed 1000 5000 = true := by decide
theorem Witness_R04_reject_inf : os_vault_access_os_vlt_lease_time_ok_typed 1000 0 = false := by decide
theorem Witness_R04_reject_exp : os_vault_access_os_vlt_lease_time_ok_typed 5001 5000 = false := by decide

theorem Witness_R05_accept     : os_vault_access_os_vlt_state_unlocked_ok_typed 1 1 1 1 2 2 0 0 = true := by decide
theorem Witness_R05_reject_lck : os_vault_access_os_vlt_state_unlocked_ok_typed 1 1 1 3 2 2 0 0 = false := by decide
theorem Witness_R05_reject_fro : os_vault_access_os_vlt_state_unlocked_ok_typed 1 1 1 1 2 2 0 1 = false := by decide

theorem Witness_R06_accept      : os_vault_access_os_vlt_unlock_admit_ok_typed 1000 500 0 16 1 0 0 0 = true := by decide
theorem Witness_R06_reject_boff : os_vault_access_os_vlt_unlock_admit_ok_typed 499 500 1 16 1 0 0 0 = false := by decide
theorem Witness_R06_reject_term : os_vault_access_os_vlt_unlock_admit_ok_typed 4503599627370495 0 0 16 1 0 0 0 = false := by decide

theorem Witness_R07_accept_meta : os_vault_access_os_vlt_entry_crud_ok_typed 19 0 2 1 3 3 8 0 0 1 1 0 0 0 0 0 0 0 0 0 0 0 0 0 = true := by decide
theorem Witness_R07_accept_sens : os_vault_access_os_vlt_entry_crud_ok_typed 19 0 4 1 3 3 8 0 1 1 1 1 1 18 7 4 1 1 1 1 1 1 1000 5000 = true := by decide
theorem Witness_R07_reject_dom  : os_vault_access_os_vlt_entry_crud_ok_typed 13 0 2 1 3 3 8 0 0 1 1 1 1 18 7 2 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R07_reject_osdl : os_vault_access_os_vlt_entry_crud_ok_typed 19 0 4 1 1 1 3 0 1 1 1 1 1 18 7 4 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R07_reject_op   : os_vault_access_os_vlt_entry_crud_ok_typed 19 0 4 1 3 3 8 0 1 1 1 1 1 18 7 8 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R07_reject_deny : os_vault_access_os_vlt_entry_crud_ok_typed 19 0 8 1 3 3 8 0 0 1 1 1 1 18 7 8 1 1 1 1 1 2 1000 5000 = false := by decide

theorem Witness_R08_accept_site : os_vault_access_os_vlt_reveal_ok_typed 19 0 1 8 0 1 1 18 7 16 1 1 1 1 1 1 1000 5000 = true := by decide
theorem Witness_R08_accept_totp : os_vault_access_os_vlt_reveal_ok_typed 19 0 1 10 1 1 1 18 7 16 1 1 1 1 1 1 1000 5000 = true := by decide
theorem Witness_R08_reject_agnt : os_vault_access_os_vlt_reveal_ok_typed 13 0 1 8 0 1 1 18 7 16 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R08_reject_pk   : os_vault_access_os_vlt_reveal_ok_typed 19 0 1 9 0 1 1 18 7 16 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R08_reject_os   : os_vault_access_os_vlt_reveal_ok_typed 19 0 1 3 0 1 1 18 7 16 1 1 1 1 1 1 1000 5000 = false := by decide
theorem Witness_R08_reject_xop  : os_vault_access_os_vlt_reveal_ok_typed 19 0 1 8 0 1 1 18 7 8 1 1 1 1 1 1 1000 5000 = false := by decide

theorem Witness_R09_accept_form : os_vault_access_os_vlt_consent_admit_ok_typed 13 1 0 3 1 8 1 1 60000 32 1 0 0 = true := by decide
theorem Witness_R09_accept_pk   : os_vault_access_os_vlt_consent_admit_ok_typed 13 1 0 3 1 9 2 1 60000 32 1 0 0 = true := by decide
theorem Witness_R09_reject_os   : os_vault_access_os_vlt_consent_admit_ok_typed 13 1 0 1 1 3 1 1 60000 32 1 0 0 = false := by decide
theorem Witness_R09_reject_sink : os_vault_access_os_vlt_consent_admit_ok_typed 5 1 0 3 1 8 1 1 60000 32 1 0 0 = false := by decide
theorem Witness_R09_reject_pk2  : os_vault_access_os_vlt_consent_admit_ok_typed 13 1 0 3 1 9 2 2 60000 32 1 0 0 = false := by decide

theorem Witness_R10_accept_once : os_vault_access_os_vlt_lease_mint_ok_typed 1 1 18 6 1 1 1 1 1 1 1000 5000 61000 3 900000 13 1 0 3 1 8 1 3 60000 1 60000 32 1 0 0 = true := by decide
theorem Witness_R10_accept_15m  : os_vault_access_os_vlt_lease_mint_ok_typed 1 1 18 6 1 1 1 1 1 2 1000 5000 601000 3 900000 13 1 0 3 1 8 1 3 600000 3 600000 32 1 0 0 = true := by decide
theorem Witness_R10_reject_deny : os_vault_access_os_vlt_lease_mint_ok_typed 1 1 18 6 1 1 1 1 2 1 1000 5000 61000 3 900000 13 1 0 3 1 8 1 1 60000 1 60000 32 1 0 0 = false := by decide
theorem Witness_R10_reject_pk15 : os_vault_access_os_vlt_lease_mint_ok_typed 1 1 18 6 1 1 1 1 1 2 1000 5000 61000 3 900000 13 1 0 3 1 9 2 1 60000 1 60000 32 1 0 0 = false := by decide
theorem Witness_R10_reject_pol  : os_vault_access_os_vlt_lease_mint_ok_typed 1 1 18 6 1 1 1 1 1 2 1000 5000 61000 1 900000 13 1 0 3 1 8 1 3 60000 2 60000 32 1 0 0 = false := by decide

theorem Witness_R11_accept      : os_vault_access_os_vlt_lease_live_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 1 0 0 = true := by decide
theorem Witness_R11_reject_lck  : os_vault_access_os_vlt_lease_live_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 3 0 0 = false := by decide
theorem Witness_R11_reject_pep  : os_vault_access_os_vlt_lease_live_ok_typed 1 1 2 2 3 3 4 5 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 1 0 0 = false := by decide

theorem Witness_R12_accept_form : os_vault_access_os_vlt_blind_browser_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 1 0 0 1 1 1 1 1 1 1 1 0 1 1 1 1 1 0 0 0 0 = true := by decide
theorem Witness_R12_accept_pk   : os_vault_access_os_vlt_blind_browser_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 2 2 0 1 1000 5000 1 1 0 0 1 1 1 1 1 1 1 1 0 0 0 0 0 0 0 1 1 1 = true := by decide
theorem Witness_R12_reject_http : os_vault_access_os_vlt_blind_browser_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 1 0 0 1 0 1 1 1 1 1 1 0 1 1 1 1 1 0 0 0 0 = false := by decide
theorem Witness_R12_reject_ctl  : os_vault_access_os_vlt_blind_browser_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 1 1 0 3 1000 5000 1 1 0 0 1 1 1 1 1 1 1 1 0 2 1 1 1 1 0 0 0 0 = false := by decide

theorem Witness_R13_accept      : os_vault_access_os_vlt_blind_net_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 4 4 0 3 1000 5000 1 1 0 0 1 1 1 1 0 0 1 1 1 1 1 = true := by decide
theorem Witness_R13_reject_tls3 : os_vault_access_os_vlt_blind_net_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 4 4 0 3 1000 5000 1 1 0 0 3 1 1 1 0 0 1 1 1 1 1 = false := by decide
theorem Witness_R13_reject_wasm : os_vault_access_os_vlt_blind_net_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 4 4 0 3 1000 5000 1 1 0 0 1 1 1 1 0 0 1 1 1 1 0 = false := by decide

theorem Witness_R14_accept      : os_vault_access_os_vlt_blind_app_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 5 5 0 3 1000 5000 1 1 0 0 6 6 2 2 0 1 1 1 1 = true := by decide
theorem Witness_R14_reject_self : os_vault_access_os_vlt_blind_app_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 5 5 0 3 1000 5000 1 1 0 0 13 13 2 2 0 1 1 1 1 = false := by decide
theorem Witness_R14_reject_u19  : os_vault_access_os_vlt_blind_app_ok_typed 1 1 2 2 3 3 4 4 1 13 13 5 5 10 10 1 1 5 5 0 3 1000 5000 1 1 0 0 19 19 2 2 0 1 1 1 1 = false := by decide

theorem Witness_R15_accept_wifi : os_vault_access_os_vlt_os_cred_use_ok_typed 43 1 3 1 1 0 0 0 0 0 0 0 0 0 0 0 0 0 = true := by decide
theorem Witness_R15_reject_wdrv : os_vault_access_os_vlt_os_cred_use_ok_typed 42 1 3 1 1 0 0 0 0 0 0 0 0 0 0 0 0 0 = false := by decide
theorem Witness_R15_accept_ssh  : os_vault_access_os_vlt_os_cred_use_ok_typed 18 1 4 0 0 1 1 18 7 32 1 1 1 1 1 1 1000 5000 = true := by decide

theorem Witness_R16_accept_wasm : os_vault_access_os_vlt_profile_matrix_ok_typed 5 1 0 0 1 = true := by decide
theorem Witness_R16_reject_net  : os_vault_access_os_vlt_profile_matrix_ok_typed 5 1 1 0 1 = false := by decide

theorem Witness_R17_accept      : os_vault_access_os_vlt_publish_commit_ok_typed 1 1 1 2 2 3 3 1 1 0 0 0 1000 5000 13 13 5 5 6 6 10 10 1 1 4 4 5 5 2 2 7 7 1 1 0 = true := by decide
theorem Witness_R17_reject_totp : os_vault_access_os_vlt_publish_commit_ok_typed 1 1 1 2 2 3 3 1 1 0 0 0 1000 5000 13 13 5 5 6 6 10 10 1 1 4 4 5 5 2 2 7 7 3 3 0 = false := by decide

theorem Witness_R18_accept      : os_vault_access_os_vlt_unlock_install_ok_typed 1 1 1 1 2 2 3 3 4 4 5 5 6 6 7 7 1 1 0 0 0 = true := by decide
theorem Witness_R18_reject_used : os_vault_access_os_vlt_unlock_install_ok_typed 1 1 1 0 2 2 3 3 4 4 5 5 6 6 7 7 1 1 0 0 0 = false := by decide

end OsVaultObligations
