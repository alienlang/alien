;;; Allocation-free binary losses, KL divergence and triplet margin loss for x86-64.
;;; Build with --allow-fp-simd. The AVX-512 path uses f32x16 input blocks, f64
;;; exponentials and guarded f32 triplet distances. No caller workspace is needed.
;;;
;;; The C ABI returns -1 for invalid arguments (no writes), 0 for scalar or empty
;;; work, and 1 for AVX-512 work. Valid empty work leaves outputs unchanged.
;;; BCE, KL and focal go directly to scalar for fewer than 16 elements, and
;;; triplet goes wide for 32 <= d <= 4096, the cutoff of the previous version.
;;; Just above it the wide path is not faster everywhere: on an AMD EPYC 9D64
;;; it was 3 to 16 % slower than scalar for d = 32 to 36 with 8 rows. On Linux the cached CPU probe
;;; honors only the exact token ALIEN_NO_AVX512=1; values such as 11, yes and
;;; the empty string do not disable it, and bare metal has no environment.
;;; All buffers must be non-null and contain the indicated elements; read-only
;;; buffers may alias, but written byte ranges must be disjoint from every
;;; other buffer. Full declared ranges are checked before empty-work returns,
;;; so a wrapping output span cannot hide behind d = 0. Dimensions are in
;;; [0, 2^30]. Inputs and BCE gradients are f32, while losses are f64: one
;;; value for BCE and KL, n values for focal, and rows for triplet.
;;;
;;; A focal target outside [0, 1] (including NaN) writes a quiet NaN for that
;;; element only; it does not change the dispatch status or other elements.
;;; KL inputs are log-probabilities, so log_p > 0, log_q > 0 (including
;;; +infinity and a positive subnormal) or NaN in either input is invalid and
;;; returns canonical quiet NaN, even where exp(log_p) is zero or rounds to
;;; zero. Zero mass against a valid log_q, including -infinity and -744,
;;; contributes exactly zero without forming 0 * infinity, while positive
;;; mass against log_q = -infinity contributes +infinity even when the mass
;;; is subnormal. The difference of logs is taken directly in f64, so no
;;; probability ratio can overflow or underflow in f32. Two infinite triplet
;;; distances also give canonical quiet NaN; on a wide row that passes the
;;; prescan and magnitude checks, a tiny computed squared distance uses a
;;; bit-equality rescan before deciding whether an f64 retry is needed.
;;;
;;; The AVX-512 exponential uses an f64 degree-14 Taylor polynomial on x/1024
;;; and ten squarings, with x clamped to [-746, 0], while scalar exp reduces
;;; by ln(2). Rounding can therefore differ between arms. Finite moderate
;;; fixtures have absolute error below 1e-5 and focal relative error below
;;; 2e-10; those are tested bounds, not universal ULP or large-sum promises.
;;; Triplet uses compensated f32 squares with a per-row f64 retry when its
;;; conservative absolute loss error bound reaches 1e-5.
;;;
;;; Scope: the accuracy and dispatch promises assume the default IEEE-754
;;; floating-point environment, with round-to-nearest-even and FTZ/DAZ off.
;;; These kernels do not change MXCSR control bits; arithmetic may set its
;;; floating-point exception status flags. Apart from the no-raise cases named
;;; here, the exact set of floating-point exception flags is not part of the
;;; contract. Quiet NaN inputs alone, nonfinite parameters including signaling
;;; NaNs, any NaN KL log_q, zero KL mass and two infinite triplet distances
;;; do not raise invalid, divide-by-zero or overflow. Signaling NaN data
;;; other than KL log_q, indeterminate differences such as infinity minus
;;; infinity inside a distance, and out-of-range BCE gradients can trap.

;; Test two half-open u64 byte ranges without signed comparisons. A range whose
;; last byte would wrap is invalid (-1), even against an empty range.
(def v512_metrics_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u< (+ a (- an 1)) a))
          (and (!= bn 0) (u< (+ b (- bn 1)) b)))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Check unsigned span ends and reject even a one-byte output/input overlap.
(def- metrics-disjoint ((out u64) (bytes u64) (src u64) (size u64)) -> i64
  (return (if (= (call-leaf v512_metrics_check_overlap out bytes src size) 0) 1 0)))

;; exp(x) on x <= 0: reduce by ln(2), evaluate on [-ln(2)/2, ln(2)/2], then
;; rescale. The second factor for subnormals postpones underflow to the last multiply.
(def- metrics-exp-neg ((x f64)) -> f64
  (if (= (f64-eq x x) 0) (return x))
  (if (= (f64-lt x -746.0) 1) (return 0.0))
  (let* ((k i64 (f64->i64 (f64- (f64* x 1.4426950408889634) 0.5)))
         (kd f64 (i64->f64 k))
         (r f64 (f64- (f64- x (f64* kd 0.6931471803691238)) (f64* kd 1.9082149292705877e-10)))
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
      (return (f64* (f64* p (bits->f64 (shl (+ k 2045) 52))) 2.2250738585072014e-308)))
    (return (f64* p (bits->f64 (shl (+ k 1023) 52))))))

;; Compute exp on a block of eight f64 values already clamped to [-746, 0].
;; A degree-14 Taylor polynomial on x/1024 (|x/1024| < 0.73) followed by ten
;; squarings avoids depending on vector lane shifts or float/int conversions.
(def- metrics-exp8 ((buf (slice u8 mut) :borrowed)) -> i64 (attrs avx512)
  (let* ((r f64x8 (v512-mul-f64 (v512-loadu-f64 buf 0) (v512-set1-f64 0.0009765625)))
         (p f64x8 (v512-set1-f64 1.1470745597729725e-11))
         (j i64 0))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 1.6059043836821613e-10)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 2.08767569878681e-9)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 2.505210838544172e-8)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 2.7557319223985893e-7)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 2.755731922398589e-6)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 2.48015873015873e-5)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.0001984126984126984)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.001388888888888889)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.008333333333333333)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.041666666666666664)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.16666666666666666)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 0.5)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 1.0)))
    (set! p (v512-fmadd-f64 p r (v512-set1-f64 1.0)))
    (while (< j 10)
      (set! p (v512-mul-f64 p p))
      (set! j (+ j 1)))
    (v512-storeu-f64! buf 0 p)
    (return 0)))

;; Mask the input before arithmetic. For binary losses take -abs(x); for KL
;; preserve x. MINPS and MAXPS signal even for quiet NaNs, so NaN lanes first
;; become zero for the exponential only and the raw input still reaches its
;; lane helper. The sign of (infinity bits - |x| bits) picks those lanes, and
;; exact 2^23 addition expands that sign to a mask without a vector compare.
;; The two 96-byte output chunks each hold eight raw inputs (32 bytes) and
;; eight f64 exponentials (64 bytes); the last 64 bytes are scratch.
(def- metrics-prepare-exp ((x (ptr f32)) (i i64) (count i64) (binary i64) (buf (slice u8 mut) :borrowed)) -> i64
  (attrs avx512)
  (if (< (len buf) 256) (return -1))
  (let* ((mask i64 (- (shl 1 count) 1))
         (raw f32x16 (v512-maskz-loadu-f32 mask x i))
         (bits i32x16 (v512-cast-f32->i512 raw))
         (sign i32x16 (v512-or-i512 (v512-and-i512 (v512-sub-i32 (v512-set1-i32 0x7f800000)
                                                                  (v512-and-i512 bits (v512-set1-i32 0x7fffffff)))
                                                   (v512-set1-i32 0x80000000))
                                     (v512-set1-i32 0x3f000000)))
         (flag f32x16 (v512-add-f32 (v512-sub-f32 (v512-set1-f32 0.5) (v512-cast-i512->f32 sign))
                                    (v512-set1-f32 8388608.0)))
         (nan i32x16 (v512-sub-i32 (v512-setzero-i512)
                                    (v512-and-i512 (v512-cast-f32->i512 flag) (v512-set1-i32 1))))
         (v f32x16 (v512-cast-i512->f32 (v512-and-i512 bits (v512-xor-i512 nan (v512-set1-i32 -1))))))
    (v512-storeu-f32! buf 0 raw)
    (if (> count 8) (v512-mask-storeu-f32! 65280 buf 64 raw))
    (if (= binary 1)
      (set! v (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 v) (v512-set1-i32 0x80000000))))
      (set! v (v512-min-f32 (v512-setzero-f32) v)))
    (v512-storeu-f32! buf 192 (v512-max-f32 (v512-set1-f32 -746.0) v)))
  (put-f64! buf 32 (f32->f64 (load-f32 buf 192)))
  (put-f64! buf 40 (f32->f64 (load-f32 buf 196)))
  (put-f64! buf 48 (f32->f64 (load-f32 buf 200)))
  (put-f64! buf 56 (f32->f64 (load-f32 buf 204)))
  (put-f64! buf 64 (f32->f64 (load-f32 buf 208)))
  (put-f64! buf 72 (f32->f64 (load-f32 buf 212)))
  (put-f64! buf 80 (f32->f64 (load-f32 buf 216)))
  (put-f64! buf 88 (f32->f64 (load-f32 buf 220)))
  (slice-sub lo buf 32 64)
  (call-leaf metrics-exp8 lo)
  (if (> count 8)
    (progn
      (put-f64! buf 128 (f32->f64 (load-f32 buf 224)))
      (put-f64! buf 136 (f32->f64 (load-f32 buf 228)))
      (put-f64! buf 144 (f32->f64 (load-f32 buf 232)))
      (put-f64! buf 152 (f32->f64 (load-f32 buf 236)))
      (put-f64! buf 160 (f32->f64 (load-f32 buf 240)))
      (put-f64! buf 168 (f32->f64 (load-f32 buf 244)))
      (put-f64! buf 176 (f32->f64 (load-f32 buf 248)))
      (put-f64! buf 184 (f32->f64 (load-f32 buf 252)))
      (slice-sub hi buf 128 64)
      (call-leaf metrics-exp8 hi)))
  (return 0))

;; log1p(x) on [-0.5, 1] using 2 * atanh(x / (2 + x)). The argument has
;; magnitude at most 1/3, so truncating after the 29th power costs less than 2e-16.
;; For tiny x, avoid dividing a subnormal by two before doubling it again.
(def- metrics-log1p ((x f64)) -> f64
  (if (= (f64-lt (f64-abs x) 1e-8) 1) (return (f64* x (f64- 1.0 (f64* 0.5 x)))))
  (let* ((u f64 (f64/ x (f64+ 2.0 x))) (v f64 (f64* u u)) (p f64 0.034482758620689655))
    (set! p (f64+ (f64* p v) 0.037037037037037035))
    (set! p (f64+ (f64* p v) 0.04))
    (set! p (f64+ (f64* p v) 0.043478260869565216))
    (set! p (f64+ (f64* p v) 0.047619047619047616))
    (set! p (f64+ (f64* p v) 0.05263157894736842))
    (set! p (f64+ (f64* p v) 0.058823529411764705))
    (set! p (f64+ (f64* p v) 0.06666666666666667))
    (set! p (f64+ (f64* p v) 0.07692307692307693))
    (set! p (f64+ (f64* p v) 0.09090909090909091))
    (set! p (f64+ (f64* p v) 0.1111111111111111))
    (set! p (f64+ (f64* p v) 0.14285714285714285))
    (set! p (f64+ (f64* p v) 0.2))
    (set! p (f64+ (f64* p v) 0.3333333333333333))
    (return (f64* (f64+ u u) (f64+ 1.0 (f64* p v))))))

;; log(x) for positive normal f64: split x into a power of two and a mantissa.
(def- metrics-log ((x f64)) -> f64
  (let* ((bits i64 (f64->bits x))
         (k i64 (- (shr bits 52) 1023))
         (m f64 (bits->f64 (bit-or (bit-and bits 0x000fffffffffffff) 0x3ff0000000000000))))
    (return (f64+ (f64* (i64->f64 k) 0.6931471805599453) (call-leaf metrics-log1p (f64- m 1.0))))))

;; Shared stable BCE term, including the exact limiting loss for correct infinities.
(def- metrics-bce-value ((az f64) (cost f64) (soft f64)) -> f64
  (return (f64+ (if (= (f64-eq cost 0.0) 1) 0.0 (f64* az cost)) soft)))

;; Write one BCE gradient and return its loss. Use the small sigmoid branch
;; directly, so a correct positive logit does not lose its gradient to 1 - 1.
;; Wide exp substitutes a numeric value for NaN logits, but both outputs must
;; still propagate the raw logit even when the target would make cost zero.
(def- metrics-bce-lane ((g (ptr f32 mut)) (i i64) (z f64) (y f64) (e f64) (scale f64)) -> f64
  (if (= (f64-eq z z) 0)
    (progn (ptr-put-f32! g i (f64->f32 z)) (return z)))
  (let* ((pos i64 (f64-ge z 0.0)) (cost f64 (if (= pos 1) (f64- 1.0 y) y))
         (small f64 (f64/ e (f64+ 1.0 e)))
         (grad f64 (if (= pos 1) (f64- cost small) (f64- small cost))))
    (ptr-put-f32! g i (f64->f32 (f64* grad scale)))
    (return (call-leaf metrics-bce-value (f64-abs z) cost (call-leaf metrics-log1p e)))))

;; Use the small probability directly at either end of [0, 1]. In particular,
;; a tiny correct-class mass must not round away when raised to a large gamma.
(def- metrics-focal-logerr ((az f64) (cost f64) (correct f64) (e f64) (soft f64)) -> f64
  (if (= (f64-eq cost 0.0) 1) (return (f64-neg (f64+ az soft))))
  (if (= (f64-eq correct 0.0) 1) (return (f64-neg soft)))
  (if (= (f64-le correct 0.5) 1)
    (let* ((small f64 (f64/ e (f64+ 1.0 e)))
           (pt f64 (f64+ correct (f64* (f64- cost correct) small))))
      (return (call-leaf metrics-log1p (f64-neg pt)))))
  (return (f64- (call-leaf metrics-log (f64+ cost (f64* correct e))) soft)))

;; Scale the BCE before applying modulation. For tiny factors, move 512 binary
;; exponents from the loss to the exponential to avoid premature underflow.
(def- metrics-focal-lane ((z f64) (y f64) (e f64) (alpha f64) (gamma f64)) -> f64
  (if (or (= (f64-eq y y) 0) (= (f64-lt y 0.0) 1) (= (f64-gt y 1.0) 1))
    (return (bits->f64 0x7ff8000000000000)))
  (if (= (f64-eq z z) 0) (return z))
  (let* ((az f64 (f64-abs z)) (neg f64 (f64- 1.0 y)) (pos i64 (f64-ge z 0.0))
         (cost f64 (if (= pos 1) neg y)) (correct f64 (if (= pos 1) y neg))
         (weight f64 (f64+ (f64* alpha y) (f64* (f64- 1.0 alpha) neg))))
    (if (= (f64-eq weight 0.0) 1) (return 0.0))
    ;; At either infinite logit, positive cost implies positive modulation in
    ;; real arithmetic, even when that modulation would round to binary64 zero.
    (if (= (f64->bits az) 0x7ff0000000000000)
      (return (if (= (f64-eq cost 0.0) 1) 0.0 (f64* weight az))))
    (let* ((soft f64 (call-leaf metrics-log1p e))
           (scaled f64 (f64* weight (f64+ (f64* az cost) soft))))
      (if (= (f64-eq gamma 0.0) 1) (return scaled))
      (let ((power f64 (f64* gamma (call-leaf metrics-focal-logerr az cost correct e soft))))
        (if (= (f64-lt power -700.0) 1)
          (return (f64* (f64* scaled (bits->f64 0x1ff0000000000000))
                        (call-leaf metrics-exp-neg (f64+ power 354.891356446692)))))
        (return (f64* scaled (call-leaf metrics-exp-neg power)))))))

;; Scalar BCE loop, used on hosts without the AVX-512 contract.
(def- metrics-bce-scalar ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (n i64) (scale f64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (set! sum (f64+ sum (call-leaf metrics-bce-lane g i v (f32->f64 (ptr-load-f32 y i)) e scale))))
      (set! i (+ i 1)))
    (return sum)))

;; Finish eight or fewer exponentiated lanes. Fixed scratch offsets keep
;; stack-slot provenance visible to the verifier after register allocation.
(def- metrics-bce-chunk ((g (ptr f32 mut)) (y (ptr f32)) (i i64) (n i64) (buf (slice u8))
                         (scale f64) (sum f64)) -> f64
  (if (< (len buf) 96) (return (bits->f64 0x7ff8000000000000)))
  (let ((s f64 sum))
    (if (> n 0) (set! s (f64+ s (call-leaf metrics-bce-lane g i (f32->f64 (load-f32 buf 0)) (f32->f64 (ptr-load-f32 y i)) (load-f64 buf 32) scale))))
    (if (> n 1) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 1) (f32->f64 (load-f32 buf 4)) (f32->f64 (ptr-load-f32 y (+ i 1))) (load-f64 buf 40) scale))))
    (if (> n 2) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 2) (f32->f64 (load-f32 buf 8)) (f32->f64 (ptr-load-f32 y (+ i 2))) (load-f64 buf 48) scale))))
    (if (> n 3) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 3) (f32->f64 (load-f32 buf 12)) (f32->f64 (ptr-load-f32 y (+ i 3))) (load-f64 buf 56) scale))))
    (if (> n 4) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 4) (f32->f64 (load-f32 buf 16)) (f32->f64 (ptr-load-f32 y (+ i 4))) (load-f64 buf 64) scale))))
    (if (> n 5) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 5) (f32->f64 (load-f32 buf 20)) (f32->f64 (ptr-load-f32 y (+ i 5))) (load-f64 buf 72) scale))))
    (if (> n 6) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 6) (f32->f64 (load-f32 buf 24)) (f32->f64 (ptr-load-f32 y (+ i 6))) (load-f64 buf 80) scale))))
    (if (> n 7) (set! s (f64+ s (call-leaf metrics-bce-lane g (+ i 7) (f32->f64 (load-f32 buf 28)) (f32->f64 (ptr-load-f32 y (+ i 7))) (load-f64 buf 88) scale))))
    (return s)))

;; Borrow the second half only for the call; do not carry a derived frame pointer around the loop.
(def- metrics-bce-high ((g (ptr f32 mut)) (y (ptr f32)) (i i64) (n i64) (buf (slice u8))
                        (scale f64) (sum f64)) -> f64
  (slice-sub hi buf 96 96)
  (return (call-leaf metrics-bce-chunk g y i n hi scale sum)))

;; Own the scratch for one block. Keeping the local buffer out of the loop
;; preserves its stack-slot provenance for the verifier at -Os as well.
(def- metrics-bce-block ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (i i64) (count i64)
                         (scale f64) (sum f64)) -> f64 (attrs avx512)
  (local-buf buf 256)
  (call-leaf metrics-prepare-exp z i count 1 buf)
  (let ((s f64 (call-leaf metrics-bce-chunk g y i count buf scale sum)))
    (if (> count 8) (return (call-leaf metrics-bce-high g y (+ i 8) (- count 8) buf scale s)))
    (return s)))

;; Batch the shared BCE exponential in 16 input lanes; sum only active losses.
(def- metrics-bce-wide ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (n i64) (scale f64)) -> f64 (attrs avx512)
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (set! sum (call-leaf metrics-bce-block z y g i (if (< (- n i) 16) (- n i) 16) scale sum))
      (set! i (+ i 16)))
    (return sum)))

;; BCE with labels in [0, 1]. mean = 0 selects sum, mean = 1 selects mean;
;; scale is applied only to gradients (pass 1/n to scale a mean gradient).
(def v512_bce_with_logits_fwd_bwd_f32 ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (out (ptr f64 mut))
                                      (n i64) (mean i64) (scale f32)) -> i64
  (if (or (ptr-null? z) (ptr-null? y) (ptr-null? g) (ptr-null? out)
          (< n 0) (> n 1073741824) (< mean 0) (> mean 1)
          (>= (bit-and (f32->bits scale) 0x7fffffff) 0x7f800000))
    (return -1))
  (let* ((bytes i64 (* n 4)) (za u64 (ptr-addr z)) (ya u64 (ptr-addr y))
         (ga u64 (ptr-addr g)) (oa u64 (ptr-addr out)))
    (if (or (= (call-leaf metrics-disjoint ga bytes za bytes) 0)
            (= (call-leaf metrics-disjoint ga bytes ya bytes) 0)
            (= (call-leaf metrics-disjoint oa 8 za bytes) 0)
            (= (call-leaf metrics-disjoint oa 8 ya bytes) 0)
            (= (call-leaf metrics-disjoint oa 8 ga bytes) 0))
      (return -1)))
  (if (= n 0) (return 0))
  (let ((sum f64 0.0) (path i64 0) (div f64 (if (= mean 1) (i64->f64 n) 1.0)))
    (if (and (>= n 16) (cpu-has-avx512))
      (progn (set! sum (call-leaf metrics-bce-wide z y g n (f32->f64 scale))) (set! path 1))
      (set! sum (call-leaf metrics-bce-scalar z y g n (f32->f64 scale))))
    (ptr-put-f64! out 0 (f64/ sum div))
    (return path)))

;; One KL term. Reject log_p > 0, log_q > 0, or NaN in either input. Check q
;; through raw binary32 bits so a signaling NaN returns quiet NaN without
;; raising FE_INVALID; valid zero mass still skips 0 * (-inf).
(def- metrics-kl-lane ((p f64) (q (ptr f32)) (i i64) (e f64)) -> f64
  (let* ((qf f32 (ptr-load-f32 q i))
         (qb i64 (bit-and (f32->bits qf) 0xffffffff)))
    (if (or (= (f64-eq p p) 0) (= (f64-gt p 0.0) 1)
            (and (> qb 0) (< qb 0x80000000)) (> qb 0xff800000))
      (return (bits->f64 0x7ff8000000000000)))
    (if (= (f64-eq e 0.0) 1) (return 0.0))
    (return (f64* e (f64- p (f32->f64 qf))))))

;; Scalar KL reduction with the same domain and zero-mass checks as SIMD.
(def- metrics-kl-scalar ((p (ptr f32)) (q (ptr f32)) (n i64)) -> f64
  (let ((sum f64 0.0) (i i64 0))
    (while (< i n)
      (let* ((x f64 (f32->f64 (ptr-load-f32 p i)))
             (e f64 (if (= (f64-eq x x) 0) x
                      (call-leaf metrics-exp-neg (if (= (f64-lt x 0.0) 1) x 0.0)))))
        (set! sum (f64+ sum (call-leaf metrics-kl-lane x q i e))))
      (set! i (+ i 1)))
    (return sum)))

;; Read only active terms, with fixed offsets for the scratch operands.
(def- metrics-kl-chunk ((q (ptr f32)) (i i64) (n i64) (buf (slice u8)) (sum f64)) -> f64
  (if (< (len buf) 96) (return (bits->f64 0x7ff8000000000000)))
  (let ((s f64 sum))
    (if (> n 0) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 0)) q i (load-f64 buf 32)))))
    (if (> n 1) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 4)) q (+ i 1) (load-f64 buf 40)))))
    (if (> n 2) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 8)) q (+ i 2) (load-f64 buf 48)))))
    (if (> n 3) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 12)) q (+ i 3) (load-f64 buf 56)))))
    (if (> n 4) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 16)) q (+ i 4) (load-f64 buf 64)))))
    (if (> n 5) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 20)) q (+ i 5) (load-f64 buf 72)))))
    (if (> n 6) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 24)) q (+ i 6) (load-f64 buf 80)))))
    (if (> n 7) (set! s (f64+ s (call-leaf metrics-kl-lane (f32->f64 (load-f32 buf 28)) q (+ i 7) (load-f64 buf 88)))))
    (return s)))

;; Borrow the high half just for its reduction.
(def- metrics-kl-high ((q (ptr f32)) (i i64) (n i64) (buf (slice u8)) (sum f64)) -> f64
  (slice-sub hi buf 96 96)
  (return (call-leaf metrics-kl-chunk q i n hi sum)))

;; Own the scratch for one block, as the BCE block does for -Os provenance.
(def- metrics-kl-block ((p (ptr f32)) (q (ptr f32)) (i i64) (count i64) (sum f64)) -> f64 (attrs avx512)
  (local-buf buf 256)
  (call-leaf metrics-prepare-exp p i count 0 buf)
  (let ((s f64 (call-leaf metrics-kl-chunk q i count buf sum)))
    (if (> count 8) (return (call-leaf metrics-kl-high q (+ i 8) (- count 8) buf s)))
    (return s)))

;; Vectorize exponentiation, then let each lane classify its own log_q.
(def- metrics-kl-wide ((p (ptr f32)) (q (ptr f32)) (n i64)) -> f64 (attrs avx512)
  (let ((sum f64 0.0) (i i64 0))
    (while (< i n)
      (set! sum (call-leaf metrics-kl-block p q i (if (< (- n i) 16) (- n i) 16) sum))
      (set! i (+ i 16)))
    (return sum)))

;; Sum exp(log_p) * (log_p - log_q), with f64 exponential and accumulation.
(def v512_kl_div_log_probs_f32 ((p (ptr f32)) (q (ptr f32)) (out (ptr f64 mut)) (n i64)) -> i64
  (if (or (ptr-null? p) (ptr-null? q) (ptr-null? out) (< n 0) (> n 1073741824)) (return -1))
  (if (or (= (call-leaf metrics-disjoint (ptr-addr out) 8 (ptr-addr p) (* n 4)) 0)
          (= (call-leaf metrics-disjoint (ptr-addr out) 8 (ptr-addr q) (* n 4)) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512))
    (progn (ptr-put-f64! out 0 (call-leaf metrics-kl-wide p q n)) (return 1)))
  (ptr-put-f64! out 0 (call-leaf metrics-kl-scalar p q n))
  (return 0))

;; Evaluate focal loss one element at a time on the fallback path.
(def- metrics-focal-scalar ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f64) (gamma f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (ptr-put-f64! out i (call-leaf metrics-focal-lane v (f32->f64 (ptr-load-f32 y i)) e alpha gamma)))
      (set! i (+ i 1)))
    (return 0)))

;; Write only active focal outputs, using fixed offsets for scratch operands.
(def- metrics-focal-chunk ((out (ptr f64 mut)) (y (ptr f32)) (i i64) (n i64) (buf (slice u8))
                           (alpha f64) (gamma f64)) -> i64
  (if (< (len buf) 96) (return -1))
  (if (> n 0) (ptr-put-f64! out i (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 0)) (f32->f64 (ptr-load-f32 y i)) (load-f64 buf 32) alpha gamma)))
  (if (> n 1) (ptr-put-f64! out (+ i 1) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 4)) (f32->f64 (ptr-load-f32 y (+ i 1))) (load-f64 buf 40) alpha gamma)))
  (if (> n 2) (ptr-put-f64! out (+ i 2) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 8)) (f32->f64 (ptr-load-f32 y (+ i 2))) (load-f64 buf 48) alpha gamma)))
  (if (> n 3) (ptr-put-f64! out (+ i 3) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 12)) (f32->f64 (ptr-load-f32 y (+ i 3))) (load-f64 buf 56) alpha gamma)))
  (if (> n 4) (ptr-put-f64! out (+ i 4) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 16)) (f32->f64 (ptr-load-f32 y (+ i 4))) (load-f64 buf 64) alpha gamma)))
  (if (> n 5) (ptr-put-f64! out (+ i 5) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 20)) (f32->f64 (ptr-load-f32 y (+ i 5))) (load-f64 buf 72) alpha gamma)))
  (if (> n 6) (ptr-put-f64! out (+ i 6) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 24)) (f32->f64 (ptr-load-f32 y (+ i 6))) (load-f64 buf 80) alpha gamma)))
  (if (> n 7) (ptr-put-f64! out (+ i 7) (call-leaf metrics-focal-lane (f32->f64 (load-f32 buf 28)) (f32->f64 (ptr-load-f32 y (+ i 7))) (load-f64 buf 88) alpha gamma)))
  (return 0))

;; Borrow the high half just for its stores.
(def- metrics-focal-high ((out (ptr f64 mut)) (y (ptr f32)) (i i64) (n i64) (buf (slice u8))
                          (alpha f64) (gamma f64)) -> i64
  (slice-sub hi buf 96 96)
  (return (call-leaf metrics-focal-chunk out y i n hi alpha gamma)))

;; Own the scratch for one block, as the BCE block does for -Os provenance.
(def- metrics-focal-block ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (i i64) (count i64)
                           (alpha f64) (gamma f64)) -> i64 (attrs avx512)
  (local-buf buf 256)
  (call-leaf metrics-prepare-exp z i count 1 buf)
  (call-leaf metrics-focal-chunk out y i count buf alpha gamma)
  (if (> count 8) (call-leaf metrics-focal-high out y (+ i 8) (- count 8) buf alpha gamma))
  (return 0))

;; Batch the logistic exponential, then finish the focal power on active lanes.
(def- metrics-focal-wide ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f64) (gamma f64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (< i n)
      (call-leaf metrics-focal-block z y out i (if (< (- n i) 16) (- n i) 16) alpha gamma)
      (set! i (+ i 16)))
    (return 1)))

;; Binary focal loss per element. Alpha weights y = 1; 1 - alpha weights y = 0.
;; For soft labels use the linear blends for both p_t and alpha_t. Nonfinite
;; parameters are rejected by their bits first, so a signaling NaN parameter
;; returns -1 instead of trapping in a floating-point comparison.
(def v512_focal_loss_with_logits_f32 ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f32)
                                      (gamma f32)) -> i64
  (if (or (ptr-null? z) (ptr-null? y) (ptr-null? out) (< n 0) (> n 1073741824)
          (>= (bit-and (f32->bits alpha) 0x7fffffff) 0x7f800000)
          (= (f32-ge alpha 0.0) 0) (= (f32-le alpha 1.0) 0)
          (>= (bit-and (f32->bits gamma) 0x7fffffff) 0x7f800000) (= (f32-ge gamma 0.0) 0))
    (return -1))
  (if (or (= (call-leaf metrics-disjoint (ptr-addr out) (* n 8) (ptr-addr z) (* n 4)) 0)
          (= (call-leaf metrics-disjoint (ptr-addr out) (* n 8) (ptr-addr y) (* n 4)) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 16) (cpu-has-avx512))
    (return (call-leaf metrics-focal-wide z y out n (f32->f64 alpha) (f32->f64 gamma))))
  (return (call-leaf metrics-focal-scalar z y out n (f32->f64 alpha) (f32->f64 gamma))))

;; Hinge with NaN propagation instead of clamping an unordered value to zero.
;; An ordered comparison replaces MAXSD, which signals even for a quiet NaN.
;; Two infinite distances are indeterminate, so name that canonical quiet NaN
;; instead of forming infinity minus infinity for a defined result.
(def- metrics-hinge ((ap f64) (an f64) (margin f64)) -> f64
  (if (and (= (f64->bits ap) 0x7ff0000000000000) (= (f64->bits an) 0x7ff0000000000000))
    (return (bits->f64 0x7ff8000000000000)))
  (let ((loss f64 (f64+ (f64- (f64-sqrt ap) (f64-sqrt an)) margin)))
    (return (if (= (f64-lt loss 0.0) 1) 0.0 loss))))

;; Widen before subtraction and preserve scalar summation order on row retries.
(def- metrics-triplet-row64 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64) (margin f64)) -> f64
  (let ((i i64 start) (ap f64 0.0) (an f64 0.0))
    (while (< i end)
      (let* ((x f64 (f32->f64 (ptr-load-f32 a i)))
             (dp f64 (f64- x (f32->f64 (ptr-load-f32 p i))))
             (dn f64 (f64- x (f32->f64 (ptr-load-f32 n i)))))
        (set! ap (f64+ ap (f64* dp dp)))
        (set! an (f64+ an (f64* dn dn))))
      (set! i (+ i 1)))
    (return (call-leaf metrics-hinge ap an margin))))

;; Evaluate all rows in f64 when SIMD is unavailable or the width is small.
(def- metrics-triplet-scalar ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                              (d i64) (margin f64)) -> i64
  (let ((row i64 0))
    (while (< row rows)
      (let ((start i64 (* row d)))
        (ptr-put-f64! out row (call-leaf metrics-triplet-row64 a p n start (+ start d) margin)))
      (set! row (+ row 1)))
    (return 0)))

;; Test bit equality over one row of at least 16 features. This runs only
;; after a squared distance came out tiny, where halving may have rounded a
;; nonzero subnormal difference to zero, so the vector sum alone cannot tell
;; exact zero from underflow. Opposite-signed zeros fail the bit-equality test
;; and take the f64 retry; raw input lanes are only bitcast, while the final
;; reduction operates on finite +1/-1 markers.
(def- metrics-triplet-equal ((a (ptr f32)) (b (ptr f32)) (start i64) (end i64)) -> i64 (attrs avx512)
  (let ((i i64 start) (bad i32x16 (v512-setzero-i512)))
    (while (<= i (- end 16))
      (set! bad (v512-or-i512 bad (v512-xor-i512 (v512-cast-f32->i512 (v512-loadu-f32 a i))
                                                  (v512-cast-f32->i512 (v512-loadu-f32 b i)))))
      (set! i (+ i 16)))
    ;; Equality is idempotent, so one overlapping block at the row end covers
    ;; the tail without a scalar loop or a read into the next row.
    (if (< i end)
      (set! bad (v512-or-i512 bad (v512-xor-i512 (v512-cast-f32->i512 (v512-loadu-f32 a (- end 16)))
                                                  (v512-cast-f32->i512 (v512-loadu-f32 b (- end 16)))))))
    ;; A lane differs exactly when bad or its negation carries the sign bit.
    ;; Encode that sign as +1 or -1, then let the maximum report any lane.
    (let ((mark i32x16 (v512-xor-i512 (v512-and-i512 (v512-or-i512 bad (v512-sub-i32 (v512-setzero-i512) bad))
                                                      (v512-set1-i32 0x80000000))
                                       (v512-set1-i32 0xbf800000))))
      (return (if (= (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32 mark))) 0x3f800000) 0 1)))))

;; Sum half-distance squares in registers; return f64 bits or -1 for a retry.
;; An integer prescan sends NaN, infinity and inputs above 2^59 to the exact
;; row before any floating-point lane work, so MINPS cannot signal a quiet
;; NaN. The bound also keeps the sum of 256 half-difference squares at most
;; 2^126. Large
;; differences inside the bound still retry through the magnitude check, and
;; large cancelling inputs simply take the exact row. A masked final block
;; is exactly a full block whose inactive differences are zero, so the
;; full-block error bound covers every tail and no lane sees over 256 terms.
(def- metrics-triplet-row32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64) (margin f64)) -> i64
  (attrs avx512)
  (let ((i i64 start) (ap f32x16 (v512-setzero-f32)) (an f32x16 (v512-setzero-f32))
        (ep f32x16 (v512-setzero-f32)) (en f32x16 (v512-setzero-f32)) (mag f32x16 (v512-setzero-f32))
        (bad i32x16 (v512-setzero-i512)) (half f32x16 (v512-set1-f32 0.5))
        (lim i32x16 (v512-set1-i32 0x5d000000)) (abs-bits i32x16 (v512-set1-i32 0x7fffffff)))
    ;; Absolute bits order like nonnegative integers, and 2^59 is 0x5d000000.
    ;; Any lane above the bound leaves a negative difference in bad.
    (while (<= i (- end 16))
      (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 a i)) abs-bits))))
      (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p i)) abs-bits))))
      (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 n i)) abs-bits))))
      (set! i (+ i 16)))
    ;; The check is idempotent, so an overlapping end block covers the tail.
    (if (< i end)
      (progn
        (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 a (- end 16))) abs-bits))))
        (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (- end 16))) abs-bits))))
        (set! bad (v512-or-i512 bad (v512-sub-i32 lim (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 n (- end 16))) abs-bits))))))
    (if (= (f32->bits (v512-reduce-max-f32 (v512-cast-i512->f32
              (v512-xor-i512 (v512-and-i512 bad (v512-set1-i32 0x80000000)) (v512-set1-i32 0xbf800000))))) 0x3f800000)
      (return -1))
    (set! i start)
    ;; Feed the previous rounding residual into FMA and use FastTwoSum to
    ;; save each addition's residual. A negative q is at most half an ulp
    ;; of its sum, so comparing signed values also orders magnitudes.
    (while (<= i (- end 16))
      (let* ((x f32x16 (v512-mul-f32 (v512-loadu-f32 a i) half))
             (dp f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-sub-f32 x (v512-mul-f32 (v512-loadu-f32 p i) half))) abs-bits)))
             (dn f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-sub-f32 x (v512-mul-f32 (v512-loadu-f32 n i) half))) abs-bits))))
        (set! mag (v512-max-f32 mag (v512-max-f32 dp dn)))
        (let* ((q f32x16 (v512-fmadd-f32 dp dp ep)) (next f32x16 (v512-add-f32 ap q)))
          (set! ep (v512-sub-f32 (v512-min-f32 ap q) (v512-sub-f32 next (v512-max-f32 ap q))))
          (set! ap next))
        (let* ((q f32x16 (v512-fmadd-f32 dn dn en)) (next f32x16 (v512-add-f32 an q)))
          (set! en (v512-sub-f32 (v512-min-f32 an q) (v512-sub-f32 next (v512-max-f32 an q))))
          (set! an next)))
      (set! i (+ i 16)))
    (if (< i end)
      (let* ((k i64 (- (shl 1 (- end i)) 1))
             (x f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 k a i) half))
             (dp f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-sub-f32 x (v512-mul-f32 (v512-maskz-loadu-f32 k p i) half))) abs-bits)))
             (dn f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 (v512-sub-f32 x (v512-mul-f32 (v512-maskz-loadu-f32 k n i) half))) abs-bits))))
        (set! mag (v512-max-f32 mag (v512-max-f32 dp dn)))
        (let* ((q f32x16 (v512-fmadd-f32 dp dp ep)) (next f32x16 (v512-add-f32 ap q)))
          (set! ep (v512-sub-f32 (v512-min-f32 ap q) (v512-sub-f32 next (v512-max-f32 ap q))))
          (set! ap next))
        (let* ((q f32x16 (v512-fmadd-f32 dn dn en)) (next f32x16 (v512-add-f32 an q)))
          (set! en (v512-sub-f32 (v512-min-f32 an q) (v512-sub-f32 next (v512-max-f32 an q))))
          (set! an next))))
    (if (= (f32-ge (v512-reduce-max-f32 mag) 5e15) 1) (return -1))
    ;; Split into a 2^-8 lattice and a small residual. Below 32768 the lattice
    ;; sums exactly; the four f32 reduction steps only round the residual.
    (let* ((bias f32x16 (v512-set1-f32 32768.0))
           (hp f32x16 (v512-sub-f32 (v512-add-f32 ap bias) bias))
           (hn f32x16 (v512-sub-f32 (v512-add-f32 an bias) bias))
           (ps f64 (f32->f64 (v512-reduce-add-f32 hp)))
           (ns f64 (f32->f64 (v512-reduce-add-f32 hn))))
      (if (or (= (f64-ge ps 32768.0) 1) (= (f64-ge ns 32768.0) 1)) (return -1))
      (set! ps (f64+ ps (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-sub-f32 ap hp) ep)))))
      (set! ns (f64+ ns (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-sub-f32 an hn) en)))))
      ;; Exact zero is common when an anchor repeats a positive or negative,
      ;; and it needs no f64 retry. A tiny distance that is not exact zero
      ;; still retries, because the f32 squares may have lost it entirely.
      (if (= (f64-lt ps 1e-36) 1)
        (if (= (call-leaf metrics-triplet-equal a p start end) 1) (set! ps 0.0) (return -1)))
      (if (= (f64-lt ns 1e-36) 1)
        (if (= (call-leaf metrics-triplet-equal a n start end) 1) (set! ns 0.0) (return -1)))
      (if (and (= (f64-eq ps 0.0) 1) (= (f64-eq ns 0.0) 1)) (return (f64->bits (f64+ margin 0.0))))
      (let* ((rp f64 (f64* 2.0 (f64-sqrt ps))) (rn f64 (f64* 2.0 (f64-sqrt ns)))
             (loss f64 (f64+ (f64- rp rn) margin))
             (err f64 (f64+ (f64* 9.5e-8 (f64+ rp rn)) (f64+ (f64* 2.3e-16 margin) 1.2e-7))))
        ;; Per norm: one f32 rounding in the difference and about half a
        ;; rounding from the compensated squared sum. Bound the lattice
        ;; residual absolutely and include f64 rounding of the margin.
        ;; Return through a GPR so vzeroupper needs no scalar spill either.
        (if (= (f64-le loss (f64-neg err)) 1) (return 0))
        (if (= (f64-ge err 1e-5) 1) (return -1))
        (return (f64->bits (f64-max 0.0 loss)))))))

;; Retry only the exceptional row; one row cannot downgrade its neighbors.
(def- metrics-triplet-wide ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                            (d i64) (margin f64)) -> i64 (attrs avx512)
  (let ((row i64 0))
    (while (< row rows)
      (let* ((start i64 (* row d)) (end i64 (+ start d))
             (bits i64 (call-leaf metrics-triplet-row32 a p n start end margin)))
        (if (= bits -1)
          (ptr-put-f64! out row (call-leaf metrics-triplet-row64 a p n start end margin))
          (ptr-put-f64! out row (bits->f64 bits))))
      (set! row (+ row 1)))
    (return 1)))

;; One margin loss per contiguous row of d features, with no distance epsilon.
;; Wide dispatch starts at d = 32 (matching the base cutoff). Use scalar
;; below that width or when the f32 error bound (at most 256 FMAs per lane)
;; does not apply. The margin is classified by bits before any comparison.
(def v512_triplet_margin_loss_f32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                                   (d i64) (margin f32)) -> i64
  (if (or (ptr-null? a) (ptr-null? p) (ptr-null? n) (ptr-null? out)
          (< rows 0) (> rows 1073741824) (< d 0) (> d 1073741824)
          (>= (bit-and (f32->bits margin) 0x7fffffff) 0x7f800000) (= (f32-ge margin 0.0) 0))
    (return -1))
  (let ((bytes i64 (* (* rows d) 4)) (ob i64 (* rows 8)) (oa u64 (ptr-addr out)))
    (if (or (= (call-leaf metrics-disjoint oa ob (ptr-addr a) bytes) 0)
            (= (call-leaf metrics-disjoint oa ob (ptr-addr p) bytes) 0)
            (= (call-leaf metrics-disjoint oa ob (ptr-addr n) bytes) 0))
      (return -1)))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (>= d 32) (<= d 4096) (cpu-has-avx512))
    (return (call-leaf metrics-triplet-wide a p n out rows d (f32->f64 margin))))
  (return (call-leaf metrics-triplet-scalar a p n out rows d (f32->f64 margin))))
