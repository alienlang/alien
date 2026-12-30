;;; Freestanding x86-64 batched GEMM and strided f32 data movement. Build with --allow-fp-simd.
;;; Dimensions and strides count elements, not bytes. Callers own live memory through the last element
;;; of each nonempty operand. All pointers must be nonnull, including for empty work; A and B may alias
;;; one another, but output must not overlap either input's enclosing span (including stride gaps).
;;; Kernels return 0 on success or -1 on invalid arguments, without writing on error.
;;;
;;; Scope and caller preconditions:
;;;   - Counts, dimensions, leading dimensions and strides run from 0 through 2^30, trans runs 0..3,
;;;     and panel widths run 0..16. A leading dimension must cover its columns, and a batch stride must
;;;     cover its physical matrix when count > 1. Negative or larger values fail closed before any
;;;     access, as do nonfinite alpha and beta and any enclosing byte span that wraps the address space.
;;;   - The kernels do not read or change MXCSR, so the numerical contract assumes the IEEE-754 default
;;;     the caller supplies: round-to-nearest-even with FTZ and DAZ off. That state is a precondition,
;;;     not something the kernels check at runtime. Under another rounding mode, or with subnormals
;;;     flushed, GEMM results may differ; the transpose and panel moves use no FP arithmetic and keep
;;;     every bit in any mode.
;;;   - alpha = 0 (either zero) never loads A or B, and beta = 0 never loads the old C, so poisoned or
;;;     unmapped inputs are safe in the first case and uninitialized C is safe in the second. The wide
;;;     path accumulates with FMA in a layout-dependent order while the scalar path rounds each product,
;;;     so dispatch may change results: normally only the last bits, but under cancellation or intermediate
;;;     overflow the difference can be large, or one path can be finite and the other not; masked-out lanes
;;;     are zeroed on both operands and raise no
;;;     FP exception of their own.

;; Test unsigned half-open byte ranges: -1 for wrap, 1 for intersection, 0 for disjoint or empty. The
;; wrap test runs before either end is formed, and it also rejects a span ending exactly at 2^64.
(def v512_bmm_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (bit-not a)) (u> bn (bit-not b))) (return -1))
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Report whether the guarded SIMD path is available, respecting the Linux environment override.
(def v512_bmm_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Return the occupied span in bytes or -1. The dimension limit keeps the byte count at most 2^62.
(def- matrix-bytes ((rows i64) (cols i64) (ld i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (< ld cols) (> ld 1073741824)) (return -1))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (return (shl (+ (* (- rows 1) ld) cols) 2)))

;; Add the gaps between matrices; the capped strides and batch count bound this sum by 2^63 - 4.
(def- batch-bytes ((rows i64) (cols i64) (ld i64) (count i64) (stride i64)) -> i64
  (let ((size i64 (call-leaf matrix-bytes rows cols ld)))
    (if (or (< size 0) (u> stride 1073741824) (and (> count 1) (< stride (shr size 2)))) (return -1))
    (if (or (= count 0) (= size 0)) (return 0))
    (return (+ size (shl (* (- count 1) stride) 2)))))

;; Apply beta with no A or B accesses. Treat both signed zeros as zero and do not read C in that case.
(def- scale-matrix ((m i64) (n i64) (c (ptr f32 mut)) (co i64) (ldc i64) (beta f32) (clear i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let ((j i64 (+ co (* i ldc))) (end i64 (+ (+ co (* i ldc)) n)))
        (while (< j end)
          (if (= clear 1)
            (put-f32! c j 0.0)
            (put-f32! c j (f32* beta (load-f32 c j))))
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Compute one batch without AVX-512, with uniform strides for all four combinations of op(A) and op(B).
(def- bmm-scalar ((m i64) (n i64) (k i64) (ta i64) (tb i64) (a (ptr f32)) (ao i64) (lda i64)
                  (b (ptr f32)) (bo i64) (ldb i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                  (clear i64) (alpha f32) (beta f32)) -> i64
  (let ((i i64 0) (ak i64 (if (= ta 0) 1 lda)) (bk i64 (if (= tb 0) ldb 1)))
    (while (< i m)
      (let ((j i64 0) (ar i64 (+ ao (* i (if (= ta 0) lda 1)))) (cr i64 (+ co (* i ldc))))
        (while (< j n)
          (let ((p i64 0) (ap i64 ar) (bp i64 (+ bo (* j (if (= tb 0) 1 ldb)))) (s f32 0.0))
            (while (< p k)
              (set! s (f32+ s (f32* (load-f32 a ap) (load-f32 b bp))))
              (set! ap (+ ap ak))
              (set! bp (+ bp bk))
              (set! p (+ p 1)))
            (set! s (f32* alpha s))
            (if (= clear 0) (set! s (f32+ s (f32* beta (load-f32 c (+ cr j))))))
            (put-f32! c (+ cr j) s))
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Accumulate a 4x16 outer-product tile. Short row tiles duplicate A's first row. On column
;; fringes both inputs are zeroed before FMA: masking B alone would still evaluate inf * 0.
;; Only the beta=0 path may use C for unscaled intermediate sums (phase bit 0 reloads a prior
;; block, bit 1 finalizes). Otherwise a single pass leaves the original C available for beta.
(def- bmm-tile ((mr i64) (mask i64) (k i64) (ar i64) (ak i64) (a (ptr u32)) (ao i64)
                (b (ptr f32)) (bo i64) (ldb i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                (phase i64) (alpha-bits i64) (beta-bits i64)) -> i64
  (attrs avx512)
  (let ((s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32))
        (s2 f32x16 (v512-setzero-f32)) (s3 f32x16 (v512-setzero-f32))
        (ar1 i64 (if (> mr 1) ar 0)) (ar2 i64 (if (> mr 2) (* ar 2) 0))
        (ar3 i64 (if (> mr 3) (* ar 3) 0)) (p i64 0) (ap i64 ao) (bp i64 bo))
    (if (!= (bit-and phase 1) 0)
      (progn
        (set! s0 (v512-maskz-loadu-f32 mask c co))
        (set! s1 (if (> mr 1) (v512-maskz-loadu-f32 mask c (+ co ldc)) s0))
        (set! s2 (if (> mr 2) (v512-maskz-loadu-f32 mask c (+ co (* ldc 2))) s0))
        (set! s3 (if (> mr 3) (v512-maskz-loadu-f32 mask c (+ co (* ldc 3))) s0))))
    (while (< p k)
      (let ((v f32x16 (v512-setzero-f32))
            (a0 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 a ap))))
            (a1 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 a (+ ap ar1)))))
            (a2 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 a (+ ap ar2)))))
            (a3 f32x16 (v512-cast-i512->f32 (v512-set1-i32 (load-u32 a (+ ap ar3))))))
        (set! v (if (= mask 65535) (v512-loadu-f32 b bp) (v512-maskz-loadu-f32 mask b bp)))
        (if (!= mask 65535)
          (progn
            (set! a0 (v512-maskz-mov-f32 mask a0))
            (set! a1 (v512-maskz-mov-f32 mask a1))
            (set! a2 (v512-maskz-mov-f32 mask a2))
            (set! a3 (v512-maskz-mov-f32 mask a3))))
        (set! s0 (v512-fmadd-f32 a0 v s0))
        (set! s1 (v512-fmadd-f32 a1 v s1))
        (set! s2 (v512-fmadd-f32 a2 v s2))
        (set! s3 (v512-fmadd-f32 a3 v s3)))
      (set! ap (+ ap ak))
      (set! bp (+ bp ldb))
      (set! p (+ p 1)))
    (let ((i i64 0) (cp i64 co) (va f32x16 (v512-cast-i512->f32 (v512-set1-i32 alpha-bits)))
          (vb f32x16 (v512-cast-i512->f32 (v512-set1-i32 beta-bits))))
      (while (< i mr)
        (if (!= (bit-and phase 2) 0)
          (progn
            (set! s0 (v512-mul-f32 va s0))
            (if (!= (bit-and beta-bits 0x7fffffff) 0)
              (set! s0 (v512-add-f32 s0 (v512-mul-f32 vb (v512-maskz-loadu-f32 mask c cp)))))))
        (v512-mask-storeu-f32! mask c cp s0)
        (set! s0 s1)
        (set! s1 s2)
        (set! s2 s3)
        (set! cp (+ cp ldc))
        (set! i (+ i 1)))))
  (return 0))

;; Reuse B across up to 64 rows before moving to the next column tile. When beta is zero,
;; block depth as well: a 192x16 strip holds 12 KiB of B data rather than walking the entire
;; leading stride for each group of four rows. Store unscaled f32 partial sums, preserving
;; per-element FMA order across blocks.
(def- bmm-nt ((m i64) (n i64) (k i64) (ta i64) (a (ptr u32)) (ao i64) (lda i64)
              (b (ptr f32)) (bo i64) (ldb i64) (c (ptr f32 mut)) (co i64) (ldc i64)
              (alpha-bits i64) (beta-bits i64)) -> i64
  (attrs avx512)
  (let ((ic i64 0) (ar i64 (if (= ta 0) lda 1)) (ak i64 (if (= ta 0) 1 lda))
        (depth i64 (if (and (>= m 4) (> k 192) (= (bit-and beta-bits 0x7fffffff) 0)) 192 k)))
    (while (< ic m)
      (let ((mc i64 (if (< (- m ic) 64) (- m ic) 64)) (j i64 0))
        (while (< j n)
          (let* ((nr i64 (if (< (- n j) 16) (- n j) 16)) (mask i64 (- (shl 1 nr) 1)) (p i64 0))
            (while (< p k)
              (let* ((kc i64 (if (< (- k p) depth) (- k p) depth)) (i i64 0)
                     (phase i64 (+ (if (= p 0) 0 1) (if (= (+ p kc) k) 2 0)))
                     (bp i64 (+ (+ bo (* p ldb)) j)))
                (while (< i mc)
                  (let ((r i64 (+ ic i)) (mr i64 (if (< (- mc i) 4) (- mc i) 4)))
                    (call-leaf bmm-tile mr mask kc ar ak a (+ (+ ao (* r ar)) (* p ak)) b bp ldb
                               c (+ (+ co (* r ldc)) j) ldc phase alpha-bits beta-bits))
                  (set! i (+ i 4))))
              (set! p (+ p depth))))
          (set! j (+ j 16))))
      (set! ic (+ ic 64))))
  (return 0))

;; For transposed B, SIMD runs along K. Reuse each A vector for four dot products, especially
;; when transposed A needs a stack gather. The gather is a byte buffer, so lane l lives at byte
;; offset 4*l rather than at element index l, and masked K lanes load as zero on both operands.
;; Short column tiles reuse the first B row for inactive results; each reduced sum is scaled
;; by alpha, beta times the old C is added if beta is nonzero, and the result is stored once.
(def- bmm-tb-panel ((m i64) (n i64) (k i64) (ta i64) (a (ptr f32)) (ao i64) (lda i64)
                    (b (ptr f32)) (bo i64) (ldb i64) (c (ptr f32 mut)) (co i64) (ldc i64)
                    (clear i64) (alpha f32) (beta f32)) -> i64
  (attrs avx512)
  (local-buf gather 64)
  (let ((i i64 0))
    (while (< i m)
      (let ((j i64 0) (ap i64 (+ ao (* i (if (= ta 0) lda 1)))) (cp i64 (+ co (* i ldc))))
        (while (< j n)
          (let* ((nc i64 (if (>= (- n j) 4) 4 (- n j))) (bp i64 (+ bo (* j ldb)))
                 (b1 i64 (if (> nc 1) ldb 0)) (b2 i64 (if (> nc 2) (* ldb 2) 0))
                 (b3 i64 (if (> nc 3) (* ldb 3) 0)) (p i64 0)
                 (acc f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32))
                 (s2 f32x16 (v512-setzero-f32)) (s3 f32x16 (v512-setzero-f32)))
            (while (< p k)
              (let* ((nr i64 (if (>= (- k p) 16) 16 (- k p))) (mask i64 (- (shl 1 nr) 1))
                     (v f32x16 (v512-setzero-f32)))
                (if (= ta 0)
                  (set! v (v512-maskz-loadu-f32 mask a (+ ap p)))
                  (progn
                    (let ((l i64 0))
                      (while (< l nr)
                        (put-u32! gather (shl l 2) (f32->bits (load-f32 a (+ ap (* (+ p l) lda)))))
                        (set! l (+ l 1))))
                    (set! v (v512-maskz-loadu-f32 mask gather 0))))
                (set! acc (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask b (+ bp p)) acc))
                (set! s1 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask b (+ (+ bp p) b1)) s1))
                (set! s2 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask b (+ (+ bp p) b2)) s2))
                (set! s3 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask b (+ (+ bp p) b3)) s3)))
              (set! p (+ p 16)))
            (let ((d i64 (+ cp j)) (end i64 (+ (+ cp j) nc)))
              (while (< d end)
                (let ((s f32 (f32* alpha (v512-reduce-add-f32 acc))))
                  (if (= clear 0) (set! s (f32+ s (f32* beta (load-f32 c d)))))
                  (put-f32! c d s))
                (set! acc s1)
                (set! s1 s2)
                (set! s2 s3)
                (set! d (+ d 1)))))
          (set! j (+ j 4))))
      (set! i (+ i 1))))
  (return 0))

;; Keep a narrow panel of B hot across a row slab without changing the K-lane reduction.
(def- bmm-tb ((m i64) (n i64) (k i64) (ta i64) (a (ptr f32)) (ao i64) (lda i64)
              (b (ptr f32)) (bo i64) (ldb i64) (c (ptr f32 mut)) (co i64) (ldc i64)
              (clear i64) (alpha f32) (beta f32)) -> i64
  (attrs avx512)
  (let ((i i64 0) (ar i64 (if (= ta 0) lda 1)))
    (while (< i m)
      (let ((mr i64 (if (< (- m i) 64) (- m i) 64)) (j i64 0))
        (while (< j n)
          (call-leaf bmm-tb-panel mr (if (< (- n j) 16) (- n j) 16) k ta a (+ ao (* i ar)) lda
                     b (+ bo (* j ldb)) ldb c (+ (+ co (* i ldc)) j) ldc clear alpha beta)
          (set! j (+ j 16))))
      (set! i (+ i 64))))
  (return 0))

;; Reinterpret validated f32 storage for a GPR load and integer vector broadcast in the outer product.
(def- u32-view ((addr i64)) -> (values (ptr u32) i64)
  (return (values addr 0)))

;; Row-major C[batch,M,N] = alpha * op(A) * op(B) + beta * C. trans bit 0 transposes A, bit 1 transposes B.
;; Batch strides cover the physical matrix if count > 1; otherwise only their range is checked.
(def v512_bmm_f32 ((count i64) (m i64) (n i64) (k i64) (trans i64)
                  (a (ptr f32)) (lda i64) (sa i64) (b (ptr f32)) (ldb i64) (sb i64)
                  (c (ptr f32 mut)) (ldc i64) (sc i64) (alpha f32) (beta f32)) -> i64
  (let ((ab i64 (f32->bits alpha)) (bb i64 (f32->bits beta)) (ta i64 (bit-and trans 1)) (tb i64 (shr trans 1)))
    (if (or (ptr-null? a) (ptr-null? b) (ptr-null? c) (u> count 1073741824) (u> trans 3)
            (= (bit-and ab 0x7f800000) 0x7f800000) (= (bit-and bb 0x7f800000) 0x7f800000))
      (return -1))
    (let ((an i64 (call-leaf batch-bytes (if (= ta 0) m k) (if (= ta 0) k m) lda count sa))
          (bn i64 (call-leaf batch-bytes (if (= tb 0) k n) (if (= tb 0) n k) ldb count sb))
          (cn i64 (call-leaf batch-bytes m n ldc count sc)))
      (if (or (< an 0) (< bn 0) (< cn 0)
              (!= (call-leaf v512_bmm_check_overlap (ptr-addr a) an (ptr-addr c) cn) 0)
              (!= (call-leaf v512_bmm_check_overlap (ptr-addr b) bn (ptr-addr c) cn) 0))
        (return -1)))
    (if (or (= count 0) (= m 0) (= n 0)) (return 0))
    (let ((q i64 0) (clear i64 (if (= (bit-and bb 0x7fffffff) 0) 1 0)))
      (if (or (= k 0) (= (bit-and ab 0x7fffffff) 0))
        (progn
          (if (= bb 0x3f800000) (return 0))
          (while (< q count)
            (call-leaf scale-matrix m n c (* q sc) ldc beta clear)
            (set! q (+ q 1))))
        (while (< q count)
          (if (cpu-has-avx512)
            (if (= tb 0)
              (let-mv ((ai (ptr u32)) (unused i64)) (call-leaf u32-view (ptr-addr a))
                (call-leaf bmm-nt m n k ta ai (* q sa) lda b (* q sb) ldb c (* q sc) ldc ab bb))
              (call-leaf bmm-tb m n k ta a (* q sa) lda b (* q sb) ldb c (* q sc) ldc clear alpha beta))
            (call-leaf bmm-scalar m n k ta tb a (* q sa) lda b (* q sb) ldb c (* q sc) ldc clear alpha beta))
          (set! q (+ q 1))))))
  (return 0))

;; Transpose one tile. Four-row groups use register unpacks (no FP arithmetic); scalar fringe
;; copies use only moves. The v512 surface has no cross-lane shuffle, so the same subtiles run on SSE2.
(def- transpose-tile ((r i64) (n i64) (src (ptr f32)) (so i64) (lds i64)
                      (dst (ptr f32 mut)) (doff i64) (ldd i64)) -> i64
  (let ((i i64 0))
    (while (< i r)
      (let ((j i64 0) (si i64 (+ so (* i lds))))
        (if (<= (+ i 4) r)
          (progn
            (while (<= (+ j 4) n)
              (let* ((p i64 (+ si j)) (q i64 (+ doff (+ (* j ldd) i)))
                     (a f32x4 (load-v128-f32 src p)) (b f32x4 (load-v128-f32 src (+ p lds)))
                     (c f32x4 (load-v128-f32 src (+ p (* 2 lds)))) (d f32x4 (load-v128-f32 src (+ p (* 3 lds))))
                     (ab0 f32x4 (v128-unpacklo-f32 a b)) (ab1 f32x4 (v128-unpackhi-f32 a b))
                     (cd0 f32x4 (v128-unpacklo-f32 c d)) (cd1 f32x4 (v128-unpackhi-f32 c d)))
                (put-v128-f32! dst q (v128-unpacklo-f64 ab0 cd0))
                (put-v128-f32! dst (+ q ldd) (v128-unpackhi-f64 ab0 cd0))
                (put-v128-f32! dst (+ q (* 2 ldd)) (v128-unpacklo-f64 ab1 cd1))
                (put-v128-f32! dst (+ q (* 3 ldd)) (v128-unpackhi-f64 ab1 cd1)))
              (set! j (+ j 4)))
            (while (< j n)
              (let ((p i64 (+ si j)) (q i64 (+ doff (+ (* j ldd) i))))
                (put-f32! dst q (load-f32 src p))
                (put-f32! dst (+ q 1) (load-f32 src (+ p lds)))
                (put-f32! dst (+ q 2) (load-f32 src (+ p (* 2 lds))))
                (put-f32! dst (+ q 3) (load-f32 src (+ p (* 3 lds)))))
              (set! j (+ j 1)))
            (set! i (+ i 4)))
          (progn
            (while (< j n)
              (put-f32! dst (+ doff (+ (* j ldd) i)) (load-f32 src (+ si j)))
              (set! j (+ j 1)))
            (set! i (+ i 1)))))))
  (return 0))

;; Transpose a strided matrix out of place in 16x16 cache tiles, preserving every f32 bit.
(def v512_transpose_2d_f32 ((rows i64) (cols i64) (src (ptr f32)) (lds i64) (dst (ptr f32 mut)) (ldd i64)) -> i64
  (let ((sn i64 (call-leaf matrix-bytes rows cols lds)) (dn i64 (call-leaf matrix-bytes cols rows ldd)))
    (if (or (ptr-null? src) (ptr-null? dst) (< sn 0) (< dn 0)
            (!= (call-leaf v512_bmm_check_overlap (ptr-addr src) sn (ptr-addr dst) dn) 0))
      (return -1)))
  (if (or (= rows 0) (= cols 0)) (return 0))
  (let ((i i64 0))
    (while (< i rows)
      (let ((j i64 0) (r i64 (if (>= (- rows i) 16) 16 (- rows i))))
        (while (< j cols)
          (call-leaf transpose-tile r (if (>= (- cols j) 16) 16 (- cols j)) src (+ (* i lds) j) lds
                     dst (+ (* j ldd) i) ldd)
          (set! j (+ j 16))))
      (set! i (+ i 16))))
  (return 0))

;; Wide path: gather strided rows to packed rows or scatter a packed panel to strided rows.
(def- panel-wide ((rows i64) (cols i64) (src (ptr f32)) (lds i64) (dst (ptr f32 mut)) (ldd i64)
                  (pack i64)) -> i64
  (attrs avx512)
  (let ((i i64 0) (mask i64 (- (shl 1 cols) 1)) (s i64 0) (d i64 0))
    (while (< i rows)
      (if (= pack 1)
        (v512-storeu-f32! dst d (v512-maskz-loadu-f32 mask src s))
        (v512-mask-storeu-f32! mask dst d (v512-loadu-f32 src s)))
      (set! s (+ s lds))
      (set! d (+ d ldd))
      (set! i (+ i 1))))
  (return 0))

;; Validate before either dispatch. Scalar fallback preserves bits and only zero-fills the packed output.
(def- panel-copy ((rows i64) (cols i64) (src (ptr f32)) (lds i64) (dst (ptr f32 mut)) (ldd i64)
                  (pack i64)) -> i64
  (let* ((sw i64 (if (= pack 1) cols 16)) (dw i64 (if (= pack 1) 16 cols))
         (sn i64 (call-leaf matrix-bytes rows sw lds)) (dn i64 (call-leaf matrix-bytes rows dw ldd)))
    (if (or (ptr-null? src) (ptr-null? dst) (u> cols 16) (< sn 0) (< dn 0)
            (!= (call-leaf v512_bmm_check_overlap (ptr-addr src) (if (= cols 0) 0 sn)
                       (ptr-addr dst) (if (= cols 0) 0 dn)) 0))
      (return -1))
    (if (or (= rows 0) (= cols 0)) (return 0))
    (if (cpu-has-avx512) (return (call-leaf panel-wide rows cols src lds dst ldd pack)))
    (let ((i i64 0))
      (while (< i rows)
        (let ((j i64 0) (s i64 (* i lds)) (d i64 (* i ldd)))
          (while (< j cols)
            (put-f32! dst (+ d j) (load-f32 src (+ s j)))
            (set! j (+ j 1)))
          (while (< j dw)
            (put-f32! dst (+ d j) 0.0)
            (set! j (+ j 1))))
        (set! i (+ i 1)))))
  (return 0))

;; Pack cols (1..16) from each source row and zero-fill to width 16. Zero rows or columns do nothing.
(def v512_pack_row_panel_f32 ((rows i64) (cols i64) (src (ptr f32)) (lds i64) (dst (ptr f32 mut))) -> i64
  (return (call-leaf panel-copy rows cols src lds dst 16 1)))

;; Scatter the first cols of each packed row, leaving all destination padding untouched.
(def v512_unpack_row_panel_f32 ((rows i64) (cols i64) (src (ptr f32)) (dst (ptr f32 mut)) (ldd i64)) -> i64
  (return (call-leaf panel-copy rows cols src 16 dst ldd 0)))
