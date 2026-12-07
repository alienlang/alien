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
    - Wave 9/10 VFS, Launcher & Scheduler Invariants (T15..T18):
      * T15 `vfs_ancestor_conflict_order_independent`: whole-manifest VFS initialization (`init-files`)
        accept/reject outcome and byte accounting are invariant under arbitrary list permutations, and
        any ancestor/descendant pair forces rejection regardless of insertion order.
      * T16 `vfs_write_no_mutation_on_reject_and_quota`: every rejected VFS write leaves state
        100% identical to pre-write `s`, and every accepted write preserves full `VfsInv`
        (unique paths, tree non-overlap, exact `used`, `used <= quota_total`, `files.length <= max_files`,
        and 52-bit `rev` ceiling).
      * T17 `launch_role_intersection_containment`: every role principal admitted by `os-launch-for`
        lies strictly in `declared_roles ∩ host_launch_rows`, undeclared roles receive zero grants
        (and cannot alter `kst`), admitted role names are duplicate-free, and failures roll back to `kst0`.
      * T18 `atomic_step_rollback_consistency`: on any failed trap (including buggy drivers mutating
        state or compound `advance` failing on `clock_ns` after `yield`) or effect-log overflow (>1024),
        step output state and materialized effects remain 1-to-1 equal to pre-step state and effects.
    - Wave 11 Ring-0 Leaf & Reference-Kernel IPC Invariants (T19..T22):
      * T19 `cap_epoch_branchless_nonpos_reject`: over ALL `2^64` `BitVec 64` words, the Wave 11
        branchless `(cep ||| (cep - 1)).msb` test of `cap_check` holds iff `cep.toInt <= 0`, its
        `sar 63` is the exact sign fill, and the fused `((cep ^^^ cur) ||| fill) = 0` accepts iff
        `cep = cur` and `cep > 0` (forged `0`, `-1` sentinel and `INT64_MIN` epochs are always
        rejected); the current selected-epoch `cap_check` has exactly the same accept set.
      * T20 `obj_init_monotonic_no_resurrection`: a retired object (`epoch < 0`) can never regain a
        positive epoch under any finite `obj_init` / `obj_revoke_all` sequence; re-init of an active
        object strictly advances the epoch or retires it at `INT64_MAX`; every prior capability is
        permanently rejected after any transition.
      * T21 `ipc_ring32_modular_distance_sound`: 32-bit modular `used = tail - head` makes push succeed
        iff `used <= m` and pop iff `0 < used <= m + 1` with exact `+1` / `-1` occupancy updates across
        `0xffffffff -> 0`, corrupted headers fail closed on both, and power-of-two pushes never
        overwrite a live slot.
      * T22 `staged_xfer_seq_reservation_send_recheck`: `send-seq-room-p` reservation keeps issued IPC
        sequence numbers strictly increasing below `os-ctr-max` along every trace, every pending
        reservation can commit (deliver or quarantine), and a reservation whose sender lost its
        `SEND` right is quarantined without touching the receiver queue or sequence counter and is
        never delivered along any later trace.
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

/-! ## Wave 9/10 Formal Invariants (T15..T18): VFS Manifest, VFS CAS/Quota, Launcher & Atomic Rollback -/

/-! ### T15: VFS Manifest Ancestor-Conflict Order Independence & `VfsInv` Bridge (`lib/os_vfs.aln:52-70`) -/

/-- Canonical VFS path represented as a list of validated path segments (`[]` denotes root `"/"`). -/
abbrev VfsPath := List String

/-- Largest exact 52-bit counter value (`os-ctr-max` = `2^52 - 1` in `lib/os_sys.aln`). -/
def VFS_CTR_MAX : Nat := 4503599627370495

/-- One entry of a finite initial VFS manifest `(path, byte-size, syntactic-validity)`. -/
structure VfsManifestEntry where
  path  : VfsPath
  size  : Nat
  valid : Bool
  deriving DecidableEq, Repr

/-- One stored file entry in the VFS table (`path -> {size, rev}`). -/
structure VfsFileEntry where
  path : VfsPath
  size : Nat
  rev  : Nat
  deriving DecidableEq, Repr

/-- Complete VFS state modeled directly from `os-vfs-new` (`lib/os_vfs.aln:63-70`). -/
structure VfsState where
  files       : List VfsFileEntry
  immutable   : List VfsPath
  quota_file  : Nat
  quota_total : Nat
  max_files   : Nat
  used        : Nat
  rev         : Nat
  deriving DecidableEq, Repr

/-- Segment-exact strict ancestor relation: `vfsStrictPrefix a b = true` iff `a` is a proper
    segment-boundary ancestor of `b` (for example `["a"]` is a strict ancestor of `["a", "b"]`,
    but neither of `["a"]` nor of `["ab"]`). -/
def vfsStrictPrefix : VfsPath → VfsPath → Bool
  | [], _ :: _ => true
  | x :: xs, y :: ys => (x == y) && vfsStrictPrefix xs ys
  | _, _ => false

/-- Segment-exact containment (`os-vfs-under-p`, `lib/os_vfs.aln:46-48`): `scope = []` (`"/"`)
    contains every path, otherwise `path` equals `scope` or lies strictly beneath `scope`. -/
def vfsUnder (path scope : VfsPath) : Bool :=
  scope.isEmpty || (path == scope) || vfsStrictPrefix scope path

/-- True when some non-root entry in `all` is a proper ancestor of `p` (`parent-file-p`,
    `lib/os_vfs.aln:121-123`). -/
def vfsHasAncestorIn (all : List VfsManifestEntry) (p : VfsPath) : Bool :=
  all.any (fun e => !e.path.isEmpty && vfsStrictPrefix e.path p)

/-- Sum of entry sizes across a manifest list. -/
def vfsManifestTotalSize : List VfsManifestEntry → Nat
  | [] => 0
  | e :: rest => e.size + vfsManifestTotalSize rest

/-- Sum of stored file byte sizes across a VFS file list. -/
def vfsFilesTotalSize : List VfsFileEntry → Nat
  | [] => 0
  | f :: rest => f.size + vfsFilesTotalSize rest

/-- Core VFS state invariant: unique paths, non-root valid file sizes, ancestor/descendant
    disjointness, exact `used` byte accounting, `used ≤ quota_total`, `files.length ≤ max_files`,
    and 52-bit `rev`. -/
def VfsInv (s : VfsState) : Prop :=
  (s.files.map VfsFileEntry.path).Nodup ∧
  (∀ f ∈ s.files, f.path ≠ [] ∧ f.size ≤ s.quota_file) ∧
  (∀ f1 ∈ s.files, ∀ f2 ∈ s.files, vfsStrictPrefix f1.path f2.path = false) ∧
  s.used = vfsFilesTotalSize s.files ∧
  s.used ≤ s.quota_total ∧
  s.files.length ≤ s.max_files ∧
  s.rev ≤ VFS_CTR_MAX

/-- Exact functional model of `init-files` (`lib/os_vfs.aln:52-60`): validates each entry
    against per-file quota `qfile`, running total `qtotal`, and `parent-file-p init p 1` against
    the whole input manifest `all`. -/
def vfsInitFold (all : List VfsManifestEntry) (qfile qtotal : Nat) :
    List VfsManifestEntry → Nat → Option Nat
  | [], used => some used
  | e :: rest, used =>
    if e.valid && !e.path.isEmpty && decide (e.size ≤ qfile) &&
       decide (used + e.size ≤ qtotal) && !vfsHasAncestorIn all e.path then
      vfsInitFold all qfile qtotal rest (used + e.size)
    else
      none

/-- Initialize a VFS manifest (`os-vfs-new` + `init-files`, `lib/os_vfs.aln:52-70`), enforcing
    the file-count bound `m.length ≤ maxFiles`, per-file quota `qfile`, total byte quota `qtotal`,
    and whole-manifest ancestor-conflict checks. -/
def vfsInitManifest (m : List VfsManifestEntry) (qfile qtotal maxFiles : Nat) : Option Nat :=
  if decide (m.length ≤ maxFiles) then
    vfsInitFold m qfile qtotal m 0
  else
    none

/-- Materialize the initial `VfsState` returned by `os-vfs-new` (`lib/os_vfs.aln:63-70`),
    assigning initial per-file and global revision `1`. -/
def vfsStateOfManifest (m : List VfsManifestEntry) (immut : List VfsPath)
    (qfile qtotal maxFiles used : Nat) : VfsState :=
  { files := m.map (fun e => { path := e.path, size := e.size, rev := 1 })
    immutable := immut
    quota_file := qfile
    quota_total := qtotal
    max_files := maxFiles
    used := used
    rev := 1 }

private theorem list_not_isEmpty_iff_ne_nil {α : Type} (xs : List α) :
    (!xs.isEmpty) = true ↔ xs ≠ [] := by
  cases xs <;> simp

private theorem vfsFilesTotalSize_of_manifest (m : List VfsManifestEntry) :
    vfsFilesTotalSize (m.map (fun e => { path := e.path, size := e.size, rev := 1 })) =
      vfsManifestTotalSize m := by
  induction m with
  | nil => rfl
  | cons e rest ih => simp [vfsFilesTotalSize, vfsManifestTotalSize, ih]

private theorem vfsHasAncestorIn_perm {m1 m2 : List VfsManifestEntry}
    (hp : m1.Perm m2) (p : VfsPath) :
    vfsHasAncestorIn m1 p = vfsHasAncestorIn m2 p := by
  unfold vfsHasAncestorIn
  let pred : VfsManifestEntry → Bool := fun e => !e.path.isEmpty && vfsStrictPrefix e.path p
  change m1.any pred = m2.any pred
  cases h1 : m1.any pred with
  | true =>
    rcases List.any_eq_true.mp h1 with ⟨e, he1, hpred⟩
    exact (List.any_eq_true.mpr ⟨e, hp.mem_iff.mp he1, hpred⟩).symm
  | false =>
    cases h2 : m2.any pred with
    | false => rfl
    | true =>
      rcases List.any_eq_true.mp h2 with ⟨e, he2, hpred⟩
      have ht : m1.any pred = true := List.any_eq_true.mpr ⟨e, hp.mem_iff.mpr he2, hpred⟩
      rw [h1] at ht; cases ht

private theorem vfsManifestTotalSize_perm {m1 m2 : List VfsManifestEntry}
    (hp : m1.Perm m2) :
    vfsManifestTotalSize m1 = vfsManifestTotalSize m2 := by
  induction hp with
  | nil => rfl
  | cons x _ ih => simp [vfsManifestTotalSize, ih]
  | swap x y l =>
    simp [vfsManifestTotalSize]
    omega
  | trans _ _ ih1 ih2 => exact ih1.trans ih2

private theorem vfsInitFold_some_iff (all : List VfsManifestEntry) (qfile qtotal : Nat)
    (xs : List VfsManifestEntry) (used total : Nat) (hused : used ≤ qtotal) :
    vfsInitFold all qfile qtotal xs used = some total ↔
      (∀ e ∈ xs, e.valid = true ∧ e.path ≠ [] ∧ e.size ≤ qfile ∧
                 vfsHasAncestorIn all e.path = false) ∧
      used + vfsManifestTotalSize xs ≤ qtotal ∧
      total = used + vfsManifestTotalSize xs := by
  induction xs generalizing used with
  | nil =>
    simp only [vfsInitFold, vfsManifestTotalSize, Nat.add_zero, List.not_mem_nil, false_implies,
      implies_true, true_and, Option.some.injEq]
    constructor
    · intro h; exact ⟨hused, h.symm⟩
    · intro h; exact h.2.symm
  | cons e rest ih =>
    unfold vfsInitFold vfsManifestTotalSize
    by_cases hcond : (e.valid && !e.path.isEmpty && decide (e.size ≤ qfile) &&
                      decide (used + e.size ≤ qtotal) && !vfsHasAncestorIn all e.path) = true
    · simp only [hcond, ↓reduceIte]
      have hc := hcond
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq] at hc
      have hval : e.valid = true := hc.1.1.1.1
      have hne : e.path ≠ [] := (list_not_isEmpty_iff_ne_nil e.path).mp (by simp [hc.1.1.1.2])
      have hqf : e.size ≤ qfile := hc.1.1.2
      have hu1 : used + e.size ≤ qtotal := hc.1.2
      have hanc : vfsHasAncestorIn all e.path = false := hc.2
      rw [ih (used + e.size) hu1]
      constructor
      · intro ⟨hrest, htot, heq⟩
        refine ⟨?_, by omega, by omega⟩
        intro x hx
        rcases List.mem_cons.mp hx with rfl | hxr
        · exact ⟨hval, hne, hqf, hanc⟩
        · exact hrest x hxr
      · intro ⟨hall, htot, heq⟩
        refine ⟨fun x hx => hall x (List.mem_cons_of_mem e hx), by omega, by omega⟩
    · simp only [hcond, Bool.false_eq_true, ↓reduceIte, reduceCtorEq, false_iff]
      intro ⟨hall, htot, _⟩
      have he := hall e (List.mem_cons_self ..)
      have hneB : (!e.path.isEmpty) = true := (list_not_isEmpty_iff_ne_nil e.path).mpr he.2.1
      have hstepLe : used + e.size ≤ qtotal := by omega
      apply hcond
      simp [he.1, hneB, he.2.2.1, hstepLe, he.2.2.2]

/-- T15->T16 bridge (`vfs_init_establishes_vfs_inv`): any duplicate-free manifest accepted by
    `vfsInitManifest` (`os-vfs-new` + `init-files`, `lib/os_vfs.aln:52-70`, where the input is
    a map with unique keys) produces a `VfsState` directly satisfying T16's `VfsInv` precondition. -/
theorem vfs_init_establishes_vfs_inv {m : List VfsManifestEntry} {immut : List VfsPath}
    {qfile qtotal maxFiles used : Nat}
    (hok : vfsInitManifest m qfile qtotal maxFiles = some used)
    (hnd : (m.map VfsManifestEntry.path).Nodup) :
    VfsInv (vfsStateOfManifest m immut qfile qtotal maxFiles used) := by
  unfold vfsInitManifest at hok
  by_cases hlen : decide (m.length ≤ maxFiles) = true
  · simp only [hlen, ↓reduceIte] at hok
    have hlenLe : m.length ≤ maxFiles := by simpa using hlen
    have ⟨hall, hle, htot⟩ := (vfsInitFold_some_iff m qfile qtotal m 0 used (Nat.zero_le _)).mp hok
    dsimp only [VfsInv, vfsStateOfManifest]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [List.map_map]
      exact hnd
    · intro f hf
      rcases List.mem_map.mp hf with ⟨e, he, rfl⟩
      have ⟨_, hne, hqf, _⟩ := hall e he
      exact ⟨hne, hqf⟩
    · intro f1 hf1 f2 hf2
      rcases List.mem_map.mp hf1 with ⟨e1, he1, rfl⟩
      rcases List.mem_map.mp hf2 with ⟨e2, he2, rfl⟩
      have ⟨_, hne1, _, _⟩ := hall e1 he1
      have ⟨_, _, _, hanc2⟩ := hall e2 he2
      cases hp : vfsStrictPrefix e1.path e2.path with
      | false => rfl
      | true =>
        exfalso
        have hneB : (!e1.path.isEmpty) = true := (list_not_isEmpty_iff_ne_nil e1.path).mpr hne1
        have hancT : vfsHasAncestorIn m e2.path = true :=
          List.any_eq_true.mpr ⟨e1, he1, by simp [hneB, hp]⟩
        rw [hanc2] at hancT; cases hancT
    · rw [vfsFilesTotalSize_of_manifest]; omega
    · omega
    · simpa using hlenLe
    · show 1 ≤ VFS_CTR_MAX; decide
  · simp [hlen] at hok

/-- T15 (`vfs_ancestor_conflict_order_independent`): whole-manifest VFS initialization
    (`os-vfs-new` + `init-files`, `lib/os_vfs.aln:52-70`, checking `parent-file-p init p 1`
    against the whole input map and `map-len init ≤ maxf`) produces the exact same accept/reject
    outcome and byte total under ANY permutation of insertion order, forces rejection on any
    ancestor/descendant pair regardless of order, and establishes T16's `VfsInv` on every accepted
    duplicate-free manifest (in both orders). -/
theorem vfs_ancestor_conflict_order_independent {m1 m2 : List VfsManifestEntry}
    (hperm : m1.Perm m2) (qfile qtotal maxFiles : Nat) :
    vfsInitManifest m1 qfile qtotal maxFiles = vfsInitManifest m2 qfile qtotal maxFiles ∧
    (vfsInitManifest m1 qfile qtotal maxFiles = none ↔
     vfsInitManifest m2 qfile qtotal maxFiles = none) ∧
    (∀ e1 e2, e1 ∈ m1 → e2 ∈ m1 → e1.path ≠ [] → vfsStrictPrefix e1.path e2.path = true →
      vfsInitManifest m1 qfile qtotal maxFiles = none ∧
      vfsInitManifest m2 qfile qtotal maxFiles = none) ∧
    (∀ immut u, vfsInitManifest m1 qfile qtotal maxFiles = some u →
      (m1.map VfsManifestEntry.path).Nodup →
      VfsInv (vfsStateOfManifest m1 immut qfile qtotal maxFiles u) ∧
      VfsInv (vfsStateOfManifest m2 immut qfile qtotal maxFiles u)) := by
  have heq : vfsInitManifest m1 qfile qtotal maxFiles = vfsInitManifest m2 qfile qtotal maxFiles := by
    unfold vfsInitManifest
    rw [hperm.length_eq]
    by_cases hlen : decide (m2.length ≤ maxFiles) = true
    · simp only [hlen, ↓reduceIte]
      have hs12 : ∀ t, vfsInitFold m1 qfile qtotal m1 0 = some t ↔
                       vfsInitFold m2 qfile qtotal m2 0 = some t := by
        intro t
        rw [vfsInitFold_some_iff m1 qfile qtotal m1 0 t (Nat.zero_le _)]
        rw [vfsInitFold_some_iff m2 qfile qtotal m2 0 t (Nat.zero_le _)]
        rw [vfsManifestTotalSize_perm hperm]
        constructor
        · intro ⟨hall, hle, htot⟩
          refine ⟨?_, hle, htot⟩
          intro e he2
          have ⟨hv, hne, hqf, hanc⟩ := hall e (hperm.mem_iff.mpr he2)
          rw [vfsHasAncestorIn_perm hperm e.path] at hanc
          exact ⟨hv, hne, hqf, hanc⟩
        · intro ⟨hall, hle, htot⟩
          refine ⟨?_, hle, htot⟩
          intro e he1
          have ⟨hv, hne, hqf, hanc⟩ := hall e (hperm.mem_iff.mp he1)
          rw [← vfsHasAncestorIn_perm hperm e.path] at hanc
          exact ⟨hv, hne, hqf, hanc⟩
      cases h1 : vfsInitFold m1 qfile qtotal m1 0 with
      | some t => exact ((hs12 t).mp h1).symm
      | none =>
        cases h2 : vfsInitFold m2 qfile qtotal m2 0 with
        | none => rfl
        | some t =>
          have hc := (hs12 t).mpr h2
          rw [h1] at hc; cases hc
    · simp only [hlen, Bool.false_eq_true, ↓reduceIte]
  refine ⟨heq, by rw [heq], ?_, ?_⟩
  · intro e1 e2 he1 he2 hne1 hpre
    have hnone1 : vfsInitManifest m1 qfile qtotal maxFiles = none := by
      unfold vfsInitManifest
      by_cases hlen : decide (m1.length ≤ maxFiles) = true
      · simp only [hlen, ↓reduceIte]
        cases h1 : vfsInitFold m1 qfile qtotal m1 0 with
        | none => rfl
        | some t =>
          exfalso
          have ⟨hall, _, _⟩ := (vfsInitFold_some_iff m1 qfile qtotal m1 0 t (Nat.zero_le _)).mp h1
          have hancF := (hall e2 he2).2.2.2
          have hneB : (!e1.path.isEmpty) = true := (list_not_isEmpty_iff_ne_nil e1.path).mpr hne1
          have hancT : vfsHasAncestorIn m1 e2.path = true := by
            unfold vfsHasAncestorIn
            exact List.any_eq_true.mpr ⟨e1, he1, by simp [hneB, hpre]⟩
          rw [hancF] at hancT; cases hancT
      · simp [hlen]
    exact ⟨hnone1, heq.symm.trans hnone1⟩
  · intro immut u hok1 hnd1
    have hok2 : vfsInitManifest m2 qfile qtotal maxFiles = some u := heq.symm.trans hok1
    have hnd2 : (m2.map VfsManifestEntry.path).Nodup :=
      (hperm.map VfsManifestEntry.path).nodup_iff.mp hnd1
    exact ⟨vfs_init_establishes_vfs_inv hok1 hnd1, vfs_init_establishes_vfs_inv hok2 hnd2⟩

/-! ### T16: VFS Write Rejection Non-Mutation & Quota / Invariant Preservation (`lib/os_vfs.aln:126-154`) -/

/-- Error registry codes returned by `os-vfs-write` (`lib/os_vfs.aln:130-154`). -/
inductive VfsErr where
  | ok | errPath | errArg | errRo | errExist | errEnoent | errCas | errQuota | errLimit
  deriving DecidableEq, Repr

/-- Outcome of `vfsWrite`: success flag, error code, new revision (or 0 on reject), and output VFS state. -/
structure VfsWriteResult where
  ok     : Bool
  err    : VfsErr
  newRev : Nat
  state  : VfsState
  deriving DecidableEq, Repr

/-- Lookup a file entry by exact canonical path. -/
def vfsLookup (files : List VfsFileEntry) (path : VfsPath) : Option VfsFileEntry :=
  files.find? (fun f => f.path == path)

/-- Replace an existing file entry's size and rev in place, preserving list length and path order. -/
def vfsReplace (files : List VfsFileEntry) (path : VfsPath) (newSize newRev : Nat) :
    List VfsFileEntry :=
  match files with
  | [] => []
  | f :: rest =>
    if f.path == path then { f with size := newSize, rev := newRev } :: rest
    else f :: vfsReplace rest path newSize newRev

/-- True when `path` lies under any configured immutable scope (`os-vfs-immutable-p`,
    `lib/os_vfs.aln:76-82`). -/
def vfsUnderAny (immut : List VfsPath) (path : VfsPath) : Bool :=
  immut.any (fun sc => vfsUnder path sc)

/-- True when some existing file is a proper ancestor of `path` (`parent-file-p`,
    `lib/os_vfs.aln:121-123`). -/
def vfsHasParentFile (files : List VfsFileEntry) (path : VfsPath) : Bool :=
  files.any (fun f => vfsStrictPrefix f.path path)

/-- True when some existing file lies strictly below `path`, making `path` an implicit directory
    (`dir-p`, `lib/os_vfs.aln:116-118`). -/
def vfsIsImplicitDir (files : List VfsFileEntry) (path : VfsPath) : Bool :=
  files.any (fun f => vfsStrictPrefix path f.path)

/-- Exact pure functional guard-then-commit model of `os-vfs-write` (`lib/os_vfs.aln:130-154`,
    calling `reject-write` at lines `126-127` to return `v` untouched on every reject arm):
    checks all 12 guard classes (1: invalid path, 2: root `"/"`, 3: immutable prefix,
    4: create-on-existing, 5: update-on-missing, 6: create-CAS `expectedRev ≠ 0`,
    7: update-CAS `expectedRev ≠ f.rev`, 8: file/dir ancestor or descendant overlap,
    9: file-count quota, 10: per-file quota, 11: total-byte quota, 12: 52-bit rev ceiling). -/
def vfsWrite (s : VfsState) (pathValid : Bool) (path : VfsPath)
    (newSize expectedRev : Nat) (create : Bool) : VfsWriteResult :=
  if !pathValid then
    { ok := false, err := .errPath, newRev := 0, state := s }
  else if path.isEmpty then
    { ok := false, err := .errArg, newRev := 0, state := s }
  else if vfsUnderAny s.immutable path then
    { ok := false, err := .errRo, newRev := 0, state := s }
  else
    let existing := vfsLookup s.files path
    let oldSize := match existing with | none => 0 | some f => f.size
    let nextUsed := (s.used - oldSize) + newSize
    if create && existing.isSome then
      { ok := false, err := .errExist, newRev := 0, state := s }
    else if !create && existing.isNone then
      { ok := false, err := .errEnoent, newRev := 0, state := s }
    else if create && (expectedRev != 0) then
      { ok := false, err := .errCas, newRev := 0, state := s }
    else if !create && (match existing with | none => true | some f => expectedRev != f.rev) then
      { ok := false, err := .errCas, newRev := 0, state := s }
    else if create && (vfsHasParentFile s.files path || vfsIsImplicitDir s.files path) then
      { ok := false, err := .errExist, newRev := 0, state := s }
    else if create && decide (s.files.length ≥ s.max_files) then
      { ok := false, err := .errQuota, newRev := 0, state := s }
    else if decide (newSize > s.quota_file) then
      { ok := false, err := .errQuota, newRev := 0, state := s }
    else if decide (nextUsed > s.quota_total) then
      { ok := false, err := .errQuota, newRev := 0, state := s }
    else if decide (s.rev ≥ VFS_CTR_MAX) then
      { ok := false, err := .errLimit, newRev := 0, state := s }
    else
      let nrev := s.rev + 1
      let newFiles :=
        if create then { path := path, size := newSize, rev := nrev } :: s.files
        else vfsReplace s.files path newSize nrev
      { ok := true, err := .ok, newRev := nrev,
        state := { s with files := newFiles, used := nextUsed, rev := nrev } }

private theorem vfsStrictPrefix_irrefl (p : VfsPath) : vfsStrictPrefix p p = false := by
  induction p with
  | nil => rfl
  | cons x xs ih => simp [vfsStrictPrefix, ih]

private theorem vfsLookup_some_mem {files : List VfsFileEntry} {path : VfsPath} {f : VfsFileEntry}
    (h : vfsLookup files path = some f) : f ∈ files ∧ f.path = path := by
  unfold vfsLookup at h
  have hm := List.mem_of_find?_eq_some h
  have hp := List.find?_some h
  exact ⟨hm, eq_of_beq hp⟩

private theorem vfsLookup_none_not_mem {files : List VfsFileEntry} {path : VfsPath}
    (h : vfsLookup files path = none) : ∀ f ∈ files, f.path ≠ path := by
  unfold vfsLookup at h
  intro f hf heq
  have hfalse := List.find?_eq_none.mp h f hf
  simp [heq] at hfalse

private theorem vfsReplace_map_path (files : List VfsFileEntry) (path : VfsPath) (ns nr : Nat) :
    (vfsReplace files path ns nr).map VfsFileEntry.path = files.map VfsFileEntry.path := by
  induction files with
  | nil => rfl
  | cons f rest ih =>
    unfold vfsReplace
    by_cases h : (f.path == path) = true
    · simp only [h, ↓reduceIte, List.map_cons]
    · simp only [h, Bool.false_eq_true, ↓reduceIte, List.map_cons, ih]

private theorem vfsReplace_length (files : List VfsFileEntry) (path : VfsPath) (ns nr : Nat) :
    (vfsReplace files path ns nr).length = files.length := by
  have h := congrArg List.length (vfsReplace_map_path files path ns nr)
  simpa using h

private theorem vfsReplace_mem {files : List VfsFileEntry} {path : VfsPath} {ns nr : Nat}
    {g : VfsFileEntry} (hg : g ∈ vfsReplace files path ns nr) :
    g ∈ files ∨ (g.path = path ∧ g.size = ns ∧ g.rev = nr) := by
  induction files with
  | nil => cases hg
  | cons f rest ih =>
    unfold vfsReplace at hg
    by_cases h : (f.path == path) = true
    · simp only [h, ↓reduceIte, List.mem_cons] at hg
      rcases hg with rfl | hrest
      · exact Or.inr ⟨eq_of_beq h, rfl, rfl⟩
      · exact Or.inl (List.mem_cons_of_mem f hrest)
    · simp only [h, Bool.false_eq_true, ↓reduceIte, List.mem_cons] at hg
      rcases hg with rfl | hrest
      · exact Or.inl (List.mem_cons_self ..)
      · rcases ih hrest with h1 | h2
        · exact Or.inl (List.mem_cons_of_mem f h1)
        · exact Or.inr h2

private theorem vfsReplace_totalSize {files : List VfsFileEntry} {path : VfsPath} {f : VfsFileEntry}
    (hnd : (files.map VfsFileEntry.path).Nodup)
    (hlook : vfsLookup files path = some f) (ns nr : Nat) :
    f.size ≤ vfsFilesTotalSize files ∧
    vfsFilesTotalSize (vfsReplace files path ns nr) = (vfsFilesTotalSize files - f.size) + ns := by
  induction files with
  | nil => simp [vfsLookup] at hlook
  | cons x rest ih =>
    simp only [List.map_cons, List.nodup_cons] at hnd
    unfold vfsLookup at hlook
    simp only [List.find?_cons] at hlook
    unfold vfsReplace vfsFilesTotalSize
    by_cases hx : (x.path == path) = true
    · simp only [hx, ↓reduceIte, Option.some.injEq] at hlook ⊢
      subst hlook
      omega
    · simp only [hx, Bool.false_eq_true, ↓reduceIte] at hlook ⊢
      have ⟨hle, hsum⟩ := ih hnd.2 hlook
      omega

private theorem vfsWrite_ok_false_state (s : VfsState) (pathValid : Bool) (path : VfsPath)
    (newSize expectedRev : Nat) (create : Bool)
    (hrej : (vfsWrite s pathValid path newSize expectedRev create).ok = false) :
    (vfsWrite s pathValid path newSize expectedRev create).state = s := by
  unfold vfsWrite at hrej ⊢
  by_cases h1 : (!pathValid) = true
  · simp [h1]
  simp only [h1, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h2 : path.isEmpty = true
  · simp [h2]
  simp only [h2, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h3 : vfsUnderAny s.immutable path = true
  · simp [h3]
  simp only [h3, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h4 : (create && (vfsLookup s.files path).isSome) = true
  · simp [h4]
  simp only [h4, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h5 : (!create && (vfsLookup s.files path).isNone) = true
  · simp [h5]
  simp only [h5, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h6 : (create && (expectedRev != 0)) = true
  · simp [h6]
  simp only [h6, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h7 : (!create && (match vfsLookup s.files path with | none => true | some f => expectedRev != f.rev)) = true
  · simp [h7]
  simp only [h7, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h8 : (create && (vfsHasParentFile s.files path || vfsIsImplicitDir s.files path)) = true
  · simp [h8]
  simp only [h8, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h9 : (create && decide (s.files.length ≥ s.max_files)) = true
  · simp [h9]
  simp only [h9, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h10 : decide (newSize > s.quota_file) = true
  · simp [h10]
  simp only [h10, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h11 : decide ((s.used - match vfsLookup s.files path with | none => 0 | some f => f.size) + newSize > s.quota_total) = true
  · simp [h11]
  simp only [h11, Bool.false_eq_true, ↓reduceIte] at hrej ⊢
  by_cases h12 : decide (s.rev ≥ VFS_CTR_MAX) = true
  · simp [h12]
  simp only [h12, Bool.false_eq_true, ↓reduceIte] at hrej
  cases hrej

/-- T16 (`vfs_write_no_mutation_on_reject_and_quota`): exact pure functional guard-then-commit
    specification of `os-vfs-write` (`lib/os_vfs.aln:130-154`, `reject-write` at lines
    `126-127`): any rejected write across all 12 guard classes (invalid path, root `"/"`,
    immutable scope, create-on-existing, update-on-missing, create-CAS `expectedRev ≠ 0`,
    update-CAS `expectedRev ≠ f.rev`, file/dir ancestor or descendant overlap, file-count quota,
    per-file quota, total-byte quota, or 52-bit rev limit) leaves the VFS state 100% identical to
    `s`; any accepted write preserves full `VfsInv` (including exact `used` accounting,
    `used ≤ quota_total`, `files.length ≤ max_files`, tree non-overlap, and `rev = s.rev + 1`). -/
theorem vfs_write_no_mutation_on_reject_and_quota {s : VfsState} (hinv : VfsInv s)
    (pathValid : Bool) (path : VfsPath) (newSize expectedRev : Nat) (create : Bool) :
    let res := vfsWrite s pathValid path newSize expectedRev create
    (res.ok = false → res.state = s) ∧
    (res.ok = true →
      VfsInv res.state ∧
      res.state.used ≤ res.state.quota_total ∧
      res.state.files.length ≤ res.state.max_files ∧
      res.state.rev = s.rev + 1 ∧
      res.state.rev ≤ VFS_CTR_MAX) := by
  intro res
  constructor
  · intro hrej
    exact vfsWrite_ok_false_state s pathValid path newSize expectedRev create hrej
  · intro hok
    rcases hinv with ⟨hnd, hfiles, htree, husedEq, husedLe, hlenLe, hrevLe⟩
    dsimp only [res, vfsWrite] at hok ⊢
    by_cases h1 : (!pathValid) = true
    · simp [h1] at hok
    by_cases h2 : path.isEmpty = true
    · simp [h1, h2] at hok
    by_cases h3 : vfsUnderAny s.immutable path = true
    · simp [h1, h2, h3] at hok
    have hpathNe : path ≠ [] := by
      cases path with
      | nil => simp at h2
      | cons _ _ => simp
    simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceIte] at hok ⊢
    cases hlook : vfsLookup s.files path with
    | none =>
      simp only [hlook, Option.isSome_none, Option.isNone_none, Bool.and_false, Bool.and_true] at hok ⊢
      cases create with
      | false => simp at hok
      | true =>
        simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Nat.sub_zero] at hok ⊢
        by_cases hcas : (expectedRev != 0) = true
        · simp [hcas] at hok
        by_cases hov : (vfsHasParentFile s.files path || vfsIsImplicitDir s.files path) = true
        · simp [hcas, hov] at hok
        by_cases hmf : decide (s.files.length ≥ s.max_files) = true
        · simp [hcas, hov, hmf] at hok
        by_cases hqf : decide (newSize > s.quota_file) = true
        · simp [hcas, hov, hmf, hqf] at hok
        by_cases hqt : decide (s.used + newSize > s.quota_total) = true
        · simp [hcas, hov, hmf, hqf, hqt] at hok
        by_cases hrl : decide (s.rev ≥ VFS_CTR_MAX) = true
        · simp [hcas, hov, hmf, hqf, hqt, hrl] at hok
        simp only [hcas, hov, hmf, hqf, hqt, hrl, Bool.false_eq_true, ↓reduceIte]
        have hmfLt : s.files.length < s.max_files := by
          have : ¬ (s.files.length ≥ s.max_files) := by simpa using hmf
          omega
        have hqfLe : newSize ≤ s.quota_file := by
          have : ¬ (newSize > s.quota_file) := by simpa using hqf
          omega
        have hqtLe : s.used + newSize ≤ s.quota_total := by
          have : ¬ (s.used + newSize > s.quota_total) := by simpa using hqt
          omega
        have hrevLt : s.rev < VFS_CTR_MAX := by
          have : ¬ (s.rev ≥ VFS_CTR_MAX) := by simpa using hrl
          omega
        have hnoPar : ∀ f ∈ s.files, vfsStrictPrefix f.path path = false := by
          intro f hf
          cases hp : vfsStrictPrefix f.path path with
          | false => rfl
          | true =>
            exfalso; apply hov
            have : vfsHasParentFile s.files path = true :=
              List.any_eq_true.mpr ⟨f, hf, hp⟩
            simp [this]
        have hnoDir : ∀ f ∈ s.files, vfsStrictPrefix path f.path = false := by
          intro f hf
          cases hp : vfsStrictPrefix path f.path with
          | false => rfl
          | true =>
            exfalso; apply hov
            have : vfsIsImplicitDir s.files path = true :=
              List.any_eq_true.mpr ⟨f, hf, hp⟩
            simp [this]
        have hnotMemPath : path ∉ s.files.map VfsFileEntry.path := by
          intro hm
          rcases List.mem_map.mp hm with ⟨f, hf, hfeq⟩
          exact vfsLookup_none_not_mem hlook f hf hfeq
        have hrevSuccLe : s.rev + 1 ≤ VFS_CTR_MAX := by omega
        have hlenSuccLe : s.files.length + 1 ≤ s.max_files := by omega
        have hinv' : VfsInv { s with
            files := { path := path, size := newSize, rev := s.rev + 1 } :: s.files
            used := s.used + newSize
            rev := s.rev + 1 } := by
          refine ⟨?_, ?_, ?_, ?_, hqtLe, hlenSuccLe, hrevSuccLe⟩
          · simp [List.nodup_cons, hnotMemPath, hnd]
          · intro f hf
            rcases List.mem_cons.mp hf with rfl | hfr
            · exact ⟨hpathNe, hqfLe⟩
            · exact hfiles f hfr
          · intro f1 hf1 f2 hf2
            rcases List.mem_cons.mp hf1 with rfl | h1r <;>
            rcases List.mem_cons.mp hf2 with rfl | h2r
            · exact vfsStrictPrefix_irrefl path
            · exact hnoDir f2 h2r
            · exact hnoPar f1 h1r
            · exact htree f1 h1r f2 h2r
          · simp [vfsFilesTotalSize, husedEq]; omega
        exact ⟨hinv', hqtLe, hlenSuccLe, trivial, hrevSuccLe⟩
    | some f =>
      simp only [hlook, Option.isSome_some, Option.isNone_some, Bool.and_true, Bool.and_false] at hok ⊢
      cases create with
      | true => simp at hok
      | false =>
        simp only [Bool.false_and, Bool.not_false, Bool.true_and, Bool.false_eq_true, ↓reduceIte] at hok ⊢
        by_cases hcas : (expectedRev != f.rev) = true
        · simp [hcas] at hok
        by_cases hqf : decide (newSize > s.quota_file) = true
        · simp [hcas, hqf] at hok
        by_cases hqt : decide ((s.used - f.size) + newSize > s.quota_total) = true
        · simp [hcas, hqf, hqt] at hok
        by_cases hrl : decide (s.rev ≥ VFS_CTR_MAX) = true
        · simp [hcas, hqf, hqt, hrl] at hok
        simp only [hcas, hqf, hqt, hrl, Bool.false_eq_true, ↓reduceIte]
        have hqfLe : newSize ≤ s.quota_file := by
          have : ¬ (newSize > s.quota_file) := by simpa using hqf
          omega
        have hqtLe : (s.used - f.size) + newSize ≤ s.quota_total := by
          have : ¬ ((s.used - f.size) + newSize > s.quota_total) := by simpa using hqt
          omega
        have hrevLt : s.rev < VFS_CTR_MAX := by
          have : ¬ (s.rev ≥ VFS_CTR_MAX) := by simpa using hrl
          omega
        have hrevSuccLe : s.rev + 1 ≤ VFS_CTR_MAX := by omega
        have ⟨hfMem, hfPath⟩ := vfsLookup_some_mem hlook
        have ⟨_, hsumRep⟩ := vfsReplace_totalSize hnd hlook newSize (s.rev + 1)
        have hlenRep : (vfsReplace s.files path newSize (s.rev + 1)).length ≤ s.max_files := by
          rw [vfsReplace_length]; exact hlenLe
        have hinv' : VfsInv { s with
            files := vfsReplace s.files path newSize (s.rev + 1)
            used := (s.used - f.size) + newSize
            rev := s.rev + 1 } := by
          refine ⟨?_, ?_, ?_, ?_, hqtLe, hlenRep, hrevSuccLe⟩
          · rw [vfsReplace_map_path]; exact hnd
          · intro g hg
            rcases vfsReplace_mem hg with hgm | ⟨hgp, hgs, _⟩
            · exact hfiles g hgm
            · exact ⟨hgp ▸ hpathNe, hgs ▸ hqfLe⟩
          · intro g1 hg1 g2 hg2
            have hp1 : ∃ x1 ∈ s.files, x1.path = g1.path := by
              rcases vfsReplace_mem hg1 with hm1 | ⟨hp, _, _⟩
              · exact ⟨g1, hm1, rfl⟩
              · exact ⟨f, hfMem, hfPath.trans hp.symm⟩
            have hp2 : ∃ x2 ∈ s.files, x2.path = g2.path := by
              rcases vfsReplace_mem hg2 with hm2 | ⟨hp, _, _⟩
              · exact ⟨g2, hm2, rfl⟩
              · exact ⟨f, hfMem, hfPath.trans hp.symm⟩
            rcases hp1 with ⟨x1, hx1, heq1⟩
            rcases hp2 with ⟨x2, hx2, heq2⟩
            rw [← heq1, ← heq2]
            exact htree x1 hx1 x2 hx2
          · rw [hsumRep, husedEq]
        exact ⟨hinv', hqtLe, hlenRep, trivial, hrevSuccLe⟩

/-! ### T17: Role Intersection Containment & Zero Grants for Undeclared Roles (`lib/os.aln:664-751`) -/

/-- Principal identity bound to a launched role (`Principal` in `lib/os_sys.aln`). -/
structure LaunchPrincipal where
  bootId : Nat
  dom    : String
  gen    : Nat
  deriving DecidableEq, Repr

/-- One requested grant entry inside a host launch row. -/
structure LaunchGrant where
  name   : String
  mask   : Nat
  derive : Bool
  deriving DecidableEq, Repr

/-- One host-provided launch row `{role, principal, grants}`. -/
structure LaunchRow where
  role      : String
  principal : LaunchPrincipal
  grants    : List LaunchGrant
  deriving DecidableEq, Repr

/-- One admitted role produced by `os-launch-for`. -/
structure AdmittedRole where
  role      : String
  principal : LaunchPrincipal
  grants    : List LaunchGrant
  deriving DecidableEq, Repr

/-- Result of `osLaunchFor`: success flag, resulting kernel state, and admitted role rows. -/
structure LaunchResult (K : Type) where
  ok       : Bool
  kst      : K
  admitted : List AdmittedRole
  deriving DecidableEq, Repr

/-- Filter host launch rows strictly to roles declared by the AppSpec (`filter-role-rows`,
    `lib/os.aln:721-726`). -/
def filterRoleRows (rows : List LaunchRow) (declared : List String) : List LaunchRow :=
  rows.filter (fun r => declared.contains r.role)

/-- Validate and mint grants for one role sequentially, enforcing non-empty unique grant names
    and 8-bit masks (`grants-loop` + `grant-one`, `lib/os.aln:664-712`). -/
def launchGrantsLoop {K : Type} (kst : K) (p : LaunchPrincipal)
    (grantStep : K → LaunchPrincipal → LaunchGrant → Option K)
    (seen : List String) : List LaunchGrant → Option K
  | [] => some kst
  | g :: rest =>
    if g.name.isEmpty || seen.contains g.name || decide (g.mask > 255) then
      none
    else
      match grantStep kst p g with
      | none => none
      | some kst' => launchGrantsLoop kst' p grantStep (g.name :: seen) rest

/-- Atomic fold over filtered role rows (`launch-loop`, `lib/os.aln:736-751`), rolling back to
    `kst0` with zero admitted roles on any duplicate, empty-name, or grant failure. -/
def launchLoop {K : Type} (kst0 kst : K)
    (grantStep : K → LaunchPrincipal → LaunchGrant → Option K)
    (acc : List AdmittedRole) : List LaunchRow → LaunchResult K
  | [] => { ok := true, kst := kst, admitted := acc.reverse }
  | row :: rest =>
    if row.role.isEmpty || acc.any (fun a => a.role == row.role) then
      { ok := false, kst := kst0, admitted := [] }
    else
      match launchGrantsLoop kst row.principal grantStep [] row.grants with
      | none => { ok := false, kst := kst0, admitted := [] }
      | some kst' =>
        let entry : AdmittedRole := { role := row.role, principal := row.principal, grants := row.grants }
        launchLoop kst0 kst' grantStep (entry :: acc) rest

/-- Exact functional model of `os-launch-for` (`lib/os.aln:729-733`, delegating to `os-launch`
    at lines `717-718` and `launch-loop` at lines `736-751`). -/
def osLaunchFor {K : Type} (kst0 : K) (hostRows : List LaunchRow) (declaredRoles : List String)
    (grantStep : K → LaunchPrincipal → LaunchGrant → Option K) : LaunchResult K :=
  match declaredRoles with
  | [] => { ok := false, kst := kst0, admitted := [] }
  | entryRole :: _ =>
    if entryRole.isEmpty then
      { ok := false, kst := kst0, admitted := [] }
    else
      launchLoop kst0 kst0 grantStep [] (filterRoleRows hostRows declaredRoles)

/-- Total number of capability grants admitted to `role` in a launch result. -/
def roleGrantCount {K : Type} (res : LaunchResult K) (role : String) : Nat :=
  (res.admitted.filter (fun a => a.role == role)).foldl (fun n a => n + a.grants.length) 0

private theorem list_nodup_reverse {α : Type} {xs : List α} (h : xs.Nodup) : xs.reverse.Nodup :=
  (List.reverse_perm xs).nodup_iff.mpr h

private theorem launchLoop_spec {K : Type} (kst0 kst : K)
    (grantStep : K → LaunchPrincipal → LaunchGrant → Option K)
    (acc : List AdmittedRole) (rows : List LaunchRow)
    (haccNodup : (acc.map AdmittedRole.role).Nodup)
    (P : AdmittedRole → Prop)
    (haccP : ∀ a ∈ acc, P a)
    (hrowsP : ∀ row ∈ rows, P { role := row.role, principal := row.principal, grants := row.grants }) :
    let res := launchLoop kst0 kst grantStep acc rows
    (∀ a ∈ res.admitted, P a) ∧
    (res.admitted.map AdmittedRole.role).Nodup ∧
    (res.ok = false → res.kst = kst0 ∧ res.admitted = []) := by
  induction rows generalizing kst acc with
  | nil =>
    dsimp only [launchLoop]
    refine ⟨?_, ?_, ?_⟩
    · intro a ha
      exact haccP a (List.mem_reverse.mp ha)
    · rw [List.map_reverse]
      exact list_nodup_reverse haccNodup
    · intro h; cases h
  | cons row rest ih =>
    dsimp only [launchLoop]
    by_cases hbad : (row.role.isEmpty || acc.any (fun a => a.role == row.role)) = true
    · rw [ite_eq_left_of_eq_true _ _ (eq_true hbad)]
      refine ⟨?_, List.nodup_nil, ?_⟩
      · intro _ h; cases h
      · intro _; exact ⟨rfl, rfl⟩
    · simp only [hbad, Bool.false_eq_true, ↓reduceIte]
      cases hg : launchGrantsLoop kst row.principal grantStep [] row.grants with
      | none =>
        refine ⟨?_, List.nodup_nil, ?_⟩
        · intro _ h; cases h
        · intro _; exact ⟨rfl, rfl⟩
      | some kst' =>
        have hnotInAcc : row.role ∉ acc.map AdmittedRole.role := by
          intro hm
          rcases List.mem_map.mp hm with ⟨a, ha, haeq⟩
          apply hbad
          have : acc.any (fun x => x.role == row.role) = true :=
            List.any_eq_true.mpr ⟨a, ha, by simp [haeq]⟩
          simp [this]
        let entry : AdmittedRole := { role := row.role, principal := row.principal, grants := row.grants }
        have hnd' : ((entry :: acc).map AdmittedRole.role).Nodup := by
          simp only [List.map_cons, List.nodup_cons]
          exact ⟨hnotInAcc, haccNodup⟩
        have hP' : ∀ a ∈ entry :: acc, P a := by
          intro a ha
          rcases List.mem_cons.mp ha with rfl | har
          · exact hrowsP row (List.mem_cons_self ..)
          · exact haccP a har
        exact ih kst' (entry :: acc) hnd' hP' (fun r hr => hrowsP r (List.mem_cons_of_mem row hr))

private theorem filter_empty_of_forall_false {α : Type} {xs : List α} {p : α → Bool}
    (h : ∀ x ∈ xs, p x = false) : xs.filter p = [] := by
  induction xs with
  | nil => rfl
  | cons x rest ih =>
    simp [h x (List.mem_cons_self ..), ih (fun y hy => h y (List.mem_cons_of_mem x hy))]

/-- T17 (`launch_role_intersection_containment`): models `os-launch-for` (`lib/os.aln:729-733`),
    `filter-role-rows` (`721-726`), `grants-loop` (`699-712`), and `launch-loop` (`736-751`): every
    launched `(role, principal)` admitted lies strictly in `declaredRoles ∩ hostRows`, undeclared
    roles receive zero capability grants (and never alter `kst` or consume derived kernel slots),
    admitted role names are duplicate-free, and any failure rolls back atomically to `kst0`. -/
theorem launch_role_intersection_containment {K : Type} (kst0 : K)
    (hostRows : List LaunchRow) (declaredRoles : List String)
    (grantStep : K → LaunchPrincipal → LaunchGrant → Option K) :
    let res := osLaunchFor kst0 hostRows declaredRoles grantStep
    (∀ a ∈ res.admitted,
      a.role ∈ declaredRoles ∧
      ∃ row ∈ hostRows, row.role = a.role ∧ row.principal = a.principal ∧ row.grants = a.grants) ∧
    (∀ role, role ∉ declaredRoles →
      roleGrantCount res role = 0 ∧ ∀ a ∈ res.admitted, a.role ≠ role) ∧
    (res.admitted.map AdmittedRole.role).Nodup ∧
    (res.ok = false → res.kst = kst0 ∧ res.admitted = []) ∧
    (∀ hostRows', filterRoleRows hostRows' declaredRoles = filterRoleRows hostRows declaredRoles →
      osLaunchFor kst0 hostRows' declaredRoles grantStep = res) := by
  intro res
  have hnoninterf : ∀ hostRows',
      filterRoleRows hostRows' declaredRoles = filterRoleRows hostRows declaredRoles →
      osLaunchFor kst0 hostRows' declaredRoles grantStep = res := by
    intro hostRows' hfilt
    dsimp only [res, osLaunchFor]
    cases declaredRoles with
    | nil => rfl
    | cons er rest =>
      by_cases hemp : er.isEmpty = true
      · simp [hemp]
      · simp [hemp, hfilt]
  cases hdec : declaredRoles with
  | nil =>
    have hres : res = { ok := false, kst := kst0, admitted := [] } := by
      simp [res, osLaunchFor, hdec]
    rw [hres]
    refine ⟨?_, ?_, List.nodup_nil, ?_, by simpa [hres, hdec] using hnoninterf⟩
    · intro _ h; cases h
    · intro _ _; refine ⟨rfl, ?_⟩; intro _ h; cases h
    · intro _; exact ⟨rfl, rfl⟩
  | cons er rest =>
    by_cases hemp : er.isEmpty = true
    · have hres : res = { ok := false, kst := kst0, admitted := [] } := by
        simp [res, osLaunchFor, hdec, hemp]
      rw [hres]
      refine ⟨?_, ?_, List.nodup_nil, ?_, by simpa [hres, hdec, hemp] using hnoninterf⟩
      · intro _ h; cases h
      · intro _ _; refine ⟨rfl, ?_⟩; intro _ h; cases h
      · intro _; exact ⟨rfl, rfl⟩
    · have hresEq : res = launchLoop kst0 kst0 grantStep [] (filterRoleRows hostRows (er :: rest)) := by
        simp [res, osLaunchFor, hdec, hemp]
      let P : AdmittedRole → Prop := fun a =>
        a.role ∈ er :: rest ∧
        ∃ row ∈ hostRows, row.role = a.role ∧ row.principal = a.principal ∧ row.grants = a.grants
      have hrowsP : ∀ row ∈ filterRoleRows hostRows (er :: rest),
          P { role := row.role, principal := row.principal, grants := row.grants } := by
        intro row hr
        unfold filterRoleRows at hr
        have ⟨hmem, hcont⟩ := List.mem_filter.mp hr
        exact ⟨List.contains_iff_mem.mp hcont, ⟨row, hmem, rfl, rfl, rfl⟩⟩
      have ⟨hcont, hnd, hrb⟩ :=
        launchLoop_spec kst0 kst0 grantStep [] (filterRoleRows hostRows (er :: rest))
          List.nodup_nil P (fun _ h => False.elim (List.not_mem_nil h)) hrowsP
      rw [← hresEq] at hcont hnd hrb
      refine ⟨hcont, ?_, hnd, hrb, by simpa [hdec] using hnoninterf⟩
      intro role hnotDec
      have hne : ∀ a ∈ res.admitted, a.role ≠ role := by
        intro a ha heq
        exact hnotDec (heq ▸ (hcont a ha).1)
      have hfiltNil : res.admitted.filter (fun a => a.role == role) = [] :=
        filter_empty_of_forall_false (fun a ha => beq_false_of_ne (hne a ha))
      exact ⟨by simp [roleGrantCount, hfiltNil], hne⟩

/-! ### T18: Atomic Scheduler Step Rollback & Effect-Log Consistency (`lib/os_sys.aln:116-125`, `lib/os.aln:275-292,510-523,594-621`) -/

/-- Effect-log hard ceiling enforced by `trap` (`lib/os.aln:280-292`) and `run-loop`
    (`lib/os.aln:594-603`). -/
def EFFECT_LOG_MAX : Nat := 1024

/-- Raw outcome returned by an untrusted or custom `OsDriver` trap callback (which may return
    malformed data or a mutated `kstMut` alongside `ok = false`). -/
inductive RawTrapOutcome (K : Type) where
  | malformed
  | failed (kstMut : K)
  | ok (kstNext : K)

/-- Scheduler runtime state mirroring `lib/os.aln` (`kst`, reversed `effects-rev`, `effects-len`,
    `steps`, and `overflow` flag). -/
structure SchedRun (K E : Type) where
  kst        : K
  effectsRev : List E
  effectsLen : Nat
  steps      : Nat
  overflow   : Bool

/-- Materialize the reversed effect accumulator into chronological order (`rev-list-to-vec` /
    `rev-fill-vec` in `finish`, `lib/os.aln:607-621`). -/
def schedMaterializeEffects {K E : Type} (r : SchedRun K E) : List E :=
  r.effectsRev.reverse

/-- Scheduler state invariant: tracked length equals `effectsRev.length`, stays `≤ 1024`,
    and `overflow` is clear prior to stepping. -/
def SchedRunInv {K E : Type} (r : SchedRun K E) : Prop :=
  r.effectsLen = r.effectsRev.length ∧ r.effectsLen ≤ EFFECT_LOG_MAX ∧ r.overflow = false

/-- Exact model of `os-trap` (`lib/os_sys.aln:120-125`, validated by `trap-result-p` at lines
    `116-117`): discards mutated state on failure and converts malformed driver results into failed
    traps with input `kst` preserved. -/
def osTrapSafe {K : Type} (rawTrap : K → RawTrapOutcome K) (kst : K) : Bool × K :=
  match rawTrap kst with
  | .malformed => (false, kst)
  | .failed _  => (false, kst)
  | .ok kst'   => (true, kst')

/-- Exact model of `push-effects` (`lib/os.aln:275-276`): folds newly drained effects onto the
    reversed accumulator in O(m) time. -/
def pushEffects {E : Type} (add acc : List E) : List E :=
  add.foldl (fun xs e => e :: xs) acc

/-- Exact model of `trap` (`lib/os.aln:280-292`): skips drain on failure, checks
    `effectsLen + m ≤ 1024` before updating `kst` or `effectsRev`, and flags `overflow := true` on
    overflow without mutating `kst` or `effectsRev`. -/
def schedTrap {K E : Type} (run : SchedRun K E)
    (rawTrap : K → RawTrapOutcome K) (rawDrain : K → K × List E) : Bool × SchedRun K E :=
  let tr := osTrapSafe rawTrap run.kst
  if !tr.1 then
    (false, run)
  else
    let drained := rawDrain tr.2
    let kst2 := drained.1
    let add := drained.2
    let n := run.effectsLen + add.length
    if decide (n > EFFECT_LOG_MAX) then
      (false, { run with overflow := true })
    else if add.isEmpty then
      (true, { run with kst := kst2 })
    else
      (true, { run with kst := kst2, effectsRev := pushEffects add run.effectsRev, effectsLen := n })

/-- Tier-1 scheduler request model covering both single-trap ops and the two-trap compound
    `advance` op (`yield` followed by `clock_ns` with atomic rollback in `h-clock`,
    `lib/os.aln:510-523`). -/
inductive SchedStepReq (K E : Type) where
  | singleTrap (rawTrap : K → RawTrapOutcome K) (rawDrain : K → K × List E)
  | compoundAdvance (rawYield : K → RawTrapOutcome K) (rawClock : K → RawTrapOutcome K)
      (rawDrain : K → K × List E)

/-- Execute one Tier-1 request (`exec-req` + `h-clock advance` atomic rollback,
    `lib/os.aln:510-523`). -/
def schedExecReq {K E : Type} (run : SchedRun K E) (req : SchedStepReq K E) : Bool × SchedRun K E :=
  match req with
  | .singleTrap rt rd => schedTrap run rt rd
  | .compoundAdvance ry rc rd =>
    let tr := schedTrap run ry rd
    if !tr.1 then tr
    else
      let ck := schedTrap tr.2 rc rd
      if ck.1 then ck
      else if ck.2.overflow then ck
      else (false, run)

/-- Outcome of one `run-loop` step (`lib/os.aln:594-603`). -/
inductive SchedStepOutcome (K E : Type) where
  | haltedOverflow (kstOut : K) (effectsOut : List E) (stepsOut : Nat)
  | stepFailed (kstOut : K) (effectsOut : List E) (stepsOut : Nat) (nextRun : SchedRun K E)
  | stepOk (kstOut : K) (effectsOut : List E) (stepsOut : Nat) (nextRun : SchedRun K E)

/-- Exact model of one `OsStep` iteration in `run-loop` (`lib/os.aln:594-603`): on
    `next.overflow`, terminates with pre-step `run` (`finish run 1 ERR_LIMIT`) rolling back the
    entire step atomically. -/
def schedRunStep {K E : Type} (run : SchedRun K E) (req : SchedStepReq K E) :
    SchedStepOutcome K E :=
  let r := schedExecReq run req
  let next := r.2
  if next.overflow then
    .haltedOverflow run.kst (schedMaterializeEffects run) run.steps
  else
    let next1 := { next with steps := next.steps + 1 }
    if r.1 then
      .stepOk next1.kst (schedMaterializeEffects next1) next1.steps next1
    else
      .stepFailed next1.kst (schedMaterializeEffects next1) next1.steps next1

private theorem pushEffects_eq_reverse_append {E : Type} (add acc : List E) :
    pushEffects add acc = add.reverse ++ acc := by
  unfold pushEffects
  induction add generalizing acc with
  | nil => rfl
  | cons x rest ih =>
    simp only [List.foldl_cons, List.reverse_cons, List.append_assoc, List.singleton_append]
    exact ih (x :: acc)

private theorem schedTrap_spec {K E : Type} {run : SchedRun K E} (hinv : SchedRunInv run)
    (rt : K → RawTrapOutcome K) (rd : K → K × List E) :
    let r := schedTrap run rt rd
    (r.1 = false → r.2.overflow = false → r.2 = run) ∧
    (r.1 = true →
      SchedRunInv r.2 ∧
      r.2.steps = run.steps ∧
      ∃ added, schedMaterializeEffects r.2 = schedMaterializeEffects run ++ added) := by
  rcases hinv with ⟨hlen, hle, hov⟩
  dsimp only [schedTrap]
  cases htr : (osTrapSafe rt run.kst).1 with
  | false =>
    simp only [Bool.not_false, ↓reduceIte]
    constructor
    · intro _ _; trivial
    · intro h; cases h
  | true =>
    simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte]
    by_cases hgt : decide (run.effectsLen + (rd (osTrapSafe rt run.kst).2).2.length > EFFECT_LOG_MAX) = true
    · simp only [hgt, ↓reduceIte]
      constructor
      · intro _ hno; cases hno
      · intro h; cases h
    · simp only [hgt, Bool.false_eq_true, ↓reduceIte]
      have hle' : run.effectsLen + (rd (osTrapSafe rt run.kst).2).2.length ≤ EFFECT_LOG_MAX := by
        have : ¬ (run.effectsLen + (rd (osTrapSafe rt run.kst).2).2.length > EFFECT_LOG_MAX) := by simpa using hgt
        omega
      cases hemp : (rd (osTrapSafe rt run.kst).2).2.isEmpty with
      | true =>
        simp only [↓reduceIte]
        constructor
        · intro h; cases h
        · intro _
          exact ⟨⟨hlen, hle, hov⟩, trivial, ⟨[], by simp [schedMaterializeEffects]⟩⟩
      | false =>
        simp only [Bool.false_eq_true, ↓reduceIte]
        constructor
        · intro h; cases h
        · intro _
          have hlen' : run.effectsLen + (rd (osTrapSafe rt run.kst).2).2.length =
              (pushEffects (rd (osTrapSafe rt run.kst).2).2 run.effectsRev).length := by
            rw [pushEffects_eq_reverse_append, List.length_append, List.length_reverse, hlen]
            omega
          refine ⟨⟨hlen', hle', hov⟩, trivial, ⟨(rd (osTrapSafe rt run.kst).2).2, ?_⟩⟩
          unfold schedMaterializeEffects
          rw [pushEffects_eq_reverse_append, List.reverse_append, List.reverse_reverse]

/-- T18 (`atomic_step_rollback_consistency`): models `os-trap` (`lib/os_sys.aln:120-125`),
    `trap` (`lib/os.aln:280-292`), compound `h-clock advance` (`lib/os.aln:510-523`), and
    `run-loop` / `finish` (`lib/os.aln:594-621`). On any failed trap (including buggy custom
    drivers returning mutated state or compound `advance` failing on `clock_ns` after `yield`) OR
    on any effect-log overflow (`> 1024`), the step output state and materialized effect log remain
    1-to-1 equal to pre-step state and pre-step effects; on any accepted step, `SchedRunInv` is
    preserved and effects append strictly in chronological order within the 1024-effect ceiling. -/
theorem atomic_step_rollback_consistency {K E : Type} {run : SchedRun K E}
    (hinv : SchedRunInv run) (req : SchedStepReq K E) :
    (∀ kstOut effOut stepsOut next,
      schedRunStep run req = .stepFailed kstOut effOut stepsOut next →
        kstOut = run.kst ∧
        effOut = schedMaterializeEffects run ∧
        next.kst = run.kst ∧
        next.effectsRev = run.effectsRev ∧
        next.effectsLen = run.effectsLen ∧
        SchedRunInv next) ∧
    (∀ kstOut effOut stepsOut,
      schedRunStep run req = .haltedOverflow kstOut effOut stepsOut →
        kstOut = run.kst ∧
        effOut = schedMaterializeEffects run ∧
        stepsOut = run.steps) ∧
    (∀ kstOut effOut stepsOut next,
      schedRunStep run req = .stepOk kstOut effOut stepsOut next →
        SchedRunInv next ∧
        stepsOut = run.steps + 1 ∧
        effOut.length ≤ EFFECT_LOG_MAX ∧
        ∃ added, effOut = schedMaterializeEffects run ++ added) := by
  have hexec :
      let r := schedExecReq run req
      (r.1 = false → r.2.overflow = false → r.2 = run) ∧
      (r.1 = true →
        SchedRunInv r.2 ∧
        r.2.steps = run.steps ∧
        ∃ added, schedMaterializeEffects r.2 = schedMaterializeEffects run ++ added) := by
    cases req with
    | singleTrap rt rd =>
      exact schedTrap_spec hinv rt rd
    | compoundAdvance ry rc rd =>
      dsimp only [schedExecReq]
      have ⟨h1f, h1t⟩ := schedTrap_spec hinv ry rd
      cases ht1 : (schedTrap run ry rd).1 with
      | false =>
        simp only [Bool.not_false, ↓reduceIte]
        constructor
        · intro _ hno; exact h1f ht1 hno
        · intro h; rw [ht1] at h; cases h
      | true =>
        simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte]
        have ⟨hinv1, hsteps1, ⟨add1, heff1⟩⟩ := h1t ht1
        have ⟨_, h2t⟩ := schedTrap_spec hinv1 rc rd
        cases ht2 : (schedTrap (schedTrap run ry rd).2 rc rd).1 with
        | true =>
          simp only [↓reduceIte]
          have ⟨hinv2, hsteps2, ⟨add2, heff2⟩⟩ := h2t ht2
          constructor
          · intro h; rw [ht2] at h; cases h
          · intro _
            refine ⟨hinv2, hsteps2.trans hsteps1, ⟨add1 ++ add2, ?_⟩⟩
            rw [heff2, heff1, List.append_assoc]
        | false =>
          simp only [Bool.false_eq_true, ↓reduceIte]
          cases hov2 : (schedTrap (schedTrap run ry rd).2 rc rd).2.overflow with
          | true =>
            simp only [↓reduceIte]
            constructor
            · intro _ hno; rw [hov2] at hno; cases hno
            · intro h; rw [ht2] at h; cases h
          | false =>
            simp only [Bool.false_eq_true, ↓reduceIte]
            constructor
            · intro _ _; trivial
            · intro h; cases h
  rcases hexec with ⟨hfail, hok⟩
  refine ⟨?_, ?_, ?_⟩
  · intro kstOut effOut stepsOut next hstep
    unfold schedRunStep at hstep
    cases hov : (schedExecReq run req).2.overflow with
    | true => simp [hov] at hstep
    | false =>
      simp only [hov, Bool.false_eq_true, ↓reduceIte] at hstep
      cases hr1 : (schedExecReq run req).1 with
      | true => simp [hr1] at hstep
      | false =>
        simp only [hr1, Bool.false_eq_true, ↓reduceIte] at hstep
        injection hstep with hk he hs hn
        have heq := hfail hr1 hov
        subst hk; subst he; subst hn
        rw [heq]
        exact ⟨rfl, rfl, rfl, rfl, rfl, ⟨hinv.1, hinv.2.1, rfl⟩⟩
  · intro kstOut effOut stepsOut hstep
    unfold schedRunStep at hstep
    cases hov : (schedExecReq run req).2.overflow with
    | false =>
      simp only [hov, Bool.false_eq_true, ↓reduceIte] at hstep
      cases hr1 : (schedExecReq run req).1 with
      | true => simp [hr1] at hstep
      | false => simp [hr1] at hstep
    | true =>
      simp only [hov, ↓reduceIte] at hstep
      injection hstep with hk he hs
      exact ⟨hk.symm, he.symm, hs.symm⟩
  · intro kstOut effOut stepsOut next hstep
    unfold schedRunStep at hstep
    cases hov : (schedExecReq run req).2.overflow with
    | true => simp [hov] at hstep
    | false =>
      simp only [hov, Bool.false_eq_true, ↓reduceIte] at hstep
      cases hr1 : (schedExecReq run req).1 with
      | false => simp [hr1] at hstep
      | true =>
        simp only [hr1, ↓reduceIte] at hstep
        injection hstep with hk he hs hn
        have ⟨⟨hlen', hle', _⟩, hsteps', ⟨added, heff'⟩⟩ := hok hr1
        subst hk; subst he; subst hs; subst hn
        refine ⟨⟨hlen', hle', rfl⟩, by simp [hsteps'], ?_, ⟨added, heff'⟩⟩
        unfold schedMaterializeEffects
        rw [List.length_reverse, ← hlen']
        exact hle'

/-- Non-vacuity check confirming concrete positive (accept) AND negative (reject/rollback)
    witnesses across all four Wave 9/10 formal models (T15..T18) plus the T15->T16 `VfsInv` bridge. -/
private theorem wave9_10_nonvacuity_witness :
    -- T15: accept, reject in both orders, reject on maxFiles, and VfsInv bridge on accepted init state
    let eA : VfsManifestEntry := { path := ["a"], size := 4, valid := true }
    let eAB : VfsManifestEntry := { path := ["a", "b"], size := 5, valid := true }
    let eC : VfsManifestEntry := { path := ["c"], size := 6, valid := true }
    let sInit := vfsStateOfManifest [eA, eC] [["etc"]] 64 100 4 10
    vfsInitManifest [eA, eC] 64 100 4 = some 10 ∧
    vfsInitManifest [eA, eAB] 64 100 4 = none ∧
    vfsInitManifest [eAB, eA] 64 100 4 = none ∧
    vfsInitManifest [eA, eC] 64 100 1 = none ∧
    VfsInv sInit ∧
    -- T16: accept, immutable reject (state unchanged), and quota-exceeding reject (state unchanged)
    let rOk := vfsWrite sInit true ["work", "x"] 10 0 true
    let rRo := vfsWrite sInit true ["etc", "p"] 10 0 true
    let rQ  := vfsWrite sInit true ["work", "big"] 65 0 true
    rOk.ok = true ∧
    (rRo.ok = false ∧ rRo.state = sInit) ∧
    (rQ.ok = false ∧ rQ.err = .errQuota ∧ rQ.state = sInit) ∧
    -- T17: accept with role intersection AND invalid-grant rollback to kst = 0 / admitted = []
    let pApp : LaunchPrincipal := { bootId := 1, dom := "app", gen := 1 }
    let pWork : LaunchPrincipal := { bootId := 1, dom := "worker", gen := 2 }
    let pRogue : LaunchPrincipal := { bootId := 1, dom := "rogue", gen := 3 }
    let gOk : LaunchGrant := { name := "dir", mask := 3, derive := true }
    let gBad : LaunchGrant := { name := "bad", mask := 256, derive := true }
    let resL := osLaunchFor (0 : Nat)
      [{ role := "app", principal := pApp, grants := [gOk] },
       { role := "rogue", principal := pRogue, grants := [gOk] }]
      ["app"] (fun k _ _ => some (k + 1))
    let resBad := osLaunchFor (0 : Nat)
      [{ role := "app", principal := pApp, grants := [gOk] },
       { role := "worker", principal := pWork, grants := [gBad] }]
      ["app", "worker"] (fun k _ _ => some (k + 1))
    (resL.ok = true ∧ resL.kst = 1 ∧ resL.admitted.map AdmittedRole.role = ["app"] ∧
      roleGrantCount resL "rogue" = 0) ∧
    (resBad.ok = false ∧ resBad.kst = 0 ∧ resBad.admitted = []) ∧
    -- T18: accept (chronological ["e0", "e1"]), failed compound-advance rollback, AND 1024+1 overflow rollback
    let r0 : SchedRun Nat String :=
      { kst := 7, effectsRev := ["e0"], effectsLen := 1, steps := 2, overflow := false }
    let okStep := schedRunStep r0
      (.singleTrap (fun k => .ok (k + 1)) (fun k => (k, ["e1"])))
    let failStep := schedRunStep r0
      (.compoundAdvance (fun k => .ok (k + 1)) (fun _ => .failed 999) (fun k => (k, ["e1"])))
    let rFull : SchedRun Nat String :=
      { kst := 7, effectsRev := List.replicate 1024 "e", effectsLen := 1024, steps := 2, overflow := false }
    let ovfStep := schedRunStep rFull
      (.singleTrap (fun k => .ok (k + 1)) (fun k => (k, ["boom"])))
    (match okStep with | .stepOk k eff steps _ => k = 8 ∧ eff = ["e0", "e1"] ∧ steps = 3 | _ => False) ∧
    (match failStep with | .stepFailed k eff _ _ => k = 7 ∧ eff = ["e0"] | _ => False) ∧
    (match ovfStep with
      | .haltedOverflow k eff steps => k = 7 ∧ eff = schedMaterializeEffects rFull ∧ steps = 2
      | _ => False) := by
  refine ⟨rfl, rfl, rfl, rfl, ?_, rfl, ⟨rfl, rfl⟩, ⟨rfl, rfl, rfl⟩,
    ⟨rfl, rfl, rfl, rfl⟩, ⟨rfl, rfl, rfl⟩, ⟨rfl, rfl, rfl⟩, ⟨rfl, rfl⟩, ⟨rfl, rfl, rfl⟩⟩
  exact vfs_init_establishes_vfs_inv rfl (by decide)

/-! ## Wave 11 Formal Invariants (T19..T22): Branchless Epoch Rejection, Monotonic `obj_init`, 32-Bit IPC Ring Distance & Staged Transfer Reservation -/

/-! ### T19: Branchless 64-bit Non-Positive Epoch Rejection & Selected-Epoch `cap_check` Equivalence (`tests/alien_s_os_selftest.aln:344-357`) -/

/-- Exact model of the Wave 11 Typed Alien-S `nonpos` mask in `cap_check`:
    `(sar (bit-or cep (- cep 1)) 63)` over raw two's-complement 64-bit words. -/
def epochNonPosMask (cep : BitVec 64) : BitVec 64 := (cep ||| (cep - 1#64)).sshiftRight 63

/-- Epoch half of the Wave 11 `cap_check`: accept iff `(bit-or (bit-xor cep cur) nonpos) = 0`, where `cep` is the
    `CapSlot.obj-epoch` word and `cur` is `obj_get_epoch` (which returns the `-1` sentinel on an
    out-of-range `obj-id`). -/
def capEpochAccept (cep cur : BitVec 64) : Bool :=
  ((cep ^^^ cur) ||| epochNonPosMask cep) == 0#64

private theorem sar63_eq_msb_fill (x : BitVec 64) :
    x.sshiftRight 63 = if x.msb then -1#64 else 0#64 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  have hlast : x.getLsbD 63 = x.msb := (BitVec.msb_eq_getLsbD_last x).symm
  rw [BitVec.getLsbD_sshiftRight]
  have hw : decide (64 ≤ i) = false := by simp; omega
  rw [hw, Bool.not_false, Bool.true_and]
  by_cases h0 : i = 0
  · subst h0
    rw [ite_eq_left (by decide), hlast]
    cases hm : x.msb <;> simp
  · rw [ite_eq_right (by omega)]
    cases hm : x.msb
    · simp
    · rw [ite_eq_left rfl, BitVec.neg_one_eq_allOnes, BitVec.getLsbD_allOnes]
      exact (decide_eq_true hi).symm

private theorem nonpos_msb_iff (cep : BitVec 64) :
    (cep ||| (cep - 1#64)).msb = true ↔ cep.toInt ≤ 0 := by
  rw [BitVec.msb_or, BitVec.msb_eq_decide, BitVec.msb_eq_decide, BitVec.toNat_sub,
    BitVec.toInt_eq_toNat_cond]
  have hlt := cep.isLt
  simp only [BitVec.toNat_ofNat, Bool.or_eq_true, decide_eq_true_eq]
  constructor
  · intro h
    split <;> omega
  · intro h
    split at h <;> omega

private theorem nonpos_fill_eq (cep : BitVec 64) :
    (if (cep ||| (cep - 1#64)).msb then -1#64 else 0#64) = if cep.toInt ≤ 0 then -1#64 else 0#64 := by
  by_cases h : cep.toInt ≤ 0
  · rw [ite_eq_left ((nonpos_msb_iff cep).mpr h), ite_eq_left h]
  · have hf : (cep ||| (cep - 1#64)).msb = false := by
      cases hm : (cep ||| (cep - 1#64)).msb
      · rfl
      · exact absurd ((nonpos_msb_iff cep).mp hm) h
    rw [hf, ite_eq_right h]; rfl

private theorem nonpos_fill_accept_iff (cep cur : BitVec 64) :
    ((cep ^^^ cur) ||| (if (cep ||| (cep - 1#64)).msb then (-1#64) else 0#64)) = 0#64 ↔
      (cep = cur ∧ cep.toInt > 0) := by
  rw [BitVec.or_eq_zero_iff, BitVec.xor_eq_zero_iff, nonpos_fill_eq]
  by_cases h : cep.toInt ≤ 0
  · rw [ite_eq_left h]
    constructor
    · intro ⟨_, h1⟩; exact absurd h1 (by decide)
    · intro ⟨_, h2⟩; omega
  · rw [ite_eq_right h]
    constructor
    · intro ⟨h1, _⟩; exact ⟨h1, by omega⟩
    · intro ⟨h1, _⟩; exact ⟨h1, rfl⟩

private theorem capEpochAccept_iff (cep cur : BitVec 64) :
    capEpochAccept cep cur = true ↔ (cep = cur ∧ cep.toInt > 0) := by
  unfold capEpochAccept epochNonPosMask
  rw [beq_iff_eq, sar63_eq_msb_fill]
  exact nonpos_fill_accept_iff cep cur

/-- Exact model of the current `cap_check` epoch and rights tail (`tests/alien_s_os_selftest.aln:344-357`):
    a rights failure maps the slot epoch to `0`, `checked <= 0` rejects before the authoritative
    `obj_get_epoch` lookup, and the leaf returns `checked = cur`. -/
def capCheckSelected (cep cur : BitVec 64) (rightsOk : Bool) : Bool :=
  let checked := if rightsOk then cep else 0#64
  if checked.toInt ≤ 0 then false else checked == cur

private theorem capCheckSelected_eq (cep cur : BitVec 64) (rightsOk : Bool) :
    capCheckSelected cep cur rightsOk = (rightsOk && capEpochAccept cep cur) := by
  cases rightsOk with
  | false =>
    show (if (0#64).toInt ≤ 0 then false else (0#64 == cur)) = false
    rw [ite_eq_left (by decide)]
  | true =>
    show (if cep.toInt ≤ 0 then false else (cep == cur)) = capEpochAccept cep cur
    by_cases h : cep.toInt ≤ 0
    · rw [ite_eq_left h]
      cases hacc : capEpochAccept cep cur with
      | false => rfl
      | true => have := ((capEpochAccept_iff cep cur).mp hacc).2; omega
    · rw [ite_eq_right h]
      cases hacc : capEpochAccept cep cur with
      | true => exact beq_iff_eq.mpr ((capEpochAccept_iff cep cur).mp hacc).1
      | false =>
        cases hb : (cep == cur) with
        | false => rfl
        | true =>
          have : capEpochAccept cep cur = true :=
            (capEpochAccept_iff cep cur).mpr ⟨beq_iff_eq.mp hb, by omega⟩
          rw [hacc] at this; exact this.symm

/-- T19 (`cap_epoch_branchless_nonpos_reject`): for ALL `2^64` raw epoch words (including `0`, `-1`,
    `INT64_MIN` and `INT64_MAX`), the branchless sign trick `(cep ||| (cep - 1)).msb` holds exactly
    when `cep ≤ 0` as a signed 64-bit integer, the `sar 63` used by `cap_check` is exactly the
    all-ones/zero sign fill of that word, and the fused test
    `((cep ^^^ cur) ||| fill) = 0` accepts iff `cep = cur` and `cep > 0`. Hence a forged
    non-positive epoch (including one matching the `-1` out-of-range sentinel of `obj_get_epoch`, or
    `INT64_MIN` stored in both tables) is always rejected, and no positive epoch is ever rejected
    spuriously. The current selected-epoch `cap_check` (rights failure maps the epoch to `0`, then
    `checked <= 0` rejects before the lookup) is proved equal to `rightsOk && capEpochAccept` for
    every input, so replacing the branchless mask preserved the exact accept set. Proved by
    bitvector/`toNat` arithmetic, with no `decide` over the 64-bit domain. -/
theorem cap_epoch_branchless_nonpos_reject :
    (∀ cep : BitVec 64, (cep ||| (cep - 1#64)).msb = true ↔ cep.toInt ≤ 0) ∧
    (∀ cep : BitVec 64, epochNonPosMask cep =
        if (cep ||| (cep - 1#64)).msb then -1#64 else 0#64) ∧
    (∀ cep cur : BitVec 64,
      ((cep ^^^ cur) ||| (if (cep ||| (cep - 1#64)).msb then (-1#64) else 0#64)) = 0#64 ↔
        (cep = cur ∧ cep.toInt > 0)) ∧
    (∀ cep cur : BitVec 64, capEpochAccept cep cur = true ↔ (cep = cur ∧ cep.toInt > 0)) ∧
    (∀ cep : BitVec 64, cep.toInt ≤ 0 → ∀ cur, capEpochAccept cep cur = false) ∧
    (∀ (cep cur : BitVec 64) (rightsOk : Bool),
      capCheckSelected cep cur rightsOk = (rightsOk && capEpochAccept cep cur)) ∧
    (∀ (cep cur : BitVec 64) (rightsOk : Bool),
      capCheckSelected cep cur rightsOk = true ↔ (rightsOk = true ∧ cep = cur ∧ cep.toInt > 0)) :=
  ⟨nonpos_msb_iff, fun cep => sar63_eq_msb_fill _, nonpos_fill_accept_iff, capEpochAccept_iff,
    fun cep hle cur => by
      cases h : capEpochAccept cep cur with
      | false => rfl
      | true => have := ((capEpochAccept_iff cep cur).mp h).2; omega,
    capCheckSelected_eq,
    fun cep cur rightsOk => by
      rw [capCheckSelected_eq, Bool.and_eq_true, capEpochAccept_iff]⟩

/-! ### T20: Monotonic `obj_init` & Permanent Retirement Non-Resurrection (`tests/alien_s_os_selftest.aln:296-326`) -/

/-- `INT64_MAX` (`9223372036854775807`), the saturated epoch that `obj_init` / `obj_revoke_all` retire
    instead of wrapping to `INT64_MIN`. -/
def OBJ_EPOCH_SAT : BitVec 64 := 0x7FFFFFFFFFFFFFFF#64

/-- One 16-byte `ObjEntry` record (`obj-epoch u64`, `owner-dom u32`, `kind u16`, `state u16`):
    `epoch = 0` is a fresh zeroed slot, `epoch > 0` is active, and `epoch = -1` is retired. -/
structure ObjEntry64 where
  epoch : BitVec 64
  owner : BitVec 32
  kind  : BitVec 16
  state : BitVec 16
  deriving DecidableEq

/-- Exact model of `obj_init` on an in-range id: a retired (`< 0`) or saturated (`INT64_MAX`) slot
    stays retired (`epoch := -1`, `state := 0`, returns `-2`); otherwise `epoch := old + 1`
    (fresh `0 -> 1`, live `k -> k + 1`) and owner/kind/state are rewritten (returns `0`). -/
def objInit (e : ObjEntry64) (owner : BitVec 32) (kind : BitVec 16) : BitVec 64 × ObjEntry64 :=
  if e.epoch.toInt < 0 ∨ e.epoch = OBJ_EPOCH_SAT then
    (-2#64, { e with epoch := -1#64, state := 0#16 })
  else
    (0#64, { epoch := e.epoch + 1#64, owner := owner, kind := kind, state := 1#16 })

/-- Exact model of `obj_revoke_all` on an in-range id: a non-positive or saturated epoch retires
    permanently (returns `-2`); a positive epoch advances by one and is returned. -/
def objRevokeAll (e : ObjEntry64) : BitVec 64 × ObjEntry64 :=
  if e.epoch.toInt ≤ 0 ∨ e.epoch = OBJ_EPOCH_SAT then
    (-2#64, { e with epoch := -1#64, state := 0#16 })
  else
    (e.epoch + 1#64, { e with epoch := e.epoch + 1#64 })

/-- The two object-table transitions that write `obj-epoch`. -/
inductive ObjOp where
  | init (owner : BitVec 32) (kind : BitVec 16)
  | revokeAll

/-- Apply one object-table transition, keeping only the resulting entry. -/
def objStep (e : ObjEntry64) : ObjOp → ObjEntry64
  | .init o k => (objInit e o k).2
  | .revokeAll => (objRevokeAll e).2

/-- Apply a finite sequence of object-table transitions in order. -/
def objRun (e : ObjEntry64) (ops : List ObjOp) : ObjEntry64 := ops.foldl objStep e

private theorem objRun_cons (e : ObjEntry64) (op : ObjOp) (ops : List ObjOp) :
    objRun e (op :: ops) = objRun (objStep e op) ops := rfl

private theorem toInt_neg_one64 : (-1#64).toInt = -1 := by decide

private theorem epoch_succ_toInt {x : BitVec 64} (h0 : 0 ≤ x.toInt) (hs : x ≠ OBJ_EPOCH_SAT) :
    (x + 1#64).toInt = x.toInt + 1 := by
  have hne : x.toNat ≠ 9223372036854775807 := by
    intro h; apply hs; apply BitVec.eq_of_toNat_eq; rw [h]; rfl
  have hlt := x.isLt
  rw [BitVec.toInt_eq_toNat_cond] at h0 ⊢
  rw [BitVec.toInt_eq_toNat_cond, BitVec.toNat_add]
  simp only [BitVec.toNat_ofNat]
  split at h0
  · rename_i h1
    rw [ite_eq_left (by omega), ite_eq_left h1]
    omega
  · omega
private theorem objStep_epoch (e : ObjEntry64) (op : ObjOp) :
    (objStep e op).epoch = -1#64 ∨
      (0 ≤ e.epoch.toInt ∧ (objStep e op).epoch.toInt = e.epoch.toInt + 1) := by
  cases op with
  | init o k =>
    show (objInit e o k).2.epoch = -1#64 ∨
      (0 ≤ e.epoch.toInt ∧ (objInit e o k).2.epoch.toInt = e.epoch.toInt + 1)
    unfold objInit
    by_cases h : e.epoch.toInt < 0 ∨ e.epoch = OBJ_EPOCH_SAT
    · left; rw [ite_eq_left h]
    · right; rw [ite_eq_right h]
      have h1 : ¬ e.epoch.toInt < 0 := fun h' => h (Or.inl h')
      have h2 : e.epoch ≠ OBJ_EPOCH_SAT := fun h' => h (Or.inr h')
      exact ⟨by omega, epoch_succ_toInt (by omega) h2⟩
  | revokeAll =>
    show (objRevokeAll e).2.epoch = -1#64 ∨
      (0 ≤ e.epoch.toInt ∧ (objRevokeAll e).2.epoch.toInt = e.epoch.toInt + 1)
    unfold objRevokeAll
    by_cases h : e.epoch.toInt ≤ 0 ∨ e.epoch = OBJ_EPOCH_SAT
    · left; rw [ite_eq_left h]
    · right; rw [ite_eq_right h]
      have h1 : ¬ e.epoch.toInt ≤ 0 := fun h' => h (Or.inl h')
      have h2 : e.epoch ≠ OBJ_EPOCH_SAT := fun h' => h (Or.inr h')
      exact ⟨by omega, epoch_succ_toInt (by omega) h2⟩

private theorem objStep_retired (e : ObjEntry64) (op : ObjOp) (h : e.epoch.toInt < 0) :
    (objStep e op).epoch = -1#64 ∧ (objStep e op).state = 0#16 := by
  cases op with
  | init o k =>
    show (objInit e o k).2.epoch = -1#64 ∧ (objInit e o k).2.state = 0#16
    unfold objInit
    rw [ite_eq_left (Or.inl h)]
    exact ⟨rfl, rfl⟩
  | revokeAll =>
    show (objRevokeAll e).2.epoch = -1#64 ∧ (objRevokeAll e).2.state = 0#16
    unfold objRevokeAll
    rw [ite_eq_left (Or.inl (by omega))]
    exact ⟨rfl, rfl⟩

private theorem objRun_retired (ops : List ObjOp) : ∀ (e : ObjEntry64), e.epoch.toInt < 0 →
    (objRun e ops).epoch.toInt < 0 ∧ (ops ≠ [] → (objRun e ops).epoch = -1#64 ∧ (objRun e ops).state = 0#16) := by
  induction ops with
  | nil => intro e h; exact ⟨h, fun hne => absurd rfl hne⟩
  | cons op rest ih =>
    intro e h
    have ⟨hs1, hs2⟩ := objStep_retired e op h
    have hneg : (objStep e op).epoch.toInt < 0 := by rw [hs1, toInt_neg_one64]; decide
    have ⟨ih1, ih2⟩ := ih (objStep e op) hneg
    refine ⟨ih1, fun _ => ?_⟩
    cases rest with
    | nil => exact ⟨hs1, hs2⟩
    | cons op2 rest2 => exact ih2 (List.cons_ne_nil _ _)

private theorem objRun_epoch (ops : List ObjOp) : ∀ (e : ObjEntry64),
    (objRun e ops).epoch = -1#64 ∨
      (0 ≤ e.epoch.toInt ∧ (objRun e ops).epoch.toInt = e.epoch.toInt + ops.length) ∨
      (ops = [] ∧ objRun e ops = e) := by
  induction ops with
  | nil => intro e; right; right; exact ⟨rfl, rfl⟩
  | cons op rest ih =>
    intro e
    rw [objRun_cons]
    rcases objStep_epoch e op with h1 | ⟨h0, h1⟩
    · left
      have hneg : (objStep e op).epoch.toInt < 0 := by rw [h1, toInt_neg_one64]; decide
      have ⟨_, h2⟩ := objRun_retired rest (objStep e op) hneg
      cases rest with
      | nil => exact h1
      | cons op2 rest2 => exact (h2 (List.cons_ne_nil _ _)).1
    · rcases ih (objStep e op) with h2 | ⟨_, h2⟩ | ⟨h2, h3⟩
      · left; exact h2
      · right; left
        refine ⟨h0, ?_⟩
        rw [h2, h1, List.length_cons]; omega
      · right; left
        subst h2
        refine ⟨h0, ?_⟩
        show (objStep e op).epoch.toInt = _
        rw [h1]; simp

/-- T20 (`obj_init_monotonic_no_resurrection`): (a) once an object is retired (`epoch < 0`, e.g. the
    `-1` tombstone), NO finite sequence of `obj_init` / `obj_revoke_all` transitions can ever produce
    a positive epoch; every non-empty sequence leaves exactly `epoch = -1`, `state = 0`, and no
    capability epoch is ever accepted again. (b) Re-initializing an active object either strictly
    advances `epoch` by one (returning `0`) or, at `INT64_MAX`, retires it (returning `-2`), never
    wrapping to `INT64_MIN`. (c) After any non-empty transition sequence, every capability holding an
    epoch `≤` the pre-sequence epoch (in particular every capability minted before it) is rejected
    by the branchless `cap_check` epoch test of T19. -/
theorem obj_init_monotonic_no_resurrection :
    (∀ (e : ObjEntry64) (ops : List ObjOp), e.epoch.toInt < 0 →
      ¬ ((objRun e ops).epoch.toInt > 0) ∧
      (ops ≠ [] → (objRun e ops).epoch = -1#64 ∧ (objRun e ops).state = 0#16) ∧
      (∀ cep, capEpochAccept cep (objRun e ops).epoch = false)) ∧
    (∀ (e : ObjEntry64) (o : BitVec 32) (k : BitVec 16), e.epoch.toInt > 0 →
      ((objInit e o k).1 = 0#64 ∧ (objInit e o k).2.epoch.toInt = e.epoch.toInt + 1 ∧
         (objInit e o k).2.state = 1#16) ∨
      (e.epoch = OBJ_EPOCH_SAT ∧ (objInit e o k).1 = -2#64 ∧ (objInit e o k).2.epoch = -1#64)) ∧
    (∀ (e : ObjEntry64) (ops : List ObjOp) (cep : BitVec 64), ops ≠ [] →
      cep.toInt ≤ e.epoch.toInt → capEpochAccept cep (objRun e ops).epoch = false) := by
  refine ⟨?_, ?_, ?_⟩
  · intro e ops h
    have ⟨hneg, hne⟩ := objRun_retired ops e h
    refine ⟨by omega, hne, ?_⟩
    intro cep
    cases hacc : capEpochAccept cep (objRun e ops).epoch with
    | false => rfl
    | true =>
      have ⟨heq, hpos⟩ := (capEpochAccept_iff cep _).mp hacc
      rw [heq] at hpos; omega
  · intro e o k hpos
    unfold objInit
    by_cases hsat : e.epoch = OBJ_EPOCH_SAT
    · right
      rw [ite_eq_left (Or.inr hsat)]
      exact ⟨hsat, rfl, rfl⟩
    · left
      have hc : ¬ (e.epoch.toInt < 0 ∨ e.epoch = OBJ_EPOCH_SAT) := by
        intro hc; rcases hc with hc | hc
        · omega
        · exact hsat hc
      rw [ite_eq_right hc]
      exact ⟨rfl, epoch_succ_toInt (by omega) hsat, rfl⟩
  · intro e ops cep hne hle
    cases hacc : capEpochAccept cep (objRun e ops).epoch with
    | false => rfl
    | true =>
      have ⟨heq, hpos⟩ := (capEpochAccept_iff cep _).mp hacc
      rcases objRun_epoch ops e with h1 | ⟨_, h1⟩ | ⟨h1, _⟩
      · rw [heq, h1, toInt_neg_one64] at hpos; omega
      · have hlen : 0 < ops.length := List.length_pos_iff.mpr hne
        rw [heq, h1] at hle; omega
      · exact absurd h1 hne


/-! ### T21: 32-Bit Modular IPC Ring Distance Soundness (`tests/alien_s_os_selftest.aln:393-427`, `ipc_ring_push` / `ipc_ring_pop`) -/

/-- `IpcRingHdr` (`head u32`, `tail u32`, `mask u32`) plus the descriptor slots it indexes; counters
    are raw 32-bit words, so `tail` and `head` wrap across `0xffffffff -> 0`. -/
structure Ring32 (α : Type) where
  head  : BitVec 32
  tail  : BitVec 32
  mask  : BitVec 32
  slots : BitVec 32 → α

/-- Modular occupancy `used = (tail - head) & 0xffffffff`. -/
def ring32Used {α : Type} (r : Ring32 α) : BitVec 32 := r.tail - r.head

/-- Exact model of `ipc_ring_push` past its header-length and descriptor-offset guards: fails closed
    when `used u> mask`; otherwise writes slot `tail & mask` and advances `tail` modulo `2^32`. The
    zero-extended `u32` operands make `u>` an exact natural-number comparison. -/
def ring32Push {α : Type} (r : Ring32 α) (x : α) : Option (Ring32 α) :=
  if r.mask.toNat < (ring32Used r).toNat then none
  else some { r with tail := r.tail + 1#32,
                     slots := fun i => if i = (r.tail &&& r.mask) then x else r.slots i }

/-- Exact model of `ipc_ring_pop`: fails closed when `used = 0` or `used u> mask + 1` (the 64-bit
    `mask + 1` never wraps); otherwise reads slot `head & mask` and advances `head` modulo `2^32`. -/
def ring32Pop {α : Type} (r : Ring32 α) : Option (α × Ring32 α) :=
  if (ring32Used r).toNat = 0 ∨ r.mask.toNat + 1 < (ring32Used r).toNat then none
  else some (r.slots (r.head &&& r.mask), { r with head := r.head + 1#32 })
private theorem used_push_toNat {α : Type} (r : Ring32 α) (hm : r.mask.toNat + 1 < 2 ^ 32)
    (hu : (ring32Used r).toNat ≤ r.mask.toNat) :
    (r.tail + 1#32 - r.head).toNat = (ring32Used r).toNat + 1 := by
  unfold ring32Used at hu ⊢
  have ht := r.tail.isLt
  have hh := r.head.isLt
  have h1 : (1#32).toNat = 1 := rfl
  simp only [BitVec.toNat_sub, BitVec.toNat_add, h1] at hu ⊢
  omega

private theorem used_pop_toNat {α : Type} (r : Ring32 α) (hu : 0 < (ring32Used r).toNat) :
    (r.tail - (r.head + 1#32)).toNat = (ring32Used r).toNat - 1 := by
  unfold ring32Used at hu ⊢
  have ht := r.tail.isLt
  have hh := r.head.isLt
  have h1 : (1#32).toNat = 1 := rfl
  simp only [BitVec.toNat_sub, BitVec.toNat_add, h1] at hu ⊢
  omega

private theorem ring32_live_slot_ne_tail {α : Type} (r : Ring32 α) {k : Nat} (hk : k < 32)
    (hpow : r.mask.toNat + 1 = 2 ^ k) {i : Nat} (hi : i < (ring32Used r).toNat)
    (hu : (ring32Used r).toNat ≤ r.mask.toNat) :
    ((r.head + BitVec.ofNat 32 i) &&& r.mask) ≠ (r.tail &&& r.mask) := by
  intro heq
  have hn := congrArg BitVec.toNat heq
  have hmask : r.mask.toNat = 2 ^ k - 1 := by omega
  rw [BitVec.toNat_and, BitVec.toNat_and, hmask, Nat.and_two_pow_sub_one_eq_mod,
    Nat.and_two_pow_sub_one_eq_mod, BitVec.toNat_add, BitVec.toNat_ofNat] at hn
  have hdvd : 2 ^ k ∣ 2 ^ 32 := Nat.pow_dvd_pow 2 (Nat.le_of_lt hk)
  have ht := r.tail.isLt
  have hh := r.head.isLt
  have hused : (ring32Used r).toNat = (2 ^ 32 - r.head.toNat + r.tail.toNat) % 2 ^ 32 := by
    unfold ring32Used; rw [BitVec.toNat_sub]
  have hi32 : i < 2 ^ 32 := by omega
  have htail : r.tail.toNat = (r.head.toNat + (ring32Used r).toNat) % 2 ^ 32 := by
    rw [hused]; omega
  rw [Nat.mod_eq_of_lt hi32, Nat.mod_mod_of_dvd _ hdvd, htail, Nat.mod_mod_of_dvd _ hdvd] at hn
  have hz := Nat.sub_mod_eq_zero_of_mod_eq hn.symm
  have hsub : r.head.toNat + (ring32Used r).toNat - (r.head.toNat + i) = (ring32Used r).toNat - i := by
    omega
  rw [hsub] at hz
  have hlt : (ring32Used r).toNat - i < 2 ^ k := by omega
  rw [Nat.mod_eq_of_lt hlt] at hz
  omega

/-- T21 (`ipc_ring32_modular_distance_sound`): for every 32-bit `head`/`tail` pair (so INCLUDING
    wraparound across `0xffffffff -> 0`) and every mask `m < 2^32 - 1`: (a) push succeeds iff
    `used ≤ m`, and then `used' = used + 1 ≤ m + 1` with `head`/`mask` unchanged and the item stored
    at `tail & m`; (b) pop succeeds iff `0 < used ≤ m + 1`, and then returns slot `head & m` with
    `used' = used - 1`; (c) any corrupted header with `used > m + 1` (e.g. `head = 5, tail = 2`)
    fails closed on BOTH push and pop; (d) when `m + 1` is a power of two, a push never overwrites
    any of the `used` live slots `(head + i) & m`, so wrapped FIFO contents are preserved. -/
theorem ipc_ring32_modular_distance_sound {α : Type} (r : Ring32 α) (x : α)
    (hm : r.mask.toNat < 2 ^ 32 - 1) :
    ((ring32Push r x).isSome = true ↔ (ring32Used r).toNat ≤ r.mask.toNat) ∧
    (∀ r', ring32Push r x = some r' →
       (ring32Used r').toNat = (ring32Used r).toNat + 1 ∧
       (ring32Used r').toNat ≤ r.mask.toNat + 1 ∧
       r'.head = r.head ∧ r'.mask = r.mask ∧ r'.tail = r.tail + 1#32 ∧
       r'.slots (r.tail &&& r.mask) = x) ∧
    ((ring32Pop r).isSome = true ↔
       (0 < (ring32Used r).toNat ∧ (ring32Used r).toNat ≤ r.mask.toNat + 1)) ∧
    (∀ v r', ring32Pop r = some (v, r') →
       v = r.slots (r.head &&& r.mask) ∧
       (ring32Used r').toNat = (ring32Used r).toNat - 1 ∧
       r'.tail = r.tail ∧ r'.mask = r.mask ∧ r'.slots = r.slots ∧ r'.head = r.head + 1#32) ∧
    (r.mask.toNat + 1 < (ring32Used r).toNat → ring32Push r x = none ∧ ring32Pop r = none) ∧
    (∀ k, k < 32 → r.mask.toNat + 1 = 2 ^ k → ∀ r', ring32Push r x = some r' →
       ∀ i, i < (ring32Used r).toNat →
         r'.slots ((r.head + BitVec.ofNat 32 i) &&& r.mask) =
           r.slots ((r.head + BitVec.ofNat 32 i) &&& r.mask)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ring32Push
    by_cases h : r.mask.toNat < (ring32Used r).toNat
    · rw [ite_eq_left h]; simp only [Option.isSome_none, Bool.false_eq_true, false_iff]; omega
    · rw [ite_eq_right h]; simp only [Option.isSome_some, true_iff]; omega
  · intro r' hp
    unfold ring32Push at hp
    by_cases h : r.mask.toNat < (ring32Used r).toNat
    · rw [ite_eq_left h] at hp; cases hp
    · rw [ite_eq_right h] at hp
      cases hp
      have hu := used_push_toNat r (by omega) (by omega)
      refine ⟨hu, ?_, rfl, rfl, rfl, ?_⟩
      · show (r.tail + 1#32 - r.head).toNat ≤ r.mask.toNat + 1
        omega
      show (if (r.tail &&& r.mask) = (r.tail &&& r.mask) then x else r.slots _) = x
      rw [ite_eq_left rfl]
  · unfold ring32Pop
    by_cases h : (ring32Used r).toNat = 0 ∨ r.mask.toNat + 1 < (ring32Used r).toNat
    · rw [ite_eq_left h]; simp only [Option.isSome_none, Bool.false_eq_true, false_iff]; omega
    · rw [ite_eq_right h]; simp only [Option.isSome_some, true_iff]; omega
  · intro v r' hp
    unfold ring32Pop at hp
    by_cases h : (ring32Used r).toNat = 0 ∨ r.mask.toNat + 1 < (ring32Used r).toNat
    · rw [ite_eq_left h] at hp; cases hp
    · rw [ite_eq_right h] at hp
      cases hp
      exact ⟨rfl, used_pop_toNat r (by omega), rfl, rfl, rfl, rfl⟩
  · intro hc
    unfold ring32Push ring32Pop
    rw [ite_eq_left (by omega), ite_eq_left (Or.inr hc)]
    exact ⟨rfl, rfl⟩
  · intro k hk hpow r' hp i hi
    unfold ring32Push at hp
    by_cases h : r.mask.toNat < (ring32Used r).toNat
    · rw [ite_eq_left h] at hp; cases hp
    · rw [ite_eq_right h] at hp
      cases hp
      have hne := ring32_live_slot_ne_tail r hk hpow hi (by omega)
      show (if ((r.head + BitVec.ofNat 32 i) &&& r.mask) = (r.tail &&& r.mask) then x else _) = _
      rw [ite_eq_right hne]


/-! ### T22: Staged Transfer Sequence Reservation, Quarantine & Commit-Time `SEND` Recheck (`lib/os_ref_ipc.aln:203-339`) -/

/-- `os-ctr-max` (`2^52 - 1`), the JSON-safe ceiling of the reference kernel's `next_ipc` counter. -/
def IPC_SEQ_MAX : Nat := 4503599627370495

/-- A staged reservation (`ipc_reserve_move`): unique transfer id, frame, destination and the
    sender slot whose `SEND` right `commit-err` rechecks at commit time. -/
structure XferRes where
  xid  : Nat
  fid  : Nat
  dst  : Nat
  slot : Nat
  deriving DecidableEq

/-- A receiver-queue entry; `origin = some xid` marks a staged commit, `none` a direct move. -/
structure IpcQEntry where
  seq    : Nat
  fid    : Nat
  dst    : Nat
  origin : Option Nat
  deriving DecidableEq

/-- Ghost audit events: the unbounded chronological projection of `ref-audit` lines (the
    reference kernel itself keeps only the newest 64). -/
inductive IpcAuditEv where
  | move (fid seq : Nat)
  | reserve (xid : Nat)
  | commit (xid seq : Nat)
  | quarantine (xid : Nat)
  | abort (xid : Nat)
  deriving DecidableEq

/-- Projection of the reference-kernel IPC state onto sequence numbering and staged transfers.
    `sendOk` projects durable SEND slots (one-shot consumption is outside this model).
    Destination keys stand for fixed channel/epoch and domain/generation bindings; `dstOk`
    is their current receive availability. The caller's authorization and per-call slot
    selection are checked outside the projection. -/
structure StagedState where
  nextIpc   : Nat
  nextXid   : Nat
  xfers     : List XferRes
  queue     : List IpcQEntry
  sendOk    : Nat → Bool
  sendRetired : Nat → Bool
  dstOk     : Nat → Bool
  reclaimed : List Nat
  audit     : List IpcAuditEv

/-- Exact model of `send-seq-room-p`: admit a new send or reservation only while
    `next_ipc + |xfers| < os-ctr-max`, so every outstanding reservation keeps one sequence number. -/
def stagedSeqRoom (s : StagedState) : Bool := decide (s.nextIpc + s.xfers.length < IPC_SEQ_MAX)

/-- `xfer-check` lookup of a reservation by id. -/
def stagedFindXfer (s : StagedState) (xid : Nat) : Option XferRes :=
  s.xfers.find? (fun y => y.xid == xid)

/-- `ci/drop-xfer`: remove the reservation with id `xid`. -/
def stagedDropXfer (xs : List XferRes) (xid : Nat) : List XferRes :=
  xs.filter (fun y => y.xid != xid)

/-- Sequence numbers issued so far, in audit order (direct moves and staged commits). -/
def auditSeqs : List IpcAuditEv → List Nat
  | [] => []
  | .move _ q :: t => q :: auditSeqs t
  | .commit _ q :: t => q :: auditSeqs t
  | _ :: t => auditSeqs t

/-- Projected IPC operations. `revokeSend` covers every event that makes `commit-err` reject the
    sender slot (slot or ancestor revocation, retirement, eviction, rights loss). `grantSend`
    projects an authorized fresh mint, not an activation of an old slot. `revokeDst` loses
    receive authority for this binding, and `restoreDst` models an authorized restore on a
    still-live binding. A new domain generation or channel epoch would be a different key. -/
inductive StagedOp where
  | sendMove (fid dst slot : Nat)
  | reserve (fid dst slot : Nat) (effectRoom : Bool)
  | commit (xid : Nat) (effectRoom : Bool)
  | abort (xid : Nat)
  | recv (dst : Nat)
  | revokeSend (slot : Nat)
  | grantSend (slot : Nat)
  | revokeDst (dst : Nat)
  | restoreDst (dst : Nat)

/-- Project the SDK's fresh `next_cap` allocation onto the sender-slot view. Check freshness
    explicitly so even an arbitrary projected state with pending transfers cannot revive a slot. -/
def stagedGrantFresh (s : StagedState) (slot : Nat) : Bool :=
  !s.sendOk slot && !s.sendRetired slot && !(s.xfers.any (fun x => x.slot == slot))

/-- Exact model of `ipc-commit-detach` + `commit-transfer` for a found reservation: fail without
    mutation when the effect queue is full; when `commit-err` passes, deliver with
    `seq := next_ipc` (failing only if `next_ipc ≥ os-ctr-max`); otherwise quarantine the frame
    into kernel custody WITHOUT consuming a sequence number. -/
def stagedCommitFor (s : StagedState) (x : XferRes) (effectRoom : Bool) : Bool × StagedState :=
  if !effectRoom then (false, s)
  else if s.sendOk x.slot && s.dstOk x.dst then
    if decide (IPC_SEQ_MAX ≤ s.nextIpc) then (false, s)
    else (true, { s with xfers := stagedDropXfer s.xfers x.xid,
                         queue := s.queue ++ [{ seq := s.nextIpc, fid := x.fid, dst := x.dst, origin := some x.xid }],
                         nextIpc := s.nextIpc + 1,
                         audit := s.audit ++ [.commit x.xid s.nextIpc] })
  else (true, { s with xfers := stagedDropXfer s.xfers x.xid, reclaimed := x.fid :: s.reclaimed,
                       audit := s.audit ++ [.quarantine x.xid] })

/-- Exact model of `ipc-abort-move` for a found reservation: release it without a sequence number. -/
def stagedAbortFor (s : StagedState) (x : XferRes) : Bool × StagedState :=
  (true, { s with xfers := stagedDropXfer s.xfers x.xid, audit := s.audit ++ [.abort x.xid] })

/-- One projected IPC transition (`ipc-send-move`, `ipc-reserve-move`, `ipc-commit-detach`,
    `ipc-abort-move`, `ipc-recv`, and authority changes); every rejection returns `s` unchanged. -/
def stagedStep (s : StagedState) : StagedOp → Bool × StagedState
  | .sendMove fid dst slot =>
    if s.sendOk slot && s.dstOk dst && stagedSeqRoom s then
      (true, { s with queue := s.queue ++ [{ seq := s.nextIpc, fid := fid, dst := dst, origin := none }],
                      nextIpc := s.nextIpc + 1, audit := s.audit ++ [.move fid s.nextIpc] })
    else (false, s)
  | .reserve fid dst slot effectRoom =>
    if s.sendOk slot && s.dstOk dst && effectRoom && stagedSeqRoom s then
      (true, { s with xfers := s.xfers ++ [{ xid := s.nextXid, fid := fid, dst := dst, slot := slot }],
                      nextXid := s.nextXid + 1, audit := s.audit ++ [.reserve s.nextXid] })
    else (false, s)
  | .commit xid effectRoom =>
    match stagedFindXfer s xid with
    | none => (false, s)
    | some x => stagedCommitFor s x effectRoom
  | .abort xid =>
    match stagedFindXfer s xid with
    | none => (false, s)
    | some x => stagedAbortFor s x
  | .recv dst =>
    if s.dstOk dst then (true, { s with queue := s.queue.eraseP (fun e => e.dst == dst) }) else (false, s)
  | .revokeSend slot =>
    (true, { s with sendOk := fun k => if k = slot then false else s.sendOk k,
                    sendRetired := fun k => if k = slot then true else s.sendRetired k })
  | .grantSend slot =>
    if stagedGrantFresh s slot then (true, { s with sendOk := fun k => if k = slot then true else s.sendOk k })
    else (false, s)
  | .revokeDst dst => (true, { s with dstOk := fun d => if d = dst then false else s.dstOk d })
  | .restoreDst dst => (true, { s with dstOk := fun d => if d = dst then true else s.dstOk d })

/-- Apply a finite sequence of projected IPC transitions in order. -/
def stagedRun (s : StagedState) (ops : List StagedOp) : StagedState :=
  ops.foldl (fun st op => (stagedStep st op).2) s

/-- Empty IPC state at boot. -/
def stagedInit (sendOk dstOk : Nat → Bool) : StagedState :=
  { nextIpc := 0, nextXid := 0, xfers := [], queue := [], sendOk := sendOk, sendRetired := fun _ => false,
    dstOk := dstOk, reclaimed := [], audit := [] }

/-- Staged-transfer invariant: sequence headroom covers every reservation, issued sequence numbers
    (queue and audit) are strictly increasing and below `next_ipc`, reservation ids are strictly
    increasing and below `next_xid`, and no pending reservation has been delivered. -/
structure StagedInv (s : StagedState) : Prop where
  room      : s.nextIpc + s.xfers.length ≤ IPC_SEQ_MAX
  qSorted   : s.queue.Pairwise (fun a b => a.seq < b.seq)
  qBelow    : ∀ e ∈ s.queue, e.seq < s.nextIpc
  aSorted   : (auditSeqs s.audit).Pairwise (· < ·)
  aBelow    : ∀ q ∈ auditSeqs s.audit, q < s.nextIpc
  xSorted   : s.xfers.Pairwise (fun a b => a.xid < b.xid)
  xBelow    : ∀ y ∈ s.xfers, y.xid < s.nextXid
  cBelow    : ∀ xid q, IpcAuditEv.commit xid q ∈ s.audit → xid < s.nextXid
  oBelow    : ∀ e ∈ s.queue, ∀ xid, e.origin = some xid → xid < s.nextXid
  pendClean : ∀ y ∈ s.xfers, (∀ q, IpcAuditEv.commit y.xid q ∉ s.audit) ∧
                (∀ e ∈ s.queue, e.origin ≠ some y.xid)

/-- Trace predicate for T22(b) and T26: reservation `x` is still pending without its original
    SEND slot or already resolved (its id is never reissued), and has never been delivered.
    Temporary destination denial alone does not imply this predicate. -/
def NeverDelivered (x : XferRes) (s : StagedState) : Prop :=
  StagedInv s ∧ x.xid < s.nextXid ∧ (∀ q, IpcAuditEv.commit x.xid q ∉ s.audit) ∧
    (∀ e ∈ s.queue, e.origin ≠ some x.xid) ∧
    ((x ∈ s.xfers ∧ s.sendOk x.slot = false) ∨ ∀ y ∈ s.xfers, y.xid ≠ x.xid)

private theorem auditSeqs_append (a b : List IpcAuditEv) :
    auditSeqs (a ++ b) = auditSeqs a ++ auditSeqs b := by
  induction a with
  | nil => rfl
  | cons ev t ih =>
    cases ev <;> simp only [List.cons_append, auditSeqs, ih]

private theorem seq_append_sorted {l : List Nat} {n : Nat} (hs : l.Pairwise (· < ·)) (hb : ∀ q ∈ l, q < n) :
    (l ++ [n]).Pairwise (· < ·) := by
  rw [List.pairwise_append]
  refine ⟨hs, List.pairwise_singleton _ _, ?_⟩
  intro a ha b hb'
  rw [List.mem_singleton] at hb'
  subst hb'; exact hb a ha

private theorem queue_append_sorted {q : List IpcQEntry} {e : IpcQEntry}
    (hs : q.Pairwise (fun a b => a.seq < b.seq)) (hb : ∀ x ∈ q, x.seq < e.seq) :
    (q ++ [e]).Pairwise (fun a b => a.seq < b.seq) := by
  rw [List.pairwise_append]
  refine ⟨hs, List.pairwise_singleton _ _, ?_⟩
  intro a ha b hb'
  rw [List.mem_singleton] at hb'
  subst hb'; exact hb a ha

private theorem drop_mem {xs : List XferRes} {xid : Nat} {y : XferRes} :
    y ∈ stagedDropXfer xs xid ↔ y ∈ xs ∧ y.xid ≠ xid := by
  unfold stagedDropXfer
  rw [List.mem_filter]
  simp

private theorem drop_len_lt {xs : List XferRes} {x : XferRes} (hx : x ∈ xs) :
    (stagedDropXfer xs x.xid).length < xs.length := by
  unfold stagedDropXfer
  rw [List.length_filter_lt_length_iff_exists]
  exact ⟨x, hx, by simp⟩

private theorem drop_sublist (xs : List XferRes) (xid : Nat) : (stagedDropXfer xs xid).Sublist xs :=
  List.filter_sublist

private theorem find_mem {s : StagedState} {xid : Nat} {x : XferRes} (h : stagedFindXfer s xid = some x) :
    x ∈ s.xfers ∧ x.xid = xid := by
  unfold stagedFindXfer at h
  exact ⟨List.mem_of_find?_eq_some h, by simpa using List.find?_some h⟩

private theorem xid_unique {l : List XferRes} (hs : l.Pairwise (fun a b => a.xid < b.xid))
    {x y : XferRes} (hx : x ∈ l) (hy : y ∈ l) (he : x.xid = y.xid) : x = y := by
  induction l with
  | nil => cases hx
  | cons a t ih =>
    rw [List.pairwise_cons] at hs
    rcases List.mem_cons.mp hx with hxa | hxt <;> rcases List.mem_cons.mp hy with hya | hyt
    · rw [hxa, hya]
    · have := hs.1 y hyt; rw [← hxa] at this; omega
    · have := hs.1 x hxt; rw [← hya] at this; omega
    · exact ih hs.2 hxt hyt

private theorem find_of_mem {s : StagedState} (hs : s.xfers.Pairwise (fun a b => a.xid < b.xid))
    {x : XferRes} (hx : x ∈ s.xfers) : stagedFindXfer s x.xid = some x := by
  cases h : stagedFindXfer s x.xid with
  | none =>
    unfold stagedFindXfer at h
    rw [List.find?_eq_none] at h
    exact absurd (by simp) (h x hx)
  | some y =>
    have ⟨hy, hyx⟩ := find_mem h
    rw [xid_unique hs hy hx hyx]

private theorem inv_sendMove {s : StagedState} (h : StagedInv s) (fid dst slot : Nat) :
    StagedInv (stagedStep s (.sendMove fid dst slot)).2 := by
  show StagedInv (if s.sendOk slot && s.dstOk dst && stagedSeqRoom s then _ else (false, s)).2
  by_cases hc : (s.sendOk slot && s.dstOk dst && stagedSeqRoom s) = true
  · rw [ite_eq_left hc]
    have hroom : s.nextIpc + s.xfers.length < IPC_SEQ_MAX := by
      simp only [stagedSeqRoom, Bool.and_eq_true, decide_eq_true_eq] at hc; exact hc.2
    refine ⟨?_, ?_, ?_, ?_, ?_, h.xSorted, h.xBelow, ?_, ?_, ?_⟩
    · show s.nextIpc + 1 + s.xfers.length ≤ IPC_SEQ_MAX; omega
    · exact queue_append_sorted h.qSorted (fun e he => h.qBelow e he)
    · intro e he
      rcases List.mem_append.mp he with he | he
      · have := h.qBelow e he; show e.seq < s.nextIpc + 1; omega
      · rw [List.mem_singleton] at he; subst he; show s.nextIpc < s.nextIpc + 1; omega
    · show (auditSeqs (s.audit ++ [.move fid s.nextIpc])).Pairwise (· < ·)
      rw [auditSeqs_append]
      exact seq_append_sorted h.aSorted h.aBelow
    · intro q hq
      change q ∈ auditSeqs (s.audit ++ [.move fid s.nextIpc]) at hq
      rw [auditSeqs_append] at hq
      rcases List.mem_append.mp hq with hq | hq
      · have := h.aBelow q hq; show q < s.nextIpc + 1; omega
      · simp only [auditSeqs, List.mem_singleton] at hq; show q < s.nextIpc + 1; omega
    · intro xid q hq
      rcases List.mem_append.mp hq with hq | hq
      · exact h.cBelow xid q hq
      · simp at hq
    · intro e he xid ho
      rcases List.mem_append.mp he with he | he
      · exact h.oBelow e he xid ho
      · rw [List.mem_singleton] at he; subst he; cases ho
    · intro y hy
      have ⟨h1, h2⟩ := h.pendClean y hy
      refine ⟨?_, ?_⟩
      · intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact h1 q hq
        · simp at hq
      · intro e he
        rcases List.mem_append.mp he with he | he
        · exact h2 e he
        · rw [List.mem_singleton] at he; subst he; simp
  · rw [ite_eq_right hc]; exact h

private theorem inv_reserve {s : StagedState} (h : StagedInv s) (fid dst slot : Nat) (er : Bool) :
    StagedInv (stagedStep s (.reserve fid dst slot er)).2 := by
  show StagedInv (if s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s then _ else (false, s)).2
  by_cases hc : (s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s) = true
  · rw [ite_eq_left hc]
    have hroom : s.nextIpc + s.xfers.length < IPC_SEQ_MAX := by
      simp only [stagedSeqRoom, Bool.and_eq_true, decide_eq_true_eq] at hc; exact hc.2
    refine ⟨?_, h.qSorted, h.qBelow, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · show s.nextIpc + (s.xfers ++ [_]).length ≤ IPC_SEQ_MAX
      rw [List.length_append, List.length_singleton]; omega
    · show (auditSeqs (s.audit ++ [.reserve s.nextXid])).Pairwise (· < ·)
      rw [auditSeqs_append]; simp only [auditSeqs, List.append_nil]; exact h.aSorted
    · intro q hq
      change q ∈ auditSeqs (s.audit ++ [.reserve s.nextXid]) at hq
      rw [auditSeqs_append] at hq; simp only [auditSeqs, List.append_nil] at hq
      exact h.aBelow q hq
    · show (s.xfers ++ [_]).Pairwise _
      rw [List.pairwise_append]
      refine ⟨h.xSorted, List.pairwise_singleton _ _, ?_⟩
      intro a ha b hb
      rw [List.mem_singleton] at hb; subst hb; exact h.xBelow a ha
    · intro y hy
      rcases List.mem_append.mp hy with hy | hy
      · have := h.xBelow y hy; show y.xid < s.nextXid + 1; omega
      · rw [List.mem_singleton] at hy; subst hy; show s.nextXid < s.nextXid + 1; omega
    · intro xid q hq
      rcases List.mem_append.mp hq with hq | hq
      · have := h.cBelow xid q hq; show xid < s.nextXid + 1; omega
      · simp at hq
    · intro e he xid ho
      have := h.oBelow e he xid ho; show xid < s.nextXid + 1; omega
    · intro y hy
      rcases List.mem_append.mp hy with hy | hy
      · have ⟨h1, h2⟩ := h.pendClean y hy
        refine ⟨?_, h2⟩
        intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact h1 q hq
        · simp at hq
      · rw [List.mem_singleton] at hy; subst hy
        refine ⟨?_, ?_⟩
        · intro q hq
          rcases List.mem_append.mp hq with hq | hq
          · have := h.cBelow _ q hq; simp at this
          · simp at hq
        · intro e he ho
          have := h.oBelow e he _ ho; simp at this
  · rw [ite_eq_right hc]; exact h

/-- Shared preservation for every reservation-dropping outcome that appends a non-sequence audit event. -/
private theorem inv_drop_resolve {s : StagedState} (h : StagedInv s) {x : XferRes} (hx : x ∈ s.xfers)
    (ev : IpcAuditEv) (hev : auditSeqs [ev] = []) (hevc : ∀ xid q, ev ≠ .commit xid q)
    (rec : List Nat) :
    StagedInv { s with xfers := stagedDropXfer s.xfers x.xid, reclaimed := rec, audit := s.audit ++ [ev] } := by
  refine ⟨?_, h.qSorted, h.qBelow, ?_, ?_, ?_, ?_, ?_, h.oBelow, ?_⟩
  · have := drop_len_lt hx; have := h.room
    show s.nextIpc + (stagedDropXfer s.xfers x.xid).length ≤ IPC_SEQ_MAX; omega
  · show (auditSeqs (s.audit ++ [ev])).Pairwise (· < ·)
    rw [auditSeqs_append, hev, List.append_nil]; exact h.aSorted
  · intro q hq
    change q ∈ auditSeqs (s.audit ++ [ev]) at hq
    rw [auditSeqs_append, hev, List.append_nil] at hq
    exact h.aBelow q hq
  · exact h.xSorted.sublist (drop_sublist _ _)
  · intro y hy; exact h.xBelow y (drop_mem.mp hy).1
  · intro xid q hq
    rcases List.mem_append.mp hq with hq | hq
    · exact h.cBelow xid q hq
    · rw [List.mem_singleton] at hq; exact absurd hq.symm (hevc xid q)
  · intro y hy
    have ⟨hy1, _⟩ := drop_mem.mp hy
    have ⟨h1, h2⟩ := h.pendClean y hy1
    refine ⟨?_, h2⟩
    intro q hq
    rcases List.mem_append.mp hq with hq | hq
    · exact h1 q hq
    · rw [List.mem_singleton] at hq; exact hevc _ _ hq.symm

private theorem inv_commitFor {s : StagedState} (h : StagedInv s) {x : XferRes} (hx : x ∈ s.xfers) (er : Bool) :
    StagedInv (stagedCommitFor s x er).2 := by
  unfold stagedCommitFor
  by_cases her : (!er) = true
  · rw [ite_eq_left her]; exact h
  · rw [ite_eq_right her]
    by_cases hok : (s.sendOk x.slot && s.dstOk x.dst) = true
    · rw [ite_eq_left hok]
      by_cases hmax : IPC_SEQ_MAX ≤ s.nextIpc
      · rw [ite_eq_left (decide_eq_true hmax)]; exact h
      · rw [ite_eq_right (by simpa using hmax)]
        have hlt := drop_len_lt hx
        have hxb := h.xBelow x hx
        refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
        · have := h.room
          show s.nextIpc + 1 + (stagedDropXfer s.xfers x.xid).length ≤ IPC_SEQ_MAX; omega
        · exact queue_append_sorted h.qSorted (fun e he => h.qBelow e he)
        · intro e he
          rcases List.mem_append.mp he with he | he
          · have := h.qBelow e he; show e.seq < s.nextIpc + 1; omega
          · rw [List.mem_singleton] at he; subst he; show s.nextIpc < s.nextIpc + 1; omega
        · show (auditSeqs (s.audit ++ [.commit x.xid s.nextIpc])).Pairwise (· < ·)
          rw [auditSeqs_append]
          exact seq_append_sorted h.aSorted h.aBelow
        · intro q hq
          change q ∈ auditSeqs (s.audit ++ [.commit x.xid s.nextIpc]) at hq
          rw [auditSeqs_append] at hq
          rcases List.mem_append.mp hq with hq | hq
          · have := h.aBelow q hq; show q < s.nextIpc + 1; omega
          · simp only [auditSeqs, List.mem_singleton] at hq; show q < s.nextIpc + 1; omega
        · exact h.xSorted.sublist (drop_sublist _ _)
        · intro y hy; exact h.xBelow y (drop_mem.mp hy).1
        · intro xid q hq
          rcases List.mem_append.mp hq with hq | hq
          · exact h.cBelow xid q hq
          · rw [List.mem_singleton] at hq; injection hq with h1 _; rw [h1]; exact hxb
        · intro e he xid ho
          rcases List.mem_append.mp he with he | he
          · exact h.oBelow e he xid ho
          · rw [List.mem_singleton] at he; subst he; injection ho with h1; rw [← h1]; exact hxb
        · intro y hy
          have ⟨hy1, hy2⟩ := drop_mem.mp hy
          have ⟨h1, h2⟩ := h.pendClean y hy1
          refine ⟨?_, ?_⟩
          · intro q hq
            rcases List.mem_append.mp hq with hq | hq
            · exact h1 q hq
            · rw [List.mem_singleton] at hq; injection hq with h3 _; exact hy2 h3
          · intro e he
            rcases List.mem_append.mp he with he | he
            · exact h2 e he
            · rw [List.mem_singleton] at he; subst he
              intro ho; injection ho with h3; exact hy2 h3.symm
    · rw [ite_eq_right hok]
      exact inv_drop_resolve h hx (.quarantine x.xid) rfl (fun _ _ hc => by cases hc) _

private theorem stagedStep_inv {s : StagedState} (h : StagedInv s) (op : StagedOp) :
    StagedInv (stagedStep s op).2 := by
  cases op with
  | sendMove fid dst slot => exact inv_sendMove h fid dst slot
  | reserve fid dst slot er => exact inv_reserve h fid dst slot er
  | commit xid er =>
    show StagedInv (match stagedFindXfer s xid with
      | none => (false, s) | some x => stagedCommitFor s x er).2
    cases hf : stagedFindXfer s xid with
    | none => exact h
    | some x =>
      have ⟨hx, _⟩ := find_mem hf
      exact inv_commitFor h hx er
  | abort xid =>
    show StagedInv (match stagedFindXfer s xid with
      | none => (false, s) | some x => stagedAbortFor s x).2
    cases hf : stagedFindXfer s xid with
    | none => exact h
    | some x =>
      have ⟨hx, _⟩ := find_mem hf
      exact inv_drop_resolve h hx (.abort x.xid) rfl (fun _ _ hc => by cases hc) s.reclaimed
  | recv dst =>
    simp only [stagedStep]
    split
    next =>
      have hsub : (s.queue.eraseP (fun e => e.dst == dst)).Sublist s.queue := List.eraseP_sublist
      refine ⟨h.room, h.qSorted.sublist hsub, fun e he => h.qBelow e (hsub.subset he), h.aSorted, h.aBelow,
        h.xSorted, h.xBelow, h.cBelow, fun e he => h.oBelow e (hsub.subset he), ?_⟩
      intro y hy
      have ⟨h1, h2⟩ := h.pendClean y hy
      exact ⟨h1, fun e he => h2 e (hsub.subset he)⟩
    next => exact h
  | grantSend slot =>
    simp only [stagedStep]
    split
    next => exact ⟨h.room, h.qSorted, h.qBelow, h.aSorted, h.aBelow, h.xSorted, h.xBelow,
      h.cBelow, h.oBelow, h.pendClean⟩
    next => exact h
  | revokeDst _ | restoreDst _ | revokeSend _ =>
    exact ⟨h.room, h.qSorted, h.qBelow, h.aSorted, h.aBelow, h.xSorted, h.xBelow, h.cBelow, h.oBelow,
      h.pendClean⟩

private theorem staged_grant_not_pending {s : StagedState} {slot : Nat} {x : XferRes}
    (hg : stagedGrantFresh s slot = true) (hx : x ∈ s.xfers) : x.slot ≠ slot := by
  simp only [stagedGrantFresh, Bool.and_eq_true, Bool.not_eq_true', List.any_eq_false] at hg
  exact fun he => by simpa [he] using hg.2 x hx

private theorem nd_resolved_of_drop {x y : XferRes} {xs : List XferRes} (hy : y.xid = x.xid) :
    ∀ z ∈ stagedDropXfer xs y.xid, z.xid ≠ x.xid := by
  intro z hz; have := (drop_mem.mp hz).2; rw [hy] at this; exact this

private theorem nd_commitFor {x : XferRes} {s : StagedState} (h : NeverDelivered x s) {y : XferRes}
    (hy : y ∈ s.xfers) (er : Bool) : NeverDelivered x (stagedCommitFor s y er).2 := by
  have ⟨hinv, hlt, hnc, hno, hpend⟩ := h
  have hinv' := inv_commitFor hinv hy er
  unfold stagedCommitFor at hinv' ⊢
  by_cases her : (!er) = true
  · rw [ite_eq_left her]; exact h
  · rw [ite_eq_right her] at hinv' ⊢
    by_cases hok : (s.sendOk y.slot && s.dstOk y.dst) = true
    · rw [ite_eq_left hok] at hinv' ⊢
      by_cases hmax : IPC_SEQ_MAX ≤ s.nextIpc
      · rw [ite_eq_left (decide_eq_true hmax)]; exact h
      · rw [ite_eq_right (by simpa using hmax)] at hinv' ⊢
        have hne : y.xid ≠ x.xid := by
          intro he
          rcases hpend with ⟨hx, hso⟩ | hall
          · have := xid_unique hinv.xSorted hy hx he
            subst this
            simp [hso] at hok
          · exact hall y hy he
        refine ⟨hinv', hlt, ?_, ?_, ?_⟩
        · intro q hq
          rcases List.mem_append.mp hq with hq | hq
          · exact hnc q hq
          · rw [List.mem_singleton] at hq; injection hq with h1 _; exact hne h1.symm
        · intro e he
          rcases List.mem_append.mp he with he | he
          · exact hno e he
          · rw [List.mem_singleton] at he; subst he
            intro ho; injection ho with h1; exact hne h1
        · rcases hpend with ⟨hx, hso⟩ | hall
          · left; exact ⟨drop_mem.mpr ⟨hx, fun h => hne h.symm⟩, hso⟩
          · right; intro z hz; exact hall z (drop_mem.mp hz).1
    · rw [ite_eq_right hok] at hinv' ⊢
      refine ⟨hinv', hlt, ?_, hno, ?_⟩
      · intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact hnc q hq
        · simp at hq
      · by_cases he : y.xid = x.xid
        · right; exact nd_resolved_of_drop he
        · rcases hpend with ⟨hx, hso⟩ | hall
          · left; exact ⟨drop_mem.mpr ⟨hx, fun h => he h.symm⟩, hso⟩
          · right; intro z hz; exact hall z (drop_mem.mp hz).1

private theorem nd_step {x : XferRes} {s : StagedState} (h : NeverDelivered x s) (op : StagedOp) :
    NeverDelivered x (stagedStep s op).2 := by
  have ⟨hinv, hlt, hnc, hno, hpend⟩ := h
  have hinv' := stagedStep_inv hinv op
  cases op with
  | sendMove fid dst slot =>
    change StagedInv (if s.sendOk slot && s.dstOk dst && stagedSeqRoom s then _ else (false, s)).2 at hinv'
    show NeverDelivered x (if s.sendOk slot && s.dstOk dst && stagedSeqRoom s then _ else (false, s)).2
    by_cases hc : (s.sendOk slot && s.dstOk dst && stagedSeqRoom s) = true
    · rw [ite_eq_left hc] at hinv' ⊢
      refine ⟨hinv', hlt, ?_, ?_, hpend⟩
      · intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact hnc q hq
        · simp at hq
      · intro e he
        rcases List.mem_append.mp he with he | he
        · exact hno e he
        · rw [List.mem_singleton] at he; subst he; simp
    · rw [ite_eq_right hc]; exact h
  | reserve fid dst slot er =>
    change StagedInv (if s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s then _ else (false, s)).2 at hinv'
    show NeverDelivered x (if s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s then _ else (false, s)).2
    by_cases hc : (s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s) = true
    · rw [ite_eq_left hc] at hinv' ⊢
      refine ⟨hinv', ?_, ?_, hno, ?_⟩
      · show x.xid < s.nextXid + 1; omega
      · intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact hnc q hq
        · simp at hq
      · rcases hpend with ⟨hx, hso⟩ | hall
        · left; exact ⟨List.mem_append.mpr (Or.inl hx), hso⟩
        · right; intro z hz
          rcases List.mem_append.mp hz with hz | hz
          · exact hall z hz
          · rw [List.mem_singleton] at hz; subst hz; show s.nextXid ≠ x.xid; omega
    · rw [ite_eq_right hc]; exact h
  | commit xid er =>
    show NeverDelivered x (match stagedFindXfer s xid with
      | none => (false, s) | some y => stagedCommitFor s y er).2
    cases hf : stagedFindXfer s xid with
    | none => exact h
    | some y => exact nd_commitFor h (find_mem hf).1 er
  | abort xid =>
    change StagedInv (match stagedFindXfer s xid with
      | none => (false, s) | some y => stagedAbortFor s y).2 at hinv'
    show NeverDelivered x (match stagedFindXfer s xid with
      | none => (false, s) | some y => stagedAbortFor s y).2
    cases hf : stagedFindXfer s xid with
    | none => exact h
    | some y =>
      rw [hf] at hinv'
      refine ⟨hinv', hlt, ?_, hno, ?_⟩
      · intro q hq
        rcases List.mem_append.mp hq with hq | hq
        · exact hnc q hq
        · simp at hq
      · by_cases he : y.xid = x.xid
        · right; exact nd_resolved_of_drop he
        · rcases hpend with ⟨hx, hso⟩ | hall
          · left; exact ⟨drop_mem.mpr ⟨hx, fun h => he h.symm⟩, hso⟩
          · right; intro z hz; exact hall z (drop_mem.mp hz).1
  | recv dst =>
    simp only [stagedStep] at hinv' ⊢
    by_cases hd : s.dstOk dst = true
    · rw [ite_eq_left hd] at hinv' ⊢
      have hsub : (s.queue.eraseP (fun e => e.dst == dst)).Sublist s.queue := List.eraseP_sublist
      exact ⟨hinv', hlt, hnc, fun e he => hno e (hsub.subset he), hpend⟩
    · rw [ite_eq_right hd]; exact h
  | revokeSend slot =>
    refine ⟨hinv', hlt, hnc, hno, hpend.imp ?_ id⟩
    intro ⟨hx, hso⟩
    refine ⟨hx, ?_⟩
    change (if x.slot = slot then false else s.sendOk x.slot) = false
    by_cases hs : x.slot = slot <;> simp [hs, hso]
  | grantSend slot =>
    simp only [stagedStep] at hinv' ⊢
    by_cases hg : stagedGrantFresh s slot = true
    · rw [ite_eq_left hg] at hinv' ⊢
      refine ⟨hinv', hlt, hnc, hno, hpend.imp ?_ id⟩
      intro ⟨hx, hso⟩
      refine ⟨hx, ?_⟩
      change (if x.slot = slot then true else s.sendOk x.slot) = false
      rw [ite_eq_right (staged_grant_not_pending hg hx), hso]
    · rw [ite_eq_right hg]; exact h
  | revokeDst _ | restoreDst _ => exact ⟨hinv', hlt, hnc, hno, hpend⟩

private theorem nd_run {x : XferRes} (ops : List StagedOp) :
    ∀ s, NeverDelivered x s → NeverDelivered x (stagedRun s ops) := by
  induction ops with
  | nil => intro s h; exact h
  | cons op rest ih => intro s h; exact ih _ (nd_step h op)

private theorem stagedInit_inv (sendOk dstOk : Nat → Bool) : StagedInv (stagedInit sendOk dstOk) := by
  refine ⟨Nat.zero_le _, List.Pairwise.nil, ?_, List.Pairwise.nil, ?_, List.Pairwise.nil, ?_, ?_, ?_, ?_⟩ <;>
    intros <;> simp_all [stagedInit, auditSeqs]

private theorem stagedRun_inv (ops : List StagedOp) : ∀ s, StagedInv s → StagedInv (stagedRun s ops) := by
  induction ops with
  | nil => intro s h; exact h
  | cons op rest ih => intro s h; exact ih _ (stagedStep_inv h op)

/-- Every step only appends to the ghost audit log and never lowers either id counter. -/
private theorem stagedStep_mono (s : StagedState) (op : StagedOp) :
    s.audit <+: (stagedStep s op).2.audit ∧ s.nextIpc ≤ (stagedStep s op).2.nextIpc ∧
      s.nextXid ≤ (stagedStep s op).2.nextXid := by
  have hpre : ∀ ev : IpcAuditEv, s.audit <+: s.audit ++ [ev] := fun ev => List.prefix_append _ _
  have hid : s.audit <+: s.audit ∧ s.nextIpc ≤ s.nextIpc ∧ s.nextXid ≤ s.nextXid :=
    ⟨List.prefix_refl _, Nat.le_refl _, Nat.le_refl _⟩
  cases op with
  | sendMove fid dst slot =>
    by_cases hc : (s.sendOk slot && s.dstOk dst && stagedSeqRoom s) = true
    · simp only [stagedStep, hc, ↓reduceIte]; exact ⟨hpre _, Nat.le_succ _, Nat.le_refl _⟩
    · simp only [stagedStep, hc, Bool.false_eq_true, ↓reduceIte]; exact hid
  | reserve fid dst slot er =>
    by_cases hc : (s.sendOk slot && s.dstOk dst && er && stagedSeqRoom s) = true
    · simp only [stagedStep, hc, ↓reduceIte]; exact ⟨hpre _, Nat.le_refl _, Nat.le_succ _⟩
    · simp only [stagedStep, hc, Bool.false_eq_true, ↓reduceIte]; exact hid
  | commit xid er =>
    cases hf : stagedFindXfer s xid with
    | none => simp only [stagedStep, hf]; exact hid
    | some y =>
      simp only [stagedStep, hf, stagedCommitFor]
      by_cases her : (!er) = true
      · simp only [her, ↓reduceIte]; exact hid
      · simp only [her, Bool.false_eq_true, ↓reduceIte]
        by_cases hok : (s.sendOk y.slot && s.dstOk y.dst) = true
        · simp only [hok, ↓reduceIte]
          by_cases hmax : IPC_SEQ_MAX ≤ s.nextIpc
          · simp only [hmax, decide_true, ↓reduceIte]; exact hid
          · simp only [hmax, decide_false, Bool.false_eq_true, ↓reduceIte]
            exact ⟨hpre _, Nat.le_succ _, Nat.le_refl _⟩
        · simp only [hok, Bool.false_eq_true, ↓reduceIte]; exact ⟨hpre _, Nat.le_refl _, Nat.le_refl _⟩
  | abort xid =>
    cases hf : stagedFindXfer s xid with
    | none => simp only [stagedStep, hf]; exact hid
    | some y => simp only [stagedStep, hf, stagedAbortFor]; exact ⟨hpre _, Nat.le_refl _, Nat.le_refl _⟩
  | recv dst => simp only [stagedStep]; split <;> exact hid
  | grantSend slot => simp only [stagedStep]; split <;> exact hid
  | revokeSend _ | revokeDst _ | restoreDst _ => exact hid

private theorem stagedRun_mono (ops : List StagedOp) : ∀ s,
    s.audit <+: (stagedRun s ops).audit ∧ s.nextIpc ≤ (stagedRun s ops).nextIpc := by
  induction ops with
  | nil => intro s; exact ⟨List.prefix_refl _, Nat.le_refl _⟩
  | cons op rest ih =>
    intro s
    have ⟨h1, h2, _⟩ := stagedStep_mono s op
    have ⟨h3, h4⟩ := ih (stagedStep s op).2
    exact ⟨h1.trans h3, Nat.le_trans h2 h4⟩

/-- A pending reservation always commits (delivered or quarantined) once effect room exists. -/
private theorem staged_commit_never_exhausted {s : StagedState} (h : StagedInv s) {x : XferRes}
    (hx : x ∈ s.xfers) : (stagedStep s (.commit x.xid true)).1 = true := by
  show (match stagedFindXfer s x.xid with
    | none => (false, s) | some y => stagedCommitFor s y true).1 = true
  rw [find_of_mem h.xSorted hx]
  show (stagedCommitFor s x true).1 = true
  unfold stagedCommitFor
  have hpos : 0 < s.xfers.length := List.length_pos_iff_exists_mem.mpr ⟨x, hx⟩
  have hroom := h.room
  have hmax : ¬ IPC_SEQ_MAX ≤ s.nextIpc := by omega
  by_cases hok : (s.sendOk x.slot && s.dstOk x.dst) = true
  · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, hok, hmax, decide_false]
  · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, hok]

/-- One-step T22(b): a commit whose sender lost its `SEND` right never touches the receiver queue or
    the sequence counter, and its only audit trace is the quarantine record. -/
private theorem staged_commit_revoked_step {s : StagedState} (h : StagedInv s) {x : XferRes}
    (hx : x ∈ s.xfers) (hok : (s.sendOk x.slot && s.dstOk x.dst) = false) (er : Bool) :
    (stagedStep s (.commit x.xid er)).2.queue = s.queue ∧
    (stagedStep s (.commit x.xid er)).2.nextIpc = s.nextIpc ∧
    ((stagedStep s (.commit x.xid er)).1 = true →
      (stagedStep s (.commit x.xid er)).2.audit = s.audit ++ [.quarantine x.xid] ∧
      x.fid ∈ (stagedStep s (.commit x.xid er)).2.reclaimed ∧
      x ∉ (stagedStep s (.commit x.xid er)).2.xfers) ∧
    ((stagedStep s (.commit x.xid er)).1 = false → (stagedStep s (.commit x.xid er)).2 = s) := by
  have hf := find_of_mem h.xSorted hx
  have hstep : stagedStep s (.commit x.xid er) = stagedCommitFor s x er := by
    show (match stagedFindXfer s x.xid with
      | none => (false, s) | some y => stagedCommitFor s y er) = _
    rw [hf]
  rw [hstep]
  unfold stagedCommitFor
  cases er with
  | false =>
    rw [ite_eq_left (by decide : (!false) = true)]
    exact ⟨rfl, rfl, (fun hc => Bool.noConfusion hc), (fun _ => rfl)⟩
  | true =>
    rw [ite_eq_right (by decide : ¬ ((!true) = true)),
      ite_eq_right (by rw [hok]; decide : ¬ ((s.sendOk x.slot && s.dstOk x.dst) = true))]
    refine ⟨rfl, rfl, (fun _ => ⟨rfl, List.mem_cons_self .., ?_⟩), (fun hc => Bool.noConfusion hc)⟩
    intro hm
    exact (drop_mem.mp hm).2 rfl


/-- T22 (`staged_xfer_seq_reservation_send_recheck`): over the staged transfer state machine of
    `lib/os_ref_ipc.aln` (`send-seq-room-p` admission, reservation, commit, quarantine, abort,
    receive and sender-slot revocation): (a) `StagedInv` holds at boot and along every finite trace,
    where the ghost audit log only grows, `next_ipc` never decreases and never passes
    `os-ctr-max`, and the issued sequence numbers (audit and queue) are strictly increasing, hence
    distinct and never wrapped; (a') every pending reservation commits (delivered or quarantined)
    once effect room exists, so the ceiling reservation never strands a transfer with "sequence
    exhausted"; (b) a commit whose sender lost its `SEND` right leaves the receiver queue and
    `next_ipc` untouched, records only `quarantine`, reclaims the frame into kernel custody and
    retires the reservation (or, without effect room, changes nothing); (b') along EVERY later
    finite trace that reservation is never delivered: no `commit` audit record and no queue entry
    ever carries its id. -/
theorem staged_xfer_seq_reservation_send_recheck :
    (∀ sendOk dstOk, StagedInv (stagedInit sendOk dstOk)) ∧
    (∀ (s : StagedState) (ops : List StagedOp), StagedInv s →
      StagedInv (stagedRun s ops) ∧ s.audit <+: (stagedRun s ops).audit ∧
      s.nextIpc ≤ (stagedRun s ops).nextIpc ∧ (stagedRun s ops).nextIpc ≤ IPC_SEQ_MAX ∧
      (auditSeqs (stagedRun s ops).audit).Pairwise (· < ·) ∧
      (∀ q ∈ auditSeqs (stagedRun s ops).audit, q < IPC_SEQ_MAX) ∧
      (stagedRun s ops).queue.Pairwise (fun a b => a.seq < b.seq)) ∧
    (∀ (s : StagedState) (x : XferRes), StagedInv s → x ∈ s.xfers →
      (stagedStep s (.commit x.xid true)).1 = true) ∧
    (∀ (s : StagedState) (x : XferRes) (er : Bool), StagedInv s → x ∈ s.xfers →
      s.sendOk x.slot = false →
      (stagedStep s (.commit x.xid er)).2.queue = s.queue ∧
      (stagedStep s (.commit x.xid er)).2.nextIpc = s.nextIpc ∧
      ((stagedStep s (.commit x.xid er)).1 = true →
        (stagedStep s (.commit x.xid er)).2.audit = s.audit ++ [.quarantine x.xid] ∧
        x.fid ∈ (stagedStep s (.commit x.xid er)).2.reclaimed ∧
        x ∉ (stagedStep s (.commit x.xid er)).2.xfers) ∧
      ((stagedStep s (.commit x.xid er)).1 = false → (stagedStep s (.commit x.xid er)).2 = s)) ∧
    (∀ (s : StagedState) (x : XferRes) (ops : List StagedOp), StagedInv s → x ∈ s.xfers →
      s.sendOk x.slot = false →
      (∀ q, IpcAuditEv.commit x.xid q ∉ (stagedRun s ops).audit) ∧
      (∀ e ∈ (stagedRun s ops).queue, e.origin ≠ some x.xid)) := by
  refine ⟨stagedInit_inv, ?_, fun s x h hx => staged_commit_never_exhausted h hx,
    fun s x er h hx hso => staged_commit_revoked_step h hx (by rw [hso, Bool.false_and]) er, ?_⟩
  · intro s ops h
    have hinv := stagedRun_inv ops s h
    have ⟨hpre, hmono⟩ := stagedRun_mono ops s
    have hmax : (stagedRun s ops).nextIpc ≤ IPC_SEQ_MAX := by have := hinv.room; omega
    refine ⟨hinv, hpre, hmono, hmax, hinv.aSorted, ?_, hinv.qSorted⟩
    intro q hq
    have := hinv.aBelow q hq
    omega
  · intro s x ops h hx hso
    have hnd : NeverDelivered x s :=
      ⟨h, h.xBelow x hx, (h.pendClean x hx).1, (h.pendClean x hx).2, Or.inl ⟨hx, hso⟩⟩
    have ⟨_, _, hnc, hno, _⟩ := nd_run ops s hnd
    exact ⟨hnc, hno⟩

/-! ### Wave 11 Non-Vacuity Witness (T19..T22) -/

/-- Concrete ring with every 32-bit counter at `0xffffffff`, about to wrap. -/
def ring32WrapWitness : Ring32 Nat :=
  { head := 0xFFFFFFFF#32, tail := 0xFFFFFFFF#32, mask := 3#32, slots := fun _ => 0 }

/-- Concrete corrupted ring header (`head = 5`, `tail = 2`, `mask = 3`). -/
def ring32CorruptWitness : Ring32 Nat :=
  { head := 5#32, tail := 2#32, mask := 3#32, slots := fun _ => 0 }

/-- Concrete staged trace: two reservations, revocation of the first sender slot, then both commits
    (the first quarantines, the second delivers sequence 0). -/
def stagedWitnessOps : List StagedOp :=
  [.reserve 7 2 1 true, .reserve 8 2 3 true, .revokeSend 1, .commit 0 true, .commit 1 true,
   .commit 0 true]

/-- Concrete staged state at the sequence ceiling with one outstanding reservation. -/
def stagedCeilWitness : StagedState :=
  { stagedInit (fun _ => true) (fun _ => true) with
    nextIpc := IPC_SEQ_MAX - 1, nextXid := 1, xfers := [{ xid := 0, fid := 9, dst := 2, slot := 1 }],
    audit := [.reserve 0] }

/-- Non-vacuity check confirming accept, reject, wraparound, retirement and revocation witnesses
    across all four Wave 11 formal models (T19..T22). -/
private theorem wave11_nonvacuity_witness :
    -- T19: positive accept, mismatch reject, and forged `0`, `-1`, `INT64_MIN` rejects; INT64_MAX accepts;
    -- the selected-epoch `cap_check` agrees, including the rights-failure path
    capEpochAccept 5#64 5#64 = true ∧ capEpochAccept 5#64 6#64 = false ∧
    capEpochAccept 0#64 0#64 = false ∧ capEpochAccept (-1#64) (-1#64) = false ∧
    capEpochAccept 0x8000000000000000#64 0x8000000000000000#64 = false ∧
    capEpochAccept OBJ_EPOCH_SAT OBJ_EPOCH_SAT = true ∧
    capCheckSelected 5#64 5#64 true = true ∧ capCheckSelected 5#64 5#64 false = false ∧
    capCheckSelected 0#64 0#64 true = false ∧ capCheckSelected (-1#64) (-1#64) true = false ∧
    -- T20: fresh `0 -> 1 -> 2` invalidates epoch 1; retired stays `-1`; INT64_MAX retires with `-2`
    (objRun { epoch := 0#64, owner := 0#32, kind := 0#16, state := 0#16 } [.init 10#32 2#16]).epoch = 1#64 ∧
    (objRun { epoch := 0#64, owner := 0#32, kind := 0#16, state := 0#16 }
      [.init 10#32 2#16, .init 11#32 2#16]).epoch = 2#64 ∧
    capEpochAccept 1#64 (objRun { epoch := 0#64, owner := 0#32, kind := 0#16, state := 0#16 }
      [.init 10#32 2#16, .init 11#32 2#16]).epoch = false ∧
    (objRun { epoch := -1#64, owner := 0#32, kind := 0#16, state := 0#16 }
      [.init 99#32 1#16, .revokeAll, .init 7#32 1#16]).epoch = -1#64 ∧
    (objInit { epoch := OBJ_EPOCH_SAT, owner := 0#32, kind := 0#16, state := 1#16 } 12#32 1#16).1 = -2#64 ∧
    (objInit { epoch := OBJ_EPOCH_SAT, owner := 0#32, kind := 0#16, state := 1#16 } 12#32 1#16).2.epoch = -1#64 ∧
    -- T21: two pushes wrap `tail` `0xffffffff -> 0 -> 1`, pops return 501 then 502 with `head` wrapping,
    -- a third pop fails, and the corrupted header rejects both push and pop
    ((ring32Push ring32WrapWitness 501).map (fun r => r.tail)) = some 0#32 ∧
    ((ring32Push ring32WrapWitness 501).bind (fun r => ring32Push r 502)).map
      (fun r => (r.tail, (ring32Used r).toNat)) = some (1#32, 2) ∧
    (((ring32Push ring32WrapWitness 501).bind (fun r => ring32Push r 502)).bind ring32Pop).map
      (fun p => (p.1, p.2.head)) = some (501, 0#32) ∧
    ((((ring32Push ring32WrapWitness 501).bind (fun r => ring32Push r 502)).bind ring32Pop).bind
      (fun p => ring32Pop p.2)).map (fun p => (p.1, p.2.head)) = some (502, 1#32) ∧
    (((((ring32Push ring32WrapWitness 501).bind (fun r => ring32Push r 502)).bind ring32Pop).bind
      (fun p => ring32Pop p.2)).bind (fun p => ring32Pop p.2)).isNone = true ∧
    (ring32Push ring32CorruptWitness 77).isNone = true ∧ (ring32Pop ring32CorruptWitness).isNone = true ∧
    -- T22: revoked sender quarantines without a sequence number, the other reservation delivers seq 0,
    -- a replayed commit fails; at the ceiling a new send is refused but the reservation still commits
    (stagedRun (stagedInit (fun _ => true) (fun _ => true)) stagedWitnessOps).audit =
      [.reserve 0, .reserve 1, .quarantine 0, .commit 1 0] ∧
    (stagedRun (stagedInit (fun _ => true) (fun _ => true)) stagedWitnessOps).queue =
      [{ seq := 0, fid := 8, dst := 2, origin := some 1 }] ∧
    (stagedRun (stagedInit (fun _ => true) (fun _ => true)) stagedWitnessOps).reclaimed = [7] ∧
    (stagedRun (stagedInit (fun _ => true) (fun _ => true)) stagedWitnessOps).nextIpc = 1 ∧
    (stagedStep stagedCeilWitness (.sendMove 5 2 1)).1 = false ∧
    (stagedStep stagedCeilWitness (.reserve 5 2 1 true)).1 = false ∧
    (stagedStep stagedCeilWitness (.commit 0 true)).1 = true ∧
    (stagedStep stagedCeilWitness (.commit 0 true)).2.nextIpc = IPC_SEQ_MAX ∧
    StagedInv stagedCeilWitness := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, rfl, rfl, by decide, rfl,
    rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, ?_⟩
  refine ⟨by decide, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    intros <;> simp_all [stagedCeilWitness, stagedInit, auditSeqs]

/-! ### T23: ELF64 physical load spans and 4 KiB W^X -/

/-- Nonempty `PT_LOAD` projection after the loader selects its physical load address. -/
structure ElfLoad where
  addr : Nat
  memsz : Nat
  offset : Nat
  filesz : Nat
  flags : BitVec 32

/-- PFNs intersecting the half-open byte span `[addr, addr + memsz)`. The validator never
    inserts empty loads, so rounding an empty unaligned extent is not treated as a mapping. -/
def elfLoadPages (s : ElfLoad) : Nat × Nat :=
  (s.addr / 4096, (s.addr + s.memsz + 4095) / 4096)

/-- A firmware/kernel reservation is expressed as a half-open interval of physical page numbers. -/
def elfByteClear (s : ElfLoad) (r : Nat × Nat) : Bool :=
  decide (s.addr + s.memsz ≤ 4096 * r.1 ∨ 4096 * r.2 ≤ s.addr)

/-- The source checks use one of three policies on a shared page: K1 accumulates flags,
    boot/SMP require equal W/X permissions, and K3 rejects all page sharing. On K4's two
    admitted headers (one RX, one RW), all three give the same cross-header check. -/
inductive ElfSharePolicy where
  | accumulate | sameWX | exclusive

def elfShareOK (policy : ElfSharePolicy) (a b : ElfLoad) : Bool :=
  match policy with
  | .accumulate => !(((a.flags ||| b.flags) &&& 3#32) == 3#32)
  | .sameWX => (a.flags &&& 3#32) == (b.flags &&& 3#32)
  | .exclusive => false

/-- Check each new span against the previously checked spans. K1's per-page OR implements
    the `accumulate` policy; K3's `seen` bitmap implements `exclusive`. -/
def elfPairCheck (policy : ElfSharePolicy) (a b : ElfLoad) : Bool :=
  decide (a.addr + a.memsz ≤ b.addr ∨ b.addr + b.memsz ≤ a.addr) &&
    (elfShareOK policy a b ||
      decide ((elfLoadPages a).2 ≤ (elfLoadPages b).1 ∨ (elfLoadPages b).2 ≤ (elfLoadPages a).1))

/-- File/RAM extents are checked by subtraction before addition. `hi` is the loader's image
    limit (for SMP this is the start of the domain pool, which is below guest RAM). The
    `hi` bound also makes the unsigned `end + 4095` page-ceiling computation safe. -/
def elfLoadCheck (lo hi fileSize : Nat) (reserved : List (Nat × Nat)) (s : ElfLoad) : Bool :=
  decide (4096 ≤ lo ∧ hi + 4095 < 2^64 ∧ lo ≤ s.addr ∧ s.addr < hi ∧
    0 < s.memsz ∧ s.memsz ≤ hi - s.addr ∧ s.filesz ≤ s.memsz ∧
    fileSize < 2^64 ∧ s.offset < 2^64 ∧
    (s.filesz = 0 ∨ (s.offset ≤ fileSize ∧ s.filesz ≤ fileSize - s.offset))) &&
    ((s.flags &&& 0xfffffff8#32) == 0#32) && s.flags.getLsbD 2 &&
    !(s.flags.getLsbD 1 && s.flags.getLsbD 0) &&
    reserved.all (elfByteClear s)

/-- Security-relevant post-header validation. ELF parsing, alignment, entry checks and
    profile-specific header shape are outside this projection. -/
def elfLoadsCheck (policy : ElfSharePolicy) (lo hi fileSize : Nat)
    (reserved : List (Nat × Nat)) : List ElfLoad → Bool
  | [] => true
  | s :: ss => elfLoadCheck lo hi fileSize reserved s &&
      ss.all (elfPairCheck policy s) && elfLoadsCheck policy lo hi fileSize reserved ss

/-- SMP+Net's PVH page, domain pool, and virtio-net reserved window, in PFNs. -/
def elfSmpReserved : List (Nat × Nat) := [(6, 7), (4096, 6144), (6144, 6211)]

/-- Identify the image-load path, not a common acceptance policy for whole ELF files. -/
inductive ElfLoadPath where
  | boot (warm : Bool) | smpNet | k1Host | k3Host | k4Linked

/-- Image windows and page-aligned reservations for the checked projections. K4's upper
    bound is the combined linker/host layout contract, not a PHDR-checker condition. -/
def elfLoadProfile : ElfLoadPath → ElfSharePolicy × Nat × Nat × List (Nat × Nat)
  | .boot warm => (.sameWX, 4096, 0x800000, [(6, 7)] ++ (if warm then [(7, 8), (2046, 2048)] else []))
  | .smpNet => (.sameWX, 4096, 0x1000000, elfSmpReserved)
  | .k1Host => (.accumulate, 0x400000, 0x800000, [(0, 1024)])
  | .k3Host => (.exclusive, 0x400000, 0x800000, [(0, 1024), (8192, 16384)])
  | .k4Linked => (.exclusive, 0x10000, 0x200000, [(0, 16), (512, 8192)])

/-- K1's already-loaded host image guards unsigned offset addition (`2^64 - 1`); file-backed
    loaders (`boot`, `smpNet`, `k3Host`, `k4Linked`) enforce `offset + filesz ≤ fileSize`. -/
def elfProfileFileLimit (path : ElfLoadPath) (fileSize : Nat) : Nat :=
  match path with
  | .k1Host => 2^64 - 1
  | _ => fileSize

/-- K4 additionally requires exactly one RX and one RW header, in either order, with RX
    starting at the fixed entry. Empty headers are omitted before the other paths' checks. -/
def elfProfileShape (path : ElfLoadPath) (loads : List ElfLoad) : Bool :=
  match path, loads with
  | .k4Linked, [a, b] =>
    ((a.flags == 5#32) && (a.addr == 0x10000) && (b.flags == 6#32)) ||
    ((b.flags == 5#32) && (b.addr == 0x10000) && (a.flags == 6#32))
  | .k4Linked, _ => false
  | _, _ => true

/-- Security-relevant projection after parsing and layout selection for each source path. -/
def elfProfileCheck (path : ElfLoadPath) (fileSize : Nat) (ss : List ElfLoad) : Bool :=
  let (policy, lo, hi, reserved) := elfLoadProfile path
  elfLoadsCheck policy lo hi (elfProfileFileLimit path fileSize) reserved ss && elfProfileShape path ss

private theorem elf_load_checks {policy : ElfSharePolicy} {lo hi fileSize : Nat}
    {reserved : List (Nat × Nat)} {ss : List ElfLoad}
    (h : elfLoadsCheck policy lo hi fileSize reserved ss = true) :
    (∀ s ∈ ss, elfLoadCheck lo hi fileSize reserved s = true) ∧
      ss.Pairwise (fun a b => elfPairCheck policy a b = true) := by
  induction ss with
  | nil => simp
  | cons s ss ih =>
    simp only [elfLoadsCheck, Bool.and_eq_true, List.all_eq_true] at h
    have ⟨hall, hpairs⟩ := ih h.2
    exact ⟨fun t ht => (List.mem_cons.mp ht).elim (fun he => he ▸ h.1.1) (hall t),
      List.pairwise_cons.mpr ⟨h.1.2, hpairs⟩⟩

private theorem elf_incompatible {policy : ElfSharePolicy} {a b : ElfLoad}
    (ha : a.flags.getLsbD 1 = true) (hax : a.flags.getLsbD 0 = false)
    (hb : b.flags.getLsbD 0 = true) :
    elfShareOK policy a b = false ∧ elfShareOK policy b a = false := by
  have hor : ((a.flags ||| b.flags) &&& 3#32) = 3#32 := by
    apply BitVec.eq_of_getLsbD_eq
    intro i hi
    by_cases h0 : i = 0
    · subst i; simp [hb]
    by_cases h1 : i = 1
    · subst i; simp [ha]
    have hbit : (3#32).getLsbD i = false := by
      apply BitVec.getLsbD_of_ge (w := 2) (x := 3#2) <;> omega
    simp [hbit]
  have hne : a.flags &&& 3#32 ≠ b.flags &&& 3#32 := by
    intro he
    have := congrArg (fun x : BitVec 32 => x.getLsbD 0) he
    simp only [BitVec.getLsbD_and] at this
    change (a.flags.getLsbD 0 && true) = (b.flags.getLsbD 0 && true) at this
    rw [hax, hb] at this
    cases this
  cases policy <;> simp [elfShareOK, hor, BitVec.or_comm b.flags a.flags, hne, Ne.symm hne]

private theorem elf_pair_from_mem {policy : ElfSharePolicy} {ss : List ElfLoad} {a b : ElfLoad}
    (hp : ss.Pairwise (fun x y => elfPairCheck policy x y = true)) (ha : a ∈ ss) (hb : b ∈ ss) :
    a = b ∨ elfPairCheck policy a b = true ∨ elfPairCheck policy b a = true := by
  induction ss with
  | nil => cases ha
  | cons s ss ih =>
    have ⟨hs, ht⟩ := List.pairwise_cons.mp hp
    rcases List.mem_cons.mp ha with he | ha
    · subst a
      rcases List.mem_cons.mp hb with he | hb
      · exact Or.inl he.symm
      · exact Or.inr (Or.inl (hs b hb))
    · rcases List.mem_cons.mp hb with he | hb
      · subst b; exact Or.inr (Or.inr (hs a ha))
      · exact ih ht ha hb

/-- Per-page bitwise-OR accumulated permission flags across all segments covering page `p`. -/
def elfPageAccumFlags (p : Nat) (ss : List ElfLoad) : BitVec 32 :=
  ss.foldl (fun acc s =>
    if (elfLoadPages s).1 ≤ p && p < (elfLoadPages s).2 then acc ||| s.flags else acc) 0#32

/-- Readable and overflow-safe loads with no W+X (pairwise or per-page accumulated) or reserved physical page. -/
def ElfLoadSafety (fileLimit : Nat) (reserved : List (Nat × Nat)) (ss : List ElfLoad) : Prop :=
  (∀ s ∈ ss, s.flags.getLsbD 2 = true ∧ s.addr + s.memsz + 4095 < 2^64 ∧
    (0 < s.filesz → s.offset + s.filesz ≤ fileLimit)) ∧
  (∀ p : Nat, ¬ ((∃ a ∈ ss, a.flags.getLsbD 1 = true ∧
        (elfLoadPages a).1 ≤ p ∧ p < (elfLoadPages a).2) ∧
      (∃ b ∈ ss, b.flags.getLsbD 0 = true ∧
        (elfLoadPages b).1 ≤ p ∧ p < (elfLoadPages b).2))) ∧
  (∀ p : Nat, (elfPageAccumFlags p ss &&& 3#32) ≠ 3#32) ∧
  (∀ s ∈ ss, ∀ p, (elfLoadPages s).1 ≤ p → p < (elfLoadPages s).2 →
    p ≠ 0 ∧ ∀ r ∈ reserved, ¬ (r.1 ≤ p ∧ p < r.2))

private theorem elf_load_page_safety (policy : ElfSharePolicy) (lo hi fileLimit : Nat)
    (reserved : List (Nat × Nat)) (ss : List ElfLoad)
    (h : elfLoadsCheck policy lo hi fileLimit reserved ss = true) : ElfLoadSafety fileLimit reserved ss := by
  unfold ElfLoadSafety
  have ⟨hload, hpairs⟩ := elf_load_checks h
  simp only [elfLoadCheck, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
    List.all_eq_true] at hload
  have hnowx : ∀ p : Nat, ¬ ((∃ a ∈ ss, a.flags.getLsbD 1 = true ∧
        (elfLoadPages a).1 ≤ p ∧ p < (elfLoadPages a).2) ∧
      (∃ b ∈ ss, b.flags.getLsbD 0 = true ∧
        (elfLoadPages b).1 ≤ p ∧ p < (elfLoadPages b).2)) := by
    intro p ⟨⟨a, ha, hw, hap, hpa⟩, ⟨b, hb, hx, hbp, hpb⟩⟩
    have hax := (hload a ha).1.2
    rw [hw, Bool.true_and] at hax
    have ⟨hab, hba⟩ := elf_incompatible (policy := policy) hw hax hx
    rcases elf_pair_from_mem hpairs ha hb with he | hab' | hba'
    · subst b; rw [hax] at hx; cases hx
    · simp [elfPairCheck, hab] at hab'; omega
    · simp [elfPairCheck, hba] at hba'; omega
  refine ⟨?_, hnowx, ?_, ?_⟩
  · intro s hs
    have ⟨⟨⟨⟨hb, _⟩, hr⟩, _⟩, _⟩ := hload s hs
    exact ⟨hr, by omega, fun _ => by omega⟩
  · intro p hwx
    have haccum : ∀ (k : Nat) (xs : List ElfLoad) (acc : BitVec 32),
        (xs.foldl (fun a s =>
          if (elfLoadPages s).1 ≤ p && p < (elfLoadPages s).2 then a ||| s.flags else a) acc).getLsbD k = true →
        acc.getLsbD k = true ∨
          ∃ s ∈ xs, s.flags.getLsbD k = true ∧ (elfLoadPages s).1 ≤ p ∧ p < (elfLoadPages s).2 := by
      intro k xs
      induction xs with
      | nil => intro acc hbit; exact Or.inl hbit
      | cons s xs ih =>
        intro acc hbit
        simp only [List.foldl_cons] at hbit
        rcases ih _ hbit with hacc | ⟨t, ht, htk, htlo, hthi⟩
        · by_cases hcov : (elfLoadPages s).1 ≤ p && p < (elfLoadPages s).2
          · simp only [hcov, ↓reduceIte, BitVec.getLsbD_or, Bool.or_eq_true] at hacc
            rcases hacc with hacc | hsk
            · exact Or.inl hacc
            · simp only [Bool.and_eq_true, decide_eq_true_eq] at hcov
              exact Or.inr ⟨s, List.mem_cons_self, hsk, hcov.1, hcov.2⟩
          · simp only [hcov, Bool.false_eq_true, ↓reduceIte] at hacc
            exact Or.inl hacc
        · exact Or.inr ⟨t, List.mem_cons_of_mem s ht, htk, htlo, hthi⟩
    have h1 : (elfPageAccumFlags p ss).getLsbD 1 = true := by
      have hg := congrArg (fun v => v.getLsbD 1) hwx
      simp only [BitVec.getLsbD_and] at hg
      have h31 : (3#32).getLsbD 1 = true := by decide
      rw [h31, Bool.and_true] at hg
      exact hg
    have h0 : (elfPageAccumFlags p ss).getLsbD 0 = true := by
      have hg := congrArg (fun v => v.getLsbD 0) hwx
      simp only [BitVec.getLsbD_and] at hg
      have h30 : (3#32).getLsbD 0 = true := by decide
      rw [h30, Bool.and_true] at hg
      exact hg
    rcases haccum 1 ss 0#32 h1 with hzero | hW
    · cases (by decide : (0#32).getLsbD 1 = false) ▸ hzero
    rcases haccum 0 ss 0#32 h0 with hzero | hX
    · cases (by decide : (0#32).getLsbD 0 = false) ▸ hzero
    exact hnowx p ⟨hW, hX⟩
  · intro s hs p hlow hhigh
    have ⟨⟨⟨⟨hb, _⟩, _⟩, _⟩, hr⟩ := hload s hs
    simp only [elfLoadPages] at hlow hhigh
    refine ⟨by omega, ?_⟩
    intro r hm ⟨hlo, hhi⟩
    have hc := hr r hm
    simp only [elfByteClear, decide_eq_true_eq] at hc
    omega

/-- T23: every list accepted by the boot/warm, SMP+Net, K1-host, K3-host, or linked K4
    security projection is free of W+X and of overlap with its reserved pages, including
    PA 0. The result covers the modeled `PT_LOAD`s, not unrelated later PTE writes. -/
theorem elf64_load_page_wx_reserved_sound (path : ElfLoadPath) (fileSize : Nat) (ss : List ElfLoad)
    (h : elfProfileCheck path fileSize ss = true) :
    ElfLoadSafety (elfProfileFileLimit path fileSize) (elfLoadProfile path).2.2.2 ss := by
  rcases he : elfLoadProfile path with ⟨policy, lo, hi, reserved⟩
  simp only [elfProfileCheck, he, Bool.and_eq_true] at h
  exact elf_load_page_safety policy lo hi _ reserved ss h.1

/-! ### T24: x86-64 return window and supervisor entry flags -/

def k3SysretOK (rip rsp ersp flags : BitVec 64) : Bool :=
  decide ((rip - 0x40000000#64).toNat < 8192 ∧ (ersp - rsp).toNat ≤ 4096) &&
    ((flags &&& ~~~0xed7#64) == 0#64) && flags.getLsbD 1

def k4SysretOK (rip rsp : BitVec 64) : Bool :=
  ((rip >>> 12) == 0x8000000#64) && ((rsp >>> 12) == 0x8000002#64)

/-- Boot's range check and PTE permission checks, with the latter supplied as inputs. -/
def bootSysretOK (rip rsp : BitVec 64) (rxPte rwStackPte : Bool) : Bool :=
  decide (0x40000000 ≤ rip.toNat ∧ rip.toNat < 0x40020000 ∧
    0x4001f000 < rsp.toNat ∧ rsp.toNat ≤ 0x40020000) && rxPte && rwStackPte

/-- Boot rewrites the saved user flags before returning; unlike K3, it masks off DF too. -/
def bootSysretFlags (flags : BitVec 64) : BitVec 64 := (flags &&& 0x8d5#64) ||| 2#64

/-- K4 unconditionally loads `R11 = 2` before `SYSRETQ`, discarding any untrusted flags. -/
def k4SysretFlags (_flags : BitVec 64) : BitVec 64 := 2#64

/-- The architectural SYSCALL flag update, independent of the return R11. -/
def syscallFlags (fmask flags : BitVec 64) : BitVec 64 := flags &&& ~~~fmask

/-- Live flags after the IDT wrapper runs both flag clears (or their mask equivalent). -/
def idtClacCldFlags (flags : BitVec 64) : BitVec 64 :=
  (flags &&& ~~~0x40000#64) &&& ~~~0x400#64

private theorem sysret_subset_flags {flags allowed : BitVec 64}
    (h : flags &&& ~~~allowed = 0#64) (hm : ~~~allowed &&& 0x47100#64 = 0x47100#64) :
    flags &&& 0x47100#64 = 0#64 := by
  rw [← hm, ← BitVec.and_assoc, h, BitVec.zero_and]

/-- T24: K3's unsigned subtract/compare and K4's exact PFN test keep every accepted
    target in the lower canonical half. The return forbids TF, IOPL, NT and AC. DF is
    allowed at K3 user return, but SYSCALL and the two-clear IDT path remove it and AC
    before supervisor code. K1 and boot have distinct FMASK constants with the same two clears. -/
theorem x64_sysret_window_entry_flags_sound :
    (∀ rip rsp ersp flags, k3SysretOK rip rsp ersp flags = true →
      0x40000000 ≤ rip.toNat ∧ rip.toNat < 0x40002000 ∧ rip.toNat < 2^47 ∧
      (4096 ≤ ersp.toNat → ersp.toNat - 4096 ≤ rsp.toNat ∧ rsp.toNat ≤ ersp.toNat) ∧
      flags &&& 0x47100#64 = 0#64 ∧ flags.getLsbD 1 = true) ∧
    (∀ rip rsp flags, k4SysretOK rip rsp = true →
      0x8000000000 ≤ rip.toNat ∧ rip.toNat < 0x8000001000 ∧ rip.toNat < 2^47 ∧
      0x8000002000 ≤ rsp.toNat ∧ rsp.toNat < 0x8000003000 ∧
      (k4SysretFlags flags &&& 0x47100#64) = 0#64) ∧
    (∀ rip rsp rxPte rwStackPte flags, bootSysretOK rip rsp rxPte rwStackPte = true →
      rip.toNat < 2^47 ∧ (bootSysretFlags flags &&& 0x47100#64) = 0#64) ∧
    (∀ flags, (syscallFlags 0x57700#64 flags &&& 0x40400#64) = 0#64 ∧
      (syscallFlags 0x47700#64 flags &&& 0x40400#64) = 0#64 ∧
      (syscallFlags 0x3f7fd5#64 flags &&& 0x40400#64) = 0#64 ∧
      (idtClacCldFlags flags &&& 0x40400#64) = 0#64) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro rip rsp ersp flags h
    simp only [k3SysretOK, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at h
    have ⟨⟨⟨hr, hs⟩, hf⟩, hb⟩ := h
    rw [BitVec.toNat_sub] at hr hs
    change (2^64 - 0x40000000 + rip.toNat) % 2^64 < 8192 at hr
    have hlim := rip.isLt
    have hlo : 0x40000000 ≤ rip.toNat := by omega
    have hhi : rip.toNat < 0x40002000 := by omega
    refine ⟨hlo, hhi, by omega, ?_, sysret_subset_flags hf (by decide), hb⟩
    intro hslo
    have hsp := rsp.isLt
    have htop := ersp.isLt
    omega
  · intro rip rsp flags h
    simp only [k4SysretOK, Bool.and_eq_true, beq_iff_eq] at h
    have hr := congrArg BitVec.toNat h.1
    have hs := congrArg BitVec.toNat h.2
    rw [BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow] at hr hs
    change rip.toNat / 4096 = 0x8000000 at hr
    change rsp.toNat / 4096 = 0x8000002 at hs
    exact ⟨by omega, by omega, by omega, by omega, by omega, by simp [k4SysretFlags]⟩
  · intro rip rsp rx rw flags h
    simp only [bootSysretOK, Bool.and_eq_true, decide_eq_true_eq] at h
    refine ⟨by omega, ?_⟩
    rw [bootSysretFlags, BitVec.and_or_distrib_right, BitVec.and_assoc]
    change (flags &&& 0#64) ||| 0#64 = 0#64
    simp
  · intro flags
    simp only [syscallFlags, idtClacCldFlags, BitVec.and_assoc]
    change flags &&& 0#64 = 0#64 ∧ flags &&& 0#64 = 0#64 ∧
      flags &&& 0#64 = 0#64 ∧ flags &&& 0#64 = 0#64
    simp

/-! ### T25: K3 four-PTE empty-group teardown -/

/-- Only a present, pool-owned PTE (K3 bit 9, not the generic MOVED bit) can free a frame. -/
def k3OwnedPte (pte : BitVec 64) : Bool := (pte &&& 513#64) == 513#64

/-- Typed Alien-S's logical shifts isolate the 40-bit physical page number. -/
def k3PtePfn (pte : BitVec 64) : BitVec 64 := (pte <<< 12) >>> 24

/-- C's pool-relative index: mask PA bits first, then subtract the pool base with wrapping. -/
def k3CPoolIndex (pte : BitVec 64) : BitVec 64 :=
  ((pte &&& 4503599627366400#64) - 33554432#64) >>> 12

/-- `none` is an ignored entry; `some none` is a corrupt owned mapping; `some (some p)`
    is a reclaim of absolute PFN `p`. Corruption is sticky but never stops the walk. -/
def k3PteAction (pte : BitVec 64) : Option (Option Nat) :=
  if k3OwnedPte pte then
    let p := k3PtePfn pte
    if (p - 8200#64).toNat < 8184 then some (some p.toNat) else some none
  else none

/-- The C per-entry action, expressed in absolute PFNs for comparison. -/
def k3CPteAction (pte : BitVec 64) : Option (Option Nat) :=
  if k3OwnedPte pte then
    let f := k3CPoolIndex pte
    if (f - 8#64).toNat < 8184 then some (some (8192 + f.toNat)) else some none
  else none

private theorem k3_c_phys_mask (pte : BitVec 64) :
    pte &&& 4503599627366400#64 = k3PtePfn pte <<< 12 := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  rw [BitVec.getLsbD_and, BitVec.getLsbD_shiftLeft]
  have hm : (4503599627366400#64).getLsbD i = (decide (i < 52) && decide (12 ≤ i)) := by
    have he : (4503599627366400#64) = (0xffffffffff#64 <<< 12) := by decide
    rw [he, BitVec.getLsbD_shiftLeft]
    rw [BitVec.getLsbD_ofNat]
    rw [show (1099511627775 : Nat) = 2^40 - 1 by decide]
    have hi' : i - 12 < 64 := by omega
    simp only [hi', decide_true, Bool.true_and]
    rw [Nat.testBit_two_pow_sub_one]
    by_cases h : i < 12
    · simp [h, show ¬12 ≤ i by omega]
    · simp [hi, h, show 12 ≤ i by omega, show i - 12 < 40 ↔ i < 52 by omega]
  rw [hm]
  unfold k3PtePfn
  rw [BitVec.getLsbD_ushiftRight, BitVec.getLsbD_shiftLeft]
  by_cases hlow : i < 12
  · simp [hlow, show ¬12 ≤ i by omega]
  · simp [hi, hlow, show 12 ≤ i by omega, show ¬(24 + (i - 12) < 12) by omega,
      show 24 + (i - 12) < 64 ↔ i < 52 by omega, show 24 + (i - 12) - 12 = i by omega, Bool.and_comm]

private theorem k3_entry_actions_eq (pte : BitVec 64) : k3PteAction pte = k3CPteAction pte := by
  unfold k3PteAction k3CPteAction
  by_cases hp : k3OwnedPte pte = true
  · simp only [hp, ↓reduceIte]
    let p := (k3PtePfn pte).toNat
    have hb : p < 2^40 := by
      have h := BitVec.toNat_ushiftRight_lt (pte <<< 12) 24 (by decide)
      exact h
    have hc : (k3CPoolIndex pte).toNat = (2^52 - 8192 + p) % 2^52 := by
      unfold k3CPoolIndex
      rw [k3_c_phys_mask, BitVec.toNat_ushiftRight, Nat.shiftRight_eq_div_pow,
        BitVec.toNat_sub, BitVec.toNat_shiftLeft, Nat.shiftLeft_eq]
      change ((2^64 - 33554432 + (p * 4096) % 2^64) % 2^64) / 4096 = _
      omega
    simp only [BitVec.toNat_sub]
    change (if (2^64 - 8200 + p) % 2^64 < 8184 then _ else _) =
      (if (2^64 - 8 + (k3CPoolIndex pte).toNat) % 2^64 < 8184 then _ else _)
    rw [hc]
    by_cases hwin : 8200 ≤ p ∧ p < 16384
    · rw [ite_eq_left (by omega), ite_eq_left (by omega)]
      congr 2
      omega
    · rw [ite_eq_right (by omega), ite_eq_right (by omega)]
  · simp [hp]

/-- A running teardown result. The ordered log is stronger than the requested reclaimed
    set and implies the same bitmap effect (clearing the same bits, even with aliases). -/
structure K3Teardown where
  freed : List Nat := []
  status : Int := 0
  deriving DecidableEq

def k3ApplyPte (action : BitVec 64 → Option (Option Nat)) (s : K3Teardown) (pte : BitVec 64) : K3Teardown :=
  match action pte with
  | none => s
  | some none => { s with status := -2 }
  | some (some p) => { s with freed := p :: s.freed }

/-- Visit every raw entry in table order. The log records reclaims in reverse order. -/
def k3LinearTeardown (pt : List (BitVec 64)) : K3Teardown :=
  pt.foldl (k3ApplyPte k3PteAction) {}

/-- Fast path: an all-zero OR skips four entries, otherwise all four are visited. The
    remainder case is unused for the actual 4096-byte, 512-entry page table. -/
def k3GroupTeardown (action : BitVec 64 → Option (Option Nat))
    (s : K3Teardown) : List (BitVec 64) → K3Teardown
  | a :: b :: c :: d :: rest =>
    let next := if ((a ||| b) ||| (c ||| d)) = 0#64 then s
      else (k3ApplyPte action (k3ApplyPte action (k3ApplyPte action (k3ApplyPte action s a) b) c) d)
    k3GroupTeardown action next rest
  | rest => rest.foldl (k3ApplyPte action) s

private theorem k3_group_eq (action : BitVec 64 → Option (Option Nat)) (hzero : action 0#64 = none)
    (pt : List (BitVec 64)) (s : K3Teardown) :
    k3GroupTeardown action s pt = pt.foldl (k3ApplyPte action) s := by
  match pt with
  | [] | [_] | [_, _] | [_, _, _] => rfl
  | a :: b :: c :: d :: rest =>
    rw [k3GroupTeardown, k3_group_eq action hzero rest]
    by_cases h : ((a ||| b) ||| (c ||| d)) = 0#64
    · rw [ite_eq_left h]
      rcases (by simpa only [BitVec.or_eq_zero_iff] using h :
          (a = 0#64 ∧ b = 0#64) ∧ c = 0#64 ∧ d = 0#64) with ⟨⟨rfl, rfl⟩, rfl, rfl⟩
      simp only [List.foldl_cons, k3ApplyPte, hzero]
    · rw [ite_eq_right h]
      rfl

private theorem k3_bitmap_location (p : Nat) (hlo : 8200 ≤ p) (hhi : p < 16384) :
    ((p / 8) &&& 1016, p % 64) = (8 * ((p - 8192) / 64), (p - 8192) &&& 63) := by
  let off := (p / 8) &&& 1016
  have hlow : off % 8 = 0 := by
    change ((p / 8) &&& 1016) % 2^3 = 0
    rw [Nat.and_mod_two_pow]
    change ((p / 8) % 8 &&& 0) = 0
    exact Nat.and_zero _
  have hshift : off >>> 3 = (p / 64) % 128 := by
    change ((p / 8) &&& 1016) >>> 3 = _
    rw [Nat.shiftRight_and_distrib, Nat.shiftRight_eq_div_pow]
    change ((p / 8 / 8) &&& 127) = _
    rw [show (127 : Nat) = 2^7 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod]
    omega
  have hdiv : off / 8 = (p / 64) % 128 := by
    rw [Nat.shiftRight_eq_div_pow] at hshift
    exact hshift
  have hoff : off = 8 * ((p - 8192) / 64) := by omega
  have hbit : (p - 8192) &&& 63 = p % 64 := by
    rw [show (63 : Nat) = 2^6 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod]
    omega
  rw [hbit]
  exact congrArg (fun byte => (byte, p % 64)) hoff

/-- Bitmap state after clearing every reclaimed PFN in `freed`. -/
def k3BitmapClear (bm : Nat → Bool) (freed : List Nat) : Nat → Bool :=
  freed.foldl (fun b p i => if i == p then false else b i) bm

/-- T25: both K3 fast walks produce exactly the linear walk's reclaim log, status, and
    resulting frame-bitmap state on all 512-word tables, including malformed PTEs. A `Vector`
    fixes the table size; no PTE well-formedness precondition is needed. The bitmap and table
    slices are assumed valid and non-aliasing, as in the quiescent teardown call. The final
    conjunct identifies each valid PFN's common bitmap word offset and x86-64 shift count. -/
theorem k3_teardown_four_pte_exact (pt : Vector (BitVec 64) 512) :
    k3GroupTeardown k3PteAction {} pt.toList = k3LinearTeardown pt.toList ∧
    k3GroupTeardown k3CPteAction {} pt.toList = k3LinearTeardown pt.toList ∧
    (∀ bm : Nat → Bool,
      k3BitmapClear bm (k3GroupTeardown k3PteAction {} pt.toList).freed =
        k3BitmapClear bm (k3LinearTeardown pt.toList).freed ∧
      k3BitmapClear bm (k3GroupTeardown k3CPteAction {} pt.toList).freed =
        k3BitmapClear bm (k3LinearTeardown pt.toList).freed) ∧
    (∀ p : Nat, 8200 ≤ p → p < 16384 →
      ((p / 8) &&& 1016, p % 64) = (8 * ((p - 8192) / 64), (p - 8192) &&& 63)) := by
  have hact : k3CPteAction = k3PteAction := funext (fun pte => (k3_entry_actions_eq pte).symm)
  rw [hact]
  have hlin : k3GroupTeardown k3PteAction {} pt.toList = k3LinearTeardown pt.toList :=
    k3_group_eq _ rfl _ _
  refine ⟨hlin, hlin, ?_, k3_bitmap_location⟩
  intro bm
  rw [hlin]
  exact ⟨rfl, rfl⟩

/-! ### T26: SEND grant and destination revocation in staged IPC -/

private theorem staged_quarantine_final {s : StagedState} {x : XferRes}
    (h : StagedInv s) (hx : x ∈ s.xfers) (hd : (s.sendOk x.slot && s.dstOk x.dst) = false) :
    NeverDelivered x (stagedStep s (.commit x.xid true)).2 := by
  have hi := stagedStep_inv h (.commit x.xid true)
  simp only [stagedStep, find_of_mem h.xSorted hx, stagedCommitFor, Bool.not_true,
    Bool.false_eq_true, ↓reduceIte, hd] at hi ⊢
  refine ⟨hi, h.xBelow x hx, ?_, (h.pendClean x hx).2, Or.inr (nd_resolved_of_drop rfl)⟩
  intro q hq
  rcases List.mem_append.mp hq with hq | hq
  · exact (h.pendClean x hx).1 q hq
  · simp at hq

private theorem staged_grant_preserves_payload (s : StagedState) (slot : Nat) :
    let next := (stagedStep s (.grantSend slot)).2
    next.nextIpc = s.nextIpc ∧ next.nextXid = s.nextXid ∧ next.queue = s.queue ∧
      next.xfers = s.xfers ∧ next.reclaimed = s.reclaimed ∧ next.audit = s.audit ∧
      next.dstOk = s.dstOk ∧ next.sendRetired = s.sendRetired := by
  simp only [stagedStep]
  split <;> exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

private theorem staged_revoke_dst_deny (s : StagedState) (dst : Nat) :
    let denied := (stagedStep s (.revokeDst dst)).2
    denied.dstOk dst = false ∧ denied.sendOk = s.sendOk ∧ denied.queue = s.queue ∧
      (∀ fid slot, stagedStep denied (.sendMove fid dst slot) = (false, denied)) ∧
      (∀ fid slot er, stagedStep denied (.reserve fid dst slot er) = (false, denied)) ∧
      stagedStep denied (.recv dst) = (false, denied) := by
  let denied := (stagedStep s (.revokeDst dst)).2
  have hd : denied.dstOk dst = false := by simp [denied, stagedStep]
  refine ⟨hd, rfl, rfl, ?_, ?_, ?_⟩
  · intro fid slot; simp [stagedStep]
  · intro fid slot er; simp [stagedStep]
  · simp [stagedStep]

private theorem staged_commit_requires_both {s : StagedState} {x : XferRes}
    (h : StagedInv s) (hx : x ∈ s.xfers) (er : Bool) :
    (∃ e ∈ (stagedStep s (.commit x.xid er)).2.queue, e.origin = some x.xid) →
      s.sendOk x.slot = true ∧ s.dstOk x.dst = true := by
  intro ⟨e, he, ho⟩
  cases hb : s.sendOk x.slot && s.dstOk x.dst with
  | true => simpa only [Bool.and_eq_true] using hb
  | false =>
    rw [(staged_commit_revoked_step h hx hb er).1] at he
    exact False.elim ((h.pendClean x hx).2 e he ho)

/-- T26: granting fresh SEND authority neither issues a sequence nor changes reservations,
    queues, or kernel custody. It cannot reauthorize a pending reservation. Revoking the
    destination denies new send/reserve/receive operations, and an admitted commit of a
    pending transfer to that destination is a quarantine, not a delivery. T22's commit-time
    requirement for the reservation's own SEND slot holds in every reachable state. -/
theorem staged_grant_send_revoke_dst_sound :
    (∀ s slot, StagedInv s →
      let next := (stagedStep s (.grantSend slot)).2
      StagedInv next ∧ next.nextIpc = s.nextIpc ∧ next.nextXid = s.nextXid ∧ next.queue = s.queue ∧
      next.xfers = s.xfers ∧ next.reclaimed = s.reclaimed ∧ next.audit = s.audit ∧
      (∀ x ∈ s.xfers, next.sendOk x.slot = s.sendOk x.slot) ∧
      (stagedGrantFresh s slot = true → next.sendOk slot = true) ∧
      (s.sendRetired slot = true → stagedStep s (.grantSend slot) = (false, s))) ∧
    (∀ s dst,
      let denied := (stagedStep s (.revokeDst dst)).2
      denied.dstOk dst = false ∧ denied.sendOk = s.sendOk ∧ denied.queue = s.queue ∧
      (∀ fid slot, stagedStep denied (.sendMove fid dst slot) = (false, denied)) ∧
      (∀ fid slot er, stagedStep denied (.reserve fid dst slot er) = (false, denied)) ∧
      stagedStep denied (.recv dst) = (false, denied)) ∧
    (∀ s x, StagedInv s → x ∈ s.xfers →
      let denied := (stagedStep s (.revokeDst x.dst)).2
      let c := stagedStep denied (.commit x.xid true)
      stagedStep denied (.commit x.xid false) = (false, denied) ∧
      c.1 = true ∧ c.2.audit = s.audit ++ [.quarantine x.xid] ∧
      c.2.queue = s.queue ∧ c.2.nextIpc = s.nextIpc ∧ x.fid ∈ c.2.reclaimed ∧ x ∉ c.2.xfers ∧
      ∀ ops, NeverDelivered x (stagedRun c.2 ops)) ∧
    (∀ s ops x er, StagedInv s →
      let before := stagedRun s ops
      x ∈ before.xfers →
      (∃ e ∈ (stagedStep before (.commit x.xid er)).2.queue, e.origin = some x.xid) →
      before.sendOk x.slot = true ∧ before.dstOk x.dst = true) := by
  refine ⟨?_, staged_revoke_dst_deny, ?_, ?_⟩
  · intro s slot h
    have ⟨hi, hxid, hq, hx, hr, ha, _, _⟩ := staged_grant_preserves_payload s slot
    refine ⟨stagedStep_inv h _, hi, hxid, hq, hx, hr, ha, ?_, ?_, ?_⟩
    · intro x hmem
      by_cases hg : stagedGrantFresh s slot = true
      · simp [stagedStep, hg, staged_grant_not_pending hg hmem]
      · simp [stagedStep, hg]
    · intro hg; simp [stagedStep, hg]
    · intro hret; simp [stagedStep, stagedGrantFresh, hret]
  · intro s x h hx
    let denied := (stagedStep s (.revokeDst x.dst)).2
    have hi : StagedInv denied := stagedStep_inv h _
    have hd : (denied.sendOk x.slot && denied.dstOk x.dst) = false := by
      rw [(staged_revoke_dst_deny s x.dst).1, Bool.and_false]
    have hc := staged_commit_never_exhausted hi hx
    have ⟨hq, hseq, ha, _⟩ := staged_commit_revoked_step hi hx hd true
    have ⟨hlog, hrec, hgone⟩ := ha hc
    have hfail : stagedStep denied (.commit x.xid false) = (false, denied) := by
      simp only [stagedStep, find_of_mem hi.xSorted hx, stagedCommitFor, Bool.not_false, ↓reduceIte]
    exact ⟨hfail, hc, hlog, hq, hseq, hrec, hgone, fun ops =>
      nd_run ops _ (staged_quarantine_final hi hx hd)⟩
  · intro s ops x er h before hx hdeliver
    exact staged_commit_requires_both (stagedRun_inv ops s h) hx er hdeliver

/-! ### T23 through T26 non-vacuity -/

private def wave14Rx : ElfLoad := ⟨0x10000, 0x800, 0x1000, 0x800, 5#32⟩
private def wave14Rw : ElfLoad := ⟨0x11000, 0x1000, 0x2000, 0x800, 6#32⟩

private def wave14Ptes : List (BitVec 64) :=
  [0x2000201#64, 0x2008201#64, 0x2009200#64, 0x200a001#64] ++ List.replicate 507 0#64 ++ [0x8000000003fff201#64]

private theorem k3_fold_zeros (n : Nat) (s : K3Teardown) :
    (List.replicate n 0#64).foldl (k3ApplyPte k3PteAction) s = s := by
  induction n with
  | zero => rfl
  | succ n ih => rw [List.replicate_succ, List.foldl_cons]; exact ih

private theorem wave14_linear_reclaims :
    k3LinearTeardown wave14Ptes = { freed := [16383, 8200], status := -2 } := by
  simp only [k3LinearTeardown, wave14Ptes, List.foldl_append, k3_fold_zeros]
  rfl

private def wave14StageStart : StagedState := stagedInit (fun slot => slot == 1) (fun _ => true)

private def wave14StageTrace : List StagedOp :=
  [.reserve 7 2 1 true, .reserve 8 3 1 true, .sendMove 9 2 1, .revokeDst 2, .recv 2,
   .commit 0 false, .commit 0 true, .grantSend 3, .sendMove 10 3 3, .commit 1 true]

/-- Concrete accepted ELF/return contexts, a 512-word teardown with a static error followed
    by valid frees, and a trace with an authorized grant, quarantine, and successful commit. -/
theorem wave14_nonvacuity_witness :
    elfProfileCheck .smpNet 0x3000 [wave14Rx, wave14Rw] = true ∧
    elfProfileCheck (.boot true) 0x3000 [wave14Rx, wave14Rw] = true ∧
    elfProfileCheck .k1Host 0 [{ wave14Rx with addr := 0x400000 }, { wave14Rw with addr := 0x401000 }] = true ∧
    elfProfileCheck .k1Host 0 [{ wave14Rx with addr := 0x400000, flags := 7#32 }] = false ∧
    elfProfileCheck .k1Host 0 [{ wave14Rx with addr := 0x400000 }, { wave14Rw with addr := 0x400800 }] = false ∧
    elfProfileCheck .k3Host 0x3000 [{ wave14Rx with addr := 0x400000 }, { wave14Rw with addr := 0x401000 }] = true ∧
    elfProfileCheck .k3Host 0x1000 [{ wave14Rx with addr := 0x400000 }] = false ∧
    elfProfileCheck .k4Linked 0x4000 [ { wave14Rw with addr := 0x12000 }, { wave14Rx with memsz := 0x2000 } ] = true ∧
    elfProfileCheck .smpNet 0x3000
      [{ wave14Rw with addr := 0x10800, offset := 0x2800 }, wave14Rx] = false ∧
    elfProfileCheck .smpNet 0x3000 [{ wave14Rx with addr := 0x6000 }] = false ∧
    elfProfileCheck .smpNet 0x3000 [{ wave14Rx with addr := 0x1000000 }] = false ∧
    elfProfileCheck .smpNet 0x3000 [{ wave14Rx with addr := 0x1800000 }] = false ∧
    elfProfileCheck .smpNet 0x3000 [{ wave14Rx with addr := 0 }] = false ∧
    k3SysretOK 0x40001fff#64 0x40010000#64 0x40011000#64 0x602#64 = true ∧
    k3SysretOK 0x800000000000#64 0x40010000#64 0x40011000#64 2#64 = false ∧
    k3SysretOK 0x40000000#64 0x40010000#64 0x40011000#64 0x102#64 = false ∧
    k3SysretOK 0x40000000#64 0x40010000#64 0x40011000#64 0x3002#64 = false ∧
    k3SysretOK 0x40000000#64 0x40010000#64 0x40011000#64 0x4002#64 = false ∧
    k3SysretOK 0x40000000#64 0x40010000#64 0x40011000#64 0x40002#64 = false ∧
    k3SysretOK 0x40000000#64 0x4000ffff#64 0x40011000#64 2#64 = false ∧
    k4SysretOK 0x8000000040#64 0x8000002ff0#64 = true ∧
    bootSysretOK 0x40000040#64 0x40020000#64 true true = true ∧
    (syscallFlags 0x57700#64 0x40402#64) = 2#64 ∧ idtClacCldFlags 0x40402#64 = 2#64 ∧
    wave14Ptes.length = 512 ∧
    k3LinearTeardown wave14Ptes = { freed := [16383, 8200], status := -2 } ∧
    k3GroupTeardown k3CPteAction {} wave14Ptes = { freed := [16383, 8200], status := -2 } ∧
    StagedInv wave14StageStart ∧
    (stagedStep wave14StageStart (.grantSend 3)).1 = true ∧
    (stagedStep (stagedStep wave14StageStart (.revokeSend 1)).2 (.grantSend 1)).1 = false ∧
    (stagedRun wave14StageStart wave14StageTrace).audit =
      [.reserve 0, .reserve 1, .move 9 0, .quarantine 0, .move 10 1, .commit 1 2] ∧
    (stagedRun wave14StageStart wave14StageTrace).reclaimed = [7] ∧
    ((stagedRun wave14StageStart wave14StageTrace).queue.map (fun e => e.fid)) = [9, 10, 8] ∧
    (stagedRun wave14StageStart wave14StageTrace).nextIpc = 3 ∧
    (stagedRun wave14StageStart [.reserve 7 2 1 true, .revokeDst 2, .restoreDst 2, .commit 0 true]).audit =
      [.reserve 0, .commit 0 0] ∧
    (stagedRun wave14StageStart [.reserve 7 2 1 true, .revokeDst 2, .commit 0 true, .restoreDst 2, .commit 0 true]).audit =
      [.reserve 0, .quarantine 0] := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by simp only [wave14Ptes, List.length_append, List.length_replicate, List.length_cons, List.length_nil],
    wave14_linear_reclaims,
    ?_, stagedInit_inv _ _, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩
  rw [show k3CPteAction = k3PteAction from funext (fun pte => (k3_entry_actions_eq pte).symm),
    k3_group_eq _ rfl]
  exact wave14_linear_reclaims

/-! ### T27: Tier-1 borrowed-handle revocation non-interference -/

/-- `derive-mask` only removes K when the source is the launcher-borrowed slot. -/
def sdkDeriveMask (borrowed : Bool) (mask : BitVec 8) : BitVec 8 :=
  if borrowed then mask &&& 191#8 else mask

/-- Rights projection shared by the SDK handles and `cap_derive` slots. A hop's Boolean
    records `flags = 1` (one-shot); path, kind, GRANT, and quota checks can only reject hops. -/
def sdkDeriveRights (parentRights : BitVec 8) (borrowed : Bool) (hop : Bool × BitVec 8) : BitVec 8 :=
  let rights := parentRights &&& sdkDeriveMask borrowed hop.2
  if hop.1 then rights &&& 159#8 else rights

/-- A nonempty chain starting at the SDK boundary. New slots are not launcher-borrowed.
    Allowing arbitrarily many hops overapproximates the reference kernel's depth limit. -/
def sdkBorrowedDescendant (rootRights : BitVec 8) (first : Bool × BitVec 8)
    (later : List (Bool × BitVec 8)) : BitVec 8 :=
  later.foldl (fun parentRights hop => sdkDeriveRights parentRights false hop)
    (sdkDeriveRights rootRights true first)

inductive SdkRevokeResult where
  | dispatched | errPerm | errRights
  deriving DecidableEq

/-- For a slot-bearing handle issued to this role: only dispatch may change kernel state.
    The continuation is deliberately unconstrained, so no model of a successful revoke is needed. -/
def sdkRevokeObj {σ : Type} (borrowed : Bool) (rights : BitVec 8) (before : σ)
    (dispatch : σ → σ) : SdkRevokeResult × σ :=
  if borrowed then (.errPerm, before)
  else if (rights &&& 64#8) != 64#8 then (.errRights, before)
  else (.dispatched, dispatch before)

private theorem sdk_derive_no_k {parentRights : BitVec 8} {borrowed : Bool}
    (hop : Bool × BitVec 8) (h : borrowed = true ∨ parentRights.getLsbD 6 = false) :
    (sdkDeriveRights parentRights borrowed hop).getLsbD 6 = false := by
  rcases hop with ⟨once, mask⟩
  rcases h with rfl | hk
  · cases once <;> simp [sdkDeriveRights, sdkDeriveMask]
  · cases once <;> simp only [sdkDeriveRights, Bool.false_eq_true, ↓reduceIte,
      BitVec.getLsbD_and, hk, Bool.false_and]

private theorem sdk_chain_no_k (later : List (Bool × BitVec 8)) (rights : BitVec 8)
    (h : rights.getLsbD 6 = false) :
    (later.foldl (fun parentRights hop => sdkDeriveRights parentRights false hop) rights).getLsbD 6 = false := by
  induction later generalizing rights with
  | nil => exact h
  | cons hop later ih => exact ih _ (sdk_derive_no_k hop (Or.inr h))

/-- T27: the first `derive`, `subdir`, or `derive-oneshot` off a borrowed handle loses K.
    Every further intersection preserves its absence. Revoke on any issued descendant
    takes the `ERR_RIGHTS` branch without reaching the driver, preserving the whole prior
    state, including the object's epoch and every sibling's slot. One-shot also loses G. -/
theorem borrowed_derive_revoke_noninterference {σ : Type} (rootRights : BitVec 8)
    (first : Bool × BitVec 8) (later : List (Bool × BitVec 8)) (before : σ) (dispatch : σ → σ) :
    let rights := sdkBorrowedDescendant rootRights first later
    rights.getLsbD 6 = false ∧ sdkRevokeObj false rights before dispatch = (.errRights, before) ∧
      (∀ borrowed mask, sdkDeriveRights rootRights borrowed (true, mask) &&& 96#8 = 0#8) := by
  intro rights
  have hk : rights.getLsbD 6 = false := sdk_chain_no_k later _ (sdk_derive_no_k first (Or.inl rfl))
  have hne : rights &&& 64#8 ≠ 64#8 := by
    intro he
    have hb := congrArg (fun w : BitVec 8 => w.getLsbD 6) he
    simp only [BitVec.getLsbD_and, hk] at hb
    cases hb
  refine ⟨hk, by simp [sdkRevokeObj, hne], ?_⟩
  intro borrowed mask
  rw [show sdkDeriveRights rootRights borrowed (true, mask) =
    (rootRights &&& sdkDeriveMask borrowed mask) &&& 159#8 from rfl, BitVec.and_assoc]
  change (rootRights &&& sdkDeriveMask borrowed mask) &&& 0#8 = 0#8
  simp

/-! ### T28: VirtIO-Net DMA aperture and sticky device faults -/

/-- One captured address and length, not two observations of guest-shared descriptor words. -/
structure VnetDescriptorSample where
  vnetAddr : BitVec 64
  vnetLen : BitVec 32
  deriving DecidableEq

/-- Production `vnet_gpa`: compare before subtracting, never add untrusted address and length.
    `NET_LEN` is 0x43000. The last address with a zero-length span is not a byte of DMA. -/
def vnetGpaOK (netBase : BitVec 64) (sample : VnetDescriptorSample) : Bool :=
  let dmaBase := (netBase + 0x1000#64).toNat
  let dmaSize := 0x43000 - 0x1000
  let off := sample.vnetAddr.toNat - dmaBase
  decide (dmaBase ≤ sample.vnetAddr.toNat ∧ off ≤ dmaSize ∧ sample.vnetLen.toNat ≤ dmaSize - off)

/-- Other descriptor guards (flags, packet length, ring overlap) may veto this captured span. -/
def vnetCheckedSpan (netBase : BitVec 64) (sample : VnetDescriptorSample) (otherOK : Bool) :
    Option VnetDescriptorSample :=
  if vnetGpaOK netBase sample && otherOK then some sample else none

structure VnetFaultState where
  vnetStatus : BitVec 32
  vnetBroken : Bool
  deriving DecidableEq

def vnetNeedsReset (s : VnetFaultState) : Bool := s.vnetStatus.getLsbD 6

def vnetLatchFault (s : VnetFaultState) : VnetFaultState := ⟨s.vnetStatus ||| 64#32, true⟩

/-- `queueOK` abstracts the selected VMM-owned queue's ready/geometry checks. -/
def vnetTrafficLive (s : VnetFaultState) (queueOK : Bool) : Bool :=
  (s.vnetStatus &&& 15#32 == 15#32) && !vnetNeedsReset s && !s.vnetStatus.getLsbD 7 &&
    !s.vnetBroken && queueOK

inductive VnetTraffic where
  | idle | ringFault | descriptor (sample : VnetDescriptorSample) (otherOK : Bool)

inductive VnetAction where
  | packet (queueOK : Bool) (event : VnetTraffic)
  | statusUpdate (driverNext : BitVec 32)
  | reset

/-- Effect projection of a locked RX/TX processing step (also used by notify/poll).
    A live step may read ring metadata before discovering a fault. The optional span
    describes the descriptor buffer (RX can write a prefix of it). Status updates
    represent accepted nonzero writes after negotiation; rejected writes are no-ops.
    Queue configuration is not packet processing. Reset clears status, not `broken`. -/
def vnetActionStep (netBase : BitVec 64) (s : VnetFaultState) :
    VnetAction → VnetFaultState × Bool × Option VnetDescriptorSample
  | .packet queueOK event =>
    if vnetTrafficLive s queueOK then
      match event with
      | .idle => (s, true, none)
      | .ringFault => (vnetLatchFault s, true, none)
      | .descriptor sample otherOK =>
        match vnetCheckedSpan netBase sample otherOK with
        | none => (vnetLatchFault s, true, none)
        | some checked => (s, true, some checked)
    else (s, false, none)
  | .statusUpdate driverNext =>
    (⟨(driverNext &&& 143#32) ||| (s.vnetStatus &&& 64#32), s.vnetBroken⟩, false, none)
  | .reset => (⟨0#32, s.vnetBroken⟩, false, none)

/-- Track whether *any* step of a sequence accesses the guest rings or a descriptor buffer. -/
def vnetActionRun (netBase : BitVec 64) (s : VnetFaultState) : List VnetAction → VnetFaultState × Bool
  | [] => (s, false)
  | action :: rest =>
    let step := vnetActionStep netBase s action
    let result := vnetActionRun netBase step.1 rest
    (result.1, step.2.1 || result.2)

private theorem vnet_span_aperture {netBase : BitVec 64} {sample checked : VnetDescriptorSample}
    {otherOK : Bool} (hBase : netBase.toNat + 0x43000 < 2^64)
    (h : vnetCheckedSpan netBase sample otherOK = some checked) :
    checked = sample ∧
    ∀ i < checked.vnetLen.toNat,
      netBase.toNat + 0x1000 ≤ checked.vnetAddr.toNat + i ∧
      checked.vnetAddr.toNat + i < netBase.toNat + 0x43000 := by
  unfold vnetCheckedSpan at h
  split at h
  next ha =>
    cases h
    refine ⟨rfl, ?_⟩
    intro i hi
    simp only [Bool.and_eq_true] at ha
    have hg := ha.1
    have hStart : (netBase + 0x1000#64).toNat = netBase.toNat + 0x1000 := by
      rw [BitVec.toNat_add]
      change (netBase.toNat + 0x1000) % 2^64 = _
      exact Nat.mod_eq_of_lt (by omega)
    simp only [vnetGpaOK, decide_eq_true_eq, hStart] at hg
    omega
  next => cases h

private theorem vnet_latched (s : VnetFaultState) : vnetNeedsReset (vnetLatchFault s) = true := by
  simp [vnetNeedsReset, vnetLatchFault]

private theorem vnet_latched_step {netBase : BitVec 64} {s : VnetFaultState}
    (hs : vnetNeedsReset s = true) (action : VnetAction) (hne : action ≠ .reset) :
    let step := vnetActionStep netBase s action
    vnetNeedsReset step.1 = true ∧ step.2 = (false, none) := by
  cases action with
  | packet queueOK event => simp [vnetActionStep, vnetTrafficLive, hs]
  | statusUpdate driverNext =>
    simp [vnetActionStep, vnetNeedsReset, show s.vnetStatus.getLsbD 6 = true from hs]
  | reset => exact (hne rfl).elim

private theorem vnet_latched_trace (netBase : BitVec 64) (ops : List VnetAction) (s : VnetFaultState)
    (hs : vnetNeedsReset s = true) (hn : .reset ∉ ops) :
    let result := vnetActionRun netBase s ops
    vnetNeedsReset result.1 = true ∧ result.2 = false := by
  induction ops generalizing s with
  | nil => exact ⟨hs, rfl⟩
  | cons action rest ih =>
    have hne : action ≠ .reset := fun he => hn (he ▸ List.mem_cons_self)
    have hrest : .reset ∉ rest := fun hm => hn (List.mem_cons_of_mem action hm)
    have ⟨hbit, heffect⟩ := vnet_latched_step (netBase := netBase) hs action hne
    have ⟨hfinal, hram⟩ := ih _ hbit hrest
    exact ⟨hfinal, by simp [vnetActionRun, heffect, hram]⟩

/-- T28: checked RX/TX bytes use the checked sample and are strictly beyond the service
    control page. Malformed ring/descriptor steps latch DEVICE_NEEDS_RESET and broken;
    until a status-zero device reset, every subsequent packet step is RAM-silent, even
    across arbitrary nonreset status writes. The host fault flag is not cleared by reset. -/
theorem vnet_dma_exclusion_reset_latching (netBase : BitVec 64) (s : VnetFaultState) :
    (netBase.toNat + 0x43000 < 2^64 → ∀ sample checked otherOK,
      vnetCheckedSpan netBase sample otherOK = some checked → checked = sample ∧
      ∀ i < checked.vnetLen.toNat,
        netBase.toNat + 0x1000 ≤ checked.vnetAddr.toNat + i ∧
        checked.vnetAddr.toNat + i < netBase.toNat + 0x43000) ∧
    (∀ queueOK sample otherOK checked,
      (vnetActionStep netBase s (.packet queueOK (.descriptor sample otherOK))).2.2 = some checked →
      vnetCheckedSpan netBase sample otherOK = some checked) ∧
    (∀ queueOK, vnetTrafficLive s queueOK = true →
      vnetActionStep netBase s (.packet queueOK .ringFault) = (vnetLatchFault s, true, none) ∧
      (∀ sample otherOK, vnetCheckedSpan netBase sample otherOK = none →
        vnetActionStep netBase s (.packet queueOK (.descriptor sample otherOK)) =
          (vnetLatchFault s, true, none))) ∧
    vnetNeedsReset (vnetLatchFault s) = true ∧ (vnetLatchFault s).vnetBroken = true ∧
    (∀ ops, vnetNeedsReset s = true → .reset ∉ ops →
      let result := vnetActionRun netBase s ops
      vnetNeedsReset result.1 = true ∧ result.2 = false) ∧
    vnetNeedsReset (vnetActionStep netBase s .reset).1 = false ∧
    (vnetActionStep netBase s .reset).1.vnetBroken = s.vnetBroken := by
  refine ⟨fun h _ _ _ => vnet_span_aperture h, ?_, ?_, vnet_latched s, rfl,
    fun ops hs hn => vnet_latched_trace netBase ops s hs hn, by simp [vnetNeedsReset, vnetActionStep], rfl⟩
  · intro queueOK sample otherOK checked h
    by_cases hl : vnetTrafficLive s queueOK = true
    · cases hd : vnetCheckedSpan netBase sample otherOK <;> simp [vnetActionStep, hl, hd] at h ⊢
      exact h
    · simp [vnetActionStep, hl] at h
  · intro queueOK hlive
    exact ⟨by simp [vnetActionStep, hlive], fun sample otherOK h => by simp [vnetActionStep, hlive, h]⟩

/-! ### T29: KVM port and run-buffer policy; hybrid memslot partition -/

/-- The x86-64 `struct kvm_run.io` integer widths, before any payload access. -/
structure KvmExitFields where
  ioPort : BitVec 16
  ioDirection : BitVec 8
  ioSize : BitVec 8
  ioCount : BitVec 32
  ioOffset : BitVec 64

def kvmBootPortOK (io : KvmExitFields) (packedTx dlab : Bool) : Bool :=
  let p := io.ioPort.toNat
  let dir := io.ioDirection.toNat
  let sz := io.ioSize.toNat
  let cnt := io.ioCount.toNat
  let reg := p - 0x3f8
  decide (0 < cnt ∧ (dir = 0 ∨ dir = 1)) &&
    (if p = 0x604 then decide (cnt = 1 ∧ dir = 1 ∧ sz = 2)
     else decide (0x3f8 ≤ p ∧ p ≤ 0x3ff) &&
       (if dir = 0 then decide (cnt = 1 ∧ sz = 1)
        else if cnt ≠ 1 then decide (cnt ≤ 16 ∧ reg = 0 ∧ sz = 1) && !dlab
        else if sz = 1 then decide (reg ≠ 5 ∧ reg ≠ 6)
        else decide (reg = 0 ∧ (sz = 2 ∨ sz = 4)) && !dlab && packedTx))

/-- SMP+Net has no packed TX extension. The modeled check precedes the scripted UART. -/
def kvmSmpPortOK (io : KvmExitFields) : Bool :=
  let p := io.ioPort.toNat
  let dir := io.ioDirection.toNat
  let sz := io.ioSize.toNat
  let cnt := io.ioCount.toNat
  decide ((dir = 0 ∨ dir = 1) ∧ 0 < cnt ∧ (sz = 1 ∨ sz = 2 ∨ sz = 4)) &&
    (if p = 0x604 then decide (dir = 1 ∧ sz = 2 ∧ cnt = 1)
     else decide (0x3f8 ≤ p ∧ p ≤ 0x3ff ∧ sz = 1))

/-- `sizeof *run` and mmap size are host parameters. The C product is widened to u64. -/
def kvmIoPayloadOK (io : KvmExitFields) (runHdr mmapSize : BitVec 64) : Bool :=
  let off := io.ioOffset.toNat
  let bytes := (BitVec.ofNat 64 (io.ioSize.toNat * io.ioCount.toNat)).toNat
  decide (runHdr.toNat ≤ off ∧ off ≤ mmapSize.toNat ∧ bytes ≤ mmapSize.toNat - off)

def kvmBootExitOK (io : KvmExitFields) (packedTx dlab : Bool) (runHdr mmapSize : BitVec 64) : Bool :=
  kvmBootPortOK io packedTx dlab && kvmIoPayloadOK io runHdr mmapSize

def kvmSmpExitOK (io : KvmExitFields) (runHdr mmapSize : BitVec 64) : Bool :=
  kvmSmpPortOK io && kvmIoPayloadOK io runHdr mmapSize

def kvmHybridSpanOK (rwStart rwEnd : BitVec 64) : Bool :=
  decide (0x7000 < rwStart.toNat ∧ rwStart.toNat < rwEnd.toNat ∧ rwEnd.toNat ≤ 0x7fe000) &&
    (((rwStart ||| rwEnd) &&& 4095#64) == 0#64)

private theorem kvm_boot_port_sound {io : KvmExitFields} {packedTx dlab : Bool}
    (h : kvmBootPortOK io packedTx dlab = true) :
    (io.ioPort.toNat = 0x604 ∧ io.ioDirection.toNat = 1 ∧ io.ioSize.toNat = 2 ∧ io.ioCount.toNat = 1) ∨
    (0x3f8 ≤ io.ioPort.toNat ∧ io.ioPort.toNat ≤ 0x3ff ∧
      (io.ioSize.toNat = 1 ∨ (io.ioPort.toNat = 0x3f8 ∧ io.ioDirection.toNat = 1 ∧
        io.ioCount.toNat = 1 ∧ packedTx = true ∧ dlab = false ∧
        (io.ioSize.toNat = 2 ∨ io.ioSize.toNat = 4)))) := by
  simp only [kvmBootPortOK, Bool.and_eq_true, decide_eq_true_eq] at h
  rcases h with ⟨⟨_, hdir⟩, hp⟩
  split at hp
  next hacpi =>
    simp only [decide_eq_true_eq] at hp
    exact Or.inl ⟨hacpi, hp.2.1, hp.2.2, hp.1⟩
  next _ =>
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hp
    refine Or.inr ⟨hp.1.1, hp.1.2, ?_⟩
    have hg := hp.2
    split at hg
    next _ =>
      simp only [decide_eq_true_eq] at hg
      exact Or.inl hg.2
    next hnIn =>
      split at hg
      next _ =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hg
        exact Or.inl hg.1.2.2
      next hnCount =>
        split at hg
        next hs => exact Or.inl hs
        next _ =>
          simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at hg
          exact Or.inr ⟨by have := hp.1.1; have := hg.1.1.1; omega,
            hdir.resolve_left hnIn, by omega, hg.2, hg.1.2, hg.1.1.2⟩

private theorem kvm_smp_port_sound {io : KvmExitFields} (h : kvmSmpPortOK io = true) :
    (io.ioPort.toNat = 0x604 ∧ io.ioDirection.toNat = 1 ∧ io.ioSize.toNat = 2 ∧ io.ioCount.toNat = 1) ∨
    (0x3f8 ≤ io.ioPort.toNat ∧ io.ioPort.toNat ≤ 0x3ff ∧ io.ioSize.toNat = 1) := by
  simp only [kvmSmpPortOK, Bool.and_eq_true, decide_eq_true_eq] at h
  have hp := h.2
  split at hp
  next hacpi => exact Or.inl ⟨hacpi, of_decide_eq_true hp⟩
  next _ => exact Or.inr (of_decide_eq_true hp)

/-- The half-open byte interval fits the mapping; both the widening product and the
    mathematical exclusive end (if formed) fit in u64 without reduction. -/
def KvmIoInBounds (io : KvmExitFields) (runHdr mmapSize : BitVec 64) : Prop :=
  let bytes := io.ioSize.toNat * io.ioCount.toNat
  runHdr.toNat ≤ io.ioOffset.toNat ∧ io.ioOffset.toNat + bytes ≤ mmapSize.toNat ∧
    bytes < 2^64 ∧ io.ioOffset.toNat + bytes < 2^64

private theorem kvm_payload_sound {io : KvmExitFields} {runHdr mmapSize : BitVec 64}
    (h : kvmIoPayloadOK io runHdr mmapSize = true) : KvmIoInBounds io runHdr mmapSize := by
  have hSize := io.ioSize.isLt
  have hCount := io.ioCount.isLt
  have hProduct : io.ioSize.toNat * io.ioCount.toNat ≤ 255 * 4294967295 :=
    Nat.mul_le_mul (by omega) (by omega)
  have hBytes : io.ioSize.toNat * io.ioCount.toNat < 2^64 := by omega
  have hMmap := mmapSize.isLt
  simp only [kvmIoPayloadOK, decide_eq_true_eq, BitVec.toNat_ofNat, Nat.mod_eq_of_lt hBytes] at h
  exact ⟨h.1, by omega, hBytes, by omega⟩

/-- Describe the three registered spans in address order: the dirty low slot 1, hot RW
    slot 0, and dirty high slot 2. Nat coordinates are byte offsets in the guest RAM. -/
def KvmHybridPartition (rwStart rwEnd : Nat) : Prop :=
  (∃ lo mid hi : Nat, lo < rwStart ∧ (rwStart ≤ mid ∧ mid < rwEnd) ∧
    (rwEnd ≤ hi ∧ hi < 0x800000)) ∧
  rwStart % 4096 = 0 ∧ rwEnd % 4096 = 0 ∧ (0x800000 : Nat) % 4096 = 0 ∧
  (∀ p : Nat,
    let lo := p < rwStart
    let mid := rwStart ≤ p ∧ p < rwEnd
    let hi := rwEnd ≤ p ∧ p < 0x800000
    ((lo ∨ mid ∨ hi) ↔ p < 0x800000) ∧ ¬(lo ∧ mid) ∧ ¬(lo ∧ hi) ∧ ¬(mid ∧ hi))

private theorem kvm_hybrid_partition {rwStart rwEnd : BitVec 64}
    (h : kvmHybridSpanOK rwStart rwEnd = true) : KvmHybridPartition rwStart.toNat rwEnd.toNat := by
  simp only [kvmHybridSpanOK, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at h
  have ⟨⟨hlo, hm, hhi⟩, ha⟩ := h
  have ha' := congrArg BitVec.toNat ha
  rw [BitVec.toNat_and, BitVec.toNat_or] at ha'
  change (rwStart.toNat ||| rwEnd.toNat) &&& (2^12 - 1) = 0 at ha'
  rw [Nat.and_two_pow_sub_one_eq_mod, Nat.or_mod_two_pow, Nat.or_eq_zero_iff] at ha'
  refine ⟨⟨0, rwStart.toNat, rwEnd.toNat, by omega, ⟨Nat.le_refl _, hm⟩,
    ⟨Nat.le_refl _, by omega⟩⟩, ha'.1, ha'.2, rfl, ?_⟩
  intro p
  dsimp
  omega

/-- T29: boot and SMP+Net I/O admit only their COM1/ACPI shapes and in-bounds nonwrapping
    payloads. The hybrid layout guard gives a page-aligned, disjoint, gap-free partition
    of the 8 MiB GPA interval, with all three memslots nonempty. -/
theorem kvm_io_policy_hybrid_partition_sound :
    (∀ io packedTx dlab runHdr mmapSize, kvmBootExitOK io packedTx dlab runHdr mmapSize = true →
      KvmIoInBounds io runHdr mmapSize ∧
      ((io.ioPort.toNat = 0x604 ∧ io.ioDirection.toNat = 1 ∧ io.ioSize.toNat = 2 ∧ io.ioCount.toNat = 1) ∨
       (0x3f8 ≤ io.ioPort.toNat ∧ io.ioPort.toNat ≤ 0x3ff ∧
         (io.ioSize.toNat = 1 ∨ (io.ioPort.toNat = 0x3f8 ∧ io.ioDirection.toNat = 1 ∧
           io.ioCount.toNat = 1 ∧ packedTx = true ∧ dlab = false ∧
           (io.ioSize.toNat = 2 ∨ io.ioSize.toNat = 4)))))) ∧
    (∀ io runHdr mmapSize, kvmSmpExitOK io runHdr mmapSize = true →
      KvmIoInBounds io runHdr mmapSize ∧
      ((io.ioPort.toNat = 0x604 ∧ io.ioDirection.toNat = 1 ∧ io.ioSize.toNat = 2 ∧ io.ioCount.toNat = 1) ∨
       (0x3f8 ≤ io.ioPort.toNat ∧ io.ioPort.toNat ≤ 0x3ff ∧ io.ioSize.toNat = 1))) ∧
    (∀ rwStart rwEnd, kvmHybridSpanOK rwStart rwEnd = true → KvmHybridPartition rwStart.toNat rwEnd.toNat) := by
  refine ⟨?_, ?_, fun _ _ => kvm_hybrid_partition⟩
  · intro io packedTx dlab runHdr mmapSize h
    simp only [kvmBootExitOK, Bool.and_eq_true] at h
    exact ⟨kvm_payload_sound h.2, kvm_boot_port_sound h.1⟩
  · intro io runHdr mmapSize h
    simp only [kvmSmpExitOK, Bool.and_eq_true] at h
    exact ⟨kvm_payload_sound h.2, kvm_smp_port_sound h.1⟩

/-! ### T30: Layer-1 snapshot delegation forest and epoch guards -/

/-- Decoded fields from the Layer-1 snapshot tables. Numeric IDs represent canonical keys. -/
structure OsSnapshotObject where
  snapOid : Nat
  snapObjEpoch : Nat
  snapObjActive : Bool

structure OsSnapshotCap where
  snapNum : Nat
  snapParent : Option Nat
  snapCapOid : Nat
  snapCapEpoch : Nat
  snapRights : BitVec 8
  snapSlotEpoch : Nat
  snapCapActive : Bool

structure OsSnapshotTables where
  snapCaps : List OsSnapshotCap
  snapObjs : List OsSnapshotObject
  snapNextCap : Nat

def snapshotSlotAt (s : OsSnapshotTables) (key : Nat) : Option OsSnapshotCap :=
  s.snapCaps.find? (fun c => c.snapNum == key)

def snapshotObjectAt (s : OsSnapshotTables) (key : Nat) : Option OsSnapshotObject :=
  s.snapObjs.find? (fun o => o.snapOid == key)

/-- Object ID and rights of the seven immutable boot grants, omitting the owner labels. -/
def snapshotBootAuthority : Nat → Nat × BitVec 8
  | 1 => (1, 99#8)
  | 2 => (1, 1#8)
  | 3 => (2, 56#8)
  | 4 => (2, 24#8)
  | 5 => (3, 3#8)
  | 6 => (4, 128#8)
  | 7 => (2, 56#8)
  | _ => (0, 0#8)

def snapshotParentOK (s : OsSnapshotTables) (c : OsSnapshotCap) : Bool :=
  if c.snapNum ≤ 7 then
    c.snapParent.isNone && c.snapCapOid == (snapshotBootAuthority c.snapNum).1 &&
      c.snapRights == (snapshotBootAuthority c.snapNum).2 && c.snapCapEpoch == 1
  else
    match c.snapParent with
    | none => false
    | some pnum =>
      decide (1 ≤ pnum ∧ pnum < c.snapNum) &&
        match snapshotSlotAt s pnum with
        | none => false
        | some p => p.snapCapOid == c.snapCapOid && p.snapCapEpoch == c.snapCapEpoch &&
          (p.snapRights &&& 32#8) == 32#8 && (p.snapRights &&& c.snapRights) == c.snapRights

def snapshotSlotEpochOK (c : OsSnapshotCap) : Bool :=
  if c.snapCapActive then c.snapSlotEpoch == 1
  else decide (1 < c.snapSlotEpoch ∧ c.snapSlotEpoch ≤ 1000000000000)

def snapshotObjectEpochOK (o : OsSnapshotObject) : Bool :=
  decide (1 ≤ o.snapObjEpoch ∧ o.snapObjEpoch ≤ 1000000000000) &&
    (o.snapObjActive || o.snapObjEpoch == 1000000000000)

def snapshotCapEpochOK (s : OsSnapshotTables) (c : OsSnapshotCap) : Bool :=
  match snapshotObjectAt s c.snapCapOid with
  | none => false
  | some o => decide (1 ≤ c.snapCapEpoch ∧ c.snapCapEpoch ≤ o.snapObjEpoch)

/-- Security projection of `caps-p`, `parent-p`, and `objects-p`. JSON shape, map-key
    uniqueness, other namespaces, and owner/boot metadata outside these fields are omitted. -/
def snapshotTablesOK (s : OsSnapshotTables) : Bool :=
  s.snapObjs.all snapshotObjectEpochOK &&
    s.snapCaps.all (fun c => decide (1 ≤ c.snapNum ∧ c.snapNum < s.snapNextCap) &&
      snapshotCapEpochOK s c && snapshotSlotEpochOK c && snapshotParentOK s c)

/-- Every hop follows the same parent key and lookup used by the validator and kernel. -/
inductive SnapshotAncestor (s : OsSnapshotTables) : OsSnapshotCap → Nat → OsSnapshotCap → Prop where
  | here (c : OsSnapshotCap) : SnapshotAncestor s c 0 c
  | up {c p a : OsSnapshotCap} {n : Nat} (key : c.snapParent = some p.snapNum)
      (lookupParent : snapshotSlotAt s p.snapNum = some p) (tailPath : SnapshotAncestor s p n a) :
      SnapshotAncestor s c (n + 1) a

private theorem snapshot_cap_checked {s : OsSnapshotTables} {c : OsSnapshotCap}
    (h : snapshotTablesOK s = true) (hc : c ∈ s.snapCaps) :
    (1 ≤ c.snapNum ∧ c.snapNum < s.snapNextCap) ∧ snapshotCapEpochOK s c = true ∧
    snapshotSlotEpochOK c = true ∧ snapshotParentOK s c = true := by
  simp only [snapshotTablesOK, Bool.and_eq_true, List.all_eq_true, decide_eq_true_eq] at h
  exact ⟨(h.2 c hc).1.1.1, (h.2 c hc).1.1.2, (h.2 c hc).1.2, (h.2 c hc).2⟩

private theorem snapshot_parent_checked {s : OsSnapshotTables} {c : OsSnapshotCap} {pn : Nat}
    (h : snapshotTablesOK s = true) (hc : c ∈ s.snapCaps) (hk : c.snapParent = some pn) :
    pn < c.snapNum ∧ ∃ p, snapshotSlotAt s pn = some p ∧ p.snapNum = pn ∧
      p.snapCapOid = c.snapCapOid ∧ p.snapCapEpoch = c.snapCapEpoch ∧
      p.snapRights &&& 32#8 = 32#8 ∧ p.snapRights &&& c.snapRights = c.snapRights := by
  have hp := (snapshot_cap_checked h hc).2.2.2
  by_cases hroot : c.snapNum ≤ 7
  · simp [snapshotParentOK, hroot, hk] at hp
  · simp only [snapshotParentOK, hroot, ↓reduceIte, hk, Bool.and_eq_true, decide_eq_true_eq] at hp
    refine ⟨hp.1.2, ?_⟩
    cases he : snapshotSlotAt s pn with
    | none => simp [he] at hp
    | some p =>
      have hkey := List.find?_some he
      simp only [beq_iff_eq] at hkey
      simp only [he, Bool.and_eq_true, beq_iff_eq] at hp
      exact ⟨p, rfl, hkey, hp.2.1.1.1, hp.2.1.1.2, hp.2.1.2, hp.2.2⟩

private theorem snapshot_ancestor_sound {s : OsSnapshotTables} {c a : OsSnapshotCap} {n : Nat}
    (h : snapshotTablesOK s = true) (hc : c ∈ s.snapCaps) (path : SnapshotAncestor s c n a) :
    n + a.snapNum ≤ c.snapNum ∧ a.snapRights &&& c.snapRights = c.snapRights ∧
    a.snapCapOid = c.snapCapOid ∧ a.snapCapEpoch = c.snapCapEpoch := by
  induction path with
  | here c => exact ⟨by omega, BitVec.and_self, rfl, rfl⟩
  | @up c p a n hkey hlookup _ ih =>
    obtain ⟨hlt, q, hq, _, hoid, hep, _, hr⟩ := snapshot_parent_checked h hc hkey
    have he : p = q := Option.some.inj (hlookup.symm.trans hq)
    subst q
    obtain ⟨hn, hAtten, hObj, hEpoch⟩ := ih (List.mem_of_find?_eq_some hlookup)
    refine ⟨by omega, ?_, hObj.trans hoid, hEpoch.trans hep⟩
    calc
      a.snapRights &&& c.snapRights = a.snapRights &&& (p.snapRights &&& c.snapRights) := by rw [hr]
      _ = (a.snapRights &&& p.snapRights) &&& c.snapRights := (BitVec.and_assoc _ _ _).symm
      _ = c.snapRights := by rw [hAtten, hr]

private theorem snapshot_reaches_root {s : OsSnapshotTables} (h : snapshotTablesOK s = true)
    (fuel : Nat) (c : OsSnapshotCap) (hc : c ∈ s.snapCaps) (hf : c.snapNum ≤ fuel) :
    ∃ n ≤ c.snapNum, ∃ root, SnapshotAncestor s c n root ∧ root.snapParent = none := by
  induction fuel generalizing c with
  | zero => have := (snapshot_cap_checked h hc).1.1; omega
  | succ fuel ih =>
    cases hk : c.snapParent with
    | none => exact ⟨0, Nat.zero_le _, c, .here c, hk⟩
    | some pn =>
      obtain ⟨hlt, p, hp, hnum, _⟩ := snapshot_parent_checked h hc hk
      obtain ⟨n, hn, root, hpath, hroot⟩ := ih p (List.mem_of_find?_eq_some hp) (by omega)
      have hlookup : snapshotSlotAt s p.snapNum = some p := hnum ▸ hp
      have hkey : c.snapParent = some p.snapNum := hnum ▸ hk
      exact ⟨n + 1, by omega, root, .up hkey hlookup hpath, hroot⟩

/-- T30: accepted parent lookups form a forest: every walk reaches a root within its
    starting slot number of hops, and every positive-length walk strictly decreases that
    number. Ancestors contain the descendant's rights on the same object and object epoch.
    Active and inactive slots have different epoch rules; an inactive object is saturated. -/
theorem snapshot_delegation_forest_epochs_sound (s : OsSnapshotTables) (h : snapshotTablesOK s = true) :
    (∀ c ∈ s.snapCaps, ∃ n ≤ c.snapNum, ∃ root, SnapshotAncestor s c n root ∧ root.snapParent = none) ∧
    (∀ c ∈ s.snapCaps, ∀ a n, SnapshotAncestor s c n a →
      n + a.snapNum ≤ c.snapNum ∧ (0 < n → a.snapNum < c.snapNum) ∧
      a.snapRights &&& c.snapRights = c.snapRights ∧
      a.snapCapOid = c.snapCapOid ∧ a.snapCapEpoch = c.snapCapEpoch) ∧
    (∀ c ∈ s.snapCaps, (c.snapCapActive = true → c.snapSlotEpoch = 1) ∧
      (c.snapCapActive = false → 1 < c.snapSlotEpoch) ∧
      ∃ o, snapshotObjectAt s c.snapCapOid = some o ∧ 1 ≤ c.snapCapEpoch ∧ c.snapCapEpoch ≤ o.snapObjEpoch) ∧
    (∀ o ∈ s.snapObjs, o.snapObjActive = false → o.snapObjEpoch = 1000000000000) := by
  refine ⟨fun c hc => snapshot_reaches_root h c.snapNum c hc (Nat.le_refl _), ?_, ?_, ?_⟩
  · intro c hc a n path
    obtain ⟨hn, hr, ho, he⟩ := snapshot_ancestor_sound h hc path
    exact ⟨hn, by omega, hr, ho, he⟩
  · intro c hc
    obtain ⟨_, hep, hslot, _⟩ := snapshot_cap_checked h hc
    refine ⟨fun hact => ?_, fun hinact => ?_, ?_⟩
    · simpa [snapshotSlotEpochOK, hact] using hslot
    · simp [snapshotSlotEpochOK, hinact] at hslot
      exact hslot.1
    · unfold snapshotCapEpochOK at hep
      cases he : snapshotObjectAt s c.snapCapOid with
      | none => simp [he] at hep
      | some o => exact ⟨o, rfl, by simpa [he] using hep⟩
  · intro o ho ha
    simp only [snapshotTablesOK, Bool.and_eq_true, List.all_eq_true] at h
    have he := h.1 o ho
    simp [snapshotObjectEpochOK, ha] at he
    exact he.2

/-! ### T27 through T30 non-vacuity -/

private def wave16RevokeEffect (s : Nat × List Nat) : Nat × List Nat := (s.1 + 1, s.2)

private def wave16DmaBase : BitVec 64 := 0x1800000#64
private def wave16DmaGood : VnetDescriptorSample := ⟨0x1803000#64, 64#32⟩
private def wave16DmaBad : VnetDescriptorSample := ⟨0x1800fff#64, 64#32⟩
private def wave16VnetLive : VnetFaultState := ⟨15#32, false⟩
private def wave16VnetFaulted : VnetFaultState :=
  (vnetActionStep wave16DmaBase wave16VnetLive (.packet true (.descriptor wave16DmaBad true))).1

private def wave16BootIo : KvmExitFields := ⟨0x3f8#16, 1#8, 4#8, 1#32, 0x1000#64⟩
private def wave16IoHdr : BitVec 64 := 0x800#64
private def wave16IoMap : BitVec 64 := 0x1004#64

private def wave16RootCap (key : Nat) : OsSnapshotCap :=
  ⟨key, none, (snapshotBootAuthority key).1, 1, (snapshotBootAuthority key).2, 1, true⟩

private def wave16Cap8 : OsSnapshotCap := ⟨8, some 1, 1, 1, 35#8, 2, false⟩
private def wave16Cap9 : OsSnapshotCap := ⟨9, some 8, 1, 1, 1#8, 1, true⟩
private def wave16BootCaps : List OsSnapshotCap := [1, 2, 3, 4, 5, 6, 7].map wave16RootCap
private def wave16ObjRows : List OsSnapshotObject :=
  [⟨1, 1, true⟩, ⟨2, 1, true⟩, ⟨3, 1, true⟩, ⟨4, 1000000000000, false⟩]

private def wave16Snapshot : OsSnapshotTables := ⟨wave16BootCaps ++ [wave16Cap8, wave16Cap9], wave16ObjRows, 10⟩

/-- Accepted and rejected examples use the same executable projections as T27 through T30.
    The RAM-silent suffix starts after the faulting packet, which itself may read rings. -/
theorem wave16_nonvacuity_witness :
    sdkBorrowedDescendant 99#8 (false, 255#8) [(false, 255#8), (false, 33#8)] = 33#8 ∧
    sdkBorrowedDescendant 99#8 (true, 255#8) [] = 3#8 ∧
    sdkRevokeObj false (sdkBorrowedDescendant 99#8 (false, 255#8) [(false, 255#8)])
      (5, [7, 8]) wave16RevokeEffect = (.errRights, (5, [7, 8])) ∧
    sdkRevokeObj true 99#8 (5, [7, 8]) wave16RevokeEffect = (.errPerm, (5, [7, 8])) ∧
    sdkRevokeObj false 99#8 (5, [7, 8]) wave16RevokeEffect = (.dispatched, (6, [7, 8])) ∧
    vnetGpaOK wave16DmaBase ⟨0x1801000#64, 1#32⟩ = true ∧
    vnetGpaOK wave16DmaBase ⟨0x1842fff#64, 1#32⟩ = true ∧
    vnetGpaOK wave16DmaBase ⟨0x1843000#64, 1#32⟩ = false ∧
    vnetGpaOK wave16DmaBase ⟨0xffffffffffffffff#64, 2#32⟩ = false ∧
    vnetActionStep wave16DmaBase wave16VnetLive (.packet true (.descriptor wave16DmaGood true)) =
      (wave16VnetLive, true, some wave16DmaGood) ∧
    vnetActionStep wave16DmaBase wave16VnetLive (.packet true .ringFault) = (⟨79#32, true⟩, true, none) ∧
    wave16VnetFaulted = ⟨79#32, true⟩ ∧
    vnetActionRun wave16DmaBase wave16VnetFaulted [.statusUpdate 15#32, .packet true .idle,
      .packet true (.descriptor wave16DmaGood true)] = (⟨79#32, true⟩, false) ∧
    vnetActionStep wave16DmaBase wave16VnetFaulted .reset = (⟨0#32, true⟩, false, none) ∧
    kvmBootExitOK wave16BootIo true false wave16IoHdr wave16IoMap = true ∧
    kvmBootExitOK wave16BootIo false false wave16IoHdr wave16IoMap = false ∧
    kvmBootExitOK wave16BootIo true true wave16IoHdr wave16IoMap = false ∧
    kvmBootExitOK { wave16BootIo with ioPort := 0x604#16, ioSize := 2#8 }
      false false wave16IoHdr wave16IoMap = true ∧
    kvmSmpExitOK wave16BootIo wave16IoHdr wave16IoMap = false ∧
    kvmSmpExitOK { wave16BootIo with ioSize := 1#8 } wave16IoHdr wave16IoMap = true ∧
    ([0xf4#16, 0x80#16, 0x21#16].all (fun p =>
      let io := { wave16BootIo with ioPort := p, ioSize := 1#8 }
      !kvmBootExitOK io false false wave16IoHdr wave16IoMap && !kvmSmpExitOK io wave16IoHdr wave16IoMap)) = true ∧
    kvmIoPayloadOK wave16BootIo wave16IoHdr 0x1003#64 = false ∧
    kvmIoPayloadOK { wave16BootIo with ioOffset := 0x7ff#64 } wave16IoHdr wave16IoMap = false ∧
    kvmIoPayloadOK { wave16BootIo with ioOffset := 0xffffffffffffffff#64 }
      wave16IoHdr 0xffffffffffffffff#64 = false ∧
    kvmHybridSpanOK 0x8000#64 0x7fe000#64 = true ∧
    kvmHybridSpanOK 0x100001#64 0x120000#64 = false ∧
    kvmHybridSpanOK 0x100000#64 0x100000#64 = false ∧
    kvmHybridSpanOK 0x100000#64 0x800000#64 = false ∧
    snapshotTablesOK wave16Snapshot = true ∧
    snapshotTablesOK { wave16Snapshot with snapCaps := wave16BootCaps ++
      [{ wave16Cap8 with snapParent := some 9 }, { wave16Cap9 with snapRights := 35#8 }] } = false ∧
    snapshotTablesOK { wave16Snapshot with snapCaps := wave16BootCaps ++
      [{ wave16Cap8 with snapParent := some 2, snapRights := 1#8 },
       { wave16Cap9 with snapParent := some 1 }] } = false ∧
    snapshotTablesOK { wave16Snapshot with snapCaps := wave16BootCaps ++
      [wave16Cap8, { wave16Cap9 with snapRights := 65#8 }] } = false ∧
    snapshotTablesOK { wave16Snapshot with snapCaps := wave16BootCaps ++
      [{ wave16Cap8 with snapSlotEpoch := 1 }, wave16Cap9] } = false ∧
    snapshotTablesOK { wave16Snapshot with snapCaps := wave16BootCaps ++
      [wave16Cap8, { wave16Cap9 with snapSlotEpoch := 2 }] } = false ∧
    snapshotTablesOK { wave16Snapshot with snapObjs :=
      [⟨1, 1, true⟩, ⟨2, 1, true⟩, ⟨3, 1, true⟩, ⟨4, 999999999999, false⟩] } = false ∧
    SnapshotAncestor wave16Snapshot wave16Cap9 2 (wave16RootCap 1) := by
  have hpath : SnapshotAncestor wave16Snapshot wave16Cap9 2 (wave16RootCap 1) :=
    .up (p := wave16Cap8) rfl rfl (.up (p := wave16RootCap 1) rfl rfl (.here _))
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
    by decide, by decide, by decide, by decide, hpath⟩

/-! ### T31: Canonical VFS paths and host adapter confinement -/

abbrev OsBytes := List Nat
abbrev OsPath := List OsBytes

/-- Segment-boundary projection of `segs-scan`: printable ASCII, no navigation or separators. -/
def osSegmentOK (seg : OsBytes) : Bool :=
  decide (0 < seg.length ∧ seg.length ≤ 255 ∧ seg ≠ [46] ∧ seg ≠ [46, 46]) &&
    seg.all (fun b => decide (32 ≤ b ∧ b ≤ 126 ∧ b ≠ 47 ∧ b ≠ 92))

def osRelativePath (raw : OsBytes) : Option OsPath :=
  let ss := raw.splitOn 47
  if raw.length ≤ 1024 && ss.length ≤ 32 && ss.all osSegmentOK then some ss else none

def osCanonicalPath : OsBytes → Option OsPath
  | 47 :: [] => some []
  | 47 :: tail => if tail.length < 1024 then osRelativePath tail else none
  | _ => none

private theorem os_relative_path_sound {raw : OsBytes} {ss : OsPath}
    (h : osRelativePath raw = some ss) :
    raw = [47].intercalate ss ∧ ss ≠ [] ∧ ss.length ≤ 32 ∧
      ∀ seg ∈ ss, 0 < seg.length ∧ seg.length ≤ 255 ∧ seg ≠ [46] ∧ seg ≠ [46, 46] ∧
        ∀ b ∈ seg, 32 ≤ b ∧ b ≤ 126 ∧ b ≠ 47 ∧ b ≠ 92 := by
  dsimp [osRelativePath] at h
  split at h
  next hg =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at hg
    cases h
    refine ⟨(List.intercalate_splitOn 47).symm, List.splitOn_ne_nil 47 raw, hg.1.2, ?_⟩
    intro seg hs
    have hv := hg.2 seg hs
    simp only [osSegmentOK, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at hv
    exact ⟨hv.1.1, hv.1.2.1, hv.1.2.2.1, hv.1.2.2.2, hv.2⟩
  next _ => cases h

private theorem os_canonical_path_sound {raw : OsBytes} {ss : OsPath}
    (h : osCanonicalPath raw = some ss) :
    raw = 47 :: [47].intercalate ss ∧ raw.length ≤ 1024 ∧ ss.length ≤ 32 ∧
      (ss = [] ↔ raw = [47]) ∧
      ∀ seg ∈ ss, 0 < seg.length ∧ seg.length ≤ 255 ∧ seg ≠ [46] ∧ seg ≠ [46, 46] ∧
        ∀ b ∈ seg, 32 ≤ b ∧ b ≤ 126 ∧ b ≠ 47 ∧ b ≠ 92 := by
  unfold osCanonicalPath at h
  split at h
  next => cases h; simp
  next tail ht =>
    split at h
    next hlen =>
      have ⟨he, hn, hd, hs⟩ := os_relative_path_sound h
      exact ⟨congrArg (47 :: ·) he, by simp; omega, hd,
        ⟨fun he => False.elim (hn he), fun he => False.elim (ht (List.cons.inj he).2)⟩, hs⟩
    next _ => cases h
  next _ => cases h

/-- `record-fold-path` processes all nonempty prefixes, including each leaf. -/
def osPathEntries (manifest : List OsPath) : List OsBytes :=
  manifest.flatMap (fun ss => (List.range ss.length).map (fun i => [47].intercalate (ss.take (i + 1))))

def osAsciiFold (name : OsBytes) : OsBytes :=
  name.map (fun b => if 65 ≤ b ∧ b ≤ 90 then b + 32 else b)

/-- Index by ASCII lowercase; revisiting an identically spelled ancestor is valid. -/
def osRecordFold : List OsBytes → (OsBytes → Option OsBytes) → Option (OsBytes → Option OsBytes)
  | [], seen => some seen
  | p :: rest, seen =>
    let key := osAsciiFold p
    match seen key with
    | some old => if old = p then osRecordFold rest seen else none
    | none => osRecordFold rest (fun k => if k = key then some p else seen k)

def osHostManifestFoldOK (manifest : List OsPath) : Bool :=
  (osRecordFold (osPathEntries manifest) (fun _ => none)).isSome

private theorem os_fold_records {entries : List OsBytes} {seen out : OsBytes → Option OsBytes}
    (h : osRecordFold entries seen = some out) :
    (∀ k p, seen k = some p → out k = some p) ∧
    (∀ p ∈ entries, out (osAsciiFold p) = some p) := by
  induction entries generalizing seen with
  | nil => cases h; simp
  | cons p rest ih =>
    cases hk : seen (osAsciiFold p) with
    | none =>
      have hr : osRecordFold rest (fun k => if k = osAsciiFold p then some p else seen k) = some out := by
        simpa [osRecordFold, hk] using h
      obtain ⟨keep, recorded⟩ := ih hr
      refine ⟨?_, ?_⟩
      · intro k old hv
        apply keep
        by_cases he : k = osAsciiFold p
        · simp [he, hk] at hv
        · simp [he, hv]
      · intro q hq
        rcases List.mem_cons.mp hq with he | hm
        · subst q; exact keep _ _ (by simp)
        · exact recorded q hm
    | some old =>
      by_cases he : old = p
      · subst old
        obtain ⟨keep, recorded⟩ := ih (by simpa [osRecordFold, hk] using h)
        exact ⟨keep, fun q hq => (List.mem_cons.mp hq).elim (fun he => he ▸ keep _ _ hk) (recorded q)⟩
      · simp [osRecordFold, hk, he] at h

private theorem os_fold_disjoint {manifest : List OsPath} (h : osHostManifestFoldOK manifest = true) :
    ∀ a ∈ osPathEntries manifest, ∀ b ∈ osPathEntries manifest, a ≠ b → osAsciiFold a ≠ osAsciiFold b := by
  obtain ⟨out, hout⟩ := Option.isSome_iff_exists.mp h
  intro a ha b hb hne he
  have recorded := (os_fold_records hout).2
  have hsame := (recorded a ha).symm.trans (he ▸ recorded b hb)
  exact hne (Option.some.inj hsame)

inductive OsHostKind where
  | absent | directory | regular (bytes : Nat) | other

/-- `rootOK` and `listingOK` stand for root revalidation and alias/listing probes. -/
structure OsHostProbe where
  rootOK : Bool
  listingOK : OsPath → OsBytes → Bool
  kind : OsPath → OsHostKind

/-- `lstat` distinguishes real directories and leaves from links (`.other`). A missing
    component ends the checked walk because its suffix does not exist in a static tree. -/
def osHostWalkOK (probe : OsHostProbe) (loaded : Bool) (dir : OsPath) : OsPath → Bool
  | [] => false
  | seg :: rest =>
    probe.listingOK dir seg &&
      match probe.kind (dir ++ [seg]), rest with
      | .absent, _ => true
      | .directory, _ :: _ => osHostWalkOK probe loaded (dir ++ [seg]) rest
      | .regular n, [] => loaded && decide (n ≤ 65536)
      | _, _ => false

/-- Every visited segment passes the listing probe. A static walk only descends through
    real directories and an existing leaf must have been loaded and fit the file cap. -/
inductive OsHostLinkFree (probe : OsHostProbe) (loaded : Bool) : OsPath → OsPath → Prop where
  | absent (dir seg rest) : probe.listingOK dir seg = true → probe.kind (dir ++ [seg]) = .absent →
      OsHostLinkFree probe loaded dir (seg :: rest)
  | leaf (dir seg n) : probe.listingOK dir seg = true → probe.kind (dir ++ [seg]) = .regular n →
      n ≤ 65536 ∧ loaded = true → OsHostLinkFree probe loaded dir [seg]
  | child (dir seg next rest) : probe.listingOK dir seg = true → probe.kind (dir ++ [seg]) = .directory →
      OsHostLinkFree probe loaded (dir ++ [seg]) (next :: rest) → OsHostLinkFree probe loaded dir (seg :: next :: rest)

private theorem os_walk_link_free {probe : OsHostProbe} {loaded : Bool} {dir ss : OsPath}
    (h : osHostWalkOK probe loaded dir ss = true) : OsHostLinkFree probe loaded dir ss := by
  induction ss generalizing dir with
  | nil => simp [osHostWalkOK] at h
  | cons seg rest ih =>
    cases hk : probe.kind (dir ++ [seg]) with
    | absent => exact .absent _ _ _ (by simpa [osHostWalkOK, hk] using h) hk
    | directory =>
      cases rest with
      | nil => simp [osHostWalkOK, hk] at h
      | cons next tail =>
        simp only [osHostWalkOK, hk, Bool.and_eq_true] at h
        exact .child _ _ _ _ h.1 hk (ih (by simpa only [osHostWalkOK, Bool.and_eq_true] using h.2))
    | regular n =>
      cases rest with
      | nil =>
        simp only [osHostWalkOK, hk, Bool.and_eq_true, decide_eq_true_eq] at h
        exact .leaf _ _ n h.1 hk ⟨h.2.2, h.2.1⟩
      | cons next tail => simp [osHostWalkOK, hk] at h
    | other => cases rest <;> simp [osHostWalkOK, hk] at h

/-- On the successful path, the resolver result must equal the lexical join. The probes
    are the observations before and after parent creation, not an open-time sandbox. -/
def osHostCommitTarget (pre post : OsHostProbe) (root : OsPath) (raw : OsBytes)
    (bytes : Nat) (loaded : Bool) (resolved : Option OsPath) : Option OsPath := do
  let ss ← osRelativePath raw
  if bytes ≤ 65536 && ss.all (fun seg => !(seg.head? == some 46)) &&
      pre.rootOK && osHostWalkOK pre loaded root ss && post.rootOK && osHostWalkOK post loaded root ss &&
      resolved == some (root ++ ss) then resolved else none

private theorem os_host_commit_contained {pre post : OsHostProbe} {root : OsPath} {raw : OsBytes}
    {bytes : Nat} {loaded : Bool} {resolved : Option OsPath} {path : OsPath}
    (h : osHostCommitTarget pre post root raw bytes loaded resolved = some path) :
    bytes ≤ 65536 ∧ pre.rootOK = true ∧ post.rootOK = true ∧
    ∃ ss : OsPath, osRelativePath raw = some ss ∧ ss ≠ [] ∧ path = root ++ ss ∧
      (∀ seg ∈ ss, seg.head? ≠ some 46) ∧ OsHostLinkFree pre loaded root ss ∧ OsHostLinkFree post loaded root ss := by
  unfold osHostCommitTarget at h
  cases hp : osRelativePath raw with
  | none => simp [hp] at h
  | some ss =>
    rw [hp] at h
    dsimp at h
    split at h
    next hg =>
      simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hg
      obtain ⟨⟨⟨⟨⟨⟨hbytes, hhidden⟩, hpre⟩, hpreWalk⟩, hpost⟩, hpostWalk⟩, hresolved⟩ := hg
      refine ⟨hbytes, hpre, hpost, ss, rfl, (os_relative_path_sound hp).2.1,
        Option.some.inj (h.symm.trans hresolved), ?_, os_walk_link_free hpreWalk, os_walk_link_free hpostWalk⟩
      intro seg hm
      simpa using List.all_eq_true.mp hhidden seg hm
    next _ => cases h

/-- T31: a canonical path is root or ordinary child steps; distinct files and ancestors
    cannot shadow one another after host folding. A checked commit target strictly extends root. -/
theorem vfs_canonical_fold_commit_sound :
    (∀ raw ss, osCanonicalPath raw = some ss →
      raw = 47 :: [47].intercalate ss ∧ raw.length ≤ 1024 ∧ ss.length ≤ 32 ∧
        (ss = [] ↔ raw = [47]) ∧
        ∀ seg ∈ ss, 0 < seg.length ∧ seg.length ≤ 255 ∧ seg ≠ [46] ∧ seg ≠ [46, 46] ∧
          ∀ b ∈ seg, 32 ≤ b ∧ b ≤ 126 ∧ b ≠ 47 ∧ b ≠ 92) ∧
    (∀ manifest, osHostManifestFoldOK manifest = true →
      ∀ a ∈ osPathEntries manifest, ∀ b ∈ osPathEntries manifest, a ≠ b → osAsciiFold a ≠ osAsciiFold b) ∧
    (∀ pre post root raw bytes loaded resolved path,
      osHostCommitTarget pre post root raw bytes loaded resolved = some path →
      bytes ≤ 65536 ∧ pre.rootOK = true ∧ post.rootOK = true ∧
      ∃ ss : OsPath, osRelativePath raw = some ss ∧ ss ≠ [] ∧ path = root ++ ss ∧
        (∀ seg ∈ ss, seg.head? ≠ some 46) ∧ OsHostLinkFree pre loaded root ss ∧ OsHostLinkFree post loaded root ss) :=
  ⟨fun _ _ => os_canonical_path_sound, fun _ => os_fold_disjoint,
    fun _ _ _ _ _ _ _ _ => os_host_commit_contained⟩

/-! ### T32: Endpoint-bound service execution and retained replies -/

structure OsRpcReply where
  reqId : Nat
  endpoint : OsBytes
  json : OsBytes
  deriving DecidableEq

/-- Newest first, equivalent to the ID table and FIFO vector for strictly increasing IDs.
    `calls` is ghost state counting fresh handler executions. -/
structure OsRpcState (σ : Type) where
  booted : Bool
  data : σ
  latest : Option (Nat × OsBytes)
  replies : List OsRpcReply
  calls : Nat
  deriving DecidableEq

def osRpcLookup (s : OsRpcState σ) (id : Nat) (ep : OsBytes) : Option OsRpcReply := do
  let e ← s.replies.find? (fun e => e.reqId == id)
  if e.endpoint = ep then some e else none

def osRpcRead (s : OsRpcState σ) (id : Nat) (ep : OsBytes) : Int × OsBytes :=
  match osRpcLookup s id ep with
  | none => (-2, [])
  | some e => (0, e.json)

/-- Only the latest byte-identical `exec` can replay. Older-ID rejection is independent of
    retention. Decoding and the fresh handler plus its encoding outcome are parameters. -/
def osRpcExec (decode : OsBytes → Option Nat) (run : σ → Nat → OsBytes → σ × OsBytes)
    (s : OsRpcState σ) (ep text : OsBytes) : OsRpcState σ × Int :=
  if !s.booted then (s, -5)
  else if 524288 < text.length then (s, -3)
  else if let some last := s.latest.filter (fun last => last.2 == text) then
    (s, if (osRpcLookup s last.1 ep).isSome then Int.ofNat last.1 else -4)
  else match decode text with
    | none => (s, -1)
    | some id =>
      if s.latest.any (fun last => id ≤ last.1) then
        (s, if s.latest.any (fun last => id == last.1) then -4 else -2)
      else
        let (data, json) := run s.data id text
        (⟨true, data, some (id, text), (⟨id, ep, json⟩ :: s.replies).take 64, s.calls + 1⟩, Int.ofNat id)

/-- Latest bytes are from the successfully decoded request that inserted the newest reply. -/
structure OsRpcCacheInv (decode : OsBytes → Option Nat) (s : OsRpcState σ) : Prop where
  bounded : s.replies.length ≤ 64
  ordered : s.replies.Pairwise (fun a b => b.reqId < a.reqId)
  latestRetained : s.latest.map Prod.fst = s.replies.head?.map OsRpcReply.reqId
  latestDecodes : ∀ last, s.latest = some last → decode last.2 = some last.1

/-- Signed ABI sentinel before the first request. Subsequent IDs never decrease. -/
def osRpcLastId (s : OsRpcState σ) : Int := (s.latest.map (fun last => Int.ofNat last.1)).getD (-1)

private theorem os_rpc_cache_precedes {decode : OsBytes → Option Nat} {s : OsRpcState σ}
    (hs : OsRpcCacheInv decode s) {id : Nat}
    (hnew : s.latest.any (fun last => id ≤ last.1) = false) : ∀ e ∈ s.replies, e.reqId < id := by
  intro e he
  cases hr : s.replies with
  | nil => simp [hr] at he
  | cons top rest =>
    have hlatest := hs.latestRetained
    cases hl : s.latest with
    | none => simp [hl, hr] at hlatest
    | some last =>
      have htop : last.1 = top.reqId := by simpa [hl, hr] using hlatest
      have hlt : last.1 < id := by simpa [hl] using hnew
      have hpair : (top :: rest).Pairwise (fun a b : OsRpcReply => b.reqId < a.reqId) := hr ▸ hs.ordered
      rw [hr, List.mem_cons] at he
      rcases he with h | h
      · subst e; omega
      · have := (List.pairwise_cons.mp hpair).1 e h; omega

private theorem os_rpc_cache_preserved (decode : OsBytes → Option Nat)
    (run : σ → Nat → OsBytes → σ × OsBytes) {s : OsRpcState σ} (hs : OsRpcCacheInv decode s) (ep text : OsBytes) :
    let next := (osRpcExec decode run s ep text).1
    OsRpcCacheInv decode next ∧ osRpcLastId s ≤ osRpcLastId next := by
  dsimp only
  unfold osRpcExec
  split
  · exact ⟨hs, Int.le_refl _⟩
  split
  · exact ⟨hs, Int.le_refl _⟩
  split
  · exact ⟨hs, Int.le_refl _⟩
  split
  · exact ⟨hs, Int.le_refl _⟩
  next id hdecoded =>
    split
    · exact ⟨hs, Int.le_refl _⟩
    next hnew =>
      have hb := Bool.eq_false_iff.mpr hnew
      have hlt := os_rpc_cache_precedes hs hb
      cases run s.data id text with
      | mk data json =>
        refine ⟨⟨List.length_take_le _ _, ?_, rfl, ?_⟩, ?_⟩
        · exact (List.pairwise_cons.mpr ⟨hlt, hs.ordered⟩).sublist (List.take_sublist _ _)
        · intro last hlast
          cases hlast
          exact hdecoded
        · cases he : s.latest with
          | none => simp [osRpcLastId, he]
          | some last =>
            have hlt : last.1 < id := by simpa [he] using hb
            simp [osRpcLastId, he]; omega

private theorem os_rpc_find {entries : List OsRpcReply} {e : OsRpcReply}
    (hs : entries.Pairwise (fun a b => b.reqId < a.reqId)) (he : e ∈ entries) :
    entries.find? (fun r => r.reqId == e.reqId) = some e := by
  induction entries with
  | nil => cases he
  | cons top rest ih =>
    rcases List.mem_cons.mp he with h | h
    · subst top; simp
    · have hlt := (List.pairwise_cons.mp hs).1 e h
      have hne : top.reqId ≠ e.reqId := by omega
      simpa [List.find?_cons, hne] using ih hs.of_cons h

private theorem os_rpc_latest_exec {s : OsRpcState σ} {text : OsBytes} {id : Nat}
    (hb : s.booted = true) (hlen : text.length ≤ 524288) (hl : s.latest = some (id, text))
    (decode : OsBytes → Option Nat) (run : σ → Nat → OsBytes → σ × OsBytes) (ep : OsBytes) :
    osRpcExec decode run s ep text = (s, if (osRpcLookup s id ep).isSome then Int.ofNat id else -4) := by
  simp [osRpcExec, hb, Nat.not_lt.mpr hlen, hl, Option.filter]

private theorem os_rpc_old_exec {s : OsRpcState σ} {text lastText : OsBytes} {id last : Nat}
    (hb : s.booted = true) (hlen : text.length ≤ 524288) (hl : s.latest = some (last, lastText))
    (hd : text ≠ lastText) (hold : id < last) {decode : OsBytes → Option Nat}
    (hdec : decode text = some id) (run : σ → Nat → OsBytes → σ × OsBytes) (ep : OsBytes) :
    osRpcExec decode run s ep text = (s, -2) := by
  simp [osRpcExec, hb, Nat.not_lt.mpr hlen, hl, Option.filter, Ne.symm hd, hdec,
    Nat.le_of_lt hold, Nat.ne_of_lt hold]

private theorem os_rpc_latest_retained {decode : OsBytes → Option Nat} {s : OsRpcState σ}
    (hs : OsRpcCacheInv decode s) {id : Nat} {text : OsBytes} (hl : s.latest = some (id, text)) :
    ∃ e ∈ s.replies, e.reqId = id := by
  have hc := hs.latestRetained
  cases hr : s.replies with
  | nil => simp [hl, hr] at hc
  | cons e rest => exact ⟨e, List.mem_cons_self, by simpa [hl, hr, eq_comm] using hc⟩

/-- T32: reads are endpoint-bound, only an identical latest request can replay, and an
    older valid `exec` never calls the handler whether its reply is retained or evicted. -/
theorem service_endpoint_replay_isolation (decode : OsBytes → Option Nat)
    (run : σ → Nat → OsBytes → σ × OsBytes) :
    (∀ s, OsRpcCacheInv decode s → ∀ ep text,
      let next := (osRpcExec decode run s ep text).1
      OsRpcCacheInv decode next ∧ osRpcLastId s ≤ osRpcLastId next) ∧
    (∀ s : OsRpcState σ, OsRpcCacheInv decode s → ∀ e ∈ s.replies,
      osRpcRead s e.reqId e.endpoint = (0, e.json) ∧
      ∀ foreign, foreign ≠ e.endpoint → osRpcRead s e.reqId foreign = (-2, [])) ∧
    (∀ s, OsRpcCacheInv decode s → ∀ id text, s.booted = true → text.length ≤ 524288 →
      s.latest = some (id, text) → ∃ e ∈ s.replies, e.reqId = id ∧
      osRpcExec decode run s e.endpoint text = (s, Int.ofNat id) ∧
      osRpcRead s id e.endpoint = (0, e.json) ∧
      ∀ foreign, foreign ≠ e.endpoint →
        osRpcExec decode run s foreign text = (s, -4) ∧ osRpcRead s id foreign = (-2, [])) ∧
    (∀ s, OsRpcCacheInv decode s → ∀ ep text id last lastText, s.booted = true → text.length ≤ 524288 →
      s.latest = some (last, lastText) → decode text = some id → id < last →
      osRpcExec decode run s ep text = (s, -2)) ∧
    (∀ s ep text id lastText, s.booted = true → text.length ≤ 524288 →
      s.latest = some (id, lastText) → decode text = some id → text ≠ lastText →
      osRpcExec decode run s ep text = (s, -4)) := by
  refine ⟨fun _ hs => os_rpc_cache_preserved decode run hs, ?_, ?_, ?_, ?_⟩
  · intro s hs e he
    have hf := os_rpc_find hs.ordered he
    exact ⟨by simp [osRpcRead, osRpcLookup, hf], fun foreign hne => by simp [osRpcRead, osRpcLookup, hf, Ne.symm hne]⟩
  · intro s hs id text hb hlen hl
    obtain ⟨e, he, hid⟩ := os_rpc_latest_retained hs hl
    have hf := hid ▸ os_rpc_find hs.ordered he
    refine ⟨e, he, hid, ?_, by simp [osRpcRead, osRpcLookup, hf], ?_⟩
    · rw [os_rpc_latest_exec hb hlen hl]; simp [osRpcLookup, hf]
    · intro foreign hne
      rw [os_rpc_latest_exec hb hlen hl]
      simp [osRpcRead, osRpcLookup, hf, Ne.symm hne]
  · intro s hs ep text id last lastText hb hlen hl hdec hold
    have hd : text ≠ lastText := by
      intro he
      rw [he, hs.latestDecodes (last, lastText) hl] at hdec
      have := Option.some.inj hdec
      omega
    exact os_rpc_old_exec hb hlen hl hd hold hdec run ep
  · intro s ep text id lastText hb hlen hl hdec hd
    simp [osRpcExec, hb, Nat.not_lt.mpr hlen, hl, Option.filter, Ne.symm hd, hdec]

/-! ### T33: K4 pre-KVM and boot ELF64 load validation -/

/-- `alignPow` is the exponent of an ELF header's checked power-of-two `p_align`. -/
structure OsElfLoad where
  span : ElfLoad
  vaddr : Nat
  alignPow : Nat

inductive OsElfHost where
  | density | boot (pvhEntry : Nat)

/-- Byte window and half-open reserved PFN ranges for each loader. -/
def osElfWindow : OsElfHost → Nat × Nat × List (Nat × Nat)
  | .density => (0x10000, 0x200000, [(0, 16), (512, 8192)])
  | .boot _ => (4096, 0x800000, [(0, 1), (6, 7), (7, 8), (2046, 2048)])

def osElfLoadHeaderOK (fileSize : Nat) (c : OsElfLoad) : Bool :=
  decide (c.vaddr = c.span.addr ∧ 12 ≤ c.alignPow ∧ c.alignPow < 64 ∧
    c.span.offset % 2^c.alignPow = c.vaddr % 2^c.alignPow ∧
    c.span.offset ≤ fileSize ∧ c.span.filesz ≤ fileSize - c.span.offset)

def osElfFileEntry (entry : Nat) (s : ElfLoad) : Bool :=
  s.flags.getLsbD 2 && s.flags.getLsbD 0 && decide (s.addr ≤ entry ∧ entry < s.addr + s.filesz)

/-- Validate parsed nonempty loads. Boot skips empty spans after checking their headers;
    K4 rejects empty loads and separately checks its linked layout metadata. -/
def osElfHostOK (host : OsElfHost) (entry fileSize : Nat) (cmds : List OsElfLoad) : Bool :=
  let spans := cmds.map OsElfLoad.span
  let (lo, hi, reserved) := osElfWindow host
  elfLoadsCheck .sameWX lo hi fileSize reserved spans && cmds.all (osElfLoadHeaderOK fileSize) &&
    spans.any (osElfFileEntry entry) &&
    (match host with
     | .density => decide (entry = 0x10000) && elfProfileShape .k4Linked spans
     | .boot pvh => decide (pvh = entry))

/-- T33: page congruence and identity, exact inclusive PFNs, page-level W^X and reserved
    page exclusion, and a file-backed readable/executable entry. This is not a later PTE theorem. -/
theorem elf64_pre_kvm_entry_page_sound (host : OsElfHost) (entry fileSize : Nat) (cmds : List OsElfLoad)
    (h : osElfHostOK host entry fileSize cmds = true) :
    ElfLoadSafety fileSize (osElfWindow host).2.2 (cmds.map OsElfLoad.span) ∧
    (∀ p a, a ∈ cmds → ∀ b, b ∈ cmds →
      ¬ (a.span.flags.getLsbD 1 = true ∧ b.span.flags.getLsbD 0 = true ∧
        ((elfLoadPages a.span).1 ≤ p ∧ p < (elfLoadPages a.span).2) ∧
        ((elfLoadPages b.span).1 ≤ p ∧ p < (elfLoadPages b.span).2))) ∧
    (∀ c ∈ cmds, c.vaddr = c.span.addr ∧ c.span.offset % 4096 = c.vaddr % 4096 ∧
      ∀ p, ((elfLoadPages c.span).1 ≤ p ∧ p < (elfLoadPages c.span).2) ↔
        c.span.addr / 4096 ≤ p ∧ p ≤ (c.span.addr + c.span.memsz - 1) / 4096) ∧
    (∃ c ∈ cmds, c.span.flags.getLsbD 2 = true ∧ c.span.flags.getLsbD 0 = true ∧
      c.span.addr ≤ entry ∧ entry < c.span.addr + c.span.filesz) := by
  rcases hw : osElfWindow host with ⟨lo, hi, reserved⟩
  simp only [osElfHostOK, hw, Bool.and_eq_true, List.all_eq_true, List.any_eq_true] at h
  obtain ⟨⟨⟨hloads, hh⟩, ⟨s, hs, he⟩⟩, _⟩ := h
  have safety := elf_load_page_safety .sameWX lo hi fileSize reserved _ hloads
  refine ⟨safety, ?_, ?_, ?_⟩
  · intro p a ha b hb ⟨hw, hx, hap, hbp⟩
    exact safety.2.1 p ⟨⟨a.span, List.mem_map_of_mem ha, hw, hap⟩, ⟨b.span, List.mem_map_of_mem hb, hx, hbp⟩⟩
  · intro c hc
    have hheader := hh c hc
    simp only [osElfLoadHeaderOK, decide_eq_true_eq] at hheader
    obtain ⟨hidentity, halign, _, hmod, _, _⟩ := hheader
    have hdiv : (4096 : Nat) ∣ 2^c.alignPow := Nat.pow_dvd_pow 2 halign
    have hm := congrArg (· % 4096) hmod
    rw [Nat.mod_mod_of_dvd _ hdiv, Nat.mod_mod_of_dvd _ hdiv] at hm
    have hspan := (elf_load_checks hloads).1 c.span (List.mem_map_of_mem hc)
    simp only [elfLoadCheck, Bool.and_eq_true, decide_eq_true_eq] at hspan
    have hsize := hspan.1.1.1.1.2.2.2.2.1
    refine ⟨hidentity, hm, ?_⟩
    intro p
    unfold elfLoadPages
    dsimp
    omega
  · rcases List.mem_map.mp hs with ⟨c, hc, rfl⟩
    simp only [osElfFileEntry, Bool.and_eq_true, decide_eq_true_eq] at he
    exact ⟨c, hc, he.1.1, he.1.2, he.2⟩

/-! ### T34: K4 I/O admission, payload interval and live entry flags -/

def k4IoScalarOut (io : KvmExitFields) : Prop :=
  io.ioPort = 0xe9#16 ∧ io.ioDirection = 1#8 ∧ io.ioSize = 1#8 ∧ io.ioCount = 1#32

def k4IoPortOK (io : KvmExitFields) : Bool :=
  (io.ioPort == 0xe9#16) && (io.ioDirection == 1#8) && (io.ioSize == 1#8) && (io.ioCount == 1#32)

/-- K4 first checks the header and nonzero fields. The product and subtraction use u64. -/
def k4IoPayloadOK (present : Bool) (io : KvmExitFields) (hdr size : BitVec 64) : Bool :=
  present && decide (hdr.toNat ≤ size.toNat ∧ 0 < io.ioSize.toNat ∧ 0 < io.ioCount.toNat) &&
    kvmIoPayloadOK io hdr size

def k4IoExitOK (present : Bool) (io : KvmExitFields) (hdr size : BitVec 64) : Bool :=
  k4IoPortOK io && k4IoPayloadOK present io hdr size

inductive K4ExitOutcome where
  | fail | read (offset : Nat)
  deriving DecidableEq

/-- Model dispatch up to the first payload byte read, not the later guest-status handling. -/
def k4HandleExit (isIo present : Bool) (io : KvmExitFields) (hdr size : BitVec 64) : K4ExitOutcome :=
  if isIo && k4IoExitOK present io hdr size then .read io.ioOffset.toNat else .fail

inductive K4EntryPath where
  | syscall | exception (vec : Fin 32)

/-- The hardware SYSCALL mask or the `cld; clac` prologue common to vectors 0..31. -/
def k4EntryFlags (path : K4EntryPath) (user : BitVec 64) : BitVec 64 :=
  match path with
  | .syscall => syscallFlags 0x57700#64 user
  | .exception _ => (user &&& ~~~0x400#64) &&& ~~~0x40000#64

/-- T34: dispatch fails before reading unless scalar OUT on port 0xe9 and the payload
    fits without wrap. SYSCALL and each exception stub clear arbitrary incoming AC/DF. -/
theorem k4_io_payload_entry_flags_sound :
    (∀ io, k4IoPortOK io = true ↔ k4IoScalarOut io) ∧
    (∀ present io hdr size, k4IoPayloadOK present io hdr size = true →
      KvmIoInBounds io hdr size ∧
      ∀ i < io.ioSize.toNat * io.ioCount.toNat,
        hdr.toNat ≤ io.ioOffset.toNat + i ∧ io.ioOffset.toNat + i < size.toNat) ∧
    (∀ isIo present io hdr size, (isIo = false ∨ k4IoExitOK present io hdr size = false) →
      k4HandleExit isIo present io hdr size = .fail) ∧
    (∀ isIo present io hdr size offset, k4HandleExit isIo present io hdr size = .read offset →
      isIo = true ∧ k4IoScalarOut io ∧ offset = io.ioOffset.toNat ∧ hdr.toNat ≤ offset ∧ offset < size.toNat) ∧
    (∀ path user, (k4EntryFlags path user).getLsbD 18 = false ∧ (k4EntryFlags path user).getLsbD 10 = false) := by
  have policy : ∀ io, k4IoPortOK io = true ↔ k4IoScalarOut io := fun _ =>
    by simp [k4IoPortOK, k4IoScalarOut, and_assoc]
  refine ⟨policy, ?_, ?_, ?_, ?_⟩
  · intro present io hdr size h
    simp only [k4IoPayloadOK, Bool.and_eq_true] at h
    have hb := kvm_payload_sound h.2
    refine ⟨hb, ?_⟩
    intro i hi
    unfold KvmIoInBounds at hb
    exact ⟨by omega, by omega⟩
  · intro isIo present io hdr size h
    rcases h with h | h <;> simp [k4HandleExit, h]
  · intro isIo present io hdr size offset h
    unfold k4HandleExit at h
    split at h
    next allowed =>
      simp only [k4IoExitOK, Bool.and_eq_true] at allowed
      obtain ⟨hisIo, hport, hpayload⟩ := allowed
      have hscalar := (policy io).mp hport
      simp only [k4IoPayloadOK, Bool.and_eq_true] at hpayload
      have hbound := kvm_payload_sound hpayload.2
      cases h
      unfold KvmIoInBounds at hbound
      rw [hscalar.2.2.1, hscalar.2.2.2] at hbound
      simp at hbound
      exact ⟨hisIo, hscalar, rfl, by omega, by omega⟩
    next _ => cases h
  · intro path user
    cases path <;> simp [k4EntryFlags, syscallFlags]

/-! ### T31 through T34 non-vacuity -/

private def wave18Pre : OsHostProbe := ⟨true, fun _ _ => true, fun _ => .absent⟩
private def wave18Post : OsHostProbe :=
  ⟨true, fun _ _ => true, fun p => if p = [[114], [65]] then .directory else .absent⟩
private def wave18Decode : OsBytes → Option Nat
  | [id] | [id, 0] => some id
  | _ => none
private def wave18Handler (n id : Nat) (_ : OsBytes) : Nat × OsBytes := (n + 1, [123, id, 125])
private def wave18Exec (s : OsRpcState Nat) (ep text : OsBytes) : OsRpcState Nat × Int :=
  osRpcExec wave18Decode wave18Handler s ep text
private def wave18At64 : OsRpcState Nat :=
  ⟨true, 64, some (63, [63]), (List.range 64).reverse.map (fun id => ⟨id, [65], [123, id, 125]⟩), 64⟩
private def wave18At65 : OsRpcState Nat := (wave18Exec wave18At64 [66] [64]).1

private theorem wave18_cache_inv : OsRpcCacheInv wave18Decode wave18At64 := by
  refine ⟨by decide, ?_, rfl, ?_⟩
  · unfold wave18At64
    rw [List.pairwise_map, List.pairwise_reverse]
    exact List.pairwise_lt_range
  · intro last hlast
    cases hlast
    rfl

private def wave18Rx : OsElfLoad := ⟨⟨0x10000, 0x3800, 0x1000, 0x3800, 5#32⟩, 0x10000, 12⟩
private def wave18Rw : OsElfLoad := ⟨⟨0x14000, 0x2800, 0x5000, 0x800, 6#32⟩, 0x14000, 12⟩
private def wave18SharedRw : OsElfLoad := ⟨⟨0x13800, 0x800, 0x4800, 0x800, 6#32⟩, 0x13800, 12⟩
private def wave18Io : KvmExitFields := ⟨0xe9#16, 1#8, 1#8, 1#32, 0x1000#64⟩

/-- Positive and negative executions through the modeled checks, including a fresh commit
    across the FIFO horizon, a byte-disjoint pair sharing a page, and dirty incoming flags. -/
theorem wave18_nonvacuity_witness :
    osCanonicalPath [47] = some [] ∧
    osCanonicalPath [47, 65, 47, 97] = some [[65], [97]] ∧
    ([[47, 65, 47], [47, 47, 65], [47, 46], [47, 46, 46, 47, 65], [47, 0], [47, 92]].all
      (fun p => (osCanonicalPath p).isNone)) = true ∧
    osHostManifestFoldOK [[[65], [97]], [[65], [98]]] = true ∧
    osHostManifestFoldOK [[[65], [97]], [[97], [98]]] = false ∧
    osHostManifestFoldOK [[[65]], [[97], [98]]] = false ∧
    osHostCommitTarget wave18Pre wave18Post [[114]] [65, 47, 97] 65536 false
      (some [[114], [65], [97]]) = some [[114], [65], [97]] ∧
    osHostCommitTarget wave18Pre wave18Post [[114]] [65, 47, 97] 65537 false
      (some [[114], [65], [97]]) = none ∧
    osHostCommitTarget wave18Pre { wave18Post with kind := fun _ => .other } [[114]] [65, 47, 97] 1 false
      (some [[114], [65], [97]]) = none ∧
    osHostCommitTarget wave18Pre wave18Post [[114]] [65, 47, 97] 1 false (some [[115]]) = none ∧
    osHostCommitTarget wave18Pre wave18Post [[114]] [46, 97] 1 false (some [[114], [46, 97]]) = none ∧
    osHostCommitTarget wave18Pre { wave18Post with listingOK := fun _ _ => false } [[114]] [65] 1 false
      (some [[114], [65]]) = none ∧
    osHostCommitTarget wave18Pre { wave18Post with rootOK := false } [[114]] [65] 1 false
      (some [[114], [65]]) = none ∧
    osHostCommitTarget wave18Pre { wave18Post with kind := fun _ => .regular 65536 } [[114]] [65] 1 true
      (some [[114], [65]]) = some [[114], [65]] ∧
    osHostCommitTarget wave18Pre { wave18Post with kind := fun _ => .regular 65536 } [[114]] [65] 1 false
      (some [[114], [65]]) = none ∧
    osHostCommitTarget wave18Pre { wave18Post with kind := fun _ => .regular 65537 } [[114]] [65] 1 true
      (some [[114], [65]]) = none ∧
    OsRpcCacheInv wave18Decode wave18At64 ∧ OsRpcCacheInv wave18Decode wave18At65 ∧
    wave18At64.calls = 64 ∧ wave18At65.calls = 65 ∧
    wave18At64.replies.length = 64 ∧ wave18At65.replies.length = 64 ∧
    wave18Exec wave18At64 [65] [0] = (wave18At64, -2) ∧
    osRpcRead wave18At64 0 [65] = (0, [123, 0, 125]) ∧
    osRpcRead wave18At64 0 [66] = (-2, []) ∧
    wave18Exec wave18At65 [65] [0] = (wave18At65, -2) ∧
    osRpcRead wave18At65 0 [65] = (-2, []) ∧
    wave18Exec wave18At65 [65] [64] = (wave18At65, -4) ∧
    osRpcRead wave18At65 64 [65] = (-2, []) ∧
    wave18Exec wave18At65 [66] [64, 0] = (wave18At65, -4) ∧
    wave18Exec wave18At65 [66] [64] = (wave18At65, 64) ∧
    osRpcRead wave18At65 64 [66] = (0, [123, 64, 125]) ∧
    osElfHostOK .density 0x10000 0x6000 [wave18Rx, wave18Rw] = true ∧
    osElfHostOK (.boot 0x10000) 0x10000 0x6000 [wave18Rx, wave18Rw] = true ∧
    osElfHostOK .density 0x10000 0x6000 [wave18Rx, wave18SharedRw] = false ∧
    osElfHostOK (.boot 0x10000) 0x10000 0x6000 [wave18Rx, wave18SharedRw] = false ∧
    osElfHostOK .density 0x10000 0x6000 [wave18Rx, { wave18Rw with vaddr := 0x15000 }] = false ∧
    osElfHostOK .density 0x10000 0x6000
      [wave18Rx, { wave18Rw with span := { wave18Rw.span with offset := 0x5001 } }] = false ∧
    osElfHostOK .density 0x10000 0x6000
      [wave18Rx, ⟨{ wave18Rw.span with addr := 0x200000 }, 0x200000, 12⟩] = false ∧
    osElfHostOK (.boot 0x10000) 0x10000 0x6000
      [wave18Rx, ⟨{ wave18Rw.span with addr := 0x6000 }, 0x6000, 12⟩] = false ∧
    osElfHostOK (.boot 0x10000) 0x10000 0x6000
      [wave18Rx, ⟨{ wave18Rw.span with addr := 0 }, 0, 12⟩] = false ∧
    osElfHostOK .density 0x10000 0x6000 [{ wave18Rx with span := { wave18Rx.span with filesz := 0 } },
      wave18Rw] = false ∧
    osElfFileEntry 0x10000 { wave18Rx.span with flags := 1#32 } = false ∧
    k4HandleExit true true wave18Io 0x800#64 0x1001#64 = .read 0x1000 ∧
    k4HandleExit false true wave18Io 0x800#64 0x1001#64 = .fail ∧
    k4HandleExit true true { wave18Io with ioPort := 0xe8#16 } 0x800#64 0x1001#64 = .fail ∧
    k4HandleExit true true wave18Io 0x800#64 0x1000#64 = .fail ∧
    k4IoExitOK true wave18Io 0x800#64 0x1001#64 = true ∧
    k4IoExitOK true { wave18Io with ioDirection := 0#8 } 0x800#64 0x1001#64 = false ∧
    k4IoExitOK true { wave18Io with ioCount := 2#32 } 0x800#64 0x1002#64 = false ∧
    k4IoPayloadOK true wave18Io 0x800#64 0x1000#64 = false ∧
    k4IoPayloadOK true { wave18Io with ioOffset := 0xffffffffffffffff#64 }
      0x800#64 0xffffffffffffffff#64 = false ∧
    k4EntryFlags .syscall 0x40402#64 = 2#64 ∧
    (List.finRange 32).all (fun v => k4EntryFlags (.exception v) 0x40402#64 == 2#64) = true := by
  repeat' first
    | exact wave18_cache_inv
    | exact (os_rpc_cache_preserved wave18Decode wave18Handler wave18_cache_inv [66] [64]).1
    | apply And.intro
  all_goals first | rfl | decide

end AlienOS
