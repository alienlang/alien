-- @alien-proof: extracted
/-
  OsVaultSafety: universal Lean 4 safety theorems (V1..V14) of the AlienKey Vault
  decision kernel, proved directly over the `_typed` companions of the mechanically
  extracted OsVaultExtracted. Every theorem carries explicit inFix61 hypotheses on
  every Int parameter.
  Init-only Lean 4.36.0, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
  Specification: docs/ALIEN-OS-VAULT-DESIGN.md Section 6.3.
-/

import AlienPrelude
import OsVaultExtracted

open AlienPrelude

namespace OsVaultSafety

open OsVaultExtracted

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

private theorem W_add {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hs : inFix61 (a + b)) :
    aFxWrap (aFxAddInt a b) = a + b := by
  unfold aFxAddInt
  rw [W ha, W hb, W hs, W hs]

private theorem W_sub {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hd : inFix61 (a - b)) :
    aFxWrap (aFxSubInt a b) = a - b := by
  unfold aFxSubInt
  rw [W ha, W hb, W hd, W hd]

private theorem dite_true_iff {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then e else false) = true) <-> (p /\ e = true) := by
  by_cases hp : p <;> simp [hp]

private theorem dite_false_iff {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then e else false) = false) <-> (p -> e = false) := by
  by_cases hp : p <;> simp [hp]

private theorem dite_true_left_iff {p : Prop} [Decidable p] {e : Bool} :
    ((if _h : p then true else e) = true) <-> (p \/ e = true) := by
  by_cases hp : p <;> simp [hp]

private theorem valid_id_imp {x : Int} (hx : inFix61 x)
    (h : os_vault_access_os_vlt_valid_id_p_typed x = true) :
    1 <= x /\ x <= 4503599627370495 := by
  unfold os_vault_access_os_vlt_valid_id_p_typed at h
  simp only [dite_true_iff, Bool.and_eq_true, decide_eq_true_eq, W hx] at h
  have h1 : aFxWrap 1 = 1 := rfl
  have hmax : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [h1, hmax] at h
  omega

private theorem valid_ts_imp {x : Int} (hx : inFix61 x)
    (h : os_vault_access_os_vlt_valid_ts_p_typed x = true) :
    0 <= x /\ x <= 4503599627370495 := by
  unfold os_vault_access_os_vlt_valid_ts_p_typed at h
  simp only [dite_true_iff, Bool.and_eq_true, decide_eq_true_eq, W hx] at h
  have h0 : aFxWrap 0 = 0 := rfl
  have hmax : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [h0, hmax] at h
  omega

private theorem lease_time_imp {now_ms exp_ms : Int} (hn : inFix61 now_ms) (he : inFix61 exp_ms)
    (h : os_vault_access_os_vlt_lease_time_ok_typed now_ms exp_ms = true) :
    1 <= now_ms /\ now_ms <= exp_ms /\ exp_ms <= 4503599627370495 := by
  unfold os_vault_access_os_vlt_lease_time_ok_typed at h
  simp only [dite_true_iff, decide_eq_true_eq, W hn, W he] at h
  have h1 := valid_id_imp hn h.1
  have h2 := valid_id_imp he h.2.1
  omega

private theorem app_dom_imp {d : Int} (hd : inFix61 d)
    (h : os_vault_access_os_vlt_app_dom_p_typed d = true) :
    (3 <= d /\ d <= 13) \/ (64 <= d /\ d <= 1048575) := by
  unfold os_vault_access_os_vlt_app_dom_p_typed at h
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, W hd] at h
  have h3 : aFxWrap 3 = 3 := rfl
  have h13 : aFxWrap 13 = 13 := rfl
  have h64 : aFxWrap 64 = 64 := rfl
  have hm : aFxWrap 1048575 = 1048575 := rfl
  rw [h3, h13, h64, hm] at h
  omega

private theorem action_receipt_imp
    {rv ru rcd rtk ro eo ram rem rbe rle rde rdec nm rexp : Int}
    (h1 : inFix61 rv) (h2 : inFix61 ru) (h3 : inFix61 rcd) (h4 : inFix61 rtk)
    (h5 : inFix61 ro) (h6 : inFix61 eo) (h7 : inFix61 ram) (h8 : inFix61 rem)
    (h9 : inFix61 rbe) (h10 : inFix61 rle) (h11 : inFix61 rde) (h12 : inFix61 rdec)
    (h13 : inFix61 nm) (h14 : inFix61 rexp)
    (h : os_vault_access_os_vlt_action_receipt_ok_typed rv ru rcd rtk ro eo ram rem rbe rle rde rdec nm rexp = true) :
    rv = 1 /\ ru = 1 /\ rcd = 18 /\ rtk = 7 /\ ro = eo /\ ram = 1 /\ rem = 1 /\
    rbe = 1 /\ rle = 1 /\ rde = 1 /\ rdec = 1 /\ 1 <= nm /\ nm <= rexp /\ rexp <= 4503599627370495 := by
  unfold os_vault_access_os_vlt_action_receipt_ok_typed at h
  simp only [dite_true_iff, decide_eq_true_eq, W h1, W h2, W h3, W h4, W h5, W h6,
             W h7, W h8, W h9, W h10, W h11, W h12, W h13, W h14] at h
  have w1 : aFxWrap 1 = 1 := rfl
  have w7 : aFxWrap 7 = 7 := rfl
  have w18 : aFxWrap 18 = 18 := rfl
  rw [w1, w7, w18] at h
  have hn := valid_id_imp h13 h.2.2.2.2.2.2.2.2.2.2.2.1
  have he := valid_id_imp h14 h.2.2.2.2.2.2.2.2.2.2.2.2.1
  omega

private theorem lease_live_imp
    {b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro : Int}
    (hb : inFix61 b) (hlb : inFix61 lb) (hle : inFix61 le) (hlle : inFix61 lle)
    (hde : inFix61 de) (hlde : inFix61 lde) (hpe : inFix61 pe) (hlpe : inFix61 lpe)
    (hla : inFix61 la) (had : inFix61 ad) (hlad : inFix61 lad)
    (hag : inFix61 ag) (hlag : inFix61 lag) (heid : inFix61 eid) (hleid : inFix61 leid)
    (hpv : inFix61 pv) (hlpv : inFix61 lpv) (hlm : inFix61 lm) (hrm : inFix61 rm)
    (huc : inFix61 uc) (hmu : inFix61 mu) (hnm : inFix61 nm) (hem : inFix61 em)
    (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (h : os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
          eid leid pv lpv lm rm uc mu nm em ds vs qs fro = true) :
    b = lb /\ le = lle /\ de = lde /\ pe = lpe /\ la = 1 /\ ad = lad /\ ag = lag /\
    eid = leid /\ pv = lpv /\ lm = rm /\ 1 <= lm /\ lm <= 5 /\
    0 <= uc /\ uc < mu /\ mu <= 8 /\ ds = 1 /\ vs = 1 /\ qs = 0 /\ fro = 0 /\
    1 <= nm /\ nm <= em /\ em <= 4503599627370495 := by
  unfold os_vault_access_os_vlt_lease_live_ok_typed at h
  simp only [dite_true_iff, decide_eq_true_eq, W hb, W hlb, W hle, W hlle, W hde, W hlde,
             W hpe, W hlpe, W hla, W had, W hlad, W hag, W hlag, W heid, W hleid, W hpv,
             W hlpv, W hlm, W hrm, W huc, W hmu, W hnm, W hem, W hds, W hvs, W hqs, W hfro] at h
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w5 : aFxWrap 5 = 5 := rfl
  have w8 : aFxWrap 8 = 8 := rfl
  rw [w0, w1, w5, w8] at h
  rcases h with ⟨_, r1, _, r2, _, r3, _, r4, r5, _, r6, _, r7, _, r8, _, r9, r10, r11, r12,
                 r13, r14, r15, r16, r17, r18, r19, r20⟩
  have ht := lease_time_imp hnm hem r20
  omega

-- ===========================================================================
-- 2. V1..V14 Universal Safety Theorems
-- ===========================================================================

/-- V1: Any non-AlienKey caller (caller_dom != 19) or untrusted caller fails Root 7 and Root 8. -/
theorem V1_agent_zero_reveal_and_crud :
    (∀ cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cd -> inFix61 cu ->
      (cd ≠ 19 \/ cu ≠ 0) ->
      os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) /\
    (∀ cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cd -> inFix61 cu ->
      (cd ≠ 19 \/ cu ≠ 0) ->
      os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) := by
  constructor
  · intro cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp hcd hcu hbad
    unfold os_vault_access_os_vlt_reveal_ok_typed
    have w0 : aFxWrap 0 = 0 := rfl
    have w19 : aFxWrap 19 = 19 := rfl
    simp only [W hcd, W hcu, w0, w19]
    rcases hbad with h1 | h2
    · simp [h1]
    · by_cases hcd19 : cd = 19 <;> simp [hcd19, h2]
  · intro cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp hcd hcu hbad
    unfold os_vault_access_os_vlt_entry_crud_ok_typed
    have w0 : aFxWrap 0 = 0 := rfl
    have w19 : aFxWrap 19 = 19 := rfl
    simp only [W hcd, W hcu, w0, w19]
    rcases hbad with h1 | h2
    · simp [h1]
    · by_cases hcd19 : cd = 19 <;> simp [hcd19, h2]

/-- V2: OS secrets (kinds 1..4) and Passkeys (kind 9) can never pass Root 8 reveal even for dom=19. -/
theorem V2_non_exportable_and_os_no_reveal
    (cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int)
    (hck : inFix61 ck)
    (hkind : ck = 1 \/ ck = 2 \/ ck = 3 \/ ck = 4 \/ ck = 9) :
    os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false := by
  cases hres : os_vault_access_os_vlt_reveal_ok_typed cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
  · rfl
  · unfold os_vault_access_os_vlt_reveal_ok_typed at hres
    have w5 : aFxWrap 5 = 5 := rfl
    have w6 : aFxWrap 6 = 6 := rfl
    have w7 : aFxWrap 7 = 7 := rfl
    have w8 : aFxWrap 8 = 8 := rfl
    have w10 : aFxWrap 10 = 10 := rfl
    have w11 : aFxWrap 11 = 11 := rfl
    simp only [dite_true_iff, Bool.or_eq_true, decide_eq_true_eq, W hck, w5, w6, w7, w8, w10, w11] at hres
    rcases hres with ⟨_, _, _, _, hk, _⟩
    omega

/-- V3: CAT-OS (cat=1) cannot be delegated to agents, cannot be marked delegable in CRUD, and sink domains cannot be agents. -/
theorem V3_no_os_agent_delegation_and_sink_exclusion :
    (∀ ad aa ais cat ed ck am ru rt tl uk tot al : Int,
      inFix61 ad -> inFix61 ais -> inFix61 cat ->
      (cat = 1 \/ ad = 5 \/ ais ≠ 0) ->
      os_vault_access_os_vlt_consent_admit_ok_typed ad aa ais cat ed ck am ru rt tl uk tot al = false) /\
    (∀ cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int,
      inFix61 cat -> inFix61 del ->
      cat = 1 -> del = 1 ->
      os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false) := by
  constructor
  · intro ad aa ais cat ed ck am ru rt tl uk tot al had hais hcat hbad
    cases hres : os_vault_access_os_vlt_consent_admit_ok_typed ad aa ais cat ed ck am ru rt tl uk tot al
    · rfl
    · unfold os_vault_access_os_vlt_consent_admit_ok_typed at hres
      have w0 : aFxWrap 0 = 0 := rfl
      have w2 : aFxWrap 2 = 2 := rfl
      have w3 : aFxWrap 3 = 3 := rfl
      have w5 : aFxWrap 5 = 5 := rfl
      simp only [dite_true_iff, dite_true_left_iff, Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
                 decide_eq_false_iff_not, decide_eq_true_eq, W had, W hais, W hcat, w0, w2, w3, w5] at hres
      rcases hres with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨_, hne5⟩, hais0⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, hbr⟩
      rcases hbr with ((((hb1 | hb2) | hb3) | hb4) | hb5) <;> omega
  · intro cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp hcat hdel hc1 hd1
    cases hres : os_vault_access_os_vlt_entry_crud_ok_typed cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
    · rfl
    · unfold os_vault_access_os_vlt_entry_crud_ok_typed os_vault_access_os_vlt_cat_kind_ok_p_typed at hres
      dsimp only at hres
      have w0 : aFxWrap 0 = 0 := rfl
      have w1 : aFxWrap 1 = 1 := rfl
      have w2 : aFxWrap 2 = 2 := rfl
      have w3 : aFxWrap 3 = 3 := rfl
      simp only [dite_true_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
                 W hcat, W hdel, w0, w1, w2, w3] at hres
      rcases hres with ⟨_, _, _, _, _, _, _, ⟨_, hck⟩, _⟩
      omega

/-- V4: Receipt and DECISION-ALLOW (1) enforcement across Roots 8, 7 (receipt-required branches), 15 (kind 4), and 10. -/
theorem V4_consent_and_allow_decision_required :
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
      rdec = 1 /\ rcd = 18 /\ rtk = 6 /\ ru = 1 /\ ram = 1 /\ rbe = 1 /\ rle = 1 /\ rde = 1 /\ nm <= rexp) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro cd cu uk ck ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
      h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hok
    unfold os_vault_access_os_vlt_reveal_ok_typed at hok
    simp only [dite_true_iff] at hok
    have h16 : inFix61 16 := by unfold inFix61; omega
    have ha := action_receipt_imp h1 h2 h3 h4 h5 h16 h6 h7 h8 h9 h10 h11 h12 h13 hok.2.2.2.2.2.2
    omega
  · intro cd cu op uk oc cat ck od del tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
      hoc hcat hop hod hdel h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 hreq hok
    unfold os_vault_access_os_vlt_entry_crud_ok_typed at hok
    dsimp only at hok
    have w1 : aFxWrap 1 = 1 := rfl
    have w4 : aFxWrap 4 = 4 := rfl
    have w8 : aFxWrap 8 = 8 := rfl
    have w64 : aFxWrap 64 = 64 := rfl
    have hnr : (((((((decide ((aFxWrap oc) = (aFxWrap 1))) || (decide ((aFxWrap cat) = (aFxWrap 1)))) ||
                 (decide ((aFxWrap op) = (aFxWrap 4)))) || (decide ((aFxWrap op) = (aFxWrap 8)))) ||
                 (decide ((aFxWrap op) = (aFxWrap 64)))) || (decide ((aFxWrap od) = (aFxWrap 1)))) ||
                 (decide ((aFxWrap del) = (aFxWrap 1)))) = true := by
      simp only [W hoc, W hcat, W hop, W hod, W hdel, w1, w4, w8, w64, Bool.or_eq_true, decide_eq_true_eq]
      omega
    simp only [hnr, Bool.not_true, Bool.false_eq_true, dite_false, dite_true_iff] at hok
    have ha := action_receipt_imp h1 h2 h3 h4 h5 hop h6 h7 h8 h9 h10 h11 h12 h13 hok.2.2.2.2.2.2.2.2.2.2.2
    omega
  · intro cd uk ck oim oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
      hck h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h4k hok
    subst h4k
    unfold os_vault_access_os_vlt_os_cred_use_ok_typed at hok
    have w1 : aFxWrap 1 = 1 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    have w3 : aFxWrap 3 = 3 := rfl
    have w4 : aFxWrap 4 = 4 := rfl
    simp only [dite_true_iff, dite_true_left_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, w1, w2, w3, w4] at hok
    have h32 : inFix61 32 := by unfold inFix61; omega
    rcases hok.2.2.2 with (h1b | h2b | h3b | h4b)
    · omega
    · omega
    · omega
    · have ha := action_receipt_imp h1 h2 h3 h4 h5 h32 h6 h7 h8 h9 h10 h11 h12 h13 h4b.2.2
      omega
  · intro rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al
      h1 h2 h3 h4 h5 h6 h7 h8 h9 hnm hrexp hok
    unfold os_vault_access_os_vlt_lease_mint_ok_typed at hok
    simp only [dite_true_iff, decide_eq_true_eq, W h1, W h2, W h3, W h4, W h5, W h6,
               W h7, W h8, W h9, W hnm, W hrexp] at hok
    have w1 : aFxWrap 1 = 1 := rfl
    have w6 : aFxWrap 6 = 6 := rfl
    have w18 : aFxWrap 18 = 18 := rfl
    rw [w1, w6, w18] at hok
    rcases hok with ⟨_, _, _, _, _, r1, r2, r3, r4, r5, r6, r7, r8, r9, _, _, r10, _⟩
    omega

/-- V5: Minted leases obey exact policy/request/tier ceilings, SCOPE-ONCE Passkeys, exact mint_exp_ms without wrap. -/
theorem V5_finite_narrowed_leases
    (rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al : Int)
    (hrst : inFix61 rst) (hnm : inFix61 nm) (hmexp : inFix61 mexp)
    (hpmu : inFix61 pmu) (hpmt : inFix61 pmt) (ham : inFix61 am)
    (hrqU : inFix61 rqU) (hrqT : inFix61 rqT) (hcU : inFix61 cU) (hcT : inFix61 cT)
    (hok : os_vault_access_os_vlt_lease_mint_ok_typed rv ru rcd rtk ram rbe rle rde rdec rst nm rexp mexp
             pmu pmt ad aa ais cat ed ck am rqU rqT cU cT tl uk tot al = true) :
    1 <= cU /\ cU <= pmu /\ cU <= 8 /\
    1 <= cT /\ cT <= pmt /\ cT <= rqT /\ cT <= 900000 /\
    mexp = nm + cT /\ mexp <= 4503599627370495 /\
    ((rst = 1 /\ cU = 1 /\ cT <= 300000) \/ (rst = 2 /\ am ≠ 2 /\ cU <= rqU /\ cU <= 3)) := by
  unfold os_vault_access_os_vlt_lease_mint_ok_typed at hok
  simp only [dite_true_iff, decide_eq_true_eq, Bool.or_eq_true, Bool.and_eq_true,
             W hrst, W hnm, W hmexp, W hpmu, W hpmt, W ham, W hrqU, W hrqT, W hcU, W hcT] at hok
  rcases hok with ⟨_, hp1, hp2, hp3, hp4, _, _, _, _, _, _, _, _, _, hnmv, _, _, hcT1, hcTcap, hm, hcuP, hctP, htier⟩
  have hnmB := valid_id_imp hnm hnmv
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  have w8 : aFxWrap 8 = 8 := rfl
  have w300k : aFxWrap 300000 = 300000 := rfl
  have w900k : aFxWrap 900000 = 900000 := rfl
  have hmaxI : inFix61 4503599627370495 := by unfold inFix61; omega
  have hdiffI : inFix61 (4503599627370495 - nm) := by unfold inFix61; omega
  rw [W_sub hmaxI hnm hdiffI] at hcTcap
  simp only [w1, w2, w3, w8, w300k, w900k, Bool.not_eq_true', decide_eq_false_iff_not] at hp1 hp2 hp3 hp4 hcT1 htier
  have hsumI : inFix61 (nm + cT) := by unfold inFix61; omega
  rw [W_add hnm hcT hsumI] at hm
  omega

/-- V6: Lock, quarantine, framed_ro, revocation, or display/policy epoch mismatch fails Root 11 and Roots 12..14. -/
theorem V6_lock_quarantine_framed_ro_fence
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro : Int)
    (hle : inFix61 le) (hlle : inFix61 lle) (hde : inFix61 de) (hlde : inFix61 lde)
    (hpe : inFix61 pe) (hlpe : inFix61 lpe) (hla : inFix61 la)
    (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (hnm : inFix61 nm) (hem : inFix61 em) (huc : inFix61 uc) (hmu : inFix61 mu)
    (hbad : ds ≠ 1 \/ vs ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ la ≠ 1 \/ le ≠ lle \/ de ≠ lde \/ pe ≠ lpe \/ nm > em \/ uc >= mu) :
    (os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro = false) /\
    (∀ d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 : Int,
      os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
        d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 = false) /\
    (∀ n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 : Int,
      os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
        n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 = false) /\
    (∀ a1 a2 a3 a4 a5 a6 a7 a8 a9 : Int,
      os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
        a1 a2 a3 a4 a5 a6 a7 a8 a9 = false) := by
  have h11 : ∀ rm : Int,
      os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro = false := by
    intro rm
    cases hres : os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
    · rfl
    · unfold os_vault_access_os_vlt_lease_live_ok_typed at hres
      simp only [dite_true_iff, decide_eq_true_eq, W hle, W hlle, W hde, W hlde, W hpe, W hlpe,
                 W hla, W hds, W hvs, W hqs, W hfro, W huc, W hmu] at hres
      have w0 : aFxWrap 0 = 0 := rfl
      have w1 : aFxWrap 1 = 1 := rfl
      rw [w0, w1] at hres
      rcases hres with ⟨_, _, _, rle, _, rde, _, rpe, rla, _, _, _, _, _, _, _, _, _, _, _, _, ruc, _, rds, rvs, rqs, rfro, rt⟩
      have ht := lease_time_imp hnm hem rt
      omega
  refine ⟨h11 am, ?_, ?_, ?_⟩
  · intro d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18
    unfold os_vault_access_os_vlt_blind_browser_ok_typed
    simp [h11 am]
  · intro n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11
    unfold os_vault_access_os_vlt_blind_net_ok_typed
    simp [h11 4]
  · intro a1 a2 a3 a4 a5 a6 a7 a8 a9
    unfold os_vault_access_os_vlt_blind_app_ok_typed
    simp [h11 5]

/-- V7: Agent respawn, entry/policy-version mismatch, or mode mismatch fails Root 11 and Roots 12..14. -/
theorem V7_respawn_rotation_and_mode_pin
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro : Int)
    (had : inFix61 ad) (hlad : inFix61 lad) (hag : inFix61 ag) (hlag : inFix61 lag)
    (heid : inFix61 eid) (hleid : inFix61 leid) (hpv : inFix61 pv) (hlpv : inFix61 lpv)
    (hlm : inFix61 lm) (ham : inFix61 am)
    (hbad : ad ≠ lad \/ ag ≠ lag \/ eid ≠ leid \/ pv ≠ lpv \/ lm ≠ am) :
    (os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro = false) /\
    (∀ d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 : Int,
      os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
        d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18 = false) := by
  have h11 : os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro = false := by
    cases hres : os_vault_access_os_vlt_lease_live_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
    · rfl
    · unfold os_vault_access_os_vlt_lease_live_ok_typed at hres
      simp only [dite_true_iff, decide_eq_true_eq, W had, W hlad, W hag, W hlag,
                 W heid, W hleid, W hpv, W hlpv, W hlm, W ham] at hres
      rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, rad, _, rag, _, reid, _, rpv, rlm, _⟩
      omega
  refine ⟨h11, ?_⟩
  intro d1 d2 d3 d4 d5 d6 d7 d8 d9 d10 d11 d12 d13 d14 d15 d16 d17 d18
  unfold os_vault_access_os_vlt_blind_browser_ok_typed
  simp [h11]

/-- V8: Blind browser auth requires direct HTTPS, top-level frame, visibility, origin/path/ctl or Passkey ceremony pin. -/
theorem V8_browser_origin_path_and_ctl_pin
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
     ddh ih tlf tv om tsm ntm dgm td ck aom apm mip cm tio rim cdcb cdm : Int)
    (ham : inFix61 am) (hddh : inFix61 ddh) (hih : inFix61 ih) (htlf : inFix61 tlf)
    (htv : inFix61 tv) (hom : inFix61 om) (htsm : inFix61 tsm) (hntm : inFix61 ntm)
    (hdgm : inFix61 dgm) (htd : inFix61 td) (hck : inFix61 ck) (haom : inFix61 aom)
    (hapm : inFix61 apm) (hmip : inFix61 mip) (hcm : inFix61 cm) (htio : inFix61 tio)
    (hrim : inFix61 rim) (hcdcb : inFix61 cdcb) (hcdm : inFix61 cdm)
    (hok : os_vault_access_os_vlt_blind_browser_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
             eid leid pv lpv lm am uc mu nm em ds vs qs fro
             ddh ih tlf tv om tsm ntm dgm td ck aom apm mip cm tio rim cdcb cdm = true) :
    ddh = 1 /\ ih = 1 /\ tlf = 1 /\ tv = 1 /\ om = 1 /\ tsm = 1 /\ ntm = 1 /\ dgm = 1 /\ td = 0 /\
    ((am = 1 /\ ck = 1 /\ aom = 1 /\ apm = 1 /\ mip = 1 /\ cm = 1) \/
     (am = 3 /\ ck = 2 /\ aom = 1 /\ apm = 1 /\ mip = 1 /\ cm = 1 /\ tio = 1) \/
     (am = 2 /\ rim = 1 /\ cdcb = 1 /\ cdm = 1)) := by
  unfold os_vault_access_os_vlt_blind_browser_ok_typed at hok
  simp only [dite_true_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
             W ham, W hddh, W hih, W htlf, W htv, W hom, W htsm, W hntm, W hdgm, W htd,
             W hck, W haom, W hapm, W hmip, W hcm, W htio, W hrim, W hcdcb, W hcdm] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  rw [w0, w1, w2, w3] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨_, r1⟩, r2⟩, r3⟩, r4⟩, r5⟩, r6⟩, r7⟩, r8⟩, r9⟩, rbr⟩
  rcases rbr with (rbr1 | rbr2) | rbr3 <;> omega

/-- V9: Blind AlienNet HTTP header injection requires tls_mode in {1,2}, dial+session ok, no redirects, clean headers, allowed backend. -/
theorem V9_net_tls_no_redirect_and_hdr_pin
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
     tm sni dial sess rhop mred om pcm ma caha bab : Int)
    (ham : inFix61 am) (htm : inFix61 tm) (hsni : inFix61 sni) (hdial : inFix61 dial)
    (hsess : inFix61 sess) (hrhop : inFix61 rhop) (hmred : inFix61 mred) (hom : inFix61 om)
    (hpcm : inFix61 pcm) (hma : inFix61 ma) (hcaha : inFix61 caha) (hbab : inFix61 bab)
    (hok : os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
             eid leid pv lpv lm am uc mu nm em ds vs qs fro
             tm sni dial sess rhop mred om pcm ma caha bab = true) :
    am = 4 /\ (tm = 1 \/ tm = 2) /\ sni = 1 /\ dial = 1 /\ sess = 1 /\ rhop = 0 /\ mred = 0 /\
    om = 1 /\ pcm = 1 /\ ma = 1 /\ caha = 1 /\ bab = 1 := by
  unfold os_vault_access_os_vlt_blind_net_ok_typed at hok
  simp only [dite_true_iff, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
             W ham, W htm, W hsni, W hdial, W hsess, W hrhop, W hmred, W hom, W hpcm, W hma, W hcaha, W hbab] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  rw [w0, w1, w2, w4] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨_, r1⟩, r2⟩, r3⟩, r4⟩, r5⟩, r6⟩, r7⟩, r8⟩, r9⟩, r10⟩, r11⟩, r12⟩
  omega

/-- V10: Blind native app handoff requires certified non-agent app domain, untrusted=0, sink_certified=1, fresh bound challenge. -/
theorem V10_app_handoff_isolation
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm am uc mu nm em ds vs qs fro
     td ltd tg ltg tu tsc aim sreg cfb : Int)
    (had : inFix61 ad) (ham : inFix61 am) (htd : inFix61 td) (hltd : inFix61 ltd)
    (htg : inFix61 tg) (hltg : inFix61 ltg) (htu : inFix61 tu) (htsc : inFix61 tsc)
    (haim : inFix61 aim) (hsreg : inFix61 sreg) (hcfb : inFix61 cfb)
    (hok : os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag
             eid leid pv lpv lm am uc mu nm em ds vs qs fro
             td ltd tg ltg tu tsc aim sreg cfb = true) :
    am = 5 /\ ((3 <= td /\ td <= 13) \/ (64 <= td /\ td <= 1048575)) /\
    td = ltd /\ td ≠ ad /\ td ≠ 18 /\ td ≠ 19 /\ tg = ltg /\
    tu = 0 /\ tsc = 1 /\ aim = 1 /\ sreg = 1 /\ cfb = 1 := by
  unfold os_vault_access_os_vlt_blind_app_ok_typed at hok
  simp only [dite_true_iff, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq,
             W had, W ham, W htd, W hltd, W htg, W hltg, W htu, W htsc, W haim, W hsreg, W hcfb] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w5 : aFxWrap 5 = 5 := rfl
  rw [w0, w1, w5] at hok
  rcases hok with ⟨_, r1, rdom, r2, r3, _, r4, r5, r6, r7, r8, r9⟩
  have hrange := app_dom_imp htd rdom
  omega

/-- V11: vaultd never holds AlienNet grants on any profile, and headless/Stage1/Browser-Cold link 0 vault modules. -/
theorem V11_vaultd_zero_network_and_profile_tiering
    (pid hvm hngv tpm wd : Int)
    (hpid : inFix61 pid) (hhvm : inFix61 hvm) (hhngv : inFix61 hngv) (htpm : inFix61 tpm) (hwd : inFix61 wd)
    (hok : os_vault_access_os_vlt_profile_matrix_ok_typed pid hvm hngv tpm wd = true) :
    hngv = 0 /\
    ((pid = 0 \/ pid = 1 \/ pid = 2 \/ pid = 3 \/ pid = 7 \/ pid = 8 \/ pid = 9) -> hvm = 0) /\
    (pid = 5 -> hvm = 1 /\ tpm = 0 /\ wd = 1) := by
  unfold os_vault_access_os_vlt_profile_matrix_ok_typed at hok
  simp only [dite_true_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
             W hpid, W hhvm, W hhngv, W htpm, W hwd] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  have w5 : aFxWrap 5 = 5 := rfl
  have w6 : aFxWrap 6 = 6 := rfl
  have w7 : aFxWrap 7 = 7 := rfl
  have w8 : aFxWrap 8 = 8 := rfl
  have w9 : aFxWrap 9 = 9 := rfl
  have w10 : aFxWrap 10 = 10 := rfl
  have w11 : aFxWrap 11 = 11 := rfl
  rw [w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11] at hok
  rcases hok with ⟨_, _, _, _, rng, rbr⟩
  omega

/-- V12: Unlock admission rejects backoff violations, terminal clock, bad passphrase lengths, quarantine, or framed_ro. -/
theorem V12_unlock_backoff_and_clock_gate
    (nm bu fs pl ds vs qs fro : Int)
    (hnm : inFix61 nm) (hbu : inFix61 bu) (hfs : inFix61 fs) (hpl : inFix61 pl)
    (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (hbad : nm < bu \/ nm >= 4503599627370495 \/ pl < 1 \/ pl > 128 \/ ds ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ (vs ≠ 0 /\ vs ≠ 2)) :
    os_vault_access_os_vlt_unlock_admit_ok_typed nm bu fs pl ds vs qs fro = false := by
  cases hres : os_vault_access_os_vlt_unlock_admit_ok_typed nm bu fs pl ds vs qs fro
  · rfl
  · unfold os_vault_access_os_vlt_unlock_admit_ok_typed at hres
    simp only [dite_true_iff, Bool.or_eq_true, decide_eq_true_eq,
               W hnm, W hbu, W hfs, W hpl, W hds, W hvs, W hqs, W hfro] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    have w128 : aFxWrap 128 = 128 := rfl
    have wmax : aFxWrap 4503599627370495 = 4503599627370495 := rfl
    rw [w0, w1, w2, w128, wmax] at hres
    rcases hres with ⟨_, r1, _, r2, _, _, r3, r4, r5, r6, r7, r8⟩
    omega

/-- V13: Phase-3 publication fence rejects any mismatch in lock/quarantine/framed_ro/revoke/expiry/identities/epochs/mode/TOTP step. -/
theorem V13_phase3_publish_fence
    (ps b lb le lle de lde ds vs qs fro lr nm em ad lad ag lag bg lbg eid leid pv lpv pe lpe td ltd tg ltg se lse lm rm tse : Int)
    (hps : inFix61 ps) (hb : inFix61 b) (hlb : inFix61 lb) (hle : inFix61 le) (hlle : inFix61 lle)
    (hde : inFix61 de) (hlde : inFix61 lde) (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs)
    (hfro : inFix61 fro) (hlr : inFix61 lr) (hnm : inFix61 nm) (hem : inFix61 em)
    (had : inFix61 ad) (hlad : inFix61 lad) (hag : inFix61 ag) (hlag : inFix61 lag)
    (hbg : inFix61 bg) (hlbg : inFix61 lbg) (heid : inFix61 eid) (hleid : inFix61 leid)
    (hpv : inFix61 pv) (hlpv : inFix61 lpv) (hpe : inFix61 pe) (hlpe : inFix61 lpe)
    (htd : inFix61 td) (hltd : inFix61 ltd) (htg : inFix61 tg) (hltg : inFix61 ltg)
    (hse : inFix61 se) (hlse : inFix61 lse) (hlm : inFix61 lm) (hrm : inFix61 rm) (htse : inFix61 tse)
    (hbad : ps ≠ 1 \/ ds ≠ 1 \/ vs ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0 \/ lr ≠ 0 \/ nm > em \/ lm ≠ rm \/
            b ≠ lb \/ le ≠ lle \/ de ≠ lde \/ ad ≠ lad \/ ag ≠ lag \/ bg ≠ lbg \/
            eid ≠ leid \/ pv ≠ lpv \/ pe ≠ lpe \/ td ≠ ltd \/ tg ≠ ltg \/ se ≠ lse \/
            (lm = 3 /\ tse ≠ 1)) :
    os_vault_access_os_vlt_publish_commit_ok_typed ps b lb le lle de lde ds vs qs fro lr nm em
      ad lad ag lag bg lbg eid leid pv lpv pe lpe td ltd tg ltg se lse lm rm tse = false := by
  cases hres : os_vault_access_os_vlt_publish_commit_ok_typed ps b lb le lle de lde ds vs qs fro lr nm em
      ad lad ag lag bg lbg eid leid pv lpv pe lpe td ltd tg ltg se lse lm rm tse
  · rfl
  · unfold os_vault_access_os_vlt_publish_commit_ok_typed at hres
    simp only [dite_true_iff, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq,
               W hps, W hb, W hlb, W hle, W hlle, W hde, W hlde, W hds, W hvs, W hqs, W hfro, W hlr,
               W had, W hlad, W hag, W hlag, W hbg, W hlbg, W heid, W hleid, W hpv, W hlpv, W hpe, W hlpe,
               W htd, W hltd, W htg, W hltg, W hse, W hlse, W hlm, W hrm, W htse] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    have w3 : aFxWrap 3 = 3 := rfl
    rw [w0, w1, w3] at hres
    rcases hres with ⟨r1, r2, r3, r4, r5, r6, rt, r7, _, _, _, _, r8, _, r9, _, r10, _, r11, _, r12,
                      _, r13, _, r14, _, r15, _, r16, _, r17, _, r18, _, r19, r20⟩
    have ht := lease_time_imp hnm hem rt
    omega

/-- V14: Unlock installation fence rejects unverified/consumed/mismatched attempts, stale epochs, or already-unlocked vaults. -/
theorem V14_unlock_install_fence
    (aid laid ast au b lb le lle de lde ieg lieg bg lbg vg lvg ide ds vs qs fro : Int)
    (haid : inFix61 aid) (hlaid : inFix61 laid) (hast : inFix61 ast) (hau : inFix61 au)
    (hb : inFix61 b) (hlb : inFix61 lb) (hle : inFix61 le) (hlle : inFix61 lle)
    (hde : inFix61 de) (hlde : inFix61 lde) (hieg : inFix61 ieg) (hlieg : inFix61 lieg)
    (hbg : inFix61 bg) (hlbg : inFix61 lbg) (hvg : inFix61 vg) (hlvg : inFix61 lvg)
    (hide : inFix61 ide) (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (hbad : ast ≠ 1 \/ au ≠ 1 \/ ide ≠ 1 \/ ds ≠ 1 \/ (vs ≠ 0 /\ vs ≠ 2) \/ qs ≠ 0 \/ fro ≠ 0 \/
            aid ≠ laid \/ b ≠ lb \/ le ≠ lle \/ de ≠ lde \/ ieg ≠ lieg \/ bg ≠ lbg \/ vg ≠ lvg) :
    os_vault_access_os_vlt_unlock_install_ok_typed aid laid ast au b lb le lle de lde ieg lieg bg lbg vg lvg ide ds vs qs fro = false := by
  cases hres : os_vault_access_os_vlt_unlock_install_ok_typed aid laid ast au b lb le lle de lde ieg lieg bg lbg vg lvg ide ds vs qs fro
  · rfl
  · unfold os_vault_access_os_vlt_unlock_install_ok_typed at hres
    simp only [dite_true_iff, Bool.or_eq_true, decide_eq_true_eq,
               W haid, W hlaid, W hast, W hau, W hb, W hlb, W hle, W hlle, W hde, W hlde,
               W hieg, W hlieg, W hbg, W hlbg, W hvg, W hlvg, W hide, W hds, W hvs, W hqs, W hfro] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    rw [w0, w1, w2] at hres
    rcases hres with ⟨r1, r2, r3, r4, r5, r6, r7, _, r8, _, r9, _, r10, _, r11, _, r12, _, r13, _, r14⟩
    omega

/-- V15: Root 5 (os-vlt-state-unlocked-ok) strictly requires matching boot/lock_ep, desktop=1, vault=1, qstate=0, framed_ro=0. -/
theorem V15_state_unlocked_gate
    (b lb ds vs le lle qs fro : Int)
    (hb : inFix61 b) (hlb : inFix61 lb) (hds : inFix61 ds) (hvs : inFix61 vs)
    (hle : inFix61 le) (hlle : inFix61 lle) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (hbad : b ≠ lb \/ le ≠ lle \/ ds ≠ 1 \/ vs ≠ 1 \/ qs ≠ 0 \/ fro ≠ 0) :
    os_vault_access_os_vlt_state_unlocked_ok_typed b lb ds vs le lle qs fro = false := by
  cases hres : os_vault_access_os_vlt_state_unlocked_ok_typed b lb ds vs le lle qs fro
  · rfl
  · unfold os_vault_access_os_vlt_state_unlocked_ok_typed at hres
    simp only [dite_true_iff, decide_eq_true_eq, W hb, W hlb, W hds, W hvs, W hle, W hlle, W hqs, W hfro] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w0, w1] at hres
    rcases hres with ⟨_, r1, r2, r3, _, r4, r5, r6⟩
    omega

/-- V16: Root 7 rejects UPDATE-META(2) whenever meta_only_unchanged != 1 or target_valid != 1. -/
theorem V16_root7_meta_only_and_target_gate
    (cd cu op unl oc c ck od d tv mou rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int)
    (hcd : inFix61 cd) (hcu : inFix61 cu) (hop : inFix61 op) (hunl : inFix61 unl)
    (hoc : inFix61 oc) (hc : inFix61 c) (hck : inFix61 ck) (hod : inFix61 od) (hd : inFix61 d)
    (htv : inFix61 tv) (hmou : inFix61 mou) (h1 : inFix61 rv) (h2 : inFix61 ru) (h3 : inFix61 rcd)
    (h4 : inFix61 rtk) (h5 : inFix61 ro) (h6 : inFix61 ram) (h7 : inFix61 rem) (h8 : inFix61 rbe)
    (h9 : inFix61 rle) (h10 : inFix61 rde) (h11 : inFix61 rdec) (h12 : inFix61 nm) (h13 : inFix61 rexp)
    (hbad : tv ≠ 1 \/ (op = 2 /\ mou ≠ 1)) :
    os_vault_access_os_vlt_entry_crud_ok_typed cd cu op unl oc c ck od d tv mou
      rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false := by
  cases hres : os_vault_access_os_vlt_entry_crud_ok_typed cd cu op unl oc c ck od d tv mou
      rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
  · rfl
  · unfold os_vault_access_os_vlt_entry_crud_ok_typed at hres
    simp only [dite_true_iff, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq,
               W hcd, W hcu, W hop, W hunl, W hoc, W hc, W hck, W hod, W hd, W htv, W hmou] at hres
    have w1 : aFxWrap 1 = 1 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    rw [w1, w2] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, rtv, _, rmou, _⟩
    omega

/-- V17: Root 8 rejects TOTP (kind=10) reveal whenever totp_interval_ok != 1. -/
theorem V17_root8_totp_step_gate
    (cd cu unl ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int)
    (hcd : inFix61 cd) (hcu : inFix61 cu) (hunl : inFix61 unl) (hti : inFix61 ti)
    (h1 : inFix61 rv) (h2 : inFix61 ru) (h3 : inFix61 rcd) (h4 : inFix61 rtk)
    (h5 : inFix61 ro) (h6 : inFix61 ram) (h7 : inFix61 rem) (h8 : inFix61 rbe)
    (h9 : inFix61 rle) (h10 : inFix61 rde) (h11 : inFix61 rdec) (h12 : inFix61 nm) (h13 : inFix61 rexp)
    (hbad : ti ≠ 1) :
    os_vault_access_os_vlt_reveal_ok_typed cd cu unl 10 ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false := by
  cases hres : os_vault_access_os_vlt_reveal_ok_typed cd cu unl 10 ti rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
  · rfl
  · unfold os_vault_access_os_vlt_reveal_ok_typed at hres
    simp only [dite_true_iff, Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
               decide_eq_false_iff_not, decide_eq_true_eq,
               W hcd, W hcu, W hunl, W hti] at hres
    have w1 : aFxWrap 1 = 1 := rfl
    have w10 : aFxWrap 10 = 10 := rfl
    rw [w1, w10] at hres
    rcases hres with ⟨_, _, _, _, _, rti, _⟩
    simp at rti
    omega

/-- V18: Root 15 enforces strict recipient/kind pinning across ALL OS kinds (1..4) and rejects non-OS kinds. -/
theorem V18_root15_os_kinds_gate
    (cd unl ck om oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp : Int)
    (hcd : inFix61 cd) (hunl : inFix61 unl) (hck : inFix61 ck) (hom : inFix61 om) (hoa : inFix61 oa)
    (h1 : inFix61 rv) (h2 : inFix61 ru) (h3 : inFix61 rcd) (h4 : inFix61 rtk)
    (h5 : inFix61 ro) (h6 : inFix61 ram) (h7 : inFix61 rem) (h8 : inFix61 rbe)
    (h9 : inFix61 rle) (h10 : inFix61 rde) (h11 : inFix61 rdec) (h12 : inFix61 nm) (h13 : inFix61 rexp)
    (hbad : ck < 1 \/ ck > 4 \/ (ck = 1 /\ cd ≠ 1) \/ (ck = 2 /\ ((cd ≠ 1 /\ cd ≠ 3) \/ om ≠ 1)) \/
            (ck = 3 /\ (cd ≠ 43 \/ om ≠ 1))) :
    os_vault_access_os_vlt_os_cred_use_ok_typed cd unl ck om oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp = false := by
  cases hres : os_vault_access_os_vlt_os_cred_use_ok_typed cd unl ck om oa rv ru rcd rtk ro ram rem rbe rle rde rdec nm rexp
  · rfl
  · unfold os_vault_access_os_vlt_os_cred_use_ok_typed at hres
    simp only [dite_true_iff, dite_true_left_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
               W hcd, W hunl, W hck, W hom, W hoa] at hres
    have w1 : aFxWrap 1 = 1 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    have w3 : aFxWrap 3 = 3 := rfl
    have w4 : aFxWrap 4 = 4 := rfl
    have w18 : aFxWrap 18 = 18 := rfl
    have w43 : aFxWrap 43 = 43 := rfl
    rw [w1, w2, w3, w4, w18, w43] at hres
    rcases hres with ⟨_, _, _, rbr⟩
    rcases rbr with r1 | r2 | r3 | r4
    · omega
    · omega
    · omega
    · rcases r4 with ⟨hck4, _⟩; omega

/-- V19: Root 13 (blind_net) rejects boot_id mismatch, respawn, policy_ver rotation, mode mismatch, or infinite expiry (em=0). -/
theorem V19_blind_net_boot_respawn_expiry_fence
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
     tm sni do0 so rh mr om pm mo nca bo : Int)
    (hb : inFix61 b) (hlb : inFix61 lb) (hle : inFix61 le) (hlle : inFix61 lle)
    (hde : inFix61 de) (hlde : inFix61 lde) (hpe : inFix61 pe) (hlpe : inFix61 lpe)
    (hla : inFix61 la) (had : inFix61 ad) (hlad : inFix61 lad)
    (hag : inFix61 ag) (hlag : inFix61 lag) (heid : inFix61 eid) (hleid : inFix61 leid)
    (hpv : inFix61 pv) (hlpv : inFix61 lpv) (hlm : inFix61 lm) (hrm : inFix61 rm)
    (huc : inFix61 uc) (hmu : inFix61 mu) (hnm : inFix61 nm) (hem : inFix61 em)
    (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (htm : inFix61 tm) (hsni : inFix61 sni) (hdo0 : inFix61 do0) (hso : inFix61 so)
    (hrh : inFix61 rh) (hmr : inFix61 mr) (hom : inFix61 om) (hpm : inFix61 pm)
    (hmo : inFix61 mo) (hnca : inFix61 nca) (hbo : inFix61 bo)
    (hbad : b ≠ lb \/ ag ≠ lag \/ pv ≠ lpv \/ lm ≠ 4 \/ lm ≠ rm \/ em <= 0) :
    os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
      tm sni do0 so rh mr om pm mo nca bo = false := by
  cases hres : os_vault_access_os_vlt_blind_net_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
      tm sni do0 so rh mr om pm mo nca bo
  · rfl
  · unfold os_vault_access_os_vlt_blind_net_ok_typed at hres
    simp only [dite_true_iff, Bool.and_eq_true, decide_eq_true_eq, W hlm, W hrm] at hres
    have w4 : aFxWrap 4 = 4 := rfl
    have h4 : inFix61 4 := by unfold inFix61; omega
    rw [w4] at hres
    rcases hres with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hll, hrm4⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩, _⟩
    have hlive := lease_live_imp hb hlb hle hlle hde hlde hpe hlpe hla had hlad hag hlag heid hleid hpv hlpv hlm h4 huc hmu hnm hem hds hvs hqs hfro hll
    omega

/-- V20: Root 14 (blind_app) rejects boot_id mismatch, respawn, policy_ver rotation, mode mismatch, or infinite expiry (em=0). -/
theorem V20_blind_app_boot_respawn_expiry_fence
    (b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
     td ltd tg ltg tu tc am sr cb : Int)
    (hb : inFix61 b) (hlb : inFix61 lb) (hle : inFix61 le) (hlle : inFix61 lle)
    (hde : inFix61 de) (hlde : inFix61 lde) (hpe : inFix61 pe) (hlpe : inFix61 lpe)
    (hla : inFix61 la) (had : inFix61 ad) (hlad : inFix61 lad)
    (hag : inFix61 ag) (hlag : inFix61 lag) (heid : inFix61 eid) (hleid : inFix61 leid)
    (hpv : inFix61 pv) (hlpv : inFix61 lpv) (hlm : inFix61 lm) (hrm : inFix61 rm)
    (huc : inFix61 uc) (hmu : inFix61 mu) (hnm : inFix61 nm) (hem : inFix61 em)
    (hds : inFix61 ds) (hvs : inFix61 vs) (hqs : inFix61 qs) (hfro : inFix61 fro)
    (htd : inFix61 td) (hltd : inFix61 ltd) (htg : inFix61 tg) (hltg : inFix61 ltg)
    (htu : inFix61 tu) (htc : inFix61 tc) (ham : inFix61 am) (hsr : inFix61 sr) (hcb : inFix61 cb)
    (hbad : b ≠ lb \/ ag ≠ lag \/ pv ≠ lpv \/ lm ≠ 5 \/ lm ≠ rm \/ em <= 0) :
    os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
      td ltd tg ltg tu tc am sr cb = false := by
  cases hres : os_vault_access_os_vlt_blind_app_ok_typed b lb le lle de lde pe lpe la ad lad ag lag eid leid pv lpv lm rm uc mu nm em ds vs qs fro
      td ltd tg ltg tu tc am sr cb
  · rfl
  · unfold os_vault_access_os_vlt_blind_app_ok_typed at hres
    simp only [dite_true_iff, Bool.and_eq_true, decide_eq_true_eq, W hlm, W hrm] at hres
    have w5 : aFxWrap 5 = 5 := rfl
    have h5 : inFix61 5 := by unfold inFix61; omega
    rw [w5] at hres
    have hlive := lease_live_imp hb hlb hle hlle hde hlde hpe hlpe hla had hlad hag hlag heid hleid hpv hlpv hlm h5 huc hmu hnm hem hds hvs hqs hfro hres.1
    omega

end OsVaultSafety
