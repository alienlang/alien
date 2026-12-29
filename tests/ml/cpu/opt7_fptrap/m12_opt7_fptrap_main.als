;;; tests/ml/cpu/opt7_fptrap/m12_opt7_fptrap_main.als -- Pure Typed Alien-S entry wrapper that arms FE_INVALID
;;; before handing control to opt7_daemon_main (compiled from ext/ml/alien_ml_rt.c with -Dmain=opt7_daemon_main).
;;; The FE_INVALID bitmask is supplied by a companion module generated from <fenv.h> via c_macros.aln.

(extern-leaf c_feenableexcept "feenableexcept" ((mask i32)) -> i32)
(extern-leaf opt7_fe_invalid "opt7_fe_invalid" () -> i32)
(extern-leaf opt7_daemon_main "opt7_daemon_main" ((argc i32) (argv u64)) -> i32)

;; Arms FE_INVALID SIGFPE trapping (failing loudly with 125 if unavailable) and invokes opt7_daemon_main.
;; Linked as the process entry point via objcopy --redefine-sym opt7_entry=main (no C wrapper needed).
(def opt7_entry ((argc i32) (argv u64)) -> i32
  (let ((mask i32 (call-leaf opt7_fe_invalid)))
    (if (<= mask 0)
      (return 124))
    (let ((prev i32 (call-leaf c_feenableexcept mask)))
      (if (< prev 0)
        (return 125))
      (return (call-leaf opt7_daemon_main argc argv)))))
