;;; Freestanding AVX2+FMA3 loss leaves (v256, 8-lane f32). Compile with --allow-fp-simd --verify-ir.
;;; Pointer lengths count elements. Dimensions must be in [0, 2^30]. Every argument
;;; is checked before empty work; invalid calls return -1 without writes.
;;; Loss outputs are f64, gradients and log probabilities are f32. CE loss is per
;;; row, unscaled; MSE, Huber and KL losses use scale. No allocation or libc.
;;; Exact output/input alias is supported, partial alias is rejected. Loss outputs
;;; must be disjoint from all operands. Callers own the live pointer spans.
;;; In-place (grad == input) uses identical arithmetic to out-of-place and gives
;;; bit-identical results at identical speed; stats are computed before writes.
;;; Calling v256_loss_cpu_init(0) once enables the wide path; a nonzero argument
;;; disables it. Until init runs the probe word reads zero and every kernel takes
;;; the scalar path. The test harness (not the kernel) reads ALIEN_NO_AVX2=1 or yes
;;; and passes 1 to init so the fallback is forced in that child; the kernel itself
;;; never reads environment variables and only consults cpu-has-avx2-fma.
;;; ALIEN_V256_ZERO_PROBE=1 selects a harness [SKIP] for wide checks only; scalar
;;; checks still run (see test_simd_v256_loss.aln). Short MSE/Huber rows (n < 16)
;;; stay scalar to avoid dispatch overhead; other short work (n < 8 or v < 8) stays
;;; scalar. KL forward statistics are scalar; its gradient is vectorized. Kernels
;;; have no shared mutable state beyond the CPU probe word. For rows with spread
;;; >= 87, both modes compute exponentials and their sum in f64; the AVX2-enabled
;;; mode can still scale CE gradients in f32 (a single -1e4 logit at v = 1024 takes
;;; cross-entropy from about 5.0 to 14.8 ns per element).
;;;
;;; SCOPE AND ACCURACY CONTRACT:
;;; * Scope: all accuracy and path-agreement promises below assume the default
;;;   IEEE-754 floating-point environment (round to nearest, ties to even; MXCSR
;;;   FTZ and DAZ off; neither is modified by these kernels) and finite inputs
;;;   whose outputs and scaled gradients fit in binary32. The set of floating-point
;;;   exception flags is not part of the contract. Outside this scope only argument
;;;   validation and memory safety are promised.
;;; * CE and log-softmax: relative error <= 5e-6 on typical ranges (|logit| <= 40,
;;;   |scale| <= 1e20). For wide spreads (spread >= 87), both modes compute
;;;   exponentials and their sum in f64 (for example [87.0, 16 zeros] gives loss
;;;   2.633e-37, [88.0, 16 zeros] gives 9.687e-38, and [103.8, 16 zeros] gives loss
;;;   1.332e-44 while keeping 2^-149 in non-target gradients), and non-target CE exponentials are rounded to f32 before scaling;
;;;   this can make a gradient inaccurate or zero even when the scaled result is
;;;   normal (for example [104, 16 zeros], target 1, scale 1e20). The scalar exp
;;;   returns 0 for z <= -745 and +Inf for z >= 709.
;;; * MSE and Huber: f64 loss matches an f64 reference within 5e-6 relative
;;;   (absolute 1e-30 for exact zero); f32 gradients keep true f32 diff = pred -
;;;   target then one rounded multiply by scale for inputs within 2^50, falling
;;;   back to f64 for larger magnitudes so overflow is reported honestly instead
;;;   of wrapping. Gradients that overflow when rounded to f32 become signed
;;;   infinity; MSE and Huber losses are returned in f64. No <= 1 ULP promise.
;;; * KL: forward sum is scalar f64; gradient is one rounded f32 product -q * scale.
;;;   Relative error grows as O(eps / |log q|) near q = 1 where logs cancel; no tight
;;;   relative bound is promised there. Zero q contributes zero.
;;; * Denominators: relative errors divide by |want|; exact-zero wants use absolute
;;;   tolerance 1e-30. Scale: gradient scale multiplies by f32 on wide paths (loss scaled in
;;;   f64, and scalar CE scales in f64 before narrowing); finite scales up to FLT_MAX are accepted.

;; Unsigned byte spans: 1 for overlap, 0 for disjoint, -1 for invalid/wrapping spans.
;; Subtraction avoids signed ordering and overflowing end addresses.
(def v256_loss_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (if (or (< an 0) (< bn 0)) (return -1))
  (if (or (and (> an 0) (= a 0)) (and (> bn 0) (= b 0))
          (u> an (bit-not a)) (u> bn (bit-not b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return
    (cond
      ((u<= a b) (if (u< (- b a) an) 1 0))
      ((u< (- a b) bn) 1)
      (t 0))))

;; Check dimensions and every declared length before multiplying byte widths.
;; The row*col product is proven by division before any multiply, and the byte
;; widths (4 bytes per element) are capped to 2^61-1 the same way, so no
;; dimension product can overflow in 64-bit arithmetic.
(def- loss-fits ((r i64) (v i64) (len i64)) -> i64
  (if (or (< r 0) (> r 1073741824) (< v 0) (> v 1073741824)
          (< len 0) (> len 2305843009213693951)) (return 0))
  (if (and (>= r 1) (>= v 1))
    (if (or (> r (/ len v)) (> r (/ 576460752303423487 v))) (return 0)))
  (return 1))

;; Reject nonfinite scalar controls before even empty work; signed finite scales are legal.
(def- loss-scale-valid ((scale f32)) -> i64
  (return (f32-le (f32-abs scale) 3.4028234663852886e38)))

;; Odd series 2*atanh(u) = log((1+u)/(1-u)) for |u| <= 0.1716, error < 1e-13.
(def- loss-atanh2 ((u f64)) -> f64
  (let* ((u2 f64 (f64* u u)) (p f64 0.058823529411764705))
    (set! p (f64+ (f64* p u2) 0.06666666666666667))
    (set! p (f64+ (f64* p u2) 0.07692307692307693))
    (set! p (f64+ (f64* p u2) 0.09090909090909091))
    (set! p (f64+ (f64* p u2) 0.1111111111111111))
    (set! p (f64+ (f64* p u2) 0.14285714285714285))
    (set! p (f64+ (f64* p u2) 0.2))
    (set! p (f64+ (f64* p u2) 0.3333333333333333))
    (set! p (f64+ (f64* p u2) 1.0))
    (return (f64* (f64* 2.0 u) p))))

;; Freestanding log with normalized mantissa and an odd atanh series, error < 1e-13.
;; Handles NaN, infinities, zero, negatives and subnormals explicitly.
(def- loss-log ((x f64)) -> f64
  (if (not (= (f64-eq x x) 1)) (return x))
  (if (= (f64-lt x 0.0) 1) (return (bits->f64 0x7ff8000000000000)))
  (if (= (f64-eq x 0.0) 1) (return (bits->f64 0xfff0000000000000)))
  (if (= (f64-eq x (bits->f64 0x7ff0000000000000)) 1) (return x))
  (let ((b i64 (f64->bits x)) (e i64 0))
    (if (= (bit-and (shr b 52) 2047) 0)
      (progn (set! x (f64* x 18014398509481984.0)) (set! b (f64->bits x)) (set! e -54)))
    (set! e (+ e (- (bit-and (shr b 52) 2047) 1023)))
    (let ((m f64 (bits->f64 (bit-or (bit-and b 4503599627370495) 4607182418800017408))))
      (if (= (f64-gt m 1.4142135623730951) 1)
        (progn (set! m (f64* m 0.5)) (set! e (+ e 1))))
      (return (f64+ (f64* (i64->f64 e) 0.6931471805599453)
                    (call-leaf loss-atanh2 (f64/ (f64- m 1.0) (f64+ m 1.0))))))))

;; log(1 + r) for r >= 0, where forming 1 + r first would lose a small r.
(def- loss-log1p ((r f64)) -> f64
  (if (= (f64-lt r 0.41421356237309503) 1) (return (call-leaf loss-atanh2 (f64/ r (f64+ 2.0 r)))))
  (return (call-leaf loss-log (f64+ 1.0 r))))

;; Scalar exp for non-positive stable logit differences; degree-12 range reduction.
;; Smaller values than the f32 subnormal domain may be discarded by the SIMD path.
(def- loss-exp ((z f64)) -> f64
  (if (not (= (f64-eq z z) 1)) (return z))
  (if (= (f64-le z -745.0) 1) (return 0.0))
  (if (= (f64-ge z 709.0) 1) (return (bits->f64 0x7ff0000000000000)))
  (let* ((kf f64 (f64* z 1.4426950408889634))
         (k i64 (f64->i64 (if (= (f64-ge kf 0.0) 1) (f64+ kf 0.5) (f64- kf 0.5))))
         (r f64 (f64- (f64- z (f64* (i64->f64 k) 0.6931471803691238))
                      (f64* (i64->f64 k) 1.9082149292705877e-10)))
         (p f64 2.08767569878681e-9))
    (set! p (f64+ (f64* p r) 2.505210838544172e-8))
    (set! p (f64+ (f64* p r) 2.7557319223985893e-7))
    (set! p (f64+ (f64* p r) 2.755731922398589e-6))
    (set! p (f64+ (f64* p r) 2.48015873015873e-5))
    (set! p (f64+ (f64* p r) 0.0001984126984126984))
    (set! p (f64+ (f64* p r) 0.001388888888888889))
    (set! p (f64+ (f64* p r) 0.008333333333333333))
    (set! p (f64+ (f64* p r) 0.041666666666666664))
    (set! p (f64+ (f64* p r) 0.16666666666666666))
    (set! p (f64+ (f64* p r) 0.5))
    (set! p (f64+ (f64* p r) 1.0))
    (set! p (f64+ (f64* p r) 1.0))
    (if (< k -1022)
      (return (f64* (f64* p (bits->f64 (shl (+ k 2045) 52))) (bits->f64 4503599627370496))))
    (return (f64* p (bits->f64 (shl (+ k 1023) 52))))))

;; Enable (0) or disable (nonzero) the CPU probe word. See header note.
(def v256_loss_cpu_init ((off i64)) -> void
  (cpu-features-init! off))

;; Scalar maximum; NaN in any position remains visible to the exponential sum.
(def- loss-max-scalar ((x (ptr f32)) (o i64) (n i64)) -> f32
  (local-buf tmp 4)
  (let ((k i64 0))
    (while (< k n)
      (put-f32! tmp 0 (load-f32 x (+ o k)))
      (if (> (bit-and (load-u32 tmp 0) 2147483647) 2139095040)
        (return (bits->f32 2147418112)))
      (set! k (+ k 1))))
  (let ((m f32 (load-f32 x o)) (i i64 1))
    (while (< i n)
      (set! m (f32-max (load-f32 x (+ o i)) m))
      (set! i (+ i 1)))
    (return m)))

;; 1 when any lane magnitude exceeds 1e30 (bits mag 1900671690); tested with integers only.
(def- loss-row-extreme ((x (ptr f32)) (o i64) (n i64)) -> i64
  (attrs avx2-fma)
  (local-buf tmp 4)
  (let ((am i64x4 (v256-or-i256 (v256-set1-i64 2147483647) (v256-slli-i64 (v256-set1-i64 2147483647) 32)))
        (th i64x4 (v256-or-i256 (v256-set1-i64 246815957) (v256-slli-i64 (v256-set1-i64 246815957) 32)))
        (i i64 0))
    (while (<= (+ i 8) n)
      (let* ((ad i64x4 (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 x (+ o i))) am))
             (ge i64x4 (v256-add-i64 ad th)))
        (if (not (= (v256-movemask-f32 (v256-cast-i256->f32 ge)) 0)) (return 1)))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! tmp 0 (load-f32 x (+ o i)))
      (if (> (bit-and (load-u32 tmp 0) 2147483647) 1900671690) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; 1 when every lane is strictly within 87 of the row maximum, so f32 exp stays normal.
;; Rows with spread >= 87.0 use the scalar f64 path on both arms so boundary terms
;; (including exact gap 87.0) are never attenuated or zeroed by the wide live mask.
(def- loss-row-spread-ok ((x (ptr f32)) (o i64) (n i64) (top f32)) -> i64
  (let ((lim f64 (f64- (f32->f64 top) 87.0)) (i i64 0))
    (while (< i n)
      (if (= (f64-le (f32->f64 (load-f32 x (+ o i))) lim) 1) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Stable exp(x-top), optionally stored into d. Each lane keeps an f32 sum and its
;; TwoSum error, and both are widened to f64 once per row. The result is the sum minus
;; the top term, which is exactly 1, so a clear winner keeps its small terms. Full
;; 8-lane blocks are vector; the remainder runs the same vector code on a padded stack
;; buffer so no guard page is ever crossed. Because callers only enter this leaf when
;; every lane has x > top - 87.0, the live mask cutoff at -87.5 evaluates to 1.0 on
;; every active lane with zero boundary attenuation.
;; Exponent bits are formed with packed integer additions on i64 lanes: each lane
;; holds two f32 bit patterns, doubled 16x, and the products stay inside disjoint
;; 31-bit windows, so no cross-lane carry occurs. This needs AVX2 + FMA3 only.
(def- loss-exp-avx ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (attrs avx2-fma)
  (local-buf hibuf 32)
  (local-buf lobuf 32)
  (let ((vm f32x8 (v256-set1-f32 top)) (i i64 0) (sum f64 0.0)
        (top1 i64 0) (hi f32x8 (v256-setzero-f32)) (lo f32x8 (v256-setzero-f32)))
    (while (<= (+ i 8) n)
      (let* ((vx f32x8 (v256-loadu-f32 x (+ o i)))
             (raw f32x8 (v256-max-f32 (v256-set1-f32 -87.5) (v256-sub-f32 vx vm)))
             (live f32x8 (v256-min-f32 (v256-set1-f32 1.0) (v256-max-f32 (v256-setzero-f32)
               (v256-mul-f32 (v256-add-f32 raw (v256-set1-f32 87.5)) (v256-set1-f32 1000000.0)))))
             (z f32x8 (v256-max-f32 (v256-set1-f32 -87.5) raw))
             (magic f32x8 (v256-set1-f32 12582912.0))
             (q f32x8 (v256-max-f32 (v256-set1-f32 -126.0) (v256-sub-f32 (v256-add-f32 (v256-mul-f32 z (v256-set1-f32 1.4426950408889634)) magic) magic)))
             (r f32x8 (v256-sub-f32 (v256-sub-f32 z (v256-mul-f32 q (v256-set1-f32 0.693359375)))
                                     (v256-mul-f32 q (v256-set1-f32 -0.00021219444005469058))))
             (eb i32x8 (v256-cast-f32->i256 (v256-add-f32 q (v256-set1-f32 98431.0)))))
        (set! eb (v256-and-i256 eb (v256-set1-i32 65535)))
        (set! eb (v256-slli-i32 eb 16))
        (let ((p f32x8 (v256-set1-f32 0.0013888889)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.0083333333)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.0416666667)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.1666666667)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.5)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 1.0)))
          (set! p (v256-fmadd-f32 p r (v256-set1-f32 1.0)))
          (let ((e f32x8 (v256-mul-f32 live (v256-mul-f32 p (v256-cast-i256->f32 eb)))))
            (let* ((s f32x8 (v256-add-f32 hi e)) (bb f32x8 (v256-sub-f32 s hi)))
              (set! lo (v256-add-f32 lo (v256-add-f32 (v256-sub-f32 hi (v256-sub-f32 s bb)) (v256-sub-f32 e bb))))
              (set! hi s))
            (if (= store 1) (v256-storeu-f32 d (+ o i) e))))
        (set! i (+ i 8))))
    (v256-storeu-f32 hibuf 0 hi)
    (v256-storeu-f32 lobuf 0 lo)
    (set! sum 0.0)
    (set! top1 0)
    (let ((j i64 0))
      (while (< j 8)
        (let ((h f64 (f32->f64 (load-f32 hibuf (* j 4)))))
          (if (and (= top1 0) (= (f64-ge h 1.0) 1)) (progn (set! h (f64- h 1.0)) (set! top1 1)))
          (set! sum (f64+ sum h)))
        (set! j (+ j 1))))
    (let ((j i64 0))
      (while (< j 8)
        (set! sum (f64+ sum (f32->f64 (load-f32 lobuf (* j 4)))))
        (set! j (+ j 1))))
    (let ((cnt i64 (- n i)))
      (if (> cnt 0)
        (let ((j i64 0))
          (while (< j 8)
            (if (< j cnt)
              (put-f32! hibuf (* j 4) (load-f32 x (+ o (+ i j))))
              (put-f32! hibuf (* j 4) top))
            (set! j (+ j 1)))
          (let ((j2 i64 0))
            (while (< j2 8)
              (if (< j2 cnt) (put-f32! lobuf (* j2 4) 1.0) (put-f32! lobuf (* j2 4) 0.0))
              (set! j2 (+ j2 1))))
          (let* ((vx f32x8 (v256-loadu-f32 hibuf 0))
                 (raw f32x8 (v256-max-f32 (v256-set1-f32 -87.5) (v256-sub-f32 vx vm)))
                 (live f32x8 (v256-min-f32 (v256-set1-f32 1.0) (v256-max-f32 (v256-setzero-f32)
                   (v256-mul-f32 (v256-add-f32 raw (v256-set1-f32 87.5)) (v256-set1-f32 1000000.0)))))
                 (z f32x8 (v256-max-f32 (v256-set1-f32 -87.5) raw))
                 (magic f32x8 (v256-set1-f32 12582912.0))
                 (q f32x8 (v256-max-f32 (v256-set1-f32 -126.0) (v256-sub-f32 (v256-add-f32 (v256-mul-f32 z (v256-set1-f32 1.4426950408889634)) magic) magic)))
                 (r f32x8 (v256-sub-f32 (v256-sub-f32 z (v256-mul-f32 q (v256-set1-f32 0.693359375)))
                                         (v256-mul-f32 q (v256-set1-f32 -0.00021219444005469058))))
                 (eb i32x8 (v256-cast-f32->i256 (v256-add-f32 q (v256-set1-f32 98431.0)))))
            (set! eb (v256-and-i256 eb (v256-set1-i32 65535)))
            (set! eb (v256-slli-i32 eb 16))
            (let ((p f32x8 (v256-set1-f32 0.0013888889)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.0083333333)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.0416666667)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.1666666667)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 0.5)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 1.0)))
              (set! p (v256-fmadd-f32 p r (v256-set1-f32 1.0)))
              (let ((e f32x8 (v256-mul-f32 (v256-loadu-f32 lobuf 0) (v256-mul-f32 live (v256-mul-f32 p (v256-cast-i256->f32 eb))))))
                (v256-storeu-f32 hibuf 0 e))))
          (if (= store 1)
            (let ((j3 i64 0))
              (while (< j3 8)
                (if (< j3 cnt) (put-f32! d (+ o (+ i j3)) (load-f32 hibuf (* j3 4))) (set! sum sum))
                (set! j3 (+ j3 1)))))
          (let ((j4 i64 0))
            (while (< j4 8)
              (if (< j4 cnt)
                (let ((ev f64 (f32->f64 (load-f32 hibuf (* j4 4)))))
                  (if (and (= top1 0) (= (f64-eq ev 1.0) 1)) (set! top1 1) (set! sum (f64+ sum ev))))
                (set! sum sum))
              (set! j4 (+ j4 1)))))))
    (return sum)))

(def- loss-exp-scalar ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (let ((i i64 0) (sum f64 0.0) (top1 i64 0))
    (while (< i n)
      (let ((e f64 (call-leaf loss-exp (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 top)))))
        (if (and (= top1 0) (= (f64-eq e 1.0) 1)) (set! top1 1) (set! sum (f64+ sum e)))
        (if (= store 1) (put-f32! d (+ o i) (f64->f32 e))))
      (set! i (+ i 1)))
    (return sum)))

;; Affine transform d = (x - top) - logsum, with exact tail accesses. Full
;; blocks are vector; the remainder is scalar.
(def- loss-log-store-avx ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (ls f32)) -> i64
  (attrs avx2-fma)
  (let ((vm f32x8 (v256-set1-f32 top)) (vl f32x8 (v256-set1-f32 ls)) (i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 d (+ o i) (v256-sub-f32 (v256-sub-f32 (v256-loadu-f32 x (+ o i)) vm) vl))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! d (+ o i) (f32- (f32- (load-f32 x (+ o i)) top) ls))
      (set! i (+ i 1)))
    (return 0)))

;; Row-wise stable log_softmax; in-place input/output is safe because stats precede writes.
(def v256_log_softmax_f32 ((rows i64) (v i64) (dst (ptr f32 mut)) (dl i64) (x (ptr f32)) (xl i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x)
          (= (call-leaf loss-fits rows v dl) 0) (= (call-leaf loss-fits rows v xl) 0)) (return -1))
  (let ((dby i64 (* dl 4)) (xby i64 (* xl 4)))
    (if (or (< dby 0) (< xby 0)) (return -1))
    (let ((ov i64 (call-leaf v256_loss_check_overlap (ptr-addr dst) dby (ptr-addr x) xby)))
      (if (or (< ov 0) (and (not (= ov 0)) (not (= (ptr-addr dst) (ptr-addr x))))) (return -1))))
  (if (or (= rows 0) (= v 0)) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (let* ((o i64 (* r v))
             (m0 f32 (call-leaf loss-max-scalar x o v)))
        (if (and (cpu-has-avx2-fma) (> v 7) (= (call-leaf loss-row-extreme x o v) 0) (= (call-leaf loss-row-spread-ok x o v m0) 1))
          (let* ((m f32 m0)
                 (sum f64 (call-leaf loss-exp-avx x dst o v m 0)) (ls f64 (call-leaf loss-log1p sum)))
            (call-leaf loss-log-store-avx x dst o v m (f64->f32 ls)))
          (let* ((m f32 m0)
                 (sum f64 (call-leaf loss-exp-scalar x dst o v m 0)) (ls f64 (call-leaf loss-log1p sum)) (i i64 0))
            (while (< i v)
              (let ((val f64 (f64- (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 m)) ls)))
                (if (= (f64-le val -3.4028235677973366e38) 1)
                  (put-f32! dst (+ o i) (bits->f32 4286578688))
                  (put-f32! dst (+ o i) (f64->f32 val))))
              (set! i (+ i 1))))))
      (set! r (+ r 1)))
    (return 0)))

;; Multiply a row in place, or zero it without reading, no vectors live across calls.
(def- loss-scale-avx ((d (ptr f32 mut)) (o i64) (n i64) (scale f32) (clear i64)) -> i64
  (attrs avx2-fma)
  (let ((vs f32x8 (v256-set1-f32 scale)) (i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 d (+ o i)
        (if (= clear 1) (v256-setzero-f32) (v256-mul-f32 (v256-loadu-f32 d (+ o i)) vs)))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! d (+ o i) (if (= clear 1) 0.0 (f32* (load-f32 d (+ o i)) scale)))
      (set! i (+ i 1)))
    (return 0)))

;; Fused per-row CE NLL and gradient (softmax - one_hot) * scale. Ignored rows are
;; zeroed without reading logits. Every target is validated before the first write.
(def v256_cross_entropy_fwd_bwd_f32 ((rows i64) (v i64) (x (ptr f32)) (xl i64) (targets (ptr i64)) (tl i64)
                                    (ignore_index i64) (scale f32) (grad (ptr f32 mut)) (gl i64)
                                    (loss (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? targets) (ptr-null? grad) (ptr-null? loss)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v xl) 0) (= (call-leaf loss-fits rows v gl) 0)
          (< tl 0) (> tl 1152921504606846975) (< ll 0) (> ll 1152921504606846975) (< tl rows) (< ll rows)) (return -1))
  (let ((xby i64 (* xl 4)) (gby i64 (* gl 4)) (tby i64 (* tl 8)) (lby i64 (* ll 8)))
    (if (or (< xby 0) (< gby 0) (< tby 0) (< lby 0)) (return -1))
    (let ((ov i64 (call-leaf v256_loss_check_overlap (ptr-addr grad) gby (ptr-addr x) xby)))
      (if (or (< ov 0) (and (not (= ov 0)) (not (= (ptr-addr grad) (ptr-addr x))))) (return -1)))
    (if (or (!= (call-leaf v256_loss_check_overlap (ptr-addr loss) lby (ptr-addr x) xby) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr loss) lby (ptr-addr grad) gby) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr loss) lby (ptr-addr targets) tby) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr grad) gby (ptr-addr targets) tby) 0)) (return -1)))
  (let ((r i64 0))
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)))
        (if (and (!= idx ignore_index) (or (< idx 0) (>= idx v))) (return -1)))
      (set! r (+ r 1)))
    (set! r 0)
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r))
            (o i64 (* r v)))
        (if (= idx ignore_index)
          (progn
            (if (and (cpu-has-avx2-fma) (> v 7)) (call-leaf loss-scale-avx grad o v 0.0 1)
              (let ((i i64 0))
                (while (< i v) (put-f32! grad (+ o i) 0.0) (set! i (+ i 1)))))
            (put-f64! loss r 0.0))
          (let ((xt f64 (f32->f64 (load-f32 x (+ o idx))))
                (m f32 (call-leaf loss-max-scalar x o v))
                (sum f64 0.0))
            (if (and (cpu-has-avx2-fma) (> v 7) (= (call-leaf loss-row-extreme x o v) 0) (= (call-leaf loss-row-spread-ok x o v m) 1))
              (progn (set! sum (call-leaf loss-exp-avx x grad o v m 1)))
              (progn (set! sum (call-leaf loss-exp-scalar x grad o v m 1))))
            (let* ((diff f64 (f64- xt (f32->f64 m))) (ls f64 (call-leaf loss-log1p sum))
                   (all f64 (f64+ 1.0 sum)) (sf f64 (f32->f64 scale))
                   (gt f64 (f64/ (f64- (f64- (call-leaf loss-exp diff) 1.0) sum) all)))
              (if (and (cpu-has-avx2-fma) (> v 7))
                (call-leaf loss-scale-avx grad o v (f64->f32 (f64/ sf all)) 0)
                (let ((i i64 0))
                  (while (< i v)
                    (put-f32! grad (+ o i) (f64->f32 (f64* (f32->f64 (load-f32 grad (+ o i))) (f64/ sf all))))
                    (set! i (+ i 1)))))
              (put-f32! grad (+ o idx) (f64->f32 (f64* gt sf)))
              (put-f64! loss r (f64- ls diff))))))
      (set! r (+ r 1)))
    (return 0)))

;; Shared validation for elementwise loss leaves, including empty/null/overlap cases.
(def- loss-check-element ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                          (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? p) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (< n 0) (> n 1073741824) (< pl n) (> pl 2305843009213693951)
          (< ql n) (> ql 2305843009213693951) (< gl n) (> gl 2305843009213693951)
          (< ll 1) (> ll 1152921504606846975)) (return -1))
  (let ((nbp i64 (* pl 4)) (nbq i64 (* ql 4)) (nbg i64 (* gl 4)) (nbl i64 (* ll 8)))
    (if (or (< nbp 0) (< nbq 0) (< nbg 0) (< nbl 0)) (return -1))
    (let ((ovp i64 (call-leaf v256_loss_check_overlap (ptr-addr g) nbg (ptr-addr p) nbp)))
      (if (or (< ovp 0) (and (not (= ovp 0)) (not (= (ptr-addr g) (ptr-addr p))))) (return -1)))
    (let ((ovq i64 (call-leaf v256_loss_check_overlap (ptr-addr g) nbg (ptr-addr q) nbq)))
      (if (or (< ovq 0) (and (not (= ovq 0)) (not (= (ptr-addr g) (ptr-addr q))))) (return -1)))
    (if (or (!= (call-leaf v256_loss_check_overlap (ptr-addr l) nbl (ptr-addr p) nbp) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr l) nbl (ptr-addr q) nbq) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr l) nbl (ptr-addr g) nbg) 0)) (return -1)))
  (return 0))

;; 1 when f32 lanes are exact enough: every input is at most 2^50, and the residuals are
;; all zero or one is at least 2^-38, so lost tiny squares cannot matter. Inputs are
;; tested by exponent bits before subtraction, so the screen raises no overflow. A set
;; movemask bit marks a lane bad; packed i64 lanes hold two f32 patterns each, and all
;; packed adds stay below 2^32 per field so no cross-field carry occurs. The scalar
;; tails read exponent bits via a local buffer so no guard page is ever crossed.
(def- loss-element-screen ((o i64) (n i64) (p (ptr f32)) (q (ptr f32))) -> i64
  (attrs avx2-fma)
  (local-buf tmp 4)
  (let ((am i64x4 (v256-or-i256 (v256-set1-i64 2147483647) (v256-slli-i64 (v256-set1-i64 2147483647) 32)))
        (big i64x4 (v256-or-i256 (v256-set1-i64 662700031) (v256-slli-i64 (v256-set1-i64 662700031) 32)))
        (lim i64x4 (v256-or-i256 (v256-set1-i64 1400897536) (v256-slli-i64 (v256-set1-i64 1400897536) 32)))
        (limt i64x4 (v256-or-i256 (v256-set1-i64 1610612736) (v256-slli-i64 (v256-set1-i64 1610612736) 32)))
        (i i64 0) (bad i64x4 (v256-setzero-i256)) (bs i64 0))
    (while (<= (+ i 8) n)
      (set! bad (v256-or-i256 bad (v256-add-i64 (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 p (+ o i))) am) big)))
      (set! bad (v256-or-i256 bad (v256-add-i64 (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 q (+ o i))) am) big)))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! tmp 0 (load-f32 p (+ o i)))
      (let ((bp i64 (load-u32 tmp 0)))
        (if (>= (+ (bit-and bp 2147483647) 662700031) 2147483648) (return 0)))
      (put-f32! tmp 0 (load-f32 q (+ o i)))
      (let ((bq i64 (load-u32 tmp 0)))
        (if (>= (+ (bit-and bq 2147483647) 662700031) 2147483648) (return 0)))
      (set! i (+ i 1)))
    (if (not (= (v256-movemask-f32 (v256-cast-i256->f32 bad)) 0)) (return 0))
    (set! bad (v256-setzero-i256))
    (set! i 0)
    (while (<= (+ i 8) n)
      (let* ((d f32x8 (v256-sub-f32 (v256-loadu-f32 p (+ o i)) (v256-loadu-f32 q (+ o i))))
             (ad i64x4 (v256-and-i256 (v256-cast-f32->i256 d) am))
             (gt i64x4 (v256-add-i64 ad limt))
             (nz i64x4 (v256-add-i64 ad am)))
        (let ((mgt i64 (v256-movemask-f32 (v256-cast-i256->f32 gt)))
              (mnz i64 (v256-movemask-f32 (v256-cast-i256->f32 nz))))
          (if (not (= (bit-and (bit-xor mgt 255) mnz) 0)) (return 0))))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! tmp 0 (f32- (load-f32 p (+ o i)) (load-f32 q (+ o i))))
      (let ((ad i64 (bit-and (load-u32 tmp 0) 2147483647)))
        (if (and (not (= ad 0)) (< (+ ad 1610612736) 2147483648)) (return 0)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (<= (+ i 8) n)
      (let* ((d f32x8 (v256-sub-f32 (v256-loadu-f32 p (+ o i)) (v256-loadu-f32 q (+ o i))))
             (ad i64x4 (v256-and-i256 (v256-cast-f32->i256 d) am))
             (ge i64x4 (v256-add-i64 ad lim)))
        (if (not (= (v256-movemask-f32 (v256-cast-i256->f32 ge)) 0)) (return 1))
        (set! bad (v256-or-i256 bad (v256-add-i64 ad am)))
        (set! i (+ i 8))))
    (while (< i n)
      (let ((pi f32 (load-f32 p (+ o i))) (qi f32 (load-f32 q (+ o i))))
        (put-f32! tmp 0 (f32- pi qi))
        (let* ((ad i64 (bit-and (load-u32 tmp 0) 2147483647))
               (ge i64 (+ ad 1400897536)))
          (if (and (not (= ad 0)) (< (+ ad 1610612736) 2147483648)) (return 0))
          (if (>= ge 2147483648) (return 1))
          (set! bs (bit-or bs (bit-and (shr (+ ad 2147483647) 31) 1)))))
      (set! i (+ i 1)))
    (return (if (and (= (v256-movemask-f32 (v256-cast-i256->f32 bad)) 0) (= bs 0)) 1 0))))

;; Fused vector MSE or Huber. One 8-lane block is reduced to f64 at a time so
;; accumulation accuracy does not deteriorate with vector length. The tail is
;; scalar with the same f32 lane operations, hence bit-identical gradients.
(def- loss-element-avx ((o i64) (n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                        (delta f32) (scale f32) (huber i64)) -> f64
  (attrs avx2-fma)
  (local-buf bits 32)
  (let ((vd f32x8 (v256-set1-f32 delta)) (vs f32x8 (v256-set1-f32 scale))
        (vn f32x8 (v256-set1-f32 (f32-neg delta)))
        (am i64x4 (v256-or-i256 (v256-set1-i64 2147483647) (v256-slli-i64 (v256-set1-i64 2147483647) 32)))
        (i i64 0) (sum f64 0.0))
    (while (<= (+ i 8) n)
      (let* ((d f32x8 (v256-sub-f32 (v256-loadu-f32 p (+ o i)) (v256-loadu-f32 q (+ o i))))
             (li f32x8 (v256-mul-f32 d d)) (gi f32x8 (v256-add-f32 d d)))
        (if (= huber 1)
          (let* ((ad f32x8 (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 d) am)))
                 (a f32x8 (v256-min-f32 vd ad))
                 (b f32x8 (v256-max-f32 (v256-setzero-f32) (v256-sub-f32 ad vd))))
            (set! li (v256-fmadd-f32 vd b (v256-mul-f32 (v256-set1-f32 0.5) (v256-mul-f32 a a))))
            (set! gi (v256-min-f32 vd (v256-max-f32 vn d)))))
        (v256-storeu-f32 bits 0 li)
        (let ((j i64 0) (acc f64 0.0))
          (while (< j 8)
            (set! acc (f64+ acc (f32->f64 (load-f32 bits (* j 4)))))
            (set! j (+ j 1)))
          (set! sum (f64+ sum acc)))
        (v256-storeu-f32 g (+ o i) (v256-mul-f32 gi vs))
        (set! i (+ i 8))))
    (while (< i n)
      (let* ((pi f32 (load-f32 p (+ o i))) (qi f32 (load-f32 q (+ o i)))
             (diff f32 (f32- pi qi))
             (li f64 (if (= huber 1)
                  (f32->f64 (f32+ (f32* delta (f32-max 0.0 (f32- (f32-abs diff) delta)))
                                  (f32* 0.5 (f32* (f32-min delta (f32-abs diff)) (f32-min delta (f32-abs diff))))))
                  (f32->f64 (f32* diff diff))))
               (gi f32 (if (= huber 1) (f32-min delta (f32-max (f32-neg delta) diff)) (f32+ diff diff))))
          (set! sum (f64+ sum li))
          (put-f32! g (+ o i) (f32* gi scale)))
      (set! i (+ i 1)))
    (return sum)))

;; Losses use f64; each safe element's gradient uses the same f32 operations as
;; the wide path, independently of its neighbours or chunk routing.
(def- loss-element-scalar ((o i64) (n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                           (delta f32) (scale f32) (huber i64)) -> f64
  (let ((i i64 0)
        (sum f64 0.0)
        (df f64 (f32->f64 delta))
        (sf f64 (f32->f64 scale)))
    (while (< i n)
      (let* ((pi f32 (load-f32 p (+ o i))) (qi f32 (load-f32 q (+ o i)))
             (d f64 (f64- (f32->f64 pi) (f32->f64 qi)))
             (li f64 (f64* d d))
             (gi f64 (f64* 2.0 d)))
        (if (= huber 1)
          (cond
            ((not (= (f64-eq d d) 1)) (progn (set! li d) (set! gi d)))
            ((= (f64-le (f64-abs d) df) 1)
             (progn (set! li (f64* 0.5 li)) (set! gi d)))
            (t
             (progn (set! li (f64* df (f64- (f64-abs d) (f64* 0.5 df))))
                    (set! gi (if (= (f64-lt d 0.0) 1) (f64-neg df) df))))))
        (set! sum (f64+ sum li))
        (if (and (= (f32-le (f32-abs pi) 1125899906842624.0) 1)
                 (= (f32-le (f32-abs qi) 1125899906842624.0) 1))
          (let* ((diff f32 (f32- pi qi))
                 (gf f32 (if (= huber 1) (f32-min delta (f32-max (f32-neg delta) diff)) (f32+ diff diff))))
            (put-f32! g (+ o i) (f32* gf scale)))
          (put-f32! g (+ o i) (f64->f32 (f64* gi sf)))))
      (set! i (+ i 1)))
    (return sum)))

;; Run each 2048-element chunk wide when it passes the screen, else in exact f64, so
;; one extreme value does not slow the whole input.
(def- loss-element-wide ((n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                         (delta f32) (scale f32) (huber i64)) -> f64
  (attrs avx2-fma)
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let ((cnt i64 (if (< (- n i) 2048) (- n i) 2048)))
        (if (= (call-leaf loss-element-screen i cnt p q) 1)
          (set! sum (f64+ sum (call-leaf loss-element-avx i cnt p q g delta scale huber)))
          (set! sum (f64+ sum (call-leaf loss-element-scalar i cnt p q g delta scale huber))))
        (set! i (+ i cnt))))
    (return sum)))

;; Any finite scale is safe on the f32 path: a gradient is one rounded product of an
;; f32 value and scale, and the loss is scaled in f64.
;; MSE sum loss * scale and gradient 2*(pred-target)*scale, in a single pass.
(def v256_mse_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                             (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (cpu-has-avx2-fma) (>= n 16))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g 1.0 scale 0) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g 1.0 scale 0) (f32->f64 scale))))
  (return 0))

;; Huber sum loss * scale and clamped gradient, requiring finite positive delta. A
;; delta below 2^-50 uses exact f64, as delta * residual could vanish in f32.
(def v256_huber_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                               (delta f32) (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (not (= (f32-gt delta 0.0) 1)) (not (= (f32-le delta 3.4028234663852886e38) 1))
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (cpu-has-avx2-fma) (>= n 16) (= (f32-ge delta 8.881784197001252e-16) 1))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g delta scale 1) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g delta scale 1) (f32->f64 scale))))
  (return 0))

;; KL gradient with 8-lane blocks and a scalar tail. Forward stats are before this call.
(def- loss-kl-grad-avx ((q (ptr f32)) (g (ptr f32 mut)) (o i64) (n i64) (scale f32)) -> i64
  (attrs avx2-fma)
  (let ((vs f32x8 (v256-set1-f32 (f32-neg scale))) (i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 g (+ o i) (v256-mul-f32 (v256-loadu-f32 q (+ o i)) vs))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
      (set! i (+ i 1)))
    (return 0)))

;; KL forward statistics are scalar f64; only its gradient uses wide stores.
;; KL(Q||P) = sum q*(log(q)-log_p), with zero probabilities contributing zero.
;; Gradient w.r.t. log_p is -q*scale. Negative Q yields NaN; Q is not normalized.
(def v256_kl_div_fwd_bwd_f32 ((rows i64) (v i64) (logp (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                              (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? logp) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v pl) 0) (= (call-leaf loss-fits rows v ql) 0)
          (= (call-leaf loss-fits rows v gl) 0) (< ll 0) (> ll 1152921504606846975) (< ll rows)) (return -1))
  (let ((pby i64 (* pl 4)) (qby i64 (* ql 4)) (gby i64 (* gl 4)) (lby i64 (* ll 8)))
    (if (or (< pby 0) (< qby 0) (< gby 0) (< lby 0)) (return -1))
    (let ((ovp i64 (call-leaf v256_loss_check_overlap (ptr-addr g) gby (ptr-addr logp) pby)))
      (if (or (< ovp 0) (and (not (= ovp 0)) (not (= (ptr-addr g) (ptr-addr logp))))) (return -1)))
    (let ((ovq i64 (call-leaf v256_loss_check_overlap (ptr-addr g) gby (ptr-addr q) qby)))
      (if (or (< ovq 0) (and (not (= ovq 0)) (not (= (ptr-addr g) (ptr-addr q))))) (return -1)))
    (if (or (!= (call-leaf v256_loss_check_overlap (ptr-addr l) lby (ptr-addr logp) pby) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr l) lby (ptr-addr q) qby) 0)
            (!= (call-leaf v256_loss_check_overlap (ptr-addr l) lby (ptr-addr g) gby) 0)) (return -1)))
  (let ((r i64 0))
    (while (< r rows)
      (let ((i i64 0) (o i64 (* r v)) (sum f64 0.0))
        (while (< i v)
          (let ((qi f64 (f32->f64 (load-f32 q (+ o i)))))
            (if (not (= (f64-eq qi 0.0) 1))
              (set! sum (f64+ sum (f64* qi (f64- (call-leaf loss-log qi) (f32->f64 (load-f32 logp (+ o i)))))))))
          (set! i (+ i 1)))
        (if (and (cpu-has-avx2-fma) (> v 7)) (call-leaf loss-kl-grad-avx q g o v scale)
          (progn (set! i 0)
            (while (< i v)
              (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
              (set! i (+ i 1)))))
        (put-f64! l r (f64* sum (f32->f64 scale))))
      (set! r (+ r 1)))
    (return 0)))
