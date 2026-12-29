;;; Entry points of the ML runtime daemon that turn on traps for invalid operations, division by zero and overflow, so the
;;; kernel kills the daemon at the first one. The build renames the daemon's own main and makes one of these the program's main.
;;; feenableexcept is a function of glibc, and the FE_* masks differ between processors.

(extern-leaf daemon_main "r42_daemon_main" ((argc i32) (argv c-ptr)) -> i32)
(extern-leaf c_feenableexcept "feenableexcept" ((mask i32)) -> i32)

;; FE_INVALID 0x01, FE_DIVBYZERO 0x04 and FE_OVERFLOW 0x08.
(def trap_main_x86_64 ((argc i32) (argv c-ptr)) -> i32
  (let ((before i64 (call-leaf c_feenableexcept 0x0d)))
    (return (call-leaf daemon_main argc argv))))

;; FE_INVALID 0x01, FE_DIVBYZERO 0x02 and FE_OVERFLOW 0x04.
(def trap_main_aarch64 ((argc i32) (argv c-ptr)) -> i32
  (let ((before i64 (call-leaf c_feenableexcept 0x07)))
    (return (call-leaf daemon_main argc argv))))
