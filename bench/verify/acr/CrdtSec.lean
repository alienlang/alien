/-
  bench/verify/acr/CrdtSec.lean
  Dependency-free Lean 4 mechanized Strong Eventual Consistency (SEC) proofs
  for Alien ACR state-based CRDTs (CvRDTs):
    - JoinSemilattice abstraction & generic SEC convergence theorems
    - GCounter (Commutativity, Associativity, Idempotence, Monotonicity)
    - PNCounter (Commutativity, Associativity, Idempotence)
    - LWWRegister (Lexicographic (timestamp, replicaId) tie-breaker: Comm, Assoc, Idem)
    - ORSet (Observed-Remove Add-Wins Set: Comm, Assoc, Idem, add_wins_over_concurrent_remove)
    - ORSetC (clock-tracking OR-Set mirroring `lib/acr_crdt.aln`): the clock invariant holds
      initially, is preserved by add / remove / merge, and makes `orset-add` mint a dot fresh
      w.r.t. every existing dot and tombstone, so a local add is always visible and add-wins
      holds without any external freshness hypothesis.
    - OrdSum (ordinal sum of two join-semilattices): models the `crdt-merge` tag-rank
      tie-breaker for mismatched `CrdtVal` variants (Comm, Assoc, Idem).

  Domain assumptions (stated truthfully):
    - Counters, clocks and dot sequence numbers are modelled as unbounded `Nat`. The Alien
      implementation uses non-negative 61-bit fixnums capped at 2^60 - 1: increments saturate
      at the cap, and `orset-add` / `mvreg-set` refuse to mint past it (returning the state
      unchanged). Every theorem therefore applies to all implementation states whose
      components are below the cap; at the cap the implementation fails closed instead of
      wrapping, which these Nat proofs do not model.
    - LWW timestamps are modelled as `Int`; the implementation clamps local writes and bounds
      wire timestamps to [-(2^60 - 1), 2^60 - 1].
    - `ORSetU` models the exact unique-owner clock-tracking OR-Set in `lib/acr_crdt.aln`, where
      `orset-merge` deterministically resolves any dot shared across elements by lexicographically
      greatest owner so merged states always satisfy `orset-decode`'s wire-validity invariant.
    - `MVReg` models finite vector-clock antichains (`mvreg-merge` = maximal undominated union),
      closing the 5-way `OrdSum` semilattice proof for `CrdtVal`.
    - `SwimMemberState` models the `(incarnation, statusRank)` join-semilattice used by
      `lib/acr_swim.aln`'s `apply-rumor` and incarnation-bump self-refutation.
    - The wire decoders and string encoding themselves are covered by the regression tests in
      `tests/acr/t40_acr_crdt_swim.aln`.

  Zero external dependencies, zero sorry, zero axiom, zero admit.
-/

namespace Alien.Acr.CrdtSec

/-! ## 1. Join-Semilattice & Strong Eventual Consistency (SEC) -/

/-- A join-semilattice with an associative, commutative, idempotent merge operation. -/
class JoinSemilattice (α : Type) where
  merge : α → α → α
  merge_comm : ∀ a b : α, merge a b = merge b a
  merge_assoc : ∀ a b c : α, merge (merge a b) c = merge a (merge b c)
  merge_idem : ∀ a : α, merge a a = a

section SemilatticeLaws

variable {α : Type} [JoinSemilattice α]

/-- Left-commutativity: merging `a` then `b` into `c` equals merging `b` then `a`. -/
theorem merge_left_comm (a b c : α) :
    JoinSemilattice.merge a (JoinSemilattice.merge b c) =
    JoinSemilattice.merge b (JoinSemilattice.merge a c) := by
  rw [← JoinSemilattice.merge_assoc, JoinSemilattice.merge_comm a b, JoinSemilattice.merge_assoc]

/-- Duplicate absorption on the right: re-delivering `b` leaves the state unchanged. -/
theorem merge_absorb_right (a b : α) :
    JoinSemilattice.merge (JoinSemilattice.merge a b) b = JoinSemilattice.merge a b := by
  rw [JoinSemilattice.merge_assoc, JoinSemilattice.merge_idem]

/-- Duplicate absorption on the left. -/
theorem merge_absorb_left (a b : α) :
    JoinSemilattice.merge a (JoinSemilattice.merge a b) = JoinSemilattice.merge a b := by
  rw [← JoinSemilattice.merge_assoc, JoinSemilattice.merge_idem]

/-- Four-way exchange: pairwise anti-entropy gossip merges converge identically. -/
theorem merge_four_exchange (a b c d : α) :
    JoinSemilattice.merge (JoinSemilattice.merge a b) (JoinSemilattice.merge c d) =
    JoinSemilattice.merge (JoinSemilattice.merge a c) (JoinSemilattice.merge b d) := by
  rw [JoinSemilattice.merge_assoc, ← JoinSemilattice.merge_assoc b c d,
      JoinSemilattice.merge_comm b c, JoinSemilattice.merge_assoc c b d,
      ← JoinSemilattice.merge_assoc]

/-- Fold a list of state updates into an initial replica state via semilattice merge. -/
def foldMerge (init : α) : List α → α
  | [] => init
  | x :: xs => foldMerge (JoinSemilattice.merge init x) xs

theorem foldMerge_append (init : α) (xs ys : List α) :
    foldMerge init (xs ++ ys) = foldMerge (foldMerge init xs) ys := by
  induction xs generalizing init with
  | nil => rfl
  | cons x xs ih => exact ih (JoinSemilattice.merge init x)

theorem foldMerge_merge_init (a b : α) (xs : List α) :
    foldMerge (JoinSemilattice.merge a b) xs = JoinSemilattice.merge a (foldMerge b xs) := by
  induction xs generalizing b with
  | nil => rfl
  | cons x xs ih =>
    simp only [foldMerge]
    rw [JoinSemilattice.merge_assoc, ih]

/-- SEC Delivery-Order Independence: swapping any two consecutive updates produces identical state. -/
theorem sec_swap_updates (init u1 u2 : α) (rest : List α) :
    foldMerge init (u1 :: u2 :: rest) = foldMerge init (u2 :: u1 :: rest) := by
  simp only [foldMerge]
  rw [JoinSemilattice.merge_assoc, JoinSemilattice.merge_comm u1 u2, ← JoinSemilattice.merge_assoc]

/-- SEC Duplicate-Delivery Tolerance: delivering the same update twice produces identical state. -/
theorem sec_dup_update (init u : α) (rest : List α) :
    foldMerge init (u :: u :: rest) = foldMerge init (u :: rest) := by
  simp only [foldMerge]
  rw [merge_absorb_right]

/-- SEC Reverse-Order Convergence: applying updates in reverse order converges to the exact same state. -/
theorem sec_reverse_updates (init : α) (xs : List α) :
    foldMerge init xs.reverse = foldMerge init xs := by
  induction xs generalizing init with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.reverse_cons, foldMerge_append, foldMerge]
    rw [ih]
    rw [foldMerge_merge_init, JoinSemilattice.merge_comm (foldMerge init xs) x]
    rw [← foldMerge_merge_init, JoinSemilattice.merge_comm x init]
    exact foldMerge_merge_init init x xs

end SemilatticeLaws

/-! ## 2. G-Counter (Grow-Only Counter) -/

/-- State-based Grow-Only Counter over `n` replicas. -/
structure GCounter (n : Nat) where
  counts : Fin n → Nat

namespace GCounter

/-- Initial all-zero G-Counter. -/
def zero (n : Nat) : GCounter n :=
  ⟨fun _ => 0⟩

/-- Increment replica `r`'s slot by non-negative `delta`. -/
def inc {n : Nat} (c : GCounter n) (r : Fin n) (delta : Nat) : GCounter n :=
  ⟨fun i => if i = r then c.counts i + delta else c.counts i⟩

/-- Pointwise maximum merge of two G-Counters. -/
def merge {n : Nat} (a b : GCounter n) : GCounter n :=
  ⟨fun i => Nat.max (a.counts i) (b.counts i)⟩

/-- Sum `f 0 + ... + f (k - 1)` for `k ≤ n`. -/
def sumUpTo {n : Nat} (f : Fin n → Nat) : (k : Nat) → k ≤ n → Nat
  | 0, _ => 0
  | k + 1, hk =>
    sumUpTo f k (Nat.le_of_succ_le hk) + f ⟨k, hk⟩

/-- Total counter value across all `n` replicas. -/
def value {n : Nat} (c : GCounter n) : Nat :=
  sumUpTo c.counts n (Nat.le_refl n)

theorem merge_comm {n : Nat} (a b : GCounter n) : merge a b = merge b a := by
  cases a; cases b
  simp only [merge, GCounter.mk.injEq]
  funext i
  exact Nat.max_comm _ _

theorem merge_assoc {n : Nat} (a b c : GCounter n) :
    merge (merge a b) c = merge a (merge b c) := by
  cases a; cases b; cases c
  simp only [merge, GCounter.mk.injEq]
  funext i
  exact Nat.max_assoc _ _ _

theorem merge_idem {n : Nat} (a : GCounter n) : merge a a = a := by
  cases a
  simp only [merge, GCounter.mk.injEq]
  funext i
  exact Nat.max_self _

instance {n : Nat} : JoinSemilattice (GCounter n) where
  merge := GCounter.merge
  merge_comm := GCounter.merge_comm
  merge_assoc := GCounter.merge_assoc
  merge_idem := GCounter.merge_idem

private theorem sumUpTo_mono {n : Nat} (f g : Fin n → Nat)
    (h : ∀ i : Fin n, f i ≤ g i) :
    ∀ (k : Nat) (hk : k ≤ n), sumUpTo f k hk ≤ sumUpTo g k hk := by
  intro k
  induction k with
  | zero =>
    intro _
    exact Nat.le_refl 0
  | succ k ih =>
    intro hk
    simp only [sumUpTo]
    exact Nat.add_le_add (ih (Nat.le_of_succ_le hk)) (h ⟨k, hk⟩)

/-- Monotonicity of G-Counter merge: `value a ≤ value (merge a b)`. -/
theorem value_mono_left {n : Nat} (a b : GCounter n) :
    a.value ≤ (merge a b).value := by
  apply sumUpTo_mono
  intro i
  exact Nat.le_max_left (a.counts i) (b.counts i)

/-- Symmetric monotonicity: `value b ≤ value (merge a b)`. -/
theorem value_mono_right {n : Nat} (a b : GCounter n) :
    b.value ≤ (merge a b).value := by
  rw [merge_comm]
  exact value_mono_left b a

/-- Monotonicity of local increment: `value c ≤ value (inc c r delta)`. -/
theorem value_inc_mono {n : Nat} (c : GCounter n) (r : Fin n) (delta : Nat) :
    c.value ≤ (inc c r delta).value := by
  apply sumUpTo_mono
  intro i
  simp only [inc]
  split
  · exact Nat.le_add_right _ _
  · exact Nat.le_refl _

end GCounter

/-! ## 3. PN-Counter (Positive-Negative Counter) -/

/-- State-based PN-Counter built from a pair of G-Counters (`pos` and `neg`). -/
structure PNCounter (n : Nat) where
  pos : GCounter n
  neg : GCounter n

namespace PNCounter

def zero (n : Nat) : PNCounter n :=
  ⟨GCounter.zero n, GCounter.zero n⟩

def inc {n : Nat} (c : PNCounter n) (r : Fin n) (delta : Nat) : PNCounter n :=
  ⟨c.pos.inc r delta, c.neg⟩

def dec {n : Nat} (c : PNCounter n) (r : Fin n) (delta : Nat) : PNCounter n :=
  ⟨c.pos, c.neg.inc r delta⟩

def value {n : Nat} (c : PNCounter n) : Int :=
  Int.ofNat c.pos.value - Int.ofNat c.neg.value

def merge {n : Nat} (a b : PNCounter n) : PNCounter n :=
  ⟨GCounter.merge a.pos b.pos, GCounter.merge a.neg b.neg⟩

theorem merge_comm {n : Nat} (a b : PNCounter n) : merge a b = merge b a := by
  cases a; cases b
  simp only [merge, PNCounter.mk.injEq]
  exact ⟨GCounter.merge_comm _ _, GCounter.merge_comm _ _⟩

theorem merge_assoc {n : Nat} (a b c : PNCounter n) :
    merge (merge a b) c = merge a (merge b c) := by
  cases a; cases b; cases c
  simp only [merge, PNCounter.mk.injEq]
  exact ⟨GCounter.merge_assoc _ _ _, GCounter.merge_assoc _ _ _⟩

theorem merge_idem {n : Nat} (a : PNCounter n) : merge a a = a := by
  cases a
  simp only [merge, PNCounter.mk.injEq]
  exact ⟨GCounter.merge_idem _, GCounter.merge_idem _⟩

instance {n : Nat} : JoinSemilattice (PNCounter n) where
  merge := PNCounter.merge
  merge_comm := PNCounter.merge_comm
  merge_assoc := PNCounter.merge_assoc
  merge_idem := PNCounter.merge_idem

end PNCounter

/-! ## 4. LWW-Register (Last-Write-Wins Register) -/

/-- Strict total order interface (dependency-free). -/
class StrictTotalOrder (α : Type) where
  lt : α → α → Prop
  decLt : DecidableRel lt
  lt_irrefl : ∀ a, ¬ lt a a
  lt_trans : ∀ a b c, lt a b → lt b c → lt a c
  lt_trichotomy : ∀ a b, lt a b ∨ a = b ∨ lt b a

@[instance_reducible]
instance instDecidableStrictTotalOrderLt {α : Type} [StrictTotalOrder α] :
    DecidableRel (StrictTotalOrder.lt (α := α)) :=
  StrictTotalOrder.decLt

instance : StrictTotalOrder Nat where
  lt := (· < ·)
  decLt := inferInstance
  lt_irrefl := Nat.lt_irrefl
  lt_trans := fun _ _ _ => Nat.lt_trans
  lt_trichotomy := Nat.lt_trichotomy

instance : StrictTotalOrder Int where
  lt := (· < ·)
  decLt := inferInstance
  lt_irrefl := Int.lt_irrefl
  lt_trans := fun _ _ _ => Int.lt_trans
  lt_trichotomy := Int.lt_trichotomy

/-- Lexicographic order on byte/nat lists (models UTF-8 string comparison). -/
def listLt {α : Type} [StrictTotalOrder α] : List α → List α → Prop
  | [], [] => False
  | [], _ :: _ => True
  | _ :: _, [] => False
  | x :: xs, y :: ys =>
    StrictTotalOrder.lt x y ∨ (x = y ∧ listLt xs ys)

def decidableListLt {α : Type} [StrictTotalOrder α] [DecidableEq α] :
    (xs ys : List α) → Decidable (listLt xs ys)
  | [], [] => isFalse (by simp [listLt])
  | [], _ :: _ => isTrue (by simp [listLt])
  | _ :: _, [] => isFalse (by simp [listLt])
  | x :: xs, y :: ys =>
    match StrictTotalOrder.decLt x y with
    | isTrue h => isTrue (Or.inl h)
    | isFalse hxy =>
      match decEq x y with
      | isFalse hne =>
        isFalse (by
          intro h
          rcases h with hlt | ⟨heq, _⟩
          · exact hxy hlt
          · exact hne heq)
      | isTrue heq =>
        match decidableListLt xs ys with
        | isTrue htail => isTrue (Or.inr ⟨heq, htail⟩)
        | isFalse hntail =>
          isFalse (by
            intro h
            rcases h with hlt | ⟨_, htail⟩
            · exact hxy hlt
            · exact hntail htail)

instance instDecidableListLt {α : Type} [StrictTotalOrder α] [DecidableEq α] :
    DecidableRel (listLt (α := α)) :=
  decidableListLt

theorem listLt_irrefl {α : Type} [StrictTotalOrder α] : ∀ xs : List α, ¬ listLt xs xs
  | [] => by simp [listLt]
  | x :: xs => by
    intro h
    rcases h with hlt | ⟨_, hxs⟩
    · exact StrictTotalOrder.lt_irrefl x hlt
    · exact listLt_irrefl xs hxs

theorem listLt_trans {α : Type} [StrictTotalOrder α] :
    ∀ xs ys zs : List α, listLt xs ys → listLt ys zs → listLt xs zs
  | [], [], _, h1, _ => False.elim h1
  | [], _ :: _, [], _, h2 => False.elim h2
  | [], _ :: _, _ :: _, _, _ => trivial
  | _ :: _, [], _, h1, _ => False.elim h1
  | _ :: _, _ :: _, [], _, h2 => False.elim h2
  | x :: xs, y :: ys, z :: zs, h1, h2 => by
    rcases h1 with hxy | ⟨rfl, hxs⟩
    · rcases h2 with hyz | ⟨rfl, _⟩
      · exact Or.inl (StrictTotalOrder.lt_trans x y z hxy hyz)
      · exact Or.inl hxy
    · rcases h2 with hyz | ⟨rfl, hys⟩
      · exact Or.inl hyz
      · exact Or.inr ⟨rfl, listLt_trans xs ys zs hxs hys⟩

theorem listLt_trichotomy {α : Type} [StrictTotalOrder α] :
    ∀ xs ys : List α, listLt xs ys ∨ xs = ys ∨ listLt ys xs
  | [], [] => Or.inr (Or.inl rfl)
  | [], _ :: _ => Or.inl trivial
  | _ :: _, [] => Or.inr (Or.inr trivial)
  | x :: xs, y :: ys => by
    rcases StrictTotalOrder.lt_trichotomy x y with hxy | rfl | hyx
    · exact Or.inl (Or.inl hxy)
    · rcases listLt_trichotomy xs ys with hxs | rfl | hys
      · exact Or.inl (Or.inr ⟨rfl, hxs⟩)
      · exact Or.inr (Or.inl rfl)
      · exact Or.inr (Or.inr (Or.inr ⟨rfl, hys⟩))
    · exact Or.inr (Or.inr (Or.inl hyx))

instance {α : Type} [StrictTotalOrder α] [DecidableEq α] : StrictTotalOrder (List α) where
  lt := listLt
  decLt := instDecidableListLt
  lt_irrefl := listLt_irrefl
  lt_trans := listLt_trans
  lt_trichotomy := listLt_trichotomy

/-- State-based LWW-Register with timestamp, replica identifier, and value. -/
structure LWWRegister (R V : Type) where
  val : V
  ts : Int
  replica : R
  deriving DecidableEq

namespace LWWRegister

/-- Exact lexicographic `(timestamp, replicaId)` order, with `val` tie-breaker for full totality. -/
def lt {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V]
    (a b : LWWRegister R V) : Prop :=
  a.ts < b.ts ∨
  (a.ts = b.ts ∧ StrictTotalOrder.lt a.replica b.replica) ∨
  (a.ts = b.ts ∧ a.replica = b.replica ∧ StrictTotalOrder.lt a.val b.val)

instance {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R] :
    DecidableRel (lt (R := R) (V := V)) := fun a b => by
  unfold lt
  infer_instance

theorem lt_irrefl {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V]
    (a : LWWRegister R V) : ¬ lt a a := by
  intro h
  rcases h with hts | ⟨_, hr⟩ | ⟨_, _, hv⟩
  · exact Int.lt_irrefl a.ts hts
  · exact StrictTotalOrder.lt_irrefl a.replica hr
  · exact StrictTotalOrder.lt_irrefl a.val hv

theorem lt_trans {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V]
    (a b c : LWWRegister R V) (hab : lt a b) (hbc : lt b c) : lt a c := by
  unfold lt
  rcases hab with hts1 | ⟨hts1, hr1⟩ | ⟨hts1, hr1, hv1⟩
  · rcases hbc with hts2 | ⟨hts2, _⟩ | ⟨hts2, _, _⟩
    · exact Or.inl (Int.lt_trans hts1 hts2)
    · rw [← hts2]; exact Or.inl hts1
    · rw [← hts2]; exact Or.inl hts1
  · rcases hbc with hts2 | ⟨hts2, hr2⟩ | ⟨hts2, hr2, _⟩
    · rw [hts1]; exact Or.inl hts2
    · exact Or.inr (Or.inl ⟨hts1.trans hts2, StrictTotalOrder.lt_trans _ _ _ hr1 hr2⟩)
    · rw [← hr2]; exact Or.inr (Or.inl ⟨hts1.trans hts2, hr1⟩)
  · rcases hbc with hts2 | ⟨hts2, hr2⟩ | ⟨hts2, hr2, hv2⟩
    · rw [hts1]; exact Or.inl hts2
    · rw [hr1]; exact Or.inr (Or.inl ⟨hts1.trans hts2, hr2⟩)
    · exact Or.inr (Or.inr ⟨hts1.trans hts2, hr1.trans hr2, StrictTotalOrder.lt_trans _ _ _ hv1 hv2⟩)

theorem lt_trichotomy {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V]
    (a b : LWWRegister R V) : lt a b ∨ a = b ∨ lt b a := by
  cases a with | mk va ta ra =>
  cases b with | mk vb tb rb =>
  rcases Int.lt_trichotomy ta tb with hts | hts | hts
  · exact Or.inl (Or.inl hts)
  · subst hts
    rcases StrictTotalOrder.lt_trichotomy ra rb with hr | hr | hr
    · exact Or.inl (Or.inr (Or.inl ⟨rfl, hr⟩))
    · subst hr
      rcases StrictTotalOrder.lt_trichotomy va vb with hv | hv | hv
      · exact Or.inl (Or.inr (Or.inr ⟨rfl, rfl, hv⟩))
      · subst hv
        exact Or.inr (Or.inl rfl)
      · exact Or.inr (Or.inr (Or.inr (Or.inr ⟨rfl, rfl, hv⟩)))
    · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨rfl, hr⟩)))
  · exact Or.inr (Or.inr (Or.inl hts))

theorem lt_asymm {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V]
    {a b : LWWRegister R V} (h : lt a b) : ¬ lt b a :=
  fun hba => lt_irrefl a (lt_trans a b a h hba)

/-- Merge two LWW-Registers by selecting the greater under `(ts, replica, val)`. -/
def merge {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R]
    (a b : LWWRegister R V) : LWWRegister R V :=
  if lt a b then b else a

theorem merge_comm {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R]
    (a b : LWWRegister R V) : merge a b = merge b a := by
  unfold merge
  rcases lt_trichotomy a b with hab | rfl | hba
  · simp [hab, lt_asymm hab]
  · simp [lt_irrefl a]
  · simp [hba, lt_asymm hba]

theorem merge_assoc {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R]
    (a b c : LWWRegister R V) : merge (merge a b) c = merge a (merge b c) := by
  unfold merge
  by_cases hab : lt a b
  · by_cases hbc : lt b c
    · simp [hab, hbc, lt_trans a b c hab hbc]
    · simp [hab, hbc]
  · by_cases hbc : lt b c
    · simp [hab, hbc]
    · have hnac : ¬ lt a c := by
        intro hac
        rcases lt_trichotomy a b with h1 | h1 | h1
        · exact hab h1
        · subst h1
          exact hbc hac
        · rcases lt_trichotomy b c with h2 | h2 | h2
          · exact hbc h2
          · subst h2
            exact lt_irrefl a (lt_trans a b a hac h1)
          · exact lt_irrefl a (lt_trans a c a hac (lt_trans c b a h2 h1))
      simp [hab, hbc, hnac]

theorem merge_idem {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R]
    (a : LWWRegister R V) : merge a a = a := by
  unfold merge
  simp [lt_irrefl a]

instance {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R] :
    JoinSemilattice (LWWRegister R V) where
  merge := LWWRegister.merge
  merge_comm := LWWRegister.merge_comm
  merge_assoc := LWWRegister.merge_assoc
  merge_idem := LWWRegister.merge_idem

/-- Deterministic `(timestamp, replicaId)` tie-breaker theorem: equal timestamps resolve by `replicaId`. -/
theorem tie_breaker_replica {R V : Type} [StrictTotalOrder R] [StrictTotalOrder V] [DecidableEq R]
    (a b : LWWRegister R V) (hts : a.ts = b.ts) (hr : StrictTotalOrder.lt a.replica b.replica) :
    merge a b = b ∧ merge b a = b := by
  have hab : lt a b := Or.inr (Or.inl ⟨hts, hr⟩)
  constructor
  · unfold merge; simp [hab]
  · rw [merge_comm]; unfold merge; simp [hab]

end LWWRegister

/-! ## 5. OR-Set (Observed-Remove Add-Wins Set) -/

/-- Globally unique dot tag `(replica, seq)` minted on each add operation. -/
structure Dot (R : Type) where
  replica : R
  seq : Nat
  deriving DecidableEq

/-- State-based Observed-Remove Set tracking added `(elem, dot)` pairs and tombstoned dots. -/
structure ORSet (E R : Type) where
  adds : E → Dot R → Bool
  tombstones : Dot R → Bool

namespace ORSet

/-- Empty OR-Set. -/
def empty (E R : Type) : ORSet E R :=
  ⟨fun _ _ => false, fun _ => false⟩

/-- Add element `e` tagged with unique dot `d`. -/
def add {E R : Type} [DecidableEq E] [DecidableEq R]
    (s : ORSet E R) (e : E) (d : Dot R) : ORSet E R :=
  ⟨fun e' d' => if e' = e ∧ d' = d then true else s.adds e' d', s.tombstones⟩

/-- Remove element `e` by tombstoning all currently observed dots of `e`. -/
def remove {E R : Type} (s : ORSet E R) (e : E) : ORSet E R :=
  ⟨s.adds, fun d => s.tombstones d || s.adds e d⟩

/-- Element `e` is present iff it has at least one added dot not in `tombstones`. -/
def contains {E R : Type} (s : ORSet E R) (e : E) : Prop :=
  ∃ d : Dot R, s.adds e d = true ∧ s.tombstones d = false

/-- Merge two OR-Sets via pointwise union of `adds` and `tombstones`. -/
def merge {E R : Type} (a b : ORSet E R) : ORSet E R :=
  ⟨fun e d => a.adds e d || b.adds e d,
   fun d => a.tombstones d || b.tombstones d⟩

theorem merge_comm {E R : Type} (a b : ORSet E R) : merge a b = merge b a := by
  cases a; cases b
  simp only [merge, ORSet.mk.injEq]
  constructor
  · funext e d; exact Bool.or_comm _ _
  · funext d; exact Bool.or_comm _ _

theorem merge_assoc {E R : Type} (a b c : ORSet E R) :
    merge (merge a b) c = merge a (merge b c) := by
  cases a; cases b; cases c
  simp only [merge, ORSet.mk.injEq]
  constructor
  · funext e d; exact Bool.or_assoc _ _ _
  · funext d; exact Bool.or_assoc _ _ _

theorem merge_idem {E R : Type} (a : ORSet E R) : merge a a = a := by
  cases a
  simp only [merge, ORSet.mk.injEq]
  constructor
  · funext e d; exact Bool.or_self _
  · funext d; exact Bool.or_self _

instance {E R : Type} : JoinSemilattice (ORSet E R) where
  merge := ORSet.merge
  merge_comm := ORSet.merge_comm
  merge_assoc := ORSet.merge_assoc
  merge_idem := ORSet.merge_idem

/-- After removing `e`, `e` is no longer contained in the resulting state. -/
theorem remove_removes_observed {E R : Type} (s : ORSet E R) (e : E) :
    ¬ (s.remove e).contains e := by
  intro ⟨d, hadd, htomb⟩
  simp only [remove] at hadd htomb
  rw [hadd, Bool.or_true] at htomb
  exact Bool.noConfusion htomb

/-- Add-Wins Semantics: a concurrent add with a fresh dot `d` always beats a concurrent remove. -/
theorem add_wins_over_concurrent_remove {E R : Type} [DecidableEq E] [DecidableEq R]
    (s : ORSet E R) (e : E) (d : Dot R)
    (hfresh_add : s.adds e d = false)
    (hfresh_tomb : s.tombstones d = false) :
    ((s.add e d).merge (s.remove e)).contains e ∧
    ((s.remove e).merge (s.add e d)).contains e := by
  have h1 : ((s.add e d).merge (s.remove e)).contains e := by
    refine ⟨d, ?_, ?_⟩
    · simp only [merge, add, remove, and_self, ↓reduceIte, Bool.true_or]
    · simp only [merge, add, remove, hfresh_tomb, hfresh_add, Bool.or_false]
  constructor
  · exact h1
  · rw [merge_comm]
    exact h1

end ORSet

/-! ## 6. Clock-Tracking OR-Set: Fresh Dot Generation (mirrors `orset-add`) -/

/-- OR-Set state as implemented: added dots per element, tombstoned dots, and per-replica clocks. -/
structure ORSetC (E R : Type) where
  adds : E → Dot R → Bool
  tombstones : Dot R → Bool
  clocks : R → Nat

namespace ORSetC

/-- Clock invariant enforced by `orset-decode`: every added or tombstoned dot is covered by its replica clock. -/
def ClockInv {E R : Type} (s : ORSetC E R) : Prop :=
  (∀ e d, s.adds e d = true → d.seq ≤ s.clocks d.replica) ∧
  (∀ d, s.tombstones d = true → d.seq ≤ s.clocks d.replica)

/-- Empty OR-Set with all clocks at zero (`orset-new`). -/
def empty (E R : Type) : ORSetC E R :=
  ⟨fun _ _ => false, fun _ => false, fun _ => 0⟩

/-- The dot `orset-add` mints for replica `r`: `(r, clocks[r] + 1)`. -/
def freshDot {E R : Type} (s : ORSetC E R) (r : R) : Dot R :=
  ⟨r, s.clocks r + 1⟩

/-- `orset-add`: tag `e` with the fresh dot of `r` and advance `clocks[r]`. -/
def add {E R : Type} [DecidableEq E] [DecidableEq R]
    (s : ORSetC E R) (r : R) (e : E) : ORSetC E R :=
  ⟨fun e' d' => if e' = e ∧ d' = s.freshDot r then true else s.adds e' d',
   s.tombstones,
   fun r' => if r' = r then s.clocks r + 1 else s.clocks r'⟩

/-- `orset-remove`: tombstone every observed dot of `e`; clocks are unchanged. -/
def remove {E R : Type} (s : ORSetC E R) (e : E) : ORSetC E R :=
  ⟨s.adds, fun d => s.tombstones d || s.adds e d, s.clocks⟩

/-- `orset-merge`: union of adds and tombstones, pointwise maximum of clocks. -/
def merge {E R : Type} (a b : ORSetC E R) : ORSetC E R :=
  ⟨fun e d => a.adds e d || b.adds e d,
   fun d => a.tombstones d || b.tombstones d,
   fun r => Nat.max (a.clocks r) (b.clocks r)⟩

/-- Element `e` is present iff it has an added dot that is not tombstoned. -/
def contains {E R : Type} (s : ORSetC E R) (e : E) : Prop :=
  ∃ d : Dot R, s.adds e d = true ∧ s.tombstones d = false

theorem merge_comm {E R : Type} (a b : ORSetC E R) : merge a b = merge b a := by
  cases a; cases b
  simp only [merge, ORSetC.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext e d; exact Bool.or_comm _ _
  · funext d; exact Bool.or_comm _ _
  · funext r; exact Nat.max_comm _ _

theorem merge_assoc {E R : Type} (a b c : ORSetC E R) :
    merge (merge a b) c = merge a (merge b c) := by
  cases a; cases b; cases c
  simp only [merge, ORSetC.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext e d; exact Bool.or_assoc _ _ _
  · funext d; exact Bool.or_assoc _ _ _
  · funext r; exact Nat.max_assoc _ _ _

theorem merge_idem {E R : Type} (a : ORSetC E R) : merge a a = a := by
  cases a
  simp only [merge, ORSetC.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext e d; exact Bool.or_self _
  · funext d; exact Bool.or_self _
  · funext r; exact Nat.max_self _

instance {E R : Type} : JoinSemilattice (ORSetC E R) where
  merge := ORSetC.merge
  merge_comm := ORSetC.merge_comm
  merge_assoc := ORSetC.merge_assoc
  merge_idem := ORSetC.merge_idem

/-- The empty set satisfies the clock invariant. -/
theorem empty_inv (E R : Type) : ClockInv (empty E R) := by
  constructor
  · intro _ _ h; simp [empty] at h
  · intro _ h; simp [empty] at h

/-- Under the clock invariant the minted dot is not yet attached to any element. -/
theorem freshDot_not_added {E R : Type} {s : ORSetC E R} (h : ClockInv s) (r : R) (e : E) :
    s.adds e (s.freshDot r) = false := by
  cases hb : s.adds e (s.freshDot r) with
  | false => rfl
  | true =>
    have hle := h.1 e (s.freshDot r) hb
    simp only [freshDot] at hle
    omega

/-- Under the clock invariant the minted dot is not tombstoned. -/
theorem freshDot_not_tombstoned {E R : Type} {s : ORSetC E R} (h : ClockInv s) (r : R) :
    s.tombstones (s.freshDot r) = false := by
  cases hb : s.tombstones (s.freshDot r) with
  | false => rfl
  | true =>
    have hle := h.2 (s.freshDot r) hb
    simp only [freshDot] at hle
    omega

/-- Freshness w.r.t. all existing state: the minted dot is in no element's dot set and no tombstone. -/
theorem freshDot_fresh {E R : Type} {s : ORSetC E R} (h : ClockInv s) (r : R) :
    (∀ e, s.adds e (s.freshDot r) = false) ∧ s.tombstones (s.freshDot r) = false :=
  ⟨fun e => freshDot_not_added h r e, freshDot_not_tombstoned h r⟩

/-- `orset-add` preserves the clock invariant. -/
theorem add_inv {E R : Type} [DecidableEq E] [DecidableEq R]
    {s : ORSetC E R} (h : ClockInv s) (r : R) (e : E) : ClockInv (s.add r e) := by
  constructor
  · intro e' d' hd
    simp only [add] at hd ⊢
    by_cases hc : e' = e ∧ d' = s.freshDot r
    · obtain ⟨_, rfl⟩ := hc
      simp [freshDot]
    · simp only [hc, ↓reduceIte] at hd
      have hle := h.1 e' d' hd
      split
      · next heq => rw [heq] at hle; omega
      · exact hle
  · intro d hd
    simp only [add] at hd ⊢
    have hle := h.2 d hd
    split
    · next heq => rw [heq] at hle; omega
    · exact hle

/-- `orset-remove` preserves the clock invariant (tombstones are observed dots). -/
theorem remove_inv {E R : Type} {s : ORSetC E R} (h : ClockInv s) (e : E) : ClockInv (s.remove e) := by
  constructor
  · intro e' d hd
    exact h.1 e' d hd
  · intro d hd
    simp only [remove, Bool.or_eq_true] at hd
    rcases hd with ht | ha
    · exact h.2 d ht
    · exact h.1 e d ha

/-- `orset-merge` preserves the clock invariant. -/
theorem merge_inv {E R : Type} {a b : ORSetC E R} (ha : ClockInv a) (hb : ClockInv b) :
    ClockInv (a.merge b) := by
  constructor
  · intro e d hd
    simp only [merge, Bool.or_eq_true] at hd ⊢
    rcases hd with h1 | h2
    · exact Nat.le_trans (ha.1 e d h1) (Nat.le_max_left _ _)
    · exact Nat.le_trans (hb.1 e d h2) (Nat.le_max_right _ _)
  · intro d hd
    simp only [merge, Bool.or_eq_true] at hd ⊢
    rcases hd with h1 | h2
    · exact Nat.le_trans (ha.2 d h1) (Nat.le_max_left _ _)
    · exact Nat.le_trans (hb.2 d h2) (Nat.le_max_right _ _)

/-- A local `orset-add` is always visible: no accepted state can pre-tombstone the minted dot. -/
theorem add_contains {E R : Type} [DecidableEq E] [DecidableEq R]
    {s : ORSetC E R} (h : ClockInv s) (r : R) (e : E) : (s.add r e).contains e :=
  ⟨s.freshDot r, by simp [add], by simp only [add]; exact freshDot_not_tombstoned h r⟩

/-- Merging any invariant-satisfying peer state before a local add cannot suppress that add. -/
theorem merge_then_add_contains {E R : Type} [DecidableEq E] [DecidableEq R]
    {a b : ORSetC E R} (ha : ClockInv a) (hb : ClockInv b) (r : R) (e : E) :
    ((a.merge b).add r e).contains e :=
  add_contains (merge_inv ha hb) r e

/-- Add-wins with freshness derived from the clock invariant rather than assumed. -/
theorem add_wins_over_concurrent_remove {E R : Type} [DecidableEq E] [DecidableEq R]
    {s : ORSetC E R} (h : ClockInv s) (r : R) (e : E) :
    ((s.add r e).merge (s.remove e)).contains e ∧
    ((s.remove e).merge (s.add r e)).contains e := by
  have ht := freshDot_not_tombstoned h r
  have hn := freshDot_not_added h r e
  refine ⟨⟨s.freshDot r, ?_, ?_⟩, ⟨s.freshDot r, ?_, ?_⟩⟩ <;> simp [merge, add, remove, ht, hn]

end ORSetC

/-! ## 7. Ordinal Sum: Mixed-Variant `crdt-merge` -/

/-- Ordinal sum of two states: every `hi` state dominates every `lo` state. `CrdtVal` with the
    `crdt-tag-rank` order GCounter < PNCounter < LWW < ORSet < MVReg is the iterated ordinal sum
    `OrdSum GC (OrdSum PN (OrdSum LWW (OrdSum OR MV)))`. -/
inductive OrdSum (α β : Type) where
  | lo : α → OrdSum α β
  | hi : β → OrdSum α β

namespace OrdSum

/-- Same-side states merge with their own join; across sides the `hi` state wins. -/
def merge {α β : Type} [JoinSemilattice α] [JoinSemilattice β] : OrdSum α β → OrdSum α β → OrdSum α β
  | lo a, lo b => lo (JoinSemilattice.merge a b)
  | lo _, hi b => hi b
  | hi a, lo _ => hi a
  | hi a, hi b => hi (JoinSemilattice.merge a b)

theorem merge_comm {α β : Type} [JoinSemilattice α] [JoinSemilattice β] (x y : OrdSum α β) :
    merge x y = merge y x := by
  cases x <;> cases y <;> simp only [merge, JoinSemilattice.merge_comm]

theorem merge_assoc {α β : Type} [JoinSemilattice α] [JoinSemilattice β] (x y z : OrdSum α β) :
    merge (merge x y) z = merge x (merge y z) := by
  cases x <;> cases y <;> cases z <;> simp only [merge, JoinSemilattice.merge_assoc]

theorem merge_idem {α β : Type} [JoinSemilattice α] [JoinSemilattice β] (x : OrdSum α β) :
    merge x x = x := by
  cases x <;> simp only [merge, JoinSemilattice.merge_idem]

instance {α β : Type} [JoinSemilattice α] [JoinSemilattice β] : JoinSemilattice (OrdSum α β) where
  merge := OrdSum.merge
  merge_comm := OrdSum.merge_comm
  merge_assoc := OrdSum.merge_assoc
  merge_idem := OrdSum.merge_idem

end OrdSum

/-! ## 8. Unique-Owner Clock-Tracking OR-Set (`ORSetU`, mirrors wire-closed `orset-merge`) -/

/-- Lexicographic option join: `none` is bottom and colliding elements resolve to the greater one. -/
def optMax {E : Type} [StrictTotalOrder E] (a b : Option E) : Option E :=
  match a, b with
  | none, y => y
  | x, none => x
  | some x, some y => if StrictTotalOrder.lt x y then some y else some x

theorem optMax_comm {E : Type} [StrictTotalOrder E] (a b : Option E) :
    optMax a b = optMax b a := by
  cases a with
  | none => cases b <;> rfl
  | some x =>
    cases b with
    | none => rfl
    | some y =>
      simp only [optMax]
      rcases StrictTotalOrder.lt_trichotomy x y with hxy | rfl | hyx
      · have hnyx : ¬ StrictTotalOrder.lt y x :=
          fun h => StrictTotalOrder.lt_irrefl x (StrictTotalOrder.lt_trans x y x hxy h)
        simp [hxy, hnyx]
      · simp [StrictTotalOrder.lt_irrefl x]
      · have hnxy : ¬ StrictTotalOrder.lt x y :=
          fun h => StrictTotalOrder.lt_irrefl x (StrictTotalOrder.lt_trans x y x h hyx)
        simp [hyx, hnxy]

theorem optMax_assoc {E : Type} [StrictTotalOrder E] (a b c : Option E) :
    optMax (optMax a b) c = optMax a (optMax b c) := by
  cases a with
  | none => rfl
  | some x =>
    cases b with
    | none => rfl
    | some y =>
      cases c with
      | none => by_cases hxy : StrictTotalOrder.lt x y <;> simp [optMax, hxy]
      | some z =>
        simp only [optMax]
        by_cases hxy : StrictTotalOrder.lt x y
        · by_cases hyz : StrictTotalOrder.lt y z
          · simp [hxy, hyz, StrictTotalOrder.lt_trans x y z hxy hyz]
          · simp [hxy, hyz]
        · by_cases hyz : StrictTotalOrder.lt y z
          · simp [hxy, hyz]
          · have hnxz : ¬ StrictTotalOrder.lt x z := by
              intro hxz
              rcases StrictTotalOrder.lt_trichotomy x y with h1 | rfl | h1
              · exact hxy h1
              · exact hyz hxz
              · rcases StrictTotalOrder.lt_trichotomy y z with h2 | rfl | h2
                · exact hyz h2
                · exact StrictTotalOrder.lt_irrefl x (StrictTotalOrder.lt_trans x y x hxz h1)
                · exact StrictTotalOrder.lt_irrefl x
                    (StrictTotalOrder.lt_trans x z x hxz (StrictTotalOrder.lt_trans z y x h2 h1))
            simp [hxy, hyz, hnxz]

theorem optMax_idem {E : Type} [StrictTotalOrder E] (a : Option E) :
    optMax a a = a := by
  cases a with
  | none => rfl
  | some x => simp [optMax, StrictTotalOrder.lt_irrefl x]

/-- OR-Set enforcing unique dot ownership (`owner : Dot R → Option E`), matching `orset-decode`
    and `orset-merge`'s lexicographic tie-break on colliding dots. -/
structure ORSetU (E R : Type) where
  owner : Dot R → Option E
  tombstones : Dot R → Bool
  clocks : R → Nat

namespace ORSetU

/-- Wire-validity invariant enforced by `orset-decode`: every owned dot is covered by its replica
    clock, and every tombstoned dot has an owner (no orphan tombstones, no shared dots). -/
def WireInv {E R : Type} (s : ORSetU E R) : Prop :=
  (∀ d e, s.owner d = some e → d.seq ≤ s.clocks d.replica) ∧
  (∀ d, s.tombstones d = true → s.owner d ≠ none)

def empty (E R : Type) : ORSetU E R :=
  ⟨fun _ => none, fun _ => false, fun _ => 0⟩

def freshDot {E R : Type} (s : ORSetU E R) (r : R) : Dot R :=
  ⟨r, s.clocks r + 1⟩

def add {E R : Type} [DecidableEq R] (s : ORSetU E R) (r : R) (e : E) : ORSetU E R :=
  ⟨fun d => if d = s.freshDot r then some e else s.owner d,
   s.tombstones,
   fun r' => if r' = r then s.clocks r + 1 else s.clocks r'⟩

def remove {E R : Type} [DecidableEq E] (s : ORSetU E R) (e : E) : ORSetU E R :=
  ⟨s.owner, fun d => s.tombstones d || decide (s.owner d = some e), s.clocks⟩

def contains {E R : Type} (s : ORSetU E R) (e : E) : Prop :=
  ∃ d : Dot R, s.owner d = some e ∧ s.tombstones d = false

def merge {E R : Type} [StrictTotalOrder E] (a b : ORSetU E R) : ORSetU E R :=
  ⟨fun d => optMax (a.owner d) (b.owner d),
   fun d => a.tombstones d || b.tombstones d,
   fun r => Nat.max (a.clocks r) (b.clocks r)⟩

theorem merge_comm {E R : Type} [StrictTotalOrder E] (a b : ORSetU E R) :
    merge a b = merge b a := by
  cases a; cases b
  simp only [merge, ORSetU.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext d; exact optMax_comm _ _
  · funext d; exact Bool.or_comm _ _
  · funext r; exact Nat.max_comm _ _

theorem merge_assoc {E R : Type} [StrictTotalOrder E] (a b c : ORSetU E R) :
    merge (merge a b) c = merge a (merge b c) := by
  cases a; cases b; cases c
  simp only [merge, ORSetU.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext d; exact optMax_assoc _ _ _
  · funext d; exact Bool.or_assoc _ _ _
  · funext r; exact Nat.max_assoc _ _ _

theorem merge_idem {E R : Type} [StrictTotalOrder E] (a : ORSetU E R) :
    merge a a = a := by
  cases a
  simp only [merge, ORSetU.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · funext d; exact optMax_idem _
  · funext d; exact Bool.or_self _
  · funext r; exact Nat.max_self _

instance {E R : Type} [StrictTotalOrder E] : JoinSemilattice (ORSetU E R) where
  merge := ORSetU.merge
  merge_comm := ORSetU.merge_comm
  merge_assoc := ORSetU.merge_assoc
  merge_idem := ORSetU.merge_idem

theorem empty_wire_inv (E R : Type) : WireInv (empty E R) := by
  constructor
  · intro _ _ h; cases h
  · intro _ h; cases h

theorem freshDot_unowned {E R : Type} {s : ORSetU E R} (h : WireInv s) (r : R) :
    s.owner (s.freshDot r) = none := by
  cases ho : s.owner (s.freshDot r) with
  | none => rfl
  | some e =>
    have hle := h.1 (s.freshDot r) e ho
    simp only [freshDot] at hle
    omega

theorem freshDot_not_tombstoned {E R : Type} {s : ORSetU E R} (h : WireInv s) (r : R) :
    s.tombstones (s.freshDot r) = false := by
  cases ht : s.tombstones (s.freshDot r) with
  | false => rfl
  | true =>
    exact False.elim ((h.2 (s.freshDot r) ht) (freshDot_unowned h r))

theorem add_wire_inv {E R : Type} [DecidableEq R] {s : ORSetU E R}
    (h : WireInv s) (r : R) (e : E) : WireInv (s.add r e) := by
  constructor
  · intro d e' hd
    simp only [add] at hd ⊢
    by_cases hfd : d = s.freshDot r
    · subst hfd; simp [freshDot]
    · simp only [hfd, ↓reduceIte] at hd
      have hle := h.1 d e' hd
      split
      · next heq => rw [heq] at hle; omega
      · exact hle
  · intro d ht
    simp only [add] at ht ⊢
    by_cases hfd : d = s.freshDot r
    · simp [hfd]
    · simp only [hfd, ↓reduceIte]
      exact h.2 d ht

theorem remove_wire_inv {E R : Type} [DecidableEq E] {s : ORSetU E R}
    (h : WireInv s) (e : E) : WireInv (s.remove e) := by
  constructor
  · exact h.1
  · intro d ht
    simp only [remove, Bool.or_eq_true, decide_eq_true_eq] at ht ⊢
    rcases ht with h1 | h2
    · exact h.2 d h1
    · rw [h2]; intro hc; cases hc

/-- Closure of `orset-decode` validity under `orset-merge`, even when colliding dots exist. -/
theorem merge_wire_inv {E R : Type} [StrictTotalOrder E] {a b : ORSetU E R}
    (ha : WireInv a) (hb : WireInv b) : WireInv (a.merge b) := by
  constructor
  · intro d e hd
    simp only [merge, optMax] at hd ⊢
    cases hoa : a.owner d with
    | none =>
      rw [hoa] at hd
      exact Nat.le_trans (hb.1 d e hd) (Nat.le_max_right _ _)
    | some ea =>
      cases hob : b.owner d with
      | none =>
        rw [hoa, hob] at hd
        simp only [Option.some.injEq] at hd
        subst hd
        exact Nat.le_trans (ha.1 d ea hoa) (Nat.le_max_left _ _)
      | some eb =>
        rw [hoa, hob] at hd
        by_cases hlt : StrictTotalOrder.lt ea eb
        · simp only [hlt, ↓reduceIte, Option.some.injEq] at hd
          subst hd
          exact Nat.le_trans (hb.1 d eb hob) (Nat.le_max_right _ _)
        · simp only [hlt, ↓reduceIte, Option.some.injEq] at hd
          subst hd
          exact Nat.le_trans (ha.1 d ea hoa) (Nat.le_max_left _ _)
  · intro d ht
    simp only [merge, Bool.or_eq_true] at ht ⊢
    rcases ht with h1 | h2
    · have hne := ha.2 d h1
      cases hoa : a.owner d with
      | none => exact False.elim (hne hoa)
      | some ea =>
        cases hob : b.owner d with
        | none => simp [optMax]
        | some eb => simp only [optMax]; split <;> simp
    · have hne := hb.2 d h2
      cases hob : b.owner d with
      | none => exact False.elim (hne hob)
      | some eb =>
        cases hoa : a.owner d with
        | none => simp [optMax]
        | some ea => simp only [optMax]; split <;> simp

theorem add_contains {E R : Type} [DecidableEq R] {s : ORSetU E R}
    (h : WireInv s) (r : R) (e : E) : (s.add r e).contains e :=
  ⟨s.freshDot r, by simp [add], by simp only [add]; exact freshDot_not_tombstoned h r⟩

theorem add_wins_over_concurrent_remove {E R : Type} [StrictTotalOrder E] [DecidableEq E] [DecidableEq R]
    {s : ORSetU E R} (h : WireInv s) (r : R) (e : E) :
    ((s.add r e).merge (s.remove e)).contains e ∧
    ((s.remove e).merge (s.add r e)).contains e := by
  have hu := freshDot_unowned h r
  have ht := freshDot_not_tombstoned h r
  have h1 : ((s.add r e).merge (s.remove e)).contains e :=
    ⟨s.freshDot r, by simp [merge, add, remove, hu, optMax],
     by simp [merge, add, remove, hu, ht]⟩
  exact ⟨h1, by rw [merge_comm]; exact h1⟩

/-- Non-vacuity witness: two valid ORSetU states sharing dot `(0, 1)` on distinct elements `0` and `1`
    merge commutatively while preserving `WireInv` (unique ownership + clock coverage). -/
theorem colliding_dot_merge_preserves_wire_inv :
    let a := (empty Nat Nat).add 0 0
    let b := (empty Nat Nat).add 0 1
    WireInv (a.merge b) ∧ a.merge b = b.merge a ∧ (a.merge b).owner ⟨0, 1⟩ = some 1 := by
  let a := (empty Nat Nat).add 0 0
  let b := (empty Nat Nat).add 0 1
  have ha : WireInv a := add_wire_inv (empty_wire_inv Nat Nat) 0 0
  have hb : WireInv b := add_wire_inv (empty_wire_inv Nat Nat) 0 1
  refine ⟨merge_wire_inv ha hb, merge_comm a b, ?_⟩
  simp [merge, add, empty, freshDot, optMax, StrictTotalOrder.lt]

end ORSetU

/-! ## 9. MV-Register (Multi-Value Register with Vector Clocks, mirrors `mvreg-*`) -/

/-- Vector clock over `n` replicas. -/
abbrev VClock (n : Nat) := Fin n → Nat

/-- Componentwise causal partial order on vector clocks (`vc-leq`). -/
def vcLeq {n : Nat} (a b : VClock n) : Prop :=
  ∀ i : Fin n, a i ≤ b i

/-- Strict causal dominance (`vc-lt`): `a ≤ b` and `¬ (b ≤ a)`. -/
def vcLt {n : Nat} (a b : VClock n) : Prop :=
  vcLeq a b ∧ ¬ vcLeq b a

theorem vcLeq_refl {n : Nat} (a : VClock n) : vcLeq a a :=
  fun _ => Nat.le_refl _

theorem vcLeq_trans {n : Nat} {a b c : VClock n} (hab : vcLeq a b) (hbc : vcLeq b c) :
    vcLeq a c :=
  fun i => Nat.le_trans (hab i) (hbc i)

theorem vcLeq_antisymm {n : Nat} {a b : VClock n} (hab : vcLeq a b) (hba : vcLeq b a) :
    a = b :=
  funext fun i => Nat.le_antisymm (hab i) (hba i)

theorem vcLt_irrefl {n : Nat} (a : VClock n) : ¬ vcLt a a :=
  fun h => h.2 (vcLeq_refl a)

theorem vcLt_trans {n : Nat} {a b c : VClock n} (hab : vcLt a b) (hbc : vcLt b c) :
    vcLt a c := by
  refine ⟨vcLeq_trans hab.1 hbc.1, fun hca => hab.2 (vcLeq_trans hbc.1 hca)⟩

theorem vcLt_asymm {n : Nat} {a b : VClock n} (hab : vcLt a b) : ¬ vcLt b a :=
  fun hba => vcLt_irrefl a (vcLt_trans hab hba)

theorem vcLt_of_leq_lt {n : Nat} {a b c : VClock n} (hab : vcLeq a b) (hbc : vcLt b c) :
    vcLt a c :=
  ⟨vcLeq_trans hab hbc.1, fun hca => hbc.2 (vcLeq_trans hca hab)⟩

theorem vcLt_of_lt_leq {n : Nat} {a b c : VClock n} (hab : vcLt a b) (hbc : vcLeq b c) :
    vcLt a c :=
  ⟨vcLeq_trans hab.1 hbc, fun hca => hab.2 (vcLeq_trans hbc hca)⟩

/-- Constructive finite maximality lemma: every element of a finite list of `(VClock, V)` pairs is
    dominated by (or equal to) a maximal element of that list. -/
theorem finite_max_above {n : Nat} {V : Type} :
    ∀ (xs : List (VClock n × V)) (c : VClock n) (v : V),
      (c, v) ∈ xs →
      ∃ m w, (m, w) ∈ xs ∧ vcLeq c m ∧ ∀ x u, (x, u) ∈ xs → ¬ vcLt m x
  | [], _, _, h => False.elim (by cases h)
  | (hc, hv) :: tl, c, v, hmem => by
    by_cases hdom : ∃ x u, (x, u) ∈ tl ∧ vcLt hc x
    · obtain ⟨x, u, hxtl, hlt⟩ := hdom
      obtain ⟨m0, w0, hm0tl, hxm0, hm0max⟩ := finite_max_above tl x u hxtl
      have hhcm0 : vcLt hc m0 := vcLt_of_lt_leq hlt hxm0
      rcases List.mem_cons.mp hmem with heq | htl
      · cases heq
        refine ⟨m0, w0, List.mem_cons_of_mem _ hm0tl, hhcm0.1, ?_⟩
        intro y uy hy
        rcases List.mem_cons.mp hy with hyhd | hytl
        · cases hyhd; exact vcLt_asymm hhcm0
        · exact hm0max y uy hytl
      · obtain ⟨m1, w1, hm1tl, hcm1, hm1max⟩ := finite_max_above tl c v htl
        refine ⟨m1, w1, List.mem_cons_of_mem _ hm1tl, hcm1, ?_⟩
        intro y uy hy
        rcases List.mem_cons.mp hy with hyhd | hytl
        · cases hyhd
          intro hm1hc
          exact hm1max m0 w0 hm0tl (vcLt_trans hm1hc hhcm0)
        · exact hm1max y uy hytl
    · have hhdmax : ∀ y uy, (y, uy) ∈ (hc, hv) :: tl → ¬ vcLt hc y := by
        intro y uy hy
        rcases List.mem_cons.mp hy with hyhd | hytl
        · cases hyhd; exact vcLt_irrefl hc
        · intro hlt; exact hdom ⟨y, uy, hytl, hlt⟩
      rcases List.mem_cons.mp hmem with heq | htl
      · cases heq
        exact ⟨hc, hv, List.mem_cons_self, vcLeq_refl hc, hhdmax⟩
      · obtain ⟨m1, w1, hm1tl, hcm1, hm1max⟩ := finite_max_above tl c v htl
        by_cases hm1hc : vcLt m1 hc
        · exact ⟨hc, hv, List.mem_cons_self, vcLeq_trans hcm1 hm1hc.1, hhdmax⟩
        · refine ⟨m1, w1, List.mem_cons_of_mem _ hm1tl, hcm1, ?_⟩
          intro y uy hy
          rcases List.mem_cons.mp hy with hyhd | hytl
          · cases hyhd; exact hm1hc
          · exact hm1max y uy hytl

/-- State-based MV-Register: a finite maximal antichain of `(VClock, value)` pairs. -/
structure MVReg (n : Nat) (V : Type) where
  mem : VClock n → V → Prop
  finite : ∃ xs : List (VClock n × V), ∀ c v, mem c v ↔ (c, v) ∈ xs
  antichain : ∀ c1 v1 c2 v2, mem c1 v1 → mem c2 v2 → ¬ vcLt c1 c2

namespace MVReg

theorem ext {n : Nat} {V : Type} {a b : MVReg n V}
    (h : ∀ c v, a.mem c v ↔ b.mem c v) : a = b := by
  cases a; cases b
  simp only [MVReg.mk.injEq]
  funext c v
  exact propext (h c v)

/-- Maximal undominated elements of a predicate `P`. -/
def maximal {n : Nat} {V : Type} (P : VClock n → V → Prop) (c : VClock n) (v : V) : Prop :=
  P c v ∧ ¬ ∃ c' v', P c' v' ∧ vcLt c c'

/-- Empty MV-Register (`mvreg-new`). -/
def empty (n : Nat) (V : Type) : MVReg n V where
  mem := fun _ _ => False
  finite := ⟨[], by simp⟩
  antichain := fun _ _ _ _ h => False.elim h

/-- Singleton MV-Register holding one `(vc, val)` entry. -/
def singleton {n : Nat} {V : Type} (vc : VClock n) (v : V) : MVReg n V where
  mem := fun c w => c = vc ∧ w = v
  finite := ⟨[(vc, v)], by intro c w; simp⟩
  antichain := by
    intro c1 v1 c2 v2 ⟨rfl, _⟩ ⟨rfl, _⟩
    exact vcLt_irrefl _

private theorem list_filter_mem {α : Type} (P : α → Prop) :
    ∀ xs : List α, ∃ ys : List α, ∀ x, x ∈ ys ↔ x ∈ xs ∧ P x
  | [] => ⟨[], by simp⟩
  | hd :: tl => by
    obtain ⟨ys, hys⟩ := list_filter_mem P tl
    by_cases h : P hd
    · refine ⟨hd :: ys, fun x => ?_⟩
      simp only [List.mem_cons, hys]
      constructor
      · rintro (rfl | ⟨h1, h2⟩)
        · exact ⟨Or.inl rfl, h⟩
        · exact ⟨Or.inr h1, h2⟩
      · rintro ⟨rfl | h1, h2⟩
        · exact Or.inl rfl
        · exact Or.inr ⟨h1, h2⟩
    · refine ⟨ys, fun x => ?_⟩
      simp only [List.mem_cons, hys]
      constructor
      · rintro ⟨h1, h2⟩; exact ⟨Or.inr h1, h2⟩
      · rintro ⟨rfl | h1, h2⟩
        · exact False.elim (h h2)
        · exact ⟨h1, h2⟩

/-- Semilattice join (`mvreg-merge`): maximal undominated entries of `a ∪ b`. -/
def merge {n : Nat} {V : Type} (a b : MVReg n V) : MVReg n V where
  mem := maximal (fun c v => a.mem c v ∨ b.mem c v)
  finite := by
    obtain ⟨xa, hxa⟩ := a.finite
    obtain ⟨xb, hxb⟩ := b.finite
    obtain ⟨ys, hys⟩ := list_filter_mem
      (fun p : VClock n × V => ¬ ∃ c' v', (a.mem c' v' ∨ b.mem c' v') ∧ vcLt p.1 c')
      (xa ++ xb)
    refine ⟨ys, fun c v => ?_⟩
    rw [hys, List.mem_append, ← hxa, ← hxb]
    rfl
  antichain := by
    intro c1 v1 c2 v2 ⟨_, hmax1⟩ ⟨hmem2, _⟩ hlt
    exact hmax1 ⟨c2, v2, hmem2, hlt⟩

theorem merge_comm {n : Nat} {V : Type} (a b : MVReg n V) : merge a b = merge b a := by
  apply ext
  intro c v
  simp only [merge, maximal, Or.comm]

theorem merge_idem {n : Nat} {V : Type} (a : MVReg n V) : merge a a = a := by
  apply ext
  intro c v
  simp only [merge, maximal, or_self]
  constructor
  · exact fun h => h.1
  · intro h
    refine ⟨h, ?_⟩
    rintro ⟨c', v', hc', hlt⟩
    exact a.antichain c v c' v' h hc' hlt

private theorem merge_mem_three {n : Nat} {V : Type} (a b d : MVReg n V) (c : VClock n) (v : V) :
    (merge (merge a b) d).mem c v ↔
      maximal (fun x u => a.mem x u ∨ b.mem x u ∨ d.mem x u) c v := by
  obtain ⟨xa, hxa⟩ := a.finite
  obtain ⟨xb, hxb⟩ := b.finite
  constructor
  · rintro ⟨hmem, hmax⟩
    refine ⟨?_, ?_⟩
    · rcases hmem with ⟨ha | hb, _⟩ | hd
      · exact Or.inl ha
      · exact Or.inr (Or.inl hb)
      · exact Or.inr (Or.inr hd)
    · rintro ⟨c', v', ha | hb | hd, hlt⟩
      · have hmem' : (c', v') ∈ xa ++ xb := List.mem_append.mpr (Or.inl ((hxa c' v').mp ha))
        obtain ⟨m, w, hm, hcm, hmaxab⟩ := finite_max_above (xa ++ xb) c' v' hmem'
        have hmab : (merge a b).mem m w := by
          refine ⟨?_, ?_⟩
          · rcases List.mem_append.mp hm with h1 | h2
            · exact Or.inl ((hxa m w).mpr h1)
            · exact Or.inr ((hxb m w).mpr h2)
          · rintro ⟨x, u, hx1 | hx2, hmx⟩
            · exact hmaxab x u (List.mem_append.mpr (Or.inl ((hxa x u).mp hx1))) hmx
            · exact hmaxab x u (List.mem_append.mpr (Or.inr ((hxb x u).mp hx2))) hmx
        exact hmax ⟨m, w, Or.inl hmab, vcLt_of_lt_leq hlt hcm⟩
      · have hmem' : (c', v') ∈ xa ++ xb := List.mem_append.mpr (Or.inr ((hxb c' v').mp hb))
        obtain ⟨m, w, hm, hcm, hmaxab⟩ := finite_max_above (xa ++ xb) c' v' hmem'
        have hmab : (merge a b).mem m w := by
          refine ⟨?_, ?_⟩
          · rcases List.mem_append.mp hm with h1 | h2
            · exact Or.inl ((hxa m w).mpr h1)
            · exact Or.inr ((hxb m w).mpr h2)
          · rintro ⟨x, u, hx1 | hx2, hmx⟩
            · exact hmaxab x u (List.mem_append.mpr (Or.inl ((hxa x u).mp hx1))) hmx
            · exact hmaxab x u (List.mem_append.mpr (Or.inr ((hxb x u).mp hx2))) hmx
        exact hmax ⟨m, w, Or.inl hmab, vcLt_of_lt_leq hlt hcm⟩
      · exact hmax ⟨c', v', Or.inr hd, hlt⟩
  · rintro ⟨hmem, hmax⟩
    refine ⟨?_, ?_⟩
    · rcases hmem with ha | hb | hd
      · refine Or.inl ⟨Or.inl ha, ?_⟩
        rintro ⟨c', v', h1 | h2, hlt⟩
        · exact hmax ⟨c', v', Or.inl h1, hlt⟩
        · exact hmax ⟨c', v', Or.inr (Or.inl h2), hlt⟩
      · refine Or.inl ⟨Or.inr hb, ?_⟩
        rintro ⟨c', v', h1 | h2, hlt⟩
        · exact hmax ⟨c', v', Or.inl h1, hlt⟩
        · exact hmax ⟨c', v', Or.inr (Or.inl h2), hlt⟩
      · exact Or.inr hd
    · rintro ⟨c', v', ⟨h1 | h2, _⟩ | hd, hlt⟩
      · exact hmax ⟨c', v', Or.inl h1, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl h2), hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr hd), hlt⟩

theorem merge_assoc {n : Nat} {V : Type} (a b c : MVReg n V) :
    merge (merge a b) c = merge a (merge b c) := by
  apply ext
  intro vc v
  rw [merge_mem_three, merge_comm a (merge b c), merge_mem_three]
  simp only [maximal]
  constructor
  · rintro ⟨h1 | h2 | h3, hmax⟩
    · refine ⟨Or.inr (Or.inr h1), ?_⟩
      rintro ⟨c', v', hb | hc | ha, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hb), hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr hc), hlt⟩
      · exact hmax ⟨c', v', Or.inl ha, hlt⟩
    · refine ⟨Or.inl h2, ?_⟩
      rintro ⟨c', v', hb | hc | ha, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hb), hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr hc), hlt⟩
      · exact hmax ⟨c', v', Or.inl ha, hlt⟩
    · refine ⟨Or.inr (Or.inl h3), ?_⟩
      rintro ⟨c', v', hb | hc | ha, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hb), hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr hc), hlt⟩
      · exact hmax ⟨c', v', Or.inl ha, hlt⟩
  · rintro ⟨h2 | h3 | h1, hmax⟩
    · refine ⟨Or.inr (Or.inl h2), ?_⟩
      rintro ⟨c', v', ha | hb | hc, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr ha), hlt⟩
      · exact hmax ⟨c', v', Or.inl hb, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hc), hlt⟩
    · refine ⟨Or.inr (Or.inr h3), ?_⟩
      rintro ⟨c', v', ha | hb | hc, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr ha), hlt⟩
      · exact hmax ⟨c', v', Or.inl hb, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hc), hlt⟩
    · refine ⟨Or.inl h1, ?_⟩
      rintro ⟨c', v', ha | hb | hc, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inr ha), hlt⟩
      · exact hmax ⟨c', v', Or.inl hb, hlt⟩
      · exact hmax ⟨c', v', Or.inr (Or.inl hc), hlt⟩

instance {n : Nat} {V : Type} : JoinSemilattice (MVReg n V) where
  merge := MVReg.merge
  merge_comm := MVReg.merge_comm
  merge_assoc := MVReg.merge_assoc
  merge_idem := MVReg.merge_idem

/-- Causal overwrite (`mvreg-set`): a new write whose clock strictly dominates every entry of `s`
    replaces all prior concurrent siblings upon merge. -/
theorem causal_overwrite {n : Nat} {V : Type} (s : MVReg n V) (vc : VClock n) (v : V)
    (hdom : ∀ c u, s.mem c u → vcLt c vc) :
    merge s (singleton vc v) = singleton vc v := by
  apply ext
  intro c w
  simp only [merge, maximal, singleton]
  constructor
  · rintro ⟨hs | ⟨rfl, rfl⟩, hmax⟩
    · exact False.elim (hmax ⟨vc, v, Or.inr ⟨rfl, rfl⟩, hdom c w hs⟩)
    · exact ⟨rfl, rfl⟩
  · rintro ⟨rfl, rfl⟩
    refine ⟨Or.inr ⟨rfl, rfl⟩, ?_⟩
    rintro ⟨c', v', hs | ⟨rfl, rfl⟩, hlt⟩
    · exact vcLt_asymm (hdom c' v' hs) hlt
    · exact vcLt_irrefl _ hlt

/-- Non-vacuity witness: two concurrent single-replica writes survive `MVReg.merge` as siblings. -/
theorem concurrent_siblings_preserved :
    let c0 : VClock 2 := fun i => if i.val = 0 then 1 else 0
    let c1 : VClock 2 := fun i => if i.val = 1 then 1 else 0
    let m := merge (singleton c0 (0 : Nat)) (singleton c1 1)
    m.mem c0 0 ∧ m.mem c1 1 := by
  let c0 : VClock 2 := fun i => if i.val = 0 then 1 else 0
  let c1 : VClock 2 := fun i => if i.val = 1 then 1 else 0
  have hn01 : ¬ vcLt c0 c1 := fun h => by
    have h0 := h.1 ⟨0, by decide⟩
    simp [c0, c1] at h0
  have hn10 : ¬ vcLt c1 c0 := fun h => by
    have h1 := h.1 ⟨1, by decide⟩
    simp [c0, c1] at h1
  constructor
  · refine ⟨Or.inl ⟨rfl, rfl⟩, ?_⟩
    rintro ⟨c', v', ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩, hlt⟩
    · exact vcLt_irrefl c0 hlt
    · exact hn01 hlt
  · refine ⟨Or.inr ⟨rfl, rfl⟩, ?_⟩
    rintro ⟨c', v', ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩, hlt⟩
    · exact hn10 hlt
    · exact vcLt_irrefl c1 hlt

end MVReg

/-- Full 5-variant `CrdtVal` model closing the iterated `OrdSum` across all 5 ACR CRDTs. -/
abbrev CrdtValModel (n : Nat) (E R V : Type) :=
  OrdSum (GCounter n)
    (OrdSum (PNCounter n)
      (OrdSum (LWWRegister R V)
        (OrdSum (ORSetU E R) (MVReg n V))))

/-- Every 5-variant `CrdtValModel` is a `JoinSemilattice`, yielding SEC across mixed gossip keys. -/
instance {n : Nat} {E R V : Type} [StrictTotalOrder E] [StrictTotalOrder R] [StrictTotalOrder V]
    [DecidableEq R] : JoinSemilattice (CrdtValModel n E R V) :=
  inferInstance

/-! ## 10. SWIM Membership Rumor Join-Semilattice (mirrors `lib/acr_swim.aln`) -/

/-- SWIM membership status with precedence `alive < suspect < dead` (`status-rank`). -/
inductive SwimStatus where
  | alive
  | suspect
  | dead
  deriving DecidableEq

namespace SwimStatus

def rank : SwimStatus → Nat
  | alive => 0
  | suspect => 1
  | dead => 2

theorem rank_inj {a b : SwimStatus} (h : rank a = rank b) : a = b := by
  cases a <;> cases b <;> simp [rank] at h <;> rfl

end SwimStatus

/-- Per-member SWIM gossip state `(status, incarnation)` merged by `apply-rumor`. -/
structure SwimMemberState where
  status : SwimStatus
  incarnation : Nat
  deriving DecidableEq

namespace SwimMemberState

/-- Lexicographic precedence order `(incarnation, statusRank)` matching `apply-rumor`. -/
def lt (a b : SwimMemberState) : Prop :=
  a.incarnation < b.incarnation ∨
  (a.incarnation = b.incarnation ∧ a.status.rank < b.status.rank)

instance : DecidableRel lt := fun a b => by
  unfold lt
  infer_instance

theorem lt_irrefl (a : SwimMemberState) : ¬ lt a a := by
  intro h
  rcases h with hi | ⟨_, hs⟩
  · exact Nat.lt_irrefl _ hi
  · exact Nat.lt_irrefl _ hs

theorem lt_trans (a b c : SwimMemberState) (hab : lt a b) (hbc : lt b c) : lt a c := by
  unfold lt
  rcases hab with hi1 | ⟨hi1, hs1⟩
  · rcases hbc with hi2 | ⟨hi2, _⟩
    · exact Or.inl (Nat.lt_trans hi1 hi2)
    · rw [← hi2]; exact Or.inl hi1
  · rcases hbc with hi2 | ⟨hi2, hs2⟩
    · rw [hi1]; exact Or.inl hi2
    · exact Or.inr ⟨hi1.trans hi2, Nat.lt_trans hs1 hs2⟩

theorem lt_trichotomy (a b : SwimMemberState) : lt a b ∨ a = b ∨ lt b a := by
  cases a with | mk sa ia =>
  cases b with | mk sb ib =>
  rcases Nat.lt_trichotomy ia ib with hi | rfl | hi
  · exact Or.inl (Or.inl hi)
  · rcases Nat.lt_trichotomy sa.rank sb.rank with hs | hs | hs
    · exact Or.inl (Or.inr ⟨rfl, hs⟩)
    · rw [SwimStatus.rank_inj hs]; exact Or.inr (Or.inl rfl)
    · exact Or.inr (Or.inr (Or.inr ⟨rfl, hs⟩))
  · exact Or.inr (Or.inr (Or.inl hi))

theorem lt_asymm {a b : SwimMemberState} (h : lt a b) : ¬ lt b a :=
  fun hba => lt_irrefl a (lt_trans a b a h hba)

/-- Rumor merge (`apply-rumor`): the strictly higher `(incarnation, statusRank)` wins. -/
def merge (a b : SwimMemberState) : SwimMemberState :=
  if lt a b then b else a

theorem merge_comm (a b : SwimMemberState) : merge a b = merge b a := by
  unfold merge
  rcases lt_trichotomy a b with hab | rfl | hba
  · simp [hab, lt_asymm hab]
  · simp [lt_irrefl a]
  · simp [hba, lt_asymm hba]

theorem merge_assoc (a b c : SwimMemberState) : merge (merge a b) c = merge a (merge b c) := by
  unfold merge
  by_cases hab : lt a b
  · by_cases hbc : lt b c
    · simp [hab, hbc, lt_trans a b c hab hbc]
    · simp [hab, hbc]
  · by_cases hbc : lt b c
    · simp [hab, hbc]
    · have hnac : ¬ lt a c := by
        intro hac
        rcases lt_trichotomy a b with h1 | rfl | h1
        · exact hab h1
        · exact hbc hac
        · rcases lt_trichotomy b c with h2 | rfl | h2
          · exact hbc h2
          · exact lt_irrefl a (lt_trans a b a hac h1)
          · exact lt_irrefl a (lt_trans a c a hac (lt_trans c b a h2 h1))
      simp [hab, hbc, hnac]

theorem merge_idem (a : SwimMemberState) : merge a a = a := by
  unfold merge
  simp [lt_irrefl a]

instance : JoinSemilattice SwimMemberState where
  merge := SwimMemberState.merge
  merge_comm := SwimMemberState.merge_comm
  merge_assoc := SwimMemberState.merge_assoc
  merge_idem := SwimMemberState.merge_idem

/-- Self-refutation (`refute-self`): bumping incarnation to `inc + 1` as `alive` strictly overrides
    any `suspect` or `dead` rumor at incarnation `inc`. -/
theorem refute_overrides (st : SwimStatus) (inc : Nat) :
    merge ⟨st, inc⟩ ⟨.alive, inc + 1⟩ = ⟨.alive, inc + 1⟩ ∧
    merge ⟨.alive, inc + 1⟩ ⟨st, inc⟩ = ⟨.alive, inc + 1⟩ := by
  have hlt : lt ⟨st, inc⟩ ⟨.alive, inc + 1⟩ := Or.inl (Nat.lt_succ_self inc)
  constructor
  · unfold merge; simp [hlt]
  · rw [merge_comm]; unfold merge; simp [hlt]

/-- Same-incarnation failure-detection precedence: `alive < suspect < dead`. -/
theorem same_inc_precedence (inc : Nat) :
    merge ⟨.alive, inc⟩ ⟨.suspect, inc⟩ = ⟨.suspect, inc⟩ ∧
    merge ⟨.suspect, inc⟩ ⟨.dead, inc⟩ = ⟨.dead, inc⟩ := by
  have h1 : lt ⟨.alive, inc⟩ ⟨.suspect, inc⟩ := Or.inr ⟨rfl, by simp [SwimStatus.rank]⟩
  have h2 : lt ⟨.suspect, inc⟩ ⟨.dead, inc⟩ := Or.inr ⟨rfl, by simp [SwimStatus.rank]⟩
  constructor <;> (unfold merge; simp [h1, h2])

end SwimMemberState

end Alien.Acr.CrdtSec
