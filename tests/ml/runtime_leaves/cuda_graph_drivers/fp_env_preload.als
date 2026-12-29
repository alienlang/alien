;;; A library to preload into a program on x86-64 Linux. Its initializer rounds down in both FP units, and lets SSE flush
;;; subnormal results and inputs to zero (FTZ, DAZ) and trap on an invalid operation. m14_gap4_cpu_bf16_prefill_test.aln
;;; links it with -Wl,-init and then proves each of the four settings inside the runtime daemon.

(extern-leaf set_round "fesetround" ((mode i64)) -> i64)
(extern-leaf get_env "fegetenv" ((env (slice u8 mut) :borrowed)) -> i64)
(extern-leaf set_env "fesetenv" ((env (slice u8 mut) :borrowed)) -> i64)

;; fenv_t of glibc: 32 bytes, the last four of which are MXCSR.
(static-buf env 32 :align 16)

;; 0x400 is FE_DOWNWARD. In MXCSR, 0x8000 is FTZ, 0x40 is DAZ, and 0x80 masks the trap.
(def fp_env_preload () -> i64
  (call-leaf set_round 0x400)
  (call-leaf get_env env)
  (put-u32! env 28 (bit-and (bit-or (load-u32 env 28) 0x8040) 0xffffff7f))
  (return (call-leaf set_env env)))
