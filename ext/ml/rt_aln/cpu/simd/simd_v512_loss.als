;;; Freestanding AVX-512F loss leaves. Compile with --allow-fp-simd --verify-ir.
;;; Pointer lengths count elements. Dimensions must be in [0, 2^30]. Every argument
;;; is checked before empty work; invalid calls return -1 without writes.
;;; Loss outputs are f64, gradients and log probabilities are f32. CE loss is per
;;; row, unscaled; MSE, Huber and KL losses use scale. No allocation or libc.
;;; Exact output/input alias is supported, partial alias is rejected. Loss outputs
;;; must be disjoint from all operands. Callers own the live pointer spans.
;;; ALIEN_NO_AVX512=1 selects the scalar path through cpu-has-avx512.
;;; Singleton work stays scalar. KL forward statistics are scalar; its gradient
;;; is vectorized. Kernels have no shared mutable state.

;; Unsigned byte spans: 1 for overlap, 0 for disjoint, -1 for invalid/wrapping spans.
;; Subtraction avoids signed ordering and overflowing end addresses.
(def v512_loss_check_overlap ((a u64) (an i64) (b u64) (bn i64)) -> i64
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
(def- loss-fits ((r i64) (v i64) (len i64)) -> i64
  (return (if (and (>= r 0) (<= r 1073741824) (>= v 0) (<= v 1073741824)
                   (>= len 0) (<= len 2305843009213693951) (<= (* r v) len)) 1 0)))

;; Reject nonfinite scalar controls before even empty work; signed finite scales are legal.
(def- loss-scale-valid ((scale f32)) -> i64
  (return (f32-le (f32-abs scale) 3.4028234663852886e38)))

;; A mutable vector may exactly equal a source, but both spans must be valid.
(def- loss-alias ((a u64) (b u64) (n i64)) -> i64
  (let ((k i64 (call-leaf v512_loss_check_overlap a n b n)))
    (return (if (and (>= k 0) (or (= k 0) (= a b))) 1 0))))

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

;; Scalar maximum; NaN in any position remains visible to the exponential sum.
(def- loss-max-scalar ((x (ptr f32)) (o i64) (n i64)) -> f32
  (let ((m f32 (load-f32 x o)) (i i64 1))
    (while (< i n)
      (set! m (f32-max (load-f32 x (+ o i)) m))
      (set! i (+ i 1)))
    (return m)))

;; Vector maximum, with scalar tail so padding never participates in a negative row.
(def- loss-max-avx ((x (ptr f32)) (o i64) (n i64)) -> f32
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 (load-f32 x o))
  (let ((mv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0))
    (while (<= (+ i 16) n)
      (set! mv (v512-max-f32 (v512-loadu-f32 x (+ o i)) mv))
      (set! i (+ i 16)))
    (let ((m f32 (v512-reduce-max-f32 mv)))
      (while (< i n)
        (set! m (f32-max (load-f32 x (+ o i)) m))
        (set! i (+ i 1)))
      (return m))))

;; Stable exp(x-top), optionally stored into d. Each lane keeps an f32 sum and its
;; TwoSum error, and both are widened to f64 once per row. The result is the sum minus
;; the top term, which is exactly 1, so a clear winner keeps its small terms. Terms
;; below the f32 normal range, including -Inf logits, count as zero.
;; Padding is top before subtraction, so unused lanes cannot raise FP exceptions.
;; Exponent bits are formed with integer additions, requiring AVX-512F only.
(def- loss-exp-avx ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 top)
  (let ((vm f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0) (sum f64 0.0)
        (top1 i64 0) (hi f32x16 (v512-setzero-f32)) (lo f32x16 (v512-setzero-f32)))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1))
             (vx f32x16 (v512-cast-i512->f32
               (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x (+ o i)))
                              (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) vm)))))
             (raw f32x16 (v512-max-f32 (v512-set1-f32 -88.0) (v512-sub-f32 vx vm)))
             (live f32x16 (v512-min-f32 (v512-set1-f32 1.0) (v512-max-f32 (v512-setzero-f32)
               (v512-mul-f32 (v512-add-f32 raw (v512-set1-f32 87.33654475)) (v512-set1-f32 1000000.0)))))
             (z f32x16 (v512-max-f32 (v512-set1-f32 -87.33654475) raw))
             (magic f32x16 (v512-set1-f32 12582912.0))
             (q f32x16 (v512-sub-f32 (v512-add-f32 (v512-mul-f32 z (v512-set1-f32 1.4426950408889634)) magic) magic))
             (r f32x16 (v512-sub-f32 (v512-sub-f32 z (v512-mul-f32 q (v512-set1-f32 0.693359375)))
                                     (v512-mul-f32 q (v512-set1-f32 -0.00021219444005469058))))
             (eb i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-add-f32 q (v512-set1-f32 98431.0)))
                                      (v512-set1-i32 65535))))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (set! eb (v512-add-i32 eb eb))
        (let ((p f32x16 (v512-set1-f32 0.0013888889)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 0.0083333333)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 0.0416666667)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 0.1666666667)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 0.5)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 1.0)))
          (set! p (v512-fmadd-f32 p r (v512-set1-f32 1.0)))
          (let ((e f32x16 (v512-maskz-mov-f32 k (v512-mul-f32 live (v512-mul-f32 p (v512-cast-i512->f32 eb))))))
            (let* ((s f32x16 (v512-add-f32 hi e)) (bb f32x16 (v512-sub-f32 s hi)))
              (set! lo (v512-add-f32 lo (v512-add-f32 (v512-sub-f32 hi (v512-sub-f32 s bb)) (v512-sub-f32 e bb))))
              (set! hi s))
            (if (= store 1) (v512-mask-storeu-f32! k d (+ o i) e))))
        (set! i (+ i cnt))))
    (set! i 0)
    (while (< i (if (< n 16) n 16))
      (let ((h f64 (f32->f64 (v512-reduce-add-f32 (v512-maskz-mov-f32 (shl 1 i) hi)))))
        (if (and (= top1 0) (= (f64-ge h 1.0) 1)) (progn (set! h (f64- h 1.0)) (set! top1 1)))
        (set! sum (f64+ sum h)))
      (set! i (+ i 1)))
    (return (f64+ sum (f32->f64 (v512-reduce-add-f32 lo))))))

;; Scalar stable exponential sum minus its top term, with optional f32 intermediate storage for CE.
(def- loss-exp-scalar ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (let ((i i64 0) (sum f64 0.0) (top1 i64 0))
    (while (< i n)
      (let ((e f64 (call-leaf loss-exp (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 top)))))
        (if (and (= top1 0) (= (f64-eq e 1.0) 1)) (set! top1 1) (set! sum (f64+ sum e)))
        (if (= store 1) (put-f32! d (+ o i) (f64->f32 e))))
      (set! i (+ i 1)))
    (return sum)))

;; Affine transform d = (x - top) - logsum, with exact masked row-end accesses.
(def- loss-log-store-avx ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (ls f32)) -> i64
  (attrs avx512)
  (local-buf bits 8)
  (put-f32! bits 0 top)
  (put-f32! bits 4 ls)
  (let ((vm f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (vl f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 4)))) (i i64 0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)))
        (v512-mask-storeu-f32! k d (+ o i)
          (v512-sub-f32
            (v512-sub-f32
              (v512-cast-i512->f32
                (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x (+ o i)))
                               (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) vm)))) vm) vl))
        (set! i (+ i cnt))))
    (return 0)))

;; Row-wise stable log_softmax; in-place input/output is safe because stats precede writes.
(def v512_log_softmax_f32 ((rows i64) (v i64) (dst (ptr f32 mut)) (dl i64) (x (ptr f32)) (xl i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x)
          (= (call-leaf loss-fits rows v dl) 0) (= (call-leaf loss-fits rows v xl) 0)) (return -1))
  (if (= (call-leaf loss-alias (ptr-addr dst) (ptr-addr x) (* (* rows v) 4)) 0) (return -1))
  (if (or (= rows 0) (= v 0)) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (let ((o i64 (* r v)))
        (if (and (cpu-has-avx512) (> v 1))
          (let* ((m f32 (call-leaf loss-max-avx x o v))
                 (sum f64 (call-leaf loss-exp-avx x dst o v m 0)) (ls f64 (call-leaf loss-log1p sum)))
            (call-leaf loss-log-store-avx x dst o v m (f64->f32 ls)))
          (let* ((m f32 (call-leaf loss-max-scalar x o v))
                 (sum f64 (call-leaf loss-exp-scalar x dst o v m 0)) (ls f64 (call-leaf loss-log1p sum)) (i i64 0))
            (while (< i v)
              (put-f32! dst (+ o i) (f64->f32 (f64- (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 m)) ls)))
              (set! i (+ i 1))))))
      (set! r (+ r 1)))
    (return 0)))

;; Multiply a row in place, or zero it without reading, no vectors live across calls.
(def- loss-scale-avx ((d (ptr f32 mut)) (o i64) (n i64) (scale f32) (clear i64)) -> i64
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 scale)
  (let ((vs f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)))
        (if (= clear 1) (v512-mask-storeu-f32! k d (+ o i) (v512-setzero-f32))
          (v512-mask-storeu-f32! k d (+ o i) (v512-mul-f32 (v512-maskz-loadu-f32 k d (+ o i)) vs)))
        (set! i (+ i cnt))))
    (return 0)))

;; Fused per-row CE NLL and gradient (softmax - one_hot) * scale. Ignored rows are
;; zeroed without reading logits. Every target is validated before the first write.
(def v512_cross_entropy_fwd_bwd_f32 ((rows i64) (v i64) (x (ptr f32)) (xl i64) (targets (ptr i64)) (tl i64)
                                    (ignore_index i64) (scale f32) (grad (ptr f32 mut)) (gl i64)
                                    (loss (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? targets) (ptr-null? grad) (ptr-null? loss)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v xl) 0) (= (call-leaf loss-fits rows v gl) 0)
          (< tl 0) (> tl 1152921504606846975) (< ll 0) (> ll 1152921504606846975) (< tl rows) (< ll rows)) (return -1))
  (let ((nb i64 (* (* rows v) 4)) (rb i64 (* rows 8)))
    (if (or (= (call-leaf loss-alias (ptr-addr grad) (ptr-addr x) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) rb (ptr-addr x) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) rb (ptr-addr grad) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) rb (ptr-addr targets) rb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr grad) nb (ptr-addr targets) rb) 0)) (return -1)))
  (let ((r i64 0))
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)))
        (if (and (!= idx ignore_index) (or (< idx 0) (>= idx v))) (return -1)))
      (set! r (+ r 1)))
    (set! r 0)
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)) (o i64 (* r v)))
        (if (= idx ignore_index)
          (progn
            (if (and (cpu-has-avx512) (> v 1)) (call-leaf loss-scale-avx grad o v 0.0 1)
              (let ((i i64 0))
                (while (< i v) (put-f32! grad (+ o i) 0.0) (set! i (+ i 1)))))
            (put-f64! loss r 0.0))
          (let ((xt f64 (f32->f64 (load-f32 x (+ o idx)))) (m f32 0.0) (sum f64 0.0))
            (if (and (cpu-has-avx512) (> v 1))
              (progn (set! m (call-leaf loss-max-avx x o v)) (set! sum (call-leaf loss-exp-avx x grad o v m 1)))
              (progn (set! m (call-leaf loss-max-scalar x o v)) (set! sum (call-leaf loss-exp-scalar x grad o v m 1))))
            (let* ((diff f64 (f64- xt (f32->f64 m))) (ls f64 (call-leaf loss-log1p sum))
                   (all f64 (f64+ 1.0 sum)) (sf f64 (f32->f64 scale))
                   (gt f64 (f64/ (f64- (f64- (call-leaf loss-exp diff) 1.0) sum) all)))
              (if (and (cpu-has-avx512) (> v 1))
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
  (let ((nb i64 (* n 4)))
    (if (or (= (call-leaf loss-alias (ptr-addr g) (ptr-addr p) nb) 0)
            (= (call-leaf loss-alias (ptr-addr g) (ptr-addr q) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) 8 (ptr-addr p) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) 8 (ptr-addr q) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) 8 (ptr-addr g) nb) 0)) (return -1)))
  (return 0))

;; 1 when f32 lanes are exact enough: every input is at most 2^50, and the residuals are
;; all zero or one is at least 2^-38, so lost tiny squares cannot matter. Inputs are
;; tested by exponent bits before subtraction, so the screen raises no overflow. A set
;; sign bit makes a lane -1.0, else 1.0; the second loop usually stops at once.
(def- loss-element-screen ((o i64) (n i64) (p (ptr f32)) (q (ptr f32))) -> i64
  (attrs avx512)
  (let ((am i32x16 (v512-set1-i32 2147483647)) (big i32x16 (v512-set1-i32 662700031))
        (lim i32x16 (v512-set1-i32 746586111)) (sb i32x16 (v512-set1-i32 -2147483648))
        (one i32x16 (v512-set1-i32 1065353216)) (i i64 0) (bad i32x16 (v512-setzero-i512)))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)) (j i64 (+ o i)))
        (set! bad (v512-or-i512 bad (v512-add-i32 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k p j)) am) big)))
        (set! bad (v512-or-i512 bad (v512-add-i32 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k q j)) am) big)))
        (set! i (+ i cnt))))
    (if (= (f32-lt (v512-reduce-add-f32 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 bad sb) one))) 16.0) 1) (return 0))
    (set! bad (v512-setzero-i512))
    (set! i 0)
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)) (j i64 (+ o i))
             (d f32x16 (v512-sub-f32 (v512-maskz-loadu-f32 k p j) (v512-maskz-loadu-f32 k q j)))
             (ad i32x16 (v512-and-i512 (v512-cast-f32->i512 d) am)) (ge i32x16 (v512-sub-i32 lim ad)))
        (if (= (f32-lt (v512-reduce-add-f32 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 ge sb) one))) 16.0) 1) (return 1))
        (set! bad (v512-or-i512 bad (v512-add-i32 ad am)))
        (set! i (+ i cnt))))
    (return (- 1 (f32-lt (v512-reduce-add-f32 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 bad sb) one))) 16.0)))))

;; Fused vector MSE or Huber. One masked group is reduced to f64 at a time so
;; accumulation accuracy does not deteriorate with vector length.
(def- loss-element-avx ((o i64) (n i64) (p (ptr f32)) (q (ptr f32)) (g (ptr f32 mut))
                        (delta f32) (scale f32) (huber i64)) -> f64
  (attrs avx512)
  (local-buf bits 12)
  (put-f32! bits 0 delta)
  (put-f32! bits 4 scale)
  (put-f32! bits 8 (f32-neg delta))
  (let ((vd f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (vs f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 4))))
        (vn f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 8))))
        (i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1))
             (d f32x16 (v512-sub-f32 (v512-maskz-loadu-f32 k p (+ o i)) (v512-maskz-loadu-f32 k q (+ o i))))
             (li f32x16 (v512-mul-f32 d d)) (gi f32x16 (v512-add-f32 d d)))
        (if (= huber 1)
          (let* ((ad f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 d) (v512-set1-i32 2147483647))))
                 (a f32x16 (v512-min-f32 vd ad))
                 (b f32x16 (v512-max-f32 (v512-setzero-f32) (v512-sub-f32 ad vd))))
            (set! li (v512-fmadd-f32 vd b (v512-mul-f32 (v512-set1-f32 0.5) (v512-mul-f32 a a))))
            (set! gi (v512-min-f32 vd (v512-max-f32 vn d)))))
        (set! sum (f64+ sum (f32->f64 (v512-reduce-add-f32 (v512-maskz-mov-f32 k li)))))
        (v512-mask-storeu-f32! k g (+ o i) (v512-mul-f32 gi vs))
        (set! i (+ i cnt))))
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
  (attrs avx512)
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
(def v512_mse_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                             (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (cpu-has-avx512) (> n 1))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g 1.0 scale 0) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g 1.0 scale 0) (f32->f64 scale))))
  (return 0))

;; Huber sum loss * scale and clamped gradient, requiring finite positive delta. A
;; delta below 2^-50 uses exact f64, as delta * residual could vanish in f32.
(def v512_huber_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                               (delta f32) (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (= (call-leaf loss-scale-valid scale) 0)
          (not (= (f32-gt delta 0.0) 1)) (not (= (f32-le delta 3.4028234663852886e38) 1))
          (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1))
  (if (and (cpu-has-avx512) (> n 1) (= (f32-ge delta 8.881784197001252e-16) 1))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g delta scale 1) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g delta scale 1) (f32->f64 scale))))
  (return 0))

;; KL gradient with masked tails. Forward stats are computed before this call.
(def- loss-kl-grad-avx ((q (ptr f32)) (g (ptr f32 mut)) (o i64) (n i64) (scale f32)) -> i64
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 (f32-neg scale))
  (let ((vs f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)))
        (v512-mask-storeu-f32! k g (+ o i) (v512-mul-f32 (v512-maskz-loadu-f32 k q (+ o i)) vs))
        (set! i (+ i cnt))))
    (return 0)))

;; KL forward statistics are scalar f64; only its gradient uses wide stores.
;; KL(Q||P) = sum q*(log(q)-log_p), with zero probabilities contributing zero.
;; Gradient w.r.t. log_p is -q*scale. Negative Q yields NaN; Q is not normalized.
(def v512_kl_div_fwd_bwd_f32 ((rows i64) (v i64) (logp (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                              (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? logp) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v pl) 0) (= (call-leaf loss-fits rows v ql) 0)
          (= (call-leaf loss-fits rows v gl) 0) (< ll 0) (> ll 1152921504606846975) (< ll rows)) (return -1))
  (let ((nb i64 (* (* rows v) 4)) (rb i64 (* rows 8)))
    (if (or (= (call-leaf loss-alias (ptr-addr g) (ptr-addr logp) nb) 0)
            (= (call-leaf loss-alias (ptr-addr g) (ptr-addr q) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) rb (ptr-addr logp) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) rb (ptr-addr q) nb) 0)
            (!= (call-leaf v512_loss_check_overlap (ptr-addr l) rb (ptr-addr g) nb) 0)) (return -1)))
  (let ((r i64 0))
    (while (< r rows)
      (let ((i i64 0) (o i64 (* r v)) (sum f64 0.0))
        (while (< i v)
          (let ((qi f64 (f32->f64 (load-f32 q (+ o i)))))
            (if (not (= (f64-eq qi 0.0) 1))
              (set! sum (f64+ sum (f64* qi (f64- (call-leaf loss-log qi) (f32->f64 (load-f32 logp (+ o i)))))))))
          (set! i (+ i 1)))
        (if (and (cpu-has-avx512) (> v 1)) (call-leaf loss-kl-grad-avx q g o v scale)
          (progn (set! i 0)
            (while (< i v)
              (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
              (set! i (+ i 1)))))
        (put-f64! l r (f64* sum (f32->f64 scale))))
      (set! r (+ r 1)))
    (return 0)))
