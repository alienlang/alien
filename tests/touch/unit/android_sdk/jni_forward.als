;;; Two audited JNI entry interposers. Other entries use the SDK object directly.
(extern-leaf sdk_profile_role () -> i64)
(extern-leaf sdk_profile_reject ((fn i64) (op i64) (arg i64)) -> i64)
(extern-leaf sdk_profile_reply () -> i64)
(extern-leaf sdk_real_role ((env i64) (cls i64) (role i64)) -> i64)
(extern-leaf sdk_real_scalar ((env i64) (cls i64) (fn i64) (op i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64)

;; Pass opaque JNI handles through unchanged; only the low word is a jint.
(def Java_com_alien_touch_sdk_TextMeasureCache_chromeRoleId ((env i64) (cls i64) (role i64)) -> i64
  (call-leaf sdk_profile_role)
  (return (call-leaf sdk_real_role env cls role)))

;; Reject exactly the chosen scalar call, otherwise delegate to the shipped JNI adapter.
(def Java_com_alien_touch_sdk_TextMeasureCache_scalarOp ((env i64) (cls i64) (fn i64) (op i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64)) -> i64
  (if (!= (call-leaf sdk_profile_reject (bit-and fn 0xFFFFFFFF) op a2) 0)
    (return (call-leaf sdk_profile_reply)))
  (return (call-leaf sdk_real_scalar env cls fn op a1 a2 a3 a4)))
