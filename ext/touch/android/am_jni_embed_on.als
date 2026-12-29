;;; ext/touch/android/am_jni_embed_on.als -- Embedded AOT vtable with a null alias.
;;; Port of AM_JNI_EMBED = &AM_ANDROID_EMBEDDED_AOT_SYMBOL with AM_ANDROID_EMBEDDED_AOT_NAME
;;; unset. The vtable symbol comes from the generated AOT C module (ALIEN_TOUCH_AOT_SRC);
;;; link this module only then. Compile with --alien-s --hidden -O2 --verify-ir and
;;; --allow-extern-object "am_aot_vtable:72:8:linker".
(const-ptr-table am_jni_emb_addrs ((link-addr am_aot_vtable)))
(def am_jni_b_embed_vt () -> i64 (return (table-ref am_jni_emb_addrs 0)))
(def am_jni_b_embed_alias () -> i64 (return 0))
;; Variant marker the SDK requires in a prebuilt object, so an embed toggle can't reuse a twin.
(def am_jni_variant_embed_on () -> i64 (return 0))
