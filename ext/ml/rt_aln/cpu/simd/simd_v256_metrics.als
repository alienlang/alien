;;; Allocation-free 8-lane AVX2 + FMA3 mirror of the v512 binary-loss kernels.
;;; Build with --allow-fp-simd --verify-ir; no external symbols or general statics.
;;; Native dispatch requires AVX2 + FMA + F16C and OS-enabled XMM/YMM state.
;;; Call v256_metrics_init once before concurrent use, with off = 1 when
;;; ALIEN_NO_AVX2 has ANY non-empty value (including 1 and yes), otherwise 0.
;;; Each loaded object owns its compiler-managed feature word, initially zero.
;;; FTZ/DAZ must be off and rounding must be RNE; the kernel does not alter MXCSR.
;;;
;;; ABI: -1 invalid arguments, with no writes; 0 scalar/empty; 1 wide dispatch.
;;; Valid empty work leaves all outputs unchanged. Dimensions are in [0, 2^30].
;;; Full declared ranges are checked before early returns. Read-only inputs may
;;; alias, but every written byte range must be disjoint from all other buffers.
;;; BCE/KL losses and focal/triplet outputs are f64; BCE gradients are f32.
;;; BCE/KL/focal and triplet use scalar directly for n/d < 8 (keeping the
;;; existing d >= 8 wide triplet dispatch limit unchanged).
;;; Focal targets outside [0,1], including NaN, yield a quiet NaN for that lane.
;;; KL inputs are log-probabilities, not probabilities. A log_p above zero is
;;; invalid and yields a quiet NaN, as does any NaN log_q, even when the mass
;;; exp(log_p) is zero or rounds to zero. Zero mass with any other log_q,
;;; including either infinity, contributes exactly zero; positive mass with
;;; log_q = -infinity contributes +infinity. The difference of logs is taken
;;; directly, so no probability ratio can overflow or underflow in f32.
;;;
;;; AVX2 exp uses f64 degree-14 Taylor on x/1024 and ten squarings, with x
;;; clamped to [-746, 0]. Scalar exp reduces by ln(2) and rescales by 2^k.
;;; Rounding can differ between full blocks and scalar elements.
;;; Finite moderate fixtures have absolute error < 1e-5 and focal relative error
;;; < 2e-10; these are tested bounds, not universal ULP or large-sum guarantees.
;;; Triplet uses compensated f32 squares for d <= 2048, with per-row f64 retry
;;; when the conservative absolute loss error bound reaches 1e-5. A tiny squared
;;; distance first gets an exact bit-equality rescan, so an anchor that equals
;;; its positive or negative does not pay for a full retry. Other tiny, large,
;;; nonfinite and cancellation-prone rows retry without downgrading neighbors.
;;; FE_INEXACT/FE_UNDERFLOW are allowed. Quiet NaNs alone do not raise FE_INVALID;
;;; signaling NaNs and indeterminate arithmetic can. Extreme focal powers and
;;; out-of-range BCE gradients can raise FE_OVERFLOW. Finite guarded fixtures
;;; and correct infinite limits do not raise INVALID, DIVBYZERO or OVERFLOW.

;; Initialize only the compiler-managed CPU word. No hot-path mutation occurs.
(def v256_metrics_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Report the initialized dispatch contract, not merely the CPUID AVX2 bit.
(def v256_metrics_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Test two half-open u64 byte ranges without signed comparisons. A range whose
;; last byte would wrap is invalid (-1), even against an empty range.
(def v256_metrics_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u< (+ a (- an 1)) a))
          (and (!= bn 0) (u< (+ b (- bn 1)) b)))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Check unsigned span ends and reject even a one-byte output/input overlap.
(def- metrics-disjoint ((out u64) (bytes u64) (src u64) (size u64)) -> i64
  (return (if (= (call-leaf v256_metrics_check_overlap out bytes src size) 0) 1 0)))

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

;; Evaluate four clamped f64 exponentials. All constants use i32 broadcasts
;; and bitcasts, so no scalar FP instruction destroys a live upper half.
(def- metrics-exp4 ((buf (slice u8 mut) :borrowed)) -> i64 (attrs avx2-fma)
  (let* ((r f64x4 (v256-mul-f64 (v256-loadu-f64 buf 0) (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x00000000) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3f500000) 32)))))
         (p f64x4 (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0xa8c07c9d) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3da93974) 32)))) (j i64 0))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x13a86d09) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3de61246) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0xeff8d898) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3e21eed8) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x67f544e4) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3e5ae645) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0xb7789f5d) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3e927e4f) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0xa556c733) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3ec71de3) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x1a01a01a) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3efa01a0) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x1a01a01a) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3f2a01a0) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x16c16c17) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3f56c16c) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x11111111) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3f811111) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x55555555) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3fa55555) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x55555555) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3fc55555) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x00000000) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3fe00000) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x00000000) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3ff00000) 32)))))
    (set! p (v256-fmadd-f64 p r (v256-cast-i256->f64 (v256-or-i256 (v256-srli-i64 (v256-slli-i64 (v256-set1-i32 0x00000000) 32) 32) (v256-slli-i64 (v256-set1-i32 0x3ff00000) 32)))))
    (while (< j 10)
      (set! p (v256-mul-f64 p p))
      (set! j (+ j 1)))
    (v256-storeu-f64 buf 0 p)
    (return 0)))

;; Save raw inputs for lane handling, then widen the clamped values into two
;; f64x4 blocks. The caller handles the last seven or fewer elements in scalar.
(def- metrics-prepare-exp ((x (ptr f32)) (i i64) (binary i64) (buf (slice u8 mut) :borrowed)) -> i64
  (attrs avx2-fma)
  (if (< (len buf) 160) (return -1))
  (let* ((raw f32x8 (v256-loadu-f32 x i)) (bits i32x8 (v256-cast-f32->i256 raw))
         (mag i32x8 (v256-and-i256 bits (v256-set1-i32 0x7fffffff)))
         (nan i32x8 (v256-cmpgt-i32 mag (v256-set1-i32 0x7f800000)))
         (v f32x8 (v256-cast-i256->f32 (v256-andnot-i256 nan bits))))
    ;; MINPS/MAXPS signal even on quiet NaNs. Substitute zero for exp only.
    (v256-storeu-f32 buf 0 raw)
    (if (= binary 1)
      (set! v (v256-cast-i256->f32 (v256-or-i256 (v256-cast-f32->i256 v) (v256-set1-i32 0x80000000))))
      ;; Positive log_p is rejected by the lane helper, never exponentiated.
      (set! v (v256-min-f32 (v256-setzero-f32) v)))
    (v256-storeu-f32 buf 128 (v256-max-f32 (v256-cast-i256->f32 (v256-set1-i32 0xc43a8000)) v)))
  (put-f64! buf 32 (f32->f64 (load-f32 buf 128)))
  (put-f64! buf 40 (f32->f64 (load-f32 buf 132)))
  (put-f64! buf 48 (f32->f64 (load-f32 buf 136)))
  (put-f64! buf 56 (f32->f64 (load-f32 buf 140)))
  (put-f64! buf 64 (f32->f64 (load-f32 buf 144)))
  (put-f64! buf 72 (f32->f64 (load-f32 buf 148)))
  (put-f64! buf 80 (f32->f64 (load-f32 buf 152)))
  (put-f64! buf 88 (f32->f64 (load-f32 buf 156)))
  (slice-sub lo buf 32 32)
  (call-leaf metrics-exp4 lo)
  (slice-sub hi buf 64 32)
  (call-leaf metrics-exp4 hi)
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
(def- metrics-bce-lane ((g (ptr f32 mut)) (i i64) (z f64) (y f64) (e f64) (scale f64)) -> f64
  ;; Wide exp substitutes a numeric value for NaN logits, but both outputs
  ;; must still propagate the raw logit.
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

;; Scalar BCE loop, used on hosts without the AVX2 contract.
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

;; Batch eight exponentials, preserving scalar summation order and gradient stores.
(def- metrics-bce-wide ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (n i64) (scale f64)) -> f64 (attrs avx2-fma)
  (local-buf buf 160)
  (let ((i i64 0) (sum f64 0.0))
    (while (<= i (- n 8))
      (call-leaf metrics-prepare-exp z i 1 buf)
      (set! sum (call-leaf metrics-bce-chunk g y i 8 buf scale sum))
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (set! sum (f64+ sum (call-leaf metrics-bce-lane g i v (f32->f64 (ptr-load-f32 y i)) e scale))))
      (set! i (+ i 1)))
    (return sum)))

;; BCE with labels in [0, 1]. mean = 0 selects sum, mean = 1 selects mean;
;; scale is applied only to gradients (pass 1/n to scale a mean gradient).
(def v256_bce_with_logits_fwd_bwd_f32 ((z (ptr f32)) (y (ptr f32)) (g (ptr f32 mut)) (out (ptr f64 mut))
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
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (progn (set! sum (call-leaf metrics-bce-wide z y g n (f32->f64 scale))) (set! path 1))
      (set! sum (call-leaf metrics-bce-scalar z y g n (f32->f64 scale))))
    (ptr-put-f64! out 0 (f64/ sum div))
    (return path)))

;; One KL term in the log domain. Classify log_q by its bits before looking at
;; the mass, so zero mass cannot swallow a NaN and a signaling NaN cannot raise
;; FE_INVALID either. Only then may zero mass skip the product, which avoids
;; 0 * infinity for either sign of infinite log_q. log_p > 0 is invalid.
(def- metrics-kl-lane ((p f64) (q (ptr f32)) (i i64) (e f64)) -> f64
  (if (= (f64-gt p 0.0) 1) (return (bits->f64 0x7ff8000000000000)))
  (let ((qb i64 (f32->bits (ptr-load-f32 q i))))
    (if (> (bit-and qb 0x7fffffff) 0x7f800000) (return (bits->f64 0x7ff8000000000000)))
    (if (= (f64-eq e 0.0) 1) (return 0.0))
    (return (f64* e (f64- p (f32->f64 (bits->f32 qb)))))))

;; Clamp the exponent by sign, not MINSD (which signals on quiet NaNs).
;; The unmodified log-probability still reaches the lane helper.
(def- metrics-kl-scalar ((p (ptr f32)) (q (ptr f32)) (n i64)) -> f64
  (let ((sum f64 0.0) (i i64 0))
    (while (< i n)
      (let* ((x f64 (f32->f64 (ptr-load-f32 p i)))
             (e f64 (call-leaf metrics-exp-neg (if (< (f64->bits x) 0) x 0.0))))
        (set! sum (f64+ sum (call-leaf metrics-kl-lane x q i e))))
      (set! i (+ i 1)))
    (return sum)))

;; Visit every term, with fixed offsets for the scratch operands.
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

;; Vectorize full blocks only; each lane still classifies its own log_q.
(def- metrics-kl-wide ((p (ptr f32)) (q (ptr f32)) (n i64)) -> f64 (attrs avx2-fma)
  (local-buf buf 160)
  (let ((sum f64 0.0) (i i64 0))
    (while (<= i (- n 8))
      (call-leaf metrics-prepare-exp p i 0 buf)
      (set! sum (call-leaf metrics-kl-chunk q i 8 buf sum))
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((x f64 (f32->f64 (ptr-load-f32 p i)))
             (e f64 (call-leaf metrics-exp-neg (if (< (f64->bits x) 0) x 0.0))))
        (set! sum (f64+ sum (call-leaf metrics-kl-lane x q i e))))
      (set! i (+ i 1)))
    (return sum)))

;; Sum exp(log_p) * (log_p - log_q), with f64 exponential and accumulation.
(def v256_kl_div_log_probs_f32 ((p (ptr f32)) (q (ptr f32)) (out (ptr f64 mut)) (n i64)) -> i64
  (if (or (ptr-null? p) (ptr-null? q) (ptr-null? out) (< n 0) (> n 1073741824)) (return -1))
  (if (or (= (call-leaf metrics-disjoint (ptr-addr out) 8 (ptr-addr p) (* n 4)) 0)
          (= (call-leaf metrics-disjoint (ptr-addr out) 8 (ptr-addr q) (* n 4)) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (and (>= n 8) (cpu-has-avx2-fma))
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

;; Full eight-lane exponential blocks followed by at most seven scalar elements.
(def- metrics-focal-wide ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f64) (gamma f64)) -> i64
  (attrs avx2-fma)
  (local-buf buf 160)
  (let ((i i64 0))
    (while (<= i (- n 8))
      (call-leaf metrics-prepare-exp z i 1 buf)
      (call-leaf metrics-focal-chunk out y i 8 buf alpha gamma)
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((v f64 (f32->f64 (ptr-load-f32 z i))) (e f64 (call-leaf metrics-exp-neg (f64-neg (f64-abs v)))))
        (ptr-put-f64! out i (call-leaf metrics-focal-lane v (f32->f64 (ptr-load-f32 y i)) e alpha gamma)))
      (set! i (+ i 1)))
    (return 1)))

;; Binary focal loss per element. Alpha weights y = 1; 1 - alpha weights y = 0.
;; For soft labels use the linear blends for both p_t and alpha_t.
(def v256_focal_loss_with_logits_f32 ((z (ptr f32)) (y (ptr f32)) (out (ptr f64 mut)) (n i64) (alpha f32)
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
  (if (and (>= n 8) (cpu-has-avx2-fma))
    (return (call-leaf metrics-focal-wide z y out n (f32->f64 alpha) (f32->f64 gamma))))
  (return (call-leaf metrics-focal-scalar z y out n (f32->f64 alpha) (f32->f64 gamma))))

;; Use an ordered comparison instead of MAXSD: a quiet NaN passes through
;; without signaling, while a strictly negative loss is clamped. Two infinite
;; distances are indeterminate, so name that quiet NaN instead of forming
;; infinity minus infinity and raising FE_INVALID for a defined result.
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

;; Sum half-distance squares in registers; return f64 bits or -1 for a retry.
;; Halving avoids overflow at opposite-sign FLT_MAX. Integer clipping before
;; FMA marks NaN/Inf for retry and bounds each 256-term lane sum below 2^113.
(def- metrics-triplet-row32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64) (margin f64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 start) (last i64 (- end 7)) (ap f32x8 (v256-setzero-f32)) (an f32x8 (v256-setzero-f32))
        (ep f32x8 (v256-setzero-f32)) (en f32x8 (v256-setzero-f32)) (mag i32x8 (v256-set1-i32 0))
        (half f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f000000)))
        (lim i32x8 (v256-set1-i32 0x598e1bca)) (abs-bits i32x8 (v256-set1-i32 0x7fffffff)))
    (while (< i last)
      (let* ((x f32x8 (v256-mul-f32 (v256-loadu-f32 a i) half))
             (diffp f32x8 (v256-sub-f32 x (v256-mul-f32 (v256-loadu-f32 p i) half)))
             (diffn f32x8 (v256-sub-f32 x (v256-mul-f32 (v256-loadu-f32 n i) half)))
             ;; Absolute float bits are nonnegative i32s. NaN and Inf
             ;; both exceed lim and become the finite retry sentinel.
             (pbits i32x8 (v256-min-i32 (v256-and-i256 (v256-cast-f32->i256 diffp) abs-bits) lim))
             (nbits i32x8 (v256-min-i32 (v256-and-i256 (v256-cast-f32->i256 diffn) abs-bits) lim))
             (dp f32x8 (v256-cast-i256->f32 pbits)) (dn f32x8 (v256-cast-i256->f32 nbits)))
        (set! mag (v256-max-i32 mag (v256-max-i32 pbits nbits)))
        ;; Feed the previous rounding residual into FMA and use FastTwoSum
        ;; to save this addition's residual. A negative q is at most half
        ;; an ulp of ap, so comparing signed values also orders magnitudes.
        (let* ((q f32x8 (v256-fmadd-f32 dp dp ep)) (next f32x8 (v256-add-f32 ap q)))
          (set! ep (v256-sub-f32 (v256-min-f32 ap q) (v256-sub-f32 next (v256-max-f32 ap q))))
          (set! ap next))
        (let* ((q f32x8 (v256-fmadd-f32 dn dn en)) (next f32x8 (v256-add-f32 an q)))
          (set! en (v256-sub-f32 (v256-min-f32 an q) (v256-sub-f32 next (v256-max-f32 an q))))
          (set! an next)))
      (set! i (+ i 8)))
    (if (!= (v256-movemask-f32 (v256-cast-i256->f32
              (v256-cmpgt-i32 mag (v256-set1-i32 0x598e1bc9)))) 0)
      (return -1))
    ;; Split into a 2^-8 lattice and a small residual. Below 32768 the lattice
    ;; sums exactly; the three f32 reduction steps only round the residual.
    (let* ((bias f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x47000000)))
           (hp f32x8 (v256-sub-f32 (v256-add-f32 ap bias) bias))
           (hn f32x8 (v256-sub-f32 (v256-add-f32 an bias) bias))
           (ps f64 (f32->f64 (v256-hsum-f32 hp)))
           (ns f64 (f32->f64 (v256-hsum-f32 hn))))
      (if (or (= (f64-ge ps 32768.0) 1) (= (f64-ge ns 32768.0) 1)) (return -1))
      (set! ps (f64+ ps (f32->f64 (v256-hsum-f32 (v256-add-f32 (v256-sub-f32 ap hp) ep)))))
      (set! ns (f64+ ns (f32->f64 (v256-hsum-f32 (v256-add-f32 (v256-sub-f32 an hn) en)))))
      ;; Rescale the quarter sums once, by an exact power of two, so the tail
      ;; adds plain squares and the finish takes plain square roots. The cold
      ;; leaf therefore sees full squared distances, not quarter distances.
      (set! ps (f64* 4.0 ps))
      (set! ns (f64* 4.0 ns))
      ;; At most 7 f64 tail elements, without reading across the next row.
      (while (< i end)
        (let* ((x f64 (f32->f64 (ptr-load-f32 a i)))
               (dp f64 (f64- x (f32->f64 (ptr-load-f32 p i))))
               (dn f64 (f64- x (f32->f64 (ptr-load-f32 n i))))
               (sp f64 (f64* dp dp)) (sn f64 (f64* dn dn)))
          ;; Squaring is monotone and 1e16 squared is exactly the f64 nearest
          ;; 1e32, so this keeps the old |difference| < 1e16 gate, NaN and
          ;; infinity included, without picking the sign bit apart each step.
          (if (or (= (f64-lt sp 1e32) 0) (= (f64-lt sn 1e32) 0)) (return -1))
          (set! ps (f64+ ps sp))
          (set! ns (f64+ ns sn)))
        (set! i (+ i 1)))
      ;; Hand a tiny distance to the cold leaf below after both loops finish, so
      ;; no loop accumulator stays live across the call and ordinary rows keep
      ;; the register allocation they had without the equality rescan.
      (if (or (= (f64-lt ps 4e-36) 1) (= (f64-lt ns 4e-36) 1))
        (return (call-leaf metrics-triplet-tiny a p n start end margin ps ns)))
      (let* ((rp f64 (f64-sqrt ps)) (rn f64 (f64-sqrt ns))
             (loss f64 (f64+ (f64- rp rn) margin))
             (err f64 (f64+ (f64* 9.5e-8 (f64+ rp rn)) (f64+ (f64* 2.3e-16 margin) 1.2e-7))))
        ;; Per norm: one f32 rounding in the difference and about half a
        ;; rounding from the compensated squared sum. Bound the lattice
        ;; residual absolutely and include f64 rounding of the margin.
        ;; Return through a GPR so vzeroupper needs no scalar spill either.
        (if (= (f64-le loss (f64-neg err)) 1) (return 0))
        (if (= (f64-ge err 1e-5) 1) (return -1))
        (return (f64->bits (f64-max 0.0 loss)))))))

;; Test bit equality over one row. This runs only after a squared distance
;; came out tiny, where halving may have rounded a nonzero subnormal difference
;; to zero, so the vector sum alone cannot tell exact zero from underflow.
;; Opposite-signed zeros simply fail the test and take the exact retry.
(def- metrics-triplet-equal ((a (ptr f32)) (b (ptr f32)) (start i64) (end i64)) -> i64 (attrs avx2-fma)
  (let ((i i64 start) (bad i32x8 (v256-set1-i32 0)))
    (while (<= i (- end 8))
      (set! bad (v256-or-i256 bad (v256-xor-i256 (v256-cast-f32->i256 (v256-loadu-f32 a i))
                                                 (v256-cast-f32->i256 (v256-loadu-f32 b i)))))
      (set! i (+ i 8)))
    ;; Equality is idempotent, so one overlapping block at the row end covers
    ;; the tail without a scalar loop. The row is at least 8 wide here.
    (if (< i end)
      (set! bad (v256-or-i256 bad (v256-xor-i256 (v256-cast-f32->i256 (v256-loadu-f32 a (- end 8)))
                                                 (v256-cast-f32->i256 (v256-loadu-f32 b (- end 8)))))))
    ;; A lane differs exactly when bad or its negation carries the sign bit.
    (return (if (= (v256-movemask-f32 (v256-cast-i256->f32
                     (v256-or-i256 bad (v256-sub-i32 (v256-set1-i32 0) bad)))) 0) 1 0))))

;; Finish a row whose squared distance came out tiny. Exact zero is common when
;; an anchor repeats a positive or negative, and it needs no f64 retry. A tiny
;; distance that is not exact zero still retries, because the f32 squares may
;; have lost it entirely. Keeping this decision in its own leaf, called only
;; after both loops finish, means no loop state stays live across a call in the hot function,
;; so ordinary rows keep their sums in registers through both loops. ps and ns
;; arrive as full squared distances.
(def- metrics-triplet-tiny ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (start i64) (end i64)
                            (margin f64) (ps0 f64) (ns0 f64)) -> i64 (attrs avx2-fma)
  (let ((ps f64 ps0) (ns f64 ns0))
    (if (= (f64-lt ps 4e-36) 1)
      (if (= (call-leaf metrics-triplet-equal a p start end) 1) (set! ps 0.0) (return -1)))
    (if (= (f64-lt ns 4e-36) 1)
      (if (= (call-leaf metrics-triplet-equal a n start end) 1) (set! ns 0.0) (return -1)))
    ;; A -0.0 margin still gives +0.0 here, exactly as the scalar hinge does.
    ;; The finish below is the hot function's own, error bound included.
    (if (and (= (f64-eq ps 0.0) 1) (= (f64-eq ns 0.0) 1))
      (return (if (= (f64-eq margin 0.0) 1) 0 (f64->bits margin))))
    (let* ((rp f64 (f64-sqrt ps)) (rn f64 (f64-sqrt ns))
           (loss f64 (f64+ (f64- rp rn) margin))
           (err f64 (f64+ (f64* 9.5e-8 (f64+ rp rn)) (f64+ (f64* 2.3e-16 margin) 1.2e-7))))
      (if (= (f64-le loss (f64-neg err)) 1) (return 0))
      (if (= (f64-ge err 1e-5) 1) (return -1))
      (return (f64->bits (f64-max 0.0 loss))))))

;; Retry only the exceptional row; one row cannot downgrade its neighbors.
(def- metrics-triplet-wide ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                            (d i64) (margin f64)) -> i64 (attrs avx2-fma)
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
;; From d = 8 on (dispatch limit unchanged), at least one full 8-lane block
;; runs wide. Smaller widths and widths above 2048 use scalar.
(def v256_triplet_margin_loss_f32 ((a (ptr f32)) (p (ptr f32)) (n (ptr f32)) (out (ptr f64 mut)) (rows i64)
                                   (d i64) (margin f32)) -> i64
  (if (or (ptr-null? a) (ptr-null? p) (ptr-null? n) (ptr-null? out)
          (< rows 0) (> rows 1073741824) (< d 0) (> d 1073741824)
          (>= (bit-and (f32->bits margin) 0x7fffffff) 0x7f800000) (= (f32-ge margin 0.0) 0))
    (return -1))
  ;; The dimension cap already bounds rows*d by 2^60. Keep the explicit
  ;; UINT64_MAX/4 check here to document the precondition of the byte multiply.
  (if (and (!= rows 0) (u> d (udiv 0x3fffffffffffffff rows))) (return -1))
  (let ((bytes i64 (* (* rows d) 4)) (ob i64 (* rows 8)) (oa u64 (ptr-addr out)))
    (if (or (= (call-leaf metrics-disjoint oa ob (ptr-addr a) bytes) 0)
            (= (call-leaf metrics-disjoint oa ob (ptr-addr p) bytes) 0)
            (= (call-leaf metrics-disjoint oa ob (ptr-addr n) bytes) 0))
      (return -1)))
  (if (or (= rows 0) (= d 0)) (return 0))
  (if (and (>= d 8) (<= d 2048) (cpu-has-avx2-fma))
    (return (call-leaf metrics-triplet-wide a p n out rows d (f32->f64 margin))))
  (return (call-leaf metrics-triplet-scalar a p n out rows d (f32->f64 margin))))
