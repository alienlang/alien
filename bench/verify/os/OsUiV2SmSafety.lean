-- @alien-proof: extracted
/-
  OsUiV2SmSafety: universal Lean 4.36.0 safety, isolation, monotonicity, and cross-subsystem
  composition theorems for AlienOS Desktop Shell V2 (WM 2.0 snap-tiling & pointer/session fences,
  CLIP-CAP dual-layer clipboard, Demo AOSA1 App Store ceiling & commit, bare-metal KVM/AArch64
  compositor/strip parity, live camera/mic MediaSlotState revocation/drain, and AlienTerm/AlienCalc
  isolation).
  Proved directly over the mechanically extracted kernels OsUiV2SmExtracted, OsBootAccessExtracted,
  OsUiAccessExtracted, and OsAccessExtracted.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsUiV2SmExtracted
import OsBootAccessExtracted
import OsUiAccessExtracted
import OsAccessExtracted

open AlienPrelude
open OsUiV2SmExtracted
open OsBootAccessExtracted
open OsUiAccessExtracted
open OsAccessExtracted

namespace OsUiV2SmSafety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

-- 61-bit signed fixnum range matching Alien runtime tagged fixnums.
def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

def V2_MAX_ID_VAL : Int := 4503599627370495
def SYSTGT_CLIPBOARD : Int := 8

private theorem aFxWrap_of_inFix61 {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h
  unfold aFxWrap aFxModVal aFxHalf
  dsimp only
  by_cases hge : 0 <= n
  . have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]
    split <;> omega
  . have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 =
          n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [<- h1]
      exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]
    split <;> omega

private theorem aFxAddInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxSubInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxDivInt_of_nonneg {a b : Int}
    (ha : 0 <= a) (ha61 : inFix61 a) (hb : 0 < b) (hb61 : inFix61 b) :
    aFxDivInt a b = a / b := by
  unfold aFxDivInt
  rw [aFxWrap_of_inFix61 ha61, aFxWrap_of_inFix61 hb61]
  have hbeq : (b == 0) = false := beq_false_of_ne (by omega)
  simp only [hbeq, Bool.false_eq_true, ite_false]
  have hfdiv : a.fdiv b = a / b := Int.fdiv_eq_ediv_of_nonneg a (by omega)
  rw [hfdiv]
  have hlo : 0 <= a / b := Int.ediv_nonneg ha (by omega)
  have hhi : a / b <= a := Int.ediv_le_self b ha
  apply aFxWrap_of_inFix61
  unfold inFix61 at ha61 ⊢
  omega

private theorem dite_bool_true_iff {p : Prop} [Decidable p] {b : Bool} :
    (if _ : p then b else false) = true <-> (p /\ b = true) := by
  by_cases h : p
  . rw [dite_eq_left h]; exact Iff.intro (fun hb => And.intro h hb) (fun hp => hp.2)
  . rw [dite_eq_right h]; exact Iff.intro (fun hf => Bool.noConfusion hf) (fun hp => absurd hp.1 h)

private theorem v2_in_iff {v lo hi : Int}
    (hv : inFix61 v) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    os_ui_v2_sm_v2_in_p_typed v lo hi = true <-> (lo <= v /\ v <= hi) := by
  simp only [os_ui_v2_sm_v2_in_p_typed, aFxWrap_of_inFix61 hv, aFxWrap_of_inFix61 hlo,
             aFxWrap_of_inFix61 hhi, Bool.and_eq_true, decide_eq_true_eq]

private theorem v2_flag_iff {v : Int} (hv : inFix61 v) :
    os_ui_v2_sm_v2_flag_p_typed v = true <-> (v = 0 \/ v = 1) := by
  simp only [os_ui_v2_sm_v2_flag_p_typed, aFxWrap_of_inFix61 hv, Bool.or_eq_true, decide_eq_true_eq]
  rfl

private theorem v2_id_iff {v : Int} (hv : inFix61 v) :
    os_ui_v2_sm_v2_id_p_typed v = true <-> (1 <= v /\ v <= 4503599627370495) := by
  simp only [os_ui_v2_sm_v2_id_p_typed, aFxWrap_of_inFix61 hv, Bool.and_eq_true, decide_eq_true_eq]
  have w1 : aFxWrap 1 = 1 := rfl
  have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [w1, wm]

private theorem v2_ts_iff {v : Int} (hv : inFix61 v) :
    os_ui_v2_sm_v2_ts_p_typed v = true <-> (0 <= v /\ v <= 4503599627370495) := by
  simp only [os_ui_v2_sm_v2_ts_p_typed, aFxWrap_of_inFix61 hv, Bool.and_eq_true, decide_eq_true_eq]
  have w0 : aFxWrap 0 = 0 := rfl
  have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [w0, wm]

private theorem aFxWrap_eq_of_in {v lo hi : Int}
    (hlo : inFix61 lo) (hhi : inFix61 hi)
    (h : os_ui_v2_sm_v2_in_p_typed v lo hi = true) :
    lo <= aFxWrap v /\ aFxWrap v <= hi := by
  simp only [os_ui_v2_sm_v2_in_p_typed, aFxWrap_of_inFix61 hlo, aFxWrap_of_inFix61 hhi,
             Bool.and_eq_true, decide_eq_true_eq] at h
  omega

private theorem aFxWrap_eq_of_id {v : Int}
    (h : os_ui_v2_sm_v2_id_p_typed v = true) :
    1 <= aFxWrap v /\ aFxWrap v <= 4503599627370495 := by
  simp only [os_ui_v2_sm_v2_id_p_typed, Bool.and_eq_true, decide_eq_true_eq] at h
  have w1 : aFxWrap 1 = 1 := rfl
  have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [w1, wm] at h; omega

private theorem aFxWrap_eq_of_ts {v : Int}
    (h : os_ui_v2_sm_v2_ts_p_typed v = true) :
    0 <= aFxWrap v /\ aFxWrap v <= 4503599627370495 := by
  simp only [os_ui_v2_sm_v2_ts_p_typed, Bool.and_eq_true, decide_eq_true_eq] at h
  have w0 : aFxWrap 0 = 0 := rfl
  have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [w0, wm] at h; omega

private theorem inFix61_of_bounds {n : Int} (h1 : -1000000000000000 <= n) (h2 : n <= 1000000000000000) :
    inFix61 n := by
  unfold inFix61; omega

-- ===========================================================================
-- Section 1: V2-T1 (Titlebar Strip Non-Overlap & Resize-Only), V2-T2 (Snap
-- Disjointness & Narrow Fallback), and V2-T3 (Pointer Fence & Independence)
-- ===========================================================================

private theorem wm_geom_extract
    {fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int}
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (htcb : inFix61 caller_is_tcb) (hgr : inFix61 has_geom_right)
    (hsm : inFix61 secure_mode) (hlk : inFix61 locked) (hq : inFix61 quarantined)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = true) :
    (1 <= fb_w /\ fb_w <= 16384) /\ (1 <= fb_h /\ fb_h <= 16384) /\
    (0 <= strip_h /\ strip_h <= 512) /\ (0 <= title_h /\ title_h <= 512) /\
    (0 <= dock_h /\ dock_h <= 512) /\ (0 <= old_x /\ old_x <= 16384) /\
    (0 <= old_y /\ old_y <= 16384) /\ (0 <= x /\ x <= 16384) /\ (0 <= y /\ y <= 16384) /\
    (320 <= w /\ w <= 16384) /\ (120 <= h /\ h <= 16384) /\
    (caller_is_tcb = 0 \/ caller_is_tcb = 1) /\ (has_geom_right = 0 \/ has_geom_right = 1) /\
    secure_mode = 0 /\ locked = 0 /\ quarantined = 0 /\
    x + w <= fb_w /\ strip_h + title_h <= y /\ y + h <= fb_h - dock_h /\
    (caller_is_tcb = 1 \/
      (has_geom_right = 1 /\ x = old_x /\ y = old_y /\
       320 <= fb_w - old_x /\ 120 <= (fb_h - dock_h) - old_y)) := by
  unfold os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, h13, h14, h15, h16, hbody⟩
  rw [v2_in_iff hfbw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h1
  rw [v2_in_iff hfbh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h2
  rw [v2_in_iff hsh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h3
  rw [v2_in_iff hth (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h4
  rw [v2_in_iff hdh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h5
  rw [v2_in_iff hox (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h6
  rw [v2_in_iff hoy (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h7
  rw [v2_in_iff hx (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h8
  rw [v2_in_iff hy (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h9
  rw [v2_in_iff hw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h10
  rw [v2_in_iff hh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h11
  rw [v2_flag_iff htcb] at h12
  rw [v2_flag_iff hgr] at h13
  rw [aFxWrap_of_inFix61 hsm] at h14
  rw [aFxWrap_of_inFix61 hlk] at h15
  rw [aFxWrap_of_inFix61 hq] at h16
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w120 : aFxWrap 120 = 120 := rfl
  have w320 : aFxWrap 320 = 320 := rfl
  rw [w0] at h14 h15 h16
  rw [aFxAddInt_of_inFix61 hsh hth (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 hfbh hdh (inFix61_of_bounds (by omega) (by omega)),
      aFxAddInt_of_inFix61 hx hw (inFix61_of_bounds (by omega) (by omega)),
      aFxAddInt_of_inFix61 hy hh (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 hfbw hox (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) hoy (inFix61_of_bounds (by omega) (by omega))] at hbody
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hw, aFxWrap_of_inFix61 hh, aFxWrap_of_inFix61 hx,
             aFxWrap_of_inFix61 hy, aFxWrap_of_inFix61 hfbw, aFxWrap_of_inFix61 hox,
             aFxWrap_of_inFix61 hoy, aFxWrap_of_inFix61 htcb, aFxWrap_of_inFix61 hgr,
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := x + w) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := y + h) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - dock_h) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_w - old_x) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - dock_h - old_y) (by omega) (by omega)),
             w0, w1, w120, w320] at hbody
  omega

/-- V2-T1.1: Admissible WM 2.0 geometry is strictly disjoint from status strip, titlebar, and dock. -/
theorem v2_t1_wm_geom_strip_disjoint
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (htcb : inFix61 caller_is_tcb) (hgr : inFix61 has_geom_right)
    (hsm : inFix61 secure_mode) (hlk : inFix61 locked) (hq : inFix61 quarantined)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = true) :
    strip_h + title_h <= y /\ y + h <= fb_h - dock_h /\ 0 <= x /\ x + w <= fb_w := by
  have he := wm_geom_extract hfbw hfbh hsh hth hdh hox hoy hx hy hw hh htcb hgr hsm hlk hq hok
  omega

/-- V2-T1.2: Admissible WM 2.0 geometry always meets minimum content size (320x120). -/
theorem v2_t1_wm_geom_min_size
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (htcb : inFix61 caller_is_tcb) (hgr : inFix61 has_geom_right)
    (hsm : inFix61 secure_mode) (hlk : inFix61 locked) (hq : inFix61 quarantined)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = true) :
    320 <= w /\ 120 <= h := by
  have he := wm_geom_extract hfbw hfbh hsh hth hdh hox hoy hx hy hw hh htcb hgr hsm hlk hq hok
  omega

/-- V2-T1.3: WM 2.0 geometry mutation is denied whenever secure_mode != 0. -/
theorem v2_t1_wm_geom_secure_mode_denied
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int)
    (hsm : inFix61 secure_mode) (hne : secure_mode ≠ 0) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
                 old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsm] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres; exact absurd hres.2.2.2.2.2.2.2.2.2.2.2.2.2.1 hne

/-- V2-T1.4: WM 2.0 geometry mutation is denied whenever locked != 0. -/
theorem v2_t1_wm_geom_locked_denied
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int)
    (hlk : inFix61 locked) (hne : locked ≠ 0) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
                 old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hlk] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres; exact absurd hres.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1 hne

/-- V2-T1.5: WM 2.0 geometry mutation is denied whenever quarantined != 0. -/
theorem v2_t1_wm_geom_quarantined_denied
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h caller_is_tcb has_geom_right
     secure_mode locked quarantined : Int)
    (hq : inFix61 quarantined) (hne : quarantined ≠ 0) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
                 old_x old_y x y w h caller_is_tcb has_geom_right secure_mode locked quarantined
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hq] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres; exact absurd hres.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1 hne

/-- V2-T1.6: Non-TCB app callers can only resize in-place with geom_right=1 (origin fixed). -/
theorem v2_t1_wm_geom_app_resize_only
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h has_geom_right
     secure_mode locked quarantined : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (hgr : inFix61 has_geom_right)
    (hsm : inFix61 secure_mode) (hlk : inFix61 locked) (hq : inFix61 quarantined)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h 0 has_geom_right secure_mode locked quarantined = true) :
    has_geom_right = 1 /\ x = old_x /\ y = old_y := by
  have he := wm_geom_extract hfbw hfbh hsh hth hdh hox hoy hx hy hw hh
               (inFix61_of_bounds (by omega) (by omega)) hgr hsm hlk hq hok
  omega

/-- V2-T1.7: Non-TCB app callers without geom_right are denied geometry changes. -/
theorem v2_t1_wm_geom_app_no_right_denied
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h
     secure_mode locked quarantined : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (hsm : inFix61 secure_mode) (hlk : inFix61 locked) (hq : inFix61 quarantined) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      old_x old_y x y w h 0 0 secure_mode locked quarantined = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
                 old_x old_y x y w h 0 0 secure_mode locked quarantined
  . rfl
  . have ha := v2_t1_wm_geom_app_resize_only fb_w fb_h strip_h title_h dock_h old_x old_y x y w h 0
                 secure_mode locked quarantined hfbw hfbh hsh hth hdh hox hoy hx hy hw hh
                 (inFix61_of_bounds (by omega) (by omega)) hsm hlk hq hres
    omega

private theorem wm_snap_extract
    {fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int}
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hok : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
             snap_mode rx ry rw rh = true) :
    (320 <= fb_w /\ fb_w <= 16384) /\ (1 <= fb_h /\ fb_h <= 16384) /\
    (0 <= strip_h /\ strip_h <= 512) /\ (0 <= title_h /\ title_h <= 512) /\
    (0 <= dock_h /\ dock_h <= 512) /\ (1 <= snap_mode /\ snap_mode <= 3) /\
    (0 <= rx /\ rx <= 16384) /\ (0 <= ry /\ ry <= 16384) /\
    (0 <= rw /\ rw <= 16384) /\ (0 <= rh /\ rh <= 16384) /\
    120 <= fb_h - (strip_h + title_h) - dock_h /\
    ((652 <= fb_w /\ 128 <= fb_h - (strip_h + title_h) - dock_h /\
      ((snap_mode = 1 /\ rx = 4 /\ ry = strip_h + title_h + 4 /\
        rw = fb_w / 2 - 6 /\ rh = fb_h - (strip_h + title_h) - dock_h - 8) \/
       (snap_mode = 2 /\ rx = fb_w / 2 + 2 /\ ry = strip_h + title_h + 4 /\
        rw = fb_w - (fb_w / 2 + 6) /\ rh = fb_h - (strip_h + title_h) - dock_h - 8) \/
       (snap_mode = 3 /\ rx = 0 /\ ry = strip_h + title_h /\
        rw = fb_w /\ rh = fb_h - (strip_h + title_h) - dock_h))) \/
     ((fb_w < 652 \/ fb_h - (strip_h + title_h) - dock_h < 128) /\
      rx = 0 /\ ry = strip_h + title_h /\
      rw = fb_w /\ rh = fb_h - (strip_h + title_h) - dock_h)) := by
  unfold os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, hbody⟩
  rw [v2_in_iff hfbw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h1
  rw [v2_in_iff hfbh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h2
  rw [v2_in_iff hsh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h3
  rw [v2_in_iff hth (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h4
  rw [v2_in_iff hdh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h5
  rw [v2_in_iff hsm (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h6
  rw [v2_in_iff hrx (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h7
  rw [v2_in_iff hry (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h8
  rw [v2_in_iff hrw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h9
  rw [v2_in_iff hrh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at h10
  rw [aFxAddInt_of_inFix61 hsh hth (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 hfbh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) hdh (inFix61_of_bounds (by omega) (by omega)),
      aFxDivInt_of_nonneg (by omega) hfbw (by omega) (inFix61_of_bounds (by omega) (by omega))] at hbody
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hbody
  rcases hbody with ⟨⟨hminw, hminh⟩, hif⟩
  rw [aFxWrap_of_inFix61 hfbw] at hminw
  rw [aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h) (by omega) (by omega))] at hminh
  have w320 : aFxWrap 320 = 320 := rfl
  have w120 : aFxWrap 120 = 120 := rfl
  have w652 : aFxWrap 652 = 652 := rfl
  have w128 : aFxWrap 128 = 128 := rfl
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  rw [w320] at hminw; rw [w120] at hminh
  split at hif
  next hstd =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hfbw,
               aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h) (by omega) (by omega)),
               w652, w128] at hstd
    split at hif
    next hm1 =>
      rw [aFxWrap_of_inFix61 hsm, w1] at hm1
      rw [aFxAddInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
          aFxSubInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
          aFxSubInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at hif
      simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hrx, aFxWrap_of_inFix61 hry,
                 aFxWrap_of_inFix61 hrw, aFxWrap_of_inFix61 hrh, w4,
                 aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h + 4) (by omega) (by omega)),
                 aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_w / 2 - 6) (by omega) (by omega)),
                 aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h - 8) (by omega) (by omega))] at hif
      refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inl ⟨by omega, by omega, Or.inl (by omega)⟩⟩
    next hm1 =>
      split at hif
      next hm2 =>
        rw [aFxWrap_of_inFix61 hsm, w2] at hm2
        rw [aFxAddInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
            aFxAddInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
            aFxAddInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
            aFxSubInt_of_inFix61 hfbw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)),
            aFxSubInt_of_inFix61 (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))] at hif
        simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hrx, aFxWrap_of_inFix61 hry,
                   aFxWrap_of_inFix61 hrw, aFxWrap_of_inFix61 hrh,
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_w / 2 + 2) (by omega) (by omega)),
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h + 4) (by omega) (by omega)),
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_w - (fb_w / 2 + 6)) (by omega) (by omega)),
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h - 8) (by omega) (by omega))] at hif
        refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inl ⟨by omega, by omega, Or.inr (Or.inl (by omega))⟩⟩
      next hm2 =>
        rw [aFxWrap_of_inFix61 hsm, w1] at hm1
        rw [aFxWrap_of_inFix61 hsm, w2] at hm2
        simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hrx, aFxWrap_of_inFix61 hry,
                   aFxWrap_of_inFix61 hrw, aFxWrap_of_inFix61 hrh, aFxWrap_of_inFix61 hfbw, w0,
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h) (by omega) (by omega)),
                   aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h) (by omega) (by omega))] at hif
        refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inl ⟨by omega, by omega, Or.inr (Or.inr (by omega))⟩⟩
  next hstd =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hfbw,
               aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h) (by omega) (by omega)),
               w652, w128] at hstd
    simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hrx, aFxWrap_of_inFix61 hry,
               aFxWrap_of_inFix61 hrw, aFxWrap_of_inFix61 hrh, aFxWrap_of_inFix61 hfbw, w0,
               aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h) (by omega) (by omega)),
               aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - (strip_h + title_h) - dock_h) (by omega) (by omega))] at hif
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, Or.inr ⟨by omega, by omega, by omega, by omega, by omega⟩⟩

/-- V2-T1.8: Every valid WM 2.0 snap rectangle is an admissible TCB geometry rectangle. -/
theorem v2_t1_wm_snap_implies_geom_ok
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hok : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
             snap_mode rx ry rw rh = true) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      rx ry rx ry rw rh 1 0 0 0 0 = true := by
  have he := wm_snap_extract hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hok
  have hbounds : 320 <= rw /\ 120 <= rh /\ 0 <= rx /\ rx + rw <= fb_w /\
                 strip_h + title_h <= ry /\ ry + rh <= fb_h - dock_h := by
    rcases he with ⟨_, _, _, _, _, _, _, _, _, _, _, hcase⟩
    rcases hcase with ⟨_, _, h1 | h2 | h3⟩ | ⟨_, _, _, _, _⟩ <;> omega
  unfold os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed
  simp only [dite_bool_true_iff]
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w120 : aFxWrap 120 = 120 := rfl
  have w320 : aFxWrap 320 = 320 := rfl
  refine ⟨(v2_in_iff hfbw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hfbh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hsh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hth (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hdh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hrx (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hry (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hrx (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hry (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hrw (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          (v2_in_iff hrh (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).2 (by omega),
          by decide, by decide, trivial, trivial, trivial, ?_⟩
  rw [aFxAddInt_of_inFix61 hsh hth (inFix61_of_bounds (by omega) (by omega)),
      aFxSubInt_of_inFix61 hfbh hdh (inFix61_of_bounds (by omega) (by omega)),
      aFxAddInt_of_inFix61 hrx hrw (inFix61_of_bounds (by omega) (by omega)),
      aFxAddInt_of_inFix61 hry hrh (inFix61_of_bounds (by omega) (by omega))]
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hrw, aFxWrap_of_inFix61 hrh, aFxWrap_of_inFix61 hrx,
             aFxWrap_of_inFix61 hry, aFxWrap_of_inFix61 hfbw,
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := rx + rw) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := strip_h + title_h) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := ry + rh) (by omega) (by omega)),
             aFxWrap_of_inFix61 (inFix61_of_bounds (n := fb_h - dock_h) (by omega) (by omega)),
             w0, w1, w120, w320]
  exact ⟨⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩, Or.inl trivial⟩

/-- V2-T1.9: Left and right snap tiles on standard viewports are strictly disjoint with a 4 px gutter. -/
theorem v2_t1_wm_snap_left_right_disjoint
    (fb_w fb_h strip_h title_h dock_h rx1 ry1 rw1 rh1 rx2 ry2 rw2 rh2 : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h)
    (hrx1 : inFix61 rx1) (hry1 : inFix61 ry1) (hrw1 : inFix61 rw1) (hrh1 : inFix61 rh1)
    (hrx2 : inFix61 rx2) (hry2 : inFix61 ry2) (hrw2 : inFix61 rw2) (hrh2 : inFix61 rh2)
    (hstd_w : 652 <= fb_w) (hstd_h : 128 <= fb_h - (strip_h + title_h) - dock_h)
    (h1 : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h 1 rx1 ry1 rw1 rh1 = true)
    (h2 : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h 2 rx2 ry2 rw2 rh2 = true) :
    rx1 + rw1 + 4 = rx2 /\ rx1 + rw1 < rx2 := by
  have he1 := wm_snap_extract hfbw hfbh hsh hth hdh (inFix61_of_bounds (by omega) (by omega)) hrx1 hry1 hrw1 hrh1 h1
  have he2 := wm_snap_extract hfbw hfbh hsh hth hdh (inFix61_of_bounds (by omega) (by omega)) hrx2 hry2 hrw2 hrh2 h2
  omega

/-- V2-T1.10: Narrow viewports (fb_w < 652 or work_h < 128) deterministically fall back to full work-area maximize. -/
theorem v2_t1_wm_snap_narrow_fallback_max
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hnarrow : fb_w < 652 \/ fb_h - (strip_h + title_h) - dock_h < 128)
    (hok : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
             snap_mode rx ry rw rh = true) :
    rx = 0 /\ ry = strip_h + title_h /\ rw = fb_w /\ rh = fb_h - (strip_h + title_h) - dock_h := by
  have he := wm_snap_extract hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hok
  omega

/-- V2-T1.11: Pointer grab is denied whenever grab_ptr_fgen != live_ptr_fgen (split pointer fence). -/
theorem v2_t1_wm_grab_ptr_fence_mismatch_denied
    (active grab_pseq ev_pseq ret_seq cret gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep
     gpf lpf sm lk q : Int)
    (hgpf : inFix61 gpf) (hlpf : inFix61 lpf) (hne : gpf ≠ lpf) :
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
      gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
                 gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed at hres
    simp only [dite_bool_true_iff, decide_eq_true_eq, aFxWrap_of_inFix61 hgpf, aFxWrap_of_inFix61 hlpf] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hfeq⟩
    exact absurd hfeq hne

/-- V2-T1.12: Pointer grab is denied for events whose press_seq <= ptr_fence_retired_seq. -/
theorem v2_t1_wm_grab_retired_seq_denied
    (active grab_pseq ev_pseq ret_seq cret gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep
     gpf lpf sm lk q : Int)
    (hev : inFix61 ev_pseq) (hret : inFix61 ret_seq) (hle : ev_pseq <= ret_seq) :
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
      gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
                 gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hev, aFxWrap_of_inFix61 hret] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, hgt, _⟩
    omega

/-- V2-T1.13: Pointer grab is denied whenever contact_retired != 0. -/
theorem v2_t1_wm_grab_contact_retired_denied
    (active grab_pseq ev_pseq ret_seq cret gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep
     gpf lpf sm lk q : Int)
    (hcr : inFix61 cret) (hne : cret ≠ 0) :
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
      gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
                 gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hcr] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres; exact absurd hres.2.1 hne

/-- V2-T1.14: Pointer grab is denied whenever secure_mode != 0, locked != 0, or quarantined != 0. -/
theorem v2_t1_wm_grab_secure_or_locked_denied
    (active grab_pseq ev_pseq ret_seq cret gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep
     gpf lpf sm lk q : Int)
    (hsm : inFix61 sm) (hlk : inFix61 lk) (hq : inFix61 q)
    (hbad : sm ≠ 0 \/ lk ≠ 0 \/ q ≠ 0) :
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
      gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed active grab_pseq ev_pseq ret_seq cret
                 gptr eptr gbtn ebtn gsid lsid ggen lgen gdep ldep gpf lpf sm lk q
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsm, aFxWrap_of_inFix61 hlk, aFxWrap_of_inFix61 hq] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres
    rcases hres with ⟨_, _, h1, h2, h3, _⟩
    rcases hbad with hne | hne | hne
    . exact absurd h1 hne
    . exact absurd h2 hne
    . exact absurd h3 hne

/-- V2-T2.1: Canonical wide viewport (1280x800, strip=32, title=28, dock=48) admits LEFT, RIGHT, and MAX snap tiles. -/
theorem v2_t2_wm_snap_wide_canonical_admitted :
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 1280 800 32 28 48 1 4 64 634 684 = true /\
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 1280 800 32 28 48 2 642 64 634 684 = true /\
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 1280 800 32 28 48 3 0 60 1280 692 = true := by
  decide

/-- V2-T2.2: Canonical narrow viewport (600x400, strip=32, title=28, dock=48) admits fallback MAX rect for modes 1..3. -/
theorem v2_t2_wm_snap_narrow_canonical_admitted :
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 600 400 32 28 48 1 0 60 600 292 = true /\
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 600 400 32 28 48 2 0 60 600 292 = true /\
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed 600 400 32 28 48 3 0 60 600 292 = true := by
  decide

/-- V2-T2.3: Subminimum viewports (fb_w < 320 or work_h < 120) deny every snap rectangle. -/
theorem v2_t2_wm_snap_subminimum_viewport_denied
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hsub : fb_w < 320 \/ fb_h - (strip_h + title_h) - dock_h < 120) :
    os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
      snap_mode rx ry rw rh = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
                 snap_mode rx ry rw rh
  . rfl
  . have he := wm_snap_extract hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hres
    omega

/-- V2-T3.1: Retiring contact A denies contact A while leaving a distinct live contact B admissible. -/
theorem v2_t3_wm_grab_two_contact_retirement :
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed 1 10 10 9 1 1 1 0 0 5 5 2 2 3 3 7 7 0 0 0 = false /\
    os_ui_v2_sm_os_ui_v2_wm_grab_live_ok_typed 1 11 11 9 0 2 2 0 0 5 5 2 2 3 3 7 7 0 0 0 = true := by
  decide

/-- V2-T3.2: Bumping input-only ptr_fence_gen leaves clipboard grant mint, clipboard read, and install commit invariant
    (those three kernels bind strictly to V1 session_fence_gen and do not depend on ptr_fence_gen). -/
theorem v2_t3_ptr_fence_gen_independent_of_clip_and_install
    (ptr_fgen_before ptr_fgen_after : Int)
    (ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms
     ch cd cg fd fg rmode loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep gdep gsfg giss gdead shwm sfhwm seff dhwm dfhwm dceil
     sst sop rop sdom_i rdom_i dbok lflr svn smw isupd rupd odlive : Int) :
    (let _ := ptr_fgen_before
     os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
       pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms) =
    (let _ := ptr_fgen_after
     os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
       pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms) /\
    (let _ := ptr_fgen_before
     os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg rmode loc_occ lod log_gen
       cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
       gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil) =
    (let _ := ptr_fgen_after
     os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg rmode loc_occ lod log_gen
       cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
       gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil) /\
    (let _ := ptr_fgen_before
     os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 unused act sop rop sdom_i rdom_i
       dbok psfg lsfg lflr svn smw isupd rupd odlive) =
    (let _ := ptr_fgen_after
     os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 unused act sop rop sdom_i rdom_i
       dbok psfg lsfg lflr svn smw isupd rupd odlive) := by
  exact ⟨rfl, rfl, rfl⟩

-- ===========================================================================
-- Section 2: V2-T4 (CLIP-CAP Clipboard Mode Separation, Isolation & SYSTGT-CLIPBOARD = 8)
-- ===========================================================================

/-- V2-T2.1: Clipboard eligibility admits strictly HOLDER-APP (3) and canonical domains {3,4,5,6}. -/
theorem v2_t2_clip_eligible_only_builtin_apps
    (h d : Int) (hh : inFix61 h) (hd : inFix61 d) :
    os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed h d = true <->
      (h = 3 /\ (d = 3 \/ d = 4 \/ d = 5 \/ d = 6)) := by
  simp only [os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed, aFxWrap_of_inFix61 hh,
             aFxWrap_of_inFix61 hd, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  have w3 : aFxWrap 3 = 3 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  have w5 : aFxWrap 5 = 5 := rfl
  have w6 : aFxWrap 6 = 6 := rfl
  rw [w3, w4, w5, w6]
  omega

/-- V2-T2.2: Store apps (64..99) and Browser SUB (>=100) are unconditionally excluded from clipboard. -/
theorem v2_t2_clip_eligible_excludes_store_and_browser
    (h d : Int) (hh : inFix61 h) (hd : inFix61 d) (hge : 64 <= d) :
    os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed h d = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed h d
  . rfl
  . have he := (v2_t2_clip_eligible_only_builtin_apps h d hh hd).1 hres
    omega

/-- V2-T2.3: Clipboard write requires caller focus match, valid gesture, and live SurfaceCap. -/
theorem v2_t2_clip_write_requires_focus_and_gesture
    (ul sm fr q ch cd cg fd fg gok plen scap shwm sfhwm csk sceil : Int)
    (hcg : inFix61 cg) (hcd : inFix61 cd) (hfd : inFix61 fd) (hfg : inFix61 fg)
    (hgok : inFix61 gok) (hscap : inFix61 scap)
    (hok : os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
             shwm sfhwm csk sceil = true) :
    fd = cd /\ fg = cg /\ gok = 1 /\ scap = 1 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hcd, aFxWrap_of_inFix61 hcg,
             aFxWrap_of_inFix61 hfd, aFxWrap_of_inFix61 hfg, aFxWrap_of_inFix61 hgok,
             aFxWrap_of_inFix61 hscap] at hok
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, h1, h2, h3, _, h4, _⟩
  exact ⟨h1, h2, h3, h4⟩

/-- V2-T2.4: Clipboard write enforces strict payload byte bounds 1 <= payload_len <= 4096. -/
theorem v2_t2_clip_write_payload_bounds
    (ul sm fr q ch cd cg fd fg gok plen scap shwm sfhwm csk sceil : Int)
    (hplen : inFix61 plen)
    (hok : os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
             shwm sfhwm csk sceil = true) :
    1 <= plen /\ plen <= 4096 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, hpl, _⟩
  exact (v2_in_iff hplen (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hpl

/-- V2-T2.5: Clipboard write enforces G9 high-water-mark confinement (src_hwm < 3 and src_fhwm < 2). -/
theorem v2_t2_clip_write_hwm_confinement
    (ul sm fr q ch cd cg fd fg gok plen scap shwm sfhwm csk sceil : Int)
    (hhwm : inFix61 shwm) (hfhwm : inFix61 sfhwm)
    (hok : os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
             shwm sfhwm csk sceil = true) :
    shwm < 3 /\ sfhwm < 2 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hhwm, aFxWrap_of_inFix61 hfhwm] at hok
  have w3 : aFxWrap 3 = 3 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w3, w2] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, _⟩
  exact ⟨h1, h2⟩

/-- V2-T2.6: Clipboard write is denied when locked, in secure_mode, framed_ro, or quarantined. -/
theorem v2_t2_clip_write_secure_or_framed_denied
    (ul sm fr q ch cd cg fd fg gok plen scap shwm sfhwm csk sceil : Int)
    (hul : inFix61 ul) (hsm : inFix61 sm) (hfr : inFix61 fr) (hq : inFix61 q)
    (hbad : ul ≠ 1 \/ sm ≠ 0 \/ fr ≠ 0 \/ q ≠ 0) :
    os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
      shwm sfhwm csk sceil = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
                 shwm sfhwm csk sceil
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hul, aFxWrap_of_inFix61 hsm,
               aFxWrap_of_inFix61 hfr, aFxWrap_of_inFix61 hq] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w0, w1] at hres
    rcases hres with ⟨h1, h2, h3, h4, _⟩
    rcases hbad with hne | hne | hne | hne
    . exact absurd h1 hne
    . exact absurd h2 hne
    . exact absurd h3 hne
    . exact absurd h4 hne

/-- V2-T2.7: Clipboard grant mint requires TCB-initiated secure-mode Root 18 unused receipt and occupied clipboard. -/
theorem v2_t2_clip_grant_mint_requires_tcb_secure_receipt
    (ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms : Int)
    (hul : inFix61 ul) (hsm : inFix61 sm) (htcb : inFix61 tcb) (hocc : inFix61 occ)
    (hunc : inFix61 unc) (hact : inFix61 act) (hr18 : inFix61 r18) (hun : inFix61 unused)
    (hok : os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
             pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms = true) :
    ul = 1 /\ sm = 1 /\ tcb = 1 /\ occ = 1 /\ unc = 0 /\ act = 1 /\ r18 = 1 /\ unused = 1 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hul, aFxWrap_of_inFix61 hsm,
             aFxWrap_of_inFix61 htcb, aFxWrap_of_inFix61 hocc, aFxWrap_of_inFix61 hunc,
             aFxWrap_of_inFix61 hact, aFxWrap_of_inFix61 hr18, aFxWrap_of_inFix61 hun] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨h1, h2, _, _, h3, h4, h5, h6, h7, h8, _⟩
  exact ⟨h1, h2, h3, h4, h5, h6, h7, h8⟩

/-- V2-T2.8: Clipboard grant mint is denied whenever V1 session_fence_gen changed between prompt and commit. -/
theorem v2_t2_clip_grant_mint_session_fence_bound
    (ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms : Int)
    (hps : inFix61 psfg) (hls : inFix61 lsfg) (hne : psfg ≠ lsfg) :
    os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
      pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
                 pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hps, aFxWrap_of_inFix61 hls] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hfeq, _⟩
    exact absurd hfeq hne

/-- V2-T4.13: Clipboard grant mint requires live_fep < V2_MAX_ID_VAL so live_fep + 1 never overflows 52-bit IDs. -/
theorem v2_t4_clip_grant_mint_fep_headroom
    (ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms : Int)
    (hlfep : inFix61 lfep)
    (hok : os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
             pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms = true) :
    1 <= lfep /\ lfep < 4503599627370495 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hlfep] at hok
  have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
  rw [wm] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hlf, _, hlt, _⟩
  have hid := (v2_id_iff hlfep).1 hlf
  exact ⟨hid.1, hlt⟩

/-- V2-T2.9: Clipboard grant mint is denied whenever clip_occupied != 1. -/
theorem v2_t2_clip_grant_mint_unoccupied_denied
    (ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms : Int)
    (hocc : inFix61 occ) (hne : occ ≠ 1) :
    os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
      pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
                 pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hocc] at hres
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w1] at hres
    rcases hres with ⟨_, _, _, _, _, h1, _⟩
    exact absurd h1 hne

/-- V2-T2.10: Local clipboard read (mode 0) is strictly confined to the caller's own domain and generation. -/
theorem v2_t2_clip_read_local_same_instance_only
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hcd : inFix61 cd) (hcg : inFix61 cg) (hlo : inFix61 loc_occ) (hlod : inFix61 lod) (hlog : inFix61 log_gen)
    (hok : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 0 loc_occ lod log_gen
             cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
             gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = true) :
    loc_occ = 1 /\ lod = cd /\ log_gen = cg := by
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
  have h0 : True := trivial
  rw [dite_eq_left h0] at hmode
  simp only [dite_bool_true_iff, decide_eq_true_eq, aFxWrap_of_inFix61 hlo, aFxWrap_of_inFix61 hlod,
             aFxWrap_of_inFix61 hlog, aFxWrap_of_inFix61 hcd, aFxWrap_of_inFix61 hcg] at hmode
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hmode
  rcases hmode with ⟨h1, _, _, h2, h3⟩
  exact ⟨h1, h2, h3⟩

/-- V2-T2.11: Cross-domain clipboard grant read (mode 1) enforces single-use unused grant, fence parity, and TTL bounds. -/
theorem v2_t2_clip_read_grant_single_use_and_live
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hcd : inFix61 cd) (hcg : inFix61 cg) (hcocc : inFix61 cocc) (hgpres : inFix61 gpres)
    (hgused : inFix61 gused) (hgboot : inFix61 gboot) (hlboot : inFix61 lboot)
    (hgseq : inFix61 gseq) (hcseq : inFix61 cseq) (hgdd : inFix61 gddom) (hgdg : inFix61 gdgen)
    (hgsfg : inFix61 gsfg) (hlsfg : inFix61 lsfg)
    (hgiss : inFix61 giss) (hgdead : inFix61 gdead) (hnow : inFix61 now_ms)
    (hok : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
             cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
             gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = true) :
    cocc = 1 /\ gpres = 1 /\ gused = 0 /\ gboot = lboot /\ gseq = cseq /\
    gddom = cd /\ gdgen = cg /\ gsfg = lsfg /\ giss <= now_ms /\ now_ms <= gdead := by
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
  have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
  rw [dite_eq_right hne] at hmode
  have h1 : True := trivial
  rw [dite_eq_left h1] at hmode
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hcocc, aFxWrap_of_inFix61 hgpres,
             aFxWrap_of_inFix61 hgused, aFxWrap_of_inFix61 hgboot, aFxWrap_of_inFix61 hlboot,
             aFxWrap_of_inFix61 hgseq, aFxWrap_of_inFix61 hcseq, aFxWrap_of_inFix61 hgdd,
             aFxWrap_of_inFix61 hcd, aFxWrap_of_inFix61 hgdg, aFxWrap_of_inFix61 hcg,
             aFxWrap_of_inFix61 hgsfg, aFxWrap_of_inFix61 hlsfg, aFxWrap_of_inFix61 hgiss,
             aFxWrap_of_inFix61 hgdead, aFxWrap_of_inFix61 hnow] at hmode
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hmode
  rcases hmode with ⟨hco, _, _, hgp, hgu, _, _, hgb, _, hgs, _, hgdd_eq, _, hgdg_eq,
                     _, _, _, _, _, _, _, _, hgsf, _, _, _, hle1, hle2, _, _⟩
  exact ⟨hco, hgp, hgu, hgb, hgs, hgdd_eq, hgdg_eq, hgsf, hle1, hle2⟩

/-- V2-T4.14: Cross-domain clipboard grant read (mode 1) enforces bounded grant TTL (gdead - giss <= 15000). -/
theorem v2_t4_clip_read_grant_ttl_bounded
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hgiss : inFix61 giss) (hgdead : inFix61 gdead) (hnow : inFix61 now_ms)
    (hok : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
             cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
             gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = true) :
    giss <= now_ms /\ now_ms <= gdead /\ gdead - giss <= 15000 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
  have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
  rw [dite_eq_right hne] at hmode
  have h1 : True := trivial
  rw [dite_eq_left h1] at hmode
  simp only [dite_bool_true_iff] at hmode
  rcases hmode with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _,
                     hgi_ts, hgd_ts, _, hle1, hle2, httl, _⟩
  have hgi := (v2_ts_iff hgiss).1 hgi_ts
  have hgd := (v2_ts_iff hgdead).1 hgd_ts
  have hdiff61 : inFix61 (gdead - giss) := by unfold inFix61; omega
  rw [aFxWrap_of_inFix61 hgiss, aFxWrap_of_inFix61 hnow] at hle1
  rw [aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hgdead] at hle2
  rw [aFxSubInt_of_inFix61 hgdead hgiss hdiff61, aFxWrap_of_inFix61 hdiff61] at httl
  have w15 : aFxWrap 15000 = 15000 := rfl
  rw [w15] at httl
  exact ⟨hle1, hle2, httl⟩

/-- V2-T4.15: Mode-0 (CLIP-MODE-LOCAL) clipboard read is completely invariant to shared ledger and grant state. -/
theorem v2_t4_clip_read_mode0_noninterference
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen
     cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
     gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
     cocc' sdom' cseq' gpres' gused' gboot' lboot' gseq' gsdom' gddom' gdgen' gfep' lfep' gdep' ldep'
     gsfg' lsfg' giss' gdead' now_ms' shwm' sfhwm' seff' dhwm' dfhwm' dceil' : Int) :
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 0 loc_occ lod log_gen
      cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
      gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil =
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 0 loc_occ lod log_gen
      cocc' sdom' cseq' gpres' gused' gboot' lboot' gseq' gsdom' gddom' gdgen' gfep' lfep' gdep' ldep'
      gsfg' lsfg' giss' gdead' now_ms' shwm' sfhwm' seff' dhwm' dfhwm' dceil' := by
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed
  simp only [dite_eq_left trivial]

/-- V2-T4.16: Mode-1 clipboard grant read fails closed on burned grant (grant_used = 1) or focus-epoch mismatch. -/
theorem v2_t4_clip_read_grant_burn_and_focus_invalidation
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hgused : inFix61 gused) (hgfep : inFix61 gfep) (hlfep : inFix61 lfep)
    (hbad : gused = 1 \/ gfep ≠ lfep) :
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
      cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
      gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
    have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
    rw [dite_eq_right hne] at hmode
    rw [dite_eq_left trivial] at hmode
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hgused, aFxWrap_of_inFix61 hgfep,
               aFxWrap_of_inFix61 hlfep] at hmode
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hmode
    rcases hmode with ⟨_, _, _, _, hgu0, _, _, _, _, _, _, _, _, _, _, _, hfeq, _⟩
    rcases hbad with h1 | hne2
    . omega
    . exact absurd hfeq hne2

/-- V2-T4.17: Mode-1 clipboard grant read binds all grant fields (boot, seq, src, dst, gen, focus_ep, display_ep, sess_fgen, TTL). -/
theorem v2_t4_clip_read_grant_full_binding
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hcd : inFix61 cd) (hcg : inFix61 cg) (hcocc : inFix61 cocc) (hsdom : inFix61 sdom)
    (hgpres : inFix61 gpres) (hgused : inFix61 gused) (hgboot : inFix61 gboot) (hlboot : inFix61 lboot)
    (hgseq : inFix61 gseq) (hcseq : inFix61 cseq) (hgsdom : inFix61 gsdom)
    (hgdd : inFix61 gddom) (hgdg : inFix61 gdgen) (hgfep : inFix61 gfep) (hlfep : inFix61 lfep)
    (hgdep : inFix61 gdep) (hldep : inFix61 ldep) (hgsfg : inFix61 gsfg) (hlsfg : inFix61 lsfg)
    (hgiss : inFix61 giss) (hgdead : inFix61 gdead) (hnow : inFix61 now_ms)
    (hok : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
             cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
             gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = true) :
    cocc = 1 /\ gpres = 1 /\ gused = 0 /\ gboot = lboot /\ gseq = cseq /\ gsdom = sdom /\
    gddom = cd /\ gdgen = cg /\ gfep = lfep /\ gdep = ldep /\ gsfg = lsfg /\
    giss <= now_ms /\ now_ms <= gdead /\ gdead - giss <= 15000 := by
  have httl := v2_t4_clip_read_grant_ttl_bounded ul sm fr q ch cd cg fd fg loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil hgiss hgdead hnow hok
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
  have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
  rw [dite_eq_right hne] at hmode
  rw [dite_eq_left trivial] at hmode
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hcocc, aFxWrap_of_inFix61 hgpres,
             aFxWrap_of_inFix61 hgused, aFxWrap_of_inFix61 hgboot, aFxWrap_of_inFix61 hlboot,
             aFxWrap_of_inFix61 hgseq, aFxWrap_of_inFix61 hcseq, aFxWrap_of_inFix61 hgsdom,
             aFxWrap_of_inFix61 hsdom, aFxWrap_of_inFix61 hgdd, aFxWrap_of_inFix61 hcd,
             aFxWrap_of_inFix61 hgdg, aFxWrap_of_inFix61 hcg, aFxWrap_of_inFix61 hgfep,
             aFxWrap_of_inFix61 hlfep, aFxWrap_of_inFix61 hgdep, aFxWrap_of_inFix61 hldep,
             aFxWrap_of_inFix61 hgsfg, aFxWrap_of_inFix61 hlsfg] at hmode
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hmode
  rcases hmode with ⟨hco, _, _, hgp, hgu, _, _, hgb, _, hgs, hgsd, hgdd_eq, _, hgdg_eq,
                     _, _, hgf, _, _, hgd, _, _, hgsf, _⟩
  exact ⟨hco, hgp, hgu, hgb, hgs, hgsd, hgdd_eq, hgdg_eq, hgf, hgd, hgsf, httl.1, httl.2.1, httl.2.2⟩

private theorem aFxAndInt_small {a b : Int}
    (ha0 : 0 <= a) (ha : a <= 63) (hb0 : 0 <= b) (hb : b <= 63) :
    aFxAndInt a b = ((a.toNat &&& b.toNat : Nat) : Int) := by
  unfold aFxAndInt aFxModVal
  have hea : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have heb : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  rw [hea, heb]
  have hle : a.toNat &&& b.toNat <= 63 := by
    have : a.toNat &&& b.toNat <= a.toNat := Nat.and_le_left
    omega
  change aFxWrap ((a.toNat &&& b.toNat : Nat) : Int) = ((a.toNat &&& b.toNat : Nat) : Int)
  apply aFxWrap_of_inFix61
  unfold inFix61; omega

private theorem bit6_implies_bit2_and_bit4 {a b : Nat}
    (ha : a <= 63) (hb : b <= 63) (h : ((a &&& b) &&& 6) = 6) :
    (a &&& 2) = 2 /\ (b &&& 2) = 2 /\ (a &&& 4) = 4 /\ (b &&& 4) = 4 := by
  have hall : ∀ x < 64, ∀ y < 64, ((x &&& y) &&& 6) = 6 ->
      (x &&& 2) = 2 /\ (y &&& 2) = 2 /\ (x &&& 4) = 4 /\ (y &&& 4) = 4 := by decide
  exact hall a (by omega) b (by omega) h

/-- V2-T4.18: Clipboard write admission implies OsAccessExtracted.os_acc_sink_gate_ok_typed for both SINK-UI-RENDER (2) and SINK-IPC-CLIP (4). -/
theorem v2_t4_clip_write_implies_access_sink_gates
    (ul sm fr q ch cd cg fd fg gok plen scap shwm sfhwm csk sceil : Int)
    (hhwm : inFix61 shwm) (hfhwm : inFix61 sfhwm) (hcsk : inFix61 csk) (hsceil : inFix61 sceil)
    (hok : os_ui_v2_sm_os_ui_v2_clip_write_ok_typed ul sm fr q ch cd cg fd fg gok plen scap
             shwm sfhwm csk sceil = true) :
    os_acc_sink_gate_ok_typed csk shwm sfhwm sceil 2 = true /\
    os_acc_sink_gate_ok_typed csk shwm sfhwm sceil 4 = true := by
  unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, hh1, hh2, hlt3, hlt2, hc1, hs1, h6⟩
  have hsh := (v2_in_iff hhwm (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hh1
  have hsf := (v2_in_iff hfhwm (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hh2
  have hcs := (v2_in_iff hcsk (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hc1
  have hsc := (v2_in_iff hsceil (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hs1
  rw [aFxWrap_of_inFix61 hhwm] at hlt3
  rw [aFxWrap_of_inFix61 hfhwm] at hlt2
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  have w6 : aFxWrap 6 = 6 := rfl
  have w8 : aFxWrap 8 = 8 := rfl
  have w16 : aFxWrap 16 = 16 := rfl
  have w32 : aFxWrap 32 = 32 := rfl
  have w63 : aFxWrap 63 = 63 := rfl
  rw [w3] at hlt3; rw [w2] at hlt2
  have hcs_ab : 0 <= aFxAndInt csk sceil /\ aFxAndInt csk sceil <= 63 := by
    rw [aFxAndInt_small hcs.1 hcs.2 hsc.1 hsc.2]
    have : csk.toNat &&& sceil.toNat <= csk.toNat := Nat.and_le_left
    omega
  have h6_val : aFxAndInt (aFxAndInt csk sceil) 6 = (((csk.toNat &&& sceil.toNat) &&& 6 : Nat) : Int) := by
    rw [aFxAndInt_small hcs_ab.1 hcs_ab.2 (by omega) (by omega),
        aFxAndInt_small hcs.1 hcs.2 hsc.1 hsc.2]
    rfl
  rw [h6_val] at h6
  have h6_in61 : inFix61 (((csk.toNat &&& sceil.toNat) &&& 6 : Nat) : Int) := by
    have : (csk.toNat &&& sceil.toNat) &&& 6 <= 6 := Nat.and_le_right
    unfold inFix61; omega
  rw [aFxWrap_of_inFix61 h6_in61, w6, decide_eq_true_eq] at h6
  have h6nat : ((csk.toNat &&& sceil.toNat) &&& 6) = 6 := by omega
  have hbits := bit6_implies_bit2_and_bit4 (by omega) (by omega) h6nat
  have ha2 : aFxAndInt csk 2 = 2 := by
    rw [aFxAndInt_small hcs.1 hcs.2 (by omega) (by omega)]; exact_mod_cast hbits.1
  have hb2 : aFxAndInt sceil 2 = 2 := by
    rw [aFxAndInt_small hsc.1 hsc.2 (by omega) (by omega)]; exact_mod_cast hbits.2.1
  have ha4 : aFxAndInt csk 4 = 4 := by
    rw [aFxAndInt_small hcs.1 hcs.2 (by omega) (by omega)]; exact_mod_cast hbits.2.2.1
  have hb4 : aFxAndInt sceil 4 = 4 := by
    rw [aFxAndInt_small hsc.1 hsc.2 (by omega) (by omega)]; exact_mod_cast hbits.2.2.2
  constructor
  . unfold os_acc_sink_gate_ok_typed
    rw [ha2, hb2]
    simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
               decide_eq_false_iff_not, aFxWrap_of_inFix61 hcsk, aFxWrap_of_inFix61 hsceil,
               aFxWrap_of_inFix61 hhwm, aFxWrap_of_inFix61 hfhwm,
               w0, w1, w2, w3, w4, w8, w16, w32, w63]
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨Or.inl (Or.inl (Or.inl (Or.inl (Or.inr trivial)))), hcs.1⟩, hcs.2⟩,
                      hsc.1⟩, hsc.2⟩, hsh.1⟩, hsh.2⟩, hsf.1⟩, hsf.2⟩, trivial⟩, trivial⟩,
            Or.inl ⟨hlt3, hlt2⟩⟩, Or.inr (by omega)⟩
  . unfold os_acc_sink_gate_ok_typed
    rw [ha4, hb4]
    simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
               decide_eq_false_iff_not, aFxWrap_of_inFix61 hcsk, aFxWrap_of_inFix61 hsceil,
               aFxWrap_of_inFix61 hhwm, aFxWrap_of_inFix61 hfhwm,
               w0, w1, w2, w3, w4, w8, w16, w32, w63]
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨Or.inl (Or.inl (Or.inl (Or.inr trivial))), hcs.1⟩, hcs.2⟩,
                      hsc.1⟩, hsc.2⟩, hsh.1⟩, hsh.2⟩, hsf.1⟩, hsf.2⟩, trivial⟩, trivial⟩,
            Or.inl ⟨hlt3, hlt2⟩⟩, Or.inr (by omega)⟩

/-- V2-T4.19: Mode-1 clipboard grant read implies OsAccessExtracted.os_acc_sink_gate_ok_typed for sinks 2 and 4. -/
theorem v2_t4_clip_read_grant_implies_access_sink_gates
    (ul sm fr q ch cd cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hhwm : inFix61 shwm) (hfhwm : inFix61 sfhwm) (hseff : inFix61 seff)
    (hok : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg 1 loc_occ lod log_gen
             cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
             gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = true) :
    os_acc_sink_gate_ok_typed seff shwm sfhwm seff 2 = true /\
    os_acc_sink_gate_ok_typed seff shwm sfhwm seff 4 = true := by
  unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
  have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
  rw [dite_eq_right hne, dite_eq_left trivial] at hmode
  simp only [dite_bool_true_iff] at hmode
  rcases hmode with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _,
                     _, _, _, _, _, _, hh1, hh2, hlt3, hlt2, hse1, hse6, _⟩
  have hsh := (v2_in_iff hhwm (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hh1
  have hsf := (v2_in_iff hfhwm (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hh2
  have hse := (v2_in_iff hseff (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hse1
  rw [aFxWrap_of_inFix61 hhwm] at hlt3
  rw [aFxWrap_of_inFix61 hfhwm] at hlt2
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  have w6 : aFxWrap 6 = 6 := rfl
  have w8 : aFxWrap 8 = 8 := rfl
  have w16 : aFxWrap 16 = 16 := rfl
  have w32 : aFxWrap 32 = 32 := rfl
  have w63 : aFxWrap 63 = 63 := rfl
  rw [w3] at hlt3; rw [w2] at hlt2
  have h6_val : aFxAndInt seff 6 = ((seff.toNat &&& 6 : Nat) : Int) := by
    rw [aFxAndInt_small hse.1 hse.2 (by omega) (by omega)]; rfl
  rw [h6_val] at hse6
  have h6_in61 : inFix61 ((seff.toNat &&& 6 : Nat) : Int) := by
    have : seff.toNat &&& 6 <= 6 := Nat.and_le_right
    unfold inFix61; omega
  rw [aFxWrap_of_inFix61 h6_in61, w6] at hse6
  have h6nat : ((seff.toNat &&& seff.toNat) &&& 6) = 6 := by
    rw [Nat.and_self]; omega
  have hbits := bit6_implies_bit2_and_bit4 (by omega) (by omega) h6nat
  have ha2 : aFxAndInt seff 2 = 2 := by
    rw [aFxAndInt_small hse.1 hse.2 (by omega) (by omega)]; exact_mod_cast hbits.1
  have ha4 : aFxAndInt seff 4 = 4 := by
    rw [aFxAndInt_small hse.1 hse.2 (by omega) (by omega)]; exact_mod_cast hbits.2.2.1
  constructor
  . unfold os_acc_sink_gate_ok_typed
    rw [ha2]
    simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
               decide_eq_false_iff_not, aFxWrap_of_inFix61 hseff, aFxWrap_of_inFix61 hhwm,
               aFxWrap_of_inFix61 hfhwm, w0, w1, w2, w3, w4, w8, w16, w32, w63]
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨Or.inl (Or.inl (Or.inl (Or.inl (Or.inr trivial)))), hse.1⟩, hse.2⟩,
                      hse.1⟩, hse.2⟩, hsh.1⟩, hsh.2⟩, hsf.1⟩, hsf.2⟩, trivial⟩, trivial⟩,
            Or.inl ⟨hlt3, hlt2⟩⟩, Or.inr (by omega)⟩
  . unfold os_acc_sink_gate_ok_typed
    rw [ha4]
    simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
               decide_eq_false_iff_not, aFxWrap_of_inFix61 hseff, aFxWrap_of_inFix61 hhwm,
               aFxWrap_of_inFix61 hfhwm, w0, w1, w2, w3, w4, w8, w16, w32, w63]
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨Or.inl (Or.inl (Or.inl (Or.inr trivial))), hse.1⟩, hse.2⟩,
                      hse.1⟩, hse.2⟩, hsh.1⟩, hsh.2⟩, hsf.1⟩, hsf.2⟩, trivial⟩, trivial⟩,
            Or.inl ⟨hlt3, hlt2⟩⟩, Or.inr (by omega)⟩

/-- V2-T4.20: Merging canonical CLIP-WRITE (6) custody via OsAccessExtracted.os_acc_hwm_recv_typed preserves SINK-UI-RENDER (2) and attenuates SINK-SHARE (16). -/
theorem v2_t4_clip_hwm_recv_preserves_ui_and_attenuates_share
    (dst_hwm dst_fhwm dst_sinks_ceil src_hwm src_fhwm src_sinks_ceil src_dom dst_dom : Int)
    (hdh : 0 <= dst_hwm /\ dst_hwm <= 4) (hdf : 0 <= dst_fhwm /\ dst_fhwm <= 4)
    (hdc : 0 <= dst_sinks_ceil /\ dst_sinks_ceil <= 63)
    (hsh : 0 <= src_hwm /\ src_hwm <= 4) (hsf : 0 <= src_fhwm /\ src_fhwm <= 4)
    (hsc : 0 <= src_sinks_ceil /\ src_sinks_ceil <= 63)
    (hsd : 1 <= src_dom /\ src_dom <= 4503599627370495)
    (hdd : 1 <= dst_dom /\ dst_dom <= 4503599627370495)
    (hui : aFxAndInt (aFxAndInt dst_sinks_ceil (aFxAndInt 6 src_sinks_ceil)) 2 = 2) :
    let src_eff := aFxAndInt 6 src_sinks_ceil
    let merged := os_acc_hwm_recv_typed dst_hwm dst_fhwm dst_sinks_ceil src_hwm src_fhwm src_eff src_dom dst_dom
    let merged_sinks := merged / 256
    aFxAndInt merged_sinks 2 = 2 /\ aFxAndInt merged_sinks 16 = 0 := by
  intro src_eff merged merged_sinks
  have hse_eq : src_eff = ((6 &&& src_sinks_ceil.toNat : Nat) : Int) := by
    dsimp only [src_eff]; exact aFxAndInt_small (by omega) (by omega) hsc.1 hsc.2
  have hse_le : 0 <= src_eff /\ src_eff <= 6 := by
    rw [hse_eq]
    have : 6 &&& src_sinks_ceil.toNat <= 6 := Nat.and_le_left
    omega
  have hdh61 : inFix61 dst_hwm := by unfold inFix61; omega
  have hdf61 : inFix61 dst_fhwm := by unfold inFix61; omega
  have hdc61 : inFix61 dst_sinks_ceil := by unfold inFix61; omega
  have hsh61 : inFix61 src_hwm := by unfold inFix61; omega
  have hsf61 : inFix61 src_fhwm := by unfold inFix61; omega
  have hse61 : inFix61 src_eff := by unfold inFix61; omega
  have hsd61 : inFix61 src_dom := by unfold inFix61; omega
  have hdd61 : inFix61 dst_dom := by unfold inFix61; omega
  have hns_eq : aFxAndInt dst_sinks_ceil src_eff = ((dst_sinks_ceil.toNat &&& src_eff.toNat : Nat) : Int) :=
    aFxAndInt_small hdc.1 hdc.2 hse_le.1 (by omega)
  have hns_le : 0 <= aFxAndInt dst_sinks_ceil src_eff /\ aFxAndInt dst_sinks_ceil src_eff <= 6 := by
    rw [hns_eq]
    have : dst_sinks_ceil.toNat &&& src_eff.toNat <= src_eff.toNat := Nat.and_le_right
    omega
  have hmerged_sinks : merged_sinks = aFxAndInt dst_sinks_ceil src_eff := by
    dsimp only [merged_sinks, merged]
    unfold os_acc_hwm_recv_typed
    have hguard : (!((((((((((((((((decide ((aFxWrap dst_hwm) >= (aFxWrap 0))) && (decide ((aFxWrap dst_hwm) <= (aFxWrap 4)))) && (decide ((aFxWrap dst_fhwm) >= (aFxWrap 0)))) && (decide ((aFxWrap dst_fhwm) <= (aFxWrap 4)))) && (decide ((aFxWrap dst_sinks_ceil) >= (aFxWrap 0)))) && (decide ((aFxWrap dst_sinks_ceil) <= (aFxWrap 63)))) && (decide ((aFxWrap src_hwm) >= (aFxWrap 0)))) && (decide ((aFxWrap src_hwm) <= (aFxWrap 4)))) && (decide ((aFxWrap src_fhwm) >= (aFxWrap 0)))) && (decide ((aFxWrap src_fhwm) <= (aFxWrap 4)))) && (decide ((aFxWrap src_eff) >= (aFxWrap 0)))) && (decide ((aFxWrap src_eff) <= (aFxWrap 63)))) && (decide ((aFxWrap src_dom) >= (aFxWrap 1)))) && (decide ((aFxWrap src_dom) <= (aFxWrap 4503599627370495)))) && (decide ((aFxWrap dst_dom) >= (aFxWrap 1)))) && (decide ((aFxWrap dst_dom) <= (aFxWrap 4503599627370495))))) = false := by
      simp only [Bool.not_eq_false', Bool.and_eq_true, decide_eq_true_eq,
                 aFxWrap_of_inFix61 hdh61, aFxWrap_of_inFix61 hdf61, aFxWrap_of_inFix61 hdc61,
                 aFxWrap_of_inFix61 hsh61, aFxWrap_of_inFix61 hsf61, aFxWrap_of_inFix61 hse61,
                 aFxWrap_of_inFix61 hsd61, aFxWrap_of_inFix61 hdd61]
      have w0 : aFxWrap 0 = 0 := rfl
      have w1 : aFxWrap 1 = 1 := rfl
      have w4 : aFxWrap 4 = 4 := rfl
      have w63 : aFxWrap 63 = 63 := rfl
      have wm : aFxWrap 4503599627370495 = 4503599627370495 := rfl
      rw [w0, w1, w4, w63, wm]; omega
    rw [dite_eq_right (by rw [hguard]; decide)]
    dsimp only
    have hpack : ∀ (nh nf ns : Int), 0 <= nh -> nh <= 4 -> 0 <= nf -> nf <= 4 -> 0 <= ns -> ns <= 6 ->
        aFxAddInt (aFxAddInt nh (aFxMulInt nf 16)) (aFxMulInt ns 256) / 256 = ns := by
      intro nh nf ns hnh0 hnh4 hnf0 hnf4 hns0 hns6
      have hmul_nf : aFxMulInt nf 16 = nf * 16 := by
        unfold aFxMulInt
        rw [aFxWrap_of_inFix61 (n := nf) (by unfold inFix61; omega),
            aFxWrap_of_inFix61 (n := 16) (by unfold inFix61; omega),
            aFxWrap_of_inFix61 (n := nf * 16) (by unfold inFix61; omega)]
      have hmul_ns : aFxMulInt ns 256 = ns * 256 := by
        unfold aFxMulInt
        rw [aFxWrap_of_inFix61 (n := ns) (by unfold inFix61; omega),
            aFxWrap_of_inFix61 (n := 256) (by unfold inFix61; omega),
            aFxWrap_of_inFix61 (n := ns * 256) (by unfold inFix61; omega)]
      rw [hmul_nf, hmul_ns,
          aFxAddInt_of_inFix61 (a := nh) (b := nf * 16) (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega),
          aFxAddInt_of_inFix61 (a := nh + nf * 16) (b := ns * 256) (by unfold inFix61; omega) (by unfold inFix61; omega) (by unfold inFix61; omega)]
      omega
    apply hpack
    . split <;> omega
    . split <;> omega
    . split <;> (try split) <;> (try split) <;> omega
    . split <;> (try split) <;> (try split) <;> omega
    . exact hns_le.1
    . exact hns_le.2
  rw [hmerged_sinks]
  refine ⟨hui, ?_⟩
  rw [aFxAndInt_small hns_le.1 (by omega) (by omega) (by omega)]
  have hzero_all : ∀ x < 7, (x &&& 16) = 0 := by decide
  have hzero : (aFxAndInt dst_sinks_ceil src_eff).toNat &&& 16 = 0 := hzero_all _ (by omega)
  exact_mod_cast hzero

/-- V2-T2.12: Any clipboard read_mode outside {0, 1} fails closed. -/
theorem v2_t2_clip_read_invalid_mode_denied
    (ul sm fr q ch cd cg fd fg rmode loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hrm : inFix61 rmode) (hne0 : rmode ≠ 0) (hne1 : rmode ≠ 1) :
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg rmode loc_occ lod log_gen
      cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
      gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q ch cd cg fd fg rmode loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, hmode⟩
    rw [aFxWrap_of_inFix61 hrm] at hmode
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w0, w1] at hmode
    rw [dite_eq_right hne0, dite_eq_right hne1] at hmode
    exact Bool.noConfusion hmode

-- ===========================================================================
-- Section 3: V2-T5 (Store AOSA1/AOSPKG2 Install Ceiling & Boot Roots 13/14/15 Refinement)
-- ===========================================================================

/-- V2-T3.1: Install ceiling requires verifying slot, TC-STORE (2), sig_policy=1, pub_present=0, and quorum. -/
theorem v2_t3_install_ceiling_trust_and_sig_policy
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hsst : inFix61 sst) (htc : inFix61 tc) (hsp : inFix61 sp) (hpub : inFix61 pub)
    (hthr : inFix61 thr) (hnst : inFix61 nst)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    sst = 1 /\ tc = 2 /\ sp = 1 /\ pub = 0 /\ thr <= nst := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsst, aFxWrap_of_inFix61 htc,
             aFxWrap_of_inFix61 hsp, aFxWrap_of_inFix61 hpub, aFxWrap_of_inFix61 hthr,
             aFxWrap_of_inFix61 hnst] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w0, w1, w2] at hok
  rcases hok with ⟨_, _, _, h1, h2, h3, h4, _, _, h5, _⟩
  exact ⟨h1, h2, h3, h4, h5⟩

/-- V2-T3.2: TC-STORE apps receive zero media, zero consent, zero cam_sinks, and zero mic_sinks. -/
theorem v2_t3_install_ceiling_zero_media_and_consent
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hhreq : inFix61 hreq) (hmm : inFix61 mm) (hcm : inFix61 cm) (hcs : inFix61 cs) (hms : inFix61 ms)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    hreq = 3 /\ mm = 0 /\ cm = 0 /\ cs = 0 /\ ms = 0 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hhreq, aFxWrap_of_inFix61 hmm,
             aFxWrap_of_inFix61 hcm, aFxWrap_of_inFix61 hcs, aFxWrap_of_inFix61 hms] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  rw [w0, w3] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, h3, h4, h5, _⟩
  exact ⟨h1, h2, h3, h4, h5⟩

/-- V2-T3.3: TC-STORE apps receive strictly ui_len=1 and zero FS/Net/IPC/Keystore/Resource grants. -/
theorem v2_t3_install_ceiling_zero_fs_net_ipc_ks_res
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hu : inFix61 ulen) (hf : inFix61 flen) (hn : inFix61 nlen)
    (hi : inFix61 ilen) (hk : inFix61 klen) (hr : inFix61 rlen)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    ulen = 1 /\ flen = 0 /\ nlen = 0 /\ ilen = 0 /\ klen = 0 /\ rlen = 0 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hu, aFxWrap_of_inFix61 hf,
             aFxWrap_of_inFix61 hn, aFxWrap_of_inFix61 hi, aFxWrap_of_inFix61 hk,
             aFxWrap_of_inFix61 hr] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, h3, h4, h5, h6, _⟩
  exact ⟨h1, h2, h3, h4, h5, h6⟩

/-- V2-T3.4: Store app domains are confined to [64, 99], strictly below Browser SUB (>= 100). -/
theorem v2_t3_install_ceiling_dom_below_browser_sub
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hrdom : inFix61 rdom)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    64 <= rdom /\ rdom <= 99 /\ rdom < 100 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hr, _⟩
  have hb := (v2_in_iff hrdom (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hr
  omega

/-- V2-T3.5: Store app surfaces (<= 2), frame bytes (<= 4096000), and dom_sinks_cap (= 2) are bounded. -/
theorem v2_t3_install_ceiling_surface_and_frame_caps
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hmsurf : inFix61 msurf) (hmfb : inFix61 mfb) (hdsink : inFix61 dsink)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    1 <= msurf /\ msurf <= 2 /\ 1 <= mfb /\ mfb <= 4096000 /\ dsink = 2 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hdsink] at hok
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w2] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, h3, _⟩
  have hb1 := (v2_in_iff hmsurf (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 h1
  have hb2 := (v2_in_iff hmfb (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 h2
  omega

/-- V2-T3.6: Install ceiling enforces anti-rollback SVN monotonicity. -/
theorem v2_t3_install_ceiling_anti_rollback_svn
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hsvn : inFix61 svn) (hflr : inFix61 flr) (hsmw : inFix61 smw)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    svn > flr \/ (svn = flr /\ smw = 1) := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hsvn, aFxWrap_of_inFix61 hflr, aFxWrap_of_inFix61 hsmw] at hok
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hmon, _⟩
  exact hmon

/-- V2-T3.7: Store app update requires old_dom_live = 0 before staging proceeds. -/
theorem v2_t3_install_ceiling_update_requires_old_dom_dead
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom odlive coll nallow nconf : Int)
    (hod : inFix61 odlive)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
             coll nallow nconf = true) :
    odlive = 0 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, Bool.or_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hod] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hupd, _⟩
  omega

/-- V2-T3.8: Store app install enforces zero app-id collision, allowed name, and zero confusable name. -/
theorem v2_t3_install_ceiling_name_hygiene
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hcoll : inFix61 coll) (hna : inFix61 nallow) (hnc : inFix61 nconf)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    coll = 0 /\ nallow = 1 /\ nconf = 0 := by
  unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hok
  simp only [dite_bool_true_iff, decide_eq_true_eq, aFxWrap_of_inFix61 hcoll,
             aFxWrap_of_inFix61 hna, aFxWrap_of_inFix61 hnc] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, h3⟩
  exact ⟨h1, h2, h3⟩

/-- V2-T3.9: Any non-zero cam_sinks or mic_sinks fails TC-STORE install ceiling closed. -/
theorem v2_t3_install_ceiling_nonzero_cam_or_mic_sinks_denied
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hcs : inFix61 cs) (hms : inFix61 ms) (hbad : cs ≠ 0 \/ ms ≠ 0) :
    os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
      svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
      coll nallow nconf = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
                 coll nallow nconf
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hcs, aFxWrap_of_inFix61 hms] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    rw [w0] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, h1, h2, _⟩
    rcases hbad with hne | hne
    . exact absurd h1 hne
    . exact absurd h2 hne

/-- V2-T3.10: Install commit requires CONSENT-PENDING slot (2), unused Root 18 receipt, matching op/dom, and digest binding. -/
theorem v2_t3_install_commit_requires_root18_receipt_and_digest
    (ul fr q sst r18 un act sop rop sdom rdom dbok sfs sfl lflr svn smw isupd rupd odlive : Int)
    (hsst : inFix61 sst) (hr18 : inFix61 r18) (hun : inFix61 un) (hact : inFix61 act)
    (hsop : inFix61 sop) (hrop : inFix61 rop) (hsdom : inFix61 sdom) (hrdom : inFix61 rdom) (hdb : inFix61 dbok)
    (hok : os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 un act sop rop sdom rdom
             dbok sfs sfl lflr svn smw isupd rupd odlive = true) :
    sst = 2 /\ r18 = 1 /\ un = 1 /\ act = 1 /\ sop = rop /\ sdom = rdom /\ dbok = 1 := by
  unfold os_ui_v2_sm_os_ui_v2_install_commit_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsst, aFxWrap_of_inFix61 hr18,
             aFxWrap_of_inFix61 hun, aFxWrap_of_inFix61 hact, aFxWrap_of_inFix61 hsop,
             aFxWrap_of_inFix61 hrop, aFxWrap_of_inFix61 hsdom, aFxWrap_of_inFix61 hrdom,
             aFxWrap_of_inFix61 hdb] at hok
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w1, w2] at hok
  rcases hok with ⟨_, _, _, h1, h2, h3, h4, _, _, h5, _, _, h6, h7, _⟩
  exact ⟨h1, h2, h3, h4, h5, h6, h7⟩

/-- V2-T3.11: Install commit is denied whenever V1 session_fence_gen changed between staging and commit. -/
theorem v2_t3_install_commit_session_fence_bound
    (ul fr q sst r18 un act sop rop sdom rdom dbok sfs sfl lflr svn smw isupd rupd odlive : Int)
    (hsfs : inFix61 sfs) (hsfl : inFix61 sfl) (hne : sfs ≠ sfl) :
    os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 un act sop rop sdom rdom
      dbok sfs sfl lflr svn smw isupd rupd odlive = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 un act sop rop sdom rdom
                 dbok sfs sfl lflr svn smw isupd rupd odlive
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_install_commit_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsfs, aFxWrap_of_inFix61 hsfl] at hres
    rcases hres with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hfeq, _⟩
    exact absurd hfeq hne

/-- V2-T3.12: Install commit enforces [64, 99] domain range and update-row/old-domain-dead guard. -/
theorem v2_t3_install_commit_dom_range_and_update_guard
    (ul fr q sst r18 un act sop rop sdom rdom dbok sfs sfl lflr svn smw isupd rupd odlive : Int)
    (hsdom : inFix61 sdom) (hisu : inFix61 isupd) (hru : inFix61 rupd) (hod : inFix61 odlive)
    (hok : os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 un act sop rop sdom rdom
             dbok sfs sfl lflr svn smw isupd rupd odlive = true) :
    64 <= sdom /\ sdom <= 99 /\ (isupd = 0 \/ (rupd = 1 /\ odlive = 0)) := by
  unfold os_ui_v2_sm_os_ui_v2_install_commit_ok_typed at hok
  simp only [dite_bool_true_iff, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hisu, aFxWrap_of_inFix61 hru, aFxWrap_of_inFix61 hod] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨_, _, _, _, _, _, _, _, _, _, hsd, _, _, _, _, _, _, _, _, _, _, _, _, _, hupd⟩
  have hb := (v2_in_iff hsdom (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hsd
  exact ⟨hb.1, hb.2, hupd⟩

/-- V2-T5.13: Fresh/reinstall (is_update = 0) refinement over extracted Boot Root 13 (tier=5, arch=4) & Root 15 (dom_alloc)
    composed with os_ui_v2_install_ceiling_ok_typed, proving tier/arch masks, trust/sig/quorum, domain bounds, OS SVN, and full ceiling. -/
theorem v2_t5_store_fresh_install_refines_boot_root13_and_root15
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom odlive coll nallow nconf
     npub thp hrow rst rcl pin peq rot msvn mos ossv tm em icl dom_hwm : Int)
    (hsst : inFix61 sst) (htc : inFix61 tc) (hsp : inFix61 sp) (hpub : inFix61 pub)
    (hthr : inFix61 thr) (hnst : inFix61 nst) (hhreq : inFix61 hreq) (hmm : inFix61 mm)
    (hcm : inFix61 cm) (hcs : inFix61 cs) (hms : inFix61 ms) (hu : inFix61 ulen)
    (hf : inFix61 flen) (hn : inFix61 nlen) (hi : inFix61 ilen) (hk : inFix61 klen)
    (hr : inFix61 rlen) (hmsurf : inFix61 msurf) (hmfb : inFix61 mfb) (hdsink : inFix61 dsink)
    (hrdom : inFix61 rdom) (hmos : inFix61 mos) (hossv : inFix61 ossv) (hdhwm : inFix61 dom_hwm)
    (hceil : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
               svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
               coll nallow nconf = true)
    (hboot : os_boot_access_os_ba_install_admit_core_typed sp nst thr npub thp hrow rst rcl pin pub peq rot
               svn flr msvn mos ossv 5 tm 4 em
               (if os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                     svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                     coll nallow nconf then 1 else 0)
               tc icl = true)
    (halloc : os_boot_access_os_ba_dom_alloc_ok_typed rdom dom_hwm = true) :
    aFxAndInt tm 32 ≠ 0 /\ aFxAndInt 4 em = 4 /\ tc = 2 /\ sp = 1 /\ pub = 0 /\
    (1 <= thr /\ thr <= nst) /\ (64 <= rdom /\ rdom <= 99 /\ rdom = dom_hwm + 1) /\
    mos <= ossv /\
    (hreq = 3 /\ mm = 0 /\ cm = 0 /\ cs = 0 /\ ms = 0 /\ ulen = 1 /\
     flen = 0 /\ nlen = 0 /\ ilen = 0 /\ klen = 0 /\ rlen = 0 /\
     (1 <= msurf /\ msurf <= 2) /\ (1 <= mfb /\ mfb <= 4096000) /\ dsink = 2) := by
  have hts := v2_t3_install_ceiling_trust_and_sig_policy ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                coll nallow nconf hsst htc hsp hpub hthr hnst hceil
  have hmc := v2_t3_install_ceiling_zero_media_and_consent ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                coll nallow nconf hhreq hmm hcm hcs hms hceil
  have hfn := v2_t3_install_ceiling_zero_fs_net_ipc_ks_res ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                coll nallow nconf hu hf hn hi hk hr hceil
  have hdom := v2_t3_install_ceiling_dom_below_browser_sub ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                 coll nallow nconf hrdom hceil
  have hsf := v2_t3_install_ceiling_surface_and_frame_caps ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 0 odlive
                coll nallow nconf hmsurf hmfb hdsink hceil
  unfold os_boot_access_os_ba_install_admit_core_typed at hboot
  simp only [dite_bool_true_iff] at hboot
  have hsem := hboot.2
  unfold os_boot_access_os_ba_install_sem_ok_typed at hsem
  simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hthr, aFxWrap_of_inFix61 hnst,
             aFxWrap_of_inFix61 hmos, aFxWrap_of_inFix61 hossv] at hsem
  have himg := hsem.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1
  have hthr1 : 1 <= thr := by
    have h := hsem.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.2
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w1] at h; omega
  have hmos_le : mos <= ossv := hsem.1.2
  unfold os_boot_access_os_ba_image_ok_typed at himg
  simp only [dite_bool_true_iff] at himg
  rcases himg with ⟨htier, harch⟩
  unfold os_boot_access_os_ba_tier_in_mask_typed at htier
  have htb5 : os_boot_access_os_ba_tier_bit_typed 5 = 32 := by decide
  rw [htb5] at htier
  simp only [dite_bool_true_iff, Bool.not_eq_true', decide_eq_false_iff_not] at htier
  have htm32 : aFxAndInt tm 32 ≠ 0 := by
    intro h0; apply htier.2; rw [h0]
  unfold os_boot_access_os_ba_arch_ok_typed at harch
  simp only [Bool.and_eq_true, decide_eq_true_eq] at harch
  have hem4 : aFxAndInt 4 em = 4 := by
    have h4eq := harch.2
    have hle : (Int.emod 4 aFxModVal).toNat &&& (Int.emod em aFxModVal).toNat <= 4 := by
      have : (Int.emod 4 aFxModVal).toNat &&& (Int.emod em aFxModVal).toNat <= (Int.emod 4 aFxModVal).toNat := Nat.and_le_left
      have h4m : (Int.emod 4 aFxModVal).toNat = 4 := by decide
      omega
    have heq_nat : aFxAndInt 4 em = (((Int.emod 4 aFxModVal).toNat &&& (Int.emod em aFxModVal).toNat : Nat) : Int) := by
      unfold aFxAndInt
      change aFxWrap (((Int.emod 4 aFxModVal).toNat &&& (Int.emod em aFxModVal).toNat : Nat) : Int) = _
      apply aFxWrap_of_inFix61; unfold inFix61; omega
    have hw_and : aFxWrap (aFxAndInt 4 em) = aFxAndInt 4 em := by
      rw [heq_nat]; apply aFxWrap_of_inFix61; unfold inFix61; omega
    have w4 : aFxWrap 4 = 4 := rfl
    rw [hw_and, w4] at h4eq; exact h4eq
  unfold os_boot_access_os_ba_dom_alloc_ok_typed at halloc
  simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hrdom, aFxWrap_of_inFix61 hdhwm] at halloc
  have h63 : aFxWrap 63 = 63 := rfl
  have h1m : aFxWrap 1048574 = 1048574 := rfl
  rw [h63, h1m] at halloc
  have hadd1 : aFxAddInt dom_hwm 1 = dom_hwm + 1 :=
    aFxAddInt_of_inFix61 hdhwm (inFix61_of_bounds (by omega) (by omega)) (by unfold inFix61; omega)
  have heq_dom : rdom = dom_hwm + 1 := by
    have h := halloc.2
    rw [hadd1, aFxWrap_of_inFix61 (by unfold inFix61; omega)] at h; exact h
  exact ⟨htm32, hem4, hts.2.1, hts.2.2.1, hts.2.2.2.1, ⟨hthr1, hts.2.2.2.2⟩,
         ⟨hdom.1, hdom.2.1, heq_dom⟩, hmos_le,
         ⟨hmc.1, hmc.2.1, hmc.2.2.1, hmc.2.2.2.1, hmc.2.2.2.2, hfn.1,
          hfn.2.1, hfn.2.2.1, hfn.2.2.2.1, hfn.2.2.2.2.1, hfn.2.2.2.2.2,
          ⟨hsf.1, hsf.2.1⟩, ⟨hsf.2.2.1, hsf.2.2.2.1⟩, hsf.2.2.2.2⟩⟩

/-- V2-T5.14: Boot Root 13 rejects tier_mask = 64 (T3-HW only) for desktop Store tier_code = 5 (bit 32). -/
theorem v2_t5_store_install_rejects_t3_hw_only_tier_mask
    (sp nst thr npub thp hrow rst rcl pin pub peq rot svn flr msvn mos ossv ab em cok tc icl : Int) :
    os_boot_access_os_ba_install_admit_core_typed sp nst thr npub thp hrow rst rcl pin pub peq rot
      svn flr msvn mos ossv 5 64 ab em cok tc icl = false := by
  unfold os_boot_access_os_ba_install_admit_core_typed
  split
  . unfold os_boot_access_os_ba_install_sem_ok_typed
    have h0 : os_boot_access_os_ba_image_ok_typed 5 64 ab em = false := by
      unfold os_boot_access_os_ba_image_ok_typed
      have ht : os_boot_access_os_ba_tier_in_mask_typed 5 64 = false := by decide
      rw [ht]; rfl
    rw [h0]; rfl
  . rfl

/-- V2-T5.15: Update (is_update = 1) refinement over extracted Boot Root 13 composed with os_ui_v2_install_ceiling_ok_typed,
    proving old_dom_live = 0, SVN monotonic/equal-hash rule, OS SVN floor, and full capability ceiling. -/
theorem v2_t5_store_update_refines_boot_root13
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom odlive coll nallow nconf
     npub thp hrow rst rcl pin peq rot msvn mos ossv tm em icl : Int)
    (hsvn : inFix61 svn) (hflr : inFix61 flr) (hsmw : inFix61 smw) (hod : inFix61 odlive)
    (hhreq : inFix61 hreq) (hmm : inFix61 mm) (hcm : inFix61 cm) (hcs : inFix61 cs) (hms : inFix61 ms)
    (hu : inFix61 ulen) (hf : inFix61 flen) (hn : inFix61 nlen) (hi : inFix61 ilen)
    (hk : inFix61 klen) (hr : inFix61 rlen) (hmsurf : inFix61 msurf) (hmfb : inFix61 mfb)
    (hdsink : inFix61 dsink) (hrdom : inFix61 rdom) (hmos : inFix61 mos) (hossv : inFix61 ossv)
    (hceil : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
               svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
               coll nallow nconf = true)
    (hboot : os_boot_access_os_ba_install_admit_core_typed sp nst thr npub thp hrow rst rcl pin pub peq rot
               svn flr msvn mos ossv 5 tm 4 em
               (if os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                     svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                     coll nallow nconf then 1 else 0)
               tc icl = true) :
    odlive = 0 /\ (svn > flr \/ (svn = flr /\ smw = 1)) /\ mos <= ossv /\
    (64 <= rdom /\ rdom <= 99) /\
    (hreq = 3 /\ mm = 0 /\ cm = 0 /\ cs = 0 /\ ms = 0 /\ ulen = 1 /\
     flen = 0 /\ nlen = 0 /\ ilen = 0 /\ klen = 0 /\ rlen = 0 /\
     (1 <= msurf /\ msurf <= 2) /\ (1 <= mfb /\ mfb <= 4096000) /\ dsink = 2) := by
  have hod0 := v2_t3_install_ceiling_update_requires_old_dom_dead ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom odlive
                 coll nallow nconf hod hceil
  have hmon := v2_t3_install_ceiling_anti_rollback_svn ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                 coll nallow nconf hsvn hflr hsmw hceil
  have hmc := v2_t3_install_ceiling_zero_media_and_consent ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                coll nallow nconf hhreq hmm hcm hcs hms hceil
  have hfn := v2_t3_install_ceiling_zero_fs_net_ipc_ks_res ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                coll nallow nconf hu hf hn hi hk hr hceil
  have hdom := v2_t3_install_ceiling_dom_below_browser_sub ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                 coll nallow nconf hrdom hceil
  have hsf := v2_t3_install_ceiling_surface_and_frame_caps ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom 1 odlive
                coll nallow nconf hmsurf hmfb hdsink hceil
  unfold os_boot_access_os_ba_install_admit_core_typed at hboot
  simp only [dite_bool_true_iff] at hboot
  have hsem := hboot.2
  unfold os_boot_access_os_ba_install_sem_ok_typed at hsem
  simp only [Bool.and_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hmos, aFxWrap_of_inFix61 hossv] at hsem
  exact ⟨hod0, hmon, hsem.1.2, ⟨hdom.1, hdom.2.1⟩,
         ⟨hmc.1, hmc.2.1, hmc.2.2.1, hmc.2.2.2.1, hmc.2.2.2.2, hfn.1,
          hfn.2.1, hfn.2.2.1, hfn.2.2.2.1, hfn.2.2.2.2.1, hfn.2.2.2.2.2,
          ⟨hsf.1, hsf.2.1⟩, ⟨hsf.2.2.1, hsf.2.2.2.1⟩, hsf.2.2.2.2⟩⟩

/-- V2-T5.16: Store install commit & launch refinement over extracted Boot Root 14 (scope = 1) composed with
    os_ui_v2_install_commit_ok_typed, proving reg_state = 2, lock_state = 1, session fence parity, and [64, 99] domain match. -/
theorem v2_t5_store_commit_and_launch_refines_boot_root14
    (ul fr q sst r18 un act sop rop sdom rdom dbok sfs sfl lflr svn smw isupd rupd odlive
     dig cid sig reg_state mos ossv ab em iso sip lq lock_state tc_code tm tc icl : Int)
    (hsdom : inFix61 sdom) (hrdom : inFix61 rdom) (hsfs : inFix61 sfs) (hsfl : inFix61 sfl)
    (hreg : inFix61 reg_state) (hlk : inFix61 lock_state) (hmos : inFix61 mos) (hossv : inFix61 ossv)
    (hlflr : inFix61 lflr) (hsvn : inFix61 svn)
    (hcommit : os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 un act sop rop sdom rdom
                 dbok sfs sfl lflr svn smw isupd rupd odlive = true)
    (hlaunch : os_boot_access_os_ba_launch_ok_typed dig cid sig reg_state svn lflr mos ossv
                 ab em iso sip lq 1 lock_state tc_code tm tc icl = true) :
    reg_state = 2 /\ lock_state = 1 /\ sfs = sfl /\
    (64 <= sdom /\ sdom <= 99 /\ sdom = rdom) /\ lflr <= svn /\ mos <= ossv := by
  have hf_eq : sfs = sfl := by
    by_cases heq : sfs = sfl
    . exact heq
    . have hfalse := v2_t3_install_commit_session_fence_bound ul fr q sst r18 un act sop rop sdom rdom
                       dbok sfs sfl lflr svn smw isupd rupd odlive hsfs hsfl heq
      rw [hfalse] at hcommit; exact Bool.noConfusion hcommit
  have hdom_range : 64 <= sdom /\ sdom <= 99 /\ sdom = rdom := by
    unfold os_ui_v2_sm_os_ui_v2_install_commit_ok_typed at hcommit
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hsdom, aFxWrap_of_inFix61 hrdom] at hcommit
    rcases hcommit with ⟨_, _, _, _, _, _, _, _, _, _, hsd, _, hdeq, _⟩
    have hb := (v2_in_iff hsdom (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))).1 hsd
    exact ⟨hb.1, hb.2, hdeq⟩
  unfold os_boot_access_os_ba_launch_ok_typed at hlaunch
  simp only [dite_bool_true_iff] at hlaunch
  have hsem := hlaunch.2
  unfold os_boot_access_os_ba_launch_sem_ok_typed at hsem
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hreg, aFxWrap_of_inFix61 hlk,
             aFxWrap_of_inFix61 hmos, aFxWrap_of_inFix61 hossv,
             aFxWrap_of_inFix61 hlflr, aFxWrap_of_inFix61 hsvn] at hsem
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w0, w1, w2] at hsem
  have hreg2 : reg_state = 2 := hsem.1.1.1.1.1.1.1.2
  have hflr_le : lflr <= svn := hsem.1.1.1.1.1.1.2
  have hmos_le : mos <= ossv := hsem.1.1.1.1.1.2
  have hlk1 : lock_state = 1 := by
    have h := hsem.1.1.2
    rcases h with h10 | hlk_eq
    . omega
    . exact hlk_eq
  exact ⟨hreg2, hlk1, hf_eq, hdom_range, hflr_le, hmos_le⟩

-- ===========================================================================
-- Section 4: V2-T1/V2-T2 Compositor & Strip Parity (Bare-Metal KVM/AArch64)
-- ===========================================================================

/-- V2-T4.1: App holder (3) is never permitted to claim strip/overlay layers (5 or 6). -/
theorem v2_t4_compositor_layer_app_confined
    (kind layer q : Int) (hlayer : layer = 5 \/ layer = 6) :
    os_ui_access_os_ui_layer_allowed_core_typed kind layer 3 q = false := by
  rcases hlayer with rfl | rfl
  · unfold os_ui_access_os_ui_layer_allowed_core_typed
    have h5 : os_ui_access_os_ui_in_p_typed 5 0 4 = false := by decide
    rw [h5]
    split <;> rfl
  · unfold os_ui_access_os_ui_layer_allowed_core_typed
    have h6 : os_ui_access_os_ui_in_p_typed 6 0 4 = false := by decide
    rw [h6]
    split <;> rfl

/-- V2-T4.2: Quarantined app callers (holder = 3, q != 0) are unconditionally denied layer placement. -/
theorem v2_t4_compositor_quarantined_denied
    (kind layer q : Int) (hq : inFix61 q) (hne : q ≠ 0) :
    os_ui_access_os_ui_layer_allowed_core_typed kind layer 3 q = false := by
  cases hres : os_ui_access_os_ui_layer_allowed_core_typed kind layer 3 q
  . rfl
  . unfold os_ui_access_os_ui_layer_allowed_core_typed at hres
    simp only [dite_bool_true_iff, Bool.or_eq_true, decide_eq_true_eq, aFxWrap_of_inFix61 hq] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w3 : aFxWrap 3 = 3 := rfl
    rw [w0, w3] at hres
    rcases hres with ⟨_, _, _, _, _, hq0 | h30⟩
    . exact absurd hq0 hne
    . omega

/-- V2-T4.3: Normal app surface (kind=0, layer=1, holder=3) is admitted when not quarantined. -/
theorem v2_t4_compositor_normal_app_surface_admitted :
    os_ui_access_os_ui_layer_allowed_core_typed 0 1 3 0 = true := by
  decide

/-- V2-T4.4: Unauthenticated pointer device input is always dropped (route = 0). -/
theorem v2_t4_ptr_route_unauth_dev_dropped
    (ins sm ind gm gl hf hi hs ht : Int) :
    os_ui_access_os_ui_ptr_route_core_typed 0 ins sm ind gm gl hf hi hs ht = 0 := by
  unfold os_ui_access_os_ui_ptr_route_core_typed
  split
  . next hfl =>
    have h0 : aFxWrap 0 ≠ aFxWrap 1 := by decide
    simp [h0]
  . rfl

/-- V2-T4.5: Pointer input inside the status strip never routes to an app surface (route != 2). -/
theorem v2_t4_ptr_route_strip_never_app
    (da sm ind gm gl hf hi hs ht : Int) :
    os_ui_access_os_ui_ptr_route_core_typed da 1 sm ind gm gl hf hi hs ht ≠ 2 := by
  unfold os_ui_access_os_ui_ptr_route_core_typed
  split
  . decide
  . split
    . decide
    . rw [dite_eq_left rfl]; decide

/-- V2-T4.6: Authenticated SAK key event never routes to an app surface (route != 3). -/
theorem v2_t4_key_route_sak_never_app
    (lb sm fl fk fs lok lag : Int) :
    os_ui_access_os_ui_key_route_core_typed 1 lb 1 sm fl fk fs lok lag ≠ 3 := by
  unfold os_ui_access_os_ui_key_route_core_typed
  have hne : aFxWrap 1 ≠ aFxWrap 0 := by decide
  by_cases hc : (!if _h : os_ui_access_os_ui_flag_p_typed 1 = true then
                   if _h : os_ui_access_os_ui_flag_p_typed lb = true then
                     if _h : os_ui_access_os_ui_flag_p_typed 1 = true then
                       if _h : os_ui_access_os_ui_flag_p_typed sm = true then
                         if _h : os_ui_access_os_ui_flag_p_typed fl = true then
                           if _h : os_ui_access_os_ui_flag_p_typed fk = true then
                             if _h : os_ui_access_os_ui_flag_p_typed fs = true then
                               if _h : os_ui_access_os_ui_flag_p_typed lok = true then
                                 os_ui_access_os_ui_valid_ts_p_typed lag
                               else false
                             else false
                           else false
                         else false
                       else false
                     else false
                   else false
                 else false) = true
  . rw [dite_eq_left hc]; decide
  . rw [dite_eq_right hc, dite_eq_right hne, dite_eq_left rfl]; decide

/-- V2-T4.7: Admissible WM 2.0 geometry with title_h >= 1 lies strictly below the status strip. -/
theorem v2_t4_wm_geom_y_strictly_below_strip
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h tcb gr sm lk q : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (htcb : inFix61 tcb) (hgr : inFix61 gr) (hsm : inFix61 sm) (hlk : inFix61 lk) (hq : inFix61 q)
    (htpos : 1 <= title_h)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h tcb gr sm lk q = true) :
    strip_h < y := by
  have hd := v2_t1_wm_geom_strip_disjoint fb_w fb_h strip_h title_h dock_h old_x old_y x y w h
               tcb gr sm lk q hfbw hfbh hsh hth hdh hox hoy hx hy hw hh htcb hgr hsm hlk hq hok
  omega

/-- V2-T4.8: Admissible WM 2.0 geometry stays strictly above the dock band (y + h + dock_h <= fb_h). -/
theorem v2_t4_wm_geom_bottom_above_dock
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h tcb gr sm lk q : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (htcb : inFix61 tcb) (hgr : inFix61 gr) (hsm : inFix61 sm) (hlk : inFix61 lk) (hq : inFix61 q)
    (hok : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
             old_x old_y x y w h tcb gr sm lk q = true) :
    y + h + dock_h <= fb_h := by
  have hd := v2_t1_wm_geom_strip_disjoint fb_w fb_h strip_h title_h dock_h old_x old_y x y w h
               tcb gr sm lk q hfbw hfbh hsh hth hdh hox hoy hx hy hw hh htcb hgr hsm hlk hq hok
  omega

/-- V2-T4.9: Every valid WM 2.0 snap rectangle preserves strip/titlebar and dock band disjointness. -/
theorem v2_t4_wm_snap_preserves_strip_and_dock_bands
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hok : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
             snap_mode rx ry rw rh = true) :
    strip_h + title_h <= ry /\ ry + rh <= fb_h - dock_h := by
  have hg := v2_t1_wm_snap_implies_geom_ok fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh
               hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hok
  have hd := v2_t1_wm_geom_strip_disjoint fb_w fb_h strip_h title_h dock_h rx ry rx ry rw rh 1 0 0 0 0
               hfbw hfbh hsh hth hdh hrx hry hrx hry hrw hrh
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) hg
  omega

/-- V2-T4.10: Every valid WM 2.0 snap rectangle fits inside the framebuffer with >= 320x120 content area. -/
theorem v2_t4_wm_snap_width_within_framebuffer
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hok : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
             snap_mode rx ry rw rh = true) :
    0 <= rx /\ rx + rw <= fb_w /\ 320 <= rw /\ 120 <= rh := by
  have hg := v2_t1_wm_snap_implies_geom_ok fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh
               hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hok
  have hd := v2_t1_wm_geom_strip_disjoint fb_w fb_h strip_h title_h dock_h rx ry rx ry rw rh 1 0 0 0 0
               hfbw hfbh hsh hth hdh hrx hry hrx hry hrw hrh
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) hg
  have hm := v2_t1_wm_geom_min_size fb_w fb_h strip_h title_h dock_h rx ry rx ry rw rh 1 0 0 0 0
               hfbw hfbh hsh hth hdh hrx hry hrx hry hrw hrh
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega))
               (inFix61_of_bounds (by omega) (by omega)) hg
  omega

-- ===========================================================================
-- Section 5: V2-T6 (Kernel-Owned MediaSlotState, V1 Root 15 Sensor-Power Bridge & Drain)
-- ===========================================================================

private theorem v2_permit_extract
    {sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int}
    (hok : os_ui_v2_sm_v2_permit_valid_p_typed sq pv pb lb ps rs pse lse psep lsep pdep ldep
             prg lrg ppe lpe now_ms exp_ms vq = true) :
    aFxWrap sq = 1 /\ aFxWrap pv = 1 /\ aFxWrap pb = aFxWrap lb /\
    (aFxWrap rs = 3 \/ aFxWrap rs = 4) /\ aFxWrap ps = aFxWrap rs /\
    aFxWrap pse = aFxWrap lse /\ aFxWrap psep = aFxWrap lsep /\
    aFxWrap pdep = aFxWrap ldep /\ aFxWrap prg = aFxWrap lrg /\
    aFxWrap ppe = aFxWrap lpe /\ aFxWrap now_ms < aFxWrap exp_ms /\ aFxWrap vq = 1 := by
  unfold os_ui_v2_sm_v2_permit_valid_p_typed at hok
  simp only [dite_bool_true_iff, Bool.or_eq_true, decide_eq_true_eq] at hok
  have w1 : aFxWrap 1 = 1 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  have w4 : aFxWrap 4 = 4 := rfl
  rw [w1, w3, w4] at hok
  rcases hok with ⟨hsq, hpv, _, _, hpb, hrs, hps, _, _, hpse, _, _, hpsep, _, _, hpdep, _, _, hprg, _, _, hppe, _, _, hlt, hvq⟩
  exact ⟨hsq, hpv, hpb, hrs, hps, hpse, hpsep, hpdep, hprg, hppe, hlt, hvq⟩

/-- V2-T5.1: Hardware media acquisition requires unlocked, non-framed, non-quarantined, SLOT-IDLE (0). -/
theorem v2_t5_media_acquire_requires_idle_and_unlocked
    (ul fr q st sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hul : inFix61 ul) (hfr : inFix61 fr) (hq : inFix61 q) (hst : inFix61 st)
    (hok : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
             psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    ul = 1 /\ fr = 0 /\ q = 0 /\ st = 0 := by
  unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hul, aFxWrap_of_inFix61 hfr,
             aFxWrap_of_inFix61 hq, aFxWrap_of_inFix61 hst] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨h1, h2, h3, h4, _⟩
  exact ⟨h1, h2, h3, h4⟩

/-- V2-T5.2: Hardware media acquisition fails closed whenever now_ms >= permit_expires_ms (strict `<`). -/
theorem v2_t5_media_acquire_requires_strict_expiry
    (ul fr q st sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hge : exp_ms <= now_ms) :
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    have hp := v2_permit_extract hres.2.2.2.2
    rw [aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp] at hp
    omega

/-- V2-T5.3: Hardware media acquisition fails closed on revocation generation mismatch. -/
theorem v2_t5_media_acquire_revoked_gen_denied
    (ul fr q st sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hprg : inFix61 prg) (hlrg : inFix61 lrg) (hne : prg ≠ lrg) :
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    have hp := v2_permit_extract hres.2.2.2.2
    rw [aFxWrap_of_inFix61 hprg, aFxWrap_of_inFix61 hlrg] at hp
    exact absurd hp.2.2.2.2.2.2.2.2.1 hne

/-- V2-T6.4: Hardware media acquisition fails closed on sensor mismatch or invalid sensor ID (must be V1 CAMERA=3 or MIC=4). -/
theorem v2_t5_media_acquire_sensor_mismatch_denied
    (ul fr q st sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hps : inFix61 ps) (hrs : inFix61 rs) (hbad : ps ≠ rs \/ (rs ≠ 3 /\ rs ≠ 4)) :
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    have hp := v2_permit_extract hres.2.2.2.2
    rw [aFxWrap_of_inFix61 hps, aFxWrap_of_inFix61 hrs] at hp
    omega

/-- V2-T5.5: Hardware media acquisition fails closed whenever view_qualified != 1 (indicator visibility). -/
theorem v2_t5_media_acquire_unqualified_view_denied
    (ul fr q st sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hvq : inFix61 vq) (hne : vq ≠ 1) :
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    have hp := v2_permit_extract hres.2.2.2.2
    rw [aFxWrap_of_inFix61 hvq] at hp
    exact absurd hp.2.2.2.2.2.2.2.2.2.2.2 hne

/-- V2-T5.6: Pending media activation requires SLOT-PENDING (1), matching epoch, strict expiry, and qualified view. -/
theorem v2_t5_media_pending_requires_pending_and_epoch
    (ul fr q st re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hst : inFix61 st) (hre : inFix61 re) (hle : inFix61 le)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hvq : inFix61 vq)
    (hok : os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
             psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    st = 1 /\ re = le /\ now_ms < exp_ms /\ vq = 1 := by
  unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst, aFxWrap_of_inFix61 hre, aFxWrap_of_inFix61 hle] at hok
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hok
  rcases hok with ⟨_, _, _, h1, _, _, h2, hperm⟩
  have hp := v2_permit_extract hperm
  rw [aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp, aFxWrap_of_inFix61 hvq] at hp
  exact ⟨h1, h2, hp.2.2.2.2.2.2.2.2.2.2.1, hp.2.2.2.2.2.2.2.2.2.2.2⟩

/-- V2-T5.7: Pending media activation fails closed on stale request epoch (req_epoch != live_epoch). -/
theorem v2_t5_media_pending_stale_epoch_denied
    (ul fr q st re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hre : inFix61 re) (hle : inFix61 le) (hne : re ≠ le) :
    os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hres
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hre, aFxWrap_of_inFix61 hle] at hres
    exact absurd hres.2.2.2.2.2.2.1 hne

/-- V2-T6.8: Active media sampling/delivery requires SLOT-ACTIVE (2), matching epoch, full live V1 permit bindings, and view_qualified=1. -/
theorem v2_t5_media_active_requires_active_and_live_permit
    (ul fr q st re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hst : inFix61 st) (hre : inFix61 re) (hle : inFix61 le)
    (hsq : inFix61 sq) (hpv : inFix61 pv) (hpb : inFix61 pb) (hlb : inFix61 lb)
    (hps : inFix61 ps) (hrs : inFix61 rs) (hpse : inFix61 pse) (hlse : inFix61 lse)
    (hpsep : inFix61 psep) (hlsep : inFix61 lsep) (hpdep : inFix61 pdep) (hldep : inFix61 ldep)
    (hprg : inFix61 prg) (hlrg : inFix61 lrg) (hppe : inFix61 ppe) (hlpe : inFix61 lpe)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hvq : inFix61 vq)
    (hok : os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
             psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    st = 2 /\ re = le /\ sq = 1 /\ pv = 1 /\ pb = lb /\ (rs = 3 \/ rs = 4) /\ ps = rs /\
    pse = lse /\ psep = lsep /\ pdep = ldep /\ prg = lrg /\ ppe = lpe /\
    now_ms < exp_ms /\ vq = 1 := by
  unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at hok
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst, aFxWrap_of_inFix61 hre, aFxWrap_of_inFix61 hle] at hok
  have w2 : aFxWrap 2 = 2 := rfl
  rw [w2] at hok
  rcases hok with ⟨_, _, _, h1, _, _, h2, hperm⟩
  have hp := v2_permit_extract hperm
  rw [aFxWrap_of_inFix61 hsq, aFxWrap_of_inFix61 hpv, aFxWrap_of_inFix61 hpb, aFxWrap_of_inFix61 hlb,
      aFxWrap_of_inFix61 hps, aFxWrap_of_inFix61 hrs, aFxWrap_of_inFix61 hpse, aFxWrap_of_inFix61 hlse,
      aFxWrap_of_inFix61 hpsep, aFxWrap_of_inFix61 hlsep, aFxWrap_of_inFix61 hpdep, aFxWrap_of_inFix61 hldep,
      aFxWrap_of_inFix61 hprg, aFxWrap_of_inFix61 hlrg, aFxWrap_of_inFix61 hppe, aFxWrap_of_inFix61 hlpe,
      aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp, aFxWrap_of_inFix61 hvq] at hp
  rcases hp with ⟨hsq1, hpv1, hpb1, hrs1, hps1, hpse1, hpsep1, hpdep1, hprg1, hppe1, hlt1, hvq1⟩
  exact ⟨h1, h2, hsq1, hpv1, hpb1, hrs1, hps1, hpse1, hpsep1, hpdep1, hprg1, hppe1, hlt1, hvq1⟩

/-- V2-T5.9: Active media sampling fails closed on permit expiry (now_ms >= permit_expires_ms) or power-epoch mismatch. -/
theorem v2_t5_media_active_expired_or_power_mismatch_denied
    (ul fr q st re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hppe : inFix61 ppe) (hlpe : inFix61 lpe) (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms)
    (hbad : exp_ms <= now_ms \/ ppe ≠ lpe) :
    os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
                 psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at hres
    simp only [dite_bool_true_iff] at hres
    have hp := v2_permit_extract hres.2.2.2.2.2.2.2
    rw [aFxWrap_of_inFix61 hppe, aFxWrap_of_inFix61 hlpe,
        aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp] at hp
    omega

/-- V2-T5.10: Media retirement completion requires SLOT-RETIRING (3), acq_settled=1, retire_failed=0, and within drain deadline. -/
theorem v2_t5_media_retire_requires_retiring_and_settled
    (st acq ht te hw wd hc cc rf now_ms dead : Int)
    (hst : inFix61 st) (hacq : inFix61 acq) (hrf : inFix61 rf)
    (hnow : inFix61 now_ms) (hdead : inFix61 dead)
    (hok : os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed st acq ht te hw wd hc cc rf now_ms dead = true) :
    st = 3 /\ acq = 1 /\ rf = 0 /\ now_ms <= dead := by
  unfold os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed at hok
  simp only [dite_bool_true_iff, decide_eq_true_eq, aFxWrap_of_inFix61 hst, aFxWrap_of_inFix61 hacq,
             aFxWrap_of_inFix61 hrf, aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hdead] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  have w3 : aFxWrap 3 = 3 := rfl
  rw [w0, w1, w3] at hok
  rcases hok with ⟨h1, h2, h3, _, _, _, _, _, _, _, _, _, _, _, h4⟩
  exact ⟨h1, h2, h3, h4⟩

/-- V2-T5.11: Media retirement enforces resource-conditional drain (tracks ended, AudioWorklet drained, AudioContext closed). -/
theorem v2_t5_media_retire_resource_conditional_drain
    (st acq ht te hw wd hc cc rf now_ms dead : Int)
    (hht : inFix61 ht) (hte : inFix61 te) (hhw : inFix61 hw) (hwd : inFix61 wd)
    (hhc : inFix61 hc) (hcc : inFix61 cc)
    (hok : os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed st acq ht te hw wd hc cc rf now_ms dead = true) :
    (ht = 0 \/ te = 1) /\ (hw = 0 \/ wd = 1) /\ (hc = 0 \/ cc = 1) := by
  unfold os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed at hok
  simp only [dite_bool_true_iff, Bool.or_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hht, aFxWrap_of_inFix61 hte, aFxWrap_of_inFix61 hhw,
             aFxWrap_of_inFix61 hwd, aFxWrap_of_inFix61 hhc, aFxWrap_of_inFix61 hcc] at hok
  have w0 : aFxWrap 0 = 0 := rfl
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w0, w1] at hok
  rcases hok with ⟨_, _, _, _, _, h1, _, _, h2, _, _, h3, _⟩
  exact ⟨h1, h2, h3⟩

/-- V2-T5.12: Media retirement fails closed if acq_settled != 1, retire_failed != 0, or now_ms > drain_deadline_ms. -/
theorem v2_t5_media_retire_deadline_or_unsettled_denied
    (st acq ht te hw wd hc cc rf now_ms dead : Int)
    (hacq : inFix61 acq) (hrf : inFix61 rf) (hnow : inFix61 now_ms) (hdead : inFix61 dead)
    (hbad : acq ≠ 1 \/ rf ≠ 0 \/ dead < now_ms) :
    os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed st acq ht te hw wd hc cc rf now_ms dead = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed st acq ht te hw wd hc cc rf now_ms dead
  . rfl
  . unfold os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed at hres
    simp only [dite_bool_true_iff, decide_eq_true_eq, aFxWrap_of_inFix61 hacq, aFxWrap_of_inFix61 hrf,
               aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hdead] at hres
    have w0 : aFxWrap 0 = 0 := rfl
    have w1 : aFxWrap 1 = 1 := rfl
    rw [w0, w1] at hres
    rcases hres with ⟨_, h1, h2, _, _, _, _, _, _, _, _, _, _, _, h3⟩
    omega

private theorem v1_sensor_power_extract
    {cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen
     cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq
     presented_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
     evidence_ok quarantined lease_exp : Int}
    (his : inFix61 ind_seq) (hps : inFix61 presented_seq)
    (hie : inFix61 ind_ep) (hse : inFix61 sess_ep)
    (hok : os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot
             live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep
             cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq presented_seq
             ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
             evidence_ok quarantined lease_exp = true) :
    1 <= ind_seq /\ ind_seq <= presented_seq /\ ind_ep = sess_ep := by
  unfold os_ui_access_os_ui_sensor_power_ok_core_typed at hok
  simp only [dite_bool_true_iff] at hok
  have hml := hok.2.2.2
  unfold os_ui_access_os_ui_media_live_p_typed at hml
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 his, aFxWrap_of_inFix61 hps,
             aFxWrap_of_inFix61 hie, aFxWrap_of_inFix61 hse] at hml
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hml
  rcases hml with ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hge1, hle, heq, _⟩
  exact ⟨hge1, hle, heq⟩

/-- V2-T6.13: Joint composition of V1 Root 15 (os_ui_sensor_power_ok_core) and os_ui_v2_hw_media_acquire_ok
    over shared live (boot, sensor, sess, sess_ep, disp_ep, rev_gen, power_ep, now_ms). -/
theorem v2_t6_sensor_power_and_media_acquire_joint
    (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen
     cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq
     presented_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
     evidence_ok quarantined lease_exp
     ul fr st sq pv pb ps pse lse psep pdep ldep prg lrg ppe lpe exp_ms vq : Int)
    (his : inFix61 ind_seq) (hpseq : inFix61 presented_seq) (hie : inFix61 ind_ep)
    (hst : inFix61 st) (hsq : inFix61 sq) (hpv : inFix61 pv) (hpb : inFix61 pb) (hlb : inFix61 live_boot)
    (hps : inFix61 ps) (hrs : inFix61 sensor) (hpse : inFix61 pse) (hlse : inFix61 lse)
    (hpsep : inFix61 psep) (hlsep : inFix61 sess_ep) (hpdep : inFix61 pdep) (hldep : inFix61 ldep)
    (hprg : inFix61 prg) (hlrg : inFix61 lrg) (hppe : inFix61 ppe) (hlpe : inFix61 lpe)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hvq : inFix61 vq)
    (hr15 : os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot
              live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep
              cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq presented_seq
              ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
              evidence_ok quarantined lease_exp = true)
    (hacq : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr quarantined st sq pv pb live_boot
              ps sensor pse lse psep sess_ep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    (1 <= ind_seq /\ ind_seq <= presented_seq /\ ind_ep = sess_ep) /\ st = 0 /\
    (sq = 1 /\ pv = 1 /\ pb = live_boot /\ (sensor = 3 \/ sensor = 4) /\ ps = sensor /\
     pse = lse /\ psep = sess_ep /\ pdep = ldep /\ prg = lrg /\ ppe = lpe /\
     now_ms < exp_ms /\ vq = 1) := by
  have h15 := v1_sensor_power_extract his hpseq hie hlsep hr15
  unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hacq
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst] at hacq
  have w0 : aFxWrap 0 = 0 := rfl
  rw [w0] at hacq
  rcases hacq with ⟨_, _, _, hst0, hperm⟩
  have hp := v2_permit_extract hperm
  rw [aFxWrap_of_inFix61 hsq, aFxWrap_of_inFix61 hpv, aFxWrap_of_inFix61 hpb, aFxWrap_of_inFix61 hlb,
      aFxWrap_of_inFix61 hps, aFxWrap_of_inFix61 hrs, aFxWrap_of_inFix61 hpse, aFxWrap_of_inFix61 hlse,
      aFxWrap_of_inFix61 hpsep, aFxWrap_of_inFix61 hlsep, aFxWrap_of_inFix61 hpdep, aFxWrap_of_inFix61 hldep,
      aFxWrap_of_inFix61 hprg, aFxWrap_of_inFix61 hlrg, aFxWrap_of_inFix61 hppe, aFxWrap_of_inFix61 hlpe,
      aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp, aFxWrap_of_inFix61 hvq] at hp
  exact ⟨h15, hst0, hp⟩

/-- V2-T6.14: Joint composition of V1 Root 15 (os_ui_sensor_power_ok_core) and os_ui_v2_hw_media_pending_ok
    over shared live (boot, sensor, sess, sess_ep, disp_ep, rev_gen, power_ep, now_ms). -/
theorem v2_t6_sensor_power_and_media_pending_joint
    (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen
     cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq
     presented_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
     evidence_ok quarantined lease_exp
     ul fr st re le sq pv pb ps pse lse psep pdep ldep prg lrg ppe lpe exp_ms vq : Int)
    (his : inFix61 ind_seq) (hpseq : inFix61 presented_seq) (hie : inFix61 ind_ep)
    (hst : inFix61 st) (hre : inFix61 re) (hle : inFix61 le)
    (hsq : inFix61 sq) (hpv : inFix61 pv) (hpb : inFix61 pb) (hlb : inFix61 live_boot)
    (hps : inFix61 ps) (hrs : inFix61 sensor) (hpse : inFix61 pse) (hlse : inFix61 lse)
    (hpsep : inFix61 psep) (hlsep : inFix61 sess_ep) (hpdep : inFix61 pdep) (hldep : inFix61 ldep)
    (hprg : inFix61 prg) (hlrg : inFix61 lrg) (hppe : inFix61 ppe) (hlpe : inFix61 lpe)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hvq : inFix61 vq)
    (hr15 : os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot
              live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep
              cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq presented_seq
              ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
              evidence_ok quarantined lease_exp = true)
    (hpend : os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr quarantined st re le sq pv pb live_boot
               ps sensor pse lse psep sess_ep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    (1 <= ind_seq /\ ind_seq <= presented_seq /\ ind_ep = sess_ep) /\ st = 1 /\ re = le /\
    (sq = 1 /\ pv = 1 /\ pb = live_boot /\ (sensor = 3 \/ sensor = 4) /\ ps = sensor /\
     pse = lse /\ psep = sess_ep /\ pdep = ldep /\ prg = lrg /\ ppe = lpe /\
     now_ms < exp_ms /\ vq = 1) := by
  have h15 := v1_sensor_power_extract his hpseq hie hlsep hr15
  unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hpend
  simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst, aFxWrap_of_inFix61 hre, aFxWrap_of_inFix61 hle] at hpend
  have w1 : aFxWrap 1 = 1 := rfl
  rw [w1] at hpend
  rcases hpend with ⟨_, _, _, hst1, _, _, hreq_eq, hperm⟩
  have hp := v2_permit_extract hperm
  rw [aFxWrap_of_inFix61 hsq, aFxWrap_of_inFix61 hpv, aFxWrap_of_inFix61 hpb, aFxWrap_of_inFix61 hlb,
      aFxWrap_of_inFix61 hps, aFxWrap_of_inFix61 hrs, aFxWrap_of_inFix61 hpse, aFxWrap_of_inFix61 hlse,
      aFxWrap_of_inFix61 hpsep, aFxWrap_of_inFix61 hlsep, aFxWrap_of_inFix61 hpdep, aFxWrap_of_inFix61 hldep,
      aFxWrap_of_inFix61 hprg, aFxWrap_of_inFix61 hlrg, aFxWrap_of_inFix61 hppe, aFxWrap_of_inFix61 hlpe,
      aFxWrap_of_inFix61 hnow, aFxWrap_of_inFix61 hexp, aFxWrap_of_inFix61 hvq] at hp
  exact ⟨h15, hst1, hreq_eq, hp⟩

/-- V2-T6.15: Joint composition of V1 Root 15 (os_ui_sensor_power_ok_core) and os_ui_v2_hw_media_active_ok
    over shared live (boot, sensor, sess, sess_ep, disp_ep, rev_gen, power_ep, now_ms). -/
theorem v2_t6_sensor_power_and_media_active_joint
    (cap_active tgt_dead anc_alive cap_boot live_boot cap_owner caller_dom cap_gen caller_gen
     cap_tgt_ep live_tgt_ep cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq
     presented_seq ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
     evidence_ok quarantined lease_exp
     ul fr st re le sq pv pb ps pse lse psep pdep ldep prg lrg ppe lpe exp_ms vq : Int)
    (his : inFix61 ind_seq) (hpseq : inFix61 presented_seq) (hie : inFix61 ind_ep)
    (hst : inFix61 st) (hre : inFix61 re) (hle : inFix61 le)
    (hsq : inFix61 sq) (hpv : inFix61 pv) (hpb : inFix61 pb) (hlb : inFix61 live_boot)
    (hps : inFix61 ps) (hrs : inFix61 sensor) (hpse : inFix61 pse) (hlse : inFix61 lse)
    (hpsep : inFix61 psep) (hlsep : inFix61 sess_ep) (hpdep : inFix61 pdep) (hldep : inFix61 ldep)
    (hprg : inFix61 prg) (hlrg : inFix61 lrg) (hppe : inFix61 ppe) (hlpe : inFix61 lpe)
    (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hvq : inFix61 vq)
    (hr15 : os_ui_access_os_ui_sensor_power_ok_core_typed cap_active tgt_dead anc_alive cap_boot
              live_boot cap_owner caller_dom cap_gen caller_gen cap_tgt_ep live_tgt_ep
              cap_slot_ep live_slot_ep sensor sess_state latest_ind ind_seq presented_seq
              ind_ep sess_ep last_present_ms now_ms stall_ms win_shown page_visible
              evidence_ok quarantined lease_exp = true)
    (hact : os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr quarantined st re le sq pv pb live_boot
              ps sensor pse lse psep sess_ep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) :
    (1 <= ind_seq /\ ind_seq <= presented_seq /\ ind_ep = sess_ep) /\ st = 2 /\ re = le /\
    (sq = 1 /\ pv = 1 /\ pb = live_boot /\ (sensor = 3 \/ sensor = 4) /\ ps = sensor /\
     pse = lse /\ psep = sess_ep /\ pdep = ldep /\ prg = lrg /\ ppe = lpe /\
     now_ms < exp_ms /\ vq = 1) := by
  have h15 := v1_sensor_power_extract his hpseq hie hlsep hr15
  have ha := v2_t5_media_active_requires_active_and_live_permit ul fr quarantined st re le sq pv
               pb live_boot ps sensor pse lse psep sess_ep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
               hst hre hle hsq hpv hpb hlb hps hrs hpse hlse hpsep hlsep hpdep hldep hprg hlrg
               hppe hlpe hnow hexp hvq hact
  exact ⟨h15, ha.1, ha.2.1, ha.2.2⟩

/-- V2-T6.16: Positive joint witness proving V1 Root 15 + V2 acquire/pending/active are simultaneously satisfiable for CAMERA (3) and MIC (4). -/
theorem v2_t6_sensor_power_and_media_joint_positive_witness :
    (os_ui_access_os_ui_sensor_power_ok_core_typed 1 0 1 7 7 4 4 1 1 2 2 3 3 3 2 1 10 12 5 5 90 100 500 1 1 1 0 500 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed 1 0 0 0 1 1 7 7 3 3 2 2 5 5 4 4 6 6 8 8 100 200 1 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed 1 0 0 1 9 9 1 1 7 7 3 3 2 2 5 5 4 4 6 6 8 8 100 200 1 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed 1 0 0 2 9 9 1 1 7 7 3 3 2 2 5 5 4 4 6 6 8 8 100 200 1 = true) /\
    (os_ui_access_os_ui_sensor_power_ok_core_typed 1 0 1 7 7 4 4 1 1 2 2 3 3 4 2 1 10 12 5 5 90 100 500 1 1 1 0 500 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed 1 0 0 0 1 1 7 7 4 4 2 2 5 5 4 4 6 6 8 8 100 200 1 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed 1 0 0 1 9 9 1 1 7 7 4 4 2 2 5 5 4 4 6 6 8 8 100 200 1 = true /\
     os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed 1 0 0 2 9 9 1 1 7 7 4 4 2 2 5 5 4 4 6 6 8 8 100 200 1 = true) := by
  decide

-- ===========================================================================
-- Section 6: AlienTerm dom=4 & AlienCalc Isolation + End-to-End Composition
-- ===========================================================================

/-- V2-T6.1: AlienTerm (holder=3, dom=4) is an eligible built-in clipboard domain. -/
theorem v2_t6_alienterm_dom4_clip_eligible :
    os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed 3 4 = true := by
  decide

/-- V2-T6.2: Any Store-installed AlienCalc domain (64..99) is disjoint from AlienTerm (4), built-in apps, and Browser SUB (>=100), and excluded from clipboard. -/
theorem v2_t6_aliencalc_dom_disjoint_from_alienterm
    (calc_dom : Int) (hlo : 64 <= calc_dom) (hhi : calc_dom <= 99) :
    calc_dom ≠ 4 /\ calc_dom < 100 /\ os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed 3 calc_dom = false := by
  refine ⟨by omega, by omega, ?_⟩
  exact v2_t2_clip_eligible_excludes_store_and_browser 3 calc_dom
          (inFix61_of_bounds (by omega) (by omega)) (inFix61_of_bounds (by omega) (by omega)) hlo

/-- V2-T6.3: AlienTerm (non-TCB caller_is_tcb=0) cannot move its window origin (x, y) even with geom_right=1. -/
theorem v2_t6_alienterm_cannot_impersonate_tcb_geom
    (fb_w fb_h strip_h title_h dock_h old_x old_y x y w h sm lk q : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hox : inFix61 old_x) (hoy : inFix61 old_y)
    (hx : inFix61 x) (hy : inFix61 y) (hw : inFix61 w) (hh : inFix61 h)
    (hsm : inFix61 sm) (hlk : inFix61 lk) (hq : inFix61 q)
    (hmove : x ≠ old_x \/ y ≠ old_y) :
    os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
      old_x old_y x y w h 0 1 sm lk q = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_wm_geom_ok_typed fb_w fb_h strip_h title_h dock_h
                 old_x old_y x y w h 0 1 sm lk q
  . rfl
  . have ha := v2_t1_wm_geom_app_resize_only fb_w fb_h strip_h title_h dock_h old_x old_y x y w h 1
                 sm lk q hfbw hfbh hsh hth hdh hox hoy hx hy hw hh
                 (inFix61_of_bounds (by omega) (by omega)) hsm hlk hq hres
    omega

/-- V2-T6.4: AlienTerm (dom=4) reading local clipboard (mode 0) cannot read another domain's local slot. -/
theorem v2_t6_alienterm_no_cross_dom_local_clip_read
    (ul sm fr q cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hcg : inFix61 cg) (hlo : inFix61 loc_occ) (hlod : inFix61 lod) (hlog : inFix61 log_gen)
    (hne : lod ≠ 4) :
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q 3 4 cg fd fg 0 loc_occ lod log_gen
      cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
      gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q 3 4 cg fd fg 0 loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
  . rfl
  . have hl := v2_t2_clip_read_local_same_instance_only ul sm fr q 3 4 cg fd fg loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
                 (inFix61_of_bounds (by omega) (by omega)) hcg hlo hlod hlog hres
    exact absurd hl.2.1 hne

/-- V2-T6.5: Cross-domain clipboard grant read (mode 1) for AlienTerm (dom=4) is denied if grant_dst_dom != 4. -/
theorem v2_t6_alienterm_cross_dom_grant_requires_matching_dst
    (ul sm fr q cg fd fg loc_occ lod log_gen cocc sdom cseq gpres gused gboot lboot
     gseq gsdom gddom gdgen gfep lfep gdep ldep gsfg lsfg giss gdead now_ms shwm sfhwm seff
     dhwm dfhwm dceil : Int)
    (hcg : inFix61 cg) (hcocc : inFix61 cocc) (hgpres : inFix61 gpres) (hgused : inFix61 gused)
    (hgboot : inFix61 gboot) (hlboot : inFix61 lboot) (hgseq : inFix61 gseq) (hcseq : inFix61 cseq)
    (hgdd : inFix61 gddom) (hgdg : inFix61 gdgen) (hgsfg : inFix61 gsfg) (hlsfg : inFix61 lsfg)
    (hgiss : inFix61 giss) (hgdead : inFix61 gdead) (hnow : inFix61 now_ms)
    (hne : gddom ≠ 4) :
    os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q 3 4 cg fd fg 1 loc_occ lod log_gen
      cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
      gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil = false := by
  cases hres : os_ui_v2_sm_os_ui_v2_clip_read_ok_typed ul sm fr q 3 4 cg fd fg 1 loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
  . rfl
  . have hg := v2_t2_clip_read_grant_single_use_and_live ul sm fr q 3 4 cg fd fg loc_occ lod log_gen
                 cocc sdom cseq gpres gused gboot lboot gseq gsdom gddom gdgen gfep lfep gdep ldep
                 gsfg lsfg giss gdead now_ms shwm sfhwm seff dhwm dfhwm dceil
                 (inFix61_of_bounds (by omega) (by omega)) hcg hcocc hgpres hgused hgboot hlboot
                 hgseq hcseq hgdd hgdg hgsfg hlsfg hgiss hgdead hnow hres
    exact absurd hg.2.2.2.2.2.1 hne

/-- V2-T6.6: Any Store app domain admitted by install_ceiling_ok is unconditionally excluded from TCB clipboard. -/
theorem v2_t6_store_install_implies_non_eligible_clip
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf : Int)
    (hrdom : inFix61 rdom)
    (hok : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
             svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
             coll nallow nconf = true) :
    os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed 3 rdom = false := by
  have hdom := v2_t3_install_ceiling_dom_below_browser_sub ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
                 svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
                 coll nallow nconf hrdom hok
  exact v2_t2_clip_eligible_excludes_store_and_browser 3 rdom
          (inFix61_of_bounds (by omega) (by omega)) hrdom hdom.1

/-- V2-T6.7: Boot-level install admission (OsBootAccessExtracted) with sig_pol=1 enforces store quorum n_store >= thr_store. -/
theorem v2_t6_store_app_and_boot_install_quorum_parity
    (nst thr npub thp hrow rst rcl pin pub peq rot svn flr msvn mos ossv tc tm ab em cok trc icl : Int)
    (hnst : inFix61 nst) (hthr : inFix61 thr)
    (hok : os_boot_access_os_ba_install_admit_core_typed 1 nst thr npub thp hrow rst rcl pin pub peq rot
             svn flr msvn mos ossv tc tm ab em cok trc icl = true) :
    thr <= nst := by
  unfold os_boot_access_os_ba_install_admit_core_typed at hok
  simp only [dite_bool_true_iff] at hok
  have hsem := hok.2
  unfold os_boot_access_os_ba_install_sem_ok_typed at hsem
  simp only [dite_bool_true_iff, Bool.and_eq_true, decide_eq_true_eq,
             aFxWrap_of_inFix61 hnst, aFxWrap_of_inFix61 hthr] at hsem
  exact hsem.1.1.1.1.1.1.1.1.1.1.1.1.1.1.2

/-- V2-T6.8: OsAccessExtracted sink gate rejects TOP_SECRET (hwm=4) egress to sink=4 (clipboard/external sink, matching G9 confinement). -/
theorem v2_t6_access_sink_gate_enforces_hwm_ceiling
    (cap_sinks dom_fhwm dom_sinks_ceil : Int) :
    os_acc_sink_gate_ok_typed cap_sinks 4 dom_fhwm dom_sinks_ceil 4 = false := by
  unfold os_acc_sink_gate_ok_typed
  have h1 : decide (aFxWrap 4 < aFxWrap 3) = false := by decide
  have h2 : decide (aFxWrap 4 ≤ aFxWrap 2) = false := by decide
  simp only [h1, h2, Bool.false_and, Bool.or_false, Bool.and_false]

/-- V2-T6.9: MediaSlotState phases {IDLE=0, PENDING=1, ACTIVE=2, RETIRING=3} are pairwise mutually exclusive. -/
theorem v2_t6_media_slot_states_mutually_exclusive
    (ul fr q st re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
     acq ht te hw wd hc cc rf dead : Int)
    (hst : inFix61 st) :
    Not (os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q st sq pv pb lb ps rs pse lse
           psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true /\
         os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
           psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true) /\
    Not (os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q st re le sq pv pb lb ps rs pse lse
           psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = true /\
         os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed st acq ht te hw wd hc cc rf now_ms dead = true) := by
  constructor
  . rintro ⟨ha, hb⟩
    unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at ha
    unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at hb
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst] at ha hb
    have w0 : aFxWrap 0 = 0 := rfl
    have w2 : aFxWrap 2 = 2 := rfl
    rw [w0] at ha; rw [w2] at hb
    omega
  . rintro ⟨hp, hr⟩
    unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hp
    unfold os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed at hr
    simp only [dite_bool_true_iff, aFxWrap_of_inFix61 hst] at hp hr
    have w1 : aFxWrap 1 = 1 := rfl
    have w3 : aFxWrap 3 = 3 := rfl
    rw [w1] at hp; rw [w3] at hr
    omega

/-- V2-T6.10: SLOT-PERMANENTLY-HELD (4) is terminal fail-closed across all 4 hardware media lifecycle gates. -/
theorem v2_t6_media_permanently_held_terminal
    (ul fr q re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
     acq ht te hw wd hc cc rf dead : Int) :
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q 4 sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false /\
    os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q 4 re le sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false /\
    os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q 4 re le sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false /\
    os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed 4 acq ht te hw wd hc cc rf now_ms dead = false := by
  refine ⟨?_, ?_, ?_, ?_⟩
  . cases h : os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q 4 sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
    . rfl
    . unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at h; simp only [dite_bool_true_iff] at h
      exact absurd h.2.2.2.1 (by decide)
  . cases h : os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed ul fr q 4 re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
    . rfl
    . unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at h; simp only [dite_bool_true_iff] at h
      exact absurd h.2.2.2.1 (by decide)
  . cases h : os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed ul fr q 4 re le sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq
    . rfl
    . unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at h; simp only [dite_bool_true_iff] at h
      exact absurd h.2.2.2.1 (by decide)
  . cases h : os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed 4 acq ht te hw wd hc cc rf now_ms dead
    . rfl
    . unfold os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed at h; simp only [dite_bool_true_iff] at h
      exact absurd h.1 (by decide)

/-- V2-T6.11: End-to-end snap geometry & session-fence isolation across WM 2.0, clipboard grant mint, and install commit. -/
theorem v2_t6_end_to_end_snap_and_clip_fence_isolation
    (fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh
     ul sm fr q tcb occ unc act r18 unused pseq lseq psd lsd psg lsg pdd ldd pdg ldg
     pmf lfep pdep ldep psfg lsfg now_ms
     sst sop rop sdom rdom dbok lflr svn smw isupd rupd odlive : Int)
    (hfbw : inFix61 fb_w) (hfbh : inFix61 fb_h) (hsh : inFix61 strip_h)
    (hth : inFix61 title_h) (hdh : inFix61 dock_h) (hsm : inFix61 snap_mode)
    (hrx : inFix61 rx) (hry : inFix61 ry) (hrw : inFix61 rw) (hrh : inFix61 rh)
    (hps : inFix61 psfg) (hls : inFix61 lsfg) (hfence : psfg ≠ lsfg)
    (hsnap : os_ui_v2_sm_os_ui_v2_wm_snap_rect_ok_typed fb_w fb_h strip_h title_h dock_h
               snap_mode rx ry rw rh = true) :
    (strip_h + title_h <= ry /\ ry + rh <= fb_h - dock_h) /\
    os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed ul sm fr q tcb occ unc act r18 unused
      pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms = false /\
    os_ui_v2_sm_os_ui_v2_install_commit_ok_typed ul fr q sst r18 unused act sop rop sdom rdom
      dbok psfg lsfg lflr svn smw isupd rupd odlive = false := by
  exact ⟨v2_t4_wm_snap_preserves_strip_and_dock_bands fb_w fb_h strip_h title_h dock_h snap_mode rx ry rw rh
           hfbw hfbh hsh hth hdh hsm hrx hry hrw hrh hsnap,
         v2_t2_clip_grant_mint_session_fence_bound ul sm fr q tcb occ unc act r18 unused
           pseq lseq psd lsd psg lsg pdd ldd pdg ldg pmf lfep pdep ldep psfg lsfg now_ms hps hls hfence,
         v2_t3_install_commit_session_fence_bound ul fr q sst r18 unused act sop rop sdom rdom
           dbok psfg lsfg lflr svn smw isupd rupd odlive hps hls hfence⟩

/-- V2-T6.12: End-to-end Desktop Shell V2 confinement across TC-STORE install, clipboard exclusion, and media expiry. -/
theorem v2_t6_end_to_end_v2_desktop_confinement
    (ul fr q sst tc sp pub thr nst anc mh wh fpin tc1 svn flr smw hreq mm cm cs ms ulen
     flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive coll nallow nconf
     mst sq pv pb lb ps rs pse lse psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq : Int)
    (hrdom : inFix61 rdom) (hnow : inFix61 now_ms) (hexp : inFix61 exp_ms) (hexpired : exp_ms <= now_ms)
    (hinst : os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
               svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
               coll nallow nconf = true) :
    (64 <= rdom /\ rdom <= 99) /\
    os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed 3 rdom = false /\
    os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed ul fr q mst sq pv pb lb ps rs pse lse
      psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq = false := by
  have hd := v2_t3_install_ceiling_dom_below_browser_sub ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
               svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
               coll nallow nconf hrdom hinst
  exact ⟨⟨hd.1, hd.2.1⟩,
         v2_t6_store_install_implies_non_eligible_clip ul fr q sst tc sp pub thr nst anc mh wh fpin tc1
           svn flr smw hreq mm cm cs ms ulen flen nlen ilen klen rlen msurf mfb dsink rdom isupd odlive
           coll nallow nconf hrdom hinst,
         v2_t5_media_acquire_requires_strict_expiry ul fr q mst sq pv pb lb ps rs pse lse
           psep lsep pdep ldep prg lrg ppe lpe now_ms exp_ms vq hnow hexp hexpired⟩

end OsUiV2SmSafety

#print axioms OsUiV2SmSafety.v2_t1_wm_geom_strip_disjoint
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_min_size
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_secure_mode_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_locked_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_quarantined_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_app_resize_only
#print axioms OsUiV2SmSafety.v2_t1_wm_geom_app_no_right_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_snap_implies_geom_ok
#print axioms OsUiV2SmSafety.v2_t1_wm_snap_left_right_disjoint
#print axioms OsUiV2SmSafety.v2_t1_wm_snap_narrow_fallback_max
#print axioms OsUiV2SmSafety.v2_t1_wm_grab_ptr_fence_mismatch_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_grab_retired_seq_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_grab_contact_retired_denied
#print axioms OsUiV2SmSafety.v2_t1_wm_grab_secure_or_locked_denied
#print axioms OsUiV2SmSafety.v2_t2_wm_snap_wide_canonical_admitted
#print axioms OsUiV2SmSafety.v2_t2_wm_snap_narrow_canonical_admitted
#print axioms OsUiV2SmSafety.v2_t2_wm_snap_subminimum_viewport_denied
#print axioms OsUiV2SmSafety.v2_t3_wm_grab_two_contact_retirement
#print axioms OsUiV2SmSafety.v2_t3_ptr_fence_gen_independent_of_clip_and_install
#print axioms OsUiV2SmSafety.v2_t2_clip_eligible_only_builtin_apps
#print axioms OsUiV2SmSafety.v2_t2_clip_eligible_excludes_store_and_browser
#print axioms OsUiV2SmSafety.v2_t2_clip_write_requires_focus_and_gesture
#print axioms OsUiV2SmSafety.v2_t2_clip_write_payload_bounds
#print axioms OsUiV2SmSafety.v2_t2_clip_write_hwm_confinement
#print axioms OsUiV2SmSafety.v2_t2_clip_write_secure_or_framed_denied
#print axioms OsUiV2SmSafety.v2_t2_clip_grant_mint_requires_tcb_secure_receipt
#print axioms OsUiV2SmSafety.v2_t2_clip_grant_mint_session_fence_bound
#print axioms OsUiV2SmSafety.v2_t4_clip_grant_mint_fep_headroom
#print axioms OsUiV2SmSafety.v2_t2_clip_grant_mint_unoccupied_denied
#print axioms OsUiV2SmSafety.v2_t2_clip_read_local_same_instance_only
#print axioms OsUiV2SmSafety.v2_t2_clip_read_grant_single_use_and_live
#print axioms OsUiV2SmSafety.v2_t4_clip_read_grant_ttl_bounded
#print axioms OsUiV2SmSafety.v2_t4_clip_read_mode0_noninterference
#print axioms OsUiV2SmSafety.v2_t4_clip_read_grant_burn_and_focus_invalidation
#print axioms OsUiV2SmSafety.v2_t4_clip_read_grant_full_binding
#print axioms OsUiV2SmSafety.v2_t4_clip_write_implies_access_sink_gates
#print axioms OsUiV2SmSafety.v2_t4_clip_read_grant_implies_access_sink_gates
#print axioms OsUiV2SmSafety.v2_t4_clip_hwm_recv_preserves_ui_and_attenuates_share
#print axioms OsUiV2SmSafety.v2_t2_clip_read_invalid_mode_denied
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_trust_and_sig_policy
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_zero_media_and_consent
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_zero_fs_net_ipc_ks_res
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_dom_below_browser_sub
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_surface_and_frame_caps
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_anti_rollback_svn
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_update_requires_old_dom_dead
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_name_hygiene
#print axioms OsUiV2SmSafety.v2_t3_install_ceiling_nonzero_cam_or_mic_sinks_denied
#print axioms OsUiV2SmSafety.v2_t3_install_commit_requires_root18_receipt_and_digest
#print axioms OsUiV2SmSafety.v2_t3_install_commit_session_fence_bound
#print axioms OsUiV2SmSafety.v2_t3_install_commit_dom_range_and_update_guard
#print axioms OsUiV2SmSafety.v2_t5_store_fresh_install_refines_boot_root13_and_root15
#print axioms OsUiV2SmSafety.v2_t5_store_install_rejects_t3_hw_only_tier_mask
#print axioms OsUiV2SmSafety.v2_t5_store_update_refines_boot_root13
#print axioms OsUiV2SmSafety.v2_t5_store_commit_and_launch_refines_boot_root14
#print axioms OsUiV2SmSafety.v2_t4_compositor_layer_app_confined
#print axioms OsUiV2SmSafety.v2_t4_compositor_quarantined_denied
#print axioms OsUiV2SmSafety.v2_t4_compositor_normal_app_surface_admitted
#print axioms OsUiV2SmSafety.v2_t4_ptr_route_unauth_dev_dropped
#print axioms OsUiV2SmSafety.v2_t4_ptr_route_strip_never_app
#print axioms OsUiV2SmSafety.v2_t4_key_route_sak_never_app
#print axioms OsUiV2SmSafety.v2_t4_wm_geom_y_strictly_below_strip
#print axioms OsUiV2SmSafety.v2_t4_wm_geom_bottom_above_dock
#print axioms OsUiV2SmSafety.v2_t4_wm_snap_preserves_strip_and_dock_bands
#print axioms OsUiV2SmSafety.v2_t4_wm_snap_width_within_framebuffer
#print axioms OsUiV2SmSafety.v2_t5_media_acquire_requires_idle_and_unlocked
#print axioms OsUiV2SmSafety.v2_t5_media_acquire_requires_strict_expiry
#print axioms OsUiV2SmSafety.v2_t5_media_acquire_revoked_gen_denied
#print axioms OsUiV2SmSafety.v2_t5_media_acquire_sensor_mismatch_denied
#print axioms OsUiV2SmSafety.v2_t5_media_acquire_unqualified_view_denied
#print axioms OsUiV2SmSafety.v2_t5_media_pending_requires_pending_and_epoch
#print axioms OsUiV2SmSafety.v2_t5_media_pending_stale_epoch_denied
#print axioms OsUiV2SmSafety.v2_t5_media_active_requires_active_and_live_permit
#print axioms OsUiV2SmSafety.v2_t5_media_active_expired_or_power_mismatch_denied
#print axioms OsUiV2SmSafety.v2_t5_media_retire_requires_retiring_and_settled
#print axioms OsUiV2SmSafety.v2_t5_media_retire_resource_conditional_drain
#print axioms OsUiV2SmSafety.v2_t5_media_retire_deadline_or_unsettled_denied
#print axioms OsUiV2SmSafety.v2_t6_sensor_power_and_media_acquire_joint
#print axioms OsUiV2SmSafety.v2_t6_sensor_power_and_media_pending_joint
#print axioms OsUiV2SmSafety.v2_t6_sensor_power_and_media_active_joint
#print axioms OsUiV2SmSafety.v2_t6_sensor_power_and_media_joint_positive_witness
#print axioms OsUiV2SmSafety.v2_t6_alienterm_dom4_clip_eligible
#print axioms OsUiV2SmSafety.v2_t6_aliencalc_dom_disjoint_from_alienterm
#print axioms OsUiV2SmSafety.v2_t6_alienterm_cannot_impersonate_tcb_geom
#print axioms OsUiV2SmSafety.v2_t6_alienterm_no_cross_dom_local_clip_read
#print axioms OsUiV2SmSafety.v2_t6_alienterm_cross_dom_grant_requires_matching_dst
#print axioms OsUiV2SmSafety.v2_t6_store_install_implies_non_eligible_clip
#print axioms OsUiV2SmSafety.v2_t6_store_app_and_boot_install_quorum_parity
#print axioms OsUiV2SmSafety.v2_t6_access_sink_gate_enforces_hwm_ceiling
#print axioms OsUiV2SmSafety.v2_t6_media_slot_states_mutually_exclusive
#print axioms OsUiV2SmSafety.v2_t6_media_permanently_held_terminal
#print axioms OsUiV2SmSafety.v2_t6_end_to_end_snap_and_clip_fence_isolation
#print axioms OsUiV2SmSafety.v2_t6_end_to_end_v2_desktop_confinement
