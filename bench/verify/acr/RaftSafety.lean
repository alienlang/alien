/-
  RaftSafety.lean
  Kernel-checked transition-system model of the ACR Raft protocol (lib/acr_raft.aln).

  The model is an inductive reachable-state transition system over a finite cluster of
  `n` replicas. Each `Step` constructor is one atomic Raft action as implemented by the
  replica actors: StartElection, Vote (RequestVote with the log up-to-date check),
  BecomeLeader (strict vote quorum), AppendEntry (leader appends a current-term entry,
  including the election no-op), ReplicateEntries (AppendEntries with prev-term check and
  conflict-only truncation), CommitCurrentTerm (Figure 8: only a current-term entry held by
  a quorum still in the leader's term commits directly), Compact (local snapshot of a
  committed prefix), and InstallSnapshot. ReplicateEntries and InstallSnapshot deliver a
  prefix of any elected leader's log as of any moment of its leadership, so late, duplicated
  and reordered RPCs from deposed leaders are part of the model.

  Every safety property is proved by induction over `Reachable` from a single inductive
  invariant (`Inv`). The development has no proof holes and no native evaluation; it relies
  only on the kernel's standard axioms (propext, Classical.choice, Quot.sound):
    * election_safety       at most one leader per term
    * log_matching          equal index and term imply equal prefixes
    * leader_completeness   committed entries are in every later leader's log (Figure 8)
    * state_machine_safety  no two different entries commit at one index
    * snapshot_monotonic    snapshot indices never decrease
    * snapshot_committed    snapshots only cover committed log prefixes

  Abstraction notes (documented gaps between the model and the Alien implementation):
    * Each RPC is handled atomically by its receiver. Loss is a step that never fires;
      duplication, reordering and delay are steps that fire later from a leader's history.
    * A replica's log is modeled in full; compaction is tracked by the `snap` index, so a
      compacted prefix is the snapshot contents.
    * Merging AppendEntries is "keep the follower log when the shipped prefix is already a
      prefix of it, else replace with the shipped prefix", which equals the implementation's
      conflict-only truncation whenever Log Matching holds (it is an invariant here).
    * CommitCurrentTerm requires the witnessing quorum to still hold the entry and still be
      in the leader's term at the commit step (the leader's acknowledgements are folded into
      one atomic step), as in standard abstract Raft specifications.
    * Crash and restart are not separate steps: a crashed replica simply takes no steps, and
      restart resets only volatile state (commit index, applied kv) that the model omits.
    * Commands are an arbitrary type `C`; the key/value state machine is not modeled.
-/

namespace RaftSafety

/-! ## Quorums -/

/-- Exact cardinality of a decidable node subset. -/
def quorumSize {n : Nat} (members : Fin n → Bool) : Nat :=
  (List.finRange n).filter members |>.length

/-- A node subset containing strictly more than half of the cluster. -/
def IsMajority {n : Nat} (members : Fin n → Bool) : Prop :=
  n < quorumSize members + quorumSize members

/-- Two quantities that each exceed half of n sum to strictly more than n. -/
theorem twiceMajorities (n left right : Nat)
    (leftStrict : n < left + left)
    (rightStrict : n < right + right) : n < left + right := by
  cases Nat.le_total left right with
  | inl leftLeRight =>
    exact Nat.lt_of_lt_of_le leftStrict (Nat.add_le_add_left leftLeRight left)
  | inr rightLeLeft =>
    exact Nat.lt_of_lt_of_le rightStrict (Nat.add_le_add_right rightLeLeft right)

/-- Constructive finite pigeonhole lemma: two Boolean subsets of a list either share a
witness element or their filtered sizes sum to at most the list length. -/
theorem overlapOrBound {α : Type} (left right : α → Bool) (nodes : List α) :
    (∃ node, node ∈ nodes ∧ left node = true ∧ right node = true) ∨
      (nodes.filter left).length + (nodes.filter right).length ≤ nodes.length := by
  induction nodes with
  | nil => exact Or.inr (by simp)
  | cons node tail ih =>
    cases inLeft : left node with
    | false =>
      cases inRight : right node with
      | false =>
        cases ih with
        | inl found =>
          obtain ⟨w, mem, wl, wr⟩ := found
          exact Or.inl ⟨w, by simp [mem], wl, wr⟩
        | inr bound =>
          exact Or.inr (by simpa [inLeft, inRight] using Nat.le.step bound)
      | true =>
        cases ih with
        | inl found =>
          obtain ⟨w, mem, wl, wr⟩ := found
          exact Or.inl ⟨w, by simp [mem], wl, wr⟩
        | inr bound =>
          exact Or.inr (by
            simpa [inLeft, inRight, Nat.add_assoc] using Nat.add_le_add_right bound 1)
    | true =>
      cases inRight : right node with
      | false =>
        cases ih with
        | inl found =>
          obtain ⟨w, mem, wl, wr⟩ := found
          exact Or.inl ⟨w, by simp [mem], wl, wr⟩
        | inr bound =>
          have shifted := Nat.add_le_add_right bound 1
          exact Or.inr (by
            simpa [inLeft, inRight, Nat.add_assoc, Nat.add_comm, Nat.add_left_comm] using shifted)
      | true =>
        exact Or.inl ⟨node, by simp, inLeft, inRight⟩

/-- Any two strict majorities of the same finite cluster intersect at some node. -/
theorem quorum_intersection {n : Nat} {left right : Fin n → Bool}
    (hl : IsMajority left) (hr : IsMajority right) :
    ∃ node : Fin n, left node = true ∧ right node = true := by
  cases overlapOrBound left right (List.finRange n) with
  | inl found =>
    obtain ⟨node, _, inLeft, inRight⟩ := found
    exact ⟨node, inLeft, inRight⟩
  | inr bound =>
    have tooMany : n < quorumSize left + quorumSize right :=
      twiceMajorities n (quorumSize left) (quorumSize right) hl hr
    have within : quorumSize left + quorumSize right ≤ n := by
      simpa [quorumSize] using bound
    exact False.elim ((Nat.not_lt_of_ge within) tooMany)

/-! ## Logs -/

/-- One replicated Raft log entry. -/
structure Entry (C : Type) where
  term : Nat
  cmd : C

/-- A 0-indexed chronological Raft log (list position `k` is Raft index `k + 1`). -/
abbrev Log (C : Type) := List (Entry C)

/-- Term of the last log entry, or 0 for an empty log (matches `raftnodestate-last-term`). -/
def lastTerm {C : Type} (l : Log C) : Nat :=
  match l[l.length - 1]? with
  | some e => e.term
  | none => 0

/-- Raft's term-first log freshness check used by RequestVote (`raft-log-up-to-date`). -/
def UpToDate {C : Type} (cand voter : Log C) : Prop :=
  lastTerm voter < lastTerm cand ∨
    (lastTerm cand = lastTerm voter ∧ voter.length ≤ cand.length)

/-- Entry terms are non-decreasing along a log. -/
def Sorted {C : Type} (l : Log C) : Prop :=
  ∀ (i j : Nat) (x y : Entry C), i ≤ j → l[i]? = some x → l[j]? = some y → x.term ≤ y.term

/-- AppendEntries prevLogIndex/prevLogTerm consistency check for a shipped prefix of length p. -/
def PrevOk {C : Type} (leader follower : Log C) (p : Nat) : Prop :=
  p = 0 ∨ ∃ x y, leader[p - 1]? = some x ∧ follower[p - 1]? = some y ∧ x.term = y.term

/-- Follower log after receiving the leader prefix of length m with conflict-only truncation. -/
def Merge {C : Type} (leader follower : Log C) (m : Nat) (result : Log C) : Prop :=
  (leader.take m <+: follower ∧ result = follower) ∨
    (¬ leader.take m <+: follower ∧ result = leader.take m)

/-! ## Cluster State and Transitions -/

/-- Replica role. -/
inductive Role where
  | follower
  | candidate
  | leader
  deriving DecidableEq

/-- Point update of a function. -/
def upd {α β : Type} [DecidableEq α] (f : α → β) (a : α) (b : β) : α → β :=
  fun x => if x = a then b else f x

/-- Record one vote (voter, term) ↦ candidate. -/
def updVote {n : Nat} (votes : Fin n → Nat → Option (Fin n)) (v : Fin n) (t : Nat)
    (c : Fin n) : Fin n → Nat → Option (Fin n) :=
  fun x T => if x = v ∧ T = t then some c else votes x T

/-- Global cluster state. `isLeader`, `hist` and `committed` are history variables:
`isLeader t c` records that `c` won term `t`, `hist t` is the log of term `t`'s leader
(append-only while it leads), and `committed k e Q` records a direct Figure 8 commit of
entry `e` at index `k` witnessed by quorum `Q`. -/
structure ClusterState (n : Nat) (C : Type) where
  term : Fin n → Nat
  role : Fin n → Role
  votes : Fin n → Nat → Option (Fin n)
  log : Fin n → Log C
  snap : Fin n → Nat
  isLeader : Nat → Fin n → Prop
  hist : Nat → Log C
  committed : Nat → Entry C → (Fin n → Bool) → Prop

/-- Initial state: all followers in term 0 with empty logs, no votes and no commits. -/
def initState (n : Nat) (C : Type) : ClusterState n C where
  term := fun _ => 0
  role := fun _ => .follower
  votes := fun _ _ => none
  log := fun _ => []
  snap := fun _ => 0
  isLeader := fun _ _ => False
  hist := fun _ => []
  committed := fun _ _ _ => False

/-- One atomic Raft action. -/
inductive Step {n : Nat} {C : Type} : ClusterState n C → ClusterState n C → Prop where
  /-- Election timeout: move to a higher term as candidate and vote for self. -/
  | startElection (s : ClusterState n C) (c : Fin n) (t : Nat) (hgt : s.term c < t) :
      Step s { s with
        term := upd s.term c t
        role := upd s.role c .candidate
        votes := updVote s.votes c t c }
  /-- RequestVote granted: voter has not voted in `t` and the candidate's log is up to date. -/
  | vote (s : ClusterState n C) (v c : Fin n) (t : Nat)
      (hle : s.term v ≤ t) (hnone : s.votes v t = none)
      (hct : s.term c = t) (hcand : s.role c = .candidate)
      (hutd : UpToDate (s.log c) (s.log v)) :
      Step s { s with
        term := upd s.term v t
        role := upd s.role v .follower
        votes := updVote s.votes v t c }
  /-- A candidate holding votes from a strict majority in its term becomes leader. -/
  | becomeLeader (s : ClusterState n C) (c : Fin n) (t : Nat) (Q : Fin n → Bool)
      (hQ : IsMajority Q) (hcand : s.role c = .candidate) (hct : s.term c = t)
      (hvotes : ∀ v, Q v = true → s.votes v t = some c) :
      Step s { s with
        role := upd s.role c .leader
        isLeader := fun T x => s.isLeader T x ∨ (T = t ∧ x = c)
        hist := upd s.hist t (s.log c) }
  /-- A leader appends a current-term entry (client command or the election no-op). -/
  | appendEntry (s : ClusterState n C) (c : Fin n) (cmd : C) (hl : s.role c = .leader) :
      Step s { s with
        log := upd s.log c (s.log c ++ [⟨s.term c, cmd⟩])
        hist := upd s.hist (s.term c) (s.hist (s.term c) ++ [⟨s.term c, cmd⟩]) }
  /-- AppendEntries delivery. The message carries a prefix of the log of the leader `src`
  elected in term `T`, as of any moment of its leadership (`hist T` only grows), so late,
  duplicated, and reordered messages from deposed leaders are included. The receiver accepts
  when its term is not higher than `T`. -/
  | replicate (s : ClusterState n C) (T : Nat) (src dst : Fin n) (p m : Nat) (newLog : Log C)
      (hl : s.isLeader T src) (hne : src ≠ dst) (hterm : s.term dst ≤ T)
      (hpm : p ≤ m) (hm : m ≤ (s.hist T).length)
      (hprev : PrevOk (s.hist T) (s.log dst) p)
      (hmerge : Merge (s.hist T) (s.log dst) m newLog) :
      Step s { s with
        term := upd s.term dst T
        role := upd s.role dst .follower
        log := upd s.log dst newLog }
  /-- Figure 8 commit: a current-term entry held by a quorum still in the leader's term. -/
  | commit (s : ClusterState n C) (c : Fin n) (k : Nat) (e : Entry C) (Q : Fin n → Bool)
      (hl : s.role c = .leader) (hk : (s.log c)[k]? = some e) (hterm : e.term = s.term c)
      (hQ : IsMajority Q)
      (hrep : ∀ v, Q v = true → (s.log v)[k]? = some e ∧ s.term v = s.term c) :
      Step s { s with
        committed := fun k' e' Q' => s.committed k' e' Q' ∨ (k' = k ∧ e' = e ∧ Q' = Q) }
  /-- Local compaction of a prefix covered by a committed entry the replica holds. -/
  | compact (s : ClusterState n C) (v : Fin n) (i k : Nat) (e : Entry C) (Q : Fin n → Bool)
      (hc : s.committed k e Q) (hk : (s.log v)[k]? = some e) (hi : i ≤ k + 1) :
      Step s { s with snap := upd s.snap v (max (s.snap v) i) }
  /-- InstallSnapshot delivery (possibly late) from the leader of term `T`: installs a snapshot
  of index `i` with the shipped prefix through a committed entry at index `k` (`i ≤ k + 1`). -/
  | installSnapshot (s : ClusterState n C) (T : Nat) (src dst : Fin n) (i k : Nat)
      (e : Entry C) (Q : Fin n → Bool) (newLog : Log C)
      (hl : s.isLeader T src) (hne : src ≠ dst) (hterm : s.term dst ≤ T)
      (hc : s.committed k e Q) (hk : (s.hist T)[k]? = some e) (hi : i ≤ k + 1)
      (hmerge : Merge (s.hist T) (s.log dst) (k + 1) newLog) :
      Step s { s with
        term := upd s.term dst T
        role := upd s.role dst .follower
        log := upd s.log dst newLog
        snap := upd s.snap dst (max (s.snap dst) i) }

/-- States reachable from `initState` by finitely many steps. -/
inductive Reachable {n : Nat} {C : Type} : ClusterState n C → Prop where
  | init : Reachable (initState n C)
  | step {s s' : ClusterState n C} : Reachable s → Step s s' → Reachable s'

/-! ## Basic Lemmas -/

section Basic
variable {α β : Type}

@[simp] theorem upd_same [DecidableEq α] (f : α → β) (a : α) (b : β) : upd f a b a = b := by
  simp [upd]

theorem upd_ne [DecidableEq α] (f : α → β) {a x : α} (b : β) (h : x ≠ a) : upd f a b x = f x := by
  simp [upd, h]

theorem getElem?_lt {l : List α} {i : Nat} {a : α} (h : l[i]? = some a) : i < l.length := by
  rcases List.getElem?_eq_some_iff.mp h with ⟨hi, _⟩
  exact hi

theorem eq_of_take {l₁ l₂ : List α} {m i : Nat} (h : l₁.take m = l₂.take m) (hi : i < m) :
    l₁[i]? = l₂[i]? := by
  rw [← List.getElem?_take_of_lt hi, h, List.getElem?_take_of_lt hi]

theorem prefix_getElem? {l₁ l₂ : List α} {i : Nat} {a : α} (h : l₁ <+: l₂)
    (hi : l₁[i]? = some a) : l₂[i]? = some a := by
  obtain ⟨t, rfl⟩ := h
  rw [List.getElem?_append_left (getElem?_lt hi)]
  exact hi

theorem take_getElem? {l : List α} {m i : Nat} {a : α} (h : (l.take m)[i]? = some a) :
    i < m ∧ l[i]? = some a := by
  have hi := getElem?_lt h
  rw [List.length_take] at hi
  have him : i < m := Nat.lt_of_lt_of_le hi (Nat.min_le_left _ _)
  exact ⟨him, by rw [← List.getElem?_take_of_lt him]; exact h⟩

theorem append_one_getElem? {l : List α} {x y : α} {j : Nat} (h : (l ++ [x])[j]? = some y) :
    (j < l.length ∧ l[j]? = some y) ∨ (j = l.length ∧ y = x) := by
  by_cases hj : j < l.length
  · exact Or.inl ⟨hj, by rw [List.getElem?_append_left hj] at h; exact h⟩
  · rw [List.getElem?_append_right (Nat.le_of_not_lt hj)] at h
    cases hk : j - l.length with
    | zero =>
      rw [hk] at h
      simp at h
      exact Or.inr ⟨by omega, h.symm⟩
    | succ k =>
      rw [hk] at h
      simp at h

theorem getElem?_some_of_lt {l : List α} {i : Nat} (h : i < l.length) : ∃ a, l[i]? = some a :=
  ⟨l[i], List.getElem?_eq_getElem h⟩

end Basic

section LogLemmas
variable {C : Type}

theorem merge_cases {L f r : Log C} {m : Nat} (h : Merge L f m r) : r = f ∨ r = L.take m := by
  rcases h with ⟨_, h⟩ | ⟨_, h⟩
  · exact Or.inl h
  · exact Or.inr h

/-- Every entry of a merged log comes from the follower log or the shipped leader prefix,
together with the corresponding prefix. -/
theorem merge_entry {L f r : Log C} {m j : Nat} {y : Entry C} (h : Merge L f m r)
    (hy : r[j]? = some y) :
    (f[j]? = some y ∧ r.take (j + 1) = f.take (j + 1)) ∨
      (L[j]? = some y ∧ j < m ∧ r.take (j + 1) = L.take (j + 1)) := by
  rcases merge_cases h with rfl | rfl
  · exact Or.inl ⟨hy, rfl⟩
  · obtain ⟨hjm, hLy⟩ := take_getElem? hy
    refine Or.inr ⟨hLy, hjm, ?_⟩
    rw [List.take_take, Nat.min_eq_left (by omega)]

theorem merge_sorted {L f r : Log C} {m : Nat} (h : Merge L f m r) (hL : Sorted L)
    (hf : Sorted f) : Sorted r := by
  rcases merge_cases h with rfl | rfl
  · exact hf
  · unfold Sorted
    intro i j x y hij hx hy
    exact hL i j x y hij (take_getElem? hx).2 (take_getElem? hy).2

theorem merge_termLe {L f r : Log C} {m T : Nat} (h : Merge L f m r)
    (hL : ∀ (j : Nat) (y : Entry C), L[j]? = some y → y.term ≤ T)
    (hf : ∀ (j : Nat) (y : Entry C), f[j]? = some y → y.term ≤ T) :
    ∀ (j : Nat) (y : Entry C), r[j]? = some y → y.term ≤ T := by
  intro j y hy
  rcases merge_entry h hy with ⟨h1, _⟩ | ⟨h1, _, _⟩
  · exact hf j y h1
  · exact hL j y h1

/-- A merge never loses an index shipped in the leader prefix. -/
theorem merge_gets {L f r : Log C} {m k : Nat} {e : Entry C} (h : Merge L f m r)
    (hk : k < m) (hL : L[k]? = some e) : r[k]? = some e := by
  have hLt : (L.take m)[k]? = some e := by rw [List.getElem?_take_of_lt hk]; exact hL
  rcases h with ⟨hp, rfl⟩ | ⟨_, rfl⟩
  · exact prefix_getElem? hp hLt
  · exact hLt

/-- A merge keeps an entry on which leader and follower already agree (with equal prefixes). -/
theorem merge_keeps {L f r : Log C} {m k : Nat} {e : Entry C} (h : Merge L f m r)
    (hL : L[k]? = some e) (hf : f[k]? = some e) (htake : L.take (k + 1) = f.take (k + 1)) :
    r[k]? = some e := by
  by_cases hm : k < m
  · exact merge_gets h hm hL
  · rcases h with ⟨_, rfl⟩ | ⟨hnp, _⟩
    · exact hf
    · exfalso
      apply hnp
      have hle : m ≤ k + 1 := by omega
      have h1 : L.take m = f.take m := by
        rw [← Nat.min_eq_left hle, ← List.take_take, htake, List.take_take]
      rw [h1]
      exact List.take_prefix m f

theorem sorted_append {l : Log C} {x : Entry C} (hs : Sorted l)
    (hle : ∀ (j : Nat) (y : Entry C), l[j]? = some y → y.term ≤ x.term) : Sorted (l ++ [x]) := by
  unfold Sorted
  intro i j a b hij ha hb
  rcases append_one_getElem? ha with ⟨hi, ha'⟩ | ⟨hi, rfl⟩
  · rcases append_one_getElem? hb with ⟨_, hb'⟩ | ⟨_, rfl⟩
    · exact hs i j a b hij ha' hb'
    · exact hle i a ha'
  · rcases append_one_getElem? hb with ⟨hj, _⟩ | ⟨_, rfl⟩
    · omega
    · exact Nat.le_refl _

end LogLemmas

/-! ## The Inductive Invariant -/

section Invariant
variable {n : Nat} {C : Type}

/-- The inductive invariant from which every safety theorem follows. -/
structure Inv (s : ClusterState n C) : Prop where
  votesBound : ∀ v t c, s.votes v t = some c → t ≤ s.term v
  votesTarget : ∀ v t c, s.votes v t = some c → t ≤ s.term c
  candVote : ∀ c, s.role c = .candidate → s.votes c (s.term c) = some c
  leaderSelfVote : ∀ t c, s.isLeader t c → s.votes c t = some c
  leaderQuorum : ∀ t c, s.isLeader t c →
    ∃ Q : Fin n → Bool, IsMajority Q ∧ ∀ v, Q v = true → s.votes v t = some c
  leaderRole : ∀ c, s.isLeader (s.term c) c → s.role c = .leader
  leaderSync : ∀ c, s.role c = .leader → s.isLeader (s.term c) c ∧ s.log c = s.hist (s.term c)
  termLe : ∀ (u : Fin n) (j : Nat) (y : Entry C), (s.log u)[j]? = some y → y.term ≤ s.term u
  sortedLog : ∀ u, Sorted (s.log u)
  sortedHist : ∀ T c, s.isLeader T c → Sorted (s.hist T)
  origin : ∀ (u : Fin n) (j : Nat) (y : Entry C), (s.log u)[j]? = some y →
    (∃ c, s.isLeader y.term c) ∧ (s.log u).take (j + 1) = (s.hist y.term).take (j + 1)
  lc : ∀ (k : Nat) (e : Entry C) (Q : Fin n → Bool), s.committed k e Q → ∀ T c, s.isLeader T c → e.term ≤ T →
    (s.hist T)[k]? = some e
  commitLeader : ∀ (k : Nat) (e : Entry C) (Q : Fin n → Bool), s.committed k e Q → ∃ c, s.isLeader e.term c
  cqh : ∀ (k : Nat) (e : Entry C) (Q : Fin n → Bool), s.committed k e Q → IsMajority Q ∧ ∀ v, Q v = true → (s.log v)[k]? = some e
  voteImp : ∀ (k : Nat) (e : Entry C) (Q : Fin n → Bool) (v c : Fin n), s.committed k e Q → Q v = true → s.votes v (s.term c) = some c →
    s.role c = .candidate → e.term < s.term c → (s.log c)[k]? = some e
  snapSafe : ∀ v, s.snap v = 0 ∨
    ∃ (k : Nat) (e : Entry C) (Q : Fin n → Bool),
      s.committed k e Q ∧ (s.log v)[k]? = some e ∧ s.snap v ≤ k + 1
  histTermLe : ∀ T c, s.isLeader T c → ∀ (j : Nat) (y : Entry C), (s.hist T)[j]? = some y → y.term ≤ T
  originHist : ∀ T c, s.isLeader T c → ∀ (j : Nat) (y : Entry C), (s.hist T)[j]? = some y →
    (∃ c', s.isLeader y.term c') ∧ (s.hist T).take (j + 1) = (s.hist y.term).take (j + 1)

theorem inv_init : Inv (initState n C) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    simp [initState, Sorted]

/-- Election safety within an invariant state: two leaders of one term coincide. -/
theorem Inv.unique {s : ClusterState n C} (I : Inv s) {t : Nat} {c₁ c₂ : Fin n}
    (h₁ : s.isLeader t c₁) (h₂ : s.isLeader t c₂) : c₁ = c₂ := by
  obtain ⟨Q₁, hQ₁, hv₁⟩ := I.leaderQuorum t c₁ h₁
  obtain ⟨Q₂, hQ₂, hv₂⟩ := I.leaderQuorum t c₂ h₂
  obtain ⟨v, in₁, in₂⟩ := quorum_intersection hQ₁ hQ₂
  have e₁ := hv₁ v in₁
  rw [hv₂ v in₂] at e₁
  exact (Option.some.inj e₁).symm

/-- Log matching within an invariant state. -/
theorem Inv.matching {s : ClusterState n C} (I : Inv s) {u w : Fin n} {k : Nat}
    {x y : Entry C} (hx : (s.log u)[k]? = some x) (hy : (s.log w)[k]? = some y)
    (ht : x.term = y.term) : (s.log u).take (k + 1) = (s.log w).take (k + 1) := by
  rw [(I.origin u k x hx).2, (I.origin w k y hy).2, ht]

/-- A current leader holds every committed entry whose term does not exceed its own. -/
theorem Inv.leaderHas {s : ClusterState n C} (I : Inv s) {k : Nat} {e : Entry C}
    {Q : Fin n → Bool} (hc : s.committed k e Q) {c : Fin n} (hl : s.role c = .leader)
    (hle : e.term ≤ s.term c) : (s.log c)[k]? = some e := by
  obtain ⟨hlead, hsync⟩ := I.leaderSync c hl
  rw [hsync]
  exact I.lc k e Q hc (s.term c) c hlead hle

/-- Core of Leader Completeness: a log that is up to date with respect to a log holding a
committed entry also holds it. -/
theorem Inv.upToDateHas {s : ClusterState n C} (I : Inv s) {k : Nat} {e : Entry C}
    {Q : Fin n → Bool} (hc : s.committed k e Q) {v c : Fin n}
    (hv : (s.log v)[k]? = some e) (hu : UpToDate (s.log c) (s.log v)) :
    (s.log c)[k]? = some e := by
  have hkv := getElem?_lt hv
  obtain ⟨yv, hyv⟩ := getElem?_some_of_lt (l := s.log v) (i := (s.log v).length - 1) (by omega)
  have hltv : lastTerm (s.log v) = yv.term := by simp [lastTerm, hyv]
  have hev : e.term ≤ yv.term := I.sortedLog v k _ e yv (by omega) hv hyv
  rcases hu with hA | ⟨hB, hlen⟩
  · -- Candidate's last term is higher: its last entry comes from a later leader's log.
    have hpos : 0 < (s.log c).length := by
      cases hcl : (s.log c).length with
      | zero =>
        have : lastTerm (s.log c) = 0 := by
          simp [lastTerm, hcl]
        omega
      | succ _ => omega
    obtain ⟨yc, hyc⟩ := getElem?_some_of_lt (l := s.log c) (i := (s.log c).length - 1) (by omega)
    have hltc : lastTerm (s.log c) = yc.term := by simp [lastTerm, hyc]
    obtain ⟨⟨x, hx⟩, htake⟩ := I.origin c _ yc hyc
    have hT : e.term ≤ yc.term := by omega
    have hhist : (s.hist yc.term)[k]? = some e := I.lc k e Q hc yc.term x hx hT
    have hlast : (s.hist yc.term)[(s.log c).length - 1]? = some yc := by
      rw [← eq_of_take htake (Nat.lt_succ_self _)]
      exact hyc
    have hk : k < (s.log c).length - 1 := by
      by_cases hk : k < (s.log c).length - 1
      · exact hk
      · have := I.sortedHist yc.term x hx _ k yc e (by omega) hlast hhist
        omega
    rw [eq_of_take htake (by omega)]
    exact hhist
  · -- Equal last terms: both last entries come from the same leader log.
    obtain ⟨yc, hyc⟩ := getElem?_some_of_lt (l := s.log c) (i := (s.log c).length - 1) (by omega)
    have hltc : lastTerm (s.log c) = yc.term := by simp [lastTerm, hyc]
    have hterm : yc.term = yv.term := by omega
    have htc := (I.origin c _ yc hyc).2
    have htv := (I.origin v _ yv hyv).2
    rw [hterm] at htc
    rw [eq_of_take htc (by omega), ← eq_of_take htv (by omega)]
    exact hv

/-- Committed entries are never lost from a replica that holds them when it accepts
AppendEntries or InstallSnapshot (possibly late) from the leader of a term not lower than its own. -/
theorem Inv.keep {s : ClusterState n C} (I : Inv s) {k : Nat} {e : Entry C}
    {Q : Fin n → Bool} (hc : s.committed k e Q) {T : Nat} {src dst : Fin n} {m : Nat}
    {r : Log C} (hl : s.isLeader T src) (hterm : s.term dst ≤ T)
    (hd : (s.log dst)[k]? = some e) (hmerge : Merge (s.hist T) (s.log dst) m r) :
    r[k]? = some e := by
  have hle : e.term ≤ T := Nat.le_trans (I.termLe dst k e hd) hterm
  have hs := I.lc k e Q hc T src hl hle
  have htake : (s.hist T).take (k + 1) = (s.log dst).take (k + 1) := by
    rw [(I.originHist T src hl k e hs).2, (I.origin dst k e hd).2]
  exact merge_keeps hmerge hs hd htake

end Invariant

/-! ## Preservation, one lemma per transition -/

section Preservation
variable {n : Nat} {C : Type}

/-- Votes are never overwritten by a step that only fills an empty slot. -/
theorem updVote_keep {votes : Fin n → Nat → Option (Fin n)} {v : Fin n} {t : Nat} {c : Fin n}
    (hnone : votes v t = none) {x : Fin n} {T : Nat} {y : Fin n} (h : votes x T = some y) :
    updVote votes v t c x T = some y := by
  unfold updVote
  by_cases hx : x = v ∧ T = t
  · obtain ⟨rfl, rfl⟩ := hx
    rw [hnone] at h
    cases h
  · simp [hx, h]

theorem updVote_cases {votes : Fin n → Nat → Option (Fin n)} {v : Fin n} {t : Nat} {c : Fin n}
    {x : Fin n} {T : Nat} {y : Fin n} (h : updVote votes v t c x T = some y) :
    (x = v ∧ T = t ∧ y = c) ∨ (¬ (x = v ∧ T = t) ∧ votes x T = some y) := by
  unfold updVote at h
  by_cases hx : x = v ∧ T = t
  · simp [hx] at h
    exact Or.inl ⟨hx.1, hx.2, h.symm⟩
  · simp [hx] at h
    exact Or.inr ⟨hx, h⟩

theorem inv_startElection {s : ClusterState n C} (I : Inv s) (c : Fin n) (t : Nat)
    (hgt : s.term c < t) :
    Inv { s with
      term := upd s.term c t
      role := upd s.role c .candidate
      votes := updVote s.votes c t c } := by
  have hnone : s.votes c t = none := by
    cases h : s.votes c t with
    | none => rfl
    | some y => have := I.votesBound c t y h; omega
  have termGe : ∀ x, s.term x ≤ upd s.term c t x := by
    intro x
    by_cases hx : x = c
    · subst hx; simp; omega
    · rw [upd_ne _ _ hx]; exact Nat.le_refl _
  have notLeaderT : ¬ s.isLeader t c := by
    intro h
    have := I.votesBound c t c (I.leaderSelfVote t c h)
    omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals try dsimp only
  · intro v T y h
    rcases updVote_cases h with ⟨rfl, rfl, rfl⟩ | ⟨_, h⟩
    · simp
    · exact Nat.le_trans (I.votesBound v T y h) (termGe v)
  · intro v T y h
    rcases updVote_cases h with ⟨rfl, rfl, rfl⟩ | ⟨_, h⟩
    · simp
    · exact Nat.le_trans (I.votesTarget v T y h) (termGe y)
  · intro x hx
    by_cases hxc : x = c
    · subst hxc; simp [updVote]
    · simp only [upd_ne _ _ hxc] at hx ⊢
      exact updVote_keep hnone (I.candVote x hx)
  · intro T x h
    exact updVote_keep hnone (I.leaderSelfVote T x h)
  · intro T x h
    obtain ⟨Q, hQ, hv⟩ := I.leaderQuorum T x h
    exact ⟨Q, hQ, fun v hv' => updVote_keep hnone (hv v hv')⟩
  · intro x h
    by_cases hxc : x = c
    · subst hxc
      simp at h
      exact absurd h notLeaderT
    · simp only [upd_ne _ _ hxc] at h ⊢
      exact I.leaderRole x h
  · intro x h
    by_cases hxc : x = c
    · subst hxc; simp at h
    · simp only [upd_ne _ _ hxc] at h ⊢
      exact I.leaderSync x h
  · intro u j y h
    exact Nat.le_trans (I.termLe u j y h) (termGe u)
  · exact I.sortedLog
  · exact I.sortedHist
  · exact I.origin
  · exact I.lc
  · exact I.commitLeader
  · exact I.cqh
  · intro k e Q v x hc hQv hvote hcand hlt
    by_cases hxc : x = c
    · subst hxc
      simp at hvote hcand hlt
      rcases updVote_cases hvote with ⟨rfl, _, _⟩ | ⟨hne, h⟩
      · exact (I.cqh k e Q hc).2 v hQv
      · exfalso
        have := I.votesTarget v t x h
        omega
    · simp only [upd_ne _ _ hxc] at hvote hcand hlt ⊢
      rcases updVote_cases hvote with ⟨_, _, rfl⟩ | ⟨_, h⟩
      · exact absurd rfl hxc
      · exact I.voteImp k e Q v x hc hQv h hcand hlt
  · exact I.snapSafe
  · exact I.histTermLe
  · exact I.originHist

theorem inv_vote {s : ClusterState n C} (I : Inv s) (v c : Fin n) (t : Nat)
    (hle : s.term v ≤ t) (hnone : s.votes v t = none) (hct : s.term c = t)
    (hcand : s.role c = .candidate) (hutd : UpToDate (s.log c) (s.log v)) :
    Inv { s with
      term := upd s.term v t
      role := upd s.role v .follower
      votes := updVote s.votes v t c } := by
  have termGe : ∀ x, s.term x ≤ upd s.term v t x := by
    intro x
    by_cases hx : x = v
    · subst hx; simp; omega
    · rw [upd_ne _ _ hx]; exact Nat.le_refl _
  have hvc : v ≠ c := by
    intro h
    subst h
    have := I.candVote v hcand
    rw [hct, hnone] at this
    cases this
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals try dsimp only
  · intro x T y h
    rcases updVote_cases h with ⟨rfl, rfl, rfl⟩ | ⟨_, h⟩
    · simp
    · exact Nat.le_trans (I.votesBound x T y h) (termGe x)
  · intro x T y h
    rcases updVote_cases h with ⟨rfl, rfl, rfl⟩ | ⟨_, h⟩
    · rw [upd_ne _ _ (Ne.symm hvc)]; omega
    · exact Nat.le_trans (I.votesTarget x T y h) (termGe y)
  · intro x hx
    by_cases hxv : x = v
    · subst hxv; simp at hx
    · simp only [upd_ne _ _ hxv] at hx ⊢
      exact updVote_keep hnone (I.candVote x hx)
  · intro T x h
    exact updVote_keep hnone (I.leaderSelfVote T x h)
  · intro T x h
    obtain ⟨Q, hQ, hv⟩ := I.leaderQuorum T x h
    exact ⟨Q, hQ, fun w hw => updVote_keep hnone (hv w hw)⟩
  · intro x h
    by_cases hxv : x = v
    · subst hxv
      simp at h
      have := I.leaderSelfVote t x h
      rw [hnone] at this
      cases this
    · simp only [upd_ne _ _ hxv] at h ⊢
      exact I.leaderRole x h
  · intro x h
    by_cases hxv : x = v
    · subst hxv; simp at h
    · simp only [upd_ne _ _ hxv] at h ⊢
      exact I.leaderSync x h
  · intro u j y h
    exact Nat.le_trans (I.termLe u j y h) (termGe u)
  · exact I.sortedLog
  · exact I.sortedHist
  · exact I.origin
  · exact I.lc
  · exact I.commitLeader
  · exact I.cqh
  · intro k e Q w x hc hQw hvote hxcand hlt
    have hxv : x ≠ v := by
      intro h
      subst h
      simp at hxcand
    simp only [upd_ne _ _ hxv] at hvote hxcand hlt ⊢
    rcases updVote_cases hvote with ⟨rfl, _, rfl⟩ | ⟨_, h⟩
    · exact I.upToDateHas hc ((I.cqh k e Q hc).2 w hQw) hutd
    · exact I.voteImp k e Q w x hc hQw h hxcand hlt
  · exact I.snapSafe
  · exact I.histTermLe
  · exact I.originHist

theorem inv_becomeLeader {s : ClusterState n C} (I : Inv s) (c : Fin n) (t : Nat)
    (Q : Fin n → Bool) (hQ : IsMajority Q) (hcand : s.role c = .candidate) (hct : s.term c = t)
    (hvotes : ∀ v, Q v = true → s.votes v t = some c) :
    Inv { s with
      role := upd s.role c .leader
      isLeader := fun T x => s.isLeader T x ∨ (T = t ∧ x = c)
      hist := upd s.hist t (s.log c) } := by
  -- No replica has won term t yet.
  have noLeader : ∀ x, ¬ s.isLeader t x := by
    intro x hx
    obtain ⟨Q', hQ', hv'⟩ := I.leaderQuorum t x hx
    obtain ⟨w, inQ, inQ'⟩ := quorum_intersection hQ hQ'
    have h1 := hvotes w inQ
    rw [hv' w inQ'] at h1
    have hxc : x = c := Option.some.inj h1
    subst hxc
    have := I.leaderRole x (by rw [hct]; exact hx)
    rw [hcand] at this
    cases this
  have histNe : ∀ T, (∃ x, s.isLeader T x) → T ≠ t := by
    rintro T ⟨x, hx⟩ rfl
    exact noLeader x hx
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals try dsimp only
  · exact I.votesBound
  · exact I.votesTarget
  · intro x hx
    by_cases hxc : x = c
    · subst hxc; simp at hx
    · simp only [upd_ne _ _ hxc] at hx
      exact I.candVote x hx
  · rintro T x (h | ⟨rfl, rfl⟩)
    · exact I.leaderSelfVote T x h
    · have := I.candVote x hcand
      rw [hct] at this
      exact this
  · rintro T x (h | ⟨rfl, rfl⟩)
    · exact I.leaderQuorum T x h
    · exact ⟨Q, hQ, hvotes⟩
  · rintro x (h | ⟨_, rfl⟩)
    · by_cases hxc : x = c
      · subst hxc; simp
      · simp only [upd_ne _ _ hxc]
        exact I.leaderRole x h
    · simp
  · intro x hx
    by_cases hxc : x = c
    · subst hxc
      refine ⟨Or.inr ⟨hct, rfl⟩, ?_⟩
      rw [hct]
      simp
    · simp only [upd_ne _ _ hxc] at hx ⊢
      obtain ⟨hlead, hsync⟩ := I.leaderSync x hx
      refine ⟨Or.inl hlead, ?_⟩
      rw [upd_ne _ _ (histNe _ ⟨x, hlead⟩)]
      exact hsync
  · exact I.termLe
  · exact I.sortedLog
  · rintro T x _
    by_cases hT : T = t
    · subst hT; simp only [upd_same]; exact I.sortedLog c
    · simp only [upd_ne _ _ hT]
      rename_i h
      rcases h with h | ⟨h, _⟩
      · exact I.sortedHist T x h
      · exact absurd h hT
  · intro u j y hy
    obtain ⟨⟨x, hx⟩, htake⟩ := I.origin u j y hy
    refine ⟨⟨x, Or.inl hx⟩, ?_⟩
    rw [upd_ne _ _ (histNe _ ⟨x, hx⟩)]
    exact htake
  · intro k e Q' hc T x hx hle
    by_cases hT : T = t
    · subst hT
      simp only [upd_same]
      obtain ⟨x', hx'⟩ := I.commitLeader k e Q' hc
      have hlt : e.term < T := by
        rcases Nat.lt_or_ge e.term T with h | h
        · exact h
        · have heq : e.term = T := Nat.le_antisymm hle h
          rw [heq] at hx'
          exact absurd hx' (noLeader x')
      obtain ⟨hQ'm, _⟩ := I.cqh k e Q' hc
      obtain ⟨w, inQ', inQ⟩ := quorum_intersection hQ'm hQ
      exact I.voteImp k e Q' w c hc inQ' (by rw [hct]; exact hvotes w inQ) hcand (by omega)
    · simp only [upd_ne _ _ hT]
      rcases hx with h | ⟨h, _⟩
      · exact I.lc k e Q' hc T x h hle
      · exact absurd h hT
  · intro k e Q' hc
    obtain ⟨x, hx⟩ := I.commitLeader k e Q' hc
    exact ⟨x, Or.inl hx⟩
  · exact I.cqh
  · intro k e Q' v x hc hQv hvote hxcand hlt
    have hxc : x ≠ c := by
      intro h
      subst h
      simp at hxcand
    simp only [upd_ne _ _ hxc] at hxcand
    exact I.voteImp k e Q' v x hc hQv hvote hxcand hlt
  · exact I.snapSafe
  · rintro T x hx j y hy
    by_cases hT : T = t
    · subst hT
      simp only [upd_same] at hy
      have := I.termLe c j y hy
      omega
    · rw [upd_ne _ _ hT] at hy
      rcases hx with hx | ⟨hT', _⟩
      · exact I.histTermLe T x hx j y hy
      · exact absurd hT' hT
  · rintro T x hx j y hy
    by_cases hT : T = t
    · subst hT
      simp only [upd_same] at hy ⊢
      obtain ⟨⟨x', hx'⟩, htake⟩ := I.origin c j y hy
      refine ⟨⟨x', Or.inl hx'⟩, ?_⟩
      rw [upd_ne _ _ (histNe _ ⟨x', hx'⟩)]
      exact htake
    · rw [upd_ne _ _ hT] at hy ⊢
      rcases hx with hx | ⟨hT', _⟩
      · obtain ⟨⟨x', hx'⟩, htake⟩ := I.originHist T x hx j y hy
        refine ⟨⟨x', Or.inl hx'⟩, ?_⟩
        rw [upd_ne _ _ (histNe _ ⟨x', hx'⟩)]
        exact htake
      · exact absurd hT' hT

theorem inv_appendEntry {s : ClusterState n C} (I : Inv s) (c : Fin n) (cmd : C)
    (hl : s.role c = .leader) :
    Inv { s with
      log := upd s.log c (s.log c ++ [⟨s.term c, cmd⟩])
      hist := upd s.hist (s.term c) (s.hist (s.term c) ++ [⟨s.term c, cmd⟩]) } := by
  obtain ⟨hlead, hsync⟩ := I.leaderSync c hl
  -- Another leader of the same term would be c itself.
  have sameTerm : ∀ x, s.isLeader (s.term c) x → x = c := fun x hx => I.unique hx hlead
  -- Old entries keep their index after appending.
  have histKeep : ∀ (T j : Nat) (y : Entry C), (s.hist T)[j]? = some y →
      (upd s.hist (s.term c) (s.hist (s.term c) ++ [⟨s.term c, cmd⟩]) T)[j]? = some y := by
    intro T j y h
    by_cases hT : T = s.term c
    · subst hT
      simp only [upd_same]
      rw [List.getElem?_append_left (getElem?_lt h)]
      exact h
    · rw [upd_ne _ _ hT]; exact h
  have histTake : ∀ (T j : Nat), j + 1 ≤ (s.hist T).length →
      (upd s.hist (s.term c) (s.hist (s.term c) ++ [⟨s.term c, cmd⟩]) T).take (j + 1) =
        (s.hist T).take (j + 1) := by
    intro T j hj
    by_cases hT : T = s.term c
    · subst hT
      simp only [upd_same]
      exact List.take_append_of_le_length hj
    · rw [upd_ne _ _ hT]
  have newLog : ∀ (j : Nat) (y : Entry C), (upd s.log c (s.log c ++ [⟨s.term c, cmd⟩]) c)[j]? = some y →
      ((s.log c)[j]? = some y ∧ j < (s.log c).length) ∨
        (j = (s.log c).length ∧ y = ⟨s.term c, cmd⟩) := by
    intro j y h
    simp only [upd_same] at h
    rcases append_one_getElem? h with ⟨hj, h⟩ | ⟨hj, hy⟩
    · exact Or.inl ⟨h, hj⟩
    · exact Or.inr ⟨hj, hy⟩
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals try dsimp only
  · exact I.votesBound
  · exact I.votesTarget
  · exact I.candVote
  · exact I.leaderSelfVote
  · exact I.leaderQuorum
  · exact I.leaderRole
  · intro x hx
    obtain ⟨hlx, hsx⟩ := I.leaderSync x hx
    refine ⟨hlx, ?_⟩
    by_cases hxc : x = c
    · subst hxc
      simp only [upd_same]
      rw [hsx]
    · simp only [upd_ne _ _ hxc]
      have hT : s.term x ≠ s.term c := by
        intro h
        rw [h] at hlx
        exact hxc (sameTerm x hlx)
      rw [upd_ne _ _ hT]
      exact hsx
  · intro u j y h
    by_cases huc : u = c
    · subst huc
      rcases newLog j y h with ⟨h, _⟩ | ⟨_, rfl⟩
      · exact I.termLe u j y h
      · exact Nat.le_refl _
    · rw [upd_ne _ _ huc] at h
      exact I.termLe u j y h
  · intro u
    by_cases huc : u = c
    · subst huc
      simp only [upd_same]
      exact sorted_append (I.sortedLog u) (I.termLe u)
    · simp only [upd_ne _ _ huc]
      exact I.sortedLog u
  · intro T x hx
    by_cases hT : T = s.term c
    · subst hT
      simp only [upd_same]
      rw [← hsync]
      exact sorted_append (I.sortedLog c) (I.termLe c)
    · simp only [upd_ne _ _ hT]
      exact I.sortedHist T x hx
  · intro u j y h
    by_cases huc : u = c
    · subst huc
      rcases newLog j y h with ⟨h', hj⟩ | ⟨hj, rfl⟩
      · obtain ⟨hex, htake⟩ := I.origin u j y h'
        refine ⟨hex, ?_⟩
        simp only [upd_same]
        rw [List.take_append_of_le_length hj]
        have hlen : j + 1 ≤ (s.hist y.term).length := by
          have := congrArg List.length htake
          rw [List.length_take, List.length_take] at this
          omega
        rw [histTake _ _ hlen]
        exact htake
      · refine ⟨⟨u, hlead⟩, ?_⟩
        simp only [upd_same]
        rw [hsync, hj, hsync]
    · rw [upd_ne _ _ huc] at h
      obtain ⟨hex, htake⟩ := I.origin u j y h
      refine ⟨hex, ?_⟩
      simp only [upd_ne _ _ huc]
      have hlen : j + 1 ≤ (s.hist y.term).length := by
        have h1 := congrArg List.length htake
        have h2 := getElem?_lt h
        rw [List.length_take, List.length_take] at h1
        omega
      rw [histTake _ _ hlen]
      exact htake
  · intro k e Q hc T x hx hle
    exact histKeep T k e (I.lc k e Q hc T x hx hle)
  · exact I.commitLeader
  · intro k e Q hc
    obtain ⟨hQ, hv⟩ := I.cqh k e Q hc
    refine ⟨hQ, fun v hQv => ?_⟩
    by_cases hvc : v = c
    · subst hvc
      simp only [upd_same]
      have h := hv v hQv
      rw [List.getElem?_append_left (getElem?_lt h)]
      exact h
    · simp only [upd_ne _ _ hvc]
      exact hv v hQv
  · intro k e Q v x hc hQv hvote hxcand hlt
    have hxc : x ≠ c := by
      intro h
      subst h
      rw [hl] at hxcand
      cases hxcand
    simp only [upd_ne _ _ hxc]
    exact I.voteImp k e Q v x hc hQv hvote hxcand hlt
  · intro v
    rcases I.snapSafe v with h | ⟨k, e, Q, hc, hk, hle⟩
    · exact Or.inl h
    · refine Or.inr ⟨k, e, Q, hc, ?_, hle⟩
      by_cases hvc : v = c
      · subst hvc
        simp only [upd_same]
        rw [List.getElem?_append_left (getElem?_lt hk)]
        exact hk
      · simp only [upd_ne _ _ hvc]
        exact hk

  · intro T x hx j y hy
    by_cases hT : T = s.term c
    · subst hT
      simp only [upd_same] at hy
      rcases append_one_getElem? hy with ⟨_, hy'⟩ | ⟨_, rfl⟩
      · exact I.histTermLe _ x hx j y hy'
      · exact Nat.le_refl _
    · rw [upd_ne _ _ hT] at hy
      exact I.histTermLe T x hx j y hy
  · intro T x hx j y hy
    by_cases hT : T = s.term c
    · subst hT
      simp only [upd_same] at hy ⊢
      rcases append_one_getElem? hy with ⟨hj, hy'⟩ | ⟨hj, rfl⟩
      · obtain ⟨hex, htake⟩ := I.originHist _ x hx j y hy'
        refine ⟨hex, ?_⟩
        rw [List.take_append_of_le_length hj]
        have hlen : j + 1 ≤ (s.hist y.term).length := by
          have := congrArg List.length htake
          rw [List.length_take, List.length_take] at this
          omega
        rw [histTake _ _ hlen]
        exact htake
      · exact ⟨⟨c, hlead⟩, by dsimp only; rw [upd_same]⟩
    · rw [upd_ne _ _ hT] at hy ⊢
      obtain ⟨hex, htake⟩ := I.originHist T x hx j y hy
      refine ⟨hex, ?_⟩
      have hlen : j + 1 ≤ (s.hist y.term).length := by
        have h1 := congrArg List.length htake
        have h2 := getElem?_lt hy
        rw [List.length_take, List.length_take] at h1
        omega
      rw [histTake _ _ hlen]
      exact htake
/-- Shared preservation argument for AppendEntries and InstallSnapshot deliveries. -/
theorem inv_deliver {s : ClusterState n C} (I : Inv s) (T : Nat) (src dst : Fin n) (m : Nat)
    (newLog : Log C) (newSnap : Fin n → Nat)
    (hl : s.isLeader T src) (hne : src ≠ dst) (hterm : s.term dst ≤ T)
    (hmerge : Merge (s.hist T) (s.log dst) m newLog)
    (hsnap : ∀ v, newSnap v = 0 ∨
      ∃ k e Q, s.committed k e Q ∧ (upd s.log dst newLog v)[k]? = some e ∧ newSnap v ≤ k + 1) :
    Inv { s with
      term := upd s.term dst T
      role := upd s.role dst .follower
      log := upd s.log dst newLog
      snap := newSnap } := by
  have termGe : ∀ x, s.term x ≤ upd s.term dst T x := by
    intro x
    by_cases hx : x = dst
    · subst hx; simp; exact hterm
    · rw [upd_ne _ _ hx]; exact Nat.le_refl _
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals try dsimp only
  · intro v T' y h
    exact Nat.le_trans (I.votesBound v T' y h) (termGe v)
  · intro v T' y h
    exact Nat.le_trans (I.votesTarget v T' y h) (termGe y)
  · intro x hx
    by_cases hxd : x = dst
    · subst hxd; simp at hx
    · simp only [upd_ne _ _ hxd] at hx ⊢
      exact I.candVote x hx
  · exact I.leaderSelfVote
  · exact I.leaderQuorum
  · intro x h
    by_cases hxd : x = dst
    · subst hxd
      simp only [upd_same] at h
      exact absurd (I.unique h hl).symm hne
    · simp only [upd_ne _ _ hxd] at h ⊢
      exact I.leaderRole x h
  · intro x h
    by_cases hxd : x = dst
    · subst hxd; simp at h
    · simp only [upd_ne _ _ hxd] at h ⊢
      exact I.leaderSync x h
  · intro u j y h
    by_cases hud : u = dst
    · subst hud
      simp only [upd_same] at h ⊢
      exact merge_termLe hmerge (I.histTermLe T src hl)
        (fun j y h => Nat.le_trans (I.termLe u j y h) hterm) j y h
    · simp only [upd_ne _ _ hud] at h ⊢
      exact I.termLe u j y h
  · intro u
    by_cases hud : u = dst
    · subst hud
      simp only [upd_same]
      exact merge_sorted hmerge (I.sortedHist T src hl) (I.sortedLog u)
    · simp only [upd_ne _ _ hud]
      exact I.sortedLog u
  · exact I.sortedHist
  · intro u j y h
    by_cases hud : u = dst
    · subst hud
      simp only [upd_same] at h ⊢
      rcases merge_entry hmerge h with ⟨hf, ht⟩ | ⟨hL, _, ht⟩
      · rw [ht]; exact I.origin u j y hf
      · rw [ht]; exact I.originHist T src hl j y hL
    · simp only [upd_ne _ _ hud] at h ⊢
      exact I.origin u j y h
  · exact I.lc
  · exact I.commitLeader
  · intro k e Q hc
    obtain ⟨hQ, hv⟩ := I.cqh k e Q hc
    refine ⟨hQ, fun v hQv => ?_⟩
    by_cases hvd : v = dst
    · subst hvd
      simp only [upd_same]
      exact I.keep hc hl hterm (hv v hQv) hmerge
    · simp only [upd_ne _ _ hvd]
      exact hv v hQv
  · intro k e Q v x hc hQv hvote hxcand hlt
    have hxd : x ≠ dst := by
      intro h
      subst h
      simp at hxcand
    simp only [upd_ne _ _ hxd] at hxcand hlt hvote ⊢
    exact I.voteImp k e Q v x hc hQv hvote hxcand hlt
  · exact hsnap
  · exact I.histTermLe
  · exact I.originHist

theorem inv_commit {s : ClusterState n C} (I : Inv s) (c : Fin n) (k : Nat) (e : Entry C)
    (Q : Fin n → Bool) (hl : s.role c = .leader) (hk : (s.log c)[k]? = some e)
    (hterm : e.term = s.term c) (hQ : IsMajority Q)
    (hrep : ∀ v, Q v = true → (s.log v)[k]? = some e ∧ s.term v = s.term c) :
    Inv { s with
      committed := fun k' e' Q' => s.committed k' e' Q' ∨ (k' = k ∧ e' = e ∧ Q' = Q) } := by
  obtain ⟨hlead, hsync⟩ := I.leaderSync c hl
  refine ⟨I.votesBound, I.votesTarget, I.candVote, I.leaderSelfVote, I.leaderQuorum,
    I.leaderRole, I.leaderSync, I.termLe, I.sortedLog, I.sortedHist, I.origin, ?_, ?_, ?_, ?_, ?_, I.histTermLe, I.originHist⟩
  all_goals try dsimp only
  · rintro k' e' Q' (hc | ⟨rfl, rfl, rfl⟩) T x hx hle
    · exact I.lc k' e' Q' hc T x hx hle
    · rcases Nat.lt_or_ge (s.term c) T with hlt | hge
      · -- A later leader's vote quorum meets the commit quorum, whose members are in term e.term.
        exfalso
        obtain ⟨Qx, hQx, hvx⟩ := I.leaderQuorum T x hx
        obtain ⟨w, inQ, inQx⟩ := quorum_intersection hQ hQx
        have h1 := I.votesBound w T x (hvx w inQx)
        have h2 := (hrep w inQ).2
        omega
      · have hT : T = s.term c := by omega
        subst hT
        rw [← hsync]
        exact hk
  · rintro k' e' Q' (hc | ⟨rfl, rfl, rfl⟩)
    · exact I.commitLeader k' e' Q' hc
    · exact ⟨c, by rw [hterm]; exact hlead⟩
  · rintro k' e' Q' (hc | ⟨rfl, rfl, rfl⟩)
    · exact I.cqh k' e' Q' hc
    · exact ⟨hQ, fun v hv => (hrep v hv).1⟩
  · rintro k' e' Q' v x (hc | ⟨rfl, rfl, rfl⟩) hQv hvote hxcand hlt
    · exact I.voteImp k' e' Q' v x hc hQv hvote hxcand hlt
    · exfalso
      have h1 := I.votesBound v _ x hvote
      have h2 := (hrep v hQv).2
      omega
  · intro v
    rcases I.snapSafe v with h | ⟨k', e', Q', hc, hk', hle⟩
    · exact Or.inl h
    · exact Or.inr ⟨k', e', Q', Or.inl hc, hk', hle⟩

theorem inv_compact {s : ClusterState n C} (I : Inv s) (v : Fin n) (i k : Nat) (e : Entry C)
    (Q : Fin n → Bool) (hc : s.committed k e Q) (hk : (s.log v)[k]? = some e)
    (hi : i ≤ k + 1) :
    Inv { s with snap := upd s.snap v (max (s.snap v) i) } := by
  refine ⟨I.votesBound, I.votesTarget, I.candVote, I.leaderSelfVote, I.leaderQuorum,
    I.leaderRole, I.leaderSync, I.termLe, I.sortedLog, I.sortedHist, I.origin, I.lc,
    I.commitLeader, I.cqh, I.voteImp, ?_, I.histTermLe, I.originHist⟩
  all_goals try dsimp only
  intro w
  by_cases hwv : w = v
  · subst hwv
    simp only [upd_same]
    rcases Nat.le_total (s.snap w) i with h | h
    · rw [Nat.max_eq_right h]
      exact Or.inr ⟨k, e, Q, hc, hk, hi⟩
    · rw [Nat.max_eq_left h]
      exact I.snapSafe w
  · simp only [upd_ne _ _ hwv]
    exact I.snapSafe w

/-- The inductive invariant is preserved by every transition. -/
theorem inv_step {s s' : ClusterState n C} (I : Inv s) (h : Step s s') : Inv s' := by
  cases h with
  | startElection c t hgt => exact inv_startElection I c t hgt
  | vote v c t hle hnone hct hcand hutd => exact inv_vote I v c t hle hnone hct hcand hutd
  | becomeLeader c t Q hQ hcand hct hvotes => exact inv_becomeLeader I c t Q hQ hcand hct hvotes
  | appendEntry c cmd hl => exact inv_appendEntry I c cmd hl
  | replicate T src dst p m newLog hl hne hterm _ _ _ hmerge =>
    refine inv_deliver I T src dst m newLog s.snap hl hne hterm hmerge ?_
    intro v
    rcases I.snapSafe v with h | ⟨k, e, Q, hc, hk, hle⟩
    · exact Or.inl h
    · refine Or.inr ⟨k, e, Q, hc, ?_, hle⟩
      by_cases hvd : v = dst
      · subst hvd
        simp only [upd_same]
        exact I.keep hc hl hterm hk hmerge
      · rw [upd_ne _ _ hvd]
        exact hk
  | commit c k e Q hl hk hterm hQ hrep => exact inv_commit I c k e Q hl hk hterm hQ hrep
  | compact v i k e Q hc hk hi => exact inv_compact I v i k e Q hc hk hi
  | installSnapshot T src dst i k e Q newLog hl hne hterm hc hk hi hmerge =>
    refine inv_deliver I T src dst (k + 1) newLog _ hl hne hterm hmerge ?_
    intro v
    by_cases hvd : v = dst
    · subst hvd
      simp only [upd_same]
      rcases Nat.le_total (s.snap v) i with hle | hle
      · rw [Nat.max_eq_right hle]
        exact Or.inr ⟨k, e, Q, hc, merge_gets hmerge (Nat.lt_succ_self k) hk, hi⟩
      · rw [Nat.max_eq_left hle]
        rcases I.snapSafe v with h | ⟨k', e', Q', hc', hk', hle'⟩
        · exact Or.inl h
        · exact Or.inr ⟨k', e', Q', hc', I.keep hc' hl hterm hk' hmerge, hle'⟩
    · simp only [upd_ne _ _ hvd]
      exact I.snapSafe v

/-- Every reachable state satisfies the invariant. -/
theorem reachable_inv {s : ClusterState n C} (h : Reachable s) : Inv s := by
  induction h with
  | init => exact inv_init
  | step _ hstep ih => exact inv_step ih hstep

end Preservation

/-! ## Safety Theorems (by induction over `Reachable`) -/

section Safety
variable {n : Nat} {C : Type}

/-- Election Safety: at most one leader is elected in any term. -/
theorem election_safety {s : ClusterState n C} (h : Reachable s) {t : Nat} {c₁ c₂ : Fin n}
    (h₁ : s.isLeader t c₁) (h₂ : s.isLeader t c₂) : c₁ = c₂ :=
  (reachable_inv h).unique h₁ h₂

/-- Log Matching: entries with equal index and term are equal and have identical prefixes. -/
theorem log_matching {s : ClusterState n C} (h : Reachable s) {u w : Fin n} {k : Nat}
    {x y : Entry C} (hx : (s.log u)[k]? = some x) (hy : (s.log w)[k]? = some y)
    (ht : x.term = y.term) :
    x = y ∧ (s.log u).take (k + 1) = (s.log w).take (k + 1) := by
  have htake := (reachable_inv h).matching hx hy ht
  refine ⟨?_, htake⟩
  have := eq_of_take htake (Nat.lt_succ_self k)
  rw [hx, hy] at this
  exact Option.some.inj this

/-- Leader Completeness (Figure 8): an entry committed in its own term is present at the
same index in the log of every leader of that or any later term, both in the history of
each elected leader and in the live log of every current leader. -/
theorem leader_completeness {s : ClusterState n C} (h : Reachable s) {k : Nat}
    {e : Entry C} {Q : Fin n → Bool} (hc : s.committed k e Q) :
    (∀ T c, s.isLeader T c → e.term ≤ T → (s.hist T)[k]? = some e) ∧
      (∀ c, s.role c = .leader → e.term ≤ s.term c → (s.log c)[k]? = some e) := by
  have I := reachable_inv h
  exact ⟨I.lc k e Q hc, fun c hl hle => I.leaderHas hc hl hle⟩

/-- Committed entries are retained by a majority of replicas forever. -/
theorem committed_durable {s : ClusterState n C} (h : Reachable s) {k : Nat} {e : Entry C}
    {Q : Fin n → Bool} (hc : s.committed k e Q) :
    IsMajority Q ∧ ∀ v, Q v = true → (s.log v)[k]? = some e :=
  (reachable_inv h).cqh k e Q hc

/-- State Machine Safety: two commits at the same index commit the same entry. -/
theorem state_machine_safety {s : ClusterState n C} (h : Reachable s) {k : Nat}
    {e₁ e₂ : Entry C} {Q₁ Q₂ : Fin n → Bool}
    (hc₁ : s.committed k e₁ Q₁) (hc₂ : s.committed k e₂ Q₂) : e₁ = e₂ := by
  have I := reachable_inv h
  rcases Nat.le_total e₁.term e₂.term with hle | hle
  · obtain ⟨c, hcl⟩ := I.commitLeader k e₂ Q₂ hc₂
    have h1 := I.lc k e₁ Q₁ hc₁ e₂.term c hcl hle
    rw [I.lc k e₂ Q₂ hc₂ e₂.term c hcl (Nat.le_refl _)] at h1
    exact (Option.some.inj h1).symm
  · obtain ⟨c, hcl⟩ := I.commitLeader k e₁ Q₁ hc₁
    have h1 := I.lc k e₂ Q₂ hc₂ e₁.term c hcl hle
    rw [I.lc k e₁ Q₁ hc₁ e₁.term c hcl (Nat.le_refl _)] at h1
    exact Option.some.inj h1

/-- Snapshot indices never decrease along any transition from a reachable state. -/
theorem snapshot_monotonic {s s' : ClusterState n C} (_h : Reachable s) (hs : Step s s')
    (v : Fin n) : s.snap v ≤ s'.snap v := by
  cases hs with
  | compact w i _ _ _ _ _ _ =>
    by_cases hvw : v = w
    · subst hvw; simp only [upd_same]; exact Nat.le_max_left _ _
    · simp only [upd_ne _ _ hvw]; exact Nat.le_refl _
  | installSnapshot _ _ dst _ _ _ _ _ _ _ _ _ _ _ _ =>
    by_cases hvd : v = dst
    · subst hvd; simp only [upd_same]; exact Nat.le_max_left _ _
    · simp only [upd_ne _ _ hvd]; exact Nat.le_refl _
  | _ => exact Nat.le_refl _

/-- Snapshots only cover committed prefixes: a non-empty snapshot is bounded by a committed
entry that the replica holds, so compaction never discards uncommitted entries. -/
theorem snapshot_committed {s : ClusterState n C} (h : Reachable s) (v : Fin n)
    (hpos : 0 < s.snap v) :
    ∃ k e Q, s.committed k e Q ∧ (s.log v)[k]? = some e ∧ s.snap v ≤ k + 1 := by
  rcases (reachable_inv h).snapSafe v with h0 | hw
  · omega
  · exact hw

end Safety

/-! ## Non-vacuity: a concrete reachable commit -/

section Witness

/-- In a one-replica cluster the singleton quorum is a strict majority. -/
theorem single_majority : IsMajority (fun _ : Fin 1 => true) := by
  unfold IsMajority quorumSize
  decide

/-- A concrete trace (election, vote quorum, no-op append, Figure 8 commit) reaches a state
with a committed entry, so the safety theorems are not vacuous. -/
theorem commit_reachable : ∃ s : ClusterState 1 Nat, Reachable s ∧
    ∃ k e Q, s.committed k e Q := by
  let s0 := initState 1 Nat
  let c : Fin 1 := ⟨0, by decide⟩
  have r1 := Reachable.step Reachable.init (Step.startElection s0 c 1 (by decide))
  let s1 : ClusterState 1 Nat := { s0 with
    term := upd s0.term c 1
    role := upd s0.role c .candidate
    votes := updVote s0.votes c 1 c }
  have hv : ∀ v, (fun _ : Fin 1 => true) v = true → s1.votes v 1 = some c := by
    intro v _
    have : v = c := Fin.ext (by omega)
    subst this
    simp [s1, updVote]
  have r2 := Reachable.step r1 (Step.becomeLeader s1 c 1 _ single_majority
    (by simp [s1]) (by simp [s1]) hv)
  let s2 : ClusterState 1 Nat := { s1 with
    role := upd s1.role c .leader
    isLeader := fun T x => s1.isLeader T x ∨ (T = 1 ∧ x = c)
    hist := upd s1.hist 1 (s1.log c) }
  have r3 := Reachable.step r2 (Step.appendEntry s2 c 0 (by simp [s2]))
  let s3 : ClusterState 1 Nat := { s2 with
    log := upd s2.log c (s2.log c ++ [⟨s2.term c, 0⟩])
    hist := upd s2.hist (s2.term c) (s2.hist (s2.term c) ++ [⟨s2.term c, 0⟩]) }
  have hrep : ∀ v, (fun _ : Fin 1 => true) v = true →
      (s3.log v)[0]? = some ⟨1, 0⟩ ∧ s3.term v = s3.term c := by
    intro v _
    have : v = c := Fin.ext (by omega)
    subst this
    simp [s3, s2, s1, s0, initState]
  have r4 := Reachable.step r3 (Step.commit s3 c 0 ⟨1, 0⟩ _
    (by simp [s3, s2]) (by simp [s3, s2, s1, s0, initState])
    (by simp [s3, s2, s1, s0, initState]) single_majority hrep)
  exact ⟨_, r4, 0, ⟨1, 0⟩, _, Or.inr ⟨rfl, rfl, rfl⟩⟩

/-- In a three-replica cluster, `{0, 1}` is a strict majority. -/
theorem two_of_three_majority : IsMajority (fun i : Fin 3 => decide (i.val < 2)) := by
  unfold IsMajority quorumSize
  decide

/-- Full 3-replica non-vacuity witness exercising all 8 `Step` transitions (`startElection`,
`vote`, `becomeLeader`, `appendEntry`, `replicate`, `commit`, `compact`, `installSnapshot`). -/
theorem three_node_full_protocol_reachable : ∃ s : ClusterState 3 Nat, Reachable s ∧
    (∃ k e Q, s.committed k e Q) ∧ s.snap ⟨0, by decide⟩ = 1 ∧ s.snap ⟨2, by decide⟩ = 1 := by
  let n0 : Fin 3 := ⟨0, by decide⟩
  let n1 : Fin 3 := ⟨1, by decide⟩
  let n2 : Fin 3 := ⟨2, by decide⟩
  let Q : Fin 3 → Bool := fun i => decide (i.val < 2)
  let s0 := initState 3 Nat
  -- 1. startElection on n0 for term 1
  have r1 := Reachable.step Reachable.init (Step.startElection s0 n0 1 (by decide))
  let s1 : ClusterState 3 Nat := { s0 with
    term := upd s0.term n0 1
    role := upd s0.role n0 .candidate
    votes := updVote s0.votes n0 1 n0 }
  -- 2. vote: n1 votes for n0 in term 1
  have r2 := Reachable.step r1 (Step.vote s1 n1 n0 1
    (by simp [s1, s0, initState, upd, n0, n1])
    (by simp [s1, s0, initState, updVote, n0, n1])
    (by simp [s1, upd, n0])
    (by simp [s1, upd, n0])
    (Or.inr ⟨rfl, Nat.le_refl 0⟩))
  let s2 : ClusterState 3 Nat := { s1 with
    term := upd s1.term n1 1
    role := upd s1.role n1 .follower
    votes := updVote s1.votes n1 1 n0 }
  -- 3. becomeLeader: n0 wins term 1 with quorum Q = {0, 1}
  have hv : ∀ v : Fin 3, Q v = true → s2.votes v 1 = some n0 := by
    intro v hQv
    rcases v with ⟨k, hk⟩
    have hlt : k < 2 := by simpa [Q] using hQv
    match k with
    | 0 => simp [s2, s1, updVote, n0, n1]
    | 1 => simp [s2, updVote, n0, n1]
    | k + 2 => omega
  have r3 := Reachable.step r2 (Step.becomeLeader s2 n0 1 Q two_of_three_majority
    (by simp [s2, s1, upd, n0, n1]) (by simp [s2, s1, upd, n0, n1]) hv)
  let s3 : ClusterState 3 Nat := { s2 with
    role := upd s2.role n0 .leader
    isLeader := fun T x => s2.isLeader T x ∨ (T = 1 ∧ x = n0)
    hist := upd s2.hist 1 (s2.log n0) }
  -- 4. appendEntry: n0 appends command 42 at index 0
  have r4 := Reachable.step r3 (Step.appendEntry s3 n0 42 (by simp [s3, upd, n0]))
  let s4 : ClusterState 3 Nat := { s3 with
    log := upd s3.log n0 (s3.log n0 ++ [⟨s3.term n0, 42⟩])
    hist := upd s3.hist (s3.term n0) (s3.hist (s3.term n0) ++ [⟨s3.term n0, 42⟩]) }
  -- 5. replicate: n0 replicates entry 0 to n1
  have hmerge4 : Merge (s4.hist 1) (s4.log n1) 1 [⟨1, 42⟩] := by
    refine Or.inr ⟨?_, ?_⟩
    · intro h
      have hlen := List.IsPrefix.length_le h
      simp [s4, s3, s2, s1, s0, initState, upd, n0, n1] at hlen
    · simp [s4, s3, s2, s1, s0, initState, upd, n0, n1]
  have r5 := Reachable.step r4 (Step.replicate s4 1 n0 n1 0 1 [⟨1, 42⟩]
    (by simp [s4, s3]) (by decide)
    (by simp [s4, s3, s2, upd, n1])
    (Nat.zero_le 1) (by simp [s4, s3, s2, s1, s0, initState, upd, n0, n1])
    (Or.inl rfl) hmerge4)
  let s5 : ClusterState 3 Nat := { s4 with
    term := upd s4.term n1 1
    role := upd s4.role n1 .follower
    log := upd s4.log n1 [⟨1, 42⟩] }
  -- 6. commit: n0 commits index 0 with quorum Q = {0, 1}
  have hrep5 : ∀ v : Fin 3, Q v = true → (s5.log v)[0]? = some ⟨1, 42⟩ ∧ s5.term v = s5.term n0 := by
    intro v hQv
    rcases v with ⟨k, hk⟩
    have hlt : k < 2 := by simpa [Q] using hQv
    match k with
    | 0 => simp [s5, s4, s3, s2, s1, s0, initState, upd, n0, n1]
    | 1 => simp [s5, s4, s3, s2, s1, upd, n0, n1]
    | k + 2 => omega
  have r6 := Reachable.step r5 (Step.commit s5 n0 0 ⟨1, 42⟩ Q
    (by simp [s5, s4, s3, upd, n0, n1])
    (by simp [s5, s4, s3, s2, s1, s0, initState, upd, n0, n1])
    (by simp [s5, s4, s3, s2, s1, upd, n0, n1])
    two_of_three_majority hrep5)
  let s6 : ClusterState 3 Nat := { s5 with
    committed := fun k' e' Q' => s5.committed k' e' Q' ∨ (k' = 0 ∧ e' = ⟨1, 42⟩ ∧ Q' = Q) }
  -- 7. compact: n0 compacts committed entry 0 into snapshot index 1
  have r7 := Reachable.step r6 (Step.compact s6 n0 1 0 ⟨1, 42⟩ Q
    (Or.inr ⟨rfl, rfl, rfl⟩)
    (by simp [s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n1])
    (Nat.le_refl 1))
  let s7 : ClusterState 3 Nat := { s6 with snap := upd s6.snap n0 (max (s6.snap n0) 1) }
  -- 8. installSnapshot: n0 installs snapshot index 1 on lagging replica n2
  have hmerge7 : Merge (s7.hist 1) (s7.log n2) 1 [⟨1, 42⟩] := by
    refine Or.inr ⟨?_, ?_⟩
    · intro h
      have hlen := List.IsPrefix.length_le h
      simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n1, n2] at hlen
    · simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n1]
  have r8 := Reachable.step r7 (Step.installSnapshot s7 1 n0 n2 1 0 ⟨1, 42⟩ Q [⟨1, 42⟩]
    (by simp [s7, s6, s5, s4, s3]) (by decide)
    (by simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n1, n2])
    (Or.inr ⟨rfl, rfl, rfl⟩)
    (by simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n1])
    (Nat.le_refl 1) hmerge7)
  refine ⟨_, r8, ⟨0, ⟨1, 42⟩, Q, Or.inr ⟨rfl, rfl, rfl⟩⟩, ?_, ?_⟩
  · simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n2]
  · simp [s7, s6, s5, s4, s3, s2, s1, s0, initState, upd, n0, n2]

end Witness

end RaftSafety
