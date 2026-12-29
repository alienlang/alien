;;; ext/ml/rt_aln/cpu/simd/v256/simd_v256_ml.als -- v256 (AVX2 + FMA3 + F16C) ML kernels
;;;
;;; Freestanding Typed Alien-S: no heap, no libc. CPU dispatch reads the (cpu-has-avx2-fma)
;;; flag word set once by v256_ml_init from CPUID/XGETBV (AVX2, FMA, F16C with YMM state).
;;; Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v256/simd_v256_ml.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir --out-obj simd_v256_ml.o
;;; Dispatch: every kernel takes its v256 (cpu-has-avx2-fma) path when the CPU has AVX2, FMA
;;; and F16C with YMM state saved, and the work is wide enough. GEMM with m < 4 or n < 16
;;; runs scalar at any K (any size), RMSNorm with n < 8 runs scalar, and conversions with
;;; n >= 8 take the vector path when the CPU allows it, while conversions with n < 8 are
;;; scalar on both paths. Without that, or with ALIEN_NO_AVX2=1,
;;; the same entry point runs an exact scalar path.
;;; The host must call v256_ml_init once with the ALIEN_NO_AVX2 switch before any kernel.
;;; Until then (cpu-has-avx2-fma) is 0 and kernels run scalar only.
;;;
;;; Layouts: A is row-major [M, K] f32, B is row-major [K, N] f32 so B[k, :] is N-contiguous
;;; and C is row-major [M, N] f32. RMSNorm x and dst are row-major [rows, n] f32 with w [n]
;;; f32. Conversions map n f32 to n f16 (dst counted in f16 elements).
;;;
;;; Contract: every entry point checks every argument first, even when a dimension is 0. It
;;; returns -1 before any write if a dimension is negative or above 2^30, or for RMSNorm if
;;; rows * n is above 2^30 (1073741824) even when rows and n individually pass, or if a
;;; non-empty operand span runs past 2^64 and wraps to a lower address (a span ending
;;; exactly at 2^64 does not wrap), or if a required pointer is NULL, eps is not finite
;;; or negative (negative includes -0.0 and any negative subnormal, tested on the
;;; integer bit pattern so DAZ cannot hide it), or a destination overlaps an input
;;; except for the exact in-place cases below. 0 means success.
;;; Empty work returns 0 and writes nothing, except K = 0 in GEMM which writes exact +0.0.
;;; Pointers need no alignment. No access leaves an operand: v256 has no masked loads, so
;;; tails are scalar loops. RMSNorm allows dst == x (exact same pointer, any rows) and
;;; dst == w when rows == 1 (exact same pointer, still checked before any write); every other
;;; partial overlap, and dst == w when rows > 1, returns -1 before any write, on both the
;;; AVX2 and scalar paths. GEMM allows A and B to alias or share one buffer (A/B overlap
;;; is never checked) while C may not overlap A or B.
;;;
;;; GEMM shape is 4x16 register-tiled, not cache-blocked: eight f32x8 accumulators share one
;;; B load pair per K step for four A rows, B is loaded unpacked with unaligned loads, and
;;; there is no K or N cache blocking or packing. The interior 4x16 tiles use v256-fmadd
;;; (rounded once); edge tiles that do not fill a 4x16 tile use scalar mul+add (rounded
;;; twice), so thread splits must be on multiples of 4 rows (M-block = 4) to stay bit-for-bit
;;; identical. Splits where both chunks start on multiples of 4 are bit-identical on every
;;; input by design; the suite checks that claim with fractional inputs across partial
;;; row groups and the m-4 tile boundary. Non-multiple-of-4 splits mix FMA tiles with
;;; mul+add tiles, so they have different rounding and no bit-parity guarantee for
;;; general inputs; they are still exact for small-integer inputs, and the suite checks
;;; value agreement there.
;;;
;;; Numeric notes: GEMM sums K in order. Products and partial sums that overflow to infinity
;;; are exact IEEE results on both paths, except that FMA avoids intermediate overflow by
;;; rounding once (-FLT_MAX + 2 * FLT_MAX gives FLT_MAX on AVX2 FMA tiles versus +Inf
;;; with FE_OVERFLOW when scalar mul+add would overflow the product first). RMSNorm sums
;;; squares in f64 on the scalar path and in f64 blocks on the vector path (f32 lanes
;;; flushed to an f64 accumulator every 256 elements). The 256-element flush bounds
;;; long-row error to below 1.3e-6 relative with default rounding and a normal result
;;; (about 11 ULP at n = 2^24 + 5); it is not exact for long rows. The vector path
;;; screens the integer biased exponent of x (mask 0x7F800000 = 2139095040) with the
;;; n-scaled bound (biased exponent <= 170 guarantees n * x^2 < 2^118 even at
;;; n = 2^30, plus 256-element block < 2^96) before any f32 FMA, so finite inputs
;;; with large x or large n route to the f64 slow path with 0 FE_OVERFLOW on the
;;; listed mask (INVALID | DIVBYZERO | OVERFLOW). eps is finite and with default rounding, for finite x the mean is below 2^256, and mean + eps does not overflow f64
;;; (the 2^118 bound holds on the fast path only); eps alone cannot make the result overflow. An exact zero row writes
;;; exact +0.0 without a divide, even with eps = 0.
;;; Finite inputs whose true RMSNorm result overflows f32 (for example w = FLT_MAX
;;; with x = [3, 0, ...]) legitimately produce Inf on both paths and set FE_OVERFLOW
;;; there; the 0-flag promise covers only the tested overflow-free finite cases, not
;;; those overflow-result inputs. F32 to F16 narrowing and F16 to F32 widening are
;;; bit-identical across all inputs on both paths, but flag behavior differs by
;;; design: only narrowing can set FE_INEXACT on the hardware vector paths
;;; (widening is exact), and they also set FE_UNDERFLOW on subnormal or
;;; underflow narrowing results such as 1e-10, and FE_OVERFLOW on finite
;;; results above 65504 that round to infinity, and a signaling NaN sets FE_INVALID,
;;; while the integer-bit scalar paths set no FP flags. Exact subnormal results
;;; that are exactly representable set no underflow on either path.
;;; To use many threads, give each one a range of rows of C or of rows of RMSNorm on
;;; multiples of 4 for GEMM; kernels share no state.

;; Startup probe. The host calls this once with getenv("ALIEN_NO_AVX2") != NULL, then the
;; kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_ml_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; ---- Range test and feature query ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts
;; are unsigned. A range that runs past the end of the address space counts as overlapping;
;; an empty range overlaps nothing.
(def v256_ml_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 if [a, a + len) wraps past 2^64, else 0. Empty spans never wrap.
(def- ml-span-wraps ((a u64) (len u64)) -> i64
  (if (= len 0) (return 0))
  (return (if (u< (+ a (- len 1)) a) 1 0)))

;; Returns 1 when the kernels take their AVX2 + FMA3 + F16C paths, else 0.
(def v256_ml_has_avx2_f16c () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- ml-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns 1 if x is finite (not NaN or infinity), else 0.
(def- ml-f64-isfinite ((x f64)) -> i64
  (return (if (< (bit-and (f64->bits x) 9223372036854775807) 9218868437227405312) 1 0)))

;; Views a halfword operand as bytes, the element type byte v128 loads accept.
(def- ml-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; Writable counterpart of ml-as-bytes.
(def- ml-as-bytes-mut ((h (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr h) 0)))

;; ---- Scalar GEMM ----

;; Fills n elements from dst with +0.0.
(def- ml-zero ((dst (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; F32 sum of one A row dotted with one B column over K elements, in order.
(def- ml-dot-scalar ((a (ptr f32)) (ao i64) (b (ptr f32)) (bo i64) (k i64) (n i64)) -> f32
  (let* ((s f32 0.0) (i i64 0))
    (while (< i k)
      (set! s (f32+ s (f32* (ptr-load-f32 a (+ ao i)) (ptr-load-f32 b (+ bo (* i n))))))
      (set! i (+ i 1)))
    (return s)))

;; Scalar C = A @ B for row-major A [M, K], B [K, N] and C [M, N].
(def- ml-gemm-scalar ((m i64) (n i64) (k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut))) -> i64
  (let ((r i64 0))
    (while (< r m)
      (let ((col i64 0))
        (while (< col n)
          (ptr-put-f32! c (+ (* r n) col) (call-leaf ml-dot-scalar a (* r k) b col k n))
          (set! col (+ col 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Scalar one tile of C at (r0, c0) with r1 - r0 rows and c1 - c0 columns, for tails.
(def- ml-gemm-tile-scalar ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (r0 i64) (r1 i64) (c0 i64) (c1 i64)
                           (k i64) (n i64)) -> i64
  (let ((r i64 r0))
    (while (< r r1)
      (let ((col i64 c0))
        (while (< col c1)
          (ptr-put-f32! c (+ (* r n) col) (call-leaf ml-dot-scalar a (* r k) b col k n))
          (set! col (+ col 1))))
      (set! r (+ r 1)))
    (return 0)))

;; ---- Vector GEMM ----

;; One 4x16 tile of C at (r, col): four rows and sixteen columns, K in order, eight f32x8
;; accumulators sharing one B load pair per step. Rows are 4 wide (four accumulators share
;; each B load), so spill-free tiles fit in registers.
(def- ml-gemm-4x16 ((a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut)) (r i64) (col i64) (n i64) (k i64)) -> i64
  (attrs avx2-fma)
  (let* ((c00 f32x8 (v256-setzero-f32)) (c01 f32x8 (v256-setzero-f32))
         (c10 f32x8 (v256-setzero-f32)) (c11 f32x8 (v256-setzero-f32))
         (c20 f32x8 (v256-setzero-f32)) (c21 f32x8 (v256-setzero-f32))
         (c30 f32x8 (v256-setzero-f32)) (c31 f32x8 (v256-setzero-f32))
         (kk i64 0) (base i64 (* r k)))
    (while (< kk k)
      (let* ((bo i64 (+ (* kk n) col))
             (b0 f32x8 (v256-loadu-f32 b bo))
             (b1 f32x8 (v256-loadu-f32 b (+ bo 8)))
             (a0 f32x8 (v256-set1-f32 (ptr-load-f32 a (+ base kk))))
             (a1 f32x8 (v256-set1-f32 (ptr-load-f32 a (+ (+ base k) kk))))
             (a2 f32x8 (v256-set1-f32 (ptr-load-f32 a (+ (+ base (* 2 k)) kk))))
             (a3 f32x8 (v256-set1-f32 (ptr-load-f32 a (+ (+ base (* 3 k)) kk)))))
        (set! c00 (v256-fmadd-f32 a0 b0 c00))
        (set! c01 (v256-fmadd-f32 a0 b1 c01))
        (set! c10 (v256-fmadd-f32 a1 b0 c10))
        (set! c11 (v256-fmadd-f32 a1 b1 c11))
        (set! c20 (v256-fmadd-f32 a2 b0 c20))
        (set! c21 (v256-fmadd-f32 a2 b1 c21))
        (set! c30 (v256-fmadd-f32 a3 b0 c30))
        (set! c31 (v256-fmadd-f32 a3 b1 c31)))
      (set! kk (+ kk 1)))
    (v256-storeu-f32 c (+ (* r n) col) c00)
    (v256-storeu-f32 c (+ (+ (* r n) col) 8) c01)
    (v256-storeu-f32 c (+ (* (+ r 1) n) col) c10)
    (v256-storeu-f32 c (+ (+ (* (+ r 1) n) col) 8) c11)
    (v256-storeu-f32 c (+ (* (+ r 2) n) col) c20)
    (v256-storeu-f32 c (+ (+ (* (+ r 2) n) col) 8) c21)
    (v256-storeu-f32 c (+ (* (+ r 3) n) col) c30)
    (v256-storeu-f32 c (+ (+ (* (+ r 3) n) col) 8) c31)
    (return 0)))

;; Tiled C = A @ B: 4-row by 16-column tiles, vector in the interior, scalar on the edge.
(def- ml-gemm-tiled ((m i64) (n i64) (k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut))) -> i64
  (attrs avx2-fma)
  (let ((r i64 0))
    (while (< r m)
      (let ((col i64 0))
        (while (< col n)
          (if (and (<= (+ r 4) m) (<= (+ col 16) n))
            (call-leaf ml-gemm-4x16 a b c r col n k)
            (call-leaf ml-gemm-tile-scalar a b c r (if (< (+ r 4) m) (+ r 4) m) col (if (< (+ col 16) n) (+ col 16) n) k n))
          (set! col (+ col 16)))
      (set! r (+ r 4))))
    (return 0)))

;; ---- RMSNorm ----

;; Largest biased exponent over n elements from off, with a vector pass. The running maximum
;; keeps one lane per position, so the final 8-lane reduce runs once per row.
(def- ml-max-exp ((x (ptr f32)) (off i64) (n i64)) -> i64
  (attrs avx2-fma)
  (local-buf pad 32)
  (let* ((m i32x8 (v256-setzero-i256)) (mask i32x8 (v256-set1-i32 2139095040)) (i i64 0))
    (while (<= i (- n 8))
      (let ((e i32x8 (v256-srli-i32 (v256-and-i256 (v256-cast-f32->i256 (v256-loadu-f32 x (+ off i))) mask) 23)))
        (set! m (v256-max-i32 m e)))
      (set! i (+ i 8)))
    (v256-storeu-i256 pad 0 m)
    (let* ((e0 i64 (load-u32 pad 0)) (e1 i64 (load-u32 pad 4)) (e2 i64 (load-u32 pad 8)) (e3 i64 (load-u32 pad 12))
           (e4 i64 (load-u32 pad 16)) (e5 i64 (load-u32 pad 20)) (e6 i64 (load-u32 pad 24)) (e7 i64 (load-u32 pad 28))
           (top i64 e0))
      (if (> e1 top) (set! top e1))
      (if (> e2 top) (set! top e2))
      (if (> e3 top) (set! top e3))
      (if (> e4 top) (set! top e4))
      (if (> e5 top) (set! top e5))
      (if (> e6 top) (set! top e6))
      (if (> e7 top) (set! top e7))
      (while (< i n)
        (let ((q i64 (bit-and (shr (f32->bits (ptr-load-f32 x (+ off i))) 23) 255)))
          (if (> q top) (set! top q)))
        (set! i (+ i 1)))
      (return top))))

;; Sum of squares of n elements from off, f32 lanes flushed to f64 every 256 elements.
;; The caller guarantees the 256-element blocks cannot overflow to infinity, so the f32
;; vector sum per block stays in range and the f64 total stays exact for long rows.
(def- ml-sumsq-fast ((x (ptr f32)) (off i64) (n i64)) -> f64
  (attrs avx2-fma)
  (let* ((acc f64 0.0) (i i64 0))
    (while (< i n)
      (let* ((block-end i64 (if (< (+ i 256) n) (+ i 256) n)) (s f32x8 (v256-setzero-f32)) (j i64 i))
        (while (<= j (- block-end 8))
          (let ((v f32x8 (v256-loadu-f32 x (+ off j))))
            (set! s (v256-fmadd-f32 v v s)))
          (set! j (+ j 8)))
        (set! acc (f64+ acc (f32->f64 (v256-hsum-f32 s))))
        (while (< j block-end)
          (let ((w f32 (ptr-load-f32 x (+ off j))))
            (set! acc (f64+ acc (f32->f64 (f32* w w)))))
          (set! j (+ j 1)))
        (set! i block-end)))
    (return acc)))

;; Sum of squares in f64, where the square of any finite f32 is exact.
(def- ml-sumsq-slow ((x (ptr f32)) (off i64) (n i64)) -> f64
  (let* ((acc f64 0.0) (i i64 0))
    (while (< i n)
      (let ((v f64 (f32->f64 (ptr-load-f32 x (+ off i)))))
        (set! acc (f64+ acc (f64* v v))))
      (set! i (+ i 1)))
    (return acc)))

;; Largest |w[i]| of n weights, or +0.0 for none. max returns its second operand on NaN, so
;; the running maximum comes second.
(def- ml-max-abs ((w (ptr f32)) (n i64)) -> f32
  (let* ((m f32 0.0) (i i64 0))
    (while (< i n)
      (let ((q f32 (f32-abs (ptr-load-f32 w i))))
        (set! m (f32-max q m)))
      (set! i (+ i 1)))
    (return m)))

;; dst[off + i] = x[off + i] * r * w[i], where big is r * 2^64. The extra 2^64 keeps a small
;; x * r below the f32 range until a large weight brings it back.
(def- ml-scale-w ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (w (ptr f32)) (n i64) (big f32)) -> i64
  (attrs avx2-fma)
  (let* ((vr f32x8 (v256-set1-f32 big)) (vd f32x8 (v256-set1-f32 5.421010862427522e-20)) (i i64 0))
    (while (<= i (- n 8))
      (let* ((j i64 (+ off i))
             (v f32x8 (v256-mul-f32 (v256-mul-f32 (v256-loadu-f32 x j) vr) (v256-loadu-f32 w i))))
        (v256-storeu-f32 dst j (v256-mul-f32 v vd)))
      (set! i (+ i 8)))
    (while (< i n)
      (ptr-put-f32! dst (+ off i) (f32* (f32* (f32* (ptr-load-f32 x (+ off i)) big) (ptr-load-f32 w i)) 5.421010862427522e-20))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar f64 form of one RMSNorm row. An exact zero sum writes exact +0.0, never 0/0.
(def- ml-rmsnorm-slow ((dst (ptr f32 mut)) (x (ptr f32)) (off i64) (w (ptr f32)) (n i64) (eps f64)) -> i64
  (let* ((sum f64 (call-leaf ml-sumsq-slow x off n)) (i i64 0))
    (if (= (f64-eq sum 0.0) 1)
      (progn
        (while (< i n)
          (ptr-put-f32! dst (+ off i) 0.0)
          (set! i (+ i 1)))
        (return 0)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps)))))
      (while (< i n)
        (let ((v f64 (f64* (f32->f64 (ptr-load-f32 x (+ off i))) r)))
          (ptr-put-f32! dst (+ off i) (f64->f32 (f64* v (f32->f64 (ptr-load-f32 w i))))))
        (set! i (+ i 1)))
      (return 0))))

;; ---- Conversions ----

;; F32 to F16 with 8 conversions per F16C (VCVTPS2PH) step, then a scalar tail. The
;; hardware vector path sets FP flags (FE_INEXACT, plus FE_UNDERFLOW or FE_OVERFLOW as
;; the result requires) while the integer-bit scalar tail and scalar path set none, but
;; both produce bit-identical u16 across all 2^32 f32 inputs.
(def- ml-cvt-fast ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (attrs avx2-fma)
  (let-mv ((dstb (ptr u8 mut)) (u0 i64)) (call-leaf ml-as-bytes-mut dst)
    (let ((i i64 0))
      (while (<= i (- n 8))
        (ptr-put-v128! dstb (* i 2) (v256-cvtps-ph (v256-loadu-f32 src i)))
        (set! i (+ i 8)))
      (while (< i n)
        (ptr-put-u16! dst i (f32->f16-bits (ptr-load-f32 src i)))
        (set! i (+ i 1)))
      (return 0))))

;; F32 to F16 with the portable integer scalar form for n elements.
(def- ml-cvt-scalar ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-u16! dst i (f32->f16-bits (ptr-load-f32 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; F16 to F32 with 8 conversions per F16C step, then a scalar tail.
(def- ml-wide-fast ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (attrs avx2-fma)
  (let-mv ((srcb (ptr u8)) (u0 i64)) (call-leaf ml-as-bytes src)
    (let ((i i64 0))
      (while (<= i (- n 8))
        (v256-storeu-f32 dst i (v256-cvtph-f32 (ptr-load-v128 srcb (* i 2))))
        (set! i (+ i 8)))
      (while (< i n)
        (ptr-put-f32! dst i (f16-bits->f32 (ptr-load-u16 src i)))
        (set! i (+ i 1)))
      (return 0))))

;; F16 to F32 with the portable integer scalar form for n elements.
(def- ml-wide-scalar ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i (f16-bits->f32 (ptr-load-u16 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Entry points ----

;; C[M, N] = A[M, K] @ B[K, N], f32 throughout. Returns -1 before any write on bad arguments.
(def v256_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr f32)) (b (ptr f32)) (c (ptr f32 mut))) -> i64
  (if (or (= (call-leaf ml-dim-ok m) 0) (= (call-leaf ml-dim-ok n) 0) (= (call-leaf ml-dim-ok k) 0)
          (ptr-null? a) (ptr-null? b) (ptr-null? c))
    (return -1))
  (if (or (= (call-leaf ml-span-wraps (ptr-addr a) (* (* m k) 4)) 1)
          (= (call-leaf ml-span-wraps (ptr-addr b) (* (* k n) 4)) 1)
          (= (call-leaf ml-span-wraps (ptr-addr c) (* (* m n) 4)) 1))
    (return -1))
  (if (or (= (call-leaf v256_ml_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr a) (* (* m k) 4)) 1)
          (= (call-leaf v256_ml_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr b) (* (* k n) 4)) 1))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf ml-zero c (* m n))))
  (if (cpu-has-avx2-fma)
    (if (and (>= m 4) (>= n 16))
      (return (call-leaf ml-gemm-tiled m n k a b c))))
  (return (call-leaf ml-gemm-scalar m n k a b c)))

;; dst = x / sqrt(mean(x^2) + eps) * w over `rows` rows of n elements. Returns -1 before any
;; write on bad arguments, including any rows * n above 2^30. dst may equal x (exact pointer,
;; any rows) or w when rows = 1 (exact pointer); any other overlap is rejected before any write.
(def v256_rmsnorm_f32 ((rows i64) (n i64) (dst (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (eps f64)) -> i64
  (if (or (= (call-leaf ml-dim-ok rows) 0) (= (call-leaf ml-dim-ok n) 0)
          (ptr-null? dst) (ptr-null? x) (ptr-null? w)
          (= (call-leaf ml-f64-isfinite eps) 0) (< (f64->bits eps) 0) (= (f64-ge eps 0.0) 0)
          (> (* rows n) 1073741824))
    (return -1))
  (let* ((bytes i64 (* (* rows n) 4)) (wbytes i64 (* n 4))
         (da i64 (ptr-addr dst)) (xa i64 (ptr-addr x)) (wa i64 (ptr-addr w)))
    (if (or (= (call-leaf ml-span-wraps da bytes) 1)
            (= (call-leaf ml-span-wraps xa bytes) 1)
            (= (call-leaf ml-span-wraps wa wbytes) 1))
      (return -1))
    (if (and (= (call-leaf v256_ml_check_overlap da bytes xa bytes) 1) (not (= da xa))) (return -1))
    (if (and (= (call-leaf v256_ml_check_overlap da bytes wa wbytes) 1) (not (and (= rows 1) (= da wa)))) (return -1)))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((rr i64 0) (top f64 (f32->f64 (call-leaf ml-max-abs w n))))
    (while (< rr rows)
      (let* ((off i64 (* rr n)) (fast i64 0) (sum f64 0.0) (r f64 0.0) (rw f64 0.0))
        (if (and (cpu-has-avx2-fma) (>= n 8))
          (let ((top-exp i64 (call-leaf ml-max-exp x off n)))
            (if (and (>= top-exp 64) (<= top-exp 170))
              (progn
                (set! sum (call-leaf ml-sumsq-fast x off n))
                (set! r (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps))))
                (set! rw (f64* r top))
                (set! fast
                      (if (and (= (f64-ge sum 1e-24) 1) (= (f64-le sum 1e37) 1)
                             (= (f64-ge r 1e-30) 1) (= (f64-le r 1e18) 1)
                             (= (f64-ge rw 1e-30) 1) (= (f64-le rw 1e30) 1) (= (f64-le top 1e12) 1))
                        1 0))))))
        (if (= fast 1)
          (call-leaf ml-scale-w dst x off w n (f64->f32 (f64* r 18446744073709551616.0)))
          (call-leaf ml-rmsnorm-slow dst x off w n eps)))
      (set! rr (+ rr 1)))
    (return 0)))

;; dst[0..n) = round-to-nearest-even F16 of src[0..n), with n f32 values in and n f16 values out.
(def v256_f32_to_f16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf ml-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (or (= (call-leaf ml-span-wraps (ptr-addr dst) (* n 2)) 1)
          (= (call-leaf ml-span-wraps (ptr-addr src) (* n 4)) 1))
    (return -1))
  (if (= (call-leaf v256_ml_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf ml-cvt-fast n dst src)))
  (return (call-leaf ml-cvt-scalar n dst src)))

;; dst[0..n) = exact f32 of src[0..n), with n f16 values in and n f32 values out.
(def v256_f16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (= (call-leaf ml-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (or (= (call-leaf ml-span-wraps (ptr-addr dst) (* n 4)) 1)
          (= (call-leaf ml-span-wraps (ptr-addr src) (* n 2)) 1))
    (return -1))
  (if (= (call-leaf v256_ml_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (return (call-leaf ml-wide-fast n dst src)))
  (return (call-leaf ml-wide-scalar n dst src)))
