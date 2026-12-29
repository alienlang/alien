;;; tests/multi_target/ffi/ffi_b_drivers/fa_a64_yield.als -- Freestanding Linux AArch64 sched_yield (SYS_sched_yield = 124).

(def sched_yield () -> i64
  (return (linux-syscall 124)))
