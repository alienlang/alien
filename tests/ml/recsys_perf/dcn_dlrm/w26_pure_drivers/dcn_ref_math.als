;;; tests/ml/recsys_perf/dcn_dlrm/w26_pure_drivers/dcn_ref_math.als -- Seeded inputs and the f64 reference of the
;;; DCN-V2 cross layer for dcn_gpu_driver.aln.
;;;
;;; Tensors arrive as BF16, F16 or F32 bits and are widened exactly, so every reference sum is plain f64 arithmetic in
;;; index order. is16 selects F16 (1) or BF16 (0). Lengths count elements.

;; Rounds f32 bits to BF16, ties to even.
(def- bf16_of ((u i64)) -> i64
  (return (bit-and (shr (bit-and (+ (+ u 0x7fff) (bit-and (shr u 16) 1)) 0xffffffff) 16) 0xffff)))

;; Rounds f32 bits to F16, ties to even. Subnormal results flush to a signed zero and large ones become infinite.
(def- f16_of ((u i64)) -> i64
  (let ((sign i64 (bit-and (shr u 16) 0x8000)) (e i64 (- (bit-and (shr u 23) 255) 112)) (m i64 (bit-and u 0x7fffff)))
    (if (<= e 0) (return sign))
    (if (>= e 31) (return (bit-or sign 0x7c00)))
    (let ((r i64 (shr m 13)))
      (if (and (!= (bit-and m 0x1000) 0) (or (!= (bit-and m 0xfff) 0) (!= (bit-and r 1) 0))) (set! r (+ r 1)))
      (if (= r 0x400) (progn (set! r 0) (set! e (+ e 1))))
      (return (bit-or (bit-or sign (shl e 10)) r)))))

;; f32 bits of an F16 value.
(def- f32_of_f16 ((h i64)) -> i64
  (let ((sign i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 31)) (m i64 (bit-and h 1023)))
    (if (= e 31) (return (bit-or (bit-or sign 0x7f800000) (shl m 13))))
    (if (= e 0)
      (progn
        (if (= m 0) (return sign))
        (set! e 1)
        (while (= (bit-and m 0x400) 0) (set! m (shl m 1)) (set! e (- e 1)))
        (set! m (bit-and m 1023))))
    (return (bit-or (bit-or sign (shl (+ e 112) 23)) (shl m 13)))))

;; Next f32 of the xorshift64* stream at rng, uniform in [-scale, scale).
(def- rand_f32 ((rng (ptr u64 mut)) (scale f64)) -> f32
  (let ((s i64 (ptr-load-u64 rng 0)))
    (set! s (bit-xor s (shr s 12)))
    (set! s (bit-xor s (shl s 25)))
    (set! s (bit-xor s (shr s 27)))
    (ptr-put-u64! rng 0 s)
    (let ((u f64 (f64/ (i64->f64 (shr (* s 2685821657736338717) 11)) 9007199254740992.0)))
      (return (f64->f32 (f64* (f64- (f64* u 2.0) 1.0) scale))))))

;; Next stream value as 16-bit float bits.
(def- rand_h16 ((rng (ptr u64 mut)) (is16 i64) (scale f64)) -> i64
  (let ((u i64 (f32->bits (call-leaf rand_f32 rng scale))))
    (return (if (= is16 0) (call-leaf bf16_of u) (call-leaf f16_of u)))))

;; Fills one tensor from the stream.
(def dcn_fill ((rng (ptr u64 mut)) (is16 i64) (o (ptr u16 mut)) (n i64) (scale f64)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-u16! o i (call-leaf rand_h16 rng is16 scale)) (set! i (+ i 1)))
    (return 0)))

;; Fills two tensors in turns, a first.
(def dcn_fill2 ((rng (ptr u64 mut)) (is16 i64) (a (ptr u16 mut)) (b (ptr u16 mut)) (n i64) (sa f64) (sb f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! a i (call-leaf rand_h16 rng is16 sa))
      (ptr-put-u16! b i (call-leaf rand_h16 rng is16 sb))
      (set! i (+ i 1)))
    (return 0)))

;; Fills four tensors in turns: a and b with scale sa, then c and d with scale sc.
(def dcn_fill4 ((rng (ptr u64 mut)) (is16 i64) (a (ptr u16 mut)) (b (ptr u16 mut)) (c (ptr u16 mut)) (d (ptr u16 mut)) (n i64)
                (sa f64) (sc f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! a i (call-leaf rand_h16 rng is16 sa))
      (ptr-put-u16! b i (call-leaf rand_h16 rng is16 sa))
      (ptr-put-u16! c i (call-leaf rand_h16 rng is16 sc))
      (ptr-put-u16! d i (call-leaf rand_h16 rng is16 sc))
      (set! i (+ i 1)))
    (return 0)))

;; Fills a bias in f32 and the same values in 16 bits.
(def dcn_fill_bias ((rng (ptr u64 mut)) (is16 i64) (f (ptr f32 mut)) (h (ptr u16 mut)) (n i64) (scale f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((v f32 (call-leaf rand_f32 rng scale)) (u i64 (f32->bits v)))
        (ptr-put-f32! f i v)
        (ptr-put-u16! h i (if (= is16 0) (call-leaf bf16_of u) (call-leaf f16_of u))))
      (set! i (+ i 1)))
    (return 0)))

;; Widens 16-bit and 32-bit floats to f64.
(def dcn_widen16 ((is16 i64) (s (ptr u16)) (o (ptr f64 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((h i64 (ptr-load-u16 s i)))
        (ptr-put-f64! o i (f32->f64 (bits->f32 (if (= is16 0) (shl h 16) (call-leaf f32_of_f16 h))))))
      (set! i (+ i 1)))
    (return 0)))
(def dcn_widen32 ((s (ptr f32)) (o (ptr f64 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-f64! o i (f32->f64 (ptr-load-f32 s i))) (set! i (+ i 1)))
    (return 0)))

;; out[i*nj + j] = c[i*ci + j*cj] + sum over k of a[i*ai + k*ak] * b[j*bj + k*bk], in f64 and in the order of k.
;; The strides select each operand's layout or its transpose.
(def dcn_gemm ((o (ptr f64 mut)) (ni i64) (nj i64) (nk i64) (c (ptr f64)) (ci i64) (cj i64)
               (a (ptr f64)) (ai i64) (ak i64) (b (ptr f64)) (bj i64) (bk i64)) -> i64
  (let ((i i64 0))
    (while (< i ni)
      (let ((j i64 0))
        (while (< j nj)
          (let ((acc f64 (ptr-load-f64 c (+ (* i ci) (* j cj)))) (k i64 0) (pa i64 (* i ai)) (pb i64 (* j bj)))
            (while (< k nk)
              (set! acc (f64+ acc (f64* (ptr-load-f64 a pa) (ptr-load-f64 b pb))))
              (set! pa (+ pa ak))
              (set! pb (+ pb bk))
              (set! k (+ k 1)))
            (ptr-put-f64! o (+ (* i nj) j) acc))
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))

;; o = a * b, and o = a * b + c.
(def dcn_mul ((o (ptr f64 mut)) (a (ptr f64)) (b (ptr f64)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-f64! o i (f64* (ptr-load-f64 a i) (ptr-load-f64 b i))) (set! i (+ i 1)))
    (return 0)))
(def dcn_muladd ((o (ptr f64 mut)) (a (ptr f64)) (b (ptr f64)) (c (ptr f64)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f64! o i (f64+ (f64* (ptr-load-f64 a i) (ptr-load-f64 b i)) (ptr-load-f64 c i)))
      (set! i (+ i 1)))
    (return 0)))

;; Adds row r[0..nj) to each of the ni rows of x, and the elementwise sum x += y.
(def dcn_add_row ((x (ptr f64 mut)) (r (ptr f64)) (ni i64) (nj i64)) -> i64
  (let ((i i64 0) (n i64 (* ni nj)))
    (while (< i n) (ptr-put-f64! x i (f64+ (ptr-load-f64 x i) (ptr-load-f64 r (urem i nj)))) (set! i (+ i 1)))
    (return 0)))
(def dcn_add ((x (ptr f64 mut)) (y (ptr f64)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-f64! x i (f64+ (ptr-load-f64 x i) (ptr-load-f64 y i))) (set! i (+ i 1)))
    (return 0)))

;; Column sums of the ni by nj matrix x, added to o.
(def dcn_col_sum ((o (ptr f64 mut)) (x (ptr f64)) (ni i64) (nj i64)) -> i64
  (let ((i i64 0) (n i64 (* ni nj)))
    (while (< i n)
      (let ((j i64 (urem i nj))) (ptr-put-f64! o j (f64+ (ptr-load-f64 o j) (ptr-load-f64 x i))))
      (set! i (+ i 1)))
    (return 0)))

;; Largest |a - b|. A NaN difference counts as infinite, so it cannot pass a tolerance check.
(def dcn_max_err ((a (ptr f64)) (b (ptr f64)) (n i64)) -> f64
  (let ((i i64 0) (m f64 0.0))
    (while (< i n)
      (let ((d f64 (f64-abs (f64- (ptr-load-f64 a i) (ptr-load-f64 b i)))))
        (if (= (f64-ne d d) 1) (return (f64/ 1.0 0.0)))
        (if (= (f64-gt d m) 1) (set! m d)))
      (set! i (+ i 1)))
    (return m)))
