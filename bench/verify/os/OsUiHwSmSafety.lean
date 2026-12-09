/-
  OsUiHwSmSafety: universal Lean 4 safety, monotonicity, disjointness, and multi-step composition
  theorems for the R1+R2 AlienOS Desktop Shell wrapper state machines (P3 scanout & vblank custody,
  P7 EV-L input activation & truncation floor, P6 sensor power-epoch & speaker flush, and Lock-Fence
  handle disjointness & permanent dom=17 confinement).
  Proved directly over the mechanically extracted kernel OsUiHwSmExtracted (generated from
  lib/os_ui_hw_sm.aln by build/alien-lean).
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsUiHwSmExtracted

open AlienPrelude
open OsUiHwSmExtracted

namespace OsUiHwSmSafety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

-- 61-bit signed fixnum range matching Alien runtime tagged fixnums.
def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

def SM_MAX_ID : Int := 4503599627370495
def SM_HANDLE_EVEN_MASK : Int := 4503599627370494
def SM_REV_HANDLE_BASE : Int := 1099511627776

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

private theorem aFxWrap_inFix61 (n : Int) : inFix61 (aFxWrap n) := by
  unfold inFix61 aFxWrap aFxModVal aFxHalf
  dsimp only
  have hlo : 0 <= Int.emod n 2305843009213693952 := Int.emod_nonneg n (by omega)
  have hhi : Int.emod n 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos n (by omega)
  split <;> omega

private theorem aFxAddInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxSubInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxMulInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMulInt a b = a * b := by
  unfold aFxMulInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem fdiv_two_eq_ediv {x : Int} (hx : 0 <= x) : Int.fdiv x 2 = x / 2 :=
  Int.fdiv_eq_ediv_of_nonneg x (by omega)

private theorem aFxDivInt_two_of_range (n : Int)
    (hlo : 2 <= aFxWrap n) (hhi : aFxWrap n <= 4503599627370495) :
    aFxDivInt n 2 = (aFxWrap n) / 2 /\
    1 <= (aFxWrap n) / 2 /\
    (aFxWrap n) / 2 <= 2251799813685247 := by
  have hf_eq : Int.fdiv (aFxWrap n) 2 = (aFxWrap n) / 2 := fdiv_two_eq_ediv (by omega)
  have hf_lo : 1 <= (aFxWrap n) / 2 := by omega
  have hf_hi : (aFxWrap n) / 2 <= 2251799813685247 := by omega
  have hf_in : inFix61 ((aFxWrap n) / 2) := by unfold inFix61; omega
  have hdiv : aFxDivInt n 2 = (aFxWrap n) / 2 := by
    unfold aFxDivInt
    have h2 : aFxWrap 2 = 2 := rfl
    rw [h2]
    dsimp only
    rw [hf_eq]
    have hne : ((2 : Int) == 0) = false := rfl
    rw [hne]
    simp only [Bool.false_eq_true, ite_false]
    exact aFxWrap_of_inFix61 hf_in
  exact And.intro hdiv (And.intro hf_lo hf_hi)

private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w1 : aFxWrap 1 = 1 := rfl
private theorem w2 : aFxWrap 2 = 2 := rfl
private theorem w3 : aFxWrap 3 = 3 := rfl
private theorem w7 : aFxWrap 7 = 7 := rfl
private theorem w8 : aFxWrap 8 = 8 := rfl
private theorem w17 : aFxWrap 17 = 17 := rfl
private theorem wrev : aFxWrap 1099511627776 = 1099511627776 := rfl
private theorem wmax : aFxWrap 4503599627370495 = 4503599627370495 := rfl

-- ===========================================================================
-- Family 1: P3 Scanout & Vblank-Gap Custody (9 public theorems)
-- ===========================================================================

-- Exact characterization of the necessary P3 physical-custody precondition.
-- Full retirement in live os_ui_hw also requires retirable-subs membership and identity match.
theorem p3_release_sub_iff (sub_id last_hw pinned : Int)
    (h1 : inFix61 sub_id) (h2 : inFix61 last_hw) (h3 : inFix61 pinned) :
    os_ui_hw_sm_os_ui_sm_p3_can_release_sub_typed sub_id last_hw pinned = 1 <->
    (sub_id > 0 /\ Ne sub_id last_hw /\ pinned = 0) := by
  simp only [os_ui_hw_sm_os_ui_sm_p3_can_release_sub_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3, w0]
  split <;> simp_all <;> omega

-- Necessary physical-custody precondition: if sub_id is non-positive, hardware-latched, or
-- custody-pinned, release is refused (returns 0). Custody passing alone is not sufficient for retirement.
theorem p3_custody_required_for_release (sub_id last_hw pinned : Int)
    (h1 : inFix61 sub_id) (h2 : inFix61 last_hw) (h3 : inFix61 pinned)
    (hblock : sub_id <= 0 \/ sub_id = last_hw \/ Ne pinned 0) :
    os_ui_hw_sm_os_ui_sm_p3_can_release_sub_typed sub_id last_hw pinned = 0 := by
  simp only [os_ui_hw_sm_os_ui_sm_p3_can_release_sub_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3, w0]
  split <;> simp_all <;> omega

theorem p3_next_lock_latched_gen_resets_on_fault_or_quarantine
    (cur_gen ev_kind ev_gen fence_gen : Int)
    (h1 : inFix61 ev_kind)
    (hfault : ev_kind = 1 \/ ev_kind = 2) :
    os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed cur_gen ev_kind ev_gen fence_gen = 0 := by
  simp only [os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed,
    aFxWrap_of_inFix61 h1, w1, w2]
  rcases hfault with rfl | rfl <;> simp

theorem p3_next_lock_latched_gen_latches_exact_fence
    (cur_gen ev_gen fence_gen : Int)
    (h1 : inFix61 ev_gen) (h2 : inFix61 fence_gen) :
    (ev_gen = fence_gen /\ fence_gen > 0 ->
      os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed cur_gen 3 ev_gen fence_gen = fence_gen) /\
    ((Ne ev_gen fence_gen \/ fence_gen <= 0) ->
      os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed cur_gen 3 ev_gen fence_gen = cur_gen) := by
  unfold os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed
  rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, w0, w1, w2, w3]
  constructor
  . intro hpair
    split
    . rename_i h12
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h12
      omega
    . split
      . rfl
      . rename_i h34
        exfalso; apply h34
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        exact And.intro (And.intro True.intro hpair.1) hpair.2
  . intro hbad
    split
    . rename_i h12
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h12
      omega
    . split
      . rename_i h34
        simp only [Bool.and_eq_true, decide_eq_true_eq] at h34
        rcases hbad with hne | hle
        . exact absurd h34.1.2 hne
        . omega
      . rfl

theorem p3_complete_lock_iff (sess_st fence_gen latched_gen ks_gen : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 fence_gen)
    (h3 : inFix61 latched_gen) (h4 : inFix61 ks_gen) :
    os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed sess_st fence_gen latched_gen ks_gen = 1 <->
    (sess_st = 3 /\ fence_gen > 0 /\ latched_gen = fence_gen /\ ks_gen = fence_gen) := by
  simp only [os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3, aFxWrap_of_inFix61 h4,
    w0, w3]
  split <;> simp_all <;> omega

theorem p3_fault_blocks_lock_completion_until_fresh_latch
    (sess_st cur_gen ev_kind ev_gen fence_gen ks_gen : Int)
    (hs : inFix61 sess_st) (hk : inFix61 ev_kind) (hf : inFix61 fence_gen) (hks : inFix61 ks_gen)
    (hfault : ev_kind = 1 \/ ev_kind = 2) (hpos : fence_gen > 0) :
    let after_fault :=
      os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed cur_gen ev_kind ev_gen fence_gen
    os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed sess_st fence_gen after_fault ks_gen = 0 /\
    (sess_st = 3 -> ks_gen = fence_gen ->
      let after_fresh :=
        os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed after_fault 3 fence_gen fence_gen
      os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed sess_st fence_gen after_fresh ks_gen = 1) := by
  dsimp only
  have hzero :
      os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed cur_gen ev_kind ev_gen fence_gen = 0 :=
    p3_next_lock_latched_gen_resets_on_fault_or_quarantine cur_gen ev_kind ev_gen fence_gen hk hfault
  rw [hzero]
  constructor
  . simp only [os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed,
      aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hks, w0, w3]
    split <;> simp_all <;> omega
  . intro hs3 hksf
    have hlatch :=
      (p3_next_lock_latched_gen_latches_exact_fence 0 fence_gen fence_gen hf hf).1 (And.intro rfl hpos)
    rw [hlatch]
    exact (p3_complete_lock_iff sess_st fence_gen fence_gen ks_gen hs hf hf hks).2
      (And.intro hs3 (And.intro hpos (And.intro rfl hksf)))

theorem p3_quarantine_gen_bumps_only_on_entry (qstate qgen enter_quar : Int)
    (h1 : inFix61 qstate) (h2 : inFix61 qgen) (h3 : inFix61 enter_quar) :
    ((enter_quar = 1 /\ Ne qstate 2 /\ Ne qstate 3 /\ 0 <= qgen /\ qgen < SM_MAX_ID) ->
      os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed qstate qgen enter_quar = qgen + 1) /\
    ((enter_quar = 1 /\ Ne qstate 2 /\ Ne qstate 3 /\ (qgen < 0 \/ qgen >= SM_MAX_ID)) ->
      os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed qstate qgen enter_quar = 0) /\
    ((Ne enter_quar 1 \/ qstate = 2 \/ qstate = 3) ->
      os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed qstate qgen enter_quar = qgen) := by
  unfold os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed SM_MAX_ID
  rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      w0, w1, w2, w3, wmax]
  refine And.intro ?_ (And.intro ?_ ?_)
  . intro hc
    have h1in : inFix61 1 := by unfold inFix61; omega
    have hnext : inFix61 (qgen + 1) := by unfold inFix61; omega
    have hadd : aFxAddInt qgen 1 = qgen + 1 := aFxAddInt_of_inFix61 h2 h1in hnext
    split
    . split
      . exact hadd
      . rename_i hr
        exfalso; apply hr
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        omega
    . rename_i ho
      exfalso; apply ho
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact And.intro (And.intro hc.1 hc.2.1) hc.2.2.1
  . intro hc
    split
    . split
      . rename_i hr
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hr
        omega
      . rfl
    . rename_i ho
      exfalso; apply ho
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact And.intro (And.intro hc.1 hc.2.1) hc.2.2.1
  . intro hno
    split
    . rename_i ho
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at ho
      rcases hno with he | hq2 | hq3
      . exact absurd ho.1.1 he
      . exact absurd hq2 ho.1.2
      . exact absurd hq3 ho.2
    . rfl

theorem p3_quarantine_gen_monotonic_in_range (qstate qgen enter_quar : Int)
    (h1 : inFix61 qstate) (h2 : inFix61 qgen) (h3 : inFix61 enter_quar)
    (hrange : 0 <= qgen /\ qgen < SM_MAX_ID) :
    os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed qstate qgen enter_quar >= qgen /\
    os_ui_hw_sm_os_ui_sm_p3_next_quarantine_gen_typed qstate qgen enter_quar <= SM_MAX_ID := by
  have h := p3_quarantine_gen_bumps_only_on_entry qstate qgen enter_quar h1 h2 h3
  by_cases hcond : enter_quar = 1 /\ Ne qstate 2 /\ Ne qstate 3
  . rw [h.1 (And.intro hcond.1 (And.intro hcond.2.1 (And.intro hcond.2.2 hrange)))]
    unfold SM_MAX_ID at hrange |-; omega
  . have hno : Ne enter_quar 1 \/ qstate = 2 \/ qstate = 3 := by
      by_cases he : enter_quar = 1
      . by_cases hq2 : qstate = 2
        . exact Or.inr (Or.inl hq2)
        . by_cases hq3 : qstate = 3
          . exact Or.inr (Or.inr hq3)
          . exact absurd (And.intro he (And.intro hq2 hq3)) hcond
      . exact Or.inl he
    rw [h.2.2 hno]
    unfold SM_MAX_ID at hrange |-; omega

theorem p3_recovery_allowed_iff (target_cls latched_cls qstate rec_tok exp_tok now_ms deadline_ms : Int)
    (h1 : inFix61 target_cls) (h2 : inFix61 latched_cls) (h3 : inFix61 qstate)
    (h4 : inFix61 rec_tok) (h5 : inFix61 exp_tok) (h6 : inFix61 now_ms) (h7 : inFix61 deadline_ms) :
    os_ui_hw_sm_os_ui_sm_p3_recovery_allowed_typed target_cls latched_cls qstate rec_tok exp_tok
      now_ms deadline_ms = 1 <->
    (qstate = 3 /\ target_cls > 0 /\ latched_cls = target_cls /\
     rec_tok > 0 /\ rec_tok = exp_tok /\ now_ms <= deadline_ms) := by
  simp only [os_ui_hw_sm_os_ui_sm_p3_recovery_allowed_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
    aFxWrap_of_inFix61 h7, w0, w3]
  split <;> simp_all <;> omega

-- ===========================================================================
-- Family 2: P7 Input Activation & Observation-Interval Monotonicity (8 public theorems)
-- ===========================================================================

theorem p7_ev_kind_activating_iff (ev_kind : Int) (h : inFix61 ev_kind) :
    os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed ev_kind = 1 <->
    (ev_kind = 1 \/ ev_kind = 3 \/ ev_kind = 8) := by
  simp only [os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed,
    aFxWrap_of_inFix61 h, w1, w3, w8]
  split <;> simp_all <;> omega

-- Rejects live KEY-UP (2), PTR-UP (4), PTR-MOVE (5), PTR-WHEEL (6), TOUCH-UP (9), and all non-press kinds.
theorem p7_non_activating_kinds_never_activate (ev_kind lock_state t_lo t_hi delay_us floor wm_ok
    auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq : Int)
    (he : inFix61 ev_kind)
    (hbad : Ne ev_kind 1 /\ Ne ev_kind 3 /\ Ne ev_kind 8) :
    os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us floor wm_ok
      auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq = 0 := by
  unfold os_ui_hw_sm_os_ui_sm_p7_can_activate_typed
  have hact0 : os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed ev_kind = 0 := by
    unfold os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed
    rw [aFxWrap_of_inFix61 he, w1, w3, w8]
    split
    . rename_i hc
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hc
      omega
    . rfl
  rw [hact0, w0, w1]
  split
  . rename_i hc
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
    omega
  . rfl

theorem p7_can_activate_iff (ev_kind lock_state t_lo t_hi delay_us floor wm_ok
    auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq : Int)
    (h1 : inFix61 ev_kind) (h2 : inFix61 lock_state) (h3 : inFix61 t_lo) (h4 : inFix61 t_hi)
    (h5 : inFix61 delay_us) (h6 : inFix61 floor) (h7 : inFix61 wm_ok) (h8 : inFix61 auth_ok)
    (h9 : inFix61 auth_gen_ok) (h10 : inFix61 att_ep) (h11 : inFix61 active_ep)
    (h12 : inFix61 held_mask) (h13 : inFix61 act_seq) (h14 : inFix61 bound_seq)
    (hwin : inFix61 (t_lo - delay_us)) :
    os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us floor wm_ok
      auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq = 1 <->
    ((ev_kind = 1 \/ ev_kind = 3 \/ ev_kind = 8) /\
     lock_state = 1 /\ t_lo <= t_hi /\ delay_us >= 0 /\
     (floor <= 0 \/ t_lo - delay_us > floor) /\
     wm_ok = 1 /\ auth_ok = 1 /\ auth_gen_ok = 1 /\
     att_ep > 0 /\ att_ep = active_ep /\ held_mask = 0 /\
     act_seq > 0 /\ act_seq = bound_seq) := by
  unfold os_ui_hw_sm_os_ui_sm_p7_can_activate_typed
  unfold os_ui_hw_sm_os_ui_sm_p7_ev_kind_activating_typed
  have hsub : aFxSubInt t_lo delay_us = t_lo - delay_us := aFxSubInt_of_inFix61 h3 h5 hwin
  rw [hsub, aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
      aFxWrap_of_inFix61 h7, aFxWrap_of_inFix61 h8, aFxWrap_of_inFix61 h9,
      aFxWrap_of_inFix61 h10, aFxWrap_of_inFix61 h11, aFxWrap_of_inFix61 h12,
      aFxWrap_of_inFix61 h13, aFxWrap_of_inFix61 h14, aFxWrap_of_inFix61 hwin,
      w0, w1, w3, w8]
  by_cases hk : ev_kind = 1 \/ ev_kind = 3 \/ ev_kind = 8
  . have hkt :
        (if _h : (((decide (ev_kind = 1) || decide (ev_kind = 3)) || decide (ev_kind = 8)) = true)
         then (1 : Int) else 0) = 1 := by
      split
      . rfl
      . rename_i hno; exfalso; apply hno
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hk with h1e | h3e | h8e
        . exact Or.inl (Or.inl h1e)
        . exact Or.inl (Or.inr h3e)
        . exact Or.inr h8e
    rw [hkt, w1]
    split
    . rename_i hc
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hc
      constructor
      . intro _
        refine And.intro hk (And.intro hc.1.1.1.1.1.1.1.1.1.1.1.2
          (And.intro hc.1.1.1.1.1.1.1.1.1.1.2 (And.intro hc.1.1.1.1.1.1.1.1.1.2
          (And.intro hc.1.1.1.1.1.1.1.1.2 (And.intro hc.1.1.1.1.1.1.1.2
          (And.intro hc.1.1.1.1.1.1.2 (And.intro hc.1.1.1.1.1.2
          (And.intro hc.1.1.1.1.2 (And.intro hc.1.1.1.2 (And.intro hc.1.1.2
          (And.intro hc.1.2 hc.2)))))))))))
      . intro _; rfl
    . rename_i hno
      constructor
      . intro h01; omega
      . intro hall; exfalso; apply hno
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
        exact And.intro (And.intro (And.intro (And.intro (And.intro (And.intro (And.intro (And.intro
          (And.intro (And.intro (And.intro (And.intro True.intro hall.2.1) hall.2.2.1)
          hall.2.2.2.1) hall.2.2.2.2.1) hall.2.2.2.2.2.1) hall.2.2.2.2.2.2.1)
          hall.2.2.2.2.2.2.2.1) hall.2.2.2.2.2.2.2.2.1) hall.2.2.2.2.2.2.2.2.2.1)
          hall.2.2.2.2.2.2.2.2.2.2.1) hall.2.2.2.2.2.2.2.2.2.2.2.1) hall.2.2.2.2.2.2.2.2.2.2.2.2
  . have hkf :
        (if _h : (((decide (ev_kind = 1) || decide (ev_kind = 3)) || decide (ev_kind = 8)) = true)
         then (1 : Int) else 0) = 0 := by
      split
      . rename_i hc
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hc
        exfalso; apply hk
        rcases hc with (h1e | h3e) | h8e
        . exact Or.inl h1e
        . exact Or.inr (Or.inl h3e)
        . exact Or.inr (Or.inr h8e)
      . rfl
    rw [hkf, w0]
    split
    . rename_i hc
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      omega
    . constructor
      . intro h01; omega
      . intro hall; exact absurd hall.1 hk

theorem p7_can_activate_requires_lock_watermark_quiet_auth_epoch_seq
    (ev_kind lock_state t_lo t_hi delay_us floor wm_ok auth_ok auth_gen_ok att_ep
     active_ep held_mask act_seq bound_seq : Int)
    (h1 : inFix61 ev_kind) (h2 : inFix61 lock_state) (h3 : inFix61 t_lo) (h4 : inFix61 t_hi)
    (h5 : inFix61 delay_us) (h6 : inFix61 floor) (h7 : inFix61 wm_ok) (h8 : inFix61 auth_ok)
    (h9 : inFix61 auth_gen_ok) (h10 : inFix61 att_ep) (h11 : inFix61 active_ep)
    (h12 : inFix61 held_mask) (h13 : inFix61 act_seq) (h14 : inFix61 bound_seq)
    (hwin : inFix61 (t_lo - delay_us))
    (hfail : Ne lock_state 1 \/ t_lo > t_hi \/ delay_us < 0 \/ Ne wm_ok 1 \/
             Ne auth_ok 1 \/ Ne auth_gen_ok 1 \/ att_ep <= 0 \/ Ne att_ep active_ep \/
             Ne held_mask 0 \/ act_seq <= 0 \/ Ne act_seq bound_seq) :
    os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us floor wm_ok
      auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq = 0 := by
  have hiff := p7_can_activate_iff ev_kind lock_state t_lo t_hi delay_us floor wm_ok
    auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq
    h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 h11 h12 h13 h14 hwin
  have hne1 : Ne (os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us
      floor wm_ok auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq) 1 := by
    intro heq
    have hcond := hiff.1 heq
    rcases hfail with hls | hti | hdl | hwm | ha | hag | hae | hne | hhm | has | hsb
    . exact hls hcond.2.1
    . omega
    . omega
    . exact hwm hcond.2.2.2.2.2.1
    . exact ha hcond.2.2.2.2.2.2.1
    . exact hag hcond.2.2.2.2.2.2.2.1
    . omega
    . exact hne hcond.2.2.2.2.2.2.2.2.2.1
    . exact hhm hcond.2.2.2.2.2.2.2.2.2.2.1
    . omega
    . exact hsb hcond.2.2.2.2.2.2.2.2.2.2.2.2
  unfold os_ui_hw_sm_os_ui_sm_p7_can_activate_typed at hne1 |-
  split
  . exfalso; exact hne1 (by split <;> simp_all)
  . rfl

-- Live SAK states 0..7: terminal states {1, 2, 4, 5, 6, 7} clear active; PENDING (0), UNCLAIMED (3),
-- and out-of-range states preserve cur_active.
theorem p7_sak_reclaim_terminal_only (cur_active sak_state : Int) (h : inFix61 sak_state) :
    ((1 <= sak_state /\ sak_state <= 7 /\ Ne sak_state 3) ->
      os_ui_hw_sm_os_ui_sm_p7_sak_reclaim_active_typed cur_active sak_state = 0) /\
    ((sak_state < 1 \/ sak_state > 7 \/ sak_state = 3) ->
      os_ui_hw_sm_os_ui_sm_p7_sak_reclaim_active_typed cur_active sak_state = cur_active) := by
  unfold os_ui_hw_sm_os_ui_sm_p7_sak_reclaim_active_typed
  rw [aFxWrap_of_inFix61 h, w1, w3, w7]
  constructor
  . intro hterm
    split
    . rfl
    . rename_i hno
      exfalso; apply hno
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact And.intro (And.intro (by omega) (by omega)) hterm.2.2
  . intro hnon
    split
    . rename_i hyes
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at hyes
      omega
    . rfl

theorem p7_trunc_floor_monotonic (cur_floor evicted_t_lo : Int)
    (h1 : inFix61 cur_floor) (h2 : inFix61 evicted_t_lo) :
    os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo >= cur_floor /\
    os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo >= evicted_t_lo := by
  simp only [os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2]
  split <;> omega

theorem p7_trunc_floor_two_step_monotonic (cur_floor ev1 ev2 : Int)
    (h1 : inFix61 cur_floor) (h2 : inFix61 ev1) (h3 : inFix61 ev2) :
    let f1 := os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor ev1
    let f2 := os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed f1 ev2
    f2 >= cur_floor /\ f2 >= ev1 /\ f2 >= ev2 := by
  dsimp only
  have hf1_in : inFix61 (os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor ev1) := by
    simp only [os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed,
      aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2]
    split
    . exact h2
    . exact h1
  have hm1 := p7_trunc_floor_monotonic cur_floor ev1 h1 h2
  have hm2 := p7_trunc_floor_monotonic
    (os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor ev1) ev2 hf1_in h3
  omega

-- Multi-step composition: evicting a positive timestamp (or holding a positive floor) whose quiet
-- window overlaps t_lo - delay_us <= floor blocks activation.
theorem p7_eviction_blocks_pre_floor_activation
    (ev_kind lock_state t_lo t_hi delay_us cur_floor evicted_t_lo wm_ok auth_ok auth_gen_ok
     att_ep active_ep held_mask act_seq bound_seq : Int)
    (h1 : inFix61 ev_kind) (h2 : inFix61 lock_state) (h3 : inFix61 t_lo) (h4 : inFix61 t_hi)
    (h5 : inFix61 delay_us) (h6 : inFix61 cur_floor) (h7 : inFix61 evicted_t_lo)
    (h8 : inFix61 wm_ok) (h9 : inFix61 auth_ok) (h10 : inFix61 auth_gen_ok)
    (h11 : inFix61 att_ep) (h12 : inFix61 active_ep) (h13 : inFix61 held_mask)
    (h14 : inFix61 act_seq) (h15 : inFix61 bound_seq) (hwin : inFix61 (t_lo - delay_us))
    (hpre : (evicted_t_lo > 0 /\ t_lo - delay_us <= evicted_t_lo) \/
            (cur_floor > 0 /\ t_lo - delay_us <= cur_floor)) :
    let new_floor := os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo
    os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us new_floor
      wm_ok auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq = 0 := by
  dsimp only
  have hnf_in : inFix61 (os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo) := by
    simp only [os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed,
      aFxWrap_of_inFix61 h6, aFxWrap_of_inFix61 h7]
    split
    . exact h7
    . exact h6
  have hm := p7_trunc_floor_monotonic cur_floor evicted_t_lo h6 h7
  have hpos_le :
      os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo > 0 /\
      t_lo - delay_us <= os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo := by
    omega
  have hiff := p7_can_activate_iff ev_kind lock_state t_lo t_hi delay_us
    (os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo)
    wm_ok auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq
    h1 h2 h3 h4 h5 hnf_in h8 h9 h10 h11 h12 h13 h14 h15 hwin
  have hne1 : Ne (os_ui_hw_sm_os_ui_sm_p7_can_activate_typed ev_kind lock_state t_lo t_hi delay_us
      (os_ui_hw_sm_os_ui_sm_p7_next_trunc_floor_typed cur_floor evicted_t_lo)
      wm_ok auth_ok auth_gen_ok att_ep active_ep held_mask act_seq bound_seq) 1 := by
    intro heq
    have hcond := hiff.1 heq
    have hfl := hcond.2.2.2.2.1
    omega
  unfold os_ui_hw_sm_os_ui_sm_p7_can_activate_typed at hne1 |-
  split
  . exfalso; exact hne1 (by split <;> simp_all)
  . rfl

-- ===========================================================================
-- Family 3: P6 Sensor Power-Epoch, Permit Renewal & Speaker Flush (10 public theorems)
-- ===========================================================================

theorem p6_power_loss_epoch_checked_successor (cur_ep : Int) (h1 : inFix61 cur_ep) :
    ((0 <= cur_ep /\ cur_ep < SM_MAX_ID) ->
      os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed cur_ep = cur_ep + 1 /\
      os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed cur_ep > cur_ep) /\
    ((cur_ep < 0 \/ cur_ep >= SM_MAX_ID) ->
      os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed cur_ep = 0) := by
  unfold os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed SM_MAX_ID
  rw [aFxWrap_of_inFix61 h1, w0, wmax]
  constructor
  . intro hok
    have h1in : inFix61 1 := by unfold inFix61; omega
    have hnext : inFix61 (cur_ep + 1) := by unfold inFix61; omega
    have hadd := aFxAddInt_of_inFix61 h1 h1in hnext
    split
    . rw [hadd]; omega
    . rename_i hno
      exfalso; apply hno
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      omega
  . intro hbad
    split
    . rename_i hyes
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hyes
      omega
    . rfl

-- Broker os_media power-state resync enum: closed range 0..3.
theorem p6_resync_valid_state_iff (reported_state : Int) (h : inFix61 reported_state) :
    os_ui_hw_sm_os_ui_sm_p6_resync_valid_state_typed reported_state = 1 <->
    (0 <= reported_state /\ reported_state <= 3) := by
  simp only [os_ui_hw_sm_os_ui_sm_p6_resync_valid_state_typed,
    aFxWrap_of_inFix61 h, w0, w3]
  split <;> simp_all <;> omega

-- HW os_ui_hw / os_hal_sensor PowerStateMsg wire enum: closed range 0..2.
theorem p6_hw_power_state_valid_iff (reported_state : Int) (h : inFix61 reported_state) :
    os_ui_hw_sm_os_ui_sm_p6_hw_power_state_valid_typed reported_state = 1 <->
    (0 <= reported_state /\ reported_state <= 2) := by
  simp only [os_ui_hw_sm_os_ui_sm_p6_hw_power_state_valid_typed,
    aFxWrap_of_inFix61 h, w0, w2]
  split <;> simp_all <;> omega

theorem p6_can_renew_permit_iff (qstate ren_en latched_ind pow_ep perm_ep hb_fresh
    rev_gen_ok pow_res led_fresh : Int)
    (h1 : inFix61 qstate) (h2 : inFix61 ren_en) (h3 : inFix61 latched_ind)
    (h4 : inFix61 pow_ep) (h5 : inFix61 perm_ep) (h6 : inFix61 hb_fresh)
    (h7 : inFix61 rev_gen_ok) (h8 : inFix61 pow_res) (h9 : inFix61 led_fresh) :
    os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed qstate ren_en latched_ind pow_ep perm_ep
      hb_fresh rev_gen_ok pow_res led_fresh = 1 <->
    (qstate = 0 /\ ren_en = 1 /\ latched_ind = 1 /\ pow_ep > 0 /\ perm_ep = pow_ep /\
     hb_fresh = 1 /\ rev_gen_ok = 1 /\ pow_res = 1 /\ led_fresh = 1) := by
  unfold os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed
  rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
      aFxWrap_of_inFix61 h7, aFxWrap_of_inFix61 h8, aFxWrap_of_inFix61 h9, w0, w1]
  split <;> simp_all <;> omega

theorem p6_renew_permit_blocked_by_guard_failure
    (qstate ren_en latched_ind pow_ep perm_ep hb_fresh rev_gen_ok pow_res led_fresh : Int)
    (h1 : inFix61 qstate) (h2 : inFix61 ren_en) (h3 : inFix61 latched_ind)
    (h4 : inFix61 pow_ep) (h5 : inFix61 perm_ep) (h6 : inFix61 hb_fresh)
    (h7 : inFix61 rev_gen_ok) (h8 : inFix61 pow_res) (h9 : inFix61 led_fresh)
    (hfail : Ne qstate 0 \/ Ne ren_en 1 \/ Ne latched_ind 1 \/ pow_ep <= 0 \/
             Ne perm_ep pow_ep \/ Ne hb_fresh 1 \/ Ne rev_gen_ok 1 \/
             Ne pow_res 1 \/ Ne led_fresh 1) :
    os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed qstate ren_en latched_ind pow_ep perm_ep
      hb_fresh rev_gen_ok pow_res led_fresh = 0 := by
  unfold os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed
  rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
      aFxWrap_of_inFix61 h7, aFxWrap_of_inFix61 h8, aFxWrap_of_inFix61 h9, w0, w1]
  split <;> simp_all <;> omega

-- Multi-step composition: power loss blocks stale permit renewal both on normal +1 bump AND on 52-bit exhaustion (0).
theorem p6_power_loss_blocks_stale_permit_renewal
    (qstate ren_en latched_ind cur_ep hb_fresh rev_gen_ok pow_res led_fresh : Int)
    (h1 : inFix61 qstate) (h2 : inFix61 ren_en) (h3 : inFix61 latched_ind)
    (h4 : inFix61 cur_ep) (h5 : inFix61 hb_fresh)
    (h6 : inFix61 rev_gen_ok) (h7 : inFix61 pow_res) (h8 : inFix61 led_fresh) :
    let new_ep := os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed cur_ep
    os_ui_hw_sm_os_ui_sm_p6_can_renew_permit_typed qstate ren_en latched_ind new_ep cur_ep
      hb_fresh rev_gen_ok pow_res led_fresh = 0 := by
  dsimp only
  have hsucc := p6_power_loss_epoch_checked_successor cur_ep h4
  by_cases hok : 0 <= cur_ep /\ cur_ep < SM_MAX_ID
  . have hinc := (hsucc.1 hok).1
    have h4n : inFix61 (cur_ep + 1) := by unfold SM_MAX_ID at hok; unfold inFix61; omega
    rw [hinc]
    exact p6_renew_permit_blocked_by_guard_failure
      qstate ren_en latched_ind (cur_ep + 1) cur_ep hb_fresh rev_gen_ok pow_res led_fresh
      h1 h2 h3 h4n h4 h5 h6 h7 h8 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (by omega))))))
  . have hbad : cur_ep < 0 \/ cur_ep >= SM_MAX_ID := by omega
    have hzero := hsucc.2 hbad
    have h0in : inFix61 0 := by unfold inFix61; omega
    rw [hzero]
    exact p6_renew_permit_blocked_by_guard_failure
      qstate ren_en latched_ind 0 cur_ep hb_fresh rev_gen_ok pow_res led_fresh
      h1 h2 h3 h0in h4 h5 h6 h7 h8 (Or.inr (Or.inr (Or.inr (Or.inl (by omega)))))

theorem p6_can_deliver_sample_iff (del_en sample_ep cur_ep perm_act pow_res : Int)
    (h1 : inFix61 del_en) (h2 : inFix61 sample_ep) (h3 : inFix61 cur_ep)
    (h4 : inFix61 perm_act) (h5 : inFix61 pow_res) :
    os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed del_en sample_ep cur_ep perm_act pow_res = 1 <->
    (del_en = 1 /\ perm_act = 1 /\ pow_res = 1 /\ cur_ep > 0 /\ sample_ep = cur_ep) := by
  simp only [os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, w0, w1]
  split <;> simp_all <;> omega

-- Multi-step composition: power loss blocks stale sample delivery on both normal bump AND exhaustion.
theorem p6_power_loss_blocks_stale_sample_delivery (del_en cur_ep perm_act pow_res : Int)
    (h1 : inFix61 del_en) (h2 : inFix61 cur_ep) (h3 : inFix61 perm_act) (h4 : inFix61 pow_res) :
    let new_ep := os_ui_hw_sm_os_ui_sm_p6_on_power_loss_epoch_typed cur_ep
    os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed del_en cur_ep new_ep perm_act pow_res = 0 := by
  dsimp only
  have hsucc := p6_power_loss_epoch_checked_successor cur_ep h2
  by_cases hok : 0 <= cur_ep /\ cur_ep < SM_MAX_ID
  . have hinc := (hsucc.1 hok).1
    have h2n : inFix61 (cur_ep + 1) := by unfold SM_MAX_ID at hok; unfold inFix61; omega
    rw [hinc]
    unfold os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed
    rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h2n,
        aFxWrap_of_inFix61 h3, aFxWrap_of_inFix61 h4, w0, w1]
    split
    . rename_i hc
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      omega
    . rfl
  . have hbad : cur_ep < 0 \/ cur_ep >= SM_MAX_ID := by omega
    have hzero := hsucc.2 hbad
    rw [hzero]
    unfold os_ui_hw_sm_os_ui_sm_p6_can_deliver_sample_typed
    rw [aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
        aFxWrap_of_inFix61 h4, w0, w1]
    split
    . rename_i hc
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      omega
    . rfl

theorem p6_can_enqueue_speaker_iff (sess_st flush_act framed_ro spk_quar out_conf
    spk_gen cur_spk_gen : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 flush_act) (h3 : inFix61 framed_ro)
    (h4 : inFix61 spk_quar) (h5 : inFix61 out_conf)
    (h6 : inFix61 spk_gen) (h7 : inFix61 cur_spk_gen) :
    os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker_typed sess_st flush_act framed_ro spk_quar
      out_conf spk_gen cur_spk_gen = 1 <->
    (sess_st = 1 /\ flush_act = 0 /\ framed_ro = 0 /\ spk_quar = 0 /\ out_conf = 1 /\
     cur_spk_gen > 0 /\ spk_gen = cur_spk_gen) := by
  simp only [os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
    aFxWrap_of_inFix61 h7, w0, w1]
  split <;> simp_all <;> omega

theorem p6_speaker_blocked_when_fenced_flushing_unconfined_or_stale
    (sess_st flush_act framed_ro spk_quar out_conf spk_gen cur_spk_gen : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 flush_act) (h3 : inFix61 framed_ro)
    (h4 : inFix61 spk_quar) (h5 : inFix61 out_conf)
    (h6 : inFix61 spk_gen) (h7 : inFix61 cur_spk_gen)
    (hfail : Ne sess_st 1 \/ Ne flush_act 0 \/ Ne framed_ro 0 \/ Ne spk_quar 0 \/
             Ne out_conf 1 \/ cur_spk_gen <= 0 \/ Ne spk_gen cur_spk_gen) :
    os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker_typed sess_st flush_act framed_ro spk_quar
      out_conf spk_gen cur_spk_gen = 0 := by
  simp only [os_ui_hw_sm_os_ui_sm_p6_can_enqueue_speaker_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6,
    aFxWrap_of_inFix61 h7, w0, w1]
  split <;> simp_all <;> omega

-- ===========================================================================
-- Family 4: Lock-Fence DAG, Disjoint Handle Namespaces & Confinement (12 public theorems)
-- ===========================================================================

theorem lf_supervised_rev_handle_range (seq : Int) (h1 : inFix61 seq) :
    ((0 <= seq /\ seq < SM_REV_HANDLE_BASE) ->
      os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq = SM_REV_HANDLE_BASE + seq /\
      SM_REV_HANDLE_BASE <= os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq /\
      os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq < 2 * SM_REV_HANDLE_BASE) /\
    ((seq < 0 \/ seq >= SM_REV_HANDLE_BASE) ->
      os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq = 0) := by
  unfold os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed SM_REV_HANDLE_BASE
  rw [aFxWrap_of_inFix61 h1, w0, wrev]
  constructor
  . intro hok
    have hbase : inFix61 1099511627776 := by unfold inFix61; omega
    have hsum : inFix61 (1099511627776 + seq) := by unfold inFix61; omega
    have hadd : aFxAddInt 1099511627776 seq = 1099511627776 + seq :=
      aFxAddInt_of_inFix61 hbase h1 hsum
    split
    . rw [hadd]; omega
    . rename_i hno
      exfalso; apply hno
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      omega
  . intro hbad
    split
    . rename_i hyes
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hyes
      omega
    . rfl

theorem lf_cap_handle_valid_iff (h : Int) (hh : inFix61 h) :
    os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed h = 1 <->
    (1 <= h /\ h < SM_REV_HANDLE_BASE) := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed,
    aFxWrap_of_inFix61 hh, w1, wrev, SM_REV_HANDLE_BASE]
  split <;> simp_all <;> omega

theorem lf_rev_handle_disjoint_from_cap_handle (seq h : Int)
    (hs : inFix61 seq) (hh : inFix61 h) :
    os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed
      (os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq) = 0 /\
    (os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed h = 1 ->
      Ne (os_ui_hw_sm_os_ui_sm_lf_supervised_rev_handle_typed seq) h) := by
  have hrev := lf_supervised_rev_handle_range seq hs
  have hcap := lf_cap_handle_valid_iff h hh
  by_cases hok : 0 <= seq /\ seq < SM_REV_HANDLE_BASE
  . have hval := (hrev.1 hok).1
    have hlo := (hrev.1 hok).2.1
    have hhi := (hrev.1 hok).2.2
    rw [hval]
    have hsum_in : inFix61 (SM_REV_HANDLE_BASE + seq) := by
      unfold inFix61 SM_REV_HANDLE_BASE at hok |-; omega
    have hcap0 :
        os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed (SM_REV_HANDLE_BASE + seq) = 0 := by
      unfold os_ui_hw_sm_os_ui_sm_lf_cap_handle_valid_typed
      rw [aFxWrap_of_inFix61 hsum_in, w1, wrev]
      unfold SM_REV_HANDLE_BASE at hok |-
      split
      . rename_i hc
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
        omega
      . rfl
    refine And.intro hcap0 ?_
    intro hvalid
    have hrange := hcap.1 hvalid
    unfold SM_REV_HANDLE_BASE at hrange hlo |-
    omega
  . have hbad : seq < 0 \/ seq >= SM_REV_HANDLE_BASE := by omega
    have hval := hrev.2 hbad
    rw [hval]
    refine And.intro (by decide) ?_
    intro hvalid
    have hrange := hcap.1 hvalid
    omega

-- Unconditional exact range & parity bounds for desktop_wasm MAC handles:
-- host handles are always odd in [3, 2^52 - 1]; app handles are always even in [2, 2^52 - 2].
theorem lf_mac_handle_ranges (raw : Int) :
    (3 <= os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed raw /\
     os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed raw <= SM_MAX_ID /\
     (os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed raw) % 2 = 1) /\
    (2 <= os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed raw /\
     os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed raw <= SM_HANDLE_EVEN_MASK /\
     (os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed raw) % 2 = 0) := by
  unfold SM_MAX_ID SM_HANDLE_EVEN_MASK
  constructor
  . unfold os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed
    rw [w2, wmax]
    split
    . omega
    . split
      . omega
      . rename_i hge hle
        have hdiv := aFxDivInt_two_of_range raw (by omega) (by omega)
        rw [hdiv.1]
        have h2in : inFix61 2 := by unfold inFix61; omega
        have h1in : inFix61 1 := by unfold inFix61; omega
        have hqin : inFix61 ((aFxWrap raw) / 2) := by unfold inFix61; omega
        have h2qin : inFix61 (2 * ((aFxWrap raw) / 2)) := by unfold inFix61; omega
        have h2q1in : inFix61 (2 * ((aFxWrap raw) / 2) + 1) := by unfold inFix61; omega
        rw [aFxMulInt_of_inFix61 h2in hqin h2qin, aFxAddInt_of_inFix61 h2qin h1in h2q1in]
        omega
  . unfold os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed
    rw [w2, wmax]
    split
    . omega
    . split
      . omega
      . rename_i hge hle
        have hdiv := aFxDivInt_two_of_range raw (by omega) (by omega)
        rw [hdiv.1]
        have h2in : inFix61 2 := by unfold inFix61; omega
        have hqin : inFix61 ((aFxWrap raw) / 2) := by unfold inFix61; omega
        have h2qin : inFix61 (2 * ((aFxWrap raw) / 2)) := by unfold inFix61; omega
        rw [aFxMulInt_of_inFix61 h2in hqin h2qin]
        omega

-- Unconditional disjointness: no host MAC handle can ever equal any app MAC handle.
theorem lf_host_app_mac_handles_disjoint (a b : Int) :
    Ne (os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed a)
       (os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed b) := by
  have ha := (lf_mac_handle_ranges a).1.2.2
  have hb := (lf_mac_handle_ranges b).2.2.2
  omega

-- Injectivity on non-clamped even indices k in [1, 2^51 - 1] (k = 0 intentionally clamps to {3, 2}).
theorem lf_mac_handles_injective_non_clamped (k1 k2 : Int)
    (h1 : 1 <= k1 /\ k1 <= 2251799813685247)
    (h2 : 1 <= k2 /\ k2 <= 2251799813685247) :
    (os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed (2 * k1) =
      os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed (2 * k2) -> k1 = k2) /\
    (os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed (2 * k1) =
      os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed (2 * k2) -> k1 = k2) := by
  have eval_both : forall k : Int, 1 <= k /\ k <= 2251799813685247 ->
      os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed (2 * k) = 2 * k + 1 /\
      os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed (2 * k) = 2 * k := by
    intro k hk
    have h2k_in : inFix61 (2 * k) := by unfold inFix61; omega
    have hw2k : aFxWrap (2 * k) = 2 * k := aFxWrap_of_inFix61 h2k_in
    have hdiv := aFxDivInt_two_of_range (2 * k) (by omega) (by omega)
    have hq : (aFxWrap (2 * k)) / 2 = k := by rw [hw2k]; omega
    have h2in : inFix61 2 := by unfold inFix61; omega
    have h1in : inFix61 1 := by unfold inFix61; omega
    have hkin : inFix61 k := by unfold inFix61; omega
    have h2k1_in : inFix61 (2 * k + 1) := by unfold inFix61; omega
    constructor
    . unfold os_ui_hw_sm_os_ui_sm_lf_mac_host_handle_typed
      rw [hw2k, w2, wmax]
      split
      . omega
      . split
        . omega
        . rw [hdiv.1, hq, aFxMulInt_of_inFix61 h2in hkin h2k_in,
              aFxAddInt_of_inFix61 h2k_in h1in h2k1_in]
    . unfold os_ui_hw_sm_os_ui_sm_lf_mac_app_handle_typed
      rw [hw2k, w2, wmax]
      split
      . omega
      . split
        . omega
        . rw [hdiv.1, hq, aFxMulInt_of_inFix61 h2in hkin h2k_in]
  have e1 := eval_both k1 h1
  have e2 := eval_both k2 h2
  rw [e1.1, e2.1, e1.2, e2.2]
  constructor <;> omega

-- Exact preliminary fence gate for receipt burn (live os_ui_hw also checks P8 STABLE/version/value).
theorem lf_can_burn_receipt_iff (sess_st qstate framed_ro receipt_valid : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate)
    (h3 : inFix61 framed_ro) (h4 : inFix61 receipt_valid) :
    os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt_typed sess_st qstate framed_ro receipt_valid = 1 <->
    (sess_st = 1 /\ qstate = 0 /\ framed_ro = 0 /\ receipt_valid = 1) := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, w0, w1]
  split <;> simp_all <;> omega

-- Exact preliminary fence gate for ui_result_read outcome materialization.
theorem lf_can_materialize_outcome_iff (sess_st qstate framed_ro owner_match gen_match dom_id : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate) (h3 : inFix61 framed_ro)
    (h4 : inFix61 owner_match) (h5 : inFix61 gen_match) (h6 : inFix61 dom_id) :
    os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed sess_st qstate framed_ro
      owner_match gen_match dom_id = 1 <->
    (sess_st = 1 /\ qstate = 0 /\ framed_ro = 0 /\ owner_match = 1 /\ gen_match = 1 /\ Ne dom_id 17) := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6, w0, w1, w17]
  split <;> simp_all <;> omega

theorem lf_decode_dom17_never_reads_result (sess_st qstate framed_ro owner_match gen_match : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate) (h3 : inFix61 framed_ro)
    (h4 : inFix61 owner_match) (h5 : inFix61 gen_match) :
    os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed sess_st qstate framed_ro
      owner_match gen_match 17 = 0 := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, w0, w1, w17]
  simp only [decide_true, Bool.not_true, Bool.and_false, Bool.false_eq_true, dite_false]

theorem lf_locked_or_quarantined_never_burns_receipt_or_materializes
    (sess_st qstate framed_ro receipt_valid owner_match gen_match dom_id : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate) (h3 : inFix61 framed_ro)
    (h4 : inFix61 receipt_valid) (h5 : inFix61 owner_match)
    (h6 : inFix61 gen_match) (h7 : inFix61 dom_id)
    (hfenced : Ne sess_st 1 \/ Ne qstate 0 \/ Ne framed_ro 0) :
    os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt_typed sess_st qstate framed_ro receipt_valid = 0 /\
    os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed sess_st qstate framed_ro
      owner_match gen_match dom_id = 0 := by
  constructor
  . simp only [os_ui_hw_sm_os_ui_sm_lf_can_burn_receipt_typed,
      aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      aFxWrap_of_inFix61 h4, w0, w1]
    split <;> simp_all <;> omega
  . simp only [os_ui_hw_sm_os_ui_sm_lf_can_materialize_outcome_typed,
      aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
      aFxWrap_of_inFix61 h5, aFxWrap_of_inFix61 h6, aFxWrap_of_inFix61 h7, w0, w1, w17]
    split <;> simp_all <;> omega

-- Exact preliminary fence gate for ui_focus_request (live os_ui_svc also enforces Root 9).
theorem lf_can_focus_request_iff (sess_st qstate secure_mode target_vis gesture_ok : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate) (h3 : inFix61 secure_mode)
    (h4 : inFix61 target_vis) (h5 : inFix61 gesture_ok) :
    os_ui_hw_sm_os_ui_sm_lf_can_focus_request_typed sess_st qstate secure_mode target_vis gesture_ok = 1 <->
    (sess_st = 1 /\ qstate = 0 /\ secure_mode = 0 /\ target_vis = 1 /\ gesture_ok = 1) := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_can_focus_request_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, w0, w1]
  split <;> simp_all <;> omega

theorem lf_secure_mode_or_locked_or_hidden_blocks_focus_request
    (sess_st qstate secure_mode target_vis gesture_ok : Int)
    (h1 : inFix61 sess_st) (h2 : inFix61 qstate) (h3 : inFix61 secure_mode)
    (h4 : inFix61 target_vis) (h5 : inFix61 gesture_ok)
    (hfail : Ne sess_st 1 \/ Ne qstate 0 \/ Ne secure_mode 0 \/ Ne target_vis 1 \/ Ne gesture_ok 1) :
    os_ui_hw_sm_os_ui_sm_lf_can_focus_request_typed sess_st qstate secure_mode target_vis gesture_ok = 0 := by
  simp only [os_ui_hw_sm_os_ui_sm_lf_can_focus_request_typed,
    aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2, aFxWrap_of_inFix61 h3,
    aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5, w0, w1]
  split <;> simp_all <;> omega

end OsUiHwSmSafety

-- ===========================================================================
-- Mandatory #print axioms audit for every public theorem (39 theorems)
-- ===========================================================================
#print axioms OsUiHwSmSafety.p3_release_sub_iff
#print axioms OsUiHwSmSafety.p3_custody_required_for_release
#print axioms OsUiHwSmSafety.p3_next_lock_latched_gen_resets_on_fault_or_quarantine
#print axioms OsUiHwSmSafety.p3_next_lock_latched_gen_latches_exact_fence
#print axioms OsUiHwSmSafety.p3_complete_lock_iff
#print axioms OsUiHwSmSafety.p3_fault_blocks_lock_completion_until_fresh_latch
#print axioms OsUiHwSmSafety.p3_quarantine_gen_bumps_only_on_entry
#print axioms OsUiHwSmSafety.p3_quarantine_gen_monotonic_in_range
#print axioms OsUiHwSmSafety.p3_recovery_allowed_iff
#print axioms OsUiHwSmSafety.p7_ev_kind_activating_iff
#print axioms OsUiHwSmSafety.p7_non_activating_kinds_never_activate
#print axioms OsUiHwSmSafety.p7_can_activate_iff
#print axioms OsUiHwSmSafety.p7_can_activate_requires_lock_watermark_quiet_auth_epoch_seq
#print axioms OsUiHwSmSafety.p7_sak_reclaim_terminal_only
#print axioms OsUiHwSmSafety.p7_trunc_floor_monotonic
#print axioms OsUiHwSmSafety.p7_trunc_floor_two_step_monotonic
#print axioms OsUiHwSmSafety.p7_eviction_blocks_pre_floor_activation
#print axioms OsUiHwSmSafety.p6_power_loss_epoch_checked_successor
#print axioms OsUiHwSmSafety.p6_resync_valid_state_iff
#print axioms OsUiHwSmSafety.p6_hw_power_state_valid_iff
#print axioms OsUiHwSmSafety.p6_can_renew_permit_iff
#print axioms OsUiHwSmSafety.p6_renew_permit_blocked_by_guard_failure
#print axioms OsUiHwSmSafety.p6_power_loss_blocks_stale_permit_renewal
#print axioms OsUiHwSmSafety.p6_can_deliver_sample_iff
#print axioms OsUiHwSmSafety.p6_power_loss_blocks_stale_sample_delivery
#print axioms OsUiHwSmSafety.p6_can_enqueue_speaker_iff
#print axioms OsUiHwSmSafety.p6_speaker_blocked_when_fenced_flushing_unconfined_or_stale
#print axioms OsUiHwSmSafety.lf_supervised_rev_handle_range
#print axioms OsUiHwSmSafety.lf_cap_handle_valid_iff
#print axioms OsUiHwSmSafety.lf_rev_handle_disjoint_from_cap_handle
#print axioms OsUiHwSmSafety.lf_mac_handle_ranges
#print axioms OsUiHwSmSafety.lf_host_app_mac_handles_disjoint
#print axioms OsUiHwSmSafety.lf_mac_handles_injective_non_clamped
#print axioms OsUiHwSmSafety.lf_can_burn_receipt_iff
#print axioms OsUiHwSmSafety.lf_can_materialize_outcome_iff
#print axioms OsUiHwSmSafety.lf_decode_dom17_never_reads_result
#print axioms OsUiHwSmSafety.lf_locked_or_quarantined_never_burns_receipt_or_materializes
#print axioms OsUiHwSmSafety.lf_can_focus_request_iff
#print axioms OsUiHwSmSafety.lf_secure_mode_or_locked_or_hidden_blocks_focus_request
