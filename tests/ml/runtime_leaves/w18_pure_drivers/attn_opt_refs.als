;;; Reference optimizer steps for attn_opt_driver.aln and attn_opt_runtime.aln: one IEEE-754 rounding per operation, never
;;; fused, and written from the formulas instead of the leaves. Gradients are F32, BF16 or F16 (kinds 0 to 2).

;; F32 value of the IEEE half with the bits h. A NaN keeps its payload and becomes quiet.
(def attn_ref_f16 ((h i64)) -> f32
  (let ((s i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 31)) (m i64 (bit-and h 1023)) (up i64 0))
    (if (= e 31)
      (return (bits->f32 (bit-or s (if (= m 0) 0x7f800000 (bit-or 0x7fc00000 (shl m 13)))))))
    (if (!= e 0) (return (bits->f32 (bit-or s (bit-or (shl (+ e 112) 23) (shl m 13))))))
    (if (= m 0) (return (bits->f32 s)))
    (while (= (bit-and m 1024) 0)
      (set! m (shl m 1))
      (set! up (+ up 1)))
    (return (bits->f32 (bit-or s (bit-or (shl (- 113 up) 23) (shl (bit-and m 1023) 13)))))))

;; Element i of the gradient g.
(def- grad ((g (slice u8)) (kind i64) (i i64)) -> f32
  (if (= kind 0) (return (bits->f32 (load-u32 g (shl i 2)))))
  (if (= kind 1) (return (bits->f32 (shl (load-u16 g (shl i 1)) 16))))
  (return (call-leaf attn_ref_f16 (load-u16 g (shl i 1)))))

;; Double i of the 80-byte configuration: 0 rate, 1 and 2 betas, 3 epsilon, 4 weight decay.
(def- cfg-f64 ((c (slice u8)) (i i64)) -> f64 (return (bits->f64 (load-u64 c (shl i 3)))))

;; Element i of the gradient after scaling and weight decay.
(def- grad-eff ((w (slice f32 mut)) (g (slice u8)) (c (slice u8)) (kind i64) (scaled i64) (inv f32) (i i64)) -> f32
  (let ((v f32 (call-leaf grad g kind i)) (wd f64 (call-leaf cfg-f64 c 4)))
    (if (= scaled 1) (set! v (f32* v inv)))
    (if (= (f64-ne wd 0.0) 1) (set! v (f32+ v (f32* (f64->f32 wd) (load-f32 w i)))))
    (return v)))

;; Adds the 32 lanes at tmp in five folding steps, with the 32 floats behind them as scratch.
(def- fold-lanes ((tmp (slice f32 mut))) -> f32
  (let ((k i64 16) (i i64 0))
    (while (>= k 1)
      (set! i 0)
      (while (< i 32) (put-f32! tmp (+ i 32) (f32+ (load-f32 tmp i) (load-f32 tmp (bit-xor i k)))) (set! i (+ i 1)))
      (set! i 0)
      (while (< i 32) (put-f32! tmp i (load-f32 tmp (+ i 32))) (set! i (+ i 1)))
      (set! k (shr k 1)))
    (return (load-f32 tmp 0))))

;; Rowwise Adagrad on w with the row sums s. The configuration c gives the shape too; tmp is scratch for 64 floats.
(def attn_ref_adagrad ((w (slice f32 mut)) (g (slice u8)) (s (slice f32 mut)) (c (slice u8)) (tmp (slice f32 mut))
                       (kind i64) (scaled i64) (inv f32)) -> i64
  (let ((rows i64 (load-u64 c 48)) (cols i64 (load-u64 c 56)) (r i64 0) (d i64 0) (at i64 0) (sum f32 0.0) (step f32 0.0))
    (while (< r rows)
      (set! d 0)
      (while (< d 32) (put-f32! tmp d 0.0) (set! d (+ d 1)))
      (set! d 0)
      (while (< d cols)
        (set! step (call-leaf grad-eff w g c kind scaled inv (+ (* r cols) d)))
        (put-f32! tmp (bit-and d 31) (f32+ (load-f32 tmp (bit-and d 31)) (f32* step step)))
        (set! d (+ d 1)))
      (set! sum (f32+ (load-f32 s r) (f32/ (call-leaf fold-lanes tmp) (i64->f32 cols))))
      (set! step (f32/ (f64->f32 (call-leaf cfg-f64 c 0)) (f32+ (f32-sqrt sum) (f64->f32 (call-leaf cfg-f64 c 3)))))
      (set! d 0)
      (while (< d cols)
        (set! at (+ (* r cols) d))
        (put-f32! w at (f32- (load-f32 w at) (f32* (call-leaf grad-eff w g c kind scaled inv at) step)))
        (set! d (+ d 1)))
      (put-f32! s r sum)
      (set! r (+ r 1)))
    (return 0)))

;; x to the power n by repeated products.
(def- power ((x f64) (n i64)) -> f64
  (let ((y f64 1.0) (i i64 0))
    (while (< i n) (set! y (f64* y x)) (set! i (+ i 1)))
    (return y)))

;; AdamW step number n on p with the moments m and v, every gradient times inv.
(def attn_ref_adamw ((p (slice f32 mut)) (g (slice u8)) (m (slice f32 mut)) (v (slice f32 mut)) (c (slice u8)) (kind i64) (n i64)
                     (inv f32)) -> i64
  (let* ((lr f64 (call-leaf cfg-f64 c 0)) (b1 f64 (call-leaf cfg-f64 c 1)) (b2 f64 (call-leaf cfg-f64 c 2))
         (rate f32 (f64->f32 (f64/ lr (f64- 1.0 (call-leaf power b1 n)))))
         (root f32 (f64->f32 (f64-sqrt (f64- 1.0 (call-leaf power b2 n)))))
         (decay f32 (f64->f32 (f64- 1.0 (f64* lr (call-leaf cfg-f64 c 4)))))
         (eps f32 (f64->f32 (call-leaf cfg-f64 c 3))) (i i64 0) (x f32 0.0) (mi f32 0.0) (vi f32 0.0))
    (while (< i (len p))
      (set! x (f32* (call-leaf grad g kind i) inv))
      (set! mi (f32+ (f32* (f64->f32 b1) (load-f32 m i)) (f32* (f64->f32 (f64- 1.0 b1)) x)))
      (set! vi (f32+ (f32* (f64->f32 b2) (load-f32 v i)) (f32* (f64->f32 (f64- 1.0 b2)) (f32* x x))))
      (put-f32! p i (f32- (f32* (load-f32 p i) decay)
                          (f32* rate (f32/ mi (f32+ (f32/ (f32-sqrt vi) root) eps)))))
      (put-f32! m i mi)
      (put-f32! v i vi)
      (set! i (+ i 1)))
    (return 0)))
