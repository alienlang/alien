;;; ext/ml/rt_aln/cpu/simd/simd_v256_bf16.als -- AVX2 + FMA3 BF16 kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S: no heap, no libc and one weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v256_bf16.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v256_bf16.o
;;; Dispatch: every kernel takes its v256 (cpu-has-avx2-fma) path when
;;;   (cpu-has-avx2-fma) holds, set once by v256_bf16_init from CPUID/XGETBV (AVX2, FMA3, F16C with YMM
;;;   state saved). The host calls (v256_bf16_init off) once before any kernel, where off is 1 if
;;;   ALIEN_NO_AVX2 is set and non-empty (const char *s = getenv("ALIEN_NO_AVX2"); s != NULL && s[0] != '\0')
;;;   and 0 when unset or empty ""; on bare metal pass 0. Without AVX2 + FMA3 + F16C, or with any non-empty
;;;   ALIEN_NO_AVX2 (for example ALIEN_NO_AVX2=0, ALIEN_NO_AVX2=1, or ALIEN_NO_AVX2=yes), or before init,
;;;   the same entry point always runs the scalar path. When K < 8 the GEMM/GEMV entry points also dispatch
;;;   directly to the scalar path so zero vector setup and horizontal-sum overhead is paid when no 8-lane
;;;   vector block runs. A marked (attrs avx2-fma) leaf is a promise by
;;;   its C caller that the CPU has AVX2, FMA3 and F16C; the compiler rejects AVX2 work outside a taken
;;;   (if (cpu-has-avx2-fma) ...) guard or a marked leaf, and alien-ir-verify proves it again on the
;;;   final instructions.
;;;
;;; The only writable storage in this module is the compiler-owned 8-byte CPU probe cache word: the
;;; private (cpu-has-avx2-fma) flag word, which starts at 0, lives in .bss, is written solely by the
;;; (cpu-features-init! off) leaf, and whose address never leaves that leaf. This file declares no
;;; static-buf, no static-data, no static-i64, no static-u32/u16/u8, and no atomics of any kind; the
;;; flag word is not user storage and is not counted as a static-i64 in this file. The probe needs
;;; --out-obj (the flag is a writable .bss word).
;;;
;;; Exact contract for both dispatch paths (GEMM/GEMV): the wide path widens each 8-lane BF16 block
;;; with v256-bf16x8->f32x8 (zero-extend plus shift left 16, exact), flushes subnormal factors to
;;; signed zero in registers (see below), and accumulates with v256-fmadd-f32 (rounded once). The
;;; scalar path accumulates products in f64, rounded once to f32. Both paths flush the same subnormal
;;; factors: any BF16 with exponent zero ((bits & 0x7f80) == 0, sign 1, exponent 8, mantissa 7) is
;;; treated as signed zero before the multiply, so a product that touches a subnormal factor is
;;; exactly 0.0 on both paths (0x0040 * 2^100 == 0.0). The smallest normal 0x0080 is not flushed on
;;; either path. Inf, NaN, zeros and normals are exact on both sides. Conversions differ on purpose:
;;; f32 <-> BF16 widen and narrow are exact and never flush (widen preserves every BF16 value bit for
;;; bit; narrow is round-to-nearest, ties to even, including f32 subnormals: 0x00008000 ties to
;;; 0x0000, 0x00400000 narrows to 0x0040, 0x007FFFFF rounds up to 0x0080). The BF16 conversions always
;;; round to nearest even and never consult the caller rounding mode; both are integer code, so they
;;; are bit exact with FTZ or DAZ set and under any rounding mode. FMA accumulation matches the
;;; default FE_TONEAREST mode only with DAZ and FTZ clear, which callers should keep for the bounds
;;; below; subnormal-factor flushing is integer masking in registers, never an MXCSR flag, so it holds
;;; with FTZ or DAZ set.
;;;
;;; Overflow safety: the wide path never scans its inputs. A partial sum that overflows f32, or a NaN
;;; (for example Inf * 0, or Inf + -Inf), becomes Inf or NaN in its cell, the one bit test on that
;;; cell alone triggers a single-cell scalar f64 recompute when the vector cell is Inf or NaN. One
;;; Inf or NaN cell never slows the other cells (and never changes their bits); for GEMV one Inf or
;;; NaN in x (or a shared Inf/NaN factor) sends every GEMV row to scalar because every row dot contains
;;; it. Every f64 scalar product is at most 2^256 and every f64 sum is at most 2^286, so the f64
;;; intermediate stays finite even when the exact dot overflows f32; rounding the f64 sum once to f32
;;; may still overflow to Inf. For example the products 2^200, 2^128, -2^200, -2^128 have exact sum 0
;;; but the f64 running sum loses the 2^128 term at the ULP of 2^200 (2^(200-52)) and ends at -2^128,
;;; which rounds to -Inf on both paths, not 0. The overflow threshold is not simply exact dot > FLT_MAX:
;;; FLT_MAX + 2^102 is exact in f64; only the final rounding to f32 rounds back to FLT_MAX, so it does
;;; not overflow. Cancelling extremes such as (2^127)*(2^127) + (-2^127)*(2^127) still give exact 0.0
;;; on both arms, even though the f32 pairing overflowed to NaN first. A true single overflow (for
;;; example 2^127 * 2^127) produces Inf and raises FE_OVERFLOW on either path. FMA avoids intermediate
;;; overflow by rounding once (-FLT_MAX + 2 * FLT_MAX gives FLT_MAX on the FMA path versus +Inf with
;;; FE_OVERFLOW when scalar f32 mul+add would overflow the product first); the f64 scalar path agrees
;;; with FMA there, so both paths return FLT_MAX. Callers must keep all FP exception traps masked (the
;;; default, including FE_OVERFLOW, FE_INVALID, and FE_INEXACT) and must not treat sticky flags as
;;; meaningful: an intermediate f32 overflow that later cancels can still set those sticky flags on the
;;; wide arm even though the recomputed value is finite, the wide path may raise them before the f64
;;; repair runs, earlier rows are already written, and the kernel never clears those flags. Narrowing
;;; and widening never rely on a flush-friendly FP flag state: both are integer code, so they stay bit
;;; exact with FTZ or DAZ set.
;;;
;;; Accumulation order: the wide path accumulates 8 lanes in parallel with FMA (one multiply-add per
;;; lane per step, rounded once), reduces the lanes with v256-hsum-f32 ((0 + 1) + (2 + 3) over the two
;;; halves, then the halves), then adds the K % 8 tail sequentially in f64 and rounds once with the hsum
;;; (one f64 accumulation for the whole tail plus hsum, rounded once to f32). The scalar path adds products
;;; sequentially in f64. The two orders agree bit for bit when
;;; every product and partial sum in either order is exactly representable in f32 (the small-integer and
;;; tie sweeps). When no f64 running sum loses a term (unlike the 2^200 example above) and the result
;;; is finite, the wide result obeys |wide - exact| <= (K/8 + 4) * 2^-24 * S + K * 2^-150, where S is the exact sum
;;; of absolute flushed products and K * 2^-150 is the exact absolute underflow allowance (each FMA step
;;; loses at most half the smallest subnormal 2^-149, i.e. 2^-150, so K steps lose at most K * 2^-150;
;;; K = 8 loses <= 2^-147 and K = 64 loses <= 2^-144); general inexact inputs live under that bound
;;; (see the inexact sweeps).
;;; Intermediate f32 products below 2^-126 that come from normal BF16 factors are computed without
;;; flushing by FMA, unlike VDPBF16PS which flushes them to zero: two 2^-127 products in
;;; separate lanes sum to 2^-126 (0x00800000) on both the FMA path and the f64 path here, where the
;;; AVX-512 twin gives 0.0. FMA accumulation below the normal range is not exact: a product such as
;;; 2^-150 is exact inside the FMA before rounding into the f32 accumulator, but the single rounding
;;; can underflow by up to 2^-150 per step (see the K * 2^-150 term above). A dot of 8 products of
;;; 0x0080 * 0x3380 (each product 2^-150 before rounding, exact sum 2^-147) and a dot of 64 such
;;; products (exact sum 2^-144) both satisfy |wide - exact| <= K * 2^-150 on the wide path and on
;;; the scalar f64 path. Subnormal BF16 factors are
;;; still flushed on both paths, so 0x0040 * 2^100
;;; is 0.0 here exactly as there. The scalar fallback accumulates in IEEE-754 f64, not infinite
;;; precision: 2^80 + 1 - 2^80 rounds in f64 to 0.
;;;
;;; Layouts: A is row-major [M, K] BF16, B is row-major [N, K] BF16 so A[m, :] and B[n, :] are
;;; K-contiguous and each 8 BF16 values of one v256 load are consumed without a pack pass. C is
;;; row-major [M, N] f32. A pack helper is deliberately omitted: packing B into K groups would copy
;;; N * K bytes to save no load here, because the B row is already contiguous and is loaded once per
;;; row block. Rows are 4 wide: four accumulators share one X vector per K step (GEMV) or one B vector
;;; per K step (GEMM).
;;;
;;; Calling convention:
;;;   - A kernel checks every argument first, also when a dimension is 0. It returns -1 before any write if a
;;;     dimension is negative or above 2^30, a required pointer is NULL, or the f32 output overlaps a BF16 input.
;;;     Declared-range wraparound is checked before any empty shortcut, so a wrapped operand is rejected even when
;;;     the output is empty. 0 means success. Empty work returns 0 and writes nothing, except K = 0 which writes
;;;     exact +0.0.
;;;   - Pointers need no alignment. No access leaves an operand: K tails and conversion tails are scalar
;;;     loops after the 8-element vector steps (AVX2 has no masked loads).
;;;   - To use many threads, give each one a range of rows of C (GEMM) or y (GEMV); the kernels share no state,
;;;     and splits on multiples of 4 rows stay bit-for-bit identical (the 4-row kernel shape).

;; Startup probe. The host calls this once with 1 if ALIEN_NO_AVX2 is set and non-empty (including "0",
;; "1", "yes") and 0 when unset or empty "", then the kernels dispatch on (cpu-has-avx2-fma). On bare metal pass 0.
(def v256_bf16_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; ---- Arguments ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range
;; that runs past the end of the address space counts as overlapping; this wraparound check runs on every
;; non-empty range even when the other range is empty, so an empty range never masks a wrapped one. Two empties
;; or one empty with a non-wrapped other return 0.
(def v256_bf16_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (and (not (= an 0)) (u< (+ a (- an 1)) a)) (return 1))
  (if (and (not (= bn 0)) (u< (+ b (- bn 1)) b)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX2 + FMA3 + F16C paths, else 0.
(def v256_bf16_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- bf16-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Views a halfword operand as bytes, the element type that v128 loads accept.
(def- bf16-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; Writable counterpart of bf16-as-bytes.
(def- bf16-as-bytes-mut ((h (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr h) 0)))

;; ---- Scalar conversions ----

;; F32 bits to the BF16 with round-to-nearest, ties to even, and a quiet NaN for NaN input. This is the scalar
;; form of v256-f32x8->bf16x8 and matches it bit for bit. The generic hi/lo rounding also holds for f32 subnormals
;; (e = 0): 0x00008000 ties to 0x0000, 0x00400000 narrows to 0x0040, 0x00408001 rounds up to 0x0041, and
;; 0x007FFFFF rounds up to 0x0080, never a blanket flush.
(def- bf16-round ((x f32)) -> i64
  (let* ((w u64 (f32->bits x)) (e u64 (bit-and (shr w 23) 255)) (m u64 (bit-and w 8388607))
         (hi u64 (shr w 16)) (lo u64 (bit-and w 65535)))
    (if (and (= e 255) (!= m 0)) (return (bit-or hi 64)))
    (if (or (> lo 32768) (and (= lo 32768) (= (bit-and hi 1) 1)))
      (return (+ hi 1)))
    (return hi)))

;; Scalar f32 -> BF16 for elements [from, n) from src to dst. From is the first element to convert.
(def- bf16-cvt-scalar ((from i64) (n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (let ((i i64 from))
    (while (< i n)
      (ptr-put-u16! dst i (call-leaf bf16-round (ptr-load-f32 src i)))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar BF16 -> f32 for elements [from, n) from src to dst. Widening is exact and never flushes.
(def- bf16-wide-scalar ((from i64) (n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (let ((i i64 from))
    (while (< i n)
      (ptr-put-f32! dst i (bits->f32 (shl (ptr-load-u16 src i) 16)))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Scalar GEMM and GEMV ----

;; Fills n elements from dst with +0.0.
(def- bf16-zero ((dst (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! dst i 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; F64 sum of one A row dotted with one B row over K elements, rounded once to f32. F64 keeps 2^26 ones exact
;; (67108864) where an f32 running sum stalls at 16777216, and subnormal factors ((h & 0x7f80) == 0) flush to
;; signed zero inline here and in bf16-tail-add64 so the scalar path avoids a call per product (about 2.7x
;; faster on non-AVX2 hosts). The sum itself is IEEE-754 f64, not an exact sum: 2^80 + 1 - 2^80 gives 0.
(def- bf16-dot-scalar ((a (ptr u16)) (ao i64) (b (ptr u16)) (bo i64) (k i64)) -> f32
  (let* ((s f64 0.0) (i i64 0))
    (while (< i k)
      (let* ((ha i64 (ptr-load-u16 a (+ ao i))) (hb i64 (ptr-load-u16 b (+ bo i)))
             (fa f32 (if (= (bit-and ha 32640) 0) (bits->f32 (bit-and (shl ha 16) 2147483648)) (bits->f32 (shl ha 16))))
             (fb f32 (if (= (bit-and hb 32640) 0) (bits->f32 (bit-and (shl hb 16) 2147483648)) (bits->f32 (shl hb 16))))
             )
        (set! s (f64+ s (f64* (f32->f64 fa) (f32->f64 fb)))))
      (set! i (+ i 1)))
    (return (f64->f32 s))))

;; Scalar C = A @ B^T for row-major BF16 A [M, K], B [N, K] and f32 C [M, N].
(def- bf16-gemm-scalar ((m i64) (n i64) (k i64) (a (ptr u16)) (b (ptr u16)) (c (ptr f32 mut))) -> i64
  (let ((r i64 0))
    (while (< r m)
      (let ((col i64 0))
        (while (< col n)
          (ptr-put-f32! c (+ (* r n) col) (call-leaf bf16-dot-scalar a (* r k) b (* col k) k))
          (set! col (+ col 1))))
      (set! r (+ r 1)))
    (return 0)))

;; Scalar y = A @ x for row-major BF16 A [M, K] and BF16 x [K].
(def- bf16-gemv-scalar ((m i64) (k i64) (a (ptr u16)) (x (ptr u16)) (y (ptr f32 mut))) -> i64
  (let ((r i64 0))
    (while (< r m)
      (ptr-put-f32! y r (call-leaf bf16-dot-scalar a (* r k) x 0 k))
      (set! r (+ r 1)))
    (return 0)))

;; ---- Vector helpers ----

;; Subnormal flushing is inlined at every widen site below, because f32x8 values cannot be function
;; parameters or returns. Each site widens with v256-bf16x8->f32x8 (exact), then flushes lanes whose
;; widened magnitude is nonzero and below 0x00800000 to sign-preserved zero with integer masking:
;; (bits & 0x7f800000) == 0 and magnitude nonzero is exactly the widened subnormal lane set. NaN, Inf
;; and signed zero are kept, the smallest normal 0x0080 is kept, and FTZ or DAZ cannot hide a
;; subnormal. Constants are bound once per kernel as zero0, absmask0, signmask0 and thresh0.

;; Scalar FMA-tail loop over n elements in f64: one call handles the whole K % 8 tail and rounds once
;; with the hsum, so large-K ones stay exact (sequential f32 tail would stall at 2^24) and short tails avoid
;; per-element call overhead. Subnormal flushing is inlined for the same reason as in bf16-dot-scalar.
(def- bf16-tail-add64 ((acc f64) (a (ptr u16)) (ao i64) (b (ptr u16)) (bo i64) (n i64)) -> f64
  (let* ((s f64 acc) (i i64 0))
    (while (< i n)
      (let* ((ha i64 (ptr-load-u16 a (+ ao i))) (hb i64 (ptr-load-u16 b (+ bo i)))
             (fa f32 (if (= (bit-and ha 32640) 0) (bits->f32 (bit-and (shl ha 16) 2147483648)) (bits->f32 (shl ha 16))))
             (fb f32 (if (= (bit-and hb 32640) 0) (bits->f32 (bit-and (shl hb 16) 2147483648)) (bits->f32 (shl hb 16)))))
        (set! s (f64+ s (f64* (f32->f64 fa) (f32->f64 fb)))))
      (set! i (+ i 1)))
    (return s)))

;; One row of y with 8 lanes over K elements. Bytes view is the byte form of the BF16 operands for steps.
(def- bf16-gemv-row ((a (ptr u16)) (abytes (ptr u8)) (x (ptr u16)) (xbytes (ptr u8)) (row i64) (k i64)
                    (y (ptr f32 mut))) -> i64 (attrs avx2-fma)
  (let* ((base i64 (* row k)) (acc f32x8 (v256-setzero-f32)) (i i64 0)
         (zero0 i32x8 (v256-setzero-i256)) (absmask0 i32x8 (v256-set1-i32 2147483647))
         (signmask0 i32x8 (v256-set1-i32 -2147483648)) (thresh0 i32x8 (v256-set1-i32 8388608)))
    (while (<= i (- k 8))
      (let* ((wa f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 base) (* 2 i)))))
             (ba i32x8 (v256-cast-f32->i256 wa)) (ma i32x8 (v256-and-i256 ba absmask0))
             (la i32x8 (v256-cmpgt-i32 thresh0 ma)) (na i32x8 (v256-cmpgt-i32 ma zero0))
             (sa i32x8 (v256-and-i256 la na)) (fa i32x8 (v256-and-i256 ba signmask0))
             (av f32x8 (v256-cast-i256->f32 (v256-blendv-i8 ba fa sa)))
             (wx f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 xbytes (* 2 i))))
             (bx i32x8 (v256-cast-f32->i256 wx)) (mx i32x8 (v256-and-i256 bx absmask0))
             (lx i32x8 (v256-cmpgt-i32 thresh0 mx)) (nx i32x8 (v256-cmpgt-i32 mx zero0))
             (sx i32x8 (v256-and-i256 lx nx)) (fx i32x8 (v256-and-i256 bx signmask0))
             (xv f32x8 (v256-cast-i256->f32 (v256-blendv-i8 bx fx sx))))
        (set! acc (v256-fmadd-f32 av xv acc)))
      (set! i (+ i 8)))
    (let* ((t64 f64 (f32->f64 (v256-hsum-f32 acc))))
      (if (< i k)
        (set! t64 (call-leaf bf16-tail-add64 t64 a (+ base i) x i (- k i))))
      (let ((v f32 (f64->f32 t64)))
        (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
          (set! v (call-leaf bf16-dot-scalar a base x 0 k)))
        (ptr-put-f32! y row v)))
    (return 0)))

;; Four rows of y sharing each X load: four accumulators and one live X vector per K step.
(def- bf16-gemv4 ((a (ptr u16)) (abytes (ptr u8)) (x (ptr u16)) (xbytes (ptr u8)) (row i64) (k i64)
                 (y (ptr f32 mut))) -> i64 (attrs avx2-fma)
  (let* ((c0 f32x8 (v256-setzero-f32)) (c1 f32x8 (v256-setzero-f32))
         (c2 f32x8 (v256-setzero-f32)) (c3 f32x8 (v256-setzero-f32)) (i i64 0)
         (base i64 (* row k))
         (zero0 i32x8 (v256-setzero-i256)) (absmask0 i32x8 (v256-set1-i32 2147483647))
         (signmask0 i32x8 (v256-set1-i32 -2147483648)) (thresh0 i32x8 (v256-set1-i32 8388608)))
    (while (<= i (- k 8))
      (let* ((wx f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 xbytes (* 2 i))))
             (bx i32x8 (v256-cast-f32->i256 wx)) (mx i32x8 (v256-and-i256 bx absmask0))
             (lx i32x8 (v256-cmpgt-i32 thresh0 mx)) (nx i32x8 (v256-cmpgt-i32 mx zero0))
             (sx i32x8 (v256-and-i256 lx nx)) (fx i32x8 (v256-and-i256 bx signmask0))
             (xx f32x8 (v256-cast-i256->f32 (v256-blendv-i8 bx fx sx))))
        (let* ((w0 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 base) (* 2 i)))))
               (b0 i32x8 (v256-cast-f32->i256 w0)) (m0 i32x8 (v256-and-i256 b0 absmask0))
               (l0 i32x8 (v256-cmpgt-i32 thresh0 m0)) (n0 i32x8 (v256-cmpgt-i32 m0 zero0))
               (s0 i32x8 (v256-and-i256 l0 n0)) (f0 i32x8 (v256-and-i256 b0 signmask0))
               (a0 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b0 f0 s0))))
          (set! c0 (v256-fmadd-f32 a0 xx c0)))
        (let* ((w1 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base k)) (* 2 i)))))
               (b1 i32x8 (v256-cast-f32->i256 w1)) (m1 i32x8 (v256-and-i256 b1 absmask0))
               (l1 i32x8 (v256-cmpgt-i32 thresh0 m1)) (n1 i32x8 (v256-cmpgt-i32 m1 zero0))
               (s1 i32x8 (v256-and-i256 l1 n1)) (f1 i32x8 (v256-and-i256 b1 signmask0))
               (a1 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b1 f1 s1))))
          (set! c1 (v256-fmadd-f32 a1 xx c1)))
        (let* ((w2 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base (* 2 k))) (* 2 i)))))
               (b2 i32x8 (v256-cast-f32->i256 w2)) (m2 i32x8 (v256-and-i256 b2 absmask0))
               (l2 i32x8 (v256-cmpgt-i32 thresh0 m2)) (n2 i32x8 (v256-cmpgt-i32 m2 zero0))
               (s2 i32x8 (v256-and-i256 l2 n2)) (f2 i32x8 (v256-and-i256 b2 signmask0))
               (a2 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b2 f2 s2))))
          (set! c2 (v256-fmadd-f32 a2 xx c2)))
        (let* ((w3 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base (* 3 k))) (* 2 i)))))
               (b3 i32x8 (v256-cast-f32->i256 w3)) (m3 i32x8 (v256-and-i256 b3 absmask0))
               (l3 i32x8 (v256-cmpgt-i32 thresh0 m3)) (n3 i32x8 (v256-cmpgt-i32 m3 zero0))
               (s3 i32x8 (v256-and-i256 l3 n3)) (f3 i32x8 (v256-and-i256 b3 signmask0))
               (a3 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b3 f3 s3))))
          (set! c3 (v256-fmadd-f32 a3 xx c3))))
      (set! i (+ i 8)))
    (let ((t0 i64 i))
      (let* ((t64 f64 (f32->f64 (v256-hsum-f32 c0))))
        (if (< t0 k)
          (set! t64 (call-leaf bf16-tail-add64 t64 a (+ base t0) x t0 (- k t0))))
        (let ((v f32 (f64->f32 t64)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a base x 0 k)))
          (ptr-put-f32! y row v)))
    (let ((v0 f32 (v256-hsum-f32 c1)))
      (let* ((t64 f64 (f32->f64 v0)))
        (if (< t0 k)
          (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base k) t0) x t0 (- k t0))))
        (let ((v f32 (f64->f32 t64)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base k) x 0 k)))
          (ptr-put-f32! y (+ row 1) v))))
    (let ((v0 f32 (v256-hsum-f32 c2)))
      (let* ((t64 f64 (f32->f64 v0)))
        (if (< t0 k)
          (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base (* 2 k)) t0) x t0 (- k t0))))
        (let ((v f32 (f64->f32 t64)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base (* 2 k)) x 0 k)))
          (ptr-put-f32! y (+ row 2) v))))
    (let ((v0 f32 (v256-hsum-f32 c3)))
      (let* ((t64 f64 (f32->f64 v0)))
        (if (< t0 k)
          (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base (* 3 k)) t0) x t0 (- k t0))))
        (let ((v f32 (f64->f32 t64)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base (* 3 k)) x 0 k)))
          (ptr-put-f32! y (+ row 3) v)))))
  (return 0)))

;; One row of C with 8 lanes over K elements for every column. Bytes view is the byte form of the operands.
(def- bf16-gemm-row ((a (ptr u16)) (abytes (ptr u8)) (b (ptr u16)) (bbytes (ptr u8)) (row i64) (n i64)
                    (k i64) (c (ptr f32 mut))) -> i64 (attrs avx2-fma)
  (let* ((base i64 (* row k)) (o i64 (* row n)) (col i64 0))
    (while (< col n)
      (let* ((brow i64 (* col k)) (acc f32x8 (v256-setzero-f32)) (i i64 0)
             (zero0 i32x8 (v256-setzero-i256)) (absmask0 i32x8 (v256-set1-i32 2147483647))
             (signmask0 i32x8 (v256-set1-i32 -2147483648)) (thresh0 i32x8 (v256-set1-i32 8388608)))
        (while (<= i (- k 8))
          (let* ((wa f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 base) (* 2 i)))))
                 (ba i32x8 (v256-cast-f32->i256 wa)) (ma i32x8 (v256-and-i256 ba absmask0))
                 (la i32x8 (v256-cmpgt-i32 thresh0 ma)) (na i32x8 (v256-cmpgt-i32 ma zero0))
                 (sa i32x8 (v256-and-i256 la na)) (fa i32x8 (v256-and-i256 ba signmask0))
                 (av f32x8 (v256-cast-i256->f32 (v256-blendv-i8 ba fa sa)))
                 (wb f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 bbytes (+ (* 2 brow) (* 2 i)))))
                 (bb i32x8 (v256-cast-f32->i256 wb)) (mb i32x8 (v256-and-i256 bb absmask0))
                 (lb i32x8 (v256-cmpgt-i32 thresh0 mb)) (nb i32x8 (v256-cmpgt-i32 mb zero0))
                 (sb i32x8 (v256-and-i256 lb nb)) (fb i32x8 (v256-and-i256 bb signmask0))
                 (bv f32x8 (v256-cast-i256->f32 (v256-blendv-i8 bb fb sb))))
            (set! acc (v256-fmadd-f32 av bv acc)))
          (set! i (+ i 8)))
        (let* ((t64 f64 (f32->f64 (v256-hsum-f32 acc))))
          (if (< i k)
            (set! t64 (call-leaf bf16-tail-add64 t64 a (+ base i) b (+ brow i) (- k i))))
          (let ((v f32 (f64->f32 t64)))
            (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
              (set! v (call-leaf bf16-dot-scalar a base b brow k)))
            (ptr-put-f32! c (+ o col) v))))
      (set! col (+ col 1)))
    (return 0)))

;; Four rows of C sharing each B load over K: four accumulators and one live B vector per K step.
(def- bf16-gemm4 ((a (ptr u16)) (abytes (ptr u8)) (b (ptr u16)) (bbytes (ptr u8)) (row i64) (n i64)
                 (k i64) (c (ptr f32 mut))) -> i64 (attrs avx2-fma)
  (let ((col i64 0))
    (while (< col n)
      (let* ((brow i64 (* col k)) (c0 f32x8 (v256-setzero-f32)) (c1 f32x8 (v256-setzero-f32))
             (c2 f32x8 (v256-setzero-f32)) (c3 f32x8 (v256-setzero-f32)) (i i64 0)
             (base i64 (* row k))
             (zero0 i32x8 (v256-setzero-i256)) (absmask0 i32x8 (v256-set1-i32 2147483647))
             (signmask0 i32x8 (v256-set1-i32 -2147483648)) (thresh0 i32x8 (v256-set1-i32 8388608)))
        (while (<= i (- k 8))
          (let* ((wb f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 bbytes (+ (* 2 brow) (* 2 i)))))
                 (bb i32x8 (v256-cast-f32->i256 wb)) (mb i32x8 (v256-and-i256 bb absmask0))
                 (lb i32x8 (v256-cmpgt-i32 thresh0 mb)) (nb i32x8 (v256-cmpgt-i32 mb zero0))
                 (sb i32x8 (v256-and-i256 lb nb)) (fb i32x8 (v256-and-i256 bb signmask0))
                 (bx f32x8 (v256-cast-i256->f32 (v256-blendv-i8 bb fb sb))))
            (let* ((w0 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 base) (* 2 i)))))
                   (b0 i32x8 (v256-cast-f32->i256 w0)) (m0 i32x8 (v256-and-i256 b0 absmask0))
                   (l0 i32x8 (v256-cmpgt-i32 thresh0 m0)) (n0 i32x8 (v256-cmpgt-i32 m0 zero0))
                   (s0 i32x8 (v256-and-i256 l0 n0)) (f0 i32x8 (v256-and-i256 b0 signmask0))
                   (a0 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b0 f0 s0))))
              (set! c0 (v256-fmadd-f32 a0 bx c0)))
            (let* ((w1 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base k)) (* 2 i)))))
                   (b1 i32x8 (v256-cast-f32->i256 w1)) (m1 i32x8 (v256-and-i256 b1 absmask0))
                   (l1 i32x8 (v256-cmpgt-i32 thresh0 m1)) (n1 i32x8 (v256-cmpgt-i32 m1 zero0))
                   (s1 i32x8 (v256-and-i256 l1 n1)) (f1 i32x8 (v256-and-i256 b1 signmask0))
                   (a1 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b1 f1 s1))))
              (set! c1 (v256-fmadd-f32 a1 bx c1)))
            (let* ((w2 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base (* 2 k))) (* 2 i)))))
                   (b2 i32x8 (v256-cast-f32->i256 w2)) (m2 i32x8 (v256-and-i256 b2 absmask0))
                   (l2 i32x8 (v256-cmpgt-i32 thresh0 m2)) (n2 i32x8 (v256-cmpgt-i32 m2 zero0))
                   (s2 i32x8 (v256-and-i256 l2 n2)) (f2 i32x8 (v256-and-i256 b2 signmask0))
                   (a2 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b2 f2 s2))))
              (set! c2 (v256-fmadd-f32 a2 bx c2)))
            (let* ((w3 f32x8 (v256-bf16x8->f32x8 (ptr-load-v128 abytes (+ (* 2 (+ base (* 3 k))) (* 2 i)))))
                   (b3 i32x8 (v256-cast-f32->i256 w3)) (m3 i32x8 (v256-and-i256 b3 absmask0))
                   (l3 i32x8 (v256-cmpgt-i32 thresh0 m3)) (n3 i32x8 (v256-cmpgt-i32 m3 zero0))
                   (s3 i32x8 (v256-and-i256 l3 n3)) (f3 i32x8 (v256-and-i256 b3 signmask0))
                   (a3 f32x8 (v256-cast-i256->f32 (v256-blendv-i8 b3 f3 s3))))
              (set! c3 (v256-fmadd-f32 a3 bx c3))))
          (set! i (+ i 8)))
        (let ((t0 i64 i))
          (let* ((t64 f64 (f32->f64 (v256-hsum-f32 c0))))
            (if (< t0 k)
              (set! t64 (call-leaf bf16-tail-add64 t64 a (+ base t0) b (+ brow t0) (- k t0))))
            (let ((v f32 (f64->f32 t64)))
              (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
                (set! v (call-leaf bf16-dot-scalar a base b brow k)))
              (ptr-put-f32! c (+ (* row n) col) v)))
        (let ((v0 f32 (v256-hsum-f32 c1)))
          (let* ((t64 f64 (f32->f64 v0)))
            (if (< t0 k)
              (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base k) t0) b (+ brow t0) (- k t0))))
            (let ((v f32 (f64->f32 t64)))
              (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
                (set! v (call-leaf bf16-dot-scalar a (+ base k) b brow k)))
              (ptr-put-f32! c (+ (* (+ row 1) n) col) v))))
        (let ((v0 f32 (v256-hsum-f32 c2)))
          (let* ((t64 f64 (f32->f64 v0)))
            (if (< t0 k)
              (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base (* 2 k)) t0) b (+ brow t0) (- k t0))))
            (let ((v f32 (f64->f32 t64)))
              (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
                (set! v (call-leaf bf16-dot-scalar a (+ base (* 2 k)) b brow k)))
              (ptr-put-f32! c (+ (* (+ row 2) n) col) v))))
        (let ((v0 f32 (v256-hsum-f32 c3)))
          (let* ((t64 f64 (f32->f64 v0)))
            (if (< t0 k)
              (set! t64 (call-leaf bf16-tail-add64 t64 a (+ (+ base (* 3 k)) t0) b (+ brow t0) (- k t0))))
            (let ((v f32 (f64->f32 t64)))
              (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
                (set! v (call-leaf bf16-dot-scalar a (+ base (* 3 k)) b brow k)))
              (ptr-put-f32! c (+ (* (+ row 3) n) col) v))))))
      (set! col (+ col 1)))
    (return 0)))

;; ---- Vector conversions ----

;; F32 -> BF16 with 8 conversions per v256-f32x8->bf16x8 step, then a scalar tail.
;; The vector form rounds to nearest even with the same integer rule as bf16-round, including
;; subnormals and NaN quietening, so no block classifier is needed and FTZ or DAZ cannot change a bit.
(def- bf16-cvt-fast ((n i64) (dst (ptr u16 mut)) (dstb (ptr u8 mut)) (src (ptr f32))) -> i64 (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= i (- n 8))
      (ptr-put-v128! dstb (* i 2) (v256-f32x8->bf16x8 (v256-loadu-f32 src i)))
      (set! i (+ i 8)))
    (if (< i n) (call-leaf bf16-cvt-scalar i n dst src)))
  (return 0))

;; BF16 -> f32 with 8 widenings per v256-bf16x8->f32x8 step, then a scalar tail. Widening is exact.
(def- bf16-wide-fast ((n i64) (dst (ptr f32 mut)) (src (ptr u16)) (srcb (ptr u8))) -> i64 (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= i (- n 8))
      (v256-storeu-f32 dst i (v256-bf16x8->f32x8 (ptr-load-v128 srcb (* i 2))))
      (set! i (+ i 8)))
    (if (< i n) (call-leaf bf16-wide-scalar i n dst src)))
  (return 0))

;; ---- Entry points ----

;; C[M, N] = A[M, K] @ B[N, K]^T with BF16 A and B and an f32 C. Returns -1 before any write on bad arguments.
(def v256_bf16_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u16)) (b (ptr u16)) (c (ptr f32 mut))) -> i64
  (if (or (= (call-leaf bf16-dim-ok m) 0) (= (call-leaf bf16-dim-ok n) 0) (= (call-leaf bf16-dim-ok k) 0)
          (ptr-null? a) (ptr-null? b) (ptr-null? c))
    (return -1))
  (if (or (= (call-leaf v256_bf16_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr a) (* (* m k) 2)) 1)
          (= (call-leaf v256_bf16_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr b) (* (* n k) 2)) 1))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf bf16-zero c (* m n))))
  (if (and (cpu-has-avx2-fma) (>= k 8))
    (progn
      (let-mv ((abytes (ptr u8)) (u0 i64)) (call-leaf bf16-as-bytes a)
        (let-mv ((bbytes (ptr u8)) (u1 i64)) (call-leaf bf16-as-bytes b)
          (let ((r i64 0))
            (while (<= r (- m 4))
              (call-leaf bf16-gemm4 a abytes b bbytes r n k c)
              (set! r (+ r 4)))
            (while (< r m)
              (call-leaf bf16-gemm-row a abytes b bbytes r n k c)
              (set! r (+ r 1))))))
      (return 0)))
  (return (call-leaf bf16-gemm-scalar m n k a b c)))

;; y[M] = A[M, K] @ x[K] with BF16 A and x and an f32 y. Returns -1 before any write on bad arguments.
(def v256_bf16_gemv_f32 ((m i64) (k i64) (a (ptr u16)) (x (ptr u16)) (y (ptr f32 mut))) -> i64
  (if (or (= (call-leaf bf16-dim-ok m) 0) (= (call-leaf bf16-dim-ok k) 0)
          (ptr-null? a) (ptr-null? x) (ptr-null? y))
    (return -1))
  (if (or (= (call-leaf v256_bf16_check_overlap (ptr-addr y) (* m 4) (ptr-addr a) (* (* m k) 2)) 1)
          (= (call-leaf v256_bf16_check_overlap (ptr-addr y) (* m 4) (ptr-addr x) (* k 2)) 1))
    (return -1))
  (if (= m 0) (return 0))
  (if (= k 0) (return (call-leaf bf16-zero y m)))
  (if (and (cpu-has-avx2-fma) (>= k 8))
    (progn
      (let-mv ((abytes (ptr u8)) (u0 i64)) (call-leaf bf16-as-bytes a)
        (let-mv ((xbytes (ptr u8)) (u1 i64)) (call-leaf bf16-as-bytes x)
          (let ((r i64 0))
            (while (<= r (- m 4))
              (call-leaf bf16-gemv4 a abytes x xbytes r k y)
              (set! r (+ r 4)))
            (while (< r m)
              (call-leaf bf16-gemv-row a abytes x xbytes r k y)
              (set! r (+ r 1))))))
      (return 0)))
  (return (call-leaf bf16-gemv-scalar m k a x y)))

;; dst[0..n) = round-to-nearest-even BF16 of src[0..n), with n f32 values in and n BF16 values out.
(def v256_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf bf16-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_bf16_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (progn
      (let-mv ((dstb (ptr u8 mut)) (u0 i64)) (call-leaf bf16-as-bytes-mut dst)
        (return (call-leaf bf16-cvt-fast n dst dstb src)))))
  (return (call-leaf bf16-cvt-scalar 0 n dst src)))

;; dst[0..n) = exact f32 of src[0..n), with n BF16 values in and n f32 values out.
(def v256_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (= (call-leaf bf16-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v256_bf16_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx2-fma)
    (progn
      (let-mv ((srcb (ptr u8)) (u0 i64)) (call-leaf bf16-as-bytes src)
        (return (call-leaf bf16-wide-fast n dst src srcb)))))
  (return (call-leaf bf16-wide-scalar 0 n dst src)))
