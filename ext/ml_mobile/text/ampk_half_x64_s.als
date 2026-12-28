;;; Binary16 kernels of the AMPK text operators on x86-64, which has no baseline instruction that widens binary16.
;;; build_text.aln appends this file to ampk_ops_text_s.als and ampk_half_s.als.

;; There is no tile for 4 weight rows here, so half_row takes them all.
(def- half_tiles ((_wa i64) (_ps i64) (_g i64) (_xs i64) (_m i64) (_n i64) (_ya i64) (_os i64)) -> i64 (return 0))

;; Eight columns at o of the sums below, for n rows ws bytes apart at w and qc rows of weights at x. half_blocks explains
;; how lanes widen, and why this returns 0 unless a value is an infinity or NaN.
(def- half_columns ((w (ptr u8 mut)) (ws i64) (x (ptr f32 mut)) (n i64) (qc i64) (o (ptr f32 mut))) -> i64
  (let* ((a0 f32x4 (v128-splat-f32 0.0)) (a1 f32x4 a0) (b0 f32x4 a0) (b1 f32x4 a0) (c0 f32x4 a0) (c1 f32x4 a0)
         (d0 f32x4 a0) (d1 f32x4 a0) (zz u8x16 (v128-splat-u8 0)) (k i16x8 (v128-splat-i16 8192))
         (id i16x8 (v128-splat-i16 256)) (mag u8x16 (v128-swizzle-u8 (v128-splat-i16 0x7fff) id))
         (big u8x16 (v128-swizzle-u8 (v128-splat-i16 0x7780) id)) (top u8x16 zz) (i i64 0) (at i64 0))
    (while (< i n)
      (let* ((h u8x16 (load-v128-u8 w at)) (m u8x16 (v128-u8x16-and h mag))
             (s u8x16 (v128-u8x16-or (v128-u8x16-xor h m) big))
             (u0 i32x4 (v128-mull-lo-i16->i32 m k)) (v0 i32x4 (v128-mull-hi-i16->i32 m k))
             (u1 i16x8 (v128-unpacklo-i16 zz s)) (v1 i16x8 (v128-unpackhi-i16 zz s))
             (u f32x4 (v128-f32x4-mul (v128-shuffle-f32 u0 u0 228) (v128-shuffle-f32 u1 u1 228)))
             (v f32x4 (v128-f32x4-mul (v128-shuffle-f32 v0 v0 228) (v128-shuffle-f32 v1 v1 228)))
             (e f32x4 (v128-splat-f32 (load-f32 x i))))
        (set! top (v128-u8x16-max top m))
        (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul e u)))
        (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul e v)))
        (if (> qc 1)
          (progn (set! e (v128-splat-f32 (load-f32 x (+ i 64))))
                 (set! b0 (v128-f32x4-add b0 (v128-f32x4-mul e u)))
                 (set! b1 (v128-f32x4-add b1 (v128-f32x4-mul e v)))))
        (if (> qc 2)
          (progn (set! e (v128-splat-f32 (load-f32 x (+ i 128))))
                 (set! c0 (v128-f32x4-add c0 (v128-f32x4-mul e u)))
                 (set! c1 (v128-f32x4-add c1 (v128-f32x4-mul e v)))))
        (if (> qc 3)
          (progn (set! e (v128-splat-f32 (load-f32 x (+ i 192))))
                 (set! d0 (v128-f32x4-add d0 (v128-f32x4-mul e u)))
                 (set! d1 (v128-f32x4-add d1 (v128-f32x4-mul e v))))))
      (set! at (+ at ws))
      (set! i (+ i 1)))
    (put-v128-f32! o 0 a0)
    (put-v128-f32! o 4 a1)
    (put-v128-f32! o 64 b0)
    (put-v128-f32! o 68 b1)
    (put-v128-f32! o 128 c0)
    (put-v128-f32! o 132 c1)
    (put-v128-f32! o 192 d0)
    (put-v128-f32! o 196 d1)
    (return (v128-reduce-add-i32 (v128-u8x16-sub-sat top (v128-swizzle-u8 (v128-splat-i16 0x7bff) id))))))

;; One column of the sums below at oa, for tlen rows step bytes apart at va and one query's weights at x.
(def- half_column ((va i64) (step i64) (x (ptr f32 mut)) (tlen i64) (oa i64)) -> i64
  (let ((s f32 0.0) (i i64 0))
    (while (< i tlen)
      (set! s (f32+ s (f32* (load-f32 x i) (call-leaf half_at va))))
      (set! va (+ va step))
      (set! i (+ i 1)))
    (let-mv ((o (ptr f32 mut)) (_o (ptr f32 mut))) (call-leaf half_ptrs oa 0) (put-f32! o 0 s))
    (return 0)))

;; Weighted sums at ta of lanes values from tlen binary16 KV rows at va, step bytes apart, for qc queries. Weights are
;; at sca, 256 bytes apart per query like the sums. Eight columns that hold an infinity or NaN are summed again one by
;; one.
(def- half_sums ((_j (slice u8 mut)) (va i64) (step i64) (sca i64) (tlen i64) (qc i64) (lanes i64) (ta i64)) -> i64
  (let ((d i64 0))
    (while (< d lanes)
      (let-mv ((v (ptr u8 mut)) (x (ptr f32 mut))) (call-leaf lane_ptrs (+ va (shl d 1)) sca)
        (let-mv ((o (ptr f32 mut)) (_o (ptr f32 mut))) (call-leaf half_ptrs (+ ta (shl d 2)) 0)
          (if (!= (call-leaf half_columns v step x tlen qc o) 0)
            (let ((k i64 0))
              (while (< k (shl qc 3))
                (let* ((lane i64 (+ d (bit-and k 7))) (row i64 (shl (shr k 3) 8)))
                  (let-mv ((y (ptr f32 mut)) (_y (ptr f32 mut))) (call-leaf half_ptrs (+ sca row) 0)
                    (call-leaf half_column (+ va (shl lane 1)) step y tlen (+ (+ ta row) (shl lane 2)))))
                (set! k (+ k 1)))))))
      (set! d (+ d 8)))
    (return 16)))
