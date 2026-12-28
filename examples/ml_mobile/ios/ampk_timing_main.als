;;; iOS command-line entry. Link this leaf under the Mach-O _main alias.

(extern-leaf timing_runtime_init () -> i64)
(extern-leaf timing_runtime_shutdown () -> i64)
(extern-leaf ampk_apple_timing_host_run ((argc i64) (argv i64)) -> i64)

;; Initialize the Alien library before entering its C ABI and release it on exit.
(def ampk_apple_timing_main ((argc i64) (argv i64)) -> i64
  (if (!= (bit-and (call-leaf timing_runtime_init) 0xffffffff) 0) (return 2))
  (let ((rc i64 (call-leaf ampk_apple_timing_host_run (bit-and argc 0xffffffff) argv)))
    (call-leaf timing_runtime_shutdown)
    (return rc)))
