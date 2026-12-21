-- @alien-proof: extracted
/-
  AlienOsDesktopEndToEnd: Composed End-to-End Desktop Security Theorem for the AlienOS Desktop
  Shell. Unifies all 6 mechanically extracted Desktop safety modules:
    1. OsUiAccessSafety      (18-root access, input routing, consent admission, media/indicator)
    2. OsUiHwSmSafety        (R1+R2 hardware/wrapper state machines & sub-surface derivation)
    3. OsUiProtoSmSafety     (Section 3.3/4.2/7.7 transfer, seqlock, single-use burn)
    4. OsUiMediaSmSafety     (Section 8 indicator-before-capture, revocation, shutter, fences)
    5. OsUiCompositorSafety  (Section 5 geometry, clipping & TCB strip non-interference)
    6. OsUiSessionSmSafety   (boot nonce, sticky framed_ro, monotonic clock, 2-step handoff, SAK)
  together with the mechanically emitted AOSD1 profile certificate AlienOsDesktopCert.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import AlienOsDesktopCert
import OsUiAccessExtracted
import OsUiAccessSafety
import OsUiHwSmExtracted
import OsUiHwSmSafety
import OsUiProtoSmExtracted
import OsUiProtoSmSafety
import OsUiMediaSmExtracted
import OsUiMediaSmSafety
import OsUiCompositorExtracted
import OsUiCompositorSafety
import OsUiSessionSmExtracted
import OsUiSessionSmSafety

open AlienPrelude

namespace AlienOsDesktopEndToEnd

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

-- Unified state of the AlienOS Desktop Shell across session, display, input, consent, and media.
structure DesktopWorld where
  sess : OsUiSessionSmSafety.SessionState
  sw : Int
  sh : Int
  sth : Int
  secureMode : Int
  focusedDom : Int
  media : OsUiMediaSmSafety.MediaState
  stripIndicatorLatched : Int
  armEpoch : Int
  presentedEpoch : Int
  consentGrantActive : Int

-- Global safety invariant unifying session fencing, screen geometry, focus isolation,
-- presentation epoch bounds, indicator-before-capture, and framed_ro confinement.
def desktop_world_safe (w : DesktopWorld) : Prop :=
  OsUiSessionSmSafety.inFix61 w.sess.nowMs /\
  OsUiCompositorSafety.validScreen w.sw w.sh w.sth /\
  (w.sess.framedRo = 0 \/ w.sess.framedRo = 1) /\
  (w.sess.quarantined = 0 \/ w.sess.quarantined = 1) /\
  (w.sess.lockState = 0 \/ w.sess.lockState = 1 \/ w.sess.lockState = 2 \/ w.sess.lockState = 3 \/ w.sess.lockState = 4) /\
  (w.secureMode = 0 \/ w.secureMode = 1) /\
  (0 <= w.presentedEpoch /\ w.presentedEpoch <= OsUiMediaSmSafety.MSM_MAX_ID) /\
  (OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed
      w.sess.framedRo w.sess.lockState w.sess.quarantined = 1 ->
    w.focusedDom = 0 /\ w.media.permitState = 0) /\
  (w.media.permitState = 1 ->
    w.sess.framedRo = 0 /\ w.sess.lockState = 1 /\ w.sess.quarantined = 0 /\
    w.stripIndicatorLatched = 1 /\ 1 <= w.armEpoch /\ w.armEpoch <= w.presentedEpoch /\
    w.presentedEpoch <= OsUiMediaSmSafety.MSM_MAX_ID)

-- Canonical cold-booted DesktopWorld (initial NEVER-UNLOCKED(0) state matching runtime cold boot).
def desktopWorldInit : DesktopWorld :=
  { sess := { bootId := 1, nowMs := 1000, framedRo := 0, lockState := 0,
              quarantined := 0, pendingHandoff := 1, camLatched := 0, micLatched := 0 },
    sw := 1280, sh := 800, sth := 40,
    secureMode := 1, focusedDom := 0,
    media := { sessState := 0, permitState := 0, previewScrubbed := 1,
               hSess := by unfold OsUiMediaSmSafety.inFix61; omega,
               hPerm := by unfold OsUiMediaSmSafety.inFix61; omega,
               hScrub := by unfold OsUiMediaSmSafety.inFix61; omega },
    stripIndicatorLatched := 0, armEpoch := 0, presentedEpoch := 0,
    consentGrantActive := 0 }

-- Unified Desktop transition events covering boot, clock, 2-step unlock, recompose lock handoff,
-- focus, strip indicator presentation, consent/media arming, framed_ro latch, watchdog fence,
-- quarantine, and SAK teardown.
inductive DesktopEvent where
  | reboot (newBid newNow reqFramed : Int)
      (hNow : OsUiSessionSmSafety.inFix61 newNow)
      (hRf : reqFramed = 0 \/ reqFramed = 1)
  | tick (tokOk reqNow : Int)
      (hTok : OsUiSessionSmSafety.inFix61 tokOk)
      (hNow : OsUiSessionSmSafety.inFix61 reqNow)
  | unlockBegin (liveReady : Int)
  | presentHandoff (ver sub hsub ag hag fcls : Int)
  | recomposeLockHandoff
  | focusApp (dom : Int)
  | presentStripWithIndicator
  | grantConsentAndArmMedia
  | framedLatch
  | watchdogFence
  | quarantine
  | sakTeardown

private def mediaRevoked (m : OsUiMediaSmSafety.MediaState) : OsUiMediaSmSafety.MediaState :=
  { sessState := 0, permitState := 0, previewScrubbed := 1,
    hSess := by unfold OsUiMediaSmSafety.inFix61; omega,
    hPerm := by unfold OsUiMediaSmSafety.inFix61; omega,
    hScrub := by unfold OsUiMediaSmSafety.inFix61; omega }

private def mediaArmed : OsUiMediaSmSafety.MediaState :=
  { sessState := 2, permitState := 1, previewScrubbed := 0,
    hSess := by unfold OsUiMediaSmSafety.inFix61; omega,
    hPerm := by unfold OsUiMediaSmSafety.inFix61; omega,
    hScrub := by unfold OsUiMediaSmSafety.inFix61; omega }

-- Step function for DesktopWorld delegating every policy decision to OsUiSessionSmExtracted.
def stepDesktopWorld (w : DesktopWorld) : DesktopEvent -> DesktopWorld
  | DesktopEvent.reboot newBid newNow reqFramed _ _ =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess (OsUiSessionSmSafety.SessionStep.reboot newBid newNow reqFramed)
      { w with sess := s1, secureMode := 1, focusedDom := 0, media := mediaRevoked w.media,
               consentGrantActive := 0 }
  | DesktopEvent.tick tokOk reqNow _ _ =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess (OsUiSessionSmSafety.SessionStep.tick tokOk reqNow)
      { w with sess := s1 }
  | DesktopEvent.unlockBegin liveReady =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess (OsUiSessionSmSafety.SessionStep.unlockBegin liveReady)
      { w with sess := s1, focusedDom := 0, media := mediaRevoked w.media }
  | DesktopEvent.presentHandoff ver sub hsub ag hag fcls =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess
                  (OsUiSessionSmSafety.SessionStep.presentHandoff ver sub hsub ag hag fcls)
      if OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed
           s1.framedRo s1.lockState s1.quarantined == 0 then
        { w with sess := s1, secureMode := 0 }
      else
        { w with sess := s1, secureMode := 1, focusedDom := 0, media := mediaRevoked w.media }
  | DesktopEvent.recomposeLockHandoff =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess OsUiSessionSmSafety.SessionStep.recomposeLockHandoff
      { w with sess := s1 }
  | DesktopEvent.focusApp dom =>
      if OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed
            w.sess.framedRo w.sess.lockState w.sess.quarantined w.sess.pendingHandoff == 1 &&
         w.secureMode == 0 then
        { w with focusedDom := dom }
      else
        w
  | DesktopEvent.presentStripWithIndicator =>
      if w.presentedEpoch < OsUiMediaSmSafety.MSM_MAX_ID then
        { w with presentedEpoch := w.presentedEpoch + 1, stripIndicatorLatched := 1 }
      else
        w
  | DesktopEvent.grantConsentAndArmMedia =>
      if OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed
            w.sess.framedRo w.sess.lockState w.sess.quarantined w.sess.pendingHandoff == 1 &&
         w.stripIndicatorLatched == 1 &&
         decide (1 <= w.presentedEpoch) then
        { w with
          sess := { w.sess with camLatched := 1 },
          media := mediaArmed,
          armEpoch := w.presentedEpoch,
          consentGrantActive := 1 }
      else
        w
  | DesktopEvent.framedLatch =>
      -- V1 G7: framed_ro latches sticky framedRo and revokes all capture permits (mediaRevoked),
      -- while preserving existing camera/mic indicator latches (camLatched, micLatched, stripIndicatorLatched).
      let nf := OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_next_framed_ro_typed 1 w.sess.framedRo 1
      { w with
        sess := { w.sess with framedRo := nf, pendingHandoff := 0 },
        secureMode := 1,
        focusedDom := 0,
        media := mediaRevoked w.media,
        consentGrantActive := 0 }
  | DesktopEvent.watchdogFence =>
      { w with
        sess := { w.sess with lockState := 3, pendingHandoff := 1, camLatched := 0, micLatched := 0 },
        secureMode := 1,
        focusedDom := 0,
        media := mediaRevoked w.media,
        stripIndicatorLatched := 0,
        consentGrantActive := 0 }
  | DesktopEvent.quarantine =>
      { w with
        sess := { w.sess with quarantined := 1, camLatched := 0, micLatched := 0 },
        secureMode := 1,
        focusedDom := 0,
        media := mediaRevoked w.media,
        stripIndicatorLatched := 0,
        consentGrantActive := 0 }
  | DesktopEvent.sakTeardown =>
      let s1 := OsUiSessionSmSafety.applySessionStep w.sess OsUiSessionSmSafety.SessionStep.sakTeardown
      { w with
        sess := s1,
        secureMode := 1,
        focusedDom := 0,
        media := mediaRevoked w.media,
        stripIndicatorLatched := 0,
        consentGrantActive := 0 }

-- Multi-step trace execution over DesktopWorld.
def runDesktopTrace (w : DesktopWorld) : List DesktopEvent -> DesktopWorld
  | [] => w
  | ev :: rest => runDesktopTrace (stepDesktopWorld w ev) rest

private theorem inFix61_of_01 {x : Int} (h : x = 0 \/ x = 1) : OsUiSessionSmSafety.inFix61 x := by
  unfold OsUiSessionSmSafety.inFix61; rcases h with rfl | rfl <;> omega

private theorem inFix61_of_lock {x : Int} (h : x = 0 \/ x = 1 \/ x = 2 \/ x = 3 \/ x = 4) :
    OsUiSessionSmSafety.inFix61 x := by
  unfold OsUiSessionSmSafety.inFix61; rcases h with rfl | rfl | rfl | rfl | rfl <;> omega

private theorem next_framed_01 (a b c : Int) :
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_next_framed_ro_typed a b c = 0 \/
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_next_framed_ro_typed a b c = 1 := by
  unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_next_framed_ro_typed
  split
  . right; rfl
  . left; rfl

private theorem handoff_next_lock_valid {lk kind : Int}
    (hlk : lk = 0 \/ lk = 1 \/ lk = 2 \/ lk = 3 \/ lk = 4) :
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed lk kind = 0 \/
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed lk kind = 1 \/
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed lk kind = 2 \/
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed lk kind = 3 \/
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed lk kind = 4 := by
  unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_next_lock_typed
  split
  . right; right; left; rfl
  . split
    . right; left; rfl
    . exact hlk

private theorem unlocked_live_implies_fenced_zero (f lk q p : Int) :
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed f lk q p = 1 ->
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed f lk q = 0 := by
  unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed
  intro h
  have hcond : (decide (aFxWrap (OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed f lk q) = aFxWrap 0) &&
                decide (aFxWrap p = aFxWrap 0)) = true := by
    split at h
    . assumption
    . exact absurd h (by omega)
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
  have hf01 : OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed f lk q = 0 \/
              OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed f lk q = 1 := by
    unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed
    split
    . left; rfl
    . right; rfl
  rcases hf01 with h0 | h1
  . exact h0
  . rw [h1] at hcond
    have hw1 : aFxWrap 1 = 1 := rfl
    have hw0 : aFxWrap 0 = 0 := rfl
    rw [hw1, hw0] at hcond
    omega

-- ===========================================================================
-- Section 1: DesktopWorld Invariant Initiation & Step/Trace Preservation (3)
-- ===========================================================================

theorem desktop_world_init_safe : desktop_world_safe desktopWorldInit := by
  unfold desktop_world_safe desktopWorldInit
  dsimp only
  refine ⟨by unfold OsUiSessionSmSafety.inFix61; omega,
          by unfold OsUiCompositorSafety.validScreen; omega,
          Or.inl rfl, Or.inl rfl, Or.inl rfl, Or.inr rfl,
          ⟨by omega, by unfold OsUiMediaSmSafety.MSM_MAX_ID; omega⟩,
          fun _ => ⟨rfl, rfl⟩,
          fun hp => absurd hp (by omega)⟩

theorem desktop_world_step_preserves_safe (w : DesktopWorld) (ev : DesktopEvent)
    (hsafe : desktop_world_safe w) :
    desktop_world_safe (stepDesktopWorld w ev) := by
  rcases hsafe with ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
  cases ev with
  | reboot nb nn rf hnn hrf =>
    dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, desktop_world_safe, mediaRevoked]
    refine ⟨?_, hvscr, next_framed_01 1 w.sess.framedRo rf, hq, Or.inr (Or.inr (Or.inl rfl)), Or.inr rfl,
            ⟨hp0, hpmax⟩, fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
    unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_clock_next_now_typed
    split
    . exact hnn
    . exact hnow
  | tick tk rn htk hrn =>
    dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, desktop_world_safe]
    refine ⟨?_, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
    unfold OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_clock_next_now_typed
    split
    . exact hrn
    . exact hnow
  | unlockBegin lr =>
    dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, desktop_world_safe, mediaRevoked]
    split
    . refine ⟨hnow, hvscr, hfr, hq, Or.inr (Or.inr (Or.inr (Or.inr rfl))), hsm, ⟨hp0, hpmax⟩,
              fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
    . refine ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
  | presentHandoff ver sub hsub ag hag fcls =>
    dsimp only [stepDesktopWorld]
    split
    . rename_i hunf
      simp only [beq_iff_eq] at hunf
      dsimp only [OsUiSessionSmSafety.applySessionStep] at hunf ⊢
      unfold desktop_world_safe
      dsimp only
      refine ⟨hnow, hvscr, hfr, hq, handoff_next_lock_valid hlk, Or.inl rfl, ⟨hp0, hpmax⟩, ?_, ?_⟩
      . intro hf1; rw [hunf] at hf1; exact absurd hf1 (by omega)
      . intro hp
        have hlk' := @handoff_next_lock_valid w.sess.lockState
          (OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_handoff_latch_kind_typed ver sub hsub ag hag fcls w.sess.pendingHandoff) hlk
        have h0 := (OsUiSessionSmSafety.fenced_p_iff w.sess.framedRo _ w.sess.quarantined
                      (inFix61_of_01 hfr) (inFix61_of_lock hlk') (inFix61_of_01 hq)).mp hunf
        have hprev := hmed hp
        exact ⟨h0.1, h0.2.1, h0.2.2, hprev.2.2.2.1, hprev.2.2.2.2.1, hprev.2.2.2.2.2.1, hprev.2.2.2.2.2.2⟩
    . dsimp only [OsUiSessionSmSafety.applySessionStep]
      unfold desktop_world_safe mediaRevoked
      dsimp only
      refine ⟨hnow, hvscr, hfr, hq, handoff_next_lock_valid hlk, Or.inr rfl, ⟨hp0, hpmax⟩,
              fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
  | recomposeLockHandoff =>
    dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, desktop_world_safe]
    split <;> exact ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
  | focusApp dom =>
    dsimp only [stepDesktopWorld]
    split
    . rename_i hcond
      simp only [Bool.and_eq_true, beq_iff_eq] at hcond
      unfold desktop_world_safe
      dsimp only
      have hf0 := unlocked_live_implies_fenced_zero _ _ _ _ hcond.1
      exact ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩,
             fun hf1 => by rw [hf0] at hf1; exact absurd hf1 (by omega),
             hmed⟩
    . exact ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
  | presentStripWithIndicator =>
    dsimp only [stepDesktopWorld]
    split
    . rename_i hlt
      unfold desktop_world_safe
      dsimp only
      refine ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨by omega, by omega⟩, hfenc, ?_⟩
      intro hp
      have hprev := hmed hp
      exact ⟨hprev.1, hprev.2.1, hprev.2.2.1, rfl, hprev.2.2.2.2.1, by omega, by omega⟩
    . exact ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
  | grantConsentAndArmMedia =>
    dsimp only [stepDesktopWorld]
    split
    . rename_i hcond
      simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hcond
      unfold desktop_world_safe mediaArmed
      dsimp only
      have hf0 := unlocked_live_implies_fenced_zero _ _ _ _ hcond.1.1
      have h0 := (OsUiSessionSmSafety.fenced_p_iff w.sess.framedRo w.sess.lockState w.sess.quarantined
                    (inFix61_of_01 hfr) (inFix61_of_lock hlk) (inFix61_of_01 hq)).mp hf0
      refine ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩,
              fun hf1 => by rw [hf0] at hf1; exact absurd hf1 (by omega),
              fun _ => ⟨h0.1, h0.2.1, h0.2.2, hcond.1.2, hcond.2, Int.le_refl w.presentedEpoch, hpmax⟩⟩
    . exact ⟨hnow, hvscr, hfr, hq, hlk, hsm, ⟨hp0, hpmax⟩, hfenc, hmed⟩
  | framedLatch =>
    dsimp only [stepDesktopWorld, desktop_world_safe, mediaRevoked]
    refine ⟨hnow, hvscr, next_framed_01 1 w.sess.framedRo 1, hq, hlk, Or.inr rfl, ⟨hp0, hpmax⟩,
            fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
  | watchdogFence =>
    dsimp only [stepDesktopWorld, desktop_world_safe, mediaRevoked]
    refine ⟨hnow, hvscr, hfr, hq, Or.inr (Or.inr (Or.inr (Or.inl rfl))), Or.inr rfl, ⟨hp0, hpmax⟩,
            fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
  | quarantine =>
    dsimp only [stepDesktopWorld, desktop_world_safe, mediaRevoked]
    refine ⟨hnow, hvscr, hfr, Or.inr rfl, hlk, Or.inr rfl, ⟨hp0, hpmax⟩,
            fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩
  | sakTeardown =>
    dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, desktop_world_safe, mediaRevoked]
    have hsak := (OsUiSessionSmSafety.sak_next_lock_always_fenced w.sess.lockState w.sess.framedRo w.sess.quarantined).1
    have hlk' : OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_sak_next_lock_typed w.sess.lockState w.sess.framedRo = 0 \/
                OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_sak_next_lock_typed w.sess.lockState w.sess.framedRo = 1 \/
                OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_sak_next_lock_typed w.sess.lockState w.sess.framedRo = 2 \/
                OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_sak_next_lock_typed w.sess.lockState w.sess.framedRo = 3 \/
                OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_sak_next_lock_typed w.sess.lockState w.sess.framedRo = 4 := by
      rcases hsak with h2 | h3
      . exact Or.inr (Or.inr (Or.inl h2))
      . exact Or.inr (Or.inr (Or.inr (Or.inl h3)))
    refine ⟨hnow, hvscr, hfr, hq, hlk', Or.inr rfl, ⟨hp0, hpmax⟩,
            fun _ => ⟨rfl, rfl⟩, fun hp => absurd hp (by omega)⟩

theorem desktop_world_trace_preserves_safe (w : DesktopWorld) (tr : List DesktopEvent)
    (hsafe : desktop_world_safe w) :
    desktop_world_safe (runDesktopTrace w tr) := by
  induction tr generalizing w with
  | nil => exact hsafe
  | cons ev rest ih =>
    exact ih (stepDesktopWorld w ev) (desktop_world_step_preserves_safe w ev hsafe)

-- ===========================================================================
-- Section 2: Composed Cross-Subsystem Security Properties (7)
-- ===========================================================================

-- 1. Compositor Strip Non-Interference: no untrusted app can ever paint into the TCB strip.
theorem desktop_world_strip_noninterference (w : DesktopWorld) (rx ry rw rh : Int)
    (hsafe : desktop_world_safe w)
    (h1 : OsUiCompositorSafety.inFix61 rx) (h2 : OsUiCompositorSafety.inFix61 ry)
    (h3 : OsUiCompositorSafety.inFix61 rw) (h4 : OsUiCompositorSafety.inFix61 rh)
    (hstrip : ry < w.sth) :
    OsUiCompositorExtracted.os_ui_comp_sm_os_ui_comp_surface_paint_allowed_p_typed
      0 rx ry rw rh w.sw w.sh w.sth = 0 := by
  have hv := hsafe.2.1
  unfold OsUiCompositorSafety.validScreen at hv
  exact OsUiCompositorSafety.untrusted_paint_never_enters_strip rx ry rw rh w.sw w.sh w.sth
    h1 h2 h3 h4
    (by unfold OsUiCompositorSafety.inFix61; omega)
    (by unfold OsUiCompositorSafety.inFix61; omega)
    (by unfold OsUiCompositorSafety.inFix61; omega)
    hstrip

-- 2. Indicator-Before-Capture & Lock-Screen Media Fence: links DesktopWorld's stripIndicatorLatched
--    and presentedEpoch/armEpoch directly to active media permits and arbitrary media traces.
theorem desktop_world_media_requires_presented_indicator (w : DesktopWorld)
    (hsafe : desktop_world_safe w)
    (mtrace : List OsUiMediaSmSafety.MediaStep) :
    (w.media.permitState = 1 ->
      w.stripIndicatorLatched = 1 /\
      OsUiMediaSmExtracted.os_media_sm_os_media_sm_indicator_latched_p_typed
        w.stripIndicatorLatched w.presentedEpoch w.armEpoch = 1) /\
    OsUiMediaSmSafety.allDeliveriesHaveIndicator w.media mtrace := by
  refine ⟨?_, OsUiMediaSmSafety.media_trace_indicator_before_capture w.media mtrace⟩
  intro hperm
  have hm := hsafe.2.2.2.2.2.2.2.2 hperm
  have hlat : w.stripIndicatorLatched = 1 := hm.2.2.2.1
  have h1 : OsUiMediaSmSafety.inFix61 w.stripIndicatorLatched := by
    unfold OsUiMediaSmSafety.inFix61; omega
  have h2 : OsUiMediaSmSafety.inFix61 w.presentedEpoch := by
    unfold OsUiMediaSmSafety.inFix61 OsUiMediaSmSafety.MSM_MAX_ID at *; omega
  have h3 : OsUiMediaSmSafety.inFix61 w.armEpoch := by
    unfold OsUiMediaSmSafety.inFix61 OsUiMediaSmSafety.MSM_MAX_ID at *; omega
  refine ⟨hlat, ?_⟩
  exact (OsUiMediaSmSafety.indicator_latched_iff w.stripIndicatorLatched w.presentedEpoch w.armEpoch h1 h2 h3).mpr
    ⟨hlat, hm.2.2.2.2.1, hm.2.2.2.2.2.1, hm.2.2.2.2.2.2⟩

-- 3. Secure-Mode Input Isolation: whenever DesktopWorld is in secureMode = 1, pointer events
--    NEVER route to an untrusted app (route = 1 TCB or 0 drop, never 2).
theorem desktop_world_secure_mode_blocks_focus_theft
    (w : DesktopWorld) (hsec : w.secureMode = 1)
    (dev_auth in_strip in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb : Int)
    (v1 : dev_auth = 0 \/ dev_auth = 1) (v2 : in_strip = 0 \/ in_strip = 1)
    (v4 : in_decor = 0 \/ in_decor = 1) (v5 : grab_match = 0 \/ grab_match = 1)
    (v6 : grab_live = 0 \/ grab_live = 1) (v7 : hit_found = 0 \/ hit_found = 1)
    (v8 : hit_input_ok = 0 \/ hit_input_ok = 1) (v9 : hit_stable = 0 \/ hit_stable = 1)
    (v10 : hit_is_tcb = 0 \/ hit_is_tcb = 1) :
    OsUiAccessExtracted.os_ui_access_os_ui_ptr_route_core_typed
      dev_auth in_strip w.secureMode in_decor grab_match grab_live hit_found hit_input_ok hit_stable hit_is_tcb ≠ 2 := by
  rw [hsec]
  have h1 : OsUiAccessSafety.inFix61 dev_auth := by unfold OsUiAccessSafety.inFix61; rcases v1 with rfl | rfl <;> omega
  have h2 : OsUiAccessSafety.inFix61 in_strip := by unfold OsUiAccessSafety.inFix61; rcases v2 with rfl | rfl <;> omega
  have h3 : OsUiAccessSafety.inFix61 1 := by unfold OsUiAccessSafety.inFix61; omega
  have h4 : OsUiAccessSafety.inFix61 in_decor := by unfold OsUiAccessSafety.inFix61; rcases v4 with rfl | rfl <;> omega
  have h5 : OsUiAccessSafety.inFix61 grab_match := by unfold OsUiAccessSafety.inFix61; rcases v5 with rfl | rfl <;> omega
  have h6 : OsUiAccessSafety.inFix61 grab_live := by unfold OsUiAccessSafety.inFix61; rcases v6 with rfl | rfl <;> omega
  have h7 : OsUiAccessSafety.inFix61 hit_found := by unfold OsUiAccessSafety.inFix61; rcases v7 with rfl | rfl <;> omega
  have h8 : OsUiAccessSafety.inFix61 hit_input_ok := by unfold OsUiAccessSafety.inFix61; rcases v8 with rfl | rfl <;> omega
  have h9 : OsUiAccessSafety.inFix61 hit_stable := by unfold OsUiAccessSafety.inFix61; rcases v9 with rfl | rfl <;> omega
  have h10 : OsUiAccessSafety.inFix61 hit_is_tcb := by unfold OsUiAccessSafety.inFix61; rcases v10 with rfl | rfl <;> omega
  have hu3 := OsUiAccessSafety.U3_pointer_route dev_auth in_strip 1 in_decor grab_match grab_live
                hit_found hit_input_ok hit_stable hit_is_tcb
                h1 h2 h3 h4 h5 h6 h7 h8 h9 h10 v1 v2 (Or.inr rfl) v4 v5 v6 v7 v8 v9 v10
  intro h2eq
  have hc := hu3.2.2.2 h2eq
  omega

-- 4. Untrusted App Envelopes Cannot Advance or Rewind Kernel Time.
theorem desktop_world_untrusted_cannot_move_clock (w : DesktopWorld) (tokOk reqNow : Int)
    (hsafe : desktop_world_safe w)
    (htok : OsUiSessionSmSafety.inFix61 tokOk) (hreq : OsUiSessionSmSafety.inFix61 reqNow)
    (huntrusted : tokOk ≠ 1) :
    (stepDesktopWorld w (DesktopEvent.tick tokOk reqNow htok hreq)).sess.nowMs = w.sess.nowMs := by
  dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep]
  exact OsUiSessionSmSafety.clock_next_now_untrusted_unchanged tokOk w.sess.nowMs reqNow htok hsafe.1 hreq huntrusted

-- 5. Framed-RO Sticky Monotonicity & Authority-Mutation Refusal across arbitrary traces.
theorem desktop_world_framed_ro_sticky_and_refuses_authority (w : DesktopWorld) (tr : List DesktopEvent)
    (hfr : w.sess.framedRo = 1) (op : Int) (hop : OsUiSessionSmSafety.inFix61 op)
    (hmut : op = 3 \/ op = 4 \/ op = 5) :
    (runDesktopTrace w tr).sess.framedRo = 1 /\
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_host_op_allowed_typed
      (runDesktopTrace w tr).sess.framedRo op = 0 := by
  have hstay : (runDesktopTrace w tr).sess.framedRo = 1 := by
    induction tr generalizing w with
    | nil => exact hfr
    | cons ev rest ih =>
      apply ih
      cases ev with
      | reboot nb nn rf _ _ =>
        dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep]
        rw [hfr]; exact OsUiSessionSmSafety.next_framed_ro_sticky_monotone rf
      | tick _ _ _ _ => exact hfr
      | unlockBegin _ =>
        dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep]
        split <;> exact hfr
      | presentHandoff _ _ _ _ _ _ =>
        dsimp only [stepDesktopWorld]
        split <;> exact hfr
      | recomposeLockHandoff =>
        dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep]
        split <;> exact hfr
      | focusApp _ =>
        dsimp only [stepDesktopWorld]
        split <;> exact hfr
      | presentStripWithIndicator =>
        dsimp only [stepDesktopWorld]
        split <;> exact hfr
      | grantConsentAndArmMedia =>
        dsimp only [stepDesktopWorld]
        split <;> exact hfr
      | framedLatch =>
        dsimp only [stepDesktopWorld]
        rw [hfr]; exact OsUiSessionSmSafety.next_framed_ro_sticky_monotone 1
      | watchdogFence => exact hfr
      | quarantine => exact hfr
      | sakTeardown => exact hfr
  refine ⟨hstay, ?_⟩
  rw [hstay]
  exact OsUiSessionSmSafety.host_op_allowed_framed_refuses_authority_mutation op hop hmut

-- 6. SAK Complete Teardown: clears camera/mic latches, revokes media permits, scrubs preview,
--    clears app focus, enters secure mode, and fences session immediately (LOCKING=3 when unframed).
theorem desktop_world_sak_complete_teardown (w : DesktopWorld) :
    let w' := stepDesktopWorld w DesktopEvent.sakTeardown
    (w'.sess.lockState = 2 \/ w'.sess.lockState = 3) /\
    w'.sess.camLatched = 0 /\
    w'.sess.micLatched = 0 /\
    w'.media.permitState = 0 /\
    w'.media.previewScrubbed = 1 /\
    w'.focusedDom = 0 /\
    w'.secureMode = 1 /\
    w'.stripIndicatorLatched = 0 /\
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_fenced_p_typed
      w'.sess.framedRo w'.sess.lockState w'.sess.quarantined = 1 := by
  dsimp only [stepDesktopWorld, OsUiSessionSmSafety.applySessionStep, mediaRevoked]
  have hsak := OsUiSessionSmSafety.sak_next_lock_always_fenced w.sess.lockState w.sess.framedRo w.sess.quarantined
  exact ⟨hsak.1, rfl, rfl, rfl, rfl, rfl, rfl, rfl, hsak.2⟩

-- 7. AOSD1 Profile Certificate + Hardware Lock-Completion + Single-Use Protocol Composition.
theorem desktop_world_cert_and_protocol_composition
    (w : DesktopWorld) (hsafe : desktop_world_safe w)
    (fence_gen ks_gen : Int)
    (hf : OsUiHwSmSafety.inFix61 fence_gen) (hks : OsUiHwSmSafety.inFix61 ks_gen)
    (hpos : fence_gen > 0) :
    -- (1) AOSD1 profile certificate parameter bounds & permanent dom=11/17 confinement.
    (AlienOsDesktopCert.demoParams.screen_w = 1280 /\
     AlienOsDesktopCert.demoParams.screen_h = 800 /\
     AlienOsDesktopCert.demoParams.strip_h = 40 /\
     400 <= AlienOsDesktopCert.demoParams.enable_delay_ms /\
     AlienOsDesktopCert.aosp1Grants.all
       (fun g => g.dom_id != 11 && g.dom_id != 14 && g.dom_id != 16 && g.dom_id != 17) = true) /\
    -- (2) Hardware lock-completion safety over DesktopWorld.sess.lockState: hardware fault blocks
    --     lock completion until a fresh fence latch is observed.
    (OsUiHwSmExtracted.os_ui_hw_sm_os_ui_sm_p3_can_complete_lock_typed
       w.sess.lockState fence_gen
       (OsUiHwSmExtracted.os_ui_hw_sm_os_ui_sm_p3_next_lock_latched_gen_typed 0 1 0 fence_gen)
       ks_gen = 0) /\
    -- (3) Single-use burn protocol safety across arbitrary traces.
    (forall tr, OsUiProtoSmSafety.countBurns 1 tr <= 1 /\ OsUiProtoSmSafety.allBurnsSafe 1 tr) := by
  have hcert1 := AlienOsDesktopCert.manifest_param_bounds
  have hcert2 := AlienOsDesktopCert.manifest_permanent_confinement
  have hlk_in : OsUiHwSmSafety.inFix61 w.sess.lockState := by
    unfold OsUiHwSmSafety.inFix61
    rcases hsafe.2.2.2.2.1 with h | h | h | h | h <;> omega
  have hhw := OsUiHwSmSafety.p3_fault_blocks_lock_completion_until_fresh_latch
    w.sess.lockState 0 1 0 fence_gen ks_gen
    hlk_in (by unfold OsUiHwSmSafety.inFix61; omega) hf hks (Or.inl rfl) hpos
  refine ⟨⟨rfl, rfl, rfl, hcert1.2.2.2.2.2.1, hcert2.2⟩, hhw.1,
          fun tr => OsUiProtoSmSafety.burn_trace_single_use_and_unlocked tr⟩

-- ===========================================================================
-- Section 3: Top-Level Composed End-to-End Desktop Security Theorem (1)
-- ===========================================================================

-- Chained lifecycle:
--   Boot (desktopWorldInit)
--   -> Host Clock Gate (untrusted tick ignored)
--   -> Honest 2-Step Lock Handoff -> Unlock Step 1 -> Honest 2-Step Neutral Handoff
--   -> Input Focus Routing (AlienPic dom=6 focused)
--   -> Explicit Strip Presentation (advances presentedEpoch to 1 and latches indicator)
--   -> Consent Grant & Camera Arming (derives 1 <= armEpoch <= presentedEpoch from world state)
--   -> Compositor Strip Non-Interference (untrusted paint into y < 40 refused)
--   -> SAK Complete Teardown + Recompose Lock Handoff (camera/mic/focus/media cleared & fenced)
theorem alien_os_desktop_end_to_end_security
    (rx ry rw rh : Int)
    (h1 : OsUiCompositorSafety.inFix61 rx) (h2 : OsUiCompositorSafety.inFix61 ry)
    (h3 : OsUiCompositorSafety.inFix61 rw) (h4 : OsUiCompositorSafety.inFix61 rh)
    (hstrip : ry < 40) :
    let w0 := desktopWorldInit
    let w1 := stepDesktopWorld w0 (DesktopEvent.tick 0 999999
                (by unfold OsUiSessionSmSafety.inFix61; omega)
                (by unfold OsUiSessionSmSafety.inFix61; omega))
    let w2 := stepDesktopWorld w1 (DesktopEvent.presentHandoff 1 1 1 1 1 1)
    let w3 := stepDesktopWorld w2 (DesktopEvent.unlockBegin 1)
    let w4 := stepDesktopWorld w3 (DesktopEvent.presentHandoff 1 2 2 2 2 2)
    let w5 := stepDesktopWorld w4 (DesktopEvent.focusApp 6)
    let w5p := stepDesktopWorld w5 DesktopEvent.presentStripWithIndicator
    let w6 := stepDesktopWorld w5p DesktopEvent.grantConsentAndArmMedia
    let w7 := stepDesktopWorld w6 DesktopEvent.sakTeardown
    let w8 := stepDesktopWorld w7 DesktopEvent.recomposeLockHandoff
    -- (1) Untrusted clock spoof refused (nowMs stays 1000)
    w1.sess.nowMs = 1000 /\
    -- (2) Honest 2-step handoff reaches unlocked live session
    OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed
      w4.sess.framedRo w4.sess.lockState w4.sess.quarantined w4.sess.pendingHandoff = 1 /\
    -- (3) Focus routed to AlienPic (dom=6) only after unlock
    w5.focusedDom = 6 /\
    -- (4) Camera active only after explicit strip presentation latches indicator (armEpoch=1 <= presentedEpoch=1)
    w6.media.permitState = 1 /\ w6.stripIndicatorLatched = 1 /\
    OsUiMediaSmExtracted.os_media_sm_os_media_sm_indicator_latched_p_typed
      w6.stripIndicatorLatched w6.presentedEpoch w6.armEpoch = 1 /\
    -- (5) Compositor strip non-interference: untrusted app cannot paint strip
    OsUiCompositorExtracted.os_ui_comp_sm_os_ui_comp_surface_paint_allowed_p_typed
      0 rx ry rw rh w6.sw w6.sh w6.sth = 0 /\
    -- (6) SAK complete teardown clears camera/mic/focus/media, enters LOCKING(3), recompose sets lock handoff
    w7.sess.lockState = 3 /\ w7.sess.camLatched = 0 /\ w7.sess.micLatched = 0 /\
    w7.media.permitState = 0 /\ w7.focusedDom = 0 /\ w7.stripIndicatorLatched = 0 /\
    w8.sess.pendingHandoff = 1 /\
    -- (7) Global DesktopWorld invariant holds at end of trace
    desktop_world_safe w8 := by
  intro w0 w1 w2 w3 w4 w5 w5p w6 w7 w8
  have hs0 : desktop_world_safe w0 := desktop_world_init_safe
  have hs1 : desktop_world_safe w1 := desktop_world_step_preserves_safe w0 _ hs0
  have hs2 : desktop_world_safe w2 := desktop_world_step_preserves_safe w1 _ hs1
  have hs3 : desktop_world_safe w3 := desktop_world_step_preserves_safe w2 _ hs2
  have hs4 : desktop_world_safe w4 := desktop_world_step_preserves_safe w3 _ hs3
  have hs5 : desktop_world_safe w5 := desktop_world_step_preserves_safe w4 _ hs4
  have hs5p : desktop_world_safe w5p := desktop_world_step_preserves_safe w5 _ hs5
  have hs6 : desktop_world_safe w6 := desktop_world_step_preserves_safe w5p _ hs5p
  have hs7 : desktop_world_safe w7 := desktop_world_step_preserves_safe w6 _ hs6
  have hs8 : desktop_world_safe w8 := desktop_world_step_preserves_safe w7 _ hs7
  have h_w1_eq : w1 = w0 := by
    change { w0 with sess := { w0.sess with nowMs := OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_clock_next_now_typed 0 1000 999999 } } = w0
    have hclk : OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_clock_next_now_typed 0 1000 999999 = 1000 :=
      OsUiSessionSmSafety.clock_next_now_untrusted_unchanged 0 1000 999999
        (by unfold OsUiSessionSmSafety.inFix61; omega)
        (by unfold OsUiSessionSmSafety.inFix61; omega)
        (by unfold OsUiSessionSmSafety.inFix61; omega) (by omega)
    rw [hclk]; rfl
  have h_w1 : w1.sess.nowMs = 1000 := by rw [h_w1_eq]; rfl
  have h_w2_eq : w2 = { w0 with sess := { w0.sess with lockState := 0, pendingHandoff := 0 }, secureMode := 1, focusedDom := 0, media := mediaRevoked w0.media } := by
    change stepDesktopWorld w1 (DesktopEvent.presentHandoff 1 1 1 1 1 1) = _
    rw [h_w1_eq]; rfl
  have h_w3_eq : w3 = { w0 with sess := { w0.sess with lockState := 4, pendingHandoff := 2 }, secureMode := 1, focusedDom := 0, media := mediaRevoked (mediaRevoked w0.media) } := by
    change stepDesktopWorld w2 (DesktopEvent.unlockBegin 1) = _
    rw [h_w2_eq]; rfl
  have h_w4_eq : w4 = { w0 with sess := { w0.sess with lockState := 1, pendingHandoff := 0 }, secureMode := 0, focusedDom := 0, media := mediaRevoked (mediaRevoked w0.media) } := by
    change stepDesktopWorld w3 (DesktopEvent.presentHandoff 1 2 2 2 2 2) = _
    rw [h_w3_eq]; rfl
  have h_w4 : OsUiSessionSmExtracted.os_ui_session_sm_os_ui_ssm_unlocked_live_p_typed
                w4.sess.framedRo w4.sess.lockState w4.sess.quarantined w4.sess.pendingHandoff = 1 := by
    rw [h_w4_eq]; rfl
  have h_w5_eq : w5 = { w0 with sess := { w0.sess with lockState := 1, pendingHandoff := 0 }, secureMode := 0, focusedDom := 6, media := mediaRevoked (mediaRevoked w0.media) } := by
    change stepDesktopWorld w4 (DesktopEvent.focusApp 6) = _
    rw [h_w4_eq]; rfl
  have h_w5 : w5.focusedDom = 6 := by rw [h_w5_eq]
  have h_w5p_eq : w5p = { w0 with sess := { w0.sess with lockState := 1, pendingHandoff := 0 }, secureMode := 0, focusedDom := 6, media := mediaRevoked (mediaRevoked w0.media), stripIndicatorLatched := 1, presentedEpoch := 1 } := by
    change stepDesktopWorld w5 DesktopEvent.presentStripWithIndicator = _
    rw [h_w5_eq]; rfl
  have h_w6_eq : w6 = { w0 with sess := { w0.sess with lockState := 1, pendingHandoff := 0, camLatched := 1 }, secureMode := 0, focusedDom := 6, media := mediaArmed, stripIndicatorLatched := 1, armEpoch := 1, presentedEpoch := 1, consentGrantActive := 1 } := by
    change stepDesktopWorld w5p DesktopEvent.grantConsentAndArmMedia = _
    rw [h_w5p_eq]; rfl
  have h_w6_perm : w6.media.permitState = 1 := by rw [h_w6_eq]; rfl
  have h_w6_lat : w6.stripIndicatorLatched = 1 := by rw [h_w6_eq]
  have h_w6_ind : OsUiMediaSmExtracted.os_media_sm_os_media_sm_indicator_latched_p_typed
                    w6.stripIndicatorLatched w6.presentedEpoch w6.armEpoch = 1 := by
    rw [h_w6_eq]; rfl
  have hcomp : OsUiCompositorExtracted.os_ui_comp_sm_os_ui_comp_surface_paint_allowed_p_typed
                 0 rx ry rw rh w6.sw w6.sh w6.sth = 0 := by
    have hstr : ry < w6.sth := by rw [h_w6_eq]; exact hstrip
    exact desktop_world_strip_noninterference w6 rx ry rw rh hs6 h1 h2 h3 h4 hstr
  have h_w7_ls : w7.sess.lockState = 3 := by
    change (stepDesktopWorld w6 DesktopEvent.sakTeardown).sess.lockState = 3
    rw [h_w6_eq]; rfl
  have h_sak := desktop_world_sak_complete_teardown w6
  have h_w8_ho : w8.sess.pendingHandoff = 1 := by
    change (stepDesktopWorld (stepDesktopWorld w6 DesktopEvent.sakTeardown) DesktopEvent.recomposeLockHandoff).sess.pendingHandoff = 1
    rw [h_w6_eq]; rfl
  exact ⟨h_w1, h_w4, h_w5, h_w6_perm, h_w6_lat, h_w6_ind, hcomp,
         h_w7_ls, h_sak.2.1, h_sak.2.2.1, h_sak.2.2.2.1, h_sak.2.2.2.2.2.1, h_sak.2.2.2.2.2.2.2.1, h_w8_ho, hs8⟩

#print axioms AlienOsDesktopEndToEnd.desktop_world_init_safe
#print axioms AlienOsDesktopEndToEnd.desktop_world_step_preserves_safe
#print axioms AlienOsDesktopEndToEnd.desktop_world_trace_preserves_safe
#print axioms AlienOsDesktopEndToEnd.desktop_world_strip_noninterference
#print axioms AlienOsDesktopEndToEnd.desktop_world_media_requires_presented_indicator
#print axioms AlienOsDesktopEndToEnd.desktop_world_secure_mode_blocks_focus_theft
#print axioms AlienOsDesktopEndToEnd.desktop_world_untrusted_cannot_move_clock
#print axioms AlienOsDesktopEndToEnd.desktop_world_framed_ro_sticky_and_refuses_authority
#print axioms AlienOsDesktopEndToEnd.desktop_world_sak_complete_teardown
#print axioms AlienOsDesktopEndToEnd.desktop_world_cert_and_protocol_composition
#print axioms AlienOsDesktopEndToEnd.alien_os_desktop_end_to_end_security

end AlienOsDesktopEndToEnd
