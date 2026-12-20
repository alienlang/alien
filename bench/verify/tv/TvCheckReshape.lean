/-!
  bench/verify/tv/TvCheckReshape.lean -- Clean-Room H2-B Same-IR Origin-Map + Stuttering-Rank
  CFG Reshaping Validator & Genuine Two-Way Operational Equivalence Proof (Lean 4.36.0, Init-only).

  Scope note: `TvCheckReshape` verifies the standalone CFG-reshaping IR model `RshMod`
  under exact 64-bit two's-complement AIR word semantics (`BitVec.ofInt 64`), proving:
    1. Genuine two-way per-function operational termination equivalence (`checkReshapeFn_sound`)
       with explicit linear step/fuel bounds, exact finite observable trace-prefix equivalence
       (`TracePrefixEquiv`), and two-way divergence preservation (`Diverges`).
    2. Explicit 64-bit AIR projection adequacy (`RshAirAdequacy`, `Air64Oracle`, `AirWordState`,
       `evalAirCallLoop`, `AirTailLoopEquiv`) via `checkReshapeMod_sound_air64`, lifting
       validated reshaping proofs to module-level mutual tailcall chains across functions.

  Key algorithmic & soundness guarantees (docs/ALIEN-TV-X86-VALIDATORS-DESIGN.md Section 3.2):
    - `Init`-only `O(log K)` binary radix trie `NatTrie` (purely structurally recursive, zero
      `WellFounded.fix`, 100% kernel-reducible by `rfl`) for block maps, witness tables,
      symbolic environments, path facts, visited sets, distinctness checks, and `SymDag` nodes.
    - Deterministic worst-case `O(log N)` collision-free Red-Black tree `SymKeyTree` keyed by
      exact total structural ordering `SymKey.cmp` (ZERO hashing, ZERO 16-bit hash collisions,
      formally proved `BST` + `RBInv` balance invariants, `lookup_insert_same`,
      `lookup_insert_other`, `dagIntern_sound`), plus Red-Black witness index `WitTree`.
    - Exact 64-bit two's-complement `BitVec 64` word semantics for all pure ops (`add`, `sub`,
      `mul`, `neg`, `bnot`, `and`, `or`, `xor`, `shl`, `shr`, `ashr`, `eq0`, `ne0`, `cmpEq`,
      `cmpNe`, signed & unsigned comparisons) and `wordTrue` branch truthiness.
    - Identical checked read-only module data environment (`srcMod.dataEnv == tgtMod.dataEnv`, RM20a).
    - Callable interface equality (`paramTypes`, `retTypes`, `attrs`, distinct params/blocks, RM18).
    - Non-empty entry block existence & closed CFG edge targets on BOTH source and target functions
      (closes empty-target-blocks and dangling-target-jmp vacuity exploits).
    - Canonical pure hash-consed `SymDag` (`nodes` + `keyIndex` `SymKeyTree`) vs ordered
      stateful result projection tokens `occProj(k, j)` (never hash-consed; kills RM15 & RM17).
    - Mandatory function-entry base case (`origin(entryT) = some entryS`, `inv(entryT) = []`,
      bijective parameter map `ren(entryT)`, killing RM10 & RM11).
    - Unified non-vacuous checked edge judgment (`SrcEdge.stay` vs `SrcEdge.step`, exact arity
      RM19, non-vacuous `some id = some id` equality RM16a/RM16b, `PathFact` entailment RM12).
    - Case 1 target-only stuttering (`0` source steps, pure ops only, strict `rank(t') < rank(t)`,
      killing RM1) vs Case 2 progress (`1 <= steps <= maxThread` acyclic source hops, exact
      ordered effect log prefix matching RM5a/RM5b, exact `OptValRel` trap payloads RM14,
      exact `tailcall` `retGuard` RM20b, truthiness-exact `br` polarity inversion RM4/RM9).
    - Proved `checkReshapeMod_sound` and `checkReshapeMod_sound_air64` using ONLY standard Lean
      axioms (`propext`, `Classical.choice`, `Quot.sound`).

  Clean-room architecture inspired by anthropics/rattle
  (https://github.com/anthropics/rattle, Anthropic PBC, Apache-2.0) and Rideau & Leroy (CC 2010).
-/

namespace Alien.Tv.Reshape

abbrev VarId   := Nat
abbrev BlockId := Nat
abbrev DagId   := Nat

/-! ## Standalone CFG-Reshaping IR Model (`RshMod`) -/

/-- Value representation type for callable interface & signature equality (RM18). -/
inductive RshType where
  | i64
  | boxed
  | flag
  deriving DecidableEq, Repr

/-- Read-only module static data entry (`imm-data L`, RM20a). -/
structure RshDataEntry where
  label : String
  bytes : List UInt8
  deriving DecidableEq, Repr

/-- Semantics-relevant function entry attributes (RM18). -/
structure RshFnAttrs where
  checkedEntry : Bool := true
  callingConv  : Nat  := 0
  deriving DecidableEq, Repr

/-- Semantics-relevant tailcall attributes including `ret-guard` (RM20b). -/
structure TailCallAttrs where
  retGuard : Bool := false
  deriving DecidableEq, Repr

/-- Exact trap kind enumeration (RM14). -/
inductive TrapKind where
  | divZero
  | i64Guard
  | bounds
  | userErr
  deriving DecidableEq, Repr

/-- Pure, referentially transparent, non-allocating, non-trapping 64-bit word operations. -/
inductive PureOp where
  | constI64 (c : Int)
  | immData  (lbl : String)
  | copy
  | add
  | sub
  | mul
  | neg
  | bnot
  | band
  | bor
  | bxor
  | shl
  | shr
  | ashr
  | eq0
  | ne0
  | cmpEq
  | cmpNe
  | cmpLt
  | cmpLe
  | cmpGt
  | cmpGe
  | cmpSlt
  | cmpSle
  | cmpSgt
  | cmpSge
  | cmpUlt
  | cmpUle
  | cmpUgt
  | cmpUge
  deriving DecidableEq, Repr

/-- Exact 64-bit two's-complement word projection (`Int -> BitVec 64`). -/
def i64Word (x : Int) : BitVec 64 := BitVec.ofInt 64 x

/-- Exact 64-bit word truthiness (`i64Word x != 0#64`), matching AIR branch semantics. -/
def wordTrue (x : Int) : Bool := i64Word x != 0#64

theorem wordTrue_i64Word_toInt (x : Int) : wordTrue (i64Word x).toInt = wordTrue x := by
  unfold wordTrue i64Word
  rw [BitVec.ofInt_toInt]

/-- Stateful, allocating, trapping, or I/O-producing operations (NEVER hash-consed). -/
inductive EffOp where
  | divS
  | printI64
  | allocCons
  | callMulti (callee : String) (retArity : Nat)
  deriving DecidableEq, Repr

/-- One IR instruction (pure or stateful). -/
inductive RshInst where
  | pureOp (op : PureOp) (dst : VarId) (args : List VarId)
  | effOp  (op : EffOp)  (dsts : List VarId) (args : List VarId)
  deriving DecidableEq, Repr

/-- Block terminator. -/
inductive RshTerm where
  | jmp      (tgt : BlockId) (args : List VarId)
  | br       (cond : VarId) (tBlk : BlockId) (tArgs : List VarId)
                            (fBlk : BlockId) (fArgs : List VarId)
  | ret      (vals : List VarId)
  | trap     (kind : TrapKind) (payload : Option VarId)
  | tailcall (attrs : TailCallAttrs) (callee : String) (args : List VarId)
  deriving DecidableEq, Repr

/-- One basic block with explicit block parameters. -/
structure RshBlock where
  bid    : BlockId
  params : List VarId
  insts  : List RshInst
  term   : RshTerm
  deriving DecidableEq, Repr

/-- One same-IR function with typed callable interface. -/
structure RshFn where
  name       : String
  params     : List VarId
  paramTypes : List RshType
  retTypes   : List RshType
  attrs      : RshFnAttrs := {}
  entryBlk   : BlockId
  blocks     : List RshBlock
  deriving DecidableEq, Repr

/-- One module pairing static read-only data environment and functions. -/
structure RshMod where
  dataEnv : List RshDataEntry := []
  fns     : List RshFn
  deriving DecidableEq, Repr

/-- Path invariant fact asserted at a target block entry (`var != 0` or `var == 0`). -/
structure PathFact where
  varId     : VarId
  factTruth : Bool
  deriving DecidableEq, Repr

/-- Untrusted CFG-reshaping witness for one function. -/
structure FnReshapeWitness where
  maxThread : Nat := 4
  origin    : List (BlockId × BlockId)
  rank      : List (BlockId × Nat)
  ren       : List (BlockId × List (VarId × VarId))
  inv       : List (BlockId × List PathFact) := []
  deriving DecidableEq, Repr

/-- Module-level witness table keyed by function name. -/
abbrev ModReshapeWitness := List (String × FnReshapeWitness)

/-! ## `Init`-Only `O(log K)` Binary Radix Trie (`NatTrie`) & Structural Map Laws -/

/-- Binary radix trie keyed by `Nat` (purely structurally recursive, zero `WellFounded.fix`,
    100% kernel-reducible by `rfl`, `O(log K)` lookup and insert). -/
inductive NatTrie (α : Type) where
  | empty  : NatTrie α
  | leaf   : α → NatTrie α
  | branch : Option α → NatTrie α → NatTrie α → NatTrie α
  deriving DecidableEq, Repr

def NatTrie.lookupFuel {α : Type} : Nat → NatTrie α → Nat → Option α
  | _, .empty, _ => none
  | _, .leaf v, k => if k == 0 then some v else none
  | 0, .branch v? _ _, _ => v?
  | fuel + 1, .branch v? l r, k =>
    if k == 0 then v?
    else if k % 2 == 0 then NatTrie.lookupFuel fuel l (k / 2)
    else NatTrie.lookupFuel fuel r (k / 2)

/-- `O(log k)` trie lookup: recursion halves `k` at every step and terminates in `O(log k)` steps. -/
def NatTrie.lookup {α : Type} (t : NatTrie α) (k : Nat) : Option α :=
  NatTrie.lookupFuel k t k

def NatTrie.insertFuel {α : Type} : Nat → NatTrie α → Nat → α → NatTrie α
  | 0, .empty, _, v => .leaf v
  | 0, .leaf _, _, v => .leaf v
  | 0, .branch _ l r, _, v => .branch (some v) l r
  | fuel + 1, t, k, v =>
    if k == 0 then
      match t with
      | .empty => .leaf v
      | .leaf _ => .leaf v
      | .branch _ l r => .branch (some v) l r
    else if k % 2 == 0 then
      match t with
      | .empty => .branch none (NatTrie.insertFuel fuel .empty (k / 2) v) .empty
      | .leaf v0 => .branch (some v0) (NatTrie.insertFuel fuel .empty (k / 2) v) .empty
      | .branch v0? l r => .branch v0? (NatTrie.insertFuel fuel l (k / 2) v) r
    else
      match t with
      | .empty => .branch none .empty (NatTrie.insertFuel fuel .empty (k / 2) v)
      | .leaf v0 => .branch (some v0) .empty (NatTrie.insertFuel fuel .empty (k / 2) v)
      | .branch v0? l r => .branch v0? l (NatTrie.insertFuel fuel r (k / 2) v)

/-- `O(log k)` trie insert (purely structurally recursive, kernel-reducible by `rfl`). -/
def NatTrie.insert {α : Type} (t : NatTrie α) (k : Nat) (v : α) : NatTrie α :=
  NatTrie.insertFuel k t k v

/-- Build a `NatTrie` from a pair list in `O(M log K)` time (earlier pairs win on duplicate keys). -/
def NatTrie.ofPairs {α : Type} : List (Nat × α) → NatTrie α
  | [] => .empty
  | (k, v) :: rest => NatTrie.insert (NatTrie.ofPairs rest) k v

theorem NatTrie.lookupFuel_empty {α : Type} (f k : Nat) :
    NatTrie.lookupFuel f (.empty : NatTrie α) k = none := by
  cases f <;> rfl

theorem NatTrie.lookup_empty {α : Type} (k : Nat) :
    NatTrie.lookup (.empty : NatTrie α) k = none :=
  NatTrie.lookupFuel_empty k k

theorem NatTrie.lookupFuel_eq_of_le {α : Type} :
    ∀ (f1 f2 : Nat) (t : NatTrie α) (k : Nat),
      k ≤ f1 → k ≤ f2 →
      NatTrie.lookupFuel f1 t k = NatTrie.lookupFuel f2 t k := by
  intro f1
  induction f1 with
  | zero =>
    intro f2 t k h1 _
    have hk : k = 0 := by omega
    subst hk
    cases t with
    | empty => simp [NatTrie.lookupFuel_empty]
    | leaf v => cases f2 <;> simp [NatTrie.lookupFuel]
    | branch v? l r => cases f2 <;> simp [NatTrie.lookupFuel]
  | succ f1' ih =>
    intro f2 t k h1 h2
    cases f2 with
    | zero =>
      have hk : k = 0 := by omega
      subst hk
      cases t <;> simp [NatTrie.lookupFuel]
    | succ f2' =>
      cases t with
      | empty => rfl
      | leaf v => rfl
      | branch v? l r =>
        simp only [NatTrie.lookupFuel]
        by_cases hk0 : k = 0
        · simp [hk0]
        · have hkb : (k == 0) = false := beq_false_of_ne hk0
          simp only [hkb, Bool.false_eq_true, ↓reduceIte]
          have hd1 : k / 2 ≤ f1' := by omega
          have hd2 : k / 2 ≤ f2' := by omega
          split
          · exact ih f2' l (k / 2) hd1 hd2
          · exact ih f2' r (k / 2) hd1 hd2

theorem NatTrie.lookupFuel_insertFuel_same {α : Type} :
    ∀ (f1 f2 : Nat) (t : NatTrie α) (k : Nat) (v : α),
      k ≤ f1 → k ≤ f2 →
      NatTrie.lookupFuel f1 (NatTrie.insertFuel f2 t k v) k = some v := by
  intro f1
  induction f1 with
  | zero =>
    intro f2 t k v h1 _
    have hk : k = 0 := by omega
    subst hk
    cases f2 <;> cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel]
  | succ f1' ih =>
    intro f2 t k v h1 h2
    cases f2 with
    | zero =>
      have hk : k = 0 := by omega
      subst hk
      cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel]
    | succ f2' =>
      by_cases hk0 : k = 0
      · subst hk0; cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel]
      · have hkb : (k == 0) = false := beq_false_of_ne hk0
        have hd1 : k / 2 ≤ f1' := by omega
        have hd2 : k / 2 ≤ f2' := by omega
        by_cases heven : (k % 2 == 0) = true
        · cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hkb, heven, ih f2' _ (k / 2) v hd1 hd2]
        · have hodd : (k % 2 == 0) = false := Bool.eq_false_iff.mpr heven
          cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hkb, hodd, ih f2' _ (k / 2) v hd1 hd2]

theorem NatTrie.lookupFuel_insertFuel_other {α : Type} :
    ∀ (f1 f2 : Nat) (t : NatTrie α) (k1 k2 : Nat) (v : α),
      k1 ≠ k2 → k1 ≤ f1 → k2 ≤ f2 →
      NatTrie.lookupFuel f1 (NatTrie.insertFuel f2 t k2 v) k1 = NatTrie.lookupFuel f1 t k1 := by
  intro f1
  induction f1 with
  | zero =>
    intro f2 t k1 k2 v hne h1 h2
    have hk1 : k1 = 0 := by omega
    subst hk1
    have hk2ne : k2 ≠ 0 := Ne.symm hne
    cases f2 with
    | zero => omega
    | succ f2' =>
      have hk2b : (k2 == 0) = false := beq_false_of_ne hk2ne
      by_cases heven : (k2 % 2 == 0) = true
      · cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, heven]
      · have hodd : (k2 % 2 == 0) = false := Bool.eq_false_iff.mpr heven
        cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, hodd]
  | succ f1' ih =>
    intro f2 t k1 k2 v hne h1 h2
    cases f2 with
    | zero =>
      have hk2 : k2 = 0 := by omega
      subst hk2
      have hk1b : (k1 == 0) = false := beq_false_of_ne hne
      cases t with
      | empty => simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk1b]
      | leaf v0 => simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk1b]
      | branch v0? l r => simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk1b]
    | succ f2' =>
      by_cases hk2_0 : k2 = 0
      · subst hk2_0
        have hk1b : (k1 == 0) = false := beq_false_of_ne hne
        cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk1b]
      · have hk2b : (k2 == 0) = false := beq_false_of_ne hk2_0
        by_cases hk1_0 : k1 = 0
        · subst hk1_0
          by_cases heven2 : (k2 % 2 == 0) = true
          · cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, heven2]
          · have hodd2 : (k2 % 2 == 0) = false := Bool.eq_false_iff.mpr heven2
            cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, hodd2]
        · have hk1b : (k1 == 0) = false := beq_false_of_ne hk1_0
          have hd1 : k1 / 2 ≤ f1' := by omega
          have hd2 : k2 / 2 ≤ f2' := by omega
          by_cases heven2 : (k2 % 2 == 0) = true
          · by_cases heven1 : (k1 % 2 == 0) = true
            · have hdivne : k1 / 2 ≠ k2 / 2 := by
                have h1m : k1 % 2 = 0 := eq_of_beq heven1
                have h2m : k2 % 2 = 0 := eq_of_beq heven2
                omega
              cases t with
              | empty =>
                simp only [NatTrie.insertFuel, hk2b, heven2, NatTrie.lookupFuel, hk1b, heven1,
                           Bool.false_eq_true, ↓reduceIte]
                rw [ih f2' .empty (k1 / 2) (k2 / 2) v hdivne hd1 hd2, NatTrie.lookupFuel_empty]
              | leaf v0 =>
                simp only [NatTrie.insertFuel, hk2b, heven2, NatTrie.lookupFuel, hk1b, heven1,
                           Bool.false_eq_true, ↓reduceIte]
                rw [ih f2' .empty (k1 / 2) (k2 / 2) v hdivne hd1 hd2, NatTrie.lookupFuel_empty]
              | branch v0? l r =>
                simp only [NatTrie.insertFuel, hk2b, heven2, NatTrie.lookupFuel, hk1b, heven1,
                           Bool.false_eq_true, ↓reduceIte]
                exact ih f2' l (k1 / 2) (k2 / 2) v hdivne hd1 hd2
            · have hodd1 : (k1 % 2 == 0) = false := Bool.eq_false_iff.mpr heven1
              cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, heven2, hk1b, hodd1,
                                NatTrie.lookupFuel_empty]
          · have hodd2 : (k2 % 2 == 0) = false := Bool.eq_false_iff.mpr heven2
            by_cases heven1 : (k1 % 2 == 0) = true
            · cases t <;> simp [NatTrie.insertFuel, NatTrie.lookupFuel, hk2b, hodd2, hk1b, heven1,
                                NatTrie.lookupFuel_empty]
            · have hodd1 : (k1 % 2 == 0) = false := Bool.eq_false_iff.mpr heven1
              have hdivne : k1 / 2 ≠ k2 / 2 := by
                have h1m : k1 % 2 ≠ 0 := fun h => by simp [h] at hodd1
                have h2m : k2 % 2 ≠ 0 := fun h => by simp [h] at hodd2
                omega
              cases t with
              | empty =>
                simp only [NatTrie.insertFuel, hk2b, hodd2, NatTrie.lookupFuel, hk1b, hodd1,
                           Bool.false_eq_true, ↓reduceIte]
                rw [ih f2' .empty (k1 / 2) (k2 / 2) v hdivne hd1 hd2, NatTrie.lookupFuel_empty]
              | leaf v0 =>
                simp only [NatTrie.insertFuel, hk2b, hodd2, NatTrie.lookupFuel, hk1b, hodd1,
                           Bool.false_eq_true, ↓reduceIte]
                rw [ih f2' .empty (k1 / 2) (k2 / 2) v hdivne hd1 hd2, NatTrie.lookupFuel_empty]
              | branch v0? l r =>
                simp only [NatTrie.insertFuel, hk2b, hodd2, NatTrie.lookupFuel, hk1b, hodd1,
                           Bool.false_eq_true, ↓reduceIte]
                exact ih f2' r (k1 / 2) (k2 / 2) v hdivne hd1 hd2

theorem NatTrie.lookup_insert_same {α : Type} (t : NatTrie α) (k : Nat) (v : α) :
    NatTrie.lookup (NatTrie.insert t k v) k = some v :=
  NatTrie.lookupFuel_insertFuel_same k k t k v (Nat.le_refl _) (Nat.le_refl _)

theorem NatTrie.lookup_insert_other {α : Type} (t : NatTrie α) (k1 k2 : Nat) (v : α) (hne : k1 ≠ k2) :
    NatTrie.lookup (NatTrie.insert t k2 v) k1 = NatTrie.lookup t k1 :=
  NatTrie.lookupFuel_insertFuel_other k1 k2 t k1 k2 v hne (Nat.le_refl _) (Nat.le_refl _)

/-! ## `O(N log N)` Distinctness, Block Maps & Max-Rank Helpers -/

def natListDistinctAux : List Nat → NatTrie Bool → Bool
  | [], _ => true
  | x :: xs, seen =>
    match NatTrie.lookup seen x with
    | some _ => false
    | none => natListDistinctAux xs (NatTrie.insert seen x true)

/-- `O(N log N)` duplicate-freedom check over `Nat` lists using `NatTrie Bool`. -/
def natListDistinct (xs : List Nat) : Bool :=
  natListDistinctAux xs .empty

/-- Structural no-duplicates predicate on `List Nat`. -/
def NoDup : List Nat → Prop
  | [] => True
  | x :: xs => (∀ y ∈ xs, y ≠ x) ∧ NoDup xs

theorem natListDistinctAux_sound :
    ∀ (xs : List Nat) (seen : NatTrie Bool),
      natListDistinctAux xs seen = true →
      (∀ y ∈ xs, NatTrie.lookup seen y = none) ∧ NoDup xs := by
  intro xs
  induction xs with
  | nil => intro _ _; exact ⟨(fun _ hm => nomatch hm), trivial⟩
  | cons x rest ih =>
    intro seen h
    simp only [natListDistinctAux] at h
    cases hx : NatTrie.lookup seen x with
    | some _ => simp [hx] at h
    | none =>
      simp only [hx] at h
      rcases ih (NatTrie.insert seen x true) h with ⟨hSeenRest, hNoDupRest⟩
      have hNe : ∀ y ∈ rest, y ≠ x := by
        intro y hy heq
        subst heq
        have hLook := hSeenRest y hy
        rw [NatTrie.lookup_insert_same] at hLook
        cases hLook
      refine ⟨?_, hNe, hNoDupRest⟩
      intro y hy
      cases hy with
      | head => exact hx
      | tail _ hin =>
        have hLook := hSeenRest y hin
        rw [NatTrie.lookup_insert_other seen y x true (hNe y hin)] at hLook
        exact hLook

theorem natListDistinct_sound (xs : List Nat) (h : natListDistinct xs = true) : NoDup xs :=
  (natListDistinctAux_sound xs .empty h).2

/-- Reference operational block lookup over `fn.blocks`. -/
def findBlock (blks : List RshBlock) (bid : BlockId) : Option RshBlock :=
  match blks with
  | [] => none
  | b :: rest => if b.bid == bid then some b else findBlock rest bid

/-- `O(B log B)` compiled block map (`NatTrie RshBlock`) for `O(log B)` validator lookups. -/
def buildBlockMap : List RshBlock → NatTrie RshBlock
  | [] => .empty
  | b :: rest => NatTrie.insert (buildBlockMap rest) b.bid b

theorem lookup_buildBlockMap (blks : List RshBlock) (bid : BlockId) :
    NatTrie.lookup (buildBlockMap blks) bid = findBlock blks bid := by
  induction blks with
  | nil => exact NatTrie.lookup_empty bid
  | cons b rest ih =>
    simp only [buildBlockMap, findBlock]
    by_cases h : b.bid = bid
    · subst h; simp [NatTrie.lookup_insert_same]
    · have hne : (b.bid == bid) = false := beq_false_of_ne h
      simp [hne, NatTrie.lookup_insert_other _ _ _ _ (Ne.symm h), ih]

theorem findBlock_bid (blks : List RshBlock) (bid : BlockId) (b : RshBlock)
    (h : findBlock blks bid = some b) : b.bid = bid := by
  induction blks with
  | nil => simp [findBlock] at h
  | cons b0 rest ih =>
    simp only [findBlock] at h
    cases hc : (b0.bid == bid) with
    | true => simp only [hc, ↓reduceIte, Option.some.injEq] at h; subst h; exact eq_of_beq hc
    | false => simp only [hc, Bool.false_eq_true, ↓reduceIte] at h; exact ih h

theorem findBlock_mem (blks : List RshBlock) (bid : BlockId) (b : RshBlock)
    (h : findBlock blks bid = some b) : b ∈ blks := by
  induction blks with
  | nil => simp [findBlock] at h
  | cons b0 rest ih =>
    simp [findBlock] at h
    by_cases hb : b0.bid = bid
    · simp [hb] at h; subst h; exact List.mem_cons_self ..
    · simp [hb] at h; exact List.mem_cons_of_mem _ (ih h)

/-- Upper bound on all witness stuttering ranks in `wit.rank`. -/
def maxRankOf : List (BlockId × Nat) → Nat
  | [] => 0
  | (_, r) :: rest => max r (maxRankOf rest)

def rankOf (rankMap : NatTrie Nat) (bid : BlockId) : Nat :=
  match NatTrie.lookup rankMap bid with
  | some r => r
  | none => 0

theorem rankOf_le_maxRankOf (rs : List (BlockId × Nat)) (bid : BlockId) :
    rankOf (NatTrie.ofPairs rs) bid ≤ maxRankOf rs := by
  induction rs with
  | nil => simp [rankOf, NatTrie.ofPairs, NatTrie.lookup_empty, maxRankOf]
  | cons kr rest ih =>
    rcases kr with ⟨k, r⟩
    simp only [rankOf, NatTrie.ofPairs, maxRankOf]
    by_cases h : bid = k
    · subst h; rw [NatTrie.lookup_insert_same]; exact Nat.le_max_left _ _
    · rw [NatTrie.lookup_insert_other _ _ _ _ h]
      exact Nat.le_trans ih (Nat.le_max_right _ _)

/-! ## Deterministic Worst-Case `O(log N)` Collision-Free Red-Black `SymKeyTree` & `SymDag` -/

inductive SymKey where
  | seed    (vTgt : VarId)
  | pureKey (op : PureOp) (argIds : List DagId)
  | occProj (stepIdx : Nat) (laneIdx : Nat)
  deriving DecidableEq, Repr

/-- Exact total structural comparator on `Nat`. -/
def cmpNat (a b : Nat) : Ordering :=
  if a < b then .lt else if a == b then .eq else .gt

theorem cmpNat_eq_iff (a b : Nat) : cmpNat a b = .eq ↔ a = b := by
  unfold cmpNat
  by_cases h1 : a < b
  · simp [h1]; omega
  · by_cases h2 : a = b
    · subst h2; simp
    · have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb, h2]

theorem cmpNat_lt_iff (a b : Nat) : cmpNat a b = .lt ↔ a < b := by
  unfold cmpNat
  by_cases h1 : a < b
  · simp [h1]
  · by_cases h2 : a = b
    · subst h2; simp
    · have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb]

theorem cmpNat_gt_iff_lt (a b : Nat) : cmpNat a b = .gt ↔ cmpNat b a = .lt := by
  unfold cmpNat
  by_cases h1 : a < b
  · have h2 : ¬(b < a) := by omega
    have hne : b ≠ a := by omega
    have hb : (b == a) = false := beq_false_of_ne hne
    simp [h1, h2, hb]
  · by_cases h2 : a = b
    · subst h2; simp
    · have h3 : b < a := by omega
      have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb, h3]

theorem cmpNat_trans {a b c : Nat} (h1 : cmpNat a b = .lt) (h2 : cmpNat b c = .lt) :
    cmpNat a c = .lt := by
  rw [cmpNat_lt_iff] at h1 h2 ⊢; omega

/-- Exact total structural comparator on `Int`. -/
def cmpInt (a b : Int) : Ordering :=
  if a < b then .lt else if a == b then .eq else .gt

theorem cmpInt_eq_iff (a b : Int) : cmpInt a b = .eq ↔ a = b := by
  unfold cmpInt
  by_cases h1 : a < b
  · simp [h1]; omega
  · by_cases h2 : a = b
    · subst h2; simp
    · have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb, h2]

theorem cmpInt_lt_iff (a b : Int) : cmpInt a b = .lt ↔ a < b := by
  unfold cmpInt
  by_cases h1 : a < b
  · simp [h1]
  · by_cases h2 : a = b
    · subst h2; simp
    · have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb]

theorem cmpInt_gt_iff_lt (a b : Int) : cmpInt a b = .gt ↔ cmpInt b a = .lt := by
  unfold cmpInt
  by_cases h1 : a < b
  · have h2 : ¬(b < a) := by omega
    have hne : b ≠ a := by omega
    have hb : (b == a) = false := beq_false_of_ne hne
    simp [h1, h2, hb]
  · by_cases h2 : a = b
    · subst h2; simp
    · have h3 : b < a := by omega
      have hb : (a == b) = false := beq_false_of_ne h2
      simp [h1, hb, h3]

theorem cmpInt_trans {a b c : Int} (h1 : cmpInt a b = .lt) (h2 : cmpInt b c = .lt) :
    cmpInt a c = .lt := by
  rw [cmpInt_lt_iff] at h1 h2 ⊢; omega

/-- Exact total lexicographic comparator on `List`. -/
def cmpList {α : Type} (c : α → α → Ordering) : List α → List α → Ordering
  | [], [] => .eq
  | [], _ :: _ => .lt
  | _ :: _, [] => .gt
  | x :: xs, y :: ys =>
    match c x y with
    | .eq => cmpList c xs ys
    | ord => ord

theorem cmpList_eq_iff {α : Type} (c : α → α → Ordering)
    (hEq : ∀ a b, c a b = .eq ↔ a = b) :
    ∀ (xs ys : List α), cmpList c xs ys = .eq ↔ xs = ys := by
  intro xs
  induction xs with
  | nil =>
    intro ys; cases ys <;> simp [cmpList]
  | cons x rest ih =>
    intro ys
    cases ys with
    | nil => simp [cmpList]
    | cons y rest2 =>
      simp only [cmpList]
      cases hc : c x y with
      | lt =>
        constructor
        · intro h; cases h
        · intro h; injection h with hxy _; rw [hxy, (hEq y y).mpr rfl] at hc; cases hc
      | gt =>
        constructor
        · intro h; cases h
        · intro h; injection h with hxy _; rw [hxy, (hEq y y).mpr rfl] at hc; cases hc
      | eq =>
        have hxy : x = y := (hEq x y).mp hc
        subst hxy
        rw [ih rest2]
        constructor
        · intro h; subst h; rfl
        · intro h; injection h

theorem cmpList_gt_iff_lt {α : Type} (c : α → α → Ordering)
    (hEq : ∀ a b, c a b = .eq ↔ a = b)
    (hGt : ∀ a b, c a b = .gt ↔ c b a = .lt) :
    ∀ (xs ys : List α), cmpList c xs ys = .gt ↔ cmpList c ys xs = .lt := by
  intro xs
  induction xs with
  | nil => intro ys; cases ys <;> simp [cmpList]
  | cons x rest ih =>
    intro ys
    cases ys with
    | nil => simp [cmpList]
    | cons y rest2 =>
      simp only [cmpList]
      cases h1 : c x y with
      | lt =>
        have h2 : c y x = .gt := (hGt y x).mpr h1
        simp [h2]
      | eq =>
        have hxy : x = y := (hEq x y).mp h1
        subst hxy
        have h2 : c x x = .eq := (hEq x x).mpr rfl
        simp [h2, ih rest2]
      | gt =>
        have h2 : c y x = .lt := (hGt x y).mp h1
        simp [h2]

theorem cmpList_trans {α : Type} (c : α → α → Ordering)
    (hEq : ∀ a b, c a b = .eq ↔ a = b)
    (hTr : ∀ a b d, c a b = .lt → c b d = .lt → c a d = .lt) :
    ∀ (xs ys zs : List α), cmpList c xs ys = .lt → cmpList c ys zs = .lt → cmpList c xs zs = .lt := by
  intro xs
  induction xs with
  | nil =>
    intro ys zs h1 h2
    cases ys with
    | nil => simp [cmpList] at h1
    | cons _ _ =>
      cases zs with
      | nil => simp [cmpList] at h2
      | cons _ _ => rfl
  | cons x rx ih =>
    intro ys zs h1 h2
    cases ys with
    | nil => simp [cmpList] at h1
    | cons y ry =>
      cases zs with
      | nil => simp [cmpList] at h2
      | cons z rz =>
        simp only [cmpList] at h1 h2 ⊢
        cases hxy : c x y <;> simp [hxy] at h1
        · cases hyz : c y z <;> simp [hyz] at h2
          · rw [hTr x y z hxy hyz]
          · have hy : y = z := (hEq y z).mp hyz; subst hy; rw [hxy]
        · have hx : x = y := (hEq x y).mp hxy; subst hx
          cases hyz : c x z <;> simp [hyz] at h2 ⊢
          · exact ih ry rz h1 h2

/-- Exact total structural comparator on `Char`. -/
def cmpChar (a b : Char) : Ordering := cmpNat a.toNat b.toNat

theorem cmpChar_eq_iff (a b : Char) : cmpChar a b = .eq ↔ a = b := by
  unfold cmpChar
  rw [cmpNat_eq_iff]
  constructor
  · intro h; exact Char.ext (UInt32.toNat_inj.mp h)
  · intro h; subst h; rfl

/-- Exact total lexicographic comparator on `String`. -/
def cmpString (a b : String) : Ordering :=
  cmpList cmpChar a.toList b.toList

theorem cmpString_eq_iff (a b : String) : cmpString a b = .eq ↔ a = b := by
  unfold cmpString
  rw [cmpList_eq_iff cmpChar cmpChar_eq_iff]
  exact String.toList_inj

theorem cmpString_gt_iff_lt (a b : String) : cmpString a b = .gt ↔ cmpString b a = .lt :=
  cmpList_gt_iff_lt cmpChar cmpChar_eq_iff
    (fun c1 c2 => cmpNat_gt_iff_lt c1.toNat c2.toNat)
    a.toList b.toList

theorem cmpString_trans {a b c : String} (h1 : cmpString a b = .lt) (h2 : cmpString b c = .lt) :
    cmpString a c = .lt :=
  cmpList_trans cmpChar cmpChar_eq_iff (fun _ _ _ => cmpNat_trans)
    a.toList b.toList c.toList h1 h2

/-- Dense constructor tag for `PureOp` total structural ordering. -/
def PureOp.tag : PureOp → Nat
  | .constI64 _ => 0
  | .immData _  => 1
  | .copy       => 2
  | .add        => 3
  | .sub        => 4
  | .mul        => 5
  | .neg        => 6
  | .bnot       => 7
  | .band       => 8
  | .bor        => 9
  | .bxor       => 10
  | .shl        => 11
  | .shr        => 12
  | .ashr       => 13
  | .eq0        => 14
  | .ne0        => 15
  | .cmpEq      => 16
  | .cmpNe      => 17
  | .cmpLt      => 18
  | .cmpLe      => 19
  | .cmpGt      => 20
  | .cmpGe      => 21
  | .cmpSlt     => 22
  | .cmpSle     => 23
  | .cmpSgt     => 24
  | .cmpSge     => 25
  | .cmpUlt     => 26
  | .cmpUle     => 27
  | .cmpUgt     => 28
  | .cmpUge     => 29

/-- Exact total structural comparator on `PureOp`. -/
def PureOp.cmp : PureOp → PureOp → Ordering
  | .constI64 c1, .constI64 c2 => cmpInt c1 c2
  | .immData l1,  .immData l2  => cmpString l1 l2
  | op1,          op2          => cmpNat (PureOp.tag op1) (PureOp.tag op2)

theorem PureOp.cmp_eq_iff (a b : PureOp) : PureOp.cmp a b = .eq ↔ a = b := by
  cases a <;> cases b <;> simp [PureOp.cmp, PureOp.tag, cmpNat, cmpInt_eq_iff, cmpString_eq_iff]

theorem PureOp.cmp_gt_iff_lt (a b : PureOp) : PureOp.cmp a b = .gt ↔ PureOp.cmp b a = .lt := by
  cases a <;> cases b <;> simp [PureOp.cmp, PureOp.tag, cmpNat, cmpInt_gt_iff_lt, cmpString_gt_iff_lt]

theorem PureOp.cmp_trans {a b c : PureOp} (h1 : PureOp.cmp a b = .lt) (h2 : PureOp.cmp b c = .lt) :
    PureOp.cmp a c = .lt := by
  have hTagLe : ∀ x y : PureOp, PureOp.cmp x y = .lt → PureOp.tag x ≤ PureOp.tag y := by
    intro x y h
    cases x <;> cases y <;> simp [PureOp.cmp, PureOp.tag, cmpNat] at h ⊢
  have hTagStrict : ∀ x y : PureOp, PureOp.tag x < PureOp.tag y → PureOp.cmp x y = .lt := by
    intro x y h
    cases x <;> cases y <;> simp [PureOp.cmp, PureOp.tag, cmpNat] at h ⊢
  have hle1 := hTagLe a b h1
  have hle2 := hTagLe b c h2
  by_cases hlt : PureOp.tag a < PureOp.tag c
  · exact hTagStrict a c hlt
  · have hEqAB : PureOp.tag a = PureOp.tag b := by omega
    have hEqBC : PureOp.tag b = PureOp.tag c := by omega
    cases a with
    | constI64 x =>
      cases b <;> simp [PureOp.tag] at hEqAB
      cases c <;> simp [PureOp.tag] at hEqBC
      exact cmpInt_trans h1 h2
    | immData x =>
      cases b <;> simp [PureOp.tag] at hEqAB
      cases c <;> simp [PureOp.tag] at hEqBC
      exact cmpString_trans h1 h2
    | _ =>
      cases b <;> simp [PureOp.cmp, PureOp.tag, cmpNat] at hEqAB h1

/-- Exact total structural comparator on `SymKey` (ZERO hashing, ZERO collisions). -/
def SymKey.cmp : SymKey → SymKey → Ordering
  | .seed v1, .seed v2 => cmpNat v1 v2
  | .seed _, .pureKey _ _ => .lt
  | .seed _, .occProj _ _ => .lt
  | .pureKey _ _, .seed _ => .gt
  | .pureKey op1 args1, .pureKey op2 args2 =>
    match PureOp.cmp op1 op2 with
    | .eq => cmpList cmpNat args1 args2
    | ord => ord
  | .pureKey _ _, .occProj _ _ => .lt
  | .occProj _ _, .seed _ => .gt
  | .occProj _ _, .pureKey _ _ => .gt
  | .occProj s1 l1, .occProj s2 l2 =>
    match cmpNat s1 s2 with
    | .eq => cmpNat l1 l2
    | ord => ord

theorem SymKey.cmp_eq_iff (a b : SymKey) : SymKey.cmp a b = .eq ↔ a = b := by
  cases a with
  | seed v1 =>
    cases b <;> simp [SymKey.cmp, cmpNat_eq_iff]
  | pureKey op1 args1 =>
    cases b with
    | seed _ => simp [SymKey.cmp]
    | occProj _ _ => simp [SymKey.cmp]
    | pureKey op2 args2 =>
      simp only [SymKey.cmp]
      cases hOp : PureOp.cmp op1 op2 with
      | lt =>
        constructor
        · intro h; cases h
        · intro h; injection h with ho _; rw [ho, (PureOp.cmp_eq_iff op2 op2).mpr rfl] at hOp; cases hOp
      | gt =>
        constructor
        · intro h; cases h
        · intro h; injection h with ho _; rw [ho, (PureOp.cmp_eq_iff op2 op2).mpr rfl] at hOp; cases hOp
      | eq =>
        have ho : op1 = op2 := (PureOp.cmp_eq_iff op1 op2).mp hOp
        subst ho
        rw [cmpList_eq_iff cmpNat cmpNat_eq_iff]
        constructor
        · intro h; subst h; rfl
        · intro h; injection h
  | occProj s1 l1 =>
    cases b with
    | seed _ => simp [SymKey.cmp]
    | pureKey _ _ => simp [SymKey.cmp]
    | occProj s2 l2 =>
      simp only [SymKey.cmp]
      cases hS : cmpNat s1 s2 with
      | lt =>
        constructor
        · intro h; cases h
        · intro h; injection h with hs _; rw [hs, (cmpNat_eq_iff s2 s2).mpr rfl] at hS; cases hS
      | gt =>
        constructor
        · intro h; cases h
        · intro h; injection h with hs _; rw [hs, (cmpNat_eq_iff s2 s2).mpr rfl] at hS; cases hS
      | eq =>
        have hs : s1 = s2 := (cmpNat_eq_iff s1 s2).mp hS
        subst hs
        rw [cmpNat_eq_iff]
        constructor
        · intro h; subst h; rfl
        · intro h; injection h

theorem SymKey.cmp_gt_iff_lt (a b : SymKey) : SymKey.cmp a b = .gt ↔ SymKey.cmp b a = .lt := by
  cases a with
  | seed v1 =>
    cases b with
    | seed v2 => exact cmpNat_gt_iff_lt v1 v2
    | pureKey _ _ => simp [SymKey.cmp]
    | occProj _ _ => simp [SymKey.cmp]
  | pureKey op1 args1 =>
    cases b with
    | seed _ => simp [SymKey.cmp]
    | occProj _ _ => simp [SymKey.cmp]
    | pureKey op2 args2 =>
      simp only [SymKey.cmp]
      cases h1 : PureOp.cmp op1 op2 with
      | lt =>
        have h2 : PureOp.cmp op2 op1 = .gt := (PureOp.cmp_gt_iff_lt op2 op1).mpr h1
        simp [h2]
      | eq =>
        have ho : op1 = op2 := (PureOp.cmp_eq_iff op1 op2).mp h1
        subst ho
        have h2 : PureOp.cmp op1 op1 = .eq := (PureOp.cmp_eq_iff op1 op1).mpr rfl
        simp [h2, cmpList_gt_iff_lt cmpNat cmpNat_eq_iff cmpNat_gt_iff_lt]
      | gt =>
        have h2 : PureOp.cmp op2 op1 = .lt := (PureOp.cmp_gt_iff_lt op1 op2).mp h1
        simp [h2]
  | occProj s1 l1 =>
    cases b with
    | seed _ => simp [SymKey.cmp]
    | pureKey _ _ => simp [SymKey.cmp]
    | occProj s2 l2 =>
      simp only [SymKey.cmp]
      cases h1 : cmpNat s1 s2 with
      | lt =>
        have h2 : cmpNat s2 s1 = .gt := (cmpNat_gt_iff_lt s2 s1).mpr h1
        simp [h2]
      | eq =>
        have hs : s1 = s2 := (cmpNat_eq_iff s1 s2).mp h1
        subst hs
        have h2 : cmpNat s1 s1 = .eq := (cmpNat_eq_iff s1 s1).mpr rfl
        simp [h2, cmpNat_gt_iff_lt]
      | gt =>
        have h2 : cmpNat s2 s1 = .lt := (cmpNat_gt_iff_lt s1 s2).mp h1
        simp [h2]

theorem SymKey.cmp_trans {a b c : SymKey} (h1 : SymKey.cmp a b = .lt) (h2 : SymKey.cmp b c = .lt) :
    SymKey.cmp a c = .lt := by
  cases a with
  | seed v1 =>
    cases b with
    | seed v2 =>
      cases c with
      | seed v3 => exact cmpNat_trans h1 h2
      | pureKey _ _ => rfl
      | occProj _ _ => rfl
    | pureKey _ _ =>
      cases c with
      | seed _ => simp [SymKey.cmp] at h2
      | pureKey _ _ => rfl
      | occProj _ _ => rfl
    | occProj _ _ =>
      cases c with
      | seed _ => simp [SymKey.cmp] at h2
      | pureKey _ _ => simp [SymKey.cmp] at h2
      | occProj _ _ => rfl
  | pureKey op1 args1 =>
    cases b with
    | seed _ => simp [SymKey.cmp] at h1
    | occProj _ _ =>
      cases c with
      | seed _ => simp [SymKey.cmp] at h2
      | pureKey _ _ => simp [SymKey.cmp] at h2
      | occProj _ _ => rfl
    | pureKey op2 args2 =>
      cases c with
      | seed _ => simp [SymKey.cmp] at h2
      | occProj _ _ => rfl
      | pureKey op3 args3 =>
        simp only [SymKey.cmp] at h1 h2 ⊢
        cases hOp1 : PureOp.cmp op1 op2 <;> simp [hOp1] at h1
        · cases hOp2 : PureOp.cmp op2 op3 <;> simp [hOp2] at h2
          · rw [PureOp.cmp_trans hOp1 hOp2]
          · have ho : op2 = op3 := (PureOp.cmp_eq_iff op2 op3).mp hOp2; subst ho; rw [hOp1]
        · have ho : op1 = op2 := (PureOp.cmp_eq_iff op1 op2).mp hOp1; subst ho
          cases hOp2 : PureOp.cmp op1 op3 <;> simp [hOp2] at h2 ⊢
          · exact cmpList_trans cmpNat cmpNat_eq_iff (fun _ _ _ => cmpNat_trans) args1 args2 args3 h1 h2
  | occProj s1 l1 =>
    cases b with
    | seed _ => simp [SymKey.cmp] at h1
    | pureKey _ _ => simp [SymKey.cmp] at h1
    | occProj s2 l2 =>
      cases c with
      | seed _ => simp [SymKey.cmp] at h2
      | pureKey _ _ => simp [SymKey.cmp] at h2
      | occProj s3 l3 =>
        simp only [SymKey.cmp] at h1 h2 ⊢
        cases hS1 : cmpNat s1 s2 <;> simp [hS1] at h1
        · cases hS2 : cmpNat s2 s3 <;> simp [hS2] at h2
          · rw [cmpNat_trans hS1 hS2]
          · have hs : s2 = s3 := (cmpNat_eq_iff s2 s3).mp hS2; subst hs; rw [hS1]
        · have hs : s1 = s2 := (cmpNat_eq_iff s1 s2).mp hS1; subst hs
          cases hS2 : cmpNat s1 s3 <;> simp [hS2] at h2 ⊢
          · exact cmpNat_trans h1 h2

/-- Red-Black tree node color. -/
inductive RbColor where
  | red
  | black
  deriving DecidableEq, Repr

/-- Pure `Init`-only deterministic worst-case `O(log N)` balanced Red-Black tree mapping
    `SymKey -> DagId` using exact total structural ordering `SymKey.cmp` (ZERO hashing,
    ZERO collisions, purely structurally recursive, 100% kernel-reducible by `rfl`). -/
inductive SymKeyTree where
  | empty : SymKeyTree
  | node  (color : RbColor) (left : SymKeyTree) (key : SymKey) (dagId : DagId) (right : SymKeyTree) : SymKeyTree
  deriving DecidableEq, Repr

/-- `O(log N)` worst-case lookup in `SymKeyTree`. -/
def SymKeyTree.lookup : SymKeyTree → SymKey → Option DagId
  | .empty, _ => none
  | .node _ l k0 d0 r, k =>
    match SymKey.cmp k k0 with
    | .lt => SymKeyTree.lookup l k
    | .eq => some d0
    | .gt => SymKeyTree.lookup r k

/-- Okasaki Red-Black balance restoration (4 standard rotations, strictly `O(1)`). -/
def SymKeyTree.balance : RbColor → SymKeyTree → SymKey → DagId → SymKeyTree → SymKeyTree
  | .black, .node .red (.node .red a kx dx b) ky dy c, kz, dz, d =>
    .node .red (.node .black a kx dx b) ky dy (.node .black c kz dz d)
  | .black, .node .red a kx dx (.node .red b ky dy c), kz, dz, d =>
    .node .red (.node .black a kx dx b) ky dy (.node .black c kz dz d)
  | .black, a, kx, dx, .node .red (.node .red b ky dy c) kz dz d =>
    .node .red (.node .black a kx dx b) ky dy (.node .black c kz dz d)
  | .black, a, kx, dx, .node .red b ky dy (.node .red c kz dz d) =>
    .node .red (.node .black a kx dx b) ky dy (.node .black c kz dz d)
  | c, l, k, d, r => .node c l k d r

def SymKeyTree.ins (k : SymKey) (d : DagId) : SymKeyTree → SymKeyTree
  | .empty => .node .red .empty k d .empty
  | .node c l k0 d0 r =>
    match SymKey.cmp k k0 with
    | .lt => SymKeyTree.balance c (SymKeyTree.ins k d l) k0 d0 r
    | .eq => .node c l k d r
    | .gt => SymKeyTree.balance c l k0 d0 (SymKeyTree.ins k d r)

def SymKeyTree.makeBlack : SymKeyTree → SymKeyTree
  | .empty => .empty
  | .node _ l k d r => .node .black l k d r

/-- `O(log N)` worst-case balanced insert in `SymKeyTree`. -/
def SymKeyTree.insert (t : SymKeyTree) (k : SymKey) (d : DagId) : SymKeyTree :=
  SymKeyTree.makeBlack (SymKeyTree.ins k d t)

/-- Structural predicate over every `(key, dagId)` stored in a `SymKeyTree`. -/
def SymKeyTree.All (P : SymKey → DagId → Prop) : SymKeyTree → Prop
  | .empty => True
  | .node _ l k d r => P k d ∧ SymKeyTree.All P l ∧ SymKeyTree.All P r

/-- Strict binary search tree ordering invariant on `SymKeyTree`. -/
def SymKeyTree.BST : SymKeyTree → Prop
  | .empty => True
  | .node _ l k _ r =>
    SymKeyTree.BST l ∧ SymKeyTree.BST r ∧
    SymKeyTree.All (fun x _ => SymKey.cmp x k = .lt) l ∧
    SymKeyTree.All (fun x _ => SymKey.cmp k x = .lt) r

theorem SymKeyTree.all_imp {P Q : SymKey → DagId → Prop}
    (hImp : ∀ k d, P k d → Q k d) :
    ∀ t, SymKeyTree.All P t → SymKeyTree.All Q t := by
  intro t
  induction t with
  | empty => intro _; trivial
  | node _ l k d r ihl ihr =>
    intro h
    exact ⟨hImp k d h.1, ihl h.2.1, ihr h.2.2⟩

theorem SymKeyTree.lookup_empty (k : SymKey) :
    SymKeyTree.lookup .empty k = none := rfl

theorem SymKeyTree.bst_empty : SymKeyTree.BST .empty := trivial

theorem SymKeyTree.all_balance {P : SymKey → DagId → Prop}
    (c : RbColor) (l : SymKeyTree) (k : SymKey) (d : DagId) (r : SymKeyTree)
    (hL : SymKeyTree.All P l) (hK : P k d) (hR : SymKeyTree.All P r) :
    SymKeyTree.All P (SymKeyTree.balance c l k d r) := by
  unfold SymKeyTree.balance
  split <;> simp_all [SymKeyTree.All]

theorem SymKeyTree.bst_balance (c : RbColor) (l : SymKeyTree) (k : SymKey) (d : DagId) (r : SymKeyTree)
    (hBstL : SymKeyTree.BST l) (hBstR : SymKeyTree.BST r)
    (hL : SymKeyTree.All (fun x _ => SymKey.cmp x k = .lt) l)
    (hR : SymKeyTree.All (fun x _ => SymKey.cmp k x = .lt) r) :
    SymKeyTree.BST (SymKeyTree.balance c l k d r) := by
  unfold SymKeyTree.balance
  split
  · rcases hBstL with ⟨⟨hBstA, hBstB, hLtA, hGtB⟩, hBstC, hLtAB, hGtC⟩
    rcases hL with ⟨hKyKz, ⟨hKxKz, _, _⟩, hCLtKz⟩
    have hKxKy : SymKey.cmp _ _ = .lt := hLtAB.1
    refine ⟨⟨hBstA, hBstB, hLtA, hGtB⟩, ⟨hBstC, hBstR, hCLtKz, hR⟩,
            ⟨hKxKy, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hx hKxKy) _ hLtA, hLtAB.2.2⟩,
            ⟨hKyKz, hGtC, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hKyKz hx) _ hR⟩⟩
  · rcases hBstL with ⟨hBstA, ⟨hBstB, hBstC, hLtB, hGtC⟩, hLtA, hGtBC⟩
    rcases hL with ⟨hKxKz, _, ⟨hKyKz, _, hCLtKz⟩⟩
    have hKxKy : SymKey.cmp _ _ = .lt := hGtBC.1
    refine ⟨⟨hBstA, hBstB, hLtA, hGtBC.2.1⟩, ⟨hBstC, hBstR, hCLtKz, hR⟩,
            ⟨hKxKy, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hx hKxKy) _ hLtA, hLtB⟩,
            ⟨hKyKz, hGtC, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hKyKz hx) _ hR⟩⟩
  · rcases hBstR with ⟨⟨hBstB, hBstC, hLtB, hGtC⟩, hBstD, hLtBC, hGtD⟩
    rcases hR with ⟨hKxKz, ⟨hKxKy, hKxB, _⟩, _⟩
    have hKyKz : SymKey.cmp _ _ = .lt := hLtBC.1
    refine ⟨⟨hBstL, hBstB, hL, hKxB⟩, ⟨hBstC, hBstD, hLtBC.2.2, hGtD⟩,
            ⟨hKxKy, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hx hKxKy) _ hL, hLtB⟩,
            ⟨hKyKz, hGtC, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hKyKz hx) _ hGtD⟩⟩
  · rcases hBstR with ⟨hBstB, ⟨hBstC, hBstD, hLtC, hGtD⟩, hLtB, hGtCD⟩
    rcases hR with ⟨hKxKy, hKxB, ⟨hKxKz, _, _⟩⟩
    have hKyKz : SymKey.cmp _ _ = .lt := hGtCD.1
    refine ⟨⟨hBstL, hBstB, hL, hKxB⟩, ⟨hBstC, hBstD, hLtC, hGtD⟩,
            ⟨hKxKy, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hx hKxKy) _ hL, hLtB⟩,
            ⟨hKyKz, hGtCD.2.1, SymKeyTree.all_imp (fun _ _ hx => SymKey.cmp_trans hKyKz hx) _ hGtD⟩⟩
  · exact ⟨hBstL, hBstR, hL, hR⟩

theorem SymKeyTree.lookup_balance (c : RbColor) (l : SymKeyTree) (k0 : SymKey) (d0 : DagId)
    (r : SymKeyTree) (k : SymKey)
    (hBstL : SymKeyTree.BST l) (hBstR : SymKeyTree.BST r)
    (hL : SymKeyTree.All (fun x _ => SymKey.cmp x k0 = .lt) l)
    (hR : SymKeyTree.All (fun x _ => SymKey.cmp k0 x = .lt) r) :
    SymKeyTree.lookup (SymKeyTree.balance c l k0 d0 r) k =
    SymKeyTree.lookup (.node c l k0 d0 r) k := by
  have hRotLL : ∀ a kx dx b ky dy c' kz dz d',
      SymKey.cmp kx ky = .lt → SymKey.cmp ky kz = .lt →
      SymKeyTree.lookup (.node .red (.node .black a kx dx b) ky dy (.node .black c' kz dz d')) k =
      SymKeyTree.lookup (.node .black (.node .red (.node .red a kx dx b) ky dy c') kz dz d') k := by
    intro a kx dx b ky dy c' kz dz d' _ h2
    simp only [SymKeyTree.lookup]
    cases hKy : SymKey.cmp k ky with
    | lt =>
      have hKz : SymKey.cmp k kz = .lt := SymKey.cmp_trans hKy h2
      simp [hKz]
    | eq =>
      have hk : k = ky := (SymKey.cmp_eq_iff k ky).mp hKy
      subst hk; simp [h2]
    | gt =>
      cases SymKey.cmp k kz <;> rfl
  have hRotLR : ∀ a kx dx b ky dy c' kz dz d',
      SymKey.cmp kx ky = .lt → SymKey.cmp ky kz = .lt →
      SymKeyTree.lookup (.node .red (.node .black a kx dx b) ky dy (.node .black c' kz dz d')) k =
      SymKeyTree.lookup (.node .black (.node .red a kx dx (.node .red b ky dy c')) kz dz d') k := by
    intro a kx dx b ky dy c' kz dz d' h1 h2
    simp only [SymKeyTree.lookup]
    cases hKy : SymKey.cmp k ky with
    | lt =>
      have hKz : SymKey.cmp k kz = .lt := SymKey.cmp_trans hKy h2
      simp [hKz]
    | eq =>
      have hk : k = ky := (SymKey.cmp_eq_iff k ky).mp hKy
      subst hk
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr h1
      simp [h2, hKKx]
    | gt =>
      have hKyK : SymKey.cmp ky k = .lt := (SymKey.cmp_gt_iff_lt k ky).mp hKy
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr (SymKey.cmp_trans h1 hKyK)
      cases SymKey.cmp k kz <;> simp [hKKx]
  have hRotRL : ∀ a kx dx b ky dy c' kz dz d',
      SymKey.cmp kx ky = .lt → SymKey.cmp ky kz = .lt →
      SymKeyTree.lookup (.node .red (.node .black a kx dx b) ky dy (.node .black c' kz dz d')) k =
      SymKeyTree.lookup (.node .black a kx dx (.node .red (.node .red b ky dy c') kz dz d')) k := by
    intro a kx dx b ky dy c' kz dz d' h1 h2
    simp only [SymKeyTree.lookup]
    cases hKy : SymKey.cmp k ky with
    | lt =>
      have hKz : SymKey.cmp k kz = .lt := SymKey.cmp_trans hKy h2
      cases SymKey.cmp k kx <;> simp [hKz]
    | eq =>
      have hk : k = ky := (SymKey.cmp_eq_iff k ky).mp hKy
      subst hk
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr h1
      simp [hKKx, h2]
    | gt =>
      have hKyK : SymKey.cmp ky k = .lt := (SymKey.cmp_gt_iff_lt k ky).mp hKy
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr (SymKey.cmp_trans h1 hKyK)
      cases SymKey.cmp k kz <;> simp [hKKx]
  have hRotRR : ∀ a kx dx b ky dy c' kz dz d',
      SymKey.cmp kx ky = .lt → SymKey.cmp ky kz = .lt →
      SymKeyTree.lookup (.node .red (.node .black a kx dx b) ky dy (.node .black c' kz dz d')) k =
      SymKeyTree.lookup (.node .black a kx dx (.node .red b ky dy (.node .red c' kz dz d'))) k := by
    intro a kx dx b ky dy c' kz dz d' h1 _
    simp only [SymKeyTree.lookup]
    cases hKy : SymKey.cmp k ky with
    | lt =>
      cases SymKey.cmp k kx <;> rfl
    | eq =>
      have hk : k = ky := (SymKey.cmp_eq_iff k ky).mp hKy
      subst hk
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr h1
      simp [hKKx]
    | gt =>
      have hKyK : SymKey.cmp ky k = .lt := (SymKey.cmp_gt_iff_lt k ky).mp hKy
      have hKKx : SymKey.cmp k kx = .gt := (SymKey.cmp_gt_iff_lt k kx).mpr (SymKey.cmp_trans h1 hKyK)
      cases SymKey.cmp k kz <;> simp [hKKx]
  unfold SymKeyTree.balance
  split
  · exact hRotLL _ _ _ _ _ _ _ _ _ _ hBstL.2.2.1.1 hL.1
  · exact hRotLR _ _ _ _ _ _ _ _ _ _ hBstL.2.2.2.1 hL.2.2.1
  · exact hRotRL _ _ _ _ _ _ _ _ _ _ hR.2.1.1 hBstR.2.2.1.1
  · exact hRotRR _ _ _ _ _ _ _ _ _ _ hR.1 hBstR.2.2.2.1
  · rfl

theorem SymKeyTree.all_ins {P : SymKey → DagId → Prop} (k : SymKey) (d : DagId) (hK : P k d) :
    ∀ t, SymKeyTree.All P t → SymKeyTree.All P (SymKeyTree.ins k d t) := by
  intro t
  induction t with
  | empty => intro _; exact ⟨hK, trivial, trivial⟩
  | node c l k0 d0 r ihl ihr =>
    intro h
    simp only [SymKeyTree.ins]
    cases SymKey.cmp k k0 with
    | lt => exact SymKeyTree.all_balance c _ k0 d0 r (ihl h.2.1) h.1 h.2.2
    | eq => exact ⟨hK, h.2.1, h.2.2⟩
    | gt => exact SymKeyTree.all_balance c l k0 d0 _ h.2.1 h.1 (ihr h.2.2)

theorem SymKeyTree.bst_ins (k : SymKey) (d : DagId) :
    ∀ t, SymKeyTree.BST t → SymKeyTree.BST (SymKeyTree.ins k d t) := by
  intro t
  induction t with
  | empty => intro _; exact ⟨trivial, trivial, trivial, trivial⟩
  | node c l k0 d0 r ihl ihr =>
    intro h
    rcases h with ⟨hBstL, hBstR, hLtL, hGtR⟩
    simp only [SymKeyTree.ins]
    cases hc : SymKey.cmp k k0 with
    | lt =>
      exact SymKeyTree.bst_balance c _ k0 d0 r (ihl hBstL) hBstR
        (SymKeyTree.all_ins k d hc l hLtL) hGtR
    | eq =>
      have hk : k = k0 := (SymKey.cmp_eq_iff k k0).mp hc
      subst hk
      exact ⟨hBstL, hBstR, hLtL, hGtR⟩
    | gt =>
      have hK0K : SymKey.cmp k0 k = .lt := (SymKey.cmp_gt_iff_lt k k0).mp hc
      exact SymKeyTree.bst_balance c l k0 d0 _ hBstL (ihr hBstR)
        hLtL (SymKeyTree.all_ins k d hK0K r hGtR)

theorem SymKeyTree.lookup_ins_same (k : SymKey) (d : DagId) :
    ∀ t, SymKeyTree.BST t → SymKeyTree.lookup (SymKeyTree.ins k d t) k = some d := by
  intro t
  induction t with
  | empty =>
    intro _
    simp [SymKeyTree.ins, SymKeyTree.lookup, (SymKey.cmp_eq_iff k k).mpr rfl]
  | node c l k0 d0 r ihl ihr =>
    intro h
    rcases h with ⟨hBstL, hBstR, hLtL, hGtR⟩
    simp only [SymKeyTree.ins]
    cases hc : SymKey.cmp k k0 with
    | lt =>
      rw [SymKeyTree.lookup_balance c _ k0 d0 r k (SymKeyTree.bst_ins k d l hBstL) hBstR
          (SymKeyTree.all_ins k d hc l hLtL) hGtR]
      simp [SymKeyTree.lookup, hc, ihl hBstL]
    | eq =>
      simp [SymKeyTree.lookup, (SymKey.cmp_eq_iff k k).mpr rfl]
    | gt =>
      have hK0K : SymKey.cmp k0 k = .lt := (SymKey.cmp_gt_iff_lt k k0).mp hc
      rw [SymKeyTree.lookup_balance c l k0 d0 _ k hBstL (SymKeyTree.bst_ins k d r hBstR)
          hLtL (SymKeyTree.all_ins k d hK0K r hGtR)]
      simp [SymKeyTree.lookup, hc, ihr hBstR]

theorem SymKeyTree.lookup_ins_other (k1 k2 : SymKey) (d : DagId) (hne : k1 ≠ k2) :
    ∀ t, SymKeyTree.BST t → SymKeyTree.lookup (SymKeyTree.ins k2 d t) k1 = SymKeyTree.lookup t k1 := by
  intro t
  induction t with
  | empty =>
    intro _
    simp only [SymKeyTree.ins, SymKeyTree.lookup]
    cases hc : SymKey.cmp k1 k2 with
    | lt => rfl
    | gt => rfl
    | eq => exact absurd ((SymKey.cmp_eq_iff k1 k2).mp hc) hne
  | node c l k0 d0 r ihl ihr =>
    intro h
    rcases h with ⟨hBstL, hBstR, hLtL, hGtR⟩
    simp only [SymKeyTree.ins]
    cases hc : SymKey.cmp k2 k0 with
    | lt =>
      rw [SymKeyTree.lookup_balance c _ k0 d0 r k1 (SymKeyTree.bst_ins k2 d l hBstL) hBstR
          (SymKeyTree.all_ins k2 d hc l hLtL) hGtR]
      simp only [SymKeyTree.lookup]
      cases SymKey.cmp k1 k0 with
      | lt => exact ihl hBstL
      | eq => rfl
      | gt => rfl
    | eq =>
      have hk : k2 = k0 := (SymKey.cmp_eq_iff k2 k0).mp hc
      subst hk
      simp only [SymKeyTree.lookup]
      cases hc1 : SymKey.cmp k1 k2 with
      | lt => rfl
      | gt => rfl
      | eq => exact absurd ((SymKey.cmp_eq_iff k1 k2).mp hc1) hne
    | gt =>
      have hK0K2 : SymKey.cmp k0 k2 = .lt := (SymKey.cmp_gt_iff_lt k2 k0).mp hc
      rw [SymKeyTree.lookup_balance c l k0 d0 _ k1 hBstL (SymKeyTree.bst_ins k2 d r hBstR)
          hLtL (SymKeyTree.all_ins k2 d hK0K2 r hGtR)]
      simp only [SymKeyTree.lookup]
      cases SymKey.cmp k1 k0 with
      | lt => rfl
      | eq => rfl
      | gt => exact ihr hBstR

theorem SymKeyTree.bst_insert (t : SymKeyTree) (k : SymKey) (d : DagId) (hBst : SymKeyTree.BST t) :
    SymKeyTree.BST (SymKeyTree.insert t k d) := by
  unfold SymKeyTree.insert SymKeyTree.makeBlack
  have hIns := SymKeyTree.bst_ins k d t hBst
  cases h : SymKeyTree.ins k d t <;> rw [h] at hIns <;> exact hIns

theorem SymKeyTree.lookup_insert_same (t : SymKeyTree) (k : SymKey) (d : DagId)
    (hBst : SymKeyTree.BST t) :
    SymKeyTree.lookup (SymKeyTree.insert t k d) k = some d := by
  unfold SymKeyTree.insert SymKeyTree.makeBlack
  have hIns := SymKeyTree.lookup_ins_same k d t hBst
  cases h : SymKeyTree.ins k d t <;> simp_all [SymKeyTree.lookup]

theorem SymKeyTree.lookup_insert_other (t : SymKeyTree) (k1 k2 : SymKey) (d : DagId)
    (hBst : SymKeyTree.BST t) (hne : k1 ≠ k2) :
    SymKeyTree.lookup (SymKeyTree.insert t k2 d) k1 = SymKeyTree.lookup t k1 := by
  unfold SymKeyTree.insert SymKeyTree.makeBlack
  have hIns := SymKeyTree.lookup_ins_other k1 k2 d hne t hBst
  cases h : SymKeyTree.ins k2 d t <;> simp_all [SymKeyTree.lookup]

/-- Red-Black root color predicate (`empty` and `.black` nodes are black). -/
def SymKeyTree.IsBlack : SymKeyTree → Prop
  | .empty => True
  | .node .black _ _ _ _ => True
  | .node .red _ _ _ _ => False

/-- Exact Red-Black balance invariant (`bh` = uniform black height, zero red-red edges). -/
def SymKeyTree.RBInv : SymKeyTree → Nat → Prop
  | .empty, bh => bh = 0
  | .node .black l _ _ r, bh =>
    ∃ bh', bh = bh' + 1 ∧ SymKeyTree.RBInv l bh' ∧ SymKeyTree.RBInv r bh'
  | .node .red l _ _ r, bh =>
    SymKeyTree.IsBlack l ∧ SymKeyTree.IsBlack r ∧ SymKeyTree.RBInv l bh ∧ SymKeyTree.RBInv r bh

/-- Intermediate Okasaki invariant during `ins`: root may be red with one red child. -/
def SymKeyTree.AlmostRB : SymKeyTree → Nat → Prop
  | .empty, bh => bh = 0
  | .node .black l _ _ r, bh =>
    ∃ bh', bh = bh' + 1 ∧ SymKeyTree.RBInv l bh' ∧ SymKeyTree.RBInv r bh'
  | .node .red l _ _ r, bh =>
    SymKeyTree.RBInv l bh ∧ SymKeyTree.RBInv r bh

def SymKeyTree.size : SymKeyTree → Nat
  | .empty => 0
  | .node _ l _ _ r => 1 + SymKeyTree.size l + SymKeyTree.size r

def SymKeyTree.height : SymKeyTree → Nat
  | .empty => 0
  | .node _ l _ _ r => 1 + max (SymKeyTree.height l) (SymKeyTree.height r)

theorem SymKeyTree.rb_implies_almost {t : SymKeyTree} {bh : Nat} (h : SymKeyTree.RBInv t bh) :
    SymKeyTree.AlmostRB t bh := by
  cases t with
  | empty => exact h
  | node c l k d r =>
    cases c with
    | black => exact h
    | red => exact ⟨h.2.2.1, h.2.2.2⟩

theorem SymKeyTree.balance_black_of_rb {l r : SymKeyTree} {bh : Nat} (k : SymKey) (d : DagId)
    (hL : SymKeyTree.RBInv l bh) (hR : SymKeyTree.RBInv r bh) :
    SymKeyTree.balance .black l k d r = .node .black l k d r := by
  unfold SymKeyTree.balance
  split
  · exact False.elim hL.1
  · exact False.elim hL.2.1
  · exact False.elim hR.1
  · exact False.elim hR.2.1
  · rfl

theorem SymKeyTree.rb_balance_left {l r : SymKeyTree} {bh : Nat} (k : SymKey) (d : DagId)
    (hL : SymKeyTree.AlmostRB l bh) (hR : SymKeyTree.RBInv r bh) :
    SymKeyTree.RBInv (SymKeyTree.balance .black l k d r) (bh + 1) := by
  cases l with
  | empty =>
    have hLRB : SymKeyTree.RBInv .empty bh := hL
    rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
    exact ⟨bh, rfl, hLRB, hR⟩
  | node cl ll kl dl lr =>
    cases cl with
    | black =>
      have hLRB : SymKeyTree.RBInv (.node .black ll kl dl lr) bh := hL
      rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
      exact ⟨bh, rfl, hLRB, hR⟩
    | red =>
      rcases hL with ⟨hLL, hLR⟩
      cases ll with
      | node cll a kx dx b =>
        cases cll with
        | red =>
          simp only [SymKeyTree.balance]
          exact ⟨trivial, trivial, ⟨bh, rfl, hLL.2.2.1, hLL.2.2.2⟩, ⟨bh, rfl, hLR, hR⟩⟩
        | black =>
          cases lr with
          | node clr b' ky dy c' =>
            cases clr with
            | red =>
              simp only [SymKeyTree.balance]
              exact ⟨trivial, trivial, ⟨bh, rfl, hLL, hLR.2.2.1⟩, ⟨bh, rfl, hLR.2.2.2, hR⟩⟩
            | black =>
              have hLRB : SymKeyTree.RBInv (.node .red (.node .black a kx dx b) kl dl (.node .black b' ky dy c')) bh :=
                ⟨trivial, trivial, hLL, hLR⟩
              rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
              exact ⟨bh, rfl, hLRB, hR⟩
          | empty =>
            have hLRB : SymKeyTree.RBInv (.node .red (.node .black a kx dx b) kl dl .empty) bh :=
              ⟨trivial, trivial, hLL, hLR⟩
            rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
            exact ⟨bh, rfl, hLRB, hR⟩
      | empty =>
        cases lr with
        | node clr b' ky dy c' =>
          cases clr with
          | red =>
            simp only [SymKeyTree.balance]
            exact ⟨trivial, trivial, ⟨bh, rfl, hLL, hLR.2.2.1⟩, ⟨bh, rfl, hLR.2.2.2, hR⟩⟩
          | black =>
            have hLRB : SymKeyTree.RBInv (.node .red .empty kl dl (.node .black b' ky dy c')) bh :=
              ⟨trivial, trivial, hLL, hLR⟩
            rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
            exact ⟨bh, rfl, hLRB, hR⟩
        | empty =>
          have hLRB : SymKeyTree.RBInv (.node .red .empty kl dl .empty) bh :=
            ⟨trivial, trivial, hLL, hLR⟩
          rw [SymKeyTree.balance_black_of_rb k d hLRB hR]
          exact ⟨bh, rfl, hLRB, hR⟩

theorem SymKeyTree.rb_balance_right {l r : SymKeyTree} {bh : Nat} (k : SymKey) (d : DagId)
    (hL : SymKeyTree.RBInv l bh) (hR : SymKeyTree.AlmostRB r bh) :
    SymKeyTree.RBInv (SymKeyTree.balance .black l k d r) (bh + 1) := by
  have hRedRL : ∀ b ky dy c' kz dz d',
      SymKeyTree.balance .black l k d (.node .red (.node .red b ky dy c') kz dz d') =
      .node .red (.node .black l k d b) ky dy (.node .black c' kz dz d') := by
    intro b ky dy c' kz dz d'
    cases l with
    | empty => rfl
    | node cl ll kl dl lr =>
      cases cl with
      | black => rfl
      | red =>
        rcases hL with ⟨hBlkLL, hBlkLR, _, _⟩
        cases ll with
        | empty =>
          cases lr with
          | empty => rfl
          | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
        | node cll _ _ _ _ =>
          cases cll with
          | red => exact False.elim hBlkLL
          | black =>
            cases lr with
            | empty => rfl
            | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
  have hRedRR : ∀ b ky dy c' kz dz d',
      SymKeyTree.IsBlack b →
      SymKeyTree.balance .black l k d (.node .red b ky dy (.node .red c' kz dz d')) =
      .node .red (.node .black l k d b) ky dy (.node .black c' kz dz d') := by
    intro b ky dy c' kz dz d' hBlkB
    cases b with
    | empty =>
      cases l with
      | empty => rfl
      | node cl ll kl dl lr =>
        cases cl with
        | black => rfl
        | red =>
          rcases hL with ⟨hBlkLL, hBlkLR, _, _⟩
          cases ll with
          | empty =>
            cases lr with
            | empty => rfl
            | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
          | node cll _ _ _ _ =>
            cases cll with
            | red => exact False.elim hBlkLL
            | black =>
              cases lr with
              | empty => rfl
              | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
    | node cb _ _ _ _ =>
      cases cb with
      | red => exact False.elim hBlkB
      | black =>
        cases l with
        | empty => rfl
        | node cl ll kl dl lr =>
          cases cl with
          | black => rfl
          | red =>
            rcases hL with ⟨hBlkLL, hBlkLR, _, _⟩
            cases ll with
            | empty =>
              cases lr with
              | empty => rfl
              | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
            | node cll _ _ _ _ =>
              cases cll with
              | red => exact False.elim hBlkLL
              | black =>
                cases lr with
                | empty => rfl
                | node clr _ _ _ _ => cases clr with | black => rfl | red => exact False.elim hBlkLR
  cases r with
  | empty =>
    have hRRB : SymKeyTree.RBInv .empty bh := hR
    rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
    exact ⟨bh, rfl, hL, hRRB⟩
  | node cr rl kr dr rr =>
    cases cr with
    | black =>
      have hRRB : SymKeyTree.RBInv (.node .black rl kr dr rr) bh := hR
      rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
      exact ⟨bh, rfl, hL, hRRB⟩
    | red =>
      rcases hR with ⟨hRL, hRR⟩
      cases rl with
      | node crl b ky dy c' =>
        cases crl with
        | red =>
          rw [hRedRL b ky dy c' kr dr rr]
          exact ⟨trivial, trivial, ⟨bh, rfl, hL, hRL.2.2.1⟩, ⟨bh, rfl, hRL.2.2.2, hRR⟩⟩
        | black =>
          cases rr with
          | node crr c'' kz dz d' =>
            cases crr with
            | red =>
              rw [hRedRR (.node .black b ky dy c') kr dr c'' kz dz d' trivial]
              exact ⟨trivial, trivial, ⟨bh, rfl, hL, hRL⟩, ⟨bh, rfl, hRR.2.2.1, hRR.2.2.2⟩⟩
            | black =>
              have hRRB : SymKeyTree.RBInv (.node .red (.node .black b ky dy c') kr dr (.node .black c'' kz dz d')) bh :=
                ⟨trivial, trivial, hRL, hRR⟩
              rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
              exact ⟨bh, rfl, hL, hRRB⟩
          | empty =>
            have hRRB : SymKeyTree.RBInv (.node .red (.node .black b ky dy c') kr dr .empty) bh :=
              ⟨trivial, trivial, hRL, hRR⟩
            rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
            exact ⟨bh, rfl, hL, hRRB⟩
      | empty =>
        cases rr with
        | node crr c'' kz dz d' =>
          cases crr with
          | red =>
            rw [hRedRR .empty kr dr c'' kz dz d' trivial]
            exact ⟨trivial, trivial, ⟨bh, rfl, hL, hRL⟩, ⟨bh, rfl, hRR.2.2.1, hRR.2.2.2⟩⟩
          | black =>
            have hRRB : SymKeyTree.RBInv (.node .red .empty kr dr (.node .black c'' kz dz d')) bh :=
              ⟨trivial, trivial, hRL, hRR⟩
            rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
            exact ⟨bh, rfl, hL, hRRB⟩
        | empty =>
          have hRRB : SymKeyTree.RBInv (.node .red .empty kr dr .empty) bh :=
            ⟨trivial, trivial, hRL, hRR⟩
          rw [SymKeyTree.balance_black_of_rb k d hL hRRB]
          exact ⟨bh, rfl, hL, hRRB⟩

theorem SymKeyTree.rb_ins (k : SymKey) (d : DagId) :
    ∀ t bh, SymKeyTree.RBInv t bh →
      SymKeyTree.AlmostRB (SymKeyTree.ins k d t) bh ∧
      (SymKeyTree.IsBlack t → SymKeyTree.RBInv (SymKeyTree.ins k d t) bh) := by
  intro t
  induction t with
  | empty =>
    intro bh h
    subst h
    exact ⟨⟨rfl, rfl⟩, fun _ => ⟨trivial, trivial, rfl, rfl⟩⟩
  | node c l k0 d0 r ihl ihr =>
    intro bh h
    cases c with
    | black =>
      rcases h with ⟨bh', rfl, hL, hR⟩
      simp only [SymKeyTree.ins]
      cases SymKey.cmp k k0 with
      | lt =>
        have hBal := SymKeyTree.rb_balance_left k0 d0 (ihl bh' hL).1 hR
        exact ⟨SymKeyTree.rb_implies_almost hBal, fun _ => hBal⟩
      | eq =>
        exact ⟨⟨bh', rfl, hL, hR⟩, fun _ => ⟨bh', rfl, hL, hR⟩⟩
      | gt =>
        have hBal := SymKeyTree.rb_balance_right k0 d0 hL (ihr bh' hR).1
        exact ⟨SymKeyTree.rb_implies_almost hBal, fun _ => hBal⟩
    | red =>
      rcases h with ⟨hBlkL, hBlkR, hL, hR⟩
      simp only [SymKeyTree.ins]
      cases SymKey.cmp k k0 with
      | lt =>
        have hL' := (ihl bh hL).2 hBlkL
        exact ⟨⟨hL', hR⟩, fun hF => False.elim hF⟩
      | eq =>
        exact ⟨⟨hL, hR⟩, fun hF => False.elim hF⟩
      | gt =>
        have hR' := (ihr bh hR).2 hBlkR
        exact ⟨⟨hL, hR'⟩, fun hF => False.elim hF⟩

/-- Formal proof that `SymKeyTree.insert` preserves the exact Red-Black tree invariant! -/
theorem SymKeyTree.rbInv_insert (t : SymKeyTree) (bh : Nat) (k : SymKey) (d : DagId)
    (h : SymKeyTree.RBInv t bh) :
    ∃ bh', SymKeyTree.RBInv (SymKeyTree.insert t k d) bh' := by
  unfold SymKeyTree.insert SymKeyTree.makeBlack
  have hAlm := (SymKeyTree.rb_ins k d t bh h).1
  cases hIns : SymKeyTree.ins k d t with
  | empty => rw [hIns] at hAlm; exact ⟨0, rfl⟩
  | node c l k0 d0 r =>
    rw [hIns] at hAlm
    cases c with
    | black => exact ⟨bh, hAlm⟩
    | red => exact ⟨bh + 1, bh, rfl, hAlm.1, hAlm.2⟩

/-- Formal exponential size lower bound for Red-Black trees (`2^bh <= size t + 1`),
    proving worst-case logarithmic height `O(log N)` on ALL key sequences! -/
theorem SymKeyTree.rb_size_bound :
    ∀ t bh, SymKeyTree.RBInv t bh → 2 ^ bh ≤ SymKeyTree.size t + 1 := by
  intro t
  induction t with
  | empty => intro bh h; subst h; simp [SymKeyTree.size]
  | node c l _ _ r ihl ihr =>
    intro bh h
    cases c with
    | black =>
      rcases h with ⟨bh', rfl, hL, hR⟩
      have h1 := ihl bh' hL
      have h2 := ihr bh' hR
      simp only [SymKeyTree.size, Nat.pow_succ]
      omega
    | red =>
      have h1 := ihl bh h.2.2.1
      have h2 := ihr bh h.2.2.2
      simp only [SymKeyTree.size]
      omega

/-- Formal height upper bound for Red-Black trees (`height t <= 2 * bh + 1`, and `<= 2 * bh`
    when the root is black, as after every `SymKeyTree.insert`). -/
theorem SymKeyTree.rb_height_bound :
    ∀ t bh, SymKeyTree.RBInv t bh →
      SymKeyTree.height t ≤ 2 * bh + 1 ∧
      (SymKeyTree.IsBlack t → SymKeyTree.height t ≤ 2 * bh) := by
  intro t
  induction t with
  | empty => intro bh h; subst h; simp [SymKeyTree.height]
  | node c l _ _ r ihl ihr =>
    intro bh h
    cases c with
    | black =>
      rcases h with ⟨bh', rfl, hL, hR⟩
      have h1 := (ihl bh' hL).1
      have h2 := (ihr bh' hR).1
      simp only [SymKeyTree.height]
      constructor <;> omega
    | red =>
      rcases h with ⟨hBlkL, hBlkR, hL, hR⟩
      have h1 := (ihl bh hL).2 hBlkL
      have h2 := (ihr bh hR).2 hBlkR
      simp only [SymKeyTree.height]
      exact ⟨by omega, fun hF => False.elim hF⟩

/-- Collision-free `O(log N)` hash-consed symbolic DAG backed by `NatTrie` node table and
    balanced Red-Black tree `SymKeyTree` (ZERO 16-bit hashing, ZERO collisions). -/
structure SymDag where
  nodes    : NatTrie SymKey := .empty
  keyIndex : SymKeyTree     := .empty
  nextId   : DagId          := 0
  deriving DecidableEq, Repr

/-- `O(log N)` node lookup by `DagId`. -/
def dagKeyOf (dag : SymDag) (d : DagId) : Option SymKey :=
  NatTrie.lookup dag.nodes d

/-- Worst-case `O(log N)` collision-free lookup for `SymKey`. -/
def dagFindKey (dag : SymDag) (k : SymKey) : Option DagId :=
  SymKeyTree.lookup dag.keyIndex k

/-- Worst-case `O(log N)` collision-free interning (strictly `O(N log N)` on deep DAG sharing
    like `dbl60` AND on adversarial keys `1 + i * 65521`). -/
def dagIntern (dag : SymDag) (k : SymKey) : DagId × SymDag :=
  match SymKeyTree.lookup dag.keyIndex k with
  | some d => (d, dag)
  | none   =>
    let d := dag.nextId
    (d, { nodes    := NatTrie.insert dag.nodes d k
        , keyIndex := SymKeyTree.insert dag.keyIndex k d
        , nextId   := d + 1 })

/-- Intern an ordered `occProj(stepIdx, laneIdx)` node: distinct `(stepIdx, laneIdx)` never alias
    (killing RM15 & RM17), while matched `(k, j)` step/lane share one `DagId`. -/
def dagFreshOcc (dag : SymDag) (stepIdx laneIdx : Nat) : DagId × SymDag :=
  dagIntern dag (.occProj stepIdx laneIdx)

/-- One recorded stateful occurrence in the ordered effect prefix log. -/
structure EffEvent where
  op       : EffOp
  argIds   : List DagId
  retArity : Nat
  deriving DecidableEq, Repr

abbrev SymEnv  := NatTrie DagId
abbrev FactIdx := NatTrie Bool

def evalVarIds (env : SymEnv) : List VarId → Option (List DagId)
  | [] => some []
  | v :: vs =>
    match NatTrie.lookup env v, evalVarIds env vs with
    | some d, some ds => some (d :: ds)
    | _, _ => none

def bindFreshOccs (dag : SymDag) (env : SymEnv) (stepIdx lane : Nat) :
    List VarId → SymDag × SymEnv
  | [] => (dag, env)
  | v :: vs =>
    let (d, dag1) := dagFreshOcc dag stepIdx lane
    bindFreshOccs dag1 (NatTrie.insert env v d) stepIdx (lane + 1) vs

def bindSimParams (params : List VarId) (ids : List DagId) (env : SymEnv) : SymEnv :=
  match params, ids with
  | p :: ps, d :: ds => bindSimParams ps ds (NatTrie.insert env p d)
  | _, _ => env

/-- Expected operand arity of each pure op (ensures symbolic evaluation never admits stuck pure ops). -/
def pureOpArity : PureOp → Nat
  | .constI64 _ => 0
  | .immData _  => 0
  | .copy       => 1
  | .neg        => 1
  | .bnot       => 1
  | .eq0        => 1
  | .ne0        => 1
  | _           => 2

/-- Symbolic execution of one block body (`pureOnly = true` for Case 1 stuttering blocks). -/
def symExecInsts (pureOnly : Bool) :
    List RshInst → SymDag → SymEnv → Nat →
    Option (SymDag × SymEnv × List EffEvent × Nat)
  | [], dag, env, occ => some (dag, env, [], occ)
  | .pureOp op dst args :: rest, dag, env, occ =>
    if args.length != pureOpArity op then none
    else
      match evalVarIds env args with
      | none => none
      | some argIds =>
        let (d, dag1) := dagIntern dag (.pureKey op argIds)
        symExecInsts pureOnly rest dag1 (NatTrie.insert env dst d) occ
  | .effOp op dsts args :: rest, dag, env, occ =>
    if pureOnly then none
    else
      match evalVarIds env args with
      | none => none
      | some argIds =>
        let ev : EffEvent := { op := op, argIds := argIds, retArity := dsts.length }
        let (dag1, env1) := bindFreshOccs dag env occ 0 dsts
        match symExecInsts pureOnly rest dag1 env1 (occ + 1) with
        | none => none
        | some (dag2, env2, effs2, occ2) => some (dag2, env2, ev :: effs2, occ2)

/-! ## Truthiness-Exact Branch Polarity Inversion (`RM4` / `RM9`) -/

def invCmpOp : PureOp → PureOp → Bool
  | .cmpEq,  .cmpNe  => true
  | .cmpNe,  .cmpEq  => true
  | .cmpLt,  .cmpGe  => true
  | .cmpGe,  .cmpLt  => true
  | .cmpLe,  .cmpGt  => true
  | .cmpGt,  .cmpLe  => true
  | .cmpSlt, .cmpSge => true
  | .cmpSge, .cmpSlt => true
  | .cmpSle, .cmpSgt => true
  | .cmpSgt, .cmpSle => true
  | .cmpUlt, .cmpUge => true
  | .cmpUge, .cmpUlt => true
  | .cmpUle, .cmpUgt => true
  | .cmpUgt, .cmpUle => true
  | .eq0,    .ne0    => true
  | .ne0,    .eq0    => true
  | _,       _       => false

/-- True iff `idT` is guaranteed to have exact inverted 64-bit word truthiness (`wordTrue`) of
    `idS` (strictly `eq0`, `eq0`/`ne0`, or exact 64-bit signed/unsigned comparison complement;
    NEVER bitwise `bnot` RM9!). -/
def isPolarInverted (dag : SymDag) (idT idS : DagId) : Bool :=
  (match dagKeyOf dag idT with
   | some (.pureKey .eq0 [x]) => x == idS
   | _ => false) ||
  (match dagKeyOf dag idS with
   | some (.pureKey .eq0 [x]) => x == idT
   | _ => false) ||
  (match dagKeyOf dag idT, dagKeyOf dag idS with
   | some (.pureKey opT argsT), some (.pureKey opS argsS) =>
     invCmpOp opT opS && argsT == argsS
   | _, _ => false)

/-! ## Compiled `O(log N)` Function Context & Checked Edge / Progress Validator -/

structure ReshapeCtx where
  sBlks  : NatTrie RshBlock
  tBlks  : NatTrie RshBlock
  origin : NatTrie BlockId
  rank   : NatTrie Nat
  ren    : NatTrie (List (VarId × VarId))
  inv    : NatTrie (List PathFact)

def mkReshapeCtx (sfn tfn : RshFn) (wit : FnReshapeWitness) : ReshapeCtx :=
  { sBlks  := buildBlockMap sfn.blocks
  , tBlks  := buildBlockMap tfn.blocks
  , origin := NatTrie.ofPairs wit.origin
  , rank   := NatTrie.ofPairs wit.rank
  , ren    := NatTrie.ofPairs wit.ren
  , inv    := NatTrie.ofPairs wit.inv }

inductive SrcEdge where
  | stay (srcBlk : BlockId)
  | step (srcSucc : BlockId) (srcArgs : List VarId)
  deriving DecidableEq, Repr

def buildFactIdx (envT : SymEnv) : List PathFact → FactIdx → Option FactIdx
  | [], acc => some acc
  | f :: rest, acc =>
    match NatTrie.lookup envT f.varId with
    | none => none
    | some d =>
      match NatTrie.lookup acc d with
      | some b => if b == f.factTruth then buildFactIdx envT rest acc else none
      | none   => buildFactIdx envT rest (NatTrie.insert acc d f.factTruth)

def factKnown (dag : SymDag) (fidx : FactIdx) (d : DagId) (wantTrue : Bool) : Bool :=
  match NatTrie.lookup fidx d with
  | some b => b == wantTrue
  | none =>
    match dagKeyOf dag d with
    | some (.pureKey (.constI64 c) []) => wordTrue c == wantTrue
    | _ => false

def checkInvEntailed (dag : SymDag) (envT : SymEnv) (fidx : FactIdx) : List PathFact → Bool
  | [] => true
  | f :: rest =>
    match NatTrie.lookup envT f.varId with
    | none => false
    | some d => factKnown dag fidx d f.factTruth && checkInvEntailed dag envT fidx rest

/-- Strict non-vacuous binding equality (`RM16a`/`RM16b`): BOTH lookups succeed with identical `DagId`. -/
def checkRenBindings (envS envT : SymEnv) : List (VarId × VarId) → Bool
  | [] => true
  | (vS, vT) :: rest =>
    match NatTrie.lookup envS vS, NatTrie.lookup envT vT with
    | some idS, some idT => idS == idT && checkRenBindings envS envT rest
    | _, _ => false

/-- Unified non-vacuous checked edge judgment (`SrcEdge.stay` vs `SrcEdge.step`). -/
def checkReshapeEdge (ctx : ReshapeCtx) (dag : SymDag)
    (srcEdge : SrcEdge) (tgtSucc : BlockId) (tgtArgs : List VarId)
    (envS envT : SymEnv) (fidx : FactIdx) : Bool :=
  match NatTrie.lookup ctx.origin tgtSucc, NatTrie.lookup ctx.tBlks tgtSucc, evalVarIds envT tgtArgs with
  | some origT, some tblkSucc, some tgtArgIds =>
    if tgtArgs.length != tblkSucc.params.length then false
    else
      let envTPost := bindSimParams tblkSucc.params tgtArgIds envT
      let renSucc  := match NatTrie.lookup ctx.ren tgtSucc with | some r => r | none => []
      let invSucc  := match NatTrie.lookup ctx.inv tgtSucc with | some iv => iv | none => []
      match srcEdge with
      | .stay srcBlk =>
        origT == srcBlk &&
        checkRenBindings envS envTPost renSucc &&
        checkInvEntailed dag envTPost fidx invSucc
      | .step srcSucc srcArgs =>
        match NatTrie.lookup ctx.sBlks srcSucc, evalVarIds envS srcArgs with
        | some sblkSucc, some srcArgIds =>
          origT == srcSucc &&
          srcArgs.length == sblkSucc.params.length &&
          let envSPost := bindSimParams sblkSucc.params srcArgIds envS
          checkRenBindings envSPost envTPost renSucc &&
          checkInvEntailed dag envTPost fidx invSucc
        | _, _ => false
  | _, _, _ => false

/-- Match prefix `pref` against target remaining effect list `rem`: returns `some tail`
    iff `rem = pref ++ tail`. -/
def stripEffPrefix : List EffEvent → List EffEvent → Option (List EffEvent)
  | [], rem => some rem
  | e1 :: r1, e2 :: r2 => if e1 == e2 then stripEffPrefix r1 r2 else none
  | _ :: _, [] => none

/-- Expand source block `bS` along `1 <= steps <= maxThread` acyclic hops (structural fuel)
    matching target block execution `(dag, envT, remEffsT, termT)`. -/
def matchProgress (ctx : ReshapeCtx) :
    Nat → BlockId → NatTrie Bool → SymDag → SymEnv → Nat →
    SymEnv → List EffEvent → RshTerm → FactIdx → Bool
  | 0, _, _, _, _, _, _, _, _, _ => false
  | fuel + 1, bS, visited, dag, envS, occ, envT, remEffsT, termT, fidx =>
    match NatTrie.lookup visited bS with
    | some _ => false
    | none =>
      match NatTrie.lookup ctx.sBlks bS with
      | none => false
      | some sblk =>
        match symExecInsts false sblk.insts dag envS occ with
        | none => false
        | some (dag1, envS1, effsS1, occ1) =>
          match stripEffPrefix effsS1 remEffsT with
          | none => false
          | some remAfter =>
            let vis1 := NatTrie.insert visited bS true
            match sblk.term, termT with
            | .ret valsS, .ret valsT =>
              remAfter.isEmpty &&
              match evalVarIds envS1 valsS, evalVarIds envT valsT with
              | some dsS, some dsT => dsS == dsT
              | _, _ => false
            | .trap kS payS, .trap kT payT =>
              remAfter.isEmpty && kS == kT &&
              match payS, payT with
              | none, none => true
              | some vS, some vT =>
                match NatTrie.lookup envS1 vS, NatTrie.lookup envT vT with
                | some dS, some dT => dS == dT
                | _, _ => false
              | _, _ => false
            | .tailcall aS fS argsS, .tailcall aT fT argsT =>
              remAfter.isEmpty && aS == aT && fS == fT &&
              match evalVarIds envS1 argsS, evalVarIds envT argsT with
              | some dsS, some dsT => dsS == dsT
              | _, _ => false
            | .jmp sSucc sArgs, .jmp tSucc tArgs =>
              if NatTrie.lookup ctx.origin tSucc == some sSucc then
                remAfter.isEmpty &&
                checkReshapeEdge ctx dag1 (.step sSucc sArgs) tSucc tArgs envS1 envT fidx
              else
                match NatTrie.lookup ctx.sBlks sSucc, evalVarIds envS1 sArgs with
                | some sblk2, some sArgIds =>
                  sArgs.length == sblk2.params.length &&
                  let envS2 := bindSimParams sblk2.params sArgIds envS1
                  matchProgress ctx fuel sSucc vis1 dag1 envS2 occ1 envT remAfter termT fidx
                | _, _ => false
            | .jmp sSucc sArgs, _ =>
              match NatTrie.lookup ctx.sBlks sSucc, evalVarIds envS1 sArgs with
              | some sblk2, some sArgIds =>
                sArgs.length == sblk2.params.length &&
                let envS2 := bindSimParams sblk2.params sArgIds envS1
                matchProgress ctx fuel sSucc vis1 dag1 envS2 occ1 envT remAfter termT fidx
              | _, _ => false
            | .br cS tS tAS fS fAS, .br cT tT tAT fT fAT =>
              match NatTrie.lookup envS1 cS, NatTrie.lookup envT cT with
              | some dS, some dT =>
                if !remAfter.isEmpty then false
                else if dT == dS then
                  checkReshapeEdge ctx dag1 (.step tS tAS) tT tAT envS1 envT (NatTrie.insert fidx dT true) &&
                  checkReshapeEdge ctx dag1 (.step fS fAS) fT fAT envS1 envT (NatTrie.insert fidx dT false)
                else if isPolarInverted dag1 dT dS then
                  checkReshapeEdge ctx dag1 (.step fS fAS) tT tAT envS1 envT (NatTrie.insert fidx dT true) &&
                  checkReshapeEdge ctx dag1 (.step tS tAS) fT fAT envS1 envT (NatTrie.insert fidx dT false)
                else false
              | _, _ => false
            | .br cS tS tAS fS fAS, _ =>
              match NatTrie.lookup envS1 cS with
              | none => false
              | some dS =>
                if factKnown dag1 fidx dS true then
                  match NatTrie.lookup ctx.sBlks tS, evalVarIds envS1 tAS with
                  | some sblk2, some sArgIds =>
                    tAS.length == sblk2.params.length &&
                    matchProgress ctx fuel tS vis1 dag1
                      (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx
                  | _, _ => false
                else if factKnown dag1 fidx dS false then
                  match NatTrie.lookup ctx.sBlks fS, evalVarIds envS1 fAS with
                  | some sblk2, some sArgIds =>
                    fAS.length == sblk2.params.length &&
                    matchProgress ctx fuel fS vis1 dag1
                      (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx
                  | _, _ => false
                else false
            | _, _ => false

/-- Seed canonical `SymDag` tokens for every `(vS, vT)` in `ren(bT)`. -/
def seedEnvs : List (VarId × VarId) → SymDag → SymEnv → SymEnv → SymDag × SymEnv × SymEnv
  | [], dag, envS, envT => (dag, envS, envT)
  | (vS, vT) :: rest, dag, envS, envT =>
    let (d, dag1) := dagIntern dag (.seed vT)
    seedEnvs rest dag1 (NatTrie.insert envS vS d) (NatTrie.insert envT vT d)

def checkTargetBlock (ctx : ReshapeCtx) (maxThread : Nat) (tblk : RshBlock) : Bool :=
  match NatTrie.lookup ctx.origin tblk.bid with
  | none => false
  | some bS =>
    let renT := match NatTrie.lookup ctx.ren tblk.bid with | some r => r | none => []
    let invT := match NatTrie.lookup ctx.inv tblk.bid with | some iv => iv | none => []
    let (dag0, envS0, envT0) := seedEnvs renT {} .empty .empty
    match buildFactIdx envT0 invT .empty with
    | none => false
    | some fidx =>
      let rCur := rankOf ctx.rank tblk.bid
      let isStutter :=
        match tblk.term with
        | .jmp tSucc _ =>
          let rNxt := rankOf ctx.rank tSucc
          NatTrie.lookup ctx.origin tSucc == some bS && rNxt < rCur
        | _ => false
      if isStutter then
        match tblk.term, symExecInsts true tblk.insts dag0 envT0 0 with
        | .jmp tSucc tArgs, some (dag1, envT1, _, _) =>
          checkReshapeEdge ctx dag1 (.stay bS) tSucc tArgs envS0 envT1 fidx
        | _, _ => false
      else
        match symExecInsts false tblk.insts dag0 envT0 0 with
        | none => false
        | some (dag1, envT1, effsT, _) =>
          matchProgress ctx maxThread bS .empty dag1 envS0 0 envT1 effsT tblk.term fidx

def buildZipMap : List VarId → List VarId → NatTrie VarId
  | s :: ss, t :: tt => NatTrie.insert (buildZipMap ss tt) s t
  | _, _ => .empty

def checkZipMatches (m : NatTrie VarId) : List VarId → List VarId → Bool
  | [], [] => true
  | s :: ss, t :: tt => (NatTrie.lookup m s == some t) && checkZipMatches m ss tt
  | _, _ => false

def checkRenInZip (zMap : NatTrie VarId) : List (VarId × VarId) → Bool
  | [] => true
  | (vS, vT) :: rest => (NatTrie.lookup zMap vS == some vT) && checkRenInZip zMap rest

/-- `O(P log P)` bijective parameter map check on function entry (`RM11`). -/
def checkEntryRenBijective (sParams tParams : List VarId) (ren : List (VarId × VarId)) : Bool :=
  sParams.length == tParams.length &&
  ren.length == sParams.length &&
  natListDistinct (ren.map Prod.fst) &&
  natListDistinct (ren.map Prod.snd) &&
  checkZipMatches (NatTrie.ofPairs ren) sParams tParams &&
  checkRenInZip (buildZipMap sParams tParams) ren

def checkAllBlocksParamsDistinct : List RshBlock → Bool
  | [] => true
  | b :: rest => natListDistinct b.params && checkAllBlocksParamsDistinct rest

def checkTermEdgesExist (blksMap : NatTrie RshBlock) : RshTerm → Bool
  | .jmp tgt _ => (NatTrie.lookup blksMap tgt).isSome
  | .br _ tB _ fB _ => (NatTrie.lookup blksMap tB).isSome && (NatTrie.lookup blksMap fB).isSome
  | .ret _ => true
  | .trap _ _ => true
  | .tailcall _ _ _ => true

def checkBlocksEdgesExist (blksMap : NatTrie RshBlock) : List RshBlock → Bool
  | [] => true
  | b :: rest => checkTermEdgesExist blksMap b.term && checkBlocksEdgesExist blksMap rest

def checkTargetBlocks (ctx : ReshapeCtx) (maxThread : Nat) : List RshBlock → Bool
  | [] => true
  | b :: rest => checkTargetBlock ctx maxThread b && checkTargetBlocks ctx maxThread rest

/-- Top-level per-function CFG reshaping validator (`checkReshapeFn`, `O(W log N)`). -/
def checkReshapeFn (sfn tfn : RshFn) (wit : FnReshapeWitness) : Bool :=
  let ctx := mkReshapeCtx sfn tfn wit
  sfn.name == tfn.name &&
  sfn.paramTypes == tfn.paramTypes &&
  sfn.retTypes == tfn.retTypes &&
  sfn.attrs == tfn.attrs &&
  sfn.params.length == sfn.paramTypes.length &&
  tfn.params.length == tfn.paramTypes.length &&
  natListDistinct sfn.params &&
  natListDistinct tfn.params &&
  checkAllBlocksParamsDistinct sfn.blocks &&
  checkAllBlocksParamsDistinct tfn.blocks &&
  natListDistinct (sfn.blocks.map RshBlock.bid) &&
  natListDistinct (tfn.blocks.map RshBlock.bid) &&
  (NatTrie.lookup ctx.sBlks sfn.entryBlk).isSome &&
  (NatTrie.lookup ctx.tBlks tfn.entryBlk).isSome &&
  checkBlocksEdgesExist ctx.sBlks sfn.blocks &&
  checkBlocksEdgesExist ctx.tBlks tfn.blocks &&
  1 ≤ wit.maxThread && wit.maxThread ≤ 8 &&
  NatTrie.lookup ctx.origin tfn.entryBlk == some sfn.entryBlk &&
  (match NatTrie.lookup ctx.inv tfn.entryBlk with | none => true | some iv => iv.isEmpty) &&
  (match NatTrie.lookup ctx.ren tfn.entryBlk with
   | none => sfn.params.isEmpty && tfn.params.isEmpty
   | some er => checkEntryRenBijective sfn.params tfn.params er) &&
  checkTargetBlocks ctx wit.maxThread tfn.blocks

/-- Deterministic worst-case `O(log F)` balanced Red-Black witness index keyed by `cmpString`
    (ZERO hashing, ZERO collisions). -/
inductive WitTree where
  | empty : WitTree
  | node  (color : RbColor) (left : WitTree) (fnName : String) (wit : FnReshapeWitness) (right : WitTree) : WitTree
  deriving DecidableEq, Repr

def WitTree.balance : RbColor → WitTree → String → FnReshapeWitness → WitTree → WitTree
  | .black, .node .red (.node .red a kx vx b) ky vy c, kz, vz, d =>
    .node .red (.node .black a kx vx b) ky vy (.node .black c kz vz d)
  | .black, .node .red a kx vx (.node .red b ky vy c), kz, vz, d =>
    .node .red (.node .black a kx vx b) ky vy (.node .black c kz vz d)
  | .black, a, kx, vx, .node .red (.node .red b ky vy c) kz vz d =>
    .node .red (.node .black a kx vx b) ky vy (.node .black c kz vz d)
  | .black, a, kx, vx, .node .red b ky vy (.node .red c kz vz d) =>
    .node .red (.node .black a kx vx b) ky vy (.node .black c kz vz d)
  | c, l, k, v, r => .node c l k v r

def WitTree.ins (k : String) (w : FnReshapeWitness) : WitTree → WitTree
  | .empty => .node .red .empty k w .empty
  | .node c l k0 w0 r =>
    match cmpString k k0 with
    | .lt => WitTree.balance c (WitTree.ins k w l) k0 w0 r
    | .eq => .node c l k w r
    | .gt => WitTree.balance c l k0 w0 (WitTree.ins k w r)

def WitTree.insert (t : WitTree) (k : String) (w : FnReshapeWitness) : WitTree :=
  match WitTree.ins k w t with
  | .empty => .empty
  | .node _ l k0 w0 r => .node .black l k0 w0 r

def lookupWit : WitTree → String → Option FnReshapeWitness
  | .empty, _ => none
  | .node _ l k0 w0 r, name =>
    match cmpString name k0 with
    | .lt => lookupWit l name
    | .eq => some w0
    | .gt => lookupWit r name

def buildWitMap : ModReshapeWitness → WitTree
  | [] => .empty
  | (name, w) :: rest => WitTree.insert (buildWitMap rest) name w

def checkReshapeFns (witMap : WitTree) :
    List RshFn → List RshFn → Bool
  | [], [] => true
  | sf :: sfs, tf :: tfs =>
    match lookupWit witMap sf.name with
    | none => false
    | some w => checkReshapeFn sf tf w && checkReshapeFns witMap sfs tfs
  | _, _ => false

/-- Top-level module CFG reshaping validator (`checkReshapeMod`, RM1..RM20b, `O(W log N)`). -/
def checkReshapeMod (srcMod tgtMod : RshMod) (wits : ModReshapeWitness) : Bool :=
  srcMod.dataEnv == tgtMod.dataEnv &&
  checkReshapeFns (buildWitMap wits) srcMod.fns tgtMod.fns

/-! ## Concrete Operational Semantics, Trace Prefixes & Genuine Two-Way Equivalence -/

/-- Runtime oracle executing stateful/allocating/I/O operations deterministically on an
    abstract heap/memory state `σ` and producing observable trace events `Trace`. -/
structure RshOracle (σ : Type) (Trace : Type) where
  dataVal : List RshDataEntry → String → Int
  stepEff : EffOp → List Int → σ → Option (List Int × σ × List Trace)

/-- Concrete evaluation of one pure operation under exact 64-bit two's-complement AIR word
    semantics (`BitVec.ofInt 64`). -/
def evalPureOp {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    PureOp → List Int → Option Int
  | .constI64 c, []      => some (i64Word c).toInt
  | .immData l,  []      => some (i64Word (O.dataVal dataEnv l)).toInt
  | .copy,       [x]     => some (i64Word x).toInt
  | .add,        [x, y]  => some (i64Word x + i64Word y).toInt
  | .sub,        [x, y]  => some (i64Word x - i64Word y).toInt
  | .mul,        [x, y]  => some (i64Word x * i64Word y).toInt
  | .neg,        [x]     => some (-(i64Word x)).toInt
  | .bnot,       [x]     => some (~~~(i64Word x)).toInt
  | .band,       [x, y]  => some ((i64Word x) &&& (i64Word y)).toInt
  | .bor,        [x, y]  => some ((i64Word x) ||| (i64Word y)).toInt
  | .bxor,       [x, y]  => some ((i64Word x) ^^^ (i64Word y)).toInt
  | .shl,        [x, y]  => some ((i64Word x) <<< ((i64Word y).toNat % 64)).toInt
  | .shr,        [x, y]  => some ((i64Word x) >>> ((i64Word y).toNat % 64)).toInt
  | .ashr,       [x, y]  => some (BitVec.sshiftRight (i64Word x) ((i64Word y).toNat % 64)).toInt
  | .eq0,        [x]     => some (if i64Word x == 0#64 then 1 else 0)
  | .ne0,        [x]     => some (if i64Word x != 0#64 then 1 else 0)
  | .cmpEq,      [x, y]  => some (if i64Word x == i64Word y then 1 else 0)
  | .cmpNe,      [x, y]  => some (if i64Word x != i64Word y then 1 else 0)
  | .cmpLt,      [x, y]  => some (if (i64Word x).toInt < (i64Word y).toInt then 1 else 0)
  | .cmpLe,      [x, y]  => some (if (i64Word x).toInt ≤ (i64Word y).toInt then 1 else 0)
  | .cmpGt,      [x, y]  => some (if (i64Word y).toInt < (i64Word x).toInt then 1 else 0)
  | .cmpGe,      [x, y]  => some (if (i64Word y).toInt ≤ (i64Word x).toInt then 1 else 0)
  | .cmpSlt,     [x, y]  => some (if (i64Word x).toInt < (i64Word y).toInt then 1 else 0)
  | .cmpSle,     [x, y]  => some (if (i64Word x).toInt ≤ (i64Word y).toInt then 1 else 0)
  | .cmpSgt,     [x, y]  => some (if (i64Word y).toInt < (i64Word x).toInt then 1 else 0)
  | .cmpSge,     [x, y]  => some (if (i64Word y).toInt ≤ (i64Word x).toInt then 1 else 0)
  | .cmpUlt,     [x, y]  => some (if (i64Word x).toNat < (i64Word y).toNat then 1 else 0)
  | .cmpUle,     [x, y]  => some (if (i64Word x).toNat ≤ (i64Word y).toNat then 1 else 0)
  | .cmpUgt,     [x, y]  => some (if (i64Word y).toNat < (i64Word x).toNat then 1 else 0)
  | .cmpUge,     [x, y]  => some (if (i64Word y).toNat ≤ (i64Word x).toNat then 1 else 0)
  | _,           _       => none

/-- Unit regression (GPT-B H1): unsigned 64-bit `cmpUlt (-1) 1` evaluates to `0`, NOT `1`! -/
theorem cmpUlt_neg1_vs_1_u64 {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    evalPureOp O dataEnv .cmpUlt [-1, 1] = some 0 := by rfl

/-- Unit regression (GPT-B H1): unsigned 64-bit `cmpUlt 0 (-1)` evaluates to `1`! -/
theorem cmpUlt_0_vs_neg1_u64 {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    evalPureOp O dataEnv .cmpUlt [0, -1] = some 1 := by rfl

/-- Unit regression (GPT-B H1): unsigned 64-bit `cmpUle (-1) 1` evaluates to `0`! -/
theorem cmpUle_neg1_vs_1_u64 {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    evalPureOp O dataEnv .cmpUle [-1, 1] = some 0 := by rfl

/-- Unit regression (GPT-B H1): unsigned 64-bit `cmpUle 0 (-1)` evaluates to `1`! -/
theorem cmpUle_0_vs_neg1_u64 {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    evalPureOp O dataEnv .cmpUle [0, -1] = some 1 := by rfl

theorem evalPureOp_total {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (op : PureOp) (xs : List Int) (hLen : xs.length = pureOpArity op) :
    ∃ y, evalPureOp O dataEnv op xs = some y := by
  cases op <;> simp [pureOpArity] at hLen
  all_goals
    cases xs with
    | nil =>
      first | exact ⟨_, rfl⟩ | simp at hLen
    | cons a rest =>
      cases rest with
      | nil =>
        first | exact ⟨_, rfl⟩ | simp at hLen
      | cons b rest2 =>
        cases rest2 with
        | nil =>
          first | exact ⟨_, rfl⟩ | simp at hLen
        | cons _ _ => simp at hLen

abbrev ValEnv := VarId → Option Int

def valEnvPut (ρ : ValEnv) (v : VarId) (x : Int) : ValEnv :=
  fun u => if u == v then some x else ρ u

def evalValArgs (ρ : ValEnv) : List VarId → Option (List Int)
  | [] => some []
  | v :: vs =>
    match ρ v, evalValArgs ρ vs with
    | some x, some xs => some (x :: xs)
    | _, _ => none

def bindValList : List VarId → List Int → ValEnv → ValEnv
  | v :: vs, x :: xs, ρ => bindValList vs xs (valEnvPut ρ v x)
  | _, _, ρ => ρ

/-- Concrete observable execution outcome of a function. -/
inductive RshOutcome where
  | ret      (vals : List Int)
  | trap     (kind : TrapKind) (payload : Option Int)
  | tailcall (attrs : TailCallAttrs) (callee : String) (args : List Int)
  deriving DecidableEq, Repr

/-- Concrete execution of one block's instruction sequence. -/
def execInsts {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    List RshInst → ValEnv → σ → Option (ValEnv × σ × List Trace)
  | [], ρ, st => some (ρ, st, [])
  | .pureOp op dst args :: rest, ρ, st =>
    match evalValArgs ρ args with
    | none => none
    | some xs =>
      match evalPureOp O dataEnv op xs with
      | none => none
      | some y => execInsts O dataEnv rest (valEnvPut ρ dst y) st
  | .effOp op dsts args :: rest, ρ, st =>
    match evalValArgs ρ args with
    | none => none
    | some xs =>
      match O.stepEff op xs st with
      | none => none
      | some (ys, st1, tr1) =>
        if ys.length != dsts.length then none
        else
          match execInsts O dataEnv rest (bindValList dsts ys ρ) st1 with
          | none => none
          | some (ρ2, st2, tr2) => some (ρ2, st2, tr1 ++ tr2)

/-- Finite observable trace prefix emitted by executing a prefix of one block's instructions. -/
inductive InstsPrefix {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry) :
    List RshInst → ValEnv → σ → List Trace → Prop where
  | stop {insts ρ st} : InstsPrefix O dataEnv insts ρ st []
  | pureStep {op dst args rest ρ st xs y tr} :
      evalValArgs ρ args = some xs →
      evalPureOp O dataEnv op xs = some y →
      InstsPrefix O dataEnv rest (valEnvPut ρ dst y) st tr →
      InstsPrefix O dataEnv (.pureOp op dst args :: rest) ρ st tr
  | effStop {op dsts args rest ρ st xs ys st1 tr1} :
      evalValArgs ρ args = some xs →
      O.stepEff op xs st = some (ys, st1, tr1) →
      ys.length = dsts.length →
      InstsPrefix O dataEnv (.effOp op dsts args :: rest) ρ st tr1
  | effStep {op dsts args rest ρ st xs ys st1 tr1 tr2} :
      evalValArgs ρ args = some xs →
      O.stepEff op xs st = some (ys, st1, tr1) →
      ys.length = dsts.length →
      InstsPrefix O dataEnv rest (bindValList dsts ys ρ) st1 tr2 →
      InstsPrefix O dataEnv (.effOp op dsts args :: rest) ρ st (tr1 ++ tr2)

/-- Small-step block transition result. -/
inductive StepResult (σ Trace : Type) where
  | next (bid : BlockId) (ρ : ValEnv) (st : σ) (tr : List Trace)
  | done (out : RshOutcome) (st : σ) (tr : List Trace)

def stepBlock {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) (bid : BlockId) (ρ : ValEnv) (st : σ) : Option (StepResult σ Trace) :=
  match findBlock fn.blocks bid with
  | none => none
  | some blk =>
    match execInsts O dataEnv blk.insts ρ st with
    | none => none
    | some (ρ1, st1, tr) =>
      match blk.term with
      | .jmp tgt args =>
        match findBlock fn.blocks tgt, evalValArgs ρ1 args with
        | some tblk, some xs =>
          if xs.length == tblk.params.length then
            some (.next tgt (bindValList tblk.params xs ρ1) st1 tr)
          else none
        | _, _ => none
      | .br c tB tA fB fA =>
        match ρ1 c with
        | none => none
        | some cv =>
          let (tgt, args) := if wordTrue cv then (tB, tA) else (fB, fA)
          match findBlock fn.blocks tgt, evalValArgs ρ1 args with
          | some tblk, some xs =>
            if xs.length == tblk.params.length then
              some (.next tgt (bindValList tblk.params xs ρ1) st1 tr)
            else none
          | _, _ => none
      | .ret vals =>
        match evalValArgs ρ1 vals with
        | some xs => some (.done (.ret xs) st1 tr)
        | none => none
      | .trap k none => some (.done (.trap k none) st1 tr)
      | .trap k (some v) =>
        match ρ1 v with
        | some x => some (.done (.trap k (some x)) st1 tr)
        | none => none
      | .tailcall attrs f args =>
        match evalValArgs ρ1 args with
        | some xs => some (.done (.tailcall attrs f xs) st1 tr)
        | none => none

/-- Multi-step terminating operational execution indexed by exact step count `n`. -/
inductive EvalSteps {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) : Nat → BlockId → ValEnv → σ → RshOutcome → σ → List Trace → Prop where
  | one {bid ρ st out st' tr} :
      stepBlock O dataEnv fn bid ρ st = some (.done out st' tr) →
      EvalSteps O dataEnv fn 1 bid ρ st out st' tr
  | more {n bid ρ st bid1 ρ1 st1 tr1 out st2 tr2} :
      stepBlock O dataEnv fn bid ρ st = some (.next bid1 ρ1 st1 tr1) →
      EvalSteps O dataEnv fn n bid1 ρ1 st1 out st2 tr2 →
      EvalSteps O dataEnv fn (n + 1) bid ρ st out st2 (tr1 ++ tr2)

/-- Transitive `k`-step partial execution (`k >= 0`) reaching `(bidF, ρF, stF)` with trace `tr`. -/
inductive BlockPath {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) : Nat → BlockId → ValEnv → σ → BlockId → ValEnv → σ → List Trace → Prop where
  | zero {bid ρ st} : BlockPath O dataEnv fn 0 bid ρ st bid ρ st []
  | step {k bid ρ st bid1 ρ1 st1 tr1 bidF ρF stF tr2} :
      stepBlock O dataEnv fn bid ρ st = some (.next bid1 ρ1 st1 tr1) →
      BlockPath O dataEnv fn k bid1 ρ1 st1 bidF ρF stF tr2 →
      BlockPath O dataEnv fn (k + 1) bid ρ st bidF ρF stF (tr1 ++ tr2)

theorem blockPath_prepend_evalSteps {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn) :
    ∀ {k n bid0 ρ0 st0 bid1 ρ1 st1 tr1 out stF tr2},
      BlockPath O dataEnv fn k bid0 ρ0 st0 bid1 ρ1 st1 tr1 →
      EvalSteps O dataEnv fn n bid1 ρ1 st1 out stF tr2 →
      EvalSteps O dataEnv fn (k + n) bid0 ρ0 st0 out stF (tr1 ++ tr2) := by
  intro k n bid0 ρ0 st0 bid1 ρ1 st1 tr1 out stF tr2 hPath
  induction hPath with
  | zero => intro hE; simpa using hE
  | step hs _ ih =>
    intro hE
    have hRest := ih hE
    have hSum : ∀ a b : Nat, a + 1 + b = (a + b) + 1 := fun a b => by omega
    rw [hSum, List.append_assoc]
    exact EvalSteps.more hs hRest

theorem blockPath_append {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn) :
    ∀ {k1 k2 b0 ρ0 st0 b1 ρ1 st1 b2 ρ2 st2 tr1 tr2},
      BlockPath O dataEnv fn k1 b0 ρ0 st0 b1 ρ1 st1 tr1 →
      BlockPath O dataEnv fn k2 b1 ρ1 st1 b2 ρ2 st2 tr2 →
      BlockPath O dataEnv fn (k1 + k2) b0 ρ0 st0 b2 ρ2 st2 (tr1 ++ tr2) := by
  intro k1 k2 b0 ρ0 st0 b1 ρ1 st1 b2 ρ2 st2 tr1 tr2 h1
  induction h1 with
  | zero => intro h2; simpa using h2
  | step hs _ ih =>
    intro h2
    have hRest := ih h2
    have hSum : ∀ a b : Nat, a + 1 + b = (a + b) + 1 := fun a b => by omega
    rw [hSum, List.append_assoc]
    exact BlockPath.step hs hRest

/-- Function-level observable terminating execution starting from `fn.entryBlk` with `argVals`. -/
def EvalFn {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) (argVals : List Int) (st0 : σ)
    (out : RshOutcome) (stF : σ) (tr : List Trace) : Prop :=
  argVals.length = fn.params.length ∧
  ∃ n, EvalSteps O dataEnv fn n fn.entryBlk (bindValList fn.params argVals (fun _ => none)) st0 out stF tr

/-- A finite observable trace prefix emitted by a partial run of `fn` (starting from `fn.entryBlk`):
    `k` complete block transitions (`BlockPath`) emitting `tr1`, followed by a prefix of the
    current block's instructions (`InstsPrefix`) emitting `tr2`, with `tr = tr1 ++ tr2`. -/
def RunPrefix {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) (argVals : List Int) (st0 : σ) (tr : List Trace) : Prop :=
  argVals.length = fn.params.length ∧
  ∃ k bF ρF stF tr1 tr2,
    BlockPath O dataEnv fn k fn.entryBlk (bindValList fn.params argVals (fun _ => none)) st0 bF ρF stF tr1 ∧
    (∃ blk, findBlock fn.blocks bF = some blk ∧ InstsPrefix O dataEnv blk.insts ρF stF tr2) ∧
    tr = tr1 ++ tr2

/-- Exact two-way finite observable trace-prefix equivalence (`TracePrefixEquiv`). -/
def TracePrefixEquiv (dataEnv : List RshDataEntry) (sfn tfn : RshFn) : Prop :=
  ∀ {σ Trace : Type} (O : RshOracle σ Trace) (argVals : List Int) (st0 : σ) (tr : List Trace),
    RunPrefix O dataEnv tfn argVals st0 tr ↔ RunPrefix O dataEnv sfn argVals st0 tr

/-- Infinite execution (divergence): for every finite step bound `k`, `fn` takes `k` valid block steps. -/
def Diverges {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (fn : RshFn) (argVals : List Int) (st0 : σ) : Prop :=
  argVals.length = fn.params.length ∧
  ∀ k, ∃ bF ρF stF tr,
    BlockPath O dataEnv fn k fn.entryBlk (bindValList fn.params argVals (fun _ => none)) st0 bF ρF stF tr

/-- Genuine full two-way operational equivalence between `sfn` and `tfn`:
    1. Callable interface equality (`name`, `paramTypes`, `retTypes`, `attrs`).
    2. Full two-way termination equivalence (`EvalFn tfn <-> EvalFn sfn`) with matching
       observable outcome `out`, final state `stF`, and I/O trace `tr`.
    3. Explicit linear step/fuel bounds in BOTH directions (`nT <= nS * kT` and `nS <= nT * kS`).
    4. Exact finite observable trace-prefix equivalence (`TracePrefixEquiv`) and two-way
       divergence preservation (`Diverges tfn <-> Diverges sfn`). -/
def FnEquivTwoWay (dataEnv : List RshDataEntry) (sfn tfn : RshFn) : Prop :=
  sfn.name = tfn.name ∧
  sfn.paramTypes = tfn.paramTypes ∧
  sfn.retTypes = tfn.retTypes ∧
  sfn.attrs = tfn.attrs ∧
  TracePrefixEquiv dataEnv sfn tfn ∧
  (∃ kT kS : Nat, 1 ≤ kT ∧ 1 ≤ kS ∧
    ∀ {σ Trace : Type} (O : RshOracle σ Trace) (argVals : List Int) (st0 : σ),
      (∀ out stF tr,
        EvalFn O dataEnv tfn argVals st0 out stF tr ↔
        EvalFn O dataEnv sfn argVals st0 out stF tr) ∧
      (∀ nS out stF tr,
        argVals.length = sfn.params.length →
        EvalSteps O dataEnv sfn nS sfn.entryBlk
          (bindValList sfn.params argVals (fun _ => none)) st0 out stF tr →
        ∃ nT, nT ≤ nS * kT ∧
          EvalSteps O dataEnv tfn nT tfn.entryBlk
            (bindValList tfn.params argVals (fun _ => none)) st0 out stF tr) ∧
      (∀ nT out stF tr,
        argVals.length = tfn.params.length →
        EvalSteps O dataEnv tfn nT tfn.entryBlk
          (bindValList tfn.params argVals (fun _ => none)) st0 out stF tr →
        ∃ nS, nS ≤ nT * kS ∧
          EvalSteps O dataEnv sfn nS sfn.entryBlk
            (bindValList sfn.params argVals (fun _ => none)) st0 out stF tr) ∧
      (Diverges O dataEnv tfn argVals st0 ↔
       Diverges O dataEnv sfn argVals st0))

/-- Module-level genuine two-way operational equivalence (`ReshapeEquivTwoWay`). -/
def ReshapeEquivTwoWay (srcMod tgtMod : RshMod) : Prop :=
  srcMod.dataEnv = tgtMod.dataEnv ∧
  srcMod.fns.length = tgtMod.fns.length ∧
  ∀ i (hS : i < srcMod.fns.length) (hT : i < tgtMod.fns.length),
    FnEquivTwoWay srcMod.dataEnv (srcMod.fns[i]'hS) (tgtMod.fns[i]'hT)

/-! ## Canonical `evalDag` Denotation & Monotonicity Lemmas -/

/-- Structural `Option` list map (unfolds cleanly without `Monad` noise). -/
def mapMOpt {α β : Type} (f : α → Option β) : List α → Option (List β)
  | [] => some []
  | x :: xs =>
    match f x, mapMOpt f xs with
    | some y, some ys => some (y :: ys)
    | _, _ => none

theorem mapMOpt_length {α β : Type} (f : α → Option β) :
    ∀ (xs : List α) (ys : List β), mapMOpt f xs = some ys → ys.length = xs.length := by
  intro xs
  induction xs with
  | nil => intro ys h; simp [mapMOpt] at h; subst h; rfl
  | cons x rest ih =>
    intro ys h; simp [mapMOpt] at h
    cases hx : f x with
    | none => simp [hx] at h
    | some y =>
      cases hr : mapMOpt f rest with
      | none => simp [hx, hr] at h
      | some ys' => simp [hx, hr] at h; subst h; simp [ih ys' hr]

theorem mapMOpt_congr {α β : Type} (f g : α → Option β) :
    ∀ (xs : List α), (∀ a ∈ xs, f a = g a) → mapMOpt f xs = mapMOpt g xs := by
  intro xs
  induction xs with
  | nil => intro _; rfl
  | cons a rest ih =>
    intro h
    simp [mapMOpt, h a (List.mem_cons_self ..), ih (fun x hx => h x (List.mem_cons_of_mem _ hx))]

theorem mapMOpt_mono {α β : Type} (f g : α → Option β) :
    ∀ (xs : List α) (ys : List β),
      (∀ a x, f a = some x → g a = some x) →
      mapMOpt f xs = some ys →
      mapMOpt g xs = some ys := by
  intro xs
  induction xs with
  | nil => intro ys _ h; exact h
  | cons a rest ih =>
    intro ys hMono h
    simp only [mapMOpt] at h ⊢
    cases ha : f a with
    | none => simp [ha] at h
    | some y =>
      cases hr : mapMOpt f rest with
      | none => simp [ha, hr] at h
      | some ys' =>
        simp only [ha, hr, Option.some.injEq] at h
        subst h
        rw [hMono a y ha, ih ys' hMono hr]

/-- Topological well-formedness of `SymDag`: every stored node has `d < nextId`, every pure
    operand has strictly smaller `a < d`, `keyIndex` is a valid BST, and every `keyIndex`
    entry matches `nodes`. -/
def DagWf (dag : SymDag) : Prop :=
  (∀ d k, NatTrie.lookup dag.nodes d = some k → d < dag.nextId) ∧
  (∀ d op args, NatTrie.lookup dag.nodes d = some (.pureKey op args) → ∀ a ∈ args, a < d) ∧
  SymKeyTree.BST dag.keyIndex ∧
  (∀ k d, SymKeyTree.lookup dag.keyIndex k = some d → NatTrie.lookup dag.nodes d = some k)

theorem dagWf_empty : DagWf {} := by
  refine ⟨?_, ?_, SymKeyTree.bst_empty, ?_⟩
  · intro d k h; simp [NatTrie.lookup_empty] at h
  · intro d op args h; simp [NatTrie.lookup_empty] at h
  · intro k d hl; simp [SymKeyTree.lookup_empty] at hl

/-- Append-only `SymDag` extension: existing IDs `< dag0.nextId` keep their exact `SymKey`. -/
def DagExtends (dag0 dag1 : SymDag) : Prop :=
  dag0.nextId ≤ dag1.nextId ∧
  ∀ d, d < dag0.nextId → NatTrie.lookup dag1.nodes d = NatTrie.lookup dag0.nodes d

theorem dagExtends_refl (dag : SymDag) : DagExtends dag dag :=
  ⟨Nat.le_refl _, fun _ _ => rfl⟩

theorem dagExtends_trans {dag0 dag1 dag2 : SymDag}
    (h01 : DagExtends dag0 dag1) (h12 : DagExtends dag1 dag2) : DagExtends dag0 dag2 :=
  ⟨Nat.le_trans h01.1 h12.1, fun d hd => by rw [h12.2 d (Nat.lt_of_lt_of_le hd h01.1), h01.2 d hd]⟩

/-- Partial map from effect occurrence index `k` to concrete return list `ys`. -/
abbrev OccRes := Nat → Option (List Int)

def OccExtends (occ0 occ1 : OccRes) : Prop :=
  ∀ s ys, occ0 s = some ys → occ1 s = some ys

theorem occExtends_refl (occ : OccRes) : OccExtends occ occ :=
  fun _ _ h => h

theorem occExtends_trans {o0 o1 o2 : OccRes}
    (h01 : OccExtends o0 o1) (h12 : OccExtends o1 o2) : OccExtends o0 o2 :=
  fun s ys h => h12 s ys (h01 s ys h)

/-- Canonical pure denotation of a `SymDag` node given concrete entry environment `ρT` and
    partial effect result table `occRes`. Structural recursion on fuel `f`; topologically exact
    at `f = d + 1`. -/
def evalDagFuel {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) : Nat → DagId → Option Int
  | 0, _ => none
  | fuel + 1, d =>
    match dagKeyOf dag d with
    | none => none
    | some (.seed vT) => ρT vT
    | some (.occProj s l) =>
      match occRes s with
      | none => none
      | some ys => ys[l]?
    | some (.pureKey op args) =>
      match mapMOpt (evalDagFuel O dataEnv dag ρT occRes fuel) args with
      | none => none
      | some xs => evalPureOp O dataEnv op xs

def evalDag {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) (d : DagId) : Option Int :=
  evalDagFuel O dataEnv dag ρT occRes (d + 1) d

theorem evalDagFuel_eq_of_gt {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) (hWf : DagWf dag) :
    ∀ (f1 f2 d : Nat), d < f1 → d < f2 →
      evalDagFuel O dataEnv dag ρT occRes f1 d = evalDagFuel O dataEnv dag ρT occRes f2 d := by
  intro f1
  induction f1 with
  | zero => intro _ _ h; omega
  | succ f1' ih =>
    intro f2 d h1 h2
    cases f2 with
    | zero => omega
    | succ f2' =>
      simp only [evalDagFuel]
      cases hk : dagKeyOf dag d with
      | none => rfl
      | some k =>
        cases k with
        | seed _ => rfl
        | occProj _ _ => rfl
        | pureKey op args =>
          have hCongr : mapMOpt (evalDagFuel O dataEnv dag ρT occRes f1') args =
                        mapMOpt (evalDagFuel O dataEnv dag ρT occRes f2') args := by
            apply mapMOpt_congr
            intro a ha
            have haLt : a < d := hWf.2.1 d op args hk a ha
            exact ih f2' a (Nat.lt_of_lt_of_le haLt (Nat.le_of_lt_succ h1))
                           (Nat.lt_of_lt_of_le haLt (Nat.le_of_lt_succ h2))
          dsimp only; rw [hCongr]

theorem evalDag_seed {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) (d : DagId) (vT : VarId)
    (hk : dagKeyOf dag d = some (.seed vT)) :
    evalDag O dataEnv dag ρT occRes d = ρT vT := by
  simp [evalDag, evalDagFuel, hk]

theorem evalDag_occProj {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) (d : DagId) (s l : Nat)
    (hk : dagKeyOf dag d = some (.occProj s l)) :
    evalDag O dataEnv dag ρT occRes d =
      match occRes s with | none => none | some ys => ys[l]? := by
  simp [evalDag, evalDagFuel, hk]

theorem evalDag_pureKey {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occRes : OccRes) (hWf : DagWf dag)
    (d : DagId) (op : PureOp) (args : List DagId)
    (hk : dagKeyOf dag d = some (.pureKey op args)) :
    evalDag O dataEnv dag ρT occRes d =
      match mapMOpt (evalDag O dataEnv dag ρT occRes) args with
      | none => none
      | some xs => evalPureOp O dataEnv op xs := by
  simp only [evalDag, evalDagFuel, hk]
  have hCongr : mapMOpt (evalDagFuel O dataEnv dag ρT occRes d) args =
                mapMOpt (fun a => evalDagFuel O dataEnv dag ρT occRes (a + 1) a) args := by
    apply mapMOpt_congr
    intro a ha
    have haLt : a < d := hWf.2.1 d op args hk a ha
    exact evalDagFuel_eq_of_gt O dataEnv dag ρT occRes hWf d (a + 1) a haLt (Nat.lt_succ_self a)
  rw [hCongr]; rfl

theorem evalDagFuel_dagExtends {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag0 dag1 : SymDag) (ρT : ValEnv) (occRes : OccRes)
    (hWf0 : DagWf dag0) (hExt : DagExtends dag0 dag1) :
    ∀ (f d : Nat), d < dag0.nextId →
      evalDagFuel O dataEnv dag1 ρT occRes f d = evalDagFuel O dataEnv dag0 ρT occRes f d := by
  intro f
  induction f with
  | zero => intro _ _; rfl
  | succ f' ih =>
    intro d hd
    simp only [evalDagFuel, dagKeyOf, hExt.2 d hd]
    cases hk : NatTrie.lookup dag0.nodes d with
    | none => rfl
    | some k =>
      cases k with
      | seed _ => rfl
      | occProj _ _ => rfl
      | pureKey op args =>
        have hCongr : mapMOpt (evalDagFuel O dataEnv dag1 ρT occRes f') args =
                      mapMOpt (evalDagFuel O dataEnv dag0 ρT occRes f') args := by
          apply mapMOpt_congr
          intro a ha
          have haLt : a < d := hWf0.2.1 d op args hk a ha
          exact ih a (Nat.lt_trans haLt hd)
        dsimp only; rw [hCongr]

theorem evalDag_dagExtends {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag0 dag1 : SymDag) (ρT : ValEnv) (occRes : OccRes)
    (hWf0 : DagWf dag0) (hExt : DagExtends dag0 dag1) (d : DagId) (hd : d < dag0.nextId) :
    evalDag O dataEnv dag1 ρT occRes d = evalDag O dataEnv dag0 ρT occRes d :=
  evalDagFuel_dagExtends O dataEnv dag0 dag1 ρT occRes hWf0 hExt (d + 1) d hd

theorem evalDagFuel_occExtends {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occ0 occ1 : OccRes) (hExt : OccExtends occ0 occ1) :
    ∀ (f d : Nat) (x : Int),
      evalDagFuel O dataEnv dag ρT occ0 f d = some x →
      evalDagFuel O dataEnv dag ρT occ1 f d = some x := by
  intro f
  induction f with
  | zero => intro _ _ h; simp [evalDagFuel] at h
  | succ f' ih =>
    intro d x h
    simp only [evalDagFuel] at h ⊢
    cases hk : dagKeyOf dag d with
    | none => simp [hk] at h
    | some k =>
      simp only [hk] at h ⊢
      cases k with
      | seed _ => exact h
      | occProj s l =>
        cases ho : occ0 s with
        | none => simp [ho] at h
        | some ys =>
          simp only [ho] at h
          dsimp only; rw [hExt s ys ho]; exact h
      | pureKey op args =>
        cases hm : mapMOpt (evalDagFuel O dataEnv dag ρT occ0 f') args with
        | none => simp [hm] at h
        | some xs =>
          simp only [hm] at h
          have hm1 : mapMOpt (evalDagFuel O dataEnv dag ρT occ1 f') args = some xs :=
            mapMOpt_mono _ _ args xs (fun a y ha => ih a y ha) hm
          dsimp only; rw [hm1]; exact h

theorem evalDag_occExtends {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (dag : SymDag) (ρT : ValEnv) (occ0 occ1 : OccRes) (hExt : OccExtends occ0 occ1)
    (d : DagId) (x : Int)
    (h : evalDag O dataEnv dag ρT occ0 d = some x) :
    evalDag O dataEnv dag ρT occ1 d = some x :=
  evalDagFuel_occExtends O dataEnv dag ρT occ0 occ1 hExt (d + 1) d x h

/-- `dagIntern_sound`: collision-free Red-Black `dagIntern` preserves `DagWf`, extends `dag`,
    stores `k` at `d < dag1.nextId`, records `(k -> d)` in `dag1.keyIndex`, and preserves all
    other keys in `dag.keyIndex`! -/
theorem dagIntern_sound (dag : SymDag) (k : SymKey) (d : DagId) (dag1 : SymDag)
    (hWf : DagWf dag)
    (hArgs : match k with | .pureKey _ args => ∀ a ∈ args, a < dag.nextId | _ => True)
    (hInt : dagIntern dag k = (d, dag1)) :
    DagWf dag1 ∧ DagExtends dag dag1 ∧ d < dag1.nextId ∧
    dagKeyOf dag1 d = some k ∧ dagFindKey dag1 k = some d ∧
    (∀ k', k' ≠ k → dagFindKey dag1 k' = dagFindKey dag k') := by
  unfold dagIntern at hInt
  cases hLook : SymKeyTree.lookup dag.keyIndex k with
  | some d0 =>
    simp only [hLook, Prod.mk.injEq] at hInt
    rcases hInt with ⟨rfl, rfl⟩
    have hNode := hWf.2.2.2 k d0 hLook
    exact ⟨hWf, dagExtends_refl dag, hWf.1 d0 k hNode, hNode, hLook, fun _ _ => rfl⟩
  | none =>
    simp only [hLook, Prod.mk.injEq] at hInt
    rcases hInt with ⟨rfl, rfl⟩
    refine ⟨⟨?_, ?_, SymKeyTree.bst_insert dag.keyIndex k dag.nextId hWf.2.2.1, ?_⟩,
            ⟨Nat.le_succ _, ?_⟩, Nat.lt_succ_self _, ?_, ?_, ?_⟩
    · intro d' k' hN
      by_cases heq : d' = dag.nextId
      · subst heq; exact Nat.lt_succ_self _
      · rw [NatTrie.lookup_insert_other _ _ _ _ heq] at hN
        exact Nat.lt_succ_of_lt (hWf.1 d' k' hN)
    · intro d' op' args' hN a ha
      by_cases heq : d' = dag.nextId
      · subst heq
        rw [NatTrie.lookup_insert_same] at hN
        injection hN with hk; subst hk
        exact hArgs a ha
      · rw [NatTrie.lookup_insert_other _ _ _ _ heq] at hN
        exact hWf.2.1 d' op' args' hN a ha
    · intro k' d' hIdx
      by_cases hk : k' = k
      · subst hk
        rw [SymKeyTree.lookup_insert_same _ _ _ hWf.2.2.1] at hIdx
        injection hIdx with hd; subst hd
        exact NatTrie.lookup_insert_same _ _ _
      · rw [SymKeyTree.lookup_insert_other _ _ _ _ hWf.2.2.1 hk] at hIdx
        have hOld := hWf.2.2.2 k' d' hIdx
        have hlt := hWf.1 d' k' hOld
        rw [NatTrie.lookup_insert_other _ _ _ _ (Nat.ne_of_lt hlt)]
        exact hOld
    · intro d' hd'
      exact NatTrie.lookup_insert_other _ _ _ _ (Nat.ne_of_lt hd')
    · exact NatTrie.lookup_insert_same _ _ _
    · exact SymKeyTree.lookup_insert_same _ _ _ hWf.2.2.1
    · intro k' hk'
      exact SymKeyTree.lookup_insert_other _ _ _ _ hWf.2.2.1 hk'

/-- `dagIntern` preserves `DagWf`, extends `dag`, and stores `k` at the returned `d < dag1.nextId`. -/
theorem dagIntern_wf (dag : SymDag) (k : SymKey) (d : DagId) (dag1 : SymDag)
    (hWf : DagWf dag)
    (hArgs : match k with | .pureKey _ args => ∀ a ∈ args, a < dag.nextId | _ => True)
    (hInt : dagIntern dag k = (d, dag1)) :
    DagWf dag1 ∧ DagExtends dag dag1 ∧ d < dag1.nextId ∧ dagKeyOf dag1 d = some k := by
  rcases dagIntern_sound dag k d dag1 hWf hArgs hInt with ⟨h1, h2, h3, h4, _, _⟩
  exact ⟨h1, h2, h3, h4⟩

/-! ## Environment, Effect Log, and Symmetric `symExecInsts` Collect/Replay/Prefix Soundness -/

def EnvMatches (env : SymEnv) (ρ : ValEnv) (valOf : DagId → Option Int) : Prop :=
  ∀ v d, NatTrie.lookup env v = some d → ρ v = valOf d ∧ valOf d ≠ none

def EnvLt (env : SymEnv) (n : Nat) : Prop :=
  ∀ v d, NatTrie.lookup env v = some d → d < n

theorem evalValArgs_length (ρ : ValEnv) :
    ∀ (vs : List VarId) (xs : List Int), evalValArgs ρ vs = some xs → xs.length = vs.length := by
  intro vs
  induction vs with
  | nil => intro xs h; simp [evalValArgs] at h; subst h; rfl
  | cons v rest ih =>
    intro xs h; simp [evalValArgs] at h
    cases hv : ρ v with
    | none => simp [hv] at h
    | some x =>
      cases hr : evalValArgs ρ rest with
      | none => simp [hv, hr] at h
      | some xs' => simp [hv, hr] at h; subst h; simp [ih xs' hr]

theorem evalVarIds_length (env : SymEnv) :
    ∀ vs ds, evalVarIds env vs = some ds → ds.length = vs.length := by
  intro vs
  induction vs with
  | nil => intro ds h; simp [evalVarIds] at h; subst h; rfl
  | cons v rest ih =>
    intro ds h; simp [evalVarIds] at h
    cases hv : NatTrie.lookup env v with
    | none => simp [hv] at h
    | some d =>
      cases hr : evalVarIds env rest with
      | none => simp [hv, hr] at h
      | some ds' => simp [hv, hr] at h; subst h; simp [ih ds' hr]

theorem evalVarIds_lt (env : SymEnv) (n : Nat) (hLt : EnvLt env n)
    (vs : List VarId) (ds : List DagId) (hSym : evalVarIds env vs = some ds) :
    ∀ d ∈ ds, d < n := by
  induction vs generalizing ds with
  | nil => simp [evalVarIds] at hSym; subst hSym; intro _ hm; cases hm
  | cons v rest ih =>
    simp [evalVarIds] at hSym
    cases hv : NatTrie.lookup env v with
    | none => simp [hv] at hSym
    | some d0 =>
      cases hr : evalVarIds env rest with
      | none => simp [hv, hr] at hSym
      | some ds' =>
        simp [hv, hr] at hSym; subst hSym
        intro d hm
        cases hm with
        | head => exact hLt v d0 hv
        | tail _ hin => exact ih ds' hr d hin

theorem evalVarIds_matches (env : SymEnv) (ρ : ValEnv) (valOf : DagId → Option Int)
    (hEnv : EnvMatches env ρ valOf) (vs : List VarId) (ds : List DagId)
    (hSym : evalVarIds env vs = some ds) :
    ∃ xs, evalValArgs ρ vs = some xs ∧ mapMOpt valOf ds = some xs := by
  induction vs generalizing ds with
  | nil => simp [evalVarIds] at hSym; subst hSym; exact ⟨[], rfl, rfl⟩
  | cons v rest ih =>
    simp [evalVarIds] at hSym
    cases hv : NatTrie.lookup env v with
    | none => simp [hv] at hSym
    | some d =>
      cases hr : evalVarIds env rest with
      | none => simp [hv, hr] at hSym
      | some ds' =>
        simp [hv, hr] at hSym; subst hSym
        rcases hEnv v d hv with ⟨hEq, hNe⟩
        cases hvd : valOf d with
        | none => exact absurd hvd hNe
        | some x =>
          rcases ih ds' hr with ⟨xs, hArgs, hMap⟩
          exact ⟨x :: xs, by simp [evalValArgs, hEq, hvd, hArgs], by simp [mapMOpt, hvd, hMap]⟩

theorem envMatches_mono {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {env : SymEnv} {ρ ρT : ValEnv} {dag0 dag1 : SymDag} {occ0 occ1 : OccRes}
    (hWf0 : DagWf dag0) (hExtD : DagExtends dag0 dag1) (hExtO : OccExtends occ0 occ1)
    (hEnv : EnvMatches env ρ (evalDag O dataEnv dag0 ρT occ0))
    (hLt : EnvLt env dag0.nextId) :
    EnvMatches env ρ (evalDag O dataEnv dag1 ρT occ1) := by
  intro v d hF
  rcases hEnv v d hF with ⟨hEq, hNe⟩
  cases hv : evalDag O dataEnv dag0 ρT occ0 d with
  | none => exact absurd hv hNe
  | some x =>
    have h1 : evalDag O dataEnv dag1 ρT occ0 d = some x := by
      rw [evalDag_dagExtends O dataEnv dag0 dag1 ρT occ0 hWf0 hExtD d (hLt v d hF)]; exact hv
    have h2 : evalDag O dataEnv dag1 ρT occ1 d = some x :=
      evalDag_occExtends O dataEnv dag1 ρT occ0 occ1 hExtO d x h1
    exact ⟨by rw [hEq, hv, h2], by simp [h2]⟩

theorem envMatches_bindSimParams (env : SymEnv) (ρ : ValEnv) (valOf : DagId → Option Int)
    (hEnv : EnvMatches env ρ valOf) :
    ∀ params ids xs,
      params.length = ids.length →
      mapMOpt valOf ids = some xs →
      EnvMatches (bindSimParams params ids env) (bindValList params xs ρ) valOf := by
  intro params
  induction params generalizing env ρ with
  | nil =>
    intro ids xs hlen hMap
    cases ids with
    | nil =>
      cases xs with
      | nil => exact hEnv
      | cons _ _ => simp [mapMOpt] at hMap
    | cons _ _ => simp at hlen
  | cons p ps ih =>
    intro ids xs hlen hMap
    cases ids with
    | nil => simp at hlen
    | cons d ds =>
      simp [mapMOpt] at hMap
      cases hvd : valOf d with
      | none => simp [hvd] at hMap
      | some x =>
        cases hds : mapMOpt valOf ds with
        | none => simp [hvd, hds] at hMap
        | some xs' =>
          simp [hvd, hds] at hMap; subst hMap
          apply ih (NatTrie.insert env p d) (valEnvPut ρ p x) _ ds xs' (by simpa using hlen) hds
          intro v d' hFind
          by_cases hvp : v = p
          · subst hvp
            rw [NatTrie.lookup_insert_same] at hFind
            injection hFind with hd; subst hd
            exact ⟨by simp [valEnvPut, hvd], by simp [hvd]⟩
          · rw [NatTrie.lookup_insert_other env v p d hvp] at hFind
            have hne : (v == p) = false := beq_false_of_ne hvp
            simpa [valEnvPut, hne] using hEnv v d' hFind

theorem bindSimParams_lt (env : SymEnv) (n : Nat) (hLt : EnvLt env n) :
    ∀ params ids, (∀ d ∈ ids, d < n) → EnvLt (bindSimParams params ids env) n := by
  intro params
  induction params generalizing env with
  | nil => intro _ _ v d h; exact hLt v d h
  | cons p ps ih =>
    intro ids hIds v d h
    cases ids with
    | nil => exact hLt v d h
    | cons d0 ds =>
      apply ih (NatTrie.insert env p d0) _ ds (fun d' hm => hIds d' (List.mem_cons_of_mem _ hm)) v d h
      intro u d' hF
      by_cases hup : u = p
      · subst hup; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
        exact hIds d0 (List.mem_cons_self ..)
      · rw [NatTrie.lookup_insert_other env u p d0 hup] at hF; exact hLt u d' hF

/-- Exact concrete valuation of an ordered list of recorded `EffEvent`s against `occRes`. -/
def EffLogMatches {σ Trace : Type} (O : RshOracle σ Trace)
    (valOf : DagId → Option Int) (occRes : OccRes) :
    Nat → List EffEvent → σ → σ → List Trace → Prop
  | _, [], st0, stF, tr => stF = st0 ∧ tr = []
  | idx, ev :: rest, st0, stF, tr =>
    ∃ xs ys st1 tr1 tr2,
      mapMOpt valOf ev.argIds = some xs ∧
      O.stepEff ev.op xs st0 = some (ys, st1, tr1) ∧
      ys.length = ev.retArity ∧
      occRes idx = some ys ∧
      EffLogMatches O valOf occRes (idx + 1) rest st1 stF tr2 ∧
      tr = tr1 ++ tr2

theorem effLogMatches_mono {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {dag0 dag1 : SymDag} {ρT : ValEnv} {occ0 occ1 : OccRes}
    (hWf0 : DagWf dag0) (hExtD : DagExtends dag0 dag1) (hExtO : OccExtends occ0 occ1) :
    ∀ idx effs st0 stF tr,
      EffLogMatches O (evalDag O dataEnv dag0 ρT occ0) occ0 idx effs st0 stF tr →
      (∀ ev ∈ effs, ∀ a ∈ ev.argIds, a < dag0.nextId) →
      EffLogMatches O (evalDag O dataEnv dag1 ρT occ1) occ1 idx effs st0 stF tr := by
  intro idx effs
  induction effs generalizing idx with
  | nil => intro _ _ _ h _; exact h
  | cons ev rest ih =>
    intro st0 stF tr h hLt
    rcases h with ⟨xs, ys, st1, tr1, tr2, hMap, hStep, hLen, hOcc, hRest, rfl⟩
    refine ⟨xs, ys, st1, tr1, tr2, ?_, hStep, hLen, hExtO idx ys hOcc, ?_, rfl⟩
    · have hMapD : mapMOpt (evalDag O dataEnv dag1 ρT occ0) ev.argIds = some xs := by
        rw [mapMOpt_congr (evalDag O dataEnv dag1 ρT occ0) (evalDag O dataEnv dag0 ρT occ0) ev.argIds
            (fun a ha => evalDag_dagExtends O dataEnv dag0 dag1 ρT occ0 hWf0 hExtD a (hLt ev (List.mem_cons_self ..) a ha))]
        exact hMap
      exact mapMOpt_mono _ _ ev.argIds xs
        (fun a x ha => evalDag_occExtends O dataEnv dag1 ρT occ0 occ1 hExtO a x ha) hMapD
    · exact ih (idx + 1) st1 stF tr2 hRest (fun ev' hm => hLt ev' (List.mem_cons_of_mem _ hm))

theorem effLogMatches_split {σ Trace : Type} {O : RshOracle σ Trace}
    {valOf : DagId → Option Int} {occRes : OccRes} :
    ∀ idx pref tail st0 stF tr,
      EffLogMatches O valOf occRes idx (pref ++ tail) st0 stF tr →
      ∃ stMid tr1 tr2,
        EffLogMatches O valOf occRes idx pref st0 stMid tr1 ∧
        EffLogMatches O valOf occRes (idx + pref.length) tail stMid stF tr2 ∧
        tr = tr1 ++ tr2 := by
  intro idx pref
  induction pref generalizing idx with
  | nil =>
    intro tail st0 stF tr h
    exact ⟨st0, [], tr, ⟨rfl, rfl⟩, by simpa using h, rfl⟩
  | cons ev rest ih =>
    intro tail st0 stF tr h
    rcases h with ⟨xs, ys, st1, tr1, tr2, hMap, hStep, hLen, hOcc, hRest, rfl⟩
    rcases ih (idx + 1) tail st1 stF tr2 hRest with ⟨stMid, trA, trB, hPref, hTail, rfl⟩
    refine ⟨stMid, tr1 ++ trA, trB, ⟨xs, ys, st1, tr1, trA, hMap, hStep, hLen, hOcc, hPref, rfl⟩, ?_, ?_⟩
    · have hIdx : idx + 1 + rest.length = idx + (ev :: rest).length := by simp; omega
      rw [← hIdx]; exact hTail
    · simp [List.append_assoc]

theorem effLogMatches_append {σ Trace : Type} {O : RshOracle σ Trace}
    {valOf : DagId → Option Int} {occRes : OccRes} :
    ∀ idx pref tail st0 stMid stF tr1 tr2,
      EffLogMatches O valOf occRes idx pref st0 stMid tr1 →
      EffLogMatches O valOf occRes (idx + pref.length) tail stMid stF tr2 →
      EffLogMatches O valOf occRes idx (pref ++ tail) st0 stF (tr1 ++ tr2) := by
  intro idx pref
  induction pref generalizing idx with
  | nil =>
    intro tail st0 stMid stF tr1 tr2 h1 h2
    rcases h1 with ⟨rfl, rfl⟩
    simpa using h2
  | cons ev rest ih =>
    intro tail st0 stMid stF tr1 tr2 h1 h2
    rcases h1 with ⟨xs, ys, st1, trA, trB, hMap, hStep, hLen, hOcc, hRest, rfl⟩
    have hIdx : idx + 1 + rest.length = idx + (ev :: rest).length := by simp; omega
    rw [← hIdx] at h2
    refine ⟨xs, ys, st1, trA, trB ++ tr2, hMap, hStep, hLen, hOcc,
            ih (idx + 1) tail st1 stMid stF trB tr2 hRest h2, ?_⟩
    simp [List.append_assoc]

theorem stripEffPrefix_sound :
    ∀ pref rem tail, stripEffPrefix pref rem = some tail → rem = pref ++ tail := by
  intro pref
  induction pref with
  | nil => intro rem tail h; simp [stripEffPrefix] at h; subst h; rfl
  | cons e1 r1 ih =>
    intro rem tail h
    cases rem with
    | nil => simp [stripEffPrefix] at h
    | cons e2 r2 =>
      simp [stripEffPrefix] at h
      rcases h with ⟨heq, hrest⟩
      subst heq
      rw [ih r2 tail hrest]; rfl

theorem bindFreshOccs_sound {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (ρT : ValEnv) (stepIdx : Nat) (ys : List Int) :
    ∀ (dsts : List VarId) (lane : Nat) (dag dag1 : SymDag) (env env1 : SymEnv)
      (ρ : ValEnv) (dagF : SymDag) (occF : OccRes),
      bindFreshOccs dag env stepIdx lane dsts = (dag1, env1) →
      lane + dsts.length = ys.length →
      DagWf dag →
      DagWf dagF →
      DagExtends dag1 dagF →
      occF stepIdx = some ys →
      EnvMatches env ρ (evalDag O dataEnv dagF ρT occF) →
      EnvLt env dag.nextId →
      DagWf dag1 ∧ DagExtends dag dag1 ∧
      EnvMatches env1 (bindValList dsts (ys.drop lane) ρ) (evalDag O dataEnv dagF ρT occF) ∧
      EnvLt env1 dag1.nextId := by
  intro dsts
  induction dsts with
  | nil =>
    intro lane dag dag1 env env1 ρ dagF occF hB hLen hWf _ _ _ hEnv hLt
    simp only [bindFreshOccs, Prod.mk.injEq] at hB
    rcases hB with ⟨rfl, rfl⟩
    have hDrop : ys.drop lane = [] := List.drop_eq_nil_of_le (by simp at hLen; omega)
    rw [hDrop]; dsimp only [bindValList]
    exact ⟨hWf, dagExtends_refl dag, hEnv, hLt⟩
  | cons v rest ih =>
    intro lane dag dag1 env env1 ρ dagF occF hB hLen hWf hWfF hExt1F hOcc hEnv hLt
    have hLaneLt : lane < ys.length := by simp at hLen; omega
    simp only [bindFreshOccs] at hB
    cases hF : dagFreshOcc dag stepIdx lane with
    | mk d0 dag0 =>
      simp only [hF] at hB
      rcases dagIntern_wf dag (.occProj stepIdx lane) d0 dag0 hWf trivial hF
        with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
      -- Need `DagExtends dag0 dag1` for `d0 < dag0.nextId → dagKeyOf dagF d0 = some (.occProj stepIdx lane)`
      have hRestWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
          bindFreshOccs dg e stepIdx l ds = (dg', e') → DagWf dg → DagWf dg' ∧ DagExtends dg dg' := by
        intro ds; induction ds with
        | nil => intro _ dg dg' e e' hb hw; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg⟩
        | cons _ rs ihr =>
          intro l dg dg' e e' hb hw; simp only [bindFreshOccs] at hb
          cases hf : dagFreshOcc dg stepIdx l with
          | mk dx dgx =>
            simp only [hf] at hb
            rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, _, _⟩
            rcases ihr (l + 1) dgx dg' _ e' hb hwx with ⟨hw', he'⟩
            exact ⟨hw', dagExtends_trans hex he'⟩
      rcases hRestWf rest (lane + 1) dag0 dag1 (NatTrie.insert env v d0) env1 hB hWf0 with ⟨_, hExt01⟩
      have hExt0F : DagExtends dag0 dagF := dagExtends_trans hExt01 hExt1F
      have hKeyF : dagKeyOf dagF d0 = some (.occProj stepIdx lane) := by
        unfold dagKeyOf at hKey0 ⊢; rw [hExt0F.2 d0 hd0Lt]; exact hKey0
      have hVal0 : evalDag O dataEnv dagF ρT occF d0 = some (ys[lane]!) := by
        rw [evalDag_occProj O dataEnv dagF ρT occF d0 stepIdx lane hKeyF, hOcc]
        simp [List.getElem?_eq_getElem hLaneLt, getElem!_pos ys lane hLaneLt]
      have hEnv0 : EnvMatches (NatTrie.insert env v d0) (valEnvPut ρ v (ys[lane]!))
          (evalDag O dataEnv dagF ρT occF) := by
        intro u d hFind
        by_cases huv : u = v
        · subst huv; rw [NatTrie.lookup_insert_same] at hFind; injection hFind with hd; subst hd
          exact ⟨by simp [valEnvPut, hVal0], by simp [hVal0]⟩
        · rw [NatTrie.lookup_insert_other env u v d0 huv] at hFind
          have hne : (u == v) = false := beq_false_of_ne huv
          simpa [valEnvPut, hne] using hEnv u d hFind
      have hLt0 : EnvLt (NatTrie.insert env v d0) dag0.nextId := by
        intro u d hFind
        by_cases huv : u = v
        · subst huv; rw [NatTrie.lookup_insert_same] at hFind; injection hFind with hd; subst hd; exact hd0Lt
        · rw [NatTrie.lookup_insert_other env u v d0 huv] at hFind
          exact Nat.lt_of_lt_of_le (hLt u d hFind) hExt0.1
      have hDropCons : ys.drop lane = (ys[lane]!) :: ys.drop (lane + 1) := by
        rw [List.drop_eq_getElem_cons hLaneLt]
        simp [getElem!_pos ys lane hLaneLt]
      rw [hDropCons]; dsimp only [bindValList]
      rcases ih (lane + 1) dag0 dag1 (NatTrie.insert env v d0) env1 (valEnvPut ρ v (ys[lane]!))
        dagF occF hB (by simp at hLen; omega) hWf0 hWfF hExt1F hOcc hEnv0 hLt0
        with ⟨hWf1, hExt01', hEnv1, hLt1⟩
      exact ⟨hWf1, dagExtends_trans hExt0 hExt01', hEnv1, hLt1⟩

/-- Pure structural well-formedness of `symExecInsts` (independent of concrete execution). -/
theorem symExecInsts_wf (pureOnly : Bool) :
    ∀ (insts : List RshInst) (dag dag1 : SymDag) (env env1 : SymEnv)
      (occ occ1 : Nat) (effs : List EffEvent),
      symExecInsts pureOnly insts dag env occ = some (dag1, env1, effs, occ1) →
      DagWf dag →
      EnvLt env dag.nextId →
      DagWf dag1 ∧ DagExtends dag dag1 ∧ EnvLt env1 dag1.nextId ∧
      occ1 = occ + effs.length ∧
      (∀ ev ∈ effs, ∀ a ∈ ev.argIds, a < dag1.nextId) ∧
      (pureOnly = true → effs = []) := by
  intro insts
  induction insts with
  | nil =>
    intro dag dag1 env env1 occ occ1 effs hSym hWf hLt
    simp [symExecInsts] at hSym
    rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
    exact ⟨hWf, dagExtends_refl dag, hLt, by simp, (fun _ hm => nomatch hm), (fun _ => rfl)⟩
  | cons ins rest ih =>
    intro dag dag1 env env1 occ occ1 effs hSym hWf hLt
    cases ins with
    | pureOp op dst args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hInt : dagIntern dag (.pureKey op argIds) with
          | mk d0 dag0 =>
            simp only [hInt] at hSym
            have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
            rcases dagIntern_wf dag (.pureKey op argIds) d0 dag0 hWf hArgLt hInt
              with ⟨hWf0, hExt0, hd0Lt, _⟩
            have hLt0 : EnvLt (NatTrie.insert env dst d0) dag0.nextId := by
              intro u d hF
              by_cases huv : u = dst
              · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
              · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                exact Nat.lt_of_lt_of_le (hLt u d hF) hExt0.1
            rcases ih dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs hSym hWf0 hLt0
              with ⟨hWf1, hExt1, hLt1, hOcc1, hEffLt, hPure⟩
            exact ⟨hWf1, dagExtends_trans hExt0 hExt1, hLt1, hOcc1, hEffLt, hPure⟩
    | effOp op dsts args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · rename_i hNotPure
        cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hBF : bindFreshOccs dag env occ 0 dsts with
          | mk dag0 env0 =>
            simp only [hBF] at hSym
            cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
            | none => simp [hRest] at hSym
            | some quad =>
              rcases quad with ⟨dag2, env2, effs2, occ2⟩
              simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
              rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
              have hBFWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
                  bindFreshOccs dg e occ l ds = (dg', e') → DagWf dg → EnvLt e dg.nextId →
                  DagWf dg' ∧ DagExtends dg dg' ∧ EnvLt e' dg'.nextId := by
                intro ds; induction ds with
                | nil => intro _ dg dg' e e' hb hw hl; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg, hl⟩
                | cons v rs ihr =>
                  intro l dg dg' e e' hb hw hl; simp only [bindFreshOccs] at hb
                  cases hf : dagFreshOcc dg occ l with
                  | mk dx dgx =>
                    simp only [hf] at hb
                    rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, hdx, _⟩
                    have hlx : EnvLt (NatTrie.insert e v dx) dgx.nextId := by
                      intro u d hu; by_cases huv : u = v
                      · subst huv; rw [NatTrie.lookup_insert_same] at hu; injection hu with hd; subst hd; exact hdx
                      · rw [NatTrie.lookup_insert_other e u v dx huv] at hu; exact Nat.lt_of_lt_of_le (hl u d hu) hex.1
                    rcases ihr (l + 1) dgx dg' _ e' hb hwx hlx with ⟨hw', he', hl'⟩
                    exact ⟨hw', dagExtends_trans hex he', hl'⟩
              rcases hBFWf dsts 0 dag dag0 env env0 hBF hWf hLt with ⟨hWf0, hExt0, hLt0⟩
              rcases ih dag0 dag2 env0 env2 (occ + 1) occ2 effs2 hRest hWf0 hLt0
                with ⟨hWf2, hExt2, hLt2, hOcc2, hEffLt2, _⟩
              have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
              refine ⟨hWf2, dagExtends_trans hExt0 hExt2, hLt2, by simp; omega, ?_,
                      fun hp => absurd hp hNotPure⟩
              intro ev hm a ha
              cases hm with
              | head => exact Nat.lt_of_lt_of_le (hArgLt a ha) (dagExtends_trans hExt0 hExt2).1
              | tail _ hin => exact hEffLt2 ev hin a ha

/-- Symmetric Collector 1: concrete `execInsts` + symbolic `symExecInsts` populates `occRes1`
    satisfying `OccExtends`, `EnvMatches`, and `EffLogMatches`! -/
theorem symExecInsts_collect {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (ρT : ValEnv) (pureOnly : Bool) :
    ∀ (insts : List RshInst) (dag dag1 : SymDag) (env env1 : SymEnv)
      (occ occ1 : Nat) (effs : List EffEvent)
      (ρ ρ1 : ValEnv) (st0 st1 : σ) (tr : List Trace) (occRes : OccRes),
      symExecInsts pureOnly insts dag env occ = some (dag1, env1, effs, occ1) →
      execInsts O dataEnv insts ρ st0 = some (ρ1, st1, tr) →
      DagWf dag →
      EnvMatches env ρ (evalDag O dataEnv dag ρT occRes) →
      EnvLt env dag.nextId →
      (∀ s, occ ≤ s → occRes s = none) →
      ∃ occRes1,
        occ1 = occ + effs.length ∧
        DagWf dag1 ∧
        DagExtends dag dag1 ∧
        OccExtends occRes occRes1 ∧
        (∀ s, occ1 ≤ s → occRes1 s = none) ∧
        EnvMatches env1 ρ1 (evalDag O dataEnv dag1 ρT occRes1) ∧
        EnvLt env1 dag1.nextId ∧
        EffLogMatches O (evalDag O dataEnv dag1 ρT occRes1) occRes1 occ effs st0 st1 tr ∧
        (∀ ev ∈ effs, ∀ a ∈ ev.argIds, a < dag1.nextId) ∧
        (pureOnly = true → effs = [] ∧ st1 = st0 ∧ tr = []) := by
  intro insts
  induction insts with
  | nil =>
    intro dag dag1 env env1 occ occ1 effs ρ ρ1 st0 st1 tr occRes hSym hExec hWf hEnv hLt hNone
    simp [symExecInsts] at hSym; rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
    simp [execInsts] at hExec; rcases hExec with ⟨rfl, rfl, rfl⟩
    exact ⟨occRes, by simp, hWf, dagExtends_refl dag, occExtends_refl occRes, hNone,
           hEnv, hLt, ⟨rfl, rfl⟩, (fun _ hm => nomatch hm), (fun _ => ⟨rfl, rfl, rfl⟩)⟩
  | cons ins rest ih =>
    intro dag dag1 env env1 occ occ1 effs ρ ρ1 st0 st1 tr occRes hSym hExec hWf hEnv hLt hNone
    cases ins with
    | pureOp op dst args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          rcases evalVarIds_matches env ρ (evalDag O dataEnv dag ρT occRes) hEnv args argIds hArgs
            with ⟨xs, hValArgs, hMap⟩
          simp only [execInsts, hValArgs] at hExec
          cases hEval : evalPureOp O dataEnv op xs with
          | none => simp [hEval] at hExec
          | some y =>
            simp only [hEval] at hExec
            have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
            cases hInt : dagIntern dag (.pureKey op argIds) with
            | mk d0 dag0 =>
              simp only [hInt] at hSym
              rcases dagIntern_wf dag (.pureKey op argIds) d0 dag0 hWf hArgLt hInt
                with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
              have hMap0 : mapMOpt (evalDag O dataEnv dag0 ρT occRes) argIds = some xs := by
                rw [mapMOpt_congr (evalDag O dataEnv dag0 ρT occRes) (evalDag O dataEnv dag ρT occRes) argIds
                    (fun a ha => evalDag_dagExtends O dataEnv dag dag0 ρT occRes hWf hExt0 a (hArgLt a ha))]
                exact hMap
              have hVal0 : evalDag O dataEnv dag0 ρT occRes d0 = some y := by
                rw [evalDag_pureKey O dataEnv dag0 ρT occRes hWf0 d0 op argIds hKey0, hMap0]; exact hEval
              have hEnv0 : EnvMatches (NatTrie.insert env dst d0) (valEnvPut ρ dst y)
                  (evalDag O dataEnv dag0 ρT occRes) := by
                intro u d hF
                by_cases huv : u = dst
                · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
                  exact ⟨by simp [valEnvPut, hVal0], by simp [hVal0]⟩
                · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                  have hne : (u == dst) = false := beq_false_of_ne huv
                  simpa [valEnvPut, hne] using
                    envMatches_mono hWf hExt0 (occExtends_refl occRes) hEnv hLt u d hF
              have hLt0 : EnvLt (NatTrie.insert env dst d0) dag0.nextId := by
                intro u d hF
                by_cases huv : u = dst
                · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
                · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                  exact Nat.lt_of_lt_of_le (hLt u d hF) hExt0.1
              rcases ih dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs
                (valEnvPut ρ dst y) ρ1 st0 st1 tr occRes hSym hExec hWf0 hEnv0 hLt0 hNone
                with ⟨occRes1, hOcc1, hWf1, hExt1, hExtO1, hNone1, hEnv1, hLt1, hEff1, hEffLt1, hPure⟩
              exact ⟨occRes1, hOcc1, hWf1, dagExtends_trans hExt0 hExt1, hExtO1, hNone1,
                     hEnv1, hLt1, hEff1, hEffLt1, hPure⟩
    | effOp op dsts args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · rename_i hNotPure
        cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hBF : bindFreshOccs dag env occ 0 dsts with
          | mk dag0 env0 =>
            simp only [hBF] at hSym
            cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
            | none => simp [hRest] at hSym
            | some quad =>
              rcases quad with ⟨dag2, env2, effs2, occ2⟩
              simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
              rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
              rcases evalVarIds_matches env ρ (evalDag O dataEnv dag ρT occRes) hEnv args argIds hArgs
                with ⟨xs, hValArgs, hMap⟩
              simp only [execInsts, hValArgs] at hExec
              cases hEffStep : O.stepEff op xs st0 with
              | none => simp [hEffStep] at hExec
              | some triple =>
                rcases triple with ⟨ys, stMid, tr1⟩
                simp only [hEffStep] at hExec
                split at hExec
                · cases hExec
                · rename_i hLenEq
                  have hYsLen : ys.length = dsts.length := by simp at hLenEq; exact hLenEq
                  cases hExecRest : execInsts O dataEnv rest (bindValList dsts ys ρ) stMid with
                  | none => simp [hExecRest] at hExec
                  | some triple2 =>
                    rcases triple2 with ⟨ρ2, st2, tr2⟩
                    simp only [hExecRest, Option.some.injEq, Prod.mk.injEq] at hExec
                    rcases hExec with ⟨rfl, rfl, rfl⟩
                    let occRes0 : OccRes := fun k => if k = occ then some ys else occRes k
                    have hExtO0 : OccExtends occRes occRes0 := by
                      intro s zs hs
                      have hne : s ≠ occ := by
                        intro heq; subst heq; rw [hNone s (Nat.le_refl _)] at hs; cases hs
                      simp [occRes0, hne, hs]
                    have hNone0 : ∀ s, occ + 1 ≤ s → occRes0 s = none := by
                      intro s hs; have hne : s ≠ occ := by omega
                      simp [occRes0, hne, hNone s (by omega)]
                    have hBFWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
                        bindFreshOccs dg e occ l ds = (dg', e') → DagWf dg → DagWf dg' ∧ DagExtends dg dg' := by
                      intro ds; induction ds with
                      | nil => intro _ dg dg' e e' hb hw; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg⟩
                      | cons _ rs ihr =>
                        intro l dg dg' e e' hb hw; simp only [bindFreshOccs] at hb
                        cases hf : dagFreshOcc dg occ l with
                        | mk dx dgx =>
                          simp only [hf] at hb
                          rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, _, _⟩
                          rcases ihr (l + 1) dgx dg' _ e' hb hwx with ⟨hw', he'⟩
                          exact ⟨hw', dagExtends_trans hex he'⟩
                    rcases hBFWf dsts 0 dag dag0 env env0 hBF hWf with ⟨hWf0, hExtD0⟩
                    have hEnvUp : EnvMatches env ρ (evalDag O dataEnv dag0 ρT occRes0) :=
                      envMatches_mono hWf hExtD0 hExtO0 hEnv hLt
                    rcases bindFreshOccs_sound O dataEnv ρT occ ys dsts 0 dag dag0 env env0 ρ dag0 occRes0
                      hBF (by omega) hWf hWf0 (dagExtends_refl dag0) (by simp [occRes0]) hEnvUp hLt
                      with ⟨_, _, hEnv0, hLt0⟩
                    have hEnv0' : EnvMatches env0 (bindValList dsts ys ρ) (evalDag O dataEnv dag0 ρT occRes0) := by
                      simpa [List.drop] using hEnv0
                    rcases ih dag0 dag2 env0 env2 (occ + 1) occ2 effs2
                      (bindValList dsts ys ρ) ρ2 stMid st2 tr2 occRes0 hRest hExecRest hWf0 hEnv0' hLt0 hNone0
                      with ⟨occRes2, hOcc2, hWf2, hExtD2, hExtO2, hNone2, hEnv2, hLt2, hEff2, hEffLt2, _⟩
                    have hExtDAll : DagExtends dag dag2 := dagExtends_trans hExtD0 hExtD2
                    have hExtOAll : OccExtends occRes occRes2 := occExtends_trans hExtO0 hExtO2
                    have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
                    refine ⟨occRes2, by simp; omega, hWf2, hExtDAll, hExtOAll, hNone2, hEnv2, hLt2, ?_, ?_,
                            fun hp => absurd hp hNotPure⟩
                    · refine ⟨xs, ys, stMid, tr1, tr2, ?_, hEffStep, hYsLen,
                              hExtO2 occ ys (by simp [occRes0]), hEff2, rfl⟩
                      have hMapD : mapMOpt (evalDag O dataEnv dag2 ρT occRes) argIds = some xs := by
                        rw [mapMOpt_congr (evalDag O dataEnv dag2 ρT occRes) (evalDag O dataEnv dag ρT occRes) argIds
                            (fun a ha => evalDag_dagExtends O dataEnv dag dag2 ρT occRes hWf hExtDAll a (hArgLt a ha))]
                        exact hMap
                      exact mapMOpt_mono _ _ argIds xs
                        (fun a x ha => evalDag_occExtends O dataEnv dag2 ρT occRes occRes2 hExtOAll a x ha) hMapD
                    · intro ev hm a ha
                      cases hm with
                      | head => exact Nat.lt_of_lt_of_le (hArgLt a ha) hExtDAll.1
                      | tail _ hin => exact hEffLt2 ev hin a ha

/-- Symmetric Replayer 1: given `symExecInsts` + `DagExtends dag1 dagF` + `EffLogMatches` on `effs`,
    concrete `execInsts` ALWAYS succeeds with exact `(st1, tr)` and `EnvMatches`! -/
theorem symExecInsts_replay {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (ρT : ValEnv) (pureOnly : Bool) :
    ∀ (insts : List RshInst) (dag dag1 : SymDag) (env env1 : SymEnv)
      (occ occ1 : Nat) (effs : List EffEvent)
      (ρ : ValEnv) (st0 st1 : σ) (tr : List Trace)
      (dagF : SymDag) (occF : OccRes),
      symExecInsts pureOnly insts dag env occ = some (dag1, env1, effs, occ1) →
      DagWf dag →
      DagWf dagF →
      DagExtends dag1 dagF →
      EnvMatches env ρ (evalDag O dataEnv dagF ρT occF) →
      EnvLt env dag.nextId →
      EffLogMatches O (evalDag O dataEnv dagF ρT occF) occF occ effs st0 st1 tr →
      ∃ ρ1,
        execInsts O dataEnv insts ρ st0 = some (ρ1, st1, tr) ∧
        EnvMatches env1 ρ1 (evalDag O dataEnv dagF ρT occF) := by
  intro insts
  induction insts with
  | nil =>
    intro dag dag1 env env1 occ occ1 effs ρ st0 st1 tr dagF occF hSym _ _ _ hEnv _ hEff
    simp [symExecInsts] at hSym; rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
    rcases hEff with ⟨rfl, rfl⟩
    exact ⟨ρ, rfl, hEnv⟩
  | cons ins rest ih =>
    intro dag dag1 env env1 occ occ1 effs ρ st0 st1 tr dagF occF hSym hWf hWfF hExt1F hEnv hLt hEff
    cases ins with
    | pureOp op dst args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · rename_i hArity
        have hArityEq : args.length = pureOpArity op := by simp at hArity; exact hArity
        cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          rcases evalVarIds_matches env ρ (evalDag O dataEnv dagF ρT occF) hEnv args argIds hArgs
            with ⟨xs, hValArgs, hMap⟩
          have hXsLen : xs.length = pureOpArity op := by
            rw [evalValArgs_length ρ args xs hValArgs, hArityEq]
          rcases evalPureOp_total O dataEnv op xs hXsLen with ⟨y, hEval⟩
          have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
          cases hInt : dagIntern dag (.pureKey op argIds) with
          | mk d0 dag0 =>
            simp only [hInt] at hSym
            rcases dagIntern_wf dag (.pureKey op argIds) d0 dag0 hWf hArgLt hInt
              with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
            have hLt0 : EnvLt (NatTrie.insert env dst d0) dag0.nextId := by
              intro u d hF
              by_cases huv : u = dst
              · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
              · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                exact Nat.lt_of_lt_of_le (hLt u d hF) hExt0.1
            rcases symExecInsts_wf pureOnly rest dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs hSym hWf0 hLt0
              with ⟨_, hExt01, _, _, _, _⟩
            have hExt0F : DagExtends dag0 dagF := dagExtends_trans hExt01 hExt1F
            have hKeyF : dagKeyOf dagF d0 = some (.pureKey op argIds) := by
              unfold dagKeyOf at hKey0 ⊢; rw [hExt0F.2 d0 hd0Lt]; exact hKey0
            have hVal0 : evalDag O dataEnv dagF ρT occF d0 = some y := by
              rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF d0 op argIds hKeyF, hMap]; exact hEval
            have hEnv0 : EnvMatches (NatTrie.insert env dst d0) (valEnvPut ρ dst y)
                (evalDag O dataEnv dagF ρT occF) := by
              intro u d hF
              by_cases huv : u = dst
              · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
                exact ⟨by simp [valEnvPut, hVal0], by simp [hVal0]⟩
              · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                have hne : (u == dst) = false := beq_false_of_ne huv
                simpa [valEnvPut, hne] using hEnv u d hF
            rcases ih dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs
              (valEnvPut ρ dst y) st0 st1 tr dagF occF hSym hWf0 hWfF hExt1F hEnv0 hLt0 hEff
              with ⟨ρ1, hExecRest, hEnv1⟩
            exact ⟨ρ1, by simp [execInsts, hValArgs, hEval, hExecRest], hEnv1⟩
    | effOp op dsts args =>
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hBF : bindFreshOccs dag env occ 0 dsts with
          | mk dag0 env0 =>
            simp only [hBF] at hSym
            cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
            | none => simp [hRest] at hSym
            | some quad =>
              rcases quad with ⟨dag2, env2, effs2, occ2⟩
              simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
              rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
              rcases evalVarIds_matches env ρ (evalDag O dataEnv dagF ρT occF) hEnv args argIds hArgs
                with ⟨xs, hValArgs, hMap⟩
              rcases hEff with ⟨xs', ys, stMid, tr1, tr2, hMap', hStep, hLen, hOcc, hEffRest, rfl⟩
              rw [hMap] at hMap'; injection hMap' with hxs; subst hxs
              have hBFWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
                  bindFreshOccs dg e occ l ds = (dg', e') → DagWf dg → EnvLt e dg.nextId →
                  DagWf dg' ∧ DagExtends dg dg' ∧ EnvLt e' dg'.nextId := by
                intro ds; induction ds with
                | nil => intro _ dg dg' e e' hb hw hl; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg, hl⟩
                | cons v rs ihr =>
                  intro l dg dg' e e' hb hw hl; simp only [bindFreshOccs] at hb
                  cases hf : dagFreshOcc dg occ l with
                  | mk dx dgx =>
                    simp only [hf] at hb
                    rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, hdx, _⟩
                    have hlx : EnvLt (NatTrie.insert e v dx) dgx.nextId := by
                      intro u d hu; by_cases huv : u = v
                      · subst huv; rw [NatTrie.lookup_insert_same] at hu; injection hu with hd; subst hd; exact hdx
                      · rw [NatTrie.lookup_insert_other e u v dx huv] at hu; exact Nat.lt_of_lt_of_le (hl u d hu) hex.1
                    rcases ihr (l + 1) dgx dg' _ e' hb hwx hlx with ⟨hw', he', hl'⟩
                    exact ⟨hw', dagExtends_trans hex he', hl'⟩
              rcases hBFWf dsts 0 dag dag0 env env0 hBF hWf hLt with ⟨hWf0, _, hLt0⟩
              rcases symExecInsts_wf pureOnly rest dag0 dag2 env0 env2 (occ + 1) occ2 effs2 hRest hWf0 hLt0
                with ⟨_, hExt02, _, _, _, _⟩
              have hExt0F : DagExtends dag0 dagF := dagExtends_trans hExt02 hExt1F
              rcases bindFreshOccs_sound O dataEnv ρT occ ys dsts 0 dag dag0 env env0 ρ dagF occF
                hBF (by simp [hLen]) hWf hWfF hExt0F hOcc hEnv hLt
                with ⟨_, _, hEnv0, _⟩
              have hEnv0' : EnvMatches env0 (bindValList dsts ys ρ) (evalDag O dataEnv dagF ρT occF) := by
                simpa [List.drop] using hEnv0
              rcases ih dag0 dag2 env0 env2 (occ + 1) occ2 effs2
                (bindValList dsts ys ρ) stMid st1 tr2 dagF occF hRest hWf0 hWfF hExt1F hEnv0' hLt0 hEffRest
                with ⟨ρ1, hExecRest, hEnv1⟩
              refine ⟨ρ1, ?_, hEnv1⟩
              simp [execInsts, hValArgs, hStep, hLen, hExecRest]

/-- Symmetric Collector 2 (for `RunPrefix`): concrete `InstsPrefix` + symbolic `symExecInsts`
    yields a prefix length `p <= effs.length` and `occRes1` matching `effs.take p`! -/
theorem symExecInsts_prefix_collect {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (ρT : ValEnv) (pureOnly : Bool) :
    ∀ (insts : List RshInst) (dag dag1 : SymDag) (env env1 : SymEnv)
      (occ occ1 : Nat) (effs : List EffEvent)
      (ρ : ValEnv) (st0 : σ) (tr : List Trace) (occRes : OccRes),
      symExecInsts pureOnly insts dag env occ = some (dag1, env1, effs, occ1) →
      InstsPrefix O dataEnv insts ρ st0 tr →
      DagWf dag →
      EnvMatches env ρ (evalDag O dataEnv dag ρT occRes) →
      EnvLt env dag.nextId →
      (∀ s, occ ≤ s → occRes s = none) →
      ∃ p st1 occRes1,
        p ≤ effs.length ∧
        DagWf dag1 ∧
        DagExtends dag dag1 ∧
        OccExtends occRes occRes1 ∧
        EffLogMatches O (evalDag O dataEnv dag1 ρT occRes1) occRes1 occ (effs.take p) st0 st1 tr := by
  intro insts
  induction insts with
  | nil =>
    intro dag dag1 env env1 occ occ1 effs ρ st0 tr occRes hSym hPref hWf _ _ _
    simp [symExecInsts] at hSym; rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
    cases hPref with
    | stop => exact ⟨0, st0, occRes, Nat.le_refl 0, hWf, dagExtends_refl dag, occExtends_refl occRes, ⟨rfl, rfl⟩⟩
  | cons ins rest ih =>
    intro dag dag1 env env1 occ occ1 effs ρ st0 tr occRes hSym hPref hWf hEnv hLt hNone
    rcases symExecInsts_wf pureOnly (ins :: rest) dag dag1 env env1 occ occ1 effs hSym hWf hLt
      with ⟨hWf1, hExtD1, _, _, _, _⟩
    cases hPref with
    | stop =>
      exact ⟨0, st0, occRes, Nat.zero_le _, hWf1, hExtD1, occExtends_refl occRes, ⟨rfl, rfl⟩⟩
    | pureStep hValArgs hEval hPrefRest =>
      rename_i op dst args xs y
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          rcases evalVarIds_matches env ρ (evalDag O dataEnv dag ρT occRes) hEnv args argIds hArgs
            with ⟨xs', hValArgs', hMap⟩
          rw [hValArgs] at hValArgs'; injection hValArgs' with hxs; subst hxs
          have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
          cases hInt : dagIntern dag (.pureKey op argIds) with
          | mk d0 dag0 =>
            simp only [hInt] at hSym
            rcases dagIntern_wf dag (.pureKey op argIds) d0 dag0 hWf hArgLt hInt
              with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
            have hMap0 : mapMOpt (evalDag O dataEnv dag0 ρT occRes) argIds = some xs := by
              rw [mapMOpt_congr (evalDag O dataEnv dag0 ρT occRes) (evalDag O dataEnv dag ρT occRes) argIds
                  (fun a ha => evalDag_dagExtends O dataEnv dag dag0 ρT occRes hWf hExt0 a (hArgLt a ha))]
              exact hMap
            have hVal0 : evalDag O dataEnv dag0 ρT occRes d0 = some y := by
              rw [evalDag_pureKey O dataEnv dag0 ρT occRes hWf0 d0 op argIds hKey0, hMap0]; exact hEval
            have hEnv0 : EnvMatches (NatTrie.insert env dst d0) (valEnvPut ρ dst y)
                (evalDag O dataEnv dag0 ρT occRes) := by
              intro u d hF
              by_cases huv : u = dst
              · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
                exact ⟨by simp [valEnvPut, hVal0], by simp [hVal0]⟩
              · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                have hne : (u == dst) = false := beq_false_of_ne huv
                simpa [valEnvPut, hne] using
                  envMatches_mono hWf hExt0 (occExtends_refl occRes) hEnv hLt u d hF
            have hLt0 : EnvLt (NatTrie.insert env dst d0) dag0.nextId := by
              intro u d hF
              by_cases huv : u = dst
              · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
              · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                exact Nat.lt_of_lt_of_le (hLt u d hF) hExt0.1
            rcases ih dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs
              (valEnvPut ρ dst y) st0 tr occRes hSym hPrefRest hWf0 hEnv0 hLt0 hNone
              with ⟨p, st1, occRes1, hp, _, _, hExtO1, hEff⟩
            exact ⟨p, st1, occRes1, hp, hWf1, hExtD1, hExtO1, hEff⟩
    | effStop hValArgs hStep hYsLen =>
      rename_i op dsts args xs ys st1
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hBF : bindFreshOccs dag env occ 0 dsts with
          | mk dag0 env0 =>
            simp only [hBF] at hSym
            cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
            | none => simp [hRest] at hSym
            | some quad =>
              rcases quad with ⟨dag2, env2, effs2, occ2⟩
              simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
              rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
              rcases evalVarIds_matches env ρ (evalDag O dataEnv dag ρT occRes) hEnv args argIds hArgs
                with ⟨xs', hValArgs', hMap⟩
              rw [hValArgs] at hValArgs'; injection hValArgs' with hxs; subst hxs
              let occRes1 : OccRes := fun k => if k = occ then some ys else occRes k
              have hExtO1 : OccExtends occRes occRes1 := by
                intro s zs hs
                have hne : s ≠ occ := by
                  intro heq; subst heq; rw [hNone s (Nat.le_refl _)] at hs; cases hs
                simp [occRes1, hne, hs]
              have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
              have hMapD : mapMOpt (evalDag O dataEnv dag2 ρT occRes) argIds = some xs := by
                rw [mapMOpt_congr (evalDag O dataEnv dag2 ρT occRes) (evalDag O dataEnv dag ρT occRes) argIds
                    (fun a ha => evalDag_dagExtends O dataEnv dag dag2 ρT occRes hWf hExtD1 a (hArgLt a ha))]
                exact hMap
              have hMap1 : mapMOpt (evalDag O dataEnv dag2 ρT occRes1) argIds = some xs :=
                mapMOpt_mono _ _ argIds xs
                  (fun a x ha => evalDag_occExtends O dataEnv dag2 ρT occRes occRes1 hExtO1 a x ha) hMapD
              refine ⟨1, st1, occRes1, by simp, hWf1, hExtD1, hExtO1, ?_⟩
              exact ⟨xs, ys, st1, tr, [], hMap1, hStep, hYsLen, by simp [occRes1], ⟨rfl, rfl⟩, by simp⟩
    | effStep hValArgs hStep hYsLen hPrefRest =>
      rename_i op dsts args xs ys stMid tr1 tr2
      simp only [symExecInsts] at hSym
      split at hSym
      · cases hSym
      · cases hArgs : evalVarIds env args with
        | none => simp [hArgs] at hSym
        | some argIds =>
          simp only [hArgs] at hSym
          cases hBF : bindFreshOccs dag env occ 0 dsts with
          | mk dag0 env0 =>
            simp only [hBF] at hSym
            cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
            | none => simp [hRest] at hSym
            | some quad =>
              rcases quad with ⟨dag2, env2, effs2, occ2⟩
              simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
              rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
              rcases evalVarIds_matches env ρ (evalDag O dataEnv dag ρT occRes) hEnv args argIds hArgs
                with ⟨xs', hValArgs', hMap⟩
              rw [hValArgs] at hValArgs'; injection hValArgs' with hxs; subst hxs
              let occRes0 : OccRes := fun k => if k = occ then some ys else occRes k
              have hExtO0 : OccExtends occRes occRes0 := by
                intro s zs hs
                have hne : s ≠ occ := by
                  intro heq; subst heq; rw [hNone s (Nat.le_refl _)] at hs; cases hs
                simp [occRes0, hne, hs]
              have hNone0 : ∀ s, occ + 1 ≤ s → occRes0 s = none := by
                intro s hs; have hne : s ≠ occ := by omega
                simp [occRes0, hne, hNone s (by omega)]
              have hBFWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
                  bindFreshOccs dg e occ l ds = (dg', e') → DagWf dg → DagWf dg' ∧ DagExtends dg dg' := by
                intro ds; induction ds with
                | nil => intro _ dg dg' e e' hb hw; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg⟩
                | cons _ rs ihr =>
                  intro l dg dg' e e' hb hw; simp only [bindFreshOccs] at hb
                  cases hf : dagFreshOcc dg occ l with
                  | mk dx dgx =>
                    simp only [hf] at hb
                    rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, _, _⟩
                    rcases ihr (l + 1) dgx dg' _ e' hb hwx with ⟨hw', he'⟩
                    exact ⟨hw', dagExtends_trans hex he'⟩
              rcases hBFWf dsts 0 dag dag0 env env0 hBF hWf with ⟨hWf0, hExtD0⟩
              have hEnvUp : EnvMatches env ρ (evalDag O dataEnv dag0 ρT occRes0) :=
                envMatches_mono hWf hExtD0 hExtO0 hEnv hLt
              rcases bindFreshOccs_sound O dataEnv ρT occ ys dsts 0 dag dag0 env env0 ρ dag0 occRes0
                hBF (by omega) hWf hWf0 (dagExtends_refl dag0) (by simp [occRes0]) hEnvUp hLt
                with ⟨_, _, hEnv0, hLt0⟩
              have hEnv0' : EnvMatches env0 (bindValList dsts ys ρ) (evalDag O dataEnv dag0 ρT occRes0) := by
                simpa [List.drop] using hEnv0
              rcases ih dag0 dag2 env0 env2 (occ + 1) occ2 effs2
                (bindValList dsts ys ρ) stMid tr2 occRes0 hRest hPrefRest hWf0 hEnv0' hLt0 hNone0
                with ⟨p', st1, occRes2, hp', _, _, hExtO2, hEff2⟩
              have hExtOAll : OccExtends occRes occRes2 := occExtends_trans hExtO0 hExtO2
              have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
              have hMapD : mapMOpt (evalDag O dataEnv dag2 ρT occRes) argIds = some xs := by
                rw [mapMOpt_congr (evalDag O dataEnv dag2 ρT occRes) (evalDag O dataEnv dag ρT occRes) argIds
                    (fun a ha => evalDag_dagExtends O dataEnv dag dag2 ρT occRes hWf hExtD1 a (hArgLt a ha))]
                exact hMap
              have hMap2 : mapMOpt (evalDag O dataEnv dag2 ρT occRes2) argIds = some xs :=
                mapMOpt_mono _ _ argIds xs
                  (fun a x ha => evalDag_occExtends O dataEnv dag2 ρT occRes occRes2 hExtOAll a x ha) hMapD
              refine ⟨p' + 1, st1, occRes2, by simp; omega, hWf1, hExtD1, hExtOAll, ?_⟩
              exact ⟨xs, ys, stMid, tr1, tr2, hMap2, hStep, hYsLen,
                     hExtO2 occ ys (by simp [occRes0]), hEff2, rfl⟩

/-- Symmetric Replayer 2 (for `RunPrefix`): given `symExecInsts` + `DagExtends dag1 dagF` +
    `EffLogMatches` on `effs.take p`, concrete `InstsPrefix` realizes the EXACT trace `tr`! -/
theorem symExecInsts_prefix_replay {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (ρT : ValEnv) (pureOnly : Bool) :
    ∀ (insts : List RshInst) (dag dag1 : SymDag) (env env1 : SymEnv)
      (occ occ1 : Nat) (effs : List EffEvent) (p : Nat)
      (ρ : ValEnv) (st0 st1 : σ) (tr : List Trace)
      (dagF : SymDag) (occF : OccRes),
      symExecInsts pureOnly insts dag env occ = some (dag1, env1, effs, occ1) →
      p ≤ effs.length →
      DagWf dag →
      DagWf dagF →
      DagExtends dag1 dagF →
      EnvMatches env ρ (evalDag O dataEnv dagF ρT occF) →
      EnvLt env dag.nextId →
      EffLogMatches O (evalDag O dataEnv dagF ρT occF) occF occ (effs.take p) st0 st1 tr →
      InstsPrefix O dataEnv insts ρ st0 tr := by
  intro insts
  induction insts with
  | nil =>
    intro dag dag1 env env1 occ occ1 effs p ρ st0 st1 tr dagF occF hSym _ _ _ _ _ _ hEff
    simp [symExecInsts] at hSym; rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
    simp at hEff; rcases hEff with ⟨rfl, rfl⟩
    exact InstsPrefix.stop
  | cons ins rest ih =>
    intro dag dag1 env env1 occ occ1 effs p ρ st0 st1 tr dagF occF hSym hp hWf hWfF hExt1F hEnv hLt hEff
    cases p with
    | zero =>
      simp [List.take] at hEff; rcases hEff with ⟨rfl, rfl⟩
      exact InstsPrefix.stop
    | succ p' =>
      cases ins with
      | pureOp op dst args =>
        simp only [symExecInsts] at hSym
        split at hSym
        · cases hSym
        · rename_i hArity
          have hArityEq : args.length = pureOpArity op := by simp at hArity; exact hArity
          cases hArgs : evalVarIds env args with
          | none => simp [hArgs] at hSym
          | some argIds =>
            simp only [hArgs] at hSym
            rcases evalVarIds_matches env ρ (evalDag O dataEnv dagF ρT occF) hEnv args argIds hArgs
              with ⟨xs, hValArgs, hMap⟩
            have hXsLen : xs.length = pureOpArity op := by
              rw [evalValArgs_length ρ args xs hValArgs, hArityEq]
            rcases evalPureOp_total O dataEnv op xs hXsLen with ⟨y, hEval⟩
            have hArgLt := evalVarIds_lt env dag.nextId hLt args argIds hArgs
            cases hInt : dagIntern dag (.pureKey op argIds) with
            | mk d0 dag0 =>
              simp only [hInt] at hSym
              rcases dagIntern_wf dag (.pureKey op argIds) d0 dag0 hWf hArgLt hInt
                with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
              have hLt0 : EnvLt (NatTrie.insert env dst d0) dag0.nextId := by
                intro u d hF
                by_cases huv : u = dst
                · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
                · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                  exact Nat.lt_of_lt_of_le (hLt u d hF) hExt0.1
              rcases symExecInsts_wf pureOnly rest dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs hSym hWf0 hLt0
                with ⟨_, hExt01, _, _, _, _⟩
              have hExt0F : DagExtends dag0 dagF := dagExtends_trans hExt01 hExt1F
              have hKeyF : dagKeyOf dagF d0 = some (.pureKey op argIds) := by
                unfold dagKeyOf at hKey0 ⊢; rw [hExt0F.2 d0 hd0Lt]; exact hKey0
              have hVal0 : evalDag O dataEnv dagF ρT occF d0 = some y := by
                rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF d0 op argIds hKeyF, hMap]; exact hEval
              have hEnv0 : EnvMatches (NatTrie.insert env dst d0) (valEnvPut ρ dst y)
                  (evalDag O dataEnv dagF ρT occF) := by
                intro u d hF
                by_cases huv : u = dst
                · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
                  exact ⟨by simp [valEnvPut, hVal0], by simp [hVal0]⟩
                · rw [NatTrie.lookup_insert_other env u dst d0 huv] at hF
                  have hne : (u == dst) = false := beq_false_of_ne huv
                  simpa [valEnvPut, hne] using hEnv u d hF
              exact InstsPrefix.pureStep hValArgs hEval
                (ih dag0 dag1 (NatTrie.insert env dst d0) env1 occ occ1 effs (p' + 1)
                    (valEnvPut ρ dst y) st0 st1 tr dagF occF hSym hp hWf0 hWfF hExt1F hEnv0 hLt0 hEff)
      | effOp op dsts args =>
        simp only [symExecInsts] at hSym
        split at hSym
        · cases hSym
        · cases hArgs : evalVarIds env args with
          | none => simp [hArgs] at hSym
          | some argIds =>
            simp only [hArgs] at hSym
            cases hBF : bindFreshOccs dag env occ 0 dsts with
            | mk dag0 env0 =>
              simp only [hBF] at hSym
              cases hRest : symExecInsts pureOnly rest dag0 env0 (occ + 1) with
              | none => simp [hRest] at hSym
              | some quad =>
                rcases quad with ⟨dag2, env2, effs2, occ2⟩
                simp only [hRest, Option.some.injEq, Prod.mk.injEq] at hSym
                rcases hSym with ⟨rfl, rfl, rfl, rfl⟩
                rcases evalVarIds_matches env ρ (evalDag O dataEnv dagF ρT occF) hEnv args argIds hArgs
                  with ⟨xs, hValArgs, hMap⟩
                simp only [List.take] at hEff
                rcases hEff with ⟨xs', ys, stMid, tr1, tr2, hMap', hStep, hLen, hOcc, hEffRest, rfl⟩
                rw [hMap] at hMap'; injection hMap' with hxs; subst hxs
                have hBFWf : ∀ (ds : List VarId) (l : Nat) (dg dg' : SymDag) (e e' : SymEnv),
                    bindFreshOccs dg e occ l ds = (dg', e') → DagWf dg → EnvLt e dg.nextId →
                    DagWf dg' ∧ DagExtends dg dg' ∧ EnvLt e' dg'.nextId := by
                  intro ds; induction ds with
                  | nil => intro _ dg dg' e e' hb hw hl; simp [bindFreshOccs] at hb; rcases hb with ⟨rfl, rfl⟩; exact ⟨hw, dagExtends_refl dg, hl⟩
                  | cons v rs ihr =>
                    intro l dg dg' e e' hb hw hl; simp only [bindFreshOccs] at hb
                    cases hf : dagFreshOcc dg occ l with
                    | mk dx dgx =>
                      simp only [hf] at hb
                      rcases dagIntern_wf dg _ dx dgx hw trivial hf with ⟨hwx, hex, hdx, _⟩
                      have hlx : EnvLt (NatTrie.insert e v dx) dgx.nextId := by
                        intro u d hu; by_cases huv : u = v
                        · subst huv; rw [NatTrie.lookup_insert_same] at hu; injection hu with hd; subst hd; exact hdx
                        · rw [NatTrie.lookup_insert_other e u v dx huv] at hu; exact Nat.lt_of_lt_of_le (hl u d hu) hex.1
                      rcases ihr (l + 1) dgx dg' _ e' hb hwx hlx with ⟨hw', he', hl'⟩
                      exact ⟨hw', dagExtends_trans hex he', hl'⟩
                rcases hBFWf dsts 0 dag dag0 env env0 hBF hWf hLt with ⟨hWf0, _, hLt0⟩
                rcases symExecInsts_wf pureOnly rest dag0 dag2 env0 env2 (occ + 1) occ2 effs2 hRest hWf0 hLt0
                  with ⟨_, hExt02, _, _, _, _⟩
                have hExt0F : DagExtends dag0 dagF := dagExtends_trans hExt02 hExt1F
                rcases bindFreshOccs_sound O dataEnv ρT occ ys dsts 0 dag dag0 env env0 ρ dagF occF
                  hBF (by simp [hLen]) hWf hWfF hExt0F hOcc hEnv hLt
                  with ⟨_, _, hEnv0, _⟩
                have hEnv0' : EnvMatches env0 (bindValList dsts ys ρ) (evalDag O dataEnv dagF ρT occF) := by
                  simpa [List.drop] using hEnv0
                exact InstsPrefix.effStep hValArgs hStep hLen
                  (ih dag0 dag2 env0 env2 (occ + 1) occ2 effs2 p'
                      (bindValList dsts ys ρ) stMid st1 tr2 dagF occF hRest
                      (by simp at hp; omega) hWf0 hWfF hExt1F hEnv0' hLt0 hEffRest)

/-! ## Polarity Inversion, Seeding, Facts, Edge Soundness & Target -> Source Simulation -/

theorem invCmpOp_truthiness {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (opT opS : PureOp) (xs : List Int) (vT vS : Int)
    (hInv : invCmpOp opT opS = true)
    (hT : evalPureOp O dataEnv opT xs = some vT)
    (hS : evalPureOp O dataEnv opS xs = some vS) :
    wordTrue vT = !(wordTrue vS) := by
  cases opT <;> cases opS <;> simp [invCmpOp] at hInv
  all_goals
    cases xs with
    | nil => simp [evalPureOp] at hT
    | cons x rest =>
      cases rest with
      | nil =>
        simp [evalPureOp] at hT hS
        try (subst hT; subst hS; split <;> (try split) <;> first | exact rfl | simp_all)
      | cons y rest2 =>
        cases rest2 with
        | cons _ _ => simp [evalPureOp] at hT
        | nil =>
          simp [evalPureOp] at hT hS
          try (subst hT; subst hS; split <;> (try split) <;> first | exact rfl | (exfalso; omega) | simp_all)

theorem eq0_truthiness {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (x v : Int) (h : evalPureOp O dataEnv .eq0 [x] = some v) :
    wordTrue v = !(wordTrue x) := by
  simp [evalPureOp] at h
  subst h
  by_cases hc : i64Word x = 0#64
  · simp [wordTrue, hc]; decide
  · have hne : (i64Word x != 0#64) = true := by simp [bne_iff_ne, hc]
    simp [wordTrue, hc, hne]; decide

theorem isPolarInverted_cases (dag : SymDag) (idT idS : DagId)
    (h : isPolarInverted dag idT idS = true) :
    dagKeyOf dag idT = some (.pureKey .eq0 [idS]) ∨
    dagKeyOf dag idS = some (.pureKey .eq0 [idT]) ∨
    ∃ opT opS args,
      dagKeyOf dag idT = some (.pureKey opT args) ∧
      dagKeyOf dag idS = some (.pureKey opS args) ∧
      invCmpOp opT opS = true := by
  unfold isPolarInverted at h
  simp only [Bool.or_eq_true] at h
  rcases h with (h1 | h2) | h3
  · cases hT : dagKeyOf dag idT with
    | none => simp [hT] at h1
    | some kT =>
      cases kT with
      | pureKey opT argsT =>
        cases opT with
        | eq0 =>
          cases argsT with
          | nil => simp [hT] at h1
          | cons x r =>
            cases r with
            | nil => simp [hT] at h1; left; simp [h1]
            | cons _ _ => simp [hT] at h1
        | _ => simp [hT] at h1
      | _ => simp [hT] at h1
  · cases hS : dagKeyOf dag idS with
    | none => simp [hS] at h2
    | some kS =>
      cases kS with
      | pureKey opS argsS =>
        cases opS with
        | eq0 =>
          cases argsS with
          | nil => simp [hS] at h2
          | cons x r =>
            cases r with
            | nil => simp [hS] at h2; right; left; simp [h2]
            | cons _ _ => simp [hS] at h2
        | _ => simp [hS] at h2
      | _ => simp [hS] at h2
  · cases hT : dagKeyOf dag idT with
    | none => simp [hT] at h3
    | some kT =>
      cases kT with
      | pureKey opT argsT =>
        cases hS : dagKeyOf dag idS with
        | none => simp [hT, hS] at h3
        | some kS =>
          cases kS with
          | pureKey opS argsS =>
            simp only [hT, hS, Bool.and_eq_true, beq_iff_eq] at h3
            rcases h3 with ⟨hInv, hArgsEq⟩
            subst hArgsEq
            right; right; exact ⟨opT, opS, argsT, rfl, rfl, hInv⟩
          | _ => simp [hT, hS] at h3
      | _ => simp [hT] at h3

theorem isPolarInverted_sound {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {dag dagF : SymDag} {ρT : ValEnv} {occF : OccRes} {idT idS : DagId} {xT xS : Int}
    (hWf : DagWf dag) (hWfF : DagWf dagF) (hExt : DagExtends dag dagF)
    (hPol : isPolarInverted dag idT idS = true)
    (hVT : evalDag O dataEnv dagF ρT occF idT = some xT)
    (hVS : evalDag O dataEnv dagF ρT occF idS = some xS) :
    wordTrue xT = !(wordTrue xS) := by
  have hLift : ∀ d k, dagKeyOf dag d = some k → dagKeyOf dagF d = some k := by
    intro d k hk
    unfold dagKeyOf at hk ⊢
    rw [hExt.2 d (hWf.1 d k hk)]; exact hk
  rcases isPolarInverted_cases dag idT idS hPol with h1 | h2 | ⟨opT, opS, args, hKT, hKS, hInvOp⟩
  · have hF := hLift idT (.pureKey .eq0 [idS]) h1
    rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF idT .eq0 [idS] hF] at hVT
    simp [mapMOpt, hVS] at hVT
    exact eq0_truthiness O dataEnv xS xT hVT
  · have hF := hLift idS (.pureKey .eq0 [idT]) h2
    rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF idS .eq0 [idT] hF] at hVS
    simp [mapMOpt, hVT] at hVS
    have hEq0 := eq0_truthiness O dataEnv xT xS hVS
    cases h : wordTrue xT <;> cases h' : wordTrue xS <;> simp_all
  · have hFT := hLift idT (.pureKey opT args) hKT
    have hFS := hLift idS (.pureKey opS args) hKS
    rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF idT opT args hFT] at hVT
    rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF idS opS args hFS] at hVS
    cases hm : mapMOpt (evalDag O dataEnv dagF ρT occF) args with
    | none => simp [hm] at hVT
    | some xs =>
      simp only [hm] at hVT hVS
      exact invCmpOp_truthiness O dataEnv opT opS xs xT xS hInvOp hVT hVS

def PairAgrees (ren : List (VarId × VarId)) (ρS ρT : ValEnv) : Prop :=
  ∀ vS vT, (vS, vT) ∈ ren → ∃ x, ρS vS = some x ∧ ρT vT = some x

def InvHolds (inv : List PathFact) (ρT : ValEnv) : Prop :=
  ∀ f, f ∈ inv → ∃ x, ρT f.varId = some x ∧ wordTrue x = f.factTruth

def FactIdxHolds (fidx : FactIdx) (valOf : DagId → Option Int) : Prop :=
  ∀ d b, NatTrie.lookup fidx d = some b → ∃ x, valOf d = some x ∧ wordTrue x = b

def FactIdxLt (fidx : FactIdx) (n : Nat) : Prop :=
  ∀ d b, NatTrie.lookup fidx d = some b → d < n

/-- Simulation state invariant between source block `(bS, ρS)` and target block `(bT, ρT)`. -/
def SimState (sfn tfn : RshFn) (ctx : ReshapeCtx) (bS : BlockId) (ρS : ValEnv)
    (bT : BlockId) (ρT : ValEnv) : Prop :=
  (∃ sblk, findBlock sfn.blocks bS = some sblk) ∧
  (∃ tblk, findBlock tfn.blocks bT = some tblk) ∧
  NatTrie.lookup ctx.origin bT = some bS ∧
  PairAgrees (match NatTrie.lookup ctx.ren bT with | some r => r | none => []) ρS ρT ∧
  InvHolds   (match NatTrie.lookup ctx.inv bT with | some iv => iv | none => []) ρT

theorem seedEnvs_sound {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (ρS ρT : ValEnv) (occ0 : OccRes) :
    ∀ (ren : List (VarId × VarId)) (dag dag1 : SymDag) (envS envS1 envT envT1 : SymEnv),
      seedEnvs ren dag envS envT = (dag1, envS1, envT1) →
      PairAgrees ren ρS ρT →
      DagWf dag →
      EnvMatches envS ρS (evalDag O dataEnv dag ρT occ0) →
      EnvMatches envT ρT (evalDag O dataEnv dag ρT occ0) →
      EnvLt envS dag.nextId →
      EnvLt envT dag.nextId →
      DagWf dag1 ∧ DagExtends dag dag1 ∧
      EnvMatches envS1 ρS (evalDag O dataEnv dag1 ρT occ0) ∧
      EnvMatches envT1 ρT (evalDag O dataEnv dag1 ρT occ0) ∧
      EnvLt envS1 dag1.nextId ∧ EnvLt envT1 dag1.nextId := by
  intro ren
  induction ren with
  | nil =>
    intro dag dag1 envS envS1 envT envT1 hSE _ hWf hES hET hLtS hLtT
    simp only [seedEnvs, Prod.mk.injEq] at hSE
    rcases hSE with ⟨rfl, rfl, rfl⟩
    exact ⟨hWf, dagExtends_refl dag, hES, hET, hLtS, hLtT⟩
  | cons p rest ih =>
    rcases p with ⟨vS, vT⟩
    intro dag dag1 envS envS1 envT envT1 hSE hAgree hWf hES hET hLtS hLtT
    rcases hAgree vS vT (List.mem_cons_self ..) with ⟨x, hRS, hRT⟩
    simp only [seedEnvs] at hSE
    cases hInt : dagIntern dag (.seed vT) with
    | mk d0 dag0 =>
      simp only [hInt] at hSE
      rcases dagIntern_wf dag (.seed vT) d0 dag0 hWf trivial hInt
        with ⟨hWf0, hExt0, hd0Lt, hKey0⟩
      have hVal0 : evalDag O dataEnv dag0 ρT occ0 d0 = some x := by
        rw [evalDag_seed O dataEnv dag0 ρT occ0 d0 vT hKey0, hRT]
      have hES0 : EnvMatches (NatTrie.insert envS vS d0) ρS (evalDag O dataEnv dag0 ρT occ0) := by
        intro u d hF
        by_cases huv : u = vS
        · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
          exact ⟨by rw [hRS, hVal0], by simp [hVal0]⟩
        · rw [NatTrie.lookup_insert_other envS u vS d0 huv] at hF
          exact envMatches_mono hWf hExt0 (occExtends_refl occ0) hES hLtS u d hF
      have hET0 : EnvMatches (NatTrie.insert envT vT d0) ρT (evalDag O dataEnv dag0 ρT occ0) := by
        intro u d hF
        by_cases huv : u = vT
        · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd
          exact ⟨by rw [hRT, hVal0], by simp [hVal0]⟩
        · rw [NatTrie.lookup_insert_other envT u vT d0 huv] at hF
          exact envMatches_mono hWf hExt0 (occExtends_refl occ0) hET hLtT u d hF
      have hLtS0 : EnvLt (NatTrie.insert envS vS d0) dag0.nextId := by
        intro u d hF
        by_cases huv : u = vS
        · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
        · rw [NatTrie.lookup_insert_other envS u vS d0 huv] at hF
          exact Nat.lt_of_lt_of_le (hLtS u d hF) hExt0.1
      have hLtT0 : EnvLt (NatTrie.insert envT vT d0) dag0.nextId := by
        intro u d hF
        by_cases huv : u = vT
        · subst huv; rw [NatTrie.lookup_insert_same] at hF; injection hF with hd; subst hd; exact hd0Lt
        · rw [NatTrie.lookup_insert_other envT u vT d0 huv] at hF
          exact Nat.lt_of_lt_of_le (hLtT u d hF) hExt0.1
      rcases ih dag0 dag1 (NatTrie.insert envS vS d0) envS1 (NatTrie.insert envT vT d0) envT1 hSE
        (fun a b hm => hAgree a b (List.mem_cons_of_mem _ hm)) hWf0 hES0 hET0 hLtS0 hLtT0
        with ⟨hWf1, hExt1, hES1, hET1, hLtS1, hLtT1⟩
      exact ⟨hWf1, dagExtends_trans hExt0 hExt1, hES1, hET1, hLtS1, hLtT1⟩

theorem buildFactIdx_sound (envT : SymEnv) (ρT : ValEnv) (valOf : DagId → Option Int)
    (hET : EnvMatches envT ρT valOf) :
    ∀ (inv : List PathFact) (acc fidx : FactIdx),
      InvHolds inv ρT →
      FactIdxHolds acc valOf →
      buildFactIdx envT inv acc = some fidx →
      FactIdxHolds fidx valOf := by
  intro inv
  induction inv with
  | nil => intro acc fidx _ hAcc hB; simp [buildFactIdx] at hB; subst hB; exact hAcc
  | cons f rest ih =>
    intro acc fidx hInv hAcc hB
    simp only [buildFactIdx] at hB
    cases hV : NatTrie.lookup envT f.varId with
    | none => simp [hV] at hB
    | some d =>
      simp only [hV] at hB
      rcases hInv f (List.mem_cons_self ..) with ⟨x, hRT, hBool⟩
      rcases hET f.varId d hV with ⟨hEq, _⟩
      have hValD : valOf d = some x := by rw [← hEq, hRT]
      cases hA : NatTrie.lookup acc d with
      | some b =>
        simp only [hA] at hB
        split at hB
        · exact ih acc fidx (fun g hg => hInv g (List.mem_cons_of_mem _ hg)) hAcc hB
        · cases hB
      | none =>
        simp only [hA] at hB
        have hAcc1 : FactIdxHolds (NatTrie.insert acc d f.factTruth) valOf := by
          intro d' b' hF
          by_cases hd : d' = d
          · subst hd; rw [NatTrie.lookup_insert_same] at hF; injection hF with hb; subst hb
            exact ⟨x, hValD, hBool⟩
          · rw [NatTrie.lookup_insert_other acc d' d f.factTruth hd] at hF
            exact hAcc d' b' hF
        exact ih (NatTrie.insert acc d f.factTruth) fidx
          (fun g hg => hInv g (List.mem_cons_of_mem _ hg)) hAcc1 hB

theorem buildFactIdx_lt (envT : SymEnv) (n : Nat) (hLt : EnvLt envT n) :
    ∀ inv acc fidx,
      FactIdxLt acc n →
      buildFactIdx envT inv acc = some fidx →
      FactIdxLt fidx n := by
  intro inv
  induction inv with
  | nil => intro acc fidx hA hB; simp [buildFactIdx] at hB; subst hB; exact hA
  | cons f rest ih =>
    intro acc fidx hA hB
    simp only [buildFactIdx] at hB
    cases hV : NatTrie.lookup envT f.varId with
    | none => simp [hV] at hB
    | some d =>
      simp only [hV] at hB
      cases hOld : NatTrie.lookup acc d with
      | some b =>
        simp only [hOld] at hB
        split at hB
        · exact ih acc fidx hA hB
        · cases hB
      | none =>
        simp only [hOld] at hB
        refine ih (NatTrie.insert acc d f.factTruth) fidx ?_ hB
        intro d' b' hF
        by_cases hd : d' = d
        · rw [hd]; exact hLt f.varId d hV
        · rw [NatTrie.lookup_insert_other acc d' d f.factTruth hd] at hF; exact hA d' b' hF

theorem factIdxHolds_mono {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {fidx : FactIdx} {ρT : ValEnv} {dag0 dag1 : SymDag} {occ0 occ1 : OccRes}
    (hWf0 : DagWf dag0) (hExtD : DagExtends dag0 dag1) (hExtO : OccExtends occ0 occ1)
    (hF : FactIdxHolds fidx (evalDag O dataEnv dag0 ρT occ0))
    (hLt : FactIdxLt fidx dag0.nextId) :
    FactIdxHolds fidx (evalDag O dataEnv dag1 ρT occ1) := by
  intro d b hFind
  rcases hF d b hFind with ⟨x, hx, hBool⟩
  have h1 : evalDag O dataEnv dag1 ρT occ0 d = some x := by
    rw [evalDag_dagExtends O dataEnv dag0 dag1 ρT occ0 hWf0 hExtD d (hLt d b hFind)]; exact hx
  exact ⟨x, evalDag_occExtends O dataEnv dag1 ρT occ0 occ1 hExtO d x h1, hBool⟩

theorem factKnown_sound {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {dag dagF : SymDag} {ρT : ValEnv} {occF : OccRes} {fidx : FactIdx} {d : DagId} {wantTrue : Bool}
    (hWf : DagWf dag) (hWfF : DagWf dagF) (hExt : DagExtends dag dagF)
    (hFidx : FactIdxHolds fidx (evalDag O dataEnv dagF ρT occF))
    (hKnown : factKnown dag fidx d wantTrue = true) :
    ∃ x, evalDag O dataEnv dagF ρT occF d = some x ∧ wordTrue x = wantTrue := by
  unfold factKnown at hKnown
  cases hA : NatTrie.lookup fidx d with
  | some b =>
    simp [hA] at hKnown; subst hKnown
    exact hFidx d b hA
  | none =>
    simp only [hA] at hKnown
    cases hK : dagKeyOf dag d with
    | none => simp [hK] at hKnown
    | some k =>
      cases k with
      | seed _ => simp [hK] at hKnown
      | occProj _ _ => simp [hK] at hKnown
      | pureKey op args =>
        cases op with
        | constI64 c =>
          cases args with
          | nil =>
            simp only [hK, beq_iff_eq] at hKnown
            have hKF : dagKeyOf dagF d = some (.pureKey (.constI64 c) []) := by
              unfold dagKeyOf at hK ⊢; rw [hExt.2 d (hWf.1 d _ hK)]; exact hK
            rw [evalDag_pureKey O dataEnv dagF ρT occF hWfF d (.constI64 c) [] hKF]
            exact ⟨(i64Word c).toInt, rfl, by rw [wordTrue_i64Word_toInt, hKnown]⟩
          | cons _ _ => simp [hK] at hKnown
        | _ => simp [hK] at hKnown

theorem checkRenBindings_sound (envS envT : SymEnv) (ρS ρT : ValEnv) (valOf : DagId → Option Int)
    (hS : EnvMatches envS ρS valOf) (hT : EnvMatches envT ρT valOf)
    (ren : List (VarId × VarId)) (hOk : checkRenBindings envS envT ren = true) :
    PairAgrees ren ρS ρT := by
  induction ren with
  | nil => intro _ _ h; cases h
  | cons p rest ih =>
    rcases p with ⟨vs0, vt0⟩
    simp only [checkRenBindings] at hOk
    cases h1 : NatTrie.lookup envS vs0 with
    | none => simp [h1] at hOk
    | some idS =>
      cases h2 : NatTrie.lookup envT vt0 with
      | none => simp [h1, h2] at hOk
      | some idT =>
        simp only [h1, h2, Bool.and_eq_true, beq_iff_eq] at hOk
        rcases hOk with ⟨hEq, hRest⟩
        intro vS vT hMem
        cases hMem with
        | head =>
          subst hEq
          rcases hS vs0 idS h1 with ⟨hRS, hNe⟩
          rcases hT vt0 idS h2 with ⟨hRT, _⟩
          cases hv : valOf idS with
          | none => exact absurd hv hNe
          | some x => exact ⟨x, by rw [hRS, hv], by rw [hRT, hv]⟩
        | tail _ hIn => exact ih hRest vS vT hIn

theorem checkInvEntailed_sound {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {dag dagF : SymDag} {envT : SymEnv} {ρT ρT0 : ValEnv} {occF : OccRes} {fidx : FactIdx}
    (hWf : DagWf dag) (hWfF : DagWf dagF) (hExt : DagExtends dag dagF)
    (hET : EnvMatches envT ρT (evalDag O dataEnv dagF ρT0 occF))
    (hFidx : FactIdxHolds fidx (evalDag O dataEnv dagF ρT0 occF)) :
    ∀ inv, checkInvEntailed dag envT fidx inv = true → InvHolds inv ρT := by
  intro inv
  induction inv with
  | nil => intro _ _ hm; cases hm
  | cons f rest ih =>
    intro hOk
    simp only [checkInvEntailed] at hOk
    cases hF : NatTrie.lookup envT f.varId with
    | none => simp [hF] at hOk
    | some d =>
      simp only [hF, Bool.and_eq_true] at hOk
      rcases hOk with ⟨hK, hRest⟩
      rcases factKnown_sound hWf hWfF hExt hFidx hK with ⟨x, hVal, hBool⟩
      rcases hET f.varId d hF with ⟨hEq, _⟩
      intro g hg
      cases hg with
      | head => exact ⟨x, by rw [hEq, hVal], hBool⟩
      | tail _ hin => exact ih hRest g hin

/-- Soundness of `checkReshapeEdge` for `.stay` (works for BOTH Target->Source and Source->Target!). -/
theorem checkReshapeEdge_stay_sound {σ Trace : Type} {O : RshOracle σ Trace}
    {dataEnv : List RshDataEntry} {sfn tfn : RshFn} {wit : FnReshapeWitness}
    {dag dagF : SymDag} {bS tSucc : BlockId} {tArgs : List VarId}
    {envS envT : SymEnv} {ρS ρT ρT0 : ValEnv} {occF : OccRes} {fidx : FactIdx}
    (hWf : DagWf dag) (hWfF : DagWf dagF) (hExt : DagExtends dag dagF)
    (hEdge : checkReshapeEdge (mkReshapeCtx sfn tfn wit) dag (.stay bS) tSucc tArgs envS envT fidx = true)
    (hSEx : ∃ sblk, findBlock sfn.blocks bS = some sblk)
    (hES : EnvMatches envS ρS (evalDag O dataEnv dagF ρT0 occF))
    (hET : EnvMatches envT ρT (evalDag O dataEnv dagF ρT0 occF))
    (hFidx : FactIdxHolds fidx (evalDag O dataEnv dagF ρT0 occF)) :
    ∃ tblkSucc xsT,
      findBlock tfn.blocks tSucc = some tblkSucc ∧
      evalValArgs ρT tArgs = some xsT ∧
      xsT.length = tblkSucc.params.length ∧
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS tSucc (bindValList tblkSucc.params xsT ρT) := by
  unfold checkReshapeEdge at hEdge
  simp only [mkReshapeCtx, lookup_buildBlockMap] at hEdge
  cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
  | none => simp [hOrig] at hEdge
  | some origT =>
    cases hFindT : findBlock tfn.blocks tSucc with
    | none => simp [hOrig, hFindT] at hEdge
    | some tblkSucc =>
      cases hTIds : evalVarIds envT tArgs with
      | none => simp [hOrig, hFindT, hTIds] at hEdge
      | some tArgIds =>
        simp only [hOrig, hFindT, hTIds] at hEdge
        split at hEdge
        · cases hEdge
        · rename_i hLenT
          have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
          simp only [Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdge
          rcases hEdge with ⟨hOrigEq, hRenOk, hInvOk⟩
          subst hOrigEq
          rcases evalVarIds_matches envT ρT _ hET tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
          have hIdLen : tblkSucc.params.length = tArgIds.length := by
            rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
          have hXsLen : xsT.length = tblkSucc.params.length := by
            rw [mapMOpt_length _ tArgIds xsT hMapT, ← hIdLen]
          have hETPost := envMatches_bindSimParams envT ρT _ hET tblkSucc.params tArgIds xsT hIdLen hMapT
          exact ⟨tblkSucc, xsT, rfl, hEvalT, hXsLen,
                 ⟨hSEx, ⟨tblkSucc, hFindT⟩, hOrig,
                  checkRenBindings_sound envS _ ρS _ _ hES hETPost _ hRenOk,
                  checkInvEntailed_sound hWf hWfF hExt hETPost hFidx _ hInvOk⟩⟩

/-- Soundness of `checkReshapeEdge` for `.step` (proves BOTH target and source edges succeed!). -/
theorem checkReshapeEdge_step_sound {σ Trace : Type} {O : RshOracle σ Trace}
    {dataEnv : List RshDataEntry} {sfn tfn : RshFn} {wit : FnReshapeWitness}
    {dag dagF : SymDag} {sSucc tSucc : BlockId} {sArgs tArgs : List VarId}
    {envS envT : SymEnv} {ρS ρT ρT0 : ValEnv} {occF : OccRes} {fidx : FactIdx}
    (hWf : DagWf dag) (hWfF : DagWf dagF) (hExt : DagExtends dag dagF)
    (hEdge : checkReshapeEdge (mkReshapeCtx sfn tfn wit) dag (.step sSucc sArgs) tSucc tArgs envS envT fidx = true)
    (hES : EnvMatches envS ρS (evalDag O dataEnv dagF ρT0 occF))
    (hET : EnvMatches envT ρT (evalDag O dataEnv dagF ρT0 occF))
    (hFidx : FactIdxHolds fidx (evalDag O dataEnv dagF ρT0 occF)) :
    ∃ sblkSucc xsS tblkSucc xsT,
      findBlock sfn.blocks sSucc = some sblkSucc ∧
      evalValArgs ρS sArgs = some xsS ∧
      xsS.length = sblkSucc.params.length ∧
      findBlock tfn.blocks tSucc = some tblkSucc ∧
      evalValArgs ρT tArgs = some xsT ∧
      xsT.length = tblkSucc.params.length ∧
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) sSucc (bindValList sblkSucc.params xsS ρS)
                   tSucc (bindValList tblkSucc.params xsT ρT) := by
  unfold checkReshapeEdge at hEdge
  simp only [mkReshapeCtx, lookup_buildBlockMap] at hEdge
  cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
  | none => simp [hOrig] at hEdge
  | some origT =>
    cases hFindT : findBlock tfn.blocks tSucc with
    | none => simp [hOrig, hFindT] at hEdge
    | some tblkSucc =>
      cases hTIds : evalVarIds envT tArgs with
      | none => simp [hOrig, hFindT, hTIds] at hEdge
      | some tArgIds =>
        simp only [hOrig, hFindT, hTIds] at hEdge
        split at hEdge
        · cases hEdge
        · rename_i hLenT
          have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
          cases hFindS : findBlock sfn.blocks sSucc with
          | none => simp [hFindS] at hEdge
          | some sblkSucc =>
            cases hSIds : evalVarIds envS sArgs with
            | none => simp [hFindS, hSIds] at hEdge
            | some sArgIds =>
              simp only [hFindS, hSIds, Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdge
              rcases hEdge with ⟨hOrigEq, hSLen, hRenOk, hInvOk⟩
              subst hOrigEq
              rcases evalVarIds_matches envT ρT _ hET tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
              rcases evalVarIds_matches envS ρS _ hES sArgs sArgIds hSIds with ⟨xsS, hEvalS, hMapS⟩
              have hTIdLen : tblkSucc.params.length = tArgIds.length := by
                rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
              have hSIdLen : sblkSucc.params.length = sArgIds.length := by
                rw [← hSLen, evalVarIds_length envS sArgs sArgIds hSIds]
              have hXsTLen : xsT.length = tblkSucc.params.length := by
                rw [mapMOpt_length _ tArgIds xsT hMapT, ← hTIdLen]
              have hXsSLen : xsS.length = sblkSucc.params.length := by
                rw [mapMOpt_length _ sArgIds xsS hMapS, ← hSIdLen]
              have hETPost := envMatches_bindSimParams envT ρT _ hET tblkSucc.params tArgIds xsT hTIdLen hMapT
              have hESPost := envMatches_bindSimParams envS ρS _ hES sblkSucc.params sArgIds xsS hSIdLen hMapS
              exact ⟨sblkSucc, xsS, tblkSucc, xsT, rfl, hEvalS, hXsSLen, rfl, hEvalT, hXsTLen,
                     ⟨⟨sblkSucc, hFindS⟩, ⟨tblkSucc, hFindT⟩, hOrig,
                      checkRenBindings_sound _ _ _ _ _ hESPost hETPost _ hRenOk,
                      checkInvEntailed_sound hWf hWfF hExt hETPost hFidx _ hInvOk⟩⟩

theorem checkTargetBlocks_mem (ctx : ReshapeCtx) (maxThread : Nat) (blks : List RshBlock)
    (hAll : checkTargetBlocks ctx maxThread blks = true) (b : RshBlock) (hMem : b ∈ blks) :
    checkTargetBlock ctx maxThread b = true := by
  induction blks with
  | nil => cases hMem
  | cons b0 rest ih =>
    simp only [checkTargetBlocks, Bool.and_eq_true] at hAll
    cases hMem with
    | head => exact hAll.1
    | tail _ hIn => exact ih hAll.2 hIn

/-- Target -> Source `matchProgress` soundness with explicit hop bound `1 <= kS <= fuel`. -/
theorem matchProgress_target_to_source {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness) (ρT0 : ValEnv) :
    ∀ (fuel : Nat) (bS : BlockId) (visited : NatTrie Bool)
      (dag : SymDag) (envS : SymEnv) (occ : Nat)
      (envT : SymEnv) (remEffsT : List EffEvent) (termT : RshTerm) (fidx : FactIdx)
      (ρS ρT : ValEnv) (st0 stF : σ) (tr : List Trace) (occRes : OccRes),
      matchProgress (mkReshapeCtx sfn tfn wit) fuel bS visited dag envS occ envT remEffsT termT fidx = true →
      DagWf dag →
      EnvMatches envS ρS (evalDag O dataEnv dag ρT0 occRes) →
      EnvMatches envT ρT (evalDag O dataEnv dag ρT0 occRes) →
      EnvLt envS dag.nextId →
      EnvLt envT dag.nextId →
      FactIdxHolds fidx (evalDag O dataEnv dag ρT0 occRes) →
      FactIdxLt fidx dag.nextId →
      (∀ ev ∈ remEffsT, ∀ a ∈ ev.argIds, a < dag.nextId) →
      EffLogMatches O (evalDag O dataEnv dag ρT0 occRes) occRes occ remEffsT st0 stF tr →
      match termT with
      | .ret valsT =>
        ∀ xsT, evalValArgs ρT valsT = some xsT →
          ∃ nS, 1 ≤ nS ∧ nS ≤ fuel ∧ EvalSteps O dataEnv sfn nS bS ρS st0 (.ret xsT) stF tr
      | .trap kT payT =>
        ∀ optX,
          (match payT with | none => optX = none | some vT => ∃ x, ρT vT = some x ∧ optX = some x) →
          ∃ nS, 1 ≤ nS ∧ nS ≤ fuel ∧ EvalSteps O dataEnv sfn nS bS ρS st0 (.trap kT optX) stF tr
      | .tailcall aT fT argsT =>
        ∀ xsT, evalValArgs ρT argsT = some xsT →
          ∃ nS, 1 ≤ nS ∧ nS ≤ fuel ∧ EvalSteps O dataEnv sfn nS bS ρS st0 (.tailcall aT fT xsT) stF tr
      | .jmp tSucc tArgs =>
        ∀ tblkSucc xsT,
          findBlock tfn.blocks tSucc = some tblkSucc →
          evalValArgs ρT tArgs = some xsT →
          ∃ kS bS' ρS',
            1 ≤ kS ∧ kS ≤ fuel ∧
            BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr ∧
            SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' tSucc (bindValList tblkSucc.params xsT ρT)
      | .br cT tB tA fB fA =>
        ∀ cv tblkSucc xsT,
          ρT cT = some cv →
          findBlock tfn.blocks (if wordTrue cv then tB else fB) = some tblkSucc →
          evalValArgs ρT (if wordTrue cv then tA else fA) = some xsT →
          ∃ kS bS' ρS',
            1 ≤ kS ∧ kS ≤ fuel ∧
            BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr ∧
            SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT) := by
  intro fuel
  induction fuel with
  | zero => intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h; simp [matchProgress] at h
  | succ fuel ih =>
    intro bS visited dag envS occ envT remEffsT termT fidx ρS ρT st0 stF tr occRes
          hMP hWf hES hET hLtS hLtT hFidx hFidxLt hEffLt hEff
    unfold matchProgress at hMP
    cases hVis : NatTrie.lookup visited bS with
    | some _ => simp [hVis] at hMP
    | none =>
      simp only [hVis, mkReshapeCtx, lookup_buildBlockMap] at hMP
      cases hFindS : findBlock sfn.blocks bS with
      | none => simp [hFindS] at hMP
      | some sblk =>
        cases hSymS : symExecInsts false sblk.insts dag envS occ with
        | none => simp [hFindS, hSymS] at hMP
        | some quad =>
          rcases quad with ⟨dag1, envS1, effsS1, occ1⟩
          cases hStrip : stripEffPrefix effsS1 remEffsT with
          | none => simp [hFindS, hSymS, hStrip] at hMP
          | some remAfter =>
            simp only [hFindS, hSymS, hStrip] at hMP
            have hRemEq := stripEffPrefix_sound effsS1 remEffsT remAfter hStrip
            rw [hRemEq] at hEff hEffLt
            rcases effLogMatches_split occ effsS1 remAfter st0 stF tr hEff with ⟨stMid, tr1, tr2, hEffPref, hEffTail, rfl⟩
            rcases symExecInsts_wf false sblk.insts dag dag1 envS envS1 occ occ1 effsS1 hSymS hWf hLtS
              with ⟨hWf1, hExt1, hLtS1, hOcc1, _, _⟩
            have hPrefLt : ∀ ev ∈ effsS1, ∀ a ∈ ev.argIds, a < dag.nextId :=
              fun ev hm => hEffLt ev (List.mem_append_left _ hm)
            have hTailLt0 : ∀ ev ∈ remAfter, ∀ a ∈ ev.argIds, a < dag.nextId :=
              fun ev hm => hEffLt ev (List.mem_append_right _ hm)
            have hES_1 : EnvMatches envS ρS (evalDag O dataEnv dag1 ρT0 occRes) :=
              envMatches_mono hWf hExt1 (occExtends_refl occRes) hES hLtS
            have hEffPref1 := effLogMatches_mono hWf hExt1 (occExtends_refl occRes) occ effsS1 st0 stMid tr1 hEffPref hPrefLt
            rcases symExecInsts_replay O dataEnv ρT0 false sblk.insts dag dag1 envS envS1 occ occ1 effsS1
              ρS st0 stMid tr1 dag1 occRes hSymS hWf hWf1 (dagExtends_refl dag1) hES_1 hLtS hEffPref1
              with ⟨ρS1, hExecS, hES1⟩
            have hET1 : EnvMatches envT ρT (evalDag O dataEnv dag1 ρT0 occRes) :=
              envMatches_mono hWf hExt1 (occExtends_refl occRes) hET hLtT
            have hLtT1 : EnvLt envT dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtT v d hF) hExt1.1
            have hFidx1 : FactIdxHolds fidx (evalDag O dataEnv dag1 ρT0 occRes) :=
              factIdxHolds_mono hWf hExt1 (occExtends_refl occRes) hFidx hFidxLt
            have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt d b hF) hExt1.1
            have hTailLt1 : ∀ ev ∈ remAfter, ∀ a ∈ ev.argIds, a < dag1.nextId :=
              fun ev hm a ha => Nat.lt_of_lt_of_le (hTailLt0 ev hm a ha) hExt1.1
            have hEffTail1 : EffLogMatches O (evalDag O dataEnv dag1 ρT0 occRes) occRes occ1 remAfter stMid stF tr2 := by
              rw [hOcc1]
              exact effLogMatches_mono hWf hExt1 (occExtends_refl occRes) _ remAfter stMid stF tr2 hEffTail hTailLt0
            have hThread := fun (sSucc : BlockId) (sArgs : List VarId) (sblk2 : RshBlock) (sArgIds : List DagId)
                (xsS : List Int)
                (hIds2 : evalVarIds envS1 sArgs = some sArgIds)
                (hMap2 : mapMOpt (evalDag O dataEnv dag1 ρT0 occRes) sArgIds = some xsS)
                (hLen2 : sArgs.length = sblk2.params.length)
                (hNextMP : matchProgress (mkReshapeCtx sfn tfn wit) fuel sSucc (NatTrie.insert visited bS true) dag1
                             (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx = true) => by
              have hIdLen : sblk2.params.length = sArgIds.length := by
                rw [← hLen2, evalVarIds_length envS1 sArgs sArgIds hIds2]
              have hES2 := envMatches_bindSimParams envS1 ρS1 _ hES1 sblk2.params sArgIds xsS hIdLen hMap2
              have hLtS2 := bindSimParams_lt envS1 dag1.nextId hLtS1 sblk2.params sArgIds
                (evalVarIds_lt envS1 dag1.nextId hLtS1 sArgs sArgIds hIds2)
              exact ih sSucc (NatTrie.insert visited bS true) dag1 (bindSimParams sblk2.params sArgIds envS1) occ1
                envT remAfter termT fidx (bindValList sblk2.params xsS ρS1) ρT stMid stF tr2 occRes
                hNextMP hWf1 hES2 hET1 hLtS2 hLtT1 hFidx1 hFidxLt1 hTailLt1 hEffTail1
            cases hTermS : sblk.term with
            | ret valsS =>
              cases termT with
              | ret valsT =>
                simp only [hTermS, Bool.and_eq_true] at hMP
                rcases hMP with ⟨hEmpty, hEvalBoth⟩
                have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                subst hRemNil; rcases hEffTail1 with ⟨rfl, rfl⟩
                intro xsT hXT
                cases hDS : evalVarIds envS1 valsS with
                | none => simp [hDS] at hEvalBoth
                | some dsS =>
                  cases hDT : evalVarIds envT valsT with
                  | none => simp [hDS, hDT] at hEvalBoth
                  | some dsT =>
                    simp [hDS, hDT] at hEvalBoth; subst hEvalBoth
                    rcases evalVarIds_matches envS1 ρS1 _ hES1 valsS dsS hDS with ⟨xsS, hXS, hMapS⟩
                    rcases evalVarIds_matches envT ρT _ hET1 valsT dsS hDT with ⟨xsT', hXT', hMapT⟩
                    rw [hXT] at hXT'; injection hXT' with hxT; subst hxT
                    rw [hMapS] at hMapT; injection hMapT with hEq; subst hEq
                    exact ⟨1, Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                           EvalSteps.one (by simp [stepBlock, hFindS, hExecS, hTermS, hXS])⟩
              | _ => simp [hTermS] at hMP
            | trap kS payS =>
              cases termT with
              | trap kT payT =>
                simp only [hTermS, Bool.and_eq_true] at hMP
                rcases hMP with ⟨⟨hEmpty, hKEq⟩, hPay⟩
                have hK : kS = kT := eq_of_beq hKEq; subst hK
                have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                subst hRemNil; rcases hEffTail1 with ⟨rfl, rfl⟩
                intro optX hOpt
                cases payS with
                | none =>
                  cases payT with
                  | none =>
                    subst hOpt
                    exact ⟨1, Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                           EvalSteps.one (by simp [stepBlock, hFindS, hExecS, hTermS])⟩
                  | some _ => simp at hPay
                | some vS =>
                  cases payT with
                  | none => simp at hPay
                  | some vT =>
                    rcases hOpt with ⟨xT, hRTv, rfl⟩
                    cases hDS : NatTrie.lookup envS1 vS with
                    | none => simp [hDS] at hPay
                    | some dS =>
                      cases hDT : NatTrie.lookup envT vT with
                      | none => simp [hDS, hDT] at hPay
                      | some dT =>
                        simp [hDS, hDT] at hPay; subst hPay
                        rcases hES1 vS dS hDS with ⟨hRSv, _⟩
                        rcases hET1 vT dS hDT with ⟨hRTv', _⟩
                        have hEqX : ρS1 vS = some xT := by rw [hRSv, ← hRTv', hRTv]
                        exact ⟨1, Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                               EvalSteps.one (by simp [stepBlock, hFindS, hExecS, hTermS, hEqX])⟩
              | _ => simp [hTermS] at hMP
            | tailcall aS fS argsS =>
              cases termT with
              | tailcall aT fT argsT =>
                simp only [hTermS, Bool.and_eq_true] at hMP
                rcases hMP with ⟨⟨⟨hEmpty, hAEq⟩, hFEq⟩, hArgsBoth⟩
                have hA : aS = aT := eq_of_beq hAEq; subst hA
                have hF : fS = fT := eq_of_beq hFEq; subst hF
                have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                subst hRemNil; rcases hEffTail1 with ⟨rfl, rfl⟩
                intro xsT hXT
                cases hDS : evalVarIds envS1 argsS with
                | none => simp [hDS] at hArgsBoth
                | some dsS =>
                  cases hDT : evalVarIds envT argsT with
                  | none => simp [hDS, hDT] at hArgsBoth
                  | some dsT =>
                    simp [hDS, hDT] at hArgsBoth; subst hArgsBoth
                    rcases evalVarIds_matches envS1 ρS1 _ hES1 argsS dsS hDS with ⟨xsS, hXS, hMapS⟩
                    rcases evalVarIds_matches envT ρT _ hET1 argsT dsS hDT with ⟨xsT', hXT', hMapT⟩
                    rw [hXT] at hXT'; injection hXT' with hxT; subst hxT
                    rw [hMapS] at hMapT; injection hMapT with hEq; subst hEq
                    exact ⟨1, Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                           EvalSteps.one (by simp [stepBlock, hFindS, hExecS, hTermS, hXS])⟩
              | _ => simp [hTermS] at hMP
            | jmp sSucc sArgs =>
              cases termT with
              | jmp tSucc tArgs =>
                simp only [hTermS] at hMP
                split at hMP
                · simp only [Bool.and_eq_true] at hMP
                  rcases hMP with ⟨hEmpty, hEdgeOk⟩
                  have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                  subst hRemNil; rcases hEffTail1 with ⟨rfl, rfl⟩
                  intro tblkSucc xsT hFindT hEvalT
                  rcases checkReshapeEdge_step_sound hWf1 hWf1 (dagExtends_refl dag1) hEdgeOk hES1 hET1 hFidx1
                    with ⟨sblkSucc, xsS, tblkSucc', xsT', hFindS2, hEvalS2, hLenS2, hFindT', hEvalT', _, hSim⟩
                  rw [hFindT] at hFindT'; injection hFindT' with htb; subst htb
                  rw [hEvalT] at hEvalT'; injection hEvalT' with hxt; subst hxt
                  have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                      some (.next sSucc (bindValList sblkSucc.params xsS ρS1) stF tr1) := by
                    simp [stepBlock, hFindS, hExecS, hTermS, hFindS2, hEvalS2, hLenS2]
                  exact ⟨1, sSucc, bindValList sblkSucc.params xsS ρS1,
                         Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                         by simpa using BlockPath.step hStepS BlockPath.zero, hSim⟩
                · cases hFind2 : findBlock sfn.blocks sSucc with
                  | none => simp [hFind2] at hMP
                  | some sblk2 =>
                    cases hIds2 : evalVarIds envS1 sArgs with
                    | none => simp [hFind2, hIds2] at hMP
                    | some sArgIds =>
                      simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                      rcases hMP with ⟨hLen2, hNextMP⟩
                      rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                      have hXsLen : xsS.length = sblk2.params.length := by
                        rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                      have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                          some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                      have hRec := hThread sSucc sArgs sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP
                      intro tblkSucc xsT hFindT hEvalT
                      rcases hRec tblkSucc xsT hFindT hEvalT with ⟨kS, bS', ρS', hGe, hLe, hPath, hSim⟩
                      exact ⟨kS + 1, bS', ρS', Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe,
                             BlockPath.step hStepS hPath, hSim⟩
              | _ =>
                simp only [hTermS] at hMP
                cases hFind2 : findBlock sfn.blocks sSucc with
                | none => simp [hFind2] at hMP
                | some sblk2 =>
                  cases hIds2 : evalVarIds envS1 sArgs with
                  | none => simp [hFind2, hIds2] at hMP
                  | some sArgIds =>
                    simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                    rcases hMP with ⟨hLen2, hNextMP⟩
                    rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                    have hXsLen : xsS.length = sblk2.params.length := by
                      rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                    have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                        some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                      simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                    have hRec := hThread sSucc sArgs sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP
                    first
                    | (intro xsT hXT; rcases hRec xsT hXT with ⟨nS, _, hLe, hEv⟩
                       exact ⟨nS + 1, Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe, EvalSteps.more hStepS hEv⟩)
                    | (intro cv tblkSucc xsT hCv hFT hET2
                       rcases hRec cv tblkSucc xsT hCv hFT hET2 with ⟨kS, bS', ρS', _, hLe, hPath, hSim⟩
                       exact ⟨kS + 1, bS', ρS', Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe,
                              BlockPath.step hStepS hPath, hSim⟩)
            | br cS tS tAS fS fAS =>
              cases termT with
              | br cT tB tA fB fA =>
                simp only [hTermS] at hMP
                cases hDS : NatTrie.lookup envS1 cS with
                | none => simp [hDS] at hMP
                | some dS =>
                  cases hDT : NatTrie.lookup envT cT with
                  | none => simp [hDS, hDT] at hMP
                  | some dT =>
                    simp only [hDS, hDT] at hMP
                    split at hMP
                    · cases hMP
                    · rename_i hNotNonEmpty
                      have hRemNil : remAfter = [] := List.isEmpty_iff.mp (by simpa using hNotNonEmpty)
                      subst hRemNil; rcases hEffTail1 with ⟨rfl, rfl⟩
                      intro cv tblkSucc xsT hCv hFT hEvalT
                      rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                      have hValT : evalDag O dataEnv dag1 ρT0 occRes dT = some cv := by rw [← hEqT, hCv]
                      rcases hES1 cS dS hDS with ⟨hEqS, hNeS⟩
                      cases hValS : evalDag O dataEnv dag1 ρT0 occRes dS with
                      | none => exact absurd hValS hNeS
                      | some cs =>
                        have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                        have hFidxExt : ∀ b : Bool, wordTrue cv = b →
                            FactIdxHolds (NatTrie.insert fidx dT b) (evalDag O dataEnv dag1 ρT0 occRes) := by
                          intro b hb d' b' hF
                          by_cases hd : d' = dT
                          · subst hd; rw [NatTrie.lookup_insert_same] at hF; injection hF with hb'; subst hb'
                            exact ⟨cv, hValT, hb⟩
                          · rw [NatTrie.lookup_insert_other fidx d' dT b hd] at hF; exact hFidx1 d' b' hF
                        split at hMP
                        · rename_i hEqD
                          have hDEq : dT = dS := eq_of_beq hEqD; subst hDEq
                          rw [hValT] at hValS; injection hValS with hcs; subst hcs
                          simp only [Bool.and_eq_true] at hMP
                          rcases hMP with ⟨hTrueE, hFalseE⟩
                          cases hCond : wordTrue cv with
                          | true =>
                            simp only [hCond, ↓reduceIte] at hFT hEvalT ⊢
                            rcases checkReshapeEdge_step_sound hWf1 hWf1 (dagExtends_refl dag1) hTrueE hES1 hET1 (hFidxExt true hCond)
                              with ⟨sblkSucc, xsS, tblkSucc', xsT', hFindS2, hEvalS2, hLenS2, hFindT', hEvalT', _, hSim⟩
                            rw [hFT] at hFindT'; injection hFindT' with htb; subst htb
                            rw [hEvalT] at hEvalT'; injection hEvalT' with hxt; subst hxt
                            have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                                some (.next tS (bindValList sblkSucc.params xsS ρS1) stF tr1) := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hCond, hFindS2, hEvalS2, hLenS2]
                            exact ⟨1, tS, bindValList sblkSucc.params xsS ρS1,
                                   Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                                   by simpa using BlockPath.step hStepS BlockPath.zero, hSim⟩
                          | false =>
                            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hFT hEvalT ⊢
                            rcases checkReshapeEdge_step_sound hWf1 hWf1 (dagExtends_refl dag1) hFalseE hES1 hET1 (hFidxExt false hCond)
                              with ⟨sblkSucc, xsS, tblkSucc', xsT', hFindS2, hEvalS2, hLenS2, hFindT', hEvalT', _, hSim⟩
                            rw [hFT] at hFindT'; injection hFindT' with htb; subst htb
                            rw [hEvalT] at hEvalT'; injection hEvalT' with hxt; subst hxt
                            have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                                some (.next fS (bindValList sblkSucc.params xsS ρS1) stF tr1) := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hCond, hFindS2, hEvalS2, hLenS2]
                            exact ⟨1, fS, bindValList sblkSucc.params xsS ρS1,
                                   Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                                   by simpa using BlockPath.step hStepS BlockPath.zero, hSim⟩
                        · split at hMP
                          · rename_i hPol
                            have hInvBool := isPolarInverted_sound hWf1 hWf1 (dagExtends_refl dag1) hPol hValT hValS
                            simp only [Bool.and_eq_true] at hMP
                            rcases hMP with ⟨hTrueE, hFalseE⟩
                            cases hCond : wordTrue cv with
                            | true =>
                              have hCondS : wordTrue cs = false := by cases hcs : wordTrue cs <;> simp_all
                              simp only [hCond, ↓reduceIte] at hFT hEvalT ⊢
                              rcases checkReshapeEdge_step_sound hWf1 hWf1 (dagExtends_refl dag1) hTrueE hES1 hET1 (hFidxExt true hCond)
                                with ⟨sblkSucc, xsS, tblkSucc', xsT', hFindS2, hEvalS2, hLenS2, hFindT', hEvalT', _, hSim⟩
                              rw [hFT] at hFindT'; injection hFindT' with htb; subst htb
                              rw [hEvalT] at hEvalT'; injection hEvalT' with hxt; subst hxt
                              have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                                  some (.next fS (bindValList sblkSucc.params xsS ρS1) stF tr1) := by
                                simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hCondS, hFindS2, hEvalS2, hLenS2]
                              exact ⟨1, fS, bindValList sblkSucc.params xsS ρS1,
                                     Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                                     by simpa using BlockPath.step hStepS BlockPath.zero, hSim⟩
                            | false =>
                              have hCondS : wordTrue cs = true := by cases hcs : wordTrue cs <;> simp_all
                              simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hFT hEvalT ⊢
                              rcases checkReshapeEdge_step_sound hWf1 hWf1 (dagExtends_refl dag1) hFalseE hES1 hET1 (hFidxExt false hCond)
                                with ⟨sblkSucc, xsS, tblkSucc', xsT', hFindS2, hEvalS2, hLenS2, hFindT', hEvalT', _, hSim⟩
                              rw [hFT] at hFindT'; injection hFindT' with htb; subst htb
                              rw [hEvalT] at hEvalT'; injection hEvalT' with hxt; subst hxt
                              have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                                  some (.next tS (bindValList sblkSucc.params xsS ρS1) stF tr1) := by
                                simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hCondS, hFindS2, hEvalS2, hLenS2]
                              exact ⟨1, tS, bindValList sblkSucc.params xsS ρS1,
                                     Nat.le_refl 1, Nat.succ_le_succ (Nat.zero_le _),
                                     by simpa using BlockPath.step hStepS BlockPath.zero, hSim⟩
                          · cases hMP
              | _ =>
                simp only [hTermS] at hMP
                cases hDS : NatTrie.lookup envS1 cS with
                | none => simp [hDS] at hMP
                | some dS =>
                  simp only [hDS] at hMP
                  rcases hES1 cS dS hDS with ⟨hEqS, _⟩
                  split at hMP
                  · rename_i hKnownT
                    rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownT with ⟨cs, hValS, hBoolT⟩
                    have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                    cases hFind2 : findBlock sfn.blocks tS with
                    | none => simp [hFind2] at hMP
                    | some sblk2 =>
                      cases hIds2 : evalVarIds envS1 tAS with
                      | none => simp [hFind2, hIds2] at hMP
                      | some sArgIds =>
                        simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                        rcases hMP with ⟨hLen2, hNextMP⟩
                        rcases evalVarIds_matches envS1 ρS1 _ hES1 tAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                        have hXsLen : xsS.length = sblk2.params.length := by
                          rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 tAS sArgIds hIds2, hLen2]
                        have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                            some (.next tS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                          simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolT, hFind2, hEvalS2, hXsLen]
                        have hRec := hThread tS tAS sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP
                        first
                        | (intro xsT hXT; rcases hRec xsT hXT with ⟨nS, _, hLe, hEv⟩
                           exact ⟨nS + 1, Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe, EvalSteps.more hStepS hEv⟩)
                        | (intro tblkSucc xsT hFT hET2
                           rcases hRec tblkSucc xsT hFT hET2 with ⟨kS, bS', ρS', _, hLe, hPath, hSim⟩
                           exact ⟨kS + 1, bS', ρS', Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe,
                                  BlockPath.step hStepS hPath, hSim⟩)
                  · split at hMP
                    · rename_i hKnownF
                      rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownF with ⟨cs, hValS, hBoolF⟩
                      have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                      cases hFind2 : findBlock sfn.blocks fS with
                      | none => simp [hFind2] at hMP
                      | some sblk2 =>
                        cases hIds2 : evalVarIds envS1 fAS with
                        | none => simp [hFind2, hIds2] at hMP
                        | some sArgIds =>
                          simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                          rcases hMP with ⟨hLen2, hNextMP⟩
                          rcases evalVarIds_matches envS1 ρS1 _ hES1 fAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                          have hXsLen : xsS.length = sblk2.params.length := by
                            rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 fAS sArgIds hIds2, hLen2]
                          have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                              some (.next fS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                            simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolF, hFind2, hEvalS2, hXsLen]
                          have hRec := hThread fS fAS sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP
                          first
                          | (intro xsT hXT; rcases hRec xsT hXT with ⟨nS, _, hLe, hEv⟩
                             exact ⟨nS + 1, Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe, EvalSteps.more hStepS hEv⟩)
                          | (intro tblkSucc xsT hFT hET2
                             rcases hRec tblkSucc xsT hFT hET2 with ⟨kS, bS', ρS', _, hLe, hPath, hSim⟩
                             exact ⟨kS + 1, bS', ρS', Nat.succ_le_succ (Nat.zero_le _), Nat.succ_le_succ hLe,
                                    BlockPath.step hStepS hPath, hSim⟩)
                    · cases hMP

/-- Single target block simulation (Target -> Source): either `.done` matches source `EvalSteps`
    in `<= maxThread` steps, or `.next` matches EITHER a Case-1 stutter (`kS = 0` & strict rank drop)
    OR a Case-2 progress (`1 <= kS <= maxThread`)! -/
theorem targetBlock_step_sim {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true)
    (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ) (resT : StepResult σ Trace)
    (hSim : SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT)
    (hStepT : stepBlock O dataEnv tfn bT ρT st0 = some resT) :
    match resT with
    | .done out stF tr =>
      ∃ nS, 1 ≤ nS ∧ nS ≤ wit.maxThread ∧ EvalSteps O dataEnv sfn nS bS ρS st0 out stF tr
    | .next bT' ρT' st1 tr =>
      ∃ kS bS' ρS',
        kS ≤ wit.maxThread ∧
        (kS = 0 → rankOf (mkReshapeCtx sfn tfn wit).rank bT' < rankOf (mkReshapeCtx sfn tfn wit).rank bT) ∧
        BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' st1 tr ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' bT' ρT' := by
  unfold stepBlock at hStepT
  cases hFindT : findBlock tfn.blocks bT with
  | none => simp [hFindT] at hStepT
  | some tblk =>
    simp only [hFindT] at hStepT
    have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
    have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
    rcases hSim with ⟨hSEx, _, hOrig, hAgree, hInvT⟩
    unfold checkTargetBlock at hBlkOk
    rw [hBidEq, hOrig] at hBlkOk
    cases hExecT : execInsts O dataEnv tblk.insts ρT st0 with
    | none => simp [hExecT] at hStepT
    | some tripleT =>
      rcases tripleT with ⟨ρT1, st1, trT⟩
      simp only [hExecT] at hStepT
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        cases hStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) with
        | true =>
          simp only [hStut, ↓reduceIte] at hBlkOk
          cases hTermT : tblk.term with
          | jmp tSucc tArgs =>
            simp only [hTermT, Bool.and_eq_true, decide_eq_true_eq] at hStut
            have hRankLt : rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT := hStut.2
            cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
            | none => simp [hTermT, hSymT] at hBlkOk
            | some quad =>
              rcases quad with ⟨dag1, envT1, effsT, occ1⟩
              simp only [hTermT, hSymT] at hBlkOk
              rcases symExecInsts_collect O dataEnv ρT true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
                ρT ρT1 st0 st1 trT (fun _ => none) hSymT hExecT hWf0 hET0 hLtT0 (fun _ _ => rfl)
                with ⟨occRes1, _, hWf1, hExtD1, hExtO1, _, hET1, _, _, _, hPure⟩
              rcases hPure rfl with ⟨_, rfl, rfl⟩
              have hES1 := envMatches_mono hWf0 hExtD1 hExtO1 hES0 hLtS0
              have hFidx1 := factIdxHolds_mono hWf0 hExtD1 hExtO1 hFidx0 hFidxLt0
              simp only [hTermT] at hStepT
              cases hFT2 : findBlock tfn.blocks tSucc with
              | none => simp [hFT2] at hStepT
              | some tblk2 =>
                cases hArgsT : evalValArgs ρT1 tArgs with
                | none => simp [hFT2, hArgsT] at hStepT
                | some xsT =>
                  simp only [hFT2, hArgsT] at hStepT
                  split at hStepT
                  · simp only [Option.some.injEq] at hStepT; subst hStepT
                    rcases checkReshapeEdge_stay_sound hWf1 hWf1 (dagExtends_refl dag1) hBlkOk hSEx hES1 hET1 hFidx1
                      with ⟨tblk2', xsT', hFT2', hArgsT', _, hSim'⟩
                    rw [hFT2] at hFT2'; injection hFT2' with htb; subst htb
                    rw [hArgsT] at hArgsT'; injection hArgsT' with hxt; subst hxt
                    exact ⟨0, bS, ρS, Nat.zero_le _, fun _ => hRankLt, BlockPath.zero, hSim'⟩
                  · cases hStepT
          | _ => simp [hTermT] at hBlkOk
        | false =>
          simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
          cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
          | none => simp [hSymT] at hBlkOk
          | some quad =>
            rcases quad with ⟨dag1, envT1, effsT, occ1⟩
            simp only [hSymT] at hBlkOk
            rcases symExecInsts_collect O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
              ρT ρT1 st0 st1 trT (fun _ => none) hSymT hExecT hWf0 hET0 hLtT0 (fun _ _ => rfl)
              with ⟨occRes1, _, hWf1, hExtD1, hExtO1, _, hET1, hLtT1, hEff1, hEffLt1, _⟩
            have hES1 := envMatches_mono hWf0 hExtD1 hExtO1 hES0 hLtS0
            have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
            have hFidx1 := factIdxHolds_mono hWf0 hExtD1 hExtO1 hFidx0 hFidxLt0
            have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
            have hProg := matchProgress_target_to_source O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
              envS0 0 envT1 effsT tblk.term fidx ρS ρT1 st0 st1 trT occRes1
              hBlkOk hWf1 hES1 hET1 hLtS1 hLtT1 hFidx1 hFidxLt1 hEffLt1 hEff1
            cases hTermT : tblk.term with
            | ret valsT =>
              simp only [hTermT] at hStepT hProg
              cases hArgs : evalValArgs ρT1 valsT with
              | none => simp [hArgs] at hStepT
              | some xsT =>
                simp only [hArgs, Option.some.injEq] at hStepT; subst hStepT
                exact hProg xsT hArgs
            | trap kT payT =>
              simp only [hTermT] at hStepT hProg
              cases payT with
              | none =>
                simp only [Option.some.injEq] at hStepT; subst hStepT
                exact hProg none rfl
              | some vT =>
                cases hV : ρT1 vT with
                | none => simp [hV] at hStepT
                | some x =>
                  simp only [hV, Option.some.injEq] at hStepT; subst hStepT
                  exact hProg (some x) ⟨x, hV, rfl⟩
            | tailcall aT fT argsT =>
              simp only [hTermT] at hStepT hProg
              cases hArgs : evalValArgs ρT1 argsT with
              | none => simp [hArgs] at hStepT
              | some xsT =>
                simp only [hArgs, Option.some.injEq] at hStepT; subst hStepT
                exact hProg xsT hArgs
            | jmp tSucc tArgs =>
              simp only [hTermT] at hStepT hProg
              cases hFT2 : findBlock tfn.blocks tSucc with
              | none => simp [hFT2] at hStepT
              | some tblk2 =>
                cases hArgs : evalValArgs ρT1 tArgs with
                | none => simp [hFT2, hArgs] at hStepT
                | some xsT =>
                  simp only [hFT2, hArgs] at hStepT
                  split at hStepT
                  · simp only [Option.some.injEq] at hStepT; subst hStepT
                    rcases hProg tblk2 xsT hFT2 hArgs with ⟨kS, bS', ρS', hGe, hLe, hPath, hSim'⟩
                    exact ⟨kS, bS', ρS', hLe, fun h0 => absurd h0 (by omega), hPath, hSim'⟩
                  · cases hStepT
            | br cT tB tA fB fA =>
              simp only [hTermT] at hStepT hProg
              cases hC : ρT1 cT with
              | none => simp [hC] at hStepT
              | some cv =>
                simp only [hC] at hStepT
                by_cases hCond : wordTrue cv = true
                · simp only [hCond, ↓reduceIte] at hStepT
                  cases hFT2 : findBlock tfn.blocks tB with
                  | none => simp [hFT2] at hStepT
                  | some tblk2 =>
                    cases hArgs : evalValArgs ρT1 tA with
                    | none => simp [hFT2, hArgs] at hStepT
                    | some xsT =>
                      simp only [hFT2, hArgs] at hStepT
                      split at hStepT
                      · simp only [Option.some.injEq] at hStepT; subst hStepT
                        have hP := hProg cv tblk2 xsT hC
                        simp only [hCond, ↓reduceIte] at hP
                        rcases hP hFT2 hArgs with ⟨kS, bS', ρS', hGe, hLe, hPath, hSim'⟩
                        exact ⟨kS, bS', ρS', hLe, fun h0 => absurd h0 (by omega), hPath, hSim'⟩
                      · cases hStepT
                · have hCondF : wordTrue cv = false := Bool.eq_false_iff.mpr hCond
                  simp only [hCondF, Bool.false_eq_true, ↓reduceIte] at hStepT
                  cases hFT2 : findBlock tfn.blocks fB with
                  | none => simp [hFT2] at hStepT
                  | some tblk2 =>
                    cases hArgs : evalValArgs ρT1 fA with
                    | none => simp [hFT2, hArgs] at hStepT
                    | some xsT =>
                      simp only [hFT2, hArgs] at hStepT
                      split at hStepT
                      · simp only [Option.some.injEq] at hStepT; subst hStepT
                        have hP := hProg cv tblk2 xsT hC
                        simp only [hCondF, Bool.false_eq_true, ↓reduceIte] at hP
                        rcases hP hFT2 hArgs with ⟨kS, bS', ρS', hGe, hLe, hPath, hSim'⟩
                        exact ⟨kS, bS', ρS', hLe, fun h0 => absurd h0 (by omega), hPath, hSim'⟩
                      · cases hStepT

/-- Target -> Source multi-step termination simulation with explicit linear step bound `nS <= nT * maxThread`. -/
theorem evalSteps_target_to_source {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ {nT bT ρT st0 out stF tr bS ρS},
      EvalSteps O dataEnv tfn nT bT ρT st0 out stF tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ nS, nS ≤ nT * wit.maxThread ∧ EvalSteps O dataEnv sfn nS bS ρS st0 out stF tr := by
  intro nT bT ρT st0 out stF tr bS ρS hEv
  induction hEv generalizing bS ρS with
  | one hsT =>
    intro hSim
    rcases targetBlock_step_sim O dataEnv sfn tfn wit hAllBlks bS _ ρS _ _ (.done _ _ _) hSim hsT
      with ⟨nS, _, hLe, hEvS⟩
    exact ⟨nS, by simpa using hLe, hEvS⟩
  | more hsT _ ih =>
    intro hSim
    rcases targetBlock_step_sim O dataEnv sfn tfn wit hAllBlks bS _ ρS _ _ (.next _ _ _ _) hSim hsT
      with ⟨kS, bS', ρS', hLe, _, hPath, hSim'⟩
    rcases ih hSim' with ⟨nS, hLe2, hEvS⟩
    refine ⟨kS + nS, ?_, blockPath_prepend_evalSteps O dataEnv sfn hPath hEvS⟩
    rw [Nat.succ_mul]; omega

/-- Target -> Source `BlockPath` simulation preserving `SimState`. -/
theorem blockPath_target_to_source {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ {kT bT ρT st0 bT' ρT' stF tr bS ρS},
      BlockPath O dataEnv tfn kT bT ρT st0 bT' ρT' stF tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kS bS' ρS',
        BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' bT' ρT' := by
  intro kT bT ρT st0 bT' ρT' stF tr bS ρS hPath
  induction hPath generalizing bS ρS with
  | zero => intro hSim; exact ⟨0, bS, ρS, BlockPath.zero, hSim⟩
  | step hsT _ ih =>
    intro hSim
    rcases targetBlock_step_sim O dataEnv sfn tfn wit hAllBlks bS _ ρS _ _ (.next _ _ _ _) hSim hsT
      with ⟨kS1, bS1, ρS1, _, _, hPath1, hSim1⟩
    rcases ih hSim1 with ⟨kS2, bS2, ρS2, hPath2, hSim2⟩
    exact ⟨kS1 + kS2, bS2, ρS2, blockPath_append O dataEnv sfn hPath1 hPath2, hSim2⟩

/-- Target -> Source prefix replay along `matchProgress`: any prefix of `remEffsT` is realized
    as `BlockPath` + `InstsPrefix` on `sfn`! -/
theorem matchProgress_prefix_target_to_source {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness) (ρT0 : ValEnv) :
    ∀ (fuel : Nat) (bS : BlockId) (visited : NatTrie Bool)
      (dag : SymDag) (envS : SymEnv) (occ : Nat)
      (envT : SymEnv) (remEffsT : List EffEvent) (termT : RshTerm) (fidx : FactIdx)
      (p : Nat) (ρS : ValEnv) (st0 st1 : σ) (tr : List Trace) (occRes : OccRes),
      matchProgress (mkReshapeCtx sfn tfn wit) fuel bS visited dag envS occ envT remEffsT termT fidx = true →
      p ≤ remEffsT.length →
      DagWf dag →
      EnvMatches envS ρS (evalDag O dataEnv dag ρT0 occRes) →
      EnvLt envS dag.nextId →
      FactIdxHolds fidx (evalDag O dataEnv dag ρT0 occRes) →
      FactIdxLt fidx dag.nextId →
      (∀ ev ∈ remEffsT, ∀ a ∈ ev.argIds, a < dag.nextId) →
      EffLogMatches O (evalDag O dataEnv dag ρT0 occRes) occRes occ (remEffsT.take p) st0 st1 tr →
      ∃ kS bS' ρS' stF tr1 tr2,
        BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr1 ∧
        (∃ sblk, findBlock sfn.blocks bS' = some sblk ∧ InstsPrefix O dataEnv sblk.insts ρS' stF tr2) ∧
        tr = tr1 ++ tr2 := by
  intro fuel
  induction fuel with
  | zero => intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h; simp [matchProgress] at h
  | succ fuel ih =>
    intro bS visited dag envS occ envT remEffsT termT fidx p ρS st0 st1 tr occRes
          hMP hp hWf hES hLtS hFidx hFidxLt hEffLt hEff
    unfold matchProgress at hMP
    cases hVis : NatTrie.lookup visited bS with
    | some _ => simp [hVis] at hMP
    | none =>
      simp only [hVis, mkReshapeCtx, lookup_buildBlockMap] at hMP
      cases hFindS : findBlock sfn.blocks bS with
      | none => simp [hFindS] at hMP
      | some sblk =>
        cases hSymS : symExecInsts false sblk.insts dag envS occ with
        | none => simp [hFindS, hSymS] at hMP
        | some quad =>
          rcases quad with ⟨dag1, envS1, effsS1, occ1⟩
          cases hStrip : stripEffPrefix effsS1 remEffsT with
          | none => simp [hFindS, hSymS, hStrip] at hMP
          | some remAfter =>
            simp only [hFindS, hSymS, hStrip] at hMP
            have hRemEq := stripEffPrefix_sound effsS1 remEffsT remAfter hStrip
            rw [hRemEq] at hEff hEffLt hp
            rcases symExecInsts_wf false sblk.insts dag dag1 envS envS1 occ occ1 effsS1 hSymS hWf hLtS
              with ⟨hWf1, hExt1, hLtS1, hOcc1, _, _⟩
            have hES_1 : EnvMatches envS ρS (evalDag O dataEnv dag1 ρT0 occRes) :=
              envMatches_mono hWf hExt1 (occExtends_refl occRes) hES hLtS
            by_cases hPle : p ≤ effsS1.length
            · -- Prefix stops inside `sblk.insts`!
              have hTakeEq : (effsS1 ++ remAfter).take p = effsS1.take p := by
                rw [List.take_append_of_le_length hPle]
              rw [hTakeEq] at hEff
              have hTakeLt : ∀ ev ∈ effsS1.take p, ∀ a ∈ ev.argIds, a < dag.nextId :=
                fun ev hm => hEffLt ev (List.mem_append_left _ (List.mem_of_mem_take hm))
              have hEff1 := effLogMatches_mono hWf hExt1 (occExtends_refl occRes) occ (effsS1.take p) st0 st1 tr hEff hTakeLt
              have hPref := symExecInsts_prefix_replay O dataEnv ρT0 false sblk.insts dag dag1 envS envS1
                occ occ1 effsS1 p ρS st0 st1 tr dag1 occRes hSymS hPle hWf hWf1 (dagExtends_refl dag1) hES_1 hLtS hEff1
              exact ⟨0, bS, ρS, st0, [], tr, BlockPath.zero, ⟨sblk, hFindS, hPref⟩, rfl⟩
            · -- Prefix exceeds `effsS1.length`, so `remAfter` is non-empty and `sblk` MUST thread!
              have hPgt : effsS1.length < p := by omega
              have hTakeEq : (effsS1 ++ remAfter).take p = effsS1 ++ remAfter.take (p - effsS1.length) := by
                rw [List.take_append]
                have hAll : effsS1.take p = effsS1 := List.take_of_length_le (by omega)
                rw [hAll]
              rw [hTakeEq] at hEff
              rcases effLogMatches_split occ effsS1 (remAfter.take (p - effsS1.length)) st0 st1 tr hEff
                with ⟨stMid, tr1, tr2, hEffPref, hEffTail, rfl⟩
              have hPrefLt : ∀ ev ∈ effsS1, ∀ a ∈ ev.argIds, a < dag.nextId :=
                fun ev hm => hEffLt ev (List.mem_append_left _ hm)
              have hTailTakeLt : ∀ ev ∈ remAfter.take (p - effsS1.length), ∀ a ∈ ev.argIds, a < dag.nextId :=
                fun ev hm => hEffLt ev (List.mem_append_right _ (List.mem_of_mem_take hm))
              have hEffPref1 := effLogMatches_mono hWf hExt1 (occExtends_refl occRes) occ effsS1 st0 stMid tr1 hEffPref hPrefLt
              rcases symExecInsts_replay O dataEnv ρT0 false sblk.insts dag dag1 envS envS1 occ occ1 effsS1
                ρS st0 stMid tr1 dag1 occRes hSymS hWf hWf1 (dagExtends_refl dag1) hES_1 hLtS hEffPref1
                with ⟨ρS1, hExecS, hES1⟩
              have hFidx1 := factIdxHolds_mono hWf hExt1 (occExtends_refl occRes) hFidx hFidxLt
              have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt d b hF) hExt1.1
              have hTailLt1 : ∀ ev ∈ remAfter, ∀ a ∈ ev.argIds, a < dag1.nextId :=
                fun ev hm a ha => Nat.lt_of_lt_of_le (hEffLt ev (List.mem_append_right _ hm) a ha) hExt1.1
              have hEffTail1 : EffLogMatches O (evalDag O dataEnv dag1 ρT0 occRes) occRes occ1
                  (remAfter.take (p - effsS1.length)) stMid st1 tr2 := by
                rw [hOcc1]
                exact effLogMatches_mono hWf hExt1 (occExtends_refl occRes) _ _ stMid st1 tr2 hEffTail hTailTakeLt
              have hRemNotEmpty : remAfter.isEmpty = false := by
                cases hR : remAfter with
                | nil => simp [hR] at hp; omega
                | cons _ _ => rfl
              have hPSub : p - effsS1.length ≤ remAfter.length := by simp at hp; omega
              have hDoThread : ∀ (sSucc : BlockId) (sArgs : List VarId) (sblk2 : RshBlock) (sArgIds : List DagId)
                  (xsS : List Int),
                  evalVarIds envS1 sArgs = some sArgIds →
                  mapMOpt (evalDag O dataEnv dag1 ρT0 occRes) sArgIds = some xsS →
                  sArgs.length = sblk2.params.length →
                  matchProgress (mkReshapeCtx sfn tfn wit) fuel sSucc (NatTrie.insert visited bS true) dag1
                    (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx = true →
                  stepBlock O dataEnv sfn bS ρS st0 =
                    some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) →
                  ∃ kS bS' ρS' stF trA trB,
                    BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF trA ∧
                    (∃ sblk, findBlock sfn.blocks bS' = some sblk ∧ InstsPrefix O dataEnv sblk.insts ρS' stF trB) ∧
                    tr1 ++ tr2 = trA ++ trB := by
                intro sSucc sArgs sblk2 sArgIds xsS hIds2 hMap2 hLen2 hNextMP hStepS
                have hIdLen : sblk2.params.length = sArgIds.length := by
                  rw [← hLen2, evalVarIds_length envS1 sArgs sArgIds hIds2]
                have hES2 := envMatches_bindSimParams envS1 ρS1 _ hES1 sblk2.params sArgIds xsS hIdLen hMap2
                have hLtS2 := bindSimParams_lt envS1 dag1.nextId hLtS1 sblk2.params sArgIds
                  (evalVarIds_lt envS1 dag1.nextId hLtS1 sArgs sArgIds hIds2)
                rcases ih sSucc (NatTrie.insert visited bS true) dag1 (bindSimParams sblk2.params sArgIds envS1) occ1
                  envT remAfter termT fidx (p - effsS1.length) (bindValList sblk2.params xsS ρS1) stMid st1 tr2 occRes
                  hNextMP hPSub hWf1 hES2 hLtS2 hFidx1 hFidxLt1 hTailLt1 hEffTail1
                  with ⟨kS, bS', ρS', stF, trA, trB, hPath2, hPref2, hTr2⟩
                exact ⟨kS + 1, bS', ρS', stF, tr1 ++ trA, trB, BlockPath.step hStepS hPath2, hPref2, by rw [hTr2, List.append_assoc]⟩
              cases hTermS : sblk.term with
              | ret _ => cases termT <;> simp [hTermS, hRemNotEmpty] at hMP
              | trap _ _ => cases termT <;> simp [hTermS, hRemNotEmpty] at hMP
              | tailcall _ _ _ => cases termT <;> simp [hTermS, hRemNotEmpty] at hMP
              | jmp sSucc sArgs =>
                cases termT with
                | jmp tSucc tArgs =>
                  simp only [hTermS] at hMP
                  split at hMP
                  · simp [hRemNotEmpty] at hMP
                  · cases hFind2 : findBlock sfn.blocks sSucc with
                    | none => simp [hFind2] at hMP
                    | some sblk2 =>
                      cases hIds2 : evalVarIds envS1 sArgs with
                      | none => simp [hFind2, hIds2] at hMP
                      | some sArgIds =>
                        simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                        rcases hMP with ⟨hLen2, hNextMP⟩
                        rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                        have hXsLen : xsS.length = sblk2.params.length := by
                          rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                        have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                            some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                          simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                        exact hDoThread sSucc sArgs sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP hStepS
                | _ =>
                  simp only [hTermS] at hMP
                  cases hFind2 : findBlock sfn.blocks sSucc with
                  | none => simp [hFind2] at hMP
                  | some sblk2 =>
                    cases hIds2 : evalVarIds envS1 sArgs with
                    | none => simp [hFind2, hIds2] at hMP
                    | some sArgIds =>
                      simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                      rcases hMP with ⟨hLen2, hNextMP⟩
                      rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                      have hXsLen : xsS.length = sblk2.params.length := by
                        rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                      have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                          some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                      exact hDoThread sSucc sArgs sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP hStepS
              | br cS tS tAS fS fAS =>
                cases termT with
                | br cT _ _ _ _ =>
                  simp only [hTermS] at hMP
                  cases hDS : NatTrie.lookup envS1 cS with
                  | none => simp [hDS] at hMP
                  | some dS =>
                    cases hDT : NatTrie.lookup envT cT with
                    | none => simp [hDS, hDT] at hMP
                    | some dT => simp [hDS, hDT, hRemNotEmpty] at hMP
                | _ =>
                  simp only [hTermS] at hMP
                  cases hDS : NatTrie.lookup envS1 cS with
                  | none => simp [hDS] at hMP
                  | some dS =>
                    simp only [hDS] at hMP
                    rcases hES1 cS dS hDS with ⟨hEqS, _⟩
                    split at hMP
                    · rename_i hKnownT
                      rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownT with ⟨cs, hValS, hBoolT⟩
                      have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                      cases hFind2 : findBlock sfn.blocks tS with
                      | none => simp [hFind2] at hMP
                      | some sblk2 =>
                        cases hIds2 : evalVarIds envS1 tAS with
                        | none => simp [hFind2, hIds2] at hMP
                        | some sArgIds =>
                          simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                          rcases hMP with ⟨hLen2, hNextMP⟩
                          rcases evalVarIds_matches envS1 ρS1 _ hES1 tAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                          have hXsLen : xsS.length = sblk2.params.length := by
                            rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 tAS sArgIds hIds2, hLen2]
                          have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                              some (.next tS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                            simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolT, hFind2, hEvalS2, hXsLen]
                          exact hDoThread tS tAS sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP hStepS
                    · split at hMP
                      · rename_i hKnownF
                        rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownF with ⟨cs, hValS, hBoolF⟩
                        have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                        cases hFind2 : findBlock sfn.blocks fS with
                        | none => simp [hFind2] at hMP
                        | some sblk2 =>
                          cases hIds2 : evalVarIds envS1 fAS with
                          | none => simp [hFind2, hIds2] at hMP
                          | some sArgIds =>
                            simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                            rcases hMP with ⟨hLen2, hNextMP⟩
                            rcases evalVarIds_matches envS1 ρS1 _ hES1 fAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                            have hXsLen : xsS.length = sblk2.params.length := by
                              rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 fAS sArgIds hIds2, hLen2]
                            have hStepS : stepBlock O dataEnv sfn bS ρS st0 =
                                some (.next fS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolF, hFind2, hEvalS2, hXsLen]
                            exact hDoThread fS fAS sblk2 sArgIds xsS hIds2 hMapS2 hLen2 hNextMP hStepS
                      · cases hMP

/-- Target -> Source `RunPrefix` preservation: every finite observable trace prefix of `tfn`
    is realized by a finite partial run of `sfn`! -/
theorem runPrefix_target_to_source {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true)
    (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ)
    (kT : Nat) (bT' : BlockId) (ρT' : ValEnv) (stF : σ) (tr1 tr2 : List Trace)
    (tblk : RshBlock)
    (hSim : SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT)
    (hPathT : BlockPath O dataEnv tfn kT bT ρT st0 bT' ρT' stF tr1)
    (hFindT : findBlock tfn.blocks bT' = some tblk)
    (hPrefT : InstsPrefix O dataEnv tblk.insts ρT' stF tr2) :
    ∃ kS bS' ρS' stEnd trA trB,
      BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stEnd trA ∧
      (∃ sblk, findBlock sfn.blocks bS' = some sblk ∧ InstsPrefix O dataEnv sblk.insts ρS' stEnd trB) ∧
      tr1 ++ tr2 = trA ++ trB := by
  rcases blockPath_target_to_source O dataEnv sfn tfn wit hAllBlks hPathT hSim
    with ⟨kS1, bS1, ρS1, hPathS1, hSim1⟩
  have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
  have hBidEq : tblk.bid = bT' := findBlock_bid tfn.blocks bT' tblk hFindT
  rcases hSim1 with ⟨⟨sblk1, hFindS1⟩, _, hOrig, hAgree, hInvT⟩
  unfold checkTargetBlock at hBlkOk
  rw [hBidEq, hOrig] at hBlkOk
  cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT' with | some r => r | none => []) {} .empty .empty with
  | mk dag0 pSeed =>
  cases pSeed with
  | mk envS0 envT0 =>
  rcases seedEnvs_sound O dataEnv ρS1 ρT' (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
    hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
    (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
    with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
  cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT' with | some iv => iv | none => []) .empty with
  | none => simp [hSeedEq, hFidxB] at hBlkOk
  | some fidx =>
    simp only [hSeedEq, hFidxB] at hBlkOk
    have hFidx0 := buildFactIdx_sound envT0 ρT' _ hET0 _ .empty fidx hInvT
      (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
    have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
      (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
    cases hStut : (match tblk.term with
      | .jmp tSucc _ =>
        NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS1 &&
        rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT'
      | _ => false) with
    | true =>
      -- Stutter block: `pureOnly = true` -> `effsT = []` -> `tr2 = []`!
      simp only [hStut, ↓reduceIte] at hBlkOk
      cases hTermT : tblk.term with
      | jmp tSucc tArgs =>
        cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
        | none => simp [hTermT, hSymT] at hBlkOk
        | some quad =>
          rcases quad with ⟨dag1, envT1, effsT, occ1⟩
          rcases symExecInsts_wf true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
            with ⟨_, _, _, _, _, hPure⟩
          have hEffNil : effsT = [] := hPure rfl
          subst hEffNil
          rcases symExecInsts_prefix_collect O dataEnv ρT' true tblk.insts dag0 dag1 envT0 envT1 0 occ1 []
            ρT' stF tr2 (fun _ => none) hSymT hPrefT hWf0 hET0 hLtT0 (fun _ _ => rfl)
            with ⟨p, st1, occRes1, hp, _, _, _, hEff⟩
          have hp0 : p = 0 := by simp at hp; exact hp
          subst hp0; rcases hEff with ⟨_, rfl⟩
          exact ⟨kS1, bS1, ρS1, stF, tr1, [], hPathS1, ⟨sblk1, hFindS1, InstsPrefix.stop⟩, rfl⟩
      | _ => simp [hTermT] at hBlkOk
    | false =>
      simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
      cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
      | none => simp [hSymT] at hBlkOk
      | some quad =>
        rcases quad with ⟨dag1, envT1, effsT, occ1⟩
        simp only [hSymT] at hBlkOk
        rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
          with ⟨_, _, _, _, hEffLt1, _⟩
        rcases symExecInsts_prefix_collect O dataEnv ρT' false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
          ρT' stF tr2 (fun _ => none) hSymT hPrefT hWf0 hET0 hLtT0 (fun _ _ => rfl)
          with ⟨p, st1, occRes1, hp, hWf1, hExtD1, hExtO1, hEff⟩
        have hES1 := envMatches_mono hWf0 hExtD1 hExtO1 hES0 hLtS0
        have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
        have hFidx1 := factIdxHolds_mono hWf0 hExtD1 hExtO1 hFidx0 hFidxLt0
        have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
        rcases matchProgress_prefix_target_to_source O dataEnv sfn tfn wit ρT' wit.maxThread bS1 .empty dag1
          envS0 0 envT1 effsT tblk.term fidx p ρS1 stF st1 tr2 occRes1
          hBlkOk hp hWf1 hES1 hLtS1 hFidx1 hFidxLt1 hEffLt1 hEff
          with ⟨kS2, bS2, ρS2, stEnd, trA, trB, hPathS2, hPrefS2, hTr2⟩
        exact ⟨kS1 + kS2, bS2, ρS2, stEnd, tr1 ++ trA, trB,
               blockPath_append O dataEnv sfn hPathS1 hPathS2, hPrefS2, by rw [hTr2, List.append_assoc]⟩

/-- Target -> Source step-progress helper for `Diverges`: taking `maxRank + 1` steps in `tfn`
    guarantees AT LEAST 1 step in `sfn` (because consecutive stutters strictly decrease `rank`). -/
theorem blockPath_target_progress_one {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (r : Nat) (bT : BlockId) (ρT : ValEnv) (st0 : σ)
      (bT' : BlockId) (ρT' : ValEnv) (stF : σ) (tr : List Trace) (bS : BlockId) (ρS : ValEnv),
      rankOf (mkReshapeCtx sfn tfn wit).rank bT ≤ r →
      BlockPath O dataEnv tfn (r + 1) bT ρT st0 bT' ρT' stF tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kS bS' ρS', 1 ≤ kS ∧
        BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' bT' ρT' := by
  intro r
  induction r with
  | zero =>
    intro bT ρT st0 bT' ρT' stF tr bS ρS hRank hPath hSim
    cases hPath with
    | step hsT hRest =>
      rcases targetBlock_step_sim O dataEnv sfn tfn wit hAllBlks bS bT ρS ρT st0 (.next _ _ _ _) hSim hsT
        with ⟨kS1, bS1, ρS1, _, hStutRank, hPath1, hSim1⟩
      have hGe1 : 1 ≤ kS1 := by
        cases kS1 with
        | zero => have hlt := hStutRank rfl; omega
        | succ _ => exact Nat.succ_le_succ (Nat.zero_le _)
      rcases blockPath_target_to_source O dataEnv sfn tfn wit hAllBlks hRest hSim1
        with ⟨kS2, bS2, ρS2, hPath2, hSim2⟩
      exact ⟨kS1 + kS2, bS2, ρS2, by omega, blockPath_append O dataEnv sfn hPath1 hPath2, hSim2⟩
  | succ r' ih =>
    intro bT ρT st0 bT' ρT' stF tr bS ρS hRank hPath hSim
    cases hPath with
    | step hsT hRest =>
      rename_i bid1 ρ1 st1 tr1 tr2
      rcases targetBlock_step_sim O dataEnv sfn tfn wit hAllBlks bS bT ρS ρT st0 (.next _ _ _ _) hSim hsT
        with ⟨kS1, bS1, ρS1, _, hStutRank, hPath1, hSim1⟩
      cases kS1 with
      | zero =>
        have hlt := hStutRank rfl
        have hR' : rankOf (mkReshapeCtx sfn tfn wit).rank bid1 ≤ r' := by omega
        rcases ih bid1 ρ1 st1 bT' ρT' stF tr2 bS1 ρS1 hR' hRest hSim1
          with ⟨kS2, bS2, ρS2, hGe2, hPath2, hSim2⟩
        exact ⟨0 + kS2, bS2, ρS2, by omega, blockPath_append O dataEnv sfn hPath1 hPath2, hSim2⟩
      | succ m =>
        rcases blockPath_target_to_source O dataEnv sfn tfn wit hAllBlks hRest hSim1
          with ⟨kS2, bS2, ρS2, hPath2, hSim2⟩
        exact ⟨(m + 1) + kS2, bS2, ρS2, by omega, blockPath_append O dataEnv sfn hPath1 hPath2, hSim2⟩

theorem blockPath_split_exact {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn) :
    ∀ (k1 k2 : Nat) (b0 : BlockId) (ρ0 : ValEnv) (st0 : σ) (b2 : BlockId) (ρ2 : ValEnv) (st2 : σ) (tr : List Trace),
      BlockPath O dataEnv fn (k1 + k2) b0 ρ0 st0 b2 ρ2 st2 tr →
      ∃ b1 ρ1 st1 tr1 tr2,
        BlockPath O dataEnv fn k1 b0 ρ0 st0 b1 ρ1 st1 tr1 ∧
        BlockPath O dataEnv fn k2 b1 ρ1 st1 b2 ρ2 st2 tr2 ∧
        tr = tr1 ++ tr2 := by
  intro k1
  induction k1 with
  | zero =>
    intro k2 b0 ρ0 st0 b2 ρ2 st2 tr h
    exact ⟨b0, ρ0, st0, [], tr, BlockPath.zero, by simpa using h, rfl⟩
  | succ k1' ih =>
    intro k2 b0 ρ0 st0 b2 ρ2 st2 tr h
    have hEq : k1' + 1 + k2 = (k1' + k2) + 1 := by omega
    rw [hEq] at h
    cases h with
    | step hs hRest =>
      rcases ih k2 _ _ _ b2 ρ2 st2 _ hRest with ⟨b1, ρ1, st1, trA, trB, hP1, hP2, rfl⟩
      exact ⟨b1, ρ1, st1, _ ++ trA, trB, BlockPath.step hs hP1, hP2, by simp [List.append_assoc]⟩

theorem blockPath_truncate {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn) :
    ∀ {k1 k2 b0 ρ0 st0 b2 ρ2 st2 tr},
      k1 ≤ k2 →
      BlockPath O dataEnv fn k2 b0 ρ0 st0 b2 ρ2 st2 tr →
      ∃ b1 ρ1 st1 tr1, BlockPath O dataEnv fn k1 b0 ρ0 st0 b1 ρ1 st1 tr1 := by
  intro k1 k2 b0 ρ0 st0 b2 ρ2 st2 tr hle h
  have hEq : k2 = k1 + (k2 - k1) := by omega
  rw [hEq] at h
  rcases blockPath_split_exact O dataEnv fn k1 (k2 - k1) b0 ρ0 st0 b2 ρ2 st2 tr h
    with ⟨b1, ρ1, st1, tr1, _, hP1, _, _⟩
  exact ⟨b1, ρ1, st1, tr1, hP1⟩

/-- Target -> Source divergence preservation: `k * (maxRank + 1)` steps in `tfn` imply `>= k` steps in `sfn`! -/
theorem blockPath_target_to_source_steps {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (k : Nat) (bT : BlockId) (ρT : ValEnv) (st0 : σ)
      (bT' : BlockId) (ρT' : ValEnv) (stF : σ) (tr : List Trace) (bS : BlockId) (ρS : ValEnv),
      BlockPath O dataEnv tfn (k * (maxRankOf wit.rank + 1)) bT ρT st0 bT' ρT' stF tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kS bS' ρS', k ≤ kS ∧
        BlockPath O dataEnv sfn kS bS ρS st0 bS' ρS' stF tr ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' bT' ρT' := by
  intro k
  induction k with
  | zero =>
    intro bT ρT st0 bT' ρT' stF tr bS ρS hPath hSim
    simp only [Nat.zero_mul] at hPath
    cases hPath with
    | zero => exact ⟨0, bS, ρS, Nat.le_refl 0, BlockPath.zero, hSim⟩
  | succ k' ih =>
    intro bT ρT st0 bT' ρT' stF tr bS ρS hPath hSim
    have hMul : (k' + 1) * (maxRankOf wit.rank + 1) = (maxRankOf wit.rank + 1) + k' * (maxRankOf wit.rank + 1) := by
      rw [Nat.succ_mul, Nat.add_comm]
    rw [hMul] at hPath
    rcases blockPath_split_exact O dataEnv tfn (maxRankOf wit.rank + 1) (k' * (maxRankOf wit.rank + 1))
      bT ρT st0 bT' ρT' stF tr hPath with ⟨bTm, ρTm, stM, tr1, tr2, hP1, hP2, rfl⟩
    have hRankLe : rankOf (mkReshapeCtx sfn tfn wit).rank bT ≤ maxRankOf wit.rank :=
      rankOf_le_maxRankOf wit.rank bT
    rcases blockPath_target_progress_one O dataEnv sfn tfn wit hAllBlks
      (maxRankOf wit.rank) bT ρT st0 bTm ρTm stM tr1 bS ρS hRankLe hP1 hSim
      with ⟨kS1, bS1, ρS1, hGe1, hPS1, hSim1⟩
    rcases ih bTm ρTm stM bT' ρT' stF tr2 bS1 ρS1 hP2 hSim1
      with ⟨kS2, bS2, ρS2, hGe2, hPS2, hSim2⟩
    exact ⟨kS1 + kS2, bS2, ρS2, by omega, blockPath_append O dataEnv sfn hPS1 hPS2, hSim2⟩

/-! ## Source -> Target Termination Simulation (Genuine Existence + Explicit Fuel Bound) -/

theorem evalSteps_pos {σ Trace : Type} {O : RshOracle σ Trace} {dataEnv : List RshDataEntry}
    {fn : RshFn} {n : Nat} {b : BlockId} {ρ : ValEnv} {st0 : σ} {out : RshOutcome} {stF : σ} {tr : List Trace}
    (h : EvalSteps O dataEnv fn n b ρ st0 out stF tr) : 1 ≤ n := by
  cases h <;> omega

def TrapPayMatches (ρ : ValEnv) (pay : Option VarId) (optX : Option Int) : Prop :=
  match pay with
  | none => optX = none
  | some v => ∃ x, ρ v = some x ∧ optX = some x

/-- Source -> Target `matchProgress` collector for terminating executions (`EvalSteps`):
    collects `occF` matching ALL of `remEffsT`, and prepares the exact target terminator step! -/
theorem matchProgress_source_to_target_eval {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness) (ρT0 : ValEnv) :
    ∀ (fuel : Nat) (bS : BlockId) (visited : NatTrie Bool)
      (dag : SymDag) (envS : SymEnv) (occ : Nat)
      (envT : SymEnv) (remEffsT : List EffEvent) (termT : RshTerm) (fidx : FactIdx)
      (nS : Nat) (ρS : ValEnv) (st0 : σ) (out : RshOutcome) (stF : σ) (tr : List Trace)
      (occRes : OccRes),
      matchProgress (mkReshapeCtx sfn tfn wit) fuel bS visited dag envS occ envT remEffsT termT fidx = true →
      EvalSteps O dataEnv sfn nS bS ρS st0 out stF tr →
      DagWf dag →
      EnvMatches envS ρS (evalDag O dataEnv dag ρT0 occRes) →
      EnvLt envS dag.nextId →
      EnvLt envT dag.nextId →
      FactIdxHolds fidx (evalDag O dataEnv dag ρT0 occRes) →
      FactIdxLt fidx dag.nextId →
      (∀ s, occ ≤ s → occRes s = none) →
      ∃ dagF occF st1 tr1,
        DagWf dagF ∧
        DagExtends dag dagF ∧
        OccExtends occRes occF ∧
        EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 tr1 ∧
        match termT with
        | .ret valsT =>
          st1 = stF ∧ tr1 = tr ∧
          ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
            ∃ xsT, evalValArgs ρT1 valsT = some xsT ∧ out = .ret xsT
        | .trap kT payT =>
          st1 = stF ∧ tr1 = tr ∧
          ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
            ∃ optX, TrapPayMatches ρT1 payT optX ∧ out = .trap kT optX
        | .tailcall aT fT argsT =>
          st1 = stF ∧ tr1 = tr ∧
          ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
            ∃ xsT, evalValArgs ρT1 argsT = some xsT ∧ out = .tailcall aT fT xsT
        | .jmp tSucc tArgs =>
          ∃ nS' bS' ρS' tr2,
            nS' < nS ∧ tr = tr1 ++ tr2 ∧
            EvalSteps O dataEnv sfn nS' bS' ρS' st1 out stF tr2 ∧
            ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
              ∃ tblkSucc xsT,
                findBlock tfn.blocks tSucc = some tblkSucc ∧
                evalValArgs ρT1 tArgs = some xsT ∧
                xsT.length = tblkSucc.params.length ∧
                SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' tSucc (bindValList tblkSucc.params xsT ρT1)
        | .br cT tB tA fB fA =>
          ∃ nS' bS' ρS' tr2,
            nS' < nS ∧ tr = tr1 ++ tr2 ∧
            EvalSteps O dataEnv sfn nS' bS' ρS' st1 out stF tr2 ∧
            ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
              ∃ cv tblkSucc xsT,
                ρT1 cT = some cv ∧
                findBlock tfn.blocks (if wordTrue cv then tB else fB) = some tblkSucc ∧
                evalValArgs ρT1 (if wordTrue cv then tA else fA) = some xsT ∧
                xsT.length = tblkSucc.params.length ∧
                SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS'
                  (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1) := by
  intro fuel
  induction fuel with
  | zero => intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h; simp [matchProgress] at h
  | succ fuel ih =>
    intro bS visited dag envS occ envT remEffsT termT fidx nS ρS st0 out stF tr occRes
          hMP hEvS hWf hES hLtS hLtT hFidx hFidxLt hNone
    unfold matchProgress at hMP
    cases hVis : NatTrie.lookup visited bS with
    | some _ => simp [hVis] at hMP
    | none =>
      simp only [hVis, mkReshapeCtx, lookup_buildBlockMap] at hMP
      cases hFindS : findBlock sfn.blocks bS with
      | none => simp [hFindS] at hMP
      | some sblk =>
        cases hSymS : symExecInsts false sblk.insts dag envS occ with
        | none => simp [hFindS, hSymS] at hMP
        | some quad =>
          rcases quad with ⟨dag1, envS1, effsS1, occ1⟩
          cases hStrip : stripEffPrefix effsS1 remEffsT with
          | none => simp [hFindS, hSymS, hStrip] at hMP
          | some remAfter =>
            simp only [hFindS, hSymS, hStrip] at hMP
            have hRemEq := stripEffPrefix_sound effsS1 remEffsT remAfter hStrip
            -- Extract the first source `stepBlock` from `hEvS`:
            have hStepEx : ∃ resS, stepBlock O dataEnv sfn bS ρS st0 = some resS := by
              cases hEvS with
              | one hs => exact ⟨_, hs⟩
              | more hs _ => exact ⟨_, hs⟩
            rcases hStepEx with ⟨resS, hStepS⟩
            unfold stepBlock at hStepS
            rw [hFindS] at hStepS
            cases hExecS : execInsts O dataEnv sblk.insts ρS st0 with
            | none => simp [hExecS] at hStepS
            | some tripleS =>
              rcases tripleS with ⟨ρS1, stMid, tr1⟩
              simp only [hExecS] at hStepS
              rcases symExecInsts_collect O dataEnv ρT0 false sblk.insts dag dag1 envS envS1 occ occ1 effsS1
                ρS ρS1 st0 stMid tr1 occRes hSymS hExecS hWf hES hLtS hNone
                with ⟨occRes1, hOcc1, hWf1, hExtD1, hExtO1, hNone1, hES1, hLtS1, hEff1, hEffLt1, _⟩
              have hLtT1 : EnvLt envT dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtT v d hF) hExtD1.1
              have hFidx1 : FactIdxHolds fidx (evalDag O dataEnv dag1 ρT0 occRes1) :=
                factIdxHolds_mono hWf hExtD1 hExtO1 hFidx hFidxLt
              have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt d b hF) hExtD1.1
              -- Helper when source takes a threaded `.next` step into `ih`:
              have hThreadNext : ∀ (sSucc : BlockId) (sArgs : List VarId) (sblk2 : RshBlock) (sArgIds : List DagId)
                  (xsS : List Int) (nS' : Nat) (trRest : List Trace),
                  nS = nS' + 1 →
                  tr = tr1 ++ trRest →
                  evalVarIds envS1 sArgs = some sArgIds →
                  mapMOpt (evalDag O dataEnv dag1 ρT0 occRes1) sArgIds = some xsS →
                  sArgs.length = sblk2.params.length →
                  EvalSteps O dataEnv sfn nS' sSucc (bindValList sblk2.params xsS ρS1) stMid out stF trRest →
                  matchProgress (mkReshapeCtx sfn tfn wit) fuel sSucc (NatTrie.insert visited bS true) dag1
                    (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx = true →
                  ∃ dagF occF st1 tr1',
                    DagWf dagF ∧ DagExtends dag dagF ∧ OccExtends occRes occF ∧
                    EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 tr1' ∧
                    match termT with
                    | .ret valsT =>
                      st1 = stF ∧ tr1' = tr ∧
                      ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                        ∃ xsT, evalValArgs ρT1 valsT = some xsT ∧ out = .ret xsT
                    | .trap kT payT =>
                      st1 = stF ∧ tr1' = tr ∧
                      ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                        ∃ optX, TrapPayMatches ρT1 payT optX ∧ out = .trap kT optX
                    | .tailcall aT fT argsT =>
                      st1 = stF ∧ tr1' = tr ∧
                      ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                        ∃ xsT, evalValArgs ρT1 argsT = some xsT ∧ out = .tailcall aT fT xsT
                    | .jmp tSucc tArgs =>
                      ∃ nS'' bS' ρS' tr2,
                        nS'' < nS ∧ tr = tr1' ++ tr2 ∧
                        EvalSteps O dataEnv sfn nS'' bS' ρS' st1 out stF tr2 ∧
                        ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                          ∃ tblkSucc xsT,
                            findBlock tfn.blocks tSucc = some tblkSucc ∧
                            evalValArgs ρT1 tArgs = some xsT ∧
                            xsT.length = tblkSucc.params.length ∧
                            SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' tSucc (bindValList tblkSucc.params xsT ρT1)
                    | .br cT tB tA fB fA =>
                      ∃ nS'' bS' ρS' tr2,
                        nS'' < nS ∧ tr = tr1' ++ tr2 ∧
                        EvalSteps O dataEnv sfn nS'' bS' ρS' st1 out stF tr2 ∧
                        ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                          ∃ cv tblkSucc xsT,
                            ρT1 cT = some cv ∧
                            findBlock tfn.blocks (if wordTrue cv then tB else fB) = some tblkSucc ∧
                            evalValArgs ρT1 (if wordTrue cv then tA else fA) = some xsT ∧
                            xsT.length = tblkSucc.params.length ∧
                            SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS'
                              (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1) := by
                intro sSucc sArgs sblk2 sArgIds xsS nS' trRest hnS htr hIds2 hMap2 hLen2 hEvRest hNextMP
                have hIdLen : sblk2.params.length = sArgIds.length := by
                  rw [← hLen2, evalVarIds_length envS1 sArgs sArgIds hIds2]
                have hES2 := envMatches_bindSimParams envS1 ρS1 _ hES1 sblk2.params sArgIds xsS hIdLen hMap2
                have hLtS2 := bindSimParams_lt envS1 dag1.nextId hLtS1 sblk2.params sArgIds
                  (evalVarIds_lt envS1 dag1.nextId hLtS1 sArgs sArgIds hIds2)
                rcases ih sSucc (NatTrie.insert visited bS true) dag1 (bindSimParams sblk2.params sArgIds envS1) occ1
                  envT remAfter termT fidx nS' (bindValList sblk2.params xsS ρS1) stMid out stF trRest occRes1
                  hNextMP hEvRest hWf1 hES2 hLtS2 hLtT1 hFidx1 hFidxLt1 hNone1
                  with ⟨dagF, occF, st1, trMid, hWfF, hExtDF, hExtOF, hEffTail, hBody⟩
                have hEffPrefF := effLogMatches_mono hWf1 hExtDF hExtOF occ effsS1 st0 stMid tr1 hEff1 hEffLt1
                have hEffAll : EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 (tr1 ++ trMid) := by
                  rw [hRemEq]; rw [hOcc1] at hEffTail
                  exact effLogMatches_append occ effsS1 remAfter st0 stMid st1 tr1 trMid hEffPrefF hEffTail
                refine ⟨dagF, occF, st1, tr1 ++ trMid, hWfF, dagExtends_trans hExtD1 hExtDF,
                        occExtends_trans hExtO1 hExtOF, hEffAll, ?_⟩
                cases termT with
                | ret _ =>
                  rcases hBody with ⟨hSt, hTr, hAll⟩
                  exact ⟨hSt, by rw [htr, hTr], hAll⟩
                | trap _ _ =>
                  rcases hBody with ⟨hSt, hTr, hAll⟩
                  exact ⟨hSt, by rw [htr, hTr], hAll⟩
                | tailcall _ _ _ =>
                  rcases hBody with ⟨hSt, hTr, hAll⟩
                  exact ⟨hSt, by rw [htr, hTr], hAll⟩
                | jmp _ _ =>
                  rcases hBody with ⟨nS'', bS', ρS', tr2, hlt, hTr, hEv2, hAll⟩
                  exact ⟨nS'', bS', ρS', tr2, by omega, by rw [htr, hTr, List.append_assoc], hEv2, hAll⟩
                | br _ _ _ _ _ =>
                  rcases hBody with ⟨nS'', bS', ρS', tr2, hlt, hTr, hEv2, hAll⟩
                  exact ⟨nS'', bS', ρS', tr2, by omega, by rw [htr, hTr, List.append_assoc], hEv2, hAll⟩
              cases hTermS : sblk.term with
              | ret valsS =>
                cases termT with
                | ret valsT =>
                  simp only [hTermS, Bool.and_eq_true] at hMP
                  rcases hMP with ⟨hEmpty, hEvalBoth⟩
                  have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                  subst hRemNil; rw [List.append_nil] at hRemEq
                  cases hDS : evalVarIds envS1 valsS with
                  | none => simp [hDS] at hEvalBoth
                  | some dsS =>
                    cases hDT : evalVarIds envT valsT with
                    | none => simp [hDS, hDT] at hEvalBoth
                    | some dsT =>
                      simp [hDS, hDT] at hEvalBoth; subst hEvalBoth
                      rcases evalVarIds_matches envS1 ρS1 _ hES1 valsS dsS hDS with ⟨xsS, hXS, hMapS⟩
                      have hStepEq : stepBlock O dataEnv sfn bS ρS st0 = some (.done (.ret xsS) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS, hXS]
                      cases hEvS with
                      | one hs1 =>
                        rw [hStepEq] at hs1; injection hs1 with hd; injection hd with hOut hSt hTr
                        subst hOut; subst hSt; subst hTr
                        refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1, rfl, rfl, ?_⟩
                        intro ρT1 hET1
                        rcases evalVarIds_matches envT ρT1 _ hET1 valsT dsS hDT with ⟨xsT, hXT, hMapT⟩
                        rw [hMapS] at hMapT; injection hMapT with hEq; subst hEq
                        exact ⟨xsS, hXT, rfl⟩
                      | more hs1 _ => rw [hStepEq] at hs1; cases hs1
                | _ => simp [hTermS] at hMP
              | trap kS payS =>
                cases termT with
                | trap kT payT =>
                  simp only [hTermS, Bool.and_eq_true] at hMP
                  rcases hMP with ⟨⟨hEmpty, hKEq⟩, hPay⟩
                  have hK : kS = kT := eq_of_beq hKEq; subst hK
                  have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                  subst hRemNil; rw [List.append_nil] at hRemEq
                  cases payS with
                  | none =>
                    cases payT with
                    | none =>
                      have hStepEq : stepBlock O dataEnv sfn bS ρS st0 = some (.done (.trap kS none) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS]
                      cases hEvS with
                      | one hs1 =>
                        rw [hStepEq] at hs1; injection hs1 with hd; injection hd with hOut hSt hTr
                        subst hOut; subst hSt; subst hTr
                        refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1, rfl, rfl, ?_⟩
                        intro _ _; exact ⟨none, rfl, rfl⟩
                      | more hs1 _ => rw [hStepEq] at hs1; cases hs1
                    | some _ => simp at hPay
                  | some vS =>
                    cases payT with
                    | none => simp at hPay
                    | some vT =>
                      cases hDS : NatTrie.lookup envS1 vS with
                      | none => simp [hDS] at hPay
                      | some dS =>
                        cases hDT : NatTrie.lookup envT vT with
                        | none => simp [hDS, hDT] at hPay
                        | some dT =>
                          simp [hDS, hDT] at hPay; subst hPay
                          rcases hES1 vS dS hDS with ⟨hRSv, hNe⟩
                          cases hv : evalDag O dataEnv dag1 ρT0 occRes1 dS with
                          | none => exact absurd hv hNe
                          | some x =>
                            have hStepEq : stepBlock O dataEnv sfn bS ρS st0 = some (.done (.trap kS (some x)) stMid tr1) := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRSv, hv]
                            cases hEvS with
                            | one hs1 =>
                              rw [hStepEq] at hs1; injection hs1 with hd; injection hd with hOut hSt hTr
                              subst hOut; subst hSt; subst hTr
                              refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1, rfl, rfl, ?_⟩
                              intro ρT1 hET1
                              rcases hET1 vT dS hDT with ⟨hRTv, _⟩
                              exact ⟨some x, ⟨x, by rw [hRTv, hv], rfl⟩, rfl⟩
                            | more hs1 _ => rw [hStepEq] at hs1; cases hs1
                | _ => simp [hTermS] at hMP
              | tailcall aS fS argsS =>
                cases termT with
                | tailcall aT fT argsT =>
                  simp only [hTermS, Bool.and_eq_true] at hMP
                  rcases hMP with ⟨⟨⟨hEmpty, hAEq⟩, hFEq⟩, hArgsBoth⟩
                  have hA : aS = aT := eq_of_beq hAEq; subst hA
                  have hF : fS = fT := eq_of_beq hFEq; subst hF
                  have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                  subst hRemNil; rw [List.append_nil] at hRemEq
                  cases hDS : evalVarIds envS1 argsS with
                  | none => simp [hDS] at hArgsBoth
                  | some dsS =>
                    cases hDT : evalVarIds envT argsT with
                    | none => simp [hDS, hDT] at hArgsBoth
                    | some dsT =>
                      simp [hDS, hDT] at hArgsBoth; subst hArgsBoth
                      rcases evalVarIds_matches envS1 ρS1 _ hES1 argsS dsS hDS with ⟨xsS, hXS, hMapS⟩
                      have hStepEq : stepBlock O dataEnv sfn bS ρS st0 = some (.done (.tailcall aS fS xsS) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS, hXS]
                      cases hEvS with
                      | one hs1 =>
                        rw [hStepEq] at hs1; injection hs1 with hd; injection hd with hOut hSt hTr
                        subst hOut; subst hSt; subst hTr
                        refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1, rfl, rfl, ?_⟩
                        intro ρT1 hET1
                        rcases evalVarIds_matches envT ρT1 _ hET1 argsT dsS hDT with ⟨xsT, hXT, hMapT⟩
                        rw [hMapS] at hMapT; injection hMapT with hEq; subst hEq
                        exact ⟨xsS, hXT, rfl⟩
                      | more hs1 _ => rw [hStepEq] at hs1; cases hs1
                | _ => simp [hTermS] at hMP
              | jmp sSucc sArgs =>
                cases termT with
                | jmp tSucc tArgs =>
                  simp only [hTermS] at hMP
                  split at hMP
                  · simp only [Bool.and_eq_true] at hMP
                    rcases hMP with ⟨hEmpty, hEdgeOk⟩
                    have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                    subst hRemNil; rw [List.append_nil] at hRemEq
                    -- Extract source edge info from `hEdgeOk` even before `ρT1`!
                    unfold checkReshapeEdge at hEdgeOk
                    simp only [lookup_buildBlockMap] at hEdgeOk
                    cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
                    | none => simp [hOrig] at hEdgeOk
                    | some origT =>
                      cases hFT : findBlock tfn.blocks tSucc with
                      | none => simp [hOrig, hFT] at hEdgeOk
                      | some tblkSucc =>
                        cases hTIds : evalVarIds envT tArgs with
                        | none => simp [hOrig, hFT, hTIds] at hEdgeOk
                        | some tArgIds =>
                          simp only [hOrig, hFT, hTIds] at hEdgeOk
                          split at hEdgeOk
                          · cases hEdgeOk
                          · rename_i hLenT
                            have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
                            cases hFS2 : findBlock sfn.blocks sSucc with
                            | none => simp [hFS2] at hEdgeOk
                            | some sblkSucc =>
                              cases hSIds : evalVarIds envS1 sArgs with
                              | none => simp [hFS2, hSIds] at hEdgeOk
                              | some sArgIds =>
                                simp only [hFS2, hSIds, Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdgeOk
                                rcases hEdgeOk with ⟨hOrigEq, hSLen, hRenOk, hInvOk⟩
                                rw [hOrigEq] at hOrig
                                rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hSIds with ⟨xsS, hEvalS2, hMapS2⟩
                                have hSIdLen : sblkSucc.params.length = sArgIds.length := by
                                  rw [← hSLen, evalVarIds_length envS1 sArgs sArgIds hSIds]
                                have hXsSLen : xsS.length = sblkSucc.params.length := by
                                  rw [mapMOpt_length _ sArgIds xsS hMapS2, ← hSIdLen]
                                have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                    some (.next sSucc (bindValList sblkSucc.params xsS ρS1) stMid tr1) := by
                                  simp [stepBlock, hFindS, hExecS, hTermS, hFS2, hEvalS2, hXsSLen]
                                cases hEvS with
                                | one hs1 => rw [hStepEq] at hs1; cases hs1
                                | more hs1 hEvRest =>
                                  rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                                  subst hB; subst hR; subst hSt; subst hTr
                                  refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1,
                                          _, sSucc, bindValList sblkSucc.params xsS ρS1, _, Nat.lt_succ_self _, rfl, hEvRest, ?_⟩
                                  intro ρT1 hET1
                                  rcases evalVarIds_matches envT ρT1 _ hET1 tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
                                  have hTIdLen : tblkSucc.params.length = tArgIds.length := by
                                    rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
                                  have hXsTLen : xsT.length = tblkSucc.params.length := by
                                    rw [mapMOpt_length _ tArgIds xsT hMapT, ← hTIdLen]
                                  have hETPost := envMatches_bindSimParams envT ρT1 _ hET1 tblkSucc.params tArgIds xsT hTIdLen hMapT
                                  have hESPost := envMatches_bindSimParams envS1 ρS1 _ hES1 sblkSucc.params sArgIds xsS hSIdLen hMapS2
                                  exact ⟨tblkSucc, xsT, hFT, hEvalT, hXsTLen,
                                         ⟨⟨sblkSucc, hFS2⟩, ⟨tblkSucc, hFT⟩, hOrig,
                                          checkRenBindings_sound _ _ _ _ _ hESPost hETPost _ hRenOk,
                                          checkInvEntailed_sound hWf1 hWf1 (dagExtends_refl dag1) hETPost hFidx1 _ hInvOk⟩⟩
                  · cases hFind2 : findBlock sfn.blocks sSucc with
                    | none => simp [hFind2] at hMP
                    | some sblk2 =>
                      cases hIds2 : evalVarIds envS1 sArgs with
                      | none => simp [hFind2, hIds2] at hMP
                      | some sArgIds =>
                        simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                        rcases hMP with ⟨hLen2, hNextMP⟩
                        rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                        have hXsLen : xsS.length = sblk2.params.length := by
                          rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                        have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                            some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                          simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                        cases hEvS with
                        | one hs1 => rw [hStepEq] at hs1; cases hs1
                        | more hs1 hEvRest =>
                          rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                          subst hB; subst hR; subst hSt; subst hTr
                          exact hThreadNext sSucc sArgs sblk2 sArgIds xsS _ _ rfl rfl hIds2 hMapS2 hLen2 hEvRest hNextMP
                | _ =>
                  simp only [hTermS] at hMP
                  cases hFind2 : findBlock sfn.blocks sSucc with
                  | none => simp [hFind2] at hMP
                  | some sblk2 =>
                    cases hIds2 : evalVarIds envS1 sArgs with
                    | none => simp [hFind2, hIds2] at hMP
                    | some sArgIds =>
                      simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                      rcases hMP with ⟨hLen2, hNextMP⟩
                      rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                      have hXsLen : xsS.length = sblk2.params.length := by
                        rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                      have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                          some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                        simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                      cases hEvS with
                      | one hs1 => rw [hStepEq] at hs1; cases hs1
                      | more hs1 hEvRest =>
                        rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                        subst hB; subst hR; subst hSt; subst hTr
                        exact hThreadNext sSucc sArgs sblk2 sArgIds xsS _ _ rfl rfl hIds2 hMapS2 hLen2 hEvRest hNextMP
              | br cS tS tAS fS fAS =>
                cases termT with
                | br cT tB tA fB fA =>
                  simp only [hTermS] at hMP
                  cases hDS : NatTrie.lookup envS1 cS with
                  | none => simp [hDS] at hMP
                  | some dS =>
                    cases hDT : NatTrie.lookup envT cT with
                    | none => simp [hDS, hDT] at hMP
                    | some dT =>
                      simp only [hDS, hDT] at hMP
                      by_cases hRemE : remAfter.isEmpty = true
                      · have hRemNil : remAfter = [] := List.isEmpty_iff.mp hRemE
                        rw [hRemE] at hMP; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hMP
                        clear hThreadNext; subst hRemNil; rw [List.append_nil] at hRemEq
                        simp only [hTermS, hDS, hDT, List.isEmpty_nil, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hMP
                        rcases hES1 cS dS hDS with ⟨hRS_c, hNeS⟩
                        cases hValS : evalDag O dataEnv dag1 ρT0 occRes1 dS with
                        | none => exact absurd hValS hNeS
                        | some cs =>
                          have hRSc : ρS1 cS = some cs := by rw [hRS_c, hValS]
                          -- Helper to extract source step and build the target-side closure from an edge check:
                          have hBrArm : ∀ (sSucc : BlockId) (sArgs : List VarId) (tSucc : BlockId) (tArgs : List VarId)
                              (wantT : Bool) (hCondS : (if wordTrue cs then (tS, tAS) else (fS, fAS)) = (sSucc, sArgs)),
                              checkReshapeEdge (mkReshapeCtx sfn tfn wit) dag1 (.step sSucc sArgs) tSucc tArgs envS1 envT (NatTrie.insert fidx dT wantT) = true →
                              (∀ ρT1 cv, EnvMatches envT ρT1 (evalDag O dataEnv dag1 ρT0 occRes1) → ρT1 cT = some cv →
                                wordTrue cv = wantT ∧ (if wordTrue cv then tB else fB) = tSucc ∧ (if wordTrue cv then tA else fA) = tArgs) →
                              ∃ dagF occF st1 tr1',
                                DagWf dagF ∧ DagExtends dag dagF ∧ OccExtends occRes occF ∧
                                EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 tr1' ∧
                                ∃ nS' bS' ρS' tr2,
                                  nS' < nS ∧ tr = tr1' ++ tr2 ∧
                                  EvalSteps O dataEnv sfn nS' bS' ρS' st1 out stF tr2 ∧
                                  ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
                                    ∃ cv tblkSucc xsT,
                                      ρT1 cT = some cv ∧
                                      findBlock tfn.blocks (if wordTrue cv then tB else fB) = some tblkSucc ∧
                                      evalValArgs ρT1 (if wordTrue cv then tA else fA) = some xsT ∧
                                      xsT.length = tblkSucc.params.length ∧
                                      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS'
                                        (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1) := by
                            intro sSucc sArgs tSucc tArgs wantT hCondS hEdgeOk hMatchT
                            unfold checkReshapeEdge at hEdgeOk
                            simp only [mkReshapeCtx, lookup_buildBlockMap] at hEdgeOk
                            cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
                            | none => simp [hOrig] at hEdgeOk
                            | some origT =>
                              cases hFT : findBlock tfn.blocks tSucc with
                              | none => simp [hOrig, hFT] at hEdgeOk
                              | some tblkSucc =>
                                cases hTIds : evalVarIds envT tArgs with
                                | none => simp [hOrig, hFT, hTIds] at hEdgeOk
                                | some tArgIds =>
                                  simp only [hOrig, hFT, hTIds] at hEdgeOk
                                  split at hEdgeOk
                                  · cases hEdgeOk
                                  · rename_i hLenT
                                    have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
                                    cases hFS2 : findBlock sfn.blocks sSucc with
                                    | none => simp [hFS2] at hEdgeOk
                                    | some sblkSucc =>
                                      cases hSIds : evalVarIds envS1 sArgs with
                                      | none => simp [hFS2, hSIds] at hEdgeOk
                                      | some sArgIds =>
                                        simp only [hFS2, hSIds, Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdgeOk
                                        rcases hEdgeOk with ⟨hOrigEq, hSLen, hRenOk, hInvOk⟩
                                        rw [hOrigEq] at hOrig
                                        rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hSIds with ⟨xsS, hEvalS2, hMapS2⟩
                                        have hSIdLen : sblkSucc.params.length = sArgIds.length := by
                                          rw [← hSLen, evalVarIds_length envS1 sArgs sArgIds hSIds]
                                        have hXsSLen : xsS.length = sblkSucc.params.length := by
                                          rw [mapMOpt_length _ sArgIds xsS hMapS2, ← hSIdLen]
                                        have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                            some (.next sSucc (bindValList sblkSucc.params xsS ρS1) stMid tr1) := by
                                          simp only [stepBlock, hFindS, hExecS, hTermS, hRSc]
                                          rw [hCondS]
                                          simp [hFS2, hEvalS2, hXsSLen]
                                        cases hEvS with
                                        | one hs1 => rw [hStepEq] at hs1; cases hs1
                                        | more hs1 hEvRest =>
                                          rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                                          subst hB; subst hR; subst hSt; subst hTr
                                          refine ⟨dag1, occRes1, stMid, tr1, hWf1, hExtD1, hExtO1, by rw [hRemEq]; exact hEff1,
                                                  _, sSucc, bindValList sblkSucc.params xsS ρS1, _, Nat.lt_succ_self _, rfl, hEvRest, ?_⟩
                                          intro ρT1 hET1
                                          rcases hET1 cT dT hDT with ⟨hRTc, hNeT⟩
                                          cases hValT : evalDag O dataEnv dag1 ρT0 occRes1 dT with
                                          | none => exact absurd hValT hNeT
                                          | some cv =>
                                            have hRTc' : ρT1 cT = some cv := by rw [hRTc, hValT]
                                            rcases hMatchT ρT1 cv hET1 hRTc' with ⟨hWant, hBlkEq, hArgsEq⟩
                                            have hFidxExt : FactIdxHolds (NatTrie.insert fidx dT wantT) (evalDag O dataEnv dag1 ρT0 occRes1) := by
                                              intro d' b' hF
                                              by_cases hd : d' = dT
                                              · subst hd; rw [NatTrie.lookup_insert_same] at hF; injection hF with hb; subst hb
                                                exact ⟨cv, hValT, hWant⟩
                                              · rw [NatTrie.lookup_insert_other fidx d' dT wantT hd] at hF; exact hFidx1 d' b' hF
                                            rcases evalVarIds_matches envT ρT1 _ hET1 tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
                                            have hTIdLen : tblkSucc.params.length = tArgIds.length := by
                                              rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
                                            have hXsTLen : xsT.length = tblkSucc.params.length := by
                                              rw [mapMOpt_length _ tArgIds xsT hMapT, ← hTIdLen]
                                            have hETPost := envMatches_bindSimParams envT ρT1 _ hET1 tblkSucc.params tArgIds xsT hTIdLen hMapT
                                            have hESPost := envMatches_bindSimParams envS1 ρS1 _ hES1 sblkSucc.params sArgIds xsS hSIdLen hMapS2
                                            refine ⟨cv, tblkSucc, xsT, hRTc', by rw [hBlkEq]; exact hFT, by rw [hArgsEq]; exact hEvalT, hXsTLen, ?_⟩
                                            rw [hBlkEq]
                                            exact ⟨⟨sblkSucc, hFS2⟩, ⟨tblkSucc, hFT⟩, hOrig,
                                                   checkRenBindings_sound _ _ _ _ _ hESPost hETPost _ hRenOk,
                                                   checkInvEntailed_sound hWf1 hWf1 (dagExtends_refl dag1) hETPost hFidxExt _ hInvOk⟩
                          by_cases hEqD : (dT == dS) = true
                          · rw [hEqD] at hMP; simp only [↓reduceIte, Bool.and_eq_true] at hMP
                            have hDEq : dT = dS := eq_of_beq hEqD
                            rcases hMP with ⟨hTrueE, hFalseE⟩
                            cases hCond : wordTrue cs with
                            | true =>
                              refine hBrArm tS tAS tB tA true (by simp [hCond]) hTrueE ?_
                              intro ρT1 cv hET1 hRTc
                              rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                              rw [hDEq] at hEqT
                              rw [hRTc, hValS] at hEqT; injection hEqT with hcv; subst hcv
                              simp [hCond]
                            | false =>
                              refine hBrArm fS fAS fB fA false (by simp [hCond]) hFalseE ?_
                              intro ρT1 cv hET1 hRTc
                              rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                              rw [hDEq] at hEqT
                              rw [hRTc, hValS] at hEqT; injection hEqT with hcv; subst hcv
                              simp [hCond]
                          · have hEqDF : (dT == dS) = false := Bool.eq_false_iff.mpr hEqD
                            rw [hEqDF] at hMP; simp only [Bool.false_eq_true, ↓reduceIte] at hMP
                            by_cases hPol : isPolarInverted dag1 dT dS = true
                            · rw [hPol] at hMP; simp only [↓reduceIte, Bool.and_eq_true] at hMP
                              rcases hMP with ⟨hTrueE, hFalseE⟩
                              cases hCond : wordTrue cs with
                              | true =>
                                refine hBrArm tS tAS fB fA false (by simp [hCond]) hFalseE ?_
                                intro ρT1 cv hET1 hRTc
                                rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                have hVT : evalDag O dataEnv dag1 ρT0 occRes1 dT = some cv := by rw [← hEqT, hRTc]
                                have hInv := isPolarInverted_sound hWf1 hWf1 (dagExtends_refl dag1) hPol hVT hValS
                                rw [hCond] at hInv; simp [hInv]
                              | false =>
                                refine hBrArm fS fAS tB tA true (by simp [hCond]) hTrueE ?_
                                intro ρT1 cv hET1 hRTc
                                rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                have hVT : evalDag O dataEnv dag1 ρT0 occRes1 dT = some cv := by rw [← hEqT, hRTc]
                                have hInv := isPolarInverted_sound hWf1 hWf1 (dagExtends_refl dag1) hPol hVT hValS
                                rw [hCond] at hInv; simp [hInv]
                            · rw [Bool.eq_false_iff.mpr hPol] at hMP; simp at hMP
                      · rw [Bool.eq_false_iff.mpr hRemE] at hMP; simp at hMP
                | _ =>
                  simp only [hTermS] at hMP
                  cases hDS : NatTrie.lookup envS1 cS with
                  | none => simp [hDS] at hMP
                  | some dS =>
                    simp only [hDS] at hMP
                    rcases hES1 cS dS hDS with ⟨hEqS, _⟩
                    split at hMP
                    · rename_i hKnownT
                      rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownT with ⟨cs, hValS, hBoolT⟩
                      have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                      cases hFind2 : findBlock sfn.blocks tS with
                      | none => simp [hFind2] at hMP
                      | some sblk2 =>
                        cases hIds2 : evalVarIds envS1 tAS with
                        | none => simp [hFind2, hIds2] at hMP
                        | some sArgIds =>
                          simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                          rcases hMP with ⟨hLen2, hNextMP⟩
                          rcases evalVarIds_matches envS1 ρS1 _ hES1 tAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                          have hXsLen : xsS.length = sblk2.params.length := by
                            rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 tAS sArgIds hIds2, hLen2]
                          have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                              some (.next tS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                            simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolT, hFind2, hEvalS2, hXsLen]
                          cases hEvS with
                          | one hs1 => rw [hStepEq] at hs1; cases hs1
                          | more hs1 hEvRest =>
                            rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                            subst hB; subst hR; subst hSt; subst hTr
                            exact hThreadNext tS tAS sblk2 sArgIds xsS _ _ rfl rfl hIds2 hMapS2 hLen2 hEvRest hNextMP
                    · split at hMP
                      · rename_i hKnownF
                        rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownF with ⟨cs, hValS, hBoolF⟩
                        have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                        cases hFind2 : findBlock sfn.blocks fS with
                        | none => simp [hFind2] at hMP
                        | some sblk2 =>
                          cases hIds2 : evalVarIds envS1 fAS with
                          | none => simp [hFind2, hIds2] at hMP
                          | some sArgIds =>
                            simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                            rcases hMP with ⟨hLen2, hNextMP⟩
                            rcases evalVarIds_matches envS1 ρS1 _ hES1 fAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                            have hXsLen : xsS.length = sblk2.params.length := by
                              rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 fAS sArgIds hIds2, hLen2]
                            have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                some (.next fS (bindValList sblk2.params xsS ρS1) stMid tr1) := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolF, hFind2, hEvalS2, hXsLen]
                            cases hEvS with
                            | one hs1 => rw [hStepEq] at hs1; cases hs1
                            | more hs1 hEvRest =>
                              rw [hStepEq] at hs1; injection hs1 with hn; injection hn with hB hR hSt hTr
                              subst hB; subst hR; subst hSt; subst hTr
                              exact hThreadNext fS fAS sblk2 sArgIds xsS _ _ rfl rfl hIds2 hMapS2 hLen2 hEvRest hNextMP
                      · cases hMP

/-- Genuine Source -> Target multi-step termination existence WITH explicit linear fuel bound
    `nT <= (nS - 1) * (maxRank + 1) + (r + 1)` by nested induction on `(fuelS, rank(bT))`! -/
theorem evalSteps_source_to_target_aux {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (fuelS r nS : Nat) (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ)
      (out : RshOutcome) (stF : σ) (tr : List Trace),
      nS ≤ fuelS →
      rankOf (mkReshapeCtx sfn tfn wit).rank bT ≤ r →
      EvalSteps O dataEnv sfn nS bS ρS st0 out stF tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ nT, nT ≤ (nS - 1) * (maxRankOf wit.rank + 1) + (r + 1) ∧
            EvalSteps O dataEnv tfn nT bT ρT st0 out stF tr := by
  intro fuelS
  induction fuelS with
  | zero =>
    intro _ nS _ _ _ _ _ _ _ _ hle _ hEvS _
    have hPos := evalSteps_pos hEvS
    omega
  | succ fuelS ihOuter =>
    intro r
    induction r with
    | zero =>
      intro nS bS bT ρS ρT st0 out stF tr hLeS hRank hEvS hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk
      rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hNotStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) = false := by
          cases tblk.term with
          | jmp tSucc _ =>
            have h0 : rankOf (mkReshapeCtx sfn tfn wit).rank bT = 0 := by omega
            simp [h0]
          | _ => rfl
        rw [hNotStut] at hBlkOk; simp only [Bool.false_eq_true, ↓reduceIte] at hBlkOk
        cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
        | none => simp [hSymT] at hBlkOk
        | some quad =>
          rcases quad with ⟨dag1, envT1, effsT, occ1⟩
          simp only [hSymT] at hBlkOk
          rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
            with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
          have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
          have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
          have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
          have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
          rcases matchProgress_source_to_target_eval O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
            envS0 0 envT1 effsT tblk.term fidx nS ρS st0 out stF tr (fun _ => none)
            hBlkOk hEvS hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
            with ⟨dagF, occF, st1, tr1, hWfF, hExtDF, hExtOF, hEffAll, hBody⟩
          have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
          rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
            ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
            with ⟨ρT1, hExecT, hET1⟩
          cases hTermT : tblk.term with
          | ret valsT =>
            simp only [hTermT] at hBody
            rcases hBody with ⟨rfl, rfl, hFn⟩
            rcases hFn ρT1 hET1 with ⟨xsT, hXT, rfl⟩
            exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hXT])⟩
          | trap kT payT =>
            simp only [hTermT] at hBody
            rcases hBody with ⟨rfl, rfl, hFn⟩
            rcases hFn ρT1 hET1 with ⟨optX, hOpt, rfl⟩
            cases payT with
            | none =>
              subst hOpt
              exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT])⟩
            | some vT =>
              rcases hOpt with ⟨x, hRv, rfl⟩
              exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hRv])⟩
          | tailcall aT fT argsT =>
            simp only [hTermT] at hBody
            rcases hBody with ⟨rfl, rfl, hFn⟩
            rcases hFn ρT1 hET1 with ⟨xsT, hXT, rfl⟩
            exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hXT])⟩
          | jmp tSucc tArgs =>
            simp only [hTermT] at hBody
            rcases hBody with ⟨nS', bS', ρS', tr2, hltS, rfl, hEvS', hFn⟩
            rcases hFn ρT1 hET1 with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
            have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st1 tr1) := by
              simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
            rcases ihOuter (maxRankOf wit.rank) nS' bS' tSucc ρS' (bindValList tblkSucc.params xsT ρT1) st1 out stF tr2
              (by omega) (rankOf_le_maxRankOf wit.rank tSucc) hEvS' hSim'
              with ⟨nT', hBound', hEvT'⟩
            have hPos' := evalSteps_pos hEvS'
            have hMulLe : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) ≤ (nS - 1) * (maxRankOf wit.rank + 1) := by
              have h1 : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) = nS' * (maxRankOf wit.rank + 1) := by
                cases nS' with
                | zero => omega
                | succ m => rw [Nat.succ_sub_one, Nat.succ_mul]
              rw [h1]
              exact Nat.mul_le_mul_right _ (by omega)
            exact ⟨nT' + 1, by omega, EvalSteps.more hStepT hEvT'⟩
          | br cT tB tA fB fA =>
            simp only [hTermT] at hBody
            rcases hBody with ⟨nS', bS', ρS', tr2, hltS, rfl, hEvS', hFn⟩
            rcases hFn ρT1 hET1 with ⟨cv, tblkSucc, xsT, hCv, hFT2, hXT, hLenT, hSim'⟩
            have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                some (.next (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1) st1 tr1) := by
              by_cases hCond : wordTrue cv = true
              · simp [stepBlock, hFindT, hExecT, hTermT, hCv, hCond] at hFT2 hXT ⊢
                simp [hFT2, hXT, hLenT]
              · have hCondF : wordTrue cv = false := Bool.eq_false_iff.mpr hCond
                simp [stepBlock, hFindT, hExecT, hTermT, hCv, hCondF] at hFT2 hXT ⊢
                simp [hFT2, hXT, hLenT]
            rcases ihOuter (maxRankOf wit.rank) nS' bS' (if wordTrue cv then tB else fB) ρS' (bindValList tblkSucc.params xsT ρT1) st1 out stF tr2
              (by omega) (rankOf_le_maxRankOf wit.rank _) hEvS' hSim'
              with ⟨nT', hBound', hEvT'⟩
            have hPos' := evalSteps_pos hEvS'
            have hMulLe : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) ≤ (nS - 1) * (maxRankOf wit.rank + 1) := by
              have h1 : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) = nS' * (maxRankOf wit.rank + 1) := by
                cases nS' with
                | zero => omega
                | succ m => rw [Nat.succ_sub_one, Nat.succ_mul]
              rw [h1]
              exact Nat.mul_le_mul_right _ (by omega)
            exact ⟨nT' + 1, by omega, EvalSteps.more hStepT hEvT'⟩
    | succ r' ihInner =>
      intro nS bS bT ρS ρT st0 out stF tr hLeS hRank hEvS hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk
      rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        cases hStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) with
        | true =>
          -- Case 1: Target-only stutter (`rank(tSucc) < rank(bT) <= r' + 1`, so `rank(tSucc) <= r'`)!
          simp only [hStut, ↓reduceIte] at hBlkOk
          cases hTermT : tblk.term with
          | jmp tSucc tArgs =>
            simp only [hTermT, Bool.and_eq_true, decide_eq_true_eq] at hStut
            have hRankLt : rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT := hStut.2
            cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
            | none => simp [hTermT, hSymT] at hBlkOk
            | some quad =>
              rcases quad with ⟨dag1, envT1, effsT, occ1⟩
              simp only [hTermT, hSymT] at hBlkOk
              rcases symExecInsts_wf true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
                with ⟨hWf1, hExtD1, _, _, _, hPure⟩
              have hEffNil : effsT = [] := hPure rfl
              subst hEffNil
              have hET0_1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hET0 hLtT0
              rcases symExecInsts_replay O dataEnv ρT true tblk.insts dag0 dag1 envT0 envT1 0 occ1 []
                ρT st0 st0 [] dag1 (fun _ => none) hSymT hWf0 hWf1 (dagExtends_refl dag1) hET0_1 hLtT0 ⟨rfl, rfl⟩
                with ⟨ρT1, hExecT, hET1⟩
              have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
              have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
              rcases checkReshapeEdge_stay_sound hWf1 hWf1 (dagExtends_refl dag1) hBlkOk hSEx hES1 hET1 hFidx1
                with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
              have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                  some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st0 []) := by
                simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
              rcases ihInner nS bS tSucc ρS (bindValList tblkSucc.params xsT ρT1) st0 out stF tr
                hLeS (by omega) hEvS hSim'
                with ⟨nT', hBound', hEvT'⟩
              exact ⟨nT' + 1, by omega, by simpa using EvalSteps.more hStepT hEvT'⟩
          | _ => simp [hTermT] at hBlkOk
        | false =>
          -- Case 2: Progress (`matchProgress` consumes `>= 1` source step)!
          simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
          cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
          | none => simp [hSymT] at hBlkOk
          | some quad =>
            rcases quad with ⟨dag1, envT1, effsT, occ1⟩
            simp only [hSymT] at hBlkOk
            rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
              with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
            have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
            have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
            have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
            have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
            rcases matchProgress_source_to_target_eval O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
              envS0 0 envT1 effsT tblk.term fidx nS ρS st0 out stF tr (fun _ => none)
              hBlkOk hEvS hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
              with ⟨dagF, occF, st1, tr1, hWfF, hExtDF, hExtOF, hEffAll, hBody⟩
            have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
            rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
              ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
              with ⟨ρT1, hExecT, hET1⟩
            cases hTermT : tblk.term with
            | ret valsT =>
              simp only [hTermT] at hBody
              rcases hBody with ⟨rfl, rfl, hFn⟩
              rcases hFn ρT1 hET1 with ⟨xsT, hXT, rfl⟩
              exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hXT])⟩
            | trap kT payT =>
              simp only [hTermT] at hBody
              rcases hBody with ⟨rfl, rfl, hFn⟩
              rcases hFn ρT1 hET1 with ⟨optX, hOpt, rfl⟩
              cases payT with
              | none =>
                subst hOpt
                exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT])⟩
              | some vT =>
                rcases hOpt with ⟨x, hRv, rfl⟩
                exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hRv])⟩
            | tailcall aT fT argsT =>
              simp only [hTermT] at hBody
              rcases hBody with ⟨rfl, rfl, hFn⟩
              rcases hFn ρT1 hET1 with ⟨xsT, hXT, rfl⟩
              exact ⟨1, by omega, EvalSteps.one (by simp [stepBlock, hFindT, hExecT, hTermT, hXT])⟩
            | jmp tSucc tArgs =>
              simp only [hTermT] at hBody
              rcases hBody with ⟨nS', bS', ρS', tr2, hltS, rfl, hEvS', hFn⟩
              rcases hFn ρT1 hET1 with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
              have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                  some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st1 tr1) := by
                simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
              rcases ihOuter (maxRankOf wit.rank) nS' bS' tSucc ρS' (bindValList tblkSucc.params xsT ρT1) st1 out stF tr2
                (by omega) (rankOf_le_maxRankOf wit.rank tSucc) hEvS' hSim'
                with ⟨nT', hBound', hEvT'⟩
              have hPos' := evalSteps_pos hEvS'
              have hMulLe : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) ≤ (nS - 1) * (maxRankOf wit.rank + 1) := by
                have h1 : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) = nS' * (maxRankOf wit.rank + 1) := by
                  cases nS' with
                  | zero => omega
                  | succ m => rw [Nat.succ_sub_one, Nat.succ_mul]
                rw [h1]
                exact Nat.mul_le_mul_right _ (by omega)
              exact ⟨nT' + 1, by omega, EvalSteps.more hStepT hEvT'⟩
            | br cT tB tA fB fA =>
              simp only [hTermT] at hBody
              rcases hBody with ⟨nS', bS', ρS', tr2, hltS, rfl, hEvS', hFn⟩
              rcases hFn ρT1 hET1 with ⟨cv, tblkSucc, xsT, hCv, hFT2, hXT, hLenT, hSim'⟩
              have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                  some (.next (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1) st1 tr1) := by
                by_cases hCond : wordTrue cv = true
                · simp [stepBlock, hFindT, hExecT, hTermT, hCv, hCond] at hFT2 hXT ⊢
                  simp [hFT2, hXT, hLenT]
                · have hCondF : wordTrue cv = false := Bool.eq_false_iff.mpr hCond
                  simp [stepBlock, hFindT, hExecT, hTermT, hCv, hCondF] at hFT2 hXT ⊢
                  simp [hFT2, hXT, hLenT]
              rcases ihOuter (maxRankOf wit.rank) nS' bS' (if wordTrue cv then tB else fB) ρS' (bindValList tblkSucc.params xsT ρT1) st1 out stF tr2
                (by omega) (rankOf_le_maxRankOf wit.rank _) hEvS' hSim'
                with ⟨nT', hBound', hEvT'⟩
              have hPos' := evalSteps_pos hEvS'
              have hMulLe : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) ≤ (nS - 1) * (maxRankOf wit.rank + 1) := by
                have h1 : (nS' - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) = nS' * (maxRankOf wit.rank + 1) := by
                  cases nS' with
                  | zero => omega
                  | succ m => rw [Nat.succ_sub_one, Nat.succ_mul]
                rw [h1]
                exact Nat.mul_le_mul_right _ (by omega)
              exact ⟨nT' + 1, by omega, EvalSteps.more hStepT hEvT'⟩

theorem evalSteps_source_to_target {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true)
    {nS : Nat} {bS bT : BlockId} {ρS ρT : ValEnv} {st0 : σ}
    {out : RshOutcome} {stF : σ} {tr : List Trace}
    (hEvS : EvalSteps O dataEnv sfn nS bS ρS st0 out stF tr)
    (hSim : SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT) :
    ∃ nT, nT ≤ nS * (maxRankOf wit.rank + 1) ∧
          EvalSteps O dataEnv tfn nT bT ρT st0 out stF tr := by
  rcases evalSteps_source_to_target_aux O dataEnv sfn tfn wit hAllBlks
    nS (maxRankOf wit.rank) nS bS bT ρS ρT st0 out stF tr
    (Nat.le_refl _) (rankOf_le_maxRankOf wit.rank bT) hEvS hSim
    with ⟨nT, hBound, hEvT⟩
  have hPos := evalSteps_pos hEvS
  have hEq : (nS - 1) * (maxRankOf wit.rank + 1) + (maxRankOf wit.rank + 1) = nS * (maxRankOf wit.rank + 1) := by
    cases nS with
    | zero => omega
    | succ m => rw [Nat.succ_sub_one, Nat.succ_mul]
  exact ⟨nT, by omega, hEvT⟩

/-! ## Source -> Target Finite Trace-Prefix (`RunPrefix`) & Divergence (`Diverges`) Preservation -/

def TermPathNext {σ Trace : Type} (O : RshOracle σ Trace) (dataEnv : List RshDataEntry)
    (sfn tfn : RshFn) (wit : FnReshapeWitness) (ρT0 : ValEnv)
    (dagF : SymDag) (occF : OccRes) (envT : SymEnv) (termT : RshTerm)
    (bS' : BlockId) (ρS' : ValEnv) : Prop :=
  match termT with
  | .jmp tSucc tArgs =>
    ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
      ∃ tblkSucc xsT,
        findBlock tfn.blocks tSucc = some tblkSucc ∧
        evalValArgs ρT1 tArgs = some xsT ∧
        xsT.length = tblkSucc.params.length ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' tSucc (bindValList tblkSucc.params xsT ρT1)
  | .br cT tB tA fB fA =>
    ∀ ρT1, EnvMatches envT ρT1 (evalDag O dataEnv dagF ρT0 occF) →
      ∃ cv tblkSucc xsT,
        ρT1 cT = some cv ∧
        findBlock tfn.blocks (if wordTrue cv then tB else fB) = some tblkSucc ∧
        evalValArgs ρT1 (if wordTrue cv then tA else fA) = some xsT ∧
        xsT.length = tblkSucc.params.length ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS'
          (if wordTrue cv then tB else fB) (bindValList tblkSucc.params xsT ρT1)
  | _ => False

/-- Source -> Target `matchProgress` collector for partial runs (`BlockPath` + `InstsPrefix`):
    EITHER the partial run finishes inside `matchProgress` (`kS < fuel`, returning a prefix of `remEffsT`),
    OR it completes a full target step consuming `1 <= m <= fuel` source steps (`kS' < kS`, `kS <= kS' + fuel`)! -/
theorem matchProgress_source_to_target_path {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness) (ρT0 : ValEnv) :
    ∀ (fuel : Nat) (bS : BlockId) (visited : NatTrie Bool)
      (dag : SymDag) (envS : SymEnv) (occ : Nat)
      (envT : SymEnv) (remEffsT : List EffEvent) (termT : RshTerm) (fidx : FactIdx)
      (kS : Nat) (ρS : ValEnv) (st0 : σ)
      (bEnd : BlockId) (ρEnd : ValEnv) (stEnd : σ) (trA trB : List Trace)
      (sblkEnd : RshBlock) (occRes : OccRes),
      matchProgress (mkReshapeCtx sfn tfn wit) fuel bS visited dag envS occ envT remEffsT termT fidx = true →
      BlockPath O dataEnv sfn kS bS ρS st0 bEnd ρEnd stEnd trA →
      findBlock sfn.blocks bEnd = some sblkEnd →
      InstsPrefix O dataEnv sblkEnd.insts ρEnd stEnd trB →
      DagWf dag →
      EnvMatches envS ρS (evalDag O dataEnv dag ρT0 occRes) →
      EnvLt envS dag.nextId →
      EnvLt envT dag.nextId →
      FactIdxHolds fidx (evalDag O dataEnv dag ρT0 occRes) →
      FactIdxLt fidx dag.nextId →
      (∀ s, occ ≤ s → occRes s = none) →
      ∃ dagF occF,
        DagWf dagF ∧ DagExtends dag dagF ∧ OccExtends occRes occF ∧
        ((kS < fuel ∧ ∃ p st1, p ≤ remEffsT.length ∧
            EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ (remEffsT.take p) st0 st1 (trA ++ trB)) ∨
         (∃ st1 tr1 kS' bS' ρS' tr2,
            kS' < kS ∧ kS ≤ kS' + fuel ∧ trA = tr1 ++ tr2 ∧
            BlockPath O dataEnv sfn kS' bS' ρS' st1 bEnd ρEnd stEnd tr2 ∧
            EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 tr1 ∧
            TermPathNext O dataEnv sfn tfn wit ρT0 dagF occF envT termT bS' ρS')) := by
  intro fuel
  induction fuel with
  | zero => intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h; simp [matchProgress] at h
  | succ fuel ih =>
    intro bS visited dag envS occ envT remEffsT termT fidx kS ρS st0 bEnd ρEnd stEnd trA trB sblkEnd occRes
          hMP hPathS hFindEnd hPrefEnd hWf hES hLtS hLtT hFidx hFidxLt hNone
    unfold matchProgress at hMP
    cases hVis : NatTrie.lookup visited bS with
    | some _ => simp [hVis] at hMP
    | none =>
      simp only [hVis, mkReshapeCtx, lookup_buildBlockMap] at hMP
      cases hFindS : findBlock sfn.blocks bS with
      | none => simp [hFindS] at hMP
      | some sblk =>
        cases hSymS : symExecInsts false sblk.insts dag envS occ with
        | none => simp [hFindS, hSymS] at hMP
        | some quad =>
          rcases quad with ⟨dag1, envS1, effsS1, occ1⟩
          cases hStrip : stripEffPrefix effsS1 remEffsT with
          | none => simp [hFindS, hSymS, hStrip] at hMP
          | some remAfter =>
            simp only [hFindS, hSymS, hStrip] at hMP
            have hRemEq := stripEffPrefix_sound effsS1 remEffsT remAfter hStrip
            cases hPathS with
            | zero =>
              -- `kS = 0`: stops inside `sblk`!
              rw [hFindS] at hFindEnd; injection hFindEnd with hb; subst hb
              rcases symExecInsts_prefix_collect O dataEnv ρT0 false sblk.insts dag dag1 envS envS1 occ occ1 effsS1
                ρS st0 trB occRes hSymS hPrefEnd hWf hES hLtS hNone
                with ⟨p, st1, occRes1, hp, hWf1, hExtD1, hExtO1, hEffP⟩
              refine ⟨dag1, occRes1, hWf1, hExtD1, hExtO1, Or.inl ⟨Nat.zero_lt_succ _, p, st1, ?_, ?_⟩⟩
              · rw [hRemEq]; simp; omega
              · rw [hRemEq, List.take_append_of_le_length hp]; simpa using hEffP
            | step hsStep hPathRest =>
              rename_i kS' bNext ρNext stMid tr1 trRest
              have hStepCopy := hsStep
              unfold stepBlock at hStepCopy
              rw [hFindS] at hStepCopy
              cases hExecS : execInsts O dataEnv sblk.insts ρS st0 with
              | none => simp [hExecS] at hStepCopy
              | some tripleS =>
                rcases tripleS with ⟨ρS1, stMid', tr1'⟩
                simp only [hExecS] at hStepCopy
                -- Extract `(stMid', tr1') = (stMid, tr1)` once we know terminator, or collect right now!
                rcases symExecInsts_collect O dataEnv ρT0 false sblk.insts dag dag1 envS envS1 occ occ1 effsS1
                  ρS ρS1 st0 stMid' tr1' occRes hSymS hExecS hWf hES hLtS hNone
                  with ⟨occRes1, hOcc1, hWf1, hExtD1, hExtO1, hNone1, hES1, hLtS1, hEff1, hEffLt1, _⟩
                have hLtT1 : EnvLt envT dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtT v d hF) hExtD1.1
                have hFidx1 : FactIdxHolds fidx (evalDag O dataEnv dag1 ρT0 occRes1) :=
                  factIdxHolds_mono hWf hExtD1 hExtO1 hFidx hFidxLt
                have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt d b hF) hExtD1.1
                -- Helper for threading 1 source step into `ih`:
                have hDoThread : ∀ (sSucc : BlockId) (sArgs : List VarId) (sblk2 : RshBlock) (sArgIds : List DagId)
                    (xsS : List Int),
                    stMid' = stMid → tr1' = tr1 → bNext = sSucc → ρNext = bindValList sblk2.params xsS ρS1 →
                    evalVarIds envS1 sArgs = some sArgIds →
                    mapMOpt (evalDag O dataEnv dag1 ρT0 occRes1) sArgIds = some xsS →
                    sArgs.length = sblk2.params.length →
                    matchProgress (mkReshapeCtx sfn tfn wit) fuel sSucc (NatTrie.insert visited bS true) dag1
                      (bindSimParams sblk2.params sArgIds envS1) occ1 envT remAfter termT fidx = true →
                    ∃ dagF occF,
                      DagWf dagF ∧ DagExtends dag dagF ∧ OccExtends occRes occF ∧
                      ((kS' + 1 < fuel + 1 ∧ ∃ p st1, p ≤ remEffsT.length ∧
                          EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ (remEffsT.take p) st0 st1 ((tr1 ++ trRest) ++ trB)) ∨
                       (∃ st1 trA1 kS'' bS' ρS' trA2,
                          kS'' < kS' + 1 ∧ kS' + 1 ≤ kS'' + (fuel + 1) ∧ tr1 ++ trRest = trA1 ++ trA2 ∧
                          BlockPath O dataEnv sfn kS'' bS' ρS' st1 bEnd ρEnd stEnd trA2 ∧
                          EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 trA1 ∧
                          TermPathNext O dataEnv sfn tfn wit ρT0 dagF occF envT termT bS' ρS')) := by
                  intro sSucc sArgs sblk2 sArgIds xsS hStEq hTrEq hBEq hREq hIds2 hMap2 hLen2 hNextMP
                  rw [hBEq, hREq, ← hStEq] at hPathRest
                  have hIdLen : sblk2.params.length = sArgIds.length := by
                    rw [← hLen2, evalVarIds_length envS1 sArgs sArgIds hIds2]
                  have hES2 := envMatches_bindSimParams envS1 ρS1 _ hES1 sblk2.params sArgIds xsS hIdLen hMap2
                  have hLtS2 := bindSimParams_lt envS1 dag1.nextId hLtS1 sblk2.params sArgIds
                    (evalVarIds_lt envS1 dag1.nextId hLtS1 sArgs sArgIds hIds2)
                  rcases ih sSucc (NatTrie.insert visited bS true) dag1 (bindSimParams sblk2.params sArgIds envS1) occ1
                    envT remAfter termT fidx kS' (bindValList sblk2.params xsS ρS1) stMid' bEnd ρEnd stEnd trRest trB sblkEnd occRes1
                    hNextMP hPathRest hFindEnd hPrefEnd hWf1 hES2 hLtS2 hLtT1 hFidx1 hFidxLt1 hNone1
                    with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
                  have hEffPrefF := effLogMatches_mono hWf1 hExtDF hExtOF occ effsS1 st0 stMid' tr1' hEff1 hEffLt1
                  rw [← hTrEq]
                  refine ⟨dagF, occF, hWfF, dagExtends_trans hExtD1 hExtDF, occExtends_trans hExtO1 hExtOF, ?_⟩
                  rcases hCase with ⟨hlt, p', st1, hp', hEffTail⟩ | ⟨st1, trMid, kS'', bS', ρS', trA2, hlt, hle, hTrSplit, hPath2, hEffTail, hNext⟩
                  · left
                    refine ⟨by omega, effsS1.length + p', st1, by rw [hRemEq]; simp; omega, ?_⟩
                    rw [hRemEq, List.take_append]
                    have hT1 : effsS1.take (effsS1.length + p') = effsS1 := List.take_of_length_le (by omega)
                    have hSub : effsS1.length + p' - effsS1.length = p' := by omega
                    rw [hT1, hSub, List.append_assoc]
                    rw [hOcc1] at hEffTail
                    exact effLogMatches_append occ effsS1 (remAfter.take p') st0 stMid' st1 tr1' (trRest ++ trB) hEffPrefF hEffTail
                  · right
                    refine ⟨st1, tr1' ++ trMid, kS'', bS', ρS', trA2, by omega, by omega,
                            by rw [hTrSplit, List.append_assoc], hPath2, ?_, hNext⟩
                    rw [hRemEq]; rw [hOcc1] at hEffTail
                    exact effLogMatches_append occ effsS1 remAfter st0 stMid' st1 tr1' trMid hEffPrefF hEffTail
                cases hTermS : sblk.term with
                | ret valsS =>
                  simp [hTermS] at hStepCopy
                  cases hE : evalValArgs ρS1 valsS <;> simp [hE] at hStepCopy
                | trap kS payS =>
                  cases payS with
                  | none => simp [hTermS] at hStepCopy
                  | some vS => simp [hTermS] at hStepCopy; cases hE : ρS1 vS <;> simp [hE] at hStepCopy
                | tailcall aS fS argsS =>
                  simp [hTermS] at hStepCopy
                  cases hE : evalValArgs ρS1 argsS <;> simp [hE] at hStepCopy
                | jmp sSucc sArgs =>
                  cases termT with
                  | jmp tSucc tArgs =>
                    simp only [hTermS] at hMP
                    split at hMP
                    · simp only [Bool.and_eq_true] at hMP
                      rcases hMP with ⟨hEmpty, hEdgeOk⟩
                      have hRemNil : remAfter = [] := List.isEmpty_iff.mp hEmpty
                      clear hDoThread; subst hRemNil; rw [List.append_nil] at hRemEq
                      unfold checkReshapeEdge at hEdgeOk
                      simp only [lookup_buildBlockMap] at hEdgeOk
                      cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
                      | none => simp [hOrig] at hEdgeOk
                      | some origT =>
                        cases hFT : findBlock tfn.blocks tSucc with
                        | none => simp [hOrig, hFT] at hEdgeOk
                        | some tblkSucc =>
                          cases hTIds : evalVarIds envT tArgs with
                          | none => simp [hOrig, hFT, hTIds] at hEdgeOk
                          | some tArgIds =>
                            simp only [hOrig, hFT, hTIds] at hEdgeOk
                            split at hEdgeOk
                            · cases hEdgeOk
                            · rename_i hLenT
                              have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
                              cases hFS2 : findBlock sfn.blocks sSucc with
                              | none => simp [hFS2] at hEdgeOk
                              | some sblkSucc =>
                                cases hSIds : evalVarIds envS1 sArgs with
                                | none => simp [hFS2, hSIds] at hEdgeOk
                                | some sArgIds =>
                                  simp only [hFS2, hSIds, Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdgeOk
                                  rcases hEdgeOk with ⟨hOrigEq, hSLen, hRenOk, hInvOk⟩
                                  rw [hOrigEq] at hOrig
                                  rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hSIds with ⟨xsS, hEvalS2, hMapS2⟩
                                  have hSIdLen : sblkSucc.params.length = sArgIds.length := by
                                    rw [← hSLen, evalVarIds_length envS1 sArgs sArgIds hSIds]
                                  have hXsSLen : xsS.length = sblkSucc.params.length := by
                                    rw [mapMOpt_length _ sArgIds xsS hMapS2, ← hSIdLen]
                                  have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                      some (.next sSucc (bindValList sblkSucc.params xsS ρS1) stMid' tr1') := by
                                    simp [stepBlock, hFindS, hExecS, hTermS, hFS2, hEvalS2, hXsSLen]
                                  rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                                  subst hB; subst hR; subst hSt; subst hTr
                                  refine ⟨dag1, occRes1, hWf1, hExtD1, hExtO1, Or.inr ⟨stMid', tr1', kS', sSucc, bindValList sblkSucc.params xsS ρS1, trRest,
                                          Nat.lt_succ_self _, by omega, rfl, hPathRest, by rw [hRemEq]; exact hEff1, ?_⟩⟩
                                  intro ρT1 hET1
                                  rcases evalVarIds_matches envT ρT1 _ hET1 tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
                                  have hTIdLen : tblkSucc.params.length = tArgIds.length := by
                                    rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
                                  have hXsTLen : xsT.length = tblkSucc.params.length := by
                                    rw [mapMOpt_length _ tArgIds xsT hMapT, ← hTIdLen]
                                  have hETPost := envMatches_bindSimParams envT ρT1 _ hET1 tblkSucc.params tArgIds xsT hTIdLen hMapT
                                  have hESPost := envMatches_bindSimParams envS1 ρS1 _ hES1 sblkSucc.params sArgIds xsS hSIdLen hMapS2
                                  exact ⟨tblkSucc, xsT, hFT, hEvalT, hXsTLen,
                                         ⟨⟨sblkSucc, hFS2⟩, ⟨tblkSucc, hFT⟩, hOrig,
                                          checkRenBindings_sound _ _ _ _ _ hESPost hETPost _ hRenOk,
                                          checkInvEntailed_sound hWf1 hWf1 (dagExtends_refl dag1) hETPost hFidx1 _ hInvOk⟩⟩
                    · cases hFind2 : findBlock sfn.blocks sSucc with
                      | none => simp [hFind2] at hMP
                      | some sblk2 =>
                        cases hIds2 : evalVarIds envS1 sArgs with
                        | none => simp [hFind2, hIds2] at hMP
                        | some sArgIds =>
                          simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                          rcases hMP with ⟨hLen2, hNextMP⟩
                          rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                          have hXsLen : xsS.length = sblk2.params.length := by
                            rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                          have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                              some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid' tr1') := by
                            simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                          rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                          exact hDoThread sSucc sArgs sblk2 sArgIds xsS hSt hTr hB.symm hR.symm hIds2 hMapS2 hLen2 hNextMP
                  | _ =>
                    simp only [hTermS] at hMP
                    cases hFind2 : findBlock sfn.blocks sSucc with
                    | none => simp [hFind2] at hMP
                    | some sblk2 =>
                      cases hIds2 : evalVarIds envS1 sArgs with
                      | none => simp [hFind2, hIds2] at hMP
                      | some sArgIds =>
                        simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                        rcases hMP with ⟨hLen2, hNextMP⟩
                        rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                        have hXsLen : xsS.length = sblk2.params.length := by
                          rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 sArgs sArgIds hIds2, hLen2]
                        have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                            some (.next sSucc (bindValList sblk2.params xsS ρS1) stMid' tr1') := by
                          simp [stepBlock, hFindS, hExecS, hTermS, hFind2, hEvalS2, hXsLen]
                        rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                        exact hDoThread sSucc sArgs sblk2 sArgIds xsS hSt hTr hB.symm hR.symm hIds2 hMapS2 hLen2 hNextMP
                | br cS tS tAS fS fAS =>
                  cases termT with
                  | br cT tB tA fB fA =>
                    simp only [hTermS] at hMP
                    cases hDS : NatTrie.lookup envS1 cS with
                    | none => simp [hDS] at hMP
                    | some dS =>
                      cases hDT : NatTrie.lookup envT cT with
                      | none => simp [hDS, hDT] at hMP
                      | some dT =>
                        simp only [hDS, hDT] at hMP
                        by_cases hRemE : remAfter.isEmpty = true
                        · have hRemNil : remAfter = [] := List.isEmpty_iff.mp hRemE
                          clear hDoThread; subst hRemNil; rw [List.append_nil] at hRemEq
                          simp only [List.isEmpty_nil, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hMP
                          rcases hES1 cS dS hDS with ⟨hRS_c, hNeS⟩
                          cases hValS : evalDag O dataEnv dag1 ρT0 occRes1 dS with
                          | none => exact absurd hValS hNeS
                          | some cs =>
                            have hRSc : ρS1 cS = some cs := by rw [hRS_c, hValS]
                            have hBrArm : ∀ (sSucc : BlockId) (sArgs : List VarId) (tSucc : BlockId) (tArgs : List VarId)
                                (wantT : Bool) (hCondS : (if wordTrue cs then (tS, tAS) else (fS, fAS)) = (sSucc, sArgs)),
                                checkReshapeEdge (mkReshapeCtx sfn tfn wit) dag1 (.step sSucc sArgs) tSucc tArgs envS1 envT (NatTrie.insert fidx dT wantT) = true →
                                (∀ ρT1 cv, EnvMatches envT ρT1 (evalDag O dataEnv dag1 ρT0 occRes1) → ρT1 cT = some cv →
                                  wordTrue cv = wantT ∧ (if wordTrue cv then tB else fB) = tSucc ∧ (if wordTrue cv then tA else fA) = tArgs) →
                                ∃ dagF occF,
                                  DagWf dagF ∧ DagExtends dag dagF ∧ OccExtends occRes occF ∧
                                  ((kS' + 1 < fuel + 1 ∧ ∃ p st1, p ≤ remEffsT.length ∧
                                      EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ (remEffsT.take p) st0 st1 ((tr1 ++ trRest) ++ trB)) ∨
                                   (∃ st1 trA1 kS'' bS' ρS' trA2,
                                      kS'' < kS' + 1 ∧ kS' + 1 ≤ kS'' + (fuel + 1) ∧ tr1 ++ trRest = trA1 ++ trA2 ∧
                                      BlockPath O dataEnv sfn kS'' bS' ρS' st1 bEnd ρEnd stEnd trA2 ∧
                                      EffLogMatches O (evalDag O dataEnv dagF ρT0 occF) occF occ remEffsT st0 st1 trA1 ∧
                                      TermPathNext O dataEnv sfn tfn wit ρT0 dagF occF envT (.br cT tB tA fB fA) bS' ρS')) := by
                              intro sSucc sArgs tSucc tArgs wantT hCondS hEdgeOk hMatchT
                              unfold checkReshapeEdge at hEdgeOk
                              simp only [mkReshapeCtx, lookup_buildBlockMap] at hEdgeOk
                              cases hOrig : NatTrie.lookup (NatTrie.ofPairs wit.origin) tSucc with
                              | none => simp [hOrig] at hEdgeOk
                              | some origT =>
                                cases hFT : findBlock tfn.blocks tSucc with
                                | none => simp [hOrig, hFT] at hEdgeOk
                                | some tblkSucc =>
                                  cases hTIds : evalVarIds envT tArgs with
                                  | none => simp [hOrig, hFT, hTIds] at hEdgeOk
                                  | some tArgIds =>
                                    simp only [hOrig, hFT, hTIds] at hEdgeOk
                                    split at hEdgeOk
                                    · cases hEdgeOk
                                    · rename_i hLenT
                                      have hTLen : tArgs.length = tblkSucc.params.length := by simp at hLenT; exact hLenT
                                      cases hFS2 : findBlock sfn.blocks sSucc with
                                      | none => simp [hFS2] at hEdgeOk
                                      | some sblkSucc =>
                                        cases hSIds : evalVarIds envS1 sArgs with
                                        | none => simp [hFS2, hSIds] at hEdgeOk
                                        | some sArgIds =>
                                          simp only [hFS2, hSIds, Bool.and_eq_true, beq_iff_eq, and_assoc] at hEdgeOk
                                          rcases hEdgeOk with ⟨hOrigEq, hSLen, hRenOk, hInvOk⟩
                                          rw [hOrigEq] at hOrig
                                          rcases evalVarIds_matches envS1 ρS1 _ hES1 sArgs sArgIds hSIds with ⟨xsS, hEvalS2, hMapS2⟩
                                          have hSIdLen : sblkSucc.params.length = sArgIds.length := by
                                            rw [← hSLen, evalVarIds_length envS1 sArgs sArgIds hSIds]
                                          have hXsSLen : xsS.length = sblkSucc.params.length := by
                                            rw [mapMOpt_length _ sArgIds xsS hMapS2, ← hSIdLen]
                                          have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                              some (.next sSucc (bindValList sblkSucc.params xsS ρS1) stMid' tr1') := by
                                            simp only [stepBlock, hFindS, hExecS, hTermS, hRSc]
                                            rw [hCondS]; simp [hFS2, hEvalS2, hXsSLen]
                                          rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                                          subst hB; subst hR; subst hSt; subst hTr
                                          refine ⟨dag1, occRes1, hWf1, hExtD1, hExtO1, Or.inr ⟨stMid', tr1', kS', sSucc, bindValList sblkSucc.params xsS ρS1, trRest,
                                                  Nat.lt_succ_self _, by omega, rfl, hPathRest, by rw [hRemEq]; exact hEff1, ?_⟩⟩
                                          intro ρT1 hET1
                                          rcases hET1 cT dT hDT with ⟨hRTc, hNeT⟩
                                          cases hValT : evalDag O dataEnv dag1 ρT0 occRes1 dT with
                                          | none => exact absurd hValT hNeT
                                          | some cv =>
                                            have hRTc' : ρT1 cT = some cv := by rw [hRTc, hValT]
                                            rcases hMatchT ρT1 cv hET1 hRTc' with ⟨hWant, hBlkEq, hArgsEq⟩
                                            have hFidxExt : FactIdxHolds (NatTrie.insert fidx dT wantT) (evalDag O dataEnv dag1 ρT0 occRes1) := by
                                              intro d' b' hF
                                              by_cases hd : d' = dT
                                              · subst hd; rw [NatTrie.lookup_insert_same] at hF; injection hF with hb; subst hb
                                                exact ⟨cv, hValT, hWant⟩
                                              · rw [NatTrie.lookup_insert_other fidx d' dT wantT hd] at hF; exact hFidx1 d' b' hF
                                            rcases evalVarIds_matches envT ρT1 _ hET1 tArgs tArgIds hTIds with ⟨xsT, hEvalT, hMapT⟩
                                            have hTIdLen : tblkSucc.params.length = tArgIds.length := by
                                              rw [← hTLen, evalVarIds_length envT tArgs tArgIds hTIds]
                                            have hXsTLen : xsT.length = tblkSucc.params.length := by
                                              rw [mapMOpt_length _ tArgIds xsT hMapT, ← hTIdLen]
                                            have hETPost := envMatches_bindSimParams envT ρT1 _ hET1 tblkSucc.params tArgIds xsT hTIdLen hMapT
                                            have hESPost := envMatches_bindSimParams envS1 ρS1 _ hES1 sblkSucc.params sArgIds xsS hSIdLen hMapS2
                                            refine ⟨cv, tblkSucc, xsT, hRTc', by rw [hBlkEq]; exact hFT, by rw [hArgsEq]; exact hEvalT, hXsTLen, ?_⟩
                                            rw [hBlkEq]
                                            exact ⟨⟨sblkSucc, hFS2⟩, ⟨tblkSucc, hFT⟩, hOrig,
                                                   checkRenBindings_sound _ _ _ _ _ hESPost hETPost _ hRenOk,
                                                   checkInvEntailed_sound hWf1 hWf1 (dagExtends_refl dag1) hETPost hFidxExt _ hInvOk⟩
                            by_cases hEqD : (dT == dS) = true
                            · rw [hEqD] at hMP; simp only [↓reduceIte, Bool.and_eq_true] at hMP
                              have hDEq : dT = dS := eq_of_beq hEqD
                              rcases hMP with ⟨hTrueE, hFalseE⟩
                              cases hCond : wordTrue cs with
                              | true =>
                                refine hBrArm tS tAS tB tA true (by simp [hCond]) hTrueE ?_
                                intro ρT1 cv hET1 hRTc
                                rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                rw [hDEq] at hEqT
                                rw [hRTc, hValS] at hEqT; injection hEqT with hcv; subst hcv
                                simp [hCond]
                              | false =>
                                refine hBrArm fS fAS fB fA false (by simp [hCond]) hFalseE ?_
                                intro ρT1 cv hET1 hRTc
                                rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                rw [hDEq] at hEqT
                                rw [hRTc, hValS] at hEqT; injection hEqT with hcv; subst hcv
                                simp [hCond]
                            · have hEqDF : (dT == dS) = false := Bool.eq_false_iff.mpr hEqD
                              rw [hEqDF] at hMP; simp only [Bool.false_eq_true, ↓reduceIte] at hMP
                              by_cases hPol : isPolarInverted dag1 dT dS = true
                              · rw [hPol] at hMP; simp only [↓reduceIte, Bool.and_eq_true] at hMP
                                rcases hMP with ⟨hTrueE, hFalseE⟩
                                cases hCond : wordTrue cs with
                                | true =>
                                  refine hBrArm tS tAS fB fA false (by simp [hCond]) hFalseE ?_
                                  intro ρT1 cv hET1 hRTc
                                  rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                  have hVT : evalDag O dataEnv dag1 ρT0 occRes1 dT = some cv := by rw [← hEqT, hRTc]
                                  have hInv := isPolarInverted_sound hWf1 hWf1 (dagExtends_refl dag1) hPol hVT hValS
                                  rw [hCond] at hInv; simp [hInv]
                                | false =>
                                  refine hBrArm fS fAS tB tA true (by simp [hCond]) hTrueE ?_
                                  intro ρT1 cv hET1 hRTc
                                  rcases hET1 cT dT hDT with ⟨hEqT, _⟩
                                  have hVT : evalDag O dataEnv dag1 ρT0 occRes1 dT = some cv := by rw [← hEqT, hRTc]
                                  have hInv := isPolarInverted_sound hWf1 hWf1 (dagExtends_refl dag1) hPol hVT hValS
                                  rw [hCond] at hInv; simp [hInv]
                              · rw [Bool.eq_false_iff.mpr hPol] at hMP; simp at hMP
                        · rw [Bool.eq_false_iff.mpr hRemE] at hMP; simp at hMP
                  | _ =>
                    simp only [hTermS] at hMP
                    cases hDS : NatTrie.lookup envS1 cS with
                    | none => simp [hDS] at hMP
                    | some dS =>
                      simp only [hDS] at hMP
                      rcases hES1 cS dS hDS with ⟨hEqS, _⟩
                      split at hMP
                      · rename_i hKnownT
                        rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownT with ⟨cs, hValS, hBoolT⟩
                        have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                        cases hFind2 : findBlock sfn.blocks tS with
                        | none => simp [hFind2] at hMP
                        | some sblk2 =>
                          cases hIds2 : evalVarIds envS1 tAS with
                          | none => simp [hFind2, hIds2] at hMP
                          | some sArgIds =>
                            simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                            rcases hMP with ⟨hLen2, hNextMP⟩
                            rcases evalVarIds_matches envS1 ρS1 _ hES1 tAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                            have hXsLen : xsS.length = sblk2.params.length := by
                              rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 tAS sArgIds hIds2, hLen2]
                            have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                some (.next tS (bindValList sblk2.params xsS ρS1) stMid' tr1') := by
                              simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolT, hFind2, hEvalS2, hXsLen]
                            rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                            exact hDoThread tS tAS sblk2 sArgIds xsS hSt hTr hB.symm hR.symm hIds2 hMapS2 hLen2 hNextMP
                      · split at hMP
                        · rename_i hKnownF
                          rcases factKnown_sound hWf1 hWf1 (dagExtends_refl dag1) hFidx1 hKnownF with ⟨cs, hValS, hBoolF⟩
                          have hRS_c : ρS1 cS = some cs := by rw [hEqS, hValS]
                          cases hFind2 : findBlock sfn.blocks fS with
                          | none => simp [hFind2] at hMP
                          | some sblk2 =>
                            cases hIds2 : evalVarIds envS1 fAS with
                            | none => simp [hFind2, hIds2] at hMP
                            | some sArgIds =>
                              simp only [hFind2, hIds2, Bool.and_eq_true, beq_iff_eq] at hMP
                              rcases hMP with ⟨hLen2, hNextMP⟩
                              rcases evalVarIds_matches envS1 ρS1 _ hES1 fAS sArgIds hIds2 with ⟨xsS, hEvalS2, hMapS2⟩
                              have hXsLen : xsS.length = sblk2.params.length := by
                                rw [mapMOpt_length _ sArgIds xsS hMapS2, evalVarIds_length envS1 fAS sArgIds hIds2, hLen2]
                              have hStepEq : stepBlock O dataEnv sfn bS ρS st0 =
                                  some (.next fS (bindValList sblk2.params xsS ρS1) stMid' tr1') := by
                                simp [stepBlock, hFindS, hExecS, hTermS, hRS_c, hBoolF, hFind2, hEvalS2, hXsLen]
                              rw [hStepEq] at hsStep; injection hsStep with hn; injection hn with hB hR hSt hTr
                              exact hDoThread fS fAS sblk2 sArgIds xsS hSt hTr hB.symm hR.symm hIds2 hMapS2 hLen2 hNextMP
                        · cases hMP

/-- Helper: given a valid progress block `tblk` and `TermPathNext`, `stepBlock` takes 1 concrete target step! -/
theorem stepBlock_from_termPathNext {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (bT : BlockId) (tblk : RshBlock) (ρT ρT1 : ValEnv) (st0 st1 : σ) (tr1 : List Trace)
    (dagF : SymDag) (occF : OccRes) (envT1 : SymEnv) (bS' : BlockId) (ρS' : ValEnv)
    (hFindT : findBlock tfn.blocks bT = some tblk)
    (hExecT : execInsts O dataEnv tblk.insts ρT st0 = some (ρT1, st1, tr1))
    (hET1 : EnvMatches envT1 ρT1 (evalDag O dataEnv dagF ρT occF))
    (hNext : TermPathNext O dataEnv sfn tfn wit ρT dagF occF envT1 tblk.term bS' ρS') :
    ∃ bT' ρT',
      stepBlock O dataEnv tfn bT ρT st0 = some (.next bT' ρT' st1 tr1) ∧
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS' ρS' bT' ρT' := by
  cases hTerm : tblk.term with
  | ret _ => simp [TermPathNext, hTerm] at hNext
  | trap _ _ => simp [TermPathNext, hTerm] at hNext
  | tailcall _ _ _ => simp [TermPathNext, hTerm] at hNext
  | jmp tSucc tArgs =>
    simp only [TermPathNext, hTerm] at hNext
    rcases hNext ρT1 hET1 with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
    exact ⟨tSucc, bindValList tblkSucc.params xsT ρT1,
           by simp [stepBlock, hFindT, hExecT, hTerm, hFT2, hXT, hLenT], hSim'⟩
  | br cT tB tA fB fA =>
    simp only [TermPathNext, hTerm] at hNext
    rcases hNext ρT1 hET1 with ⟨cv, tblkSucc, xsT, hCv, hFT2, hXT, hLenT, hSim'⟩
    refine ⟨if wordTrue cv then tB else fB, bindValList tblkSucc.params xsT ρT1, ?_, hSim'⟩
    by_cases hCond : wordTrue cv = true
    · simp [stepBlock, hFindT, hExecT, hTerm, hCv, hCond] at hFT2 hXT ⊢
      simp [hFT2, hXT, hLenT]
    · have hCondF : wordTrue cv = false := Bool.eq_false_iff.mpr hCond
      simp [stepBlock, hFindT, hExecT, hTerm, hCv, hCondF] at hFT2 hXT ⊢
      simp [hFT2, hXT, hLenT]

/-- Source -> Target `RunPrefix` preservation (nested induction on `(fuelK, rank(bT))`):
    every finite observable trace prefix of `sfn` is realized by a finite partial run of `tfn`! -/
theorem runPrefix_source_to_target_aux {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (fuelK r kS : Nat) (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ)
      (bEnd : BlockId) (ρEnd : ValEnv) (stEnd : σ) (trA trB : List Trace) (sblkEnd : RshBlock),
      kS ≤ fuelK →
      rankOf (mkReshapeCtx sfn tfn wit).rank bT ≤ r →
      BlockPath O dataEnv sfn kS bS ρS st0 bEnd ρEnd stEnd trA →
      findBlock sfn.blocks bEnd = some sblkEnd →
      InstsPrefix O dataEnv sblkEnd.insts ρEnd stEnd trB →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kT bT' ρT' stF tr1 tr2,
        BlockPath O dataEnv tfn kT bT ρT st0 bT' ρT' stF tr1 ∧
        (∃ tblk, findBlock tfn.blocks bT' = some tblk ∧ InstsPrefix O dataEnv tblk.insts ρT' stF tr2) ∧
        trA ++ trB = tr1 ++ tr2 := by
  intro fuelK
  induction fuelK with
  | zero =>
    intro r
    induction r with
    | zero =>
      intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd trA trB sblkEnd hLeK hRank hPathS hFindEnd hPrefEnd hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hNotStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) = false := by
          cases tblk.term with
          | jmp tSucc _ =>
            have h0 : rankOf (mkReshapeCtx sfn tfn wit).rank bT = 0 := by omega
            simp [h0]
          | _ => rfl
        rw [hNotStut] at hBlkOk; simp only [Bool.false_eq_true, ↓reduceIte] at hBlkOk
        cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
        | none => simp [hSymT] at hBlkOk
        | some quad =>
          rcases quad with ⟨dag1, envT1, effsT, occ1⟩
          simp only [hSymT] at hBlkOk
          rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
            with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
          have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
          have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
          have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
          have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
          rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
            envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd trA trB sblkEnd (fun _ => none)
            hBlkOk hPathS hFindEnd hPrefEnd hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
            with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
          rcases hCase with ⟨_, p, st1, hp, hEffP⟩ | ⟨_, _, kS', _, _, _, hlt, _⟩
          · have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
            have hPrefT := symExecInsts_prefix_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1
              0 occ1 effsT p ρT st0 st1 (trA ++ trB) dagF occF hSymT hp hWf0 hWfF hExtDF hET0F hLtT0 hEffP
            exact ⟨0, bT, ρT, st0, [], trA ++ trB, BlockPath.zero, ⟨tblk, hFindT, hPrefT⟩, rfl⟩
          · omega
    | succ r' ihInner =>
      intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd trA trB sblkEnd hLeK hRank hPathS hFindEnd hPrefEnd hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        cases hStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) with
        | true =>
          simp only [hStut, ↓reduceIte] at hBlkOk
          cases hTermT : tblk.term with
          | jmp tSucc tArgs =>
            simp only [hTermT, Bool.and_eq_true, decide_eq_true_eq] at hStut
            have hRankLt : rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT := hStut.2
            cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
            | none => simp [hTermT, hSymT] at hBlkOk
            | some quad =>
              rcases quad with ⟨dag1, envT1, effsT, occ1⟩
              simp only [hTermT, hSymT] at hBlkOk
              rcases symExecInsts_wf true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
                with ⟨hWf1, hExtD1, _, _, _, hPure⟩
              have hEffNil : effsT = [] := hPure rfl; subst hEffNil
              have hET0_1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hET0 hLtT0
              rcases symExecInsts_replay O dataEnv ρT true tblk.insts dag0 dag1 envT0 envT1 0 occ1 []
                ρT st0 st0 [] dag1 (fun _ => none) hSymT hWf0 hWf1 (dagExtends_refl dag1) hET0_1 hLtT0 ⟨rfl, rfl⟩
                with ⟨ρT1, hExecT, hET1⟩
              have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
              have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
              rcases checkReshapeEdge_stay_sound hWf1 hWf1 (dagExtends_refl dag1) hBlkOk hSEx hES1 hET1 hFidx1
                with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
              have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                  some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st0 []) := by
                simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
              rcases ihInner kS bS tSucc ρS (bindValList tblkSucc.params xsT ρT1) st0 bEnd ρEnd stEnd trA trB sblkEnd
                hLeK (by omega) hPathS hFindEnd hPrefEnd hSim'
                with ⟨kT', bT', ρT', stF, tr1, tr2, hPathT', hPrefT', hTrEq⟩
              exact ⟨kT' + 1, bT', ρT', stF, [] ++ tr1, tr2, BlockPath.step hStepT hPathT', hPrefT', by simpa using hTrEq⟩
          | _ => simp [hTermT] at hBlkOk
        | false =>
          simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
          cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
          | none => simp [hSymT] at hBlkOk
          | some quad =>
            rcases quad with ⟨dag1, envT1, effsT, occ1⟩
            simp only [hSymT] at hBlkOk
            rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
              with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
            have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
            have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
            have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
            have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
            rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
              envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd trA trB sblkEnd (fun _ => none)
              hBlkOk hPathS hFindEnd hPrefEnd hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
              with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
            rcases hCase with ⟨_, p, st1, hp, hEffP⟩ | ⟨_, _, kS', _, _, _, hlt, _⟩
            · have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
              have hPrefT := symExecInsts_prefix_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1
                0 occ1 effsT p ρT st0 st1 (trA ++ trB) dagF occF hSymT hp hWf0 hWfF hExtDF hET0F hLtT0 hEffP
              exact ⟨0, bT, ρT, st0, [], trA ++ trB, BlockPath.zero, ⟨tblk, hFindT, hPrefT⟩, rfl⟩
            · omega
  | succ fuelK ihOuter =>
    intro r
    induction r with
    | zero =>
      intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd trA trB sblkEnd hLeK hRank hPathS hFindEnd hPrefEnd hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hNotStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) = false := by
          cases tblk.term with
          | jmp tSucc _ =>
            have h0 : rankOf (mkReshapeCtx sfn tfn wit).rank bT = 0 := by omega
            simp [h0]
          | _ => rfl
        rw [hNotStut] at hBlkOk; simp only [Bool.false_eq_true, ↓reduceIte] at hBlkOk
        cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
        | none => simp [hSymT] at hBlkOk
        | some quad =>
          rcases quad with ⟨dag1, envT1, effsT, occ1⟩
          simp only [hSymT] at hBlkOk
          rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
            with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
          have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
          have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
          have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
          have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
          rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
            envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd trA trB sblkEnd (fun _ => none)
            hBlkOk hPathS hFindEnd hPrefEnd hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
            with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
          have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
          rcases hCase with ⟨_, p, st1, hp, hEffP⟩ | ⟨st1, tr1, kS', bS', ρS', tr2, hlt, _, rfl, hPathRest, hEffAll, hNext⟩
          · have hPrefT := symExecInsts_prefix_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1
              0 occ1 effsT p ρT st0 st1 (trA ++ trB) dagF occF hSymT hp hWf0 hWfF hExtDF hET0F hLtT0 hEffP
            exact ⟨0, bT, ρT, st0, [], trA ++ trB, BlockPath.zero, ⟨tblk, hFindT, hPrefT⟩, rfl⟩
          · rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
              ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
              with ⟨ρT1, hExecT, hET1⟩
            rcases stepBlock_from_termPathNext O dataEnv sfn tfn wit bT tblk ρT ρT1 st0 st1 tr1 dagF occF envT1 bS' ρS'
              hFindT hExecT hET1 hNext with ⟨bT1, ρT1', hStepT, hSim1⟩
            rcases ihOuter (maxRankOf wit.rank) kS' bS' bT1 ρS' ρT1' st1 bEnd ρEnd stEnd tr2 trB sblkEnd
              (by omega) (rankOf_le_maxRankOf wit.rank bT1) hPathRest hFindEnd hPrefEnd hSim1
              with ⟨kT', bT', ρT', stF, trA', trB', hPathT', hPrefT', hTrEq⟩
            exact ⟨kT' + 1, bT', ρT', stF, tr1 ++ trA', trB', BlockPath.step hStepT hPathT', hPrefT',
                   by rw [List.append_assoc, hTrEq, List.append_assoc]⟩
    | succ r' ihInner =>
      intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd trA trB sblkEnd hLeK hRank hPathS hFindEnd hPrefEnd hSim
      rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
      have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
      have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
      unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
      cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
      | mk dag0 pSeed =>
      cases pSeed with
      | mk envS0 envT0 =>
      rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
        hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
        with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
      cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
      | none => simp [hSeedEq, hFidxB] at hBlkOk
      | some fidx =>
        simp only [hSeedEq, hFidxB] at hBlkOk
        have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
          (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
        cases hStut : (match tblk.term with
          | .jmp tSucc _ =>
            NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
            rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
          | _ => false) with
        | true =>
          simp only [hStut, ↓reduceIte] at hBlkOk
          cases hTermT : tblk.term with
          | jmp tSucc tArgs =>
            simp only [hTermT, Bool.and_eq_true, decide_eq_true_eq] at hStut
            have hRankLt : rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT := hStut.2
            cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
            | none => simp [hTermT, hSymT] at hBlkOk
            | some quad =>
              rcases quad with ⟨dag1, envT1, effsT, occ1⟩
              simp only [hTermT, hSymT] at hBlkOk
              rcases symExecInsts_wf true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
                with ⟨hWf1, hExtD1, _, _, _, hPure⟩
              have hEffNil : effsT = [] := hPure rfl; subst hEffNil
              have hET0_1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hET0 hLtT0
              rcases symExecInsts_replay O dataEnv ρT true tblk.insts dag0 dag1 envT0 envT1 0 occ1 []
                ρT st0 st0 [] dag1 (fun _ => none) hSymT hWf0 hWf1 (dagExtends_refl dag1) hET0_1 hLtT0 ⟨rfl, rfl⟩
                with ⟨ρT1, hExecT, hET1⟩
              have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
              have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
              rcases checkReshapeEdge_stay_sound hWf1 hWf1 (dagExtends_refl dag1) hBlkOk hSEx hES1 hET1 hFidx1
                with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
              have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                  some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st0 []) := by
                simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
              rcases ihInner kS bS tSucc ρS (bindValList tblkSucc.params xsT ρT1) st0 bEnd ρEnd stEnd trA trB sblkEnd
                hLeK (by omega) hPathS hFindEnd hPrefEnd hSim'
                with ⟨kT', bT', ρT', stF, tr1, tr2, hPathT', hPrefT', hTrEq⟩
              exact ⟨kT' + 1, bT', ρT', stF, [] ++ tr1, tr2, BlockPath.step hStepT hPathT', hPrefT', by simpa using hTrEq⟩
          | _ => simp [hTermT] at hBlkOk
        | false =>
          simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
          cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
          | none => simp [hSymT] at hBlkOk
          | some quad =>
            rcases quad with ⟨dag1, envT1, effsT, occ1⟩
            simp only [hSymT] at hBlkOk
            rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
              with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
            have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
            have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
            have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
            have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
            rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
              envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd trA trB sblkEnd (fun _ => none)
              hBlkOk hPathS hFindEnd hPrefEnd hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
              with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
            have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
            rcases hCase with ⟨_, p, st1, hp, hEffP⟩ | ⟨st1, tr1, kS', bS', ρS', tr2, hlt, _, rfl, hPathRest, hEffAll, hNext⟩
            · have hPrefT := symExecInsts_prefix_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1
                0 occ1 effsT p ρT st0 st1 (trA ++ trB) dagF occF hSymT hp hWf0 hWfF hExtDF hET0F hLtT0 hEffP
              exact ⟨0, bT, ρT, st0, [], trA ++ trB, BlockPath.zero, ⟨tblk, hFindT, hPrefT⟩, rfl⟩
            · rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
                ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
                with ⟨ρT1, hExecT, hET1⟩
              rcases stepBlock_from_termPathNext O dataEnv sfn tfn wit bT tblk ρT ρT1 st0 st1 tr1 dagF occF envT1 bS' ρS'
                hFindT hExecT hET1 hNext with ⟨bT1, ρT1', hStepT, hSim1⟩
              rcases ihOuter (maxRankOf wit.rank) kS' bS' bT1 ρS' ρT1' st1 bEnd ρEnd stEnd tr2 trB sblkEnd
                (by omega) (rankOf_le_maxRankOf wit.rank bT1) hPathRest hFindEnd hPrefEnd hSim1
                with ⟨kT', bT', ρT', stF, trA', trB', hPathT', hPrefT', hTrEq⟩
              exact ⟨kT' + 1, bT', ρT', stF, tr1 ++ trA', trB', BlockPath.step hStepT hPathT', hPrefT',
                     by rw [List.append_assoc, hTrEq, List.append_assoc]⟩

theorem stepBlock_next_exists {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn)
    {bid : BlockId} {ρ : ValEnv} {st : σ} {bid1 : BlockId} {ρ1 : ValEnv} {st1 : σ} {tr1 : List Trace}
    (hs : stepBlock O dataEnv fn bid ρ st = some (.next bid1 ρ1 st1 tr1)) :
    ∃ blk1, findBlock fn.blocks bid1 = some blk1 := by
  unfold stepBlock at hs
  cases hF : findBlock fn.blocks bid with
  | none => simp [hF] at hs
  | some blk =>
    simp only [hF] at hs
    cases hE : execInsts O dataEnv blk.insts ρ st with
    | none => simp [hE] at hs
    | some triple =>
      rcases triple with ⟨ρA, stA, trA⟩
      simp only [hE] at hs
      cases hT : blk.term with
      | jmp tgt args =>
        simp only [hT] at hs
        cases hFT : findBlock fn.blocks tgt with
        | none => simp [hFT] at hs
        | some tblk =>
          cases hA : evalValArgs ρA args with
          | none => simp [hFT, hA] at hs
          | some xs =>
            simp only [hFT, hA] at hs
            split at hs
            · simp only [Option.some.injEq, StepResult.next.injEq] at hs
              rcases hs with ⟨rfl, _, _, _⟩; exact ⟨tblk, hFT⟩
            · cases hs
      | br c tB tA fB fA =>
        simp only [hT] at hs
        cases hC : ρA c with
        | none => simp [hC] at hs
        | some cv =>
          simp only [hC] at hs
          by_cases hCond : wordTrue cv = true
          · simp only [hCond, ↓reduceIte] at hs
            cases hFT : findBlock fn.blocks tB with
            | none => simp [hFT] at hs
            | some tblk =>
              cases hA : evalValArgs ρA tA with
              | none => simp [hFT, hA] at hs
              | some xs =>
                simp only [hFT, hA] at hs
                split at hs
                · simp only [Option.some.injEq, StepResult.next.injEq] at hs
                  rcases hs with ⟨rfl, _, _, _⟩; exact ⟨tblk, hFT⟩
                · cases hs
          · have hCondF : wordTrue cv = false := Bool.eq_false_iff.mpr hCond
            simp only [hCondF, Bool.false_eq_true, ↓reduceIte] at hs
            cases hFT : findBlock fn.blocks fB with
            | none => simp [hFT] at hs
            | some tblk =>
              cases hA : evalValArgs ρA fA with
              | none => simp [hFT, hA] at hs
              | some xs =>
                simp only [hFT, hA] at hs
                split at hs
                · simp only [Option.some.injEq, StepResult.next.injEq] at hs
                  rcases hs with ⟨rfl, _, _, _⟩; exact ⟨tblk, hFT⟩
                · cases hs
      | ret vals => simp [hT] at hs; cases hA : evalValArgs ρA vals <;> simp [hA] at hs
      | trap k pay =>
        cases pay with
        | none => simp [hT] at hs
        | some v => simp [hT] at hs; cases hV : ρA v <;> simp [hV] at hs
      | tailcall a f args => simp [hT] at hs; cases hA : evalValArgs ρA args <;> simp [hA] at hs

theorem blockPath_end_exists {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (fn : RshFn) :
    ∀ {k b0 ρ0 st0 bF ρF stF tr},
      (∃ blk0, findBlock fn.blocks b0 = some blk0) →
      BlockPath O dataEnv fn k b0 ρ0 st0 bF ρF stF tr →
      ∃ blkF, findBlock fn.blocks bF = some blkF := by
  intro k b0 ρ0 st0 bF ρF stF tr h0 hPath
  induction hPath with
  | zero => exact h0
  | step hs _ ih => exact ih (stepBlock_next_exists O dataEnv fn hs)

/-- Source -> Target single target-step guarantee from `>= maxThread` source steps (for `Diverges`)! -/
theorem blockPath_source_progress_one {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (r : Nat) (kS : Nat) (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ)
      (bEnd : BlockId) (ρEnd : ValEnv) (stEnd : σ) (tr : List Trace),
      wit.maxThread ≤ kS →
      rankOf (mkReshapeCtx sfn tfn wit).rank bT ≤ r →
      BlockPath O dataEnv sfn kS bS ρS st0 bEnd ρEnd stEnd tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kT bT1 ρT1 st1 tr1 kS' bS1 ρS1 tr2,
        1 ≤ kT ∧ kS ≤ kS' + wit.maxThread ∧
        BlockPath O dataEnv tfn kT bT ρT st0 bT1 ρT1 st1 tr1 ∧
        BlockPath O dataEnv sfn kS' bS1 ρS1 st1 bEnd ρEnd stEnd tr2 ∧
        SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS1 ρS1 bT1 ρT1 := by
  intro r
  induction r with
  | zero =>
    intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd tr hGeK hRank hPathS hSim
    rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
    rcases blockPath_end_exists O dataEnv sfn hSEx hPathS with ⟨sblkEnd, hFindEnd⟩
    have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
    have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
    unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
    cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
    | mk dag0 pSeed =>
    cases pSeed with
    | mk envS0 envT0 =>
    rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
      hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
      (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
      with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
    cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
    | none => simp [hSeedEq, hFidxB] at hBlkOk
    | some fidx =>
      simp only [hSeedEq, hFidxB] at hBlkOk
      have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
      have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
      have hNotStut : (match tblk.term with
        | .jmp tSucc _ =>
          NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
          rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
        | _ => false) = false := by
        cases tblk.term with
        | jmp tSucc _ =>
          have h0 : rankOf (mkReshapeCtx sfn tfn wit).rank bT = 0 := by omega
          simp [h0]
        | _ => rfl
      rw [hNotStut] at hBlkOk; simp only [Bool.false_eq_true, ↓reduceIte] at hBlkOk
      cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
      | none => simp [hSymT] at hBlkOk
      | some quad =>
        rcases quad with ⟨dag1, envT1, effsT, occ1⟩
        simp only [hSymT] at hBlkOk
        rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
          with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
        have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
        have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
        have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
        have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
        rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
          envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd tr [] sblkEnd (fun _ => none)
          hBlkOk hPathS hFindEnd InstsPrefix.stop hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
          with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
        rcases hCase with ⟨hlt, _⟩ | ⟨st1, tr1, kS', bS', ρS', tr2, _, hle, _, hPathRest, hEffAll, hNext⟩
        · omega
        · have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
          rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
            ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
            with ⟨ρT1, hExecT, hET1⟩
          rcases stepBlock_from_termPathNext O dataEnv sfn tfn wit bT tblk ρT ρT1 st0 st1 tr1 dagF occF envT1 bS' ρS'
            hFindT hExecT hET1 hNext with ⟨bT1, ρT1', hStepT, hSim1⟩
          exact ⟨1, bT1, ρT1', st1, tr1, kS', bS', ρS', tr2, Nat.le_refl 1, hle,
                 by simpa using BlockPath.step hStepT BlockPath.zero, hPathRest, hSim1⟩
  | succ r' ihInner =>
    intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd tr hGeK hRank hPathS hSim
    rcases hSim with ⟨hSEx, ⟨tblk, hFindT⟩, hOrig, hAgree, hInvT⟩
    rcases blockPath_end_exists O dataEnv sfn hSEx hPathS with ⟨sblkEnd, hFindEnd⟩
    have hBlkOk := checkTargetBlocks_mem (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks hAllBlks tblk (findBlock_mem _ _ _ hFindT)
    have hBidEq : tblk.bid = bT := findBlock_bid tfn.blocks bT tblk hFindT
    unfold checkTargetBlock at hBlkOk; rw [hBidEq, hOrig] at hBlkOk
    cases hSeedEq : seedEnvs (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren bT with | some r => r | none => []) {} .empty .empty with
    | mk dag0 pSeed =>
    cases pSeed with
    | mk envS0 envT0 =>
    rcases seedEnvs_sound O dataEnv ρS ρT (fun _ => none) _ {} dag0 .empty envS0 .empty envT0 hSeedEq
      hAgree dagWf_empty (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
      (fun _ _ h => by simp [NatTrie.lookup_empty] at h) (fun _ _ h => by simp [NatTrie.lookup_empty] at h)
      with ⟨hWf0, _, hES0, hET0, hLtS0, hLtT0⟩
    cases hFidxB : buildFactIdx envT0 (match NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv bT with | some iv => iv | none => []) .empty with
    | none => simp [hSeedEq, hFidxB] at hBlkOk
    | some fidx =>
      simp only [hSeedEq, hFidxB] at hBlkOk
      have hFidx0 := buildFactIdx_sound envT0 ρT _ hET0 _ .empty fidx hInvT
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
      have hFidxLt0 := buildFactIdx_lt envT0 dag0.nextId hLtT0 _ .empty fidx
        (fun _ _ h => by simp [NatTrie.lookup_empty] at h) hFidxB
      cases hStut : (match tblk.term with
        | .jmp tSucc _ =>
          NatTrie.lookup (mkReshapeCtx sfn tfn wit).origin tSucc == some bS &&
          rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT
        | _ => false) with
      | true =>
        simp only [hStut, ↓reduceIte] at hBlkOk
        cases hTermT : tblk.term with
        | jmp tSucc tArgs =>
          simp only [hTermT, Bool.and_eq_true, decide_eq_true_eq] at hStut
          have hRankLt : rankOf (mkReshapeCtx sfn tfn wit).rank tSucc < rankOf (mkReshapeCtx sfn tfn wit).rank bT := hStut.2
          cases hSymT : symExecInsts true tblk.insts dag0 envT0 0 with
          | none => simp [hTermT, hSymT] at hBlkOk
          | some quad =>
            rcases quad with ⟨dag1, envT1, effsT, occ1⟩
            simp only [hTermT, hSymT] at hBlkOk
            rcases symExecInsts_wf true tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
              with ⟨hWf1, hExtD1, _, _, _, hPure⟩
            have hEffNil : effsT = [] := hPure rfl; subst hEffNil
            have hET0_1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hET0 hLtT0
            rcases symExecInsts_replay O dataEnv ρT true tblk.insts dag0 dag1 envT0 envT1 0 occ1 []
              ρT st0 st0 [] dag1 (fun _ => none) hSymT hWf0 hWf1 (dagExtends_refl dag1) hET0_1 hLtT0 ⟨rfl, rfl⟩
              with ⟨ρT1, hExecT, hET1⟩
            have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
            have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
            rcases checkReshapeEdge_stay_sound hWf1 hWf1 (dagExtends_refl dag1) hBlkOk hSEx hES1 hET1 hFidx1
              with ⟨tblkSucc, xsT, hFT2, hXT, hLenT, hSim'⟩
            have hStepT : stepBlock O dataEnv tfn bT ρT st0 =
                some (.next tSucc (bindValList tblkSucc.params xsT ρT1) st0 []) := by
              simp [stepBlock, hFindT, hExecT, hTermT, hFT2, hXT, hLenT]
            rcases ihInner kS bS tSucc ρS (bindValList tblkSucc.params xsT ρT1) st0 bEnd ρEnd stEnd tr
              hGeK (by omega) hPathS hSim'
              with ⟨kT', bT1, ρT1', st1, tr1, kS', bS1, ρS1, tr2, hGe1, hle, hPathT', hPathS', hSim1⟩
            exact ⟨kT' + 1, bT1, ρT1', st1, [] ++ tr1, kS', bS1, ρS1, tr2, by omega, hle,
                   BlockPath.step hStepT hPathT', hPathS', hSim1⟩
        | _ => simp [hTermT] at hBlkOk
      | false =>
        simp only [hStut, Bool.false_eq_true, ↓reduceIte] at hBlkOk
        cases hSymT : symExecInsts false tblk.insts dag0 envT0 0 with
        | none => simp [hSymT] at hBlkOk
        | some quad =>
          rcases quad with ⟨dag1, envT1, effsT, occ1⟩
          simp only [hSymT] at hBlkOk
          rcases symExecInsts_wf false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT hSymT hWf0 hLtT0
            with ⟨hWf1, hExtD1, hLtT1, _, _, _⟩
          have hES1 := envMatches_mono hWf0 hExtD1 (occExtends_refl _) hES0 hLtS0
          have hLtS1 : EnvLt envS0 dag1.nextId := fun v d hF => Nat.lt_of_lt_of_le (hLtS0 v d hF) hExtD1.1
          have hFidx1 := factIdxHolds_mono hWf0 hExtD1 (occExtends_refl _) hFidx0 hFidxLt0
          have hFidxLt1 : FactIdxLt fidx dag1.nextId := fun d b hF => Nat.lt_of_lt_of_le (hFidxLt0 d b hF) hExtD1.1
          rcases matchProgress_source_to_target_path O dataEnv sfn tfn wit ρT wit.maxThread bS .empty dag1
            envS0 0 envT1 effsT tblk.term fidx kS ρS st0 bEnd ρEnd stEnd tr [] sblkEnd (fun _ => none)
            hBlkOk hPathS hFindEnd InstsPrefix.stop hWf1 hES1 hLtS1 hLtT1 hFidx1 hFidxLt1 (fun _ _ => rfl)
            with ⟨dagF, occF, hWfF, hExtDF, hExtOF, hCase⟩
          rcases hCase with ⟨hlt, _⟩ | ⟨st1, tr1, kS', bS', ρS', tr2, _, hle, _, hPathRest, hEffAll, hNext⟩
          · omega
          · have hET0F := envMatches_mono hWf0 (dagExtends_trans hExtD1 hExtDF) hExtOF hET0 hLtT0
            rcases symExecInsts_replay O dataEnv ρT false tblk.insts dag0 dag1 envT0 envT1 0 occ1 effsT
              ρT st0 st1 tr1 dagF occF hSymT hWf0 hWfF hExtDF hET0F hLtT0 hEffAll
              with ⟨ρT1, hExecT, hET1⟩
            rcases stepBlock_from_termPathNext O dataEnv sfn tfn wit bT tblk ρT ρT1 st0 st1 tr1 dagF occF envT1 bS' ρS'
              hFindT hExecT hET1 hNext with ⟨bT1, ρT1', hStepT, hSim1⟩
            exact ⟨1, bT1, ρT1', st1, tr1, kS', bS', ρS', tr2, Nat.le_refl 1, hle,
                   by simpa using BlockPath.step hStepT BlockPath.zero, hPathRest, hSim1⟩

/-- Source -> Target divergence preservation: `k * maxThread` source steps guarantee `>= k` target steps! -/
theorem blockPath_source_to_target_steps {σ Trace : Type} (O : RshOracle σ Trace)
    (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hAllBlks : checkTargetBlocks (mkReshapeCtx sfn tfn wit) wit.maxThread tfn.blocks = true) :
    ∀ (k kS : Nat) (bS bT : BlockId) (ρS ρT : ValEnv) (st0 : σ)
      (bEnd : BlockId) (ρEnd : ValEnv) (stEnd : σ) (tr : List Trace),
      k * wit.maxThread ≤ kS →
      BlockPath O dataEnv sfn kS bS ρS st0 bEnd ρEnd stEnd tr →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit) bS ρS bT ρT →
      ∃ kT bT' ρT' stF trT, k ≤ kT ∧ BlockPath O dataEnv tfn kT bT ρT st0 bT' ρT' stF trT := by
  intro k
  induction k with
  | zero =>
    intro _ _ bT _ ρT st0 _ _ _ _ _ _ _
    exact ⟨0, bT, ρT, st0, [], Nat.le_refl 0, BlockPath.zero⟩
  | succ k' ih =>
    intro kS bS bT ρS ρT st0 bEnd ρEnd stEnd tr hGe hPathS hSim
    have hMul : (k' + 1) * wit.maxThread = k' * wit.maxThread + wit.maxThread := Nat.succ_mul k' wit.maxThread
    have hGeOne : wit.maxThread ≤ kS := by omega
    rcases blockPath_source_progress_one O dataEnv sfn tfn wit hAllBlks
      (maxRankOf wit.rank) kS bS bT ρS ρT st0 bEnd ρEnd stEnd tr hGeOne (rankOf_le_maxRankOf wit.rank bT) hPathS hSim
      with ⟨kT1, bT1, ρT1, st1, tr1, kS', bS1, ρS1, tr2, hGe1, hle, hPathT1, hPathS', hSim1⟩
    have hGeNext : k' * wit.maxThread ≤ kS' := by omega
    rcases ih kS' bS1 bT1 ρS1 ρT1 st1 bEnd ρEnd stEnd tr2 hGeNext hPathS' hSim1
      with ⟨kT2, bT2, ρT2, stF, trT2, hGe2, hPathT2⟩
    exact ⟨kT1 + kT2, bT2, ρT2, stF, tr1 ++ trT2, by omega, blockPath_append O dataEnv tfn hPathT1 hPathT2⟩

/-! ## Entry Parameter Bijection & Top-Level Two-Way Soundness Theorems -/

theorem lookup_buildZipMap :
    ∀ (ss ts : List VarId) (vS vT : VarId),
      ss.length = ts.length →
      NatTrie.lookup (buildZipMap ss ts) vS = some vT →
      ∃ i, ∃ (hS : i < ss.length) (hT : i < ts.length), ss[i]'hS = vS ∧ ts[i]'hT = vT := by
  intro ss
  induction ss with
  | nil =>
    intro ts vS vT hLen hLook
    cases ts with
    | nil => simp [buildZipMap, NatTrie.lookup_empty] at hLook
    | cons _ _ => simp at hLen
  | cons s ss' ih =>
    intro ts vS vT hLen hLook
    cases ts with
    | nil => simp at hLen
    | cons t ts' =>
      simp only [buildZipMap] at hLook
      by_cases h : vS = s
      · subst h
        rw [NatTrie.lookup_insert_same] at hLook; injection hLook with ht; subst ht
        exact ⟨0, Nat.zero_lt_succ _, Nat.zero_lt_succ _, rfl, rfl⟩
      · rw [NatTrie.lookup_insert_other _ _ _ _ h] at hLook
        rcases ih ts' vS vT (by simpa using hLen) hLook with ⟨i, hS, hT, hsEq, htEq⟩
        exact ⟨i + 1, Nat.succ_lt_succ hS, Nat.succ_lt_succ hT, hsEq, htEq⟩

theorem checkRenInZip_mem (zMap : NatTrie VarId) :
    ∀ (ren : List (VarId × VarId)),
      checkRenInZip zMap ren = true →
      ∀ vS vT, (vS, vT) ∈ ren → NatTrie.lookup zMap vS = some vT := by
  intro ren
  induction ren with
  | nil => intro _ _ _ hm; cases hm
  | cons p rest ih =>
    rcases p with ⟨s0, t0⟩
    intro hOk vS vT hm
    simp only [checkRenInZip, Bool.and_eq_true, beq_iff_eq] at hOk
    cases hm with
    | head => exact hOk.1
    | tail _ hin => exact ih hOk.2 vS vT hin

theorem entry_pairAgrees (sParams tParams : List VarId) (ren : List (VarId × VarId))
    (argVals : List Int)
    (hDistS : natListDistinct sParams = true) (hDistT : natListDistinct tParams = true)
    (hBij : checkEntryRenBijective sParams tParams ren = true)
    (hLen : argVals.length = tParams.length) :
    PairAgrees ren
      (bindValList sParams argVals (fun _ => none))
      (bindValList tParams argVals (fun _ => none)) := by
  unfold checkEntryRenBijective at hBij
  simp only [Bool.and_eq_true, beq_iff_eq] at hBij
  rcases hBij with ⟨⟨⟨⟨⟨hPLen, _⟩, _⟩, _⟩, _⟩, hInZip⟩
  have hNoDupS := natListDistinct_sound sParams hDistS
  have hNoDupT := natListDistinct_sound tParams hDistT
  have hBind : ∀ (ps : List VarId) (xs : List Int) (ρ : ValEnv) (i : Nat)
      (_ : NoDup ps) (_ : xs.length = ps.length) (hi : i < ps.length),
      bindValList ps xs ρ (ps[i]'hi) = some (xs[i]'(by omega)) := by
    intro ps
    induction ps with
    | nil => intro _ _ _ _ _ hi; exact absurd hi (Nat.not_lt_zero _)
    | cons p ps' ih =>
      intro xs ρ i hD hL hi
      cases xs with
      | nil => simp at hL
      | cons x xs' =>
        rcases hD with ⟨hNotIn, hD'⟩
        cases i with
        | zero =>
          simp only [bindValList, List.getElem_cons_zero]
          have hNotMem : ∀ (qs : List VarId) (ys : List Int) (σ : ValEnv),
              (∀ q ∈ qs, q ≠ p) → bindValList qs ys σ p = σ p := by
            intro qs
            induction qs with
            | nil => intro _ _ _; rfl
            | cons q qs' ihq =>
              intro ys σ hNe
              cases ys with
              | nil => rfl
              | cons y ys' =>
                simp only [bindValList]
                rw [ihq ys' (valEnvPut σ q y) (fun q' hq' => hNe q' (List.mem_cons_of_mem q hq'))]
                have hqp : (p == q) = false := beq_false_of_ne (Ne.symm (hNe q (List.mem_cons_self ..)))
                simp [valEnvPut, hqp]
          rw [hNotMem ps' xs' (valEnvPut ρ p x) hNotIn]
          simp [valEnvPut]
        | succ j =>
          exact ih xs' (valEnvPut ρ p x) j hD' (by simpa using hL) (by simpa using hi)
  intro vS vT hMem
  have hLook := checkRenInZip_mem (buildZipMap sParams tParams) ren hInZip vS vT hMem
  rcases lookup_buildZipMap sParams tParams vS vT hPLen hLook with ⟨i, hiS, hiT, hsEq, htEq⟩
  rw [← hsEq, ← htEq]
  exact ⟨argVals[i]'(by omega),
         hBind sParams argVals (fun _ => none) i hNoDupS (by omega) hiS,
         hBind tParams argVals (fun _ => none) i hNoDupT hLen hiT⟩

/-- Per-function genuine two-way soundness theorem (`checkReshapeFn_sound`):
    proves `FnEquivTwoWay` (two-way `EvalFn`, explicit linear step/fuel bounds in both directions,
    exact finite trace-prefix equivalence `TracePrefixEquiv`, and two-way `Diverges`). -/
theorem checkReshapeFn_sound (dataEnv : List RshDataEntry) (sfn tfn : RshFn) (wit : FnReshapeWitness)
    (hOk : checkReshapeFn sfn tfn wit = true) :
    FnEquivTwoWay dataEnv sfn tfn := by
  unfold checkReshapeFn at hOk
  dsimp only at hOk
  simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq, and_assoc] at hOk
  rcases hOk with ⟨hName, hPT, hRT, hAttr, hSPLen, hTPLen, hDistS, hDistT, _, _, _, _,
                   hEntryS, hEntryT, _, _, hMaxGe, _, hOrig, hInvE, hRenE, hBlks⟩
  have hSEx : ∃ sblk, findBlock sfn.blocks sfn.entryBlk = some sblk := by
    simp only [mkReshapeCtx, lookup_buildBlockMap, Option.isSome_iff_exists] at hEntryS
    exact hEntryS
  have hTEx : ∃ tblk, findBlock tfn.blocks tfn.entryBlk = some tblk := by
    simp only [mkReshapeCtx, lookup_buildBlockMap, Option.isSome_iff_exists] at hEntryT
    exact hEntryT
  have hPTLen : sfn.paramTypes.length = tfn.paramTypes.length := congrArg List.length hPT
  have hParamLenEq : sfn.params.length = tfn.params.length := by omega
  have hSimInit : ∀ argVals, argVals.length = tfn.params.length →
      SimState sfn tfn (mkReshapeCtx sfn tfn wit)
        sfn.entryBlk (bindValList sfn.params argVals (fun _ => none))
        tfn.entryBlk (bindValList tfn.params argVals (fun _ => none)) := by
    intro argVals hALen
    refine ⟨hSEx, hTEx, hOrig, ?_, ?_⟩
    · cases hRE : NatTrie.lookup (mkReshapeCtx sfn tfn wit).ren tfn.entryBlk with
      | none =>
        simp [hRE] at hRenE
        intro _ _ hm; cases hm
      | some er =>
        simp [hRE] at hRenE
        exact entry_pairAgrees sfn.params tfn.params er argVals hDistS hDistT hRenE hALen
    · cases hIE : NatTrie.lookup (mkReshapeCtx sfn tfn wit).inv tfn.entryBlk with
      | none => intro _ hm; cases hm
      | some iv =>
        simp [hIE] at hInvE
        subst hInvE; intro _ hm; cases hm
  refine ⟨hName, hPT, hRT, hAttr, ?_, maxRankOf wit.rank + 1, wit.maxThread, Nat.succ_le_succ (Nat.zero_le _), hMaxGe, ?_⟩
  · -- `TracePrefixEquiv`: exact two-way finite trace-prefix equivalence (`RunPrefix tfn <-> RunPrefix sfn`)
    intro σ Trace O argVals st0 tr
    constructor
    · rintro ⟨hALen, kT, bT', ρT', stF, tr1, tr2, hPathT, ⟨tblk, hFindT, hPrefT⟩, rfl⟩
      rcases runPrefix_target_to_source O dataEnv sfn tfn wit hBlks
        sfn.entryBlk tfn.entryBlk _ _ st0 kT bT' ρT' stF tr1 tr2 tblk
        (hSimInit argVals hALen) hPathT hFindT hPrefT
        with ⟨kS, bS', ρS', stEnd, trA, trB, hPathS, hPrefS, hTrEq⟩
      exact ⟨by omega, kS, bS', ρS', stEnd, trA, trB, hPathS, hPrefS, hTrEq⟩
    · rintro ⟨hALen, kS, bS', ρS', stF, tr1, tr2, hPathS, ⟨sblk, hFindS, hPrefS⟩, rfl⟩
      rcases runPrefix_source_to_target_aux O dataEnv sfn tfn wit hBlks
        kS (maxRankOf wit.rank) kS sfn.entryBlk tfn.entryBlk _ _ st0 bS' ρS' stF tr1 tr2 sblk
        (Nat.le_refl _) (rankOf_le_maxRankOf wit.rank tfn.entryBlk) hPathS hFindS hPrefS
        (hSimInit argVals (by omega))
        with ⟨kT, bT', ρT', stEnd, trA, trB, hPathT, hPrefT, hTrEq⟩
      exact ⟨by omega, kT, bT', ρT', stEnd, trA, trB, hPathT, hPrefT, hTrEq⟩
  · intro σ Trace O argVals st0
    refine ⟨?_, ?_, ?_, ?_⟩
    · -- Full two-way `EvalFn tfn <-> EvalFn sfn`
      intro out stF tr
      constructor
      · rintro ⟨hALen, nT, hEvT⟩
        rcases evalSteps_target_to_source O dataEnv sfn tfn wit hBlks hEvT (hSimInit argVals hALen)
          with ⟨nS, _, hEvS⟩
        exact ⟨by omega, nS, hEvS⟩
      · rintro ⟨hALen, nS, hEvS⟩
        rcases evalSteps_source_to_target O dataEnv sfn tfn wit hBlks hEvS (hSimInit argVals (by omega))
          with ⟨nT, _, hEvT⟩
        exact ⟨by omega, nT, hEvT⟩
    · -- Source -> Target explicit linear step bound `nT <= nS * (maxRank + 1)`
      intro nS out stF tr hALen hEvS
      exact evalSteps_source_to_target O dataEnv sfn tfn wit hBlks hEvS (hSimInit argVals (by omega))
    · -- Target -> Source explicit linear step bound `nS <= nT * maxThread`
      intro nT out stF tr hALen hEvT
      exact evalSteps_target_to_source O dataEnv sfn tfn wit hBlks hEvT (hSimInit argVals hALen)
    · -- Two-way divergence preservation `Diverges tfn <-> Diverges sfn`
      constructor
      · rintro ⟨hALen, hDivT⟩
        refine ⟨by omega, fun k => ?_⟩
        rcases hDivT (k * (maxRankOf wit.rank + 1)) with ⟨bT', ρT', stF, tr, hPathT⟩
        rcases blockPath_target_to_source_steps O dataEnv sfn tfn wit hBlks
          k tfn.entryBlk _ st0 bT' ρT' stF tr sfn.entryBlk _ hPathT (hSimInit argVals hALen)
          with ⟨kS, bS', ρS', hGe, hPathS, _⟩
        exact blockPath_truncate O dataEnv sfn hGe hPathS
      · rintro ⟨hALen, hDivS⟩
        refine ⟨by omega, fun k => ?_⟩
        rcases hDivS (k * wit.maxThread) with ⟨bS', ρS', stF, tr, hPathS⟩
        rcases blockPath_source_to_target_steps O dataEnv sfn tfn wit hBlks
          k (k * wit.maxThread) sfn.entryBlk tfn.entryBlk _ _ st0 bS' ρS' stF tr
          (Nat.le_refl _) hPathS (hSimInit argVals (by omega))
          with ⟨kT, bT', ρT', stFT, trT, hGe, hPathT⟩
        exact blockPath_truncate O dataEnv tfn hGe hPathT

/-- Top-level H2-B soundness theorem: whenever `checkReshapeMod srcMod tgtMod wits = true`,
    `srcMod` and `tgtMod` satisfy genuine two-way operational equivalence (`ReshapeEquivTwoWay`). -/
theorem checkReshapeMod_sound (srcMod tgtMod : RshMod) (wits : ModReshapeWitness)
    (hOk : checkReshapeMod srcMod tgtMod wits = true) :
    ReshapeEquivTwoWay srcMod tgtMod := by
  unfold checkReshapeMod at hOk
  simp only [Bool.and_eq_true] at hOk
  rcases hOk with ⟨hDataB, hFns⟩
  have hData : srcMod.dataEnv = tgtMod.dataEnv := eq_of_beq hDataB
  have hAux : ∀ (sfs tfs : List RshFn),
      checkReshapeFns (buildWitMap wits) sfs tfs = true →
      sfs.length = tfs.length ∧
      ∀ i (hS : i < sfs.length) (hT : i < tfs.length),
        FnEquivTwoWay srcMod.dataEnv (sfs[i]'hS) (tfs[i]'hT) := by
    intro sfs
    induction sfs with
    | nil =>
      intro tfs h
      cases tfs with
      | nil => exact ⟨rfl, fun i hS _ => nomatch hS⟩
      | cons _ _ => simp [checkReshapeFns] at h
    | cons sf srest ih =>
      intro tfs h
      cases tfs with
      | nil => simp [checkReshapeFns] at h
      | cons tf trest =>
        simp only [checkReshapeFns] at h
        cases hW : lookupWit (buildWitMap wits) sf.name with
        | none => simp [hW] at h
        | some w =>
          simp only [hW, Bool.and_eq_true] at h
          rcases ih trest h.2 with ⟨hLen, hRest⟩
          refine ⟨by simp [hLen], ?_⟩
          intro i hS hT
          cases i with
          | zero => exact checkReshapeFn_sound srcMod.dataEnv sf tf w h.1
          | succ j => exact hRest j (Nat.lt_of_succ_lt_succ hS) (Nat.lt_of_succ_lt_succ hT)
  rcases hAux srcMod.fns tgtMod.fns hFns with ⟨hLen, hEach⟩
  exact ⟨hData, hLen, hEach⟩

/-! ## Explicit 64-Bit AIR Projection Adequacy & Module-Level Mutual Tailcall Lifting (`GPT-B H1`) -/

/-- 64-bit AIR word-level runtime oracle whose data lookups and stateful ops operate directly
    on exact 64-bit two's-complement machine words (`BitVec 64`). -/
structure Air64Oracle (σ Trace : Type) where
  dataWord  : List RshDataEntry → String → BitVec 64
  stepEff64 : EffOp → List (BitVec 64) → σ → Option (List (BitVec 64) × σ × List Trace)

/-- Canonical projection of a 64-bit AIR word oracle into `RshOracle` via signed 64-bit `toInt`. -/
def Air64Oracle.toRshOracle {σ Trace : Type} (O64 : Air64Oracle σ Trace) : RshOracle σ Trace :=
  { dataVal := fun dEnv lbl => (O64.dataWord dEnv lbl).toInt
  , stepEff := fun op xs st =>
      match O64.stepEff64 op (xs.map i64Word) st with
      | none => none
      | some (ys, st1, tr) => some (ys.map BitVec.toInt, st1, tr) }

/-- Concrete 64-bit AIR module call configuration (callee symbol, 64-bit word args, heap state). -/
structure AirWordState (σ : Type) where
  callee : String
  args64 : List (BitVec 64)
  heap   : σ
  deriving DecidableEq, Repr

/-- Module-level observable outcome of a 64-bit AIR mutual-tailcall execution. -/
inductive AirLoopOutcome where
  | ret64         (vals : List (BitVec 64))
  | trap64        (kind : TrapKind) (payload : Option (BitVec 64))
  | extTailcall64 (attrs : TailCallAttrs) (callee : String) (args : List (BitVec 64))
  deriving DecidableEq, Repr

/-- Lookup a function by symbol name in a module's function list. -/
def findFn (fns : List RshFn) (name : String) : Option RshFn :=
  match fns with
  | [] => none
  | f :: rest => if f.name == name then some f else findFn rest name

/-- Module-level 64-bit AIR mutual-tailcall evaluator (`evalAirCallLoop`):
    genuinely iterates local `.tailcall` outcomes into the callee's entry block inside module `m`
    across arbitrary mutual tailcall chains of length `hops`, accumulating exact heap states and
    traces; only external tailcalls (target symbol not in `m`) exit as `.extTailcall64`. -/
inductive evalAirCallLoop {σ Trace : Type} (O64 : Air64Oracle σ Trace) (m : RshMod) :
    Nat → AirWordState σ → AirLoopOutcome → σ → List Trace → Prop where
  | retDone {fn st0 vals stF tr} :
      findFn m.fns st0.callee = some fn →
      EvalFn O64.toRshOracle m.dataEnv fn (st0.args64.map BitVec.toInt) st0.heap
        (.ret vals) stF tr →
      evalAirCallLoop O64 m 1 st0 (.ret64 (vals.map i64Word)) stF tr
  | trapDone {fn st0 kind pay stF tr} :
      findFn m.fns st0.callee = some fn →
      EvalFn O64.toRshOracle m.dataEnv fn (st0.args64.map BitVec.toInt) st0.heap
        (.trap kind pay) stF tr →
      evalAirCallLoop O64 m 1 st0 (.trap64 kind (pay.map i64Word)) stF tr
  | extTailDone {fn st0 attrs nextFn nextArgs stF tr} :
      findFn m.fns st0.callee = some fn →
      findFn m.fns nextFn = none →
      EvalFn O64.toRshOracle m.dataEnv fn (st0.args64.map BitVec.toInt) st0.heap
        (.tailcall attrs nextFn nextArgs) stF tr →
      evalAirCallLoop O64 m 1 st0 (.extTailcall64 attrs nextFn (nextArgs.map i64Word)) stF tr
  | tailStep {hops fn nextFnRec st0 attrs nextFn nextArgs st1 tr1 out stF tr2} :
      findFn m.fns st0.callee = some fn →
      findFn m.fns nextFn = some nextFnRec →
      EvalFn O64.toRshOracle m.dataEnv fn (st0.args64.map BitVec.toInt) st0.heap
        (.tailcall attrs nextFn nextArgs) st1 tr1 →
      evalAirCallLoop O64 m hops { callee := nextFn, args64 := nextArgs.map i64Word, heap := st1 }
        out stF tr2 →
      evalAirCallLoop O64 m (hops + 1) st0 out stF (tr1 ++ tr2)

/-- `k`-hop internal module tailcall chain (for mutual tailcall trace prefixes and divergence). -/
inductive AirTailChain {σ Trace : Type} (O64 : Air64Oracle σ Trace) (m : RshMod) :
    Nat → AirWordState σ → AirWordState σ → List Trace → Prop where
  | zero {st0} : AirTailChain O64 m 0 st0 st0 []
  | step {k fn nextFnRec st0 attrs nextFn nextArgs st1 tr1 stEnd tr2} :
      findFn m.fns st0.callee = some fn →
      findFn m.fns nextFn = some nextFnRec →
      EvalFn O64.toRshOracle m.dataEnv fn (st0.args64.map BitVec.toInt) st0.heap
        (.tailcall attrs nextFn nextArgs) st1 tr1 →
      AirTailChain O64 m k { callee := nextFn, args64 := nextArgs.map i64Word, heap := st1 }
        stEnd tr2 →
      AirTailChain O64 m (k + 1) st0 stEnd (tr1 ++ tr2)

/-- Module-level finite observable trace prefix across arbitrary mutual tailcall chains:
    `k` completed internal tailcall hops emitting `tr1`, followed by a finite prefix `tr2`
    inside the active callee's body. -/
def AirTailLoopPrefix {σ Trace : Type} (O64 : Air64Oracle σ Trace) (m : RshMod)
    (st0 : AirWordState σ) (tr : List Trace) : Prop :=
  ∃ k stMid tr1 tr2 fn,
    AirTailChain O64 m k st0 stMid tr1 ∧
    findFn m.fns stMid.callee = some fn ∧
    RunPrefix O64.toRshOracle m.dataEnv fn (stMid.args64.map BitVec.toInt) stMid.heap tr2 ∧
    tr = tr1 ++ tr2

/-- Module-level divergence across arbitrary mutual tailcall chains: EITHER infinitely many
    internal mutual tailcall hops (`f -> g -> f -> ...`), OR reaching an internal callee after
    `k` tailcall hops whose own body diverges. -/
def AirTailLoopDiverges {σ Trace : Type} (O64 : Air64Oracle σ Trace) (m : RshMod)
    (st0 : AirWordState σ) : Prop :=
  (∀ k, ∃ stEnd tr, AirTailChain O64 m k st0 stEnd tr) ∨
  (∃ k stMid tr1 fn,
    AirTailChain O64 m k st0 stMid tr1 ∧
    findFn m.fns stMid.callee = some fn ∧
    Diverges O64.toRshOracle m.dataEnv fn (stMid.args64.map BitVec.toInt) stMid.heap)

/-- Explicit 64-bit AIR CFG-reshaping projection adequacy witness (`RshAirAdequacy`):
    certifies that `srcMod` and `tgtMod` share identical read-only static data segments and
    identical callable function symbol tables and signatures. -/
structure RshAirAdequacy (srcMod tgtMod : RshMod) : Prop where
  dataEnvEq : srcMod.dataEnv = tgtMod.dataEnv
  fnCountEq : srcMod.fns.length = tgtMod.fns.length
  fnNameEq  : ∀ i (hS : i < srcMod.fns.length) (hT : i < tgtMod.fns.length),
                (srcMod.fns[i]'hS).name = (tgtMod.fns[i]'hT).name
  fnSigEq   : ∀ i (hS : i < srcMod.fns.length) (hT : i < tgtMod.fns.length),
                (srcMod.fns[i]'hS).paramTypes = (tgtMod.fns[i]'hT).paramTypes ∧
                (srcMod.fns[i]'hS).retTypes = (tgtMod.fns[i]'hT).retTypes ∧
                (srcMod.fns[i]'hS).attrs = (tgtMod.fns[i]'hT).attrs

/-- Module-level two-way 64-bit AIR multi-call/tailcall equivalence (`AirTailLoopEquiv`):
    proves projection adequacy (`RshAirAdequacy`), hop-preserving two-way `evalAirCallLoop`
    termination equivalence, exact two-way finite trace-prefix equivalence across mutual
    tailcalls (`AirTailLoopPrefix`), and two-way module divergence equivalence
    (`AirTailLoopDiverges`). -/
def AirTailLoopEquiv (srcMod tgtMod : RshMod) : Prop :=
  RshAirAdequacy srcMod tgtMod ∧
  ∀ {σ Trace : Type} (O64 : Air64Oracle σ Trace) (st0 : AirWordState σ),
    (∀ hops out stF tr,
      evalAirCallLoop O64 tgtMod hops st0 out stF tr ↔
      evalAirCallLoop O64 srcMod hops st0 out stF tr) ∧
    (∀ tr,
      AirTailLoopPrefix O64 tgtMod st0 tr ↔
      AirTailLoopPrefix O64 srcMod st0 tr) ∧
    (AirTailLoopDiverges O64 tgtMod st0 ↔
     AirTailLoopDiverges O64 srcMod st0)

theorem findFn_equiv (dataEnv : List RshDataEntry) :
    ∀ (sfs tfs : List RshFn),
      sfs.length = tfs.length →
      (∀ i (hS : i < sfs.length) (hT : i < tfs.length),
        FnEquivTwoWay dataEnv (sfs[i]'hS) (tfs[i]'hT)) →
      ∀ name,
        (findFn sfs name = none ↔ findFn tfs name = none) ∧
        (∀ sf, findFn sfs name = some sf →
          ∃ tf, findFn tfs name = some tf ∧ FnEquivTwoWay dataEnv sf tf) ∧
        (∀ tf, findFn tfs name = some tf →
          ∃ sf, findFn sfs name = some sf ∧ FnEquivTwoWay dataEnv sf tf) := by
  intro sfs
  induction sfs with
  | nil =>
    intro tfs hLen _ name
    cases tfs with
    | nil => exact ⟨Iff.rfl, fun _ h => by simp [findFn] at h, fun _ h => by simp [findFn] at h⟩
    | cons _ _ => simp at hLen
  | cons sf srest ih =>
    intro tfs hLen hEq name
    cases tfs with
    | nil => simp at hLen
    | cons tf trest =>
      have hHead : FnEquivTwoWay dataEnv sf tf :=
        hEq 0 (Nat.zero_lt_succ _) (Nat.zero_lt_succ _)
      have hNameEq : sf.name = tf.name := hHead.1
      have hRest := ih trest (by simpa using hLen)
        (fun i hS hT => hEq (i + 1) (Nat.succ_lt_succ hS) (Nat.succ_lt_succ hT)) name
      simp only [findFn, hNameEq]
      by_cases hc : (tf.name == name) = true
      · simp only [hc, ↓reduceIte]
        refine ⟨by simp, ?_, ?_⟩
        · intro sf' h; injection h with hs; subst hs; exact ⟨tf, rfl, hHead⟩
        · intro tf' h; injection h with ht; subst ht; exact ⟨sf, rfl, hHead⟩
      · have hcf : (tf.name == name) = false := Bool.eq_false_iff.mpr hc
        simp only [hcf, Bool.false_eq_true, ↓reduceIte]
        exact hRest

theorem evalAirCallLoop_equiv_dir {σ Trace : Type} (O64 : Air64Oracle σ Trace)
    (m1 m2 : RshMod)
    (hNone : ∀ name, findFn m1.fns name = none → findFn m2.fns name = none)
    (hSome : ∀ name f1, findFn m1.fns name = some f1 →
      ∃ f2, findFn m2.fns name = some f2 ∧
        ∀ argVals st0 out stF tr,
          EvalFn O64.toRshOracle m1.dataEnv f1 argVals st0 out stF tr →
          EvalFn O64.toRshOracle m2.dataEnv f2 argVals st0 out stF tr) :
    ∀ {hops st0 out stF tr},
      evalAirCallLoop O64 m1 hops st0 out stF tr →
      evalAirCallLoop O64 m2 hops st0 out stF tr := by
  intro hops st0 out stF tr hLoop
  induction hLoop with
  | retDone hFind hEv =>
    rcases hSome _ _ hFind with ⟨f2, hFind2, hEv2⟩
    exact evalAirCallLoop.retDone hFind2 (hEv2 _ _ _ _ _ hEv)
  | trapDone hFind hEv =>
    rcases hSome _ _ hFind with ⟨f2, hFind2, hEv2⟩
    exact evalAirCallLoop.trapDone hFind2 (hEv2 _ _ _ _ _ hEv)
  | extTailDone hFind hNoNext hEv =>
    rcases hSome _ _ hFind with ⟨f2, hFind2, hEv2⟩
    exact evalAirCallLoop.extTailDone hFind2 (hNone _ hNoNext) (hEv2 _ _ _ _ _ hEv)
  | tailStep hFind hNext hEv _ ih =>
    rcases hSome _ _ hFind with ⟨f2, hFind2, hEv2⟩
    rcases hSome _ _ hNext with ⟨next2, hNext2, _⟩
    exact evalAirCallLoop.tailStep hFind2 hNext2 (hEv2 _ _ _ _ _ hEv) ih

theorem airTailChain_equiv_dir {σ Trace : Type} (O64 : Air64Oracle σ Trace)
    (m1 m2 : RshMod)
    (hSome : ∀ name f1, findFn m1.fns name = some f1 →
      ∃ f2, findFn m2.fns name = some f2 ∧
        ∀ argVals st0 out stF tr,
          EvalFn O64.toRshOracle m1.dataEnv f1 argVals st0 out stF tr →
          EvalFn O64.toRshOracle m2.dataEnv f2 argVals st0 out stF tr) :
    ∀ {k st0 stEnd tr},
      AirTailChain O64 m1 k st0 stEnd tr →
      AirTailChain O64 m2 k st0 stEnd tr := by
  intro k st0 stEnd tr hChain
  induction hChain with
  | zero => exact AirTailChain.zero
  | step hFind hNext hEv _ ih =>
    rcases hSome _ _ hFind with ⟨f2, hFind2, hEv2⟩
    rcases hSome _ _ hNext with ⟨next2, hNext2, _⟩
    exact AirTailChain.step hFind2 hNext2 (hEv2 _ _ _ _ _ hEv) ih

/-- Top-level 64-bit AIR projection adequacy & mutual-tailcall lifting theorem (`GPT-B H1`):
    whenever `checkReshapeMod srcMod tgtMod wits = true`, `srcMod` and `tgtMod` satisfy
    `AirTailLoopEquiv` across arbitrary 64-bit word mutual tailcall chains (`evalAirCallLoop`),
    finite observable trace prefixes (`AirTailLoopPrefix`), and divergence (`AirTailLoopDiverges`)! -/
theorem checkReshapeMod_sound_air64 (srcMod tgtMod : RshMod) (wits : ModReshapeWitness)
    (hOk : checkReshapeMod srcMod tgtMod wits = true) :
    AirTailLoopEquiv srcMod tgtMod := by
  rcases checkReshapeMod_sound srcMod tgtMod wits hOk with ⟨hData, hLen, hEach⟩
  have hAdeq : RshAirAdequacy srcMod tgtMod :=
    { dataEnvEq := hData
    , fnCountEq := hLen
    , fnNameEq  := fun i hS hT => (hEach i hS hT).1
    , fnSigEq   := fun i hS hT =>
        let hE := hEach i hS hT
        ⟨hE.2.1, hE.2.2.1, hE.2.2.2.1⟩ }
  refine ⟨hAdeq, fun {σ Trace} O64 st0 => ?_⟩
  have hFind := findFn_equiv srcMod.dataEnv srcMod.fns tgtMod.fns hLen hEach
  have hTgtToSrcEv : ∀ name tf, findFn tgtMod.fns name = some tf →
      ∃ sf, findFn srcMod.fns name = some sf ∧
        ∀ argVals st out stF tr,
          EvalFn O64.toRshOracle tgtMod.dataEnv tf argVals st out stF tr →
          EvalFn O64.toRshOracle srcMod.dataEnv sf argVals st out stF tr := by
    intro name tf hFT
    rcases (hFind name).2.2 tf hFT with ⟨sf, hFS, hEq⟩
    refine ⟨sf, hFS, fun argVals st out stF tr hEv => ?_⟩
    rcases hEq with ⟨_, _, _, _, _, _, _, _, _, hOps⟩
    rw [← hData] at hEv
    exact ((hOps O64.toRshOracle argVals st).1 out stF tr).mp hEv
  have hSrcToTgtEv : ∀ name sf, findFn srcMod.fns name = some sf →
      ∃ tf, findFn tgtMod.fns name = some tf ∧
        ∀ argVals st out stF tr,
          EvalFn O64.toRshOracle srcMod.dataEnv sf argVals st out stF tr →
          EvalFn O64.toRshOracle tgtMod.dataEnv tf argVals st out stF tr := by
    intro name sf hFS
    rcases (hFind name).2.1 sf hFS with ⟨tf, hFT, hEq⟩
    refine ⟨tf, hFT, fun argVals st out stF tr hEv => ?_⟩
    rcases hEq with ⟨_, _, _, _, _, _, _, _, _, hOps⟩
    rw [← hData]
    exact ((hOps O64.toRshOracle argVals st).1 out stF tr).mpr hEv
  refine ⟨?_, ?_, ?_⟩
  · -- Hop-preserving two-way `evalAirCallLoop` equivalence across arbitrary mutual tailcall chains
    intro hops out stF tr
    constructor
    · exact evalAirCallLoop_equiv_dir O64 tgtMod srcMod
        (fun name hN => (hFind name).1.mpr hN) hTgtToSrcEv
    · exact evalAirCallLoop_equiv_dir O64 srcMod tgtMod
        (fun name hN => (hFind name).1.mp hN) hSrcToTgtEv
  · -- Two-way module-level finite trace-prefix equivalence across mutual tailcalls
    intro tr
    constructor
    · rintro ⟨k, stMid, tr1, tr2, tf, hChain, hFT, hPref, rfl⟩
      rcases (hFind stMid.callee).2.2 tf hFT with ⟨sf, hFS, hEq⟩
      have hChainS := airTailChain_equiv_dir O64 tgtMod srcMod hTgtToSrcEv hChain
      rw [← hData] at hPref
      have hPrefS := (hEq.2.2.2.2.1 O64.toRshOracle (stMid.args64.map BitVec.toInt) stMid.heap tr2).mp hPref
      exact ⟨k, stMid, tr1, tr2, sf, hChainS, hFS, hPrefS, rfl⟩
    · rintro ⟨k, stMid, tr1, tr2, sf, hChain, hFS, hPref, rfl⟩
      rcases (hFind stMid.callee).2.1 sf hFS with ⟨tf, hFT, hEq⟩
      have hChainT := airTailChain_equiv_dir O64 srcMod tgtMod hSrcToTgtEv hChain
      have hPrefT := (hEq.2.2.2.2.1 O64.toRshOracle (stMid.args64.map BitVec.toInt) stMid.heap tr2).mpr hPref
      rw [hData] at hPrefT
      exact ⟨k, stMid, tr1, tr2, tf, hChainT, hFT, hPrefT, rfl⟩
  · -- Two-way module-level divergence equivalence (infinite mutual tailcalls OR callee divergence)
    constructor
    · rintro (hInf | ⟨k, stMid, tr1, tf, hChain, hFT, hDiv⟩)
      · left; intro k
        rcases hInf k with ⟨stEnd, tr, hChain⟩
        exact ⟨stEnd, tr, airTailChain_equiv_dir O64 tgtMod srcMod hTgtToSrcEv hChain⟩
      · right
        rcases (hFind stMid.callee).2.2 tf hFT with ⟨sf, hFS, hEq⟩
        rcases hEq with ⟨_, _, _, _, _, _, _, _, _, hOps⟩
        have hChainS := airTailChain_equiv_dir O64 tgtMod srcMod hTgtToSrcEv hChain
        rw [← hData] at hDiv
        have hDivS := (hOps O64.toRshOracle (stMid.args64.map BitVec.toInt) stMid.heap).2.2.2.mp hDiv
        exact ⟨k, stMid, tr1, sf, hChainS, hFS, hDivS⟩
    · rintro (hInf | ⟨k, stMid, tr1, sf, hChain, hFS, hDiv⟩)
      · left; intro k
        rcases hInf k with ⟨stEnd, tr, hChain⟩
        exact ⟨stEnd, tr, airTailChain_equiv_dir O64 srcMod tgtMod hSrcToTgtEv hChain⟩
      · right
        rcases (hFind stMid.callee).2.1 sf hFS with ⟨tf, hFT, hEq⟩
        rcases hEq with ⟨_, _, _, _, _, _, _, _, _, hOps⟩
        have hChainT := airTailChain_equiv_dir O64 srcMod tgtMod hSrcToTgtEv hChain
        have hDivT := (hOps O64.toRshOracle (stMid.args64.map BitVec.toInt) stMid.heap).2.2.2.mpr hDiv
        rw [hData] at hDivT
        exact ⟨k, stMid, tr1, tf, hChainT, hFT, hDivT⟩

/-! ## Mandatory `#print axioms` Audit for Every Public Theorem -/

#print axioms Alien.Tv.Reshape.wordTrue_i64Word_toInt
#print axioms Alien.Tv.Reshape.NatTrie.lookupFuel_empty
#print axioms Alien.Tv.Reshape.NatTrie.lookup_empty
#print axioms Alien.Tv.Reshape.NatTrie.lookupFuel_eq_of_le
#print axioms Alien.Tv.Reshape.NatTrie.lookupFuel_insertFuel_same
#print axioms Alien.Tv.Reshape.NatTrie.lookupFuel_insertFuel_other
#print axioms Alien.Tv.Reshape.NatTrie.lookup_insert_same
#print axioms Alien.Tv.Reshape.NatTrie.lookup_insert_other
#print axioms Alien.Tv.Reshape.natListDistinctAux_sound
#print axioms Alien.Tv.Reshape.natListDistinct_sound
#print axioms Alien.Tv.Reshape.lookup_buildBlockMap
#print axioms Alien.Tv.Reshape.findBlock_bid
#print axioms Alien.Tv.Reshape.findBlock_mem
#print axioms Alien.Tv.Reshape.rankOf_le_maxRankOf
#print axioms Alien.Tv.Reshape.cmpNat_eq_iff
#print axioms Alien.Tv.Reshape.cmpNat_lt_iff
#print axioms Alien.Tv.Reshape.cmpNat_gt_iff_lt
#print axioms Alien.Tv.Reshape.cmpNat_trans
#print axioms Alien.Tv.Reshape.cmpInt_eq_iff
#print axioms Alien.Tv.Reshape.cmpInt_lt_iff
#print axioms Alien.Tv.Reshape.cmpInt_gt_iff_lt
#print axioms Alien.Tv.Reshape.cmpInt_trans
#print axioms Alien.Tv.Reshape.cmpList_eq_iff
#print axioms Alien.Tv.Reshape.cmpList_gt_iff_lt
#print axioms Alien.Tv.Reshape.cmpList_trans
#print axioms Alien.Tv.Reshape.cmpChar_eq_iff
#print axioms Alien.Tv.Reshape.cmpString_eq_iff
#print axioms Alien.Tv.Reshape.cmpString_gt_iff_lt
#print axioms Alien.Tv.Reshape.cmpString_trans
#print axioms Alien.Tv.Reshape.PureOp.cmp_eq_iff
#print axioms Alien.Tv.Reshape.PureOp.cmp_gt_iff_lt
#print axioms Alien.Tv.Reshape.PureOp.cmp_trans
#print axioms Alien.Tv.Reshape.SymKey.cmp_eq_iff
#print axioms Alien.Tv.Reshape.SymKey.cmp_gt_iff_lt
#print axioms Alien.Tv.Reshape.SymKey.cmp_trans
#print axioms Alien.Tv.Reshape.SymKeyTree.all_imp
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_empty
#print axioms Alien.Tv.Reshape.SymKeyTree.bst_empty
#print axioms Alien.Tv.Reshape.SymKeyTree.all_balance
#print axioms Alien.Tv.Reshape.SymKeyTree.bst_balance
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_balance
#print axioms Alien.Tv.Reshape.SymKeyTree.all_ins
#print axioms Alien.Tv.Reshape.SymKeyTree.bst_ins
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_ins_same
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_ins_other
#print axioms Alien.Tv.Reshape.SymKeyTree.bst_insert
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_insert_same
#print axioms Alien.Tv.Reshape.SymKeyTree.lookup_insert_other
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_implies_almost
#print axioms Alien.Tv.Reshape.SymKeyTree.balance_black_of_rb
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_balance_left
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_balance_right
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_ins
#print axioms Alien.Tv.Reshape.SymKeyTree.rbInv_insert
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_size_bound
#print axioms Alien.Tv.Reshape.SymKeyTree.rb_height_bound
#print axioms Alien.Tv.Reshape.cmpUlt_neg1_vs_1_u64
#print axioms Alien.Tv.Reshape.cmpUlt_0_vs_neg1_u64
#print axioms Alien.Tv.Reshape.cmpUle_neg1_vs_1_u64
#print axioms Alien.Tv.Reshape.cmpUle_0_vs_neg1_u64
#print axioms Alien.Tv.Reshape.evalPureOp_total
#print axioms Alien.Tv.Reshape.blockPath_prepend_evalSteps
#print axioms Alien.Tv.Reshape.blockPath_append
#print axioms Alien.Tv.Reshape.mapMOpt_length
#print axioms Alien.Tv.Reshape.mapMOpt_congr
#print axioms Alien.Tv.Reshape.mapMOpt_mono
#print axioms Alien.Tv.Reshape.dagWf_empty
#print axioms Alien.Tv.Reshape.dagExtends_refl
#print axioms Alien.Tv.Reshape.dagExtends_trans
#print axioms Alien.Tv.Reshape.occExtends_refl
#print axioms Alien.Tv.Reshape.occExtends_trans
#print axioms Alien.Tv.Reshape.evalDagFuel_eq_of_gt
#print axioms Alien.Tv.Reshape.evalDag_seed
#print axioms Alien.Tv.Reshape.evalDag_occProj
#print axioms Alien.Tv.Reshape.evalDag_pureKey
#print axioms Alien.Tv.Reshape.evalDagFuel_dagExtends
#print axioms Alien.Tv.Reshape.evalDag_dagExtends
#print axioms Alien.Tv.Reshape.evalDagFuel_occExtends
#print axioms Alien.Tv.Reshape.evalDag_occExtends
#print axioms Alien.Tv.Reshape.dagIntern_sound
#print axioms Alien.Tv.Reshape.dagIntern_wf
#print axioms Alien.Tv.Reshape.evalValArgs_length
#print axioms Alien.Tv.Reshape.evalVarIds_length
#print axioms Alien.Tv.Reshape.evalVarIds_lt
#print axioms Alien.Tv.Reshape.evalVarIds_matches
#print axioms Alien.Tv.Reshape.envMatches_mono
#print axioms Alien.Tv.Reshape.envMatches_bindSimParams
#print axioms Alien.Tv.Reshape.bindSimParams_lt
#print axioms Alien.Tv.Reshape.effLogMatches_mono
#print axioms Alien.Tv.Reshape.effLogMatches_split
#print axioms Alien.Tv.Reshape.effLogMatches_append
#print axioms Alien.Tv.Reshape.stripEffPrefix_sound
#print axioms Alien.Tv.Reshape.bindFreshOccs_sound
#print axioms Alien.Tv.Reshape.symExecInsts_wf
#print axioms Alien.Tv.Reshape.symExecInsts_collect
#print axioms Alien.Tv.Reshape.symExecInsts_replay
#print axioms Alien.Tv.Reshape.symExecInsts_prefix_collect
#print axioms Alien.Tv.Reshape.symExecInsts_prefix_replay
#print axioms Alien.Tv.Reshape.invCmpOp_truthiness
#print axioms Alien.Tv.Reshape.eq0_truthiness
#print axioms Alien.Tv.Reshape.isPolarInverted_cases
#print axioms Alien.Tv.Reshape.isPolarInverted_sound
#print axioms Alien.Tv.Reshape.seedEnvs_sound
#print axioms Alien.Tv.Reshape.buildFactIdx_sound
#print axioms Alien.Tv.Reshape.buildFactIdx_lt
#print axioms Alien.Tv.Reshape.factIdxHolds_mono
#print axioms Alien.Tv.Reshape.factKnown_sound
#print axioms Alien.Tv.Reshape.checkRenBindings_sound
#print axioms Alien.Tv.Reshape.checkInvEntailed_sound
#print axioms Alien.Tv.Reshape.checkReshapeEdge_stay_sound
#print axioms Alien.Tv.Reshape.checkReshapeEdge_step_sound
#print axioms Alien.Tv.Reshape.checkTargetBlocks_mem
#print axioms Alien.Tv.Reshape.matchProgress_target_to_source
#print axioms Alien.Tv.Reshape.targetBlock_step_sim
#print axioms Alien.Tv.Reshape.evalSteps_target_to_source
#print axioms Alien.Tv.Reshape.blockPath_target_to_source
#print axioms Alien.Tv.Reshape.matchProgress_prefix_target_to_source
#print axioms Alien.Tv.Reshape.runPrefix_target_to_source
#print axioms Alien.Tv.Reshape.blockPath_target_progress_one
#print axioms Alien.Tv.Reshape.blockPath_split_exact
#print axioms Alien.Tv.Reshape.blockPath_truncate
#print axioms Alien.Tv.Reshape.blockPath_target_to_source_steps
#print axioms Alien.Tv.Reshape.evalSteps_pos
#print axioms Alien.Tv.Reshape.matchProgress_source_to_target_eval
#print axioms Alien.Tv.Reshape.evalSteps_source_to_target_aux
#print axioms Alien.Tv.Reshape.evalSteps_source_to_target
#print axioms Alien.Tv.Reshape.matchProgress_source_to_target_path
#print axioms Alien.Tv.Reshape.stepBlock_from_termPathNext
#print axioms Alien.Tv.Reshape.runPrefix_source_to_target_aux
#print axioms Alien.Tv.Reshape.stepBlock_next_exists
#print axioms Alien.Tv.Reshape.blockPath_end_exists
#print axioms Alien.Tv.Reshape.blockPath_source_progress_one
#print axioms Alien.Tv.Reshape.blockPath_source_to_target_steps
#print axioms Alien.Tv.Reshape.lookup_buildZipMap
#print axioms Alien.Tv.Reshape.checkRenInZip_mem
#print axioms Alien.Tv.Reshape.entry_pairAgrees
#print axioms Alien.Tv.Reshape.checkReshapeFn_sound
#print axioms Alien.Tv.Reshape.checkReshapeMod_sound
#print axioms Alien.Tv.Reshape.findFn_equiv
#print axioms Alien.Tv.Reshape.evalAirCallLoop_equiv_dir
#print axioms Alien.Tv.Reshape.airTailChain_equiv_dir
#print axioms Alien.Tv.Reshape.checkReshapeMod_sound_air64

end Alien.Tv.Reshape
