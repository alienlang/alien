;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_pool.als -- v256 (AVX2 + FMA3) pooling, bilinear resize, channel normalize
;;;
;;; Freestanding Typed Alien-S: no heap, no libc, no shipped static or atomic state except one 8-byte
;;; compiler-owned word (xa_cpu_avx2_fma in .bss) written once by v256_pool_init through cpu-features-init!.
;;; The kernel never reads the environment; the host reads ALIEN_NO_AVX2 and passes the switch value to
;;; v256_pool_init. Zero undefined symbols: nm -u is empty. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_pool.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v256_pool.als.o
;;; It also builds at -O1 and -Os on x86-64-linux and x86-64-none without --allow-static-mut. Verifying that
;;; is the job of tests/ml/rt_aln/simd_v256/test_simd_v256_pool.aln, which links the object with -Wl,-z,defs.
;;; Verified object sizes (measured from the build; the suite prints every size it builds): -O1 19808
;;; bytes, -O2 20936 bytes, -Os 19016 bytes on x86-64-linux, identical on x86-64-none, with nm -u empty.
;;;
;;; Dispatch: each kernel takes its v256 (cpu-has-avx2-fma) path when CPUID plus XGETBV report AVX2, FMA and
;;; OSXSAVE YMM state, and the work is wide enough. Pooling uses the 8-lane vector cell only when the window
;;; width kw is at least 8, and resize uses the 8-cell vector block only when the output row width wout is at
;;; least 8. A 2x2, 3x3 or 7x7 pooling window, or a narrower resize row, therefore runs the exact scalar
;;; path at 1.0x on every CPU; the header and the test benchmark state this openly, and the benchmark times
;;; an 8x8 window (real AVX2 vector pooling) separately from a 2x2 window (explicitly a scalar window). The
;;; host must call v256_pool_init once with the ALIEN_NO_AVX2 switch before any kernel. Until then
;;; (cpu-has-avx2-fma) is 0 and kernels run scalar only. ALIEN_V256_ZERO_PROBE=1 is honored by the test
;;; probe, which then reports no hardware while the kernels still run scalar and exit 0.
;;; Kernels share no state, so independent output ranges may run on many threads. Splits must respect the
;;; shapes: pooling and resize splits on whole output cells are bit-identical inside one dispatch path,
;;; because every cell is computed independently; normalize splits on whole planes are bit-identical.
;;; Composing one range from the vector path and the same range from the scalar path is bit-identical for
;;; normalize, and within the error bounds below for the other kernels.
;;;
;;; Layouts, all row-major f32, pointers need no alignment:
;;;   - AvgPool/MaxPool: src is [c, hin, win], dst is [c, hout, wout] with kh, kw the window, sh, sw the
;;;     stride and ph, pw the zero padding. Only floor mode exists: hout = (hin + 2*ph - kh) / sh + 1 with
;;;     integer division, and likewise for wout; a mismatched hout or wout is rejected. A window with no
;;;     valid element (a window that falls only on padding, which happens when hin is 0 or win is 0 while
;;;     hout or wout is positive, or when ph >= kh or pw >= kw) is rejected with -1 before any write, by
;;;     the all-padding check below.
;;;   - Resize bilinear: src is [c, hin, win], dst is [c, hout, wout], align_corners = 0 (PyTorch default).
;;;     The source coordinate is (idx + 0.5) * (in / out) - 0.5, clamped to [0, in - 1], split into floor
;;;     and fraction. The caller also provides scratch, a disjoint byte buffer of at least 160 bytes used
;;;     as the vector gather temp copy (40 f32 lanes: four 8-neighbor rows plus 8 fractions).
;;;   - Normalize: src and dst are [c, n] with n the plane length, means and invstds are [c]. Each element
;;;     is (x - mean[ch]) * invstd[ch], subtract first. dst may equal src exactly, meaning in-place normalize.
;;;
;;; Contract: every entry point checks every argument first, even when a dimension is 0. It returns -1 before
;;; any write if a dimension is negative or above 2^30, if a pointer is NULL, if a non-empty byte range
;;; wraps past 2^64 (checked through the overlap helper before any dim == 0 early return, so a wrapping
;;; range is rejected even when the other range is empty), if a total element count exceeds 2^30 even when
;;; each dimension passes, if a pooling stride or window is below 1, if hout or wout does not match the
;;; formula, if the shape is all-padding (hin is 0 or win is 0 while hout or wout is positive, or ph >= kh
;;; or pw >= kw), or if the destination overlaps an input beyond the exact in-place case below. Valid high
;;; addresses at or above 2^63 are accepted on x86-64-none; only NULL and wrapping ranges are rejected.
;;; Overlap uses the unsigned byte-range test v256_pool_check_overlap, which also reports 1 for a range
;;; that wraps past 2^64 and 0 for two empty ranges, and it runs even when the work itself is empty. 0 means
;;; success. Empty work (a zero channel count or zero output extent, with a non-padding shape) returns 0
;;; and writes nothing. No access leaves an operand: v256 has no masked loads, so every vector load is fully
;;; inside its row or plane and tails are scalar loops.
;;;
;;; Overlap: AvgPool, MaxPool and Resize allow no overlap at all, including dst == src. Resize also rejects
;;; any overlap of the 160-byte scratch range with dst or src. Normalize allows dst == src as the exact same
;;; pointer, and rejects any other overlap of dst with src, with means, or with invstds. Means and invstds
;;; may overlap src when dst is disjoint from all of them, because they are only read. Resize rejects
;;; scratch-len below 160.
;;;
;;; Numeric contract (measured by the suite sweep over the shapes and inputs listed in the test, 1..19,
;;; 31..33, 63..65, 127, 257 and long planes; RN is the caller rounding mode, default round-to-nearest, no
;;; DAZ/FTZ assumed):
;;;   - Normalize is bit-exact between the vector and scalar paths for every finite result: both compute the
;;;     f32 subtract and the f32 multiply, which are correctly rounded per element under RN. A non-finite f32
;;;     result is recomputed per lane in f64 as (f64(x) - f64(mean)) * f64(invstd) and rounded once to f32,
;;;     identically on both paths, so NaN and Inf bits match as well (any NaN is the canonical quiet NaN
;;;     0x7fc00000 after that rounding). Before any f32 subtract the kernel compares |x - mean| in f64
;;;     against FLT_MAX and computes the f64 result directly when the subtract would leave the f32 range, so
;;;     an overflowing f32 subtract never raises a spurious FE_OVERFLOW. Subnormal results follow RN with no
;;;     flush added by the kernel: the measured absolute error against an f64 oracle is 0 for finite results
;;;     by the bit-exactness above.
;;;   - MaxPool is exact between the paths for every finite non-zero result (max is exact in IEEE), within
;;;     one signed zero: -0.0 and +0.0 compare equal and the suite accepts either sign. NaN propagation
;;;     matches PyTorch: any NaN in the window gives a canonical quiet NaN; vector vmax would return the
;;;     other operand, so the vector leaf detects NaN lanes with an integer exponent compare (abs bits >
;;;     0x7f800000) and ORs them, and never relies on vmax for NaN. The f64 scalar path uses the same rule,
;;;     so both paths agree. No FE flags are raised: max performs no additions, multiplications or divisions
;;;     at all, only integer bit tests and float compares, and a quiet NaN never trips an armed trap.
;;;   - AvgPool divides by kh * kw (PyTorch count_include_pad = true) after summing valid window elements
;;;     with padded zeros. Any NaN in the window gives a canonical quiet NaN; Inf plus -Inf gives NaN;
;;;     otherwise Inf gives Inf by the sign of the infinity. The scalar path sums in f64 in row-major order
;;;     and rounds once to f32, tracking NaN and infinities by integer bit tests and never adding them to
;;;     the sum, so no FE flag is set for any input. The vector path pre-scans the window with integer ops
;;;     only (largest |x| and any non-finite lane); a window with a non-finite element, or with
;;;     max|x| * kh * kw above 2^120, takes the exact scalar f64 cell, so the f32 lane partial sums (each at
;;;     most 2^121 in magnitude) never overflow. Otherwise the f32 pass sums with 8 lanes, flushing the
;;;     8-lane horizontal sum to an f64 accumulator every 256 window elements, and also accumulates S, the
;;;     sum of |x| in f64. The proven f32 rounding bound on the average is 2^-18 * S / N with N = kh * kw
;;;     and S the sum of |x| (each of the at most N f32 adds rounds by at most 2^-24 of the running
;;;     magnitude, bounded by S, divided by N since we bound the average, not the sum, with room for the
;;;     horizontal reductions). Whenever that bound exceeds 2^-15 * (1 + |result|) the cell is recomputed
;;;     exactly in f64, so a vector result has |err| <= 2^-15 * (1 + |result|) and a recomputed result is
;;;     the exact f64 average rounded once. Wide ranges with large values still fall back to scalar: a
;;;     cancelling window such as [1e8, 1, -1e8] (whose exact average is 1/3) exceeds the bound and is
;;;     repaired exactly; the suite tests that on 1x32 and 1x256 planes.
;;;   - Resize bilinear is top = v00 + wx * (v01 - v00) and bot = v10 + wx * (v11 - v10) fused with one
;;;     rounding, then out = top + wy * (bot - top) fused, in f32 on the vector path. The scalar path
;;;     computes the same bilinear form in f64 with effective weights and rounds once to f32. Coordinates
;;;     and weights are computed in f64 and rounded to f32 for the vector path. The vector block checks the
;;;     four gathered neighbor vectors with integer ops: any non-finite lane, or a largest |v| above 2^120,
;;;     sends all 8 cells to the scalar f64 cell, so no f32 overflow can occur (the largest intermediate is
;;;     then below 2^123). Otherwise the proven error per cell is at most 2^-20 * max|v| + 2^-149 (the f32
;;;     weight rounding of at most 2^-24 each, the fused multiply-add rounding, the final rounding, and one
;;;     f32 subnormal step, in terms of the largest neighbor value). Whenever that bound exceeds 2^-15 * (1
;;;     + |result|) the cell is recomputed exactly in f64, so vector results satisfy the same 2^-15 * (1 +
;;;     |result|) guarantee as AvgPool. A NaN among the four neighbors gives a canonical quiet NaN by
;;;     construction, and infinities
;;;     are resolved by effective weights (an infinite neighbor with zero weight, or both signs with
;;;     positive weights, gives a canonical quiet NaN; one sign gives that infinity), all by integer control,
;;;     so no FE flag is set for any input, and the entry fixup pass recomputes any non-finite vector result
;;;     with the same scalar cell, making the scalar semantics the single result.
;;;   - Everywhere, a result that is set by the fixup pass is computed as one f64 expression and rounded
;;;     once to f32, so no double rounding is introduced beyond the stated fused single-rounding terms.
;;;
;;; FP exception contract: no kernel raises a spurious FE_OVERFLOW, FE_INVALID or FE_DIVBYZERO for any
;;; input. AvgPool, MaxPool and Resize raise none of them for finite values, infinities and quiet NaNs
;;; (large finite inputs are routed to f64 before any f32 arithmetic and do not trap under feenableexcept,
;;; even near 2e38 and at FLT_MAX); a signaling NaN may raise FE_INVALID when loaded.
;;; Normalize may raise FE_OVERFLOW only when the exact result leaves the f32 range, which is a
;;; true overflow of the value itself (the returned value is still the correctly rounded f64 result), and
;;; may raise FE_INVALID only for a non-finite input subtraction such as Inf minus Inf, which is a true
;;; invalid operation of the documented subtract-first order. The suite verifies the value contract with
;;; armed FE traps for the finite-large and NaN-carrying cases.
;;;
;;; The test suite links the object with -Wl,-z,defs, so a stray undefined symbol fails the link. It can be
;;; run under Valgrind by hand: FE flag assertions are skipped only when the self-calibrated fpenv-live!
;;; check finds that FP flags are not emulated, never the value assertions.

;; Startup probe. The host calls this once with the ALIEN_NO_AVX2 switch value (1 to force the scalar paths,
;; 0 for the hardware probe), then the kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_pool_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; ---- Range test and feature query ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A
;; non-empty range that runs past the end of the address space counts as overlapping even when the other
;; range is empty; two empty ranges overlap nothing.
(def v256_pool_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (and (!= an 0) (u< (+ a (- an 1)) a)) (return 1))
  (if (and (!= bn 0) (u< (+ b (- bn 1)) b)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX2 + FMA3 paths, else 0.
(def v256_pool_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- pool-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns 1 if c * a * b is at most 2^30, else 0. Each factor is at most 2^30, so c * a fits in i64 and the
;; second multiply is guarded by division instead of overflowing.
(def- pool-total-ok ((c i64) (a i64) (b i64)) -> i64
  (let ((tt i64 (* c a)))
    (return (if (and (> tt 0) (> b (udiv 1073741824 tt))) 0 1))))

;; Returns 1 if v is finite, else 0. Tests the biased exponent on the integer bits, so DAZ cannot hide it and
;; no FP exception is raised.
(def- pool-isfinite32 ((v f32)) -> i64
  (return (if (= (bit-and (f32->bits v) 2139095040) 2139095040) 0 1)))

;; Returns 1 if v is NaN, else 0.
(def- pool-isnan32 ((v f32)) -> i64
  (return (if (and (= (bit-and (f32->bits v) 2139095040) 2139095040)
                   (!= (bit-and (f32->bits v) 8388607) 0)) 1 0)))

;; Returns 1 if v is an infinity, else 0.
(def- pool-isinf32 ((v f32)) -> i64
  (return (if (and (= (bit-and (f32->bits v) 2139095040) 2139095040)
                   (= (bit-and (f32->bits v) 8388607) 0)) 1 0)))

;; f64 to f32 that never turns a NaN into an infinity (the IR f64->f32 conversion of a canonical f64 NaN
;; yields +Inf on this backend, so NaN lanes are built directly as the canonical f32 quiet NaN).
(def- pool-f32-of ((v f64)) -> f32
  (if (and (= (bit-and (f64->bits v) 9221120237041090560) 9221120237041090560)
           (!= (bit-and (f64->bits v) 4503599627370495) 0))
    (return (bits->f32 2143289344)))
  (return (f64->f32 v)))

;; F32-mutable view of a byte scratch buffer, for the resize gather temp copy.
(def- pool-as-f32mut ((p (ptr u8 mut))) -> (values (ptr f32 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Expected floor-mode output size for one axis, or 0 when the window does not reach the input.
(def- pool-out-dim ((inp i64) (k i64) (s i64) (p i64)) -> i64
  (if (< (+ inp (* 2 p)) k) (return 0))
  (return (+ (/ (- (+ inp (* 2 p)) k) s) 1)))

;; ---- Scalar pooling cells ----

;; f64 average of one window of the plane at coff. Padded positions count as zero in the divisor kh * kw.
;; NaN and infinities are tracked by integer bit tests and never enter the f64 sum, so no FP exception flag
;; is set for any input: a window with a NaN gives a canonical quiet NaN, a window with both infinities
;; gives a canonical quiet NaN, a window with only one infinity sign gives that infinity, and a finite window
;; sums in f64 (bounded by 2^30 * 2^128, far below the f64 range) and divides by the count.
(def- pool-avg-scalar-cell ((src (ptr f32)) (coff i64) (hin i64) (win i64) (oh i64) (ow i64) (kh i64) (kw i64)
                            (sh i64) (sw i64) (ph i64) (pw i64)) -> f64
  (let ((sum f64 0.0) (nan i64 0) (pinf i64 0) (ninf i64 0) (ih i64 0))
    (while (< ih kh)
      (let ((y i64 (+ (- (* oh sh) ph) ih)))
        (if (and (>= y 0) (< y hin))
          (let ((iw i64 0))
            (while (< iw kw)
              (let ((x i64 (+ (- (* ow sw) pw) iw)))
                (if (and (>= x 0) (< x win))
                  (let ((v f32 (ptr-load-f32 src (+ coff (+ (* y win) x)))))
                    (if (= (call-leaf pool-isnan32 v) 1) (set! nan 1))
                    (if (= (call-leaf pool-isinf32 v) 1)
                      (if (= (f64-lt (f32->f64 v) 0.0) 1) (set! ninf 1) (set! pinf 1)))
                    (if (= (call-leaf pool-isfinite32 v) 1)
                      (set! sum (f64+ sum (f32->f64 v)))))))
              (set! iw (+ iw 1))))))
      (set! ih (+ ih 1)))
    (if (= nan 1) (return (bits->f64 9221120237041090560)))
    (if (and (= pinf 1) (= ninf 1)) (return (bits->f64 9221120237041090560)))
    (if (= pinf 1) (return (bits->f64 9218868437227405312)))
    (if (= ninf 1) (return (bits->f64 -4503599627370496)))
    (return (f64/ sum (i64->f64 (* kh kw))))))

;; One max-pool element update: (values best have). NaN is tracked by the caller.
;; Sign-magnitude double -> ordered i64 key (integer-only, never raises a floating point exception).
;; The key is used for max comparisons on values that may be quiet NaN: with FP traps armed the CPU
;; reports QUIET NaN as invalid for MAXPS/MAXSD (measured on this host), so those instructions must never
;; see a NaN operand. The NaN guard below still skips NaN values before this key is compared.
(def- pool-ordkey ((x f64)) -> i64
  (let ((b i64 (f64->bits x)))
    (return (if (>= b 0) b (- (- 0 (bit-and b 9223372036854775807)) 1)))))

(def- pool-max-update ((best f64) (have i64) (v f32)) -> (values f64 i64)
  (let ((d f64 (f32->f64 v)))
    (if (= have 0) (return (values d 1)))
    (if (= (call-leaf pool-isnan32 v) 1) (return (values best 1)))
    (if (> (call-leaf pool-ordkey d) (call-leaf pool-ordkey best)) (return (values d 1)))
    (return (values best 1))))

;; f64 maximum of one window, with PyTorch NaN propagation: any NaN gives a quiet NaN, no valid element
;; gives -Inf.
(def- pool-max-scalar-cell ((src (ptr f32)) (coff i64) (hin i64) (win i64) (oh i64) (ow i64) (kh i64) (kw i64)
                            (sh i64) (sw i64) (ph i64) (pw i64)) -> f64
  (let ((best f64 0.0) (have i64 0) (nan i64 0) (ih i64 0))
    (while (< ih kh)
      (let ((y i64 (+ (- (* oh sh) ph) ih)))
        (if (and (>= y 0) (< y hin))
          (let ((iw i64 0))
            (while (< iw kw)
              (let ((x i64 (+ (- (* ow sw) pw) iw)))
                (if (and (>= x 0) (< x win))
                  (let ((v f32 (ptr-load-f32 src (+ coff (+ (* y win) x)))))
                    (if (= (call-leaf pool-isnan32 v) 1) (set! nan 1))
                    (let-mv ((nb f64) (nh i64)) (call-leaf pool-max-update best have v)
                      (progn (set! best nb) (set! have nh))))))
              (set! iw (+ iw 1))))))
      (set! ih (+ ih 1)))
    (if (= nan 1) (return (bits->f64 9221120237041090560)))
    (if (= have 0) (return (bits->f64 -4503599627370496)))
    (return best)))

;; ---- Vector pooling cells ----

;; f64 average of one window with f32 8-lane sums flushed to f64 every 256 window elements per row segment.
;; An integer-only pre-scan finds the largest |x| and any non-finite lane over the window; a window with a
;; non-finite element, or with max|x| * kh * kw above 2^120, takes the exact scalar f64 cell. Otherwise the
;; f32 pass also accumulates S, the sum of |x|, and the cell recomputes exactly in f64 whenever the
;; proven bound 2^-18 * S / N (N = kh * kw) exceeds 2^-15 * (1 + |result|). The returned f64 value
;; is denormalized-free f64 in both cases; the caller rounds once to f32.
(def- pool-avg-vec-cell ((src (ptr f32)) (coff i64) (hin i64) (win i64) (oh i64) (ow i64) (kh i64) (kw i64)
                         (sh i64) (sw i64) (ph i64) (pw i64)) -> f64 (attrs avx2-fma)
  (local-buf tmp 32)
  (let ((absmask i32x8 (v256-set1-i32 2147483647)) (infbits i32x8 (v256-set1-i32 2139095040))
        (bigmask i32x8 (v256-set1-i32 2139095039))
        (t120 f64 (f32->f64 (bits->f32 2071986176)))
        (m8 f32x8 (v256-setzero-f32)) (nonf i64 0) (m f64 0.0) (ih i64 0))
    (while (< ih kh)
      (let ((y i64 (+ (- (* oh sh) ph) ih)))
        (if (and (>= y 0) (< y hin))
          (let ((x0 i64 (if (< (- (* ow sw) pw) 0) 0 (- (* ow sw) pw)))
                (x1 i64 (if (< (+ (- (* ow sw) pw) kw) win) (+ (- (* ow sw) pw) kw) win))
                (j i64 0))
            (set! j x0)
            (while (<= j (- x1 8))
              (let ((v f32x8 (v256-loadu-f32 src (+ coff (+ (* y win) j)))))
                (let ((nmv i64 (v256-movemask-f32 (v256-cast-i256->f32
                          (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 v) infbits) bigmask)))))
                  (if (!= nmv 0)
                    (set! nonf 1)
                    (set! m8 (v256-max-f32 m8
                      (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 v) absmask)))))))
              (set! j (+ j 8)))
            (while (< j x1)
              (let ((v f32 (ptr-load-f32 src (+ coff (+ (* y win) j)))))
                (if (= (call-leaf pool-isfinite32 v) 0) (set! nonf 1))
                (let ((d f64 (if (= (f64-lt (f32->f64 v) 0.0) 1)
                                 (f64- 0.0 (f32->f64 v)) (f32->f64 v))))
                  (if (and (= (bit-and (f64->bits d) 9221120237041090560) 9221120237041090560)
                           (!= (bit-and (f64->bits d) 4503599627370495) 0))
                    (set! m m)
                    (if (> (call-leaf pool-ordkey d) (call-leaf pool-ordkey m)) (set! m d))))
              (set! j (+ j 1)))))))
      (set! ih (+ ih 1)))
    (if (= nonf 1)
      (return (call-leaf pool-avg-scalar-cell src coff hin win oh ow kh kw sh sw ph pw)))
    (v256-storeu-f32 tmp 0 m8)
    (let ((k i64 0))
      (while (< k 8)
        (let ((d f64 (f32->f64 (load-f32 tmp (* k 4)))))
          (if (= (f64-gt d m) 1) (set! m d)))
        (set! k (+ k 1))))
    (if (= (f64-gt (f64* m (i64->f64 (* kh kw))) t120) 1)
      (return (call-leaf pool-avg-scalar-cell src coff hin win oh ow kh kw sh sw ph pw)))
    (let ((acc f64 0.0) (ssum f64 0.0) (ih2 i64 0))
      (while (< ih2 kh)
        (let ((y i64 (+ (- (* oh sh) ph) ih2)))
          (if (and (>= y 0) (< y hin))
            (let ((x0 i64 (if (< (- (* ow sw) pw) 0) 0 (- (* ow sw) pw)))
                  (x1 i64 (if (< (+ (- (* ow sw) pw) kw) win) (+ (- (* ow sw) pw) kw) win))
                  (pos i64 0))
              (set! pos x0)
              (while (< pos x1)
                (let ((blk i64 (if (< (+ pos 256) x1) (+ pos 256) x1))
                      (s f32x8 (v256-setzero-f32)) (a f32x8 (v256-setzero-f32)) (j i64 pos))
                  (while (<= j (- blk 8))
                    (let ((v f32x8 (v256-loadu-f32 src (+ coff (+ (* y win) j)))))
                      (set! s (v256-add-f32 s v))
                      (set! a (v256-add-f32 a
                        (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 v) absmask)))))
                    (set! j (+ j 8)))
                  (set! acc (f64+ acc (f32->f64 (v256-hsum-f32 s))))
                  (set! ssum (f64+ ssum (f32->f64 (v256-hsum-f32 a))))
                  (while (< j blk)
                    (let ((v f32 (ptr-load-f32 src (+ coff (+ (* y win) j)))))
                      (set! acc (f64+ acc (f32->f64 v)))
                      (set! ssum (f64+ ssum
                        (if (= (f64-lt (f32->f64 v) 0.0) 1)
                          (f64- 0.0 (f32->f64 v)) (f32->f64 v)))))
                    (set! j (+ j 1)))
                  (set! pos blk))))))
        (set! ih2 (+ ih2 1)))
      (let* ((n64 f64 (i64->f64 (* kh kw)))
             (res f64 (f64/ acc n64))
             (ares f64 (if (= (f64-lt res 0.0) 1) (f64- 0.0 res) res))
             (bound f64 (f64/ (f64/ ssum n64) 262144.0)))
        (if (= (f64-gt bound (f64* (f64+ 1.0 ares) (f64/ 1.0 32768.0))) 1)
          (return (call-leaf pool-avg-scalar-cell src coff hin win oh ow kh kw sh sw ph pw)))
        (return res)))))

;; f64 maximum of one window with 8-lane vmax plus an integer NaN-lane detector. The running f32 lane
;; maximum is reduced through a 32-byte temp copy so scalar tail elements and -Inf handling stay exact.
(def- pool-max-vec-cell ((src (ptr f32)) (coff i64) (hin i64) (win i64) (oh i64) (ow i64) (kh i64) (kw i64)
                         (sh i64) (sw i64) (ph i64) (pw i64)) -> f64 (attrs avx2-fma)
  (local-buf tmp 32)
  (let ((sv f32x8 (v256-setzero-f32)) (nv f32x8 (v256-setzero-f32)) (ih i64 0) (havev i64 0)
        (infbits i32x8 (v256-set1-i32 2139095040)) (bigmask i32x8 (v256-set1-i32 2139095039))
        (mantbits i32x8 (v256-set1-i32 8388607)) (zero i32x8 (v256-setzero-i256))
        (best f64 0.0) (have i64 0) (nan i64 0))
    (while (< ih kh)
      (let ((y i64 (+ (- (* oh sh) ph) ih)))
        (if (and (>= y 0) (< y hin))
          (let ((x0 i64 (if (< (- (* ow sw) pw) 0) 0 (- (* ow sw) pw)))
                (x1 i64 (if (< (+ (- (* ow sw) pw) kw) win) (+ (- (* ow sw) pw) kw) win))
                (j i64 0))
            (set! j x0)
            (while (<= j (- x1 8))
              (let ((v f32x8 (v256-loadu-f32 src (+ coff (+ (* y win) j)))))
                (let ((nv2 f32x8 (v256-cast-i256->f32
                          (v256-and-i256
                            (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 v) infbits) bigmask)
                            (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 v) mantbits) zero)))))
                  (set! nv (v256-or-f32 nv nv2))
                  (if (= (v256-movemask-f32 nv2) 0)
                    (progn
                      (if (= havev 0) (set! sv v) (set! sv (v256-max-f32 sv v)))
                      (set! havev 1)))))
              (set! j (+ j 8)))
            (while (< j x1)
              (let ((v f32 (ptr-load-f32 src (+ coff (+ (* y win) j)))))
                (if (= (call-leaf pool-isnan32 v) 1) (set! nan 1))
                (let-mv ((nb f64) (nh i64)) (call-leaf pool-max-update best have v)
                  (progn (set! best nb) (set! have nh))))
              (set! j (+ j 1)))
            (set! j x1))))
      (set! ih (+ ih 1)))
    (if (!= (v256-movemask-f32 nv) 0) (set! nan 1))
    (if (= nan 1) (return (bits->f64 9221120237041090560)))
    (if (= havev 1)
      (progn
        (v256-storeu-f32 tmp 0 sv)
        (let ((k i64 0))
          (while (< k 8)
            (let ((d f64 (f32->f64 (load-f32 tmp (* k 4)))))
              (if (= have 0)
                (progn (set! best d) (set! have 1))
                (if (= (f64-gt d best) 1) (set! best d))))
            (set! k (+ k 1))))))
    (if (= have 0) (return (bits->f64 -4503599627370496)))
    (return best)))

;; ---- Resize ----

;; (values i0 w): the clamped align_corners=0 source floor index and fraction for output idx on one axis.
(def- pool-resize-coord ((idx i64) (inp i64) (outp i64)) -> (values i64 f64)
  (let* ((scale f64 (f64/ (i64->f64 inp) (i64->f64 outp)))
         (s f64 (f64- (f64* (f64+ (i64->f64 idx) 0.5) scale) 0.5))
         (top f64 (f64- (i64->f64 inp) 1.0)))
    (if (= (f64-lt s 0.0) 1) (set! s 0.0))
    (if (= (f64-gt s top) 1) (set! s top))
    (let-mv ((i0 i64) (u1 i64)) (call-leaf pool-floor-idx s)
      (return (values i0 (f64- s (i64->f64 i0)))))))

;; (values floor-index 0): the floor of a non-negative f64 as an i64.
(def- pool-floor-idx ((s f64)) -> (values i64 i64)
  (return (values (f64->i64 s) 0)))

;; Next clamped index after i0 on an axis of length inp.
(def- pool-next-idx ((i0 i64) (inp i64)) -> i64
  (return (if (< (+ i0 1) inp) (+ i0 1) (- inp 1))))

;; f64 bilinear value of one output cell: top and bot with separate rounding, then one f64 combination.
;; NaN neighbors give a canonical quiet NaN by construction; infinite neighbors are resolved by effective
;; weights before any arithmetic (an infinite neighbor with a zero weight, or both signs with positive
;; weights, gives a canonical quiet NaN; one sign gives that infinity), so no FP exception flag is set.
(def- pool-resize-scalar-cell ((src (ptr f32)) (coff i64) (hin i64) (win i64) (hout i64) (wout i64)
                               (oy i64) (ox i64)) -> f64
  (let-mv ((y0 i64) (wy f64)) (call-leaf pool-resize-coord oy hin hout)
    (let-mv ((x0 i64) (wx f64)) (call-leaf pool-resize-coord ox win wout)
      (let* ((y1 i64 (call-leaf pool-next-idx y0 hin)) (x1 i64 (call-leaf pool-next-idx x0 win))
             (v00 f32 (ptr-load-f32 src (+ coff (+ (* y0 win) x0))))
             (v01 f32 (ptr-load-f32 src (+ coff (+ (* y0 win) x1))))
             (v10 f32 (ptr-load-f32 src (+ coff (+ (* y1 win) x0))))
             (v11 f32 (ptr-load-f32 src (+ coff (+ (* y1 win) x1)))))
        (if (or (= (call-leaf pool-isnan32 v00) 1) (= (call-leaf pool-isnan32 v01) 1)
                (= (call-leaf pool-isnan32 v10) 1) (= (call-leaf pool-isnan32 v11) 1))
          (return (bits->f64 9221120237041090560)))
        (let* ((w00 f64 (f64* (f64- 1.0 wx) (f64- 1.0 wy)))
               (w01 f64 (f64* wx (f64- 1.0 wy)))
               (w10 f64 (f64* (f64- 1.0 wx) wy))
               (w11 f64 (f64* wx wy))
               (zero i64 (if (or (and (= (call-leaf pool-isinf32 v00) 1) (= (f64-eq w00 0.0) 1))
                             (and (= (call-leaf pool-isinf32 v01) 1) (= (f64-eq w01 0.0) 1))
                             (and (= (call-leaf pool-isinf32 v10) 1) (= (f64-eq w10 0.0) 1))
                             (and (= (call-leaf pool-isinf32 v11) 1) (= (f64-eq w11 0.0) 1))) 1 0))
               (pinf i64 (if (or (and (= (call-leaf pool-isinf32 v00) 1)
                                       (= (f64-gt (f32->f64 v00) 0.0) 1) (= (f64-eq w00 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v01) 1)
                                       (= (f64-gt (f32->f64 v01) 0.0) 1) (= (f64-eq w01 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v10) 1)
                                       (= (f64-gt (f32->f64 v10) 0.0) 1) (= (f64-eq w10 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v11) 1)
                                       (= (f64-gt (f32->f64 v11) 0.0) 1)
                                       (= (f64-eq w11 0.0) 0))) 1 0))
               (ninf i64 (if (or (and (= (call-leaf pool-isinf32 v00) 1)
                                       (= (f64-lt (f32->f64 v00) 0.0) 1) (= (f64-eq w00 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v01) 1)
                                       (= (f64-lt (f32->f64 v01) 0.0) 1) (= (f64-eq w01 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v10) 1)
                                       (= (f64-lt (f32->f64 v10) 0.0) 1) (= (f64-eq w10 0.0) 0))
                             (and (= (call-leaf pool-isinf32 v11) 1)
                                       (= (f64-lt (f32->f64 v11) 0.0) 1)
                                       (= (f64-eq w11 0.0) 0))) 1 0)))
          (if (= zero 1) (return (bits->f64 9221120237041090560)))
          (if (and (= pinf 1) (= ninf 1)) (return (bits->f64 9221120237041090560)))
          (if (= pinf 1) (return (bits->f64 9218868437227405312)))
          (if (= ninf 1) (return (bits->f64 -4503599627370496)))
          (let* ((a00 f64 (f32->f64 v00)) (a01 f64 (f32->f64 v01))
                 (a10 f64 (f32->f64 v10)) (a11 f64 (f32->f64 v11))
                 (top f64 (f64+ (f64* a00 (f64- 1.0 wx)) (f64* a01 wx)))
                 (bot f64 (f64+ (f64* a10 (f64- 1.0 wx)) (f64* a11 wx))))
            (return (f64+ (f64* top (f64- 1.0 wy)) (f64* bot wy)))))))))

;; ---- Vector resize ----

;; Eight bilinear cells of one output row, gathered through a caller-provided 160-byte scratch buffer that is
;; viewed as 40 f32 lanes, then fused f32 math. Assumes ox + 8 <= wout. Any non-finite lane among the
;; gathered neighbors, or a largest |v| above 2^120, sends all 8 cells to the scalar f64 cell; otherwise
;; each cell whose proven error bound 2^-20 * max|v| + 2^-149 exceeds 2^-15 * (1 + |result|) is recomputed exactly
;; in f64. dst is disjoint from src, so the bound pass can read back the stored results.
(def- pool-resize-vec-block ((src (ptr f32)) (coff i64) (hin i64) (win i64) (hout i64) (wout i64) (oy i64)
                             (ox i64) (dst (ptr f32 mut)) (doff i64) (buf (ptr u8 mut))) -> i64
  (attrs avx2-fma)
  (let-mv ((bf (ptr f32 mut)) (u0 i64)) (call-leaf pool-as-f32mut buf)
    (let-mv ((y0 i64) (wy f64)) (call-leaf pool-resize-coord oy hin hout)
      (let* ((y1 i64 (call-leaf pool-next-idx y0 hin)) (k i64 0) (m f64 0.0))
        (while (< k 8)
          (let-mv ((x0 i64) (wx f64)) (call-leaf pool-resize-coord (+ ox k) win wout)
            (let* ((x1 i64 (call-leaf pool-next-idx x0 win))
                   (g00 f32 (ptr-load-f32 src (+ coff (+ (* y0 win) x0))))
                   (g01 f32 (ptr-load-f32 src (+ coff (+ (* y0 win) x1))))
                   (g10 f32 (ptr-load-f32 src (+ coff (+ (* y1 win) x0))))
                   (g11 f32 (ptr-load-f32 src (+ coff (+ (* y1 win) x1)))))
              (ptr-put-f32! bf k g00)
              (ptr-put-f32! bf (+ k 8) g01)
              (ptr-put-f32! bf (+ k 16) g10)
              (ptr-put-f32! bf (+ k 24) g11)
              (ptr-put-f32! bf (+ k 32) (f64->f32 wx))
              (let ((a f64 (f32->f64 g00)))
                (if (= (f64-lt a 0.0) 1) (set! a (f64- 0.0 a)))
                (if (and (= (bit-and (f64->bits a) 9221120237041090560) 9221120237041090560)
                         (!= (bit-and (f64->bits a) 4503599627370495) 0))
                  (set! m m) (if (> (call-leaf pool-ordkey a) (call-leaf pool-ordkey m)) (set! m a))))
              (let ((a f64 (f32->f64 g01)))
                (if (= (f64-lt a 0.0) 1) (set! a (f64- 0.0 a)))
                (if (and (= (bit-and (f64->bits a) 9221120237041090560) 9221120237041090560)
                         (!= (bit-and (f64->bits a) 4503599627370495) 0))
                  (set! m m) (if (> (call-leaf pool-ordkey a) (call-leaf pool-ordkey m)) (set! m a))))
              (let ((a f64 (f32->f64 g10)))
                (if (= (f64-lt a 0.0) 1) (set! a (f64- 0.0 a)))
                (if (and (= (bit-and (f64->bits a) 9221120237041090560) 9221120237041090560)
                         (!= (bit-and (f64->bits a) 4503599627370495) 0))
                  (set! m m) (if (> (call-leaf pool-ordkey a) (call-leaf pool-ordkey m)) (set! m a))))
              (let ((a f64 (f32->f64 g11)))
                (if (= (f64-lt a 0.0) 1) (set! a (f64- 0.0 a)))
                (if (and (= (bit-and (f64->bits a) 9221120237041090560) 9221120237041090560)
                         (!= (bit-and (f64->bits a) 4503599627370495) 0))
                  (set! m m) (if (> (call-leaf pool-ordkey a) (call-leaf pool-ordkey m)) (set! m a)))))
          (set! k (+ k 1))))
        (let* ((w f32x8 (v256-loadu-f32 bf 32))
               (t00 f32x8 (v256-loadu-f32 bf 0)) (t01 f32x8 (v256-loadu-f32 bf 8))
               (b00 f32x8 (v256-loadu-f32 bf 16)) (b01 f32x8 (v256-loadu-f32 bf 24))
               (vecok i64 1))
          (if (!= (v256-movemask-f32 (v256-or-f32
                  (v256-or-f32
                    (v256-cast-i256->f32 (v256-cmpgt-i32
                    (v256-and-i256 (v256-cast-f32->i256 t00) (v256-set1-i32 2139095040))
                    (v256-set1-i32 2139095039)))
                    (v256-cast-i256->f32 (v256-cmpgt-i32
                    (v256-and-i256 (v256-cast-f32->i256 t01) (v256-set1-i32 2139095040))
                    (v256-set1-i32 2139095039))))
                  (v256-or-f32
                    (v256-cast-i256->f32 (v256-cmpgt-i32
                      (v256-and-i256 (v256-cast-f32->i256 b00) (v256-set1-i32 2139095040))
                      (v256-set1-i32 2139095039)))
                    (v256-cast-i256->f32 (v256-cmpgt-i32
                      (v256-and-i256 (v256-cast-f32->i256 b01) (v256-set1-i32 2139095040))
                      (v256-set1-i32 2139095039)))))) 0)
            (set! vecok 0))
          (if (and (= vecok 1) (= (f64-gt m (f32->f64 (bits->f32 2071986176))) 1)) (set! vecok 0))
          (if (= vecok 0)
            (let ((k3 i64 0))
              (while (< k3 8)
                (let ((idx i64 (+ doff (+ (* oy wout) (+ ox k3)))))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-resize-scalar-cell src coff hin win hout wout oy (+ ox k3)))))
                (set! k3 (+ k3 1))))
            (progn
              (let* ((top f32x8 (v256-fmadd-f32 (v256-sub-f32 t01 t00) w t00))
                     (bot f32x8 (v256-fmadd-f32 (v256-sub-f32 b01 b00) w b00))
                     (vy f32x8 (v256-set1-f32 (f64->f32 wy))))
                (v256-storeu-f32 dst (+ doff (+ (* oy wout) ox))
                  (v256-fmadd-f32 (v256-sub-f32 bot top) vy top)))
              (let ((k4 i64 0))
                (while (< k4 8)
                  (let* ((rk f64 (f32->f64 (ptr-load-f32 dst (+ doff (+ (* oy wout) (+ ox k4))))))
                         (ark f64 (bits->f64 (bit-and (f64->bits rk) 9223372036854775807))))
                    (if (= (f64-gt (f64+ (f64* m (f64/ 1.0 1048576.0)) (f32->f64 (bits->f32 1)))
                                   (f64* (f64+ 1.0 ark) (f64/ 1.0 32768.0))) 1)
                      (ptr-put-f32! dst (+ doff (+ (* oy wout) (+ ox k4)))
                        (call-leaf pool-f32-of
                          (call-leaf pool-resize-scalar-cell src coff hin win hout wout oy (+ ox k4))))))
                  (set! k4 (+ k4 1)))))))
          (return 0)))))

;; ---- Normalize ----

;; One element in f32 subtract-then-multiply. When both inputs are finite, the f64 difference is compared
;; against FLT_MAX before any f32 op, so an out-of-range f32 subtract never raises FE_OVERFLOW; the result
;; is then the correctly rounded f64 value. Otherwise a non-finite f32 result is recomputed in f64 and
;; rounded once, as before.
(def- pool-norm-elem ((x f32) (mean f32) (inv f32)) -> f32
  (if (and (= (call-leaf pool-isfinite32 x) 1) (= (call-leaf pool-isfinite32 mean) 1))
    (let* ((d64 f64 (f64- (f32->f64 x) (f32->f64 mean)))
           (ad f64 (if (= (f64-lt d64 0.0) 1) (f64- 0.0 d64) d64))
           (flt f64 (f32->f64 (bits->f32 2139095039)))
           (fix f64 (f64* d64 (f32->f64 inv))))
      (if (= (f64-gt ad flt) 1) (return (call-leaf pool-f32-of fix)))
      (let ((v f32 (f32* (f32- x mean) inv)))
        (if (= (call-leaf pool-isfinite32 v) 1) (return v))
        (return (call-leaf pool-f32-of fix))))
    (let ((v f32 (f32* (f32- x mean) inv)))
      (if (= (call-leaf pool-isfinite32 v) 1) (return v))
      (return (call-leaf pool-f32-of
        (f64* (f64- (f32->f64 x) (f32->f64 mean)) (f32->f64 inv)))))))

;; One plane of n elements in 8-lane f32. A block whose 8 inputs are all finite and whose f32 subtract
;; stays in range (max|x| + |mean| <= 2^127, checked with integer-style magnitude tests before any f32 op)
;; is stored in one vector store when all 8 results are finite. Any other block is written lane by lane
;; through the scalar f64 fixup instead, before any store, so an in-place dst == src stays correct: the
;; mask is computed from the register vector, src is still original.
(def- pool-norm-vec-plane ((dst (ptr f32 mut)) (src (ptr f32)) (off i64) (n i64) (mean f32) (inv f32)) -> i64
  (attrs avx2-fma)
  (local-buf tmp 32)
  (let* ((vm f32x8 (v256-set1-f32 mean)) (vr f32x8 (v256-set1-f32 inv)) (i i64 0)
         (absmask i32x8 (v256-set1-i32 2147483647)) (infbits i32x8 (v256-set1-i32 2139095040))
         (bigmask i32x8 (v256-set1-i32 2139095039))
         (p127 f64 (f32->f64 (bits->f32 2130706432)))
         (mf64 f64 (f32->f64 mean))
         (fabsmean f64 (if (= (f64-lt mf64 0.0) 1) (f64- 0.0 mf64) mf64)))
    (while (<= i (- n 8))
      (let ((v f32x8 (v256-loadu-f32 src (+ off i))))
        (if (!= (v256-movemask-f32 (v256-cast-i256->f32
                (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 v) infbits) bigmask))) 0)
          (let ((k i64 0))
            (while (< k 8)
              (ptr-put-f32! dst (+ off (+ i k))
                (call-leaf pool-norm-elem (ptr-load-f32 src (+ off (+ i k))) mean inv))
              (set! k (+ k 1))))
          (progn
            (v256-storeu-f32 tmp 0
              (v256-cast-i256->f32 (v256-and-i256 (v256-cast-f32->i256 v) absmask)))
            (let ((m f64 0.0) (k i64 0))
              (while (< k 8)
                (let ((d f64 (f32->f64 (load-f32 tmp (* k 4)))))
                  (if (= (f64-gt d m) 1) (set! m d)))
                (set! k (+ k 1)))
              (if (= (f64-gt (f64+ m fabsmean) p127) 1)
                (let ((k i64 0))
                  (while (< k 8)
                    (ptr-put-f32! dst (+ off (+ i k))
                      (call-leaf pool-norm-elem (ptr-load-f32 src (+ off (+ i k))) mean inv))
                    (set! k (+ k 1))))
                (let ((vout f32x8 (v256-mul-f32 (v256-sub-f32 v vm) vr)))
                  (if (= (v256-movemask-f32 (v256-cast-i256->f32
                          (v256-cmpgt-i32 (v256-and-i256 (v256-cast-f32->i256 vout) infbits) bigmask))) 0)
                    (v256-storeu-f32 dst (+ off i) vout)
                    (let ((k i64 0))
                      (while (< k 8)
                        (ptr-put-f32! dst (+ off (+ i k))
                          (call-leaf pool-norm-elem (ptr-load-f32 src (+ off (+ i k))) mean inv))
                        (set! k (+ k 1)))))))))))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! dst (+ off i) (call-leaf pool-norm-elem (ptr-load-f32 src (+ off i)) mean inv))
      (set! i (+ i 1)))
    (return 0)))

;; One plane of n elements in scalar f32 with the same non-finite fixup.
(def- pool-norm-scalar-plane ((dst (ptr f32 mut)) (src (ptr f32)) (off i64) (n i64) (mean f32) (inv f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst (+ off i) (call-leaf pool-norm-elem (ptr-load-f32 src (+ off i)) mean inv))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Entry points ----

;; dst = AvgPool2d(src) over [c, hin, win] to [c, hout, wout]. Returns -1 before any write on bad arguments.
(def v256_avgpool2d_f32 ((c i64) (hin i64) (win i64) (hout i64) (wout i64) (kh i64) (kw i64) (sh i64) (sw i64)
                         (ph i64) (pw i64) (dst (ptr f32 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf pool-dim-ok c) 0) (= (call-leaf pool-dim-ok hin) 0)
          (= (call-leaf pool-dim-ok win) 0) (= (call-leaf pool-dim-ok hout) 0)
          (= (call-leaf pool-dim-ok wout) 0) (< kh 1) (> kh 1073741824)
          (< kw 1) (> kw 1073741824) (< sh 1) (> sh 1073741824)
          (< sw 1) (> sw 1073741824) (= (call-leaf pool-dim-ok ph) 0)
          (= (call-leaf pool-dim-ok pw) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (or (!= (call-leaf pool-out-dim hin kh sh ph) hout) (!= (call-leaf pool-out-dim win kw sw pw) wout)) (return -1))
  (if (and (or (= hin 0) (= win 0)) (or (> hout 0) (> wout 0))) (return -1))
  (if (or (>= ph kh) (>= pw kw)) (return -1))
  (if (or (= (call-leaf pool-total-ok c hin win) 0) (= (call-leaf pool-total-ok c hout wout) 0))
    (return -1))
  (let* ((tin i64 (* (* c hin) win)) (tout i64 (* (* c hout) wout)))
    (if (= (call-leaf v256_pool_check_overlap (ptr-addr dst) (* tout 4) (ptr-addr src) (* tin 4)) 1) (return -1)))
  (if (or (= c 0) (= hout 0) (= wout 0)) (return 0))
  (let ((ch i64 0))
    (while (< ch c)
      (let* ((coff i64 (* ch (* hin win))) (doff i64 (* ch (* hout wout))) (oh i64 0))
        (while (< oh hout)
          (let ((ow i64 0))
            (while (< ow wout)
              (let ((idx i64 (+ doff (+ (* oh wout) ow))))
                (if (and (cpu-has-avx2-fma) (>= kw 8))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-avg-vec-cell
                        src coff hin win oh ow kh kw sh sw ph pw)))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-avg-scalar-cell
                        src coff hin win oh ow kh kw sh sw ph pw)))))
              (set! ow (+ ow 1))))
          (set! oh (+ oh 1))))
      (set! ch (+ ch 1)))
    (let ((ch2 i64 0))
      (while (< ch2 c)
        (let* ((coff i64 (* ch2 (* hin win))) (doff i64 (* ch2 (* hout wout))) (oh2 i64 0))
          (while (< oh2 hout)
            (let ((ow2 i64 0))
              (while (< ow2 wout)
                (let ((idx i64 (+ doff (+ (* oh2 wout) ow2))))
                  (if (= (call-leaf pool-isfinite32 (ptr-load-f32 dst idx)) 0)
                    (ptr-put-f32! dst idx
                      (call-leaf pool-f32-of
                        (call-leaf pool-avg-scalar-cell
                          src coff hin win oh2 ow2 kh kw sh sw ph pw)))))
                (set! ow2 (+ ow2 1))))
            (set! oh2 (+ oh2 1))))
        (set! ch2 (+ ch2 1)))))
  (return 0))

;; dst = MaxPool2d(src) over [c, hin, win] to [c, hout, wout] with PyTorch NaN propagation. Returns -1 on
;; bad args.
(def v256_maxpool2d_f32 ((c i64) (hin i64) (win i64) (hout i64) (wout i64) (kh i64) (kw i64) (sh i64) (sw i64)
                         (ph i64) (pw i64) (dst (ptr f32 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf pool-dim-ok c) 0) (= (call-leaf pool-dim-ok hin) 0)
          (= (call-leaf pool-dim-ok win) 0) (= (call-leaf pool-dim-ok hout) 0)
          (= (call-leaf pool-dim-ok wout) 0) (< kh 1) (> kh 1073741824)
          (< kw 1) (> kw 1073741824) (< sh 1) (> sh 1073741824)
          (< sw 1) (> sw 1073741824) (= (call-leaf pool-dim-ok ph) 0)
          (= (call-leaf pool-dim-ok pw) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (or (!= (call-leaf pool-out-dim hin kh sh ph) hout) (!= (call-leaf pool-out-dim win kw sw pw) wout)) (return -1))
  (if (and (or (= hin 0) (= win 0)) (or (> hout 0) (> wout 0))) (return -1))
  (if (or (>= ph kh) (>= pw kw)) (return -1))
  (if (or (= (call-leaf pool-total-ok c hin win) 0) (= (call-leaf pool-total-ok c hout wout) 0))
    (return -1))
  (let* ((tin i64 (* (* c hin) win)) (tout i64 (* (* c hout) wout)))
    (if (= (call-leaf v256_pool_check_overlap (ptr-addr dst) (* tout 4) (ptr-addr src) (* tin 4)) 1) (return -1)))
  (if (or (= c 0) (= hout 0) (= wout 0)) (return 0))
  (let ((ch i64 0))
    (while (< ch c)
      (let* ((coff i64 (* ch (* hin win))) (doff i64 (* ch (* hout wout))) (oh i64 0))
        (while (< oh hout)
          (let ((ow i64 0))
            (while (< ow wout)
              (let ((idx i64 (+ doff (+ (* oh wout) ow))))
                (if (and (cpu-has-avx2-fma) (>= kw 8))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-max-vec-cell
                        src coff hin win oh ow kh kw sh sw ph pw)))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-max-scalar-cell
                        src coff hin win oh ow kh kw sh sw ph pw)))))
              (set! ow (+ ow 1))))
          (set! oh (+ oh 1))))
      (set! ch (+ ch 1)))
    (let ((ch2 i64 0))
      (while (< ch2 c)
        (let* ((coff i64 (* ch2 (* hin win))) (doff i64 (* ch2 (* hout wout))) (oh2 i64 0))
          (while (< oh2 hout)
            (let ((ow2 i64 0))
              (while (< ow2 wout)
                (let ((idx i64 (+ doff (+ (* oh2 wout) ow2))))
                  (if (= (call-leaf pool-isfinite32 (ptr-load-f32 dst idx)) 0)
                    (ptr-put-f32! dst idx
                      (call-leaf pool-f32-of
                        (call-leaf pool-max-scalar-cell
                          src coff hin win oh2 ow2 kh kw sh sw ph pw)))))
                (set! ow2 (+ ow2 1))))
            (set! oh2 (+ oh2 1))))
        (set! ch2 (+ ch2 1)))))
  (return 0))

;; dst = bilinear Resize(src) from [c, hin, win] to [c, hout, wout], align_corners = 0. scratch is a caller
;; buffer of at least 160 bytes, used as the vector gather temp copy. Returns -1 on bad arguments.
(def v256_resize_bilinear_f32 ((c i64) (hin i64) (win i64) (hout i64) (wout i64)
                               (dst (ptr f32 mut)) (src (ptr f32)) (scratch (ptr u8 mut)) (scratch-len i64)) -> i64
  (if (or (= (call-leaf pool-dim-ok c) 0) (= (call-leaf pool-dim-ok hin) 0)
          (= (call-leaf pool-dim-ok win) 0) (= (call-leaf pool-dim-ok hout) 0)
          (= (call-leaf pool-dim-ok wout) 0) (ptr-null? dst) (ptr-null? src)
          (ptr-null? scratch) (< scratch-len 160))
    (return -1))
  (if (and (or (> hout 0) (> wout 0)) (or (= hin 0) (= win 0))) (return -1))
  (if (or (= (call-leaf pool-total-ok c hin win) 0) (= (call-leaf pool-total-ok c hout wout) 0))
    (return -1))
  (let* ((tin i64 (* (* c hin) win)) (tout i64 (* (* c hout) wout)))
    (if (= (call-leaf v256_pool_check_overlap (ptr-addr dst) (* tout 4) (ptr-addr src) (* tin 4)) 1) (return -1))
    (if (= (call-leaf v256_pool_check_overlap (ptr-addr dst) (* tout 4) (ptr-addr scratch) 160) 1)
      (return -1))
    (if (= (call-leaf v256_pool_check_overlap (ptr-addr src) (* tin 4) (ptr-addr scratch) 160) 1)
      (return -1)))
  (if (or (= c 0) (= hout 0) (= wout 0)) (return 0))
  (let ((ch i64 0))
    (while (< ch c)
      (let* ((coff i64 (* ch (* hin win))) (doff i64 (* ch (* hout wout))) (oy i64 0))
        (while (< oy hout)
          (let ((ox i64 0))
            (while (< ox wout)
              (if (and (cpu-has-avx2-fma) (>= wout 8))
                (if (<= (+ ox 8) wout)
                  (call-leaf pool-resize-vec-block src coff hin win hout wout oy ox dst doff scratch)
                  (let ((idx i64 (+ doff (+ (* oy wout) ox))))
                    (ptr-put-f32! dst idx
                      (call-leaf pool-f32-of
                        (call-leaf pool-resize-scalar-cell src coff hin win hout wout oy ox)))))
                (let ((idx i64 (+ doff (+ (* oy wout) ox))))
                  (ptr-put-f32! dst idx
                    (call-leaf pool-f32-of
                      (call-leaf pool-resize-scalar-cell src coff hin win hout wout oy ox)))))
              (set! ox (if (and (cpu-has-avx2-fma) (>= wout 8))
                           (if (<= (+ ox 8) wout) (+ ox 8) (+ ox 1))
                           (+ ox 1)))))
          (set! oy (+ oy 1))))
      (set! ch (+ ch 1)))
    (let ((ch2 i64 0))
      (while (< ch2 c)
        (let* ((coff i64 (* ch2 (* hin win))) (doff i64 (* ch2 (* hout wout))) (oy2 i64 0))
          (while (< oy2 hout)
            (let ((ox2 i64 0))
              (while (< ox2 wout)
                (let ((idx i64 (+ doff (+ (* oy2 wout) ox2))))
                  (if (= (call-leaf pool-isfinite32 (ptr-load-f32 dst idx)) 0)
                    (ptr-put-f32! dst idx
                      (call-leaf pool-f32-of
                        (call-leaf pool-resize-scalar-cell
                          src coff hin win hout wout oy2 ox2)))))
                (set! ox2 (+ ox2 1))))
            (set! oy2 (+ oy2 1))))
        (set! ch2 (+ ch2 1)))))
  (return 0))

;; dst[ch, i] = (src[ch, i] - mean[ch]) * invstd[ch]. Returns -1 before any write on bad arguments.
(def v256_normalize_f32 ((c i64) (n i64) (dst (ptr f32 mut)) (src (ptr f32)) (means (ptr f32))
                         (invstds (ptr f32))) -> i64
  (if (or (= (call-leaf pool-dim-ok c) 0) (= (call-leaf pool-dim-ok n) 0)
          (ptr-null? dst) (ptr-null? src) (ptr-null? means) (ptr-null? invstds))
    (return -1))
  (if (= (call-leaf pool-total-ok c n 1) 0) (return -1))
  (let* ((bytes i64 (* (* c n) 4)) (cbytes i64 (* c 4))
         (da i64 (ptr-addr dst)) (sa i64 (ptr-addr src)))
    (if (and (= (call-leaf v256_pool_check_overlap da bytes sa bytes) 1) (not (= da sa))) (return -1))
    (if (= (call-leaf v256_pool_check_overlap da bytes (ptr-addr means) cbytes) 1) (return -1))
    (if (= (call-leaf v256_pool_check_overlap da bytes (ptr-addr invstds) cbytes) 1) (return -1)))
  (if (or (= c 0) (= n 0)) (return 0))
  (let ((ch i64 0))
    (while (< ch c)
      (let* ((off i64 (* ch n))
             (mean f32 (ptr-load-f32 means ch)) (inv f32 (ptr-load-f32 invstds ch)))
        (if (and (cpu-has-avx2-fma) (>= n 8))
          (call-leaf pool-norm-vec-plane dst src off n mean inv)
          (call-leaf pool-norm-scalar-plane dst src off n mean inv)))
      (set! ch (+ ch 1))))
  (return 0))
