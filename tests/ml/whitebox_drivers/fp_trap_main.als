;;; Entry point of an ML daemon that dies of SIGFPE at the first invalid operation, overflow or division by zero. The daemon's
;;; own main is called daemon_main there, and the linker calls trap_main the program's main: see trap_daemon.aln.

(extern-leaf c_clear "feclearexcept" ((flags i64)) -> i64)
(extern-leaf c_raised "fetestexcept" ((flags i64)) -> i64)
(extern-leaf c_enable "feenableexcept" ((flags i64)) -> i64)
(extern-leaf daemon "daemon_main" ((argc i64) (argv i64)) -> i64)

;; The floats 0, 1, 3, 0.5 and FLT_MAX.
(const-table floats (array u32 5) (0 0x3f800000 0x40400000 0x3f000000 0x7f7fffff))

;; The C library's flags for what the division of float i by float k raises. They differ between processors. No quotient here has
;; the bits 1, but the compiler cannot know that, so it has to divide.
(def- flags_of ((i i64) (k i64)) -> i64
  (call-leaf c_clear -1)
  (if (= (f32->bits (f32/ (bits->f32 (table-ref floats i)) (bits->f32 (table-ref floats k)))) 1) (return 0))
  (return (bit-and 0xffffffff (call-leaf c_raised -1))))

;; 0 / 0 is invalid, 1 / 0 divides by zero, and FLT_MAX / 0.5 overflows, which is also inexact, as 1 / 3 is. Status 126 when a flag
;; is missing or the C library cannot turn the traps on.
(def trap_main ((argc i64) (argv i64)) -> i64
  (let* ((invalid i64 (call-leaf flags_of 0 0))
         (by_zero i64 (call-leaf flags_of 1 0))
         (inexact i64 (call-leaf flags_of 1 2))
         (overflow i64 (bit-and (call-leaf flags_of 4 3) (bit-xor inexact -1))))
    (if (or (= invalid 0) (= by_zero 0) (= inexact 0) (= overflow 0))
      (return 126))
    (call-leaf c_clear -1)
    (if (= (bit-and 0xffffffff (call-leaf c_enable (bit-or (bit-or invalid by_zero) overflow))) 0xffffffff) (return 126))
    (return (call-leaf daemon argc argv))))
