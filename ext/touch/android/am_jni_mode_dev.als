;;; ext/touch/android/am_jni_mode_dev.als -- Dev build-mode flag and dev-only forwarders.
;;; nativeIsReleaseBuild is false; am_jni_b_tape_record forwards to the real dev-tape recorder
;;; (linked from am_reload_s.o in dev builds). The release twin answers 1 and stubs the
;;; recorder (unreachable there: the tape pointer is always null). CMake links exactly one of the three.
;;; Compile with --alien-s --hidden --allow-extern-c -O2 --verify-ir.
(extern-c dev_tape_record "am_dev_tape_record" ((tape i64) (ev i64) (nn i64)) -> i64)
(def am_jni_b_is_release () -> i64 (return 0))
(def am_jni_b_tape_record ((tape i64) (ev i64) (nn i64)) -> i64
  (return (dev_tape_record tape ev nn)))
;; Variant marker the SDK requires in a prebuilt object, so a mode toggle can't reuse a twin.
(def am_jni_variant_mode_dev () -> i64 (return 0))
