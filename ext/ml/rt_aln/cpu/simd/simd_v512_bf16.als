;;; ext/ml/rt_aln/cpu/simd/simd_v512_bf16.als -- AVX-512 BF16 kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S: no heap, no libc and one weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_bf16.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v512_bf16.o
;;; Dispatch: every kernel takes its v512-dpbf16ps / v512-cvtne2ps2bf16 path when
;;;   (cpu-has-avx512-bf16) holds and K >= 1 (GEMM/GEMV), so a K<32 row runs one masked dpbf16ps step instead of a
;;;   scalar loop (fast K=31). The fast path always runs VDPBF16PS: after each output cell is reduced, one integer
;;;   bit test on that single cell alone triggers a single-cell scalar f64 recompute when the vector cell is Inf or
;;;   NaN. One Inf or NaN cell never slows the other GEMM cells (and never changes their bits); for GEMV one Inf or
;;;   NaN in x (or a shared Inf/NaN factor) sends every GEMV row to scalar because every row dot contains it.
;;;   Narrowing tests each 32-value block (two 16-lane halves) for a nonzero subnormal in registers and falls back to
;;;   scalar RNE for those 32 values alone (the 16-value tail falls back as 16). Zero lanes alone stay on the vector
;;;   path (see bf16-cvt-fast). Without AVX-512 BF16, or with ALIEN_NO_AVX512=1, the same entry point always runs
;;;   the scalar path. There is no init entry point and no mode to mis-set: v512_bf16_has_avx512_bf16 reports the
;;;   compiler CPU probe (AVX-512F/BW/DQ/VL, AVX2, FMA, OS ZMM state, and AVX512_BF16), and the first probe caches
;;;   its answer in private words with plain stores. ALIEN_NO_AVX512 therefore only matters before that first probe
;;;   (only the exact value 1 disables the wide path, and x86-64-none has no environment). Call the query once
;;;   before starting worker threads so concurrent first use doesn't race the cache; after that the kernels share no
;;;   mutable state.
;;;
;;; Exact contract for both dispatch paths (GEMM/GEMV): the wide path uses processor VDPBF16PS and the scalar path
;;; uses f64 accumulation rounded once to f32. VDPBF16PS flushes BF16 subnormals: any BF16 with exponent zero
;;; ((bits & 0x7f80) == 0, sign 1, exponent 8, mantissa 7) is treated as signed zero before the multiply, so a
;;; product that touches a subnormal factor is exactly 0.0 on the wide path (0x0040 * 2^100 == 0.0 at K=31 and
;;; K=32), and the scalar helper bf16-dp-val mirrors it for every K. The smallest normal 0x0080 is not flushed on
;;; either path. Inf, NaN, zeros and normals are exact on both sides. Conversions differ on purpose: f32 <-> BF16
;;; widen and narrow are exact and never flush (widen preserves every BF16 value bit for bit; narrow is
;;; round-to-nearest, ties to even, including f32 subnormals: 0x00008000 ties to 0x0000, 0x00400000 narrows to
;;; 0x0040, 0x007FFFFF rounds up to 0x0080); only the dot-product helper flushes subnormals. Narrowing a NaN sets
;;; the BF16 quiet bit and keeps the sign and the top payload bits, so the signaling 0x7f800001 becomes 0x7fc0,
;;; never Inf, and 0x7f810000 becomes 0x7fc1. A finite value at or past the midpoint above the largest BF16 becomes
;;; signed Inf on both paths. Widening is the raw top 16 bits, so signaling NaNs, payloads, subnormals and signed
;;; zeros keep their exact bits.
;;;
;;; Floating-point scope: the dot-product values and the bound below assume the default IEEE-754 round-to-nearest-even
;;; mode with FTZ and DAZ clear. The conversions don't consult that mode, and their bits also hold with FTZ or DAZ set
;;; (narrowing classifies raw bits first, while widening only moves bits), but every kernel assumes FP exception
;;; traps stay masked. Sticky exception flags aren't part of the contract on either path, because an intermediate
;;; wide overflow that the f64 repair cancels can set flags the scalar path wouldn't. The kernels never clear flags.
;;; Unused tail lanes can't add an exception of their own, since masked loads zero them and conversion tails don't
;;; read or write past the declared count; live signaling NaNs and live overflow still may signal if a caller
;;; unmasks traps anyway.
;;;
;;; Overflow safety: the wide path never scans its inputs. A partial sum that overflows f32 becomes Inf or NaN in
;;; its cell, the one bit test on that cell sees exponent all ones, and only that cell is recomputed with the f64
;;; dot. Every f64 scalar product is at most 2^256 and every f64 sum is at most 2^286, so the f64 intermediate stays
;;; finite even when the exact dot overflows f32; rounding the f64 sum once to f32 may still overflow to Inf. For
;;; example the products 2^200, 2^128, -2^200, -2^128 have exact sum 0 but the f64 running sum loses the 2^128 term
;;; at the ULP of 2^200 (2^(200-52)) and ends at -2^128, which rounds to -Inf on both paths, not 0. The overflow
;;; threshold is not simply exact dot > FLT_MAX: FLT_MAX + 2^102 is exact in f64; only the final rounding to f32
;;; rounds back to FLT_MAX, so it does not overflow. Cancelling extremes such as (2^127)*(2^127) + (-2^127)*(2^127)
;;; still give exact 0.0 on both arms, even though the f32 pairing overflowed to NaN first. A true single overflow (for
;;; example 2^127 * 2^127) produces Inf on either path; earlier rows may already be written when a later cell needs
;;; its repair, but a rejected call never writes anything.
;;;
;;; Accumulation order: the wide path adds even and odd pairs per lane as ((a0*b0) + (a1*b1)) in f32, then reduces
;;; lanes in processor order; the scalar path adds products sequentially in f64. VDPBF16PS also flushes any
;;; intermediate product or partial sum with magnitude below 2^-126 to zero, adding an absolute underflow term of at
;;; most K * 2^-126. The scalar fallback accumulates in IEEE-754 f64, not infinite precision: 2^80 + 1 - 2^80
;;; rounds in f64 to 0. They agree bit for bit when every product and partial sum in either order is exactly
;;; representable in f32 and no product or partial sum is subnormal (magnitude in (0, 2^-126)) (the small-integer
;;; and tie sweeps). For example two 2^-127 products in separate lanes are each flushed to 0.0 on the wide path
;;; (sum 0.0) but sum in f64 to 2^-126 (0x00800000) on the fallback. When no f64 running sum loses a term (unlike the
;;; 2^200 example above) and the result is finite, the wide result obeys
;;; |wide - exact| <= (K/16 + 8) * 2^-24 * S + K * 2^-126, where S is the exact sum of absolute products; general
;;; inexact inputs live under that bound (see the inexact sweeps). For example A = [0xa000, 0x2000] and
;;; B = [0x2000, 0x2040] sums in f64 to 2^-127: the wide flush gives 0.0, within 2 * 2^-126 of the exact sum.
;;;
;;; Layouts: A is row-major [M, K] BF16, B is row-major [N, K] BF16 so A[m, :] and B[n, :] are K-contiguous and the
;;; 32 BF16 values of one v512-dpbf16ps pair up without a pack pass. C is row-major [M, N] f32. A pack helper is
;;; deliberately omitted: packing B into K pairs would copy N * K bytes to save no load here, because the B row is
;;; already contiguous and is loaded once per row block.
;;;
;;; Constants: BF16 -> f32 widening has no v512 shift in Typed Alien-S, so the v512_bf16_to_f32 fast path widens in
;;; place with a 0xFFFF0000 AND, as simd_v512_tbe.als does. Rows are 4 wide: four accumulators share one B vector per K
;;; step (GEMM) or one X vector per K step (GEMV).
;;;
;;; Calling convention:
;;;   - A kernel checks every argument first, also when a dimension is 0. Each dimension must lie in [0, 2^30]
;;;     (the products need no separate cap: with those bounds every byte count and element index fits i64), and
;;;     every pointer must be non-NULL, empty work included. Any shared byte between the output and an input is
;;;     rejected, so exact in-place calls and the cross-width aliasing a 4-byte f32 range can have with a 2-byte
;;;     BF16 range don't run; inputs may alias each other freely. Declared-range wraparound is checked in u64
;;;     before any empty shortcut, so a wrapped operand is rejected even when the output is empty, while a range
;;;     ending exactly at 2^64 doesn't wrap. Rejection returns -1 before any access. Empty work returns 0 and
;;;     writes nothing, except K = 0 with live output, which writes exact +0.0 to every output cell.
;;;   - Pointers need no alignment. No access leaves an operand: K tails use masked byte loads, conversion tails
;;;     use a masked 32-byte store or a scalar loop, and widening's i-1 load stays inside the input because the
;;;     vector part starts at 32. The compiler clears the upper vector state (vzeroupper) before every return
;;;     from a wide leaf.
;;;   - To use many threads, prime the CPU query once, then give each thread a range of rows of C (GEMM) or y
;;;     (GEMV), or a disjoint conversion range.

;; ---- Arguments ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range
;; that runs past the end of the address space counts as overlapping; this wraparound check runs on every
;; non-empty range even when the other range is empty, so an empty range never masks a wrapped one. Two empties
;; or one empty with a non-wrapped other return 0.
(def v512_bf16_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (and (not (= an 0)) (u< (+ a (- an 1)) a)) (return 1))
  (if (and (not (= bn 0)) (u< (+ b (- bn 1)) b)) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX-512 BF16 paths, else 0.
(def v512_bf16_has_avx512_bf16 () -> i64
  (return (if (cpu-has-avx512-bf16) 1 0)))

;; Returns 1 if n is a valid dimension or count.
(def- bf16-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns the mask of the first n of 64 bytes, for any n.
(def- bf16-bytes ((n i64)) -> i64
  (if (<= n 0) (return 0))
  (return (if (>= n 64) -1 (- (shl 1 n) 1))))

;; Views a halfword operand as bytes, the element type that byte masked loads accept.
(def- bf16-as-bytes ((h (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr h) 0)))

;; Views a halfword output as f32 words, the element type that 32-byte masked stores accept.
(def- bf16-as-f32m ((h (ptr u16 mut))) -> (values (ptr f32 mut) i64)
  (return (values (ptr-addr h) 0)))

;; ---- Scalar conversions ----

;; F32 bits to the BF16 with round-to-nearest, ties to even, and a quiet NaN for NaN input. This is the scalar
;; form of v512-cvtneps2bf16 and matches it bit for bit. The generic hi/lo rounding also holds for f32 subnormals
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

;; BF16 value for dot products: subnormals ((h & 0x7f80) == 0) flush to signed zero, else exact widen.
(def- bf16-dp-val ((h i64)) -> f32
  (return (if (= (bit-and h 32640) 0)
    (bits->f32 (bit-and (shl h 16) 2147483648))
    (bits->f32 (shl h 16)))))

;; F64 sum of one A row dotted with one B row over K elements, rounded once to f32. F64 keeps 2^26 ones exact
;; (67108864) where an f32 running sum stalls at 16777216, and subnormal factors flush via bf16-dp-val. The sum
;; itself is IEEE-754 f64, not an exact sum: 2^80 + 1 - 2^80 gives 0.
(def- bf16-dot-scalar ((a (ptr u16)) (ao i64) (b (ptr u16)) (bo i64) (k i64)) -> f32
  (let* ((s f64 0.0) (i i64 0))
    (while (< i k)
      (set! s (f64+ s (f64* (f32->f64 (call-leaf bf16-dp-val (ptr-load-u16 a (+ ao i))))
                            (f32->f64 (call-leaf bf16-dp-val (ptr-load-u16 b (+ bo i)))))))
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

;; ---- Vector GEMV ----

;; One row of y with 16 lanes over K elements. Bytes view is the byte form of the BF16 operands for masked tails.
(def- bf16-gemv-row ((a (ptr u16)) (abytes (ptr u8)) (x (ptr u16)) (xbytes (ptr u8)) (row i64) (k i64)
                    (y (ptr f32 mut))) -> i64 (attrs avx512-bf16)
  (let* ((base i64 (* row k)) (acc f32x16 (v512-setzero-f32)) (i i64 0))
    (while (<= i (- k 32))
      (set! acc (v512-dpbf16ps acc (v512-loadu-i512 a (+ base i)) (v512-loadu-i512 x i)))
      (set! i (+ i 32)))
    (if (< i k)
      (let ((km i64 (call-leaf bf16-bytes (* 2 (- k i)))))
        (set! acc (v512-dpbf16ps acc
                                 (v512-maskz-loadu-i8 km abytes (+ (* 2 base) (* 2 i)))
                                 (v512-maskz-loadu-i8 km xbytes (* 2 i))))))
    (let ((v f32 (v512-reduce-add-f32 acc)))
      (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
        (set! v (call-leaf bf16-dot-scalar a base x 0 k)))
      (ptr-put-f32! y row v))
    (return 0)))

;; Four rows of y sharing each X load: four accumulators and one live X vector per K step.
(def- bf16-gemv4 ((a (ptr u16)) (abytes (ptr u8)) (x (ptr u16)) (xbytes (ptr u8)) (row i64) (k i64)
                 (y (ptr f32 mut))) -> i64 (attrs avx512-bf16)
  (let* ((c0 f32x16 (v512-setzero-f32)) (c1 f32x16 (v512-setzero-f32))
         (c2 f32x16 (v512-setzero-f32)) (c3 f32x16 (v512-setzero-f32)) (i i64 0)
         (base i64 (* row k)))
    (while (<= i (- k 32))
      (let ((xx i32x16 (v512-loadu-i512 x i)))
        (set! c0 (v512-dpbf16ps c0 (v512-loadu-i512 a (+ base i)) xx))
        (set! c1 (v512-dpbf16ps c1 (v512-loadu-i512 a (+ (+ base k) i)) xx))
        (set! c2 (v512-dpbf16ps c2 (v512-loadu-i512 a (+ (+ base (* 2 k)) i)) xx))
        (set! c3 (v512-dpbf16ps c3 (v512-loadu-i512 a (+ (+ base (* 3 k)) i)) xx)))
      (set! i (+ i 32)))
    (if (< i k)
      (let* ((km i64 (call-leaf bf16-bytes (* 2 (- k i))))
             (xx i32x16 (v512-maskz-loadu-i8 km xbytes (* 2 i))))
        (set! c0 (v512-dpbf16ps c0
                                (v512-maskz-loadu-i8 km abytes (+ (* 2 base) (* 2 i))) xx))
        (set! c1 (v512-dpbf16ps c1
                                (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base k)) (* 2 i))) xx))
        (set! c2 (v512-dpbf16ps c2
                                (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base (* 2 k))) (* 2 i))) xx))
        (set! c3 (v512-dpbf16ps c3
                                (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base (* 3 k))) (* 2 i))) xx))))
    (let ((v f32 (v512-reduce-add-f32 c0)))
      (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
        (set! v (call-leaf bf16-dot-scalar a base x 0 k)))
      (ptr-put-f32! y row v))
    (let ((v f32 (v512-reduce-add-f32 c1)))
      (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
        (set! v (call-leaf bf16-dot-scalar a (+ base k) x 0 k)))
      (ptr-put-f32! y (+ row 1) v))
    (let ((v f32 (v512-reduce-add-f32 c2)))
      (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
        (set! v (call-leaf bf16-dot-scalar a (+ base (* 2 k)) x 0 k)))
      (ptr-put-f32! y (+ row 2) v))
    (let ((v f32 (v512-reduce-add-f32 c3)))
      (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
        (set! v (call-leaf bf16-dot-scalar a (+ base (* 3 k)) x 0 k)))
      (ptr-put-f32! y (+ row 3) v)))
  (return 0))

;; ---- Vector GEMM ----

;; One row of C with 16 lanes over K elements for every column. Bytes view is the byte form of the operands.
(def- bf16-gemm-row ((a (ptr u16)) (abytes (ptr u8)) (b (ptr u16)) (bbytes (ptr u8)) (row i64) (n i64)
                    (k i64) (c (ptr f32 mut))) -> i64 (attrs avx512-bf16)
  (let* ((base i64 (* row k)) (o i64 (* row n)) (col i64 0))
    (while (< col n)
      (let* ((brow i64 (* col k)) (acc f32x16 (v512-setzero-f32)) (i i64 0))
        (while (<= i (- k 32))
          (set! acc (v512-dpbf16ps acc (v512-loadu-i512 a (+ base i)) (v512-loadu-i512 b (+ brow i))))
          (set! i (+ i 32)))
        (if (< i k)
          (let ((km i64 (call-leaf bf16-bytes (* 2 (- k i)))))
            (set! acc (v512-dpbf16ps acc
                                     (v512-maskz-loadu-i8 km abytes (+ (* 2 base) (* 2 i)))
                                     (v512-maskz-loadu-i8 km bbytes (+ (* 2 brow) (* 2 i)))))))
        (let ((v f32 (v512-reduce-add-f32 acc)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a base b brow k)))
          (ptr-put-f32! c (+ o col) v)))
      (set! col (+ col 1)))
    (return 0)))

;; Four rows of C sharing each B load over K: four accumulators and one live B vector per K step.
(def- bf16-gemm4 ((a (ptr u16)) (abytes (ptr u8)) (b (ptr u16)) (bbytes (ptr u8)) (row i64) (n i64)
                 (k i64) (c (ptr f32 mut))) -> i64 (attrs avx512-bf16)
  (let ((col i64 0))
    (while (< col n)
      (let* ((brow i64 (* col k)) (c0 f32x16 (v512-setzero-f32)) (c1 f32x16 (v512-setzero-f32))
             (c2 f32x16 (v512-setzero-f32)) (c3 f32x16 (v512-setzero-f32)) (i i64 0)
             (base i64 (* row k)))
        (while (<= i (- k 32))
          (let ((bx i32x16 (v512-loadu-i512 b (+ brow i))))
            (set! c0 (v512-dpbf16ps c0 (v512-loadu-i512 a (+ base i)) bx))
            (set! c1 (v512-dpbf16ps c1 (v512-loadu-i512 a (+ (+ base k) i)) bx))
            (set! c2 (v512-dpbf16ps c2 (v512-loadu-i512 a (+ (+ base (* 2 k)) i)) bx))
            (set! c3 (v512-dpbf16ps c3 (v512-loadu-i512 a (+ (+ base (* 3 k)) i)) bx)))
          (set! i (+ i 32)))
        (if (< i k)
          (let* ((km i64 (call-leaf bf16-bytes (* 2 (- k i))))
                 (bx i32x16 (v512-maskz-loadu-i8 km bbytes (+ (* 2 brow) (* 2 i)))))
            (set! c0 (v512-dpbf16ps c0
                                    (v512-maskz-loadu-i8 km abytes (+ (* 2 base) (* 2 i))) bx))
            (set! c1 (v512-dpbf16ps c1
                                    (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base k)) (* 2 i))) bx))
            (set! c2 (v512-dpbf16ps c2
                                    (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base (* 2 k))) (* 2 i))) bx))
            (set! c3 (v512-dpbf16ps c3
                                    (v512-maskz-loadu-i8 km abytes (+ (* 2 (+ base (* 3 k))) (* 2 i))) bx))))
        (let ((v f32 (v512-reduce-add-f32 c0)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a base b brow k)))
          (ptr-put-f32! c (+ (* row n) col) v))
        (let ((v f32 (v512-reduce-add-f32 c1)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base k) b brow k)))
          (ptr-put-f32! c (+ (* (+ row 1) n) col) v))
        (let ((v f32 (v512-reduce-add-f32 c2)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base (* 2 k)) b brow k)))
          (ptr-put-f32! c (+ (* (+ row 2) n) col) v))
        (let ((v f32 (v512-reduce-add-f32 c3)))
          (if (= (bit-and (f32->bits v) 2139095040) 2139095040)
            (set! v (call-leaf bf16-dot-scalar a (+ base (* 3 k)) b brow k)))
          (ptr-put-f32! c (+ (* (+ row 3) n) col) v)))
      (set! col (+ col 1)))
    (return 0)))

;; ---- Vector conversions ----

;; F32 -> BF16 with 32 conversions per cvtne2ps2bf16 when both 16-lane blocks have no nonzero-subnormal lane, else
;; scalar RNE for those 32 values, a 16-lane tail on cvtneps2bf16 when its block has no nonzero-subnormal lane, then
;; a scalar tail. Each block subtracts 1 from the raw u32 bit lanes before masking the exponent field and tests in
;; registers by max_f32(0x00800000 - ((bits - 1) & 0x7f800000)) == 0x00800000. Both +0.0 (0x00000000 -> 0xffffffff)
;; and -0.0 (0x80000000 -> 0x7fffffff) land on exponent mask 0x7f800000 and stay on the vector path; nonzero
;; subnormals (raw bits 0x00000001..0x007fffff and 0x80000001..0x807fffff) have masked exponent 0 after subtracting 1
;; and produce 0x00800000, forcing scalar RNE for the whole block. The only two over-approximated inputs are the
;; smallest normals +0x00800000 and -0x00800000 (which also take scalar RNE, still bit exact). Every masked exponent
;; e >= 0x00800000 produces 0x00800000 - e as either +0.0 (e = 0x00800000), -Inf (e = 0x01000000), or a negative
;; non-NaN f32 (mantissa 0, exponent <= 255), so the f32 max reduction equals 0x00800000 iff some lane had masked
;; exponent 0, even with FTZ or DAZ set.
(def- bf16-cvt-fast ((n i64) (dst (ptr u16 mut)) (fview (ptr f32 mut)) (src (ptr f32))) -> i64 (attrs avx512-bf16)
  (let ((emask i32x16 (v512-set1-i32 2139095040)) (emin i32x16 (v512-set1-i32 8388608)) (one i32x16 (v512-set1-i32 1)) (i i64 0))
    (while (<= i (- n 32))
      (let* ((lo f32x16 (v512-loadu-f32 src i)) (hi f32x16 (v512-loadu-f32 src (+ i 16)))
             (ilo i32x16 (v512-cast-f32->i512 lo)) (ihi i32x16 (v512-cast-f32->i512 hi))
             (elo i32x16 (v512-and-i512 (v512-sub-i32 ilo one) emask)) (ehi i32x16 (v512-and-i512 (v512-sub-i32 ihi one) emask))
             (dlo i32x16 (v512-sub-i32 emin elo)) (dhi i32x16 (v512-sub-i32 emin ehi))
             (mx f32 (v512-reduce-max-f32 (v512-max-f32 (v512-cast-i512->f32 dlo) (v512-cast-i512->f32 dhi)))))
        (if (= (f32->bits mx) 8388608)
          (call-leaf bf16-cvt-scalar i (+ i 32) dst src)
          (v512-storeu-i512! dst i (v512-cvtne2ps2bf16 hi lo))))
      (set! i (+ i 32)))
    (if (<= (+ i 16) n)
      (let* ((lo f32x16 (v512-loadu-f32 src i))
             (ilo i32x16 (v512-cast-f32->i512 lo))
             (elo i32x16 (v512-and-i512 (v512-sub-i32 ilo one) emask))
             (d i32x16 (v512-sub-i32 emin elo))
             (mx f32 (v512-reduce-max-f32 (v512-cast-i512->f32 d))))
        (if (= (f32->bits mx) 8388608)
          (call-leaf bf16-cvt-scalar i (+ i 16) dst src)
          (v512-mask-storeu-f32! 255 fview (shr i 1)
                                 (v512-cast-i512->f32 (v512-cvtneps2bf16 lo))))
        (set! i (+ i 16))))
    (if (< i n) (call-leaf bf16-cvt-scalar i n dst src)))
  (return 0))

;; Interleaves 32 f32 results in place: the first half holds even columns, the second holds odd ones.
(def- bf16-weave ((out (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((a0 v128 (ptr-load-v128 out (+ o i))) (b0 v128 (ptr-load-v128 out (+ o (+ i 16))))
             (a1 v128 (ptr-load-v128 out (+ o (+ i 4)))) (b1 v128 (ptr-load-v128 out (+ o (+ i 20))))
             (a2 v128 (ptr-load-v128 out (+ o (+ i 8)))) (b2 v128 (ptr-load-v128 out (+ o (+ i 24))))
             (a3 v128 (ptr-load-v128 out (+ o (+ i 12)))) (b3 v128 (ptr-load-v128 out (+ o (+ i 28)))))
        (ptr-put-v128! out (+ o i) (v128-unpacklo-f32 a0 b0))
        (ptr-put-v128! out (+ o (+ i 4)) (v128-unpackhi-f32 a0 b0))
        (ptr-put-v128! out (+ o (+ i 8)) (v128-unpacklo-f32 a1 b1))
        (ptr-put-v128! out (+ o (+ i 12)) (v128-unpackhi-f32 a1 b1))
        (ptr-put-v128! out (+ o (+ i 16)) (v128-unpacklo-f32 a2 b2))
        (ptr-put-v128! out (+ o (+ i 20)) (v128-unpackhi-f32 a2 b2))
        (ptr-put-v128! out (+ o (+ i 24)) (v128-unpacklo-f32 a3 b3))
        (ptr-put-v128! out (+ o (+ i 28)) (v128-unpackhi-f32 a3 b3)))
      (set! i (+ i 32)))
    (return 0)))

;; BF16 -> f32: scalar first 32, then two widening loads (evens at i-1, odds at i) per 32 plus a weave, then a
;; scalar tail from i. Evens need the two bytes at i-1, so the vector starts at 32; at most 31 remain for the
;; tail and no load leaves the operand. The old load pair (i and i+1) held odds and shifted evens (E1..E16),
;; which left dst[i] = src[i+1]; loading at i-1 holds exact evens E0..E15.
(def- bf16-wide-fast ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64 (attrs avx512-bf16)
  (let ((i i64 0) (hi i32x16 (v512-set1-i32 -65536)))
    (if (>= n 32)
      (progn
        (call-leaf bf16-wide-scalar 0 32 dst src)
        (set! i 32)
        (while (<= i (- n 32))
          (let ((ev f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-loadu-i512 src (- i 1)) hi)))
                (od f32x16 (v512-cast-i512->f32 (v512-and-i512 (v512-loadu-i512 src i) hi))))
            (v512-storeu-f32! dst i ev)
            (v512-storeu-f32! dst (+ i 16) od))
          (call-leaf bf16-weave dst i 32)
          (set! i (+ i 32)))))
    (if (< i n) (call-leaf bf16-wide-scalar i n dst src)))
  (return 0))

;; ---- Entry points ----

;; C[M, N] = A[M, K] @ B[N, K]^T with BF16 A and B and an f32 C. Returns -1 before any write on bad arguments.
(def v512_bf16_gemm_f32 ((m i64) (n i64) (k i64) (a (ptr u16)) (b (ptr u16)) (c (ptr f32 mut))) -> i64
  (if (or (= (call-leaf bf16-dim-ok m) 0) (= (call-leaf bf16-dim-ok n) 0) (= (call-leaf bf16-dim-ok k) 0)
          (ptr-null? a) (ptr-null? b) (ptr-null? c))
    (return -1))
  (if (or (= (call-leaf v512_bf16_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr a) (* (* m k) 2)) 1)
          (= (call-leaf v512_bf16_check_overlap (ptr-addr c) (* (* m n) 4) (ptr-addr b) (* (* n k) 2)) 1))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= k 0) (return (call-leaf bf16-zero c (* m n))))
  (if (cpu-has-avx512-bf16)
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
(def v512_bf16_gemv_f32 ((m i64) (k i64) (a (ptr u16)) (x (ptr u16)) (y (ptr f32 mut))) -> i64
  (if (or (= (call-leaf bf16-dim-ok m) 0) (= (call-leaf bf16-dim-ok k) 0)
          (ptr-null? a) (ptr-null? x) (ptr-null? y))
    (return -1))
  (if (or (= (call-leaf v512_bf16_check_overlap (ptr-addr y) (* m 4) (ptr-addr a) (* (* m k) 2)) 1)
          (= (call-leaf v512_bf16_check_overlap (ptr-addr y) (* m 4) (ptr-addr x) (* k 2)) 1))
    (return -1))
  (if (= m 0) (return 0))
  (if (= k 0) (return (call-leaf bf16-zero y m)))
  (if (cpu-has-avx512-bf16)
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
(def v512_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf bf16-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v512_bf16_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512-bf16)
    (progn
      (let-mv ((fview (ptr f32 mut)) (u0 i64)) (call-leaf bf16-as-f32m dst)
        (return (call-leaf bf16-cvt-fast n dst fview src)))))
  (return (call-leaf bf16-cvt-scalar 0 n dst src)))

;; dst[0..n) = exact f32 of src[0..n), with n BF16 values in and n f32 values out.
(def v512_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (= (call-leaf bf16-dim-ok n) 0) (ptr-null? dst) (ptr-null? src))
    (return -1))
  (if (= (call-leaf v512_bf16_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 1)
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512-bf16)
    (return (call-leaf bf16-wide-fast n dst src)))
  (return (call-leaf bf16-wide-scalar 0 n dst src)))

