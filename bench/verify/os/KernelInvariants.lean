/-
  KernelInvariants.lean -- Machine-Checked Proofs for T3 (Capability-Mediated Non-Escalation,
  Partition Integrity & Domain Isolation) and Master Inductive Layer-0 Microkernel Safety
  (Init-only Lean 4)

  Proves (0 sorry, 0 axiom, 0 native_decide, 0 bv_decide):
    - `initOSState_inv`, `os_step_preserves_inv`, `reachableTrace_preserves_inv`,
      `reachable_preserves_inv`:
        The full 9-part Layer-0 microkernel invariant `OSInvariant` (including no-future-epoch
        capabilities, unique 1-to-1 `ChanBoundInv`, frame/page synchronization, page exclusivity,
        W^X, and `pow < 64` bounded rings) holds at boot and is preserved inductively across ALL
        14 capability-mediated `OSStep` kernel transitions.
    - `channel_binding_unique`:
        Under `OSInvariant`, any two valid `.channel c` capabilities share the unique bound `ObjId`.
    - `cap_revoke_obj_global_invalidation` & `retired_oid_never_reallocated`:
        O(1) epoch revocation immediately invalidates EVERY capability to `oid` across ALL domains
        with zero future-epoch resurrection, and retired `ObjId`s can never be reallocated by
        `createObj`, `createChannel`, or `spawnDomain` (preventing retired-`ObjId` ABA).
    - `cross_domain_transfer_preserves_active_caps`, `all_cap_writes_preserve_active_caps`, &
      `partition_integrity_step`:
        Empty-target-slot discipline prevents capability clobbering across all cap-writing steps,
        and under bidirectional `NoCrossBoundaryAuthority s S`, any single step by `actor ∉ S`
        leaves every domain `d ∈ S`'s capability table, liveness/generation, page tables, owned
        frames, and partition-held IPC rings strictly unchanged (outside actors may still allocate
        fresh `objs` or mutate outside rings).
    - Negative capability-gating theorems (`createObj_cannot_forge_channel`,
      `ipcPush_requires_send_right`, `killDomain_requires_domain_kill_cap`,
      `capSend_requires_shared_channel`).
    - T3a (Killed / Faulted Domain Inertness & Non-Tautological Cleanup):
        A dead domain (`dom_live d = false`) cannot step, holds zero active capabilities
        (`cap_active = false`), holds zero mapped PTEs (`ptes d f ≠ .mapped ...`), and owns zero
        frames (`owner f ≠ .owned d`).
    - T3b (Tight Trace-Based Capability Provenance & Global Non-Escalation):
        Every active/valid capability traces back via `HasAuth` strictly along succeeded events
        targeting that exact `ObjId`, with rights permanently bounded by `creator_rights`.
    - T3c (Strict Domain Isolation / Partition Confinement):
        If partition `S` neither creates/spawns `oid` nor receives any `capGrant`/`capSend` of
        `oid` crossing from outside `S`, no domain in `S` can ever hold a valid cap to `oid`.
    - `alienos_master_kernel_safety` & 15-step full-protocol witness `kernel_reachable_witness`.
-/

import AlienOSModel
import CapProofs
import FrameProofs
import IpcProofs
import MovePageProofs

namespace AlienOS

/-! ## Helper Lemmas on Capability Tables & Bitmask Subsets -/

private theorem cap_active_zero : cap_active 0#64 = false := by
  decide

private theorem capTableSet_hit (tbl : CapTable) (d : DomId) (slot : SlotId) (w : CapWord) :
    capTableSet tbl d slot w d slot = w := by
  simp [capTableSet]

private theorem capTableSet_other (tbl : CapTable) {d d' : DomId} {slot slot' : SlotId} (w : CapWord)
    (h : d' ≠ d ∨ slot' ≠ slot) :
    capTableSet tbl d slot w d' slot' = tbl d' slot' := by
  unfold capTableSet
  rcases h with hd | hs
  · have hbeq : (d' == d) = false := beq_false_of_ne hd
    simp [hbeq]
  · have hbeq : (slot' == slot) = false := beq_false_of_ne hs
    simp [hbeq]

private theorem capTableClearDom_hit (tbl : CapTable) (d : DomId) (slot : SlotId) :
    capTableClearDom tbl d d slot = 0#64 := by
  simp [capTableClearDom]

private theorem capTableClearDom_other (tbl : CapTable) {d d' : DomId} (slot : SlotId)
    (hne : d' ≠ d) :
    capTableClearDom tbl d d' slot = tbl d' slot := by
  have hbeq : (d' == d) = false := beq_false_of_ne hne
  simp [capTableClearDom, hbeq]

private theorem cap_check_implies_active {objs : ObjTable} {w : CapWord} {req : Rights}
    (h : cap_check objs w req = true) :
    cap_active w = true := by
  unfold cap_check at h
  simp only [Bool.and_eq_true] at h
  exact h.1.1.1.1

private theorem cap_check_implies_live_obj {objs : ObjTable} {w : CapWord} {req : Rights}
    (h : cap_check objs w req = true) :
    (objs (cap_obj_id w)).retired = false ∧
    (objs (cap_obj_id w)).obj_epoch ≠ 0#31 ∧
    cap_epoch w = (objs (cap_obj_id w)).obj_epoch ∧
    (cap_rights w &&& req) = req := by
  unfold cap_check at h
  simp only [Bool.and_eq_true, Bool.not_eq_true', bne_iff_ne, ne_eq, beq_iff_eq] at h
  exact ⟨h.1.1.1.2, h.1.1.2, h.1.2, h.2⟩

private theorem req_subset_of_and_eq {r req : Rights} (h : (r &&& req) = req) :
    (req &&& ~~~r) = 0#8 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  have h1 := congrArg (fun x : BitVec 8 => x.getLsbD i) h
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero, hi,
    decide_true, Bool.true_and] at h1 ⊢
  cases hr : r.getLsbD i <;> cases hq : req.getLsbD i <;> simp_all

private theorem not_and_pair {α β : Type} {a1 a2 : α} {b1 b2 : β}
    (h : ¬ (a1 = a2 ∧ b1 = b2)) : a1 ≠ a2 ∨ b1 ≠ b2 := by
  by_cases h1 : a1 = a2
  · right; intro h2; exact h ⟨h1, h2⟩
  · left; exact h1

/-! ## Inductive Preservation of `OSInvariant` Across All 14 `OSStep` Transitions -/

theorem initOSState_inv (nFrames : Nat) {ringPow : Nat} (hpow : ringPow < 64)
    (initLive : DomId → Bool) :
    OSInvariant (initOSState nFrames ringPow initLive) := by
  refine ⟨rfl, rfl, ?_, ?_, emptyBitmap_inv nFrames, initPageState_inv nFrames initLive, ?_, ?_, ?_⟩
  · intro _ _ _; exact cap_active_zero
  · intro _ _ h
    exfalso
    dsimp only [initOSState, emptyCapTable] at h
    rw [cap_active_zero] at h
    cases h
  · intro f; simp [initOSState, emptyBitmap, initPageState]
  · intro c; exact emptyRing_inv hpow defaultIpcDesc
  · refine ⟨?_, ?_⟩
    · intro _ _ h; cases h
    · intro _ _ hinit _
      dsimp only [initOSState, emptyObjTable] at hinit
      rcases hinit with hne | hret
      · exact False.elim (hne rfl)
      · cases hret

theorem os_step_preserves_inv {s s' : OSState} {actor : DomId} {act : OSAction}
    (hinv : OSInvariant s) (hstep : OSStep s actor act s') :
    OSInvariant s' := by
  rcases hinv with ⟨hliveEq, htotEq, hdeadCaps, hactInv, hbmInv, hpgInv, hsync, hrings, hchInv⟩
  cases hstep with
  | @createObj oid kind slot rights hlive hkind hfresh _ =>
    subst hkind
    have h1ne0 : (1#31 : Epoch) ≠ 0#31 := by decide
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, ?_⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hlive] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack, cap_epoch_pack,
          beq_self_eq_true, ↓reduceIte]
        exact ⟨rights_subset_refl rights, Or.inl h1ne0, Nat.le_refl _⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        have ⟨h1, h2, h3⟩ := hactInv d sl hact
        have hneOid : cap_obj_id (s.caps d sl) ≠ oid := by
          intro heq
          rw [heq] at h2
          rcases h2 with hne | hret
          · exact hne hfresh.1
          · rw [hfresh.2] at hret; cases hret
        have hbeq : (cap_obj_id (s.caps d sl) == oid) = false := beq_false_of_ne hneOid
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact ⟨h1, h2, h3⟩
    · refine ⟨?_, ?_⟩
      · intro c oid' hb
        have ⟨hk, hinit⟩ := hchInv.1 c oid' hb
        have hne : oid' ≠ oid := by
          intro heq; subst heq
          rcases hinit with hne0 | hret
          · exact hne0 hfresh.1
          · rw [hfresh.2] at hret; cases hret
        have hbeq : (oid' == oid) = false := beq_false_of_ne hne
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact ⟨hk, hinit⟩
      · intro oid' c hinit hk
        by_cases heq : oid' = oid
        · subst heq
          simp only [beq_self_eq_true, ↓reduceIte] at hk
          cases hk
        · have hbeq : (oid' == oid) = false := beq_false_of_ne heq
          simp only [hbeq, Bool.false_eq_true, ↓reduceIte] at hinit hk
          exact hchInv.2 oid' c hinit hk
  | @createChannel chan oid slot rights hlive hunbound hfresh _ =>
    have h1ne0 : (1#31 : Epoch) ≠ 0#31 := by decide
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, ?_⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hlive] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack, cap_epoch_pack,
          beq_self_eq_true, ↓reduceIte]
        exact ⟨rights_subset_refl rights, Or.inl h1ne0, Nat.le_refl _⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        have ⟨h1, h2, h3⟩ := hactInv d sl hact
        have hneOid : cap_obj_id (s.caps d sl) ≠ oid := by
          intro heq
          rw [heq] at h2
          rcases h2 with hne | hret
          · exact hne hfresh.1
          · rw [hfresh.2] at hret; cases hret
        have hbeq : (cap_obj_id (s.caps d sl) == oid) = false := beq_false_of_ne hneOid
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact ⟨h1, h2, h3⟩
    · refine ⟨?_, ?_⟩
      · intro c oid' hb
        dsimp only at hb ⊢
        by_cases hc : c = chan
        · subst hc
          simp only [beq_self_eq_true, ↓reduceIte] at hb
          injection hb with hoidEq
          subst hoidEq
          simp only [beq_self_eq_true, ↓reduceIte]
          exact ⟨trivial, Or.inl h1ne0⟩
        · have hbc : (c == chan) = false := beq_false_of_ne hc
          simp only [hbc, Bool.false_eq_true, ↓reduceIte] at hb
          have ⟨hk, hinit⟩ := hchInv.1 c oid' hb
          have hne : oid' ≠ oid := by
            intro heq; subst heq
            rcases hinit with hne0 | hret
            · exact hne0 hfresh.1
            · rw [hfresh.2] at hret; cases hret
          have hbo : (oid' == oid) = false := beq_false_of_ne hne
          simp only [hbo, Bool.false_eq_true, ↓reduceIte]
          exact ⟨hk, hinit⟩
      · intro oid' c hinit hk
        dsimp only at hinit hk ⊢
        by_cases heq : oid' = oid
        · subst heq
          simp only [beq_self_eq_true, ↓reduceIte] at hk
          injection hk with hcEq
          subst hcEq
          simp
        · have hbo : (oid' == oid) = false := beq_false_of_ne heq
          simp only [hbo, Bool.false_eq_true, ↓reduceIte] at hinit hk
          have hbOld := hchInv.2 oid' c hinit hk
          have hneC : c ≠ chan := by
            intro hc; subst hc; rw [hunbound] at hbOld; cases hbOld
          have hbc : (c == chan) = false := beq_false_of_ne hneC
          simp only [hbc, Bool.false_eq_true, ↓reduceIte]
          exact hbOld
  | @spawnDomain child ctrl_oid ctrl_slot ctrl_rights hlive hunused hfresh _ =>
    have h1ne0 : (1#31 : Epoch) ≠ 0#31 := by decide
    have hpgInv' : PageInv { s.pages with
        dom_live := fun d => if d == child then true else s.pages.dom_live d } := by
      refine ⟨hpgInv.1, ?_, ?_⟩
      · intro d f w x hpte
        have ⟨hl, ho, hwx⟩ := hpgInv.2.1 d f w x hpte
        refine ⟨?_, ho, hwx⟩
        by_cases hc : d == child
        · simp [hc]
        · simp [hc, hl]
      · intro f d hown
        have ⟨hl, hflt, w, x, hpte⟩ := hpgInv.2.2 f d hown
        refine ⟨?_, hflt, w, x, hpte⟩
        by_cases hc : d == child
        · simp [hc]
        · simp [hc, hl]
    refine ⟨?_, htotEq, ?_, ?_, hbmInv, hpgInv', hsync, hrings, ?_⟩
    · funext d
      dsimp only
      rw [hliveEq]
    · intro d sl hd
      dsimp only at hd ⊢
      have hneChild : d ≠ child := by
        intro heq; subst heq; simp at hd
      have hbeqC : (d == child) = false := beq_false_of_ne hneChild
      simp only [hbeqC, Bool.false_eq_true, ↓reduceIte] at hd
      by_cases hhit : d = actor ∧ sl = ctrl_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hlive] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = actor ∧ sl = ctrl_slot
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack, cap_epoch_pack,
          beq_self_eq_true, ↓reduceIte]
        exact ⟨rights_subset_refl ctrl_rights, Or.inl h1ne0, Nat.le_refl _⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        have ⟨h1, h2, h3⟩ := hactInv d sl hact
        have hneOid : cap_obj_id (s.caps d sl) ≠ ctrl_oid := by
          intro heq
          rw [heq] at h2
          rcases h2 with hne | hret
          · exact hne hfresh.1
          · rw [hfresh.2] at hret; cases hret
        have hbeq : (cap_obj_id (s.caps d sl) == ctrl_oid) = false := beq_false_of_ne hneOid
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact ⟨h1, h2, h3⟩
    · refine ⟨?_, ?_⟩
      · intro c oid' hb
        have ⟨hk, hinit⟩ := hchInv.1 c oid' hb
        have hne : oid' ≠ ctrl_oid := by
          intro heq; subst heq
          rcases hinit with hne0 | hret
          · exact hne0 hfresh.1
          · rw [hfresh.2] at hret; cases hret
        have hbeq : (oid' == ctrl_oid) = false := beq_false_of_ne hne
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact ⟨hk, hinit⟩
      · intro oid' c hinit hk
        by_cases heq : oid' = ctrl_oid
        · subst heq
          simp only [beq_self_eq_true, ↓reduceIte] at hk
          cases hk
        · have hbeq : (oid' == ctrl_oid) = false := beq_false_of_ne heq
          simp only [hbeq, Bool.false_eq_true, ↓reduceIte] at hinit hk
          exact hchInv.2 oid' c hinit hk
  | @capDerive src_slot dst_slot mask child hlive _ hder =>
    have hmono := cap_derive_monotonic hder
    have hparChk : cap_check s.objs (s.caps actor src_slot) RIGHT_G = true :=
      (cap_derive_some_iff s.objs (s.caps actor src_slot) mask).mp ⟨child, hder⟩
    have hparAct : cap_active (s.caps actor src_slot) = true := cap_check_implies_active hparChk
    have ⟨hparBound, hparObj, hparEp⟩ := hactInv actor src_slot hparAct
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, hchInv⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = actor ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hlive] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = actor ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.1]
        exact ⟨rights_subset_trans hmono.1 hparBound, hparObj, hparEp⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact hactInv d sl hact
  | @capGrant dst dom_slot src_slot dst_slot mask child hlive hdst _ _ _ hder =>
    have hmono := cap_derive_monotonic hder
    have hparChk : cap_check s.objs (s.caps actor src_slot) RIGHT_G = true :=
      (cap_derive_some_iff s.objs (s.caps actor src_slot) mask).mp ⟨child, hder⟩
    have hparAct : cap_active (s.caps actor src_slot) = true := cap_check_implies_active hparChk
    have ⟨hparBound, hparObj, hparEp⟩ := hactInv actor src_slot hparAct
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, hchInv⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hdst] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.1]
        exact ⟨rights_subset_trans hmono.1 hparBound, hparObj, hparEp⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact hactInv d sl hact
  | @capSend dst chan_slot cap_slot dst_chan_slot dst_slot mask child hlive hdst _ _ _ _ _ hder =>
    have hmono := cap_derive_monotonic hder
    have hparChk : cap_check s.objs (s.caps actor cap_slot) RIGHT_G = true :=
      (cap_derive_some_iff s.objs (s.caps actor cap_slot) mask).mp ⟨child, hder⟩
    have hparAct : cap_active (s.caps actor cap_slot) = true := cap_check_implies_active hparChk
    have ⟨hparBound, hparObj, hparEp⟩ := hactInv actor cap_slot hparAct
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, hchInv⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [hdst] at hd; cases hd
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.1]
        exact ⟨rights_subset_trans hmono.1 hparBound, hparObj, hparEp⟩
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact hactInv d sl hact
  | @capRevokeSlot slot _ =>
    refine ⟨hliveEq, htotEq, ?_, ?_, hbmInv, hpgInv, hsync, hrings, hchInv⟩
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit]
        exact (cap_revoke_slot_preserves_fields _).2.2.2
      · rw [capTableSet_other _ _ (not_and_pair hhit)]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, (cap_revoke_slot_preserves_fields _).2.2.2] at hact
        cases hact
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact hactInv d sl hact
  | @capRevokeObj slot _ hchk =>
    let oid := cap_obj_id (s.caps actor slot)
    have hoidNe0 : (s.objs oid).obj_epoch ≠ 0#31 := (cap_check_implies_live_obj hchk).2.1
    have hkindRev : ∀ oid', (cap_revoke_epoch s.objs oid oid').kind = (s.objs oid').kind := by
      intro oid'
      unfold cap_revoke_epoch
      by_cases heq : oid' == oid
      · simp only [heq, ↓reduceIte]; split <;> rfl
      · simp [heq]
    have hinitRev : ∀ oid',
        ((s.objs oid').obj_epoch ≠ 0#31 ∨ (s.objs oid').retired = true) →
        ((cap_revoke_epoch s.objs oid oid').obj_epoch ≠ 0#31 ∨
         (cap_revoke_epoch s.objs oid oid').retired = true) := by
      intro oid' hinit
      by_cases heq : oid' = oid
      · rw [heq]
        rcases cap_revoke_epoch_monotonic_no_aba s.objs oid with hret | ⟨hadd, _⟩
        · exact Or.inr hret
        · refine Or.inl ?_
          intro hz
          have := congrArg BitVec.toNat hz
          simp at this
          omega
      · have hbeq : (oid' == oid) = false := beq_false_of_ne heq
        unfold cap_revoke_epoch
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
        exact hinit
    refine ⟨hliveEq, htotEq, hdeadCaps, ?_, hbmInv, hpgInv, hsync, hrings, ?_⟩
    intro d sl hact
    dsimp only at hact ⊢
    have ⟨hbound, hobj, hep⟩ := hactInv d sl hact
    by_cases heq : cap_obj_id (s.caps d sl) = oid
    · rw [heq] at hbound hobj hep ⊢
      change (cap_rights (s.caps d sl) &&& ~~~(cap_revoke_epoch s.objs oid oid).creator_rights) = 0#8 ∧
        ((cap_revoke_epoch s.objs oid oid).obj_epoch ≠ 0#31 ∨ (cap_revoke_epoch s.objs oid oid).retired = true) ∧
        (cap_epoch (s.caps d sl)).toNat ≤ (cap_revoke_epoch s.objs oid oid).obj_epoch.toNat
      have hcrEq : (cap_revoke_epoch s.objs oid oid).creator_rights = (s.objs oid).creator_rights := by
        unfold cap_revoke_epoch
        simp only [beq_self_eq_true, ↓reduceIte]
        split <;> rfl
      have hmono := cap_revoke_epoch_monotonic_no_aba s.objs oid
      rw [hcrEq]
      rcases hmono with hret | ⟨hadd, _⟩
      · have hepGe : (s.objs oid).obj_epoch.toNat ≤ (cap_revoke_epoch s.objs oid oid).obj_epoch.toNat := by
          unfold cap_revoke_epoch
          simp only [beq_self_eq_true, ↓reduceIte]
          split
          · exact Nat.le_refl _
          · rename_i hnot
            have hadd2 := cap_revoke_epoch_monotonic_no_aba s.objs oid
            unfold cap_revoke_epoch at hadd2
            simp only [beq_self_eq_true, ↓reduceIte, hnot, Bool.false_eq_true, ↓reduceIte] at hadd2
            rcases hadd2 with hret2 | ⟨hadd3, _⟩
            · exfalso
              have hrf : (s.objs oid).retired = false := by
                cases hr : (s.objs oid).retired
                · rfl
                · exfalso; apply hnot; simp [hr]
              rw [hrf] at hret2; cases hret2
            · dsimp only; omega
        exact ⟨hbound, Or.inr hret, Nat.le_trans hep hepGe⟩
      · refine ⟨hbound, Or.inl ?_, by omega⟩
        intro hzero
        have := congrArg BitVec.toNat hzero
        simp at this
        omega
    · have hbeq : (cap_obj_id (s.caps d sl) == oid) = false := beq_false_of_ne heq
      change (cap_rights (s.caps d sl) &&& ~~~(cap_revoke_epoch s.objs oid (cap_obj_id (s.caps d sl))).creator_rights) = 0#8 ∧
        ((cap_revoke_epoch s.objs oid (cap_obj_id (s.caps d sl))).obj_epoch ≠ 0#31 ∨
         (cap_revoke_epoch s.objs oid (cap_obj_id (s.caps d sl))).retired = true) ∧
        (cap_epoch (s.caps d sl)).toNat ≤ (cap_revoke_epoch s.objs oid (cap_obj_id (s.caps d sl))).obj_epoch.toNat
      unfold cap_revoke_epoch
      simp only [hbeq, Bool.false_eq_true, ↓reduceIte]
      exact ⟨hbound, hobj, hep⟩
    · refine ⟨?_, ?_⟩
      · intro c oid' hb
        have ⟨hk, hinit⟩ := hchInv.1 c oid' hb
        exact ⟨(hkindRev oid').trans hk, hinitRev oid' hinit⟩
      · intro oid' c hinit hk
        have hkOld : (s.objs oid').kind = .channel c := (hkindRev oid').symm.trans hk
        by_cases heq : oid' = oid
        · rw [heq] at hkOld ⊢
          exact hchInv.2 oid c (Or.inl hoidNe0) hkOld
        · have hbeq : (oid' == cap_obj_id (s.caps actor slot)) = false := beq_false_of_ne heq
          dsimp only at hinit
          unfold cap_revoke_epoch at hinit
          simp only [hbeq, Bool.false_eq_true, ↓reduceIte] at hinit
          exact hchInv.2 oid' c hinit hkOld
  | @allocMapPage writable exec fid bm' pg' _ halloc hmap =>
    have ⟨hbmInv', _, _⟩ := frame_alloc_preserves_inv hbmInv halloc
    have ⟨hltFid, _, hallocNew, htotBm, hotherBm⟩ := frame_alloc_fresh halloc
    have ⟨hpgInv', hownNew, _, _, hotherPg⟩ := map_page_preserves_inv hpgInv hmap
    have hpgLive : pg'.dom_live = s.pages.dom_live := by
      unfold map_page at hmap
      split at hmap
      · injection hmap with hs'; subst hs'; rfl
      · cases hmap
    have hpgTot : pg'.total_frames = s.pages.total_frames := by
      unfold map_page at hmap
      split at hmap
      · injection hmap with hs'; subst hs'; rfl
      · cases hmap
    refine ⟨hpgLive.trans hliveEq, hpgTot.trans (htotEq.trans htotBm.symm), hdeadCaps, hactInv, hbmInv', hpgInv', ?_, hrings, hchInv⟩
    intro f
    dsimp only
    by_cases hf : f = fid
    · subst hf
      have hlt' : f < bm'.total_frames := by rw [htotBm]; exact hltFid
      unfold frame_is_allocated at hallocNew
      simp only [hlt', decide_true, Bool.true_and] at hallocNew
      rw [hallocNew, hownNew]
      rfl
    · rw [hotherPg f hf]
      have hbmOther := hotherBm f hf
      by_cases hlt : f < s.frames.total_frames
      · have hlt' : f < bm'.total_frames := by rw [htotBm]; exact hlt
        unfold frame_is_allocated at hbmOther
        simp only [hlt, hlt', decide_true, Bool.true_and] at hbmOther
        rw [hbmOther, hsync f]
      · have hge0 : s.frames.total_frames ≤ f := Nat.le_of_not_lt hlt
        have hge' : bm'.total_frames ≤ f := by rw [htotBm]; exact hge0
        rw [hbmInv'.1 f hge', ← hbmInv.1 f hge0, hsync f]
  | @unmapFreePage fid bm' pg' _ hunmap hfree =>
    have ⟨hbmInv', _, _⟩ := frame_free_preserves_inv hbmInv hfree
    have ⟨hltFid, _, hfreeNew, _, htotBm, hotherBm⟩ := frame_free_post hfree
    have ⟨hpgInv', hownFree, _, _, _, hotherPg⟩ := unmap_page_preserves_inv hpgInv hunmap
    have hpgLive : pg'.dom_live = s.pages.dom_live := by
      unfold unmap_page at hunmap
      split at hunmap
      · injection hunmap with hs'; subst hs'; rfl
      · cases hunmap
    have hpgTot : pg'.total_frames = s.pages.total_frames := by
      unfold unmap_page at hunmap
      split at hunmap
      · injection hunmap with hs'; subst hs'; rfl
      · cases hunmap
    refine ⟨hpgLive.trans hliveEq, hpgTot.trans (htotEq.trans htotBm.symm), hdeadCaps, hactInv, hbmInv', hpgInv', ?_, hrings, hchInv⟩
    intro f
    dsimp only
    by_cases hf : f = fid
    · subst hf
      have hlt' : f < bm'.total_frames := by rw [htotBm]; exact hltFid
      unfold frame_is_allocated at hfreeNew
      simp only [hlt', decide_true, Bool.true_and] at hfreeNew
      rw [hfreeNew, hownFree]
      rfl
    · rw [hotherPg f hf]
      have hbmOther := hotherBm f hf
      by_cases hlt : f < s.frames.total_frames
      · have hlt' : f < bm'.total_frames := by rw [htotBm]; exact hlt
        unfold frame_is_allocated at hbmOther
        simp only [hlt, hlt', decide_true, Bool.true_and] at hbmOther
        rw [hbmOther, hsync f]
      · have hge0 : s.frames.total_frames ≤ f := Nat.le_of_not_lt hlt
        have hge' : bm'.total_frames ≤ f := by rw [htotBm]; exact hge0
        rw [hbmInv'.1 f hge', ← hbmInv.1 f hge0, hsync f]
  | @movePage dst chan_slot dst_chan_slot fid pg' _ _ _ _ _ hmove =>
    have hpgInv' := move_page_preserves_inv hpgInv hmove
    have ⟨_, _, _, _, hownSrc, hpgLive, hpgTot, hownDst, _, _, hother⟩ := move_page_post hmove
    refine ⟨hpgLive.trans hliveEq, hpgTot.trans htotEq, hdeadCaps, hactInv, hbmInv, hpgInv', ?_, hrings, hchInv⟩
    intro f
    dsimp only
    by_cases hf : f = fid
    · subst hf
      rw [hsync f, hownSrc, hownDst]
      simp
    · rw [(hother f hf).1, hsync f]
  | @ipcPush chan_slot chan desc r' _ _ _ _ hpush =>
    have ⟨hrInv', _, _, _⟩ := ipc_push_preserves_inv (hrings chan) hpush
    refine ⟨hliveEq, htotEq, hdeadCaps, hactInv, hbmInv, hpgInv, hsync, ?_, hchInv⟩
    intro c
    dsimp only
    by_cases hc : c == chan
    · simp only [hc, ↓reduceIte]; exact hrInv'
    · simp only [hc, Bool.false_eq_true, ↓reduceIte]; exact hrings c
  | @ipcPop chan_slot chan item r' _ _ _ _ hpop =>
    have ⟨hrInv', _, _, _⟩ := ipc_pop_preserves_inv (hrings chan) hpop
    refine ⟨hliveEq, htotEq, hdeadCaps, hactInv, hbmInv, hpgInv, hsync, ?_, hchInv⟩
    intro c
    dsimp only
    by_cases hc : c == chan
    · simp only [hc, ↓reduceIte]; exact hrInv'
    · simp only [hc, Bool.false_eq_true, ↓reduceIte]; exact hrings c
  | @killDomain target ctrl_slot _ _ _ _ =>
    have hpgInv' := revoke_domain_preserves_inv target hpgInv
    have hbound : ∀ f, s.frames.total_frames ≤ f → s.pages.owner f = .free := by
      intro f hf
      rw [← htotEq] at hf
      exact hpgInv.1 f hf
    have ⟨hbmInv', hbmTot, _, _, hcoh'⟩ :=
      reclaim_domain_frames_spec target hbmInv hsync hbound
    refine ⟨?_, ?_, ?_, ?_, hbmInv', hpgInv', ?_, hrings, hchInv⟩
    · funext d
      simp only [revoke_domain]
      rw [hliveEq]
    · simp only [revoke_domain]
      exact htotEq.trans hbmTot.symm
    · intro d sl hd
      dsimp only at hd ⊢
      by_cases hdt : d = target
      · subst hdt
        rw [capTableClearDom_hit]
        exact cap_active_zero
      · have hbeq : (d == target) = false := beq_false_of_ne hdt
        simp only [hbeq, Bool.false_eq_true, ↓reduceIte] at hd
        rw [capTableClearDom_other _ _ hdt]
        exact hdeadCaps d sl hd
    · intro d sl hact
      dsimp only at hact ⊢
      by_cases hdt : d = target
      · subst hdt
        rw [capTableClearDom_hit, cap_active_zero] at hact
        cases hact
      · rw [capTableClearDom_other _ _ hdt] at hact ⊢
        exact hactInv d sl hact
    · intro f
      simpa [revoke_domain] using hcoh' f

theorem reachableTrace_preserves_inv {s0 s : OSState} {tr : Trace}
    (hinv0 : OSInvariant s0) (hreach : ReachableTrace s0 tr s) :
    OSInvariant s := by
  induction hreach with
  | refl => exact hinv0
  | step _ hstep ih => exact os_step_preserves_inv ih hstep

theorem reachable_preserves_inv {s0 s : OSState}
    (hinv0 : OSInvariant s0) (hreach : Reachable s0 s) :
    OSInvariant s := by
  rcases hreach with ⟨tr, htr⟩
  exact reachableTrace_preserves_inv hinv0 htr

/-! ## Global Epoch Revocation & Retired-`ObjId` Non-Reuse (Zero ABA) -/

theorem cap_revoke_obj_global_invalidation {s s' : OSState} {actor : DomId} {slot : SlotId}
    (hinv : OSInvariant s) (hstep : OSStep s actor (.capRevokeObj slot) s') :
    ∀ d sl req,
      cap_obj_id (s'.caps d sl) = cap_obj_id (s.caps actor slot) →
      dom_cap_valid s' d sl req = false := by
  cases hstep with
  | @capRevokeObj _ _ _ =>
    intro d sl req hoid
    dsimp only at hoid ⊢
    unfold dom_cap_valid
    cases hact : cap_active (s.caps d sl)
    · unfold cap_check; simp [hact]
    · have ⟨_, _, hep⟩ := hinv.2.2.2.1 d sl hact
      rw [hoid] at hep
      have hmono := cap_revoke_epoch_monotonic_no_aba s.objs (cap_obj_id (s.caps actor slot))
      unfold cap_check
      rw [hoid]
      rcases hmono with hret | ⟨hadd, _⟩
      · simp [hret]
      · have hne : cap_epoch (s.caps d sl) ≠
            (cap_revoke_epoch s.objs (cap_obj_id (s.caps actor slot))
              (cap_obj_id (s.caps actor slot))).obj_epoch := by
          intro heq
          have hnat := congrArg BitVec.toNat heq
          omega
        have hbeq : (cap_epoch (s.caps d sl) ==
            (cap_revoke_epoch s.objs (cap_obj_id (s.caps actor slot))
              (cap_obj_id (s.caps actor slot))).obj_epoch) = false := beq_false_of_ne hne
        simp [hbeq]

/-- Unique 1-to-1 channel binding theorem: under `OSInvariant`, any two valid capabilities
    targeting `.channel c` MUST reference the exact same uniquely bound `ObjId` (`chan_bound c`),
    ruling out forged duplicate channel objects. -/
theorem channel_binding_unique {s : OSState} (hinv : OSInvariant s)
    {w1 w2 : CapWord} {req1 req2 : Rights} {c : ChanId}
    (h1 : cap_check s.objs w1 req1 = true)
    (h2 : cap_check s.objs w2 req2 = true)
    (hk1 : (s.objs (cap_obj_id w1)).kind = .channel c)
    (hk2 : (s.objs (cap_obj_id w2)).kind = .channel c) :
    cap_obj_id w1 = cap_obj_id w2 ∧ s.chan_bound c = some (cap_obj_id w1) := by
  have hchInv := hinv.2.2.2.2.2.2.2.2
  have hb1 : s.chan_bound c = some (cap_obj_id w1) :=
    hchInv.2 (cap_obj_id w1) c (Or.inl (cap_check_implies_live_obj h1).2.1) hk1
  have hb2 : s.chan_bound c = some (cap_obj_id w2) :=
    hchInv.2 (cap_obj_id w2) c (Or.inl (cap_check_implies_live_obj h2).2.1) hk2
  rw [hb1] at hb2
  injection hb2 with hEq
  exact ⟨hEq, hb1⟩

/-- Permanent retired-`ObjId` non-reuse: once an object `oid` is retired (`(s.objs oid).retired = true`),
    no `OSStep` (`createObj`, `createChannel`, `spawnDomain`, or `capRevokeObj`) can clear `retired`
    or reallocate `oid`, preventing retired-`ObjId` ABA across arbitrary future traces. -/
theorem retired_oid_never_reallocated {s s' : OSState} {tr : Trace} {oid : ObjId}
    (hret : (s.objs oid).retired = true)
    (hreach : ReachableTrace s tr s') :
    (s'.objs oid).retired = true ∧
    (∀ kind slot rights actor s'', ¬ OSStep s' actor (.createObj oid kind slot rights) s'') ∧
    (∀ chan slot rights actor s'', ¬ OSStep s' actor (.createChannel chan oid slot rights) s'') ∧
    (∀ child slot rights actor s'', ¬ OSStep s' actor (.spawnDomain child oid slot rights) s'') := by
  have hpersist : (s'.objs oid).retired = true := by
    induction hreach with
    | refl => exact hret
    | @step s1 s2 _ actor act _ hstep ih =>
      cases hstep with
      | @createObj oid0 _ _ _ _ _ hfresh _ =>
        dsimp only
        by_cases heq : oid = oid0
        · subst heq; rw [ih] at hfresh; cases hfresh.2
        · have hbeq : (oid == oid0) = false := beq_false_of_ne heq
          simp [hbeq, ih]
      | @createChannel _ oid0 _ _ _ _ hfresh _ =>
        dsimp only
        by_cases heq : oid = oid0
        · subst heq; rw [ih] at hfresh; cases hfresh.2
        · have hbeq : (oid == oid0) = false := beq_false_of_ne heq
          simp [hbeq, ih]
      | @spawnDomain _ oid0 _ _ _ _ hfresh _ =>
        dsimp only
        by_cases heq : oid = oid0
        · subst heq; rw [ih] at hfresh; cases hfresh.2
        · have hbeq : (oid == oid0) = false := beq_false_of_ne heq
          simp [hbeq, ih]
      | @capRevokeObj slot0 _ _ =>
        dsimp only
        by_cases heq : oid = cap_obj_id (s1.caps actor slot0)
        · rw [heq] at ih ⊢
          exact cap_revoke_epoch_retired_absorbing ih
        · unfold cap_revoke_epoch
          have hbeq : (oid == cap_obj_id (s1.caps actor slot0)) = false := beq_false_of_ne heq
          simp [hbeq, ih]
      | _ => exact ih
  refine ⟨hpersist, ?_, ?_, ?_⟩
  · intro _ _ _ _ _ hstep
    cases hstep with
    | createObj _ _ hfresh _ => rw [hpersist] at hfresh; cases hfresh.2
  · intro _ _ _ _ _ hstep
    cases hstep with
    | createChannel _ _ hfresh _ => rw [hpersist] at hfresh; cases hfresh.2
  · intro _ _ _ _ _ hstep
    cases hstep with
    | spawnDomain _ _ hfresh _ => rw [hpersist] at hfresh; cases hfresh.2

/-! ## Non-Clobbering, Negative Capability Gating & Real Partition Integrity -/

/-- Cross-domain capability transfers (`capGrant`, `capSend`) require an empty target slot
    (`cap_active = false`), so they NEVER overwrite or clobber any active capability of `dst`. -/
theorem cross_domain_transfer_preserves_active_caps {s s' : OSState} {actor dst : DomId}
    {act : OSAction}
    (hstep : OSStep s actor act s')
    (htransfer : (∃ ds ss dsts m, act = .capGrant ds ss dsts dst m) ∨
                 (∃ cs caps dcs dsts m, act = .capSend cs caps dcs dsts dst m))
    {slot : SlotId} (hact : cap_active (s.caps dst slot) = true) :
    s'.caps dst slot = s.caps dst slot := by
  cases hstep with
  | @capGrant dst0 _ _ dst_slot _ _ _ _ _ _ hempty _ =>
    rcases htransfer with ⟨_, _, _, _, heq⟩ | ⟨_, _, _, _, _, heq⟩
    · injection heq with _ _ _ hdstEq _
      subst hdstEq
      have hne : slot ≠ dst_slot := by
        intro h; subst h; rw [hempty] at hact; cases hact
      exact capTableSet_other s.caps _ (Or.inr hne)
    · cases heq
  | @capSend dst0 _ _ _ dst_slot _ _ _ _ _ _ _ _ hempty _ =>
    rcases htransfer with ⟨_, _, _, _, heq⟩ | ⟨_, _, _, _, _, heq⟩
    · cases heq
    · injection heq with _ _ _ _ hdstEq _
      subst hdstEq
      have hne : slot ≠ dst_slot := by
        intro h; subst h; rw [hempty] at hact; cases hact
      exact capTableSet_other s.caps _ (Or.inr hne)
  | _ =>
    rcases htransfer with ⟨_, _, _, _, heq⟩ | ⟨_, _, _, _, _, heq⟩ <;> cases heq

/-- Negative gating: `createObj` cannot forge a `.channel` object (channels are bound solely by
    `createChannel` with unique `chan_bound` registration). -/
theorem createObj_cannot_forge_channel {s s' : OSState} {actor : DomId}
    {oid : ObjId} {c : ChanId} {slot : SlotId} {rights : Rights} :
    ¬ OSStep s actor (.createObj oid (.channel c) slot rights) s' := by
  intro hstep
  cases hstep with
  | createObj _ hkind _ _ => cases hkind

/-- Negative gating: `ipcPush` fails whenever the actor's slot lacks valid `RIGHT_S`. -/
theorem ipcPush_requires_send_right {s s' : OSState} {actor : DomId}
    {chan_slot : SlotId} {chan : ChanId} {desc : IpcDesc}
    (hnoSend : cap_check s.objs (s.caps actor chan_slot) RIGHT_S = false) :
    ¬ OSStep s actor (.ipcPush chan_slot chan desc) s' := by
  intro hstep
  cases hstep with
  | ipcPush _ hsend _ _ _ => rw [hnoSend] at hsend; cases hsend

/-- Negative gating: `killDomain` fails unless the actor holds a valid `RIGHT_K` capability
    whose object kind is specifically `.domain target`. -/
theorem killDomain_requires_domain_kill_cap {s s' : OSState} {actor target : DomId}
    {ctrl_slot : SlotId}
    (hnoCap : cap_check s.objs (s.caps actor ctrl_slot) RIGHT_K = false ∨
              (s.objs (cap_obj_id (s.caps actor ctrl_slot))).kind ≠ .domain target) :
    ¬ OSStep s actor (.killDomain ctrl_slot target) s' := by
  intro hstep
  cases hstep with
  | killDomain _ _ hchk hkind =>
    rcases hnoCap with hchkF | hkindNe
    · rw [hchkF] at hchk; cases hchk
    · exact hkindNe hkind

/-- Negative gating: `capSend` fails unless sender and receiver hold matching endpoints on the
    exact same `.channel` object. -/
theorem capSend_requires_shared_channel {s s' : OSState} {actor dst : DomId}
    {chan_slot cap_slot dst_chan_slot dst_slot : SlotId} {mask : Rights}
    (hnoShared : cap_obj_id (s.caps actor chan_slot) ≠ cap_obj_id (s.caps dst dst_chan_slot) ∨
                 ∀ c, (s.objs (cap_obj_id (s.caps actor chan_slot))).kind ≠ .channel c) :
    ¬ OSStep s actor (.capSend chan_slot cap_slot dst_chan_slot dst_slot dst mask) s' := by
  intro hstep
  cases hstep with
  | capSend _ _ _ _ hchan hkind _ _ =>
    rcases hnoShared with hne | hnoC
    · exact hne hchan
    · rcases hkind with ⟨c, hc⟩
      exact hnoC c hc

/-- Single-Step Real Partition Integrity Theorem: if domain partition `S` satisfies bidirectional
    `NoCrossBoundaryAuthority s S`, then NO step taken by any actor `actor ∉ S` can modify ANY
    domain `d ∈ S`'s capability table, liveness, generation counter, page table entries, owned
    physical frames, OR any IPC ring `c` to which a live `d ∈ S` holds a valid `.channel c` cap.
    (Scope note: this is a single-step integrity guarantee; an outside actor may still allocate
    fresh objects in `objs`, bind unbound outside channels, or mutate outside rings.) -/
theorem partition_integrity_step {s s' : OSState} {actor : DomId} {act : OSAction}
    {S : DomId → Prop}
    (hinv : OSInvariant s)
    (hstep : OSStep s actor act s')
    (hnot : ¬ S actor)
    (hiso : NoCrossBoundaryAuthority s S) :
    (∀ d slot, S d → s'.caps d slot = s.caps d slot) ∧
    (∀ d, S d → s'.dom_live d = s.dom_live d ∧ s'.dom_gen d = s.dom_gen d) ∧
    (∀ d f, S d → s'.pages.ptes d f = s.pages.ptes d f) ∧
    (∀ d f, S d → (s'.pages.owner f = .owned d ↔ s.pages.owner f = .owned d)) ∧
    (∀ d sd c req, S d → s.dom_live d = true →
      cap_check s.objs (s.caps d sd) req = true →
      (s.objs (cap_obj_id (s.caps d sd))).kind = .channel c →
      s'.rings c = s.rings c) := by
  rcases hiso with ⟨hgenNZ, hnoDomCap, hnoChan⟩
  cases hstep with
  | createObj _ _ _ _ =>
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnot (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | createChannel _ _ _ _ =>
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnot (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | @spawnDomain child _ _ _ _ hunused _ _ =>
    have hnotChild : ¬ S child := fun hc => hgenNZ child hc hunused.2
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnot (h ▸ hd)),
            ?_, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
    intro d hd
    have hne : d ≠ child := fun h => hnotChild (h ▸ hd)
    have hbeq : (d == child) = false := beq_false_of_ne hne
    simp [hbeq]
  | capDerive _ _ _ =>
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnot (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | @capGrant dst dom_slot _ _ _ _ hlive _ hdom hdom_kind _ _ =>
    have hnotDst : ¬ S dst := fun hdst => hnoDomCap actor dom_slot dst RIGHT_G hnot hdst hlive hdom hdom_kind
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnotDst (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | @capSend dst chan_slot _ dst_chan_slot _ _ _ hlive hdst hsend hrecv hchan hchan_kind _ _ =>
    rcases hchan_kind with ⟨c, hc⟩
    have hdstKind : (s.objs (cap_obj_id (s.caps dst dst_chan_slot))).kind = .channel c := by
      rw [← hchan]; exact hc
    have hnotDst : ¬ S dst := fun hd =>
      hnoChan actor chan_slot dst dst_chan_slot c RIGHT_S RIGHT_V hnot hd hlive hdst hsend hrecv hc hdstKind
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnotDst (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | capRevokeSlot _ =>
    refine ⟨fun d slot hd => capTableSet_other _ _ (Or.inl fun h => hnot (h ▸ hd)),
            fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
            fun _ _ _ _ _ _ _ _ => rfl⟩
  | capRevokeObj _ _ =>
    exact ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl,
           fun _ _ _ _ _ _ _ _ => rfl⟩
  | @allocMapPage writable exec fid bm' pg' _ _ hmap =>
    unfold map_page at hmap
    split at hmap
    · rename_i hcond
      injection hmap with hpg'
      subst hpg'
      simp only [Bool.and_eq_true, beq_iff_eq] at hcond
      have hownFree : s.pages.owner fid = .free := hcond.1.2
      refine ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, ?_, ?_, fun _ _ _ _ _ _ _ _ => rfl⟩
      · intro d f hd
        have hne : d ≠ actor := fun h => hnot (h ▸ hd)
        have hbeq : (d == actor) = false := beq_false_of_ne hne
        simp [hbeq]
      · intro d f hd
        have hne : d ≠ actor := fun h => hnot (h ▸ hd)
        dsimp only
        by_cases hff : f == fid
        · have hfeq : f = fid := eq_of_beq hff
          subst hfeq
          simp only [hff, ↓reduceIte, hownFree]
          constructor
          · intro h; injection h with heq; exact False.elim (hne heq.symm)
          · intro h; cases h
        · simp [hff]
    · cases hmap
  | @unmapFreePage fid bm' pg' _ hunmap _ =>
    unfold unmap_page at hunmap
    split at hunmap
    · rename_i hcond
      injection hunmap with hpg'
      subst hpg'
      simp only [Bool.and_eq_true, beq_iff_eq] at hcond
      have hownAct : s.pages.owner fid = .owned actor := hcond.2
      refine ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, ?_, ?_, fun _ _ _ _ _ _ _ _ => rfl⟩
      · intro d f hd
        have hne : d ≠ actor := fun h => hnot (h ▸ hd)
        have hbeq : (d == actor) = false := beq_false_of_ne hne
        simp [hbeq]
      · intro d f hd
        have hne : d ≠ actor := fun h => hnot (h ▸ hd)
        dsimp only
        by_cases hff : f == fid
        · have hfeq : f = fid := eq_of_beq hff
          subst hfeq
          simp only [hff, ↓reduceIte, hownAct]
          constructor
          · intro h; cases h
          · intro h; injection h with heq; exact False.elim (hne heq.symm)
        · simp [hff]
    · cases hunmap
  | @movePage dst chan_slot dst_chan_slot fid pg' hlive hsend hrecv hchan hchan_kind hmove =>
    have ⟨_, _, hliveDstPg, _, hownAct, _, _, hownDst, _, _, _⟩ := move_page_post hmove
    have hliveDst : s.dom_live dst = true := by rw [← hinv.1]; exact hliveDstPg
    rcases hchan_kind with ⟨c, hc⟩
    have hdstKind : (s.objs (cap_obj_id (s.caps dst dst_chan_slot))).kind = .channel c := by
      rw [← hchan]; exact hc
    have hnotDst : ¬ S dst := fun hd =>
      hnoChan actor chan_slot dst dst_chan_slot c RIGHT_S RIGHT_V hnot hd hlive hliveDst hsend hrecv hc hdstKind
    unfold move_page at hmove
    split at hmove
    · cases hpte : s.pages.ptes actor fid with
      | unmapped => rw [hpte] at hmove; cases hmove
      | moved => rw [hpte] at hmove; cases hmove
      | mapped w x =>
        rw [hpte] at hmove
        injection hmove with hpg'
        subst hpg'
        refine ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, ?_, ?_, fun _ _ _ _ _ _ _ _ => rfl⟩
        · intro d f hd
          have hneA : d ≠ actor := fun h => hnot (h ▸ hd)
          have hneD : d ≠ dst := fun h => hnotDst (h ▸ hd)
          have hbA : (d == actor) = false := beq_false_of_ne hneA
          have hbD : (d == dst) = false := beq_false_of_ne hneD
          dsimp only
          by_cases hff : f == fid
          · simp [hff, hbA, hbD]
          · simp [hff]
        · intro d f hd
          have hneA : d ≠ actor := fun h => hnot (h ▸ hd)
          have hneD : d ≠ dst := fun h => hnotDst (h ▸ hd)
          dsimp only
          by_cases hff : f == fid
          · have hfeq : f = fid := eq_of_beq hff
            subst hfeq
            simp only [hff, ↓reduceIte, hownAct]
            constructor
            · intro h; injection h with heq; exact False.elim (hneD heq.symm)
            · intro h; injection h with heq; exact False.elim (hneA heq.symm)
          · simp [hff]
    · cases hmove
  | @ipcPush chan_slot chan _ _ hlive hsend _ hchan_kind _ =>
    refine ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl, ?_⟩
    intro d sd c req hd hdlive hdchk hdkind
    have hneC : c ≠ chan := by
      intro heq; subst heq
      exact hnoChan actor chan_slot d sd c RIGHT_S req hnot hd hlive hdlive hsend hdchk hchan_kind hdkind
    have hbeq : (c == chan) = false := beq_false_of_ne hneC
    simp [hbeq]
  | @ipcPop chan_slot chan _ _ hlive hrecv _ hchan_kind _ =>
    refine ⟨fun _ _ _ => rfl, fun _ _ => ⟨rfl, rfl⟩, fun _ _ _ => rfl, fun _ _ _ => Iff.rfl, ?_⟩
    intro d sd c req hd hdlive hdchk hdkind
    have hneC : c ≠ chan := by
      intro heq; subst heq
      exact hnoChan actor chan_slot d sd c RIGHT_V req hnot hd hlive hdlive hrecv hdchk hchan_kind hdkind
    have hbeq : (c == chan) = false := beq_false_of_ne hneC
    simp [hbeq]
  | @killDomain target ctrl_slot hlive _ hchk hdom_kind =>
    have hnotTgt : ¬ S target := fun ht => hnoDomCap actor ctrl_slot target RIGHT_K hnot ht hlive hchk hdom_kind
    refine ⟨?_, ?_, ?_, ?_, fun _ _ _ _ _ _ _ _ => rfl⟩
    · intro d slot hd
      have hne : d ≠ target := fun h => hnotTgt (h ▸ hd)
      exact capTableClearDom_other s.caps slot hne
    · intro d hd
      have hne : d ≠ target := fun h => hnotTgt (h ▸ hd)
      have hbeq : (d == target) = false := beq_false_of_ne hne
      simp [hbeq]
    · intro d f hd
      have hne : d ≠ target := fun h => hnotTgt (h ▸ hd)
      simp [revoke_domain, hne]
    · intro d f hd
      have hne : d ≠ target := fun h => hnotTgt (h ▸ hd)
      dsimp only [revoke_domain]
      by_cases hown : s.pages.owner f = .owned target
      · simp only [hown, beq_self_eq_true, ↓reduceIte]
        constructor
        · intro h; cases h
        · intro h; injection h with hdt; exact False.elim (hne hdt.symm)
      · have hbeq : (s.pages.owner f == .owned target) = false := beq_false_of_ne hown
        simp [hbeq]

/-! ## T3a: Killed / Faulted Domain Inertness & Non-Tautological Cleanup -/

theorem dead_domain_cannot_step {s s' : OSState} {d : DomId} {act : OSAction}
    (hdead : s.dom_live d = false) :
    ¬ OSStep s d act s' := by
  intro hstep
  cases hstep <;> simp_all

theorem dead_domain_no_valid_caps {s : OSState} {d : DomId}
    (hdead : s.dom_live d = false) (slot : SlotId) (req : Rights) :
    dom_cap_valid s d slot req = false := by
  simp [dom_cap_valid, hdead]

theorem dead_domain_all_caps_inactive {s : OSState} {d : DomId}
    (hinv : OSInvariant s) (hdead : s.dom_live d = false) (slot : SlotId) (req : Rights) :
    cap_active (s.caps d slot) = false ∧ cap_check s.objs (s.caps d slot) req = false := by
  have hact := hinv.2.2.1 d slot hdead
  refine ⟨hact, ?_⟩
  unfold cap_check
  simp [hact]

theorem dead_domain_no_pages {s : OSState} {d : DomId}
    (hinv : OSInvariant s) (hdead : s.dom_live d = false) (p : FrameId) :
    domain_can_access s.pages d p = false ∧
    domain_can_write s.pages d p = false ∧
    (∀ w x, s.pages.ptes d p ≠ .mapped w x) ∧
    (s.pages.owner p ≠ .owned d) ∧
    (∀ is_write, access_page s.pages d p is_write = .errFaulted) := by
  have hpgDead : s.pages.dom_live d = false := by rw [hinv.1]; exact hdead
  have hpgInv := hinv.2.2.2.2.2.1
  have ⟨h1, h2, h3⟩ := page_dead_domain_no_access hpgDead (p := p)
  refine ⟨h1, h2, ?_, ?_, h3⟩
  · intro w x hpte
    have ⟨hl, _, _⟩ := hpgInv.2.1 d p w x hpte
    rw [hpgDead] at hl; cases hl
  · intro hown
    have ⟨hl, _, _⟩ := hpgInv.2.2 p d hown
    rw [hpgDead] at hl; cases hl

theorem kill_domain_inert_and_isolated {s s' : OSState} {actor target : DomId}
    {ctrl_slot : SlotId}
    (hinv : OSInvariant s) (hstep : OSStep s actor (.killDomain ctrl_slot target) s') :
    s'.dom_live target = false ∧
    s'.dom_gen target = s.dom_gen target + 1 ∧
    (∀ slot, cap_active (s'.caps target slot) = false) ∧
    (∀ p w x, s'.pages.ptes target p ≠ .mapped w x) ∧
    (∀ p, s'.pages.owner p ≠ .owned target) ∧
    (∀ act s'', ¬ OSStep s' target act s'') := by
  have hinv' := os_step_preserves_inv hinv hstep
  cases hstep with
  | @killDomain _ _ _ _ _ _ =>
    have hdead : ({ s with
          dom_live := fun d => if d == target then false else s.dom_live d
          dom_gen  := fun d => if d == target then s.dom_gen d + 1 else s.dom_gen d
          caps     := capTableClearDom s.caps target
          frames   := reclaim_domain_frames s.frames s.pages.owner target
          pages    := revoke_domain s.pages target } : OSState).dom_live target = false := by
      simp
    refine ⟨hdead, by simp,
            fun slot => (dead_domain_all_caps_inactive hinv' hdead slot 0#8).1,
            fun p w x => (dead_domain_no_pages hinv' hdead p).2.2.1 w x,
            fun p => (dead_domain_no_pages hinv' hdead p).2.2.2.1,
            fun act s'' => dead_domain_cannot_step hdead⟩

/-! ## T3b: Tight Trace-Based Capability Provenance & Global Non-Escalation -/

theorem reachableTrace_active_cap_provenance {nFrames ringPow : Nat} {initLive : DomId → Bool}
    {tr : Trace} {s : OSState}
    (hreach : ReachableTrace (initOSState nFrames ringPow initLive) tr s) :
    ∀ d slot, cap_active (s.caps d slot) = true →
      HasAuth (cap_obj_id (s.caps d slot)) tr d (cap_rights (s.caps d slot)) := by
  induction hreach with
  | refl =>
    intro d slot hact
    dsimp only [initOSState, emptyCapTable] at hact
    rw [cap_active_zero] at hact
    cases hact
  | @step s1 s2 tr' actor act hreach1 hstep ih =>
    cases hstep with
    | @createObj oid kind slot0 rights _ _ _ _ =>
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot0
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack]
        exact HasAuth.create
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @createChannel chan oid slot0 rights _ _ _ _ =>
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot0
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack]
        exact HasAuth.createChan
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @spawnDomain child ctrl_oid ctrl_slot ctrl_rights _ _ _ _ =>
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = actor ∧ sl = ctrl_slot
      · rcases hhit with ⟨rfl, rfl⟩
        simp only [capTableSet_hit, cap_obj_id_pack, cap_rights_pack]
        exact HasAuth.spawn
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @capDerive src_slot dst_slot mask child _ _ hder =>
      have hmono := cap_derive_monotonic hder
      have hparChk : cap_check s1.objs (s1.caps actor src_slot) RIGHT_G = true :=
        (cap_derive_some_iff s1.objs (s1.caps actor src_slot) mask).mp ⟨child, hder⟩
      have hparAct : cap_active (s1.caps actor src_slot) = true := cap_check_implies_active hparChk
      have hparGrant : (cap_rights (s1.caps actor src_slot) &&& RIGHT_G) = RIGHT_G :=
        (cap_check_implies_live_obj hparChk).2.2.2
      have hparAuth := ih actor src_slot hparAct
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = actor ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.2.2]
        exact HasAuth.derive hparAuth hparGrant
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @capGrant dst dom_slot src_slot dst_slot mask child _ _ _ _ _ hder =>
      have hmono := cap_derive_monotonic hder
      have hparChk : cap_check s1.objs (s1.caps actor src_slot) RIGHT_G = true :=
        (cap_derive_some_iff s1.objs (s1.caps actor src_slot) mask).mp ⟨child, hder⟩
      have hparAct : cap_active (s1.caps actor src_slot) = true := cap_check_implies_active hparChk
      have hparGrant : (cap_rights (s1.caps actor src_slot) &&& RIGHT_G) = RIGHT_G :=
        (cap_check_implies_live_obj hparChk).2.2.2
      have hparAuth := ih actor src_slot hparAct
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.2.2]
        exact HasAuth.grant hparAuth hparGrant
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @capSend dst chan_slot cap_slot dst_chan_slot dst_slot mask child _ _ _ _ _ _ _ hder =>
      have hmono := cap_derive_monotonic hder
      have hparChk : cap_check s1.objs (s1.caps actor cap_slot) RIGHT_G = true :=
        (cap_derive_some_iff s1.objs (s1.caps actor cap_slot) mask).mp ⟨child, hder⟩
      have hparAct : cap_active (s1.caps actor cap_slot) = true := cap_check_implies_active hparChk
      have hparGrant : (cap_rights (s1.caps actor cap_slot) &&& RIGHT_G) = RIGHT_G :=
        (cap_check_implies_live_obj hparChk).2.2.2
      have hparAuth := ih actor cap_slot hparAct
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = dst ∧ sl = dst_slot
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, hmono.2.1, hmono.2.2.2.2]
        exact HasAuth.send hparAuth hparGrant
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | @capRevokeSlot slot0 _ =>
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hhit : d = actor ∧ sl = slot0
      · rcases hhit with ⟨rfl, rfl⟩
        rw [capTableSet_hit, (cap_revoke_slot_preserves_fields _).2.2.2] at hact
        cases hact
      · rw [capTableSet_other _ _ (not_and_pair hhit)] at hact ⊢
        exact HasAuth.lift (ih d sl hact)
    | capRevokeObj _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | allocMapPage _ _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | unmapFreePage _ _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | movePage _ _ _ _ _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | ipcPush _ _ _ _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | ipcPop _ _ _ _ _ =>
      intro d sl hact
      exact HasAuth.lift (ih d sl hact)
    | @killDomain target _ _ _ _ _ =>
      intro d sl hact
      dsimp only [stepEvent] at hact ⊢
      by_cases hdt : d = target
      · subst hdt
        rw [capTableClearDom_hit, cap_active_zero] at hact
        cases hact
      · rw [capTableClearDom_other _ _ hdt] at hact ⊢
        exact HasAuth.lift (ih d sl hact)

theorem reachableTrace_cap_provenance {nFrames ringPow : Nat} {initLive : DomId → Bool}
    {tr : Trace} {s : OSState}
    (hreach : ReachableTrace (initOSState nFrames ringPow initLive) tr s)
    {d : DomId} {slot : SlotId} {req : Rights}
    (hval : dom_cap_valid s d slot req = true) :
    HasAuth (cap_obj_id (s.caps d slot)) tr d (cap_rights (s.caps d slot)) ∧
    HasAuth (cap_obj_id (s.caps d slot)) tr d req := by
  unfold dom_cap_valid at hval
  simp only [Bool.and_eq_true] at hval
  have hact := cap_check_implies_active hval.2
  have hreqEq := (cap_check_implies_live_obj hval.2).2.2.2
  have hauth := reachableTrace_active_cap_provenance hreach d slot hact
  exact ⟨hauth, HasAuth.weaken hauth (req_subset_of_and_eq hreqEq)⟩

theorem reachable_global_non_escalation {nFrames ringPow : Nat} (hpow : ringPow < 64)
    {initLive : DomId → Bool} {s : OSState}
    (hreach : Reachable (initOSState nFrames ringPow initLive) s)
    {d : DomId} {slot : SlotId} {req : Rights}
    (hval : dom_cap_valid s d slot req = true) :
    let oid := cap_obj_id (s.caps d slot)
    ((cap_rights (s.caps d slot) &&& ~~~(s.objs oid).creator_rights) = 0#8) ∧
    ((req &&& ~~~(s.objs oid).creator_rights) = 0#8) := by
  have hinv := reachable_preserves_inv (initOSState_inv nFrames hpow initLive) hreach
  unfold dom_cap_valid at hval
  simp only [Bool.and_eq_true] at hval
  have hact := cap_check_implies_active hval.2
  have hreqEq := (cap_check_implies_live_obj hval.2).2.2.2
  have hbound := (hinv.2.2.2.1 d slot hact).1
  exact ⟨hbound, rights_subset_trans (req_subset_of_and_eq hreqEq) hbound⟩

/-! ## T3c: Strict Domain Isolation (Object-Exact Partition Confinement Theorem) -/

/-- No event in `tr` creates (`createObj`, `createChannel`) or spawns (`spawnDomain`) `oid`
    inside domain partition `S`. -/
def NoCreateIn (oid : ObjId) (S : DomId → Prop) (tr : Trace) : Prop :=
  (∀ d kind slot r0, TraceEvent.createObj d oid kind slot r0 ∈ tr → ¬ S d) ∧
  (∀ d chan slot r0, TraceEvent.createChannel d chan oid slot r0 ∈ tr → ¬ S d) ∧
  (∀ d child slot r0, TraceEvent.spawnDomain d child oid slot r0 ∈ tr → ¬ S d)

/-- No capability transfer event targeting `oid` in `tr` crosses from outside `S` into `S`. -/
def NoCrossTransferInto (oid : ObjId) (S : DomId → Prop) (tr : Trace) : Prop :=
  (∀ src dst doms ss ds m, TraceEvent.capGrant src dst oid doms ss ds m ∈ tr → ¬ S src → ¬ S dst) ∧
  (∀ src dst ch cs caps dcs ds m,
    TraceEvent.capSend src dst ch oid cs caps dcs ds m ∈ tr → ¬ S src → ¬ S dst)

private theorem noCreateIn_prefix {oid : ObjId} {S : DomId → Prop} {tr : Trace} {ev : TraceEvent}
    (h : NoCreateIn oid S (tr ++ [ev])) : NoCreateIn oid S tr :=
  ⟨fun d k sl r0 hmem => h.1 d k sl r0 (List.mem_append_left [ev] hmem),
   fun d c sl r0 hmem => h.2.1 d c sl r0 (List.mem_append_left [ev] hmem),
   fun d c sl r0 hmem => h.2.2 d c sl r0 (List.mem_append_left [ev] hmem)⟩

private theorem noCross_prefix {oid : ObjId} {S : DomId → Prop} {tr : Trace} {ev : TraceEvent}
    (h : NoCrossTransferInto oid S (tr ++ [ev])) : NoCrossTransferInto oid S tr :=
  ⟨fun src dst doms ss ds m hmem => h.1 src dst doms ss ds m (List.mem_append_left [ev] hmem),
   fun src dst ch cs caps dcs ds m hmem =>
     h.2 src dst ch cs caps dcs ds m (List.mem_append_left [ev] hmem)⟩

theorem hasAuth_confined {oid : ObjId} {S : DomId → Prop} {tr : Trace} {d : DomId} {r : Rights}
    (hauth : HasAuth oid tr d r)
    (hnc : NoCreateIn oid S tr)
    (hnt : NoCrossTransferInto oid S tr) :
    ¬ S d := by
  induction hauth with
  | @create tr' d' kind' slot' r0 =>
    exact hnc.1 d' kind' slot' r0 (List.mem_append_right tr' (List.mem_singleton_self _))
  | @createChan tr' d' chan' slot' r0 =>
    exact hnc.2.1 d' chan' slot' r0 (List.mem_append_right tr' (List.mem_singleton_self _))
  | @spawn tr' d' child' slot' r0 =>
    exact hnc.2.2 d' child' slot' r0 (List.mem_append_right tr' (List.mem_singleton_self _))
  | derive _ _ ih =>
    exact ih (noCreateIn_prefix hnc) (noCross_prefix hnt)
  | @grant tr' src dst doms ss ds r_src mask _ _ ih =>
    have hsrcNot : ¬ S src := ih (noCreateIn_prefix hnc) (noCross_prefix hnt)
    exact hnt.1 src dst doms ss ds mask (List.mem_append_right tr' (List.mem_singleton_self _)) hsrcNot
  | @send tr' src dst ch cs caps dcs ds r_src mask _ _ ih =>
    have hsrcNot : ¬ S src := ih (noCreateIn_prefix hnc) (noCross_prefix hnt)
    exact hnt.2 src dst ch cs caps dcs ds mask (List.mem_append_right tr' (List.mem_singleton_self _)) hsrcNot
  | weaken _ _ ih =>
    exact ih hnc hnt
  | lift _ ih =>
    exact ih (noCreateIn_prefix hnc) (noCross_prefix hnt)

/-- Strict Domain Isolation Theorem: if partition `S` neither creates/spawns `oid` nor receives
    any `capGrant`/`capSend` of `oid` crossing from outside `S`, NO sequence of kernel
    transitions can grant ANY domain in `S` a valid capability targeting `oid`. -/
theorem domain_isolation_confinement {nFrames ringPow : Nat} {initLive : DomId → Bool}
    {tr : Trace} {s : OSState} {oid : ObjId} {S : DomId → Prop}
    (hreach : ReachableTrace (initOSState nFrames ringPow initLive) tr s)
    (hnc : NoCreateIn oid S tr)
    (hnt : NoCrossTransferInto oid S tr)
    {d : DomId} (hd : S d) (slot : SlotId) (req : Rights)
    (htgt : cap_obj_id (s.caps d slot) = oid) :
    dom_cap_valid s d slot req = false := by
  cases hv : dom_cap_valid s d slot req
  · rfl
  · exfalso
    have ⟨hauth, _⟩ := reachableTrace_cap_provenance hreach hv
    rw [htgt] at hauth
    exact hasAuth_confined hauth hnc hnt hd

/-! ## Master Unified AlienOS Layer-0 Microkernel Safety Theorem (T1..T7) -/

/-- Unified end-to-end safety theorem combining capability provenance & non-escalation (T1/T2/T3),
    non-tautological dead-domain cleanup & inertness (T3), zero-copy page ownership exclusivity &
    W^X (T4), physical frame allocator conservation (T5), and bounded `pow < 64` SPSC IPC ring
    FIFO length (T6) across ALL reachable states from boot. -/
theorem alienos_master_kernel_safety {nFrames ringPow : Nat} (hpow : ringPow < 64)
    {initLive : DomId → Bool} {tr : Trace} {s : OSState}
    (hreach : ReachableTrace (initOSState nFrames ringPow initLive) tr s) :
    OSInvariant s ∧
    (allocated_count s.frames + s.frames.free_cnt = s.frames.total_frames) ∧
    (∀ d1 d2 p, domain_can_access s.pages d1 p = true →
                domain_can_access s.pages d2 p = true → d1 = d2) ∧
    (∀ d1 d2 p, domain_can_write s.pages d1 p = true →
                domain_can_write s.pages d2 p = true → d1 = d2) ∧
    (∀ d p w x, s.pages.ptes d p = .mapped w x → !(w && x) = true) ∧
    (∀ c, (s.rings c).pow < 64 ∧ (s.rings c).head ≤ (s.rings c).tail ∧
          (ring_to_list (s.rings c)).length ≤ (s.rings c).capacity) ∧
    (∀ d slot req, dom_cap_valid s d slot req = true →
      HasAuth (cap_obj_id (s.caps d slot)) tr d req ∧
      ((cap_rights (s.caps d slot) &&& ~~~(s.objs (cap_obj_id (s.caps d slot))).creator_rights) = 0#8)) ∧
    (∀ d, s.dom_live d = false →
      (∀ slot, cap_active (s.caps d slot) = false) ∧
      (∀ p w x, s.pages.ptes d p ≠ .mapped w x) ∧
      (∀ p, s.pages.owner p ≠ .owned d) ∧
      (∀ act s', ¬ OSStep s d act s')) := by
  have hinv := reachableTrace_preserves_inv (initOSState_inv nFrames hpow initLive) hreach
  have hbmInv := hinv.2.2.2.2.1
  have hpgInv := hinv.2.2.2.2.2.1
  have hrings := hinv.2.2.2.2.2.2.2.1
  refine ⟨hinv,
          bitmap_conservation hbmInv,
          fun d1 d2 p h1 h2 => page_access_exclusive hpgInv h1 h2,
          fun d1 d2 p h1 h2 => page_write_exclusive hpgInv h1 h2,
          fun d p w x hpte => page_wx_invariant hpgInv hpte,
          fun c => ⟨(hrings c).1, (hrings c).2.1, ring_to_list_length_le_cap (hrings c)⟩,
          fun d slot req hv =>
            ⟨(reachableTrace_cap_provenance hreach hv).2,
             (reachable_global_non_escalation hpow ⟨tr, hreach⟩ hv).1⟩,
          fun d hdead =>
            ⟨fun slot => (dead_domain_all_caps_inactive hinv hdead slot 0#8).1,
             fun p w x => (dead_domain_no_pages hinv hdead p).2.2.1 w x,
             fun p => (dead_domain_no_pages hinv hdead p).2.2.2.1,
             fun act s' => dead_domain_cannot_step hdead⟩⟩

/-- Synchronization liveness lemma: under `OSInvariant`, whenever `frame_alloc` returns a
    physical frame `fid` and the caller requests a W^X-valid mapping, `map_page` is guaranteed
    to succeed (the bitmap allocator and zero-copy page table never drift out of sync). -/
theorem alloc_implies_map_succeeds {s : OSState} {actor : DomId} {writable exec : Bool}
    {fid : FrameId} {bm' : FrameBitmap}
    (hinv : OSInvariant s) (hlive : s.dom_live actor = true)
    (hwx : !(writable && exec) = true)
    (halloc : frame_alloc s.frames = some (fid, bm')) :
    ∃ pg', map_page s.pages actor fid writable exec = some pg' ∧
      OSStep s actor (.allocMapPage writable exec) { s with frames := bm', pages := pg' } := by
  rcases hinv with ⟨hliveEq, htotEq, _, _, _, _, hsync, _, _⟩
  have ⟨hlt, hfreeBit, _, _, _⟩ := frame_alloc_fresh halloc
  have hbitF : s.frames.bits fid = false := by
    unfold frame_is_allocated at hfreeBit
    simp only [hlt, decide_true, Bool.true_and] at hfreeBit
    exact hfreeBit
  have hownFree : s.pages.owner fid = .free := by
    have hs := hsync fid
    rw [hbitF] at hs
    cases hown : s.pages.owner fid with
    | free => rfl
    | owned d => rw [hown] at hs; simp at hs
  have hpgLive : s.pages.dom_live actor = true := by rw [hliveEq]; exact hlive
  have hpgLt : fid < s.pages.total_frames := by rw [htotEq]; exact hlt
  have hcond : (s.pages.dom_live actor && decide (fid < s.pages.total_frames) &&
      (s.pages.owner fid == .free) && !(writable && exec)) = true := by
    cases writable <;> cases exec <;> simp_all
  have hmapEq : map_page s.pages actor fid writable exec =
      some { s.pages with
             owner := fun f => if f == fid then .owned actor else s.pages.owner f
             ptes := fun d' f => if d' == actor && f == fid then .mapped writable exec else s.pages.ptes d' f } := by
    unfold map_page
    rw [hcond]
    rfl
  exact ⟨_, hmapEq, OSStep.allocMapPage hlive halloc hmapEq⟩

/-- The mapped PTEs of any two domains for the same physical frame must agree on its owner
    after every kernel step, in particular allocation, zero-copy transfer, and unmap/free. -/
theorem os_step_frame_ownership_pairwise {s s' : OSState} {actor : DomId} {act : OSAction}
    (hinv : OSInvariant s) (hstep : OSStep s actor act s') :
    ∀ f d1 d2 w1 x1 w2 x2,
      s'.pages.ptes d1 f = .mapped w1 x1 → s'.pages.ptes d2 f = .mapped w2 x2 → d1 = d2 := by
  rcases os_step_preserves_inv hinv hstep with ⟨_, _, _, _, _, hpages, _, _, _⟩
  intro f d1 d2 w1 x1 w2 x2 h1 h2
  have ho1 := (hpages.2.1 d1 f w1 x1 h1).2.1
  have ho2 := (hpages.2.1 d2 f w2 x2 h2).2.1
  exact FrameOwner.owned.inj (ho1.symm.trans ho2)

/-- Slot revocation rejects every request at the target while leaving every other slot's
    validity unchanged. Unlike object revocation it does not invalidate aliases elsewhere. -/
theorem cap_revoke_slot_step_invalidates {s s' : OSState} {actor : DomId} {slot : SlotId}
    (hstep : OSStep s actor (.capRevokeSlot slot) s') :
    (∀ req, dom_cap_valid s' actor slot req = false) ∧
    (∀ d sl req, (d ≠ actor ∨ sl ≠ slot) →
      dom_cap_valid s' d sl req = dom_cap_valid s d sl req) := by
  cases hstep with
  | capRevokeSlot _ =>
    constructor
    · intro req
      unfold dom_cap_valid
      dsimp only
      rw [capTableSet_hit, cap_revoke_slot_invalidates, Bool.and_false]
    · intro d sl req hne
      unfold dom_cap_valid
      dsimp only
      rw [capTableSet_other _ _ hne]

/-- Recover the actor and action without evaluating provenance fields such as derived object IDs. -/
def trace_actor_action : TraceEvent → DomId × OSAction
  | .createObj a oid kind slot rights => (a, .createObj oid kind slot rights)
  | .createChannel a chan oid slot rights => (a, .createChannel chan oid slot rights)
  | .spawnDomain a child oid slot rights => (a, .spawnDomain child oid slot rights)
  | .capDerive a _ src dst mask => (a, .capDerive src dst mask)
  | .capGrant a dst _ dom src sl mask => (a, .capGrant dom src sl dst mask)
  | .capSend a dst _ _ chan src dstChan dstSlot mask => (a, .capSend chan src dstChan dstSlot dst mask)
  | .other a act => (a, act)

/-- Expected first 12 actions before slot revocation, object revocation, and domain kill. -/
def kernel_witness_prefix_actions : List (DomId × OSAction) :=
  let desc : IpcDesc := { frame_id := 0, src_dom := 1, dst_dom := 2, cap_slot := 1, byte_len := 4096 }
  [(1, .spawnDomain 2 10#24 0 96#8), (1, .createChannel 0 20#24 1 120#8),
   (1, .createObj 30#24 .generic 2 99#8), (1, .capDerive 2 3 1#8),
   (1, .capGrant 0 1 0 2 16#8), (1, .capSend 1 2 0 1 2 1#8),
   (1, .ipcPush 1 0 desc), (2, .ipcPop 0 0),
   (1, .allocMapPage true false), (1, .movePage 1 0 2 0),
   (2, .allocMapPage true false), (2, .unmapFreePage 0)]

/-- Construct the concrete boot prefix once. Expose only the facts needed by the suffix,
    so later proofs need not repeatedly reduce the full 12-step state. -/
private theorem kernel_witness_prefix :
    let s0 := initOSState 4 2 (fun d => d == 1)
    ∃ (tr : Trace) (s : OSState),
      ReachableTrace s0 tr s ∧ tr.map trace_actor_action = kernel_witness_prefix_actions ∧
      dom_cap_valid s 2 0 RIGHT_V = true ∧ s.dom_live 1 = true ∧ s.dom_live 2 = true ∧
      cap_check s.objs (s.caps 1 2) RIGHT_K = true ∧
      cap_check s.objs (s.caps 1 0) RIGHT_K = true ∧
      (s.objs (cap_obj_id (s.caps 1 0))).kind = .domain 2 ∧
      cap_obj_id (s.caps 1 0) ≠ cap_obj_id (s.caps 1 2) ∧
      cap_obj_id (s.caps 1 3) = cap_obj_id (s.caps 1 2) ∧
      cap_obj_id (s.caps 2 1) = cap_obj_id (s.caps 1 2) ∧
      s.dom_gen 2 = 1 ∧ s.pages.owner 1 = .owned 2 ∧ s.frames.free_cnt = 3 ∧
      (reclaim_domain_frames s.frames s.pages.owner 2).free_cnt = 4 ∧
      ring_to_list (s.rings 0) = [] := by
  let s0 := initOSState 4 2 (fun d => d == 1)
  -- Step 1: domain 1 spawns domain 2, receiving control cap (G|K = 96) on oid 10 (.domain 2) in slot 0
  have hstep1 : OSStep s0 1 (.spawnDomain 2 10#24 0 96#8) _ :=
    OSStep.spawnDomain (by decide) ⟨by decide, by decide⟩ ⟨rfl, rfl⟩ (by decide)
  let s1 := { s0 with
    dom_live := fun d => if d == 2 then true else s0.dom_live d
    dom_gen  := fun d => if d == 2 then 1 else s0.dom_gen d
    objs := fun k => if k == 10#24 then
      { obj_epoch := 1#31, retired := false, creator := 1, creator_rights := 96#8, kind := .domain 2 }
      else s0.objs k
    caps := capTableSet s0.caps 1 0 (cap_pack 10#24 96#8 1#31 true)
    pages := { s0.pages with dom_live := fun d => if d == 2 then true else s0.pages.dom_live d } }
  -- Step 2: domain 1 binds channel 0 exclusively to oid 20 (rights S|V|G|K = 120) in slot 1
  have hstep2 : OSStep s1 1 (.createChannel 0 20#24 1 120#8) _ :=
    OSStep.createChannel (by decide) rfl ⟨by decide, by decide⟩ (by decide)
  let s2 := { s1 with
    objs := fun k => if k == 20#24 then
      { obj_epoch := 1#31, retired := false, creator := 1, creator_rights := 120#8, kind := .channel 0 }
      else s1.objs k
    chan_bound := fun c => if c == 0 then some 20#24 else s1.chan_bound c
    caps := capTableSet s1.caps 1 1 (cap_pack 20#24 120#8 1#31 true) }
  -- Step 3: domain 1 creates generic data object (oid 30, rights R|W|G|K = 99) in slot 2
  have hstep3 : OSStep s2 1 (.createObj 30#24 .generic 2 99#8) _ :=
    OSStep.createObj (by decide) rfl ⟨by decide, by decide⟩ (by decide)
  let s3 := { s2 with
    objs := fun k => if k == 30#24 then
      { obj_epoch := 1#31, retired := false, creator := 1, creator_rights := 99#8, kind := .generic }
      else s2.objs k
    caps := capTableSet s2.caps 1 2 (cap_pack 30#24 99#8 1#31 true) }
  -- Step 4: domain 1 locally attenuates data cap (slot 2 -> empty slot 3, read-only R = 1)
  have hder4 : cap_derive s3.objs (s3.caps 1 2) 1#8 = some (cap_pack 30#24 1#8 1#31 true) := by decide
  have hstep4 : OSStep s3 1 (.capDerive 2 3 1#8) _ :=
    OSStep.capDerive (by decide) (by decide) hder4
  let s4 := { s3 with caps := capTableSet s3.caps 1 3 (cap_pack 30#24 1#8 1#31 true) }
  -- Step 5: domain 1 grants domain 2 receive-only channel 0 cap (V = 16) in domain 2 slot 0
  have hder5 : cap_derive s4.objs (s4.caps 1 1) 16#8 = some (cap_pack 20#24 16#8 1#31 true) := by decide
  have hstep5 : OSStep s4 1 (.capGrant 0 1 0 2 16#8) _ :=
    OSStep.capGrant (by decide) (by decide) (by decide) (by decide) (by decide) hder5
  let s5 := { s4 with caps := capTableSet s4.caps 2 0 (cap_pack 20#24 16#8 1#31 true) }
  -- Step 6: domain 1 sends attenuated read-only data cap over shared channel 0 to domain 2 slot 1
  have hder6 : cap_derive s5.objs (s5.caps 1 2) 1#8 = some (cap_pack 30#24 1#8 1#31 true) := by decide
  have hstep6 : OSStep s5 1 (.capSend 1 2 0 1 2 1#8) _ :=
    OSStep.capSend (by decide) (by decide) (by decide) (by decide) (by decide) ⟨0, by decide⟩ (by decide) hder6
  let s6 := { s5 with caps := capTableSet s5.caps 2 1 (cap_pack 30#24 1#8 1#31 true) }
  -- Step 7: domain 1 pushes an IPC descriptor onto bound channel 0 (gated by slot 1 RIGHT_S & chan_bound)
  let desc : IpcDesc := { frame_id := 0, src_dom := 1, dst_dom := 2, cap_slot := 1, byte_len := 4096 }
  let r1 : SpscRing IpcDesc := {
    pow := 2, head := 0, tail := 1,
    slots := fun i => if i == (0 &&& 3) then desc else defaultIpcDesc }
  have hpush7 : ipc_push (s6.rings 0) desc = some r1 := rfl
  have hstep7 : OSStep s6 1 (.ipcPush 1 0 desc) _ :=
    OSStep.ipcPush (by decide) (by decide) (by decide) (by decide) hpush7
  let s7 := { s6 with rings := fun c => if c == 0 then r1 else s6.rings c }
  -- Step 8: domain 2 pops the descriptor from bound channel 0 (gated by slot 0 RIGHT_V & chan_bound)
  let r2 : SpscRing IpcDesc := { pow := 2, head := 1, tail := 1, slots := r1.slots }
  have hpop8 : ipc_pop (s7.rings 0) = some (desc, r2) := by
    simp [s7, ipc_pop, r1, r2, SpscRing.mask, SpscRing.capacity]
  have hstep8 : OSStep s7 2 (.ipcPop 0 0) _ :=
    OSStep.ipcPop (by decide) (by decide) (by decide) (by decide) hpop8
  let s8 := { s7 with rings := fun c => if c == 0 then r2 else s7.rings c }
  -- Step 9: domain 1 allocates and maps frame 0 writable (non-exec)
  have halloc9 : frame_alloc s8.frames = some (0, {
      total_frames := 4, bits := fun i => if i == 0 then true else false, free_cnt := 3 }) := rfl
  have hmap9 : map_page s8.pages 1 0 true false = some {
      s8.pages with
      owner := fun f => if f == 0 then .owned 1 else .free
      ptes := fun d' f => if d' == 1 && f == 0 then .mapped true false else .unmapped } := rfl
  have hstep9 : OSStep s8 1 (.allocMapPage true false) _ :=
    OSStep.allocMapPage (by decide) halloc9 hmap9
  let s9 := { s8 with
    frames := { total_frames := 4, bits := fun i => if i == 0 then true else false, free_cnt := 3 }
    pages := { s8.pages with
      owner := fun f => if f == 0 then .owned 1 else .free
      ptes := fun d' f => if d' == 1 && f == 0 then .mapped true false else .unmapped } }
  -- Step 10: domain 1 moves frame 0 zero-copy to domain 2 over shared channel 0
  have hmove10 : move_page s9.pages 1 2 0 = some {
      s9.pages with
      owner := fun f => if f == 0 then .owned 2 else s9.pages.owner f
      ptes := fun d' f =>
        if f == 0 then if d' == 1 then .moved else if d' == 2 then .mapped true false else s9.pages.ptes d' f
        else s9.pages.ptes d' f } := rfl
  have hstep10 : OSStep s9 1 (.movePage 1 0 2 0) _ :=
    OSStep.movePage (by decide) (by decide) (by decide) (by decide) ⟨0, by decide⟩ hmove10
  let s10 := { s9 with
    pages := { s9.pages with
      owner := fun f => if f == 0 then .owned 2 else s9.pages.owner f
      ptes := fun d' f =>
        if f == 0 then if d' == 1 then .moved else if d' == 2 then .mapped true false else s9.pages.ptes d' f
        else s9.pages.ptes d' f } }
  -- Step 11: domain 2 allocates and maps a second frame (frame 1), staying owned until `killDomain`
  have halloc11 : frame_alloc s10.frames = some (1, {
      total_frames := 4,
      bits := fun i => if i == 1 then true else s10.frames.bits i,
      free_cnt := 2 }) := rfl
  have hmap11 : map_page s10.pages 2 1 true false = some {
      s10.pages with
      owner := fun f => if f == 1 then .owned 2 else s10.pages.owner f
      ptes := fun d' f => if d' == 2 && f == 1 then .mapped true false else s10.pages.ptes d' f } := rfl
  have hstep11 : OSStep s10 2 (.allocMapPage true false) _ :=
    OSStep.allocMapPage (by decide) halloc11 hmap11
  let s11 := { s10 with
    frames := { total_frames := 4,
                bits := fun i => if i == 1 then true else s10.frames.bits i,
                free_cnt := 2 }
    pages := { s10.pages with
      owner := fun f => if f == 1 then .owned 2 else s10.pages.owner f
      ptes := fun d' f => if d' == 2 && f == 1 then .mapped true false else s10.pages.ptes d' f } }
  -- Step 12: domain 2 voluntarily unmaps and frees frame 0 (`free_cnt = 3`), keeping frame 1 owned!
  have hunmap12 : unmap_page s11.pages 2 0 = some {
      s11.pages with
      owner := fun f => if f == 0 then .free else s11.pages.owner f
      ptes := fun d' f => if d' == 2 && f == 0 then .unmapped else s11.pages.ptes d' f } := rfl
  have hfree12 : frame_free s11.frames 0 = some {
      total_frames := 4,
      bits := fun i => if i == 0 then false else s11.frames.bits i,
      free_cnt := 3 } := rfl
  have hstep12 : OSStep s11 2 (.unmapFreePage 0) _ :=
    OSStep.unmapFreePage (by decide) hunmap12 hfree12
  let s12 := { s11 with
    frames := { total_frames := 4,
                bits := fun i => if i == 0 then false else s11.frames.bits i,
                free_cnt := 3 }
    pages := { s11.pages with
      owner := fun f => if f == 0 then .free else s11.pages.owner f
      ptes := fun d' f => if d' == 2 && f == 0 then .unmapped else s11.pages.ptes d' f } }
  have hreach12 : ReachableTrace s0 _ s12 :=
    ReachableTrace.step
      (ReachableTrace.step
        (ReachableTrace.step
          (ReachableTrace.step
            (ReachableTrace.step
              (ReachableTrace.step
                (ReachableTrace.step
                  (ReachableTrace.step
                    (ReachableTrace.step
                      (ReachableTrace.step
                        (ReachableTrace.step
                          (ReachableTrace.step (ReachableTrace.refl s0) hstep1)
                          hstep2)
                        hstep3)
                      hstep4)
                    hstep5)
                  hstep6)
                hstep7)
              hstep8)
            hstep9)
          hstep10)
        hstep11)
      hstep12
  exact ⟨_, s12, hreach12, rfl, by decide, by decide, by decide, by decide, by decide,
         by decide, by decide, by decide, by decide, rfl, rfl, rfl, by decide, rfl⟩

/-- Full-protocol non-vacuity witness. The action sequence starts at boot and exercises all
    14 actions in 15 steps (two allocations). A live slot is revoked before global object
    invalidation, and a still-allocated frame is reclaimed when domain 2 is killed. -/
theorem kernel_reachable_witness :
    let s0 := initOSState 4 2 (fun d => d == 1)
    ∃ (tr0 tr : Trace) (sPreSlot sPreRevoke sPreKill sFinal : OSState),
      ReachableTrace s0 tr0 sPreSlot ∧ tr0.map trace_actor_action = kernel_witness_prefix_actions ∧
      dom_cap_valid sPreSlot 2 0 RIGHT_V = true ∧
      OSStep sPreSlot 2 (.capRevokeSlot 0) sPreRevoke ∧
      (∀ req, dom_cap_valid sPreRevoke 2 0 req = false) ∧
      OSStep sPreRevoke 1 (.capRevokeObj 2) sPreKill ∧
      OSStep sPreKill 1 (.killDomain 0 2) sFinal ∧
      tr = ((tr0 ++ [stepEvent sPreSlot 2 (.capRevokeSlot 0)]) ++
            [stepEvent sPreRevoke 1 (.capRevokeObj 2)]) ++
           [stepEvent sPreKill 1 (.killDomain 0 2)] ∧
      tr.length = 15 ∧ ReachableTrace s0 tr sFinal ∧ OSInvariant sFinal ∧
      (∀ req, dom_cap_valid sPreKill 1 2 req = false ∧
              dom_cap_valid sPreKill 1 3 req = false ∧
              dom_cap_valid sPreKill 2 1 req = false) ∧
      sPreRevoke.pages.owner 1 = .owned 2 ∧ sPreKill.pages.owner 1 = .owned 2 ∧
      sPreKill.frames.free_cnt = 3 ∧ sFinal.dom_live 2 = false ∧ sFinal.dom_gen 2 = 2 ∧
      sFinal.pages.owner 1 = .free ∧ sFinal.frames.free_cnt = 4 ∧
      (∀ slot req, cap_active (sFinal.caps 2 slot) = false ∧
                   dom_cap_valid sFinal 2 slot req = false) ∧
      (∀ req, dom_cap_valid sFinal 1 2 req = false ∧ dom_cap_valid sFinal 1 3 req = false) ∧
      ring_to_list (sFinal.rings 0) = [] := by
  intro s0
  obtain ⟨tr0, s12, hreach12, hseq, hrecv, hlive1, hlive2, hroot, hctrl, hkind,
    hne, haliasLocal, haliasRemote, hgen, howner, hfree, hreclaim, hring⟩ := kernel_witness_prefix
  -- Step 13: domain 2 revokes its still-valid receive slot without affecting any data caps.
  let s13 := { s12 with caps := capTableSet s12.caps 2 0 (cap_revoke_slot (s12.caps 2 0)) }
  have hstep13 : OSStep s12 2 (.capRevokeSlot 0) s13 := OSStep.capRevokeSlot hlive2
  have hcaps1 (slot : SlotId) : s13.caps 1 slot = s12.caps 1 slot :=
    capTableSet_other s12.caps (slot := 0) (cap_revoke_slot (s12.caps 2 0))
      (Or.inl (by decide : (1 : DomId) ≠ 2))
  have hcaps21 : s13.caps 2 1 = s12.caps 2 1 :=
    capTableSet_other s12.caps (d := 2) (d' := 2) (cap_revoke_slot (s12.caps 2 0))
      (Or.inr (by decide : (1 : SlotId) ≠ 0))
  -- Step 14: domain 1 revokes object 30 in O(1), invalidating its root and both aliases.
  let oid := cap_obj_id (s13.caps 1 2)
  let s14 := { s13 with objs := cap_revoke_epoch s13.objs oid }
  have hstep14 : OSStep s13 1 (.capRevokeObj 2) s14 := by
    refine OSStep.capRevokeObj (s := s13) hlive1 ?_
    rw [hcaps1]
    exact hroot
  have hne13 : cap_obj_id (s13.caps 1 0) ≠ oid := by simpa [oid, hcaps1] using hne
  -- Step 15: domain 1 kills domain 2 via its unaffected control cap and reclaims frame 1.
  let s15 := { s14 with
    dom_live := fun d => if d == 2 then false else s14.dom_live d
    dom_gen  := fun d => if d == 2 then s14.dom_gen d + 1 else s14.dom_gen d
    caps     := capTableClearDom s14.caps 2
    frames   := reclaim_domain_frames s14.frames s14.pages.owner 2
    pages    := revoke_domain s14.pages 2 }
  have hstep15 : OSStep s14 1 (.killDomain 0 2) s15 := by
    refine OSStep.killDomain (s := s14) hlive1 (by decide) ?_ ?_
    · change cap_check (cap_revoke_epoch s13.objs oid) (s13.caps 1 0) RIGHT_K = true
      rw [cap_revoke_epoch_preserves_other_objects hne13, hcaps1]
      exact hctrl
    · change (cap_revoke_epoch s13.objs oid (cap_obj_id (s13.caps 1 0))).kind = .domain 2
      unfold cap_revoke_epoch
      rw [beq_false_of_ne hne13]
      simpa only [Bool.false_eq_true, ↓reduceIte, hcaps1] using hkind
  have hreach13 := ReachableTrace.step hreach12 hstep13
  have hreach15 := ReachableTrace.step (ReachableTrace.step hreach13 hstep14) hstep15
  have hinv0 : OSInvariant s0 := initOSState_inv 4 (by decide) _
  have hinv13 := reachableTrace_preserves_inv hinv0 hreach13
  have hinv15 := reachableTrace_preserves_inv hinv0 hreach15
  have hlen : tr0.length = 12 := by
    simpa [kernel_witness_prefix_actions] using congrArg List.length hseq
  have hrev14 (req : Rights) : dom_cap_valid s14 1 2 req = false ∧
      dom_cap_valid s14 1 3 req = false ∧ dom_cap_valid s14 2 1 req = false := by
    have hglob := cap_revoke_obj_global_invalidation hinv13 hstep14
    refine ⟨hglob 1 2 req rfl, hglob 1 3 req ?_, hglob 2 1 req ?_⟩
    · change cap_obj_id (s13.caps 1 3) = cap_obj_id (s13.caps 1 2)
      simpa only [hcaps1] using haliasLocal
    · change cap_obj_id (s13.caps 2 1) = cap_obj_id (s13.caps 1 2)
      simpa only [hcaps21, hcaps1] using haliasRemote
  have hdead : s15.dom_live 2 = false := rfl
  refine ⟨tr0, _, s12, s13, s14, s15, hreach12, hseq, hrecv, hstep13,
    (cap_revoke_slot_step_invalidates hstep13).1, hstep14, hstep15, rfl, ?_, hreach15,
    hinv15, hrev14, howner, howner, hfree, hdead, ?_, ?_, hreclaim, ?_, ?_, hring⟩
  · simp [hlen]
  · change (if ((2 : DomId) == 2) then s12.dom_gen 2 + 1 else s12.dom_gen 2) = 2
    simp [hgen]
  · change (revoke_domain s12.pages 2).owner 1 = .free
    simp [revoke_domain, howner]
  · intro slot req
    exact ⟨(dead_domain_all_caps_inactive hinv15 hdead slot req).1,
           dead_domain_no_valid_caps hdead slot req⟩
  · intro req
    have ⟨hroot', halias', _⟩ := hrev14 req
    change (s14.dom_live 1 && cap_check s14.objs (s14.caps 1 2) req) = false ∧
           (s14.dom_live 1 && cap_check s14.objs (s14.caps 1 3) req) = false
    exact ⟨hroot', halias'⟩

end AlienOS
