;;; ext/touch/android/am_jni_v2call_s.als -- Stack-spilled V2 core calls of the Touch Android bridge.
;;;
;;; AMBS feed and the anchored VarList update take stack out words in stack-spilled
;;; argument slots. Keeping those calls apart from the V2 module lets its stack buffers
;;; cross one declared C boundary in registers, which the IR verifier can follow.
;;; Compile joined with am_layouts.als, --allow-extern-c -O2 --verify-ir.

(extern-c ambs_feed "am_ambs_gate_feed_chunk"
  ((gg i64) (cc i64) (nn i64) (bp i64) (bl i64) (ee i64) (ss i64)) -> i32)
(extern-c vl_set "am_varlist_set_height_anchored"
  ((vv i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64) (dd i64) (ns i64)) -> i32)

;; Sign-extend a 32-bit result.
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))

;; Feed one copied chunk through an ensured gate.
(def am_jni_b_feed ((bp i64) (bl i64) (ep i64) (sq i64) (gg i64) (bb i64) (ln i64)) -> i64
  (return (call-leaf as-i32 (ambs_feed gg bb ln bp bl ep sq))))

;; Set one VarList height against an anchor.
(def am_jni_b_vl_set ((dd i64) (ns i64) (vv i64) (ii i64) (nh i64) (ai i64) (os i64) (vh i64)) -> i64
  (return (call-leaf as-i32 (vl_set vv ii nh ai os vh dd ns))))

(extern-c j_get_longs "am_jni_b_get_longs" ((env i64) (arr i64) (off i64) (nn i64) (buf c-ptr)) -> i64)
(extern-c j_write_pair "am_jni_b_write_pair" ((env i64) (out i64) (aa i64) (bb i64)) -> i64)
(extern-c s_sticky_op "am_jni_s_sticky_op"
  ((se i64) (slen i64) (ic c-ptr) (tc c-ptr) (hc c-ptr) (cm c-ptr)) -> i64)

;; Read every sticky section in 128-wide stack chunks, then solve and publish the
;; winning pair. The section table itself is the caller's stack or heap storage.
(def am_jni_b_sticky ((secs i64) (env i64) (ids i64) (tops i64) (heights i64) (sy i64)
                       (op i64) (nn i64)) -> i64
  (local-buf ic 1024)
  (local-buf tc 1024)
  (local-buf hc 1024)
  (local-buf cm 24)
  (put-u64! cm 16 (- 0 (shl 1 46)))
  (let ((ok i64 1) (bb i64 0) (sbytes i64 (* nn (sizeof AmPrimSection))))
    (while (and (= ok 1) (< bb nn))
      (let ((cnt i64 (if (< (- nn bb) 128) (- nn bb) 128)))
        (if (or (!= (j_get_longs env ids bb cnt ic) 0)
                (!= (j_get_longs env tops bb cnt tc) 0)
                (!= (j_get_longs env heights bb cnt hc) 0))
          (set! ok 0)
          (progn
            (put-u64! cm 0 bb)
            (put-u64! cm 8 cnt)
            (if (= (s_sticky_op secs sbytes ic tc hc cm) 0) (set! ok 0))))
        (set! bb (+ bb 128))))
    (if (= ok 0) (return -1))
    (local-buf sm 16)
    (put-u64! sm 0 nn)
    (put-u64! sm 8 sy)
    (if (= (s_sticky_op secs sbytes 0 0 0 sm) 0) (return 0))
    (return (if (= (j_write_pair env op (load-u64 sm 0) (load-u64 sm 8)) 1) 1 -1))))
