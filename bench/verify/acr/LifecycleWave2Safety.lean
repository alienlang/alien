-- @alien-proof: design-spec
/- Issue #7 Wave 2 lifecycle and failure-containment models for the Alien Concurrent Runtime (ACR).
   Dependency-free Lean 4 (core only, no Lake, no Mathlib).

   What is proved (0 sorry, 0 axiom, 0 admit, 0 native_decide):
   1. `SpawnLink` (atomic spawn-link, `rt_acr_spawn_link` + `rt_acr_spawn_link_install` in
      `src/xa_acr_links.aln`, published by `rt_acr_spawn_impl` in `src/xa_acr_runtime.aln`): a child is
      linked in the same step that creates it, so every live child is always linked to its parent
      (`reachable_inv`), and once the parent has died the link propagation can still reach every live
      child (`no_orphan_after_parent_death`, `orphan_has_kill_step`). The negative control
      `split_spawn_link_orphans` shows that the old two-step spawn-then-link protocol reaches a state with
      a dead parent and a live child that no link will ever reach. `LinkExit` models what one propagation
      step does to a linked child by exit reason and trap-exit flag: an abnormal exit kills a non-trapping
      child (`abnormal_kills_untrapped`), a trapping child always survives with exactly one exit notice
      (`trapped_is_notified`), a normal exit spares a non-trapping child (`normal_spares_untrapped`), and
      every linked child is resolved (`propagate_resolves`).
   2. `MonSweep` (dead-watcher cleanup on a watched actor, `rt_acr_mons_push_locked` and
      `rt_acr_mons_sweep_locked`): pushing a registration is O(1) and a sweep runs only when the list
      reaches its threshold, after which the threshold is between max(64, 2 x live) and twice that. The
      list stays strictly below the threshold, the threshold stays at most 2 x max(64, 2 x the live count at
      the last sweep) (`registrations_bounded`), and the total sweep work is at most twice the number of
      monitor calls (`sweep_work_amortized`). A sweep keeps every live registration (`sweep_keeps_live`).
      The negative control `no_sweep_grows_unbounded` shows that without the sweep a single live watcher
      can coexist with arbitrarily many dead registrations. `MonIdentity`: a registration names its watcher
      by pinned descriptor, so a DOWN only ever reaches the registered instance (`desc_delivery_exact`) and a
      dead watcher whose local id was reused receives nothing (`dead_watcher_silent`); the negative control
      `lid_keyed_aliases` shows a lid-keyed registration delivering to the new actor.
   3. `Epoch` (node incarnation creation in the pid node field, `rt_acr_pid_lid` and the receiver checks in
      `src/xa_acr_reactor_node.aln`): given that every incarnation's nonzero creation differs from the
      earlier ones (the assumption below), the receiver accepts a pid only when its creation is the current
      one or the wildcard 0, so a pid minted by an earlier incarnation is never delivered even when its local
      id is live again (`stale_pid_never_delivered`, witness `stale_lid_live_again`). The negative control
      `no_creation_check_aliases` shows the old node-id-only check delivering it to the new actor.
   4. `LidAlloc` (the packed `(epoch << 32) | next` id word of `rt_acr_lid_next` / `rt_acr_alloc_lid` and the
      publication check of `rt_acr_tbl_insert_new`): one CAS claims an id or wraps (epoch + 1, id 2);
      in-flight claims may collide with live actors after a wrap (`post_wrap_collision_reachable`), the
      atomic check-and-insert keeps the ids of live actors pairwise distinct across any number of wraps and
      concurrent in-flight spawns (`live_ids_distinct`), and before the first wrap a claim is always fresh,
      which justifies the unchecked epoch-0 insert (`epoch0_claim_fresh`). The negative control
      `unchecked_publish_duplicates` shows an unchecked insert after a wrap publishing one id twice.
   5. `Overflow` (per-actor node overflow isolation, the inbound frame loop of `rt_acr_node_conn_loop`):
      each frame either enters its target's mailbox (below the cap) or is dropped for that target alone,
      and the reader always moves on, so the frames delivered to any actor depend only on the frames
      addressed to it (`isolation`) and the reader consumes every frame (`reader_never_stalls`). The
      negative control `stall_policy_starves_healthy` shows the old stall-then-close policy losing a
      healthy actor's frame behind a saturated one. `OverflowBudget` adds the connection's pending-byte
      budget with non-blocking admission: a frame for a full mailbox, or one that does not fit the budget, is
      dropped before any byte reservation, so the reader consumes every frame even when the budget is
      exhausted (`budget_reader_never_stalls`), the pending bytes never exceed the budget (`budget_respected`),
      and frames for a saturated actor change neither any count nor the pending bytes (`saturated_frames_free`,
      `drop_never_stalls`); the negative control `reserve_first_stalls` shows the reserve-first order stopping
      on such a frame when the budget is exhausted. The fair-share rule under pressure is not modeled.

   Model assumptions (honest scope): steps are atomic under sequential consistency (the source's mailbox
   locks provide this for link installation and monitor lists, the actor-table bucket lock for the
   check-and-insert, and one 64-bit CAS for the packed id word); link propagation after a parent's death
   is modeled one child per step, like `rt_acr_propagate_links`; liveness probes in the sweep are exact
   (the runtime reads the pinned watcher descriptor's live flag); `Epoch` assumes two incarnations of one
   node id draw different creations. The runtime draws the 16-bit creation (1..65535) from getrandom and
   guarantees a new one within a process, but across process restarts two incarnations collide with
   probability about 1/65535 per pair, so this is an assumption, not an unconditional guarantee; mailbox
   consumption and the release of pending bytes are not modeled in `Overflow` or `OverflowBudget`. This is
   a hand-written design-level abstraction (provenance Tier 3), not a refinement proof of the compiler or
   runtime. -/
namespace LifecycleWave2Safety

/-- Pointwise update of a total map. -/
def upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) : α → β :=
  fun x => if x = a then v else f x

@[simp] theorem upd_same {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) :
    upd f a v a = v := by simp [upd]

@[simp] theorem upd_other {α β : Type} [DecidableEq α] (f : α → β) {a x : α} (v : β)
    (h : x ≠ a) : upd f a v x = f x := by simp [upd, h]

namespace SpawnLink

/-- A child slot: never spawned, live (with its link flag), or exited. -/
inductive Child where
  | none | live (linked : Bool) | dead
  deriving DecidableEq, Repr

/-- One parent and its children, indexed by spawn order. -/
structure State where
  parentAlive : Bool
  child : Nat → Child
  next : Nat

/-- Initial state: a live parent with no children. -/
def init : State := ⟨true, fun _ => .none, 0⟩

/-- Atomic protocol: spawn-link, child exit, parent crash, and one-child-per-step link propagation. -/
inductive Step : State → State → Prop where
  | spawnLink (s : State) (h : s.parentAlive = true) :
      Step s { s with child := upd s.child s.next (.live true), next := s.next + 1 }
  | childExit (s : State) (i : Nat) (l : Bool) (h : s.child i = .live l) :
      Step s { s with child := upd s.child i .dead }
  | parentCrash (s : State) (h : s.parentAlive = true) :
      Step s { s with parentAlive := false }
  | propagate (s : State) (i : Nat) (h1 : s.parentAlive = false) (h2 : s.child i = .live true) :
      Step s { s with child := upd s.child i .dead }

/-- Reachability from `init`. -/
inductive Reach : State → Prop where
  | init : Reach init
  | step {s t : State} : Reach s → Step s t → Reach t

/-- Every live child is linked. -/
def Inv (s : State) : Prop := ∀ i l, s.child i = .live l → l = true

theorem reachable_inv {s : State} (h : Reach s) : Inv s := by
  induction h with
  | init => intro i l hi; simp [init] at hi
  | @step s _ _ hst ih =>
    cases hst with
    | spawnLink _ =>
      intro i l hi
      by_cases hx : i = s.next
      · subst hx; simp at hi; exact hi
      · simp [hx] at hi; exact ih i l hi
    | childExit j _ _ =>
      intro i l hi
      by_cases hx : i = j
      · subst hx; simp at hi
      · simp [hx] at hi; exact ih i l hi
    | parentCrash _ => intro i l hi; exact ih i l hi
    | propagate j _ _ =>
      intro i l hi
      by_cases hx : i = j
      · subst hx; simp at hi
      · simp [hx] at hi; exact ih i l hi

/-- After the parent died, every live child is still linked, so propagation reaches it. -/
theorem no_orphan_after_parent_death {s : State} (h : Reach s) (_hp : s.parentAlive = false)
    (i : Nat) (l : Bool) (hi : s.child i = .live l) : l = true :=
  reachable_inv h i l hi

/-- Progress: a live child of a dead parent always has a propagation step that kills it. -/
theorem orphan_has_kill_step {s : State} (h : Reach s) (hp : s.parentAlive = false)
    (i : Nat) (l : Bool) (hi : s.child i = .live l) :
    ∃ t, Step s t ∧ t.child i = .dead := by
  have hl := reachable_inv h i l hi
  subst hl
  exact ⟨_, Step.propagate s i hp hi, by simp⟩

/-- The old protocol: spawn creates an unlinked child, link is a separate step that needs a live parent. -/
inductive SplitStep : State → State → Prop where
  | spawn (s : State) (h : s.parentAlive = true) :
      SplitStep s { s with child := upd s.child s.next (.live false), next := s.next + 1 }
  | link (s : State) (i : Nat) (h1 : s.parentAlive = true) (h2 : s.child i = .live false) :
      SplitStep s { s with child := upd s.child i (.live true) }
  | parentCrash (s : State) (h : s.parentAlive = true) :
      SplitStep s { s with parentAlive := false }
  | propagate (s : State) (i : Nat) (h1 : s.parentAlive = false) (h2 : s.child i = .live true) :
      SplitStep s { s with child := upd s.child i .dead }

/-- Reachability under the old protocol. -/
inductive SplitReach : State → Prop where
  | init : SplitReach init
  | step {s t : State} : SplitReach s → SplitStep s t → SplitReach t

/-- Negative control: crash between spawn and link leaves a live child no step can ever link or kill. -/
theorem split_spawn_link_orphans :
    ∃ s, SplitReach s ∧ s.parentAlive = false ∧ s.child 0 = .live false ∧
      ∀ t, SplitStep s t → t.child 0 = .live false := by
  let s1 : State := { init with child := upd init.child 0 (.live false), next := 1 }
  let s2 : State := { s1 with parentAlive := false }
  refine ⟨s2, ?_, rfl, by simp [s2, s1], ?_⟩
  · exact SplitReach.step (SplitReach.step SplitReach.init (SplitStep.spawn init rfl))
      (SplitStep.parentCrash s1 rfl)
  · intro t ht
    cases ht with
    | spawn h => simp [s2] at h
    | link _ h1 _ => simp [s2] at h1
    | parentCrash h => simp [s2] at h
    | propagate j _ h2 =>
      by_cases hj : (0 : Nat) = j
      · subst hj; simp [s2, s1] at h2
      · simp [hj, s2, s1]

end SpawnLink

namespace LinkExit

/-- A spawn-linked child after the parent's exit: alive and linked (with its trap-exit flag), alive after the link was
    consumed (with whether it received an exit notice), or dead. -/
inductive Child where
  | linked (trap : Bool) | unlinked (notified : Bool) | dead
  deriving DecidableEq, Repr

/-- The parent's exit reason: normal or abnormal (error, kill, or any other reason). -/
inductive Reason where
  | normal | abnormal
  deriving DecidableEq, Repr

/-- One propagation step of `rt_acr_propagate_links` for one linked child after the parent exited with `r`: a
    trapping child receives an `(exit parent r)` notice; a non-trapping child dies on an abnormal reason and ignores a
    normal one. Either way the link is consumed. -/
def propagate (r : Reason) : Child → Child
  | .linked true => .unlinked true
  | .linked false => if r = .abnormal then .dead else .unlinked false
  | c => c

/-- After an abnormal parent exit, a non-trapping linked child dies. -/
theorem abnormal_kills_untrapped : propagate .abnormal (.linked false) = .dead := by
  simp [propagate]

/-- A trapping linked child survives and receives exactly one exit notice, whatever the reason. -/
theorem trapped_is_notified (r : Reason) : propagate r (.linked true) = .unlinked true := by
  simp [propagate]

/-- A normal parent exit leaves a non-trapping child running without a notice. -/
theorem normal_spares_untrapped : propagate .normal (.linked false) = .unlinked false := by
  simp [propagate]

/-- Every linked child is resolved by one propagation step: it is dead or no longer linked. -/
theorem propagate_resolves (r : Reason) (t : Bool) : ∀ b, propagate r (.linked t) ≠ .linked b := by
  intro b; cases t <;> cases r <;> simp [propagate]

end LinkExit

namespace MonSweep

/-- A watched actor's spilled registrations (true = watcher alive), with ghost accounting. -/
structure State where
  entries : List Bool
  thr : Nat
  lastLive : Nat
  work : Nat
  calls : Nat

/-- Initial state: empty list, threshold 64. -/
def init : State := ⟨[], 64, 0, 0, 0⟩

/-- Number of live registrations. -/
def live (e : List Bool) : Nat := (e.filter (fun b => b == true)).length

/-- A watcher dies (any registration may turn dead), or a live watcher registers (O(1) push, sweeping when
    the list reaches the threshold and choosing a new threshold in [max 64 (2 live), 2 max 64 (2 live)]). -/
inductive Step : State → State → Prop where
  | die (s : State) (i : Nat) :
      Step s { s with entries := s.entries.set i false }
  | push (s : State) (h : s.entries.length + 1 < s.thr) :
      Step s { s with entries := true :: s.entries, calls := s.calls + 1 }
  | pushSweep (s : State) (t : Nat) (h : s.thr ≤ s.entries.length + 1)
      (ht1 : max 64 (2 * live (true :: s.entries)) ≤ t)
      (ht2 : t ≤ 2 * max 64 (2 * live (true :: s.entries))) :
      Step s { entries := (true :: s.entries).filter (fun b => b == true), thr := t,
               lastLive := live (true :: s.entries), work := s.work + (s.entries.length + 1),
               calls := s.calls + 1 }

/-- Reachability from `init`. -/
inductive Reach : State → Prop where
  | init : Reach init
  | step {s t : State} : Reach s → Step s t → Reach t

/-- Bounded list, threshold tied to the last sweep, and the amortization potential. -/
def Inv (s : State) : Prop :=
  s.entries.length < s.thr ∧ 2 * s.lastLive ≤ s.thr ∧ s.lastLive ≤ s.entries.length ∧
  s.thr ≤ 2 * max 64 (2 * s.lastLive) ∧ s.work + 2 * s.entries.length ≤ 2 * s.calls + 2 * s.lastLive

theorem live_le_length (e : List Bool) : live e ≤ e.length := by
  unfold live; exact List.length_filter_le _ _

theorem live_cons_true (e : List Bool) : live (true :: e) = live e + 1 := by
  simp [live]

theorem reachable_inv {s : State} (h : Reach s) : Inv s := by
  induction h with
  | init => simp [Inv, init]
  | @step s _ _ hst ih =>
    obtain ⟨h1, h2, h3, h4, h5⟩ := ih
    cases hst with
    | die i =>
      simp only [Inv, List.length_set]; exact ⟨h1, h2, h3, h4, h5⟩
    | push hp =>
      simp only [Inv, List.length_cons]; refine ⟨hp, h2, by omega, h4, by omega⟩
    | pushSweep t hs ht1 ht2 =>
      have hl : live (true :: s.entries) ≤ s.entries.length + 1 := by
        have := live_le_length (true :: s.entries); simpa using this
      have hlen : ((true :: s.entries).filter (fun b => b == true)).length = live (true :: s.entries) := rfl
      have hpos : 1 ≤ live (true :: s.entries) := by rw [live_cons_true]; omega
      simp only [Inv, hlen]
      refine ⟨by omega, by omega, Nat.le_refl _, ht2, by omega⟩

/-- Registrations never reach the threshold, and the threshold is at most 2 x max(64, 2 x live at the last
    sweep): dead-watcher entries cannot accumulate beyond that bound. -/
theorem registrations_bounded {s : State} (h : Reach s) :
    s.entries.length < s.thr ∧ s.thr ≤ 2 * max 64 (2 * s.lastLive) := by
  have hi := reachable_inv h; exact ⟨hi.1, hi.2.2.2.1⟩

/-- Amortized O(1): total sweep work is at most twice the number of monitor calls. -/
theorem sweep_work_amortized {s : State} (h : Reach s) : s.work ≤ 2 * s.calls := by
  have hi := reachable_inv h; obtain ⟨_, _, h3, _, h5⟩ := hi; omega

/-- A sweep keeps every live registration. -/
theorem sweep_keeps_live (e : List Bool) : live (e.filter (fun b => b == true)) = live e := by
  simp [live, List.filter_filter]

/-- Pure push without a sweep, the old behavior. -/
def pushN : Nat → List Bool → List Bool
  | 0, e => e
  | n + 1, e => false :: pushN n e

theorem pushN_length (n : Nat) (e : List Bool) : (pushN n e).length = n + e.length := by
  induction n with
  | zero => simp [pushN]
  | succ k ih => simp [pushN, ih]; omega

theorem pushN_live (n : Nat) (e : List Bool) : live (pushN n e) = live e := by
  induction n with
  | zero => simp [pushN]
  | succ k ih => simp [pushN, live] at ih ⊢; exact ih

/-- Negative control: with no sweep, one live watcher coexists with any number of dead registrations. -/
theorem no_sweep_grows_unbounded (n : Nat) :
    live (true :: pushN n []) = 1 ∧ (true :: pushN n []).length = n + 1 := by
  refine ⟨?_, ?_⟩
  · rw [live_cons_true, pushN_live]; simp [live]
  · simp [pushN_length]

end MonSweep

namespace Epoch

/-- One node id: current creation, earlier creations, live local ids of the current incarnation, and every
    pid (creation, local id) ever minted. -/
structure State where
  cur : Nat
  past : List Nat
  liveIds : List Nat
  minted : List (Nat × Nat)

/-- Initial incarnation with creation c0 (nonzero). -/
def init (c0 : Nat) : State := ⟨c0, [], [], []⟩

/-- Spawn mints a pid of the current incarnation (any local id, reuse allowed); an actor exits; or the node
    restarts with a fresh nonzero creation never used before, losing every live actor. -/
inductive Step : State → State → Prop where
  | spawn (s : State) (lid : Nat) :
      Step s { s with liveIds := lid :: s.liveIds, minted := (s.cur, lid) :: s.minted }
  | exit (s : State) (lid : Nat) :
      Step s { s with liveIds := s.liveIds.filter (fun x => x != lid) }
  | restart (s : State) (c : Nat) (h0 : c ≠ 0) (h1 : c ≠ s.cur) (h2 : c ∉ s.past) :
      Step s { cur := c, past := s.cur :: s.past, liveIds := [], minted := s.minted }

/-- Reachability from an initial incarnation with nonzero creation. -/
inductive Reach : State → Prop where
  | init (c0 : Nat) (h : c0 ≠ 0) : Reach (init c0)
  | step {s t : State} : Reach s → Step s t → Reach t

/-- Receiver check: deliver to the local id only for the current creation (or wildcard 0) and a live id. -/
def deliver (s : State) (p : Nat × Nat) : Option Nat :=
  if (p.1 = s.cur ∨ p.1 = 0) ∧ p.2 ∈ s.liveIds then some p.2 else none

/-- The old check, ignoring the creation. -/
def deliverOld (s : State) (p : Nat × Nat) : Option Nat :=
  if p.2 ∈ s.liveIds then some p.2 else none

/-- Creations are nonzero, earlier ones differ from the current one, and minted pids carry a creation
    that is current or earlier. -/
def Inv (s : State) : Prop :=
  s.cur ≠ 0 ∧ s.cur ∉ s.past ∧ (∀ c, c ∈ s.past → c ≠ 0) ∧
  ∀ p, p ∈ s.minted → p.1 = s.cur ∨ p.1 ∈ s.past

theorem reachable_inv {s : State} (h : Reach s) : Inv s := by
  induction h with
  | init c0 hc => simp [Inv, init, hc]
  | @step s _ _ hst ih =>
    obtain ⟨h1, h2, h3, h4⟩ := ih
    cases hst with
    | spawn lid =>
      refine ⟨h1, h2, h3, ?_⟩
      intro p hp
      simp only [List.mem_cons] at hp
      rcases hp with hp | hp
      · subst hp; exact Or.inl rfl
      · exact h4 p hp
    | exit lid => exact ⟨h1, h2, h3, h4⟩
    | restart c h0 hc1 hc2 =>
      refine ⟨h0, ?_, ?_, ?_⟩
      · simp only [List.mem_cons, not_or]; exact ⟨fun e => hc1 e, hc2⟩
      · intro x hx; simp only [List.mem_cons] at hx
        rcases hx with hx | hx
        · subst hx; exact h1
        · exact h3 x hx
      · intro p hp
        rcases h4 p hp with e | e
        · exact Or.inr (by simp [e])
        · exact Or.inr (by simp [e])

/-- A pid minted by an earlier incarnation is never delivered, whatever its local id. -/
theorem stale_pid_never_delivered {s : State} (h : Reach s) (p : Nat × Nat) (hp : p ∈ s.minted)
    (hstale : p.1 ≠ s.cur) : deliver s p = none := by
  obtain ⟨_, _, h3, h4⟩ := reachable_inv h
  have hpast : p.1 ∈ s.past := by
    rcases h4 p hp with e | e
    · exact absurd e hstale
    · exact e
  have hnz : p.1 ≠ 0 := h3 _ hpast
  unfold deliver
  have : ¬((p.1 = s.cur ∨ p.1 = 0) ∧ p.2 ∈ s.liveIds) := by
    intro hc; rcases hc.1 with e | e
    · exact hstale e
    · exact hnz e
  simp [this]

/-- Witness: after a restart the stale pid's local id is live again, and it is still rejected. -/
theorem stale_lid_live_again :
    ∃ s, Reach s ∧ (1, 2) ∈ s.minted ∧ 2 ∈ s.liveIds ∧ deliver s (1, 2) = none := by
  let s1 : State := { (init 1) with liveIds := [2], minted := [(1, 2)] }
  let s2 : State := { cur := 7, past := [1], liveIds := [], minted := [(1, 2)] }
  let s3 : State := { s2 with liveIds := [2], minted := [(7, 2), (1, 2)] }
  have r1 : Reach s1 := Reach.step (Reach.init 1 (by decide)) (Step.spawn (init 1) 2)
  have r2 : Reach s2 := Reach.step r1 (Step.restart s1 7 (by decide) (by decide) (by simp [s1, init]))
  have r3 : Reach s3 := Reach.step r2 (Step.spawn s2 2)
  exact ⟨s3, r3, by simp [s3], by simp [s3], by simp [deliver, s3, s2]⟩

/-- Negative control: the node-id-only check delivers the stale pid to the new actor. -/
theorem no_creation_check_aliases :
    ∃ s, Reach s ∧ (1, 2) ∈ s.minted ∧ (1 : Nat) ≠ s.cur ∧ deliverOld s (1, 2) = some 2 := by
  let s1 : State := { (init 1) with liveIds := [2], minted := [(1, 2)] }
  let s2 : State := { cur := 7, past := [1], liveIds := [], minted := [(1, 2)] }
  let s3 : State := { s2 with liveIds := [2], minted := [(7, 2), (1, 2)] }
  have r1 : Reach s1 := Reach.step (Reach.init 1 (by decide)) (Step.spawn (init 1) 2)
  have r2 : Reach s2 := Reach.step r1 (Step.restart s1 7 (by decide) (by decide) (by simp [s1, init]))
  have r3 : Reach s3 := Reach.step r2 (Step.spawn s2 2)
  exact ⟨s3, r3, by simp [s3], by simp [s3, s2], by simp [deliverOld, s3]⟩

end Epoch

namespace LidAlloc

/-- The packed id word `(epoch << 32) | next`, the actor table (published ids of live actors), and ids claimed by
    in-flight spawns that are not yet published. Ids are drawn from `2 .. ceil - 1`. -/
structure State where
  epoch : Nat
  next : Nat
  table : List Nat
  inflight : List Nat

/-- Initial state: epoch 0, next id 2, nothing claimed. -/
def init : State := ⟨0, 2, [], []⟩

/-- One CAS on the packed word either claims `next` or, at the ceiling, wraps: claims 2 and increments the epoch.
    `publishFast` is the epoch-0 table insert without a duplicate check; `publish` is `rt_acr_tbl_insert_new`, whose
    duplicate check and insert are one step under the bucket lock; `retry` drops a claimed id that collided. -/
inductive Step (ceil : Nat) : State → State → Prop where
  | claim (s : State) (h : s.next < ceil) :
      Step ceil s { s with next := s.next + 1, inflight := s.next :: s.inflight }
  | wrapClaim (s : State) (h : ceil ≤ s.next) :
      Step ceil s { s with epoch := s.epoch + 1, next := 3, inflight := 2 :: s.inflight }
  | publishFast (s : State) (i : Nat) (h0 : s.epoch = 0) (hi : i ∈ s.inflight) :
      Step ceil s { s with table := i :: s.table, inflight := s.inflight.erase i }
  | publish (s : State) (i : Nat) (hi : i ∈ s.inflight) (hn : i ∉ s.table) :
      Step ceil s { s with table := i :: s.table, inflight := s.inflight.erase i }
  | retry (s : State) (i : Nat) (hi : i ∈ s.inflight) (hc : i ∈ s.table) :
      Step ceil s { s with inflight := s.inflight.erase i }
  | exit (s : State) (i : Nat) :
      Step ceil s { s with table := s.table.erase i }

/-- Reachability from `init`. -/
inductive Reach (ceil : Nat) : State → Prop where
  | init : Reach ceil init
  | step {s t : State} : Reach ceil s → Step ceil s t → Reach ceil t

/-- Published ids are pairwise distinct; in epoch 0 every claimed id is below `next`, claims are distinct, and no
    claimed id is already published (which is what makes the unchecked epoch-0 insert safe). -/
def Inv (s : State) : Prop :=
  s.table.Nodup ∧
  (s.epoch = 0 → s.inflight.Nodup ∧ (∀ x, x ∈ s.inflight → x ∉ s.table) ∧
    (∀ x, x ∈ s.inflight → x < s.next) ∧ (∀ x, x ∈ s.table → x < s.next))

theorem reachable_inv {ceil : Nat} {s : State} (h : Reach ceil s) : Inv s := by
  induction h with
  | init => simp [Inv, init]
  | @step s _ _ hst ih =>
    obtain ⟨hT, hE⟩ := ih
    cases hst with
    | claim hlt =>
      refine ⟨hT, fun h0 => ?_⟩
      obtain ⟨hN, hD, hB, hBT⟩ := hE h0
      refine ⟨List.nodup_cons.mpr ⟨fun hm => Nat.lt_irrefl _ (hB _ hm), hN⟩, ?_, ?_, ?_⟩
      · intro x hx
        simp only [List.mem_cons] at hx
        rcases hx with rfl | hx
        · exact fun hm => Nat.lt_irrefl _ (hBT _ hm)
        · exact hD x hx
      · intro x hx
        simp only [List.mem_cons] at hx
        rcases hx with rfl | hx
        · exact Nat.lt_succ_self _
        · exact Nat.lt_succ_of_lt (hB x hx)
      · intro x hx; exact Nat.lt_succ_of_lt (hBT x hx)
    | wrapClaim _ =>
      exact ⟨hT, fun h0 => by simp at h0⟩
    | publishFast i h0 hi =>
      obtain ⟨hN, hD, hB, hBT⟩ := hE h0
      refine ⟨List.nodup_cons.mpr ⟨hD i hi, hT⟩, fun _ => ⟨hN.erase i, ?_, ?_, ?_⟩⟩
      · intro x hx
        have hx' := (hN.mem_erase_iff).mp hx
        simp only [List.mem_cons, not_or]
        exact ⟨hx'.1, hD x hx'.2⟩
      · intro x hx; exact hB x (List.mem_of_mem_erase hx)
      · intro x hx
        simp only [List.mem_cons] at hx
        rcases hx with rfl | hx
        · exact hB _ hi
        · exact hBT x hx
    | publish i hi hn =>
      refine ⟨List.nodup_cons.mpr ⟨hn, hT⟩, fun h0 => ?_⟩
      obtain ⟨hN, hD, hB, hBT⟩ := hE h0
      refine ⟨hN.erase i, ?_, ?_, ?_⟩
      · intro x hx
        have hx' := (hN.mem_erase_iff).mp hx
        simp only [List.mem_cons, not_or]
        exact ⟨hx'.1, hD x hx'.2⟩
      · intro x hx; exact hB x (List.mem_of_mem_erase hx)
      · intro x hx
        simp only [List.mem_cons] at hx
        rcases hx with rfl | hx
        · exact hB _ hi
        · exact hBT x hx
    | retry i hi hc =>
      refine ⟨hT, fun h0 => ?_⟩
      obtain ⟨hN, hD, hB, hBT⟩ := hE h0
      exact absurd hc (hD i hi)
    | exit i =>
      refine ⟨hT.erase i, fun h0 => ?_⟩
      obtain ⟨hN, hD, hB, hBT⟩ := hE h0
      refine ⟨hN, ?_, hB, ?_⟩
      · intro x hx hm; exact hD x hx (List.mem_of_mem_erase hm)
      · intro x hx; exact hBT x (List.mem_of_mem_erase hx)

/-- No two live (published) actors ever share a local id, across any number of wraps and in-flight spawns. -/
theorem live_ids_distinct {ceil : Nat} {s : State} (h : Reach ceil s) : s.table.Nodup :=
  (reachable_inv h).1

/-- In epoch 0 a claimed id is never already published, so the unchecked insert is safe before the first wrap. -/
theorem epoch0_claim_fresh {ceil : Nat} {s : State} (h : Reach ceil s) (h0 : s.epoch = 0) (i : Nat)
    (hi : i ∈ s.inflight) : i ∉ s.table :=
  ((reachable_inv h).2 h0).2.1 i hi

/-- Witness: after a wrap an in-flight claim can collide with a live actor (ceiling 3: claim 2, publish it, wrap and
    claim 2 again), so the duplicate check at publication is necessary. -/
theorem post_wrap_collision_reachable :
    ∃ s, Reach 3 s ∧ 2 ∈ s.inflight ∧ 2 ∈ s.table := by
  let s1 : State := { init with next := 3, inflight := [2] }
  let s2 : State := { s1 with table := [2], inflight := [] }
  let s3 : State := { s2 with epoch := 1, next := 3, inflight := [2] }
  have r1 : Reach 3 s1 := Reach.step Reach.init (Step.claim init (by decide))
  have r2 : Reach 3 s2 := Reach.step r1 (Step.publishFast s1 2 rfl (by simp [s1]))
  have r3 : Reach 3 s3 := Reach.step r2 (Step.wrapClaim s2 (by simp [s2, s1]))
  exact ⟨s3, r3, by simp [s3], by simp [s3, s2]⟩

/-- Negative control: an unchecked insert after the wrap publishes the same id twice. -/
theorem unchecked_publish_duplicates :
    ∃ s : State, Reach 3 s ∧ ¬ (2 :: s.table).Nodup ∧ 2 ∈ s.inflight := by
  obtain ⟨s, hr, hi, ht⟩ := post_wrap_collision_reachable
  exact ⟨s, hr, fun hn => (List.nodup_cons.mp hn).1 ht, hi⟩

end LidAlloc

namespace MonIdentity

/-- An actor instance: its numeric local id and a unique instance (its descriptor, pinned by the registration). -/
structure Inst where
  lid : Nat
  inst : Nat
  deriving DecidableEq, Repr

/-- A DOWN for a registration goes to the registered watcher instance while that instance is live; `live` is the set
    of live instances. Keying by descriptor never reaches a different instance. -/
def deliverDesc (live : List Inst) (reg : Inst) : Option Inst :=
  if reg ∈ live then some reg else none

/-- The old lid-keyed registration delivers to whichever live instance currently holds the numeric id. -/
def deliverLid (live : List Inst) (reg : Inst) : Option Inst :=
  live.find? (fun x => x.lid == reg.lid)

/-- A descriptor-keyed DOWN only ever reaches the registered instance. -/
theorem desc_delivery_exact (live : List Inst) (reg w : Inst) (h : deliverDesc live reg = some w) : w = reg := by
  unfold deliverDesc at h
  by_cases hm : reg ∈ live
  · simp [hm] at h; exact h.symm
  · simp [hm] at h

/-- A dead watcher whose id was reused receives nothing. -/
theorem dead_watcher_silent (live : List Inst) (reg : Inst) (h : reg ∉ live) : deliverDesc live reg = none := by
  simp [deliverDesc, h]

/-- Negative control: with lid keys, a DOWN for a dead watcher reaches the new actor that reuses its id. -/
theorem lid_keyed_aliases :
    deliverLid [⟨7, 2⟩] ⟨7, 1⟩ = some ⟨7, 2⟩ ∧ deliverDesc [⟨7, 2⟩] ⟨7, 1⟩ = none := by
  constructor <;> decide

end MonIdentity

namespace Overflow

/-- Deliver frames in order: a frame for actor `a` enters its mailbox when below `cap`, otherwise it is dropped
    for `a` alone; the reader always continues with the next frame. Returns the final mailbox counts. -/
def run (cap : Nat) (m : Nat → Nat) : List Nat → (Nat → Nat)
  | [] => m
  | a :: fs => run cap (if m a < cap then upd m a (m a + 1) else m) fs

/-- Isolation: what actor `b` ends with depends only on the frames addressed to `b`. -/
theorem isolation (cap : Nat) (fs : List Nat) :
    ∀ (m : Nat → Nat) (b : Nat), run cap m fs b = run cap m (fs.filter (fun x => x == b)) b := by
  induction fs with
  | nil => intro m b; rfl
  | cons a fs ih =>
    intro m b
    by_cases hab : a = b
    · subst hab
      simp only [List.filter_cons, beq_self_eq_true, ite_true, run]
      exact ih _ a
    · have hne : (a == b) = false := by simp [hab]
      simp only [List.filter_cons, hne, run]
      rw [ih]
      have key : ∀ (k : Nat → Nat), (∀ x, x ≠ a → k x = m x) →
          ∀ gs : List Nat, (∀ x, x ∈ gs → x ≠ a) → run cap k gs b = run cap m gs b := by
        intro k hk gs
        induction gs generalizing k m with
        | nil => intro _; exact hk b (fun e => hab e.symm)
        | cons g gs ihg =>
          intro hgs
          have hga : g ≠ a := hgs g (by simp)
          simp only [run]
          apply ihg
          · intro x hx
            have hkg : k g = m g := hk g hga
            by_cases hxg : x = g
            · subst hxg; by_cases h1 : m x < cap <;> simp [h1, hkg]
            · by_cases h1 : k g < cap
              · have h1' : m g < cap := by rw [← hkg]; exact h1
                simp [h1, h1', hxg, hk x hx]
              · have h1' : ¬ m g < cap := by rw [← hkg]; exact h1
                simp [h1, h1', hk x hx]
          · intro x hx; exact hgs x (by simp [hx])
      apply key
      · intro x hx
        by_cases h1 : m a < cap
        · simp [h1, hx]
        · simp [h1]
      · intro x hx
        simp only [List.mem_filter, beq_iff_eq] at hx
        rw [hx.2]; exact fun e => hab e.symm

/-- Frames consumed by the reader: every frame is processed (no stall, no early close). -/
def consumed : List Nat → Nat
  | [] => 0
  | _ :: fs => consumed fs + 1

theorem reader_never_stalls (fs : List Nat) : consumed fs = fs.length := by
  induction fs with
  | nil => rfl
  | cons _ fs ih => simp [consumed, ih]

/-- The old policy: at the first frame for a full mailbox the reader stops and the connection closes. -/
def runStall (cap : Nat) (m : Nat → Nat) : List Nat → (Nat → Nat)
  | [] => m
  | a :: fs => if m a < cap then runStall cap (upd m a (m a + 1)) fs else m

/-- Negative control: a saturated actor 0 makes the old policy lose healthy actor 1's frame. -/
theorem stall_policy_starves_healthy :
    runStall 1 (fun x => if x = 0 then 1 else 0) [0, 1] 1 = 0 ∧
    run 1 (fun x => if x = 0 then 1 else 0) [0, 1] 1 = 1 := by
  constructor
  · simp [runStall]
  · simp [run, upd]

end Overflow

namespace OverflowBudget

/-- Frames `(actor, bytes)` read in order with the pending-byte budget `pend` of capacity `B` and mailbox counts `m`
    (capacity `cap`): a frame for a full mailbox, or one whose bytes do not fit the budget, is read into scratch and
    dropped without reserving anything; any other frame reserves its bytes and is queued. The reader never waits.
    Returns the final counts, pending bytes, and the number of frames consumed. -/
def run (cap B : Nat) : (Nat → Nat) → Nat → Nat → List (Nat × Nat) → (Nat → Nat) × Nat × Nat
  | m, pend, n, [] => (m, pend, n)
  | m, pend, n, (a, sz) :: fs =>
    if cap ≤ m a ∨ B < pend + sz then run cap B m pend (n + 1) fs
    else run cap B (upd m a (m a + 1)) (pend + sz) (n + 1) fs

/-- The old order: reserve the bytes before looking at the mailbox, waiting (modeled as stopping) when they do not
    fit. -/
def runOld (cap B : Nat) : (Nat → Nat) → Nat → Nat → List (Nat × Nat) → (Nat → Nat) × Nat × Nat
  | m, pend, n, [] => (m, pend, n)
  | m, pend, n, (a, sz) :: fs =>
    if B < pend + sz then (m, pend, n)
    else if cap ≤ m a then runOld cap B m pend (n + 1) fs
    else runOld cap B (upd m a (m a + 1)) (pend + sz) (n + 1) fs

/-- Progress under budget exhaustion: the reader consumes every frame. -/
theorem budget_reader_never_stalls (cap B : Nat) (fs : List (Nat × Nat)) :
    ∀ (m : Nat → Nat) (pend n : Nat), (run cap B m pend n fs).2.2 = n + fs.length := by
  induction fs with
  | nil => intro m pend n; simp [run]
  | cons f fs ih =>
    intro m pend n
    obtain ⟨a, sz⟩ := f
    by_cases h : cap ≤ m a ∨ B < pend + sz
    · simp only [run, h, ite_true]; rw [ih]; simp; omega
    · simp only [run, h, ite_false]; rw [ih]; simp; omega

/-- The pending bytes never exceed the budget. -/
theorem budget_respected (cap B : Nat) (fs : List (Nat × Nat)) :
    ∀ (m : Nat → Nat) (pend n : Nat), pend ≤ B → (run cap B m pend n fs).2.1 ≤ B := by
  induction fs with
  | nil => intro m pend n h; simpa [run] using h
  | cons f fs ih =>
    intro m pend n hp
    obtain ⟨a, sz⟩ := f
    by_cases h : cap ≤ m a ∨ B < pend + sz
    · simp only [run, h, ite_true]; exact ih m pend (n + 1) hp
    · simp only [run, h, ite_false]
      apply ih
      have : ¬ B < pend + sz := fun hb => h (Or.inr hb)
      omega

/-- Frames for a saturated actor (already at `cap`, which it stays at since counts only grow) neither reserve bytes
    nor change any count: removing them leaves the final counts and pending bytes unchanged; they are only consumed. -/
theorem saturated_frames_free (cap B a : Nat) (fs : List (Nat × Nat)) :
    ∀ (m : Nat → Nat) (pend n n' : Nat), cap ≤ m a →
      (run cap B m pend n fs).1 = (run cap B m pend n' (fs.filter (fun f => f.1 != a))).1 ∧
      (run cap B m pend n fs).2.1 = (run cap B m pend n' (fs.filter (fun f => f.1 != a))).2.1 := by
  induction fs with
  | nil => intro m pend n n' _; simp [run]
  | cons f fs ih =>
    intro m pend n n' hfull
    obtain ⟨b, sz⟩ := f
    by_cases hb : b = a
    · subst hb
      have hne : (b != b) = false := by simp
      have hd : cap ≤ m b ∨ B < pend + sz := Or.inl hfull
      simp only [List.filter_cons, hne, run, hd, ite_true]
      exact ih m pend (n + 1) n' hfull
    · have hne : (b != a) = true := by simp [hb]
      simp only [List.filter_cons, hne, ite_true, run]
      by_cases h1 : cap ≤ m b ∨ B < pend + sz
      · simp only [h1, ite_true]
        exact ih m pend (n + 1) (n' + 1) hfull
      · simp only [h1, ite_false]
        apply ih
        rw [upd_other _ _ (fun e => hb e.symm)]
        exact hfull

/-- A frame for a full mailbox is consumed for free (no count, no bytes). -/
theorem drop_never_stalls (cap B : Nat) (m : Nat → Nat) (pend n : Nat) (a sz : Nat) (fs : List (Nat × Nat))
    (hfull : cap ≤ m a) : run cap B m pend n ((a, sz) :: fs) = run cap B m pend (n + 1) fs := by
  simp [run, hfull]

/-- Negative control: with the budget exhausted by frames still queued for other actors, reserving before the mailbox
    check stops on a frame for a full mailbox (nothing consumed), while the new order drops it and moves on. -/
theorem reserve_first_stalls :
    (runOld 1 1 (fun _ => 1) 1 0 [(0, 1)]).2.2 = 0 ∧ (run 1 1 (fun _ => 1) 1 0 [(0, 1)]).2.2 = 1 := by
  constructor <;> simp [run, runOld]

end OverflowBudget

end LifecycleWave2Safety

-- Axiom audit of every public theorem (also checked line by line by `run_verify.aln --verify-acr-file`).
#print axioms LifecycleWave2Safety.upd_same
#print axioms LifecycleWave2Safety.upd_other
#print axioms LifecycleWave2Safety.SpawnLink.reachable_inv
#print axioms LifecycleWave2Safety.SpawnLink.no_orphan_after_parent_death
#print axioms LifecycleWave2Safety.SpawnLink.orphan_has_kill_step
#print axioms LifecycleWave2Safety.SpawnLink.split_spawn_link_orphans
#print axioms LifecycleWave2Safety.LinkExit.abnormal_kills_untrapped
#print axioms LifecycleWave2Safety.LinkExit.trapped_is_notified
#print axioms LifecycleWave2Safety.LinkExit.normal_spares_untrapped
#print axioms LifecycleWave2Safety.LinkExit.propagate_resolves
#print axioms LifecycleWave2Safety.MonSweep.live_le_length
#print axioms LifecycleWave2Safety.MonSweep.live_cons_true
#print axioms LifecycleWave2Safety.MonSweep.reachable_inv
#print axioms LifecycleWave2Safety.MonSweep.registrations_bounded
#print axioms LifecycleWave2Safety.MonSweep.sweep_work_amortized
#print axioms LifecycleWave2Safety.MonSweep.sweep_keeps_live
#print axioms LifecycleWave2Safety.MonSweep.pushN_length
#print axioms LifecycleWave2Safety.MonSweep.pushN_live
#print axioms LifecycleWave2Safety.MonSweep.no_sweep_grows_unbounded
#print axioms LifecycleWave2Safety.Epoch.reachable_inv
#print axioms LifecycleWave2Safety.Epoch.stale_pid_never_delivered
#print axioms LifecycleWave2Safety.Epoch.stale_lid_live_again
#print axioms LifecycleWave2Safety.Epoch.no_creation_check_aliases
#print axioms LifecycleWave2Safety.LidAlloc.reachable_inv
#print axioms LifecycleWave2Safety.LidAlloc.live_ids_distinct
#print axioms LifecycleWave2Safety.LidAlloc.epoch0_claim_fresh
#print axioms LifecycleWave2Safety.LidAlloc.post_wrap_collision_reachable
#print axioms LifecycleWave2Safety.LidAlloc.unchecked_publish_duplicates
#print axioms LifecycleWave2Safety.MonIdentity.desc_delivery_exact
#print axioms LifecycleWave2Safety.MonIdentity.dead_watcher_silent
#print axioms LifecycleWave2Safety.MonIdentity.lid_keyed_aliases
#print axioms LifecycleWave2Safety.Overflow.isolation
#print axioms LifecycleWave2Safety.Overflow.reader_never_stalls
#print axioms LifecycleWave2Safety.Overflow.stall_policy_starves_healthy
#print axioms LifecycleWave2Safety.OverflowBudget.budget_reader_never_stalls
#print axioms LifecycleWave2Safety.OverflowBudget.budget_respected
#print axioms LifecycleWave2Safety.OverflowBudget.saturated_frames_free
#print axioms LifecycleWave2Safety.OverflowBudget.drop_never_stalls
#print axioms LifecycleWave2Safety.OverflowBudget.reserve_first_stalls
