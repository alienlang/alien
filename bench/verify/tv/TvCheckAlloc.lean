/-
  TvCheckAlloc.lean -- Clean-room Lean 4.36.0 (Init-only) standalone relocation-aware
  Rideau-Leroy register allocation validator (`check_alloc`) and two-way soundness proof.

  Implements H2-A per `docs/ALIEN-TV-X86-VALIDATORS-DESIGN.md` (§3.1, §5.1, §5.3):
  - Exact live `TargetAbiGc` (`x64AbiGc`, `a64AbiGc`) with 3-tier register classification
    (`allocatableRegs`, `scratchRegs`, reserved `sp`/`fp`/`lr`/`tc`/`heapRegs`).
  - `AbiVariant := .normalTc | .rawMv` (`.noTc` rejected fail-closed) with return-arity caps.
  - Checker-computed global P1 provenance fixed point (`derivedSet`) & backward `.derived`
    liveness at collecting safepoints (allowing proved non-pointer fixnum `l.val.bits`).
  - Universal closed `.tcSlot` write boundary enforced on both `editDestOk` and `pairedDestOk`.
  - Static-shape balanced binary `SlotTree` over `[0, M_slots)` with `O(log(2 + M_slots))`
    point ops, `O(1)` scalar `curGcCount`/`curExtraArgc`, linear `O(M_slots)` bulk walks,
    and deterministically derived complete entry `SlotTree` (`deriveEntrySlotTree`).
  - Dual-indexed pruning `EqSet`, direct in-place demanded-equation edge check, `physRank`
    stuttering check, `flagEq` tracking, bidirectional pure-leaf `nhrMode`, `killLoc` on
    `scratchRegs` at paired ops/calls/terminators/boundaries.
  - Full moving-GC semantics (`physGcStep` across all 4 user-writable root regions, `.ub` on
    scanning `.unknown`/`.rawVal`, arbitrary injective relocation bijection `ρ`), operational
    evaluators for `VRegMirMod` and `PhysMirMod`, `EqSat`, `AllocEquivTwoWay`, and proved
    `checkAllocMod_sound`.

  Architectural attribution: Inspired by `anthropics/rattle`
  (https://github.com/anthropics/rattle, Anthropic PBC, Apache-2.0) and Rideau & Leroy,
  "Validating Register Allocation and Spilling" (CC 2010). Authored 100% clean-room for
  Alien with zero verbatim external code. Zero sorry, standard Lean axioms only, Init-only.
-/

namespace Alien.Tv.Alloc

/-! ### 1. Core Identifiers & Bijective Radix-2 Pruning `NatMap` -/

abbrev VarId   := Nat
abbrev BlockId := Nat
abbrev RegId   := Nat
abbrev FnName  := String
abbrev Imm64   := Int

/-- Bijective radix-2 binary trie over `Nat` (`0 => entry`, `2*q + 1 => left q`,
    `2*q + 2 => right q`) with empty-node pruning. Every tree path corresponds bijectively
    to a unique `Nat`, requiring zero tree-key well-formedness invariants.
    All queries and erases recurse structurally on `NatMap` (`O(log(2 + k))`); `mapInsert`
    recurses structurally on fuel `k + 1` and terminates immediately once `k == 0` in
    `O(log(2 + k))` steps under Lean 4's GMP `Nat` kernel. -/
inductive NatMap (α : Type) where
  | empty
  | node (entry : Option α) (l r : NatMap α)
  deriving DecidableEq, Repr

abbrev NatSet := NatMap Unit

@[inline] def mapEmpty {α : Type} : NatMap α := .empty

@[inline] def mapMkNode {α : Type} (mv : Option α) (l r : NatMap α) : NatMap α :=
  match mv, l, r with
  | none, .empty, .empty => .empty
  | _, _, _ => .node mv l r

@[inline] def mapIsEmpty {α : Type} : NatMap α → Bool
  | .empty => true
  | .node _ _ _ => false

/-- Structurally recursive lookup (`O(log(2 + k))`). -/
def mapFind? {α : Type} : NatMap α → Nat → Option α
  | .empty, _ => none
  | .node mv l r, k =>
    match k with
    | 0 => mv
    | m + 1 =>
      if m % 2 == 0 then mapFind? l (m / 2)
      else mapFind? r (m / 2)

/-- Structurally recursive insertion stopping immediately once `k == 0`. -/
def mapInsertAux {α : Type} : Nat → NatMap α → Nat → α → NatMap α
  | 0, m, _, _ => m
  | fuel + 1, .empty, k, v =>
    match k with
    | 0 => .node (some v) .empty .empty
    | m + 1 =>
      if m % 2 == 0 then .node none (mapInsertAux fuel .empty (m / 2) v) .empty
      else .node none .empty (mapInsertAux fuel .empty (m / 2) v)
  | fuel + 1, .node mv l r, k, v =>
    match k with
    | 0 => .node (some v) l r
    | m + 1 =>
      if m % 2 == 0 then .node mv (mapInsertAux fuel l (m / 2) v) r
      else .node mv l (mapInsertAux fuel r (m / 2) v)

@[inline] def mapInsert {α : Type} (m : NatMap α) (k : Nat) (v : α) : NatMap α :=
  mapInsertAux (k + 1) m k v

/-- Structurally recursive deletion with empty-node pruning (`O(log(2 + k))`). -/
def mapErase {α : Type} : NatMap α → Nat → NatMap α
  | .empty, _ => .empty
  | .node mv l r, k =>
    match k with
    | 0 => mapMkNode none l r
    | m + 1 =>
      if m % 2 == 0 then mapMkNode mv (mapErase l (m / 2)) r
      else mapMkNode mv l (mapErase r (m / 2))

/-- Structurally recursive single-pass deletion returning `(oldVal, erasedMap)` with zero
    double-use of `m` in call-by-name kernel reduction. -/
def mapTake {α : Type} : NatMap α → Nat → Option α × NatMap α
  | .empty, _ => (none, .empty)
  | .node mv l r, 0 => (mv, mapMkNode none l r)
  | .node mv l r, m + 1 =>
    if m % 2 == 0 then
      match mapTake l (m / 2) with
      | (old, l') => (old, mapMkNode mv l' r)
    else
      match mapTake r (m / 2) with
      | (old, r') => (old, mapMkNode mv l r')

/-- Structurally recursive single-pass update `f (mapFind? m k)` with empty-node pruning and
    strictly single use of `m` in call-by-name kernel reduction. -/
def mapAlterAux {α : Type} : Nat → NatMap α → Nat → (Option α → Option α) → NatMap α
  | 0, m, _, _ => m
  | fuel + 1, .empty, k, f =>
    match k with
    | 0 => mapMkNode (f none) .empty .empty
    | m + 1 =>
      if m % 2 == 0 then mapMkNode none (mapAlterAux fuel .empty (m / 2) f) .empty
      else mapMkNode none .empty (mapAlterAux fuel .empty (m / 2) f)
  | fuel + 1, .node mv l r, k, f =>
    match k with
    | 0 => mapMkNode (f mv) l r
    | m + 1 =>
      if m % 2 == 0 then mapMkNode mv (mapAlterAux fuel l (m / 2) f) r
      else mapMkNode mv l (mapAlterAux fuel r (m / 2) f)

@[inline] def mapAlter {α : Type} (m : NatMap α) (k : Nat) (f : Option α → Option α) : NatMap α :=
  mapAlterAux (k + 1) m k f

@[inline] def mapSingleton {α : Type} (k : Nat) (v : α) : NatMap α :=
  mapInsert .empty k v

def mapOfList {α : Type} (xs : List (Nat × α)) : NatMap α :=
  xs.foldl (fun m kv => mapInsert m kv.1 kv.2) .empty

def setOfList (xs : List Nat) : NatSet :=
  xs.foldl (fun s k => mapInsert s k ()) .empty

@[inline] def setContains (s : NatSet) (k : Nat) : Bool :=
  (mapFind? s k).isSome

@[inline] def setAdd (s : NatSet) (k : Nat) : NatSet :=
  mapInsert s k ()

@[inline] def setRemove (s : NatSet) (k : Nat) : NatSet :=
  mapErase s k

/-- Collect all `(key, val)` pairs from a `NatMap` (structurally recursive). -/
def mapToListAux {α : Type} (bitMul base : Nat) : NatMap α → List (Nat × α) → List (Nat × α)
  | .empty, acc => acc
  | .node mv l r, acc =>
    let acc1 := match mv with
      | some v => (base, v) :: acc
      | none   => acc
    let acc2 := mapToListAux (bitMul * 2) (base + bitMul) l acc1
    mapToListAux (bitMul * 2) (base + bitMul * 2) r acc2

def mapToList {α : Type} (m : NatMap α) : List (Nat × α) :=
  mapToListAux 1 0 m []

def mapKeys {α : Type} (m : NatMap α) : List Nat :=
  (mapToList m).map Prod.fst

/-- Structurally recursive universal predicate check over all `(key, val)` pairs. -/
def mapAllAux {α : Type} (p : Nat → α → Bool) (bitMul base : Nat) : NatMap α → Bool
  | .empty => true
  | .node mv l r =>
    let ok0 := match mv with
      | some v => p base v
      | none   => true
    ok0 && mapAllAux p (bitMul * 2) (base + bitMul) l &&
      mapAllAux p (bitMul * 2) (base + bitMul * 2) r

def mapAll {α : Type} (p : Nat → α → Bool) (m : NatMap α) : Bool :=
  mapAllAux p 1 0 m

def mapUnion {α : Type} (m1 m2 : NatMap α) : NatMap α :=
  (mapToList m2).foldl (fun acc kv => mapInsert acc kv.1 kv.2) m1

def setDiff (s1 s2 : NatSet) : NatSet :=
  (mapKeys s2).foldl (fun acc k => setRemove acc k) s1

def setUnion (s1 s2 : NatSet) : NatSet :=
  mapUnion s1 s2

def setSubset (sub sup : NatSet) : Bool :=
  mapAll (fun k _ => setContains sup k) sub

/-! #### Core `NatMap` Soundness Lemmas -/

private theorem nat_lt_pow2 (k : Nat) : k < 2 ^ k := by
  induction k with
  | zero => decide
  | succ n ih =>
    have hpos : 1 ≤ 2 ^ n := Nat.one_le_two_pow
    rw [Nat.pow_succ]
    omega

theorem mapFind?_mkNode {α : Type} (mv : Option α) (l r : NatMap α) (k : Nat) :
    mapFind? (mapMkNode mv l r) k = mapFind? (.node mv l r) k := by
  unfold mapMkNode
  cases mv <;> cases l <;> cases r <;> cases k <;> simp [mapFind?]

private theorem mapFind?_mapInsertAux {α : Type} (fuel : Nat) (m : NatMap α) (k : Nat) (v : α) (k' : Nat)
    (hk : k < 2 ^ fuel) :
    mapFind? (mapInsertAux (fuel + 1) m k v) k' = if k' == k then some v else mapFind? m k' := by
  induction fuel generalizing m k k' with
  | zero =>
    have hk0 : k = 0 := by simp at hk; omega
    subst hk0
    cases m with
    | empty =>
      cases k' with
      | zero => simp [mapInsertAux, mapFind?]
      | succ m' =>
        simp only [mapInsertAux, mapFind?]
        split <;> rfl
    | node mv l r =>
      cases k' with
      | zero => simp [mapInsertAux, mapFind?]
      | succ m' => simp [mapInsertAux, mapFind?]
  | succ f ih =>
    have hpow : 2 ^ (f + 1) = 2 * 2 ^ f := by rw [Nat.pow_succ, Nat.mul_comm]
    cases m with
    | empty =>
      cases k with
      | zero =>
        cases k' with
        | zero => simp [mapInsertAux, mapFind?]
        | succ m' =>
          simp only [mapInsertAux, mapFind?]
          split <;> rfl
      | succ km =>
        have hdiv : km / 2 < 2 ^ f := by omega
        by_cases hkeven : km % 2 = 0
        · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
          have hstep : mapInsertAux (f + 1 + 1) .empty (km + 1) v =
              .node none (mapInsertAux (f + 1) .empty (km / 2) v) .empty := by
            simp [mapInsertAux, hkev]
          rw [hstep]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              simp only [h'evt, ↓reduceIte]
              rw [ih .empty (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]; rfl
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evf, beq_false_of_ne hne]
        · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
          have hstep : mapInsertAux (f + 1 + 1) .empty (km + 1) v =
              .node none .empty (mapInsertAux (f + 1) .empty (km / 2) v) := by
            simp [mapInsertAux, hkev]
          rw [hstep]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evt, beq_false_of_ne hne]
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              simp only [h'evf, Bool.false_eq_true, ↓reduceIte]
              rw [ih .empty (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]; rfl
    | node mv l r =>
      cases k with
      | zero =>
        cases k' with
        | zero => simp [mapInsertAux, mapFind?]
        | succ m' => simp [mapInsertAux, mapFind?]
      | succ km =>
        have hdiv : km / 2 < 2 ^ f := by omega
        by_cases hkeven : km % 2 = 0
        · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
          have hstep : mapInsertAux (f + 1 + 1) (.node mv l r) (km + 1) v =
              .node mv (mapInsertAux (f + 1) l (km / 2) v) r := by
            simp [mapInsertAux, hkev]
          rw [hstep]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              simp only [h'evt, ↓reduceIte]
              rw [ih l (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evf, beq_false_of_ne hne]
        · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
          have hstep : mapInsertAux (f + 1 + 1) (.node mv l r) (km + 1) v =
              .node mv l (mapInsertAux (f + 1) r (km / 2) v) := by
            simp [mapInsertAux, hkev]
          rw [hstep]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evt, beq_false_of_ne hne]
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              simp only [h'evf, Bool.false_eq_true, ↓reduceIte]
              rw [ih r (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]

theorem mapFind?_mapInsert {α : Type} (m : NatMap α) (k : Nat) (v : α) (k' : Nat) :
    mapFind? (mapInsert m k v) k' = if k' == k then some v else mapFind? m k' :=
  mapFind?_mapInsertAux k m k v k' (nat_lt_pow2 k)

theorem mapFind?_mapErase {α : Type} (m : NatMap α) (k k' : Nat) :
    mapFind? (mapErase m k) k' = if k' == k then none else mapFind? m k' := by
  induction m generalizing k k' with
  | empty =>
    simp [mapErase, mapFind?]
  | node mv l r ihl ihr =>
    cases k with
    | zero =>
      simp only [mapErase]
      rw [mapFind?_mkNode]
      cases k' with
      | zero => simp [mapFind?]
      | succ m' => simp [mapFind?]
    | succ km =>
      by_cases hkeven : km % 2 = 0
      · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
        simp only [mapErase, hkev, ↓reduceIte]
        rw [mapFind?_mkNode]
        cases k' with
        | zero => simp [mapFind?]
        | succ km' =>
          simp only [mapFind?]
          by_cases h'ev : km' % 2 = 0
          · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
            simp only [h'evt, ↓reduceIte]
            rw [ihl (km / 2) (km' / 2)]
            have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
              by_cases heq : km' = km
              · subst heq; simp
              · have hne1 : km' / 2 ≠ km / 2 := by omega
                simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
            rw [hiff]
          · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
            have hne : km' + 1 ≠ km + 1 := by omega
            simp [h'evf, beq_false_of_ne hne]
      · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
        simp only [mapErase, hkev, Bool.false_eq_true, ↓reduceIte]
        rw [mapFind?_mkNode]
        cases k' with
        | zero => simp [mapFind?]
        | succ km' =>
          simp only [mapFind?]
          by_cases h'ev : km' % 2 = 0
          · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
            have hne : km' + 1 ≠ km + 1 := by omega
            simp [h'evt, beq_false_of_ne hne]
          · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
            simp only [h'evf, Bool.false_eq_true, ↓reduceIte]
            rw [ihr (km / 2) (km' / 2)]
            have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
              by_cases heq : km' = km
              · subst heq; simp
              · have hne1 : km' / 2 ≠ km / 2 := by omega
                simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
            rw [hiff]

theorem mapTake_eq {α : Type} (m : NatMap α) (k : Nat) :
    mapTake m k = (mapFind? m k, mapErase m k) := by
  induction m generalizing k with
  | empty => rfl
  | node mv l r ihl ihr =>
    cases k with
    | zero => rfl
    | succ km =>
      simp only [mapTake, mapFind?, mapErase]
      split
      · rw [ihl (km / 2)]
      · rw [ihr (km / 2)]

private theorem mapFind?_mapAlterAux {α : Type} (fuel : Nat) (m : NatMap α) (k : Nat)
    (f : Option α → Option α) (k' : Nat) (hk : k < 2 ^ fuel) :
    mapFind? (mapAlterAux (fuel + 1) m k f) k' = if k' == k then f (mapFind? m k) else mapFind? m k' := by
  induction fuel generalizing m k k' with
  | zero =>
    have hk0 : k = 0 := by simp at hk; omega
    subst hk0
    cases m with
    | empty =>
      simp only [mapAlterAux]
      rw [mapFind?_mkNode]
      cases k' with
      | zero => simp [mapFind?]
      | succ km' => simp only [mapFind?]; split <;> rfl
    | node mv l r =>
      simp only [mapAlterAux]
      rw [mapFind?_mkNode]
      cases k' with
      | zero => simp [mapFind?]
      | succ km' => simp [mapFind?]
  | succ fl ih =>
    have hpow : 2 ^ (fl + 1) = 2 * 2 ^ fl := by rw [Nat.pow_succ, Nat.mul_comm]
    cases m with
    | empty =>
      cases k with
      | zero =>
        simp only [mapAlterAux]
        rw [mapFind?_mkNode]
        cases k' with
        | zero => simp [mapFind?]
        | succ km' => simp only [mapFind?]; split <;> rfl
      | succ km =>
        have hdiv : km / 2 < 2 ^ fl := by omega
        by_cases hkeven : km % 2 = 0
        · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
          have hstep : mapAlterAux (fl + 1 + 1) .empty (km + 1) f =
              mapMkNode none (mapAlterAux (fl + 1) .empty (km / 2) f) .empty := by
            simp [mapAlterAux, hkev]
          rw [hstep, mapFind?_mkNode]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              simp only [h'evt, ↓reduceIte]
              rw [ih .empty (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]; rfl
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evf, beq_false_of_ne hne]
        · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
          have hstep : mapAlterAux (fl + 1 + 1) .empty (km + 1) f =
              mapMkNode none .empty (mapAlterAux (fl + 1) .empty (km / 2) f) := by
            simp [mapAlterAux, hkev]
          rw [hstep, mapFind?_mkNode]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evt, beq_false_of_ne hne]
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              simp only [h'evf, Bool.false_eq_true, ↓reduceIte]
              rw [ih .empty (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff]; rfl
    | node mv l r =>
      cases k with
      | zero =>
        simp only [mapAlterAux]
        rw [mapFind?_mkNode]
        cases k' with
        | zero => simp [mapFind?]
        | succ km' => simp [mapFind?]
      | succ km =>
        have hdiv : km / 2 < 2 ^ fl := by omega
        by_cases hkeven : km % 2 = 0
        · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
          have hstep : mapAlterAux (fl + 1 + 1) (.node mv l r) (km + 1) f =
              mapMkNode mv (mapAlterAux (fl + 1) l (km / 2) f) r := by
            simp [mapAlterAux, hkev]
          rw [hstep, mapFind?_mkNode]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              simp only [h'evt, ↓reduceIte]
              rw [ih l (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff, hkev]; rfl
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evf, beq_false_of_ne hne]
        · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
          have hstep : mapAlterAux (fl + 1 + 1) (.node mv l r) (km + 1) f =
              mapMkNode mv l (mapAlterAux (fl + 1) r (km / 2) f) := by
            simp [mapAlterAux, hkev]
          rw [hstep, mapFind?_mkNode]
          cases k' with
          | zero => simp [mapFind?]
          | succ km' =>
            simp only [mapFind?]
            by_cases h'ev : km' % 2 = 0
            · have h'evt : (km' % 2 == 0) = true := beq_iff_eq.mpr h'ev
              have hne : km' + 1 ≠ km + 1 := by omega
              simp [h'evt, beq_false_of_ne hne]
            · have h'evf : (km' % 2 == 0) = false := beq_false_of_ne h'ev
              simp only [h'evf, Bool.false_eq_true, ↓reduceIte]
              rw [ih r (km / 2) (km' / 2) hdiv]
              have hiff : (km' / 2 == km / 2) = (km' + 1 == km + 1) := by
                by_cases heq : km' = km
                · subst heq; simp
                · have hne1 : km' / 2 ≠ km / 2 := by omega
                  simp [beq_false_of_ne (by omega : km' + 1 ≠ km + 1), beq_false_of_ne hne1]
              rw [hiff, hkev]; rfl

theorem mapFind?_mapAlter {α : Type} (m : NatMap α) (k : Nat) (f : Option α → Option α) (k' : Nat) :
    mapFind? (mapAlter m k f) k' = if k' == k then f (mapFind? m k) else mapFind? m k' :=
  mapFind?_mapAlterAux k m k f k' (nat_lt_pow2 k)

private theorem mapAllAux_sound {α : Type} (p : Nat → α → Bool) (m : NatMap α)
    (bitMul base k : Nat) (v : α)
    (hAll : mapAllAux p bitMul base m = true)
    (hFind : mapFind? m k = some v) :
    p (base + bitMul * k) v = true := by
  induction m generalizing bitMul base k with
  | empty => simp [mapFind?] at hFind
  | node mv l r ihl ihr =>
    simp only [mapAllAux, Bool.and_eq_true] at hAll
    obtain ⟨⟨h0, hl⟩, hr⟩ := hAll
    cases k with
    | zero =>
      simp only [mapFind?] at hFind
      rw [hFind] at h0
      simpa using h0
    | succ km =>
      simp only [mapFind?] at hFind
      by_cases hkeven : km % 2 = 0
      · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
        simp only [hkev, ↓reduceIte] at hFind
        have hrec := ihl (bitMul * 2) (base + bitMul) (km / 2) hl hFind
        have harith : base + bitMul + bitMul * 2 * (km / 2) = base + bitMul * (km + 1) := by
          have hk : 1 + 2 * (km / 2) = km + 1 := by omega
          calc base + bitMul + bitMul * 2 * (km / 2)
              = base + (bitMul * 1 + bitMul * (2 * (km / 2))) := by
                rw [Nat.mul_one, Nat.mul_assoc, Nat.add_assoc]
            _ = base + bitMul * (1 + 2 * (km / 2)) := by rw [← Nat.mul_add]
            _ = base + bitMul * (km + 1) := by rw [hk]
        rwa [harith] at hrec
      · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
        simp only [hkev, Bool.false_eq_true, ↓reduceIte] at hFind
        have hrec := ihr (bitMul * 2) (base + bitMul * 2) (km / 2) hr hFind
        have harith : base + bitMul * 2 + bitMul * 2 * (km / 2) = base + bitMul * (km + 1) := by
          have hk : 2 + 2 * (km / 2) = km + 1 := by omega
          calc base + bitMul * 2 + bitMul * 2 * (km / 2)
              = base + (bitMul * 2 + bitMul * (2 * (km / 2))) := by
                rw [Nat.mul_assoc, Nat.add_assoc]
            _ = base + bitMul * (2 + 2 * (km / 2)) := by rw [← Nat.mul_add]
            _ = base + bitMul * (km + 1) := by rw [hk]
        rwa [harith] at hrec

theorem mapAll_sound {α : Type} (p : Nat → α → Bool) (m : NatMap α) (k : Nat) (v : α)
    (hAll : mapAll p m = true) (hFind : mapFind? m k = some v) :
    p k v = true := by
  have h := mapAllAux_sound p m 1 0 k v hAll hFind
  simpa using h

private theorem mapToListAux_acc_mem {α : Type} (m : NatMap α) (bitMul base : Nat)
    (xs : List (Nat × α)) (x : Nat × α) (hx : x ∈ xs) :
    x ∈ mapToListAux bitMul base m xs := by
  induction m generalizing bitMul base xs with
  | empty => exact hx
  | node mv l r ihl ihr =>
    simp only [mapToListAux]
    apply ihr
    apply ihl
    cases mv with
    | none => exact hx
    | some v => exact List.mem_cons_of_mem _ hx

private theorem mapToListAux_mem_of_find {α : Type} (m : NatMap α) (bitMul base k : Nat) (v : α)
    (acc : List (Nat × α)) (hFind : mapFind? m k = some v) :
    (base + bitMul * k, v) ∈ mapToListAux bitMul base m acc := by
  induction m generalizing bitMul base k acc with
  | empty => simp [mapFind?] at hFind
  | node mv l r ihl ihr =>
    cases k with
    | zero =>
      simp only [mapFind?] at hFind
      simp only [mapToListAux, hFind, Nat.mul_zero, Nat.add_zero]
      apply mapToListAux_acc_mem
      apply mapToListAux_acc_mem
      exact List.mem_cons_self
    | succ km =>
      simp only [mapFind?] at hFind
      by_cases hkeven : km % 2 = 0
      · have hkev : (km % 2 == 0) = true := beq_iff_eq.mpr hkeven
        simp only [hkev, ↓reduceIte] at hFind
        simp only [mapToListAux]
        apply mapToListAux_acc_mem
        have hrec := ihl (bitMul * 2) (base + bitMul) (km / 2)
          (match mv with | some v0 => (base, v0) :: acc | none => acc) hFind
        have harith : base + bitMul + bitMul * 2 * (km / 2) = base + bitMul * (km + 1) := by
          have hk : 1 + 2 * (km / 2) = km + 1 := by omega
          calc base + bitMul + bitMul * 2 * (km / 2)
              = base + (bitMul * 1 + bitMul * (2 * (km / 2))) := by
                rw [Nat.mul_one, Nat.mul_assoc, Nat.add_assoc]
            _ = base + bitMul * (1 + 2 * (km / 2)) := by rw [← Nat.mul_add]
            _ = base + bitMul * (km + 1) := by rw [hk]
        rwa [harith] at hrec
      · have hkev : (km % 2 == 0) = false := beq_false_of_ne hkeven
        simp only [hkev, Bool.false_eq_true, ↓reduceIte] at hFind
        simp only [mapToListAux]
        have hrec := ihr (bitMul * 2) (base + bitMul * 2) (km / 2)
          (mapToListAux (bitMul * 2) (base + bitMul) l
            (match mv with | some v0 => (base, v0) :: acc | none => acc)) hFind
        have harith : base + bitMul * 2 + bitMul * 2 * (km / 2) = base + bitMul * (km + 1) := by
          have hk : 2 + 2 * (km / 2) = km + 1 := by omega
          calc base + bitMul * 2 + bitMul * 2 * (km / 2)
              = base + (bitMul * 2 + bitMul * (2 * (km / 2))) := by
                rw [Nat.mul_assoc, Nat.add_assoc]
            _ = base + bitMul * (2 + 2 * (km / 2)) := by rw [← Nat.mul_add]
            _ = base + bitMul * (km + 1) := by rw [hk]
        rwa [harith] at hrec

private theorem mapToListAux_find_of_mem {α : Type} (m : NatMap α) (bitMul base : Nat)
    (acc : List (Nat × α)) (p : Nat × α)
    (hMem : p ∈ mapToListAux bitMul base m acc) :
    p ∈ acc ∨ (∃ k, p.1 = base + bitMul * k ∧ mapFind? m k = some p.2) := by
  induction m generalizing bitMul base acc with
  | empty => left; exact hMem
  | node mv l r ihl ihr =>
    simp only [mapToListAux] at hMem
    rcases ihr (bitMul * 2) (base + bitMul * 2) _ hMem with hInL | ⟨kr, hp1, hfr⟩
    · rcases ihl (bitMul * 2) (base + bitMul) _ hInL with hIn0 | ⟨kl, hp1, hfl⟩
      · cases mv with
        | none => left; exact hIn0
        | some v0 =>
          rcases List.mem_cons.mp hIn0 with rfl | hInAcc
          · right; refine ⟨0, by simp, by simp [mapFind?]⟩
          · left; exact hInAcc
      · right
        refine ⟨2 * kl + 1, ?_, ?_⟩
        · rw [hp1]
          calc base + bitMul + bitMul * 2 * kl
              = base + (bitMul * 1 + bitMul * (2 * kl)) := by
                rw [Nat.mul_one, Nat.mul_assoc, Nat.add_assoc]
            _ = base + bitMul * (1 + 2 * kl) := by rw [← Nat.mul_add]
            _ = base + bitMul * (2 * kl + 1) := by rw [Nat.add_comm 1 (2 * kl)]
        · have hdiv : (2 * kl) / 2 = kl := by omega
          simp [mapFind?, hdiv, hfl]
    · right
      refine ⟨2 * kr + 2, ?_, ?_⟩
      · rw [hp1]
        calc base + bitMul * 2 + bitMul * 2 * kr
            = base + (bitMul * 2 + bitMul * (2 * kr)) := by
              rw [Nat.mul_assoc, Nat.add_assoc]
          _ = base + bitMul * (2 + 2 * kr) := by rw [← Nat.mul_add]
          _ = base + bitMul * (2 * kr + 2) := by rw [Nat.add_comm 2 (2 * kr)]
      · have hdiv : (2 * kr + 1) / 2 = kr := by omega
        simp [mapFind?, hdiv, hfr]

theorem mapToList_mem_iff {α : Type} (m : NatMap α) (k : Nat) (v : α) :
    (k, v) ∈ mapToList m ↔ mapFind? m k = some v := by
  unfold mapToList
  constructor
  · intro hMem
    rcases mapToListAux_find_of_mem m 1 0 [] (k, v) hMem with hNil | ⟨k', hk, hFind⟩
    · simp at hNil
    · have : k = k' := by simpa using hk
      subst this; exact hFind
  · intro hFind
    have h := mapToListAux_mem_of_find m 1 0 k v [] hFind
    simpa using h

theorem mapKeys_mem_iff {α : Type} (m : NatMap α) (k : Nat) :
    k ∈ mapKeys m ↔ (mapFind? m k).isSome = true := by
  unfold mapKeys
  constructor
  · intro hMem
    rw [List.mem_map] at hMem
    rcases hMem with ⟨⟨k', v⟩, hPair, rfl⟩
    rw [mapToList_mem_iff] at hPair
    simp [hPair]
  · intro hSome
    cases h : mapFind? m k with
    | none => simp [h] at hSome
    | some v =>
      rw [List.mem_map]
      exact ⟨(k, v), (mapToList_mem_iff m k v).mpr h, rfl⟩

/-! ### 2. Exact Live `TargetAbiGc`, `AbiVariant`, `RepKind`, `PhysLoc` & Universal `.tcSlot` Boundary -/

inductive TargetArch where
  | x86_64
  | aarch64
  deriving DecidableEq, Repr

/-- Function calling-convention ABI variant. `.noTc` is rejected fail-closed in H2-A v1. -/
inductive AbiVariant where
  | normalTc
  | rawMv
  | noTc
  deriving DecidableEq, Repr

/-- AIR representation kind: `.val` (tagged GC root), `.raw` (untraced scalar `i64`, incl.
    proved non-pointer fixnums), `.derived` (heap-derived `ptr` or unproved bits, P1). -/
inductive RepKind where
  | val
  | raw
  | derived
  deriving DecidableEq, Repr

/-- Exact live target ABI with 3-tier register classification (`allocatableRegs`,
    `scratchRegs`, and reserved `spReg`/`fpReg`/`lrReg`/`tcReg`/`heapRegs`). -/
structure TargetAbiGc where
  arch               : TargetArch
  spReg              : RegId
  fpReg              : RegId
  lrReg              : Option RegId
  tcReg              : Option RegId
  heapRegs           : List RegId
  allocatableRegs    : List RegId
  scratchRegs        : List RegId
  argRegs            : List RegId
  retRegs            : List RegId
  rootRegs           : List RegId
  nonRootCalleeSaved : List RegId
  deriving DecidableEq, Repr

/-- Exact live x86-64 ABI (`r11` scratch, `r12/r13` heap, `rbx/r14/r15` root callee-saved). -/
def x64AbiGc : TargetAbiGc := {
  arch               := .x86_64
  spReg              := 4
  fpReg              := 5
  lrReg              := none
  tcReg              := none
  heapRegs           := [12, 13]
  allocatableRegs    := [0, 1, 2, 3, 6, 7, 8, 9, 10, 14, 15]
  scratchRegs        := [11]
  argRegs            := [7, 6, 2, 1, 8, 9]
  retRegs            := [0, 2, 1, 8]
  rootRegs           := [3, 14, 15]
  nonRootCalleeSaved := []
}

/-- Exact live AArch64 ABI (`x16/x17` scratch, `x26/x27` heap, `x28` TC, `x29` FP, `x30` LR,
    `x19..x22` root callee-saved, `x23..x25` non-root callee-saved). -/
def a64AbiGc : TargetAbiGc := {
  arch               := .aarch64
  spReg              := 31
  fpReg              := 29
  lrReg              := some 30
  tcReg              := some 28
  heapRegs           := [26, 27]
  allocatableRegs    := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
                         19, 20, 21, 22, 23, 24, 25]
  scratchRegs        := [16, 17]
  argRegs            := [0, 1, 2, 3, 4, 5, 6, 7]
  retRegs            := [0, 1, 2, 3, 4, 5, 6, 7]
  rootRegs           := [19, 20, 21, 22]
  nonRootCalleeSaved := [23, 24, 25]
}

@[inline] def isValidTargetAbi (abi : TargetAbiGc) : Bool :=
  (abi == x64AbiGc) || (abi == a64AbiGc)

@[inline] def isAdmittedAbiVariant : AbiVariant → Bool
  | .normalTc => true
  | .rawMv    => true
  | .noTc     => false

/-- Checked static GPR return-arity cap (`<= 8` / `<= 12` for `.normalTc`; `<= 4` / `<= 8` for `.rawMv`). -/
@[inline] def maxRetArity (abi : TargetAbiGc) : AbiVariant → Nat
  | .normalTc => abi.retRegs.length + 4
  | .rawMv    => abi.retRegs.length
  | .noTc     => 0

/-- Caller-saved registers (allocatable minus callee-saved, plus scratch and AArch64 `lr`). -/
def callerSavedRegs (abi : TargetAbiGc) : List RegId :=
  let cs := abi.rootRegs ++ abi.nonRootCalleeSaved
  let allocCs := abi.allocatableRegs.filter (fun r => !cs.contains r)
  allocCs ++ abi.scratchRegs ++ abi.lrReg.toList

/-- All callee-saved registers tracked via `ghostCallee(r)` equations across function body. -/
def ghostRegs (abi : TargetAbiGc) : List RegId :=
  abi.rootRegs ++ abi.nonRootCalleeSaved ++ [abi.fpReg] ++ abi.lrReg.toList

/-- Physical storage locations. -/
inductive PhysLoc where
  | reg     (r : RegId)
  | gcSlot  (k : Nat)
  | rawSlot (k : Nat)
  | tcSlot  (off : Nat)
  | fpSave
  | lrSave
  deriving DecidableEq, Repr

/-- Injective encoding of `PhysLoc` into `Nat`. -/
@[inline] def PhysLoc.toKey : PhysLoc → Nat
  | .fpSave     => 0
  | .lrSave     => 1
  | .reg r      => 2 + r * 4
  | .gcSlot k   => 3 + k * 4
  | .rawSlot k  => 4 + k * 4
  | .tcSlot off => 5 + off * 4

def PhysLoc.ofKey : Nat → PhysLoc
  | 0 => .fpSave
  | 1 => .lrSave
  | k + 2 =>
    match k % 4 with
    | 0 => .reg (k / 4)
    | 1 => .gcSlot (k / 4)
    | 2 => .rawSlot (k / 4)
    | _ => .tcSlot (k / 4)

theorem PhysLoc.ofKey_toKey (a : PhysLoc) : PhysLoc.ofKey a.toKey = a := by
  cases a with
  | fpSave => rfl
  | lrSave => rfl
  | reg r =>
    change Nat at r
    have h1 : 2 + r * 4 = r * 4 + 2 := by omega
    rw [PhysLoc.toKey, h1, PhysLoc.ofKey]
    have hm : (r * 4) % 4 = 0 := by omega
    have hd : (r * 4) / 4 = r := by omega
    simp [hm, hd]
  | gcSlot k =>
    have h1 : 3 + k * 4 = (k * 4 + 1) + 2 := by omega
    rw [PhysLoc.toKey, h1, PhysLoc.ofKey]
    have hm : (k * 4 + 1) % 4 = 1 := by omega
    have hd : (k * 4 + 1) / 4 = k := by omega
    simp [hm, hd]
  | rawSlot k =>
    have h1 : 4 + k * 4 = (k * 4 + 2) + 2 := by omega
    rw [PhysLoc.toKey, h1, PhysLoc.ofKey]
    have hm : (k * 4 + 2) % 4 = 2 := by omega
    have hd : (k * 4 + 2) / 4 = k := by omega
    simp [hm, hd]
  | tcSlot off =>
    have h1 : 5 + off * 4 = (off * 4 + 3) + 2 := by omega
    rw [PhysLoc.toKey, h1, PhysLoc.ofKey]
    have hm : (off * 4 + 3) % 4 = 3 := by omega
    have hd : (off * 4 + 3) / 4 = off := by omega
    simp [hm, hd]

theorem PhysLoc.toKey_injective (a b : PhysLoc) (h : a.toKey = b.toKey) : a = b := by
  have := congrArg PhysLoc.ofKey h
  simpa [PhysLoc.ofKey_toKey] using this

/-- Universal closed `.tcSlot` write boundary (`{232,240,248,256} ∪ {512 + 8*i | i < 1024}`). -/
@[inline] def isAllowedTcWriteOff (off : Nat) : Bool :=
  (off == 232 || off == 240 || off == 248 || off == 256) ||
  (off ≥ 512 && off < 512 + 8 * 1024 && (off - 512) % 8 == 0)

/-- Bidirectional leaf-only x86-64 `nhrMode` configuration (`0x5A5A5A00 | (q12 << 4) | q13`). -/
structure NhrConfig where
  enabled : Bool := false
  q12     : Nat  := 0
  q13     : Nat  := 0
  deriving DecidableEq, Repr

@[inline] def nhrSentinel (q12 q13 : Nat) : Nat :=
  0x5A5A5A00 + q12 * 16 + q13

@[inline] def isValidNhrSlot (q : Nat) : Bool :=
  q == 0 || (2 ≤ q && q ≤ 6)

@[inline] def isValidNhrConfig (abi : TargetAbiGc) (nhr : NhrConfig) : Bool :=
  if !nhr.enabled then
    nhr.q12 == 0 && nhr.q13 == 0
  else
    abi.arch == .x86_64 &&
    isValidNhrSlot nhr.q12 && isValidNhrSlot nhr.q13 &&
    (nhr.q12 > 0 || nhr.q13 > 0) &&
    (nhr.q12 == 0 || nhr.q13 == 0 || nhr.q12 != nhr.q13)

def nhrBorrowedRegs (abi : TargetAbiGc) (nhr : NhrConfig) : List RegId :=
  if abi.arch == .x86_64 && nhr.enabled then
    (if nhr.q12 > 0 then [12] else []) ++ (if nhr.q13 > 0 then [13] else [])
  else []

/-- Frame slot layout limits for one physical function. -/
structure FrameLayout where
  maxGcSlots   : Nat
  maxRawSlots  : Nat
  maxExtraArgc : Nat
  deriving DecidableEq, Repr

@[inline] def isValidFrameLayout (ly : FrameLayout) : Bool :=
  ly.maxGcSlots < 65536 && ly.maxExtraArgc ≤ 1024

/-- Checked `.tcSlot` write admissibility respecting both the universal closed TC boundary and `maxExtraArgc`. -/
@[inline] def tcSlotWriteInBounds (ly : FrameLayout) (off : Nat) : Bool :=
  isAllowedTcWriteOff off &&
  (if off ≥ 512 then (off - 512) / 8 < ly.maxExtraArgc else true)

@[inline] def hpRegOf (abi : TargetAbiGc) : RegId :=
  match abi.heapRegs with
  | r :: _ => r
  | []     => 12

@[inline] def hlRegOf (abi : TargetAbiGc) : RegId :=
  match abi.heapRegs with
  | _ :: r :: _ => r
  | _           => 13

@[inline] def isNhrBorrowedLoc (abi : TargetAbiGc) (nhr : NhrConfig) : PhysLoc → Bool
  | .reg r => (nhrBorrowedRegs abi nhr).contains r
  | _      => false

@[inline] def nhrWriteAllowed (abi : TargetAbiGc) (nhr : NhrConfig)
    (nhrInitDone nhrRestored : Bool) (dst : PhysLoc) : Bool :=
  !isNhrBorrowedLoc abi nhr dst || (nhrInitDone && !nhrRestored)

@[inline] def isProtectedTcLoc (ly : FrameLayout) : PhysLoc → Bool
  | .tcSlot off => !tcSlotWriteInBounds ly off
  | _           => false

@[inline] def isFrameSlotLoc : PhysLoc → Bool
  | .gcSlot _  => true
  | .rawSlot _ => true
  | _          => false

/-- Frame-lifetime discipline: accessing any `.gcSlot` or `.rawSlot` requires an active
    allocated frame (`framed = true`). -/
@[inline] def frameLocOk (framed : Bool) (l : PhysLoc) : Bool :=
  !isFrameSlotLoc l || framed

/-- Paired instruction destination admissibility (STRICTLY excludes `abi.scratchRegs`,
    enforces universal closed `.tcSlot` write boundary). -/
@[inline] def pairedDestOk (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig) : PhysLoc → Bool
  | .reg r      => abi.allocatableRegs.contains r || (nhrBorrowedRegs abi nhr).contains r
  | .gcSlot k   => k < ly.maxGcSlots
  | .rawSlot k  => k < ly.maxRawSlots
  | .tcSlot off => tcSlotWriteInBounds ly off
  | .fpSave     => false
  | .lrSave     => false

/-- Unpaired allocation-edit destination admissibility (extends `pairedDestOk` strictly by
    `abi.scratchRegs`, still enforcing universal closed `.tcSlot` write boundary). -/
@[inline] def editDestOk (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig) : PhysLoc → Bool
  | .reg r => pairedDestOk abi ly nhr (.reg r) || abi.scratchRegs.contains r
  | l      => pairedDestOk abi ly nhr l

/-- State-aware unpaired edit destination admissibility enforcing active frame lifetime
    (`frameLocOk framed dst`) and `nhrInitDone && !nhrRestored` on borrowed NHR regs (`r12`/`r13`). -/
@[inline] def editDestOkAt (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig)
    (framed nhrInitDone nhrRestored : Bool) (dst : PhysLoc) : Bool :=
  editDestOk abi ly nhr dst && frameLocOk framed dst &&
  nhrWriteAllowed abi nhr nhrInitDone nhrRestored dst

/-- State-aware paired instruction destination admissibility enforcing active frame lifetime
    (`frameLocOk framed dst`) and `nhrInitDone && !nhrRestored` on borrowed NHR regs (`r12`/`r13`). -/
@[inline] def pairedDestOkAt (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig)
    (framed nhrInitDone nhrRestored : Bool) (dst : PhysLoc) : Bool :=
  pairedDestOk abi ly nhr dst && frameLocOk framed dst &&
  nhrWriteAllowed abi nhr nhrInitDone nhrRestored dst

@[inline] def isScratchLoc (abi : TargetAbiGc) : PhysLoc → Bool
  | .reg r => abi.scratchRegs.contains r
  | _      => false

theorem pairedDestOk_implies_editDestOk (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig)
    (l : PhysLoc) (h : pairedDestOk abi ly nhr l = true) :
    editDestOk abi ly nhr l = true := by
  cases l <;> simp [editDestOk, h]

theorem pairedDestOkAt_implies_editDestOkAt (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig)
    (framed nhrInitDone nhrRestored : Bool) (l : PhysLoc)
    (h : pairedDestOkAt abi ly nhr framed nhrInitDone nhrRestored l = true) :
    editDestOkAt abi ly nhr framed nhrInitDone nhrRestored l = true := by
  unfold pairedDestOkAt at h
  unfold editDestOkAt
  simp only [Bool.and_eq_true] at h ⊢
  exact ⟨⟨pairedDestOk_implies_editDestOk abi ly nhr l h.1.1, h.1.2⟩, h.2⟩

/-! ### 3. Static-Shape Balanced Binary `SlotTree` over `[0, M_slots)` -/

inductive SlotKind where
  | unknown
  | valSafe
  | rawVal
  deriving DecidableEq, Repr

/-- Concretization partial order: `.unknown ⊑ .valSafe` and `.unknown ⊑ .rawVal`. -/
@[inline] def slotKindLe : SlotKind → SlotKind → Bool
  | .unknown, _       => true
  | .valSafe, .valSafe => true
  | .rawVal,  .rawVal  => true
  | _, _               => false

/-- Balanced binary tree of exact static size `M_slots` for kernel-reducible `O(log(2 + M_slots))`
    point ops and `O(M_slots)` single-pass lockstep bulk walks. -/
inductive SlotTree where
  | empty
  | leaf (k : SlotKind)
  | node (sz leftSz : Nat) (l r : SlotTree)
  deriving DecidableEq, Repr

@[inline] def slotSize : SlotTree → Nat
  | .empty          => 0
  | .leaf _         => 1
  | .node sz _ _ _  => sz

/-- Structural well-formedness asserting exact cached sizes. -/
def slotTreeWf : SlotTree → Prop
  | .empty => True
  | .leaf _ => True
  | .node sz lsz l r =>
    sz = slotSize l + slotSize r ∧ lsz = slotSize l ∧
    slotSize l > 0 ∧ slotSize r > 0 ∧ slotTreeWf l ∧ slotTreeWf r

/-- Build a canonical balanced `SlotTree` of exact size `n` using structural depth fuel. -/
def slotBuildAux : Nat → Nat → (Nat → SlotKind) → Nat → SlotTree
  | _, 0, _, _ => .empty
  | _, 1, f, base => .leaf (f base)
  | 0, _, f, base => .leaf (f base)
  | depth + 1, n, f, base =>
    let half := n / 2
    .node n half (slotBuildAux depth half f base) (slotBuildAux depth (n - half) f (base + half))

/-- Depth `20` balances any `n < 2^20` (well above max `M_slots < 67000`). -/
def slotBuild (n : Nat) (f : Nat → SlotKind) : SlotTree :=
  slotBuildAux 20 n f 0

/-- `O(log(2 + M_slots))` structural point read. -/
def slotGet : SlotTree → Nat → SlotKind
  | .empty, _          => .unknown
  | .leaf k, 0         => k
  | .leaf _, _ + 1     => .unknown
  | .node _ lsz l r, i => if i < lsz then slotGet l i else slotGet r (i - lsz)

/-- `O(log(2 + M_slots))` structural point update preserving tree shape. -/
def slotSet : SlotTree → Nat → SlotKind → SlotTree
  | .empty, _, _          => .empty
  | .leaf _, 0, v         => .leaf v
  | .leaf k, _ + 1, _     => .leaf k
  | .node sz lsz l r, i, v =>
    if i < lsz then .node sz lsz (slotSet l i v) r
    else .node sz lsz l (slotSet r (i - lsz) v)

/-- Pure boolean structural equality on `SlotTree` (avoids `DecidableEq` proof-term construction
    during Lean kernel `rfl` reduction). -/
def slotEq : SlotTree → SlotTree → Bool
  | .empty, .empty => true
  | .leaf a, .leaf b => a == b
  | .node s1 l1 a1 b1, .node s2 l2 a2 b2 =>
    s1 == s2 && l1 == l2 && slotEq a1 a2 && slotEq b1 b2
  | _, _ => false

theorem slotEq_sound (a b : SlotTree) (h : slotEq a b = true) : a = b := by
  induction a generalizing b with
  | empty => cases b <;> simp [slotEq] at h ⊢
  | leaf ka =>
    cases b <;> simp [slotEq] at h ⊢
    exact h
  | node s1 l1 a1 b1 iha ihb =>
    cases b with
    | node s2 l2 a2 b2 =>
      simp only [slotEq, Bool.and_eq_true, beq_iff_eq] at h
      obtain ⟨⟨⟨rfl, rfl⟩, ha⟩, hb⟩ := h
      rw [iha a2 ha, ihb b2 hb]
    | _ => simp [slotEq] at h

/-- Single-pass `O(M_slots)` structural lockstep concretization order check (`a ⊑ b`). -/
def slotLe : SlotTree → SlotTree → Bool
  | .empty, .empty => true
  | .leaf ka, .leaf kb => slotKindLe ka kb
  | .node sza lsza la ra, .node szb lszb lb rb =>
    sza == szb && lsza == lszb && slotLe la lb && slotLe ra rb
  | _, _ => false

/-- Single-pass `O(M_slots)` check that every leaf in `[lo, hi)` is `.valSafe`
    (skips disjoint subtrees in `O(1)`). -/
def slotAllValSafeRange : Nat → Nat → SlotTree → Bool
  | lo, hi, t =>
    if hi ≤ lo then true
    else match t with
      | .empty => true
      | .leaf k => if lo == 0 && hi > 0 then k == .valSafe else true
      | .node sz lsz l r =>
        if lo ≥ sz then true
        else
          let okL := if lo < lsz then slotAllValSafeRange lo (min hi lsz) l else true
          let okR := if hi > lsz then slotAllValSafeRange (lo - lsz) (hi - lsz) r else true
          okL && okR

/-- Single-pass check that every leaf in `[0, hi)` is `.valSafe`. -/
@[inline] def slotAllValSafeBelow (hi : Nat) (t : SlotTree) : Bool :=
  slotAllValSafeRange 0 hi t

/-- Single-pass `O(M_slots)` structural invalidation setting every leaf in `[lo, hi)` to `.unknown`
    (skips disjoint subtrees in `O(1)`). -/
def slotDropRange : Nat → Nat → SlotTree → SlotTree
  | lo, hi, t =>
    if hi ≤ lo then t
    else match t with
      | .empty => .empty
      | .leaf k => if lo == 0 && hi > 0 then .leaf .unknown else .leaf k
      | .node sz lsz l r =>
        if lo ≥ sz then .node sz lsz l r
        else
          let l' := if lo < lsz then slotDropRange lo (min hi lsz) l else l
          let r' := if hi > lsz then slotDropRange (lo - lsz) (hi - lsz) r else r
          .node sz lsz l' r'

/-! #### Proved `SlotTree` Lemmas -/

theorem slotSize_slotSet (t : SlotTree) (i : Nat) (v : SlotKind) :
    slotSize (slotSet t i v) = slotSize t := by
  induction t generalizing i with
  | empty => rfl
  | leaf k => cases i <;> rfl
  | node sz lsz l r ihl ihr =>
    simp only [slotSet]
    split <;> rfl

theorem slotTreeWf_slotSet (t : SlotTree) (i : Nat) (v : SlotKind) (hwf : slotTreeWf t) :
    slotTreeWf (slotSet t i v) := by
  induction t generalizing i with
  | empty => trivial
  | leaf k => cases i <;> trivial
  | node sz lsz l r ihl ihr =>
    obtain ⟨hsz, hlsz, hlpos, hrpos, hwl, hwr⟩ := hwf
    simp only [slotSet]
    split
    · refine ⟨?_, ?_, ?_, hrpos, ihl _ hwl, hwr⟩
      · rw [slotSize_slotSet]; exact hsz
      · rw [slotSize_slotSet]; exact hlsz
      · rw [slotSize_slotSet]; exact hlpos
    · refine ⟨?_, hlsz, hlpos, ?_, hwl, ihr _ hwr⟩
      · rw [slotSize_slotSet]; exact hsz
      · rw [slotSize_slotSet]; exact hrpos

theorem slotGet_slotSet_same (t : SlotTree) (i : Nat) (v : SlotKind)
    (hwf : slotTreeWf t) (hi : i < slotSize t) :
    slotGet (slotSet t i v) i = v := by
  induction t generalizing i with
  | empty => simp [slotSize] at hi
  | leaf k =>
    have hi0 : i = 0 := by simp [slotSize] at hi; omega
    subst hi0; rfl
  | node sz lsz l r ihl ihr =>
    obtain ⟨hsz, hlsz, _, _, hwl, hwr⟩ := hwf
    simp only [slotSet]
    by_cases hlt : i < lsz
    · simp only [hlt, ↓reduceIte, slotGet]
      exact ihl i hwl (by omega)
    · simp only [hlt, ↓reduceIte, slotGet]
      exact ihr (i - lsz) hwr (by simp [slotSize] at hi; omega)

theorem slotGet_slotSet_other (t : SlotTree) (i j : Nat) (v : SlotKind) (hne : j ≠ i) :
    slotGet (slotSet t i v) j = slotGet t j := by
  induction t generalizing i j with
  | empty => rfl
  | leaf k =>
    cases i with
    | zero =>
      cases j with
      | zero => exact absurd rfl hne
      | succ j' => rfl
    | succ i' => rfl
  | node sz lsz l r ihl ihr =>
    simp only [slotSet]
    by_cases hi : i < lsz
    · simp only [hi, ↓reduceIte, slotGet]
      by_cases hj : j < lsz
      · simp only [hj, ↓reduceIte]
        exact ihl i j hne
      · simp only [hj, ↓reduceIte]
    · simp only [hi, ↓reduceIte, slotGet]
      by_cases hj : j < lsz
      · simp only [hj, ↓reduceIte]
      · simp only [hj, ↓reduceIte]
        exact ihr (i - lsz) (j - lsz) (by omega)

theorem slotLe_sound (a b : SlotTree) (hLe : slotLe a b = true) (i : Nat) :
    slotKindLe (slotGet a i) (slotGet b i) = true := by
  induction a generalizing b i with
  | empty =>
    cases b <;> simp [slotLe] at hLe
    simp [slotGet, slotKindLe]
  | leaf ka =>
    cases b with
    | leaf kb =>
      simp only [slotLe] at hLe
      cases i with
      | zero => exact hLe
      | succ _ => simp [slotGet, slotKindLe]
    | _ => simp [slotLe] at hLe
  | node sza lsza la ra ihl ihr =>
    cases b with
    | node szb lszb lb rb =>
      simp only [slotLe, Bool.and_eq_true, beq_iff_eq] at hLe
      obtain ⟨⟨⟨_, hlsz⟩, hll⟩, hrr⟩ := hLe
      subst hlsz
      simp only [slotGet]
      split
      · exact ihl lb hll i
      · exact ihr rb hrr (i - lsza)
    | _ => simp [slotLe] at hLe

theorem slotLe_size_eq (a b : SlotTree) (hLe : slotLe a b = true) :
    slotSize a = slotSize b := by
  cases a <;> cases b <;> simp [slotLe, slotSize] at hLe ⊢
  exact hLe.1.1.1

theorem slotLe_wf_of_right (a b : SlotTree) (hLe : slotLe a b = true) (hwfB : slotTreeWf b) :
    slotTreeWf a := by
  induction a generalizing b with
  | empty => trivial
  | leaf _ => trivial
  | node sza lsza la ra ihl ihr =>
    cases b with
    | node szb lszb lb rb =>
      simp only [slotLe, Bool.and_eq_true, beq_iff_eq] at hLe
      obtain ⟨⟨⟨hsz, hlsz⟩, hll⟩, hrr⟩ := hLe
      obtain ⟨hszb, hlszb, hlpos, hrpos, hwlb, hwrb⟩ := hwfB
      have hsl := slotLe_size_eq la lb hll
      have hsr := slotLe_size_eq ra rb hrr
      refine ⟨?_, ?_, ?_, ?_, ihl lb hll hwlb, ihr rb hrr hwrb⟩ <;> omega
    | _ => simp [slotLe] at hLe

theorem slotAllValSafeRange_sound (lo hi : Nat) (t : SlotTree)
    (hwf : slotTreeWf t)
    (hOk : slotAllValSafeRange lo hi t = true)
    (i : Nat) (hlo : lo ≤ i) (hhi : i < hi) (hsz : i < slotSize t) :
    slotGet t i = .valSafe := by
  induction t generalizing lo hi i with
  | empty => simp [slotSize] at hsz
  | leaf k =>
    have hi0 : i = 0 := by simp [slotSize] at hsz; omega
    subst hi0
    have hlo0 : lo = 0 := by omega
    subst hlo0
    have hgt : ¬ (hi ≤ 0) := by omega
    have hpos : hi > 0 := by omega
    unfold slotAllValSafeRange at hOk
    simp [hgt, hpos] at hOk
    simp [slotGet, hOk]
  | node sz lsz l r ihl ihr =>
    obtain ⟨hszEq, hlszEq, _, _, hwl, hwr⟩ := hwf
    have hlt : ¬ (hi ≤ lo) := by omega
    have hloLt : ¬ (lo ≥ sz) := by simp [slotSize] at hsz; omega
    unfold slotAllValSafeRange at hOk
    simp only [hlt, hloLt, ↓reduceIte, Bool.and_eq_true] at hOk
    obtain ⟨hOkL, hOkR⟩ := hOk
    simp only [slotGet]
    by_cases hil : i < lsz
    · simp only [hil, ↓reduceIte]
      have hloL : lo < lsz := by omega
      simp only [hloL, ↓reduceIte] at hOkL
      exact ihl lo (min hi lsz) hwl hOkL i hlo (by omega) (by omega)
    · simp only [hil, ↓reduceIte]
      have hhiR : hi > lsz := by omega
      simp only [hhiR, ↓reduceIte] at hOkR
      exact ihr (lo - lsz) (hi - lsz) hwr hOkR (i - lsz) (by omega) (by omega)
        (by simp [slotSize] at hsz; omega)

theorem slotAllValSafeBelow_sound (hi : Nat) (t : SlotTree)
    (hwf : slotTreeWf t) (hOk : slotAllValSafeBelow hi t = true)
    (i : Nat) (hhi : i < hi) (hsz : i < slotSize t) :
    slotGet t i = .valSafe :=
  slotAllValSafeRange_sound 0 hi t hwf hOk i (Nat.zero_le i) hhi hsz

theorem slotSize_slotDropRange (lo hi : Nat) (t : SlotTree) :
    slotSize (slotDropRange lo hi t) = slotSize t := by
  cases t with
  | empty =>
    unfold slotDropRange; by_cases h : hi ≤ lo <;> simp [h]
  | leaf k =>
    unfold slotDropRange; by_cases h : hi ≤ lo <;> simp [h]
    split <;> rfl
  | node sz lsz l r =>
    unfold slotDropRange; by_cases h : hi ≤ lo <;> simp [h]
    by_cases h2 : lo ≥ sz <;> simp [h2, slotSize]

theorem slotTreeWf_slotDropRange (lo hi : Nat) (t : SlotTree) (hwf : slotTreeWf t) :
    slotTreeWf (slotDropRange lo hi t) := by
  induction t generalizing lo hi with
  | empty => unfold slotDropRange; by_cases h : hi ≤ lo <;> simp [h, slotTreeWf]
  | leaf k =>
    unfold slotDropRange
    by_cases h : hi ≤ lo
    · simp [h, slotTreeWf]
    · simp only [h, ↓reduceIte]
      split <;> trivial
  | node sz lsz l r ihl ihr =>
    obtain ⟨hsz, hlsz, hlpos, hrpos, hwl, hwr⟩ := hwf
    unfold slotDropRange
    by_cases hle : hi ≤ lo
    · simp only [hle, ↓reduceIte]
      exact ⟨hsz, hlsz, hlpos, hrpos, hwl, hwr⟩
    · simp only [hle, ↓reduceIte]
      by_cases hge : lo ≥ sz
      · simp only [hge, ↓reduceIte]
        exact ⟨hsz, hlsz, hlpos, hrpos, hwl, hwr⟩
      · simp only [hge, ↓reduceIte]
        have hsl : slotSize (if lo < lsz then slotDropRange lo (min hi lsz) l else l) = slotSize l := by
          split
          · exact slotSize_slotDropRange _ _ l
          · rfl
        have hsr : slotSize (if hi > lsz then slotDropRange (lo - lsz) (hi - lsz) r else r) = slotSize r := by
          split
          · exact slotSize_slotDropRange _ _ r
          · rfl
        refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
        · rw [hsl, hsr]; exact hsz
        · rw [hsl]; exact hlsz
        · rw [hsl]; exact hlpos
        · rw [hsr]; exact hrpos
        · split; exact ihl _ _ hwl; exact hwl
        · split; exact ihr _ _ hwr; exact hwr

theorem slotGet_slotDropRange_in (lo hi : Nat) (t : SlotTree) (hwf : slotTreeWf t)
    (i : Nat) (hlo : lo ≤ i) (hhi : i < hi) (hsz : i < slotSize t) :
    slotGet (slotDropRange lo hi t) i = .unknown := by
  induction t generalizing lo hi i with
  | empty => simp [slotSize] at hsz
  | leaf k =>
    have hi0 : i = 0 := by simp [slotSize] at hsz; omega
    subst hi0
    have hlo0 : lo = 0 := by omega
    subst hlo0
    have hgt : ¬ (hi ≤ 0) := by omega
    have hpos : hi > 0 := by omega
    unfold slotDropRange
    simp [hgt, hpos, slotGet]
  | node sz lsz l r ihl ihr =>
    obtain ⟨hszEq, hlszEq, _, _, hwl, hwr⟩ := hwf
    have hlt : ¬ (hi ≤ lo) := by omega
    have hloLt : ¬ (lo ≥ sz) := by simp [slotSize] at hsz; omega
    unfold slotDropRange
    simp only [hlt, hloLt, ↓reduceIte, slotGet]
    by_cases hil : i < lsz
    · simp only [hil, ↓reduceIte]
      have hloL : lo < lsz := by omega
      simp only [hloL, ↓reduceIte]
      exact ihl lo (min hi lsz) hwl i hlo (by omega) (by omega)
    · simp only [hil, ↓reduceIte]
      have hhiR : hi > lsz := by omega
      simp only [hhiR, ↓reduceIte]
      exact ihr (lo - lsz) (hi - lsz) hwr (i - lsz) (by omega) (by omega)
        (by simp [slotSize] at hsz; omega)

theorem slotGet_slotDropRange_out (lo hi : Nat) (t : SlotTree) (hwf : slotTreeWf t)
    (i : Nat) (hout : i < lo ∨ hi ≤ i) :
    slotGet (slotDropRange lo hi t) i = slotGet t i := by
  induction t generalizing lo hi i with
  | empty => unfold slotDropRange; by_cases h : hi ≤ lo <;> simp [h]
  | leaf k =>
    unfold slotDropRange
    by_cases hle : hi ≤ lo
    · simp [hle]
    · simp only [hle, ↓reduceIte]
      cases i with
      | zero =>
        by_cases h0 : lo = 0
        · subst h0
          have hhi0 : ¬ (hi > 0) := by omega
          simp [hhi0]
        · simp [beq_false_of_ne h0]
      | succ i' =>
        split <;> rfl
  | node sz lsz l r ihl ihr =>
    obtain ⟨hszEq, hlszEq, _, _, hwl, hwr⟩ := hwf
    unfold slotDropRange
    by_cases hle : hi ≤ lo
    · simp [hle]
    · simp only [hle, ↓reduceIte]
      by_cases hge : lo ≥ sz
      · simp [hge]
      · simp only [hge, ↓reduceIte, slotGet]
        by_cases hil : i < lsz
        · simp only [hil, ↓reduceIte]
          by_cases hloL : lo < lsz
          · simp only [hloL, ↓reduceIte]
            exact ihl lo (min hi lsz) hwl i (by omega)
          · simp only [hloL, ↓reduceIte]
        · simp only [hil, ↓reduceIte]
          by_cases hhiR : hi > lsz
          · simp only [hhiR, ↓reduceIte]
            exact ihr (lo - lsz) (hi - lsz) hwr (i - lsz) (by omega)
          · simp only [hhiR, ↓reduceIte]

/-! #### Exact GC-Traced Domain `[0, M_slots)` & Deterministic Entry `SlotTree` -/

/-- Total GC-traced slot count `M_slots := maxGcSlots + |rootRegs| + 4 + maxExtraArgc`. -/
@[inline] def totalGcSlots (abi : TargetAbiGc) (ly : FrameLayout) : Nat :=
  ly.maxGcSlots + abi.rootRegs.length + 4 + ly.maxExtraArgc

@[inline] def rootRegSlotStart (ly : FrameLayout) : Nat := ly.maxGcSlots
@[inline] def tcMvSlotStart (abi : TargetAbiGc) (ly : FrameLayout) : Nat :=
  ly.maxGcSlots + abi.rootRegs.length
@[inline] def tcExtraSlotStart (abi : TargetAbiGc) (ly : FrameLayout) : Nat :=
  ly.maxGcSlots + abi.rootRegs.length + 4

/-- Helper finding index of an element in a list (`List.findIdx?` without extra imports). -/
def listIdxOfAux (r : RegId) (idx : Nat) : List RegId → Option Nat
  | [] => none
  | x :: xs => if x == r then some idx else listIdxOfAux r (idx + 1) xs

@[inline] def listIdxOf (rs : List RegId) (r : RegId) : Option Nat :=
  listIdxOfAux r 0 rs

/-- Exact bijection from GC-traced `PhysLoc`s into `[0, M_slots)`.
    Returns `none` for `.rawSlot`, non-root `.reg`, `.fpSave`, `.lrSave`, or out-of-range slots. -/
def gcSlotIdx (abi : TargetAbiGc) (ly : FrameLayout) : PhysLoc → Option Nat
  | .gcSlot k =>
    if k < ly.maxGcSlots then some k else none
  | .reg r =>
    match listIdxOf abi.rootRegs r with
    | some j => some (rootRegSlotStart ly + j)
    | none   => none
  | .tcSlot off =>
    if off == 232 then some (tcMvSlotStart abi ly + 0)
    else if off == 240 then some (tcMvSlotStart abi ly + 1)
    else if off == 248 then some (tcMvSlotStart abi ly + 2)
    else if off == 256 then some (tcMvSlotStart abi ly + 3)
    else if off ≥ 512 && (off - 512) % 8 == 0 then
      let i := (off - 512) / 8
      if i < ly.maxExtraArgc then some (tcExtraSlotStart abi ly + i) else none
    else none
  | _ => none

private theorem listIdxOfAux_lt (r : RegId) (idx : Nat) (rs : List RegId) (j : Nat)
    (h : listIdxOfAux r idx rs = some j) : idx ≤ j ∧ j < idx + rs.length := by
  induction rs generalizing idx with
  | nil => simp [listIdxOfAux] at h
  | cons x xs ih =>
    simp only [listIdxOfAux] at h
    split at h
    · cases h; simp
    · obtain ⟨h1, h2⟩ := ih (idx + 1) h
      simp; omega

private theorem listIdxOfAux_getElem? (r : RegId) (idx : Nat) (rs : List RegId) (j : Nat)
    (h : listIdxOfAux r idx rs = some j) : rs[j - idx]? = some r := by
  induction rs generalizing idx with
  | nil => simp [listIdxOfAux] at h
  | cons x xs ih =>
    simp only [listIdxOfAux] at h
    split at h
    · rename_i heq
      cases h
      have hxr : x = r := beq_iff_eq.mp heq
      subst hxr
      simp
    · obtain ⟨h1, _⟩ := listIdxOfAux_lt r (idx + 1) xs j h
      have hsub : j - idx = (j - (idx + 1)) + 1 := by omega
      rw [hsub]
      simpa using ih (idx + 1) h

theorem gcSlotIdx_lt (abi : TargetAbiGc) (ly : FrameLayout) (l : PhysLoc) (idx : Nat)
    (h : gcSlotIdx abi ly l = some idx) :
    idx < totalGcSlots abi ly := by
  cases l with
  | gcSlot k =>
    simp only [gcSlotIdx] at h
    split at h
    · cases h; unfold totalGcSlots; omega
    · cases h
  | reg r =>
    simp only [gcSlotIdx] at h
    cases hfind : listIdxOf abi.rootRegs r with
    | none => simp [hfind] at h
    | some j =>
      simp [hfind] at h
      obtain ⟨_, hlt⟩ := listIdxOfAux_lt r 0 abi.rootRegs j hfind
      unfold totalGcSlots rootRegSlotStart at *
      omega
  | tcSlot off =>
    simp only [gcSlotIdx] at h
    split at h
    · cases h; unfold totalGcSlots tcMvSlotStart; omega
    · split at h
      · cases h; unfold totalGcSlots tcMvSlotStart; omega
      · split at h
        · cases h; unfold totalGcSlots tcMvSlotStart; omega
        · split at h
          · cases h; unfold totalGcSlots tcMvSlotStart; omega
          · split at h
            · split at h
              · cases h; unfold totalGcSlots tcExtraSlotStart; omega
              · cases h
            · cases h
  | _ => simp [gcSlotIdx] at h

/-- Deterministically derived complete entry `SlotTree` from the entry ABI (kills `AM22`
    by construction: `.unknown` for every `.gcSlot k` and EVERY inactive TC overflow slot
    `i >= entryExtraArgc`, `.valSafe` for `rootRegs` and all 4 TC MV-roots, and exact
    checked parameter `RepKind` strictly for active TC overflow slots). -/
def deriveEntrySlotTree (abi : TargetAbiGc) (ly : FrameLayout)
    (entryParams : List (VarId × RepKind)) : SlotTree :=
  let nArg := abi.argRegs.length
  let entryExtra := if entryParams.length > nArg then entryParams.length - nArg else 0
  let mSlots := totalGcSlots abi ly
  let rStart := rootRegSlotStart ly
  let mvStart := tcMvSlotStart abi ly
  let exStart := tcExtraSlotStart abi ly
  slotBuild mSlots (fun idx =>
    if idx < rStart then .unknown
    else if idx < mvStart then .valSafe
    else if idx < exStart then .valSafe
    else
      let i := idx - exStart
      if i < entryExtra then
        match entryParams[nArg + i]? with
        | some (_, .val) => .valSafe
        | _              => .rawVal
      else .unknown)

private theorem slotBuildAux_size (depth n : Nat) (f : Nat → SlotKind) (base : Nat)
    (hn : n ≤ 2 ^ depth) :
    slotSize (slotBuildAux depth n f base) = n := by
  induction depth generalizing n base with
  | zero =>
    have hle : n ≤ 1 := by simpa using hn
    cases n with
    | zero => rfl
    | succ n' =>
      have : n' = 0 := by omega
      subst this; rfl
  | succ d ih =>
    cases n with
    | zero => rfl
    | succ n' =>
      cases n' with
      | zero => rfl
      | succ n'' =>
        simp only [slotBuildAux, slotSize]

private theorem slotBuildAux_wf (depth n : Nat) (f : Nat → SlotKind) (base : Nat)
    (hn : n ≤ 2 ^ depth) :
    slotTreeWf (slotBuildAux depth n f base) := by
  induction depth generalizing n base with
  | zero =>
    cases n with
    | zero => trivial
    | succ n' =>
      cases n' <;> trivial
  | succ d ih =>
    have hpow : 2 ^ (d + 1) = 2 * 2 ^ d := by rw [Nat.pow_succ, Nat.mul_comm]
    cases n with
    | zero => trivial
    | succ n' =>
      cases n' with
      | zero => trivial
      | succ n'' =>
        let nn := n'' + 2
        have h1 : nn / 2 ≤ 2 ^ d := by omega
        have h2 : nn - nn / 2 ≤ 2 ^ d := by omega
        have hsl := slotBuildAux_size d (nn / 2) f base h1
        have hsr := slotBuildAux_size d (nn - nn / 2) f (base + nn / 2) h2
        refine ⟨?_, ?_, ?_, ?_, ih (nn / 2) base h1, ih (nn - nn / 2) (base + nn / 2) h2⟩
        · rw [hsl, hsr]; omega
        · rw [hsl]
        · rw [hsl]; omega
        · rw [hsr]; omega

private theorem slotBuildAux_get (depth n : Nat) (f : Nat → SlotKind) (base i : Nat)
    (hn : n ≤ 2 ^ depth) (hi : i < n) :
    slotGet (slotBuildAux depth n f base) i = f (base + i) := by
  induction depth generalizing n base i with
  | zero =>
    have hle : n ≤ 1 := by simpa using hn
    have hn1 : n = 1 := by omega
    have hi0 : i = 0 := by omega
    subst hn1; subst hi0; simp [slotBuildAux, slotGet]
  | succ d ih =>
    have hpow : 2 ^ (d + 1) = 2 * 2 ^ d := by rw [Nat.pow_succ, Nat.mul_comm]
    cases n with
    | zero => omega
    | succ n' =>
      cases n' with
      | zero =>
        have hi0 : i = 0 := by omega
        subst hi0; simp [slotBuildAux, slotGet]
      | succ n'' =>
        have h1 : (n'' + 2) / 2 ≤ 2 ^ d := by omega
        have h2 : (n'' + 2) - (n'' + 2) / 2 ≤ 2 ^ d := by omega
        simp only [slotBuildAux, slotGet]
        by_cases hil : i < (n'' + 2) / 2
        · simp only [hil, ↓reduceIte]
          exact ih ((n'' + 2) / 2) base i h1 hil
        · simp only [hil, ↓reduceIte]
          have hrec := ih ((n'' + 2) - (n'' + 2) / 2) (base + (n'' + 2) / 2) (i - (n'' + 2) / 2) h2 (by omega)
          have harith : base + (n'' + 2) / 2 + (i - (n'' + 2) / 2) = base + i := by omega
          rwa [harith] at hrec

theorem deriveEntrySlotTree_wf (abi : TargetAbiGc) (ly : FrameLayout)
    (entryParams : List (VarId × RepKind))
    (hAbi : isValidTargetAbi abi = true) (hLy : isValidFrameLayout ly = true) :
    slotTreeWf (deriveEntrySlotTree abi ly entryParams) ∧
    slotSize (deriveEntrySlotTree abi ly entryParams) = totalGcSlots abi ly := by
  have hlt : totalGcSlots abi ly ≤ 2 ^ 20 := by
    unfold isValidTargetAbi at hAbi
    unfold isValidFrameLayout at hLy
    simp only [Bool.or_eq_true, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hAbi hLy
    unfold totalGcSlots
    rcases hAbi with rfl | rfl
    · have hr : x64AbiGc.rootRegs.length = 3 := rfl
      omega
    · have hr : a64AbiGc.rootRegs.length = 4 := rfl
      omega
  unfold deriveEntrySlotTree slotBuild
  exact ⟨slotBuildAux_wf 20 _ _ 0 hlt, slotBuildAux_size 20 _ _ 0 hlt⟩

/-! ### 4. Dual-Indexed Pruning `EqSet` -/

structure EqSet where
  byVar : NatMap (NatMap Unit)
  byLoc : NatMap (NatMap Unit)
  deriving DecidableEq, Repr

@[inline] def eqEmpty : EqSet := { byVar := .empty, byLoc := .empty }

@[inline] def eqHasKey (e : EqSet) (v : VarId) (lk : Nat) : Bool :=
  match mapFind? e.byVar v with
  | some lm => (mapFind? lm lk).isSome
  | none    => false

@[inline] def eqHas (e : EqSet) (v : VarId) (l : PhysLoc) : Bool :=
  eqHasKey e v l.toKey

/-- Single-use linear `EqSet` insertion (zero duplication of `byVar`/`byLoc` in call-by-name `whnf`). -/
def eqAddKey (e : EqSet) (v : VarId) (lk : Nat) : EqSet :=
  match e with
  | ⟨bv, bl⟩ =>
    { byVar := mapAlter bv v (fun opt => some (mapInsert (match opt with | some m => m | none => .empty) lk ()))
    , byLoc := mapAlter bl lk (fun opt => some (mapInsert (match opt with | some m => m | none => .empty) v ())) }

@[inline] def eqAdd (e : EqSet) (v : VarId) (l : PhysLoc) : EqSet :=
  eqAddKey e v l.toKey

def eqVarsAtLoc (e : EqSet) (l : PhysLoc) : List VarId :=
  match mapFind? e.byLoc l.toKey with
  | some vm => mapKeys vm
  | none    => []

def eqLocKeysOfVar (e : EqSet) (v : VarId) : List Nat :=
  match mapFind? e.byVar v with
  | some lm => mapKeys lm
  | none    => []

/-- Single-use linear inner-map erasure with empty-node pruning (`O(log K)`). -/
@[inline] def mapEraseInner (m : NatMap (NatMap Unit)) (outerKey innerKey : Nat) :
    NatMap (NatMap Unit) :=
  mapAlter m outerKey (fun opt =>
    match opt with
    | none => none
    | some inner =>
      match mapErase inner innerKey with
      | .empty => none
      | inner' => some inner')

def eqKillVar (e : EqSet) (v : VarId) : EqSet :=
  match e with
  | ⟨bv, bl⟩ =>
    match mapTake bv v with
    | (none, bv') => ⟨bv', bl⟩
    | (some lm, bv') =>
      let bl' := (mapKeys lm).foldl (fun acc lk => mapEraseInner acc lk v) bl
      ⟨bv', bl'⟩

def eqKillLocKey (e : EqSet) (lk : Nat) : EqSet :=
  match e with
  | ⟨bv, bl⟩ =>
    match mapTake bl lk with
    | (none, bl') => ⟨bv, bl'⟩
    | (some vm, bl') =>
      let bv' := (mapKeys vm).foldl (fun acc v => mapEraseInner acc v lk) bv
      ⟨bv', bl'⟩

@[inline] def eqKillLoc (e : EqSet) (l : PhysLoc) : EqSet :=
  eqKillLocKey e l.toKey

def eqKillLocs (e : EqSet) (ls : List PhysLoc) : EqSet :=
  ls.foldl eqKillLoc e

def eqKillVars (e : EqSet) (vs : List VarId) : EqSet :=
  vs.foldl eqKillVar e

def eqFromPairs (ps : List (VarId × PhysLoc)) : EqSet :=
  ps.foldl (fun e p => eqAdd e p.1 p.2) eqEmpty

def eqSubset (sub sup : EqSet) : Bool :=
  mapAll (fun v lm => mapAll (fun lk _ => eqHasKey sup v lk) lm) sub.byVar

def eqHasAnyLocMatching (e : EqSet) (v : VarId) (p : Nat → Bool) : Bool :=
  match mapFind? e.byVar v with
  | none    => false
  | some lm => (mapKeys lm).any p

/-- Dual-index symmetry invariant of `EqSet`. -/
def EqSet.wf (e : EqSet) : Prop :=
  ∀ v lk,
    (match mapFind? e.byVar v with | some lm => (mapFind? lm lk).isSome | none => false) =
    (match mapFind? e.byLoc lk with | some vm => (mapFind? vm v).isSome | none => false)

/-- Check `EqSet.wf` structurally (used upfront on untrusted witness `EqSet`s). -/
def checkEqSetWf (e : EqSet) : Bool :=
  mapAll (fun v lm => mapAll (fun lk _ =>
    match mapFind? e.byLoc lk with
    | some vm => (mapFind? vm v).isSome
    | none    => false) lm) e.byVar &&
  mapAll (fun lk vm => mapAll (fun v _ =>
    match mapFind? e.byVar v with
    | some lm => (mapFind? lm lk).isSome
    | none    => false) vm) e.byLoc

theorem checkEqSetWf_sound (e : EqSet) (h : checkEqSetWf e = true) : EqSet.wf e := by
  unfold checkEqSetWf at h
  simp only [Bool.and_eq_true] at h
  obtain ⟨h1, h2⟩ := h
  intro v lk
  apply Bool.eq_iff_iff.mpr
  constructor
  · intro hL
    cases hv : mapFind? e.byVar v with
    | none => simp [hv] at hL
    | some lm =>
      simp [hv] at hL
      cases hlk : mapFind? lm lk with
      | none => simp [hlk] at hL
      | some u =>
        have hlm := mapAll_sound _ e.byVar v lm h1 hv
        exact mapAll_sound _ lm lk u hlm hlk
  · intro hR
    cases hlk : mapFind? e.byLoc lk with
    | none => simp [hlk] at hR
    | some vm =>
      simp [hlk] at hR
      cases hv : mapFind? vm v with
      | none => simp [hv] at hR
      | some u =>
        have hvm := mapAll_sound _ e.byLoc lk vm h2 hlk
        exact mapAll_sound _ vm v u hvm hv

theorem eqEmpty_wf : EqSet.wf eqEmpty := by
  intro v lk; rfl

private theorem mapIsEmpty_find?_none {α : Type} (m : NatMap α) (h : mapIsEmpty m = true) (k : Nat) :
    mapFind? m k = none := by
  cases m with
  | empty => rfl
  | node _ _ _ => simp [mapIsEmpty] at h

theorem eqAddKey_wf (e : EqSet) (v lk : Nat) (hwf : EqSet.wf e) :
    EqSet.wf (eqAddKey e v lk) := by
  cases e with
  | mk bv bl =>
    intro v' lk'
    unfold eqAddKey
    simp only [mapFind?_mapAlter]
    by_cases hv : v' = v
    · subst hv
      by_cases hl : lk' = lk
      · subst hl; simp [mapFind?_mapInsert]
      · have hlf : (lk' == lk) = false := beq_false_of_ne hl
        simp only [beq_self_eq_true, ↓reduceIte, hlf, Bool.false_eq_true, mapFind?_mapInsert]
        have h0 := hwf v' lk'
        cases hbv : mapFind? bv v' with
        | none => simp [hbv] at h0; simpa [mapFind?] using h0
        | some lm => simp [hbv] at h0; exact h0
    · have hvf : (v' == v) = false := beq_false_of_ne hv
      by_cases hl : lk' = lk
      · subst hl
        simp only [hvf, Bool.false_eq_true, ↓reduceIte, beq_self_eq_true, mapFind?_mapInsert]
        have h0 := hwf v' lk'
        cases hbl : mapFind? bl lk' with
        | none => simp [hbl] at h0; simpa [mapFind?] using h0
        | some vm => simp [hbl] at h0; exact h0
      · have hlf : (lk' == lk) = false := beq_false_of_ne hl
        simp only [hvf, hlf, Bool.false_eq_true, ↓reduceIte]
        exact hwf v' lk'

theorem eqHasKey_eqAddKey (e : EqSet) (v lk v' lk' : Nat) :
    eqHasKey (eqAddKey e v lk) v' lk' =
      if v' == v && lk' == lk then true else eqHasKey e v' lk' := by
  cases e with
  | mk bv bl =>
    unfold eqHasKey eqAddKey
    simp only [mapFind?_mapAlter]
    by_cases hv : v' = v
    · subst hv
      by_cases hl : lk' = lk
      · subst hl; simp [mapFind?_mapInsert]
      · have hlf : (lk' == lk) = false := beq_false_of_ne hl
        simp only [beq_self_eq_true, ↓reduceIte, hlf, Bool.and_false, Bool.false_eq_true,
          mapFind?_mapInsert]
        cases mapFind? bv v' <;> simp [mapFind?]
    · have hvf : (v' == v) = false := beq_false_of_ne hv
      simp [hvf]

private theorem mapFind?_mapEraseInner (m : NatMap (NatMap Unit)) (outerKey innerKey k v' : Nat) :
    (match mapFind? (mapEraseInner m outerKey innerKey) k with
     | some vm => (mapFind? vm v').isSome
     | none => false) =
    if k == outerKey && v' == innerKey then false
    else (match mapFind? m k with | some vm => (mapFind? vm v').isSome | none => false) := by
  unfold mapEraseInner
  rw [mapFind?_mapAlter]
  by_cases hk : k = outerKey
  · subst hk
    simp only [beq_self_eq_true, Bool.true_and, ↓reduceIte]
    cases hm : mapFind? m k with
    | none => by_cases hv : v' = innerKey <;> simp [hv]
    | some vm =>
      by_cases hv : v' = innerKey
      · subst hv
        simp only [beq_self_eq_true, ↓reduceIte]
        cases he : mapErase vm v' with
        | empty => rfl
        | node mv l r =>
          have h0 := mapFind?_mapErase vm v' v'
          rw [he] at h0; simp at h0; simp [h0]
      · simp only [beq_false_of_ne hv, Bool.false_eq_true, ↓reduceIte]
        cases he : mapErase vm innerKey with
        | empty =>
          have h0 := mapFind?_mapErase vm innerKey v'
          rw [he, beq_false_of_ne hv] at h0; simp [mapFind?] at h0; simp [h0]
        | node mv l r =>
          have h0 := mapFind?_mapErase vm innerKey v'
          rw [he, beq_false_of_ne hv] at h0; simp at h0; simp [h0]
  · simp [beq_false_of_ne hk]

private theorem foldl_erase_inner (ks : List Nat) (v : Nat) (m : NatMap (NatMap Unit))
    (k : Nat) (v' : Nat) :
    (match mapFind? (ks.foldl (fun bl lk => mapEraseInner bl lk v) m) k with
     | some vm => (mapFind? vm v').isSome
     | none => false) =
    if k ∈ ks ∧ v' = v then false
    else (match mapFind? m k with | some vm => (mapFind? vm v').isSome | none => false) := by
  induction ks generalizing m with
  | nil => simp
  | cons k0 ks ih =>
    simp only [List.foldl_cons]
    rw [ih, mapFind?_mapEraseInner]
    by_cases hkIn : k ∈ ks ∧ v' = v
    · have hkCons : k ∈ k0 :: ks ∧ v' = v := ⟨List.mem_cons_of_mem _ hkIn.1, hkIn.2⟩
      simp [hkIn, hkCons]
    · simp only [hkIn, ↓reduceIte]
      by_cases hk0 : k = k0
      · subst hk0
        by_cases hv' : v' = v
        · subst hv'; simp
        · have hnot : ¬ (k ∈ k :: ks ∧ v' = v) := fun h => hv' h.2
          simp only [hnot, beq_self_eq_true, beq_false_of_ne hv', Bool.true_and, Bool.false_eq_true, ↓reduceIte]
      · have hnot : ¬ (k ∈ k0 :: ks ∧ v' = v) := by
          intro ⟨hmem, hv'⟩
          rcases List.mem_cons.mp hmem with rfl | htail
          · exact hk0 rfl
          · exact hkIn ⟨htail, hv'⟩
        simp only [hnot, beq_false_of_ne hk0, Bool.false_and, Bool.false_eq_true, ↓reduceIte]

theorem eqKillVar_wf (e : EqSet) (v : VarId) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillVar e v) := by
  cases e with
  | mk bv bl =>
    intro v' lk'
    unfold eqKillVar; dsimp only []
    rw [mapTake_eq]
    cases hv : mapFind? bv v with
    | none =>
      simp only [mapFind?_mapErase]
      by_cases hv' : v' = v
      · subst hv'; simp only [beq_self_eq_true, ↓reduceIte]
        have h0 := hwf v' lk'; rw [hv] at h0; exact h0
      · simp only [beq_false_of_ne hv', Bool.false_eq_true, ↓reduceIte]; exact hwf v' lk'
    | some lm =>
      simp only [mapFind?_mapErase]
      rw [foldl_erase_inner]
      by_cases hv' : v' = v
      · subst hv'
        simp only [beq_self_eq_true, ↓reduceIte]
        by_cases hmem : lk' ∈ mapKeys lm
        · simp [hmem]
        · simp only [hmem, false_and, ↓reduceIte]
          have h0 := hwf v' lk'
          rw [hv] at h0
          rw [← h0]
          rw [mapKeys_mem_iff] at hmem
          cases h : mapFind? lm lk' <;> simp [h] at hmem ⊢
      · have hvf : (v' == v) = false := beq_false_of_ne hv'
        have hnot : ¬ (lk' ∈ mapKeys lm ∧ v' = v) := fun h => hv' h.2
        simp only [hvf, Bool.false_eq_true, ↓reduceIte, hnot]
        exact hwf v' lk'

theorem eqHasKey_eqKillVar (e : EqSet) (v v' : VarId) (lk' : Nat) :
    eqHasKey (eqKillVar e v) v' lk' = if v' == v then false else eqHasKey e v' lk' := by
  cases e with
  | mk bv bl =>
    unfold eqHasKey eqKillVar; dsimp only []
    rw [mapTake_eq]
    cases hv : mapFind? bv v <;>
    · simp only [mapFind?_mapErase]
      by_cases hv' : v' = v
      · subst hv'; simp
      · simp [beq_false_of_ne hv']

theorem eqKillLocKey_wf (e : EqSet) (lk : Nat) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillLocKey e lk) := by
  cases e with
  | mk bv bl =>
    intro v' lk'
    unfold eqKillLocKey; dsimp only []
    rw [mapTake_eq]
    cases hlk : mapFind? bl lk with
    | none =>
      simp only [mapFind?_mapErase]
      by_cases hlk' : lk' = lk
      · subst hlk'; simp only [beq_self_eq_true, ↓reduceIte]
        have h0 := hwf v' lk'; rw [hlk] at h0; exact h0
      · simp only [beq_false_of_ne hlk', Bool.false_eq_true, ↓reduceIte]; exact hwf v' lk'
    | some vm =>
      simp only [mapFind?_mapErase]
      rw [foldl_erase_inner]
      by_cases hlk' : lk' = lk
      · subst hlk'
        simp only [beq_self_eq_true, ↓reduceIte]
        by_cases hmem : v' ∈ mapKeys vm
        · simp [hmem]
        · simp only [hmem, false_and, ↓reduceIte]
          have h0 := hwf v' lk'
          rw [hlk] at h0
          rw [h0]
          rw [mapKeys_mem_iff] at hmem
          cases h : mapFind? vm v' <;> simp [h] at hmem ⊢
      · have hlf : (lk' == lk) = false := beq_false_of_ne hlk'
        have hnot : ¬ (v' ∈ mapKeys vm ∧ lk' = lk) := fun h => hlk' h.2
        simp only [hlf, Bool.false_eq_true, ↓reduceIte, hnot]
        exact hwf v' lk'

theorem eqHasKey_eqKillLocKey (e : EqSet) (hwf : EqSet.wf e) (lk : Nat) (v' : VarId) (lk' : Nat) :
    eqHasKey (eqKillLocKey e lk) v' lk' = if lk' == lk then false else eqHasKey e v' lk' := by
  cases e with
  | mk bv bl =>
    unfold eqHasKey eqKillLocKey; dsimp only []
    rw [mapTake_eq]
    cases hlk : mapFind? bl lk with
    | none =>
      by_cases hlk' : lk' = lk
      · subst hlk'
        simp only [beq_self_eq_true, ↓reduceIte]
        have h0 := hwf v' lk'
        rw [hlk] at h0
        exact h0
      · simp [beq_false_of_ne hlk']
    | some vm =>
      rw [foldl_erase_inner]
      by_cases hlk' : lk' = lk
      · subst hlk'
        simp only [beq_self_eq_true, ↓reduceIte]
        by_cases hmem : v' ∈ mapKeys vm
        · simp [hmem]
        · simp only [hmem, false_and, ↓reduceIte]
          have h0 := hwf v' lk'
          rw [hlk] at h0
          rw [h0]
          rw [mapKeys_mem_iff] at hmem
          cases h : mapFind? vm v' <;> simp [h] at hmem ⊢
      · have hlf : (lk' == lk) = false := beq_false_of_ne hlk'
        have hnot : ¬ (v' ∈ mapKeys vm ∧ lk' = lk) := fun h => hlk' h.2
        simp only [hlf, Bool.false_eq_true, ↓reduceIte, hnot]

theorem eqHas_eqKillLoc (e : EqSet) (hwf : EqSet.wf e) (l : PhysLoc) (v' : VarId) (l' : PhysLoc) :
    eqHas (eqKillLoc e l) v' l' = if l' == l then false else eqHas e v' l' := by
  unfold eqHas eqKillLoc
  rw [eqHasKey_eqKillLocKey e hwf l.toKey v' l'.toKey]
  by_cases h : l' = l
  · subst h; simp
  · have hk : l'.toKey ≠ l.toKey := fun heq => h (PhysLoc.toKey_injective l' l heq)
    simp [beq_false_of_ne h, beq_false_of_ne hk]

theorem eqSubset_sound (sub sup : EqSet) (hSub : eqSubset sub sup = true) (v : VarId) (l : PhysLoc)
    (hIn : eqHas sub v l = true) :
    eqHas sup v l = true := by
  unfold eqSubset at hSub
  unfold eqHas eqHasKey at hIn ⊢
  cases hv : mapFind? sub.byVar v with
  | none => simp [hv] at hIn
  | some lm =>
    simp [hv] at hIn
    cases hl : mapFind? lm l.toKey with
    | none => simp [hl] at hIn
    | some u =>
      have h1 := mapAll_sound _ sub.byVar v lm hSub hv
      exact mapAll_sound _ lm l.toKey u h1 hl

theorem eqVarsAtLoc_sound (e : EqSet) (hwf : EqSet.wf e) (l : PhysLoc) (v : VarId)
    (hMem : v ∈ eqVarsAtLoc e l) : eqHas e v l = true := by
  unfold eqVarsAtLoc at hMem
  cases hbl : mapFind? e.byLoc l.toKey with
  | none => simp [hbl] at hMem
  | some vm =>
    simp only [hbl] at hMem
    rw [mapKeys_mem_iff] at hMem
    unfold eqHas eqHasKey
    rw [hwf v l.toKey, hbl]
    exact hMem

theorem eqKillLocs_wf (e : EqSet) (ls : List PhysLoc) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillLocs e ls) := by
  induction ls generalizing e with
  | nil => exact hwf
  | cons l ls ih => exact ih _ (eqKillLocKey_wf e l.toKey hwf)

theorem eqHas_eqKillLocs_of_not_mem (e : EqSet) (hwf : EqSet.wf e) (ls : List PhysLoc)
    (v : VarId) (l : PhysLoc) (hNot : l ∉ ls) :
    eqHas (eqKillLocs e ls) v l = eqHas e v l := by
  induction ls generalizing e with
  | nil => rfl
  | cons l0 ls ih =>
    have hne : l ≠ l0 := fun h => hNot (h ▸ List.mem_cons_self)
    have hNotTail : l ∉ ls := fun h => hNot (List.mem_cons_of_mem _ h)
    have hstep : eqKillLocs e (l0 :: ls) = eqKillLocs (eqKillLoc e l0) ls := rfl
    rw [hstep, ih (eqKillLoc e l0) (eqKillLocKey_wf e l0.toKey hwf) hNotTail]
    rw [eqHas_eqKillLoc e hwf l0 v l, beq_false_of_ne hne]
    rfl

theorem eqKillVars_wf (e : EqSet) (vs : List VarId) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillVars e vs) := by
  induction vs generalizing e with
  | nil => exact hwf
  | cons v vs ih => exact ih _ (eqKillVar_wf e v hwf)

theorem eqHas_eqKillVars_of_not_mem (e : EqSet) (vs : List VarId) (v : VarId) (l : PhysLoc)
    (hNot : v ∉ vs) :
    eqHas (eqKillVars e vs) v l = eqHas e v l := by
  induction vs generalizing e with
  | nil => rfl
  | cons v0 vs ih =>
    have hne : v ≠ v0 := fun h => hNot (h ▸ List.mem_cons_self)
    have hNotTail : v ∉ vs := fun h => hNot (List.mem_cons_of_mem _ h)
    have hstep : eqKillVars e (v0 :: vs) = eqKillVars (eqKillVar e v0) vs := rfl
    rw [hstep, ih (eqKillVar e v0) hNotTail]
    unfold eqHas
    rw [eqHasKey_eqKillVar e v0 v l.toKey, beq_false_of_ne hne]
    rfl

/-! ### 5. `VRegMirMod`, `PhysMirMod` & `AllocWitness` Syntax -/

inductive AluOp where
  | add | sub | mul | bitAnd | bitOr | bitXor | shl | shr
  deriving DecidableEq, Repr

inductive CmpOp where
  | eq | ne | lt | le | gt | ge
  deriving DecidableEq, Repr

inductive TrapKind where
  | div0 | oob | typeErr | arityErr | custom (code : Nat)
  deriving DecidableEq, Repr

/-- Exact payload representation kind determined by `TrapKind` (`.val` for `.typeErr`, `.raw` otherwise). -/
@[inline] def trapPayloadRep : TrapKind → RepKind
  | .typeErr => .val
  | _        => .raw

/-- Evidence accompanying `l.val.bits`: `.unproved` taints `.derived` (AIR P1);
    `.tagCheckedNonPtr` / `.knownFixnumKind` stay `.raw` and may cross safepoints. -/
inductive ValBitsEvidence where
  | unproved
  | tagCheckedNonPtr
  | knownFixnumKind
  deriving DecidableEq, Repr

/-- Multi-value return frame-marker kind written to `[tc + 224]` under `.normalTc`. -/
inductive MvMarkerKind where
  | zero
  | x64Frameless
  | x64Framed
  | a64Frameless
  | a64Framed
  | wrongMarker
  deriving DecidableEq, Repr

/-- Virtual-register MIR instructions. -/
inductive VRegInst where
  | constI64    (dst : VarId) (c : Imm64)
  | copy        (dst src : VarId)
  | alu         (op : AluOp) (dst a b : VarId)
  | cmp         (op : CmpOp) (a b : VarId)
  | select      (dst cond a b : VarId)
  | addr        (dst base : VarId)
  | allocVal    (dst : VarId) (words : Nat)
  | allocRawPtr (dst : VarId) (words : Nat)
  | ptrToI64    (dst src : VarId)
  | i64ToPtr    (dst src : VarId)
  | valBits     (dst src : VarId) (ev : ValBitsEvidence)
  | loadMem     (dst base : VarId) (off : Nat)
  | storeMem    (base src : VarId) (off : Nat)
  | call        (callee : FnName) (args : List VarId) (rets : List VarId) (mayCollect : Bool)
  | printI64    (src : VarId)
  deriving DecidableEq, Repr

/-- Virtual-register MIR terminators. -/
inductive VRegTerm where
  | jmp      (tgt : BlockId) (args : List VarId)
  | br       (op : CmpOp) (a b : VarId)
             (tBlk : BlockId) (tArgs : List VarId)
             (fBlk : BlockId) (fArgs : List VarId)
  | ret      (vals : List VarId)
  | tailcall (callee : FnName) (args : List VarId)
  | trap     (tk : TrapKind) (payload : Option VarId)
  deriving DecidableEq, Repr

structure VRegBlock where
  bid    : BlockId
  params : List VarId
  insts  : List VRegInst
  term   : VRegTerm
  deriving DecidableEq, Repr

structure FnSig where
  name       : FnName
  paramReps  : List RepKind
  retReps    : List RepKind
  abiVariant : AbiVariant
  mayCollect : Bool := true
  deriving DecidableEq, Repr

structure VRegFn where
  name       : FnName
  abiVariant : AbiVariant
  isFramed   : Bool
  params     : List (VarId × RepKind)
  retReps    : List RepKind
  varReps    : NatMap RepKind
  entryBlk   : BlockId
  blocks     : List VRegBlock
  ghostBase  : Nat          -- strictly > max real VarId
  deriving DecidableEq, Repr

structure VRegMirMod where
  fns     : List VRegFn
  extSigs : List FnSig
  deriving DecidableEq, Repr

/-- Physical MIR instructions: unpaired allocation edits, dedicated checked transitions,
    and 1-to-1 paired instructions. -/
inductive PhysInst where
  -- Unpaired allocation edits (destinations checked via `editDestOk`, admitting `scratchRegs`):
  | pMov          (dst src : PhysLoc)
  | pInitGcImm    (dst : PhysLoc) (c : Imm64)
  | pRemat        (v : VarId) (dst : PhysLoc) (c : Imm64)
  | pPartialWrite (dst : PhysLoc) (c : Imm64)
  | pClobberFlags
  -- Dedicated checked transitions:
  | pPrologue
  | pEpilogue
  | pSetGcHeader  (n : Nat)
  | pSetExtraArgc (k : Nat)
  | pSetMvCount   (n : Nat)
  | pSetMvMarker  (m : MvMarkerKind)
  | pNhrInit      (hdr : Nat) (q12 q13 : Nat)
  | pNhrRestore   (q12 q13 : Nat)
  -- Paired instructions (destinations checked via `pairedDestOk`, operands not in `scratchRegs`):
  | pConstI64     (dst : PhysLoc) (c : Imm64)
  | pCopy         (dst src : PhysLoc)
  | pAlu          (op : AluOp) (dst a b : PhysLoc)
  | pCmp          (op : CmpOp) (a b : PhysLoc)
  | pSelect       (dst cond a b : PhysLoc)
  | pAddr         (dst base : PhysLoc)
  | pAllocVal     (dst : PhysLoc) (words : Nat)
  | pAllocRawPtr  (dst : PhysLoc) (words : Nat)
  | pPtrToI64     (dst src : PhysLoc)
  | pI64ToPtr     (dst src : PhysLoc)
  | pValBits      (dst src : PhysLoc)
  | pLoadMem      (dst base : PhysLoc) (off : Nat)
  | pStoreMem     (base src : PhysLoc) (off : Nat)
  | pCall         (callee : FnName) (argCount retCount : Nat) (mayCollect : Bool)
  | pPrintI64     (src : PhysLoc)
  deriving DecidableEq, Repr

/-- Physical MIR terminators. -/
inductive PhysTerm where
  | pJmp      (tgt : BlockId)
  | pBr       (op : CmpOp) (tBlk fBlk : BlockId)
  | pRet
  | pTailcall (callee : FnName) (argCount : Nat)
  | pTrap     (tk : TrapKind) (payload : Option PhysLoc)
  deriving DecidableEq, Repr

structure PhysBlock where
  bid   : BlockId
  insts : List PhysInst
  term  : PhysTerm
  deriving DecidableEq, Repr

structure PhysFn where
  name       : FnName
  abiVariant : AbiVariant
  isFramed   : Bool
  layout     : FrameLayout
  nhr        : NhrConfig
  entryBlk   : BlockId
  blocks     : List PhysBlock
  deriving DecidableEq, Repr

structure PhysMirMod where
  fns : List PhysFn
  deriving DecidableEq, Repr

abbrev FlagEq := Option (CmpOp × VarId × VarId)

/-- Per-function untrusted allocation witness verified inside Lean's kernel. -/
structure FnAllocWitness where
  blkMap           : NatMap BlockId       -- PhysBlockId -> VRegBlockId
  stutterBlks      : NatSet               -- PhysBlockIds executing 0 VReg steps
  entryEqs         : NatMap EqSet         -- PhysBlockId -> entry equations
  entrySlotState   : NatMap SlotTree      -- PhysBlockId -> entry SlotTree (exact size M_slots)
  entryFlagEq      : NatMap FlagEq        -- PhysBlockId -> entry flag equality
  entryGcCount     : NatMap Nat           -- PhysBlockId -> entry curGcCount
  entryExtraArgc   : NatMap Nat           -- PhysBlockId -> entry curExtraArgc
  entryFramed      : NatMap Bool          -- PhysBlockId -> entry framed status
  entryNhrInitDone : NatMap Bool := .empty -- PhysBlockId -> entry nhrInitDone status
  entryNhrRestored : NatMap Bool := .empty -- PhysBlockId -> entry nhrRestored status
  physRank         : NatMap Nat           -- PhysBlockId -> stuttering rank
  domParent        : NatMap BlockId       -- VRegBlockId -> immediate dominator (absent for entry)
  domDepth         : NatMap Nat           -- VRegBlockId -> depth in dominator tree (0 for entry)
  deriving DecidableEq, Repr

@[inline] def witNhrInitDone (wit : FnAllocWitness) (bid : BlockId) : Bool :=
  (mapFind? wit.entryNhrInitDone bid).getD false

@[inline] def witNhrRestored (wit : FnAllocWitness) (bid : BlockId) : Bool :=
  (mapFind? wit.entryNhrRestored bid).getD false

structure AllocWitness where
  fnWitnesses : List (FnName × FnAllocWitness)
  deriving DecidableEq, Repr

/-! ### 6. Provenance, Backward `.derived` Liveness, Dominators & `checkAllocMod` -/

/-- GC-safe immediate check (`(c &&& 7) == 0 || c == 7` in two's complement, i.e., tag-0 fixnum or `nil = 7`). -/
@[inline] def isSafeImm (c : Imm64) : Bool :=
  (c.emod 8 == 0) || (c == 7)

@[inline] def ghostVarId (fn : VRegFn) (r : RegId) : VarId :=
  fn.ghostBase + r

def rawRepOf (abi : TargetAbiGc) (fn : VRegFn) (v : VarId) : RepKind :=
  if v ≥ fn.ghostBase then
    let r := v - fn.ghostBase
    if abi.rootRegs.contains r then .val else .raw
  else
    match mapFind? fn.varReps v with
    | some k => k
    | none   => .raw

/-- Effective representation kind incorporating checker-computed global `.derived` set. -/
@[inline] def effRepOf (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet) (v : VarId) : RepKind :=
  if v ≥ fn.ghostBase then rawRepOf abi fn v
  else if setContains derivedSet v then .derived
  else match mapFind? fn.varReps v with
    | some .val => .val
    | _         => .raw

def vregBlockMap (fn : VRegFn) : NatMap VRegBlock :=
  fn.blocks.foldl (fun m b => mapInsert m b.bid b) .empty

def physBlockMap (pFn : PhysFn) : NatMap PhysBlock :=
  pFn.blocks.foldl (fun m b => mapInsert m b.bid b) .empty

def listDistinctAux (seen : NatSet) : List Nat → Bool
  | [] => true
  | x :: xs => if setContains seen x then false else listDistinctAux (setAdd seen x) xs

@[inline] def varsDistinct (xs : List VarId) : Bool :=
  listDistinctAux .empty xs

def vregInstDef : VRegInst → List VarId
  | .constI64 d _       => [d]
  | .copy d _           => [d]
  | .alu _ d _ _        => [d]
  | .cmp _ _ _          => []
  | .select d _ _ _     => [d]
  | .addr d _           => [d]
  | .allocVal d _       => [d]
  | .allocRawPtr d _    => [d]
  | .ptrToI64 d _       => [d]
  | .i64ToPtr d _       => [d]
  | .valBits d _ _      => [d]
  | .loadMem d _ _      => [d]
  | .storeMem _ _ _     => []
  | .call _ _ rets _    => rets
  | .printI64 _         => []

def vregInstUses : VRegInst → List VarId
  | .constI64 _ _       => []
  | .copy _ s           => [s]
  | .alu _ _ a b        => [a, b]
  | .cmp _ a b          => [a, b]
  | .select _ c a b     => [c, a, b]
  | .addr _ b           => [b]
  | .allocVal _ _       => []
  | .allocRawPtr _ _    => []
  | .ptrToI64 _ s       => [s]
  | .i64ToPtr _ s       => [s]
  | .valBits _ s _      => [s]
  | .loadMem _ b _      => [b]
  | .storeMem b s _     => [b, s]
  | .call _ args _ _    => args
  | .printI64 s         => [s]

def vregTermUses : VRegTerm → List VarId
  | .jmp _ args               => args
  | .br _ a b _ tArgs _ fArgs => a :: b :: (tArgs ++ fArgs)
  | .ret vals                 => vals
  | .tailcall _ args          => args
  | .trap _ (some v)          => [v]
  | .trap _ none              => []

/-- Check all real `VarId`s in `vFn` are strictly `< fn.ghostBase` so ghost callee-saved
    variables never collide with real variables. -/
def checkRealVarsBelowGhost (fn : VRegFn) : Bool :=
  let okP := fn.params.all (fun p => p.1 < fn.ghostBase)
  let okB := fn.blocks.all (fun b =>
    b.params.all (fun v => v < fn.ghostBase) &&
    b.insts.all (fun ins =>
      (vregInstDef ins).all (fun v => v < fn.ghostBase) &&
      (vregInstUses ins).all (fun v => v < fn.ghostBase)) &&
    (vregTermUses b.term).all (fun v => v < fn.ghostBase))
  okP && okB

/-- Seed global P1 `.derived` provenance set from heap-pointer producers and unproved `valBits`. -/
def seedDerivedInst (d : NatSet) : VRegInst → NatSet
  | .addr dst _                => setAdd d dst
  | .allocRawPtr dst _         => setAdd d dst
  | .valBits dst _ .unproved   => setAdd d dst
  | _                          => d

def seedDerivedFn (fn : VRegFn) : NatSet :=
  let d0 := (mapToList fn.varReps).foldl (fun s kv =>
    if kv.2 == .derived then setAdd s kv.1 else s) .empty
  fn.blocks.foldl (fun d b => b.insts.foldl seedDerivedInst d) d0

def propDerivedInst (d : NatSet) : VRegInst → NatSet × Bool
  | .copy dst src =>
    if setContains d src && !setContains d dst then (setAdd d dst, true) else (d, false)
  | .alu _ dst a b =>
    if (setContains d a || setContains d b) && !setContains d dst then (setAdd d dst, true)
    else (d, false)
  | .select dst _ a b =>
    if (setContains d a || setContains d b) && !setContains d dst then (setAdd d dst, true)
    else (d, false)
  | .ptrToI64 dst src =>
    if setContains d src && !setContains d dst then (setAdd d dst, true) else (d, false)
  | .i64ToPtr dst src =>
    if setContains d src && !setContains d dst then (setAdd d dst, true) else (d, false)
  | _ => (d, false)

def propDerivedEdge (bMap : NatMap VRegBlock) (tgt : BlockId) (args : List VarId)
    (d : NatSet) : NatSet × Bool :=
  match mapFind? bMap tgt with
  | none => (d, false)
  | some tb =>
    (args.zip tb.params).foldl (fun (acc : NatSet × Bool) ap =>
      if setContains acc.1 ap.1 && !setContains acc.1 ap.2 then
        (setAdd acc.1 ap.2, true)
      else acc) (d, false)

def propDerivedPass (bMap : NatMap VRegBlock) (fn : VRegFn) (d : NatSet) : NatSet × Bool :=
  fn.blocks.foldl (fun (acc : NatSet × Bool) b =>
    let (d1, ch1) := b.insts.foldl (fun (st : NatSet × Bool) ins =>
      let (d', ch') := propDerivedInst st.1 ins
      (d', st.2 || ch')) acc
    let (d2, ch2) := match b.term with
      | .jmp tgt args => propDerivedEdge bMap tgt args d1
      | .br _ _ _ tBlk tArgs fBlk fArgs =>
        let (da, ca) := propDerivedEdge bMap tBlk tArgs d1
        let (db, cb) := propDerivedEdge bMap fBlk fArgs da
        (db, ca || cb)
      | _ => (d1, false)
    (d2, ch1 || ch2)) (d, false)

/-- Structurally recursive monotone fixed point for global P1 provenance. -/
def computeDerivedLoop (bMap : NatMap VRegBlock) (fn : VRegFn) : Nat → NatSet → NatSet
  | 0, d => d
  | fuel + 1, d =>
    let (d', changed) := propDerivedPass bMap fn d
    if changed then computeDerivedLoop bMap fn fuel d' else d'

def countFnVars (fn : VRegFn) : Nat :=
  fn.params.length +
  fn.blocks.foldl (fun acc b => acc + b.params.length + b.insts.length + 2) 4

def computeDerivedSet (fn : VRegFn) : NatSet :=
  let bMap := vregBlockMap fn
  let d0 := seedDerivedFn fn
  computeDerivedLoop bMap fn (countFnVars fn + 4) d0

/-- Check forbidden `.derived` escapes (memory stores, calls, tailcalls, returns, traps, I/O,
    and `i64ToPtr` from non-derived `.raw` source). -/
def checkDerivedEscapes (fn : VRegFn) (derivedSet : NatSet) : Bool :=
  let okEntry := fn.params.all (fun p => p.2 != .derived && !setContains derivedSet p.1)
  let okBlks := fn.blocks.all (fun b =>
    let okInsts := b.insts.all (fun ins =>
      match ins with
      | .i64ToPtr _ src    => setContains derivedSet src
      | .storeMem _ src _  => !setContains derivedSet src
      | .call _ args _ _   => args.all (fun a => !setContains derivedSet a)
      | .printI64 src      => !setContains derivedSet src
      | .valBits _ src _   => !setContains derivedSet src
      | .addr _ base       => !setContains derivedSet base
      | _                  => true)
    let okTerm := match b.term with
      | .ret vals        => vals.all (fun v => !setContains derivedSet v)
      | .tailcall _ args => args.all (fun a => !setContains derivedSet a)
      | .trap _ (some v) => !setContains derivedSet v
      | _                => true
    okInsts && okTerm)
  okEntry && okBlks

/-- Compute backward `.derived` live-in set for one block from successor `liveIn` map. -/
def derivedEdgeLive (bMap : NatMap VRegBlock) (liveIn : NatMap NatSet) (derivedSet : NatSet)
    (tgt : BlockId) (args : List VarId) : NatSet :=
  let sIn := match mapFind? liveIn tgt with | some s => s | none => .empty
  match mapFind? bMap tgt with
  | none => sIn
  | some tb =>
    let sNoParams := setDiff sIn (setOfList tb.params)
    (args.zip tb.params).foldl (fun acc ap =>
      if setContains sIn ap.2 && setContains derivedSet ap.1 then setAdd acc ap.1 else acc)
      sNoParams

def derivedTermLiveOut (bMap : NatMap VRegBlock) (liveIn : NatMap NatSet) (derivedSet : NatSet)
    : VRegTerm → NatSet
  | .jmp tgt args => derivedEdgeLive bMap liveIn derivedSet tgt args
  | .br _ a b tBlk tArgs fBlk fArgs =>
    let sT := derivedEdgeLive bMap liveIn derivedSet tBlk tArgs
    let sF := derivedEdgeLive bMap liveIn derivedSet fBlk fArgs
    let s0 := setUnion sT sF
    let s1 := if setContains derivedSet a then setAdd s0 a else s0
    if setContains derivedSet b then setAdd s1 b else s1
  | .ret vals =>
    vals.foldl (fun s v => if setContains derivedSet v then setAdd s v else s) .empty
  | .tailcall _ args =>
    args.foldl (fun s v => if setContains derivedSet v then setAdd s v else s) .empty
  | .trap _ (some v) =>
    if setContains derivedSet v then setAdd .empty v else .empty
  | .trap _ none => .empty

/-- Lookup external or internal callee signature. Internal callees conservatively default to
    `mayCollect := true`; external helpers default to `true` unless the trusted module table
    explicitly declares `mayCollect := false`. -/
def lookupCalleeSig (vMod : VRegMirMod) (name : FnName) : Option FnSig :=
  match vMod.fns.find? (fun f => f.name == name) with
  | some f =>
    some { name := f.name, paramReps := f.params.map Prod.snd,
           retReps := f.retReps, abiVariant := f.abiVariant,
           mayCollect := true }
  | none =>
    vMod.extSigs.find? (fun s => s.name == name)

@[inline] def calleeMayCollect (vMod : VRegMirMod) (name : FnName) : Bool :=
  match lookupCalleeSig vMod name with
  | some sig => sig.mayCollect
  | none     => true

def isCollectingVRegInst (vMod : VRegMirMod) : VRegInst → Bool
  | .allocVal _ _             => true
  | .call callee _ _ mayCol   => mayCol || calleeMayCollect vMod callee
  | _                         => false

/-- Backward pass over a block's instructions returning `(liveIn, safepointsOk)`. -/
def derivedBlockBackward (vMod : VRegMirMod) (derivedSet : NatSet) (insts : List VRegInst) (liveOut : NatSet) :
    NatSet × Bool :=
  insts.foldr (fun ins (acc : NatSet × Bool) =>
    let liveAfter := acc.1
    let defs := vregInstDef ins
    let liveNoDefs := setDiff liveAfter (setOfList defs)
    let safeOk :=
      if isCollectingVRegInst vMod ins then mapIsEmpty liveNoDefs
      else true
    let uses := (vregInstUses ins).filter (fun u => setContains derivedSet u)
    let liveBefore := uses.foldl setAdd liveNoDefs
    (liveBefore, acc.2 && safeOk)) (liveOut, true)

def derivedLivenessPass (vMod : VRegMirMod) (bMap : NatMap VRegBlock) (fn : VRegFn) (derivedSet : NatSet)
    (liveIn : NatMap NatSet) : NatMap NatSet × Bool :=
  fn.blocks.foldl (fun (acc : NatMap NatSet × Bool) b =>
    let lo := derivedTermLiveOut bMap acc.1 derivedSet b.term
    let (li, _) := derivedBlockBackward vMod derivedSet b.insts lo
    let old := match mapFind? acc.1 b.bid with | some s => s | none => .empty
    let merged := setUnion old li
    if setSubset merged old then acc
    else (mapInsert acc.1 b.bid merged, true)) (liveIn, false)

def computeDerivedLiveInLoop (vMod : VRegMirMod) (bMap : NatMap VRegBlock) (fn : VRegFn) (derivedSet : NatSet)
    : Nat → NatMap NatSet → NatMap NatSet
  | 0, m => m
  | fuel + 1, m =>
    let (m', changed) := derivedLivenessPass vMod bMap fn derivedSet m
    if changed then computeDerivedLiveInLoop vMod bMap fn derivedSet fuel m' else m'

/-- Check that NO `.derived` variable is live through any collecting safepoint (P1). -/
def checkDerivedLiveness (vMod : VRegMirMod) (fn : VRegFn) (derivedSet : NatSet) : Bool :=
  let bMap := vregBlockMap fn
  let maxIter := (fn.blocks.length + 1) * (countFnVars fn + 2)
  let liveIn := computeDerivedLiveInLoop vMod bMap fn derivedSet maxIter .empty
  fn.blocks.all (fun b =>
    let lo := derivedTermLiveOut bMap liveIn derivedSet b.term
    let (_, ok) := derivedBlockBackward vMod derivedSet b.insts lo
    ok)

/-! #### Dominator Tree Verification & Unique Constant Definitions (for `pRemat`) -/

def walkDomUp (domParent : NatMap BlockId) : Nat → BlockId → Option BlockId
  | 0, cur => some cur
  | steps + 1, cur =>
    match mapFind? domParent cur with
    | some p => walkDomUp domParent steps p
    | none   => none

/-- `dominates domParent domDepth a b`: true iff `a` dominates `b` in the verified dom tree. -/
def dominates (domParent : NatMap BlockId) (domDepth : NatMap Nat) (a b : BlockId) : Bool :=
  match mapFind? domDepth a, mapFind? domDepth b with
  | some da, some db =>
    if da ≤ db then
      match walkDomUp domParent (db - da) b with
      | some anc => anc == a
      | none     => false
    else false
  | _, _ => false

theorem dominates_refl (domParent : NatMap BlockId) (domDepth : NatMap Nat) (a : BlockId)
    (hDepth : (mapFind? domDepth a).isSome = true) :
    dominates domParent domDepth a a = true := by
  unfold dominates
  cases hd : mapFind? domDepth a with
  | none => simp [hd] at hDepth
  | some da => simp [walkDomUp]

private theorem walkDomUp_add (domParent : NatMap BlockId) (s1 s2 : Nat) (x y : BlockId)
    (h1 : walkDomUp domParent s1 x = some y) :
    walkDomUp domParent (s1 + s2) x = walkDomUp domParent s2 y := by
  induction s1 generalizing x with
  | zero =>
    simp [walkDomUp] at h1
    subst h1
    simp
  | succ k ih =>
    simp only [Nat.succ_add, walkDomUp] at h1 ⊢
    cases hp : mapFind? domParent x with
    | none => simp [hp] at h1
    | some p =>
      simp only [hp] at h1
      exact ih p h1

theorem dominates_trans (domParent : NatMap BlockId) (domDepth : NatMap Nat) (a b c : BlockId)
    (hab : dominates domParent domDepth a b = true)
    (hbc : dominates domParent domDepth b c = true) :
    dominates domParent domDepth a c = true := by
  unfold dominates at hab hbc ⊢
  cases hda : mapFind? domDepth a with
  | none => simp [hda] at hab
  | some da =>
    cases hdb : mapFind? domDepth b with
    | none => simp [hda, hdb] at hab
    | some db =>
      cases hdc : mapFind? domDepth c with
      | none => simp [hdb, hdc] at hbc
      | some dc =>
        simp only [hda, hdb] at hab
        simp only [hdb, hdc] at hbc
        split at hab <;> try contradiction
        split at hbc <;> try contradiction
        rename_i hle1 hle2
        cases hw1 : walkDomUp domParent (db - da) b with
        | none => simp [hw1] at hab
        | some anc1 =>
          simp only [hw1, beq_iff_eq] at hab
          subst hab
          cases hw2 : walkDomUp domParent (dc - db) c with
          | none => simp [hw2] at hbc
          | some anc2 =>
            simp only [hw2, beq_iff_eq] at hbc
            subst hbc
            have hle3 : da ≤ dc := by omega
            have hsum : dc - da = (dc - db) + (db - da) := by omega
            simp only [hle3, ↓reduceIte, hsum]
            rw [walkDomUp_add domParent (dc - db) (db - da) c anc2 hw2, hw1]
            simp

def vregBlockSuccs : VRegTerm → List BlockId
  | .jmp tgt _             => [tgt]
  | .br _ _ _ tBlk _ fBlk _ => [tBlk, fBlk]
  | _                      => []

/-- Verify Cooper-Harvey-Kennedy dominator tree certificate over `vFn`. -/
def checkDomTree (fn : VRegFn) (domParent : NatMap BlockId) (domDepth : NatMap Nat) : Bool :=
  let okEntry :=
    (mapFind? domDepth fn.entryBlk == some 0) &&
    (mapFind? domParent fn.entryBlk == none)
  let okNodes := fn.blocks.all (fun b =>
    if b.bid == fn.entryBlk then true
    else
      match mapFind? domParent b.bid, mapFind? domDepth b.bid with
      | some p, some db =>
        match mapFind? domDepth p with
        | some dp => db == dp + 1
        | none    => false
      | _, _ => false)
  let okEdges := fn.blocks.all (fun u =>
    (vregBlockSuccs u.term).all (fun v =>
      if v == fn.entryBlk then true
      else
        match mapFind? domParent v, mapFind? domDepth v with
        | some p, some dv =>
          match mapFind? domDepth p with
          | some dp => dv == dp + 1 && dominates domParent domDepth p u.bid
          | none    => false
        | _, _ => false))
  okEntry && okNodes && okEdges

theorem dominates_entry_eq (domParent : NatMap BlockId) (domDepth : NatMap Nat) (b0 a : BlockId)
    (h0 : mapFind? domDepth b0 = some 0)
    (hDom : dominates domParent domDepth a b0 = true) :
    a = b0 := by
  unfold dominates at hDom
  rw [h0] at hDom
  cases hda : mapFind? domDepth a with
  | none => simp [hda] at hDom
  | some da =>
    simp only [hda] at hDom
    split at hDom
    · rename_i hle
      have hda0 : da = 0 := by omega
      subst hda0
      simp [walkDomUp] at hDom
      exact hDom.symm
    · contradiction

theorem dominates_pred_of_domTree (fn : VRegFn) (domParent : NatMap BlockId) (domDepth : NatMap Nat)
    (hTree : checkDomTree fn domParent domDepth = true)
    (u : VRegBlock) (hu : u ∈ fn.blocks) (v : BlockId) (hv : v ∈ vregBlockSuccs u.term)
    (defBlk : BlockId) (hDom : dominates domParent domDepth defBlk v = true) (hne : defBlk ≠ v) :
    dominates domParent domDepth defBlk u.bid = true := by
  unfold checkDomTree at hTree
  simp only [Bool.and_eq_true] at hTree
  obtain ⟨⟨hEntry, _⟩, hEdges⟩ := hTree
  simp only [beq_iff_eq] at hEntry
  by_cases hv0 : v = fn.entryBlk
  · subst hv0
    exact absurd (dominates_entry_eq domParent domDepth fn.entryBlk defBlk hEntry.1 hDom) hne
  · have hEdgeU := List.all_eq_true.mp hEdges u hu
    have hEdgeV := List.all_eq_true.mp hEdgeU v hv
    simp only [beq_false_of_ne hv0, Bool.false_eq_true, ↓reduceIte] at hEdgeV
    cases hp : mapFind? domParent v with
    | none => simp [hp] at hEdgeV
    | some p =>
      cases hdv : mapFind? domDepth v with
      | none => simp [hp, hdv] at hEdgeV
      | some dv =>
        cases hdp : mapFind? domDepth p with
        | none => simp [hp, hdv, hdp] at hEdgeV
        | some dp =>
          simp only [hp, hdv, hdp, Bool.and_eq_true, beq_iff_eq] at hEdgeV
          obtain ⟨hdvEq, hDomPU⟩ := hEdgeV
          have hDomP : dominates domParent domDepth defBlk p = true := by
            unfold dominates at hDom ⊢
            rw [hdv] at hDom
            rw [hdp]
            cases hdd : mapFind? domDepth defBlk with
            | none => simp [hdd] at hDom
            | some dd =>
              simp only [hdd] at hDom ⊢
              split at hDom <;> try contradiction
              rename_i hle
              have hlt : dd < dv := by
                by_cases heq : dd = dv
                · subst heq; simp [walkDomUp] at hDom; exact absurd hDom.symm hne
                · omega
              have hleP : dd ≤ dp := by omega
              have hsub : dv - dd = (dp - dd) + 1 := by omega
              have hwalk : walkDomUp domParent (dv - dd) v = walkDomUp domParent (dp - dd) p := by
                rw [hsub]
                simp [walkDomUp, hp]
              rw [hwalk] at hDom
              simp [hleP, hDom]
          exact dominates_trans domParent domDepth defBlk p u.bid hDomP hDomPU

/-! #### Unique Constant Definitions Map (for Dominated `pRemat`) -/

/-- Record `v ↦ some (bid, c)` strictly when `v` has a UNIQUE definition in `fn`, is NOT a
    function or block parameter, and that unique definition is `constI64 v c` in `bid`.
    Any second definition or parameter binding poisons `v` to `none` (un-rematerializable). -/
def constMapStep (bid : BlockId) (acc : NatMap (Option (BlockId × Imm64))) (ins : VRegInst) :
    NatMap (Option (BlockId × Imm64)) :=
  match ins with
  | .constI64 dst c =>
    match mapFind? acc dst with
    | none   => mapInsert acc dst (some (bid, c))
    | some _ => mapInsert acc dst none
  | _ => (vregInstDef ins).foldl (fun a v => mapInsert a v none) acc

def collectConstDefs (fn : VRegFn) : NatMap (Option (BlockId × Imm64)) :=
  let m0 := fn.params.foldl (fun m p => mapInsert m p.1 none) .empty
  fn.blocks.foldl (fun m b =>
    let m1 := b.params.foldl (fun acc v => mapInsert acc v none) m
    b.insts.foldl (constMapStep b.bid) m1) m0

@[inline] def findUniqueConst (constDefs : NatMap (Option (BlockId × Imm64))) (v : VarId) :
    Option (BlockId × Imm64) :=
  match mapFind? constDefs v with
  | some (some bc) => some bc
  | _              => none

/-! #### Checker Abstract State & Full Transfer Functions -/

structure AllocAbsState where
  eqs          : EqSet
  slots        : SlotTree
  flagEq       : FlagEq
  curGcCount   : Nat
  curExtraArgc : Nat
  framed       : Bool
  mvCount      : Option Nat
  mvMarker     : Option MvMarkerKind
  nhrInitDone  : Bool
  nhrRestored  : Bool
  seenConsts   : NatMap Imm64
  deriving DecidableEq, Repr

/-- Helper: check whether a `PhysLoc` is a currently scanned root location at `curGcCount`. -/
def isScannedRootKey (abi : TargetAbiGc) (curGcCount : Nat) (lk : Nat) : Bool :=
  (abi.rootRegs.any (fun r => (PhysLoc.reg r).toKey == lk)) ||
  (lk ≥ 3 && (lk - 3) % 4 == 0 && (lk - 3) / 4 < curGcCount)

/-- Check R4: every `ghostCallee(r)` for `r ∈ abi.rootRegs` has at least one equation in a
    scanned GC-traced location (`r` or `.gcSlot k` with `k < curGcCount`). -/
def checkR4SavedRoots (abi : TargetAbiGc) (fn : VRegFn) (curGcCount : Nat) (eqs : EqSet) : Bool :=
  abi.rootRegs.all (fun r =>
    eqHasAnyLocMatching eqs (ghostVarId fn r) (isScannedRootKey abi curGcCount))

/-- All 4 TC MV-root `PhysLoc`s (`[232, 240, 248, 256]`). -/
def tcMvLocs : List PhysLoc :=
  [.tcSlot 232, .tcSlot 240, .tcSlot 248, .tcSlot 256]

/-- All active + inactive TC extra-arg `PhysLoc`s up to `maxExtraArgc`. -/
def tcExtraLocsAux : Nat → Nat → List PhysLoc
  | 0, _ => []
  | n + 1, i => .tcSlot (512 + 8 * i) :: tcExtraLocsAux n (i + 1)

@[inline] def tcExtraLocs (maxExtra : Nat) : List PhysLoc :=
  tcExtraLocsAux maxExtra 0

/-- All `.rawSlot k` up to `maxRawSlots`. -/
def rawSlotLocsAux : Nat → Nat → List PhysLoc
  | 0, _ => []
  | n + 1, i => .rawSlot i :: rawSlotLocsAux n (i + 1)

@[inline] def rawSlotLocs (maxRaw : Nat) : List PhysLoc :=
  rawSlotLocsAux maxRaw 0

/-- Unscanned `.gcSlot k` for `curGcCount ≤ k < maxGcSlots`. -/
def unscannedGcLocsAux : Nat → Nat → List PhysLoc
  | 0, _ => []
  | n + 1, i => .gcSlot i :: unscannedGcLocsAux n (i + 1)

@[inline] def unscannedGcLocs (curGcCount maxGc : Nat) : List PhysLoc :=
  if curGcCount < maxGc then unscannedGcLocsAux (maxGc - curGcCount) curGcCount else []

/-- True iff physical location key `lk` belongs to one of the 4 user-writable moving-GC
    root regions (`gcSlot k < curGcCount`, `abi.rootRegs`, TC MV-roots `[232..256]`,
    or active TC extra-args `[512 + 8*i]` for `i < curExtraArgc`). -/
def isScannedLoc (abi : TargetAbiGc) (curGcCount curExtraArgc : Nat) : PhysLoc → Bool
  | .gcSlot k   => k < curGcCount
  | .reg r      => abi.rootRegs.contains r
  | .tcSlot off =>
    (off == 232 || off == 240 || off == 248 || off == 256) ||
    (off ≥ 512 && (off - 512) % 8 == 0 && (off - 512) / 8 < curExtraArgc)
  | _           => false

@[inline] def isScannedLocKey (abi : TargetAbiGc) (curGcCount curExtraArgc : Nat) (lk : Nat) : Bool :=
  isScannedLoc abi curGcCount curExtraArgc (PhysLoc.ofKey lk)

/-- Erase a single `(v, lk)` pair from both indices of `EqSet` with empty-node pruning
    and strictly single use of `byVar`/`byLoc` in call-by-name `whnf`. -/
def eqErasePair (e : EqSet) (v : VarId) (lk : Nat) : EqSet :=
  match e with
  | ⟨bv, bl⟩ =>
    { byVar := mapEraseInner bv v lk
    , byLoc := mapEraseInner bl lk v }

theorem eqErasePair_wf (e : EqSet) (v : VarId) (lk : Nat) (hwf : EqSet.wf e) :
    EqSet.wf (eqErasePair e v lk) := by
  cases e with
  | mk bv bl =>
    intro v' lk'
    unfold eqErasePair
    rw [mapFind?_mapEraseInner, mapFind?_mapEraseInner]
    by_cases hv : v' = v <;> by_cases hlk : lk' = lk
    · subst hv; subst hlk; simp
    · subst hv; simp [beq_false_of_ne hlk]; exact hwf v' lk'
    · subst hlk; simp [beq_false_of_ne hv]; exact hwf v' lk'
    · simp [beq_false_of_ne hv, beq_false_of_ne hlk]; exact hwf v' lk'

theorem eqHasKey_eqErasePair (e : EqSet) (v lk v' lk' : Nat) :
    eqHasKey (eqErasePair e v lk) v' lk' =
      if v' == v && lk' == lk then false else eqHasKey e v' lk' := by
  cases e with
  | mk bv bl =>
    unfold eqHasKey eqErasePair
    exact mapFind?_mapEraseInner bv v lk v' lk'

/-- Kill every `.val` equation whose physical location is NOT in the 4 scanned GC root regions
    (covers `.rawSlot`, `nonRootCalleeSaved`, `callerSaved`, unscanned `.gcSlot k >= curGcCount`,
    and inactive TC extra-arg slots). -/
def eqKillValUnscanned (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (curGcCount curExtraArgc : Nat) (e : EqSet) : EqSet :=
  (mapToList e.byLoc).foldl (fun acc kv =>
    let lk := kv.1
    if isScannedLocKey abi curGcCount curExtraArgc lk then acc
    else
      (mapKeys kv.2).foldl (fun acc2 v =>
        if effRepOf abi fn derivedSet v == .val then eqErasePair acc2 v lk
        else acc2) acc) e

/-- Kill all `.derived` variables from `EqSet` at a collecting safepoint. -/
def eqKillDerived (derivedSet : NatSet) (e : EqSet) : EqSet :=
  (mapKeys derivedSet).foldl eqKillVar e

/-- Kill every equation in `e` whose physical location is a frame stack slot
    (`.gcSlot _` or `.rawSlot _`), independent of `maxGcSlots`/`maxRawSlots`. -/
def eqKillFrameSlots (e : EqSet) : EqSet :=
  (mapToList e.byLoc).foldl (fun acc kv =>
    let lk := kv.1
    if isFrameSlotLoc (PhysLoc.ofKey lk) then eqKillLocKey acc lk else acc) e

/-- Check that `e` contains no equation referencing any `.gcSlot` or `.rawSlot`. -/
def eqHasNoFrameSlots (e : EqSet) : Bool :=
  mapAll (fun lk _ => !isFrameSlotLoc (PhysLoc.ofKey lk)) e.byLoc

/-- Update `SlotTree` for a write to `l` with target `SlotKind`. -/
@[inline] def updateSlot (abi : TargetAbiGc) (ly : FrameLayout) (slots : SlotTree)
    (l : PhysLoc) (sk : SlotKind) : SlotTree :=
  match gcSlotIdx abi ly l with
  | some idx => slotSet slots idx sk
  | none     => slots

/-- Check all 4 user-writable root regions are `.valSafe` at a collecting safepoint. -/
def checkAllFourRootRegionsSafe (abi : TargetAbiGc) (ly : FrameLayout)
    (curGcCount curExtraArgc : Nat) (slots : SlotTree) : Bool :=
  let okGc    := slotAllValSafeBelow curGcCount slots
  let rStart  := rootRegSlotStart ly
  let mvStart := tcMvSlotStart abi ly
  let exStart := tcExtraSlotStart abi ly
  let okRoots := slotAllValSafeRange rStart mvStart slots
  let okMv    := slotAllValSafeRange mvStart exStart slots
  let okExtra := slotAllValSafeRange exStart (exStart + curExtraArgc) slots
  okGc && okRoots && okMv && okExtra

/-- Clear `flagEq` if `vDst` matches either compared variable. -/
@[inline] def killFlagVar (fl : FlagEq) (vDst : VarId) : FlagEq :=
  match fl with
  | some (_, a, b) => if a == vDst || b == vDst then none else fl
  | none           => none

/-- Clear `flagEq` if any rebound block parameter matches either compared variable. -/
def killFlagVars (fl : FlagEq) (vs : List VarId) : FlagEq :=
  match fl with
  | some (_, a, b) => if vs.contains a || vs.contains b then none else fl
  | none           => none

/-- Check whether `PhysInst` is an unpaired edit or dedicated checked transition. -/
def isUnpairedPhysInst : PhysInst → Bool
  | .pMov _ _          => true
  | .pInitGcImm _ _    => true
  | .pRemat _ _ _      => true
  | .pPartialWrite _ _ => true
  | .pClobberFlags     => true
  | .pPrologue         => true
  | .pEpilogue         => true
  | .pSetGcHeader _    => true
  | .pSetExtraArgc _   => true
  | .pSetMvCount _     => true
  | .pSetMvMarker _    => true
  | .pNhrInit _ _ _    => true
  | .pNhrRestore _ _   => true
  | _                  => false

/-- Return location for result lane `j`. -/
def retLocOf (abi : TargetAbiGc) (j : Nat) : PhysLoc :=
  match abi.retRegs[j]? with
  | some r => .reg r
  | none   => .tcSlot (232 + 8 * (j - abi.retRegs.length))

/-- Argument location for argument lane `i`. -/
def argLocOf (abi : TargetAbiGc) (i : Nat) : PhysLoc :=
  match abi.argRegs[i]? with
  | some r => .reg r
  | none   => .tcSlot (512 + 8 * (i - abi.argRegs.length))

/-- Verify every `arg` at index `i` is in its ABI argument location in `eqs`. -/
def checkCallArgsAux (abi : TargetAbiGc) (eqs : EqSet) (idx : Nat) : List VarId → Bool
  | [] => true
  | a :: rest => eqHas eqs a (argLocOf abi idx) && checkCallArgsAux abi eqs (idx + 1) rest

@[inline] def checkCallArgs (abi : TargetAbiGc) (eqs : EqSet) (args : List VarId) : Bool :=
  checkCallArgsAux abi eqs 0 args

/-- Check no `PhysLoc` in `ls` is a scratch register. -/
@[inline] def noScratchOperands (abi : TargetAbiGc) (ls : List PhysLoc) : Bool :=
  ls.all (fun l => !isScratchLoc abi l)

/-- Check every source operand in `ls` is neither a scratch register nor an unframed stack slot. -/
@[inline] def pairedOperandsOk (abi : TargetAbiGc) (framed : Bool) (ls : List PhysLoc) : Bool :=
  ls.all (fun l => !isScratchLoc abi l && frameLocOk framed l)

/-- Kill all scratch register equations (`abi.scratchRegs`). -/
@[inline] def killScratch (abi : TargetAbiGc) (e : EqSet) : EqSet :=
  eqKillLocs e (abi.scratchRegs.map PhysLoc.reg)

/-- Step one unpaired edit or dedicated checked transition on `AllocAbsState`.
    Destructures `st` upfront so Lean's call-by-name kernel `whnf` never duplicates
    `{ st with ... }` projections across instruction sequences. -/
def stepUnpairedEdit (abi : TargetAbiGc) (fn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (curVBlk : BlockId) (st : AllocAbsState) (pi : PhysInst) : Option AllocAbsState :=
  match st with
  | ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩ =>
    match pi with
    | .pMov dst src =>
      if !editDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored dst || !frameLocOk framed src then none
      else
        let srcs := eqVarsAtLoc eqs src
        if srcs.isEmpty then none
        else
          let eqs1 := eqKillLoc eqs dst
          let eqs2 := srcs.foldl (fun acc v => eqAdd acc v dst) eqs1
          let sk := if srcs.all (fun v => effRepOf abi fn derivedSet v == .val) then .valSafe else .rawVal
          let slots' := updateSlot abi pFn.layout slots dst sk
          let nhrR' := if isNhrBorrowedLoc abi pFn.nhr dst then false else nhrRestored
          some ⟨eqs2, slots', flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .pInitGcImm dst c =>
      if !editDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored dst then none
      else if !isSafeImm c then none
      else
        let eqs1 := eqKillLoc eqs dst
        let slots' := updateSlot abi pFn.layout slots dst .valSafe
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr dst then false else nhrRestored
        some ⟨eqs1, slots', flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .pRemat v dst c =>
      if !editDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored dst then none
      else if v ≥ fn.ghostBase then none
      else
        match findUniqueConst constDefs v with
        | none => none
        | some (defBlk, cDef) =>
          if cDef != c then none
          else
            let domOk :=
              if defBlk == curVBlk then
                match mapFind? seenConsts v with
                | some cSeen => cSeen == c
                | none       => false
              else dominates wit.domParent wit.domDepth defBlk curVBlk
            if !domOk then none
            else
              let eqs1 := eqKillLoc eqs dst
              let eqs2 := eqAdd eqs1 v dst
              let sk := if isSafeImm c && effRepOf abi fn derivedSet v == .val then .valSafe else .rawVal
              let slots' := updateSlot abi pFn.layout slots dst sk
              let nhrR' := if isNhrBorrowedLoc abi pFn.nhr dst then false else nhrRestored
              some ⟨eqs2, slots', flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .pPartialWrite dst _ =>
      if !editDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored dst then none
      else
        let eqs1 := eqKillLoc eqs dst
        let slots' := updateSlot abi pFn.layout slots dst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr dst then false else nhrRestored
        some ⟨eqs1, slots', flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .pClobberFlags =>
      some ⟨eqs, slots, none, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pPrologue =>
      if framed || !pFn.isFramed then none
      else
        let fpVar := ghostVarId fn abi.fpReg
        if !eqHas eqs fpVar (.reg abi.fpReg) then none
        else
          let eqs0 := eqKillFrameSlots eqs
          let slots0 := slotDropRange 0 pFn.layout.maxGcSlots slots
          let eqs1 := eqAdd (eqKillLoc eqs0 .fpSave) fpVar .fpSave
          match abi.lrReg with
          | none =>
            some ⟨eqs1, slots0, flagEq, 0, curExtraArgc, true, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
          | some lr =>
            let lrVar := ghostVarId fn lr
            if !eqHas eqs lrVar (.reg lr) then none
            else
              let eqs2 := eqAdd (eqKillLoc eqs1 .lrSave) lrVar .lrSave
              some ⟨eqs2, slots0, flagEq, 0, curExtraArgc, true, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pEpilogue =>
      if !framed then none
      else
        let fpVar := ghostVarId fn abi.fpReg
        if !eqHas eqs fpVar .fpSave then none
        else
          let eqs0 := eqKillFrameSlots eqs
          let slots0 := slotDropRange 0 pFn.layout.maxGcSlots slots
          let eqs1 := eqAdd (eqKillLoc eqs0 (.reg abi.fpReg)) fpVar (.reg abi.fpReg)
          match abi.lrReg with
          | none =>
            some ⟨eqs1, slots0, flagEq, 0, curExtraArgc, false, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
          | some lr =>
            let lrVar := ghostVarId fn lr
            if !eqHas eqs lrVar .lrSave then none
            else
              let eqs2 := eqAdd (eqKillLoc eqs1 (.reg lr)) lrVar (.reg lr)
              some ⟨eqs2, slots0, flagEq, 0, curExtraArgc, false, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pSetGcHeader n =>
      if pFn.nhr.enabled then none
      else if !framed then none
      else if n ≥ 65536 || n > pFn.layout.maxGcSlots then none
      else some ⟨eqs, slots, flagEq, n, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pSetExtraArgc k =>
      if k > pFn.layout.maxExtraArgc || k > 1024 then none
      else some ⟨eqs, slots, flagEq, curGcCount, k, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pSetMvCount n =>
      if fn.abiVariant != .normalTc || pFn.abiVariant != .normalTc then none
      else some ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, some n, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .pSetMvMarker m =>
      if fn.abiVariant != .normalTc || pFn.abiVariant != .normalTc then none
      else some ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, some m, nhrInitDone, nhrRestored, seenConsts⟩
    | .pNhrInit hdr q12 q13 =>
      if !pFn.nhr.enabled || abi.arch != .x86_64 || nhrInitDone then none
      else if q12 != pFn.nhr.q12 || q13 != pFn.nhr.q13 then none
      else if hdr != nhrSentinel q12 q13 then none
      else some ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, true, false, seenConsts⟩
    | .pNhrRestore q12 q13 =>
      if !pFn.nhr.enabled || abi.arch != .x86_64 || !nhrInitDone then none
      else if q12 != pFn.nhr.q12 || q13 != pFn.nhr.q13 then none
      else
        let eqs1 := eqKillLocs eqs (nhrBorrowedRegs abi pFn.nhr |>.map PhysLoc.reg)
        some ⟨eqs1, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, true, seenConsts⟩
    | _ => none

/-- Step collecting safepoint effects on `(eqs, slots)` with upfront destructuring of `st`.
    Counted GC slots `0..curGcCount-1` require an allocated live frame (`framed = true`) so
    the runtime `rbp`-chain frame walker genuinely scans them. -/
def applyCollectingSafepoint (abi : TargetAbiGc) (fn : VRegFn) (pFn : PhysFn)
    (derivedSet : NatSet) (st : AllocAbsState) : Option AllocAbsState :=
  match st with
  | ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩ =>
    if pFn.nhr.enabled then none
    else if curGcCount > 0 && !framed then none
    else if !checkAllFourRootRegionsSafe abi pFn.layout curGcCount curExtraArgc slots then none
    else if !checkR4SavedRoots abi fn curGcCount eqs then none
    else
      let e1 := eqKillDerived derivedSet eqs
      let e2 := eqKillValUnscanned abi fn derivedSet curGcCount curExtraArgc e1
      let slots1 := slotDropRange curGcCount pFn.layout.maxGcSlots slots
      some ⟨e2, slots1, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩

theorem stepUnpairedEdit_setGcHeader_framed
    (abi : TargetAbiGc) (fn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (curVBlk : BlockId) (st st1 : AllocAbsState) (n : Nat)
    (hStep : stepUnpairedEdit abi fn pFn wit derivedSet constDefs curVBlk st (.pSetGcHeader n) = some st1)
    (_hPos : n > 0) :
    st.framed = true := by
  cases st with
  | mk eqs slots flagEq curGcCount curExtraArgc framed mvCount mvMarker nhrInitDone nhrRestored seenConsts =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    split at hStep; · cases hStep
    rename_i _ hGuard
    cases framed with
    | true => rfl
    | false =>
      exfalso; apply hGuard
      rfl

theorem applyCollectingSafepoint_framed_of_pos
    (abi : TargetAbiGc) (fn : VRegFn) (pFn : PhysFn) (derivedSet : NatSet)
    (st st1 : AllocAbsState)
    (hSafe : applyCollectingSafepoint abi fn pFn derivedSet st = some st1)
    (hPos : st.curGcCount > 0) :
    st.framed = true := by
  cases st with
  | mk eqs slots flagEq curGcCount curExtraArgc framed mvCount mvMarker nhrInitDone nhrRestored seenConsts =>
    dsimp only [applyCollectingSafepoint] at hSafe
    split at hSafe; · cases hSafe
    split at hSafe; · cases hSafe
    rename_i _ hGuard
    cases framed with
    | true => rfl
    | false =>
      exfalso; apply hGuard
      simp [hPos]

/-- Step one paired `(VRegInst, PhysInst)` lockstep instruction with upfront destructuring of `st`. -/
def stepPairedInst (abi : TargetAbiGc) (vMod : VRegMirMod) (fn : VRegFn) (pFn : PhysFn)
    (derivedSet : NatSet) (st : AllocAbsState) (vi : VRegInst) (pi : PhysInst) : Option AllocAbsState :=
  match st with
  | ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩ =>
    match vi, pi with
    | .constI64 dst c, .pConstI64 lDst c' =>
      if c != c' || !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let sk := if isSafeImm c && effRepOf abi fn derivedSet dst == .val then .valSafe else .rawVal
        let slots' := updateSlot abi pFn.layout slots lDst sk
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', mapInsert seenConsts dst c⟩
    | .copy dst src, .pCopy lDst lSrc =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lSrc] then none
      else if !eqHas eqs src lSrc then none
      else if effRepOf abi fn derivedSet dst != .derived && effRepOf abi fn derivedSet src == .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let sk := if effRepOf abi fn derivedSet dst == .val && effRepOf abi fn derivedSet src == .val
                  then .valSafe else .rawVal
        let slots' := updateSlot abi pFn.layout slots lDst sk
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .alu op dst a b, .pAlu op' lDst lA lB =>
      if op != op' || !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lA, lB] then none
      else if !eqHas eqs a lA || !eqHas eqs b lB then none
      else if effRepOf abi fn derivedSet dst == .val then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', none, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .cmp op a b, .pCmp op' lA lB =>
      if op != op' || !pairedOperandsOk abi framed [lA, lB] then none
      else if !eqHas eqs a lA || !eqHas eqs b lB then none
      else
        let e1 := killScratch abi eqs
        some ⟨e1, slots, some (op, a, b), curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .select dst cond a b, .pSelect lDst lC lA lB =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lC, lA, lB] then none
      else if !eqHas eqs cond lC || !eqHas eqs a lA || !eqHas eqs b lB then none
      else if effRepOf abi fn derivedSet dst != .derived &&
              (effRepOf abi fn derivedSet a == .derived || effRepOf abi fn derivedSet b == .derived) then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let sk := if effRepOf abi fn derivedSet dst == .val &&
                     effRepOf abi fn derivedSet a == .val &&
                     effRepOf abi fn derivedSet b == .val
                  then .valSafe else .rawVal
        let slots' := updateSlot abi pFn.layout slots lDst sk
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .addr dst base, .pAddr lDst lBase =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lBase] then none
      else if !eqHas eqs base lBase then none
      else if effRepOf abi fn derivedSet dst != .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .allocVal dst words, .pAllocVal lDst words' =>
      if words != words' || !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst then none
      else if effRepOf abi fn derivedSet dst != .val then none
      else
        match applyCollectingSafepoint abi fn pFn derivedSet
            ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩ with
        | none => none
        | some ⟨eqs1, slots1, _, gc1, ex1, fr1, mvC1, mvM1, nhrI1, nhrR1, seen1⟩ =>
          let e0 := eqKillLoc eqs1 (.reg (hpRegOf abi))
          let e1 := killScratch abi (eqKillLoc (eqKillVar e0 dst) lDst)
          let e2 := eqAdd e1 dst lDst
          let slots' := updateSlot abi pFn.layout slots1 lDst .valSafe
          some ⟨e2, slots', none, gc1, ex1, fr1, mvC1, mvM1, nhrI1, nhrR1, seen1⟩
    | .allocRawPtr dst words, .pAllocRawPtr lDst words' =>
      if words != words' || !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst then none
      else if pFn.nhr.enabled || effRepOf abi fn derivedSet dst != .derived then none
      else
        let e0 := eqKillLoc eqs (.reg (hpRegOf abi))
        let e1 := killScratch abi (eqKillLoc (eqKillVar e0 dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        some ⟨e2, slots', none, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .ptrToI64 dst src, .pPtrToI64 lDst lSrc =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lSrc] then none
      else if !eqHas eqs src lSrc || effRepOf abi fn derivedSet dst != .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .i64ToPtr dst src, .pI64ToPtr lDst lSrc =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lSrc] then none
      else if !eqHas eqs src lSrc || effRepOf abi fn derivedSet dst != .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .valBits dst src ev, .pValBits lDst lSrc =>
      if !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lSrc] then none
      else if !eqHas eqs src lSrc || effRepOf abi fn derivedSet dst == .val then none
      else if ev == .unproved && effRepOf abi fn derivedSet dst != .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let slots' := updateSlot abi pFn.layout slots lDst .rawVal
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .loadMem dst base off, .pLoadMem lDst lBase off' =>
      if off != off' || !pairedDestOkAt abi pFn.layout pFn.nhr framed nhrInitDone nhrRestored lDst || !pairedOperandsOk abi framed [lBase] then none
      else if !eqHas eqs base lBase || effRepOf abi fn derivedSet dst == .derived then none
      else
        let e1 := killScratch abi (eqKillLoc (eqKillVar eqs dst) lDst)
        let e2 := eqAdd e1 dst lDst
        let sk := if effRepOf abi fn derivedSet dst == .val then .valSafe else .rawVal
        let slots' := updateSlot abi pFn.layout slots lDst sk
        let nhrR' := if isNhrBorrowedLoc abi pFn.nhr lDst then false else nhrRestored
        some ⟨e2, slots', killFlagVar flagEq dst, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrR', seenConsts⟩
    | .storeMem base src off, .pStoreMem lBase lSrc off' =>
      if off != off' || !pairedOperandsOk abi framed [lBase, lSrc] then none
      else if !eqHas eqs base lBase || !eqHas eqs src lSrc then none
      else if effRepOf abi fn derivedSet src == .derived then none
      else
        let e1 := killScratch abi eqs
        some ⟨e1, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | .call callee args rets mayCollect, .pCall callee' argCount retCount mayCollect' =>
      if pFn.nhr.enabled then none
      else if callee != callee' || argCount != args.length || retCount != rets.length || mayCollect != mayCollect' then none
      else
        match lookupCalleeSig vMod callee with
        | none => none
        | some sig =>
          if mayCollect != sig.mayCollect then none
          else if !isAdmittedAbiVariant sig.abiVariant then none
          else if sig.paramReps.length != args.length || sig.retReps.length != rets.length then none
          else if rets.length > maxRetArity abi sig.abiVariant then none
          else
            let needExtra := if args.length > abi.argRegs.length then args.length - abi.argRegs.length else 0
            if curExtraArgc != needExtra then none
            else if !checkCallArgs abi eqs args then none
            else if !varsDistinct rets then none
            else if !sig.paramReps.all (fun k => k != .derived) then none
            else if !(sig.retReps.drop abi.retRegs.length).all (fun k => k == .val) then none
            else if !(args.zip sig.paramReps).all (fun ap => effRepOf abi fn derivedSet ap.1 == ap.2) then none
            else if !(rets.zip sig.retReps).all (fun rp => effRepOf abi fn derivedSet rp.1 == rp.2) then none
            else
              let stCur : AllocAbsState :=
                ⟨eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
              let stSafeOpt :=
                if sig.mayCollect then applyCollectingSafepoint abi fn pFn derivedSet stCur
                else
                  let mvStart := tcMvSlotStart abi pFn.layout
                  let exStart := tcExtraSlotStart abi pFn.layout
                  if slotAllValSafeRange mvStart exStart slots then some stCur else none
              match stSafeOpt with
              | none => none
              | some ⟨eqs1, slots1, _, gc1, _, fr1, _, _, nhrI1, nhrR1, seen1⟩ =>
                let clobLocs :=
                  (callerSavedRegs abi).map PhysLoc.reg ++
                  abi.heapRegs.map PhysLoc.reg ++
                  tcMvLocs ++
                  tcExtraLocs pFn.layout.maxExtraArgc
                let e1 := eqKillVars (eqKillLocs eqs1 clobLocs) rets
                let (e2, _) := rets.foldl (fun (acc : EqSet × Nat) vRet =>
                  (eqAdd acc.1 vRet (retLocOf abi acc.2), acc.2 + 1)) (e1, 0)
                let exStart := tcExtraSlotStart abi pFn.layout
                let slotsD := slotDropRange exStart (exStart + pFn.layout.maxExtraArgc) slots1
                let slots2 := tcMvLocs.foldl (fun s l => updateSlot abi pFn.layout s l .valSafe) slotsD
                some ⟨e2, slots2, none, gc1, 0, fr1, none, none, nhrI1, nhrR1, seen1⟩
    | .printI64 src, .pPrintI64 lSrc =>
      if !pairedOperandsOk abi framed [lSrc] || !eqHas eqs src lSrc then none
      else some ⟨killScratch abi eqs, slots, flagEq, curGcCount, curExtraArgc, framed, mvCount, mvMarker, nhrInitDone, nhrRestored, seenConsts⟩
    | _, _ => none

/-- Structurally recursive lockstep alignment over `(vInsts, pInsts)`. -/
def checkAlignInsts (abi : TargetAbiGc) (vMod : VRegMirMod) (fn : VRegFn) (pFn : PhysFn)
    (wit : FnAllocWitness) (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (curVBlk : BlockId) : List VRegInst → List PhysInst → AllocAbsState → Option AllocAbsState
  | [], [], st => some st
  | _ :: _, [], _ => none
  | vInsts, pi :: pRest, st =>
    if isUnpairedPhysInst pi then
      match stepUnpairedEdit abi fn pFn wit derivedSet constDefs curVBlk st pi with
      | some st' => checkAlignInsts abi vMod fn pFn wit derivedSet constDefs curVBlk vInsts pRest st'
      | none     => none
    else
      match vInsts with
      | [] => none
      | vi :: vRest =>
        match stepPairedInst abi vMod fn pFn derivedSet st vi pi with
        | some st' => checkAlignInsts abi vMod fn pFn wit derivedSet constDefs curVBlk vRest pRest st'
        | none     => none

/-- Direct in-place demanded-equation edge check (zero parameter replication blowup!):
    checks every `(v_tgt, lk) ∈ entryEqs[pTgt]` directly against `ePost` using `paramArgMap`
    and verifies exact `RepKind` agreement on every phi-edge `(param, arg)` pair. -/
def checkDirectEdgeEqs (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (vTgt : VRegBlock) (args : List VarId) (demanded : EqSet) (ePost : EqSet) : Bool :=
  if args.length != vTgt.params.length then false
  else if !(vTgt.params.zip args).all (fun pa => effRepOf abi fn derivedSet pa.1 == effRepOf abi fn derivedSet pa.2) then false
  else
    let paramMap := (vTgt.params.zip args).foldl (fun m pa => mapInsert m pa.1 pa.2) .empty
    mapAll (fun vTgtVar lm =>
      let vSrc := match mapFind? paramMap vTgtVar with
        | some a => a
        | none   => vTgtVar
      mapAll (fun lk _ => eqHasKey ePost vSrc lk) lm) demanded.byVar

/-- Check all edge entailment conditions for a CFG edge `-> pTgt` targeting `vTgt` with `args`. -/
def checkCfgEdge (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (vMap : NatMap VRegBlock) (wit : FnAllocWitness)
    (vTgtId : BlockId) (args : List VarId) (pTgtId : BlockId) (st : AllocAbsState) : Bool :=
  let ePost := killScratch abi st.eqs
  match mapFind? wit.blkMap pTgtId, mapFind? vMap vTgtId,
        mapFind? wit.entryEqs pTgtId, mapFind? wit.entrySlotState pTgtId,
        mapFind? wit.entryFlagEq pTgtId, mapFind? wit.entryGcCount pTgtId,
        mapFind? wit.entryExtraArgc pTgtId, mapFind? wit.entryFramed pTgtId with
  | some mappedV, some vTgt, some reqEqs, some reqSlots, some reqFlag,
    some reqGc, some reqExtra, some reqFramed =>
    let flagPost := killFlagVars st.flagEq vTgt.params
    let okFlag := match reqFlag with
      | none => true
      | some f => flagPost == some f
    mappedV == vTgtId &&
    checkDirectEdgeEqs abi fn derivedSet vTgt args reqEqs ePost &&
    slotLe reqSlots st.slots &&
    okFlag &&
    st.curGcCount == reqGc &&
    st.curExtraArgc == reqExtra &&
    st.framed == reqFramed &&
    st.nhrInitDone == witNhrInitDone wit pTgtId &&
    st.nhrRestored == witNhrRestored wit pTgtId
  | _, _, _, _, _, _, _, _ => false

/-- Check `ret` values are in their exact ABI return locations. -/
def checkRetValsAux (abi : TargetAbiGc) (eqs : EqSet) (idx : Nat) : List VarId → Bool
  | [] => true
  | v :: rest => eqHas eqs v (retLocOf abi idx) && checkRetValsAux abi eqs (idx + 1) rest

/-- Check all `ghostRegs` callee-saved registers are restored in `eqs`. -/
def checkGhostRegsRestored (abi : TargetAbiGc) (fn : VRegFn) (eqs : EqSet) : Bool :=
  (ghostRegs abi).all (fun r => eqHas eqs (ghostVarId fn r) (.reg r))

/-- Expected `[tc + 224]` MV frame marker for `.normalTc` multi-value returns (`|vals| >= 2`). -/
def expectedMvMarker (abi : TargetAbiGc) (isFramed : Bool) : MvMarkerKind :=
  match abi.arch, isFramed with
  | .x86_64,  false => .x64Frameless
  | .x86_64,  true  => .x64Framed
  | .aarch64, false => .a64Frameless
  | .aarch64, true  => .a64Framed

/-- Verify aligned `(VRegTerm, PhysTerm)` terminator pair. -/
def checkAlignTerm (abi : TargetAbiGc) (vMod : VRegMirMod) (fn : VRegFn) (pFn : PhysFn)
    (vMap : NatMap VRegBlock) (wit : FnAllocWitness) (derivedSet : NatSet)
    (st : AllocAbsState) : VRegTerm → PhysTerm → Bool
  | .jmp vTgt args, .pJmp pTgt =>
    checkCfgEdge abi fn derivedSet vMap wit vTgt args pTgt st
  | .br op a b vT tArgs vF fArgs, .pBr op' pT pF =>
    op == op' &&
    st.flagEq == some (op, a, b) &&
    checkCfgEdge abi fn derivedSet vMap wit vT tArgs pT st &&
    checkCfgEdge abi fn derivedSet vMap wit vF fArgs pF st
  | .ret vals, .pRet =>
    let ePost := killScratch abi st.eqs
    let mvStart := tcMvSlotStart abi pFn.layout
    let okNhr := !pFn.nhr.enabled || (st.nhrInitDone && st.nhrRestored)
    let okRetReps := vals.length == fn.retReps.length &&
      (vals.zip fn.retReps).all (fun vr => effRepOf abi fn derivedSet vr.1 == vr.2)
    let okMvProto :=
      match fn.abiVariant with
      | .noTc => false
      | .rawMv =>
        vals.length ≤ abi.retRegs.length &&
        st.mvCount == none && st.mvMarker == none
      | .normalTc =>
        vals.length ≤ maxRetArity abi .normalTc &&
        if vals.length ≤ 1 then
          st.mvMarker == some .zero
        else
          st.mvCount == some vals.length &&
          st.mvMarker == some (expectedMvMarker abi pFn.isFramed)
    !st.framed &&
    st.curExtraArgc == 0 &&
    slotAllValSafeRange mvStart (mvStart + 4) st.slots &&
    checkGhostRegsRestored abi fn ePost &&
    checkRetValsAux abi ePost 0 vals &&
    okRetReps && okMvProto && okNhr
  | .tailcall callee args, .pTailcall callee' argCount =>
    let ePost := killScratch abi st.eqs
    let mvStart := tcMvSlotStart abi pFn.layout
    let okNhr := !pFn.nhr.enabled || (st.nhrInitDone && st.nhrRestored)
    if callee != callee' || argCount != args.length || pFn.nhr.enabled then false
    else
      match lookupCalleeSig vMod callee with
      | none => false
      | some sig =>
        let needExtra := if args.length > abi.argRegs.length then args.length - abi.argRegs.length else 0
        !st.framed &&
        isAdmittedAbiVariant sig.abiVariant &&
        sig.abiVariant == fn.abiVariant &&
        sig.paramReps.length == args.length &&
        sig.retReps == fn.retReps &&
        st.curExtraArgc == needExtra &&
        slotAllValSafeRange mvStart (mvStart + 4) st.slots &&
        checkGhostRegsRestored abi fn ePost &&
        checkCallArgs abi ePost args &&
        (args.zip sig.paramReps).all (fun ap => effRepOf abi fn derivedSet ap.1 == ap.2) &&
        okNhr
  | .trap tk optPay, .pTrap tk' optPLoc =>
    if pFn.nhr.enabled then false
    else if tk != tk' then false
    else
      let ePost := killScratch abi st.eqs
      match optPay, optPLoc with
      | none, none => true
      | some v, some l =>
        !isScratchLoc abi l &&
        frameLocOk st.framed l &&
        effRepOf abi fn derivedSet v == trapPayloadRep tk &&
        eqHas ePost v l
      | _, _ => false
  | _, _ => false

/-- Verify a physical stuttering block (`0` VReg steps, strictly decreasing `physRank`). -/
def checkStutterBlock (abi : TargetAbiGc) (fn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (vBlkId : BlockId) (pBlk : PhysBlock) (st0 : AllocAbsState) : Bool :=
  let stEndOpt := pBlk.insts.foldl (fun acc pi =>
    match acc with
    | none => none
    | some st =>
      if isUnpairedPhysInst pi then
        stepUnpairedEdit abi fn pFn wit derivedSet constDefs vBlkId st pi
      else none) (some st0)
  match stEndOpt, pBlk.term with
  | some stEnd, .pJmp pTgt =>
    let ePost := killScratch abi stEnd.eqs
    match mapFind? wit.blkMap pTgt, mapFind? wit.physRank pBlk.bid, mapFind? wit.physRank pTgt,
          mapFind? wit.entryEqs pTgt, mapFind? wit.entrySlotState pTgt,
          mapFind? wit.entryFlagEq pTgt, mapFind? wit.entryGcCount pTgt,
          mapFind? wit.entryExtraArgc pTgt, mapFind? wit.entryFramed pTgt with
    | some vTgtId, some rCur, some rNext, some reqEqs, some reqSlots,
      some reqFlag, some reqGc, some reqExtra, some reqFramed =>
      let okFlag := match reqFlag with
        | none => true
        | some f => stEnd.flagEq == some f
      vTgtId == vBlkId &&
      rNext < rCur &&
      eqSubset reqEqs ePost &&
      slotLe reqSlots stEnd.slots &&
      okFlag &&
      stEnd.curGcCount == reqGc &&
      stEnd.curExtraArgc == reqExtra &&
      stEnd.framed == reqFramed &&
      stEnd.nhrInitDone == witNhrInitDone wit pTgt &&
      stEnd.nhrRestored == witNhrRestored wit pTgt
    | _, _, _, _, _, _, _, _, _ => false
  | _, _ => false

/-- Build deterministic entry equations `E0` from function params and `ghostRegs`. -/
def buildEntryEqs (abi : TargetAbiGc) (fn : VRegFn) : EqSet :=
  let (eParams, _) := fn.params.foldl (fun (acc : EqSet × Nat) p =>
    (eqAdd acc.1 p.1 (argLocOf abi acc.2), acc.2 + 1)) (eqEmpty, 0)
  (ghostRegs abi).foldl (fun e r => eqAdd e (ghostVarId fn r) (.reg r)) eParams

/-- Upfront check: no equation in `eqs` may reference any scratch register (`AM21b`). -/
def eqHasNoScratch (abi : TargetAbiGc) (e : EqSet) : Bool :=
  abi.scratchRegs.all (fun r => (mapFind? e.byLoc (PhysLoc.reg r).toKey).isNone)

/-- Upfront check on every physical block's entry witness (`checkEqSetWf`, no scratch regs,
    exact `SlotTree` size `M_slots`, valid `curGcCount`/`curExtraArgc`, and frame-lifetime
    discipline on unframed blocks). -/
def checkWitnessUpfront (abi : TargetAbiGc) (pFn : PhysFn) (wit : FnAllocWitness) : Bool :=
  let mSlots := totalGcSlots abi pFn.layout
  pFn.blocks.all (fun pb =>
    match mapFind? wit.entryEqs pb.bid, mapFind? wit.entrySlotState pb.bid,
          mapFind? wit.entryGcCount pb.bid, mapFind? wit.entryExtraArgc pb.bid,
          mapFind? wit.entryFramed pb.bid with
    | some eqs, some slots, some gcC, some exC, some fr =>
      checkEqSetWf eqs &&
      eqHasNoScratch abi eqs &&
      slotSize slots == mSlots &&
      gcC ≤ pFn.layout.maxGcSlots && gcC < 65536 &&
      exC ≤ pFn.layout.maxExtraArgc && exC ≤ 1024 &&
      (fr || (gcC == 0 && eqHasNoFrameSlots eqs))
    | _, _, _, _, _ => false)

/-- Check bidirectional pure-leaf-only `nhrMode` restrictions on `vFn` (`AM19`). -/
def checkNhrPureLeaf (vFn : VRegFn) (pFn : PhysFn) : Bool :=
  if !pFn.nhr.enabled then true
  else
    vFn.blocks.all (fun b =>
      b.insts.all (fun ins =>
        match ins with
        | .call _ _ _ _    => false
        | .allocVal _ _    => false
        | .allocRawPtr _ _ => false
        | _                => true) &&
      match b.term with
      | .trap _ _      => false
      | .tailcall _ _  => false
      | _              => true)

/-- Verify one function pair `(vFn, pFn)` under `abi` and `wit`. -/
def checkAllocFn (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn)
    (wit : FnAllocWitness) : Bool :=
  if vFn.name != pFn.name then false
  else if vFn.abiVariant != pFn.abiVariant || !isAdmittedAbiVariant vFn.abiVariant then false
  else if vFn.isFramed != pFn.isFramed then false
  else if !isValidFrameLayout pFn.layout || !isValidNhrConfig abi pFn.nhr then false
  else if vFn.retReps.length > maxRetArity abi vFn.abiVariant then false
  else if !varsDistinct (vFn.params.map Prod.fst) then false
  else if !varsDistinct (vFn.blocks.map VRegBlock.bid) then false
  else if !varsDistinct (pFn.blocks.map PhysBlock.bid) then false
  else if !vFn.blocks.all (fun b => varsDistinct b.params) then false
  else if !checkRealVarsBelowGhost vFn then false
  else if !checkNhrPureLeaf vFn pFn then false
  else
    let derivedSet := computeDerivedSet vFn
    if !vFn.params.all (fun p => effRepOf abi vFn derivedSet p.1 == p.2) then false
    else if !checkDerivedEscapes vFn derivedSet then false
    else if !checkDerivedLiveness vMod vFn derivedSet then false
    else if !checkDomTree vFn wit.domParent wit.domDepth then false
    else if !checkWitnessUpfront abi pFn wit then false
    else
      let vMap := vregBlockMap vFn
      let pMap := physBlockMap pFn
      let constDefs := collectConstDefs vFn
      let entryExtra :=
        if vFn.params.length > abi.argRegs.length then vFn.params.length - abi.argRegs.length else 0
      if entryExtra > pFn.layout.maxExtraArgc then false
      else if (mapFind? pMap pFn.entryBlk).isNone then false
      else if !pFn.blocks.all (fun pb =>
        match pb.term with
        | .pJmp t => (mapFind? pMap t).isSome
        | .pBr _ t f => (mapFind? pMap t).isSome && (mapFind? pMap f).isSome
        | _ => true) then false
      else
        -- Mandatory Function-Entry Base Case (`b0`) + Deterministic Entry `SlotTree` (`AM22`):
        let e0 := buildEntryEqs abi vFn
        let expectedEntrySlots := deriveEntrySlotTree abi pFn.layout vFn.params
        let okEntry :=
          match mapFind? wit.blkMap pFn.entryBlk, mapFind? wit.entryEqs pFn.entryBlk,
                mapFind? wit.entrySlotState pFn.entryBlk, mapFind? wit.entryFlagEq pFn.entryBlk,
                mapFind? wit.entryGcCount pFn.entryBlk, mapFind? wit.entryExtraArgc pFn.entryBlk,
                mapFind? wit.entryFramed pFn.entryBlk with
          | some vB0, some reqE0, some reqS0, some reqF0, some reqGc0, some reqEx0, some reqFr0 =>
            vB0 == vFn.entryBlk &&
            !setContains wit.stutterBlks pFn.entryBlk &&
            eqSubset reqE0 e0 &&
            slotEq reqS0 expectedEntrySlots &&
            reqF0.isNone &&
            reqGc0 == 0 &&
            reqEx0 == entryExtra &&
            reqFr0 == false &&
            witNhrInitDone wit pFn.entryBlk == false &&
            witNhrRestored wit pFn.entryBlk == false
          | _, _, _, _, _, _, _ => false
        if !okEntry then false
        else
          -- Verify every physical block in `pFn.blocks`:
          pFn.blocks.all (fun pBlk =>
            match mapFind? wit.blkMap pBlk.bid,
                  mapFind? wit.entryEqs pBlk.bid, mapFind? wit.entrySlotState pBlk.bid,
                  mapFind? wit.entryFlagEq pBlk.bid, mapFind? wit.entryGcCount pBlk.bid,
                  mapFind? wit.entryExtraArgc pBlk.bid, mapFind? wit.entryFramed pBlk.bid with
            | some vBlkId, some reqEqs, some reqSlots, some reqFlag,
              some reqGc, some reqExtra, some reqFramed =>
              let st0 : AllocAbsState := {
                eqs          := reqEqs
                slots        := reqSlots
                flagEq       := reqFlag
                curGcCount   := reqGc
                curExtraArgc := reqExtra
                framed       := reqFramed
                mvCount      := none
                mvMarker     := none
                nhrInitDone  := witNhrInitDone wit pBlk.bid
                nhrRestored  := witNhrRestored wit pBlk.bid
                seenConsts   := .empty
              }
              if setContains wit.stutterBlks pBlk.bid then
                checkStutterBlock abi vFn pFn wit derivedSet constDefs vBlkId pBlk st0
              else
                match mapFind? vMap vBlkId with
                | none => false
                | some vBlk =>
                  match checkAlignInsts abi vMod vFn pFn wit derivedSet constDefs vBlkId vBlk.insts pBlk.insts st0 with
                  | none => false
                  | some stMid =>
                    checkAlignTerm abi vMod vFn pFn vMap wit derivedSet stMid vBlk.term pBlk.term
            | _, _, _, _, _, _, _ => false)

/-- Top-level standalone register allocation validator over `(VRegMirMod, PhysMirMod, TargetAbiGc, AllocWitness)`. -/
def checkAllocMod (vMod : VRegMirMod) (pMod : PhysMirMod) (abi : TargetAbiGc)
    (wit : AllocWitness) : Bool :=
  if !isValidTargetAbi abi then false
  else if vMod.fns.length != pMod.fns.length then false
  else
    (vMod.fns.zip pMod.fns).all (fun vp =>
      match wit.fnWitnesses.find? (fun w => w.1 == vp.1.name) with
      | none => false
      | some (_, fnWit) => checkAllocFn abi vMod vp.1 vp.2 fnWit)

/-! ### 7. Moving-GC Operational Semantics (`VRegMirMod` & `PhysMirMod`) -/

/-- Runtime values distinguishing GC-traced heap objects, safe immediates, untraced raw words,
    untagged derived pointers/bits, and uninitialized slots (scanning `.uninit`/`.rawWord`/
    `.rawPtr`/`.derivedBits` in `physGcStep` triggers `.ub`). -/
inductive RtVal where
  | fixnum      (n : Imm64)
  | nilVal
  | heapObj     (addr : Nat)
  | rawWord     (n : Imm64)
  | rawPtr      (addr : Nat)
  | derivedBits (addr : Nat)
  | uninit
  deriving DecidableEq, Repr

@[inline] def isGcSafeVal : RtVal → Bool
  | .fixnum _  => true
  | .nilVal    => true
  | .heapObj _ => true
  | _          => false

@[inline] def immToRtVal (c : Imm64) : RtVal :=
  if c == 7 then .nilVal
  else if c.emod 8 == 0 then .fixnum c
  else .rawWord c

theorem isGcSafeVal_immToRtVal (c : Imm64) (h : isSafeImm c = true) :
    isGcSafeVal (immToRtVal c) = true := by
  unfold isSafeImm at h
  unfold immToRtVal
  cases h7 : (c == 7)
  · simp only [h7, Bool.or_false] at h
    simp only [Bool.false_eq_true, ↓reduceIte, h, isGcSafeVal]
  · simp only [↓reduceIte, isGcSafeVal]

/-- Arbitrary bijective moving-GC heap relocation `ρ : Nat ≃ Nat`. -/
structure GcReloc where
  fn        : Nat → Nat
  inv       : Nat → Nat
  left_inv  : ∀ x, inv (fn x) = x
  right_inv : ∀ y, fn (inv y) = y

theorem GcReloc.inj (ρ : GcReloc) {a b : Nat} (h : ρ.fn a = ρ.fn b) : a = b := by
  have := congrArg ρ.inv h
  simpa [ρ.left_inv] using this

def relocId : GcReloc :=
  { fn := fun x => x, inv := fun x => x, left_inv := fun _ => rfl, right_inv := fun _ => rfl }

def relocComp (ρ2 ρ1 : GcReloc) : GcReloc :=
  { fn := fun x => ρ2.fn (ρ1.fn x)
  , inv := fun y => ρ1.inv (ρ2.inv y)
  , left_inv := fun x => by simp [ρ2.left_inv, ρ1.left_inv]
  , right_inv := fun y => by simp [ρ1.right_inv, ρ2.right_inv] }

/-- Relocate a GC-traced `.val` value under `ρ`. Non-heap values are untouched. -/
def relocVal (ρ : GcReloc) : RtVal → RtVal
  | .heapObj a => .heapObj (ρ.fn a)
  | v          => v

/-- Relocate both GC-traced and `.derived` values under `ρ` (valid only between safepoints). -/
def relocDerived (ρ : GcReloc) : RtVal → RtVal
  | .heapObj a     => .heapObj (ρ.fn a)
  | .rawPtr a      => .rawPtr (ρ.fn a)
  | .derivedBits a => .derivedBits (ρ.fn a)
  | v              => v

theorem relocVal_id (v : RtVal) : relocVal relocId v = v := by
  cases v <;> rfl

theorem relocVal_comp (ρ2 ρ1 : GcReloc) (v : RtVal) :
    relocVal ρ2 (relocVal ρ1 v) = relocVal (relocComp ρ2 ρ1) v := by
  cases v <;> rfl

theorem relocDerived_id (v : RtVal) : relocDerived relocId v = v := by
  cases v <;> rfl

theorem isGcSafeVal_relocVal (ρ : GcReloc) (v : RtVal) :
    isGcSafeVal (relocVal ρ v) = isGcSafeVal v := by
  cases v <;> rfl

/-- Non-pointer scalar value (`.fixnum`, `.nilVal`, or `.rawWord`); invariant under all `ρ`. -/
@[inline] def isRawScalarVal : RtVal → Bool
  | .fixnum _  => true
  | .nilVal    => true
  | .rawWord _ => true
  | _          => false

/-- Representation-indexed value relation under cumulative relocation bijection `ρ`. -/
def valRel (ρ : GcReloc) : RepKind → RtVal → RtVal → Prop
  | .val,     vV, vP => vP = relocVal ρ vV ∧ isGcSafeVal vV = true
  | .raw,     vV, vP => vP = vV ∧ isRawScalarVal vV = true
  | .derived, vV, vP => vP = relocDerived ρ vV

def valMatchesRep : RepKind → RtVal → Prop
  | .val,     v => isGcSafeVal v = true
  | .raw,     v => isRawScalarVal v = true
  | .derived, _ => True

theorem valRel_implies_matches (ρ : GcReloc) (k : RepKind) (vV vP : RtVal)
    (h : valRel ρ k vV vP) : valMatchesRep k vV := by
  cases k <;> simp [valRel, valMatchesRep] at h ⊢
  · exact h.2
  · exact h.2

theorem valRel_eq_relocDerived (ρ : GcReloc) (k : RepKind) (vV vP : RtVal)
    (h : valRel ρ k vV vP) : vP = relocDerived ρ vV := by
  cases k with
  | val =>
    obtain ⟨h1, hsafe⟩ := h
    rw [h1]
    cases vV <;> simp only [isGcSafeVal] at hsafe <;> first | contradiction | rfl
  | raw =>
    obtain ⟨h1, hraw⟩ := h
    rw [h1]
    cases vV <;> simp only [isRawScalarVal] at hraw <;> first | contradiction | rfl
  | derived => exact h

/-- Heap state with bump allocator pointer `hp`, limit `hl`, and word-addressed heap memory. -/
structure HeapState where
  hp  : Nat
  hl  : Nat
  mem : Nat → Nat → RtVal

def relocHeap (ρs : GcReloc) (h : HeapState) : HeapState :=
  { hp := h.hp, hl := h.hl, mem := fun a off => relocVal ρs (h.mem (ρs.inv a) off) }

def heapStateRel (ρ : GcReloc) (hV hP : HeapState) : Prop :=
  hP.hp = hV.hp ∧ hP.hl = hV.hl ∧
  ∀ a off, hP.mem (ρ.fn a) off = relocVal ρ (hV.mem a off)

theorem heapStateRel_id (h : HeapState) : heapStateRel relocId h h := by
  refine ⟨rfl, rfl, fun a off => ?_⟩
  exact (relocVal_id (h.mem a off)).symm

theorem heapStateRel_reloc (ρ ρs : GcReloc) (hV hP : HeapState)
    (hRel : heapStateRel ρ hV hP) :
    heapStateRel (relocComp ρs ρ) hV (relocHeap ρs hP) := by
  obtain ⟨hhp, hhl, hmem⟩ := hRel
  refine ⟨hhp, hhl, fun a off => ?_⟩
  simp only [relocHeap, relocComp, ρs.left_inv, hmem a off, relocVal_comp]

def applyAlu : AluOp → Imm64 → Imm64 → Imm64
  | .add,    x, y => x + y
  | .sub,    x, y => x - y
  | .mul,    x, y => x * y
  | .bitAnd, x, y => Int.ofNat (x.toNat &&& y.toNat)
  | .bitOr,  x, y => Int.ofNat (x.toNat ||| y.toNat)
  | .bitXor, x, y => Int.ofNat (x.toNat ^^^ y.toNat)
  | .shl,    x, y => Int.ofNat (x.toNat <<< (y.toNat % 64))
  | .shr,    x, y => Int.ofNat (x.toNat >>> (y.toNat % 64))

def rtValToI64? : RtVal → Option Imm64
  | .fixnum n  => some n
  | .nilVal    => some 7
  | .rawWord n => some n
  | _          => none

def evalAlu (op : AluOp) (va vb : RtVal) : Option RtVal :=
  match rtValToI64? va, rtValToI64? vb with
  | some x, some y => some (.rawWord (applyAlu op x y))
  | _, _           => none

def evalCmp (op : CmpOp) (va vb : RtVal) : Option Bool :=
  match rtValToI64? va, rtValToI64? vb with
  | some x, some y =>
    match op with
    | .eq => some (x == y)
    | .ne => some (x != y)
    | .lt => some (decide (x < y))
    | .le => some (decide (x ≤ y))
    | .gt => some (decide (y < x))
    | .ge => some (decide (y ≤ x))
  | _, _ =>
    match op, va, vb with
    | .eq, .heapObj a, .heapObj b         => some (a == b)
    | .ne, .heapObj a, .heapObj b         => some (a != b)
    | .eq, .rawPtr a, .rawPtr b           => some (a == b)
    | .ne, .rawPtr a, .rawPtr b           => some (a != b)
    | .eq, .derivedBits a, .derivedBits b => some (a == b)
    | .ne, .derivedBits a, .derivedBits b => some (a != b)
    | _, _, _                             => none

def rtValIsTruthy : RtVal → Option Bool
  | .fixnum n  => some (n != 0)
  | .nilVal    => some false
  | .heapObj _ => some true
  | .rawWord n => some (n != 0)
  | _          => none

def rtValToAddr? : RtVal → Option Nat
  | .heapObj a => some a
  | .rawPtr a  => some a
  | _          => none

def evalValBits (ev : ValBitsEvidence) (v : RtVal) : Option RtVal :=
  match ev, v with
  | .unproved, .heapObj a     => some (.derivedBits a)
  | .unproved, .fixnum n      => some (.rawWord n)
  | .unproved, .nilVal        => some (.rawWord 7)
  | .unproved, .rawWord n     => some (.rawWord n)
  | .tagCheckedNonPtr, .fixnum n  => some (.rawWord n)
  | .tagCheckedNonPtr, .nilVal    => some (.rawWord 7)
  | .tagCheckedNonPtr, .rawWord n => some (.rawWord n)
  | .knownFixnumKind, .fixnum n   => some (.rawWord n)
  | .knownFixnumKind, .nilVal     => some (.rawWord 7)
  | .knownFixnumKind, .rawWord n  => some (.rawWord n)
  | _, _ => none

def evalValBitsPhys (v : RtVal) : Option RtVal :=
  match v with
  | .heapObj a => some (.derivedBits a)
  | .fixnum n  => some (.rawWord n)
  | .nilVal    => some (.rawWord 7)
  | .rawWord n => some (.rawWord n)
  | _          => none

theorem rtValToI64?_relocVal (ρ : GcReloc) (v : RtVal) :
    rtValToI64? (relocVal ρ v) = rtValToI64? v := by
  cases v <;> rfl

theorem rtValToI64?_relocDerived (ρ : GcReloc) (v : RtVal) :
    rtValToI64? (relocDerived ρ v) = rtValToI64? v := by
  cases v <;> rfl

theorem rtValIsTruthy_relocVal (ρ : GcReloc) (v : RtVal) :
    rtValIsTruthy (relocVal ρ v) = rtValIsTruthy v := by
  cases v <;> rfl

theorem rtValIsTruthy_relocDerived (ρ : GcReloc) (v : RtVal) :
    rtValIsTruthy (relocDerived ρ v) = rtValIsTruthy v := by
  cases v <;> rfl

theorem evalCmp_reloc (ρ : GcReloc) (op : CmpOp) (ka kb : RepKind)
    (va va' vb vb' : RtVal)
    (ha : valRel ρ ka va va') (hb : valRel ρ kb vb vb') :
    evalCmp op va' vb' = evalCmp op va vb := by
  have h1 : va' = relocDerived ρ va := valRel_eq_relocDerived ρ ka va va' ha
  have h2 : vb' = relocDerived ρ vb := valRel_eq_relocDerived ρ kb vb vb' hb
  subst h1; subst h2
  have hEqNat : ∀ a b : Nat, (ρ.fn a == ρ.fn b) = (a == b) := fun a b =>
    Bool.eq_iff_iff.mpr (by simp only [beq_iff_eq]; exact ⟨fun h => ρ.inj h, fun h => by rw [h]⟩)
  have hNeNat : ∀ a b : Nat, (ρ.fn a != ρ.fn b) = (a != b) := fun a b =>
    Bool.eq_iff_iff.mpr (by simp only [bne_iff_ne]; exact ⟨fun h heq => h (by rw [heq]), fun h heq => h (ρ.inj heq)⟩)
  cases va <;> cases vb <;>
    first
    | rfl
    | (cases op <;> simp only [evalCmp, rtValToI64?, relocDerived, hEqNat, hNeNat])

/-- Moving-GC schedule supplying an arbitrary bijective relocation `ρ_k` at each safepoint `k`. -/
abbrev GcSched := Nat → GcReloc

/-- Abstract callee oracle parameterized by callee name, argument values, and heap state. -/
structure CallOracle where
  stepCall : FnName → List RtVal → HeapState → Option (List RtVal × HeapState × List Imm64)

/-- A well-behaved moving-GC callee oracle commutes with any heap relocation bijection `ρ`
    on well-typed arguments and returns well-typed results. -/
def CallOracle.relocEquiv (vMod : VRegMirMod) (oracle : CallOracle) : Prop :=
  ∀ (callee : FnName) (sig : FnSig) (ρ : GcReloc)
    (vArgs pArgs : List RtVal) (vHeap pHeap : HeapState)
    (vRets : List RtVal) (vHeap' : HeapState) (ioEvs : List Imm64),
    lookupCalleeSig vMod callee = some sig →
    vArgs.length = sig.paramReps.length →
    pArgs.length = sig.paramReps.length →
    (∀ (i : Nat) (k : RepKind) (vA pA : RtVal),
      sig.paramReps[i]? = some k → vArgs[i]? = some vA → pArgs[i]? = some pA →
      valRel ρ k vA pA) →
    heapStateRel ρ vHeap pHeap →
    oracle.stepCall callee vArgs vHeap = some (vRets, vHeap', ioEvs) →
    ∃ pRets pHeap',
      oracle.stepCall callee pArgs pHeap = some (pRets, pHeap', ioEvs) ∧
      vRets.length = sig.retReps.length ∧
      pRets.length = sig.retReps.length ∧
      (∀ (j : Nat) (k : RepKind) (vR pR : RtVal),
        sig.retReps[j]? = some k → vRets[j]? = some vR → pRets[j]? = some pR →
        valRel ρ k vR pR) ∧
      heapStateRel ρ vHeap' pHeap'

/-- Concrete `VReg` execution state. -/
structure VRegState where
  env   : VarId → Option RtVal
  heap  : HeapState
  io    : List Imm64
  gcIdx : Nat

/-- Concrete `Phys` execution state modeling physical locations, TC words `216`/`224`
    (`mvCount`/`mvMarker`), and NHR save slots (`nhrSavedR12`/`nhrSavedR13`). -/
structure PhysState where
  loc          : PhysLoc → RtVal
  flags        : Option Bool
  curGcCount   : Nat
  curExtraArgc : Nat
  framed       : Bool
  mvCount      : Option Nat
  mvMarker     : Option MvMarkerKind
  nhrSavedR12  : Option RtVal
  nhrSavedR13  : Option RtVal
  heap         : HeapState
  io           : List Imm64
  gcIdx        : Nat

/-- Moving-GC step on `PhysState` scanning all 4 user-writable root regions:
    1. Counted GC stack slots `0 ≤ k < curGcCount` STRICTLY when `pSt.framed = true`
       (when `pSt.framed = false`, the runtime `rbp`-chain frame walker scans ZERO slots in this frame),
    2. Root registers `abi.rootRegs`,
    3. All 4 TC MV-root slots `[232, 240, 248, 256]`,
    4. Active TC extra-args `0 ≤ i < curExtraArgc` (`[512 + 8*i]`).
    Returns `none` (stepping to `.ub`) if ANY scanned word is not GC-safe!
    Relocates ONLY scanned root regions and heap, leaving untraced/unscanned slots untouched. -/
def physGcStep (abi : TargetAbiGc) (ρs : GcReloc) (pSt : PhysState) : Option PhysState :=
  let scannedGcCount := if pSt.framed then pSt.curGcCount else 0
  let okGc    := (List.range scannedGcCount).all (fun k => isGcSafeVal (pSt.loc (.gcSlot k)))
  let okRoots := abi.rootRegs.all (fun r => isGcSafeVal (pSt.loc (.reg r)))
  let okMv    := tcMvLocs.all (fun l => isGcSafeVal (pSt.loc l))
  let okExtra := (List.range pSt.curExtraArgc).all (fun i => isGcSafeVal (pSt.loc (.tcSlot (512 + 8 * i))))
  if okGc && okRoots && okMv && okExtra then
    some { pSt with
      loc   := fun l => if isScannedLoc abi scannedGcCount pSt.curExtraArgc l
                        then relocVal ρs (pSt.loc l) else pSt.loc l
      heap  := relocHeap ρs pSt.heap
      gcIdx := pSt.gcIdx + 1 }
  else none

/-- Operational faithfulness to the runtime `rbp`-chain frame walker (`xa_air_rt_w1_sys_gc_b.aln`):
    when `pSt.framed = false`, `physGcStep` scans ZERO counted `.gcSlot` slots in this frame. -/
theorem physGcStep_unframed_skips_gcSlots (abi : TargetAbiGc) (ρs : GcReloc)
    (pSt pSt' : PhysState) (k : Nat)
    (hUnfr : pSt.framed = false)
    (hStep : physGcStep abi ρs pSt = some pSt') :
    pSt'.loc (.gcSlot k) = pSt.loc (.gcSlot k) := by
  unfold physGcStep at hStep
  simp only [hUnfr, Bool.false_eq_true, ↓reduceIte] at hStep
  split at hStep <;> cases hStep
  simp [isScannedLoc]

inductive EvalOutcome where
  | ret       (vals : List RtVal) (heap : HeapState) (gcIdx : Nat) (io : List Imm64)
  | tailcall  (callee : FnName) (args : List RtVal) (heap : HeapState) (gcIdx : Nat) (io : List Imm64)
  | trap      (tk : TrapKind) (payload : Option RtVal) (heap : HeapState) (gcIdx : Nat) (io : List Imm64)
  | outOfFuel (io : List Imm64)
  | ub

@[inline] def outcomeIo : EvalOutcome → List Imm64
  | .ret _ _ _ io        => io
  | .tailcall _ _ _ _ io => io
  | .trap _ _ _ _ io     => io
  | .outOfFuel io        => io
  | .ub                  => []

def evalVRegInst (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) (st : VRegState) : VRegInst → Option VRegState
  | .constI64 dst c =>
    let v := immToRtVal c
    if effRepOf abi fn derivedSet dst == .val && !isGcSafeVal v then none
    else some { st with env := fun x => if x == dst then some v else st.env x }
  | .copy dst src =>
    match st.env src with
    | none => none
    | some v =>
      if effRepOf abi fn derivedSet dst == .val && !isGcSafeVal v then none
      else if effRepOf abi fn derivedSet dst == .raw && effRepOf abi fn derivedSet src != .raw then none
      else some { st with env := fun x => if x == dst then some v else st.env x }
  | .alu op dst a b =>
    if effRepOf abi fn derivedSet dst == .val then none
    else
      match st.env a, st.env b with
      | some va, some vb =>
        match evalAlu op va vb with
        | some res => some { st with env := fun x => if x == dst then some res else st.env x }
        | none     => none
      | _, _ => none
  | .cmp op a b =>
    match st.env a, st.env b with
    | some va, some vb =>
      match evalCmp op va vb with
      | some _ => some st
      | none   => none
    | _, _ => none
  | .select dst cond a b =>
    match st.env cond, st.env a, st.env b with
    | some vc, some va, some vb =>
      match rtValIsTruthy vc with
      | none => none
      | some bt =>
        let res := if bt then va else vb
        if effRepOf abi fn derivedSet dst == .val && !isGcSafeVal res then none
        else if effRepOf abi fn derivedSet dst == .raw &&
                (effRepOf abi fn derivedSet a != .raw || effRepOf abi fn derivedSet b != .raw) then none
        else some { st with env := fun x => if x == dst then some res else st.env x }
    | _, _, _ => none
  | .addr dst base =>
    match st.env base with
    | some (.heapObj a) =>
      some { st with env := fun x => if x == dst then some (.rawPtr a) else st.env x }
    | _ => none
  | .allocVal dst words =>
    let addr := st.heap.hp
    let h' : HeapState := { st.heap with hp := st.heap.hp + words + 1 }
    some { st with
      env   := fun x => if x == dst then some (.heapObj addr) else st.env x
      heap  := h'
      gcIdx := st.gcIdx + 1 }
  | .allocRawPtr dst words =>
    let addr := st.heap.hp
    let h' : HeapState := { st.heap with hp := st.heap.hp + words + 1 }
    some { st with
      env  := fun x => if x == dst then some (.rawPtr addr) else st.env x
      heap := h' }
  | .ptrToI64 dst src =>
    match st.env src with
    | some (.rawPtr a) =>
      some { st with env := fun x => if x == dst then some (.derivedBits a) else st.env x }
    | _ => none
  | .i64ToPtr dst src =>
    match st.env src with
    | some (.derivedBits a) =>
      some { st with env := fun x => if x == dst then some (.rawPtr a) else st.env x }
    | some (.rawPtr a) =>
      some { st with env := fun x => if x == dst then some (.rawPtr a) else st.env x }
    | _ => none
  | .valBits dst src ev =>
    match st.env src with
    | none => none
    | some v =>
      match evalValBits ev v with
      | some res => some { st with env := fun x => if x == dst then some res else st.env x }
      | none     => none
  | .loadMem dst base off =>
    match st.env base with
    | none => none
    | some vb =>
      match rtValToAddr? vb with
      | none => none
      | some a =>
        let res := st.heap.mem a off
        if effRepOf abi fn derivedSet dst == .val && !isGcSafeVal res then none
        else if effRepOf abi fn derivedSet dst == .raw && (rtValToI64? res).isNone then none
        else some { st with env := fun x => if x == dst then some res else st.env x }
  | .storeMem base src off =>
    match st.env base, st.env src with
    | some vb, some vs =>
      match rtValToAddr? vb with
      | none => none
      | some a =>
        let h' : HeapState := { st.heap with
          mem := fun a' o' => if a' == a && o' == off then vs else st.heap.mem a' o' }
        some { st with heap := h' }
    | _, _ => none
  | .call callee args rets mayCollect =>
    let argValsOpt := args.mapM st.env
    match argValsOpt with
    | none => none
    | some argVals =>
      match oracle.stepCall callee argVals st.heap with
      | none => none
      | some (retVals, h', ioEvs) =>
        if retVals.length != rets.length then none
        else
          let env' := (rets.zip retVals).foldl (fun f rv =>
            fun x => if x == rv.1 then some rv.2 else f x) st.env
          some { st with
            env   := env'
            heap  := h'
            io    := st.io ++ ioEvs
            gcIdx := if mayCollect then st.gcIdx + 1 else st.gcIdx }
  | .printI64 src =>
    match st.env src with
    | none => none
    | some v =>
      match rtValToI64? v with
      | some n => some { st with io := st.io ++ [n] }
      | none   => none

def evalVRegInsts (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) : List VRegInst → VRegState → Option VRegState
  | [], st => some st
  | ins :: rest, st =>
    match evalVRegInst abi fn derivedSet oracle st ins with
    | some st' => evalVRegInsts abi fn derivedSet oracle rest st'
    | none     => none

def bindEdgeParams (params : List VarId) (argVals : List RtVal)
    (env : VarId → Option RtVal) : VarId → Option RtVal :=
  (params.zip argVals).foldl (fun f pv => fun x => if x == pv.1 then some pv.2 else f x) env

def evalVRegBlk (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (vMap : NatMap VRegBlock) (oracle : CallOracle) :
    Nat → BlockId → VRegState → EvalOutcome
  | 0, _, st => .outOfFuel st.io
  | fuel + 1, bid, st =>
    match mapFind? vMap bid with
    | none => .ub
    | some blk =>
      match evalVRegInsts abi fn derivedSet oracle blk.insts st with
      | none => .ub
      | some st1 =>
        match blk.term with
        | .jmp tgt args =>
          match mapFind? vMap tgt, args.mapM st1.env with
          | some tBlk, some argVals =>
            if argVals.length != tBlk.params.length then .ub
            else
              let st2 := { st1 with env := bindEdgeParams tBlk.params argVals st1.env }
              evalVRegBlk abi fn derivedSet vMap oracle fuel tgt st2
          | _, _ => .ub
        | .br op a b tBlk tArgs fBlk fArgs =>
          match st1.env a, st1.env b with
          | some va, some vb =>
            match evalCmp op va vb with
            | none => .ub
            | some cond =>
              let (tgt, args) := if cond then (tBlk, tArgs) else (fBlk, fArgs)
              match mapFind? vMap tgt, args.mapM st1.env with
              | some tb, some argVals =>
                if argVals.length != tb.params.length then .ub
                else
                  let st2 := { st1 with env := bindEdgeParams tb.params argVals st1.env }
                  evalVRegBlk abi fn derivedSet vMap oracle fuel tgt st2
              | _, _ => .ub
          | _, _ => .ub
        | .ret vals =>
          match vals.mapM st1.env with
          | some vs => .ret vs st1.heap st1.gcIdx st1.io
          | none    => .ub
        | .tailcall callee args =>
          match args.mapM st1.env with
          | some vs => .tailcall callee vs st1.heap st1.gcIdx st1.io
          | none    => .ub
        | .trap tk optPay =>
          match optPay with
          | none => .trap tk none st1.heap st1.gcIdx st1.io
          | some v =>
            match st1.env v with
            | some pv => .trap tk (some pv) st1.heap st1.gcIdx st1.io
            | none    => .ub

@[inline] def locWrite (f : PhysLoc → RtVal) (dst : PhysLoc) (v : RtVal) : PhysLoc → RtVal :=
  fun l => if l == dst then v else f l

/-- Reset every frame stack slot (`.gcSlot _` and `.rawSlot _`) to `.uninit` on frame
    allocation (`.pPrologue`) and teardown (`.pEpilogue`). -/
@[inline] def clearFrameSlots (f : PhysLoc → RtVal) : PhysLoc → RtVal :=
  fun l => if isFrameSlotLoc l then .uninit else f l

/-- Checked physical location read: reading a frame stack slot (`.gcSlot _` or `.rawSlot _`)
    when `!framed` triggers `.ub` (`none`), grounding frame-lifetime discipline (`rbp`-relative
    stack access without an active frame) in the operational semantics. -/
@[inline] def physReadLoc (framed : Bool) (f : PhysLoc → RtVal) (src : PhysLoc) : Option RtVal :=
  if !frameLocOk framed src then none
  else some (f src)

/-- Checked physical location write: writing a protected TC slot (`!tcSlotWriteInBounds`) or
    a frame stack slot (`.gcSlot _` or `.rawSlot _`) when `!framed` triggers `.ub` (`none`),
    grounding `AM20a`/`AM20b` and frame-lifetime discipline in the operational semantics. -/
@[inline] def physWriteLoc (ly : FrameLayout) (framed : Bool) (f : PhysLoc → RtVal)
    (dst : PhysLoc) (v : RtVal) : Option (PhysLoc → RtVal) :=
  if isProtectedTcLoc ly dst || !frameLocOk framed dst then none
  else some (locWrite f dst v)

theorem physReadLoc_unframed_frameSlot_none (f : PhysLoc → RtVal) (l : PhysLoc)
    (hFrame : isFrameSlotLoc l = true) :
    physReadLoc false f l = none := by
  simp [physReadLoc, frameLocOk, hFrame]

theorem physWriteLoc_unframed_frameSlot_none (ly : FrameLayout) (f : PhysLoc → RtVal)
    (l : PhysLoc) (v : RtVal) (hFrame : isFrameSlotLoc l = true) :
    physWriteLoc ly false f l v = none := by
  simp [physWriteLoc, frameLocOk, hFrame]

/-- Check that pinned allocator registers (`r12`/`r13` on x86-64, `x26`/`x27` on AArch64) match
    `st.heap.hp` and `st.heap.hl`, grounding `AM21` and NHR save/restore in operational semantics. -/
@[inline] def heapRegsMatch (abi : TargetAbiGc) (st : PhysState) : Bool :=
  st.loc (.reg (hpRegOf abi)) == .rawWord (Int.ofNat st.heap.hp) &&
  st.loc (.reg (hlRegOf abi)) == .rawWord (Int.ofNat st.heap.hl)

def evalPhysInst (abi : TargetAbiGc) (pFn : PhysFn) (oracle : CallOracle) (sched : GcSched)
    (st : PhysState) : PhysInst → Option PhysState
  -- Unpaired edits & dedicated transitions:
  | .pMov dst src =>
    match physReadLoc st.framed st.loc src with
    | none => none
    | some vSrc =>
      match physWriteLoc pFn.layout st.framed st.loc dst vSrc with
      | some l' => some { st with loc := l' }
      | none    => none
  | .pInitGcImm dst c =>
    match physWriteLoc pFn.layout st.framed st.loc dst (immToRtVal c) with
    | some l' => some { st with loc := l' }
    | none    => none
  | .pRemat _ dst c =>
    match physWriteLoc pFn.layout st.framed st.loc dst (immToRtVal c) with
    | some l' => some { st with loc := l' }
    | none    => none
  | .pPartialWrite dst c =>
    match physWriteLoc pFn.layout st.framed st.loc dst (.rawWord c) with
    | some l' => some { st with loc := l' }
    | none    => none
  | .pClobberFlags =>
    some { st with flags := none }
  | .pPrologue =>
    if st.framed then none
    else
      let l0 := clearFrameSlots st.loc
      let l1 := locWrite l0 .fpSave (l0 (.reg abi.fpReg))
      let l2 := match abi.lrReg with
        | none => l1
        | some lr => locWrite l1 .lrSave (l1 (.reg lr))
      some { st with loc := l2, curGcCount := 0, framed := true }
  | .pEpilogue =>
    if !st.framed then none
    else
      let l1 := locWrite st.loc (.reg abi.fpReg) (st.loc .fpSave)
      let l2 := match abi.lrReg with
        | none => l1
        | some lr => locWrite l1 (.reg lr) (l1 .lrSave)
      let l3 := clearFrameSlots l2
      some { st with loc := l3, curGcCount := 0, framed := false }
  | .pSetGcHeader n =>
    if !st.framed then none
    else some { st with curGcCount := n }
  | .pSetExtraArgc k =>
    some { st with curExtraArgc := k }
  | .pSetMvCount n =>
    some { st with mvCount := some n }
  | .pSetMvMarker m =>
    some { st with mvMarker := some m }
  | .pNhrInit _ q12 q13 =>
    let s12 := if q12 > 0 then some (st.loc (.reg 12)) else st.nhrSavedR12
    let s13 := if q13 > 0 then some (st.loc (.reg 13)) else st.nhrSavedR13
    some { st with nhrSavedR12 := s12, nhrSavedR13 := s13 }
  | .pNhrRestore q12 q13 =>
    let l1Opt :=
      if q12 > 0 then
        match st.nhrSavedR12 with
        | some v => some (locWrite st.loc (.reg 12) v)
        | none   => none
      else some st.loc
    match l1Opt with
    | none => none
    | some l1 =>
      let l2Opt :=
        if q13 > 0 then
          match st.nhrSavedR13 with
          | some v => some (locWrite l1 (.reg 13) v)
          | none   => none
        else some l1
      match l2Opt with
      | none => none
      | some l2 => some { st with loc := l2 }
  -- Paired instructions:
  | .pConstI64 dst c =>
    match physWriteLoc pFn.layout st.framed st.loc dst (immToRtVal c) with
    | some l' => some { st with loc := l' }
    | none    => none
  | .pCopy dst src =>
    match physReadLoc st.framed st.loc src with
    | none => none
    | some vSrc =>
      match physWriteLoc pFn.layout st.framed st.loc dst vSrc with
      | some l' => some { st with loc := l' }
      | none    => none
  | .pAlu op dst a b =>
    match physReadLoc st.framed st.loc a, physReadLoc st.framed st.loc b with
    | some va, some vb =>
      match evalAlu op va vb with
      | some res =>
        match physWriteLoc pFn.layout st.framed st.loc dst res with
        | some l' => some { st with loc := l', flags := none }
        | none    => none
      | none     => none
    | _, _ => none
  | .pCmp op a b =>
    match physReadLoc st.framed st.loc a, physReadLoc st.framed st.loc b with
    | some va, some vb =>
      match evalCmp op va vb with
      | some bres => some { st with flags := some bres }
      | none      => none
    | _, _ => none
  | .pSelect dst cond a b =>
    match physReadLoc st.framed st.loc cond, physReadLoc st.framed st.loc a, physReadLoc st.framed st.loc b with
    | some vc, some va, some vb =>
      match rtValIsTruthy vc with
      | some true  =>
        match physWriteLoc pFn.layout st.framed st.loc dst va with
        | some l' => some { st with loc := l' }
        | none    => none
      | some false =>
        match physWriteLoc pFn.layout st.framed st.loc dst vb with
        | some l' => some { st with loc := l' }
        | none    => none
      | none       => none
    | _, _, _ => none
  | .pAddr dst base =>
    match physReadLoc st.framed st.loc base with
    | some (.heapObj a) =>
      match physWriteLoc pFn.layout st.framed st.loc dst (.rawPtr a) with
      | some l' => some { st with loc := l' }
      | none    => none
    | _                 => none
  | .pAllocVal dst words =>
    if !heapRegsMatch abi st then none
    else
      match physGcStep abi (sched st.gcIdx) st with
      | none => none
      | some st1 =>
        let addr := st1.heap.hp
        let pAddr := (List.range (st.gcIdx + 1)).foldl (fun a k => (sched k).fn a) addr
        let h' : HeapState := { st1.heap with hp := st1.heap.hp + words + 1 }
        let lHp := locWrite st1.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat h'.hp))
        match physWriteLoc pFn.layout st1.framed lHp dst (.heapObj pAddr) with
        | some l' => some { st1 with loc := l', heap := h', flags := none }
        | none    => none
  | .pAllocRawPtr dst words =>
    if !heapRegsMatch abi st then none
    else
      let addr := st.heap.hp
      let pAddr := (List.range st.gcIdx).foldl (fun a k => (sched k).fn a) addr
      let h' : HeapState := { st.heap with hp := st.heap.hp + words + 1 }
      let lHp := locWrite st.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat h'.hp))
      match physWriteLoc pFn.layout st.framed lHp dst (.rawPtr pAddr) with
      | some l' => some { st with loc := l', heap := h', flags := none }
      | none    => none
  | .pPtrToI64 dst src =>
    match physReadLoc st.framed st.loc src with
    | some (.rawPtr a) =>
      match physWriteLoc pFn.layout st.framed st.loc dst (.derivedBits a) with
      | some l' => some { st with loc := l' }
      | none    => none
    | _                => none
  | .pI64ToPtr dst src =>
    match physReadLoc st.framed st.loc src with
    | some (.derivedBits a) =>
      match physWriteLoc pFn.layout st.framed st.loc dst (.rawPtr a) with
      | some l' => some { st with loc := l' }
      | none    => none
    | some (.rawPtr a)      =>
      match physWriteLoc pFn.layout st.framed st.loc dst (.rawPtr a) with
      | some l' => some { st with loc := l' }
      | none    => none
    | _                     => none
  | .pValBits dst src =>
    match physReadLoc st.framed st.loc src with
    | none => none
    | some vSrc =>
      match evalValBitsPhys vSrc with
      | some res =>
        match physWriteLoc pFn.layout st.framed st.loc dst res with
        | some l' => some { st with loc := l' }
        | none    => none
      | none     => none
  | .pLoadMem dst base off =>
    match physReadLoc st.framed st.loc base with
    | none => none
    | some vBase =>
      match rtValToAddr? vBase with
      | none   => none
      | some a =>
        match physWriteLoc pFn.layout st.framed st.loc dst (st.heap.mem a off) with
        | some l' => some { st with loc := l' }
        | none    => none
  | .pStoreMem base src off =>
    match physReadLoc st.framed st.loc base, physReadLoc st.framed st.loc src with
    | some vBase, some vSrc =>
      match rtValToAddr? vBase with
      | none => none
      | some a =>
        let h' : HeapState := { st.heap with
          mem := fun a' o' => if a' == a && o' == off then vSrc else st.heap.mem a' o' }
        some { st with heap := h' }
    | _, _ => none
  | .pCall callee argCount retCount mayCollect =>
    if !heapRegsMatch abi st then none
    else
      let rawArgs := (List.range argCount).map (fun i => st.loc (argLocOf abi i))
      let st1Opt := if mayCollect then physGcStep abi (sched st.gcIdx) st else some st
      match st1Opt with
      | none => none
      | some st1 =>
        let argVals := if mayCollect then rawArgs.map (relocVal (sched st.gcIdx)) else rawArgs
        match oracle.stepCall callee argVals st1.heap with
        | none => none
        | some (retVals, h', ioEvs) =>
          if retVals.length != retCount then none
          else
            let clobLocs :=
              (callerSavedRegs abi).map PhysLoc.reg ++
              tcExtraLocs pFn.layout.maxExtraArgc
            let l1 := clobLocs.foldl (fun f l => locWrite f l .uninit) st1.loc
            let l2 := tcMvLocs.foldl (fun f l => locWrite f l .nilVal) l1
            let (l3, _) := retVals.foldl (fun (acc : (PhysLoc → RtVal) × Nat) rv =>
              (locWrite acc.1 (retLocOf abi acc.2) rv, acc.2 + 1)) (l2, 0)
            let l4 := locWrite (locWrite l3 (.reg (hpRegOf abi)) (.rawWord (Int.ofNat h'.hp)))
                               (.reg (hlRegOf abi)) (.rawWord (Int.ofNat h'.hl))
            some { st1 with
              loc          := l4
              flags        := none
              curExtraArgc := 0
              mvCount      := none
              mvMarker     := none
              heap         := h'
              io           := st1.io ++ ioEvs }
  | .pPrintI64 src =>
    match physReadLoc st.framed st.loc src with
    | none => none
    | some vSrc =>
      match rtValToI64? vSrc with
      | some n => some { st with io := st.io ++ [n] }
      | none   => none

theorem evalPhysInst_prologue_resets_frame (abi : TargetAbiGc) (pFn : PhysFn)
    (oracle : CallOracle) (sched : GcSched) (st st' : PhysState)
    (hStep : evalPhysInst abi pFn oracle sched st .pPrologue = some st') :
    st'.framed = true ∧ st'.curGcCount = 0 ∧
    ∀ l, isFrameSlotLoc l = true → st'.loc l = .uninit := by
  dsimp only [evalPhysInst] at hStep
  split at hStep; · cases hStep
  cases hStep
  refine ⟨rfl, rfl, fun l hFr => ?_⟩
  have hNeFp : l ≠ .fpSave := by intro h; subst h; cases hFr
  have hNeLr : l ≠ .lrSave := by intro h; subst h; cases hFr
  cases hLr : abi.lrReg with
  | none =>
    simp [locWrite, beq_false_of_ne hNeFp, clearFrameSlots, hFr]
  | some lr =>
    simp [locWrite, beq_false_of_ne hNeFp, beq_false_of_ne hNeLr, clearFrameSlots, hFr]

theorem evalPhysInst_epilogue_resets_frame (abi : TargetAbiGc) (pFn : PhysFn)
    (oracle : CallOracle) (sched : GcSched) (st st' : PhysState)
    (hStep : evalPhysInst abi pFn oracle sched st .pEpilogue = some st') :
    st'.framed = false ∧ st'.curGcCount = 0 ∧
    ∀ l, isFrameSlotLoc l = true → st'.loc l = .uninit := by
  dsimp only [evalPhysInst] at hStep
  split at hStep; · cases hStep
  cases hStep
  refine ⟨rfl, rfl, fun l hFr => ?_⟩
  simp [clearFrameSlots, hFr]

def evalPhysInsts (abi : TargetAbiGc) (pFn : PhysFn) (oracle : CallOracle) (sched : GcSched) :
    List PhysInst → PhysState → Option PhysState
  | [], st => some st
  | ins :: rest, st =>
    match evalPhysInst abi pFn oracle sched st ins with
    | some st' => evalPhysInsts abi pFn oracle sched rest st'
    | none     => none

@[inline] def checkPhysMvProto (abi : TargetAbiGc) (pFn : PhysFn) (retCount : Nat) (st : PhysState) : Bool :=
  match pFn.abiVariant with
  | .noTc => false
  | .rawMv =>
    retCount ≤ abi.retRegs.length &&
    st.mvCount == none && st.mvMarker == none
  | .normalTc =>
    retCount ≤ maxRetArity abi .normalTc &&
    if retCount ≤ 1 then
      st.mvMarker == some .zero
    else
      st.mvCount == some retCount &&
      st.mvMarker == some (expectedMvMarker abi pFn.isFramed)

def evalPhysBlk (abi : TargetAbiGc) (pFn : PhysFn) (retCount : Nat)
    (pMap : NatMap PhysBlock) (oracle : CallOracle) (sched : GcSched) :
    Nat → BlockId → PhysState → EvalOutcome
  | 0, _, st => .outOfFuel st.io
  | fuel + 1, bid, st =>
    match mapFind? pMap bid with
    | none => .ub
    | some blk =>
      match evalPhysInsts abi pFn oracle sched blk.insts st with
      | none => .ub
      | some st1 =>
        match blk.term with
        | .pJmp tgt =>
          evalPhysBlk abi pFn retCount pMap oracle sched fuel tgt st1
        | .pBr _ tBlk fBlk =>
          match st1.flags with
          | some true  => evalPhysBlk abi pFn retCount pMap oracle sched fuel tBlk st1
          | some false => evalPhysBlk abi pFn retCount pMap oracle sched fuel fBlk st1
          | none       => .ub
        | .pRet =>
          if st1.framed || st1.curExtraArgc != 0 || !heapRegsMatch abi st1 || !checkPhysMvProto abi pFn retCount st1 then .ub
          else
            let vs := (List.range retCount).map (fun j => st1.loc (retLocOf abi j))
            .ret vs st1.heap st1.gcIdx st1.io
        | .pTailcall callee argCount =>
          if st1.framed || !heapRegsMatch abi st1 then .ub
          else
            let vs := (List.range argCount).map (fun i => st1.loc (argLocOf abi i))
            .tailcall callee vs st1.heap st1.gcIdx st1.io
        | .pTrap tk optLoc =>
          match optLoc with
          | none   => .trap tk none st1.heap st1.gcIdx st1.io
          | some l =>
            match physReadLoc st1.framed st1.loc l with
            | some v => .trap tk (some v) st1.heap st1.gcIdx st1.io
            | none   => .ub

/-- Cumulative moving-GC bijection after `k` collections under schedule `sched`. -/
def cumReloc (sched : GcSched) : Nat → GcReloc
  | 0     => relocId
  | k + 1 => relocComp (sched k) (cumReloc sched k)

theorem cumReloc_fn_eq_foldl (sched : GcSched) (k a : Nat) :
    (cumReloc sched k).fn a = (List.range k).foldl (fun x i => (sched i).fn x) a := by
  induction k with
  | zero => rfl
  | succ n ih =>
    rw [List.range_succ, List.foldl_append, List.foldl_cons, List.foldl_nil]
    simp only [cumReloc, relocComp, ih]

/-- Initial `VRegState` at function entry `vFn.entryBlk`. -/
def initVRegState (abi : TargetAbiGc) (vFn : VRegFn) (args : List RtVal)
    (callerCs : RegId → RtVal) (h0 : HeapState) : VRegState :=
  let envParams := (vFn.params.zip args).foldl
    (fun f pa => fun x => if x == pa.1.1 then some pa.2 else f x) (fun _ => none)
  let envAll := (ghostRegs abi).foldl
    (fun f r => fun x => if x == ghostVarId vFn r then some (callerCs r) else f x) envParams
  { env := envAll, heap := h0, io := [], gcIdx := 0 }

/-- Initial `PhysState` at function entry `pFn.entryBlk`. -/
def initPhysState (abi : TargetAbiGc) (vFn : VRegFn) (args : List RtVal)
    (callerCs : RegId → RtVal) (h0 : HeapState) : PhysState :=
  let l0 : PhysLoc → RtVal := fun _ => .uninit
  let l1 := tcMvLocs.foldl (fun f l => locWrite f l .nilVal) l0
  let l2 := (ghostRegs abi).foldl (fun f r => locWrite f (.reg r) (callerCs r)) l1
  let (l3, _) := args.foldl (fun (acc : (PhysLoc → RtVal) × Nat) a =>
    (locWrite acc.1 (argLocOf abi acc.2) a, acc.2 + 1)) (l2, 0)
  let l4 := locWrite (locWrite l3 (.reg (hpRegOf abi)) (.rawWord (Int.ofNat h0.hp)))
                     (.reg (hlRegOf abi)) (.rawWord (Int.ofNat h0.hl))
  let entryExtra := if vFn.params.length > abi.argRegs.length then vFn.params.length - abi.argRegs.length else 0
  { loc          := l4
  , flags        := none
  , curGcCount   := 0
  , curExtraArgc := entryExtra
  , framed       := false
  , mvCount      := none
  , mvMarker     := none
  , nhrSavedR12  := none
  , nhrSavedR13  := none
  , heap         := h0
  , io           := []
  , gcIdx        := 0 }

/-! ### 8. `EqSat`, `AllocEquivTwoWay` & Proved `checkAllocMod_sound` -/

/-- Outcome equivalence under moving-GC schedule `sched`: exact final GC index (`gcV = gcP`),
    exact relocated final heap (`heapStateRel (cumReloc sched gcV) hV hP`, implying `hp`/`hl`
    and full memory agreement and directly matching `CallOracle.relocEquiv`), identical I/O,
    and per-lane representation-matched return, tailcall, and trap payloads under
    `cumReloc sched gcV`. -/
def OutcomeRel (vMod : VRegMirMod) (sched : GcSched) (retReps : List RepKind) :
    EvalOutcome → EvalOutcome → Prop
  | .ret vs hV gcV ioV, .ret ps hP gcP ioP =>
    gcV = gcP ∧ heapStateRel (cumReloc sched gcV) hV hP ∧ ioP = ioV ∧
    vs.length = retReps.length ∧ ps.length = retReps.length ∧
    ∀ (j : Nat) (k : RepKind) (vR pR : RtVal),
      retReps[j]? = some k → vs[j]? = some vR → ps[j]? = some pR →
      valRel (cumReloc sched gcV) k vR pR
  | .tailcall c1 as1 hV gcV ioV, .tailcall c2 as2 hP gcP ioP =>
    c1 = c2 ∧ gcV = gcP ∧ heapStateRel (cumReloc sched gcV) hV hP ∧ ioP = ioV ∧
    ∃ sig, lookupCalleeSig vMod c1 = some sig ∧
      as1.length = sig.paramReps.length ∧ as2.length = sig.paramReps.length ∧
      ∀ (i : Nat) (k : RepKind) (vA pA : RtVal),
        sig.paramReps[i]? = some k → as1[i]? = some vA → as2[i]? = some pA →
        valRel (cumReloc sched gcV) k vA pA
  | .trap tk1 p1 hV gcV ioV, .trap tk2 p2 hP gcP ioP =>
    tk1 = tk2 ∧ gcV = gcP ∧ heapStateRel (cumReloc sched gcV) hV hP ∧ ioP = ioV ∧
    match p1, p2 with
    | none, none => True
    | some v1, some v2 => valRel (cumReloc sched gcV) (trapPayloadRep tk1) v1 v2
    | _, _ => False
  | _, _ => False

/-- Entry arguments and caller callee-saved registers satisfy the entry ABI contract. -/
def EntryInputsValid (abi : TargetAbiGc) (vFn : VRegFn) (args : List RtVal)
    (callerCs : RegId → RtVal) : Prop :=
  args.length = vFn.params.length ∧
  (∀ (i : Nat) (p : VarId × RepKind) (vA : RtVal),
    vFn.params[i]? = some p → args[i]? = some vA → valMatchesRep p.2 vA) ∧
  (∀ r, r ∈ ghostRegs abi →
    if abi.rootRegs.contains r then isGcSafeVal (callerCs r) = true
    else isRawScalarVal (callerCs r) = true)

/-- Maximum physical stuttering rank in `wit`. -/
def maxPhysRank (wit : FnAllocWitness) : Nat :=
  (mapToList wit.physRank).foldl (fun m kv => max m kv.2) 0

/-- Full two-way relocation-aware semantic equivalence between `VRegMirMod` and `PhysMirMod`
    across all legal moving-GC schedules `sched`, relocating callee oracles `oracle`, and
    valid entry inputs (forward termination, backward termination, zero GC `.ub`, and exact
    I/O trace-prefix preservation on diverging/out-of-fuel runs). -/
def AllocEquivTwoWay (vMod : VRegMirMod) (pMod : PhysMirMod) (abi : TargetAbiGc) : Prop :=
  vMod.fns.length = pMod.fns.length ∧
  ∀ (idx : Nat) (vFn : VRegFn) (pFn : PhysFn),
    vMod.fns[idx]? = some vFn →
    pMod.fns[idx]? = some pFn →
    let derivedSet := computeDerivedSet vFn
    let vMap := vregBlockMap vFn
    let pMap := physBlockMap pFn
    ∃ rMax : Nat,
      ∀ (oracle : CallOracle) (sched : GcSched) (args : List RtVal)
        (callerCs : RegId → RtVal) (h0 : HeapState),
        CallOracle.relocEquiv vMod oracle →
        EntryInputsValid abi vFn args callerCs →
        let vSt0 := initVRegState abi vFn args callerCs h0
        let pSt0 := initPhysState abi vFn args callerCs h0
        -- (1) Forward termination + zero GC `.ub` + finite I/O trace-prefix preservation:
        (∀ vFuel : Nat,
          let oV := evalVRegBlk abi vFn derivedSet vMap oracle vFuel vFn.entryBlk vSt0
          oV ≠ .ub →
            match oV with
            | .outOfFuel ioV =>
              ∃ pFuel ≤ (rMax + 1) * vFuel,
                let oP := evalPhysBlk abi pFn vFn.retReps.length pMap oracle sched pFuel pFn.entryBlk pSt0
                oP ≠ .ub ∧ ioV <+: outcomeIo oP
            | _ =>
              let oP := evalPhysBlk abi pFn vFn.retReps.length pMap oracle sched ((rMax + 1) * vFuel) pFn.entryBlk pSt0
              oP ≠ .ub ∧ OutcomeRel vMod sched vFn.retReps oV oP) ∧
        -- (2) Backward termination + zero GC `.ub` + finite I/O trace-prefix preservation:
        (∀ pFuel : Nat,
          let oV := evalVRegBlk abi vFn derivedSet vMap oracle pFuel vFn.entryBlk vSt0
          let oP := evalPhysBlk abi pFn vFn.retReps.length pMap oracle sched pFuel pFn.entryBlk pSt0
          oV ≠ .ub →
            oP ≠ .ub ∧
            (match oP with
             | .outOfFuel ioP => ioP <+: outcomeIo oV
             | _              => OutcomeRel vMod sched vFn.retReps oV oP))

/-! #### 8.1 Helper Lemmas for `EqSat` & Soundness -/

private theorem foldl_mapInsert_mem {α : Type} (key : α → Nat) (bs : List α) (m : NatMap α)
    (k : Nat) (b : α)
    (hFind : mapFind? (bs.foldl (fun acc x => mapInsert acc (key x) x) m) k = some b) :
    (b ∈ bs ∧ key b = k) ∨ mapFind? m k = some b := by
  induction bs generalizing m with
  | nil => right; exact hFind
  | cons x xs ih =>
    simp only [List.foldl_cons] at hFind
    rcases ih (mapInsert m (key x) x) hFind with ⟨hIn, hKey⟩ | hInM
    · left; exact ⟨List.mem_cons_of_mem _ hIn, hKey⟩
    · rw [mapFind?_mapInsert] at hInM
      by_cases hkx : k = key x
      · subst hkx
        simp only [beq_self_eq_true, ↓reduceIte, Option.some.injEq] at hInM
        subst hInM
        left; exact ⟨List.mem_cons_self, rfl⟩
      · simp only [beq_false_of_ne hkx, Bool.false_eq_true, ↓reduceIte] at hInM
        right; exact hInM

private theorem vregBlockMap_mem (vFn : VRegFn) (bid : BlockId) (blk : VRegBlock)
    (h : mapFind? (vregBlockMap vFn) bid = some blk) :
    blk ∈ vFn.blocks ∧ blk.bid = bid := by
  rcases foldl_mapInsert_mem VRegBlock.bid vFn.blocks .empty bid blk h with hOk | hEmp
  · exact hOk
  · simp [mapFind?] at hEmp

private theorem physBlockMap_mem (pFn : PhysFn) (bid : BlockId) (blk : PhysBlock)
    (h : mapFind? (physBlockMap pFn) bid = some blk) :
    blk ∈ pFn.blocks ∧ blk.bid = bid := by
  rcases foldl_mapInsert_mem PhysBlock.bid pFn.blocks .empty bid blk h with hOk | hEmp
  · exact hOk
  · simp [mapFind?] at hEmp

private theorem eqKillDerived_wf (derivedSet : NatSet) (e : EqSet) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillDerived derivedSet e) := by
  unfold eqKillDerived
  exact eqKillVars_wf e (mapKeys derivedSet) hwf

private theorem eqKillDerived_sound (derivedSet : NatSet) (e : EqSet) (v : VarId) (l : PhysLoc)
    (hHas : eqHas (eqKillDerived derivedSet e) v l = true) :
    eqHas e v l = true ∧ setContains derivedSet v = false := by
  have hFold : ∀ (vs : List VarId) (acc : EqSet),
      eqHas (vs.foldl eqKillVar acc) v l = true → eqHas acc v l = true ∧ v ∉ vs := by
    intro vs
    induction vs with
    | nil => intro acc h; exact ⟨h, by simp⟩
    | cons v0 rest ih =>
      intro acc h
      simp only [List.foldl_cons] at h
      obtain ⟨h1, hNot⟩ := ih (eqKillVar acc v0) h
      unfold eqHas at h1
      rw [eqHasKey_eqKillVar] at h1
      by_cases hv : v = v0
      · subst hv; simp at h1
      · simp only [beq_false_of_ne hv, Bool.false_eq_true, ↓reduceIte] at h1
        exact ⟨h1, by simp [hv, hNot]⟩
  obtain ⟨hIn, hNot⟩ := hFold (mapKeys derivedSet) e hHas
  refine ⟨hIn, ?_⟩
  unfold setContains
  cases hc : (mapFind? derivedSet v).isSome
  · rfl
  · exact absurd ((mapKeys_mem_iff derivedSet v).mpr hc) hNot

private theorem eqKillValUnscanned_inner_wf (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (lk : Nat) (vs : List VarId) (e : EqSet) (hwf : EqSet.wf e) :
    EqSet.wf (vs.foldl (fun acc2 v =>
      if effRepOf abi fn derivedSet v == .val then eqErasePair acc2 v lk else acc2) e) := by
  induction vs generalizing e with
  | nil => exact hwf
  | cons v0 rest ih =>
    simp only [List.foldl_cons]
    apply ih
    split
    · exact eqErasePair_wf e v0 lk hwf
    · exact hwf

private theorem eqKillValUnscanned_inner_sound (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (lk : Nat) (vs : List VarId) (e : EqSet) (v : VarId) (lk' : Nat)
    (hHas : eqHasKey (vs.foldl (fun acc2 u =>
      if effRepOf abi fn derivedSet u == .val then eqErasePair acc2 u lk else acc2) e) v lk' = true) :
    eqHasKey e v lk' = true ∧ (lk' = lk → v ∈ vs → effRepOf abi fn derivedSet v ≠ .val) := by
  induction vs generalizing e with
  | nil => exact ⟨hHas, fun _ h => by simp at h⟩
  | cons v0 rest ih =>
    simp only [List.foldl_cons] at hHas
    obtain ⟨h1, hRest⟩ := ih _ hHas
    by_cases hRep0 : (effRepOf abi fn derivedSet v0 == .val) = true
    · simp only [hRep0, ↓reduceIte] at h1
      rw [eqHasKey_eqErasePair] at h1
      by_cases hEq : v = v0 ∧ lk' = lk
      · obtain ⟨rfl, rfl⟩ := hEq; simp at h1
      · have hCond : (v == v0 && lk' == lk) = false := by
          by_cases hv : v = v0
          · subst hv
            have hne : lk' ≠ lk := fun hl => hEq ⟨rfl, hl⟩
            simp [beq_false_of_ne hne]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at h1
        refine ⟨h1, fun hlk hMem => ?_⟩
        rcases List.mem_cons.mp hMem with rfl | hTail
        · exact absurd ⟨rfl, hlk⟩ hEq
        · exact hRest hlk hTail
    · simp only [hRep0, Bool.false_eq_true, ↓reduceIte] at h1
      refine ⟨h1, fun hlk hMem => ?_⟩
      rcases List.mem_cons.mp hMem with rfl | hTail
      · intro hVal; exact hRep0 (beq_iff_eq.mpr hVal)
      · exact hRest hlk hTail

private theorem eqKillValUnscanned_wf (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (curGcCount curExtraArgc : Nat) (e : EqSet) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillValUnscanned abi fn derivedSet curGcCount curExtraArgc e) := by
  unfold eqKillValUnscanned
  have hFold : ∀ (kvs : List (Nat × NatMap Unit)) (acc : EqSet), EqSet.wf acc →
      EqSet.wf (kvs.foldl (fun acc kv =>
        if isScannedLocKey abi curGcCount curExtraArgc kv.1 then acc
        else (mapKeys kv.2).foldl (fun acc2 v =>
          if effRepOf abi fn derivedSet v == .val then eqErasePair acc2 v kv.1 else acc2) acc) acc) := by
    intro kvs
    induction kvs with
    | nil => intro acc h; exact h
    | cons kv rest ih =>
      intro acc h
      simp only [List.foldl_cons]
      apply ih
      split
      · exact h
      · exact eqKillValUnscanned_inner_wf abi fn derivedSet kv.1 (mapKeys kv.2) acc h
  exact hFold (mapToList e.byLoc) e hwf

private theorem eqKillValUnscanned_sound (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (curGcCount curExtraArgc : Nat) (e : EqSet) (hwf : EqSet.wf e) (v : VarId) (l : PhysLoc)
    (hHas : eqHas (eqKillValUnscanned abi fn derivedSet curGcCount curExtraArgc e) v l = true) :
    eqHas e v l = true ∧
    (effRepOf abi fn derivedSet v = .val → isScannedLoc abi curGcCount curExtraArgc l = true) := by
  have hFold : ∀ (kvs : List (Nat × NatMap Unit)) (acc : EqSet),
      eqHasKey (kvs.foldl (fun acc kv =>
        if isScannedLocKey abi curGcCount curExtraArgc kv.1 then acc
        else (mapKeys kv.2).foldl (fun acc2 u =>
          if effRepOf abi fn derivedSet u == .val then eqErasePair acc2 u kv.1 else acc2) acc) acc) v l.toKey = true →
      eqHasKey acc v l.toKey = true ∧
      (∀ vm, (l.toKey, vm) ∈ kvs → v ∈ mapKeys vm → effRepOf abi fn derivedSet v = .val →
        isScannedLocKey abi curGcCount curExtraArgc l.toKey = true) := by
    intro kvs
    induction kvs with
    | nil => intro acc h; exact ⟨h, fun _ hMem => by simp at hMem⟩
    | cons kv rest ih =>
      intro acc h
      simp only [List.foldl_cons] at h
      obtain ⟨h1, hRest⟩ := ih _ h
      by_cases hSc : isScannedLocKey abi curGcCount curExtraArgc kv.1 = true
      · simp only [hSc, ↓reduceIte] at h1
        refine ⟨h1, fun vm hMem hIn hVal => ?_⟩
        rcases List.mem_cons.mp hMem with hEq | hTail
        · have hkEq : l.toKey = kv.1 := congrArg Prod.fst hEq
          rw [hkEq]; exact hSc
        · exact hRest vm hTail hIn hVal
      · simp only [hSc, Bool.false_eq_true, ↓reduceIte] at h1
        obtain ⟨h0, hNotVal⟩ := eqKillValUnscanned_inner_sound abi fn derivedSet kv.1 (mapKeys kv.2) acc v l.toKey h1
        refine ⟨h0, fun vm hMem hIn hVal => ?_⟩
        rcases List.mem_cons.mp hMem with hEq | hTail
        · have hkEq : l.toKey = kv.1 := congrArg Prod.fst hEq
          have hvmEq : vm = kv.2 := congrArg Prod.snd hEq
          subst hvmEq
          exact absurd hVal (hNotVal hkEq hIn)
        · exact hRest vm hTail hIn hVal
  obtain ⟨hIn, hScan⟩ := hFold (mapToList e.byLoc) e hHas
  refine ⟨hIn, fun hVal => ?_⟩
  have hBl : (match mapFind? e.byLoc l.toKey with | some vm => (mapFind? vm v).isSome | none => false) = true := by
    rw [← hwf v l.toKey]; exact hIn
  cases hFind : mapFind? e.byLoc l.toKey with
  | none => simp [hFind] at hBl
  | some vm =>
    simp only [hFind] at hBl
    have hPair : (l.toKey, vm) ∈ mapToList e.byLoc := (mapToList_mem_iff e.byLoc l.toKey vm).mpr hFind
    have hKey : v ∈ mapKeys vm := (mapKeys_mem_iff vm v).mpr hBl
    have hSc := hScan vm hPair hKey hVal
    unfold isScannedLocKey at hSc
    rwa [PhysLoc.ofKey_toKey] at hSc

theorem eqKillFrameSlots_wf (e : EqSet) (hwf : EqSet.wf e) :
    EqSet.wf (eqKillFrameSlots e) := by
  unfold eqKillFrameSlots
  have hFold : ∀ (kvs : List (Nat × NatMap Unit)) (acc : EqSet), EqSet.wf acc →
      EqSet.wf (kvs.foldl (fun acc kv =>
        if isFrameSlotLoc (PhysLoc.ofKey kv.1) then eqKillLocKey acc kv.1 else acc) acc) := by
    intro kvs
    induction kvs with
    | nil => intro acc h; exact h
    | cons kv rest ih =>
      intro acc h
      simp only [List.foldl_cons]
      apply ih
      split
      · exact eqKillLocKey_wf acc kv.1 h
      · exact h
  exact hFold (mapToList e.byLoc) e hwf

theorem eqKillFrameSlots_sound (e : EqSet) (hwf : EqSet.wf e) (v : VarId) (l : PhysLoc)
    (hHas : eqHas (eqKillFrameSlots e) v l = true) :
    eqHas e v l = true ∧ isFrameSlotLoc l = false := by
  have hFold : ∀ (kvs : List (Nat × NatMap Unit)) (acc : EqSet), EqSet.wf acc →
      eqHasKey (kvs.foldl (fun acc kv =>
        if isFrameSlotLoc (PhysLoc.ofKey kv.1) then eqKillLocKey acc kv.1 else acc) acc) v l.toKey = true →
      eqHasKey acc v l.toKey = true ∧
      (∀ vm, (l.toKey, vm) ∈ kvs → isFrameSlotLoc (PhysLoc.ofKey l.toKey) = false) := by
    intro kvs
    induction kvs with
    | nil => intro acc _ h; exact ⟨h, fun _ hMem => by simp at hMem⟩
    | cons kv rest ih =>
      intro acc hacc h
      simp only [List.foldl_cons] at h
      by_cases hFr : isFrameSlotLoc (PhysLoc.ofKey kv.1) = true
      · simp only [hFr, ↓reduceIte] at h
        obtain ⟨h1, hRest⟩ := ih _ (eqKillLocKey_wf acc kv.1 hacc) h
        rw [eqHasKey_eqKillLocKey acc hacc kv.1 v l.toKey] at h1
        by_cases hk : l.toKey = kv.1
        · simp [hk] at h1
        · simp only [beq_false_of_ne hk, Bool.false_eq_true, ↓reduceIte] at h1
          refine ⟨h1, fun vm hMem => ?_⟩
          rcases List.mem_cons.mp hMem with hEq | hTail
          · exact absurd (congrArg Prod.fst hEq) hk
          · exact hRest vm hTail
      · simp only [hFr, Bool.false_eq_true, ↓reduceIte] at h
        obtain ⟨h1, hRest⟩ := ih _ hacc h
        refine ⟨h1, fun vm hMem => ?_⟩
        rcases List.mem_cons.mp hMem with hEq | hTail
        · have hkEq : l.toKey = kv.1 := congrArg Prod.fst hEq
          rw [hkEq]
          cases hVal : isFrameSlotLoc (PhysLoc.ofKey kv.1)
          · rfl
          · exact absurd hVal hFr
        · exact hRest vm hTail
  obtain ⟨hIn, hNotFr⟩ := hFold (mapToList e.byLoc) e hwf hHas
  refine ⟨hIn, ?_⟩
  have hBl : (match mapFind? e.byLoc l.toKey with | some vm => (mapFind? vm v).isSome | none => false) = true := by
    rw [← hwf v l.toKey]; exact hIn
  cases hFind : mapFind? e.byLoc l.toKey with
  | none => simp [hFind] at hBl
  | some vm =>
    have hPair : (l.toKey, vm) ∈ mapToList e.byLoc := (mapToList_mem_iff e.byLoc l.toKey vm).mpr hFind
    have hF := hNotFr vm hPair
    rwa [PhysLoc.ofKey_toKey] at hF

private theorem maxPhysRank_ge (wit : FnAllocWitness) (bid r : Nat)
    (hFind : mapFind? wit.physRank bid = some r) :
    r ≤ maxPhysRank wit := by
  have hFold : ∀ (xs : List (Nat × Nat)) (acc : Nat),
      acc ≤ xs.foldl (fun m kv => max m kv.2) acc ∧
      ∀ k v, (k, v) ∈ xs → v ≤ xs.foldl (fun m kv => max m kv.2) acc := by
    intro xs
    induction xs with
    | nil => intro acc; exact ⟨Nat.le_refl _, fun _ _ h => by simp at h⟩
    | cons x rest ih =>
      intro acc
      simp only [List.foldl_cons]
      obtain ⟨hAcc, hRest⟩ := ih (max acc x.2)
      refine ⟨Nat.le_trans (Nat.le_max_left _ _) hAcc, fun k v hMem => ?_⟩
      rcases List.mem_cons.mp hMem with rfl | hTail
      · exact Nat.le_trans (Nat.le_max_right _ _) hAcc
      · exact hRest k v hTail
  have hPair : (bid, r) ∈ mapToList wit.physRank := (mapToList_mem_iff wit.physRank bid r).mpr hFind
  exact (hFold (mapToList wit.physRank) 0).2 bid r hPair

private theorem list_prefix_append_right {α : Type} (xs ys : List α) : xs <+: xs ++ ys :=
  ⟨ys, rfl⟩

private theorem evalVRegInst_io_prefix (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) (st st' : VRegState) (ins : VRegInst)
    (h : evalVRegInst abi fn derivedSet oracle st ins = some st') :
    st.io <+: st'.io := by
  cases ins <;> dsimp only [evalVRegInst] at h
  all_goals
    repeat (any_goals split at h)
    all_goals cases h
    all_goals first | exact List.prefix_refl _ | exact list_prefix_append_right _ _

private theorem evalVRegInsts_io_prefix (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) (insts : List VRegInst) (st st' : VRegState)
    (h : evalVRegInsts abi fn derivedSet oracle insts st = some st') :
    st.io <+: st'.io := by
  induction insts generalizing st with
  | nil => cases h; exact List.prefix_refl _
  | cons ins rest ih =>
    simp only [evalVRegInsts] at h
    cases h1 : evalVRegInst abi fn derivedSet oracle st ins with
    | none => simp [h1] at h
    | some st1 =>
      simp only [h1] at h
      exact List.IsPrefix.trans (evalVRegInst_io_prefix _ _ _ _ _ _ _ h1) (ih st1 h)

private theorem evalVRegBlk_io_mono (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (vMap : NatMap VRegBlock) (oracle : CallOracle)
    (fuel : Nat) (bid : BlockId) (st : VRegState)
    (hNe : evalVRegBlk abi fn derivedSet vMap oracle fuel bid st ≠ .ub) :
    st.io <+: outcomeIo (evalVRegBlk abi fn derivedSet vMap oracle fuel bid st) := by
  induction fuel generalizing bid st with
  | zero => exact List.prefix_refl _
  | succ f ih =>
    simp only [evalVRegBlk] at hNe ⊢
    cases hBlk : mapFind? vMap bid with
    | none => simp [hBlk] at hNe
    | some blk =>
      simp only [hBlk] at hNe ⊢
      cases hIns : evalVRegInsts abi fn derivedSet oracle blk.insts st with
      | none => simp [hIns] at hNe
      | some st1 =>
        simp only [hIns] at hNe ⊢
        have hP1 := evalVRegInsts_io_prefix abi fn derivedSet oracle blk.insts st st1 hIns
        cases hTerm : blk.term with
        | jmp tgt args =>
          simp only [hTerm] at hNe ⊢
          cases ht : mapFind? vMap tgt with
          | none => simp [ht] at hNe
          | some tBlk =>
            simp only [ht] at hNe ⊢
            cases ha : args.mapM st1.env with
            | none => simp [ha] at hNe
            | some argVals =>
              simp only [ha] at hNe ⊢
              by_cases hlen : (argVals.length != tBlk.params.length) = true
              · simp [hlen] at hNe
              · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                exact List.IsPrefix.trans hP1 (ih tgt _ hNe)
        | br op a b tBlk tArgs fBlk fArgs =>
          simp only [hTerm] at hNe ⊢
          cases ha : st1.env a with
          | none => simp [ha] at hNe
          | some va =>
            simp only [ha] at hNe ⊢
            cases hb : st1.env b with
            | none => simp [hb] at hNe
            | some vb =>
              simp only [hb] at hNe ⊢
              cases hc : evalCmp op va vb with
              | none => simp [hc] at hNe
              | some cond =>
                simp only [hc] at hNe ⊢
                cases cond <;> simp only [↓reduceIte, Bool.false_eq_true] at hNe ⊢
                · cases ht : mapFind? vMap fBlk with
                  | none => simp [ht] at hNe
                  | some tb =>
                    simp only [ht] at hNe ⊢
                    cases hargs : List.mapM st1.env fArgs with
                    | none => simp [hargs] at hNe
                    | some argVals =>
                      simp only [hargs] at hNe ⊢
                      by_cases hlen : (argVals.length != tb.params.length) = true
                      · simp [hlen] at hNe
                      · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                        exact List.IsPrefix.trans hP1 (ih _ _ hNe)
                · cases ht : mapFind? vMap tBlk with
                  | none => simp [ht] at hNe
                  | some tb =>
                    simp only [ht] at hNe ⊢
                    cases hargs : List.mapM st1.env tArgs with
                    | none => simp [hargs] at hNe
                    | some argVals =>
                      simp only [hargs] at hNe ⊢
                      by_cases hlen : (argVals.length != tb.params.length) = true
                      · simp [hlen] at hNe
                      · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                        exact List.IsPrefix.trans hP1 (ih _ _ hNe)
        | ret vals =>
          simp only [hTerm] at hNe ⊢
          cases hv : vals.mapM st1.env <;> simp [hv] at hNe ⊢
          exact hP1
        | tailcall callee args =>
          simp only [hTerm] at hNe ⊢
          cases hv : args.mapM st1.env <;> simp [hv] at hNe ⊢
          exact hP1
        | trap tk optPay =>
          simp only [hTerm] at hNe ⊢
          cases optPay with
          | none => exact hP1
          | some v =>
            cases hv : st1.env v <;> simp [hv] at hNe ⊢
            exact hP1

private theorem physGcStep_io (abi : TargetAbiGc) (ρs : GcReloc) (st st' : PhysState)
    (h : physGcStep abi ρs st = some st') : st'.io = st.io := by
  unfold physGcStep at h
  cases hFr : st.framed <;> simp only [hFr, ↓reduceIte, Bool.false_eq_true] at h <;>
    (split at h <;> cases h; rfl)

private theorem evalPhysInst_io_prefix (abi : TargetAbiGc) (pFn : PhysFn) (oracle : CallOracle)
    (sched : GcSched) (st st' : PhysState) (ins : PhysInst)
    (h : evalPhysInst abi pFn oracle sched st ins = some st') :
    st.io <+: st'.io := by
  cases ins with
  | pAllocVal dst words =>
    dsimp only [evalPhysInst] at h
    split at h; · cases h
    cases hGc : physGcStep abi (sched st.gcIdx) st with
    | none => simp [hGc] at h
    | some st1 =>
      simp only [hGc] at h
      split at h <;> cases h
      rw [physGcStep_io _ _ _ _ hGc]
      exact List.prefix_refl _
  | pCall callee argCount retCount mayCollect =>
    dsimp only [evalPhysInst] at h
    split at h; · cases h
    cases hGc : (if mayCollect = true then physGcStep abi (sched st.gcIdx) st else some st) with
    | none => simp [hGc] at h
    | some st1 =>
      simp only [hGc] at h
      have hIo1 : st1.io = st.io := by
        cases mayCollect
        · simp at hGc; subst hGc; rfl
        · simp at hGc; exact physGcStep_io _ _ _ _ hGc
      split at h <;> try cases h
      split at h <;> try cases h
      rw [hIo1]
      exact list_prefix_append_right _ _
  | pPrintI64 src =>
    dsimp only [evalPhysInst] at h
    cases hrd : physReadLoc st.framed st.loc src with
    | none => simp [hrd] at h
    | some vSrc =>
      simp only [hrd] at h
      cases hr : rtValToI64? vSrc with
      | none => simp [hr] at h
      | some n => simp only [hr, Option.some.injEq] at h; subst h; exact list_prefix_append_right _ _
  | _ =>
    dsimp only [evalPhysInst] at h
    repeat (any_goals split at h)
    all_goals cases h
    all_goals exact List.prefix_refl _

private theorem evalPhysInsts_io_prefix (abi : TargetAbiGc) (pFn : PhysFn) (oracle : CallOracle)
    (sched : GcSched) (insts : List PhysInst) (st st' : PhysState)
    (h : evalPhysInsts abi pFn oracle sched insts st = some st') :
    st.io <+: st'.io := by
  induction insts generalizing st with
  | nil => cases h; exact List.prefix_refl _
  | cons ins rest ih =>
    simp only [evalPhysInsts] at h
    cases h1 : evalPhysInst abi pFn oracle sched st ins with
    | none => simp [h1] at h
    | some st1 =>
      simp only [h1] at h
      exact List.IsPrefix.trans (evalPhysInst_io_prefix _ _ _ _ _ _ _ h1) (ih st1 h)

private theorem evalPhysBlk_io_mono (abi : TargetAbiGc) (pFn : PhysFn) (retCount : Nat)
    (pMap : NatMap PhysBlock) (oracle : CallOracle) (sched : GcSched)
    (fuel : Nat) (bid : BlockId) (st : PhysState)
    (hNe : evalPhysBlk abi pFn retCount pMap oracle sched fuel bid st ≠ .ub) :
    st.io <+: outcomeIo (evalPhysBlk abi pFn retCount pMap oracle sched fuel bid st) := by
  induction fuel generalizing bid st with
  | zero => exact List.prefix_refl _
  | succ f ih =>
    simp only [evalPhysBlk] at hNe ⊢
    cases hBlk : mapFind? pMap bid with
    | none => simp [hBlk] at hNe
    | some blk =>
      simp only [hBlk] at hNe ⊢
      cases hIns : evalPhysInsts abi pFn oracle sched blk.insts st with
      | none => simp [hIns] at hNe
      | some st1 =>
        simp only [hIns] at hNe ⊢
        have hP1 := evalPhysInsts_io_prefix abi pFn oracle sched blk.insts st st1 hIns
        cases hTerm : blk.term with
        | pJmp tgt =>
          simp only [hTerm] at hNe ⊢
          exact List.IsPrefix.trans hP1 (ih tgt st1 hNe)
        | pBr op tBlk fBlk =>
          simp only [hTerm] at hNe ⊢
          cases hfl : st1.flags with
          | none => simp [hfl] at hNe
          | some b =>
            cases b <;> simp only [hfl] at hNe ⊢
            · exact List.IsPrefix.trans hP1 (ih fBlk st1 hNe)
            · exact List.IsPrefix.trans hP1 (ih tBlk st1 hNe)
        | pRet =>
          simp only [hTerm] at hNe ⊢
          by_cases hbad : (st1.framed || st1.curExtraArgc != 0 || !heapRegsMatch abi st1 || !checkPhysMvProto abi pFn retCount st1) = true
          · simp [hbad] at hNe
          · simp only [hbad, Bool.false_eq_true, ↓reduceIte]; exact hP1
        | pTailcall callee argCount =>
          simp only [hTerm] at hNe ⊢
          by_cases hbad : (st1.framed || !heapRegsMatch abi st1) = true
          · simp [hbad] at hNe
          · simp only [hbad, Bool.false_eq_true, ↓reduceIte]; exact hP1
        | pTrap tk optLoc =>
          simp only [hTerm] at hNe ⊢
          cases optLoc with
          | none => exact hP1
          | some l =>
            cases hRd : physReadLoc st1.framed st1.loc l with
            | none => simp [hRd] at hNe
            | some v => simp only [hRd, outcomeIo]; exact hP1

/-! #### 8.2 `collectConstDefs` Specification & `EqSat` Invariant -/

private theorem foldl_poison_mono (vs : List VarId) (v : VarId)
    (m : NatMap (Option (BlockId × Imm64))) :
    (mapFind? m v = some none →
      mapFind? (vs.foldl (fun a u => mapInsert a u none) m) v = some none) ∧
    (v ∈ vs →
      mapFind? (vs.foldl (fun a u => mapInsert a u none) m) v = some none) ∧
    (∀ bc, mapFind? m v = some (some bc) →
      mapFind? (vs.foldl (fun a u => mapInsert a u none) m) v = some (some bc) ∨
      mapFind? (vs.foldl (fun a u => mapInsert a u none) m) v = some none) := by
  induction vs generalizing m with
  | nil => exact ⟨fun h => h, fun h => by simp at h, fun _ h => Or.inl h⟩
  | cons u rest ih =>
    simp only [List.foldl_cons]
    obtain ⟨h1, h2, h3⟩ := ih (mapInsert m u none)
    refine ⟨fun hm => h1 (by
      rw [mapFind?_mapInsert]
      by_cases hvu : v = u
      · subst hvu; simp
      · simp [beq_false_of_ne hvu, hm]),
            fun hMem => ?_, fun bc hm => ?_⟩
    · rcases List.mem_cons.mp hMem with rfl | hTail
      · exact h1 (by rw [mapFind?_mapInsert]; simp)
      · exact h2 hTail
    · by_cases hvu : v = u
      · subst hvu; right; exact h1 (by rw [mapFind?_mapInsert]; simp)
      · exact h3 bc (by rw [mapFind?_mapInsert, beq_false_of_ne hvu]; exact hm)

private theorem constMapStep_mono (bid : BlockId) (ins : VRegInst) (v : VarId)
    (m : NatMap (Option (BlockId × Imm64))) :
    (mapFind? m v = some none → mapFind? (constMapStep bid m ins) v = some none) ∧
    (∀ bc, mapFind? m v = some (some bc) →
      mapFind? (constMapStep bid m ins) v = some (some bc) ∨
      mapFind? (constMapStep bid m ins) v = some none) ∧
    (v ∈ vregInstDef ins →
      mapFind? (constMapStep bid m ins) v = some none ∨
      ∃ c0, ins = .constI64 v c0 ∧ mapFind? (constMapStep bid m ins) v = some (some (bid, c0))) := by
  cases ins with
  | constI64 dst c0 =>
    simp only [constMapStep]
    by_cases hvd : v = dst
    · subst hvd
      refine ⟨fun hm => by rw [hm, mapFind?_mapInsert]; simp,
              fun bc hm => by rw [hm, mapFind?_mapInsert]; right; simp,
              fun _ => ?_⟩
      cases hm : mapFind? m v with
      | none => right; refine ⟨c0, rfl, by rw [mapFind?_mapInsert]; simp⟩
      | some _ => left; rw [mapFind?_mapInsert]; simp
    · refine ⟨fun hm => by cases mapFind? m dst <;> (rw [mapFind?_mapInsert, beq_false_of_ne hvd]; exact hm),
              fun bc hm => by cases mapFind? m dst <;> (rw [mapFind?_mapInsert, beq_false_of_ne hvd]; left; exact hm),
              fun hDef => by simp [vregInstDef] at hDef; exact absurd hDef hvd⟩
  | _ =>
    simp only [constMapStep]
    obtain ⟨h1, h2, h3⟩ := foldl_poison_mono (vregInstDef _) v m
    exact ⟨h1, h3, fun hDef => Or.inl (h2 hDef)⟩

private theorem collectConstDefs_insts_mono (bid : BlockId) (insts : List VRegInst) (v : VarId)
    (m : NatMap (Option (BlockId × Imm64))) :
    (mapFind? m v = some none → mapFind? (insts.foldl (constMapStep bid) m) v = some none) ∧
    (∀ bc, mapFind? m v = some (some bc) →
      mapFind? (insts.foldl (constMapStep bid) m) v = some (some bc) ∨
      mapFind? (insts.foldl (constMapStep bid) m) v = some none) ∧
    (∀ ins ∈ insts, v ∈ vregInstDef ins →
      mapFind? (insts.foldl (constMapStep bid) m) v = some none ∨
      ∃ c0, ins = .constI64 v c0 ∧ mapFind? (insts.foldl (constMapStep bid) m) v = some (some (bid, c0))) := by
  induction insts generalizing m with
  | nil => exact ⟨fun h => h, fun _ h => Or.inl h, fun _ h => by simp at h⟩
  | cons ins rest ih =>
    simp only [List.foldl_cons]
    obtain ⟨s1, s2, s3⟩ := constMapStep_mono bid ins v m
    obtain ⟨r1, r2, r3⟩ := ih (constMapStep bid m ins)
    refine ⟨fun hm => r1 (s1 hm), fun bc hm => ?_, fun i hMem hDef => ?_⟩
    · rcases s2 bc hm with hKeep | hPois
      · exact r2 bc hKeep
      · exact Or.inr (r1 hPois)
    · rcases List.mem_cons.mp hMem with rfl | hTail
      · rcases s3 hDef with hPois | ⟨c0, hEq, hSet⟩
        · exact Or.inl (r1 hPois)
        · rcases r2 (bid, c0) hSet with hKept | hPois2
          · exact Or.inr ⟨c0, hEq, hKept⟩
          · exact Or.inl hPois2
      · exact r3 i hTail hDef

private theorem collectConstDefs_blks_mono (blks : List VRegBlock) (v : VarId)
    (m : NatMap (Option (BlockId × Imm64))) :
    let stepBlk := fun m0 (b : VRegBlock) =>
      b.insts.foldl (constMapStep b.bid) (b.params.foldl (fun acc u => mapInsert acc u none) m0)
    (mapFind? m v = some none → mapFind? (blks.foldl stepBlk m) v = some none) ∧
    (∀ bc, mapFind? m v = some (some bc) →
      mapFind? (blks.foldl stepBlk m) v = some (some bc) ∨
      mapFind? (blks.foldl stepBlk m) v = some none) ∧
    (∀ b ∈ blks, v ∈ b.params → mapFind? (blks.foldl stepBlk m) v = some none) ∧
    (∀ b ∈ blks, ∀ ins ∈ b.insts, v ∈ vregInstDef ins →
      mapFind? (blks.foldl stepBlk m) v = some none ∨
      ∃ c0, ins = .constI64 v c0 ∧ mapFind? (blks.foldl stepBlk m) v = some (some (b.bid, c0))) := by
  induction blks generalizing m with
  | nil => exact ⟨fun h => h, fun _ h => Or.inl h, fun _ h => by simp at h, fun _ h => by simp at h⟩
  | cons b0 rest ih =>
    simp only [List.foldl_cons]
    obtain ⟨p1, p2, p3⟩ := foldl_poison_mono b0.params v m
    obtain ⟨i1, i2, i3⟩ := collectConstDefs_insts_mono b0.bid b0.insts v
      (b0.params.foldl (fun acc u => mapInsert acc u none) m)
    obtain ⟨r1, r2, r3, r4⟩ := ih (b0.insts.foldl (constMapStep b0.bid)
      (b0.params.foldl (fun acc u => mapInsert acc u none) m))
    refine ⟨fun hm => r1 (i1 (p1 hm)), fun bc hm => ?_, fun b hMem hP => ?_, fun b hMem ins hIn hDef => ?_⟩
    · rcases p3 bc hm with hKp | hPp
      · rcases i2 bc hKp with hKi | hPi
        · exact r2 bc hKi
        · exact Or.inr (r1 hPi)
      · exact Or.inr (r1 (i1 hPp))
    · rcases List.mem_cons.mp hMem with rfl | hTail
      · exact r1 (i1 (p2 hP))
      · exact r3 b hTail hP
    · rcases List.mem_cons.mp hMem with rfl | hTail
      · rcases i3 ins hIn hDef with hPi | ⟨c0, hEq, hSet⟩
        · exact Or.inl (r1 hPi)
        · rcases r2 (b.bid, c0) hSet with hKept | hPois
          · exact Or.inr ⟨c0, hEq, hKept⟩
          · exact Or.inl hPois
      · exact r4 b hTail ins hIn hDef

private theorem collectConstDefs_sound (fn : VRegFn) (v : VarId) (defBlk : BlockId) (c : Imm64)
    (hFind : findUniqueConst (collectConstDefs fn) v = some (defBlk, c)) :
    (∀ b ∈ fn.blocks, v ∉ b.params) ∧
    (∀ b ∈ fn.blocks, ∀ ins ∈ b.insts, v ∈ vregInstDef ins → b.bid = defBlk ∧ ins = .constI64 v c) := by
  have hUnfold : mapFind? (collectConstDefs fn) v = some (some (defBlk, c)) := by
    unfold findUniqueConst at hFind
    cases h : mapFind? (collectConstDefs fn) v with
    | none => simp [h] at hFind
    | some o =>
      cases o with
      | none => simp [h] at hFind
      | some bc => simp [h] at hFind; rw [hFind]
  obtain ⟨_, _, hPs, hIs⟩ := collectConstDefs_blks_mono fn.blocks v
    (fn.params.foldl (fun m p => mapInsert m p.1 none) .empty)
  refine ⟨fun b hMem hP => ?_, fun b hMem ins hIn hDef => ?_⟩
  · have hPois := hPs b hMem hP
    change mapFind? (collectConstDefs fn) v = some none at hPois
    rw [hUnfold] at hPois; cases hPois
  · rcases hIs b hMem ins hIn hDef with hPois | ⟨c0, hEq, hSet⟩
    · change mapFind? (collectConstDefs fn) v = some none at hPois
      rw [hUnfold] at hPois; cases hPois
    · change mapFind? (collectConstDefs fn) v = some (some (b.bid, c0)) at hSet
      rw [hUnfold] at hSet; cases hSet
      exact ⟨rfl, hEq⟩

/-- Full semantic invariant relating `VRegState` and `PhysState` under `AllocAbsState` and `sched`. -/
structure EqSat
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (sched : GcSched) (ast : AllocAbsState) (curVBlk : BlockId)
    (vSt : VRegState) (pSt : PhysState) : Prop where
  eqWf         : EqSet.wf ast.eqs
  eqSound      : ∀ v l, eqHas ast.eqs v l = true →
                   ∃ valV, vSt.env v = some valV ∧
                   valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet v) valV (pSt.loc l)
  slotWf       : slotTreeWf ast.slots ∧ slotSize ast.slots = totalGcSlots abi pFn.layout
  slotSound    : ∀ l idx, gcSlotIdx abi pFn.layout l = some idx →
                   slotGet ast.slots idx = .valSafe → isGcSafeVal (pSt.loc l) = true
  flagSound    : ∀ op va vb, ast.flagEq = some (op, va, vb) →
                   ∃ valA valB b, vSt.env va = some valA ∧ vSt.env vb = some valB ∧
                   evalCmp op valA valB = some b ∧ pSt.flags = some b
  gcCountEq    : pSt.curGcCount = ast.curGcCount
  gcCountLe    : ast.curGcCount ≤ pFn.layout.maxGcSlots
  extraArgcEq  : pSt.curExtraArgc = ast.curExtraArgc
  extraArgcLe  : ast.curExtraArgc ≤ pFn.layout.maxExtraArgc
  framedEq     : pSt.framed = ast.framed
  heapRel      : heapStateRel (cumReloc sched vSt.gcIdx) vSt.heap pSt.heap
  ioEq         : pSt.io = vSt.io
  gcIdxEq      : pSt.gcIdx = vSt.gcIdx
  constDomInv  : ∀ v defBlk c, findUniqueConst constDefs v = some (defBlk, c) →
                   dominates wit.domParent wit.domDepth defBlk curVBlk = true →
                   defBlk ≠ curVBlk →
                   vSt.env v = some (immToRtVal c) ∧
                   valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c)
  constSeenInv  : ∀ v c, findUniqueConst constDefs v = some (curVBlk, c) →
                    mapFind? ast.seenConsts v = some c →
                    vSt.env v = some (immToRtVal c) ∧
                    valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c)
  mvCountInv    : ∀ n, ast.mvCount = some n → pSt.mvCount = some n
  mvMarkerInv   : ∀ m, ast.mvMarker = some m → pSt.mvMarker = some m
  rawMvClean    : pFn.abiVariant = .rawMv → pSt.mvCount = none ∧ pSt.mvMarker = none
  hpRegInv      : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q12 > 0 && ast.nhrInitDone && !ast.nhrRestored) = false →
                    pSt.loc (.reg (hpRegOf abi)) = .rawWord (Int.ofNat pSt.heap.hp)
  hlRegInv      : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q13 > 0 && ast.nhrInitDone && !ast.nhrRestored) = false →
                    pSt.loc (.reg (hlRegOf abi)) = .rawWord (Int.ofNat pSt.heap.hl)
  nhrSaved12Inv : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q12 > 0 && ast.nhrInitDone) = true →
                    pSt.nhrSavedR12 = some (.rawWord (Int.ofNat pSt.heap.hp))
  nhrSaved13Inv : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q13 > 0 && ast.nhrInitDone) = true →
                    pSt.nhrSavedR13 = some (.rawWord (Int.ofNat pSt.heap.hl))
  protectedTcInv : ∀ off, tcSlotWriteInBounds pFn.layout off = false →
                    pSt.loc (.tcSlot off) = .uninit

/-! #### 8.3 Single-Step Simulation Lemmas (`EqSat` Preservation) -/

/-- Left inverse of `gcSlotIdx` over `[0, totalGcSlots abi ly)` for 1-line injectivity. -/
private def gcSlotOfIdx (abi : TargetAbiGc) (ly : FrameLayout) (idx : Nat) : Option PhysLoc :=
  if idx < ly.maxGcSlots then some (.gcSlot idx)
  else if idx < tcMvSlotStart abi ly then
    match abi.rootRegs[idx - ly.maxGcSlots]? with
    | some r => some (.reg r)
    | none   => none
  else if idx < tcExtraSlotStart abi ly then
    let m := idx - tcMvSlotStart abi ly
    some (.tcSlot (232 + 8 * m))
  else
    let i := idx - tcExtraSlotStart abi ly
    some (.tcSlot (512 + 8 * i))

private theorem gcSlotOfIdx_gcSlotIdx (abi : TargetAbiGc) (ly : FrameLayout) (l : PhysLoc) (idx : Nat)
    (h : gcSlotIdx abi ly l = some idx) : gcSlotOfIdx abi ly idx = some l := by
  cases l with
  | gcSlot k =>
    simp only [gcSlotIdx] at h
    split at h <;> try cases h
    rename_i hlt; simp [gcSlotOfIdx, hlt]
  | reg r =>
    simp only [gcSlotIdx] at h
    cases hj : listIdxOf abi.rootRegs r with
    | none => rw [hj] at h; cases h
    | some j =>
      rw [hj] at h; cases h
      obtain ⟨_, hjLt⟩ := listIdxOfAux_lt r 0 abi.rootRegs j hj
      have hg := listIdxOfAux_getElem? r 0 abi.rootRegs j hj
      rw [Nat.sub_zero] at hg
      have h1 : ¬ (rootRegSlotStart ly + j < ly.maxGcSlots) := by unfold rootRegSlotStart; omega
      have h2 : rootRegSlotStart ly + j < tcMvSlotStart abi ly := by unfold rootRegSlotStart tcMvSlotStart; omega
      have h3 : rootRegSlotStart ly + j - ly.maxGcSlots = j := by unfold rootRegSlotStart; omega
      simp [gcSlotOfIdx, h1, h2, h3, hg]
  | tcSlot off =>
    simp only [gcSlotIdx] at h
    by_cases h232 : (off == 232) = true
    · simp only [h232, ↓reduceIte, Option.some.injEq] at h; subst h
      have hoff : off = 232 := beq_iff_eq.mp h232; subst hoff
      have h1 : ¬ (tcMvSlotStart abi ly < ly.maxGcSlots) := by unfold tcMvSlotStart; omega
      have h3 : tcMvSlotStart abi ly < tcExtraSlotStart abi ly := by unfold tcMvSlotStart tcExtraSlotStart; omega
      simp [gcSlotOfIdx, h1, h3]
    · simp only [h232, Bool.false_eq_true, ↓reduceIte] at h
      by_cases h240 : (off == 240) = true
      · simp only [h240, ↓reduceIte, Option.some.injEq] at h; subst h
        have hoff : off = 240 := beq_iff_eq.mp h240; subst hoff
        have h1 : ¬ (tcMvSlotStart abi ly + 1 < ly.maxGcSlots) := by unfold tcMvSlotStart; omega
        have h2 : ¬ (tcMvSlotStart abi ly + 1 < tcMvSlotStart abi ly) := by omega
        have h3 : tcMvSlotStart abi ly + 1 < tcExtraSlotStart abi ly := by unfold tcMvSlotStart tcExtraSlotStart; omega
        have h4 : tcMvSlotStart abi ly + 1 - tcMvSlotStart abi ly = 1 := by omega
        simp [gcSlotOfIdx, h1, h2, h3, h4]
      · simp only [h240, Bool.false_eq_true, ↓reduceIte] at h
        by_cases h248 : (off == 248) = true
        · simp only [h248, ↓reduceIte, Option.some.injEq] at h; subst h
          have hoff : off = 248 := beq_iff_eq.mp h248; subst hoff
          have h1 : ¬ (tcMvSlotStart abi ly + 2 < ly.maxGcSlots) := by unfold tcMvSlotStart; omega
          have h2 : ¬ (tcMvSlotStart abi ly + 2 < tcMvSlotStart abi ly) := by omega
          have h3 : tcMvSlotStart abi ly + 2 < tcExtraSlotStart abi ly := by unfold tcMvSlotStart tcExtraSlotStart; omega
          have h4 : tcMvSlotStart abi ly + 2 - tcMvSlotStart abi ly = 2 := by omega
          simp [gcSlotOfIdx, h1, h2, h3, h4]
        · simp only [h248, Bool.false_eq_true, ↓reduceIte] at h
          by_cases h256 : (off == 256) = true
          · simp only [h256, ↓reduceIte, Option.some.injEq] at h; subst h
            have hoff : off = 256 := beq_iff_eq.mp h256; subst hoff
            have h1 : ¬ (tcMvSlotStart abi ly + 3 < ly.maxGcSlots) := by unfold tcMvSlotStart; omega
            have h2 : ¬ (tcMvSlotStart abi ly + 3 < tcMvSlotStart abi ly) := by omega
            have h3 : tcMvSlotStart abi ly + 3 < tcExtraSlotStart abi ly := by unfold tcMvSlotStart tcExtraSlotStart; omega
            have h4 : tcMvSlotStart abi ly + 3 - tcMvSlotStart abi ly = 3 := by omega
            simp [gcSlotOfIdx, h1, h2, h3, h4]
          · simp only [h256, Bool.false_eq_true, ↓reduceIte] at h
            split at h <;> try cases h
            rename_i hgeMod
            simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hgeMod
            split at h <;> try cases h
            have h1 : ¬ (tcExtraSlotStart abi ly + (off - 512) / 8 < ly.maxGcSlots) := by unfold tcExtraSlotStart; omega
            have h2 : ¬ (tcExtraSlotStart abi ly + (off - 512) / 8 < tcMvSlotStart abi ly) := by unfold tcMvSlotStart tcExtraSlotStart; omega
            have h3 : ¬ (tcExtraSlotStart abi ly + (off - 512) / 8 < tcExtraSlotStart abi ly) := by omega
            have h4 : 512 + 8 * ((off - 512) / 8) = off := by omega
            simp [gcSlotOfIdx, h1, h2, h3, h4]
  | _ => simp [gcSlotIdx] at h

private theorem slotSound_update (abi : TargetAbiGc) (ly : FrameLayout) (slots : SlotTree)
    (hwf : slotTreeWf slots ∧ slotSize slots = totalGcSlots abi ly)
    (pLoc : PhysLoc → RtVal) (dst : PhysLoc) (newVal : RtVal) (sk : SlotKind)
    (hOld : ∀ l idx, gcSlotIdx abi ly l = some idx →
      slotGet slots idx = .valSafe → isGcSafeVal (pLoc l) = true)
    (hNew : sk = .valSafe → isGcSafeVal newVal = true) :
    ∀ l idx, gcSlotIdx abi ly l = some idx →
      slotGet (updateSlot abi ly slots dst sk) idx = .valSafe →
      isGcSafeVal (locWrite pLoc dst newVal l) = true := by
  intro l idx hIdx hSafe
  unfold locWrite
  by_cases hld : l = dst
  · subst hld
    simp only [beq_self_eq_true, ↓reduceIte]
    unfold updateSlot at hSafe
    rw [hIdx] at hSafe
    have hlt := gcSlotIdx_lt abi ly l idx hIdx
    rw [slotGet_slotSet_same slots idx sk hwf.1 (by omega)] at hSafe
    exact hNew hSafe
  · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte]
    unfold updateSlot at hSafe
    cases hdIdx : gcSlotIdx abi ly dst with
    | none =>
      rw [hdIdx] at hSafe
      exact hOld l idx hIdx hSafe
    | some didx =>
      rw [hdIdx] at hSafe
      by_cases hEqIdx : idx = didx
      · subst hEqIdx
        have h1 := gcSlotOfIdx_gcSlotIdx abi ly l idx hIdx
        have h2 := gcSlotOfIdx_gcSlotIdx abi ly dst idx hdIdx
        rw [h1] at h2; cases h2
        exact absurd rfl hld
      · rw [slotGet_slotSet_other slots didx idx sk hEqIdx] at hSafe
        exact hOld l idx hIdx hSafe

private theorem slotWf_update (abi : TargetAbiGc) (ly : FrameLayout) (slots : SlotTree)
    (dst : PhysLoc) (sk : SlotKind)
    (hwf : slotTreeWf slots ∧ slotSize slots = totalGcSlots abi ly) :
    slotTreeWf (updateSlot abi ly slots dst sk) ∧
    slotSize (updateSlot abi ly slots dst sk) = totalGcSlots abi ly := by
  unfold updateSlot
  cases gcSlotIdx abi ly dst with
  | none => exact hwf
  | some idx => exact ⟨slotTreeWf_slotSet slots idx sk hwf.1, by rw [slotSize_slotSet]; exact hwf.2⟩

private theorem foldl_eqAdd_wf (vs : List VarId) (dst : PhysLoc) (e : EqSet) (hwf : EqSet.wf e) :
    EqSet.wf (vs.foldl (fun acc v => eqAdd acc v dst) e) := by
  induction vs generalizing e with
  | nil => exact hwf
  | cons v rest ih =>
    simp only [List.foldl_cons]
    exact ih (eqAdd e v dst) (eqAddKey_wf e v dst.toKey hwf)

private theorem foldl_eqAdd_has (vs : List VarId) (dst : PhysLoc) (e : EqSet)
    (v : VarId) (l : PhysLoc)
    (h : eqHas (vs.foldl (fun acc u => eqAdd acc u dst) e) v l = true) :
    (v ∈ vs ∧ l = dst) ∨ eqHas e v l = true := by
  induction vs generalizing e with
  | nil => right; exact h
  | cons v0 rest ih =>
    simp only [List.foldl_cons] at h
    rcases ih (eqAdd e v0 dst) h with ⟨hIn, hL⟩ | hIn0
    · left; exact ⟨List.mem_cons_of_mem _ hIn, hL⟩
    · unfold eqHas eqAdd at hIn0
      rw [eqHasKey_eqAddKey] at hIn0
      by_cases hEq : v = v0 ∧ l = dst
      · left; exact ⟨hEq.1 ▸ List.mem_cons_self, hEq.2⟩
      · have hCond : (v == v0 && l.toKey == dst.toKey) = false := by
          by_cases hv : v = v0
          · subst hv
            have hne : l ≠ dst := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ dst.toKey := fun hk => hne (PhysLoc.toKey_injective l dst hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hIn0
        right; exact hIn0

private theorem isRawScalarVal_immToRtVal (c : Imm64) : isRawScalarVal (immToRtVal c) = true := by
  unfold immToRtVal
  split
  · rfl
  · split <;> rfl

private theorem relocVal_of_rawScalar (ρ : GcReloc) (v : RtVal) (h : isRawScalarVal v = true) :
    relocVal ρ v = v := by
  cases v <;> simp only [isRawScalarVal] at h <;> first | contradiction | rfl

private theorem relocDerived_of_rawScalar (ρ : GcReloc) (v : RtVal) (h : isRawScalarVal v = true) :
    relocDerived ρ v = v := by
  cases v <;> simp only [isRawScalarVal] at h <;> first | contradiction | rfl

private theorem valRel_immToRtVal (ρ : GcReloc) (k : RepKind) (c : Imm64)
    (hm : valMatchesRep k (immToRtVal c)) :
    valRel ρ k (immToRtVal c) (immToRtVal c) := by
  have hraw := isRawScalarVal_immToRtVal c
  cases k with
  | val => exact ⟨(relocVal_of_rawScalar ρ _ hraw).symm, hm⟩
  | raw => exact ⟨rfl, hraw⟩
  | derived => exact (relocDerived_of_rawScalar ρ _ hraw).symm

private theorem eqHas_eqKillLocs_of_mem (e : EqSet) (hwf : EqSet.wf e) (ls : List PhysLoc)
    (v : VarId) (l : PhysLoc) (hMem : l ∈ ls) :
    eqHas (eqKillLocs e ls) v l = false := by
  induction ls generalizing e with
  | nil => simp at hMem
  | cons l0 rest ih =>
    have hstep : eqKillLocs e (l0 :: rest) = eqKillLocs (eqKillLoc e l0) rest := rfl
    rw [hstep]
    rcases List.mem_cons.mp hMem with rfl | hTail
    · by_cases hInRest : l ∈ rest
      · exact ih _ (eqKillLocKey_wf e l.toKey hwf) hInRest
      · have hwf1 : EqSet.wf (eqKillLoc e l) := eqKillLocKey_wf e l.toKey hwf
        rw [eqHas_eqKillLocs_of_not_mem (eqKillLoc e l) hwf1 rest v l hInRest]
        rw [eqHas_eqKillLoc e hwf l v l]; simp
    · exact ih _ (eqKillLocKey_wf e l0.toKey hwf) hTail

private theorem eqHas_eqKillLocs_imp (e : EqSet) (hwf : EqSet.wf e) (ls : List PhysLoc)
    (v : VarId) (l : PhysLoc) (h : eqHas (eqKillLocs e ls) v l = true) :
    eqHas e v l = true ∧ l ∉ ls := by
  by_cases hMem : l ∈ ls
  · rw [eqHas_eqKillLocs_of_mem e hwf ls v l hMem] at h; cases h
  · rw [eqHas_eqKillLocs_of_not_mem e hwf ls v l hMem] at h; exact ⟨h, hMem⟩

private theorem eqHas_eqKillVars_imp (e : EqSet) (vs : List VarId) (v : VarId) (l : PhysLoc)
    (h : eqHas (eqKillVars e vs) v l = true) :
    eqHas e v l = true ∧ v ∉ vs := by
  induction vs generalizing e with
  | nil => exact ⟨h, by simp⟩
  | cons v0 rest ih =>
    have hstep : eqKillVars e (v0 :: rest) = eqKillVars (eqKillVar e v0) rest := rfl
    rw [hstep] at h
    obtain ⟨h1, hNot⟩ := ih _ h
    unfold eqHas at h1
    rw [eqHasKey_eqKillVar] at h1
    by_cases hv : v = v0
    · subst hv; simp at h1
    · simp only [beq_false_of_ne hv, Bool.false_eq_true, ↓reduceIte] at h1
      exact ⟨h1, by simp [hv, hNot]⟩

/-- Every unpaired allocation edit or dedicated transition preserves `EqSat` without modifying
    `vSt` or producing I/O. -/
private theorem editDestOkAt_props (abi : TargetAbiGc) (ly : FrameLayout) (nhr : NhrConfig)
    (framed nhrInitDone nhrRestored : Bool) (dst : PhysLoc)
    (hAbi : isValidTargetAbi abi = true)
    (hOk : editDestOkAt abi ly nhr framed nhrInitDone nhrRestored dst = true) :
    isProtectedTcLoc ly dst = false ∧
    frameLocOk framed dst = true ∧
    ((nhr.enabled && abi.arch == .x86_64 && nhr.q12 > 0 && nhrInitDone && !nhrRestored) = false →
      dst ≠ .reg (hpRegOf abi)) ∧
    ((nhr.enabled && abi.arch == .x86_64 && nhr.q13 > 0 && nhrInitDone && !nhrRestored) = false →
      dst ≠ .reg (hlRegOf abi)) ∧
    (if isNhrBorrowedLoc abi nhr dst then false else nhrRestored) = nhrRestored := by
  unfold editDestOkAt at hOk
  simp only [Bool.and_eq_true] at hOk
  obtain ⟨⟨hEd, hFrOk⟩, hNhrW⟩ := hOk
  have hProt : isProtectedTcLoc ly dst = false := by
    cases dst <;> simp [isProtectedTcLoc, editDestOk, pairedDestOk] at hEd ⊢
    exact hEd
  have hRestEq : (if isNhrBorrowedLoc abi nhr dst then false else nhrRestored) = nhrRestored := by
    unfold nhrWriteAllowed at hNhrW
    cases hB : isNhrBorrowedLoc abi nhr dst with
    | false => rfl
    | true =>
      simp only [hB, Bool.not_true, Bool.false_or, Bool.and_eq_true, Bool.not_eq_true'] at hNhrW
      simp [hNhrW.2]
  have hHp : (nhr.enabled && abi.arch == .x86_64 && nhr.q12 > 0 && nhrInitDone && !nhrRestored) = false →
      dst ≠ .reg (hpRegOf abi) := by
    intro hNotB hEq
    subst hEq
    unfold isValidTargetAbi at hAbi
    simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
    rcases hAbi with rfl | rfl
    · change (x64AbiGc.allocatableRegs.contains 12 || (nhrBorrowedRegs x64AbiGc nhr).contains 12 || x64AbiGc.scratchRegs.contains 12) = true at hEd
      have hNotA : x64AbiGc.allocatableRegs.contains 12 = false := by decide
      have hNotS : x64AbiGc.scratchRegs.contains 12 = false := by decide
      rw [hNotA, hNotS] at hEd
      simp only [Bool.false_or, Bool.or_false] at hEd
      have hInB : (nhrBorrowedRegs x64AbiGc nhr).contains 12 = true := hEd
      have hB12 : isNhrBorrowedLoc x64AbiGc nhr (.reg 12) = true := hInB
      change (!isNhrBorrowedLoc x64AbiGc nhr (.reg 12) || (nhrInitDone && !nhrRestored)) = true at hNhrW
      simp only [hB12, Bool.not_true, Bool.false_or, Bool.and_eq_true, Bool.not_eq_true'] at hNhrW
      unfold nhrBorrowedRegs at hInB
      cases hEn : nhr.enabled with
      | false => simp [hEn] at hInB
      | true =>
        by_cases hQ12 : nhr.q12 > 0
        · simp [hEn, hQ12, hNhrW.1, hNhrW.2, x64AbiGc] at hNotB
        · by_cases hQ13 : nhr.q13 > 0 <;> simp [hEn, hQ12, hQ13, x64AbiGc] at hInB
    · change (a64AbiGc.allocatableRegs.contains 26 || (nhrBorrowedRegs a64AbiGc nhr).contains 26 || a64AbiGc.scratchRegs.contains 26) = true at hEd
      have hNotA : a64AbiGc.allocatableRegs.contains 26 = false := by decide
      have hNotS : a64AbiGc.scratchRegs.contains 26 = false := by decide
      have hNotB' : (nhrBorrowedRegs a64AbiGc nhr).contains 26 = false := by simp [nhrBorrowedRegs, a64AbiGc]
      rw [hNotA, hNotS, hNotB'] at hEd; cases hEd
  have hHl : (nhr.enabled && abi.arch == .x86_64 && nhr.q13 > 0 && nhrInitDone && !nhrRestored) = false →
      dst ≠ .reg (hlRegOf abi) := by
    intro hNotB hEq
    subst hEq
    unfold isValidTargetAbi at hAbi
    simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
    rcases hAbi with rfl | rfl
    · change (x64AbiGc.allocatableRegs.contains 13 || (nhrBorrowedRegs x64AbiGc nhr).contains 13 || x64AbiGc.scratchRegs.contains 13) = true at hEd
      have hNotA : x64AbiGc.allocatableRegs.contains 13 = false := by decide
      have hNotS : x64AbiGc.scratchRegs.contains 13 = false := by decide
      rw [hNotA, hNotS] at hEd
      simp only [Bool.false_or, Bool.or_false] at hEd
      have hInB : (nhrBorrowedRegs x64AbiGc nhr).contains 13 = true := hEd
      have hB13 : isNhrBorrowedLoc x64AbiGc nhr (.reg 13) = true := hInB
      change (!isNhrBorrowedLoc x64AbiGc nhr (.reg 13) || (nhrInitDone && !nhrRestored)) = true at hNhrW
      simp only [hB13, Bool.not_true, Bool.false_or, Bool.and_eq_true, Bool.not_eq_true'] at hNhrW
      unfold nhrBorrowedRegs at hInB
      cases hEn : nhr.enabled with
      | false => simp [hEn] at hInB
      | true =>
        by_cases hQ13 : nhr.q13 > 0
        · simp [hEn, hQ13, hNhrW.1, hNhrW.2, x64AbiGc] at hNotB
        · by_cases hQ12 : nhr.q12 > 0 <;> simp [hEn, hQ12, hQ13, x64AbiGc] at hInB
    · change (a64AbiGc.allocatableRegs.contains 27 || (nhrBorrowedRegs a64AbiGc nhr).contains 27 || a64AbiGc.scratchRegs.contains 27) = true at hEd
      have hNotA : a64AbiGc.allocatableRegs.contains 27 = false := by decide
      have hNotS : a64AbiGc.scratchRegs.contains 27 = false := by decide
      have hNotB' : (nhrBorrowedRegs a64AbiGc nhr).contains 27 = false := by simp [nhrBorrowedRegs, a64AbiGc]
      rw [hNotA, hNotS, hNotB'] at hEd; cases hEd
  exact ⟨hProt, hFrOk, hHp, hHl, hRestEq⟩

private theorem physReadLoc_of_ok (framed : Bool) (f : PhysLoc → RtVal)
    (src : PhysLoc) (h : frameLocOk framed src = true) :
    physReadLoc framed f src = some (f src) := by
  simp [physReadLoc, h]

private theorem physWriteLoc_of_ok (ly : FrameLayout) (framed : Bool) (f : PhysLoc → RtVal)
    (dst : PhysLoc) (v : RtVal)
    (h1 : isProtectedTcLoc ly dst = false) (h2 : frameLocOk framed dst = true) :
    physWriteLoc ly framed f dst v = some (locWrite f dst v) := by
  simp [physWriteLoc, h1, h2]

private theorem pairedOperandsOk_frameLocOk (abi : TargetAbiGc) (framed : Bool)
    (ls : List PhysLoc) (l : PhysLoc)
    (hOk : pairedOperandsOk abi framed ls = true) (hMem : l ∈ ls) :
    frameLocOk framed l = true := by
  unfold pairedOperandsOk at hOk
  have hL := List.all_eq_true.mp hOk l hMem
  simp only [Bool.and_eq_true] at hL
  exact hL.2

private theorem protectedTc_preserve_locWrite (ly : FrameLayout) (f : PhysLoc → RtVal)
    (dst : PhysLoc) (v : RtVal)
    (hNotProt : isProtectedTcLoc ly dst = false)
    (hOld : ∀ off, tcSlotWriteInBounds ly off = false → f (.tcSlot off) = .uninit) :
    ∀ off, tcSlotWriteInBounds ly off = false → locWrite f dst v (.tcSlot off) = .uninit := by
  intro off hOut
  unfold locWrite
  have hne : PhysLoc.tcSlot off ≠ dst := by
    intro hEq; subst hEq
    simp [isProtectedTcLoc, hOut] at hNotProt
  simp [beq_false_of_ne hne, hOld off hOut]

private theorem heapRegs_abi_disjoint (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true) :
    hpRegOf abi ≠ hlRegOf abi ∧
    hpRegOf abi ≠ abi.fpReg ∧ hlRegOf abi ≠ abi.fpReg ∧
    (∀ lr, abi.lrReg = some lr → hpRegOf abi ≠ lr ∧ hlRegOf abi ≠ lr) ∧
    (∀ ly, gcSlotIdx abi ly (.reg (hpRegOf abi)) = none) ∧
    (∀ ly, gcSlotIdx abi ly (.reg (hlRegOf abi)) = none) ∧
    (∀ gc ex, isScannedLoc abi gc ex (.reg (hpRegOf abi)) = false) ∧
    (∀ gc ex, isScannedLoc abi gc ex (.reg (hlRegOf abi)) = false) ∧
    (∀ i, argLocOf abi i ≠ .reg (hpRegOf abi) ∧ argLocOf abi i ≠ .reg (hlRegOf abi)) ∧
    (∀ r, r ∈ ghostRegs abi → r ≠ hpRegOf abi ∧ r ≠ hlRegOf abi) ∧
    (∀ j, retLocOf abi j ≠ .reg (hpRegOf abi) ∧ retLocOf abi j ≠ .reg (hlRegOf abi)) := by
  unfold isValidTargetAbi at hAbi
  simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
  rcases hAbi with rfl | rfl
  · refine ⟨by decide, by decide, by decide, fun lr h => by simp [x64AbiGc] at h,
      fun _ => rfl, fun _ => rfl, fun _ _ => rfl, fun _ _ => rfl,
      fun i => ?_, fun r hr => ?_, fun j => ?_⟩
    · rcases i with _ | _ | _ | _ | _ | _ | i'
      all_goals simp [argLocOf, hpRegOf, hlRegOf, x64AbiGc]
    · simp [ghostRegs, x64AbiGc] at hr
      rcases hr with rfl | rfl | rfl | rfl <;> decide
    · rcases j with _ | _ | _ | _ | j'
      all_goals simp [retLocOf, hpRegOf, hlRegOf, x64AbiGc]
  · refine ⟨by decide, by decide, by decide, fun lr h => by simp [a64AbiGc] at h; subst h; exact ⟨by decide, by decide⟩,
      fun _ => rfl, fun _ => rfl, fun _ _ => rfl, fun _ _ => rfl,
      fun i => ?_, fun r hr => ?_, fun j => ?_⟩
    · rcases i with _ | _ | _ | _ | _ | _ | _ | _ | i'
      all_goals simp [argLocOf, hpRegOf, hlRegOf, a64AbiGc]
    · simp [ghostRegs, a64AbiGc] at hr
      rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    · rcases j with _ | _ | _ | _ | _ | _ | _ | _ | j'
      all_goals simp [retLocOf, hpRegOf, hlRegOf, a64AbiGc]

private theorem stepUnpairedEdit_sim
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (oracle : CallOracle) (sched : GcSched) (curVBlk : BlockId)
    (hAbi : isValidTargetAbi abi = true)
    (ast ast' : AllocAbsState) (pi : PhysInst) (vSt : VRegState) (pSt : PhysState)
    (hSat : EqSat abi vFn pFn wit derivedSet constDefs sched ast curVBlk vSt pSt)
    (hStep : stepUnpairedEdit abi vFn pFn wit derivedSet constDefs curVBlk ast pi = some ast') :
    ∃ pSt', evalPhysInst abi pFn oracle sched pSt pi = some pSt' ∧
      EqSat abi vFn pFn wit derivedSet constDefs sched ast' curVBlk vSt pSt' := by
  have hDisj := heapRegs_abi_disjoint abi hAbi
  cases pi with
  | pMov dst src =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hEdNeg
    have hEdOk : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst = true := by
      cases h : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst with
      | false => simp [h] at hEdNeg
      | true => rfl
    have hSrcOk : frameLocOk ast.framed src = true := by
      cases h : frameLocOk ast.framed src with
      | false => simp [h] at hEdNeg
      | true => rfl
    obtain ⟨hNotProt, hFrDst, hNeHp, hNeHl, hRestEq⟩ :=
      editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst hAbi hEdOk
    split at hStep; · cases hStep
    rename_i hNonEmp
    cases hStep
    refine ⟨{ pSt with loc := locWrite pSt.loc dst (pSt.loc src) },
      by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hSrcOk, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst], ?_⟩
    have hWf1 := eqKillLocKey_wf ast.eqs dst.toKey hSat.eqWf
    have hWf2 := foldl_eqAdd_wf (eqVarsAtLoc ast.eqs src) dst (eqKillLoc ast.eqs dst) hWf1
    refine {
      eqWf         := hWf2
      eqSound      := fun v l hHas => by
        rcases foldl_eqAdd_has _ dst _ v l hHas with ⟨hIn, rfl⟩ | hOld
        · have hSrc := eqVarsAtLoc_sound ast.eqs hSat.eqWf src v hIn
          obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v src hSrc
          exact ⟨valV, hEnv, by simp [locWrite, hRel]⟩
        · rw [eqHas_eqKillLoc ast.eqs hSat.eqWf dst v l] at hOld
          by_cases hld : l = dst
          · subst hld; simp at hOld
          · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hOld
            obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hOld
            exact ⟨valV, hEnv, by simp [locWrite, beq_false_of_ne hld, hRel]⟩
      slotWf       := slotWf_update abi pFn.layout ast.slots dst _ hSat.slotWf
      slotSound    := slotSound_update abi pFn.layout ast.slots hSat.slotWf pSt.loc dst (pSt.loc src) _ hSat.slotSound (by
        intro hSk
        cases hSrcs : eqVarsAtLoc ast.eqs src with
        | nil => simp [hSrcs] at hNonEmp
        | cons v0 rest =>
          have hAllVal : ((eqVarsAtLoc ast.eqs src).all (fun v => effRepOf abi vFn derivedSet v == .val)) = true := by
            split at hSk <;> first | assumption | cases hSk
          have hv0Mem : v0 ∈ eqVarsAtLoc ast.eqs src := by rw [hSrcs]; exact List.mem_cons_self
          have hv0Rep : effRepOf abi vFn derivedSet v0 = .val := beq_iff_eq.mp (List.all_eq_true.mp hAllVal v0 hv0Mem)
          have hHas0 := eqVarsAtLoc_sound ast.eqs hSat.eqWf src v0 hv0Mem
          obtain ⟨valV, _, hRel⟩ := hSat.eqSound v0 src hHas0
          rw [hv0Rep] at hRel
          obtain ⟨hEq, hSafeV⟩ := hRel
          rw [hEq, isGcSafeVal_relocVal]; exact hSafeV)
      flagSound    := hSat.flagSound
      gcCountEq    := hSat.gcCountEq
      gcCountLe    := hSat.gcCountLe
      extraArgcEq  := hSat.extraArgcEq
      extraArgcLe  := hSat.extraArgcLe
      framedEq     := hSat.framedEq
      heapRel      := hSat.heapRel
      ioEq         := hSat.ioEq
      gcIdxEq      := hSat.gcIdxEq
      constDomInv  := hSat.constDomInv
      constSeenInv := hSat.constSeenInv
      mvCountInv   := hSat.mvCountInv
      mvMarkerInv  := hSat.mvMarkerInv
      rawMvClean   := hSat.rawMvClean
      hpRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHp hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hpRegInv hNotB
      hlRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHl hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hlRegInv hNotB
      nhrSaved12Inv := hSat.nhrSaved12Inv
      nhrSaved13Inv := hSat.nhrSaved13Inv
      protectedTcInv := protectedTc_preserve_locWrite pFn.layout pSt.loc dst (pSt.loc src) hNotProt hSat.protectedTcInv
    }
  | pInitGcImm dst c =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hEdNeg
    have hEdOk : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst = true := by
      cases h : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst with
      | false => simp [h] at hEdNeg
      | true => rfl
    obtain ⟨hNotProt, hFrDst, hNeHp, hNeHl, hRestEq⟩ :=
      editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst hAbi hEdOk
    split at hStep; · cases hStep
    rename_i hSafeNeg
    have hSafeC : isSafeImm c = true := by
      cases hc : isSafeImm c
      · simp [hc] at hSafeNeg
      · rfl
    cases hStep
    refine ⟨{ pSt with loc := locWrite pSt.loc dst (immToRtVal c) },
      by simp [evalPhysInst, hSat.framedEq, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst], ?_⟩
    refine {
      eqWf         := eqKillLocKey_wf ast.eqs dst.toKey hSat.eqWf
      eqSound      := fun v l hHas => by
        rw [eqHas_eqKillLoc ast.eqs hSat.eqWf dst v l] at hHas
        by_cases hld : l = dst
        · subst hld; simp at hHas
        · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hHas
          obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hHas
          exact ⟨valV, hEnv, by simp [locWrite, beq_false_of_ne hld, hRel]⟩
      slotWf       := slotWf_update abi pFn.layout ast.slots dst .valSafe hSat.slotWf
      slotSound    := slotSound_update abi pFn.layout ast.slots hSat.slotWf pSt.loc dst (immToRtVal c) .valSafe
                        hSat.slotSound (fun _ => isGcSafeVal_immToRtVal c hSafeC)
      flagSound    := hSat.flagSound
      gcCountEq    := hSat.gcCountEq
      gcCountLe    := hSat.gcCountLe
      extraArgcEq  := hSat.extraArgcEq
      extraArgcLe  := hSat.extraArgcLe
      framedEq     := hSat.framedEq
      heapRel      := hSat.heapRel
      ioEq         := hSat.ioEq
      gcIdxEq      := hSat.gcIdxEq
      constDomInv  := hSat.constDomInv
      constSeenInv := hSat.constSeenInv
      mvCountInv   := hSat.mvCountInv
      mvMarkerInv  := hSat.mvMarkerInv
      rawMvClean   := hSat.rawMvClean
      hpRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHp hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hpRegInv hNotB
      hlRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHl hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hlRegInv hNotB
      nhrSaved12Inv := hSat.nhrSaved12Inv
      nhrSaved13Inv := hSat.nhrSaved13Inv
      protectedTcInv := protectedTc_preserve_locWrite pFn.layout pSt.loc dst (immToRtVal c) hNotProt hSat.protectedTcInv
    }
  | pRemat v dst c =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hEdNeg
    have hEdOk : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst = true := by
      cases h : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst with
      | false => simp [h] at hEdNeg
      | true => rfl
    obtain ⟨hNotProt, hFrDst, hNeHp, hNeHl, hRestEq⟩ :=
      editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst hAbi hEdOk
    split at hStep; · cases hStep
    cases hUC : findUniqueConst constDefs v with
    | none => rw [hUC] at hStep; cases hStep
    | some bc =>
      rcases bc with ⟨defBlk, cDef⟩
      rw [hUC] at hStep
      dsimp only [] at hStep
      split at hStep; · cases hStep
      rename_i hcNe
      have hcEq : cDef = c := by
        cases h : (cDef == c)
        · simp [bne, h] at hcNe
        · exact beq_iff_eq.mp h
      subst hcEq
      have hVEnv : vSt.env v = some (immToRtVal cDef) ∧
          valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal cDef) ∧
          ast' = { ast with
            eqs := eqAdd (eqKillLoc ast.eqs dst) v dst,
            slots := updateSlot abi pFn.layout ast.slots dst
              (if isSafeImm cDef && effRepOf abi vFn derivedSet v == .val then .valSafe else .rawVal),
            nhrRestored := if isNhrBorrowedLoc abi pFn.nhr dst then false else ast.nhrRestored } := by
        by_cases hBlkEq : defBlk = curVBlk
        · subst hBlkEq
          simp only [beq_self_eq_true, ↓reduceIte] at hStep
          cases hSeen : mapFind? ast.seenConsts v with
          | none => simp [hSeen] at hStep
          | some cSeen =>
            simp only [hSeen] at hStep
            by_cases hEqSeen : (cSeen == cDef) = true
            · simp only [hEqSeen, Bool.not_true, Bool.false_eq_true, ↓reduceIte, Option.some.injEq] at hStep
              have hEqC : cSeen = cDef := beq_iff_eq.mp hEqSeen
              subst hEqC
              obtain ⟨he, hm⟩ := hSat.constSeenInv v cSeen hUC hSeen
              exact ⟨he, hm, hStep.symm⟩
            · simp [hEqSeen] at hStep
        · simp only [beq_false_of_ne hBlkEq, Bool.false_eq_true, ↓reduceIte] at hStep
          by_cases hDom : dominates wit.domParent wit.domDepth defBlk curVBlk = true
          · simp only [hDom, Bool.not_true, Bool.false_eq_true, ↓reduceIte, Option.some.injEq] at hStep
            obtain ⟨he, hm⟩ := hSat.constDomInv v defBlk cDef hUC hDom hBlkEq
            exact ⟨he, hm, hStep.symm⟩
          · simp [hDom] at hStep
      obtain ⟨hVEnv1, hVEnv2, hAstEq⟩ := hVEnv
      subst hAstEq
      refine ⟨{ pSt with loc := locWrite pSt.loc dst (immToRtVal cDef) },
        by simp [evalPhysInst, hSat.framedEq, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst], ?_⟩
      have hWf1 := eqKillLocKey_wf ast.eqs dst.toKey hSat.eqWf
      have hWf2 := eqAddKey_wf _ v dst.toKey hWf1
      refine {
        eqWf         := hWf2
        eqSound      := fun v' l hHas => by
          unfold eqHas eqAdd at hHas
          rw [eqHasKey_eqAddKey] at hHas
          by_cases hEq : v' = v ∧ l = dst
          · obtain ⟨rfl, rfl⟩ := hEq
            exact ⟨immToRtVal cDef, hVEnv1, by simp only [locWrite, beq_self_eq_true, ↓reduceIte]; exact valRel_immToRtVal _ _ cDef hVEnv2⟩
          · have hCond : (v' == v && l.toKey == dst.toKey) = false := by
              by_cases hv' : v' = v
              · subst hv'
                have hne : l ≠ dst := fun hl => hEq ⟨rfl, hl⟩
                have hnk : l.toKey ≠ dst.toKey := fun hk => hne (PhysLoc.toKey_injective l dst hk)
                simp [beq_false_of_ne hnk]
              · simp [beq_false_of_ne hv']
            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
            change eqHas (eqKillLoc ast.eqs dst) v' l = true at hHas
            rw [eqHas_eqKillLoc ast.eqs hSat.eqWf dst v' l] at hHas
            by_cases hld : l = dst
            · subst hld; simp at hHas
            · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hHas
              obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v' l hHas
              exact ⟨valV, hEnv, by simp [locWrite, beq_false_of_ne hld, hRel]⟩
        slotWf       := slotWf_update abi pFn.layout ast.slots dst _ hSat.slotWf
        slotSound    := slotSound_update abi pFn.layout ast.slots hSat.slotWf pSt.loc dst (immToRtVal cDef) _ hSat.slotSound (by
          intro hSk
          have hS : isSafeImm cDef = true := by
            split at hSk
            · rename_i hc; simp only [Bool.and_eq_true] at hc; exact hc.1
            · cases hSk
          exact isGcSafeVal_immToRtVal cDef hS)
        flagSound    := hSat.flagSound
        gcCountEq    := hSat.gcCountEq
        gcCountLe    := hSat.gcCountLe
        extraArgcEq  := hSat.extraArgcEq
        extraArgcLe  := hSat.extraArgcLe
        framedEq     := hSat.framedEq
        heapRel      := hSat.heapRel
        ioEq         := hSat.ioEq
        gcIdxEq      := hSat.gcIdxEq
        constDomInv  := hSat.constDomInv
        constSeenInv := hSat.constSeenInv
        mvCountInv   := hSat.mvCountInv
        mvMarkerInv  := hSat.mvMarkerInv
        rawMvClean   := hSat.rawMvClean
        hpRegInv     := fun hNotB => by
          rw [hRestEq] at hNotB
          simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHp hNotB)), Bool.false_eq_true, ↓reduceIte]
          exact hSat.hpRegInv hNotB
        hlRegInv     := fun hNotB => by
          rw [hRestEq] at hNotB
          simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHl hNotB)), Bool.false_eq_true, ↓reduceIte]
          exact hSat.hlRegInv hNotB
        nhrSaved12Inv := hSat.nhrSaved12Inv
        nhrSaved13Inv := hSat.nhrSaved13Inv
        protectedTcInv := protectedTc_preserve_locWrite pFn.layout pSt.loc dst (immToRtVal cDef) hNotProt hSat.protectedTcInv
      }
  | pPartialWrite dst c =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hEdNeg
    have hEdOk : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst = true := by
      cases h : editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst with
      | false => simp [h] at hEdNeg
      | true => rfl
    obtain ⟨hNotProt, hFrDst, hNeHp, hNeHl, hRestEq⟩ :=
      editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored dst hAbi hEdOk
    cases hStep
    refine ⟨{ pSt with loc := locWrite pSt.loc dst (.rawWord c) },
      by simp [evalPhysInst, hSat.framedEq, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst], ?_⟩
    refine {
      eqWf         := eqKillLocKey_wf ast.eqs dst.toKey hSat.eqWf
      eqSound      := fun v l hHas => by
        rw [eqHas_eqKillLoc ast.eqs hSat.eqWf dst v l] at hHas
        by_cases hld : l = dst
        · subst hld; simp at hHas
        · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hHas
          obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hHas
          exact ⟨valV, hEnv, by simp [locWrite, beq_false_of_ne hld, hRel]⟩
      slotWf       := slotWf_update abi pFn.layout ast.slots dst .rawVal hSat.slotWf
      slotSound    := slotSound_update abi pFn.layout ast.slots hSat.slotWf pSt.loc dst (.rawWord c) .rawVal
                        hSat.slotSound (fun h => by cases h)
      flagSound    := hSat.flagSound
      gcCountEq    := hSat.gcCountEq
      gcCountLe    := hSat.gcCountLe
      extraArgcEq  := hSat.extraArgcEq
      extraArgcLe  := hSat.extraArgcLe
      framedEq     := hSat.framedEq
      heapRel      := hSat.heapRel
      ioEq         := hSat.ioEq
      gcIdxEq      := hSat.gcIdxEq
      constDomInv  := hSat.constDomInv
      constSeenInv := hSat.constSeenInv
      mvCountInv   := hSat.mvCountInv
      mvMarkerInv  := hSat.mvMarkerInv
      rawMvClean   := hSat.rawMvClean
      hpRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHp hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hpRegInv hNotB
      hlRegInv     := fun hNotB => by
        rw [hRestEq] at hNotB
        simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHl hNotB)), Bool.false_eq_true, ↓reduceIte]
        exact hSat.hlRegInv hNotB
      nhrSaved12Inv := hSat.nhrSaved12Inv
      nhrSaved13Inv := hSat.nhrSaved13Inv
      protectedTcInv := protectedTc_preserve_locWrite pFn.layout pSt.loc dst (.rawWord c) hNotProt hSat.protectedTcInv
    }
  | pClobberFlags =>
    dsimp only [stepUnpairedEdit] at hStep; cases hStep
    refine ⟨_, rfl, { hSat with flagSound := fun _ _ _ h => by cases h }⟩
  | pPrologue =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hFrGuard
    have hFrFalse : ast.framed = false := by
      cases hf : ast.framed with
      | true => simp [hf] at hFrGuard
      | false => rfl
    have hPFrFalse : pSt.framed = false := hSat.framedEq.trans hFrFalse
    split at hStep; · cases hStep
    rename_i hFpHasNeg
    have hFpHas : eqHas ast.eqs (ghostVarId vFn abi.fpReg) (.reg abi.fpReg) = true := by
      cases h : eqHas ast.eqs (ghostVarId vFn abi.fpReg) (.reg abi.fpReg)
      · simp [h] at hFpHasNeg
      · rfl
    have hWf0 := eqKillFrameSlots_wf ast.eqs hSat.eqWf
    have hWf1 := eqAddKey_wf _ (ghostVarId vFn abi.fpReg) PhysLoc.fpSave.toKey
                   (eqKillLocKey_wf _ PhysLoc.fpSave.toKey hWf0)
    have hSlotWf0 : slotTreeWf (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) ∧
        slotSize (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) = totalGcSlots abi pFn.layout :=
      ⟨slotTreeWf_slotDropRange 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1,
       by rw [slotSize_slotDropRange]; exact hSat.slotWf.2⟩
    have hSlotDropSound : ∀ l idx, gcSlotIdx abi pFn.layout l = some idx →
        slotGet (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) idx = .valSafe →
        isFrameSlotLoc l = false ∧ isGcSafeVal (pSt.loc l) = true := by
      intro l idx hIdx hSafe
      have hSz : idx < slotSize ast.slots := by
        rw [hSat.slotWf.2]; exact gcSlotIdx_lt abi pFn.layout l idx hIdx
      have hGe : pFn.layout.maxGcSlots ≤ idx := by
        by_cases hLt : idx < pFn.layout.maxGcSlots
        · rw [slotGet_slotDropRange_in 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx (Nat.zero_le _) hLt hSz] at hSafe
          cases hSafe
        · omega
      have hNotFr : isFrameSlotLoc l = false := by
        cases l with
        | gcSlot k =>
          simp only [gcSlotIdx] at hIdx
          split at hIdx <;> cases hIdx
          omega
        | rawSlot _ => simp [gcSlotIdx] at hIdx
        | _ => rfl
      rw [slotGet_slotDropRange_out 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx (Or.inr hGe)] at hSafe
      exact ⟨hNotFr, hSat.slotSound l idx hIdx hSafe⟩
    let l0 := clearFrameSlots pSt.loc
    let l1 := locWrite l0 .fpSave (l0 (.reg abi.fpReg))
    have hEq1 : ∀ v l, eqHas (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) .fpSave) (ghostVarId vFn abi.fpReg) .fpSave) v l = true →
        ∃ valV, vSt.env v = some valV ∧
        valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet v) valV (l1 l) := by
      intro v l hHas
      unfold eqHas eqAdd at hHas
      rw [eqHasKey_eqAddKey] at hHas
      by_cases hEq : v = ghostVarId vFn abi.fpReg ∧ l = .fpSave
      · obtain ⟨rfl, rfl⟩ := hEq
        obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound _ _ hFpHas
        exact ⟨valV, hEnv, by simp [l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hRel]⟩
      · have hCond : (v == ghostVarId vFn abi.fpReg && l.toKey == PhysLoc.fpSave.toKey) = false := by
          by_cases hv : v = ghostVarId vFn abi.fpReg
          · subst hv
            have hne : l ≠ .fpSave := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ PhysLoc.fpSave.toKey := fun hk => hne (PhysLoc.toKey_injective l .fpSave hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
        change eqHas (eqKillLoc (eqKillFrameSlots ast.eqs) .fpSave) v l = true at hHas
        rw [eqHas_eqKillLoc _ hWf0 .fpSave v l] at hHas
        by_cases hlf : l = .fpSave
        · subst hlf; simp at hHas
        · simp only [beq_false_of_ne hlf, Bool.false_eq_true, ↓reduceIte] at hHas
          obtain ⟨hOld, hNotFr⟩ := eqKillFrameSlots_sound ast.eqs hSat.eqWf v l hHas
          obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hOld
          exact ⟨valV, hEnv, by simp [l1, l0, locWrite, clearFrameSlots, hNotFr, beq_false_of_ne hlf, hRel]⟩
    cases hLr : abi.lrReg with
    | none =>
      rw [hLr] at hStep; cases hStep
      refine ⟨{ pSt with loc := l1, curGcCount := 0, framed := true },
        by simp [evalPhysInst, hPFrFalse, hLr, l1, l0], ?_⟩
      refine {
        eqWf         := hWf1
        eqSound      := hEq1
        slotWf       := hSlotWf0
        slotSound    := fun l idx hIdx hSafe => by
          have hne : l ≠ .fpSave := by cases l <;> simp [gcSlotIdx] at hIdx <;> intro h <;> cases h
          obtain ⟨hNotFr, hSafeP⟩ := hSlotDropSound l idx hIdx hSafe
          simp only [l1, l0, locWrite, clearFrameSlots, beq_false_of_ne hne, hNotFr, Bool.false_eq_true, ↓reduceIte]
          exact hSafeP
        flagSound    := hSat.flagSound
        gcCountEq    := rfl
        gcCountLe    := Nat.zero_le _
        extraArgcEq  := hSat.extraArgcEq
        extraArgcLe  := hSat.extraArgcLe
        framedEq     := rfl
        heapRel      := hSat.heapRel
        ioEq         := hSat.ioEq
        gcIdxEq      := hSat.gcIdxEq
        constDomInv  := hSat.constDomInv
        constSeenInv := hSat.constSeenInv
        mvCountInv   := hSat.mvCountInv
        mvMarkerInv  := hSat.mvMarkerInv
        rawMvClean   := hSat.rawMvClean
        hpRegInv     := fun hNotB => by simp [l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.hpRegInv hNotB]
        hlRegInv     := fun hNotB => by simp [l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.hlRegInv hNotB]
        nhrSaved12Inv := hSat.nhrSaved12Inv
        nhrSaved13Inv := hSat.nhrSaved13Inv
        protectedTcInv := fun off hOut => by simp [l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.protectedTcInv off hOut]
      }
    | some lr =>
      rw [hLr] at hStep
      dsimp only [] at hStep
      split at hStep; · cases hStep
      rename_i hLrHasNeg
      have hLrHas : eqHas ast.eqs (ghostVarId vFn lr) (.reg lr) = true := by
        cases h : eqHas ast.eqs (ghostVarId vFn lr) (.reg lr)
        · simp [h] at hLrHasNeg
        · rfl
      cases hStep
      let l2 := locWrite l1 .lrSave (l1 (.reg lr))
      refine ⟨{ pSt with loc := l2, curGcCount := 0, framed := true },
        by simp [evalPhysInst, hPFrFalse, hLr, l2, l1, l0], ?_⟩
      have hWf2 := eqAddKey_wf _ (ghostVarId vFn lr) PhysLoc.lrSave.toKey
                     (eqKillLocKey_wf _ PhysLoc.lrSave.toKey hWf1)
      refine {
        eqWf         := hWf2
        eqSound      := fun v l hHas => by
          unfold eqHas eqAdd at hHas
          rw [eqHasKey_eqAddKey] at hHas
          by_cases hEq : v = ghostVarId vFn lr ∧ l = .lrSave
          · obtain ⟨rfl, rfl⟩ := hEq
            obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound _ _ hLrHas
            have hne : PhysLoc.reg lr ≠ .fpSave := fun h => by cases h
            exact ⟨valV, hEnv, by simp [l2, l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, beq_false_of_ne hne, hRel]⟩
          · have hCond : (v == ghostVarId vFn lr && l.toKey == PhysLoc.lrSave.toKey) = false := by
              by_cases hv : v = ghostVarId vFn lr
              · subst hv
                have hne : l ≠ .lrSave := fun hl => hEq ⟨rfl, hl⟩
                have hnk : l.toKey ≠ PhysLoc.lrSave.toKey := fun hk => hne (PhysLoc.toKey_injective l .lrSave hk)
                simp [beq_false_of_ne hnk]
              · simp [beq_false_of_ne hv]
            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
            have hWf1' : EqSet.wf (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) .fpSave) (ghostVarId vFn abi.fpReg) .fpSave) := hWf1
            change eqHas (eqKillLoc (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) .fpSave) (ghostVarId vFn abi.fpReg) .fpSave) .lrSave) v l = true at hHas
            rw [eqHas_eqKillLoc _ hWf1' .lrSave v l] at hHas
            by_cases hlr : l = .lrSave
            · subst hlr; simp at hHas
            · simp only [beq_false_of_ne hlr, Bool.false_eq_true, ↓reduceIte] at hHas
              obtain ⟨valV, hEnv, hRel⟩ := hEq1 v l hHas
              exact ⟨valV, hEnv, by dsimp only [l2, locWrite]; simp only [beq_false_of_ne hlr, Bool.false_eq_true, ↓reduceIte]; exact hRel⟩
        slotWf       := hSlotWf0
        slotSound    := fun l idx hIdx hSafe => by
          have hne1 : l ≠ .fpSave := by cases l <;> simp [gcSlotIdx] at hIdx <;> intro h <;> cases h
          have hne2 : l ≠ .lrSave := by cases l <;> simp [gcSlotIdx] at hIdx <;> intro h <;> cases h
          obtain ⟨hNotFr, hSafeP⟩ := hSlotDropSound l idx hIdx hSafe
          simp only [l2, l1, l0, locWrite, clearFrameSlots, beq_false_of_ne hne1, beq_false_of_ne hne2, hNotFr, Bool.false_eq_true, ↓reduceIte]
          exact hSafeP
        flagSound    := hSat.flagSound
        gcCountEq    := rfl
        gcCountLe    := Nat.zero_le _
        extraArgcEq  := hSat.extraArgcEq
        extraArgcLe  := hSat.extraArgcLe
        framedEq     := rfl
        heapRel      := hSat.heapRel
        ioEq         := hSat.ioEq
        gcIdxEq      := hSat.gcIdxEq
        constDomInv  := hSat.constDomInv
        constSeenInv := hSat.constSeenInv
        mvCountInv   := hSat.mvCountInv
        mvMarkerInv  := hSat.mvMarkerInv
        rawMvClean   := hSat.rawMvClean
        hpRegInv     := fun hNotB => by simp [l2, l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.hpRegInv hNotB]
        hlRegInv     := fun hNotB => by simp [l2, l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.hlRegInv hNotB]
        nhrSaved12Inv := hSat.nhrSaved12Inv
        nhrSaved13Inv := hSat.nhrSaved13Inv
        protectedTcInv := fun off hOut => by simp [l2, l1, l0, locWrite, clearFrameSlots, isFrameSlotLoc, hSat.protectedTcInv off hOut]
      }
  | pEpilogue =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hFrGuard
    have hFrTrue : ast.framed = true := by
      cases hf : ast.framed with
      | false => simp [hf] at hFrGuard
      | true => rfl
    have hPFrTrue : pSt.framed = true := hSat.framedEq.trans hFrTrue
    split at hStep; · cases hStep
    rename_i hFpHasNeg
    have hFpHas : eqHas ast.eqs (ghostVarId vFn abi.fpReg) .fpSave = true := by
      cases h : eqHas ast.eqs (ghostVarId vFn abi.fpReg) .fpSave
      · simp [h] at hFpHasNeg
      · rfl
    have hWf0 := eqKillFrameSlots_wf ast.eqs hSat.eqWf
    have hWf1 := eqAddKey_wf _ (ghostVarId vFn abi.fpReg) (PhysLoc.reg abi.fpReg).toKey
                   (eqKillLocKey_wf _ (PhysLoc.reg abi.fpReg).toKey hWf0)
    have hSlotWf0 : slotTreeWf (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) ∧
        slotSize (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) = totalGcSlots abi pFn.layout :=
      ⟨slotTreeWf_slotDropRange 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1,
       by rw [slotSize_slotDropRange]; exact hSat.slotWf.2⟩
    have hSlotDropSound : ∀ l idx, gcSlotIdx abi pFn.layout l = some idx →
        slotGet (slotDropRange 0 pFn.layout.maxGcSlots ast.slots) idx = .valSafe →
        isFrameSlotLoc l = false ∧ isGcSafeVal (pSt.loc l) = true := by
      intro l idx hIdx hSafe
      have hSz : idx < slotSize ast.slots := by
        rw [hSat.slotWf.2]; exact gcSlotIdx_lt abi pFn.layout l idx hIdx
      have hGe : pFn.layout.maxGcSlots ≤ idx := by
        by_cases hLt : idx < pFn.layout.maxGcSlots
        · rw [slotGet_slotDropRange_in 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx (Nat.zero_le _) hLt hSz] at hSafe
          cases hSafe
        · omega
      have hNotFr : isFrameSlotLoc l = false := by
        cases l with
        | gcSlot k =>
          simp only [gcSlotIdx] at hIdx
          split at hIdx <;> cases hIdx
          omega
        | rawSlot _ => simp [gcSlotIdx] at hIdx
        | _ => rfl
      rw [slotGet_slotDropRange_out 0 pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx (Or.inr hGe)] at hSafe
      exact ⟨hNotFr, hSat.slotSound l idx hIdx hSafe⟩
    have hEq1 : ∀ v l, eqHas (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) (.reg abi.fpReg)) (ghostVarId vFn abi.fpReg) (.reg abi.fpReg)) v l = true →
        isFrameSlotLoc l = false ∧
        ∃ valV, vSt.env v = some valV ∧
        valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet v) valV
          (locWrite pSt.loc (.reg abi.fpReg) (pSt.loc .fpSave) l) := by
      intro v l hHas
      unfold eqHas eqAdd at hHas
      rw [eqHasKey_eqAddKey] at hHas
      by_cases hEq : v = ghostVarId vFn abi.fpReg ∧ l = .reg abi.fpReg
      · obtain ⟨rfl, rfl⟩ := hEq
        obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound _ _ hFpHas
        exact ⟨rfl, valV, hEnv, by simp [locWrite, hRel]⟩
      · have hCond : (v == ghostVarId vFn abi.fpReg && l.toKey == (PhysLoc.reg abi.fpReg).toKey) = false := by
          by_cases hv : v = ghostVarId vFn abi.fpReg
          · subst hv
            have hne : l ≠ .reg abi.fpReg := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ (PhysLoc.reg abi.fpReg).toKey := fun hk => hne (PhysLoc.toKey_injective l _ hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
        change eqHas (eqKillLoc (eqKillFrameSlots ast.eqs) (.reg abi.fpReg)) v l = true at hHas
        rw [eqHas_eqKillLoc _ hWf0 (.reg abi.fpReg) v l] at hHas
        by_cases hlf : l = .reg abi.fpReg
        · subst hlf; simp at hHas
        · simp only [beq_false_of_ne hlf, Bool.false_eq_true, ↓reduceIte] at hHas
          obtain ⟨hOld, hNotFr⟩ := eqKillFrameSlots_sound ast.eqs hSat.eqWf v l hHas
          obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hOld
          exact ⟨hNotFr, valV, hEnv, by simp [locWrite, beq_false_of_ne hlf, hRel]⟩
    have hFpNotRoot : gcSlotIdx abi pFn.layout (.reg abi.fpReg) = none := by
      unfold isValidTargetAbi at hAbi
      simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
      rcases hAbi with rfl | rfl <;> rfl
    cases hLr : abi.lrReg with
    | none =>
      rw [hLr] at hStep; cases hStep
      refine ⟨{ pSt with loc := clearFrameSlots (locWrite pSt.loc (.reg abi.fpReg) (pSt.loc .fpSave)), curGcCount := 0, framed := false },
        by simp [evalPhysInst, hPFrTrue, hLr], ?_⟩
      refine {
        eqWf         := hWf1
        eqSound      := fun v l hHas => by
          obtain ⟨hNotFr, valV, hEnv, hRel⟩ := hEq1 v l hHas
          exact ⟨valV, hEnv, by simp [clearFrameSlots, hNotFr, hRel]⟩
        slotWf       := hSlotWf0
        slotSound    := fun l idx hIdx hSafe => by
          have hne : l ≠ .reg abi.fpReg := by
            intro h; subst h; rw [hFpNotRoot] at hIdx; cases hIdx
          obtain ⟨hNotFr, hSafeP⟩ := hSlotDropSound l idx hIdx hSafe
          simp only [clearFrameSlots, hNotFr, locWrite, beq_false_of_ne hne, Bool.false_eq_true, ↓reduceIte]
          exact hSafeP
        flagSound    := hSat.flagSound
        gcCountEq    := rfl
        gcCountLe    := Nat.zero_le _
        extraArgcEq  := hSat.extraArgcEq
        extraArgcLe  := hSat.extraArgcLe
        framedEq     := rfl
        heapRel      := hSat.heapRel
        ioEq         := hSat.ioEq
        gcIdxEq      := hSat.gcIdxEq
        constDomInv  := hSat.constDomInv
        constSeenInv := hSat.constSeenInv
        mvCountInv   := hSat.mvCountInv
        mvMarkerInv  := hSat.mvMarkerInv
        rawMvClean   := hSat.rawMvClean
        hpRegInv     := fun hNotB => by
          have hne : PhysLoc.reg (hpRegOf abi) ≠ .reg abi.fpReg := fun h => hDisj.2.1 (PhysLoc.reg.inj h)
          simp [clearFrameSlots, isFrameSlotLoc, locWrite, beq_false_of_ne hne, hSat.hpRegInv hNotB]
        hlRegInv     := fun hNotB => by
          have hne : PhysLoc.reg (hlRegOf abi) ≠ .reg abi.fpReg := fun h => hDisj.2.2.1 (PhysLoc.reg.inj h)
          simp [clearFrameSlots, isFrameSlotLoc, locWrite, beq_false_of_ne hne, hSat.hlRegInv hNotB]
        nhrSaved12Inv := hSat.nhrSaved12Inv
        nhrSaved13Inv := hSat.nhrSaved13Inv
        protectedTcInv := fun off hOut => by simp [clearFrameSlots, isFrameSlotLoc, locWrite, hSat.protectedTcInv off hOut]
      }
    | some lr =>
      rw [hLr] at hStep
      dsimp only [] at hStep
      split at hStep; · cases hStep
      rename_i hLrHasNeg
      have hLrHas : eqHas ast.eqs (ghostVarId vFn lr) .lrSave = true := by
        cases h : eqHas ast.eqs (ghostVarId vFn lr) .lrSave
        · simp [h] at hLrHasNeg
        · rfl
      have hLrNotRoot : gcSlotIdx abi pFn.layout (.reg lr) = none := by
        unfold isValidTargetAbi at hAbi
        simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
        rcases hAbi with rfl | rfl
        · simp [x64AbiGc] at hLr
        · simp [a64AbiGc] at hLr; subst hLr; rfl
      cases hStep
      let l1 := locWrite pSt.loc (.reg abi.fpReg) (pSt.loc .fpSave)
      let l2 := locWrite l1 (.reg lr) (l1 .lrSave)
      refine ⟨{ pSt with loc := clearFrameSlots l2, curGcCount := 0, framed := false },
        by simp [evalPhysInst, hPFrTrue, hLr, l2, l1], ?_⟩
      have hWf2 := eqAddKey_wf _ (ghostVarId vFn lr) (PhysLoc.reg lr).toKey
                     (eqKillLocKey_wf _ (PhysLoc.reg lr).toKey hWf1)
      refine {
        eqWf         := hWf2
        eqSound      := fun v l hHas => by
          unfold eqHas eqAdd at hHas
          rw [eqHasKey_eqAddKey] at hHas
          by_cases hEq : v = ghostVarId vFn lr ∧ l = .reg lr
          · obtain ⟨rfl, rfl⟩ := hEq
            obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound _ _ hLrHas
            have hne : PhysLoc.lrSave ≠ .reg abi.fpReg := fun h => by cases h
            exact ⟨valV, hEnv, by simp [clearFrameSlots, isFrameSlotLoc, l2, l1, locWrite, beq_false_of_ne hne, hRel]⟩
          · have hCond : (v == ghostVarId vFn lr && l.toKey == (PhysLoc.reg lr).toKey) = false := by
              by_cases hv : v = ghostVarId vFn lr
              · subst hv
                have hne : l ≠ .reg lr := fun hl => hEq ⟨rfl, hl⟩
                have hnk : l.toKey ≠ (PhysLoc.reg lr).toKey := fun hk => hne (PhysLoc.toKey_injective l _ hk)
                simp [beq_false_of_ne hnk]
              · simp [beq_false_of_ne hv]
            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
            have hWf1' : EqSet.wf (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) (.reg abi.fpReg)) (ghostVarId vFn abi.fpReg) (.reg abi.fpReg)) := hWf1
            change eqHas (eqKillLoc (eqAdd (eqKillLoc (eqKillFrameSlots ast.eqs) (.reg abi.fpReg)) (ghostVarId vFn abi.fpReg) (.reg abi.fpReg)) (.reg lr)) v l = true at hHas
            rw [eqHas_eqKillLoc _ hWf1' (.reg lr) v l] at hHas
            by_cases hlr : l = .reg lr
            · subst hlr; simp at hHas
            · simp only [beq_false_of_ne hlr, Bool.false_eq_true, ↓reduceIte] at hHas
              obtain ⟨hNotFr, valV, hEnv, hRel⟩ := hEq1 v l hHas
              exact ⟨valV, hEnv, by dsimp only [clearFrameSlots, l2, l1, locWrite]; simp only [hNotFr, beq_false_of_ne hlr, Bool.false_eq_true, ↓reduceIte]; exact hRel⟩
        slotWf       := hSlotWf0
        slotSound    := fun l idx hIdx hSafe => by
          have hne1 : l ≠ .reg abi.fpReg := by intro h; subst h; rw [hFpNotRoot] at hIdx; cases hIdx
          have hne2 : l ≠ .reg lr := by intro h; subst h; rw [hLrNotRoot] at hIdx; cases hIdx
          obtain ⟨hNotFr, hSafeP⟩ := hSlotDropSound l idx hIdx hSafe
          simp only [clearFrameSlots, hNotFr, l2, l1, locWrite, beq_false_of_ne hne1, beq_false_of_ne hne2, Bool.false_eq_true, ↓reduceIte]
          exact hSafeP
        flagSound    := hSat.flagSound
        gcCountEq    := rfl
        gcCountLe    := Nat.zero_le _
        extraArgcEq  := hSat.extraArgcEq
        extraArgcLe  := hSat.extraArgcLe
        framedEq     := rfl
        heapRel      := hSat.heapRel
        ioEq         := hSat.ioEq
        gcIdxEq      := hSat.gcIdxEq
        constDomInv  := hSat.constDomInv
        constSeenInv := hSat.constSeenInv
        mvCountInv   := hSat.mvCountInv
        mvMarkerInv  := hSat.mvMarkerInv
        rawMvClean   := hSat.rawMvClean
        hpRegInv     := fun hNotB => by
          have hne1 : PhysLoc.reg (hpRegOf abi) ≠ .reg abi.fpReg := fun h => hDisj.2.1 (PhysLoc.reg.inj h)
          have hne2 : PhysLoc.reg (hpRegOf abi) ≠ .reg lr := fun h => (hDisj.2.2.2.1 lr hLr).1 (PhysLoc.reg.inj h)
          simp [clearFrameSlots, isFrameSlotLoc, l2, l1, locWrite, beq_false_of_ne hne1, beq_false_of_ne hne2, hSat.hpRegInv hNotB]
        hlRegInv     := fun hNotB => by
          have hne1 : PhysLoc.reg (hlRegOf abi) ≠ .reg abi.fpReg := fun h => hDisj.2.2.1 (PhysLoc.reg.inj h)
          have hne2 : PhysLoc.reg (hlRegOf abi) ≠ .reg lr := fun h => (hDisj.2.2.2.1 lr hLr).2 (PhysLoc.reg.inj h)
          simp [clearFrameSlots, isFrameSlotLoc, l2, l1, locWrite, beq_false_of_ne hne1, beq_false_of_ne hne2, hSat.hlRegInv hNotB]
        nhrSaved12Inv := hSat.nhrSaved12Inv
        nhrSaved13Inv := hSat.nhrSaved13Inv
        protectedTcInv := fun off hOut => by simp [clearFrameSlots, isFrameSlotLoc, l2, l1, locWrite, hSat.protectedTcInv off hOut]
      }
  | pSetGcHeader n =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    split at hStep; · cases hStep
    rename_i _ hFrGuard
    have hFrTrue : ast.framed = true := by
      cases hf : ast.framed with
      | false => simp [hf] at hFrGuard
      | true => rfl
    have hPFrTrue : pSt.framed = true := hSat.framedEq.trans hFrTrue
    split at hStep; · cases hStep
    rename_i hBound
    have hLe : n ≤ pFn.layout.maxGcSlots := by
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hBound; omega
    cases hStep
    refine ⟨{ pSt with curGcCount := n }, by simp [evalPhysInst, hPFrTrue], { hSat with gcCountEq := rfl, gcCountLe := hLe }⟩
  | pSetExtraArgc k =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hBound
    have hLe : k ≤ pFn.layout.maxExtraArgc := by
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hBound; omega
    cases hStep
    refine ⟨_, rfl, { hSat with extraArgcEq := rfl, extraArgcLe := hLe }⟩
  | pSetMvCount n =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hNotNormal
    have hPNormal : pFn.abiVariant = .normalTc := by
      cases hv : pFn.abiVariant <;> simp [hv] at hNotNormal <;> rfl
    cases hStep
    refine ⟨_, rfl, { hSat with
      mvCountInv := fun n' h => by cases h; rfl
      rawMvClean := fun hRaw => by rw [hPNormal] at hRaw; cases hRaw
    }⟩
  | pSetMvMarker m =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hNotNormal
    have hPNormal : pFn.abiVariant = .normalTc := by
      cases hv : pFn.abiVariant <;> simp [hv] at hNotNormal <;> rfl
    cases hStep
    refine ⟨_, rfl, { hSat with
      mvMarkerInv := fun m' h => by cases h; rfl
      rawMvClean := fun hRaw => by rw [hPNormal] at hRaw; cases hRaw
    }⟩
  | pNhrInit hdr q12 q13 =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hGuard1
    split at hStep; · cases hStep
    rename_i hGuard2
    split at hStep; · cases hStep
    cases hStep
    have hEn : pFn.nhr.enabled = true := by
      cases h : pFn.nhr.enabled <;> simp [h] at hGuard1; rfl
    have hX64 : abi = x64AbiGc := by
      unfold isValidTargetAbi at hAbi
      simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
      rcases hAbi with rfl | rfl
      · rfl
      · simp [a64AbiGc] at hGuard1
    have hNotInit : ast.nhrInitDone = false := by
      cases h : ast.nhrInitDone <;> simp [h] at hGuard1; rfl
    have hQ12Eq : q12 = pFn.nhr.q12 := by
      cases h : (q12 == pFn.nhr.q12) with | false => simp [bne, h] at hGuard2 | true => exact beq_iff_eq.mp h
    have hQ13Eq : q13 = pFn.nhr.q13 := by
      cases h : (q13 == pFn.nhr.q13) with | false => simp [bne, h] at hGuard2 | true => exact beq_iff_eq.mp h
    subst hQ12Eq; subst hQ13Eq
    have hHpBefore : pSt.loc (.reg 12) = .rawWord (Int.ofNat pSt.heap.hp) := by
      have h := hSat.hpRegInv (by simp [hNotInit])
      simpa [hX64, hpRegOf, x64AbiGc] using h
    have hHlBefore : pSt.loc (.reg 13) = .rawWord (Int.ofNat pSt.heap.hl) := by
      have h := hSat.hlRegInv (by simp [hNotInit])
      simpa [hX64, hlRegOf, x64AbiGc] using h
    refine ⟨_, rfl, { hSat with
      hpRegInv := fun hNotB => by
        exact hSat.hpRegInv (by simp [hNotInit])
      hlRegInv := fun hNotB => by
        exact hSat.hlRegInv (by simp [hNotInit])
      nhrSaved12Inv := fun hCond => by
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hCond
        simp [hCond.1.2, hHpBefore]
      nhrSaved13Inv := fun hCond => by
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hCond
        simp [hCond.1.2, hHlBefore]
    }⟩
  | pNhrRestore q12 q13 =>
    dsimp only [stepUnpairedEdit] at hStep
    split at hStep; · cases hStep
    rename_i hGuard1
    split at hStep; · cases hStep
    rename_i hGuard2
    cases hStep
    have hEn : pFn.nhr.enabled = true := by
      cases h : pFn.nhr.enabled <;> simp [h] at hGuard1; rfl
    have hX64 : abi = x64AbiGc := by
      unfold isValidTargetAbi at hAbi
      simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
      rcases hAbi with rfl | rfl
      · rfl
      · simp [a64AbiGc] at hGuard1
    have hInit : ast.nhrInitDone = true := by
      cases h : ast.nhrInitDone <;> simp [h] at hGuard1; rfl
    have hQ12Eq : q12 = pFn.nhr.q12 := by
      cases h : (q12 == pFn.nhr.q12) with | false => simp [bne, h] at hGuard2 | true => exact beq_iff_eq.mp h
    have hQ13Eq : q13 = pFn.nhr.q13 := by
      cases h : (q13 == pFn.nhr.q13) with | false => simp [bne, h] at hGuard2 | true => exact beq_iff_eq.mp h
    subst hQ12Eq; subst hQ13Eq
    let l1 := if pFn.nhr.q12 > 0 then locWrite pSt.loc (.reg 12) (.rawWord (Int.ofNat pSt.heap.hp)) else pSt.loc
    let l2 := if pFn.nhr.q13 > 0 then locWrite l1 (.reg 13) (.rawWord (Int.ofNat pSt.heap.hl)) else l1
    have hEvalRest : evalPhysInst abi pFn oracle sched pSt (.pNhrRestore pFn.nhr.q12 pFn.nhr.q13) =
        some { pSt with loc := l2 } := by
      dsimp only [evalPhysInst, l2, l1]
      by_cases h12 : pFn.nhr.q12 > 0 <;> by_cases h13 : pFn.nhr.q13 > 0
      · have hs12 := hSat.nhrSaved12Inv (by simp [hEn, hX64, x64AbiGc, h12, hInit])
        have hs13 := hSat.nhrSaved13Inv (by simp [hEn, hX64, x64AbiGc, h13, hInit])
        simp [h12, h13, hs12, hs13]
      · have hs12 := hSat.nhrSaved12Inv (by simp [hEn, hX64, x64AbiGc, h12, hInit])
        simp [h12, h13, hs12]
      · have hs13 := hSat.nhrSaved13Inv (by simp [hEn, hX64, x64AbiGc, h13, hInit])
        simp [h12, h13, hs13]
      · simp [h12, h13]
    refine ⟨{ pSt with loc := l2 }, hEvalRest, ?_⟩
    refine { hSat with
      eqWf := eqKillLocs_wf ast.eqs _ hSat.eqWf
      eqSound := fun v l hHas => by
        obtain ⟨hIn, hNotMem⟩ := eqHas_eqKillLocs_imp ast.eqs hSat.eqWf _ v l hHas
        obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hIn
        refine ⟨valV, hEnv, ?_⟩
        have hKeep : l2 l = pSt.loc l := by
          dsimp only [l2, l1]
          have hne12 : pFn.nhr.q12 > 0 → l ≠ .reg 12 := fun h12 hEq => by
            subst hEq; apply hNotMem
            simp [nhrBorrowedRegs, hX64, x64AbiGc, hEn, h12]
          have hne13 : pFn.nhr.q13 > 0 → l ≠ .reg 13 := fun h13 hEq => by
            subst hEq; apply hNotMem
            simp [nhrBorrowedRegs, hX64, x64AbiGc, hEn, h13]
          by_cases h13 : pFn.nhr.q13 > 0 <;> by_cases h12 : pFn.nhr.q12 > 0
          · simp [h12, h13, locWrite, beq_false_of_ne (hne13 h13), beq_false_of_ne (hne12 h12)]
          · simp [h12, h13, locWrite, beq_false_of_ne (hne13 h13)]
          · simp [h12, h13, locWrite, beq_false_of_ne (hne12 h12)]
          · simp [h12, h13]
        dsimp only []; rw [hKeep]; exact hRel
      slotSound := fun l idx hIdx hSafe => by
        have hne12 : l ≠ .reg 12 := by
          intro hEq; subst hEq; rw [hX64] at hIdx; cases hIdx
        have hne13 : l ≠ .reg 13 := by
          intro hEq; subst hEq; rw [hX64] at hIdx; cases hIdx
        have hKeep : l2 l = pSt.loc l := by
          dsimp only [l2, l1]
          by_cases h13 : pFn.nhr.q13 > 0 <;> by_cases h12 : pFn.nhr.q12 > 0 <;>
            simp [h12, h13, locWrite, beq_false_of_ne hne12, beq_false_of_ne hne13]
        dsimp only []; rw [hKeep]; exact hSat.slotSound l idx hIdx hSafe
      hpRegInv := fun _ => by
        dsimp only [l2, l1]
        have hHpR : hpRegOf abi = 12 := by simp [hX64, hpRegOf, x64AbiGc]
        rw [hHpR]
        by_cases h13 : pFn.nhr.q13 > 0 <;> by_cases h12 : pFn.nhr.q12 > 0
        · simp [h12, h13, locWrite]
        · have hOld := hSat.hpRegInv (by simp [h12])
          simp [h12, h13, locWrite]; simpa [hHpR] using hOld
        · simp [h12, h13, locWrite]
        · have hOld := hSat.hpRegInv (by simp [h12])
          simp [h12, h13]; simpa [hHpR] using hOld
      hlRegInv := fun _ => by
        dsimp only [l2, l1]
        have hHlR : hlRegOf abi = 13 := by simp [hX64, hlRegOf, x64AbiGc]
        rw [hHlR]
        by_cases h13 : pFn.nhr.q13 > 0 <;> by_cases h12 : pFn.nhr.q12 > 0
        · simp [h13, locWrite]
        · simp [h13, locWrite]
        · have hOld := hSat.hlRegInv (by simp [h13])
          simp [h12, h13, locWrite]; simpa [hHlR] using hOld
        · have hOld := hSat.hlRegInv (by simp [h13])
          simp [h12, h13]; simpa [hHlR] using hOld
      protectedTcInv := fun off hOut => by
        dsimp only [l2, l1]
        by_cases h13 : pFn.nhr.q13 > 0 <;> by_cases h12 : pFn.nhr.q12 > 0
        · simp [h12, h13, locWrite, hSat.protectedTcInv off hOut]
        · simp [h12, h13, locWrite, hSat.protectedTcInv off hOut]
        · simp [h12, h13, locWrite, hSat.protectedTcInv off hOut]
        · simp [h12, h13, hSat.protectedTcInv off hOut]
    }
  | _ => simp [stepUnpairedEdit] at hStep

/-- Collecting safepoint soundness: `applyCollectingSafepoint` guarantees all 4 user-writable
    root regions are GC-safe (so `physGcStep` NEVER triggers `.ub`), and updates `EqSat` cleanly
    from `cumReloc sched vSt.gcIdx` to `cumReloc sched (vSt.gcIdx + 1)`! -/
private theorem applyCollectingSafepoint_sim
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (constDefs : NatMap (Option (BlockId × Imm64)))
    (sched : GcSched) (curVBlk : BlockId)
    (hAbi : isValidTargetAbi abi = true)
    (ast ast1 : AllocAbsState) (vSt : VRegState) (pSt : PhysState)
    (hSat : EqSat abi vFn pFn wit derivedSet constDefs sched ast curVBlk vSt pSt)
    (hSafe : applyCollectingSafepoint abi vFn pFn derivedSet ast = some ast1) :
    ∃ pSt1, physGcStep abi (sched pSt.gcIdx) pSt = some pSt1 ∧
      EqSat abi vFn pFn wit derivedSet constDefs sched ast1 curVBlk
        { vSt with gcIdx := vSt.gcIdx + 1 } pSt1 := by
  have hFramedIfPos : ast.curGcCount > 0 → ast.framed = true :=
    fun hPos => applyCollectingSafepoint_framed_of_pos abi vFn pFn derivedSet ast ast1 hSafe hPos
  have hEffGc : (if pSt.framed then pSt.curGcCount else 0) = pSt.curGcCount := by
    rw [hSat.framedEq, hSat.gcCountEq]
    cases hFr : ast.framed with
    | true => rfl
    | false =>
      cases hGc : ast.curGcCount with
      | zero => rfl
      | succ m =>
        have hT := hFramedIfPos (by omega)
        rw [hFr] at hT; cases hT
  dsimp only [applyCollectingSafepoint] at hSafe
  split at hSafe; · cases hSafe
  split at hSafe; · cases hSafe
  split at hSafe; · cases hSafe
  split at hSafe; · cases hSafe
  rename_i _ _ hFourNeg _
  have hFour : checkAllFourRootRegionsSafe abi pFn.layout ast.curGcCount ast.curExtraArgc ast.slots = true := by
    cases h : checkAllFourRootRegionsSafe abi pFn.layout ast.curGcCount ast.curExtraArgc ast.slots
    · simp [h] at hFourNeg
    · rfl
  cases hSafe
  unfold checkAllFourRootRegionsSafe at hFour
  simp only [Bool.and_eq_true] at hFour
  obtain ⟨⟨⟨hOkGc, hOkRoots⟩, hOkMv⟩, hOkExtra⟩ := hFour
  have hOkGcP : (List.range pSt.curGcCount).all (fun k => isGcSafeVal (pSt.loc (.gcSlot k))) = true := by
    rw [List.all_eq_true]
    intro k hk
    rw [List.mem_range, hSat.gcCountEq] at hk
    have hkMax : k < pFn.layout.maxGcSlots := Nat.lt_of_lt_of_le hk hSat.gcCountLe
    have hIdx : gcSlotIdx abi pFn.layout (.gcSlot k) = some k := by simp [gcSlotIdx, hkMax]
    have hSz : k < slotSize ast.slots := by rw [hSat.slotWf.2]; unfold totalGcSlots; omega
    exact hSat.slotSound (.gcSlot k) k hIdx (slotAllValSafeBelow_sound ast.curGcCount ast.slots hSat.slotWf.1 hOkGc k hk hSz)
  have hOkRootsP : abi.rootRegs.all (fun r => isGcSafeVal (pSt.loc (.reg r))) = true := by
    rw [List.all_eq_true]
    intro r hr
    have hRootIdx : ∃ j, listIdxOf abi.rootRegs r = some j ∧ j < abi.rootRegs.length := by
      unfold isValidTargetAbi at hAbi
      simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
      rcases hAbi with rfl | rfl
      · simp [x64AbiGc] at hr
        rcases hr with rfl | rfl | rfl
        · exact ⟨0, rfl, by decide⟩
        · exact ⟨1, rfl, by decide⟩
        · exact ⟨2, rfl, by decide⟩
      · simp [a64AbiGc] at hr
        rcases hr with rfl | rfl | rfl | rfl
        · exact ⟨0, rfl, by decide⟩
        · exact ⟨1, rfl, by decide⟩
        · exact ⟨2, rfl, by decide⟩
        · exact ⟨3, rfl, by decide⟩
    obtain ⟨j, hj, hjLt⟩ := hRootIdx
    have hIdx : gcSlotIdx abi pFn.layout (.reg r) = some (rootRegSlotStart pFn.layout + j) := by
      simp [gcSlotIdx, hj]
    have hSz : rootRegSlotStart pFn.layout + j < slotSize ast.slots := by
      rw [hSat.slotWf.2]; unfold totalGcSlots rootRegSlotStart; omega
    have hSafeSlot := slotAllValSafeRange_sound (rootRegSlotStart pFn.layout) (tcMvSlotStart abi pFn.layout)
      ast.slots hSat.slotWf.1 hOkRoots (rootRegSlotStart pFn.layout + j)
      (by omega) (by unfold rootRegSlotStart tcMvSlotStart; omega) hSz
    exact hSat.slotSound (.reg r) _ hIdx hSafeSlot
  have hOkMvP : tcMvLocs.all (fun l => isGcSafeVal (pSt.loc l)) = true := by
    rw [List.all_eq_true]
    intro l hl
    simp only [tcMvLocs, List.mem_cons, List.not_mem_nil, or_false] at hl
    rcases hl with rfl | rfl | rfl | rfl
    · have hIdx : gcSlotIdx abi pFn.layout (.tcSlot 232) = some (tcMvSlotStart abi pFn.layout + 0) := by simp [gcSlotIdx]
      exact hSat.slotSound _ _ hIdx (slotAllValSafeRange_sound _ _ ast.slots hSat.slotWf.1 hOkMv _ (by omega)
        (by unfold tcMvSlotStart tcExtraSlotStart; omega) (by rw [hSat.slotWf.2]; unfold totalGcSlots tcMvSlotStart; omega))
    · have hIdx : gcSlotIdx abi pFn.layout (.tcSlot 240) = some (tcMvSlotStart abi pFn.layout + 1) := by simp [gcSlotIdx]
      exact hSat.slotSound _ _ hIdx (slotAllValSafeRange_sound _ _ ast.slots hSat.slotWf.1 hOkMv _ (by omega)
        (by unfold tcMvSlotStart tcExtraSlotStart; omega) (by rw [hSat.slotWf.2]; unfold totalGcSlots tcMvSlotStart; omega))
    · have hIdx : gcSlotIdx abi pFn.layout (.tcSlot 248) = some (tcMvSlotStart abi pFn.layout + 2) := by simp [gcSlotIdx]
      exact hSat.slotSound _ _ hIdx (slotAllValSafeRange_sound _ _ ast.slots hSat.slotWf.1 hOkMv _ (by omega)
        (by unfold tcMvSlotStart tcExtraSlotStart; omega) (by rw [hSat.slotWf.2]; unfold totalGcSlots tcMvSlotStart; omega))
    · have hIdx : gcSlotIdx abi pFn.layout (.tcSlot 256) = some (tcMvSlotStart abi pFn.layout + 3) := by simp [gcSlotIdx]
      exact hSat.slotSound _ _ hIdx (slotAllValSafeRange_sound _ _ ast.slots hSat.slotWf.1 hOkMv _ (by omega)
        (by unfold tcMvSlotStart tcExtraSlotStart; omega) (by rw [hSat.slotWf.2]; unfold totalGcSlots tcMvSlotStart; omega))
  have hOkExtraP : (List.range pSt.curExtraArgc).all (fun i => isGcSafeVal (pSt.loc (.tcSlot (512 + 8 * i)))) = true := by
    rw [List.all_eq_true]
    intro i hi
    rw [List.mem_range, hSat.extraArgcEq] at hi
    have hiMax : i < pFn.layout.maxExtraArgc := Nat.lt_of_lt_of_le hi hSat.extraArgcLe
    have hIdx : gcSlotIdx abi pFn.layout (.tcSlot (512 + 8 * i)) = some (tcExtraSlotStart abi pFn.layout + i) := by
      have hge : 512 + 8 * i ≥ 512 := by omega
      have hmod : (512 + 8 * i - 512) % 8 = 0 := by omega
      have hdiv : (512 + 8 * i - 512) / 8 = i := by omega
      have hne1 : (512 + 8 * i == 232) = false := beq_false_of_ne (by omega)
      have hne2 : (512 + 8 * i == 240) = false := beq_false_of_ne (by omega)
      have hne3 : (512 + 8 * i == 248) = false := beq_false_of_ne (by omega)
      have hne4 : (512 + 8 * i == 256) = false := beq_false_of_ne (by omega)
      simp [gcSlotIdx, hne1, hne2, hne3, hne4, hge, hiMax]
    have hSz : tcExtraSlotStart abi pFn.layout + i < slotSize ast.slots := by
      rw [hSat.slotWf.2]; unfold totalGcSlots tcExtraSlotStart; omega
    exact hSat.slotSound _ _ hIdx (slotAllValSafeRange_sound _ _ ast.slots hSat.slotWf.1 hOkExtra _ (by omega) (by omega) hSz)
  have hGcOk : physGcStep abi (sched pSt.gcIdx) pSt = some {
      pSt with
      loc   := fun l => if isScannedLoc abi pSt.curGcCount pSt.curExtraArgc l
                        then relocVal (sched pSt.gcIdx) (pSt.loc l) else pSt.loc l
      heap  := relocHeap (sched pSt.gcIdx) pSt.heap
      gcIdx := pSt.gcIdx + 1 } := by
    unfold physGcStep
    simp [hEffGc, hOkGcP, hOkRootsP, hOkMvP, hOkExtraP]
  refine ⟨_, hGcOk, ?_⟩
  have hWf1 := eqKillDerived_wf derivedSet ast.eqs hSat.eqWf
  have hWf2 := eqKillValUnscanned_wf abi vFn derivedSet ast.curGcCount ast.curExtraArgc _ hWf1
  refine {
    eqWf := hWf2
    eqSound := fun v l hHas => by
      obtain ⟨hIn1, hScanIfVal⟩ := eqKillValUnscanned_sound abi vFn derivedSet ast.curGcCount ast.curExtraArgc _ hWf1 v l hHas
      obtain ⟨hIn0, hNotDer⟩ := eqKillDerived_sound derivedSet ast.eqs v l hIn1
      obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hIn0
      refine ⟨valV, hEnv, ?_⟩
      simp only [hSat.gcIdxEq, hSat.gcCountEq, hSat.extraArgcEq]
      cases hRep : effRepOf abi vFn derivedSet v with
      | val =>
        rw [hRep] at hRel
        have hSc : isScannedLoc abi ast.curGcCount ast.curExtraArgc l = true := hScanIfVal hRep
        simp only [hSc, ↓reduceIte]
        obtain ⟨hLocEq, hSafeV⟩ := hRel
        refine ⟨?_, hSafeV⟩
        rw [hLocEq, relocVal_comp]; rfl
      | raw =>
        rw [hRep] at hRel
        obtain ⟨hLocEq, hRawV⟩ := hRel
        refine ⟨?_, hRawV⟩
        split
        · rw [hLocEq, relocVal_of_rawScalar _ _ hRawV]
        · exact hLocEq
      | derived =>
        unfold effRepOf at hRep
        by_cases hg : v ≥ vFn.ghostBase
        · simp only [hg, ↓reduceIte, rawRepOf] at hRep
          split at hRep <;> cases hRep
        · simp only [hg, ↓reduceIte, hNotDer, Bool.false_eq_true] at hRep
          cases hv : mapFind? vFn.varReps v with
          | none => rw [hv] at hRep; cases hRep
          | some k => rw [hv] at hRep; cases k <;> cases hRep
    slotWf := ⟨slotTreeWf_slotDropRange ast.curGcCount pFn.layout.maxGcSlots ast.slots hSat.slotWf.1,
               by rw [slotSize_slotDropRange]; exact hSat.slotWf.2⟩
    slotSound := fun l idx hIdx hSafe => by
      by_cases hInDrop : ast.curGcCount ≤ idx ∧ idx < pFn.layout.maxGcSlots
      · have hSz : idx < slotSize ast.slots := by rw [hSat.slotWf.2]; exact gcSlotIdx_lt abi pFn.layout l idx hIdx
        rw [slotGet_slotDropRange_in ast.curGcCount pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx hInDrop.1 hInDrop.2 hSz] at hSafe
        cases hSafe
      · have hOut : idx < ast.curGcCount ∨ pFn.layout.maxGcSlots ≤ idx := by omega
        rw [slotGet_slotDropRange_out ast.curGcCount pFn.layout.maxGcSlots ast.slots hSat.slotWf.1 idx hOut] at hSafe
        have hSafeOld := hSat.slotSound l idx hIdx hSafe
        dsimp only []
        split
        · rw [isGcSafeVal_relocVal]; exact hSafeOld
        · exact hSafeOld
    flagSound := hSat.flagSound
    gcCountEq := hSat.gcCountEq
    gcCountLe := hSat.gcCountLe
    extraArgcEq := hSat.extraArgcEq
    extraArgcLe := hSat.extraArgcLe
    framedEq := hSat.framedEq
    heapRel := by
      simp only [hSat.gcIdxEq]
      exact heapStateRel_reloc (cumReloc sched vSt.gcIdx) (sched vSt.gcIdx) vSt.heap pSt.heap hSat.heapRel
    ioEq := hSat.ioEq
    gcIdxEq := by simp [hSat.gcIdxEq]
    constDomInv := hSat.constDomInv
    constSeenInv := hSat.constSeenInv
    mvCountInv := hSat.mvCountInv
    mvMarkerInv := hSat.mvMarkerInv
    rawMvClean := hSat.rawMvClean
    hpRegInv := fun hNotB => by
      have hDisj := heapRegs_abi_disjoint abi hAbi
      simp [hDisj.2.2.2.2.2.2.1, relocHeap, hSat.hpRegInv hNotB]
    hlRegInv := fun hNotB => by
      have hDisj := heapRegs_abi_disjoint abi hAbi
      simp [hDisj.2.2.2.2.2.2.2.1, relocHeap, hSat.hlRegInv hNotB]
    nhrSaved12Inv := fun hCond => by
      simpa [relocHeap] using hSat.nhrSaved12Inv hCond
    nhrSaved13Inv := fun hCond => by
      simpa [relocHeap] using hSat.nhrSaved13Inv hCond
    protectedTcInv := fun off hOut => by
      dsimp only []
      split <;> simp [hSat.protectedTcInv off hOut, relocVal]
  }

/-- Shared helper proving `EqSat` preservation for any single-destination paired instruction
    that does not change `heap.hp`/`heap.hl`. -/
private theorem eqSat_singleDef
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (sched : GcSched) (vBlk : VRegBlock)
    (hvBlk : vBlk ∈ vFn.blocks) (vi : VRegInst) (hvi : vi ∈ vBlk.insts)
    (ast : AllocAbsState) (vSt : VRegState) (pSt : PhysState)
    (hAbi : isValidTargetAbi abi = true)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast vBlk.bid vSt pSt)
    (dst : VarId) (lDst : PhysLoc) (valV valP : RtVal) (sk : SlotKind)
    (newFlag : FlagEq) (newPFlags : Option Bool) (newSeen : NatMap Imm64)
    (newVHeap newPHeap : HeapState)
    (hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true)
    (hHpSame : newPHeap.hp = pSt.heap.hp) (hHlSame : newPHeap.hl = pSt.heap.hl)
    (hDefIn : dst ∈ vregInstDef vi)
    (hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst) valV valP)
    (hSlotNew : sk = .valSafe → isGcSafeVal valP = true)
    (hFlagNew : ∀ op va vb, newFlag = some (op, va, vb) →
      ∃ valA valB b,
        (if va == dst then some valV else vSt.env va) = some valA ∧
        (if vb == dst then some valV else vSt.env vb) = some valB ∧
        evalCmp op valA valB = some b ∧ newPFlags = some b)
    (hHeapNew : heapStateRel (cumReloc sched vSt.gcIdx) newVHeap newPHeap)
    (hSeenNew : ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
      mapFind? newSeen v = some c →
      (if v == dst then some valV else vSt.env v) = some (immToRtVal c) ∧
      valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c)) :
    EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched
      { ast with
        eqs := eqAdd (killScratch abi (eqKillLoc (eqKillVar ast.eqs dst) lDst)) dst lDst
        slots := updateSlot abi pFn.layout ast.slots lDst sk
        flagEq := newFlag
        nhrRestored := if isNhrBorrowedLoc abi pFn.nhr lDst then false else ast.nhrRestored
        seenConsts := newSeen }
      vBlk.bid
      { vSt with env := fun x => if x == dst then some valV else vSt.env x, heap := newVHeap }
      { pSt with loc := locWrite pSt.loc lDst valP, flags := newPFlags, heap := newPHeap } := by
  have hEdOk := pairedDestOkAt_implies_editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hDestOk
  obtain ⟨hNotProt, _, hNeHp, hNeHl, hRestEq⟩ :=
    editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi hEdOk
  have hWf1 := eqKillVar_wf ast.eqs dst hSat.eqWf
  have hWf2 := eqKillLocKey_wf _ lDst.toKey hWf1
  have hWf3 := eqKillLocs_wf _ (abi.scratchRegs.map PhysLoc.reg) hWf2
  have hWf4 := eqAddKey_wf _ dst lDst.toKey hWf3
  refine {
    eqWf := hWf4
    eqSound := fun v l hHas => by
      unfold eqHas eqAdd at hHas
      rw [eqHasKey_eqAddKey] at hHas
      by_cases hEq : v = dst ∧ l = lDst
      · obtain ⟨rfl, rfl⟩ := hEq
        exact ⟨valV, by simp, by simp [locWrite, hValRel]⟩
      · have hCond : (v == dst && l.toKey == lDst.toKey) = false := by
          by_cases hv : v = dst
          · subst hv
            have hne : l ≠ lDst := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ lDst.toKey := fun hk => hne (PhysLoc.toKey_injective l lDst hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
        change eqHas (killScratch abi (eqKillLoc (eqKillVar ast.eqs dst) lDst)) v l = true at hHas
        unfold killScratch at hHas
        obtain ⟨hIn2, _⟩ := eqHas_eqKillLocs_imp _ hWf2 _ v l hHas
        change eqHas (eqKillLoc (eqKillVar ast.eqs dst) lDst) v l = true at hIn2
        rw [eqHas_eqKillLoc _ hWf1 lDst v l] at hIn2
        by_cases hld : l = lDst
        · subst hld; simp at hIn2
        · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hIn2
          unfold eqHas at hIn2
          rw [eqHasKey_eqKillVar] at hIn2
          by_cases hvd : v = dst
          · subst hvd; simp at hIn2
          · simp only [beq_false_of_ne hvd, Bool.false_eq_true, ↓reduceIte] at hIn2
            obtain ⟨oldV, hEnv, hRel⟩ := hSat.eqSound v l hIn2
            exact ⟨oldV, by simp [beq_false_of_ne hvd, hEnv], by simp [locWrite, beq_false_of_ne hld, hRel]⟩
    slotWf := slotWf_update abi pFn.layout ast.slots lDst sk hSat.slotWf
    slotSound := slotSound_update abi pFn.layout ast.slots hSat.slotWf pSt.loc lDst valP sk hSat.slotSound hSlotNew
    flagSound := hFlagNew
    gcCountEq := hSat.gcCountEq
    gcCountLe := hSat.gcCountLe
    extraArgcEq := hSat.extraArgcEq
    extraArgcLe := hSat.extraArgcLe
    framedEq := hSat.framedEq
    heapRel := hHeapNew
    ioEq := hSat.ioEq
    gcIdxEq := hSat.gcIdxEq
    constDomInv := fun v defBlk c hUC hDom hNe => by
      have hvd : v ≠ dst := by
        intro hEq; subst hEq
        have hSnd := (collectConstDefs_sound vFn v defBlk c hUC).2 vBlk hvBlk vi hvi hDefIn
        exact hNe hSnd.1.symm
      simpa [beq_false_of_ne hvd] using hSat.constDomInv v defBlk c hUC hDom hNe
    constSeenInv := hSeenNew
    mvCountInv := hSat.mvCountInv
    mvMarkerInv := hSat.mvMarkerInv
    rawMvClean := hSat.rawMvClean
    hpRegInv := fun hNotB => by
      dsimp only [] at hNotB
      rw [hRestEq] at hNotB
      rw [hHpSame]
      simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHp hNotB)), Bool.false_eq_true, ↓reduceIte]
      exact hSat.hpRegInv hNotB
    hlRegInv := fun hNotB => by
      dsimp only [] at hNotB
      rw [hRestEq] at hNotB
      rw [hHlSame]
      simp only [locWrite, beq_false_of_ne (Ne.symm (hNeHl hNotB)), Bool.false_eq_true, ↓reduceIte]
      exact hSat.hlRegInv hNotB
    nhrSaved12Inv := fun hCond => by rw [hHpSame]; exact hSat.nhrSaved12Inv hCond
    nhrSaved13Inv := fun hCond => by rw [hHlSame]; exact hSat.nhrSaved13Inv hCond
    protectedTcInv := protectedTc_preserve_locWrite pFn.layout pSt.loc lDst valP hNotProt hSat.protectedTcInv
  }

/-- Shared helper proving `EqSat` preservation for bump-allocating single-destination instructions
    (`.allocVal` and `.allocRawPtr`), which require `pFn.nhr.enabled = false` and bump `hp` and `hpRegOf abi`. -/
private theorem eqSat_allocDef
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (sched : GcSched) (vBlk : VRegBlock)
    (hvBlk : vBlk ∈ vFn.blocks) (vi : VRegInst) (hvi : vi ∈ vBlk.insts)
    (ast : AllocAbsState) (vSt : VRegState) (pSt : PhysState)
    (hAbi : isValidTargetAbi abi = true)
    (hNhrOff : pFn.nhr.enabled = false)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast vBlk.bid vSt pSt)
    (dst : VarId) (lDst : PhysLoc) (valV valP : RtVal) (sk : SlotKind)
    (newVHeap newPHeap : HeapState)
    (hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true)
    (hHlSame : newPHeap.hl = pSt.heap.hl)
    (hDefIn : dst ∈ vregInstDef vi)
    (hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst) valV valP)
    (hSlotNew : sk = .valSafe → isGcSafeVal valP = true)
    (hHeapNew : heapStateRel (cumReloc sched vSt.gcIdx) newVHeap newPHeap)
    (hSeenNew : ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
      mapFind? ast.seenConsts v = some c →
      (if v == dst then some valV else vSt.env v) = some (immToRtVal c) ∧
      valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c)) :
    EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched
      { ast with
        eqs := eqAdd (killScratch abi (eqKillLoc (eqKillVar (eqKillLoc ast.eqs (.reg (hpRegOf abi))) dst) lDst)) dst lDst
        slots := updateSlot abi pFn.layout ast.slots lDst sk
        flagEq := none }
      vBlk.bid
      { vSt with env := fun x => if x == dst then some valV else vSt.env x, heap := newVHeap }
      { pSt with
        loc := locWrite (locWrite pSt.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat newPHeap.hp))) lDst valP
        flags := none
        heap := newPHeap } := by
  have hDisj := heapRegs_abi_disjoint abi hAbi
  have hEdOk := pairedDestOkAt_implies_editDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hDestOk
  obtain ⟨hNotProt, _, hNeHpFn, hNeHlFn, _⟩ :=
    editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi hEdOk
  have hNeHp : lDst ≠ .reg (hpRegOf abi) := hNeHpFn (by simp [hNhrOff])
  have hNeHl : lDst ≠ .reg (hlRegOf abi) := hNeHlFn (by simp [hNhrOff])
  have hWf0 : EqSet.wf (eqKillLoc ast.eqs (.reg (hpRegOf abi))) :=
    eqKillLocKey_wf ast.eqs (PhysLoc.reg (hpRegOf abi)).toKey hSat.eqWf
  have hWf1 := eqKillVar_wf _ dst hWf0
  have hWf2 := eqKillLocKey_wf _ lDst.toKey hWf1
  have hWf3 := eqKillLocs_wf _ (abi.scratchRegs.map PhysLoc.reg) hWf2
  have hWf4 := eqAddKey_wf _ dst lDst.toKey hWf3
  refine {
    eqWf := hWf4
    eqSound := fun v l hHas => by
      unfold eqHas eqAdd at hHas
      rw [eqHasKey_eqAddKey] at hHas
      by_cases hEq : v = dst ∧ l = lDst
      · obtain ⟨rfl, rfl⟩ := hEq
        exact ⟨valV, by simp, by simp [locWrite, hValRel]⟩
      · have hCond : (v == dst && l.toKey == lDst.toKey) = false := by
          by_cases hv : v = dst
          · subst hv
            have hne : l ≠ lDst := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ lDst.toKey := fun hk => hne (PhysLoc.toKey_injective l lDst hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hHas
        change eqHas (killScratch abi (eqKillLoc (eqKillVar (eqKillLoc ast.eqs (.reg (hpRegOf abi))) dst) lDst)) v l = true at hHas
        unfold killScratch at hHas
        obtain ⟨hIn2, _⟩ := eqHas_eqKillLocs_imp _ hWf2 _ v l hHas
        change eqHas (eqKillLoc (eqKillVar (eqKillLoc ast.eqs (.reg (hpRegOf abi))) dst) lDst) v l = true at hIn2
        rw [eqHas_eqKillLoc _ hWf1 lDst v l] at hIn2
        by_cases hld : l = lDst
        · subst hld; simp at hIn2
        · simp only [beq_false_of_ne hld, Bool.false_eq_true, ↓reduceIte] at hIn2
          unfold eqHas at hIn2
          rw [eqHasKey_eqKillVar] at hIn2
          by_cases hvd : v = dst
          · subst hvd; simp at hIn2
          · simp only [beq_false_of_ne hvd, Bool.false_eq_true, ↓reduceIte] at hIn2
            change eqHas (eqKillLoc ast.eqs (.reg (hpRegOf abi))) v l = true at hIn2
            rw [eqHas_eqKillLoc ast.eqs hSat.eqWf (.reg (hpRegOf abi)) v l] at hIn2
            by_cases hlhp : l = .reg (hpRegOf abi)
            · subst hlhp; simp at hIn2
            · simp only [beq_false_of_ne hlhp, Bool.false_eq_true, ↓reduceIte] at hIn2
              obtain ⟨oldV, hEnv, hRel⟩ := hSat.eqSound v l hIn2
              exact ⟨oldV, by simp [beq_false_of_ne hvd, hEnv],
                     by simp [locWrite, beq_false_of_ne hld, beq_false_of_ne hlhp, hRel]⟩
    slotWf := slotWf_update abi pFn.layout ast.slots lDst sk hSat.slotWf
    slotSound := slotSound_update abi pFn.layout ast.slots hSat.slotWf
      (locWrite pSt.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat newPHeap.hp))) lDst valP sk
      (fun l idx hIdx hSafe => by
        have hneHp : l ≠ .reg (hpRegOf abi) := by
          intro hEq; subst hEq; rw [hDisj.2.2.2.2.1 pFn.layout] at hIdx; cases hIdx
        simp [locWrite, beq_false_of_ne hneHp]
        exact hSat.slotSound l idx hIdx hSafe)
      hSlotNew
    flagSound := fun _ _ _ h => by cases h
    gcCountEq := hSat.gcCountEq
    gcCountLe := hSat.gcCountLe
    extraArgcEq := hSat.extraArgcEq
    extraArgcLe := hSat.extraArgcLe
    framedEq := hSat.framedEq
    heapRel := hHeapNew
    ioEq := hSat.ioEq
    gcIdxEq := hSat.gcIdxEq
    constDomInv := fun v defBlk c hUC hDom hNe => by
      have hvd : v ≠ dst := by
        intro hEq; subst hEq
        have hSnd := (collectConstDefs_sound vFn v defBlk c hUC).2 vBlk hvBlk vi hvi hDefIn
        exact hNe hSnd.1.symm
      simpa [beq_false_of_ne hvd] using hSat.constDomInv v defBlk c hUC hDom hNe
    constSeenInv := hSeenNew
    mvCountInv := hSat.mvCountInv
    mvMarkerInv := hSat.mvMarkerInv
    rawMvClean := hSat.rawMvClean
    hpRegInv := fun _ => by
      simp [locWrite, beq_false_of_ne (Ne.symm hNeHp)]
    hlRegInv := fun _ => by
      have hneHlHp : PhysLoc.reg (hlRegOf abi) ≠ .reg (hpRegOf abi) := fun h => hDisj.1 (PhysLoc.reg.inj h).symm
      rw [hHlSame]
      simp [locWrite, beq_false_of_ne (Ne.symm hNeHl), beq_false_of_ne hneHlHp]
      exact hSat.hlRegInv (by simp [hNhrOff])
    nhrSaved12Inv := fun hCond => by simp [hNhrOff] at hCond
    nhrSaved13Inv := fun hCond => by simp [hNhrOff] at hCond
    protectedTcInv := protectedTc_preserve_locWrite pFn.layout
      (locWrite pSt.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat newPHeap.hp))) lDst valP hNotProt
      (fun off hOut => by simp [locWrite, hSat.protectedTcInv off hOut])
  }

private theorem flagSound_killFlagVar (vSt : VRegState) (pSt : PhysState) (fl : FlagEq)
    (dst : VarId) (valV : RtVal)
    (hOld : ∀ op va vb, fl = some (op, va, vb) →
      ∃ valA valB b, vSt.env va = some valA ∧ vSt.env vb = some valB ∧
      evalCmp op valA valB = some b ∧ pSt.flags = some b) :
    ∀ op va vb, killFlagVar fl dst = some (op, va, vb) →
      ∃ valA valB b,
        (if va == dst then some valV else vSt.env va) = some valA ∧
        (if vb == dst then some valV else vSt.env vb) = some valB ∧
        evalCmp op valA valB = some b ∧ pSt.flags = some b := by
  intro op va vb hFl
  cases hOldFl : fl with
  | none => rw [hOldFl] at hFl; simp [killFlagVar] at hFl
  | some triple =>
    rcases triple with ⟨op0, a0, b0⟩
    rw [hOldFl] at hFl
    dsimp only [killFlagVar] at hFl
    split at hFl <;> try cases hFl
    rename_i hNe
    have hna : (va == dst) = false := by
      cases h : (va == dst)
      · rfl
      · simp [h] at hNe
    have hnb : (vb == dst) = false := by
      cases h : (vb == dst)
      · rfl
      · simp [h] at hNe
    simp only [hna, hnb, Bool.false_eq_true, ↓reduceIte]
    exact hOld op va vb hOldFl

private theorem seenConsts_preserve_nonConst (abi : TargetAbiGc) (vFn : VRegFn) (derivedSet : NatSet)
    (vBlk : VRegBlock) (hvBlk : vBlk ∈ vFn.blocks) (vi : VRegInst) (hvi : vi ∈ vBlk.insts)
    (vSt : VRegState) (seen : NatMap Imm64) (dst : VarId) (valV : RtVal)
    (hDefIn : dst ∈ vregInstDef vi) (hNotConst : ∀ c, vi ≠ .constI64 dst c)
    (hOld : ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
      mapFind? seen v = some c →
      vSt.env v = some (immToRtVal c) ∧ valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c)) :
    ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
      mapFind? seen v = some c →
      (if v == dst then some valV else vSt.env v) = some (immToRtVal c) ∧
      valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c) := by
  intro v c hUC hSeen
  have hvd : v ≠ dst := by
    intro hEq; subst hEq
    have hSnd := (collectConstDefs_sound vFn v vBlk.bid c hUC).2 vBlk hvBlk vi hvi hDefIn
    exact hNotConst c hSnd.2
  simpa [beq_false_of_ne hvd] using hOld v c hUC hSeen

private theorem rtValToAddr?_relocDerived (ρ : GcReloc) (v : RtVal) (a : Nat)
    (h : rtValToAddr? v = some a) : rtValToAddr? (relocDerived ρ v) = some (ρ.fn a) := by
  cases v <;> simp only [rtValToAddr?] at h <;> try cases h
  · rfl
  · rfl

private theorem list_mapM_length {α β : Type} (f : α → Option β) (xs : List α) (ys : List β)
    (h : xs.mapM f = some ys) : ys.length = xs.length := by
  induction xs generalizing ys with
  | nil => simp [List.mapM] at h; cases h; rfl
  | cons x rest ih =>
    simp only [List.mapM_cons, bind, Option.bind] at h
    cases hx : f x with
    | none => simp [hx] at h
    | some y =>
      simp only [hx] at h
      cases hrest : rest.mapM f with
      | none => simp [hrest] at h
      | some ys' =>
        simp only [hrest] at h
        cases h
        simp [ih ys' hrest]

private theorem list_mapM_getElem? {α β : Type} (f : α → Option β) (xs : List α) (ys : List β)
    (h : xs.mapM f = some ys) (i : Nat) (x : α) (y : β)
    (hx : xs[i]? = some x) (hy : ys[i]? = some y) : f x = some y := by
  induction xs generalizing ys i with
  | nil => simp at hx
  | cons x0 rest ih =>
    simp only [List.mapM_cons, bind, Option.bind] at h
    cases hf0 : f x0 with
    | none => simp [hf0] at h
    | some y0 =>
      simp only [hf0] at h
      cases hrest : rest.mapM f with
      | none => simp [hrest] at h
      | some ys' =>
        simp only [hrest] at h
        cases h
        cases i with
        | zero => simp at hx hy; subst hx; subst hy; exact hf0
        | succ i' => exact ih ys' hrest i' hx hy

private theorem checkCallArgsAux_get (abi : TargetAbiGc) (eqs : EqSet) (idx : Nat) (args : List VarId)
    (h : checkCallArgsAux abi eqs idx args = true) (i : Nat) (a : VarId)
    (ha : args[i]? = some a) : eqHas eqs a (argLocOf abi (idx + i)) = true := by
  induction args generalizing idx i with
  | nil => simp at ha
  | cons a0 rest ih =>
    simp only [checkCallArgsAux, Bool.and_eq_true] at h
    cases i with
    | zero => simp at ha; subst ha; simpa using h.1
    | succ i' =>
      have hrec := ih (idx + 1) h.2 i' ha
      have harith : idx + 1 + i' = idx + (i' + 1) := by omega
      rwa [harith] at hrec

private theorem checkRetValsAux_get (abi : TargetAbiGc) (eqs : EqSet) (idx : Nat) (vals : List VarId)
    (h : checkRetValsAux abi eqs idx vals = true) (i : Nat) (v : VarId)
    (hv : vals[i]? = some v) : eqHas eqs v (retLocOf abi (idx + i)) = true := by
  induction vals generalizing idx i with
  | nil => simp at hv
  | cons v0 rest ih =>
    simp only [checkRetValsAux, Bool.and_eq_true] at h
    cases i with
    | zero => simp at hv; subst hv; simpa using h.1
    | succ i' =>
      have hrec := ih (idx + 1) h.2 i' hv
      have harith : idx + 1 + i' = idx + (i' + 1) := by omega
      rwa [harith] at hrec

private theorem zip_all_getElem? {α β : Type} (p : α → β → Bool) (xs : List α) (ys : List β)
    (h : (xs.zip ys).all (fun ab => p ab.1 ab.2) = true) (i : Nat) (a : α) (b : β)
    (ha : xs[i]? = some a) (hb : ys[i]? = some b) : p a b = true := by
  induction xs generalizing ys i with
  | nil => simp at ha
  | cons x rest ih =>
    cases ys with
    | nil => simp at hb
    | cons y restY =>
      simp only [List.zip_cons_cons, List.all_cons, Bool.and_eq_true] at h
      cases i with
      | zero => simp at ha hb; subst ha; subst hb; exact h.1
      | succ i' => exact ih restY h.2 i' ha hb

private theorem retLocOf_inj (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (j1 j2 : Nat) (h1 : j1 < maxRetArity abi .normalTc) (h2 : j2 < maxRetArity abi .normalTc)
    (hEq : retLocOf abi j1 = retLocOf abi j2) : j1 = j2 := by
  unfold isValidTargetAbi at hAbi
  simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
  rcases hAbi with rfl | rfl
  · have hb1 : j1 < 8 := h1
    have hb2 : j2 < 8 := h2
    rcases (show j1 = 0 ∨ j1 = 1 ∨ j1 = 2 ∨ j1 = 3 ∨ j1 = 4 ∨ j1 = 5 ∨ j1 = 6 ∨ j1 = 7 by omega) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    rcases (show j2 = 0 ∨ j2 = 1 ∨ j2 = 2 ∨ j2 = 3 ∨ j2 = 4 ∨ j2 = 5 ∨ j2 = 6 ∨ j2 = 7 by omega) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    simp [retLocOf, x64AbiGc] at hEq <;> rfl
  · have hb1 : j1 < 12 := h1
    have hb2 : j2 < 12 := h2
    -- Split `j1 < 8` vs `j1 ≥ 8` directly without needing `interval_cases`!
    unfold retLocOf at hEq
    by_cases hlt1 : j1 < 8
    · by_cases hlt2 : j2 < 8
      · have g1 : a64AbiGc.retRegs[j1]? = some j1 := by
          rcases (show j1 = 0 ∨ j1 = 1 ∨ j1 = 2 ∨ j1 = 3 ∨ j1 = 4 ∨ j1 = 5 ∨ j1 = 6 ∨ j1 = 7 by omega) with
            rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
        have g2 : a64AbiGc.retRegs[j2]? = some j2 := by
          rcases (show j2 = 0 ∨ j2 = 1 ∨ j2 = 2 ∨ j2 = 3 ∨ j2 = 4 ∨ j2 = 5 ∨ j2 = 6 ∨ j2 = 7 by omega) with
            rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
        rw [g1, g2] at hEq; cases hEq; rfl
      · have g1 : ∃ r, a64AbiGc.retRegs[j1]? = some r := by
          rcases (show j1 = 0 ∨ j1 = 1 ∨ j1 = 2 ∨ j1 = 3 ∨ j1 = 4 ∨ j1 = 5 ∨ j1 = 6 ∨ j1 = 7 by omega) with
            rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> exact ⟨_, rfl⟩
        have g2 : a64AbiGc.retRegs[j2]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
        obtain ⟨r, hr⟩ := g1; rw [hr, g2] at hEq; cases hEq
    · by_cases hlt2 : j2 < 8
      · have g1 : a64AbiGc.retRegs[j1]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
        have g2 : ∃ r, a64AbiGc.retRegs[j2]? = some r := by
          rcases (show j2 = 0 ∨ j2 = 1 ∨ j2 = 2 ∨ j2 = 3 ∨ j2 = 4 ∨ j2 = 5 ∨ j2 = 6 ∨ j2 = 7 by omega) with
            rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> exact ⟨_, rfl⟩
        obtain ⟨r, hr⟩ := g2; rw [g1, hr] at hEq; cases hEq
      · have g1 : a64AbiGc.retRegs[j1]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
        have g2 : a64AbiGc.retRegs[j2]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
        rw [g1, g2] at hEq; simp [a64AbiGc] at hEq; omega

private theorem listDistinctAux_not_mem (seen : NatSet) (xs : List Nat) (x : Nat)
    (hDist : listDistinctAux seen xs = true) (hIn : setContains seen x = true) : x ∉ xs := by
  induction xs generalizing seen with
  | nil => simp
  | cons y rest ih =>
    simp only [listDistinctAux] at hDist
    split at hDist <;> try cases hDist
    rename_i hNotSeen
    intro hMem
    rcases List.mem_cons.mp hMem with rfl | hTail
    · exact hNotSeen hIn
    · apply ih (setAdd seen y) hDist _ hTail
      unfold setContains setAdd
      rw [mapFind?_mapInsert]
      by_cases hxy : x = y
      · subst hxy; simp
      · simp [beq_false_of_ne hxy]; exact hIn

private theorem varsDistinct_nodup (xs : List VarId) (h : varsDistinct xs = true) : xs.Nodup := by
  have hAux : ∀ (seen : NatSet) (ys : List Nat), listDistinctAux seen ys = true → ys.Nodup := by
    intro seen ys
    induction ys generalizing seen with
    | nil => intro _; exact List.nodup_nil
    | cons y rest ih =>
      intro hd
      simp only [listDistinctAux] at hd
      split at hd <;> try cases hd
      refine List.nodup_cons.mpr ⟨?_, ih (setAdd seen y) hd⟩
      apply listDistinctAux_not_mem (setAdd seen y) rest y hd
      unfold setContains setAdd; rw [mapFind?_mapInsert]; simp
  exact hAux .empty xs h

private theorem retLocOf_in_clob (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (maxExtra j : Nat) (hj : j < maxRetArity abi .normalTc) :
    retLocOf abi j ∈ (callerSavedRegs abi).map PhysLoc.reg ++ tcMvLocs ++ tcExtraLocs maxExtra := by
  unfold isValidTargetAbi at hAbi
  simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
  rcases hAbi with rfl | rfl
  · rcases (show j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 by
      simp [maxRetArity, x64AbiGc] at hj; omega) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals simp [retLocOf, callerSavedRegs, tcMvLocs, x64AbiGc]
  · rcases (show j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨
                 j = 8 ∨ j = 9 ∨ j = 10 ∨ j = 11 by
      simp [maxRetArity, a64AbiGc] at hj; omega) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals simp [retLocOf, callerSavedRegs, tcMvLocs, a64AbiGc]

/-- Helper: foldl updating `vSt.env` on zipped `(rets, retVals)` with distinct `rets`. -/
private theorem foldl_env_bind_distinct (rets : List VarId) (retVals : List RtVal)
    (env : VarId → Option RtVal) (hLen : retVals.length = rets.length) (hNodup : rets.Nodup) :
    (∀ (j : Nat) (v : VarId) (rv : RtVal),
      rets[j]? = some v → retVals[j]? = some rv →
      (rets.zip retVals).foldl (fun f p => fun x => if x == p.1 then some p.2 else f x) env v = some rv) ∧
    (∀ v, v ∉ rets →
      (rets.zip retVals).foldl (fun f p => fun x => if x == p.1 then some p.2 else f x) env v = env v) := by
  induction rets generalizing retVals env with
  | nil =>
    cases retVals with
    | nil => exact ⟨fun _ _ _ h => by simp at h, fun _ _ => rfl⟩
    | cons _ _ => simp at hLen
  | cons r0 rest ih =>
    cases retVals with
    | nil => simp at hLen
    | cons v0 restV =>
      simp only [List.length_cons, Nat.succ.injEq] at hLen
      obtain ⟨hNotIn, hNdRest⟩ := List.nodup_cons.mp hNodup
      simp only [List.zip_cons_cons, List.foldl_cons]
      obtain ⟨hBind, hKeep⟩ := ih restV (fun x => if x == r0 then some v0 else env x) hLen hNdRest
      refine ⟨fun j v rv hr hv => ?_, fun v hNot => ?_⟩
      · cases j with
        | zero =>
          simp at hr hv; subst hr; subst hv
          rw [hKeep r0 hNotIn]; simp
        | succ j' => exact hBind j' v rv hr hv
      · have hne : v ≠ r0 := fun h => hNot (h ▸ List.mem_cons_self)
        have hNotR : v ∉ rest := fun h => hNot (List.mem_cons_of_mem _ h)
        rw [hKeep v hNotR]; simp [beq_false_of_ne hne]

/-- Helper: foldl updating `pSt.loc` on indexed `retVals` using `retLocOf abi`. -/
private theorem foldl_loc_bind_rets (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (retVals : List RtVal) (startIdx : Nat) (loc0 : PhysLoc → RtVal)
    (hBound : startIdx + retVals.length ≤ maxRetArity abi .normalTc) :
    let res := (retVals.foldl (fun (acc : (PhysLoc → RtVal) × Nat) rv =>
      (locWrite acc.1 (retLocOf abi acc.2) rv, acc.2 + 1)) (loc0, startIdx)).1
    (∀ (j : Nat) (rv : RtVal), retVals[j]? = some rv → res (retLocOf abi (startIdx + j)) = rv) ∧
    (∀ l, (∀ j, j < retVals.length → l ≠ retLocOf abi (startIdx + j)) → res l = loc0 l) := by
  induction retVals generalizing startIdx loc0 with
  | nil => exact ⟨fun _ _ h => by simp at h, fun _ _ => rfl⟩
  | cons rv0 rest ih =>
    simp only [List.length_cons] at hBound
    simp only [List.foldl_cons]
    obtain ⟨hBind, hKeep⟩ := ih (startIdx + 1) (locWrite loc0 (retLocOf abi startIdx) rv0) (by omega)
    refine ⟨fun j rv hj => ?_, fun l hNe => ?_⟩
    · cases j with
      | zero =>
        simp at hj; subst hj
        have hNotIn : ∀ j', j' < rest.length → retLocOf abi (startIdx + 0) ≠ retLocOf abi (startIdx + 1 + j') := by
          intro j' hj' hEq
          have := retLocOf_inj abi hAbi (startIdx + 0) (startIdx + 1 + j') (by omega) (by omega) hEq
          omega
        rw [hKeep _ hNotIn]
        simp [locWrite]
      | succ j' =>
        have harith : startIdx + (j' + 1) = startIdx + 1 + j' := by omega
        rw [harith]
        exact hBind j' rv hj
    · have hNotRest : ∀ j', j' < rest.length → l ≠ retLocOf abi (startIdx + 1 + j') := by
        intro j' hj'
        have hlt : j' + 1 < (rv0 :: rest).length := by simp; omega
        have := hNe (j' + 1) hlt
        have harith : startIdx + (j' + 1) = startIdx + 1 + j' := by omega
        rwa [← harith]
      rw [hKeep l hNotRest]
      have hne0 := hNe 0 (by simp)
      simp only [Nat.add_zero] at hne0
      simp [locWrite, beq_false_of_ne hne0]

/-- Helper: foldl binding `(rets, retLocOf)` into `EqSet`. -/
private theorem foldl_eqAdd_rets (abi : TargetAbiGc) (rets : List VarId) (startIdx : Nat) (e : EqSet)
    (hwf : EqSet.wf e) :
    let res := (rets.foldl (fun (acc : EqSet × Nat) vRet =>
      (eqAdd acc.1 vRet (retLocOf abi acc.2), acc.2 + 1)) (e, startIdx)).1
    EqSet.wf res ∧
    ∀ v l, eqHas res v l = true →
      (∃ j, rets[j]? = some v ∧ l = retLocOf abi (startIdx + j)) ∨ eqHas e v l = true := by
  induction rets generalizing startIdx e with
  | nil => exact ⟨hwf, fun _ _ h => Or.inr h⟩
  | cons r0 rest ih =>
    simp only [List.foldl_cons]
    have hwf1 := eqAddKey_wf e r0 (retLocOf abi startIdx).toKey hwf
    obtain ⟨hwfEnd, hMem⟩ := ih (startIdx + 1) (eqAdd e r0 (retLocOf abi startIdx)) hwf1
    refine ⟨hwfEnd, fun v l hHas => ?_⟩
    rcases hMem v l hHas with ⟨j, hj, hl⟩ | hIn1
    · left; refine ⟨j + 1, hj, ?_⟩; have harith : startIdx + (j + 1) = startIdx + 1 + j := by omega
      rw [harith]; exact hl
    · unfold eqHas eqAdd at hIn1
      rw [eqHasKey_eqAddKey] at hIn1
      by_cases hEq : v = r0 ∧ l = retLocOf abi startIdx
      · left; exact ⟨0, by simp [hEq.1], by simp [hEq.2]⟩
      · have hCond : (v == r0 && l.toKey == (retLocOf abi startIdx).toKey) = false := by
          by_cases hv : v = r0
          · subst hv
            have hne : l ≠ retLocOf abi startIdx := fun hl => hEq ⟨rfl, hl⟩
            have hnk : l.toKey ≠ (retLocOf abi startIdx).toKey := fun hk => hne (PhysLoc.toKey_injective l _ hk)
            simp [beq_false_of_ne hnk]
          · simp [beq_false_of_ne hv]
        simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hIn1
        right; exact hIn1

private theorem foldl_locWrite_not_mem (ls : List PhysLoc) (val0 : RtVal) (f : PhysLoc → RtVal) (l : PhysLoc)
    (hNot : l ∉ ls) :
    (ls.foldl (fun acc l' => locWrite acc l' val0) f) l = f l := by
  induction ls generalizing f with
  | nil => rfl
  | cons l0 rest ih =>
    have hne : l ≠ l0 := fun h => hNot (h ▸ List.mem_cons_self)
    have hNotR : l ∉ rest := fun h => hNot (List.mem_cons_of_mem _ h)
    simp only [List.foldl_cons]
    rw [ih (locWrite f l0 val0) hNotR]
    simp [locWrite, beq_false_of_ne hne]

private theorem foldl_locWrite_mem (ls : List PhysLoc) (val0 : RtVal) (f : PhysLoc → RtVal) (l : PhysLoc)
    (hMem : l ∈ ls) :
    (ls.foldl (fun acc l' => locWrite acc l' val0) f) l = val0 := by
  induction ls generalizing f with
  | nil => simp at hMem
  | cons l0 rest ih =>
    simp only [List.foldl_cons]
    rcases List.mem_cons.mp hMem with rfl | hTail
    · by_cases hInR : l ∈ rest
      · exact ih _ hInR
      · rw [foldl_locWrite_not_mem rest val0 _ l hInR]
        simp [locWrite]
    · exact ih _ hTail

/-- Paired instruction lockstep simulation: if `stepPairedInst` accepts `(vi, pi)` and
    `evalVRegInst` steps `vSt` to `vSt'`, then `evalPhysInst` steps `pSt` to `pSt'`
    (never hitting `.ub`!) preserving `EqSat`. -/
private theorem stepPairedInst_sim
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn)
    (wit : FnAllocWitness) (derivedSet : NatSet) (oracle : CallOracle) (sched : GcSched)
    (vBlk : VRegBlock) (hvBlk : vBlk ∈ vFn.blocks) (vi : VRegInst) (hvi : vi ∈ vBlk.insts)
    (pi : PhysInst) (ast ast' : AllocAbsState) (vSt vSt' : VRegState) (pSt : PhysState)
    (hAbi : isValidTargetAbi abi = true)
    (hOr : CallOracle.relocEquiv vMod oracle)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast vBlk.bid vSt pSt)
    (hCheck : stepPairedInst abi vMod vFn pFn derivedSet ast vi pi = some ast')
    (hVStep : evalVRegInst abi vFn derivedSet oracle vSt vi = some vSt') :
    ∃ pSt', evalPhysInst abi pFn oracle sched pSt pi = some pSt' ∧
      EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast' vBlk.bid vSt' pSt' := by
  cases vi <;> cases pi <;> simp only [stepPairedInst] at hCheck
  all_goals try cases hCheck
  · -- constI64
    rename_i dst c lDst c'
    split at hCheck; · cases hCheck
    rename_i hCond1
    have hcEq : c = c' := by
      cases h : (c == c')
      · simp [bne, h] at hCond1
      · exact beq_iff_eq.mp h
    subst hcEq
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    cases hCheck
    dsimp only [evalVRegInst] at hVStep
    split at hVStep; · cases hVStep
    rename_i hSafeOk
    cases hVStep
    have hMatches : valMatchesRep (effRepOf abi vFn derivedSet dst) (immToRtVal c) := by
      cases hrep : effRepOf abi vFn derivedSet dst with
      | val =>
        simp only [hrep, beq_self_eq_true, Bool.true_and, Bool.not_eq_true'] at hSafeOk
        cases hs : isGcSafeVal (immToRtVal c)
        · exact absurd hs hSafeOk
        · exact hs
      | raw => exact isRawScalarVal_immToRtVal c
      | derived => trivial
    refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
      eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk (.constI64 dst c) hvi
      ast vSt pSt hAbi hSat dst lDst (immToRtVal c) (immToRtVal c) _ _ pSt.flags _ vSt.heap pSt.heap
      hDestOk rfl rfl
      (by simp [vregInstDef])
      (valRel_immToRtVal _ _ c hMatches)
      (fun hSk => by
        have hS : isSafeImm c = true := by
          split at hSk
          · rename_i hc; simp only [Bool.and_eq_true] at hc; exact hc.1
          · cases hSk
        exact isGcSafeVal_immToRtVal c hS)
      (flagSound_killFlagVar vSt pSt ast.flagEq dst (immToRtVal c) hSat.flagSound)
      hSat.heapRel
      (fun v c0 hUC hSeen => by
        rw [mapFind?_mapInsert] at hSeen
        by_cases hvd : v = dst
        · subst hvd
          simp only [beq_self_eq_true, ↓reduceIte, Option.some.injEq] at hSeen
          subst hSeen
          exact ⟨by simp, hMatches⟩
        · simp only [beq_false_of_ne hvd, Bool.false_eq_true, ↓reduceIte] at hSeen
          simpa [beq_false_of_ne hvd] using hSat.constSeenInv v c0 hUC hSeen)⟩
  · -- copy
    rename_i dst src lDst lSrc
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hHasNeg hDerNeg
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lSrc] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lSrc] lSrc hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc
      · simp [h] at hHasNeg
      · rfl
    cases hCheck
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHas
    dsimp only [evalVRegInst] at hVStep
    simp only [hEnvSrc] at hVStep
    split at hVStep; · cases hVStep
    split at hVStep; · cases hVStep
    rename_i hValOk hRawOk
    cases hVStep
    have hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst) vSrc (pSt.loc lSrc) := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val =>
        have hSafe : isGcSafeVal vSrc = true := by
          simp only [hd, beq_self_eq_true, Bool.true_and, Bool.not_eq_true'] at hValOk
          cases hs : isGcSafeVal vSrc
          · exact absurd hs hValOk
          · rfl
        cases hs : effRepOf abi vFn derivedSet src with
        | val => rw [hs] at hRelSrc; exact hRelSrc
        | raw => rw [hs] at hRelSrc; exact ⟨by rw [hRelSrc.1, relocVal_of_rawScalar _ _ hRelSrc.2], hSafe⟩
        | derived => simp [hd, hs] at hDerNeg
      | raw =>
        have hSrcRaw : effRepOf abi vFn derivedSet src = .raw := by
          cases hs : effRepOf abi vFn derivedSet src <;> simp [hd, hs] at hRawOk <;> rfl
        rw [hSrcRaw] at hRelSrc; exact hRelSrc
      | derived => exact valRel_eq_relocDerived _ _ _ _ hRelSrc
    refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
      eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk (.copy dst src) hvi
      ast vSt pSt hAbi hSat dst lDst vSrc (pSt.loc lSrc) _ _ pSt.flags _ vSt.heap pSt.heap
      hDestOk rfl rfl
      (by simp [vregInstDef]) hValRel
      (fun hSk => by
        have hBoth : effRepOf abi vFn derivedSet dst = .val ∧ effRepOf abi vFn derivedSet src = .val := by
          split at hSk
          · rename_i hc; simp only [Bool.and_eq_true, beq_iff_eq] at hc; exact hc
          · cases hSk
        rw [hBoth.2] at hRelSrc
        rw [hRelSrc.1, isGcSafeVal_relocVal]; exact hRelSrc.2)
      (flagSound_killFlagVar vSt pSt ast.flagEq dst vSrc hSat.flagSound)
      hSat.heapRel
      (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.copy dst src) hvi vSt ast.seenConsts dst vSrc
        (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- alu
    rename_i op dst a b op' lDst lA lB
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hHasNeg hNotVal
    have hOpEq : op = op' := by
      cases h : (op == op')
      · simp [bne, h] at hCond1
      · exact beq_iff_eq.mp h
    subst hOpEq
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lA, lB] = true := by
      cases h : pairedOperandsOk abi ast.framed [lA, lB] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrA : frameLocOk ast.framed lA = true := pairedOperandsOk_frameLocOk abi ast.framed [lA, lB] lA hOpsOk (by simp)
    have hFrB : frameLocOk ast.framed lB = true := pairedOperandsOk_frameLocOk abi ast.framed [lA, lB] lB hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHasA : eqHas ast.eqs a lA = true := by
      cases h : eqHas ast.eqs a lA
      · simp [h] at hHasNeg
      · rfl
    have hHasB : eqHas ast.eqs b lB = true := by
      cases h : eqHas ast.eqs b lB
      · simp [h] at hHasNeg
      · rfl
    cases hCheck
    obtain ⟨va, hEnvA, hRelA⟩ := hSat.eqSound a lA hHasA
    obtain ⟨vb, hEnvB, hRelB⟩ := hSat.eqSound b lB hHasB
    dsimp only [evalVRegInst] at hVStep
    split at hVStep; · cases hVStep
    simp only [hEnvA, hEnvB] at hVStep
    cases hAlu : evalAlu op va vb with
    | none => rw [hAlu] at hVStep; cases hVStep
    | some res =>
      rw [hAlu] at hVStep; cases hVStep
      have hAluP : evalAlu op (pSt.loc lA) (pSt.loc lB) = some res := by
        rw [valRel_eq_relocDerived _ _ _ _ hRelA, valRel_eq_relocDerived _ _ _ _ hRelB]
        unfold evalAlu at hAlu ⊢
        rw [rtValToI64?_relocDerived, rtValToI64?_relocDerived]
        exact hAlu
      have hResRaw : isRawScalarVal res = true := by
        unfold evalAlu at hAlu
        cases h1 : rtValToI64? va <;> cases h2 : rtValToI64? vb <;> simp [h1, h2] at hAlu
        subst hAlu; rfl
      have hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst) res res := by
        cases hd : effRepOf abi vFn derivedSet dst with
        | val => simp [hd] at hNotVal
        | raw => exact ⟨rfl, hResRaw⟩
        | derived => exact (relocDerived_of_rawScalar _ _ hResRaw).symm
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrA, physReadLoc_of_ok _ _ _ hFrB, hAluP, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.alu op dst a b) hvi ast vSt pSt hAbi hSat dst lDst res res .rawVal none none ast.seenConsts vSt.heap pSt.heap
        hDestOk rfl rfl
        (by simp [vregInstDef]) hValRel (fun h => by cases h) (fun _ _ _ h => by cases h)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.alu op dst a b) hvi vSt ast.seenConsts dst res
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- cmp
    rename_i op a b op' lA lB
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hHasNeg
    have hOpEq : op = op' := by
      cases h : (op == op')
      · simp [bne, h] at hCond1
      · exact beq_iff_eq.mp h
    subst hOpEq
    have hOpsOk : pairedOperandsOk abi ast.framed [lA, lB] = true := by
      cases h : pairedOperandsOk abi ast.framed [lA, lB] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrA : frameLocOk ast.framed lA = true := pairedOperandsOk_frameLocOk abi ast.framed [lA, lB] lA hOpsOk (by simp)
    have hFrB : frameLocOk ast.framed lB = true := pairedOperandsOk_frameLocOk abi ast.framed [lA, lB] lB hOpsOk (by simp)
    have hHasA : eqHas ast.eqs a lA = true := by
      cases h : eqHas ast.eqs a lA
      · simp [h] at hHasNeg
      · rfl
    have hHasB : eqHas ast.eqs b lB = true := by
      cases h : eqHas ast.eqs b lB
      · simp [h] at hHasNeg
      · rfl
    cases hCheck
    obtain ⟨va, hEnvA, hRelA⟩ := hSat.eqSound a lA hHasA
    obtain ⟨vb, hEnvB, hRelB⟩ := hSat.eqSound b lB hHasB
    dsimp only [evalVRegInst] at hVStep
    simp only [hEnvA, hEnvB] at hVStep
    cases hCmp : evalCmp op va vb with
    | none => rw [hCmp] at hVStep; cases hVStep
    | some bres =>
      rw [hCmp] at hVStep; cases hVStep
      have hCmpP : evalCmp op (pSt.loc lA) (pSt.loc lB) = some bres := by
        rw [evalCmp_reloc _ op _ _ va _ vb _ hRelA hRelB, hCmp]
      refine ⟨{ pSt with flags := some bres },
        by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrA, physReadLoc_of_ok _ _ _ hFrB, hCmpP], ?_⟩
      refine { hSat with
        eqWf := eqKillLocs_wf ast.eqs _ hSat.eqWf
        eqSound := fun v l hHas => by
          obtain ⟨hIn, _⟩ := eqHas_eqKillLocs_imp ast.eqs hSat.eqWf _ v l hHas
          exact hSat.eqSound v l hIn
        flagSound := fun op0 va0 vb0 hFl => by
          cases hFl
          exact ⟨va, vb, bres, hEnvA, hEnvB, hCmp, rfl⟩
      }
  · -- select
    rename_i dst cond a b lDst lC lA lB
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hHasNeg hDerNeg
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lC, lA, lB] = true := by
      cases h : pairedOperandsOk abi ast.framed [lC, lA, lB] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrC : frameLocOk ast.framed lC = true := pairedOperandsOk_frameLocOk abi ast.framed [lC, lA, lB] lC hOpsOk (by simp)
    have hFrA : frameLocOk ast.framed lA = true := pairedOperandsOk_frameLocOk abi ast.framed [lC, lA, lB] lA hOpsOk (by simp)
    have hFrB : frameLocOk ast.framed lB = true := pairedOperandsOk_frameLocOk abi ast.framed [lC, lA, lB] lB hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHasC : eqHas ast.eqs cond lC = true := by
      cases h : eqHas ast.eqs cond lC with | false => simp [h] at hHasNeg | true => rfl
    have hHasA : eqHas ast.eqs a lA = true := by
      cases h : eqHas ast.eqs a lA with | false => simp [h] at hHasNeg | true => rfl
    have hHasB : eqHas ast.eqs b lB = true := by
      cases h : eqHas ast.eqs b lB with | false => simp [h] at hHasNeg | true => rfl
    cases hCheck
    obtain ⟨vc, hEnvC, hRelC⟩ := hSat.eqSound cond lC hHasC
    obtain ⟨va, hEnvA, hRelA⟩ := hSat.eqSound a lA hHasA
    obtain ⟨vb, hEnvB, hRelB⟩ := hSat.eqSound b lB hHasB
    dsimp only [evalVRegInst] at hVStep
    simp only [hEnvC, hEnvA, hEnvB] at hVStep
    cases hTr : rtValIsTruthy vc with
    | none => rw [hTr] at hVStep; cases hVStep
    | some bt =>
      simp only [hTr] at hVStep
      have hStepV : vSt' = { vSt with env := fun x => if x == dst then some (if bt then va else vb) else vSt.env x } ∧
          (effRepOf abi vFn derivedSet dst == .val → isGcSafeVal (if bt then va else vb) = true) ∧
          (effRepOf abi vFn derivedSet dst == .raw →
            effRepOf abi vFn derivedSet a = .raw ∧ effRepOf abi vFn derivedSet b = .raw) := by
        cases h1 : (effRepOf abi vFn derivedSet dst == .val && !isGcSafeVal (if bt then va else vb))
        · simp only [h1, Bool.false_eq_true, ↓reduceIte] at hVStep
          cases h2 : (effRepOf abi vFn derivedSet dst == .raw &&
              (effRepOf abi vFn derivedSet a != .raw || effRepOf abi vFn derivedSet b != .raw))
          · simp only [h2, Bool.false_eq_true, ↓reduceIte, Option.some.injEq] at hVStep
            refine ⟨hVStep.symm, fun hd => ?_, fun hd => ?_⟩
            · simp only [hd, Bool.true_and, Bool.not_eq_false'] at h1; exact h1
            · simp only [hd, Bool.true_and, Bool.or_eq_false_iff, bne_eq_false_iff_eq] at h2; exact h2
          · simp [h2] at hVStep
        · simp [h1] at hVStep
      obtain ⟨rfl, hValOk, hRawOk⟩ := hStepV
      have hTrP : rtValIsTruthy (pSt.loc lC) = some bt := by
        rw [valRel_eq_relocDerived _ _ _ _ hRelC, rtValIsTruthy_relocDerived, hTr]
      let resV := if bt then va else vb
      let resP := if bt then pSt.loc lA else pSt.loc lB
      have hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst) resV resP := by
        cases hd : effRepOf abi vFn derivedSet dst with
        | val =>
          have hSafe : isGcSafeVal resV = true := hValOk (by simp [hd])
          cases bt
          · simp only [resV, resP, Bool.false_eq_true, ↓reduceIte] at hSafe ⊢
            cases hb : effRepOf abi vFn derivedSet b with
            | val => rw [hb] at hRelB; exact hRelB
            | raw => rw [hb] at hRelB; exact ⟨by rw [hRelB.1, relocVal_of_rawScalar _ _ hRelB.2], hSafe⟩
            | derived => simp [hd, hb] at hDerNeg
          · simp only [resV, resP, ↓reduceIte] at hSafe ⊢
            cases ha : effRepOf abi vFn derivedSet a with
            | val => rw [ha] at hRelA; exact hRelA
            | raw => rw [ha] at hRelA; exact ⟨by rw [hRelA.1, relocVal_of_rawScalar _ _ hRelA.2], hSafe⟩
            | derived => simp [hd, ha] at hDerNeg
        | raw =>
          have hBothRaw := hRawOk (by simp [hd])
          cases bt
          · simp only [resV, resP, Bool.false_eq_true, ↓reduceIte]; rw [hBothRaw.2] at hRelB; exact hRelB
          · simp only [resV, resP, ↓reduceIte]; rw [hBothRaw.1] at hRelA; exact hRelA
        | derived =>
          cases bt
          · simp only [resV, resP, Bool.false_eq_true, ↓reduceIte]; exact valRel_eq_relocDerived _ _ _ _ hRelB
          · simp only [resV, resP, ↓reduceIte]; exact valRel_eq_relocDerived _ _ _ _ hRelA
      have hStepP : evalPhysInst abi pFn oracle sched pSt (.pSelect lDst lC lA lB) =
          some { pSt with loc := locWrite pSt.loc lDst resP } := by
        cases bt <;> simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrC, physReadLoc_of_ok _ _ _ hFrA,
          physReadLoc_of_ok _ _ _ hFrB, hTrP, resP, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst]
      refine ⟨_, hStepP, eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.select dst cond a b) hvi ast vSt pSt hAbi hSat dst lDst resV resP _ _ pSt.flags _ vSt.heap pSt.heap
        hDestOk rfl rfl
        (by simp [vregInstDef]) hValRel
        (fun hSk => by
          have hAllV : effRepOf abi vFn derivedSet dst = .val ∧
                       effRepOf abi vFn derivedSet a = .val ∧ effRepOf abi vFn derivedSet b = .val := by
            split at hSk
            · rename_i hc; simp only [Bool.and_eq_true, beq_iff_eq] at hc; exact ⟨hc.1.1, hc.1.2, hc.2⟩
            · cases hSk
          rw [hAllV.2.1] at hRelA; rw [hAllV.2.2] at hRelB
          cases bt
          · simp only [resP, Bool.false_eq_true, ↓reduceIte]; rw [hRelB.1, isGcSafeVal_relocVal]; exact hRelB.2
          · simp only [resP, ↓reduceIte]; rw [hRelA.1, isGcSafeVal_relocVal]; exact hRelA.2)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst resV hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.select dst cond a b) hvi vSt ast.seenConsts dst resV
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- addr
    rename_i dst base lDst lBase
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hHasNeg hDerNeg
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lBase] = true := by
      cases h : pairedOperandsOk abi ast.framed [lBase] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrBase : frameLocOk ast.framed lBase = true := pairedOperandsOk_frameLocOk abi ast.framed [lBase] lBase hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs base lBase = true := by
      cases h : eqHas ast.eqs base lBase with | false => simp [h] at hHasNeg | true => rfl
    have hDstDer : effRepOf abi vFn derivedSet dst = .derived := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val => simp [hd] at hDerNeg
      | raw => simp [hd] at hDerNeg
      | derived => rfl
    cases hCheck
    obtain ⟨vBase, hEnvBase, hRelBase⟩ := hSat.eqSound base lBase hHas
    dsimp only [evalVRegInst] at hVStep
    simp only [hEnvBase] at hVStep
    cases vBase with
    | heapObj a =>
      cases hVStep
      have hLocBase : pSt.loc lBase = .heapObj ((cumReloc sched vSt.gcIdx).fn a) :=
        valRel_eq_relocDerived _ _ _ _ hRelBase
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrBase, hLocBase, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.addr dst base) hvi ast vSt pSt hAbi hSat dst lDst (.rawPtr a) (.rawPtr ((cumReloc sched vSt.gcIdx).fn a))
        .rawVal _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef])
        (by rw [hDstDer]; rfl) (fun h => by cases h)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst (.rawPtr a) hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.addr dst base) hvi vSt ast.seenConsts dst (.rawPtr a)
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
    | _ => cases hVStep
  · -- allocVal (collecting safepoint + bump hp!)
    rename_i dst words lDst words'
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hDstValNeg
    have hWEq : words = words' := by
      cases h : (words == words') with | false => simp [bne, h] at hCond1 | true => exact beq_iff_eq.mp h
    subst hWEq
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hDstVal : effRepOf abi vFn derivedSet dst = .val := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val => rfl
      | raw => simp [hd] at hDstValNeg
      | derived => simp [hd] at hDstValNeg
    cases hSafe : applyCollectingSafepoint abi vFn pFn derivedSet ast with
    | none => rw [hSafe] at hCheck; cases hCheck
    | some ast1 =>
      rw [hSafe] at hCheck; cases hCheck
      cases hVStep
      have hNhrOff : pFn.nhr.enabled = false := by
        unfold applyCollectingSafepoint at hSafe
        cases h : pFn.nhr.enabled with | true => simp [h] at hSafe | false => rfl
      have hNhrSame : ast1.framed = ast.framed ∧ ast1.nhrInitDone = ast.nhrInitDone ∧ ast1.nhrRestored = ast.nhrRestored := by
        dsimp only [applyCollectingSafepoint] at hSafe
        split at hSafe; · cases hSafe
        split at hSafe; · cases hSafe
        split at hSafe; · cases hSafe
        split at hSafe; · cases hSafe
        cases hSafe; exact ⟨rfl, rfl, rfl⟩
      have hDestOk1 : pairedDestOkAt abi pFn.layout pFn.nhr ast1.framed ast1.nhrInitDone ast1.nhrRestored lDst = true := by
        rw [hNhrSame.1, hNhrSame.2.1, hNhrSame.2.2]; exact hDestOk
      have hMatchP : heapRegsMatch abi pSt = true := by
        simp [heapRegsMatch, hSat.hpRegInv (by simp [hNhrOff]), hSat.hlRegInv (by simp [hNhrOff])]
      obtain ⟨pSt1, hGcOk, hSat1⟩ := applyCollectingSafepoint_sim abi vFn pFn wit derivedSet
        (collectConstDefs vFn) sched vBlk.bid hAbi ast ast1 vSt pSt hSat hSafe
      have hPFr1 : pSt1.framed = ast.framed := hSat1.framedEq.trans hNhrSame.1
      have hHpEq : pSt1.heap.hp = vSt.heap.hp := hSat1.heapRel.1
      have hPAddr : (List.range (pSt.gcIdx + 1)).foldl (fun a k => (sched k).fn a) pSt1.heap.hp =
          (cumReloc sched (vSt.gcIdx + 1)).fn vSt.heap.hp := by
        rw [hSat.gcIdxEq, hHpEq, cumReloc_fn_eq_foldl]
      have hStepP : evalPhysInst abi pFn oracle sched pSt (.pAllocVal lDst words) =
          some { pSt1 with
            loc := locWrite (locWrite pSt1.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat (pSt1.heap.hp + words + 1))))
                     lDst (.heapObj ((cumReloc sched (vSt.gcIdx + 1)).fn vSt.heap.hp))
            heap := { pSt1.heap with hp := pSt1.heap.hp + words + 1 }
            flags := none } := by
        dsimp only [evalPhysInst]
        simp only [hMatchP, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hGcOk, hPAddr, hPFr1,
          physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst]
      have hHeapNew : heapStateRel (cumReloc sched (vSt.gcIdx + 1))
          { vSt.heap with hp := vSt.heap.hp + words + 1 }
          { pSt1.heap with hp := pSt1.heap.hp + words + 1 } :=
        ⟨by simp [hSat1.heapRel.1], hSat1.heapRel.2.1, hSat1.heapRel.2.2⟩
      refine ⟨_, hStepP, eqSat_allocDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.allocVal dst words) hvi ast1 { vSt with gcIdx := vSt.gcIdx + 1 } pSt1 hAbi hNhrOff hSat1
        dst lDst (.heapObj vSt.heap.hp) (.heapObj ((cumReloc sched (vSt.gcIdx + 1)).fn vSt.heap.hp))
        .valSafe { vSt.heap with hp := vSt.heap.hp + words + 1 } { pSt1.heap with hp := pSt1.heap.hp + words + 1 }
        hDestOk1 rfl (by simp [vregInstDef])
        (by rw [hDstVal]; exact ⟨rfl, rfl⟩) (fun _ => rfl) hHeapNew
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.allocVal dst words) hvi
          { vSt with gcIdx := vSt.gcIdx + 1 } ast1.seenConsts dst (.heapObj vSt.heap.hp)
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat1.constSeenInv)⟩
  · -- allocRawPtr
    rename_i dst words lDst words'
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hDstDerNeg
    have hWEq : words = words' := by
      cases h : (words == words') with | false => simp [bne, h] at hCond1 | true => exact beq_iff_eq.mp h
    subst hWEq
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hNhrOff : pFn.nhr.enabled = false := by
      cases h : pFn.nhr.enabled with | true => simp [h] at hDstDerNeg | false => rfl
    have hDstDer : effRepOf abi vFn derivedSet dst = .derived := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val => simp [hd] at hDstDerNeg
      | raw => simp [hd] at hDstDerNeg
      | derived => rfl
    cases hCheck; cases hVStep
    have hMatchP : heapRegsMatch abi pSt = true := by
      simp [heapRegsMatch, hSat.hpRegInv (by simp [hNhrOff]), hSat.hlRegInv (by simp [hNhrOff])]
    have hPAddr : (List.range pSt.gcIdx).foldl (fun a k => (sched k).fn a) pSt.heap.hp =
        (cumReloc sched vSt.gcIdx).fn vSt.heap.hp := by
      rw [hSat.gcIdxEq, hSat.heapRel.1, cumReloc_fn_eq_foldl]
    have hStepP : evalPhysInst abi pFn oracle sched pSt (.pAllocRawPtr lDst words) =
        some { pSt with
          loc := locWrite (locWrite pSt.loc (.reg (hpRegOf abi)) (.rawWord (Int.ofNat (pSt.heap.hp + words + 1))))
                   lDst (.rawPtr ((cumReloc sched vSt.gcIdx).fn vSt.heap.hp))
          heap := { pSt.heap with hp := pSt.heap.hp + words + 1 }
          flags := none } := by
      dsimp only [evalPhysInst]
      simp only [hMatchP, Bool.not_true, Bool.false_eq_true, ↓reduceIte, hPAddr, hSat.framedEq,
        physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst]
    have hHeapNew : heapStateRel (cumReloc sched vSt.gcIdx)
        { vSt.heap with hp := vSt.heap.hp + words + 1 }
        { pSt.heap with hp := pSt.heap.hp + words + 1 } :=
      ⟨by simp [hSat.heapRel.1], hSat.heapRel.2.1, hSat.heapRel.2.2⟩
    refine ⟨_, hStepP, eqSat_allocDef abi vFn pFn wit derivedSet sched vBlk hvBlk
      (.allocRawPtr dst words) hvi ast vSt pSt hAbi hNhrOff hSat dst lDst
      (.rawPtr vSt.heap.hp) (.rawPtr ((cumReloc sched vSt.gcIdx).fn vSt.heap.hp))
      .rawVal { vSt.heap with hp := vSt.heap.hp + words + 1 } { pSt.heap with hp := pSt.heap.hp + words + 1 }
      hDestOk rfl (by simp [vregInstDef])
      (by rw [hDstDer]; rfl) (fun h => by cases h) hHeapNew
      (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.allocRawPtr dst words) hvi
        vSt ast.seenConsts dst (.rawPtr vSt.heap.hp)
        (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- ptrToI64
    rename_i dst src lDst lSrc
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hCond2
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lSrc] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lSrc] lSrc hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc with | false => simp [h] at hCond2 | true => rfl
    have hDstDer : effRepOf abi vFn derivedSet dst = .derived := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val => simp [hd] at hCond2
      | raw => simp [hd] at hCond2
      | derived => rfl
    cases hCheck
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHas
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvSrc] at hVStep
    cases vSrc with
    | rawPtr a =>
      cases hVStep
      have hLocSrc : pSt.loc lSrc = .rawPtr ((cumReloc sched vSt.gcIdx).fn a) :=
        valRel_eq_relocDerived _ _ _ _ hRelSrc
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, hLocSrc, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.ptrToI64 dst src) hvi ast vSt pSt hAbi hSat dst lDst
        (.derivedBits a) (.derivedBits ((cumReloc sched vSt.gcIdx).fn a))
        .rawVal _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef])
        (by rw [hDstDer]; rfl) (fun h => by cases h)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst (.derivedBits a) hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.ptrToI64 dst src) hvi vSt ast.seenConsts dst (.derivedBits a)
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
    | _ => cases hVStep
  · -- i64ToPtr
    rename_i dst src lDst lSrc
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hCond2
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lSrc] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lSrc] lSrc hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc with | false => simp [h] at hCond2 | true => rfl
    have hDstDer : effRepOf abi vFn derivedSet dst = .derived := by
      cases hd : effRepOf abi vFn derivedSet dst with
      | val => simp [hd] at hCond2
      | raw => simp [hd] at hCond2
      | derived => rfl
    cases hCheck
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHas
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvSrc] at hVStep
    cases vSrc with
    | derivedBits a =>
      cases hVStep
      have hLocSrc : pSt.loc lSrc = .derivedBits ((cumReloc sched vSt.gcIdx).fn a) :=
        valRel_eq_relocDerived _ _ _ _ hRelSrc
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, hLocSrc, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.i64ToPtr dst src) hvi ast vSt pSt hAbi hSat dst lDst
        (.rawPtr a) (.rawPtr ((cumReloc sched vSt.gcIdx).fn a))
        .rawVal _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef])
        (by rw [hDstDer]; rfl) (fun h => by cases h)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst (.rawPtr a) hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.i64ToPtr dst src) hvi vSt ast.seenConsts dst (.rawPtr a)
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
    | rawPtr a =>
      cases hVStep
      have hLocSrc : pSt.loc lSrc = .rawPtr ((cumReloc sched vSt.gcIdx).fn a) :=
        valRel_eq_relocDerived _ _ _ _ hRelSrc
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, hLocSrc, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.i64ToPtr dst src) hvi ast vSt pSt hAbi hSat dst lDst
        (.rawPtr a) (.rawPtr ((cumReloc sched vSt.gcIdx).fn a))
        .rawVal _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef])
        (by rw [hDstDer]; rfl) (fun h => by cases h)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst (.rawPtr a) hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.i64ToPtr dst src) hvi vSt ast.seenConsts dst (.rawPtr a)
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
    | _ => cases hVStep
  · -- valBits
    rename_i dst src ev lDst lSrc
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hCond2 hCond3
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lSrc] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lSrc] lSrc hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc with | false => simp [h] at hCond2 | true => rfl
    have hNotVal : effRepOf abi vFn derivedSet dst ≠ .val := by
      intro hd; simp [hd] at hCond2
    cases hCheck
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHas
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvSrc] at hVStep
    cases hVb : evalValBits ev vSrc with
    | none => rw [hVb] at hVStep; cases hVStep
    | some res =>
      rw [hVb] at hVStep; cases hVStep
      have hLocSrc : pSt.loc lSrc = relocDerived (cumReloc sched vSt.gcIdx) vSrc :=
        valRel_eq_relocDerived _ _ _ _ hRelSrc
      have hVbP : evalValBitsPhys (pSt.loc lSrc) = some (relocDerived (cumReloc sched vSt.gcIdx) res) := by
        rw [hLocSrc]
        cases ev <;> cases vSrc <;> simp only [evalValBits] at hVb <;> cases hVb <;> rfl
      have hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst)
          res (relocDerived (cumReloc sched vSt.gcIdx) res) := by
        cases hd : effRepOf abi vFn derivedSet dst with
        | val => exact absurd hd hNotVal
        | derived => rfl
        | raw =>
          cases ev with
          | unproved => simp [hd] at hCond3
          | tagCheckedNonPtr =>
            cases vSrc <;> simp only [evalValBits] at hVb <;> cases hVb <;> exact ⟨rfl, rfl⟩
          | knownFixnumKind =>
            cases vSrc <;> simp only [evalValBits] at hVb <;> cases hVb <;> exact ⟨rfl, rfl⟩
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, hVbP, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.valBits dst src ev) hvi ast vSt pSt hAbi hSat dst lDst res (relocDerived (cumReloc sched vSt.gcIdx) res)
        .rawVal _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef]) hValRel (fun h => by cases h)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst res hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.valBits dst src ev) hvi vSt ast.seenConsts dst res
          (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- loadMem
    rename_i dst base off lDst lBase off'
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hCond2
    have hOffEq : off = off' := by
      cases h : (off == off') with | false => simp [bne, h] at hCond1 | true => exact beq_iff_eq.mp h
    subst hOffEq
    have hDestOk : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst = true := by
      cases h : pairedDestOkAt abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst with
      | false => simp [h] at hCond1
      | true => rfl
    have hOpsOk : pairedOperandsOk abi ast.framed [lBase] = true := by
      cases h : pairedOperandsOk abi ast.framed [lBase] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrBase : frameLocOk ast.framed lBase = true := pairedOperandsOk_frameLocOk abi ast.framed [lBase] lBase hOpsOk (by simp)
    obtain ⟨hNotProt, hFrDst, _, _, _⟩ := editDestOkAt_props abi pFn.layout pFn.nhr ast.framed ast.nhrInitDone ast.nhrRestored lDst hAbi
      (pairedDestOkAt_implies_editDestOkAt _ _ _ _ _ _ _ hDestOk)
    have hHas : eqHas ast.eqs base lBase = true := by
      cases h : eqHas ast.eqs base lBase with | false => simp [h] at hCond2 | true => rfl
    have hNotDer : effRepOf abi vFn derivedSet dst ≠ .derived := by
      intro hd; simp [hd] at hCond2
    cases hCheck
    obtain ⟨vBase, hEnvBase, hRelBase⟩ := hSat.eqSound base lBase hHas
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvBase] at hVStep
    cases hAddr : rtValToAddr? vBase with
    | none => rw [hAddr] at hVStep; cases hVStep
    | some a =>
      simp only [hAddr] at hVStep
      split at hVStep; · cases hVStep
      split at hVStep; · cases hVStep
      rename_i hValOk hRawOk
      cases hVStep
      have hAddrP : rtValToAddr? (pSt.loc lBase) = some ((cumReloc sched vSt.gcIdx).fn a) := by
        rw [valRel_eq_relocDerived _ _ _ _ hRelBase]
        exact rtValToAddr?_relocDerived _ vBase a hAddr
      have hMemEq : pSt.heap.mem ((cumReloc sched vSt.gcIdx).fn a) off =
          relocVal (cumReloc sched vSt.gcIdx) (vSt.heap.mem a off) := hSat.heapRel.2.2 a off
      have hValRel : valRel (cumReloc sched vSt.gcIdx) (effRepOf abi vFn derivedSet dst)
          (vSt.heap.mem a off) (pSt.heap.mem ((cumReloc sched vSt.gcIdx).fn a) off) := by
        rw [hMemEq]
        cases hd : effRepOf abi vFn derivedSet dst with
        | derived => exact absurd hd hNotDer
        | val =>
          have hSafe : isGcSafeVal (vSt.heap.mem a off) = true := by
            simp only [hd, beq_self_eq_true, Bool.true_and, Bool.not_eq_true'] at hValOk
            cases hs : isGcSafeVal (vSt.heap.mem a off) with | false => exact absurd hs hValOk | true => rfl
          exact ⟨rfl, hSafe⟩
        | raw =>
          have hRaw : isRawScalarVal (vSt.heap.mem a off) = true := by
            simp only [hd, beq_self_eq_true, Bool.true_and] at hRawOk
            cases hmem : vSt.heap.mem a off <;> rw [hmem] at hRawOk <;> simp [rtValToI64?, isRawScalarVal] at hRawOk ⊢
          exact ⟨relocVal_of_rawScalar _ _ hRaw, hRaw⟩
      refine ⟨_, by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrBase, hAddrP, physWriteLoc_of_ok _ _ _ _ _ hNotProt hFrDst],
        eqSat_singleDef abi vFn pFn wit derivedSet sched vBlk hvBlk
        (.loadMem dst base off) hvi ast vSt pSt hAbi hSat dst lDst
        (vSt.heap.mem a off) (pSt.heap.mem ((cumReloc sched vSt.gcIdx).fn a) off)
        _ _ pSt.flags _ vSt.heap pSt.heap hDestOk rfl rfl (by simp [vregInstDef]) hValRel
        (fun hSk => by
          have hdVal : effRepOf abi vFn derivedSet dst = .val := by
            cases hrep : effRepOf abi vFn derivedSet dst with
            | val => rfl
            | raw => simp [hrep] at hSk
            | derived => simp [hrep] at hSk
          rw [hdVal] at hValRel
          rw [hValRel.1, isGcSafeVal_relocVal]; exact hValRel.2)
        (flagSound_killFlagVar vSt pSt ast.flagEq dst (vSt.heap.mem a off) hSat.flagSound)
        hSat.heapRel
        (seenConsts_preserve_nonConst abi vFn derivedSet vBlk hvBlk (.loadMem dst base off) hvi vSt ast.seenConsts dst
          (vSt.heap.mem a off) (by simp [vregInstDef]) (fun _ h => by cases h) hSat.constSeenInv)⟩
  · -- storeMem
    rename_i base src off lBase lSrc off'
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    split at hCheck; · cases hCheck
    rename_i hCond1 hCond2 hNotDer
    have hOffEq : off = off' := by
      cases h : (off == off') with | false => simp [bne, h] at hCond1 | true => exact beq_iff_eq.mp h
    subst hOffEq
    have hOpsOk : pairedOperandsOk abi ast.framed [lBase, lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lBase, lSrc] with
      | false => simp [h] at hCond1
      | true => rfl
    have hFrBase : frameLocOk ast.framed lBase = true := pairedOperandsOk_frameLocOk abi ast.framed [lBase, lSrc] lBase hOpsOk (by simp)
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lBase, lSrc] lSrc hOpsOk (by simp)
    have hHasBase : eqHas ast.eqs base lBase = true := by
      cases h : eqHas ast.eqs base lBase with | false => simp [h] at hCond2 | true => rfl
    have hHasSrc : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc with | false => simp [h] at hCond2 | true => rfl
    cases hCheck
    obtain ⟨vBase, hEnvBase, hRelBase⟩ := hSat.eqSound base lBase hHasBase
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHasSrc
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvBase, hEnvSrc] at hVStep
    cases hAddr : rtValToAddr? vBase with
    | none => rw [hAddr] at hVStep; cases hVStep
    | some a =>
      simp only [hAddr] at hVStep; cases hVStep
      have hAddrP : rtValToAddr? (pSt.loc lBase) = some ((cumReloc sched vSt.gcIdx).fn a) := by
        rw [valRel_eq_relocDerived _ _ _ _ hRelBase]
        exact rtValToAddr?_relocDerived _ vBase a hAddr
      have hSrcReloc : pSt.loc lSrc = relocVal (cumReloc sched vSt.gcIdx) vSrc := by
        cases hs : effRepOf abi vFn derivedSet src with
        | derived => simp [hs] at hNotDer
        | val => rw [hs] at hRelSrc; exact hRelSrc.1
        | raw => rw [hs] at hRelSrc; rw [hRelSrc.1, relocVal_of_rawScalar _ _ hRelSrc.2]
      refine ⟨{ pSt with heap := { pSt.heap with
        mem := fun a' o' => if a' == (cumReloc sched vSt.gcIdx).fn a && o' == off then pSt.loc lSrc else pSt.heap.mem a' o' } },
        by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrBase, physReadLoc_of_ok _ _ _ hFrSrc, hAddrP], ?_⟩
      refine { hSat with
        eqWf := eqKillLocs_wf ast.eqs _ hSat.eqWf
        eqSound := fun v l hHas => by
          obtain ⟨hIn, _⟩ := eqHas_eqKillLocs_imp ast.eqs hSat.eqWf _ v l hHas
          exact hSat.eqSound v l hIn
        heapRel := ⟨hSat.heapRel.1, hSat.heapRel.2.1, fun a' o' => by
          have hEqA : ((cumReloc sched vSt.gcIdx).fn a' == (cumReloc sched vSt.gcIdx).fn a) = (a' == a) :=
            Bool.eq_iff_iff.mpr (by simp only [beq_iff_eq]; exact ⟨fun h => (cumReloc sched vSt.gcIdx).inj h, fun h => by rw [h]⟩)
          simp only [hEqA]
          split
          · exact hSrcReloc
          · exact hSat.heapRel.2.2 a' o'⟩
      }
  · -- call (collecting OR non-collecting, with full-bank TC clobbering + trusted `sig.mayCollect`!)
    rename_i callee args rets mayCollect callee' argCount retCount mayCollect'
    have hDisj := heapRegs_abi_disjoint abi hAbi
    have hCallPre :
        pFn.nhr.enabled = false ∧
        callee = callee' ∧ argCount = args.length ∧ retCount = rets.length ∧ mayCollect = mayCollect' ∧
        ∃ sig ast1,
          lookupCalleeSig vMod callee = some sig ∧
          mayCollect = sig.mayCollect ∧
          sig.paramReps.length = args.length ∧
          sig.retReps.length = rets.length ∧
          rets.length ≤ maxRetArity abi .normalTc ∧
          checkCallArgs abi ast.eqs args = true ∧
          rets.Nodup ∧
          sig.paramReps.all (fun k => k != .derived) = true ∧
          (sig.retReps.drop abi.retRegs.length).all (fun k => k == .val) = true ∧
          (args.zip sig.paramReps).all (fun ap => effRepOf abi vFn derivedSet ap.1 == ap.2) = true ∧
          (rets.zip sig.retReps).all (fun rp => effRepOf abi vFn derivedSet rp.1 == rp.2) = true ∧
          (if sig.mayCollect = true then applyCollectingSafepoint abi vFn pFn derivedSet ast
           else if slotAllValSafeRange (tcMvSlotStart abi pFn.layout) (tcExtraSlotStart abi pFn.layout) ast.slots = true
           then some ast else none) = some ast1 ∧
          ast' = { ast1 with
            eqs := (rets.foldl (fun (acc : EqSet × Nat) vRet =>
              (eqAdd acc.1 vRet (retLocOf abi acc.2), acc.2 + 1))
              (eqKillVars (eqKillLocs ast1.eqs ((callerSavedRegs abi).map PhysLoc.reg ++ abi.heapRegs.map PhysLoc.reg ++ tcMvLocs ++ tcExtraLocs pFn.layout.maxExtraArgc)) rets, 0)).1
            slots := tcMvLocs.foldl (fun s l => updateSlot abi pFn.layout s l .valSafe)
              (slotDropRange (tcExtraSlotStart abi pFn.layout)
                (tcExtraSlotStart abi pFn.layout + pFn.layout.maxExtraArgc) ast1.slots)
            flagEq := none, curExtraArgc := 0, mvCount := none, mvMarker := none } := by
      cases hNhr : pFn.nhr.enabled with
      | true => simp only [hNhr, ↓reduceIte] at hCheck; cases hCheck
      | false =>
        simp only [hNhr, Bool.false_eq_true, ↓reduceIte] at hCheck
        cases hMatch : (callee != callee' || argCount != args.length || retCount != rets.length || mayCollect != mayCollect') with
        | true => simp only [hMatch, ↓reduceIte] at hCheck; cases hCheck
        | false =>
          simp only [hMatch, Bool.false_eq_true, ↓reduceIte] at hCheck
          simp only [Bool.or_eq_false_iff, bne_eq_false_iff_eq] at hMatch
          obtain ⟨⟨⟨hC, hA⟩, hR⟩, hM⟩ := hMatch
          cases hSig : lookupCalleeSig vMod callee with
          | none => simp only [hSig] at hCheck; cases hCheck
          | some sig =>
            simp only [hSig] at hCheck
            cases hMaySig : (mayCollect != sig.mayCollect) with
            | true => simp only [hMaySig, ↓reduceIte] at hCheck; cases hCheck
            | false =>
              simp only [hMaySig, Bool.false_eq_true, ↓reduceIte] at hCheck
              have hMaySigEq : mayCollect = sig.mayCollect := bne_eq_false_iff_eq.mp hMaySig
              cases hAdm : isAdmittedAbiVariant sig.abiVariant with
              | false => simp only [hAdm, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
              | true =>
                simp only [hAdm, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                cases hSigLen : (sig.paramReps.length != args.length || sig.retReps.length != rets.length) with
                | true => simp only [hSigLen, ↓reduceIte] at hCheck; cases hCheck
                | false =>
                  simp only [hSigLen, Bool.false_eq_true, ↓reduceIte] at hCheck
                  simp only [Bool.or_eq_false_iff, bne_eq_false_iff_eq] at hSigLen
                  obtain ⟨hSigParamLen, hSigRetLen⟩ := hSigLen
                  by_cases hRetCap : rets.length > maxRetArity abi sig.abiVariant
                  · simp only [hRetCap, ↓reduceIte] at hCheck; cases hCheck
                  · simp only [hRetCap, ↓reduceIte] at hCheck
                    have hRetCapMax : rets.length ≤ maxRetArity abi .normalTc := by
                      cases hv : sig.abiVariant <;> simp [hv, isAdmittedAbiVariant, maxRetArity] at hAdm hRetCap ⊢ <;> omega
                    cases hExEq : (ast.curExtraArgc !=
                        if args.length > abi.argRegs.length then args.length - abi.argRegs.length else 0) with
                    | true => simp only [hExEq, ↓reduceIte] at hCheck; cases hCheck
                    | false =>
                      simp only [hExEq, Bool.false_eq_true, ↓reduceIte] at hCheck
                      cases hCallArgsOk : checkCallArgs abi ast.eqs args with
                      | false => simp only [hCallArgsOk, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                      | true =>
                        simp only [hCallArgsOk, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                        cases hDist : varsDistinct rets with
                        | false => simp only [hDist, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                        | true =>
                          simp only [hDist, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                          cases hParamNoDer : sig.paramReps.all (fun k => k != .derived) with
                          | false => simp only [hParamNoDer, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                          | true =>
                            simp only [hParamNoDer, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                            cases hOvVal : (sig.retReps.drop abi.retRegs.length).all (fun k => k == .val) with
                            | false => simp only [hOvVal, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                            | true =>
                              simp only [hOvVal, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                              cases hArgRepsOk : (args.zip sig.paramReps).all (fun ap => effRepOf abi vFn derivedSet ap.1 == ap.2) with
                              | false => simp only [hArgRepsOk, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                              | true =>
                                simp only [hArgRepsOk, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                                cases hRetRepsOk : (rets.zip sig.retReps).all (fun rp => effRepOf abi vFn derivedSet rp.1 == rp.2) with
                                | false => simp only [hRetRepsOk, Bool.not_false, ↓reduceIte] at hCheck; cases hCheck
                                | true =>
                                  simp only [hRetRepsOk, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hCheck
                                  cases hSafeOpt : (if sig.mayCollect = true then applyCollectingSafepoint abi vFn pFn derivedSet ast
                                    else if slotAllValSafeRange (tcMvSlotStart abi pFn.layout) (tcExtraSlotStart abi pFn.layout) ast.slots = true
                                    then some ast else none) with
                                  | none => simp only [hSafeOpt] at hCheck; cases hCheck
                                  | some ast1 =>
                                    simp only [hSafeOpt, Option.some.injEq] at hCheck
                                    exact ⟨rfl, hC, hA, hR, hM, sig, ast1, rfl, hMaySigEq, hSigParamLen, hSigRetLen, hRetCapMax,
                                      rfl, varsDistinct_nodup rets hDist, hParamNoDer, hOvVal,
                                      hArgRepsOk, hRetRepsOk, hSafeOpt, hCheck.symm⟩
    obtain ⟨hNhrOff, rfl, rfl, rfl, rfl, sig, ast1, hSig, hMaySigEq, hSigParamLen, hSigRetLen, hRetCapMax,
      hCallArgsOk, hRetsNodup, hParamNoDer, hOvVal, hArgRepsOk, hRetRepsOk, hSafeOpt, rfl⟩ := hCallPre
    rw [← hMaySigEq] at hSafeOpt
    have hMatchP : heapRegsMatch abi pSt = true := by
      simp [heapRegsMatch, hSat.hpRegInv (by simp [hNhrOff]), hSat.hlRegInv (by simp [hNhrOff])]
    dsimp only [evalVRegInst] at hVStep
    cases hArgMap : args.mapM vSt.env with
    | none => rw [hArgMap] at hVStep; cases hVStep
    | some vArgs =>
      simp only [hArgMap] at hVStep
      cases hOrV : oracle.stepCall callee vArgs vSt.heap with
      | none => rw [hOrV] at hVStep; cases hVStep
      | some resV =>
        rcases resV with ⟨vRets, vHeap', ioEvs⟩
        simp only [hOrV] at hVStep
        split at hVStep; · cases hVStep
        rename_i hRetLenNeg
        have hvRetLen : vRets.length = rets.length := by
          cases h : (vRets.length == rets.length) with | false => simp [bne, h] at hRetLenNeg | true => exact beq_iff_eq.mp h
        cases hVStep
        -- Step 1: perform `physGcStep` if `mayCollect`, yielding `pSt1` and `hSat1` at `gcIdx'`:
        let gcIdx' := if mayCollect then vSt.gcIdx + 1 else vSt.gcIdx
        have hGcAndSat : ∃ pSt1,
            (if mayCollect = true then physGcStep abi (sched pSt.gcIdx) pSt else some pSt) = some pSt1 ∧
            EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast1 vBlk.bid
              { vSt with gcIdx := gcIdx' } pSt1 := by
          cases mayCollect with
          | false =>
            simp only [Bool.false_eq_true, ↓reduceIte] at hSafeOpt ⊢
            split at hSafeOpt <;> cases hSafeOpt
            exact ⟨pSt, rfl, hSat⟩
          | true =>
            simp only [↓reduceIte] at hSafeOpt ⊢
            exact applyCollectingSafepoint_sim abi vFn pFn wit derivedSet
              (collectConstDefs vFn) sched vBlk.bid hAbi ast ast1 vSt pSt hSat hSafeOpt
        obtain ⟨pSt1, hGcP, hSat1⟩ := hGcAndSat
        -- Step 2: show `pArgs` relates to `vArgs` under `cumReloc sched gcIdx'`:
        let rawArgs := (List.range args.length).map (fun i => pSt.loc (argLocOf abi i))
        let pArgs := if mayCollect then rawArgs.map (relocVal (sched pSt.gcIdx)) else rawArgs
        have hvArgsLen : vArgs.length = sig.paramReps.length := by
          rw [hSigParamLen]; exact list_mapM_length vSt.env args vArgs hArgMap
        have hpArgsLen : pArgs.length = sig.paramReps.length := by
          rw [hSigParamLen]; cases mayCollect <;> simp [pArgs, rawArgs]
        have hArgsRel : ∀ (i : Nat) (k : RepKind) (vA pA : RtVal),
            sig.paramReps[i]? = some k → vArgs[i]? = some vA → pArgs[i]? = some pA →
            valRel (cumReloc sched gcIdx') k vA pA := by
          intro i k vA pA hk hvA hpA
          have hiLt : i < args.length := by
            have : i < sig.paramReps.length := by
              cases h : decide (i < sig.paramReps.length)
              · rw [List.getElem?_eq_none (by simp at h; omega)] at hk; cases hk
              · simpa using h
            omega
          cases ha : args[i]? with
          | none => rw [List.getElem?_eq_none_iff] at ha; omega
          | some aVar =>
            have hEnvA : vSt.env aVar = some vA := list_mapM_getElem? vSt.env args vArgs hArgMap i aVar vA ha hvA
            have hHasA : eqHas ast.eqs aVar (argLocOf abi i) = true := by
              simpa using checkCallArgsAux_get abi ast.eqs 0 args hCallArgsOk i aVar ha
            obtain ⟨vA', hEnvA', hRelA⟩ := hSat.eqSound aVar (argLocOf abi i) hHasA
            rw [hEnvA] at hEnvA'; cases hEnvA'
            have hRepEq : effRepOf abi vFn derivedSet aVar = k :=
              beq_iff_eq.mp (zip_all_getElem? (fun a b => effRepOf abi vFn derivedSet a == b)
                args sig.paramReps hArgRepsOk i aVar k ha hk)
            rw [hRepEq] at hRelA
            have hpRaw : rawArgs[i]? = some (pSt.loc (argLocOf abi i)) := by
              simp [rawArgs, hiLt]
            cases mayCollect with
            | false =>
              simp only [pArgs, gcIdx', Bool.false_eq_true, ↓reduceIte] at hpA ⊢
              rw [hpRaw] at hpA; cases hpA; exact hRelA
            | true =>
              simp only [pArgs, gcIdx', ↓reduceIte, List.getElem?_map, hpRaw, Option.map_some, Option.some.injEq] at hpA ⊢
              subst hpA
              rw [hSat.gcIdxEq]
              cases k with
              | val =>
                obtain ⟨hEq, hSafe⟩ := hRelA
                exact ⟨by rw [hEq, relocVal_comp]; rfl, hSafe⟩
              | raw =>
                obtain ⟨hEq, hRaw⟩ := hRelA
                exact ⟨by rw [hEq, relocVal_of_rawScalar _ _ hRaw], hRaw⟩
              | derived =>
                have hInP : RepKind.derived ∈ sig.paramReps := List.mem_of_getElem? hk
                have hNotD := List.all_eq_true.mp hParamNoDer .derived hInP
                simp at hNotD
        -- Step 3: apply `CallOracle.relocEquiv`:
        obtain ⟨pRets, pHeap', hOrP, _, hpRetLen, hRetsRel, hHeap'Rel⟩ :=
          hOr callee sig (cumReloc sched gcIdx') vArgs pArgs vSt.heap pSt1.heap vRets vHeap' ioEvs
            hSig hvArgsLen hpArgsLen hArgsRel hSat1.heapRel hOrV
        have hStepP : evalPhysInst abi pFn oracle sched pSt (.pCall callee args.length rets.length mayCollect) =
            some { pSt1 with
              loc := locWrite (locWrite
                (pRets.foldl (fun (acc : (PhysLoc → RtVal) × Nat) rv =>
                  (locWrite acc.1 (retLocOf abi acc.2) rv, acc.2 + 1))
                  (tcMvLocs.foldl (fun f l => locWrite f l .nilVal)
                    (((callerSavedRegs abi).map PhysLoc.reg ++ tcExtraLocs pFn.layout.maxExtraArgc).foldl
                      (fun f l => locWrite f l .uninit) pSt1.loc), 0)).1
                (.reg (hpRegOf abi)) (.rawWord (Int.ofNat pHeap'.hp)))
                (.reg (hlRegOf abi)) (.rawWord (Int.ofNat pHeap'.hl))
              flags := none, curExtraArgc := 0, mvCount := none, mvMarker := none, heap := pHeap', io := pSt1.io ++ ioEvs } := by
          dsimp only [evalPhysInst]
          simp only [hMatchP, Bool.not_true, Bool.false_eq_true, ↓reduceIte]
          rw [hGcP]
          change (match oracle.stepCall callee pArgs pSt1.heap with
            | none => none
            | some (retVals, h', ioEvs) =>
              if retVals.length != rets.length then none
              else some _) = _
          rw [hOrP]
          have hLenEq : (pRets.length != rets.length) = false := by
            simp [bne, hpRetLen, hSigRetLen]
          simp [hLenEq]
        refine ⟨_, hStepP, ?_⟩
        let clobAll := (callerSavedRegs abi).map PhysLoc.reg ++ abi.heapRegs.map PhysLoc.reg ++ tcMvLocs ++ tcExtraLocs pFn.layout.maxExtraArgc
        have hWf1 := eqKillLocs_wf ast1.eqs clobAll hSat1.eqWf
        have hWf2 := eqKillVars_wf _ rets hWf1
        obtain ⟨hWf3, hEqRets⟩ := foldl_eqAdd_rets abi rets 0 _ hWf2
        obtain ⟨hEnvBind, hEnvKeep⟩ := foldl_env_bind_distinct rets vRets vSt.env hvRetLen hRetsNodup
        obtain ⟨hLocBind, hLocKeep⟩ := foldl_loc_bind_rets abi hAbi pRets 0
          (tcMvLocs.foldl (fun f l => locWrite f l .nilVal)
            (((callerSavedRegs abi).map PhysLoc.reg ++ tcExtraLocs pFn.layout.maxExtraArgc).foldl
              (fun f l => locWrite f l .uninit) pSt1.loc)) (by omega)
        have hHpInHeap : PhysLoc.reg (hpRegOf abi) ∈ abi.heapRegs.map PhysLoc.reg := by
          unfold isValidTargetAbi at hAbi
          simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
          rcases hAbi with rfl | rfl <;> simp [hpRegOf, x64AbiGc, a64AbiGc]
        have hHlInHeap : PhysLoc.reg (hlRegOf abi) ∈ abi.heapRegs.map PhysLoc.reg := by
          unfold isValidTargetAbi at hAbi
          simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
          rcases hAbi with rfl | rfl <;> simp [hlRegOf, x64AbiGc, a64AbiGc]
        have hSlots1Wf : slotTreeWf (slotDropRange (tcExtraSlotStart abi pFn.layout)
            (tcExtraSlotStart abi pFn.layout + pFn.layout.maxExtraArgc) ast1.slots) ∧
            slotSize (slotDropRange (tcExtraSlotStart abi pFn.layout)
            (tcExtraSlotStart abi pFn.layout + pFn.layout.maxExtraArgc) ast1.slots) = totalGcSlots abi pFn.layout :=
          ⟨slotTreeWf_slotDropRange _ _ ast1.slots hSat1.slotWf.1, by rw [slotSize_slotDropRange]; exact hSat1.slotWf.2⟩
        have hSlots2Wf : ∀ (ls : List PhysLoc) (s : SlotTree),
            (slotTreeWf s ∧ slotSize s = totalGcSlots abi pFn.layout) →
            (slotTreeWf (ls.foldl (fun acc l => updateSlot abi pFn.layout acc l .valSafe) s) ∧
             slotSize (ls.foldl (fun acc l => updateSlot abi pFn.layout acc l .valSafe) s) = totalGcSlots abi pFn.layout) := by
          intro ls
          induction ls with
          | nil => intro _ h; exact h
          | cons l0 rest ih => intro s hs; exact ih _ (slotWf_update abi pFn.layout s l0 .valSafe hs)
        refine {
          eqWf := hWf3
          eqSound := fun v l hHas => by
            rcases hEqRets v l hHas with ⟨j, hj, hl⟩ | hInOld
            · subst hl
              simp only [Nat.zero_add]
              have hjLt : j < rets.length := by
                cases h : decide (j < rets.length)
                · rw [List.getElem?_eq_none (by simp at h; omega)] at hj; cases hj
                · simpa using h
              cases hk : sig.retReps[j]? with
              | none => rw [List.getElem?_eq_none_iff] at hk; omega
              | some k =>
                cases hvR : vRets[j]? with
                | none => rw [List.getElem?_eq_none_iff] at hvR; omega
                | some vR =>
                  cases hpR : pRets[j]? with
                  | none => rw [List.getElem?_eq_none_iff] at hpR; omega
                  | some pR =>
                    have hRepEq : effRepOf abi vFn derivedSet v = k :=
                      beq_iff_eq.mp (zip_all_getElem? (fun a b => effRepOf abi vFn derivedSet a == b)
                        rets sig.retReps hRetRepsOk j v k hj hk)
                    refine ⟨vR, hEnvBind j v vR hj hvR, ?_⟩
                    rw [hRepEq]
                    have hLocJ := hLocBind j pR hpR
                    simp only [Nat.zero_add] at hLocJ
                    have hNeHp := (hDisj.2.2.2.2.2.2.2.2.2.2 j).1
                    have hNeHl := (hDisj.2.2.2.2.2.2.2.2.2.2 j).2
                    dsimp only [locWrite]
                    simp only [beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
                    rw [hLocJ]
                    exact hRetsRel j k vR pR hk hvR hpR
            · obtain ⟨hIn1, hNotRet⟩ := eqHas_eqKillVars_imp _ rets v l hInOld
              obtain ⟨hIn0, hNotClob⟩ := eqHas_eqKillLocs_imp ast1.eqs hSat1.eqWf clobAll v l hIn1
              obtain ⟨valV, hEnv, hRel⟩ := hSat1.eqSound v l hIn0
              refine ⟨valV, by dsimp only []; rw [hEnvKeep v hNotRet]; exact hEnv, ?_⟩
              have hNotRetLoc : ∀ j, j < pRets.length → l ≠ retLocOf abi (0 + j) := by
                intro j hj hEq
                simp only [Nat.zero_add] at hEq; subst hEq
                have hIn := retLocOf_in_clob abi hAbi pFn.layout.maxExtraArgc j (by omega)
                simp only [List.mem_append] at hIn
                rcases hIn with (h1 | h2) | h3
                · exact hNotClob (by simp [clobAll, h1])
                · exact hNotClob (by simp [clobAll, h2])
                · exact hNotClob (by simp [clobAll, h3])
              have hNotMv : l ∉ tcMvLocs := fun h => hNotClob (by simp [clobAll, h])
              have hNotCsEx : l ∉ (callerSavedRegs abi).map PhysLoc.reg ++ tcExtraLocs pFn.layout.maxExtraArgc := by
                intro h; simp only [List.mem_append] at h
                rcases h with h1 | h2
                · exact hNotClob (by simp [clobAll, h1])
                · exact hNotClob (by simp [clobAll, h2])
              have hNeHp : l ≠ .reg (hpRegOf abi) := fun h => hNotClob (by subst h; simp [clobAll, hHpInHeap])
              have hNeHl : l ≠ .reg (hlRegOf abi) := fun h => hNotClob (by subst h; simp [clobAll, hHlInHeap])
              dsimp only [locWrite]
              simp only [beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
              rw [hLocKeep l hNotRetLoc, foldl_locWrite_not_mem tcMvLocs .nilVal _ l hNotMv,
                  foldl_locWrite_not_mem _ .uninit _ l hNotCsEx]
              exact hRel
          slotWf := hSlots2Wf tcMvLocs _ hSlots1Wf
          slotSound := fun l idx hIdx hSafe => by
            have hNeHp : l ≠ .reg (hpRegOf abi) := by
              intro hEq; subst hEq; rw [hDisj.2.2.2.2.1 pFn.layout] at hIdx; cases hIdx
            have hNeHl : l ≠ .reg (hlRegOf abi) := by
              intro hEq; subst hEq; rw [hDisj.2.2.2.2.2.1 pFn.layout] at hIdx; cases hIdx
            simp only [locWrite, beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
            have hGcLocNotCs : ∀ r, r ∈ callerSavedRegs abi → gcSlotIdx abi pFn.layout (.reg r) = none := by
              intro r hr
              unfold isValidTargetAbi at hAbi
              simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
              rcases hAbi with rfl | rfl
              · simp [callerSavedRegs, x64AbiGc] at hr
                rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
              · simp [callerSavedRegs, a64AbiGc] at hr
                rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                               rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
            by_cases hIsMv : l ∈ tcMvLocs
            · by_cases hIsRet : ∃ j, j < pRets.length ∧ l = retLocOf abi (0 + j)
              · obtain ⟨j, hjLt, rfl⟩ := hIsRet
                simp only [Nat.zero_add] at hIsMv ⊢
                have hjGe : j ≥ abi.retRegs.length := by
                  by_cases hlt : j < abi.retRegs.length
                  · unfold retLocOf at hIsMv
                    cases hr : abi.retRegs[j]? with
                    | none => rw [List.getElem?_eq_none_iff] at hr; omega
                    | some reg => rw [hr] at hIsMv; simp [tcMvLocs] at hIsMv
                  · omega
                cases hk : sig.retReps[j]? with
                | none => rw [List.getElem?_eq_none_iff] at hk; omega
                | some k =>
                  have hkVal : k = .val := by
                    have hDrop : (sig.retReps.drop abi.retRegs.length)[j - abi.retRegs.length]? = some k := by
                      rw [List.getElem?_drop]
                      have : abi.retRegs.length + (j - abi.retRegs.length) = j := by omega
                      rw [this]; exact hk
                    exact beq_iff_eq.mp (List.all_eq_true.mp hOvVal k (List.mem_of_getElem? hDrop))
                  subst hkVal
                  cases hvR : vRets[j]? with
                  | none => rw [List.getElem?_eq_none_iff] at hvR; omega
                  | some vR =>
                    cases hpR : pRets[j]? with
                    | none => rw [List.getElem?_eq_none_iff] at hpR; omega
                    | some pR =>
                      have hLocJ := hLocBind j pR hpR
                      simp only [Nat.zero_add] at hLocJ
                      rw [hLocJ]
                      obtain ⟨hpEq, hvSafe⟩ := hRetsRel j .val vR pR hk hvR hpR
                      rw [hpEq, isGcSafeVal_relocVal]; exact hvSafe
              · have hNotRet : ∀ j, j < pRets.length → l ≠ retLocOf abi (0 + j) := fun j hj hEq =>
                  hIsRet ⟨j, hj, hEq⟩
                rw [hLocKeep l hNotRet, foldl_locWrite_mem tcMvLocs .nilVal _ l hIsMv]
                rfl
            · have hNotMvUpd : ∀ (ls : List PhysLoc) (s : SlotTree),
                  (slotTreeWf s ∧ slotSize s = totalGcSlots abi pFn.layout) →
                  l ∉ ls →
                  slotGet (ls.foldl (fun acc l0 => updateSlot abi pFn.layout acc l0 .valSafe) s) idx = slotGet s idx := by
                intro ls
                induction ls with
                | nil => intro _ _ _; rfl
                | cons l0 rest ih =>
                  intro s hs hNot
                  have hne : l ≠ l0 := fun h => hNot (h ▸ List.mem_cons_self)
                  have hNotR : l ∉ rest := fun h => hNot (List.mem_cons_of_mem _ h)
                  simp only [List.foldl_cons]
                  rw [ih _ (slotWf_update abi pFn.layout s l0 .valSafe hs) hNotR]
                  unfold updateSlot
                  cases hdIdx : gcSlotIdx abi pFn.layout l0 with
                  | none => rfl
                  | some didx =>
                    have hneIdx : idx ≠ didx := by
                      intro hEq; subst hEq
                      have h1 := gcSlotOfIdx_gcSlotIdx abi pFn.layout l idx hIdx
                      have h2 := gcSlotOfIdx_gcSlotIdx abi pFn.layout l0 idx hdIdx
                      rw [h1] at h2; cases h2; exact hne rfl
                    exact slotGet_slotSet_other s didx idx .valSafe hneIdx
              rw [hNotMvUpd tcMvLocs _ hSlots1Wf hIsMv] at hSafe
              have hNotExIdx : ¬ (tcExtraSlotStart abi pFn.layout ≤ idx ∧
                  idx < tcExtraSlotStart abi pFn.layout + pFn.layout.maxExtraArgc) := by
                intro hIn
                have hSz : idx < slotSize ast1.slots := by rw [hSat1.slotWf.2]; exact gcSlotIdx_lt abi pFn.layout l idx hIdx
                rw [slotGet_slotDropRange_in _ _ ast1.slots hSat1.slotWf.1 idx hIn.1 hIn.2 hSz] at hSafe
                cases hSafe
              have hOutEx : idx < tcExtraSlotStart abi pFn.layout ∨
                  tcExtraSlotStart abi pFn.layout + pFn.layout.maxExtraArgc ≤ idx := by omega
              rw [slotGet_slotDropRange_out _ _ ast1.slots hSat1.slotWf.1 idx hOutEx] at hSafe
              have hNotExLoc : l ∉ tcExtraLocs pFn.layout.maxExtraArgc := by
                intro hMem
                have hAux : ∀ (n start : Nat), l ∈ tcExtraLocsAux n start →
                    ∃ i, start ≤ i ∧ i < start + n ∧ l = .tcSlot (512 + 8 * i) := by
                  intro n
                  induction n with
                  | zero => intro _ h; simp [tcExtraLocsAux] at h
                  | succ m ih =>
                    intro start h
                    simp only [tcExtraLocsAux, List.mem_cons] at h
                    rcases h with rfl | ht
                    · exact ⟨start, Nat.le_refl _, by omega, rfl⟩
                    · obtain ⟨i, h1, h2, h3⟩ := ih (start + 1) ht
                      exact ⟨i, by omega, by omega, h3⟩
                obtain ⟨i, _, hiLt, rfl⟩ := hAux pFn.layout.maxExtraArgc 0 hMem
                have hiLt' : i < pFn.layout.maxExtraArgc := by omega
                have hIdxEq : gcSlotIdx abi pFn.layout (.tcSlot (512 + 8 * i)) =
                    some (tcExtraSlotStart abi pFn.layout + i) := by
                  have hge : 512 + 8 * i ≥ 512 := by omega
                  have hne1 : (512 + 8 * i == 232) = false := beq_false_of_ne (by omega)
                  have hne2 : (512 + 8 * i == 240) = false := beq_false_of_ne (by omega)
                  have hne3 : (512 + 8 * i == 248) = false := beq_false_of_ne (by omega)
                  have hne4 : (512 + 8 * i == 256) = false := beq_false_of_ne (by omega)
                  simp [gcSlotIdx, hne1, hne2, hne3, hne4, hge, hiLt']
                rw [hIdxEq] at hIdx; cases hIdx
                exact hNotExIdx ⟨by omega, by omega⟩
              have hNotCsLoc : l ∉ (callerSavedRegs abi).map PhysLoc.reg := by
                intro hMem
                rw [List.mem_map] at hMem
                obtain ⟨r, hr, rfl⟩ := hMem
                rw [hGcLocNotCs r hr] at hIdx; cases hIdx
              have hNotRetLoc : ∀ j, j < pRets.length → l ≠ retLocOf abi (0 + j) := by
                intro j hj hEq
                simp only [Nat.zero_add] at hEq; subst hEq
                have hIn := retLocOf_in_clob abi hAbi pFn.layout.maxExtraArgc j (by omega)
                simp only [List.mem_append] at hIn
                rcases hIn with (h1 | h2) | h3
                · exact hNotCsLoc h1
                · exact hIsMv h2
                · exact hNotExLoc h3
              have hNotCsEx : l ∉ (callerSavedRegs abi).map PhysLoc.reg ++ tcExtraLocs pFn.layout.maxExtraArgc := by
                intro h; simp only [List.mem_append] at h
                rcases h with h1 | h2
                · exact hNotCsLoc h1
                · exact hNotExLoc h2
              rw [hLocKeep l hNotRetLoc, foldl_locWrite_not_mem tcMvLocs .nilVal _ l hIsMv,
                  foldl_locWrite_not_mem _ .uninit _ l hNotCsEx]
              exact hSat1.slotSound l idx hIdx hSafe
          flagSound := fun _ _ _ h => by cases h
          gcCountEq := hSat1.gcCountEq
          gcCountLe := hSat1.gcCountLe
          extraArgcEq := rfl
          extraArgcLe := Nat.zero_le _
          framedEq := hSat1.framedEq
          heapRel := hHeap'Rel
          ioEq := by simp [hSat1.ioEq]
          gcIdxEq := hSat1.gcIdxEq
          constDomInv := fun v defBlk c hUC hDom hNe => by
            have hNotRet : v ∉ rets := by
              intro hIn
              have hSnd := (collectConstDefs_sound vFn v defBlk c hUC).2 vBlk hvBlk
                (.call callee args rets mayCollect) hvi (by simpa [vregInstDef] using hIn)
              exact hNe hSnd.1.symm
            dsimp only []; rw [hEnvKeep v hNotRet]
            exact hSat1.constDomInv v defBlk c hUC hDom hNe
          constSeenInv := fun v c hUC hSeen => by
            have hNotRet : v ∉ rets := by
              intro hIn
              have hSnd := (collectConstDefs_sound vFn v vBlk.bid c hUC).2 vBlk hvBlk
                (.call callee args rets mayCollect) hvi (by simpa [vregInstDef] using hIn)
              cases hSnd.2
            dsimp only []; rw [hEnvKeep v hNotRet]
            exact hSat1.constSeenInv v c hUC hSeen
          mvCountInv := fun _ h => by cases h
          mvMarkerInv := fun _ h => by cases h
          rawMvClean := fun _ => ⟨rfl, rfl⟩
          hpRegInv := fun _ => by
            have hNe : PhysLoc.reg (hpRegOf abi) ≠ .reg (hlRegOf abi) := fun h => hDisj.1 (PhysLoc.reg.inj h)
            simp [locWrite, beq_false_of_ne hNe]
          hlRegInv := fun _ => by
            simp [locWrite]
          nhrSaved12Inv := fun hCond => by simp [hNhrOff] at hCond
          nhrSaved13Inv := fun hCond => by simp [hNhrOff] at hCond
          protectedTcInv := fun off hOut => by
            have hNotMv : PhysLoc.tcSlot off ∉ tcMvLocs := by
              intro hMem
              simp only [tcMvLocs, List.mem_cons, List.not_mem_nil, or_false, PhysLoc.tcSlot.injEq] at hMem
              rcases hMem with rfl | rfl | rfl | rfl <;>
                simp [tcSlotWriteInBounds, isAllowedTcWriteOff] at hOut
            have hNotRetLoc : ∀ j, j < pRets.length → PhysLoc.tcSlot off ≠ retLocOf abi (0 + j) := by
              intro j hj hEq
              simp only [Nat.zero_add] at hEq
              have hjCap : j < maxRetArity abi .normalTc := by omega
              have hIn := retLocOf_in_clob abi hAbi 0 j hjCap
              rw [← hEq] at hIn
              simp only [tcExtraLocs, tcExtraLocsAux, List.append_nil, List.mem_append, List.mem_map] at hIn
              rcases hIn with ⟨_, _, hR⟩ | hMv
              · cases hR
              · exact hNotMv hMv
            dsimp only [locWrite]
            simp only [beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hlRegOf abi) by intro h; cases h),
                       beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hpRegOf abi) by intro h; cases h),
                       Bool.false_eq_true, ↓reduceIte]
            rw [hLocKeep (.tcSlot off) hNotRetLoc,
                foldl_locWrite_not_mem tcMvLocs .nilVal _ (.tcSlot off) hNotMv]
            by_cases hInC : PhysLoc.tcSlot off ∈ (callerSavedRegs abi).map PhysLoc.reg ++ tcExtraLocs pFn.layout.maxExtraArgc
            · exact foldl_locWrite_mem _ .uninit _ (.tcSlot off) hInC
            · rw [foldl_locWrite_not_mem _ .uninit _ (.tcSlot off) hInC]
              exact hSat1.protectedTcInv off hOut
        }
  · -- printI64
    rename_i src lSrc
    split at hCheck; · cases hCheck
    rename_i hCond
    have hOpsOk : pairedOperandsOk abi ast.framed [lSrc] = true := by
      cases h : pairedOperandsOk abi ast.framed [lSrc] with | false => simp [h] at hCond | true => rfl
    have hFrSrc : frameLocOk ast.framed lSrc = true := pairedOperandsOk_frameLocOk abi ast.framed [lSrc] lSrc hOpsOk (by simp)
    have hHas : eqHas ast.eqs src lSrc = true := by
      cases h : eqHas ast.eqs src lSrc with | false => simp [h] at hCond | true => rfl
    cases hCheck
    obtain ⟨vSrc, hEnvSrc, hRelSrc⟩ := hSat.eqSound src lSrc hHas
    dsimp only [evalVRegInst] at hVStep; simp only [hEnvSrc] at hVStep
    cases hI : rtValToI64? vSrc with
    | none => rw [hI] at hVStep; cases hVStep
    | some n =>
      simp only [hI] at hVStep; cases hVStep
      have hIP : rtValToI64? (pSt.loc lSrc) = some n := by
        rw [valRel_eq_relocDerived _ _ _ _ hRelSrc, rtValToI64?_relocDerived, hI]
      refine ⟨{ pSt with io := pSt.io ++ [n] },
        by simp [evalPhysInst, hSat.framedEq, physReadLoc_of_ok _ _ _ hFrSrc, hIP], ?_⟩
      refine { hSat with
        eqWf := eqKillLocs_wf ast.eqs _ hSat.eqWf
        eqSound := fun v l hHas => by
          obtain ⟨hIn, _⟩ := eqHas_eqKillLocs_imp ast.eqs hSat.eqWf _ v l hHas
          exact hSat.eqSound v l hIn
        ioEq := by simp [hSat.ioEq]
      }

/-! #### 8.4 Block Alignment, Stuttering, CFG Edges, Two-Way Induction & `checkAllocMod_sound` -/

private theorem checkAlignInsts_sim
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn)
    (wit : FnAllocWitness) (derivedSet : NatSet) (oracle : CallOracle) (sched : GcSched)
    (vBlk : VRegBlock) (hvBlk : vBlk ∈ vFn.blocks)
    (vInsts : List VRegInst) (pInsts : List PhysInst)
    (hSubV : ∀ vi, vi ∈ vInsts → vi ∈ vBlk.insts)
    (ast astMid : AllocAbsState) (vSt vSt1 : VRegState) (pSt : PhysState)
    (hAbi : isValidTargetAbi abi = true)
    (hOr : CallOracle.relocEquiv vMod oracle)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast vBlk.bid vSt pSt)
    (hAlign : checkAlignInsts abi vMod vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid vInsts pInsts ast = some astMid)
    (hVRun : evalVRegInsts abi vFn derivedSet oracle vInsts vSt = some vSt1) :
    ∃ pSt1, evalPhysInsts abi pFn oracle sched pInsts pSt = some pSt1 ∧
      EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched astMid vBlk.bid vSt1 pSt1 := by
  induction pInsts generalizing vInsts ast vSt pSt with
  | nil =>
    cases vInsts with
    | nil =>
      simp only [checkAlignInsts, Option.some.injEq] at hAlign; subst hAlign
      simp only [evalVRegInsts, Option.some.injEq] at hVRun; subst hVRun
      exact ⟨pSt, rfl, hSat⟩
    | cons _ _ => simp [checkAlignInsts] at hAlign
  | cons pi pRest ih =>
    have hUnfA : checkAlignInsts abi vMod vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid vInsts (pi :: pRest) ast =
        if isUnpairedPhysInst pi then
          match stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid ast pi with
          | some st' => checkAlignInsts abi vMod vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid vInsts pRest st'
          | none => none
        else
          match vInsts with
          | [] => none
          | vi :: vRest =>
            match stepPairedInst abi vMod vFn pFn derivedSet ast vi pi with
            | some st' => checkAlignInsts abi vMod vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid vRest pRest st'
            | none => none := by cases vInsts <;> rfl
    rw [hUnfA] at hAlign
    cases hUnp : isUnpairedPhysInst pi with
    | true =>
      simp only [hUnp, ↓reduceIte] at hAlign
      cases hStep : stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlk.bid ast pi with
      | none => rw [hStep] at hAlign; cases hAlign
      | some ast' =>
        rw [hStep] at hAlign
        obtain ⟨pSt', hP1, hSat'⟩ := stepUnpairedEdit_sim abi vFn pFn wit derivedSet
          (collectConstDefs vFn) oracle sched vBlk.bid hAbi ast ast' pi vSt pSt hSat hStep
        obtain ⟨pSt1, hPRest, hSat1⟩ := ih vInsts hSubV ast' vSt pSt' hSat' hAlign hVRun
        exact ⟨pSt1, by simp [evalPhysInsts, hP1, hPRest], hSat1⟩
    | false =>
      simp only [hUnp, Bool.false_eq_true, ↓reduceIte] at hAlign
      cases vInsts with
      | nil => cases hAlign
      | cons vi vRest =>
        cases hStep : stepPairedInst abi vMod vFn pFn derivedSet ast vi pi with
        | none => simp only [hStep] at hAlign; cases hAlign
        | some ast' =>
          simp only [hStep] at hAlign
          simp only [evalVRegInsts] at hVRun
          cases hV1 : evalVRegInst abi vFn derivedSet oracle vSt vi with
          | none => rw [hV1] at hVRun; cases hVRun
          | some vSt' =>
            rw [hV1] at hVRun
            obtain ⟨pSt', hP1, hSat'⟩ := stepPairedInst_sim abi vMod vFn pFn wit derivedSet oracle sched
              vBlk hvBlk vi (hSubV vi List.mem_cons_self) pi ast ast' vSt vSt' pSt hAbi hOr hSat hStep hV1
            obtain ⟨pSt1, hPRest, hSat1⟩ := ih vRest (fun u hu => hSubV u (List.mem_cons_of_mem _ hu))
              ast' vSt' pSt' hSat' hAlign hVRun
            exact ⟨pSt1, by simp [evalPhysInsts, hP1, hPRest], hSat1⟩

/-- Helper: map lookup on `(params.zip args)` when `params.Nodup`. -/
private theorem foldl_paramMap_find (params args : List VarId) (m : NatMap VarId)
    (hLen : args.length = params.length) (hNodup : params.Nodup) :
    (∀ (j : Nat) (p a : VarId), params[j]? = some p → args[j]? = some a →
      mapFind? ((params.zip args).foldl (fun acc pa => mapInsert acc pa.1 pa.2) m) p = some a) ∧
    (∀ v, v ∉ params →
      mapFind? ((params.zip args).foldl (fun acc pa => mapInsert acc pa.1 pa.2) m) v = mapFind? m v) := by
  induction params generalizing args m with
  | nil =>
    cases args with
    | nil => exact ⟨fun _ _ _ h => by simp at h, fun _ _ => rfl⟩
    | cons _ _ => simp at hLen
  | cons p0 rest ih =>
    cases args with
    | nil => simp at hLen
    | cons a0 restA =>
      simp only [List.length_cons, Nat.succ.injEq] at hLen
      obtain ⟨hNotIn, hNdRest⟩ := List.nodup_cons.mp hNodup
      simp only [List.zip_cons_cons, List.foldl_cons]
      obtain ⟨hBind, hKeep⟩ := ih restA (mapInsert m p0 a0) hLen hNdRest
      refine ⟨fun j p a hp ha => ?_, fun v hNot => ?_⟩
      · cases j with
        | zero =>
          simp at hp ha; subst hp; subst ha
          rw [hKeep p0 hNotIn, mapFind?_mapInsert]; simp
        | succ j' => exact hBind j' p a hp ha
      · have hne : v ≠ p0 := fun h => hNot (h ▸ List.mem_cons_self)
        have hNotR : v ∉ rest := fun h => hNot (List.mem_cons_of_mem _ h)
        rw [hKeep v hNotR, mapFind?_mapInsert, beq_false_of_ne hne]; rfl

/-- Construct the entry `AllocAbsState` checked for a physical block `pBid` from witness `wit`. -/
private def entryAbsState (_pFn : PhysFn) (wit : FnAllocWitness) (pBid : BlockId) :
    Option AllocAbsState :=
  match mapFind? wit.entryEqs pBid, mapFind? wit.entrySlotState pBid,
        mapFind? wit.entryFlagEq pBid, mapFind? wit.entryGcCount pBid,
        mapFind? wit.entryExtraArgc pBid, mapFind? wit.entryFramed pBid with
  | some reqEqs, some reqSlots, some reqFlag, some reqGc, some reqExtra, some reqFramed =>
    some {
      eqs := reqEqs, slots := reqSlots, flagEq := reqFlag,
      curGcCount := reqGc, curExtraArgc := reqExtra, framed := reqFramed,
      mvCount := none, mvMarker := none,
      nhrInitDone := witNhrInitDone wit pBid,
      nhrRestored := witNhrRestored wit pBid, seenConsts := .empty
    }
  | _, _, _, _, _, _ => none

private theorem collectConstDefs_exists (fn : VRegFn) (v : VarId) (defBlk : BlockId) (c : Imm64)
    (hFind : findUniqueConst (collectConstDefs fn) v = some (defBlk, c)) :
    ∃ b ∈ fn.blocks, b.bid = defBlk ∧ .constI64 v c ∈ b.insts := by
  have hUnfold : mapFind? (collectConstDefs fn) v = some (some (defBlk, c)) := by
    unfold findUniqueConst at hFind
    cases h : mapFind? (collectConstDefs fn) v with
    | none => simp [h] at hFind
    | some o =>
      cases o with
      | none => simp [h] at hFind
      | some bc => simp [h] at hFind; rw [hFind]
  have hInstsEx : ∀ (bid : BlockId) (insts : List VRegInst) (m : NatMap (Option (BlockId × Imm64))),
      mapFind? (insts.foldl (constMapStep bid) m) v = some (some (defBlk, c)) →
      mapFind? m v = some (some (defBlk, c)) ∨ (bid = defBlk ∧ .constI64 v c ∈ insts) := by
    intro bid insts
    induction insts with
    | nil => intro _ h; exact Or.inl h
    | cons ins rest ih =>
      intro m h
      simp only [List.foldl_cons] at h
      rcases ih (constMapStep bid m ins) h with hAfter | ⟨hb, hin⟩
      · cases ins with
        | constI64 dst c0 =>
          simp only [constMapStep] at hAfter
          by_cases hvd : v = dst
          · subst hvd
            cases hm : mapFind? m v with
            | none =>
              rw [hm, mapFind?_mapInsert] at hAfter
              simp only [beq_self_eq_true, ↓reduceIte, Option.some.injEq, Prod.mk.injEq] at hAfter
              obtain ⟨rfl, rfl⟩ := hAfter
              exact Or.inr ⟨rfl, List.mem_cons_self⟩
            | some _ =>
              rw [hm, mapFind?_mapInsert] at hAfter; simp at hAfter
          · cases hm : mapFind? m dst <;>
            · rw [hm, mapFind?_mapInsert, beq_false_of_ne hvd] at hAfter
              exact Or.inl hAfter
        | _ =>
          simp only [constMapStep] at hAfter
          have hNoInsert : ∀ (us : List VarId) (a0 : NatMap (Option (BlockId × Imm64))),
              mapFind? (us.foldl (fun a u => mapInsert a u none) a0) v = some (some (defBlk, c)) →
              mapFind? a0 v = some (some (defBlk, c)) := by
            intro us
            induction us with
            | nil => intro _ h0; exact h0
            | cons u rs ihu =>
              intro a0 h0; simp only [List.foldl_cons] at h0
              have h1 := ihu _ h0
              rw [mapFind?_mapInsert] at h1
              by_cases hvu : v = u
              · subst hvu; simp at h1
              · simp only [beq_false_of_ne hvu, Bool.false_eq_true, ↓reduceIte] at h1; exact h1
          exact Or.inl (hNoInsert _ m hAfter)
      · exact Or.inr ⟨hb, List.mem_cons_of_mem _ hin⟩
  have hBlksEx : ∀ (blks : List VRegBlock) (m : NatMap (Option (BlockId × Imm64))),
      mapFind? (blks.foldl (fun m0 b =>
        b.insts.foldl (constMapStep b.bid) (b.params.foldl (fun acc u => mapInsert acc u none) m0)) m) v =
        some (some (defBlk, c)) →
      mapFind? m v = some (some (defBlk, c)) ∨ ∃ b ∈ blks, b.bid = defBlk ∧ .constI64 v c ∈ b.insts := by
    intro blks
    induction blks with
    | nil => intro _ h; exact Or.inl h
    | cons b0 rest ih =>
      intro m h
      simp only [List.foldl_cons] at h
      rcases ih _ h with hAfter | ⟨b, hb, hbid, hin⟩
      · rcases hInstsEx b0.bid b0.insts _ hAfter with hBefore | ⟨hbid, hin⟩
        · have hNoParam : ∀ (ps : List VarId) (a0 : NatMap (Option (BlockId × Imm64))),
              mapFind? (ps.foldl (fun acc u => mapInsert acc u none) a0) v = some (some (defBlk, c)) →
              mapFind? a0 v = some (some (defBlk, c)) := by
            intro ps
            induction ps with
            | nil => intro _ h0; exact h0
            | cons p rs ihp =>
              intro a0 h0; simp only [List.foldl_cons] at h0
              have h1 := ihp _ h0; rw [mapFind?_mapInsert] at h1
              by_cases hvp : v = p
              · subst hvp; simp at h1
              · simp only [beq_false_of_ne hvp, Bool.false_eq_true, ↓reduceIte] at h1; exact h1
          exact Or.inl (hNoParam b0.params m hBefore)
        · exact Or.inr ⟨b0, List.mem_cons_self, hbid, hin⟩
      · exact Or.inr ⟨b, List.mem_cons_of_mem _ hb, hbid, hin⟩
  rcases hBlksEx fn.blocks _ hUnfold with hInit | hRes
  · have hInitNone : ∀ (ps : List (VarId × RepKind)) (a0 : NatMap (Option (BlockId × Imm64))),
        mapFind? a0 v ≠ some (some (defBlk, c)) →
        mapFind? (ps.foldl (fun m p => mapInsert m p.1 none) a0) v ≠ some (some (defBlk, c)) := by
      intro ps
      induction ps with
      | nil => intro _ h0; exact h0
      | cons p rs ihp =>
        intro a0 h0; simp only [List.foldl_cons]
        apply ihp; rw [mapFind?_mapInsert]
        by_cases hvp : v = p.1
        · subst hvp; simp
        · simp only [beq_false_of_ne hvp, Bool.false_eq_true, ↓reduceIte]; exact h0
    exact absurd hInit (hInitNone fn.params .empty (by simp [mapFind?]))
  · exact hRes

private theorem evalVRegInst_preserves_other (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) (st st' : VRegState) (ins : VRegInst) (v : VarId)
    (hNotDef : v ∉ vregInstDef ins)
    (hStep : evalVRegInst abi fn derivedSet oracle st ins = some st') :
    st'.env v = st.env v := by
  cases ins with
  | call callee args rets mayCollect =>
    dsimp only [evalVRegInst] at hStep
    cases hArgs : args.mapM st.env with
    | none => rw [hArgs] at hStep; cases hStep
    | some argVals =>
      simp only [hArgs] at hStep
      cases hOr : oracle.stepCall callee argVals st.heap with
      | none => rw [hOr] at hStep; cases hStep
      | some res =>
        rcases res with ⟨retVals, h', ioEvs⟩
        simp only [hOr] at hStep
        split at hStep; · cases hStep
        cases hStep
        have hKeep : ∀ (rs : List VarId) (vs : List RtVal) (env0 : VarId → Option RtVal),
            v ∉ rs → (rs.zip vs).foldl (fun f rv => fun x => if x == rv.1 then some rv.2 else f x) env0 v = env0 v := by
          intro rs
          induction rs with
          | nil => intro _ _ _; rfl
          | cons r0 rest ih =>
            intro vs env0 hNot
            cases vs with
            | nil => rfl
            | cons v0 restV =>
              have hne : v ≠ r0 := fun h => hNot (h ▸ List.mem_cons_self)
              have hNotR : v ∉ rest := fun h => hNot (List.mem_cons_of_mem _ h)
              simp only [List.zip_cons_cons, List.foldl_cons]
              rw [ih restV _ hNotR]; simp [beq_false_of_ne hne]
        exact hKeep rets retVals st.env (by simpa [vregInstDef] using hNotDef)
  | _ =>
    dsimp only [evalVRegInst] at hStep
    repeat (any_goals split at hStep)
    all_goals cases hStep
    all_goals try rfl
    all_goals (
      simp only [vregInstDef, List.mem_singleton] at hNotDef
      simp [beq_false_of_ne hNotDef])

private theorem evalVRegInsts_const_in_blk (abi : TargetAbiGc) (fn : VRegFn) (derivedSet : NatSet)
    (oracle : CallOracle) (vBlk : VRegBlock) (hvBlk : vBlk ∈ fn.blocks)
    (hDistinctBlks : (fn.blocks.map VRegBlock.bid).Nodup)
    (v : VarId) (c : Imm64)
    (hUC : findUniqueConst (collectConstDefs fn) v = some (vBlk.bid, c))
    (vSt0 vSt1 : VRegState)
    (hRun : evalVRegInsts abi fn derivedSet oracle vBlk.insts vSt0 = some vSt1) :
    vSt1.env v = some (immToRtVal c) ∧ valMatchesRep (effRepOf abi fn derivedSet v) (immToRtVal c) := by
  obtain ⟨b, hbMem, hbBid, hConstIn⟩ := collectConstDefs_exists fn v vBlk.bid c hUC
  have hbEq : b = vBlk := by
    have hNodup := hDistinctBlks
    have hAux : ∀ (bs : List VRegBlock), (bs.map VRegBlock.bid).Nodup →
        ∀ x y, x ∈ bs → y ∈ bs → x.bid = y.bid → x = y := by
      intro bs
      induction bs with
      | nil => intro _ _ _ h; simp at h
      | cons b0 rest ih =>
        intro hnd x y hx hy hbid
        simp only [List.map_cons, List.nodup_cons, List.mem_map] at hnd
        rcases List.mem_cons.mp hx with rfl | hxT <;> rcases List.mem_cons.mp hy with rfl | hyT
        · rfl
        · exact absurd ⟨y, hyT, hbid.symm⟩ hnd.1
        · exact absurd ⟨x, hxT, hbid⟩ hnd.1
        · exact ih hnd.2 x y hxT hyT hbid
    exact hAux fn.blocks hNodup b vBlk hbMem hvBlk hbBid
  subst b
  have hOnly : ∀ ins ∈ vBlk.insts, v ∈ vregInstDef ins → ins = .constI64 v c := fun ins hIn hDef =>
    ((collectConstDefs_sound fn v vBlk.bid c hUC).2 vBlk hvBlk ins hIn hDef).2
  have hAux : ∀ (insts : List VRegInst) (st0 st1 : VRegState),
      (∀ ins ∈ insts, v ∈ vregInstDef ins → ins = .constI64 v c) →
      .constI64 v c ∈ insts →
      evalVRegInsts abi fn derivedSet oracle insts st0 = some st1 →
      st1.env v = some (immToRtVal c) ∧ valMatchesRep (effRepOf abi fn derivedSet v) (immToRtVal c) := by
    intro insts
    induction insts with
    | nil => intro _ _ _ h; simp at h
    | cons ins rest ih =>
      intro st0 st1 hO hIn hR
      simp only [evalVRegInsts] at hR
      cases h1 : evalVRegInst abi fn derivedSet oracle st0 ins with
      | none => rw [h1] at hR; cases hR
      | some stMid =>
        rw [h1] at hR
        rcases List.mem_cons.mp hIn with rfl | hInRest
        · by_cases hInR : .constI64 v c ∈ rest
          · exact ih stMid st1 (fun i hi => hO i (List.mem_cons_of_mem _ hi)) hInR hR
          · -- Show `rest` never modifies `v`, and `constI64 v c` set `stMid.env v = some (immToRtVal c)`!
            dsimp only [evalVRegInst] at h1
            split at h1; · cases h1
            rename_i hSafeOk
            cases h1
            have hMatch : valMatchesRep (effRepOf abi fn derivedSet v) (immToRtVal c) := by
              cases hrep : effRepOf abi fn derivedSet v with
              | val =>
                simp only [hrep, beq_self_eq_true, Bool.true_and, Bool.not_eq_true'] at hSafeOk
                cases hs : isGcSafeVal (immToRtVal c)
                · exact absurd hs hSafeOk
                · exact hs
              | raw => exact isRawScalarVal_immToRtVal c
              | derived => trivial
            have hKeepRest : ∀ (rs : List VRegInst) (sA sB : VRegState),
                (∀ i ∈ rs, v ∉ vregInstDef i) →
                evalVRegInsts abi fn derivedSet oracle rs sA = some sB → sB.env v = sA.env v := by
              intro rs
              induction rs with
              | nil => intro _ _ _ h0; cases h0; rfl
              | cons r0 rt ihr =>
                intro sA sB hN h0
                simp only [evalVRegInsts] at h0
                cases hs1 : evalVRegInst abi fn derivedSet oracle sA r0 with
                | none => rw [hs1] at h0; cases h0
                | some sM =>
                  rw [hs1] at h0
                  rw [ihr sM sB (fun i hi => hN i (List.mem_cons_of_mem _ hi)) h0]
                  exact evalVRegInst_preserves_other abi fn derivedSet oracle sA sM r0 v
                    (hN r0 List.mem_cons_self) hs1
            have hNotDefR : ∀ i ∈ rest, v ∉ vregInstDef i := fun i hi hd =>
              hInR (hO i (List.mem_cons_of_mem _ hi) hd ▸ hi)
            refine ⟨by rw [hKeepRest rest _ st1 hNotDefR hR]; simp, hMatch⟩
        · exact ih stMid st1 (fun i hi => hO i (List.mem_cons_of_mem _ hi)) hInRest hR
  exact hAux vBlk.insts vSt0 vSt1 hOnly hConstIn hRun

/-- CFG edge entailment soundness: if `checkCfgEdge` accepts `u -> pTgt` targeting `vTgt` with
    `args`, then `EqSat` holds at `pTgt`'s witness entry state! -/
private theorem checkCfgEdge_sim
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (sched : GcSched)
    (vBlk vTgt : VRegBlock) (hvBlk : vBlk ∈ vFn.blocks) (hvTgt : vTgt ∈ vFn.blocks)
    (hvSucc : vTgt.bid ∈ vregBlockSuccs vBlk.term)
    (args : List VarId) (argVals : List RtVal) (pTgtId : BlockId)
    (ast : AllocAbsState) (vSt : VRegState) (pSt : PhysState)
    (hDomTree : checkDomTree vFn wit.domParent wit.domDepth = true)
    (hNodupTgt : vTgt.params.Nodup)
    (hTgtWf : ∀ e, mapFind? wit.entryEqs pTgtId = some e → EqSet.wf e)
    (hConstHere : ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
      vSt.env v = some (immToRtVal c) ∧ valMatchesRep (effRepOf abi vFn derivedSet v) (immToRtVal c))
    (hEdge : checkCfgEdge abi vFn derivedSet (vregBlockMap vFn) wit vTgt.bid args pTgtId ast = true)
    (hFindTgt : mapFind? (vregBlockMap vFn) vTgt.bid = some vTgt)
    (hArgsM : args.mapM vSt.env = some argVals)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast vBlk.bid vSt pSt) :
    ∃ astTgt,
      mapFind? wit.blkMap pTgtId = some vTgt.bid ∧
      entryAbsState pFn wit pTgtId = some astTgt ∧
      argVals.length = vTgt.params.length ∧
      EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched astTgt vTgt.bid
        { vSt with env := bindEdgeParams vTgt.params argVals vSt.env } pSt := by
  unfold checkCfgEdge at hEdge
  rw [hFindTgt] at hEdge
  cases hBm : mapFind? wit.blkMap pTgtId with
  | none => simp [hBm] at hEdge
  | some mappedV =>
    cases hEq : mapFind? wit.entryEqs pTgtId with
    | none => simp [hBm, hEq] at hEdge
    | some reqEqs =>
      cases hSl : mapFind? wit.entrySlotState pTgtId with
      | none => simp [hBm, hEq, hSl] at hEdge
      | some reqSlots =>
        cases hFl : mapFind? wit.entryFlagEq pTgtId with
        | none => simp [hBm, hEq, hSl, hFl] at hEdge
        | some reqFlag =>
          cases hGc : mapFind? wit.entryGcCount pTgtId with
          | none => simp [hBm, hEq, hSl, hFl, hGc] at hEdge
          | some reqGc =>
            cases hEx : mapFind? wit.entryExtraArgc pTgtId with
            | none => simp [hBm, hEq, hSl, hFl, hGc, hEx] at hEdge
            | some reqExtra =>
              cases hFr : mapFind? wit.entryFramed pTgtId with
              | none => simp [hBm, hEq, hSl, hFl, hGc, hEx, hFr] at hEdge
              | some reqFramed =>
                simp only [hBm, hEq, hSl, hFl, hGc, hEx, hFr, Bool.and_eq_true, beq_iff_eq] at hEdge
                obtain ⟨⟨⟨⟨⟨⟨⟨⟨hMapEq, hDirEq⟩, hSlotLe⟩, hFlagOk⟩, hGcEq⟩, hExEq⟩, hFrEq⟩, hNhrIEq⟩, hNhrREq⟩ := hEdge
                subst hMapEq; subst hGcEq; subst hExEq; subst hFrEq
                -- Unpack `checkDirectEdgeEqs`:
                unfold checkDirectEdgeEqs at hDirEq
                cases hLenB : (args.length != vTgt.params.length) with
                | true => simp [hLenB] at hDirEq
                | false =>
                  simp only [hLenB, Bool.false_eq_true, ↓reduceIte] at hDirEq
                  have hArgsLen : args.length = vTgt.params.length := bne_eq_false_iff_eq.mp hLenB
                  have hValLen : argVals.length = vTgt.params.length := by
                    rw [list_mapM_length vSt.env args argVals hArgsM]; exact hArgsLen
                  cases hRepsOk : (vTgt.params.zip args).all
                      (fun pa => effRepOf abi vFn derivedSet pa.1 == effRepOf abi vFn derivedSet pa.2) with
                  | false => simp [hRepsOk] at hDirEq
                  | true =>
                    simp only [hRepsOk, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hDirEq
                    obtain ⟨hBindEnv, hKeepEnv⟩ := foldl_env_bind_distinct vTgt.params argVals vSt.env hValLen hNodupTgt
                    obtain ⟨hPMapBind, hPMapKeep⟩ := foldl_paramMap_find vTgt.params args .empty hArgsLen hNodupTgt
                    refine ⟨{ eqs := reqEqs, slots := reqSlots, flagEq := reqFlag,
                              curGcCount := ast.curGcCount, curExtraArgc := ast.curExtraArgc,
                              framed := ast.framed, mvCount := none, mvMarker := none,
                              nhrInitDone := witNhrInitDone wit pTgtId,
                              nhrRestored := witNhrRestored wit pTgtId, seenConsts := .empty },
                      rfl, by simp [entryAbsState, hEq, hSl, hFl, hGc, hEx, hFr], hValLen, ?_⟩
                    refine {
                      eqWf := hTgtWf reqEqs hEq
                      eqSound := fun v l hHas => by
                        unfold eqHas eqHasKey at hHas
                        cases hbv : mapFind? reqEqs.byVar v with
                        | none => simp [hbv] at hHas
                        | some lm =>
                          simp only [hbv] at hHas
                          cases hlk : mapFind? lm l.toKey with
                          | none => simp [hlk] at hHas
                          | some u =>
                            have hInner := mapAll_sound _ reqEqs.byVar v lm hDirEq hbv
                            have hInPost := mapAll_sound _ lm l.toKey u hInner hlk
                            change eqHas (killScratch abi ast.eqs) _ l = true at hInPost
                            obtain ⟨hInAst, _⟩ := eqHas_eqKillLocs_imp ast.eqs hSat.eqWf _ _ l hInPost
                            by_cases hvParam : v ∈ vTgt.params
                            · obtain ⟨j, hj⟩ := List.getElem?_of_mem hvParam
                              have hjLt : j < vTgt.params.length := by
                                cases h : decide (j < vTgt.params.length)
                                · rw [List.getElem?_eq_none (by simp at h; omega)] at hj; cases hj
                                · simpa using h
                              cases ha : args[j]? with
                              | none => rw [List.getElem?_eq_none_iff] at ha; omega
                              | some aVar =>
                                cases hvA : argVals[j]? with
                                | none => rw [List.getElem?_eq_none_iff] at hvA; omega
                                | some valA =>
                                  rw [hPMapBind j v aVar hj ha] at hInAst
                                  obtain ⟨valA', hEnvA, hRelA⟩ := hSat.eqSound aVar l hInAst
                                  have hEnvA2 := list_mapM_getElem? vSt.env args argVals hArgsM j aVar valA ha hvA
                                  rw [hEnvA2] at hEnvA; cases hEnvA
                                  have hRepEq : effRepOf abi vFn derivedSet v = effRepOf abi vFn derivedSet aVar :=
                                    beq_iff_eq.mp (zip_all_getElem?
                                      (fun x y => effRepOf abi vFn derivedSet x == effRepOf abi vFn derivedSet y)
                                      vTgt.params args hRepsOk j v aVar hj ha)
                                  refine ⟨valA, hBindEnv j v valA hj hvA, ?_⟩
                                  rw [hRepEq]; exact hRelA
                            · rw [hPMapKeep v hvParam] at hInAst
                              simp only [mapFind?] at hInAst
                              obtain ⟨valV, hEnv, hRel⟩ := hSat.eqSound v l hInAst
                              exact ⟨valV, by dsimp only [bindEdgeParams]; rw [hKeepEnv v hvParam]; exact hEnv, hRel⟩
                      slotWf := ⟨slotLe_wf_of_right reqSlots ast.slots hSlotLe hSat.slotWf.1,
                                 by rw [slotLe_size_eq reqSlots ast.slots hSlotLe]; exact hSat.slotWf.2⟩
                      slotSound := fun l idx hIdx hSafe => by
                        have hLe := slotLe_sound reqSlots ast.slots hSlotLe idx
                        rw [hSafe] at hLe
                        cases hAstS : slotGet ast.slots idx with
                        | unknown => simp [hAstS, slotKindLe] at hLe
                        | rawVal => simp [hAstS, slotKindLe] at hLe
                        | valSafe => exact hSat.slotSound l idx hIdx hAstS
                      flagSound := fun op va vb hReqFl => by
                        dsimp only [] at hReqFl
                        rw [hReqFl] at hFlagOk
                        simp only [beq_iff_eq] at hFlagOk
                        have hPost : killFlagVars ast.flagEq vTgt.params = some (op, va, vb) := hFlagOk
                        cases hOld : ast.flagEq with
                        | none => rw [hOld] at hPost; cases hPost
                        | some triple =>
                          rcases triple with ⟨op0, a0, b0⟩
                          rw [hOld] at hPost
                          dsimp only [killFlagVars] at hPost
                          split at hPost; · cases hPost
                          rename_i hNotCont
                          cases hPost
                          have hna : va ∉ vTgt.params := fun h => by
                            have hc : vTgt.params.contains va = true := List.elem_eq_true_of_mem h
                            simp only [hc, Bool.true_or] at hNotCont; exact hNotCont trivial
                          have hnb : vb ∉ vTgt.params := fun h => by
                            have hc : vTgt.params.contains vb = true := List.elem_eq_true_of_mem h
                            simp only [hc, Bool.or_true] at hNotCont; exact hNotCont trivial
                          obtain ⟨valA, valB, b, hA, hB, hCmp, hPf⟩ := hSat.flagSound op va vb hOld
                          exact ⟨valA, valB, b, by dsimp only [bindEdgeParams]; rw [hKeepEnv va hna]; exact hA,
                                 by dsimp only [bindEdgeParams]; rw [hKeepEnv vb hnb]; exact hB, hCmp, hPf⟩
                      gcCountEq := hSat.gcCountEq
                      gcCountLe := hSat.gcCountLe
                      extraArgcEq := hSat.extraArgcEq
                      extraArgcLe := hSat.extraArgcLe
                      framedEq := hSat.framedEq
                      heapRel := hSat.heapRel
                      ioEq := hSat.ioEq
                      gcIdxEq := hSat.gcIdxEq
                      constDomInv := fun v defBlk c hUC hDomTgt hNeTgt => by
                        have hNotParam : v ∉ vTgt.params := (collectConstDefs_sound vFn v defBlk c hUC).1 vTgt hvTgt
                        have hDomPred := dominates_pred_of_domTree vFn wit.domParent wit.domDepth hDomTree
                          vBlk hvBlk vTgt.bid hvSucc defBlk hDomTgt hNeTgt
                        dsimp only [bindEdgeParams]
                        rw [hKeepEnv v hNotParam]
                        by_cases hDefHere : defBlk = vBlk.bid
                        · subst hDefHere
                          exact hConstHere v c hUC
                        · exact hSat.constDomInv v defBlk c hUC hDomPred hDefHere
                      constSeenInv := fun _ _ _ h => by simp [mapFind?] at h
                      mvCountInv := fun _ h => by cases h
                      mvMarkerInv := fun _ h => by cases h
                      rawMvClean := hSat.rawMvClean
                      hpRegInv := fun hNotB => by rw [← hNhrIEq, ← hNhrREq] at hNotB; exact hSat.hpRegInv hNotB
                      hlRegInv := fun hNotB => by rw [← hNhrIEq, ← hNhrREq] at hNotB; exact hSat.hlRegInv hNotB
                      nhrSaved12Inv := fun hCond => by rw [← hNhrIEq] at hCond; exact hSat.nhrSaved12Inv hCond
                      nhrSaved13Inv := fun hCond => by rw [← hNhrIEq] at hCond; exact hSat.nhrSaved13Inv hCond
                      protectedTcInv := hSat.protectedTcInv
                    }

/-- Physical stuttering block soundness: executes `0` VReg steps, preserves `EqSat` into `pTgt`,
    produces zero I/O, and strictly decreases `physRank` (`rNext < rCur`). -/
private theorem checkStutterBlock_sim
    (abi : TargetAbiGc) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (derivedSet : NatSet) (oracle : CallOracle) (sched : GcSched)
    (vBlkId : BlockId) (pBlk : PhysBlock) (ast0 : AllocAbsState) (vSt : VRegState) (pSt : PhysState)
    (hAbi : isValidTargetAbi abi = true)
    (hTgtWf : ∀ pTgt e, pBlk.term = .pJmp pTgt → mapFind? wit.entryEqs pTgt = some e → EqSet.wf e)
    (hStut : checkStutterBlock abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId pBlk ast0 = true)
    (hSat : EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched ast0 vBlkId vSt pSt) :
    ∃ pTgt pSt1 astTgt rCur rNext,
      pBlk.term = .pJmp pTgt ∧
      evalPhysInsts abi pFn oracle sched pBlk.insts pSt = some pSt1 ∧
      mapFind? wit.blkMap pTgt = some vBlkId ∧
      mapFind? wit.physRank pBlk.bid = some rCur ∧
      mapFind? wit.physRank pTgt = some rNext ∧
      rNext < rCur ∧
      entryAbsState pFn wit pTgt = some astTgt ∧
      EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched astTgt vBlkId vSt pSt1 := by
  unfold checkStutterBlock at hStut
  have hFoldInsts : ∀ (insts : List PhysInst) (astA : AllocAbsState) (pA : PhysState) (astB : AllocAbsState),
      EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched astA vBlkId vSt pA →
      insts.foldl (fun acc pi => match acc with
        | none => none
        | some st => if isUnpairedPhysInst pi then
            stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId st pi else none) (some astA) = some astB →
      ∃ pB, evalPhysInsts abi pFn oracle sched insts pA = some pB ∧
        EqSat abi vFn pFn wit derivedSet (collectConstDefs vFn) sched astB vBlkId vSt pB := by
    intro insts
    induction insts with
    | nil => intro astA pA astB hS hF; cases hF; exact ⟨pA, rfl, hS⟩
    | cons pi rest ih =>
      intro astA pA astB hS hF
      simp only [List.foldl_cons] at hF
      cases hUnp : isUnpairedPhysInst pi with
      | false =>
        simp only [hUnp, Bool.false_eq_true, ↓reduceIte] at hF
        have hNone : ∀ (xs : List PhysInst), xs.foldl (fun acc pi => match acc with
          | none => none
          | some st => if isUnpairedPhysInst pi then
              stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId st pi else none) none = none := by
          intro xs; induction xs with | nil => rfl | cons _ rs ihs => exact ihs
        rw [hNone rest] at hF; cases hF
      | true =>
        simp only [hUnp, ↓reduceIte] at hF
        cases hStep : stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId astA pi with
        | none =>
          rw [hStep] at hF
          have hNone : ∀ (xs : List PhysInst), xs.foldl (fun acc pi => match acc with
            | none => none
            | some st => if isUnpairedPhysInst pi then
                stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId st pi else none) none = none := by
            intro xs; induction xs with | nil => rfl | cons _ rs ihs => exact ihs
          rw [hNone rest] at hF; cases hF
        | some astM =>
          rw [hStep] at hF
          obtain ⟨pM, hP1, hSatM⟩ := stepUnpairedEdit_sim abi vFn pFn wit derivedSet
            (collectConstDefs vFn) oracle sched vBlkId hAbi astA astM pi vSt pA hS hStep
          obtain ⟨pB, hPRest, hSatB⟩ := ih astM pM astB hSatM hF
          exact ⟨pB, by simp [evalPhysInsts, hP1, hPRest], hSatB⟩
  cases hEndOpt : pBlk.insts.foldl (fun acc pi => match acc with
      | none => none
      | some st => if isUnpairedPhysInst pi then
          stepUnpairedEdit abi vFn pFn wit derivedSet (collectConstDefs vFn) vBlkId st pi else none) (some ast0) with
  | none => rw [hEndOpt] at hStut; cases hStut
  | some astEnd =>
    rw [hEndOpt] at hStut
    cases hTerm : pBlk.term with
    | pJmp pTgt =>
      rw [hTerm] at hStut
      obtain ⟨pSt1, hEvalP, hSatEnd⟩ := hFoldInsts pBlk.insts ast0 pSt astEnd hSat hEndOpt
      cases hBm : mapFind? wit.blkMap pTgt with
      | none => simp [hBm] at hStut
      | some vTgtId =>
        cases hRc : mapFind? wit.physRank pBlk.bid with
        | none => simp [hBm, hRc] at hStut
        | some rCur =>
          cases hRn : mapFind? wit.physRank pTgt with
          | none => simp [hBm, hRc, hRn] at hStut
          | some rNext =>
            cases hEq : mapFind? wit.entryEqs pTgt with
            | none => simp [hBm, hRc, hRn, hEq] at hStut
            | some reqEqs =>
              cases hSl : mapFind? wit.entrySlotState pTgt with
              | none => simp [hBm, hRc, hRn, hEq, hSl] at hStut
              | some reqSlots =>
                cases hFl : mapFind? wit.entryFlagEq pTgt with
                | none => simp [hBm, hRc, hRn, hEq, hSl, hFl] at hStut
                | some reqFlag =>
                  cases hGc : mapFind? wit.entryGcCount pTgt with
                  | none => simp [hBm, hRc, hRn, hEq, hSl, hFl, hGc] at hStut
                  | some reqGc =>
                    cases hEx : mapFind? wit.entryExtraArgc pTgt with
                    | none => simp [hBm, hRc, hRn, hEq, hSl, hFl, hGc, hEx] at hStut
                    | some reqExtra =>
                      cases hFr : mapFind? wit.entryFramed pTgt with
                      | none => simp [hBm, hRc, hRn, hEq, hSl, hFl, hGc, hEx, hFr] at hStut
                      | some reqFramed =>
                        simp only [hBm, hRc, hRn, hEq, hSl, hFl, hGc, hEx, hFr,
                          Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hStut
                        obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨hVId, hRankLt⟩, hSub⟩, hSLe⟩, hFlOk⟩, hGcEq⟩, hExEq⟩, hFrEq⟩, hNhrIEq⟩, hNhrREq⟩ := hStut
                        subst hVId; subst hGcEq; subst hExEq; subst hFrEq
                        refine ⟨pTgt, pSt1,
                          { eqs := reqEqs, slots := reqSlots, flagEq := reqFlag,
                            curGcCount := astEnd.curGcCount, curExtraArgc := astEnd.curExtraArgc,
                            framed := astEnd.framed, mvCount := none, mvMarker := none,
                            nhrInitDone := witNhrInitDone wit pTgt,
                            nhrRestored := witNhrRestored wit pTgt, seenConsts := .empty },
                          rCur, rNext, rfl, hEvalP, hBm, rfl, hRn, hRankLt,
                          by simp [entryAbsState, hEq, hSl, hFl, hGc, hEx, hFr], ?_⟩
                        refine {
                          eqWf := hTgtWf pTgt reqEqs hTerm hEq
                          eqSound := fun v l hHas => by
                            have hInPost := eqSubset_sound reqEqs (killScratch abi astEnd.eqs) hSub v l hHas
                            obtain ⟨hInEnd, _⟩ := eqHas_eqKillLocs_imp astEnd.eqs hSatEnd.eqWf _ v l hInPost
                            exact hSatEnd.eqSound v l hInEnd
                          slotWf := ⟨slotLe_wf_of_right reqSlots astEnd.slots hSLe hSatEnd.slotWf.1,
                                     by rw [slotLe_size_eq reqSlots astEnd.slots hSLe]; exact hSatEnd.slotWf.2⟩
                          slotSound := fun l idx hIdx hSafe => by
                            have hLe := slotLe_sound reqSlots astEnd.slots hSLe idx
                            rw [hSafe] at hLe
                            cases hAstS : slotGet astEnd.slots idx with
                            | unknown => simp [hAstS, slotKindLe] at hLe
                            | rawVal => simp [hAstS, slotKindLe] at hLe
                            | valSafe => exact hSatEnd.slotSound l idx hIdx hAstS
                          flagSound := fun op va vb hReqFl => by
                            dsimp only [] at hReqFl
                            rw [hReqFl] at hFlOk
                            simp only [beq_iff_eq] at hFlOk
                            exact hSatEnd.flagSound op va vb hFlOk
                          gcCountEq := hSatEnd.gcCountEq
                          gcCountLe := hSatEnd.gcCountLe
                          extraArgcEq := hSatEnd.extraArgcEq
                          extraArgcLe := hSatEnd.extraArgcLe
                          framedEq := hSatEnd.framedEq
                          heapRel := hSatEnd.heapRel
                          ioEq := hSatEnd.ioEq
                          gcIdxEq := hSatEnd.gcIdxEq
                          constDomInv := hSatEnd.constDomInv
                          constSeenInv := fun _ _ _ h => by simp [mapFind?] at h
                          mvCountInv := fun _ h => by cases h
                          mvMarkerInv := fun _ h => by cases h
                          rawMvClean := hSatEnd.rawMvClean
                          hpRegInv := fun hNotB => by rw [← hNhrIEq, ← hNhrREq] at hNotB; exact hSatEnd.hpRegInv hNotB
                          hlRegInv := fun hNotB => by rw [← hNhrIEq, ← hNhrREq] at hNotB; exact hSatEnd.hlRegInv hNotB
                          nhrSaved12Inv := fun hCond => by rw [← hNhrIEq] at hCond; exact hSatEnd.nhrSaved12Inv hCond
                          nhrSaved13Inv := fun hCond => by rw [← hNhrIEq] at hCond; exact hSatEnd.nhrSaved13Inv hCond
                          protectedTcInv := hSatEnd.protectedTcInv
                        }
    | _ => rw [hTerm] at hStut; simp at hStut

/-- Unpacked per-function witness properties extracted from `checkAllocFn = true`. -/
private structure CheckedFnProps (abi : TargetAbiGc) (vMod : VRegMirMod)
    (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness) : Prop where
  abiVarEq     : vFn.abiVariant = pFn.abiVariant
  isFramedEq   : vFn.isFramed = pFn.isFramed
  paramsDist   : vFn.params.map Prod.fst |>.Nodup
  vBlksDist    : (vFn.blocks.map VRegBlock.bid).Nodup
  blkParamsNd  : ∀ b ∈ vFn.blocks, b.params.Nodup
  paramsRepOk  : ∀ p ∈ vFn.params, effRepOf abi vFn (computeDerivedSet vFn) p.1 = p.2
  realBelowGh  : ∀ p ∈ vFn.params, p.1 < vFn.ghostBase
  layoutValid  : isValidFrameLayout pFn.layout = true
  domTreeOk    : checkDomTree vFn wit.domParent wit.domDepth = true
  witEqWf      : ∀ pb ∈ pFn.blocks, ∀ e, mapFind? wit.entryEqs pb.bid = some e → EqSet.wf e
  entryExLe    : (if vFn.params.length > abi.argRegs.length then vFn.params.length - abi.argRegs.length else 0) ≤ pFn.layout.maxExtraArgc
  entryPBlk    : ∃ pb, mapFind? (physBlockMap pFn) pFn.entryBlk = some pb
  closedEdges  : ∀ pb ∈ pFn.blocks,
                   (∀ t, pb.term = .pJmp t → ∃ pb', mapFind? (physBlockMap pFn) t = some pb') ∧
                   (∀ op t f, pb.term = .pBr op t f →
                     (∃ pb', mapFind? (physBlockMap pFn) t = some pb') ∧
                     (∃ pb', mapFind? (physBlockMap pFn) f = some pb'))
  entryOk      : ∃ ast0,
                   mapFind? wit.blkMap pFn.entryBlk = some vFn.entryBlk ∧
                   entryAbsState pFn wit pFn.entryBlk = some ast0 ∧
                   eqSubset ast0.eqs (buildEntryEqs abi vFn) = true ∧
                   ast0.slots = deriveEntrySlotTree abi pFn.layout vFn.params ∧
                   ast0.flagEq = none ∧
                   ast0.curGcCount = 0 ∧
                   ast0.curExtraArgc = (if vFn.params.length > abi.argRegs.length then vFn.params.length - abi.argRegs.length else 0) ∧
                   ast0.framed = false ∧
                   ast0.nhrInitDone = false ∧
                   ast0.nhrRestored = false
  blksOk       : ∀ pBlk ∈ pFn.blocks,
                   ∃ vBlkId ast0,
                     mapFind? wit.blkMap pBlk.bid = some vBlkId ∧
                     entryAbsState pFn wit pBlk.bid = some ast0 ∧
                     (if setContains wit.stutterBlks pBlk.bid then
                        checkStutterBlock abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) vBlkId pBlk ast0 = true
                      else
                        ∃ vBlk astMid,
                          mapFind? (vregBlockMap vFn) vBlkId = some vBlk ∧
                          checkAlignInsts abi vMod vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn)
                            vBlkId vBlk.insts pBlk.insts ast0 = some astMid ∧
                          checkAlignTerm abi vMod vFn pFn (vregBlockMap vFn) wit (computeDerivedSet vFn)
                            astMid vBlk.term pBlk.term = true)

private theorem checkAllocFn_props (abi : TargetAbiGc) (vMod : VRegMirMod)
    (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (hOk : checkAllocFn abi vMod vFn pFn wit = true) :
    CheckedFnProps abi vMod vFn pFn wit := by
  have hBoolGuard : ∀ (b : Bool) (x : Bool), (if b = true then false else x) = true → b = false ∧ x = true := by
    intro b x h; cases b <;> simp at h; exact ⟨rfl, h⟩
  have hPropGuard : ∀ (P : Prop) [Decidable P] (x : Bool), (if P then false else x) = true → ¬ P ∧ x = true := by
    intro P _ x h; by_cases hp : P <;> simp [hp] at h; exact ⟨hp, h⟩
  unfold checkAllocFn at hOk
  obtain ⟨_, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h2, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h3, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h4, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨_, hOk⟩ := hPropGuard _ _ hOk
  obtain ⟨h6, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h7, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h8, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h9, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h10, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨_, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h12, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨_, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨_, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h15, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h16, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h17, hOk⟩ := hPropGuard _ _ hOk
  obtain ⟨h18, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h19, hOk⟩ := hBoolGuard _ _ hOk
  obtain ⟨h20, hOk⟩ := hBoolGuard _ _ hOk
  simp only [Bool.or_eq_false_iff, Bool.not_eq_false', bne_eq_false_iff_eq] at h2 h3 h4 h6 h7 h8 h9 h10 h12 h15 h16 h19 h20
  refine {
    abiVarEq := h2.1
    isFramedEq := h3
    paramsDist := varsDistinct_nodup _ h6
    vBlksDist := varsDistinct_nodup _ h7
    blkParamsNd := fun b hb => varsDistinct_nodup b.params (List.all_eq_true.mp h9 b hb)
    paramsRepOk := fun p hp => beq_iff_eq.mp (List.all_eq_true.mp h12 p hp)
    realBelowGh := fun p hp => by
      unfold checkRealVarsBelowGhost at h10
      simp only [Bool.and_eq_true] at h10
      exact decide_eq_true_eq.mp (List.all_eq_true.mp h10.1 p hp)
    layoutValid := h4.1
    domTreeOk := h15
    witEqWf := fun pb hpb e he => by
      unfold checkWitnessUpfront at h16
      have hB := List.all_eq_true.mp h16 pb hpb
      rw [he] at hB
      cases hs : mapFind? wit.entrySlotState pb.bid with
      | none => simp [hs] at hB
      | some _ =>
        cases hg : mapFind? wit.entryGcCount pb.bid with
        | none => simp [hs, hg] at hB
        | some _ =>
          cases hx : mapFind? wit.entryExtraArgc pb.bid with
          | none => simp [hs, hg, hx] at hB
          | some _ =>
            cases hf : mapFind? wit.entryFramed pb.bid with
            | none => simp [hs, hg, hx, hf] at hB
            | some _ =>
              simp only [hs, hg, hx, hf, Bool.and_eq_true] at hB
              exact checkEqSetWf_sound e hB.1.1.1.1.1.1.1
    entryExLe := by omega
    entryPBlk := by
      cases h : mapFind? (physBlockMap pFn) pFn.entryBlk with
      | none => simp [h] at h18
      | some pb => exact ⟨pb, rfl⟩
    closedEdges := fun pb hpb => by
      have hB := List.all_eq_true.mp h19 pb hpb
      refine ⟨fun t ht => ?_, fun op t f hbr => ?_⟩
      · rw [ht] at hB
        cases hm : mapFind? (physBlockMap pFn) t with
        | none => simp [hm] at hB
        | some pb' => exact ⟨pb', rfl⟩
      · rw [hbr] at hB
        simp only [Bool.and_eq_true] at hB
        refine ⟨?_, ?_⟩
        · cases hm : mapFind? (physBlockMap pFn) t with
          | none => simp [hm] at hB
          | some pb' => exact ⟨pb', rfl⟩
        · cases hm : mapFind? (physBlockMap pFn) f with
          | none => simp [hm] at hB
          | some pb' => exact ⟨pb', rfl⟩
    entryOk := by
      cases hm1 : mapFind? wit.blkMap pFn.entryBlk with
      | none => rw [hm1] at h20; cases h20
      | some vB0 =>
        cases hm2 : mapFind? wit.entryEqs pFn.entryBlk with
        | none => rw [hm1, hm2] at h20; cases h20
        | some reqE0 =>
          cases hm3 : mapFind? wit.entrySlotState pFn.entryBlk with
          | none => rw [hm1, hm2, hm3] at h20; cases h20
          | some reqS0 =>
            cases hm4 : mapFind? wit.entryFlagEq pFn.entryBlk with
            | none => rw [hm1, hm2, hm3, hm4] at h20; cases h20
            | some reqF0 =>
              cases hm5 : mapFind? wit.entryGcCount pFn.entryBlk with
              | none => rw [hm1, hm2, hm3, hm4, hm5] at h20; cases h20
              | some reqGc0 =>
                cases hm6 : mapFind? wit.entryExtraArgc pFn.entryBlk with
                | none => rw [hm1, hm2, hm3, hm4, hm5, hm6] at h20; cases h20
                | some reqEx0 =>
                  cases hm7 : mapFind? wit.entryFramed pFn.entryBlk with
                  | none => rw [hm1, hm2, hm3, hm4, hm5, hm6, hm7] at h20; cases h20
                  | some reqFr0 =>
                    rw [hm1, hm2, hm3, hm4, hm5, hm6, hm7] at h20
                    dsimp only [] at h20
                    simp only [Bool.and_eq_true, beq_iff_eq] at h20
                    obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨hb0, _⟩, hSub⟩, hS0⟩, hF0⟩, hGc0⟩, hEx0⟩, hFr0⟩, hNhrI0⟩, hNhrR0⟩ := h20
                    subst hb0
                    have hS0Eq : reqS0 = deriveEntrySlotTree abi pFn.layout vFn.params := slotEq_sound reqS0 _ hS0
                    have hF0Eq : reqF0 = none := by cases reqF0 with | none => rfl | some _ => simp at hF0
                    exact ⟨{ eqs := reqE0, slots := reqS0, flagEq := reqF0, curGcCount := reqGc0,
                             curExtraArgc := reqEx0, framed := reqFr0, mvCount := none, mvMarker := none,
                             nhrInitDone := witNhrInitDone wit pFn.entryBlk,
                             nhrRestored := witNhrRestored wit pFn.entryBlk, seenConsts := .empty },
                      rfl, by simp [entryAbsState, hm2, hm3, hm4, hm5, hm6, hm7], hSub, hS0Eq, hF0Eq, hGc0, hEx0, hFr0, hNhrI0, hNhrR0⟩
    blksOk := fun pBlk hpBlk => by
      have hB := List.all_eq_true.mp hOk pBlk hpBlk
      cases hm1 : mapFind? wit.blkMap pBlk.bid with
      | none => rw [hm1] at hB; cases hB
      | some vBlkId =>
        cases hm2 : mapFind? wit.entryEqs pBlk.bid with
        | none => rw [hm1, hm2] at hB; cases hB
        | some reqEqs =>
          cases hm3 : mapFind? wit.entrySlotState pBlk.bid with
          | none => rw [hm1, hm2, hm3] at hB; cases hB
          | some reqSlots =>
            cases hm4 : mapFind? wit.entryFlagEq pBlk.bid with
            | none => rw [hm1, hm2, hm3, hm4] at hB; cases hB
            | some reqFlag =>
              cases hm5 : mapFind? wit.entryGcCount pBlk.bid with
              | none => rw [hm1, hm2, hm3, hm4, hm5] at hB; cases hB
              | some reqGc =>
                cases hm6 : mapFind? wit.entryExtraArgc pBlk.bid with
                | none => rw [hm1, hm2, hm3, hm4, hm5, hm6] at hB; cases hB
                | some reqExtra =>
                  cases hm7 : mapFind? wit.entryFramed pBlk.bid with
                  | none => rw [hm1, hm2, hm3, hm4, hm5, hm6, hm7] at hB; cases hB
                  | some reqFramed =>
                    rw [hm1, hm2, hm3, hm4, hm5, hm6, hm7] at hB
                    dsimp only [] at hB
                    let st0 : AllocAbsState := {
                      eqs := reqEqs, slots := reqSlots, flagEq := reqFlag,
                      curGcCount := reqGc, curExtraArgc := reqExtra, framed := reqFramed,
                      mvCount := none, mvMarker := none,
                      nhrInitDone := witNhrInitDone wit pBlk.bid,
                      nhrRestored := witNhrRestored wit pBlk.bid, seenConsts := .empty }
                    refine ⟨vBlkId, st0, rfl, by simp [entryAbsState, hm2, hm3, hm4, hm5, hm6, hm7, st0], ?_⟩
                    by_cases hSt : setContains wit.stutterBlks pBlk.bid = true
                    · simp only [hSt, ↓reduceIte] at hB ⊢; exact hB
                    · simp only [hSt, Bool.false_eq_true, ↓reduceIte] at hB ⊢
                      cases hv : mapFind? (vregBlockMap vFn) vBlkId with
                      | none => rw [hv] at hB; cases hB
                      | some vBlk =>
                        rw [hv] at hB; dsimp only [] at hB
                        cases ha : checkAlignInsts abi vMod vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) vBlkId vBlk.insts pBlk.insts st0 with
                        | none => rw [ha] at hB; cases hB
                        | some stMid =>
                          rw [ha] at hB; dsimp only [] at hB
                          exact ⟨vBlk, stMid, rfl, ha, hB⟩
  }

/-- Non-stuttering block + terminator lockstep simulation: given `EqSat` at `(vBlk, pBlk)`
    (non-stuttering) and `evalVRegBlk` executing `vFuel + 1` steps without `.ub`, EITHER
    both terminate immediately with `OutcomeRel`, OR both transition to `(vTgt, pTgt)` with `EqSat`! -/
private theorem nonStutterStep_sim
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (oracle : CallOracle) (sched : GcSched)
    (hAbi : isValidTargetAbi abi = true) (hOr : CallOracle.relocEquiv vMod oracle)
    (hProps : CheckedFnProps abi vMod vFn pFn wit)
    (vBlk : VRegBlock) (pBlk : PhysBlock) (ast0 astMid : AllocAbsState)
    (vSt : VRegState) (pSt : PhysState)
    (hvMap : mapFind? (vregBlockMap vFn) vBlk.bid = some vBlk)
    (hpMap : mapFind? (physBlockMap pFn) pBlk.bid = some pBlk)
    (hAlign : checkAlignInsts abi vMod vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn)
                vBlk.bid vBlk.insts pBlk.insts ast0 = some astMid)
    (hTerm : checkAlignTerm abi vMod vFn pFn (vregBlockMap vFn) wit (computeDerivedSet vFn)
               astMid vBlk.term pBlk.term = true)
    (hSat : EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast0 vBlk.bid vSt pSt)
    (vFuel : Nat)
    (hVNeUb : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (vFuel + 1) vBlk.bid vSt ≠ .ub) :
    ∃ pSt1, evalPhysInsts abi pFn oracle sched pBlk.insts pSt = some pSt1 ∧
      ((∀ pFuel,
        evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt ≠ .ub ∧
        OutcomeRel vMod sched vFn.retReps
          (evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (vFuel + 1) vBlk.bid vSt)
          (evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt)) ∨
       (∃ vTgt pTgt astTgt vSt2,
          evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (vFuel + 1) vBlk.bid vSt =
            evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel vTgt vSt2 ∧
          (∀ pFuel,
            evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt =
              evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pFuel pTgt pSt1) ∧
          (∃ pb', mapFind? (physBlockMap pFn) pTgt = some pb') ∧
          mapFind? wit.blkMap pTgt = some vTgt ∧
          entryAbsState pFn wit pTgt = some astTgt ∧
          EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched astTgt vTgt vSt2 pSt1)) := by
  have hvBlkIn : vBlk ∈ vFn.blocks := (vregBlockMap_mem vFn vBlk.bid vBlk hvMap).1
  have hpBlkIn : pBlk ∈ pFn.blocks := (physBlockMap_mem pFn pBlk.bid pBlk hpMap).1
  have hVUnf : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (vFuel + 1) vBlk.bid vSt =
      (match evalVRegInsts abi vFn (computeDerivedSet vFn) oracle vBlk.insts vSt with
       | none => .ub
       | some st1 => match vBlk.term with
         | .jmp tgt args =>
           match mapFind? (vregBlockMap vFn) tgt, args.mapM st1.env with
           | some tBlk, some argVals =>
             if argVals.length != tBlk.params.length then .ub
             else evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel tgt
                    { st1 with env := bindEdgeParams tBlk.params argVals st1.env }
           | _, _ => .ub
         | .br op a b tBlk tArgs fBlk fArgs =>
           match st1.env a, st1.env b with
           | some va, some vb =>
             match evalCmp op va vb with
             | none => .ub
             | some cond =>
               let (tgt, args) := if cond then (tBlk, tArgs) else (fBlk, fArgs)
               match mapFind? (vregBlockMap vFn) tgt, args.mapM st1.env with
               | some tb, some argVals =>
                 if argVals.length != tb.params.length then .ub
                 else evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel tgt
                        { st1 with env := bindEdgeParams tb.params argVals st1.env }
               | _, _ => .ub
           | _, _ => .ub
         | .ret vals =>
           match vals.mapM st1.env with
           | some vs => .ret vs st1.heap st1.gcIdx st1.io
           | none => .ub
         | .tailcall callee args =>
           match args.mapM st1.env with
           | some vs => .tailcall callee vs st1.heap st1.gcIdx st1.io
           | none => .ub
         | .trap tk optPay =>
           match optPay with
           | none => .trap tk none st1.heap st1.gcIdx st1.io
           | some v => match st1.env v with | some pv => .trap tk (some pv) st1.heap st1.gcIdx st1.io | none => .ub) := by
    simp only [evalVRegBlk, hvMap]
  cases hVIns : evalVRegInsts abi vFn (computeDerivedSet vFn) oracle vBlk.insts vSt with
  | none => rw [hVUnf, hVIns] at hVNeUb; exact absurd rfl hVNeUb
  | some vSt1 =>
    obtain ⟨pSt1, hPIns, hSat1⟩ := checkAlignInsts_sim abi vMod vFn pFn wit (computeDerivedSet vFn)
      oracle sched vBlk hvBlkIn vBlk.insts pBlk.insts (fun _ h => h) ast0 astMid vSt vSt1 pSt hAbi hOr hSat hAlign hVIns
    refine ⟨pSt1, hPIns, ?_⟩
    have hConstHere : ∀ v c, findUniqueConst (collectConstDefs vFn) v = some (vBlk.bid, c) →
        vSt1.env v = some (immToRtVal c) ∧
        valMatchesRep (effRepOf abi vFn (computeDerivedSet vFn) v) (immToRtVal c) :=
      fun v c hUC => evalVRegInsts_const_in_blk abi vFn (computeDerivedSet vFn) oracle
        vBlk hvBlkIn hProps.vBlksDist v c hUC vSt vSt1 hVIns
    cases hVT : vBlk.term <;> cases hPT : pBlk.term <;> simp only [hVT, hPT, checkAlignTerm] at hTerm
    all_goals try cases hTerm
    · -- jmp / pJmp
      rename_i vTgtId args pTgtId
      rw [hVUnf, hVIns, hVT] at hVNeUb ⊢
      cases hFT : mapFind? (vregBlockMap vFn) vTgtId with
      | none => simp [hFT] at hVNeUb
      | some vTgt =>
        cases hAM : args.mapM vSt1.env with
        | none => simp [hFT, hAM] at hVNeUb
        | some argVals =>
          have hvTgtMem := vregBlockMap_mem vFn vTgtId vTgt hFT
          have hTgtBid : vTgt.bid = vTgtId := hvTgtMem.2
          subst hTgtBid
          obtain ⟨pb', hPb'⟩ := (hProps.closedEdges pBlk hpBlkIn).1 pTgtId hPT
          have hpTgtWf : ∀ e, mapFind? wit.entryEqs pTgtId = some e → EqSet.wf e := fun e he => by
            have hpm := physBlockMap_mem pFn pTgtId pb' hPb'
            rw [← hpm.2] at he
            exact hProps.witEqWf pb' hpm.1 e he
          obtain ⟨astTgt, hBm, hEnt, hLen, hSatTgt⟩ := checkCfgEdge_sim abi vFn pFn wit (computeDerivedSet vFn)
            sched vBlk vTgt hvBlkIn hvTgtMem.1 (by simp [hVT, vregBlockSuccs]) args argVals pTgtId astMid vSt1 pSt1
            hProps.domTreeOk (hProps.blkParamsNd vTgt hvTgtMem.1) hpTgtWf hConstHere hTerm hFT hAM hSat1
          right
          refine ⟨vTgt.bid, pTgtId, astTgt, { vSt1 with env := bindEdgeParams vTgt.params argVals vSt1.env }, ?_, ?_, ⟨pb', hPb'⟩, hBm, hEnt, hSatTgt⟩
          · simp [hFT, hAM, bne, hLen]
          · intro pFuel; simp [evalPhysBlk, hpMap, hPIns, hPT]
    · -- br / pBr
      rename_i op a b vT tArgs vF fArgs op' pT pF
      simp only [Bool.and_eq_true, beq_iff_eq] at hTerm
      obtain ⟨⟨⟨rfl, hFlEq⟩, hEdgeT⟩, hEdgeF⟩ := hTerm
      obtain ⟨va, vb, cond, hEnvA, hEnvB, hCmp, hPFl⟩ := hSat1.flagSound op a b hFlEq
      rw [hVUnf, hVIns, hVT] at hVNeUb ⊢
      simp only [hEnvA, hEnvB, hCmp] at hVNeUb ⊢
      cases cond with
      | true =>
        simp only [↓reduceIte] at hVNeUb ⊢
        cases hFT : mapFind? (vregBlockMap vFn) vT with
        | none => simp [hFT] at hVNeUb
        | some vTgt =>
          cases hAM : tArgs.mapM vSt1.env with
          | none => simp [hFT, hAM] at hVNeUb
          | some argVals =>
            have hvTgtMem := vregBlockMap_mem vFn vT vTgt hFT
            have hTgtBid : vTgt.bid = vT := hvTgtMem.2
            subst hTgtBid
            obtain ⟨⟨pb', hPb'⟩, _⟩ := (hProps.closedEdges pBlk hpBlkIn).2 op pT pF hPT
            have hpTgtWf : ∀ e, mapFind? wit.entryEqs pT = some e → EqSet.wf e := fun e he => by
              have hpm := physBlockMap_mem pFn pT pb' hPb'
              rw [← hpm.2] at he; exact hProps.witEqWf pb' hpm.1 e he
            obtain ⟨astTgt, hBm, hEnt, hLen, hSatTgt⟩ := checkCfgEdge_sim abi vFn pFn wit (computeDerivedSet vFn)
              sched vBlk vTgt hvBlkIn hvTgtMem.1 (by simp [hVT, vregBlockSuccs]) tArgs argVals pT astMid vSt1 pSt1
              hProps.domTreeOk (hProps.blkParamsNd vTgt hvTgtMem.1) hpTgtWf hConstHere hEdgeT hFT hAM hSat1
            right
            refine ⟨vTgt.bid, pT, astTgt, { vSt1 with env := bindEdgeParams vTgt.params argVals vSt1.env }, ?_, ?_, ⟨pb', hPb'⟩, hBm, hEnt, hSatTgt⟩
            · simp [bne, hLen]
            · intro pFuel; simp [evalPhysBlk, hpMap, hPIns, hPT, hPFl]
      | false =>
        simp only [Bool.false_eq_true, ↓reduceIte] at hVNeUb ⊢
        cases hFT : mapFind? (vregBlockMap vFn) vF with
        | none => simp [hFT] at hVNeUb
        | some vTgt =>
          cases hAM : fArgs.mapM vSt1.env with
          | none => simp [hFT, hAM] at hVNeUb
          | some argVals =>
            have hvTgtMem := vregBlockMap_mem vFn vF vTgt hFT
            have hTgtBid : vTgt.bid = vF := hvTgtMem.2
            subst hTgtBid
            obtain ⟨_, ⟨pb', hPb'⟩⟩ := (hProps.closedEdges pBlk hpBlkIn).2 op pT pF hPT
            have hpTgtWf : ∀ e, mapFind? wit.entryEqs pF = some e → EqSet.wf e := fun e he => by
              have hpm := physBlockMap_mem pFn pF pb' hPb'
              rw [← hpm.2] at he; exact hProps.witEqWf pb' hpm.1 e he
            obtain ⟨astTgt, hBm, hEnt, hLen, hSatTgt⟩ := checkCfgEdge_sim abi vFn pFn wit (computeDerivedSet vFn)
              sched vBlk vTgt hvBlkIn hvTgtMem.1 (by simp [hVT, vregBlockSuccs]) fArgs argVals pF astMid vSt1 pSt1
              hProps.domTreeOk (hProps.blkParamsNd vTgt hvTgtMem.1) hpTgtWf hConstHere hEdgeF hFT hAM hSat1
            right
            refine ⟨vTgt.bid, pF, astTgt, { vSt1 with env := bindEdgeParams vTgt.params argVals vSt1.env }, ?_, ?_, ⟨pb', hPb'⟩, hBm, hEnt, hSatTgt⟩
            · simp [bne, hLen]
            · intro pFuel; simp [evalPhysBlk, hpMap, hPIns, hPT, hPFl]
    · -- ret / pRet
      rename_i vals
      simp only [Bool.and_eq_true, Bool.not_eq_true', beq_iff_eq] at hTerm
      obtain ⟨⟨⟨⟨⟨⟨⟨hUnfr, hEx0⟩, _⟩, _⟩, hRetValsOk⟩, ⟨hRetLen, hRetRepsOk⟩⟩, hMvProto⟩, hOkNhr⟩ := hTerm
      have hHeapMatch : heapRegsMatch abi pSt1 = true := by
        have hNotB12 : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q12 > 0 && astMid.nhrInitDone && !astMid.nhrRestored) = false := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_true] at hOkNhr
          rcases hOkNhr with hOff | ⟨_, hRest⟩
          · simp [hOff]
          · simp [hRest]
        have hNotB13 : (pFn.nhr.enabled && abi.arch == .x86_64 && pFn.nhr.q13 > 0 && astMid.nhrInitDone && !astMid.nhrRestored) = false := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_true] at hOkNhr
          rcases hOkNhr with hOff | ⟨_, hRest⟩
          · simp [hOff]
          · simp [hRest]
        simp [heapRegsMatch, hSat1.hpRegInv hNotB12, hSat1.hlRegInv hNotB13]
      have hMvOkP : checkPhysMvProto abi pFn vFn.retReps.length pSt1 = true := by
        unfold checkPhysMvProto
        rw [← hProps.abiVarEq]
        cases hVar : vFn.abiVariant with
        | noTc => rw [hVar] at hMvProto; cases hMvProto
        | rawMv =>
          rw [hVar] at hMvProto
          simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hMvProto
          have hPraw : pFn.abiVariant = .rawMv := hProps.abiVarEq.symm.trans hVar
          obtain ⟨hCNone, hMNone⟩ := hSat1.rawMvClean hPraw
          simp [← hRetLen, hMvProto.1.1, hCNone, hMNone]
        | normalTc =>
          rw [hVar] at hMvProto
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hMvProto
          obtain ⟨hCap, hCase⟩ := hMvProto
          rw [hRetLen] at hCap hCase
          simp only [Bool.and_eq_true, decide_eq_true_eq, hCap, true_and]
          split at hCase
          · rename_i hLe1
            simp only [hLe1, ↓reduceIte, beq_iff_eq] at hCase ⊢
            exact hSat1.mvMarkerInv .zero hCase
          · rename_i hGt1
            simp only [hGt1, ↓reduceIte, Bool.and_eq_true, beq_iff_eq] at hCase ⊢
            exact ⟨hSat1.mvCountInv vFn.retReps.length hCase.1,
                   hSat1.mvMarkerInv (expectedMvMarker abi pFn.isFramed) hCase.2⟩
      rw [hVUnf, hVIns, hVT] at hVNeUb ⊢
      cases hVM : vals.mapM vSt1.env with
      | none => simp [hVM] at hVNeUb
      | some vs =>
        simp only [hVM]
        left
        intro pFuel
        have hPOut : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt =
            .ret ((List.range vFn.retReps.length).map (fun j => pSt1.loc (retLocOf abi j))) pSt1.heap pSt1.gcIdx pSt1.io := by
          simp [evalPhysBlk, hpMap, hPIns, hPT, hSat1.framedEq, hUnfr, hSat1.extraArgcEq, hEx0, hHeapMatch, hMvOkP]
        rw [hPOut]
        refine ⟨(fun h => by cases h), hSat1.gcIdxEq.symm, hSat1.heapRel, hSat1.ioEq, by rw [list_mapM_length vSt1.env vals vs hVM]; exact hRetLen, by simp, ?_⟩
        intro j k vR pR hk hvR hpR
        have hjLt : j < vFn.retReps.length := by
          cases h : decide (j < vFn.retReps.length)
          · rw [List.getElem?_eq_none (by simp at h; omega)] at hk; cases hk
          · simpa using h
        cases hvVar : vals[j]? with
        | none => rw [List.getElem?_eq_none_iff] at hvVar; omega
        | some vVar =>
          have hEnvV := list_mapM_getElem? vSt1.env vals vs hVM j vVar vR hvVar hvR
          have hHasV : eqHas (killScratch abi astMid.eqs) vVar (retLocOf abi j) = true := by
            simpa using checkRetValsAux_get abi (killScratch abi astMid.eqs) 0 vals hRetValsOk j vVar hvVar
          obtain ⟨hInMid, _⟩ := eqHas_eqKillLocs_imp astMid.eqs hSat1.eqWf _ vVar (retLocOf abi j) hHasV
          obtain ⟨vR', hEnvV', hRelV⟩ := hSat1.eqSound vVar (retLocOf abi j) hInMid
          rw [hEnvV] at hEnvV'; cases hEnvV'
          have hRepEq : effRepOf abi vFn (computeDerivedSet vFn) vVar = k :=
            beq_iff_eq.mp (zip_all_getElem? (fun a b => effRepOf abi vFn (computeDerivedSet vFn) a == b)
              vals vFn.retReps hRetRepsOk j vVar k hvVar hk)
          rw [hRepEq] at hRelV
          have hpEq : pR = pSt1.loc (retLocOf abi j) := by
            simp [hjLt] at hpR; exact hpR.symm
          rw [hpEq]; exact hRelV
    · -- tailcall / pTailcall
      rename_i callee args callee' argCount
      split at hTerm; · cases hTerm
      rename_i hMatchNeg
      have hCEq : callee = callee' := by
        cases h : (callee == callee') with
        | false =>
          exfalso; apply hMatchNeg
          have hb : (callee != callee') = true := by unfold bne; rw [h]; rfl
          rw [hb]; rfl
        | true => exact beq_iff_eq.mp h
      have hAEq : argCount = args.length := by
        cases h : (argCount == args.length) with
        | false =>
          exfalso; apply hMatchNeg
          have hb : (argCount != args.length) = true := by unfold bne; rw [h]; rfl
          rw [hb]; simp only [Bool.or_true, Bool.true_or]
        | true => exact beq_iff_eq.mp h
      have hNhrOff : pFn.nhr.enabled = false := by
        cases h : pFn.nhr.enabled with
        | true => exfalso; apply hMatchNeg; simp [h]
        | false => rfl
      subst hCEq; subst hAEq
      cases hSig : lookupCalleeSig vMod callee with
      | none => rw [hSig] at hTerm; cases hTerm
      | some sig =>
        rw [hSig] at hTerm
        simp only [Bool.and_eq_true, Bool.not_eq_true', beq_iff_eq] at hTerm
        obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hUnfr, _⟩, _⟩, hParamLen⟩, _⟩, _⟩, _⟩, _⟩, hCallArgsOk⟩, hArgRepsOk⟩, _⟩ := hTerm
        have hHeapMatch : heapRegsMatch abi pSt1 = true := by
          simp [heapRegsMatch, hSat1.hpRegInv (by simp [hNhrOff]), hSat1.hlRegInv (by simp [hNhrOff])]
        rw [hVUnf, hVIns, hVT] at hVNeUb ⊢
        cases hAM : args.mapM vSt1.env with
        | none => simp [hAM] at hVNeUb
        | some vs =>
          simp only [hAM]
          left
          intro pFuel
          have hPOut : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt =
              .tailcall callee ((List.range args.length).map (fun i => pSt1.loc (argLocOf abi i))) pSt1.heap pSt1.gcIdx pSt1.io := by
            simp [evalPhysBlk, hpMap, hPIns, hPT, hSat1.framedEq, hUnfr, hHeapMatch]
          rw [hPOut]
          have hLenVs := list_mapM_length vSt1.env args vs hAM
          refine ⟨(fun h => by cases h), rfl, hSat1.gcIdxEq.symm, hSat1.heapRel, hSat1.ioEq, sig, hSig, by rw [hLenVs, hParamLen], by simp [hParamLen], ?_⟩
          intro i k vA pA hk hvA hpA
          have hiLt : i < args.length := by
            cases h : decide (i < args.length)
            · rw [List.getElem?_eq_none (by simp at h; omega)] at hvA; cases hvA
            · simpa using h
          cases ha : args[i]? with
          | none => rw [List.getElem?_eq_none_iff] at ha; omega
          | some aVar =>
            have hEnvA := list_mapM_getElem? vSt1.env args vs hAM i aVar vA ha hvA
            have hHasA : eqHas (killScratch abi astMid.eqs) aVar (argLocOf abi i) = true := by
              simpa using checkCallArgsAux_get abi (killScratch abi astMid.eqs) 0 args hCallArgsOk i aVar ha
            obtain ⟨hInMid, _⟩ := eqHas_eqKillLocs_imp astMid.eqs hSat1.eqWf _ aVar (argLocOf abi i) hHasA
            obtain ⟨vA', hEnvA', hRelA⟩ := hSat1.eqSound aVar (argLocOf abi i) hInMid
            rw [hEnvA] at hEnvA'; cases hEnvA'
            have hRepEq : effRepOf abi vFn (computeDerivedSet vFn) aVar = k :=
              beq_iff_eq.mp (zip_all_getElem? (fun a b => effRepOf abi vFn (computeDerivedSet vFn) a == b)
                args sig.paramReps hArgRepsOk i aVar k ha hk)
            rw [hRepEq] at hRelA
            have hpEq : pA = pSt1.loc (argLocOf abi i) := by
              simp [hiLt] at hpA; exact hpA.symm
            rw [hpEq]; exact hRelA
    · -- trap / pTrap
      rename_i tk optPay tk' optPLoc
      split at hTerm; · cases hTerm
      split at hTerm; · cases hTerm
      rename_i _ hTkNe
      have hTkEq : tk = tk' := by
        cases h : (tk == tk') with | false => simp [bne, h] at hTkNe | true => exact beq_iff_eq.mp h
      subst hTkEq
      rw [hVUnf, hVIns, hVT] at hVNeUb ⊢
      cases optPay <;> cases optPLoc <;> simp only at hTerm
      all_goals try cases hTerm
      · left; intro pFuel
        have hPOut : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt =
            .trap tk none pSt1.heap pSt1.gcIdx pSt1.io := by simp [evalPhysBlk, hpMap, hPIns, hPT]
        rw [hPOut]
        exact ⟨(fun h => by cases h), rfl, hSat1.gcIdxEq.symm, hSat1.heapRel, hSat1.ioEq, trivial⟩
      · rename_i v l
        simp only [Bool.and_eq_true, beq_iff_eq] at hTerm
        obtain ⟨⟨⟨_, hFrOk⟩, hRepEq⟩, hHasV⟩ := hTerm
        obtain ⟨hInMid, _⟩ := eqHas_eqKillLocs_imp astMid.eqs hSat1.eqWf _ v l hHasV
        obtain ⟨valV, hEnvV, hRelV⟩ := hSat1.eqSound v l hInMid
        rw [hRepEq] at hRelV
        simp only [hEnvV]
        left; intro pFuel
        have hPOut : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pFuel + 1) pBlk.bid pSt =
            .trap tk (some (pSt1.loc l)) pSt1.heap pSt1.gcIdx pSt1.io := by
          simp [evalPhysBlk, hpMap, hPIns, hPT, hSat1.framedEq, physReadLoc_of_ok _ _ _ hFrOk]
        rw [hPOut]
        exact ⟨(fun h => by cases h), rfl, hSat1.gcIdxEq.symm, hSat1.heapRel, hSat1.ioEq, hRelV⟩

/-- Helper: resolve a bounded chain of at most `stutBound` stuttering physical blocks to a
    non-stuttering physical block at the same `vBid`, preserving `EqSat` and consuming `k ≤ stutBound` physical steps. -/
private theorem resolveStutterChain
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (oracle : CallOracle) (sched : GcSched)
    (hAbi : isValidTargetAbi abi = true)
    (hProps : CheckedFnProps abi vMod vFn pFn wit) :
    ∀ (stutBound : Nat) (vBid pBid : BlockId) (ast0 : AllocAbsState) (vSt : VRegState) (pSt : PhysState),
      (∃ pb, mapFind? (physBlockMap pFn) pBid = some pb) →
      mapFind? wit.blkMap pBid = some vBid →
      entryAbsState pFn wit pBid = some ast0 →
      (setContains wit.stutterBlks pBid = true →
        ∃ r, mapFind? wit.physRank pBid = some r ∧ r ≤ stutBound) →
      EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast0 vBid vSt pSt →
      ∃ k pBid' pBlk' ast' pSt' vBlk astMid,
        k ≤ stutBound ∧
        mapFind? (physBlockMap pFn) pBid' = some pBlk' ∧
        mapFind? (vregBlockMap vFn) vBid = some vBlk ∧
        checkAlignInsts abi vMod vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn)
          vBid vBlk.insts pBlk'.insts ast' = some astMid ∧
        checkAlignTerm abi vMod vFn pFn (vregBlockMap vFn) wit (computeDerivedSet vFn)
          astMid vBlk.term pBlk'.term = true ∧
        EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast' vBid vSt pSt' ∧
        (∀ remFuel,
          evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (k + remFuel) pBid pSt =
          evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched remFuel pBid' pSt') := by
  intro stutBound
  induction stutBound with
  | zero =>
    intro vBid pBid ast0 vSt pSt hPEx hBm hEnt hRk hSat
    obtain ⟨pBlk, hpMap⟩ := hPEx
    have hpMem := physBlockMap_mem pFn pBid pBlk hpMap
    obtain ⟨vBid', ast0', hBm', hEnt', hBlkOk⟩ := hProps.blksOk pBlk hpMem.1
    rw [hpMem.2] at hBm' hEnt'
    rw [hBm] at hBm'; cases hBm'
    rw [hEnt] at hEnt'; cases hEnt'
    by_cases hSt : setContains wit.stutterBlks pBlk.bid = true
    · simp only [hSt, ↓reduceIte] at hBlkOk
      have hTgtWf : ∀ pTgt e, pBlk.term = .pJmp pTgt → mapFind? wit.entryEqs pTgt = some e → EqSet.wf e := by
        intro pTgt e ht he
        obtain ⟨pb', hpb'⟩ := (hProps.closedEdges pBlk hpMem.1).1 pTgt ht
        have hm := physBlockMap_mem pFn pTgt pb' hpb'
        rw [← hm.2] at he; exact hProps.witEqWf pb' hm.1 e he
      obtain ⟨_, _, _, rCur, rNext, _, _, _, hRc, _, hLt, _, _⟩ :=
        checkStutterBlock_sim abi vFn pFn wit (computeDerivedSet vFn) oracle sched vBid pBlk ast0 vSt pSt hAbi hTgtWf hBlkOk hSat
      rw [hpMem.2] at hSt hRc
      obtain ⟨r, hr, hr0⟩ := hRk hSt
      rw [hr] at hRc; cases hRc; omega
    · simp only [hSt, Bool.false_eq_true, ↓reduceIte] at hBlkOk
      obtain ⟨vBlk, astMid, hvMap, hAlign, hTerm⟩ := hBlkOk
      exact ⟨0, pBid, pBlk, ast0, pSt, vBlk, astMid, Nat.le_refl _, hpMap, hvMap, hAlign, hTerm, hSat, fun _ => by simp⟩
  | succ sb ih =>
    intro vBid pBid ast0 vSt pSt hPEx hBm hEnt hRk hSat
    obtain ⟨pBlk, hpMap⟩ := hPEx
    have hpMem := physBlockMap_mem pFn pBid pBlk hpMap
    obtain ⟨vBid', ast0', hBm', hEnt', hBlkOk⟩ := hProps.blksOk pBlk hpMem.1
    rw [hpMem.2] at hBm' hEnt'
    rw [hBm] at hBm'; cases hBm'
    rw [hEnt] at hEnt'; cases hEnt'
    by_cases hSt : setContains wit.stutterBlks pBlk.bid = true
    · simp only [hSt, ↓reduceIte] at hBlkOk
      have hTgtWf : ∀ pTgt e, pBlk.term = .pJmp pTgt → mapFind? wit.entryEqs pTgt = some e → EqSet.wf e := by
        intro pTgt e ht he
        obtain ⟨pb', hpb'⟩ := (hProps.closedEdges pBlk hpMem.1).1 pTgt ht
        have hm := physBlockMap_mem pFn pTgt pb' hpb'
        rw [← hm.2] at he; exact hProps.witEqWf pb' hm.1 e he
      obtain ⟨pTgt, pSt1, astTgt, rCur, rNext, hTermJmp, hEvalP, hBmT, hRc, hRn, hLt, hEntT, hSatT⟩ :=
        checkStutterBlock_sim abi vFn pFn wit (computeDerivedSet vFn) oracle sched vBid pBlk ast0 vSt pSt hAbi hTgtWf hBlkOk hSat
      rw [hpMem.2] at hSt hRc
      obtain ⟨r, hr, hrLe⟩ := hRk hSt
      rw [hr] at hRc; cases hRc
      have hPExT : ∃ pb', mapFind? (physBlockMap pFn) pTgt = some pb' := (hProps.closedEdges pBlk hpMem.1).1 pTgt hTermJmp
      obtain ⟨k, pBid', pBlk', ast', pSt', vBlk, astMid, hkLe, hpMap', hvMap', hAlign', hTerm', hSat', hEvalRest⟩ :=
        ih vBid pTgt astTgt vSt pSt1 hPExT hBmT hEntT (fun _ => ⟨rNext, hRn, by omega⟩) hSatT
      refine ⟨k + 1, pBid', pBlk', ast', pSt', vBlk, astMid, by omega, hpMap', hvMap', hAlign', hTerm', hSat', ?_⟩
      intro remFuel
      have hArith : k + 1 + remFuel = (k + remFuel) + 1 := by omega
      rw [hArith]
      simp only [evalPhysBlk, hpMap, hEvalP, hTermJmp]
      exact hEvalRest remFuel
    · simp only [hSt, Bool.false_eq_true, ↓reduceIte] at hBlkOk
      obtain ⟨vBlk, astMid, hvMap, hAlign, hTerm⟩ := hBlkOk
      exact ⟨0, pBid, pBlk, ast0, pSt, vBlk, astMid, Nat.zero_le _, hpMap, hvMap, hAlign, hTerm, hSat, fun _ => by simp⟩

private theorem stutterRank_le_max (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn)
    (pFn : PhysFn) (wit : FnAllocWitness) (hProps : CheckedFnProps abi vMod vFn pFn wit)
    (pBid : BlockId) (hPEx : ∃ pb, mapFind? (physBlockMap pFn) pBid = some pb)
    (hSt : setContains wit.stutterBlks pBid = true) :
    ∃ r, mapFind? wit.physRank pBid = some r ∧ r ≤ maxPhysRank wit := by
  obtain ⟨pBlk, hpMap⟩ := hPEx
  have hpMem := physBlockMap_mem pFn pBid pBlk hpMap
  obtain ⟨vBid, ast0, _, _, hBlkOk⟩ := hProps.blksOk pBlk hpMem.1
  rw [← hpMem.2] at hSt
  simp only [hSt, ↓reduceIte] at hBlkOk
  unfold checkStutterBlock at hBlkOk
  cases hEnd : pBlk.insts.foldl _ (some ast0) with
  | none => rw [hEnd] at hBlkOk; cases hBlkOk
  | some stEnd =>
    cases hT : pBlk.term with
    | pJmp pTgt =>
      rw [hEnd, hT] at hBlkOk
      dsimp only [] at hBlkOk
      cases h1 : mapFind? wit.blkMap pTgt <;> rw [h1] at hBlkOk <;> try cases hBlkOk
      cases h2 : mapFind? wit.physRank pBlk.bid with
      | none => rw [h2] at hBlkOk; cases hBlkOk
      | some r =>
        rw [hpMem.2] at h2
        exact ⟨r, h2, maxPhysRank_ge wit pBid r h2⟩
    | _ => rw [hEnd, hT] at hBlkOk; cases hBlkOk

/-- Forward simulation (termination + zero GC `.ub` + finite I/O trace-prefix preservation). -/
private theorem evalSim_forward
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (oracle : CallOracle) (sched : GcSched)
    (hAbi : isValidTargetAbi abi = true) (hOr : CallOracle.relocEquiv vMod oracle)
    (hProps : CheckedFnProps abi vMod vFn pFn wit) :
    ∀ (vFuel : Nat) (vBid pBid : BlockId) (ast0 : AllocAbsState) (vSt : VRegState) (pSt : PhysState),
      (∃ pb, mapFind? (physBlockMap pFn) pBid = some pb) →
      mapFind? wit.blkMap pBid = some vBid →
      entryAbsState pFn wit pBid = some ast0 →
      EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast0 vBid vSt pSt →
      evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel vBid vSt ≠ .ub →
        match evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel vBid vSt with
        | .outOfFuel ioV =>
          ∃ pFuel ≤ (maxPhysRank wit + 1) * vFuel,
            let oP := evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pFuel pBid pSt
            oP ≠ .ub ∧ ioV <+: outcomeIo oP
        | _ =>
          let oP := evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched
                      ((maxPhysRank wit + 1) * vFuel) pBid pSt
          oP ≠ .ub ∧ OutcomeRel vMod sched vFn.retReps
            (evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vFuel vBid vSt) oP := by
  intro vFuel
  induction vFuel with
  | zero =>
    intro vBid pBid ast0 vSt pSt _ _ _ hSat _
    simp only [Nat.mul_zero]
    exact ⟨0, Nat.le_refl 0, by simp [evalPhysBlk], by simp [evalPhysBlk, hSat.ioEq]; exact List.prefix_refl _⟩
  | succ vf ih =>
    intro vBid pBid ast0 vSt pSt hPEx hBm hEnt hSat hVNeUb
    obtain ⟨k, pBid', pBlk', ast', pSt', vBlk, astMid, hkLe, hpMap', hvMap', hAlign', hTerm', hSat', hEvalK⟩ :=
      resolveStutterChain abi vMod vFn pFn wit oracle sched hAbi hProps
        (maxPhysRank wit) vBid pBid ast0 vSt pSt hPEx hBm hEnt
        (stutterRank_le_max abi vMod vFn pFn wit hProps pBid hPEx) hSat
    have hvBidEq : vBlk.bid = vBid := (vregBlockMap_mem vFn vBid vBlk hvMap').2
    have hpBidEq : pBlk'.bid = pBid' := (physBlockMap_mem pFn pBid' pBlk' hpMap').2
    subst hvBidEq; subst hpBidEq
    obtain ⟨pSt1, _, hCase⟩ := nonStutterStep_sim abi vMod vFn pFn wit oracle sched hAbi hOr hProps
      vBlk pBlk' ast' astMid vSt pSt' hvMap' hpMap' hAlign' hTerm' hSat' vf hVNeUb
    rcases hCase with hTermDone | ⟨vTgt, pTgt, astTgt, vSt2, hVStepEq, hPStepEq, hPExT, hBmT, hEntT, hSatT⟩
    · -- Terminated immediately on `(vBlk, pBlk')`!
      have hRemPos : ∃ rem, (maxPhysRank wit + 1) * (vf + 1) = k + (rem + 1) := by
        have hGe : (maxPhysRank wit + 1) * (vf + 1) ≥ k + 1 := by
          have : (maxPhysRank wit + 1) * (vf + 1) = (maxPhysRank wit + 1) * vf + maxPhysRank wit + 1 := by
            rw [Nat.mul_succ]; omega
          omega
        exact ⟨(maxPhysRank wit + 1) * (vf + 1) - k - 1, by omega⟩
      obtain ⟨rem, hRemEq⟩ := hRemPos
      obtain ⟨hPNeUb, hRel⟩ := hTermDone rem
      have hOEq : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched
            ((maxPhysRank wit + 1) * (vf + 1)) pBid pSt =
          evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (rem + 1) pBlk'.bid pSt' := by
        rw [hRemEq]; exact hEvalK (rem + 1)
      cases hOV : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (vf + 1) vBlk.bid vSt with
      | outOfFuel ioV =>
        rw [hOV] at hRel; cases hRel
      | ub => exact absurd hOV hVNeUb
      | ret _ _ _ _ =>
        rw [hOEq]; rw [hOV] at hRel; exact ⟨hPNeUb, hRel⟩
      | tailcall _ _ _ _ _ =>
        rw [hOEq]; rw [hOV] at hRel; exact ⟨hPNeUb, hRel⟩
      | trap _ _ _ _ _ =>
        rw [hOEq]; rw [hOV] at hRel; exact ⟨hPNeUb, hRel⟩
    · -- Transitioned to `(vTgt, pTgt)` with remaining fuel `vf`:
      have hVNeUbT : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vf vTgt vSt2 ≠ .ub := by
        rwa [← hVStepEq]
      have hIH := ih vTgt pTgt astTgt vSt2 pSt1 hPExT hBmT hEntT hSatT hVNeUbT
      rw [hVStepEq]
      cases hOV : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle vf vTgt vSt2 with
      | outOfFuel ioV =>
        rw [hOV] at hIH
        obtain ⟨pfT, hpfLe, hPNeT, hPrefT⟩ := hIH
        refine ⟨k + (pfT + 1), ?_, ?_, ?_⟩
        · have : (maxPhysRank wit + 1) * (vf + 1) = (maxPhysRank wit + 1) * vf + maxPhysRank wit + 1 := by
            rw [Nat.mul_succ]; omega
          omega
        · rw [hEvalK (pfT + 1), hPStepEq pfT]; exact hPNeT
        · rw [hEvalK (pfT + 1), hPStepEq pfT]; exact hPrefT
      | ub => exact absurd hOV hVNeUbT
      | _ =>
        rw [hOV] at hIH
        obtain ⟨hPNeT, hRelT⟩ := hIH
        -- Physical termination is fuel-monotone: since `evalPhysBlk` terminated at `(maxPhysRank+1)*vf` from `(pTgt, pSt1)`,
        -- it produces the exact same terminal outcome for any `rem ≥ (maxPhysRank+1)*vf`!
        have hPhysMono : ∀ (f1 f2 : Nat) (bid : BlockId) (st : PhysState),
            f1 ≤ f2 →
            evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched f1 bid st ≠ .ub →
            (∀ io, evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched f1 bid st ≠ .outOfFuel io) →
            evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched f2 bid st =
            evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched f1 bid st := by
          intro f1
          induction f1 with
          | zero => intro f2 bid st _ _ hNotOof; exact absurd rfl (hNotOof st.io)
          | succ m ihm =>
            intro f2 bid st hle hNeUb hNotOof
            cases f2 with
            | zero => omega
            | succ m2 =>
              simp only [evalPhysBlk] at hNeUb hNotOof ⊢
              cases hb : mapFind? (physBlockMap pFn) bid with
              | none => simp [hb] at hNeUb
              | some blk =>
                simp only [hb] at hNeUb hNotOof ⊢
                cases hi : evalPhysInsts abi pFn oracle sched blk.insts st with
                | none => simp [hi] at hNeUb
                | some st1 =>
                  simp only [hi] at hNeUb hNotOof ⊢
                  cases ht : blk.term with
                  | pJmp t => simp only [ht] at hNeUb hNotOof ⊢; exact ihm m2 t st1 (by omega) hNeUb hNotOof
                  | pBr op t f =>
                    simp only [ht] at hNeUb hNotOof ⊢
                    cases hf : st1.flags with
                    | none => simp [hf] at hNeUb
                    | some b =>
                      cases b <;> simp only [hf] at hNeUb hNotOof ⊢
                      · exact ihm m2 f st1 (by omega) hNeUb hNotOof
                      · exact ihm m2 t st1 (by omega) hNeUb hNotOof
                  | pRet => rfl
                  | pTailcall _ _ => rfl
                  | pTrap _ _ => rfl
        have hNotOofP : ∀ io, evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched
            ((maxPhysRank wit + 1) * vf) pTgt pSt1 ≠ .outOfFuel io := by
          intro io hEq
          rw [hEq] at hRelT; cases hRelT
        have hFuelEq : (maxPhysRank wit + 1) * (vf + 1) =
            k + (((maxPhysRank wit + 1) * (vf + 1) - k - 1) + 1) := by
          have : (maxPhysRank wit + 1) * (vf + 1) = (maxPhysRank wit + 1) * vf + maxPhysRank wit + 1 := by
            rw [Nat.mul_succ]; omega
          omega
        have hRemGe : (maxPhysRank wit + 1) * vf ≤ (maxPhysRank wit + 1) * (vf + 1) - k - 1 := by
          have : (maxPhysRank wit + 1) * (vf + 1) = (maxPhysRank wit + 1) * vf + maxPhysRank wit + 1 := by
            rw [Nat.mul_succ]; omega
          omega
        have hEqFinal : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched
              ((maxPhysRank wit + 1) * (vf + 1)) pBid pSt =
            evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched
              ((maxPhysRank wit + 1) * vf) pTgt pSt1 := by
          rw [hFuelEq, hEvalK _, hPStepEq _]
          exact hPhysMono _ _ pTgt pSt1 hRemGe hPNeT hNotOofP
        rw [hEqFinal]
        exact ⟨hPNeT, hRelT⟩

/-- Backward simulation: for ANY `pFuel`, if `evalVRegBlk` does not hit `.ub` within `pFuel` steps,
    then `evalPhysBlk` NEVER hits `.ub`, matches any terminal outcome via `OutcomeRel`, and on
    `.outOfFuel ioP` satisfies `ioP <+: outcomeIo oV`! -/
private theorem evalSim_backward
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (oracle : CallOracle) (sched : GcSched)
    (hAbi : isValidTargetAbi abi = true) (hOr : CallOracle.relocEquiv vMod oracle)
    (hProps : CheckedFnProps abi vMod vFn pFn wit) :
    ∀ (pFuel : Nat) (vBid pBid : BlockId) (ast0 : AllocAbsState) (vSt : VRegState) (pSt : PhysState),
      (∃ pb, mapFind? (physBlockMap pFn) pBid = some pb) →
      mapFind? wit.blkMap pBid = some vBid →
      entryAbsState pFn wit pBid = some ast0 →
      EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast0 vBid vSt pSt →
      evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pFuel vBid vSt ≠ .ub →
        evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pFuel pBid pSt ≠ .ub ∧
        (match evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pFuel pBid pSt with
         | .outOfFuel ioP => ioP <+: outcomeIo (evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pFuel vBid vSt)
         | _              => OutcomeRel vMod sched vFn.retReps
                               (evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pFuel vBid vSt)
                               (evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pFuel pBid pSt)) := by
  intro pFuel
  induction pFuel with
  | zero =>
    intro vBid pBid ast0 vSt pSt _ _ _ hSat _
    simp only [evalPhysBlk]
    exact ⟨(fun h => by cases h), by rw [hSat.ioEq]; exact List.prefix_refl _⟩
  | succ pf ih =>
    intro vBid pBid ast0 vSt pSt hPEx hBm hEnt hSat hVNeUb
    obtain ⟨pBlk, hpMap⟩ := hPEx
    have hpMem := physBlockMap_mem pFn pBid pBlk hpMap
    obtain ⟨vBid', ast0', hBm', hEnt', hBlkOk⟩ := hProps.blksOk pBlk hpMem.1
    rw [hpMem.2] at hBm' hEnt'
    rw [hBm] at hBm'; cases hBm'
    rw [hEnt] at hEnt'; cases hEnt'
    by_cases hSt : setContains wit.stutterBlks pBlk.bid = true
    · -- Physical stuttering step (`pFuel`: `pf + 1 -> pf`, `vFuel`: `pf + 1` stays, compare against `pf` via VReg fuel monotonicity!)
      simp only [hSt, ↓reduceIte] at hBlkOk
      have hTgtWf : ∀ pTgt e, pBlk.term = .pJmp pTgt → mapFind? wit.entryEqs pTgt = some e → EqSet.wf e := by
        intro pTgt e ht he
        obtain ⟨pb', hpb'⟩ := (hProps.closedEdges pBlk hpMem.1).1 pTgt ht
        have hm := physBlockMap_mem pFn pTgt pb' hpb'
        rw [← hm.2] at he; exact hProps.witEqWf pb' hm.1 e he
      obtain ⟨pTgt, pSt1, astTgt, _, _, hTermJmp, hEvalP, hBmT, _, _, _, hEntT, hSatT⟩ :=
        checkStutterBlock_sim abi vFn pFn wit (computeDerivedSet vFn) oracle sched vBid pBlk ast0 vSt pSt hAbi hTgtWf hBlkOk hSat
      have hPEq : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pf + 1) pBid pSt =
          evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pf pTgt pSt1 := by
        simp only [evalPhysBlk, hpMap, hEvalP, hTermJmp]
      -- Note: `evalVRegBlk` at `pf` cannot hit `.ub` if `evalVRegBlk` at `pf + 1` does not hit `.ub`!
      have hVMono : ∀ (f : Nat) (bid : BlockId) (st : VRegState),
          evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (f + 1) bid st ≠ .ub →
          evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle f bid st ≠ .ub ∧
          (∀ io, evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle f bid st = .outOfFuel io →
            io <+: outcomeIo (evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (f + 1) bid st)) ∧
          ((∀ io, evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle f bid st ≠ .outOfFuel io) →
            evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (f + 1) bid st =
            evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle f bid st) := by
        intro f
        induction f with
        | zero =>
          intro bid st hNe
          refine ⟨by simp [evalVRegBlk], fun io hEq => ?_, fun hNo => absurd rfl (hNo st.io)⟩
          simp only [evalVRegBlk, EvalOutcome.outOfFuel.injEq] at hEq
          subst hEq
          exact evalVRegBlk_io_mono abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle 1 bid st hNe
        | succ m ihm =>
          intro bid st hNe
          have hUnf : ∀ k, evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (k + 1) bid st =
              match mapFind? (vregBlockMap vFn) bid with
              | none => .ub
              | some blk => match evalVRegInsts abi vFn (computeDerivedSet vFn) oracle blk.insts st with
                | none => .ub
                | some st1 => match blk.term with
                  | .jmp tgt args => match mapFind? (vregBlockMap vFn) tgt, args.mapM st1.env with
                    | some tb, some avs =>
                      if avs.length != tb.params.length then .ub
                      else evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle k tgt
                             { st1 with env := bindEdgeParams tb.params avs st1.env }
                    | _, _ => .ub
                  | .br op a b tBlk tArgs fBlk fArgs => match st1.env a, st1.env b with
                    | some va, some vb => match evalCmp op va vb with
                      | none => .ub
                      | some cond =>
                        let (tgt, args) := if cond then (tBlk, tArgs) else (fBlk, fArgs)
                        match mapFind? (vregBlockMap vFn) tgt, args.mapM st1.env with
                        | some tb, some avs =>
                          if avs.length != tb.params.length then .ub
                          else evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle k tgt
                                 { st1 with env := bindEdgeParams tb.params avs st1.env }
                        | _, _ => .ub
                    | _, _ => .ub
                  | .ret vals => match vals.mapM st1.env with | some vs => .ret vs st1.heap st1.gcIdx st1.io | none => .ub
                  | .tailcall callee args => match args.mapM st1.env with | some vs => .tailcall callee vs st1.heap st1.gcIdx st1.io | none => .ub
                  | .trap tk optPay => match optPay with
                    | none => .trap tk none st1.heap st1.gcIdx st1.io
                    | some v => match st1.env v with | some pv => .trap tk (some pv) st1.heap st1.gcIdx st1.io | none => .ub :=
            fun _ => rfl
          rw [hUnf (m + 1)] at hNe ⊢
          rw [hUnf m]
          cases hb : mapFind? (vregBlockMap vFn) bid with
          | none => simp [hb] at hNe
          | some blk =>
            simp only [hb] at hNe ⊢
            cases hi : evalVRegInsts abi vFn (computeDerivedSet vFn) oracle blk.insts st with
            | none => simp [hi] at hNe
            | some st1 =>
              simp only [hi] at hNe ⊢
              cases ht : blk.term with
              | jmp tgt args =>
                simp only [ht] at hNe ⊢
                cases hft : mapFind? (vregBlockMap vFn) tgt with
                | none => simp [hft] at hNe
                | some tb =>
                  simp only [hft] at hNe ⊢
                  cases ham : args.mapM st1.env with
                  | none => simp [ham] at hNe
                  | some avs =>
                    simp only [ham] at hNe ⊢
                    by_cases hlen : (avs.length != tb.params.length) = true
                    · simp [hlen] at hNe
                    · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                      exact ihm tgt _ hNe
              | br op a b tBlk tArgs fBlk fArgs =>
                simp only [ht] at hNe ⊢
                cases ha : st1.env a with
                | none => simp [ha] at hNe
                | some va =>
                  simp only [ha] at hNe ⊢
                  cases hb' : st1.env b with
                  | none => simp [hb'] at hNe
                  | some vb =>
                    simp only [hb'] at hNe ⊢
                    cases hc : evalCmp op va vb with
                    | none => simp [hc] at hNe
                    | some cond =>
                      simp only [hc] at hNe ⊢
                      cases cond <;> simp only [↓reduceIte, Bool.false_eq_true] at hNe ⊢
                      · cases hft : mapFind? (vregBlockMap vFn) fBlk with
                        | none => simp [hft] at hNe
                        | some tb =>
                          simp only [hft] at hNe ⊢
                          cases ham : fArgs.mapM st1.env with
                          | none => simp [ham] at hNe
                          | some avs =>
                            simp only [ham] at hNe ⊢
                            by_cases hlen : (avs.length != tb.params.length) = true
                            · simp [hlen] at hNe
                            · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                              exact ihm fBlk _ hNe
                      · cases hft : mapFind? (vregBlockMap vFn) tBlk with
                        | none => simp [hft] at hNe
                        | some tb =>
                          simp only [hft] at hNe ⊢
                          cases ham : tArgs.mapM st1.env with
                          | none => simp [ham] at hNe
                          | some avs =>
                            simp only [ham] at hNe ⊢
                            by_cases hlen : (avs.length != tb.params.length) = true
                            · simp [hlen] at hNe
                            · simp only [hlen, Bool.false_eq_true, ↓reduceIte] at hNe ⊢
                              exact ihm tBlk _ hNe
              | ret vals =>
                simp only [ht] at hNe ⊢
                cases hv : vals.mapM st1.env with
                | none => simp [hv] at hNe
                | some vs =>
                  exact ⟨(fun h => by cases h), (fun _ h => by cases h), (fun _ => trivial)⟩
              | tailcall callee args =>
                simp only [ht] at hNe ⊢
                cases hv : args.mapM st1.env with
                | none => simp [hv] at hNe
                | some vs =>
                  exact ⟨(fun h => by cases h), (fun _ h => by cases h), (fun _ => trivial)⟩
              | trap tk optPay =>
                simp only [ht] at hNe ⊢
                cases optPay with
                | none => exact ⟨(fun h => by cases h), (fun _ h => by cases h), (fun _ => trivial)⟩
                | some v =>
                  cases hv : st1.env v with
                  | none => simp [hv] at hNe
                  | some pv =>
                    simp only [hv]
                    exact ⟨(fun h => by cases h), (fun _ h => by cases h), (fun _ => trivial)⟩
      obtain ⟨hVNePf, hVOofPref, hVTermEq⟩ := hVMono pf vBid vSt hVNeUb
      have hPExT : ∃ pb', mapFind? (physBlockMap pFn) pTgt = some pb' := (hProps.closedEdges pBlk hpMem.1).1 pTgt hTermJmp
      obtain ⟨hPNeT, hRestT⟩ := ih vBid pTgt astTgt vSt pSt1 hPExT hBmT hEntT hSatT hVNePf
      rw [hPEq]
      refine ⟨hPNeT, ?_⟩
      cases hOP : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched pf pTgt pSt1 with
      | outOfFuel ioP =>
        rw [hOP] at hRestT
        cases hOV : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pf vBid vSt with
        | outOfFuel ioV =>
          rw [hOV] at hRestT
          exact List.IsPrefix.trans hRestT (hVOofPref ioV hOV)
        | _ =>
          rw [hVTermEq (fun io h => by rw [hOV] at h; cases h)]
          exact hRestT
      | ub => exact absurd hOP hPNeT
      | _ =>
        rw [hOP] at hRestT
        have hVNotOof : ∀ io, evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pf vBid vSt ≠ .outOfFuel io := by
          intro io hEq; rw [hEq] at hRestT; cases hRestT
        rw [hVTermEq hVNotOof]
        exact hRestT
    · -- Non-stuttering lockstep step (`pf + 1 -> pf` on both sides!):
      simp only [hSt, Bool.false_eq_true, ↓reduceIte] at hBlkOk
      obtain ⟨vBlk, astMid, hvMap, hAlign, hTerm⟩ := hBlkOk
      have hvBidEq : vBlk.bid = vBid := (vregBlockMap_mem vFn vBid vBlk hvMap).2
      have hpBidEq : pBlk.bid = pBid := hpMem.2
      subst hvBidEq; subst hpBidEq
      obtain ⟨pSt1, _, hCase⟩ := nonStutterStep_sim abi vMod vFn pFn wit oracle sched hAbi hOr hProps
        vBlk pBlk ast0 astMid vSt pSt hvMap hpMap hAlign hTerm hSat pf hVNeUb
      rcases hCase with hTermDone | ⟨vTgt, pTgt, astTgt, vSt2, hVStepEq, hPStepEq, hPExT, hBmT, hEntT, hSatT⟩
      · obtain ⟨hPNe, hRel⟩ := hTermDone pf
        refine ⟨hPNe, ?_⟩
        cases hOP : evalPhysBlk abi pFn vFn.retReps.length (physBlockMap pFn) oracle sched (pf + 1) pBlk.bid pSt with
        | outOfFuel ioP =>
          rw [hOP] at hRel
          cases hOV : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle (pf + 1) vBlk.bid vSt <;>
            rw [hOV] at hRel <;> cases hRel
        | ub => exact absurd hOP hPNe
        | ret _ _ _ _ => rw [hOP] at hRel; exact hRel
        | tailcall _ _ _ _ _ => rw [hOP] at hRel; exact hRel
        | trap _ _ _ _ _ => rw [hOP] at hRel; exact hRel
      · rw [hVStepEq, hPStepEq pf]
        have hVNeUbT : evalVRegBlk abi vFn (computeDerivedSet vFn) (vregBlockMap vFn) oracle pf vTgt vSt2 ≠ .ub := by
          rwa [← hVStepEq]
        exact ih vTgt pTgt astTgt vSt2 pSt1 hPExT hBmT hEntT hSatT hVNeUbT

/-- Disjointness of `argLocOf` and `ghostRegs` / `tcMvLocs` on both x86-64 and AArch64. -/
private theorem argLocOf_inj (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (i1 i2 : Nat) (hEq : argLocOf abi i1 = argLocOf abi i2) : i1 = i2 := by
  unfold isValidTargetAbi at hAbi
  simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
  rcases hAbi with rfl | rfl
  · unfold argLocOf at hEq
    by_cases h1 : i1 < 6 <;> by_cases h2 : i2 < 6
    · rcases (show i1 = 0 ∨ i1 = 1 ∨ i1 = 2 ∨ i1 = 3 ∨ i1 = 4 ∨ i1 = 5 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl <;>
      rcases (show i2 = 0 ∨ i2 = 1 ∨ i2 = 2 ∨ i2 = 3 ∨ i2 = 4 ∨ i2 = 5 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl <;>
      simp [x64AbiGc] at hEq <;> rfl
    · have g2 : x64AbiGc.argRegs[i2]? = none := List.getElem?_eq_none (by simp [x64AbiGc]; omega)
      rw [g2] at hEq
      rcases (show i1 = 0 ∨ i1 = 1 ∨ i1 = 2 ∨ i1 = 3 ∨ i1 = 4 ∨ i1 = 5 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl <;> simp [x64AbiGc] at hEq
    · have g1 : x64AbiGc.argRegs[i1]? = none := List.getElem?_eq_none (by simp [x64AbiGc]; omega)
      rw [g1] at hEq
      rcases (show i2 = 0 ∨ i2 = 1 ∨ i2 = 2 ∨ i2 = 3 ∨ i2 = 4 ∨ i2 = 5 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl <;> simp [x64AbiGc] at hEq
    · have g1 : x64AbiGc.argRegs[i1]? = none := List.getElem?_eq_none (by simp [x64AbiGc]; omega)
      have g2 : x64AbiGc.argRegs[i2]? = none := List.getElem?_eq_none (by simp [x64AbiGc]; omega)
      rw [g1, g2] at hEq; simp [x64AbiGc] at hEq; omega
  · unfold argLocOf at hEq
    by_cases h1 : i1 < 8 <;> by_cases h2 : i2 < 8
    · rcases (show i1 = 0 ∨ i1 = 1 ∨ i1 = 2 ∨ i1 = 3 ∨ i1 = 4 ∨ i1 = 5 ∨ i1 = 6 ∨ i1 = 7 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
      rcases (show i2 = 0 ∨ i2 = 1 ∨ i2 = 2 ∨ i2 = 3 ∨ i2 = 4 ∨ i2 = 5 ∨ i2 = 6 ∨ i2 = 7 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
      simp [a64AbiGc] at hEq <;> rfl
    · have g2 : a64AbiGc.argRegs[i2]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
      rw [g2] at hEq
      rcases (show i1 = 0 ∨ i1 = 1 ∨ i1 = 2 ∨ i1 = 3 ∨ i1 = 4 ∨ i1 = 5 ∨ i1 = 6 ∨ i1 = 7 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp [a64AbiGc] at hEq
    · have g1 : a64AbiGc.argRegs[i1]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
      rw [g1] at hEq
      rcases (show i2 = 0 ∨ i2 = 1 ∨ i2 = 2 ∨ i2 = 3 ∨ i2 = 4 ∨ i2 = 5 ∨ i2 = 6 ∨ i2 = 7 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp [a64AbiGc] at hEq
    · have g1 : a64AbiGc.argRegs[i1]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
      have g2 : a64AbiGc.argRegs[i2]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
      rw [g1, g2] at hEq; simp [a64AbiGc] at hEq; omega

private theorem argLocOf_ne_ghost (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (i : Nat) (r : RegId) (hr : r ∈ ghostRegs abi) :
    argLocOf abi i ≠ .reg r := by
  unfold isValidTargetAbi at hAbi
  simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
  rcases hAbi with rfl | rfl
  · unfold argLocOf
    by_cases h1 : i < 6
    · rcases (show i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl <;>
      · simp [ghostRegs, x64AbiGc] at hr ⊢
        rcases hr with rfl | rfl | rfl | rfl <;> decide
    · have g : x64AbiGc.argRegs[i]? = none := List.getElem?_eq_none (by simp [x64AbiGc]; omega)
      rw [g]; intro h; cases h
  · unfold argLocOf
    by_cases h1 : i < 8
    · rcases (show i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 by omega) with
        rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
      · simp [ghostRegs, a64AbiGc] at hr ⊢
        rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    · have g : a64AbiGc.argRegs[i]? = none := List.getElem?_eq_none (by simp [a64AbiGc]; omega)
      rw [g]; intro h; cases h

private theorem argLocOf_ne_tcMv (abi : TargetAbiGc) (_hAbi : isValidTargetAbi abi = true)
    (i : Nat) (l : PhysLoc) (hl : l ∈ tcMvLocs) :
    argLocOf abi i ≠ l := by
  unfold argLocOf
  cases h : abi.argRegs[i]? with
  | some r => intro heq; subst heq; simp [tcMvLocs] at hl
  | none =>
    simp only [tcMvLocs, List.mem_cons, List.not_mem_nil, or_false] at hl
    rcases hl with rfl | rfl | rfl | rfl <;> (intro heq; injection heq with hEq; omega)

private theorem foldl_loc_bind_args (abi : TargetAbiGc) (hAbi : isValidTargetAbi abi = true)
    (args : List RtVal) (startIdx : Nat) (loc0 : PhysLoc → RtVal) :
    let res := (args.foldl (fun (acc : (PhysLoc → RtVal) × Nat) a =>
      (locWrite acc.1 (argLocOf abi acc.2) a, acc.2 + 1)) (loc0, startIdx)).1
    (∀ (j : Nat) (a : RtVal), args[j]? = some a → res (argLocOf abi (startIdx + j)) = a) ∧
    (∀ l, (∀ j, j < args.length → l ≠ argLocOf abi (startIdx + j)) → res l = loc0 l) := by
  induction args generalizing startIdx loc0 with
  | nil => exact ⟨fun _ _ h => by simp at h, fun _ _ => rfl⟩
  | cons a0 rest ih =>
    simp only [List.foldl_cons]
    obtain ⟨hBind, hKeep⟩ := ih (startIdx + 1) (locWrite loc0 (argLocOf abi startIdx) a0)
    refine ⟨fun j a hj => ?_, fun l hNe => ?_⟩
    · cases j with
      | zero =>
        simp at hj; subst hj
        have hNotIn : ∀ j', j' < rest.length → argLocOf abi (startIdx + 0) ≠ argLocOf abi (startIdx + 1 + j') := by
          intro j' _ hEq
          have := argLocOf_inj abi hAbi (startIdx + 0) (startIdx + 1 + j') hEq
          omega
        rw [hKeep _ hNotIn]; simp [locWrite]
      | succ j' =>
        have harith : startIdx + (j' + 1) = startIdx + 1 + j' := by omega
        rw [harith]; exact hBind j' a hj
    · have hNotRest : ∀ j', j' < rest.length → l ≠ argLocOf abi (startIdx + 1 + j') := by
        intro j' hj'
        have := hNe (j' + 1) (by simp; omega)
        have harith : startIdx + (j' + 1) = startIdx + 1 + j' := by omega
        rwa [← harith]
      rw [hKeep l hNotRest]
      have hne0 := hNe 0 (by simp)
      simp only [Nat.add_zero] at hne0
      simp [locWrite, beq_false_of_ne hne0]

/-- Entry base-case lemma: `EqSat` holds at `(vFn.entryBlk, pFn.entryBlk)` for any valid entry inputs! -/
private theorem initEqSat_entry
    (abi : TargetAbiGc) (vMod : VRegMirMod) (vFn : VRegFn) (pFn : PhysFn) (wit : FnAllocWitness)
    (sched : GcSched) (args : List RtVal) (callerCs : RegId → RtVal) (h0 : HeapState)
    (hAbi : isValidTargetAbi abi = true)
    (hProps : CheckedFnProps abi vMod vFn pFn wit)
    (hInValid : EntryInputsValid abi vFn args callerCs) :
    ∃ ast0,
      mapFind? wit.blkMap pFn.entryBlk = some vFn.entryBlk ∧
      entryAbsState pFn wit pFn.entryBlk = some ast0 ∧
      EqSat abi vFn pFn wit (computeDerivedSet vFn) (collectConstDefs vFn) sched ast0 vFn.entryBlk
        (initVRegState abi vFn args callerCs h0)
        (initPhysState abi vFn args callerCs h0) := by
  obtain ⟨ast0, hBm0, hEnt0, hSub0, hSlots0, hFlag0, hGc0, hEx0, hFr0, hNhrI0, hNhrR0⟩ := hProps.entryOk
  have hDisj := heapRegs_abi_disjoint abi hAbi
  obtain ⟨pBlk0, hpMap0⟩ := hProps.entryPBlk
  have hpMem0 := physBlockMap_mem pFn pFn.entryBlk pBlk0 hpMap0
  have hWf0 : EqSet.wf ast0.eqs := by
    unfold entryAbsState at hEnt0
    cases he : mapFind? wit.entryEqs pFn.entryBlk <;> rw [he] at hEnt0 <;> try cases hEnt0
    cases hs : mapFind? wit.entrySlotState pFn.entryBlk <;> rw [hs] at hEnt0 <;> try cases hEnt0
    cases hf : mapFind? wit.entryFlagEq pFn.entryBlk <;> rw [hf] at hEnt0 <;> try cases hEnt0
    cases hg : mapFind? wit.entryGcCount pFn.entryBlk <;> rw [hg] at hEnt0 <;> try cases hEnt0
    cases hx : mapFind? wit.entryExtraArgc pFn.entryBlk <;> rw [hx] at hEnt0 <;> try cases hEnt0
    cases hfr : mapFind? wit.entryFramed pFn.entryBlk <;> rw [hfr] at hEnt0 <;> try cases hEnt0
    rw [← hpMem0.2] at he
    exact hProps.witEqWf pBlk0 hpMem0.1 _ he
  have hGhostNd : (ghostRegs abi).Nodup := by
    unfold isValidTargetAbi at hAbi
    simp only [Bool.or_eq_true, beq_iff_eq] at hAbi
    rcases hAbi with rfl | rfl <;> decide
  obtain ⟨hArgsLen, hArgMatches, hCsValid⟩ := hInValid
  -- Characterize membership in `buildEntryEqs abi vFn`:
  have hEntryEqsMem : ∀ v l, eqHas (buildEntryEqs abi vFn) v l = true →
      (∃ i p, vFn.params[i]? = some p ∧ v = p.1 ∧ l = argLocOf abi i) ∨
      (∃ r, r ∈ ghostRegs abi ∧ v = ghostVarId vFn r ∧ l = .reg r) := by
    intro v l hHas
    have hFoldG : ∀ (rs : List RegId) (e : EqSet),
        eqHas (rs.foldl (fun acc r => eqAdd acc (ghostVarId vFn r) (.reg r)) e) v l = true →
        (∃ r, r ∈ rs ∧ v = ghostVarId vFn r ∧ l = .reg r) ∨ eqHas e v l = true := by
      intro rs
      induction rs with
      | nil => intro _ h; exact Or.inr h
      | cons r0 rest ih =>
        intro e h; simp only [List.foldl_cons] at h
        rcases ih _ h with ⟨r, hr, hv, hl⟩ | hIn
        · exact Or.inl ⟨r, List.mem_cons_of_mem _ hr, hv, hl⟩
        · unfold eqHas eqAdd at hIn; rw [eqHasKey_eqAddKey] at hIn
          by_cases hEq : v = ghostVarId vFn r0 ∧ l = .reg r0
          · exact Or.inl ⟨r0, List.mem_cons_self, hEq.1, hEq.2⟩
          · have hCond : (v == ghostVarId vFn r0 && l.toKey == (PhysLoc.reg r0).toKey) = false := by
              by_cases hv : v = ghostVarId vFn r0
              · subst hv
                have hne : l ≠ .reg r0 := fun hl => hEq ⟨rfl, hl⟩
                have hnk : l.toKey ≠ (PhysLoc.reg r0).toKey := fun hk => hne (PhysLoc.toKey_injective l _ hk)
                simp [beq_false_of_ne hnk]
              · simp [beq_false_of_ne hv]
            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hIn; exact Or.inr hIn
    have hFoldP : ∀ (ps : List (VarId × RepKind)) (idx : Nat) (e : EqSet),
        eqHas (ps.foldl (fun (acc : EqSet × Nat) p => (eqAdd acc.1 p.1 (argLocOf abi acc.2), acc.2 + 1)) (e, idx)).1 v l = true →
        (∃ i p, ps[i]? = some p ∧ v = p.1 ∧ l = argLocOf abi (idx + i)) ∨ eqHas e v l = true := by
      intro ps
      induction ps with
      | nil => intro _ _ h; exact Or.inr h
      | cons p0 rest ih =>
        intro idx e h; simp only [List.foldl_cons] at h
        rcases ih (idx + 1) _ h with ⟨i, p, hp, hv, hl⟩ | hIn
        · left; refine ⟨i + 1, p, hp, hv, ?_⟩
          have harith : idx + (i + 1) = idx + 1 + i := by omega
          exact harith ▸ hl
        · unfold eqHas eqAdd at hIn; rw [eqHasKey_eqAddKey] at hIn
          by_cases hEq : v = p0.1 ∧ l = argLocOf abi idx
          · left; exact ⟨0, p0, rfl, hEq.1, by simp [hEq.2]⟩
          · have hCond : (v == p0.1 && l.toKey == (argLocOf abi idx).toKey) = false := by
              by_cases hv : v = p0.1
              · subst hv
                have hne : l ≠ argLocOf abi idx := fun hl => hEq ⟨rfl, hl⟩
                have hnk : l.toKey ≠ (argLocOf abi idx).toKey := fun hk => hne (PhysLoc.toKey_injective l _ hk)
                simp [beq_false_of_ne hnk]
              · simp [beq_false_of_ne hv]
            simp only [hCond, Bool.false_eq_true, ↓reduceIte] at hIn; exact Or.inr hIn
    unfold buildEntryEqs at hHas
    rcases hFoldG (ghostRegs abi) _ hHas with hG | hP
    · exact Or.inr hG
    · rcases hFoldP vFn.params 0 eqEmpty hP with ⟨i, p, hp, hv, hl⟩ | hEmp
      · left; exact ⟨i, p, hp, hv, by simpa using hl⟩
      · simp [eqEmpty, eqHas, eqHasKey, mapFind?] at hEmp
  -- Characterize `initVRegState` and `initPhysState` lookups:
  have hEnvG : ∀ (rs : List RegId) (f : VarId → Option RtVal), rs.Nodup →
      (∀ r ∈ rs, (rs.foldl (fun g r' => fun x => if x == ghostVarId vFn r' then some (callerCs r') else g x) f) (ghostVarId vFn r) = some (callerCs r)) ∧
      (∀ v, v < vFn.ghostBase → (rs.foldl (fun g r' => fun x => if x == ghostVarId vFn r' then some (callerCs r') else g x) f) v = f v) := by
    intro rs
    induction rs with
    | nil => intro _ _ ; exact ⟨fun _ h => by simp at h, fun _ _ => rfl⟩
    | cons r0 rest ih =>
      intro f hnd
      obtain ⟨hNotIn, hNdR⟩ := List.nodup_cons.mp hnd
      simp only [List.foldl_cons]
      obtain ⟨hB, hK⟩ := ih (fun x => if x == ghostVarId vFn r0 then some (callerCs r0) else f x) hNdR
      have hKeepOther : ∀ r, r ∉ rest →
          (rest.foldl (fun g r' => fun x => if x == ghostVarId vFn r' then some (callerCs r') else g x)
            (fun x => if x == ghostVarId vFn r0 then some (callerCs r0) else f x)) (ghostVarId vFn r) =
          (if ghostVarId vFn r == ghostVarId vFn r0 then some (callerCs r0) else f (ghostVarId vFn r)) := by
        intro r hNot
        have hAux : ∀ (zs : List RegId) (g0 : VarId → Option RtVal), r ∉ zs →
            (zs.foldl (fun g r' => fun x => if x == ghostVarId vFn r' then some (callerCs r') else g x) g0) (ghostVarId vFn r) = g0 (ghostVarId vFn r) := by
          intro zs
          induction zs with
          | nil => intro _ _; rfl
          | cons z zs' ihz =>
            intro g0 hn; simp only [List.foldl_cons]
            have hne : r ≠ z := fun h => hn (h ▸ List.mem_cons_self)
            have hneV : ghostVarId vFn r ≠ ghostVarId vFn z := fun h => hne (Nat.add_left_cancel h)
            rw [ihz _ (fun h => hn (List.mem_cons_of_mem _ h))]; simp [beq_false_of_ne hneV]
        exact hAux rest _ hNot
      refine ⟨fun r hr => ?_, fun v hv => ?_⟩
      · rcases List.mem_cons.mp hr with rfl | ht
        · rw [hKeepOther r hNotIn]; simp
        · exact hB r ht
      · rw [hK v hv]
        have hne : v ≠ ghostVarId vFn r0 := by unfold ghostVarId; change Nat at v r0; omega
        simp [beq_false_of_ne hne]
  have hEnvP : ∀ (i : Nat) (p : VarId × RepKind) (a : RtVal),
      vFn.params[i]? = some p → args[i]? = some a →
      ((vFn.params.zip args).foldl (fun f pa => fun x => if x == pa.1.1 then some pa.2 else f x) (fun _ => none)) p.1 = some a := by
    have hAux : ∀ (ps : List (VarId × RepKind)) (as : List RtVal) (f : VarId → Option RtVal),
        as.length = ps.length → (ps.map Prod.fst).Nodup →
        ∀ (i : Nat) (p : VarId × RepKind) (a : RtVal), ps[i]? = some p → as[i]? = some a →
        ((ps.zip as).foldl (fun g pa => fun x => if x == pa.1.1 then some pa.2 else g x) f) p.1 = some a := by
      intro ps
      induction ps with
      | nil => intro _ _ _ _ _ _ _ h; simp at h
      | cons p0 rest ih =>
        intro as f hLen hNd i p a hp ha
        cases as with
        | nil => simp at hLen
        | cons a0 restA =>
          simp only [List.length_cons, Nat.succ.injEq] at hLen
          simp only [List.map_cons, List.nodup_cons] at hNd
          simp only [List.zip_cons_cons, List.foldl_cons]
          cases i with
          | zero =>
            simp at hp ha; subst hp; subst ha
            have hKeep : ∀ (zs : List (VarId × RepKind)) (ws : List RtVal) (g0 : VarId → Option RtVal),
                p0.1 ∉ zs.map Prod.fst →
                ((zs.zip ws).foldl (fun g pa => fun x => if x == pa.1.1 then some pa.2 else g x) g0) p0.1 = g0 p0.1 := by
              intro zs
              induction zs with
              | nil => intro _ _ _; rfl
              | cons z zs' ihz =>
                intro ws g0 hn; cases ws with
                | nil => rfl
                | cons w ws' =>
                  simp only [List.map_cons, List.mem_cons, not_or] at hn
                  simp only [List.zip_cons_cons, List.foldl_cons]
                  rw [ihz ws' _ hn.2]; simp [beq_false_of_ne hn.1]
            rw [hKeep rest restA _ hNd.1]; simp
          | succ i' => exact ih restA _ hLen hNd.2 i' p a hp ha
    exact hAux vFn.params args (fun _ => none) hArgsLen hProps.paramsDist
  have hLocG : ∀ (rs : List RegId) (f : PhysLoc → RtVal), rs.Nodup →
      (∀ r ∈ rs, (rs.foldl (fun g r' => locWrite g (.reg r') (callerCs r')) f) (.reg r) = callerCs r) ∧
      (∀ l, (∀ r ∈ rs, l ≠ .reg r) → (rs.foldl (fun g r' => locWrite g (.reg r') (callerCs r')) f) l = f l) := by
    intro rs
    induction rs with
    | nil => intro _ _; exact ⟨fun _ h => by simp at h, fun _ _ => rfl⟩
    | cons r0 rest ih =>
      intro f hNd
      obtain ⟨hNotIn, hNdR⟩ := List.nodup_cons.mp hNd
      simp only [List.foldl_cons]
      obtain ⟨hB, hK⟩ := ih (locWrite f (.reg r0) (callerCs r0)) hNdR
      refine ⟨fun r hr => ?_, fun l hNe => ?_⟩
      · rcases List.mem_cons.mp hr with rfl | ht
        · rw [hK (.reg r) (fun r' hr' hEq => by cases hEq; exact hNotIn hr')]
          simp [locWrite]
        · exact hB r ht
      · rw [hK l (fun r' hr' => hNe r' (List.mem_cons_of_mem _ hr'))]
        simp [locWrite, beq_false_of_ne (hNe r0 List.mem_cons_self)]
  obtain ⟨hLocArgBind, hLocArgKeep⟩ := foldl_loc_bind_args abi hAbi args 0 _
  obtain ⟨hLocGBind, hLocGKeep⟩ := hLocG (ghostRegs abi) _ hGhostNd
  obtain ⟨hEnvGBind, hEnvGKeep⟩ := hEnvG (ghostRegs abi) _ hGhostNd
  refine ⟨ast0, hBm0, hEnt0, ?_⟩
  refine {
    eqWf := hWf0
    eqSound := fun v l hHas => by
      have hInE0 := eqSubset_sound ast0.eqs (buildEntryEqs abi vFn) hSub0 v l hHas
      rcases hEntryEqsMem v l hInE0 with ⟨i, p, hp, rfl, rfl⟩ | ⟨r, hr, rfl, rfl⟩
      · have hiLt : i < vFn.params.length := by
          cases h : decide (i < vFn.params.length)
          · rw [List.getElem?_eq_none (by simp at h; omega)] at hp; cases hp
          · simpa using h
        cases ha : args[i]? with
        | none => rw [List.getElem?_eq_none_iff] at ha; omega
        | some a =>
          have hPIn : p ∈ vFn.params := List.mem_of_getElem? hp
          have hLtGh := hProps.realBelowGh p hPIn
          have hRepP := hProps.paramsRepOk p hPIn
          refine ⟨a, ?_, ?_⟩
          · dsimp only [initVRegState]
            rw [hEnvGKeep p.1 hLtGh]
            exact hEnvP i p a hp ha
          · dsimp only [initPhysState, cumReloc, locWrite]
            have hNeHp := (hDisj.2.2.2.2.2.2.2.2.1 i).1
            have hNeHl := (hDisj.2.2.2.2.2.2.2.2.1 i).2
            simp only [beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
            have hLA := hLocArgBind i a ha
            simp only [Nat.zero_add] at hLA
            rw [hLA, hRepP]
            have hM := hArgMatches i p a hp ha
            cases hpk : p.2 with
            | val => rw [hpk] at hM; exact ⟨(relocVal_id a).symm, hM⟩
            | raw => rw [hpk] at hM; exact ⟨rfl, hM⟩
            | derived => exact (relocDerived_id a).symm
      · refine ⟨callerCs r, ?_, ?_⟩
        · dsimp only [initVRegState]; exact hEnvGBind r hr
        · dsimp only [initPhysState, cumReloc, locWrite]
          have hNeHp : PhysLoc.reg r ≠ .reg (hpRegOf abi) := fun h => (hDisj.2.2.2.2.2.2.2.2.2.1 r hr).1 (by cases h; rfl)
          have hNeHl : PhysLoc.reg r ≠ .reg (hlRegOf abi) := fun h => (hDisj.2.2.2.2.2.2.2.2.2.1 r hr).2 (by cases h; rfl)
          simp only [beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
          rw [hLocArgKeep (.reg r) (fun j _ hEq => by simp only [Nat.zero_add] at hEq; exact argLocOf_ne_ghost abi hAbi j r hr hEq.symm)]
          rw [hLocGBind r hr]
          have hCs := hCsValid r hr
          unfold effRepOf rawRepOf ghostVarId
          have hGe : vFn.ghostBase + r ≥ vFn.ghostBase := by omega
          have hSub : vFn.ghostBase + r - vFn.ghostBase = r := by omega
          simp only [hGe, ↓reduceIte, hSub]
          cases hRoot : abi.rootRegs.contains r with
          | true =>
            simp only [hRoot, ↓reduceIte] at hCs ⊢
            exact ⟨(relocVal_id _).symm, hCs⟩
          | false =>
            simp only [hRoot, Bool.false_eq_true, ↓reduceIte] at hCs ⊢
            exact ⟨rfl, hCs⟩
    slotWf := by rw [hSlots0]; exact deriveEntrySlotTree_wf abi pFn.layout vFn.params hAbi hProps.layoutValid
    slotSound := fun l idx hIdx hSafe => by
      rw [hSlots0] at hSafe
      have hTotLe : totalGcSlots abi pFn.layout ≤ 2 ^ 20 := by
        unfold isValidTargetAbi at hAbi
        have hLy := hProps.layoutValid; unfold isValidFrameLayout at hLy
        simp only [Bool.or_eq_true, Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hAbi hLy
        unfold totalGcSlots
        rcases hAbi with rfl | rfl
        · have : x64AbiGc.rootRegs.length = 3 := rfl; omega
        · have : a64AbiGc.rootRegs.length = 4 := rfl; omega
      have hIdxLt := gcSlotIdx_lt abi pFn.layout l idx hIdx
      unfold deriveEntrySlotTree slotBuild at hSafe
      rw [slotBuildAux_get 20 (totalGcSlots abi pFn.layout) _ 0 idx hTotLe hIdxLt] at hSafe
      simp only [Nat.zero_add] at hSafe
      dsimp only [initPhysState]
      cases l with
      | gcSlot k =>
        simp only [gcSlotIdx] at hIdx
        split at hIdx <;> try cases hIdx
        rename_i hkLt
        have h1 : idx < rootRegSlotStart pFn.layout := hkLt
        simp [h1] at hSafe
      | reg r =>
        simp only [gcSlotIdx] at hIdx
        cases hj : listIdxOf abi.rootRegs r with
        | none => rw [hj] at hIdx; cases hIdx
        | some j =>
          rw [hj] at hIdx; cases hIdx
          have hrInRoot : r ∈ abi.rootRegs := by
            have hg := listIdxOfAux_getElem? r 0 abi.rootRegs j hj
            rw [Nat.sub_zero] at hg; exact List.mem_of_getElem? hg
          have hrInGhost : r ∈ ghostRegs abi := by simp [ghostRegs, hrInRoot]
          have hNeHp : PhysLoc.reg r ≠ .reg (hpRegOf abi) := fun h => (hDisj.2.2.2.2.2.2.2.2.2.1 r hrInGhost).1 (by cases h; rfl)
          have hNeHl : PhysLoc.reg r ≠ .reg (hlRegOf abi) := fun h => (hDisj.2.2.2.2.2.2.2.2.2.1 r hrInGhost).2 (by cases h; rfl)
          dsimp only [locWrite]
          simp only [beq_false_of_ne hNeHl, beq_false_of_ne hNeHp, Bool.false_eq_true, ↓reduceIte]
          rw [hLocArgKeep (.reg r) (fun i _ hEq => by simp only [Nat.zero_add] at hEq; exact argLocOf_ne_ghost abi hAbi i r hrInGhost hEq.symm)]
          rw [hLocGBind r hrInGhost]
          have hCs := hCsValid r hrInGhost
          have hCont : abi.rootRegs.contains r = true := List.elem_eq_true_of_mem hrInRoot
          simp only [hCont, ↓reduceIte] at hCs
          exact hCs
      | tcSlot off =>
        dsimp only [locWrite]
        simp only [beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hlRegOf abi) by intro h; cases h),
                   beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hpRegOf abi) by intro h; cases h),
                   Bool.false_eq_true, ↓reduceIte]
        by_cases hIsMv : PhysLoc.tcSlot off ∈ tcMvLocs
        · rw [hLocArgKeep (.tcSlot off) (fun i _ hEq => by simp only [Nat.zero_add] at hEq; exact argLocOf_ne_tcMv abi hAbi i _ hIsMv hEq.symm)]
          rw [hLocGKeep (.tcSlot off) (fun r _ hEq => by cases hEq)]
          rw [foldl_locWrite_mem tcMvLocs .nilVal _ (.tcSlot off) hIsMv]
          rfl
        · -- Must be an active TC extra-arg slot `[512 + 8*i]` with `i < entryExtra` and `param.2 == .val`!
          have hExtra : ∃ i, off = 512 + 8 * i ∧ idx = tcExtraSlotStart abi pFn.layout + i ∧ i < pFn.layout.maxExtraArgc := by
            simp only [gcSlotIdx] at hIdx
            have hne232 : (off == 232) = false := beq_false_of_ne (fun h => hIsMv (by subst h; simp [tcMvLocs]))
            have hne240 : (off == 240) = false := beq_false_of_ne (fun h => hIsMv (by subst h; simp [tcMvLocs]))
            have hne248 : (off == 248) = false := beq_false_of_ne (fun h => hIsMv (by subst h; simp [tcMvLocs]))
            have hne256 : (off == 256) = false := beq_false_of_ne (fun h => hIsMv (by subst h; simp [tcMvLocs]))
            simp only [hne232, hne240, hne248, hne256, Bool.false_eq_true, ↓reduceIte] at hIdx
            split at hIdx <;> try cases hIdx
            rename_i hgm
            simp only [Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq] at hgm
            split at hIdx <;> try cases hIdx
            exact ⟨(off - 512) / 8, by omega, rfl, ‹_›⟩
          obtain ⟨i, rfl, rfl, _⟩ := hExtra
          have h1 : ¬ (tcExtraSlotStart abi pFn.layout + i < rootRegSlotStart pFn.layout) := by unfold tcExtraSlotStart rootRegSlotStart; omega
          have h2 : ¬ (tcExtraSlotStart abi pFn.layout + i < tcMvSlotStart abi pFn.layout) := by unfold tcExtraSlotStart tcMvSlotStart; omega
          have h3 : ¬ (tcExtraSlotStart abi pFn.layout + i < tcExtraSlotStart abi pFn.layout) := by omega
          have hSub : tcExtraSlotStart abi pFn.layout + i - tcExtraSlotStart abi pFn.layout = i := by omega
          simp only [h1, h2, h3, ↓reduceIte, hSub] at hSafe
          by_cases hiIn : i < (if vFn.params.length > abi.argRegs.length then vFn.params.length - abi.argRegs.length else 0)
          · simp only [hiIn, ↓reduceIte] at hSafe
            cases hp : vFn.params[abi.argRegs.length + i]? with
            | none => rw [hp] at hSafe; cases hSafe
            | some p =>
              rcases p with ⟨pv, pk⟩
              rw [hp] at hSafe
              cases pk with
              | raw => cases hSafe
              | derived => cases hSafe
              | val =>
                have hiLt : abi.argRegs.length + i < vFn.params.length := by
                  cases h : decide (abi.argRegs.length + i < vFn.params.length)
                  · rw [List.getElem?_eq_none (by simp at h; omega)] at hp; cases hp
                  · simpa using h
                cases ha : args[abi.argRegs.length + i]? with
                | none => rw [List.getElem?_eq_none_iff] at ha; omega
                | some a =>
                  have hArgLoc : argLocOf abi (0 + (abi.argRegs.length + i)) = .tcSlot (512 + 8 * i) := by
                    unfold argLocOf
                    have hge : 0 + (abi.argRegs.length + i) ≥ abi.argRegs.length := by omega
                    rw [List.getElem?_eq_none hge]
                    have hSubEq : 0 + (abi.argRegs.length + i) - abi.argRegs.length = i := by omega
                    rw [hSubEq]
                  rw [← hArgLoc, hLocArgBind (abi.argRegs.length + i) a ha]
                  exact hArgMatches (abi.argRegs.length + i) (pv, .val) a hp ha
          · simp only [hiIn, ↓reduceIte] at hSafe; cases hSafe
      | _ => simp [gcSlotIdx] at hIdx
    flagSound := fun _ _ _ h => by rw [hFlag0] at h; cases h
    gcCountEq := by simp [initPhysState, hGc0]
    gcCountLe := by rw [hGc0]; exact Nat.zero_le _
    extraArgcEq := by simp [initPhysState, hEx0]
    extraArgcLe := by rw [hEx0]; exact hProps.entryExLe
    framedEq := by simp [initPhysState, hFr0]
    heapRel := heapStateRel_id h0
    ioEq := rfl
    gcIdxEq := rfl
    constDomInv := fun v defBlk c _ hDom hNe => by
      have hDomTree := hProps.domTreeOk
      unfold checkDomTree at hDomTree
      simp only [Bool.and_eq_true, beq_iff_eq] at hDomTree
      exact absurd (dominates_entry_eq wit.domParent wit.domDepth vFn.entryBlk defBlk hDomTree.1.1.1 hDom) hNe
    constSeenInv := fun _ _ _ h => by
      have hSeenEmp : ast0.seenConsts = .empty := by
        unfold entryAbsState at hEnt0
        cases h1 : mapFind? wit.entryEqs pFn.entryBlk <;> rw [h1] at hEnt0 <;> try cases hEnt0
        cases h2 : mapFind? wit.entrySlotState pFn.entryBlk <;> rw [h2] at hEnt0 <;> try cases hEnt0
        cases h3 : mapFind? wit.entryFlagEq pFn.entryBlk <;> rw [h3] at hEnt0 <;> try cases hEnt0
        cases h4 : mapFind? wit.entryGcCount pFn.entryBlk <;> rw [h4] at hEnt0 <;> try cases hEnt0
        cases h5 : mapFind? wit.entryExtraArgc pFn.entryBlk <;> rw [h5] at hEnt0 <;> try cases hEnt0
        cases h6 : mapFind? wit.entryFramed pFn.entryBlk <;> rw [h6] at hEnt0 <;> try cases hEnt0
        rfl
      rw [hSeenEmp] at h; simp [mapFind?] at h
    mvCountInv := fun _ h => by
      have hEmp : ast0.mvCount = none := by
        unfold entryAbsState at hEnt0
        cases h1 : mapFind? wit.entryEqs pFn.entryBlk <;> rw [h1] at hEnt0 <;> try cases hEnt0
        cases h2 : mapFind? wit.entrySlotState pFn.entryBlk <;> rw [h2] at hEnt0 <;> try cases hEnt0
        cases h3 : mapFind? wit.entryFlagEq pFn.entryBlk <;> rw [h3] at hEnt0 <;> try cases hEnt0
        cases h4 : mapFind? wit.entryGcCount pFn.entryBlk <;> rw [h4] at hEnt0 <;> try cases hEnt0
        cases h5 : mapFind? wit.entryExtraArgc pFn.entryBlk <;> rw [h5] at hEnt0 <;> try cases hEnt0
        cases h6 : mapFind? wit.entryFramed pFn.entryBlk <;> rw [h6] at hEnt0 <;> try cases hEnt0
        rfl
      rw [hEmp] at h; cases h
    mvMarkerInv := fun _ h => by
      have hEmp : ast0.mvMarker = none := by
        unfold entryAbsState at hEnt0
        cases h1 : mapFind? wit.entryEqs pFn.entryBlk <;> rw [h1] at hEnt0 <;> try cases hEnt0
        cases h2 : mapFind? wit.entrySlotState pFn.entryBlk <;> rw [h2] at hEnt0 <;> try cases hEnt0
        cases h3 : mapFind? wit.entryFlagEq pFn.entryBlk <;> rw [h3] at hEnt0 <;> try cases hEnt0
        cases h4 : mapFind? wit.entryGcCount pFn.entryBlk <;> rw [h4] at hEnt0 <;> try cases hEnt0
        cases h5 : mapFind? wit.entryExtraArgc pFn.entryBlk <;> rw [h5] at hEnt0 <;> try cases hEnt0
        cases h6 : mapFind? wit.entryFramed pFn.entryBlk <;> rw [h6] at hEnt0 <;> try cases hEnt0
        rfl
      rw [hEmp] at h; cases h
    rawMvClean := fun _ => ⟨rfl, rfl⟩
    hpRegInv := fun _ => by
      have hNe : PhysLoc.reg (hpRegOf abi) ≠ .reg (hlRegOf abi) := fun h => hDisj.1 (PhysLoc.reg.inj h)
      simp [initPhysState, locWrite, beq_false_of_ne hNe]
    hlRegInv := fun _ => by
      simp [initPhysState, locWrite]
    nhrSaved12Inv := fun hCond => by simp [hNhrI0] at hCond
    nhrSaved13Inv := fun hCond => by simp [hNhrI0] at hCond
    protectedTcInv := fun off hOut => by
      dsimp only [initPhysState, locWrite]
      simp only [beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hlRegOf abi) by intro h; cases h),
                 beq_false_of_ne (show PhysLoc.tcSlot off ≠ .reg (hpRegOf abi) by intro h; cases h),
                 Bool.false_eq_true, ↓reduceIte]
      have hNotArg : ∀ i, i < args.length → PhysLoc.tcSlot off ≠ argLocOf abi (0 + i) := by
        intro i hi hEq
        simp only [Nat.zero_add] at hEq
        unfold argLocOf at hEq
        cases hr : abi.argRegs[i]? with
        | some _ => rw [hr] at hEq; cases hEq
        | none =>
          rw [hr] at hEq; cases hEq
          have hiGe : i ≥ abi.argRegs.length := by
            rw [List.getElem?_eq_none_iff] at hr; exact hr
          have hLy := hProps.layoutValid
          unfold isValidFrameLayout at hLy
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hLy
          have hExLe := hProps.entryExLe
          have hSubLt : i - abi.argRegs.length < pFn.layout.maxExtraArgc := by
            have : vFn.params.length > abi.argRegs.length := by omega
            simp only [this, ↓reduceIte] at hExLe; omega
          have hInB : tcSlotWriteInBounds pFn.layout (512 + 8 * (i - abi.argRegs.length)) = true := by
            unfold tcSlotWriteInBounds isAllowedTcWriteOff
            have h2 : 512 + 8 * (i - abi.argRegs.length) < 512 + 8 * 1024 := by omega
            simp [h2, hSubLt]
          rw [hInB] at hOut; cases hOut
      have hNotMv : PhysLoc.tcSlot off ∉ tcMvLocs := by
        intro hMem
        simp only [tcMvLocs, List.mem_cons, List.not_mem_nil, or_false, PhysLoc.tcSlot.injEq] at hMem
        rcases hMem with rfl | rfl | rfl | rfl <;>
          simp [tcSlotWriteInBounds, isAllowedTcWriteOff] at hOut
      rw [hLocArgKeep (.tcSlot off) hNotArg,
          hLocGKeep (.tcSlot off) (fun r _ hEq => by cases hEq),
          foldl_locWrite_not_mem tcMvLocs .nilVal _ (.tcSlot off) hNotMv]
  }

/-- Master Soundness Theorem for H2-A (`check_alloc`):
    Whenever `checkAllocMod vregMod physMod abi wit = true`, `vregMod` and `physMod` are
    two-way relocation-aware semantically equivalent across every legal moving-GC schedule `sched`,
    relocating callee oracle `oracle`, and valid entry inputs (forward & backward termination,
    zero GC `.ub`, and exact finite I/O trace-prefix preservation). -/
theorem checkAllocMod_sound
    (vregMod : VRegMirMod) (physMod : PhysMirMod)
    (abi : TargetAbiGc) (wit : AllocWitness)
    (hOk : checkAllocMod vregMod physMod abi wit = true) :
    AllocEquivTwoWay vregMod physMod abi := by
  unfold checkAllocMod at hOk
  cases hAbi : isValidTargetAbi abi with
  | false => simp [hAbi] at hOk
  | true =>
    simp only [hAbi, Bool.not_true, Bool.false_eq_true, ↓reduceIte] at hOk
    cases hLen : (vregMod.fns.length != physMod.fns.length) with
    | true => simp [hLen] at hOk
    | false =>
      simp only [hLen, Bool.false_eq_true, ↓reduceIte] at hOk
      have hLenEq : vregMod.fns.length = physMod.fns.length := bne_eq_false_iff_eq.mp hLen
      refine ⟨hLenEq, fun idx vFn pFn hvFn hpFn => ?_⟩
      have hPairOk := zip_all_getElem? (fun vf pf =>
        match wit.fnWitnesses.find? (fun w => w.1 == vf.name) with
        | none => false
        | some (_, fnWit) => checkAllocFn abi vregMod vf pf fnWit)
        vregMod.fns physMod.fns hOk idx vFn pFn hvFn hpFn
      cases hW : wit.fnWitnesses.find? (fun w => w.1 == vFn.name) with
      | none => simp [hW] at hPairOk
      | some nw =>
        rcases nw with ⟨_, fnWit⟩
        simp only [hW] at hPairOk
        have hProps := checkAllocFn_props abi vregMod vFn pFn fnWit hPairOk
        refine ⟨maxPhysRank fnWit, fun oracle sched args callerCs h0 hOr hInValid => ?_⟩
        obtain ⟨ast0, hBm0, hEnt0, hSat0⟩ := initEqSat_entry abi vregMod vFn pFn fnWit
          sched args callerCs h0 hAbi hProps hInValid
        refine ⟨fun vFuel hVNe => ?_, fun pFuel hVNe => ?_⟩
        · exact evalSim_forward abi vregMod vFn pFn fnWit oracle sched hAbi hOr hProps
            vFuel vFn.entryBlk pFn.entryBlk ast0 _ _ hProps.entryPBlk hBm0 hEnt0 hSat0 hVNe
        · exact evalSim_backward abi vregMod vFn pFn fnWit oracle sched hAbi hOr hProps
            pFuel vFn.entryBlk pFn.entryBlk ast0 _ _ hProps.entryPBlk hBm0 hEnt0 hSat0 hVNe

end Alien.Tv.Alloc

#print axioms Alien.Tv.Alloc.mapFind?_mkNode
#print axioms Alien.Tv.Alloc.mapFind?_mapInsert
#print axioms Alien.Tv.Alloc.mapFind?_mapErase
#print axioms Alien.Tv.Alloc.mapTake_eq
#print axioms Alien.Tv.Alloc.mapFind?_mapAlter
#print axioms Alien.Tv.Alloc.mapAll_sound
#print axioms Alien.Tv.Alloc.mapToList_mem_iff
#print axioms Alien.Tv.Alloc.mapKeys_mem_iff
#print axioms Alien.Tv.Alloc.PhysLoc.ofKey_toKey
#print axioms Alien.Tv.Alloc.PhysLoc.toKey_injective
#print axioms Alien.Tv.Alloc.pairedDestOk_implies_editDestOk
#print axioms Alien.Tv.Alloc.pairedDestOkAt_implies_editDestOkAt
#print axioms Alien.Tv.Alloc.slotSize_slotSet
#print axioms Alien.Tv.Alloc.slotTreeWf_slotSet
#print axioms Alien.Tv.Alloc.slotGet_slotSet_same
#print axioms Alien.Tv.Alloc.slotGet_slotSet_other
#print axioms Alien.Tv.Alloc.slotEq_sound
#print axioms Alien.Tv.Alloc.slotLe_sound
#print axioms Alien.Tv.Alloc.slotLe_size_eq
#print axioms Alien.Tv.Alloc.slotLe_wf_of_right
#print axioms Alien.Tv.Alloc.slotAllValSafeRange_sound
#print axioms Alien.Tv.Alloc.slotAllValSafeBelow_sound
#print axioms Alien.Tv.Alloc.slotSize_slotDropRange
#print axioms Alien.Tv.Alloc.slotTreeWf_slotDropRange
#print axioms Alien.Tv.Alloc.slotGet_slotDropRange_in
#print axioms Alien.Tv.Alloc.slotGet_slotDropRange_out
#print axioms Alien.Tv.Alloc.gcSlotIdx_lt
#print axioms Alien.Tv.Alloc.deriveEntrySlotTree_wf
#print axioms Alien.Tv.Alloc.checkEqSetWf_sound
#print axioms Alien.Tv.Alloc.eqEmpty_wf
#print axioms Alien.Tv.Alloc.eqAddKey_wf
#print axioms Alien.Tv.Alloc.eqHasKey_eqAddKey
#print axioms Alien.Tv.Alloc.eqKillVar_wf
#print axioms Alien.Tv.Alloc.eqHasKey_eqKillVar
#print axioms Alien.Tv.Alloc.eqKillLocKey_wf
#print axioms Alien.Tv.Alloc.eqHasKey_eqKillLocKey
#print axioms Alien.Tv.Alloc.eqHas_eqKillLoc
#print axioms Alien.Tv.Alloc.eqSubset_sound
#print axioms Alien.Tv.Alloc.eqVarsAtLoc_sound
#print axioms Alien.Tv.Alloc.eqKillLocs_wf
#print axioms Alien.Tv.Alloc.eqHas_eqKillLocs_of_not_mem
#print axioms Alien.Tv.Alloc.eqKillVars_wf
#print axioms Alien.Tv.Alloc.eqHas_eqKillVars_of_not_mem
#print axioms Alien.Tv.Alloc.dominates_refl
#print axioms Alien.Tv.Alloc.dominates_trans
#print axioms Alien.Tv.Alloc.dominates_entry_eq
#print axioms Alien.Tv.Alloc.dominates_pred_of_domTree
#print axioms Alien.Tv.Alloc.eqErasePair_wf
#print axioms Alien.Tv.Alloc.eqHasKey_eqErasePair
#print axioms Alien.Tv.Alloc.isGcSafeVal_immToRtVal
#print axioms Alien.Tv.Alloc.GcReloc.inj
#print axioms Alien.Tv.Alloc.relocVal_id
#print axioms Alien.Tv.Alloc.relocVal_comp
#print axioms Alien.Tv.Alloc.relocDerived_id
#print axioms Alien.Tv.Alloc.isGcSafeVal_relocVal
#print axioms Alien.Tv.Alloc.valRel_implies_matches
#print axioms Alien.Tv.Alloc.valRel_eq_relocDerived
#print axioms Alien.Tv.Alloc.heapStateRel_id
#print axioms Alien.Tv.Alloc.heapStateRel_reloc
#print axioms Alien.Tv.Alloc.rtValToI64?_relocVal
#print axioms Alien.Tv.Alloc.rtValToI64?_relocDerived
#print axioms Alien.Tv.Alloc.rtValIsTruthy_relocVal
#print axioms Alien.Tv.Alloc.rtValIsTruthy_relocDerived
#print axioms Alien.Tv.Alloc.evalCmp_reloc
#print axioms Alien.Tv.Alloc.cumReloc_fn_eq_foldl
#print axioms Alien.Tv.Alloc.stepUnpairedEdit_setGcHeader_framed
#print axioms Alien.Tv.Alloc.applyCollectingSafepoint_framed_of_pos
#print axioms Alien.Tv.Alloc.physGcStep_unframed_skips_gcSlots
#print axioms Alien.Tv.Alloc.physReadLoc_unframed_frameSlot_none
#print axioms Alien.Tv.Alloc.physWriteLoc_unframed_frameSlot_none
#print axioms Alien.Tv.Alloc.evalPhysInst_prologue_resets_frame
#print axioms Alien.Tv.Alloc.evalPhysInst_epilogue_resets_frame
#print axioms Alien.Tv.Alloc.eqKillFrameSlots_wf
#print axioms Alien.Tv.Alloc.eqKillFrameSlots_sound
#print axioms Alien.Tv.Alloc.checkAllocMod_sound
