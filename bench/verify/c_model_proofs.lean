-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- It models C11 code for a benchmark, not Alien code.
-- Apples-to-apples C11 machine-model Lean 4 proofs for the exact same 7 theorems.
-- Models the real C11 semantic obligations absent from pure Alien:
--   1. Signed 64-bit integer bounds (C11 §6.5/5: signed overflow is Undefined Behavior)
--   2. Explicit mutable heap state (CHeap), NULL pointer checks, pointer validity
--   3. Non-aliasing / fresh-allocation separation
--   4. Explicit memory-frame preservation (MemFrame) across heap allocations
-- Verified live with Lean 4 Init only: zero Mathlib, zero custom axioms, zero sorryAx.

namespace CModelProofs

-- ============================================================================
-- 1. C11 Signed 64-bit Integer Bounds & UB-Aware Arithmetic
-- ============================================================================

def I64_MIN : Int := -9223372036854775808
def I64_MAX : Int :=  9223372036854775807

def i64Ok (n : Int) : Prop := I64_MIN ≤ n ∧ n ≤ I64_MAX

instance (n : Int) : Decidable (i64Ok n) :=
  inferInstanceAs (Decidable (I64_MIN ≤ n ∧ n ≤ I64_MAX))

inductive CResult (α : Type) where
  | ok : α → CResult α
  | ubOverflow : CResult α
  | ubNullDeref : CResult α
  | ubBadTag : CResult α
  deriving Repr, BEq

def cAdd64 (a b : Int) : CResult Int :=
  if i64Ok a ∧ i64Ok b ∧ i64Ok (a + b) then .ok (a + b) else .ubOverflow

def cSub64 (a b : Int) : CResult Int :=
  if i64Ok a ∧ i64Ok b ∧ i64Ok (a - b) then .ok (a - b) else .ubOverflow

def cMul64 (a b : Int) : CResult Int :=
  if i64Ok a ∧ i64Ok b ∧ i64Ok (a * b) then .ok (a * b) else .ubOverflow

theorem cAdd64_ok {a b : Int} (ha : i64Ok a) (hb : i64Ok b) (hab : i64Ok (a + b)) :
    cAdd64 a b = .ok (a + b) := by
  simp [cAdd64, ha, hb, hab]

theorem cSub64_ok {a b : Int} (ha : i64Ok a) (hb : i64Ok b) (hab : i64Ok (a - b)) :
    cSub64 a b = .ok (a - b) := by
  simp [cSub64, ha, hb, hab]

theorem cMul64_ok {a b : Int} (ha : i64Ok a) (hb : i64Ok b) (hab : i64Ok (a * b)) :
    cMul64 a b = .ok (a * b) := by
  simp [cMul64, ha, hb, hab]

-- ============================================================================
-- 2. Explicit Mutable Heap, Pointer Validity, Non-Aliasing & Memory Frame
-- ============================================================================

notation "Ptr" => Nat
notation "NULL_PTR" => (0 : Nat)

inductive BinOp where
  | add | sub | mul
  deriving Repr, BEq, DecidableEq

inductive Cell where
  | cInt      : Int → Cell
  | cSym      : String → Cell
  | cCons     : Ptr → Ptr → Cell
  | cAstConst : Int → Cell
  | cAstVar   : String → Cell
  | cAstBin   : BinOp → Ptr → Ptr → Cell
  | cEnvNode  : String → Int → Ptr → Cell
  | cFreed    : Cell
  deriving Repr, BEq

structure CHeap where
  cells : Ptr → Option Cell
  nextAddr : Ptr

def HeapWellFormed (h : CHeap) : Prop :=
  h.cells NULL_PTR = none ∧
  h.nextAddr > 0 ∧
  ∀ p : Ptr, p ≥ h.nextAddr → h.cells p = none

def validPtr (h : CHeap) (p : Ptr) : Prop :=
  p ≠ NULL_PTR ∧ ∃ c, h.cells p = some c ∧ c ≠ .cFreed

def nonAliasing (p1 p2 : Ptr) : Prop := p1 ≠ p2

def MemFrame (h1 h2 : CHeap) (live : Ptr → Prop) : Prop :=
  ∀ p, live p → h2.cells p = h1.cells p

def cAlloc (h : CHeap) (c : Cell) : CHeap × Ptr :=
  let p := h.nextAddr
  let cells' : Ptr → Option Cell := fun q => if q = p then some c else h.cells q
  ({ cells := cells', nextAddr := p + 1 }, p)

theorem cAlloc_wf {h : CHeap} {c : Cell} (hwf : HeapWellFormed h) :
    HeapWellFormed (cAlloc h c).1 := by
  rcases hwf with ⟨hnull, hpos, hhi⟩
  refine ⟨?_, ?_, ?_⟩
  · simp only [cAlloc]
    have hne : (0 : Nat) ≠ h.nextAddr := by omega
    simp [hne, hnull]
  · simp only [cAlloc]; omega
  · intro p hp
    simp only [cAlloc] at hp ⊢
    have hne : p ≠ h.nextAddr := by omega
    simp [hne, hhi p (by omega)]

theorem cAlloc_nonnull {h : CHeap} {c : Cell} (hwf : HeapWellFormed h) :
    (cAlloc h c).2 ≠ NULL_PTR := by
  rcases hwf with ⟨_, hpos, _⟩
  simp only [cAlloc]; omega

theorem cAlloc_read_new (h : CHeap) (c : Cell) :
    (cAlloc h c).1.cells (cAlloc h c).2 = some c := by
  simp [cAlloc]

theorem cAlloc_read_old {h : CHeap} {c : Cell} {q : Ptr} (hne : nonAliasing q (cAlloc h c).2) :
    (cAlloc h c).1.cells q = h.cells q := by
  simp only [cAlloc, nonAliasing] at hne ⊢
  simp [hne]

theorem cAlloc_frame {h : CHeap} {c : Cell} :
    MemFrame h (cAlloc h c).1 (fun p => p < h.nextAddr) := by
  intro p hp
  simp only [cAlloc]
  have hne : p ≠ h.nextAddr := by omega
  simp [hne]

def cDeref (h : CHeap) (p : Ptr) : CResult Cell :=
  if p = NULL_PTR then .ubNullDeref
  else match h.cells p with
       | some .cFreed => .ubNullDeref
       | some c => .ok c
       | none => .ubNullDeref

-- ============================================================================
-- 3. C11 Implementations Operating on Mutable CHeap + int64_t
-- ============================================================================

-- Component 4: C linked-list environment lookup/update on CHeap
def cEnvPut (h : CHeap) (envPtr : Ptr) (k : String) (v : Int) : CHeap × Ptr :=
  cAlloc h (.cEnvNode k v envPtr)

def cEnvGet (h : CHeap) : Nat → Ptr → String → CResult (Option Int)
  | 0, _, _ => .ok none
  | fuel + 1, p, k =>
    if p = NULL_PTR then .ok none
    else match cDeref h p with
         | .ok (.cEnvNode k' v next) =>
           if k = k' then .ok (some v) else cEnvGet h fuel next k
         | .ok _ => .ubBadTag
         | .ubNullDeref => .ubNullDeref
         | .ubOverflow => .ubOverflow
         | .ubBadTag => .ubBadTag

-- Component 2: C pointer-based arithmetic AST evaluator with int64_t UB checks
def cEvalArith (h : CHeap) : Nat → Ptr → Ptr → CResult Int
  | 0, _, _ => .ubBadTag
  | fuel + 1, astPtr, envPtr =>
    match cDeref h astPtr with
    | .ok (.cAstConst n) =>
      if i64Ok n then .ok n else .ubOverflow
    | .ok (.cAstVar s) =>
      match cEnvGet h fuel envPtr s with
      | .ok (some v) => if i64Ok v then .ok v else .ubOverflow
      | .ok none => .ubBadTag
      | .ubNullDeref => .ubNullDeref
      | .ubOverflow => .ubOverflow
      | .ubBadTag => .ubBadTag
    | .ok (.cAstBin op lhs rhs) =>
      match cEvalArith h fuel lhs envPtr, cEvalArith h fuel rhs envPtr with
      | .ok v1, .ok v2 =>
        match op with
        | .add => cAdd64 v1 v2
        | .sub => cSub64 v1 v2
        | .mul => cMul64 v1 v2
      | .ubOverflow, _ | _, .ubOverflow => .ubOverflow
      | .ubNullDeref, _ | _, .ubNullDeref => .ubNullDeref
      | .ubBadTag, _ | _, .ubBadTag => .ubBadTag
    | .ok _ => .ubBadTag
    | .ubNullDeref => .ubNullDeref
    | .ubOverflow => .ubOverflow
    | .ubBadTag => .ubBadTag

-- Component 3: C pointer-allocating AST rewrites (opt-factor & opt-cancel)
def cAstEqConst (h : CHeap) (p1 p2 : Ptr) : Bool :=
  match cDeref h p1, cDeref h p2 with
  | .ok (.cAstConst a), .ok (.cAstConst b) => decide (a = b)
  | _, _ => false

def cOptFactor (h : CHeap) (exprPtr : Ptr) : CResult (CHeap × Ptr) :=
  match cDeref h exprPtr with
  | .ok (.cAstBin .add lhs rhs) =>
    match cDeref h lhs, cDeref h rhs with
    | .ok (.cAstBin .mul a1 b), .ok (.cAstBin .mul a2 c) =>
      if cAstEqConst h a1 a2 then
        let (h1, addPtr) := cAlloc h (.cAstBin .add b c)
        let (h2, mulPtr) := cAlloc h1 (.cAstBin .mul a1 addPtr)
        .ok (h2, mulPtr)
      else .ok (h, exprPtr)
    | .ok _, .ok _ => .ok (h, exprPtr)
    | .ubNullDeref, _ | _, .ubNullDeref => .ubNullDeref
    | _, _ => .ubBadTag
  | .ok _ => .ok (h, exprPtr)
  | .ubNullDeref => .ubNullDeref
  | .ubOverflow => .ubOverflow
  | .ubBadTag => .ubBadTag

def cOptCancel (h : CHeap) (exprPtr : Ptr) : CResult Ptr :=
  match cDeref h exprPtr with
  | .ok (.cAstBin .sub lhs y2) =>
    match cDeref h lhs with
    | .ok (.cAstBin .add x y1) =>
      if cAstEqConst h y1 y2 then .ok x else .ok exprPtr
    | .ok _ => .ok exprPtr
    | .ubNullDeref => .ubNullDeref
    | .ubOverflow => .ubOverflow
    | .ubBadTag => .ubBadTag
  | .ok _ => .ok exprPtr
  | .ubNullDeref => .ubNullDeref
  | .ubOverflow => .ubOverflow
  | .ubBadTag => .ubBadTag

-- Component 1: C pointer-chasing AST purity auditor
def cPureAuditExpr (h : CHeap) : Nat → Ptr → CResult Bool
  | 0, _ => .ok true
  | fuel + 1, p =>
    if p = NULL_PTR then .ok true
    else match cDeref h p with
         | .ok (.cCons hd tl) =>
           match cDeref h hd with
           | .ok (.cSym "quote") => .ok true
           | .ok (.cSym "defvar") => .ok false
           | .ok (.cSym "setq") => .ok false
           | .ok _ =>
             match cPureAuditExpr h fuel hd, cPureAuditExpr h fuel tl with
             | .ok b1, .ok b2 => .ok (b1 && b2)
             | .ubNullDeref, _ | _, .ubNullDeref => .ubNullDeref
             | .ubOverflow, _ | _, .ubOverflow => .ubOverflow
             | .ubBadTag, _ | _, .ubBadTag => .ubBadTag
           | .ubNullDeref => .ubNullDeref
           | .ubOverflow => .ubOverflow
           | .ubBadTag => .ubBadTag
         | .ok _ => .ok true
         | .ubNullDeref => .ubNullDeref
         | .ubOverflow => .ubOverflow
         | .ubBadTag => .ubBadTag

-- Component 5: C heap-allocating pointer linked-list reversal accumulator
def cListRevAcc : CHeap → Nat → Ptr → Ptr → CResult (CHeap × Ptr)
  | h, 0, _, acc => .ok (h, acc)
  | h, fuel + 1, xs, acc =>
    if xs = NULL_PTR then .ok (h, acc)
    else match cDeref h xs with
         | .ok (.cCons hd tl) =>
           let (h1, newAcc) := cAlloc h (.cCons hd acc)
           cListRevAcc h1 fuel tl newAcc
         | .ok _ => .ubBadTag
         | .ubNullDeref => .ubNullDeref
         | .ubOverflow => .ubOverflow
         | .ubBadTag => .ubBadTag

-- Heap-backed linked list representation invariant (pointer validity + bounds)
inductive IsHeapList (h : CHeap) : Ptr → List Ptr → Prop where
  | nil : IsHeapList h NULL_PTR []
  | cons {p hd tl : Ptr} {rest : List Ptr} :
      p ≠ NULL_PTR →
      p < h.nextAddr →
      h.cells p = some (.cCons hd tl) →
      IsHeapList h tl rest →
      IsHeapList h p (hd :: rest)

theorem isHeapList_frame {h1 h2 : CHeap} {p : Ptr} {xs : List Ptr}
    (hle : h1.nextAddr ≤ h2.nextAddr)
    (hframe : MemFrame h1 h2 (fun q => q < h1.nextAddr))
    (hl : IsHeapList h1 p xs) : IsHeapList h2 p xs := by
  induction hl with
  | nil => exact .nil
  | cons hne hlt hcell _ ih =>
    refine .cons hne (by omega) ?_ ih
    rw [hframe _ hlt]
    exact hcell

-- Frame monotonicity for env chains
inductive ValidEnvChain (h : CHeap) : Ptr → Prop where
  | nil : ValidEnvChain h NULL_PTR
  | cons {p next : Ptr} {k : String} {v : Int} :
      p ≠ NULL_PTR →
      p < h.nextAddr →
      h.cells p = some (.cEnvNode k v next) →
      ValidEnvChain h next →
      ValidEnvChain h p

theorem cEnvGet_frame {h1 h2 : CHeap} {fuel : Nat} {envPtr : Ptr} {k : String}
    (hframe : MemFrame h1 h2 (fun q => q < h1.nextAddr))
    (hvalid : ValidEnvChain h1 envPtr) :
    cEnvGet h2 fuel envPtr k = cEnvGet h1 fuel envPtr k := by
  induction fuel generalizing envPtr with
  | zero => rfl
  | succ f ih =>
    cases hvalid with
    | nil => simp [cEnvGet]
    | @cons _ next k' v' hne hlt hcell hnext =>
      have hcell2 : h2.cells envPtr = some (.cEnvNode k' v' next) := by
        rw [hframe envPtr hlt]; exact hcell
      simp only [cEnvGet, cDeref, hne, ↓reduceIte, hcell, hcell2]
      split
      · rfl
      · exact ih hnext

-- ============================================================================
-- 4. All 7 C11 Machine-Model Theorems (Zero sorry, Zero custom axioms)
-- ============================================================================

-- Theorem 1 (C11): opt-factor soundness
-- Requires: HeapWellFormed, 7 valid non-null pointer derefs, bounds < nextAddr for frame,
-- AND 7 explicit signed int64_t overflow-freedom preconditions (C11 §6.5/5)!
theorem c_opt_factor_sound
    (h : CHeap) (fuel : Nat) (envPtr : Ptr)
    (pAdd pMul1 pMul2 pA1 pA2 pB pC : Ptr) (a b c : Int)
    (hwf : HeapWellFormed h)
    (hpAdd_ne : pAdd ≠ NULL_PTR) (hpAdd : h.cells pAdd = some (.cAstBin .add pMul1 pMul2))
    (hpM1_ne : pMul1 ≠ NULL_PTR) (hpM1 : h.cells pMul1 = some (.cAstBin .mul pA1 pB))
    (hpM2_ne : pMul2 ≠ NULL_PTR) (hpM2 : h.cells pMul2 = some (.cAstBin .mul pA2 pC))
    (hpA1_ne : pA1 ≠ NULL_PTR) (hpA1_lt : pA1 < h.nextAddr) (hpA1 : h.cells pA1 = some (.cAstConst a))
    (hpA2_ne : pA2 ≠ NULL_PTR) (hpA2 : h.cells pA2 = some (.cAstConst a))
    (hpB_ne : pB ≠ NULL_PTR) (hpB_lt : pB < h.nextAddr) (hpB : h.cells pB = some (.cAstConst b))
    (hpC_ne : pC ≠ NULL_PTR) (hpC_lt : pC < h.nextAddr) (hpC : h.cells pC = some (.cAstConst c))
    (ha : i64Ok a) (hb : i64Ok b) (hc : i64Ok c)
    (hab : i64Ok (a * b)) (hac : i64Ok (a * c))
    (hbc : i64Ok (b + c)) (hsum : i64Ok (a * b + a * c)) :
    ∃ h' p',
      cOptFactor h pAdd = .ok (h', p') ∧
      cEvalArith h' (fuel + 3) p' envPtr = cEvalArith h (fuel + 3) pAdd envPtr ∧
      MemFrame h h' (fun q => q < h.nextAddr) := by
  let h1heap := (cAlloc h (.cAstBin .add pB pC)).1
  let addPtr := (cAlloc h (.cAstBin .add pB pC)).2
  let h2heap := (cAlloc h1heap (.cAstBin .mul pA1 addPtr)).1
  let mulPtr := (cAlloc h1heap (.cAstBin .mul pA1 addPtr)).2
  refine ⟨h2heap, mulPtr, ?_, ?_, ?_⟩
  · simp [cOptFactor, cDeref, cAstEqConst, hpAdd_ne, hpAdd, hpM1_ne, hpM1, hpM2_ne, hpM2,
          hpA1_ne, hpA1, hpA2_ne, hpA2, h1heap, addPtr, h2heap, mulPtr]
  · have hwf1 : HeapWellFormed h1heap := cAlloc_wf hwf
    have hadd_ne : addPtr ≠ NULL_PTR := cAlloc_nonnull hwf
    have hmul_ne : mulPtr ≠ NULL_PTR := cAlloc_nonnull hwf1
    have hadd_ne_mul : nonAliasing addPtr mulPtr := by
      simp only [nonAliasing, addPtr, mulPtr, h1heap, cAlloc]; omega
    have ha1_ne_add : nonAliasing pA1 addPtr := by
      simp only [nonAliasing, addPtr, cAlloc]; omega
    have ha1_ne_mul : nonAliasing pA1 mulPtr := by
      simp only [nonAliasing, mulPtr, h1heap, cAlloc]; omega
    have hb_ne_add : nonAliasing pB addPtr := by
      simp only [nonAliasing, addPtr, cAlloc]; omega
    have hb_ne_mul : nonAliasing pB mulPtr := by
      simp only [nonAliasing, mulPtr, h1heap, cAlloc]; omega
    have hc_ne_add : nonAliasing pC addPtr := by
      simp only [nonAliasing, addPtr, cAlloc]; omega
    have hc_ne_mul : nonAliasing pC mulPtr := by
      simp only [nonAliasing, mulPtr, h1heap, cAlloc]; omega
    have hmul_cell : h2heap.cells mulPtr = some (.cAstBin .mul pA1 addPtr) :=
      cAlloc_read_new h1heap (.cAstBin .mul pA1 addPtr)
    have hadd_cell : h2heap.cells addPtr = some (.cAstBin .add pB pC) := by
      rw [cAlloc_read_old hadd_ne_mul]; exact cAlloc_read_new h (.cAstBin .add pB pC)
    have ha1_cell : h2heap.cells pA1 = some (.cAstConst a) := by
      rw [cAlloc_read_old ha1_ne_mul, cAlloc_read_old ha1_ne_add]; exact hpA1
    have hb_cell : h2heap.cells pB = some (.cAstConst b) := by
      rw [cAlloc_read_old hb_ne_mul, cAlloc_read_old hb_ne_add]; exact hpB
    have hc_cell : h2heap.cells pC = some (.cAstConst c) := by
      rw [cAlloc_read_old hc_ne_mul, cAlloc_read_old hc_ne_add]; exact hpC
    have hprod : i64Ok (a * (b + c)) := by rw [Int.mul_add]; exact hsum
    simp only [cEvalArith, cDeref, hmul_ne, hmul_cell, hadd_ne, hadd_cell,
               hpA1_ne, ha1_cell, hpB_ne, hb_cell, hpC_ne, hc_cell,
               hpAdd_ne, hpAdd, hpM1_ne, hpM1, hpM2_ne, hpM2, hpA2_ne, hpA2, hpA1, hpB, hpC,
               ↓reduceIte, ha, hb, hc]
    rw [cAdd64_ok hb hc hbc, cMul64_ok ha hb hab, cMul64_ok ha hc hac]
    dsimp only
    rw [cMul64_ok ha hbc hprod, cAdd64_ok hab hac hsum, Int.mul_add]
  · intro q hq
    have hq1 : nonAliasing q addPtr := by simp only [nonAliasing, addPtr, cAlloc]; omega
    have hq2 : nonAliasing q mulPtr := by simp only [nonAliasing, mulPtr, h1heap, cAlloc]; omega
    rw [cAlloc_read_old hq2, cAlloc_read_old hq1]

-- Theorem 2 (C11): opt-cancel soundness
-- Requires: 5 valid pointer derefs AND 3 signed int64_t overflow-freedom preconditions!
theorem c_opt_cancel_sound
    (h : CHeap) (fuel : Nat) (envPtr : Ptr)
    (pSub pAdd pX pY1 pY2 : Ptr) (x y : Int)
    (hpSub_ne : pSub ≠ NULL_PTR) (hpSub : h.cells pSub = some (.cAstBin .sub pAdd pY2))
    (hpAdd_ne : pAdd ≠ NULL_PTR) (hpAdd : h.cells pAdd = some (.cAstBin .add pX pY1))
    (hpX_ne : pX ≠ NULL_PTR) (hpX : h.cells pX = some (.cAstConst x))
    (hpY1_ne : pY1 ≠ NULL_PTR) (hpY1 : h.cells pY1 = some (.cAstConst y))
    (hpY2_ne : pY2 ≠ NULL_PTR) (hpY2 : h.cells pY2 = some (.cAstConst y))
    (hx : i64Ok x) (hy : i64Ok y) (hxy : i64Ok (x + y)) :
    ∃ p',
      cOptCancel h pSub = .ok p' ∧
      cEvalArith h (fuel + 3) p' envPtr = cEvalArith h (fuel + 3) pSub envPtr := by
  refine ⟨pX, ?_, ?_⟩
  · simp [cOptCancel, cDeref, cAstEqConst, hpSub_ne, hpSub, hpAdd_ne, hpAdd, hpY1_ne, hpY1, hpY2_ne, hpY2]
  · have hsub_ok : i64Ok ((x + y) - y) := by simpa using hx
    simp only [cEvalArith, cDeref, hpX_ne, hpX, hpSub_ne, hpSub, hpAdd_ne, hpAdd,
               hpY1_ne, hpY1, hpY2_ne, hpY2, ↓reduceIte, hx, hy]
    rw [cAdd64_ok hx hy hxy]
    dsimp only
    rw [cSub64_ok hxy hy hsub_ok]
    simp

-- Theorem 3 (C11): env lookup after update at same key + heap well-formedness & frame
theorem c_env_get_put_same
    (h : CHeap) (fuel : Nat) (envPtr : Ptr) (k : String) (v : Int)
    (hwf : HeapWellFormed h) :
    let (h', newPtr) := cEnvPut h envPtr k v
    cEnvGet h' (fuel + 1) newPtr k = .ok (some v) ∧
    HeapWellFormed h' ∧
    MemFrame h h' (fun q => q < h.nextAddr) := by
  have hne : h.nextAddr ≠ NULL_PTR := by rcases hwf with ⟨_, hpos, _⟩; omega
  refine ⟨?_, cAlloc_wf hwf, cAlloc_frame⟩
  simp [cEnvGet, cDeref, hne]

-- Theorem 4 (C11): env lookup after update at distinct key
-- Requires HeapWellFormed + ValidEnvChain + MemFrame proof to show old chain is uncorrupted!
theorem c_env_get_put_other
    (h : CHeap) (fuel : Nat) (envPtr : Ptr) (k1 k2 : String) (v : Int)
    (hwf : HeapWellFormed h)
    (hchain : ValidEnvChain h envPtr)
    (hne_k : k1 ≠ k2) :
    let (h', newPtr) := cEnvPut h envPtr k1 v
    cEnvGet h' (fuel + 1) newPtr k2 = cEnvGet h fuel envPtr k2 ∧
    MemFrame h h' (fun q => q < h.nextAddr) := by
  have hne_p : h.nextAddr ≠ NULL_PTR := by rcases hwf with ⟨_, hpos, _⟩; omega
  have hframe : MemFrame h (cEnvPut h envPtr k1 v).1 (fun q => q < h.nextAddr) := cAlloc_frame
  refine ⟨?_, hframe⟩
  change cEnvGet (cEnvPut h envPtr k1 v).1 (fuel + 1) h.nextAddr k2 = cEnvGet h fuel envPtr k2
  have hcell : (cEnvPut h envPtr k1 v).1.cells h.nextAddr = some (.cEnvNode k1 v envPtr) := by
    simp [cEnvPut, cAlloc]
  simp only [cEnvGet, cDeref, hne_p, ↓reduceIte, hcell, Ne.symm hne_k]
  exact cEnvGet_frame hframe hchain

-- Theorem 5 (C11): purity auditor rejects heap-allocated (defvar ...) cons cell
-- Requires valid non-null pointers for both cons cell and head symbol!
theorem c_pure_audit_rejects_defvar
    (h : CHeap) (fuel : Nat) (pForm pHead pRest : Ptr)
    (hpForm_ne : pForm ≠ NULL_PTR)
    (hpHead_ne : pHead ≠ NULL_PTR)
    (hpForm : h.cells pForm = some (.cCons pHead pRest))
    (hpHead : h.cells pHead = some (.cSym "defvar")) :
    cPureAuditExpr h (fuel + 1) pForm = .ok false := by
  simp [cPureAuditExpr, cDeref, hpForm_ne, hpHead_ne, hpForm, hpHead]

-- Theorem 6 (C11): purity auditor rejects heap-allocated (setq ...) cons cell
theorem c_pure_audit_rejects_setq
    (h : CHeap) (fuel : Nat) (pForm pHead pRest : Ptr)
    (hpForm_ne : pForm ≠ NULL_PTR)
    (hpHead_ne : pHead ≠ NULL_PTR)
    (hpForm : h.cells pForm = some (.cCons pHead pRest))
    (hpHead : h.cells pHead = some (.cSym "setq")) :
    cPureAuditExpr h (fuel + 1) pForm = .ok false := by
  simp [cPureAuditExpr, cDeref, hpForm_ne, hpHead_ne, hpForm, hpHead]

-- Theorem 7 (C11): heap-allocating pointer linked-list reversal accumulator
-- Requires HeapWellFormed + IsHeapList invariants + preserves MemFrame across all allocations!
theorem c_list_rev_acc_spec
    (xs acc : List Ptr) (extra : Nat) (h : CHeap) (xsPtr accPtr : Ptr)
    (hwf : HeapWellFormed h)
    (hxs : IsHeapList h xsPtr xs)
    (hacc : IsHeapList h accPtr acc) :
    ∃ h' resPtr,
      cListRevAcc h (xs.length + 1 + extra) xsPtr accPtr = .ok (h', resPtr) ∧
      IsHeapList h' resPtr (xs.reverse ++ acc) ∧
      HeapWellFormed h' ∧
      MemFrame h h' (fun q => q < h.nextAddr) := by
  induction xs generalizing acc h xsPtr accPtr with
  | nil =>
    cases hxs
    refine ⟨h, accPtr, ?_, ?_, hwf, fun _ _ => rfl⟩
    · have h0 : (([] : List Ptr).length + 1 + extra) = extra + 1 := by simp; omega
      rw [h0]
      simp [cListRevAcc]
    · simpa using hacc
  | cons hd tl ih =>
    cases hxs with
    | cons hne hlt hcell htl =>
      have hstep : (hd :: tl).length + 1 + extra = (tl.length + 1 + extra) + 1 := by
        simp; omega
      rw [hstep]
      let h1 := (cAlloc h (.cCons hd accPtr)).1
      let newAcc := (cAlloc h (.cCons hd accPtr)).2
      have hwf1 : HeapWellFormed h1 := cAlloc_wf hwf
      have hframe1 : MemFrame h h1 (fun q => q < h.nextAddr) := cAlloc_frame
      have hle1 : h.nextAddr ≤ h1.nextAddr := by simp only [h1, cAlloc]; omega
      have htl1 : IsHeapList h1 _ tl := isHeapList_frame hle1 hframe1 htl
      have hacc1_tail : IsHeapList h1 accPtr acc := isHeapList_frame hle1 hframe1 hacc
      have hnew_ne : newAcc ≠ NULL_PTR := cAlloc_nonnull hwf
      have hnew_lt : newAcc < h1.nextAddr := by simp only [newAcc, h1, cAlloc]; omega
      have hnew_cell : h1.cells newAcc = some (.cCons hd accPtr) := cAlloc_read_new h (.cCons hd accPtr)
      have hacc1 : IsHeapList h1 newAcc (hd :: acc) :=
        .cons hnew_ne hnew_lt hnew_cell hacc1_tail
      rcases ih (hd :: acc) h1 _ newAcc hwf1 htl1 hacc1 with ⟨h', resPtr, hrun, hlist', hwf', hframe2⟩
      refine ⟨h', resPtr, ?_, ?_, hwf', ?_⟩
      · simp only [cListRevAcc, hne, ↓reduceIte, cDeref, hcell]
        exact hrun
      · simpa [List.reverse_cons, List.append_assoc] using hlist'
      · intro q hq
        rw [hframe2 q (by omega), hframe1 q hq]

-- Certify axiom footprint for every C11 theorem (zero sorryAx, zero custom axioms)
#print axioms cAdd64_ok
#print axioms cSub64_ok
#print axioms cMul64_ok
#print axioms cAlloc_wf
#print axioms cAlloc_nonnull
#print axioms cAlloc_read_new
#print axioms cAlloc_read_old
#print axioms cAlloc_frame
#print axioms isHeapList_frame
#print axioms cEnvGet_frame
#print axioms c_opt_factor_sound
#print axioms c_opt_cancel_sound
#print axioms c_env_get_put_same
#print axioms c_env_get_put_other
#print axioms c_pure_audit_rejects_defvar
#print axioms c_pure_audit_rejects_setq
#print axioms c_list_rev_acc_spec

end CModelProofs
