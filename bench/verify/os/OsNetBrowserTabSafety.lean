-- @alien-proof: extracted
/-
  OsNetBrowserTabSafety: universal Lean 4 safety theorems BT1..BT8 for the
  zero-import AlienBrowser TabPolicy & IPC scalar decision kernel
  (lib/browser/net_tab_access.aln -> bench/verify/os/OsNetBrowserTabExtracted.lean).
  Specification: docs/ALIEN-OS-NETWORKING-V3-DESIGN.md Sections 1.1, 6.1, 7.1 (BT1..BT8).
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetBrowserTabExtracted

open AlienPrelude
open OsNetBrowserTabExtracted

namespace OsNetBrowserTabSafety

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

private theorem wneg1 : aFxWrap (-1) = -1 := rfl
private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w1 : aFxWrap 1 = 1 := rfl
private theorem w2 : aFxWrap 2 = 2 := rfl
private theorem w3 : aFxWrap 3 = 3 := rfl
private theorem w4 : aFxWrap 4 = 4 := rfl
private theorem w16 : aFxWrap 16 = 16 := rfl
private theorem w100 : aFxWrap 100 = 100 := rfl
private theorem w128 : aFxWrap 128 = 128 := rfl
private theorem w256 : aFxWrap 256 = 256 := rfl
private theorem w300 : aFxWrap 300 = 300 := rfl
private theorem w301 : aFxWrap 301 = 301 := rfl
private theorem w302 : aFxWrap 302 = 302 := rfl
private theorem w303 : aFxWrap 303 = 303 := rfl
private theorem w307 : aFxWrap 307 = 307 := rfl
private theorem w308 : aFxWrap 308 = 308 := rfl
private theorem w399 : aFxWrap 399 = 399 := rfl
private theorem w511 : aFxWrap 511 = 511 := rfl
private theorem w599 : aFxWrap 599 = 599 := rfl
private theorem w1024 : aFxWrap 1024 = 1024 := rfl
private theorem wlimb28 : aFxWrap 268435455 = 268435455 := rfl
private theorem wmaxid : aFxWrap 4503599627370495 = 4503599627370495 := rfl

private theorem dite_false_true {P : Prop} [Decidable P] {b : Bool} :
    ((if _ : P then b else false) = true) <-> (P /\ b = true) := by
  by_cases h : P <;> simp [h]

private theorem flag_iff {x : Int} (hx : inFix61 x) :
    browser_net_tab_access_tab_acc_flag_p_typed x = true <-> (x = 0 \/ x = 1) := by
  simp only [browser_net_tab_access_tab_acc_flag_p_typed, aFxWrap_of_inFix61 hx, w0, w1,
             Bool.or_eq_true, decide_eq_true_eq]

private theorem limb28_iff {x : Int} (hx : inFix61 x) :
    browser_net_tab_access_tab_acc_limb28_p_typed x = true <-> (0 <= x /\ x <= 268435455) := by
  simp only [browser_net_tab_access_tab_acc_limb28_p_typed, aFxWrap_of_inFix61 hx, w0, wlimb28,
             Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

private theorem id_iff {x : Int} (hx : inFix61 x) :
    browser_net_tab_access_tab_acc_id_p_typed x = true <-> (1 <= x /\ x <= 4503599627370495) := by
  simp only [browser_net_tab_access_tab_acc_id_p_typed, aFxWrap_of_inFix61 hx, w1, wmaxid,
             Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

private theorem kind_cap_iff {kind cap_mask tab_initiated : Int}
    (hk : inFix61 kind) (hc : inFix61 cap_mask) (ht : inFix61 tab_initiated) :
    browser_net_tab_access_tab_acc_kind_cap_ok_typed kind cap_mask tab_initiated = true <->
      (0 <= cap_mask /\ cap_mask <= 511 /\
       (tab_initiated = 0 \/ tab_initiated = 1) /\
       ((kind = 0 /\ (tab_initiated = 0 \/ aFxWrap (aFxAndInt cap_mask 256) = 256)) \/
        kind = 1 \/
        kind = 2 \/
        (kind = 3 /\ aFxWrap (aFxAndInt cap_mask 16) = 16))) := by
  unfold browser_net_tab_access_tab_acc_kind_cap_ok_typed
  simp only [dite_false_true, flag_iff ht,
             aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 ht,
             w0, w511, ge_iff_le]
  constructor
  . rintro ⟨hc0, hc1, htf, hbody⟩
    refine ⟨hc0, hc1, htf, ?_⟩
    by_cases hk0 : kind = 0
    . left
      simp only [aFxWrap_of_inFix61 hk, hk0, w0, w256, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hbody
      by_cases h256 : aFxWrap (aFxAndInt cap_mask 256) = 256
      . exact ⟨hk0, Or.inr h256⟩
      . rcases hbody with ht0 | hdec
        . exact ⟨hk0, Or.inl ht0⟩
        . exfalso; exact h256 (of_decide_eq_true hdec)
    . simp only [aFxWrap_of_inFix61 hk, hk0, w0, ↓reduceDIte] at hbody
      by_cases hk1 : kind = 1
      . exact Or.inr (Or.inl hk1)
      . simp only [aFxWrap_of_inFix61 hk, hk1, w1, ↓reduceDIte] at hbody
        by_cases hk2 : kind = 2
        . exact Or.inr (Or.inr (Or.inl hk2))
        . simp only [aFxWrap_of_inFix61 hk, hk2, w2, ↓reduceDIte] at hbody
          by_cases hk3 : kind = 3
          . simp only [aFxWrap_of_inFix61 hk, hk3, w3, w16, ↓reduceDIte] at hbody
            exact Or.inr (Or.inr (Or.inr ⟨hk3, of_decide_eq_true hbody⟩))
          . simp only [aFxWrap_of_inFix61 hk, hk3, w3, ↓reduceDIte] at hbody
            exact absurd hbody (by decide)
  . rintro ⟨hc0, hc1, htf, hcases⟩
    refine ⟨hc0, hc1, htf, ?_⟩
    rcases hcases with ⟨rfl, hnav⟩ | rfl | rfl | ⟨rfl, hemb⟩
    . simp only [w0, w256, ↓reduceDIte, Bool.or_eq_true]
      rcases hnav with ht0 | h256
      . left; exact decide_eq_true ht0
      . right; exact decide_eq_true h256
    . simp only [w1, show (1 : Int) ≠ 0 by decide, ↓reduceDIte]
    . simp only [w1, w2, show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, ↓reduceDIte]
    . simp only [w1, w2, w3, w16, show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide,
                 show (3 : Int) ≠ 2 by decide, ↓reduceDIte]
      exact decide_eq_true hemb

private theorem cors_expose_iff {tab_eq_host acao_exposed acao_matches cred_include is_star : Int}
    (ht : inFix61 tab_eq_host) (he : inFix61 acao_exposed) (hm : inFix61 acao_matches)
    (hc : inFix61 cred_include) (hs : inFix61 is_star) :
    browser_net_tab_access_tab_acc_cors_expose_ok_typed
        tab_eq_host acao_exposed acao_matches cred_include is_star = true <->
      ((tab_eq_host = 0 \/ tab_eq_host = 1) /\
       (acao_exposed = 0 \/ acao_exposed = 1) /\
       (acao_matches = 0 \/ acao_matches = 1) /\
       (cred_include = 0 \/ cred_include = 1) /\
       (is_star = 0 \/ is_star = 1) /\
       ¬(cred_include = 1 /\ is_star = 1) /\
       (tab_eq_host = 1 \/ (acao_exposed = 1 /\ acao_matches = 1))) := by
  unfold browser_net_tab_access_tab_acc_cors_expose_ok_typed
  simp only [dite_false_true, flag_iff ht, flag_iff he, flag_iff hm, flag_iff hc, flag_iff hs,
             aFxWrap_of_inFix61 ht, aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hm,
             aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hs, w1,
             Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_true, Bool.and_eq_true,
             decide_eq_true_eq, decide_eq_false_iff_not]
  constructor
  . rintro ⟨htf, hef, hmf, hcf, hsf, hnostar, hexp⟩
    refine ⟨htf, hef, hmf, hcf, hsf, ?_, hexp⟩
    intro ⟨hc1, hs1⟩
    rcases hnostar with hnc | hns
    . exact hnc hc1
    . exact hns hs1
  . rintro ⟨htf, hef, hmf, hcf, hsf, hnostar, hexp⟩
    refine ⟨htf, hef, hmf, hcf, hsf, ?_, hexp⟩
    by_cases hc1 : cred_include = 1
    . right; intro hs1; exact hnostar ⟨hc1, hs1⟩
    . left; exact hc1

-- ---------------------------------------------------------------------------
-- BT1: Tab Admission, Default-Deny host_origin, Capability Mask & Restricted Headers
-- ---------------------------------------------------------------------------

theorem BT1_tab_admission_and_host_origin_default_deny
    (live scheme_https target_eq_host host_granted mode kind cap_mask tab_initiated hdr_class : Int)
    (hl : inFix61 live) (hs : inFix61 scheme_https) (ht : inFix61 target_eq_host)
    (hg : inFix61 host_granted) (hm : inFix61 mode) (hk : inFix61 kind)
    (hc : inFix61 cap_mask) (hti : inFix61 tab_initiated) (hh : inFix61 hdr_class) :
    (browser_net_tab_access_browser_tab_admit_ok_typed
        live scheme_https target_eq_host host_granted mode kind cap_mask tab_initiated hdr_class = true <->
      (live = 1 /\
       scheme_https = 1 /\
       (target_eq_host = 0 \/ target_eq_host = 1) /\
       (host_granted = 0 \/ host_granted = 1) /\
       (target_eq_host = 0 \/ host_granted = 1) /\
       0 <= mode /\ mode <= 3 /\
       browser_net_tab_access_tab_acc_kind_cap_ok_typed kind cap_mask tab_initiated = true /\
       hdr_class = 0)) /\
    (target_eq_host = 1 -> host_granted = 0 ->
      browser_net_tab_access_browser_tab_admit_ok_typed
        live scheme_https target_eq_host host_granted mode kind cap_mask tab_initiated hdr_class = false) /\
    (hdr_class != 0 ->
      browser_net_tab_access_browser_tab_admit_ok_typed
        live scheme_https target_eq_host host_granted mode kind cap_mask tab_initiated hdr_class = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_admit_ok_typed
        live scheme_https target_eq_host host_granted mode kind cap_mask tab_initiated hdr_class = true <->
      (live = 1 /\
       scheme_https = 1 /\
       (target_eq_host = 0 \/ target_eq_host = 1) /\
       (host_granted = 0 \/ host_granted = 1) /\
       (target_eq_host = 0 \/ host_granted = 1) /\
       0 <= mode /\ mode <= 3 /\
       browser_net_tab_access_tab_acc_kind_cap_ok_typed kind cap_mask tab_initiated = true /\
       hdr_class = 0) := by
    unfold browser_net_tab_access_browser_tab_admit_ok_typed
    simp only [dite_false_true, flag_iff ht, flag_iff hg,
               browser_net_tab_access_tab_acc_hdr_allowed_ok_typed,
               aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 ht,
               aFxWrap_of_inFix61 hg, aFxWrap_of_inFix61 hm, aFxWrap_of_inFix61 hh,
               w0, w1, w3, Bool.or_eq_true, decide_eq_true_eq, ge_iff_le]
  refine ⟨hiff, ?_, ?_⟩
  . intro hth hhg
    apply Bool.eq_false_iff.mpr
    intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2.2.1 with h0 | h1 <;> omega
  . intro hne
    apply Bool.eq_false_iff.mpr
    intro htrue
    have h := hiff.mp htrue
    simp only [bne_iff_ne] at hne
    exact hne h.2.2.2.2.2.2.2.2

theorem BT1b_kind_cap_and_restricted_header_confinement
    (kind cap_mask tab_initiated hdr_class : Int)
    (hk : inFix61 kind) (hc : inFix61 cap_mask) (hti : inFix61 tab_initiated) (hh : inFix61 hdr_class) :
    (kind = 3 -> aFxWrap (aFxAndInt cap_mask 16) != 16 ->
      browser_net_tab_access_tab_acc_kind_cap_ok_typed kind cap_mask tab_initiated = false) /\
    (kind = 0 -> tab_initiated = 1 -> aFxWrap (aFxAndInt cap_mask 256) != 256 ->
      browser_net_tab_access_tab_acc_kind_cap_ok_typed kind cap_mask tab_initiated = false) /\
    (browser_net_tab_access_tab_acc_hdr_allowed_ok_typed hdr_class = true <-> hdr_class = 0) := by
  refine ⟨?_, ?_, ?_⟩
  . intro hk3 hbit
    apply Bool.eq_false_iff.mpr
    intro htrue
    have h := (kind_cap_iff hk hc hti).mp htrue
    simp only [bne_iff_ne] at hbit
    rcases h.2.2.2 with ⟨h0, _⟩ | h1 | h2 | ⟨_, hemb⟩
    . omega
    . omega
    . omega
    . exact hbit hemb
  . intro hk0 hti1 hbit
    apply Bool.eq_false_iff.mpr
    intro htrue
    have h := (kind_cap_iff hk hc hti).mp htrue
    simp only [bne_iff_ne] at hbit
    rcases h.2.2.2 with ⟨_, hnav⟩ | h1 | h2 | ⟨h3, _⟩
    . rcases hnav with h0 | h256
      . omega
      . exact hbit h256
    . omega
    . omega
    . omega
  . simp only [browser_net_tab_access_tab_acc_hdr_allowed_ok_typed,
               aFxWrap_of_inFix61 hh, w0, decide_eq_true_eq]

-- ---------------------------------------------------------------------------
-- BT2: Fail-Closed ACAO Readability & 302 Redirect vs 304 Non-Redirect Distinction
-- ---------------------------------------------------------------------------

theorem BT2_status_3xx_distinction_and_cors_read_fail_closed
    (status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped : Int)
    (hst : inFix61 status) (hir : inFix61 is_redirect) (ht : inFix61 tab_eq_host)
    (he : inFix61 acao_exposed) (hm : inFix61 acao_matches) (hc : inFix61 cred_include)
    (hs : inFix61 is_star) (hsc : inFix61 set_cookie_stripped) :
    (browser_net_tab_access_browser_tab_status_3xx_class_typed 302 = 1 /\
     browser_net_tab_access_browser_tab_status_3xx_class_typed 304 = 2 /\
     browser_net_tab_access_browser_tab_status_3xx_class_typed 200 = 0) /\
    (browser_net_tab_access_browser_tab_cors_read_ok_typed
        status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped = true <->
      (100 <= status /\ status <= 599 /\
       (status < 300 \/ status > 399) /\
       is_redirect = 0 /\
       set_cookie_stripped = 1 /\
       (tab_eq_host = 0 \/ tab_eq_host = 1) /\
       (acao_exposed = 0 \/ acao_exposed = 1) /\
       (acao_matches = 0 \/ acao_matches = 1) /\
       (cred_include = 0 \/ cred_include = 1) /\
       (is_star = 0 \/ is_star = 1) /\
       ¬(cred_include = 1 /\ is_star = 1) /\
       (tab_eq_host = 1 \/ (acao_exposed = 1 /\ acao_matches = 1)))) /\
    ((status = 302 \/ status = 304) ->
      browser_net_tab_access_browser_tab_cors_read_ok_typed
        status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped = false) /\
    (tab_eq_host = 0 -> acao_exposed = 0 ->
      browser_net_tab_access_browser_tab_cors_read_ok_typed
        status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped = false) /\
    (cred_include = 1 -> is_star = 1 ->
      browser_net_tab_access_browser_tab_cors_read_ok_typed
        status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped = false) := by
  have h3xx_zero :
      aFxWrap (browser_net_tab_access_browser_tab_status_3xx_class_typed status) = 0 <->
        (status < 300 \/ status > 399) := by
    unfold browser_net_tab_access_browser_tab_status_3xx_class_typed
    simp only [aFxWrap_of_inFix61 hst, w300, w301, w302, w303, w307, w308, w399]
    by_cases hred : status = 301 \/ status = 302 \/ status = 303 \/ status = 307 \/ status = 308
    . have hb : (((((decide (status = 301) || decide (status = 302)) || decide (status = 303)) ||
                    decide (status = 307)) || decide (status = 308)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hred with h | h | h | h | h <;> simp [h]
      simp only [hb, ↓reduceDIte, w1]
      constructor
      . intro h; exact absurd h (by decide)
      . intro h; rcases hred with rfl | rfl | rfl | rfl | rfl <;> rcases h with hlt | hgt <;> omega
    . have hb : (((((decide (status = 301) || decide (status = 302)) || decide (status = 303)) ||
                    decide (status = 307)) || decide (status = 308)) = false) := by
        apply Bool.eq_false_iff.mpr; intro ht'
        simp only [Bool.or_eq_true, decide_eq_true_eq] at ht'
        rcases ht' with (((h1 | h2) | h3) | h7) | h8
        . exact hred (Or.inl h1)
        . exact hred (Or.inr (Or.inl h2))
        . exact hred (Or.inr (Or.inr (Or.inl h3)))
        . exact hred (Or.inr (Or.inr (Or.inr (Or.inl h7))))
        . exact hred (Or.inr (Or.inr (Or.inr (Or.inr h8))))
      simp only [hb, Bool.false_eq_true, ↓reduceDIte]
      by_cases h3 : status >= 300 /\ status <= 399
      . have hb2 : (decide (status >= 300) && decide (status <= 399)) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h3
        simp only [hb2, ↓reduceDIte, w2]
        constructor
        . intro h; exact absurd h (by decide)
        . intro h; rcases h with hlt | hgt <;> omega
      . have hb2 : (decide (status >= 300) && decide (status <= 399)) = false := by
          apply Bool.eq_false_iff.mpr; intro ht'
          simp only [Bool.and_eq_true, decide_eq_true_eq] at ht'; exact h3 ht'
        simp only [hb2, Bool.false_eq_true, ↓reduceDIte, w0]
        constructor
        . intro _; by_cases hlt : status < 300
          . exact Or.inl hlt
          . exact Or.inr (by omega)
        . intro _; trivial
  have hiff :
      browser_net_tab_access_browser_tab_cors_read_ok_typed
        status is_redirect tab_eq_host acao_exposed acao_matches cred_include is_star set_cookie_stripped = true <->
      (100 <= status /\ status <= 599 /\
       (status < 300 \/ status > 399) /\
       is_redirect = 0 /\
       set_cookie_stripped = 1 /\
       (tab_eq_host = 0 \/ tab_eq_host = 1) /\
       (acao_exposed = 0 \/ acao_exposed = 1) /\
       (acao_matches = 0 \/ acao_matches = 1) /\
       (cred_include = 0 \/ cred_include = 1) /\
       (is_star = 0 \/ is_star = 1) /\
       ¬(cred_include = 1 /\ is_star = 1) /\
       (tab_eq_host = 1 \/ (acao_exposed = 1 /\ acao_matches = 1))) := by
    unfold browser_net_tab_access_browser_tab_cors_read_ok_typed
    rw [dite_false_true, dite_false_true, dite_false_true, dite_false_true, dite_false_true]
    rw [aFxWrap_of_inFix61 hst, aFxWrap_of_inFix61 hir, aFxWrap_of_inFix61 hsc, w0, w1, w100, w599]
    rw [h3xx_zero, cors_expose_iff ht he hm hc hs]
  refine ⟨⟨by decide, by decide, by decide⟩, hiff, ?_, ?_, ?_⟩
  . intro h3
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h3 with rfl | rfl <;> rcases h.2.2.1 with hlt | hgt <;> omega
  . intro ht0 he0
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2.2.2.2.2.2.2.2.2 with ht1 | ⟨he1, _⟩ <;> omega
  . intro hc1 hs1
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    exact h.2.2.2.2.2.2.2.2.2.2.1 ⟨hc1, hs1⟩

-- ---------------------------------------------------------------------------
-- BT3: Sticky Cross-Origin Redirect Taint Monotonicity
-- ---------------------------------------------------------------------------

theorem BT3_redirect_taint_monotonic
    (prev_tainted cross_origin next_tainted : Int)
    (hp : inFix61 prev_tainted) (hc : inFix61 cross_origin) (hn : inFix61 next_tainted) :
    (browser_net_tab_access_browser_tab_redirect_taint_ok_typed prev_tainted cross_origin next_tainted = true <->
      ((prev_tainted = 0 \/ prev_tainted = 1) /\
       (cross_origin = 0 \/ cross_origin = 1) /\
       (next_tainted = 0 \/ next_tainted = 1) /\
       ((prev_tainted = 0 /\ cross_origin = 0 /\ next_tainted = 0) \/
        ((prev_tainted = 1 \/ cross_origin = 1) /\ next_tainted = 1)))) /\
    (prev_tainted = 1 ->
      browser_net_tab_access_browser_tab_redirect_taint_ok_typed prev_tainted cross_origin next_tainted = true ->
      next_tainted = 1) /\
    (cross_origin = 1 ->
      browser_net_tab_access_browser_tab_redirect_taint_ok_typed prev_tainted cross_origin next_tainted = true ->
      next_tainted = 1) := by
  have hiff :
      browser_net_tab_access_browser_tab_redirect_taint_ok_typed prev_tainted cross_origin next_tainted = true <->
      ((prev_tainted = 0 \/ prev_tainted = 1) /\
       (cross_origin = 0 \/ cross_origin = 1) /\
       (next_tainted = 0 \/ next_tainted = 1) /\
       ((prev_tainted = 0 /\ cross_origin = 0 /\ next_tainted = 0) \/
        ((prev_tainted = 1 \/ cross_origin = 1) /\ next_tainted = 1))) := by
    unfold browser_net_tab_access_browser_tab_redirect_taint_ok_typed
    unfold browser_net_tab_access_tab_acc_redirect_taint_typed
    simp only [dite_false_true, flag_iff hp, flag_iff hc, flag_iff hn,
               aFxWrap_of_inFix61 hp, aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hn,
               w0, decide_eq_true_eq]
    constructor
    . rintro ⟨hpf, hcf, hnf, heq⟩
      refine ⟨hpf, hcf, hnf, ?_⟩
      rcases hpf with rfl | rfl <;> rcases hcf with rfl | rfl
      . simp only [decide_true, Bool.and_self, ↓reduceDIte, w0] at heq
        exact Or.inl ⟨rfl, rfl, heq⟩
      . simp only [decide_true, show decide ((1 : Int) = 0) = false by decide,
                   Bool.and_false, Bool.false_eq_true, ↓reduceDIte, w1] at heq
        exact Or.inr ⟨Or.inr rfl, heq⟩
      . simp only [show decide ((1 : Int) = 0) = false by decide, decide_true,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte, w1] at heq
        exact Or.inr ⟨Or.inl rfl, heq⟩
      . simp only [show decide ((1 : Int) = 0) = false by decide,
                   Bool.and_self, Bool.false_eq_true, ↓reduceDIte, w1] at heq
        exact Or.inr ⟨Or.inl rfl, heq⟩
    . rintro ⟨hpf, hcf, hnf, hstep⟩
      refine ⟨hpf, hcf, hnf, ?_⟩
      rcases hstep with ⟨rfl, rfl, rfl⟩ | ⟨h1, rfl⟩
      . simp only [decide_true, Bool.and_self, ↓reduceDIte, w0]
      . rcases h1 with rfl | rfl
        . simp only [show decide ((1 : Int) = 0) = false by decide,
                     Bool.false_and, Bool.false_eq_true, ↓reduceDIte, w1]
        . simp only [show decide ((1 : Int) = 0) = false by decide,
                     Bool.and_false, Bool.false_eq_true, ↓reduceDIte, w1]
  refine ⟨hiff, ?_, ?_⟩
  . intro hp1 htrue
    have h := hiff.mp htrue
    rcases h.2.2.2 with ⟨hp0, _, _⟩ | ⟨_, hn1⟩
    . omega
    . exact hn1
  . intro hc1 htrue
    have h := hiff.mp htrue
    rcases h.2.2.2 with ⟨_, hc0, _⟩ | ⟨_, hn1⟩
    . omega
    . exact hn1

-- ---------------------------------------------------------------------------
-- BT4: Actual host_origin No-Preflight Guard ({GET, HEAD, POST} + 128 B / 1,024 B)
-- ---------------------------------------------------------------------------

theorem BT4_actual_host_origin_nopreflight_guard
    (target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes : Int)
    (ht : inFix61 target_eq_host) (hm : inFix61 method_code) (hh : inFix61 hdr_safelist_ok)
    (hs : inFix61 max_single_hdr_bytes) (ha : inFix61 agg_hdr_bytes) :
    (browser_net_tab_access_browser_tab_nopreflight_ok_typed
        target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes = true <->
      ((target_eq_host = 0 \/ target_eq_host = 1) /\
       0 <= max_single_hdr_bytes /\
       0 <= agg_hdr_bytes /\
       (target_eq_host = 1 \/
        ((method_code = 1 \/ method_code = 2 \/ method_code = 3) /\
         hdr_safelist_ok = 1 /\
         max_single_hdr_bytes <= 128 /\
         agg_hdr_bytes <= 1024)))) /\
    (target_eq_host = 0 -> method_code = 4 ->
      browser_net_tab_access_browser_tab_nopreflight_ok_typed
        target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes = false) /\
    (target_eq_host = 0 -> max_single_hdr_bytes > 128 ->
      browser_net_tab_access_browser_tab_nopreflight_ok_typed
        target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes = false) /\
    (target_eq_host = 0 -> agg_hdr_bytes > 1024 ->
      browser_net_tab_access_browser_tab_nopreflight_ok_typed
        target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_nopreflight_ok_typed
        target_eq_host method_code hdr_safelist_ok max_single_hdr_bytes agg_hdr_bytes = true <->
      ((target_eq_host = 0 \/ target_eq_host = 1) /\
       0 <= max_single_hdr_bytes /\
       0 <= agg_hdr_bytes /\
       (target_eq_host = 1 \/
        ((method_code = 1 \/ method_code = 2 \/ method_code = 3) /\
         hdr_safelist_ok = 1 /\
         max_single_hdr_bytes <= 128 /\
         agg_hdr_bytes <= 1024))) := by
    unfold browser_net_tab_access_browser_tab_nopreflight_ok_typed
    unfold browser_net_tab_access_tab_acc_wasm_preflight_ok_typed
    dsimp only
    simp only [dite_false_true, flag_iff ht, aFxWrap_of_inFix61 ht, aFxWrap_of_inFix61 hm,
               aFxWrap_of_inFix61 hh, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 ha,
               w0, w1, w2, w3, w128, w1024]
    by_cases hms : method_code = 1 \/ method_code = 2 \/ method_code = 3
    . have hb_m : ((decide (method_code = 1) || decide (method_code = 2)) || decide (method_code = 3)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; rcases hms with h | h | h <;> simp [h]
      by_cases hhs : hdr_safelist_ok = 1 /\ max_single_hdr_bytes >= 0 /\ max_single_hdr_bytes <= 128
      . have hb_h : ((decide (hdr_safelist_ok = 1) && decide (max_single_hdr_bytes >= 0)) &&
                      decide (max_single_hdr_bytes <= 128)) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨hhs.1, hhs.2.1⟩, hhs.2.2⟩
        simp only [hb_m, hb_h, ↓reduceDIte, browser_net_tab_access_tab_acc_flag_p_typed,
                   w0, w1, decide_true, Bool.or_true, Bool.true_and, Bool.or_eq_true,
                   decide_eq_true_eq, true_and]
        constructor
        . rintro ⟨hs0, htf, ha0, hok⟩
          refine ⟨htf, by omega, by omega, ?_⟩
          rcases hok with ht1 | ha1
          . exact Or.inl ht1
          . exact Or.inr ⟨hms, hhs.1, hhs.2.2, ha1⟩
        . rintro ⟨htf, hs0, ha0, hok⟩
          refine ⟨by omega, htf, by omega, ?_⟩
          rcases hok with ht1 | ⟨_, _, _, ha1⟩
          . exact Or.inl ht1
          . exact Or.inr ha1
      . have hb_h : ((decide (hdr_safelist_ok = 1) && decide (max_single_hdr_bytes >= 0)) &&
                      decide (max_single_hdr_bytes <= 128)) = false := by
          apply Bool.eq_false_iff.mpr; intro htrue
          simp only [Bool.and_eq_true, decide_eq_true_eq] at htrue
          exact hhs ⟨htrue.1.1, htrue.1.2, htrue.2⟩
        simp only [hb_m, hb_h, Bool.false_eq_true, ↓reduceDIte,
                   browser_net_tab_access_tab_acc_flag_p_typed,
                   w0, w1, decide_true, show decide ((0 : Int) = 1) = false by decide,
                   Bool.or_true, Bool.true_or, Bool.true_and, Bool.false_and,
                   Bool.or_false, decide_eq_true_eq, true_and]
        constructor
        . rintro ⟨hs0, htf, ha0, ht1⟩
          exact ⟨htf, by omega, by omega, Or.inl ht1⟩
        . rintro ⟨htf, hs0, ha0, hok⟩
          refine ⟨by omega, htf, by omega, ?_⟩
          rcases hok with ht1 | ⟨_, hh1, hs128, _⟩
          . exact ht1
          . exfalso; exact hhs ⟨hh1, by omega, hs128⟩
    . have hb_m : ((decide (method_code = 1) || decide (method_code = 2)) || decide (method_code = 3)) = false := by
        apply Bool.eq_false_iff.mpr; intro htrue
        simp only [Bool.or_eq_true, decide_eq_true_eq] at htrue
        rcases htrue with (h1 | h2) | h3
        . exact hms (Or.inl h1)
        . exact hms (Or.inr (Or.inl h2))
        . exact hms (Or.inr (Or.inr h3))
      by_cases hhs : hdr_safelist_ok = 1 /\ max_single_hdr_bytes >= 0 /\ max_single_hdr_bytes <= 128
      . have hb_h : ((decide (hdr_safelist_ok = 1) && decide (max_single_hdr_bytes >= 0)) &&
                      decide (max_single_hdr_bytes <= 128)) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨hhs.1, hhs.2.1⟩, hhs.2.2⟩
        simp only [hb_m, hb_h, Bool.false_eq_true, ↓reduceDIte,
                   browser_net_tab_access_tab_acc_flag_p_typed,
                   w0, w1, decide_true, show decide ((0 : Int) = 1) = false by decide,
                   Bool.or_true, Bool.true_or, Bool.false_and, Bool.or_false,
                   decide_eq_true_eq, true_and]
        constructor
        . rintro ⟨hs0, htf, ha0, ht1⟩
          exact ⟨htf, by omega, by omega, Or.inl ht1⟩
        . rintro ⟨htf, hs0, ha0, hok⟩
          refine ⟨by omega, htf, by omega, ?_⟩
          rcases hok with ht1 | ⟨hmok, _, _, _⟩
          . exact ht1
          . exact absurd hmok hms
      . have hb_h : ((decide (hdr_safelist_ok = 1) && decide (max_single_hdr_bytes >= 0)) &&
                      decide (max_single_hdr_bytes <= 128)) = false := by
          apply Bool.eq_false_iff.mpr; intro htrue
          simp only [Bool.and_eq_true, decide_eq_true_eq] at htrue
          exact hhs ⟨htrue.1.1, htrue.1.2, htrue.2⟩
        simp only [hb_m, hb_h, Bool.false_eq_true, ↓reduceDIte,
                   browser_net_tab_access_tab_acc_flag_p_typed,
                   w0, w1, decide_true, show decide ((0 : Int) = 1) = false by decide,
                   Bool.true_or, Bool.false_and, Bool.or_false,
                   decide_eq_true_eq, true_and]
        constructor
        . rintro ⟨hs0, htf, ha0, ht1⟩
          exact ⟨htf, by omega, by omega, Or.inl ht1⟩
        . rintro ⟨htf, hs0, ha0, hok⟩
          refine ⟨by omega, htf, by omega, ?_⟩
          rcases hok with ht1 | ⟨hmok, _, _, _⟩
          . exact ht1
          . exact absurd hmok hms
  refine ⟨hiff, ?_, ?_, ?_⟩
  . intro ht0 hm4
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2 with ht1 | ⟨hmok, _, _, _⟩
    . omega
    . rcases hmok with h1 | h2 | h3 <;> omega
  . intro ht0 hsgt
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2 with ht1 | ⟨_, _, hsle, _⟩ <;> omega
  . intro ht0 hagt
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2 with ht1 | ⟨_, _, _, hale⟩ <;> omega

-- ---------------------------------------------------------------------------
-- BT5: Split-Limb (hi28, lo28) 56-Bit nav_token Bounds & Non-Zero Invariant
-- ---------------------------------------------------------------------------

theorem BT5_nav_token_split_limb56_bounds_and_nonzero
    (hi28 lo28 exp_hi28 exp_lo28 : Int)
    (h1 : inFix61 hi28) (h2 : inFix61 lo28) (h3 : inFix61 exp_hi28) (h4 : inFix61 exp_lo28) :
    (browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed hi28 lo28 exp_hi28 exp_lo28 = true <->
      (0 <= hi28 /\ hi28 <= 268435455 /\
       0 <= lo28 /\ lo28 <= 268435455 /\
       (hi28 > 0 \/ lo28 > 0) /\
       hi28 = exp_hi28 /\
       lo28 = exp_lo28)) /\
    (browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed 0 0 0 0 = false) /\
    (browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed (-1) (-1) (-1) (-1) = false) /\
    (hi28 >= 268435456 \/ lo28 >= 268435456 ->
      browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed hi28 lo28 exp_hi28 exp_lo28 = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed hi28 lo28 exp_hi28 exp_lo28 = true <->
      (0 <= hi28 /\ hi28 <= 268435455 /\
       0 <= lo28 /\ lo28 <= 268435455 /\
       (hi28 > 0 \/ lo28 > 0) /\
       hi28 = exp_hi28 /\
       lo28 = exp_lo28) := by
    unfold browser_net_tab_access_browser_tab_nav_token_limbs_ok_typed
    unfold browser_net_tab_access_tab_acc_token_ok_typed
    simp only [dite_false_true, limb28_iff h1, limb28_iff h2, limb28_iff h3, limb28_iff h4,
               aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2,
               aFxWrap_of_inFix61 h3, aFxWrap_of_inFix61 h4,
               w0, Bool.or_eq_true, decide_eq_true_eq]
    constructor
    . rintro ⟨⟨a1, a2⟩, ⟨b1, b2⟩, _, _, hnz, _, heq1, heq2⟩
      exact ⟨a1, a2, b1, b2, hnz, heq1, heq2⟩
    . rintro ⟨a1, a2, b1, b2, hnz, rfl, rfl⟩
      exact ⟨⟨a1, a2⟩, ⟨b1, b2⟩, ⟨a1, a2⟩, ⟨b1, b2⟩, hnz, hnz, rfl, rfl⟩
  refine ⟨hiff, by decide, by decide, ?_⟩
  . intro hover
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases hover with hhi | hlo <;> omega

-- ---------------------------------------------------------------------------
-- BT6: Owner-Qualified Receipt Custody Across All 4 Exits & Non-Consuming CloseTimedOut
-- ---------------------------------------------------------------------------

theorem BT6_owner_qualified_receipt_custody_and_nonconsuming_timeout
    (auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state : Int)
    (has : inFix61 auth_slot_eq) (hag : inFix61 auth_gen_eq)
    (hts : inFix61 tab_slot_eq) (htg : inFix61 tab_gen_eq)
    (hd : inFix61 dispatch_id) (he : inFix61 exit_kind)
    (hr : inFix61 receipt_state) (hn : inFix61 next_receipt_state) :
    (browser_net_tab_access_browser_tab_ticket_custody_ok_typed
        auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state = true <->
      (auth_slot_eq = 1 /\
       auth_gen_eq = 1 /\
       tab_slot_eq = 1 /\
       tab_gen_eq = 1 /\
       1 <= dispatch_id /\ dispatch_id <= 4503599627370495 /\
       1 <= exit_kind /\ exit_kind <= 4 /\
       (((receipt_state = 0 \/ receipt_state = 1) /\
         ((exit_kind = 3 /\ (next_receipt_state = 1 \/ next_receipt_state = 2)) \/
          (exit_kind ≠ 3 /\ next_receipt_state = 2))) \/
        (receipt_state = 2 /\ next_receipt_state = 3)))) /\
    (receipt_state = 1 -> next_receipt_state = 3 ->
      browser_net_tab_access_browser_tab_ticket_custody_ok_typed
        auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state = false) /\
    (receipt_state = 3 ->
      browser_net_tab_access_browser_tab_ticket_custody_ok_typed
        auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state = false) /\
    ((exit_kind = 1 \/ exit_kind = 2 \/ exit_kind = 4) -> next_receipt_state = 1 ->
      browser_net_tab_access_browser_tab_ticket_custody_ok_typed
        auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_ticket_custody_ok_typed
        auth_slot_eq auth_gen_eq tab_slot_eq tab_gen_eq dispatch_id exit_kind receipt_state next_receipt_state = true <->
      (auth_slot_eq = 1 /\
       auth_gen_eq = 1 /\
       tab_slot_eq = 1 /\
       tab_gen_eq = 1 /\
       1 <= dispatch_id /\ dispatch_id <= 4503599627370495 /\
       1 <= exit_kind /\ exit_kind <= 4 /\
       (((receipt_state = 0 \/ receipt_state = 1) /\
         ((exit_kind = 3 /\ (next_receipt_state = 1 \/ next_receipt_state = 2)) \/
          (exit_kind ≠ 3 /\ next_receipt_state = 2))) \/
        (receipt_state = 2 /\ next_receipt_state = 3))) := by
    unfold browser_net_tab_access_browser_tab_ticket_custody_ok_typed
    simp only [dite_false_true, id_iff hd,
               aFxWrap_of_inFix61 has, aFxWrap_of_inFix61 hag,
               aFxWrap_of_inFix61 hts, aFxWrap_of_inFix61 htg,
               aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hr, aFxWrap_of_inFix61 hn,
               w0, w1, w2, w3, w4]
    constructor
    . rintro ⟨h1, h2, h3, h4, ⟨hd1, hd2⟩, he1, he2, hr1, hr2, hn1, hn2, hbody⟩
      refine ⟨h1, h2, h3, h4, hd1, hd2, by omega, by omega, ?_⟩
      by_cases hr01 : receipt_state = 0 \/ receipt_state = 1
      . have hcond : ((decide (receipt_state = 0) || decide (receipt_state = 1)) = true) := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hr01
        simp only [hcond, ↓reduceDIte] at hbody
        by_cases hex3 : exit_kind = 3
        . simp only [hex3, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hbody
          exact Or.inl ⟨hr01, Or.inl ⟨hex3, hbody⟩⟩
        . simp only [hex3, ↓reduceDIte, decide_eq_true_eq] at hbody
          exact Or.inl ⟨hr01, Or.inr ⟨hex3, hbody⟩⟩
      . have hcond : ¬ ((decide (receipt_state = 0) || decide (receipt_state = 1)) = true) := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hr01
        rw [dite_eq_right (fun h => absurd h hcond)] at hbody
        by_cases hrc2 : receipt_state = 2
        . simp only [hrc2, ↓reduceDIte, decide_eq_true_eq] at hbody
          exact Or.inr ⟨hrc2, hbody⟩
        . simp only [hrc2, ↓reduceDIte] at hbody
          exact absurd hbody (by decide)
    . rintro ⟨h1, h2, h3, h4, hd1, hd2, he1, he2, htrans⟩
      rcases htrans with ⟨hr01, hex⟩ | ⟨rfl, rfl⟩
      . have hrb : receipt_state >= 0 /\ receipt_state <= 3 := by
          rcases hr01 with rfl | rfl <;> omega
        have hcond : ((decide (receipt_state = 0) || decide (receipt_state = 1)) = true) := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hr01
        rcases hex with ⟨rfl, hnext⟩ | ⟨hne3, rfl⟩
        . have hnb : next_receipt_state >= 0 /\ next_receipt_state <= 3 := by
            rcases hnext with rfl | rfl <;> omega
          refine ⟨h1, h2, h3, h4, ⟨hd1, hd2⟩, by omega, by omega, hrb.1, hrb.2, hnb.1, hnb.2, ?_⟩
          simp only [hcond, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]; exact hnext
        . refine ⟨h1, h2, h3, h4, ⟨hd1, hd2⟩, by omega, by omega, hrb.1, hrb.2, by omega, by omega, ?_⟩
          simp only [hcond, hne3, ↓reduceDIte, decide_true]
      . refine ⟨h1, h2, h3, h4, ⟨hd1, hd2⟩, by omega, by omega, by omega, by omega, by omega, by omega, ?_⟩
        rw [dite_eq_right (fun h => absurd h (by decide))]
        simp
  refine ⟨hiff, ?_, ?_, ?_⟩
  . intro hr1 hn3
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2.2.2.2.2.2 with ⟨_, hex⟩ | ⟨hr2, _⟩
    . rcases hex with ⟨_, h1 | h2⟩ | ⟨_, h2⟩ <;> omega
    . omega
  . intro hr3
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2.2.2.2.2.2 with ⟨hr0 | hr1, _⟩ | ⟨hr2, _⟩ <;> omega
  . intro hex hn1
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h.2.2.2.2.2.2.2.2 with ⟨_, ⟨he3, _⟩ | ⟨_, hn2⟩⟩ | ⟨_, hn3⟩
    . rcases hex with h1 | h2 | h4 <;> omega
    . omega
    . omega

-- ---------------------------------------------------------------------------
-- BT7: SINK-IPC-LOCAL = 4 Provenance Gate (Rejecting Legacy 1, Negative -1 & >= 16384)
-- ---------------------------------------------------------------------------

theorem BT7_ipc_provenance_sink_ipc_local_gate
    (cause_origin sink_bit egress_cap_ok hwm_recv_res : Int)
    (hc : inFix61 cause_origin) (hs : inFix61 sink_bit)
    (he : inFix61 egress_cap_ok) (hh : inFix61 hwm_recv_res) :
    (browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = true <->
      (cause_origin = 0 \/
       (cause_origin = 1 /\ sink_bit = 4 /\ egress_cap_ok = 1 /\ 0 <= hwm_recv_res /\ hwm_recv_res < 16384))) /\
    (cause_origin = 1 -> sink_bit = 1 ->
      browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = false) /\
    (cause_origin = 1 -> hwm_recv_res = -1 ->
      browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = false) /\
    (cause_origin = 1 -> hwm_recv_res >= 16384 ->
      browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = false) /\
    (cause_origin = 1 -> egress_cap_ok = 0 ->
      browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_ipc_prov_ok_typed cause_origin sink_bit egress_cap_ok hwm_recv_res = true <->
      (cause_origin = 0 \/
       (cause_origin = 1 /\ sink_bit = 4 /\ egress_cap_ok = 1 /\ 0 <= hwm_recv_res /\ hwm_recv_res < 16384)) := by
    unfold browser_net_tab_access_browser_tab_ipc_prov_ok_typed
    unfold browser_net_tab_access_tab_acc_prov_ipc_ok_typed
    have w16384 : aFxWrap 16384 = 16384 := rfl
    rw [aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hh,
        w0, w1, w4, w16384]
    by_cases hc0 : cause_origin = 0
    . subst hc0; simp
    . by_cases hc1 : cause_origin = 1
      . subst hc1
        simp only [show (1 : Int) ≠ 0 by decide, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
        constructor
        . rintro ⟨⟨⟨hs4, he1⟩, hh0⟩, hhhi⟩; exact Or.inr ⟨trivial, hs4, he1, by omega, hhhi⟩
        . rintro (h0 | ⟨_, hs4, he1, hh0, hhhi⟩)
          . exact absurd h0 (by decide)
          . exact ⟨⟨⟨hs4, he1⟩, by omega⟩, hhhi⟩
      . simp only [hc0, hc1, ↓reduceDIte]
        constructor
        . intro hf; exact absurd hf (by decide)
        . rintro (h0 | ⟨h1, _, _, _, _⟩)
          . exact False.elim h0
          . exact False.elim h1
  refine ⟨hiff, ?_, ?_, ?_, ?_⟩
  . intro hc1 hs1
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h with hc0 | ⟨_, hs4, _, _, _⟩ <;> omega
  . intro hc1 hhneg
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h with hc0 | ⟨_, _, _, hh0, _⟩ <;> omega
  . intro hc1 hhhi
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h with hc0 | ⟨_, _, _, _, hhlt⟩ <;> omega
  . intro hc1 he0
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases h with hc0 | ⟨_, _, he1, _, _⟩ <;> omega

-- ---------------------------------------------------------------------------
-- BT8: Publication Cut Requiring Live Generation, Owner Ticket, Provenance & IPC Budget
-- ---------------------------------------------------------------------------

theorem BT8_publication_cut_and_ipc_frame_budget
    (live_gen_eq owner_match ticket_active prov_committed frames_used max_frames : Int)
    (hl : inFix61 live_gen_eq) (ho : inFix61 owner_match) (ht : inFix61 ticket_active)
    (hp : inFix61 prov_committed) (hf : inFix61 frames_used) (hm : inFix61 max_frames) :
    (browser_net_tab_access_browser_tab_publish_cut_ok_typed
        live_gen_eq owner_match ticket_active prov_committed frames_used max_frames = true <->
      (live_gen_eq = 1 /\
       owner_match = 1 /\
       ticket_active = 1 /\
       prov_committed = 1 /\
       0 <= frames_used /\
       1 <= max_frames /\
       max_frames <= 128 /\
       frames_used <= max_frames)) /\
    (live_gen_eq = 0 \/ owner_match = 0 \/ ticket_active = 0 \/ prov_committed = 0 ->
      browser_net_tab_access_browser_tab_publish_cut_ok_typed
        live_gen_eq owner_match ticket_active prov_committed frames_used max_frames = false) /\
    (frames_used > 128 ->
      browser_net_tab_access_browser_tab_publish_cut_ok_typed
        live_gen_eq owner_match ticket_active prov_committed frames_used max_frames = false) := by
  have hiff :
      browser_net_tab_access_browser_tab_publish_cut_ok_typed
        live_gen_eq owner_match ticket_active prov_committed frames_used max_frames = true <->
      (live_gen_eq = 1 /\
       owner_match = 1 /\
       ticket_active = 1 /\
       prov_committed = 1 /\
       0 <= frames_used /\
       1 <= max_frames /\
       max_frames <= 128 /\
       frames_used <= max_frames) := by
    unfold browser_net_tab_access_browser_tab_publish_cut_ok_typed
    unfold browser_net_tab_access_tab_acc_ipc_budget_ok_typed
    simp only [dite_false_true,
               aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 ho, aFxWrap_of_inFix61 ht,
               aFxWrap_of_inFix61 hp, aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hm,
               w0, w1, w128, Bool.and_eq_true, decide_eq_true_eq]
    constructor
    . rintro ⟨h1, h2, h3, h4, ⟨⟨⟨hf0, hm1⟩, hm128⟩, hle⟩⟩
      exact ⟨h1, h2, h3, h4, by omega, by omega, hm128, hle⟩
    . rintro ⟨h1, h2, h3, h4, hf0, hm1, hm128, hle⟩
      exact ⟨h1, h2, h3, h4, ⟨⟨⟨by omega, by omega⟩, hm128⟩, hle⟩⟩
  refine ⟨hiff, ?_, ?_⟩
  . intro hbad
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    rcases hbad with h0 | h0 | h0 | h0 <;> omega
  . intro hgt
    apply Bool.eq_false_iff.mpr; intro htrue
    have h := hiff.mp htrue
    omega

-- ---------------------------------------------------------------------------
-- Atomic Root Soundness Summary (BT_atomic_roots)
-- ---------------------------------------------------------------------------

theorem BT_atomic_prov_and_budget_iff
    (sink_bit egress_cap_ok hwm_recv_res frames_used max_frames : Int)
    (hs : inFix61 sink_bit) (he : inFix61 egress_cap_ok) (hh : inFix61 hwm_recv_res)
    (hf : inFix61 frames_used) (hm : inFix61 max_frames) :
    (browser_net_tab_access_tab_acc_prov_ipc_ok_typed sink_bit egress_cap_ok hwm_recv_res = true <->
      (sink_bit = 4 /\ egress_cap_ok = 1 /\ 0 <= hwm_recv_res /\ hwm_recv_res < 16384)) /\
    (browser_net_tab_access_tab_acc_ipc_budget_ok_typed frames_used max_frames = true <->
      (0 <= frames_used /\ 1 <= max_frames /\ max_frames <= 128 /\ frames_used <= max_frames)) := by
  constructor
  . unfold browser_net_tab_access_tab_acc_prov_ipc_ok_typed
    have w16384 : aFxWrap 16384 = 16384 := rfl
    simp only [aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hh,
               w0, w1, w4, w16384, Bool.and_eq_true, decide_eq_true_eq]
    exact ⟨fun ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ => ⟨h1, h2, by omega, h4⟩,
           fun ⟨h1, h2, h3, h4⟩ => ⟨⟨⟨h1, h2⟩, by omega⟩, h4⟩⟩
  . unfold browser_net_tab_access_tab_acc_ipc_budget_ok_typed
    simp only [aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hm,
               w0, w1, w128, Bool.and_eq_true, decide_eq_true_eq]
    exact ⟨fun ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ => ⟨by omega, by omega, h3, h4⟩,
           fun ⟨h1, h2, h3, h4⟩ => ⟨⟨⟨by omega, by omega⟩, h3⟩, h4⟩⟩

end OsNetBrowserTabSafety
