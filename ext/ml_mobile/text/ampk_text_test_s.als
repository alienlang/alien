;;; Direct test entry points; only build_text.aln --test-leaves includes them.

;; Decode a 64-byte operation record into an ampk_op_rec. The views, the integers and f0 move up by one
;; word. Every word goes through an f32 lane, which keeps its bits. Production encoders decode in
;; ampk_enc_op, beside the spans, so this scalar form serves the direct tests.
(def ampk_decode_op_rec ((o (ptr f32)) (r (ptr f32 mut))) -> usize
  (let ((head i64 (f32->bits (load-f32 o 0))) (i i64 2))
    (put-f32! r 0 (bits->f32 (bit-and head 0xffff)))
    (put-f32! r 1 (bits->f32 (shr head 16)))
    (put-f32! r 2 (bits->f32 (bit-and (f32->bits (load-f32 o 1)) 255)))
    (while (< i 15)
      (put-f32! r (+ i 1) (load-f32 o i))
      (set! i (+ i 1)))
    (return 0)))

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
