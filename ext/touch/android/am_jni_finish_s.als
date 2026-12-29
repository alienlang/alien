;;; ext/touch/android/am_jni_finish_s.als -- Staged-turn publication of the Touch Android bridge.
;;;
;;; This module ports finish_staged_core of the retired C bridge. Keeping it apart from the
;;; JNI table gives the stack metadata and the receipt buffer separate verifier boundaries:
;;; neither leaf has to carry the environment and envelope through both stack objects.
;;; Compile joined with am_layouts.als, --allow-extern-c -O2 --verify-ir.

(extern-c j_pending "am_jni_b_pending" ((env i64)) -> i64)
(extern-c j_arr_len "am_jni_b_arr_len" ((env i64) (arr i64)) -> i64)
(extern-c j_set_longs "am_jni_b_set_longs" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c j_receipts "am_jni_b_write_receipts" ((env i64) (out_r i64) (pp i64)) -> i64)
(extern-c j_copy_out "am_jni_b_copy_out" ((env i64) (src i64) (ln i64) (maxb i64) (buf i64) (ol i64)) -> i64)
(extern-c j_throw_staged "am_jni_b_throw_staged" ((env i64) (ek i64)) -> i64)
(extern-c s_check_len "am_jni_s_check_len" ((mm i64) (aa i64) (bb i64) (cc i64)) -> i64)
(extern-c s_check_args "am_jni_s_check_args" ((mm i64) (aa i64) (bb i64) (cc i64) (dd i64)) -> i64)
(extern-c s_pack_meta "am_jni_s_pack_staged_meta"
  ((meta c-ptr) (mlen i64) (envb i64) (elen i64) (rc i64) (epochs i64)) -> i64)
(extern-c app_abort "am_app_abort" ((aa i64) (tok i64) (rr i64)) -> i32)
(extern-c app_view "am_app_committed_view_epoch" ((aa i64)) -> u32)
(extern-c app_code "am_app_committed_code_epoch" ((aa i64)) -> u32)

;; i64 address as an opaque pointer; mask a 32-bit unsigned result.
(def- as-ptr ((vv i64)) -> c-ptr (return vv))
(def- as-u32 ((vv i64)) -> i64 (return (bit-and vv 4294967295)))

;; Finish one staged turn: pack metadata (even on ordinary errors), receipts, and payload,
;; aborting and throwing IllegalArgumentException/OutOfMemoryError on publication failure.
;; pp/mm are the patch/measure envelopes (or 0 when no core call ran); op is the optional
;; reuse payload; into selects the 10-word Into metadata. Returns a fresh byte[] or 0.
(def am_jni_b_finish_staged ((env i64) (app i64) (rc i64) (pp i64) (mm i64) (om i64) (orr i64)
                              (op i64) (into i64)) -> i64
  ;; Metadata lives on the stack like the C array. A pending token therefore always
  ;; reaches publication or the abort/throw path, even when the heap is exhausted.
  (local-buf meta 80)
  (return (call-leaf finish-pack meta env app (if (= rc 2) pp mm) om orr op rc into)))

;; Pack stack metadata for one staged turn, then publish it.
(def- finish-pack ((meta (slice u8 mut) :borrowed) (env i64) (app i64) (ep i64) (om i64)
                    (orr i64) (op i64) (rc i64) (into i64)) -> i64
  (let ((st i64 (s_pack_meta meta 80 ep
                             (if (= rc 2) (sizeof AmPatchEnvelope) (sizeof AmMeasureEnvelope))
                             rc (call-leaf staged-epochs app rc))))
    (let ((mok i64 (call-leaf publish-meta meta env om (bit-or st (shl into 4)))))
      (if (< mok 0) (return 0))
      (return (call-leaf finish-tail env app ep orr op (bit-or rc (bit-or (shl st 4) (shl mok 8))))))))

;; Publish packed stack metadata. Returns mok, or -1 when the turn ends here.
(def- publish-meta ((meta (slice u8 mut) :borrowed) (env i64) (om i64) (state i64)) -> i64
  (let ((st i64 (bit-and state 15)))
    (if (and (= st 0) (!= (j_pending env) 0)) (return -1))
    (let ((nn i64 (s_check_len 5 (j_arr_len env om) (shr state 4) st)))
      (if (!= nn 0) (j_set_longs env om 0 nn meta))
      (if (= st 0) (return -1))
      (return (if (and (!= nn 0) (= (j_pending env) 0)) 1 0)))))

;; Receipts for a patch turn, once metadata has been published.
(def- finish-tail ((env i64) (app i64) (ep i64) (orr i64) (op i64) (state i64)) -> i64
  (let ((rc i64 (bit-and state 15)) (mok i64 (bit-and (shr state 8) 1)))
    (let ((rok i64 (if (and (= mok 1) (or (!= rc 2) (= (j_receipts env orr ep) 1))) 1 0)))
      (return (call-leaf finish-payload env app ep op (bit-or state (shl rok 12)))))))

;; Payload or the abort/throw failure path, once receipts have been published. The
;; layouts put the token, payload and length at the same offsets.
(def- finish-payload ((env i64) (app i64) (ep i64) (op i64) (state i64)) -> i64
  (let ((ek i64 (s_check_args 5 (bit-and state 15) (bit-and (shr state 4) 15)
                              (bit-and (shr state 8) 1) (bit-and (shr state 12) 1))))
    (if (= ek 0)
      (let ((out i64 (j_copy_out env (call-leaf env-word ep (offsetof AmPatchEnvelope patch_bytes)) (call-leaf env-u32 ep (offsetof AmPatchEnvelope patch_len)) 4194304 op 0)))
        (if (!= out 0) (return (if (= out op) 0 out)))))
    (app_abort app (call-leaf env-word ep (offsetof AmPatchEnvelope pending_token)) 1)
    (j_throw_staged env ek)
    (return 0)))

;; One pointer word and one u32 of an envelope.
(def- env-word ((pp i64) (off i64)) -> i64
  (return (ptr-load-u64 (ptr-cast (call-leaf as-ptr pp) (ptr u64)) (shr off 3))))
(def- env-u32 ((pp i64) (off i64)) -> i64
  (return (ptr-load-u32 (ptr-cast (call-leaf as-ptr pp) (ptr u32)) (shr off 2))))

;; Committed view/code epochs for a pending turn, or 0 without an app or a pending status.
(def- staged-epochs ((app i64) (rc i64)) -> i64
  (if (or (= app 0) (and (!= rc 1) (!= rc 2))) (return 0))
  (return (bit-or (call-leaf as-u32 (app_view app)) (shl (call-leaf as-u32 (app_code app)) 32))))
