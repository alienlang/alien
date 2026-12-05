import Lean

/-! Integer model of EXP-MOBILE §4.2. Divisions use `Int.ediv`; on the
accepted branch every runtime dividend is nonnegative, so truncating and
Euclidean division agree. The model does not assume C11 equivalence. -/

namespace AlienMobile

def clamp (x lo hi : Int) : Int := if x < lo then lo else if x > hi then hi else x

def clampedScroll (total viewport h raw : Int) : Int :=
  clamp raw 0 (max 0 (total * h - viewport))

def maxRows (scale h : Int) : Int := min 256 ((2097152 * 256) / scale / h)

def worstVisRows (total viewport h : Int) : Int :=
  if total = 0 ∨ viewport = 0 then 0 else min total ((viewport - 1) / h + 2)

def mobLazyCheck (total viewport h scale : Int) : Int :=
  if worstVisRows total viewport h > maxRows scale h then -11 else 0

def visible (total viewport h raw : Int) : Int × Int :=
  if total = 0 ∨ viewport = 0 then (0, 0)
  else
    let scroll := clampedScroll total viewport h raw
    (scroll / h, min total ((scroll + viewport + h - 1) / h))

def visCount (total viewport h raw : Int) : Int :=
  let (vf, ve) := visible total viewport h raw
  ve - vf

def window (total viewport h scale overscan raw : Int) : Int × Int :=
  if total = 0 ∨ viewport = 0 then (0, 0)
  else
    let (vf, ve) := visible total viewport h raw
    let rem := maxRows scale h - (ve - vf)
    let top := min overscan (min vf (rem / 2))
    let bot := min overscan (min (total - ve) (rem - top))
    (vf - top, ve + bot)

def logicalBase (origin span content surface : Int) : Int :=
  clamp (origin - (surface - span) / 2) 0 (max 0 (content - surface))

private theorem clamp_bounds (x lo hi : Int) (ordered : lo ≤ hi) :
    lo ≤ clamp x lo hi ∧ clamp x lo hi ≤ hi := by
  unfold clamp
  split <;> (try split) <;> omega

private theorem max_rows_nonneg (scale h : Int) (hs : 0 < scale) (hh : 0 < h) :
    0 ≤ maxRows scale h :=
  Int.le_min.mpr ⟨by decide, Int.ediv_nonneg (Int.ediv_nonneg (by decide) (by omega)) (by omega)⟩

/-- The Alien max-row kernel includes a redundant lower clamp. -/
theorem mob_lazy_max_rows_agrees (scale h : Int) (hs : 0 < scale) (hh : 0 < h) :
    clamp ((2097152 * 256) / scale / h) 0 256 = maxRows scale h := by
  have nonneg : 0 ≤ (2097152 * 256) / scale / h :=
    Int.ediv_nonneg (Int.ediv_nonneg (by decide) (by omega)) (by omega)
  unfold clamp maxRows
  rw [Int.min_def]
  split <;> (try split) <;> (try split) <;> omega

/-- For an active list, the Alien worst-visible clamp agrees with the normative min. -/
theorem mob_lazy_worst_vis_agrees (total viewport h : Int)
    (hv : 0 < viewport) (hh : 0 < h) :
    clamp ((viewport - 1) / h + 2) 0 total = worstVisRows total viewport h := by
  have nonneg : 0 ≤ (viewport - 1) / h := Int.ediv_nonneg (by omega) (by omega)
  by_cases empty : total = 0
  · simp [worstVisRows, empty, clamp]
    omega
  · simp only [worstVisRows, ite_eq_right (show ¬ (total = 0 ∨ viewport = 0) by omega),
      clamp, Int.min_def]
    split <;> (try split) <;> (try split) <;> omega

/-- A viewport is rejected independently of the raw scroll sample. -/
theorem mob_lazy_guard_theorem (total viewport h scale : Int)
    (reject : worstVisRows total viewport h > maxRows scale h) :
    mobLazyCheck total viewport h scale = -11 := by
  simp [mobLazyCheck, reject]

private theorem visible_order (total viewport h raw : Int)
    (ht : 0 ≤ total) (hv : 0 ≤ viewport) (hh : 0 < h) :
    0 ≤ (visible total viewport h raw).1 ∧
    (visible total viewport h raw).1 ≤ (visible total viewport h raw).2 ∧
    (visible total viewport h raw).2 ≤ total := by
  unfold visible
  split
  · exact ⟨by decide, by decide, ht⟩
  · rename_i active
    let s := clampedScroll total viewport h raw
    change 0 ≤ s / h ∧ s / h ≤ min total ((s + viewport + h - 1) / h) ∧
      min total ((s + viewport + h - 1) / h) ≤ total
    have hs := clamp_bounds raw 0 (max 0 (total * h - viewport)) (Int.le_max_left ..)
    have hcontent : 0 < total * h := Int.mul_pos (by omega) hh
    have hslt : s < total * h := calc
      s ≤ max 0 (total * h - viewport) := hs.2
      _ < total * h := by rw [Int.max_def]; split <;> omega
    exact ⟨Int.ediv_nonneg hs.1 (by omega),
      Int.le_min.mpr ⟨Int.le_of_lt (Int.ediv_lt_of_lt_mul hh hslt),
        Int.ediv_le_ediv hh (by omega)⟩, Int.min_le_left ..⟩

/-- A sub-row offset contributes at most one extra row beyond the viewport's
own ceiling. Clipping the end at total can only reduce that count. -/
theorem mob_lazy_vis_le_worst (total viewport h raw : Int)
    (ht : 0 ≤ total) (hv : 0 ≤ viewport) (hh : 0 < h) :
    visCount total viewport h raw ≤ worstVisRows total viewport h := by
  have order := visible_order total viewport h raw ht hv hh
  by_cases empty : total = 0 ∨ viewport = 0
  · simp [visCount, visible, worstVisRows, empty]
  · simp only [visCount, visible, worstVisRows, ite_eq_right empty] at order ⊢
    let s := clampedScroll total viewport h raw
    change min total ((s + viewport + h - 1) / h) - s / h ≤
      min total ((viewport - 1) / h + 2)
    apply Int.le_min.mpr
    constructor
    · change 0 ≤ s / h ∧ _ at order
      have := Int.min_le_left total ((s + viewport + h - 1) / h)
      omega
    · have hs := (Int.ediv_lt_iff_lt_mul hh).mp (show s / h < s / h + 1 by omega)
      have hv' := (Int.ediv_lt_iff_lt_mul hh).mp
        (show (viewport - 1) / h < (viewport - 1) / h + 1 by omega)
      have upper : (s + viewport + h - 1) / h < s / h + (viewport - 1) / h + 3 := by
        apply Int.ediv_lt_of_lt_mul hh
        simp only [Int.add_mul, show (1 : Int) * h = h by simp] at hs hv' ⊢
        omega
      have := Int.min_le_right total ((s + viewport + h - 1) / h)
      omega

/-- The accepted window respects index, row, physical span, empty-list, and
overscan-relative span limits for every integer scroll request. -/
theorem mob_lazy_success_bounds (total viewport h scale overscan raw : Int)
    (ht : 0 ≤ total) (hv : 0 ≤ viewport) (hh : 0 < h) (hs : 0 < scale)
    (ho : 0 ≤ overscan) (accept : worstVisRows total viewport h ≤ maxRows scale h) :
    let (first, last) := window total viewport h scale overscan raw
    (0 ≤ first ∧ first ≤ last ∧ last ≤ total) ∧
    (last - first ≤ maxRows scale h ∧ last - first ≤ 256) ∧
    (last - first) * h * scale ≤ 2097152 * 256 ∧
    ((total = 0 ∨ viewport = 0) → first = 0 ∧ last = 0) ∧
    (last - first) * h ≤ viewport + (2 * overscan + 2) * h := by
  by_cases empty : total = 0 ∨ viewport = 0
  · have rows := max_rows_nonneg scale h hs hh
    have span := Int.mul_nonneg (show 0 ≤ 2 * overscan + 2 by omega) (Int.le_of_lt hh)
    simp [window, empty, ht, rows]
    omega
  · let vf := (visible total viewport h raw).1
    let ve := (visible total viewport h raw).2
    let rem := maxRows scale h - (ve - vf)
    let top := min overscan (min vf (rem / 2))
    let bot := min overscan (min (total - ve) (rem - top))
    let first := vf - top
    let last := ve + bot
    simp only [window, ite_eq_right empty]
    -- Reduce pair destructuring without expanding either arithmetic pipeline.
    change (0 ≤ first ∧ first ≤ last ∧ last ≤ total) ∧
      (last - first ≤ maxRows scale h ∧ last - first ≤ 256) ∧
      (last - first) * h * scale ≤ 2097152 * 256 ∧
      ((total = 0 ∨ viewport = 0) → first = 0 ∧ last = 0) ∧
      (last - first) * h ≤ viewport + (2 * overscan + 2) * h
    have order : 0 ≤ vf ∧ vf ≤ ve ∧ ve ≤ total := visible_order total viewport h raw ht hv hh
    have worst : ve - vf ≤ worstVisRows total viewport h :=
      mob_lazy_vis_le_worst total viewport h raw ht hv hh
    have hrem : 0 ≤ rem := by dsimp only [rem]; omega
    have htop0 : 0 ≤ top := Int.le_min.mpr ⟨ho, Int.le_min.mpr ⟨order.1, by omega⟩⟩
    have htopV : top ≤ vf := Int.le_trans (Int.min_le_right ..) (Int.min_le_left ..)
    have htopR : top ≤ rem / 2 := Int.le_trans (Int.min_le_right ..) (Int.min_le_right ..)
    have hbot0 : 0 ≤ bot := Int.le_min.mpr ⟨ho, Int.le_min.mpr ⟨by omega, by omega⟩⟩
    have hbotT : bot ≤ total - ve := Int.le_trans (Int.min_le_right ..) (Int.min_le_left ..)
    have hbotR : bot ≤ rem - top := Int.le_trans (Int.min_le_right ..) (Int.min_le_right ..)
    have hrow : last - first ≤ maxRows scale h := by dsimp only [last, first, rem] at *; omega
    have hcap : maxRows scale h ≤ 256 := Int.min_le_left ..
    have hspan : maxRows scale h ≤ (2097152 * 256) / scale / h := Int.min_le_right ..
    have hvdiv : ve - vf ≤ (viewport - 1) / h + 2 := by
      simp only [worstVisRows, ite_eq_right empty] at worst
      exact Int.le_trans worst (Int.min_le_right ..)
    have hov : last - first ≤ (viewport - 1) / h + 2 * overscan + 2 := by
      have : top ≤ overscan := Int.min_le_left ..
      have : bot ≤ overscan := Int.min_le_left ..
      dsimp only [first, last]
      omega
    refine ⟨?_, ⟨hrow, Int.le_trans hrow hcap⟩, ?_, (fun h => (empty h).elim), ?_⟩
    · dsimp only [first, last]; omega
    · have q := Int.ediv_mul_le ((2097152 * 256) / scale) (Int.ne_of_gt hh)
      have s := Int.ediv_mul_le (2097152 * 256) (Int.ne_of_gt hs)
      exact Int.le_trans (Int.mul_le_mul_of_nonneg_right
        (Int.le_trans (Int.mul_le_mul_of_nonneg_right (Int.le_trans hrow hspan) (by omega)) q)
        (by omega)) s
    · have mul := Int.mul_le_mul_of_nonneg_right hov (Int.le_of_lt hh)
      have floor := Int.ediv_mul_le (viewport - 1) (Int.ne_of_gt hh)
      rw [show (viewport - 1) / h + 2 * overscan + 2 =
        (viewport - 1) / h + (2 * overscan + 2) by omega, Int.add_mul] at mul
      omega

/-- Rebasing never clips either end of a window that fits in half the surface. -/
theorem mob_lazy_surface_runway (O W content S : Int)
    (surfaceNonneg : 0 ≤ S) (half : W ≤ S / 2) (originNonneg : 0 ≤ O)
    (fits : O + W ≤ content) :
    logicalBase O W content S ≤ O ∧ O + W ≤ logicalBase O W content S + S := by
  simp only [logicalBase, clamp, Int.max_def]
  split <;> (try split) <;> (try split) <;> omega

/-- The physical surface for the live scale contains the whole accepted window. -/
theorem mob_lazy_window_runway (total viewport h scale overscan raw : Int)
    (ht : 0 ≤ total) (hv : 0 ≤ viewport) (hh : 0 < h) (hs : 0 < scale)
    (ho : 0 ≤ overscan) (accept : worstVisRows total viewport h ≤ maxRows scale h) :
    let (first, last) := window total viewport h scale overscan raw
    let O := first * h
    let W := (last - first) * h
    let S := 2 * ((2097152 * 256) / scale)
    let B := logicalBase O W (total * h) S
    B ≤ O ∧ O + W ≤ B + S := by
  have bounds := mob_lazy_success_bounds total viewport h scale overscan raw ht hv hh hs ho accept
  cases hw : window total viewport h scale overscan raw with
  | mk first last =>
    rw [hw] at bounds
    dsimp only at bounds ⊢
    have q0 : 0 ≤ (2097152 * 256 : Int) / scale := Int.ediv_nonneg (by decide) (by omega)
    have rows : last - first ≤ (2097152 * 256) / scale / h :=
      Int.le_trans bounds.2.1.1 (Int.min_le_right ..)
    have span : (last - first) * h ≤ (2097152 * 256) / scale :=
      Int.le_trans (Int.mul_le_mul_of_nonneg_right rows (by omega))
        (Int.ediv_mul_le ((2097152 * 256) / scale) (Int.ne_of_gt hh))
    have origin : 0 ≤ first * h := Int.mul_nonneg bounds.1.1 (by omega)
    have lastFits : last * h ≤ total * h := Int.mul_le_mul_of_nonneg_right bounds.1.2.2 (by omega)
    apply mob_lazy_surface_runway _ _ _ _ (by omega) (by omega) origin
    rw [Int.sub_mul]
    omega

-- Keep the tight remaining-budget fixture in step with the runtime gate.
#guard window 500 4048 16 16 64 1600 == (99, 355)

#print axioms clamp_bounds
#print axioms max_rows_nonneg
#print axioms visible_order
#print axioms mob_lazy_max_rows_agrees
#print axioms mob_lazy_worst_vis_agrees
#print axioms mob_lazy_guard_theorem
#print axioms mob_lazy_vis_le_worst
#print axioms mob_lazy_success_bounds
#print axioms mob_lazy_surface_runway
#print axioms mob_lazy_window_runway

end AlienMobile
