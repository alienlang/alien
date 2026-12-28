;;; ext/ml/rt_aln/cpu/simd/simd_v512_pool.als -- AVX-512F vision kernels of the Pure-Alien CPU runtime
;;;
;;; MaxPool2D, AvgPool2D, bilinear resize and per-channel image normalize over planar f32 images (CHW or NCHW).
;;; Freestanding Typed Alien-S: no allocation and no libc. The only undefined symbol is the weak `environ` of the CPU
;;; check.
;;; Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_pool.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v512_pool.o
;;;
;;; Each kernel runs sixteen f32 lanes when (cpu-has-avx512) holds and scalar code otherwise. ALIEN_NO_AVX512=1 selects
;;; the scalar code, and so does a row too narrow to gain from vectors. Both paths do the same IEEE operations in the
;;; same order, so results are bit-identical apart from the sign and payload of a NaN. They also raise the same invalid,
;;; divide-by-zero and overflow flags: an unused lane, or an input outside every window, takes part in no operation that
;;; could raise one. All of this holds in every rounding mode of the caller, and so does the rule that a pooling output
;;; depends on nothing outside its window.
;;;
;;; Calling convention:
;;;   - A buffer is (pointer, length in f32 elements). planes is N * C.
;;;   - A kernel checks every argument first, even when there is no work. It returns -1 before any write if a pointer is
;;;     null, a length is negative or too short, a dimension is outside [0, 2^30], a stride, kernel, padding or flag is
;;;     invalid, a buffer runs past the end of the address space, or two buffers overlap where that is not allowed.
;;;     Overlap counts every element of the declared lengths,
;;;     also those that the call would not touch. It returns 0 on success, and for empty work.
;;;   - ws is scratch memory that no other buffer or thread may use during the call. Split planes across threads with
;;;     one workspace each.

;; ---- Argument checks ----

;; Returns -1 if a range that is not empty runs past the end of the address space, even if the other one is empty. Else
;; returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, and 0 if not. Addresses and sizes are unsigned.
(def v512_pool_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (and (!= an 0) (u> (- an 1) (bit-not a))) (and (!= bn 0) (u> (- bn 1) (bit-not b)))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u<= a (+ b (- bn 1))) (u<= b (+ a (- an 1)))) 1 0)))

;; Returns 1 if the kernels take the AVX-512 path in this process, else 0.
(def v512_pool_active () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Returns 1 if two f32 buffers are possible and apart, else 0. A length that is negative or at least 2^61, or a range
;; that wraps, cannot be a real buffer, whatever the other one is.
(def- vp-apart ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (if (or (u>= an 2305843009213693952) (u>= bn 2305843009213693952)) (return 0))
  (return (if (= (call-leaf v512_pool_check_overlap a (shl an 2) b (shl bn 2)) 0) 1 0)))

;; Returns 1 if d is in [lo, 2^30], else 0.
(def- vp-dim ((d i64) (lo i64)) -> i64
  (return (if (and (>= d lo) (<= d 1073741824)) 1 0)))

;; Returns a * b * c if the factors are nonnegative and the product is below 2^60, else -1.
(def- vp-count ((a i64) (b i64) (c i64)) -> i64
  (if (or (< a 0) (< b 0) (< c 0)) (return -1))
  (if (or (= a 0) (= b 0) (= c 0)) (return 0))
  (if (or (!= (umulh a b) 0) (u>= (* a b) 1152921504606846976)) (return -1))
  (let ((ab i64 (* a b)))
    (if (or (!= (umulh ab c) 0) (u>= (* ab c) 1152921504606846976)) (return -1))
    (return (* ab c))))

;; ---- Pooling: window reductions ----

;; Every reduction computes out[oo + i] = in[p] op in[p + step] op ... over `taps` elements, with p = base + i * adv.
;; With step = w it reduces the rows of a window, and with step = 1 its columns.
;;
;; The maximum must keep NaN, but max returns its second operand if either one is NaN. So max(a, b) or max(b, a) is NaN
;; if a or b is, and the bitwise OR of the two is a NaN as well. Without a NaN both are equal and OR changes nothing,
;; except that the maximum of zeros with different signs is -0.

;; Scalar reduction: maximum if op is 0, else sum.
(def- vp-reduce ((op i64) (in (ptr f32)) (base i64) (adv i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64)
                 (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((p i64 (+ base (* i adv))) (acc f32 (load-f32 in p)) (k i64 1))
        (while (< k taps)
          (set! p (+ p step))
          (let ((v f32 (load-f32 in p)))
            (if (= op 0)
              (set! acc (bits->f32 (bit-or (f32->bits (f32-max acc v)) (f32->bits (f32-max v acc)))))
              (set! acc (f32+ acc v))))
          (set! k (+ k 1)))
        (put-f32! out (+ oo i) acc))
      (set! i (+ i 1)))
    (return 0)))

;; AVX-512 maximum for adv = 1 and the outputs in full vectors. Returns their number.
(def- vp-max-v512 ((in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (let* ((p i64 (+ base i)) (acc f32x16 (v512-loadu-f32 in p)) (k i64 1))
        (while (< k taps)
          (set! p (+ p step))
          (let ((v f32x16 (v512-loadu-f32 in p)))
            (set! acc (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 (v512-max-f32 acc v))
                                                         (v512-cast-f32->i512 (v512-max-f32 v acc))))))
          (set! k (+ k 1)))
        (v512-storeu-f32! out (+ oo i) acc))
      (set! i (+ i 16)))
    (return i)))

;; AVX-512 sum for adv = 1 and the outputs in full vectors. Returns their number.
(def- vp-sum-v512 ((in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (let* ((p i64 (+ base i)) (acc f32x16 (v512-loadu-f32 in p)) (k i64 1))
        (while (< k taps)
          (set! p (+ p step))
          (set! acc (v512-add-f32 acc (v512-loadu-f32 in p)))
          (set! k (+ k 1)))
        (v512-storeu-f32! out (+ oo i) acc))
      (set! i (+ i 16)))
    (return i)))

;; The next two reductions compute only some outputs. pat has 64 bits and repeats every per <= 16 of them. An unused
;; lane loads zeros, which raise no flag, and is not stored.

;; Returns 64 bits that repeat the low per bits of ones.
(def- vp-comb ((ones i64) (per i64)) -> i64
  (let ((c i64 ones) (s i64 per))
    (while (< s 64)
      (set! c (bit-or c (shl c s)))
      (set! s (* s 2)))
    (return c)))

;; AVX-512 maximum for adv = 1 and the outputs i with bit (off + i mod per) of pat set.
(def- vp-max-some ((in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64) (pat i64)
                    (per i64) (off i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (adv i64 (mod 16 per)))
    (while (< i n)
      (let* ((sel i64 (shr pat off)) (m i64 (if (< (- n i) 16) (bit-and sel (- (shl 1 (- n i)) 1)) sel))
             (p i64 (+ base i)) (acc f32x16 (v512-maskz-loadu-f32 m in p)) (k i64 1))
        (while (< k taps)
          (set! p (+ p step))
          (let ((v f32x16 (v512-maskz-loadu-f32 m in p)))
            (set! acc (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 (v512-max-f32 acc v))
                                                         (v512-cast-f32->i512 (v512-max-f32 v acc))))))
          (set! k (+ k 1)))
        (v512-mask-storeu-f32! m out (+ oo i) acc))
      (set! off (+ off adv))
      (if (>= off per) (set! off (- off per)))
      (set! i (+ i 16)))
    (return 0)))

;; AVX-512 sum for adv = 1 and the outputs i with bit (off + i mod per) of pat set.
(def- vp-sum-some ((in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64) (pat i64)
                    (per i64) (off i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (adv i64 (mod 16 per)))
    (while (< i n)
      (let* ((sel i64 (shr pat off)) (m i64 (if (< (- n i) 16) (bit-and sel (- (shl 1 (- n i)) 1)) sel))
             (p i64 (+ base i)) (acc f32x16 (v512-maskz-loadu-f32 m in p)) (k i64 1))
        (while (< k taps)
          (set! p (+ p step))
          (set! acc (v512-add-f32 acc (v512-maskz-loadu-f32 m in p)))
          (set! k (+ k 1)))
        (v512-mask-storeu-f32! m out (+ oo i) acc))
      (set! off (+ off adv))
      (if (>= off per) (set! off (- off per)))
      (set! i (+ i 16)))
    (return 0)))

;; A window with an element above a limit is summed in f64 (see below). A marked sum replaces such an element by a quiet
;; NaN, which raises no flag and shows up in every output that uses the element. All other outputs get the operations of
;; a plain sum. The limit is the first argument, and it is compared with the magnitude bits of the elements.

;; Scalar marked sum for adv = 1.
(def- vp-reduce-marked ((limit i64) (in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64)
                        (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((p i64 (+ base i)) (acc f32 (load-f32 in p)) (k i64 0))
        (while (< k taps)
          (let ((v f32 (load-f32 in p)))
            (if (> (bit-and (f32->bits v) 0x7fffffff) limit) (set! v (bits->f32 0x7fc00000)))
            (set! acc (if (= k 0) v (f32+ acc v))))
          (set! p (+ p step))
          (set! k (+ k 1)))
        (put-f32! out (+ oo i) acc))
      (set! i (+ i 1)))
    (return 0)))

;; AVX-512 marked sum for adv = 1 and the outputs i with bit (off + i mod per) of pat set. There is no compare, so the
;; sign of magnitude - limit - 1 becomes the sign of 1.75. The maximum with 0 keeps 1.75 for a large element, and twice
;; its bits are those of a quiet NaN.
(def- vp-sum-marked ((limit i64) (in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64)
                      (pat i64) (per i64) (off i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (adv i64 (mod 16 per)) (mag i32x16 (v512-set1-i32 0x7fffffff)) (top i32x16 (v512-set1-i32 (+ limit 1)))
        (sign i32x16 (v512-set1-i32 0x80000000)) (big i32x16 (v512-set1-i32 0x3fe00000)) (zero f32x16 (v512-setzero-f32)))
    (while (< i n)
      (let* ((sel i64 (shr pat off)) (m i64 (if (< (- n i) 16) (bit-and sel (- (shl 1 (- n i)) 1)) sel))
             (p i64 (+ base i)) (acc f32x16 zero) (k i64 0))
        (while (< k taps)
          (let* ((v i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 m in p)))
                 (d i32x16 (v512-sub-i32 (v512-and-i512 v mag) top))
                 (h i32x16 (v512-cast-f32->i512
                             (v512-max-f32 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 d sign) big)) zero)))
                 (x f32x16 (v512-cast-i512->f32 (v512-or-i512 v (v512-add-i32 h h)))))
            (if (= k 0) (set! acc x) (set! acc (v512-add-f32 acc x))))
          (set! p (+ p step))
          (set! k (+ k 1)))
        (v512-mask-storeu-f32! m out (+ oo i) acc))
      (set! off (+ off adv))
      (if (>= off per) (set! off (- off per)))
      (set! i (+ i 16)))
    (return 0)))

;; Reduction for adv = 1 on the path that suits n: maximum if op is 0, sum if it is 1, and else a sum marked with the
;; limit op.
(def- vp-fold ((op i64) (in (ptr f32)) (base i64) (step i64) (taps i64) (out (ptr f32 mut)) (oo i64) (n i64)) -> i64
  (if (>= n 16)
    (if (cpu-has-avx512)
      (let ((i i64 0))
        (if (and (!= op 0) (!= op 1))
          (return (call-leaf vp-sum-marked op in base step taps out oo n -1 1 0)))
        (if (= op 0)
          (set! i (call-leaf vp-max-v512 in base step taps out oo n))
          (set! i (call-leaf vp-sum-v512 in base step taps out oo n)))
        (if (= i n) (return 0))
        (if (= op 0)
          (call-leaf vp-max-some in (+ base i) step taps out (+ oo i) (- n i) -1 1 0)
          (call-leaf vp-sum-some in (+ base i) step taps out (+ oo i) (- n i) -1 1 0))
        (return 0))))
  (if (and (!= op 0) (!= op 1)) (return (call-leaf vp-reduce-marked op in base step taps out oo n)))
  (return (call-leaf vp-reduce op in base 1 step taps out oo n)))

;; ---- Pooling: average ----

;; dst[o + i] = dst[o + i] / (cols[co + i] * rows) for n elements.
(def- vp-average ((dst (ptr f32 mut)) (o i64) (cols (ptr f32)) (co i64) (rows f32) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! dst (+ o i) (f32/ (load-f32 dst (+ o i)) (f32* (load-f32 cols (+ co i)) rows)))
      (set! i (+ i 1)))
    (return 0)))

;; AVX-512 form of vp-average.
(def- vp-average-v512 ((dst (ptr f32 mut)) (o i64) (cols (ptr f32)) (co i64) (rows f32) (n i64)) -> i64
  (attrs avx512)
  (let ((r f32x16 (v512-set1-f32 rows)) (i i64 0))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! dst (+ o i) (v512-div-f32 (v512-loadu-f32 dst (+ o i))
                                                  (v512-mul-f32 (v512-loadu-f32 cols (+ co i)) r)))
      (set! i (+ i 16)))
    ;; An unused lane divides 0 by 1, because 0 / 0 would raise the invalid flag.
    (if (< i n)
      (let* ((m i64 (- (shl 1 (- n i)) 1)) (ones f32x16 (v512-maskz-mov-f32 (bit-not m) (v512-set1-f32 1.0)))
             (d f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 m cols (+ co i)) r)))
        (v512-mask-storeu-f32! m dst (+ o i) (v512-div-f32 (v512-maskz-loadu-f32 m dst (+ o i))
                                                           (v512-add-f32 d ones)))))
    (return 0)))

;; An f32 sum of finite inputs can overflow although their mean cannot. So a window with a magnitude above a limit, under
;; which no window sum overflows, is summed in f64 on both paths. An infinity or NaN counts as such a magnitude. To find
;; these windows, every input row is scanned first. An output row that uses a row with a hit takes marked sums, and only
;; its outputs that become NaN are computed again. So an output depends on nothing outside its window, in any rounding
;; mode, and one large element costs only the windows that hold it.

;; Returns the f32 bits of 2^(123 - ceil(log2 kh) - ceil(log2 kw)). The factor 2^4 below 2^127 covers rounding. An f32
;; cannot hold every count above 2^24, so windows that large always use f64: the limit is -1, which 0 exceeds too.
(def- vp-limit ((kh i64) (kw i64)) -> i64
  (let ((e i64 250) (k i64 1))
    (if (> (* kh kw) 16777216) (return -1))
    (while (< k kh)
      (set! k (* k 2))
      (set! e (- e 1)))
    (set! k 1)
    (while (< k kw)
      (set! k (* k 2))
      (set! e (- e 1)))
    (return (shl e 23))))

;; Returns 1 if the magnitude bits of one of the n elements at in + base are above limit, else 0.
(def- vp-large ((in (ptr f32)) (base i64) (n i64) (limit i64)) -> i64
  (let ((i i64 0) (acc i64 0))
    (while (< i n)
      (set! acc (bit-or acc (- limit (bit-and (f32->bits (load-f32 in (+ base i))) 0x7fffffff))))
      (set! i (+ i 1)))
    (return (if (< acc 0) 1 0))))

;; AVX-512 form of vp-large. The sign bit of each lane of acc becomes 1.0 or -1.0, which add up to 16 if none is set.
(def- vp-large-v512 ((in (ptr f32)) (base i64) (n i64) (limit i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (acc i32x16 (v512-setzero-i512)) (top i32x16 (v512-set1-i32 limit))
        (mag i32x16 (v512-set1-i32 0x7fffffff)))
    (while (<= (+ i 64) n)
      (let* ((p i64 (+ base i))
             (a i32x16 (v512-or-i512 (v512-sub-i32 top (v512-and-i512 (v512-loadu-i512 in p) mag))
                                     (v512-sub-i32 top (v512-and-i512 (v512-loadu-i512 in (+ p 16)) mag))))
             (b i32x16 (v512-or-i512 (v512-sub-i32 top (v512-and-i512 (v512-loadu-i512 in (+ p 32)) mag))
                                     (v512-sub-i32 top (v512-and-i512 (v512-loadu-i512 in (+ p 48)) mag)))))
        (set! acc (v512-or-i512 acc (v512-or-i512 a b))))
      (set! i (+ i 64)))
    (while (<= (+ i 16) n)
      (set! acc (v512-or-i512 acc (v512-sub-i32 top (v512-and-i512 (v512-loadu-i512 in (+ base i)) mag))))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((v i32x16 (v512-cast-f32->i512 (v512-maskz-loadu-f32 (- (shl 1 (- n i)) 1) in (+ base i)))))
        (set! acc (v512-or-i512 acc (v512-sub-i32 top (v512-and-i512 v mag))))))
    (let ((one f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 acc (v512-set1-i32 0x80000000))
                                                         (v512-set1-i32 0x3f800000)))))
      (return (if (= (f32-eq (v512-reduce-add-f32 one) 16.0) 1) 0 1)))))

;; vp-average on the path that suits n.
(def- vp-average-row ((dst (ptr f32 mut)) (o i64) (cols (ptr f32)) (co i64) (rows f32) (n i64)) -> i64
  (if (>= n 16) (if (cpu-has-avx512) (return (call-leaf vp-average-v512 dst o cols co rows n))))
  (return (call-leaf vp-average dst o cols co rows n)))

;; vp-large on the path that suits n.
(def- vp-large-row ((in (ptr f32)) (base i64) (n i64) (limit i64)) -> i64
  (if (>= n 16) (if (cpu-has-avx512) (return (call-leaf vp-large-v512 in base n limit))))
  (return (call-leaf vp-large in base n limit)))

;; ---- Pooling: driver ----

;; With wp = w + 2 * pw, the workspace holds three rows of wp elements: the reduced input rows with their padding, the
;; reductions at stride 1, and the number of columns that each output averages.

;; Returns the f32 elements of workspace that the pooling kernels need for input width w and padding pw, or -1 if either
;; is outside [0, 2^30].
(def v512_pool2d_ws_len ((w i64) (pw i64)) -> i64
  (if (or (= (call-leaf vp-dim w 0) 0) (= (call-leaf vp-dim pw 0) 0)) (return -1))
  (return (* 3 (+ w (* 2 pw)))))

;; Pointer to element i of the workspace. A leaf cannot take one pointer both to read and to write, so the caller passes
;; this for the second of two separate rows.
(def- vp-row ((ws (ptr f32 mut)) (i i64)) -> (values (ptr f32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; vp-row for a row of f64.
(def- vp-row-f64 ((ws (ptr f32 mut)) (i i64)) -> (values (ptr f64 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; Reduces `rows` input rows at src + base into the padded row at ws + 0, for the input columns that a window covers.
;; Columns between windows (sw > kw) or after the last one stay out, because a NaN there would raise a flag. op is that
;; of vp-fold.
(def- vp-rows ((op i64) (src (ptr f32)) (base i64) (w i64) (rows i64) (kw i64) (sw i64) (pw i64) (ow i64)
               (ws (ptr f32 mut))) -> i64
  (let* ((last i64 (- (+ (* (- ow 1) sw) kw) pw)) (n i64 (if (< w last) w last)) (i i64 0))
    (if (<= sw kw) (return (call-leaf vp-fold op src base w rows ws pw n)))
    (if (and (<= sw 16) (>= n 16))
      (if (cpu-has-avx512)
        (let ((pat i64 (call-leaf vp-comb (- (shl 1 kw) 1) sw)))
          (cond
            ((= op 0) (call-leaf vp-max-some src base w rows ws pw n pat sw pw))
            ((= op 1) (call-leaf vp-sum-some src base w rows ws pw n pat sw pw))
            (t (call-leaf vp-sum-marked op src base w rows ws pw n pat sw pw)))
          (return 0))))
    (while (< i ow)
      (let* ((x i64 (- (* i sw) pw)) (lo i64 (if (< x 0) 0 x)) (hi i64 (if (< w (+ x kw)) w (+ x kw))))
        (call-leaf vp-fold op src (+ base lo) w rows ws (+ pw lo) (- hi lo)))
      (set! i (+ i 1)))
    (return 0)))

;; Reduces the padded row at ws + 0 across columns into ow outputs at dst + o. For a stride of 2 to 8 the AVX-512 path
;; gives each start column a lane, reduces the lanes of the windows, and gathers their results. Past that, a vector
;; holds too few windows to gain.
(def- vp-columns ((op i64) (ws (ptr f32 mut)) (wp i64) (kw i64) (sw i64) (dst (ptr f32 mut)) (o i64) (ow i64)) -> i64
  (if (= sw 1) (return (call-leaf vp-fold op ws 0 1 kw dst o ow)))
  (if (and (<= sw 8) (>= ow 16))
    (if (cpu-has-avx512)
      (let-mv ((all (ptr f32 mut)) (p i64)) (call-leaf vp-row ws wp)
        (let ((n i64 (+ (* (- ow 1) sw) 1)) (i i64 0) (pat i64 (call-leaf vp-comb 1 sw)))
          (if (= op 0)
            (call-leaf vp-max-some ws 0 1 kw all 0 n pat sw 0)
            (call-leaf vp-sum-some ws 0 1 kw all 0 n pat sw 0))
          (while (< i ow)
            (put-f32! dst (+ o i) (load-f32 all (* i sw)))
            (set! i (+ i 1)))
          (return 0)))))
  (return (call-leaf vp-reduce op ws 0 sw 1 kw dst o ow)))

;; Fills the padding of the workspace row at ws + 0: -inf for the maximum and 0 for the sum.
(def- vp-pads ((op i64) (w i64) (pw i64) (ws (ptr f32 mut))) -> i64
  (let ((fill f32 (if (= op 0) (bits->f32 0xff800000) 0.0)) (i i64 0))
    (while (< i pw)
      (put-f32! ws i fill)
      (put-f32! ws (+ (+ pw w) i) fill)
      (set! i (+ i 1)))
    (return 0)))

;; A sum of k equal f32 values is exact in f64 up to k = 2^29, so rounding cannot move the mean of so few elements past
;; the smallest or the largest of them. It can for more: rounding up, the mean of 2^29 + 33 times FLT_MAX would overflow
;; f32. The next three functions keep larger means in range, and so the mean of equal values is that value. They leave a
;; NaN alone, because the CPU raises invalid when it takes the minimum of a NaN.

;; Returns q moved into [lo, hi].
(def- vp-clamp ((q f64) (lo f64) (hi f64)) -> f64
  (if (= (f64-lt q lo) 1) (return lo))
  (if (= (f64-gt q hi) 1) (return hi))
  (return q))

;; Returns the mean of the `rows` > 2^29 elements in + p + y * w, whose f64 sum is sum.
(def- vp-tall-mean ((in (ptr f32)) (p i64) (w i64) (rows i64) (sum f64)) -> f64
  (if (= (f64-eq sum sum) 0) (return sum))
  (let* ((lo f64 (f32->f64 (load-f32 in p))) (hi f64 lo) (y i64 1))
    (while (< y rows)
      (let ((v f64 (f32->f64 (load-f32 in (+ p (* y w))))))
        (if (= (f64-lt v lo) 1) (set! lo v))
        (if (= (f64-gt v hi) 1) (set! hi v)))
      (set! y (+ y 1)))
    (return (call-leaf vp-clamp (f64/ sum (i64->f64 rows)) lo hi))))

;; Returns sum / area for a window of more than 2^29 elements, where sum adds the entries [c, e) of tot. An entry is the
;; sum of `rows` elements, or their mean if rows is above 2^29. The result lies between the smallest and the largest mean
;; of a column, and zeros count as well if area includes padding.
(def- vp-huge-mean ((tot (ptr f64)) (c i64) (e i64) (rows i64) (area i64) (sum f64)) -> f64
  (if (= (f64-eq sum sum) 0) (return sum))
  (let* ((lo f64 (load-f64 tot c)) (hi f64 lo) (k i64 (+ c 1)) (tall i64 (if (> rows 536870912) rows 1))
         (unit f64 (i64->f64 (/ rows tall))))
    (while (< k e)
      (let ((v f64 (load-f64 tot k)))
        (if (= (f64-lt v lo) 1) (set! lo v))
        (if (= (f64-gt v hi) 1) (set! hi v)))
      (set! k (+ k 1)))
    (set! lo (f64/ lo unit))
    (set! hi (f64/ hi unit))
    (if (> area (* rows (- e c)))
      (progn
        (if (= (f64-gt lo 0.0) 1) (set! lo 0.0))
        (if (= (f64-lt hi 0.0) 1) (set! hi 0.0))))
    (return (call-leaf vp-clamp (f64* (f64/ sum (i64->f64 area)) (i64->f64 tall)) lo hi))))

;; Returns the first i in [i, e) for which in[o + i] is NaN, or e if there is none.
(def- vp-next-nan ((in (ptr f32)) (o i64) (i i64) (e i64)) -> i64
  (while (< i e)
    (if (> (bit-and (f32->bits (load-f32 in (+ o i))) 0x7fffffff) 0x7f800000) (return i))
    (set! i (+ i 1)))
  (return e))

;; Replaces every NaN of the output row at dst + o by the mean in f64 of its window. area is the divisor, or 0 for the
;; number of input elements in the window. Windows share the f64 sums of their columns, which take the place of the first
;; two workspace rows, so the padding is filled again. Sums start with an element, because 0 would change the sign of -0.
(def- vp-average-f64 ((src (ptr f32)) (base i64) (w i64) (rows i64) (kw i64) (sw i64) (pw i64) (ow i64) (area i64)
                      (dst (ptr f32 mut)) (o i64) (ws (ptr f32 mut))) -> i64
  (let-mv ((tot (ptr f64 mut)) (z i64)) (call-leaf vp-row-f64 ws 0)
    ;; Columns before c have their sums, if a window needs them.
    (let ((c i64 0) (i i64 0))
      (while (< i ow)
        (let ((e i64 (if (< (+ i 64) ow) (+ i 64) ow)))
          (if (= (call-leaf vp-large-row dst (+ o i) (- e i) 0x7f800000) 0) (set! i e))
          (while (< i e)
            (set! i (call-leaf vp-next-nan dst o i e))
            (if (< i e)
              (let* ((x i64 (- (* i sw) pw)) (lo i64 (if (< x 0) 0 x)) (hi i64 (if (< w (+ x kw)) w (+ x kw))))
                (if (< c lo) (set! c lo))
                (while (< c hi)
                  (let ((sum f64 (f32->f64 (load-f32 src (+ base c)))) (y i64 1))
                    (while (< y rows)
                      (set! sum (f64+ sum (f32->f64 (load-f32 src (+ (+ base c) (* y w))))))
                      (set! y (+ y 1)))
                    (if (> rows 536870912) (set! sum (call-leaf vp-tall-mean src (+ base c) w rows sum)))
                    (put-f64! tot c sum))
                  (set! c (+ c 1)))
                (let* ((sum f64 (load-f64 tot lo)) (k i64 (+ lo 1)) (cnt i64 (* rows (- hi lo)))
                       (div i64 (if (= area 0) cnt area)))
                  (while (< k hi)
                    (set! sum (f64+ sum (load-f64 tot k)))
                    (set! k (+ k 1)))
                  (if (> cnt 536870912)
                    (set! sum (call-leaf vp-huge-mean tot lo hi rows div sum))
                    (set! sum (f64/ sum (i64->f64 div))))
                  (put-f32! dst (+ o i) (f64->f32 sum)))
                (set! i (+ i 1)))))))
      (return (call-leaf vp-pads 1 w pw ws)))))

;; Fills the parts of the workspace that do not depend on the row: the padding and the column counts.
(def- vp-prepare ((op i64) (w i64) (kw i64) (sw i64) (pw i64) (ow i64) (whole i64) (ws (ptr f32 mut))) -> i64
  (let ((wp i64 (+ w (* 2 pw))) (i i64 0))
    (call-leaf vp-pads op w pw ws)
    (while (< i ow)
      (let* ((x i64 (- (* i sw) pw)) (lo i64 (if (< x 0) 0 x)) (hi i64 (if (< w (+ x kw)) w (+ x kw))))
        (put-f32! ws (+ (* 2 wp) i) (i64->f32 (if (= whole 1) kw (- hi lo)))))
      (set! i (+ i 1)))
    (return 0)))

;; Pools every plane: maximum if op is 0, else average. whole is 1 if padding counts in the average.
(def- vp-pool ((op i64) (planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (whole i64)
               (src (ptr f32)) (dst (ptr f32 mut)) (ws (ptr f32 mut))) -> i64
  (let* ((wp i64 (+ w (* 2 pw))) (oh i64 (+ (/ (- (+ h (* 2 ph)) kh) sh) 1)) (ow i64 (+ (/ (- wp kw) sw) 1))
         (p i64 0) (o i64 0) (limit i64 (call-leaf vp-limit kh kw)))
    (call-leaf vp-prepare op w kw sw pw ow whole ws)
    (while (< p planes)
      ;; Input rows before `seen` were scanned for large elements, and `large` is the last one that has any.
      (let ((oy i64 0) (seen i64 0) (large i64 -1))
        (while (< oy oh)
          (let* ((y i64 (- (* oy sh) ph)) (lo i64 (if (< y 0) 0 y)) (hi i64 (if (< h (+ y kh)) h (+ y kh)))
                 (rows i64 (- hi lo)) (base i64 (* (+ (* p h) lo) w)))
            (if (!= op 0)
              (progn
                (if (< seen lo) (set! seen lo))
                (while (< seen hi)
                  (if (= (call-leaf vp-large-row src (* (+ (* p h) seen) w) w limit) 1) (set! large seen))
                  (set! seen (+ seen 1)))))
            (call-leaf vp-rows (if (>= large lo) limit op) src base w rows kw sw pw ow ws)
            (call-leaf vp-columns op ws wp kw sw dst o ow)
            (if (!= op 0)
              (call-leaf vp-average-row dst o ws (* 2 wp) (i64->f32 (if (= whole 1) kh rows)) ow))
            (if (>= large lo)
              (call-leaf vp-average-f64 src base w rows kw sw pw ow (* whole (* kh kw)) dst o ws)))
          (set! o (+ o ow))
          (set! oy (+ oy 1))))
      (set! p (+ p 1)))
    (return 0)))

;; Checks a pooling call. Returns -1 if it is invalid, 0 if there is no work and 1 otherwise. Padding must be smaller
;; than the kernel, so every window holds at least one input element.
(def- vp-pool-check ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64) (src i64)
                     (sn i64) (dst i64) (dn i64) (ws i64) (wn i64)) -> i64
  (if (or (= src 0) (= dst 0) (= ws 0) (< sn 0) (< dn 0) (= (call-leaf vp-dim planes 0) 0) (= (call-leaf vp-dim h 0) 0)
        (= (call-leaf vp-dim w 0) 0) (= (call-leaf vp-dim kh 1) 0) (= (call-leaf vp-dim kw 1) 0)
        (= (call-leaf vp-dim sh 1) 0) (= (call-leaf vp-dim sw 1) 0) (< ph 0) (< pw 0) (>= ph kh) (>= pw kw)
        (and (> h 0) (< (+ h (* 2 ph)) kh)) (and (> w 0) (< (+ w (* 2 pw)) kw))
        (< wn (call-leaf v512_pool2d_ws_len w pw)) (= (call-leaf vp-apart src sn dst dn) 0)
        (= (call-leaf vp-apart ws wn src sn) 0) (= (call-leaf vp-apart ws wn dst dn) 0))
    (return -1))
  (if (or (= h 0) (= w 0)) (return 0))
  (let ((in i64 (call-leaf vp-count planes h w))
        (out i64 (call-leaf vp-count planes (+ (/ (- (+ h (* 2 ph)) kh) sh) 1) (+ (/ (- (+ w (* 2 pw)) kw) sw) 1))))
    (if (or (< in 0) (< out 0) (< sn in) (< dn out)) (return -1))
    (return (if (= planes 0) 0 1))))

;; Maximum over kh x kw windows with strides sh, sw and implicit -inf padding ph, pw on both sides. The output is
;; planes x ((h + 2 * ph - kh) / sh + 1) x ((w + 2 * pw - kw) / sw + 1). A window that holds a NaN gives NaN.
;; ws needs v512_pool2d_ws_len elements.
(def v512_maxpool2d_f32 ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                         (src (ptr f32)) (sn i64) (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((r i64 (call-leaf vp-pool-check planes h w kh kw sh sw ph pw (ptr-addr src) sn (ptr-addr dst) dn (ptr-addr ws)
                          wn)))
    (if (< r 1) (return r))
    (return (call-leaf vp-pool 0 planes h w kh kw sh sw ph pw 0 src dst ws))))

;; Mean over the windows of v512_maxpool2d_f32, with zero padding. count_pad = 1 divides by kh * kw, and 0 divides by
;; the number of input elements in the window. ws needs v512_pool2d_ws_len elements.
(def v512_avgpool2d_f32 ((planes i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                         (count_pad i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut))
                         (wn i64)) -> i64
  (if (and (!= count_pad 0) (!= count_pad 1)) (return -1))
  (let ((r i64 (call-leaf vp-pool-check planes h w kh kw sh sw ph pw (ptr-addr src) sn (ptr-addr dst) dn (ptr-addr ws)
                          wn)))
    (if (< r 1) (return r))
    (return (call-leaf vp-pool 1 planes h w kh kw sh sw ph pw count_pad src dst ws))))

;; ---- Bilinear resize ----

;; An output is w0 * a + w1 * b with w0 + w1 = 1. Unlike a + t * (b - a), this keeps two equal infinities. If w1 is 0,
;; b is not used, so an infinity or NaN that has no weight cannot leak in as 0 * inf.
;;
;; Rows are resized across columns first and the last two are kept, so an enlarged image computes each input row once.
;; The workspace holds seven rows of ow elements: the index of a as a u32, w0, w1, the gathered a and b, and the two
;; resized rows. b is the element after a, and bit 31 of the index marks an unused b.

;; Returns the f32 elements of workspace that v512_resize_bilinear_f32 needs for output width ow, or -1 if ow is outside
;; [0, 2^30].
(def v512_resize_ws_len ((ow i64)) -> i64
  (if (= (call-leaf vp-dim ow 0) 0) (return -1))
  (return (* 7 ow)))

;; vp-row for a row of u32.
(def- vp-row-u32 ((ws (ptr f32 mut)) (i i64)) -> (values (ptr u32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; Source position of output i when n elements become m, clamped to [0, n - 1]. Corners map to corners if corners is 1;
;; otherwise pixel centers are half a unit from the edge.
(def- vp-coord ((i i64) (n i64) (m i64) (corners i64)) -> f64
  (let ((x f64 0.0) (top f64 (i64->f64 (- n 1))))
    (if (= corners 1)
      (if (> m 1) (set! x (f64/ (f64* (i64->f64 i) top) (i64->f64 (- m 1)))))
      (set! x (f64- (f64/ (f64* (f64+ (i64->f64 i) 0.5) (i64->f64 n)) (i64->f64 m)) 0.5)))
    (if (= (f64-lt x 0.0) 1) (return 0.0))
    (if (= (f64-gt x top) 1) (return top))
    (return x)))

;; Fills the column indices, where idx is row 0 of the workspace, and the weights.
(def- vp-columns-plan ((iw i64) (ow i64) (corners i64) (idx (ptr u32 mut)) (ws (ptr f32 mut))) -> i64
  (let ((i i64 0))
    (while (< i ow)
      (let* ((x f64 (call-leaf vp-coord i iw ow corners)) (x0 i64 (f64->i64 x)) (fr f64 (f64- x (i64->f64 x0)))
             (w1 f32 (f64->f32 fr)))
        (put-u32! idx i (if (= (f32-eq w1 0.0) 1) (+ x0 0x80000000) x0))
        (put-f32! ws (+ ow i) (f64->f32 (f64- 1.0 fr)))
        (put-f32! ws (+ (* 2 ow) i) w1))
      (set! i (+ i 1)))
    (return 0)))

;; out = w0 * a + w1 * b over the workspace rows, for n elements at ws + o.
(def- vp-blend-row ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! ws (+ o i) (f32+ (f32* (load-f32 ws (+ n i)) (load-f32 ws (+ (* 3 n) i)))
                                 (f32* (load-f32 ws (+ (* 2 n) i)) (load-f32 ws (+ (* 4 n) i)))))
      (set! i (+ i 1)))
    (return 0)))

;; AVX-512 form of vp-blend-row.
(def- vp-blend-row-v512 ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (< i n)
      (let ((m i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535)))
        (v512-mask-storeu-f32! m ws (+ o i)
          (v512-add-f32 (v512-mul-f32 (v512-maskz-loadu-f32 m ws (+ n i))
                                      (v512-maskz-loadu-f32 m ws (+ (* 3 n) i)))
                        (v512-mul-f32 (v512-maskz-loadu-f32 m ws (+ (* 2 n) i))
                                      (v512-maskz-loadu-f32 m ws (+ (* 4 n) i))))))
      (set! i (+ i 16)))
    (return 0)))

;; Gathers a and b for n outputs from the input row at src + r. An unused b reads as -0, which leaves a unchanged.
(def- vp-gather ((src (ptr f32)) (r i64) (idx (ptr u32)) (a (ptr f32 mut)) (b (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0) (none f32 (bits->f32 0x80000000)))
    (while (< i n)
      (let ((x i64 (load-u32 idx i)))
        (if (< x 0x80000000)
          (progn
            (put-f32! a i (load-f32 src (+ r x)))
            (put-f32! b i (load-f32 src (+ (+ r x) 1))))
          (progn
            (put-f32! a i (load-f32 src (+ r (- x 0x80000000))))
            (put-f32! b i none))))
      (set! i (+ i 1)))
    (return 0)))

;; Resizes the input row at src + r across columns into ws + o.
(def- vp-resize-row ((src (ptr f32)) (r i64) (ws (ptr f32 mut)) (ow i64) (o i64)) -> i64
  (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf vp-row-u32 ws 0)
    (let-mv ((a (ptr f32 mut)) (j i64)) (call-leaf vp-row ws (* 3 ow))
      (let-mv ((b (ptr f32 mut)) (k i64)) (call-leaf vp-row ws (* 4 ow))
        (call-leaf vp-gather src r idx a b ow))))
  (if (>= ow 16) (if (cpu-has-avx512) (return (call-leaf vp-blend-row-v512 ws ow o))))
  (return (call-leaf vp-blend-row ws ow o)))

;; dst[o + i] = w0 * in[a + i] + w1 * in[b + i] for n elements. w1 = 0 copies a and does not read b.
(def- vp-blend ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (if (= (f32-eq w1 0.0) 1)
      (while (< i n)
        (put-f32! dst (+ o i) (load-f32 in (+ a i)))
        (set! i (+ i 1)))
      (while (< i n)
        (put-f32! dst (+ o i) (f32+ (f32* w0 (load-f32 in (+ a i))) (f32* w1 (load-f32 in (+ b i)))))
        (set! i (+ i 1))))
    (return 0)))

;; AVX-512 form of vp-blend.
(def- vp-blend-v512 ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (m i64 (- (shl 1 (bit-and n 15)) 1)))
    (if (= (f32-eq w1 0.0) 1)
      (progn
        (while (<= (+ i 16) n)
          (v512-storeu-f32! dst (+ o i) (v512-loadu-f32 in (+ a i)))
          (set! i (+ i 16)))
        (if (< i n) (v512-mask-storeu-f32! m dst (+ o i) (v512-maskz-loadu-f32 m in (+ a i)))))
      (let ((v0 f32x16 (v512-set1-f32 w0)) (v1 f32x16 (v512-set1-f32 w1)))
        (while (<= (+ i 16) n)
          (v512-storeu-f32! dst (+ o i) (v512-add-f32 (v512-mul-f32 v0 (v512-loadu-f32 in (+ a i)))
                                                      (v512-mul-f32 v1 (v512-loadu-f32 in (+ b i)))))
          (set! i (+ i 16)))
        (if (< i n)
          (v512-mask-storeu-f32! m dst (+ o i)
            (v512-add-f32 (v512-mul-f32 v0 (v512-maskz-loadu-f32 m in (+ a i)))
                          (v512-mul-f32 v1 (v512-maskz-loadu-f32 m in (+ b i))))))))
    (return 0)))

;; vp-blend on the path that suits n.
(def- vp-blend-any ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (if (>= n 16) (if (cpu-has-avx512) (return (call-leaf vp-blend-v512 in a b w0 w1 dst o n))))
  (return (call-leaf vp-blend in a b w0 w1 dst o n)))

;; Resizes one plane at src + s to dst + d. If the width does not change, columns map to themselves and rows blend
;; straight from src.
(def- vp-resize-plane ((ih i64) (iw i64) (oh i64) (ow i64) (corners i64) (src (ptr f32)) (s i64) (dst (ptr f32 mut))
                       (d i64) (ws (ptr f32 mut))) -> i64
  (let ((ra i64 (* 5 ow)) (rb i64 (* 6 ow)) (ya i64 -1) (yb i64 -1) (oy i64 0))
    (while (< oy oh)
      (let* ((y f64 (call-leaf vp-coord oy ih oh corners)) (y0 i64 (f64->i64 y)) (fr f64 (f64- y (i64->f64 y0)))
             (w1 f32 (f64->f32 fr)) (w0 f32 (f64->f32 (f64- 1.0 fr))) (o i64 (+ d (* oy ow))) (r i64 (+ s (* y0 iw))))
        (if (= iw ow)
          (call-leaf vp-blend-any src r (+ r iw) w0 w1 dst o ow)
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
            (if (and (= (f32-eq w1 0.0) 0) (!= yb (+ y0 1)))
              (progn
                (call-leaf vp-resize-row src (+ r iw) ws ow rb)
                (set! yb (+ y0 1))))
            (call-leaf vp-blend-any ws ra rb w0 w1 dst o ow))))
      (set! oy (+ oy 1)))
    (return 0)))

;; Resizes planes of ih x iw to oh x ow. corners = 1 maps corner pixels to corner pixels, and 0 aligns pixel areas. An
;; empty input is an error unless the output is empty too. ws needs v512_resize_ws_len elements.
(def v512_resize_bilinear_f32 ((planes i64) (ih i64) (iw i64) (oh i64) (ow i64) (corners i64) (src (ptr f32)) (sn i64)
                               (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (wa i64 (ptr-addr ws))
        (in i64 (call-leaf vp-count planes ih iw)) (out i64 (call-leaf vp-count planes oh ow))
        (tmp i64 (call-leaf v512_resize_ws_len ow)))
    (if (or (= sa 0) (= da 0) (= wa 0) (< sn 0) (< dn 0) (= (call-leaf vp-dim planes 0) 0) (= (call-leaf vp-dim ih 0) 0)
          (= (call-leaf vp-dim iw 0) 0) (= (call-leaf vp-dim oh 0) 0) (< tmp 0) (and (!= corners 0) (!= corners 1))
          (and (or (= ih 0) (= iw 0)) (> oh 0) (> ow 0))
          (< in 0) (< out 0) (< sn in) (< dn out) (< wn tmp) (= (call-leaf vp-apart sa sn da dn) 0)
          (= (call-leaf vp-apart wa wn sa sn) 0) (= (call-leaf vp-apart wa wn da dn) 0))
      (return -1))
    (if (= out 0) (return 0))
    (let ((p i64 0))
      (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf vp-row-u32 ws 0)
        (call-leaf vp-columns-plan iw ow corners idx ws))
      (while (< p planes)
        (call-leaf vp-resize-plane ih iw oh ow corners src (* p (* ih iw)) dst (* p (* oh ow)) ws)
        (set! p (+ p 1)))
      (return 0))))

;; ---- Image normalize ----

;; dst[o + i] = (src[o + i] - mean) * scale for n elements.
(def- vp-normalize ((src (ptr f32)) (dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (let ((i i64 o) (e i64 (+ o n)))
    (while (< i e)
      (put-f32! dst i (f32* (f32- (load-f32 src i) mean) scale))
      (set! i (+ i 1)))
    (return 0)))

;; AVX-512 form of vp-normalize.
(def- vp-normalize-v512 ((src (ptr f32)) (dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (attrs avx512)
  (let ((m f32x16 (v512-set1-f32 mean)) (s f32x16 (v512-set1-f32 scale)) (i i64 o) (e i64 (+ o n)))
    (while (<= (+ i 64) e)
      (v512-storeu-f32! dst i (v512-mul-f32 (v512-sub-f32 (v512-loadu-f32 src i) m) s))
      (v512-storeu-f32! dst (+ i 16) (v512-mul-f32 (v512-sub-f32 (v512-loadu-f32 src (+ i 16)) m) s))
      (v512-storeu-f32! dst (+ i 32) (v512-mul-f32 (v512-sub-f32 (v512-loadu-f32 src (+ i 32)) m) s))
      (v512-storeu-f32! dst (+ i 48) (v512-mul-f32 (v512-sub-f32 (v512-loadu-f32 src (+ i 48)) m) s))
      (set! i (+ i 64)))
    (while (<= (+ i 16) e)
      (v512-storeu-f32! dst i (v512-mul-f32 (v512-sub-f32 (v512-loadu-f32 src i) m) s))
      (set! i (+ i 16)))
    ;; An unused lane multiplies 0 by 0, because -mean * scale can overflow and 0 * inf is invalid.
    (if (< i e)
      (let* ((k i64 (- (shl 1 (- e i)) 1)) (d f32x16 (v512-sub-f32 (v512-maskz-loadu-f32 k src i) m)))
        (v512-mask-storeu-f32! k dst i (v512-mul-f32 (v512-maskz-mov-f32 k d) (v512-maskz-mov-f32 k s)))))
    (return 0)))

;; vp-normalize on the path that suits n. Short planes do not repay the setup of the vectors.
(def- vp-normalize-plane ((src (ptr f32)) (dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (if (>= n 32) (if (cpu-has-avx512) (return (call-leaf vp-normalize-v512 src dst o n mean scale))))
  (return (call-leaf vp-normalize src dst o n mean scale)))

;; dst = (src - mean[c]) * inv_std[c] over n images of c channels with hw pixels each. dst may equal src, but must not
;; partly overlap it or touch mean or inv_std.
(def v512_img_normalize_chw_f32 ((n i64) (c i64) (hw i64) (src (ptr f32)) (sn i64) (mean (ptr f32)) (mn i64)
                                 (inv_std (ptr f32)) (vn i64) (dst (ptr f32 mut)) (dn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (ma i64 (ptr-addr mean)) (va i64 (ptr-addr inv_std))
        (all i64 (call-leaf vp-count n c hw)))
    ;; In place, src is compared with an empty range, which still checks its own bounds.
    (if (or (= sa 0) (= da 0) (= ma 0) (= va 0) (< sn 0) (< dn 0) (= (call-leaf vp-dim n 0) 0)
          (= (call-leaf vp-dim c 0) 0) (= (call-leaf vp-dim hw 0) 0) (< mn c) (< vn c) (< all 0) (< sn all) (< dn all)
          (= (call-leaf vp-apart sa sn da (if (= sa da) 0 dn)) 0) (= (call-leaf vp-apart da dn ma mn) 0)
          (= (call-leaf vp-apart da dn va vn) 0))
      (return -1))
    (if (= all 0) (return 0))
    (let ((p i64 0) (k i64 0))
      (while (< p (* n c))
        (call-leaf vp-normalize-plane src dst (* p hw) hw (load-f32 mean k) (load-f32 inv_std k))
        (set! k (if (= (+ k 1) c) 0 (+ k 1)))
        (set! p (+ p 1)))
      (return 0))))
