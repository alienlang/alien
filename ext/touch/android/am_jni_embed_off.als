;;; ext/touch/android/am_jni_embed_off.als -- No embedded AOT: fallback vtable and alias are null.
;;; CMake links one of the am_jni_embed_* modules: off (no AOT src), on (embedded, null alias),
;;; on_demo (embedded, alias "demo"), or a generated on_gen for any other alias. Compile with --alien-s --hidden -O2 --verify-ir.
(def am_jni_b_embed_vt () -> i64 (return 0))
(def am_jni_b_embed_alias () -> i64 (return 0))
;; Variant marker the SDK requires in a prebuilt object, so an embed toggle can't reuse a twin.
(def am_jni_variant_embed_off () -> i64 (return 0))
