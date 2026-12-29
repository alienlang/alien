;;; Reference max and min kernels for the A/B speed gate of tests/ml/cpu/m11_bug_swarm_neon2_r42_test.aln, and its test data.
;;; A NaN operand gives the quiet NaN, and +0 is above -0. The kernels use AVX2 whatever the runtime under test was built for,
;;; so they are equally fast in every build. Without AVX2 and FMA, the kernels of reduce_scalar.als take their place.

;; Looks for AVX2 and FMA, which count as missing when off is not 0. Has to run before the kernels.
(def ref_init ((off i64)) -> void (cpu-features-init! off))
;; Whether the kernels use AVX2, and whether this CPU has AVX-512.
(def ref_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))
(def ref_has_avx512 () -> i64 (return (if (cpu-has-avx512) 1 0)))

;; Maximum of the doubles with the bits a and b, as bits. As integers, the keys have the order of the numbers.
(def- max_bits ((a i64) (b i64)) -> i64
  (let ((abs i64 0x7fffffffffffffff) (inf i64 0x7ff0000000000000))
    (if (or (> (bit-and a abs) inf) (> (bit-and b abs) inf)) (return 0x7ff8000000000000))
    (return (if (> (bit-xor a (shr (sar a 63) 1)) (bit-xor b (shr (sar b 63) 1))) a b))))

;; Maximum over the rows of x, which has n columns, into d.
(def- avx2_reduce_f64 ((d (ptr f64 mut)) (x (ptr f64)) (rows i64) (n i64)) -> void (attrs avx2-fma)
  (let ((i i64 0) (row i64 n))
    (while (< i n) (put-f64! d i (load-f64 x i)) (set! i (+ i 1)))
    (while (< row (* rows n))
      (set! i 0)
      (while (<= (+ i 4) n)
        (let* ((a f64x4 (v256-loadu-f64 d i)) (b f64x4 (v256-loadu-f64 x (+ row i)))
               (abs i64x4 (v256-set1-i64 0x7fffffffffffffff)) (inf i64x4 (v256-set1-i64 0x7ff0000000000000))
               (a-nan i64x4 (v256-cmpgt-i64 (v256-and-i256 (v256-cast-f64->i256 a) abs) inf))
               (b-nan i64x4 (v256-cmpgt-i64 (v256-and-i256 (v256-cast-f64->i256 b) abs) inf))
               (m f64x4 (v256-and-f64 (v256-max-f64 a b) (v256-max-f64 b a))))
          (v256-storeu-i256 d i
            (v256-blendv-i8 (v256-cast-f64->i256 m) (v256-set1-i64 0x7ff8000000000000) (v256-or-i256 a-nan b-nan))))
        (set! i (+ i 4)))
      (while (< i n)
        (put-f64! d i (bits->f64 (call-leaf max_bits (f64->bits (load-f64 d i)) (f64->bits (load-f64 x (+ row i))))))
        (set! i (+ i 1)))
      (set! row (+ row n)))))

;; The same for floats. n is a multiple of 8.
(def- avx2_reduce_f32 ((d (ptr f32 mut)) (x (ptr f32)) (rows i64) (n i64)) -> void (attrs avx2-fma)
  (let ((i i64 0) (row i64 n))
    (while (< i n) (put-f32! d i (load-f32 x i)) (set! i (+ i 1)))
    (while (< row (* rows n))
      (set! i 0)
      (while (<= (+ i 8) n)
        (let* ((a f32x8 (v256-loadu-f32 d i)) (b f32x8 (v256-loadu-f32 x (+ row i)))
               (abs i32x8 (v256-set1-i32 0x7fffffff)) (inf i32x8 (v256-set1-i32 0x7f800000))
               (a-nan i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 a) abs) inf))
               (b-nan i32x8 (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 b) abs) inf))
               (m f32x8 (v256-and-f32 (v256-max-f32 a b) (v256-max-f32 b a))))
          (v256-storeu-i256 d i
            (v256-blendv-i8 (v256-cast-f32->i256 m) (v256-set1-i32 0x7fc00000) (v256-or-i256 a-nan b-nan))))
        (set! i (+ i 8)))
      (set! row (+ row n)))))

;; o[i] = max or min of a[i] and b[i], or of a[i] and b[0] when step is 0. n is a multiple of 4.
(def- avx2_maxmin_f64 ((is_max i64) (a (ptr f64)) (b (ptr f64)) (step i64) (o (ptr f64 mut)) (n i64)) -> void (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (let* ((x f64x4 (v256-loadu-f64 a i)) (y f64x4 (if (= step 0) (v256-set1-f64 (load-f64 b 0)) (v256-loadu-f64 b i)))
             (abs i64x4 (v256-set1-i64 0x7fffffffffffffff)) (inf i64x4 (v256-set1-i64 0x7ff0000000000000))
             (x-nan i64x4 (v256-cmpgt-i64 (v256-and-i256 (v256-cast-f64->i256 x) abs) inf))
             (y-nan i64x4 (v256-cmpgt-i64 (v256-and-i256 (v256-cast-f64->i256 y) abs) inf))
             (m f64x4 (if (= is_max 1) (v256-and-f64 (v256-max-f64 x y) (v256-max-f64 y x))
                          (v256-or-f64 (v256-min-f64 x y) (v256-min-f64 y x)))))
        (v256-storeu-i256 o i
          (v256-blendv-i8 (v256-cast-f64->i256 m) (v256-set1-i64 0x7ff8000000000000) (v256-or-i256 x-nan y-nan))))
      (set! i (+ i 4)))))

;; Sum of the row maxima of x, which has n columns. A NaN does not count for the maximum, and has_nan tells whether the last row
;; has one. The last vector of a row ends at its last element, and may overlap the one before it. n is at least 8.
(def- avx2_rowmax_sum ((x (ptr f32)) (rows i64) (n i64) (has_nan (ptr u8 mut))) -> f32 (attrs avx2-fma)
  (let ((sum f32 0.0) (row i64 0) (i i64 0))
    (while (< row rows)
      (let* ((low i32x8 (v256-set1-i32 0xff800000)) (m f32x8 (v256-cast-i256->f32 low)) (seen i32x8 (v256-setzero-i256)))
        (set! i 0)
        (while (< i n)
          (let* ((at i64 (+ (* row n) (if (<= (+ i 8) n) i (- n 8)))) (v i32x8 (v256-loadu-i256 x at))
                 (nan i32x8 (v256-cmpgt-i32 (v256-and-i256 v (v256-set1-i32 0x7fffffff)) (v256-set1-i32 0x7f800000))))
            (set! seen (v256-or-i256 seen nan))
            (set! m (v256-max-f32 m (v256-cast-i256->f32 (v256-blendv-i8 v low nan)))))
          (set! i (+ i 8)))
        (ptr-put-u8! has_nan 0 (if (= (v256-movemask-i8 seen) 0) 0 1))
        (let* ((q v128 (v128-f32x4-max (v256-extractf128-f32 m 0) (v256-extractf128-f32 m 1)))
               (h v128 (v128-f32x4-max q (v128-unpackhi-f64 q q)))
               (top f32 (f32-max (v128-extract-f32 h 0) (v128-extract-f32 h 1))))
          (set! sum (if (= row 0) top (f32+ sum top)))))
      (set! row (+ row 1)))
    (return sum)))

;; The kernels that the driver calls.
(extern-leaf scalar_reduce_f64 "scalar_reduce_f64" ((d (ptr f64 mut)) (x (ptr f64)) (rows i64) (n i64)) -> void)
(extern-leaf scalar_reduce_f32 "scalar_reduce_f32" ((d (ptr f32 mut)) (x (ptr f32)) (rows i64) (n i64)) -> void)
(extern-leaf scalar_maxmin_f64 "scalar_maxmin_f64"
  ((is_max i64) (a (ptr f64)) (b (ptr f64)) (step i64) (o (ptr f64 mut)) (n i64)) -> void)
(extern-leaf scalar_rowmax_sum "scalar_rowmax_sum" ((x (ptr f32)) (rows i64) (n i64) (has_nan (ptr u8 mut))) -> f32)
(def ref_reduce_f64 ((d (ptr f64 mut)) (x (ptr f64)) (rows i64) (n i64)) -> void
  (if (cpu-has-avx2-fma) (call-leaf avx2_reduce_f64 d x rows n) (call-leaf scalar_reduce_f64 d x rows n)))
(def ref_reduce_f32 ((d (ptr f32 mut)) (x (ptr f32)) (rows i64) (n i64)) -> void
  (if (cpu-has-avx2-fma) (call-leaf avx2_reduce_f32 d x rows n) (call-leaf scalar_reduce_f32 d x rows n)))
(def ref_maxmin_f64 ((is_max i64) (a (ptr f64)) (b (ptr f64)) (step i64) (o (ptr f64 mut)) (n i64)) -> void
  (if (cpu-has-avx2-fma) (call-leaf avx2_maxmin_f64 is_max a b step o n) (call-leaf scalar_maxmin_f64 is_max a b step o n)))
(def ref_rowmax_sum ((x (ptr f32)) (rows i64) (n i64) (has_nan (ptr u8 mut))) -> f32
  (if (cpu-has-avx2-fma) (return (call-leaf avx2_rowmax_sum x rows n has_nan)))
  (return (call-leaf scalar_rowmax_sum x rows n has_nan)))

;; The maximum of the last row, after calling the function under test for each row. The build gives the runtime's functions names
;; that start with c_. A sum would have to go through memory at each call, which takes longer than the kernel does.
(extern-leaf runtime_rowmax "c_rt_cfo_rowmax_f32" ((x i64) (n i64) (has_nan (ptr u8 mut))) -> f32)
(def runtime_rowmax_last ((x i64) (rows i64) (n i64) (has_nan (ptr u8 mut))) -> f32
  (let ((top f32 0.0) (row i64 0))
    (while (< row rows)
      (set! top (call-leaf runtime_rowmax (+ x (* 4 (* row n))) n has_nan))
      (set! row (+ row 1)))
    (return top)))

;; ---- Test data ----

;; State of the xorshift64 generator.
(static-i64 seed 88172645463325252)

;; Value number i of a data set, between -1000 and 1000 in steps of 0.001. kind 2 makes half of the values -Inf, 3 a third of
;; them a zero of either sign, 4 every second run of 64 values -Inf, and 5 one value in a hundred -Inf.
(def- next_value ((i i64) (kind i64)) -> f64
  (let ((r i64 (static-get seed)))
    (set! r (bit-xor r (shl r 13)))
    (set! r (bit-xor r (shr r 7)))
    (set! r (bit-xor r (shl r 17)))
    (static-set! seed r)
    (if (or (and (= kind 2) (= (bit-and r 1) 1)) (and (= kind 4) (= (bit-and (shr i 6) 1) 1)) (and (= kind 5) (= (urem r 100) 0)))
      (return (bits->f64 0xfff0000000000000)))
    (if (and (= kind 3) (= (urem r 3) 0)) (return (if (= (bit-and r 8) 0) (bits->f64 0x8000000000000000) 0.0)))
    (return (f64- (f64/ (i64->f64 (urem r 2000001)) 1000.0) 1000.0))))
(def fill_f64 ((x (ptr f64 mut)) (n i64) (kind i64)) -> void
  (let ((i i64 0))
    (while (< i n) (put-f64! x i (call-leaf next_value i kind)) (set! i (+ i 1)))))
(def fill_f32 ((x (ptr f32 mut)) (n i64) (kind i64)) -> void
  (let ((i i64 0))
    (while (< i n) (put-f32! x i (f64->f32 (call-leaf next_value i kind))) (set! i (+ i 1)))))
