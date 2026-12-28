;;; AArch64 register half of the FP-environment bracket (ALIEN-ML-MOBILE-DESIGN.md, Section 5.1).
;;; Each pair is an ampk_fenv_saved: FPCR, then FPSR. C declares these entries void and ignores the result word.

;; Set FPCR to control and FPSR to status, or keep FPSR if keep is 1, and return the pair they replaced. fp-env-enter!
;; reads both and clears the FPCR bits in 0x07c8bf07 if any is set, so compare what that left, not what it read.
;; fp-env-leave! writes FPCR only if the third word is nonzero. Skip it when both registers already match.
(def- exchange ((control i64) (status i64) (keep i64)) -> (values i64 i64)
  (local-buf save 24)
  (fp-env-enter! save)
  (let* ((c i64 (load-u64 save 0)) (s i64 (load-u64 save 8))
         (want i64 (if (= keep 1) s status))
         (change i64 (bit-xor (bit-and c (bit-not 130596615)) control)))
    (if (!= (bit-or change (bit-xor s want)) 0)
      (progn
        (put-u64! save 0 control)
        (put-u64! save 8 want)
        (put-u64! save 16 change)
        (fp-env-leave! save)))
    (return (values c s))))

;; Save the caller's pair and set FPCR to zero. Only the legacy vector length and stride bits, 0x00370000, need a write
;; after the one in fp-env-enter!.
(def ampk_fenv_enter ((saved (ptr u64 mut))) -> i64
  (let-mv ((control i64) (status i64)) (call-leaf exchange 0 0 1)
    (ptr-put-u64! saved 0 control)
    (ptr-put-u64! saved 1 status)
    (return control)))

;; Put back the pair that enter saved, whatever the bracketed code left in the registers.
(def ampk_fenv_leave ((saved (ptr u64))) -> i64
  (let-mv ((control i64) (status i64)) (call-leaf exchange (ptr-load-u64 saved 0) (ptr-load-u64 saved 1) 0)
    (return control)))

;; Report the live pair. For tests only: unless FPCR is zero, this briefly clears it and then puts it back, so a signal
;; handler must not call it. The live FPCR must be legal, or the write back traps.
(def ampk_fenv_read ((control (ptr u64 mut)) (status (ptr u64 mut))) -> i64
  (let-mv ((c i64) (s i64)) (call-leaf exchange 0 0 1)
    (ptr-put-u64! control 0 c)
    (ptr-put-u64! status 0 s)
    (let-mv ((c1 i64) (s1 i64)) (call-leaf exchange c s 0)
      (return c1))))
