;;; Freestanding QEMU entry, joined only for the AArch64 probe check. No cross libc is needed.
(def am_t_anim_probe_a64_entry () -> i64
  (if (!= (call-leaf am_t_anim_fe_overflow) 4) (return (linux-syscall 93 1)))
  (if (or (= (f64-eq (call-leaf am_t_anim_overflow_probe 1.5) 384.0) 0)
          (= (f64-eq (call-leaf am_t_anim_overflow_probe -3.0) -768.0) 0))
    (return (linux-syscall 93 2)))
  (return (linux-syscall 93 (if (= (f64-lt 1.7976931348623157e308 (call-leaf am_t_anim_overflow_probe 1.7976931348623157e308)) 1) 0 3))))
