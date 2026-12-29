;;; Allocation-free x86-64 ELF leaves. Compile with --allow-fp-simd and --verify-ir.
;;; Dispatch uses the Alien-S AVX2 guard (any non-empty ALIEN_NO_AVX2 disables AVX2 on Linux for the caller switch; empty or unset leaves AVX2 on).
;;; All dimensions must be in [0, 2^30]. Every pointer must be non-null even for empty work.
;;; Callers own live, possibly unaligned buffers of the documented sizes. Address wrap and
;;; disallowed overlap return -1 before any write. Otherwise the leaves return 0.
;;; Floating point inputs other than the Cholesky diagonal follow IEEE arithmetic.
;;;
;;; Dispatch protocol: the host calls v256_fft_init once with off as (ALIEN_NO_AVX2 is set to a non-empty value) before any kernel: any nonzero off forces the scalar fallback even on AVX2 hardware,
;;; off == 0 (including bare metal, empty string, or unset) allows CPUID detection. Kernels then select their 8-lane
;;; AVX2+FMA3 path when (cpu-has-avx2-fma) holds and 0 otherwise. The CPU feature word is a
;;; compiler-owned 8-byte data word set once by (cpu-features-init! off) from CPUID/XGETBV; this
;;; module declares no static or mutable state of its own. There are no atomics.
;;;
;;; AVX2 has no masked loads or stores, so FFT stages with a half-width below one vector
;;; (1, 2, 4) run the documented scalar butterfly on both paths, while stages with a
;;; half-width of 8 or more and the inverse scale, AXPY, DOT, GER and Cholesky backward
;;; updates use (attrs avx2-fma) 8-lane f32x8 code. The final twiddle stage of the
;;; vector FFT reads the caller's cos/sin tables directly. DOT uses four independent
;;; 8-lane f32 FMA chains flushed every 2^24 terms by converting each of the 32 f32 lanes
;;; to f64 and adding into the f64 total in lane-index order (no f32 fold or horizontal sum),
;;; so n = 2^30 stays exact for sums representable in f32; inputs outside the proven exponent bound fall back
;;; to sequential f64 for the whole row. The AVX2 DOT f32 lanes can raise FE_UNDERFLOW (and
;;; FE_INEXACT) for subnormal products such as 1e-20 * 1e-20; the f64 scalar fallback does not.
;;; FFT twiddles are supplied by the caller as f32 tables rounded once from f64 cos/sin;
;;; NaN and Inf propagate per IEEE.
;;;
;;; FP exception contract on finite inputs (both wide and scalar paths unless noted):
;;; FFT forward and inverse, AXPY, GER, and Cholesky can raise FE_OVERFLOW, FE_UNDERFLOW,
;;; and FE_INEXACT on finite inputs (2-point IFFT of [FLT_MAX, FLT_MAX] overflows in the
;;; butterfly before the final 1/2 scale since scaling comes last; AXPY y += 2*FLT_MAX
;;; overflows; GER and Cholesky multiply and add finite f32 values that can overflow or
;;; underflow f32 on both paths). DOT wide f32 lanes can raise FE_UNDERFLOW and FE_INEXACT
;;; for tiny normal products (1e-20 * 1e-20); DOT scalar f64 never overflows or underflows
;;; on finite f32 inputs. Finite inputs can still raise FE_INVALID after an intermediate
;;; overflow: GER with alpha = x = FLT_MAX and y = 0 forms Inf * 0 = NaN, a 4-point FFT
;;; of all FLT_MAX overflows to Inf before an Inf - Inf = NaN subtraction, and Cholesky
;;; with diag (1, 1e-30) and b = [0, FLT_MAX] overflows in substitution and resolves to NaN.
;;; Only DOT excludes finite-input FE_INVALID: its f64 widening keeps every exact f32 sum
;;; finite, so FE_INVALID still needs a NaN or Inf input (Inf times 0, Inf minus Inf).

;; Startup probe. The host passes off as (getenv("ALIEN_NO_AVX2") is non-empty) once, then the
;; kernels dispatch on (cpu-has-avx2-fma). Any nonzero off disables AVX2; on bare metal pass 0.
(def v256_fft_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; A nonempty span's last byte must still lie in the unsigned address space.
(def- v256_span_wraps ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))

;; Tests half-open unsigned byte ranges: -1 for wrap, 1 for overlap, 0 for disjoint or empty.
(def v256_fft_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (!= (call-leaf v256_span_wraps a an) 0) (!= (call-leaf v256_span_wraps b bn) 0))
    (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))

;; Bit-reverse each batch in-place. Increment the reversed index with a carry from the high bit.
(def- v256_fft_bit_reverse ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (total i64)) -> i64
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
(def- v256_fft_scalar ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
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

;; Small FFT stages (half-width 1, 2, 4) cannot use masked 8-lane loads without touching
;; memory beyond the group end, so AVX2 runs the scalar butterfly for those stages.
;; One batch at element offset base; the caller loops batches outermost.
(def- v256_fft_small_scalar ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                             (n i64) (base i64) (sign f32)) -> i64
  (let ((half i64 1) (step i64 (shr n 1)))
    (while (and (< half n) (< half 8))
      (let ((g i64 base))
        (while (< g (+ base n))
          (let ((j i64 0))
            (while (< j half)
              (let* ((a i64 (+ g j)) (b i64 (+ a half)) (k i64 (* j step))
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
          (set! g (+ g (* 2 half)))))
      (set! half (* half 2))
      (set! step (shr step 1)))
    (return 0)))

;; Pack 8 strided twiddles. Fixed stack offsets let the verifier prove every scratch write.
;; mask repeats the pattern for small radixes and is 7 for a full-width tile.
(def- v256_twiddle_tile ((dst (slice u8 mut)) (src (ptr f32)) (base i64) (step i64) (mask i64)) -> i64
  (put-f32! dst 0 (load-f32 src base))
  (put-f32! dst 4 (load-f32 src (+ base (* (bit-and 1 mask) step))))
  (put-f32! dst 8 (load-f32 src (+ base (* (bit-and 2 mask) step))))
  (put-f32! dst 12 (load-f32 src (+ base (* (bit-and 3 mask) step))))
  (put-f32! dst 16 (load-f32 src (+ base (* (bit-and 4 mask) step))))
  (put-f32! dst 20 (load-f32 src (+ base (* (bit-and 5 mask) step))))
  (put-f32! dst 24 (load-f32 src (+ base (* (bit-and 6 mask) step))))
  (put-f32! dst 28 (load-f32 src (+ base (* (bit-and 7 mask) step))))
  (return 0))

;; Reuse each contiguous vector of twiddles across every group in a stage. Pack strided table
;; entries once per vector, not once per group. The final stage reads the caller's table directly.
;; One batch at element offset base; the caller loops batches outermost.
(def- v256_fft_large ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                     (n i64) (base i64) (sign f32)) -> i64
  (attrs avx2-fma)
  (local-buf cw 32)
  (local-buf sw 32)
  (let ((half i64 8) (step i64 (shr n 4)) (end i64 (+ base n)))
    (while (< half n)
      (let ((j i64 0))
        (while (< j half)
          (if (!= step 1)
            (progn
              (call-leaf v256_twiddle_tile cw cos (* j step) step 7)
              (call-leaf v256_twiddle_tile sw sin (* j step) step 7)))
          (let ((cv f32x8 (if (= step 1) (v256-loadu-f32 cos j) (v256-loadu-f32 cw 0)))
                (sv f32x8 (v256-mul-f32 (v256-set1-f32 sign)
                                          (if (= step 1) (v256-loadu-f32 sin j) (v256-loadu-f32 sw 0)))))
            (let ((a i64 (+ base j)))
              (while (< a end)
                (let* ((b i64 (+ a half))
                       (br f32x8 (v256-loadu-f32 re b)) (bi f32x8 (v256-loadu-f32 im b))
                       (tr f32x8 (v256-sub-f32 (v256-mul-f32 br cv) (v256-mul-f32 bi sv)))
                       (ti f32x8 (v256-add-f32 (v256-mul-f32 bi cv) (v256-mul-f32 br sv)))
                       (ar f32x8 (v256-loadu-f32 re a)) (ai f32x8 (v256-loadu-f32 im a)))
                  (v256-storeu-f32 re a (v256-add-f32 ar tr))
                  (v256-storeu-f32 im a (v256-add-f32 ai ti))
                  (v256-storeu-f32 re b (v256-sub-f32 ar tr))
                  (v256-storeu-f32 im b (v256-sub-f32 ai ti)))
                (set! a (+ a (* 2 half))))))
          (set! j (+ j 8))))
      (set! half (* half 2))
      (set! step (shr step 1)))
    (return 0)))

;; The reciprocal of a power of two in range is exact in f32. AVX2 has no masked stores,
;; so the final partial vector is scaled with a scalar tail that never touches past it.
;; One batch at element offset base; the caller loops batches outermost.
(def- v256_fft_scale ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (base i64)) -> i64
  (attrs avx2-fma)
  (let ((scale f32x8 (v256-set1-f32 (f32/ 1.0 (i64->f32 n)))) (i i64 base) (end i64 (+ base n)))
    (while (<= (+ i 8) end)
      (v256-storeu-f32 re i (v256-mul-f32 scale (v256-loadu-f32 re i)))
      (v256-storeu-f32 im i (v256-mul-f32 scale (v256-loadu-f32 im i)))
      (set! i (+ i 8)))
    (while (< i end)
      (let ((s f32 (f32/ 1.0 (i64->f32 n))))
        (put-f32! re i (f32* s (load-f32 re i)))
        (put-f32! im i (f32* s (load-f32 im i))))
      (set! i (+ i 1)))
    (return 0)))

;; Reports 1 when the AVX2 path is armed (CPUID allows it and v256_fft_init off was zero), else 0.
(def v256_fft_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; In-place split-complex FFT: re and im each hold `batches` consecutive rows of `n` f32s.
;; The two read-only tables hold n/2 entries at angles 2*pi*k/n. inverse is 0 (FFT) or 1 (IFFT).
(def v256_fft_radix2_batched_f32 ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                                (n i64) (batches i64) (inverse i64)) -> i64
  (if (or (ptr-null? re) (ptr-null? im) (ptr-null? cos) (ptr-null? sin)
          (= n 0) (u> n 1073741824) (u> batches 1073741824) (u> inverse 1)
          (!= (bit-and n (- n 1)) 0))
    (return -1))
  (let* ((total i64 (* n batches)) (bytes u64 (* 4 total)) (table u64 (* 2 n))
         (r u64 (ptr-addr re)) (i u64 (ptr-addr im)) (c u64 (ptr-addr cos)) (s u64 (ptr-addr sin)))
    (if (= n 1) (set! table 0))
    (if (or (!= (call-leaf v256_fft_check_overlap r bytes i bytes) 0)
            (!= (call-leaf v256_fft_check_overlap r bytes c table) 0)
            (!= (call-leaf v256_fft_check_overlap r bytes s table) 0)
            (!= (call-leaf v256_fft_check_overlap i bytes c table) 0)
            (!= (call-leaf v256_fft_check_overlap i bytes s table) 0))
      (return -1))
    (if (or (= batches 0) (= n 1)) (return 0))
    (call-leaf v256_fft_bit_reverse re im n total)
    (if (and (cpu-has-avx2-fma) (>= n 16))
      (let ((sign f32 (if (= inverse 1) 1.0 -1.0)) (base i64 0))
        (while (< base total)
          (call-leaf v256_fft_small_scalar re im cos sin n base sign)
          (call-leaf v256_fft_large re im cos sin n base sign)
          (if (= inverse 1) (call-leaf v256_fft_scale re im n base))
          (set! base (+ base n)))
        (return 0)))
    (return (call-leaf v256_fft_scalar re im cos sin n total inverse))))

;; Scalar AXPY inner span, with offsets for matrix rows. Separate mul/add matches SIMD rounding.
(def- v256_axpy_scalar ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((at i64 (+ yo i)))
        (put-f32! y at (f32+ (f32* alpha (load-f32 x (+ xo i))) (load-f32 y at))))
      (set! i (+ i 1)))
    (return 0)))

;; Vector AXPY inner span. AVX2 has no masked stores, so the tail is a scalar loop.
(def- v256_axpy_vec ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (attrs avx2-fma)
  (let ((a f32x8 (v256-set1-f32 alpha)) (i i64 0))
    (while (<= (+ i 8) n)
      (let ((at i64 (+ yo i)))
        (v256-storeu-f32 y at (v256-add-f32 (v256-mul-f32 a (v256-loadu-f32 x (+ xo i)))
                                            (v256-loadu-f32 y at))))
      (set! i (+ i 8)))
    (while (< i n)
      (let ((at i64 (+ yo i)))
        (put-f32! y at (f32+ (f32* alpha (load-f32 x (+ xo i))) (load-f32 y at))))
      (set! i (+ i 1)))
    (return 0)))

;; Shared validated dispatch over a flattened AXPY span, possibly spanning several rows.
(def- v256_axpy_span ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (alpha f32)) -> i64
  (if (or (ptr-null? x) (ptr-null? y)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr y)) (bytes u64 (* 4 n)))
    (if (or (!= (call-leaf v256_span_wraps a bytes) 0) (!= (call-leaf v256_span_wraps b bytes) 0)
            (and (!= a b) (!= (call-leaf v256_fft_check_overlap a bytes b bytes) 0)))
      (return -1)))
  (if (= n 0) (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 8)) (return (call-leaf v256_axpy_vec x 0 y 0 n alpha)))
  (return (call-leaf v256_axpy_scalar x 0 y 0 n alpha)))

;; y[0:n] += alpha*x[0:n]. Exact in-place aliasing is allowed, partial overlap is not.
(def v256_axpy_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (alpha f32)) -> i64
  (if (u> n 1073741824) (return -1))
  (return (call-leaf v256_axpy_span x y n alpha)))

;; Shared-alpha AXPY for tightly packed rows. Vector lanes may cross row boundaries.
(def v256_axpy_batched_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (batches i64) (alpha f32)) -> i64
  (if (or (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (return (call-leaf v256_axpy_span x y (* n batches) alpha)))

;; Scalar accumulation widens before multiplying, so every finite f32 product is exact in f64.
(def- v256_dot_scalar ((x (ptr f32)) (xo i64) (y (ptr f32)) (yo i64) (n i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 x (+ xo i))) (f32->f64 (load-f32 y (+ yo i))))))
      (set! i (+ i 1)))
    (return sum)))

;; Check only exponent bits, so even signaling NaNs become infinity without FP arithmetic.
;; eX+eY <= 94 bounds every product by 2^96. v256_dot_vec flushes every 2^24 terms by
;; converting each lane to f64, so at most 2^19 products enter each lane between flushes
;; and k*2^96 stays below 2^126 for n <= 2^30 (no f32 fold, no f32 horizontal sum).
(def- v256_dot_in_range ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> i64
  (attrs avx2-fma)
  (local-buf pad 32)
  (local-buf pad2 32)
  (let ((i i64 row) (end i64 (+ row n))
        (ex i32x8 (v256-set1-i32 2139095040))
        (mx f32x8 (v256-setzero-f32)) (my f32x8 (v256-setzero-f32)))
    (while (< i end)
      (set! mx (v256-max-f32 mx
                (v256-cast-i256->f32 (v256-and-i256 ex (v256-cast-f32->i256 (v256-loadu-f32 x i))))))
      (set! my (v256-max-f32 my
                (v256-cast-i256->f32 (v256-and-i256 ex (v256-cast-f32->i256 (v256-loadu-f32 y i))))))
      (set! i (+ i 8)))
    (v256-storeu-f32 pad 0 mx)
    (v256-storeu-f32 pad2 0 my)
    (let ((a u64 0) (b u64 0) (k i64 0))
      (while (< k 8)
        (let ((q u64 (f32->bits (load-f32 pad (* k 4)))) (r u64 (f32->bits (load-f32 pad2 (* k 4)))))
          (if (u> q a) (set! a q))
          (if (u> r b) (set! b r)))
        (set! k (+ k 1)))
      (return (if (and (u< a 0x7f800000) (u< b 0x7f800000) (u<= (+ a b) (shl (+ 94 254) 23))) 1 0)))))

;; Strip-mine 32 terms into four independent 8-lane f32 FMA chains, flush every 2^24 terms
;; by converting each of the 32 f32 lanes to f64 and adding into the f64 total in lane-index
;; order (a0, b0, c0, d0, a1, ...) so n = 2^30 stays exact for sums representable in f32
;; with no f32 fold or horizontal sum.
;; Fewer than 8 trailing terms are accumulated separately in f64.
(def- v256_dot_vec ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> f64
  (attrs avx2-fma)
  (local-buf acc0 32)
  (local-buf acc1 32)
  (local-buf acc2 32)
  (local-buf acc3 32)
  (let ((full i64 (bit-and n -8)))
    (if (= (call-leaf v256_dot_in_range x y row full) 0)
      (return (call-leaf v256_dot_scalar x row y row n)))
    (let ((pos i64 row) (end i64 (+ row full)) (total f64 0.0) (flush i64 16777216))
      (while (< pos end)
        (let ((bend i64 (if (< (+ pos flush) end) (+ pos flush) end))
              (a f32x8 (v256-setzero-f32)) (b f32x8 (v256-setzero-f32))
              (c f32x8 (v256-setzero-f32)) (d f32x8 (v256-setzero-f32)))
          (while (<= (+ pos 32) bend)
            (set! a (v256-fmadd-f32 (v256-loadu-f32 x pos) (v256-loadu-f32 y pos) a))
            (set! b (v256-fmadd-f32 (v256-loadu-f32 x (+ pos 8)) (v256-loadu-f32 y (+ pos 8)) b))
            (set! c (v256-fmadd-f32 (v256-loadu-f32 x (+ pos 16)) (v256-loadu-f32 y (+ pos 16)) c))
            (set! d (v256-fmadd-f32 (v256-loadu-f32 x (+ pos 24)) (v256-loadu-f32 y (+ pos 24)) d))
            (set! pos (+ pos 32)))
          (if (< pos bend)
            (progn
              (set! a (v256-fmadd-f32 (v256-loadu-f32 x pos) (v256-loadu-f32 y pos) a))
              (set! pos (+ pos 8))))
          (if (< pos bend)
            (progn
              (set! b (v256-fmadd-f32 (v256-loadu-f32 x pos) (v256-loadu-f32 y pos) b))
              (set! pos (+ pos 8))))
          (if (< pos bend)
            (progn
              (set! c (v256-fmadd-f32 (v256-loadu-f32 x pos) (v256-loadu-f32 y pos) c))
              (set! pos (+ pos 8))))
          (v256-storeu-f32 acc0 0 a)
          (v256-storeu-f32 acc1 0 b)
          (v256-storeu-f32 acc2 0 c)
          (v256-storeu-f32 acc3 0 d)
          (let ((k i64 0))
            (while (< k 8)
              (set! total (f64+ total (f32->f64 (load-f32 acc0 (* k 4)))))
              (set! total (f64+ total (f32->f64 (load-f32 acc1 (* k 4)))))
              (set! total (f64+ total (f32->f64 (load-f32 acc2 (* k 4)))))
              (set! total (f64+ total (f32->f64 (load-f32 acc3 (* k 4)))))
              (set! k (+ k 1))))))
      (if (= full n) (return total))
      (return (f64+ total (call-leaf v256_dot_scalar x end y end (- n full)))))))

;; DOT for tightly packed rows. Writes one f64 per row, or zero per row when n is zero.
;; out must not overlap either input. Read-only inputs may overlap each other.
;; For n >= 32, AVX2 uses four 8-lane f32 FMA chains per 2^24-term chunk, then converts
;; each of the 32 f32 lanes to f64 and adds into the f64 total in lane-index order (no f32
;; reduction), plus the f64 tail; x = [2^30 at 0, -2^30 at 2^24, 1 at 2^24+1] dotted with
;; ones is exactly 1.0 (f32 reduction would give 0.0). Lanes can still round differently
;; from sequential f64 (e.g. 1e20, 1, then -1e20 at indices 0, 1 and 8, dotted with ones,
;; gives 1 instead of 0). Short rows, no AVX2, or a vector prefix outside the safe exponent
;; bound use sequential f64 for the entire row.
(def v256_dot_batched_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (batches i64) (out (ptr f64 mut))) -> i64
  (if (or (ptr-null? x) (ptr-null? y) (ptr-null? out) (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (let ((p u64 (ptr-addr out)) (bytes u64 (* 4 (* n batches))) (results u64 (* 8 batches)))
    (if (or (!= (call-leaf v256_fft_check_overlap p results (ptr-addr x) bytes) 0)
            (!= (call-leaf v256_fft_check_overlap p results (ptr-addr y) bytes) 0))
      (return -1)))
  (let ((i i64 0) (row i64 0))
    (if (and (>= n 32) (cpu-has-avx2-fma))
      (while (< i batches)
        (put-f64! out i (call-leaf v256_dot_vec x y row n))
        (set! row (+ row n))
        (set! i (+ i 1)))
      (while (< i batches)
        (put-f64! out i (call-leaf v256_dot_scalar x row y row n))
        (set! row (+ row n))
        (set! i (+ i 1))))
    (return 0)))

;; Single-row DOT uses the same summation as batched DOT; a sum of -1 is not an error.
(def v256_dot_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (out (ptr f64 mut))) -> i64
  (return (call-leaf v256_dot_batched_f32 x y n 1 out)))

;; Row-major rank-1 update. No overlap with A; x and y may alias each other.
(def v256_ger_f32 ((a (ptr f32 mut)) (x (ptr f32)) (y (ptr f32)) (m i64) (n i64) (alpha f32)) -> i64
  (if (or (ptr-null? a) (ptr-null? x) (ptr-null? y) (u> m 1073741824) (u> n 1073741824)) (return -1))
  (let ((p u64 (ptr-addr a)) (bytes u64 (* 4 (* m n))))
    (if (or (!= (call-leaf v256_fft_check_overlap p bytes (ptr-addr x) (* 4 m)) 0)
            (!= (call-leaf v256_fft_check_overlap p bytes (ptr-addr y) (* 4 n)) 0))
      (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (let ((i i64 0))
    (if (and (cpu-has-avx2-fma) (>= n 8))
      (while (< i m)
        (call-leaf v256_axpy_vec y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1)))
      (while (< i m)
        (call-leaf v256_axpy_scalar y 0 a (* i n) n (f32* alpha (load-f32 x i)))
        (set! i (+ i 1))))
    (return 0)))

;; Solve L*x=b, then L^T*x=b in place for the symmetric positive definite system L*L^T.
;; L is the lower triangle of a row-major n*n buffer; the upper triangle is never read.
;; Use scalar f64 forward dots to avoid staging costs; vectorize the backward row updates.
(def v256_cholesky_solve_f32 ((l (ptr f32)) (b (ptr f32 mut)) (n i64)) -> i64
  (if (or (ptr-null? l) (ptr-null? b) (u> n 1073741824)) (return -1))
  (if (!= (call-leaf v256_fft_check_overlap (ptr-addr l) (* 4 (* n n)) (ptr-addr b) (* 4 n)) 0)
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
             (sum f64 (call-leaf v256_dot_scalar l row b 0 i))
             (diag f64 (f32->f64 (load-f32 l (+ row i)))))
        (put-f32! b i (f64->f32 (f64/ (f64- (f32->f64 (load-f32 b i)) sum) diag))))
      (set! i (+ i 1)))
    (while (> i 0)
      (set! i (- i 1))
      (let* ((row i64 (* i n)) (x f32 (f32/ (load-f32 b i) (load-f32 l (+ row i)))))
        (put-f32! b i x)
        (if (cpu-has-avx2-fma)
          (call-leaf v256_axpy_vec l row b 0 i (f32-neg x))
          (call-leaf v256_axpy_scalar l row b 0 i (f32-neg x)))))
    (return 0)))
