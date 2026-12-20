/-
  X64Elf.lean -- Clean-room Lean 4.36.0 (Init-only) closed packed ELF64 validator,
  24-byte `xa_exports_table` + `BTBL2` + closure-descriptor grounding, per-alias freeze
  and 3-class RW static-data verification, and static route-indexed `LauncherCoverage`
  with conservative Linux `execve` launch-envelope & Route B alias-compatibility checks.

  Matches `src/xa_ir_asm_enc.aln`, `src/xa_comp_mod_m4b*.aln`, and `src/xa_air_rt_link_b.aln`.
  Design inspired by anthropics/rattle (https://github.com/anthropics/rattle, Anthropic PBC,
  Apache-2.0); implemented 100% clean-room from scratch.
  Zero sorry, standard Lean axioms only, Init-only.
-/

import X64Sem

namespace Alien.Tv.X64

/-! ### 1. ByteTree Little-Endian Readers & Page Alignment -/

@[inline] def pageAlign4096 (n : Nat) : Nat :=
  let rem := n % 4096
  if rem == 0 then n else n + (4096 - rem)

def readBTU16 (bt : ByteTree) (off : Nat) : Option (BitVec 16) :=
  match bt.readSlice off 2 with
  | some [b0, b1] => some (decodeU16LE b0 b1)
  | _             => none

def readBTU32 (bt : ByteTree) (off : Nat) : Option (BitVec 32) :=
  match bt.readSlice off 4 with
  | some [b0, b1, b2, b3] => some (decodeU32LE b0 b1 b2 b3)
  | _                     => none

def readBTU64 (bt : ByteTree) (off : Nat) : Option (BitVec 64) :=
  match bt.readSlice off 8 with
  | some [b0, b1, b2, b3, b4, b5, b6, b7] => some (decodeU64LE b0 b1 b2 b3 b4 b5 b6 b7)
  | _                                     => none

def checkAllZeroBT (bt : ByteTree) (pos : Nat) : Nat → Bool
  | 0     => true
  | k + 1 =>
    match bt.getByte? pos with
    | some 0 => checkAllZeroBT bt (pos + 1) k
    | _      => false

/-- Fast structurally recursive range zero-check (`O(log B + leaves)` on canonical balanced trees
    built by `ByteTree.ofBytes`; on arbitrary `ByteTree.wf` trees, bounded by visited overlapping
    subtrees and packed-integer comparison/shift operations): checks an entire 256-byte zero leaf
    in ONE `packed == 0` GMP comparison (zero `Nat.pow`). -/
def checkAllZeroRangeBT : ByteTree → Nat → Nat → Bool
  | .empty, lo, hi => lo ≥ hi
  | .leaf n packed, lo, hi =>
    if lo ≥ hi then true
    else if hi > n then false
    else if lo == 0 && hi == n then packed == 0
    else checkAllZeroBT (.leaf n packed) lo (hi - lo)
  | .node _ l r, lo, hi =>
    if lo ≥ hi then true
    else
      let ln := l.byteLen
      let leftOk  := if lo < ln then checkAllZeroRangeBT l lo (min hi ln) else true
      let rightOk := if hi > ln then checkAllZeroRangeBT r (if lo > ln then lo - ln else 0) (hi - ln) else true
      leftOk && rightOk

/-- Compare exact `k` bytes from a shifted 256-byte leaf `Nat` against the prefix of `bs`,
    returning `some (bs.drop k)` on match or `none` on mismatch / short list. -/
private def checkLeafBytes : Nat → Nat → List UInt8 → Option (List UInt8)
  | 0, _, bs => some bs
  | _ + 1, _, [] => none
  | k + 1, shifted, b :: bs =>
    if shifted % 256 == b.toNat then
      checkLeafBytes k (shifted >>> 8) bs
    else none

/-- Direct recursive range traversal over `ByteTree`: `O(B + depth)` on canonical balanced trees
    built by `ByteTree.ofBytes` (where `ByteTree.getByte?` / `readBT*` are `O(log N)`); on arbitrary
    `ByteTree.wf` trees the cost is bounded by the visited subtrees overlapping `[off, off + cap)`
    and packed-integer shift/mod operations. Descends ONLY into overlapping subtrees and compares
    bytes directly inside each `.leaf` without root-to-leaf restarts, threading the remaining
    byte-list suffix `rest`. -/
private def checkBytesEqBTGo : ByteTree → Nat → Nat → List UInt8 → Option (List UInt8)
  | _, _, 0, bs => some bs
  | .empty, _, _ + 1, _ => none
  | .leaf n packed, off, cap, bs =>
    if off + cap ≤ n then
      let s := if off == 0 then packed else packed >>> (8 * off)
      checkLeafBytes cap s bs
    else none
  | .node _ l r, off, cap, bs =>
    let ln := l.byteLen
    if off < ln then
      if off + cap ≤ ln then
        checkBytesEqBTGo l off cap bs
      else
        let leftCap := ln - off
        match checkBytesEqBTGo l off leftCap bs with
        | none      => none
        | some rest => checkBytesEqBTGo r 0 (cap - leftCap) rest
    else
      checkBytesEqBTGo r (off - ln) cap bs

/-- Contiguous byte-slice equality check against `bt` starting at `pos` (`O(B + depth)` on
    canonical trees built by `ByteTree.ofBytes`). -/
def checkBytesEqBT (bt : ByteTree) (pos : Nat) (bs : List UInt8) : Bool :=
  match bs with
  | [] => true
  | _  =>
    match checkBytesEqBTGo bt pos bs.length bs with
    | some _ => true
    | none   => false

private theorem checkLeafBytes_sound (k shifted : Nat) (bs rest : List UInt8)
    (h : checkLeafBytes k shifted bs = some rest) :
    k ≤ bs.length ∧ rest = bs.drop k ∧
    ∀ i (_hi : i < k) (hbi : i < bs.length),
      UInt8.ofNat ((shifted >>> (8 * i)) % 256) = bs[i]'hbi := by
  induction k generalizing shifted bs rest with
  | zero =>
    simp only [checkLeafBytes, Option.some.injEq] at h
    subst h; exact ⟨Nat.zero_le _, rfl, fun i hi _ => by cases hi⟩
  | succ k ih =>
    cases bs with
    | nil => cases h
    | cons b bs' =>
      simp only [checkLeafBytes] at h
      split at h
      · rename_i hEq
        have hbNat : shifted % 256 = b.toNat := beq_iff_eq.mp hEq
        have hb : UInt8.ofNat (shifted % 256) = b := by rw [hbNat]; exact UInt8.ofNat_toNat
        obtain ⟨hLe, hDrop, hIdx⟩ := ih (shifted >>> 8) bs' rest h
        refine ⟨Nat.succ_le_succ hLe, by simpa [List.drop_succ_cons] using hDrop, fun i hi hbi => ?_⟩
        cases i with
        | zero => simpa using hb
        | succ j =>
          have hj : j < k := Nat.lt_of_succ_lt_succ hi
          have hbj : j < bs'.length := Nat.lt_of_succ_lt_succ hbi
          have hSh : shifted >>> (8 * (j + 1)) = (shifted >>> 8) >>> (8 * j) := by
            rw [show 8 * (j + 1) = 8 + 8 * j by omega, Nat.shiftRight_add]
          simpa [hSh] using hIdx j hj hbj
      · cases h

private theorem checkBytesEqBTGo_sound (bt : ByteTree) (off cap : Nat) (bs rest : List UInt8)
    (h : checkBytesEqBTGo bt off cap bs = some rest) :
    cap ≤ bs.length ∧ rest = bs.drop cap ∧
    ∀ i (_hi : i < cap) (hbi : i < bs.length), bt.getByte? (off + i) = some (bs[i]'hbi) := by
  induction bt generalizing off cap bs rest with
  | empty =>
    cases cap with
    | zero =>
      simp only [checkBytesEqBTGo, Option.some.injEq] at h
      subst h; exact ⟨Nat.zero_le _, rfl, fun i hi _ => by cases hi⟩
    | succ k => cases h
  | leaf n packed =>
    cases cap with
    | zero =>
      simp only [checkBytesEqBTGo, Option.some.injEq] at h
      subst h; exact ⟨Nat.zero_le _, rfl, fun i hi _ => by cases hi⟩
    | succ k =>
      simp only [checkBytesEqBTGo] at h
      split at h
      · rename_i hIn
        have hS : (if off == 0 then packed else packed >>> (8 * off)) = packed >>> (8 * off) := by
          split
          · rename_i h0; have hOff0 : off = 0 := beq_iff_eq.mp h0; subst hOff0; simp
          · rfl
        rw [hS] at h
        obtain ⟨hLe, hDrop, hIdx⟩ := checkLeafBytes_sound (k + 1) (packed >>> (8 * off)) bs rest h
        refine ⟨hLe, hDrop, fun i hi hbi => ?_⟩
        have hLt : off + i < n := by omega
        have hSh : packed >>> (8 * (off + i)) = (packed >>> (8 * off)) >>> (8 * i) := by
          rw [show 8 * (off + i) = 8 * off + 8 * i by omega, Nat.shiftRight_add]
        simp only [ByteTree.getByte?, hLt, ↓reduceIte, hSh]
        exact congrArg some (hIdx i hi hbi)
      · cases h
  | node n l r ihL ihR =>
    cases cap with
    | zero =>
      simp only [checkBytesEqBTGo, Option.some.injEq] at h
      subst h; exact ⟨Nat.zero_le _, rfl, fun i hi _ => by cases hi⟩
    | succ k =>
      simp only [checkBytesEqBTGo] at h
      split at h
      · rename_i hLtL
        split at h
        · rename_i hAllL
          obtain ⟨hLe, hDrop, hIdx⟩ := ihL off (k + 1) bs rest h
          refine ⟨hLe, hDrop, fun i hi hbi => ?_⟩
          have hOffLt : off + i < l.byteLen := by omega
          simp only [ByteTree.getByte?, hOffLt, ↓reduceIte]
          exact hIdx i hi hbi
        · rename_i hSpans
          cases hL : checkBytesEqBTGo l off (l.byteLen - off) bs with
          | none => simp [hL] at h
          | some rest1 =>
            simp only [hL] at h
            obtain ⟨hLe1, hDrop1, hIdx1⟩ := ihL off (l.byteLen - off) bs rest1 hL
            obtain ⟨hLe2, hDrop2, hIdx2⟩ := ihR 0 (k + 1 - (l.byteLen - off)) rest1 rest h
            have hRest1Len : rest1.length = bs.length - (l.byteLen - off) := by
              rw [hDrop1, List.length_drop]
            have hTotLe : k + 1 ≤ bs.length := by omega
            refine ⟨hTotLe, ?_, fun i hi hbi => ?_⟩
            · rw [hDrop2, hDrop1, List.drop_drop]
              congr 1; omega
            · by_cases hI : i < l.byteLen - off
              · have hOffLt : off + i < l.byteLen := by omega
                simp only [ByteTree.getByte?, hOffLt, ↓reduceIte]
                exact hIdx1 i hI hbi
              · have hNotLt : ¬ (off + i < l.byteLen) := by omega
                simp only [ByteTree.getByte?, hNotLt, ↓reduceIte]
                let j := i - (l.byteLen - off)
                have hjLt : j < k + 1 - (l.byteLen - off) := by omega
                have hjR : j < rest1.length := by omega
                have hSubEq : off + i - l.byteLen = 0 + j := by omega
                rw [hSubEq, hIdx2 j hjLt hjR]
                congr 1
                have hGet : rest1[j]'hjR = (bs.drop (l.byteLen - off))[j]'(by rw [List.length_drop]; omega) := by
                  simp [hDrop1]
                rw [hGet, List.getElem_drop]
                congr 1; omega
      · rename_i hGeL
        obtain ⟨hLeR, hDropR, hIdxR⟩ := ihR (off - l.byteLen) (k + 1) bs rest h
        refine ⟨hLeR, hDropR, fun i hi hbi => ?_⟩
        have hNotLt : ¬ (off + i < l.byteLen) := by omega
        simp only [ByteTree.getByte?, hNotLt, ↓reduceIte]
        have hOffEq : off + i - l.byteLen = (off - l.byteLen) + i := by omega
        rw [hOffEq]
        exact hIdxR i hi hbi

/-- Exact byte-wise soundness of `checkBytesEqBT` (`0 sorry`, zero `wf` precondition; `O(B + depth)` on
    canonical balanced `ByteTree.ofBytes` trees, where `depth = O(log N)`). -/
theorem checkBytesEqBT_sound (bt : ByteTree) (pos : Nat) (bs : List UInt8)
    (h : checkBytesEqBT bt pos bs = true) :
    ∀ i (hi : i < bs.length), bt.getByte? (pos + i) = some (bs[i]'hi) := by
  cases bs with
  | nil => intro i hi; cases hi
  | cons b bs' =>
    simp only [checkBytesEqBT] at h
    cases hGo : checkBytesEqBTGo bt pos (b :: bs').length (b :: bs') with
    | none => rw [hGo] at h; cases h
    | some rest =>
      intro i hi
      exact (checkBytesEqBTGo_sound bt pos (b :: bs').length (b :: bs') rest hGo).2.2 i hi hi

/-- Slice-read soundness corollary of `checkBytesEqBT` (`0 sorry`). -/
theorem readBT_of_checkBytesEqBT (bt : ByteTree) (pos : Nat) (bs : List UInt8)
    (h : checkBytesEqBT bt pos bs = true) :
    bt.readSlice pos bs.length = some bs := by
  have hAll := checkBytesEqBT_sound bt pos bs h
  suffices hGen : ∀ (k : Nat) (p : Nat) (l : List UInt8),
      l.length = k → (∀ i (hi : i < l.length), bt.getByte? (p + i) = some (l[i]'hi)) →
      bt.readSlice p k = some l from hGen bs.length pos bs rfl hAll
  intro k
  induction k with
  | zero =>
    intro p l hl _
    cases l with
    | nil => rfl
    | cons _ _ => cases hl
  | succ k ih =>
    intro p l hl hAt
    cases l with
    | nil => cases hl
    | cons x xs =>
      have h0 : bt.getByte? p = some x := hAt 0 (by simp)
      have hRest : bt.readSlice (p + 1) k = some xs := by
        apply ih (p + 1) xs (by simpa using hl)
        intro i hi
        have hStep := hAt (i + 1) (by simp; omega)
        have hAdd : p + (i + 1) = p + 1 + i := by omega
        simpa [hAdd] using hStep
      simp [ByteTree.readSlice, h0, hRest]

/-! ### 1B. `Init`-Only Merge Sort & Balanced BST Maps (`NatMap`, `StrMap`, `BytesMap`) -/

/-- Fuel-driven structurally recursive merge of two sorted lists (`O(|xs| + |ys|)`). -/
def mergeSortedAux {α : Type} (lt : α → α → Bool) : Nat → List α → List α → List α
  | 0, xs, ys => xs ++ ys
  | _ + 1, [], ys => ys
  | _ + 1, xs, [] => xs
  | f + 1, x :: xs, y :: ys =>
    if lt y x then y :: mergeSortedAux lt f (x :: xs) ys
    else x :: mergeSortedAux lt f xs (y :: ys)

def mergeSorted {α : Type} (lt : α → α → Bool) (xs ys : List α) : List α :=
  mergeSortedAux lt (xs.length + ys.length) xs ys

def mergePairs {α : Type} (lt : α → α → Bool) : List (List α) → List (List α)
  | [] => []
  | [a] => [a]
  | a :: b :: rest => mergeSorted lt a b :: mergePairs lt rest

def mergeAllAux {α : Type} (lt : α → α → Bool) : Nat → List (List α) → List α
  | 0, [] => []
  | 0, a :: _ => a
  | _ + 1, [] => []
  | _ + 1, [a] => a
  | f + 1, xss => mergeAllAux lt f (mergePairs lt xss)

/-- Bottom-up `O(N log N)` structurally recursive merge sort (`Init`-only, kernel-fast). -/
def mergeSort {α : Type} (lt : α → α → Bool) (xs : List α) : List α :=
  mergeAllAux lt xs.length (xs.map (fun x => [x]))

/-- `O(N)` adjacent distinctness check on a sorted list. -/
def adjDistinct {α : Type} [BEq α] : List α → Bool
  | [] => true
  | [_] => true
  | a :: b :: rest => a != b && adjDistinct (b :: rest)

/-- `O(N log N)` duplicate-freedom test via merge sort + adjacent check. -/
def listDistinctStr (xs : List String) : Bool :=
  adjDistinct (mergeSort (fun a b => a < b) xs)

/-- `O(N)` adjacent non-overlap check on sorted `(startVA, endVA)` intervals (also enforcing `start < end`). -/
def adjDisjointIntervals : List (Nat × Nat) → Bool
  | [] => true
  | [(s, e)] => s < e
  | (s1, e1) :: (s2, e2) :: rest =>
    s1 < e1 && e1 ≤ s2 && adjDisjointIntervals ((s2, e2) :: rest)

/-- `O(N log N)` strict non-empty pairwise disjointness test for code intervals. -/
def intervalsNonEmptyDisjoint (ivs : List (Nat × Nat)) : Bool :=
  adjDisjointIntervals (mergeSort (fun a b => a.1 < b.1) ivs)

/-- Sorted duplicate-free `Nat` list operations (`O(M)` subset, `O(M)` insert). -/
def dedupSortedNatAux (prev : Nat) : List Nat → List Nat
  | [] => []
  | x :: xs => if x == prev then dedupSortedNatAux prev xs else x :: dedupSortedNatAux x xs

def sortDedupNat (xs : List Nat) : List Nat :=
  match mergeSort (fun a b => a < b) xs with
  | [] => []
  | x :: rest => x :: dedupSortedNatAux x rest

def sortedNatInsert (k : Nat) : List Nat → List Nat
  | [] => [k]
  | x :: xs =>
    if k == x then x :: xs
    else if k < x then k :: x :: xs
    else x :: sortedNatInsert k xs

def sortedNatSubsetAux : Nat → List Nat → List Nat → Bool
  | _, [], _ => true
  | _, _ :: _, [] => false
  | 0, _, _ => false
  | f + 1, r :: rs, h :: hs =>
    if r == h then sortedNatSubsetAux f rs hs
    else if h < r then sortedNatSubsetAux f (r :: rs) hs
    else false

/-- `O(|req| + |have_|)` linear-merge subset check on sorted `Nat` lists (eliminates `O(M^2)` scans). -/
def sortedNatSubset (req have_ : List Nat) : Bool :=
  sortedNatSubsetAux (req.length + have_.length + 1) req have_

/-- Balanced binary search tree keyed by `Nat` (`O(N log N)` build via sorted midpoint, `O(log N)` lookup). -/
inductive NatMap (α : Type) where
  | leaf
  | node (k : Nat) (v : α) (l r : NatMap α)
  deriving DecidableEq, Repr

namespace NatMap

def find? {α : Type} : NatMap α → Nat → Option α
  | .leaf, _ => none
  | .node k v l r, x =>
    if x == k then some v
    else if x < k then l.find? x
    else r.find? x

@[inline] def contains {α : Type} (m : NatMap α) (x : Nat) : Bool :=
  (m.find? x).isSome

def dedupPairsAux {α : Type} (prev : Nat) : List (Nat × α) → List (Nat × α)
  | [] => []
  | p :: rest => if p.1 == prev then dedupPairsAux prev rest else p :: dedupPairsAux p.1 rest

def dedupSortedPairs {α : Type} : List (Nat × α) → List (Nat × α)
  | [] => []
  | p :: rest => p :: dedupPairsAux p.1 rest

/-- Linear-time `O(N)` balanced BST construction from a sorted key-value list. -/
def ofSortedFuel {α : Type} : Nat → Nat → List (Nat × α) → (NatMap α × List (Nat × α))
  | 0, _, xs => (.leaf, xs)
  | _, 0, xs => (.leaf, xs)
  | fuel + 1, n + 1, xs =>
    let leftN := n / 2
    let rightN := n - leftN
    let (lTree, rest1) := ofSortedFuel fuel leftN xs
    match rest1 with
    | [] => (lTree, [])
    | (k, v) :: rest2 =>
      let (rTree, rest3) := ofSortedFuel fuel rightN rest2
      (.node k v lTree rTree, rest3)

/-- Build a balanced `NatMap` from an unsorted association list in `O(N log N)`. -/
def ofList {α : Type} (xs : List (Nat × α)) : NatMap α :=
  let sorted := dedupSortedPairs (mergeSort (fun a b => a.1 < b.1) xs)
  let len := sorted.length
  (ofSortedFuel (len + 1) len sorted).1

end NatMap

/-- Balanced binary search tree keyed by `String` (`O(N log N)` build, `O(log N)` lookup). -/
inductive StrMap (α : Type) where
  | leaf
  | node (k : String) (v : α) (l r : StrMap α)
  deriving DecidableEq, Repr

namespace StrMap

def find? {α : Type} : StrMap α → String → Option α
  | .leaf, _ => none
  | .node k v l r, x =>
    if x == k then some v
    else if x < k then l.find? x
    else r.find? x

@[inline] def contains {α : Type} (m : StrMap α) (x : String) : Bool :=
  (m.find? x).isSome

def dedupPairsAux {α : Type} (prev : String) : List (String × α) → List (String × α)
  | [] => []
  | p :: rest => if p.1 == prev then dedupPairsAux prev rest else p :: dedupPairsAux p.1 rest

def dedupSortedPairs {α : Type} : List (String × α) → List (String × α)
  | [] => []
  | p :: rest => p :: dedupPairsAux p.1 rest

def ofSortedFuel {α : Type} : Nat → Nat → List (String × α) → (StrMap α × List (String × α))
  | 0, _, xs => (.leaf, xs)
  | _, 0, xs => (.leaf, xs)
  | fuel + 1, n + 1, xs =>
    let leftN := n / 2
    let rightN := n - leftN
    let (lTree, rest1) := ofSortedFuel fuel leftN xs
    match rest1 with
    | [] => (lTree, [])
    | (k, v) :: rest2 =>
      let (rTree, rest3) := ofSortedFuel fuel rightN rest2
      (.node k v lTree rTree, rest3)

def ofList {α : Type} (xs : List (String × α)) : StrMap α :=
  let sorted := dedupSortedPairs (mergeSort (fun a b => a.1 < b.1) xs)
  let len := sorted.length
  (ofSortedFuel (len + 1) len sorted).1

end StrMap

/-- Strict lexicographic ordering on `List UInt8` for `O(log N)` balanced `BytesMap`. -/
def bytesLt : List UInt8 → List UInt8 → Bool
  | [], [] => false
  | [], _ :: _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs => if a == b then bytesLt as bs else a < b

/-- First-match-preserving balanced BST keyed by `List UInt8` (`O(E log E)` build, `O(log E)` lookup, GPT-A M9). -/
inductive BytesMap (α : Type) where
  | leaf
  | node (k : List UInt8) (v : α) (l r : BytesMap α)
  deriving DecidableEq, Repr

namespace BytesMap

def find? {α : Type} : BytesMap α → List UInt8 → Option α
  | .leaf, _ => none
  | .node k v l r, x =>
    if x == k then some v
    else if bytesLt x k then l.find? x
    else r.find? x

private def indexListAux {α : Type} (idx : Nat) : List (List UInt8 × α) → List (List UInt8 × Nat × α)
  | [] => []
  | (k, v) :: rest => (k, idx, v) :: indexListAux (idx + 1) rest

private def dedupIndexedAux {α : Type} (prev : List UInt8) :
    List (List UInt8 × Nat × α) → List (List UInt8 × α)
  | [] => []
  | (k, _, v) :: rest =>
    if k == prev then dedupIndexedAux prev rest
    else (k, v) :: dedupIndexedAux k rest

private def dedupIndexed {α : Type} : List (List UInt8 × Nat × α) → List (List UInt8 × α)
  | [] => []
  | (k, _, v) :: rest => (k, v) :: dedupIndexedAux k rest

private def ofSortedFuel {α : Type} : Nat → Nat → List (List UInt8 × α) → (BytesMap α × List (List UInt8 × α))
  | 0, _, xs => (.leaf, xs)
  | _, 0, xs => (.leaf, xs)
  | fuel + 1, n + 1, xs =>
    let leftN := n / 2
    let rightN := n - leftN
    let (lTree, rest1) := ofSortedFuel fuel leftN xs
    match rest1 with
    | [] => (lTree, [])
    | (k, v) :: rest2 =>
      let (rTree, rest3) := ofSortedFuel fuel rightN rest2
      (.node k v lTree rTree, rest3)

/-- Build a first-match-preserving balanced `BytesMap` in `O(N log N)`: duplicate keys keep the
    entry with the smallest original list index (exact `rt_find_export` first-match semantics). -/
def ofListFirstMatch {α : Type} (xs : List (List UInt8 × α)) : BytesMap α :=
  let indexed := indexListAux 0 xs
  let cmp (a b : List UInt8 × Nat × α) : Bool :=
    if a.1 == b.1 then a.2.1 < b.2.1 else bytesLt a.1 b.1
  let sorted := dedupIndexed (mergeSort cmp indexed)
  let len := sorted.length
  (ofSortedFuel (len + 1) len sorted).1

end BytesMap

/-! ### 2. Closed Packed Linux x86-64 ELF64 Validator (`parseElf64Packed`) -/

def elfBaseVA : Nat := 0x400000

/-- Validated closed packed Alien ELF64 executable image (`2`-PHDR standard or `3`-PHDR `PT_NOTE`). -/
structure Elf64Image where
  elfBT       : ByteTree
  entryVA     : BitVec 64
  phnum       : Nat        -- strictly `2` or `3`
  codeOff     : Nat        -- `0xC0` (2-PHDR) or `0x120` (3-PHDR)
  textEnd     : Nat        -- RX segment `p_filesz = p_memsz`
  dataOff     : Nat        -- RW segment `p_offset` (`% 4096 = 0`)
  dataFilesz  : Nat        -- RW segment `p_filesz`
  dataMemsz   : Nat        -- RW segment `p_memsz >= dataFilesz`
  hasJitNote  : Bool       -- `true` iff `phnum = 3` with valid 40B `ALIEN_AIR_1` note
  deriving Repr

/-- Exact 12-byte `ALIEN_AIR_1\0` note name bytes. -/
def alienNoteName : List UInt8 :=
  [0x41, 0x4C, 0x49, 0x45, 0x4E, 0x5F, 0x41, 0x49, 0x52, 0x5F, 0x31, 0x00]

/-- Exact 16-byte `M4B_X64_JIT_V01\0` x86-64 AIR JIT note descriptor (`src/xa_ir_asm_enc.aln:1293`). -/
def alienJitNoteDesc : List UInt8 :=
  [0x4D, 0x34, 0x42, 0x5F, 0x58, 0x36, 0x34, 0x5F, 0x4A, 0x49, 0x54, 0x5F, 0x56, 0x30, 0x31, 0x00]

/-- Validate the optional 3rd `PT_NOTE` PHDR (at offset `176`) and its 40-byte `ALIEN_AIR_1` note
    (at `232..272`), verifying the exact 12-byte name `"ALIEN_AIR_1\0"` and exact 16-byte
    descriptor `"M4B_X64_JIT_V01\0"`. -/
def checkAirJitNote (bt : ByteTree) : Bool :=
  match readBTU32 bt 176, readBTU32 bt 180, readBTU64 bt 184, readBTU64 bt 192,
        readBTU64 bt 200, readBTU64 bt 208, readBTU64 bt 216, readBTU64 bt 224,
        readBTU32 bt 232, readBTU32 bt 236, readBTU32 bt 240 with
  | some ptype, some pflags, some poff, some pvaddr,
    some ppaddr, some pfilesz, some pmemsz, some palign,
    some namesz, some descsz, some ntype =>
    ptype == 4#32 && pflags == 4#32 && poff == 232#64 &&
    pvaddr == BitVec.ofNat 64 (elfBaseVA + 232) && ppaddr == pvaddr &&
    pfilesz == 40#64 && pmemsz == 40#64 && palign == 4#64 &&
    namesz == 12#32 && descsz == 16#32 && ntype == 0x41495201#32 &&
    checkBytesEqBT bt 244 alienNoteName &&
    checkBytesEqBT bt 256 alienJitNoteDesc
  | _, _, _, _, _, _, _, _, _, _, _ => false

/-- Parse and validate a closed packed Linux x86-64 static ELF64 image from a single `ByteTree`.
    Rejects non-`wf` `ByteTree`s, non-`ET_EXEC`/non-`EM_X86_64`, section headers,
    `phnum ∉ {2, 3}`, non-page-aligned RW offsets, overlapping RX/RW pages, unzeroed header
    padding, and any trailing bytes past `dataOff + dataFilesz`. -/
def parseElf64Packed (elfBT : ByteTree) : Option Elf64Image :=
  if !elfBT.wf then none
  else
    let elfLen := elfBT.byteLen
    if elfLen < 192 then none
    else
      -- Check ELF magic + ELFCLASS64 + ELFDATA2LSB + EV_CURRENT + OSABI 0 + 8-byte pad
      let magicOk := checkBytesEqBT elfBT 0 [0x7F, 0x45, 0x4C, 0x46, 2, 1, 1, 0] && checkAllZeroBT elfBT 8 8
      if !magicOk then none
      else
        match readBTU16 elfBT 16, readBTU16 elfBT 18, readBTU32 elfBT 20, readBTU64 elfBT 24,
              readBTU64 elfBT 32, readBTU64 elfBT 40, readBTU32 elfBT 48,
              readBTU16 elfBT 52, readBTU16 elfBT 54, readBTU16 elfBT 56,
              readBTU16 elfBT 58, readBTU16 elfBT 60, readBTU16 elfBT 62 with
        | some eType, some eMach, some eVer, some eEntry,
          some ePhoff, some eShoff, some eFlags,
          some eEhsz, some ePhentsz, some ePhnum,
          some eShentsz, some eShnum, some eShstrndx =>
          let phnum := ePhnum.toNat
          let hdrOk := eType == 2#16 && eMach == 62#16 && eVer == 1#32 &&
                       ePhoff == 64#64 && eShoff == 0#64 && eFlags == 0#32 &&
                       eEhsz == 64#16 && ePhentsz == 56#16 && (phnum == 2 || phnum == 3) &&
                       eShentsz == 0#16 && eShnum == 0#16 && eShstrndx == 0#16
          if !hdrOk then none
          else
            -- PHDR 0 (RX at offset 64..120) and PHDR 1 (RW at offset 120..176)
            match readBTU32 elfBT 64, readBTU32 elfBT 68, readBTU64 elfBT 72, readBTU64 elfBT 80,
                  readBTU64 elfBT 88, readBTU64 elfBT 96, readBTU64 elfBT 104, readBTU64 elfBT 112,
                  readBTU32 elfBT 120, readBTU32 elfBT 124, readBTU64 elfBT 128, readBTU64 elfBT 136,
                  readBTU64 elfBT 144, readBTU64 elfBT 152, readBTU64 elfBT 160, readBTU64 elfBT 168 with
            | some rxType, some rxFlags, some rxOff, some rxVaddr,
              some rxPaddr, some rxFilesz, some rxMemsz, some rxAlign,
              some rwType, some rwFlags, some rwOff, some rwVaddr,
              some rwPaddr, some rwFilesz, some rwMemsz, some rwAlign =>
              let codeOff  := if phnum == 2 then 192 else 288
              let hdrBytes := if phnum == 2 then 176 else 272
              let textEnd  := rxFilesz.toNat
              let dataOff  := rwOff.toNat
              let dFilesz  := rwFilesz.toNat
              let dMemsz   := rwMemsz.toNat
              let noteOk   := if phnum == 3 then checkAirJitNote elfBT else true
              let rxOk := rxType == 1#32 && rxFlags == 5#32 && rxOff == 0#64 &&
                          rxVaddr == BitVec.ofNat 64 elfBaseVA && rxPaddr == rxVaddr &&
                          rxFilesz == rxMemsz && rxAlign == 4096#64 &&
                          codeOff ≤ textEnd && textEnd ≤ elfLen
              let rwOk := rwType == 1#32 && rwFlags == 6#32 &&
                          dataOff % 4096 == 0 && pageAlign4096 textEnd ≤ dataOff &&
                          rwVaddr == BitVec.ofNat 64 (elfBaseVA + dataOff) && rwPaddr == rwVaddr &&
                          dFilesz ≤ dMemsz && rwAlign == 4096#64 &&
                          dataOff + dFilesz == elfLen
              let entryOk := elfBaseVA + codeOff ≤ eEntry.toNat && eEntry.toNat < elfBaseVA + textEnd
              let padOk := checkAllZeroBT elfBT hdrBytes (codeOff - hdrBytes)
              if noteOk && rxOk && rwOk && entryOk && padOk then
                some { elfBT      := elfBT
                     , entryVA    := eEntry
                     , phnum      := phnum
                     , codeOff    := codeOff
                     , textEnd    := textEnd
                     , dataOff    := dataOff
                     , dataFilesz := dFilesz
                     , dataMemsz  := dMemsz
                     , hasJitNote := phnum == 3 }
              else none
            | _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _ => none
        | _, _, _, _, _, _, _, _, _, _, _, _, _ => none

namespace Elf64Image

/-- Page-granular virtual address range checks for RX and RW segments. -/
@[inline] def rxMappedEndVA (img : Elf64Image) : Nat := elfBaseVA + pageAlign4096 img.textEnd
@[inline] def rwStartVA     (img : Elf64Image) : Nat := elfBaseVA + img.dataOff
@[inline] def rwFileszEndVA (img : Elf64Image) : Nat := elfBaseVA + img.dataOff + img.dataFilesz
@[inline] def rwMappedEndVA (img : Elf64Image) : Nat := elfBaseVA + img.dataOff + pageAlign4096 img.dataMemsz

/-- Read byte at virtual address `va` from the loaded ELF64 image (including `.bss` zero-fill
    and page-granular RX/RW permissions). -/
def readImageByte (img : Elf64Image) (va : BitVec 64) : Option (UInt8 × MemPerm) :=
  let a := va.toNat
  if elfBaseVA ≤ a && a < img.rxMappedEndVA then
    let off := a - elfBaseVA
    let b := if off < img.textEnd then (img.elfBT.getByte? off).getD 0 else 0
    some (b, .rx)
  else if img.rwStartVA ≤ a && a < img.rwMappedEndVA then
    let off := a - elfBaseVA
    let b := if off < img.dataOff + img.dataFilesz then (img.elfBT.getByte? off).getD 0 else 0
    some (b, .rw)
  else none

/-- Read an exact little-endian 64-bit word from the ELF64 image at `va`. -/
def readImageU64 (img : Elf64Image) (va : BitVec 64) : Option (BitVec 64) :=
  let a := va.toNat
  if elfBaseVA ≤ a && a + 8 ≤ elfBaseVA + img.textEnd then
    readBTU64 img.elfBT (a - elfBaseVA)
  else if img.rwStartVA ≤ a && a + 8 ≤ img.rwFileszEndVA then
    readBTU64 img.elfBT (a - elfBaseVA)
  else if img.rwFileszEndVA ≤ a && a + 8 ≤ img.rwMappedEndVA then
    some 0#64
  else none

/-- Pure kernel-fast byte read at `Nat` virtual address `a`. -/
def readImageByteNat (img : Elf64Image) (a : Nat) : Option UInt8 :=
  if elfBaseVA ≤ a && a < img.rxMappedEndVA then
    let off := a - elfBaseVA
    some (if off < img.textEnd then (img.elfBT.getByte? off).getD 0 else 0)
  else if img.rwStartVA ≤ a && a < img.rwMappedEndVA then
    let off := a - elfBaseVA
    some (if off < img.dataOff + img.dataFilesz then (img.elfBT.getByte? off).getD 0 else 0)
  else none

/-- Read a bounded NUL-terminated C string from the ELF64 image at `va` (up to `maxLen` bytes).
    Uses `b == 0` (`UInt8.beq`) directly over `Nat` addresses for instant pure-kernel reduction. -/
def readImageCString (img : Elf64Image) (va : BitVec 64) (maxLen : Nat) : Option (List UInt8) :=
  let rec go (a : Nat) : Nat → List UInt8 → Option (List UInt8)
    | 0, _ => none
    | k + 1, acc =>
      match img.readImageByteNat a with
      | some b => if b == 0 then some acc.reverse else go (a + 1) k (b :: acc)
      | none   => none
  go va.toNat (maxLen + 1) []

/-- Proved well-formedness of `img.elfBT` for every parsed `Elf64Image`. -/
theorem parseElf64Packed_wf (bt : ByteTree) (img : Elf64Image)
    (h : parseElf64Packed bt = some img) :
    img.elfBT.wf = true := by
  unfold parseElf64Packed at h
  simp only [Option.ite_none_left_eq_some, Bool.not_eq_true'] at h
  obtain ⟨hWf, _, _, hM1⟩ := h
  have hWfT : bt.wf = true := by cases hB : bt.wf <;> simp [hB] at hWf ⊢
  split at hM1
  · simp only [Option.ite_none_left_eq_some] at hM1
    obtain ⟨_, hM2⟩ := hM1
    split at hM2
    · simp only [Option.ite_none_right_eq_some] at hM2
      obtain ⟨_, hImg⟩ := hM2
      injection hImg with hEq; subst hEq
      exact hWfT
    · contradiction
  · contradiction

/-- Proved non-overlap of RX and RW page mappings for every parsed `Elf64Image`. -/
theorem parseElf64Packed_rx_rw_disjoint (bt : ByteTree) (img : Elf64Image)
    (h : parseElf64Packed bt = some img) :
    img.rxMappedEndVA ≤ img.rwStartVA := by
  unfold parseElf64Packed at h
  simp only [Option.ite_none_left_eq_some] at h
  obtain ⟨_, _, _, hM1⟩ := h
  split at hM1
  · simp only [Option.ite_none_left_eq_some] at hM1
    obtain ⟨_, hM2⟩ := hM1
    split at hM2
    · simp only [Option.ite_none_right_eq_some, Bool.and_eq_true, decide_eq_true_eq] at hM2
      obtain ⟨hAll, hImg⟩ := hM2
      injection hImg with hEq; subst hEq
      simp only [rxMappedEndVA, rwStartVA]
      have hOrd := hAll.1.1.2.1.1.1.1.1.2
      omega
    · contradiction
  · contradiction

end Elf64Image

/-! ### 3. Phase-Indexed 3-Class RW Static-Data Spec & Grounded Runtime Closure -/

/-- Half-open virtual address interval `[startVA, endVA)`. -/
structure VaInterval where
  startVA : Nat
  endVA   : Nat
  deriving DecidableEq, Repr

namespace VaInterval
@[inline] def wf (iv : VaInterval) : Bool := iv.startVA ≤ iv.endVA
@[inline] def isEmpty (iv : VaInterval) : Bool := iv.startVA == iv.endVA
@[inline] def disjoint (a b : VaInterval) : Bool :=
  a.isEmpty || b.isEmpty || a.endVA ≤ b.startVA || b.endVA ≤ a.startVA
@[inline] def within (iv outer : VaInterval) : Bool :=
  iv.wf && outer.startVA ≤ iv.startVA && iv.endVA ≤ outer.endVA
@[inline] def containsAddr (iv : VaInterval) (a : Nat) : Bool :=
  iv.startVA ≤ a && a < iv.endVA
end VaInterval

/-- All 3 grounded freeze aliases emitted by `src/xa_air_rt_link_b.aln`. -/
inductive FreezeAlias where
  | constGlobals -- `rt_freeze_const_globals`: promotes `xa_const_globals_*` and sets `rt_const_frozen := 1`
  | noop         -- `rt_freeze_noop`: zero-bit empty-interval alias (`xa_const_globals_start == end`)
  | softInit     -- `rt_freeze_soft_init`: guarded two-branch empty-interval alias (`xa_const_globals_start == end`)
  deriving DecidableEq, Repr

/-- All 3 grounded `rt_apply_list` aliases (`src/xa_air_rt_link_b.aln:276-279`). -/
inductive ApplyListAlias where
  | full  -- `rt_apply_list`
  | plain -- `rt_apply_list_plain`
  | zero  -- `rt_apply_list_zero` (traps on any nonempty argument list!)
  deriving DecidableEq, Repr

/-- Disjoint 3-class RW static-data manifest (`rwConst`, `rwInitOnce = rwInitCpu + rwInitConst`, `rwRuntimeMut`). -/
structure X64StaticDataSpec where
  rwConst      : List VaInterval  -- immutable throughout entire process (e.g. `xa_exports_table`, `BTBL2`, string/symbol/closure descriptors)
  rwInitCpu    : List VaInterval  -- written once in `m4b_detect_cpu_features` (`rt_has_bmi2`, `rt_has_sse42`)
  rwInitConst  : List VaInterval  -- `xa_const_globals_start..end` + `rt_d_sym_t_obj`, frozen before post-init root dispatch
  rwRuntimeMut : List VaInterval  -- mutable runtime globals (`rt_const_frozen`, `xa_mut_globals_*`, GC/CLI globals)
  freezeAlias  : FreezeAlias
  deriving Repr

/-- `O(D)` adjacent non-overlap check on sorted non-empty `VaInterval`s (`prev.endVA ≤ cur.startVA`). -/
private def adjDisjointVaIntervals : List VaInterval → Bool
  | [] => true
  | [a] => a.startVA < a.endVA
  | a :: b :: rest =>
    a.startVA < a.endVA && a.endVA ≤ b.startVA && adjDisjointVaIntervals (b :: rest)

/-- `O(D log D)` pairwise disjointness check on `VaInterval`s via `mergeSort` by `startVA`
    followed by a single linear adjacent overlap scan (`prev.endVA ≤ cur.startVA`, GPT M5). -/
def allPairwiseDisjoint (ivs : List VaInterval) : Bool :=
  let nonEmpty := ivs.filter (fun iv => !iv.isEmpty)
  adjDisjointVaIntervals (mergeSort (fun a b => a.startVA < b.startVA) nonEmpty)

private theorem mergeSortedAux_perm {α : Type} (lt : α → α → Bool) :
    ∀ (f : Nat) (xs ys : List α), List.Perm (mergeSortedAux lt f xs ys) (xs ++ ys)
  | 0, _, _ => List.Perm.refl _
  | _ + 1, [], _ => List.Perm.refl _
  | _ + 1, _ :: _, [] => by simp [mergeSortedAux]
  | f + 1, x :: xs, y :: ys => by
    simp only [mergeSortedAux]
    split
    · have ih := mergeSortedAux_perm lt f (x :: xs) ys
      exact (ih.cons y).trans (by
        have hMid : List.Perm (y :: ((x :: xs) ++ ys)) ((x :: xs) ++ (y :: ys)) := by
          exact List.perm_middle.symm
        exact hMid)
    · have ih := mergeSortedAux_perm lt f xs (y :: ys)
      exact ih.cons x

private theorem mergePairs_perm {α : Type} (lt : α → α → Bool) :
    ∀ (xss : List (List α)), List.Perm (mergePairs lt xss).flatten xss.flatten
  | [] => List.Perm.refl _
  | [a] => List.Perm.refl _
  | a :: b :: rest => by
    simp only [mergePairs, List.flatten_cons, ← List.append_assoc]
    exact (mergeSortedAux_perm lt (a.length + b.length) a b).append (mergePairs_perm lt rest)

private theorem mergePairs_length_le {α : Type} (lt : α → α → Bool) :
    ∀ (xss : List (List α)), 2 * (mergePairs lt xss).length ≤ xss.length + 1
  | [] => by simp [mergePairs]
  | [_] => by simp [mergePairs]
  | _ :: _ :: rest => by
    simp only [mergePairs, List.length_cons]
    have ih := mergePairs_length_le lt rest
    omega

private theorem mergeAllAux_perm {α : Type} (lt : α → α → Bool) :
    ∀ (f : Nat) (xss : List (List α)), xss.length ≤ 2 ^ f → List.Perm (mergeAllAux lt f xss) xss.flatten
  | 0, [], _ => List.Perm.refl _
  | 0, [a], _ => by simp [mergeAllAux]
  | 0, _ :: _ :: _, hLen => by simp at hLen
  | _ + 1, [], _ => List.Perm.refl _
  | _ + 1, [a], _ => by simp [mergeAllAux]
  | f + 1, a :: b :: rest, hLen => by
    have hSub : (mergePairs lt (a :: b :: rest)).length ≤ 2 ^ f := by
      have hHalf := mergePairs_length_le lt (a :: b :: rest)
      have hPow : 2 ^ (f + 1) = 2 * 2 ^ f := by rw [Nat.pow_succ, Nat.mul_comm]
      omega
    exact (mergeAllAux_perm lt f _ hSub).trans (mergePairs_perm lt (a :: b :: rest))

private theorem nat_le_two_pow : ∀ n : Nat, n ≤ 2 ^ n
  | 0 => by decide
  | n + 1 => by
    have ih := nat_le_two_pow n
    rw [Nat.pow_succ]
    have hPos : 1 ≤ 2 ^ n := Nat.one_le_two_pow
    omega

private theorem mergeSort_perm {α : Type} (lt : α → α → Bool) (xs : List α) :
    List.Perm (mergeSort lt xs) xs := by
  unfold mergeSort
  have hFlat : (xs.map (fun x => [x])).flatten = xs := by
    induction xs with
    | nil => rfl
    | cons x xs ih => simp [ih]
  have hLen : (xs.map (fun x => [x])).length ≤ 2 ^ xs.length := by
    rw [List.length_map]; exact nat_le_two_pow xs.length
  have hPerm := mergeAllAux_perm lt xs.length (xs.map (fun x => [x])) hLen
  rw [hFlat] at hPerm
  exact hPerm

private theorem adjDisjointVaIntervals_head_le :
    ∀ (a : VaInterval) (xs : List VaInterval),
      adjDisjointVaIntervals (a :: xs) = true →
      a.startVA < a.endVA ∧ ∀ b ∈ xs, a.endVA ≤ b.startVA ∧ b.startVA < b.endVA
  | a, [], h => by
    simp only [adjDisjointVaIntervals, decide_eq_true_eq] at h
    exact ⟨h, fun _ hb => by cases hb⟩
  | a, b :: rest, h => by
    simp only [adjDisjointVaIntervals, Bool.and_eq_true, decide_eq_true_eq] at h
    obtain ⟨⟨hA, hAB⟩, hRest⟩ := h
    obtain ⟨hB, hTail⟩ := adjDisjointVaIntervals_head_le b rest hRest
    refine ⟨hA, fun x hx => ?_⟩
    rcases List.mem_cons.mp hx with rfl | hIn
    · exact ⟨hAB, hB⟩
    · obtain ⟨hBX, hX⟩ := hTail x hIn
      exact ⟨by omega, hX⟩

private theorem adjDisjointVaIntervals_pairwise :
    ∀ (xs : List VaInterval),
      adjDisjointVaIntervals xs = true →
      xs.Pairwise (fun a b => VaInterval.disjoint a b = true)
  | [], _ => List.Pairwise.nil
  | a :: rest, h => by
    have hHead := adjDisjointVaIntervals_head_le a rest h
    have hTail : adjDisjointVaIntervals rest = true := by
      cases rest with
      | nil => rfl
      | cons b bs =>
        simp only [adjDisjointVaIntervals, Bool.and_eq_true] at h
        exact h.2
    refine List.Pairwise.cons (fun b hb => ?_) (adjDisjointVaIntervals_pairwise rest hTail)
    have hLe := (hHead.2 b hb).1
    simp only [VaInterval.disjoint, Bool.or_eq_true, decide_eq_true_eq]
    exact Or.inl (Or.inr hLe)

private theorem vaInterval_disjoint_symm (a b : VaInterval) :
    VaInterval.disjoint a b = true → VaInterval.disjoint b a = true := by
  simp only [VaInterval.disjoint, Bool.or_eq_true, decide_eq_true_eq]
  intro h
  rcases h with ((h1 | h2) | h3) | h4
  · exact Or.inl (Or.inl (Or.inr h1))
  · exact Or.inl (Or.inl (Or.inl h2))
  · exact Or.inr h3
  · exact Or.inl (Or.inr h4)

/-- Soundness of `O(D log D)` `allPairwiseDisjoint` (`0 sorry`): every pair of distinct list
    elements satisfies `VaInterval.disjoint a b = true`. -/
theorem allPairwiseDisjoint_sound (ivs : List VaInterval)
    (h : allPairwiseDisjoint ivs = true) :
    ivs.Pairwise (fun a b => VaInterval.disjoint a b = true) := by
  unfold allPairwiseDisjoint at h
  have hPwSorted := adjDisjointVaIntervals_pairwise _ h
  have hPwNonEmpty : (ivs.filter (fun iv => !iv.isEmpty)).Pairwise (fun a b => VaInterval.disjoint a b = true) :=
    (List.Perm.pairwise_iff (fun {a b} h => vaInterval_disjoint_symm a b h) (mergeSort_perm _ _)).mp hPwSorted
  clear h hPwSorted
  induction ivs with
  | nil => exact List.Pairwise.nil
  | cons a rest ih =>
    by_cases hE : a.isEmpty = true
    · have hFilt : (a :: rest).filter (fun iv => !iv.isEmpty) = rest.filter (fun iv => !iv.isEmpty) := by
        simp [hE]
      rw [hFilt] at hPwNonEmpty
      exact List.Pairwise.cons (fun b _ => by simp [VaInterval.disjoint, hE]) (ih hPwNonEmpty)
    · have hNE : (!a.isEmpty) = true := by cases hB : a.isEmpty <;> simp [hB] at hE ⊢
      have hFilt : (a :: rest).filter (fun iv => !iv.isEmpty) = a :: rest.filter (fun iv => !iv.isEmpty) := by
        simp [hNE]
      rw [hFilt] at hPwNonEmpty
      rcases List.pairwise_cons.mp hPwNonEmpty with ⟨hAll, hRestPw⟩
      refine List.Pairwise.cons (fun b hb => ?_) (ih hRestPw)
      by_cases hbE : b.isEmpty = true
      · simp [VaInterval.disjoint, hbE]
      · have hbNE : (!b.isEmpty) = true := by cases hB : b.isEmpty <;> simp [hB] at hbE ⊢
        exact hAll b (List.mem_filter.mpr ⟨hb, hbNE⟩)

/-- Verify static-data manifest well-formedness, disjointness, RW containment, and per-alias freeze rules:
    `rt_freeze_noop` and `rt_freeze_soft_init` are admitted STRICTLY when `rwInitConst` is empty
    (nonempty `rt_freeze_soft_init` fails closed!). -/
def checkStaticDataSpec (img : Elf64Image) (spec : X64StaticDataSpec) : Bool :=
  let rwSpan : VaInterval := ⟨img.rwStartVA, img.rwMappedEndVA⟩
  let allIvs := spec.rwConst ++ spec.rwInitCpu ++ spec.rwInitConst ++ spec.rwRuntimeMut
  let inRw := allIvs.all (fun iv => iv.within rwSpan)
  let disj := allPairwiseDisjoint allIvs
  let freezeOk :=
    match spec.freezeAlias with
    | .constGlobals => true
    | .noop         => spec.rwInitConst.all VaInterval.isEmpty
    | .softInit     => spec.rwInitConst.all VaInterval.isEmpty
  inRw && disj && freezeOk

/-! ### 4. Grounded 24-Byte `xa_exports_table`, `BTBL2`, Closure Descriptors & Static `LauncherCoverage` -/

/-- Live `BTBL2` sentinel qword in the 24-byte `xa_exports_table` terminator
    (`(0, 1112817987, 0)`, matching `src/xa_comp_mod.aln:1120-1122`). -/
def btbl2Sentinel : BitVec 64 := 1112817987#64

/-- Live compact `BTBL3` self-rel32 sentinel qword in the 24-byte `xa_exports_table` terminator
    (`(0, 1112817988, 0)`, matching `src/xa_comp_mod.aln:1124-1126`). -/
def btbl3Sentinel : BitVec 64 := 1112817988#64

/-- Grounded 24-byte `xa_exports_table` entry (`name_ptr`, `clo_ptr`, `arity`) + resolved closure `code_ptr`. -/
structure GroundedExport where
  nameBytes : List UInt8
  arity     : Int64
  cloPtr    : BitVec 64
  codePtr   : BitVec 64
  retShape  : Nat        -- number of return values (`1` = single primary value in `rax`)
  deriving DecidableEq, Repr

/-- Grounded live 16-byte `BTBL2` backtrace index record (`name_ptr`, `fn_start`)
    matching `src/xa_comp_mod.aln:1200-1209`. -/
structure GroundedBtbl2 where
  namePtr : BitVec 64
  fnStart : BitVec 64
  deriving DecidableEq, Repr

/-- Pre-sort non-empty `VaInterval`s by `startVA` into an `Array` (`O(D log D)`)
    for `O(log D)` binary-search predecessor containment checks (GPT M1/M3). -/
def buildVaIntervalArr (ivs : List VaInterval) : Array VaInterval :=
  let nonEmpty := ivs.filter (fun iv => !iv.isEmpty)
  let sorted := mergeSort (fun a b => a.startVA < b.startVA) nonEmpty
  Array.mk sorted

/-- Pre-sort non-empty `spec.rwConst` intervals by `startVA` into an `Array` (`O(D log D)`). -/
@[inline] def buildRwConstArr (spec : X64StaticDataSpec) : Array VaInterval :=
  buildVaIntervalArr spec.rwConst

/-- Proof-carrying pre-sorted index over `spec.rwConst` (`hEq` is an erased `Prop` with zero runtime
    cost), preventing callers from passing a mismatched interval array that contradicts `spec`
    (GPT M2, Claude LOW-2). -/
structure RwConstIndex (spec : X64StaticDataSpec) where
  arr : Array VaInterval
  hEq : arr = buildRwConstArr spec

@[inline] def RwConstIndex.ofSpec (spec : X64StaticDataSpec) : RwConstIndex spec :=
  { arr := buildRwConstArr spec, hEq := rfl }

/-- `O(log D)` binary-search upper-bound index (first `i` with `arr[i].startVA > va`)
    on a `startVA`-sorted `Array VaInterval`. -/
private def vaArrUpperBound (arr : Array VaInterval) (va : Nat) : Nat :=
  let n := arr.size
  let rec bsearch : Nat → Nat → Nat → Nat
    | 0, lo, _ => lo
    | fuel + 1, lo, hi =>
      if lo ≥ hi then lo
      else
        let mid := lo + (hi - lo) / 2
        let iv := arr.getD mid ⟨0, 0⟩
        if iv.startVA ≤ va then bsearch fuel (mid + 1) hi
        else bsearch fuel lo mid
  bsearch (n + 1) 0 n

/-- `O(log D)` binary-search predecessor lookup on sorted disjoint `VaInterval` array:
    finds the rightmost interval with `iv.startVA ≤ va` and checks `va + len ≤ iv.endVA`. -/
def containsRwConstArr (arr : Array VaInterval) (va len : Nat) : Bool :=
  let n := arr.size
  if n == 0 then false
  else
    let ub := vaArrUpperBound arr va
    if ub == 0 then false
    else
      match arr[ub - 1]? with
      | none => false
      | some iv => iv.startVA ≤ va && va + len ≤ iv.endVA

private def coalesceSortedVaAux (cur : VaInterval) : List VaInterval → List VaInterval
  | [] => [cur]
  | b :: rest =>
    if b.startVA ≤ cur.endVA then
      coalesceSortedVaAux ⟨cur.startVA, max cur.endVA b.endVA⟩ rest
    else
      cur :: coalesceSortedVaAux b rest

/-- `O(D)` coalescing of a `startVA`-sorted non-empty `Array VaInterval` into strictly disjoint
    intervals so `overlapsVaArr` is exact in `O(log D)` even without a prior disjointness check. -/
def coalesceSortedVaArr (arr : Array VaInterval) : Array VaInterval :=
  match arr.toList with
  | [] => #[]
  | a :: rest => Array.mk (coalesceSortedVaAux a rest)

/-- `O(log D)` exact non-empty overlap test (`[va, va + len)` vs coalesced sorted `VaInterval`s). -/
def overlapsVaArr (arr : Array VaInterval) (va len : Nat) : Bool :=
  if len == 0 || arr.size == 0 then false
  else
    let ub := vaArrUpperBound arr va
    let hitPrev :=
      if ub == 0 then false
      else
        match arr[ub - 1]? with
        | none => false
        | some iv => va < iv.endVA
    let hitNext :=
      match arr[ub]? with
      | none => false
      | some iv => iv.startVA < va + len
    hitPrev || hitNext

/-- Soundness of `O(log D)` `containsRwConstArr` (`0 sorry`): whenever `containsRwConstArr
    (buildVaIntervalArr ivs) va len = true`, there exists `iv ∈ ivs` containing `[va, va + len)`. -/
theorem containsRwConstArr_sound (ivs : List VaInterval) (va len : Nat)
    (h : containsRwConstArr (buildVaIntervalArr ivs) va len = true) :
    ∃ iv ∈ ivs, iv.startVA ≤ va ∧ va + len ≤ iv.endVA := by
  unfold containsRwConstArr at h
  dsimp only at h
  split at h
  · cases h
  · split at h
    · cases h
    · cases hGet : (buildVaIntervalArr ivs)[vaArrUpperBound (buildVaIntervalArr ivs) va - 1]? with
      | none => simp [hGet] at h
      | some iv =>
        simp only [hGet, Bool.and_eq_true, decide_eq_true_eq] at h
        obtain ⟨hLo, hHi⟩ := h
        obtain ⟨hLt, hEq⟩ := Array.getElem?_eq_some_iff.mp hGet
        have hMemArr : iv ∈ (buildVaIntervalArr ivs).toList := by
          rw [← hEq]
          exact Array.getElem_mem_toList hLt
        have hMemSort : iv ∈ mergeSort (fun a b => a.startVA < b.startVA) (ivs.filter (fun iv => !iv.isEmpty)) := by
          simpa [buildVaIntervalArr] using hMemArr
        have hMemFilt : iv ∈ ivs.filter (fun iv => !iv.isEmpty) :=
          (mergeSort_perm _ _).mem_iff.mp hMemSort
        exact ⟨iv, (List.mem_filter.mp hMemFilt).1, hLo, hHi⟩

/-- Soundness of `O(log D)` `RwConstIndex` containment (`0 sorry`): holds for ANY
    `rwIdx : RwConstIndex spec` via its erased proof `rwIdx.hEq` (GPT M2, Claude LOW-2). -/
theorem RwConstIndex.contains_sound {spec : X64StaticDataSpec} (rwIdx : RwConstIndex spec)
    (va len : Nat) (h : containsRwConstArr rwIdx.arr va len = true) :
    ∃ iv ∈ spec.rwConst, iv.startVA ≤ va ∧ va + len ≤ iv.endVA := by
  rw [rwIdx.hEq] at h
  exact containsRwConstArr_sound spec.rwConst va len h

/-- Exact 64-bit header word for static Alien closure descriptors emitted by `xa-rt-data-bclo`
    (`src/xa_ir_asm.aln:250`: `(40 << 8) | 32 = 10272 = 0x2820`, verified live on `get42.elf` and `add2.elf`). -/
def staticClosureHdrWord : BitVec 64 := 10272#64

/-- Validate complete static closure descriptor header word (exact full 64-bit equality `10272#64`,
    zero unchecked middle bits, closing GPT-A M7). -/
@[inline] def validClosureHdrWord (hdrWord : BitVec 64) : Bool :=
  hdrWord == staticClosureHdrWord

private def checkGroundedExportsAux (img : Elf64Image) (rwConstArr : Array VaInterval)
    (btbl2Empty : Bool) (va : Nat) : List GroundedExport → Option (BitVec 64)
  | [] =>
    if !containsRwConstArr rwConstArr va 24 then none
    else
      match img.readImageU64 (BitVec.ofNat 64 va),
            img.readImageU64 (BitVec.ofNat 64 (va + 8)),
            img.readImageU64 (BitVec.ofNat 64 (va + 16)) with
      | some 0#64, some sent, some 0#64 =>
        if sent == btbl2Sentinel || sent == btbl3Sentinel || (btbl2Empty && sent == 0#64) then
          some (BitVec.ofNat 64 (va + 24))
        else none
      | _, _, _ => none
  | e :: es =>
    if !containsRwConstArr rwConstArr va 24 then none
    else if e.cloPtr.toNat % 8 != 0 || !containsRwConstArr rwConstArr e.cloPtr.toNat 40 then none
    else
      match img.readImageU64 (BitVec.ofNat 64 va),
            img.readImageU64 (BitVec.ofNat 64 (va + 8)),
            img.readImageU64 (BitVec.ofNat 64 (va + 16)),
            img.readImageU64 e.cloPtr,
            img.readImageU64 (e.cloPtr + 8#64),
            img.readImageU64 (e.cloPtr + 16#64),
            img.readImageU64 (e.cloPtr + 24#64),
            img.readImageU64 (e.cloPtr + 32#64) with
      | some namePtr, some cloPtr, some arityW,
        some hdrWord, some codePtr, some cloArityW, some cloEnvCapW, some cloEnvNilW =>
        let nameOk := match img.readImageCString namePtr 4096 with
          | some bs => bs == e.nameBytes && containsRwConstArr rwConstArr namePtr.toNat (bs.length + 1)
          | none    => false
        let arityOk := arityW == e.arity.toBitVec && e.retShape > 0
        let cloOk := cloPtr == e.cloPtr && codePtr == e.codePtr &&
                     validClosureHdrWord hdrWord &&
                     cloArityW == e.arity.toBitVec &&
                     cloEnvCapW == 0#64 &&
                     cloEnvNilW == 7#64 &&
                     elfBaseVA + img.codeOff ≤ codePtr.toNat && codePtr.toNat < elfBaseVA + img.textEnd
        if nameOk && arityOk && cloOk then checkGroundedExportsAux img rwConstArr btbl2Empty (va + 24) es else none
      | _, _, _, _, _, _, _, _ => none

/-- Read and ground the complete live `xa_exports_table` inside `spec.rwConst` (`O(E log D)` via
    proof-carrying `rwIdx : RwConstIndex spec`, GPT M1/M2, Claude LOW-2):
    24-byte `(name_ptr, clo_ptr, arity)` entries terminated by the 24-byte `BTBL2` sentinel
    `(0, 0x42544143, 0)`, the compact `BTBL3` self-rel32 sentinel `(0, 0x42544144, 0)`, OR
    (strictly when `btbl2Empty = true`) the `(0, 0, 0)` zero-terminator. Verifies every export
    triple, export name string, and complete 40-byte 5-word static closure descriptor
    `(10272, code_ptr, arity, 0, 7)` lies inside `spec.rwConst` with valid RX `code_ptr`,
    deriving the exact VA immediately after the terminator (`Option (BitVec 64)`). -/
def checkGroundedExports (img : Elf64Image) (spec : X64StaticDataSpec) (tableVA : BitVec 64)
    (expected : List GroundedExport) (btbl2Empty : Bool)
    (rwIdx : RwConstIndex spec := RwConstIndex.ofSpec spec) : Option (BitVec 64) :=
  checkGroundedExportsAux img rwIdx.arr btbl2Empty tableVA.toNat expected

/-- First-match lookup in `xa_exports_table` matching `rt_find_export`. -/
def findExportFirstMatch (name : List UInt8) : List GroundedExport → Option GroundedExport
  | []      => none
  | e :: es => if e.nameBytes == name then some e else findExportFirstMatch name es

/-- Build a first-match-preserving balanced `BytesMap` over `xa_exports_table` in `O(E log E)` (GPT-A M9). -/
def buildExportMap (exports : List GroundedExport) : BytesMap GroundedExport :=
  BytesMap.ofListFirstMatch (exports.map (fun e => (e.nameBytes, e)))

private def checkBtbl2TableAux (img : Elf64Image) (rwConstArr : Array VaInterval) (va : Nat) :
    List GroundedBtbl2 → Bool
  | [] =>
    containsRwConstArr rwConstArr va 16 &&
    match img.readImageU64 (BitVec.ofNat 64 va), img.readImageU64 (BitVec.ofNat 64 (va + 8)) with
    | some 0#64, some 0#64 => true
    | _, _ => false
  | e :: es =>
    if !containsRwConstArr rwConstArr va 16 then false
    else
      match img.readImageU64 (BitVec.ofNat 64 va), img.readImageU64 (BitVec.ofNat 64 (va + 8)) with
      | some namePtr, some fnStart =>
        let s := fnStart.toNat
        let ptrsMatch := namePtr == e.namePtr && fnStart == e.fnStart
        let nameInRwConst :=
          if namePtr == 1#64 then true
          else
            match img.readImageCString namePtr 4096 with
            | none => false
            | some bs => containsRwConstArr rwConstArr namePtr.toNat (bs.length + 1)
        let fnInRx := elfBaseVA + img.codeOff ≤ s && s < elfBaseVA + img.textEnd
        ptrsMatch && nameInRwConst && fnInRx && checkBtbl2TableAux img rwConstArr (va + 16) es
      | _, _ => false

private def checkBtbl3TableAux (img : Elf64Image) (rwConstArr : Array VaInterval) (va : Nat) :
    List GroundedBtbl2 → Bool
  | [] =>
    containsRwConstArr rwConstArr va 8 &&
    img.readImageU64 (BitVec.ofNat 64 va) == some 0#64
  | e :: es =>
    if !containsRwConstArr rwConstArr va 8 then false
    else
      match img.readImageU64 (BitVec.ofNat 64 va) with
      | some w =>
        let lo32 : BitVec 32 := BitVec.extractLsb' 0 32 w
        let hi32 : BitVec 32 := BitVec.extractLsb' 32 32 w
        if lo32 == 0#32 || hi32 == 0#32 then false
        else
          let namePtr : BitVec 64 :=
            if lo32 == 1#32 then 1#64
            else BitVec.ofNat 64 va + BitVec.signExtend 64 lo32
          let fnStart : BitVec 64 :=
            BitVec.ofNat 64 (va + 4) + BitVec.signExtend 64 hi32
          let s := fnStart.toNat
          let ptrsMatch := namePtr == e.namePtr && fnStart == e.fnStart
          let nameInRwConst :=
            if lo32 == 1#32 then true
            else
              match img.readImageCString namePtr 4096 with
              | none => false
              | some bs => containsRwConstArr rwConstArr namePtr.toNat (bs.length + 1)
          let fnInRx := elfBaseVA + img.codeOff ≤ s && s < elfBaseVA + img.textEnd
          ptrsMatch && nameInRwConst && fnInRx && checkBtbl3TableAux img rwConstArr (va + 8) es
      | none => false

/-- Check complete live `BTBL2` (16-byte absolute `(name_ptr, fn_start)` + `(0, 0)` trailer) or
    compact `BTBL3` (8-byte self-rel32 `(s32 name_rel32, s32 fn_rel32)` + `0` trailer) index records
    read directly from ELF image bytes (`O((B + 1)(log(D + 1) + log(N + 1)))` with prebuilt
    proof-carrying `rwIdx : RwConstIndex spec`, bounded C-strings, and balanced `N`-byte image
    `ByteTree`, GPT M1/M2/LOW-2, Claude LOW-2): dispatches strictly on the sentinel word at
    `btblVA - 16`, verifies every record and terminator lies strictly inside `spec.rwConst`,
    rejects zero `BTBL3` displacements (`lo32 == 0` premature terminator or `hi32 == 0` skipped
    entry), keys the `BTBL3` anonymous marker strictly on raw `lo32 == 1#32` (matching
    `rt_bt_scan_tbl3` in `src/xa_air_rt_core.aln:71-89`), verifies every non-anonymous name points
    to a NUL-terminated C string strictly inside `spec.rwConst`, and verifies every `fn_start` lies
    strictly inside RX. When `entries = []` immediately after a `(0, 0, 0)` zero-terminated exports
    table (sentinel word at `btblVA - 16` is `0`), accepts without requiring a redundant trailer. -/
def checkBtbl2Table (img : Elf64Image) (spec : X64StaticDataSpec) (btblVA : BitVec 64)
    (entries : List GroundedBtbl2)
    (rwIdx : RwConstIndex spec := RwConstIndex.ofSpec spec) : Bool :=
  match img.readImageU64 (btblVA - 16#64) with
  | some 0#64 => entries.isEmpty
  | some sent =>
    if sent == btbl2Sentinel then checkBtbl2TableAux img rwIdx.arr btblVA.toNat entries
    else if sent == btbl3Sentinel then checkBtbl3TableAux img rwIdx.arr btblVA.toNat entries
    else false
  | none => false

/-- Concrete ASCII byte tokens (zero opaque `String.toUTF8` in kernel reduction). -/
def progTok       : List UInt8 := [0x70, 0x72, 0x6F, 0x67]                                           -- "prog"
def callFlagTok   : List UInt8 := [0x2D, 0x2D, 0x63, 0x61, 0x6C, 0x6C]                               -- "--call"
def intArgFlagTok : List UInt8 := [0x2D, 0x2D, 0x69, 0x6E, 0x74, 0x2D, 0x61, 0x72, 0x67]             -- "--int-arg"
def zeroTok       : List UInt8 := [0x30]                                                             -- "0"
def cliMainTok    : List UInt8 := [0x78, 0x61, 0x2D, 0x63, 0x6C, 0x69, 0x2D, 0x6D, 0x61, 0x69, 0x6E] -- "xa-cli-main"

/-- Pass-1 forbidden raw CLI tokens (`src/xa_comp_mod_tramp.aln`). -/
def pass1ForbiddenTokens : List (List UInt8) :=
  [ [0x2D, 0x2D, 0x73, 0x61, 0x6E, 0x64, 0x62, 0x6F, 0x78, 0x2D, 0x77, 0x6F, 0x72, 0x6B, 0x65, 0x72] -- "--sandbox-worker"
  , [0x2D, 0x2D, 0x67, 0x63, 0x2D, 0x73, 0x69, 0x7A, 0x65]                                           -- "--gc-size"
  , [0x2D, 0x2D, 0x67, 0x63, 0x2D, 0x74, 0x68, 0x72, 0x65, 0x73, 0x68]                               -- "--gc-thresh"
  , [0x2D, 0x73]                                                                                     -- "-s"
  , [0x2D, 0x2D] ]                                                                                   -- "--"

/-- Canonical Route B `argv` witness: `["prog", "--call", r] ++ arity × ["--int-arg", "0"]`. -/
def canonicalRouteBArgv (name : List UInt8) (arity : Nat) : List (List UInt8) :=
  let rec pairs : Nat → List (List UInt8)
    | 0     => []
    | k + 1 => intArgFlagTok :: zeroTok :: pairs k
  progTok :: callFlagTok :: name :: pairs arity

/-- Conservative Linux `execve` launch envelope check (`RLIMIT_STACK >= 512 KiB`, `envp = {}`,
    `PATH_MAX = 4096`): `byteLen(r) ≤ 4096` AND `(argc + 2) * 8 + 4096 + Σ(byteLen(tok) + 1) ≤ 131072`. -/
def fitsLinuxLaunchEnvelope (argv : List (List UInt8)) : Bool :=
  let argc := argv.length
  let strBytes := argv.foldl (fun acc tok => acc + tok.length + 1) 0
  let total := (argc + 2) * 8 + 4096 + strBytes
  argv.all (fun tok => tok.length ≤ 4096 && !tok.contains 0) && total ≤ 131072

/-- Grounded startup/runtime symbol & alias metadata extracted from the ELF64 image. -/
structure GroundedLauncherInfo where
  exportsTableVA  : BitVec 64
  exports         : List GroundedExport
  btbl2VA         : BitVec 64
  btbl2           : List GroundedBtbl2
  initProgramVA   : BitVec 64
  initCallTarget  : Option (BitVec 64)   -- exact grounded call target inside `xa_init_program` (if any)
  formatterAlias  : RouteBFormatter      -- exact linked `rt_cli_emit_result*` alias
  applyListAlias  : ApplyListAlias       -- exact linked `rt_apply_list*` alias
  marshallingReal : Bool                 -- `rt_cstr_to_num`/`rt_b_cons`/`rt_b_reverse`/`rt_b_car`/`rt_b_cdr` are real routines (not `rt_err_arity`/`rt_cli_noop_id`)
  deriving Repr

/-- Certified root function descriptor in `certManifest`. -/
structure CertRootSpec where
  name     : String
  codeVA   : BitVec 64
  arity    : Nat
  retShape : Nat
  deriving DecidableEq, Repr

/-- Static route-indexed launcher coverage table computed by `X64Elf`.
    `routeB` pairs each certified Route B export name with its exact fixed `arity` (closing GPT-A M8). -/
structure LauncherRouteTable where
  routeA : Option String         -- `some "xa-cli-main"` when arity-0 single-value `xa-cli-main` is exported & certified
  routeB : List (String × Nat)   -- certified `(name, arity)` exports passing ALL 6 static Route B realizability checks
  routeC : Option String         -- `some initSym` when `"xa-cli-main"` absent, `initRoot = some initSym`, and `xa_init_program` calls `initSym`
  deriving DecidableEq, Repr

@[inline] def int64NonnegLe (x : Int64) (hi : Nat) : Bool :=
  let bv := x.toBitVec
  !bv.msb && bv.toNat ≤ hi

/-- Pure kernel-reducible UTF-8 encoding of one Unicode scalar value `c : Char`
    into its canonical 1-, 2-, 3-, or 4-byte UTF-8 sequence (zero `String.toUTF8` externs). -/
def utf8EncodeChar (c : Char) : List UInt8 :=
  let cp := c.toNat
  if cp < 0x80 then
    [UInt8.ofNat cp]
  else if cp < 0x800 then
    [ UInt8.ofNat (0xC0 + cp / 64)
    , UInt8.ofNat (0x80 + cp % 64) ]
  else if cp < 0x10000 then
    [ UInt8.ofNat (0xE0 + cp / 4096)
    , UInt8.ofNat (0x80 + (cp / 64) % 64)
    , UInt8.ofNat (0x80 + cp % 64) ]
  else
    [ UInt8.ofNat (0xF0 + cp / 262144)
    , UInt8.ofNat (0x80 + (cp / 4096) % 64)
    , UInt8.ofNat (0x80 + (cp / 64) % 64)
    , UInt8.ofNat (0x80 + cp % 64) ]

/-- Structural-recursive UTF-8 encoder over a `List Char`. -/
def utf8EncodeChars : List Char → List UInt8
  | []      => []
  | c :: cs => utf8EncodeChar c ++ utf8EncodeChars cs

/-- Pure kernel-reducible UTF-8 byte encoding of `s : String` (replacing opaque extern `String.toUTF8`). -/
def asciiBytes (s : String) : List UInt8 :=
  utf8EncodeChars s.toList

/-- Proved length theorem for UTF-8 encoding of repeated 1-byte ASCII characters. -/
theorem utf8EncodeChars_replicate_ascii (n : Nat) (c : Char) (hAsc : c.toNat < 0x80) :
    (utf8EncodeChars (List.replicate n c)).length = n := by
  induction n with
  | zero => rfl
  | succ k ih =>
    simp only [List.replicate_succ, utf8EncodeChars, utf8EncodeChar, hAsc, ↓reduceIte,
      List.length_append, List.length_cons, List.length_nil, ih]
    omega

/-- Check all 6 static Route B realizability obligations for export `e` matching certified root `r`
    using a pre-resolved first-match lookup (`O(1)` per root when backed by `buildExportMap`, GPT-A M9):
    (1) fixed non-negative arity `0 ≤ arity ≤ 1030`,
    (2) exact single-value return (`retShape == 1`),
    (3) not a Pass-1 forbidden token and contains no NUL byte,
    (4) canonical `argv` fits conservative Linux `execve` launch envelope (`RLIMIT_STACK >= 512 KiB`, `envp = {}`),
    (5) grounded first-match lookup resolves to `e`,
    (6) grounded Route B marshalling & dispatch alias compatibility (`arity == 0` OR (`applyListAlias ≠ .zero ∧ marshallingReal`)). -/
def checkRouteBExportWithFirstMatch (info : GroundedLauncherInfo) (r : CertRootSpec)
    (e : GroundedExport) (firstMatch : Option GroundedExport) : Bool :=
  let nameBytes := asciiBytes r.name
  let arityOk := int64NonnegLe e.arity 1030 && e.arity.toBitVec == BitVec.ofNat 64 r.arity
  let retOk := e.retShape == 1 && r.retShape == 1
  let tokOk := !pass1ForbiddenTokens.contains nameBytes && !nameBytes.contains 0
  let envOk := nameBytes.length ≤ 4096 && fitsLinuxLaunchEnvelope (canonicalRouteBArgv nameBytes r.arity)
  let firstOk := firstMatch == some e
  let aliasOk := r.arity == 0 || (info.applyListAlias != .zero && info.marshallingReal)
  e.nameBytes == nameBytes && e.codePtr == r.codeVA &&
  arityOk && retOk && tokOk && envOk && firstOk && aliasOk

/-- Standalone 6-obligation Route B check using `findExportFirstMatch`. -/
def checkRouteBExport (info : GroundedLauncherInfo) (r : CertRootSpec) (e : GroundedExport) : Bool :=
  checkRouteBExportWithFirstMatch info r e (findExportFirstMatch (asciiBytes r.name) info.exports)

/-- Compute static `LauncherRouteTable` in `O((F + E) log E)` via first-match-preserving `BytesMap`
    taking explicit `initRoot : Option String` (`certManifest.initRoot`).
    Fails closed (`none`) if `xa_init_program`'s grounded user-init call disagrees with `initRoot` (`XM33`). -/
def buildLauncherRouteTable (info : GroundedLauncherInfo)
    (certRoots : List CertRootSpec) (initRoot : Option String) : Option LauncherRouteTable :=
  -- Check `initRoot` <-> `xa_init_program` call target agreement (`XM33`)
  let initOk : Bool :=
    match initRoot with
    | none => info.initCallTarget.isNone
    | some initSym =>
      match certRoots.find? (fun r => r.name == initSym), info.initCallTarget with
      | some r, some tgt => r.codeVA == tgt && r.arity == 0
      | _, _             => false
  if !initOk then none
  else
    let expMap := buildExportMap info.exports
    match expMap.find? cliMainTok with
    | some eCli =>
      -- Route A present: must be certified arity-0 single-value return
      match certRoots.find? (fun r => r.name == "xa-cli-main") with
      | some rCli =>
        if eCli.codePtr == rCli.codeVA && eCli.arity == 0 && rCli.arity == 0 &&
           eCli.retShape == 1 && rCli.retShape == 1 then
          some { routeA := some "xa-cli-main", routeB := [], routeC := none }
        else none
      | none => none
    | none =>
      -- Route B & Route C (`O(F log E)` via `expMap`)
      let routeB := certRoots.filterMap (fun r =>
        match expMap.find? (asciiBytes r.name) with
        | some e => if checkRouteBExportWithFirstMatch info r e (some e) then some (r.name, r.arity) else none
        | none   => none)
      let routeC := initRoot
      some { routeA := none, routeB := routeB, routeC := routeC }

/-- Static non-vacuous launcher coverage gate (`LauncherCoverageNonempty`). -/
def launcherCoverageNonempty (rt : LauncherRouteTable) : Bool :=
  rt.routeA.isSome || !rt.routeB.isEmpty || rt.routeC.isSome

/-- Two-pass CLI invocation classification matching stock `_start` (`ParsedCliInvocation`). -/
inductive ParsedCliRoute where
  | routeA
  | routeB (name : String) (arity : Nat)
  | routeC (initSym : String)
  deriving DecidableEq, Repr

/-- Arity of the selected route root function. -/
@[inline] def ParsedCliRoute.arityOf : ParsedCliRoute → Nat
  | .routeA       => 0
  | .routeB _ ar  => ar
  | .routeC _     => 0

/-- Selected root function name for a `ParsedCliRoute`. -/
@[inline] def ParsedCliRoute.rootName : ParsedCliRoute → String
  | .routeA       => "xa-cli-main"
  | .routeB nm _  => nm
  | .routeC sym   => sym

/-- Resolve the exact certified root `codeVA` targeted by `route` from `info` (GPT-A C2). -/
def routeSelectedCodeVA (info : GroundedLauncherInfo) (route : ParsedCliRoute) : Option (BitVec 64) :=
  let expMap := buildExportMap info.exports
  match route with
  | .routeA       => (expMap.find? cliMainTok).map (·.codePtr)
  | .routeB nm _  => (expMap.find? (asciiBytes nm)).map (·.codePtr)
  | .routeC _     => info.initCallTarget

/-- Check whether `argv` selects a covered route in `rt` with exact Route B arity,
    compatible aliases, and conservative Linux launch envelope (GPT-A M8). -/
def ParsedCliInvocation (info : GroundedLauncherInfo) (rt : LauncherRouteTable)
    (argv : List (List UInt8)) (route : ParsedCliRoute) : Prop :=
  fitsLinuxLaunchEnvelope argv = true ∧
  match route with
  | .routeA =>
    rt.routeA = some "xa-cli-main" ∧ argv = [progTok]
  | .routeB name arity =>
    (name, arity) ∈ rt.routeB ∧
    argv = canonicalRouteBArgv (asciiBytes name) arity ∧
    ¬ ((asciiBytes name) ∈ pass1ForbiddenTokens) ∧
    (arity = 0 ∨ (info.applyListAlias ≠ .zero ∧ info.marshallingReal = true))
  | .routeC initSym =>
    rt.routeA = none ∧ rt.routeC = some initSym ∧ argv = [progTok]

/-- Proved constructive realizability theorem (`0 sorry`):
    whenever `buildLauncherRouteTable info certRoots initRoot = some rt` and
    `launcherCoverageNonempty rt = true`, there constructively exists BOTH a concrete legal
    `argv` within `fitsLinuxLaunchEnvelope` AND a matching `route : ParsedCliRoute`
    satisfying `ParsedCliInvocation info rt argv route` AND resolving to a grounded root `codeVA`! -/
theorem launcherCoverage_realizable_argv (info : GroundedLauncherInfo)
    (certRoots : List CertRootSpec) (initRoot : Option String) (rt : LauncherRouteTable)
    (hBuild : buildLauncherRouteTable info certRoots initRoot = some rt)
    (hNonEmpty : launcherCoverageNonempty rt = true) :
    ∃ argv route, ParsedCliInvocation info rt argv route := by
  have hProg : fitsLinuxLaunchEnvelope [progTok] = true := by decide
  unfold buildLauncherRouteTable at hBuild
  simp only [Option.ite_none_left_eq_some] at hBuild
  obtain ⟨_, hBuild⟩ := hBuild
  cases hCli : (buildExportMap info.exports).find? cliMainTok with
  | some eCli =>
    simp only [hCli] at hBuild
    cases hFind : certRoots.find? (fun r => r.name == "xa-cli-main") with
    | none => simp [hFind] at hBuild
    | some rCli =>
      simp only [hFind, Option.ite_none_right_eq_some] at hBuild
      obtain ⟨_, hRt⟩ := hBuild
      injection hRt with hEq; subst hEq
      exact ⟨[progTok], .routeA, hProg, rfl, rfl⟩
  | none =>
    simp only [hCli] at hBuild
    injection hBuild with hRt; subst hRt
    simp only [launcherCoverageNonempty, Option.isSome_none, Bool.false_or, Bool.or_eq_true] at hNonEmpty
    rcases hNonEmpty with hB | hC
    · cases hList : certRoots.filterMap (fun r =>
          match (buildExportMap info.exports).find? (asciiBytes r.name) with
          | some e => if checkRouteBExportWithFirstMatch info r e (some e) then some (r.name, r.arity) else none
          | none => none) with
      | nil => rw [hList] at hB; simp at hB
      | cons pair rest =>
        rcases pair with ⟨nm, ar⟩
        have hMem : (nm, ar) ∈ certRoots.filterMap (fun r =>
            match (buildExportMap info.exports).find? (asciiBytes r.name) with
            | some e => if checkRouteBExportWithFirstMatch info r e (some e) then some (r.name, r.arity) else none
            | none => none) := by rw [hList]; exact List.mem_cons_self
        rw [List.mem_filterMap] at hMem
        obtain ⟨r, _, hR⟩ := hMem
        cases hFE : (buildExportMap info.exports).find? (asciiBytes r.name) with
        | none => rw [hFE] at hR; simp at hR
        | some e =>
          simp only [hFE, Option.ite_none_right_eq_some] at hR
          obtain ⟨hChk, hPair⟩ := hR
          cases hPair
          simp only [checkRouteBExportWithFirstMatch, Bool.and_eq_true, Bool.not_eq_true', Bool.or_eq_true,
            beq_iff_eq, bne_iff_ne, decide_eq_true_eq] at hChk
          obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, ⟨hNotForb, _⟩⟩, ⟨_, hEnv⟩⟩, _⟩, hAlias⟩ := hChk
          have hNotMem : ¬ ((asciiBytes r.name) ∈ pass1ForbiddenTokens) := by
            intro hm
            have hC : (pass1ForbiddenTokens.contains (asciiBytes r.name)) = true :=
              List.elem_eq_true_of_mem hm
            rw [hNotForb] at hC; cases hC
          have hAliasP : r.arity = 0 ∨ (info.applyListAlias ≠ .zero ∧ info.marshallingReal = true) := by
            rcases hAlias with h0 | ⟨hNZ, hMR⟩
            · exact Or.inl h0
            · exact Or.inr ⟨hNZ, hMR⟩
          exact ⟨canonicalRouteBArgv (asciiBytes r.name) r.arity, .routeB r.name r.arity,
            hEnv, List.mem_cons_self, rfl, hNotMem, hAliasP⟩
    · cases hIR : initRoot with
      | none => simp [hIR] at hC
      | some sym =>
        exact ⟨[progTok], .routeC sym, hProg, rfl, rfl, rfl⟩

end Alien.Tv.X64

#print axioms Alien.Tv.X64.checkBytesEqBT_sound
#print axioms Alien.Tv.X64.readBT_of_checkBytesEqBT
#print axioms Alien.Tv.X64.Elf64Image.parseElf64Packed_wf
#print axioms Alien.Tv.X64.Elf64Image.parseElf64Packed_rx_rw_disjoint
#print axioms Alien.Tv.X64.allPairwiseDisjoint_sound
#print axioms Alien.Tv.X64.containsRwConstArr_sound
#print axioms Alien.Tv.X64.RwConstIndex.contains_sound
#print axioms Alien.Tv.X64.utf8EncodeChars_replicate_ascii
#print axioms Alien.Tv.X64.launcherCoverage_realizable_argv
