-- @alien-proof: extracted
/-
  OsNetAccessBridge: theorem N17_prov_rule_matches_os_access (docs/ALIEN-OS-NETWORKING-DESIGN.md Section 3.4).
  Proves, over the _typed companions only (without mixing AlienFS and AlienNet AVal models), that for all
  hwm, fhwm in 0..4, sinks in 0..63, and s in {8, 16} (3,200 cases), AlienFS's egress core
  (OsAccessExtracted.os_acc_egress_allowed_core_typed) with every lifecycle input fixed live and
  cap_sinks = 63 equals AlienNet's provenance predicate
  (OsNetAccessExtracted.os_net_access_os_net_prov_ok_typed) on the same tuple.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsAccessExtracted
import OsNetAccessExtracted

namespace OsNetAccessBridge

open AlienPrelude
open OsAccessExtracted
open OsNetAccessExtracted

private theorem aFxWrap_nonneg_small {x : Int} (h0 : 0 <= x) (h1 : x <= 63) : aFxWrap x = x := by
  dsimp only [aFxWrap, aFxHalf, aFxModVal]
  have hmod : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  rw [hmod]
  split <;> omega

private theorem lifecycle_live_true :
    os_acc_lifecycle_ok_typed 1 0 1 1 1 1 1 1 1 1 1 1 1 = true := by
  decide

private theorem lease_live_true :
    os_acc_lease_ok_typed 1 0 = true := by
  decide

private theorem and_63_8 : aFxWrap (aFxAndInt 63 8) = 8 := by decide
private theorem and_63_16 : aFxWrap (aFxAndInt 63 16) = 16 := by decide
private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w1 : aFxWrap 1 = 1 := rfl
private theorem w2 : aFxWrap 2 = 2 := rfl
private theorem w3 : aFxWrap 3 = 3 := rfl
private theorem w4 : aFxWrap 4 = 4 := rfl
private theorem w8 : aFxWrap 8 = 8 := rfl
private theorem w16 : aFxWrap 16 = 16 := rfl
private theorem w32 : aFxWrap 32 = 32 := rfl
private theorem w63 : aFxWrap 63 = 63 := rfl

/--
  N17 (docs/ALIEN-OS-NETWORKING-DESIGN.md Section 3.4): provenance equivalence between AlienFS
  `os_acc_egress_allowed_core_typed` (with all lifecycle inputs fixed live, `cap_sinks = 63`,
  `now_ms = 1`, `lease_exp = 0`) and AlienNet `os_net_access_os_net_prov_ok_typed` for all
  `hwm, fhwm in 0..4`, `sinks in 0..63`, and `s in {8, 16}` (3,200 cases).
-/
theorem N17_prov_rule_matches_os_access
    (hwm fhwm sinks s : Int)
    (hhwm : 0 <= hwm /\ hwm <= 4)
    (hfhwm : 0 <= fhwm /\ fhwm <= 4)
    (hsinks : 0 <= sinks /\ sinks <= 63)
    (hs : s = 8 \/ s = 16) :
    OsAccessExtracted.os_acc_egress_allowed_core_typed
      1 1 1 1 1 1 1 1 1 1 1 1 63 hwm fhwm sinks s 1 0 =
    OsNetAccessExtracted.os_net_access_os_net_prov_ok_typed
      hwm fhwm sinks s := by
  have wh : aFxWrap hwm = hwm := aFxWrap_nonneg_small hhwm.1 (by omega)
  have wf : aFxWrap fhwm = fhwm := aFxWrap_nonneg_small hfhwm.1 (by omega)
  have wk : aFxWrap sinks = sinks := aFxWrap_nonneg_small hsinks.1 hsinks.2
  unfold os_acc_egress_allowed_core_typed os_acc_sink_gate_ok_typed
  unfold os_net_access_os_net_prov_ok_typed os_net_access_os_net_mask_p_typed
  rw [lifecycle_live_true, lease_live_true]
  rcases hs with rfl | rfl
  . simp only [wh, wf, wk, w0, w1, w2, w3, w4, w8, w16, w32, w63, and_63_8,
               Int.reduceEq, Int.reduceLE, decide_true, decide_false,
               Bool.true_and, Bool.and_true, Bool.and_false,
               Bool.or_true, Bool.or_false, Bool.not_false, dite_true]
    have h1 : decide (0 <= sinks) = true := decide_eq_true hsinks.1
    have h2 : decide (sinks <= 63) = true := decide_eq_true hsinks.2
    have h3 : decide (0 <= hwm) = true := decide_eq_true hhwm.1
    have h4 : decide (hwm <= 4) = true := decide_eq_true hhwm.2
    have h5 : decide (0 <= fhwm) = true := decide_eq_true hfhwm.1
    have h6 : decide (fhwm <= 4) = true := decide_eq_true hfhwm.2
    simp only [h1, h2, h3, h4, h5, h6, Bool.and_true, dite_true]
    by_cases hlt3 : hwm < 3
    . by_cases hlt2 : fhwm < 2
      . simp [hlt3, hlt2]
      . simp [hlt3, hlt2]
    . simp [hlt3]
  . simp only [wh, wf, wk, w0, w1, w2, w3, w4, w8, w16, w32, w63, and_63_16,
               Int.reduceEq, Int.reduceLE, decide_true, decide_false,
               Bool.true_and, Bool.and_true,
               Bool.or_true, Bool.or_false, dite_true]
    have h1 : decide (0 <= sinks) = true := decide_eq_true hsinks.1
    have h2 : decide (sinks <= 63) = true := decide_eq_true hsinks.2
    have h3 : decide (0 <= hwm) = true := decide_eq_true hhwm.1
    have h4 : decide (hwm <= 4) = true := decide_eq_true hhwm.2
    have h5 : decide (0 <= fhwm) = true := decide_eq_true hfhwm.1
    have h6 : decide (fhwm <= 4) = true := decide_eq_true hfhwm.2
    simp only [h1, h2, h3, h4, h5, h6, Bool.and_true, dite_true]
    by_cases hlt3 : hwm < 3
    . by_cases hlt2 : fhwm < 2
      . by_cases heq2 : hwm = 2
        . simp [hlt2, heq2]
        . simp [hlt3, hlt2, heq2]
      . simp [hlt3, hlt2]
    . simp [hlt3]

end OsNetAccessBridge

#print axioms OsNetAccessBridge.N17_prov_rule_matches_os_access
