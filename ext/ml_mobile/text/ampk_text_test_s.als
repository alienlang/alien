;;; Direct test entry points; only build_text.aln --test-leaves includes them.

;; The same for up to 64 scores with any differences. One that is not finite makes the sum of zero products NaN.
(def- exp_tile ((sa i64) (m f32) (n i64)) -> i64
  (let ((low f32 0.0) (top f32 0.0) (bad f32 0.0) (k i64 0))
    (while (< k n)
      (let-mv ((s (ptr f32 mut)) (_s (ptr f32 mut))) (call-leaf act_ptrs (+ sa (shl k 2)) 0)
        (let ((x f32 (f32- (load-f32 s 0) m)))
          (set! low (f32-min x low))
          (set! top (f32-max x top))
          (set! bad (f32+ bad (f32* x 0.0)))))
      (set! k (+ k 1)))
    (return (call-leaf exp_row sa m n (bit-and (f32-ge (f32+ low bad) -103.0) (f32-le top 44.0))))))

;; Replace n scores by exp(score - m) in tiles of 64, so that an extreme one only slows its tile.
(def ampk_expdiff_row_f32 ((sc (ptr f32 mut)) (m f32) (n i64)) -> i64
  (let ((sa i64 (ptr-addr sc)))
    (while (> n 0)
      (call-leaf exp_tile sa m (if (< n 64) n 64))
      (set! sa (+ sa 256))
      (set! n (- n 64)))
    (return 0)))
