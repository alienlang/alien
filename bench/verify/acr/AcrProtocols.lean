import Std.Tactic

/-! ACR protocol models under sequential consistency. See `bench/verify/acr/README.md`
for source locations, the modeled interleavings, and refinement limits. -/

namespace AcrProtocols

namespace Handle

/-- `token` names one ownership instance; `number` is the reusable Linux fd number. -/
structure Fd where
  token : Nat
  number : Nat
  deriving DecidableEq, Repr

/-- The 40-bit generation mask (`src/xa_acr_reactor_net.aln`, 20-bit slot index + 40-bit generation). -/
def MAX_GEN : Nat := 1099511627775
/-- `rt_acr_tcp_fd_get` refuses at `refs >= 2^28 - 2` (`src/xa_acr_reactor_net.aln`). -/
def MAX_REFS : Nat := 268435454
/-- The 28-bit packed count field limit (reserving 1 ref for closer). -/
def MAX_REFS_WITH_CLOSER : Nat := 268435455

/-- `(g + 1) & MAX`, with 0 remapped to 1 (`reactor.aln:3377-3378`). -/
def nextGen (g : Nat) : Nat := if g < MAX_GEN then g + 1 else 1

/-- Slot `+0` (`gen`) and the packed `+8` word (`fd`, `closing`, `refs`), plus ghost
    bookkeeping: who holds each reference and which ownership tokens were closed. -/
structure Slot where
  gen : Nat := 0
  fd : Option Fd := none
  closing : Bool := false
  refs : Nat := 0
  /-- Ghost: the generation each validated borrower checked (`g2 == want_gen`). -/
  active : List Nat := []
  /-- Ghost: the `want_gen` of each getter between its CAS and its `+0` re-check. -/
  bumped : List Nat := []
  /-- Ghost: getters whose re-check failed and that still owe `rt_acr_tcp_fd_put(g2)`. -/
  rollbacks : Nat := 0
  /-- Ghost: 1 while the closer holds the reference taken by `rt_acr_tcp_fd_take`. -/
  closer : Nat := 0
  closedFds : List Nat := []

/-- One `rt_acr_tcp_fd_put`: the last reference of a CLOSING slot clears `+8` and closes. -/
def drop (s : Slot) : Slot :=
  if s.closing && s.refs == 1 then
    { s with refs := 0, closing := false, fd := none,
             closedFds := (s.fd.map Fd.token).toList ++ s.closedFds }
  else { s with refs := s.refs - 1 }

inductive Step : Slot → Slot → Prop where
  /-- `rt_acr_tcp_fd_publish` under the stripe lock: only an empty `+8` word is reused. -/
  | publish (s : Slot) (f : Fd) (free : s.fd = none) (fresh : f.token ∉ s.closedFds) :
      Step s { s with gen := nextGen s.gen, fd := some f }
  /-- Step 1 of `rt_acr_tcp_fd_get` (`reactor.aln:3435-3443`). The `+0` check happened at
      some earlier instant, so `want` is arbitrary here: the CAS compares only the `+8`
      word, which an intervening close and republish (`gen = g2`) can restore exactly. -/
  | casBump (s : Slot) (want : Nat) (f : Fd) (live : s.fd = some f)
      (open_ : s.closing = false) (room : s.refs < MAX_REFS) :
      Step s { s with refs := s.refs + 1, bumped := want :: s.bumped }
  /-- Step 2, success: the post-CAS `+0` load still equals `want_gen`. -/
  | validate (s : Slot) (want : Nat) (mem : want ∈ s.bumped) (same : s.gen = want) :
      Step s { s with bumped := s.bumped.erase want, active := want :: s.active }
  /-- Step 2, failure: `g2 != want_gen`; the transient foreign-generation ref remains. -/
  | reject (s : Slot) (want : Nat) (mem : want ∈ s.bumped) (stale : s.gen ≠ want) :
      Step s { s with bumped := s.bumped.erase want, rollbacks := s.rollbacks + 1 }
  /-- The rollback `rt_acr_tcp_fd_put` on handle `(slot, g2)`. -/
  | rollbackPut (s : Slot) (pending : 0 < s.rollbacks) :
      Step s { drop s with rollbacks := s.rollbacks - 1 }
  /-- `rt_acr_tcp_fd_take`: set CLOSING and take the closer's reference (no room check). -/
  | take (s : Slot) (f : Fd) (live : s.fd = some f) (open_ : s.closing = false) :
      Step s { s with closing := true, refs := s.refs + 1, closer := 1 }
  | borrowerPut (s : Slot) (g : Nat) (owned : g ∈ s.active) :
      Step s { drop s with active := s.active.erase g }
  | closerPut (s : Slot) (owned : s.closer = 1) :
      Step s { drop s with closer := 0 }

structure Inv (s : Slot) : Prop where
  accounted : s.refs = s.active.length + s.bumped.length + s.rollbacks + s.closer
  bounded : s.refs ≤ MAX_REFS_WITH_CLOSER
  reserve : s.closing = false → s.refs ≤ MAX_REFS ∧ s.closer = 0
  closingPositive : s.closing = true → 0 < s.refs
  live : 0 < s.refs → s.fd ≠ none
  current : ∀ g ∈ s.active, g = s.gen
  fresh : ∀ f, s.fd = some f → f.token ∉ s.closedFds
  once : s.closedFds.Nodup

inductive Reachable : Slot → Prop where
  | init : Reachable {}
  | next {s t} : Reachable s → Step s t → Reachable t

private theorem closeFacts {s : Slot} (hi : Inv s) (last : s.refs = 1) :
    ((s.fd.map Fd.token).toList ++ s.closedFds).Nodup := by
  cases h : s.fd with
  | none => exact False.elim (hi.live (by omega) h)
  | some f => exact List.nodup_cons.mpr ⟨hi.fresh f h, hi.once⟩

/-- Shared proof for every `drop`-based transition: the dropped reference was counted. -/
private theorem drop_inv {s : Slot} (hi : Inv s) (t : Slot)
    (gen : t.gen = s.gen) (fd : t.fd = (drop s).fd) (cl : t.closing = (drop s).closing)
    (refs : t.refs = (drop s).refs) (closed : t.closedFds = (drop s).closedFds)
    (acct : t.active.length + t.bumped.length + t.rollbacks + t.closer + 1 =
      s.active.length + s.bumped.length + s.rollbacks + s.closer)
    (closerLe : t.closer ≤ s.closer) (sub : ∀ g ∈ t.active, g ∈ s.active) : Inv t := by
  have ⟨acct0, bound, reserve, pos, live, cur, fresh, once⟩ := hi
  unfold drop at fd cl refs closed
  by_cases last : (s.closing && s.refs == 1) = true <;>
    simp only [last, Bool.false_eq_true, ↓reduceIte] at fd cl refs closed
  · have one : s.refs = 1 := by simpa using (Bool.and_eq_true_iff.mp last).2
    have empty : t.active = [] := by
      cases ha : t.active with
      | nil => rfl
      | cons _ _ => rw [ha] at acct; simp at acct; omega
    refine ⟨by omega, by rw [refs]; decide, fun _ => ⟨by rw [refs]; decide, by omega⟩,
      by rw [cl]; simp, by rw [refs]; simp, by simp [empty], by rw [fd]; simp, ?_⟩
    rw [closed]; exact closeFacts hi one
  · have hn : ¬ (s.closing = true ∧ s.refs = 1) := by simpa using last
    refine ⟨by omega, by omega, ?_, ?_, ?_, fun g hg => gen ▸ cur g (sub g hg),
      by rw [fd, closed]; exact fresh, by rw [closed]; exact once⟩
    · intro h; rw [cl] at h; have := reserve h; omega
    · intro h; rw [cl] at h; have := pos h
      have : s.refs ≠ 1 := fun h1 => hn ⟨h, h1⟩
      omega
    · intro h; rw [fd]; exact live (by omega)

private theorem length_erase_succ {l : List Nat} {a : Nat} (h : a ∈ l) :
    (l.erase a).length + 1 = l.length := by
  rw [List.length_erase_of_mem h]
  have := List.length_pos_of_mem h
  omega

private theorem step_inv {s t : Slot} (hi : Inv s) (st : Step s t) : Inv t := by
  have ⟨acct, bound, reserve, pos, live, cur, fresh, once⟩ := hi
  cases st with
  | publish f free new =>
    have zero : s.refs = 0 := by
      cases h : s.refs with
      | zero => rfl
      | succ n => exact False.elim (live (by omega) free)
    have empty : s.active = [] := by
      cases ha : s.active with
      | nil => rfl
      | cons _ _ => rw [ha] at acct; simp at acct; omega
    exact ⟨acct, bound, reserve, pos, by simp, by simp [empty], by simpa, once⟩
  | casBump want f hf op room =>
    have h := (reserve op).2
    refine ⟨by simp; omega, ?_, ?_, by simp [op], by simp [hf], cur, fresh, once⟩
    · unfold MAX_REFS MAX_REFS_WITH_CLOSER at *; dsimp; omega
    · intro _; dsimp; omega
  | validate want mem same =>
    have := length_erase_succ mem
    refine ⟨by simp; omega, bound, reserve, pos, live, ?_, fresh, once⟩
    intro g hg
    rcases List.mem_cons.mp hg with h | h
    · exact h.trans same.symm
    · exact cur g h
  | reject want mem stale =>
    have := length_erase_succ mem
    exact ⟨by simp; omega, bound, reserve, pos, live, cur, fresh, once⟩
  | take f hf op =>
    have ⟨cap, noc⟩ := reserve op
    refine ⟨by dsimp; omega, ?_, by simp, by simp, by simp [hf], cur, fresh, once⟩
    unfold MAX_REFS MAX_REFS_WITH_CLOSER at *; dsimp; omega
  | rollbackPut pending =>
    exact drop_inv hi _ (by simp [drop]; split <;> rfl) rfl rfl rfl rfl
      (by simp [drop]; split <;> (dsimp; omega)) (by simp only [drop]; split <;> simp)
      (by intro g hg; simp only [drop] at hg; split at hg <;> exact hg)
  | borrowerPut g owned =>
    have := length_erase_succ owned
    exact drop_inv hi _ (by simp [drop]; split <;> rfl) rfl rfl rfl rfl
      (by simp [drop]; split <;> (dsimp; omega)) (by simp only [drop]; split <;> simp)
      (fun x hx => List.mem_of_mem_erase hx)
  | closerPut owned =>
    exact drop_inv hi _ (by simp [drop]; split <;> rfl) rfl rfl rfl rfl
      (by simp [drop]; split <;> (dsimp; omega)) (by simp)
      (by intro g hg; simp only [drop] at hg; split at hg <;> exact hg)

/-- Every reachable slot satisfies the packed-count accounting, the closer reserve, and
    current-generation borrows, including across transient foreign-generation bumps. -/
theorem reachable_inv {s : Slot} (hs : Reachable s) : Inv s := by
  induction hs with
  | init => exact ⟨rfl, by decide, by decide, by decide, by decide, by simp, by simp, .nil⟩
  | next _ st ih => exact step_inv ih st

/-- Transient CAS bumps never consume the closer's reserved slot of the 28-bit count. -/
theorem handle_no_refcount_overflow {s : Slot} (hs : Reachable s) :
    s.refs ≤ MAX_REFS_WITH_CLOSER ∧ (s.closing = false → s.refs ≤ MAX_REFS) :=
  ⟨(reachable_inv hs).bounded, fun h => ((reachable_inv hs).reserve h).1⟩

/-- A validated borrow always names the slot's current generation and a live descriptor,
    so a stale handle never obtains a usable borrow and a held borrow is never re-targeted. -/
theorem handle_borrow_is_current {s : Slot} (hs : Reachable s) {g : Nat} (mem : g ∈ s.active) :
    g = s.gen ∧ s.fd ≠ none := by
  have hi := reachable_inv hs
  have : 0 < s.active.length := List.length_pos_of_mem mem
  exact ⟨hi.current g mem, hi.live (by have := hi.accounted; omega)⟩

/-- The final close fires only on the step that drops the very last reference: afterwards no
    borrower, transient getter, pending rollback, or closer still holds the descriptor. -/
theorem handle_close_only_unreferenced {s t : Slot} (hs : Reachable s) (st : Step s t)
    (closes : t.closedFds ≠ s.closedFds) :
    t.refs = 0 ∧ t.active = [] ∧ t.bumped = [] ∧ t.rollbacks = 0 ∧ t.closer = 0 ∧ t.fd = none := by
  have hi := reachable_inv (Reachable.next hs st)
  have zero : t.refs = 0 ∧ t.fd = none := by
    cases st <;> simp_all [drop] <;> split at closes <;> simp_all
  have acct := hi.accounted
  refine ⟨zero.1, ?_, ?_, by omega, by omega, zero.2⟩
  · cases h : t.active with
    | nil => rfl
    | cons _ _ => rw [h] at acct; simp at acct; omega
  · cases h : t.bumped with
    | nil => rfl
    | cons _ _ => rw [h] at acct; simp at acct; omega

/-- Non-vacuity: the ABA window is reachable. After close and republish with the same fd
    number, a getter that checked the old generation wins its CAS on the new one. -/
theorem handle_foreign_generation_bump_reachable :
    ∃ s, Reachable s ∧ ∃ want ∈ s.bumped, want ≠ s.gen := by
  let f1 : Fd := ⟨1, 7⟩
  let f2 : Fd := ⟨2, 7⟩
  have r1 := Reachable.next .init (.publish {} f1 rfl (by simp))
  have r2 := Reachable.next r1 (.take _ f1 rfl rfl)
  have r3 := Reachable.next r2 (.closerPut _ rfl)
  have r4 := Reachable.next r3 (.publish _ f2 (by simp [drop]) (by simp [drop, f1, f2]))
  have r5 := Reachable.next r4 (.casBump _ 1 f2 (by simp) (by simp [drop])
    (by simp [drop, MAX_REFS]))
  exact ⟨_, r5, 1, by simp, by simp [drop, nextGen, MAX_GEN]⟩

end Handle

namespace IO

inductive Kind where
  | reactor | dirtyIO
  deriving DecidableEq

inductive Actor where
  | running | ready | waitingIO
  deriving DecidableEq

structure State where
  kind : Kind
  actor : Actor := .running
  ioDone : Bool := false
  waiterDone : Bool := false
  /-- True outside the token-consuming `park_wait_io` invocation. -/
  parkWaitDone : Bool := false
  completerOwns : Bool := true
  stackLive : Bool := true
  wakePending : Nat := 0
  forceExit : Bool := false

def begin (s : State) (k : Kind) : State :=
  { s with kind := k, waiterDone := false, completerOwns := true, stackLive := true,
           parkWaitDone := k == .dirtyIO }

def publish (s : State) : State :=
  { s with waiterDone := true, completerOwns := false, wakePending := s.wakePending + 1 }

def wake (s : State) : State :=
  { s with ioDone := true, wakePending := s.wakePending - 1,
           actor := if s.actor = .waitingIO then .ready else s.actor }

inductive Step : State → State → Prop where
  | park (s : State) (run : s.actor = .running) (live : s.stackLive = true)
      (outside : s.parkWaitDone = true) (pending : s.waiterDone = false) :
      Step s { s with parkWaitDone := false }
  | consume (s : State) (run : s.actor = .running) (inside : s.parkWaitDone = false)
      (token : s.ioDone = true) :
      Step s { s with parkWaitDone := true, ioDone := false }
  | parkCommit (s : State) (run : s.actor = .running) (inside : s.parkWaitDone = false)
      (noToken : s.ioDone = false) :
      Step s { s with actor := .waitingIO }
  | dispatch (s : State) (ready : s.actor = .ready) :
      Step s { s with actor := .running }
  | completed (s : State) (owned : s.completerOwns = true) :
      Step s (publish s)
  | cancelReactor (s : State) (kind : s.kind = .reactor) (owned : s.completerOwns = true) :
      Step s (publish { s with forceExit := true })
  | markDirty (s : State) (kind : s.kind = .dirtyIO) :
      Step s { s with forceExit := true }
  | deliver (s : State) (pending : 0 < s.wakePending) :
      Step s (wake s)
  | returnFrame (s : State) (run : s.actor = .running) (outside : s.parkWaitDone = true)
      (done : s.waiterDone = true) :
      Step s { s with stackLive := false }
  | rearm (s : State) (kind : Kind) (run : s.actor = .running)
      (returned : s.stackLive = false) (unkilled : s.forceExit = false) :
      Step s (begin s kind)

structure Inv (s : State) : Prop where
  ownership : s.completerOwns = !s.waiterDone
  live : s.completerOwns = true → s.stackLive = true
  parked : s.actor = .waitingIO → s.parkWaitDone = false ∧ s.ioDone = false
  insideLive : s.parkWaitDone = false → s.stackLive = true
  outstanding : s.parkWaitDone = false → s.waiterDone = true → s.ioDone = false → 0 < s.wakePending

inductive Reachable : State → Prop where
  | init (k : Kind) : Reachable { kind := k, parkWaitDone := k == .dirtyIO }
  | next {s t} : Reachable s → Step s t → Reachable t

private theorem step_inv {s t : State} (hi : Inv s) (st : Step s t) : Inv t := by
  have ⟨own, live, parked, insideLive, out⟩ := hi
  cases st <;> constructor <;> simp_all [begin, publish, wake] <;> try omega
  · split <;> simp_all

/-- Waiter ownership, the caller loop, and pending wake delivery hold across re-arms. -/
theorem reachable_inv {s} (hs : Reachable s) : Inv s := by
  induction hs with
  | init k => constructor <;> simp
  | next _ st ih => exact step_inv ih st

/-- After returning from `park_wait_io`, the actor cannot repark on a completed waiter. -/
theorem completed_cannot_repark {s t} (hs : Reachable s) (st : Step s t)
    (done : s.waiterDone = true) (outside : s.parkWaitDone = true) :
    t.actor ≠ .waitingIO := by
  have old : s.actor ≠ .waitingIO := by
    intro h; have := ((reachable_inv hs).parked h).1; simp_all
  cases st <;> simp_all [begin, publish, wake]

/-- If raw completion is already visible but the actor is parked, a wake is owed and
    can move it to ready in one step. This is conditional progress, not scheduler fairness. -/
theorem io_no_lost_wakeup {s} (hs : Reachable s) (done : s.waiterDone = true)
    (_unowned : s.completerOwns = false) :
    s.actor ≠ .waitingIO ∨ ∃ t, Step s t ∧ t.actor = .ready ∧ t.waiterDone = true := by
  by_cases h : s.actor = .waitingIO
  · have hi := reachable_inv hs
    have ⟨inside, noToken⟩ := hi.parked h
    have p := hi.outstanding inside done noToken
    exact Or.inr ⟨wake s, .deliver s p, by simp [wake, h, done]⟩
  · exact Or.inl h

/-- While a reactor or dirty worker still owns the stack-pinned waiter frame, the frame is live and
    unpublished, so the caller loop cannot return and reuse it. -/
theorem io_no_premature_stack_reuse {s} (hs : Reachable s) (owned : s.completerOwns = true) :
    s.stackLive = true ∧ s.waiterDone = false := by
  have hi := reachable_inv hs
  exact ⟨hi.live owned, by have := hi.ownership; simp_all⟩

/-- The reviewed counterexample (`completed`, `consume`, then a park with no wake left in flight)
    is unreachable: a parked actor whose completion is published always has a wake owed. -/
theorem io_parked_published_owes_wake {s} (hs : Reachable s) (parked : s.actor = .waitingIO)
    (done : s.waiterDone = true) : 0 < s.wakePending := by
  have hi := reachable_inv hs
  have ⟨inside, noToken⟩ := hi.parked parked
  exact hi.outstanding inside done noToken

/-- Once a published completion's wakes have all been delivered, the actor is not parked. -/
theorem io_delivered_not_parked {s} (hs : Reachable s) (done : s.waiterDone = true)
    (_unowned : s.completerOwns = false) (delivered : s.wakePending = 0) :
    s.actor ≠ .waitingIO := by
  intro parked
  have := io_parked_published_owes_wake hs parked done
  omega

/-- The publication-before-wake gap really is reachable, even without any stale token. -/
theorem published_can_still_be_parked :
    ∃ s, Reachable s ∧ s.actor = .waitingIO ∧ s.waiterDone = true ∧ s.completerOwns = false := by
  let s : State := { kind := .reactor }
  let p := { s with actor := Actor.waitingIO }
  refine ⟨publish p, .next (.next (Reachable.init .reactor) (.parkCommit s rfl rfl rfl))
    (.completed p rfl), rfl, rfl, rfl⟩

end IO

namespace IOPin

/-! Descriptor lifetime across a reactor wake. A completer publishes `waiter+56 = 1` and only afterwards takes
`act+64` and sets the `act+216` token (`deliver`). Once `+56` is published an actor that already holds a stale
token can leave the wait, exit and recycle its `AcrActor`, so the later `deliver` must be covered by a descriptor
pin (`act+208`) taken before the publication. -/

inductive Actor where
  | running | ready | waitingIO | exited
  deriving DecidableEq

structure State where
  /-- The completer pins `act+208` before publishing `+56` and drops the pin after its wake
      (`rt_acr_reactor_wake_list`; `rt_acr_wake_batch_on_worker` since Wave 4H). `false` models the #236 batch. -/
  pinned : Bool
  actor : Actor := .running
  ioDone : Bool := false
  waiterDone : Bool := false
  /-- True outside the token-consuming `park_wait_io` invocation. -/
  parkWaitDone : Bool := true
  completerOwns : Bool := false
  wakePending : Nat := 0
  /-- Completer-held descriptor pins (`act+208` minus the owner reference). -/
  pins : Nat := 0
  /-- The `AcrActor` has not been recycled by `rt_acr_desc_recycle`. -/
  descLive : Bool := true

def publish (s : State) : State :=
  { s with waiterDone := true, completerOwns := false, wakePending := s.wakePending + 1,
           pins := if s.pinned then s.pins + 1 else s.pins }

/-- `rt_acr_wake_from_io` body: token, wake a parked actor, then drop the pin (recycling after a reaped owner). -/
def deliver (s : State) : State :=
  { s with ioDone := true, wakePending := s.wakePending - 1,
           actor := if s.actor = .waitingIO then .ready else s.actor,
           pins := if s.pinned then s.pins - 1 else s.pins,
           descLive := if s.pinned ∧ s.actor = .exited ∧ s.pins = 1 then false else s.descLive }

inductive Step : State → State → Prop where
  /-- Link a reactor waiter (`rt_acr_reactor_wait_impl`); the first park is mandatory. -/
  | begin (s : State) (run : s.actor = .running) (outside : s.parkWaitDone = true)
      (released : s.completerOwns = false) :
      Step s { s with waiterDone := false, completerOwns := true, parkWaitDone := false }
  | consume (s : State) (run : s.actor = .running) (inside : s.parkWaitDone = false) (token : s.ioDone = true) :
      Step s { s with parkWaitDone := true, ioDone := false }
  | parkCommit (s : State) (run : s.actor = .running) (inside : s.parkWaitDone = false)
      (noToken : s.ioDone = false) :
      Step s { s with actor := .waitingIO }
  /-- `while (load-acq w+56) == 0: park_wait_io`. -/
  | repark (s : State) (run : s.actor = .running) (outside : s.parkWaitDone = true) (pending : s.waiterDone = false) :
      Step s { s with parkWaitDone := false }
  | dispatch (s : State) (ready : s.actor = .ready) :
      Step s { s with actor := .running }
  | completed (s : State) (owned : s.completerOwns = true) :
      Step s (publish s)
  /-- The completer's wake touches `act+64`/`act+216`/`act+8`/`act+16`: a use of the descriptor. -/
  | deliverWake (s : State) (pending : 0 < s.wakePending) :
      Step s (deliver s)
  /-- The actor returns from the wait, runs to its end and is reaped: the owner reference drops and the
      descriptor is recycled unless a completer still pins it. -/
  | exit (s : State) (run : s.actor = .running) (outside : s.parkWaitDone = true) (done : s.waiterDone = true)
      (released : s.completerOwns = false) :
      Step s { s with actor := .exited, descLive := decide (0 < s.pins) }

inductive Reachable : State → Prop where
  | init (pinned stale : Bool) : Reachable { pinned := pinned, ioDone := stale }
  | next {s t} : Reachable s → Step s t → Reachable t

structure Inv (s : State) : Prop where
  pinsMatch : s.pinned = true → s.pins = s.wakePending
  liveUntilExit : s.actor ≠ .exited → s.descLive = true
  exitedLive : s.pinned = true → s.actor = .exited → (s.descLive = true ↔ 0 < s.pins)
  ownedNotExited : s.completerOwns = true → s.actor ≠ .exited

private theorem step_inv {s t : State} (hi : Inv s) (st : Step s t) : Inv t := by
  have ⟨pm, lu, el, one⟩ := hi
  cases st <;> constructor <;> simp_all [publish, deliver] <;> (try omega) <;> (try split <;> simp_all <;> omega)

/-- Pins track pending wakes exactly, and a descriptor is only recycled after its owner was reaped with no pin. -/
theorem reachable_inv {s} (hs : Reachable s) : Inv s := by
  induction hs with
  | init pinned stale => constructor <;> simp
  | next _ st ih => exact step_inv ih st

/-- With the pin, every wake still in flight targets a live (never recycled) descriptor, even when the actor
    consumed a stale token, returned, and was reaped before the wake ran. -/
theorem pinned_wake_targets_live_descriptor {s} (hs : Reachable s) (pinned : s.pinned = true)
    (pending : 0 < s.wakePending) : s.descLive = true := by
  have ⟨pm, lu, el, _⟩ := reachable_inv hs
  by_cases ex : s.actor = .exited
  · exact (el pinned ex).2 (by rw [pm pinned]; exact pending)
  · exact lu ex

/-- Witness (pinned): the actor exits while a wake is still owed, and the pin keeps its descriptor alive. -/
theorem pinned_exit_before_wake_reachable :
    ∃ s, Reachable s ∧ s.pinned = true ∧ s.actor = .exited ∧ 0 < s.wakePending ∧ s.descLive = true := by
  let s0 : State := { pinned := true, ioDone := true }
  let s1 : State := { s0 with waiterDone := false, completerOwns := true, parkWaitDone := false }
  let s2 : State := publish s1
  let s3 : State := { s2 with parkWaitDone := true, ioDone := false }
  have r1 : Reachable s1 := .next (.init true true) (.begin s0 rfl rfl rfl)
  have r2 : Reachable s2 := .next r1 (.completed s1 rfl)
  have r3 : Reachable s3 := .next r2 (.consume s2 rfl rfl rfl)
  have r4 := Reachable.next r3 (.exit s3 rfl rfl rfl rfl)
  exact ⟨_, r4, rfl, rfl, by decide, by decide⟩

/-- Counterexample (unpinned #236 `rt_acr_wake_batch_on_worker`): a stale token lets the actor leave right after
    the publication, exit and recycle its descriptor while the completer's wake is still owed. -/
theorem unpinned_wake_can_target_recycled :
    ∃ s, Reachable s ∧ s.pinned = false ∧ 0 < s.wakePending ∧ s.descLive = false := by
  let s0 : State := { pinned := false, ioDone := true }
  let s1 : State := { s0 with waiterDone := false, completerOwns := true, parkWaitDone := false }
  let s2 : State := publish s1
  let s3 : State := { s2 with parkWaitDone := true, ioDone := false }
  have r1 : Reachable s1 := .next (.init false true) (.begin s0 rfl rfl rfl)
  have r2 : Reachable s2 := .next r1 (.completed s1 rfl)
  have r3 : Reachable s3 := .next r2 (.consume s2 rfl rfl rfl)
  have r4 := Reachable.next r3 (.exit s3 rfl rfl rfl rfl)
  exact ⟨_, r4, rfl, by decide, by decide⟩

end IOPin

namespace Handoff

abbrev Actor := Nat
abbrev Worker := Bool

inductive Phase where
  | scheduler
  | running (actor : Actor)
  | saving (prev next : Actor)
  | finishing (prev next : Actor)
  deriving DecidableEq

def Phase.claims (p : Phase) (a : Actor) : Prop :=
  match p with
  | .scheduler => False
  | .running b => a = b
  | .saving b c | .finishing b c => a = b ∨ a = c

def Phase.executes (p : Phase) (a : Actor) : Prop :=
  match p with
  | .scheduler => False
  | .running b | .saving b _ | .finishing _ b => a = b

def Phase.holds (p : Phase) (a : Actor) : Prop :=
  match p with
  | .saving b _ | .finishing b _ => a = b
  | _ => False

structure State where
  cpu : Worker → Phase
  streak : Worker → Nat
  ready : Actor → Bool

def set {α β : Type} [DecidableEq α] (f : α → β) (key : α) (v : β) : α → β :=
  fun a => if a = key then v else f a

def mlkHeld (s : State) (a : Actor) : Prop := ∃ w, (s.cpu w).holds a

inductive ResumePoint where
  | actorEntry | tryRecvHandoff | recvMboxReturn | parkIOReturn
  | yieldReturn | nodeBackoffReturn | schedulerReturn

inductive Step : State → State → Prop where
  | startHandoff (s : State) (w : Worker) (a b : Actor) (cpu : s.cpu w = .running a)
      (available : s.ready b = true) (cap : s.streak w < 64) :
      Step s { s with cpu := set s.cpu w (.saving a b), ready := set s.ready b false,
                      streak := set s.streak w (s.streak w + 1) }
  | switchDone (s : State) (w : Worker) (a b : Actor) (cpu : s.cpu w = .saving a b) :
      Step s { s with cpu := set s.cpu w (.finishing a b) }
  /-- `enqueue` abstracts a receiver wake acquiring the lock immediately after finish. -/
  | finish (s : State) (w : Worker) (a b : Actor) (_site : ResumePoint) (enqueue : Bool)
      (cpu : s.cpu w = .finishing a b) :
      Step s { s with cpu := set s.cpu w (.running b), ready := set s.ready a enqueue }
  | wakeReceiver (s : State) (a : Actor) (free : ∀ w, ¬ (s.cpu w).claims a) :
      Step s { s with ready := set s.ready a true }
  | otherWorkerResume (s : State) (w : Worker) (a : Actor) (cpu : s.cpu w = .scheduler)
      (runnable : s.ready a = true) (unlocked : ¬ mlkHeld s a) :
      Step s { s with cpu := set s.cpu w (.running a), ready := set s.ready a false }
  | enterScheduler (s : State) (w : Worker) (a : Actor) (cpu : s.cpu w = .running a) :
      Step s { s with cpu := set s.cpu w .scheduler, ready := set s.ready a true }
  | resetStreak (s : State) (w : Worker) (cpu : s.cpu w = .scheduler) :
      Step s { s with streak := set s.streak w 0 }

structure Inv (s : State) : Prop where
  cap : ∀ w, s.streak w ≤ 64
  notReady : ∀ w a, (s.cpu w).claims a → s.ready a = false
  disjoint : ∀ w v a, w ≠ v → (s.cpu w).claims a → ¬ (s.cpu v).claims a
  distinct : ∀ w a b, s.cpu w = .saving a b ∨ s.cpu w = .finishing a b → a ≠ b

inductive Reachable : State → Prop where
  | init : Reachable ⟨fun _ => .scheduler, fun _ => 0, fun _ => true⟩
  | next {s t} : Reachable s → Step s t → Reachable t

private theorem step_inv {s t} (hi : Inv s) (st : Step s t) : Inv t := by
  rcases hi with ⟨cap, nr, dj, dst⟩
  cases st <;> constructor <;> dsimp [set] <;> try (intro; split <;> simp_all <;> omega)
  all_goals grind [Phase.claims]

/-- Queue claims are exclusive even as actors migrate between the two workers. -/
theorem reachable_inv {s} (hs : Reachable s) : Inv s := by
  induction hs with
  | init => constructor <;> simp [Phase.claims]
  | next _ st ih => exact step_inv ih st

private theorem executes_claims {p : Phase} {a : Actor} : p.executes a → p.claims a := by
  cases p <;> simp [Phase.executes, Phase.claims] <;> grind

/-- Independent worker execution slots cannot contain the same actor's stack. -/
theorem handoff_no_concurrent_stack_exec {s} (hs : Reachable s) {w v : Worker} {a : Actor}
    (different : w ≠ v) (exec : (s.cpu w).executes a) : ¬ (s.cpu v).executes a :=
  fun other => (reachable_inv hs).disjoint w v a different (executes_claims exec) (executes_claims other)

/-- Workers can rotate through arbitrarily many actors without exceeding 64 between resets. -/
theorem handoff_streak_bounded {s} (hs : Reachable s) (w : Worker) : s.streak w ≤ 64 :=
  (reachable_inv hs).cap w

/-- While `prev.mlk` is retained across the switch, `prev` is in no run queue, so no worker can
    pick it up before `rt_acr_finish_handoff` releases the lock. -/
theorem handoff_locked_prev_not_runnable {s} (hs : Reachable s) {a : Actor} (held : mlkHeld s a) :
    s.ready a = false := by
  obtain ⟨w, hw⟩ := held
  apply (reachable_inv hs).notReady w a
  revert hw; cases s.cpu w <;> simp [Phase.holds, Phase.claims] <;> grind

private def cycleStart : State := ⟨fun _ => .scheduler, fun _ => 0, fun _ => true⟩
private def afterResume (s : State) (w : Worker) (a : Actor) : State :=
  { s with cpu := set s.cpu w (.running a), ready := set s.ready a false }
private def saving (s : State) (w : Worker) (a b : Actor) : State :=
  { s with cpu := set s.cpu w (.saving a b), ready := set s.ready b false,
           streak := set s.streak w (s.streak w + 1) }
private def switched (s : State) (w : Worker) (a b : Actor) : State :=
  { s with cpu := set s.cpu w (.finishing a b) }
private def finished (s : State) (w : Worker) (a b : Actor) : State :=
  { s with cpu := set s.cpu w (.running b), ready := set s.ready a true }

private theorem hop {s : State} (hs : Reachable s) (a b : Actor)
    (cpu : s.cpu false = .running a) (ready : s.ready b = true) (cap : s.streak false < 64) :
    Reachable (finished (switched (saving s false a b) false a b) false a b) :=
  .next (.next (.next hs (.startHandoff s false a b cpu ready cap))
    (.switchDone _ false a b (by simp [set])))
    (.finish _ false a b .tryRecvHandoff true (by simp [set]))

/-- Non-vacuity: A→B→C→A without a reset, followed by the peer resuming C. -/
theorem handoff_ring_and_peer_resume :
    ∃ s, Reachable s ∧ s.streak false = 3 ∧ s.cpu false = .running 0 ∧ s.cpu true = .running 2 := by
  let s₀ := afterResume cycleStart false 0
  have h₀ : Reachable s₀ := .next .init (.otherWorkerResume _ false 0 rfl rfl (by simp [mlkHeld, Phase.holds]))
  have h₁ := hop h₀ 0 1 rfl rfl (by decide)
  have h₂ := hop h₁ 1 2 rfl rfl (by decide)
  have h₃ := hop h₂ 2 0 rfl rfl (by decide)
  apply Exists.intro (afterResume _ true 2)
  refine ⟨.next h₃ (.otherWorkerResume _ true 2 rfl rfl ?_), rfl, rfl, rfl⟩
  rintro ⟨w, hw⟩
  cases w <;> exact hw

end Handoff

namespace Dekker

/-- Two workers, so `rt_acr_wake_sleeping_peer(w)` (which skips `w`) targets exactly `peer w`. -/
abbrev Worker := Bool

def peer (w : Worker) : Worker := !w

/-- `w+176` sleep mode: 0 = active (`none`), 1 = futex (`futex_wait` on `w+32`), 2 = epoll (`epoll_pwait` + eventfd). -/
inductive SleepMode where
  | none
  | futex
  | epoll
  deriving DecidableEq

inductive Phase where
  /-- Running actors or scanning queues. -/
  | active
  /-- Read `w+32` into `wseq_s` and won `cas(w+176, 0, mode)` (`mode ∈ {futex, epoll}`); rechecking queues. -/
  | published
  /-- Recheck found no local work and `rt_acr_try_steal` found nothing. -/
  | checked
  /-- Blocked in `futex_wait(w+32, wseq_s)` or `epoll_pwait(sh.epfd)` with no delivered wake. -/
  | sleeping
  deriving DecidableEq

structure Local where
  phase : Phase := .active
  /-- `w+176` sleeping mode (`none` = 0, `futex` = 1, `epoll` = 2). -/
  mode : SleepMode := .none
  /-- `w+32` wake sequence (incremented on both `1 -> 0` and `2 -> 0` claims). -/
  seq : Nat := 0
  /-- `wseq_s`, the sequence value captured before `cas(w+176, 0, mode)`. -/
  saved : Nat := 0
  /-- Ghost: successful `rt_acr_claim_worker_wake_ex` calls in the current sleep epoch. -/
  claims : Nat := 0
  /-- Runnable entries in this worker's run queue (`w+8` list plus `w+80`). -/
  queued : Nat := 0
  /-- A `rt_acr_wake_sleeping_peer(w)` call is owed by some enqueuer onto this worker. -/
  notifyPeer : Bool := false
  /-- Level-triggered eventfd wake pending (`write(evfd, 1)` by `rt_acr_signal_worker(w, 2)`). -/
  evfdPending : Bool := false

structure State where
  workers : Worker → Local
  /-- `acr_steal_enabled`; fixed after startup (`runtime.aln`). -/
  steal : Bool

def upd (f : Worker → Local) (w : Worker) (l : Local) : Worker → Local :=
  fun v => if v = w then l else f v

def update (s : State) (w : Worker) (l : Local) : State :=
  { s with workers := upd s.workers w l }

/-- `rt_acr_claim_worker_wake_ex` followed by `rt_acr_signal_worker(w, kind)`:
    `cas(w+176, 1, 0)` + `xadd(w+32, 1)` + `futex_wake`, or
    `cas(w+176, 2, 0)` + `xadd(w+32, 1)` + `write(evfd, 1)` (wakes `epoll_pwait` immediately). -/
def claim (l : Local) : Local :=
  match l.mode with
  | .none => l
  | .futex =>
    { l with mode := .none, seq := l.seq + 1, claims := l.claims + 1,
             phase := if l.phase = .sleeping then .active else l.phase }
  | .epoll =>
    { l with mode := .none, seq := l.seq + 1, claims := l.claims + 1,
             evfdPending := if l.phase = .sleeping then false else true,
             phase := if l.phase = .sleeping then .active else l.phase }

/-- One run-queue push; `notifyPeer` coalesces owed `rt_acr_wake_sleeping_peer` calls. -/
def push (steal : Bool) (l : Local) : Local :=
  { l with queued := l.queued + 1,
           notifyPeer := l.notifyPeer || (steal && decide (2 ≤ l.queued + 1)) }

/-- What the recheck can see: the local queue, and peer queues only via `rt_acr_try_steal`. -/
def canSeeWork (s : State) (w : Worker) : Prop :=
  0 < (s.workers w).queued ∨ (s.steal = true ∧ 0 < (s.workers (peer w)).queued)

inductive Step : State → State → Prop where
  /-- Read `wseq_s`, then `cas(w+176, 0, mode)` (`mode ∈ {futex, epoll}`, full SeqCst barrier). -/
  | publishIdle (s : State) (w : Worker) (m : SleepMode) (active : (s.workers w).phase = .active)
      (valid : m ≠ .none) :
      Step s (let l := s.workers w
        update s w { l with phase := .published, mode := m, saved := l.seq, claims := 0 })
  /-- Any thread pushes onto `w`'s queue under `w.lock` and claims `w`'s own wake (futex or epoll). A peer
      wake is owed when the queue now holds at least two entries (`head != tail`). -/
  | enqueue (s : State) (w : Worker) :
      Step s (update s w (claim (push s.steal (s.workers w))))
  /-- `rt_acr_wake_sleeping_peer(w)`: returns early unless stealing is enabled, skips `w`. -/
  | wakeSleepingPeer (s : State) (w : Worker) (pending : (s.workers w).notifyPeer = true) :
      Step s (update (update s w { s.workers w with notifyPeer := false })
        (peer w) (if s.steal then claim (s.workers (peer w)) else s.workers (peer w)))
  /-- An active worker runs one entry from its own queue, or steals one from its peer. -/
  | dequeue (s : State) (w owner : Worker) (active : (s.workers w).phase = .active)
      (access : w = owner ∨ s.steal = true) (work : 0 < (s.workers owner).queued) :
      Step s (let l := s.workers owner
        update s owner { l with queued := l.queued - 1 })
  | recheckEmpty (s : State) (w : Worker) (pub : (s.workers w).phase = .published)
      (empty : ¬ canSeeWork s w) :
      Step s (update s w { s.workers w with phase := .checked })
  | recheckFoundWork (s : State) (w : Worker) (pub : (s.workers w).phase = .published)
      (work : canSeeWork s w) :
      Step s (update s w { s.workers w with phase := .active, mode := .none })
  /-- Futex mode (`w+176 == 1`): enters kernel `futex_wait(w+32, wseq_s)` when sequence matches. -/
  | futexSleep (s : State) (w : Worker) (checked : (s.workers w).phase = .checked)
      (isFutex : (s.workers w).mode = .futex) (same : (s.workers w).seq = (s.workers w).saved) :
      Step s (update s w { s.workers w with phase := .sleeping })
  /-- Futex mode: `futex_wait` returns `EAGAIN` immediately because a producer bumped `w+32`. -/
  | futexEagain (s : State) (w : Worker) (checked : (s.workers w).phase = .checked)
      (changed : (s.workers w).seq ≠ (s.workers w).saved) :
      Step s (update s w { s.workers w with phase := .active, mode := .none })
  /-- Timed or spurious futex return; `w+176` is cleared either way. -/
  | futexReturn (s : State) (w : Worker) (sleeping : (s.workers w).phase = .sleeping)
      (isFutex : (s.workers w).mode = .futex) :
      Step s (update s w { s.workers w with phase := .active, mode := .none })
  /-- Epoll mode (`w+176 == 2`): pre-`epoll_pwait` recheck sees `w+176 == 2` and no pending eventfd kick. -/
  | epollSleep (s : State) (w : Worker) (checked : (s.workers w).phase = .checked)
      (isEpoll : (s.workers w).mode = .epoll) (noKick : (s.workers w).evfdPending = false) :
      Step s (update s w { s.workers w with phase := .sleeping })
  /-- Epoll mode: pre-`epoll_pwait` recheck sees `w+176 != 2` (claimed by producer); skips sleep. -/
  | epollSkip (s : State) (w : Worker) (checked : (s.workers w).phase = .checked)
      (cleared : (s.workers w).mode = .none) :
      Step s (update s w { s.workers w with phase := .active, mode := .none })
  /-- Epoll mode: level-triggered `evfd` already pending -> `epoll_pwait` returns immediately and drains. -/
  | epollEvfdImmediate (s : State) (w : Worker) (checked : (s.workers w).phase = .checked)
      (pending : (s.workers w).evfdPending = true) :
      Step s (update s w { s.workers w with phase := .active, mode := .none, evfdPending := false })
  /-- Timed, I/O-ready, or spurious `epoll_pwait` return; `w+176` is cleared either way. -/
  | epollReturn (s : State) (w : Worker) (sleeping : (s.workers w).phase = .sleeping)
      (isEpoll : (s.workers w).mode = .epoll) :
      Step s (update s w { s.workers w with phase := .active, mode := .none })

def LocalInv (steal : Bool) (l remote : Local) : Prop :=
  l.claims ≤ 1 ∧ l.saved ≤ l.seq ∧
  (l.mode ≠ .none → l.claims = 0) ∧
  (l.phase = .published ∨ l.phase = .checked → (l.mode ≠ .none ↔ l.seq = l.saved)) ∧
  (l.phase = .sleeping → l.seq = l.saved ∧ l.mode ≠ .none) ∧
  ((l.phase = .sleeping ∨ l.phase = .checked) → l.seq = l.saved →
    l.queued = 0 ∧ (steal = true → 2 ≤ remote.queued → remote.notifyPeer = true))

def Inv (s : State) : Prop := ∀ w, LocalInv s.steal (s.workers w) (s.workers (peer w))

inductive Reachable (steal : Bool) : State → Prop where
  | init : Reachable steal ⟨fun _ => {}, steal⟩
  | next {s t} : Reachable steal s → Step s t → Reachable steal t

set_option maxHeartbeats 1500000 in
private theorem step_inv {s t} (hi : Inv s) (st : Step s t) : Inv t := by
  rcases s with ⟨f, steal⟩
  have h0 := hi false
  have h1 := hi true
  simp only [peer, Bool.not_false, Bool.not_true] at h0 h1
  cases st <;> rename_i w <;> try (cases w)
  all_goals try (rename_i owner; cases owner)
  all_goals intro v; cases v
  all_goals simp only [LocalInv, update, upd, peer, claim, push, canSeeWork] at *
  all_goals cases steal <;> simp at * <;> grind

/-- Sequence, claim, and owed-peer-wake obligations survive any number of empty and
    non-empty queue cycles across both futex (`w+176 = 1`) and epoll (`w+176 = 2`) sleep modes. -/
theorem reachable_inv {steal s} (hs : Reachable steal s) : Inv s := by
  induction hs with
  | init => intro w; simp [LocalInv]
  | next _ st ih => exact step_inv ih st

/-- Dekker no-lost-wake: queued local work never coexists with its owner blocked in
    either `futex_wait` or `epoll_pwait`, whichever thread enqueued it and however many
    sleep epochs preceded it. -/
theorem local_work_not_asleep {steal s} (hs : Reachable steal s) (w : Worker)
    (work : 0 < (s.workers w).queued) : (s.workers w).phase ≠ .sleeping := by
  have ⟨_, _, _, _, slp, obligation⟩ := reachable_inv hs w
  intro asleep
  have := (obligation (Or.inl asleep) (slp asleep).1).1
  omega

/-- At most one producer wins `rt_acr_claim_worker_wake_ex` per published sleep epoch. -/
theorem single_claim_per_sleep_epoch {steal s} (hs : Reachable steal s) (w : Worker) :
    (s.workers w).claims ≤ 1 :=
  (reachable_inv hs w).1

/-- With stealing enabled, a sleeping peer (in either futex or epoll mode) and stealable remote
    work (two or more entries) imply an owed `rt_acr_wake_sleeping_peer` call whose claim moves
    the peer to active. -/
theorem remote_work_can_wake {steal s} (hs : Reachable steal s) (w : Worker)
    (enabled : s.steal = true) (work : 2 ≤ (s.workers w).queued)
    (asleep : (s.workers (peer w)).phase = .sleeping) :
    ∃ t, Step s t ∧ (t.workers (peer w)).phase = .active := by
  have pp : peer (peer w) = w := by cases w <;> rfl
  have ⟨_, _, _, _, slp, obligation⟩ := reachable_inv hs (peer w)
  have pending := (obligation (Or.inl asleep) (slp asleep).1).2 enabled
  rw [pp] at pending
  refine ⟨_, .wakeSleepingPeer s w (pending work), ?_⟩
  have hne := (slp asleep).2
  cases hm : (s.workers (peer w)).mode with
  | none => exact False.elim (hne hm)
  | futex => simp [update, upd, claim, enabled, hm, asleep]
  | epoll => simp [update, upd, claim, enabled, hm, asleep]

/-- Non-vacuity (futex): a worker sleeps in `futex_wait`, is woken by an enqueue, drains its queue, and sleeps again. -/
theorem sleep_wake_sleep_reachable :
    ∃ s, Reachable false s ∧ (s.workers false).phase = .sleeping ∧ (s.workers false).seq = 1 := by
  have r1 := Reachable.next (Reachable.init (steal := false)) (.publishIdle _ false .futex rfl (by decide))
  have r2 := Reachable.next r1 (.recheckEmpty _ false rfl (by simp [canSeeWork, update, upd]))
  have r3 := Reachable.next r2 (.futexSleep _ false rfl rfl rfl)
  have r4 := Reachable.next r3 (.enqueue _ false)
  have r5 := Reachable.next r4 (.dequeue _ false false
    (by simp [update, upd, claim, push]) (.inl rfl) (by simp [update, upd, claim, push]))
  have r6 := Reachable.next r5 (.publishIdle _ false .futex (by simp [update, upd, claim, push]) (by decide))
  have r7 := Reachable.next r6 (.recheckEmpty _ false (by simp [update, upd])
    (by simp [canSeeWork, update, upd, claim, push, peer]))
  have r8 := Reachable.next r7 (.futexSleep _ false (by simp [update, upd]) (by simp [update, upd])
    (by simp [update, upd, claim, push]))
  exact ⟨_, r8, by simp [update, upd], by simp [update, upd, claim, push]⟩

/-- Non-vacuity (epoll): a worker sleeps in `epoll_pwait` (`w+176 = 2`), is woken via eventfd kick by an enqueue,
    drains its queue, and re-enters `epoll_pwait`. -/
theorem epoll_sleep_wake_reachable :
    ∃ s, Reachable false s ∧ (s.workers false).phase = .sleeping ∧
      (s.workers false).mode = .epoll ∧ (s.workers false).seq = 1 := by
  have r1 := Reachable.next (Reachable.init (steal := false)) (.publishIdle _ false .epoll rfl (by decide))
  have r2 := Reachable.next r1 (.recheckEmpty _ false rfl (by simp [canSeeWork, update, upd]))
  have r3 := Reachable.next r2 (.epollSleep _ false rfl rfl rfl)
  have r4 := Reachable.next r3 (.enqueue _ false)
  have r5 := Reachable.next r4 (.dequeue _ false false
    (by simp [update, upd, claim, push]) (.inl rfl) (by simp [update, upd, claim, push]))
  have r6 := Reachable.next r5 (.publishIdle _ false .epoll (by simp [update, upd, claim, push]) (by decide))
  have r7 := Reachable.next r6 (.recheckEmpty _ false (by simp [update, upd])
    (by simp [canSeeWork, update, upd, claim, push, peer]))
  have r8 := Reachable.next r7 (.epollSleep _ false (by simp [update, upd]) (by simp [update, upd])
    (by simp [update, upd, claim, push]))
  exact ⟨_, r8, by simp [update, upd], by simp [update, upd], by simp [update, upd, claim, push]⟩

end Dekker

namespace DirtyIO

abbrev Pid := Nat
abbrev Handle := Nat

inductive SlotPhase where
  | open_
  | retired
  | zombiePinned
  | drainingRefs
  | reaped
  deriving DecidableEq, Repr

structure ProcSlot where
  handle : Option Handle
  pid : Option Pid
  reaped : Bool
  phase : SlotPhase
  /-- `acr_dio_proc_refs[slot]`: count of active `proc-{spawn,write,read-line}` borrowers. -/
  procRefs : Nat
  /-- Number of borrowers currently advertising `pid` in their `job+120` word. -/
  borrowerPublished : Nat
  /-- Whether `proc-wait`'s own `job+120` currently advertises `pid`. -/
  reaperPublished : Bool
  deriving DecidableEq, Repr

/-- `WNOWAIT` pins the PID until `proc-wait` unpublishes and `acr_dio_proc_refs[slot]` drains to 0. -/
def Inv (ownerPid : Pid) (s : ProcSlot) : Prop :=
  s.borrowerPublished ≤ s.procRefs ∧
  (s.reaped = true ↔ s.phase = .reaped) ∧
  (s.phase = .reaped →
    s.procRefs = 0 ∧ s.borrowerPublished = 0 ∧ s.reaperPublished = false ∧ s.pid = none) ∧
  (s.phase ≠ .reaped → s.pid = some ownerPid) ∧
  (s.phase = .open_ → s.reaperPublished = false) ∧
  (s.phase = .drainingRefs → s.reaperPublished = false)

inductive Step : ProcSlot → ProcSlot → Prop where
  /-- `proc-{spawn,write,read-line}` increments `acr_dio_proc_refs[slot]` while holding `rt_w1s_proc_lock`. -/
  | acquireRef (s : ProcSlot) (isOpen : s.phase = .open_) :
      Step s { s with procRefs := s.procRefs + 1 }
  /-- A ref-holding borrower calls `rt_acr_dio_publish_child` (`job+120 = pid`). -/
  | borrowerPublish (s : ProcSlot) (hasUnpubRef : s.borrowerPublished < s.procRefs) :
      Step s { s with borrowerPublished := s.borrowerPublished + 1 }
  /-- A borrower calls `rt_acr_dio_unpublish_child` (`job+120 = -1` + `act.mlk` barrier). -/
  | borrowerUnpublish (s : ProcSlot) (hasPub : s.borrowerPublished > 0) :
      Step s { s with borrowerPublished := s.borrowerPublished - 1 }
  /-- A borrower drops `acr_dio_proc_refs[slot]` AFTER unpublishing its `job+120`. -/
  | releaseRef (s : ProcSlot) (hasUnpubRef : s.borrowerPublished < s.procRefs) :
      Step s { s with procRefs := s.procRefs - 1 }
  /-- Retire `sp+0` under the process table lock, before publishing the PID. -/
  | retireHandle (s : ProcSlot) (isOpen : s.phase = .open_) :
      Step s { s with handle := none, phase := .retired }
  /-- After unlocking the process table, publish the reaper's own `job+120`. -/
  | publishChild (s : ProcSlot) (retired : s.phase = .retired) :
      Step s { s with reaperPublished := true }
  /-- `rt_acr_dio_reap_child` waits via `waitid(P_PID, pid, WEXITED | WNOWAIT)`. -/
  | waitidWnowait (s : ProcSlot) (ret : s.phase = .retired) (published : s.reaperPublished = true) :
      Step s { s with phase := .zombiePinned }
  /-- `rt_acr_dio_reap_child` calls `rt_acr_dio_unpublish_child` on its own job, then begins draining refs. -/
  | reaperUnpublish (s : ProcSlot) (zombie : s.phase = .zombiePinned) :
      Step s { s with
        reaperPublished := false
        phase := .drainingRefs }
  /-- Once `acr_dio_proc_refs[slot] == 0`, `rt_acr_dio_reap_child` calls `wait4(pid, ...)`. -/
  | wait4 (s : ProcSlot) (draining : s.phase = .drainingRefs) (zeroRefs : s.procRefs = 0) :
      Step s { s with
        pid := none
        reaped := true
        phase := .reaped }

inductive Reachable (p : Pid) (h : Handle) : ProcSlot → Prop where
  | init : Reachable p h ⟨some h, some p, false, .open_, 0, 0, false⟩
  | next {s t : ProcSlot} : Reachable p h s → Step s t → Reachable p h t

private theorem step_inv {p : Pid} {s t : ProcSlot} (ih : Inv p s) (st : Step s t) : Inv p t := by
  rcases ih with ⟨pubLe, reapedIff, reapedClean, livePid, openNoReaper, drainNoReaper⟩
  cases st with
  | acquireRef isOpen =>
      refine ⟨by change s.borrowerPublished ≤ s.procRefs + 1; omega, reapedIff, ?_, livePid, openNoReaper, drainNoReaper⟩
      intro h
      rw [isOpen] at h
      cases h
  | borrowerPublish hasUnpubRef =>
      have hnotReaped : s.phase ≠ .reaped := by
        intro hr
        have hclean := reapedClean hr
        omega
      refine ⟨by change s.borrowerPublished + 1 ≤ s.procRefs; omega, reapedIff, ?_, livePid, openNoReaper, drainNoReaper⟩
      intro hr
      exact False.elim (hnotReaped hr)
  | borrowerUnpublish hasPub =>
      have hnotReaped : s.phase ≠ .reaped := by
        intro hr
        have hclean := reapedClean hr
        omega
      refine ⟨by change s.borrowerPublished - 1 ≤ s.procRefs; omega, reapedIff, ?_, livePid, openNoReaper, drainNoReaper⟩
      intro hr
      exact False.elim (hnotReaped hr)
  | releaseRef hasUnpubRef =>
      have hnotReaped : s.phase ≠ .reaped := by
        intro hr
        have hclean := reapedClean hr
        omega
      refine ⟨by change s.borrowerPublished ≤ s.procRefs - 1; omega, reapedIff, ?_, livePid, openNoReaper, drainNoReaper⟩
      intro hr
      exact False.elim (hnotReaped hr)
  | retireHandle isOpen =>
      have hnotReaped : s.reaped ≠ true := by
        intro hr
        have hp := reapedIff.mp hr
        rw [isOpen] at hp
        cases hp
      refine ⟨pubLe, ?_, ?_, ?_, ?_, ?_⟩
      · constructor
        · intro hr; exact False.elim (hnotReaped hr)
        · intro h; cases h
      · intro h; cases h
      · intro _; exact livePid (by rw [isOpen]; intro h; cases h)
      · intro h; cases h
      · intro h; cases h
  | publishChild retired =>
      exact ⟨pubLe, reapedIff, by simp [retired], livePid, by simp [retired], by simp [retired]⟩
  | waitidWnowait ret published =>
      have hnotReaped : s.reaped ≠ true := by
        intro hr
        have hp := reapedIff.mp hr
        rw [ret] at hp
        cases hp
      refine ⟨pubLe, ?_, ?_, ?_, ?_, ?_⟩
      · constructor
        · intro hr; exact False.elim (hnotReaped hr)
        · intro h; cases h
      · intro h; cases h
      · intro _; exact livePid (by rw [ret]; intro h; cases h)
      · intro h; cases h
      · intro h; cases h
  | reaperUnpublish zombie =>
      have hnotReaped : s.reaped ≠ true := by
        intro hr
        have hp := reapedIff.mp hr
        rw [zombie] at hp
        cases hp
      refine ⟨pubLe, ?_, ?_, ?_, ?_, ?_⟩
      · constructor
        · intro hr; exact False.elim (hnotReaped hr)
        · intro h; cases h
      · intro h; cases h
      · intro _; exact livePid (by rw [zombie]; intro h; cases h)
      · intro h; cases h
      · intro _; rfl
  | wait4 draining zeroRefs =>
      have hpubZero : s.borrowerPublished = 0 := by omega
      have hreapFalse : s.reaperPublished = false := drainNoReaper draining
      refine ⟨by omega, by simp, ?_, ?_, ?_, ?_⟩
      · intro _; exact ⟨zeroRefs, hpubZero, hreapFalse, rfl⟩
      · intro h; exact False.elim (h rfl)
      · intro h; cases h
      · intro h; cases h

/-- Every transition preserves `borrowerPublished ≤ procRefs` and PID pinning until `wait4`. -/
theorem reachable_inv {p : Pid} {h : Handle} {s : ProcSlot}
    (hs : Reachable p h s) : Inv p s := by
  induction hs with
  | init =>
      refine ⟨Nat.le_refl _, by simp, ?_, ?_, ?_, ?_⟩
      · intro h; cases h
      · intro _; rfl
      · intro _; rfl
      · intro h; cases h
  | next _ st ih => exact step_inv ih st

/-- Checking `acr_dio_proc_refs[slot] == 0` in `drainingRefs` implies zero published jobs remain. -/
theorem wait4_implies_zero_published {p : Pid} {h : Handle} {s : ProcSlot}
    (hs : Reachable p h s) (draining : s.phase = .drainingRefs) (zeroRefs : s.procRefs = 0) :
    s.borrowerPublished = 0 ∧ s.reaperPublished = false := by
  have hi := reachable_inv hs
  have hle := hi.1
  exact ⟨by omega, hi.2.2.2.2.2 draining⟩

/-- Any active `job+120` kill target (borrower or reaper) still refers to the pinned, unreaped PID. -/
theorem dio_no_stale_pid_kill {ownerPid : Pid} {h : Handle} {s : ProcSlot}
    (hs : Reachable ownerPid h s)
    (published : s.borrowerPublished > 0 ∨ s.reaperPublished = true) :
    s.pid = some ownerPid ∧ s.reaped = false ∧ s.phase ≠ .reaped := by
  have hi := reachable_inv hs
  have hnotReaped : s.phase ≠ .reaped := by
    intro hr
    have hclean := hi.2.2.1 hr
    cases published with
    | inl hpos => omega
    | inr htrue => rw [hclean.2.2.1] at htrue; cases htrue
  refine ⟨hi.2.2.2.1 hnotReaped, ?_, hnotReaped⟩
  cases hreap : s.reaped with
  | false => rfl
  | true => exact False.elim (hnotReaped (hi.2.1.mp hreap))

/-- Once `wait4` completes (`reaped = true`), no actor job can still advertise the old PID. -/
theorem reaped_has_no_kill_target {ownerPid : Pid} {h : Handle} {s : ProcSlot}
    (hs : Reachable ownerPid h s) (done : s.reaped = true) :
    s.borrowerPublished = 0 ∧ s.reaperPublished = false ∧ s.pid = none := by
  have hi := reachable_inv hs
  have hp := hi.2.1.mp done
  have hc := hi.2.2.1 hp
  exact ⟨hc.2.1, hc.2.2.1, hc.2.2.2⟩

/-- Once `proc-wait` retires the handle (`phase ≠ open_`), `procRefs` can never increase again. -/
theorem retired_blocks_new_refs {s t : ProcSlot}
    (notOpen : s.phase ≠ .open_) (st : Step s t) :
    t.procRefs ≤ s.procRefs := by
  cases st with
  | acquireRef isOpen => exact False.elim (notOpen isOpen)
  | borrowerPublish _ => exact Nat.le_refl _
  | borrowerUnpublish _ => exact Nat.le_refl _
  | releaseRef _ => dsimp; omega
  | retireHandle isOpen => exact False.elim (notOpen isOpen)
  | publishChild _ => exact Nat.le_refl _
  | waitidWnowait _ _ => exact Nat.le_refl _
  | reaperUnpublish _ => exact Nat.le_refl _
  | wait4 _ _ => exact Nat.le_refl _


/-- One dirty job's `act.mlk`-serialized publication and forced-exit decisions. -/
structure KillState where
  actorLive : Bool
  tcAttached : Bool
  jobAttached : Bool
  published : Bool := false
  marked : Bool := false
  killRequested : Bool := false

inductive KillStep : KillState → KillState → Prop where
  | publishChild (s : KillState) :
      KillStep s { s with published := true, killRequested := s.killRequested || s.marked }
  | unpublishChild (s : KillState) : KillStep s { s with published := false }
  | forceExit (s : KillState) :
      KillStep s (if s.actorLive then
        { s with
          marked := true
          killRequested := s.killRequested || (s.tcAttached && s.jobAttached && s.published) }
        else s)

inductive KillReachable : KillState → Prop where
  | init (live tc job : Bool) : KillReachable ⟨live, tc, job, false, false, false⟩
  | next {s t} : KillReachable s → KillStep s t → KillReachable t

/-- A mark with a visible, attached published child cannot miss requesting SIGKILL.
    The mark itself requires `target+88 != 0`; the TC/job gates are not assumed globally. -/
theorem force_exit_requests_kill {s} (hs : KillReachable s) :
    (s.marked = true → s.actorLive = true) ∧
    (s.marked = true → s.tcAttached = true → s.jobAttached = true →
      s.published = true → s.killRequested = true) := by
  induction hs with
  | init live tc job => simp
  | next _ st ih => cases st <;> simp_all <;> split <;> simp_all

end DirtyIO

namespace HandlePin

/-! Asymmetric-barrier per-worker hazard-pin protocol (`rt_acr_tcp_read_pinned`,
    `rt_acr_tcp_write`, `rt_acr_tcp_fd_get` lazy `PINNED_EVER` promotion,
    `rt_acr_tcp_fd_take`, `rt_acr_tcp_fd_put_close`).
    Models lazy `PINNED_EVER` promotion (`promoted : Bool`, set only while open)
    and store-buffered x86-64/weakly-ordered worker pins (`vis = false` until
    store buffer drains or `sys_membarrier(MEMBARRIER_CMD_PRIVATE_EXPEDITED)` runs),
    proving zero ABA, zero use-after-close, safe fast-close skipping `membarrier`
    when `promoted = false`, and a concrete negative-control counterexample when
    `membarrier` is skipped on a promoted handle. -/

inductive WState where
  | idle
  | buffered (want : Nat)
  | visible (want : Nat)
  | active (g : Nat) (vis : Bool)
  | rejected
  deriving DecidableEq, Repr

def isVisiblePin (ws : WState) (g : Nat) : Prop :=
  match ws with
  | .visible w => w = g
  | .active w true => w = g
  | _ => False

def isActivePin (ws : WState) : Prop :=
  match ws with
  | .active _ _ => True
  | _ => False

def flushWorker (ws : WState) : WState :=
  match ws with
  | .buffered w => .visible w
  | .active g _ => .active g true
  | other => other

def updW (f : Nat → WState) (w : Nat) (v : WState) : Nat → WState :=
  fun x => if x = w then v else f x

structure State where
  useMembarrier : Bool
  gen : Nat := 0
  fd : Option Handle.Fd := none
  promoted : Bool := false
  closing : Bool := false
  barrierDone : Bool := false
  drained : Bool := false
  workers : Nat → WState := fun _ => .idle
  closedFds : List Nat := []

inductive Step : State → State → Prop where
  | publish (s : State) (f : Handle.Fd) (free : s.fd = none) (notClosing : s.closing = false)
      (fresh : f.token ∉ s.closedFds) :
      Step s { s with gen := Handle.nextGen s.gen, fd := some f, promoted := false,
                      barrierDone := false, drained := false }
  | promote (s : State) (f : Handle.Fd) (live : s.fd = some f) (open_ : s.closing = false) :
      Step s { s with promoted := true }
  | pinStore (s : State) (w want : Nat) (isIdle : s.workers w = .idle) :
      Step s { s with workers := updW s.workers w (.buffered want) }
  | flushBuf (s : State) (w want : Nat) (isBuf : s.workers w = .buffered want) :
      Step s { s with workers := updW s.workers w (.visible want) }
  | flushActive (s : State) (w g : Nat) (isAct : s.workers w = .active g false) :
      Step s { s with workers := updW s.workers w (.active g true) }
  | validateOpenBuf (s : State) (w want : Nat) (f : Handle.Fd)
      (isBuf : s.workers w = .buffered want)
      (live : s.fd = some f) (open_ : s.closing = false) (prom : s.promoted = true) (same : s.gen = want) :
      Step s { s with workers := updW s.workers w (.active want false) }
  | validateOpenVis (s : State) (w want : Nat) (f : Handle.Fd)
      (isVis : s.workers w = .visible want)
      (live : s.fd = some f) (open_ : s.closing = false) (prom : s.promoted = true) (same : s.gen = want) :
      Step s { s with workers := updW s.workers w (.active want true) }
  | validateStale (s : State) (w want : Nat)
      (isPending : s.workers w = .buffered want ∨ s.workers w = .visible want)
      (bad : s.closing = true ∨ s.fd = none ∨ s.promoted = false ∨ s.gen ≠ want) :
      Step s { s with workers := updW s.workers w .rejected }
  | rejectClear (s : State) (w : Nat) (isRej : s.workers w = .rejected) :
      Step s { s with workers := updW s.workers w .idle }
  | unpin (s : State) (w g : Nat) (vis : Bool) (isAct : s.workers w = .active g vis) :
      Step s { s with workers := updW s.workers w .idle }
  | take (s : State) (f : Handle.Fd) (live : s.fd = some f) (open_ : s.closing = false) :
      Step s { s with closing := true, barrierDone := false, drained := !s.promoted }
  | membarrier (s : State) (en : s.useMembarrier = true) (cl : s.closing = true) (prom : s.promoted = true) :
      Step s { s with barrierDone := true, workers := fun w => flushWorker (s.workers w) }
  | drain (s : State) (cl : s.closing = true)
      (bar : s.useMembarrier = false ∨ s.barrierDone = true)
      (noneVis : ∀ w, ¬ isVisiblePin (s.workers w) s.gen) :
      Step s { s with drained := true }
  | finalClose (s : State) (f : Handle.Fd) (live : s.fd = some f)
      (cl : s.closing = true) (dr : s.drained = true) :
      Step s { s with fd := none, promoted := false, closing := false, barrierDone := false, drained := false,
                      closedFds := f.token :: s.closedFds }

inductive Reachable (mb : Bool) : State → Prop where
  | init : Reachable mb { useMembarrier := mb }
  | next {s t} : Reachable mb s → Step s t → Reachable mb t

structure Inv (s : State) : Prop where
  mbFixed : s.useMembarrier = true
  closingLive : s.closing = true → s.fd ≠ none
  barClosing : s.barrierDone = true → s.closing = true
  drainReady : s.drained = true → s.closing = true ∧ (s.promoted = false ∨ s.barrierDone = true)
  activeCur : ∀ w g vis, s.workers w = .active g vis → g = s.gen ∧ s.fd ≠ none ∧ s.promoted = true
  barVisible : s.barrierDone = true → ∀ w g vis, s.workers w = .active g vis → vis = true
  drainEmpty : s.drained = true → ∀ w g vis, s.workers w ≠ .active g vis
  fresh : ∀ f, s.fd = some f → f.token ∉ s.closedFds
  once : s.closedFds.Nodup

private theorem step_inv {s t : State} (hi : Inv s) (st : Step s t) : Inv t := by
  have ⟨hmb, hcl, hbc, hdr, hac, hbv, hde, hfr, hon⟩ := hi
  cases st with
  | publish f free notCl freshTok =>
    refine ⟨hmb, by simp, by simp, by simp, ?_, by simp, by simp, ?_, hon⟩
    · intro w g vis hw
      exact False.elim ((hac w g vis hw).2.1 free)
    · intro f' hf'; injection hf' with heq; subst heq; exact freshTok
  | promote f live open_ =>
    have hnb : s.barrierDone = false := by
      cases hb : s.barrierDone with
      | false => rfl
      | true => have := hbc hb; rw [open_] at this; cases this
    have hnd : s.drained = false := by
      cases hd : s.drained with
      | false => rfl
      | true => have := (hdr hd).1; rw [open_] at this; cases this
    refine ⟨hmb, hcl, hbc, ?_, ?_, ?_, ?_, hfr, hon⟩
    · intro hd; simp [hnd] at hd
    · intro w g vis hw; exact ⟨(hac w g vis hw).1, (hac w g vis hw).2.1, rfl⟩
    · intro hb; simp [hnb] at hb
    · intro hd; simp [hnd] at hd
  | pinStore w want isIdle =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hac w' g vis hw
    · intro hb w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hbv hb w' g vis hw
    · intro hd w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hde hd w' g vis hw
  | flushBuf w want isBuf =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hac w' g vis hw
    · intro hb w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hbv hb w' g vis hw
    · intro hd w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hde hd w' g vis hw
  | flushActive w g isAct =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g' vis hw; simp [updW] at hw; split at hw
      · cases hw; exact hac w g false isAct
      · exact hac w' g' vis hw
    · intro hb w' g' vis hw; simp [updW] at hw; split at hw
      · cases hw; rfl
      · exact hbv hb w' g' vis hw
    · intro hd w' g' vis hw; simp [updW] at hw; split at hw
      · exact False.elim (hde hd w g false isAct)
      · exact hde hd w' g' vis hw
  | validateOpenBuf w want f isBuf live open_ prom same =>
    have hnb : s.barrierDone = false := by
      cases hb : s.barrierDone with
      | false => rfl
      | true => have := hbc hb; rw [open_] at this; cases this
    have hnd : s.drained = false := by
      cases hd : s.drained with
      | false => rfl
      | true => have := (hdr hd).1; rw [open_] at this; cases this
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw; exact ⟨same.symm, by rw [live]; simp, prom⟩
      · exact hac w' g vis hw
    · intro hb; simp [hnb] at hb
    · intro hd; simp [hnd] at hd
  | validateOpenVis w want f isVis live open_ prom same =>
    have hnb : s.barrierDone = false := by
      cases hb : s.barrierDone with
      | false => rfl
      | true => have := hbc hb; rw [open_] at this; cases this
    have hnd : s.drained = false := by
      cases hd : s.drained with
      | false => rfl
      | true => have := (hdr hd).1; rw [open_] at this; cases this
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw; exact ⟨same.symm, by rw [live]; simp, prom⟩
      · exact hac w' g vis hw
    · intro hb; simp [hnb] at hb
    · intro hd; simp [hnd] at hd
  | validateStale w want isPend bad =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hac w' g vis hw
    · intro hb w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hbv hb w' g vis hw
    · intro hd w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hde hd w' g vis hw
  | rejectClear w isRej =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hac w' g vis hw
    · intro hb w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hbv hb w' g vis hw
    · intro hd w' g vis hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hde hd w' g vis hw
  | unpin w g vis isAct =>
    refine ⟨hmb, hcl, hbc, hdr, ?_, ?_, ?_, hfr, hon⟩
    · intro w' g' vis' hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hac w' g' vis' hw
    · intro hb w' g' vis' hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hbv hb w' g' vis' hw
    · intro hd w' g' vis' hw; simp [updW] at hw; split at hw
      · cases hw
      · exact hde hd w' g' vis' hw
  | take f live open_ =>
    refine ⟨hmb, fun _ => by rw [live]; simp, by simp, ?_, hac, by simp, ?_, hfr, hon⟩
    · intro hd; cases hp : s.promoted with
      | false => exact ⟨rfl, Or.inl rfl⟩
      | true => simp [hp] at hd
    · intro hd w g vis hw
      cases hp : s.promoted with
      | false => have := (hac w g vis hw).2.2; rw [hp] at this; cases this
      | true => simp [hp] at hd
  | membarrier en cl prom =>
    refine ⟨hmb, hcl, fun _ => cl, fun _ => ⟨cl, Or.inr rfl⟩, ?_, ?_, ?_, hfr, hon⟩
    · intro w g vis hw; dsimp at hw
      cases hsw : s.workers w with
      | idle => rw [hsw] at hw; cases hw
      | buffered _ => rw [hsw] at hw; cases hw
      | visible _ => rw [hsw] at hw; cases hw
      | rejected => rw [hsw] at hw; cases hw
      | active g0 v0 =>
        rw [hsw] at hw; simp [flushWorker] at hw
        exact hw.1 ▸ hac w g0 v0 hsw
    · intro _ w g vis hw; dsimp at hw
      cases hsw : s.workers w with
      | idle => rw [hsw] at hw; cases hw
      | buffered _ => rw [hsw] at hw; cases hw
      | visible _ => rw [hsw] at hw; cases hw
      | rejected => rw [hsw] at hw; cases hw
      | active g0 v0 =>
        rw [hsw] at hw; simp [flushWorker] at hw; exact hw.2.symm.symm
    · intro hd w g vis hw; dsimp at hw
      cases hsw : s.workers w with
      | idle => rw [hsw] at hw; cases hw
      | buffered _ => rw [hsw] at hw; cases hw
      | visible _ => rw [hsw] at hw; cases hw
      | rejected => rw [hsw] at hw; cases hw
      | active g0 v0 => exact hde hd w g0 v0 hsw
  | drain cl bar noneVis =>
    have hb : s.barrierDone = true := by
      cases bar with
      | inl h => rw [hmb] at h; cases h
      | inr h => exact h
    refine ⟨hmb, hcl, hbc, fun _ => ⟨cl, Or.inr hb⟩, hac, hbv, ?_, hfr, hon⟩
    intro _ w g vis hw
    have hg : g = s.gen := (hac w g vis hw).1
    have hv : vis = true := hbv hb w g vis hw
    subst hv
    have hvis : isVisiblePin (s.workers w) s.gen := by rw [hw]; exact hg
    exact noneVis w hvis
  | finalClose f live cl dr =>
    refine ⟨hmb, by simp, by simp, by simp, ?_, by simp, by simp, by simp, ?_⟩
    · intro w g vis hw; exact False.elim (hde dr w g vis hw)
    · exact List.nodup_cons.mpr ⟨hfr f live, hon⟩

/-- Every reachable state of the membarrier hazard-pin protocol satisfies current-gen
    pinning, promotion monotonicity, post-barrier visibility, post-drain emptiness,
    and single-close safety. -/
theorem handlePin_reachable_inv {s : State} (hs : Reachable true s) : Inv s := by
  induction hs with
  | init =>
    refine ⟨rfl, by simp, by simp, by simp, ?_, by simp, by simp, by simp, .nil⟩
    intro w g vis hw; cases hw
  | next _ st ih => exact step_inv ih st

/-- Every active hazard pin always names the slot's current generation, a promoted handle,
    and a live, unclosed fd. -/
theorem handlePin_active_is_current {s : State} (hs : Reachable true s) {w g : Nat} {vis : Bool}
    (hact : s.workers w = .active g vis) :
    g = s.gen ∧ s.promoted = true ∧ ∃ f, s.fd = some f ∧ f.token ∉ s.closedFds := by
  have hi := handlePin_reachable_inv hs
  have ⟨hg, hne, hpr⟩ := hi.activeCur w g vis hact
  cases hfd : s.fd with
  | none => exact False.elim (hne hfd)
  | some f => exact ⟨hg, hpr, f, rfl, hi.fresh f hfd⟩

/-- Final close fires only when zero workers hold an active hazard pin on the slot. -/
theorem handlePin_close_only_unpinned {s t : State} (hs : Reachable true s) (st : Step s t)
    (closes : t.closedFds ≠ s.closedFds) :
    (∀ w, ¬ isActivePin (s.workers w)) ∧ (∀ w, ¬ isActivePin (t.workers w)) ∧ t.fd = none := by
  have hi := handlePin_reachable_inv hs
  cases st with
  | finalClose f live cl dr =>
    refine ⟨?_, ?_, rfl⟩
    · intro w ha
      cases hw : s.workers w with
      | active g vis => exact hi.drainEmpty dr w g vis hw
      | idle => rw [hw] at ha; exact ha
      | buffered _ => rw [hw] at ha; exact ha
      | visible _ => rw [hw] at ha; exact ha
      | rejected => rw [hw] at ha; exact ha
    · intro w ha
      cases hw : s.workers w with
      | active g vis => exact hi.drainEmpty dr w g vis hw
      | idle => rw [hw] at ha; exact ha
      | buffered _ => rw [hw] at ha; exact ha
      | visible _ => rw [hw] at ha; exact ha
      | rejected => rw [hw] at ha; exact ha
  | _ => exact False.elim (closes rfl)

/-- Unpromoted fast-close safety: when `promoted = false` (short-lived connections, listeners, UDP),
    no worker can hold an active hazard pin, so `take` marks `drained = true` and `finalClose`
    closes the descriptor safely without issuing `sys_membarrier`. -/
theorem handlePin_unpromoted_fast_close_safe :
    ∃ s, Reachable true s ∧ s.promoted = false ∧ s.barrierDone = false ∧
      1 ∈ s.closedFds ∧ s.fd = none ∧ (∀ w, ¬ isActivePin (s.workers w)) := by
  let f1 : Handle.Fd := ⟨1, 7⟩
  have r1 := Reachable.next .init (.publish { useMembarrier := true } f1 rfl rfl (by simp))
  have r2 := Reachable.next r1 (.take _ f1 rfl rfl)
  have r3 := Reachable.next r2 (.finalClose _ f1 rfl rfl rfl)
  exact ⟨_, r3, rfl, rfl, by simp [f1], rfl, fun _ h => h⟩

/-- Non-vacuity witness: a promoted handle's store-buffered pin races with `take`, `membarrier`
    makes it visible so `drain` must wait for `unpin`, and `finalClose` then closes `f1`. -/
theorem handlePin_protocol_cycle_reachable :
    ∃ s, Reachable true s ∧ 1 ∈ s.closedFds ∧ s.fd = none := by
  let f1 : Handle.Fd := ⟨1, 7⟩
  have r1 := Reachable.next .init (.publish { useMembarrier := true } f1 rfl rfl (by simp))
  have r2 := Reachable.next r1 (.promote _ f1 rfl rfl)
  have r3 := Reachable.next r2 (.pinStore _ 0 (Handle.nextGen 0) rfl)
  have r4 := Reachable.next r3 (.validateOpenBuf _ 0 (Handle.nextGen 0) f1 (by simp [updW]) rfl rfl rfl rfl)
  have r5 := Reachable.next r4 (.take _ f1 rfl rfl)
  have r6 := Reachable.next r5 (.membarrier _ rfl rfl rfl)
  have r7 := Reachable.next r6 (.unpin _ 0 (Handle.nextGen 0) true (by simp [flushWorker, updW]))
  have r8 := Reachable.next r7 (.drain _ rfl (Or.inr rfl) (by
    intro w
    by_cases hw : w = 0
    · subst hw; simp [updW, isVisiblePin]
    · simp [updW, hw, flushWorker, isVisiblePin]))
  have r9 := Reachable.next r8 (.finalClose _ f1 rfl rfl rfl)
  exact ⟨_, r9, by simp [f1], rfl⟩

/-- Negative control: without `sys_membarrier` on a promoted handle, a store-buffered active pin
    is invisible to `drain`, reaching a concrete use-after-close state where worker 0 still holds
    an active pin after `finalClose` already closed the descriptor. -/
theorem handlePin_no_membarrier_use_after_close :
    ∃ s, Reachable false s ∧ isActivePin (s.workers 0) ∧ s.fd = none ∧ 1 ∈ s.closedFds := by
  let f1 : Handle.Fd := ⟨1, 7⟩
  have r1 := Reachable.next .init (.publish { useMembarrier := false } f1 rfl rfl (by simp))
  have r2 := Reachable.next r1 (.promote _ f1 rfl rfl)
  have r3 := Reachable.next r2 (.pinStore _ 0 (Handle.nextGen 0) rfl)
  have r4 := Reachable.next r3 (.validateOpenBuf _ 0 (Handle.nextGen 0) f1 (by simp [updW]) rfl rfl rfl rfl)
  have r5 := Reachable.next r4 (.take _ f1 rfl rfl)
  have r6 := Reachable.next r5 (.drain _ rfl (Or.inl rfl) (by
    intro w
    by_cases hw : w = 0
    · subst hw; simp [updW, isVisiblePin]
    · simp [updW, hw, isVisiblePin]))
  have r7 := Reachable.next r6 (.finalClose _ f1 rfl rfl rfl)
  exact ⟨_, r7, by simp [updW, isActivePin], rfl, by simp [f1]⟩

end HandlePin

end AcrProtocols
