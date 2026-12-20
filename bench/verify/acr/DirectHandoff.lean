/- Wave 6 ACR direct handoff, immediate slot, kill-under-mlk, destination cache,
   and multishot io_uring formal verification models for the Alien Concurrent
   Runtime (ACR). Dependency-free Lean 4 (core only, no Lake, no Mathlib).

   What is proved (0 sorry, 0 axiom, 0 admit, 0 native_decide):
   1. `DekkerRunnext` (lock-free `w+80` runnext publish vs idle-worker sleep,
      `src/xa_acr_runtime.aln:1843-1864, 2341-2381, 3065-3157`):
      - `dekker_no_stranded_actor`: after Sender S publishes `A` into `W0.runnext`
        via `xchg` (full StoreLoad barrier) and then reads `nappers` and `sleepers`
        (fast path) or `sleepers` then `nappers` (slow locked path), and idle
        worker W1 splits sleep entry into two atomic RMWs (`xadd(sleepers, +1)`
        with fence, leaving an intermediate state counted in both `nappers` and
        `sleepers`, then `xadd(nappers, -1)`) before `rt_acr_peer_runnext_locked`,
        and background nappers may both join and depart (`extraNappers` draining
        down to `0` with the last napper probing `peer_runnext` and signaling),
        it is impossible for `A` to sit stranded in `W0.runnext` while W1 sleeps
        unnotified with no active napper remaining.
      - `broken_no_fence_counterexample`: constructive counterexample showing that
        reading `nappers`/`sleepers` before `W0.runnext` becomes visible (the
        pre-fix Wave 6 H1 bug) reaches a deadlocked stranded state.
   2. `DirectSlot` (direct immediate delivery slot `TC+122960`,
      `src/xa_acr_runtime.aln:2325-2381, 2472-2521, 5047-5110`):
      - `direct_slot_fifo_equivalence`: the abstraction
        `toList s = directSlot.toList ++ queue` commutes with every enqueue
        (direct-slot fast path and normal queue push) and every dequeue (draining
        `directSlot` before `queue`), preserving exact FIFO order.
      - `direct_slot_gc_safe`: every value placed in `directSlot` is an immediate
        word (`isImmediate = true`), never a heap pointer needing GC root scanning.
      - `direct_slot_exact_mbox_bound`: accounting for an occupied `directSlot`
        when `tot + 1 >= cap` preserves `(toList s).length <= cap` across all
        transitions (never `cap + 1`).
   3. `KillAndDestCache` (kill-under-`mlk` liveness & per-actor destination cache,
      `src/xa_acr_runtime.aln:2761-2776, 3255-3262, 4680-4711, 5054-5102` and
      `src/xa_acr_links.aln:112-169`):
      - `kill_under_mlk_no_lost_kill`: under `mlk` serialization, once
        `rt_acr_otp_force_exit` completes, the receiver can never remain parked
        with `killFlag = 2`.
      - `dest_cache_refcount_conservation`: across per-actor cache hits, worker
        cache hits, misses/swaps, self-sends, TC detach, and actor reap/transfer,
        each target actor's refcount equals the exact count of active cache pins
        (0 leaks, 0 double-releases / UAF).
   4. `ReactorUring` (multishot `io_uring` 43-bit per-ring generation tokens,
      owner check, closing bit `2097152`, and live `io_uring -> epoll` migration,
      `rt_acr_uring_watch_locked` (`src/xa_acr_reactor_uring.aln:690-701`),
      `rt_acr_uring_migrate_locked` (`:756`), `rt_acr_uring_harvest_locked`
      (`:798`), `rt_acr_reactor_del_fd` (`src/xa_acr_reactor_core.aln:656`),
      `rt_acr_tcp_read` (`src/xa_acr_reactor_net.aln:965`)):
      - `mkToken_bounded_inj` & `reachable_tokens_bounded`: explicit bounds
        (`gen < 2^43`, the Wave 11C cap shared by `rt_acr_uring_watch_locked`
        at `src/xa_acr_reactor_uring.aln:701` and `rt_acr_upb_token_locked` at
        `src/xa_acr_uring_pbuf.aln:1264`; `fd < 2^17 - 1`, covering
        `fd < 65536 < 2^18`), proving `mkToken gen fd < 2^60 < 2^61 < 2^64`
        (`mkToken_lt_2pow60`: bits 60..62 stay clear for the four completion
        kind tags `4..7` and bit 63 for the `~id` cancel tokens), injectivity on
        bounded pairs, and that every reachable `watchToken` stays strictly below
        `2^60` (`reachable_tokens_below_kind_tags`).
      - `stale_cqe_rejected_on_rehome_or_reuse`: `delFd` preserves the slot's
        generation and clears `owner`/`watchToken` while generation advances only
        per-ring in `rt_acr_uring_watch_locked`; CQE dispatch checks both
        `slot.owner == some ring` and `slot.watchToken == some tok`, rejecting
        stale CQEs from an old ring or an old generation on the same ring.
      - `close_then_zero_read_is_closed`: `markClosing` sets bit `2097152` in
        `slotWord`, directly forcing `classifyRead 0 slotWord = .closed` while
        an open slot maps 0-byte read to `.eof`.
      - `migration_no_dropped_waiters`, `migration_clears_uring_waiters`, and
        `migration_deadline_preservation`: genuine per-waiter recursive/loop
        migration (`migrateWaiters`, matching `rt_acr_uring_migrate_locked`)
        over the shard waiter list and timer heap, wired into
        `ReactorStep.migrateToEpoll`, proving zero dropped waiters, zero
        remaining `uring` waiters, and exact deadline preservation in both the
        waiter list and timer heap.

   Model assumptions (honest scope): steps are atomic under sequential
   consistency (the source's `xchg`, `xadd`, `load-acq`, `store-rel`, and
   spinlocks are assumed to provide this; weak-memory reordering is not modeled
   generally, and the pre-fix StoreLoad reordering bug is modeled explicitly in
   `broken_no_fence_counterexample`). This is a hand-written abstraction, not a
   mechanically extracted refinement proof of the compiler or runtime. -/
namespace DirectHandoff

/-- Pointwise update of a total map. -/
def upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) : α → β :=
  fun x => if x = a then v else f x

@[simp] theorem upd_same {α β : Type} [DecidableEq α] (f : α → β) (a : α) (v : β) :
    upd f a v a = v := by simp [upd]

@[simp] theorem upd_other {α β : Type} [DecidableEq α] (f : α → β) {a x : α} (v : β)
    (h : x ≠ a) : upd f a v x = f x := by simp [upd, h]

/-! =========================================================================
    Pillar 1: Bidirectional Dekker StoreLoad Soundness of `w+80` (`runnext`)
    ========================================================================= -/
namespace DekkerRunnext

/-- Program counter for Sender S on worker W0 (`rt_acr_deliver_msg`).
    Models both the lock-free fast path (`sReadNappers` then `sReadSleepers`,
    `src/xa_acr_runtime.aln:2370-2377`) and the slow locked path
    (`sReadSleepersFirst` then `sReadNappersSecond`). -/
inductive SenderPC where
  | init
  | published
  | readNappers (n : Nat)
  | readSleepersFirst (sl : Nat)
  | done
  deriving DecidableEq, Repr

/-- Program counter for idle worker W1 (`rt_acr_worker_entry`,
    `src/xa_acr_runtime.aln:3065-3105`).
    `nappingAndSleeper` is the real two-RMW intermediate state after
    `xadd(sleepers, +1) + fence` (`:3065-3066`) and before
    `xadd(nappers, -1)` (`:3102`), counted in BOTH `nappers` and `sleepers`. -/
inductive WorkerPC where
  | napping
  | preSleep
  | nappingAndSleeper
  | enteringSleep
  | checked (obs : Option Nat)
  | sleeping
  | awake
  deriving DecidableEq, Repr

/-- Multi-worker state machine with background nappers (`extraNappers`, which
    can both join and depart down to `0`) and background sleepers (`extraSleepers`). -/
structure State where
  runnext : Option Nat
  sPC : SenderPC
  w1PC : WorkerPC
  extraNappers : Nat
  extraSleepers : Nat
  wakeSignaled : Bool
  deriving DecidableEq, Repr

/-- Total `acr_idle_nappers` observed by `load-acq`. -/
def State.nappers (s : State) : Nat :=
  (match s.w1PC with
   | .napping | .nappingAndSleeper => 1
   | _ => 0) + s.extraNappers

/-- Total `acr_idle_sleepers` observed by `load-acq`. -/
def State.sleepers (s : State) : Nat :=
  (match s.w1PC with
   | .nappingAndSleeper | .enteringSleep | .checked _ | .sleeping => 1
   | _ => 0) + s.extraSleepers

/-- Initial state before Sender S publishes actor `a` into `W0.runnext`. -/
def Init (s : State) : Prop :=
  s.runnext = none ∧
  s.sPC = .init ∧
  (s.w1PC = .napping ∨ s.w1PC = .preSleep) ∧
  s.wakeSignaled = false

/-- Atomic steps matching the fenced `xchg` / `xadd` / `load-acq` ordering in
    `src/xa_acr_runtime.aln:2341-2381`, `:3065-3103`, `:3151-3157`, and
    `rt_acr_peer_runnext_locked:1849`. -/
inductive Step (a : Nat) : State → State → Prop where
  /-- Sender publishes `W0.runnext := some a` via `xchg` (full StoreLoad fence). -/
  | sPublish (s : State) (hs : s.sPC = .init) :
      Step a s { s with runnext := some a, sPC := .published }
  /-- Fast path (`:2370-2377`): read `nappers` first, then `sleepers`. -/
  | sReadNappers (s : State) (hs : s.sPC = .published) :
      Step a s { s with sPC := .readNappers s.nappers }
  | sReadSleepers (s : State) (n : Nat) (hs : s.sPC = .readNappers n) :
      Step a s { s with
        sPC := .done
        wakeSignaled := s.wakeSignaled || (decide (n = 0) && decide (s.sleepers > 0)) }
  /-- Slow locked path: read `sleepers` first under `w.lock`, then `nappers`. -/
  | sReadSleepersFirst (s : State) (hs : s.sPC = .published) :
      Step a s { s with sPC := .readSleepersFirst s.sleepers }
  | sReadNappersSecond (s : State) (sl : Nat) (hs : s.sPC = .readSleepersFirst sl) :
      Step a s { s with
        sPC := .done
        wakeSignaled := s.wakeSignaled || (decide (s.nappers = 0) && decide (sl > 0)) }
  /-- W1 split RMW step 1 (`:3065-3066`): `xadd(sleepers, +1) + fence` while still
      counted in `nappers` (intermediate state counted in BOTH `nappers` and `sleepers`). -/
  | w1IncSleepers (s : State) (hw : s.w1PC = .napping) :
      Step a s { s with w1PC := .nappingAndSleeper }
  /-- W1 split RMW step 2 (`:3102`): `xadd(nappers, -1)` (full barrier) before probing `runnext`. -/
  | w1DecNappers (s : State) (hw : s.w1PC = .nappingAndSleeper) :
      Step a s { s with w1PC := .enteringSleep }
  /-- W1 non-probing path (`:3065-3066`): `xadd(sleepers, +1) + fence` from `preSleep`. -/
  | w1PreIncSleepers (s : State) (hw : s.w1PC = .preSleep) :
      Step a s { s with w1PC := .enteringSleep }
  /-- W1 probes `rt_acr_peer_runnext_locked` (`:3103`). -/
  | w1ProbeRunnext (s : State) (hw : s.w1PC = .enteringSleep) :
      Step a s { s with w1PC := .checked s.runnext }
  /-- W1 commits to unbounded sleep after observing `runnext = none`. -/
  | w1EnterSleep (s : State) (hw : s.w1PC = .checked none) :
      Step a s { s with w1PC := .sleeping }
  /-- W1 aborts sleep after observing `runnext = some x`. -/
  | w1AbortSleep (s : State) (x : Nat) (hw : s.w1PC = .checked (some x)) :
      Step a s { s with w1PC := .awake }
  /-- W1 wakes from unbounded sleep on `wakeSignaled = true`. -/
  | w1Wake (s : State) (hw : s.w1PC = .sleeping) (hsig : s.wakeSignaled = true) :
      Step a s { s with w1PC := .awake }
  /-- Background napper joins `acr_idle_nappers`. -/
  | extraNapperJoin (s : State) :
      Step a s { s with extraNappers := s.extraNappers + 1 }
  /-- Background napper leaves nap to run an actor (`src/xa_acr_runtime.aln:3151-3157`):
      when `xadd(nappers, -1)` sees `old = 1` (`s.nappers = 1`), checks `sleepers > 0`
      and `rt_acr_peer_runnext_locked` (`s.runnext.isSome`), signaling a sleeper if so. -/
  | extraNapperLeaveToRun (s : State) (hn : s.extraNappers > 0) :
      Step a s { s with
        extraNappers := s.extraNappers - 1
        wakeSignaled := s.wakeSignaled ||
          (decide (s.nappers = 1) && decide (s.sleepers > 0) && s.runnext.isSome) }
  /-- Background napper leaves nap to enter unbounded sleep (`:3097-3103`):
      increments `sleepers`, decrements `nappers`, and probes `peer_runnext`;
      commits to unbounded sleep only when `runnext = none` (otherwise stays probing). -/
  | extraNapperLeaveToSleep (s : State) (hn : s.extraNappers > 0) (hrn : s.runnext = none) :
      Step a s { s with
        extraNappers := s.extraNappers - 1
        extraSleepers := s.extraSleepers + 1 }
  /-- Background sleeper joins `acr_idle_sleepers`. -/
  | extraSleeperJoin (s : State) :
      Step a s { s with extraSleepers := s.extraSleepers + 1 }

inductive Reachable (a : Nat) : State → Prop where
  | init (s : State) (h : Init s) : Reachable a s
  | step (s t : State) (hr : Reachable a s) (hst : Step a s t) : Reachable a t

/-- Inductive Dekker invariant:
    1. Once S has published (`sPC ≠ .init`), `runnext = some a`.
    2. If W1 already observed `none` (`checked none` or `sleeping`), then either
       S has not yet published, or S has published and will observe W1 in
       `sleepers` / `nappers = 0` (on either the fast or slow read order), or
       `extraNappers > 0` (whose last departing napper will signal), or
       `wakeSignaled = true`. -/
structure Inv (a : Nat) (s : State) : Prop where
  pubImpliesSome : s.sPC ≠ .init → s.runnext = some a
  noneObsSafe :
    (s.w1PC = .checked none ∨ s.w1PC = .sleeping) →
    (s.sPC = .init) ∨
    (s.sPC = .published) ∨
    (∃ n, s.sPC = .readNappers n ∧ (n = 0 ∨ s.extraNappers > 0 ∨ s.wakeSignaled = true)) ∨
    (∃ sl, s.sPC = .readSleepersFirst sl ∧ (sl > 0 ∨ s.extraNappers > 0 ∨ s.wakeSignaled = true)) ∨
    (s.sPC = .done ∧ (s.wakeSignaled = true ∨ s.extraNappers > 0))

theorem init_inv {a : Nat} {s : State} (h : Init s) : Inv a s := by
  obtain ⟨_, hspc, hwpc, _⟩ := h
  refine ⟨?_, ?_⟩
  · intro hne; exact absurd hspc hne
  · intro hbad
    rcases hwpc with hw | hw <;> rcases hbad with h1 | h1 <;> rw [hw] at h1 <;> cases h1

theorem step_inv {a : Nat} {s s' : State} (hi : Inv a s) (hst : Step a s s') : Inv a s' := by
  cases hst with
  | sPublish hs =>
    refine ⟨fun _ => rfl, ?_⟩
    intro _
    exact Or.inr (Or.inl rfl)
  | sReadNappers hs =>
    refine ⟨fun _ => hi.pubImpliesSome (by rw [hs]; intro h; cases h), ?_⟩
    intro hbad
    dsimp at hbad
    refine Or.inr (Or.inr (Or.inl ⟨s.nappers, rfl, ?_⟩))
    have hnapEq : s.nappers = s.extraNappers := by
      rcases hbad with h | h <;> simp [State.nappers, h]
    by_cases he : s.extraNappers = 0
    · left; rw [hnapEq, he]
    · right; left; dsimp; omega
  | sReadSleepers n hs =>
    refine ⟨fun _ => hi.pubImpliesSome (by rw [hs]; intro h; cases h), ?_⟩
    intro hbad
    dsimp at hbad
    refine Or.inr (Or.inr (Or.inr (Or.inr ⟨rfl, ?_⟩)))
    have hsl : s.sleepers > 0 := by
      rcases hbad with h | h <;> simp [State.sleepers, h] <;> omega
    rcases hi.noneObsSafe hbad with h0 | h1 | ⟨m, hm, hmn⟩ | ⟨_, hsf, _⟩ | ⟨hd, _⟩
    · rw [hs] at h0; cases h0
    · rw [hs] at h1; cases h1
    · rw [hs] at hm; injection hm with hnm; subst hnm
      rcases hmn with rfl | hex | hsig
      · left; simp [hsl]
      · right; exact hex
      · left; simp [hsig]
    · rw [hs] at hsf; cases hsf
    · rw [hs] at hd; cases hd
  | sReadSleepersFirst hs =>
    refine ⟨fun _ => hi.pubImpliesSome (by rw [hs]; intro h; cases h), ?_⟩
    intro hbad
    dsimp at hbad
    have hsl : s.sleepers > 0 := by
      rcases hbad with h | h <;> simp [State.sleepers, h] <;> omega
    exact Or.inr (Or.inr (Or.inr (Or.inl ⟨s.sleepers, rfl, Or.inl hsl⟩)))
  | sReadNappersSecond sl hs =>
    refine ⟨fun _ => hi.pubImpliesSome (by rw [hs]; intro h; cases h), ?_⟩
    intro hbad
    dsimp at hbad
    refine Or.inr (Or.inr (Or.inr (Or.inr ⟨rfl, ?_⟩)))
    have hnapEq : s.nappers = s.extraNappers := by
      rcases hbad with h | h <;> simp [State.nappers, h]
    rcases hi.noneObsSafe hbad with h0 | h1 | ⟨_, hm, _⟩ | ⟨sl', hsf, hsl'⟩ | ⟨hd, _⟩
    · rw [hs] at h0; cases h0
    · rw [hs] at h1; cases h1
    · rw [hs] at hm; cases hm
    · rw [hs] at hsf; injection hsf with heq; subst heq
      rcases hsl' with hpos | hex | hsig
      · by_cases he : s.extraNappers = 0
        · left; simp [hnapEq, he, hpos]
        · right; dsimp; omega
      · right; exact hex
      · left; simp [hsig]
    · rw [hs] at hd; cases hd
  | w1IncSleepers hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad; dsimp at hbad; rcases hbad with h | h <;> cases h
  | w1DecNappers hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad; dsimp at hbad; rcases hbad with h | h <;> cases h
  | w1PreIncSleepers hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad; dsimp at hbad; rcases hbad with h | h <;> cases h
  | w1ProbeRunnext hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad
    dsimp at hbad
    rcases hbad with h | h
    · injection h with hrn
      have hinit : s.sPC = .init := by
        by_cases hne : s.sPC = .init
        · exact hne
        · have := hi.pubImpliesSome hne
          rw [hrn] at this; cases this
      exact Or.inl hinit
    · cases h
  | w1EnterSleep hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro _
    exact hi.noneObsSafe (Or.inl hw)
  | w1AbortSleep x hw =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad; dsimp at hbad; rcases hbad with h | h <;> cases h
  | w1Wake hw hsig =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad; dsimp at hbad; rcases hbad with h | h <;> cases h
  | extraNapperJoin =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad
    dsimp at hbad
    rcases hi.noneObsSafe hbad with h0 | h1 | ⟨n, hn, _⟩ | ⟨sl, hsf, _⟩ | ⟨hd, _⟩
    · exact Or.inl h0
    · exact Or.inr (Or.inl h1)
    · exact Or.inr (Or.inr (Or.inl ⟨n, hn, Or.inr (Or.inl (Nat.succ_pos _))⟩))
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨sl, hsf, Or.inr (Or.inl (Nat.succ_pos _))⟩)))
    · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨hd, Or.inr (Nat.succ_pos _)⟩)))
  | extraNapperLeaveToRun hn =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad
    dsimp at hbad
    have hnapEq : s.nappers = s.extraNappers := by
      rcases hbad with h | h <;> simp [State.nappers, h]
    have hsl : s.sleepers > 0 := by
      rcases hbad with h | h <;> simp [State.sleepers, h] <;> omega
    rcases hi.noneObsSafe hbad with h0 | h1 | ⟨n, hpc, hmn⟩ | ⟨sl, hpc, hsl'⟩ | ⟨hd, hor⟩
    · exact Or.inl h0
    · exact Or.inr (Or.inl h1)
    · refine Or.inr (Or.inr (Or.inl ⟨n, hpc, ?_⟩))
      rcases hmn with rfl | _ | hsig
      · exact Or.inl rfl
      · by_cases h1n : s.extraNappers = 1
        · right; right
          have hrn : s.runnext = some a := hi.pubImpliesSome (by rw [hpc]; intro hc; cases hc)
          simp [hnapEq, h1n, hsl, hrn]
        · right; left; dsimp; omega
      · right; right; simp [hsig]
    · refine Or.inr (Or.inr (Or.inr (Or.inl ⟨sl, hpc, ?_⟩)))
      rcases hsl' with hpos | _ | hsig
      · exact Or.inl hpos
      · by_cases h1n : s.extraNappers = 1
        · right; right
          have hrn : s.runnext = some a := hi.pubImpliesSome (by rw [hpc]; intro hc; cases hc)
          simp [hnapEq, h1n, hsl, hrn]
        · right; left; dsimp; omega
      · right; right; simp [hsig]
    · refine Or.inr (Or.inr (Or.inr (Or.inr ⟨hd, ?_⟩)))
      rcases hor with hsig | _
      · left; simp [hsig]
      · by_cases h1n : s.extraNappers = 1
        · left
          have hrn : s.runnext = some a := hi.pubImpliesSome (by rw [hd]; intro hc; cases hc)
          simp [hnapEq, h1n, hsl, hrn]
        · right; dsimp; omega
  | extraNapperLeaveToSleep hn hrn =>
    refine ⟨hi.pubImpliesSome, ?_⟩
    intro hbad
    have hinit : s.sPC = .init := by
      by_cases hne : s.sPC = .init
      · exact hne
      · have := hi.pubImpliesSome hne
        rw [hrn] at this; cases this
    exact Or.inl hinit
  | extraSleeperJoin =>
    exact ⟨hi.pubImpliesSome, hi.noneObsSafe⟩

theorem reachable_inv {a : Nat} {s : State} (hr : Reachable a s) : Inv a s := by
  induction hr with
  | init _ h => exact init_inv h
  | step _ _ _ hst ih => exact step_inv ih hst

/-- Pillar 1 main theorem: in every reachable state after Sender S publishes `a`
    and finishes (on either the fast or slow path, including through the split
    two-RMW intermediate state and after `extraNappers` drains to `0`), W1
    cannot sleep unnotified with no remaining active napper. -/
theorem dekker_no_stranded_actor {a : Nat} {s : State} (hr : Reachable a s)
    (hs : s.sPC = .done) :
    s.w1PC ≠ .sleeping ∨ s.wakeSignaled = true ∨ s.extraNappers > 0 := by
  by_cases hw : s.w1PC = .sleeping
  · right
    have hi := reachable_inv hr
    rcases hi.noneObsSafe (Or.inr hw) with h0 | h1 | ⟨_, hm, _⟩ | ⟨_, hsf, _⟩ | ⟨_, hor⟩
    · rw [hs] at h0; cases h0
    · rw [hs] at h1; cases h1
    · rw [hs] at hm; cases hm
    · rw [hs] at hsf; cases hsf
    · exact hor
  · exact Or.inl hw

/-- Corollary when no other napper exists: if W1 sleeps after S finishes,
    `wakeSignaled = true` is guaranteed. -/
theorem dekker_zero_nappers_must_signal {a : Nat} {s : State} (hr : Reachable a s)
    (hs : s.sPC = .done) (hw : s.w1PC = .sleeping) (hn : s.extraNappers = 0) :
    s.wakeSignaled = true := by
  rcases dekker_no_stranded_actor hr hs with hne | hsig | hpos
  · exact absurd hw hne
  · exact hsig
  · omega

/-- Non-vacuity witness: three key Dekker races are reachable:
    1. Split two-RMW intermediate state (`nappingAndSleeper`, counted in both
       `nappers` and `sleepers`) where W1 probes `some a` and aborts sleep.
    2. W1 commits to sleep before S publishes, and S sets `wakeSignaled = true`.
    3. S skips signaling because `extraNappers = 1`, then `extraNappers` drains
       `1 -> 0` via `extraNapperLeaveToRun` and sets `wakeSignaled = true`. -/
theorem dekker_both_outcomes_reachable (a : Nat) :
    (∃ s, Reachable a s ∧ s.sPC = .done ∧ s.w1PC = .awake ∧ s.wakeSignaled = false) ∧
    (∃ s, Reachable a s ∧ s.sPC = .done ∧ s.w1PC = .sleeping ∧ s.wakeSignaled = true ∧ s.extraNappers = 0) ∧
    (∃ sMid sEnd, Reachable a sMid ∧ Step a sMid sEnd ∧
      sMid.sPC = .done ∧ sMid.w1PC = .sleeping ∧ sMid.wakeSignaled = false ∧ sMid.extraNappers = 1 ∧
      sEnd.extraNappers = 0 ∧ sEnd.wakeSignaled = true) := by
  refine ⟨?_, ?_, ?_⟩
  · let s0 : State := ⟨none, .init, .napping, 0, 0, false⟩
    let s1 : State := ⟨none, .init, .nappingAndSleeper, 0, 0, false⟩
    let s2 : State := ⟨some a, .published, .nappingAndSleeper, 0, 0, false⟩
    let s3 : State := ⟨some a, .readNappers 1, .nappingAndSleeper, 0, 0, false⟩
    let s4 : State := ⟨some a, .done, .nappingAndSleeper, 0, 0, false⟩
    let s5 : State := ⟨some a, .done, .enteringSleep, 0, 0, false⟩
    let s6 : State := ⟨some a, .done, .checked (some a), 0, 0, false⟩
    let s7 : State := ⟨some a, .done, .awake, 0, 0, false⟩
    have h0 : Reachable a s0 := .init s0 ⟨rfl, rfl, Or.inl rfl, rfl⟩
    have h1 : Reachable a s1 := .step s0 s1 h0 (.w1IncSleepers s0 rfl)
    have h2 : Reachable a s2 := .step s1 s2 h1 (.sPublish s1 rfl)
    have h3 : Reachable a s3 := .step s2 s3 h2 (.sReadNappers s2 rfl)
    have h4 : Reachable a s4 := .step s3 s4 h3 (.sReadSleepers s3 1 rfl)
    have h5 : Reachable a s5 := .step s4 s5 h4 (.w1DecNappers s4 rfl)
    have h6 : Reachable a s6 := .step s5 s6 h5 (.w1ProbeRunnext s5 rfl)
    have h7 : Reachable a s7 := .step s6 s7 h6 (.w1AbortSleep s6 a rfl)
    exact ⟨s7, h7, rfl, rfl, rfl⟩
  · let s0 : State := ⟨none, .init, .preSleep, 0, 0, false⟩
    let s1 : State := ⟨none, .init, .enteringSleep, 0, 0, false⟩
    let s2 : State := ⟨none, .init, .checked none, 0, 0, false⟩
    let s3 : State := ⟨none, .init, .sleeping, 0, 0, false⟩
    let s4 : State := ⟨some a, .published, .sleeping, 0, 0, false⟩
    let s5 : State := ⟨some a, .readNappers 0, .sleeping, 0, 0, false⟩
    let s6 : State := ⟨some a, .done, .sleeping, 0, 0, true⟩
    have h0 : Reachable a s0 := .init s0 ⟨rfl, rfl, Or.inr rfl, rfl⟩
    have h1 : Reachable a s1 := .step s0 s1 h0 (.w1PreIncSleepers s0 rfl)
    have h2 : Reachable a s2 := .step s1 s2 h1 (.w1ProbeRunnext s1 rfl)
    have h3 : Reachable a s3 := .step s2 s3 h2 (.w1EnterSleep s2 rfl)
    have h4 : Reachable a s4 := .step s3 s4 h3 (.sPublish s3 rfl)
    have h5 : Reachable a s5 := .step s4 s5 h4 (.sReadNappers s4 rfl)
    have h6 : Reachable a s6 := .step s5 s6 h5 (.sReadSleepers s5 0 rfl)
    exact ⟨s6, h6, rfl, rfl, rfl, rfl⟩
  · let s0 : State := ⟨none, .init, .preSleep, 1, 0, false⟩
    let s1 : State := ⟨none, .init, .enteringSleep, 1, 0, false⟩
    let s2 : State := ⟨none, .init, .checked none, 1, 0, false⟩
    let s3 : State := ⟨none, .init, .sleeping, 1, 0, false⟩
    let s4 : State := ⟨some a, .published, .sleeping, 1, 0, false⟩
    let s5 : State := ⟨some a, .readNappers 1, .sleeping, 1, 0, false⟩
    let s6 : State := ⟨some a, .done, .sleeping, 1, 0, false⟩
    let s7 : State := ⟨some a, .done, .sleeping, 0, 0, true⟩
    have h0 : Reachable a s0 := .init s0 ⟨rfl, rfl, Or.inr rfl, rfl⟩
    have h1 : Reachable a s1 := .step s0 s1 h0 (.w1PreIncSleepers s0 rfl)
    have h2 : Reachable a s2 := .step s1 s2 h1 (.w1ProbeRunnext s1 rfl)
    have h3 : Reachable a s3 := .step s2 s3 h2 (.w1EnterSleep s2 rfl)
    have h4 : Reachable a s4 := .step s3 s4 h3 (.sPublish s3 rfl)
    have h5 : Reachable a s5 := .step s4 s5 h4 (.sReadNappers s4 rfl)
    have h6 : Reachable a s6 := .step s5 s6 h5 (.sReadSleepers s5 1 rfl)
    have h7 : Step a s6 s7 := .extraNapperLeaveToRun s6 (by simp [s6])
    exact ⟨s6, s7, h6, h7, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- Negative control (pre-fix Wave 6 H1 bug): Sender S reads `nappers`/`sleepers`
    BEFORE publishing `W0.runnext` (or store-buffer reorders the write past the reads). -/
inductive BrokenSenderPC where
  | init
  | readBoth (n sl : Nat)
  | done
  deriving DecidableEq, Repr

structure BrokenState where
  runnext : Option Nat
  sPC : BrokenSenderPC
  w1PC : WorkerPC
  wakeSignaled : Bool
  deriving DecidableEq, Repr

def BrokenState.nappers (s : BrokenState) : Nat :=
  if s.w1PC = .napping then 1 else 0

def BrokenState.sleepers (s : BrokenState) : Nat :=
  match s.w1PC with
  | .enteringSleep | .checked _ | .sleeping => 1
  | _ => 0

inductive BrokenStep (a : Nat) : BrokenState → BrokenState → Prop where
  | sReadBeforePublish (s : BrokenState) (hs : s.sPC = .init) :
      BrokenStep a s { s with sPC := .readBoth s.nappers s.sleepers }
  | sPublishAfterRead (s : BrokenState) (n sl : Nat) (hs : s.sPC = .readBoth n sl) :
      BrokenStep a s { s with
        runnext := some a
        sPC := .done
        wakeSignaled := s.wakeSignaled || (decide (n = 0) && decide (sl > 0)) }
  | w1PreToSleep (s : BrokenState) (hw : s.w1PC = .preSleep) :
      BrokenStep a s { s with w1PC := .enteringSleep }
  | w1CheckRunnext (s : BrokenState) (hw : s.w1PC = .enteringSleep) :
      BrokenStep a s { s with w1PC := .checked s.runnext }
  | w1CommitSleep (s : BrokenState) (hw : s.w1PC = .checked none) :
      BrokenStep a s { s with w1PC := .sleeping }

inductive BrokenReachable (a : Nat) : BrokenState → Prop where
  | init : BrokenReachable a ⟨none, .init, .preSleep, false⟩
  | step (s t : BrokenState) (hr : BrokenReachable a s) (hst : BrokenStep a s t) :
      BrokenReachable a t

/-- Constructive counterexample: without the StoreLoad fence before reading
    `nappers`/`sleepers`, actor `a` is stranded in `W0.runnext` while W1 sleeps
    unnotified and `nappers = 0`. -/
theorem broken_no_fence_counterexample (a : Nat) :
    ∃ s, BrokenReachable a s ∧
         s.runnext = some a ∧
         s.sPC = .done ∧
         s.w1PC = .sleeping ∧
         s.wakeSignaled = false ∧
         s.nappers = 0 := by
  let s0 : BrokenState := ⟨none, .init, .preSleep, false⟩
  let s1 : BrokenState := ⟨none, .readBoth 0 0, .preSleep, false⟩
  let s2 : BrokenState := ⟨none, .readBoth 0 0, .enteringSleep, false⟩
  let s3 : BrokenState := ⟨none, .readBoth 0 0, .checked none, false⟩
  let s4 : BrokenState := ⟨none, .readBoth 0 0, .sleeping, false⟩
  let s5 : BrokenState := ⟨some a, .done, .sleeping, false⟩
  have h0 : BrokenReachable a s0 := .init
  have h1 : BrokenReachable a s1 := .step s0 s1 h0 (.sReadBeforePublish s0 rfl)
  have h2 : BrokenReachable a s2 := .step s1 s2 h1 (.w1PreToSleep s1 rfl)
  have h3 : BrokenReachable a s3 := .step s2 s3 h2 (.w1CheckRunnext s2 rfl)
  have h4 : BrokenReachable a s4 := .step s3 s4 h3 (.w1CommitSleep s3 rfl)
  have h5 : BrokenReachable a s5 := .step s4 s5 h4 (.sPublishAfterRead s4 0 0 rfl)
  exact ⟨s5, h5, rfl, rfl, rfl, rfl, rfl⟩

end DekkerRunnext

/-! =========================================================================
    Pillar 2: Direct Immediate Delivery Slot (`TC+122960`) FIFO, GC & Bound
    ========================================================================= -/
namespace DirectSlot

/-- Mailbox payload: either an ordinary immediate word (fixnum/boolean/symbol, tag != 2),
    a packed immediate lifecycle signal (`local_down`, tag 2), an ordinary
    wire/heap message (including cap-bounded user `exit-signal`), or a wire-encoded
    runtime lifecycle signal (linked trapped `EXIT`, remote `DOWN`, dead-pid `noproc`,
    `node_id != 0` local `DOWN`, `msg+16` bit 56). -/
inductive Msg where
  | immediate (tag : Nat)
  | signalImm (tag : Nat)
  | heapPtr (addr : Nat)
  | signalWire (addr : Nat)
  deriving DecidableEq, Repr

def Msg.isImmediate : Msg → Bool
  | .immediate _ => true
  | .signalImm _ => true
  | .heapPtr _ => false
  | .signalWire _ => false

def Msg.isSignal : Msg → Bool
  | .immediate _ => false
  | .signalImm _ => true
  | .heapPtr _ => false
  | .signalWire _ => true

/-- Runtime tag/flag encoding invariant enforced by `rt_acr_send` and `rt_acr_deliver_msg`:
    ordinary immediate words carry low 3-bit tags in `{0, 3, 6, 7}` (never `2`),
    packed `local_down` immediate signals carry tag `2`, and signal wire nodes set bit 56. -/
def Msg.validRuntimeEncoding : Msg → Bool
  | .immediate tag => decide (tag % 8 ≠ 2)
  | .signalImm tag => decide (tag % 8 = 2)
  | .heapPtr _ => true
  | .signalWire _ => true

/-- Receiver-side classification in `rt_acr_recv` and `rt_acr_recv_mbox_impl`:
    immediate words (`directSlot`, `act+200`, shared immediate pages) are classified by tag `2`;
    wire nodes are classified by `msg+16` bit 56. -/
def Msg.recvIsSignal : Msg → Bool
  | .immediate tag => decide (tag % 8 = 2)
  | .signalImm tag => decide (tag % 8 = 2)
  | .heapPtr _ => false
  | .signalWire _ => true

/-- Fail-closed delivery mode-5 guard in `rt_acr_deliver_msg`:
    whenever `is_sig != 0` (`(mode / 4) % 2 != 0`) and `imm != 0` (`mode % 4 != 0`),
    only mode 5 (`imm = 1`) with a tag-2 `local_down` word is admitted. -/
def deliverModeValid (mode wordTag : Nat) : Bool :=
  if (mode / 4) % 2 ≠ 0 ∧ mode % 4 ≠ 0 then
    decide (mode % 4 = 1 ∧ wordTag % 8 = 2)
  else true

/-- Count of ordinary (cap-bounded) application data messages in a list. -/
def dataCount (xs : List Msg) : Nat :=
  (xs.filter (fun m => !m.isSignal)).length

/-- Count of cap-exempt lifecycle signal messages (`EXIT`/`DOWN`) in a list. -/
def sigCount (xs : List Msg) : Nat :=
  (xs.filter Msg.isSignal).length

private theorem dataCount_cons (m : Msg) (xs : List Msg) :
    dataCount (m :: xs) = (if m.isSignal then 0 else 1) + dataCount xs := by
  cases hm : m.isSignal <;> simp [dataCount, hm] <;> omega

private theorem dataCount_append (xs ys : List Msg) :
    dataCount (xs ++ ys) = dataCount xs + dataCount ys := by
  simp [dataCount, List.filter_append]

private theorem sigCount_append (xs ys : List Msg) :
    sigCount (xs ++ ys) = sigCount xs + sigCount ys := by
  simp [sigCount, List.filter_append]

private theorem dataCount_singleton (m : Msg) :
    dataCount [m] = if m.isSignal then 0 else 1 := by
  cases m <;> rfl

private theorem sigCount_singleton (m : Msg) :
    sigCount [m] = if m.isSignal then 1 else 0 := by
  cases m <;> rfl

private theorem length_eq_data_plus_sig (xs : List Msg) :
    xs.length = dataCount xs + sigCount xs := by
  induction xs with
  | nil => rfl
  | cons m rest ih =>
    cases hm : m.isSignal <;> simp [dataCount, sigCount, hm] at ih ⊢ <;> omega

/-- Actor mailbox state matching `rt_acr_deliver_msg` and `rt_acr_recv`. -/
structure State where
  directSlot : Option Msg
  queue : List Msg
  cap : Nat
  tcAttached : Bool
  parkedUntimed : Bool
  deriving DecidableEq, Repr

/-- Abstract FIFO message sequence represented by the mailbox. -/
def toList (s : State) : List Msg :=
  (match s.directSlot with
   | some m => [m]
   | none => []) ++ s.queue

/-- Lazy `MAX_MBOX` occupancy check from `src/xa_acr_runtime_sched.aln`:
    counts only ordinary data messages (`act+168 & 0xFFFFFFFF`), and only loads
    `btc+122960` when `tot + 1 >= cap`, ignoring tag-2 `local_down` signals. -/
def runtimeHasRoom (s : State) : Bool :=
  let tot := dataCount s.queue
  if tot + 1 < s.cap then true
  else
    let dlen := match s.directSlot with
      | some m => if m.isSignal then 0 else 1
      | none => 0
    decide (tot + dlen < s.cap)

/-- Exact equivalence between the lazy runtime check and `dataCount (toList s) < s.cap`. -/
theorem runtimeHasRoom_iff_exact (s : State) :
    runtimeHasRoom s = true ↔ dataCount (toList s) < s.cap := by
  cases hd : s.directSlot with
  | none =>
    simp [runtimeHasRoom, toList, hd]
    omega
  | some m =>
    cases hs : m.isSignal <;>
      simp [runtimeHasRoom, toList, hd, dataCount_cons, hs] <;>
      omega

/-- Labeled mailbox transitions for enqueue, dequeue, and actor scheduling flags. -/
inductive Label where
  | enq (m : Msg)
  | deq (m : Msg)
  | tau
  deriving DecidableEq, Repr

inductive Step : State → Label → State → Prop where
  /-- Direct immediate fast path into `TC+122960` (`rt_acr_deliver_msg`):
      ordinary immediates require `runtimeHasRoom s = true`; lifecycle immediate
      signals (`m.isSignal = true`) are cap-exempt. -/
  | deliverDirect (s : State) (m : Msg)
      (himm : m.isImmediate = true)
      (hdir : s.directSlot = none)
      (hq : s.queue = [])
      (htc : s.tcAttached = true)
      (hpk : s.parkedUntimed = true)
      (hroom : m.isSignal = true ∨ runtimeHasRoom s = true) :
      Step s (.enq m) { s with directSlot := some m, parkedUntimed := false }
  /-- Normal queue push into `act+200` / `act+72` (`rt_acr_deliver_msg`):
      ordinary data requires `runtimeHasRoom s = true`; lifecycle signals
      (`m.isSignal = true`) bypass `ALIEN_ACR_MAX_MBOX`. -/
  | deliverQueue (s : State) (m : Msg)
      (hroom : m.isSignal = true ∨ runtimeHasRoom s = true) :
      Step s (.enq m) { s with queue := s.queue ++ [m], parkedUntimed := false }
  /-- Lock-free dequeue of `TC+122960` before checking `queue` (`rt_acr_recv`). -/
  | recvDirect (s : State) (m : Msg)
      (hdir : s.directSlot = some m) :
      Step s (.deq m) { s with directSlot := none }
  /-- Queue dequeue when `TC+122960` is empty (`rt_acr_recv`). -/
  | recvQueue (s : State) (m : Msg) (rest : List Msg)
      (hdir : s.directSlot = none)
      (hq : s.queue = m :: rest) :
      Step s (.deq m) { s with queue := rest }
  /-- Actor parks untimed when mailbox is empty. -/
  | parkUntimed (s : State) (hdir : s.directSlot = none) (hq : s.queue = []) :
      Step s .tau { s with parkedUntimed := true }
  /-- TC detach/re-attach (only when `directSlot` is empty). -/
  | setTcAttached (s : State) (b : Bool) (hdir : s.directSlot = none) :
      Step s .tau { s with tcAttached := b }

def Init (cap : Nat) (s : State) : Prop :=
  s.directSlot = none ∧ s.queue = [] ∧ s.cap = cap

inductive Reachable (cap : Nat) : State → Prop where
  | init (s : State) (h : Init cap s) : Reachable cap s
  | step (s t : State) (l : Label) (hr : Reachable cap s) (hst : Step s l t) :
      Reachable cap t

structure Inv (cap : Nat) (s : State) : Prop where
  capEq : s.cap = cap
  gcSafe : ∀ m, s.directSlot = some m → m.isImmediate = true
  bounded : dataCount (toList s) ≤ cap

theorem init_inv {cap : Nat} {s : State} (h : Init cap s) : Inv cap s := by
  obtain ⟨hd, hq, hc⟩ := h
  refine ⟨hc, ?_, ?_⟩
  · intro m hm; rw [hd] at hm; cases hm
  · simp [toList, hd, hq, dataCount]

theorem step_inv {cap : Nat} {s s' : State} {l : Label} (hi : Inv cap s) (hst : Step s l s') :
    Inv cap s' := by
  have hcap := hi.capEq
  have hb := hi.bounded
  cases hst with
  | deliverDirect m himm hdir hq htc hpk hroom =>
    refine ⟨hcap, ?_, ?_⟩
    · intro m' hm'; injection hm' with heq; subst heq; exact himm
    · rcases hroom with hsig | hr
      · simp [toList, hq, hsig, dataCount]
      · have hlt : dataCount (toList s) < s.cap := (runtimeHasRoom_iff_exact s).mp hr
        cases hs : m.isSignal <;>
          simp [toList, hdir, hq, hs, dataCount] at hlt ⊢ <;>
          omega
  | deliverQueue m hroom =>
    refine ⟨hcap, hi.gcSafe, ?_⟩
    have hq : dataCount (toList { s with queue := s.queue ++ [m], parkedUntimed := false }) =
        dataCount (toList s) + if m.isSignal then 0 else 1 := by
      cases hd : s.directSlot with
      | none =>
        simp [toList, hd, dataCount_append, dataCount_singleton]
      | some d =>
        have h0 : dataCount [] = 0 := rfl
        simp [toList, hd, dataCount_cons, dataCount_append, h0]
        omega
    rw [hq]
    rcases hroom with hsig | hr
    · simp [hsig]; exact hb
    · have hlt : dataCount (toList s) < s.cap := (runtimeHasRoom_iff_exact s).mp hr
      cases hs : m.isSignal <;> simp <;> omega
  | recvDirect m hdir =>
    refine ⟨hcap, ?_, ?_⟩
    · intro m' hm'; cases hm'
    · simp [toList, hdir, dataCount_cons] at hb ⊢
      omega
  | recvQueue m rest hdir hq =>
    refine ⟨hcap, ?_, ?_⟩
    · intro m' hm'; rw [hdir] at hm'; cases hm'
    · simp [toList, hdir, hq, dataCount_cons] at hb ⊢
      omega
  | parkUntimed hdir hq =>
    exact ⟨hcap, hi.gcSafe, hi.bounded⟩
  | setTcAttached b hdir =>
    exact ⟨hcap, hi.gcSafe, hi.bounded⟩

theorem reachable_inv {cap : Nat} {s : State} (hr : Reachable cap s) : Inv cap s := by
  induction hr with
  | init _ h => exact init_inv h
  | step _ _ _ _ hst ih => exact step_inv ih hst

/-- Pillar 2 Theorem 1: `toList` commutes with every enqueue and dequeue step
    (100% FIFO equivalence with a single flat FIFO queue). -/
theorem direct_slot_fifo_equivalence {s s' : State} {l : Label} (hst : Step s l s') :
    match l with
    | .enq m => toList s' = toList s ++ [m]
    | .deq m => toList s = m :: toList s'
    | .tau   => toList s' = toList s := by
  cases hst with
  | deliverDirect m _ hdir hq _ _ _ =>
    simp [toList, hdir, hq]
  | deliverQueue m _ =>
    dsimp
    cases hd : s.directSlot <;> simp [toList, hd]
  | recvDirect m hdir =>
    simp [toList, hdir]
  | recvQueue m rest hdir hq =>
    simp [toList, hdir, hq]
  | parkUntimed _ _ =>
    rfl
  | setTcAttached _ _ =>
    rfl

/-- Multi-step FIFO trace relation on the concrete mailbox. -/
inductive Trace : State → List Label → State → Prop where
  | nil (s : State) : Trace s [] s
  | cons (s m t : State) (l : Label) (ls : List Label)
      (hst : Step s l m) (htr : Trace m ls t) : Trace s (l :: ls) t

/-- Reference flat FIFO transition relation on `List Msg`. -/
inductive RefTrace : List Msg → List Label → List Msg → Prop where
  | nil (q : List Msg) : RefTrace q [] q
  | enq (q q' : List Msg) (m : Msg) (ls : List Label)
      (htr : RefTrace (q ++ [m]) ls q') : RefTrace q (.enq m :: ls) q'
  | deq (q q' : List Msg) (m : Msg) (ls : List Label)
      (htr : RefTrace q ls q') : RefTrace (m :: q) (.deq m :: ls) q'
  | tau (q q' : List Msg) (ls : List Label)
      (htr : RefTrace q ls q') : RefTrace q (.tau :: ls) q'

/-- Multi-step FIFO simulation: any trace of `DirectSlot` steps (mixing direct-slot
    and queued operations) simulates the exact reference FIFO queue `toList`. -/
theorem direct_slot_trace_fifo {s t : State} {ls : List Label} (htr : Trace s ls t) :
    RefTrace (toList s) ls (toList t) := by
  induction htr with
  | nil s => exact .nil (toList s)
  | cons s mid t l ls hst _ ih =>
    have hstep := direct_slot_fifo_equivalence hst
    cases l with
    | enq m =>
      rw [hstep] at ih
      exact .enq (toList s) (toList t) m ls ih
    | deq m =>
      rw [hstep]
      exact .deq (toList mid) (toList t) m ls ih
    | tau =>
      rw [hstep] at ih
      exact .tau (toList s) (toList t) ls ih

/-- Pillar 2 Theorem 2: every value ever placed in `directSlot` is an immediate
    word (never a heap pointer requiring GC root scanning). -/
theorem direct_slot_gc_safe {cap : Nat} {s : State} (hr : Reachable cap s)
    {m : Msg} (hm : s.directSlot = some m) : m.isImmediate = true :=
  (reachable_inv hr).gcSafe m hm

/-- Pillar 2 Theorem 3: accounting for an occupied data `directSlot` maintains the
    exact `dataCount (toList s) <= cap` bound across all transitions (never `cap + 1`),
    even when arbitrarily many cap-exempt lifecycle signals are queued alongside data. -/
theorem direct_slot_exact_mbox_bound {cap : Nat} {s : State} (hr : Reachable cap s) :
    dataCount (toList s) ≤ cap :=
  (reachable_inv hr).bounded

/-- Pillar 2 Theorem 4 (GH #7, abstract transition model): in this queue model
    (below the runtime `2^31 - 1` `sig_cnt` ceiling and excluding host OOM),
    runtime lifecycle signals (`EXIT`/`DOWN`) are admitted even when the ordinary
    data mailbox is 100% saturated at `cap`; enqueue wakes any parked receiver,
    preserves `dataCount <= cap`, and increments `sigCount` by 1. -/
theorem direct_slot_signal_never_dropped_at_cap {cap : Nat} {s : State}
    (hr : Reachable cap s) (m : Msg) (hsig : m.isSignal = true) :
    ∃ s', Step s (.enq m) s' ∧
      s'.parkedUntimed = false ∧
      dataCount (toList s') = dataCount (toList s) ∧
      dataCount (toList s') ≤ cap ∧
      sigCount (toList s') = sigCount (toList s) + 1 := by
  let s' : State := { s with queue := s.queue ++ [m], parkedUntimed := false }
  have hst : Step s (.enq m) s' := Step.deliverQueue s m (Or.inl hsig)
  have hfifo := direct_slot_fifo_equivalence hst
  have hb := (reachable_inv hr).bounded
  refine ⟨s', hst, rfl, ?_, ?_, ?_⟩
  · rw [hfifo, dataCount_append, dataCount_singleton, hsig]; simp
  · rw [hfifo, dataCount_append, dataCount_singleton, hsig]; simpa using hb
  · rw [hfifo, sigCount_append, sigCount_singleton, hsig]; simp

/-- Pillar 2 Theorem 5 (GH #7): when ordinary data occupancy reaches `cap`,
    `runtimeHasRoom s = false` so no ordinary data message (`isSignal = false`)
    can enter via `deliverDirect` or `deliverQueue`. -/
theorem direct_slot_data_rejected_at_cap {s : State} (hfull : dataCount (toList s) ≥ s.cap) :
    runtimeHasRoom s = false := by
  cases hr : runtimeHasRoom s with
  | false => rfl
  | true =>
    have hlt := (runtimeHasRoom_iff_exact s).mp hr
    omega

/-- Pillar 2 Theorem 6 (GH #7): total mailbox occupancy is the exact sum of ordinary
    data count and lifecycle signal count, so empty iff both counts are zero
    (justifying the single-word `act+168 == 0` empty check). -/
theorem direct_slot_packed_len_conservation (s : State) :
    (toList s).length = dataCount (toList s) + sigCount (toList s) ∧
    (toList s = [] ↔ dataCount (toList s) = 0 ∧ sigCount (toList s) = 0) := by
  have hlen := length_eq_data_plus_sig (toList s)
  refine ⟨hlen, ?_⟩
  constructor
  · intro heq; simp [heq, dataCount, sigCount]
  · intro ⟨hd, hs⟩
    have h0 : (toList s).length = 0 := by omega
    exact List.eq_nil_of_length_eq_zero h0

/-- Pillar 2 Theorem 7 (GH #7, tag-2 / bit-56 recv classification and mode-5 guard):
    every message with a valid runtime encoding is classified identically by the
    receiver (`recvIsSignal`) and delivery (`isSignal`), and `deliverModeValid` admits
    an immediate signal iff `mode % 4 = 1` (mode 5) and `wordTag % 8 = 2`. -/
theorem direct_slot_recv_classify_and_mode5_sound :
    (∀ m : Msg, m.validRuntimeEncoding = true → m.recvIsSignal = m.isSignal) ∧
    (∀ mode wordTag : Nat, (mode / 4) % 2 ≠ 0 → mode % 4 ≠ 0 →
      (deliverModeValid mode wordTag = true ↔ mode % 4 = 1 ∧ wordTag % 8 = 2)) := by
  constructor
  · intro m hv
    cases m with
    | immediate tag =>
      simp only [Msg.validRuntimeEncoding, decide_eq_true_eq] at hv
      simp [Msg.recvIsSignal, Msg.isSignal, hv]
    | signalImm tag =>
      simp only [Msg.validRuntimeEncoding, decide_eq_true_eq] at hv
      simp [Msg.recvIsSignal, Msg.isSignal, hv]
    | heapPtr _ => rfl
    | signalWire _ => rfl
  · intro mode wordTag hsig himm
    simp [deliverModeValid, hsig, himm]

end DirectSlot

/-! =========================================================================
    Pillar 3: Kill-Under-`mlk` Liveness & Destination Cache Refcount Safety
    ========================================================================= -/
namespace KillAndDestCache

/-! ### Part 3A: Kill-Under-`mlk` Liveness (`rt_acr_recv` vs `rt_acr_otp_force_exit`) -/

inductive LockOwner where
  | receiver
  | killer
  deriving DecidableEq, Repr

inductive ActState where
  | running
  | parked
  | wokenForKill
  | recvSlow
  deriving DecidableEq, Repr

inductive RecvPC where
  | start
  | holdingMlk
  | parkedHoldingMlk
  | parkedReleasedMlk
  | abortedToSlow
  deriving DecidableEq, Repr

inductive KillPC where
  | start
  | holdingMlk
  | done
  deriving DecidableEq, Repr

structure KillState where
  actState : ActState
  killFlag : Nat
  mlk : Option LockOwner
  recvPC : RecvPC
  killPC : KillPC
  deriving DecidableEq, Repr

def KillInit (s : KillState) : Prop :=
  s.actState = .running ∧ s.killFlag = 0 ∧ s.mlk = none ∧
  s.recvPC = .start ∧ s.killPC = .start

inductive KillStep : KillState → KillState → Prop where
  | recvAcquireMlk (s : KillState) (hmlk : s.mlk = none) (hr : s.recvPC = .start) :
      KillStep s { s with mlk := some .receiver, recvPC := .holdingMlk }
  | recvCheckKillAbort (s : KillState) (hmlk : s.mlk = some .receiver)
      (hr : s.recvPC = .holdingMlk) (hk : s.killFlag = 2) :
      KillStep s { s with mlk := none, actState := .recvSlow, recvPC := .abortedToSlow }
  | recvCommitPark (s : KillState) (hmlk : s.mlk = some .receiver)
      (hr : s.recvPC = .holdingMlk) (hk : s.killFlag ≠ 2) :
      KillStep s { s with actState := .parked, recvPC := .parkedHoldingMlk }
  | recvFinishHandoff (s : KillState) (hmlk : s.mlk = some .receiver)
      (hr : s.recvPC = .parkedHoldingMlk) :
      KillStep s { s with mlk := none, recvPC := .parkedReleasedMlk }
  | killAcquireMlk (s : KillState) (hmlk : s.mlk = none) (hk : s.killPC = .start) :
      KillStep s { s with mlk := some .killer, killPC := .holdingMlk }
  | killMarkAndWake (s : KillState) (hmlk : s.mlk = some .killer) (hk : s.killPC = .holdingMlk) :
      KillStep s { s with
        mlk := none
        killFlag := 2
        actState := if s.actState = .parked then .wokenForKill else s.actState
        killPC := .done }

inductive KillReachable : KillState → Prop where
  | init (s : KillState) (h : KillInit s) : KillReachable s
  | step (s t : KillState) (hr : KillReachable s) (hst : KillStep s t) : KillReachable t

structure KillInv (s : KillState) : Prop where
  recvMlk : (s.recvPC = .holdingMlk ∨ s.recvPC = .parkedHoldingMlk) ↔ s.mlk = some .receiver
  killMlk : s.killPC = .holdingMlk ↔ s.mlk = some .killer
  doneImpliesFlag : s.killPC = .done → s.killFlag = 2
  doneNotParked : s.killPC = .done → s.actState ≠ .parked

theorem kill_init_inv {s : KillState} (h : KillInit s) : KillInv s := by
  obtain ⟨ha, _, hm, hr, hk⟩ := h
  refine ⟨?_, ?_, ?_, ?_⟩
  · constructor
    · intro h1; rcases h1 with h1 | h1 <;> rw [hr] at h1 <;> cases h1
    · intro h1; rw [hm] at h1; cases h1
  · constructor
    · intro h1; rw [hk] at h1; cases h1
    · intro h1; rw [hm] at h1; cases h1
  · intro h1; rw [hk] at h1; cases h1
  · intro h1; rw [hk] at h1; cases h1

theorem kill_step_inv {s s' : KillState} (hi : KillInv s) (hst : KillStep s s') : KillInv s' := by
  cases hst with
  | recvAcquireMlk hmlk hr =>
    refine ⟨by simp, ?_, hi.doneImpliesFlag, hi.doneNotParked⟩
    constructor
    · intro hk; have := hi.killMlk.mp hk; rw [hmlk] at this; cases this
    · intro h; cases h
  | recvCheckKillAbort hmlk hr hk =>
    refine ⟨by simp, ?_, hi.doneImpliesFlag, ?_⟩
    · constructor
      · intro hkp; have := hi.killMlk.mp hkp; rw [hmlk] at this; cases this
      · intro h; cases h
    · intro _ h; cases h
  | recvCommitPark hmlk hr hk =>
    have hnotDone : s.killPC ≠ .done := by
      intro hd; exact hk (hi.doneImpliesFlag hd)
    refine ⟨by simp [hmlk], ?_, hi.doneImpliesFlag, ?_⟩
    · constructor
      · intro hkp; have := hi.killMlk.mp hkp; rw [hmlk] at this; cases this
      · intro h; rw [hmlk] at h; cases h
    · intro hd; exact absurd hd hnotDone
  | recvFinishHandoff hmlk hr =>
    refine ⟨by simp, ?_, hi.doneImpliesFlag, hi.doneNotParked⟩
    constructor
    · intro hkp; have := hi.killMlk.mp hkp; rw [hmlk] at this; cases this
    · intro h; cases h
  | killAcquireMlk hmlk hk =>
    refine ⟨?_, by simp, ?_, ?_⟩
    · constructor
      · intro hr; have := hi.recvMlk.mp hr; rw [hmlk] at this; cases this
      · intro h; cases h
    · intro h; cases h
    · intro h; cases h
  | killMarkAndWake hmlk hk =>
    refine ⟨?_, by simp, fun _ => rfl, ?_⟩
    · constructor
      · intro hr; have := hi.recvMlk.mp hr; rw [hmlk] at this; cases this
      · intro h; cases h
    · intro _
      by_cases hp : s.actState = .parked
      · simp [hp]
      · simp [hp]

theorem kill_reachable_inv {s : KillState} (hr : KillReachable s) : KillInv s := by
  induction hr with
  | init _ h => exact kill_init_inv h
  | step _ _ _ hst ih => exact kill_step_inv ih hst

/-- Pillar 3A main theorem: once `rt_acr_otp_force_exit` completes on `mlk`,
    the actor can NEVER remain permanently parked with `killFlag = 2`. -/
theorem kill_under_mlk_no_lost_kill {s : KillState} (hr : KillReachable s)
    (hdone : s.killPC = .done) :
    s.actState ≠ .parked ∧ s.killFlag = 2 :=
  ⟨(kill_reachable_inv hr).doneNotParked hdone, (kill_reachable_inv hr).doneImpliesFlag hdone⟩

/-- Non-vacuity witness: both kill-vs-recv interleavings under `mlk` are reachable
    (killer first forces `recvSlow`; receiver first is woken to `wokenForKill`). -/
theorem kill_both_interleavings_reachable :
    (∃ s, KillReachable s ∧ s.killPC = .done ∧ s.actState = .recvSlow) ∧
    (∃ s, KillReachable s ∧ s.killPC = .done ∧ s.actState = .wokenForKill) := by
  let s0 : KillState := ⟨.running, 0, none, .start, .start⟩
  have h0 : KillReachable s0 := .init s0 ⟨rfl, rfl, rfl, rfl, rfl⟩
  constructor
  · let s1 : KillState := ⟨.running, 0, some .killer, .start, .holdingMlk⟩
    let s2 : KillState := ⟨.running, 2, none, .start, .done⟩
    let s3 : KillState := ⟨.running, 2, some .receiver, .holdingMlk, .done⟩
    let s4 : KillState := ⟨.recvSlow, 2, none, .abortedToSlow, .done⟩
    have h1 : KillReachable s1 := .step s0 s1 h0 (.killAcquireMlk s0 rfl rfl)
    have h2 : KillReachable s2 := .step s1 s2 h1 (.killMarkAndWake s1 rfl rfl)
    have h3 : KillReachable s3 := .step s2 s3 h2 (.recvAcquireMlk s2 rfl rfl)
    have h4 : KillReachable s4 := .step s3 s4 h3 (.recvCheckKillAbort s3 rfl rfl rfl)
    exact ⟨s4, h4, rfl, rfl⟩
  · let s1 : KillState := ⟨.running, 0, some .receiver, .holdingMlk, .start⟩
    let s2 : KillState := ⟨.parked, 0, some .receiver, .parkedHoldingMlk, .start⟩
    let s3 : KillState := ⟨.parked, 0, none, .parkedReleasedMlk, .start⟩
    let s4 : KillState := ⟨.parked, 0, some .killer, .parkedReleasedMlk, .holdingMlk⟩
    let s5 : KillState := ⟨.wokenForKill, 2, none, .parkedReleasedMlk, .done⟩
    have h1 : KillReachable s1 := .step s0 s1 h0 (.recvAcquireMlk s0 rfl rfl)
    have h2 : KillReachable s2 := .step s1 s2 h1 (.recvCommitPark s1 rfl rfl (by decide))
    have h3 : KillReachable s3 := .step s2 s3 h2 (.recvFinishHandoff s2 rfl rfl)
    have h4 : KillReachable s4 := .step s3 s4 h3 (.killAcquireMlk s3 rfl rfl)
    have h5 : KillReachable s5 := .step s4 s5 h4 (.killMarkAndWake s4 rfl rfl)
    exact ⟨s5, h5, rfl, rfl⟩

/-! ### Part 3B: Per-Actor Destination Cache (`TC+122944`/`+122952`) & Worker Cache (`w+104`) Refcount Conservation -/

/-- Count how many indices `i : Fin m` hold `some t` in `f : Fin m → Option (Fin n)`. -/
def countPins {m n : Nat} (f : Fin m → Option (Fin n)) (t : Fin n) : Nat :=
  let rec go : (k : Nat) → k ≤ m → Nat
    | 0, _ => 0
    | k + 1, hk =>
      let prev := go k (Nat.le_of_succ_le hk)
      if f ⟨k, hk⟩ = some t then prev + 1 else prev
  go m (Nat.le_refl m)

theorem countPins_zero {m n : Nat} (t : Fin n) :
    countPins (fun (_ : Fin m) => (none : Option (Fin n))) t = 0 := by
  unfold countPins
  suffices ∀ k (hk : k ≤ m), countPins.go (fun (_ : Fin m) => (none : Option (Fin n))) t k hk = 0 from
    this m (Nat.le_refl m)
  intro k hk
  induction k with
  | zero => rfl
  | succ k ih =>
    simp [countPins.go, ih (Nat.le_of_succ_le hk)]

theorem countPins_upd_go {m n : Nat} (f : Fin m → Option (Fin n))
    (i : Fin m) (v : Option (Fin n)) (t : Fin n) :
    ∀ k (hk : k ≤ m),
      countPins.go (upd f i v) t k hk + (if i.val < k ∧ f i = some t then 1 else 0) =
      countPins.go f t k hk + (if i.val < k ∧ v = some t then 1 else 0) := by
  intro k hk
  induction k with
  | zero => simp [countPins.go]
  | succ k ih =>
    have ihk := ih (Nat.le_of_succ_le hk)
    simp only [countPins.go]
    by_cases heq : (⟨k, hk⟩ : Fin m) = i
    · have hval : i.val = k := by cases heq; rfl
      have hnotlt : ¬ (i.val < k) := by omega
      have hlt : i.val < k + 1 := by omega
      simp only [heq, upd_same, hnotlt, false_and, ↓reduceIte, hlt, true_and] at ihk ⊢
      split <;> split <;> omega
    · have hne : i.val ≠ k := by
        intro h; apply heq; exact Fin.ext h.symm
      have hiff : i.val < k + 1 ↔ i.val < k := by omega
      simp only [upd_other f v heq, hiff]
      split <;> omega

/-- Exact delta lemma for updating one cache slot from `f i` to `v`. -/
theorem countPins_upd {m n : Nat} (f : Fin m → Option (Fin n))
    (i : Fin m) (v : Option (Fin n)) (t : Fin n) :
    countPins (upd f i v) t + (if f i = some t then 1 else 0) =
    countPins f t + (if v = some t then 1 else 0) := by
  have h := countPins_upd_go f i v t m (Nat.le_refl m)
  simpa [countPins, i.isLt] using h

/-- Positive pin witness: if some slot holds `some t`, `countPins f t >= 1`. -/
theorem countPins_pos_of_eq {m n : Nat} (f : Fin m → Option (Fin n))
    (i : Fin m) (t : Fin n) (h : f i = some t) :
    0 < countPins f t := by
  have hupd := countPins_upd f i none t
  simp [h] at hupd
  omega

/-- State of per-actor (`TC+122944`) and per-worker (`w+104`) destination caches
    for `nA` actors and `nW` workers. -/
structure CacheState (nA nW : Nat) where
  actorCache : Fin nA → Option (Fin nA)
  workerCache : Fin nW → Option (Fin nA)
  refcount : Fin nA → Nat
  alive : Fin nA → Bool

/-- Total active destination-cache pins pointing to actor `t`. -/
def activePins {nA nW : Nat} (s : CacheState nA nW) (t : Fin nA) : Nat :=
  countPins s.actorCache t + countPins s.workerCache t

/-- Atomic increment/decrement helpers on `refcount`. -/
def incRef {nA : Nat} (rc : Fin nA → Nat) (t : Fin nA) : Fin nA → Nat :=
  upd rc t (rc t + 1)

def decRef {nA : Nat} (rc : Fin nA → Nat) (t : Fin nA) : Fin nA → Nat :=
  upd rc t (rc t - 1)

def decOptRef {nA : Nat} (rc : Fin nA → Nat) : Option (Fin nA) → (Fin nA → Nat)
  | none => rc
  | some t => decRef rc t

def CacheInit {nA nW : Nat} (s : CacheState nA nW) : Prop :=
  (∀ a, s.actorCache a = none) ∧
  (∀ w, s.workerCache w = none) ∧
  (∀ t, s.refcount t = 0)

/-- Transitions modeling `rt_acr_send` (`:4680-4711`), `rt_acr_tc_detach` (`:3255-3262`),
    and `rt_acr_reap_actor` (`:2761-2776`). -/
inductive CacheStep {nA nW : Nat} : CacheState nA nW → CacheState nA nW → Prop where
  /-- Per-actor cache hit (`ac_hit`): zero refcount traffic. -/
  | actorCacheHit (s : CacheState nA nW) (sender dst : Fin nA)
      (hhit : s.actorCache sender = some dst) (halive : s.alive dst = true) :
      CacheStep s s
  /-- Worker fallback cache hit (`wc_hit`): zero refcount traffic. -/
  | workerCacheHit (s : CacheState nA nW) (w : Fin nW) (dst : Fin nA)
      (hhit : s.workerCache w = some dst) (halive : s.alive dst = true) :
      CacheStep s s
  /-- Cache miss + swap into `cur_tc+122944` (covers normal send and self-send
      when `dst = sender`): acquires +1 on `dst` via `tbl_lookup`, then releases
      `old_ac` if non-null. -/
  | actorCacheMissSwap (s : CacheState nA nW) (sender dst : Fin nA) :
      CacheStep s { s with
        actorCache := upd s.actorCache sender (some dst)
        refcount := decOptRef (incRef s.refcount dst) (s.actorCache sender) }
  /-- TC detach (`rt_acr_tc_detach:3255-3262`): clears `atc+122944` and releases pin. -/
  | tcDetach (s : CacheState nA nW) (a : Fin nA) :
      CacheStep s { s with
        actorCache := upd s.actorCache a none
        refcount := decOptRef s.refcount (s.actorCache a) }
  /-- Actor reap, release branch (`rt_acr_reap_actor:2771-2772`): when `sc_act` is
      self, already in `w+104`, or dead, clear `atc+122944` and release `sc_act`. -/
  | reapRelease (s : CacheState nA nW) (w : Fin nW) (a sc : Fin nA)
      (hsc : s.actorCache a = some sc)
      (hcond : sc = a ∨ s.workerCache w = some sc ∨ s.alive sc = false) :
      CacheStep s { s with
        alive := upd s.alive a false
        actorCache := upd s.actorCache a none
        refcount := decRef s.refcount sc }
  /-- Actor reap, transfer branch (`rt_acr_reap_actor:2773-2776`): transfers live
      pin from `atc+122944` into `w+104` with zero refcount traffic on `sc`, and
      releases the displaced `old_wc` if non-null. -/
  | reapTransfer (s : CacheState nA nW) (w : Fin nW) (a sc : Fin nA)
      (hsc : s.actorCache a = some sc)
      (hne : sc ≠ a)
      (hdiff : s.workerCache w ≠ some sc)
      (halive : s.alive sc = true) :
      CacheStep s { s with
        alive := upd s.alive a false
        actorCache := upd s.actorCache a none
        workerCache := upd s.workerCache w (some sc)
        refcount := decOptRef s.refcount (s.workerCache w) }
  /-- Worker spawn-warm cache replacement (`w+104`): acquires +1 on `dst`, releases `old_wc`. -/
  | workerCacheUpdate (s : CacheState nA nW) (w : Fin nW) (dst : Fin nA) :
      CacheStep s { s with
        workerCache := upd s.workerCache w (some dst)
        refcount := decOptRef (incRef s.refcount dst) (s.workerCache w) }
  /-- Worker shutdown / cache clear: releases `w+104` if non-null. -/
  | workerCacheClear (s : CacheState nA nW) (w : Fin nW) :
      CacheStep s { s with
        workerCache := upd s.workerCache w none
        refcount := decOptRef s.refcount (s.workerCache w) }

inductive CacheReachable {nA nW : Nat} : CacheState nA nW → Prop where
  | init (s : CacheState nA nW) (h : CacheInit s) : CacheReachable s
  | step (s t : CacheState nA nW) (hr : CacheReachable s) (hst : CacheStep s t) :
      CacheReachable t

theorem cache_init_inv {nA nW : Nat} {s : CacheState nA nW} (h : CacheInit s) :
    ∀ t, s.refcount t = activePins s t := by
  obtain ⟨hac, hwc, hrc⟩ := h
  intro t
  have ha : s.actorCache = fun _ => none := funext hac
  have hw : s.workerCache = fun _ => none := funext hwc
  simp [hrc t, activePins, ha, hw, countPins_zero]

theorem cache_step_inv {nA nW : Nat} {s s' : CacheState nA nW}
    (hi : ∀ t, s.refcount t = activePins s t) (hst : CacheStep s s') :
    ∀ t, s'.refcount t = activePins s' t := by
  cases hst with
  | actorCacheHit _ _ _ _ => exact hi
  | workerCacheHit _ _ _ _ => exact hi
  | actorCacheMissSwap sender dst =>
    intro t
    have hbase := hi t
    have hupd := countPins_upd s.actorCache sender (some dst) t
    cases hold : s.actorCache sender with
    | none =>
      simp only [decOptRef, incRef, activePins, hold] at hupd hbase ⊢
      by_cases ht : t = dst
      · subst ht; simp at hupd ⊢; omega
      · simp [ht, Ne.symm ht] at hupd ⊢; omega
    | some old =>
      have hpos : 0 < countPins s.actorCache old := countPins_pos_of_eq s.actorCache sender old hold
      simp only [decOptRef, decRef, incRef, activePins, hold] at hupd hbase ⊢
      by_cases ho : t = old <;> by_cases hd : t = dst
      · subst ho; subst hd; simp at hupd ⊢; omega
      · subst ho; simp [hd, Ne.symm hd] at hupd ⊢; omega
      · subst hd; simp [ho, Ne.symm ho] at hupd ⊢; omega
      · simp [ho, Ne.symm ho, hd, Ne.symm hd] at hupd ⊢; omega
  | tcDetach a =>
    intro t
    have hbase := hi t
    have hupd := countPins_upd s.actorCache a none t
    cases hold : s.actorCache a with
    | none =>
      simp only [decOptRef, activePins, hold] at hupd hbase ⊢
      omega
    | some old =>
      have hpos : 0 < countPins s.actorCache old := countPins_pos_of_eq s.actorCache a old hold
      simp only [decOptRef, decRef, activePins, hold] at hupd hbase ⊢
      by_cases ho : t = old
      · subst ho; simp at hupd ⊢; omega
      · simp [ho, Ne.symm ho] at hupd ⊢; omega
  | reapRelease w a sc hsc _ =>
    intro t
    have hbase := hi t
    have hupd := countPins_upd s.actorCache a none t
    have hpos : 0 < countPins s.actorCache sc := countPins_pos_of_eq s.actorCache a sc hsc
    simp only [decRef, activePins, hsc] at hupd hbase ⊢
    by_cases ho : t = sc
    · subst ho; simp at hupd ⊢; omega
    · simp [ho, Ne.symm ho] at hupd ⊢; omega
  | reapTransfer w a sc hsc _ _ _ =>
    intro t
    have hbase := hi t
    have hupdA := countPins_upd s.actorCache a none t
    have hupdW := countPins_upd s.workerCache w (some sc) t
    have hposA : 0 < countPins s.actorCache sc := countPins_pos_of_eq s.actorCache a sc hsc
    cases hold : s.workerCache w with
    | none =>
      simp only [decOptRef, activePins, hsc, hold] at hupdA hupdW hbase ⊢
      by_cases hs : t = sc
      · subst hs; simp at hupdA hupdW ⊢; omega
      · simp [Ne.symm hs] at hupdA hupdW ⊢; omega
    | some old =>
      have hposW : 0 < countPins s.workerCache old := countPins_pos_of_eq s.workerCache w old hold
      simp only [decOptRef, decRef, activePins, hsc, hold] at hupdA hupdW hbase ⊢
      by_cases ho : t = old <;> by_cases hs : t = sc
      · subst ho; subst hs; simp at hupdA hupdW ⊢; omega
      · subst ho; simp [Ne.symm hs] at hupdA hupdW ⊢; omega
      · subst hs; simp [ho, Ne.symm ho] at hupdA hupdW ⊢; omega
      · simp [ho, Ne.symm ho, Ne.symm hs] at hupdA hupdW ⊢; omega
  | workerCacheUpdate w dst =>
    intro t
    have hbase := hi t
    have hupd := countPins_upd s.workerCache w (some dst) t
    cases hold : s.workerCache w with
    | none =>
      simp only [decOptRef, incRef, activePins, hold] at hupd hbase ⊢
      by_cases ht : t = dst
      · subst ht; simp at hupd ⊢; omega
      · simp [ht, Ne.symm ht] at hupd ⊢; omega
    | some old =>
      have hpos : 0 < countPins s.workerCache old := countPins_pos_of_eq s.workerCache w old hold
      simp only [decOptRef, decRef, incRef, activePins, hold] at hupd hbase ⊢
      by_cases ho : t = old <;> by_cases hd : t = dst
      · subst ho; subst hd; simp at hupd ⊢; omega
      · subst ho; simp [hd, Ne.symm hd] at hupd ⊢; omega
      · subst hd; simp [ho, Ne.symm ho] at hupd ⊢; omega
      · simp [ho, Ne.symm ho, hd, Ne.symm hd] at hupd ⊢; omega
  | workerCacheClear w =>
    intro t
    have hbase := hi t
    have hupd := countPins_upd s.workerCache w none t
    cases hold : s.workerCache w with
    | none =>
      simp only [decOptRef, activePins, hold] at hupd hbase ⊢
      omega
    | some old =>
      have hpos : 0 < countPins s.workerCache old := countPins_pos_of_eq s.workerCache w old hold
      simp only [decOptRef, decRef, activePins, hold] at hupd hbase ⊢
      by_cases ho : t = old
      · subst ho; simp at hupd ⊢; omega
      · simp [ho, Ne.symm ho] at hupd ⊢; omega

/-- Pillar 3B main theorem: in every reachable state, each target actor's
    refcount equals the exact sum of active per-actor and per-worker cache pins
    (0 leaks, 0 double-releases / UAF). -/
theorem dest_cache_refcount_conservation {nA nW : Nat} {s : CacheState nA nW}
    (hr : CacheReachable s) (t : Fin nA) :
    s.refcount t = activePins s t := by
  have hall : ∀ x, s.refcount x = activePins s x := by
    induction hr with
    | init _ h => exact cache_init_inv h
    | step _ _ _ hst ih => exact cache_step_inv ih hst
  exact hall t

/-- Corollary (no UAF): any target held in an actor or worker cache has strictly
    positive refcount. -/
theorem dest_cache_pinned_pos {nA nW : Nat} {s : CacheState nA nW}
    (hr : CacheReachable s) {t : Fin nA}
    (hpin : (∃ a, s.actorCache a = some t) ∨ (∃ w, s.workerCache w = some t)) :
    0 < s.refcount t := by
  rw [dest_cache_refcount_conservation hr t]
  unfold activePins
  rcases hpin with ⟨a, ha⟩ | ⟨w, hw⟩
  · have := countPins_pos_of_eq s.actorCache a t ha; omega
  · have := countPins_pos_of_eq s.workerCache w t hw; omega

end KillAndDestCache

/-! =========================================================================
    Pillar 4: Multishot `io_uring` 43-Bit Per-Ring Generation, Owner Check,
              Closing Bit & Live `io_uring -> epoll` Migration
    ========================================================================= -/
namespace ReactorUring

/-- Reactor ring / shard identifier (`sb+64` owner id). -/
abbrev RingId := Nat

/-- 43-bit generation ceiling (`2^43 = 8796093022208`, Wave 11C): `rt_acr_uring_watch_locked`
    rejects `gen >= 8796093022208` (`src/xa_acr_reactor_uring.aln:701`), exactly like the op
    token allocator `rt_acr_upb_token_locked` (`src/xa_acr_uring_pbuf.aln:1264`) that shares the
    ring `+128` counter, so every stored generation stays `< 2^43` and `gen << 17 < 2^60`:
    bits 60..62 of a readiness token stay clear for the completion kind tags `4..7`. -/
def MAX_GEN : Nat := 8796093022208

theorem MAX_GEN_eq : MAX_GEN = 2 ^ 43 := by decide

/-- Numeric FD table bound (`65536 < 2^17 - 1 < 2^18`; the harvest decode
    `(u< fd 65536)` at `src/xa_acr_reactor_uring.aln:833`). -/
def MAX_FD : Nat := 65536

/-- Closing bit in the packed TCP handle word (`1 << 21 = 2097152`, `src/xa_acr_reactor_net.aln`). -/
def CLOSING_BIT : Nat := 2097152

/-- 64-bit unsigned ceiling (`2^64`). Positive signed `i64` tokens stay `< 2^63 < 2^64`. -/
def U64_LIMIT : Nat := 18446744073709551616

/-- Floor of the completion kind-tag namespace (`4 << 60 = 2^62` is the smallest tag; every
    readiness token must stay below `2^60` so bits 60..62 are clear, `src/xa_acr_uring_pbuf.aln:1266`). -/
def KIND_TAG_FLOOR : Nat := 1152921504606846976

theorem KIND_TAG_FLOOR_eq : KIND_TAG_FLOOR = 2 ^ 60 := by decide

/-- Pack `(gen, fd)` into the 64-bit `io_uring` `user_data` token:
    `(gen << 17) | (fd + 1)` (`src/xa_acr_reactor_uring.aln:699`).
    With `gen < 2^43` and `fd + 1 < 2^17` (covering all `fd < 65536 < 2^18`),
    the packed token is strictly below `2^60` (never colliding with the kind-tagged
    op tokens `(4 + kind) << 60` nor with negative `ASYNC_CANCEL` tokens `~id`)
    and injective on `(gen, fd)`. -/
def mkToken (gen fd : Nat) : Nat :=
  gen * 131072 + (fd + 1)

/-- Explicit 64-bit bound and injectivity of `mkToken` on bounded `(gen, fd)` pairs. -/
theorem mkToken_bounded_inj {g1 g2 fd1 fd2 : Nat}
    (hg1 : g1 < MAX_GEN) (_hg2 : g2 < MAX_GEN)
    (h1 : fd1 < 131071) (h2 : fd2 < 131071) :
    mkToken g1 fd1 < U64_LIMIT ∧
    (mkToken g1 fd1 = mkToken g2 fd2 → g1 = g2 ∧ fd1 = fd2) := by
  unfold MAX_GEN at hg1
  unfold mkToken U64_LIMIT
  constructor
  · omega
  · intro heq; omega

/-- Wave 11C bit 60..62 headroom: for every `gen < 2^43` and `fd < 2^17 - 1` the readiness token
    stays strictly below `2^60` (hence below `2^61` and `2^64`), so `rt_acr_uring_harvest_locked`'s
    `(and id 4611686018427387904)` test (`src/xa_acr_reactor_uring.aln:829`) never routes it to
    the op-completion path, and the sign bit 63 stays clear for `~id` cancel tokens. -/
theorem mkToken_lt_2pow60 {gen fd : Nat} (hg : gen < MAX_GEN) (hfd : fd < 131071) :
    mkToken gen fd < 2 ^ 60 ∧ mkToken gen fd < 2 ^ 61 ∧ mkToken gen fd < 2 ^ 64 := by
  unfold MAX_GEN at hg
  unfold mkToken
  have h60 : (2 : Nat) ^ 60 = 1152921504606846976 := by decide
  have h61 : (2 : Nat) ^ 61 = 2305843009213693952 := by decide
  have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
  rw [h60, h61, h64]
  omega

/-- The bound is tight: the largest accepted generation `2^43 - 1` with `fd = 2^17 - 2` lands
    exactly at `2^60 - 1`, while the first rejected generation `2^43` would already set bit 60
    (the UDP RECVMSG kind bit), which is why `rt_acr_uring_watch_locked` poisons the ring instead. -/
theorem mkToken_cap_tight :
    mkToken (MAX_GEN - 1) 131070 = 2 ^ 60 - 1 ∧ mkToken MAX_GEN 0 = 2 ^ 60 + 1 := by
  decide

/-- Outcome of `rt_acr_tcp_read` (`src/xa_acr_reactor.aln:3870-3880`). -/
inductive ReadOutcome where
  | data (n : Nat)
  | eof
  | closed
  deriving DecidableEq, Repr

/-- Bit 21 (`2097152`) predicate on the packed handle status word. -/
def isClosingBit (word : Nat) : Bool :=
  decide ((word / CLOSING_BIT) % 2 = 1)

/-- Set bit 21 (`CLOSING_BIT = 2097152`) in the packed handle status word. -/
def setClosingBit (word : Nat) : Nat :=
  if isClosingBit word then word else word + CLOSING_BIT

theorem isClosingBit_setClosingBit (word : Nat) :
    isClosingBit (setClosingBit word) = true := by
  unfold setClosingBit isClosingBit CLOSING_BIT
  split
  · assumption
  · rename_i h
    simp only [decide_eq_true_eq] at h ⊢
    omega

/-- Pure model of `rt_acr_tcp_read`'s closing-bit check after `recv`/`read` returns `rc`. -/
def classifyRead (rc : Int) (slotWord : Nat) : ReadOutcome :=
  let rc' : Int := if rc == 0 && isClosingBit slotWord then -1 else rc
  if rc' > 0 then .data rc'.toNat
  else if rc' == 0 then .eof
  else .closed

/-- Backend owning a parked waiter (`waiter+112`: `0` = epoll, `2` = multishot uring). -/
inductive Backend where
  | epoll
  | uring
  deriving DecidableEq, Repr

/-- A waiter parked in a reactor shard with its fd, backend, and optional deadline. -/
structure Waiter where
  actor : Nat
  fd : Nat
  backend : Backend
  deadline : Option Nat
  deriving DecidableEq, Repr

/-- An entry in the shard's timer heap (`rt_acr_reactor_heap_push`/`heap_remove`). -/
structure TimerEntry where
  actor : Nat
  deadline : Nat
  deriving DecidableEq, Repr

/-- Multiplicity of an element in a list. -/
def countList {α : Type} [DecidableEq α] (x : α) : List α → Nat
  | [] => 0
  | y :: ys => (if y = x then 1 else 0) + countList x ys

theorem countList_append {α : Type} [DecidableEq α] (x : α) (l1 l2 : List α) :
    countList x (l1 ++ l2) = countList x l1 + countList x l2 := by
  induction l1 with
  | nil => simp [countList]
  | cons y ys ih =>
    simp [countList, ih]
    omega

theorem countList_reverse {α : Type} [DecidableEq α] (x : α) (l : List α) :
    countList x l.reverse = countList x l := by
  induction l with
  | nil => rfl
  | cons y ys ih =>
    simp [List.reverse_cons, countList_append, countList, ih]
    omega

theorem mem_of_countList_pos {α : Type} [DecidableEq α] {x : α} {l : List α}
    (h : 0 < countList x l) : x ∈ l := by
  induction l with
  | nil => simp [countList] at h
  | cons y ys ih =>
    simp only [countList] at h
    by_cases heq : y = x
    · subst heq; exact List.Mem.head _
    · simp [heq] at h
      exact List.Mem.tail _ (ih h)

theorem countList_pos_of_mem {α : Type} [DecidableEq α] {x : α} {l : List α}
    (h : x ∈ l) : 0 < countList x l := by
  induction h with
  | head _ => simp [countList]; omega
  | tail _ _ ih =>
    simp only [countList]
    omega

/-- Remove one matching timer entry from the shard timer heap (`rt_acr_reactor_heap_remove`). -/
def heapRemove (e : TimerEntry) : List TimerEntry → List TimerEntry
  | [] => []
  | x :: xs => if x = e then xs else x :: heapRemove e xs

/-- Insert one timer entry into the shard timer heap (`rt_acr_reactor_heap_push`). -/
def heapPush (e : TimerEntry) (h : List TimerEntry) : List TimerEntry :=
  e :: h

theorem countList_heapRemove_same (e : TimerEntry) (h : List TimerEntry) :
    countList e (heapRemove e h) = countList e h - 1 := by
  induction h with
  | nil => rfl
  | cons x xs ih =>
    by_cases hx : x = e
    · subst hx; simp [heapRemove, countList]
    · simp [heapRemove, hx, countList, ih]

theorem countList_heapRemove_other {e e' : TimerEntry} (hne : e' ≠ e) (h : List TimerEntry) :
    countList e' (heapRemove e h) = countList e' h := by
  induction h with
  | nil => rfl
  | cons x xs ih =>
    by_cases hx : x = e
    · subst hx; simp [heapRemove, countList, Ne.symm hne]
    · simp [heapRemove, hx, countList, ih]

theorem countList_heapPush_same (e : TimerEntry) (h : List TimerEntry) :
    countList e (heapPush e h) = countList e h + 1 := by
  simp [heapPush, countList]
  omega

theorem countList_heapPush_other {e e' : TimerEntry} (hne : e' ≠ e) (h : List TimerEntry) :
    countList e' (heapPush e h) = countList e' h := by
  simp [heapPush, countList, Ne.symm hne]

/-- Extract all timed `(actor, deadline)` entries from a waiter list. -/
def timedEntries : List Waiter → List TimerEntry
  | [] => []
  | w :: ws =>
    match w.deadline with
    | some dl => ⟨w.actor, dl⟩ :: timedEntries ws
    | none => timedEntries ws

theorem timedEntries_append (l1 l2 : List Waiter) :
    timedEntries (l1 ++ l2) = timedEntries l1 ++ timedEntries l2 := by
  induction l1 with
  | nil => rfl
  | cons w ws ih =>
    cases hd : w.deadline <;> simp [timedEntries, hd, ih]

theorem countList_timedEntries_reverse (e : TimerEntry) (l : List Waiter) :
    countList e (timedEntries l.reverse) = countList e (timedEntries l) := by
  induction l with
  | nil => rfl
  | cons w ws ih =>
    rw [List.reverse_cons, timedEntries_append, countList_append, ih]
    cases hd : w.deadline <;> simp [timedEntries, hd, countList] <;> omega

theorem mem_timedEntries_of_mem {w : Waiter} {ws : List Waiter} {dl : Nat}
    (hw : w ∈ ws) (hdl : w.deadline = some dl) :
    ⟨w.actor, dl⟩ ∈ timedEntries ws := by
  induction hw with
  | head _ =>
    simp [timedEntries, hdl]
  | tail w' _ ih =>
    cases h' : w'.deadline
    · simp [timedEntries, h']; exact ih
    · simp [timedEntries, h']; right; exact ih

/-- Shard timer-heap invariant: the timer heap contains the exact multiset of
    `(w.actor, dl)` entries for all timed waiters currently in `ws`. -/
def HeapSynced (ws : List Waiter) (h : List TimerEntry) : Prop :=
  ∀ e, countList e h = countList e (timedEntries ws)

/-- Result of running the per-waiter `io_uring -> epoll` migration loop. -/
structure MigrationAcc where
  waiters : List Waiter
  timerHeap : List TimerEntry
  wokenWithErr : List (Nat × Nat)
  deriving DecidableEq, Repr

/-- Per-waiter migration loop matching `rt_acr_uring_migrate_locked`
    (`src/xa_acr_reactor.aln:838-853`):
    - `.epoll` waiters stay unchanged in the shard list and timer heap.
    - `.uring` waiters are unlinked (removing any timer entry from `timerHeap`)
      and re-linked into epoll via `epollLink w`:
      - `rc = 0`: waiter moves to `.epoll` and re-pushes its exact `deadline`
        into `timerHeap` (if `deadline.isSome`).
      - `rc ≠ 0`: waiter is removed from list and heap and `(w.actor, rc)` is
        appended to `wokenWithErr`. -/
def migrateLoop (epollLink : Waiter → Nat) :
    List Waiter → List Waiter → List TimerEntry → List (Nat × Nat) → MigrationAcc
  | [], kept, heap, errs => ⟨kept.reverse, heap, errs⟩
  | w :: rest, kept, heap, errs =>
    match w.backend with
    | .epoll =>
      migrateLoop epollLink rest (w :: kept) heap errs
    | .uring =>
      let h1 := match w.deadline with
        | some dl => heapRemove ⟨w.actor, dl⟩ heap
        | none => heap
      let rc := epollLink w
      if rc = 0 then
        let h2 := match w.deadline with
          | some dl => heapPush ⟨w.actor, dl⟩ h1
          | none => h1
        migrateLoop epollLink rest ({ w with backend := .epoll } :: kept) h2 errs
      else
        migrateLoop epollLink rest kept h1 (errs ++ [(w.actor, rc)])

/-- Entrypoint for per-waiter `io_uring -> epoll` migration. -/
def migrateWaiters (epollLink : Waiter → Nat) (ws : List Waiter)
    (heap : List TimerEntry) (err0 : List (Nat × Nat)) : MigrationAcc :=
  migrateLoop epollLink ws [] heap err0

theorem migrateLoop_clears_uring (epollLink : Waiter → Nat)
    (rem kept : List Waiter) (heap : List TimerEntry) (errs : List (Nat × Nat))
    (hkept : ∀ w ∈ kept, w.backend = .epoll) :
    ∀ w ∈ (migrateLoop epollLink rem kept heap errs).waiters, w.backend = .epoll := by
  induction rem generalizing kept heap errs with
  | nil =>
    intro w hw
    simp [migrateLoop] at hw
    exact hkept w hw
  | cons w rest ih =>
    cases hb : w.backend with
    | epoll =>
      simp only [migrateLoop, hb]
      apply ih
      intro x hx
      cases hx with
      | head _ => exact hb
      | tail _ htail => exact hkept x htail
    | uring =>
      simp only [migrateLoop, hb]
      split
      · apply ih
        intro x hx
        cases hx with
        | head _ => rfl
        | tail _ htail => exact hkept x htail
      · exact ih kept _ _ hkept

/-- Pillar 4 Theorem (H1.1): after `migrateWaiters`, ZERO waiters remain with
    `backend == .uring` (every retained waiter is in `.epoll`). -/
theorem migration_clears_uring_waiters (epollLink : Waiter → Nat)
    (ws : List Waiter) (heap : List TimerEntry) (err0 : List (Nat × Nat)) :
    ∀ w ∈ (migrateWaiters epollLink ws heap err0).waiters, w.backend = .epoll :=
  migrateLoop_clears_uring epollLink ws [] heap err0 (by intro w hw; cases hw)

theorem migrateLoop_heapSynced (epollLink : Waiter → Nat)
    (rem kept : List Waiter) (heap : List TimerEntry) (errs : List (Nat × Nat))
    (hsync : HeapSynced (rem ++ kept) heap) :
    HeapSynced (migrateLoop epollLink rem kept heap errs).waiters
      (migrateLoop epollLink rem kept heap errs).timerHeap := by
  induction rem generalizing kept heap errs with
  | nil =>
    intro e
    simp only [migrateLoop]
    rw [countList_timedEntries_reverse]
    simpa using hsync e
  | cons w rest ih =>
    cases hb : w.backend with
    | epoll =>
      simp only [migrateLoop, hb]
      apply ih
      intro e
      have h0 := hsync e
      rw [h0]
      cases hdl : w.deadline <;>
        simp [List.cons_append, timedEntries_append, timedEntries, hdl, countList_append, countList] <;>
        omega
    | uring =>
      simp only [migrateLoop, hb]
      split
      · apply ih
        intro e
        have h0 := hsync e
        cases hdl : w.deadline with
        | none =>
          rw [h0]
          simp only [List.cons_append, timedEntries_append, timedEntries, hdl, countList_append]
        | some dl =>
          by_cases he : e = ⟨w.actor, dl⟩
          · subst he
            have hpos : 0 < countList ⟨w.actor, dl⟩ heap := by
              rw [h0]
              simp [timedEntries, hdl, countList]
              omega
            rw [countList_heapPush_same, countList_heapRemove_same, h0]
            simp only [List.cons_append, timedEntries_append, timedEntries, hdl,
              countList_append, countList, ↓reduceIte]
            omega
          · rw [countList_heapPush_other he, countList_heapRemove_other he, h0]
            simp only [List.cons_append, timedEntries_append, timedEntries, hdl,
              countList_append, countList]
            omega
      · apply ih
        intro e
        have h0 := hsync e
        cases hdl : w.deadline with
        | none =>
          rw [h0]
          simp only [List.cons_append, timedEntries_append, timedEntries, hdl, countList_append]
        | some dl =>
          by_cases he : e = ⟨w.actor, dl⟩
          · subst he
            rw [countList_heapRemove_same, h0]
            simp only [List.cons_append, timedEntries_append, timedEntries, hdl,
              countList_append, countList, ↓reduceIte]
            omega
          · rw [countList_heapRemove_other he, h0]
            simp only [List.cons_append, timedEntries_append, timedEntries, hdl,
              countList_append, countList]
            have hne : (⟨w.actor, dl⟩ : TimerEntry) ≠ e := Ne.symm he
            simp [hne]

/-- `migrateWaiters` preserves exact timer-heap synchronization. -/
theorem migration_heap_synced (epollLink : Waiter → Nat)
    (ws : List Waiter) (heap : List TimerEntry) (err0 : List (Nat × Nat))
    (hsync : HeapSynced ws heap) :
    HeapSynced (migrateWaiters epollLink ws heap err0).waiters
      (migrateWaiters epollLink ws heap err0).timerHeap :=
  migrateLoop_heapSynced epollLink ws [] heap err0 (by simpa using hsync)

/-- Pillar 4 Theorem (H1.2): every retained timed waiter keeps its exact original
    deadline in the timer heap after migration. -/
theorem migration_deadline_preservation (epollLink : Waiter → Nat)
    (ws : List Waiter) (heap : List TimerEntry) (err0 : List (Nat × Nat))
    (hsync : HeapSynced ws heap)
    {w : Waiter} {dl : Nat}
    (hw : w ∈ (migrateWaiters epollLink ws heap err0).waiters)
    (hdl : w.deadline = some dl) :
    ⟨w.actor, dl⟩ ∈ (migrateWaiters epollLink ws heap err0).timerHeap := by
  have hs' := migration_heap_synced epollLink ws heap err0 hsync ⟨w.actor, dl⟩
  have hmem := mem_timedEntries_of_mem hw hdl
  have hpos := countList_pos_of_mem hmem
  rw [← hs'] at hpos
  exact mem_of_countList_pos hpos

theorem migrateLoop_preserves_kept (epollLink : Waiter → Nat)
    (rem kept : List Waiter) (heap : List TimerEntry) (errs : List (Nat × Nat))
    {w : Waiter} (hw : w ∈ kept) :
    w ∈ (migrateLoop epollLink rem kept heap errs).waiters := by
  induction rem generalizing kept heap errs with
  | nil =>
    simp [migrateLoop, hw]
  | cons x rest ih =>
    cases hb : x.backend with
    | epoll =>
      simp only [migrateLoop, hb]
      exact ih (x :: kept) heap errs (List.Mem.tail _ hw)
    | uring =>
      simp only [migrateLoop, hb]
      split
      · exact ih ({ x with backend := .epoll } :: kept) _ errs (List.Mem.tail _ hw)
      · exact ih kept _ _ hw

theorem migrateLoop_preserves_errs (epollLink : Waiter → Nat)
    (rem kept : List Waiter) (heap : List TimerEntry) (errs : List (Nat × Nat))
    {p : Nat × Nat} (hp : p ∈ errs) :
    p ∈ (migrateLoop epollLink rem kept heap errs).wokenWithErr := by
  induction rem generalizing kept heap errs with
  | nil =>
    simpa [migrateLoop] using hp
  | cons x rest ih =>
    cases hb : x.backend with
    | epoll =>
      simp only [migrateLoop, hb]
      exact ih (x :: kept) heap errs hp
    | uring =>
      simp only [migrateLoop, hb]
      split
      · exact ih ({ x with backend := .epoll } :: kept) _ errs hp
      · exact ih kept _ (errs ++ [(x.actor, epollLink x)]) (List.mem_append_left _ hp)

theorem migrateLoop_no_dropped (epollLink : Waiter → Nat)
    (rem kept : List Waiter) (heap : List TimerEntry) (errs : List (Nat × Nat))
    {w : Waiter} (hw : w ∈ rem) :
    { w with backend := .epoll } ∈ (migrateLoop epollLink rem kept heap errs).waiters ∨
    (w.backend = .uring ∧ epollLink w ≠ 0 ∧
      (w.actor, epollLink w) ∈ (migrateLoop epollLink rem kept heap errs).wokenWithErr) := by
  induction rem generalizing kept heap errs with
  | nil => cases hw
  | cons x rest ih =>
    cases hw with
    | head _ =>
      cases hb : w.backend with
      | epoll =>
        left
        simp only [migrateLoop, hb]
        have heq : ({ w with backend := .epoll } : Waiter) = w := by
          cases w; simp at hb; subst hb; rfl
        rw [heq]
        exact migrateLoop_preserves_kept epollLink rest (w :: kept) heap errs (List.Mem.head _)
      | uring =>
        simp only [migrateLoop, hb]
        split
        · left
          exact migrateLoop_preserves_kept epollLink rest ({ w with backend := .epoll } :: kept) _ errs (List.Mem.head _)
        · rename_i hne
          right
          refine ⟨trivial, hne, ?_⟩
          exact migrateLoop_preserves_errs epollLink rest kept _ (errs ++ [(w.actor, epollLink w)])
            (List.mem_append_right _ (List.Mem.head _))
    | tail _ htail =>
      cases hb : x.backend with
      | epoll =>
        simp only [migrateLoop, hb]
        exact ih (x :: kept) heap errs htail
      | uring =>
        simp only [migrateLoop, hb]
        split
        · exact ih ({ x with backend := .epoll } :: kept) _ errs htail
        · exact ih kept _ _ htail

/-- Pillar 4 Theorem (H1.3): EVERY original waiter is either still parked in
    epoll (with its exact original deadline preserved in both the waiter entry
    and the timer heap) OR woken with its non-zero error code in `wokenWithErr`
    (zero silently dropped waiters). -/
theorem migration_no_dropped_waiters (epollLink : Waiter → Nat)
    (ws : List Waiter) (heap : List TimerEntry) (err0 : List (Nat × Nat))
    (hsync : HeapSynced ws heap) {w : Waiter} (hw : w ∈ ws) :
    ({ w with backend := .epoll } ∈ (migrateWaiters epollLink ws heap err0).waiters ∧
      ∀ dl, w.deadline = some dl →
        ⟨w.actor, dl⟩ ∈ (migrateWaiters epollLink ws heap err0).timerHeap) ∨
    (w.backend = .uring ∧ epollLink w ≠ 0 ∧
      (w.actor, epollLink w) ∈ (migrateWaiters epollLink ws heap err0).wokenWithErr) := by
  rcases migrateLoop_no_dropped epollLink ws [] heap err0 hw with hkept | herr
  · left
    refine ⟨hkept, ?_⟩
    intro dl hdl
    exact @migration_deadline_preservation epollLink ws heap err0 hsync
      { w with backend := .epoll } dl hkept (by simpa using hdl)
  · exact Or.inr herr

/-- Per-FD reactor slot state (`acr_reactor_fdst[fd]` + TCP handle `+8` word). -/
structure FdSlot where
  owner : Option RingId
  gen : Nat
  slotWord : Nat
  watchToken : Option Nat
  deriving DecidableEq, Repr

/-- Full reactor state across rings, FD slots, shard waiter list, and timer heap. -/
structure ReactorState where
  ringGen : RingId → Nat
  slots : Nat → FdSlot
  waiters : List Waiter
  timerHeap : List TimerEntry
  woken : List (Nat × Nat)
  wokenWithErr : List (Nat × Nat)

def ReactorInit (s : ReactorState) : Prop :=
  (∀ r, s.ringGen r = 0) ∧
  (∀ fd, s.slots fd = ⟨none, 0, 0, none⟩) ∧
  s.waiters = [] ∧
  s.timerHeap = [] ∧
  s.woken = [] ∧
  s.wokenWithErr = []

/-- CQE validation predicate from `rt_acr_uring_harvest_locked` (`src/xa_acr_reactor.aln:895-896`):
    requires BOTH the FD slot's home ring (`owner`) AND its `watchToken` to match. -/
def cqeMatches (s : ReactorState) (r : RingId) (fd tok : Nat) : Prop :=
  (s.slots fd).owner = some r ∧ (s.slots fd).watchToken = some tok

/-- Remove every timer entry corresponding to a list of removed waiters. -/
def removeWaitersFromHeap (removed : List Waiter) (h : List TimerEntry) : List TimerEntry :=
  match removed with
  | [] => h
  | w :: ws =>
    let h1 := match w.deadline with
      | some dl => heapRemove ⟨w.actor, dl⟩ h
      | none => h
    removeWaitersFromHeap ws h1

theorem countList_removeWaitersFromHeap (removed : List Waiter) (h : List TimerEntry) (e : TimerEntry) :
    countList e (removeWaitersFromHeap removed h) = countList e h - countList e (timedEntries removed) := by
  induction removed generalizing h with
  | nil => simp [removeWaitersFromHeap, timedEntries, countList]
  | cons w ws ih =>
    cases hdl : w.deadline with
    | none =>
      simp only [removeWaitersFromHeap, timedEntries, hdl]
      exact ih h
    | some dl =>
      simp only [removeWaitersFromHeap, timedEntries, hdl, countList]
      rw [ih]
      by_cases he : e = ⟨w.actor, dl⟩
      · subst he
        rw [countList_heapRemove_same]
        simp
        omega
      · rw [countList_heapRemove_other he]
        have hne : (⟨w.actor, dl⟩ : TimerEntry) ≠ e := Ne.symm he
        simp [hne]

theorem countList_timedEntries_filter_partition (p : Waiter → Bool) (ws : List Waiter) (e : TimerEntry) :
    countList e (timedEntries (ws.filter p)) + countList e (timedEntries (ws.filter (fun w => !p w))) =
    countList e (timedEntries ws) := by
  induction ws with
  | nil => simp [timedEntries, countList]
  | cons w ws ih =>
    cases hp : p w <;> cases hdl : w.deadline <;> simp [List.filter, hp, timedEntries, hdl, countList] <;> omega

theorem heapSynced_after_drain (p : Waiter → Bool) {ws : List Waiter} {h : List TimerEntry}
    (hsync : HeapSynced ws h) :
    HeapSynced (ws.filter (fun w => !p w)) (removeWaitersFromHeap (ws.filter p) h) := by
  intro e
  rw [countList_removeWaitersFromHeap, hsync e]
  have hpart := countList_timedEntries_filter_partition p ws e
  omega

/-- Wake list produced from drained waiters. -/
def wakeWaiters (ws : List Waiter) : List (Nat × Nat) :=
  ws.map (fun w => (w.actor, w.fd))

/-- Predicates for draining waiters on `delFd` and `harvestCqeMatch`. -/
def isFdWaiter (fd : Nat) (w : Waiter) : Bool := decide (w.fd = fd)
def isUringFdWaiter (fd : Nat) (w : Waiter) : Bool := decide (w.fd = fd ∧ w.backend = .uring)

/-- Multishot `io_uring`, `delFd`, closing-bit, and live `io_uring -> epoll` migration transitions. -/
inductive ReactorStep : ReactorState → ReactorState → Prop where
  /-- Arm a multishot poll watch on `fd` on ring `r` (`rt_acr_uring_watch_locked:763-795`).
      Generation advances per-ring (`ringGen r + 1 < MAX_GEN`), setting `owner := some r`. -/
  | armWatch (s : ReactorState) (r : RingId) (fd : Nat)
      (hfd : fd < MAX_FD)
      (hgen : s.ringGen r + 1 < MAX_GEN) :
      ReactorStep s { s with
        ringGen := upd s.ringGen r (s.ringGen r + 1)
        slots := upd s.slots fd {
          owner := some r
          gen := s.ringGen r + 1
          slotWord := 0
          watchToken := some (mkToken (s.ringGen r + 1) fd) } }
  /-- Register a waiter `(actor, fd, backend, deadline)` in the shard waiter list
      and (if timed) push `(actor, deadline)` into `timerHeap`. -/
  | addWaiter (s : ReactorState) (w : Waiter) (hfd : w.fd < MAX_FD) :
      ReactorStep s { s with
        waiters := w :: s.waiters
        timerHeap := match w.deadline with
          | some dl => heapPush ⟨w.actor, dl⟩ s.timerHeap
          | none => s.timerHeap }
  /-- Mark TCP handle closing (`CLOSING_BIT = 2097152`) after `shutdown(fd, SHUT_RDWR)`
      (`src/xa_acr_reactor_net.aln`). -/
  | markClosing (s : ReactorState) (fd : Nat) :
      ReactorStep s { s with
        slots := upd s.slots fd {
          (s.slots fd) with slotWord := setClosingBit (s.slots fd).slotWord } }
  /-- `rt_acr_reactor_del_fd` (`src/xa_acr_reactor.aln:2029-2066`):
      keeps the slot's `gen` UNCHANGED (`:2041-2045`), clears `owner` (`:2061-2062`)
      and `watchToken` (`rt_acr_uring_forget_locked` at `:2037-2039`), does NOT advance
      `ringGen`, and drains waiters on `fd`. -/
  | delFd (s : ReactorState) (fd : Nat) (hfd : fd < MAX_FD) :
      ReactorStep s { s with
        slots := upd s.slots fd {
          (s.slots fd) with owner := none, slotWord := 0, watchToken := none }
        waiters := s.waiters.filter (fun w => !isFdWaiter fd w)
        timerHeap := removeWaitersFromHeap (s.waiters.filter (isFdWaiter fd)) s.timerHeap
        woken := s.woken ++ wakeWaiters (s.waiters.filter (isFdWaiter fd)) }
  /-- Harvest a matching CQE `(r, fd, tok, hasMore)` (`rt_acr_uring_harvest_locked:893-915`):
      requires BOTH `slot.owner == some r` AND `slot.watchToken == some tok`. -/
  | harvestCqeMatch (s : ReactorState) (r : RingId) (fd tok : Nat) (hasMore : Bool)
      (hfd : fd < MAX_FD)
      (hmatch : cqeMatches s r fd tok) :
      ReactorStep s { s with
        slots := upd s.slots fd {
          (s.slots fd) with
          watchToken := if hasMore then (s.slots fd).watchToken else none }
        waiters := s.waiters.filter (fun w => !isUringFdWaiter fd w)
        timerHeap := removeWaitersFromHeap (s.waiters.filter (isUringFdWaiter fd)) s.timerHeap
        woken := s.woken ++ wakeWaiters (s.waiters.filter (isUringFdWaiter fd)) }
  /-- Reject a stale CQE whose `(ring, token)` fails `cqeMatches`: no waiter is woken. -/
  | harvestCqeStale (s : ReactorState) (r : RingId) (fd tok : Nat)
      (hfd : fd < MAX_FD)
      (hmismatch : ¬ cqeMatches s r fd tok) :
      ReactorStep s s
  /-- Live `io_uring -> epoll` migration (`rt_acr_uring_migrate_locked:828-857`):
      disposes ring `r` (clearing `watchToken` on all slots owned by `r`) and
      executes the per-waiter `migrateWaiters` loop over `s.waiters` and `s.timerHeap`. -/
  | migrateToEpoll (s : ReactorState) (r : RingId) (epollLink : Waiter → Nat) :
      ReactorStep s { s with
        slots := fun fd =>
          if (s.slots fd).owner = some r then { (s.slots fd) with watchToken := none }
          else s.slots fd
        waiters := (migrateWaiters epollLink s.waiters s.timerHeap s.wokenWithErr).waiters
        timerHeap := (migrateWaiters epollLink s.waiters s.timerHeap s.wokenWithErr).timerHeap
        wokenWithErr := (migrateWaiters epollLink s.waiters s.timerHeap s.wokenWithErr).wokenWithErr }

inductive ReactorReachable : ReactorState → Prop where
  | init (s : ReactorState) (h : ReactorInit s) : ReactorReachable s
  | step (s t : ReactorState) (hr : ReactorReachable s) (hst : ReactorStep s t) :
      ReactorReachable t

structure ReactorInv (s : ReactorState) : Prop where
  ringGenBound : ∀ r, s.ringGen r < MAX_GEN
  slotGenLeRing : ∀ fd r, (s.slots fd).owner = some r → (s.slots fd).gen ≤ s.ringGen r
  tokenMatchesSlot : ∀ fd tok, (s.slots fd).watchToken = some tok →
    fd < MAX_FD ∧ ∃ r, (s.slots fd).owner = some r ∧
      tok = mkToken (s.slots fd).gen fd ∧ (s.slots fd).gen ≤ s.ringGen r
  heapSynced : HeapSynced s.waiters s.timerHeap

theorem reactor_init_inv {s : ReactorState} (h : ReactorInit s) : ReactorInv s := by
  obtain ⟨hrg, hsl, hw, hh, _, _⟩ := h
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro r; rw [hrg r]; decide
  · intro fd r ho; simp [hsl fd] at ho
  · intro fd tok htok; simp [hsl fd] at htok
  · intro e; simp [hw, hh, timedEntries, countList]

theorem reactor_step_inv {s s' : ReactorState} (hi : ReactorInv s) (hst : ReactorStep s s') :
    ReactorInv s' := by
  cases hst with
  | armWatch r fd hfd hgen =>
    refine ⟨?_, ?_, ?_, hi.heapSynced⟩
    · intro r'
      by_cases hr : r' = r
      · subst hr; simp [hgen]
      · simp [hr, hi.ringGenBound r']
    · intro x r' ho
      by_cases hx : x = fd
      · subst hx
        simp at ho
        subst ho
        simp
      · simp [hx] at ho ⊢
        by_cases hr : r' = r
        · subst hr; simp; have := hi.slotGenLeRing x r' ho; omega
        · simp [hr]; exact hi.slotGenLeRing x r' ho
    · intro x tok htok
      by_cases hx : x = fd
      · subst hx
        simp at htok
        refine ⟨hfd, r, by simp, ?_, by simp⟩
        simp [htok]
      · simp [hx] at htok ⊢
        obtain ⟨hxlt, r', ho, htokEq, hle⟩ := hi.tokenMatchesSlot x tok htok
        refine ⟨hxlt, r', ho, htokEq, ?_⟩
        by_cases hr : r' = r
        · subst hr; simp; omega
        · simp [hr]; exact hle
  | addWaiter w hfd =>
    refine ⟨hi.ringGenBound, hi.slotGenLeRing, hi.tokenMatchesSlot, ?_⟩
    intro e
    cases hdl : w.deadline with
    | none =>
      simp [hdl, timedEntries, hi.heapSynced e]
    | some dl =>
      simp only [hdl, timedEntries, countList]
      by_cases he : e = ⟨w.actor, dl⟩
      · subst he
        rw [countList_heapPush_same, hi.heapSynced ⟨w.actor, dl⟩]
        simp; omega
      · rw [countList_heapPush_other he, hi.heapSynced e]
        have hne : (⟨w.actor, dl⟩ : TimerEntry) ≠ e := Ne.symm he
        simp [hne]
  | markClosing fd =>
    refine ⟨hi.ringGenBound, ?_, ?_, hi.heapSynced⟩
    · intro x r ho
      by_cases hx : x = fd
      · subst hx; simp at ho ⊢; exact hi.slotGenLeRing x r ho
      · simp [hx] at ho ⊢; exact hi.slotGenLeRing x r ho
    · intro x tok htok
      by_cases hx : x = fd
      · subst hx; simp at htok ⊢; exact hi.tokenMatchesSlot x tok htok
      · simp [hx] at htok ⊢; exact hi.tokenMatchesSlot x tok htok
  | delFd fd hfd =>
    refine ⟨hi.ringGenBound, ?_, ?_, heapSynced_after_drain _ hi.heapSynced⟩
    · intro x r ho
      by_cases hx : x = fd
      · subst hx; simp at ho
      · simp [hx] at ho ⊢; exact hi.slotGenLeRing x r ho
    · intro x tok htok
      by_cases hx : x = fd
      · subst hx; simp at htok
      · simp [hx] at htok ⊢; exact hi.tokenMatchesSlot x tok htok
  | harvestCqeMatch r fd tok hasMore hfd hmatch =>
    refine ⟨hi.ringGenBound, ?_, ?_, heapSynced_after_drain _ hi.heapSynced⟩
    · intro x r' ho
      by_cases hx : x = fd
      · subst hx; simp at ho ⊢; exact hi.slotGenLeRing x r' ho
      · simp [hx] at ho ⊢; exact hi.slotGenLeRing x r' ho
    · intro x t ht
      by_cases hx : x = fd
      · subst hx
        cases hasMore
        · simp at ht
        · simp at ht ⊢; exact hi.tokenMatchesSlot x t ht
      · simp [hx] at ht ⊢; exact hi.tokenMatchesSlot x t ht
  | harvestCqeStale r fd tok hfd hmismatch =>
    exact hi
  | migrateToEpoll r epollLink =>
    refine ⟨hi.ringGenBound, ?_, ?_, migration_heap_synced epollLink s.waiters s.timerHeap s.wokenWithErr hi.heapSynced⟩
    · intro x r' ho
      by_cases hown : (s.slots x).owner = some r
      · simp [hown] at ho ⊢; subst ho; exact hi.slotGenLeRing x r hown
      · simp [hown] at ho ⊢; exact hi.slotGenLeRing x r' ho
    · intro x tok htok
      by_cases hown : (s.slots x).owner = some r
      · simp [hown] at htok
      · simp [hown] at htok ⊢; exact hi.tokenMatchesSlot x tok htok

theorem reactor_reachable_inv {s : ReactorState} (hr : ReactorReachable s) : ReactorInv s := by
  induction hr with
  | init _ h => exact reactor_init_inv h
  | step _ _ _ hst ih => exact reactor_step_inv ih hst

/-- Pillar 4 Theorem (M3): every reachable `watchToken` stays strictly below `2^64`. -/
theorem reachable_tokens_bounded {s : ReactorState} (hr : ReactorReachable s)
    {fd tok : Nat} (htok : (s.slots fd).watchToken = some tok) :
    tok < U64_LIMIT := by
  have hi := reactor_reachable_inv hr
  obtain ⟨hfd, r, _, htokEq, hle⟩ := hi.tokenMatchesSlot fd tok htok
  have hrg : s.ringGen r < MAX_GEN := hi.ringGenBound r
  have hg : (s.slots fd).gen < MAX_GEN := Nat.lt_of_le_of_lt hle hrg
  have hfd' : fd < 131071 := by unfold MAX_FD at hfd; omega
  rw [htokEq]
  exact (mkToken_bounded_inj hg hg hfd' hfd').1

/-- Wave 11C (review finding L1): every reachable `watchToken` stays strictly below `2^60`, so it
    never carries a completion kind tag in bits 60..62 nor the bit-63 cancel sign. -/
theorem reachable_tokens_below_kind_tags {s : ReactorState} (hr : ReactorReachable s)
    {fd tok : Nat} (htok : (s.slots fd).watchToken = some tok) :
    tok < KIND_TAG_FLOOR := by
  have hi := reactor_reachable_inv hr
  obtain ⟨hfd, r, _, htokEq, hle⟩ := hi.tokenMatchesSlot fd tok htok
  have hg : (s.slots fd).gen < MAX_GEN := Nat.lt_of_le_of_lt hle (hi.ringGenBound r)
  have hfd' : fd < 131071 := by unfold MAX_FD at hfd; omega
  rw [htokEq, KIND_TAG_FLOOR_eq]
  exact (mkToken_lt_2pow60 hg hfd').1

/-- Pillar 4 Theorem (M2): a stale CQE from an old ring (rehomed or unowned FD)
    OR from an old generation on the same ring (`oldGen < slot.gen`) can NEVER
    match `cqeMatches` and can NEVER wake a waiter on a rehomed or reused FD. -/
theorem stale_cqe_rejected_on_rehome_or_reuse {s : ReactorState} (hr : ReactorReachable s)
    {r : RingId} {fd : Nat} :
    (∀ tok, (s.slots fd).owner ≠ some r → ¬ cqeMatches s r fd tok) ∧
    (∀ oldGen, oldGen < (s.slots fd).gen → ¬ cqeMatches s r fd (mkToken oldGen fd)) := by
  constructor
  · intro tok hne ⟨hown, _⟩
    exact hne hown
  · intro oldGen hlt ⟨_, htok⟩
    have hi := reactor_reachable_inv hr
    obtain ⟨hfd, r', _, htokEq, hle⟩ := hi.tokenMatchesSlot fd (mkToken oldGen fd) htok
    have hgCur : (s.slots fd).gen < MAX_GEN := Nat.lt_of_le_of_lt hle (hi.ringGenBound r')
    have hgOld : oldGen < MAX_GEN := Nat.lt_trans hlt hgCur
    have hfd' : fd < 131071 := by unfold MAX_FD at hfd; omega
    have ⟨hgenEq, _⟩ := (mkToken_bounded_inj hgOld hgCur hfd' hfd').2 htokEq
    omega

/-- End-to-end reuse & cross-ring rehome witness:
    after `armWatch` on `r1` at `g1 = ringGen r1 + 1`, `delFd` keeps `slot.gen = g1`
    unchanged and clears `owner`/`watchToken`; then:
    1. Re-arming on the SAME ring `r1` advances `ringGen r1` to `g1 + 1`, rejecting
       stale CQE `(r1, mkToken g1 fd)`.
    2. Re-arming on a DIFFERENT ring `r2 ≠ r1` rejects stale CQE `(r1, mkToken g1 fd)`
       via the `owner` check even if `r2` happens to issue the exact same generation `g1`. -/
theorem delFd_then_rehome_or_reuse_rejects_stale_cqe {s0 : ReactorState}
    (hr0 : ReactorReachable s0) {r1 r2 : RingId} {fd : Nat}
    (hne : r2 ≠ r1) (hfd : fd < MAX_FD)
    (hgen1 : s0.ringGen r1 + 2 < MAX_GEN) (hgen2 : s0.ringGen r2 + 1 < MAX_GEN) :
    ∃ s1 s2 sSame sRehome,
      ReactorStep s0 s1 ∧ ReactorStep s1 s2 ∧
      ReactorStep s2 sSame ∧ ReactorStep s2 sRehome ∧
      (s2.slots fd).gen = s0.ringGen r1 + 1 ∧
      cqeMatches s1 r1 fd (mkToken (s0.ringGen r1 + 1) fd) ∧
      ¬ cqeMatches sSame r1 fd (mkToken (s0.ringGen r1 + 1) fd) ∧
      ¬ cqeMatches sRehome r1 fd (mkToken (s0.ringGen r1 + 1) fd) := by
  let g1 := s0.ringGen r1 + 1
  let s1 : ReactorState := { s0 with
    ringGen := upd s0.ringGen r1 g1
    slots := upd s0.slots fd {
      owner := some r1, gen := g1, slotWord := 0, watchToken := some (mkToken g1 fd) } }
  let s2 : ReactorState := { s1 with
    slots := upd s1.slots fd { (s1.slots fd) with owner := none, slotWord := 0, watchToken := none }
    waiters := s1.waiters.filter (fun w => !isFdWaiter fd w)
    timerHeap := removeWaitersFromHeap (s1.waiters.filter (isFdWaiter fd)) s1.timerHeap
    woken := s1.woken ++ wakeWaiters (s1.waiters.filter (isFdWaiter fd)) }
  let sSame : ReactorState := { s2 with
    ringGen := upd s2.ringGen r1 (s2.ringGen r1 + 1)
    slots := upd s2.slots fd {
      owner := some r1, gen := s2.ringGen r1 + 1, slotWord := 0,
      watchToken := some (mkToken (s2.ringGen r1 + 1) fd) } }
  let sRehome : ReactorState := { s2 with
    ringGen := upd s2.ringGen r2 (s2.ringGen r2 + 1)
    slots := upd s2.slots fd {
      owner := some r2, gen := s2.ringGen r2 + 1, slotWord := 0,
      watchToken := some (mkToken (s2.ringGen r2 + 1) fd) } }
  have st1 : ReactorStep s0 s1 := .armWatch s0 r1 fd hfd (by omega)
  have st2 : ReactorStep s1 s2 := .delFd s1 fd hfd
  have stSame : ReactorStep s2 sSame := .armWatch s2 r1 fd hfd (by dsimp [s2, s1, g1]; simp; omega)
  have stRehome : ReactorStep s2 sRehome := .armWatch s2 r2 fd hfd (by dsimp [s2, s1]; simp [hne]; omega)
  have hr1 : ReactorReachable s1 := .step s0 s1 hr0 st1
  have hr2 : ReactorReachable s2 := .step s1 s2 hr1 st2
  have hrSame : ReactorReachable sSame := .step s2 sSame hr2 stSame
  have hrRehome : ReactorReachable sRehome := .step s2 sRehome hr2 stRehome
  refine ⟨s1, s2, sSame, sRehome, st1, st2, stSame, stRehome, by simp [s2, s1, g1],
    ⟨by simp [s1], by simp [s1, g1]⟩, ?_, ?_⟩
  · exact (stale_cqe_rejected_on_rehome_or_reuse hrSame).2 g1 (by simp [sSame, s2, s1, g1])
  · exact (stale_cqe_rejected_on_rehome_or_reuse hrRehome).1 (mkToken g1 fd) (by simp [sRehome, hne])

/-- Pillar 4 Theorem (L1): state-transition connection between `ReactorStep.markClosing`
    and `classifyRead`. Setting bit `2097152` via `markClosing` forces a 0-byte read
    to return `ReadOutcome.closed`, while a fresh open watch (`armWatch`) maps a
    0-byte read to `ReadOutcome.eof`. -/
theorem close_then_zero_read_is_closed (s : ReactorState) (fd : Nat) :
    (∀ s', s' = { s with slots := upd s.slots fd { (s.slots fd) with slotWord := setClosingBit (s.slots fd).slotWord } } →
      ReactorStep s s' ∧ classifyRead 0 (s'.slots fd).slotWord = .closed) ∧
    (∀ r s', fd < MAX_FD → s.ringGen r + 1 < MAX_GEN →
      s' = { s with
        ringGen := upd s.ringGen r (s.ringGen r + 1)
        slots := upd s.slots fd {
          owner := some r, gen := s.ringGen r + 1, slotWord := 0,
          watchToken := some (mkToken (s.ringGen r + 1) fd) } } →
      ReactorStep s s' ∧ classifyRead 0 (s'.slots fd).slotWord = .eof) := by
  constructor
  · intro s' hs'
    subst hs'
    refine ⟨.markClosing s fd, ?_⟩
    simp [classifyRead, isClosingBit_setClosingBit]
  · intro r s' hfd hgen hs'
    subst hs'
    refine ⟨.armWatch s r fd hfd hgen, ?_⟩
    simp [classifyRead, isClosingBit, CLOSING_BIT]

/-- Pillar 4 Theorem (H1.4): state-transition theorem connecting `ReactorStep.migrateToEpoll`
    to `migration_no_dropped_waiters`, `migration_clears_uring_waiters`, and
    `migration_deadline_preservation` on any reachable `ReactorState`. -/
theorem migrateToEpoll_sound {s : ReactorState} (hr : ReactorReachable s)
    (r : RingId) (epollLink : Waiter → Nat) :
    let res := migrateWaiters epollLink s.waiters s.timerHeap s.wokenWithErr
    let s' : ReactorState := { s with
      slots := fun fd =>
        if (s.slots fd).owner = some r then { (s.slots fd) with watchToken := none }
        else s.slots fd
      waiters := res.waiters
      timerHeap := res.timerHeap
      wokenWithErr := res.wokenWithErr }
    ReactorStep s s' ∧
    (∀ w ∈ s'.waiters, w.backend = .epoll) ∧
    HeapSynced s'.waiters s'.timerHeap ∧
    (∀ w ∈ s.waiters,
      ({ w with backend := .epoll } ∈ s'.waiters ∧
        ∀ dl, w.deadline = some dl → ⟨w.actor, dl⟩ ∈ s'.timerHeap) ∨
      (w.backend = .uring ∧ epollLink w ≠ 0 ∧ (w.actor, epollLink w) ∈ s'.wokenWithErr)) := by
  have hsync := (reactor_reachable_inv hr).heapSynced
  refine ⟨.migrateToEpoll s r epollLink,
    migration_clears_uring_waiters epollLink s.waiters s.timerHeap s.wokenWithErr,
    migration_heap_synced epollLink s.waiters s.timerHeap s.wokenWithErr hsync,
    fun w hw => migration_no_dropped_waiters epollLink s.waiters s.timerHeap s.wokenWithErr hsync hw⟩

end ReactorUring

/-! =========================================================================
    Axiom Audit (only standard Lean core axioms: propext, Quot.sound, Classical.choice)
    ========================================================================= -/
#print axioms DekkerRunnext.reachable_inv
#print axioms DekkerRunnext.dekker_no_stranded_actor
#print axioms DekkerRunnext.dekker_zero_nappers_must_signal
#print axioms DekkerRunnext.dekker_both_outcomes_reachable
#print axioms DekkerRunnext.broken_no_fence_counterexample
#print axioms DirectSlot.runtimeHasRoom_iff_exact
#print axioms DirectSlot.reachable_inv
#print axioms DirectSlot.direct_slot_fifo_equivalence
#print axioms DirectSlot.direct_slot_trace_fifo
#print axioms DirectSlot.direct_slot_gc_safe
#print axioms DirectSlot.direct_slot_exact_mbox_bound
#print axioms DirectSlot.direct_slot_signal_never_dropped_at_cap
#print axioms DirectSlot.direct_slot_data_rejected_at_cap
#print axioms DirectSlot.direct_slot_packed_len_conservation
#print axioms DirectSlot.direct_slot_recv_classify_and_mode5_sound
#print axioms KillAndDestCache.kill_reachable_inv
#print axioms KillAndDestCache.kill_under_mlk_no_lost_kill
#print axioms KillAndDestCache.kill_both_interleavings_reachable
#print axioms KillAndDestCache.dest_cache_refcount_conservation
#print axioms KillAndDestCache.dest_cache_pinned_pos
#print axioms ReactorUring.mkToken_bounded_inj
#print axioms ReactorUring.MAX_GEN_eq
#print axioms ReactorUring.KIND_TAG_FLOOR_eq
#print axioms ReactorUring.mkToken_lt_2pow60
#print axioms ReactorUring.mkToken_cap_tight
#print axioms ReactorUring.reachable_tokens_below_kind_tags
#print axioms ReactorUring.migration_clears_uring_waiters
#print axioms ReactorUring.migration_heap_synced
#print axioms ReactorUring.migration_deadline_preservation
#print axioms ReactorUring.migration_no_dropped_waiters
#print axioms ReactorUring.reactor_reachable_inv
#print axioms ReactorUring.reachable_tokens_bounded
#print axioms ReactorUring.stale_cqe_rejected_on_rehome_or_reuse
#print axioms ReactorUring.delFd_then_rehome_or_reuse_rejects_stale_cqe
#print axioms ReactorUring.close_then_zero_read_is_closed
#print axioms ReactorUring.migrateToEpoll_sound
#print axioms upd_same
#print axioms upd_other
#print axioms DekkerRunnext.init_inv
#print axioms DekkerRunnext.step_inv
#print axioms DirectSlot.init_inv
#print axioms DirectSlot.step_inv
#print axioms KillAndDestCache.kill_init_inv
#print axioms KillAndDestCache.kill_step_inv
#print axioms KillAndDestCache.countPins_zero
#print axioms KillAndDestCache.countPins_upd_go
#print axioms KillAndDestCache.countPins_upd
#print axioms KillAndDestCache.countPins_pos_of_eq
#print axioms KillAndDestCache.cache_init_inv
#print axioms KillAndDestCache.cache_step_inv
#print axioms ReactorUring.isClosingBit_setClosingBit
#print axioms ReactorUring.countList_append
#print axioms ReactorUring.countList_reverse
#print axioms ReactorUring.mem_of_countList_pos
#print axioms ReactorUring.countList_pos_of_mem
#print axioms ReactorUring.countList_heapRemove_same
#print axioms ReactorUring.countList_heapRemove_other
#print axioms ReactorUring.countList_heapPush_same
#print axioms ReactorUring.countList_heapPush_other
#print axioms ReactorUring.timedEntries_append
#print axioms ReactorUring.countList_timedEntries_reverse
#print axioms ReactorUring.mem_timedEntries_of_mem
#print axioms ReactorUring.migrateLoop_clears_uring
#print axioms ReactorUring.migrateLoop_heapSynced
#print axioms ReactorUring.migrateLoop_preserves_kept
#print axioms ReactorUring.migrateLoop_preserves_errs
#print axioms ReactorUring.migrateLoop_no_dropped
#print axioms ReactorUring.countList_removeWaitersFromHeap
#print axioms ReactorUring.countList_timedEntries_filter_partition
#print axioms ReactorUring.heapSynced_after_drain
#print axioms ReactorUring.reactor_init_inv
#print axioms ReactorUring.reactor_step_inv

end DirectHandoff
