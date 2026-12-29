;;; Layout 2 of the AArch64 NEON tier: Q8_0 and Q4_0 rows interleaved eight at a time by 8 bytes (Sections 5.4 and 7.1).
;;; The DotProd tier has its own form in ampk_neon_sdot_s.als. Without SDOT it is cheaper to gather each row first.

;; One half of the eight rows against one activation row. A Q4_0 byte holds two signed nibbles, taken as 16 times their
;; value.
(def- half8_neon ((w i64) (s i64) (a i64) (n i64) (out (ptr f32 mut)) (q4 i64)) -> i64
  (let* ((zero v128 (v128-splat-f32 0.0)) (e v128 zero) (o v128 zero) (high v128 (v128-splat-u8 240))
         (i i64 0))
    (while (< i n)
      (let ((d0 v128 (v128-splat-i32 0)) (d1 v128 (v128-splat-i32 0)) (d2 v128 (v128-splat-i32 0)) (d3 v128 (v128-splat-i32 0)))
        (let ((wb (slice u8) (slice-from-addr w 96)))
          (let ((ab (slice u8) (slice-from-addr a 36)))
            (let ((sb (slice u8) (slice-from-addr s 8)))
              (let ((a0 v128 (load-v128 ab 4)) (a1 v128 (load-v128 ab 20)) (x0 v128 (load-v128 wb 0)) (x1 v128 (load-v128 wb 16))
                    (x2 v128 (load-v128 wb 64)) (x3 v128 (load-v128 wb 80)))
                (if (= q4 0)
                  (let ((yb (slice u8) (slice-from-addr (+ w 128) 96)))
                    (let ((y0 v128 (load-v128 yb 0)) (y1 v128 (load-v128 yb 16)) (y2 v128 (load-v128 yb 64))
                          (y3 v128 (load-v128 yb 80)))
                      (set! d0 (v128-sdot-pairs-i8->i32 d0 (v128-unpacklo-f64 x0 x2) a0))
                      (set! d1 (v128-sdot-pairs-i8->i32 d1 (v128-unpackhi-f64 x0 x2) a0))
                      (set! d2 (v128-sdot-pairs-i8->i32 d2 (v128-unpacklo-f64 x1 x3) a0))
                      (set! d3 (v128-sdot-pairs-i8->i32 d3 (v128-unpackhi-f64 x1 x3) a0))
                      (set! d0 (v128-sdot-pairs-i8->i32 d0 (v128-unpacklo-f64 y0 y2) a1))
                      (set! d1 (v128-sdot-pairs-i8->i32 d1 (v128-unpackhi-f64 y0 y2) a1))
                      (set! d2 (v128-sdot-pairs-i8->i32 d2 (v128-unpacklo-f64 y1 y3) a1))
                      (set! d3 (v128-sdot-pairs-i8->i32 d3 (v128-unpackhi-f64 y1 y3) a1)))
                    (set! w (+ w 256)))
                  (let ((y0 v128 (v128-u8x16-and x0 high)) (y1 v128 (v128-u8x16-and x1 high))
                        (y2 v128 (v128-u8x16-and x2 high)) (y3 v128 (v128-u8x16-and x3 high)))
                    (set! d0 (v128-sdot-pairs-i8->i32 d0 (v128-u8x16-shl (v128-unpacklo-f64 x0 x2) 4) a0))
                    (set! d1 (v128-sdot-pairs-i8->i32 d1 (v128-u8x16-shl (v128-unpackhi-f64 x0 x2) 4) a0))
                    (set! d2 (v128-sdot-pairs-i8->i32 d2 (v128-u8x16-shl (v128-unpacklo-f64 x1 x3) 4) a0))
                    (set! d3 (v128-sdot-pairs-i8->i32 d3 (v128-u8x16-shl (v128-unpackhi-f64 x1 x3) 4) a0))
                    (set! d0 (v128-sdot-pairs-i8->i32 d0 (v128-unpacklo-f64 y0 y2) a1))
                    (set! d1 (v128-sdot-pairs-i8->i32 d1 (v128-unpackhi-f64 y0 y2) a1))
                    (set! d2 (v128-sdot-pairs-i8->i32 d2 (v128-unpacklo-f64 y1 y3) a1))
                    (set! d3 (v128-sdot-pairs-i8->i32 d3 (v128-unpackhi-f64 y1 y3) a1))
                    (set! w (+ w 128))))
                (set! d0 (v128-i32x4-addp (v128-i32x4-addp d0 d1) (v128-i32x4-addp d2 d3)))
                (if (!= q4 0) (set! d0 (v128-i32x4-ashr d0 4)))
                (let ((term v128 (v128-f32x4-mul (v128-i32x4->f32x4 d0)
                                                 (v128-f32x4-mul (v128-f16x4->f32x4 (v128-splat-i64 (load-u64 sb 0)))
                                                                 (v128-f16x4->f32x4 (v128-splat-i16 (load-u16 ab 0)))))))
                  (if (= (bit-and i 1) 0) (set! e (v128-f32x4-add e term)) (set! o (v128-f32x4-add o term)))))))))
      (set! s (+ s 16))
      (set! a (+ a 36))
      (set! i (+ i 1)))
    (put-v128! out 0 (v128-f32x4-add e o))
    (return 0)))

;; Eight sums for each of m activation rows. No activation is read when a row has no blocks.
(def- many8_neon ((w i64) (s i64) (a (ptr u64)) (m i64) (n i64) (out i64) (q4 i64)) -> usize
  (let ((j i64 0) (row i64 0))
    (while (< j m)
      (if (!= n 0) (set! row (ptr-load-u64 a j)))
      (let-mv ((op (ptr f32 mut)) (zo i64)) (call-leaf neon_floats (+ out (shl j 5)))
        (call-leaf half8_neon w s row n op q4))
      (let-mv ((op (ptr f32 mut)) (zo i64)) (call-leaf neon_floats (+ (+ out (shl j 5)) 16))
        (call-leaf half8_neon (+ w 32) (+ s 8) row n op q4))
      (set! j (+ j 1)))
    (return 0)))

(def ampk_dot_q8_0_l2_a8_32_neon
    ((w (ptr u8)) (s (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf many8_neon (ptr-addr w) (ptr-addr s) a m n (ptr-addr out) 0)))
(def ampk_dot_q4_0_l2_a8_32_neon
    ((w (ptr u8)) (s (ptr u8)) (a (ptr u64)) (m usize) (n usize) (out (ptr f32 mut))) -> usize
  (return (call-leaf many8_neon (ptr-addr w) (ptr-addr s) a m n (ptr-addr out) 1)))
