-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/-
  AlienDW-GPU Formal Verification: Kleene 3VL, Warp-32 Lookback, Dense Group-By & Join Laws
  Pure Lean 4 (Init-only, 0 sorry, 0 native_decide, -DwarningAsError=true).
-/
namespace AlienDwGpu.RelSemantics

inductive K3 where
  | kFalse : K3
  | kTrue : K3
  | kUnknown : K3
  deriving Repr, DecidableEq

def kNot : K3 → K3
  | .kFalse => .kTrue
  | .kTrue => .kFalse
  | .kUnknown => .kUnknown

def kAnd : K3 → K3 → K3
  | .kFalse, _ => .kFalse
  | _, .kFalse => .kFalse
  | .kTrue, .kTrue => .kTrue
  | _, _ => .kUnknown

def kOr : K3 → K3 → K3
  | .kTrue, _ => .kTrue
  | _, .kTrue => .kTrue
  | .kFalse, .kFalse => .kFalse
  | _, _ => .kUnknown

def kIsNull (valid : Bool) : K3 :=
  if valid then .kFalse else .kTrue

def rowSurvives (pred : K3) (rowIdx nRows : Nat) : Bool :=
  (pred == .kTrue) && decide (rowIdx < nRows)

theorem k3_unknown_or_true : kOr .kUnknown .kTrue = .kTrue := rfl
theorem k3_true_or_unknown : kOr .kTrue .kUnknown = .kTrue := rfl
theorem k3_unknown_and_false : kAnd .kUnknown .kFalse = .kFalse := rfl
theorem k3_false_and_unknown : kAnd .kFalse .kUnknown = .kFalse := rfl
theorem k3_not_unknown : kNot .kUnknown = .kUnknown := rfl

theorem k3_is_null_never_unknown (v : Bool) : kIsNull v ≠ .kUnknown := by
  cases v <;> decide

theorem k3_and_comm (a b : K3) : kAnd a b = kAnd b a := by
  cases a <;> cases b <;> rfl

theorem k3_or_comm (a b : K3) : kOr a b = kOr b a := by
  cases a <;> cases b <;> rfl

theorem k3_demorgan_and (a b : K3) : kNot (kAnd a b) = kOr (kNot a) (kNot b) := by
  cases a <;> cases b <;> rfl

theorem k3_demorgan_or (a b : K3) : kNot (kOr a b) = kAnd (kNot a) (kNot b) := by
  cases a <;> cases b <;> rfl

theorem filter_range_guard (pred : K3) (rowIdx nRows : Nat) (h : rowIdx ≥ nRows) :
    rowSurvives pred rowIdx nRows = false := by
  unfold rowSurvives
  have hlt : ¬(rowIdx < nRows) := by omega
  simp [hlt]

/- Decoupled-lookback induction with unchanged-cur retry rule -/
def sumRange (agg : Nat → Nat) : Nat → Nat → Nat
  | _, 0 => 0
  | start, len + 1 => sumRange agg start len + agg (start + len)

def exclPrefix (agg : Nat → Nat) (t : Nat) : Nat :=
  sumRange agg 0 t

theorem sumRange_split (agg : Nat → Nat) (a b c : Nat) :
    sumRange agg a (b + c) = sumRange agg a b + sumRange agg (a + b) c := by
  induction c with
  | zero => simp [sumRange]
  | succ k ih =>
    have h1 : a + (b + k) = a + b + k := by omega
    show sumRange agg a (b + k) + agg (a + (b + k)) =
         sumRange agg a b + (sumRange agg (a + b) k + agg (a + b + k))
    rw [ih, h1, Nat.add_assoc]

theorem lookback_prefix_sound (agg : Nat → Nat) (t p : Nat) (hp : p < t) :
    exclPrefix agg t = (exclPrefix agg p + agg p) + sumRange agg (p + 1) (t - (p + 1)) := by
  unfold exclPrefix
  have hsplit : t = (p + 1) + (t - (p + 1)) := by omega
  conv => lhs; rw [hsplit]
  rw [sumRange_split]
  simp only [sumRange, Nat.zero_add]

inductive LookbackStatus where
  | invalid | aggr | prefixDone
  deriving Repr, DecidableEq

def lookbackWindowStep (st : LookbackStatus) (acc cur w winAgg tilePref : Nat) : Nat × Nat :=
  match st with
  | .invalid    => (acc, cur)
  | .aggr       => (acc + winAgg, cur - w)
  | .prefixDone => (acc + tilePref, 0)

theorem lookback_window_aggr_preserves_total (agg : Nat → Nat) (t cur w acc : Nat)
    (hw : 1 ≤ w) (hCur : w ≤ cur + 1) (hLt : cur < t)
    (hInv : acc = sumRange agg (cur + 1) (t - (cur + 1))) :
    (lookbackWindowStep .aggr acc cur w (sumRange agg (cur + 1 - w) w) 0).1 =
      sumRange agg (cur + 1 - w) (t - (cur + 1 - w)) := by
  simp only [lookbackWindowStep, hInv]
  have h1 : t - (cur + 1 - w) = w + (t - (cur + 1)) := by omega
  have h2 : (cur + 1 - w) + w = cur + 1 := by omega
  rw [h1, sumRange_split, h2]
  omega

theorem lookback_prefix_done_completes_total (agg : Nat → Nat) (t p acc : Nat)
    (hp : p < t) (hInv : acc = sumRange agg (p + 1) (t - (p + 1))) :
    (lookbackWindowStep .prefixDone acc p 1 0 (exclPrefix agg p + agg p)).1 =
      exclPrefix agg t := by
  simp only [lookbackWindowStep, hInv]
  rw [lookback_prefix_sound agg t p hp]
  omega

/- Overflow-free dense Group-By admission (signed & unsigned) -/
theorem dense_hint_u64_slot_in_bounds (hmin hmax key denseCap : Nat)
    (_hCap : denseCap > 0) (hOrd : hmin ≤ hmax) (hDelta : hmax - hmin < denseCap)
    (hLo : hmin ≤ key) (hHi : key ≤ hmax) :
    let span := (hmax - hmin) + 1
    let slot := key - hmin
    span ≤ denseCap ∧ slot < span ∧ slot < denseCap := by
  dsimp
  omega

theorem dense_hint_i64_slot_in_bounds (hmin hmax key : Int) (denseCap : Nat)
    (_hCap : denseCap > 0) (hOrd : hmin ≤ hmax)
    (hDelta : Int.toNat (hmax - hmin) < denseCap)
    (hLo : hmin ≤ key) (hHi : key ≤ hmax) :
    let span := Int.toNat (hmax - hmin) + 1
    let slot := Int.toNat (key - hmin)
    span ≤ denseCap ∧ slot < span ∧ slot < denseCap := by
  dsimp
  omega

/- Join mode multiplicity laws -/
inductive JoinMode where
  | inner | leftOuter | leftSemi | leftAnti
  deriving Repr, DecidableEq

def joinEmitCount (mode : JoinMode) (isProbeNull : Bool) (matchCnt : Nat) : Nat :=
  let eff := if isProbeNull then 0 else matchCnt
  match mode with
  | .inner => eff
  | .leftOuter => if eff == 0 then 1 else eff
  | .leftSemi => if eff > 0 then 1 else 0
  | .leftAnti => if eff == 0 then 1 else 0

def leftOuterRightValid (buildRow : Nat) : Bool :=
  decide (buildRow ≠ 0xFFFFFFFF)

theorem join_inner_null_zero (m : Nat) : joinEmitCount .inner true m = 0 := rfl
theorem join_semi_null_zero (m : Nat) : joinEmitCount .leftSemi true m = 0 := rfl
theorem join_outer_at_least_one (n : Bool) (m : Nat) :
    joinEmitCount .leftOuter n m ≥ 1 := by
  unfold joinEmitCount
  cases n
  · cases m <;> simp
  · simp

theorem join_semi_anti_partition (n : Bool) (m : Nat) :
    joinEmitCount .leftSemi n m + joinEmitCount .leftAnti n m = 1 := by
  unfold joinEmitCount
  cases n
  · cases m <;> rfl
  · rfl

theorem left_outer_null_row_invalid : leftOuterRightValid 0xFFFFFFFF = false := rfl

end AlienDwGpu.RelSemantics
