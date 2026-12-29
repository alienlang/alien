;;; ext/touch/android/am_jni_mode_aot.als -- AOT-only build-mode flag and dev-only stubs.
;;; nativeIsReleaseBuild is false (AOT_ONLY alone does not define RELEASE, matching the C
;;; bridge); am_jni_b_tape_record is an unreachable stub (no tape exists without the dev
;;; module, and AOT-only links no recorder). The dev twin forwards to the real recorder;
;;; the release twin answers 1. CMake links exactly one of the three.
;;; Compile with --alien-s --hidden -O2 --verify-ir.
(def am_jni_b_is_release () -> i64 (return 0))
(def am_jni_b_tape_record ((tape i64) (ev i64) (nn i64)) -> i64 (return -1))
;; Variant marker the SDK requires in a prebuilt object, so a mode toggle can't reuse a twin.
(def am_jni_variant_mode_aot () -> i64 (return 0))
