;;; Freestanding ANN scans and deterministic Top-K, with no libc or heap.
;;; Build for x86-64-linux or x86-64-none with --allow-fp-simd --verify-ir,
;;; at -O1, -O2, or -Os, WITHOUT --allow-static-mut: the only writable storage
;;; is the 8-byte .bss CPU-feature cache written once by v256_topk_cpu_init,
;;; and the object exports zero unresolved symbols.
;;; All lengths count elements. Every pointer must be nonnull, including empty
;;; calls. Dimensions are in [0, 2^30]; invalid calls return -1 before writes.
;;; For v256_topk_rows_f32, rows*k must be at most 2^60-1, so the all-maximum
;;; tuple rows=n=k=2^30 is rejected before writes.
;;; Input spans and output spans must be disjoint; read-only inputs may alias.
;;; D = 0 writes N zeros. N = 0 writes nothing after validating every argument.
;;; SIMD sums flush at most 1024 elements into f64.
;;; Accuracy is normwise (error / (1 + sum of absolute terms)), not relative
;;; to cancellation: finite normal arithmetic has error < 1e-5 for every D.
;;; Compile without fast-math: 1e20 inputs can overflow f32 products; nonfinite
;;; vector results are recomputed in f64, including Inf (not only NaN).
;;; NaNs propagate in scans, including cosine with a zero vector and a NaN.
;;; Top-K orders numeric values first, NaNs last, and ties by lowest index.
;;; Signed zeros tie. Values preserve the original bits, including NaN payloads.
;;; With no numeric element, argmax/argmin report index 0 and x[0]'s own bits.
;;; Threshold keeps v >= threshold in input order; NaN inputs and a NaN
;;; threshold keep nothing. The scalar threshold compare uses host-default
;;; rounding, so -0.0 >= +0.0 is true and the original bits are preserved.
;;; The selection kernels pick their wide path only under (cpu-has-avx2-fma);
;;; callers must invoke v256_topk_cpu_init with the ALIEN_NO_AVX2 flag before
;;; any other entry point. The caller must run with default rounding and no
;;; FTZ/DAZ. The FE_INVALID | FE_DIVBYZERO trap-safety promise holds for the
;;; selection kernels (Top-K, argmax, argmin, threshold) and quiet NaNs: quiet
;;; NaNs are scrubbed in integers before vmaxps/vminps so they never signal,
;;; infinities are built from bits so no division raises, and scalar compares
;;; are IEEE comparisons that are likewise quiet for quiet NaNs. The three
;;; vector distance/similarity scans (squared L2, inner product, cosine) can
;;; raise FE_INVALID on extreme/Inf inputs, such as Inf - Inf in L2 or
;;; cancelling +/-1e20 products in the AVX2 dot/cosine accumulation, and must
;;; run without an FE_INVALID trap; their non-trapping results are exact.

;; Unsigned half-open byte ranges: -1 for wrapping spans, 1 for overlap, 0
;; for disjoint spans. Empty spans never overlap, but still may not wrap.
(def v256_topk_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- 0xffffffffffffffff a)) (u> bn (- 0xffffffffffffffff b))) (return -1))
  (return (if (and (!= an 0) (!= bn 0) (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Validate all scan arguments before dispatch or empty-work exits. The maximum
;; N*D*4 is 2^62 bytes, so the element and byte products cannot overflow.
(def- vt256-scan-valid ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                     (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? q) (ptr-null? db)
          (< n 0) (> n 1073741824) (< d 0) (> d 1073741824)
          (< olen 0) (< qlen 0) (< dblen 0) (< olen n) (< qlen d) (< dblen (* n d))) (return 0))
  (let ((o u64 (ptr-addr out)) (a u64 (ptr-addr q)) (b u64 (ptr-addr db))
        (ob u64 (* n 4)) (qb u64 (* d 4)) (bb u64 (* (* n d) 4)))
    (if (or (!= (call-leaf v256_topk_check_overlap o ob a qb) 0)
            (!= (call-leaf v256_topk_check_overlap o ob b bb) 0)
            (< (call-leaf v256_topk_check_overlap a qb b bb) 0)) (return 0)))
  (return 1))

;; Independent widened scalar row: mode 0 squared L2, 1 inner product, 2 cosine.
;; NaN is checked before zero norms, so zero cannot hide a NaN operand.
(def- vt256-row-scalar ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32
  (let ((i i64 0) (sum f64 0.0) (qn f64 0.0) (dn f64 0.0))
    (while (< i d)
      (let ((a f64 (f32->f64 (load-f32 q i))) (b f64 (f32->f64 (load-f32 db (+ off i)))))
        (if (= mode 0)
          (let ((v f64 (f64- a b))) (set! sum (f64+ sum (f64* v v))))
          (set! sum (f64+ sum (f64* a b))))
        (if (= mode 2)
          (progn (set! qn (f64+ qn (f64* a a))) (set! dn (f64+ dn (f64* b b))))))
      (set! i (+ i 1)))
    (if (= mode 2)
      (progn
        (if (or (= (f64-ne sum sum) 1) (= (f64-ne qn qn) 1) (= (f64-ne dn dn) 1))
          (return (f64->f32 (f64+ sum (f64+ qn dn)))))
        (if (or (= (f64-eq qn 0.0) 1) (= (f64-eq dn 0.0) 1)) (return 0.0))
        (return (f64->f32 (f64/ sum (f64* (f64-sqrt qn) (f64-sqrt dn)))))))
    (return (f64->f32 sum))))

;; Four independent rows share each query load for in-cache or short-row scans.
;; Blocks of at most 1024 elements widen to f64; partial tails are scalar, so
;; no guarded page is ever read past the logical end of a row.
(def- vt256-four ((out (ptr f32 mut)) (q (ptr f32)) (db (ptr f32))
               (row i64) (d i64) (mode i64)) -> i64 (attrs avx2-fma)
  (let* ((a0 f32x8 (v256-setzero-f32)) (a1 f32x8 (v256-setzero-f32))
         (a2 f32x8 (v256-setzero-f32)) (a3 f32x8 (v256-setzero-f32))
         (o0 i64 (* row d)) (o1 i64 (+ o0 d)) (o2 i64 (+ o1 d)) (o3 i64 (+ o2 d)) (j i64 0)
         (s0 f64 0.0) (s1 f64 0.0) (s2 f64 0.0) (s3 f64 0.0)
         (t0 f64 0.0) (t1 f64 0.0) (t2 f64 0.0) (t3 f64 0.0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 1024) d) (+ j 1024) d)))
    (set! a0 (v256-setzero-f32)) (set! a1 (v256-setzero-f32))
    (set! a2 (v256-setzero-f32)) (set! a3 (v256-setzero-f32))
    (set! s0 0.0) (set! s1 0.0) (set! s2 0.0) (set! s3 0.0)
    (while (<= j (- end 8))
      (let ((v f32x8 (v256-loadu-f32 q j)))
        (if (= mode 0)
          (progn
            (let ((x f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o0 j))))) (set! a0 (v256-fmadd-f32 x x a0)))
            (let ((x f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o1 j))))) (set! a1 (v256-fmadd-f32 x x a1)))
            (let ((x f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o2 j))))) (set! a2 (v256-fmadd-f32 x x a2)))
            (let ((x f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o3 j))))) (set! a3 (v256-fmadd-f32 x x a3))))
          (progn
            (set! a0 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o0 j)) a0))
            (set! a1 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o1 j)) a1))
            (set! a2 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o2 j)) a2))
            (set! a3 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o3 j)) a3)))))
      (set! j (+ j 8)))
    (if (< j end)
      (let ((k i64 j))
        (while (< k end)
          (let ((qv f64 (f32->f64 (load-f32 q k)))
                (b0 f64 (f32->f64 (load-f32 db (+ o0 k))))
                (b1 f64 (f32->f64 (load-f32 db (+ o1 k))))
                (b2 f64 (f32->f64 (load-f32 db (+ o2 k))))
                (b3 f64 (f32->f64 (load-f32 db (+ o3 k)))))
            (if (= mode 0)
              (progn
                (let ((x f64 (f64- qv b0))) (set! s0 (f64+ s0 (f64* x x))))
                (let ((x f64 (f64- qv b1))) (set! s1 (f64+ s1 (f64* x x))))
                (let ((x f64 (f64- qv b2))) (set! s2 (f64+ s2 (f64* x x))))
                (let ((x f64 (f64- qv b3))) (set! s3 (f64+ s3 (f64* x x)))))
              (progn
                (set! s0 (f64+ s0 (f64* qv b0))) (set! s1 (f64+ s1 (f64* qv b1)))
                (set! s2 (f64+ s2 (f64* qv b2))) (set! s3 (f64+ s3 (f64* qv b3))))))
          (set! k (+ k 1)))
        (set! j end)))
    (if (<= d 1024)
      (progn
        (put-f32! out row (f64->f32 (f64+ (f32->f64 (v256-hsum-f32 a0)) s0)))
        (put-f32! out (+ row 1) (f64->f32 (f64+ (f32->f64 (v256-hsum-f32 a1)) s1)))
        (put-f32! out (+ row 2) (f64->f32 (f64+ (f32->f64 (v256-hsum-f32 a2)) s2)))
        (put-f32! out (+ row 3) (f64->f32 (f64+ (f32->f64 (v256-hsum-f32 a3)) s3)))
        (return 0)))
    (set! t0 (f64+ t0 (f32->f64 (v256-hsum-f32 a0))))
    (set! t1 (f64+ t1 (f32->f64 (v256-hsum-f32 a1))))
    (set! t2 (f64+ t2 (f32->f64 (v256-hsum-f32 a2))))
    (set! t3 (f64+ t3 (f32->f64 (v256-hsum-f32 a3))))
    (set! t0 (f64+ t0 s0)) (set! t1 (f64+ t1 s1)) (set! t2 (f64+ t2 s2)) (set! t3 (f64+ t3 s3))))
    (put-f32! out row (f64->f32 t0))
    (put-f32! out (+ row 1) (f64->f32 t1))
    (put-f32! out (+ row 2) (f64->f32 t2))
    (put-f32! out (+ row 3) (f64->f32 t3)))
  (return 0))

;; Short streaming rows use the same vector order and flush as the four-row tile.
;; The dispatcher limits this unflushed leaf to D <= 1024.
(def- vt256-one ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32 (attrs avx2-fma)
  (let ((acc f32x8 (v256-setzero-f32)) (j i64 0) (tail f64 0.0))
    (while (<= j (- d 8))
      (let ((a f32x8 (v256-loadu-f32 q j)) (b f32x8 (v256-loadu-f32 db (+ off j))))
        (if (= mode 0)
          (let ((x f32x8 (v256-sub-f32 a b))) (set! acc (v256-fmadd-f32 x x acc)))
          (set! acc (v256-fmadd-f32 a b acc))))
      (set! j (+ j 8)))
    (while (< j d)
      (let* ((a f64 (f32->f64 (load-f32 q j))) (b f64 (f32->f64 (load-f32 db (+ off j))))
            (x f64 (f64- a b)) (y f64 (if (= mode 0) (f64* x x) (f64* a b))))
        (set! tail (f64+ tail y)))
      (set! j (+ j 1)))
    (return (f64->f32 (f64+ (f32->f64 (v256-hsum-f32 acc)) tail)))))

;; Long rows use the same 1024-element blocks and lane reduction as four-row tiles.
;; No call occurs with a live vector, and partial tails are scalar.
(def- vt256-long ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32 (attrs avx2-fma)
  (let ((total f64 0.0) (j i64 0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 1024) d) (+ j 1024) d)) (acc f32x8 (v256-setzero-f32)) (tail f64 0.0))
        (while (<= j (- end 8))
          (let ((a f32x8 (v256-loadu-f32 q j)) (b f32x8 (v256-loadu-f32 db (+ off j))))
            (if (= mode 0)
              (let ((x f32x8 (v256-sub-f32 a b))) (set! acc (v256-fmadd-f32 x x acc)))
              (set! acc (v256-fmadd-f32 a b acc))))
          (set! j (+ j 8)))
        (while (< j end)
          (let* ((a f64 (f32->f64 (load-f32 q j))) (b f64 (f32->f64 (load-f32 db (+ off j))))
                (x f64 (f64- a b)) (y f64 (if (= mode 0) (f64* x x) (f64* a b))))
            (set! tail (f64+ tail y)))
          (set! j (+ j 1)))
        (set! total (f64+ total (f32->f64 (v256-hsum-f32 acc))))
        (set! total (f64+ total tail))))
    (return (f64->f32 total))))

;; Cosine bounds all three sums before widening the denominator. Tiny,
;; overflowing, or nonfinite totals are recomputed after all vectors are dead.
(def- vt256-cosine ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64)) -> f32 (attrs avx2-fma)
  (let ((dot f64 0.0) (qn f64 0.0) (dn f64 0.0))
    (let ((j i64 0) (block i64 (if (<= d 1024) 1024 256)))
      (while (< j d)
        (let ((end i64 (if (< (+ j block) d) (+ j block) d))
              (a0 f32x8 (v256-setzero-f32)) (a1 f32x8 (v256-setzero-f32))
              (a2 f32x8 (v256-setzero-f32)) (d0 f64 0.0) (d1 f64 0.0) (d2 f64 0.0))
      (while (<= j (- end 8))
        (let ((a f32x8 (v256-loadu-f32 q j)) (b f32x8 (v256-loadu-f32 db (+ off j))))
          (set! a0 (v256-fmadd-f32 a b a0)) (set! a1 (v256-fmadd-f32 a a a1)) (set! a2 (v256-fmadd-f32 b b a2)))
        (set! j (+ j 8)))
      (while (< j end)
        (let ((a f64 (f32->f64 (load-f32 q j))) (b f64 (f32->f64 (load-f32 db (+ off j)))))
          (set! d0 (f64+ d0 (f64* a b))) (set! d1 (f64+ d1 (f64* a a))) (set! d2 (f64+ d2 (f64* b b))))
        (set! j (+ j 1)))
      (set! dot (f64+ dot (f64+ (f32->f64 (v256-hsum-f32 a0)) d0)))
      (set! qn (f64+ qn (f64+ (f32->f64 (v256-hsum-f32 a1)) d1)))
      (set! dn (f64+ dn (f64+ (f32->f64 (v256-hsum-f32 a2)) d2))))))
    (if (not (and (= (f64-ge qn 1e-25) 1) (= (f64-le qn 1e35) 1)
                  (= (f64-ge dn 1e-25) 1) (= (f64-le dn 1e35) 1)))
      (return (call-leaf vt256-row-scalar q db off d 2)))
    (return (f64->f32 (f64/ dot (f64* (f64-sqrt qn) (f64-sqrt dn)))))))

;; Use four-row query reuse in cache and for D < 128; stream one row when
;; D >= 128 and database bytes >= 16 MiB. Both kernels produce identical bits.
;; Nonfinite L2/IP sums are redone in f64, including finite products > FLT_MAX.
(def- vt256-scan ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
               (db (ptr f32)) (dblen i64) (n i64) (d i64) (mode i64)) -> i64
  (if (= (call-leaf vt256-scan-valid out olen q qlen db dblen n d) 0) (return -1))
  (let ((i i64 0))
    (if (and (>= d 8) (cpu-has-avx2-fma))
      (progn
        (if (!= mode 2)
          (progn
            (if (not (and (>= d 128) (>= (* (* n d) 4) 16777216)))
              (while (<= i (- n 4)) (call-leaf vt256-four out q db i d mode) (set! i (+ i 4))))
            (while (< i n)
              (put-f32! out i (if (<= d 1024) (call-leaf vt256-one q db (* i d) d mode)
                                (call-leaf vt256-long q db (* i d) d mode)))
              (set! i (+ i 1)))
            (set! i 0)
            (while (< i n)
              (if (= (bit-and (f32->bits (load-f32 out i)) 2139095040) 2139095040)
                (put-f32! out i (call-leaf vt256-row-scalar q db (* i d) d mode)))
              (set! i (+ i 1))))
          (while (< i n) (put-f32! out i (call-leaf vt256-cosine q db (* i d) d)) (set! i (+ i 1)))))
      (while (< i n) (put-f32! out i (call-leaf vt256-row-scalar q db (* i d) d mode)) (set! i (+ i 1))))
    (return 0)))

;; out[i] = squared Euclidean distance from q to contiguous database row i.
(def v256_batch_l2_sq_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                          (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt256-scan out olen q qlen db dblen n d 0)))

;; out[i] = inner product of q with contiguous database row i.
(def v256_batch_ip_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                       (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt256-scan out olen q qlen db dblen n d 1)))

;; out[i] = cosine similarity. Zero norms give +0 unless an operand yields NaN.
(def v256_batch_cosine_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                          (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt256-scan out olen q qlen db dblen n d 2)))

;; Startup feature gate; callers pass the ALIEN_NO_AVX2 flag before any other entry point.
(def v256_topk_cpu_init ((off i64)) -> i64 (cpu-features-init! off) (return 0))

;; Feature diagnostic for callers and tests; never use a contract leaf directly.
(def v256_topk_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))

;; Composite quality key: higher is better. NaNs rank below all numeric values,
;; signed zeros share a key, and the low word favors the lowest original index.
(def- vt-key ((bits i64) (i i64) (largest i64)) -> u64
  (let ((mag i64 (bit-and bits 2147483647)) (key i64 0))
    (if (<= mag 2139095040)
      (progn
        (if (= mag 0) (set! bits 0))
        (set! key (if (= (bit-and bits 2147483648) 0) (bit-or bits 2147483648) (bit-xor bits 4294967295)))
        (if (= largest 0) (set! key (bit-xor key 4294967295)))))
    (return (bit-or (shl key 32) (- 4294967295 i)))))

;; Sift a min-heap, whose root is the worst retained candidate. Indices are
;; stored as composite u64 keys until selection and descending heap-sort end.
(def- vt-sift ((idx (ptr u64 mut)) (off i64) (n i64) (root i64)) -> i64
  (let ((v u64 (load-u64 idx (+ off root))) (j i64 root))
    (while (< j n)
      (let ((c i64 (+ (* j 2) 1)))
        (if (>= c n) (break))
        (if (and (< (+ c 1) n) (u< (load-u64 idx (+ off (+ c 1))) (load-u64 idx (+ off c)))) (set! c (+ c 1)))
        (let ((cv u64 (load-u64 idx (+ off c))))
          (if (u>= cv v) (break))
          (put-u64! idx (+ off j) cv) (set! j c))))
    (put-u64! idx (+ off j) v)
    (return 0)))

;; Select one row in O(N log K + K log K), using only the caller's index output
;; as a K-element heap, then decode original indices and copy unchanged values.
(def- vt-top-row ((x (ptr f32)) (xo i64) (n i64) (k i64) (largest i64)
                  (vals (ptr f32 mut)) (idx (ptr u64 mut)) (off i64)) -> i64
  (let ((i i64 0))
    (while (< i k) (put-u64! idx (+ off i) (call-leaf vt-key (f32->bits (load-f32 x (+ xo i))) i largest)) (set! i (+ i 1)))
    (set! i (/ k 2))
    (while (> i 0) (set! i (- i 1)) (call-leaf vt-sift idx off k i))
    (set! i k)
    (while (< i n)
      (let ((v u64 (call-leaf vt-key (f32->bits (load-f32 x (+ xo i))) i largest)))
        (if (u> v (load-u64 idx off)) (progn (put-u64! idx off v) (call-leaf vt-sift idx off k 0))))
      (set! i (+ i 1)))
    (set! i (- k 1))
    (while (> i 0)
      (let ((v u64 (load-u64 idx off)))
        (put-u64! idx off (load-u64 idx (+ off i))) (put-u64! idx (+ off i) v))
      (call-leaf vt-sift idx off i 0) (set! i (- i 1)))
    (set! i 0)
    (while (< i k)
      (let ((ix i64 (- 4294967295 (bit-and (load-u64 idx (+ off i)) 4294967295))))
        (put-u64! idx (+ off i) ix) (put-f32! vals (+ off i) (load-f32 x (+ xo ix))))
      (set! i (+ i 1)))
    (return 0)))

;; Sorted Top-K for contiguous rows of N values; largest is exactly 0 or 1.
;; idx holds u64 indices and vals holds f32 values. All three active spans must
;; be disjoint. K = 0 writes nothing but does not bypass argument validation.
(def v256_topk_rows_f32 ((x (ptr f32)) (xlen i64) (rows i64) (n i64) (k i64) (largest i64)
                        (vals (ptr f32 mut)) (vlen i64) (idx (ptr u64 mut)) (ilen i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? vals) (ptr-null? idx)
          (< rows 0) (> rows 1073741824) (< n 0) (> n 1073741824) (< k 0) (> k n)
          (< largest 0) (> largest 1) (< xlen 0) (< vlen 0) (< ilen 0)
          (< xlen (* rows n)) (< vlen (* rows k)) (< ilen (* rows k))
          (> (* rows k) 1152921504606846975)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr vals)) (c u64 (ptr-addr idx))
        (ab u64 (* (* rows n) 4)) (bb u64 (* (* rows k) 4)) (cb u64 (* (* rows k) 8)))
    (if (or (!= (call-leaf v256_topk_check_overlap a ab b bb) 0)
            (!= (call-leaf v256_topk_check_overlap a ab c cb) 0)
            (!= (call-leaf v256_topk_check_overlap b bb c cb) 0)) (return -1)))
  (if (= k 0) (return 0))
  (let ((r i64 0))
    (while (< r rows) (call-leaf vt-top-row x (* r n) n k largest vals idx (* r k)) (set! r (+ r 1))))
  (return 0))

;; Folded signed ordinal of a scalar bit pattern: unequal signed zeros collapse
;; to +0, and numeric order is exact, including infinities. NaNs rank high but
;; the scalar f64 threshold compare still excludes them.
(def- vt256-th-order ((bits i64)) -> i64
  (let ((u i64 (bit-and bits 4294967295)) (s i64 (if (> (bit-and bits 4294967295) 2147483648) 1 0)))
    (return (bit-xor (if (or (= u 0) (= u 2147483648)) 0 u) (if (= s 1) 2147483647 0)))))

;; Independent widened scalar fold: NaN never wins, so it stays the sentinel;
;; signed zeros tie and the first index is recovered by the index search.
(def- vt256-extreme-scalar ((x (ptr f32)) (n i64) (largest i64)) -> f32
  (let ((best f32 (if (= largest 1) (bits->f32 4286578688) (bits->f32 2139095040)))
        (i i64 0))
    (while (< i n)
      (let ((v f64 (f32->f64 (load-f32 x i))))
        (if (if (= largest 1) (= (f64-gt v (f32->f64 best)) 1) (= (f64-lt v (f32->f64 best)) 1))
            (set! best (load-f32 x i))))
      (set! i (+ i 1)))
    (return best)))

;; Wide fold. NaNs are scrubbed in integers (|v| > Inf) and replaced with the
;; relevant infinity, so an active FE_INVALID trap can never fire. Infinities
;; stay numeric. Partial tails are scalar. No call occurs with a live vector.
(def- vt256-extreme-wide ((x (ptr f32)) (n i64) (largest i64)) -> f32 (attrs avx2-fma)
  (let* ((acc f32x8 (if (= largest 1) (v256-set1-f32 (bits->f32 4286578688))
                                           (v256-set1-f32 (bits->f32 2139095040))))
         (j i64 0))
    (while (<= j (- n 8))
      (let* ((v f32x8 (v256-loadu-f32 x j))
             (ab f32x8 (v256-and-f32 v (v256-cast-i256->f32 (v256-set1-i32 2147483647))))
             (nm i32x8 (v256-cmpgt-i32 (v256-cast-f32->i256 ab) (v256-set1-i32 2139095040)))
             (nmf f32x8 (v256-cast-i256->f32 nm))
             (sel f32x8 (v256-or-f32 (v256-and-f32 nmf acc) (v256-andnot-f32 nmf v))))
        (set! acc (if (= largest 1) (v256-max-f32 acc sel) (v256-min-f32 acc sel))))
      (set! j (+ j 8)))
    (let ((cur f32 (v128-extract-f32 (v256-extractf128-f32 acc 0) 0)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 1)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 1)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 0) 1)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 2)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 2)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 0) 2)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 3)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 0) 3)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 0) 3)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 0)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 0)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 1) 0)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 1)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 1)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 1) 1)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 2)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 2)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 1) 2)))
      (if (if (= largest 1) (= (f64-gt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 3)) (f32->f64 cur)) 1)
              (= (f64-lt (f32->f64 (v128-extract-f32 (v256-extractf128-f32 acc 1) 3)) (f32->f64 cur)) 1))
          (set! cur (v128-extract-f32 (v256-extractf128-f32 acc 1) 3)))
      (while (< j n)
        (let ((v f64 (f32->f64 (load-f32 x j))))
          (if (if (= largest 1) (= (f64-gt v (f32->f64 cur)) 1) (= (f64-lt v (f32->f64 cur)) 1))
              (set! cur (load-f32 x j))))
        (set! j (+ j 1)))
      (return cur))))

;; First index whose widened value equals the vector extreme. If the row had
;; no numeric element, the extreme is the sentinel and the search finds
;; nothing, so the documented all-NaN answer is index 0.
(def- vt256-extreme-index ((x (ptr f32)) (n i64) (ext f32)) -> i64
  (let ((i i64 0) (ev f64 (f32->f64 ext)))
    (while (< i n)
      (if (= (f64-eq (f32->f64 (load-f32 x i)) ev) 1) (return i))
      (set! i (+ i 1)))
    (return 0)))

;; Validate one extreme selection: N must be at least one for a value to exist.
(def- vt256-extreme-valid ((x (ptr f32)) (xlen i64) (val (ptr f32 mut)) (vlen i64)
                                    (idx (ptr u64 mut)) (ilen i64) (n i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? val) (ptr-null? idx)
          (< n 1) (> n 1073741824) (< xlen n) (< vlen 1) (< ilen 1)) (return 0))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr val)) (c u64 (ptr-addr idx))
        (ab u64 (* n 4)) (bb u64 4) (cb u64 8))
    (if (or (!= (call-leaf v256_topk_check_overlap a ab b bb) 0)
            (!= (call-leaf v256_topk_check_overlap a ab c cb) 0)
            (!= (call-leaf v256_topk_check_overlap b bb c cb) 0)) (return 0)))
  (return 1))

;; Write val[0] = x[idx] bits and idx[0] = index for the extreme of one row.
(def- vt256-extreme ((x (ptr f32)) (xlen i64) (val (ptr f32 mut)) (vlen i64)
                      (idx (ptr u64 mut)) (ilen i64) (n i64) (largest i64)) -> i64
  (if (= (call-leaf vt256-extreme-valid x xlen val vlen idx ilen n) 0) (return -1))
  (let ((ext f32 (if (cpu-has-avx2-fma) (call-leaf vt256-extreme-wide x n largest)
                                            (call-leaf vt256-extreme-scalar x n largest))))
    (let ((ix i64 (call-leaf vt256-extreme-index x n ext)))
      (put-f32! val 0 (load-f32 x ix)) (put-u64! idx 0 ix)))
  (return 0))

;; val[0] = maximum of the row, idx[0] = lowest index attaining it.
;; The result value keeps x[idx]'s original bits, so a -0.0 maximum stays -0.0.
(def v256_argmax_f32 ((x (ptr f32)) (xlen i64) (val (ptr f32 mut)) (vlen i64)
                      (idx (ptr u64 mut)) (ilen i64) (n i64)) -> i64
  (return (call-leaf vt256-extreme x xlen val vlen idx ilen n 1)))

;; val[0] = minimum of the row, idx[0] = lowest index attaining it.
;; The result value keeps x[idx]'s original bits, so a -0.0 minimum stays -0.0.
(def v256_argmin_f32 ((x (ptr f32)) (xlen i64) (val (ptr f32 mut)) (vlen i64)
                      (idx (ptr u64 mut)) (ilen i64) (n i64)) -> i64
  (return (call-leaf vt256-extreme x xlen val vlen idx ilen n 0)))

;; Wide one-pass predicate: integer ordinal compare gives candidates that are
;; exact for every numeric input, including signed zeros and infinities, and
;; the scalar widened threshold compare decides each candidate. No call occurs
;; with a live vector. Partial tails are scalar.
(def- vt256-threshold-wide ((x (ptr f32)) (n i64) (thr f32) (out (ptr f32 mut)) (o i64)) -> i64 (attrs avx2-fma)
  (let* ((tv f64 (f32->f64 thr))
         (ord i64 (bit-and (- (bit-xor (call-leaf vt256-th-order (f32->bits thr)) 2147483648) 1) 4294967295))
         (ktm1 i64 (bit-xor ord 2147483648))
         (tvec i32x8 (v256-set1-i32 ktm1))
         (infv f32x8 (v256-cast-i256->f32 (v256-set1-i32 2147483647)))
         (tn i64 (if (= (f64-ne tv tv) 1) 1 0))
         (j i64 0) (c i64 o))
    (while (<= j (- n 8))
      (let* ((v f32x8 (v256-loadu-f32 x j))
             (ab f32x8 (v256-and-f32 v infv))
             (u4 i64x4 (v256-cast-f32->i256 v))
             (m1 i32x8 (v256-mullo-i32 (v256-srli-i32 u4 31) (v256-set1-i32 2147483647)))
             (sk i32x8 (v256-xor-i256 u4 m1))
             (ab4 i64x4 (v256-cast-f32->i256 ab))
             (zg i32x8 (v256-cmpgt-i32 ab4 (v256-set1-i32 0)))
             (z1 i32x8 (v256-sub-i32 (v256-set1-i32 0) zg))
             (skz i32x8 (v256-mullo-i32 sk z1))
             (cand i32x8 (v256-cmpgt-i32 skz tvec))
             (mf f32x8 (v256-cast-i256->f32 cand))
             (mb i64 (v256-movemask-f32 mf))
             (nm i32x8 (v256-cmpgt-i32 ab4 (v256-set1-i32 2139095040)))
             (nmf f32x8 (v256-cast-i256->f32 nm))
             (nmask i64 (v256-movemask-f32 nmf))
             (k i64 0))
        (if (and (= mb 255) (= tn 0) (= nmask 0))
          (progn (v256-storeu-f32 out c v) (set! c (+ c 8)))
          (while (< k 8)
            (if (!= (bit-and mb (shl 1 k)) 0)
              (let ((val f32 (load-f32 x (+ j k))))
                (if (= (f64-ge (f32->f64 val) tv) 1) (progn (put-f32! out c val) (set! c (+ c 1))))))
            (set! k (+ k 1))))
        (set! j (+ j 8))))
    (while (< j n)
      (let ((val f32 (load-f32 x j)))
        (if (= (f64-ge (f32->f64 val) tv) 1) (progn (put-f32! out c val) (set! c (+ c 1)))))
      (set! j (+ j 1)))
    (return c)))

;; Independent widened scalar selection.
(def- vt256-threshold-scalar ((x (ptr f32)) (n i64) (thr f32) (out (ptr f32 mut)) (o i64)) -> i64
  (let ((i i64 0) (c i64 o) (tv f64 (f32->f64 thr)))
    (while (< i n)
      (let ((v f32 (load-f32 x i)))
        (if (= (f64-ge (f32->f64 v) tv) 1) (progn (put-f32! out c v) (set! c (+ c 1)))))
      (set! i (+ i 1)))
    (return c)))

;; Copy every v >= thr, preserving input order and original bits. Returns the
;; number of values copied, or -1 for an invalid call before any write.
(def v256_threshold_select_f32 ((x (ptr f32)) (xlen i64) (thr f32)
                                 (out (ptr f32 mut)) (olen i64) (n i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? out)
          (< n 0) (> n 1073741824) (< xlen n) (< olen n)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr out)) (ab u64 (* n 4)))
    (if (!= (call-leaf v256_topk_check_overlap a ab b ab) 0) (return -1)))
  (if (cpu-has-avx2-fma) (return (call-leaf vt256-threshold-wide x n thr out 0))
      (return (call-leaf vt256-threshold-scalar x n thr out 0))))
