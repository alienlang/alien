-- @alien-proof: extracted
/-
  OsNetWlV4Safety: universal Lean 4 safety theorems (WL4_S1..WL4_S13), refinement theorems
  against frozen v3 OsNetWlExtracted (WL4_REF_R11, WL4_REF_R12, WL4_REF_R13, WL4_REF_R15),
  and 26 executable accept/reject witnesses across all 13 roots of OsNetWlV4Extracted.
  Init-only Lean 4.36.0, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetWlExtracted
import OsNetWlV4Extracted

open AlienPrelude

namespace OsNetWlV4Safety

open OsNetWlExtracted
open OsNetWlV4Extracted

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-- 61-bit fixnum range of every Int parameter of the extracted kernel. -/
def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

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

private theorem dite_const_false_eq_true {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then e else false) = true) <-> (p /\ e = true) := by
  by_cases hp : p <;> simp [hp]

private theorem wl (n : Nat) (h : n < 1152921504606846976) :
    aFxWrap (no_index (OfNat.ofNat n : Int)) = OfNat.ofNat n := by
  show aFxWrap (n : Int) = (n : Int)
  have h1 : Int.emod (n : Int) aFxModVal = n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (Int.ofNat_lt.mpr (Nat.lt_trans h (by decide)))
  unfold aFxWrap
  rw [h1]
  exact ite_eq_right_iff.mpr (fun hc => absurd (Int.ofNat_le.mp hc) (Nat.not_le.mpr h))

private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w1 : aFxWrap 1 = 1 := rfl
private theorem w2 : aFxWrap 2 = 2 := rfl
private theorem w3 : aFxWrap 3 = 3 := rfl
private theorem w16 : aFxWrap 16 = 16 := rfl
private theorem w24 : aFxWrap 24 = 24 := rfl
private theorem w32 : aFxWrap 32 = 32 := rfl
private theorem w4294967295 : aFxWrap 4294967295 = 4294967295 := rfl

-- ===========================================================================
-- 1. Universal Safety Theorems WL4_S1..WL4_S13
-- ===========================================================================

/-- WL4_S1: BLE slot assignment requires bounded max_conns/slot/handle, no duplicate sibling handle,
    non-early-realloc qualification for multi-slot, and clear quarantine/rfkill. -/
theorem WL4_S1_ble_slot_safety
    (mc si hh h0 h1 h2 h3 qner qh rf qu : Int)
    (hmc : inFix61 mc) (hsi : inFix61 si) (hhh : inFix61 hh)
    (hh0 : inFix61 h0) (hh1 : inFix61 h1) (hh2 : inFix61 h2) (hh3 : inFix61 h3)
    (hqner : inFix61 qner) (hqh : inFix61 qh) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_ble_slot_ok_typed mc si hh h0 h1 h2 h3 qner qh rf qu = true) :
    1 <= mc /\ mc <= 4 /\ 0 <= si /\ si < mc /\ 0 <= hh /\ hh <= 3839 /\
    (mc > 1 -> qner = 1) /\ (si ≠ 0 -> h0 ≠ hh) /\ (si ≠ 1 -> h1 ≠ hh) /\
    (si ≠ 2 -> h2 ≠ hh) /\ (si ≠ 3 -> h3 ≠ hh) /\ qh = 0 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_ble_slot_ok_typed, wl, W hmc, W hsi, W hhh, W hh0, W hh1, W hh2,
    W hh3, W hqner, W hqh, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S2: Bonded BLE reconnect enforces active bond, exact epoch/peer/grant/slot match,
    16-byte SC+MITM key, unlocked vault, entropy, and clear rfkill/quarantine. -/
theorem WL4_S2_ble_bond_resume_safety
    (ba be pe ge sb kb hcikb sco mo vu eo rf qu : Int)
    (hba : inFix61 ba) (hbe : inFix61 be) (hpe : inFix61 pe) (hge : inFix61 ge)
    (hsb : inFix61 sb) (hkb : inFix61 kb) (hhcikb : inFix61 hcikb) (hsco : inFix61 sco)
    (hmo : inFix61 mo) (hvu : inFix61 vu) (heo : inFix61 eo) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_ble_bond_resume_ok_typed ba be pe ge sb kb hcikb sco mo vu eo rf qu = true) :
    ba = 1 /\ be = 1 /\ pe = 1 /\ ge = 1 /\ sb = 1 /\ kb = 16 /\ hcikb = 16 /\
    sco = 1 /\ mo = 1 /\ vu = 1 /\ eo = 1 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_ble_bond_resume_ok_typed, wl, W hba, W hbe, W hpe, W hge, W hsb,
    W hkb, W hhcikb, W hsco, W hmo, W hvu, W heo, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S3: v4 Wi-Fi initial auth strictly admits AKM 24 Group 20 GCMP-256 (no Rejected Groups)
    or initial FT-SAE AKM 9 Group 19 CCMP-128 with MDIE/MDID/R0KH and NO-FW-ROAM. -/
theorem WL4_S3_wifi_auth_safety
    (am akm gid h2e st rg mfpr mfpc pw gc bip owet mdie mdid meq r0 qea qnfr eo rf qu : Int)
    (ham : inFix61 am) (hakm : inFix61 akm) (hgid : inFix61 gid) (hh2e : inFix61 h2e)
    (hst : inFix61 st) (hrg : inFix61 rg) (hmfpr : inFix61 mfpr) (hmfpc : inFix61 mfpc)
    (hpw : inFix61 pw) (hgc : inFix61 gc) (hbip : inFix61 bip) (howet : inFix61 owet)
    (hmdie : inFix61 mdie) (hmdid : inFix61 mdid) (hmeq : inFix61 meq) (hr0 : inFix61 r0)
    (hqea : inFix61 qea) (hqnfr : inFix61 qnfr) (heo : inFix61 eo) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_wifi_auth_ok_typed am akm gid h2e st rg mfpr mfpc pw gc bip owet mdie mdid meq r0 qea qnfr eo rf qu = true) :
    h2e = 1 /\ st = 126 /\ mfpr = 1 /\ mfpc = 1 /\ owet = 0 /\ qea = 1 /\ eo = 1 /\ rf = 0 /\ qu = 0 /\
    ((am = 3 /\ akm = 24 /\ gid = 20 /\ rg = 0 /\ pw = 9 /\ gc = 9 /\ bip = 12) \/
     (am = 4 /\ akm = 9 /\ gid = 19 /\ pw = 4 /\ gc = 4 /\ bip = 6 /\ mdie = 1 /\ 1 <= mdid /\ mdid <= 65535 /\ meq = 1 /\ r0 = 1 /\ qnfr = 1)) := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_wifi_auth_ok_typed, wl, W ham, W hakm, W hgid, W hh2e, W hst,
    W hrg, W hmfpr, W hmfpc, W hpw, W hgc, W hbip, W howet, W hmdie, W hmdid, W hmeq, W hr0, W hqea, W hqnfr, W heo,
    W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S4: FT-SAE roam enforces AKM 9 lineage, CCMP+BIP+PMF, MDID/R0KH/R1KH/BSSID/RSNE/MIC,
    fresh distinct nonces, PMK-R1 slot, GTK/IGTK KDEs, and NO-FW-ROAM + FT-TX-FLUSH. -/
theorem WL4_S4_ft_roam_safety
    (pakm rakm pw gc bip mfpr mfpc mdid meq r0nz r0eq r1nz tb rsne mic fsn fan sne r1s gtk igtk qnfr qfl rf qu : Int)
    (hpakm : inFix61 pakm) (hrakm : inFix61 rakm) (hpw : inFix61 pw) (hgc : inFix61 gc)
    (hbip : inFix61 bip) (hmfpr : inFix61 mfpr) (hmfpc : inFix61 mfpc) (hmdid : inFix61 mdid)
    (hmeq : inFix61 meq) (hr0nz : inFix61 r0nz) (hr0eq : inFix61 r0eq) (hr1nz : inFix61 r1nz)
    (htb : inFix61 tb) (hrsne : inFix61 rsne) (hmic : inFix61 mic) (hfsn : inFix61 fsn)
    (hfan : inFix61 fan) (hsne : inFix61 sne) (hr1s : inFix61 r1s) (hgtk : inFix61 gtk)
    (higtk : inFix61 igtk) (hqnfr : inFix61 qnfr) (hqfl : inFix61 qfl) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_ft_roam_ok_typed pakm rakm pw gc bip mfpr mfpc mdid meq r0nz r0eq r1nz tb rsne mic fsn fan sne r1s gtk igtk qnfr qfl rf qu = true) :
    pakm = 9 /\ rakm = 9 /\ pw = 4 /\ gc = 4 /\ bip = 6 /\ mfpr = 1 /\ mfpc = 1 /\
    1 <= mdid /\ mdid <= 65535 /\ meq = 1 /\ r0nz = 1 /\ r0eq = 1 /\ r1nz = 1 /\
    tb = 1 /\ rsne = 1 /\ mic = 1 /\ fsn = 1 /\ fan = 1 /\ sne = 1 /\ r1s = 1 /\
    gtk = 1 /\ igtk = 1 /\ qnfr = 1 /\ qfl = 1 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_ft_roam_ok_typed, wl, W hpakm, W hrakm, W hpw, W hgc, W hbip,
    W hmfpr, W hmfpc, W hmdid, W hmeq, W hr0nz, W hr0eq, W hr1nz, W htb, W hrsne, W hmic, W hfsn, W hfan, W hsne,
    W hr1s, W hgtk, W higtk, W hqnfr, W hqfl, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S5: Failover route enforces epoch/fence coherence and non-downgrade on unauthenticated backups. -/
theorem WL4_S5_failover_route_safety
    (fe ub afu ez tm te rc din rte foe ocf rf qu : Int)
    (hfe : inFix61 fe) (hub : inFix61 ub) (hafu : inFix61 afu) (hez : inFix61 ez)
    (htm : inFix61 tm) (hte : inFix61 te) (hrc : inFix61 rc) (hdin : inFix61 din)
    (hrte : inFix61 rte) (hfoe : inFix61 foe) (hocf : inFix61 ocf) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_failover_route_ok_typed fe ub afu ez tm te rc din rte foe ocf rf qu = true) :
    fe = 1 /\ rte = 1 /\ foe = 1 /\ ocf = 1 /\ rf = 0 /\ qu = 0 /\
    (ub = 1 -> afu = 1 /\ ez = 3 /\ 1 <= tm /\ tm <= 2 /\ te = 1 /\ rc = 0 /\ din = 0) := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_failover_route_ok_typed, wl, W hfe, W hub, W hafu, W hez, W htm,
    W hte, W hrc, W hdin, W hrte, W hfoe, W hocf, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S6: BLE 0x59 promotion requires UART H4 or consumer-bound USB drain token with fenced siblings. -/
theorem WL4_S6_usb_drain_fence_safety
    (bk asf uda dge tse the tee tae sf soe rf qu : Int)
    (hbk : inFix61 bk) (hasf : inFix61 asf) (huda : inFix61 uda) (hdge : inFix61 dge)
    (htse : inFix61 tse) (hthe : inFix61 the) (htee : inFix61 tee) (htae : inFix61 tae)
    (hsf : inFix61 sf) (hsoe : inFix61 soe) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_usb_drain_fence_ok_typed bk asf uda dge tse the tee tae sf soe rf qu = true) :
    soe = 1 /\ rf = 0 /\ qu = 0 /\
    (bk = 1 \/ (bk = 2 /\ asf = 1 /\ uda = 0 /\ dge = 1 /\ tse = 1 /\ the = 1 /\ tee = 1 /\ tae = 1 /\ sf = 1)) := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_usb_drain_fence_ok_typed, wl, W hbk, W hasf, W huda, W hdge,
    W htse, W hthe, W htee, W htae, W hsf, W hsoe, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S7: Bond revocation ack requires valid bond_id, durable commit, epoch bump, wipe, and re-fence. -/
theorem WL4_S7_bond_revoke_safety
    (bid ro dc ea cw sr ooc rqc : Int)
    (hbid : inFix61 bid) (hro : inFix61 ro) (hdc : inFix61 dc) (hea : inFix61 ea)
    (hcw : inFix61 cw) (hsr : inFix61 sr) (hooc : inFix61 ooc) (hrqc : inFix61 rqc)
    (hok : os_net_wl_v4_access_os_wl_v4_bond_revoke_ok_typed bid ro dc ea cw sr ooc rqc = true) :
    1 <= bid /\ bid <= 4294967295 /\ ro = 1 /\ dc = 1 /\ ea = 1 /\ cw = 1 /\ sr = 1 /\ ooc = 1 /\ rqc = 1 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_bond_revoke_ok_typed, wl, W hbid, W hro, W hdc, W hea, W hcw,
    W hsr, W hooc, W hrqc, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S8: IPv4 OWE Cut 1 enforces IPv4-only, on-link pinned unicast gateway, no group frames,
    PUBLIC outbound TLS engine only, and resolver_count=0. -/
theorem WL4_S8_owe_v4_safety
    (owe h4 h6 gwol gwp smg grp ez tm te rc din rf qu : Int)
    (howe : inFix61 owe) (hh4 : inFix61 h4) (hh6 : inFix61 h6) (hgwol : inFix61 gwol)
    (hgwp : inFix61 gwp) (hsmg : inFix61 smg) (hgrp : inFix61 grp) (hez : inFix61 ez)
    (htm : inFix61 tm) (hte : inFix61 te) (hrc : inFix61 rc) (hdin : inFix61 din)
    (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_owe_v4_ok_typed owe h4 h6 gwol gwp smg grp ez tm te rc din rf qu = true) :
    owe = 1 /\ h4 = 1 /\ h6 = 0 /\ gwol = 1 /\ gwp = 1 /\ smg = 1 /\ grp = 0 /\
    ez = 3 /\ 1 <= tm /\ tm <= 2 /\ te = 1 /\ rc = 0 /\ din = 0 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_owe_v4_ok_typed, wl, W howe, W hh4, W hh6, W hgwol, W hgwp, W hsmg,
    W hgrp, W hez, W htm, W hte, W hrc, W hdin, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S9: Production activation gate enforces family 1..4, crypto prereq, AOSH1 v6, HAL, and qual bits. -/
theorem WL4_S9_activation_gate_safety
    (fam cp a6 hp rs qb rf qu : Int)
    (hfam : inFix61 fam) (hcp : inFix61 cp) (ha6 : inFix61 a6) (hhp : inFix61 hp)
    (hrs : inFix61 rs) (hqb : inFix61 qb) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_activation_gate_ok_typed fam cp a6 hp rs qb rf qu = true) :
    1 <= fam /\ fam <= 4 /\ cp = 1 /\ a6 = 1 /\ hp = 1 /\ rs = 1 /\ qb = 1 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_activation_gate_ok_typed, wl, W hfam, W hcp, W ha6, W hhp, W hrs,
    W hqb, W hrf, W hqu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S10: Policy v2 enforces version in {1,2}, forbids v2 on wired/Wasm/T1-WPAN tiers,
    restricts T1-WLAN to AKM 24 only, and requires at least one v4 feature on version 2. -/
theorem WL4_S10_policy_v2_safety
    (tier ver a24 mb bb ft o4 fo : Int)
    (htier : inFix61 tier) (hver : inFix61 ver) (ha24 : inFix61 a24) (hmb : inFix61 mb)
    (hbb : inFix61 bb) (hft : inFix61 ft) (ho4 : inFix61 o4) (hfo : inFix61 fo)
    (hok : os_net_wl_v4_access_os_wl_v4_policy_v2_ok_typed tier ver a24 mb bb ft o4 fo = true) :
    (ver = 1 \/ ver = 2) /\
    (ver = 2 -> tier = 7 \/ tier = 5 \/ tier = 8 \/ tier = 9) /\
    (ver = 2 /\ tier = 7 -> a24 = 1 /\ mb = 0 /\ bb = 0 /\ ft = 0 /\ o4 = 0 /\ fo = 0) /\
    (ver = 2 -> a24 = 1 \/ mb = 1 \/ bb = 1 \/ ft = 1 \/ o4 = 1 \/ fo = 1) /\
    (ver = 1 -> a24 = 0 /\ mb = 0 /\ bb = 0 /\ ft = 0 /\ o4 = 0 /\ fo = 0) := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_policy_v2_ok_typed, wl, W htier, W hver, W ha24, W hmb, W hbb,
    W hft, W ho4, W hfo, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S11: Bonded BLE LESC pairing enforces SC, MITM, bonding=1, allow_bond=1, 16-byte key, and curve/consent checks. -/
theorem WL4_S11_ble_bond_pair_safety
    (sc mitm bf ks hciks oc pxd dhn con eb rf qu eo ab : Int)
    (hsc : inFix61 sc) (hmitm : inFix61 mitm) (hbf : inFix61 bf) (hks : inFix61 ks)
    (hhciks : inFix61 hciks) (hoc : inFix61 oc) (hpxd : inFix61 pxd) (hdhn : inFix61 dhn)
    (hcon : inFix61 con) (heb : inFix61 eb) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (heo : inFix61 eo) (hab : inFix61 ab)
    (hok : os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed sc mitm bf ks hciks oc pxd dhn con eb rf qu eo ab = true) :
    sc = 1 /\ mitm = 1 /\ bf = 1 /\ ab = 1 /\ ks = 16 /\ hciks = 16 /\ oc = 1 /\ pxd = 1 /\
    dhn = 1 /\ con = 1 /\ eb = 1 /\ eo = 1 /\ rf = 0 /\ qu = 0 := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed, wl, W hsc, W hmitm, W hbf, W hks, W hhciks,
    W hoc, W hpxd, W hdhn, W hcon, W heb, W hrf, W hqu, W heo, W hab, aFxAddInt, aFxSubInt, dite_eq_ite,
    Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S12: Key installation enforces exact suite key_bytes (16 for CCMP, 32 for GCMP-256),
    valid auth_origin, already_installed=0, nonzero key, and clear rfkill/quarantine. -/
theorem WL4_S12_key_install_safety
    (kk kb knz ai rsc aa rf qu sid ao : Int)
    (hkk : inFix61 kk) (hkb : inFix61 kb) (hknz : inFix61 knz) (hai : inFix61 ai)
    (hrsc : inFix61 rsc) (haa : inFix61 aa) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hsid : inFix61 sid) (hao : inFix61 ao)
    (hok : os_net_wl_v4_access_os_wl_v4_key_install_ok_typed kk kb knz ai rsc aa rf qu sid ao = true) :
    1 <= kk /\ kk <= 3 /\ knz = 1 /\ ai = 0 /\ rsc = 1 /\ aa = 1 /\ rf = 0 /\ qu = 0 /\
    ((sid = 1 /\ kb = 16 /\ ao = 1) \/
     (sid = 2 /\ kb = 16 /\ (ao = 1 \/ ao = 2)) \/
     (sid = 3 /\ kb = 32 /\ ao = 1)) := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_key_install_ok_typed, wl, W hkk, W hkb, W hknz, W hai, W hrsc,
    W haa, W hrf, W hqu, W hsid, W hao, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

/-- WL4_S13: Suite-aware EAPOL RX enforces exact per-suite MIC length, wire key_len,
    exact per-message wire flags, and strict 64-bit replay counter monotonicity for M3 and GTK-M1
    across all three suites (v3 CCMP, FT-SAE CCMP, and AKM 24 GCMP-256). -/
theorem WL4_S13_eapol_rx_safety
    (mk ph dt dv rb eb kiz hl pw ack km ins sec ekd aeq mic rsne an kde hlr rhi rlo lhi llo ptki rf qu sid mb wkl : Int)
    (hmk : inFix61 mk) (hph : inFix61 ph) (hdt : inFix61 dt) (hdv : inFix61 dv)
    (hrb : inFix61 rb) (heb : inFix61 eb) (hkiz : inFix61 kiz) (hhl : inFix61 hl)
    (hpw : inFix61 pw) (hack : inFix61 ack) (hkm : inFix61 km) (hins : inFix61 ins)
    (hsec : inFix61 sec) (hekd : inFix61 ekd) (haeq : inFix61 aeq) (hmic : inFix61 mic)
    (hrsne : inFix61 rsne) (han : inFix61 an) (hkde : inFix61 kde) (hhlr : inFix61 hlr)
    (hrhi : inFix61 rhi) (hrlo : inFix61 rlo) (hlhi : inFix61 lhi) (hllo : inFix61 llo)
    (hptki : inFix61 ptki) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hsid : inFix61 sid) (hmb : inFix61 mb) (hwkl : inFix61 wkl)
    (hok : os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed mk ph dt dv rb eb kiz hl pw ack km ins sec ekd aeq mic rsne an kde hlr rhi rlo lhi llo ptki rf qu sid mb wkl = true) :
    dt = 2 /\ dv = 0 /\ rb = 0 /\ eb = 0 /\ kiz = 1 /\ hl = 1 /\ aeq = 1 /\ rf = 0 /\ qu = 0 /\
    (((sid = 1 \/ sid = 2) /\ mb = 16 /\ (((mk = 1 \/ mk = 2) /\ wkl = 16) \/ (mk = 3 /\ wkl = 0))) \/
     (sid = 3 /\ mb = 24 /\ (((mk = 1 \/ mk = 2) /\ wkl = 32) \/ (mk = 3 /\ wkl = 0)))) /\
    ((mk = 1 /\ ph = 1 /\ pw = 1 /\ ack = 1 /\ km = 0 /\ ins = 0 /\ sec = 0 /\ ekd = 0) \/
     (mk = 2 /\ (ph = 2 \/ ph = 3) /\ pw = 1 /\ ack = 1 /\ km = 1 /\ ins = 1 /\ sec = 1 /\ ekd = 1 /\
      mic = 1 /\ rsne = 1 /\ an = 1 /\ kde = 1 /\ (hlr = 0 \/ rhi > lhi \/ (rhi = lhi /\ rlo > llo))) \/
     (mk = 3 /\ ph = 3 /\ pw = 0 /\ ack = 1 /\ km = 1 /\ ins = 0 /\ sec = 1 /\ ekd = 1 /\
      ptki = 1 /\ mic = 1 /\ kde = 1 /\ (hlr = 0 \/ rhi > lhi \/ (rhi = lhi /\ rlo > llo)))) := by
  unfold os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed at hok
  simp +decide only [W hmk, W hph, W hdt, W hdv, W hrb, W heb, W hkiz, W hhl, W hpw, W hack, W hkm,
             W hins, W hsec, W hekd, W haeq, W hmic, W hrsne, W han, W hkde, W hhlr,
             W hrhi, W hrlo, W hlhi, W hllo, W hptki, W hrf, W hqu, W hsid, W hmb, W hwkl,
             Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, and_assoc, or_assoc, wl] at hok
  rcases hok with ⟨hdt2, hdv0, hrb0, heb0, hkiz1, hhl1, haeq1, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hrf0, hqu0, hsuite, hmsg⟩
  exact ⟨hdt2, hdv0, hrb0, heb0, hkiz1, hhl1, haeq1, hrf0, hqu0, hsuite, hmsg⟩

/-- WL4_S13b: Composed KRACK non-reinstall guard — even if a phase-3 retransmitted M3 with a
    fresh replay counter is admitted by WL4-R13 for ack generation, WL4-R12 rejects key
    reinstallation whenever already_installed = 1 across every suite and origin. -/
theorem WL4_S13b_retransmitted_m3_no_reinstall
    (kk kb knz rsc aa rf qu sid ao : Int)
    (hkk : inFix61 kk) (hkb : inFix61 kb) (hknz : inFix61 knz) (hrsc : inFix61 rsc)
    (haa : inFix61 aa) (hrf : inFix61 rf) (hqu : inFix61 qu) (hsid : inFix61 sid) (hao : inFix61 ao) :
    os_net_wl_v4_access_os_wl_v4_key_install_ok_typed kk kb knz 1 rsc aa rf qu sid ao = false := by
  simp +decide only [os_net_wl_v4_access_os_wl_v4_key_install_ok_typed, wl, W hkk, W hkb, W hknz, W hrsc, W haa,
    W hrf, W hqu, W hsid, W hao, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

-- ===========================================================================
-- 2. Mechanical Refinement Theorems Against Frozen v3 OsNetWlExtracted
-- ===========================================================================

/-- WL4_REF_R11: Initial FT-SAE AKM 9 acceptance implies frozen v3 Root 11 acceptance at (auth_mode=1, akm=8). -/
theorem WL4_REF_R11_ft_sae_implies_v3_root11
    (akm gid h2e st rg mfpr mfpc pw gc bip owet mdie mdid meq r0 qea qnfr eo rf qu : Int)
    (hakm : inFix61 akm) (hgid : inFix61 gid) (hh2e : inFix61 h2e) (hst : inFix61 st)
    (hrg : inFix61 rg) (hmfpr : inFix61 mfpr) (hmfpc : inFix61 mfpc) (hpw : inFix61 pw)
    (hgc : inFix61 gc) (hbip : inFix61 bip) (howet : inFix61 owet) (hmdie : inFix61 mdie)
    (hmdid : inFix61 mdid) (hmeq : inFix61 meq) (hr0 : inFix61 r0) (hqea : inFix61 qea)
    (hqnfr : inFix61 qnfr) (heo : inFix61 eo) (hrf : inFix61 rf) (hqu : inFix61 qu)
    (hok : os_net_wl_v4_access_os_wl_v4_wifi_auth_ok_typed 4 akm gid h2e st rg mfpr mfpc pw gc bip owet mdie mdid meq r0 qea qnfr eo rf qu = true) :
    os_net_wl_access_os_wl_wifi_auth_ok_typed 1 8 h2e st mfpr mfpc pw gc bip owet qea eo rf qu = true := by
  have hs := WL4_S3_wifi_auth_safety 4 akm gid h2e st rg mfpr mfpc pw gc bip owet mdie mdid meq r0 qea qnfr eo rf qu
    (by unfold inFix61; omega) hakm hgid hh2e hst hrg hmfpr hmfpc hpw hgc hbip howet hmdie hmdid hmeq hr0 hqea hqnfr heo hrf hqu hok
  rcases hs with ⟨hh2e1, hst1, hmfpr1, hmfpc1, howet0, hqea1, heo1, hrf0, hqu0, hbr⟩
  rcases hbr with ⟨h43, _⟩ | ⟨_, _, _, hpw4, hgc4, hbip6, _⟩
  · omega
  · subst hh2e1 hst1 hmfpr1 hmfpc1 howet0 hqea1 heo1 hrf0 hqu0 hpw4 hgc4 hbip6
    decide

/-- WL4_REF_R15: Bonded BLE LESC pairing at (bonding_flag=1, allow_bond=1) equals frozen v3 Root 15 at bonding_flag=0. -/
theorem WL4_REF_R15_ble_bond_pair_eq_v3_root15
    (sc mitm ks hciks oc pxd dhn con eb rf qu eo : Int)
    (hsc : inFix61 sc) (hmitm : inFix61 mitm) (hks : inFix61 ks) (hhciks : inFix61 hciks)
    (hoc : inFix61 oc) (hpxd : inFix61 pxd) (hdhn : inFix61 dhn) (hcon : inFix61 con)
    (heb : inFix61 eb) (hrf : inFix61 rf) (hqu : inFix61 qu) (heo : inFix61 eo) :
    os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed sc mitm 1 ks hciks oc pxd dhn con eb rf qu eo 1 =
    os_net_wl_access_os_wl_ble_pair_ok_typed sc mitm 0 ks hciks oc pxd dhn con eb rf qu eo := by
  apply Bool.eq_iff_iff.mpr
  unfold os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed os_net_wl_access_os_wl_ble_pair_ok_typed
  simp +decide only [W hsc, W hmitm, W hks, W hhciks, W hoc, W hpxd, W hdhn, W hcon, W heb, W hrf, W hqu, W heo,
    dite_const_false_eq_true, Bool.and_eq_true, decide_eq_true_eq,
             and_assoc, true_and, and_true, wl]

/-- WL4_REF_R13: Key install at (key_bytes=16, suite_id=1, auth_origin=1) equals frozen v3 Root 13. -/
theorem WL4_REF_R13_key_install_eq_v3_root13
    (kk knz ai rsc aa rf qu : Int)
    (hkk : inFix61 kk) (hknz : inFix61 knz) (hai : inFix61 ai)
    (hrsc : inFix61 rsc) (haa : inFix61 aa) (hrf : inFix61 rf) (hqu : inFix61 qu) :
    os_net_wl_v4_access_os_wl_v4_key_install_ok_typed kk 16 knz ai rsc aa rf qu 1 1 =
    os_net_wl_access_os_wl_key_install_ok_typed kk 16 knz ai rsc aa rf qu := by
  unfold os_net_wl_v4_access_os_wl_v4_key_install_ok_typed os_net_wl_access_os_wl_key_install_ok_typed
  simp +decide only [W hkk, W hknz, W hai, W hrsc, W haa, W hrf, W hqu, wl]
  by_cases h1 : 1 <= kk <;> by_cases h2 : kk <= 3 <;> by_cases h3 : knz = 1 <;>
    by_cases h4 : ai = 0 <;> by_cases h5 : rsc = 1 <;> by_cases h6 : aa = 1 <;>
    by_cases h7 : rf = 0 <;> by_cases h8 : qu = 0 <;>
    simp [h1, h2, h3, h4, h5, h6, h7, h8]

/-- WL4_REF_R12: EAPOL RX at suite_id=1, mic_bytes=16, and canonical wire_key_len equals frozen v3 Root 12. -/
theorem WL4_REF_R12_eapol_rx_eq_v3_root12
    (mk ph dt dv rb eb kiz hl pw ack km ins sec ekd aeq mic rsne an kde hlr rhi rlo lhi llo ptki rf qu : Int)
    (hmk : inFix61 mk) (hph : inFix61 ph) (hdt : inFix61 dt) (hdv : inFix61 dv)
    (hrb : inFix61 rb) (heb : inFix61 eb) (hkiz : inFix61 kiz) (hhl : inFix61 hl)
    (hpw : inFix61 pw) (hack : inFix61 ack) (hkm : inFix61 km) (hins : inFix61 ins)
    (hsec : inFix61 sec) (hekd : inFix61 ekd) (haeq : inFix61 aeq) (hmic : inFix61 mic)
    (hrsne : inFix61 rsne) (han : inFix61 an) (hkde : inFix61 kde) (hhlr : inFix61 hlr)
    (hrhi : inFix61 rhi) (hrlo : inFix61 rlo) (hlhi : inFix61 lhi) (hllo : inFix61 llo)
    (hptki : inFix61 ptki) (hrf : inFix61 rf) (hqu : inFix61 qu) :
    os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed mk ph dt dv rb eb kiz hl pw ack km ins sec ekd aeq mic rsne an kde hlr rhi rlo lhi llo ptki rf qu 1 16 (if mk = 1 \/ mk = 2 then 16 else 0) =
    os_net_wl_access_os_wl_eapol_rx_ok_typed mk ph dt dv rb eb kiz hl pw ack km ins sec ekd aeq mic rsne an kde hlr rhi rlo lhi llo ptki rf qu := by
  have hwkl : inFix61 (if mk = 1 \/ mk = 2 then 16 else 0) := by
    split <;> unfold inFix61 <;> omega
  apply Bool.eq_iff_iff.mpr
  unfold os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed os_net_wl_access_os_wl_eapol_rx_ok_typed
  unfold os_net_wl_access_os_wl_flag_p_typed
  simp only [W hmk, W hph, W hdt, W hdv, W hrb, W heb, W hkiz, W hhl, W hpw, W hack, W hkm,
             W hins, W hsec, W hekd, W haeq, W hmic, W hrsne, W han, W hkde, W hhlr,
             W hrhi, W hrlo, W hlhi, W hllo, W hptki, W hrf, W hqu, W hwkl,
             w0, w1, w2, w3, w16, w24, w32, w4294967295,
             dite_const_false_eq_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
             and_assoc]
  split
  · rename_i h12
    constructor
    · intro h
      rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, _, h25⟩
      exact ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, h25⟩
    · intro h
      rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, h25⟩
      exact ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23,
             Or.inl ⟨Or.inl trivial, trivial, Or.inl ⟨h12, rfl⟩⟩, h25⟩
  · rename_i hne
    constructor
    · intro h
      rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, _, h25⟩
      exact ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, h25⟩
    · intro h
      rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23, h25⟩
      have hmk3 : mk = 3 := by
        rcases h25 with (hbr1 | hbr2) | hbr3
        · exact False.elim (hne (Or.inl hbr1.1))
        · exact False.elim (hne (Or.inr hbr2.1))
        · exact hbr3.1
      exact ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12b, h13, h14, h15, h16, h17, h18, h19, h20, h21, h22, h23,
             Or.inl ⟨Or.inl trivial, trivial, Or.inr ⟨hmk3, rfl⟩⟩, h25⟩

-- ===========================================================================
-- 3. 26 Executable Accept/Reject Witnesses Across WL4-R1..WL4-R13
-- ===========================================================================

theorem WL4_W1_accept : os_net_wl_v4_access_os_wl_v4_ble_slot_ok_typed 4 2 102 100 101 (-1) 103 1 0 0 0 = true := by decide
theorem WL4_W1_reject : os_net_wl_v4_access_os_wl_v4_ble_slot_ok_typed 4 2 100 100 101 (-1) 103 1 0 0 0 = false := by decide

theorem WL4_W2_accept : os_net_wl_v4_access_os_wl_v4_ble_bond_resume_ok_typed 1 1 1 1 1 16 16 1 1 1 1 0 0 = true := by decide
theorem WL4_W2_reject : os_net_wl_v4_access_os_wl_v4_ble_bond_resume_ok_typed 1 1 1 1 1 16 16 1 1 0 1 0 0 = false := by decide

theorem WL4_W3_accept : os_net_wl_v4_access_os_wl_v4_wifi_auth_ok_typed 3 24 20 1 126 0 1 1 9 9 12 0 0 0 0 0 1 0 1 0 0 = true := by decide
theorem WL4_W3_reject : os_net_wl_v4_access_os_wl_v4_wifi_auth_ok_typed 3 24 21 1 126 0 1 1 9 9 12 0 0 0 0 0 1 0 1 0 0 = false := by decide

theorem WL4_W4_accept : os_net_wl_v4_access_os_wl_v4_ft_roam_ok_typed 9 9 4 4 6 1 1 4660 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 0 = true := by decide
theorem WL4_W4_reject : os_net_wl_v4_access_os_wl_v4_ft_roam_ok_typed 8 9 4 4 6 1 1 4660 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 0 = false := by decide

theorem WL4_W5_accept : os_net_wl_v4_access_os_wl_v4_failover_route_ok_typed 1 1 1 3 1 1 0 0 1 1 1 0 0 = true := by decide
theorem WL4_W5_reject : os_net_wl_v4_access_os_wl_v4_failover_route_ok_typed 1 1 1 2 1 1 0 0 1 1 1 0 0 = false := by decide

theorem WL4_W6_accept : os_net_wl_v4_access_os_wl_v4_usb_drain_fence_ok_typed 2 1 0 1 1 1 1 1 1 1 0 0 = true := by decide
theorem WL4_W6_reject : os_net_wl_v4_access_os_wl_v4_usb_drain_fence_ok_typed 2 1 1 1 1 1 1 1 1 1 0 0 = false := by decide

theorem WL4_W7_accept : os_net_wl_v4_access_os_wl_v4_bond_revoke_ok_typed 1 1 1 1 1 1 1 1 = true := by decide
theorem WL4_W7_reject : os_net_wl_v4_access_os_wl_v4_bond_revoke_ok_typed 1 1 0 1 1 1 1 1 = false := by decide

theorem WL4_W8_accept : os_net_wl_v4_access_os_wl_v4_owe_v4_ok_typed 1 1 0 1 1 1 0 3 1 1 0 0 0 0 = true := by decide
theorem WL4_W8_reject : os_net_wl_v4_access_os_wl_v4_owe_v4_ok_typed 1 1 0 1 1 1 1 3 1 1 0 0 0 0 = false := by decide

theorem WL4_W9_accept : os_net_wl_v4_access_os_wl_v4_activation_gate_ok_typed 1 1 1 1 1 1 0 0 = true := by decide
theorem WL4_W9_reject : os_net_wl_v4_access_os_wl_v4_activation_gate_ok_typed 1 0 1 1 1 1 0 0 = false := by decide

theorem WL4_W10_accept : os_net_wl_v4_access_os_wl_v4_policy_v2_ok_typed 7 2 1 0 0 0 0 0 = true := by decide
theorem WL4_W10_reject : os_net_wl_v4_access_os_wl_v4_policy_v2_ok_typed 1 2 1 0 0 0 0 0 = false := by decide

theorem WL4_W11_accept : os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed 1 1 1 16 16 1 1 1 1 1 0 0 1 1 = true := by decide
theorem WL4_W11_reject : os_net_wl_v4_access_os_wl_v4_ble_bond_pair_ok_typed 1 1 1 16 16 1 1 1 1 1 0 0 1 0 = false := by decide

theorem WL4_W12_accept : os_net_wl_v4_access_os_wl_v4_key_install_ok_typed 1 32 1 0 1 1 0 0 3 1 = true := by decide
theorem WL4_W12_reject : os_net_wl_v4_access_os_wl_v4_key_install_ok_typed 1 16 1 0 1 1 0 0 3 1 = false := by decide

theorem WL4_W13_accept : os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed 2 2 2 0 0 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 2 0 1 0 0 0 3 24 32 = true := by decide
theorem WL4_W13_reject : os_net_wl_v4_access_os_wl_v4_eapol_rx_ok_typed 2 2 2 0 0 0 1 1 1 1 1 1 1 1 1 1 1 1 1 1 0 2 0 1 0 0 0 3 16 32 = false := by decide

end OsNetWlV4Safety
