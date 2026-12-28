;;; ext/ml/rt_aln/cpu/simd_wide_f32.als -- Packed F32 SIMD kernels of the Pure-Alien CPU runtime
;;;
;;; Freestanding Typed Alien-S: no allocation, no libc and no undefined symbols. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd_wide_f32.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_wide_f32.o
;;; or --target aarch64-linux. Elements stay in f32 lanes; only per-row totals and scale factors use f64.
;;;
;;; Vector width: v128 is the widest vector Typed Alien-S has, so the kernels run four f32 lanes (SSE2 on x86-64, NEON
;;; on AArch64). The register tile is 4 x 8. Its eight accumulators, two B vectors, one A vector and a temporary fit the
;;; sixteen XMM registers; a 4 x 16 or 6 x 16 tile needs at least sixteen accumulators and would spill. v128-fma-f32 is
;;; FMLA on AArch64 but MULPS then ADDPS on x86-64, so the last bits can differ between the two.
;;;
;;; Calling convention:
;;;   - A slice is (base address, length). f32 slices count elements; BF16 inputs are byte slices of little-endian u16.
;;;   - A kernel checks every argument first, even when a dimension is 0. It returns -1 before any write if a dimension
;;;     or length is negative, a dimension or stride is above 2^30, or an operand does not fit its slice. It returns 0
;;;     on success. Empty work returns 0 and writes nothing.
;;;   - dst may equal a or b in add and x in the row kernels and SiLU, but must not partly overlap them. swf32_rmsnorm
;;;     returns -1 if dst overlaps w, because row 0 would change the weights of row 1. The one exception is a single row
;;;     with dst equal to w.
;;;   - In GEMM, c and ws must not overlap each other or an input.

;; ---- GEMM: cache blocking and workspace ----

;; Blocks are 256 deep, 96 rows high and 2,048 columns wide. A 256-step A micropanel (16 KiB, each element repeated four
;; times) and B micropanel (8 KiB) share a 32 KiB L1 cache; a packed A block takes 384 KiB of L2. Counts are clamped in
;; place, not by a helper leaf, because loop check hoisting does not trust call results.

;; Returns the f32 elements of workspace that swf32_gemm and swf32_gemm_bf16 need: 0 for empty work, or -1 if a
;; dimension is negative or above 2^30.
(def swf32_gemm_ws_len ((m i64) (n i64) (k i64)) -> i64
  (if (or (< m 0) (< n 0) (< k 0) (> m 1073741824) (> n 1073741824) (> k 1073741824))
    (return -1))
  (if (or (= m 0) (= n 0) (= k 0)) (return 0))
  (let* ((kc i64 (if (< k 256) k 256))
         (mp i64 (bit-and (+ (if (< m 96) m 96) 3) -4))
         (np i64 (bit-and (+ (if (< n 2048) n 2048) 7) -8)))
    (return (+ (* (* mp kc) 4) (* np kc)))))

;; Returns 1 if r, c, ld and len are valid and an r x c row-major operand with leading dimension ld fits in len
;; elements. Every factor is at most 2^30, so spans stay below 2^61 elements and neither they nor their byte offsets
;; can wrap.
(def- swf32-fits ((r i64) (c i64) (ld i64) (len i64)) -> i64
  (if (or (< r 0) (< c 0) (< len 0) (< ld c) (> ld 1073741824) (> r 1073741824))
    (return 0))
  (if (or (= r 0) (= c 0)) (return 1))
  (return (if (<= (+ (* (- r 1) ld) c) len) 1 0)))

;; ---- GEMM: packing ----

;; Packs rows [0, 4) of an A micropanel: element (i, p) fills the four lanes of vector 4 * p + i. Rows at or past mr are
;; zero.
(def- swf32-pack-a4 ((d (slice f32 mut)) (dp i64) (a (slice f32)) (ap i64) (lda i64) (mr i64) (kc i64)) -> i64
  (let ((i i64 0))
    (while (< i 4)
      (let* ((p i64 0) (s i64 (+ ap (* i lda))) (o i64 (+ dp (* i 4))))
        (if (< i mr)
          (while (<= p (- kc 4))
            (let ((v v128 (load-v128-f32 a s)))
              (put-v128-f32! d o (v128-dup-lane-f32 v 0))
              (put-v128-f32! d (+ o 16) (v128-dup-lane-f32 v 1))
              (put-v128-f32! d (+ o 32) (v128-dup-lane-f32 v 2))
              (put-v128-f32! d (+ o 48) (v128-dup-lane-f32 v 3)))
            (set! s (+ s 4))
            (set! o (+ o 64))
            (set! p (+ p 4))))
        (while (< p kc)
          (let ((v f32 0.0))
            (if (< i mr) (set! v (load-f32 a s)))
            (put-v128-f32! d o (v128-splat-f32 v)))
          (set! s (+ s 1))
          (set! o (+ o 16))
          (set! p (+ p 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Packs an eight-column B micropanel: row p fills elements [8 * p, 8 * p + 8). Columns at or past nr are zero.
(def- swf32-pack-b8 ((d (slice f32 mut)) (dp i64) (b (slice f32)) (bp i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (let ((p i64 0) (s i64 bp) (o i64 dp))
    (while (< p kc)
      (if (= nr 8)
        (progn
          (put-v128-f32! d o (load-v128-f32 b s))
          (put-v128-f32! d (+ o 4) (load-v128-f32 b (+ s 4))))
        (let ((j i64 0))
          (while (< j 8)
            (let ((v f32 0.0))
              (if (< j nr) (set! v (load-f32 b (+ s j))))
              (put-f32! d (+ o j) v))
            (set! j (+ j 1)))))
      (set! s (+ s ldb))
      (set! o (+ o 8))
      (set! p (+ p 1)))
    (return 0)))

;; BF16 form of swf32-pack-a4. A BF16 value is the top half of its f32, so the conversion is exact.
(def- swf32-pack-a4-bf16 ((d (slice f32 mut)) (dp i64) (a (slice u8)) (ap i64) (lda i64) (mr i64) (kc i64)) -> i64
  (let ((i i64 0))
    (while (< i 4)
      (let* ((p i64 0) (s i64 (* 2 (+ ap (* i lda)))) (o i64 (+ dp (* i 4))))
        (if (< i mr)
          (while (<= p (- kc 4))
            (let ((v v128 (v128-bf16x4->f32x4 (v128-splat-i64 (load-u64 a s)))))
              (put-v128-f32! d o (v128-dup-lane-f32 v 0))
              (put-v128-f32! d (+ o 16) (v128-dup-lane-f32 v 1))
              (put-v128-f32! d (+ o 32) (v128-dup-lane-f32 v 2))
              (put-v128-f32! d (+ o 48) (v128-dup-lane-f32 v 3)))
            (set! s (+ s 8))
            (set! o (+ o 64))
            (set! p (+ p 4))))
        (while (< p kc)
          (let ((v f32 0.0))
            (if (< i mr) (set! v (bits->f32 (shl (load-u16 a s) 16))))
            (put-v128-f32! d o (v128-splat-f32 v)))
          (set! s (+ s 2))
          (set! o (+ o 16))
          (set! p (+ p 1))))
      (set! i (+ i 1)))
    (return 0)))

;; BF16 form of swf32-pack-b8.
(def- swf32-pack-b8-bf16 ((d (slice f32 mut)) (dp i64) (b (slice u8)) (bp i64) (ldb i64) (nr i64) (kc i64)) -> i64
  (let ((p i64 0) (s i64 (* 2 bp)) (o i64 dp))
    (while (< p kc)
      (if (= nr 8)
        (progn
          (put-v128-f32! d o (v128-bf16x4->f32x4 (v128-splat-i64 (load-u64 b s))))
          (put-v128-f32! d (+ o 4) (v128-bf16x4->f32x4 (v128-splat-i64 (load-u64 b (+ s 8))))))
        (let ((j i64 0))
          (while (< j 8)
            (let ((v f32 0.0))
              (if (< j nr) (set! v (bits->f32 (shl (load-u16 b (+ s (* 2 j))) 16))))
              (put-f32! d (+ o j) v))
            (set! j (+ j 1)))))
      (set! s (+ s (* 2 ldb)))
      (set! o (+ o 8))
      (set! p (+ p 1)))
    (return 0)))

;; ---- GEMM: register tile and macrokernel ----

;; Adds alpha * (A micropanel at ap * B micropanel at bp) over kc steps to the mr x nr corner of the 4 x 8 tile of c at
;; co. The packed A vectors are already broadcast, so the depth loop has no shuffles. The store loop writes the first
;; accumulator row and then moves the others up, so partial tiles need no scratch memory.
(def- swf32-tile-4x8 ((kc i64) (a (slice f32)) (ap i64) (b (slice f32)) (bp i64) (c (slice f32 mut)) (co i64) (ldc i64)
                      (mr i64) (nr i64) (alpha f32)) -> i64
  (let* ((c00 v128 (v128-splat-f32 0.0)) (c01 v128 (v128-splat-f32 0.0))
         (c10 v128 (v128-splat-f32 0.0)) (c11 v128 (v128-splat-f32 0.0))
         (c20 v128 (v128-splat-f32 0.0)) (c21 v128 (v128-splat-f32 0.0))
         (c30 v128 (v128-splat-f32 0.0)) (c31 v128 (v128-splat-f32 0.0))
         (p i64 0))
    (while (< p kc)
      (let* ((i i64 (+ ap (* p 16))) (j i64 (+ bp (* p 8)))
             (b0 v128 (load-v128-f32 b j)) (b1 v128 (load-v128-f32 b (+ j 4))))
        (let ((r v128 (load-v128-f32 a i)))
          (set! c00 (v128-fma-f32 c00 r b0))
          (set! c01 (v128-fma-f32 c01 r b1)))
        (let ((r v128 (load-v128-f32 a (+ i 4))))
          (set! c10 (v128-fma-f32 c10 r b0))
          (set! c11 (v128-fma-f32 c11 r b1)))
        (let ((r v128 (load-v128-f32 a (+ i 8))))
          (set! c20 (v128-fma-f32 c20 r b0))
          (set! c21 (v128-fma-f32 c21 r b1)))
        (let ((r v128 (load-v128-f32 a (+ i 12))))
          (set! c30 (v128-fma-f32 c30 r b0))
          (set! c31 (v128-fma-f32 c31 r b1))))
      (set! p (+ p 1)))
    (let ((s v128 (v128-splat-f32 alpha)) (r i64 0) (o i64 co))
      (while (< r mr)
        (if (= nr 8)
          (progn
            (put-v128-f32! c o (v128-fma-f32 (load-v128-f32 c o) c00 s))
            (put-v128-f32! c (+ o 4) (v128-fma-f32 (load-v128-f32 c (+ o 4)) c01 s)))
          (let ((v v128 c00) (j i64 0))
            (if (>= nr 4)
              (progn
                (put-v128-f32! c o (v128-fma-f32 (load-v128-f32 c o) c00 s))
                (set! v c01)
                (set! j 4)))
            (while (< j nr)
              (put-f32! c (+ o j) (f32+ (load-f32 c (+ o j)) (f32* (v128-extract-f32 v 0) alpha)))
              (set! v (v128-shuffle-f32 v v 57))
              (set! j (+ j 1)))))
        (set! c00 c10)
        (set! c01 c11)
        (set! c10 c20)
        (set! c11 c21)
        (set! c20 c30)
        (set! c21 c31)
        (set! o (+ o ldc))
        (set! r (+ r 1)))
      (return 0))))

;; Adds the product of one packed block to c at co. ws holds packed B at 0 and packed A at ap.
(def- swf32-macro ((mc i64) (nc i64) (kc i64) (ws (slice f32)) (ap i64) (c (slice f32 mut)) (co i64) (ldc i64)
                   (alpha f32)) -> i64
  (let ((j i64 0))
    (while (< j nc)
      (let ((nr i64 (if (< 8 (- nc j)) 8 (- nc j))) (i i64 0))
        (while (< i mc)
          (call-leaf swf32-tile-4x8 kc ws (+ ap (* (* i kc) 4)) ws (* j kc) c (+ co (+ (* i ldc) j)) ldc
                     (if (< 4 (- mc i)) 4 (- mc i)) nr alpha)
          (set! i (+ i 4))))
      (set! j (+ j 8)))
    (return 0)))

;; x[i] = x[i] * r for n elements from o.
(def- swf32-scale-in ((x (slice f32 mut)) (o i64) (n i64) (r f32)) -> i64
  (let ((vr v128 (v128-splat-f32 r)) (i i64 o) (e i64 (+ o n)))
    (while (<= i (- e 16))
      (put-v128-f32! x i (v128-f32x4-mul (load-v128-f32 x i) vr))
      (put-v128-f32! x (+ i 4) (v128-f32x4-mul (load-v128-f32 x (+ i 4)) vr))
      (put-v128-f32! x (+ i 8) (v128-f32x4-mul (load-v128-f32 x (+ i 8)) vr))
      (put-v128-f32! x (+ i 12) (v128-f32x4-mul (load-v128-f32 x (+ i 12)) vr))
      (set! i (+ i 16)))
    (while (< i e)
      (put-f32! x i (f32* (load-f32 x i) r))
      (set! i (+ i 1)))
    (return 0)))

;; Applies c = beta * c to an m x n matrix. beta = 0 stores zeros without reading c; beta = 1 writes nothing.
(def- swf32-scale-c ((c (slice f32 mut)) (ldc i64) (m i64) (n i64) (beta f32)) -> i64
  (if (= (f32-eq beta 1.0) 1) (return 0))
  (let ((clear i64 (f32-eq beta 0.0)) (i i64 0))
    (while (< i m)
      (if (= clear 1)
        (let* ((j i64 (* i ldc)) (e i64 (+ j n)))
          (while (<= j (- e 4))
            (put-v128-f32! c j (v128-splat-f32 0.0))
            (set! j (+ j 4)))
          (while (< j e)
            (put-f32! c j 0.0)
            (set! j (+ j 1))))
        (call-leaf swf32-scale-in c (* i ldc) n beta))
      (set! i (+ i 1)))
    (return 0)))

;; ---- GEMM: entry points ----

;; Row-major C = alpha * A * B + beta * C in f32, with A m x k, B k x n and leading dimensions in elements. ws needs
;; swf32_gemm_ws_len elements. Callers can split the rows or columns of C across threads, one workspace each.
(def swf32_gemm ((m i64) (n i64) (k i64) (alpha f32) (a (slice f32)) (lda i64) (b (slice f32)) (ldb i64) (beta f32)
                 (c (slice f32 mut)) (ldc i64) (ws (slice f32 mut))) -> i64
  (let ((need i64 (call-leaf swf32_gemm_ws_len m n k)))
    (if (or (< need 0)
          (= (call-leaf swf32-fits m n ldc (len c)) 0)
          (= (call-leaf swf32-fits m k lda (len a)) 0)
          (= (call-leaf swf32-fits k n ldb (len b)) 0)
          (< (len ws) need))
      (return -1))
    (if (or (= m 0) (= n 0)) (return 0))
    (call-leaf swf32-scale-c c ldc m n beta)
    (if (or (= k 0) (= (f32-eq alpha 0.0) 1)) (return 0))
    (let* ((jc i64 0) (ap i64 (* (bit-and (+ (if (< n 2048) n 2048) 7) -8) (if (< k 256) k 256))))
      (while (< jc n)
        (let ((nc i64 (if (< (- n jc) 2048) (- n jc) 2048)) (pc i64 0))
          (while (< pc k)
            (let ((kc i64 (if (< (- k pc) 256) (- k pc) 256)) (j i64 0) (ic i64 0))
              (while (< j nc)
                (call-leaf swf32-pack-b8 ws (* j kc) b (+ (* pc ldb) (+ jc j)) ldb (if (< (- nc j) 8) (- nc j) 8) kc)
                (set! j (+ j 8)))
              (while (< ic m)
                (let ((mc i64 (if (< (- m ic) 96) (- m ic) 96)) (i i64 0))
                  (while (< i mc)
                    (call-leaf swf32-pack-a4 ws (+ ap (* (* i kc) 4)) a (+ (* (+ ic i) lda) pc) lda
                               (if (< (- mc i) 4) (- mc i) 4) kc)
                    (set! i (+ i 4)))
                  (call-leaf swf32-macro mc nc kc ws ap c (+ (* ic ldc) jc) ldc alpha))
                (set! ic (+ ic 96))))
            (set! pc (+ pc 256))))
        (set! jc (+ jc 2048)))
      (return 0))))

;; swf32_gemm for BF16 A and B with an f32 C; lda and ldb count BF16 elements. Operands convert exactly to f32 while
;; they are packed and then run through the same register tile.
(def swf32_gemm_bf16 ((m i64) (n i64) (k i64) (alpha f32) (a (slice u8)) (lda i64) (b (slice u8)) (ldb i64) (beta f32)
                 (c (slice f32 mut)) (ldc i64) (ws (slice f32 mut))) -> i64
  (let ((need i64 (call-leaf swf32_gemm_ws_len m n k)))
    (if (or (< need 0)
          (= (call-leaf swf32-fits m n ldc (len c)) 0)
          (= (call-leaf swf32-fits m k lda (sar (len a) 1)) 0)
          (= (call-leaf swf32-fits k n ldb (sar (len b) 1)) 0)
          (< (len ws) need))
      (return -1))
    (if (or (= m 0) (= n 0)) (return 0))
    (call-leaf swf32-scale-c c ldc m n beta)
    (if (or (= k 0) (= (f32-eq alpha 0.0) 1)) (return 0))
    (let* ((jc i64 0) (ap i64 (* (bit-and (+ (if (< n 2048) n 2048) 7) -8) (if (< k 256) k 256))))
      (while (< jc n)
        (let ((nc i64 (if (< (- n jc) 2048) (- n jc) 2048)) (pc i64 0))
          (while (< pc k)
            (let ((kc i64 (if (< (- k pc) 256) (- k pc) 256)) (j i64 0) (ic i64 0))
              (while (< j nc)
                (call-leaf swf32-pack-b8-bf16 ws (* j kc) b (+ (* pc ldb) (+ jc j)) ldb
                           (if (< (- nc j) 8) (- nc j) 8) kc)
                (set! j (+ j 8)))
              (while (< ic m)
                (let ((mc i64 (if (< (- m ic) 96) (- m ic) 96)) (i i64 0))
                  (while (< i mc)
                    (call-leaf swf32-pack-a4-bf16 ws (+ ap (* (* i kc) 4)) a (+ (* (+ ic i) lda) pc) lda
                               (if (< (- mc i) 4) (- mc i) 4) kc)
                    (set! i (+ i 4)))
                  (call-leaf swf32-macro mc nc kc ws ap c (+ (* ic ldc) jc) ldc alpha))
                (set! ic (+ ic 96))))
            (set! pc (+ pc 256))))
        (set! jc (+ jc 2048)))
      (return 0))))

;; ---- Elementwise and row kernels ----

;; dst[i] = a[i] + b[i] for n elements, bit-identical to a scalar IEEE f32 add.
(def swf32_add ((n i64) (dst (slice f32 mut)) (a (slice f32)) (b (slice f32))) -> i64
  (if (or (< n 0) (> n 1073741824) (> n (len dst)) (> n (len a)) (> n (len b)))
    (return -1))
  (let ((i i64 0))
    (while (<= i (- n 16))
      (let ((v0 v128 (v128-f32x4-add (load-v128-f32 a i) (load-v128-f32 b i)))
            (v1 v128 (v128-f32x4-add (load-v128-f32 a (+ i 4)) (load-v128-f32 b (+ i 4))))
            (v2 v128 (v128-f32x4-add (load-v128-f32 a (+ i 8)) (load-v128-f32 b (+ i 8))))
            (v3 v128 (v128-f32x4-add (load-v128-f32 a (+ i 12)) (load-v128-f32 b (+ i 12)))))
        (put-v128-f32! dst i v0)
        (put-v128-f32! dst (+ i 4) v1)
        (put-v128-f32! dst (+ i 8) v2)
        (put-v128-f32! dst (+ i 12) v3))
      (set! i (+ i 16)))
    (while (< i n)
      (put-f32! dst i (f32+ (load-f32 a i) (load-f32 b i)))
      (set! i (+ i 1)))
    (return 0)))

;; Returns the sum of squares of n elements from o. Lanes accumulate in f32 for at most 1,024 elements before they join
;; the f64 total, so rounding error does not grow with n.
(def- swf32-sum-sq ((x (slice f32)) (o i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (<= i (- n 16))
      (let ((s0 v128 (v128-splat-f32 0.0)) (s1 v128 (v128-splat-f32 0.0)) (s2 v128 (v128-splat-f32 0.0))
            (s3 v128 (v128-splat-f32 0.0)) (e i64 (if (< (- n 16) (+ i 1008)) (- n 16) (+ i 1008))))
        (while (<= i e)
          (let ((v0 v128 (load-v128-f32 x (+ o i))) (v1 v128 (load-v128-f32 x (+ o (+ i 4))))
                (v2 v128 (load-v128-f32 x (+ o (+ i 8)))) (v3 v128 (load-v128-f32 x (+ o (+ i 12)))))
            (set! s0 (v128-fma-f32 s0 v0 v0))
            (set! s1 (v128-fma-f32 s1 v1 v1))
            (set! s2 (v128-fma-f32 s2 v2 v2))
            (set! s3 (v128-fma-f32 s3 v3 v3)))
          (set! i (+ i 16)))
        (set! total (f64+ total (f32->f64 (v128-f32x4-hsum (v128-f32x4-add (v128-f32x4-add s0 s1)
                                                                          (v128-f32x4-add s2 s3))))))))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x (+ o i)))))
        (set! total (f64+ total (f64* v v))))
      (set! i (+ i 1)))
    (return total)))

;; Scalar f64 sum of squares, for rows whose f32 squares overflow or underflow.
(def- swf32-sum-sq-slow ((x (slice f32)) (o i64) (n i64)) -> f64
  (let ((total f64 0.0) (i i64 0))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x (+ o i)))))
        (set! total (f64+ total (f64* v v))))
      (set! i (+ i 1)))
    (return total)))

;; The RMSNorm helpers take dst and w as pointers, because only a pointer has an address for the overlap check. The
;; entry point checks both lengths before it calls them.

;; dst[i] = x[i] * r for n elements from o.
(def- swf32-scale-to ((dst (ptr f32 mut)) (x (slice f32)) (o i64) (n i64) (r f32)) -> i64
  (let ((vr v128 (v128-splat-f32 r)) (i i64 o) (e i64 (+ o n)))
    (while (<= i (- e 16))
      (let ((v0 v128 (v128-f32x4-mul (load-v128-f32 x i) vr)) (v1 v128 (v128-f32x4-mul (load-v128-f32 x (+ i 4)) vr))
            (v2 v128 (v128-f32x4-mul (load-v128-f32 x (+ i 8)) vr))
            (v3 v128 (v128-f32x4-mul (load-v128-f32 x (+ i 12)) vr)))
        (put-v128-f32! dst i v0)
        (put-v128-f32! dst (+ i 4) v1)
        (put-v128-f32! dst (+ i 8) v2)
        (put-v128-f32! dst (+ i 12) v3))
      (set! i (+ i 16)))
    (while (< i e)
      (put-f32! dst i (f32* (load-f32 x i) r))
      (set! i (+ i 1)))
    (return 0)))

;; dst[o + i] = x[o + i] * r * w[i] for n elements, where big is r * 2^64. The products keep the extra 2^64 until the
;; last step, so a small x * r cannot lose bits below the f32 range before a large weight brings it back.
(def- swf32-scale-w ((dst (ptr f32 mut)) (x (slice f32)) (o i64) (w (ptr f32)) (n i64) (big f32)) -> i64
  (let ((vr v128 (v128-splat-f32 big)) (vd v128 (v128-splat-f32 5.421010862427522e-20)) (i i64 0))
    (while (<= i (- n 8))
      (let* ((j i64 (+ o i))
             (v0 v128 (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 x j) vr) (load-v128-f32 w i)))
             (v1 v128 (v128-f32x4-mul (v128-f32x4-mul (load-v128-f32 x (+ j 4)) vr) (load-v128-f32 w (+ i 4)))))
        (put-v128-f32! dst j (v128-f32x4-mul v0 vd))
        (put-v128-f32! dst (+ j 4) (v128-f32x4-mul v1 vd)))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! dst (+ o i) (f32* (f32* (f32* (load-f32 x (+ o i)) big) (load-f32 w i)) 5.421010862427522e-20))
      (set! i (+ i 1)))
    (return 0)))

;; Largest |w[i]| of n weights, or 0 for none. max returns its second operand when either one is NaN on x86-64, so the
;; running maximum comes second and a NaN weight cannot hide a large one. AArch64 returns NaN instead.
(def- swf32-max-abs ((w (ptr f32)) (n i64)) -> f32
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

;; Scalar f64 form of one RMSNorm row, for scales or weights that the f32 path cannot hold. Each result rounds to f32
;; once. weighted is 0 if there is no w.
(def- swf32-rmsnorm-slow ((dst (ptr f32 mut)) (x (slice f32)) (o i64) (w (ptr f32)) (weighted i64) (n i64)
                          (eps f64)) -> i64
  (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ (call-leaf swf32-sum-sq-slow x o n) (i64->f64 n)) eps)))) (i i64 0))
    (while (< i n)
      (let ((v f64 (f64* (f32->f64 (load-f32 x (+ o i))) r)))
        (if (> weighted 0) (set! v (f64* v (f32->f64 (load-f32 w i)))))
        (put-f32! dst (+ o i) (f64->f32 v)))
      (set! i (+ i 1)))
    (return 0)))

;; RMSNorm over `rows` contiguous rows of n elements: dst = x / sqrt(mean(x^2) + eps) * w. An empty w means no weight.
;; A row takes the f32 path only if all of these hold; NaN fails every test. Other rows take the scalar f64 path.
;;   - Its sum of squares is in [1e-24, 1e37] and eps >= 0, so |x| < 2^62 and |x| * scale <= sqrt(n) <= 2^15.
;;   - The scale is in [1e-30, 1e30].
;;   - With a weight, max |w| <= 1e12 and scale * max |w| is in [1e-30, 1e30]. Every product in swf32-scale-w is then
;;     below 2^120.
(def swf32_rmsnorm ((rows i64) (n i64) (dst (ptr f32 mut)) (dlen i64) (x (slice f32)) (w (ptr f32)) (wlen i64)
                    (eps f64)) -> i64
  (if (or (= (call-leaf swf32-fits rows n n dlen) 0)
        (= (call-leaf swf32-fits rows n n (len x)) 0)
        (< wlen 0)
        (and (> wlen 0) (< wlen n)))
    (return -1))
  (if (or (= rows 0) (= n 0)) (return 0))
  (if (> wlen 0)
    (let ((d i64 (ptr-addr dst)) (v i64 (ptr-addr w)))
      (if (and (< d (+ v (* 4 n))) (< v (+ d (* 4 (* rows n)))) (or (> rows 1) (!= d v)))
        (return -1))))
  (let ((top f64 1.0) (row i64 0))
    (if (> wlen 0) (set! top (f32->f64 (call-leaf swf32-max-abs w n))))
    (while (< row rows)
      (let* ((o i64 (* row n)) (sum f64 (call-leaf swf32-sum-sq x o n))
             (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f64/ sum (i64->f64 n)) eps))))
             (rw f64 (f64* r top)))
        (if (and (= (f64-ge sum 1e-24) 1) (= (f64-le sum 1e37) 1) (= (f64-ge eps 0.0) 1) (= (f64-ge r 1e-30) 1)
              (= (f64-le r 1e30) 1) (= (f64-ge rw 1e-30) 1) (= (f64-le rw 1e30) 1) (= (f64-le top 1e12) 1))
          (if (= wlen 0)
            (call-leaf swf32-scale-to dst x o n (f64->f32 r))
            (call-leaf swf32-scale-w dst x o w n (f64->f32 (f64* r 18446744073709551616.0))))
          (call-leaf swf32-rmsnorm-slow dst x o w wlen n eps)))
      (set! row (+ row 1)))
    (return 0)))

;; ---- Exponential kernels ----

;; Largest of n elements from o. NaN may be skipped; softmax still sees it through the sum.
(def- swf32-max ((x (slice f32)) (o i64) (n i64)) -> f32
  (let ((m0 v128 (v128-splat-f32 (load-f32 x o))) (i i64 o) (e i64 (+ o n)))
    (let ((m1 v128 m0) (m2 v128 m0) (m3 v128 m0))
      (while (<= i (- e 16))
        (set! m0 (v128-f32x4-max m0 (load-v128-f32 x i)))
        (set! m1 (v128-f32x4-max m1 (load-v128-f32 x (+ i 4))))
        (set! m2 (v128-f32x4-max m2 (load-v128-f32 x (+ i 8))))
        (set! m3 (v128-f32x4-max m3 (load-v128-f32 x (+ i 12))))
        (set! i (+ i 16)))
      (set! m0 (v128-f32x4-max (v128-f32x4-max m0 m1) (v128-f32x4-max m2 m3))))
    (let ((m f32 (v128-reduce-max-f32 m0)))
      (while (< i e)
        (set! m (f32-max m (load-f32 x i)))
        (set! i (+ i 1)))
      (return m))))

;; Stores e^(x - top) for n elements from o, where top is their maximum, and returns the f64 sum of the stored values.
;; A last partial vector is padded with -inf, whose exponential is exactly 0.
;; e^z = 2^k * e^r with k = round(z / ln2) and |r| <= ln2 / 2; e^r is a degree-5 minimax polynomial with relative error
;; 1.5e-7. Adding 98431 to k leaves (k + 127) * 128 in the low half of the lane, and moving that half up gives the bits
;; of 2^k. The clamp at -127 ln2 makes 2^k zero for every smaller z. It keeps NaN, which is why its bound comes first.
(def- swf32-softmax-exp ((dst (slice f32 mut)) (x (slice f32)) (o i64) (n i64) (top f32)) -> f64
  (let ((total f64 0.0) (i i64 o) (e i64 (+ o n)) (ninf f32 (bits->f32 0xff800000)))
    (while (< i e)
      (let ((s v128 (v128-splat-f32 0.0)) (stop i64 (if (< e (+ i 2048)) e (+ i 2048))))
        (while (< i stop)
          (let ((va v128 (v128-splat-f32 0.0)) (vb v128 (v128-splat-f32 0.0)) (q i64 0))
            (if (<= i (- e 8))
              (progn
                (set! va (load-v128-f32 x i))
                (set! vb (load-v128-f32 x (+ i 4))))
              (while (< q 8)
                (let ((f f32 ninf))
                  (if (< (+ i q) e) (set! f (load-f32 x (+ i q))))
                  (if (< q 4)
                    (set! va (v128-insert-f32 (v128-shuffle-f32 va va 57) 3 f))
                    (set! vb (v128-insert-f32 (v128-shuffle-f32 vb vb 57) 3 f))))
                (set! q (+ q 1))))
            (let* ((zero v128 (v128-splat-f32 0.0)) (vt v128 (v128-splat-f32 top)) (lo v128 (v128-splat-f32 -88.029694))
                   (za v128 (v128-f32x4-max lo (v128-f32x4-sub va vt)))
                   (zb v128 (v128-f32x4-max lo (v128-f32x4-sub vb vt)))
                   (magic v128 (v128-splat-f32 12582912.0))
                   (cl v128 (v128-splat-f32 1.44269504))
                   (ka v128 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul za cl) magic) magic))
                   (kb v128 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul zb cl) magic) magic))
                   (hi v128 (v128-splat-f32 0.693359375))
                   (lw v128 (v128-splat-f32 -0.000212194440))
                   (ra v128 (v128-f32x4-sub (v128-f32x4-sub za (v128-f32x4-mul ka hi)) (v128-f32x4-mul ka lw)))
                   (rb v128 (v128-f32x4-sub (v128-f32x4-sub zb (v128-f32x4-mul kb hi)) (v128-f32x4-mul kb lw)))
                   (c3 v128 (v128-splat-f32 0.00836916547))
                   (c2 v128 (v128-splat-f32 0.0419176295))
                   (pa v128 (v128-f32x4-add (v128-f32x4-mul ra c3) c2))
                   (pb v128 (v128-f32x4-add (v128-f32x4-mul rb c3) c2))
                   (c1 v128 (v128-splat-f32 0.166665226))
                   (pa v128 (v128-f32x4-add (v128-f32x4-mul pa ra) c1))
                   (pb v128 (v128-f32x4-add (v128-f32x4-mul pb rb) c1))
                   (c0 v128 (v128-splat-f32 0.499989927))
                   (pa v128 (v128-f32x4-add (v128-f32x4-mul pa ra) c0))
                   (pb v128 (v128-f32x4-add (v128-f32x4-mul pb rb) c0))
                   (pa v128 (v128-f32x4-add (v128-f32x4-mul pa (v128-f32x4-mul ra ra)) ra))
                   (pb v128 (v128-f32x4-add (v128-f32x4-mul pb (v128-f32x4-mul rb rb)) rb))
                   (bias v128 (v128-splat-f32 98431.0))
                   (ba v128 (v128-f32x4-add ka bias))
                   (bb v128 (v128-f32x4-add kb bias))
                   (qa v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero ba) (v128-unpackhi-i16 zero ba) 136))
                   (qb v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero bb) (v128-unpackhi-i16 zero bb) 136))
                   (ea v128 (v128-f32x4-add (v128-f32x4-mul pa qa) qa))
                   (eb v128 (v128-f32x4-add (v128-f32x4-mul pb qb) qb)))
              (set! s (v128-f32x4-add s (v128-f32x4-add ea eb)))
              (set! q 0)
              (if (<= i (- e 8))
                (progn
                  (put-v128-f32! dst i ea)
                  (put-v128-f32! dst (+ i 4) eb))
                (while (and (< q 8) (< (+ i q) e))
                  (put-f32! dst (+ i q) (v128-extract-f32 ea 0))
                  (set! ea (v128-shuffle-f32 ea ea 57))
                  (if (= q 3) (set! ea eb))
                  (set! q (+ q 1))))))
          (set! i (+ i 8)))
        (set! total (f64+ total (f32->f64 (v128-f32x4-hsum s))))))
    (return total)))

;; Softmax over `rows` contiguous rows of n elements. A row holding NaN or +inf, or only -inf, becomes all NaN; -inf in
;; any other row gives exactly 0.
(def swf32_softmax ((rows i64) (n i64) (dst (slice f32 mut)) (x (slice f32))) -> i64
  (if (or (= (call-leaf swf32-fits rows n n (len dst)) 0) (= (call-leaf swf32-fits rows n n (len x)) 0)) (return -1))
  (if (or (= rows 0) (= n 0)) (return 0))
  (let ((row i64 0))
    (while (< row rows)
      (let* ((o i64 (* row n)) (sum f64 (call-leaf swf32-softmax-exp dst x o n (call-leaf swf32-max x o n))))
        (call-leaf swf32-scale-in dst o n (f64->f32 (f64/ 1.0 sum))))
      (set! row (+ row 1)))
    (return 0)))

;; dst[i] = x[i] / (1 + e^-x[i]) for n elements. With e = e^-|x| this is (max(x, 0) + min(x, 0) * e) / (1 + e), which
;; does not cancel for negative x. There is no vector divide, so 1 / (1 + e) starts from the minimax quadratic on [1, 2]
;; and takes two Newton steps. Inputs below -87.68, where the result is under 8e-37, give +0, and so does -0.
;; NaN stays NaN.
(def swf32_silu ((n i64) (dst (slice f32 mut)) (x (slice f32))) -> i64
  (if (or (< n 0) (> n 1073741824) (> n (len dst)) (> n (len x)))
    (return -1))
  (let ((i i64 0))
    (while (< i n)
      (let ((va v128 (v128-splat-f32 0.0)) (vb v128 (v128-splat-f32 0.0)) (q i64 0))
        (if (<= i (- n 8))
          (progn
            (set! va (load-v128-f32 x i))
            (set! vb (load-v128-f32 x (+ i 4))))
          (while (< q 8)
            (let ((f f32 0.0))
              (if (< (+ i q) n) (set! f (load-f32 x (+ i q))))
              (if (< q 4)
                (set! va (v128-insert-f32 (v128-shuffle-f32 va va 57) 3 f))
                (set! vb (v128-insert-f32 (v128-shuffle-f32 vb vb 57) 3 f))))
            (set! q (+ q 1))))
        (let* ((zero v128 (v128-splat-f32 0.0)) (lo v128 (v128-splat-f32 -88.029694))
               (za v128 (v128-f32x4-max lo (v128-f32x4-min va (v128-f32x4-sub zero va))))
               (zb v128 (v128-f32x4-max lo (v128-f32x4-min vb (v128-f32x4-sub zero vb))))
               (magic v128 (v128-splat-f32 12582912.0))
               (cl v128 (v128-splat-f32 1.44269504))
               (ka v128 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul za cl) magic) magic))
               (kb v128 (v128-f32x4-sub (v128-f32x4-add (v128-f32x4-mul zb cl) magic) magic))
               (hi v128 (v128-splat-f32 0.693359375))
               (lw v128 (v128-splat-f32 -0.000212194440))
               (ra v128 (v128-f32x4-sub (v128-f32x4-sub za (v128-f32x4-mul ka hi)) (v128-f32x4-mul ka lw)))
               (rb v128 (v128-f32x4-sub (v128-f32x4-sub zb (v128-f32x4-mul kb hi)) (v128-f32x4-mul kb lw)))
               (c3 v128 (v128-splat-f32 0.00836916547))
               (c2 v128 (v128-splat-f32 0.0419176295))
               (pa v128 (v128-f32x4-add (v128-f32x4-mul ra c3) c2))
               (pb v128 (v128-f32x4-add (v128-f32x4-mul rb c3) c2))
               (c1 v128 (v128-splat-f32 0.166665226))
               (pa v128 (v128-f32x4-add (v128-f32x4-mul pa ra) c1))
               (pb v128 (v128-f32x4-add (v128-f32x4-mul pb rb) c1))
               (c0 v128 (v128-splat-f32 0.499989927))
               (pa v128 (v128-f32x4-add (v128-f32x4-mul pa ra) c0))
               (pb v128 (v128-f32x4-add (v128-f32x4-mul pb rb) c0))
               (pa v128 (v128-f32x4-add (v128-f32x4-mul pa (v128-f32x4-mul ra ra)) ra))
               (pb v128 (v128-f32x4-add (v128-f32x4-mul pb (v128-f32x4-mul rb rb)) rb))
               (bias v128 (v128-splat-f32 98431.0))
               (ba v128 (v128-f32x4-add ka bias))
               (bb v128 (v128-f32x4-add kb bias))
               (qa v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero ba) (v128-unpackhi-i16 zero ba) 136))
               (qb v128 (v128-shuffle-f32 (v128-unpacklo-i16 zero bb) (v128-unpackhi-i16 zero bb) 136))
               (ea v128 (v128-f32x4-add (v128-f32x4-mul pa qa) qa))
               (eb v128 (v128-f32x4-add (v128-f32x4-mul pb qb) qb))
               (one v128 (v128-splat-f32 1.0))
               (da v128 (v128-f32x4-add one ea))
               (db v128 (v128-f32x4-add one eb))
               (n1 v128 (v128-splat-f32 -1.4545455))
               (n2 v128 (v128-splat-f32 0.32323232))
               (ya v128 (v128-f32x4-add (v128-f32x4-mul da n2) n1))
               (yb v128 (v128-f32x4-add (v128-f32x4-mul db n2) n1))
               (n0 v128 (v128-splat-f32 2.1212121))
               (ya v128 (v128-f32x4-add (v128-f32x4-mul ya da) n0))
               (yb v128 (v128-f32x4-add (v128-f32x4-mul yb db) n0))
               (ya v128 (v128-fma-f32 ya ya (v128-f32x4-sub one (v128-f32x4-mul da ya))))
               (yb v128 (v128-fma-f32 yb yb (v128-f32x4-sub one (v128-f32x4-mul db yb))))
               (ya v128 (v128-fma-f32 ya ya (v128-f32x4-sub one (v128-f32x4-mul da ya))))
               (yb v128 (v128-fma-f32 yb yb (v128-f32x4-sub one (v128-f32x4-mul db yb))))
               (na v128 (v128-f32x4-mul ea (v128-f32x4-max lo (v128-f32x4-min va zero))))
               (nb v128 (v128-f32x4-mul eb (v128-f32x4-max lo (v128-f32x4-min vb zero))))
               (ga v128 (v128-f32x4-mul ya (v128-f32x4-add na (v128-f32x4-max va zero))))
               (gb v128 (v128-f32x4-mul yb (v128-f32x4-add nb (v128-f32x4-max vb zero)))))
          (set! q 0)
          (if (<= i (- n 8))
            (progn
              (put-v128-f32! dst i ga)
              (put-v128-f32! dst (+ i 4) gb))
            (while (and (< q 8) (< (+ i q) n))
              (put-f32! dst (+ i q) (v128-extract-f32 ga 0))
              (set! ga (v128-shuffle-f32 ga ga 57))
              (if (= q 3) (set! ga gb))
              (set! q (+ q 1))))))
      (set! i (+ i 8)))
    (return 0)))
