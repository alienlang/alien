;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_optim.als -- AVX2 + FMA3 optimizer kernels in freestanding Typed Alien-S
;;;
;;; AdamW, RMSProp, SGD with momentum, Lion, gradient clipping and row reductions on 8 f32 lanes, with a scalar path
;;; in the same object. The C ABI is that of simd_v512_optim.als. There is no heap, libc or import. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_optim.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --out-obj simd_v256_optim.o
;;; or with --target x86-64-none.
;;;
;;; Dispatch. The host calls v256_optim_init(off) once before any other thread uses the module. Until then, and with a
;;; nonzero off, all kernels are scalar. v256_optim_init(0) enables vectors if the CPU has AVX2, FMA and F16C and the
;;; system saves YMM state. Hosts pass 1 if ALIEN_NO_AVX2 is set to any non-empty value, "0" included. The answer is in
;;; one private word that the compiler owns, and the module has no other mutable state.
;;;
;;; Calling convention:
;;;   - Every export returns 0 on success, or -1 before any write, except v256_optim_has_avx2, which returns 0 or 1.
;;;   - Counts are f32 elements in [0, 2^30], and so are rows, cols and rows * cols. Pointers need no alignment.
;;;   - Spans must be non-null, end below 2^64 and be pairwise disjoint. Empty calls still check every argument.
;;;   - Rates and decays are finite and nonnegative, eps is positive and finite, momentum is in [0, 1], betas are in
;;;     [0, 1) and bias corrections are in (0, 1]. -0 counts as 0. The checks compare bits, so a rejected NaN raises no
;;;     flag, not even a signaling one. AdamW also rejects an lr / bc1 that overflows f32, and AdamW and Lion a decay
;;;     factor that does.
;;;
;;; Accuracy, for round-to-nearest without FTZ and DAZ. Vector and scalar results have the same bits, except for NaN
;;; payloads and the squared norm:
;;;   - Updates round every operation to f32. The vector root and quotient are correctly rounded too (see optim-apply),
;;;     so a call may be split anywhere without changing a bit.
;;;   - Row sums are the left-to-right f64 sum, rounded once. Row extremes order -0 below +0. Both give the NaN
;;;     0x7fc00000 for a row with any NaN.
;;;   - The vector squared norm is within 1e-6 relative of the f64 sum. To clip, compute a factor from it and call
;;;     scale_inplace. Norms of several tensors can be added first.
;;; Finite inputs with finite results raise neither INVALID nor DIVBYZERO. AdamW can raise OVERFLOW in an intermediate
;;; when bc2 is tiny; the quotient is then 0.
;;; Data outside the vector limits costs more than plain scalar code, because the vector try comes first: about 0.94x
;;; for AdamW, 0.90x for a norm with one huge value per 1,024, and 0.83x for a row sum with a NaN (262,144 elements).
;;;
;;; Leaves with 256-bit code take and return only pointers and integers, and broadcast every constant and coefficient as
;;; integer bits. A float broadcast would load its lane with SSE code after YMM code, which made AdamW 3.4 times slower.
;;; All scalar float code is in other leaves, behind the compiler's vzeroupper. A loop body has at most one constant of
;;; its own, because the compiler moves several out in an order that changes from build to build.

;; Set the dispatch word. A nonzero off keeps every kernel scalar.
(def v256_optim_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Return 1 if the kernels use vectors, else 0.
(def v256_optim_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))

;; Return 1 if a span is not null and ends below 2^64.
(def- optim-span ((a u64) (bytes i64)) -> i64
  (return (if (and (!= a 0) (u>= (+ a bytes) a)) 1 0)))

;; Return 1 if two valid spans share no byte.
(def- optim-apart ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (if (or (u>= a (+ b bn)) (u>= b (+ a an)) (= an 0) (= bn 0)) 1 0)))

;; Return 1 for three valid, pairwise disjoint spans of n f32 elements.
(def- optim-spans ((a u64) (b u64) (c u64) (n i64)) -> i64
  (if (u> n 1073741824) (return 0))
  (let ((bytes i64 (* n 4)))
    (return (if (and (= (call-leaf optim-span a bytes) 1) (= (call-leaf optim-span b bytes) 1)
                     (= (call-leaf optim-span c bytes) 1) (= (call-leaf optim-apart a bytes b bytes) 1)
                     (= (call-leaf optim-apart a bytes c bytes) 1) (= (call-leaf optim-apart b bytes c bytes) 1)) 1 0))))

;; Return 0 for four valid, pairwise disjoint f32 spans, or -1 for a bad n, a bad address or any overlap.
(def v256_optim_check_overlap ((p (ptr f32)) (g (ptr f32)) (m (ptr f32)) (v (ptr f32)) (n i64)) -> i64
  (let ((a u64 (ptr-addr p)) (b u64 (ptr-addr g)) (c u64 (ptr-addr m)) (d u64 (ptr-addr v)) (bytes i64 (* n 4)))
    (return (if (and (= (call-leaf optim-spans a b c n) 1) (= (call-leaf optim-span d bytes) 1)
                     (= (call-leaf optim-apart a bytes d bytes) 1) (= (call-leaf optim-apart b bytes d bytes) 1)
                     (= (call-leaf optim-apart c bytes d bytes) 1)) 0 -1))))

;; ---- AdamW and RMSProp ----

;; AdamW from element i to n.
(def- optim-adam-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (i i64) (n i64)
                         (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (gain f32) (eps f32)) -> i64
  (while (< i n)
    (let* ((x f32 (load-f32 g i)) (a f32 (f32+ (f32* b1 (load-f32 m i)) (f32* c1 x)))
           (b f32 (f32+ (f32* b2 (load-f32 v i)) (f32* (f32* c2 x) x)))
           (den f32 (f32+ (f32* (f32-sqrt b) gain) eps)))
      (put-f32! m i a)
      (put-f32! v i b)
      (put-f32! p i (f32- (f32* decay (load-f32 p i)) (f32* step (f32/ a den)))))
    (set! i (+ i 1)))
  (return 0))

;; RMSProp from element i to n.
(def- optim-rms-scalar ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (i i64) (n i64)
                        (lr f32) (b f32) (c f32) (eps f32) (wd f32)) -> i64
  (let ((coupled i64 (f32-gt wd 0.0)))
    (while (< i n)
      (let* ((old f32 (load-f32 p i)) (x f32 (load-f32 g i)))
        (if (= coupled 1) (set! x (f32+ x (f32* wd old))))
        (let ((s f32 (f32+ (f32* b (load-f32 v i)) (f32* (f32* c x) x))))
          (put-f32! v i s)
          (put-f32! p i (f32- old (f32* lr (f32/ x (f32+ (f32-sqrt s) eps)))))))
      (set! i (+ i 1)))
    (return 0)))

;; Update both AdamW moments of whole groups of 8. k holds b1, b2, c1 and c2.
(def- optim-moments ((k (slice u8)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (i i64) (end i64)) -> i64
  (attrs avx2-fma)
  (if (< (len k) 16) (return -1))
  (let ((b1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 0))))
        (b2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 4))))
        (c1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 8))))
        (c2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 12)))))
    (while (< i end)
      (let ((x f32x8 (v256-loadu-f32 g i)))
        (v256-storeu-f32 m i (v256-add-f32 (v256-mul-f32 b1 (v256-loadu-f32 m i)) (v256-mul-f32 c1 x)))
        (v256-storeu-f32 v i (v256-add-f32 (v256-mul-f32 b2 (v256-loadu-f32 v i))
                                           (v256-mul-f32 (v256-mul-f32 c2 x) x))))
      (set! i (+ i 8)))
    (return 0)))

;; Update the RMSProp second moment of whole groups of 8. k holds alpha, 1 - alpha and wd.
(def- optim-squares ((k (slice u8)) (p (ptr f32)) (g (ptr f32)) (v (ptr f32 mut)) (i i64) (end i64) (coupled i64)) -> i64
  (attrs avx2-fma)
  (if (< (len k) 12) (return -1))
  (let ((b f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 0))))
        (c f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 4))))
        (wd f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 8)))))
    (while (< i end)
      (let ((x f32x8 (v256-loadu-f32 g i)))
        (if (= coupled 1) (set! x (v256-add-f32 x (v256-mul-f32 wd (v256-loadu-f32 p i)))))
        (v256-storeu-f32 v i (v256-add-f32 (v256-mul-f32 b (v256-loadu-f32 v i)) (v256-mul-f32 (v256-mul-f32 c x) x))))
      (set! i (+ i 8)))
    (return 0)))

;; Return 1 if optim-apply is exact for all groups from i to end: each v is in [+0, 2^40] and each |x| is 0 or in
;; [2^-95, 2^40]. k is that of optim-apply. A biased v compares as unsigned, and 2^31 - |x| is largest for the smallest
;; nonzero x, because it wraps for zeros.
(def- optim-screen ((k (slice u8)) (p (ptr f32)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64) (coupled i64)) -> i64
  (attrs avx2-fma)
  (if (< (len k) 24) (return 0))
  (let ((abs i32x8 (v256-set1-i32 0x7fffffff)) (flip i32x8 (v256-set1-i32 0x80000000))
        (wd f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 16))))
        (top i32x8 (v256-setzero-i256)) (low i32x8 (v256-set1-i32 0x80000000)) (vtop i32x8 (v256-set1-i32 0x80000000)))
    (while (< i end)
      (let ((x f32x8 (v256-loadu-f32 a i)))
        (if (= coupled 1) (set! x (v256-add-f32 x (v256-mul-f32 wd (v256-loadu-f32 p i)))))
        (let ((mag i32x8 (v256-and-i256 (v256-cast-f32->i256 x) abs)))
          (set! top (v256-max-i32 top mag))
          (set! low (v256-max-i32 low (v256-sub-i32 flip mag)))
          (set! vtop (v256-max-i32 vtop (v256-add-i32 (v256-cast-f32->i256 (v256-loadu-f32 v i)) flip)))))
      (set! i (+ i 8)))
    (let ((bad i32x8 (v256-or-i256 (v256-cmpgt-i32 vtop (v256-set1-i32 0xd3800000))
                                   (v256-or-i256 (v256-cmpgt-i32 top (v256-set1-i32 0x53800000))
                                                 (v256-cmpgt-i32 low (v256-set1-i32 0x70000000))))))
      (return (if (= (v256-movemask-i8 bad) 0) 1 0)))))

;; Apply p = decay * p - step * x / (sqrt(v) * gain + eps) to whole screened groups of 8. Here x is a, or a + wd * p if
;; coupled, and k holds step, decay, gain, eps, wd and gain * 2^-12. v256 has no packed root or divide, so both start
;; from an integer that negates (and for the root also halves) the exponent, and take one quadratic in y * y * v or
;; y * d. The estimates y are negative, which saves sign flips. Up to 8 divisors wait on the stack, because the two long
;; dependency chains in a row would fill the scheduler. The verifier wants constant stack offsets, hence the branches.
;;
;; The root of v * 2^24, which is never subnormal, gets one coupled step (relative error 1.3e-7) and a last correction
;; by its exact residual. A sweep over all 2^24 mantissas and exponent parities found every result correctly rounded.
;;
;; For the quotient, y = 1 / d has an error below 2^-24 relative, and q = x * y one below 1.5 ulp. The residual x - q * d
;; is exact, so q plus y times the residual misses x / d by less than 1.5 * 2^-24 ulp before its only rounding. The
;; distance of x / d from a rounding boundary is j * 2^-24 / d ulp for a mantissa d in [1, 2) and an integer j > 0, so
;; only j <= 3 can go wrong. A sweep over all d and all such x found no error. It fixed the last bits of the constants.
(def- optim-apply ((k (slice u8)) (p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64) (coupled i64)) -> i64
  (attrs avx2-fma)
  (local-buf den 256)
  (if (< (len k) 24) (return -1))
  (let ((step f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 0))))
        (decay f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 4))))
        (gain f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 20))))
        (eps f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 12))))
        (wd f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 16))))
        (half f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f000000)))
        (one f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f800000)))
        (scale f32x8 (v256-cast-i256->f32 (v256-set1-i32 0xcb800000))) ; -2^24
        (r3 i32x8 (v256-set1-i32 0x1f5fc000))
        (r2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3df1a4e8)))
        (r1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3f20001c)))
        (r0 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3fbe8794)))
        (q3 i32x8 (v256-set1-i32 0xff34ffcf))
        (q2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3ead1b68)))
        (q1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x3fba5fa3)))
        (q0 f32x8 (v256-cast-i256->f32 (v256-set1-i32 0x4005c39c))))
    (while (< i end)
      (let ((j i64 0)
            (stop i64 (if (< (- end i) 64) end (+ i 64)))
            (o i64 i))
        (while (< o stop)
          (let* ((c f32x8 (v256-mul-f32 (v256-loadu-f32 v o) scale))
                 (y f32x8 (v256-cast-i256->f32 (v256-sub-i32 r3 (v256-srli-i32 (v256-cast-f32->i256 c) 1))))
                 (r f32x8 (v256-mul-f32 c y))
                 (h f32x8 (v256-mul-f32 y half))
                 (w f32x8 (v256-mul-f32 r y))
                 (f f32x8 (v256-fmadd-f32 w (v256-fmadd-f32 w r2 r1) r0))
                 (r f32x8 (v256-mul-f32 r f))
                 (h f32x8 (v256-mul-f32 h f))
                 (e f32x8 (v256-fmadd-f32 r h half))
                 (r f32x8 (v256-fmadd-f32 r e r))
                 (h f32x8 (v256-fmadd-f32 h e h))
                 (r f32x8 (v256-fmadd-f32 (v256-fmadd-f32 r r c) h r))
                 (d f32x8 (v256-add-f32 (v256-mul-f32 r gain) eps)))
            (cond
              ((< j 4)
               (cond
                 ((< j 2)
                  (if (= j 0) (v256-storeu-f32 den 0 d) (v256-storeu-f32 den 32 d)))
                 ((= j 2) (v256-storeu-f32 den 64 d))
                 (t (v256-storeu-f32 den 96 d))))
              ((< j 6)
               (if (= j 4) (v256-storeu-f32 den 128 d) (v256-storeu-f32 den 160 d)))
              ((= j 6) (v256-storeu-f32 den 192 d))
              (t (v256-storeu-f32 den 224 d))))
          (set! j (+ j 1))
          (set! o (+ o 8)))
        (set! j 0)
        (while (< i stop)
          (let* ((d f32x8 (if (< j 4)
                            (if (< j 2)
                              (if (= j 0) (v256-loadu-f32 den 0) (v256-loadu-f32 den 32))
                              (if (= j 2) (v256-loadu-f32 den 64) (v256-loadu-f32 den 96)))
                            (if (< j 6)
                              (if (= j 4) (v256-loadu-f32 den 128) (v256-loadu-f32 den 160))
                              (if (= j 6) (v256-loadu-f32 den 192) (v256-loadu-f32 den 224)))))
                 (y f32x8 (v256-cast-i256->f32 (v256-sub-i32 q3 (v256-cast-f32->i256 d))))
                 (w f32x8 (v256-mul-f32 y d))
                 (f f32x8 (v256-fmadd-f32 w (v256-fmadd-f32 w q2 q1) q0))
                 (y f32x8 (v256-mul-f32 y f))
                 (y f32x8 (v256-fmadd-f32 (v256-fmadd-f32 d y one) y y))
                 (old f32x8 (v256-loadu-f32 p i)) (x f32x8 (v256-loadu-f32 a i)))
            (if (= coupled 1) (set! x (v256-add-f32 x (v256-mul-f32 wd old))))
            (let* ((q f32x8 (v256-mul-f32 x y)) (q f32x8 (v256-fmadd-f32 (v256-fmadd-f32 d q x) y q)))
              (v256-storeu-f32 p i (v256-add-f32 (v256-mul-f32 decay old) (v256-mul-f32 step q)))))
          (set! j (+ j 1))
          (set! i (+ i 8)))))
    (return 0)))

;; The same update with sqrtss and divss, for NaN, infinities and the extremes that the screen refuses.
(def- optim-apply-scalar ((p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64)
                          (step f32) (decay f32) (gain f32) (eps f32) (wd f32)) -> i64
  (while (< i end)
    (let ((old f32 (load-f32 p i)) (x f32 (load-f32 a i)))
      (if (= (f32-gt wd 0.0) 1) (set! x (f32+ x (f32* wd old))))
      (put-f32! p i (f32- (f32* decay old) (f32* step (f32/ x (f32+ (f32* (f32-sqrt (load-f32 v i)) gain) eps))))))
    (set! i (+ i 1)))
  (return 0))

;; Apply one tile of whole groups. If it fails the screen, its groups are screened one by one.
(def- optim-tile ((p (ptr f32 mut)) (a (ptr f32)) (v (ptr f32)) (i i64) (end i64)
                  (step f32) (decay f32) (gain f32) (eps f32) (wd f32)) -> i64
  (attrs avx2-fma)
  (local-buf k 32)
  (put-f32! k 0 step) (put-f32! k 4 decay) (put-f32! k 8 gain) (put-f32! k 12 eps) (put-f32! k 16 wd)
  (put-f32! k 20 (f32* gain 0.000244140625))
  (let ((coupled i64 (f32-gt wd 0.0)))
    (if (= (call-leaf optim-screen k p a v i end coupled) 1)
      (progn (call-leaf optim-apply k p a v i end coupled) (return 0)))
    (while (< i end)
      (if (= (call-leaf optim-screen k p a v i (+ i 8) coupled) 1)
        (call-leaf optim-apply k p a v i (+ i 8) coupled)
        (call-leaf optim-apply-scalar p a v i (+ i 8) step decay gain eps wd))
      (set! i (+ i 8)))
    (return 0)))

;; AdamW on whole groups of 8. Each tile of 256 elements stays in L1 between its passes.
(def- optim-adam-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (full i64)
                       (b1 f32) (b2 f32) (c1 f32) (c2 f32) (step f32) (decay f32) (gain f32) (eps f32)) -> i64
  (attrs avx2-fma)
  (local-buf k 16)
  (put-f32! k 0 b1) (put-f32! k 4 b2) (put-f32! k 8 c1) (put-f32! k 12 c2)
  (let ((i i64 0))
    (while (< i full)
      (let ((end i64 (if (< (- full i) 256) full (+ i 256))))
        (call-leaf optim-moments k g m v i end)
        (call-leaf optim-tile p m v i end step decay gain eps 0.0)
        (set! i end)))
    (return 0)))

;; RMSProp on whole groups of 8, in the same tiles.
(def- optim-rms-wide ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (full i64)
                      (lr f32) (b f32) (c f32) (eps f32) (wd f32)) -> i64
  (attrs avx2-fma)
  (local-buf k 16)
  (put-f32! k 0 b) (put-f32! k 4 c) (put-f32! k 8 wd)
  (let ((i i64 0))
    (while (< i full)
      (let ((end i64 (if (< (- full i) 256) full (+ i 256))))
        (call-leaf optim-squares k p g v i end (f32-gt wd 0.0))
        (call-leaf optim-tile p g v i end lr 1.0 1.0 eps wd)
        (set! i end)))
    (return 0)))

;; Return 1 if eps is in [2^-80, 2^20] and gain at most 2^10, which keeps every screened quotient normal.
(def- optim-divisor-ok ((eps f32) (gain f32)) -> i64
  (return (if (and (= (f32-ge eps 8.271806125530277e-25) 1) (= (f32-le eps 1048576.0) 1) (= (f32-le gain 1024.0) 1)) 1 0)))

;; AdamW: m' = b1 * m + (1 - b1) * g, v' = b2 * v + (1 - b2) * g^2 and
;; p' = (1 - lr * wd) * p - (lr / bc1) * m' / (sqrt(v' / bc2) + eps), with the caller's bias corrections.
;; Each complement and the decay factor are computed in f64 and rounded once.
(def v256_optim_adamw_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (v (ptr f32 mut)) (n i64)
                                (lr f32) (b1 f64) (b2 f64) (eps f32) (wd f32) (bc1 f32) (bc2 f32)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits b1) 0x3ff0000000000000) (!= (f64->bits b1) 0x8000000000000000))
          (and (u>= (f64->bits b2) 0x3ff0000000000000) (!= (f64->bits b2) 0x8000000000000000))
          (u>= (- (f32->bits eps) 1) 0x7f7fffff) (u>= (- (f32->bits bc1) 1) 0x3f800000)
          (u>= (- (f32->bits bc2) 1) 0x3f800000)) (return -1))
  (if (!= (call-leaf v256_optim_check_overlap p g m v n) 0) (return -1))
  (let ((rate f64 (f32->f64 lr)) (rest f64 (f64- 1.0 (f64* (f32->f64 lr) (f32->f64 wd)))))
    ;; The constant is the least f64 that rounds to an f32 infinity. Its product with bc1 is exact.
    (if (or (= (f64-ge rate (f64* 3.4028235677973366e38 (f32->f64 bc1))) 1) (= (f64-le rest -3.4028235677973366e38) 1))
      (return -1))
    (let ((step f32 (f32/ lr bc1)) (decay f32 (f64->f32 rest)) (gain f32 (f64->f32 (f64/ 1.0 (f64-sqrt (f32->f64 bc2)))))
          (a f32 (f64->f32 b1)) (b f32 (f64->f32 b2)) (c1 f32 (f64->f32 (f64- 1.0 b1)))
          (c2 f32 (f64->f32 (f64- 1.0 b2))) (i i64 0))
      (if (and (>= n 32) (= (call-leaf optim-divisor-ok eps gain) 1))
        (if (cpu-has-avx2-fma)
          (progn (set! i (bit-and n -8)) (call-leaf optim-adam-wide p g m v i a b c1 c2 step decay gain eps))))
      (return (call-leaf optim-adam-scalar p g m v i n a b c1 c2 step decay gain eps)))))

;; RMSProp without momentum or centering: d = g + wd * p, v' = alpha * v + (1 - alpha) * d^2 and
;; p' = p - lr * d / (sqrt(v') + eps). wd = 0 ignores the parameter in d even if it is not finite.
(def v256_optim_rmsprop_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (v (ptr f32 mut)) (n i64)
                                  (lr f32) (alpha f64) (eps f32) (wd f32)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits alpha) 0x3ff0000000000000) (!= (f64->bits alpha) 0x8000000000000000))
          (u>= (- (f32->bits eps) 1) 0x7f7fffff)) (return -1))
  (if (= (call-leaf optim-spans (ptr-addr p) (ptr-addr g) (ptr-addr v) n) 0) (return -1))
  (let ((b f32 (f64->f32 alpha)) (c f32 (f64->f32 (f64- 1.0 alpha))) (i i64 0))
    (if (and (>= n 32) (= (call-leaf optim-divisor-ok eps 1.0) 1))
      (if (cpu-has-avx2-fma)
        (progn (set! i (bit-and n -8)) (call-leaf optim-rms-wide p g v i lr b c eps wd))))
    (return (call-leaf optim-rms-scalar p g v i n lr b c eps wd))))

;; ---- SGD ----

;; SGD from element i to n. A zero wd or mu drops its term even if the operand is not finite.
(def- optim-sgd-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (i i64) (n i64) (lr f32) (mu f32) (wd f32)) -> i64
  (let ((coupled i64 (f32-gt wd 0.0)) (heavy i64 (f32-gt mu 0.0)))
    (while (< i n)
      (let ((w f32 (load-f32 p i)) (a f32 (load-f32 g i)))
        (if (= coupled 1) (set! a (f32+ a (f32* wd w))))
        (if (= heavy 1) (set! a (f32+ a (f32* mu (load-f32 m i)))))
        (put-f32! m i a)
        (put-f32! p i (f32- w (f32* lr a))))
      (set! i (+ i 1)))
    (return 0)))

;; The same operations on whole groups of 8. The rates arrive as f32 bits.
(def- optim-sgd-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (full i64) (lr i64) (mu i64) (wd i64)
                      (coupled i64) (heavy i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0) (l f32x8 (v256-cast-i256->f32 (v256-set1-i32 lr))) (u f32x8 (v256-cast-i256->f32 (v256-set1-i32 mu)))
        (d f32x8 (v256-cast-i256->f32 (v256-set1-i32 wd))))
    (while (< i full)
      (let ((w f32x8 (v256-loadu-f32 p i)) (a f32x8 (v256-loadu-f32 g i)))
        (if (= coupled 1) (set! a (v256-add-f32 a (v256-mul-f32 d w))))
        (if (= heavy 1) (set! a (v256-add-f32 a (v256-mul-f32 u (v256-loadu-f32 m i)))))
        (v256-storeu-f32 m i a)
        (v256-storeu-f32 p i (v256-sub-f32 w (v256-mul-f32 l a))))
      (set! i (+ i 8)))
    (return 0)))

;; SGD with coupled weight decay: m' = mu * m + (g + wd * p) and p' = p - lr * m'.
(def v256_optim_sgd_momentum_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                                  (lr f32) (mu f32) (wd f32)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u> (f32->bits mu) 0x3f800000) (!= (f32->bits mu) 0x80000000))) (return -1))
  (if (= (call-leaf optim-spans (ptr-addr p) (ptr-addr g) (ptr-addr m) n) 0) (return -1))
  (let ((i i64 0))
    (if (>= n 8)
      (if (cpu-has-avx2-fma)
        (progn (set! i (bit-and n -8))
               (call-leaf optim-sgd-wide p g m i (f32->bits lr) (f32->bits mu) (f32->bits wd) (f32-gt wd 0.0) (f32-gt mu 0.0)))))
    (return (call-leaf optim-sgd-scalar p g m i n lr mu wd))))

;; ---- Lion ----

;; Lion from element i to n. The sign of either zero is +0, and a NaN stays one.
(def- optim-lion-scalar ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (i i64) (n i64)
                         (lr f32) (b1 f32) (b2 f32) (c1 f32) (c2 f32) (decay f32)) -> i64
  (while (< i n)
    (let* ((x f32 (load-f32 g i)) (old f32 (load-f32 m i)) (u f32 (f32+ (f32* b1 old) (f32* c1 x)))
           (mag i64 (bit-and (f32->bits u) 0x7fffffff))
           (s f32 (bits->f32 (bit-or (bit-and (f32->bits u) 0x80000000) 0x3f800000))))
      (if (= mag 0) (set! s 0.0))
      (if (> mag 0x7f800000) (set! s u))
      (put-f32! m i (f32+ (f32* b2 old) (f32* c2 x)))
      (put-f32! p i (f32- (f32* decay (load-f32 p i)) (f32* lr s))))
    (set! i (+ i 1)))
  (return 0))

;; The same update on whole groups of 8. k holds lr, b1, b2, c1, c2 and decay.
(def- optim-lion-groups ((k (slice u8)) (p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (full i64)) -> i64
  (attrs avx2-fma)
  (if (< (len k) 24) (return -1))
  (let ((i i64 0) (lr f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 0))))
        (b1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 4))))
        (b2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 8))))
        (c1 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 12))))
        (c2 f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 16))))
        (decay f32x8 (v256-cast-i256->f32 (v256-set1-i32 (load-u32 k 20))))
        (abs i32x8 (v256-set1-i32 0x7fffffff)) (one i32x8 (v256-set1-i32 0x3f800000))
        (zero i32x8 (v256-setzero-i256)) (inf i32x8 (v256-set1-i32 0x7f800000)))
    (while (< i full)
      (let* ((x f32x8 (v256-loadu-f32 g i)) (old f32x8 (v256-loadu-f32 m i))
             (u i32x8 (v256-cast-f32->i256 (v256-add-f32 (v256-mul-f32 b1 old) (v256-mul-f32 c1 x))))
             (mag i32x8 (v256-and-i256 u abs))
             (s i32x8 (v256-and-i256 (v256-or-i256 (v256-andnot-i256 abs u) one)
                                     (v256-cmpgt-i32 mag zero)))
             (s i32x8 (v256-or-i256 s (v256-cmpgt-i32 mag inf))))
        (v256-storeu-f32 m i (v256-add-f32 (v256-mul-f32 b2 old) (v256-mul-f32 c2 x)))
        (v256-storeu-f32 p i (v256-sub-f32 (v256-mul-f32 decay (v256-loadu-f32 p i))
                                           (v256-mul-f32 lr (v256-cast-i256->f32 s)))))
      (set! i (+ i 8)))
    (return 0)))

;; Put the coefficients where the vector leaf reads them.
(def- optim-lion-wide ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (full i64)
                       (lr f32) (b1 f32) (b2 f32) (c1 f32) (c2 f32) (decay f32)) -> i64
  (attrs avx2-fma)
  (local-buf k 32)
  (put-f32! k 0 lr) (put-f32! k 4 b1) (put-f32! k 8 b2) (put-f32! k 12 c1) (put-f32! k 16 c2) (put-f32! k 20 decay)
  (return (call-leaf optim-lion-groups k p g m full)))

;; Lion with decoupled weight decay: p' = (1 - lr * wd) * p - lr * sign(b1 * m + (1 - b1) * g) and
;; then m' = b2 * m + (1 - b2) * g.
(def v256_optim_lion_step_f32 ((p (ptr f32 mut)) (g (ptr f32)) (m (ptr f32 mut)) (n i64)
                               (lr f32) (b1 f64) (b2 f64) (wd f32)) -> i64
  (if (or (and (u> (f32->bits lr) 0x7f7fffff) (!= (f32->bits lr) 0x80000000))
          (and (u> (f32->bits wd) 0x7f7fffff) (!= (f32->bits wd) 0x80000000))
          (and (u>= (f64->bits b1) 0x3ff0000000000000) (!= (f64->bits b1) 0x8000000000000000))
          (and (u>= (f64->bits b2) 0x3ff0000000000000) (!= (f64->bits b2) 0x8000000000000000))) (return -1))
  (if (= (call-leaf optim-spans (ptr-addr p) (ptr-addr g) (ptr-addr m) n) 0) (return -1))
  (let ((rest f64 (f64- 1.0 (f64* (f32->f64 lr) (f32->f64 wd)))) (i i64 0))
    (if (= (f64-le rest -3.4028235677973366e38) 1) (return -1))
    (let ((decay f32 (f64->f32 rest)) (a f32 (f64->f32 b1)) (b f32 (f64->f32 b2))
          (c1 f32 (f64->f32 (f64- 1.0 b1))) (c2 f32 (f64->f32 (f64- 1.0 b2))))
      (if (>= n 8)
        (if (cpu-has-avx2-fma)
          (progn (set! i (bit-and n -8)) (call-leaf optim-lion-wide p g m i lr a b c1 c2 decay))))
      (return (call-leaf optim-lion-scalar p g m i n lr a b c1 c2 decay)))))

;; ---- Gradient clipping ----

;; Sum of squares in f64, where the square of an f32 is exact and cannot overflow.
(def- optim-square-scalar ((x (ptr f32)) (i i64) (end i64)) -> f64
  (let ((acc f64 0.0))
    (while (< i end)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! acc (f64+ acc (f64* v v))))
      (set! i (+ i 1)))
    (return acc)))

;; Square blocks of 256 values in f32 and add their 8 lane sums in f64. out gets 4 partial f64 sums. Return 1, or 0 for a
;; block that is neither all zero nor has its largest magnitude in [2^-40, 2^59]. Inside that range nothing overflows and lost tiny squares are below 1e-18 relative. A square sees at most 12 f32
;; roundings. Nonnegative finite f32 bits, moved to the top of an f64, are the value times 2^-896.
(def- optim-square-blocks ((x (ptr f32)) (i i64) (end i64) (out (slice u8 mut))) -> i64
  (attrs avx2-fma)
  (if (< (len out) 32) (return 0))
  (let ((sum f64x4 (v256-setzero-f64)) (ok i64 1) (abs i32x8 (v256-set1-i32 0x7fffffff))
        (huge i32x8 (v256-set1-i32 0x5d000000)) (tiny i32x8 (v256-set1-i32 0x2b7fffff))
        (up f64x4 (v256-cast-i256->f64 (v256-set1-i64 0x77f0000000000000))))
    (while (and (= ok 1) (< i end))
      (let ((stop i64 (if (< (- end i) 256) end (+ i 256))) (j i64 i) (top i32x8 (v256-cast-f32->i256 (v256-setzero-f32))))
        (while (< j stop)
          (set! top (v256-max-i32 top (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 x j)) abs)))
          (set! j (+ j 8)))
        (if (or (!= (v256-movemask-i8 (v256-cmpgt-i32 top huge)) 0)
                (and (= (v256-movemask-i8 (v256-cmpgt-i32 top tiny)) 0)
                     (!= (v256-movemask-i8 (v256-cmpgt-i32 top (v256-cast-f32->i256 (v256-setzero-f32)))) 0)))
          (set! ok 0)
          (let ((a f32x8 (v256-setzero-f32)) (b f32x8 (v256-setzero-f32))
                (c f32x8 (v256-setzero-f32)) (d f32x8 (v256-setzero-f32)))
            (while (<= (+ i 32) stop)
              (let ((u f32x8 (v256-loadu-f32 x i)) (v f32x8 (v256-loadu-f32 x (+ i 8)))
                    (w f32x8 (v256-loadu-f32 x (+ i 16))) (y f32x8 (v256-loadu-f32 x (+ i 24))))
                (set! a (v256-fmadd-f32 u u a))
                (set! b (v256-fmadd-f32 v v b))
                (set! c (v256-fmadd-f32 w w c))
                (set! d (v256-fmadd-f32 y y d)))
              (set! i (+ i 32)))
            (while (< i stop)
              (let ((u f32x8 (v256-loadu-f32 x i))) (set! a (v256-fmadd-f32 u u a)))
              (set! i (+ i 8)))
            (let ((s i64x4 (v256-cast-f32->i256 (v256-add-f32 (v256-add-f32 a b) (v256-add-f32 c d)))))
              (set! sum (v256-fmadd-f64 (v256-cast-i256->f64 (v256-srli-i64 (v256-slli-i64 s 32) 3)) up sum))
              (set! sum (v256-fmadd-f64 (v256-cast-i256->f64 (v256-slli-i64 (v256-srli-i64 s 32) 29)) up sum)))))))
    (v256-storeu-f64 out 0 sum)
    (return ok)))

;; Sum of squares of whole groups of 8, or -1 if f32 cannot hold some block.
(def- optim-square-wide ((x (ptr f32)) (i i64) (end i64)) -> f64
  (attrs avx2-fma)
  (local-buf part 32)
  (if (= (call-leaf optim-square-blocks x i end part) 0) (return -1.0))
  (return (f64+ (f64+ (load-f64 part 0) (load-f64 part 8)) (f64+ (load-f64 part 16) (load-f64 part 24)))))

;; Sum of squares of n values. Stretches of 1024 values that f32 cannot hold, and the last n mod 8, are done in f64.
(def- optim-norm-wide ((x (ptr f32)) (n i64)) -> f64
  (attrs avx2-fma)
  (let ((i i64 0) (sum f64 0.0))
    (while (<= (+ i 8) n)
      (let* ((end i64 (if (< (- n i) 1024) (bit-and n -8) (+ i 1024))) (part f64 (call-leaf optim-square-wide x i end)))
        (if (= (f64-lt part 0.0) 1) (set! part (call-leaf optim-square-scalar x i end)))
        (set! sum (f64+ sum part))
        (set! i end)))
    (return (f64+ sum (call-leaf optim-square-scalar x i n)))))

;; Write the squared L2 norm to a disjoint f64 cell. Empty input writes +0.
(def v256_optim_l2_norm_sq_f32 ((x (ptr f32)) (n i64) (out (ptr f64 mut))) -> i64
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr out)) (bytes i64 (* n 4)))
    (if (or (u> n 1073741824) (= (call-leaf optim-span a bytes) 0) (= (call-leaf optim-span b 8) 0)
            (= (call-leaf optim-apart a bytes b 8) 0)) (return -1)))
  (if (>= n 32)
    (if (cpu-has-avx2-fma) (progn (put-f64! out 0 (call-leaf optim-norm-wide x n)) (return 0))))
  (put-f64! out 0 (call-leaf optim-square-scalar x 0 n))
  (return 0))

;; Multiply elements i to n by s.
(def- optim-scale-scalar ((x (ptr f32 mut)) (i i64) (n i64) (s f32)) -> i64
  (while (< i n)
    (put-f32! x i (f32* (load-f32 x i) s))
    (set! i (+ i 1)))
  (return 0))

;; Multiply whole groups of 8 by the f32 with bits s.
(def- optim-scale-wide ((x (ptr f32 mut)) (full i64) (s i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0) (a f32x8 (v256-cast-i256->f32 (v256-set1-i32 s))))
    (while (<= (+ i 32) full)
      (v256-storeu-f32 x i (v256-mul-f32 (v256-loadu-f32 x i) a))
      (v256-storeu-f32 x (+ i 8) (v256-mul-f32 (v256-loadu-f32 x (+ i 8)) a))
      (v256-storeu-f32 x (+ i 16) (v256-mul-f32 (v256-loadu-f32 x (+ i 16)) a))
      (v256-storeu-f32 x (+ i 24) (v256-mul-f32 (v256-loadu-f32 x (+ i 24)) a))
      (set! i (+ i 32)))
    (while (< i full)
      (v256-storeu-f32 x i (v256-mul-f32 (v256-loadu-f32 x i) a))
      (set! i (+ i 8)))
    (return 0)))

;; Apply a finite nonnegative clip factor in place. A factor of 0 still turns infinities into NaN.
(def v256_optim_scale_inplace_f32 ((x (ptr f32 mut)) (n i64) (s f32)) -> i64
  (if (or (u> n 1073741824) (and (u> (f32->bits s) 0x7f7fffff) (!= (f32->bits s) 0x80000000))
          (= (call-leaf optim-span (ptr-addr x) (* n 4)) 0)) (return -1))
  (let ((i i64 0))
    (if (>= n 8)
      (if (cpu-has-avx2-fma)
        (progn (set! i (bit-and n -8)) (call-leaf optim-scale-wide x i (f32->bits s)))))
    (return (call-leaf optim-scale-scalar x i n s))))

;; ---- Row reductions ----

;; Left-to-right f64 sum of one row, rounded once to f32. Any NaN becomes the canonical one.
(def- optim-row-sum ((x (ptr f32)) (i i64) (end i64)) -> f32
  (let ((a f64 0.0))
    (while (< i end)
      (set! a (f64+ a (f32->f64 (load-f32 x i))))
      (set! i (+ i 1)))
    (return (if (= (f64-eq a a) 1) (f64->f32 a) (bits->f32 0x7fc00000)))))

;; Add the values from i to end, at least 8 in all from the row's start, in f64. out gets 4 partial sums at byte 0. The
;; lane maxima of |x| at 32 and of 2^32 - |x| for nonzero x at 64, both as f32 bits, continue from their values in out.
;; The last group overlaps the one before, with +0 in place of the values already added. For that, out holds the lane
;; numbers at 96. The bits below the sign of a finite f32, moved to the top of an f64, are its magnitude times 2^-896.
(def- optim-sum-block ((x (ptr f32)) (i i64) (end i64) (out (slice u8 mut))) -> i64
  (attrs avx2-fma)
  (if (< (len out) 128) (return -1))
  (let* ((a f64x4 (v256-setzero-f64)) (b f64x4 (v256-setzero-f64)) (abs i32x8 (v256-set1-i32 0x7fffffff))
         (flip i32x8 (v256-set1-i32 0x80000000)) (top i32x8 (v256-loadu-i256 out 32))
         (low i32x8 (v256-xor-i256 (v256-loadu-i256 out 64) flip))
         (rest i32x8 (v256-cmpgt-i32 (v256-loadu-i256 out 96) (v256-set1-i32 (- 7 (bit-and (- end i) 7)))))
         (body i64x4 (v256-set1-i64 0x0fffffffe0000000)) (sign i64x4 (v256-set1-i64 0x8000000000000000))
         (up f64x4 (v256-cast-i256->f64 (v256-set1-i64 0x77f0000000000000))) (last i64 (- end 8)))
    (while (< i end)
      (let* ((v i64x4 (v256-cast-f32->i256 (v256-loadu-f32 x (if (> i last) last i)))))
        (if (> i last) (set! v (v256-and-i256 v rest)))
        (let* ((w i64x4 (v256-slli-i64 v 32)) (mag i32x8 (v256-and-i256 v abs)))
          (set! top (v256-max-i32 top mag))
          (set! low (v256-max-i32 low (v256-sub-i32 flip mag)))
          (set! a (v256-fmadd-f64 (v256-cast-i256->f64 (v256-or-i256 (v256-and-i256 (v256-srli-i64 v 3) body)
                                                                     (v256-and-i256 v sign))) up a))
          (set! b (v256-fmadd-f64 (v256-cast-i256->f64 (v256-or-i256 (v256-and-i256 (v256-srli-i64 w 3) body)
                                                                     (v256-and-i256 w sign))) up b))))
      (set! i (+ i 8)))
    (v256-storeu-f64 out 0 (v256-add-f64 a b))
    (v256-storeu-i256 out 32 top)
    (v256-storeu-i256 out 64 (v256-xor-i256 low flip))
    (return 0)))

;; Larger of two integers.
(def- optim-max ((a i64) (b i64)) -> i64 (return (if (> a b) a b)))

;; Largest of 8 unsigned words.
(def- optim-largest ((b (slice u8))) -> i64
  (if (< (len b) 32) (return 0))
  (let ((a i64 (call-leaf optim-max (load-u32 b 0) (load-u32 b 4))) (c i64 (call-leaf optim-max (load-u32 b 8) (load-u32 b 12)))
        (d i64 (call-leaf optim-max (load-u32 b 16) (load-u32 b 20))) (e i64 (call-leaf optim-max (load-u32 b 24) (load-u32 b 28))))
    (return (call-leaf optim-max (call-leaf optim-max a c) (call-leaf optim-max d e)))))

;; The scalar sum of at least 96 values, computed 8 lanes at a time, if it provably rounds to the same f32, or else NaN.
;;
;; Let M be the largest magnitude, P the largest |sum| after any block of 512 and u = 2^-53. Every prefix of the row
;; is within R = P + 512 * M, so the scalar sum of n values is within n * u * R of the exact one. Here a value sees at
;; most 64 additions in its lane and 3 more in its block, in all n * 67 * u * M, and then n / 512 + 1 blocks add one
;; rounding of at most u * R each. Both errors together stay below 1.2 * n * u * R, so err = 2 * n * u * R leaves room
;; for rounding err itself.
;;
;; Every value is a multiple of q, the last place of the smallest nonzero one. If R <= 2^52 * q then both sums are
;; exact and err is 0, which also settles ties.
(def- optim-row-sum-wide ((x (ptr f32)) (start i64) (end i64)) -> f32
  (attrs avx2-fma)
  (local-buf s 128)
  (put-u32! s 100 1) (put-u32! s 104 2) (put-u32! s 108 3) (put-u32! s 112 4)
  (put-u32! s 116 5) (put-u32! s 120 6) (put-u32! s 124 7)
  (let ((i i64 start) (sum f64 0.0) (reach f64 0.0) (top i64 0) (far i64 0))
    (while (< i end)
      (let ((stop i64 (if (< (- end i) 512) end (+ i 512))))
        (call-leaf optim-sum-block x i stop s)
        (set! sum (f64+ sum (f64+ (f64+ (load-f64 s 0) (load-f64 s 8)) (f64+ (load-f64 s 16) (load-f64 s 24)))))
        (set! reach (f64-max reach (f64-abs sum)))
        (set! i stop)))
    (let ((t0 (slice u8) (slice-sub s 32 32))) (set! top (call-leaf optim-largest t0)))
    (let ((t1 (slice u8) (slice-sub s 64 32))) (set! far (call-leaf optim-largest t1)))
    (if (= top 0) (return 0.0))
    (if (< top 0x7f800000)
      (let* ((span f64 (f64+ reach (f64* 512.0 (f32->f64 (bits->f32 top)))))
             ;; 2^52 * q, where q is 2^(e - 150) for the biased exponent e of the smallest value, or 2^-149 if e = 0.
             (limit f64 (bits->f64 (shl (+ (call-leaf optim-max 1 (shr (- 0x100000000 far) 23)) 925) 52)))
             (err f64 (if (= (f64-le span limit) 1) 0.0
                        (f64* (f64* (i64->f64 (- end start)) 2.220446049250313e-16) span))))
        ;; Neither bound may round to an infinity, which would raise OVERFLOW.
        (if (= (f64-lt (f64+ (f64-abs sum) err) 3.4028235677973366e38) 1)
          (let ((below f32 (f64->f32 (f64- sum err))) (above f32 (f64->f32 (f64+ sum err))))
            (if (= (f32->bits below) (f32->bits above)) (return below))))))
    (return (bits->f32 0x7fc00000))))

;; Keys of a row of at least 8 values. Negative floats with their magnitude bits flipped order as signed integers, -0
;; below +0 and NaN outside the infinities. out gets the lane maxima of the unsigned key at byte 0 and of its complement
;; at 32. The last group overlaps the one before instead of leaving a tail.
(def- optim-keys ((x (ptr f32)) (i i64) (end i64) (out (slice u8 mut))) -> i64
  (attrs avx2-fma)
  (if (< (len out) 64) (return -1))
  (let ((last i64 (- end 8)) (top i32x8 (v256-set1-i32 0x80000000)) (low i32x8 (v256-set1-i32 0x7fffffff)))
    (while (< i end)
      (if (> i last) (set! i last))
      (let* ((v i32x8 (v256-cast-f32->i256 (v256-loadu-f32 x i)))
             (key i32x8 (v256-xor-i256 v (v256-srli-i32 (v256-cmpgt-i32 (v256-setzero-i256) v) 1))))
        (set! top (v256-max-i32 top key))
        (set! low (v256-min-i32 low key)))
      (set! i (+ i 8)))
    (v256-storeu-i256 out 0 (v256-xor-i256 top (v256-set1-i32 0x80000000)))
    (v256-storeu-i256 out 32 (v256-xor-i256 low (v256-set1-i32 0x7fffffff)))
    (return 0)))

;; Extreme of one row in scalar code. Equal values share their bits unless they are zeros of both signs.
(def- optim-row-extreme ((x (ptr f32)) (i i64) (end i64) (op i64)) -> f32
  (let ((a f32 (bits->f32 (if (= op 1) 0xff800000 0x7f800000))))
    (while (< i end)
      (let ((v f32 (load-f32 x i)))
        (if (= (f32-eq v v) 0) (return (bits->f32 0x7fc00000)))
        (cond
          ((= (f32-eq a v) 1)
           (set! a (bits->f32 (if (= op 1) (bit-and (f32->bits a) (f32->bits v))
                                (bit-or (f32->bits a) (f32->bits v))))))
          ((= op 1) (set! a (f32-max a v)))
          (else (set! a (f32-min a v)))))
      (set! i (+ i 1)))
    (return a)))

;; Extreme of one row of at least 8 values. A key is the bits of a nonnegative float plus 2^31, or the complement of
;; those of a negative one, and below is the complement of the smallest key.
(def- optim-row-extreme-wide ((x (ptr f32)) (start i64) (end i64) (op i64)) -> f32
  (attrs avx2-fma)
  (local-buf s 64)
  (call-leaf optim-keys x start end s)
  (let ((top i64 0) (below i64 0))
    (let ((t0 (slice u8) (slice-sub s 0 32))) (set! top (call-leaf optim-largest t0)))
    (let ((t1 (slice u8) (slice-sub s 32 32))) (set! below (call-leaf optim-largest t1)))
    (if (or (> top 0xff800000) (> below 0xff800000)) (return (bits->f32 0x7fc00000)))
    (let ((key i64 (if (= op 1) top (- 0xffffffff below))))
      (return (bits->f32 (if (< key 0x80000000) (- 0xffffffff key) (- key 0x80000000)))))))

;; Reduce rows of at least 96 values for a sum, or 40 for an extreme. An unproven sum takes the scalar loop.
(def- optim-rows-wide ((x (ptr f32)) (out (ptr f32 mut)) (rows i64) (cols i64) (op i64)) -> i64
  (attrs avx2-fma)
  (let ((row i64 0) (start i64 0))
    (while (< row rows)
      (let* ((end i64 (+ start cols))
             (r f32 (if (= op 0) (call-leaf optim-row-sum-wide x start end) (call-leaf optim-row-extreme-wide x start end op))))
        (if (and (= op 0) (= (f32-eq r r) 0)) (set! r (call-leaf optim-row-sum x start end)))
        (put-f32! out row r)
        (set! start end))
      (set! row (+ row 1)))
    (return 0)))

;; Reduce each of rows contiguous rows of cols f32 values to one f32: op 0 sum, 1 max, 2 min.
;; Zero columns give a sum of +0 and leave the output of max and min unchanged.
(def v256_optim_reduce_rows_f32 ((x (ptr f32)) (out (ptr f32 mut)) (rows i64) (cols i64) (op i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> op 2)) (return -1))
  (let ((n i64 (* rows cols)) (a u64 (ptr-addr x)) (b u64 (ptr-addr out)))
    (if (or (> n 1073741824) (= (call-leaf optim-span a (* n 4)) 0) (= (call-leaf optim-span b (* rows 4)) 0)
            (= (call-leaf optim-apart a (* n 4) b (* rows 4)) 0)) (return -1)))
  (if (and (= cols 0) (!= op 0)) (return 0))
  (if (>= cols (if (= op 0) 96 40))
    (if (cpu-has-avx2-fma) (return (call-leaf optim-rows-wide x out rows cols op))))
  (let ((row i64 0) (start i64 0))
    (while (< row rows)
      (let ((end i64 (+ start cols)))
        (put-f32! out row (if (= op 0) (call-leaf optim-row-sum x start end) (call-leaf optim-row-extreme x start end op)))
        (set! start end))
      (set! row (+ row 1)))
    (return 0)))
