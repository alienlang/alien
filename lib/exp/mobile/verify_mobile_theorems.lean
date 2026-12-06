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

-- =============================================================================
-- Wave 3 Core Invariants (docs/EXP-MOBILE-WAVE3.md §A.4, §A.5.3, §A.5.4)
-- =============================================================================

/-- Profile-gated AMEV event admission matching am_profile_event_admitted.
    Event kind 10 is a permanent reserved hole across ALL profiles. -/
def eventKindAdmitted (profile kind : Nat) : Bool :=
  if kind == 10 then false
  else if profile == 0 then
    kind >= 1 && kind <= 9
  else if profile == 1 then
    (kind >= 1 && kind <= 9) || (kind >= 11 && kind <= 16)
  else false

/-- Theorem 1 (Wave 3 §A.4): Event kind 10 is permanently rejected in every profile. -/
theorem wave3_event10_permanent_hole (profile : Nat) :
    eventKindAdmitted profile 10 = false := by
  simp [eventKindAdmitted]

/-- Theorem 2 (Wave 3 §A.2): Legacy profile admits strictly kinds 1..9 (never Wave 3 11..16). -/
theorem wave3_legacy_rejects_wave3_events (kind : Nat) (h : kind >= 10) :
    eventKindAdmitted 0 kind = false := by
  simp only [eventKindAdmitted]
  split
  · rfl
  · simp; omega

/-- Batch admission rule for AM_EV_DEEP_LINK (kind = 15): if any record is a deep link,
    the batch must be a singleton (length == 1). -/
def batchAdmitsDeepLink (kinds : List Nat) : Bool :=
  if kinds.contains 15 then kinds.length == 1 else true

/-- Theorem 3 (Wave 3 §A.5.4): Any admitted batch containing AM_EV_DEEP_LINK has length 1. -/
theorem wave3_deeplink_singleton_required (kinds : List Nat)
    (hHas : kinds.contains 15 = true)
    (hAdm : batchAdmitsDeepLink kinds = true) :
    kinds.length = 1 := by
  simp only [batchAdmitsDeepLink] at hAdm
  rw [hHas] at hAdm
  simp at hAdm
  exact hAdm

/-- Wave 3 atomic [VIEWPORT, INSETS] staging model matching am_runtime.c commit/abort. -/
structure EnvState where
  envGen : Nat
  safeL  : Nat
  safeR  : Nat
  kbBot  : Nat
  deriving DecidableEq

structure StagedApp where
  committed : EnvState
  pending   : Option EnvState

def stagePairedInsets (s : StagedApp) (next : EnvState) : StagedApp :=
  { s with pending := some next }

def commitApp (s : StagedApp) : StagedApp :=
  match s.pending with
  | some p => { committed := p, pending := none }
  | none   => s

def abortApp (s : StagedApp) : StagedApp :=
  { s with pending := none }

/-- Theorem 4 (Wave 3 §A.5.3): Staging paired insets followed by commit updates
    committed state atomically and clears pending; abort leaves committed untouched. -/
theorem wave3_insets_commit_abort_safety (s : StagedApp) (next : EnvState) :
    (commitApp (stagePairedInsets s next)).committed = next ∧
    (commitApp (stagePairedInsets s next)).pending = none ∧
    (abortApp (stagePairedInsets s next)).committed = s.committed ∧
    (abortApp (stagePairedInsets s next)).pending = none := by
  simp [stagePairedInsets, commitApp, abortApp]

/-- Wave 3 offered root rect computation (clamped non-negative inside viewport). -/
def offeredWidth (vpW safeL safeR : Int) : Int :=
  max 0 (vpW - safeL - safeR)

def offeredHeight (vpH safeT safeB kbBot : Int) : Int :=
  max 0 (vpH - safeT - max safeB kbBot)

/-- Theorem 5 (Wave 3 §A.5.3): Offered root rect is always non-negative and never
    exceeds the viewport dimensions for non-negative viewport and insets. -/
theorem wave3_offered_root_rect_bounds (vpW vpH safeL safeR safeT safeB kbBot : Int)
    (hW : 0 ≤ vpW) (hH : 0 ≤ vpH)
    (hL : 0 ≤ safeL) (hR : 0 ≤ safeR) (hT : 0 ≤ safeT) (hB : 0 ≤ safeB) (hK : 0 ≤ kbBot) :
    0 ≤ offeredWidth vpW safeL safeR ∧ offeredWidth vpW safeL safeR ≤ vpW ∧
    0 ≤ offeredHeight vpH safeT safeB kbBot ∧ offeredHeight vpH safeT safeB kbBot ≤ vpH := by
  simp only [offeredWidth, offeredHeight, Int.max_def]
  split <;> (try split) <;> (try split) <;> omega

-- =============================================================================
-- Direct Native ARM64 AOT Invariants (lib/exp/mobile/aot_arm64*.aln)
-- =============================================================================

/-- 16-byte stack frame alignment matching align16 in aot_arm64_mir.aln. -/
def arm64Align16 (n : Nat) : Nat :=
  let r := n % 16
  if r == 0 then n else n + (16 - r)

def arm64FrameBytes (maxSlots : Nat) : Nat :=
  arm64Align16 (maxSlots * 8) + 64

/-- Theorem 6 (ARM64 AAPCS64): Every compiled function frame is 16-byte aligned,
    at least 64 bytes (save area), and strictly covers all local slots + save area. -/
theorem arm64_frame_align16_safe (maxSlots : Nat) :
    arm64FrameBytes maxSlots % 16 = 0 ∧
    arm64FrameBytes maxSlots ≥ maxSlots * 8 + 64 ∧
    arm64FrameBytes maxSlots ≥ 64 := by
  simp only [arm64FrameBytes, arm64Align16]
  by_cases h : (maxSlots * 8) % 16 = 0
  · simp [h]; omega
  · have hb : ((maxSlots * 8) % 16 == 0) = false := beq_false_of_ne h
    simp [hb]; omega

/-- Theorem 7 (ARM64 Inline 59-bit I_MOB Overflow Check): For any integer sum,
    our inline ARM64 tagged result r = sum * 8 satisfies the 61-bit signed bound
    [-2^61, 2^61 - 8] (checked via ASR #61 + 1 <= 1) iff sum is in the exact
    59-bit I_MOB range [-2^58, 2^58 - 1], and preserves AM_TAG_FIXNUM = 0. -/
theorem arm64_i59_tagged_overflow_exact (sum : Int) :
    let r := sum * 8
    ((-(2 ^ 61 : Int) ≤ r ∧ r ≤ (2 ^ 61 : Int) - 8) ↔
     (-(2 ^ 58 : Int) ≤ sum ∧ sum ≤ (2 ^ 58 : Int) - 1)) ∧
    r % 8 = 0 := by
  constructor
  · constructor <;> intro h <;> omega
  · omega

/-- Runtime struct type_tag formula matching aot_c11.aln, aot_arm64_mir.aln & am_vm.c. -/
def runtimeStructTag (tidx cid : Nat) : Nat :=
  let tid := if tidx == 32512 || tidx == 32000 then tidx else tidx + 1
  tid * 65536 + cid

/-- Theorem 8 (ARM64 Struct Tag Safety): User struct tags (tidx < 31999, cid < 65536)
    are injective and never collide with system Event (32000) or Effect (32512) tags. -/
theorem arm64_runtime_struct_tag_safe (t1 c1 t2 c2 : Nat)
    (ht1 : t1 < 31999) (hc1 : c1 < 65536) (ht2 : t2 < 31999) (hc2 : c2 < 65536) :
    (runtimeStructTag t1 c1 = runtimeStructTag t2 c2 → t1 = t2 ∧ c1 = c2) ∧
    runtimeStructTag t1 c1 / 65536 ≠ 32000 ∧
    runtimeStructTag t1 c1 / 65536 ≠ 32512 := by
  have h1 : runtimeStructTag t1 c1 = (t1 + 1) * 65536 + c1 := by
    simp only [runtimeStructTag]
    have : (t1 == 32512 || t1 == 32000) = false := by
      cases h : (t1 == 32512) <;> cases h' : (t1 == 32000) <;> simp_all <;> omega
    simp [this]
  have h2 : runtimeStructTag t2 c2 = (t2 + 1) * 65536 + c2 := by
    simp only [runtimeStructTag]
    have : (t2 == 32512 || t2 == 32000) = false := by
      cases h : (t2 == 32512) <;> cases h' : (t2 == 32000) <;> simp_all <;> omega
    simp [this]
  rw [h1, h2]
  refine ⟨?_, ?_, ?_⟩ <;> omega

/-- Theorem 9 (ARM64 AmAotVTable Relocation Bounds): All 6 pointer relocation
    offsets (16, 32, 40, 48, 56, 64) are 8-byte aligned and fit inside 72 bytes. -/
theorem arm64_vtable_offsets_valid :
    [16, 32, 40, 48, 56, 64].all (fun off => off % 8 == 0 && off + 8 <= 72) = true := by
  decide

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
#print axioms wave3_event10_permanent_hole
#print axioms wave3_legacy_rejects_wave3_events
#print axioms wave3_deeplink_singleton_required
#print axioms wave3_insets_commit_abort_safety
#print axioms wave3_offered_root_rect_bounds
#print axioms arm64_frame_align16_safe
#print axioms arm64_i59_tagged_overflow_exact
#print axioms arm64_runtime_struct_tag_safe
#print axioms arm64_vtable_offsets_valid

end AlienMobile
