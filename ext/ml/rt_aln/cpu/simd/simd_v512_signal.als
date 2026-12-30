;;; Allocation-free f32 DSP for x86-64 ELF: valid FIR, valid correlation, a time-major
;;; biquad bank, and pre-emphasis. Build with --allow-fp-simd --verify-ir. The module uses
;;; no local buffers and no heap.
;;;
;;; Scope: every numerical promise below assumes the default IEEE-754 floating-point
;;; environment (round to nearest, ties to even, gradual underflow, and FTZ and DAZ off).
;;; The set of floating-point exception flags is not part of the contract. Outside this
;;; scope only argument validation and memory safety are promised.
;;;
;;; Within that scope the AVX-512 and scalar paths return the same f32 bits in outputs and
;;; biquad state, except that quiet arithmetic NaNs may differ in sign and payload. Each dot tap, each biquad output step,
;;; and each pre-emphasis sample takes one single-rounding multiply-add in tap, frame, or
;;; sample order; biquad state then rounds each operation to f32 in the same order on both
;;; paths. Coefficients, alpha, and prev accept every IEEE f32 value, including signaling
;;; NaNs, infinities, subnormals, and signed zeros, and no scalar float parameter is ever
;;; compared before the arithmetic that uses it.
;;;
;;; All spans are implicit in the dimensions, and callers must provide live, possibly
;;; unaligned memory. A kernel checks nulls, dimensions in [0, 2^30], wrapped declared
;;; spans (the five biquad coefficients and the channel state count even when the work is
;;; empty), and overlap involving a writable span before it touches memory or floating
;;; point. It returns -1 without writes for an invalid call and 0 otherwise. Read-only spans
;;; may alias, adjacent spans are fine, and valid empty work writes nothing. Masked lanes
;;; load nothing and run no arithmetic on inactive operands.
;;;
;;; The CPU and OS must meet the Typed Alien-S AVX-512 contract. Linux reads ALIEN_NO_AVX512
;;; on the first probe, and only the exact value 1 selects scalar; the bare-metal probe has
;;; no environment. Biquads below three channels stay scalar because the masked block
;;; measured slower there. The other kernels take the wide path at every nonempty width,
;;; which also measured faster than their scalar paths.

;; Tests the inclusive last byte, without requiring a representable one-past-end address.
(def- signal-wraps ((base u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u> (- bytes 1) (bit-not base))) 1 0)))

;; Returns 1 for intersecting byte ranges or a wrapped nonempty range, 0 otherwise.
(def v512_signal_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf signal-wraps a an) 1) (= (call-leaf signal-wraps b bn) 1)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Scalar single-rounding f32 multiply-add, factor * value + addend, for every f32 input. The
;; product of two f32s is exact in f64. At an f32 midpoint, FastTwoSum finds the lost
;; addend bits under nearest-even; one f64 ULP toward the exact sum breaks a false tie.
(def- signal-fma ((factor f64) (value f32) (addend f32)) -> f32
  (let* ((a f64 (f64* factor (f32->f64 value))) (b f64 (f32->f64 addend)) (sum f64 (f64+ a b))
         (bits i64 (f64->bits sum)) (exp i64 (- (bit-and (shr bits 52) 2047) 1023)))
    ;; The half-ULP is fraction bit 28 (52 - 24) for normals, or 2^-150 for subnormals.
    (if (and (= (bit-and bits 0x0fffffff) 0) (>= exp -150) (<= exp 127))
      (let ((half i64 (shl 1 (if (< exp -126) (+ 52 (- -150 exp)) 28))))
        (if (= (bit-and bits (- (* 2 half) 1)) half)
          (let* ((a-first i64 (f64-ge (f64-abs a) (f64-abs b)))
                 (large f64 (if (= a-first 1) a b)) (small f64 (if (= a-first 1) b a))
                 (err f64 (f64- small (f64- sum large))))
            (if (= (f64-ne err 0.0) 1)
              (let* ((sum-neg i64 (shr bits 63)) (err-neg i64 (f64-lt err 0.0))
                     (step i64 (if (= sum-neg err-neg) 1 -1)))
                (return (f64->f32 (bits->f64 (+ bits step))))))))))
    (return (f64->f32 sum))))

;; Computes a valid sliding dot product, starting at tap offset first and stepping by step.
;; Each tap takes the same single rounding as the wide FMA, so the arms cannot split on
;; overflow cancellation, subnormal products, or the sign of a zero sum.
(def- signal-dot-scalar ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64) (first i64) (step i64)) -> i64
  (let ((t0 i64 0))
    (while (< t0 m)
      (let ((sum f32 0.0) (j i64 0) (pos i64 (+ t0 first)))
        (while (< j k)
          (set! sum (call-leaf signal-fma (f32->f64 (bits->f32 (load-u32 h j))) (load-f32 x pos) sum))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (put-f32! out t0 sum))
      (set! t0 (+ t0 1))))
  (return 0))

;; Computes 16 adjacent outputs per tap broadcast. The last block zeros both inactive operands.
(def- signal-dot-wide ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (m i64) (k i64) (first i64) (step i64)) -> i64
  (attrs avx512)
  (let ((t0 i64 0))
    (while (<= t0 (- m 16))
      (let ((sum f32x16 (v512-setzero-f32)) (j i64 0) (pos i64 (+ t0 first)))
        (while (< j k)
          (let ((w f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h j)))))
            (set! sum (v512-fmadd-f32 w (v512-loadu-f32 x pos) sum)))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (v512-storeu-f32! out t0 sum))
      (set! t0 (+ t0 16)))
    (if (< t0 m)
      (let ((mask i64 (- (shl 1 (- m t0)) 1))
            (sum f32x16 (v512-setzero-f32)) (j i64 0) (pos i64 (+ t0 first)))
        (while (< j k)
          (let ((w f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h j)))))
            (set! sum (v512-fmadd-f32 (v512-maskz-mov-f32 mask w) (v512-maskz-loadu-f32 mask x pos) sum)))
          (set! j (+ j 1))
          (set! pos (+ pos step)))
        (v512-mask-storeu-f32! mask out t0 sum))))
  (return 0))

;; Checks spans before choosing a backend. There are n - k + 1 outputs for k > 0, none for k = 0.
(def- signal-dot ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64) (step i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? h) (u> n 1073741824) (u> k n)) (return -1))
  (let ((m i64 (if (= k 0) 0 (+ (- n k) 1))))
    (if (or (= (call-leaf v512_signal_check_overlap (ptr-addr out) (* 4 m) (ptr-addr x) (* 4 n)) 1)
            (= (call-leaf v512_signal_check_overlap (ptr-addr out) (* 4 m) (ptr-addr h) (* 4 k)) 1))
      (return -1))
    (if (= k 0) (return 0))
    (let ((first i64 (if (< step 0) (- k 1) 0)))
      (if (cpu-has-avx512) (return (call-leaf signal-dot-wide out x h m k first step)))
      (return (call-leaf signal-dot-scalar out x h m k first step)))))

;; out[t] = sum h[j] * x[t + k - 1 - j] over k taps. h holds k raw f32 words.
(def v512_fir_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64)) -> i64
  (return (call-leaf signal-dot out x h n k -1)))

;; out[t] = sum h[j] * x[t + j] over k taps. h holds k raw f32 words.
(def v512_xcorr_valid_f32 ((out (ptr f32 mut)) (x (ptr f32)) (h (ptr u32)) (n i64) (k i64)) -> i64
  (return (call-leaf signal-dot out x h n k 1)))

;; Advances each independent filter in frame order, rounding state to f32 after each frame.
;; The output step is the same single-rounding FMA as the wide path; state then rounds each
;; multiply, subtract, and add to f32 in the same order on both paths.
(def- signal-biquad-scalar ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                           (frames i64) (channels i64)) -> i64
  (let ((b0 f64 (f32->f64 (bits->f32 (load-u32 h 0)))) (b1 f32 (bits->f32 (load-u32 h 1))) (b2 f32 (bits->f32 (load-u32 h 2)))
        (a1 f32 (bits->f32 (load-u32 h 3))) (a2 f32 (bits->f32 (load-u32 h 4))) (base i64 0) (end i64 (* frames channels)))
    (while (< base end)
      (let ((c i64 0))
        (while (< c channels)
          (let* ((i i64 (+ base c)) (v f32 (load-f32 x i)) (y f32 (call-leaf signal-fma b0 v (load-f32 z1 c))))
            (put-f32! out i y)
            (put-f32! z1 c (f32+ (f32- (f32* b1 v) (f32* a1 y)) (load-f32 z2 c)))
            (put-f32! z2 c (f32- (f32* b2 v) (f32* a2 y))))
          (set! c (+ c 1))))
      (set! base (+ base channels))))
  (return 0))

;; Advances packed channel blocks in frame order, with a separate masked last block.
(def- signal-biquad-wide ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                         (frames i64) (channels i64)) -> i64
  (attrs avx512)
  (let* ((b0 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h 0))))
         (b1 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h 1))))
         (b2 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h 2))))
         (a1 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h 3))))
         (a2 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 h 4))))
         (full i64 (bit-and channels -16)) (mask i64 (- (shl 1 (- channels full)) 1))
         (base i64 0) (end i64 (* frames channels)))
    (while (< base end)
      (let ((c i64 0))
        (while (< c full)
          (let* ((i i64 (+ base c)) (v f32x16 (v512-loadu-f32 x i))
                 (y f32x16 (v512-fmadd-f32 b0 v (v512-loadu-f32 z1 c))))
            (v512-storeu-f32! out i y)
            (v512-storeu-f32! z1 c (v512-add-f32 (v512-sub-f32 (v512-mul-f32 b1 v) (v512-mul-f32 a1 y)) (v512-loadu-f32 z2 c)))
            (v512-storeu-f32! z2 c (v512-sub-f32 (v512-mul-f32 b2 v) (v512-mul-f32 a2 y))))
          (set! c (+ c 16))))
      (if (!= mask 0)
        (let* ((i i64 (+ base full)) (v f32x16 (v512-maskz-loadu-f32 mask x i))
               (y f32x16 (v512-fmadd-f32 (v512-maskz-mov-f32 mask b0) v (v512-maskz-loadu-f32 mask z1 full)))
               (s1 f32x16 (v512-sub-f32 (v512-mul-f32 (v512-maskz-mov-f32 mask b1) v)
                                       (v512-mul-f32 (v512-maskz-mov-f32 mask a1) y)))
               (s2 f32x16 (v512-sub-f32 (v512-mul-f32 (v512-maskz-mov-f32 mask b2) v)
                                       (v512-mul-f32 (v512-maskz-mov-f32 mask a2) y))))
          (v512-mask-storeu-f32! mask out i y)
          (v512-mask-storeu-f32! mask z1 full (v512-add-f32 s1 (v512-maskz-loadu-f32 mask z2 full)))
          (v512-mask-storeu-f32! mask z2 full s2)))
      (set! base (+ base channels))))
  (return 0))

;; Direct-form II transposed biquad for contiguous frames x[frames][channels]. h holds the five
;; shared, a0-normalized f32 words b0,b1,b2,a1,a2. z1 and z2 are persistent channel arrays.
(def v512_biquad_bank_f32 ((out (ptr f32 mut)) (x (ptr f32)) (z1 (ptr f32 mut)) (z2 (ptr f32 mut)) (h (ptr u32))
                          (frames i64) (channels i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (ptr-null? z1) (ptr-null? z2) (ptr-null? h)
          (u> frames 1073741824) (u> channels 1073741824))
    (return -1))
  (let ((bytes i64 (* 4 (* frames channels))) (state i64 (* 4 channels))
        (o i64 (ptr-addr out)) (in i64 (ptr-addr x)) (s1 i64 (ptr-addr z1)) (s2 i64 (ptr-addr z2)) (coeff i64 (ptr-addr h)))
    (if (or (= (call-leaf v512_signal_check_overlap o bytes in bytes) 1)
            (= (call-leaf v512_signal_check_overlap o bytes coeff 20) 1)
            (= (call-leaf v512_signal_check_overlap s1 state s2 state) 1)
            (= (call-leaf v512_signal_check_overlap s1 state o bytes) 1)
            (= (call-leaf v512_signal_check_overlap s2 state o bytes) 1)
            (= (call-leaf v512_signal_check_overlap s1 state in bytes) 1)
            (= (call-leaf v512_signal_check_overlap s2 state in bytes) 1)
            (= (call-leaf v512_signal_check_overlap s1 state coeff 20) 1)
            (= (call-leaf v512_signal_check_overlap s2 state coeff 20) 1))
      (return -1)))
  (if (or (= frames 0) (= channels 0)) (return 0))
  ;; The masked SIMD block costs more than scalar below three channels.
  (if (< channels 3) (return (call-leaf signal-biquad-scalar out x z1 z2 h frames channels)))
  (if (cpu-has-avx512) (return (call-leaf signal-biquad-wide out x z1 z2 h frames channels)))
  (return (call-leaf signal-biquad-scalar out x z1 z2 h frames channels)))

;; Takes the previous sample from a scalar carry for the initial sample and from x thereafter.
(def- signal-pre-scalar ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (let ((i i64 0) (last f32 prev) (neg f64 (f32->f64 (bits->f32 (bit-xor (f32->bits alpha) 0x80000000)))))
    (while (< i n)
      (let ((v f32 (load-f32 x i)))
        (put-f32! out i (call-leaf signal-fma neg last v))
        (set! last v))
      (set! i (+ i 1))))
  (return 0))

;; Runs the initial FMA in one active lane, taking history from prev without reading before x.
(def- signal-pre-wide ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (attrs avx512)
  (let ((neg f32x16 (v512-cast-i512->f32 (v512-set1-i32 (bit-xor (f32->bits alpha) 0x80000000)))) (i i64 1))
    (v512-mask-storeu-f32! 1 out 0
      (v512-fmadd-f32 (v512-maskz-mov-f32 1 neg)
                      (v512-maskz-mov-f32 1 (v512-cast-i512->f32 (v512-set1-i32 (f32->bits prev))))
                      (v512-maskz-loadu-f32 1 x 0)))
    (while (<= i (- n 16))
      (v512-storeu-f32! out i (v512-fmadd-f32 neg (v512-loadu-f32 x (- i 1)) (v512-loadu-f32 x i)))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((mask i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! mask out i
          (v512-fmadd-f32 (v512-maskz-mov-f32 mask neg) (v512-maskz-loadu-f32 mask x (- i 1))
                          (v512-maskz-loadu-f32 mask x i))))))
  (return 0))

;; out[t] = x[t] - alpha * last, where last is prev at t=0 and x[t-1] otherwise.
(def v512_preemphasis_f32 ((out (ptr f32 mut)) (x (ptr f32)) (n i64) (alpha f32) (prev f32)) -> i64
  (if (or (ptr-null? out) (ptr-null? x) (u> n 1073741824)) (return -1))
  (let ((bytes i64 (* 4 n)))
    (if (= (call-leaf v512_signal_check_overlap (ptr-addr out) bytes (ptr-addr x) bytes) 1) (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf signal-pre-wide out x n alpha prev)))
  (return (call-leaf signal-pre-scalar out x n alpha prev)))

;; Reports the cached CPU and OS feature decision used by all dispatchers.
(def v512_signal_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))
