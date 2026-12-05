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
    - LWW timestamps are modelled as `Int`; the implementation bounds them to
      [-(2^60 - 1), 2^60 - 1] on the wire.
    - The clock invariant `ORSetC.ClockInv` is established for implementation states by
      construction (`orset-new`, `orset-add`, `orset-remove`, `orset-merge`) and enforced for
      peer states by `orset-decode`, which rejects any dot that is non-canonical, shared by two
      elements, or above its replica clock, and any tombstone that is not an observed dot. The
      wire decoders themselves, the MV-Register, and the string encoding are not modelled here;
      they are covered by the regression tests in `tests/acr/t40_acr_crdt_swim.aln`.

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

end Alien.Acr.CrdtSec
