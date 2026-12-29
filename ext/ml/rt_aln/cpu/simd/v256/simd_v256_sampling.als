;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_sampling.als -- AVX2+FMA3 8-lane LLM decoding and logits kernels
;;;
;;; Freestanding Typed Alien-S: no allocation, no libc and no undefined symbols. Build with:
;;;   build/alien --alien-s --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_sampling.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_sampling.o
;;; or --target x86-64-none. --out-obj is required because the module owns one compiler-owned CPU feature word.
;;; Call `v256_sampling_init` once at startup before the first dispatch (passing nonzero forces the scalar arm);
;;; consumers pass `getenv("ALIEN_NO_AVX2") != NULL` so ALIEN_NO_AVX2=1 forces the scalar arm.
;;; On hosts without AVX2+FMA3, or after `v256_sampling_init` with nonzero, the scalar arm runs.
;;;
;;; Calling convention:
;;;   - The vocab length n counts f32 elements and must be in [0, 2^30]. Every argument is validated first,
;;;     even when n is 0: a null pointer, an out-of-range n, an invalid scalar or a partial overlap returns
;;;     -1 before any write. Empty work with valid arguments returns 0 and writes nothing.
;;;   - n is admitted before any byte extent is formed: the 2^30 bound is checked first and only then
;;;     multiplied by 4 (at most 2^32 bytes), so no extent product can overflow i64. The exported byte-range
;;;     check instead works in unsigned arithmetic and tests address wraparound (end below base) before any
;;;     empty-range return, so a self-wrapping non-empty span can never hide past the top of the address space.
;;;   - An output may exactly alias its input (same address, same extent): temperature scaling and Min-P run
;;;     in place, as do the softmax shift, exponent and normalize phases. Any partial overlap returns -1.
;;;     The softmax CDF output follows the same rule against both inputs. Counts follow the same rule.
;;;   - Tails use exact 8-wide blocks plus a scalar tail: v256 has no masked loads, so a partial block is
;;;     never vector-loaded. The AVX2 arm and the scalar arm agree bit for bit on temperature scaling and
;;;     penalty (separate mul and add with one IEEE rounding per statement on both arms; the FMA form is
;;;     deliberately not used because it rounds once and would differ). Scalar tails never touch memory
;;;     past the declared span, so a tail ending at the last byte of a page is never touched past its end.
;;;   - No scalar division by zero is ever reached: the temperature scale is positive and finite, and the
;;;     softmax sum of a non-degenerate row is positive and finite. This assumes FTZ and DAZ off;
;;;     with DAZ on the smallest subnormal is refused as temperature or min_p. Products are rounded
;;;     once (f32), identically on both paths. Temperature: quiet NaN raises no flag, signaling NaN
;;;     raises FE_INVALID, and a product that rounds past FLT_MAX raises FE_OVERFLOW. Min-P and softmax:
;;;     quiet NaN raises FE_INVALID (max and Min-P select compare directly; under an FE_INVALID trap a
;;;     quiet NaN ends the process with exit 136) and signaling NaN raises FE_INVALID. Callers must not
;;;     enable these traps when such values can occur. The softmax shift is in f64 so it cannot overflow f64.
;;;   - Negative infinity is built from its exact bit pattern 0xff800000, never from a division.
;;;   - Counts are non-negative integer token counts held as f32; the presence test clamps to {0, 1} and is
;;;     exact for integer counts, which is the documented precondition.
;;;   - v256 vectors stay inside their leaves as locals; helpers cross calls through memory only.
;;;   - `v256_freq_pres_penalty_f32` applies frequency and presence penalties only; it is not a true
;;;     repetition penalty and its name says so.
;;;   - Sampling rule: pick the first index i with cdf[i] > u for u in [0, 1). Zero-probability tokens
;;;     have exact CDF width 0.0 and can never be picked; the last positive token is forced to 1.0.
;;;   - Softmax is compute-bound, not memory-bound: the scalar f64 exp term runs about 18.5 ns
;;;     per element (matching the v512 twin), so the wide arm buys only about 1.07x for large vocabularies.
;;;   - v256-samp-log is within 2 f64 ULPs of libm log over f32 inputs (degree 21 atanh series after
;;;     reduction; exhaustive sweep over every f32 min_p in (0, 1] puts the worst log difference at
;;;     1.4210854715202004e-14). The f64 Min-P cutoff (f64(max) plus the kernel log of f64(min_p))
;;;     differs from the libm f64 cutoff f64(max) + log(f64(min_p)) with real libm log by at most
;;;     2e-14 + 4e-16 * (|max| + |log(min_p)|), so inside that band either keep or drop is allowed at
;;;     the Min-P cutoff while every candidate strictly outside is decided deterministically. The old
;;;     1e-14 * (|cutoff| + 1) band failed when |max| and |log(min_p)| cancelled near 0 (for example
;;;     |max| and |log(min_p)| near 87.3 with cutoff near 0 and cutoff difference about 1.42e-14).
;;;     Both arms share this log and agree bit for bit on every input. The exact Min-P cutoff bits are
;;;     pinned in the test.
;;;   - Pointer wraparound is checked before any empty-range return: a self-wrapping non-empty range is
;;;     overlap (1) even when the other range is empty, so a huge length can never hide past the top of the
;;;     address space behind an empty partner. A null base with a positive length is overlap too.
;;;   - Min-P threshold is f64 computed once per row (max in f64 plus log of min_p) and compared in f64,
;;;     so boundary tokens near the cutoff match scalar bit for bit with zero hot-loop cost.
;;;   - The only writable storage in this object is the single compiler-owned CPU feature word that backs
;;;     `(cpu-has-avx2-fma)` (CPUID plus OSXSAVE/XGETBV gate for AVX2, FMA, F16C and enabled YMM state).
;;;     `v256_sampling_init` writes it once via `(cpu-features-init! off)`; call it once at startup, once,
;;;     before the first dispatch. No application counters, no atomic state, and no other mutable storage
;;;     exist, so parallel use after startup has zero lock contention.
;;;   - Wide-arm execution is witnessed by the test on an instrumented temp copy of this file only (marked
;;;     inside each wide vector loop), never in the shipped file.

;; ---- Unsigned overlap ----

;; Returns 1 if the half-open byte ranges [a, a + alen) and [b, b + blen) overlap, else 0. Wraparound is
;; checked before any empty-range return: a self-wrapping non-empty end is overlap even when the other
;; range is empty, so a huge length can never hide past the top of the address space. Non-wrapping empty
;; ranges never overlap.
(def- v256-samp-overlap-addr ((a i64) (alen i64) (b i64) (blen i64)) -> i64
  (let* ((ae i64 (+ a alen)) (be i64 (+ b blen)))
    (if (and (> alen 0) (u< ae a)) (return 1))
    (if (and (> blen 0) (u< be b)) (return 1))
    (if (or (<= alen 0) (<= blen 0)) (return 0))
    (return (if (and (u< a be) (u< b ae)) 1 0))))

;; Exported unsigned byte-range overlap check on two byte pointers. A null base with a positive length is
;; overlap (fail closed), checked before the empty-range return so an empty partner cannot hide it.
(def v256_sampling_check_overlap ((a (ptr u8)) (alen i64) (b (ptr u8)) (blen i64)) -> i64
  (if (and (> alen 0) (ptr-null? a)) (return 1))
  (if (and (> blen 0) (ptr-null? b)) (return 1))
  (return (call-leaf v256-samp-overlap-addr (ptr-addr a) alen (ptr-addr b) blen)))

;; ---- Scalar helpers ----

;; 1 if the f32 value is finite (either infinity or NaN has exponent 255), else 0.
(def- v256-samp-finite-f32 ((x f32)) -> i64
  (return (if (= (bit-and (shr (f32->bits x) 23) 255) 255) 0 1)))

;; 1 if the f64 value is finite (exponent 2047 is infinity or NaN), else 0.
(def- v256-samp-finite-f64 ((x f64)) -> i64
  (return (if (= (bit-and (shr (f64->bits x) 52) 2047) 2047) 0 1)))

;; True when two f32 buffers of n elements overlap partially. Exact aliases (same address) are fine and
;; return 0. The byte extent is 4 * n by the caller's 2^30 bound, checked before the multiply, so it
;; cannot overflow.
(def- v256-samp-partial ((a (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (if (= (call-leaf v256-samp-overlap-addr (ptr-addr a) (* n 4) (ptr-addr b) (* n 4)) 0) (return 0))
  (return (if (or (= (ptr-addr a) (ptr-addr b)) (= n 0)) 0 1)))

;; Natural log of a positive finite f64. The exponent is read from the f64 bits, the mantissa is reduced
;; to [sqrt(2)/2, sqrt(2)) and log(m) is 2*atanh(u) with u = (m-1)/(m+1) in [-0.172, 0.172]. The degree 21
;; odd series is within 2 f64 ULPs of libm log over every f32 input (the only domain, since Min-P calls it
;; with min_p in (0, 1]; exhaustive sweep over every f32 in (0, 1] puts the worst difference at
;; 1.4210854715202004e-14). Against the libm f64 cutoff f64(max) + log(f64(min_p)) with real libm log,
;; the kernel f64 cutoff f64(max) plus this log differs by at most 2e-14 + 4e-16 * (|max| + |log(min_p)|),
;; where |max| is the absolute f64 maximum and |log(min_p)| is the absolute libm log of f64(min_p).
;; Inside that band either keep or drop is allowed and strictly outside the decision is deterministic.
;; The |max| plus |log(min_p)| form stays valid when the two terms cancel near 0, unlike the old
;; 1e-14 * (|cutoff| + 1) band. The cutoff bits 0xb1d0973b / 0xbeaf5ae5 / 0x3f35c28f are pinned against
;; libm log. Both arms use this log and agree bit for bit on every input.
(def- v256-samp-log ((x f64)) -> f64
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

;; exp of a f64 with range reduction: k = round(x / ln 2), r = x - k * ln 2 (split into two halves), then
;; a degree-11 polynomial in r below 2^-46 relative error. Arguments below -708 clamp to the same value
;; (their exp is below the f64 normal range); -inf gives +0, +inf and NaN propagate.
(def- v256-samp-exp ((x f64)) -> f64
  (let ((b i64 (f64->bits x)))
    (if (= (bit-and (shr b 52) 2047) 2047)
      (if (= (bit-and b 4503599627370495) 0)
        (return (if (= (bit-and (shr b 63) 1) 1) 0.0 x))
        (return x))))
  (if (= (f64-gt x 709.782712893384) 1) (return (bits->f64 9218868437227405312)))
  (let* ((y f64 (if (= (f64-lt x -708.0) 1) -708.0 x))
         (tt f64 (f64+ (f64* y 1.4426950408889634) 6755399441055744.0))
         (k f64 (f64- tt 6755399441055744.0))
         (r f64 (f64- (f64- y (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (q f64 (f64* r r))
         (h f64 (f64* q q))
         (o f64 (f64* h h))
         (p0 f64 (f64+ (f64* q (f64+ (f64* r 0.16666666666666666) 0.5)) (f64+ 1.0 r)))
         (p1 f64 (f64+ (f64* q (f64+ (f64* r 0.0001984126984126984) 0.001388888888888889))
                       (f64+ (f64* r 0.008333333333333333) 0.041666666666666664)))
         (p2 f64 (f64+ (f64* q (f64+ (f64* r 2.505210838544172e-8) 2.755731922398589e-7))
                       (f64+ (f64* r 2.7557319223985893e-6) 2.48015873015873e-5)))
         (ki i64 (f64->i64 k))
         (pow2 f64 (bits->f64 (shl (+ (if (= ki 1024) 1023 ki) 1023) 52)))
         (mult f64 (if (= ki 1024) 2.0 1.0)))
    (return (f64* (f64* pow2 mult) (f64+ (f64* o p2) (f64+ (f64* h p1) p0))))))

;; Maximum of x[0, n) ignoring NaN, computed with 8-wide AVX2 loads and a scalar tail. The accumulator is
;; always the second operand of vmaxps, so a NaN lane can never poison it. The 8-lane accumulator is
;; reduced through its two 128-bit halves: the halves combine with a 128-bit max (both NaN-free, so the
;; operand order for NaN is irrelevant) and the four lanes are then folded with scalar max. Requires n >= 1.
(def- v256-samp-max256 ((x (ptr f32)) (n i64)) -> f32 (attrs avx2-fma)
  (let* ((acc f32x8 (v256-set1-f32 (bits->f32 4286578688)))
         (i i64 0)
         (m f32 (bits->f32 4286578688)))
    (while (<= (+ i 8) n)
      (set! acc (v256-max-f32 (v256-loadu-f32 x i) acc))
      (set! i (+ i 8)))
    (let* ((lo f32x4 (v256-extractf128-f32 acc 0))
           (hi f32x4 (v256-extractf128-f32 acc 1))
           (h f32x4 (v128-f32x4-max lo hi)))
      (set! m (f32-max (v128-extract-f32 h 0) m))
      (set! m (f32-max (v128-extract-f32 h 1) m))
      (set! m (f32-max (v128-extract-f32 h 2) m))
      (set! m (f32-max (v128-extract-f32 h 3) m)))
    (while (< i n)
      (set! m (f32-max (ptr-load-f32 x i) m))
      (set! i (+ i 1)))
    (return m)))

;; Scalar form of v256-samp-max256: same NaN-skipping rule and same -inf start.
(def- v256-samp-max-scalar ((x (ptr f32)) (n i64)) -> f32
  (let ((m f32 (bits->f32 4286578688)) (i i64 0))
    (while (< i n)
      (set! m (f32-max (ptr-load-f32 x i) m))
      (set! i (+ i 1)))
    (return m)))

;; Min-P keep step shared by both arms: out[i] = logits[i] when logit_f64 >= thresh, else -inf. The
;; comparison is done in f64 against the shared f64 cutoff, so no f32 rounding can keep a below-cutoff
;; token (see v256-samp-minp256). Both arms share this helper and the f64 log, so tokens near the cutoff
;; match bit for bit; the threshold is computed once per row, so the f64 cost is zero in the hot loop.
;; Kept lanes store their original bits, filtered lanes store -inf. NaN is below any cutoff (both
;; comparisons are false), so it is filtered.
(def- v256-samp-minp-select ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (thresh f64)) -> i64
  (let* ((i i64 0) (ninf f32 (bits->f32 4286578688)))
    (while (< i n)
      (let* ((x f32 (ptr-load-f32 logits i)) (x64 f64 (f32->f64 x)))
        (ptr-put-f32! out i (if (or (= (f64-gt x64 thresh) 1) (= (f64-eq x64 thresh) 1)) x ninf)))
      (set! i (+ i 1)))
    (return 0)))

;; Cumulative distribution of the probs cache. The sweep is f64 and monotone because every step adds a
;; non-negative value. Each partial sum is converted to f32 for storage, so 128k vocabularies keep exact
;; f32 precision. The last token with positive probability is forced to exactly 1.0; trailing zero-prob
;; tokens keep their predecessor's exact value, so every zero-prob token has exact width 0.0.
;; last_pos is tracked DURING the sweep, before cdf[i] is written, so this is exact even when probs and
;; cdf are the same buffer (in place): a later reverse search would read cumulative sums as probs.
(def- v256-samp-cdf ((probs (ptr f32 mut)) (cdf (ptr f32 mut)) (n i64)) -> i64
  (let ((acc f64 0.0) (i i64 0) (last i64 -1))
    (while (< i n)
      (let ((pv f32 (ptr-load-f32 probs i)))
        (set! acc (f64+ acc (f32->f64 pv)))
        (if (= (f32-gt pv 0.0) 1) (set! last i))
        (if (= (call-leaf v256-samp-finite-f64 acc) 1)
          (ptr-put-f32! cdf i (f64->f32 (if (= (f64-lt acc 1.0) 1) acc 1.0)))
          (ptr-put-f32! cdf i (f64->f32 acc))))
      (set! i (+ i 1)))
    (if (and (>= last 0) (= (call-leaf v256-samp-finite-f64 acc) 1))
      (let ((k i64 last))
        (while (< k n)
          (ptr-put-f32! cdf k 1.0)
          (set! k (+ k 1)))))
    (return 0)))

;; ---- Temperature scaling ----

;; AVX2 arm: out[i] = logits[i] * inv for n elements in 8-wide blocks plus a scalar tail. The scale
;; is finite and positive and this assumes FTZ and DAZ off. Products are rounded once (f32),
;; identically on both paths. Quiet NaN raises no flag, signaling NaN raises FE_INVALID, and a
;; product that rounds past FLT_MAX (for example 3.4e38 * 2.0) raises FE_OVERFLOW. Callers must not
;; enable these traps when such values can occur.
(def- v256-samp-temp256 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (inv f32)) -> i64 (attrs avx2-fma)
  (let* ((vi f32x8 (v256-set1-f32 inv)) (i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 out i (v256-mul-f32 (v256-loadu-f32 logits i) vi))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! out i (f32* (ptr-load-f32 logits i) inv))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar arm: the same product with one IEEE rounding per element.
(def- v256-samp-temp-scalar ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (inv f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! out i (f32* (ptr-load-f32 logits i) inv))
      (set! i (+ i 1)))
    (return 0)))

;; Dispatch: out = logits * inv_temp. inv_temp must be finite and > 0, checked before the empty return.
(def v256_logit_temp_scale_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (inv-temp f32)) -> i64
  (if (or (< n 0) (> n 1073741824) (ptr-null? out) (ptr-null? logits)) (return -1))
  (if (or (= (call-leaf v256-samp-finite-f32 inv-temp) 0) (= (f32-gt inv-temp 0.0) 0)) (return -1))
  (if (= (call-leaf v256-samp-partial out logits n) 1) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf v256-samp-temp256 out logits n inv-temp)))
  (return (call-leaf v256-samp-temp-scalar out logits n inv-temp)))

;; ---- Min-P filtering ----

;; AVX2 arm: the maximum is 8-lane; the keep step is scalar because the cutoff decision is an f64 compare.
;; The f64 cutoff is computed once per row, so boundary tokens match scalar bit for bit, and
;; [16777216, 16777215] with min_p 0.5 masks 16777215.
(def- v256-samp-minp256 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (min-p f32)) -> i64 (attrs avx2-fma)
  (let ((thresh f64 (f64+ (f32->f64 (call-leaf v256-samp-max256 logits n)) (call-leaf v256-samp-log (f32->f64 min-p)))))
    (return (call-leaf v256-samp-minp-select out logits n thresh))))

;; Scalar arm with the scalar maximum and the same shared f64 cutoff.
(def- v256-samp-minp-scalar ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (min-p f32)) -> i64
  (let ((thresh f64 (f64+ (f32->f64 (call-leaf v256-samp-max-scalar logits n)) (call-leaf v256-samp-log (f32->f64 min-p)))))
    (return (call-leaf v256-samp-minp-select out logits n thresh))))

;; Dispatch: top-p style Min-P mask. min_p must be finite and in (0, 1], checked before the empty return.
(def v256_logit_min_p_mask_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (n i64) (min-p f32)) -> i64
  (if (or (< n 0) (> n 1073741824) (ptr-null? out) (ptr-null? logits)) (return -1))
  (if (or (= (call-leaf v256-samp-finite-f32 min-p) 0) (= (f32-gt min-p 0.0) 0) (= (f32-le min-p 1.0) 0)) (return -1))
  (if (= (call-leaf v256-samp-partial out logits n) 1) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf v256-samp-minp256 out logits n min-p)))
  (return (call-leaf v256-samp-minp-scalar out logits n min-p)))

;; ---- Frequency and presence penalties ----

;; AVX2 arm: out = logits - freq * counts - pres * presence. The clamp to [0, 1] gives the presence of
;; integer counts exactly (a count of 0 gives 0, a positive integer count gives 1). Each product and each
;; add rounds once, matching the scalar arm bit for bit (no FMA: FMA would round once and differ).
(def- v256-samp-pen256 ((out (ptr f32 mut)) (logits (ptr f32)) (counts (ptr f32)) (n i64) (freq f32) (pres f32))
    -> i64 (attrs avx2-fma)
  (let* ((vf f32x8 (v256-set1-f32 (f32-neg freq)))
         (vp f32x8 (v256-set1-f32 (f32-neg pres)))
         (zero f32x8 (v256-setzero-f32))
         (one f32x8 (v256-set1-f32 1.0))
         (i i64 0))
    (while (<= (+ i 8) n)
      (let* ((c f32x8 (v256-loadu-f32 counts i))
             (idx f32x8 (v256-min-f32 (v256-max-f32 c zero) one))
             (a f32x8 (v256-add-f32 (v256-loadu-f32 logits i) (v256-mul-f32 vf c)))
             (r f32x8 (v256-add-f32 a (v256-mul-f32 vp idx))))
        (v256-storeu-f32 out i r))
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((c f32 (ptr-load-f32 counts i))
             (idx f32 (if (= (f32-gt c 0.0) 1) 1.0 0.0))
             (a f32 (f32+ (ptr-load-f32 logits i) (f32* (f32-neg freq) c))))
        (ptr-put-f32! out i (f32+ a (f32* (f32-neg pres) idx))))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar arm: the same formula with explicit presence, one rounding per statement, bit exact with AVX2.
(def- v256-samp-pen-scalar ((out (ptr f32 mut)) (logits (ptr f32)) (counts (ptr f32)) (n i64) (freq f32) (pres f32))
    -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((c f32 (ptr-load-f32 counts i))
             (idx f32 (if (= (f32-gt c 0.0) 1) 1.0 0.0))
             (a f32 (f32+ (ptr-load-f32 logits i) (f32* (f32-neg freq) c))))
        (ptr-put-f32! out i (f32+ a (f32* (f32-neg pres) idx))))
      (set! i (+ i 1)))
    (return 0)))

;; Dispatch: both penalties must be finite, checked before the empty return. Frequency and presence only,
;; not a repetition penalty (no sign-aware division), hence the name.
(def v256_freq_pres_penalty_f32 ((out (ptr f32 mut)) (logits (ptr f32)) (counts (ptr f32)) (n i64)
                                       (freq-pen f32) (pres-pen f32)) -> i64
  (if (or (< n 0) (> n 1073741824) (ptr-null? out) (ptr-null? logits) (ptr-null? counts)) (return -1))
  (if (or (= (call-leaf v256-samp-finite-f32 freq-pen) 0) (= (call-leaf v256-samp-finite-f32 pres-pen) 0)) (return -1))
  (if (or (= (call-leaf v256-samp-partial out logits n) 1) (= (call-leaf v256-samp-partial out counts n) 1)) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf v256-samp-pen256 out logits counts n freq-pen pres-pen)))
  (return (call-leaf v256-samp-pen-scalar out logits counts n freq-pen pres-pen)))

;; ---- Softmax plus CDF ----

;; Shift phase in f64, shared by both arms: probs[i] = logit_f64 - top_f64 stored as f32. The f64
;; difference of two f32 values cannot overflow f64, and values below -FLT_MAX are clamped to -FLT_MAX
;; before the f32 conversion, so finite inputs never raise overflow. A non-finite maximum means the
;; whole row is degenerate (all -inf / NaN present / +inf present) and gives all NaN without any shift
;; arithmetic, so no invalid flag arises there either.
(def- v256-samp-shift ((probs (ptr f32 mut)) (logits (ptr f32)) (n i64) (top f32)) -> i64
  (if (= (call-leaf v256-samp-finite-f32 top) 0)
    (let ((i i64 0) (nan f32 (bits->f32 2143289344)))
      (while (< i n)
        (ptr-put-f32! probs i nan)
        (set! i (+ i 1)))
      (return 0)))
  (let ((top64 f64 (f32->f64 top)) (fltmax64 f64 (f32->f64 (bits->f32 2139095039))) (i i64 0))
    (while (< i n)
      (let ((d64 f64 (f64- (f32->f64 (ptr-load-f32 logits i)) top64)))
        (ptr-put-f32! probs i (if (= (f64-lt d64 (f64- 0.0 fltmax64)) 1) (bits->f32 4286578687) (f64->f32 d64))))
      (set! i (+ i 1)))
    (return 0)))

;; Exponent phase in f64 shared by both arms: probs[i] = exp(probs[i]) in place and returns the f64 total.
(def- v256-samp-exp-sum ((probs (ptr f32 mut)) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (< i n)
      (let ((e f64 (call-leaf v256-samp-exp (f32->f64 (ptr-load-f32 probs i)))))
        (ptr-put-f32! probs i (f64->f32 e))
        (set! total (f64+ total e)))
      (set! i (+ i 1)))
    (return total)))

;; AVX2 arm: 8-lane maximum, f64-safe shift, f64 exponent sum and 8-lane normalize with a scalar tail.
;; The shift is scalar in f64 (no vector form can match its overflow guarantee), and the normalize tail
;; is scalar so a non-finite total cannot poison inactive lanes.
(def- v256-samp-softmax256 ((probs (ptr f32 mut)) (cdf (ptr f32 mut)) (logits (ptr f32)) (n i64)) -> i64 (attrs avx2-fma)
  (let* ((top f32 (call-leaf v256-samp-max256 logits n)))
    (call-leaf v256-samp-shift probs logits n top)
    (let* ((total f64 (call-leaf v256-samp-exp-sum probs n))
           (scale f32 (f64->f32 (f64/ 1.0 total)))
           (vi f32x8 (v256-set1-f32 scale))
           (j i64 0))
      (while (<= (+ j 8) n)
        (v256-storeu-f32 probs j (v256-mul-f32 (v256-loadu-f32 probs j) vi))
        (set! j (+ j 8)))
      (while (< j n)
        (ptr-put-f32! probs j (f32* (ptr-load-f32 probs j) scale))
        (set! j (+ j 1)))
      (return (call-leaf v256-samp-cdf probs cdf n)))))

;; Scalar arm: same phases with scalar maximum and scalar normalize, bit-identical shift and exponent.
(def- v256-samp-softmax-scalar ((probs (ptr f32 mut)) (cdf (ptr f32 mut)) (logits (ptr f32)) (n i64)) -> i64
  (let* ((top f32 (call-leaf v256-samp-max-scalar logits n)))
    (call-leaf v256-samp-shift probs logits n top)
    (let* ((total f64 (call-leaf v256-samp-exp-sum probs n))
           (scale f32 (f64->f32 (f64/ 1.0 total))) (j i64 0))
      (while (< j n)
        (ptr-put-f32! probs j (f32* (ptr-load-f32 probs j) scale))
        (set! j (+ j 1)))
      (return (call-leaf v256-samp-cdf probs cdf n)))))

;; Dispatch: numerically stable softmax probabilities plus their cumulative CDF. Probs may alias the
;; logits; the CDF output follows the disjoint-or-exact-alias rule against both.
(def v256_logit_softmax_cdf_f32 ((probs (ptr f32 mut)) (cdf (ptr f32 mut)) (logits (ptr f32)) (n i64)) -> i64
  (if (or (< n 0) (> n 1073741824) (ptr-null? probs) (ptr-null? cdf) (ptr-null? logits)) (return -1))
  (if (or (= (call-leaf v256-samp-partial probs logits n) 1)
          (= (call-leaf v256-samp-partial cdf logits n) 1)
          (= (call-leaf v256-samp-partial probs cdf n) 1)) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf v256-samp-softmax256 probs cdf logits n)))
  (return (call-leaf v256-samp-softmax-scalar probs cdf logits n)))

;; Startup: writes the compiler-owned CPU feature word once via (cpu-features-init! off) and returns the
;; live dispatch indicator. A nonzero off leaves the word at 0 (scalar arm). Call once at startup before
;; the first dispatch; consumers pass `getenv("ALIEN_NO_AVX2") != NULL`.
(def v256_sampling_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Dispatch indicator: 1 when this instance runs the AVX2 arm, 0 on the scalar arm. The CPUID probe
;; itself is (cpu-has-avx2-fma) after v256_sampling_init with 0; init with nonzero forces 0.
;; Tests use it to prove which arm is live.
(def v256_sampling_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))
