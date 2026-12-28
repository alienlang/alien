;;; ext/ml/rt_aln/cpu/simd_portable_v128.als -- Portable 128-bit ML micro-kernels in Typed Alien-S
;;;
;;; One source for x86-64 (SSE2), AArch64 (NEON, optionally DotProd) and Wasm32 (SIMD128). There is no heap, libc or
;;; constant pool. Build with --allow-fp-simd; --a64-dotprod selects native SDOT on AArch64:
;;;   build/alien --alien-s --target aarch64-linux -O2 --allow-fp-simd --a64-dotprod --file <this> --out-obj k.o
;;;
;;; Calling convention:
;;;   - Destination first, then sources, then the element count n. GEMM uses the micro-kernel order (k, A, B, C, ldc).
;;;   - Pointers need no alignment. n <= 0 touches no memory, so a null pointer is then allowed.
;;;   - Kernels access exactly the n elements they were given. A null pointer with n > 0 traps.
;;;   - silu_f32 and rmsnorm_f32 may run in place (dst = x). Partial overlap, or any overlap in the width-changing
;;;     conversions, is not supported.
;;;   - Elementwise results do not depend on an element's position, on n or on alignment.
;;;
;;; Numerics: v128-fma-f32 rounds once on AArch64 and twice elsewhere, so dot_f32, gemm_f32_4x4, silu_f32 and
;;; rmsnorm_f32 can differ between targets within their stated error. The conversions and sdot_i8_vec are exact.

;; View a halfword buffer as bytes, the element type that 16-byte loads accept.
(def- u16_bytes ((p (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr p) 0)))

;; Writable counterpart of u16_bytes.
(def- u16_bytes_mut ((p (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Sum of a[i0 + i * step] * b[j0 + i * step] over n steps in f64, where products of f32 values are exact and finite
;; inputs cannot overflow. The additions round, so the error is at most about n * 2^-53 * sum |a * b|.
(def- dot_wide ((a (ptr f32)) (i0 i64) (b (ptr f32)) (j0 i64) (step i64) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0))
    (while (< i n)
      (let ((at i64 (* i step)))
        (set! total (f64+ total (f64* (f32->f64 (ptr-load-f32 a (+ i0 at))) (f32->f64 (ptr-load-f32 b (+ j0 at)))))))
      (set! i (+ i 1)))
    (return total)))

;; Sum of a[i] * b[i] in f32. The error of a finite result is at most (n / 16 + 8) * 2^-24 * sum |a[i] * b[i]|, before
;; underflow. Partial sums of finite inputs can overflow, even with both signs, although the result is in range. So a sum
;; that is not finite is redone in f64. Finite inputs then never give NaN, and give inf only if the f64 sum is beyond
;; f32: because the exact sum is too large, or because huge products cancel and leave an f64 rounding error that is.
(def dot_f32 ((a (ptr f32)) (b (ptr f32)) (n i64)) -> f32
  (let ((i i64 0) (tail f32 0.0)
        (s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0))
        (s2 v128 (v128-splat-f32 0.0)) (s3 v128 (v128-splat-f32 0.0)))
    (if (<= n 0) (return 0.0))
    (while (<= i (- n 16))
      (set! s0 (v128-fma-f32 s0 (ptr-load-v128 a i) (ptr-load-v128 b i)))
      (set! s1 (v128-fma-f32 s1 (ptr-load-v128 a (+ i 4)) (ptr-load-v128 b (+ i 4))))
      (set! s2 (v128-fma-f32 s2 (ptr-load-v128 a (+ i 8)) (ptr-load-v128 b (+ i 8))))
      (set! s3 (v128-fma-f32 s3 (ptr-load-v128 a (+ i 12)) (ptr-load-v128 b (+ i 12))))
      (set! i (+ i 16)))
    (while (<= i (- n 4))
      (set! s0 (v128-fma-f32 s0 (ptr-load-v128 a i) (ptr-load-v128 b i)))
      (set! i (+ i 4)))
    (while (< i n)
      (set! tail (f32+ tail (f32* (ptr-load-f32 a i) (ptr-load-f32 b i))))
      (set! i (+ i 1)))
    (let ((sum f32 (f32+ (v128-reduce-add-f32 (v128-f32x4-add (v128-f32x4-add s0 s1) (v128-f32x4-add s2 s3))) tail)))
      (if (= (bit-and (f32->bits sum) 2139095040) 2139095040)
        (return (f64->f32 (call-leaf dot_wide a 0 b 0 1 n))))
      (return sum))))

;; C += A * B for one 4x4 tile in f64, rounded once per element.
(def- gemm_wide ((k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (ldc i64)) -> i64
  (let ((row i64 0))
    (while (< row 4)
      (let ((col i64 0))
        (while (< col 4)
          (let ((at i64 (+ (* row ldc) col)))
            (ptr-put-f32! c at
              (f64->f32 (f64+ (f32->f64 (ptr-load-f32 c at)) (call-leaf dot_wide a row b col 4 k)))))
          (set! col (+ col 1))))
      (set! row (+ row 1)))
    (return 0)))

;; C += A * B for a row-major 4x4 tile C with row stride ldc. A holds k packed columns of 4 and B holds k packed rows
;; of 4. Returns 0, or -1 without touching memory if k < 0, ldc < 4, or the byte size of A, B or C exceeds i64. The
;; error of a finite result is at most (k / 2 + 4) * 2^-24 * (|C| + sum |A * B|) per element, before underflow. Even and
;; odd steps use separate sums, so the FMA latency does not limit throughput. A tile with a result that is not finite is
;; redone in f64, with the same limits as in dot_f32.
(def gemm_f32_4x4 ((k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (ldc i64)) -> i64
  ;; k * 16 and (3 * ldc + 4) * 4 must stay below 2^63.
  (if (or (< k 0) (> k 576460752303423487) (< ldc 4) (> ldc 768614336404564649))
    (return -1))
  (if (= k 0) (return 0))
  (let* ((i i64 0) (n i64 (* k 4)) (z v128 (v128-splat-f32 0.0))
         (r0 v128 z) (r1 v128 z) (r2 v128 z) (r3 v128 z)
         (q0 v128 z) (q1 v128 z) (q2 v128 z) (q3 v128 z))
    (while (<= i (- n 8))
      (let ((x v128 (ptr-load-v128 a i)) (y v128 (ptr-load-v128 b i)))
        (set! r0 (v128-fma-f32 r0 (v128-dup-lane-f32 x 0) y))
        (set! r1 (v128-fma-f32 r1 (v128-dup-lane-f32 x 1) y))
        (set! r2 (v128-fma-f32 r2 (v128-dup-lane-f32 x 2) y))
        (set! r3 (v128-fma-f32 r3 (v128-dup-lane-f32 x 3) y)))
      (let ((x v128 (ptr-load-v128 a (+ i 4))) (y v128 (ptr-load-v128 b (+ i 4))))
        (set! q0 (v128-fma-f32 q0 (v128-dup-lane-f32 x 0) y))
        (set! q1 (v128-fma-f32 q1 (v128-dup-lane-f32 x 1) y))
        (set! q2 (v128-fma-f32 q2 (v128-dup-lane-f32 x 2) y))
        (set! q3 (v128-fma-f32 q3 (v128-dup-lane-f32 x 3) y)))
      (set! i (+ i 8)))
    (if (< i n)
      (let ((x v128 (ptr-load-v128 a i)) (y v128 (ptr-load-v128 b i)))
        (set! r0 (v128-fma-f32 r0 (v128-dup-lane-f32 x 0) y))
        (set! r1 (v128-fma-f32 r1 (v128-dup-lane-f32 x 1) y))
        (set! r2 (v128-fma-f32 r2 (v128-dup-lane-f32 x 2) y))
        (set! r3 (v128-fma-f32 r3 (v128-dup-lane-f32 x 3) y))))
    ;; y * 0 is NaN unless y is finite, so the lanes of bad add up to 0 only for a finite tile.
    (let* ((y0 v128 (v128-f32x4-add (ptr-load-v128 c 0) (v128-f32x4-add r0 q0)))
           (y1 v128 (v128-f32x4-add (ptr-load-v128 c ldc) (v128-f32x4-add r1 q1)))
           (y2 v128 (v128-f32x4-add (ptr-load-v128 c (* 2 ldc)) (v128-f32x4-add r2 q2)))
           (y3 v128 (v128-f32x4-add (ptr-load-v128 c (* 3 ldc)) (v128-f32x4-add r3 q3)))
           (bad v128 (v128-fma-f32 (v128-fma-f32 (v128-fma-f32 (v128-f32x4-mul y0 z) y1 z) y2 z) y3 z)))
      (if (= (f32-ne (v128-reduce-add-f32 bad) 0.0) 1) (return (call-leaf gemm_wide k a b c ldc)))
      (ptr-put-v128! c 0 y0)
      (ptr-put-v128! c ldc y1)
      (ptr-put-v128! c (* 2 ldc) y2)
      (ptr-put-v128! c (* 3 ldc) y3)
      (return 0))))

;; Widen bf16 to f32 exactly, bit for bit, NaN payloads included. From 8 elements up, the remainder is a final group
;; of 8 that overlaps the previous one.
(def bf16_to_f32_batch ((dst (ptr f32 mut)) (src (ptr u16)) (n i64)) -> i64
  (if (<= n 0) (return 0))
  (let ((i i64 0))
    (if (< n 8)
      (while (< i n)
        (ptr-put-f32! dst i (bits->f32 (shl (ptr-load-u16 src i) 16)))
        (set! i (+ i 1)))
      (let-mv ((s (ptr u8)) (_z i64)) (call-leaf u16_bytes src)
        (while (< i n)
          (if (> i (- n 8)) (set! i (- n 8)))
          (let ((v v128 (ptr-load-v128 s (* i 2))))
            (ptr-put-v128! dst i (v128-bf16x4->f32x4 v))
            (ptr-put-v128! dst (+ i 4) (v128-bf16x4->f32x4 (v128-unpackhi-f64 v v))))
          (set! i (+ i 8)))))
    (return 0)))

;; Widen binary16 to f32 exactly, subnormals included. Signaling NaNs come back quiet with their payload.
(def f16_to_f32_batch ((dst (ptr f32 mut)) (src (ptr u16)) (n i64)) -> i64
  (if (<= n 0) (return 0))
  (let ((i i64 0))
    (if (< n 8)
      (while (< i n)
        (ptr-put-f32! dst i (v128-extract-f32 (v128-f16x4->f32x4 (v128-splat-i32 (ptr-load-u16 src i))) 0))
        (set! i (+ i 1)))
      (let-mv ((s (ptr u8)) (_z i64)) (call-leaf u16_bytes src)
        (while (< i n)
          (if (> i (- n 8)) (set! i (- n 8)))
          (let ((v v128 (ptr-load-v128 s (* i 2))))
            (ptr-put-v128! dst i (v128-f16x4->f32x4 v))
            (ptr-put-v128! dst (+ i 4) (v128-f16x4->f32x4 (v128-unpackhi-f64 v v))))
          (set! i (+ i 8)))))
    (return 0)))

;; Narrow f32 to bf16, rounding to nearest even. A NaN is quieted and keeps its sign and top payload bits.
(def f32_to_bf16_batch ((dst (ptr u16 mut)) (src (ptr f32)) (n i64)) -> i64
  (if (<= n 0) (return 0))
  (let ((i i64 0))
    (if (< n 8)
      (while (< i n)
        (ptr-put-u16! dst i
          (bit-and (v128-extract-i32 (v128-f32x4->bf16x4 (v128-splat-f32 (ptr-load-f32 src i))) 0) 65535))
        (set! i (+ i 1)))
      (let-mv ((d (ptr u8 mut)) (_z i64)) (call-leaf u16_bytes_mut dst)
        (while (< i n)
          (if (> i (- n 8)) (set! i (- n 8)))
          (ptr-put-v128! d (* i 2)
            (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 src i))
              (v128-f32x4->bf16x4 (ptr-load-v128 src (+ i 4)))))
          (set! i (+ i 8)))))
    (return 0)))

;; Exact sum of a[i] * b[i] over signed bytes. One step adds at most 65536 to an i32 lane, so the lanes are drained
;; into the i64 total every 16384 steps, before they can overflow.
(def sdot_i8_vec ((a (ptr u8)) (b (ptr u8)) (n i64)) -> i64
  (let ((i i64 0) (total i64 0))
    (if (<= n 0) (return 0))
    (while (<= i (- n 16))
      (let* ((left i64 (- n i)) (stop i64 (if (> left 524288) (+ i 524288) n))
             (s0 v128 (v128-splat-i32 0)) (s1 v128 (v128-splat-i32 0)))
        (while (<= i (- stop 32))
          (set! s0 (v128-sdot-i8->i32 s0 (ptr-load-v128 a i) (ptr-load-v128 b i)))
          (set! s1 (v128-sdot-i8->i32 s1 (ptr-load-v128 a (+ i 16)) (ptr-load-v128 b (+ i 16))))
          (set! i (+ i 32)))
        (if (<= i (- stop 16))
          (progn
            (set! s0 (v128-sdot-i8->i32 s0 (ptr-load-v128 a i) (ptr-load-v128 b i)))
            (set! i (+ i 16))))
        (set! total (+ total (+ (v128-reduce-add-i32 s0) (v128-reduce-add-i32 s1))))))
    (while (< i n)
      (set! total (+ total (* (- (bit-xor (ptr-load-u8 a i) 128) 128) (- (bit-xor (ptr-load-u8 b i) 128) 128))))
      (set! i (+ i 1)))
    (return total)))

;; Sum of squares with f32 products. Each 64-element block drains into an f64 total, so the relative error stays below
;; 8 * 2^-24 for every n. Overflow gives inf and very small inputs underflow; the caller checks for both.
(def- sumsq_fast ((x (ptr f32)) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0))
    (while (<= i (- n 16))
      (let* ((left i64 (- n i)) (stop i64 (if (> left 64) (+ i 64) n)) (z v128 (v128-splat-f32 0.0))
             (s0 v128 z) (s1 v128 z) (s2 v128 z) (s3 v128 z))
        (while (<= i (- stop 16))
          (let ((v0 v128 (ptr-load-v128 x i)) (v1 v128 (ptr-load-v128 x (+ i 4)))
                (v2 v128 (ptr-load-v128 x (+ i 8))) (v3 v128 (ptr-load-v128 x (+ i 12))))
            (set! s0 (v128-fma-f32 s0 v0 v0))
            (set! s1 (v128-fma-f32 s1 v1 v1))
            (set! s2 (v128-fma-f32 s2 v2 v2))
            (set! s3 (v128-fma-f32 s3 v3 v3)))
          (set! i (+ i 16)))
        (set! total (f64+ total (f32->f64 (v128-reduce-add-f32
                                            (v128-f32x4-add (v128-f32x4-add s0 s1) (v128-f32x4-add s2 s3))))))))
    (while (< i n)
      (let ((v f64 (f32->f64 (ptr-load-f32 x i))))
        (set! total (f64+ total (f64* v v))))
      (set! i (+ i 1)))
    (return total)))

;; Sum of squares in f64, where the square of any finite f32 is exact.
(def- sumsq_wide ((x (ptr f32)) (n i64)) -> f64
  (let ((i i64 0) (total f64 0.0))
    (while (< i n)
      (let ((v f64 (f32->f64 (ptr-load-f32 x i))))
        (set! total (f64+ total (f64* v v))))
      (set! i (+ i 1)))
    (return total)))

;; dst = x * s in f32, for a scale s in the f32 normal range.
(def- scale_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64) (s f32)) -> i64
  (let ((i i64 0) (v v128 (v128-splat-f32 s)))
    (while (<= i (- n 8))
      (ptr-put-v128! dst i (v128-f32x4-mul (ptr-load-v128 x i) v))
      (ptr-put-v128! dst (+ i 4) (v128-f32x4-mul (ptr-load-v128 x (+ i 4)) v))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! dst i (f32* (ptr-load-f32 x i) s))
      (set! i (+ i 1)))
    (return 0)))

;; dst = x * s with the product taken in f64 and rounded to f32 once. For any finite s it can neither overflow nor
;; underflow in f64.
(def- scale_wide ((dst (ptr f32 mut)) (x (ptr f32)) (n i64) (s f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (f64->f32 (f64* (f32->f64 (ptr-load-f32 x i)) s)))
      (set! i (+ i 1)))
    (return 0)))

;; dst = x / sqrt(mean(x^2) + eps). Sums that f32 products cannot represent are redone in f64, and a scale outside
;; [1e-36, 1e36], close to the ends of the f32 range, is applied in f64. So finite inputs keep full accuracy for every
;; eps >= 0. The result is NaN if x is all zeros and eps is 0.
(def rmsnorm_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64) (eps f64)) -> i64
  (if (<= n 0) (return 0))
  (let* ((count f64 (i64->f64 n)) (sum f64 (call-leaf sumsq_fast x n)))
    ;; 2^-100 per element keeps the underflow error of the squares below 2^-50 of the sum. NaN fails both tests.
    (if (not (and (= (f64-ge sum (f64* count 7.888609052210118e-31)) 1) (= (f64-le sum 1e38) 1)))
      (set! sum (call-leaf sumsq_wide x n)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum count) eps)))))
      ;; NaN fails both tests here too.
      (if (and (= (f64-ge r 1e-36) 1) (= (f64-le r 1e36) 1))
        (return (call-leaf scale_f32 dst x n (f64->f32 r))))
      (return (call-leaf scale_wide dst x n r)))))

;; dst = x / (1 + e^-x) within 3 ULP over the whole f32 range, subnormal results included. NaN stays NaN and -inf
;; gives -0.0.
;;   With a = min(|x|, 110), silu(x) = max(x, 0) - q where q = a * e^-a / (1 + e^-a), so neither sign cancels.
;;   e^-a = p(r) * 2^k with r = -a - k * ln2. The scale 2^(k + 64) comes from adding its exponent field to a large
;;   constant and moving the low half of each lane to the top. The extra 2^64 keeps every intermediate normal, so q
;;   rounds into the subnormal range only once.
;;   min and max return their second operand for NaN and for equal zeros. The operand order below relies on that.
;;   A final group of 1 to 3 elements goes through the same lanes.
(def silu_f32 ((dst (ptr f32 mut)) (x (ptr f32)) (n i64)) -> i64
  (let* ((i i64 0) (zero v128 (v128-splat-f32 0.0)) (one v128 (v128-splat-f32 1.0))
         (nzero v128 (v128-splat-f32 -0.0))
         (cap v128 (v128-splat-f32 110.0)) (round v128 (v128-splat-f32 12582912.0))
         (nlog2e v128 (v128-splat-f32 -1.4426950408889634))
         ;; 1.5 * 2^23 + 128 * (127 + 64): adding 128 * k leaves the top 16 bits of 2^(k + 64) in the low half.
         (bias v128 (v128-splat-f32 12607360.0)) (c128 v128 (v128-splat-f32 128.0))
         (ln2hi v128 (v128-splat-f32 -0.693359375)) (ln2lo v128 (v128-splat-f32 2.12194440e-4))
         (down v128 (v128-splat-f32 5.421010862427522e-20)))
    (while (< i n)
      (let* ((left i64 (- n i)) (v v128 zero))
        (if (>= left 4) (set! v (ptr-load-v128 x i))
          (progn
            (set! v (v128-insert-f32 v 0 (ptr-load-f32 x i)))
            (if (> left 1) (set! v (v128-insert-f32 v 1 (ptr-load-f32 x (+ i 1)))))
            (if (> left 2) (set! v (v128-insert-f32 v 2 (ptr-load-f32 x (+ i 2)))))))
        (let* ((a v128 (v128-f32x4-min cap (v128-f32x4-max v (v128-f32x4-sub zero v))))
               (k v128 (v128-f32x4-sub (v128-fma-f32 round a nlog2e) round))
               (r v128 (v128-fma-f32 (v128-f32x4-sub (v128-f32x4-mul k ln2hi) a) k ln2lo))
               (e v128 (v128-fma-f32 bias k c128))
               (scale v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero e) (v128-unpackhi-i16 zero e) 136))
               (p v128 (v128-fma-f32 (v128-splat-f32 1.3981999507e-3) r (v128-splat-f32 1.9875691500e-4)))
               (p1 v128 (v128-fma-f32 (v128-splat-f32 8.3334519073e-3) r p))
               (p2 v128 (v128-fma-f32 (v128-splat-f32 4.1665795894e-2) r p1))
               (p3 v128 (v128-fma-f32 (v128-splat-f32 1.6666665459e-1) r p2))
               (p4 v128 (v128-fma-f32 (v128-splat-f32 5.0000001201e-1) r p3))
               (p5 v128 (v128-f32x4-add one (v128-fma-f32 r (v128-f32x4-mul r r) p4)))
               (ps v128 (v128-f32x4-mul p5 scale))
               (num v128 (v128-f32x4-mul a ps))
               (den v128 (v128-fma-f32 one ps down))
               (d0 v128 (v128-splat-f32 (f32/ (v128-extract-f32 num 0) (v128-extract-f32 den 0))))
               (d1 v128 (v128-insert-f32 d0 1 (f32/ (v128-extract-f32 num 1) (v128-extract-f32 den 1))))
               (d2 v128 (v128-insert-f32 d1 2 (f32/ (v128-extract-f32 num 2) (v128-extract-f32 den 2))))
               (d3 v128 (v128-insert-f32 d2 3 (f32/ (v128-extract-f32 num 3) (v128-extract-f32 den 3))))
               (y v128 (v128-f32x4-sub (v128-f32x4-max nzero v) (v128-f32x4-mul d3 down))))
          (if (>= left 4) (ptr-put-v128! dst i y)
            (progn
              (ptr-put-f32! dst i (v128-extract-f32 y 0))
              (if (> left 1) (ptr-put-f32! dst (+ i 1) (v128-extract-f32 y 1)))
              (if (> left 2) (ptr-put-f32! dst (+ i 2) (v128-extract-f32 y 2))))))
        (set! i (+ i 4))))
    (return 0)))
