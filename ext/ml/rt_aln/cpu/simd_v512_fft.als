;;; Allocation-free x86-64 ELF leaves. Compile with --allow-fp-simd and --verify-ir.
;;; Dispatch uses the Alien-S AVX-512 guard (ALIEN_NO_AVX512=1 on Linux).
;;; All dimensions must be in [0, 2^30]. Every pointer must be non-null even for empty work.
;;; Callers own live, possibly unaligned buffers of the documented sizes. Address wrap and
;;; disallowed overlap return -1 before any write. Otherwise the leaves return 0.
;;; Floating point inputs other than the Cholesky diagonal follow IEEE arithmetic.

;; A nonempty span's last byte must still lie in the unsigned address space.
(def- v512_span_wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Tests half-open unsigned byte ranges: -1 for wrap, 1 for overlap, 0 for disjoint or empty.
(def v512_fft_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf v512_span_wraps a an) 0) (!= (call-leaf v512_span_wraps b bn) 0))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Bit-reverse each batch in-place. Increment the reversed index with a carry from the high bit.
(def- v512_fft_bit_reverse ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (total i64)) -> i64
  (let ((base i64 0))
    (while (< base total)
      (let ((i i64 1) (j i64 0))
        (while (< i n)
          (let ((bit i64 (shr n 1)))
            (while (!= (bit-and j bit) 0)
              (set! j (bit-xor j bit))
              (set! bit (shr bit 1)))
            (set! j (bit-xor j bit)))
          (if (< i j)
            (let* ((a i64 (+ base i)) (b i64 (+ base j))
                   (r f32 (load-f32 re a)) (s f32 (load-f32 im a)))
              (put-f32! re a (load-f32 re b))
              (put-f32! im a (load-f32 im b))
              (put-f32! re b r)
              (put-f32! im b s)))
          (set! i (+ i 1))))
      (set! base (+ base n)))
    (return 0)))

;; Scalar radixes share the tables with the SIMD path: W[k] = cos[k] + sign * i * sin[k].
(def- v512_fft_scalar ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                      (n i64) (total i64) (inverse i64)) -> i64
  (let ((half i64 1) (step i64 (shr n 1)) (sign f32 (if (= inverse 1) 1.0 -1.0)))
    (while (< half n)
      (let ((base i64 0))
        (while (< base total)
          (let ((j i64 0))
            (while (< j half)
              (let* ((a i64 (+ base j)) (b i64 (+ a half)) (k i64 (* j step))
                     (c f32 (load-f32 cos k)) (s f32 (f32* sign (load-f32 sin k)))
                     (br f32 (load-f32 re b)) (bi f32 (load-f32 im b))
                     (tr f32 (f32- (f32* br c) (f32* bi s)))
                     (ti f32 (f32+ (f32* bi c) (f32* br s)))
                     (ar f32 (load-f32 re a)) (ai f32 (load-f32 im a)))
                (put-f32! re a (f32+ ar tr))
                (put-f32! im a (f32+ ai ti))
                (put-f32! re b (f32- ar tr))
                (put-f32! im b (f32- ai ti)))
              (set! j (+ j 1))))
          (set! base (+ base (* 2 half)))))
      (set! half (* half 2))
      (set! step (shr step 1)))
    (if (= inverse 1)
      (let ((scale f32 (f32/ 1.0 (i64->f32 n))) (i i64 0))
        (while (< i total)
          (put-f32! re i (f32* scale (load-f32 re i)))
          (put-f32! im i (f32* scale (load-f32 im i)))
          (set! i (+ i 1)))))
    (return 0)))

;; Pack 16 strided twiddles. Fixed stack offsets let the verifier prove every scratch write.
;; mask repeats the pattern for small radixes and is 15 for a full-width tile.
(def- v512_twiddle_tile ((dst (slice u8 mut)) (src (ptr f32)) (base i64) (step i64) (mask i64)) -> i64
  (put-f32! dst 0 (load-f32 src base))
  (put-f32! dst 4 (load-f32 src (+ base (* (bit-and 1 mask) step))))
  (put-f32! dst 8 (load-f32 src (+ base (* (bit-and 2 mask) step))))
  (put-f32! dst 12 (load-f32 src (+ base (* (bit-and 3 mask) step))))
  (put-f32! dst 16 (load-f32 src (+ base (* (bit-and 4 mask) step))))
  (put-f32! dst 20 (load-f32 src (+ base (* (bit-and 5 mask) step))))
  (put-f32! dst 24 (load-f32 src (+ base (* (bit-and 6 mask) step))))
  (put-f32! dst 28 (load-f32 src (+ base (* (bit-and 7 mask) step))))
  (put-f32! dst 32 (load-f32 src (+ base (* (bit-and 8 mask) step))))
  (put-f32! dst 36 (load-f32 src (+ base (* (bit-and 9 mask) step))))
  (put-f32! dst 40 (load-f32 src (+ base (* (bit-and 10 mask) step))))
  (put-f32! dst 44 (load-f32 src (+ base (* (bit-and 11 mask) step))))
  (put-f32! dst 48 (load-f32 src (+ base (* (bit-and 12 mask) step))))
  (put-f32! dst 52 (load-f32 src (+ base (* (bit-and 13 mask) step))))
  (put-f32! dst 56 (load-f32 src (+ base (* (bit-and 14 mask) step))))
  (put-f32! dst 60 (load-f32 src (+ base (* (bit-and 15 mask) step))))
  (return 0))

;; At small stages each 16-cell tile holds several butterfly groups, possibly in different
;; batches. Lanes with bit `half` clear address the left operands; shifting the base by `half`
;; gives the right operands at the same lanes. Masking also covers a short last tile.
(def- v512_fft_small ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                     (n i64) (total i64) (sign f32)) -> i64
  (attrs avx512)
  (local-buf cw 64)
  (local-buf sw 64)
  (let ((half i64 1) (step i64 (shr n 1)))
    (while (and (< half n) (< half 16))
      (let ((pattern i64 (cond ((= half 1) 0x5555) ((= half 2) 0x3333) ((= half 4) 0x0f0f) (else 0x00ff))))
        (call-leaf v512_twiddle_tile cw cos 0 step (- half 1))
        (call-leaf v512_twiddle_tile sw sin 0 step (- half 1))
        (let ((cv f32x16 (v512-loadu-f32 cw 0))
              (sv f32x16 (v512-mul-f32 (v512-set1-f32 sign) (v512-loadu-f32 sw 0))) (i i64 0))
          (while (< i total)
            (let* ((k i64 (if (>= (- total i) 16) pattern (bit-and pattern (- (shl 1 (- total i)) 1))))
                   (b i64 (+ i half))
                   (br f32x16 (v512-maskz-loadu-f32 k re b)) (bi f32x16 (v512-maskz-loadu-f32 k im b))
                   (tr f32x16 (v512-sub-f32 (v512-mul-f32 br cv) (v512-mul-f32 bi sv)))
                   (ti f32x16 (v512-add-f32 (v512-mul-f32 bi cv) (v512-mul-f32 br sv)))
                   (ar f32x16 (v512-maskz-loadu-f32 k re i)) (ai f32x16 (v512-maskz-loadu-f32 k im i)))
              (v512-mask-storeu-f32! k re i (v512-add-f32 ar tr))
              (v512-mask-storeu-f32! k im i (v512-add-f32 ai ti))
              (v512-mask-storeu-f32! k re b (v512-sub-f32 ar tr))
              (v512-mask-storeu-f32! k im b (v512-sub-f32 ai ti)))
            (set! i (+ i 16)))))
      (set! half (* half 2))
      (set! step (shr step 1)))
    (return 0)))

;; Reuse each contiguous vector of twiddles across every group in a stage. Pack strided table
;; entries once per vector, not once per group. The final stage reads the caller's table directly.
(def- v512_fft_large ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                     (n i64) (total i64) (sign f32)) -> i64
  (attrs avx512)
  (local-buf cw 64)
  (local-buf sw 64)
  (let ((half i64 16) (step i64 (shr n 5)))
    (while (< half n)
      (let ((j i64 0))
        (while (< j half)
          (if (!= step 1)
            (progn
              (call-leaf v512_twiddle_tile cw cos (* j step) step 15)
              (call-leaf v512_twiddle_tile sw sin (* j step) step 15)))
          (let ((cv f32x16 (if (= step 1) (v512-loadu-f32 cos j) (v512-loadu-f32 cw 0)))
                (sv f32x16 (v512-mul-f32 (v512-set1-f32 sign)
                                          (if (= step 1) (v512-loadu-f32 sin j) (v512-loadu-f32 sw 0)))))
            (let ((a i64 j))
              (while (< a total)
                (let* ((b i64 (+ a half))
                       (br f32x16 (v512-loadu-f32 re b)) (bi f32x16 (v512-loadu-f32 im b))
                       (tr f32x16 (v512-sub-f32 (v512-mul-f32 br cv) (v512-mul-f32 bi sv)))
                       (ti f32x16 (v512-add-f32 (v512-mul-f32 bi cv) (v512-mul-f32 br sv)))
                       (ar f32x16 (v512-loadu-f32 re a)) (ai f32x16 (v512-loadu-f32 im a)))
                  (v512-storeu-f32! re a (v512-add-f32 ar tr))
                  (v512-storeu-f32! im a (v512-add-f32 ai ti))
                  (v512-storeu-f32! re b (v512-sub-f32 ar tr))
                  (v512-storeu-f32! im b (v512-sub-f32 ai ti)))
                (set! a (+ a (* 2 half))))))
          (set! j (+ j 16))))
      (set! half (* half 2))
      (set! step (shr step 1)))
    (return 0)))

;; The reciprocal of a power of two in range is exact in f32. Handle incomplete SIMD tiles
;; for batches of small transforms without touching memory beyond their end.
(def- v512_fft_scale ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (total i64)) -> i64
  (attrs avx512)
  (let ((scale f32x16 (v512-set1-f32 (f32/ 1.0 (i64->f32 n)))) (i i64 0))
    (while (<= (+ i 16) total)
      (v512-storeu-f32! re i (v512-mul-f32 scale (v512-loadu-f32 re i)))
      (v512-storeu-f32! im i (v512-mul-f32 scale (v512-loadu-f32 im i)))
      (set! i (+ i 16)))
    (if (< i total)
      (let ((k i64 (- (shl 1 (- total i)) 1)))
        (v512-mask-storeu-f32! k re i (v512-mul-f32 scale (v512-maskz-loadu-f32 k re i)))
        (v512-mask-storeu-f32! k im i (v512-mul-f32 scale (v512-maskz-loadu-f32 k im i)))))
    (return 0)))

;; Reports which dispatch path this module will use, including the Linux environment override.
(def v512_fft_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; In-place split-complex FFT: re and im each hold `batches` consecutive rows of `n` f32s.
;; The two read-only tables hold n/2 entries at angles 2*pi*k/n. inverse is 0 (FFT) or 1 (IFFT).
(def v512_fft_radix2_batched_f32 ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                                (n i64) (batches i64) (inverse i64)) -> i64
  (if (or (ptr-null? re) (ptr-null? im) (ptr-null? cos) (ptr-null? sin)
          (= n 0) (u> n 1073741824) (u> batches 1073741824) (u> inverse 1)
          (!= (bit-and n (- n 1)) 0))
    (return -1))
  (let* ((total i64 (* n batches)) (bytes u64 (* 4 total)) (table u64 (* 2 n))
         (r u64 (ptr-addr re)) (i u64 (ptr-addr im)) (c u64 (ptr-addr cos)) (s u64 (ptr-addr sin)))
    (if (= n 1) (set! table 0))
    (if (or (!= (call-leaf v512_fft_check_overlap r bytes i bytes) 0)
            (!= (call-leaf v512_fft_check_overlap r bytes c table) 0)
            (!= (call-leaf v512_fft_check_overlap r bytes s table) 0)
            (!= (call-leaf v512_fft_check_overlap i bytes c table) 0)
            (!= (call-leaf v512_fft_check_overlap i bytes s table) 0))
      (return -1))
    (if (or (= batches 0) (= n 1)) (return 0))
    (call-leaf v512_fft_bit_reverse re im n total)
    (if (cpu-has-avx512)
      (let ((sign f32 (if (= inverse 1) 1.0 -1.0)))
        (call-leaf v512_fft_small re im cos sin n total sign)
        (if (> n 16) (call-leaf v512_fft_large re im cos sin n total sign))
        (if (= inverse 1) (call-leaf v512_fft_scale re im n total))
        (return 0)))
    (return (call-leaf v512_fft_scalar re im cos sin n total inverse))))

;; Scalar AXPY inner span, with offsets for matrix rows. Separate mul/add matches SIMD rounding.
(def- v512_axpy_scalar ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((at i64 (+ yo i)))
        (put-f32! y at (f32+ (f32* alpha (load-f32 x (+ xo i))) (load-f32 y at))))
      (set! i (+ i 1)))
    (return 0)))

;; Vector AXPY inner span. The final load and store share one mask, so only live elements change.
(def- v512_axpy_vec ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (attrs avx512)
  (let ((a f32x16 (v512-set1-f32 alpha)) (i i64 0))
    (while (<= (+ i 16) n)
      (let ((at i64 (+ yo i)))
        (v512-storeu-f32! y at (v512-add-f32 (v512-mul-f32 a (v512-loadu-f32 x (+ xo i))) (v512-loadu-f32 y at))))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((k i64 (- (shl 1 (- n i)) 1)) (at i64 (+ yo i)))
        (v512-mask-storeu-f32! k y at
          (v512-add-f32 (v512-mul-f32 a (v512-maskz-loadu-f32 k x (+ xo i))) (v512-maskz-loadu-f32 k y at)))))
    (return 0)))

;; Shared validated dispatch over a flattened AXPY span, possibly spanning several rows.
(def- v512_axpy_span ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (alpha f32)) -> i64
  (if (or (ptr-null? x) (ptr-null? y)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr y)) (bytes u64 (* 4 n)))
    (if (or (!= (call-leaf v512_span_wraps a bytes) 0) (!= (call-leaf v512_span_wraps b bytes) 0)
            (and (!= a b) (!= (call-leaf v512_fft_check_overlap a bytes b bytes) 0)))
      (return -1)))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf v512_axpy_vec x 0 y 0 n alpha)))
  (return (call-leaf v512_axpy_scalar x 0 y 0 n alpha)))

;; y[0:n] += alpha*x[0:n]. Exact in-place aliasing is allowed, partial overlap is not.
(def v512_axpy_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (alpha f32)) -> i64
  (if (u> n 1073741824) (return -1))
  (return (call-leaf v512_axpy_span x y n alpha)))

;; Shared-alpha AXPY for tightly packed rows. Vector lanes may cross row boundaries.
(def v512_axpy_batched_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (batches i64) (alpha f32)) -> i64
  (if (or (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (return (call-leaf v512_axpy_span x y (* n batches) alpha)))

;; Scalar accumulation widens before multiplying, so every finite f32 product is exact in f64.
(def- v512_dot_scalar ((x (ptr f32)) (xo i64) (y (ptr f32)) (yo i64) (n i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 x (+ xo i))) (f32->f64 (load-f32 y (+ yo i))))))
      (set! i (+ i 1)))
    (return sum)))

;; Check only exponent bits, so even signaling NaNs become infinity without FP arithmetic.
;; eX+eY <= 94 bounds every product by 2^96. At most 2^24 products enter each
;; accumulator lane, so k*2^96 is an exact f32 upper bound after k FMAs in any rounding mode.
;; The fold and horizontal sum have exact power-of-two bounds up to 2^126 (n <= 2^30).
(def- v512_dot_in_range ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 row) (end i64 (+ row n))
        (ex v512 (v512-set1-i32 0x7f800000))
        (mx f32x16 (v512-setzero-f32)) (my f32x16 (v512-setzero-f32)))
    (while (< i end)
      (set! mx (v512-max-f32 mx (v512-cast-i512->f32 (v512-and-i512 ex (v512-cast-f32->i512 (v512-loadu-f32 x i))))))
      (set! my (v512-max-f32 my (v512-cast-i512->f32 (v512-and-i512 ex (v512-cast-f32->i512 (v512-loadu-f32 y i))))))
      (set! i (+ i 16)))
    (let ((a u64 (f32->bits (v512-reduce-max-f32 mx))) (b u64 (f32->bits (v512-reduce-max-f32 my))))
      (return (if (and (u< a 0x7f800000) (u< b 0x7f800000) (u<= (+ a b) (shl (+ 94 254) 23))) 1 0)))))

;; Strip-mine 64 terms into four independent 16-lane f32 FMA chains, then fold once.
;; Fewer than 16 trailing terms are accumulated separately in f64.
(def- v512_dot_vec ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> f64
  (attrs avx512)
  (let ((full i64 (bit-and n -16)))
    (if (= (call-leaf v512_dot_in_range x y row full) 0)
      (return (call-leaf v512_dot_scalar x row y row n)))
    (let ((i i64 row) (end i64 (+ row full))
          (a f32x16 (v512-setzero-f32)) (b f32x16 (v512-setzero-f32))
          (c f32x16 (v512-setzero-f32)) (d f32x16 (v512-setzero-f32)))
      (while (<= (+ i 64) end)
        (set! a (v512-fmadd-f32 (v512-loadu-f32 x i) (v512-loadu-f32 y i) a))
        (set! b (v512-fmadd-f32 (v512-loadu-f32 x (+ i 16)) (v512-loadu-f32 y (+ i 16)) b))
        (set! c (v512-fmadd-f32 (v512-loadu-f32 x (+ i 32)) (v512-loadu-f32 y (+ i 32)) c))
        (set! d (v512-fmadd-f32 (v512-loadu-f32 x (+ i 48)) (v512-loadu-f32 y (+ i 48)) d))
        (set! i (+ i 64)))
      (if (< i end)
        (progn
          (set! a (v512-fmadd-f32 (v512-loadu-f32 x i) (v512-loadu-f32 y i) a))
          (set! i (+ i 16))))
      (if (< i end)
        (progn
          (set! b (v512-fmadd-f32 (v512-loadu-f32 x i) (v512-loadu-f32 y i) b))
          (set! i (+ i 16))))
      (if (< i end)
        (set! c (v512-fmadd-f32 (v512-loadu-f32 x i) (v512-loadu-f32 y i) c)))
      (let ((sum f64 (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 a b) (v512-add-f32 c d))))))
        (if (= full n) (return sum))
        (return (f64+ sum (call-leaf v512_dot_scalar x end y end (- n full))))))))

;; DOT for tightly packed rows. Writes one f64 per row, or zero per row when n is zero.
;; out must not overlap either input. Read-only inputs may overlap each other.
;; For n >= 64, AVX-512 can use four 16-lane f32 FMA accumulators: fold them
;; as (a+b)+(c+d), reduce in f32 (opposite halves first), then widen and add the f64 tail.
;; This can round or underflow differently from sequential f64 (e.g. 1e20, 1, then -1e20
;; at indices 0, 1 and 8, dotted with ones, gives 1 instead of 0). Short rows, no AVX-512,
;; or a vector prefix outside the safe exponent bound use sequential f64 for the entire row.
(def v512_dot_batched_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (batches i64) (out (ptr f64 mut))) -> i64
  (if (or (ptr-null? x) (ptr-null? y) (ptr-null? out) (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (let ((p u64 (ptr-addr out)) (bytes u64 (* 4 (* n batches))) (results u64 (* 8 batches)))
    (if (or (!= (call-leaf v512_fft_check_overlap p results (ptr-addr x) bytes) 0)
            (!= (call-leaf v512_fft_check_overlap p results (ptr-addr y) bytes) 0))
      (return -1)))
  (let ((i i64 0) (row i64 0))
    (if (and (>= n 64) (cpu-has-avx512))
      (while (< i batches)
        (put-f64! out i (call-leaf v512_dot_vec x y row n))
        (set! row (+ row n))
        (set! i (+ i 1)))
      (while (< i batches)
        (put-f64! out i (call-leaf v512_dot_scalar x row y row n))
        (set! row (+ row n))
        (set! i (+ i 1))))
    (return 0)))

;; Single-row DOT uses the same summation as batched DOT; a sum of -1 is not an error.
(def v512_dot_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (out (ptr f64 mut))) -> i64
  (return (call-leaf v512_dot_batched_f32 x y n 1 out)))

;; Row-major rank-1 update. No overlap with A; x and y may alias each other.
(def v512_ger_f32 ((a (ptr f32 mut)) (x (ptr f32)) (y (ptr f32)) (m i64) (n i64) (alpha f32)) -> i64
  (if (or (ptr-null? a) (ptr-null? x) (ptr-null? y) (u> m 1073741824) (u> n 1073741824)) (return -1))
  (let ((p u64 (ptr-addr a)) (bytes u64 (* 4 (* m n))))
    (if (or (!= (call-leaf v512_fft_check_overlap p bytes (ptr-addr x) (* 4 m)) 0)
            (!= (call-leaf v512_fft_check_overlap p bytes (ptr-addr y) (* 4 n)) 0))
      (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (let ((i i64 0))
    (if (cpu-has-avx512)
      (while (< i m)
        (call-leaf v512_axpy_vec y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1)))
      (while (< i m)
        (call-leaf v512_axpy_scalar y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1))))
    (return 0)))

;; Solve L*x=b, then L^T*x=b in place for the symmetric positive definite system L*L^T.
;; L is the lower triangle of a row-major n*n buffer; the upper triangle is never read.
;; Use scalar f64 forward dots to avoid staging costs; vectorize the backward row updates.
(def v512_cholesky_solve_f32 ((l (ptr f32)) (b (ptr f32 mut)) (n i64)) -> i64
  (if (or (ptr-null? l) (ptr-null? b) (u> n 1073741824)) (return -1))
  (if (!= (call-leaf v512_fft_check_overlap (ptr-addr l) (* 4 (* n n)) (ptr-addr b) (* 4 n)) 0)
    (return -1))
  (if (= n 0) (return 0))
  (let ((i i64 0))
    (while (< i n)
      (let ((diag u64 (f32->bits (load-f32 l (+ (* i n) i)))))
        (if (or (= diag 0) (u>= diag 0x7f800000)) (return -1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i n)
      (let* ((row i64 (* i n))
             (sum f64 (call-leaf v512_dot_scalar l row b 0 i))
             (diag f64 (f32->f64 (load-f32 l (+ row i)))))
        (put-f32! b i (f64->f32 (f64/ (f64- (f32->f64 (load-f32 b i)) sum) diag))))
      (set! i (+ i 1)))
    (while (> i 0)
      (set! i (- i 1))
      (let* ((row i64 (* i n)) (x f32 (f32/ (load-f32 b i) (load-f32 l (+ row i)))))
        (put-f32! b i x)
        (if (cpu-has-avx512)
          (call-leaf v512_axpy_vec l row b 0 i (f32-neg x))
          (call-leaf v512_axpy_scalar l row b 0 i (f32-neg x)))))
    (return 0)))
