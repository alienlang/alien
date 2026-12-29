;;; Portable SSE2 / AArch64 NEON sampling leaves. No libc, allocation or mutable state.
;;; Build with --alien-s --allow-fp-simd --verify-ir. SIMD is baseline on the supported targets;
;;; a scalar-only build changes the result of v128_sampling_has_simd to 0. ALIEN_NO_SIMD is
;;; a host/test build policy, not read by the freestanding leaf. Initialization is a no-op.
;;;
;;; n counts f32 elements in [0, 2^30]. Invalid arguments return -1 before any write, even
;;; for n = 0. Buffer bases must be non-null, and the entire declared range must fit. Each
;;; output must be disjoint from all other operands or exactly alias one or more of them;
;;; read-only operands may overlap. The caller supplies mapped storage for nonempty ranges.
;;; If probs == cdf, only the CDF remains after the call.
;;; v128 loops access complete groups of four; all tails are scalar.
;;;
;;; Numerical contracts assume default IEEE rounding, gradual underflow and no flush-to-zero.
;;; Temperature and frequency/presence use separate f32 operations without FMA. Overflow,
;;; underflow and inexact are possible on active elements, and IEEE-invalid inputs (e.g. sNaN
;;; or an infinity cancelled by a penalty) may raise INVALID. NaN payloads are not specified
;;; for those arithmetic results. Repetition leaves nonfinite logits unchanged and may
;;; overflow/underflow for extreme finite factors. Min-P and softmax classify nonfinite row
;;; values by bits; neither raises INVALID, DIVBYZERO or OVERFLOW on any accepted row.

;; Unsigned byte ranges; return 1 for null nonempty, wrapping, or overlapping ranges.
;; Validate both endpoints before considering either range empty.
(def v128_sampling_check_overlap ((a (ptr u8)) (alen i64) (b (ptr u8)) (blen i64)) -> i64
  (let ((aa i64 (ptr-addr a)) (bb i64 (ptr-addr b)))
    (if (or (and (= aa 0) (!= alen 0)) (and (= bb 0) (!= blen 0))
            (u> alen (bit-not aa)) (u> blen (bit-not bb))) (return 1))
    (return (if (and (!= alen 0) (!= blen 0) (u< aa (+ bb blen)) (u< bb (+ aa alen))) 1 0))))

;; The quotient of the remaining address space makes this check safe before n * 4.
(def- samp-range-ok ((x (ptr f32)) (n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824) (not (ptr-null? x))
                   (u<= n (shr (bit-not (ptr-addr x)) 2))) 1 0)))

;; Both ranges have already been validated and have the same extent.
(def- samp-partial ((a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (let ((aa i64 (ptr-addr a)) (bb i64 (ptr-addr b)) (bytes i64 (* n 4)))
    (return (if (and (!= aa bb) (u< aa (+ bb bytes)) (u< bb (+ aa bytes))) 1 0))))

;; Returns 1 only for positive finite f32, including positive subnormals.
(def- samp-positive ((x f32)) -> i64
  (let ((b i64 (bit-and (f32->bits x) 0xffffffff)))
    (return (if (and (u> b 0) (u< b 0x7f800000)) 1 0))))

;; Classify without comparing sNaN with a floating-point instruction.
(def- samp-finite ((x f32)) -> i64
  (return (if (< (bit-and (f32->bits x) 0x7fffffff) 0x7f800000) 1 0)))

;; No initialization or environment probe is needed on either baseline ISA.
(def v128_sampling_init () -> i64 (return 0))

;; The build-time mode used by the dispatchers in this object.
(def v128_sampling_has_simd () -> i64 (return 1))

;; Scale disjoint or exactly aliased buffers without arithmetic on any inactive lane.
(def- samp-scale ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (scale f32)) -> i64
  (let ((i i64 0))
    (if (= (call-leaf v128_sampling_has_simd) 1)
      (let ((v v128 (v128-splat-f32 scale)))
        (while (<= (+ i 4) n)
          (put-v128-f32! out i (v128-f32x4-mul (load-v128-f32 x i) v))
          (set! i (+ i 4)))))
    (while (< i n)
      (ptr-put-f32! out i (f32* (ptr-load-f32 x i) scale))
      (set! i (+ i 1)))
    (return 0)))

;; Scale logits by the caller's positive finite inverse temperature.
(def v128_logit_temp_scale_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (inv-temp f32)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok logits n) 0)
          (= (call-leaf samp-positive inv-temp) 0) (= (call-leaf samp-partial out logits n) 1)) (return -1))
  (if (= n 0) (return 0))
  (return (call-leaf samp-scale out logits n inv-temp)))

;; Maximum ignoring NaNs. Switch to scalar at the first block with a NaN so neither
;; SSE nor NEON compares a signaling payload as a float.
(def- samp-max ((x (ptr f32)) (n i64)) -> f32
  (let ((i i64 0) (m f32 (bits->f32 0xff800000)))
    (if (= (call-leaf v128_sampling_has_simd) 1)
      (let ((acc v128 (v128-splat-f32 m)) (inf v128 (v128-splat-i32 0x7f800000)) (clean i64 1))
        (while (and (<= (+ i 4) n) (= clean 1))
          (let* ((v v128 (load-v128-f32 x i))
                 (mag v128 (v128-i32x4-lshr (v128-i32x4-shl v 1) 1))
                 (nan v128 (v128-i32x4-gt mag inf)))
            (if (= (v128-reduce-add-i32 nan) 0)
              (progn (set! acc (v128-f32x4-max acc v)) (set! i (+ i 4)))
              (set! clean 0))))
        (set! m (v128-reduce-max-f32 acc))))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 x i)))
        (if (<= (bit-and (f32->bits v) 0x7fffffff) 0x7f800000)
          (set! m (f32-max m v))))
      (set! i (+ i 1)))
    (return m)))

;; Natural log inherited from v512: range reduction and a degree-21 atanh series.
;; For f32 p in (0, 1], allow either cutoff decision within
;; 2e-14 + 4e-16 * (|max| + |log(p)|) of the reference f64 cutoff; outside it must agree.
(def- samp-log ((x f64)) -> f64
  (let* ((bits i64 (f64->bits x))
         (e i64 (- (bit-and (shr bits 52) 2047) 1023))
         (m f64 (bits->f64 (bit-or (bit-and bits 4503599627370495) 4607182418800017408))))
    (if (= (f64-gt m 1.4142135623730951) 1)
      (progn
        (set! m (f64* m 0.5))
        (set! e (+ e 1))))
    (let* ((tt f64 (f64/ (f64- m 1.0) (f64+ m 1.0)))
           (q f64 (f64* tt tt))
           (p f64 (f64+ 1.0 (f64* q (f64+ 0.3333333333333333 (f64* q (f64+ 0.2 (f64* q (f64+ 0.14285714285714285
                    (f64* q (f64+ 0.1111111111111111 (f64* q (f64+ 0.09090909090909091 (f64* q (f64+ 0.07692307692307693
                    (f64* q (f64+ 0.06666666666666667 (f64* q (f64+ 0.058823529411764705 (f64* q (f64+ 0.05263157894736842
                    (f64* q 0.047619047619047616)))))))))))))))))))))
           (lnm f64 (f64* (f64* 2.0 tt) p)))
      (return (f64+ (f64* (i64->f64 e) 0.6931471805599453) lnm)))))

;; Min-P retains original bits at or above the f64 cutoff and masks NaNs to -infinity.
(def v128_logit_min_p_mask_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (p f32)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok logits n) 0)
          (= (call-leaf samp-positive p) 0) (u> (f32->bits p) 0x3f800000)
          (= (call-leaf samp-partial out logits n) 1)) (return -1))
  (if (= n 0) (return 0))
  (let ((cut f64 (f64+ (f32->f64 (call-leaf samp-max logits n)) (call-leaf samp-log (f32->f64 p))))
        (i i64 0) (drop f32 (bits->f32 0xff800000)))
    (while (< i n)
      (let ((v f32 (ptr-load-f32 logits i)))
        (if (and (<= (bit-and (f32->bits v) 0x7fffffff) 0x7f800000) (= (f64-ge (f32->f64 v) cut) 1))
          (ptr-put-f32! out i v)
          (ptr-put-f32! out i drop)))
      (set! i (+ i 1))))
  (return 0))

;; Frequency and presence, not sign-aware repetition. Counts must be nonnegative integers
;; represented as f32. Clamp gives exact presence (and canonical +0 for either zero count).
(def v128_freq_pres_penalty_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (counts (ptr f32)) (n i64)
                                (freq f32) (pres f32)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok logits n) 0)
          (= (call-leaf samp-range-ok counts n) 0) (= (call-leaf samp-finite freq) 0)
          (= (call-leaf samp-finite pres) 0) (= (call-leaf samp-partial out logits n) 1)
          (= (call-leaf samp-partial out counts n) 1)) (return -1))
  (if (= n 0) (return 0))
  (let ((i i64 0) (f f32 (f32-neg freq)) (p f32 (f32-neg pres)))
    (if (= (call-leaf v128_sampling_has_simd) 1)
      (let ((vf v128 (v128-splat-f32 f)) (vp v128 (v128-splat-f32 p))
            (zero v128 (v128-splat-f32 0.0)) (one v128 (v128-splat-f32 1.0)))
        (while (<= (+ i 4) n)
          (let* ((c v128 (load-v128-f32 counts i))
                 (present v128 (v128-f32x4-min (v128-f32x4-max c zero) one))
                 (a v128 (v128-f32x4-add (load-v128-f32 logits i) (v128-f32x4-mul vf c))))
            (put-v128-f32! out i (v128-f32x4-add a (v128-f32x4-mul vp present))))
          (set! i (+ i 4)))))
    (while (< i n)
      (let* ((c f32 (ptr-load-f32 counts i)) (present f32 (if (= (f32-gt c 0.0) 1) 1.0 0.0))
             (a f32 (f32+ (ptr-load-f32 logits i) (f32* f c))))
        (ptr-put-f32! out i (f32+ a (f32* p present))))
      (set! i (+ i 1))))
  (return 0))

;; True repetition on seen tokens (positive integer f32 counts). Negative logits multiply,
;; other finite logits divide: unlike a reciprocal, division is safe for zero with a subnormal factor.
(def v128_repetition_penalty_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (counts (ptr f32)) (n i64)
                                 (factor f32)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok logits n) 0)
          (= (call-leaf samp-range-ok counts n) 0) (= (call-leaf samp-positive factor) 0)
          (= (call-leaf samp-partial out logits n) 1) (= (call-leaf samp-partial out counts n) 1)) (return -1))
  (let ((i i64 0))
    (while (< i n)
      (let ((x f32 (ptr-load-f32 logits i)) (c f32 (ptr-load-f32 counts i)))
        (if (and (= (call-leaf samp-finite x) 1) (= (call-leaf samp-positive c) 1))
          (ptr-put-f32! out i (if (= (f32-lt x 0.0) 1) (f32* x factor) (f32/ x factor)))
          (ptr-put-f32! out i x)))
      (set! i (+ i 1))))
  (return 0))

;; exp on [-104, 0]. Split ln(2) reduction and degree-11 Taylor give < 2e-14 relative
;; approximation error in f64 under round-to-nearest. k stays in [-150, 0].
(def- samp-exp ((x f64)) -> f64
  (let* ((tt f64 (f64+ (f64* x 1.4426950408889634) 6755399441055744.0))
         (k f64 (f64- tt 6755399441055744.0))
         (r f64 (f64- (f64- x (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (q f64 (f64* r r)) (h f64 (f64* q q)) (o f64 (f64* h h))
         (p0 f64 (f64+ (f64* q (f64+ (f64* r 0.16666666666666666) 0.5)) (f64+ 1.0 r)))
         (p1 f64 (f64+ (f64* q (f64+ (f64* r 0.0001984126984126984) 0.001388888888888889))
                       (f64+ (f64* r 0.008333333333333333) 0.041666666666666664)))
         (p2 f64 (f64+ (f64* q (f64+ (f64* r 2.505210838544172e-8) 2.755731922398589e-7))
                       (f64+ (f64* r 2.7557319223985893e-6) 2.48015873015873e-5)))
         (pow2 f64 (bits->f64 (shl (+ (f64->i64 k) 1023) 52))))
    (return (f64* pow2 (f64+ (f64* o p2) (f64+ (f64* h p1) p0))))))

;; Emit f32 exponential weights as in the v512 row, with a shared f64 sum. A shift below
;; -104 has zero f32 weight even before normalization. NaN is detected before conversion.
(def- samp-exp-sum ((probs (ptr f32 mut)) (x (ptr f32)) (n i64) (top f64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (let* ((v f32 (ptr-load-f32 x i)) (b i64 (bit-and (f32->bits v) 0x7fffffff)))
        (if (> b 0x7f800000) (return -1.0))
        (let* ((d f64 (f64- (f32->f64 v) top))
               (e f64 (if (= (f64-lt d -104.0) 1) 0.0 (call-leaf samp-exp (f32->f64 (f64->f32 d))))))
          (ptr-put-f32! probs i (f64->f32 e))
          (set! sum (f64+ sum e))))
      (set! i (+ i 1)))
    (return sum)))

;; Normalize in place, using one mutable borrow of the probability cache.
(def- samp-normalize ((probs (ptr f32 mut)) (n i64) (scale f32)) -> i64
  (let ((i i64 0))
    (if (= (call-leaf v128_sampling_has_simd) 1)
      (let ((v v128 (v128-splat-f32 scale)))
        (while (<= (+ i 4) n)
          (put-v128-f32! probs i (v128-f32x4-mul (load-v128-f32 probs i) v))
          (set! i (+ i 4)))))
    (while (< i n)
      (ptr-put-f32! probs i (f32* (ptr-load-f32 probs i) scale))
      (set! i (+ i 1))))
  (return 0))

;; Accumulate in f64, then pin the last positive token and all following zeros to one.
;; Tracking last during the forward sweep also works with probs == cdf.
(def- samp-cdf ((probs (ptr f32)) (cdf (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0) (acc f64 0.0) (last i64 0))
    (while (< i n)
      (let ((p f32 (ptr-load-f32 probs i)))
        (set! acc (f64+ acc (f32->f64 p)))
        (if (= (f32-gt p 0.0) 1) (set! last i))
        (ptr-put-f32! cdf i (f64->f32 (if (= (f64-lt acc 1.0) 1) acc 1.0))))
      (set! i (+ i 1)))
    (while (< last n)
      (ptr-put-f32! cdf last 1.0)
      (set! last (+ last 1))))
  (return 0))

;; Softmax and monotone CDF. NaN, +inf, or an all--inf row gives canonical NaNs.
;; Otherwise normals agree with a f64 softmax within 2e-5 relative error; use a
;; 2e-38 absolute allowance near f32 underflow. A zero-prob token has zero CDF width.
(def v128_logit_softmax_cdf_f32 ((probs (ptr f32 mut)) (cdf (ptr f32 mut)) (logits (ptr f32)) (n i64)) -> i64
  (if (or (= (call-leaf samp-range-ok probs n) 0) (= (call-leaf samp-range-ok cdf n) 0)
          (= (call-leaf samp-range-ok logits n) 0) (= (call-leaf samp-partial probs logits n) 1)
          (= (call-leaf samp-partial cdf logits n) 1) (= (call-leaf samp-partial probs cdf n) 1)) (return -1))
  (if (= n 0) (return 0))
  (let* ((top f32 (call-leaf samp-max logits n))
         (sum f64 (if (= (call-leaf samp-finite top) 1) (call-leaf samp-exp-sum probs logits n (f32->f64 top)) -1.0)))
    (if (= (f64-gt sum 0.0) 1)
      (progn (call-leaf samp-normalize probs n (f64->f32 (f64/ 1.0 sum)))
             (return (call-leaf samp-cdf probs cdf n))))
    (let ((i i64 0) (nan f32 (bits->f32 0x7fc00000)))
      (while (< i n)
        (ptr-put-f32! probs i nan)
        (ptr-put-f32! cdf i nan)
        (set! i (+ i 1)))))
  (return 0))

;; Monotone integer order for f32 logits, coalescing both zero signs and putting NaN
;; at the masked -inf key. Avoids FP comparisons on any NaN payload.
(def- samp-order-key ((x f32)) -> i64
  (let* ((b i64 (bit-and (f32->bits x) 0xffffffff)) (m i64 (bit-and b 0x7fffffff)))
    (if (>= m 0x7f800000)
      (return (if (= b 0x7f800000) 0xff800000 0x007fffff)))
    (if (= m 0) (return 0x80000000))
    (return (if (>= b 0x80000000) (bit-xor b 0xffffffff) (+ b 0x80000000)))))

;; Find the k-th largest key by refining one bit per scan, O(32*n), O(1) scratch.
;; The caller counts strict winners in a separate pass to get the quota of ties.
(def- samp-kth-key ((x (ptr f32)) (n i64) (k i64)) -> i64
  (let ((lo i64 0) (bit i64 0x80000000))
    (while (> bit 0)
      (let ((mid i64 (+ lo bit)) (i i64 0) (count i64 0))
        (while (and (< i n) (< count k))
          (if (>= (call-leaf samp-order-key (ptr-load-f32 x i)) mid) (set! count (+ count 1)))
          (set! i (+ i 1)))
        (if (= count k) (set! lo mid)))
      (set! bit (shr bit 1)))
    (return lo)))

;; Keep the k greatest logits, earliest ID first at ties; k=0 masks all, k=n keeps
;; all non-NaNs. NaN is always masked. No f32 operation is needed for ranking.
(def v128_logit_top_k_mask_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (k i64)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok logits n) 0)
          (< k 0) (> k n) (= (call-leaf samp-partial out logits n) 1)) (return -1))
  (if (= n 0) (return 0))
  (let ((cut i64 (if (= k 0) 0xffffffff (if (= k n) 0 (call-leaf samp-kth-key logits n k))))
        (i i64 0) (ties i64 k) (drop f32 (bits->f32 0xff800000)))
    (if (and (> k 0) (< k n))
      (while (< i n)
        (if (> (call-leaf samp-order-key (ptr-load-f32 logits i)) cut) (set! ties (- ties 1)))
        (set! i (+ i 1))))
    (set! i 0)
    (while (< i n)
      (let* ((x f32 (ptr-load-f32 logits i)) (key i64 (call-leaf samp-order-key x)))
        (if (or (> key cut) (and (= key cut) (> ties 0)))
          (progn
            (ptr-put-f32! out i (if (= key 0x007fffff) drop x))
            (if (= key cut) (set! ties (- ties 1))))
          (ptr-put-f32! out i drop)))
      (set! i (+ i 1))))
  (return 0))

;; Nucleus of descending finite nonnegative masses (not necessarily normalized).
;; Keep the shortest prefix reaching p * total, including the crossing token; zero
;; the rest. p=1 copies the row. Ties in the f64 accumulation are inclusive. Reject
;; unsorted or invalid masses before writing, even in place.
(def v128_logit_top_p_mask_f32 ((out (ptr f32 mut)) (mass (ptr f32)) (n i64) (p f32)) -> i64
  (if (or (= (call-leaf samp-range-ok out n) 0) (= (call-leaf samp-range-ok mass n) 0)
          (= (call-leaf samp-positive p) 0) (u> (f32->bits p) 0x3f800000)
          (= (call-leaf samp-partial out mass n) 1)) (return -1))
  (let ((i i64 0) (sum f64 0.0) (prev f64 3.4028234663852886e38))
    (while (< i n)
      (let ((x f32 (ptr-load-f32 mass i)))
        (if (= (call-leaf samp-finite x) 0) (return -1))
        (let ((w f64 (f32->f64 x)))
          (if (or (= (f64-lt w 0.0) 1) (= (f64-gt w prev) 1)) (return -1))
          (set! prev w)
          (set! sum (f64+ sum w))))
      (set! i (+ i 1)))
    (set! i 0)
    (let ((goal f64 (f64* (f32->f64 p) sum)) (acc f64 0.0))
      (while (< i n)
        (let ((w f32 (ptr-load-f32 mass i)))
          (ptr-put-f32! out i (if (or (= (f32->bits p) 0x3f800000) (= (f64-lt acc goal) 1)) w 0.0))
          (set! acc (f64+ acc (f32->f64 w))))
        (set! i (+ i 1)))))
  (return 0))

;; First index with cdf[i] > u, u in [0,1). The input must be a monotone CDF ending
;; at exact 1 (as produced by softmax). Returns -1 for empty or invalid arguments;
;; only probed entries are checked, so this lookup remains O(log n).
(def v128_multinomial_f32 ((cdf (ptr f32)) (n i64) (u f32)) -> i64
  (let ((b i64 (bit-and (f32->bits u) 0x7fffffff)))
    (if (or (= (call-leaf samp-range-ok cdf n) 0) (>= b 0x3f800000)
            (and (!= b 0) (= (call-leaf samp-positive u) 0))) (return -1)))
  (if (or (= n 0) (!= (f32->bits (ptr-load-f32 cdf (- n 1))) 0x3f800000)) (return -1))
  (let ((lo i64 0) (hi i64 (- n 1)))
    (while (< lo hi)
      (let* ((m i64 (+ lo (shr (- hi lo) 1))) (v f32 (ptr-load-f32 cdf m)))
        (if (or (= (call-leaf samp-finite v) 0) (= (f32-lt v 0.0) 1) (= (f32-gt v 1.0) 1)) (return -1))
        (if (= (f32-gt v u) 1) (set! hi m) (set! lo (+ m 1)))))
    (return lo)))
