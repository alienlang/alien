-- @alien-proof: extracted
/-
  OsBootM5Safety: universal & multi-step inductive Lean 4.36.0 safety proofs for all 4 AlienOS Wave M5
  post-v1 state machines directly over the mechanically extracted kernel OsBootM5SmExtracted:
    Family 1: AOSHF-AGG1 Super-Root Freshness & 3-Way Persist (os_keystore_user.aln)
    Family 2: Display Lock Fence (0..4) & Fail-Before-Verify UnlockMeta (os_keystore_user.aln)
    Family 3: Dynamic .aosa T-RESERVE dom_hwm, Tri-Signed AOSPR1 & 2-Phase Uninstall (os_pkg_install.aln)
    Family 4: AOSPV2 Stage-1 Writer-Credential Rollover Convergence & Idempotence (os_boot_ops_v2.aln)
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsBootM5SmExtracted

open AlienPrelude
open OsBootM5SmExtracted

namespace OsBootM5Safety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

def M5_MAX_ID : Int := 4503599627370495

private theorem aFxWrap_of_inFix61 {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h; unfold aFxWrap aFxModVal aFxHalf; dsimp only
  by_cases hge : 0 <= n
  . have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]; split <;> omega
  . have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 = n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [<- h1]; exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]; split <;> omega

private theorem aFxAddInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hs : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt; rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hs]

private theorem shift1_lt_524288 (k : Nat) (hk : k <= 18) : (1 : Nat) <<< k < 524288 := by
  have h1 : (1 : Nat) <<< k = 2 ^ k := by simp [Nat.shiftLeft_eq]
  rw [h1]
  have h2 : 2 ^ k <= 2 ^ 18 := Nat.pow_le_pow_right (by decide) hk
  omega

private theorem or_lt_524288 (a b : Nat) (ha : a < 524288) (hb : b < 524288) : (a ||| b) < 524288 := by
  have h1 : a < 2 ^ 19 := by omega
  have h2 : b < 2 ^ 19 := by omega
  have h3 : (a ||| b) < 2 ^ 19 := Nat.or_lt_two_pow h1 h2
  omega

private theorem aFxShl1_eq {idx : Int} (h0 : 0 <= idx) (h18 : idx <= 18) :
    aFxShlInt 1 idx = (((1 : Nat) <<< idx.toNat : Nat) : Int) := by
  unfold aFxShlInt aFxModVal; dsimp only
  have hwi : aFxWrap idx = idx := aFxWrap_of_inFix61 (by unfold inFix61; omega)
  rw [hwi]
  have hm64 : Int.emod idx 64 = idx := Int.emod_eq_of_lt h0 (by omega)
  have hm1 : Int.emod (1 : Int) 2305843009213693952 = 1 := Int.emod_eq_of_lt (by omega) (by omega)
  rw [hm64, hm1]
  have hlt : (1 : Nat) <<< idx.toNat < 524288 := shift1_lt_524288 idx.toNat (by omega)
  have h0n : (0 : Int) <= (((1 : Nat) <<< idx.toNat : Nat) : Int) := Int.natCast_nonneg _
  have hln : (((1 : Nat) <<< idx.toNat : Nat) : Int) < 524288 := Int.ofNat_lt.mpr hlt
  change aFxWrap (((1 : Nat) <<< idx.toNat : Nat) : Int) = (((1 : Nat) <<< idx.toNat : Nat) : Int)
  exact aFxWrap_of_inFix61 (by unfold inFix61; omega)

private theorem aFxOr_small_eq {a b : Int} (ha0 : 0 <= a) (ha1 : a <= 524287) (hb0 : 0 <= b) (hb1 : b <= 524287) :
    aFxOrInt a b = ((a.toNat ||| b.toNat : Nat) : Int) := by
  unfold aFxOrInt aFxModVal
  have hma : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hmb : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  rw [hma, hmb]
  have hlt : (a.toNat ||| b.toNat) < 524288 := or_lt_524288 a.toNat b.toNat (by omega) (by omega)
  change aFxWrap ((a.toNat ||| b.toNat : Nat) : Int) = ((a.toNat ||| b.toNat : Nat) : Int)
  exact aFxWrap_of_inFix61 (by unfold inFix61; omega)

-- ===========================================================================
-- Family 1: AOSHF-AGG1 Super-Root Freshness & 3-Way Durable Persist
-- ===========================================================================

-- 1. Frozen HwLockState unconditionally blocks AOSHF-AGG1 begin-update.
theorem agg_begin_refuses_frozen (rec po own ag : Int)
    (hr : 0 <= rec /\ rec <= 1) (hp : 0 <= po /\ po <= 3) (ho : 1 <= own /\ own <= 3)
    (hg : 0 <= ag /\ ag < M5_MAX_ID) :
    os_boot_m5_sm_m5_agg_begin_ok_typed 1 rec po own ag = 0 := by
  unfold os_boot_m5_sm_m5_agg_begin_ok_typed M5_MAX_ID at *
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 2. Unreconciled AggFreshCoord unconditionally blocks begin-update (Root 23 mandatory before mutate).
theorem agg_begin_requires_reconciled (frz po own ag : Int)
    (hf : 0 <= frz /\ frz <= 1) (hp : 0 <= po /\ po <= 3) (ho : 1 <= own /\ own <= 3)
    (hg : 0 <= ag /\ ag < M5_MAX_ID) :
    os_boot_m5_sm_m5_agg_begin_ok_typed frz 0 po own ag = 0 := by
  unfold os_boot_m5_sm_m5_agg_begin_ok_typed M5_MAX_ID at *
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 3. Cross-owner exclusion: if ANY pending_owner != 0 is in flight, no subsystem may begin-update.
theorem agg_begin_exclusive_owner (frz rec po own ag : Int)
    (hf : 0 <= frz /\ frz <= 1) (hr : 0 <= rec /\ rec <= 1) (hp : 1 <= po /\ po <= 3)
    (ho : 1 <= own /\ own <= 3) (hg : 0 <= ag /\ ag < M5_MAX_ID) :
    os_boot_m5_sm_m5_agg_begin_ok_typed frz rec po own ag = 0 := by
  unfold os_boot_m5_sm_m5_agg_begin_ok_typed M5_MAX_ID at *
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show po ≠ 0 by omega]

-- 4. Generation ceiling: agg_gen >= M5_MAX_ID is refused (blocks 52-bit counter overflow).
theorem agg_begin_refuses_ceiling (frz rec po own : Int)
    (hf : 0 <= frz /\ frz <= 1) (hr : 0 <= rec /\ rec <= 1) (hp : 0 <= po /\ po <= 3)
    (ho : 1 <= own /\ own <= 3) :
    os_boot_m5_sm_m5_agg_begin_ok_typed frz rec po own M5_MAX_ID = 0 := by
  unfold os_boot_m5_sm_m5_agg_begin_ok_typed M5_MAX_ID at *
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 4b. Exact iff characterization of begin-update admission (including owner in 1..3 & agg_gen < M5_MAX_ID).
theorem agg_begin_iff_valid (frz rec po own ag : Int)
    (hf : 0 <= frz /\ frz <= 1) (hr : 0 <= rec /\ rec <= 1) (hp : 0 <= po /\ po <= 3)
    (ho : 0 <= own /\ own <= 7) (hg : 0 <= ag /\ ag <= M5_MAX_ID) :
    os_boot_m5_sm_m5_agg_begin_ok_typed frz rec po own ag = 1 <->
      (frz = 0 /\ rec = 1 /\ po = 0 /\ 1 <= own /\ own <= 3 /\ ag < M5_MAX_ID) := by
  unfold os_boot_m5_sm_m5_agg_begin_ok_typed M5_MAX_ID at *
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
        exact ⟨hc.1.1.2, hc.1.2, hc.2, hc.1.1.1.1.1.1.2, hc.1.1.1.1.1.2, hc.1.1.1.2⟩
    . omega
  . rintro ⟨rfl, rfl, rfl, ho1, ho3, hag⟩
    simp [ho1, ho3, hag, show 0 <= ag from hg.1]

-- 5. Finish-update admits ONLY unfrozen, exact owner match, AND ct-eq commit match.
theorem agg_finish_iff_valid (frz po own ceq : Int)
    (hf : 0 <= frz /\ frz <= 1) (hp : 0 <= po /\ po <= 3) (ho : 1 <= own /\ own <= 3)
    (hc : 0 <= ceq /\ ceq <= 1) :
    os_boot_m5_sm_m5_agg_finish_ok_typed frz po own ceq = 1 <-> (frz = 0 /\ po = own /\ ceq = 1) := by
  unfold os_boot_m5_sm_m5_agg_finish_ok_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hcnd =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hcnd
        exact ⟨hcnd.1.1.2, hcnd.1.2, hcnd.2⟩
    . omega
  . rintro ⟨h1, h2, h3⟩; subst h1; subst h2; subst h3
    simp [show 0 <= po by omega, show po <= 3 by omega, show 1 <= po by omega]

-- 6. Sticky PERSIST-INDET freeze: once frozen = 1, ANY 3-way persist outcome keeps frozen = 1.
theorem agg_persist_freeze_sticky (rc : Int) (hr : 0 <= rc /\ rc <= 2) :
    os_boot_m5_sm_m5_agg_persist_next_frozen_typed 1 rc = 1 := by
  unfold os_boot_m5_sm_m5_agg_persist_next_frozen_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 0 <= rc from hr.1, show rc <= 2 from hr.2]

-- 7. PERSIST-INDET (2) ALWAYS transitions frozen -> 1 from either state.
theorem agg_persist_indet_freezes (frz : Int) (hf : 0 <= frz /\ frz <= 1) :
    os_boot_m5_sm_m5_agg_persist_next_frozen_typed frz 2 = 1 := by
  unfold os_boot_m5_sm_m5_agg_persist_next_frozen_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 0 <= frz from hf.1, show frz <= 1 from hf.2]

-- 8. Multi-step inductive trace: once frozen, an entire sequence of 3-way persist outcomes remains frozen = 1!
def aggFreezeTrace : List Int -> Int -> Int
  | [], f => f
  | rc :: rest, f => aggFreezeTrace rest (os_boot_m5_sm_m5_agg_persist_next_frozen_typed f rc)

theorem agg_freeze_trace_irreversible (rcs : List Int) (hvalid : ∀ r ∈ rcs, 0 <= r /\ r <= 2) :
    aggFreezeTrace rcs 1 = 1 := by
  induction rcs with
  | nil => rfl
  | cons r rest ih =>
      simp only [aggFreezeTrace]
      rw [agg_persist_freeze_sticky r (hvalid r (List.mem_cons_self ..))]
      exact ih (fun x hx => hvalid x (List.mem_cons_of_mem r hx))

-- 9. Both PERSIST-NOT-ISSUED (1) and PERSIST-INDET (2) unconditionally clear reconciled -> 0!
theorem agg_persist_non_ok_clears_reconciled (rec rc : Int)
    (hrec : 0 <= rec /\ rec <= 1) (hrc : 1 <= rc /\ rc <= 2) :
    os_boot_m5_sm_m5_agg_persist_next_rec_typed rec rc = 0 := by
  unfold os_boot_m5_sm_m5_agg_persist_next_rec_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 0 <= rec from hrec.1, show rec <= 1 from hrec.2,
        show 0 <= rc by omega, show rc <= 2 from hrc.2, show rc ≠ 0 by omega]

-- ===========================================================================
-- Family 2: Display Lock Fence (0..4) & Fail-Before-Verify UnlockMeta
-- ===========================================================================

-- 10. Unlock is admitted ONLY when enrolled=1, unfrozen=0, and lock_state in {0 NEVER, 2 LOCKED}.
theorem uf_unlock_admit_iff (st en frz : Int)
    (hs : 0 <= st /\ st <= 4) (he : 0 <= en /\ en <= 1) (hf : 0 <= frz /\ frz <= 1) :
    os_boot_m5_sm_m5_uf_unlock_admit_typed st en frz = 1 <-> (en = 1 /\ frz = 0 /\ (st = 0 \/ st = 2)) := by
  unfold os_boot_m5_sm_m5_uf_unlock_admit_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc =>
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hc
        exact ⟨hc.1.1.2, hc.1.2, hc.2⟩
    . omega
  . rintro ⟨h1, h2, h3⟩; subst h1; subst h2
    rcases h3 with rfl | rfl <;> simp

-- 11. Unlock refuses active/transitional states 1 (UNLOCKED), 3 (LOCKING), and 4 (UNLOCKING-DISPLAY).
theorem uf_unlock_refuses_active_and_transitional (st en frz : Int)
    (hs : st = 1 \/ st = 3 \/ st = 4) (he : 0 <= en /\ en <= 1) (hf : 0 <= frz /\ frz <= 1) :
    os_boot_m5_sm_m5_uf_unlock_admit_typed st en frz = 0 := by
  have hst : 0 <= st /\ st <= 4 := by rcases hs with rfl | rfl | rfl <;> omega
  have hiff := uf_unlock_admit_iff st en frz hst he hf
  have hne : os_boot_m5_sm_m5_uf_unlock_admit_typed st en frz ≠ 1 := by
    intro h1; have ⟨_, _, h02⟩ := hiff.mp h1; rcases hs with rfl | rfl | rfl <;> omega
  unfold os_boot_m5_sm_m5_uf_unlock_admit_typed at hne ⊢
  split at hne <;> split <;> first | rfl | contradiction

-- 12. Display Lock Fence: entering UNLOCKED (1) requires UNLOCKING-DISPLAY (4) + exact boot_id + epoch + ack!
theorem uf_display_ack_iff_unlocked (st beq eeq ack : Int)
    (hs : 0 <= st /\ st <= 4) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) (ha : 0 <= ack /\ ack <= 1) :
    os_boot_m5_sm_m5_uf_display_ack_next_typed st beq eeq ack = 1 <-> (st = 4 /\ beq = 1 /\ eeq = 1 /\ ack = 1) := by
  unfold os_boot_m5_sm_m5_uf_display_ack_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
        exact ⟨hc.1.1.1.2, hc.1.1.2, hc.1.2, hc.2⟩
    . omega
  . rintro ⟨rfl, rfl, rfl, rfl⟩; simp

-- 13. Cannot skip UNLOCKING-DISPLAY (4): states 0, 1, 2, 3 all return -1 on display ack.
theorem uf_display_ack_no_skip (st beq eeq ack : Int)
    (hs : 0 <= st /\ st <= 3) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) (ha : 0 <= ack /\ ack <= 1) :
    os_boot_m5_sm_m5_uf_display_ack_next_typed st beq eeq ack = -1 := by
  unfold os_boot_m5_sm_m5_uf_display_ack_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show st ≠ 4 by omega]

-- 14. begin-lock refuses NEVER-UNLOCKED (0), LOCKED (2), and LOCKING (3); accepts ONLY {1, 4} -> 3.
theorem uf_begin_lock_iff (st : Int) (hs : 0 <= st /\ st <= 4) :
    os_boot_m5_sm_m5_uf_begin_lock_next_typed st = 3 <-> (st = 1 \/ st = 4) := by
  unfold os_boot_m5_sm_m5_uf_begin_lock_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc => simp only [Bool.or_eq_true, decide_eq_true_eq] at hc; exact hc
    . omega
  . rintro (rfl | rfl) <;> simp

-- 15. finish-lock transitions ONLY 3 (LOCKING) -> 2 (LOCKED) under bound (boot_id, lock_epoch, ack).
theorem uf_finish_lock_iff (st beq eeq ack : Int)
    (hs : 0 <= st /\ st <= 4) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) (ha : 0 <= ack /\ ack <= 1) :
    os_boot_m5_sm_m5_uf_finish_lock_next_typed st beq eeq ack = 2 <-> (st = 3 /\ beq = 1 /\ eeq = 1 /\ ack = 1) := by
  unfold os_boot_m5_sm_m5_uf_finish_lock_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
        exact ⟨hc.1.1.1.2, hc.1.1.2, hc.1.2, hc.2⟩
    . omega
  . rintro ⟨rfl, rfl, rfl, rfl⟩; simp

-- 16. Cross-boot handle rejection: boot_eq = 0 refuses ALL user-factor AEAD calls (KC-AFU & KC-UNLOCKED).
theorem uf_aead_refuses_cross_boot (kc st eeq : Int)
    (hk : 0 <= kc /\ kc <= 7) (hs : 0 <= st /\ st <= 4) (he : 0 <= eeq /\ eeq <= 1) :
    os_boot_m5_sm_m5_uf_aead_class_ok_typed kc st 0 eeq = 0 := by
  unfold os_boot_m5_sm_m5_uf_aead_class_ok_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 17. KC-UNLOCKED (4) is admitted IF AND ONLY IF lock_state == 1 (UNLOCKED) AND boot_eq == 1 AND ep_eq == 1!
theorem uf_aead_unlocked_exclusive (st beq eeq : Int)
    (hs : 0 <= st /\ st <= 4) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) :
    os_boot_m5_sm_m5_uf_aead_class_ok_typed 4 st beq eeq = 1 <-> (st = 1 /\ beq = 1 /\ eeq = 1) := by
  unfold os_boot_m5_sm_m5_uf_aead_class_ok_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h
    split at h
    . next h1 =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at h1
        split at h
        . next h2 => simp at h2
        . split at h
          . next h3 =>
              simp only [Bool.and_eq_true, decide_eq_true_eq] at h3
              exact ⟨h3.1.2, h1.2, h3.2⟩
          . omega
    . omega
  . rintro ⟨rfl, rfl, rfl⟩; simp

-- 18. KC-AFU (2) is strictly refused in BFU state 0 (NEVER-UNLOCKED).
theorem uf_aead_afu_refuses_bfu (beq eeq : Int) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) :
    os_boot_m5_sm_m5_uf_aead_class_ok_typed 2 0 beq eeq = 0 := by
  unfold os_boot_m5_sm_m5_uf_aead_class_ok_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 19. KC-DEVICE (1) is strictly refused by the user-factor AEAD path.
theorem uf_aead_refuses_device_class (st beq eeq : Int)
    (hs : 0 <= st /\ st <= 4) (hb : 0 <= beq /\ beq <= 1) (he : 0 <= eeq /\ eeq <= 1) :
    os_boot_m5_sm_m5_uf_aead_class_ok_typed 1 st beq eeq = 0 := by
  unfold os_boot_m5_sm_m5_uf_aead_class_ok_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 20. Fail-before-verify: wrong passphrase (matched=0) strictly increments fails by +1.
theorem uf_fails_mismatch_increments (f mf : Int) (hf : 0 <= f) (hmf : 1 <= mf /\ mf <= 1024) (hlt : f < mf) :
    os_boot_m5_sm_m5_uf_fails_next_typed f mf 0 = f + 1 := by
  unfold os_boot_m5_sm_m5_uf_fails_next_typed
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 0 <= f from hf, show 1 <= mf from hmf.1, show mf <= 1024 from hmf.2, show f < mf from hlt]

-- 21. Fail-before-verify: exhausted counter (fails >= max_fails) is ALWAYS refused (-1), even on matched=1!
theorem uf_fails_exhausted_refused (f mf m : Int)
    (hf : mf <= f /\ f <= 1024) (hmf : 1 <= mf /\ mf <= 1024) (hm : 0 <= m /\ m <= 1) :
    os_boot_m5_sm_m5_uf_fails_next_typed f mf m = -1 := by
  unfold os_boot_m5_sm_m5_uf_fails_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show ¬(f < mf) by omega]

-- 22. Multi-step inductive trace: k consecutive wrong passphrases advance fails by exactly +k (up to max_fails).
def ufWrongTrace : Nat -> Int -> Int -> Int
  | 0, f, _ => f
  | k + 1, f, mf => ufWrongTrace k (os_boot_m5_sm_m5_uf_fails_next_typed f mf 0) mf

theorem uf_wrong_trace_exact (k : Nat) (f mf : Int)
    (hf : 0 <= f) (hmf : 1 <= mf /\ mf <= 1024) (hbound : f + (k : Int) <= mf) :
    ufWrongTrace k f mf = f + (k : Int) := by
  induction k generalizing f with
  | zero => simp [ufWrongTrace]
  | succ k ih =>
      simp only [ufWrongTrace]
      have hlt : f < mf := by omega
      rw [uf_fails_mismatch_increments f mf hf hmf hlt]
      have h1 := ih (f + 1) (by omega) (by omega)
      omega

-- ===========================================================================
-- Family 3: Dynamic .aosa T-RESERVE dom_hwm, AOSPR1 Tri-Sig & 2-Phase Uninstall
-- ===========================================================================

-- 23. T-RESERVE strict monotonicity: dom_hwm ALWAYS advances by +1 BEFORE consent (matches Root 15 ceiling 1048574 -> 1048575;
--     note consent_ok is structurally unused because T-RESERVE commits unconditionally before P8 consent is requested).
theorem pkg_reserve_strictly_monotone (hwm cok : Int)
    (hh : 63 <= hwm /\ hwm <= 1048574) (hc : 0 <= cok /\ cok <= 1) :
    os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed hwm cok = hwm + 1 := by
  unfold os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 63 <= hwm from hh.1, show hwm <= 1048574 from hh.2, show 0 <= cok from hc.1, show cok <= 1 from hc.2]

-- 24. T-RESERVE consent-invariance: denied consent (0) produces the EXACT SAME next dom_hwm as granted consent (1).
theorem pkg_reserve_independent_of_consent (hwm : Int) (hh : 63 <= hwm /\ hwm <= 1048574) :
    os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed hwm 0 = os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed hwm 1 := by
  rw [pkg_reserve_strictly_monotone hwm 0 hh (by omega), pkg_reserve_strictly_monotone hwm 1 hh (by omega)]

-- 25. T-RESERVE ceiling refusal at BA-DOM-APP-MAX (1048575) matching Root 15 os-ba-dom-alloc-ok.
theorem pkg_reserve_refuses_ceiling (cok : Int) (hc : 0 <= cok /\ cok <= 1) :
    os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed 1048575 cok = -1 := by
  unfold os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 26. Multi-step inductive T-RESERVE trace: domain IDs NEVER repeat across arbitrary consent/deny sequences!
def pkgReserveTrace : List Int -> Int -> Int
  | [], h => h
  | c :: cs, h => pkgReserveTrace cs (os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed h c)

theorem pkg_reserve_trace_never_reuses (cs : List Int) (h : Int)
    (hc : ∀ c ∈ cs, 0 <= c /\ c <= 1)
    (hlo : 63 <= h) (hhi : h + (cs.length : Int) <= 1048575) :
    pkgReserveTrace cs h = h + (cs.length : Int) := by
  induction cs generalizing h with
  | nil => simp [pkgReserveTrace]
  | cons c rest ih =>
      simp only [pkgReserveTrace, List.length_cons] at hhi ⊢
      have hc0 : 0 <= c /\ c <= 1 := hc c (List.mem_cons_self ..)
      have hbound : 63 <= h /\ h <= 1048574 := ⟨hlo, by omega⟩
      rw [pkg_reserve_strictly_monotone h c hbound hc0]
      have h1 := ih (h + 1) (fun x hx => hc x (List.mem_cons_of_mem c hx)) (by omega) (by omega)
      omega

-- 27. AOSPR1 tri-signed unanimity: admits IF AND ONLY IF old=1, new=1, store=1 AND rot_seq == cur_seq + 1!
theorem pkg_rot_admit_iff (oo no so rs cs : Int)
    (h1 : 0 <= oo /\ oo <= 1) (h2 : 0 <= no /\ no <= 1) (h3 : 0 <= so /\ so <= 1)
    (hcs : 0 <= cs /\ cs < M5_MAX_ID) (hrs : 1 <= rs /\ rs <= M5_MAX_ID) :
    os_boot_m5_sm_m5_pkg_rot_admit_typed oo no so rs cs = 1 <-> (oo = 1 /\ no = 1 /\ so = 1 /\ rs = cs + 1) := by
  unfold os_boot_m5_sm_m5_pkg_rot_admit_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . next hc =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
        exact ⟨hc.1.1.1.2, hc.1.1.2, hc.1.2, hc.2⟩
    . omega
  . rintro ⟨rfl, rfl, rfl, rfl⟩
    simp [show 0 <= cs from hcs.1, show cs < 4503599627370495 from hcs.2,
          show 1 <= cs + 1 by omega, show cs + 1 <= 4503599627370495 by omega]

-- 28. Missing ANY of the 3 AOSPR1 signatures (old, new, or store) unconditionally rejects rotation.
theorem pkg_rot_missing_any_sig_fails (oo no so rs cs : Int)
    (h1 : 0 <= oo /\ oo <= 1) (h2 : 0 <= no /\ no <= 1) (h3 : 0 <= so /\ so <= 1)
    (hcs : 0 <= cs /\ cs < M5_MAX_ID) (hrs : 1 <= rs /\ rs <= M5_MAX_ID)
    (hmiss : oo = 0 \/ no = 0 \/ so = 0) :
    os_boot_m5_sm_m5_pkg_rot_admit_typed oo no so rs cs = 0 := by
  unfold os_boot_m5_sm_m5_pkg_rot_admit_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  rcases hmiss with rfl | rfl | rfl <;> simp

-- 29. 2-phase uninstall Phase 2 MUST refuse REG-RETIRED (5) if ANY live cap remains (has_live_caps = 1)!
theorem pkg_uninstall_refuses_live_caps (st purged : Int)
    (hs : 0 <= st /\ st <= 5) (hp : 0 <= purged /\ purged <= 1) :
    os_boot_m5_sm_m5_pkg_uninstall_next_typed st 2 1 purged = -1 := by
  unfold os_boot_m5_sm_m5_pkg_uninstall_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 30. 2-phase uninstall Phase 2 MUST refuse REG-RETIRED (5) unless Space purge succeeded (space_purged = 1)!
theorem pkg_uninstall_requires_space_purge (st caps : Int)
    (hs : 0 <= st /\ st <= 5) (hc : 0 <= caps /\ caps <= 1) :
    os_boot_m5_sm_m5_pkg_uninstall_next_typed st 2 caps 0 = -1 := by
  unfold os_boot_m5_sm_m5_pkg_uninstall_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 31. Exact 2-phase uninstall retirement iff: REG-RETIRED (5) reachable ONLY from REG-REMOVING (4) + 0 caps + purged!
theorem pkg_uninstall_retire_iff (st ph caps purged : Int)
    (hs : 0 <= st /\ st <= 5) (hph : 1 <= ph /\ ph <= 2)
    (hc : 0 <= caps /\ caps <= 1) (hp : 0 <= purged /\ purged <= 1) :
    os_boot_m5_sm_m5_pkg_uninstall_next_typed st ph caps purged = 5 <->
      (st = 4 /\ ph = 2 /\ caps = 0 /\ purged = 1) := by
  unfold os_boot_m5_sm_m5_pkg_uninstall_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  constructor
  . intro h; split at h
    . split at h
      . omega
      . split at h
        . next hc2 =>
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hc2
            exact ⟨hc2.1.1.2, hc2.1.1.1, hc2.1.2, hc2.2⟩
        . omega
    . omega
  . rintro ⟨rfl, rfl, rfl, rfl⟩; simp

-- 32. Terminal absorption: REG-RETIRED (5) cannot transition under ANY uninstall phase.
theorem pkg_retired_terminal (ph caps purged : Int)
    (hph : 1 <= ph /\ ph <= 2) (hc : 0 <= caps /\ caps <= 1) (hp : 0 <= purged /\ purged <= 1) :
    os_boot_m5_sm_m5_pkg_uninstall_next_typed 5 ph caps purged = -1 := by
  unfold os_boot_m5_sm_m5_pkg_uninstall_next_typed
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- ===========================================================================
-- Family 4: AOSPV2 Stage-1 Writer-Credential Rollover
-- ===========================================================================

-- 33. AOSPV1 (pol_ver = 1) is unconditionally refused by begin, step, AND complete!
theorem roll_v1_begin_refused (s1 cg pg dm : Int)
    (hs : 0 <= s1 /\ s1 <= 1) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) :
    os_boot_m5_sm_m5_roll_begin_ok_typed 1 s1 cg pg dm = 0 := by
  unfold os_boot_m5_sm_m5_roll_begin_ok_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

theorem roll_v1_step_refused (s1 cg pg dm idx : Int)
    (hs : 0 <= s1 /\ s1 <= 1) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) (hi : 0 <= idx /\ idx <= 18) :
    os_boot_m5_sm_m5_roll_step_mask_typed 1 s1 cg pg dm idx = -1 := by
  unfold os_boot_m5_sm_m5_roll_step_mask_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

theorem roll_v1_complete_refused (s1 cg pg dm : Int)
    (hs : 0 <= s1 /\ s1 <= 1) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) :
    os_boot_m5_sm_m5_roll_complete_next_gen_typed 1 s1 cg pg dm = -1 := by
  unfold os_boot_m5_sm_m5_roll_complete_next_gen_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 34. Non-Stage-1 runtime caller (in_s1 = 0) is unconditionally refused by begin, step, AND complete!
theorem roll_runtime_begin_refused (pv cg pg dm : Int)
    (hpv : 1 <= pv /\ pv <= 2) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) :
    os_boot_m5_sm_m5_roll_begin_ok_typed pv 0 cg pg dm = 0 := by
  unfold os_boot_m5_sm_m5_roll_begin_ok_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

theorem roll_runtime_step_refused (pv cg pg dm idx : Int)
    (hpv : 1 <= pv /\ pv <= 2) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) (hi : 0 <= idx /\ idx <= 18) :
    os_boot_m5_sm_m5_roll_step_mask_typed pv 0 cg pg dm idx = -1 := by
  unfold os_boot_m5_sm_m5_roll_step_mask_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

theorem roll_runtime_complete_refused (pv cg pg dm : Int)
    (hpv : 1 <= pv /\ pv <= 2) (hcg : 1 <= cg /\ cg < M5_MAX_ID)
    (hpg : 0 <= pg /\ pg <= M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) :
    os_boot_m5_sm_m5_roll_complete_next_gen_typed pv 0 cg pg dm = -1 := by
  unfold os_boot_m5_sm_m5_roll_complete_next_gen_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp

-- 35. Exact rollover step formula: on valid AOSPV2 Stage-1 state, sets bit idx cleanly inside [0 .. 524287]!
theorem roll_step_valid_eq (cg dm idx : Int)
    (hcg : 1 <= cg /\ cg < M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) (hi : 0 <= idx /\ idx <= 18) :
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm idx =
      ((dm.toNat ||| ((1 : Nat) <<< idx.toNat) : Nat) : Int) := by
  unfold os_boot_m5_sm_m5_roll_step_mask_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  have hsh : aFxShlInt 1 idx = (((1 : Nat) <<< idx.toNat : Nat) : Int) := aFxShl1_eq hi.1 hi.2
  have hshlt : (1 : Nat) <<< idx.toNat < 524288 := shift1_lt_524288 idx.toNat (by omega)
  have hsh0 : (0 : Int) <= (((1 : Nat) <<< idx.toNat : Nat) : Int) := Int.natCast_nonneg _
  have hsh1 : (((1 : Nat) <<< idx.toNat : Nat) : Int) < 524288 := Int.ofNat_lt.mpr hshlt
  simp only [show 1 <= cg from hcg.1, show cg < 4503599627370495 from hcg.2,
             show 0 <= dm from hdm.1, show dm <= 524287 from hdm.2,
             show 0 <= idx from hi.1, show idx <= 18 from hi.2, decide_true, Bool.and_true, dite_true]
  rw [hsh, aFxOr_small_eq hdm.1 hdm.2 hsh0 (by omega)]
  simp only [Int.toNat_natCast]
  simp

-- 36. Range preservation: rollover step output always remains within [0 .. 524287].
theorem roll_step_in_range (cg dm idx : Int)
    (hcg : 1 <= cg /\ cg < M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) (hi : 0 <= idx /\ idx <= 18) :
    0 <= os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm idx /\
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm idx <= 524287 := by
  rw [roll_step_valid_eq cg dm idx hcg hdm hi]
  have hshlt : (1 : Nat) <<< idx.toNat < 524288 := shift1_lt_524288 idx.toNat (by omega)
  have horlt : (dm.toNat ||| ((1 : Nat) <<< idx.toNat)) < 524288 := or_lt_524288 dm.toNat _ (by omega) hshlt
  omega

-- 37. Crash-resume idempotence: repeating the same index idx twice produces the EXACT SAME mask!
theorem roll_step_idempotent (cg dm idx : Int)
    (hcg : 1 <= cg /\ cg < M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287) (hi : 0 <= idx /\ idx <= 18) :
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1)
      (os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm idx) idx =
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm idx := by
  have hr := roll_step_in_range cg dm idx hcg hdm hi
  rw [roll_step_valid_eq cg _ idx hcg hr hi, roll_step_valid_eq cg dm idx hcg hdm hi]
  simp only [Int.toNat_natCast]
  congr 1
  rw [Nat.or_assoc, Nat.or_self]

-- 38. Order-independence (commutativity): rolling index i then j equals rolling index j then i!
theorem roll_step_commutative (cg dm i j : Int)
    (hcg : 1 <= cg /\ cg < M5_MAX_ID) (hdm : 0 <= dm /\ dm <= 524287)
    (hi : 0 <= i /\ i <= 18) (hj : 0 <= j /\ j <= 18) :
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1)
      (os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm i) j =
    os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1)
      (os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) dm j) i := by
  have hri := roll_step_in_range cg dm i hcg hdm hi
  have hrj := roll_step_in_range cg dm j hcg hdm hj
  rw [roll_step_valid_eq cg _ j hcg hri hj, roll_step_valid_eq cg dm i hcg hdm hi,
      roll_step_valid_eq cg _ i hcg hrj hi, roll_step_valid_eq cg dm j hcg hdm hj]
  simp only [Int.toNat_natCast]
  congr 1
  rw [Nat.or_assoc, Nat.or_comm ((1 : Nat) <<< i.toNat), <- Nat.or_assoc]

-- 39. Complete rollover refuses ANY incomplete mask (done_mask < 524287)!
theorem roll_complete_refuses_incomplete (cg dm : Int)
    (hcg : 1 <= cg /\ cg < M5_MAX_ID) (hdm : 0 <= dm /\ dm < 524287) :
    os_boot_m5_sm_m5_roll_complete_next_gen_typed 2 1 cg (cg + 1) dm = -1 := by
  unfold os_boot_m5_sm_m5_roll_complete_next_gen_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show dm ≠ 524287 by omega]

-- 40. Complete rollover advances active_gen to EXACTLY cur_gen + 1 iff all 19 indices converged (done_mask == 524287)!
theorem roll_complete_advances_gen (cg : Int) (hcg : 1 <= cg /\ cg < M5_MAX_ID) :
    os_boot_m5_sm_m5_roll_complete_next_gen_typed 2 1 cg (cg + 1) 524287 = cg + 1 := by
  unfold os_boot_m5_sm_m5_roll_complete_next_gen_typed M5_MAX_ID at *
  rw [aFxAddInt_eq (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
  repeat rw [aFxWrap_of_inFix61 (by unfold inFix61; omega)]
  simp [show 1 <= cg from hcg.1, show cg < 4503599627370495 from hcg.2]

-- 41. Full 19-index convergence witness (for ALL valid cur_gen): folding 0..18 yields exact 524287 -> complete advances to cur_gen + 1!
def rollFold (cg : Int) : List Int -> Int -> Int
  | [], m => m
  | idx :: rest, m => rollFold cg rest (os_boot_m5_sm_m5_roll_step_mask_typed 2 1 cg (cg + 1) m idx)

private def rollFoldNat : List Nat -> Nat -> Nat
  | [], m => m
  | idx :: rest, m => rollFoldNat rest (m ||| ((1 : Nat) <<< idx))

private theorem rollFold_eq_nat (cg : Int) (hcg : 1 <= cg /\ cg < M5_MAX_ID) :
    ∀ (xs : List Nat) (m : Nat), m <= 524287 -> (∀ k ∈ xs, k <= 18) ->
      rollFold cg (xs.map (fun (k : Nat) => (k : Int))) (m : Int) = (rollFoldNat xs m : Int)
  | [], m, _, _ => rfl
  | x :: rest, m, hm, hxs => by
      simp only [List.map_cons, rollFold, rollFoldNat]
      have hx : x <= 18 := hxs x (List.mem_cons_self ..)
      have hshlt : (1 : Nat) <<< x < 524288 := shift1_lt_524288 x hx
      have horlt : (m ||| ((1 : Nat) <<< x)) < 524288 := or_lt_524288 m _ (by omega) hshlt
      rw [roll_step_valid_eq cg (m : Int) (x : Int) hcg (by omega) (by omega)]
      simp only [Int.toNat_natCast]
      exact rollFold_eq_nat cg hcg rest (m ||| ((1 : Nat) <<< x)) (by omega)
        (fun k hk => hxs k (List.mem_cons_of_mem x hk))

theorem roll_19_indices_converge_and_complete (cg : Int) (hcg : 1 <= cg /\ cg < M5_MAX_ID) :
    os_boot_m5_sm_m5_roll_complete_next_gen_typed 2 1 cg (cg + 1)
      (rollFold cg [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18] 0) = cg + 1 := by
  have hxs : ∀ k ∈ ([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18] : List Nat), k <= 18 := by
    decide
  have hmap := rollFold_eq_nat cg hcg [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18] 0 (by omega) hxs
  have hnat : rollFoldNat [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18] 0 = 524287 := by decide
  rw [hnat] at hmap
  change os_boot_m5_sm_m5_roll_complete_next_gen_typed 2 1 cg (cg + 1)
    (rollFold cg (([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18] : List Nat).map (fun (k : Nat) => (k : Int))) ((0 : Nat) : Int)) = cg + 1
  rw [hmap]
  exact roll_complete_advances_gen cg hcg

-- 42. Boxed AVal runtime-model agreement with _typed across all 16 extracted M5 roots on positive/negative witnesses!
theorem boxed_agreement_on_witnesses :
    os_boot_m5_sm_m5_agg_begin_ok (AVal.int 0) (AVal.int 1) (AVal.int 0) (AVal.int 2) (AVal.int 5) =
      AVal.int (os_boot_m5_sm_m5_agg_begin_ok_typed 0 1 0 2 5) /\
    os_boot_m5_sm_m5_agg_finish_ok (AVal.int 0) (AVal.int 2) (AVal.int 2) (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_agg_finish_ok_typed 0 2 2 1) /\
    os_boot_m5_sm_m5_agg_persist_next_frozen (AVal.int 0) (AVal.int 2) =
      AVal.int (os_boot_m5_sm_m5_agg_persist_next_frozen_typed 0 2) /\
    os_boot_m5_sm_m5_agg_persist_next_rec (AVal.int 1) (AVal.int 2) =
      AVal.int (os_boot_m5_sm_m5_agg_persist_next_rec_typed 1 2) /\
    os_boot_m5_sm_m5_uf_unlock_admit (AVal.int 0) (AVal.int 1) (AVal.int 0) =
      AVal.int (os_boot_m5_sm_m5_uf_unlock_admit_typed 0 1 0) /\
    os_boot_m5_sm_m5_uf_display_ack_next (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_uf_display_ack_next_typed 4 1 1 1) /\
    os_boot_m5_sm_m5_uf_begin_lock_next (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_uf_begin_lock_next_typed 1) /\
    os_boot_m5_sm_m5_uf_finish_lock_next (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_uf_finish_lock_next_typed 3 1 1 1) /\
    os_boot_m5_sm_m5_uf_aead_class_ok (AVal.int 4) (AVal.int 1) (AVal.int 1) (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_uf_aead_class_ok_typed 4 1 1 1) /\
    os_boot_m5_sm_m5_uf_fails_next (AVal.int 0) (AVal.int 3) (AVal.int 0) =
      AVal.int (os_boot_m5_sm_m5_uf_fails_next_typed 0 3 0) /\
    os_boot_m5_sm_m5_pkg_reserve_next_hwm (AVal.int 1048574) (AVal.int 0) =
      AVal.int (os_boot_m5_sm_m5_pkg_reserve_next_hwm_typed 1048574 0) /\
    os_boot_m5_sm_m5_pkg_rot_admit (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) =
      AVal.int (os_boot_m5_sm_m5_pkg_rot_admit_typed 1 1 1 1 0) /\
    os_boot_m5_sm_m5_pkg_uninstall_next (AVal.int 4) (AVal.int 2) (AVal.int 0) (AVal.int 1) =
      AVal.int (os_boot_m5_sm_m5_pkg_uninstall_next_typed 4 2 0 1) /\
    os_boot_m5_sm_m5_roll_begin_ok (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 0) =
      AVal.int (os_boot_m5_sm_m5_roll_begin_ok_typed 2 1 1 0 0) /\
    os_boot_m5_sm_m5_roll_step_mask (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 0) (AVal.int 13) =
      AVal.int (os_boot_m5_sm_m5_roll_step_mask_typed 2 1 1 2 0 13) /\
    os_boot_m5_sm_m5_roll_complete_next_gen (AVal.int 2) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 524287) =
      AVal.int (os_boot_m5_sm_m5_roll_complete_next_gen_typed 2 1 1 2 524287) := by
  decide

end OsBootM5Safety

-- 100% #print axioms audit over every public theorem (0 sorry, 0 axiom, 0 native_decide)
#print axioms OsBootM5Safety.agg_begin_refuses_frozen
#print axioms OsBootM5Safety.agg_begin_requires_reconciled
#print axioms OsBootM5Safety.agg_begin_exclusive_owner
#print axioms OsBootM5Safety.agg_begin_refuses_ceiling
#print axioms OsBootM5Safety.agg_begin_iff_valid
#print axioms OsBootM5Safety.agg_finish_iff_valid
#print axioms OsBootM5Safety.agg_persist_freeze_sticky
#print axioms OsBootM5Safety.agg_persist_indet_freezes
#print axioms OsBootM5Safety.agg_freeze_trace_irreversible
#print axioms OsBootM5Safety.agg_persist_non_ok_clears_reconciled
#print axioms OsBootM5Safety.uf_unlock_admit_iff
#print axioms OsBootM5Safety.uf_unlock_refuses_active_and_transitional
#print axioms OsBootM5Safety.uf_display_ack_iff_unlocked
#print axioms OsBootM5Safety.uf_display_ack_no_skip
#print axioms OsBootM5Safety.uf_begin_lock_iff
#print axioms OsBootM5Safety.uf_finish_lock_iff
#print axioms OsBootM5Safety.uf_aead_refuses_cross_boot
#print axioms OsBootM5Safety.uf_aead_unlocked_exclusive
#print axioms OsBootM5Safety.uf_aead_afu_refuses_bfu
#print axioms OsBootM5Safety.uf_aead_refuses_device_class
#print axioms OsBootM5Safety.uf_fails_mismatch_increments
#print axioms OsBootM5Safety.uf_fails_exhausted_refused
#print axioms OsBootM5Safety.uf_wrong_trace_exact
#print axioms OsBootM5Safety.pkg_reserve_strictly_monotone
#print axioms OsBootM5Safety.pkg_reserve_independent_of_consent
#print axioms OsBootM5Safety.pkg_reserve_refuses_ceiling
#print axioms OsBootM5Safety.pkg_reserve_trace_never_reuses
#print axioms OsBootM5Safety.pkg_rot_admit_iff
#print axioms OsBootM5Safety.pkg_rot_missing_any_sig_fails
#print axioms OsBootM5Safety.pkg_uninstall_refuses_live_caps
#print axioms OsBootM5Safety.pkg_uninstall_requires_space_purge
#print axioms OsBootM5Safety.pkg_uninstall_retire_iff
#print axioms OsBootM5Safety.pkg_retired_terminal
#print axioms OsBootM5Safety.roll_v1_begin_refused
#print axioms OsBootM5Safety.roll_v1_step_refused
#print axioms OsBootM5Safety.roll_v1_complete_refused
#print axioms OsBootM5Safety.roll_runtime_begin_refused
#print axioms OsBootM5Safety.roll_runtime_step_refused
#print axioms OsBootM5Safety.roll_runtime_complete_refused
#print axioms OsBootM5Safety.roll_step_valid_eq
#print axioms OsBootM5Safety.roll_step_in_range
#print axioms OsBootM5Safety.roll_step_idempotent
#print axioms OsBootM5Safety.roll_step_commutative
#print axioms OsBootM5Safety.roll_complete_refuses_incomplete
#print axioms OsBootM5Safety.roll_complete_advances_gen
#print axioms OsBootM5Safety.roll_19_indices_converge_and_complete
#print axioms OsBootM5Safety.boxed_agreement_on_witnesses
