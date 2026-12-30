;;; Allocation-free four-lane SSE2 / AArch64 NEON FFT and linear algebra leaves.
;;; Build with --allow-fp-simd --verify-ir, without --allow-static-mut. No libc or state.
;;; Use --quoted-def v128-fft-kernels,v128-fft-x64 for x86-64 or
;;; --quoted-def v128-fft-kernels,v128-fft-a64 for AArch64 (Linux and bare targets).
;;; The address policy is not optional: the kernels on their own fail to compile
;;; because v128_fft_address is unknown, and naming both policies fails on the
;;; duplicate symbol. The compiler cannot, however, check that a quoted policy
;;; matches --target, so matching them is the build's job and getting it wrong
;;; silently misvalidates tagged and high pointers. An x64 object on AArch64 retains the tag
;;; byte, so a tagged null looks nonzero, 0xb4/0xb5 aliases of one buffer look
;;; disjoint, and a span crossing 2^56 can pass; an a64 object on x86-64 strips a
;;; byte that hardware does not ignore there. The test suite builds the a64 policy
;;; for x86-64 on purpose, to run its validation and real work natively, and that
;;; object must never ship.
;;; Baseline SIMD needs no feature probe. init is a no-op; ALIEN_NO_SIMD is a host/build
;;; policy selecting an object with has_simd = 0, not an environment read by this leaf.
;;; Dimensions are in [0, 2^30]; FFT n is a nonzero power of two. All pointers must be
;;; non-null, even for empty work. Callers supply live, possibly unaligned declared spans.
;;; Invalid arguments, address wrap and prohibited overlap return -1 before any write.
;;; Success returns 0. Read-only operands may overlap; AXPY permits exact pointer equality.
;;; AArch64 untags each address with 0x00ffffffffffffff before the null, range and
;;; overlap checks run, so 0xb400000000000000 is null even for empty work, an
;;; exclusive end of exactly 2^56 passes while 2^56 + 1 does not, and the same low
;;; 56 bits under 0xb4, 0xb5 or no tag name one buffer. Only the validation copies
;;; lose the top byte; loads and stores keep the caller's original tagged pointers.
;;; Different tags are not exact aliases. x86-64 checks all 64 bits.
;;; FFT re/im each contain batches rows of n f32s; cos/sin each contain n/2 entries
;;; at 2*pi*k/n (unused at n=1). DOT writes batches f64s; GER A is row-major m*n.
;;; Cholesky reads only the lower triangle of row-major n*n L and overwrites n values b.
;;; Default IEEE rounding and gradual underflow are assumed. Separate f32 mul/add,
;;; never FMA, gives the same operation order on SSE2 and NEON. FFT is batch-outer;
;;; n<8 is scalar. Either transform direction can overflow on finite extremes:
;;; eight 3.4e38 real samples already give NaN bins in a forward FFT,
;;; because later butterflies combine the infinities from earlier stages.
;;; IFFT also scales LAST, so it can overflow before its final 1/n scaling
;;; would have brought the values back.
;;; AXPY, GER and Cholesky can overflow/underflow on finite extremes. Active sNaNs or
;;; invalid IEEE operations can raise INVALID; no general trap-free promise is made.
;;; DOT widens both operands before multiplying and adds every lane in order in
;;; f64, working on two rows at once where there are two. It uses no f32
;;; horizontal reduction or long f32 chain. All finite f32 products fit
;;; exactly in f64; n<=2^30 cannot overflow f64. Nonfinite DOT follows IEEE arithmetic.

;; The x86-64 overlap query works on unsigned addresses, not just live pointers.
(def v128-fft-x64 ()
  '(
;; Retain all address bits, including the top byte.
(def- v128_fft_address ((p u64)) -> u64 (return p))
;; The last byte, not the exclusive end, must fit in the unsigned address word.
(def- v128_span_invalid ((p u64) (bytes u64)) -> i64
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 1 0)))
  ))

;; The AArch64 overlap query interprets tagged words as TBI addresses.
(def v128-fft-a64 ()
  '(
;; Strip the top byte for validation only.
(def- v128_fft_address ((p u64)) -> u64 (return (bit-and p 0x00ffffffffffffff)))
;; The normalized base must be nonzero, and the exclusive end may equal 2^56.
(def- v128_span_invalid ((p u64) (bytes u64)) -> i64
  (return (if (or (= p 0) (u> bytes (- 0x0100000000000000 p))) 1 0)))
  ))

;; The target policy completes these shared kernel forms.
(def v128-fft-kernels ()
  '(
;; Return -1 for an invalid span, 1 for overlap, 0 for disjoint or empty.
(def v128_fft_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((x u64 (call-leaf v128_fft_address a)) (y u64 (call-leaf v128_fft_address b)))
    (if (or (!= (call-leaf v128_span_invalid x an) 0) (!= (call-leaf v128_span_invalid y bn) 0)) (return -1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (if (u<= x y) (u< (- y x) an) (u< (- x y) bn)) 1 0))))

;; No cached feature word, atomics, allocation, or environment probe is needed.
(def v128_fft_init () -> i64 (return 0))

;; Host/build policy may replace this constant to select an independent scalar object.
(def v128_fft_has_simd () -> i64 (return 1))

;; Bit-reverse each row independently, carrying the reversed index from its high bit.
(def- v128_fft_bit_reverse ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (total i64)) -> i64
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

;; One scalar butterfly; separate operations preserve the portable rounding contract.
(def- v128_fft_butterfly ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                         (a i64) (b i64) (k i64) (sign f32)) -> i64
  (let* ((c f32 (load-f32 cos k)) (s f32 (f32* sign (load-f32 sin k)))
         (br f32 (load-f32 re b)) (bi f32 (load-f32 im b))
         (tr f32 (f32- (f32* br c) (f32* bi s)))
         (ti f32 (f32+ (f32* bi c) (f32* br s)))
         (ar f32 (load-f32 re a)) (ai f32 (load-f32 im a)))
    (put-f32! re a (f32+ ar tr))
    (put-f32! im a (f32+ ai ti))
    (put-f32! re b (f32- ar tr))
    (put-f32! im b (f32- ai ti))
    (return 0)))

;; Complete one batch before visiting the next. No stage spans a row boundary.
(def- v128_fft_scalar ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                      (n i64) (total i64) (sign f32)) -> i64
  (let ((row i64 0))
    (while (< row total)
      (let ((half i64 1) (step i64 (shr n 1)))
        (while (< half n)
          (let ((base i64 row) (end i64 (+ row n)))
            (while (< base end)
              (let ((j i64 0))
                (while (< j half)
                  (call-leaf v128_fft_butterfly re im cos sin (+ base j) (+ (+ base j) half) (* j step) sign)
                  (set! j (+ j 1))))
              (set! base (+ base (* 2 half)))))
          (set! half (* half 2))
          (set! step (shr step 1))))
      (set! row (+ row n)))
    (return 0)))

;; Small radixes stay scalar. At half>=4 the twiddle position j is the OUTER inner
;; loop and the butterfly group is the inner one, so each strided twiddle tile is
;; gathered, loaded and signed once per j instead of once per group. Long rows get
;; 4096-element panels around that pair of loops, because revisiting a whole
;; 16384 row for every j would throw the row out of cache between positions; a
;; panel still holds many groups, and a group wider than a panel becomes one.
;; Groups and positions within a stage are disjoint, so neither change moves a
;; single bit. Each vector load is a complete butterfly side wholly within this
;; batch. Final-stage twiddles are read directly from the tables.
;; The small-radix butterfly and the twiddle tile are spelled out here because the
;; compiler does not inline helpers into a function that owns a local buffer, and
;; a call per butterfly or tile would otherwise dominate short transforms.
(def- v128_fft_vec ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                   (n i64) (total i64) (sign f32)) -> i64
  (local-buf cw 16)
  (local-buf sw 16)
  (let ((row i64 0))
    (while (< row total)
      (let ((half i64 1) (step i64 (shr n 1)) (end i64 (+ row n)))
        (while (< half n)
          (if (< half 4)
            (let ((base i64 row))
              (while (< base end)
                (let ((j i64 0))
                  (while (< j half)
                    (let* ((a i64 (+ base j)) (b i64 (+ a half)) (k i64 (* j step))
                           (c f32 (load-f32 cos k)) (w f32 (f32* sign (load-f32 sin k)))
                           (br f32 (load-f32 re b)) (bi f32 (load-f32 im b))
                           (tr f32 (f32- (f32* br c) (f32* bi w)))
                           (ti f32 (f32+ (f32* bi c) (f32* br w)))
                           (ar f32 (load-f32 re a)) (ai f32 (load-f32 im a)))
                      (put-f32! re a (f32+ ar tr)) (put-f32! im a (f32+ ai ti))
                      (put-f32! re b (f32- ar tr)) (put-f32! im b (f32- ai ti)))
                    (set! j (+ j 1))))
                (set! base (+ base (* 2 half)))))
            (let* ((width i64 (if (< n 4096) n (if (< (* 2 half) 4096) 4096 (* 2 half)))) (panel i64 row))
              (while (< panel end)
                (let ((j i64 0))
                (while (< j half)
                  (if (!= step 1)
                    (let ((k i64 (* j step)))
                      (put-f32! cw 0 (load-f32 cos k))
                      (put-f32! cw 4 (load-f32 cos (+ k step)))
                      (put-f32! cw 8 (load-f32 cos (+ k (* 2 step))))
                      (put-f32! cw 12 (load-f32 cos (+ k (* 3 step))))
                      (put-f32! sw 0 (load-f32 sin k))
                      (put-f32! sw 4 (load-f32 sin (+ k step)))
                      (put-f32! sw 8 (load-f32 sin (+ k (* 2 step))))
                      (put-f32! sw 12 (load-f32 sin (+ k (* 3 step))))))
                  (let* ((cv v128 (if (= step 1) (load-v128-f32 cos j) (load-v128-f32 cw 0)))
                         (sv v128 (v128-f32x4-mul (v128-splat-f32 sign)
                                    (if (= step 1) (load-v128-f32 sin j) (load-v128-f32 sw 0))))
                         (base i64 panel))
                    (while (< base (+ panel width))
                      (let* ((a i64 (+ base j)) (b i64 (+ a half))
                             (br v128 (load-v128-f32 re b)) (bi v128 (load-v128-f32 im b))
                             (tr v128 (v128-f32x4-sub (v128-f32x4-mul br cv) (v128-f32x4-mul bi sv)))
                             (ti v128 (v128-f32x4-add (v128-f32x4-mul bi cv) (v128-f32x4-mul br sv)))
                             (ar v128 (load-v128-f32 re a)) (ai v128 (load-v128-f32 im a)))
                        (put-v128-f32! re a (v128-f32x4-add ar tr))
                        (put-v128-f32! im a (v128-f32x4-add ai ti))
                        (put-v128-f32! re b (v128-f32x4-sub ar tr))
                        (put-v128-f32! im b (v128-f32x4-sub ai ti)))
                      (set! base (+ base (* 2 half)))))
                  (set! j (+ j 4))))
                (set! panel (+ panel width)))))
          (set! half (* half 2))
          (set! step (shr step 1))))
      (set! row (+ row n)))
    (return 0)))

;; IFFT scaling comes after all butterflies. The reciprocal is exact for allowed n.
(def- v128_fft_scale ((re (ptr f32 mut)) (im (ptr f32 mut)) (n i64) (total i64)) -> i64
  (let ((scale f32 (f32/ 1.0 (i64->f32 n))) (i i64 0))
    (if (and (>= n 8) (= (call-leaf v128_fft_has_simd) 1))
      (let ((v v128 (v128-splat-f32 scale)))
        (while (<= (+ i 4) total)
          (put-v128-f32! re i (v128-f32x4-mul v (load-v128-f32 re i)))
          (put-v128-f32! im i (v128-f32x4-mul v (load-v128-f32 im i)))
          (set! i (+ i 4)))))
    (while (< i total)
      (put-f32! re i (f32* scale (load-f32 re i)))
      (put-f32! im i (f32* scale (load-f32 im i)))
      (set! i (+ i 1)))
    (return 0)))

;; Validate every writable/read-only pair before bit reversal, even for empty batches.
(def v128_fft_radix2_batched_f32 ((re (ptr f32 mut)) (im (ptr f32 mut)) (cos (ptr f32)) (sin (ptr f32))
                                (n i64) (batches i64) (inverse i64)) -> i64
  (if (or (ptr-null? re) (ptr-null? im) (ptr-null? cos) (ptr-null? sin)
          (= n 0) (u> n 1073741824) (u> batches 1073741824) (u> inverse 1)
          (!= (bit-and n (- n 1)) 0)) (return -1))
  (let* ((total i64 (* n batches)) (bytes u64 (* 4 total)) (table u64 (if (= n 1) 0 (* 2 n)))
         (r u64 (ptr-addr re)) (i u64 (ptr-addr im)) (c u64 (ptr-addr cos)) (s u64 (ptr-addr sin)))
    (if (or (!= (call-leaf v128_fft_check_overlap r bytes i bytes) 0)
            (!= (call-leaf v128_fft_check_overlap r bytes c table) 0)
            (!= (call-leaf v128_fft_check_overlap r bytes s table) 0)
            (!= (call-leaf v128_fft_check_overlap i bytes c table) 0)
            (!= (call-leaf v128_fft_check_overlap i bytes s table) 0)) (return -1))
    (if (or (= batches 0) (= n 1)) (return 0))
    (call-leaf v128_fft_bit_reverse re im n total)
    (let ((sign f32 (if (= inverse 1) 1.0 -1.0)))
      (if (and (>= n 8) (= (call-leaf v128_fft_has_simd) 1))
        (call-leaf v128_fft_vec re im cos sin n total sign)
        (call-leaf v128_fft_scalar re im cos sin n total sign)))
    (if (= inverse 1) (call-leaf v128_fft_scale re im n total))
    (return 0)))

;; Scalar AXPY with offsets for GER/Cholesky rows. No fused multiply-add.
(def- v128_axpy_scalar ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((at i64 (+ yo i)))
        (put-f32! y at (f32+ (f32* alpha (load-f32 x (+ xo i))) (load-f32 y at))))
      (set! i (+ i 1)))
    (return 0)))

;; Complete four-lane blocks followed by a scalar tail, with no inactive-lane arithmetic.
(def- v128_axpy_vec ((x (ptr f32)) (xo i64) (y (ptr f32 mut)) (yo i64) (n i64) (alpha f32)) -> i64
  (let ((a v128 (v128-splat-f32 alpha)) (i i64 0))
    (while (<= (+ i 4) n)
      (let ((at i64 (+ yo i)))
        (put-v128-f32! y at (v128-f32x4-add (v128-f32x4-mul a (load-v128-f32 x (+ xo i))) (load-v128-f32 y at))))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((at i64 (+ yo i)))
        (put-f32! y at (f32+ (f32* alpha (load-f32 x (+ xo i))) (load-f32 y at))))
      (set! i (+ i 1)))
    (return 0)))

;; Validate a flattened span. Width<4 stays scalar even when there are many rows.
;; Exact alias is legal but partial alias is never legal.
(def- v128_axpy_span ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (width i64) (alpha f32)) -> i64
  (if (or (ptr-null? x) (ptr-null? y)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr y)) (bytes u64 (* 4 n)))
    (if (if (= a b)
          (!= (call-leaf v128_span_invalid (call-leaf v128_fft_address a) bytes) 0)
          (!= (call-leaf v128_fft_check_overlap a bytes b bytes) 0)) (return -1)))
  (if (and (>= width 4) (= (call-leaf v128_fft_has_simd) 1))
    (return (call-leaf v128_axpy_vec x 0 y 0 n alpha)))
  (return (call-leaf v128_axpy_scalar x 0 y 0 n alpha)))

;; y += alpha*x, with n f32 elements and exact alias permitted.
(def v128_axpy_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (alpha f32)) -> i64
  (if (u> n 1073741824) (return -1))
  (return (call-leaf v128_axpy_span x y n n alpha)))

;; Shared-alpha AXPY over tightly packed rows; vector lanes may cross row boundaries.
(def v128_axpy_batched_f32 ((x (ptr f32)) (y (ptr f32 mut)) (n i64) (batches i64) (alpha f32)) -> i64
  (if (or (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (return (call-leaf v128_axpy_span x y (* n batches) n alpha)))

;; Sequential f64 products and accumulation. Every finite f32 product is exact in f64.
(def- v128_dot_scalar ((x (ptr f32)) (xo i64) (y (ptr f32)) (yo i64) (n i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (< i n)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 x (+ xo i))) (f32->f64 (load-f32 y (+ yo i))))))
      (set! i (+ i 1)))
    (return sum)))

;; Finish one row from an eight-wide loop: a four-lane block, then a scalar tail.
(def- v128_dot_vec_tail ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64) (start i64) (seed f64)) -> f64
  (let ((i i64 start) (sum f64 seed))
    (while (<= (+ i 4) n)
      (let ((a v128 (load-v128-f32 x (+ row i))) (b v128 (load-v128-f32 y (+ row i))))
        (set! sum (f64+ sum (f64* (f32->f64 (v128-extract-f32 a 0)) (f32->f64 (v128-extract-f32 b 0)))))
        (set! sum (f64+ sum (f64* (f32->f64 (v128-extract-f32 a 1)) (f32->f64 (v128-extract-f32 b 1)))))
        (set! sum (f64+ sum (f64* (f32->f64 (v128-extract-f32 a 2)) (f32->f64 (v128-extract-f32 b 2)))))
        (set! sum (f64+ sum (f64* (f32->f64 (v128-extract-f32 a 3)) (f32->f64 (v128-extract-f32 b 3))))))
      (set! i (+ i 4)))
    (while (< i n)
      (set! sum (f64+ sum (f64* (f32->f64 (load-f32 x (+ row i))) (f32->f64 (load-f32 y (+ row i))))))
      (set! i (+ i 1)))
    (return sum)))

;; Strip-mine eight values at a time. The sequential f64 addition chain is the
;; contract, so it cannot be split across lanes; what can move is the work that
;; feeds it. Both vector loads, the prefetch for a later iteration and all eight
;; widened products come first, which lets the processor overlap the lane
;; shuffles and conversions with the chain instead of stalling it four shuffle
;; pairs at a time. Widen EACH operand lane before multiplying, then add lanes
;; in original order, so cancellation and 2^30 ones match the scalar path
;; bit for bit. A four-lane block and a scalar tail finish the row.
(def- v128_dot_vec ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64)) -> f64
  (let ((i i64 0) (sum f64 0.0))
    (while (<= (+ i 8) n)
      (prefetch-read x (+ (+ row i) 128))
      (prefetch-read y (+ (+ row i) 128))
      (let* ((a0 v128 (load-v128-f32 x (+ row i)))
             (b0 v128 (load-v128-f32 y (+ row i)))
             (a1 v128 (load-v128-f32 x (+ (+ row i) 4)))
             (b1 v128 (load-v128-f32 y (+ (+ row i) 4)))
             (p0 f64 (f64* (f32->f64 (v128-extract-f32 a0 0)) (f32->f64 (v128-extract-f32 b0 0))))
             (p1 f64 (f64* (f32->f64 (v128-extract-f32 a0 1)) (f32->f64 (v128-extract-f32 b0 1))))
             (p2 f64 (f64* (f32->f64 (v128-extract-f32 a0 2)) (f32->f64 (v128-extract-f32 b0 2))))
             (p3 f64 (f64* (f32->f64 (v128-extract-f32 a0 3)) (f32->f64 (v128-extract-f32 b0 3))))
             (p4 f64 (f64* (f32->f64 (v128-extract-f32 a1 0)) (f32->f64 (v128-extract-f32 b1 0))))
             (p5 f64 (f64* (f32->f64 (v128-extract-f32 a1 1)) (f32->f64 (v128-extract-f32 b1 1))))
             (p6 f64 (f64* (f32->f64 (v128-extract-f32 a1 2)) (f32->f64 (v128-extract-f32 b1 2))))
             (p7 f64 (f64* (f32->f64 (v128-extract-f32 a1 3)) (f32->f64 (v128-extract-f32 b1 3)))))
        (set! sum (f64+ sum p0)) (set! sum (f64+ sum p1))
        (set! sum (f64+ sum p2)) (set! sum (f64+ sum p3))
        (set! sum (f64+ sum p4)) (set! sum (f64+ sum p5))
        (set! sum (f64+ sum p6)) (set! sum (f64+ sum p7)))
      (set! i (+ i 8)))
    (return (call-leaf v128_dot_vec_tail x y row n i sum))))

;; Two rows at once, because one row cannot go faster than its own sequential
;; f64 addition chain. Each row still adds its lanes in original order, so both
;; results match the scalar path bit for bit; the second chain simply gives the
;; processor something to do while the first one is waiting on an addition.
(def- v128_dot_pair ((x (ptr f32)) (y (ptr f32)) (row i64) (n i64) (out (ptr f64 mut)) (at i64)) -> i64
  (let ((i i64 0) (sum f64 0.0) (other f64 0.0))
    (while (<= (+ i 8) n)
      (prefetch-read x (+ (+ row i) 128))
      (prefetch-read y (+ (+ row i) 128))
      (prefetch-read x (+ (+ (+ row n) i) 128))
      (prefetch-read y (+ (+ (+ row n) i) 128))
      (let* ((a0 v128 (load-v128-f32 x (+ row i)))
             (b0 v128 (load-v128-f32 y (+ row i)))
             (a1 v128 (load-v128-f32 x (+ (+ row i) 4)))
             (b1 v128 (load-v128-f32 y (+ (+ row i) 4)))
             (c0 v128 (load-v128-f32 x (+ (+ row n) i)))
             (d0 v128 (load-v128-f32 y (+ (+ row n) i)))
             (c1 v128 (load-v128-f32 x (+ (+ (+ row n) i) 4)))
             (d1 v128 (load-v128-f32 y (+ (+ (+ row n) i) 4)))
             (p0 f64 (f64* (f32->f64 (v128-extract-f32 a0 0)) (f32->f64 (v128-extract-f32 b0 0))))
             (p1 f64 (f64* (f32->f64 (v128-extract-f32 a0 1)) (f32->f64 (v128-extract-f32 b0 1))))
             (p2 f64 (f64* (f32->f64 (v128-extract-f32 a0 2)) (f32->f64 (v128-extract-f32 b0 2))))
             (p3 f64 (f64* (f32->f64 (v128-extract-f32 a0 3)) (f32->f64 (v128-extract-f32 b0 3))))
             (p4 f64 (f64* (f32->f64 (v128-extract-f32 a1 0)) (f32->f64 (v128-extract-f32 b1 0))))
             (p5 f64 (f64* (f32->f64 (v128-extract-f32 a1 1)) (f32->f64 (v128-extract-f32 b1 1))))
             (p6 f64 (f64* (f32->f64 (v128-extract-f32 a1 2)) (f32->f64 (v128-extract-f32 b1 2))))
             (p7 f64 (f64* (f32->f64 (v128-extract-f32 a1 3)) (f32->f64 (v128-extract-f32 b1 3))))
             (q0 f64 (f64* (f32->f64 (v128-extract-f32 c0 0)) (f32->f64 (v128-extract-f32 d0 0))))
             (q1 f64 (f64* (f32->f64 (v128-extract-f32 c0 1)) (f32->f64 (v128-extract-f32 d0 1))))
             (q2 f64 (f64* (f32->f64 (v128-extract-f32 c0 2)) (f32->f64 (v128-extract-f32 d0 2))))
             (q3 f64 (f64* (f32->f64 (v128-extract-f32 c0 3)) (f32->f64 (v128-extract-f32 d0 3))))
             (q4 f64 (f64* (f32->f64 (v128-extract-f32 c1 0)) (f32->f64 (v128-extract-f32 d1 0))))
             (q5 f64 (f64* (f32->f64 (v128-extract-f32 c1 1)) (f32->f64 (v128-extract-f32 d1 1))))
             (q6 f64 (f64* (f32->f64 (v128-extract-f32 c1 2)) (f32->f64 (v128-extract-f32 d1 2))))
             (q7 f64 (f64* (f32->f64 (v128-extract-f32 c1 3)) (f32->f64 (v128-extract-f32 d1 3)))))
        (set! sum (f64+ sum p0)) (set! other (f64+ other q0))
        (set! sum (f64+ sum p1)) (set! other (f64+ other q1))
        (set! sum (f64+ sum p2)) (set! other (f64+ other q2))
        (set! sum (f64+ sum p3)) (set! other (f64+ other q3))
        (set! sum (f64+ sum p4)) (set! other (f64+ other q4))
        (set! sum (f64+ sum p5)) (set! other (f64+ other q5))
        (set! sum (f64+ sum p6)) (set! other (f64+ other q6))
        (set! sum (f64+ sum p7)) (set! other (f64+ other q7)))
      (set! i (+ i 8)))
    (put-f64! out at (call-leaf v128_dot_vec_tail x y row n i sum))
    (put-f64! out (+ at 1) (call-leaf v128_dot_vec_tail x y (+ row n) n i other))
    (return 0)))

;; One f64 result per row, including zero for empty rows. Output cannot overlap inputs.
(def v128_dot_batched_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (batches i64) (out (ptr f64 mut))) -> i64
  (if (or (ptr-null? x) (ptr-null? y) (ptr-null? out) (u> n 1073741824) (u> batches 1073741824)) (return -1))
  (let ((p u64 (ptr-addr out)) (bytes u64 (* 4 (* n batches))) (results u64 (* 8 batches)))
    (if (or (!= (call-leaf v128_fft_check_overlap p results (ptr-addr x) bytes) 0)
            (!= (call-leaf v128_fft_check_overlap p results (ptr-addr y) bytes) 0)) (return -1)))
  (let ((i i64 0) (row i64 0) (vec i64 (if (and (>= n 4) (= (call-leaf v128_fft_has_simd) 1)) 1 0)))
    (if (= vec 1)
      (while (<= (+ i 2) batches)
        (call-leaf v128_dot_pair x y row n out i)
        (set! row (+ row (* 2 n)))
        (set! i (+ i 2))))
    (while (< i batches)
      (put-f64! out i (if (= vec 1)
                        (call-leaf v128_dot_vec x y row n)
                        (call-leaf v128_dot_scalar x row y row n)))
      (set! row (+ row n))
      (set! i (+ i 1)))
    (return 0)))

;; Single-row DOT uses the identical precision and validation contract.
(def v128_dot_f32 ((x (ptr f32)) (y (ptr f32)) (n i64) (out (ptr f64 mut))) -> i64
  (return (call-leaf v128_dot_batched_f32 x y n 1 out)))

;; Rank-1 update A += (alpha*x)*y. Read-only x/y may alias, but neither may alias A.
(def v128_ger_f32 ((a (ptr f32 mut)) (x (ptr f32)) (y (ptr f32)) (m i64) (n i64) (alpha f32)) -> i64
  (if (or (ptr-null? a) (ptr-null? x) (ptr-null? y) (u> m 1073741824) (u> n 1073741824)) (return -1))
  (let ((p u64 (ptr-addr a)) (bytes u64 (* 4 (* m n))))
    (if (or (!= (call-leaf v128_fft_check_overlap p bytes (ptr-addr x) (* 4 m)) 0)
            (!= (call-leaf v128_fft_check_overlap p bytes (ptr-addr y) (* 4 n)) 0)) (return -1)))
  (if (or (= m 0) (= n 0)) (return 0))
  (let ((i i64 0))
    (while (< i m)
      (let ((alpha-x f32 (f32* alpha (load-f32 x i))))
        (if (and (>= n 4) (= (call-leaf v128_fft_has_simd) 1))
          (call-leaf v128_axpy_vec y 0 a (* i n) n alpha-x)
          (call-leaf v128_axpy_scalar y 0 a (* i n) n alpha-x)))
      (set! i (+ i 1)))
    (return 0)))

;; Solve L then L^T in place. Check every positive finite diagonal before writing b.
;; Forward products are f64; backward updates use separate f32 mul/add and scalar tails.
(def v128_cholesky_solve_f32 ((l (ptr f32)) (b (ptr f32 mut)) (n i64)) -> i64
  (if (or (ptr-null? l) (ptr-null? b) (u> n 1073741824)) (return -1))
  (if (!= (call-leaf v128_fft_check_overlap (ptr-addr l) (* 4 (* n n)) (ptr-addr b) (* 4 n)) 0) (return -1))
  (if (= n 0) (return 0))
  (let ((i i64 0))
    (while (< i n)
      (let ((diag u64 (f32->bits (load-f32 l (+ (* i n) i)))))
        (if (or (= diag 0) (u>= diag 0x7f800000)) (return -1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i n)
      (let* ((row i64 (* i n)) (sum f64 (call-leaf v128_dot_scalar l row b 0 i))
             (diag f64 (f32->f64 (load-f32 l (+ row i)))))
        (put-f32! b i (f64->f32 (f64/ (f64- (f32->f64 (load-f32 b i)) sum) diag))))
      (set! i (+ i 1)))
    (while (> i 0)
      (set! i (- i 1))
      (let* ((row i64 (* i n)) (x f32 (f32/ (load-f32 b i) (load-f32 l (+ row i)))))
        (put-f32! b i x)
        (if (and (>= i 4) (= (call-leaf v128_fft_has_simd) 1))
          (call-leaf v128_axpy_vec l row b 0 i (f32-neg x))
          (call-leaf v128_axpy_scalar l row b 0 i (f32-neg x)))))
    (return 0)))
  ))
