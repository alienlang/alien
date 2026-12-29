;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_recsys.als -- AVX2+FMA3 (f32x8) RecSys and feature-prep kernels
;;;
;;; Freestanding Typed Alien-S: zero heap, zero libc (only a weak environment pointer for CPU dispatch). Build with:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_recsys.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v256_recsys.o
;;;
;;; Runtime dispatch: every public kernel validates all arguments first, checks (cpu-has-avx2-fma) ONCE per
;;; call, then selects the (attrs avx2-fma) f32x8 implementation when the probe is true and the width selects
;;; AVX2 (DCN cross: d >= 24 or 16..19; pairwise interaction: d >= 64, 48 or 56..60; clip: n >= 8),
;;; and falls back to scalar IEEE loops otherwise (including when ALIEN_NO_AVX2=1 on Linux/Android).
;;; The host must call v256_recsys_init once with the ALIEN_NO_AVX2 switch before any kernel
;;; (off = getenv("ALIEN_NO_AVX2") != NULL ? 1 : 0; on bare metal pass 0). Until then (cpu-has-avx2-fma)
;;; is 0 and kernels run scalar only. Each object that reads the flag word needs its own init call, and a
;;; module that reads it without an init site does not compile. The probe requires AVX2, FMA and F16C with
;;; YMM state saved (CPUID plus XGETBV). It is set once from CPUID/XGETBV into one private 8-byte compiler-owned
;;; .bss flag word whose address never leaves the probe leaf; the shipped .als declares ZERO static-i64
;;; storage and ZERO atomics of its own, so the only writable storage is that compiler-owned probe word.
;;; All other widths take the scalar path: their scalar tail costs more than the wide blocks save, so
;;; d = 22 and 23 (DCN) and d = 52, 55 and 63 (interaction) would be slower than scalar.
;;;
;;; Kernels:
;;;   - v256_dcn_cross_f32: DCN-v1 cross layer, y[b,d] = x0[b,d] * dot(x[b,:], w[:]) + bias[d] + x[b,d].
;;;   - v256_dot_interact_f32: DLRM pairwise dot interaction, out[b,p(i,j)] = dot(E[b,i,:], E[b,j,:]), 0 <= i < j < F.
;;;   - v256_feat_clip_zscore_f32: fused clamp-to-[lo,hi] + z-score, out[i] = (clamp(x[i], lo, hi) - mean[i]) * isd[i].
;;;   - v256_recsys_check_overlap: unsigned byte-range overlap test (see pre-hardened contracts).
;;;   - v256_recsys_has_avx2_fma: 1 when AVX2+FMA3+F16C dispatch is active, else 0.
;;;   - v256_recsys_init: one-time (cpu-features-init! off) entry point.
;;;
;;; Numerics:
;;;   - Every AVX2 dot product is screened with a YMM integer exponent prescan (v256-and-i256 with mask
;;;     0x7f800000 keeps only the exponent field, clearing sign and mantissa, so Inf and every NaN map to
;;;     +Inf and route to the quiet f64 fallback, never a scalar loop) and integer exponent bounds: with
;;;     Ea and Eb the largest stored exponents of the two rows, the sum of |products| is below
;;;     2^(Ea + Eb + clog2(n) - 252), so Ea + Eb + clog2(n) <= 378 keeps every f32 partial sum below 2^127
;;;     (overflow screen), while Ea + Eb + clog2(n) < 127 routes to f64 (underflow screen), and a non-finite
;;;     reduced result also routes to f64. The underflow screen is on the exponent sum, not on a
;;;     per-element magnitude: at d=32 a uniform row of 2^-66 stays on f32 (Ea+Eb+clog2(32) = 127) and
;;;     uniform rows route to f64 only from 2^-67 downward (Ea+Eb+clog2(32) <= 125); there is no "about
;;;     2^-50" switch. This assumes FTZ and DAZ off and rounding to nearest. Rows over either bound (including Inf)
;;;     are accumulated in f64 (f32->f64 widening, f64+ / f64*) and rounded once with f64->f32. Both 2e38, -2e38, 2e38, -2e38 and 2e38, 2e38, -2e38,
;;;     -2e38 against ones then return exact 0.0 with fetestexcept(FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO)
;;;     == 0 on BOTH the AVX2 and scalar paths, because the overflowing f32 partial sums are never
;;;     computed. Likewise two 2^-75 products sum to the exact subnormal 2^-149 (bits 0x00000001) and
;;;     2048 such products sum to 2^-139, both with zero FP exception flags via f64, because the
;;;     underflowing f32 partial sums are never computed. The per-row max screen does not prevent
;;;     subnormal intermediates on every row that stays on f32: near and below the smallest normal value
;;;     (2^-126), any row with Ea + Eb + clog2(n) >= 127 may encounter subnormal products or subnormal
;;;     partial sums (whether from small inputs, larger elements masking smaller ones, or cancellation
;;;     between opposite-sign normal products). In that regime, FE_UNDERFLOW/FE_INEXACT and the low bits
;;;     may differ between the wide f32 arm and the scalar f64 arm; only the error bound (an absolute
;;;     underflow term of at most d * 2^-126 on top of ordinary f32 rounding) is promised. Examples pinned
;;;     in the test suite: (a) rows=1, flds=2, d=64 with 2^-75 in lanes 0-1 plus 1.0 in lane 2 gives wide 0
;;;     (flags 48) versus scalar 0x00000001 (flags 0); (b) uniform tiny row, rows=1, flds=2, d=64 with
;;;     2^-66*(1+2^-10) stays on f32 and gives wide bits 8404992 (flags 48) versus scalar 8405000 (flags
;;;     0), while uniform rows at d=64 route to f64 from 2^-67 downward. A dot whose f64 sum is beyond the
;;;     f32 range rounds to Inf; finite inputs can still give NaN via 0 * Inf when a finite-input dot
;;;     overflows to Inf and is multiplied by zero in the DCN cross row (for example x = 3e38, x0 = 0 with
;;;     a two-element dot summing to 6e38). The scalar fallback accumulates every dot directly in f64 with
;;;     zero prescan pass. The wide dot accumulates 16-element blocks in one YMM accumulator plus one
;;;     8-element block, then reduces with v256-hsum-f32 (the two 128-bit halves add, then (0 + 1) + (2 +
;;;     3)) and finishes the fewer-than-8 remainder in scalar f32 sequential order.
;;;   - The clamp + z-score kernel is bit-identical across arms (same f32 op order). The cross row uses the
;;;     same two steps in the same order on both arms (tmp = f32(x0 * s + bias) via single-rounded
;;;     v256-fmadd-f32 on AVX2 versus f64 evaluation rounded once on scalar, then y = f32(tmp + x) via
;;;     v256-add-f32 versus f32+), so given the same s the tmp step agrees to at most 1 ulp. The FP-flag
;;;     difference is not limited to a possible subnormal underflow set on the wide arm alone: the
;;;     overflow trigger below raises FE_OVERFLOW on the scalar arm alone for lanes in AVX2 blocks, already in tmp (no scalar
;;;     f32-fma exists in freestanding Alien-S, and the f64 double-rounding can tie to even where single
;;;     rounding rounds up; the AVX2 tail lanes use the same f64 evaluation and raise it on both arms). The <= 1 ULP bound is for tmp BEFORE the final + x addition. The final add can
;;;     cancel near zero or sit on the FLT_MAX overflow edge so y itself can differ arbitrarily across arms:
;;;     d=16, s=1+2^-23, x0=1.5, bias=-2^-60, x=-(1.5+2^-23) gives +0 (bits 0, flags 32) on wide versus
;;;     2^-23 (bits 872415232, flags 32) on scalar. The second trigger has x=0 so y=tmp: s=18631*2^50,
;;;     x0=1801*2^53, bias=-1 gives x0*s+bias beyond FLT_MAX in f64, so the scalar single f64->f32 rounding
;;;     of tmp overflows to +Inf (bits 2139095040, flags 40 = FE_OVERFLOW|FE_INEXACT) while the wide
;;;     single-rounded FMA returns FLT_MAX (bits 2139095039, flags 32, FE_INEXACT only). The FE_OVERFLOW is
;;;     therefore already in tmp, not only in the final + x addition, and for the pinned d=16 block lanes it is raised on the scalar arm
;;;     alone (AVX2 tail lanes use f64 on both arms). The test suite pins both exact triggers with fixed independent constants. Dots use fma trees
;;;     in AVX2 versus f64-sequential on the fallback, so random [-2, 2] data agrees with the f64 oracle to
;;;     a few ulps, bounded by (n / 8 + 8) * 2^-24 * sum |a[i] * b[i]| for the AVX2 arm and below 1e-5
;;;     magnitude-normalized in the parity tests. When products near or above 2^128 cancel, the f64
;;;     sum can lose smaller terms, so a finite exact result can come back as Inf with FE_OVERFLOW.
;;;   - Clip NaN behavior: clamp(NaN, lo, hi) = hi (min/max return their second operand on NaN, so
;;;     max(min(NaN, hi), lo) = max(hi, lo) = hi); NaN in mean or isd propagates to the output; NaN lo or hi
;;;     is rejected with -1 before any empty early return. lo > hi (f32-gt) is likewise rejected with -1.
;;;   - Pairwise interaction pairs limit: pairs = F * (F - 1) / 2 is capped independently of rows at 2^30
;;;     (checked with v256-rc-pairs) and rows * pairs is capped independently at 2^30 (checked with
;;;     v256-rc-count); larger products return -1 without touching memory, even when rows == 0. So
;;;     rows=0, flds=46342, d=0 returns -1. When d == 0 the kernel zero-fills all rows * pairs output
;;;     entries before returning 0 (matching rt_interact_ops.h).
;;;
;;; Pre-hardened contracts:
;;;   - All arguments (non-null pointers, dims and element spans at most 2^30, lo > hi) are validated BEFORE any
;;;     empty early return (rows == 0, d == 0, F < 2, n == 0). Invalid calls return -1 without touching memory.
;;;   - v256_recsys_check_overlap performs unsigned u64 byte-range checks, rejecting u64 wraparound fail-closed.
;;;   - v256 has no masked loads or stores, so vector tails are scalar loops that touch only declared
;;;     elements. Buffers ending at an unmapped guard page never fault, and no inactive tail arithmetic
;;;     exists that could raise a spurious FE_INVALID/FE_OVERFLOW/FE_DIVBYZERO (verified with
;;;     fetestexcept). Full blocks use 32-byte unaligned loads/stores only when the whole block lies inside
;;;     the declared range.
;;;   - Scalar f32 values are broadcast via f32->bits + v256-set1-i32 + v256-cast-i256->f32.

;; ---- Shared validation and overlap helpers ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, 0 if they do not or one is empty,
;; or -1 if a range runs past the end of the unsigned address space.
(def v256_recsys_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u< (+ a an) a) (u< (+ b bn) b))
    (return -1))
  (if (or (= an 0) (= bn 0))
    (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Returns 1 when AVX2+FMA3 is active at runtime (honoring ALIEN_NO_AVX2=1), else 0.
;; Startup probe. The host calls this once with getenv("ALIEN_NO_AVX2") != NULL, then the
;; kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_recsys_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

(def v256_recsys_has_avx2_fma () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Allows exact in-place buffers or disjoint ranges, but rejects wraparound even for identical pointers.
(def- v256-rc-ok-alias ((p i64) (q i64) (nbytes i64)) -> i64
  (let ((overlap i64 (call-leaf v256_recsys_check_overlap p nbytes q nbytes)))
    (if (< overlap 0) (return 0))
    (return (if (or (= p q) (= overlap 0)) 1 0))))

;; Checks that two buffers of `a_bytes` and `b_bytes` are completely disjoint; returns 1 if valid, 0 if overlapping.
(def- v256-rc-ok-disjoint ((p i64) (a_bytes i64) (q i64) (b_bytes i64)) -> i64
  (return (if (= (call-leaf v256_recsys_check_overlap p a_bytes q b_bytes) 0) 1 0)))

;; Returns 1 if scalar f32 `x` is NaN, else 0. Tests the integer bits ((bits & 0x7fffffff) > 0x7f800000)
;; so a signaling NaN clip bound returns -1 without trapping even when FE_INVALID is armed.
(def- v256-rc-isnan ((x f32)) -> i64
  (return (if (> (bit-and (f32->bits x) 2147483647) 2139095040) 1 0)))

;; Returns a * b * c if the factors are nonnegative and the product is at most 2^30, else -1. Every division
;; check runs BEFORE multiplying, so no intermediate product can wrap i64.
(def- v256-rc-count ((a i64) (b i64) (c i64)) -> i64
  (if (or (< a 0) (< b 0) (< c 0)) (return -1))
  (if (or (= a 0) (= b 0) (= c 0)) (return 0))
  (if (> a (/ 1073741824 b)) (return -1))
  (let ((ab i64 (* a b)))
    (if (> c (/ 1073741824 ab)) (return -1))
    (return (* ab c))))

;; Returns flds * (flds - 1) / 2 if that value is at most 2^30, else -1, without overflow, checked
;; independently of rows so rows=0 with large flds still returns -1. Callers have already checked flds is
;; at most 2^30. One of flds and flds - 1 is even, so halving the even factor first keeps the division
;; check before the multiply.
(def- v256-rc-pairs ((flds i64)) -> i64
  (if (< flds 2) (return 0))
  (let ((m i64 (- flds 1)))
    (if (= (bit-and m 1) 0)
      (let ((half i64 (/ m 2)))
        (if (> half (/ 1073741824 flds)) (return -1))
        (return (* half flds)))
      (let ((half i64 (/ flds 2)))
        (if (> half (/ 1073741824 m)) (return -1))
        (return (* half m))))))

;; Smallest k with 2^k >= n (0 for n <= 1); n is at most 2^30, so the shift never overflows i64.
(def- v256-rc-clog2 ((n i64)) -> i64
  (let* ((k i64 0) (p i64 1))
    (while (< p n)
      (set! p (shl p 1))
      (set! k (+ k 1)))
    (return k)))

;; One YMM max-abs screen over both dot operands: returns 1 when the f32 dot needs the f64 accumulator.
;; Looks at every element once per operand. The screen is pure integer
;; bit work: clear the sign with v256-and-i256 (0x7fffffff), then keep only the exponent field
;; (0x7f800000) which maps Inf and every NaN to +Inf. For non-negative floats unsigned u32 order is
;; identical to magnitude order, so the f32 max over these sanitized exponents is exactly the integer
;; exponent max and never sees a NaN (quiet NaN therefore cannot raise FE_INVALID here). Inf and NaN
;; both give +Inf and route to the quiet f64 fallback.
(def- v256-rc-guard-256 ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (n i64)) -> i64
  (attrs avx2-fma)
  (local-buf padA 32)
  (local-buf padB 32)
  (let* ((expm i32x8 (v256-set1-i32 2139095040))
         (ma i32x8 (v256-setzero-i256)) (mb i32x8 (v256-setzero-i256)) (i i64 0))
    (while (<= i (- n 16))
      (let* ((a0 f32x8 (v256-loadu-f32 a (+ ao i)))
             (a1 f32x8 (v256-loadu-f32 a (+ ao (+ i 8))))
             (b0 f32x8 (v256-loadu-f32 b (+ bo i)))
             (b1 f32x8 (v256-loadu-f32 b (+ bo (+ i 8)))))
        (set! ma (v256-max-i32 ma (v256-and-i256 (v256-cast-f32->i256 a0) expm)))
        (set! ma (v256-max-i32 ma (v256-and-i256 (v256-cast-f32->i256 a1) expm)))
        (set! mb (v256-max-i32 mb (v256-and-i256 (v256-cast-f32->i256 b0) expm)))
        (set! mb (v256-max-i32 mb (v256-and-i256 (v256-cast-f32->i256 b1) expm))))
      (set! i (+ i 16)))
    (if (<= i (- n 8))
      (progn
        (let* ((a0 f32x8 (v256-loadu-f32 a (+ ao i))) (b0 f32x8 (v256-loadu-f32 b (+ bo i))))
          (set! ma (v256-max-i32 ma (v256-and-i256 (v256-cast-f32->i256 a0) expm)))
          (set! mb (v256-max-i32 mb (v256-and-i256 (v256-cast-f32->i256 b0) expm))))
        (set! i (+ i 8))))
    (v256-storeu-i256 padA 0 ma)
    (v256-storeu-i256 padB 0 mb)
    (let* ((mxa i64 (load-u32 padA 0)) (mxb i64 (load-u32 padB 0)))
      (let ((q i64 0))
        (while (< q 8)
          (let ((ta i64 (load-u32 padA (* q 4))) (tb i64 (load-u32 padB (* q 4))))
            (if (> ta mxa) (set! mxa ta))
            (if (> tb mxb) (set! mxb tb)))
          (set! q (+ q 1))))
      (while (< i n)
        (let* ((ta i64 (bit-and (f32->bits (load-f32 a (+ ao i))) 2139095040))
               (tb i64 (bit-and (f32->bits (load-f32 b (+ bo i))) 2139095040)))
          (if (> ta mxa) (set! mxa ta))
          (if (> tb mxb) (set! mxb tb)))
        (set! i (+ i 1)))
      (return (call-leaf v256-rc-guard-wide (bits->f32 mxa) (bits->f32 mxb) n)))))

;; Returns 1 when the f32 dot of n elements with row maxima ma and mb might overflow or underflow f32, so
;; the caller must accumulate in f64. Only integer f32->bits exponents are used, never f32 squaring: with Ea
;; and Eb the largest stored exponents, the sum of |products| is below 2^(Ea + Eb + clog2(n) - 252), so
;; Ea + Eb + clog2(n) <= 378 keeps every f32 partial sum below 2^127 (overflow screen). The underflow
;; screen routes uniformly tiny rows to f64 as well: Ea + Eb + clog2(n) < 127 (sum below the normal range)
;; means f32 partial sums can underflow to zero with FE_UNDERFLOW|FE_INEXACT where the exact f64 sum is a
;; representable subnormal (2^-75 squared pairs summing to 2^-149, or 2048 of them summing to 2^-139).
;; It does not route uniformly tiny rows whose exponent sum is at or above 127: uniform 2^-66 * (1 + 2^-10)
;; at d=64 stays on f32 and gives bits 8404992 versus the exact 8405000 with flags 48 (see file header);
;; at d=64 uniform rows first route to f64 at 2^-67 downward. A large element in one row can mask tiny
;; products the same way, so the screen stays on f32; wide dots then carry an absolute underflow term at
;; most d * 2^-126 (see file header). Two exactly-zero maxima stay on f32 (the
;; dot is exactly zero). A max of +Inf also routes to f64.
(def- v256-rc-guard-wide ((ma f32) (mb f32) (n i64)) -> i64
  (let* ((ta i64 (bit-and (f32->bits ma) 2139095040))
         (tb i64 (bit-and (f32->bits mb) 2139095040)))
    (if (or (>= ta 2139095040) (>= tb 2139095040))
      (return 1))
    (if (and (= (f32->bits ma) 0) (= (f32->bits mb) 0))
      (return 0))
    (let* ((ea i64 (bit-and (shr ta 23) 255)) (eb i64 (bit-and (shr tb 23) 255))
           (tot i64 (+ (+ ea eb) (call-leaf v256-rc-clog2 n))))
      (if (or (> tot 378) (< tot 127))
        (return 1)
        (return 0)))))

;; Sequential f64 dot of n elements from two rows, rounded once with f64->f32 by the caller. The widened
;; product of two finite f32 values is exact, and the sum of at most 2^30 such products cannot overflow f64.
(def- v256-rc-dot-wide ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (n i64)) -> f64
  (let* ((s f64 0.0) (i i64 0))
    (while (< i n)
      (set! s (f64+ s (f64* (f32->f64 (load-f32 a (+ ao i))) (f32->f64 (load-f32 b (+ bo i))))))
      (set! i (+ i 1)))
    (return s)))

;; ---- Row dot products ----

;; AVX2+FMA3 f32x8 dot product of n elements from two rows, with a scalar tail. A YMM max-abs screen routes
;; overflow-risk or Inf rows to the f64 accumulator before any f32 partial sum is computed, and a non-finite
;; reduced result recomputes in f64 as a safety net (huge near-2^128 cancellations can still give Inf, see header).
(def- v256-rc-dot-256 ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (n i64)) -> f32
  (attrs avx2-fma)
  (if (= (call-leaf v256-rc-guard-256 a ao b bo n) 1)
    (return (f64->f32 (call-leaf v256-rc-dot-wide a ao b bo n))))
  (let* ((acc f32x8 (v256-setzero-f32)) (i i64 0))
    (while (<= i (- n 16))
      (set! acc (v256-fmadd-f32 (v256-loadu-f32 a (+ ao i)) (v256-loadu-f32 b (+ bo i)) acc))
      (set! acc (v256-fmadd-f32 (v256-loadu-f32 a (+ ao (+ i 8))) (v256-loadu-f32 b (+ bo (+ i 8))) acc))
      (set! i (+ i 16)))
    (if (<= i (- n 8))
      (progn
        (set! acc (v256-fmadd-f32 (v256-loadu-f32 a (+ ao i)) (v256-loadu-f32 b (+ bo i)) acc))
        (set! i (+ i 8))))
    (let ((r f32 (v256-hsum-f32 acc)))
      (while (< i n)
        (set! r (f32+ r (f32* (load-f32 a (+ ao i)) (load-f32 b (+ bo i)))))
        (set! i (+ i 1)))
      (if (>= (bit-and (f32->bits r) 2139095040) 2139095040)
        (return (f64->f32 (call-leaf v256-rc-dot-wide a ao b bo n))))
      (return r))))

;; Scalar dot of n elements from two rows, always accumulated directly in f64 and rounded once by the caller
;; path (zero prescan pass). The widened product of two finite f32 values is exact and the sum of at most
;; 2^30 such products cannot overflow f64 (the f64 sum can still round so the f32 result is Inf, see header).
(def- v256-rc-dot-scalar ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (n i64)) -> f32
  (return (f64->f32 (call-leaf v256-rc-dot-wide a ao b bo n))))

;; ---- DCN-v1 cross layer ----

;; AVX2+FMA3 body for one row: y = x0 .* s + bias + x, with s = dot(x, w) computed by the caller.
(def- v256-dcn-row-256 ((y (ptr f32 mut)) (yb i64) (x (ptr f32)) (xb i64) (x0 (ptr f32)) (xb0 i64)
                       (bias (ptr f32)) (d i64) (s f32)) -> i64
  (attrs avx2-fma)
  (let* ((vs f32x8 (v256-cast-i256->f32 (v256-set1-i32 (f32->bits s))))
         (j i64 0))
    (while (<= j (- d 16))
      (v256-storeu-f32 y (+ yb j)
        (v256-add-f32 (v256-fmadd-f32 (v256-loadu-f32 x0 (+ xb0 j)) vs (v256-loadu-f32 bias j))
                      (v256-loadu-f32 x (+ xb j))))
      (v256-storeu-f32 y (+ yb (+ j 8))
        (v256-add-f32 (v256-fmadd-f32 (v256-loadu-f32 x0 (+ xb0 (+ j 8))) vs (v256-loadu-f32 bias (+ j 8)))
                      (v256-loadu-f32 x (+ xb (+ j 8)))))
      (set! j (+ j 16)))
    (if (<= j (- d 8))
      (progn
        (v256-storeu-f32 y (+ yb j)
          (v256-add-f32 (v256-fmadd-f32 (v256-loadu-f32 x0 (+ xb0 j)) vs (v256-loadu-f32 bias j))
                        (v256-loadu-f32 x (+ xb j))))
        (set! j (+ j 8))))
    (while (< j d)
      (put-f32! y (+ yb j)
        (f32+ (f64->f32 (f64+ (f64* (f32->f64 (load-f32 x0 (+ xb0 j))) (f32->f64 s))
                            (f32->f64 (load-f32 bias j))))
              (load-f32 x (+ xb j))))
      (set! j (+ j 1)))
    (return 0)))

;; Scalar body for one row: y = x0 .* s + bias + x, with s = dot(x, w) computed by the caller. Both arms
;; use the same two steps in the same order: tmp = f32(x0 * s + bias) with one f32 rounding on the
;; single-rounding AVX2+FMA3 arm (v256-fmadd-f32) versus f64 evaluation rounded once here, then y = f32(tmp + x)
;; with one f32 addition (v256-add-f32 versus f32+). Typed Alien-S has no scalar f32-fma, so the f64 road
;; can differ from single rounding by at most 1 ulp on tmp BEFORE the final + x (see file header; the
;; final add can cancel near zero or overflow at FLT_MAX so y can differ arbitrarily). For AVX2-block lanes
;; the wide arm is the single-rounded reference truth for tmp; AVX2 tail lanes use f64 on both arms.
(def- v256-dcn-row-scalar ((y (ptr f32 mut)) (yb i64) (x (ptr f32)) (xb i64) (x0 (ptr f32)) (xb0 i64)
                          (bias (ptr f32)) (d i64) (s f32)) -> i64
  (let ((j i64 0))
    (while (< j d)
      (put-f32! y (+ yb j)
        (f32+ (f64->f32 (f64+ (f64* (f32->f64 (load-f32 x0 (+ xb0 j))) (f32->f64 s))
                            (f32->f64 (load-f32 bias j))))
              (load-f32 x (+ xb j))))
      (set! j (+ j 1)))
    (return 0)))

;; DCN-v1 cross layer: y[b,d] = x0[b,d] * dot(x[b,:], w[:]) + bias[d] + x[b,d] over `rows` rows of `d` elements.
;; Validates all arguments before any empty early return. y may alias x or x0 exactly (same base) but must be
;; disjoint from w and bias; partial overlap with any operand is rejected.
(def v256_dcn_cross_f32 ((rows i64) (d i64) (y (ptr f32 mut)) (x (ptr f32)) (x0 (ptr f32))
                         (w (ptr f32)) (bias (ptr f32))) -> i64
  (if (or (< rows 0) (> rows 1073741824) (< d 0) (> d 1073741824)
        (= (ptr-addr y) 0) (= (ptr-addr x) 0) (= (ptr-addr x0) 0)
        (= (ptr-addr w) 0) (= (ptr-addr bias) 0)
        (= (call-leaf v256-rc-count rows d 1) -1))
    (return -1))
  (let* ((bytes i64 (* (* rows d) 4))
         (dbytes i64 (* d 4))
         (ya i64 (ptr-addr y))
         (xa i64 (ptr-addr x))
         (x0a i64 (ptr-addr x0))
         (wa i64 (ptr-addr w))
         (ba i64 (ptr-addr bias)))
    (if (or (= (call-leaf v256-rc-ok-alias ya xa bytes) 0)
            (= (call-leaf v256-rc-ok-alias ya x0a bytes) 0)
            (= (call-leaf v256-rc-ok-disjoint ya bytes wa dbytes) 0)
            (= (call-leaf v256-rc-ok-disjoint ya bytes ba dbytes) 0))
      (return -1)))
  (if (or (= rows 0) (= d 0))
    (return 0))
  (if (and (cpu-has-avx2-fma) (or (>= d 24) (= (bit-and d -4) 16)))
    (let ((b i64 0))
      (while (< b rows)
        (let* ((off i64 (* b d))
               (s f32 (call-leaf v256-rc-dot-256 x off w 0 d)))
          (call-leaf v256-dcn-row-256 y off x off x0 off bias d s))
        (set! b (+ b 1)))
      (return 0)))
  (let ((b i64 0))
    (while (< b rows)
      (let* ((off i64 (* b d))
             (s f32 (call-leaf v256-rc-dot-scalar x off w 0 d)))
        (call-leaf v256-dcn-row-scalar y off x off x0 off bias d s))
      (set! b (+ b 1)))
    (return 0)))

;; ---- DLRM pairwise dot interaction ----

;; Scalar pairwise interaction over flds x d row-major embeddings at base offset e0.
(def- v256-interact-scalar ((y (ptr f32 mut)) (yo i64) (e (ptr f32)) (e0 i64) (flds i64) (d i64)) -> i64
  (let* ((i i64 0))
    (while (< i flds)
      (let* ((base i64 (- (* i flds) (/ (* i (+ i 1)) 2)))
             (j i64 (+ i 1)))
        (while (< j flds)
          (put-f32! y (+ yo (+ base (- (- j i) 1)))
                    (call-leaf v256-rc-dot-scalar e (+ e0 (* i d)) e (+ e0 (* j d)) d))
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))

;; AVX2+FMA3 pairwise interaction over flds x d row-major embeddings at base offset e0.
(def- v256-interact-256 ((y (ptr f32 mut)) (yo i64) (e (ptr f32)) (e0 i64) (flds i64) (d i64)) -> i64
  (attrs avx2-fma)
  (let* ((i i64 0))
    (while (< i flds)
      (let* ((base i64 (- (* i flds) (/ (* i (+ i 1)) 2)))
             (j i64 (+ i 1)))
        (while (< j flds)
          (put-f32! y (+ yo (+ base (- (- j i) 1)))
                    (call-leaf v256-rc-dot-256 e (+ e0 (* i d)) e (+ e0 (* j d)) d))
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))

;; DLRM pairwise dot interaction: out[b,p(i,j)] = dot(E[b,i,:], E[b,j,:]) for 0 <= i < j < flds, over `rows`
;; row-major flds x d embeddings. Validates all arguments before any empty early return. out must be disjoint
;; from E; partial or exact overlap with E is rejected.
(def v256_dot_interact_f32 ((rows i64) (flds i64) (d i64) (y (ptr f32 mut)) (e (ptr f32))) -> i64
  (if (or (< rows 0) (> rows 1073741824) (< flds 0) (> flds 1073741824) (< d 0) (> d 1073741824)
        (= (ptr-addr y) 0) (= (ptr-addr e) 0)
        (= (call-leaf v256-rc-count rows flds d) -1))
    (return -1))
  (let* ((pairs i64 (call-leaf v256-rc-pairs flds))
         (ycount i64 (call-leaf v256-rc-count rows (if (< pairs 0) 0 pairs) 1))
         (ecount i64 (call-leaf v256-rc-count rows flds d)))
    (if (or (= pairs -1) (= ycount -1) (= ecount -1)
            (= (call-leaf v256-rc-ok-disjoint (ptr-addr y) (* ycount 4) (ptr-addr e) (* ecount 4)) 0))
      (return -1))
    (if (= rows 0)
      (return 0))
    (if (< flds 2)
      (return 0))
    (if (= d 0)
      (let* ((total i64 ycount) (i i64 0))
        (while (< i total)
          (put-f32! y i 0.0)
          (set! i (+ i 1)))
        (return 0)))
    (if (and (cpu-has-avx2-fma) (or (>= d 64) (= d 48) (and (>= d 56) (<= d 60))))
      (let* ((b i64 0))
        (while (< b rows)
          (call-leaf v256-interact-256 y (* b pairs) e (* b (* flds d)) flds d)
          (set! b (+ b 1)))
        (return 0)))
    (let* ((b i64 0))
      (while (< b rows)
        (call-leaf v256-interact-scalar y (* b pairs) e (* b (* flds d)) flds d)
        (set! b (+ b 1)))
      (return 0))))

;; ---- Feature clamp + z-score ----

;; AVX2+FMA3 body: out = (clamp(x, lo, hi) - mean) * isd.
(def- v256-clip-256 ((y (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (isd (ptr f32)) (n i64)
                    (lo i64) (hi i64)) -> i64
  (attrs avx2-fma)
  (let* ((vlo f32x8 (v256-cast-i256->f32 (v256-set1-i32 lo)))
         (vhi f32x8 (v256-cast-i256->f32 (v256-set1-i32 hi)))
         (i i64 0))
    (while (<= i (- n 16))
      (v256-storeu-f32 y i
        (v256-mul-f32
          (v256-sub-f32 (v256-max-f32 (v256-min-f32 (v256-loadu-f32 x i) vhi) vlo) (v256-loadu-f32 mean i))
          (v256-loadu-f32 isd i)))
      (v256-storeu-f32 y (+ i 8)
        (v256-mul-f32
          (v256-sub-f32 (v256-max-f32 (v256-min-f32 (v256-loadu-f32 x (+ i 8)) vhi) vlo) (v256-loadu-f32 mean (+ i 8)))
          (v256-loadu-f32 isd (+ i 8))))
      (set! i (+ i 16)))
    (if (<= i (- n 8))
      (progn
        (v256-storeu-f32 y i
          (v256-mul-f32
            (v256-sub-f32 (v256-max-f32 (v256-min-f32 (v256-loadu-f32 x i) vhi) vlo) (v256-loadu-f32 mean i))
            (v256-loadu-f32 isd i)))
        (set! i (+ i 8))))
    (while (< i n)
      (put-f32! y i
        (f32* (f32- (f32-max (f32-min (load-f32 x i) (bits->f32 hi)) (bits->f32 lo)) (load-f32 mean i)) (load-f32 isd i)))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar body: out = (clamp(x, lo, hi) - mean) * isd.
(def- v256-clip-scalar ((y (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (isd (ptr f32)) (n i64)
                       (lo f32) (hi f32)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! y i
        (f32* (f32- (f32-max (f32-min (load-f32 x i) hi) lo) (load-f32 mean i)) (load-f32 isd i)))
      (set! i (+ i 1)))
    (return 0)))

;; Fused clamp-to-[lo,hi] + z-score: out[i] = (clamp(x[i], lo, hi) - mean[i]) * isd[i] for n elements.
;; Validates all arguments (including lo > hi) before any empty early return. out may alias x exactly (same
;; base) but must be disjoint from mean and isd.
(def v256_feat_clip_zscore_f32 ((n i64) (y (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (isd (ptr f32))
                                (lo f32) (hi f32)) -> i64
  (if (or (< n 0) (> n 1073741824)
        (= (ptr-addr y) 0) (= (ptr-addr x) 0) (= (ptr-addr mean) 0) (= (ptr-addr isd) 0)
        (= (call-leaf v256-rc-isnan lo) 1) (= (call-leaf v256-rc-isnan hi) 1)
        (= (f32-gt lo hi) 1))
    (return -1))
  (let* ((bytes i64 (* n 4))
         (ya i64 (ptr-addr y))
         (xa i64 (ptr-addr x))
         (ma i64 (ptr-addr mean))
         (ia i64 (ptr-addr isd)))
    (if (or (= (call-leaf v256-rc-ok-alias ya xa bytes) 0)
            (= (call-leaf v256-rc-ok-disjoint ya bytes ma bytes) 0)
            (= (call-leaf v256-rc-ok-disjoint ya bytes ia bytes) 0))
      (return -1)))
  (if (= n 0)
    (return 0))
  (if (and (cpu-has-avx2-fma) (>= n 8))
    (return (call-leaf v256-clip-256 y x mean isd n (f32->bits lo) (f32->bits hi))))
  (return (call-leaf v256-clip-scalar y x mean isd n lo hi)))
