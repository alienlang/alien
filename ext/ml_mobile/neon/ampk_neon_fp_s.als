;;; Binary32 kernels of the AArch64 NEON tier, which the DotProd and I8MM tiers share: the dot product and A8
;;; quantization (Sections 5.1 and 5.4). build_scalar.aln appends this file to ampk_scalar_s.als on AArch64. Results,
;;; return codes and FPSR flags are those of separately rounded FMUL and FADD in baseline Armv8.0-A.

;; Views of two addresses. Offsets are elements of the view.
(def- neon_f32s ((a i64) (b i64)) -> (values (ptr f32) (ptr f32)) (return (values a b)))
(def- neon_in ((a i64) (b i64)) -> (values (ptr u8) (ptr u32)) (return (values a b)))
(def- neon_out ((a i64) (b i64)) -> (values (ptr u8 mut) (ptr u16 mut)) (return (values a b)))
(def- neon_floats ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

;; ---- Dot product ----

;; Sum lanes 0 to 7 separately, then fold them pairwise. A partial starts at +0 and never becomes -0, so adding a zero
;; product leaves it alone. As in ampk_dot_f32_scalar, a NaN in x wins over one in y.
(def ampk_dot_f32_neon ((xp (ptr f32)) (yp (ptr f32)) (n usize)) -> f32
  ;; Adding -0 keeps every value and marks a factor quiet, which spares AArch64 a fix-up per product.
  (let* ((x i64 (ptr-addr xp)) (y i64 (ptr-addr yp)) (e i64 (+ x (shl (bit-and n -8) 2)))
         (nz f32x4 (v128-splat-f32 -0.0)) (z f32x4 (v128-f32x4-sub nz nz)) (lo f32x4 z) (hi f32x4 z))
    (while (< x e)
      (let-mv ((p (ptr f32)) (q (ptr f32))) (call-leaf neon_f32s x y)
        (let ((a f32x4 (load-v128-f32 p 0)) (b f32x4 (load-v128-f32 p 4))
              (c f32x4 (load-v128-f32 q 0)) (d f32x4 (load-v128-f32 q 4)))
          (set! lo (v128-f32x4-add lo (v128-f32x4-mul a (v128-f32x4-add c nz))))
          (set! hi (v128-f32x4-add hi (v128-f32x4-mul b (v128-f32x4-add d nz)))))
        (if (>= (+ x 32) e) (break))
        (let ((a f32x4 (load-v128-f32 p 8)) (b f32x4 (load-v128-f32 p 12))
              (c f32x4 (load-v128-f32 q 8)) (d f32x4 (load-v128-f32 q 12)))
          (set! lo (v128-f32x4-add lo (v128-f32x4-mul a (v128-f32x4-add c nz))))
          (set! hi (v128-f32x4-add hi (v128-f32x4-mul b (v128-f32x4-add d nz))))))
      (set! x (+ x 64))
      (set! y (+ y 64)))
    (if (!= (bit-and n 7) 0)
      ;; The last 1 to 3 elements are at offset 4. Four more precede them if n has bit 2.
      (let* ((four i64 (bit-and n 4)) (u i64 (+ e (- (shl four 2) 16))) (m f32x4 z))
        (let-mv ((p (ptr f32)) (q (ptr f32))) (call-leaf neon_f32s u (+ u (- y x)))
          (if (!= (bit-and n 3) 0)
            (progn
              (set! m (v128-insert-f32 m 0 (f32* (load-f32 p 4) (load-f32 q 4))))
              (if (!= (bit-and n 2) 0)
                (progn
                  (set! m (v128-insert-f32 m 1 (f32* (load-f32 p 5) (load-f32 q 5))))
                  (if (!= (bit-and n 1) 0) (set! m (v128-insert-f32 m 2 (f32* (load-f32 p 6) (load-f32 q 6)))))))
              (set! m (v128-f32x4-add m nz))))
          (if (= four 0)
            (set! lo (v128-f32x4-add lo m))
            (progn
              (set! lo (v128-f32x4-add lo (v128-f32x4-mul (load-v128-f32 p 0) (v128-f32x4-add (load-v128-f32 q 0) nz))))
              (set! hi (v128-f32x4-add hi m)))))))
    (return (f32+ (v128-reduce-add-f32 lo) (v128-reduce-add-f32 hi)))))

;; ---- A8 quantization ----
;; The peak is the largest magnitude of a block. abs clears the sign, and cap then lowers the top byte 0x7f to 0x7e.
;; Magnitudes below 2^125 pass unchanged, and no NaN is left that could raise a flag in FMAXV. A capped peak is at least
;; 2^125, which both formats reject.

;; The code for a block with an out-of-range peak: 5 if it has a NaN or an infinity, or else 6. The product raises the
;; overflow and inexact flags of narrowing a nonzero peak to binary16, and none for zero.
(def- neon_reject ((x i64) (stop i64) (peak f32)) -> i64
  (while (< x stop)
    (let-mv ((p (ptr u8)) (w (ptr u32))) (call-leaf neon_in x x)
      (if (>= (bit-and (ptr-load-u32 w 0) 0x7fffffff) 0x7f800000) (return 5)))
    (set! x (+ x 4)))
  (return (if (= (f32-lt (f32* peak (bits->f32 0x7f7fffff)) 0.0) 1) 5 6)))

;; The bits of the capped peak of a multiple of 32 elements.
(def- neon_peak ((x i64) (stop i64)) -> i64
  (let* ((peak f32 0.0) (ff u8x16 (v128-splat-u8 255)) (abs u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7fff)))
         (cap u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7eff))))
    (while (< x stop)
      (let-mv ((p (ptr u8)) (w (ptr u32))) (call-leaf neon_in x x)
        (let* ((a u8x16 (load-v128-u8 p 0)) (b u8x16 (load-v128-u8 p 16))
               (m f32 (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and a abs) cap))
                               (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and b abs) cap))))
               (c u8x16 (load-v128-u8 p 32)) (d u8x16 (load-v128-u8 p 48)))
          (set! m (f32-max m (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and c abs) cap))
                                      (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and d abs) cap)))))
          (set! peak (f32-max peak m)))
        (let* ((a u8x16 (load-v128-u8 p 64)) (b u8x16 (load-v128-u8 p 80))
               (m f32 (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and a abs) cap))
                               (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and b abs) cap))))
               (c u8x16 (load-v128-u8 p 96)) (d u8x16 (load-v128-u8 p 112)))
          (set! m (f32-max m (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and c abs) cap))
                                      (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and d abs) cap)))))
          (set! peak (f32-max peak m))))
      (set! x (+ x 128)))
    (return (f32->bits peak))))

;; Quantize 32 elements at p to the bytes at d, with their sum at s[1]. A nonzero inv is the inverse scale. Zero asks for
;; a whole A8_32 block, whose peak gives the scale at s[0]. Returns 0, or the bits of a peak whose scale overflows.
(def- neon_group ((p (ptr u8)) (d (ptr u8 mut)) (s (ptr u16 mut)) (inv f32)) -> i64
  (if (!= (f32->bits inv) 0)
    (set! inv (f32+ inv -0.0))
    (let* ((ff u8x16 (v128-splat-u8 255)) (abs u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7fff)))
           (cap u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7eff))) (peak f32 0.0))
      (let* ((a u8x16 (load-v128-u8 p 0)) (b u8x16 (load-v128-u8 p 16))
             (m f32 (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and a abs) cap))
                             (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and b abs) cap))))
             (c u8x16 (load-v128-u8 p 32)) (e u8x16 (load-v128-u8 p 48)))
        (set! peak (f32-max m (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and c abs) cap))
                                       (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and e abs) cap))))))
      (let* ((a u8x16 (load-v128-u8 p 64)) (b u8x16 (load-v128-u8 p 80))
             (m f32 (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and a abs) cap))
                             (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and b abs) cap))))
             (c u8x16 (load-v128-u8 p 96)) (e u8x16 (load-v128-u8 p 112)))
        (set! m (f32-max m (f32-max (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and c abs) cap))
                                    (v128-reduce-max-f32 (v128-u8x16-min (v128-u8x16-and e abs) cap)))))
        (set! peak (f32-max peak m)))
      ;; 0x4afdf020 is the least peak whose quotient by 127 rounds to 65520 or more, which narrows to infinity.
      (if (>= (f32->bits peak) 0x4afdf020) (return (f32->bits peak)))
      (let ((h i64 (v128-extract-i32 (v128-f32x4->f16x4 (v128-splat-f32 (f32/ peak 127.0))) 0)))
        (ptr-put-u16! s 0 (bit-and h 0xffff))
        (if (= h 0)
          (progn
            (put-v128-f32! d 0 (v128-splat-f32 0.0))
            (put-v128-f32! d 16 (v128-splat-f32 0.0))
            (ptr-put-u16! s 1 0)
            (return 0))))
      (set! inv (f32/ 127.0 peak))))
  ;; |x| <= peak keeps |x * inv| below 127.5. Adding 1.5 * 2^23 rounds it to an integer q, ties to even, in bits
  ;; 0x4b400000 + q, whose low byte is q. low gathers the four low bytes of a vector in every lane.
  (let* ((x0 f32x4 (load-v128-f32 p 0)) (x1 f32x4 (load-v128-f32 p 16)) (x2 f32x4 (load-v128-f32 p 32))
         (x3 f32x4 (load-v128-f32 p 48)) (x4 f32x4 (load-v128-f32 p 64)) (x5 f32x4 (load-v128-f32 p 80))
         (x6 f32x4 (load-v128-f32 p 96)) (x7 f32x4 (load-v128-f32 p 112))
         (k f32x4 (v128-splat-f32 inv)) (magic f32x4 (v128-splat-f32 12582912.0))
         (low u8x16 (v128-unpacklo-u8 (v128-splat-i16 0x0800) (v128-splat-i16 0x0c04)))
         (lo f32x4 (v128-unpacklo-f32
                     (v128-unpacklo-f32 (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x0 k) magic) low)
                                        (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x2 k) magic) low))
                     (v128-unpacklo-f32 (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x1 k) magic) low)
                                        (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x3 k) magic) low))))
         (hi f32x4 (v128-unpacklo-f32
                     (v128-unpacklo-f32 (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x4 k) magic) low)
                                        (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x6 k) magic) low))
                     (v128-unpacklo-f32 (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x5 k) magic) low)
                                        (v128-swizzle-u8 (v128-f32x4-add (v128-f32x4-mul x7 k) magic) low))))
         (ones u8x16 (v128-splat-u8 1)))
    (put-v128-f32! d 0 lo)
    (put-v128-f32! d 16 hi)
    (ptr-put-u16! s 1 (bit-and 0xffff (v128-reduce-add-i32
                                        (v128-sdot-pairs-i8->i32 (v128-sdot-pairs-i8->i32 (v128-splat-i32 0) lo ones) hi ones))))
    (return 0)))

;; A8_32 blocks of 36 bytes: a binary16 scale, a 16-bit sum and 32 bytes.
(def ampk_quant_a8_32_neon ((xp (ptr u8)) (k usize) (op (ptr u8 mut))) -> usize
  (if (!= (bit-and k 31) 0) (return 1))
  (let* ((x i64 (ptr-addr xp)) (o i64 (ptr-addr op)) (end i64 (+ x (shl k 2))))
    (while (< x end)
      (let ((next i64 (+ x 128)))
        (let-mv ((p (ptr u8)) (w (ptr u32))) (call-leaf neon_in x x)
          (let-mv ((d (ptr u8 mut)) (s (ptr u16 mut))) (call-leaf neon_out (+ o 4) o)
            (let ((r i64 (call-leaf neon_group p d s 0.0)))
              (if (!= r 0) (return (call-leaf neon_reject x next (bits->f32 r)))))))
        (set! x next)
        (set! o (+ o 36))))
    (return 0)))

;; A8_256 blocks of 276 bytes: a binary32 scale, 8 sums and 8 groups of 32 bytes. A peak below 2^-80 gives a zero block,
;; and one above 2^64 is out of range.
(def ampk_quant_a8_256_neon ((xp (ptr u8)) (k usize) (op (ptr u8 mut))) -> usize
  (if (!= (bit-and k 255) 0) (return 1))
  (let* ((x i64 (ptr-addr xp)) (o i64 (ptr-addr op)) (end i64 (+ x (shl k 2))))
    (while (< x end)
      (let* ((stop i64 (+ x 1024)) (next i64 (+ o 276)) (bits i64 (call-leaf neon_peak x stop))
             (peak f32 (bits->f32 bits)) (scale i64 0) (inv f32 0.0) (g i64 (+ o 2)) (e i64 (+ o 20)))
        (if (> bits 0x5f800000) (return (call-leaf neon_reject x stop 0.0)))
        (if (>= bits 0x17800000)
          (progn
            (set! scale (f32->bits (f32/ peak 127.0)))
            (set! inv (f32/ 127.0 peak))))
        (let-mv ((d (ptr u8 mut)) (s (ptr u16 mut))) (call-leaf neon_out o o)
          (ptr-put-u16! s 0 (bit-and scale 0xffff))
          (ptr-put-u16! s 1 (bit-and (shr scale 16) 0xffff)))
        (if (= scale 0)
          (progn
            (set! x stop)
            (set! o (+ o 4))
            (while (< o next)
              (let-mv ((d (ptr u8 mut)) (s (ptr u16 mut))) (call-leaf neon_out o o)
                (put-v128-f32! d 0 (v128-splat-f32 0.0)))
              (set! o (+ o 16)))))
        ;; s[1] of group i is sum i of the block.
        (while (< x stop)
          (let-mv ((p (ptr u8)) (w (ptr u32))) (call-leaf neon_in x x)
            (let-mv ((d (ptr u8 mut)) (s (ptr u16 mut))) (call-leaf neon_out e g)
              (call-leaf neon_group p d s inv)))
          (set! x (+ x 128))
          (set! g (+ g 2))
          (set! e (+ e 32)))
        (set! o next)))
    (return 0)))
