-- @alien-proof: pinned-model
-- @alien-pins: bench/verify/ml_mobile/MlMobilePlanProofs.pins
/-
  bench/verify/ml_mobile/MlMobilePlanProofs.lean -- Wave 1 Init-only Lean 4 proofs for
  PLAN/MEMPLAN validation, buffer non-aliasing, latest-writer initialization coverage,
  view and tensor layout bounds, attention tiling, role write completeness and STEP
  prefill/append row equivalence (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 6.3 and Appendix B:
  B21, B22, B23, B24, B25, B26, B30, B32, B33).
-/

namespace MlMobilePlanProofs

-- =============================================================================
-- B21 [M] W1: Byte-range disjointness predicate
-- =============================================================================

/-- Byte-range half-open membership: byte `p` lies in `[off, off + sz)`. -/
def inRange (off sz p : Nat) : Prop :=
  off <= p /\ p < off + sz

/-- Validator disjointness check for two byte ranges `[o1, o1 + s1)` and `[o2, o2 + s2)`. -/
def rangesDisjoint (o1 s1 o2 s2 : Nat) : Prop :=
  s1 = 0 \/ s2 = 0 \/ o1 + s1 <= o2 \/ o2 + s2 <= o1

/-- B21 [M] W1: `rangesDisjoint` is symmetric and holds iff the two half-open byte ranges
    share no byte. -/
theorem range_disjoint_correct (o1 s1 o2 s2 : Nat) :
    (rangesDisjoint o1 s1 o2 s2 <-> rangesDisjoint o2 s2 o1 s1) /\
    (rangesDisjoint o1 s1 o2 s2 <-> forall p, Not (inRange o1 s1 p /\ inRange o2 s2 p)) := by
  constructor
  · constructor <;> intro h <;> unfold rangesDisjoint at * <;> omega
  · constructor
    · intro h p ⟨h1, h2⟩
      unfold rangesDisjoint at h
      unfold inRange at h1 h2
      omega
    · intro h
      unfold rangesDisjoint
      by_cases hs1 : s1 = 0
      · exact Or.inl hs1
      · by_cases hs2 : s2 = 0
        · exact Or.inr (Or.inl hs2)
        · by_cases h12 : o1 + s1 <= o2
          · exact Or.inr (Or.inr (Or.inl h12))
          · by_cases h21 : o2 + s2 <= o1
            · exact Or.inr (Or.inr (Or.inr h21))
            · exfalso
              have hmax := h (max o1 o2)
              apply hmax
              unfold inRange
              omega

-- =============================================================================
-- B22 [M] W1: Derived live interval of a buffer (non-persistent and persistent)
-- =============================================================================

/-- Minimum op index in a non-empty list of op references. -/
def minRef : List Nat -> Nat
  | [] => 0
  | [x] => x
  | x :: xs => min x (minRef xs)

/-- Maximum op index in a non-empty list of op references. -/
def maxRef : List Nat -> Nat
  | [] => 0
  | [x] => x
  | x :: xs => max x (maxRef xs)

/-- Derived live interval for a buffer: persistent-role buffers are live across the whole
    program `[0, numOps - 1]`; non-persistent buffers span `[minRef refs, maxRef refs]`. -/
def derivedInterval (persistent : Bool) (numOps : Nat) (refs : List Nat) : Nat × Nat :=
  if persistent then (0, numOps - 1) else (minRef refs, maxRef refs)

/-- Containment in a closed op-index interval `[lo, hi]`. -/
def inInterval (lo hi op : Nat) : Prop :=
  lo <= op /\ op <= hi

private theorem minRef_le_mem (refs : List Nat) (x : Nat) (hx : x ∈ refs) :
    minRef refs <= x := by
  induction refs with
  | nil => cases hx
  | cons a tl ih =>
    cases tl with
    | nil =>
      cases hx with
      | head => simp [minRef]
      | tail _ h => cases h
    | cons b tl' =>
      cases hx with
      | head => simp [minRef]; omega
      | tail _ h =>
        have htl := ih h
        simp [minRef]
        omega

private theorem mem_le_maxRef (refs : List Nat) (x : Nat) (hx : x ∈ refs) :
    x <= maxRef refs := by
  induction refs with
  | nil => cases hx
  | cons a tl ih =>
    cases tl with
    | nil =>
      cases hx with
      | head => simp [maxRef]
      | tail _ h => cases h
    | cons b tl' =>
      cases hx with
      | head => simp [maxRef]; omega
      | tail _ h =>
        have htl := ih h
        simp [maxRef]
        omega

private theorem minRef_mem (refs : List Nat) (hne : refs ≠ []) :
    minRef refs ∈ refs := by
  induction refs with
  | nil => exact False.elim (hne rfl)
  | cons a tl ih =>
    cases tl with
    | nil => simp [minRef]
    | cons b tl' =>
      have hne' : b :: tl' ≠ [] := by intro h; cases h
      have htl := ih hne'
      simp only [minRef]
      by_cases hle : a <= minRef (b :: tl')
      · have hmin : min a (minRef (b :: tl')) = a := by omega
        rw [hmin]; exact List.Mem.head _
      · have hmin : min a (minRef (b :: tl')) = minRef (b :: tl') := by omega
        rw [hmin]; exact List.Mem.tail _ htl

private theorem maxRef_mem (refs : List Nat) (hne : refs ≠ []) :
    maxRef refs ∈ refs := by
  induction refs with
  | nil => exact False.elim (hne rfl)
  | cons a tl ih =>
    cases tl with
    | nil => simp [maxRef]
    | cons b tl' =>
      have hne' : b :: tl' ≠ [] := by intro h; cases h
      have htl := ih hne'
      simp only [maxRef]
      by_cases hle : maxRef (b :: tl') <= a
      · have hmax : max a (maxRef (b :: tl')) = a := by omega
        rw [hmax]; exact List.Mem.head _
      · have hmax : max a (maxRef (b :: tl')) = maxRef (b :: tl') := by omega
        rw [hmax]; exact List.Mem.tail _ htl

/-- B22 [M] W1: For a non-persistent buffer with non-empty references, `derivedInterval false`
    contains `op` iff `op` lies between some pair of references `(r1, r2)` (and covers every
    reference); for a persistent-role buffer (`persistent = true`, `numOps >= 1`),
    `derivedInterval true` contains `op` iff `op < numOps`. -/
theorem derived_interval_correct (persistent : Bool) (numOps : Nat) (refs : List Nat)
    (hNum : 1 <= numOps) (op : Nat) :
    let (lo, hi) := derivedInterval persistent numOps refs
    (persistent = false -> refs ≠ [] ->
      (inInterval lo hi op <-> exists r1 r2, r1 ∈ refs /\ r2 ∈ refs /\ r1 <= op /\ op <= r2)) /\
    (persistent = true ->
      (inInterval lo hi op <-> op < numOps)) := by
  cases persistent with
  | false =>
    simp only [derivedInterval]
    constructor
    · intro _ hne
      constructor
      · intro ⟨hlo, hhi⟩
        exact ⟨minRef refs, maxRef refs, minRef_mem refs hne, maxRef_mem refs hne, hlo, hhi⟩
      · intro ⟨r1, r2, hr1, hr2, h1, h2⟩
        have hlo := minRef_le_mem refs r1 hr1
        have hhi := mem_le_maxRef refs r2 hr2
        exact ⟨Nat.le_trans hlo h1, Nat.le_trans h2 hhi⟩
    · intro h; cases h
  | true =>
    simp only [derivedInterval, ite_true, inInterval]
    constructor
    · intro h; cases h
    · intro _; omega

-- =============================================================================
-- B23 [M] W1: All-pairs live-interval / byte-range non-overlap soundness
-- =============================================================================

/-- Buffer descriptor with slab byte span `[off, off + sz)` and live op interval `[lo, hi]`. -/
structure LiveBuf where
  off : Nat
  sz : Nat
  lo : Nat
  hi : Nat

/-- Two closed op intervals overlap at some op. -/
def intervalsOverlap (a b : LiveBuf) : Prop :=
  a.lo <= b.hi /\ b.lo <= a.hi

/-- Validator all-pairs check over a buffer table `bs`: every distinct pair `(i, j)` with
    overlapping live intervals has disjoint slab byte ranges. -/
def allPairsOk (n : Nat) (bs : Nat -> LiveBuf) : Prop :=
  forall i j, i < n -> j < n -> i ≠ j ->
    intervalsOverlap (bs i) (bs j) ->
    rangesDisjoint (bs i).off (bs i).sz (bs j).off (bs j).sz

/-- B23 [M] W1: If the all-pairs check accepts, any two distinct buffers live at a common
    op `op` have disjoint byte ranges (sharing no byte in the slab). -/
theorem check_pairs_sound (n : Nat) (bs : Nat -> LiveBuf) (hOk : allPairsOk n bs)
    (i j op : Nat) (hi : i < n) (hj : j < n) (hne : i ≠ j)
    (hLiveI : inInterval (bs i).lo (bs i).hi op)
    (hLiveJ : inInterval (bs j).lo (bs j).hi op) :
    rangesDisjoint (bs i).off (bs i).sz (bs j).off (bs j).sz /\
    forall p, Not (inRange (bs i).off (bs i).sz p /\ inRange (bs j).off (bs j).sz p) := by
  have hOv : intervalsOverlap (bs i) (bs j) := by
    unfold intervalsOverlap
    unfold inInterval at hLiveI hLiveJ
    omega
  have hDisj := hOk i j hi hj hne hOv
  exact ⟨hDisj, (range_disjoint_correct (bs i).off (bs i).sz (bs j).off (bs j).sz).2.mp hDisj⟩

-- =============================================================================
-- B24 [M] W1: Endpoint monotonicity for affine row counts
-- =============================================================================

/-- An affine row-count function `f(n) = a * n + b` over `Int` (covers constant `a = 0`,
    token-count `a = 1, b = 0`, and general `a * n + b`). -/
def affineFn (a b : Int) (n : Nat) : Int :=
  a * (n : Int) + b

/-- B24 [M] W1: If one affine function is `>=` another at `n = 1` and at `n = P`, it is `>=`
    for every `n` with `1 <= n <= P`. -/
theorem affine_rows_endpoints (a1 b1 a2 b2 : Int) (P n : Nat)
    (h1 : 1 <= n) (h2 : n <= P)
    (hAt1 : affineFn a2 b2 1 <= affineFn a1 b1 1)
    (hAtP : affineFn a2 b2 P <= affineFn a1 b1 P) :
    affineFn a2 b2 n <= affineFn a1 b1 n := by
  unfold affineFn at *
  have hP1 : (1 : Int) <= (P : Int) := by omega
  have hDiff : 0 <= ((P - 1 : Nat) : Int) := by omega
  have hWeight1 : 0 <= ((P - n : Nat) : Int) := by omega
  have hWeight2 : 0 <= ((n - 1 : Nat) : Int) := by omega
  have hD1 : 0 <= (a1 - a2) * 1 + (b1 - b2) := by omega
  have hSubP : (a1 - a2) * (P : Int) = a1 * (P : Int) - a2 * (P : Int) := Int.sub_mul _ _ _
  have hDP : 0 <= (a1 - a2) * (P : Int) + (b1 - b2) := by omega
  by_cases hEq : P = 1
  · have hn1 : n = 1 := by omega
    subst hn1; subst hEq; exact hAt1
  · have hPos : (0 : Int) < (P : Int) - 1 := by omega
    have hMul1 : 0 <= ((P : Int) - (n : Int)) * ((a1 - a2) * 1 + (b1 - b2)) :=
      Int.mul_nonneg (by omega) hD1
    have hMul2 : 0 <= ((n : Int) - 1) * ((a1 - a2) * (P : Int) + (b1 - b2)) :=
      Int.mul_nonneg (by omega) hDP
    have hSum : 0 <= ((P : Int) - (n : Int)) * ((a1 - a2) * 1 + (b1 - b2)) +
                     ((n : Int) - 1) * ((a1 - a2) * (P : Int) + (b1 - b2)) :=
      Int.add_nonneg hMul1 hMul2
    have hAlg : ((P : Int) - (n : Int)) * ((a1 - a2) * 1 + (b1 - b2)) +
                ((n : Int) - 1) * ((a1 - a2) * (P : Int) + (b1 - b2)) =
                ((P : Int) - 1) * ((a1 - a2) * (n : Int) + (b1 - b2)) := by
      have t1 : ((P : Int) - (n : Int)) * (a1 - a2) + ((n : Int) - 1) * ((a1 - a2) * (P : Int)) =
                ((P : Int) - 1) * ((a1 - a2) * (n : Int)) := by
        have l1 : ((P : Int) - (n : Int)) * (a1 - a2) = (P : Int) * (a1 - a2) - (n : Int) * (a1 - a2) :=
          Int.sub_mul _ _ _
        have l2 : ((n : Int) - 1) * ((a1 - a2) * (P : Int)) = (n : Int) * ((a1 - a2) * (P : Int)) - 1 * ((a1 - a2) * (P : Int)) :=
          Int.sub_mul _ _ _
        have l3 : ((P : Int) - 1) * ((a1 - a2) * (n : Int)) = (P : Int) * ((a1 - a2) * (n : Int)) - 1 * ((a1 - a2) * (n : Int)) :=
          Int.sub_mul _ _ _
        rw [l1, l2, l3, Int.one_mul, Int.one_mul]
        have c1 : (P : Int) * (a1 - a2) = (a1 - a2) * (P : Int) := Int.mul_comm _ _
        have c2 : (n : Int) * (a1 - a2) = (a1 - a2) * (n : Int) := Int.mul_comm _ _
        have c3 : (n : Int) * ((a1 - a2) * (P : Int)) = (P : Int) * ((a1 - a2) * (n : Int)) := by
          rw [<- Int.mul_assoc, Int.mul_comm (n : Int) (a1 - a2), Int.mul_assoc, Int.mul_comm (n : Int) (P : Int), <- Int.mul_assoc, Int.mul_comm (a1 - a2) (P : Int), Int.mul_assoc]
        omega
      have t2 : ((P : Int) - (n : Int)) * (b1 - b2) + ((n : Int) - 1) * (b1 - b2) = ((P : Int) - 1) * (b1 - b2) := by
        rw [<- Int.add_mul]; congr 1; omega
      rw [Int.mul_add, Int.mul_add, Int.mul_add, Int.mul_one]
      omega
    rw [hAlg] at hSum
    have hNonNeg : 0 <= (a1 - a2) * (n : Int) + (b1 - b2) := by
      by_cases hge : 0 <= (a1 - a2) * (n : Int) + (b1 - b2)
      · exact hge
      · exfalso
        have hFlip : 0 < ((P : Int) - 1) * (-((a1 - a2) * (n : Int) + (b1 - b2))) :=
          Int.mul_pos hPos (by omega)
        rw [Int.mul_neg] at hFlip
        omega
    have hSub : (a1 - a2) * (n : Int) = a1 * (n : Int) - a2 * (n : Int) := Int.sub_mul _ _ _
    omega

-- =============================================================================
-- B25 [M] W1: Latest-writer initialization coverage soundness
-- =============================================================================

/-- A 2D strided buffer view (Section 6.2): byte offset `off`, row stride `stride`, row byte
    width `rb`, row mode (`0 = const`, `1 = n`, `2 = 1`), constant rows `constRows`,
    representation tag `rep`, and unit alignment `unit`. -/
structure BufView where
  off : Nat
  stride : Nat
  rb : Nat
  mode : Nat
  constRows : Nat
  rep : Nat
  unit : Nat

/-- Row count of view `v` at token count `n`. -/
def viewRowsAt (v : BufView) (n : Nat) : Nat :=
  if v.mode = 1 then n else if v.mode = 2 then 1 else v.constRows

/-- Byte `p` lies in row `row` of view `v` at token count `n`. -/
def viewContainsRowByte (v : BufView) (n row p : Nat) : Prop :=
  row < viewRowsAt v n /\ inRange (v.off + row * v.stride) v.rb p

/-- Byte `p` is addressed by some row of view `v` at token count `n`. -/
def viewContainsByte (v : BufView) (n p : Nat) : Prop :=
  exists row, viewContainsRowByte v n row p

/-- Exact validator coverage predicate for write `w` covering read `r` (Section 6.3, Predicate 3):
    same representation, same stride, same alignment unit, aligned offset shift, byte span within
    each row, and `viewRowsAt w >= viewRowsAt r` at both endpoints `n = 1` and `n = P`. -/
def writeCoversRead (w r : BufView) (P : Nat) : Prop :=
  w.rep = r.rep /\
  w.stride = r.stride /\
  w.unit = r.unit /\
  w.off <= r.off /\
  r.off + r.rb <= w.off + w.rb /\
  (r.off - w.off) % r.unit = 0 /\
  viewRowsAt r 1 <= viewRowsAt w 1 /\
  viewRowsAt r P <= viewRowsAt w P

/-- Disjointness of a newer write `w` from read `r` across all `n in [1, P]`. -/
def writeDisjointFromRead (w r : BufView) (P : Nat) : Prop :=
  forall n p, 1 <= n -> n <= P -> Not (viewContainsByte w n p /\ viewContainsByte r n p)

/-- Latest-writer scan over the up-to-16 prior writes in newest-first order `ws`:
    accepted iff the first write in `ws` not disjoint from `r` covers `r`. -/
def latestWriterAccepted : List BufView -> BufView -> Nat -> Prop
  | [], _, _ => False
  | w :: rest, r, P =>
      writeCoversRead w r P \/ (writeDisjointFromRead w r P /\ latestWriterAccepted rest r P)

private theorem viewRowsAt_affine (v : BufView) :
    exists a b, forall n, (viewRowsAt v n : Int) = affineFn a b n := by
  by_cases h1 : v.mode = 1
  · exact ⟨1, 0, fun n => by simp [viewRowsAt, h1, affineFn]⟩
  · by_cases h2 : v.mode = 2
    · exact ⟨0, 1, fun n => by simp [viewRowsAt, h2, affineFn]⟩
    · exact ⟨0, (v.constRows : Int), fun n => by simp [viewRowsAt, h1, h2, affineFn]⟩

private theorem viewRowsAt_mono (w r : BufView) (P n : Nat) (h1 : 1 <= n) (h2 : n <= P)
    (hr1 : viewRowsAt r 1 <= viewRowsAt w 1) (hrP : viewRowsAt r P <= viewRowsAt w P) :
    viewRowsAt r n <= viewRowsAt w n := by
  obtain ⟨aw, bw, hw⟩ := viewRowsAt_affine w
  obtain ⟨ar, br, hr⟩ := viewRowsAt_affine r
  have hAt1 : affineFn ar br 1 <= affineFn aw bw 1 := by
    rw [<- hw 1, <- hr 1]; omega
  have hAtP : affineFn ar br P <= affineFn aw bw P := by
    rw [<- hw P, <- hr P]; omega
  have hAtN := affine_rows_endpoints aw bw ar br P n h1 h2 hAt1 hAtP
  rw [<- hw n, <- hr n] at hAtN
  omega

/-- B25 [M] W1: Latest-writer initialization coverage soundness: if the latest-writer scan
    accepts `ws` (newest-first) for read `r`, then `ws` splits as `pre ++ w :: suf` where:
    (1) every newer write `w0 ∈ pre` is completely disjoint from `r` for all `n in [1, P]`, so
        `w` is the exact latest writer touching any byte of `r`;
    (2) `w` satisfies `writeCoversRead w r P`; and
    (3) for every `n in [1, P]`, every read row `row` and every byte `p` in row `row` of `r`,
        `p` lies inside the matching written row `row` of `w` with identical representation,
        stride, alignment unit, and block-grid offset alignment. -/
theorem init_coverage_sound (ws : List BufView) (r : BufView) (P : Nat)
    (hAcc : latestWriterAccepted ws r P) :
    exists pre w suf,
      ws = pre ++ w :: suf /\
      (forall w0, w0 ∈ pre -> writeDisjointFromRead w0 r P) /\
      writeCoversRead w r P /\
      forall n row p, 1 <= n -> n <= P -> viewContainsRowByte r n row p ->
        viewContainsRowByte w n row p /\
        w.rep = r.rep /\ w.stride = r.stride /\ w.unit = r.unit /\
        (r.off - w.off) % r.unit = 0 := by
  induction ws with
  | nil => exact False.elim hAcc
  | cons w rest ih =>
    cases hAcc with
    | inl hCov =>
      refine ⟨[], w, rest, rfl, ?_, hCov, ?_⟩
      · intro _ h; cases h
      · intro n row p hn1 hnP ⟨hrow, hp⟩
        obtain ⟨hRep, hStr, hUnit, hOff, hEnd, hMod, hr1, hrP⟩ := hCov
        have hRows := viewRowsAt_mono w r P n hn1 hnP hr1 hrP
        have hInW : viewContainsRowByte w n row p := by
          refine ⟨Nat.lt_of_lt_of_le hrow hRows, ?_⟩
          unfold inRange at hp ⊢
          rw [hStr]
          omega
        exact ⟨hInW, hRep, hStr, hUnit, hMod⟩
    | inr hLater =>
      obtain ⟨pre, w', suf, hSplit, hPreDisj, hCov, hBytes⟩ := ih hLater.2
      refine ⟨w :: pre, w', suf, by rw [hSplit]; rfl, ?_, hCov, hBytes⟩
      intro w0 hw0
      cases hw0 with
      | head => exact hLater.1
      | tail _ hMem => exact hPreDisj w0 hMem

-- =============================================================================
-- B26 [M] W1: Buffer view and tensor view bounds (all row modes & layouts 0..3)
-- =============================================================================

/-- Section 4.3 interleaved quant byte index for `(r, b, i)` with `R in {4, 8}`, `C | Bq`. -/
def layoutInterleaveByte (r b i nb Bq R C : Nat) : Nat :=
  let rg := r / R
  let lane := r % R
  let cg := i / C
  let ci := i % C
  let ncg := Bq / C
  ((((rg * nb + b) * ncg + cg) * R + lane) * C + ci)

/-- Section 4.3 interleaved FP16 scale index for `(r, b)`. -/
def layoutScaleIdx (r b nb R : Nat) : Nat :=
  let rg := r / R
  let lane := r % R
  (rg * nb + b) * R + lane

/-- Number of row groups `ceil(rows / R)`. -/
def rowGroupCount (rows R : Nat) : Nat :=
  (rows + R - 1) / R

/-- B26 [M] W1: View bounds soundness covering:
    (1) Buffer views in ALL three row modes (`0 = const`, `1 = n`, `2 = 1`): if accepted at
        `n = 1` and `n = P`, every byte of every row lies inside `[0, bufSize)` for every `n in [1, P]`;
    (2) Tensor row and column slice bounds: accepted `(rowOff, rows, colOff, cols)` lies strictly
        inside `[0, tRows) x [0, tCols)`;
    (3) Layout 0 (contiguous row-major), Layouts 1/2 (interleaved quant array and FP16 scale array
        of Section 4.3), and Layout 3 (quantized payload + per-superblock header/scale array):
        every addressed byte lies inside its respective tensor array. -/
theorem view_in_bounds
    (v : BufView) (bufSize P n row byteInRow : Nat)
    (hnP : n <= P)
    (hBufMode : v.mode = 0 \/ v.mode = 1 \/ v.mode = 2)
    (hRowFit1 : viewRowsAt v 1 = 0 \/ v.off + (viewRowsAt v 1 - 1) * v.stride + v.rb <= bufSize)
    (hRowFitP : viewRowsAt v P = 0 \/ v.off + (viewRowsAt v P - 1) * v.stride + v.rb <= bufSize)
    (hRow : row < viewRowsAt v n) (hByte : byteInRow < v.rb)
    -- Tensor row/col slice
    (tRows tCols rowOff rows colOff cols rLocal cLocal : Nat)
    (hRowSlice : rowOff + rows <= tRows) (hColSlice : colOff + cols <= tCols)
    (hrL : rLocal < rows) (hcL : cLocal < cols)
    -- Layout 0 contiguous row-major
    (rowSize l0Byte : Nat) (hl0 : l0Byte < rowSize)
    -- Layouts 1 & 2 interleaved quant + scale arrays
    (nb Bq R C b i : Nat) (hR : R = 4 \/ R = 8) (hCpos : 0 < C) (hCdiv : Bq % C = 0)
    (hb : b < nb) (hi : i < Bq)
    -- Layout 3 quant + header/scale arrays
    (qBlockBytes hBlockBytes qb hbByte : Nat) (hqb : qb < qBlockBytes) (hhb : hbByte < hBlockBytes) :
    -- (1) Buffer view byte in bounds
    v.off + row * v.stride + byteInRow < bufSize /\
    -- (2) Tensor row & column indices in bounds
    rowOff + rLocal < tRows /\ colOff + cLocal < tCols /\
    -- (3a) Layout 0 contiguous byte in bounds
    (rowOff + rLocal) * rowSize + l0Byte < tRows * rowSize /\
    -- (3b) Layouts 1 & 2 interleaved quant byte and FP16 scale byte in bounds
    layoutInterleaveByte (rowOff + rLocal) b i nb Bq R C < rowGroupCount tRows R * R * nb * Bq /\
    2 * layoutScaleIdx (rowOff + rLocal) b nb R + 2 <= 2 * (rowGroupCount tRows R * R * nb) /\
    -- (3c) Layout 3 quant byte and header/scale byte in bounds
    ((rowOff + rLocal) * nb + b) * qBlockBytes + qb < tRows * nb * qBlockBytes /\
    ((rowOff + rLocal) * nb + b) * hBlockBytes + hbByte < tRows * nb * hBlockBytes := by
  have hrAbs : rowOff + rLocal < tRows := by omega
  have hcAbs : colOff + cLocal < tCols := by omega
  have hBufOk : v.off + row * v.stride + byteInRow < bufSize := by
    have hMax : viewRowsAt v n <= max (viewRowsAt v 1) (viewRowsAt v P) := by
      rcases hBufMode with hm0 | hm1 | hm2
      · simp [viewRowsAt, hm0]
      · simp [viewRowsAt, hm1]; omega
      · simp [viewRowsAt, hm2]
    have hRowLt1P : row < viewRowsAt v 1 \/ row < viewRowsAt v P := by omega
    rcases hRowLt1P with h1 | hP
    · rcases hRowFit1 with hz | hf
      · omega
      · have hle : row <= viewRowsAt v 1 - 1 := by omega
        have hmul : row * v.stride <= (viewRowsAt v 1 - 1) * v.stride := Nat.mul_le_mul_right v.stride hle
        omega
    · rcases hRowFitP with hz | hf
      · omega
      · have hle : row <= viewRowsAt v P - 1 := by omega
        have hmul : row * v.stride <= (viewRowsAt v P - 1) * v.stride := Nat.mul_le_mul_right v.stride hle
        omega
  have hL0 : (rowOff + rLocal) * rowSize + l0Byte < tRows * rowSize := by
    have hStep : (rowOff + rLocal + 1) * rowSize <= tRows * rowSize :=
      Nat.mul_le_mul_right rowSize hrAbs
    rw [Nat.add_mul, Nat.one_mul] at hStep
    omega
  have hRpos : 0 < R := by omega
  have hRgLt : (rowOff + rLocal) / R < rowGroupCount tRows R := by
    unfold rowGroupCount
    have hDiv : (rowOff + rLocal) + R <= tRows + R - 1 := by omega
    have hMono : ((rowOff + rLocal) + R) / R <= (tRows + R - 1) / R := Nat.div_le_div_right hDiv
    rw [Nat.add_div_right _ hRpos] at hMono
    omega
  have hLaneLt : (rowOff + rLocal) % R < R := Nat.mod_lt _ hRpos
  have hNcgEq : (Bq / C) * C = Bq := by
    have h := Nat.div_add_mod Bq C
    rw [hCdiv, Nat.add_zero, Nat.mul_comm] at h
    exact h
  have hCgLt : i / C < Bq / C := by
    have h1 : (i / C) * C <= i := by
      rw [Nat.mul_comm]; exact Nat.mul_div_le i C
    by_cases hlt : i / C < Bq / C
    · exact hlt
    · exfalso
      have h2 : Bq / C <= i / C := by omega
      have h3 : (Bq / C) * C <= (i / C) * C := Nat.mul_le_mul_right C h2
      rw [hNcgEq] at h3
      omega
  have hCiLt : i % C < C := Nat.mod_lt _ hCpos
  have hInterleave : layoutInterleaveByte (rowOff + rLocal) b i nb Bq R C < rowGroupCount tRows R * R * nb * Bq := by
    unfold layoutInterleaveByte
    dsimp only
    let rg := (rowOff + rLocal) / R
    let lane := (rowOff + rLocal) % R
    let cg := i / C
    let ci := i % C
    let ncg := Bq / C
    let G := rowGroupCount tRows R
    have h1 : rg * nb + b < G * nb := by
      have hs : (rg + 1) * nb <= G * nb := Nat.mul_le_mul_right nb hRgLt
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have h2 : (rg * nb + b) * ncg + cg < G * nb * ncg := by
      have hs : (rg * nb + b + 1) * ncg <= (G * nb) * ncg := Nat.mul_le_mul_right ncg h1
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have h3 : ((rg * nb + b) * ncg + cg) * R + lane < G * nb * ncg * R := by
      have hs : (((rg * nb + b) * ncg + cg) + 1) * R <= (G * nb * ncg) * R := Nat.mul_le_mul_right R h2
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have h4 : (((rg * nb + b) * ncg + cg) * R + lane) * C + ci < G * nb * ncg * R * C := by
      have hs : ((((rg * nb + b) * ncg + cg) * R + lane) + 1) * C <= (G * nb * ncg * R) * C := Nat.mul_le_mul_right C h3
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have hRearr : G * nb * ncg * R * C = G * R * nb * Bq := by
      calc G * nb * ncg * R * C
          = G * nb * (ncg * R) * C := by rw [Nat.mul_assoc (G * nb) ncg R]
        _ = G * nb * (R * ncg) * C := by rw [Nat.mul_comm ncg R]
        _ = G * nb * R * ncg * C := by rw [<- Nat.mul_assoc (G * nb) R ncg]
        _ = G * (nb * R) * ncg * C := by rw [Nat.mul_assoc G nb R]
        _ = G * (R * nb) * ncg * C := by rw [Nat.mul_comm nb R]
        _ = G * R * nb * ncg * C := by rw [<- Nat.mul_assoc G R nb]
        _ = G * R * nb * (ncg * C) := by rw [Nat.mul_assoc (G * R * nb) ncg C]
        _ = G * R * nb * Bq := by rw [hNcgEq]
    rw [hRearr] at h4
    exact h4
  have hScale : 2 * layoutScaleIdx (rowOff + rLocal) b nb R + 2 <= 2 * (rowGroupCount tRows R * R * nb) := by
    unfold layoutScaleIdx
    dsimp only
    let rg := (rowOff + rLocal) / R
    let lane := (rowOff + rLocal) % R
    let G := rowGroupCount tRows R
    have h1 : rg * nb + b < G * nb := by
      have hs : (rg + 1) * nb <= G * nb := Nat.mul_le_mul_right nb hRgLt
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have h2 : (rg * nb + b) * R + lane < G * nb * R := by
      have hs : (rg * nb + b + 1) * R <= (G * nb) * R := Nat.mul_le_mul_right R h1
      rw [Nat.add_mul, Nat.one_mul] at hs; omega
    have hRearr : G * nb * R = G * R * nb := by
      rw [Nat.mul_assoc, Nat.mul_comm nb R, <- Nat.mul_assoc]
    rw [hRearr] at h2
    change 2 * ((rg * nb + b) * R + lane) + 2 <= 2 * (G * R * nb)
    omega
  have hBlkIdx : (rowOff + rLocal) * nb + b < tRows * nb := by
    have hs : (rowOff + rLocal + 1) * nb <= tRows * nb := Nat.mul_le_mul_right nb hrAbs
    rw [Nat.add_mul, Nat.one_mul] at hs; omega
  have hL3Q : ((rowOff + rLocal) * nb + b) * qBlockBytes + qb < tRows * nb * qBlockBytes := by
    have hs : (((rowOff + rLocal) * nb + b) + 1) * qBlockBytes <= (tRows * nb) * qBlockBytes :=
      Nat.mul_le_mul_right qBlockBytes hBlkIdx
    rw [Nat.add_mul, Nat.one_mul] at hs; omega
  have hL3H : ((rowOff + rLocal) * nb + b) * hBlockBytes + hbByte < tRows * nb * hBlockBytes := by
    have hs : (((rowOff + rLocal) * nb + b) + 1) * hBlockBytes <= (tRows * nb) * hBlockBytes :=
      Nat.mul_le_mul_right hBlockBytes hBlkIdx
    rw [Nat.add_mul, Nat.one_mul] at hs; omega
  exact ⟨hBufOk, hrAbs, hcAbs, hL0, hInterleave, hScale, hL3Q, hL3H⟩

-- =============================================================================
-- B30 [M] W1: Attention tile cover (exact bijection with [0, L), ascending)
-- =============================================================================

/-- Number of 64-key tiles covering `L` visible keys. -/
def tileCount (L : Nat) : Nat :=
  (L + 63) / 64

/-- Number of valid keys in tile `t` out of `L` visible keys. -/
def tileLen (L t : Nat) : Nat :=
  min 64 (L - 64 * t)

/-- B30 [M] W1: Every visible key `j < L` is visited by a unique pair `(t, k)` with
    `t < tileCount L` and `k < tileLen L t`, conversely EVERY visited pair `(t, k)` stays
    strictly in bounds `64 * t + k < L`, and lexicographic `(t, k)` order is strictly ascending. -/
theorem tile_cover (L : Nat) :
    (forall j, j < L ->
      exists t k, t < tileCount L /\ k < tileLen L t /\ 64 * t + k = j /\
        forall t' k', t' < tileCount L -> k' < tileLen L t' -> 64 * t' + k' = j ->
          t' = t /\ k' = k) /\
    (forall t k, t < tileCount L -> k < tileLen L t -> 64 * t + k < L) /\
    (forall t1 k1 t2 k2, k1 < 64 -> k2 < 64 ->
      (t1 < t2 \/ (t1 = t2 /\ k1 < k2)) -> 64 * t1 + k1 < 64 * t2 + k2) := by
  refine ⟨?_, ?_, ?_⟩
  · intro j hj
    refine ⟨j / 64, j % 64, ?_, ?_, ?_, ?_⟩
    · unfold tileCount; omega
    · unfold tileLen; omega
    · omega
    · intro t' k' _ hk' heq
      unfold tileLen at hk'
      omega
  · intro t k ht hk
    unfold tileCount at ht
    unfold tileLen at hk
    omega
  · intro t1 k1 t2 k2 hk1 hk2 hlt
    omega

-- =============================================================================
-- B32 [M] W1: Role writes completeness (1D spans, 2D strided cover, and publication)
-- =============================================================================

/-- A half-open 1D byte span `[lo, hi)`. -/
structure ByteSpan where
  lo : Nat
  hi : Nat

/-- Validator sorted-span sweep (`spans_cover_all` in `ampk_plan_ops.c`). -/
def spansCoverFrom (reach target : Nat) : List ByteSpan -> Prop
  | [] => target <= reach
  | sp :: rest =>
      if target <= reach then True
      else sp.lo <= reach /\ spansCoverFrom (max reach sp.hi) target rest

/-- Validator 1D cover check on `[0, size)`. -/
def spansCoverAll (size : Nat) (sps : List ByteSpan) : Prop :=
  spansCoverFrom 0 size sps

private theorem spansCoverFrom_sound (sps : List ByteSpan) (reach target : Nat)
    (h : spansCoverFrom reach target sps) :
    forall p, reach <= p -> p < target ->
      exists sp, sp ∈ sps /\ sp.lo <= p /\ p < sp.hi := by
  induction sps generalizing reach with
  | nil =>
    intro p hp1 hp2
    simp only [spansCoverFrom] at h
    omega
  | cons sp rest ih =>
    intro p hp1 hp2
    simp only [spansCoverFrom] at h
    have hnot : Not (target <= reach) := by omega
    rw [ite_eq_right (fun hc => False.elim (hnot hc))] at h
    obtain ⟨hLo, hRest⟩ := h
    by_cases hpHi : p < sp.hi
    · exact ⟨sp, List.Mem.head _, Nat.le_trans hLo hp1, hpHi⟩
    · have hge : max reach sp.hi <= p := by omega
      obtain ⟨sp', hMem, h1, h2⟩ := ih (max reach sp.hi) hRest p hge hp2
      exact ⟨sp', List.Mem.tail _ hMem, h1, h2⟩

/-- A 2D strided role write slice covering rows `[rowLo, rowHi)` and row bytes `[colLo, colHi)`. -/
structure StridedSpan where
  rowLo : Nat
  rowHi : Nat
  colLo : Nat
  colHi : Nat

/-- Validator 2D strided cover check (`check_strided_cover` in `ampk_plan_ops.c`): for every
    row `r < totalRows`, the column spans of writes covering row `r` cover `[0, rowBytes)`. -/
def stridedCoverAll (totalRows rowBytes : Nat) (ws : List StridedSpan) : Prop :=
  forall r, r < totalRows ->
    spansCoverAll rowBytes
      (ws.filterMap (fun w => if w.rowLo <= r && r < w.rowHi then some ⟨w.colLo, w.colHi⟩ else none))

private theorem mem_filterMap_strided (ws : List StridedSpan) (r : Nat) (sp : ByteSpan)
    (hMem : sp ∈ ws.filterMap (fun w => if w.rowLo <= r && r < w.rowHi then some ⟨w.colLo, w.colHi⟩ else none)) :
    exists w, w ∈ ws /\ w.rowLo <= r /\ r < w.rowHi /\ sp = ⟨w.colLo, w.colHi⟩ := by
  induction ws with
  | nil => cases hMem
  | cons w tl ih =>
    simp only [List.filterMap] at hMem
    by_cases hc : (w.rowLo <= r && r < w.rowHi) = true
    · rw [hc] at hMem
      simp only [ite_true] at hMem
      cases hMem with
      | head =>
        have hAnd : w.rowLo <= r /\ r < w.rowHi := by
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; exact hc
        exact ⟨w, List.Mem.head _, hAnd.1, hAnd.2, rfl⟩
      | tail _ hIn =>
        obtain ⟨w', hIn', h1, h2, hEq⟩ := ih hIn
        exact ⟨w', List.Mem.tail _ hIn', h1, h2, hEq⟩
    · have hFalse : (w.rowLo <= r && r < w.rowHi) = false := by cases h : (w.rowLo <= r && r < w.rowHi) <;> simp_all
      rw [hFalse] at hMem
      simp only [Bool.false_eq_true, ite_false] at hMem
      obtain ⟨w', hIn', h1, h2, hEq⟩ := ih hMem
      exact ⟨w', List.Mem.tail _ hIn', h1, h2, hEq⟩

/-- An op-indexed 1D role write event `(opIdx, span)` in a program. -/
structure OpByteWrite where
  opIdx : Nat
  span : ByteSpan

/-- An op-indexed 2D strided role write event `(opIdx, slice)` in a program. -/
structure OpStridedWrite where
  opIdx : Nat
  slice : StridedSpan

/-- Validator write-before-read schedule check: every role write op completes before every
    dependent read op index in `readOps`. -/
def writesBeforeReads (writeOps readOps : List Nat) : Prop :=
  forall w r, w ∈ writeOps -> r ∈ readOps -> w < r

private theorem mem_map_span (ws : List OpByteWrite) (sp : ByteSpan)
    (h : sp ∈ ws.map OpByteWrite.span) :
    exists ew, ew ∈ ws /\ ew.span = sp := by
  induction ws with
  | nil => cases h
  | cons a tl ih =>
    simp only [List.map] at h
    cases h with
    | head => exact ⟨a, List.Mem.head _, rfl⟩
    | tail _ hm =>
      obtain ⟨ew, hIn, hEq⟩ := ih hm
      exact ⟨ew, List.Mem.tail _ hIn, hEq⟩

private theorem mem_map_slice (ws : List OpStridedWrite) (sl : StridedSpan)
    (h : sl ∈ ws.map OpStridedWrite.slice) :
    exists ew, ew ∈ ws /\ ew.slice = sl := by
  induction ws with
  | nil => cases h
  | cons a tl ih =>
    simp only [List.map] at h
    cases h with
    | head => exact ⟨a, List.Mem.head _, rfl⟩
    | tail _ hm =>
      obtain ⟨ew, hIn, hEq⟩ := ih hm
      exact ⟨ew, List.Mem.tail _ hIn, hEq⟩

private theorem mem_map_op1 (ws : List OpByteWrite) (ew : OpByteWrite) (h : ew ∈ ws) :
    ew.opIdx ∈ ws.map OpByteWrite.opIdx := by
  induction ws with
  | nil => cases h
  | cons a tl ih =>
    cases h with
    | head => exact List.Mem.head _
    | tail _ hm => exact List.Mem.tail _ (ih hm)

private theorem mem_map_op2 (ws : List OpStridedWrite) (ew : OpStridedWrite) (h : ew ∈ ws) :
    ew.opIdx ∈ ws.map OpStridedWrite.opIdx := by
  induction ws with
  | nil => cases h
  | cons a tl ih =>
    cases h with
    | head => exact List.Mem.head _
    | tail _ hm => exact List.Mem.tail _ (ih hm)

/-- B32 [M] W1: Role writes completeness covering both 1D span cover (`spansCoverAll`) and 2D
    strided cover (`stridedCoverAll`), derived over op-indexed program write events:
    (1) for every byte `p < size` and every dependent read op `rd ∈ readOps1`, there exists a
        1D write event `ew ∈ ws1` covering `p` that executed strictly before `rd` (`ew.opIdx < rd`);
    (2) for every `(r, c)` with `r < totalRows, c < rowBytes` and every dependent read op
        `rd ∈ readOps2`, there exists a 2D strided write event `ew ∈ ws2` covering `(r, c)` that
        executed strictly before `rd` (`ew.opIdx < rd`).
    (As stated in Appendix B32, executor-level failure and non-final-chunk publication suppression
    are executor assumptions rather than static checker predicates.) -/
theorem role_writes_complete
    (size : Nat) (ws1 : List OpByteWrite) (readOps1 : List Nat)
    (h1D : spansCoverAll size (ws1.map OpByteWrite.span))
    (hOrd1 : writesBeforeReads (ws1.map OpByteWrite.opIdx) readOps1)
    (totalRows rowBytes : Nat) (ws2 : List OpStridedWrite) (readOps2 : List Nat)
    (h2D : stridedCoverAll totalRows rowBytes (ws2.map OpStridedWrite.slice))
    (hOrd2 : writesBeforeReads (ws2.map OpStridedWrite.opIdx) readOps2) :
    (forall p, p < size ->
      exists ew, ew ∈ ws1 /\ ew.span.lo <= p /\ p < ew.span.hi /\
        forall rd, rd ∈ readOps1 -> ew.opIdx < rd) /\
    (forall r c, r < totalRows -> c < rowBytes ->
      exists ew, ew ∈ ws2 /\ ew.slice.rowLo <= r /\ r < ew.slice.rowHi /\
        ew.slice.colLo <= c /\ c < ew.slice.colHi /\
        forall rd, rd ∈ readOps2 -> ew.opIdx < rd) := by
  constructor
  · intro p hp
    obtain ⟨sp, hMem, h1, h2⟩ := spansCoverFrom_sound _ 0 size h1D p (Nat.zero_le p) hp
    obtain ⟨ew, hIn, hEq⟩ := mem_map_span ws1 sp hMem
    rw [<- hEq] at h1 h2
    exact ⟨ew, hIn, h1, h2, fun rd hRd => hOrd1 ew.opIdx rd (mem_map_op1 ws1 ew hIn) hRd⟩
  · intro r c hr hc
    obtain ⟨sp, hMem, h1, h2⟩ := spansCoverFrom_sound _ 0 rowBytes (h2D r hr) c (Nat.zero_le c) hc
    obtain ⟨sl, hSlMem, hrl, hrh, hEqSp⟩ := mem_filterMap_strided _ r sp hMem
    subst hEqSp
    obtain ⟨ew, hIn, hEqSl⟩ := mem_map_slice ws2 sl hSlMem
    rw [<- hEqSl] at hrl hrh h1 h2
    exact ⟨ew, hIn, hrl, hrh, h1, h2, fun rd hRd => hOrd2 ew.opIdx rd (mem_map_op2 ws2 ew hIn) hRd⟩

-- =============================================================================
-- B33 [M] W1: STEP prefill vs sequential append row equivalence (NON-VACUOUS!)
-- =============================================================================

/-- Abstract row payload and mask values for logical STEP execution. -/
abbrev RowVal := Nat
abbrev MaskVal := Nat

/-- KV cache state indexed by `(layer, pos)`. -/
abbrev KVCache := Nat -> Nat -> RowVal

/-- Read-only encoder KV (Whisper cross-attention). -/
abbrev EncKV := Nat -> RowVal

/-- Logical activation buffer state indexed by `(bufId, row)`. -/
abbrev BufState := Nat -> Nat -> RowVal

/-- Predicate 7 row-band layout descriptor: each activation view in `STEP` has `off + rb <= stride`
    (so distinct rows `0..n-1` occupy disjoint row bands). -/
structure RowBand where
  off : Nat
  rb : Nat
  stride : Nat
  hBand : off + rb <= stride

/-- A non-terminal STEP op satisfying Predicate 7 (Section 6.3):
    - `rowLocal`: row-wise op (`EMBED`, `RMS_NORM`, `ROPE`, `MATMUL`, `SWIGLU`, `ADD`, etc.) whose
      output on row `i` depends only on input buffer rows `i`, token `toks i`, position `pos + i`,
      and read-only `enc`; writes row band `band`;
    - `kvWrite`: writes `src` row `i` into KV cache `(layer, pos + i)` (one per layer);
    - `causalAttn`: causal attention for `layer` (at most one per layer, after its `kvWrite`),
      whose row `i` output depends only on `src` row `i` and KV cache positions `<= pos + i`. -/
inductive StepOp where
  | rowLocal (dst : Nat) (band : RowBand)
      (fn : (Nat -> RowVal) -> Nat -> Nat -> EncKV -> RowVal) : StepOp
  | kvWrite (layer : Nat) (src : Nat) : StepOp
  | causalAttn (layer : Nat) (src : Nat) (dst : Nat) (band : RowBand)
      (fn : RowVal -> (Nat -> RowVal) -> Nat -> RowVal) : StepOp

/-- Causal dependence property on a `causalAttn` kernel: output at position `qPos` depends
    only on query `q` and KV cache entries at positions `p <= qPos`. -/
def isCausalFn (fn : RowVal -> (Nat -> RowVal) -> Nat -> RowVal) : Prop :=
  forall q kv1 kv2 qPos, (forall p, p <= qPos -> kv1 p = kv2 p) -> fn q kv1 qPos = fn q kv2 qPos

/-- Prefix dependence property on `LOGIT_RULES`: mask depends only on logits and committed
    token history positions `p < histLen` (Section 7.2 / Appendix B33). -/
def isHistoryPrefixFn (rulesFn : RowVal -> (Nat -> Nat) -> Nat -> MaskVal) : Prop :=
  forall lg h1 h2 len, (forall p, p < len -> h1 p = h2 p) -> rulesFn lg h1 len = rulesFn lg h2 len

/-- Predicate 7 static dataflow validity on a `STEP` op list:
    - each layer has at most one `kvWrite` (before its `causalAttn`);
    - each layer has at most one `causalAttn`, which must follow that layer's `kvWrite` and be causal. -/
def opsDataflowValid (written attnDone : Nat -> Prop) : List StepOp -> Prop
  | [] => True
  | StepOp.rowLocal _ _ _ :: rest => opsDataflowValid written attnDone rest
  | StepOp.kvWrite layer _ :: rest =>
      Not (written layer) /\ opsDataflowValid (fun l => l = layer \/ written l) attnDone rest
  | StepOp.causalAttn layer _ _ _ fn :: rest =>
      written layer /\ Not (attnDone layer) /\ isCausalFn fn /\
      opsDataflowValid written (fun l => l = layer \/ attnDone l) rest

/-- Execution state during one `STEP` invocation. -/
structure StepState where
  buf : BufState
  kv : KVCache

/-- Execute one `StepOp` over rows `0 .. n-1` starting at position `pos`. -/
def execOp (op : StepOp) (enc : EncKV) (toks : Nat -> Nat) (pos n : Nat) (st : StepState) : StepState :=
  match op with
  | StepOp.rowLocal dst _ fn =>
      { buf := fun b i => if b = dst /\ i < n then fn (fun k => st.buf k i) (toks i) (pos + i) enc else st.buf b i
        kv := st.kv }
  | StepOp.kvWrite layer src =>
      { buf := st.buf
        kv := fun l p => if l = layer /\ pos <= p /\ p < pos + n then st.buf src (p - pos) else st.kv l p }
  | StepOp.causalAttn layer src dst _ fn =>
      { buf := fun b i => if b = dst /\ i < n then fn (st.buf src i) (fun p => st.kv layer p) (pos + i) else st.buf b i
        kv := st.kv }

/-- Execute a list of `StepOp`s sequentially. -/
def execOps (ops : List StepOp) (enc : EncKV) (toks : Nat -> Nat) (pos n : Nat) (st : StepState) : StepState :=
  match ops with
  | [] => st
  | op :: rest => execOps rest enc toks pos n (execOp op enc toks pos n st)

/-- Full `prefill(n)` run of `STEP`: runs `ops` over rows `0 .. n-1`, then terminal `LOGITS`
    on row `n - 1` and `LOGIT_RULES` on logits + history of length `pos + n`. -/
def runStep (ops : List StepOp) (enc : EncKV) (logitsBuf : Nat)
    (logitsFn : RowVal -> RowVal) (rulesFn : RowVal -> (Nat -> Nat) -> Nat -> MaskVal)
    (hist : Nat -> Nat) (pos n : Nat) (kv0 : KVCache) : KVCache × RowVal × MaskVal :=
  let st := execOps ops enc (fun i => hist (pos + i)) pos n { buf := fun _ _ => 0, kv := kv0 }
  let lg := logitsFn (st.buf logitsBuf (n - 1))
  let msk := rulesFn lg hist (pos + n)
  (st.kv, lg, msk)

/-- Sequential `append` schedule: KV cache after `k` single-token appends starting at `pos`. -/
def appendsKV (ops : List StepOp) (enc : EncKV) (hist : Nat -> Nat) (pos : Nat) : Nat -> KVCache -> KVCache
  | 0, kv0 => kv0
  | k + 1, kv0 =>
      let prev := appendsKV ops enc hist pos k kv0
      (execOps ops enc (fun i => hist (pos + k + i)) (pos + k) 1 { buf := fun _ _ => 0, kv := prev }).kv

/-- Full result of `n` (`n >= 1`) sequential `append` calls starting at `pos`. -/
def runAppends (ops : List StepOp) (enc : EncKV) (logitsBuf : Nat)
    (logitsFn : RowVal -> RowVal) (rulesFn : RowVal -> (Nat -> Nat) -> Nat -> MaskVal)
    (hist : Nat -> Nat) (pos n : Nat) (kv0 : KVCache) : KVCache × RowVal × MaskVal :=
  match n with
  | 0 => (kv0, 0, 0)
  | k + 1 =>
      let prev := appendsKV ops enc hist pos k kv0
      let st := execOps ops enc (fun i => hist (pos + k + i)) (pos + k) 1 { buf := fun _ _ => 0, kv := prev }
      let lg := logitsFn (st.buf logitsBuf 0)
      let msk := rulesFn lg hist (pos + k + 1)
      (st.kv, lg, msk)

private theorem execOp_kv_outside (op : StepOp) (enc : EncKV) (toks : Nat -> Nat) (pos n : Nat)
    (st : StepState) (l p : Nat) (hOut : p < pos \/ pos + n <= p) :
    (execOp op enc toks pos n st).kv l p = st.kv l p := by
  cases op with
  | rowLocal _ _ _ => rfl
  | causalAttn _ _ _ _ _ => rfl
  | kvWrite layer src =>
    simp only [execOp]
    have hnot : Not (l = layer /\ pos <= p /\ p < pos + n) := by omega
    exact ite_eq_right (fun hc => False.elim (hnot hc))

private theorem execOps_kv_outside (ops : List StepOp) (enc : EncKV) (toks : Nat -> Nat) (pos n : Nat)
    (st : StepState) (l p : Nat) (hOut : p < pos \/ pos + n <= p) :
    (execOps ops enc toks pos n st).kv l p = st.kv l p := by
  induction ops generalizing st with
  | nil => rfl
  | cons op rest ih =>
    simp only [execOps]
    rw [ih (execOp op enc toks pos n st), execOp_kv_outside op enc toks pos n st l p hOut]

private theorem appendsKV_outside (ops : List StepOp) (enc : EncKV) (hist : Nat -> Nat) (pos k : Nat)
    (kv0 : KVCache) (l p : Nat) (hOut : p < pos \/ pos + k <= p) :
    appendsKV ops enc hist pos k kv0 l p = kv0 l p := by
  induction k with
  | zero => rfl
  | succ k ih =>
    simp only [appendsKV]
    have hOutStep : p < pos + k \/ pos + k + 1 <= p := by omega
    rw [execOps_kv_outside ops enc _ (pos + k) 1 _ l p hOutStep]
    exact ih (by omega)

private theorem appendsKV_stable (ops : List StepOp) (enc : EncKV) (hist : Nat -> Nat) (pos j k : Nat)
    (hjk : j <= k) (kv0 : KVCache) (l p : Nat) (hp : p < pos + j) :
    appendsKV ops enc hist pos k kv0 l p = appendsKV ops enc hist pos j kv0 l p := by
  induction k with
  | zero =>
    have hj0 : j = 0 := by omega
    subst hj0; rfl
  | succ m ih =>
    by_cases hjm : j = m + 1
    · subst hjm; rfl
    · have hle : j <= m := by omega
      simp only [appendsKV]
      have hOutStep : p < pos + m \/ pos + m + 1 <= p := by omega
      rw [execOps_kv_outside ops enc _ (pos + m) 1 _ l p hOutStep]
      exact ih hle

private theorem execOps_preserves_written (ops : List StepOp) (written attnDone : Nat -> Prop)
    (hValid : opsDataflowValid written attnDone ops) (enc : EncKV) (toks : Nat -> Nat) (pos n : Nat)
    (st : StepState) (l p : Nat) (hW : written l) :
    (execOps ops enc toks pos n st).kv l p = st.kv l p := by
  induction ops generalizing written attnDone st with
  | nil => rfl
  | cons op rest ih =>
    cases op with
    | rowLocal _ _ _ =>
      exact ih written attnDone hValid (execOp _ enc toks pos n st) hW
    | causalAttn _ _ _ _ _ =>
      exact ih written (fun x => _ \/ attnDone x) hValid.2.2.2 (execOp _ enc toks pos n st) hW
    | kvWrite layer src =>
      obtain ⟨hNotW, hRest⟩ := hValid
      have hne : l ≠ layer := fun h => hNotW (h ▸ hW)
      have hStep : (execOp (StepOp.kvWrite layer src) enc toks pos n st).kv l p = st.kv l p := by
        simp only [execOp]
        have hnot : Not (l = layer /\ pos <= p /\ p < pos + n) := fun h => hne h.1
        exact ite_eq_right (fun hc => False.elim (hnot hc))
      rw [execOps, ih (fun x => x = layer \/ written x) attnDone hRest _ (Or.inr hW), hStep]

private theorem execOps_preserves_unwritten (ops : List StepOp) (enc : EncKV) (toks : Nat -> Nat)
    (pos n : Nat) (st : StepState) (l p : Nat)
    (hNoW : forall op, op ∈ ops -> match op with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) :
    (execOps ops enc toks pos n st).kv l p = st.kv l p := by
  induction ops generalizing st with
  | nil => rfl
  | cons op rest ih =>
    have hRest : forall op', op' ∈ rest -> match op' with | StepOp.kvWrite ly _ => ly ≠ l | _ => True :=
      fun op' hm => hNoW op' (List.Mem.tail _ hm)
    cases op with
    | rowLocal _ _ _ => exact ih (execOp _ enc toks pos n st) hRest
    | causalAttn _ _ _ _ _ => exact ih (execOp _ enc toks pos n st) hRest
    | kvWrite layer src =>
      have hne : layer ≠ l := hNoW (StepOp.kvWrite layer src) (List.Mem.head _)
      have hStep : (execOp (StepOp.kvWrite layer src) enc toks pos n st).kv l p = st.kv l p := by
        simp only [execOp]
        have hnot : Not (l = layer /\ pos <= p /\ p < pos + n) := fun h => hne h.1.symm
        exact ite_eq_right (fun hc => False.elim (hnot hc))
      rw [execOps, ih _ hRest, hStep]

private theorem appendsKV_unwritten (ops : List StepOp) (enc : EncKV) (hist : Nat -> Nat)
    (pos k : Nat) (kv0 : KVCache) (l p : Nat)
    (hNoW : forall op, op ∈ ops -> match op with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) :
    appendsKV ops enc hist pos k kv0 l p = kv0 l p := by
  induction k with
  | zero => rfl
  | succ m ih =>
    simp only [appendsKV]
    rw [execOps_preserves_unwritten ops enc _ (pos + m) 1 _ l p hNoW]
    exact ih

/-- Main lockstep induction invariant comparing `prefill(n)` against `n` single-token appends
    over ALL layers `l : Nat` (both layers written by `ops` and unwritten layers). -/
private theorem execOps_prefill_eq_appends
    (fullOps ops : List StepOp) (written attnDone : Nat -> Prop)
    (hValid : opsDataflowValid written attnDone ops)
    (enc : EncKV) (hist : Nat -> Nat) (pos n : Nat) (kv0 : KVCache)
    (stN : StepState) (st1 : Nat -> StepState)
    (hBuf : forall j b, j < n -> stN.buf b j = (st1 j).buf b 0)
    (hKVBase : forall l p, (p < pos \/ pos + n <= p) -> stN.kv l p = kv0 l p)
    (hKV1Out : forall j l p, j < n -> p < pos + j -> (st1 j).kv l p = appendsKV fullOps enc hist pos j kv0 l p)
    (hKVSync : forall l, written l ->
      (forall j p, j < n -> p <= pos + j -> stN.kv l p = (st1 j).kv l p) /\
      (forall j, j < n -> stN.kv l (pos + j) = appendsKV fullOps enc hist pos n kv0 l (pos + j)))
    (hKVUnw : forall l, Not (written l) ->
      forall p, stN.kv l p = kv0 l p)
    (hFinal : forall j l, j < n ->
      (execOps ops enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1 j)).kv l (pos + j) =
      appendsKV fullOps enc hist pos (j + 1) kv0 l (pos + j))
    (hUnwFull : forall l, Not (written l) ->
      (forall op, op ∈ ops -> match op with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) ->
      forall p, appendsKV fullOps enc hist pos n kv0 l p = kv0 l p) :
    (forall j b, j < n ->
      (execOps ops enc (fun r => hist (pos + r)) pos n stN).buf b j =
      (execOps ops enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1 j)).buf b 0) /\
    (forall l p,
      (execOps ops enc (fun r => hist (pos + r)) pos n stN).kv l p =
      appendsKV fullOps enc hist pos n kv0 l p) /\
    (forall l p, (p < pos \/ pos + n <= p) ->
      (execOps ops enc (fun r => hist (pos + r)) pos n stN).kv l p = kv0 l p) := by
  induction ops generalizing written attnDone stN st1 with
  | nil =>
    refine ⟨hBuf, ?_, hKVBase⟩
    intro l p
    simp only [execOps]
    by_cases hWl : written l
    · by_cases hOut : p < pos \/ pos + n <= p
      · rw [hKVBase l p hOut, appendsKV_outside fullOps enc hist pos n kv0 l p hOut]
      · have hj : p - pos < n := by omega
        have hpEq : pos + (p - pos) = p := by omega
        rw [<- hpEq]
        exact (hKVSync l hWl).2 (p - pos) hj
    · rw [hKVUnw l hWl p, hUnwFull l hWl (fun _ hm => by cases hm) p]
  | cons op rest ih =>
    cases op with
    | rowLocal dst band fn =>
      simp only [execOps]
      let stN' := execOp (StepOp.rowLocal dst band fn) enc (fun r => hist (pos + r)) pos n stN
      let st1' := fun j => execOp (StepOp.rowLocal dst band fn) enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1 j)
      have hBuf' : forall j b, j < n -> stN'.buf b j = (st1' j).buf b 0 := by
        intro j b hj
        simp only [stN', st1', execOp]
        by_cases hbd : b = dst
        · have hfn : (fun k => stN.buf k j) = (fun k => (st1 j).buf k 0) := funext (fun k => hBuf j k hj)
          simp [hbd, hj, hfn]
        · simp [hbd, hBuf j b hj]
      have hUnwRest : forall l, Not (written l) ->
          (forall op', op' ∈ rest -> match op' with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) ->
          forall p, appendsKV fullOps enc hist pos n kv0 l p = kv0 l p := by
        intro l hnw hno p
        apply hUnwFull l hnw
        intro op' hm
        cases hm with
        | head => trivial
        | tail _ hIn => exact hno op' hIn
      exact ih written attnDone hValid stN' st1' hBuf' hKVBase hKV1Out hKVSync hKVUnw hFinal hUnwRest
    | kvWrite layer src =>
      obtain ⟨hNotW, hRest⟩ := hValid
      simp only [execOps]
      let stN' := execOp (StepOp.kvWrite layer src) enc (fun r => hist (pos + r)) pos n stN
      let st1' := fun j => execOp (StepOp.kvWrite layer src) enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1 j)
      let written' := fun l => l = layer \/ written l
      have hBuf' : forall j b, j < n -> stN'.buf b j = (st1' j).buf b 0 := hBuf
      have hKVBase' : forall l p, (p < pos \/ pos + n <= p) -> stN'.kv l p = kv0 l p := by
        intro l p hout
        rw [execOp_kv_outside (StepOp.kvWrite layer src) enc _ pos n stN l p hout]
        exact hKVBase l p hout
      have hKV1Out' : forall j l p, j < n -> p < pos + j -> (st1' j).kv l p = appendsKV fullOps enc hist pos j kv0 l p := by
        intro j l p hj hp
        rw [execOp_kv_outside (StepOp.kvWrite layer src) enc _ (pos + j) 1 (st1 j) l p (Or.inl hp)]
        exact hKV1Out j l p hj hp
      have hLayerVal : forall j, j < n ->
          stN'.kv layer (pos + j) = appendsKV fullOps enc hist pos n kv0 layer (pos + j) := by
        intro j hj
        have h1 : stN'.kv layer (pos + j) = stN.buf src j := by
          simp only [stN', execOp]
          have hlt : pos + j < pos + n := by omega
          simp [hlt]
        have h2 : (st1' j).kv layer (pos + j) = (st1 j).buf src 0 := by
          simp only [st1', execOp]
          simp
        have h3 : (execOps rest enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1' j)).kv layer (pos + j) =
                  (st1' j).kv layer (pos + j) :=
          execOps_preserves_written rest written' attnDone hRest enc _ (pos + j) 1 (st1' j) layer (pos + j) (Or.inl rfl)
        have h4 : (execOps rest enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1' j)).kv layer (pos + j) =
                  appendsKV fullOps enc hist pos (j + 1) kv0 layer (pos + j) := hFinal j layer hj
        have h5 : appendsKV fullOps enc hist pos n kv0 layer (pos + j) =
                  appendsKV fullOps enc hist pos (j + 1) kv0 layer (pos + j) :=
          appendsKV_stable fullOps enc hist pos (j + 1) n (by omega) kv0 layer (pos + j) (by omega)
        rw [h1, hBuf j src hj, <- h2, <- h3, h4, h5]
      have hKVSync' : forall l, written' l ->
          (forall j p, j < n -> p <= pos + j -> stN'.kv l p = (st1' j).kv l p) /\
          (forall j, j < n -> stN'.kv l (pos + j) = appendsKV fullOps enc hist pos n kv0 l (pos + j)) := by
        intro l hl
        cases hl with
        | inl hEq =>
          subst hEq
          refine ⟨?_, hLayerVal⟩
          intro j p hj hp
          by_cases hlt : p < pos
          · rw [hKVBase' l p (Or.inl hlt), hKV1Out' j l p hj (by omega),
                appendsKV_outside fullOps enc hist pos j kv0 l p (Or.inl hlt)]
          · by_cases hpEq : p = pos + j
            · subst hpEq
              simp only [stN', st1', execOp]
              have hlt' : pos + j < pos + n := by omega
              simp [hlt', hBuf j src hj]
            · have hpLt : p < pos + j := by omega
              have hj' : p - pos < n := by omega
              have hpRew : pos + (p - pos) = p := by omega
              rw [<- hpRew, hLayerVal (p - pos) hj', hpRew, hKV1Out' j l p hj hpLt]
              exact appendsKV_stable fullOps enc hist pos j n (by omega) kv0 l p hpLt
        | inr hOld =>
          have hne : l ≠ layer := fun h => hNotW (h ▸ hOld)
          have hEqN : forall p, stN'.kv l p = stN.kv l p := by
            intro p; simp only [stN', execOp]; simp [hne]
          have hEq1 : forall j p, (st1' j).kv l p = (st1 j).kv l p := by
            intro j p; simp only [st1', execOp]; simp [hne]
          refine ⟨?_, ?_⟩
          · intro j p hj hp
            rw [hEqN p, hEq1 j p]
            exact (hKVSync l hOld).1 j p hj hp
          · intro j hj
            rw [hEqN (pos + j)]
            exact (hKVSync l hOld).2 j hj
      have hKVUnw' : forall l, Not (written' l) -> forall p, stN'.kv l p = kv0 l p := by
        intro l hNot p
        have hne : l ≠ layer := fun h => hNot (Or.inl h)
        have hNotOld : Not (written l) := fun h => hNot (Or.inr h)
        simp only [stN', execOp]
        simp [hne]
        exact hKVUnw l hNotOld p
      have hUnwRest : forall l, Not (written' l) ->
          (forall op', op' ∈ rest -> match op' with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) ->
          forall p, appendsKV fullOps enc hist pos n kv0 l p = kv0 l p := by
        intro l hnw hno p
        have hne : layer ≠ l := fun h => hnw (Or.inl h.symm)
        have hNotOld : Not (written l) := fun h => hnw (Or.inr h)
        apply hUnwFull l hNotOld
        intro op' hm
        cases hm with
        | head => exact hne
        | tail _ hIn => exact hno op' hIn
      exact ih written' attnDone hRest stN' st1' hBuf' hKVBase' hKV1Out' hKVSync' hKVUnw' hFinal hUnwRest
    | causalAttn layer src dst band fn =>
      obtain ⟨hWr, _hNoDupAttn, hCaus, hRest⟩ := hValid
      simp only [execOps]
      let stN' := execOp (StepOp.causalAttn layer src dst band fn) enc (fun r => hist (pos + r)) pos n stN
      let st1' := fun j => execOp (StepOp.causalAttn layer src dst band fn) enc (fun r => hist (pos + j + r)) (pos + j) 1 (st1 j)
      have hBuf' : forall j b, j < n -> stN'.buf b j = (st1' j).buf b 0 := by
        intro j b hj
        simp only [stN', st1', execOp]
        by_cases hbd : b = dst
        · simp only [hbd, hj, Nat.zero_lt_one, and_self, ite_true, Nat.add_zero]
          rw [hBuf j src hj]
          exact hCaus ((st1 j).buf src 0) (fun p => stN.kv layer p) (fun p => (st1 j).kv layer p) (pos + j)
            (fun p hp => (hKVSync layer hWr).1 j p hj hp)
        · simp [hbd, hBuf j b hj]
      have hUnwRest : forall l, Not (written l) ->
          (forall op', op' ∈ rest -> match op' with | StepOp.kvWrite ly _ => ly ≠ l | _ => True) ->
          forall p, appendsKV fullOps enc hist pos n kv0 l p = kv0 l p := by
        intro l hnw hno p
        apply hUnwFull l hnw
        intro op' hm
        cases hm with
        | head => trivial
        | tail _ hIn => exact hno op' hIn
      exact ih written (fun x => x = layer \/ attnDone x) hRest stN' st1' hBuf' hKVBase hKV1Out hKVSync hKVUnw hFinal hUnwRest

/-- B33 [M] W1: STEP prefill / sequential-append row equivalence (non-vacuous over any finite
    valid `STEP` program, with NO impossible `hAllLayers` hypothesis): under Predicate 7 (each
    written layer has one `KV_WRITE` before at most one causal `ATTN`, row-preserving buffer
    views with disjoint row bands `off + rb <= stride`, terminal `LOGITS` on row `n - 1`, and
    prefix-only `LOGIT_RULES`), running `STEP` as one `prefill(n)` call produces the exact same
    KV cache on EVERY layer `l : Nat` (written and unwritten alike), identical logits, and
    identical `LOGIT_MASK` (even under any history agreeing on `< pos + n`) as `n` sequential
    `append` calls, and never modifies committed positions `< pos`. -/
theorem step_row_equivalence
    (ops : List StepOp) (enc : EncKV) (logitsBuf : Nat)
    (logitsFn : RowVal -> RowVal) (rulesFn : RowVal -> (Nat -> Nat) -> Nat -> MaskVal)
    (hRules : isHistoryPrefixFn rulesFn)
    (pos n : Nat) (hn : 1 <= n)
    (hist hist' : Nat -> Nat) (hHistEq : forall p, p < pos + n -> hist p = hist' p)
    (kv0 : KVCache)
    (hValid : opsDataflowValid (fun _ => False) (fun _ => False) ops) :
    let (kvPre, lgPre, mskPre) := runStep ops enc logitsBuf logitsFn rulesFn hist pos n kv0
    let (kvApp, lgApp, mskApp) := runAppends ops enc logitsBuf logitsFn rulesFn hist pos n kv0
    (forall l p, kvPre l p = kvApp l p) /\
    lgPre = lgApp /\
    mskPre = mskApp /\
    mskPre = rulesFn lgApp hist' (pos + n) /\
    (forall l p, p < pos -> kvPre l p = kv0 l p) := by
  have hMain := execOps_prefill_eq_appends ops ops (fun _ => False) (fun _ => False) hValid enc hist pos n kv0
    { buf := fun _ _ => 0, kv := kv0 }
    (fun j => { buf := fun _ _ => 0, kv := appendsKV ops enc hist pos j kv0 })
    (fun _ _ _ => rfl)
    (fun _ _ _ => rfl)
    (fun _ _ _ _ _ => rfl)
    (fun _ h => False.elim h)
    (fun _ _ _ => rfl)
    (fun _ _ _ => rfl)
    (fun l _ hNoW p => appendsKV_unwritten ops enc hist pos n kv0 l p hNoW)
  cases n with
  | zero => omega
  | succ k =>
    simp only [runStep, runAppends]
    have hLastBuf : (execOps ops enc (fun i => hist (pos + i)) pos (k + 1) { buf := fun _ _ => 0, kv := kv0 }).buf logitsBuf k =
                    (execOps ops enc (fun i => hist (pos + k + i)) (pos + k) 1
                      { buf := fun _ _ => 0, kv := appendsKV ops enc hist pos k kv0 }).buf logitsBuf 0 :=
      hMain.1 k logitsBuf (Nat.lt_succ_self k)
    have hKV : forall l p,
        (execOps ops enc (fun i => hist (pos + i)) pos (k + 1) { buf := fun _ _ => 0, kv := kv0 }).kv l p =
        (execOps ops enc (fun i => hist (pos + k + i)) (pos + k) 1
          { buf := fun _ _ => 0, kv := appendsKV ops enc hist pos k kv0 }).kv l p := by
      intro l p
      exact hMain.2.1 l p
    have hPos : pos + k + 1 = pos + (k + 1) := by omega
    refine ⟨hKV, ?_, ?_, ?_, ?_⟩
    · simp only [Nat.add_sub_cancel]; rw [hLastBuf]
    · simp only [Nat.add_sub_cancel, hPos]; rw [hLastBuf]
    · simp only [Nat.add_sub_cancel]; rw [hLastBuf]; exact hRules _ hist hist' (pos + (k + 1)) hHistEq
    · intro l p hp; exact hMain.2.2 l p (Or.inl hp)

/-- Non-vacuity witness for B33 (`step_row_equivalence`): instantiates `step_row_equivalence`
    on a concrete finite 1-layer `STEP` program (`EMBED -> KV_WRITE 0 -> CAUSAL_ATTN 0`),
    proving the hypotheses are satisfiable by real finite programs. -/
private theorem step_row_equivalence_witness (hist : Nat -> Nat) (pos n : Nat) (hn : 1 <= n) (kv0 : KVCache) :
    let band : RowBand := ⟨0, 4, 4, Nat.le_refl 4⟩
    let ops : List StepOp :=
      [ StepOp.rowLocal 0 band (fun _ tok p _ => tok + p),
        StepOp.kvWrite 0 0,
        StepOp.causalAttn 0 0 1 band (fun q kv qPos => q + kv qPos) ]
    let rulesFn : RowVal -> (Nat -> Nat) -> Nat -> MaskVal := fun lg h len => if len = 0 then lg else lg + h (len - 1)
    let (kvPre, lgPre, mskPre) := runStep ops (fun _ => 0) 1 id rulesFn hist pos n kv0
    let (kvApp, lgApp, mskApp) := runAppends ops (fun _ => 0) 1 id rulesFn hist pos n kv0
    (forall l p, kvPre l p = kvApp l p) /\ lgPre = lgApp /\ mskPre = mskApp := by
  have hCaus : isCausalFn (fun q kv qPos => q + kv qPos) := by
    intro q kv1 kv2 qPos hEq
    dsimp only
    rw [hEq qPos (Nat.le_refl qPos)]
  have hRules : isHistoryPrefixFn (fun lg h len => if len = 0 then lg else lg + h (len - 1)) := by
    intro lg h1 h2 len hEq
    dsimp only
    by_cases h0 : len = 0
    · simp [h0]
    · have hlt : len - 1 < len := by omega
      simp [h0, hEq (len - 1) hlt]
  have hValid : opsDataflowValid (fun _ => False) (fun _ => False)
      [ StepOp.rowLocal 0 ⟨0, 4, 4, Nat.le_refl 4⟩ (fun _ tok p _ => tok + p),
        StepOp.kvWrite 0 0,
        StepOp.causalAttn 0 0 1 ⟨0, 4, 4, Nat.le_refl 4⟩ (fun q kv qPos => q + kv qPos) ] := by
    simp only [opsDataflowValid]
    exact ⟨id, Or.inl trivial, id, hCaus, trivial⟩
  have h := step_row_equivalence
    [ StepOp.rowLocal 0 ⟨0, 4, 4, Nat.le_refl 4⟩ (fun _ tok p _ => tok + p),
      StepOp.kvWrite 0 0,
      StepOp.causalAttn 0 0 1 ⟨0, 4, 4, Nat.le_refl 4⟩ (fun q kv qPos => q + kv qPos) ]
    (fun _ => 0) 1 id (fun lg h len => if len = 0 then lg else lg + h (len - 1)) hRules pos n hn hist hist (fun _ _ => rfl) kv0 hValid
  exact ⟨h.1, h.2.1, h.2.2.1⟩

/-- CONV1D channel-cap lift (`cIn, cOut <= 2048`, `kw <= 1024`, supporting Whisper large-v3-turbo
    `n_audio_state = 1280`): proves `cIn * kw` and scratch demand `4 * cIn * kw` stay strictly
    below `2^32` (<= 8 MiB) without overflow, and for Whisper's `kw = 3` convolutions fit within
    `12 * max emb melBins` per-thread scratch. -/
theorem conv1d_2048_scratch_no_overflow
    (cIn cOut kw emb melBins : Nat)
    (hIn : 1 <= cIn /\ cIn <= 2048) (hOut : 1 <= cOut /\ cOut <= 2048) (hKw : 1 <= kw /\ kw <= 1024)
    (hWh : cIn <= max emb melBins) :
    cIn * kw <= 2097152 /\ cOut <= 2048 /\ 4 * (cIn * kw) <= 8388608 /\ 4 * (cIn * kw) < 4294967296 /\
    (kw = 3 -> 4 * (cIn * kw) <= 12 * max emb melBins) := by
  have h1 : cIn * kw <= 2048 * 1024 := Nat.mul_le_mul hIn.2 hKw.2
  refine ⟨by omega, hOut.2, by omega, by omega, ?_⟩
  intro h3
  subst h3
  omega

/-- Exact static work-range partition `slice_for` of `ext/ml_mobile/ampk_pool.c`. -/
def poolSliceBegin (tid nt total : Nat) : Nat :=
  tid * (total / nt) + (if tid < total % nt then tid else total % nt)

def poolSliceEnd (tid nt total : Nat) : Nat :=
  poolSliceBegin tid nt total + (total / nt) + (if tid < total % nt then 1 else 0)

/-- Threadpool static partition completeness & disjointness: `slice_for` partitions `[0, total)`
    across `tid = 0 .. nt - 1` with `beg(0) = 0`, `end(nt - 1) = total`, contiguous boundaries
    `end(tid) = beg(tid + 1)`, and `beg(tid) <= end(tid) <= total` for every thread. -/
theorem pool_slice_partition_disjoint_complete (nt total : Nat) (hNt : 1 <= nt) :
    poolSliceBegin 0 nt total = 0 /\
    poolSliceEnd (nt - 1) nt total = total /\
    (forall tid, tid < nt ->
      poolSliceBegin tid nt total <= poolSliceEnd tid nt total /\
      poolSliceEnd tid nt total <= total) /\
    (forall tid, tid + 1 < nt ->
      poolSliceEnd tid nt total = poolSliceBegin (tid + 1) nt total) := by
  have hDivMod : nt * (total / nt) + total % nt = total := by
    have h := Nat.div_add_mod total nt
    simpa [Nat.mul_comm] using h
  have hModLt : total % nt < nt := Nat.mod_lt total (by omega)
  have hBeg0 : poolSliceBegin 0 nt total = 0 := by
    unfold poolSliceBegin
    by_cases h : 0 < total % nt <;> simp [h] <;> omega
  have hEndLast : poolSliceEnd (nt - 1) nt total = total := by
    unfold poolSliceEnd poolSliceBegin
    have hNotLt : ¬ (nt - 1 < total % nt) := by omega
    simp only [hNotLt, ↓reduceIte, Nat.add_zero]
    have hMul : (nt - 1) * (total / nt) + (total / nt) = nt * (total / nt) := by
      have : (nt - 1 + 1) * (total / nt) = nt * (total / nt) := by congr 1; omega
      rw [Nat.add_mul, Nat.one_mul] at this
      exact this
    omega
  have hContig : forall tid, tid + 1 < nt ->
      poolSliceEnd tid nt total = poolSliceBegin (tid + 1) nt total := by
    intro tid hT
    unfold poolSliceEnd poolSliceBegin
    have hMul : (tid + 1) * (total / nt) = tid * (total / nt) + (total / nt) := by
      rw [Nat.add_mul, Nat.one_mul]
    rw [hMul]
    by_cases h1 : tid < total % nt <;> by_cases h2 : tid + 1 < total % nt <;> simp [h1, h2] <;> omega
  have hBounds : forall tid, tid < nt ->
      poolSliceBegin tid nt total <= poolSliceEnd tid nt total /\
      poolSliceEnd tid nt total <= total := by
    intro tid hT
    constructor
    · unfold poolSliceEnd
      exact Nat.le_trans (Nat.le_add_right _ _) (Nat.le_add_right _ _)
    · unfold poolSliceEnd poolSliceBegin
      have hMulLe : (tid + 1) * (total / nt) <= nt * (total / nt) := Nat.mul_le_mul_right _ (by omega)
      have hMul : (tid + 1) * (total / nt) = tid * (total / nt) + (total / nt) := by
        rw [Nat.add_mul, Nat.one_mul]
      by_cases h1 : tid < total % nt <;> simp [h1] <;> omega
  exact ⟨hBeg0, hEndLast, hBounds, hContig⟩

/-- 4-token multi-token prefill tiling (`dot_q4_k_mt`, `dot_q6_k_mt`, `dot_q8_0_l1_mt`, `ampk_dot_f16_f32_mt`):
    every tile access `t0 + tk` stays strictly in-bounds `< m` with `1 <= mt <= 4`. -/
theorem qk_mt_tile_index_bound (m t0 tk : Nat) (ht0 : t0 < m)
    (htk : tk < min 4 (m - t0)) :
    1 <= min 4 (m - t0) /\ min 4 (m - t0) <= 4 /\ t0 + tk < m := by
  omega

/-- Call-graph tier classification for `ext/ml_mobile/ampk_tier_i8mm.c` including external DotProd
    fallbacks (`ampk_dot_*_dotprod` called from wrappers and `i8mm_dot_q8_0_l2_single` at
    `ampk_tier_i8mm.c:193,508,603`, mutually exclusive with `*_core` frames). -/
inductive I8mmTier where
  | wrapper -- Level 1: entry points (`ampk_dot_*_i8mm` except `q4_0`)
  | single  -- Level 2: `i8mm_dot_q8_0_l2_single`
  | core    -- Level 3: `*_core` and `ampk_dot_q4_0_l2_a8_32_i8mm` (large static frames)
  | dotprod -- External DotProd fallback (`ampk_dot_*_dotprod`; audited `<= 4,096 B` total)
  | helper  -- Level 0: in-file pack/term/store helpers
  | leaf    -- 0-byte runtime primitives (`ampk_load_u32`, `__stack_chk_fail`, `OUTLINED_FUNCTION_*`)
  deriving DecidableEq

/-- Strict topological rank decreasing along every allowed call edge in the I8MM DAG. -/
def i8mmTierRank : I8mmTier -> Nat
  | .wrapper => 5
  | .single  => 4
  | .core    => 3
  | .dotprod => 2
  | .helper  => 1
  | .leaf    => 0

/-- Legal direct call edge in the I8MM call DAG (matching `count-asm-stack-bad` in
    `tests/ml_mobile/test_kernel_builds.aln`): wrappers/single may call cores, dotprod fallbacks,
    helpers, or leaves; cores call only helpers or leaves (never dotprod); dotprod fallbacks call
    only leaves (never I8MM cores/helpers); helpers call only leaves. -/
def i8mmEdgeOk : I8mmTier -> I8mmTier -> Prop
  | .wrapper, .single  => True
  | .wrapper, .core    => True
  | .wrapper, .dotprod => True
  | .wrapper, .helper  => True
  | .wrapper, .leaf    => True
  | .single,  .core    => True
  | .single,  .dotprod => True
  | .single,  .helper  => True
  | .single,  .leaf    => True
  | .core,    .helper  => True
  | .core,    .leaf    => True
  | .dotprod, .leaf    => True
  | .helper,  .leaf    => True
  | _,        _        => False

private theorem i8mmEdgeOk_rank_lt {u v : I8mmTier} (h : i8mmEdgeOk u v) :
    i8mmTierRank v < i8mmTierRank u := by
  cases u <;> cases v <;> simp [i8mmEdgeOk, i8mmTierRank] at h ⊢

/-- A valid call path `p` where every adjacent pair `(u, v)` satisfies `i8mmEdgeOk`. -/
def i8mmValidPath : List I8mmTier -> Prop
  | [] => True
  | [_] => True
  | u :: v :: rest => i8mmEdgeOk u v /\ i8mmValidPath (v :: rest)

/-- Number of `core` frames active along a call path. -/
def i8mmCountCores : List I8mmTier -> Nat
  | [] => 0
  | .core :: rest => 1 + i8mmCountCores rest
  | _ :: rest => i8mmCountCores rest

/-- Total static stack frame bytes active along a call path under frame-size assignment `frame`. -/
def i8mmPathStack (frame : I8mmTier -> Nat) : List I8mmTier -> Nat
  | [] => 0
  | u :: rest => frame u + i8mmPathStack frame rest

private theorem i8mm_path_head_gt_all (u : I8mmTier) (rest : List I8mmTier)
    (hv : i8mmValidPath (u :: rest)) :
    forall w, w ∈ rest -> i8mmTierRank w < i8mmTierRank u := by
  induction rest generalizing u with
  | nil => intro w hw; cases hw
  | cons v rs ih =>
    intro w hw
    have hedge : i8mmTierRank v < i8mmTierRank u := i8mmEdgeOk_rank_lt hv.1
    cases hw with
    | head => exact hedge
    | tail _ hmem =>
      have hlt := ih v hv.2 w hmem
      omega

/-- R1-P1 [M]: Strict acyclicity of the I8MM call DAG (including external DotProd fallbacks):
    every valid call edge strictly decreases rank, so no function can reach itself or repeat a
    tier (zero direct or mutual recursion, sealing `rg_core -> single -> rg_core`). -/
theorem i8mm_dag_acyclic_no_self_or_cycle (u : I8mmTier) (rest : List I8mmTier)
    (hv : i8mmValidPath (u :: rest)) :
    ¬ (u ∈ rest) /\ rest.length <= i8mmTierRank u := by
  constructor
  · intro hmem
    have hlt := i8mm_path_head_gt_all u rest hv u hmem
    omega
  · induction rest generalizing u with
    | nil => simp
    | cons v rs ih =>
      have h1 : i8mmTierRank v < i8mmTierRank u := i8mmEdgeOk_rank_lt hv.1
      have h2 := ih v hv.2
      simp only [List.length_cons]
      omega

/-- R1-P2 [M]: Core-frame mutual exclusion in the I8MM call DAG: every valid call path activates
    at most ONE `core` frame (`i8mmCountCores p <= 1`), proving the 6.7 KiB batched `*_core`
    frames can never stack on top of one another. -/
theorem i8mm_dag_at_most_one_core (p : List I8mmTier) (hv : i8mmValidPath p) :
    i8mmCountCores p <= 1 := by
  induction p with
  | nil => simp [i8mmCountCores]
  | cons u rest ih =>
    cases u with
    | core =>
      have hno : ∀ w, w ∈ rest -> w ≠ .core := by
        intro w hw heq
        subst heq
        have hlt := i8mm_path_head_gt_all .core rest hv .core hw
        simp [i8mmTierRank] at hlt
      have hzero : i8mmCountCores rest = 0 := by
        clear ih hv
        induction rest with
        | nil => rfl
        | cons x xs ihx =>
          have hx : x ≠ .core := hno x (List.Mem.head xs)
          have hxs : i8mmCountCores xs = 0 := ihx (fun w hw => hno w (List.Mem.tail x hw))
          cases x <;> simp [i8mmCountCores, hxs] at hx ⊢
      simp [i8mmCountCores, hzero]
    | wrapper | single | dotprod | helper | leaf =>
      cases rest with
      | nil => simp [i8mmCountCores]
      | cons v rs =>
        have h1 := ih hv.2
        simp [i8mmCountCores, h1]

private theorem i8mm_core_no_dotprod (rest : List I8mmTier) (hv : i8mmValidPath (.core :: rest)) :
    ¬ (.dotprod ∈ rest) := by
  cases rest with
  | nil => intro h; cases h
  | cons v rs =>
    have he : i8mmEdgeOk .core v := hv.1
    cases v <;> simp [i8mmEdgeOk] at he
    · intro hm
      cases hm with
      | tail _ h2 =>
        have hlt := i8mm_path_head_gt_all .helper rs hv.2 .dotprod h2
        simp [i8mmTierRank] at hlt
    · intro hm
      cases hm with
      | tail _ h2 =>
        have hlt := i8mm_path_head_gt_all .leaf rs hv.2 .dotprod h2
        simp [i8mmTierRank] at hlt

/-- R1-P4 [M]: Mutual exclusion between batched I8MM `core` frames and external `dotprod` fallback
    frames: NO valid call path in the I8MM DAG can simultaneously activate both `.core` and
    `.dotprod` (even when `i8mm_dot_q8_0_l2_single` calls `core` on `m=4` chunks and then calls
    `dotprod` sequentially on the remainder token `m=1`, their stack frames never overlap). -/
theorem i8mm_dag_core_and_dotprod_exclusive (p : List I8mmTier) (hv : i8mmValidPath p) :
    ¬ (.core ∈ p /\ .dotprod ∈ p) := by
  induction p with
  | nil => intro ⟨hc, _⟩; cases hc
  | cons u rest ih =>
    intro ⟨hc, hd⟩
    cases hc with
    | head =>
      cases hd with
      | tail _ h2 => exact i8mm_core_no_dotprod rest hv h2
    | tail _ hc2 =>
      cases hd with
      | head =>
        have hlt := i8mm_path_head_gt_all .dotprod rest hv .core hc2
        simp [i8mmTierRank] at hlt
      | tail _ hd2 =>
        cases rest with
        | nil => cases hc2
        | cons v rs => exact ih hv.2 ⟨hc2, hd2⟩

private theorem i8mm_path_stack_bound_core_or_dp (frame : I8mmTier -> Nat) (p : List I8mmTier)
    (hv : i8mmValidPath p) (hleaf : frame .leaf = 0) :
    i8mmPathStack frame p <=
      frame .wrapper + frame .single + max (frame .core + frame .helper) (frame .dotprod) := by
  cases p with
  | nil => simp [i8mmPathStack]
  | cons u0 r0 =>
    have hfrom_leaf : forall rs, i8mmValidPath (.leaf :: rs) -> i8mmPathStack frame (.leaf :: rs) = 0 := by
      intro rs hv0
      cases rs with
      | nil => simp [i8mmPathStack, hleaf]
      | cons y _ => have := i8mmEdgeOk_rank_lt hv0.1; simp [i8mmTierRank] at this
    have hfrom_helper : forall rs, i8mmValidPath (.helper :: rs) ->
        i8mmPathStack frame (.helper :: rs) <= frame .helper := by
      intro rs hv0
      cases rs with
      | nil => simp [i8mmPathStack]
      | cons y ys =>
        have he := hv0.1; cases y <;> simp [i8mmEdgeOk] at he
        have h0 := hfrom_leaf ys hv0.2
        change frame .helper + i8mmPathStack frame (.leaf :: ys) <= frame .helper
        omega
    have hfrom_dp : forall rs, i8mmValidPath (.dotprod :: rs) ->
        i8mmPathStack frame (.dotprod :: rs) <= frame .dotprod := by
      intro rs hv0
      cases rs with
      | nil => simp [i8mmPathStack]
      | cons y ys =>
        have he := hv0.1; cases y <;> simp [i8mmEdgeOk] at he
        have h0 := hfrom_leaf ys hv0.2
        change frame .dotprod + i8mmPathStack frame (.leaf :: ys) <= frame .dotprod
        omega
    have hfrom_core : forall rs, i8mmValidPath (.core :: rs) ->
        i8mmPathStack frame (.core :: rs) <= frame .core + frame .helper := by
      intro rs hv0
      cases rs with
      | nil => simp [i8mmPathStack]
      | cons y ys =>
        have he := hv0.1; cases y <;> simp [i8mmEdgeOk] at he
        · have h0 := hfrom_helper ys hv0.2
          change frame .core + i8mmPathStack frame (.helper :: ys) <= frame .core + frame .helper
          omega
        · have h0 := hfrom_leaf ys hv0.2
          change frame .core + i8mmPathStack frame (.leaf :: ys) <= frame .core + frame .helper
          omega
    have hfrom_single : forall rs, i8mmValidPath (.single :: rs) ->
        i8mmPathStack frame (.single :: rs) <= frame .single + max (frame .core + frame .helper) (frame .dotprod) := by
      intro rs hv0
      cases rs with
      | nil => simp [i8mmPathStack]
      | cons y ys =>
        have he := hv0.1; cases y <;> simp [i8mmEdgeOk] at he
        · have h0 := hfrom_core ys hv0.2
          change frame .single + i8mmPathStack frame (.core :: ys) <= _
          omega
        · have h0 := hfrom_dp ys hv0.2
          change frame .single + i8mmPathStack frame (.dotprod :: ys) <= _
          omega
        · have h0 := hfrom_helper ys hv0.2
          change frame .single + i8mmPathStack frame (.helper :: ys) <= _
          omega
        · have h0 := hfrom_leaf ys hv0.2
          change frame .single + i8mmPathStack frame (.leaf :: ys) <= _
          omega
    cases u0 with
    | leaf => have := hfrom_leaf r0 hv; omega
    | helper => have := hfrom_helper r0 hv; omega
    | dotprod => have := hfrom_dp r0 hv; omega
    | core => have := hfrom_core r0 hv; omega
    | single => have := hfrom_single r0 hv; omega
    | wrapper =>
      cases r0 with
      | nil => simp [i8mmPathStack]; omega
      | cons y ys =>
        have he := hv.1; cases y <;> simp [i8mmEdgeOk] at he
        · have h0 := hfrom_single ys hv.2
          change frame .wrapper + i8mmPathStack frame (.single :: ys) <= _
          omega
        · have h0 := hfrom_core ys hv.2
          change frame .wrapper + i8mmPathStack frame (.core :: ys) <= _
          omega
        · have h0 := hfrom_dp ys hv.2
          change frame .wrapper + i8mmPathStack frame (.dotprod :: ys) <= _
          omega
        · have h0 := hfrom_helper ys hv.2
          change frame .wrapper + i8mmPathStack frame (.helper :: ys) <= _
          omega
        · have h0 := hfrom_leaf ys hv.2
          change frame .wrapper + i8mmPathStack frame (.leaf :: ys) <= _
          omega

/-- R1-P3 [M]: Complete call-chain stack ceiling theorem matching `check-su-file` + `count-asm-stack-bad`
    in `tests/ml_mobile/test_kernel_builds.aln` across BOTH I8MM core paths AND external DotProd
    fallback paths: `check-su-file` directly enforces `maxCore + nonCore <= 8,192` AND `nonCore <= 4,096`
    on `ampk_tier_i8mm.su`, plus `dotprod <= 4,096` on `ampk_tier_dotprod.su`, so `wrap + single + dotprod
    <= 4,096 + 4,096 = 8,192` holds unconditionally and EVERY valid call path `p` uses `<= 8,192 B`. -/
theorem i8mm_dag_call_chain_stack_bound (frame : I8mmTier -> Nat) (maxCore : Nat)
    (hleaf : frame .leaf = 0)
    (hcore : frame .core <= maxCore)
    (hcoreChain : maxCore + frame .wrapper + frame .single + frame .helper <= 8192)
    (hdpChain : frame .dotprod + frame .wrapper + frame .single <= 8192)
    (p : List I8mmTier) (hv : i8mmValidPath p) :
    i8mmPathStack frame p <= 8192 := by
  have hle := i8mm_path_stack_bound_core_or_dp frame p hv hleaf
  omega

/-- Saturating stack-probe subtraction matching `matmul_probe_sp` in `ext/ml_mobile/ampk_ops_text.c`. -/
def matmulProbeSp (sp reserve : Nat) : Nat :=
  if reserve < sp then sp - reserve else 0

/-- R1-P5 [M]: Underflow-free soundness and monotonicity of `matmul_probe_sp` with
    `reserve = AMPK_BATCH_KERNEL_STACK_BOUND = 8,192`: `matmulProbeSp` never wraps around 0,
    satisfies `probeSp(lo) <= lo`, and guarantees reported depth `hi - probeSp(lo)` covers the
    caller depth `hi - lo` plus `min(lo, 8192)` bytes of batched leaf stack. -/
theorem matmul_probe_sp_saturating_sound (hi lo : Nat) (hle : lo <= hi) :
    matmulProbeSp lo 8192 <= lo /\
    matmulProbeSp lo 8192 <= hi /\
    hi - matmulProbeSp lo 8192 = (hi - lo) + min lo 8192 := by
  unfold matmulProbeSp
  split <;> omega

/-- Strict earliest-index argmax step on two candidate indices. -/
def pickBest (logits : Nat -> Int) (b i : Nat) : Nat :=
  if logits b < logits i then i else b

/-- Pure recursive model of masked single-pass greedy argmax (`sample_greedy` in
    `ext/ml_mobile/ampk_sample.c:46-105`, temperature == 0.0) over finite post-penalty effective
    scores `logits : Nat -> Int` (equal to raw logits when `repetition_penalty == 1.0`, or adjusted
    scores after line 90) with optional mask `allow : Nat -> Bool` and strict earliest-index
    tie-breaking. Returns `none` iff no token `< n` is allowed. -/
def maskedArgmaxLoop (logits : Nat -> Int) (allow : Nat -> Bool) (n i : Nat) (best : Option Nat) : Option Nat :=
  if i >= n then best
  else
    let best' :=
      if allow i then
        match best with
        | none => some i
        | some b => some (pickBest logits b i)
      else best
    maskedArgmaxLoop logits allow n (i + 1) best'
termination_by n - i

def maskedArgmax (logits : Nat -> Int) (allow : Nat -> Bool) (n : Nat) : Option Nat :=
  maskedArgmaxLoop logits allow n 0 none

private theorem maskedArgmaxLoop_spec (logits : Nat -> Int) (allow : Nat -> Bool) (n i : Nat)
    (best : Option Nat) (hi : i <= n)
    (hinv : match best with
      | none => forall j, j < i -> allow j = false
      | some b => b < i /\ allow b = true /\
          (forall j, j < i -> allow j = true -> logits j <= logits b) /\
          (forall j, j < i -> allow j = true -> logits j = logits b -> b <= j)) :
    match maskedArgmaxLoop logits allow n i best with
    | none => forall j, j < n -> allow j = false
    | some r => r < n /\ allow r = true /\
        (forall j, j < n -> allow j = true -> logits j <= logits r) /\
        (forall j, j < n -> allow j = true -> logits j = logits r -> r <= j) := by
  by_cases hge : i >= n
  · have hin : i = n := by omega
    subst hin
    unfold maskedArgmaxLoop
    simp only [hge, ↓reduceIte]
    exact hinv
  · have hlt : i < n := by omega
    rw [maskedArgmaxLoop.eq_def]
    simp only [hge, ↓reduceIte]
    apply maskedArgmaxLoop_spec logits allow n (i + 1) _ (by omega)
    by_cases hal : allow i = true
    · simp only [hal, ↓reduceIte]
      cases best with
      | none =>
        refine ⟨by omega, hal, ?_, ?_⟩
        · intro j hj haj
          by_cases hji : j < i
          · have hfalse := hinv j hji; rw [hfalse] at haj; cases haj
          · have hje : j = i := by omega
            rw [hje]; exact Int.le_refl _
        · intro j hj haj _
          by_cases hji : j < i
          · have hfalse := hinv j hji; rw [hfalse] at haj; cases haj
          · omega
      | some b =>
        rcases hinv with ⟨hbi, hab, hopt, htie⟩
        unfold pickBest
        by_cases hgt : logits b < logits i
        · simp only [hgt, ↓reduceIte]
          refine ⟨by omega, hal, ?_, ?_⟩
          · intro j hj haj
            by_cases hji : j < i
            · have := hopt j hji haj; omega
            · have hje : j = i := by omega
              rw [hje]; exact Int.le_refl _
          · intro j hj haj heq
            by_cases hji : j < i
            · have := hopt j hji haj; omega
            · omega
        · simp only [hgt, ↓reduceIte]
          refine ⟨by omega, hab, ?_, ?_⟩
          · intro j hj haj
            by_cases hji : j < i
            · exact hopt j hji haj
            · have hje : j = i := by omega
              rw [hje]; omega
          · intro j hj haj heq
            by_cases hji : j < i
            · exact htie j hji haj heq
            · omega
    · have hfalse : allow i = false := by cases h : allow i <;> simp_all
      simp only [hfalse, Bool.false_eq_true, ↓reduceIte]
      cases best with
      | none =>
        intro j hj
        by_cases hji : j < i
        · exact hinv j hji
        · have hje : j = i := by omega
          rw [hje]; exact hfalse
      | some b =>
        rcases hinv with ⟨hbi, hab, hopt, htie⟩
        refine ⟨by omega, hab, ?_, ?_⟩
        · intro j hj haj
          by_cases hji : j < i
          · exact hopt j hji haj
          · have hje : j = i := by omega
            rw [hje] at haj; rw [hfalse] at haj; cases haj
        · intro j hj haj heq
          by_cases hji : j < i
          · exact htie j hji haj heq
          · have hje : j = i := by omega
            rw [hje] at haj; rw [hfalse] at haj; cases haj
termination_by n - i

/-- R1-P6 [M]: Masked single-pass `sample_greedy` optimality and earliest-index
    tie-breaking (`ext/ml_mobile/ampk_sample.c:46-105`) over finite post-penalty effective scores
    `logits` (raw logits when `repetition_penalty == 1.0`, or post-penalty adjusted scores): skips
    all disallowed tokens (`allow j = false`), and whenever any token `k < n` is allowed returns
    `some r` with `r < n`, `allow r = true`, `forall j < n, allow j = true -> logits j <= logits r`,
    and earliest-index tiebreak. -/
theorem greedy_masked_argmax_optimal_and_tiebreak (logits : Nat -> Int) (allow : Nat -> Bool)
    (n k : Nat) (hk : k < n) (hak : allow k = true) :
    exists r, maskedArgmax logits allow n = some r /\
      r < n /\ allow r = true /\
      (forall j, j < n -> allow j = true -> logits j <= logits r) /\
      (forall j, j < n -> allow j = true -> logits j = logits r -> r <= j) := by
  have hspec := maskedArgmaxLoop_spec logits allow n 0 none (by omega) (fun j hj => by omega)
  unfold maskedArgmax
  cases hm : maskedArgmaxLoop logits allow n 0 none with
  | none =>
    rw [hm] at hspec
    have hfk := hspec k hk
    rw [hfk] at hak; cases hak
  | some r =>
    rw [hm] at hspec
    exact ⟨r, rfl, hspec⟩

/-- Unmasked 4-wide block + scalar tail argmax model matching the NEON 4-wide `vmaxvq_f32` fast
    path structure in `ext/ml_mobile/ampk_sample.c:49-75` (used when `!mask && rp == 1.0` on finite
    logits): selects the earliest max within each 4-lane block and updates the running `best` across
    blocks, then finishes `< 4` tail elements. -/
def block4Best (logits : Nat -> Int) (i : Nat) : Nat :=
  pickBest logits (pickBest logits (pickBest logits i (i + 1)) (i + 2)) (i + 3)

def greedyChunk4Blocks (logits : Nat -> Int) (n i best : Nat) : Nat :=
  if i + 4 <= n then
    let blkBest := block4Best logits i
    greedyChunk4Blocks logits n (i + 4) (pickBest logits best blkBest)
  else
    (maskedArgmaxLoop logits (fun _ => true) n i (some best)).getD best
termination_by n - i

def greedyChunk4 (logits : Nat -> Int) (n : Nat) : Nat :=
  if n <= 1 then 0 else greedyChunk4Blocks logits n 0 0

private theorem pickBest_assoc (logits : Nat -> Int) (a b c : Nat) :
    pickBest logits (pickBest logits a b) c = pickBest logits a (pickBest logits b c) := by
  unfold pickBest
  by_cases h1 : logits a < logits b
  · by_cases h2 : logits b < logits c
    · have h3 : logits a < logits c := by omega
      simp only [h1, h2, h3, ↓reduceIte]
    · simp only [h1, h2, ↓reduceIte]
  · by_cases h2 : logits b < logits c
    · by_cases h3 : logits a < logits c
      · simp only [h1, h2, h3, ↓reduceIte]
      · simp only [h1, h2, h3, ↓reduceIte]
    · have h3 : ¬ (logits a < logits c) := by omega
      simp only [h1, h2, h3, ↓reduceIte]

private theorem maskedLoop_all_step (logits : Nat -> Int) (n i best : Nat) (hlt : i < n) :
    maskedArgmaxLoop logits (fun _ => true) n i (some best) =
      maskedArgmaxLoop logits (fun _ => true) n (i + 1) (some (pickBest logits best i)) := by
  rw [maskedArgmaxLoop]
  have hge : ¬ (i >= n) := by omega
  simp only [hge, ↓reduceIte]

private theorem maskedLoop_all_isSome (logits : Nat -> Int) (n i best : Nat) :
    exists r, maskedArgmaxLoop logits (fun _ => true) n i (some best) = some r := by
  by_cases hge : i >= n
  · rw [maskedArgmaxLoop]; simp only [hge, ↓reduceIte]; exact ⟨best, rfl⟩
  · rw [maskedLoop_all_step logits n i best (by omega)]
    exact maskedLoop_all_isSome logits n (i + 1) (pickBest logits best i)
termination_by n - i

private theorem greedyChunk4Blocks_eq_scalar (logits : Nat -> Int) (n i best : Nat) :
    some (greedyChunk4Blocks logits n i best) =
      maskedArgmaxLoop logits (fun _ => true) n i (some best) := by
  by_cases h4 : i + 4 <= n
  · rw [greedyChunk4Blocks]; simp only [h4, ↓reduceIte]
    have ih := greedyChunk4Blocks_eq_scalar logits n (i + 4) (pickBest logits best (block4Best logits i))
    rw [ih]
    rw [maskedLoop_all_step logits n i best (by omega),
        maskedLoop_all_step logits n (i + 1) _ (by omega),
        maskedLoop_all_step logits n (i + 2) _ (by omega),
        maskedLoop_all_step logits n (i + 3) _ (by omega)]
    have hidx : i + 1 + 1 + 1 + 1 = i + 4 := by omega
    have h2 : i + 1 + 1 = i + 2 := by omega
    have h3 : i + 1 + 1 + 1 = i + 3 := by omega
    rw [hidx, h2, h3]
    unfold block4Best
    simp only [pickBest_assoc]
  · rw [greedyChunk4Blocks]; simp only [h4, ↓reduceIte]
    obtain ⟨r, hr⟩ := maskedLoop_all_isSome logits n i best
    rw [hr]
    rfl
termination_by n - i

/-- R1-P7 [M]: Structural equivalence between 4-wide block + scalar tail argmax (`greedyChunk4`,
    modeling the NEON 4-wide scan structure in `ampk_sample.c:49-75` when `!mask && rp == 1.0`) and
    1-by-1 scalar argmax (`maskedArgmax` with all tokens allowed) on finite effective scores: for
    EVERY `n >= 1` and EVERY `logits : Nat -> Int`,
    `some (greedyChunk4 logits n) = maskedArgmax logits (fun _ => true) n`. -/
theorem greedy_chunk4_equiv_scalar (logits : Nat -> Int) (n : Nat) (hn : 1 <= n) :
    some (greedyChunk4 logits n) = maskedArgmax logits (fun _ => true) n := by
  unfold greedyChunk4 maskedArgmax
  by_cases h1 : n <= 1
  · have hn1 : n = 1 := by omega
    subst hn1
    simp only [h1, ↓reduceIte]
    rw [maskedArgmaxLoop]; simp only [show ¬ (0 >= 1) by decide, ↓reduceIte]
    rw [maskedArgmaxLoop]; simp
  · simp only [h1, ↓reduceIte]
    rw [greedyChunk4Blocks_eq_scalar]
    rw [maskedLoop_all_step logits n 0 0 (by omega)]
    have h0 : pickBest logits 0 0 = 0 := by unfold pickBest; simp
    rw [h0]
    rw [maskedArgmaxLoop]
    have hge : ¬ (0 >= n) := by omega
    simp only [hge, ↓reduceIte]

/-- Model of masked finiteness scanning (`ampk_sample.c:87-90`): skips disallowed tokens (`allow k = false`)
    and requires every allowed token (`allow k = true`) to be finite (`finite k = true`). -/
def allAllowedFinite (allow finite : Nat -> Bool) : Nat -> Bool
  | 0 => true
  | k + 1 => allAllowedFinite allow finite k && (if allow k then finite k else true)

/-- R1-P8 [M]: Soundness and completeness of masked finiteness rejection in `sample_greedy`:
    `allAllowedFinite` accepts (`true`) if and only if every **allowed** logit (`i < n` with
    `allow i = true`) is finite, accurately matching `ampk_sample.c:87-90` which skips masked-out tokens. -/
theorem greedy_masked_nan_rejects (allow finite : Nat -> Bool) (n : Nat) :
    allAllowedFinite allow finite n = true <-> (forall i, i < n -> allow i = true -> finite i = true) := by
  induction n with
  | zero =>
    simp [allAllowedFinite]
  | succ k ih =>
    simp only [allAllowedFinite, Bool.and_eq_true, ih]
    constructor
    · intro ⟨hk, hlast⟩ i hi hai
      by_cases hlt : i < k
      · exact hk i hlt hai
      · have heq : i = k := by omega
        subst heq
        simp only [hai, ↓reduceIte] at hlast
        exact hlast
    · intro hall
      refine ⟨fun i hi hai => hall i (by omega) hai, ?_⟩
      by_cases hak : allow k = true
      · simp only [hak, ↓reduceIte]
        exact hall k (by omega) hak
      · simp [hak]

end MlMobilePlanProofs
