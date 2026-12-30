;;; Allocation-free split-complex radix-2 FFT and linear algebra leaves for x86-64 ELF.
;;; Compile with --allow-fp-simd and --verify-ir. The transform is in-place and batched:
;;; real and imaginary rows are separate, so this file has no interleaved, real-only or
;;; short-time transform with its own aliasing rules. AXPY, DOT, GER and a Cholesky solve
;;; share the file because they use the same vector loops.
;;;
;;; The Linux probe honors ALIEN_NO_AVX512 exactly when its value is "1"; unset, empty and
;;; every other value leave CPUID in charge, and x86-64-none reads no environment. Small
;;; work stays scalar even on AVX-512 hardware where measurements showed the vector entry
;;; cost losing: an FFT below 16 total cells, a GER row below 8 cells, a Cholesky backward
;;; update below 16 cells and a DOT row below 64 cells.
;;;
;;; Every dimension is in [0, 2^30], the FFT length is also a nonzero power of two, and
;;; every pointer must be non-null even when the work is empty. Callers own live, possibly
;;; unaligned buffers for the full declared spans; Cholesky, for example, declares all of
;;; its n*n factor even though it never reads the upper triangle. A span may end exactly
;;; at 2^64, but one that wraps past it, an out-of-range dimension or a disallowed overlap
;;; returns -1 before any write, and success returns 0. Read-only operands may alias each
;;; other, while AXPY alone permits a writable operand to alias its input exactly.
;;;
;;; The floating-point contract assumes the default IEEE-754 environment, with
;;; round-to-nearest-even and FTZ/DAZ off, and exception flags are not part of the
;;; contract. That wording is narrower than it may look: masked lanes in AXPY and FFT
;;; butterflies have both operands zeroed (FFT scaling masks data against a finite
;;; reciprocal) and cannot create an exception, but an active signaling NaN, an invalid
;;; operation or a finite result that overflows or underflows can still trap when the
;;; caller unmasks it. Other rounding or flush modes can change the last bits, signed
;;; zeros and subnormals, so the tests only promise results in the default environment.
;;; The FFT, AXPY, GER and Cholesky use the same f32 operation order on both paths. The
;;; inverse FFT scales last, which means either direction can overflow finite extremes
;;; into infinities or NaN bins before a final 1/n would have helped.
;;;
;;; DOT is the one kernel whose summation depends on the path. Its scalar form widens each
;;; operand before multiplying and adds products in order in f64. The wide form screens
;;; exponent bits first, sends non-finite, overflow-risk and uniformly tiny rows to that
;;; f64 loop, and otherwise flushes four 16-lane f32 FMA chains into f64 every 2^24 terms
;;; without any f32 fold or horizontal reduction. Wide lanes can still round a long chain
;;; differently from sequential f64. A row counts as uniformly tiny when the stored exponents
;;; of its largest |x| and its largest |y| add up to less than 128, which puts every product
;;; below 2^-125, unless one prefix is exactly zero. Products can still round or underflow in
;;; their lanes when a row passes this screen: when large values of one input meet only tiny
;;; values of the other, or when the largest value of one input is subnormal (stored exponent
;;; 0) and the other reaches 2.

;; A nonempty span's last byte must still lie in the unsigned address space.
(def- v512_span_wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Tests half-open unsigned byte ranges: -1 for wrap, 1 for overlap, 0 for disjoint or empty.
;; This query is pure address arithmetic, so address zero is an ordinary range here; the
;; kernels themselves reject null pointers, empty work included, before they ask.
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
;; gives the right operands at the same lanes. Masking also covers a short last tile, and the
;; twiddles get the same mask as the data: an inactive zero times an infinite twiddle
;; would otherwise raise a spurious invalid that the scalar path never sees.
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
                   (ck f32x16 (v512-maskz-mov-f32 k cv)) (sk f32x16 (v512-maskz-mov-f32 k sv))
                   (tr f32x16 (v512-sub-f32 (v512-mul-f32 br ck) (v512-mul-f32 bi sk)))
                   (ti f32x16 (v512-add-f32 (v512-mul-f32 bi ck) (v512-mul-f32 br sk)))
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
    (if (and (cpu-has-avx512) (>= total 16))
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

;; Vector AXPY inner span. The final loads, coefficient and store share one mask, so only
;; live elements change and an inactive zero cannot meet an infinite alpha.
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
          (v512-add-f32 (v512-mul-f32 (v512-maskz-mov-f32 k a) (v512-maskz-loadu-f32 k x (+ xo i)))
                        (v512-maskz-loadu-f32 k y at)))))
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

;; Widen four 16-lane chains from a stack buffer and add them in f64, in the order of the f32
;; reduction that this replaced: the four chains of each lane, then lanes 8, 4, 2 and 1 apart.
;; Chain c of lane k lies at byte 64*c + 4*k; fixed offsets let the verifier prove each load.
(def- v512_f64_lanes ((p (slice u8 mut))) -> f64
  (let (
        (s0 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 0)) (f32->f64 (load-f32 p 64)))
                           (f64+ (f32->f64 (load-f32 p 128)) (f32->f64 (load-f32 p 192))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 32)) (f32->f64 (load-f32 p 96)))
                           (f64+ (f32->f64 (load-f32 p 160)) (f32->f64 (load-f32 p 224))))))
        (s1 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 4)) (f32->f64 (load-f32 p 68)))
                           (f64+ (f32->f64 (load-f32 p 132)) (f32->f64 (load-f32 p 196))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 36)) (f32->f64 (load-f32 p 100)))
                           (f64+ (f32->f64 (load-f32 p 164)) (f32->f64 (load-f32 p 228))))))
        (s2 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 8)) (f32->f64 (load-f32 p 72)))
                           (f64+ (f32->f64 (load-f32 p 136)) (f32->f64 (load-f32 p 200))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 40)) (f32->f64 (load-f32 p 104)))
                           (f64+ (f32->f64 (load-f32 p 168)) (f32->f64 (load-f32 p 232))))))
        (s3 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 12)) (f32->f64 (load-f32 p 76)))
                           (f64+ (f32->f64 (load-f32 p 140)) (f32->f64 (load-f32 p 204))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 44)) (f32->f64 (load-f32 p 108)))
                           (f64+ (f32->f64 (load-f32 p 172)) (f32->f64 (load-f32 p 236))))))
        (s4 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 16)) (f32->f64 (load-f32 p 80)))
                           (f64+ (f32->f64 (load-f32 p 144)) (f32->f64 (load-f32 p 208))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 48)) (f32->f64 (load-f32 p 112)))
                           (f64+ (f32->f64 (load-f32 p 176)) (f32->f64 (load-f32 p 240))))))
        (s5 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 20)) (f32->f64 (load-f32 p 84)))
                           (f64+ (f32->f64 (load-f32 p 148)) (f32->f64 (load-f32 p 212))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 52)) (f32->f64 (load-f32 p 116)))
                           (f64+ (f32->f64 (load-f32 p 180)) (f32->f64 (load-f32 p 244))))))
        (s6 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 24)) (f32->f64 (load-f32 p 88)))
                           (f64+ (f32->f64 (load-f32 p 152)) (f32->f64 (load-f32 p 216))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 56)) (f32->f64 (load-f32 p 120)))
                           (f64+ (f32->f64 (load-f32 p 184)) (f32->f64 (load-f32 p 248))))))
        (s7 f64 (f64+ (f64+ (f64+ (f32->f64 (load-f32 p 28)) (f32->f64 (load-f32 p 92)))
                           (f64+ (f32->f64 (load-f32 p 156)) (f32->f64 (load-f32 p 220))))
                     (f64+ (f64+ (f32->f64 (load-f32 p 60)) (f32->f64 (load-f32 p 124)))
                           (f64+ (f32->f64 (load-f32 p 188)) (f32->f64 (load-f32 p 252)))))))
    (return (f64+ (f64+ (f64+ s0 s4) (f64+ s2 s6)) (f64+ (f64+ s1 s5) (f64+ s3 s7))))))

;; True when all 16 magnitude words in a stack buffer are zero. Fixed offsets, as above.
(def- v512_lanes_zero ((p (slice u8 mut))) -> i64
  (let (
        (s0 u64 (bit-or (f32->bits (load-f32 p 0)) (f32->bits (load-f32 p 4))))
        (s1 u64 (bit-or (f32->bits (load-f32 p 8)) (f32->bits (load-f32 p 12))))
        (s2 u64 (bit-or (f32->bits (load-f32 p 16)) (f32->bits (load-f32 p 20))))
        (s3 u64 (bit-or (f32->bits (load-f32 p 24)) (f32->bits (load-f32 p 28))))
        (s4 u64 (bit-or (f32->bits (load-f32 p 32)) (f32->bits (load-f32 p 36))))
        (s5 u64 (bit-or (f32->bits (load-f32 p 40)) (f32->bits (load-f32 p 44))))
        (s6 u64 (bit-or (f32->bits (load-f32 p 48)) (f32->bits (load-f32 p 52))))
        (s7 u64 (bit-or (f32->bits (load-f32 p 56)) (f32->bits (load-f32 p 60)))))
    (return (if (= (bit-or (bit-or (bit-or s0 s1) (bit-or s2 s3)) (bit-or (bit-or s4 s5) (bit-or s6 s7))) 0) 1 0))))

;; True when one DOT prefix is exactly zero, signed zeros included. Integer ORs over the
;; magnitude bits keep signaling NaNs quiet, although the caller only asks after its screen
;; has already ruled non-finite rows out.
(def- v512_dot_prefix_zero ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> i64
  (attrs avx512)
  (local-buf pad 64)
  (local-buf pad2 64)
  (let ((j i64 row) (end i64 (+ row n)) (absm v512 (v512-set1-i32 0x7fffffff))
        (ox v512 (v512-setzero-i512)) (oy v512 (v512-setzero-i512)))
    (while (< j end)
      (set! ox (v512-or-i512 ox (v512-and-i512 absm (v512-cast-f32->i512 (v512-loadu-f32 x j)))))
      (set! oy (v512-or-i512 oy (v512-and-i512 absm (v512-cast-f32->i512 (v512-loadu-f32 y j)))))
      (set! j (+ j 16)))
    (v512-storeu-f32! pad 0 (v512-cast-i512->f32 ox))
    (v512-storeu-f32! pad2 0 (v512-cast-i512->f32 oy))
    (return (if (or (= (call-leaf v512_lanes_zero pad) 1) (= (call-leaf v512_lanes_zero pad2) 1)) 1 0))))

;; Check only exponent bits, so even signaling NaNs become infinity without FP arithmetic.
;; The stored exponents of the largest elements sum to at most 348 on the wide path, which
;; bounds every product below 2^96. A lane sees at most 2^18 products between f64 flushes,
;; so its f32 chain stays far below overflow. When the two stored exponents sum to less than
;; 128, every product is below 2^-125 and could round or vanish in f32, so the row goes to f64
;; unless one prefix is exactly zero. The largest |x| and |y| can sit at different indices, so
;; a row that passes can still hold only tiny products. The zero check is a second integer
;; scan, so a long row of zeros does not pay for a scalar f64 loop it does not need.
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
      (if (or (u>= a 0x7f800000) (u>= b 0x7f800000) (u> (+ a b) (shl (+ 94 254) 23))) (return 0))
      (if (>= (+ (shr a 23) (shr b 23)) 128) (return 1))
      (return (call-leaf v512_dot_prefix_zero x y row n)))))

;; Strip-mine 64 terms into four independent 16-lane f32 FMA chains. Every 2^24 terms, the
;; lanes move to f64 through a stack buffer and join one f64 total. No f32 fold is left to
;; round a small lane away next to a large one, and a long chain cannot stagnate for a whole
;; row. Fewer than 16 trailing terms are accumulated separately in f64.
(def- v512_dot_vec ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> f64
  (attrs avx512)
  (local-buf acc 256)
  (let ((full i64 (bit-and n -16)))
    (if (= (call-leaf v512_dot_in_range x y row full) 0)
      (return (call-leaf v512_dot_scalar x row y row n)))
    (let ((pos i64 row) (end i64 (+ row full)) (flush i64 16777216)
          (sum f64 0.0))
      (while (< pos end)
        (let ((bend i64 (if (< (+ pos flush) end) (+ pos flush) end))
              (a f32x16 (v512-setzero-f32)) (b f32x16 (v512-setzero-f32))
              (c f32x16 (v512-setzero-f32)) (d f32x16 (v512-setzero-f32)))
          (while (<= (+ pos 64) bend)
            (set! a (v512-fmadd-f32 (v512-loadu-f32 x pos) (v512-loadu-f32 y pos) a))
            (set! b (v512-fmadd-f32 (v512-loadu-f32 x (+ pos 16)) (v512-loadu-f32 y (+ pos 16)) b))
            (set! c (v512-fmadd-f32 (v512-loadu-f32 x (+ pos 32)) (v512-loadu-f32 y (+ pos 32)) c))
            (set! d (v512-fmadd-f32 (v512-loadu-f32 x (+ pos 48)) (v512-loadu-f32 y (+ pos 48)) d))
            (set! pos (+ pos 64)))
          (if (< pos bend)
            (progn
              (set! a (v512-fmadd-f32 (v512-loadu-f32 x pos) (v512-loadu-f32 y pos) a))
              (set! pos (+ pos 16))))
          (if (< pos bend)
            (progn
              (set! b (v512-fmadd-f32 (v512-loadu-f32 x pos) (v512-loadu-f32 y pos) b))
              (set! pos (+ pos 16))))
          (if (< pos bend)
            (progn
              (set! c (v512-fmadd-f32 (v512-loadu-f32 x pos) (v512-loadu-f32 y pos) c))
              (set! pos (+ pos 16))))
          (v512-storeu-f32! acc 0 a)
          (v512-storeu-f32! acc 64 b)
          (v512-storeu-f32! acc 128 c)
          (v512-storeu-f32! acc 192 d)
          (set! sum (f64+ sum (call-leaf v512_f64_lanes acc)))))
      (if (= full n) (return sum))
      (return (f64+ sum (call-leaf v512_dot_scalar x end y end (- n full)))))))

;; DOT for tightly packed rows. Writes one f64 per row, or zero per row when n is zero.
;; out must not overlap either input. Read-only inputs may overlap each other.
;; For n >= 64, AVX-512 can use four 16-lane f32 FMA chains, flush them into f64 every
;; 2^24 terms and add the f64 tail. Inside one such block, the f64 adds keep the order of the
;; f32 reduction that they replaced: 1e20, 1 and -1e20 at indices 0, 1 and 8, dotted with ones,
;; give 1. Another order of the terms can lose the 1, and so can large terms that cancel only
;; across two blocks. Sequential f64 gives 0 here. A lane can also round differently from
;; sequential f64 between flushes. Short rows, no AVX-512, or a vector prefix that is
;; non-finite, overflow-risk or uniformly tiny use sequential f64 for the entire row.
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
    (if (and (cpu-has-avx512) (>= n 8))
      (while (< i m)
        (call-leaf v512_axpy_vec y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1)))
      (while (< i m)
        (call-leaf v512_axpy_scalar y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1))))
    (return 0)))

;; Solve L*x=b, then L^T*x=b in place for the symmetric positive definite system L*L^T.
;; L is the lower triangle of a row-major n*n buffer; the upper triangle is never read,
;; although the whole buffer is still the declared span for overlap purposes. Every
;; diagonal must be positive and finite, judged from its raw bits so a signaling NaN
;; cannot trap the check, and all of them are judged before b is touched. Forward dots
;; stay scalar f64; backward updates vectorize once a row reaches 16 cells.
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
        (if (and (cpu-has-avx512) (>= i 16))
          (call-leaf v512_axpy_vec l row b 0 i (f32-neg x))
          (call-leaf v512_axpy_scalar l row b 0 i (f32-neg x)))))
    (return 0)))
