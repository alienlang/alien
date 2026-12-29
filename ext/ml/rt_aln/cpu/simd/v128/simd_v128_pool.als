;;; Portable four-lane SSE2 / AArch64 NEON-v2 mirror of simd_v512_pool.als.
;;; Freestanding Typed Alien-S: no allocation, libc, environment lookup or mutable state.
;;; Build with --allow-fp-simd --verify-ir, without --allow-static-mut.
;;;
;;; All lengths count f32 elements. All declared nonempty ranges are checked for wrap BEFORE
;;; any empty return, using unsigned addresses (including bit 63). Null pointers are invalid
;;; even for empty work. Pool and resize buffers must be disjoint, including scratch; normalize
;;; permits exact in-place operation but no partial overlap or output/parameter overlap.
;;; Padding must satisfy ph < kh and pw < kw. Rejected calls return -1 with zero writes.
;;; Success and empty work return 0. Each concurrent call owns its workspace.
;;;
;;; Only complete four-element blocks use SIMD; no padded lane or discarded tap does FP work.
;;; MaxPool propagates a quiet NaN before any FP comparison. NaN sign/payload is unspecified.
;;; A signaling NaN may raise FE_INVALID. Resize/normalize active arithmetic may raise flags.
;;; The kernels never change or clear the caller's FP environment.
;;; With round-to-nearest and gradual underflow, finite AvgPool error is at most
;;; 2^-18 * S / N, plus 2^-149 for final underflow, where S is the window sum of absolute
;;; values and N is its divisor. Vector blocks sum at most eight rows in f32, then widen
;;; to f64. More than 2^24 taps, inputs above 2^120, or a bound above
;;; 2^-15 * max(1, abs(mean)) select f64 instead.
;;; Ordinary [0,1] and [-1,1] windows therefore use SIMD, not unconditional scalar fallback.
;;; For finite normal intermediates, resize uses separate f32 multiply/add and has
;;; absolute error bounded by 2^-20 * max|v| + 2^-149.
;;; Normalize uses f32 subtract/multiply; error <= 4*2^-24*(abs(x)+abs(mean))*abs(scale)
;;; plus 2^-149*(1+abs(scale)), provided intermediates are finite. Other rounding modes
;;; retain window independence but are not covered by these round-to-nearest bounds.

;; Check each nonempty byte range before considering either empty range.
(def v128_pool_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u> (- an 1) (bit-not a))) (and (!= bn 0) (u> (- bn 1) (bit-not b)))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u<= a (+ b (- bn 1))) (u<= b (+ a (- an 1)))) 1 0)))

;; Baseline SIMD is available on both targets. A scalar sibling changes only this predicate.
(def v128_pool_has_simd () -> i64
  (return 1))

;; Stateless host query: pass nonzero for ALIEN_NO_SIMD=1 and select the scalar sibling.
(def v128_pool_init ((disable i64)) -> i64
  (return (if (= disable 0) (call-leaf v128_pool_has_simd) 0)))

;; Preserve the landed v512 capability-query ABI.
(def v128_pool_active () -> i64
  (return (call-leaf v128_pool_has_simd)))

;; Validate a non-null f32 range without signed-address rejection or byte-count wrap.
(def- vp-span ((p u64) (n i64)) -> i64
  (if (or (= p 0) (u>= n 2305843009213693952)) (return 0))
  (return (if (= (call-leaf v128_pool_check_overlap p (shl n 2) 0 0) 0) 1 0)))

;; Require two declared f32 ranges to be disjoint, after their individual validation.
(def- vp-apart ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (return (if (= (call-leaf v128_pool_check_overlap a (shl an 2) b (shl bn 2)) 0) 1 0)))

;; Dimensions are in [lo, 2^30], bounding subsequent index arithmetic.
(def- vp-dim ((d i64) (lo i64)) -> i64
  (return (if (and (>= d lo) (<= d 1073741824)) 1 0)))

;; Checked element product below 2^60, including zero factors.
(def- vp-count ((a i64) (b i64) (c i64)) -> i64
  (if (or (< a 0) (< b 0) (< c 0)) (return -1))
  (if (or (= a 0) (= b 0) (= c 0)) (return 0))
  (if (or (!= (umulh a b) 0) (u>= (* a b) 1152921504606846976)) (return -1))
  (let ((ab i64 (* a b)))
    (if (or (!= (umulh ab c) 0) (u>= (* ab c) 1152921504606846976)) (return -1))
    (return (* ab c))))

;; Keep the landed three-row workspace ABI, even though window reductions need no scratch.
(def v128_pool2d_ws_len ((w i64) (pw i64)) -> i64
  (if (or (= (call-leaf vp-dim w 0) 0) (= (call-leaf vp-dim pw 0) 0)) (return -1))
  (return (* 3 (+ w (* 2 pw)))))

;; Return 1 if any element of the window has magnitude bits above limit. Integer compares only, so a NaN raises nothing.
;; Needs at least four columns: a row tail is covered by the last four live elements, some of them seen twice.
(def- vp-above-wide ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64) (limit i64)) -> i64
  ;; Byte add with zero reinterprets integer lanes for the bytewise bit ops.
  (let* ((y i64 y0) (last i64 (- x1 4)) (zero v128 (v128-splat-u8 0)) (hits v128 (v128-splat-u8 0))
         (top v128 (v128-splat-i32 limit)) (mask v128 (v128-i8x16-add (v128-splat-i32 0x7fffffff) zero)))
    (while (< y y1)
      (let ((x i64 x0))
        (while (< x x1)
          (let ((mag v128 (v128-u8x16-and (load-v128-u8 src (+ base (+ (* y w) (if (< x last) x last)))) mask)))
            (set! hits (v128-u8x16-or hits (v128-i8x16-add (v128-i32x4-gt mag top) zero))))
          (set! x (+ x 4))))
      (set! y (+ y 1)))
    (return (if (= (v128-reduce-add-i32 hits) 0) 0 1))))

;; MaxPool must discover NaN by integer bits BEFORE any f64-gt reduction loop.
(def- vp-nan ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> i64
  (if (and (>= (- x1 x0) 4) (= (call-leaf v128_pool_has_simd) 1))
    (return (call-leaf vp-above-wide src base w y0 y1 x0 x1 0x7f800000)))
  (let ((y i64 y0))
    (while (< y y1)
      (let ((x i64 x0))
        (while (< x x1)
          (if (> (bit-and (f32->bits (load-f32 src (+ base (+ (* y w) x)))) 0x7fffffff) 0x7f800000) (return 1))
          (set! x (+ x 1))))
      (set! y (+ y 1)))
    (return 0)))

;; Maximum merge on NaN-free inputs, preserving negative zero in either tie order.
(def- vp-max-merge ((a f32) (b f32)) -> f32
  (return (bits->f32 (bit-or (f32->bits (f32-max a b)) (f32->bits (f32-max b a))))))

;; NaN-free maximum of at least four columns; a row tail is covered by the last four live elements.
(def- vp-max-wide ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> f32
  (let ((acc v128 (v128-splat-f32 (bits->f32 0xff800000))) (y i64 y0) (last i64 (- x1 4)))
    (while (< y y1)
      (let ((x i64 x0))
        (while (< x x1)
          (let ((v v128 (ptr-load-v128 src (+ base (+ (* y w) (if (< x last) x last))))))
            (set! acc (v128-f32x4-max acc v)))
          (set! x (+ x 4))))
      (set! y (+ y 1)))
    (let ((best f32 (call-leaf vp-max-merge (v128-extract-f32 acc 0) (v128-extract-f32 acc 1))))
      (set! best (call-leaf vp-max-merge best (v128-extract-f32 acc 2)))
      (return (call-leaf vp-max-merge best (v128-extract-f32 acc 3))))))

;; Scalar maximum is entered only after the integer NaN scan succeeds.
(def- vp-max-scalar ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> f32
  (let ((best f32 (bits->f32 0xff800000)) (y i64 y0))
    (while (< y y1)
      (let ((x i64 x0))
        (while (< x x1)
          (let ((v f32 (load-f32 src (+ base (+ (* y w) x)))))
            (if (= (f64-gt (f32->f64 v) (f32->f64 best)) 1) (set! best v))
            (if (and (= (bit-and (f32->bits best) 0x7fffffff) 0) (= (bit-and (f32->bits v) 0x7fffffff) 0))
              (set! best (bits->f32 (bit-or (f32->bits best) (f32->bits v))))))
          (set! x (+ x 1))))
      (set! y (+ y 1)))
    (return best)))

;; Quiet NaN returns here before either comparison-based helper can run.
(def- vp-max-window ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> f32
  (if (= (call-leaf vp-nan src base w y0 y1 x0 x1) 1) (return (bits->f32 0x7fc00000)))
  (if (and (>= (- x1 x0) 4) (= (call-leaf v128_pool_has_simd) 1))
    (let ((v f32 (call-leaf vp-max-wide src base w y0 y1 x0 x1)))
      ;; SSE2 and NEON zero ties differ; the rare zero result uses the exact scalar merge.
      (if (!= (bit-and (f32->bits v) 0x7fffffff) 0) (return v))))
  (return (call-leaf vp-max-scalar src base w y0 y1 x0 x1)))

;; Sum of absolute values for the conservative, divisor-aware fast-path bound. Eight-row f32 blocks as in vp-avg-wide:
;; the sum is at most 2^-21 too low, far inside the factor of eight that 2^-18 leaves over the real block error.
;; max(v, 0 - v) is the magnitude; the caller has excluded NaN, so it raises nothing.
(def- vp-magnitude ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> f64
  (let ((sum f64 0.0) (x i64 x0) (zero v128 (v128-splat-f32 0.0)))
    (while (<= (+ x 4) x1)
      (let ((y i64 y0))
        (while (< y y1)
          (let* ((end i64 (if (< (+ y 8) y1) (+ y 8) y1)) (acc v128 zero) (k i64 y))
            (while (< k end)
              (let ((v v128 (ptr-load-v128 src (+ base (+ (* k w) x)))))
                (set! acc (v128-f32x4-add acc (v128-f32x4-max v (v128-f32x4-sub zero v)))))
              (set! k (+ k 1)))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 0))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 1))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 2))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 3))))
            (set! y end))))
      (set! x (+ x 4)))
    (while (< x x1)
      (let ((y i64 y0))
        (while (< y y1)
          (set! sum (f64+ sum (f64-abs (f32->f64 (load-f32 src (+ base (+ (* y w) x)))))))
          (set! y (+ y 1))))
      (set! x (+ x 1)))
    (return sum)))

;; The mean's absolute bound MUST divide by N, not merely bound the unnormalized sum.
(def- vp-avg-bound ((s f64) (n i64)) -> f64
  (return (f64/ (f64* 0.000003814697265625 s) (i64->f64 n))))

;; Eight-row f32 blocks, widened lane-by-lane before accumulation; no horizontal f32 cancellation.
(def- vp-avg-wide ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64)) -> f64
  (let ((sum f64 0.0) (x i64 x0))
    (while (<= (+ x 4) x1)
      (let ((y i64 y0))
        (while (< y y1)
          (let* ((end i64 (if (< (+ y 8) y1) (+ y 8) y1))
                 (acc v128 (ptr-load-v128 src (+ base (+ (* y w) x)))) (k i64 (+ y 1)))
            (while (< k end)
              (set! acc (v128-f32x4-add acc (ptr-load-v128 src (+ base (+ (* k w) x)))))
              (set! k (+ k 1)))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 0))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 1))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 2))))
            (set! sum (f64+ sum (f32->f64 (v128-extract-f32 acc 3))))
            (set! y end))))
      (set! x (+ x 4)))
    (while (< x x1)
      (let ((y i64 y0))
        (while (< y y1)
          (set! sum (f64+ sum (f32->f64 (load-f32 src (+ base (+ (* y w) x))))))
          (set! y (+ y 1))))
      (set! x (+ x 1)))
    (return sum)))

;; Independent f64 fallback with NaN propagation and clamping to the finite input range.
(def- vp-avg-scalar ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64) (n i64)) -> f32
  (let ((sum f64 0.0) (lo f64 0.0) (hi f64 0.0) (y i64 y0))
    (if (= (call-leaf vp-nan src base w y0 y1 x0 x1) 1) (return (bits->f32 0x7fc00000)))
    (while (< y y1)
      (let ((x i64 x0))
        (while (< x x1)
          (let ((v f64 (f32->f64 (load-f32 src (+ base (+ (* y w) x))))))
            (set! sum (f64+ sum v))
            (if (= (f64-lt v lo) 1) (set! lo v))
            (if (= (f64-gt v hi) 1) (set! hi v)))
          (set! x (+ x 1))))
      (set! y (+ y 1)))
    (let ((mean f64 (f64/ sum (i64->f64 n))))
      (if (= (f64-eq mean mean) 0) (return (bits->f32 0x7fc00000)))
      (if (= (f64-lt mean lo) 1) (set! mean lo))
      (if (= (f64-gt mean hi) 1) (set! mean hi))
      (return (f64->f32 mean)))))

;; Ordinary bounded windows stay vectorized; severe cancellation and extremes use f64.
(def- vp-avg-window ((src (ptr f32)) (base i64) (w i64) (y0 i64) (y1 i64) (x0 i64) (x1 i64) (n i64)) -> f32
  (if (and (>= (- x1 x0) 4) (<= n 16777216) (= (call-leaf v128_pool_has_simd) 1)
           (= (call-leaf vp-above-wide src base w y0 y1 x0 x1 0x7b800000) 0))
    (let* ((s f64 (call-leaf vp-magnitude src base w y0 y1 x0 x1))
           (mean f64 (f64/ (call-leaf vp-avg-wide src base w y0 y1 x0 x1) (i64->f64 n)))
           (scale f64 (if (= (f64-gt (f64-abs mean) 1.0) 1) (f64-abs mean) 1.0)))
      (if (= (f64-le (call-leaf vp-avg-bound s n) (f64* 0.000030517578125 scale)) 1) (return (f64->f32 mean)))))
  (return (call-leaf vp-avg-scalar src base w y0 y1 x0 x1 n)))

;; Validate all ranges, geometry, products and overlaps before any write or empty return.
(def- vp-pool-check ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                     (src i64) (sn i64) (dst i64) (dn i64) (ws i64) (wn i64)) -> i64
  (if (or (= (call-leaf vp-span src sn) 0) (= (call-leaf vp-span dst dn) 0) (= (call-leaf vp-span ws wn) 0)
          (= (call-leaf vp-dim planes 0) 0) (= (call-leaf vp-dim h 0) 0) (= (call-leaf vp-dim w 0) 0)
          (= (call-leaf vp-dim kh 1) 0) (= (call-leaf vp-dim kw 1) 0) (= (call-leaf vp-dim sh 1) 0)
          (= (call-leaf vp-dim sw 1) 0) (< ph 0) (< pw 0) (>= ph kh) (>= pw kw)
          (and (> h 0) (< (+ h (* 2 ph)) kh)) (and (> w 0) (< (+ w (* 2 pw)) kw))
          (< wn (call-leaf v128_pool2d_ws_len w pw)) (= (call-leaf vp-apart src sn dst dn) 0)
          (= (call-leaf vp-apart ws wn src sn) 0) (= (call-leaf vp-apart ws wn dst dn) 0)) (return -1))
  (if (or (= h 0) (= w 0)) (return 0))
  (let ((in i64 (call-leaf vp-count planes h w))
        (out i64 (call-leaf vp-count planes (+ (/ (- (+ h (* 2 ph)) kh) sh) 1) (+ (/ (- (+ w (* 2 pw)) kw) sw) 1))))
    (if (or (< in 0) (< out 0) (< sn in) (< dn out)) (return -1))
    (return (if (= planes 0) 0 1))))

;; Visit exactly each live window; nothing outside its clipped rectangle participates.
(def- vp-pool ((op i64) (planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
               (whole i64) (src (ptr f32)) (dst (ptr f32 mut))) -> i64
  (let ((oh i64 (+ (/ (- (+ h (* 2 ph)) kh) sh) 1)) (ow i64 (+ (/ (- (+ w (* 2 pw)) kw) sw) 1)) (p i64 0) (o i64 0))
    (while (< p planes)
      (let ((iy i64 0) (base i64 (* p (* h w))))
        (while (< iy oh)
          (let* ((y i64 (- (* iy sh) ph)) (y0 i64 (if (< y 0) 0 y)) (y1 i64 (if (< (+ y kh) h) (+ y kh) h)) (ix i64 0))
            (while (< ix ow)
              (let* ((x i64 (- (* ix sw) pw)) (x0 i64 (if (< x 0) 0 x)) (x1 i64 (if (< (+ x kw) w) (+ x kw) w))
                     (n i64 (if (= whole 1) (* kh kw) (* (- y1 y0) (- x1 x0)))))
                (put-f32! dst o
                  (if (= op 0) (call-leaf vp-max-window src base w y0 y1 x0 x1)
                               (call-leaf vp-avg-window src base w y0 y1 x0 x1 n))))
              (set! o (+ o 1))
              (set! ix (+ ix 1))))
          (set! iy (+ iy 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Maximum over kh x kw windows with implicit -inf padding and the landed workspace ABI.
(def v128_maxpool2d_f32 ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                        (src (ptr f32)) (sn i64) (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((r i64 (call-leaf vp-pool-check planes h w kh kw sh sw ph pw (ptr-addr src) sn (ptr-addr dst) dn (ptr-addr ws) wn)))
    (if (< r 1) (return r))
    (return (call-leaf vp-pool 0 planes h w kh kw sh sw ph pw 0 src dst))))

;; Average with zero padding: count_pad=1 divides by kh*kw, otherwise by live elements.
(def v128_avgpool2d_f32 ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                        (count_pad i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (if (and (!= count_pad 0) (!= count_pad 1)) (return -1))
  (let ((r i64 (call-leaf vp-pool-check planes h w kh kw sh sw ph pw (ptr-addr src) sn (ptr-addr dst) dn (ptr-addr ws) wn)))
    (if (< r 1) (return r))
    (return (call-leaf vp-pool 1 planes h w kh kw sh sw ph pw count_pad src dst))))

;; Copy live elements without FP arithmetic or reading a discarded resize tap.
(def- vp-copy-tail ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64) (start i64)) -> i64
  (let ((i i64 start))
    (while (< i n)
      (put-f32! dst (+ d i) (load-f32 src (+ s i)))
      (set! i (+ i 1)))
    (return 0)))

;; Complete four-lane copies plus the exact scalar tail.
(def- vp-copy-v128 ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (ptr-put-v128! dst (+ d i) (ptr-load-v128 src (+ s i)))
      (set! i (+ i 4)))
    (return (call-leaf vp-copy-tail src s dst d n i))))

;; ---- Bilinear resize ----

;; A blended output is w0 * a + w1 * b. Unlike a + t * (b - a), this keeps two equal infinities.
;; If w1 is zero, select a without doing arithmetic on either tap.
;;
;; Rows are resized across columns first and the last two are kept, so an enlarged image computes each input row once.
;; The workspace holds seven rows of ow elements: the index of a as a u32, w0, w1, the gathered a and b, and the two
;; resized rows. b is the element after a, and bit 31 of the index marks an unused b.

;; Returns the f32 elements of workspace that v128_resize_bilinear_f32 needs for output width ow, or -1 if ow is outside
;; [0, 2^30].
(def v128_resize_ws_len ((ow i64)) -> i64
  (if (= (call-leaf vp-dim ow 0) 0) (return -1))
  (return (* 7 ow)))

;; Pointer to element i of the workspace. A leaf cannot take one pointer both to read and to write, so the caller passes
;; this for the second of two separate rows.
(def- vp-row ((ws (ptr f32 mut)) (i i64)) -> (values (ptr f32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; vp-row for a row of u32.
(def- vp-row-u32 ((ws (ptr f32 mut)) (i i64)) -> (values (ptr u32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; Compute an exact half-pixel or corner numerator with the matching denominator. Split the integer
;; part before FP conversion, preventing a large coordinate from rounding onto a different tap.
(def- vp-coord-num ((i i64) (n i64) (m i64) (den i64) (corners i64)) -> i64
  (let ((x i64 (if (= corners 1) (* i (- n 1)) (- (* (+ (* 2 i) 1) n) m)))
        (top i64 (* (- n 1) den)))
    (return
      (cond
        ((< x 0) 0)
        ((> x top) top)
        (t x)))))

;; Fills the column indices, where idx is row 0 of the workspace, and the weights.
(def- vp-columns-plan ((iw i64) (ow i64) (corners i64) (idx (ptr u32 mut)) (ws (ptr f32 mut))) -> i64
  (let ((i i64 0) (den i64 (if (= corners 1) (if (> ow 1) (- ow 1) 1) (* 2 ow))))
    (while (< i ow)
      (let* ((x i64 (call-leaf vp-coord-num i iw ow den corners)) (x0 i64 (/ x den))
             (fr f64 (f64/ (i64->f64 (- x (* x0 den))) (i64->f64 den))) (w1 f32 (f64->f32 fr)))
        (put-u32! idx i (if (= (f32->bits w1) 0) (+ x0 0x80000000) x0))
        (put-f32! ws (+ ow i) (f64->f32 (f64- 1.0 fr)))
        (put-f32! ws (+ (* 2 ow) i) w1))
      (set! i (+ i 1)))
    (return 0)))

;; Blends the gathered rows starting at i; a zero second weight copies the first tap unchanged.
(def- vp-blend-row-tail ((ws (ptr f32 mut)) (n i64) (o i64) (start i64) (end i64)) -> i64
  (let ((i i64 start))
    (while (< i end)
      (let ((w1 f32 (load-f32 ws (+ (* 2 n) i))) (a f32 (load-f32 ws (+ (* 3 n) i))))
        (put-f32! ws (+ o i)
          (if (= (f32->bits w1) 0) a
            (f32+ (f32* (load-f32 ws (+ n i)) a) (f32* w1 (load-f32 ws (+ (* 4 n) i)))))))
      (set! i (+ i 1)))
    (return 0)))

;; Blend full, nondegenerate blocks. Blocks with a zero weight use the exact scalar select, never FP on a dead tap.
(def- vp-blend-row-v128 ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (let ((i i64 0) (zero v128 (v128-splat-i32 0)))
    (while (<= (+ i 4) n)
      (let ((w1 v128 (ptr-load-v128 ws (+ (* 2 n) i))))
        (if (= (v128-reduce-add-i32 (v128-i32x4-eq w1 zero)) 0)
          (ptr-put-v128! ws (+ o i)
            (v128-f32x4-add (v128-f32x4-mul (ptr-load-v128 ws (+ n i)) (ptr-load-v128 ws (+ (* 3 n) i)))
                            (v128-f32x4-mul w1 (ptr-load-v128 ws (+ (* 4 n) i)))))
          (call-leaf vp-blend-row-tail ws n o i (+ i 4))))
      (set! i (+ i 4)))
    (return (call-leaf vp-blend-row-tail ws n o i n))))

;; Gathers a and b for n outputs from the input row at src + r. An unused b is filled with zero without reading the source.
(def- vp-gather ((src (ptr f32)) (r i64) (idx (ptr u32)) (a (ptr f32 mut)) (b (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((x i64 (load-u32 idx i)))
        (if (< x 0x80000000)
          (progn
            (put-f32! a i (load-f32 src (+ r x)))
            (put-f32! b i (load-f32 src (+ (+ r x) 1))))
          (progn
            (put-f32! a i (load-f32 src (+ r (- x 0x80000000))))
            (put-f32! b i 0.0))))
      (set! i (+ i 1)))
    (return 0)))

;; Resizes the input row at src + r across columns into ws + o.
(def- vp-resize-row ((src (ptr f32)) (r i64) (ws (ptr f32 mut)) (ow i64) (o i64)) -> i64
  (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf vp-row-u32 ws 0)
    (let-mv ((a (ptr f32 mut)) (j i64)) (call-leaf vp-row ws (* 3 ow))
      (let-mv ((b (ptr f32 mut)) (k i64)) (call-leaf vp-row ws (* 4 ow))
        (call-leaf vp-gather src r idx a b ow))))
  (if (and (= (call-leaf v128_pool_has_simd) 1) (>= ow 4))
    (call-leaf vp-blend-row-v128 ws ow o)
    (call-leaf vp-blend-row-tail ws ow o 0 ow))
  (return 0))

;; Blends two rows starting at i. The caller only uses this helper for nonzero second weights.
(def- vp-blend-tail ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64)
                      (n i64) (i0 i64)) -> i64
  (let ((i i64 i0))
    (while (< i n)
      (put-f32! dst (+ o i) (f32+ (f32* w0 (load-f32 in (+ a i))) (f32* w1 (load-f32 in (+ b i)))))
      (set! i (+ i 1)))
    (return 0)))

;; Blends complete vertical groups, then uses the same f32 operations in the scalar tail.
(def- vp-blend-v128 ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64)
                      (n i64)) -> i64
  (let ((i i64 0) (v0 v128 (v128-splat-f32 w0)) (v1 v128 (v128-splat-f32 w1)))
    (while (<= (+ i 4) n)
      (ptr-put-v128! dst (+ o i)
        (v128-f32x4-add (v128-f32x4-mul v0 (ptr-load-v128 in (+ a i)))
                        (v128-f32x4-mul v1 (ptr-load-v128 in (+ b i)))))
      (set! i (+ i 4)))
    (return (call-leaf vp-blend-tail in a b w0 w1 dst o n i))))

;; Copies or blends the selected vertical rows. The second row is not read when it has zero weight.
(def- vp-blend ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((wide i64 (if (>= n 4) (call-leaf v128_pool_has_simd) 0)))
    (if (= (f32->bits w1) 0)
      (return (if (= wide 1) (call-leaf vp-copy-v128 in a dst o n) (call-leaf vp-copy-tail in a dst o n 0))))
    (return (if (= wide 1) (call-leaf vp-blend-v128 in a b w0 w1 dst o n)
                          (call-leaf vp-blend-tail in a b w0 w1 dst o n 0)))))

;; Resizes one plane at src + s to dst + d. If the width does not change, columns map to themselves and rows blend
;; straight from src.
(def- vp-resize-plane ((ih i64) (iw i64) (oh i64) (ow i64) (corners i64) (src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64)
                        (ws (ptr f32 mut))) -> i64
  (let ((ra i64 (* 5 ow)) (rb i64 (* 6 ow)) (ya i64 -1) (yb i64 -1) (oy i64 0) (den i64 (if (= corners 1) (if (> oh 1) (- oh 1) 1) (* 2 oh))))
    (while (< oy oh)
      (let* ((y i64 (call-leaf vp-coord-num oy ih oh den corners)) (y0 i64 (/ y den))
             (fr f64 (f64/ (i64->f64 (- y (* y0 den))) (i64->f64 den))) (w1 f32 (f64->f32 fr))
             (w0 f32 (f64->f32 (f64- 1.0 fr))) (o i64 (+ d (* oy ow))) (r i64 (+ s (* y0 iw))))
        (if (= iw ow)
          (call-leaf vp-blend src r (+ r iw) w0 w1 dst o ow)
          (progn
            (if (!= ya y0)
              (let ((q i64 ra) (z i64 ya))
                (set! ra rb)
                (set! ya yb)
                (set! rb q)
                (set! yb z)))
            (if (!= ya y0)
              (progn
                (call-leaf vp-resize-row src r ws ow ra)
                (set! ya y0)))
            (if (and (!= (f32->bits w1) 0) (!= yb (+ y0 1)))
              (progn
                (call-leaf vp-resize-row src (+ r iw) ws ow rb)
                (set! yb (+ y0 1))))
            (call-leaf vp-blend ws ra rb w0 w1 dst o ow))))
      (set! oy (+ oy 1)))
    (return 0)))

;; Resize c planes with half-pixel mapping (corners=0) or corner alignment (corners=1).
;; Empty input requires empty output. ws needs v128_resize_ws_len elements.
(def v128_resize_bilinear_f32 ((c i64) (ih i64) (iw i64) (oh i64) (ow i64) (corners i64) (src (ptr f32)) (sn i64)
                                   (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (wa i64 (ptr-addr ws))
        (in i64 (call-leaf vp-count c ih iw)) (out i64 (call-leaf vp-count c oh ow))
        (tmp i64 (call-leaf v128_resize_ws_len ow)))
    (if (or (= (call-leaf vp-span sa sn) 0) (= (call-leaf vp-span da dn) 0) (= (call-leaf vp-span wa wn) 0)
            (= (call-leaf vp-dim c 0) 0) (= (call-leaf vp-dim ih 0) 0) (= (call-leaf vp-dim iw 0) 0)
            (= (call-leaf vp-dim oh 0) 0) (< tmp 0) (and (!= corners 0) (!= corners 1))
            (and (or (= ih 0) (= iw 0)) (> oh 0) (> ow 0))
            (< in 0) (< out 0) (< sn in) (< dn out) (< wn tmp))
      (return -1))
    (if (or (= (call-leaf vp-apart sa sn da dn) 0) (= (call-leaf vp-apart wa wn sa sn) 0)
            (= (call-leaf vp-apart wa wn da dn) 0))
      (return -1))
    (if (= out 0) (return 0))
    (let ((p i64 0))
      (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf vp-row-u32 ws 0)
        (call-leaf vp-columns-plan iw ow corners idx ws))
      (while (< p c)
        (call-leaf vp-resize-plane ih iw oh ow corners src (* p (* ih iw)) dst (* p (* oh ow)) ws)
        (set! p (+ p 1)))
      (return 0))))

;; ---- Image normalize ----

;; Scalar tail performs exactly subtract then multiply on live elements.
(def- vp-normalize-tail ((src (ptr f32)) (dst (ptr f32 mut)) (i0 i64) (end i64) (mean f32) (scale f32)) -> i64
  (let ((i i64 i0))
    (while (< i end)
      (put-f32! dst i (f32* (f32- (load-f32 src i) mean) scale))
      (set! i (+ i 1)))
    (return 0)))

;; Complete four-lane groups with the same scalar operations and an exact tail.
(def- vp-normalize-v128 ((src (ptr f32)) (dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (let ((m v128 (v128-splat-f32 mean)) (s v128 (v128-splat-f32 scale)) (i i64 o) (e i64 (+ o n)))
    (while (<= (+ i 4) e)
      (ptr-put-v128! dst i (v128-f32x4-mul (v128-f32x4-sub (ptr-load-v128 src i) m) s))
      (set! i (+ i 4)))
    (return (call-leaf vp-normalize-tail src dst i e mean scale))))

;; dst=(src-mean[c])*inv_std[c] over n images with c planes of hw pixels; exact in-place is legal.
(def v128_img_normalize_chw_f32 ((n i64) (c i64) (hw i64) (src (ptr f32)) (sn i64) (mean (ptr f32)) (mn i64)
                                (inv_std (ptr f32)) (vn i64) (dst (ptr f32 mut)) (dn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (ma i64 (ptr-addr mean)) (va i64 (ptr-addr inv_std))
        (all i64 (call-leaf vp-count n c hw)))
    (if (or (= (call-leaf vp-span sa sn) 0) (= (call-leaf vp-span da dn) 0) (= (call-leaf vp-span ma mn) 0)
            (= (call-leaf vp-span va vn) 0) (= (call-leaf vp-dim n 0) 0) (= (call-leaf vp-dim c 0) 0)
            (= (call-leaf vp-dim hw 0) 0) (< mn c) (< vn c) (< all 0) (< sn all) (< dn all)) (return -1))
    (if (or (and (!= sa da) (= (call-leaf vp-apart sa sn da dn) 0))
            (= (call-leaf vp-apart da dn ma mn) 0) (= (call-leaf vp-apart da dn va vn) 0)) (return -1))
    (if (= all 0) (return 0))
    (let ((p i64 0) (k i64 0) (wide i64 (call-leaf v128_pool_has_simd)))
      (while (< p (* n c))
        (if (and (= wide 1) (>= hw 4))
          (call-leaf vp-normalize-v128 src dst (* p hw) hw (load-f32 mean k) (load-f32 inv_std k))
          (call-leaf vp-normalize-tail src dst (* p hw) (* (+ p 1) hw) (load-f32 mean k) (load-f32 inv_std k)))
        (set! k (if (= (+ k 1) c) 0 (+ k 1)))
        (set! p (+ p 1)))
      (return 0))))
