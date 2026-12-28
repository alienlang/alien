;;; Binary16 kernels of the AMPK text operators on native targets. build_text.aln appends this file and that of the
;;; target to ampk_ops_text_s.als. All results other than NaN have the bits of the scalar 8-partial sums in Section 5.5.

(def- half_ptrs ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- lane_ptrs ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr f32 mut)) (return (values a b)))

;; Eight partial dot products of n binary16 lanes at w with each of up to 4 rows of binary32 lanes, for n a multiple of 8.
;; Those of row x go to c, and when many is 1 those of y, z and q follow 64 lanes apart. Returns 0 unless a binary16 value
;; is an infinity or NaN, which would come out finite. Lanes widen as the magnitude shifted into place times a signed
;; 2^112, both exact. Picking bytes 0 and 1 over and over turns a halfword constant into a byte vector, and shuffle 228
;; keeps every lane and only views the bits as binary32.
(def- half_blocks ((w (ptr u8 mut)) (x (ptr f32 mut)) (y (ptr f32 mut)) (z (ptr f32 mut)) (q (ptr f32 mut))
                   (n i64) (many i64) (c (ptr f32 mut))) -> i64
  (let* ((a0 f32x4 (v128-splat-f32 0.0)) (a1 f32x4 a0) (b0 f32x4 a0) (b1 f32x4 a0) (c0 f32x4 a0) (c1 f32x4 a0)
         (d0 f32x4 a0) (d1 f32x4 a0) (zz u8x16 (v128-splat-u8 0)) (top u8x16 zz) (k i16x8 (v128-splat-i16 8192))
         (id i16x8 (v128-splat-i16 256))
         (mag u8x16 (v128-swizzle-u8 (v128-splat-i16 0x7fff) id))
         (big u8x16 (v128-swizzle-u8 (v128-splat-i16 0x7780) id)) (i i64 0))
    (while (< i n)
      (let* ((h u8x16 (load-v128-u8 w (shl i 1))) (m u8x16 (v128-u8x16-and h mag))
             (s u8x16 (v128-u8x16-or (v128-u8x16-xor h m) big))
             (u0 i32x4 (v128-mull-lo-i16->i32 m k)) (v0 i32x4 (v128-mull-hi-i16->i32 m k))
             (u1 i16x8 (v128-unpacklo-i16 zz s)) (v1 i16x8 (v128-unpackhi-i16 zz s))
             (u f32x4 (v128-f32x4-mul (v128-shuffle-f32 u0 u0 228) (v128-shuffle-f32 u1 u1 228)))
             (v f32x4 (v128-f32x4-mul (v128-shuffle-f32 v0 v0 228) (v128-shuffle-f32 v1 v1 228))))
        (set! top (v128-u8x16-max top m))
        (let ((f f32x4 (load-v128-f32 x i)) (g f32x4 (load-v128-f32 x (+ i 4))))
          (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul f u)))
          (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul g v))))
        (if (= many 1)
          (progn
            (let ((f f32x4 (load-v128-f32 y i)) (g f32x4 (load-v128-f32 y (+ i 4))))
              (set! b0 (v128-f32x4-add b0 (v128-f32x4-mul f u)))
              (set! b1 (v128-f32x4-add b1 (v128-f32x4-mul g v))))
            (let ((f f32x4 (load-v128-f32 z i)) (g f32x4 (load-v128-f32 z (+ i 4))))
              (set! c0 (v128-f32x4-add c0 (v128-f32x4-mul f u)))
              (set! c1 (v128-f32x4-add c1 (v128-f32x4-mul g v))))
            (let ((f f32x4 (load-v128-f32 q i)) (g f32x4 (load-v128-f32 q (+ i 4))))
              (set! d0 (v128-f32x4-add d0 (v128-f32x4-mul f u)))
              (set! d1 (v128-f32x4-add d1 (v128-f32x4-mul g v)))))))
      (set! i (+ i 8)))
    (put-v128-f32! c 0 a0)
    (put-v128-f32! c 4 a1)
    (if (= many 1)
      (progn
        (put-v128-f32! c 64 b0)
        (put-v128-f32! c 68 b1)
        (put-v128-f32! c 128 c0)
        (put-v128-f32! c 132 c1)
        (put-v128-f32! c 192 d0)
        (put-v128-f32! c 196 d1)))
    (return (v128-reduce-add-i32 (v128-u8x16-sub-sat top (v128-swizzle-u8 (v128-splat-i16 0x7bff) id))))))

;; dot_row for a binary16 weight row and at most 4 activation rows, with temporaries at ca: 8 partials per row, 64 lanes
;; apart. Rows that are not there repeat the first one. A scalar loop adds a tail of 1 to 7 lanes, or repeats the whole
;; row when a weight is not finite.
(def- half_row ((wa i64) (xs i64) (m i64) (n i64) (outa i64) (step i64) (ca i64)) -> i64
  (let ((i i64 (bit-and n -8)) (k i64 0) (many i64 (if (> m 1) 1 0)))
    (let-mv ((c (ptr f32 mut)) (x (ptr f32 mut))) (call-leaf half_ptrs ca (call-leaf cell_at xs 0))
      (let-mv ((y (ptr f32 mut)) (z (ptr f32 mut)))
        (call-leaf half_ptrs (call-leaf cell_at xs many) (call-leaf cell_at xs (if (> m 2) 2 0)))
        (let-mv ((w (ptr u8 mut)) (q (ptr f32 mut)))
          (call-leaf lane_ptrs wa (call-leaf cell_at xs (if (> m 3) 3 0)))
          (if (!= (call-leaf half_blocks w x y z q i many c) 0)
            (progn (set! i 0) (call-leaf half_blocks w x y z q 0 many c)))))
      (while (< k m)
        (let-mv ((o (ptr f32 mut)) (p (ptr f32 mut))) (call-leaf half_ptrs (+ outa (* k step)) (call-leaf cell_at xs k))
          (let ((j i64 i))
            (while (< j n)
              (let ((l i64 (+ (shl k 6) (bit-and j 7))))
                (put-f32! c l (f32+ (load-f32 c l) (f32* (call-leaf half_at (+ wa (shl j 1))) (load-f32 p j)))))
              (set! j (+ j 1))))
          (put-f32! o 0
            (f32+ (v128-reduce-add-f32 (load-v128-f32 c (shl k 6)))
              (v128-reduce-add-f32 (load-v128-f32 c (+ (shl k 6) 4))))))
        (set! k (+ k 1))))
    (return 0)))

;; One binary16 dot product for C callers, with 9 lanes of temporaries at tp. xs holds the address of the row.
(def ampk_tx_dot_f16 ((w (ptr u8)) (xs (ptr u8)) (n i64) (tp (ptr f32 mut))) -> f32
  (call-leaf half_row (ptr-addr w) (ptr-addr xs) 1 n (+ (ptr-addr tp) 32) 0 (ptr-addr tp))
  (return (load-f32 tp 8)))

;; Dots of g binary16 weight rows at wa, ps bytes apart, with the m activation rows of a job whose temporaries start at
;; ya. Row i by activation row k is result k * os + i. half_tiles takes the rows that the target has tiles for.
(def- half_dots ((wa i64) (ps i64) (g i64) (m i64) (n i64) (ya i64) (os i64)) -> i64
  (let* ((xs i64 (- ya (* 16 (sizeof Cell)))) (i i64 (call-leaf half_tiles wa ps g xs m n ya os)))
    (while (< i g)
      (call-leaf half_row (+ wa (* i ps)) xs m n (+ ya (shl i 2)) (shl os 2) (+ ya 1024))
      (set! i (+ i 1)))
    (return 16)))
