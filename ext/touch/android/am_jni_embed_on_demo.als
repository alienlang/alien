;;; ext/touch/android/am_jni_embed_on_demo.als -- Embedded AOT vtable with alias "demo".
;;; Port of AM_JNI_EMBED with AM_ANDROID_EMBEDDED_AOT_NAME="demo". Link this module only with
;;; a generated AOT module whose registry alias is "demo". Compile with --alien-s --hidden
;;; --allow-static-mut -O2 --verify-ir and --allow-extern-object "am_aot_vtable:72:8:linker".
(static-data emb-demo (array u8 5) (100 101 109 111 0))
(const-ptr-table am_jni_emb_addrs ((link-addr am_aot_vtable) (static-addr emb-demo)))
(def am_jni_b_embed_vt () -> i64 (return (table-ref am_jni_emb_addrs 0)))
(def am_jni_b_embed_alias () -> i64 (return (table-ref am_jni_emb_addrs 1)))
;; Variant marker the SDK requires in a prebuilt object, so an embed toggle can't reuse a twin.
(def am_jni_variant_embed_on_demo () -> i64 (return 0))
