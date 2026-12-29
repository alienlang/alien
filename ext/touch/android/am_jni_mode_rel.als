;;; ext/touch/android/am_jni_mode_rel.als -- Release build-mode flag and dev-only stubs.
;;; nativeIsReleaseBuild is true; am_jni_b_tape_record is an unreachable stub (the tape
;;; pointer is always null in release). The dev twin answers 0 and forwards to the real
;;; recorder. CMake links exactly one of the three.
;;; Compile with --alien-s --hidden -O2 --verify-ir.
(def am_jni_b_is_release () -> i64 (return 1))
(def am_jni_b_tape_record ((tape i64) (ev i64) (nn i64)) -> i64 (return -1))
;; Variant marker the SDK requires in a prebuilt object, so a mode toggle can't reuse a twin.
(def am_jni_variant_mode_rel () -> i64 (return 0))
