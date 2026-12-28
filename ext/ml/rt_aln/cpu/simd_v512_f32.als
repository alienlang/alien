;;; ext/ml/rt_aln/cpu/simd_v512_f32.als -- AVX-512F f32 kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S for x86-64 ELF: no allocation, no libc and no C. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd_v512_f32.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v512_f32.o
;;; The probe checks AVX-512F+BW+DQ+VL, AVX2, FMA and OS-enabled ZMM state before selecting sixteen-lane leaves.
;;; Otherwise, or with ALIEN_NO_AVX512=1, the entry points use v128 and scalar leaves. The only external reference is
;;; the weak `environ` that the probe reads. For other targets use simd_wide_f32.als.
;;;
;;; Calling convention:
;;;   - A buffer is a pointer and a length in f32 elements. Pointers need no alignment.
;;;   - Every argument is checked first, also when a dimension is 0. A call returns -1 before any write if a pointer
;;;     is NULL, a dimension or length is negative, a dimension or stride is above 2^30, a stride is below 1 or below
;;;     the row length, an operand does not fit its length, or an output or the workspace overlaps any other operand.
;;;     In-place calls are overlaps too. Inputs may overlap each other. The checks cover the elements that a call
;;;     uses, which includes the padding between rows, and not the unused end of a longer buffer.
;;;   - 0 means success. Empty work returns 0 and writes nothing.
;;;
;;; Floating-point semantics, for the default MXCSR (round to nearest, no flush to zero):
;;;   - GEMM: C is first scaled by beta, then each block of at most 256 depth steps adds alpha * (sum of a * b). The
;;;     sum starts at 0 for each block, so alpha is applied, and C rounded, once per block and not once per product.
;;;     The AVX-512 leaves fuse every multiply-add; the v128 leaves round twice. beta = 0 stores +0 without reading C,
;;;     and beta = 1 leaves C as it is. alpha = 0 or k = 0 does not read A or B, so their NaN and infinities are
;;;     ignored. Otherwise NaN, infinities and subnormals follow IEEE arithmetic.
;;;   - Softmax: a row holding NaN or +inf, or only -inf, becomes all NaN. In any other row -inf gives exactly +0, and
;;;     so does an element whose e^(x - max) is below 2^-126.5. Results may be subnormal.
;;;   - RMSNorm: a row with NaN or an infinity follows IEEE f64 arithmetic, so NaN fills the row and an infinity gives
;;;     NaN at its position and zeros elsewhere. A row of zeros with eps = 0 gives NaN.
;;;   - Add: bit-identical to a scalar IEEE f32 add, except for the payload of a NaN.
;;;   - SiLU: x / (1 + e^-x). NaN stays NaN, +inf stays +inf and -0 stays -0. Inputs below -88.376, where the result
;;;     is above -4e-37, give -0, and so does -inf.

;; ---- Argument checks ----

;; Compares two address ranges of an and bn f32 elements as unsigned bytes. Returns 1 if they share a byte, 0 if they
;; do not or one is empty, and -1 for a negative length, one above 2^60, a nonempty NULL range or one that wraps.
(def- v5-overlap ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (if (or (< an 0) (< bn 0) (> an 1152921504606846976) (> bn 1152921504606846976)) (return -1))
  (if (or (and (= a 0) (> an 0)) (and (= b 0) (> bn 0))) (return -1))
  (let ((ae i64 (+ a (* an 4))) (be i64 (+ b (* bn 4))))
    (if (or (u< ae a) (u< be b)) (return -1))
    (if (or (= an 0) (= bn 0)) (return 0))
    (return (if (and (u< a be) (u< b ae)) 1 0))))

;; Checks whether two f32 buffers overlap: 1 if so, 0 if not, and -1 for an invalid range (see v5-overlap).
(def v512_check_overlap ((a (ptr f32)) (alen i64) (b (ptr f32)) (blen i64)) -> i64
  (return (call-leaf v5-overlap (ptr-addr a) alen (ptr-addr b) blen)))

;; Returns the elements from the first to the last one of an r x c row-major operand with leading dimension ld at
;; address p, or -1 if an argument is invalid or the operand does not fit in len elements. The result is at most 2^60.
(def- v5-span ((p i64) (r i64) (c i64) (ld i64) (len i64)) -> i64
  (if (or (= p 0) (< r 0) (< c 0) (< len 0) (< ld 1) (< ld c) (> ld 1073741824) (> r 1073741824)) (return -1))
  (let ((s i64 (if (or (= r 0) (= c 0)) 0 (+ (* (- r 1) ld) c))))
    (return (if (<= s len) s -1))))

;; v5-span for r contiguous rows of c elements.
(def- v5-rows ((p i64) (r i64) (c i64) (len i64)) -> i64
  (return (call-leaf v5-span p r c (if (< c 1) 1 c) len)))

;; Pointers to element o of the f32 buffers at addresses d and x. Loops that index from 0 keep their checks outside.
(def- v5-at ((d i64) (x i64) (o i64)) -> (values (ptr f32 mut) (ptr f32))
  (return (values (+ d (* o 4)) (+ x (* o 4)))))

;; ---- GEMM: workspace and packing ----

;; Blocks are 256 deep, 192 rows high and 2,048 columns wide, and the register tile is 6 x 32: twelve accumulators,
;; two B vectors and one broadcast A element fill the fifteen ZMM registers. A packed A block takes 192 KiB of L2, a
;; packed B block 2 MiB of L3 and a B micropanel 32 KiB of L1.

;; Returns the f32 elements of workspace that v512_gemm_f32 needs: 0 for empty work, or -1 if a dimension is negative
;; or above 2^30. Fifteen elements are for aligning the packed blocks to a cache line.
(def v512_gemm_ws_len ((m i64) (n i64) (k i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (> m 1073741824) (> n 1073741824) (> k 1073741824)) (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (let ((kc i64 (if (< k 256) k 256))
        (mp i64 (* (/ (+ (if (< m 192) m 192) 5) 6) 6))
        (np i64 (bit-and (+ (if (< n 2048) n 2048) 31) -32)))
    (return (+ (* (+ mp np) kc) 15))))

;; Packs a six-row A micropanel: step p fills elements [6 * p, 6 * p + 6). Rows at or past mr are zero.
(def- v5-pack-a ((d (ptr f32 mut)) (dp i64) (a (ptr f32)) (ap i64) (lda i64) (mr i64) (kc i64)) -> i64
  (let ((q i64 0) (i i64 0))
    (if (= mr 6)
      ;; Six rows of four become six vectors of four.
      (while (<= q (- kc 4))
        (let* ((s i64 (+ ap q)) (o i64 (+ dp (* q 6))) (v0 v128 (load-v128-f32 a s)) (v1 v128 (load-v128-f32 a (+ s lda)))
               (v2 v128 (load-v128-f32 a (+ s (* lda 2)))) (v3 v128 (load-v128-f32 a (+ s (* lda 3))))
               (v4 v128 (load-v128-f32 a (+ s (* lda 4)))) (v5 v128 (load-v128-f32 a (+ s (* lda 5))))
               (t0 v128 (v128-unpacklo-f32 v0 v1)) (t1 v128 (v128-unpackhi-f32 v0 v1))
               (t2 v128 (v128-unpacklo-f32 v2 v3)) (t3 v128 (v128-unpackhi-f32 v2 v3))
               (t4 v128 (v128-unpacklo-f32 v4 v5)) (t5 v128 (v128-unpackhi-f32 v4 v5)))
          (put-v128-f32! d o (v128-unpacklo-f64 t0 t2))
          (put-v128-f32! d (+ o 4) (v128-shuffle-f32 t4 t0 228))
          (put-v128-f32! d (+ o 8) (v128-unpackhi-f64 t2 t4))
          (put-v128-f32! d (+ o 12) (v128-unpacklo-f64 t1 t3))
          (put-v128-f32! d (+ o 16) (v128-shuffle-f32 t5 t1 228))
          (put-v128-f32! d (+ o 20) (v128-unpackhi-f64 t3 t5)))
        (set! q (+ q 4))))
    (while (< i 6)
      (let ((p i64 q))
        (while (< p kc)
          (let ((v f32 0.0))
            (if (< i mr) (set! v (load-f32 a (+ (+ ap p) (* i lda)))))
            (put-f32! d (+ (+ dp i) (* p 6)) v))
          (set! p (+ p 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Packs a 32-column B micropanel: step p fills elements [32 * p, 32 * p + 32). Columns at or past nr are zero.
(def- v5-pack-b-512 ((d (ptr f32 mut)) (dp i64) (b (ptr f32)) (bp i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (attrs avx512)
  (let ((p i64 0) (s i64 bp) (o i64 dp) (k0 i64 (if (< nr 16) (- (shl 1 nr) 1) 65535))
        (k1 i64 (if (> nr 16) (- (shl 1 (- nr 16)) 1) 0)))
    (while (< p kc)
      (v512-storeu-f32! d o (v512-maskz-loadu-f32 k0 b s))
      (if (> nr 16)
        (v512-storeu-f32! d (+ o 16) (v512-maskz-loadu-f32 k1 b (+ s 16)))
        (v512-storeu-f32! d (+ o 16) (v512-setzero-f32)))
      (set! s (+ s ldb))
      (set! o (+ o 32))
      (set! p (+ p 1)))
    (return 0)))

;; v5-pack-b-512 with v128 vectors.
(def- v1-pack-b ((d (ptr f32 mut)) (dp i64) (b (ptr f32)) (bp i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (let ((p i64 0) (s i64 bp) (o i64 dp))
    (while (< p kc)
      (let ((j i64 0))
        (while (<= j (- nr 4))
          (put-v128-f32! d (+ o j) (load-v128-f32 b (+ s j)))
          (set! j (+ j 4)))
        (while (< j 32)
          (let ((v f32 0.0))
            (if (< j nr) (set! v (load-f32 b (+ s j))))
            (put-f32! d (+ o j) v))
          (set! j (+ j 1))))
      (set! s (+ s ldb))
      (set! o (+ o 32))
      (set! p (+ p 1)))
    (return 0)))

;; ---- GEMM: AVX-512 register tile ----

;; Two u64 pointers from their addresses.
(def- v5-pairs ((a i64) (b i64)) -> (values (ptr u64) (ptr u64)) (return (values a b)))

;; Updates a full 6 x 32 tile at co. A is read as pairs of raw f32 bits: an integer broadcast has no false dependency
;; on its destination, and one load serves two rows. Each stream has its own pointer, so all share an index.
(def- v5-tile-6x32 ((kc i64) (a i64) (b i64) (c (ptr f32 mut)) (co i64) (ldc i64) (alpha f32)) -> i64
  (attrs avx512)
  (let-mv ((a0 (ptr u64)) (a1 (ptr u64))) (call-leaf v5-pairs a (+ a 8))
    (let-mv ((a2 (ptr u64)) (skip (ptr u64))) (call-leaf v5-pairs (+ a 16) a)
      (let-mv ((b0 (ptr f32 mut)) (b1 (ptr f32))) (call-leaf v5-at b (+ b 64) 0)
        (let* ((c00 f32x16 (v512-setzero-f32)) (c01 f32x16 (v512-setzero-f32)) (c10 f32x16 (v512-setzero-f32))
               (c11 f32x16 (v512-setzero-f32)) (c20 f32x16 (v512-setzero-f32)) (c21 f32x16 (v512-setzero-f32))
               (c30 f32x16 (v512-setzero-f32)) (c31 f32x16 (v512-setzero-f32)) (c40 f32x16 (v512-setzero-f32))
               (c41 f32x16 (v512-setzero-f32)) (c50 f32x16 (v512-setzero-f32)) (c51 f32x16 (v512-setzero-f32))
               (i i64 0) (j i64 0) (e i64 (* kc 32)))
          (while (< j e)
            (let ((v0 f32x16 (v512-loadu-f32 b0 j)) (v1 f32x16 (v512-loadu-f32 b1 j)))
              (let ((w i64 (ptr-load-u64 a0 i)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 w))))
                  (set! c00 (v512-fmadd-f32 r v0 c00))
                  (set! c01 (v512-fmadd-f32 r v1 c01)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr w 32)))))
                  (set! c10 (v512-fmadd-f32 r v0 c10))
                  (set! c11 (v512-fmadd-f32 r v1 c11))))
              (let ((w i64 (ptr-load-u64 a1 i)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 w))))
                  (set! c20 (v512-fmadd-f32 r v0 c20))
                  (set! c21 (v512-fmadd-f32 r v1 c21)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr w 32)))))
                  (set! c30 (v512-fmadd-f32 r v0 c30))
                  (set! c31 (v512-fmadd-f32 r v1 c31))))
              (let ((w i64 (ptr-load-u64 a2 i)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 w))))
                  (set! c40 (v512-fmadd-f32 r v0 c40))
                  (set! c41 (v512-fmadd-f32 r v1 c41)))
                (let ((r f32x16 (v512-cast-i512->f32 (v512-set1-i32 (shr w 32)))))
                  (set! c50 (v512-fmadd-f32 r v0 c50))
                  (set! c51 (v512-fmadd-f32 r v1 c51)))))
            (set! i (+ i 3))
            (set! j (+ j 32)))
          (let ((s f32x16 (v512-set1-f32 alpha)) (o i64 co) (r i64 0))
            ;; Each step stores the first accumulator row and moves the others up.
            (while (< r 6)
              (v512-storeu-f32! c o (v512-fmadd-f32 c00 s (v512-loadu-f32 c o)))
              (v512-storeu-f32! c (+ o 16) (v512-fmadd-f32 c01 s (v512-loadu-f32 c (+ o 16))))
              (set! c00 c10)
              (set! c01 c11)
              (set! c10 c20)
              (set! c11 c21)
              (set! c20 c30)
              (set! c21 c31)
              (set! c30 c40)
              (set! c31 c41)
              (set! c40 c50)
              (set! c41 c51)
              (set! o (+ o ldc))
              (set! r (+ r 1)))
            (return 0)))))))

;; Updates an edge tile using only real rows and nonempty vectors. B is zero-padded; zero the corresponding A and
;; alpha lanes as well, so padded products cannot evaluate infinity times zero.
(def- v5-tile-edge ((kc i64) (ws (ptr f32)) (ap i64) (bp i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                    (mr i64) (nr i64) (alpha f32)) -> i64
  (attrs avx512)
  (let ((j i64 0))
    (while (< j nr)
      (let* ((lanes i64 (if (< (- nr j) 16) (- nr j) 16)) (mask i64 (- (shl 1 lanes) 1))
             (s f32x16 (v512-maskz-mov-f32 mask (v512-set1-f32 alpha))) (r i64 0) (o i64 (+ co j)))
        (while (< r mr)
          (let ((p i64 0) (a i64 (+ ap r)) (b i64 (+ bp j)) (sum f32x16 (v512-setzero-f32)))
            (while (< p kc)
              (let ((v f32x16 (v512-maskz-mov-f32 mask (v512-set1-f32 (load-f32 ws a)))))
                (set! sum (v512-fmadd-f32 v (v512-loadu-f32 ws b) sum)))
              (set! a (+ a 6))
              (set! b (+ b 32))
              (set! p (+ p 1)))
            (v512-mask-storeu-f32! mask c o (v512-fmadd-f32 sum s (v512-maskz-loadu-f32 mask c o))))
          (set! o (+ o ldc))
          (set! r (+ r 1))))
      (set! j (+ j 16)))
    (return 0)))

;; Adds the product of one packed block to c at co. ws holds packed B at bp and packed A at ap.
(def- v5-macro ((mc i64) (nc i64) (kc i64) (ws (ptr f32)) (ap i64) (bp i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                (alpha f32)) -> i64
  (attrs avx512)
  (let ((j i64 0) (base i64 (ptr-addr ws)))
    (while (< j nc)
      (let ((nr i64 (if (< (- nc j) 32) (- nc j) 32)) (i i64 0))
        (while (< i mc)
          (let ((a i64 (+ ap (* i kc))) (b i64 (+ bp (* j kc))) (o i64 (+ co (+ (* i ldc) j)))
                (mr i64 (if (< (- mc i) 6) (- mc i) 6)))
            (if (and (= mr 6) (= nr 32))
              (call-leaf v5-tile-6x32 kc (+ base (* 4 a)) (+ base (* 4 b)) c o ldc alpha)
              (call-leaf v5-tile-edge kc ws a b c o ldc mr nr alpha)))
          (set! i (+ i 6))))
      (set! j (+ j 32)))
    (return 0)))

;; ---- GEMM: v128 register tile ----

;; Updates a full 3 x 8 SSE2 tile from the same micropanels, which start at ap and bp.
(def- v1-tile-3x8 ((kc i64) (a (ptr f32)) (ap i64) (b (ptr f32)) (bp i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                   (alpha f32)) -> i64
  (let* ((c00 v128 (v128-splat-f32 0.0)) (c01 v128 (v128-splat-f32 0.0)) (c10 v128 (v128-splat-f32 0.0))
         (c11 v128 (v128-splat-f32 0.0)) (c20 v128 (v128-splat-f32 0.0)) (c21 v128 (v128-splat-f32 0.0))
         (i i64 ap) (j i64 bp) (e i64 (+ bp (* kc 32))))
    (while (< j e)
      (let ((b0 v128 (load-v128-f32 b j)) (b1 v128 (load-v128-f32 b (+ j 4))))
        (let ((r v128 (v128-splat-f32 (load-f32 a i))))
          (set! c00 (v128-fma-f32 c00 r b0))
          (set! c01 (v128-fma-f32 c01 r b1)))
        (let ((r v128 (v128-splat-f32 (load-f32 a (+ i 1)))))
          (set! c10 (v128-fma-f32 c10 r b0))
          (set! c11 (v128-fma-f32 c11 r b1)))
        (let ((r v128 (v128-splat-f32 (load-f32 a (+ i 2)))))
          (set! c20 (v128-fma-f32 c20 r b0))
          (set! c21 (v128-fma-f32 c21 r b1))))
      (set! i (+ i 6))
      (set! j (+ j 32)))
    (let ((s v128 (v128-splat-f32 alpha)) (o i64 co) (r i64 0))
      (while (< r 3)
        (put-v128-f32! c o (v128-fma-f32 (load-v128-f32 c o) c00 s))
        (put-v128-f32! c (+ o 4) (v128-fma-f32 (load-v128-f32 c (+ o 4)) c01 s))
        (set! c00 c10)
        (set! c01 c11)
        (set! c10 c20)
        (set! c11 c21)
        (set! o (+ o ldc))
        (set! r (+ r 1)))
      (return 0))))

;; SSE2 has no arithmetic masks. Evaluate only real cells in a partial tile, rounding as the v128 body does.
(def- v1-tile-edge ((kc i64) (ws (ptr f32)) (ap i64) (bp i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                    (mr i64) (nr i64) (alpha f32)) -> i64
  (let ((r i64 0) (o i64 co))
    (while (< r mr)
      (let ((j i64 0))
        (while (< j nr)
          (let ((p i64 0) (a i64 (+ ap r)) (b i64 (+ bp j)) (sum f32 0.0))
            (while (< p kc)
              (set! sum (f32+ sum (f32* (load-f32 ws a) (load-f32 ws b))))
              (set! a (+ a 6))
              (set! b (+ b 32))
              (set! p (+ p 1)))
            (put-f32! c (+ o j) (f32+ (load-f32 c (+ o j)) (f32* sum alpha))))
          (set! j (+ j 1))))
      (set! o (+ o ldc))
      (set! r (+ r 1)))
    (return 0)))

;; v5-macro with v128 tiles.
(def- v1-macro ((mc i64) (nc i64) (kc i64) (ws (ptr f32)) (ap i64) (bp i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                (alpha f32)) -> i64
  (let ((j i64 0))
    (while (< j nc)
      (let ((nr i64 (if (< (- nc j) 8) (- nc j) 8)) (b i64 (+ bp (+ (* (bit-and j -32) kc) (bit-and j 31)))) (i i64 0))
        (while (< i mc)
          (let* ((r i64 (mod i 6)) (a i64 (+ ap (+ (* (- i r) kc) r))) (o i64 (+ co (+ (* i ldc) j)))
                 (mr i64 (if (< (- mc i) 3) (- mc i) 3)))
            (if (and (= mr 3) (= nr 8))
              (call-leaf v1-tile-3x8 kc ws a ws b c o ldc alpha)
              (call-leaf v1-tile-edge kc ws a b c o ldc mr nr alpha)))
          (set! i (+ i 3))))
      (set! j (+ j 8)))
    (return 0)))

;; ---- Row helpers ----

;; x[i] = x[i] * r for n elements, sixteen lanes at a time.
(def- v5-scale-512 ((x (ptr f32 mut)) (n i64) (r f32)) -> i64
  (attrs avx512)
  (let ((v f32x16 (v512-set1-f32 r)) (i i64 0))
    (while (<= i (- n 64))
      (v512-storeu-f32! x i (v512-mul-f32 (v512-loadu-f32 x i) v))
      (v512-storeu-f32! x (+ i 16) (v512-mul-f32 (v512-loadu-f32 x (+ i 16)) v))
      (v512-storeu-f32! x (+ i 32) (v512-mul-f32 (v512-loadu-f32 x (+ i 32)) v))
      (v512-storeu-f32! x (+ i 48) (v512-mul-f32 (v512-loadu-f32 x (+ i 48)) v))
      (set! i (+ i 64)))
    (while (< i n)
      (let ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535)))
        ;; Inactive elements are zero, so also clear the broadcast (r may be infinite).
        (v512-mask-storeu-f32! k x i (v512-mul-f32 (v512-maskz-loadu-f32 k x i) (v512-maskz-mov-f32 k v))))
      (set! i (+ i 16)))
    (return 0)))

;; x[i] = x[i] * r for n elements with the widest vectors of the CPU.
(def- v5-scale ((x (ptr f32 mut)) (n i64) (r f32)) -> i64
  (if (cpu-has-avx512) (return (call-leaf v5-scale-512 x n r)))
  (let ((v v128 (v128-splat-f32 r)) (i i64 0))
    (while (<= i (- n 8))
      (put-v128-f32! x i (v128-f32x4-mul (load-v128-f32 x i) v))
      (put-v128-f32! x (+ i 4) (v128-f32x4-mul (load-v128-f32 x (+ i 4)) v))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! x i (f32* (load-f32 x i) r))
      (set! i (+ i 1)))
    (return 0)))

;; Applies c = beta * c to an m x n matrix. beta = 0 stores zeros without reading c; beta = 1 writes nothing.
(def- v5-scale-c ((c (ptr f32 mut)) (ldc i64) (m i64) (n i64) (beta f32)) -> i64
  (if (= (f32-eq beta 1.0) 1) (return 0))
  (let ((i i64 0) (clear i64 (f32-eq beta 0.0)))
    (while (< i m)
      (let* ((j i64 (* i ldc)) (e i64 (+ j n)))
        (if (= clear 0)
          (let-mv ((d (ptr f32 mut)) (skip (ptr f32))) (call-leaf v5-at (ptr-addr c) (ptr-addr c) j)
            (call-leaf v5-scale d n beta))
          (progn
            (while (<= j (- e 4))
              (put-v128-f32! c j (v128-splat-f32 0.0))
              (set! j (+ j 4)))
            (while (< j e)
              (put-f32! c j 0.0)
              (set! j (+ j 1))))))
      (set! i (+ i 1)))
    (return 0)))

;; ---- GEMM: entry point ----

;; Runs the blocked product for checked, nonempty operands. ws has v512_gemm_ws_len elements.
(def- v5-gemm-blocks ((m i64) (n i64) (k i64) (alpha f32) (a (ptr f32)) (lda i64) (b (ptr f32)) (ldb i64)
                      (c (ptr f32 mut)) (ldc i64) (ws (ptr f32 mut))) -> i64
  (let* ((bp i64 (shr (bit-and (neg (ptr-addr ws)) 63) 2))
         (ap i64 (+ bp (* (bit-and (+ (if (< n 2048) n 2048) 31) -32) (if (< k 256) k 256)))) (jc i64 0))
    (while (< jc n)
      (let ((nc i64 (if (< (- n jc) 2048) (- n jc) 2048)) (pc i64 0))
        (while (< pc k)
          (let ((kc i64 (if (< (- k pc) 256) (- k pc) 256)) (j i64 0) (ic i64 0))
            (while (< j nc)
              (let ((nr i64 (if (< (- nc j) 32) (- nc j) 32)) (s i64 (+ (* pc ldb) (+ jc j))))
                (if (cpu-has-avx512)
                  (call-leaf v5-pack-b-512 ws (+ bp (* j kc)) b s ldb nr kc)
                  (call-leaf v1-pack-b ws (+ bp (* j kc)) b s ldb nr kc)))
              (set! j (+ j 32)))
            (while (< ic m)
              (let ((mc i64 (if (< (- m ic) 192) (- m ic) 192)) (i i64 0) (co i64 (+ (* ic ldc) jc)))
                (while (< i mc)
                  (call-leaf v5-pack-a ws (+ ap (* i kc)) a (+ (* (+ ic i) lda) pc) lda (if (< (- mc i) 6) (- mc i) 6) kc)
                  (set! i (+ i 6)))
                (if (cpu-has-avx512)
                  (call-leaf v5-macro mc nc kc ws ap bp c co ldc alpha)
                  (call-leaf v1-macro mc nc kc ws ap bp c co ldc alpha)))
              (set! ic (+ ic 192))))
          (set! pc (+ pc 256))))
      (set! jc (+ jc 2048)))
    (return 0)))

;; Row-major C = alpha * A * B + beta * C with A m x k, B k x n and leading dimensions in elements. ws needs
;; v512_gemm_ws_len elements; more than that is not used. Callers can split the rows or columns of C across threads,
;; with one workspace each.
(def v512_gemm_f32 ((m i64) (n i64) (k i64) (alpha f32) (a (ptr f32)) (alen i64) (lda i64) (b (ptr f32)) (blen i64)
                    (ldb i64) (beta f32) (c (ptr f32 mut)) (clen i64) (ldc i64) (ws (ptr f32 mut)) (wlen i64)) -> i64
  (let* ((need i64 (call-leaf v512_gemm_ws_len m n k)) (ad i64 (ptr-addr a)) (bd i64 (ptr-addr b)) (cd i64 (ptr-addr c))
         (wd i64 (ptr-addr ws)) (as i64 (call-leaf v5-span ad m k lda alen)) (bs i64 (call-leaf v5-span bd k n ldb blen))
         (cs i64 (call-leaf v5-span cd m n ldc clen)) (wn i64 (call-leaf v5-rows wd 1 need wlen)))
    (if (or (< need 0) (< as 0) (< bs 0) (< cs 0) (< wn 0)) (return -1))
    (if (or (!= (call-leaf v5-overlap cd cs ad as) 0)
          (!= (call-leaf v5-overlap cd cs bd bs) 0)
          (!= (call-leaf v5-overlap cd cs wd wn) 0)
          (!= (call-leaf v5-overlap wd wn ad as) 0)
          (!= (call-leaf v5-overlap wd wn bd bs) 0))
      (return -1))
    (if (or (= m 0) (= n 0)) (return 0))
    (call-leaf v5-scale-c c ldc m n beta)
    (if (or (= k 0) (= (f32-eq alpha 0.0) 1)) (return 0))
    (return (call-leaf v5-gemm-blocks m n k alpha a lda b ldb c ldc ws))))

;; ---- Softmax ----

;; Largest of n elements, sixteen lanes at a time. max returns its second operand for a NaN, so the running maximum
;; comes second and NaN is skipped; softmax still sees it through the sum. Lanes past the end count as -inf.
(def- v5-max-512 ((x (ptr f32)) (n i64)) -> f32
  (attrs avx512)
  (let* ((ninf f32x16 (v512-set1-f32 (bits->f32 4286578688))) (m0 f32x16 ninf) (m1 f32x16 ninf) (m2 f32x16 ninf) (m3 f32x16 ninf) (i i64 0))
    (while (<= i (- n 64))
      (set! m0 (v512-max-f32 (v512-loadu-f32 x i) m0))
      (set! m1 (v512-max-f32 (v512-loadu-f32 x (+ i 16)) m1))
      (set! m2 (v512-max-f32 (v512-loadu-f32 x (+ i 32)) m2))
      (set! m3 (v512-max-f32 (v512-loadu-f32 x (+ i 48)) m3))
      (set! i (+ i 64)))
    (while (<= i (- n 16))
      (set! m0 (v512-max-f32 (v512-loadu-f32 x i) m0))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1))
             (pad i32x16 (v512-cast-f32->i512 (v512-maskz-mov-f32 (bit-xor k 65535) ninf)))
             (v i32x16 (v512-or-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x i)) pad)))
        (set! m1 (v512-max-f32 (v512-cast-i512->f32 v) m1))))
    (return (v512-reduce-max-f32 (v512-max-f32 (v512-max-f32 m0 m1) (v512-max-f32 m2 m3))))))

;; v5-max-512 with v128 vectors.
(def- v1-max ((x (ptr f32)) (n i64)) -> f32
  (let* ((ninf f32 (bits->f32 4286578688)) (m0 v128 (v128-splat-f32 ninf)) (m1 v128 m0) (i i64 0))
    (while (<= i (- n 8))
      (set! m0 (v128-f32x4-max (load-v128-f32 x i) m0))
      (set! m1 (v128-f32x4-max (load-v128-f32 x (+ i 4)) m1))
      (set! i (+ i 8)))
    (let ((m f32 (v128-reduce-max-f32 (v128-f32x4-max m0 m1))))
      (while (< i n)
        (set! m (f32-max (load-f32 x i) m))
        (set! i (+ i 1)))
      (return m))))

;; Stores e^(x - top) for n elements, where top is their maximum, and returns the f64 sum of the stored values. e^z =
;; 2^k * e^r with k = round(z / ln2) and |r| <= ln2 / 2; e^r is a degree-5 minimax polynomial with relative error
;; 1.5e-7. Adding 128 + 127 + 0.5 to z / ln2 leaves k + 127 in bits 16 to 22, and seven doublings move it to the
;; exponent field. The bit left from the 128 lands in the sign, so the polynomial is negated. The clamp at -127 ln2
;; makes 2^k zero for every smaller z. It keeps NaN, which is why its bound comes first. The f32 lanes join the f64
;; total every 1,024 elements.
(def- v5-exp-512 ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (top f32)) -> f64
  (attrs avx512)
  (let* ((total f64 0.0) (i i64 0) (vt f32x16 (v512-set1-f32 top))
         (lo f32x16 (v512-set1-f32 -88.029694)) (cl f32x16 (v512-set1-f32 1.44269504)) (magic f32x16 (v512-set1-f32 255.5))
         (field i32x16 (v512-set1-i32 -65536)) (bias f32x16 (v512-set1-f32 255.0))
         (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
         (c5 f32x16 (v512-set1-f32 -0.00836916547)) (c4 f32x16 (v512-set1-f32 -0.0419176295))
         (c3 f32x16 (v512-set1-f32 -0.166665226)) (c2 f32x16 (v512-set1-f32 -0.499989927))
         (c1 f32x16 (v512-set1-f32 -1.0)))
    (while (< i n)
      (let ((s f32x16 (v512-setzero-f32)) (stop i64 (if (< (- n i) 1024) n (+ i 1024))))
        (while (< i stop)
          (let ((v f32x16 vt) (m f32x16 vt) (left i64 (- n i)) (mask i64 65535))
            (if (>= left 16) (set! v (v512-loadu-f32 x i))
              (progn
                (set! mask (- (shl 1 left) 1))
                (set! v (v512-maskz-loadu-f32 mask x i))
                ;; Compute exp(0) in inactive lanes, even if the real maximum is infinite.
                (set! m (v512-maskz-mov-f32 mask vt))))
            (let* ((z f32x16 (v512-max-f32 lo (v512-sub-f32 v m)))
                   (q i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-fmadd-f32 z cl magic)) field))
                   (k f32x16 (v512-sub-f32 (v512-cast-i512->f32 q) bias))
                   (r f32x16 (v512-fmadd-f32 k lw (v512-fmadd-f32 k hi z)))
                   (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 (v512-fmadd-f32 r c5 c4) r c3) r c2))
                   (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c1) r c1))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (q i32x16 (v512-add-i32 q q))
                   (y f32x16 (v512-mul-f32 p (v512-cast-i512->f32 q))))
              (if (>= left 16) (v512-storeu-f32! d i y)
                (progn
                  (set! y (v512-maskz-mov-f32 mask y))
                  (v512-mask-storeu-f32! mask d i y)))
              (set! s (v512-add-f32 s y))))
          (set! i (+ i 16)))
        (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 s))))))
    (return total)))

;; e^z for z <= 89, with the reduction and polynomial of v5-exp-512: +0 below -126.5 ln2 and +inf from 127.5 ln2. The
;; conversion of a NaN gives k = -2^63, whose scale is 0, and the polynomial keeps the NaN.
(def- v1-exp1 ((z0 f32)) -> f32
  (let* ((z f32 (f32-max -88.029694 z0)) (n i64 (f32->i64 (f32+ (f32* z 1.44269504) 127.5))) (k f32 (i64->f32 (- n 127)))
         (r f32 (f32+ (f32- z (f32* k 0.693359375)) (f32* k 0.000212194440)))
         (p f32 (f32+ (f32* (f32+ (f32* r 0.00836916547) 0.0419176295) r) 0.166665226))
         (p f32 (f32+ (f32* (f32* (f32+ (f32* p r) 0.499989927) r) r) (f32+ r 1.0)))
         (q f32 (bits->f32 (bit-and (shl n 23) 2139095040))))
    (return (f32* p q))))

;; v5-exp-512 with v128 vectors. Adding 98431 to k leaves (k + 127) * 128 in the low half of the lane, and moving that
;; half up gives the bits of 2^k.
(def- v1-exp ((d (ptr f32 mut)) (x (ptr f32)) (n i64) (top f32)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (<= i (- n 4))
      (let ((s v128 (v128-splat-f32 0.0)) (stop i64 (if (< (- n i) 256) (- n 4) (+ i 252))))
        (while (<= i stop)
          (let* ((zero v128 (v128-splat-f32 0.0)) (magic v128 (v128-splat-f32 12582912.0))
                 (z v128 (v128-f32x4-sub (load-v128-f32 x i) (v128-splat-f32 top)))
                 (z v128 (v128-f32x4-max (v128-splat-f32 -88.029694) z))
                 (k v128 (v128-f32x4-sub (v128-fma-f32 magic z (v128-splat-f32 1.44269504)) magic))
                 (r v128 (v128-fma-f32 z k (v128-splat-f32 -0.693359375)))
                 (r v128 (v128-fma-f32 r k (v128-splat-f32 0.000212194440)))
                 (p v128 (v128-fma-f32 (v128-splat-f32 0.0419176295) r (v128-splat-f32 0.00836916547)))
                 (p v128 (v128-fma-f32 (v128-splat-f32 0.166665226) p r))
                 (p v128 (v128-fma-f32 (v128-splat-f32 0.499989927) p r))
                 (p v128 (v128-fma-f32 r p (v128-f32x4-mul r r)))
                 (b v128 (v128-f32x4-add k (v128-splat-f32 98431.0)))
                 (q v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero b) (v128-unpackhi-i16 zero b) 136))
                 (y v128 (v128-fma-f32 q p q)))
            (put-v128-f32! d i y)
            (set! s (v128-f32x4-add s y)))
          (set! i (+ i 4)))
        (set! total (f64+ total (f32->f64 (v128-f32x4-hsum s))))))
    (while (< i n)
      (let ((y f32 (call-leaf v1-exp1 (f32- (load-f32 x i) top))))
        (put-f32! d i y)
        (set! total (f64+ total (f32->f64 y))))
      (set! i (+ i 1)))
    (return total)))

;; Softmax over `rows` contiguous rows of n elements: d = e^(x - max) / sum. d must not overlap x.
(def v512_softmax_f32 ((rows i64) (n i64) (d (ptr f32 mut)) (dlen i64) (x (ptr f32)) (xlen i64)) -> i64
  (let ((ds i64 (call-leaf v5-rows (ptr-addr d) rows n dlen)) (xs i64 (call-leaf v5-rows (ptr-addr x) rows n xlen))
        (o i64 0))
    (if (or (< ds 0) (< xs 0)) (return -1))
    (if (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr x) xs) 0) (return -1))
    (while (< o ds)
      (let ((sum f64 0.0))
        (let-mv ((dr (ptr f32 mut)) (xr (ptr f32))) (call-leaf v5-at (ptr-addr d) (ptr-addr x) o)
          (if (cpu-has-avx512)
            (set! sum (call-leaf v5-exp-512 dr xr n (call-leaf v5-max-512 xr n)))
            (set! sum (call-leaf v1-exp dr xr n (call-leaf v1-max xr n))))
          (call-leaf v5-scale dr n (f64->f32 (f64/ 1.0 sum)))))
      (set! o (+ o n)))
    (return 0)))

;; ---- RMSNorm ----

;; Sum of squares of n elements, sixteen lanes at a time. Lanes accumulate in f32 for at most 4,096 elements before
;; they join the f64 total, so rounding error does not grow with n.
(def- v5-sum-sq-512 ((x (ptr f32)) (n i64)) -> f64
  (attrs avx512)
  (let ((total f64 0.0) (i i64 0))
    (while (< i n)
      (let ((s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32)) (s2 f32x16 (v512-setzero-f32))
            (s3 f32x16 (v512-setzero-f32)) (stop i64 (if (< (- n i) 4096) n (+ i 4096))))
        (while (<= i (- stop 64))
          (let ((v0 f32x16 (v512-loadu-f32 x i)) (v1 f32x16 (v512-loadu-f32 x (+ i 16)))
                (v2 f32x16 (v512-loadu-f32 x (+ i 32))) (v3 f32x16 (v512-loadu-f32 x (+ i 48))))
            (set! s0 (v512-fmadd-f32 v0 v0 s0))
            (set! s1 (v512-fmadd-f32 v1 v1 s1))
            (set! s2 (v512-fmadd-f32 v2 v2 s2))
            (set! s3 (v512-fmadd-f32 v3 v3 s3)))
          (set! i (+ i 64)))
        (while (< i stop)
          (let ((v f32x16 (v512-maskz-loadu-f32 (if (< (- stop i) 16) (- (shl 1 (- stop i)) 1) 65535) x i)))
            (set! s0 (v512-fmadd-f32 v v s0)))
          (set! i (+ i 16)))
        (set! i stop)
        (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 s0 s1)
                                                                             (v512-add-f32 s2 s3))))))))
    (return total)))

;; v5-sum-sq-512 with v128 vectors. The last elements join in f64.
(def- v1-sum-sq ((x (ptr f32)) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (<= i (- n 16))
      (let ((s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0)) (s2 v128 (v128-splat-f32 0.0))
            (s3 v128 (v128-splat-f32 0.0)) (stop i64 (if (< (- n i) 1024) (- n 16) (+ i 1008))))
        (while (<= i stop)
          (let ((v0 v128 (load-v128-f32 x i)) (v1 v128 (load-v128-f32 x (+ i 4)))
                (v2 v128 (load-v128-f32 x (+ i 8))) (v3 v128 (load-v128-f32 x (+ i 12))))
            (set! s0 (v128-fma-f32 s0 v0 v0))
            (set! s1 (v128-fma-f32 s1 v1 v1))
            (set! s2 (v128-fma-f32 s2 v2 v2))
            (set! s3 (v128-fma-f32 s3 v3 v3)))
          (set! i (+ i 16)))
        (set! total (f64+ total (f32->f64 (v128-f32x4-hsum (v128-f32x4-add (v128-f32x4-add s0 s1)
                                                                           (v128-f32x4-add s2 s3))))))))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! total (f64+ total (f64* v v))))
      (set! i (+ i 1)))
    (return total)))

;; Largest |w[i]| of n weights, or 0 for none. NaN is skipped, so it cannot hide a large weight.
(def- v5-max-abs-512 ((w (ptr f32)) (n i64)) -> f32
  (attrs avx512)
  (let ((m f32x16 (v512-setzero-f32)) (sign i32x16 (v512-set1-i32 2147483647)) (i i64 0))
    (while (< i n)
      (let ((v f32x16 (v512-maskz-loadu-f32 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535) w i)))
        (set! m (v512-max-f32 (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 v) sign)) m)))
      (set! i (+ i 16)))
    (return (v512-reduce-max-f32 m))))

;; v5-max-abs-512 with v128 vectors.
(def- v1-max-abs ((w (ptr f32)) (n i64)) -> f32
  (let ((m v128 (v128-splat-f32 0.0)) (zero v128 (v128-splat-f32 0.0)) (i i64 0))
    (while (<= i (- n 4))
      (let ((v v128 (load-v128-f32 w i)))
        (set! m (v128-f32x4-max (v128-f32x4-max v (v128-f32x4-sub zero v)) m)))
      (set! i (+ i 4)))
    (let ((s f32 (v128-reduce-max-f32 m)))
      (while (< i n)
        (set! s (f32-max (f32-abs (load-f32 w i)) s))
        (set! i (+ i 1)))
      (return s))))

;; d[i] = x[i] * r * w[i] for n elements, where big is r * 2^64; without w if weighted is 0. The products keep the
;; extra 2^64 until the last step, so a small x * r cannot lose bits below the f32 range before a large weight brings
;; it back.
(def- v5-scale-w-512 ((d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (weighted i64) (n i64) (big f32)) -> i64
  (attrs avx512)
  (let ((vr f32x16 (v512-set1-f32 big)) (vd f32x16 (v512-set1-f32 5.421010862427522e-20)) (i i64 0))
    (while (<= i (- n 64))
      (let ((v0 f32x16 (v512-mul-f32 (v512-loadu-f32 x i) vr)) (v1 f32x16 (v512-mul-f32 (v512-loadu-f32 x (+ i 16)) vr))
            (v2 f32x16 (v512-mul-f32 (v512-loadu-f32 x (+ i 32)) vr))
            (v3 f32x16 (v512-mul-f32 (v512-loadu-f32 x (+ i 48)) vr)))
        (if (> weighted 0)
          (progn
            (set! v0 (v512-mul-f32 v0 (v512-loadu-f32 w i)))
            (set! v1 (v512-mul-f32 v1 (v512-loadu-f32 w (+ i 16))))
            (set! v2 (v512-mul-f32 v2 (v512-loadu-f32 w (+ i 32))))
            (set! v3 (v512-mul-f32 v3 (v512-loadu-f32 w (+ i 48))))))
        (v512-storeu-f32! d i (v512-mul-f32 v0 vd))
        (v512-storeu-f32! d (+ i 16) (v512-mul-f32 v1 vd))
        (v512-storeu-f32! d (+ i 32) (v512-mul-f32 v2 vd))
        (v512-storeu-f32! d (+ i 48) (v512-mul-f32 v3 vd)))
      (set! i (+ i 64)))
    ;; The caller admits only finite fast-path scales and weights (or NaN weights). Inactive lanes multiply zero.
    (while (< i n)
      (let* ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535))
             (v f32x16 (v512-mul-f32 (v512-maskz-loadu-f32 k x i) vr)))
        (if (> weighted 0) (set! v (v512-mul-f32 v (v512-maskz-loadu-f32 k w i))))
        (v512-mask-storeu-f32! k d i (v512-mul-f32 v vd)))
      (set! i (+ i 16)))
    (return 0)))

;; v5-scale-w-512 with v128 vectors.
(def- v1-scale-w ((d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (weighted i64) (n i64) (big f32)) -> i64
  (let ((vr v128 (v128-splat-f32 big)) (vd v128 (v128-splat-f32 5.421010862427522e-20)) (i i64 0))
    (while (<= i (- n 4))
      (let ((v v128 (v128-f32x4-mul (load-v128-f32 x i) vr)))
        (if (> weighted 0) (set! v (v128-f32x4-mul v (load-v128-f32 w i))))
        (put-v128-f32! d i (v128-f32x4-mul v vd)))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((v f32 (f32* (load-f32 x i) big)))
        (if (> weighted 0) (set! v (f32* v (load-f32 w i))))
        (put-f32! d i (f32* v 5.421010862427522e-20)))
      (set! i (+ i 1)))
    (return 0)))

;; Scalar f64 form of one RMSNorm row, for scales or weights that the f32 path cannot hold. Each result rounds to f32
;; once. weighted is 0 if there is no w.
(def- v5-rmsnorm-slow ((d (ptr f32 mut)) (x (ptr f32)) (w (ptr f32)) (weighted i64) (n i64) (eps f64)) -> i64
  (let ((sum f64 0.0) (i i64 0))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (set! sum (f64+ sum (f64* v v))))
      (set! i (+ i 1)))
    (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps)))))
      (set! i 0)
      (while (< i n)
        (let ((v f64 (f64* (f32->f64 (load-f32 x i)) r)))
          (if (> weighted 0) (set! v (f64* v (f32->f64 (load-f32 w i)))))
          (put-f32! d i (f64->f32 v)))
        (set! i (+ i 1))))
    (return 0)))

;; RMSNorm over `rows` contiguous rows of n elements: d = x / sqrt(mean(x^2) + eps) * w. wlen = 0 means no weight, and
;; only then may w be NULL. eps must be finite and at least 0. d must not overlap x or w. A row takes the f32 path
;; only if all of these hold; NaN fails every test. Other rows take the scalar f64 path.
;;   - Its sum of squares is at least 1e-24, so the f32 squares that matter are normal and the scale is below 2^55.
;;   - max |w| <= 1e12 and scale * max |w| >= 1e-30, where max |w| is 1 without a weight. This also excludes a sum that
;;     overflows f32, whose scale is 0. As |x| * scale <= sqrt(n) <= 2^15, every product in the vector loop is below
;;     2^120.
(def v512_rmsnorm_f32 ((rows i64) (n i64) (d (ptr f32 mut)) (dlen i64) (x (ptr f32)) (xlen i64) (w (ptr f32)) (wlen i64)
                       (eps f64)) -> i64
  (let ((ds i64 (call-leaf v5-rows (ptr-addr d) rows n dlen)) (xs i64 (call-leaf v5-rows (ptr-addr x) rows n xlen))
        (ws i64 0) (top f64 1.0) (o i64 0))
    (if (!= wlen 0) (set! ws (call-leaf v5-rows (ptr-addr w) 1 n wlen)))
    (if (or (< ds 0) (< xs 0) (< ws 0) (= (f64-ge eps 0.0) 0) (= (f64-le eps 1.7976931348623157e308) 0)) (return -1))
    (if (or (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr x) xs) 0)
          (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr w) ws) 0))
      (return -1))
    (if (= ds 0) (return 0))
    (if (> ws 0)
      (if (cpu-has-avx512)
        (set! top (f32->f64 (call-leaf v5-max-abs-512 w n)))
        (set! top (f32->f64 (call-leaf v1-max-abs w n)))))
    (while (< o ds)
      (let-mv ((dr (ptr f32 mut)) (xr (ptr f32))) (call-leaf v5-at (ptr-addr d) (ptr-addr x) o)
        (let ((sum f64 0.0))
          (if (cpu-has-avx512)
            (set! sum (call-leaf v5-sum-sq-512 xr n))
            (set! sum (call-leaf v1-sum-sq xr n)))
          (if (or (= (f64-ge sum 1e-24) 0) (= (f64-le top 1e12) 0))
            (call-leaf v5-rmsnorm-slow dr xr w ws n eps)
            (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps)))))
              (if (= (f64-ge (f64* r top) 1e-30) 0)
                (call-leaf v5-rmsnorm-slow dr xr w ws n eps)
                (let ((big f32 (f64->f32 (f64* r 18446744073709551616.0))))
                  (if (cpu-has-avx512) (call-leaf v5-scale-w-512 dr xr w ws n big)
                    (call-leaf v1-scale-w dr xr w ws n big))))))))
      (set! o (+ o n)))
    (return 0)))

;; ---- Elementwise kernels ----

;; d[i] = a[i] + b[i] for n elements, sixteen lanes at a time.
(def- v5-add-512 ((n i64) (d (ptr f32 mut)) (a (ptr f32)) (b (ptr f32))) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= i (- n 64))
      (v512-storeu-f32! d i (v512-add-f32 (v512-loadu-f32 a i) (v512-loadu-f32 b i)))
      (v512-storeu-f32! d (+ i 16) (v512-add-f32 (v512-loadu-f32 a (+ i 16)) (v512-loadu-f32 b (+ i 16))))
      (v512-storeu-f32! d (+ i 32) (v512-add-f32 (v512-loadu-f32 a (+ i 32)) (v512-loadu-f32 b (+ i 32))))
      (v512-storeu-f32! d (+ i 48) (v512-add-f32 (v512-loadu-f32 a (+ i 48)) (v512-loadu-f32 b (+ i 48))))
      (set! i (+ i 64)))
    (while (< i n)
      (let ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535)))
        (v512-mask-storeu-f32! k d i (v512-add-f32 (v512-maskz-loadu-f32 k a i) (v512-maskz-loadu-f32 k b i))))
      (set! i (+ i 16)))
    (return 0)))

;; d[i] = a[i] + b[i] for n elements. d must not overlap a or b.
(def v512_ew_add_f32 ((n i64) (d (ptr f32 mut)) (dlen i64) (a (ptr f32)) (alen i64) (b (ptr f32)) (blen i64)) -> i64
  (let ((ds i64 (call-leaf v5-rows (ptr-addr d) 1 n dlen)) (as i64 (call-leaf v5-rows (ptr-addr a) 1 n alen))
        (bs i64 (call-leaf v5-rows (ptr-addr b) 1 n blen)) (i i64 0))
    (if (or (< ds 0) (< as 0) (< bs 0)) (return -1))
    (if (or (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr a) as) 0)
          (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr b) bs) 0))
      (return -1))
    (if (cpu-has-avx512) (return (call-leaf v5-add-512 n d a b)))
    (while (<= i (- n 8))
      (put-v128-f32! d i (v128-f32x4-add (load-v128-f32 a i) (load-v128-f32 b i)))
      (put-v128-f32! d (+ i 4) (v128-f32x4-add (load-v128-f32 a (+ i 4)) (load-v128-f32 b (+ i 4))))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! d i (f32+ (load-f32 a i) (load-f32 b i)))
      (set! i (+ i 1)))
    (return 0)))

;; d[i] = x[i] / (1 + e^-x[i]) for n elements, sixteen lanes at a time. The exponential is that of v5-exp-512 with one
;; more exponent bit and doubling: k + 127 reaches 255, whose scale is +inf, for x below -127.5 ln2. The clamp of x at
;; -89 then makes the quotient -0 also for -inf.
(def- v5-silu-512 ((n i64) (d (ptr f32 mut)) (x (ptr f32))) -> i64
  (attrs avx512)
  (let* ((i i64 0) (low f32x16 (v512-set1-f32 -89.0)) (lo f32x16 (v512-set1-f32 -88.029694))
         (cl f32x16 (v512-set1-f32 1.44269504)) (magic f32x16 (v512-set1-f32 383.5))
         (field i32x16 (v512-set1-i32 -32768)) (bias f32x16 (v512-set1-f32 383.0))
         (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
         (c5 f32x16 (v512-set1-f32 -0.00836916547)) (c4 f32x16 (v512-set1-f32 -0.0419176295))
         (c3 f32x16 (v512-set1-f32 -0.166665226)) (c2 f32x16 (v512-set1-f32 -0.499989927)) (c1 f32x16 (v512-set1-f32 -1.0))
         (one f32x16 (v512-set1-f32 1.0)))
    (while (< i n)
      (let ((v f32x16 one) (left i64 (- n i)))
        (if (>= left 16) (set! v (v512-loadu-f32 x i)) (set! v (v512-maskz-loadu-f32 (- (shl 1 left) 1) x i)))
        (let* ((v f32x16 (v512-max-f32 low v))
               (z f32x16 (v512-max-f32 lo (v512-sub-f32 (v512-setzero-f32) v)))
               (q i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-fmadd-f32 z cl magic)) field))
               (k f32x16 (v512-sub-f32 (v512-cast-i512->f32 q) bias))
               (r f32x16 (v512-fmadd-f32 k lw (v512-fmadd-f32 k hi z)))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 (v512-fmadd-f32 r c5 c4) r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c1) r c1))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (q i32x16 (v512-add-i32 q q))
               (y f32x16 (v512-div-f32 v (v512-fmadd-f32 p (v512-cast-i512->f32 q) one))))
          (if (>= left 16) (v512-storeu-f32! d i y) (v512-mask-storeu-f32! (- (shl 1 left) 1) d i y))))
      (set! i (+ i 16)))
    (return 0)))

;; v5-silu-512 with v128 vectors. There is no v128 division, so each lane divides on its own.
(def- v1-silu ((n i64) (d (ptr f32 mut)) (x (ptr f32))) -> i64
  (let ((i i64 0))
    (while (<= i (- n 4))
      (let* ((zero v128 (v128-splat-f32 0.0)) (magic v128 (v128-splat-f32 12582912.0)) (one v128 (v128-splat-f32 1.0))
             (v v128 (v128-f32x4-max (v128-splat-f32 -89.0) (load-v128-f32 x i)))
             (z v128 (v128-f32x4-max (v128-splat-f32 -88.029694) (v128-f32x4-sub zero v)))
             (k v128 (v128-f32x4-sub (v128-fma-f32 magic z (v128-splat-f32 1.44269504)) magic))
             (r v128 (v128-fma-f32 z k (v128-splat-f32 -0.693359375)))
             (r v128 (v128-fma-f32 r k (v128-splat-f32 0.000212194440)))
             (p v128 (v128-fma-f32 (v128-splat-f32 0.0419176295) r (v128-splat-f32 0.00836916547)))
             (p v128 (v128-fma-f32 (v128-splat-f32 0.166665226) p r))
             (p v128 (v128-fma-f32 (v128-splat-f32 0.499989927) p r))
             (p v128 (v128-fma-f32 (v128-f32x4-add one r) p (v128-f32x4-mul r r)))
             (b v128 (v128-f32x4-add k (v128-splat-f32 98431.0)))
             (q v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero b) (v128-unpackhi-i16 zero b) 136))
             (y v128 (v128-fma-f32 one p q)))
        (put-f32! d i (f32/ (v128-extract-f32 v 0) (v128-extract-f32 y 0)))
        (put-f32! d (+ i 1) (f32/ (v128-extract-f32 v 1) (v128-extract-f32 y 1)))
        (put-f32! d (+ i 2) (f32/ (v128-extract-f32 v 2) (v128-extract-f32 y 2)))
        (put-f32! d (+ i 3) (f32/ (v128-extract-f32 v 3) (v128-extract-f32 y 3))))
      (set! i (+ i 4)))
    (while (< i n)
      (let ((v f32 (f32-max -89.0 (load-f32 x i))))
        (put-f32! d i (f32/ v (f32+ 1.0 (call-leaf v1-exp1 (f32- 0.0 v))))))
      (set! i (+ i 1)))
    (return 0)))

;; d[i] = x[i] / (1 + e^-x[i]) for n elements. d must not overlap x.
(def v512_silu_f32 ((n i64) (d (ptr f32 mut)) (dlen i64) (x (ptr f32)) (xlen i64)) -> i64
  (let ((ds i64 (call-leaf v5-rows (ptr-addr d) 1 n dlen)) (xs i64 (call-leaf v5-rows (ptr-addr x) 1 n xlen)))
    (if (or (< ds 0) (< xs 0)) (return -1))
    (if (!= (call-leaf v5-overlap (ptr-addr d) ds (ptr-addr x) xs) 0) (return -1))
    (if (cpu-has-avx512) (return (call-leaf v5-silu-512 n d x)))
    (return (call-leaf v1-silu n d x))))

;; Returns 1 if the entry points of this module run their AVX-512 leaves, else 0.
(def v512_active () -> i64 (return (if (cpu-has-avx512) 1 0)))
