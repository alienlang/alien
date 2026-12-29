;;; Native animation fenv probes. The caller supplies the operand, so the multiplication cannot fold at compile time.
(def am_t_anim_overflow_probe ((v f64)) -> f64
  (return (f64* v 256.0)))

;; The builder supplies libc's FE_OVERFLOW mask, not the CPU's status-register bit.
(def am_t_anim_fe_overflow () -> i32 (return @FE_OVERFLOW@))
