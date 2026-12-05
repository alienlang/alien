/- Wave 3E/3F slab TC detachment, park/wake and linear-send ownership models for the
   Alien Concurrent Runtime (ACR). Dependency-free Lean 4 (core only, no Lake, no Mathlib).

   What is proved (0 sorry, 0 axiom, 0 admit, 0 native_decide):
   1. `TC` (pooled 128 KiB thread contexts, `src/xa_acr_runtime.aln`): for every reachable state of
      an unbounded set of actors, TCs and workers, every TC carved from a pool chunk
      (`rt_acr_tc_get:868`) is either pooled (`rt_acr_tc_put:928`) or published at `act+32` by exactly
      one actor (`tc_single_owner`, `tc_pool_disjoint`, `tc_conservation`); reaped actors hold no TC
      (`dead_holds_no_tc`); a yield-kind-6 detach (`:3237-3307`) returns the TC to the pool exactly
      when `act+32` goes `Some -> None` on a live actor, and the pool gains a TC only that way
      (`detach_returns_tc`, `pool_gain_from_owner`); re-attachment (`:3169-3186`) claims a pooled TC,
      a fresh chunk TC, or the worker reserve (`sched TC+124104`, `:3178`), which is loaned only to an
      actor marked for forced teardown, never pooled, and released by the reap on its own worker
      (`:2812`) (`attach_source`, `reserve_only_for_teardown`, `reserve_returned_on_reap`).
   2. `Wake` (park/wake with a StoreLoad fence and a single-use wake token): after the receiver
      publishes `ST_WAITING` and rechecks mailbox and kill flag, a park that commits with mail or a
      kill pending always has a producer (`rt_acr_deliver_msg:2447`, `rt_acr_otp_force_exit`) that
      has not yet loaded the state; that load observes `ST_WAITING` and wakes it
      (`no_lost_wakeup`, `missed_check_observes_waiting`). At most one wake is granted per park
      epoch (`single_use_token`, `wakes_bounded`). The negative control `no_fence_loses_wakeup`
      shows that without the fence (recheck reading pre-store values) a wakeup is lost.
   3. `Linear` (affine `!T` buffers across isolated heaps): `OwnedBy sender -> InTransit mailbox ->
      OwnedBy receiver | Reclaimed`; a buffer never has two owners nor is both owned and queued
      (`single_owner`), dead actors own or are sent nothing (`dead_owns_nothing`), send to a dead
      PID and receiver crash reclaim (`dead_pid_send_reclaims`, `crash_reclaims`, matching the
      `rt_acr_reap_actor:2820-2827` mailbox drain), and reclamation is final (`reclaimed_final`).
   Each model has an inductive invariant (`reachable_inv`) and a non-vacuity trace.

   Model assumptions (honest scope): steps are atomic under sequential consistency (the source's
   locks, `xchg` and `fence` are assumed to provide this; weak memory is not modeled beyond the
   explicit no-fence control); `Wake` decouples a producer's publish from its state load, which
   over-approximates the `mbox_lock`-serialized source (every source interleaving is a model
   interleaving); the `acr_tc_attached` counter and the TC snapshot contents are not modeled;
   liveness results show an enabled step, not fairness. This is a hand-written abstraction, not a
   refinement proof of the compiler or runtime. -/
namespace SlabDetachment

/-- Pointwise update of a total map. -/
def upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) : α → β :=
  fun x => if x = a then v else f x

@[simp] theorem upd_same {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) :
    upd f a v a = v := by simp [upd]

theorem ifT {α : Sort _} {c : Prop} [Decidable c] {a b : α} (h : c) : (if c then a else b) = a := by
  simp [h]

theorem ifF {α : Sort _} {c : Prop} [Decidable c] {a b : α} (h : ¬c) : (if c then a else b) = b := by
  simp [h]

@[simp] theorem upd_other {α β : Type} [DecidableEq α] (f : α → β) {a x : α} (v : β)
    (h : x ≠ a) : upd f a v x = f x := by simp [upd, h]

namespace TC

inductive St where
  | ready | running | waiting | dead
  deriving DecidableEq, Repr

structure State where
  st : Nat → St
  tc : Nat → Option Nat
  killed : Nat → Bool
  runOn : Nat → Nat
  pool : Nat → Bool
  alloc : Nat → Bool
  rsv : Nat → Nat
  loan : Nat → Option Nat

def isRsv (s : State) (t : Nat) : Prop := ∃ w, s.rsv w = t

inductive Step : State → State → Prop where
  | spawn (s : State) (a : Nat) (h : s.st a = .dead) :
      Step s { s with st := upd s.st a .ready, killed := upd s.killed a false }
  | attachPool (s : State) (w a t : Nat) (hr : s.st a = .ready) (hn : s.tc a = none)
      (hp : s.pool t = true) :
      Step s { s with st := upd s.st a .running, tc := upd s.tc a (some t),
                      pool := upd s.pool t false, runOn := upd s.runOn a w }
  | attachFresh (s : State) (w a t : Nat) (hr : s.st a = .ready) (hn : s.tc a = none)
      (ha : s.alloc t = false) (hnr : ∀ v, s.rsv v ≠ t) :
      Step s { s with st := upd s.st a .running, tc := upd s.tc a (some t),
                      alloc := upd s.alloc t true, runOn := upd s.runOn a w }
  | attachReserve (s : State) (w a : Nat) (hr : s.st a = .ready) (hn : s.tc a = none)
      (hl : s.loan w = none) :
      Step s { s with st := upd s.st a .running, tc := upd s.tc a (some (s.rsv w)),
                      killed := upd s.killed a true, loan := upd s.loan w (some a),
                      runOn := upd s.runOn a w }
  | resume (s : State) (w a t : Nat) (hr : s.st a = .ready) (ht : s.tc a = some t) :
      Step s { s with st := upd s.st a .running, runOn := upd s.runOn a w }
  | preempt (s : State) (a : Nat) (hr : s.st a = .running) (hk : s.killed a = false) :
      Step s { s with st := upd s.st a .ready }
  | parkKeep (s : State) (a : Nat) (hr : s.st a = .running) (hk : s.killed a = false) :
      Step s { s with st := upd s.st a .waiting }
  | detach (s : State) (a t : Nat) (hr : s.st a = .running) (hk : s.killed a = false)
      (ht : s.tc a = some t) :
      Step s { s with st := upd s.st a .waiting, tc := upd s.tc a none,
                      pool := upd s.pool t true }
  | wake (s : State) (a : Nat) (hw : s.st a = .waiting) :
      Step s { s with st := upd s.st a .ready }
  | kill (s : State) (a : Nat) (hd : s.st a ≠ .dead) :
      Step s { s with killed := upd s.killed a true,
                      st := upd s.st a (if s.st a = .waiting then .ready else s.st a) }
  | reapPool (s : State) (w a t : Nat) (hr : s.st a = .running) (ho : s.runOn a = w)
      (ht : s.tc a = some t) (hne : t ≠ s.rsv w) :
      Step s { s with st := upd s.st a .dead, tc := upd s.tc a none,
                      pool := upd s.pool t true }
  | reapReserve (s : State) (w a : Nat) (hr : s.st a = .running) (ho : s.runOn a = w)
      (ht : s.tc a = some (s.rsv w)) :
      Step s { s with st := upd s.st a .dead, tc := upd s.tc a none,
                      loan := upd s.loan w none }
  | reapBare (s : State) (a : Nat) (hr : s.st a ≠ .dead) (ht : s.tc a = none) :
      Step s { s with st := upd s.st a .dead }

structure Inv (s : State) : Prop where
  rsvInj : ∀ v w, s.rsv v = s.rsv w → v = w
  rsvNotAlloc : ∀ w, s.alloc (s.rsv w) = false
  poolAlloc : ∀ t, s.pool t = true → s.alloc t = true
  tcSrc : ∀ a t, s.tc a = some t → s.alloc t = true ∨ ∃ w, t = s.rsv w ∧ s.loan w = some a
  poolFree : ∀ a t, s.pool t = true → s.tc a ≠ some t
  uniq : ∀ a b t, s.tc a = some t → s.tc b = some t → a = b
  conserv : ∀ t, s.alloc t = true → s.pool t = true ∨ ∃ a, s.tc a = some t
  deadBare : ∀ a, s.st a = .dead → s.tc a = none
  loanHeld : ∀ w a, s.loan w = some a →
    s.tc a = some (s.rsv w) ∧ s.st a = .running ∧ s.killed a = true ∧ s.runOn a = w

def Init (s : State) : Prop :=
  (∀ v w, s.rsv v = s.rsv w → v = w) ∧ (∀ a, s.st a = .dead) ∧ (∀ a, s.tc a = none) ∧
  (∀ t, s.pool t = false) ∧ (∀ t, s.alloc t = false) ∧ (∀ w, s.loan w = none)

inductive Reachable : State → Prop where
  | init (s : State) (h : Init s) : Reachable s
  | step (s t : State) (hs : Reachable s) (st : Step s t) : Reachable t

theorem init_inv {s : State} (h : Init s) : Inv s := by
  obtain ⟨hinj, _, htc, hp, ha, hl⟩ := h
  refine ⟨hinj, fun w => ha _, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro t ht; simp [hp t] at ht
  · intro a t ht; simp [htc a] at ht
  · intro a t ht; simp [hp t] at ht
  · intro a b t ha'; simp [htc a] at ha'
  · intro t ht; simp [ha t] at ht
  · intro a _; exact htc a
  · intro w a hw; simp [hl w] at hw


theorem step_inv {s s' : State} (hi : Inv s) (hst : Step s s') : Inv s' := by
  cases hst with
  | spawn a h =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.deadBare b hb
    · intro w b hw
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld w b hw
      have e : b ≠ a := by intro e; subst e; rw [h2] at h; cases h
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | attachPool w a t hr hn hp =>
    have tfree : ∀ b, s.tc b ≠ some t := fun b => hi.poolFree b t hp
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro x hx
      by_cases e : x = t
      · subst e; simp at hx
      · simp [e] at hx; exact hi.poolAlloc x hx
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb; subst hb; exact Or.inl (hi.poolAlloc _ hp)
      · simp [e] at hb; exact hi.tcSrc b x hb
    · intro b x hx hb
      by_cases ex : x = t
      · subst ex; simp at hx
      · simp [ex] at hx
        by_cases e : b = a
        · subst e; simp at hb; exact ex hb.symm
        · simp [e] at hb; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a <;> by_cases ec : c = a
      · rw [eb, ec]
      · subst eb; simp [ec] at hb hc; subst hb; exact absurd hc (tfree c)
      · subst ec; simp [eb] at hb hc; subst hc; exact absurd hb (tfree b)
      · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact Or.inr ⟨a, by simp⟩
      · rcases hi.conserv x hx with h | ⟨b, hb⟩
        · exact Or.inl (by simp [ex, h])
        · have e : b ≠ a := by intro e; subst e; rw [hn] at hb; cases hb
          exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h2] at hr; cases hr
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | attachFresh w a t hr hn ha hnr =>
    have tfree : ∀ b, s.tc b ≠ some t := by
      intro b hb
      rcases hi.tcSrc b t hb with h | ⟨v, hv, _⟩
      · rw [ha] at h; cases h
      · exact hnr v hv.symm
    refine ⟨hi.rsvInj, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro v
      have : s.rsv v ≠ t := hnr v
      simp [this, hi.rsvNotAlloc v]
    · intro x hx
      by_cases ex : x = t
      · subst ex; simp
      · simp [ex]; exact hi.poolAlloc x hx
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb; subst hb; exact Or.inl (by simp)
      · simp [e] at hb
        rcases hi.tcSrc b x hb with h | h
        · by_cases ex : x = t
          · subst ex; simp
          · exact Or.inl (by simp [ex, h])
        · exact Or.inr h
    · intro b x hx hb
      by_cases e : b = a
      · subst e; simp at hb; subst hb
        have := hi.poolAlloc _ hx; rw [ha] at this; cases this
      · simp [e] at hb; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a <;> by_cases ec : c = a
      · rw [eb, ec]
      · subst eb; simp [ec] at hb hc; subst hb; exact absurd hc (tfree c)
      · subst ec; simp [eb] at hb hc; subst hc; exact absurd hb (tfree b)
      · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact Or.inr ⟨a, by simp⟩
      · simp [ex] at hx
        rcases hi.conserv x hx with h | ⟨b, hb⟩
        · exact Or.inl h
        · have e : b ≠ a := by intro e; subst e; rw [hn] at hb; cases hb
          exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h2] at hr; cases hr
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | attachReserve w a hr hn hl =>
    have rfree : ∀ b, s.tc b ≠ some (s.rsv w) := by
      intro b hb
      rcases hi.tcSrc b _ hb with h | ⟨v, hv, hlv⟩
      · rw [hi.rsvNotAlloc] at h; cases h
      · have := hi.rsvInj _ _ hv; subst this; rw [hl] at hlv; cases hlv
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb; subst hb; exact Or.inr ⟨w, rfl, by simp⟩
      · simp [e] at hb
        rcases hi.tcSrc b x hb with h | ⟨v, hv, hlv⟩
        · exact Or.inl h
        · have ev : v ≠ w := by intro ev; subst ev; rw [hl] at hlv; cases hlv
          exact Or.inr ⟨v, hv, by simp [ev, hlv]⟩
    · intro b x hx hb
      by_cases e : b = a
      · subst e; simp at hb; subst hb
        have := hi.poolAlloc _ hx; rw [hi.rsvNotAlloc] at this; cases this
      · simp [e] at hb; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a <;> by_cases ec : c = a
      · rw [eb, ec]
      · subst eb; simp [ec] at hb hc; subst hb; exact absurd hc (rfree c)
      · subst ec; simp [eb] at hb hc; subst hc; exact absurd hb (rfree b)
      · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      rcases hi.conserv x hx with h | ⟨b, hb⟩
      · exact Or.inl h
      · have e : b ≠ a := by intro e; subst e; rw [hn] at hb; cases hb
        exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      by_cases ev : v = w
      · subst ev; simp at hv; subst hv; simp
      · simp [ev] at hv
        have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
        have e : b ≠ a := by intro e; subst e; rw [h2] at hr; cases hr
        simp [e]; exact ⟨h1, h2, h3, h4⟩
  | resume w a t hr ht =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h2] at hr; cases hr
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | preempt a hr hk =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h3] at hk; cases hk
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | parkKeep a hr hk =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h3] at hk; cases hk
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | detach a t hr hk ht =>
    have notLoan : ∀ v, s.loan v ≠ some a := by
      intro v hv; have := (hi.loanHeld v a hv).2.2.1; rw [hk] at this; cases this
    have tAlloc : s.alloc t = true := by
      rcases hi.tcSrc a t ht with h | ⟨v, _, hv⟩
      · exact h
      · exact absurd hv (notLoan v)
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact tAlloc
      · simp [ex] at hx; exact hi.poolAlloc x hx
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.tcSrc b x hb
    · intro b x hx hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb
        by_cases ex : x = t
        · subst ex; exact e (hi.uniq b a x hb ht)
        · simp [ex] at hx; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a
      · subst eb; simp at hb
      · by_cases ec : c = a
        · subst ec; simp at hc
        · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact Or.inl (by simp)
      · rcases hi.conserv x hx with h | ⟨b, hb⟩
        · exact Or.inl (by simp [ex, h])
        · have e : b ≠ a := by
            intro e; subst e; rw [ht] at hb; cases hb; exact ex rfl
          exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; exact notLoan v hv
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | wake a hw =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [h2] at hw; cases hw
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | kill a hd =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e
        simp at hb
        by_cases hw : s.st b = .waiting
        · simp [hw] at hb
        · simp [hw] at hb; exact absurd hb hd
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      by_cases e : b = a
      · subst e; simp [h2, h1, h4]
      · simp [e]; exact ⟨h1, h2, h3, h4⟩
  | reapPool w a t hr ho ht hne =>
    have notLoan : ∀ v, s.loan v ≠ some a := by
      intro v hv
      have ⟨h1, _, _, h4⟩ := hi.loanHeld v a hv
      rw [ht] at h1; cases h1; rw [ho] at h4; subst h4; exact hne rfl
    have tAlloc : s.alloc t = true := by
      rcases hi.tcSrc a t ht with h | ⟨v, _, hv⟩
      · exact h
      · exact absurd hv (notLoan v)
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact tAlloc
      · simp [ex] at hx; exact hi.poolAlloc x hx
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.tcSrc b x hb
    · intro b x hx hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb
        by_cases ex : x = t
        · subst ex; exact e (hi.uniq b a x hb ht)
        · simp [ex] at hx; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a
      · subst eb; simp at hb
      · by_cases ec : c = a
        · subst ec; simp at hc
        · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      by_cases ex : x = t
      · subst ex; exact Or.inl (by simp)
      · rcases hi.conserv x hx with h | ⟨b, hb⟩
        · exact Or.inl (by simp [ex, h])
        · have e : b ≠ a := by
            intro e; subst e; rw [ht] at hb; cases hb; exact ex rfl
          exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; exact notLoan v hv
      simp [e]; exact ⟨h1, h2, h3, h4⟩
  | reapReserve w a hr ho ht =>
    have own : s.loan w = some a := by
      rcases hi.tcSrc a _ ht with h | ⟨v, hv, hlv⟩
      · rw [hi.rsvNotAlloc] at h; cases h
      · have := hi.rsvInj _ _ hv; subst this; exact hlv
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro b x hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb
        rcases hi.tcSrc b x hb with h | ⟨v, hv, hlv⟩
        · exact Or.inl h
        · have ev : v ≠ w := by intro ev; subst ev; rw [own] at hlv; cases hlv; exact e rfl
          exact Or.inr ⟨v, hv, by simp [ev, hlv]⟩
    · intro b x hx hb
      by_cases e : b = a
      · subst e; simp at hb
      · simp [e] at hb; exact hi.poolFree b x hx hb
    · intro b c x hb hc
      by_cases eb : b = a
      · subst eb; simp at hb
      · by_cases ec : c = a
        · subst ec; simp at hc
        · simp [eb, ec] at hb hc; exact hi.uniq b c x hb hc
    · intro x hx
      rcases hi.conserv x hx with h | ⟨b, hb⟩
      · exact Or.inl h
      · have e : b ≠ a := by
          intro e; subst e; rw [ht] at hb; cases hb; rw [hi.rsvNotAlloc] at hx; cases hx
        exact Or.inr ⟨b, by simp [e, hb]⟩
    · intro b hb
      by_cases e : b = a
      · subst e; simp
      · simp [e] at hb ⊢; exact hi.deadBare b hb
    · intro v b hv
      by_cases ev : v = w
      · subst ev; simp at hv
      · simp [ev] at hv
        have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
        have e : b ≠ a := by
          intro e; subst e; rw [ht] at h1
          exact ev (hi.rsvInj _ _ (Option.some.inj h1).symm)
        simp [e]; exact ⟨h1, h2, h3, h4⟩
  | reapBare a hr ht =>
    refine ⟨hi.rsvInj, hi.rsvNotAlloc, hi.poolAlloc, hi.tcSrc, hi.poolFree, hi.uniq,
      hi.conserv, ?_, ?_⟩
    · intro b hb
      by_cases e : b = a
      · subst e; exact ht
      · simp [e] at hb; exact hi.deadBare b hb
    · intro v b hv
      have ⟨h1, h2, h3, h4⟩ := hi.loanHeld v b hv
      have e : b ≠ a := by intro e; subst e; rw [ht] at h1; cases h1
      simp [e]; exact ⟨h1, h2, h3, h4⟩

theorem reachable_inv {s : State} (hs : Reachable s) : Inv s := by
  induction hs with
  | init s h => exact init_inv h
  | step s t _ st ih => exact step_inv ih st


/-- At most one actor publishes a given TC at `act+32`. -/
theorem tc_single_owner {s : State} (hs : Reachable s) {a b t : Nat}
    (ha : s.tc a = some t) (hb : s.tc b = some t) : a = b :=
  (reachable_inv hs).uniq a b t ha hb

/-- A pooled TC is attached to no actor. -/
theorem tc_pool_disjoint {s : State} (hs : Reachable s) {a t : Nat} (hp : s.pool t = true) :
    s.tc a ≠ some t :=
  (reachable_inv hs).poolFree a t hp

/-- Conservation: every TC carved from the pool chunks is pooled or owned by exactly one actor. -/
theorem tc_conservation {s : State} (hs : Reachable s) {t : Nat} (ht : s.alloc t = true) :
    (s.pool t = true ∧ ∀ a, s.tc a ≠ some t) ∨
    (s.pool t = false ∧ ∃ a, s.tc a = some t ∧ ∀ b, s.tc b = some t → b = a) := by
  have hi := reachable_inv hs
  cases hp : s.pool t with
  | true => exact Or.inl ⟨rfl, fun a => hi.poolFree a t hp⟩
  | false =>
    rcases hi.conserv t ht with h | ⟨a, ha⟩
    · rw [hp] at h; cases h
    · exact Or.inr ⟨rfl, a, ha, fun b hb => hi.uniq b a t hb ha⟩

/-- Reaped actors publish no TC, so a recycled slot never inherits one. -/
theorem dead_holds_no_tc {s : State} (hs : Reachable s) {a : Nat} (hd : s.st a = .dead) :
    s.tc a = none :=
  (reachable_inv hs).deadBare a hd

/-- The worker reserve TC is never in the pool and is held only by a killed, running actor
    on its own worker. -/
theorem reserve_only_for_teardown {s : State} (hs : Reachable s) {a w : Nat}
    (ha : s.tc a = some (s.rsv w)) :
    s.pool (s.rsv w) = false ∧ s.loan w = some a ∧ s.killed a = true ∧
    s.st a = .running ∧ s.runOn a = w := by
  have hi := reachable_inv hs
  have own : s.loan w = some a := by
    rcases hi.tcSrc a _ ha with h | ⟨v, hv, hlv⟩
    · rw [hi.rsvNotAlloc] at h; cases h
    · have := hi.rsvInj _ _ hv; subst this; exact hlv
  have ⟨_, h2, h3, h4⟩ := hi.loanHeld w a own
  refine ⟨?_, own, h3, h2, h4⟩
  cases hp : s.pool (s.rsv w) with
  | false => rfl
  | true => have := hi.poolAlloc _ hp; rw [hi.rsvNotAlloc] at this; cases this

/-- Yield kind 6 returns the TC iff `act+32` goes `Some t -> None` on a live actor: such a step
    pools exactly `t`, and a TC enters the pool only when its owner unlinked it. -/
theorem detach_returns_tc {s s' : State} (hs : Reachable s) (hst : Step s s') {a t : Nat}
    (h0 : s.tc a = some t) (h1 : s'.tc a = none) (live : s'.st a ≠ .dead) :
    s.pool t = false ∧ s'.pool t = true ∧ s'.st a = .waiting := by
  have hi := reachable_inv hs
  have hp0 : s.pool t = false := by
    cases hp : s.pool t with
    | false => rfl
    | true => exact absurd h0 (hi.poolFree a t hp)
  refine ⟨hp0, ?_⟩
  cases hst with
  | spawn b _ => simp [h0] at h1
  | attachPool w b u _ hn _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | attachFresh w b u _ hn _ _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | attachReserve w b _ hn _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | resume w b u _ _ => simp [h0] at h1
  | preempt b _ _ => simp [h0] at h1
  | parkKeep b _ _ => simp [h0] at h1
  | detach b u _ _ hu =>
    by_cases e : a = b
    · subst e; rw [h0] at hu; cases hu; simp
    · simp [e, h0] at h1
  | wake b _ => simp [h0] at h1
  | kill b _ => simp [h0] at h1
  | reapPool w b u _ _ _ _ =>
    by_cases e : a = b
    · subst e; simp at live
    · simp [e, h0] at h1
  | reapReserve w b _ _ _ =>
    by_cases e : a = b
    · subst e; simp at live
    · simp [e, h0] at h1
  | reapBare b _ hu =>
    by_cases e : a = b
    · subst e; rw [h0] at hu; cases hu
    · simp [h0] at h1

/-- The pool gains a TC only from its unique owner releasing `act+32` (detach or reap). -/
theorem pool_gain_from_owner {s s' : State} (hst : Step s s') {t : Nat}
    (h0 : s.pool t = false) (h1 : s'.pool t = true) :
    ∃ a, s.tc a = some t ∧ s'.tc a = none := by
  cases hst with
  | attachPool w b u _ _ _ =>
    by_cases e : t = u
    · subst e; simp at h1
    · simp [e, h0] at h1
  | detach b u _ _ hu =>
    by_cases e : t = u
    · subst e; exact ⟨b, hu, by simp⟩
    · simp [e, h0] at h1
  | reapPool w b u _ _ hu _ =>
    by_cases e : t = u
    · subst e; exact ⟨b, hu, by simp⟩
    · simp [e, h0] at h1
  | _ => simp_all

/-- Re-attachment claims a pooled TC (removing it from the pool), a never-used chunk TC, or the
    worker reserve, which is loaned only to an actor marked for forced teardown. -/
theorem attach_source {s s' : State} (hs : Reachable s) (hst : Step s s') {a t : Nat}
    (h0 : s.tc a = none) (h1 : s'.tc a = some t) :
    (s.pool t = true ∧ s'.pool t = false) ∨ s.alloc t = false ∨
    (∃ w, t = s.rsv w ∧ s.loan w = none ∧ s'.loan w = some a ∧ s'.killed a = true) := by
  have _hi := reachable_inv hs
  cases hst with
  | attachPool w b u _ _ hp =>
    by_cases e : a = b
    · subst e; simp at h1; subst h1; exact Or.inl ⟨hp, by simp⟩
    · simp [e, h0] at h1
  | attachFresh w b u _ _ ha _ =>
    by_cases e : a = b
    · subst e; simp at h1; subst h1; exact Or.inr (Or.inl ha)
    · simp [e, h0] at h1
  | attachReserve w b _ _ hl =>
    by_cases e : a = b
    · subst e; simp at h1; subst h1; exact Or.inr (Or.inr ⟨w, rfl, hl, by simp, by simp⟩)
    · simp [e, h0] at h1
  | detach b u _ _ _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | reapPool w b u _ _ _ _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | reapReserve w b _ _ _ =>
    by_cases e : a = b
    · subst e; simp at h1
    · simp [e, h0] at h1
  | _ => simp_all

/-- Reaping the reserve holder unlinks the reserve without pooling it, so it is free for the
    worker's next reattach failure. -/
theorem reserve_returned_on_reap {s s' : State} (hs : Reachable s) {w a : Nat}
    (hr : s.st a = .running) (ho : s.runOn a = w) (ht : s.tc a = some (s.rsv w))
    (hst : s' = { s with st := upd s.st a .dead, tc := upd s.tc a none,
                         loan := upd s.loan w none }) :
    Step s s' ∧ s'.loan w = none ∧ s'.pool (s.rsv w) = false ∧ ∀ b, s'.tc b ≠ some (s.rsv w) := by
  have hi := reachable_inv hs
  subst hst
  refine ⟨Step.reapReserve s w a hr ho ht, by simp, ?_, ?_⟩
  · exact (reserve_only_for_teardown hs ht).1
  · intro b hb
    by_cases e : b = a
    · subst e; simp at hb
    · simp [e] at hb; exact e (hi.uniq b a _ hb ht)

/-- Non-vacuity: two actors on one worker, where actor 1 detaches, re-attaches the pooled TC,
    detaches again, then hits reattach OOM, tears down on the reserve and is reaped. -/
def s0 : State :=
  { st := fun _ => .dead, tc := fun _ => none, killed := fun _ => false, runOn := fun _ => 0,
    pool := fun _ => false, alloc := fun _ => false, rsv := fun w => 1000 + w,
    loan := fun _ => none }

theorem s0_init : Init s0 := by
  refine ⟨?_, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
  intro v w h; simp [s0] at h; exact h

theorem detach_oom_teardown_reachable :
    ∃ s, Reachable s ∧ s.st 1 = .dead ∧ s.pool 7 = true ∧ s.loan 0 = none ∧
      s.tc 1 = none ∧ s.killed 1 = true := by
  let s1 : State := { s0 with st := upd s0.st 1 .ready, killed := upd s0.killed 1 false }
  let s2 : State := { s1 with st := upd s1.st 1 .running, tc := upd s1.tc 1 (some 7),
                              alloc := upd s1.alloc 7 true, runOn := upd s1.runOn 1 0 }
  let s3 : State := { s2 with st := upd s2.st 1 .waiting, tc := upd s2.tc 1 none,
                              pool := upd s2.pool 7 true }
  let s4 : State := { s3 with st := upd s3.st 1 .ready }
  let s5 : State := { s4 with st := upd s4.st 1 .running, tc := upd s4.tc 1 (some (s4.rsv 0)),
                              killed := upd s4.killed 1 true, loan := upd s4.loan 0 (some 1),
                              runOn := upd s4.runOn 1 0 }
  let s6 : State := { s5 with st := upd s5.st 1 .dead, tc := upd s5.tc 1 none,
                              loan := upd s5.loan 0 none }
  have r0 : Reachable s0 := Reachable.init _ s0_init
  have r1 : Reachable s1 := Reachable.step _ _ r0 (Step.spawn s0 1 rfl)
  have r2 : Reachable s2 :=
    Reachable.step _ _ r1 (Step.attachFresh s1 0 1 7 (by simp [s1]) rfl rfl
      (by intro v; simp [s1, s0]; omega))
  have r3 : Reachable s3 :=
    Reachable.step _ _ r2 (Step.detach s2 1 7 (by simp [s2]) (by simp [s2, s1]) (by simp [s2]))
  have r4 : Reachable s4 := Reachable.step _ _ r3 (Step.wake s3 1 (by simp [s3]))
  have r5 : Reachable s5 :=
    Reachable.step _ _ r4 (Step.attachReserve s4 0 1 (by simp [s4]) (by simp [s4, s3]) rfl)
  have r6 : Reachable s6 :=
    Reachable.step _ _ r5 (Step.reapReserve s5 0 1 (by simp [s5]) (by simp [s5]) (by simp [s5]))
  exact ⟨s6, r6, by simp [s6], by simp [s6, s5, s4, s3], by simp [s6], by simp [s6],
    by simp [s6, s5]⟩

end TC

namespace Wake

/-- Receiver phases around a park: `stored` has published `ST_WAITING` (and executed the StoreLoad
    fence) but not yet re-read the mailbox and kill flag; `asleep` committed the park. -/
inductive Phase where
  | run | stored | asleep | ready
  deriving DecidableEq, Repr

structure State where
  phase : Phase
  mbox : Nat
  kill : Bool
  /-- Producers (`deliver_msg`, `force_exit`) that published their message or kill flag but have
      not yet loaded the receiver state. -/
  pending : Nat
  /-- The single-use wake token of the current park epoch (`act+216`-style `xchg`). -/
  tok : Bool
  /-- Ghost: wakes granted in the current park epoch. -/
  wakes : Nat

/-- The phases in which the receiver is observably `ST_WAITING`. -/
def waiting (p : Phase) : Bool := p == .stored || p == .asleep

inductive Step : State → State → Prop where
  | deliver (s : State) :
      Step s { s with mbox := s.mbox + 1, pending := s.pending + 1 }
  | forceExit (s : State) :
      Step s { s with kill := true, pending := s.pending + 1 }
  /-- A producer's post-fence load of the receiver state; it wakes a waiting receiver by
      consuming the token, and is a no-op otherwise. -/
  | check (s : State) (h : 0 < s.pending) :
      Step s (if waiting s.phase && s.tok then
                { s with pending := s.pending - 1, phase := .ready, tok := false,
                         wakes := s.wakes + 1 }
              else { s with pending := s.pending - 1 })
  /-- Store `ST_WAITING`, then fence: a new park epoch with a fresh token. -/
  | publish (s : State) (h : s.phase = .run) :
      Step s { s with phase := .stored, tok := true, wakes := 0 }
  /-- Post-fence recheck: pending mail or a kill cancels the park through the same token. -/
  | recheck (s : State) (h : s.phase = .stored) :
      Step s (if decide (0 < s.mbox) || s.kill then
                (if s.tok then { s with phase := .ready, tok := false, wakes := s.wakes + 1 }
                 else s)
              else { s with phase := .asleep })
  | resume (s : State) (h : s.phase = .ready) :
      Step s { s with phase := .run }
  | consume (s : State) (h : s.phase = .run) (hm : 0 < s.mbox) :
      Step s { s with mbox := s.mbox - 1 }

structure Inv (s : State) : Prop where
  waitTok : waiting s.phase = true → s.tok = true ∧ s.wakes = 0
  owed : s.phase = .asleep → (0 < s.mbox ∨ s.kill = true) → 0 < s.pending
  single : s.wakes ≤ 1
  tokWakes : s.tok = true → s.wakes = 0

def init : State := { phase := .run, mbox := 0, kill := false, pending := 0, tok := false, wakes := 0 }

inductive Reachable : State → Prop where
  | init : Reachable init
  | step (s t : State) (hs : Reachable s) (st : Step s t) : Reachable t

theorem step_inv {s t : State} (hi : Inv s) (st : Step s t) : Inv t := by
  cases st with
  | deliver =>
    refine ⟨hi.waitTok, ?_, hi.single, hi.tokWakes⟩
    intro _ _; simp
  | forceExit =>
    refine ⟨hi.waitTok, ?_, hi.single, hi.tokWakes⟩
    intro _ _; simp
  | check h =>
    by_cases c : (waiting s.phase && s.tok) = true
    · rw [ifT c]
      have ⟨_, hw⟩ := hi.waitTok (by simp at c; simp [c])
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro hw'; simp [waiting] at hw'
      · intro hp; cases hp
      · simp [hw]
      · intro ht; cases ht
    · rw [ifF c]
      refine ⟨hi.waitTok, ?_, hi.single, hi.tokWakes⟩
      intro hp hm
      simp only at hp hm
      have := (hi.waitTok (by simp [waiting, hp])).1
      simp [hp, waiting, this] at c
  | publish h =>
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro _; simp
    · intro hp; cases hp
    · simp
    · intro _; rfl
  | recheck h =>
    have ⟨ht, hw⟩ := hi.waitTok (by simp [waiting, h])
    by_cases c : (decide (0 < s.mbox) || s.kill) = true
    · rw [ifT c, ifT ht]
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro hw'; simp [waiting] at hw'
      · intro hp; cases hp
      · simp [hw]
      · intro ht'; cases ht'
    · rw [ifF c]
      refine ⟨?_, ?_, hi.single, hi.tokWakes⟩
      · intro _; exact ⟨ht, hw⟩
      · intro _ hm
        simp only at hm
        simp at c
        rcases hm with hm | hm
        · omega
        · rw [c.2] at hm; cases hm
  | resume h =>
    refine ⟨?_, ?_, hi.single, hi.tokWakes⟩
    · intro hw'; simp [waiting] at hw'
    · intro hp; cases hp
  | consume h hm =>
    refine ⟨?_, ?_, hi.single, hi.tokWakes⟩
    · intro hw'; simp [waiting, h] at hw'
    · intro hp; rw [h] at hp; cases hp

theorem reachable_inv {s : State} (hs : Reachable s) : Inv s := by
  induction hs with
  | init =>
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro h; simp [init, waiting] at h
    · intro h; simp [init] at h
    · simp [init]
    · intro h; simp [init] at h
  | step s t _ st ih => exact step_inv ih st

/-- No lost wakeup: a committed park with mail or a kill flag pending always has a producer
    that has not yet loaded the receiver state, and that load wakes the receiver. -/
theorem no_lost_wakeup {s : State} (hs : Reachable s) (hp : s.phase = .asleep)
    (work : 0 < s.mbox ∨ s.kill = true) :
    0 < s.pending ∧ ∃ t, Step s t ∧ t.phase = .ready := by
  have hi := reachable_inv hs
  have hpend := hi.owed hp work
  have ⟨ht, _⟩ := hi.waitTok (by simp [waiting, hp])
  refine ⟨hpend, _, Step.check s hpend, ?_⟩
  have c : (waiting s.phase && s.tok) = true := by simp [waiting, hp, ht]
  rw [ifT c]

/-- A producer that missed the receiver's pre-park check (its message arrived after the receiver
    last ran) observes `ST_WAITING` if the park committed, and wakes the receiver. -/
theorem missed_check_observes_waiting {s t : State} (hs : Reachable s) (hp : s.phase = .asleep)
    (hpend : 0 < s.pending) (hst : t = (if waiting s.phase && s.tok then
                { s with pending := s.pending - 1, phase := .ready, tok := false,
                         wakes := s.wakes + 1 }
              else { s with pending := s.pending - 1 })) :
    Step s t ∧ waiting s.phase = true ∧ t.phase = .ready ∧ t.tok = false := by
  have hi := reachable_inv hs
  have ⟨ht, _⟩ := hi.waitTok (by simp [waiting, hp])
  have c : (waiting s.phase && s.tok) = true := by simp [waiting, hp, ht]
  subst hst
  refine ⟨Step.check s hpend, by simp [waiting, hp], ?_⟩
  rw [ifT c]; exact ⟨rfl, rfl⟩

/-- The wake token is single use: at most one wake is granted per park epoch, and once it is
    consumed no further producer or recheck can grant another. -/
theorem single_use_token {s t : State} (hs : Reachable s) (hst : Step s t)
    (used : s.tok = false) (sameEpoch : s.phase ≠ .run) : t.wakes ≤ 1 ∧ t.wakes = s.wakes := by
  have hi := reachable_inv hs
  have keep : t.wakes = s.wakes := by
    cases hst with
    | check h => simp [used] <;> split <;> rfl
    | recheck h => simp [used] <;> split <;> rfl
    | publish h => exact absurd h sameEpoch
    | _ => rfl
  exact ⟨keep ▸ hi.single, keep⟩

theorem wakes_bounded {s : State} (hs : Reachable s) : s.wakes ≤ 1 := (reachable_inv hs).single

/-- Negative control: if the recheck may read mailbox/kill values loaded before the
    `ST_WAITING` store (StoreLoad reordering, no fence), a wakeup is lost. -/
structure NFState where
  phase : Phase
  mbox : Nat
  kill : Bool
  pending : Nat
  snap : Bool

inductive NFStep : NFState → NFState → Prop where
  | deliver (s : NFState) : NFStep s { s with mbox := s.mbox + 1, pending := s.pending + 1 }
  | check (s : NFState) (h : 0 < s.pending) :
      NFStep s (if s.phase = .stored ∨ s.phase = .asleep then
                  { s with pending := s.pending - 1, phase := .ready }
                else { s with pending := s.pending - 1 })
  /-- The hoisted load: snapshot mailbox/kill while still running. -/
  | earlyLoad (s : NFState) (h : s.phase = .run) :
      NFStep s { s with snap := decide (0 < s.mbox) || s.kill }
  | publish (s : NFState) (h : s.phase = .run) : NFStep s { s with phase := .stored }
  | recheckStale (s : NFState) (h : s.phase = .stored) :
      NFStep s (if s.snap then { s with phase := .ready } else { s with phase := .asleep })

inductive NFReachable : NFState → Prop where
  | init : NFReachable { phase := .run, mbox := 0, kill := false, pending := 0, snap := false }
  | step (s t : NFState) (hs : NFReachable s) (st : NFStep s t) : NFReachable t

theorem no_fence_loses_wakeup :
    ∃ s, NFReachable s ∧ s.phase = .asleep ∧ 0 < s.mbox ∧ s.pending = 0 ∧
      ∀ t, NFStep s t → t.phase = .asleep := by
  let a : NFState := { phase := .run, mbox := 0, kill := false, pending := 0, snap := false }
  let b : NFState := { a with snap := decide (0 < a.mbox) || a.kill }
  let c : NFState := { b with mbox := b.mbox + 1, pending := b.pending + 1 }
  let d : NFState := { c with pending := c.pending - 1 }
  let e : NFState := { d with phase := .stored }
  let f : NFState := { e with phase := .asleep }
  have ra : NFReachable a := NFReachable.init
  have rb : NFReachable b := NFReachable.step _ _ ra (NFStep.earlyLoad a rfl)
  have rc : NFReachable c := NFReachable.step _ _ rb (NFStep.deliver b)
  have rd : NFReachable d := by
    have := NFStep.check c (by simp [c, b, a])
    have hc : ¬ (c.phase = .stored ∨ c.phase = .asleep) := by simp [c, b, a]
    rw [ifF hc] at this
    exact NFReachable.step _ _ rc this
  have re : NFReachable e := NFReachable.step _ _ rd (NFStep.publish d rfl)
  have rf : NFReachable f := by
    have := NFStep.recheckStale e rfl
    have hs : e.snap = false := by simp [e, d, c, b, a]
    rw [hs] at this
    exact NFReachable.step _ _ re this
  refine ⟨f, rf, rfl, by simp [f, e, d, c, b, a], by simp [f, e, d, c, b, a], ?_⟩
  intro t ht
  cases ht with
  | deliver => rfl
  | check h => simp [f, e, d, c, b, a] at h
  | earlyLoad h => cases h
  | publish h => cases h
  | recheckStale h => cases h

end Wake

namespace Linear

/-- Ghost location of one affine `!T` buffer. -/
inductive Loc where
  | free
  | owned (a : Nat)
  | transit (a : Nat)
  | reclaimed
  deriving DecidableEq, Repr

structure State where
  alive : Nat → Bool
  /-- Buffers reachable from actor `a`'s isolated heap. -/
  heap : Nat → Nat → Bool
  /-- Buffers carried by undelivered wire nodes in actor `a`'s mailbox. -/
  mbox : Nat → Nat → Bool
  loc : Nat → Loc

def set2 (f : Nat → Nat → Bool) (a b : Nat) (v : Bool) : Nat → Nat → Bool :=
  upd f a (upd (f a) b v)

@[simp] theorem set2_apply (f : Nat → Nat → Bool) (a b x y : Nat) (v : Bool) :
    set2 f a b v x y = if x = a ∧ y = b then v else f x y := by
  unfold set2 upd
  by_cases hx : x = a <;> by_cases hy : y = b <;> simp [hx, hy]

def drop (l : Loc) (a : Nat) : Loc :=
  if l = .owned a ∨ l = .transit a then .reclaimed else l

inductive Step : State → State → Prop where
  | spawn (s : State) (a : Nat) (h : s.alive a = false) :
      Step s { s with alive := upd s.alive a true }
  | alloc (s : State) (a b : Nat) (h : s.alive a = true) (hf : s.loc b = .free) :
      Step s { s with heap := set2 s.heap a b true, loc := upd s.loc b (.owned a) }
  /-- `send` to a live pid: the buffer leaves the sender heap and rides the wire node. -/
  | sendLive (s : State) (a q b : Nat) (h : s.alive a = true) (hb : s.heap a b = true)
      (hq : s.alive q = true) :
      Step s { s with heap := set2 s.heap a b false, mbox := set2 s.mbox q b true,
                      loc := upd s.loc b (.transit q) }
  /-- `send` to a dead pid frees the encoded node at once. -/
  | sendDead (s : State) (a q b : Nat) (h : s.alive a = true) (hb : s.heap a b = true)
      (hq : s.alive q = false) :
      Step s { s with heap := set2 s.heap a b false, loc := upd s.loc b .reclaimed }
  | recv (s : State) (q b : Nat) (h : s.alive q = true) (hb : s.mbox q b = true) :
      Step s { s with mbox := set2 s.mbox q b false, heap := set2 s.heap q b true,
                      loc := upd s.loc b (.owned q) }
  | free (s : State) (a b : Nat) (h : s.alive a = true) (hb : s.heap a b = true) :
      Step s { s with heap := set2 s.heap a b false, loc := upd s.loc b .reclaimed }
  /-- Crash or exit: `rt_acr_reap_actor` frees the private heap and drains unread mail. -/
  | crash (s : State) (a : Nat) (h : s.alive a = true) :
      Step s { s with alive := upd s.alive a false, heap := upd s.heap a (fun _ => false),
                      mbox := upd s.mbox a (fun _ => false), loc := fun b => drop (s.loc b) a }

structure Inv (s : State) : Prop where
  heapEq : ∀ a b, s.heap a b = decide (s.loc b = .owned a)
  mboxEq : ∀ a b, s.mbox a b = decide (s.loc b = .transit a)
  liveOwner : ∀ a b, (s.loc b = .owned a ∨ s.loc b = .transit a) → s.alive a = true

theorem Inv.heapLoc {s : State} (hi : Inv s) (a b : Nat) :
    s.heap a b = true ↔ s.loc b = .owned a := by
  rw [hi.heapEq]; simp

theorem Inv.mboxLoc {s : State} (hi : Inv s) (a b : Nat) :
    s.mbox a b = true ↔ s.loc b = .transit a := by
  rw [hi.mboxEq]; simp

def init : State :=
  { alive := fun _ => false, heap := fun _ _ => false, mbox := fun _ _ => false,
    loc := fun _ => .free }

inductive Reachable : State → Prop where
  | init : Reachable init
  | step (s t : State) (hs : Reachable s) (st : Step s t) : Reachable t

theorem step_inv {s t : State} (hi : Inv s) (st : Step s t) : Inv t := by
  have hH := hi.heapEq
  have hM := hi.mboxEq
  cases st with
  | spawn a h =>
    refine ⟨hi.heapEq, hi.mboxEq, ?_⟩
    intro x b hx
    by_cases e : x = a
    · subst e; simp
    · simp [e]; exact hi.liveOwner x b hx
  | alloc a b h hf =>
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ey : y = b <;> by_cases ex : x = a <;> simp [ey, ex, hH, hf, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y
      by_cases ey : y = b <;> simp [ey, hM, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y hx
      by_cases ey : y = b
      · subst ey; simp at hx; rw [← hx]; exact h
      · simp [ey] at hx; exact hi.liveOwner x y hx
  | sendLive a q b h hb hq =>
    have hl : s.loc b = .owned a := (hi.heapLoc a b).1 hb
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ey : y = b <;> simp [ey, hH, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y
      by_cases ey : y = b <;> by_cases ex : x = q <;> simp [ey, ex, hM, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y hx
      by_cases ey : y = b
      · subst ey; simp at hx; rw [← hx]; exact hq
      · simp [ey] at hx; exact hi.liveOwner x y hx
  | sendDead a q b h hb hq =>
    have hl : s.loc b = .owned a := (hi.heapLoc a b).1 hb
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ey : y = b <;> simp [ey, hH, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y
      by_cases ey : y = b <;> simp [ey, hM, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y hx
      by_cases ey : y = b
      · subst ey; simp at hx
      · simp [ey] at hx; exact hi.liveOwner x y hx
  | recv q b h hb =>
    have hl : s.loc b = .transit q := (hi.mboxLoc q b).1 hb
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ey : y = b <;> by_cases ex : x = q <;> simp [ey, ex, hH, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y
      by_cases ey : y = b <;> simp [ey, hM, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y hx
      by_cases ey : y = b
      · subst ey; simp at hx; rw [← hx]; exact h
      · simp [ey] at hx; exact hi.liveOwner x y hx
  | free a b h hb =>
    have hl : s.loc b = .owned a := (hi.heapLoc a b).1 hb
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ey : y = b <;> simp [ey, hH, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y
      by_cases ey : y = b <;> simp [ey, hM, upd] <;> (try subst ey) <;> (first | omega | (simp_all; done) | (simp_all <;> omega))
    · intro x y hx
      by_cases ey : y = b
      · subst ey; simp at hx
      · simp [ey] at hx; exact hi.liveOwner x y hx
  | crash a h =>
    refine ⟨?_, ?_, ?_⟩
    · intro x y
      by_cases ex : x = a
      · subst ex
        simp only [upd_same]
        show false = decide (drop (s.loc y) x = .owned x)
        unfold drop
        by_cases d : s.loc y = .owned x ∨ s.loc y = .transit x
        · simp [d]
        · simp [d]; intro hc; exact d (Or.inl hc)
      · simp only [upd_other _ _ ex]
        rw [hH]
        unfold drop
        by_cases d : s.loc y = .owned a ∨ s.loc y = .transit a
        · rcases d with d | d <;> simp [d, Ne.symm ex]
        · simp [d]
    · intro x y
      by_cases ex : x = a
      · subst ex
        simp only [upd_same]
        show false = decide (drop (s.loc y) x = .transit x)
        unfold drop
        by_cases d : s.loc y = .owned x ∨ s.loc y = .transit x
        · simp [d]
        · simp [d]; intro hc; exact d (Or.inr hc)
      · simp only [upd_other _ _ ex]
        rw [hM]
        unfold drop
        by_cases d : s.loc y = .owned a ∨ s.loc y = .transit a
        · rcases d with d | d <;> simp [d, Ne.symm ex]
        · simp [d]
    · intro x y hx
      unfold drop at hx
      by_cases d : s.loc y = .owned a ∨ s.loc y = .transit a
      · simp [d] at hx
      · simp [d] at hx
        have hxa : x ≠ a := by
          intro e; subst e; exact d hx
        simp [hxa]; exact hi.liveOwner x y hx

theorem reachable_inv {s : State} (hs : Reachable s) : Inv s := by
  induction hs with
  | init => exact ⟨fun _ _ => by simp [init], fun _ _ => by simp [init], fun _ _ h => by simp [init] at h⟩
  | step s t _ st ih => exact step_inv ih st

/-- A buffer never has two simultaneous owners, and is never both owned and in transit. -/
theorem single_owner {s : State} (hs : Reachable s) {a a' q b : Nat} :
    (s.heap a b = true → s.heap a' b = true → a = a') ∧
    (s.heap a b = true → s.mbox q b = false) := by
  have hi := reachable_inv hs
  refine ⟨fun h1 h2 => ?_, fun h1 => ?_⟩
  · have e1 := (hi.heapLoc a b).1 h1
    have e2 := (hi.heapLoc a' b).1 h2
    rw [e1] at e2; cases e2; rfl
  · cases hm : s.mbox q b with
    | false => rfl
    | true =>
      have e1 := (hi.heapLoc a b).1 h1
      have e2 := (hi.mboxLoc q b).1 hm
      rw [e1] at e2; cases e2

/-- No leak: a dead actor (a dead PID or a crashed receiver) owns no buffer and has none in
    flight, so every buffer it held or was sent has been reclaimed. -/
theorem dead_owns_nothing {s : State} (hs : Reachable s) {a b : Nat} (hd : s.alive a = false) :
    s.loc b ≠ .owned a ∧ s.loc b ≠ .transit a ∧ s.heap a b = false ∧ s.mbox a b = false := by
  have hi := reachable_inv hs
  have h1 : s.loc b ≠ .owned a := fun h => by rw [hi.liveOwner a b (Or.inl h)] at hd; cases hd
  have h2 : s.loc b ≠ .transit a := fun h => by rw [hi.liveOwner a b (Or.inr h)] at hd; cases hd
  refine ⟨h1, h2, ?_, ?_⟩
  · cases hh : s.heap a b with
    | false => rfl
    | true => exact absurd ((hi.heapLoc a b).1 hh) h1
  · cases hh : s.mbox a b with
    | false => rfl
    | true => exact absurd ((hi.mboxLoc a b).1 hh) h2

/-- Sending to a dead PID reclaims the buffer instead of stranding it. -/
theorem dead_pid_send_reclaims {s : State} (hs : Reachable s) {a q b : Nat}
    (h : s.alive a = true) (hb : s.heap a b = true) (hq : s.alive q = false) :
    ∃ t, Step s t ∧ t.loc b = .reclaimed ∧ ∀ x, t.heap x b = false ∧ t.mbox x b = false := by
  have hi := reachable_inv hs
  refine ⟨_, Step.sendDead s a q b h hb hq, by simp, fun x => ⟨?_, ?_⟩⟩
  · show set2 s.heap a b false x b = false
    rw [set2_apply]
    by_cases ex : x = a
    · simp [ex]
    · simp [ex, hi.heapEq, (hi.heapLoc a b).1 hb]; intro he; exact ex he.symm
  · show s.mbox x b = false
    cases hm : s.mbox x b with
    | false => rfl
    | true => have := (hi.mboxLoc x b).1 hm; rw [(hi.heapLoc a b).1 hb] at this; cases this

/-- Receiver crash: every buffer it owned or had queued is reclaimed by the reap. -/
theorem crash_reclaims {s t : State} (hs : Reachable s) {a b : Nat} (h : s.alive a = true)
    (hst : t = { s with alive := upd s.alive a false, heap := upd s.heap a (fun _ => false),
                        mbox := upd s.mbox a (fun _ => false), loc := fun b => drop (s.loc b) a })
    (held : s.heap a b = true ∨ s.mbox a b = true) :
    Step s t ∧ t.loc b = .reclaimed := by
  have hi := reachable_inv hs
  subst hst
  refine ⟨Step.crash s a h, ?_⟩
  show drop (s.loc b) a = .reclaimed
  unfold drop
  rcases held with hh | hh
  · simp [(hi.heapLoc a b).1 hh]
  · simp [(hi.mboxLoc a b).1 hh]

/-- Reclamation is final: no step revives a reclaimed buffer (no double free or use after free). -/
theorem reclaimed_final {s t : State} (hs : Reachable s) (hst : Step s t) {b : Nat}
    (hr : s.loc b = .reclaimed) : t.loc b = .reclaimed := by
  have hi := reachable_inv hs
  cases hst with
  | spawn _ _ => exact hr
  | alloc a c _ hf =>
    by_cases e : b = c
    · subst e; rw [hr] at hf; cases hf
    · simp [e, hr]
  | sendLive a q c _ hc _ =>
    by_cases e : b = c
    · subst e; rw [(hi.heapLoc a b).1 hc] at hr; cases hr
    · simp [e, hr]
  | sendDead a q c _ _ _ =>
    by_cases e : b = c
    · subst e; simp
    · simp [e, hr]
  | recv q c _ hc =>
    by_cases e : b = c
    · subst e; rw [(hi.mboxLoc q b).1 hc] at hr; cases hr
    · simp [e, hr]
  | free a c _ _ =>
    by_cases e : b = c
    · subst e; simp
    · simp [e, hr]
  | crash a _ => show drop (s.loc b) a = .reclaimed; simp [drop, hr]

/-- Non-vacuity: a buffer travels sender -> mailbox -> receiver, a second one is sent to a dead
    PID, and a third is queued when its receiver crashes; all ownership stays single. -/
theorem linear_transfer_reachable :
    ∃ s, Reachable s ∧ s.loc 10 = .owned 2 ∧ s.loc 11 = .reclaimed ∧ s.loc 12 = .reclaimed := by
  let s1 : State := { init with alive := upd init.alive 1 true }
  let s2 : State := { s1 with alive := upd s1.alive 2 true }
  let s3 : State := { s2 with alive := upd s2.alive 3 true }
  let a10 : State := { s3 with heap := set2 s3.heap 1 10 true, loc := upd s3.loc 10 (.owned 1) }
  let a11 : State := { a10 with heap := set2 a10.heap 1 11 true, loc := upd a10.loc 11 (.owned 1) }
  let a12 : State := { a11 with heap := set2 a11.heap 1 12 true, loc := upd a11.loc 12 (.owned 1) }
  let m10 : State := { a12 with heap := set2 a12.heap 1 10 false, mbox := set2 a12.mbox 2 10 true,
                                loc := upd a12.loc 10 (.transit 2) }
  let r10 : State := { m10 with mbox := set2 m10.mbox 2 10 false, heap := set2 m10.heap 2 10 true,
                                loc := upd m10.loc 10 (.owned 2) }
  let m12 : State := { r10 with heap := set2 r10.heap 1 12 false, mbox := set2 r10.mbox 3 12 true,
                                loc := upd r10.loc 12 (.transit 3) }
  let c3 : State := { m12 with alive := upd m12.alive 3 false, heap := upd m12.heap 3 (fun _ => false),
                               mbox := upd m12.mbox 3 (fun _ => false),
                               loc := fun b => drop (m12.loc b) 3 }
  let d11 : State := { c3 with heap := set2 c3.heap 1 11 false, loc := upd c3.loc 11 .reclaimed }
  have r1 : Reachable s1 := Reachable.step _ _ Reachable.init (Step.spawn init 1 rfl)
  have r2 : Reachable s2 := Reachable.step _ _ r1 (Step.spawn s1 2 rfl)
  have r3 : Reachable s3 := Reachable.step _ _ r2 (Step.spawn s2 3 rfl)
  have q1 : Reachable a10 := Reachable.step _ _ r3 (Step.alloc s3 1 10 (by simp [s3, s2, s1]) rfl)
  have q2 : Reachable a11 :=
    Reachable.step _ _ q1 (Step.alloc a10 1 11 (by simp [a10, s3, s2, s1]) (by simp [a10]; rfl))
  have q3 : Reachable a12 :=
    Reachable.step _ _ q2 (Step.alloc a11 1 12 (by simp [a11, a10, s3, s2, s1])
      (by simp [a11, a10]; rfl))
  have q4 : Reachable m10 :=
    Reachable.step _ _ q3 (Step.sendLive a12 1 2 10 (by simp [a12, a11, a10, s3, s2, s1])
      (by simp [a12, a11, a10]) (by simp [a12, a11, a10, s3, s2, s1]))
  have q5 : Reachable r10 :=
    Reachable.step _ _ q4 (Step.recv m10 2 10 (by simp [m10, a12, a11, a10, s3, s2, s1])
      (by simp [m10]))
  have q6 : Reachable m12 :=
    Reachable.step _ _ q5 (Step.sendLive r10 1 3 12 (by simp [r10, m10, a12, a11, a10, s3, s2, s1])
      (by simp [r10, m10, a12]) (by simp [r10, m10, a12, a11, a10, s3, s2, s1]))
  have q7 : Reachable c3 :=
    Reachable.step _ _ q6 (Step.crash m12 3 (by simp [m12, r10, m10, a12, a11, a10, s3, s2, s1]))
  have q8 : Reachable d11 :=
    Reachable.step _ _ q7 (Step.sendDead c3 1 3 11 (by simp [c3, m12, r10, m10, a12, a11, a10, s3, s2, s1])
      (by simp [c3, m12, r10, m10, a12, a11]) (by simp [c3]))
  exact ⟨d11, q8, by simp [d11, c3, drop, m12, r10], by simp [d11],
    by simp [d11, c3, drop, m12]⟩

end Linear
end SlabDetachment
