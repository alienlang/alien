;;; Freestanding AVX-512F loss leaves. Compile with --allow-fp-simd --verify-ir.
;;; Pointer lengths count elements, and the kernels validate every complete
;;; declared span, not just the part the dimensions use. Dimensions must be in
;;; [0, 2^30], f32 lengths in [0, 2^61 - 1] and 64-bit lengths in [0, 2^60 - 1];
;;; a span may not wrap the address space. Every argument is checked before empty
;;; work, and invalid calls return -1 without writes. An exact output/input base
;;; alias is supported whatever the declared lengths, while a partial declared
;;; overlap is rejected. Loss outputs must be disjoint from all operands, and
;;; read-only operands may overlap each other. Callers own the live pointer spans.
;;; Loss outputs are f64, gradients and log probabilities are f32. CE loss is per
;;; row, unscaled; MSE, Huber and KL losses use scale. No allocation or libc, and
;;; the kernels keep no shared mutable state. ALIEN_NO_AVX512=1 is the only token
;;; that selects the scalar path through cpu-has-avx512; any other value, an empty
;;; one included, has no effect, and x86-64-none has no environment at all. Short
;;; work stays scalar because the wide setup would cost more than it saves:
;;; log-softmax and CE go wide from v = 4, MSE and Huber from n = 8, and the KL
;;; gradient from v = 8. KL forward statistics are always scalar f64.
;;;
;;; Row routing is decided before any write, from one statistics pass over the
;;; row maximum and minimum. A finite row whose spread in f64 is at most
;;; 87.0 can go wide: exp(-87) is a normal f32, the f32 differences cannot round
;;; below -87, and the wide exponential has no live mask that could attenuate a
;;; boundary lane. A masked row (|top| <= 2^23) where every lane is either within
;;; 86.5 of the top or at least 746.5 below it (such as -1e9 or -Inf masks, whose
;;; true exp is exact 0 in both f64 and f32) stays on the AVX-512 path, zeroing
;;; masked lanes to +0.0 without NaN or trap risk. A row holding any lane in the
;;; intermediate window (top - 746.5, top - 86.5), a NaN lane, or |top| > 2^23
;;; runs in scalar f64, where the exponential stays f64 until the final f32
;;; gradient store, so a losing lane 88 or 104 below the top neither vanishes nor
;;; takes subnormal f32 quantization that a large scale would then lift. A NaN lane, a
;;; +Inf top, or a row of only -Inf gives NaN for the whole row, except an ignored
;;; CE row, which the kernel never reads. A -Inf lane beside finite logits has
;;; probability 0 and log probability -Inf. MSE and Huber keep screened f32
;;; chunks and exact f64 for extreme or non-finite neighbours, and a gradient's
;;; bits do not depend on its neighbours, its chunk, or in-place aliasing. KL
;;; skips a zero probability without reading its log probability, and negative
;;; probabilities give a NaN loss.
;;;
;;; Scope: the accuracy statements here assume the default IEEE-754 state, which
;;; is round-to-nearest-even with FTZ and DAZ both off; the kernels do not check
;;; or restore MXCSR, so a caller who changes it gets whatever that state does to
;;; the arithmetic. Floating-point exception flags are not part of the contract,
;;; and the wide and scalar paths may set different ones, although scale and
;;; delta are classified purely by bits before any floating-point comparison, so
;;; a signaling NaN control returns -1 without signaling even when invalid traps
;;; are live, while NaN or infinite data may still raise invalid in the usual
;;; IEEE ways, x86 min/max on a NaN lane included. The f64 loss and the f32
;;; per-element outputs also have different ranges on purpose: an MSE or Huber loss sum, or a CE or KL loss, can stay a finite
;;; f64 far past FLT_MAX at the same time as a gradient or log probability it
;;; comes with overflows f32 to an infinity, and neither one clamps the other.
;;; Subnormal f32 outputs keep the value the final rounding gives them, and the
;;; scalar exponential returns 0 only 745 below the top, where the true weight
;;; has already underflowed f64.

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

;; Check dimensions and a declared f32 length before multiplying byte widths. The
;; caps keep every byte count inside i64, and the overlap checks below then see
;; each complete declared span, so they also settle whether one wraps.
(def- loss-fits ((r i64) (v i64) (len i64)) -> i64
  (return (if (and (>= r 0) (<= r 1073741824) (>= v 0) (<= v 1073741824)
                   (>= len 0) (<= len 2305843009213693951) (<= (* r v) len)) 1 0)))

;; The same length check for a 64-bit buffer holding one slot per row.
(def- loss-fits64 ((r i64) (len i64)) -> i64
  (return (if (and (>= len 0) (<= len 1152921504606846975) (>= len r)) 1 0)))

;; Classify scalar controls by bits before any floating-point comparison, so a
;; signaling NaN returns -1 without raising invalid under live traps. A finite
;; magnitude has absolute bits at most FLT_MAX (2139095039); signed scales are legal.
(def- loss-scale-valid ((scale f32)) -> i64
  (return (if (<= (bit-and (f32->bits scale) 2147483647) 2139095039) 1 0)))

;; A mutable vector may exactly equal a source base, but both declared spans must
;; be valid and a partial declared overlap is never legal.
(def- loss-alias ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (let ((k i64 (call-leaf v512_loss_check_overlap a an b bn)))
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
;; The deep-row path relies on this staying f64 far below the f32 domain.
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

;; Route a row before any write: 2 when the top isn't finite (a +Inf top, a NaN
;; top, or no finite lane at all), 1 when -Inf sits beside finite logits or the
;; spread in f64 passes 87.0, and 0 otherwise. The bound is inclusive on purpose,
;; because exp(-87) is still a normal f32 and an f32 difference whose exact value
;; is at least -87 can't round below -87.
(def- loss-row-mode ((top f32) (low f32)) -> i64
  (if (>= (bit-and (f32->bits top) 2147483647) 2139095040) (return 2))
  (if (= (bit-and (f32->bits low) 4294967295) 4286578688) (return 1))
  (return (if (= (f64-le (f64- (f32->f64 top) (f32->f64 low)) 87.0) 1) 0 1)))

;; Scalar row top and route, repeating loss-row-mode because a call costs more
;; than the route on a short row. Min and max return their second operand on NaN,
;; so a NaN lane away from the start stays visible to the exponential sum instead.
(def- loss-row-scalar ((x (ptr f32)) (o i64) (n i64)) -> (values f32 i64)
  (let ((m f32 (load-f32 x o)) (lo f32 (load-f32 x o)) (i i64 1))
    (while (< i n)
      (let ((v f32 (load-f32 x (+ o i))))
        (set! m (f32-max v m))
        (set! lo (f32-min v lo)))
      (set! i (+ i 1)))
    (if (>= (bit-and (f32->bits m) 2147483647) 2139095040) (return (values m 2)))
    (if (= (bit-and (f32->bits lo) 4294967295) 4286578688) (return (values m 1)))
    (return (values m (if (= (f64-le (f64- (f32->f64 m) (f32->f64 lo)) 87.0) 1) 0 1)))))

;; Vector row top and route from one pass over the logits. The scalar tail means
;; padding never participates, and negating the low vector turns the max
;; reduction the ISA offers into the minimum. A row under one vector takes the
;; scalar statistics instead, because two reductions cost more than its lanes.

;; Checks whether a finite-top row (|top| <= 2^23) with low < top - 87 has every
;; lane either >= top - 86.5 (normal f32 exp) or <= top - 746.5 (including -1e9
;; and -Inf, where exp(x - top) is exact 0 in both f64 and f32) and zero NaNs.
(def- loss-row-masked-wide ((x (ptr f32)) (o i64) (n i64) (top f32)) -> i64
  (attrs avx512)
  (local-buf cuts 8)
  (local-buf nb 64)
  (put-f32! cuts 0 (f64->f32 (f64- (f32->f64 top) 86.5)))
  (put-f32! cuts 4 (f64->f32 (f64- (f32->f64 top) 746.5)))
  (let ((vhi f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 cuts 0))))
        (vlo f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 cuts 4))))
        (absm i32x16 (v512-set1-i32 2147483647))
        (infb i32x16 (v512-set1-i32 2139095040))
        (nan-acc i32x16 (v512-setzero-i512))
        (mid-max f32x16 (v512-setzero-f32))
        (i i64 0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1))
             (vx f32x16 (v512-cast-i512->f32
               (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x (+ o i)))
                              (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) vhi)))))
             (ab i32x16 (v512-and-i512 (v512-cast-f32->i512 vx) absm))
             (mid f32x16 (v512-min-f32 (v512-max-f32 vx vlo) vhi))
             (dist f32x16 (v512-mul-f32 (v512-sub-f32 mid vlo) (v512-sub-f32 vhi mid))))
        (set! nan-acc (v512-or-i512 nan-acc (v512-sub-i32 infb ab)))
        (set! mid-max (v512-max-f32 mid-max dist))
        (set! i (+ i cnt))))
    (v512-storeu-i512 nb 0 nan-acc)
    (let ((sign-bits i64 0) (j i64 0))
      (while (< j 64)
        (set! sign-bits (bit-or sign-bits (load-u32 nb j)))
        (set! j (+ j 4)))
      (if (!= (bit-and sign-bits 2147483648) 0) (return 0)))
    (return (if (= (f64-eq (f32->f64 (v512-reduce-max-f32 mid-max)) 0.0) 1) 1 0))))

(def- loss-row-avx ((x (ptr f32)) (o i64) (n i64)) -> (values f32 i64)
  (attrs avx512)
  (if (< n 16)
    (let-mv ((m f32) (mode i64)) (call-leaf loss-row-scalar x o n)
      (if (and (= mode 1) (<= (bit-and (f32->bits m) 2147483647) 1258291200)
               (= (call-leaf loss-row-masked-wide x o n m) 1))
        (set! mode 3))
      (return (values m mode))))
  (local-buf bits 4)
  (put-f32! bits 0 (load-f32 x o))
  (let ((mv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (lv f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0))
    (while (<= (+ i 16) n)
      (let ((vx f32x16 (v512-loadu-f32 x (+ o i))))
        (set! mv (v512-max-f32 vx mv))
        (set! lv (v512-min-f32 vx lv)))
      (set! i (+ i 16)))
    (let ((m f32 (v512-reduce-max-f32 mv))
          (lo f32 (f32-neg (v512-reduce-max-f32 (v512-sub-f32 (v512-setzero-f32) lv)))))
      (while (< i n)
        (let ((v f32 (load-f32 x (+ o i))))
          (set! m (f32-max v m))
          (set! lo (f32-min v lo)))
        (set! i (+ i 1)))
      (let ((mode i64 (call-leaf loss-row-mode m lo)))
        (if (and (= mode 1) (<= (bit-and (f32->bits m) 2147483647) 1258291200)
                 (= (call-leaf loss-row-masked-wide x o n m) 1))
          (set! mode 3))
        (return (values m mode))))))

;; Fill a row with the canonical quiet NaN without touching its logits again.
(def- loss-nan-row ((d (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (put-f32! d (+ o i) (bits->f32 2143289344)) (set! i (+ i 1)))
    (return 0)))

;; Stable exp(x-top) for a row the router proved is at most 87.0 wide, optionally
;; stored into d. Each lane keeps an f32 sum and its TwoSum error, and both are
;; widened to f64 once per row. The result is the sum minus the top term, which is
;; exactly 1, so a clear winner keeps its small terms. Every finite difference is
;; at least -87, so no live mask, clamp or attenuation belongs here; a NaN lane
;; simply poisons the sum. Padding is top before subtraction, so unused lanes
;; cannot raise FP exceptions. Exponent bits are formed with integer additions,
;; requiring AVX-512F only.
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
             (z f32x16 (v512-sub-f32 vx vm))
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
          (let ((e f32x16 (v512-maskz-mov-f32 k (v512-mul-f32 p (v512-cast-i512->f32 eb)))))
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


;; Stable exp(x-top) for a masked-wide row (mode 3), where every lane is either
;; >= top - 86.5 or <= top - 746.5 (including -1e9 and -Inf). Active lanes use
;; the exact AVX-512 polynomial and TwoSum; masked lanes clamp safely to -87
;; before range reduction and multiply by 0.0, yielding exact +0.0 with no traps.
(def- loss-exp-avx-masked ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (top f32) (store i64)) -> f64
  (attrs avx512)
  (local-buf bits 8)
  (put-f32! bits 0 top)
  (put-f32! bits 4 (f64->f32 (f64- (f32->f64 top) 746.5)))
  (let ((vm f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0))))
        (vlo f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 4))))
        (zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0))
        (zmin f32x16 (v512-set1-f32 -87.0)) (i i64 0) (sum f64 0.0)
        (top1 i64 0) (hi f32x16 (v512-setzero-f32)) (lo f32x16 (v512-setzero-f32)))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1))
             (vx f32x16 (v512-cast-i512->f32
               (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x (+ o i)))
                              (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) vm)))))
             (vc f32x16 (v512-max-f32 vx vlo))
             (w f32x16 (v512-min-f32 (v512-max-f32 (v512-sub-f32 vc vlo) zero) one))
             (z f32x16 (v512-max-f32 (v512-sub-f32 vc vm) zmin))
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
          (let ((e f32x16 (v512-maskz-mov-f32 k (v512-mul-f32 (v512-mul-f32 p (v512-cast-i512->f32 eb)) w))))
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

;; Multiply a row in place (clear 0), zero it without reading (clear 1), or fill it
;; with the splatted value without reading (clear 2). No vectors live across calls.
(def- loss-scale-avx ((d (ptr f32 mut)) (o i64) (n i64) (scale f32) (clear i64)) -> i64
  (attrs avx512)
  (local-buf bits 4)
  (put-f32! bits 0 scale)
  (let ((vs f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 bits 0)))) (i i64 0))
    (while (< i n)
      (let* ((cnt i64 (if (< (- n i) 16) (- n i) 16)) (k i64 (- (shl 1 cnt) 1)))
        (if (= clear 1) (v512-mask-storeu-f32! k d (+ o i) (v512-setzero-f32))
          (v512-mask-storeu-f32! k d (+ o i)
            (if (= clear 2) vs (v512-mul-f32 (v512-maskz-loadu-f32 k d (+ o i)) vs))))
        (set! i (+ i cnt))))
    (return 0)))

;; One log-softmax row in scalar f64. The statistics precede every write and each
;; lane then reads itself before writing itself, so exact in-place work is safe.
(def- loss-log-scalar-row ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64) (m f32)) -> i64
  (let* ((sum f64 (call-leaf loss-exp-scalar x d o n m 0)) (ls f64 (call-leaf loss-log1p sum)) (i i64 0))
    (while (< i n)
      (put-f32! d (+ o i) (f64->f32 (f64- (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 m)) ls)))
      (set! i (+ i 1)))
    (return 0)))

;; One log-softmax row whose route the vector statistics decided. Only a row at
;; most 87.0 wide uses the f32 exponential and affine store.
(def- loss-log-avx-row ((x (ptr f32)) (d (ptr f32 mut)) (o i64) (n i64)) -> i64
  (attrs avx512)
  (let-mv ((m f32) (mode i64)) (call-leaf loss-row-avx x o n)
    (cond
      ((= mode 2) (call-leaf loss-scale-avx d o n (bits->f32 2143289344) 2))
      ((= mode 1) (call-leaf loss-log-scalar-row x d o n m))
      ((= mode 3) (call-leaf loss-log-store-avx x d o n m
                             (f64->f32 (call-leaf loss-log1p (call-leaf loss-exp-avx-masked x d o n m 0)))))
      (t (call-leaf loss-log-store-avx x d o n m
                    (f64->f32 (call-leaf loss-log1p (call-leaf loss-exp-avx x d o n m 0))))))
    (return 0)))

;; Row-wise stable log_softmax; in-place input/output is safe because stats precede writes.
(def v512_log_softmax_f32 ((rows i64) (v i64) (dst (ptr f32 mut)) (dl i64) (x (ptr f32)) (xl i64)) -> i64
  (if (or (ptr-null? dst) (ptr-null? x)
          (= (call-leaf loss-fits rows v dl) 0)
          (= (call-leaf loss-fits rows v xl) 0)) (return -1))
  (if (= (call-leaf loss-alias (ptr-addr dst) (* dl 4) (ptr-addr x) (* xl 4)) 0) (return -1))
  (if (or (= rows 0) (= v 0)) (return 0))
  (if (= v 1)
    (let ((r i64 0))
      (while (< r rows)
        (put-f32! dst r (if (>= (bit-and (f32->bits (load-f32 x r)) 2147483647) 2139095040)
                          (bits->f32 2143289344) 0.0))
        (set! r (+ r 1)))
      (return 0)))
  (let ((r i64 0))
    (while (< r rows)
      (let ((o i64 (* r v)))
        (if (and (cpu-has-avx512) (>= v 4))
          (call-leaf loss-log-avx-row x dst o v)
          (let-mv ((m f32) (mode i64)) (call-leaf loss-row-scalar x o v)
            (if (= mode 2) (call-leaf loss-nan-row dst o v)
              (call-leaf loss-log-scalar-row x dst o v m)))))
      (set! r (+ r 1)))
    (return 0)))

;; One CE row in scalar f64. An ordinary row stores normal f32 exponentials; a deep
;; or -Inf row stores nothing first, then recomputes each exponential in f64 in the
;; scaling pass, so a large scale never lifts subnormal f32 quantization. Reading
;; a lane immediately before writing it keeps exact in-place work bit-identical.
(def- loss-ce-scalar-row ((x (ptr f32)) (g (ptr f32 mut)) (l (ptr f64 mut)) (r i64) (o i64) (n i64)
                          (idx i64) (m f32) (mode i64) (scale f32)) -> i64
  (if (= mode 2)
    (progn (call-leaf loss-nan-row g o n) (put-f64! l r (bits->f64 0x7ff8000000000000)) (return 0)))
  (let* ((xt f64 (f32->f64 (load-f32 x (+ o idx))))
         (sum f64 (call-leaf loss-exp-scalar x g o n m (if (= mode 0) 1 0)))
         (diff f64 (f64- xt (f32->f64 m))) (ls f64 (call-leaf loss-log1p sum))
         (all f64 (f64+ 1.0 sum)) (sf f64 (f32->f64 scale)) (i i64 0)
         (gt f64 (f64/ (f64- (f64- (call-leaf loss-exp diff) 1.0) sum) all)) (k f64 (f64/ sf all)))
    (if (= mode 0)
      (while (< i n)
        (put-f32! g (+ o i) (f64->f32 (f64* (f32->f64 (load-f32 g (+ o i))) k)))
        (set! i (+ i 1)))
      (while (< i n)
        (put-f32! g (+ o i)
          (f64->f32 (f64* (call-leaf loss-exp (f64- (f32->f64 (load-f32 x (+ o i))) (f32->f64 m))) k)))
        (set! i (+ i 1))))
    (put-f32! g (+ o idx) (f64->f32 (f64* gt sf)))
    (put-f64! l r (f64- ls diff))
    (return 0)))

;; One CE row whose route the vector statistics decided, with the target gradient
;; formed in f64 so a clear winner keeps its small negative term.
(def- loss-ce-avx-row ((x (ptr f32)) (g (ptr f32 mut)) (l (ptr f64 mut)) (r i64) (o i64) (n i64)
                       (idx i64) (scale f32)) -> i64
  (attrs avx512)
  (let-mv ((m f32) (mode i64)) (call-leaf loss-row-avx x o n)
    (cond
      ((= mode 2)
       (progn (call-leaf loss-scale-avx g o n (bits->f32 2143289344) 2)
              (put-f64! l r (bits->f64 0x7ff8000000000000))))
      ((= mode 1) (call-leaf loss-ce-scalar-row x g l r o n idx m mode scale))
      (t (let* ((xt f64 (f32->f64 (load-f32 x (+ o idx))))
                (sum f64 (if (= mode 3)
                           (call-leaf loss-exp-avx-masked x g o n m 1)
                           (call-leaf loss-exp-avx x g o n m 1)))
                (diff f64 (f64- xt (f32->f64 m))) (ls f64 (call-leaf loss-log1p sum))
                (all f64 (f64+ 1.0 sum)) (sf f64 (f32->f64 scale))
                (gt f64 (f64/ (f64- (f64- (call-leaf loss-exp diff) 1.0) sum) all)))
           (call-leaf loss-scale-avx g o n (f64->f32 (f64/ sf all)) 0)
           (put-f32! g (+ o idx) (f64->f32 (f64* gt sf)))
           (put-f64! l r (f64- ls diff)))))
    (return 0)))

;; Fused per-row CE NLL and gradient (softmax - one_hot) * scale. Ignored rows are
;; zeroed without reading logits. Every target is validated before the first write.
(def v512_cross_entropy_fwd_bwd_f32 ((rows i64) (v i64) (x (ptr f32)) (xl i64) (targets (ptr i64)) (tl i64)
                                    (ignore_index i64) (scale f32) (grad (ptr f32 mut)) (gl i64)
                                    (loss (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? targets) (ptr-null? grad) (ptr-null? loss)
          (= (call-leaf loss-scale-valid scale) 0)
          (= (call-leaf loss-fits rows v xl) 0)
          (= (call-leaf loss-fits rows v gl) 0)
          (= (call-leaf loss-fits64 rows tl) 0)
          (= (call-leaf loss-fits64 rows ll) 0)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr grad) (* gl 4) (ptr-addr x) (* xl 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr x) (* xl 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr grad) (* gl 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr loss) (* ll 8) (ptr-addr targets) (* tl 8)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr grad) (* gl 4) (ptr-addr targets) (* tl 8)) 0)) (return -1))
  (let ((r i64 0))
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r)))
        (if (and (!= idx ignore_index) (or (< idx 0) (>= idx v))) (return -1)))
      (set! r (+ r 1)))
    (set! r 0)
    (while (< r rows)
      (let ((idx i64 (ptr-load-i64 targets r))
            (o i64 (* r v)))
        (cond
          ((= idx ignore_index)
           (progn
             (if (and (cpu-has-avx512) (>= v 4)) (call-leaf loss-scale-avx grad o v 0.0 1)
               (let ((i i64 0))
                 (while (< i v) (put-f32! grad (+ o i) 0.0) (set! i (+ i 1)))))
             (put-f64! loss r 0.0)))
          ((= v 1)
           (if (>= (bit-and (f32->bits (load-f32 x o)) 2147483647) 2139095040)
             (progn (put-f32! grad o (bits->f32 2143289344))
                    (put-f64! loss r (bits->f64 0x7ff8000000000000)))
             (progn (put-f32! grad o (f32* 0.0 scale)) (put-f64! loss r 0.0))))
          ((and (cpu-has-avx512) (>= v 4))
           (call-leaf loss-ce-avx-row x grad loss r o v idx scale))
          (t
           (let-mv ((m f32) (mode i64)) (call-leaf loss-row-scalar x o v)
             (call-leaf loss-ce-scalar-row x grad loss r o v idx m mode scale)))))
      (set! r (+ r 1)))
    (return 0)))

;; Shared validation for elementwise loss leaves, including empty/null/overlap cases.
(def- loss-check-element ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                          (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (if (or (ptr-null? p) (ptr-null? q) (ptr-null? g) (ptr-null? l)
          (< n 0) (> n 1073741824) (< pl n) (> pl 2305843009213693951)
          (< ql n) (> ql 2305843009213693951) (< gl n) (> gl 2305843009213693951)
          (< ll 1) (> ll 1152921504606846975)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr p) (* pl 4)) 0)
          (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr p) (* pl 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr g) (* gl 4)) 0)) (return -1))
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
  (if (and (cpu-has-avx512) (>= n 8))
    (put-f64! l 0 (f64* (call-leaf loss-element-wide n p q g 1.0 scale 0) (f32->f64 scale)))
    (put-f64! l 0 (f64* (call-leaf loss-element-scalar 0 n p q g 1.0 scale 0) (f32->f64 scale))))
  (return 0))

;; Huber sum loss * scale and clamped gradient, requiring finite positive delta.
;; Delta's raw bits settle that inline: any sign bit or zero falls outside
;; [1, FLT_MAX], subnormals included, and a signaling NaN never meets an FP
;; comparison. A delta below 2^-50 uses exact f64, as delta * residual could
;; vanish in f32.
(def v512_huber_loss_grad_f32 ((n i64) (p (ptr f32)) (pl i64) (q (ptr f32)) (ql i64)
                               (delta f32) (scale f32) (g (ptr f32 mut)) (gl i64) (l (ptr f64 mut)) (ll i64)) -> i64
  (let ((b i64 (bit-and (f32->bits delta) 4294967295)))
    (if (or (= (call-leaf loss-scale-valid scale) 0) (< b 1) (> b 2139095039)
            (!= (call-leaf loss-check-element n p pl q ql g gl l ll) 0)) (return -1)))
  (if (and (cpu-has-avx512) (>= n 8) (= (f32-ge delta 8.881784197001252e-16) 1))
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
          (= (call-leaf loss-fits rows v pl) 0)
          (= (call-leaf loss-fits rows v ql) 0)
          (= (call-leaf loss-fits rows v gl) 0)
          (= (call-leaf loss-fits64 rows ll) 0)) (return -1))
  (if (or (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr logp) (* pl 4)) 0)
          (= (call-leaf loss-alias (ptr-addr g) (* gl 4) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr logp) (* pl 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr q) (* ql 4)) 0)
          (!= (call-leaf v512_loss_check_overlap (ptr-addr l) (* ll 8) (ptr-addr g) (* gl 4)) 0)) (return -1))
  (let ((r i64 0))
    (while (< r rows)
      (let ((i i64 0) (o i64 (* r v)) (sum f64 0.0))
        (while (< i v)
          (let ((qi f64 (f32->f64 (load-f32 q (+ o i)))))
            (if (not (= (f64-eq qi 0.0) 1))
              (set! sum (f64+ sum (f64* qi (f64- (call-leaf loss-log qi) (f32->f64 (load-f32 logp (+ o i)))))))))
          (set! i (+ i 1)))
        (if (and (cpu-has-avx512) (>= v 8)) (call-leaf loss-kl-grad-avx q g o v scale)
          (progn (set! i 0)
            (while (< i v)
              (put-f32! g (+ o i) (f32* (load-f32 q (+ o i)) (f32-neg scale)))
              (set! i (+ i 1)))))
        (put-f64! l r (f64* sum (f32->f64 scale))))
      (set! r (+ r 1)))
    (return 0)))
