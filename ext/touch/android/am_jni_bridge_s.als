;;; ext/touch/android/am_jni_bridge_s.als -- Main JNI exports of the AlienTouch Android bridge.
;;;
;;; Function-by-function port of the export half of am_jni_bridge.c (at 46c344637e): create,
;;; bind, staged turns (step, Into, measures, recovery), commit/ack/abort, effects reads,
;;; destroy, apply guards, committed getters, build flags and the protocol plan. Bytecode
;;; loading lives in am_jni_load_s.als, the AOT registry in am_jni_aotreg_s.als, dev-only
;;; reload/delta/tape in am_jni_dev_s.als, and V2 primitives in am_jni_v2_s.als, so each build
;;; mode links only its own exports.
;;;
;;; Slots are held across every core call and borrowed-output copy. Envelopes and the
;;; 6,168-byte input scratch keep the C model's stack storage, so a staged turn allocates
;;; only when its input passes the stack copy cap.
;;;
;;; Envelope sizes come from ext/touch/core/am_layouts.als (joined via compile_layout.aln).
;;; This module owns no static storage (even its one throw lives in the JNI module), so the
;;; verifier never mixes static addresses with caller buffers here.
;;; Compile joined, --allow-extern-c -O2 --verify-ir.

;; Staged pending-turn layout (== AmJniPendingTurn in the retired header; keep in sync with
;; am_jni_dev_s.als, which owns the full dev-tape record). Only the size is used here.
(struct-layout AmJniPendingTurnB (pending_token u64) (pending_len u32) (pending (array u8 65536)))

(extern-c c_free "free" ((pp i64)) -> void)
(extern-c b_trans "slot_transition" ((hh i64) (op i64) (appo i64) (idxo i64)) -> i64)
(extern-c b_acquire "am_jni_b_acquire" ((hh i64) (op i64) (appo c-ptr)) -> i64)
(extern-c b_release "slot_release" ((idx i64)) -> void)
(extern-c b_tape "am_jni_b_slot_tape" ((idx i64)) -> i64)
(extern-c b_recording "am_jni_b_slot_recording" ((idx i64)) -> i64)
(extern-c b_put_recording "am_jni_b_slot_put_recording" ((idx i64) (vv i64)) -> i64)
(extern-c j_copy_len "am_jni_b_copy_len" ((env i64) (arr i64) (req i64) (mode i64) (maxb i64)) -> i64)
(extern-c j_copy_fill "am_jni_b_copy_fill" ((env i64) (arr i64) (ln i64) (sb c-ptr) (sc i64) (out c-ptr)) -> i64)
(extern-c j_copy_out "am_jni_b_copy_out"
  ((env i64) (src i64) (ln i64) (maxb i64) (buf i64) (ol i64)) -> i64)
(extern-c j_finish "am_jni_b_finish_staged"
  ((env i64) (app i64) (rc i64) (pp c-ptr) (mm c-ptr) (om i64) (orr i64) (op i64) (into i64)) -> i64)
(extern-c j_pending "am_jni_b_pending" ((env i64)) -> i64)
(extern-c j_arr_len "am_jni_b_arr_len" ((env i64) (arr i64)) -> i64)
(extern-c j_set_ints "am_jni_b_set_ints" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c j_throw_ol "am_jni_b_throw_outlen" ((env i64)) -> i64)
(extern-c s_check_len "am_jni_s_check_len" ((mm i64) (aa i64) (bb i64) (cc i64)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c s_tape_turn "am_jni_s_tape_turn"
  ((st i64) (stlen i64) (am i64) (amlen i64) (op i64) (tok i64) (patched i64)) -> i64)
(extern-c slab_widget "am_jni_slab_widget" () -> i64)
(extern-c slab_compact "am_jni_slab_compact" () -> i64)
(extern-c slab_feed "am_jni_slab_feed" () -> i64)
(extern-c slab_max "am_jni_slab_max" () -> i64)
(extern-c b_is_release "am_jni_b_is_release" () -> i64)
(extern-c b_embed_vt "am_jni_b_embed_vt" () -> i64)
(extern-c b_tape_record "am_jni_b_tape_record" ((tape i64) (ev i64) (nn i64)) -> i64)
(extern-c app_create "am_app_create" ((mask i64)) -> i64)
(extern-c app_create_cfg "am_app_create_with_config" ((mask i64) (cfg i64)) -> i64)
(extern-c app_create_prof "am_app_create_with_config_profile" ((prof i64) (mask i64) (cfg i64)) -> i64)
(extern-c app_destroy "am_app_destroy" ((aa i64)) -> void)
(extern-c app_step "am_app_step" ((aa i64) (ev i64) (nn i64) (pp c-ptr) (mm c-ptr)) -> i32)
(extern-c app_measures "am_app_provide_measures" ((aa i64) (tok i64) (bb i64) (nn i64) (pp c-ptr) (mm c-ptr)) -> i32)
(extern-c app_recover "am_app_emit_recovery_reset" ((aa i64) (pp c-ptr)) -> i32)
(extern-c app_commit "am_app_commit" ((aa i64) (tok i64)) -> i32)
(extern-c app_abort "am_app_abort" ((aa i64) (tok i64) (rr i64)) -> i32)
(extern-c app_effects "am_app_read_effects" ((aa i64) (ob c-ptr) (ol c-ptr)) -> i32)
(extern-c app_ack "am_app_ack_effects" ((aa i64)) -> i32)
(extern-c app_reg "am_app_register_aot" ((aa i64) (vt i64)) -> i32)
(extern-c app_view "am_app_committed_view_epoch" ((aa i64)) -> u32)
(extern-c app_frame "am_app_committed_frame_seq" ((aa i64)) -> u32)
(extern-c app_code "am_app_committed_code_epoch" ((aa i64)) -> u32)
(extern-c app_profile "am_app_profile" ((aa i64)) -> u32)

;; i64 address as an opaque pointer; 32-bit result normalization.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))
(def- as-u32 ((vv i64)) -> i64 (return (bit-and vv 4294967295)))

;; Slab preset for a tier: 0 (and unknown tiers) select MAX, 1 compact, 2 feed, 3 widget.
(def- tier-cfg ((tier i64)) -> i64
  (let ((ix i64 (s_check_args 1 tier 0 0 0)))
    (return (cond ((= ix 1) (slab_compact)) ((= ix 2) (slab_feed)) ((= ix 3) (slab_widget))
                  (t (slab_max))))))

;; Capability mask of a profile (am_profile_cap_mask): legacy/wave3 31, ui 63, else 0.
(def- profile-cap ((prof i64)) -> i64
  (return (cond ((or (= prof 0) (= prof 1)) 31) ((= prof 2) 63) (t 0))))

;; Install a fresh app into the slot table, returning its handle or 0.
(def- install-app ((app i64)) -> i64 (return (b_trans app 7 0 0)))

(def Java_com_alien_touch_AlienJniBridge_nativeCreate ((env c-ptr) (cls c-ptr) (mask i32)) -> i64 (attrs (visibility default))
  (return (call-leaf install-app (app_create (call-leaf as-u32 mask)))))

(def Java_com_alien_touch_AlienJniBridge_nativeCreateWithTier
  ((env c-ptr) (cls c-ptr) (mask i32) (tier i32)) -> i64 (attrs (visibility default))
  (return (call-leaf install-app (app_create_cfg (call-leaf as-u32 mask)
                                                 (call-leaf tier-cfg (call-leaf as-i32 tier))))))

(def Java_com_alien_touch_AlienJniBridge_nativeCreateWithTierProfile
  ((env c-ptr) (cls c-ptr) (mask i32) (tier i32) (prof i32)) -> i64 (attrs (visibility default))
  (let ((uu i64 (call-leaf as-u32 mask)) (pp i64 (call-leaf as-i32 prof)) (tt i64 (call-leaf as-i32 tier)))
    (if (= (s_check_args 0 tt pp uu (call-leaf profile-cap pp)) 0) (return 0))
    (return (call-leaf install-app (app_create_prof pp uu (call-leaf tier-cfg tt))))))

;; Shared slot-guarded integer app operations: 0 bind_embed, 1 commit/finish, 2 ack, 3 abort.
(def- slot-int-op ((hh i64) (op i64) (aa0 i64) (aa1 i64)) -> i64
  (let ((finish i64 (if (and (= op 1) (!= aa1 0)) 1 0)))
    ;; A finish-apply that retires a deferred-destroy slot succeeds without an app,
    ;; matching the C bridge's NULL app. Only a live app runs the operation. The app
    ;; arrives through its own slot, so a tagged pointer never reads as a status.
    (let ((app i64 0))
      (let ((st i64 (b_acquire hh (if (= finish 1) 4 0) (slot-addr app))))
        (if (!= st 0) (return st))
        (if (= app 0) (return 0))
        (let ((idx i64 (bit-and hh 4294967295)))
          (let ((rc i64 (call-leaf int-op-body op app idx aa0 aa1)))
            (b_release idx)
            (return rc)))))))

;; Body of one integer op on an acquired slot.
(def- int-op-body ((op i64) (app i64) (idx i64) (aa0 i64) (aa1 i64)) -> i64
  (cond
    ((= op 0)
     (let ((vt i64 (b_embed_vt)))
       (return (if (= vt 0) -31 (call-leaf as-i32 (app_reg app vt))))))
    ((= op 2) (return (call-leaf as-i32 (app_ack app))))
    ((= op 3)
     (return (call-leaf as-i32 (app_abort app aa0 (if (= (call-leaf as-i32 aa1) 2) 2 1)))))
    (t (return (call-leaf commit-body app idx aa0 aa1)))))

;; Commit a token, record the dev-tape turn when armed, and on finish report effects.
(def- commit-body ((app i64) (idx i64) (tok i64) (finish i64)) -> i64
  (let ((rc i64 (call-leaf as-i32 (app_commit app tok))))
    (if (and (= rc 0) (!= (b_tape idx) 0))
      (call-leaf tape-commit idx tok))
    (if (and (= finish 1) (= rc 0)) (return (call-leaf effects-present app)))
    (return rc)))

;; 1 when the app holds unread effects, else 0.
(def- effects-present ((app i64)) -> i64
  (let ((src i64 0) (ln u32 0))
    (let ((rr i64 (call-leaf as-i32 (app_effects app (slot-addr src) (slot-addr ln)))))
      (return (if (and (= rr 0) (!= ln 0)) 1 0)))))

;; Fold a step turn into the dev tape on commit (commit keeps a matching token, else the
;; staged turn is discarded). Recording stops when the turn no longer fits.
(def- tape-commit ((idx i64) (tok i64)) -> i64
  (let ((tt i64 (b_tape idx)))
    (let ((staged i64 (+ tt (sizeof AmDevTape))))
      (let ((nn i64 (s_tape_turn staged (sizeof AmJniPendingTurnB) 0 0
                                 (if (= (b_recording idx) 0) 4 3) tok 0)))
        (if (and (!= nn 0) (!= (b_tape_record tt (+ staged 12) nn) 0))
          (b_put_recording idx 0))
        (return 0)))))

(def Java_com_alien_touch_AlienJniBridge_nativeBindEmbeddedAot
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (return (call-leaf slot-int-op hh 0 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeCommit
  ((env c-ptr) (cls c-ptr) (hh i64) (tok i64)) -> i32 (attrs (visibility default))
  (return (call-leaf slot-int-op hh 1 tok 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeAckEffects
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (return (call-leaf slot-int-op hh 2 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeAbort
  ((env c-ptr) (cls c-ptr) (hh i64) (tok i64) (reason i32)) -> i32 (attrs (visibility default))
  (return (call-leaf slot-int-op hh 3 tok reason)))
(def Java_com_alien_touch_AlienJniBridge_nativeFinishApplyAndCommit
  ((env c-ptr) (cls c-ptr) (hh i64) (tok i64)) -> i32 (attrs (visibility default))
  (return (call-leaf slot-int-op hh 1 tok 1)))

;; One staged turn of kinds 0 (step), 1 (measures) or 2 (recovery reset). Only Into calls
;; consume an input slice; all calls publish full metadata and hold the slot through the
;; core call, the tape record, and the borrowed-output copy.
(def- staged-main ((env i64) (hh i64) (kind i64) (aa0 i64) (om i64) (orr i64) (scalar i64)
                    (req_len i64) (op i64) (into i64)) -> i64
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (or (!= st 0) (= app 0)) (return (j_finish env 0 st 0 0 om orr op into)))
      (return (call-leaf staged-run env app (bit-and hh 4294967295) kind aa0 om orr scalar req_len op into)))))

;; Run the core call of a staged turn on an acquired slot, then publish and release.
;; The envelopes and input scratch are the C stack locals, zero-initialized by local-buf.
(def- staged-run ((env i64) (app i64) (idx i64) (kind i64) (aa0 i64) (om i64) (orr i64)
                   (scalar i64) (req_len i64) (op i64) (into i64)) -> i64
  (local-buf pp (sizeof AmPatchEnvelope))
  (local-buf mm (sizeof AmMeasureEnvelope))
  (local-buf sb 6168)
  (let ((cap i64 (s_check_args 8 kind 0 0 0)) (rc i64 -1))
    (if (= cap -2) (set! rc (call-leaf as-i32 (app_recover app pp))))
    (if (> cap 0)
      (let ((ln i64 (j_copy_len env aa0 req_len (if (= into 1) 0 1) cap))
            (scap i64 (if (= kind 0) 4096 6168)))
        (if (< ln 0) (set! rc ln)
          (let ((bb i64 0))
            (let ((cst i64 (if (= ln 0) 0 (j_copy_fill env aa0 ln sb scap (slot-addr bb)))))
            (if (!= cst 0) (set! rc cst)
              (progn
                (if (= kind 1)
                  (set! rc (call-leaf as-i32 (app_measures app scalar bb ln pp mm)))
                  (progn
                    (set! rc (call-leaf as-i32 (app_step app bb ln pp mm)))
                    (call-leaf tape-stage idx bb ln rc (load-u64 mm 0) (load-u64 pp 0))))
                (if (> ln scap) (c_free bb)))))))))
    (let ((res i64 (j_finish env app rc pp mm om orr op into)))
      (b_release idx)
      (return res))))

;; Stage one step turn on the dev tape while recording.
(def- tape-stage ((idx i64) (bb i64) (nn i64) (rc i64) (mtok i64) (ptok i64)) -> i64
  (let ((tt i64 (b_tape idx)))
    (if (and (!= tt 0) (!= (b_recording idx) 0))
      (b_put_recording idx
        (if (= (s_tape_turn (+ tt (sizeof AmDevTape)) (sizeof AmJniPendingTurnB) bb nn rc mtok ptok) 0) 0 1))))
  (return 0))

(def Java_com_alien_touch_AlienJniBridge_nativeStep
  ((env c-ptr) (cls c-ptr) (hh i64) (aa c-ptr) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-main env hh 0 aa om orr 0 0 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeStepInto
  ((env c-ptr) (cls c-ptr) (hh i64) (aa c-ptr) (nn i32) (om c-ptr) (orr c-ptr) (op c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-main env hh 0 aa om orr 0 (call-leaf as-i32 nn) op 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeProvideMeasures
  ((env c-ptr) (cls c-ptr) (hh i64) (tok i64) (aa c-ptr) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-main env hh 1 aa om orr tok 0 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeProvideMeasuresInto
  ((env c-ptr) (cls c-ptr) (hh i64) (tok i64) (aa c-ptr) (nn i32) (om c-ptr) (orr c-ptr) (op c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-main env hh 1 aa om orr tok (call-leaf as-i32 nn) op 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeEmitRecoveryReset
  ((env c-ptr) (cls c-ptr) (hh i64) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-main env hh 2 0 om orr 0 0 0 0)))

;; Read effects into a fresh array, or into outBuf/outLen for Into (which validates outLen,
;; writes 0 before acquiring, and publishes the length last).
;; Validate an Into effects read: outLen must be int[1+], zeroed before acquiring.
;; Returns 1 when valid and no exception is pending. Owns the only static strings here,
;; isolated in a tiny frame so the caller never mixes static addresses with buffers.
(def- validate-into ((env i64) (ol i64)) -> i64
  (if (< (j_arr_len env ol) 1)
    (progn (j_throw_ol env) (return 0)))
  (return (call-leaf write-zero-tiny env ol)))

;; Write a zero length word. Owns the only scratch buffer here, isolated from statics.
(def- write-zero-tiny ((env i64) (ol i64)) -> i64
  (local-buf tmp 4)
  (j_set_ints env ol 0 1 tmp)
  (return (if (= (j_pending env) 0) 1 0)))

(def- read-effects-common ((env i64) (hh i64) (ob i64) (ol i64) (into i64)) -> i64
  (if (and (= into 1) (= (call-leaf validate-into env ol) 0)) (return 0))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (or (!= st 0) (= app 0)) (return 0))
      (return (call-leaf read-effects-run env app (bit-and hh 4294967295) ob ol into)))))

;; Run the effects read on an acquired slot, then publish and release.
(def- read-effects-run ((env i64) (app i64) (idx i64) (ob i64) (ol i64) (into i64)) -> i64
  (let ((src i64 0) (ln u32 0))
    (let ((rr i64 (call-leaf as-i32 (app_effects app (slot-addr src) (slot-addr ln)))))
      (let ((out i64 0))
        (if (!= (s_check_args 7 rr ln src into) 0)
          (set! out (j_copy_out env src ln 262144 ob ol)))
        (b_release idx)
        (return (if (= out ob) 0 out))))))

(def Java_com_alien_touch_AlienJniBridge_nativeReadEffects
  ((env c-ptr) (cls c-ptr) (hh i64)) -> c-ptr (attrs (visibility default))
  (return (call-leaf read-effects-common env hh 0 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto
  ((env c-ptr) (cls c-ptr) (hh i64) (ob c-ptr) (ol c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf read-effects-common env hh ob ol 1)))

(def Java_com_alien_touch_AlienJniBridge_nativeDestroy
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (return (b_trans hh 1 0 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeSetApplyInProgress
  ((env c-ptr) (cls c-ptr) (hh i64) (ip i32)) -> i32 (attrs (visibility default))
  (return (b_trans hh (if (= (bit-and (call-leaf as-i32 ip) 255) 1) 3 2) 0 0)))

;; One committed counter behind an acquire: 0 view epoch, 1 frame seq, 2 code epoch, 3 profile.
(def- query-u32 ((hh i64) (which i64)) -> i64
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (or (!= st 0) (= app 0)) (return -1))
      (let ((vv i64 (cond ((= which 0) (call-leaf as-u32 (app_view app)))
                          ((= which 1) (call-leaf as-u32 (app_frame app)))
                          ((= which 2) (call-leaf as-u32 (app_code app)))
                          (t (call-leaf as-u32 (app_profile app))))))
        (b_release (bit-and hh 4294967295))
        (return vv)))))

(def Java_com_alien_touch_AlienJniBridge_nativeCommittedViewEpoch
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i64 (attrs (visibility default))
  (return (call-leaf query-u32 hh 0)))
(def Java_com_alien_touch_AlienJniBridge_nativeCommittedFrameSeq
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i64 (attrs (visibility default))
  (return (call-leaf query-u32 hh 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeCommittedCodeEpoch
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i64 (attrs (visibility default))
  (return (call-leaf query-u32 hh 2)))
(def Java_com_alien_touch_AlienJniBridge_nativeCommittedProfile
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (return (call-leaf query-u32 hh 3)))
(def Java_com_alien_touch_AlienJniBridge_nativeIsReleaseBuild ((env c-ptr) (cls c-ptr)) -> i32 (attrs (visibility default))
  (return (if (= (b_is_release) 0) 0 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeHasEmbeddedAot ((env c-ptr) (cls c-ptr)) -> i32 (attrs (visibility default))
  (return (if (= (b_embed_vt) 0) 0 1)))
