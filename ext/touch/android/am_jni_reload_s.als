;;; ext/touch/android/am_jni_reload_s.als -- Reload core calls of the Touch Android bridge.
;;;
;;; The hot-reload and tape-replay C calls take both envelopes in stack-spilled argument
;;; slots. Keeping those calls apart from the dev module lets its stack envelopes cross
;;; one declared C boundary in registers, which the IR verifier can follow.
;;; Compile joined with am_layouts.als, --allow-extern-c -O2 --verify-ir.

(extern-c app_hot "am_app_hot_reload" ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i32)
(extern-c app_hot_diff "am_app_hot_reload_diff"
  ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (pp i64) (mm i64)) -> i32)
(extern-c app_hot_live "am_app_hot_reload_live"
  ((aa i64) (bb i64) (nn i64) (vp i64) (vn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i32)
(extern-c tape_replay "am_dev_tape_replay_reload"
  ((aa i64) (tt i64) (bb i64) (nn i64) (ff i64) (pp i64) (mm i64) (rr i64)) -> i32)

;; Sign-extend a 32-bit result; mask reload flags to u32.
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))

;; One reload or replay core call. Kinds 3/4/5 forward the viewport; kind 6 replays
;; the tape at tt, whose staged turn the caller cleared first. Lens packs the bytecode
;; length and viewport length, or the replay length and flags, in its two halves.
(def am_jni_b_reload ((pp i64) (mm i64) (app i64) (tt i64) (kind i64) (scalar i64)
                       (bb i64) (vp i64) (lens i64)) -> i64
  (let ((ln i64 (bit-and lens 4294967295)) (vn i64 (shr lens 32)))
    (cond
      ((= kind 3) (return (call-leaf as-i32 (app_hot app bb ln vp vn pp mm))))
      ((= kind 4) (return (call-leaf as-i32 (app_hot_diff app bb ln vp vn pp mm))))
      ((= kind 5)
       (return (call-leaf as-i32 (app_hot_live app bb ln vp vn (bit-and scalar 4294967295) pp mm 0))))
      (t (return (call-leaf as-i32 (tape_replay app tt bb ln vn pp mm 0)))))))
