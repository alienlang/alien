;;; ext/touch/android/am_jni_dev_s.als -- Dev-only exports of the Touch Android bridge.
;;;
;;; Function-by-function port of the AM_JNI_HAS_DEV_TAPE half of am_jni_bridge.c (at
;;; 46c344637e): staged hot reload, diff and live reload (kinds 3/4/5, honoring the wave3
;;; profile gate on plain reload), tape replay reload (kind 6, honoring the checkpoint
;;; gate), verified and unverified AMDP delta application, and the tape start/stop/count
;;; controls. Linked in dev builds only; release and AOT-only builds exclude this module.
;;;
;;; The dev-tape record nests the engine AmDevTape from ext/touch/core/am_layouts.als
;;; (joined via compile_layout.aln), so the 262,704-byte allocation and every field offset
;;; are computed, never guessed. This module owns no static storage.
;;; Compile joined, --allow-extern-c -O2 --verify-ir.

;; Staged pending turn (== AmJniPendingTurn in the retired header).
(struct-layout AmJniPendingTurn (pending_token u64) (pending_len u32) (pending (array u8 65536)))
;; Full per-slot dev record (== AmJniDevTape in the retired header).
(struct-layout AmJniDevTape (tape AmDevTape) (staged AmJniPendingTurn))

(extern-c c_malloc "malloc" ((nn u64)) -> c-ptr)
(extern-c c_free "free" ((pp i64)) -> void)
(extern-c c_memset "memset" ((pp i64) (vv i32) (nn u64)) -> c-ptr)
(extern-c b_acquire "am_jni_b_acquire" ((hh i64) (op i64) (appo c-ptr)) -> i64)
(extern-c b_release "slot_release" ((idx i64)) -> void)
(extern-c b_tape "am_jni_b_slot_tape" ((idx i64)) -> i64)
(extern-c b_put_tape "am_jni_b_slot_put_tape" ((idx i64) (vv i64)) -> i64)
(extern-c b_recording "am_jni_b_slot_recording" ((idx i64)) -> i64)
(extern-c b_put_recording "am_jni_b_slot_put_recording" ((idx i64) (vv i64)) -> i64)
(extern-c j_copy_len "am_jni_b_copy_len" ((env i64) (arr i64) (req i64) (mode i64) (maxb i64)) -> i64)
(extern-c j_copy_fill "am_jni_b_copy_fill" ((env i64) (arr i64) (ln i64) (sb c-ptr) (sc i64) (out c-ptr)) -> i64)
(extern-c j_copy_out "am_jni_b_copy_out"
  ((env i64) (src i64) (ln i64) (maxb i64) (buf i64) (ol i64)) -> i64)
(extern-c j_finish "am_jni_b_finish_staged"
  ((env i64) (app i64) (rc i64) (pp c-ptr) (mm c-ptr) (om i64) (orr i64) (op i64) (into i64)) -> i64)
(extern-c j_arr_len "am_jni_b_arr_len" ((env i64) (arr i64)) -> i64)
(extern-c s_check_len "am_jni_s_check_len" ((mm i64) (aa i64) (bb i64) (cc i64)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c app_profile "am_app_profile" ((aa i64)) -> u32)
(extern-c b_reload "am_jni_b_reload"
  ((pp c-ptr) (mm c-ptr) (app i64) (tt i64) (kind i64) (scalar i64) (bb i64) (vp i64) (lens i64)) -> i64)
(extern-c tape_init "am_dev_tape_init" ((tt i64)) -> void)
(extern-c tape_checkpoint "am_dev_tape_checkpoint" ((tt i64) (aa i64)) -> i32)
(extern-c bc_rebuild "am_bc_rebuild_delta"
  ((bb i64) (bl i64) (dd i64) (dl i64) (oo i64) (cc i64) (ol c-ptr) (ck i64)) -> i32)

;; i64 address as an opaque pointer; 32-bit result normalization.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))
(def- as-u32 ((vv i64)) -> i64 (return (bit-and vv 4294967295)))

;; One staged dev turn of kinds 3 (reload), 4 (diff), 5 (live) or 6 (replay). Kinds 3-5
;; forward the viewport slice; kind 6 clears the staged turn first and replays the tape.
;; The app arrives through its own slot, separate from the signed acquire status. The
;; envelopes and viewport scratch are the C stack locals, so only bytecode and an
;; oversized viewport can allocate.
(def- staged-dev ((env i64) (hh i64) (kind i64) (aa0 i64) (om i64) (orr i64) (scalar i64) (aa1 i64)) -> i64
  (let ((app i64 0) (idx i64 (bit-and hh 4294967295)))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (or (!= st 0) (= app 0)) (return (j_finish env 0 st 0 0 om orr 0 0))))
    (local-buf pp (sizeof AmPatchEnvelope))
    (local-buf mm (sizeof AmMeasureEnvelope))
    (local-buf sb 4096)
    (let ((rc i64 -1))
      (if (= (call-leaf dev-gate app idx kind) 1)
        (let ((maxb i64 (ptr-load-u32
                          (ptr-cast (call-leaf as-ptr (+ (+ app (offsetof AmApp cfg)) (offsetof AmSlabConfig bc_max_bytes)))
                                    (ptr u32 mut)) 0)))
          (let ((ln i64 (j_copy_len env aa0 maxb 2 0)) (bb i64 0) (vp i64 0) (vn i64 0))
            (set! rc 0)
            (if (< ln 0) (set! rc ln)
              (set! rc (if (= ln 0) 0 (j_copy_fill env aa0 ln 0 0 (slot-addr bb)))))
            (if (and (= rc 0) (!= aa1 0))
              (progn
                (set! vn (j_copy_len env aa1 0 1 1048576))
                (if (< vn 0) (set! rc vn)
                  (set! rc (if (= vn 0) 0 (j_copy_fill env aa1 vn sb 4096 (slot-addr vp)))))))
            (if (= rc 0)
              (set! rc (b_reload pp mm app (if (= kind 6) (call-leaf clear-staged idx) 0) kind scalar bb vp
                                 (bit-or ln (shl (if (= kind 6) (bit-and scalar 4294967295) vn) 32)))))
            (if (and (> vn 4096) (!= vp 0)) (c_free vp))
            (if (!= bb 0) (c_free bb)))))
      (let ((res i64 (j_finish env app rc pp mm om orr 0 0)))
        (b_release idx)
        (return res)))))

;; Gate a dev turn: wave3 rejects plain reload, and replay needs a checkpoint.
(def- dev-gate ((app i64) (idx i64) (kind i64)) -> i64
  (let ((tt i64 (b_tape idx)))
    (let ((ckpt i64 (if (and (= kind 6) (!= tt 0)
                              (!= (ptr-load-u8
                                     (ptr-cast (call-leaf as-ptr (+ tt (offsetof AmDevTape has_ckpt)))
                                               (ptr u8 mut)) 0) 0)) 1 0)))
      (return (if (= (s_check_args 8 kind (if (= kind 3) (call-leaf as-u32 (app_profile app)) 0) ckpt 0) 0) 1 0)))))

;; Clear a tape's staged turn and return the tape.
(def- clear-staged ((idx i64)) -> i64
  (let ((tt i64 (b_tape idx)))
    (ptr-put-u32! (ptr-cast (call-leaf as-ptr (+ (+ tt (sizeof AmDevTape)) (offsetof AmJniPendingTurn pending_len)))
                            (ptr u32 mut)) 0 0)
    (return tt)))

(def Java_com_alien_touch_AlienJniBridge_nativeHotReload
  ((env c-ptr) (cls c-ptr) (hh i64) (bc c-ptr) (vp c-ptr) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-dev env hh 3 bc om orr 0 vp)))
(def Java_com_alien_touch_AlienJniBridge_nativeHotReloadDiff
  ((env c-ptr) (cls c-ptr) (hh i64) (bc c-ptr) (vp c-ptr) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-dev env hh 4 bc om orr 0 vp)))
(def Java_com_alien_touch_AlienJniBridge_nativeHotReloadLive
  ((env c-ptr) (cls c-ptr) (hh i64) (bc c-ptr) (vp c-ptr) (fl i32) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-dev env hh 5 bc om orr (call-leaf as-i32 fl) vp)))
(def Java_com_alien_touch_AlienJniBridge_nativeTapeReplayReload
  ((env c-ptr) (cls c-ptr) (hh i64) (bc c-ptr) (fl i32) (om c-ptr) (orr c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf staged-dev env hh 6 bc om orr (call-leaf as-i32 fl) 0)))

;; Apply one AMDP delta to a base image, verified or not. Returns the rebuilt image or NULL.
(def- apply-delta ((env i64) (base i64) (amdp i64) (check i64)) -> i64
  (if (or (= base 0) (= amdp 0)) (return 0))
  (let ((blen i64 (j_arr_len env base)))
    (if (< blen 0) (return 0))
    (let ((cap i64 (s_check_len 3 blen (j_arr_len env amdp) 4194304)))
      (if (<= cap 0) (return 0))
      (return (call-leaf delta-run env base amdp cap check)))))

;; Copy both inputs, rebuild into a cap-sized block, and publish the result. The
;; variable images keep the C heap copies.
(def- delta-run ((env i64) (base i64) (amdp i64) (cap i64) (check i64)) -> i64
  (let ((bl i64 (j_copy_len env base 0 1 4194304)) (ret i64 0) (bb i64 0) (dd i64 0))
    (if (and (>= bl 0) (= (if (= bl 0) 0 (j_copy_fill env base bl 0 0 (slot-addr bb))) 0))
      (let ((dl i64 (j_copy_len env amdp 0 1 4194304)))
        (if (and (>= dl 0) (= (if (= dl 0) 0 (j_copy_fill env amdp dl 0 0 (slot-addr dd))) 0))
          (set! ret (call-leaf delta-rebuild env bb bl dd dl cap check)))))
    (if (!= bb 0) (c_free bb))
    (if (!= dd 0) (c_free dd))
    (return ret)))

;; Rebuild one delta into a fresh block and publish it, freeing the block either way.
(def- delta-rebuild ((env i64) (bb i64) (bl i64) (dd i64) (dl i64) (cap i64) (check i64)) -> i64
  (let ((out c-ptr (c_malloc cap)))
    (if (= out 0) (return 0))
    (local-buf olw 8)
    (let ((rc i64 (call-leaf delta-call olw bb bl dd dl out cap check)) (ret i64 0))
      (if (= rc 0)
        (let ((ol i64 (load-u64 olw 0)))
          (if (<= ol cap) (set! ret (j_copy_out env out ol 4194304 0 0)))))
      (c_free out)
      (return ret))))

;; The rebuild call itself, with its stack out word first.
(def- delta-call ((olw (slice u8 mut) :borrowed) (bb i64) (bl i64) (dd i64) (dl i64)
                   (out i64) (cap i64) (check i64)) -> i64
  (return (call-leaf as-i32 (bc_rebuild bb bl dd dl out cap olw check))))

(def Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp
  ((env c-ptr) (cls c-ptr) (bb c-ptr) (dd c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf apply-delta env bb dd 1)))
(def Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdpUnverified
  ((env c-ptr) (cls c-ptr) (bb c-ptr) (dd c-ptr)) -> c-ptr (attrs (visibility default))
  (return (call-leaf apply-delta env bb dd 0)))

(def Java_com_alien_touch_AlienJniBridge_nativeTapeStart
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (!= st 0) (return st))
      (if (= app 0) (return 0))
      (return (call-leaf tape-start-run app (bit-and hh 4294967295))))))

;; Allocate (or reuse) the dev-tape record, then checkpoint the app into it.
(def- tape-start-run ((app i64) (idx i64)) -> i64
  (b_put_recording idx 0)
  (let ((tt i64 (b_tape idx)))
    (if (= tt 0) (return (call-leaf tape-start-alloc app idx)))
    (return (call-leaf tape-start-init app idx tt))))

;; Allocate a fresh dev-tape record and checkpoint into it.
(def- tape-start-alloc ((app i64) (idx i64)) -> i64
  (let ((nt c-ptr (c_malloc (sizeof AmJniDevTape))))
    (if (= nt 0) (progn (b_release idx) (return -7)))
    (b_put_tape idx nt)
    (return (call-leaf tape-start-init app idx nt))))

;; Zero, init, and checkpoint a dev-tape record.
(def- tape-start-init ((app i64) (idx i64) (tt i64)) -> i64
  (c_memset tt 0 (sizeof AmJniDevTape))
  (tape_init tt)
  (let ((rc i64 (call-leaf as-i32 (tape_checkpoint tt app))))
    (if (!= rc 0) (tape_init tt))
    (b_put_recording idx (if (= rc 0) 1 0))
    (b_release idx)
    (return rc)))

(def Java_com_alien_touch_AlienJniBridge_nativeTapeStop
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (!= st 0) (return st))
      (if (= app 0) (return 0))
    (let ((idx i64 (bit-and hh 4294967295)))
      (b_put_recording idx 0)
      (let ((tt i64 (b_tape idx)))
        (if (!= tt 0)
          (ptr-put-u32! (ptr-cast (call-leaf as-ptr (+ (+ tt (sizeof AmDevTape)) (offsetof AmJniPendingTurn pending_len)))
                                  (ptr u32 mut)) 0 0)))
      (b_release idx)
      (return 0)))))

(def Java_com_alien_touch_AlienJniBridge_nativeTapeCount
  ((env c-ptr) (cls c-ptr) (hh i64)) -> i32 (attrs (visibility default))
  (let ((app i64 0))
    (let ((st i64 (b_acquire hh 0 (slot-addr app))))
      (if (!= st 0) (return st))
      (if (= app 0) (return 0))
    (let ((idx i64 (bit-and hh 4294967295)))
      (let ((tt i64 (b_tape idx)))
        (let ((rc i64 (if (= tt 0) 0
                        (call-leaf as-i32
                          (ptr-load-u32 (ptr-cast (call-leaf as-ptr (+ tt (offsetof AmDevTape turn_count)))
                                                  (ptr u32 mut)) 0)))))
          (b_release idx)
          (return rc)))))))
