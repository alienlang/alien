;;; x86-64 register half of the FP-environment bracket (ALIEN-ML-MOBILE-DESIGN.md, Section 5.1).
;;; Each pair is an ampk_fenv_saved: MXCSR, then zero. C declares these entries void and ignores the result word.

;; Return the live MXCSR word. The primitive also loads 0x1f80 when the control bits differ from it. Read back only the
;; 4 bytes that stmxcsr stored: an 8-byte load also covers the store beside them, and stalls until both reach the cache.
(def- capture () -> i64
  (local-buf save 24)
  (fp-env-enter! save)
  (return (load-u32 save 0)))

;; Write MXCSR. The primitive traps on a bit outside the CPU's mask, where ldmxcsr alone would fault. It reads that mask
;; with FXSAVE64, about 30 ns, only when the word has DAZ set.
(def- restore ((control i64)) -> i64
  (local-buf save 24)
  (put-u64! save 0 control)
  (fp-env-leave! save)
  (return 0))

;; Save the caller's word and set MXCSR to 0x1f80. capture has done that already, except for default controls with
;; sticky flags, which it leaves alone.
(def ampk_fenv_enter ((saved (ptr u64 mut))) -> i64
  (let ((control i64 (call-leaf capture)))
    (ptr-put-u64! saved 0 control)
    (ptr-put-u64! saved 1 0)
    (if (and (= (bit-and control 65472) 8064) (!= control 8064)) (return (call-leaf restore 8064)))
    (return 0)))

;; Put back the word that enter saved, whatever the bracketed code left in the register. Write it even if it is live
;; already: on AMD Zen 4, reading MXCSR to find that out costs more than the write.
(def ampk_fenv_leave ((saved (ptr u64))) -> i64
  (return (call-leaf restore (ptr-load-u64 saved 0))))

;; Report the live word. For tests only: with other than default controls this briefly loads 0x1f80 and then puts the
;; word back, so a signal handler must not call it. The live word must be legal, or the write back traps.
(def ampk_fenv_read ((control (ptr u64 mut)) (status (ptr u64 mut))) -> i64
  (let ((c i64 (call-leaf capture)))
    (ptr-put-u64! control 0 c)
    (ptr-put-u64! status 0 0)
    (return (call-leaf restore c))))
