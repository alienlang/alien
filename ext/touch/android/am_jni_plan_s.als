;;; ext/touch/android/am_jni_plan_s.als -- Offline protocol-plan export of the Touch bridge.
;;;
;;; Function-by-function port of Java_com_alien_touch_AmProtocol_plan of am_jni_bridge.c (at
;;; 46c344637e). It lives alone so leaf-only harnesses link the plan without any AmApp
;;; runtime (the old AM_JNI_PROTOCOL_ONLY translation unit). Full builds link this too.
;;; This module owns no static storage. Compile with --allow-extern-c -O2 --verify-ir.
(extern-c s_protocol "am_jni_s_protocol"
  ((op i64) (kind i64) (aa i64) (bb i64) (cc i64) (dd i64) (ee i64)) -> i64)

;; Sign-extend a 32-bit C/JNI result.
(def- as-i32 ((vv i64)) -> i64 (return (sar (shl vv 32) 32)))

(def Java_com_alien_touch_AmProtocol_plan ((env c-ptr) (cls c-ptr) (op i32) (kind i32) (aa i64)
                                            (bb i64) (cc i64) (dd i64) (ee i64)) -> i32 (attrs (visibility default))
  (return (s_protocol (call-leaf as-i32 op) (call-leaf as-i32 kind) aa bb cc dd ee)))
