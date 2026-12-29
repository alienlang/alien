;;; Real floating-point instructions for the integer-only AArch64 ELF detector.

;; A valid floating-point leaf must be rejected by the separate OS image policy.
(def neg_add_fp ((a f64) (b f64)) -> f64
  (return (f64+ a b)))
