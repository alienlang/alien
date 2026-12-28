;;; Freestanding ANN scans and deterministic Top-K, with no libc or heap.
;;; Build for x86-64-linux with --allow-fp-simd --verify-ir at -O1 or -O2.
;;; All lengths count elements. Every pointer must be nonnull, including empty
;;; calls. Dimensions are in [0, 2^30]; invalid calls return -1 before writes.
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

;; Unsigned half-open byte ranges: -1 for wrapping spans, 1 for overlap, 0
;; for disjoint spans. Empty spans never overlap, but still may not wrap.
(def v512_topk_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- 0xffffffffffffffff a)) (u> bn (- 0xffffffffffffffff b))) (return -1))
  (return (if (and (!= an 0) (!= bn 0) (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Validate all scan arguments before dispatch or empty-work exits. The maximum
;; N*D*4 is 2^62 bytes, so the element and byte products cannot overflow.
(def- vt-scan-valid ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                     (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? q) (ptr-null? db)
          (< n 0) (> n 1073741824) (< d 0) (> d 1073741824)
          (< olen 0) (< qlen 0) (< dblen 0) (< olen n) (< qlen d) (< dblen (* n d))) (return 0))
  (let ((o u64 (ptr-addr out)) (a u64 (ptr-addr q)) (b u64 (ptr-addr db))
        (ob u64 (* n 4)) (qb u64 (* d 4)) (bb u64 (* (* n d) 4)))
    (if (or (!= (call-leaf v512_topk_check_overlap o ob a qb) 0)
            (!= (call-leaf v512_topk_check_overlap o ob b bb) 0)
            (< (call-leaf v512_topk_check_overlap a qb b bb) 0)) (return 0)))
  (return 1))

;; Independent widened scalar row: mode 0 squared L2, 1 inner product, 2 cosine.
;; NaN is checked before zero norms, so zero cannot hide a NaN operand.
(def- vt-row-scalar ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32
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
;; Blocks of at most 1024 elements widen to f64; only final tails are masked.
(def- vt-four ((out (ptr f32 mut)) (q (ptr f32)) (db (ptr f32))
               (row i64) (d i64) (mode i64)) -> i64 (attrs avx512)
  (let* ((a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32))
         (a2 f32x16 (v512-setzero-f32)) (a3 f32x16 (v512-setzero-f32))
         (o0 i64 (* row d)) (o1 i64 (+ o0 d)) (o2 i64 (+ o1 d)) (o3 i64 (+ o2 d)) (j i64 0)
         (t0 f64 0.0) (t1 f64 0.0) (t2 f64 0.0) (t3 f64 0.0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 1024) d) (+ j 1024) d)))
    (set! a0 (v512-setzero-f32)) (set! a1 (v512-setzero-f32))
    (set! a2 (v512-setzero-f32)) (set! a3 (v512-setzero-f32))
    (while (<= j (- end 16))
      (let ((v f32x16 (v512-loadu-f32 q j)))
        (if (= mode 0)
          (progn
            (let ((x f32x16 (v512-sub-f32 v (v512-loadu-f32 db (+ o0 j))))) (set! a0 (v512-fmadd-f32 x x a0)))
            (let ((x f32x16 (v512-sub-f32 v (v512-loadu-f32 db (+ o1 j))))) (set! a1 (v512-fmadd-f32 x x a1)))
            (let ((x f32x16 (v512-sub-f32 v (v512-loadu-f32 db (+ o2 j))))) (set! a2 (v512-fmadd-f32 x x a2)))
            (let ((x f32x16 (v512-sub-f32 v (v512-loadu-f32 db (+ o3 j))))) (set! a3 (v512-fmadd-f32 x x a3))))
          (progn
            (set! a0 (v512-fmadd-f32 v (v512-loadu-f32 db (+ o0 j)) a0))
            (set! a1 (v512-fmadd-f32 v (v512-loadu-f32 db (+ o1 j)) a1))
            (set! a2 (v512-fmadd-f32 v (v512-loadu-f32 db (+ o2 j)) a2))
            (set! a3 (v512-fmadd-f32 v (v512-loadu-f32 db (+ o3 j)) a3)))))
      (set! j (+ j 16)))
    (if (< j end)
      (let* ((mask i64 (- (shl 1 (- end j)) 1)) (v f32x16 (v512-maskz-loadu-f32 mask q j)))
        (if (= mode 0)
          (progn
            (let ((x f32x16 (v512-sub-f32 v (v512-maskz-loadu-f32 mask db (+ o0 j))))) (set! a0 (v512-fmadd-f32 x x a0)))
            (let ((x f32x16 (v512-sub-f32 v (v512-maskz-loadu-f32 mask db (+ o1 j))))) (set! a1 (v512-fmadd-f32 x x a1)))
            (let ((x f32x16 (v512-sub-f32 v (v512-maskz-loadu-f32 mask db (+ o2 j))))) (set! a2 (v512-fmadd-f32 x x a2)))
            (let ((x f32x16 (v512-sub-f32 v (v512-maskz-loadu-f32 mask db (+ o3 j))))) (set! a3 (v512-fmadd-f32 x x a3))))
          (progn
            (set! a0 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask db (+ o0 j)) a0))
            (set! a1 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask db (+ o1 j)) a1))
            (set! a2 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask db (+ o2 j)) a2))
            (set! a3 (v512-fmadd-f32 v (v512-maskz-loadu-f32 mask db (+ o3 j)) a3))))))
    (set! j end)
    (if (<= d 1024)
      (progn
        (put-f32! out row (v512-reduce-add-f32 a0))
        (put-f32! out (+ row 1) (v512-reduce-add-f32 a1))
        (put-f32! out (+ row 2) (v512-reduce-add-f32 a2))
        (put-f32! out (+ row 3) (v512-reduce-add-f32 a3))
        (return 0)))
    (set! t0 (f64+ t0 (f32->f64 (v512-reduce-add-f32 a0))))
    (set! t1 (f64+ t1 (f32->f64 (v512-reduce-add-f32 a1))))
    (set! t2 (f64+ t2 (f32->f64 (v512-reduce-add-f32 a2))))
    (set! t3 (f64+ t3 (f32->f64 (v512-reduce-add-f32 a3))))))
    (put-f32! out row (f64->f32 t0))
    (put-f32! out (+ row 1) (f64->f32 t1))
    (put-f32! out (+ row 2) (f64->f32 t2))
    (put-f32! out (+ row 3) (f64->f32 t3)))
  (return 0))

;; Short streaming rows use the same vector order and mask as the four-row tile.
;; The dispatcher limits this unflushed leaf to D <= 1024.
(def- vt-one ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32 (attrs avx512)
  (let ((acc f32x16 (v512-setzero-f32)) (j i64 0))
    (while (<= j (- d 16))
      (let ((a f32x16 (v512-loadu-f32 q j)) (b f32x16 (v512-loadu-f32 db (+ off j))))
        (if (= mode 0)
          (let ((x f32x16 (v512-sub-f32 a b))) (set! acc (v512-fmadd-f32 x x acc)))
          (set! acc (v512-fmadd-f32 a b acc))))
      (set! j (+ j 16)))
    (if (< j d)
      (let* ((mask i64 (- (shl 1 (- d j)) 1))
             (a f32x16 (v512-maskz-loadu-f32 mask q j)) (b f32x16 (v512-maskz-loadu-f32 mask db (+ off j))))
        (if (= mode 0)
          (let ((x f32x16 (v512-sub-f32 a b))) (set! acc (v512-fmadd-f32 x x acc)))
          (set! acc (v512-fmadd-f32 a b acc)))))
    (return (v512-reduce-add-f32 acc))))

;; Long rows use the same 1024-element blocks and lane reduction as four-row tiles.
;; No call occurs with a live vector, and only the final partial block is masked.
(def- vt-long ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32 (attrs avx512)
  (let ((total f64 0.0) (j i64 0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 1024) d) (+ j 1024) d)) (acc f32x16 (v512-setzero-f32)))
        (while (<= j (- end 16))
          (let ((a f32x16 (v512-loadu-f32 q j)) (b f32x16 (v512-loadu-f32 db (+ off j))))
            (if (= mode 0)
              (let ((x f32x16 (v512-sub-f32 a b))) (set! acc (v512-fmadd-f32 x x acc)))
              (set! acc (v512-fmadd-f32 a b acc))))
          (set! j (+ j 16)))
        (if (< j end)
          (let* ((mask i64 (- (shl 1 (- end j)) 1))
                 (a f32x16 (v512-maskz-loadu-f32 mask q j)) (b f32x16 (v512-maskz-loadu-f32 mask db (+ off j))))
            (if (= mode 0)
              (let ((x f32x16 (v512-sub-f32 a b))) (set! acc (v512-fmadd-f32 x x acc)))
              (set! acc (v512-fmadd-f32 a b acc)))
            (set! j end)))
        (set! total (f64+ total (f32->f64 (v512-reduce-add-f32 acc))))))
    (return (f64->f32 total))))

;; Cosine bounds all three sums before widening the denominator. Tiny,
;; overflowing, or nonfinite totals are recomputed after all vectors are dead.
(def- vt-cosine ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64)) -> f32 (attrs avx512)
  (let ((dot f64 0.0) (qn f64 0.0) (dn f64 0.0))
    (let ((j i64 0) (block i64 (if (<= d 1024) 1024 256)))
      (while (< j d)
        (let ((end i64 (if (< (+ j block) d) (+ j block) d))
              (a0 f32x16 (v512-setzero-f32)) (a1 f32x16 (v512-setzero-f32))
              (a2 f32x16 (v512-setzero-f32)))
      (while (<= j (- end 16))
        (let ((a f32x16 (v512-loadu-f32 q j)) (b f32x16 (v512-loadu-f32 db (+ off j))))
          (set! a0 (v512-fmadd-f32 a b a0)) (set! a1 (v512-fmadd-f32 a a a1)) (set! a2 (v512-fmadd-f32 b b a2)))
        (set! j (+ j 16)))
      (if (< j end)
        (let* ((mask i64 (- (shl 1 (- end j)) 1))
               (a f32x16 (v512-maskz-loadu-f32 mask q j)) (b f32x16 (v512-maskz-loadu-f32 mask db (+ off j))))
          (set! a0 (v512-fmadd-f32 a b a0)) (set! a1 (v512-fmadd-f32 a a a1)) (set! a2 (v512-fmadd-f32 b b a2))
          (set! j end)))
      (set! dot (f64+ dot (f32->f64 (v512-reduce-add-f32 a0))))
      (set! qn (f64+ qn (f32->f64 (v512-reduce-add-f32 a1))))
      (set! dn (f64+ dn (f32->f64 (v512-reduce-add-f32 a2)))))))
    (if (not (and (= (f64-ge qn 1e-25) 1) (= (f64-le qn 1e35) 1)
                  (= (f64-ge dn 1e-25) 1) (= (f64-le dn 1e35) 1)))
      (return (call-leaf vt-row-scalar q db off d 2)))
    (return (f64->f32 (f64/ dot (f64* (f64-sqrt qn) (f64-sqrt dn)))))))

;; Use four-row query reuse in cache and for D < 128; stream one row when
;; D >= 128 and database bytes >= 16 MiB. Both kernels produce identical bits.
;; Nonfinite L2/IP sums are redone in f64, including finite products > FLT_MAX.
(def- vt-scan ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
               (db (ptr f32)) (dblen i64) (n i64) (d i64) (mode i64)) -> i64
  (if (= (call-leaf vt-scan-valid out olen q qlen db dblen n d) 0) (return -1))
  (let ((i i64 0))
    (if (and (> d 4) (cpu-has-avx512))
      (progn
        (if (!= mode 2)
          (progn
            (if (not (and (>= d 128) (>= (* (* n d) 4) 16777216)))
              (while (<= i (- n 4)) (call-leaf vt-four out q db i d mode) (set! i (+ i 4))))
            (while (< i n)
              (put-f32! out i (if (<= d 1024) (call-leaf vt-one q db (* i d) d mode)
                                (call-leaf vt-long q db (* i d) d mode)))
              (set! i (+ i 1)))
            (set! i 0)
            (while (< i n)
              (if (= (bit-and (f32->bits (load-f32 out i)) 2139095040) 2139095040)
                (put-f32! out i (call-leaf vt-row-scalar q db (* i d) d mode)))
              (set! i (+ i 1))))
          (while (< i n) (put-f32! out i (call-leaf vt-cosine q db (* i d) d)) (set! i (+ i 1)))))
      (while (< i n) (put-f32! out i (call-leaf vt-row-scalar q db (* i d) d mode)) (set! i (+ i 1))))
    (return 0)))

;; out[i] = squared Euclidean distance from q to contiguous database row i.
(def v512_batch_l2_sq_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                          (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 0)))

;; out[i] = inner product of q with contiguous database row i.
(def v512_batch_ip_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                       (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 1)))

;; out[i] = cosine similarity. Zero norms give +0 unless an operand yields NaN.
(def v512_batch_cosine_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                           (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 2)))

;; Feature diagnostic for callers and tests; never use a contract leaf directly.
(def v512_topk_has_avx512 () -> i64 (return (if (cpu-has-avx512) 1 0)))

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
(def v512_topk_rows_f32 ((x (ptr f32)) (xlen i64) (rows i64) (n i64) (k i64) (largest i64)
                        (vals (ptr f32 mut)) (vlen i64) (idx (ptr u64 mut)) (ilen i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? vals) (ptr-null? idx)
          (< rows 0) (> rows 1073741824) (< n 0) (> n 1073741824) (< k 0) (> k n)
          (< largest 0) (> largest 1) (< xlen 0) (< vlen 0) (< ilen 0)
          (< xlen (* rows n)) (< vlen (* rows k)) (< ilen (* rows k))
          (> (* rows k) 1152921504606846975)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr vals)) (c u64 (ptr-addr idx))
        (ab u64 (* (* rows n) 4)) (bb u64 (* (* rows k) 4)) (cb u64 (* (* rows k) 8)))
    (if (or (!= (call-leaf v512_topk_check_overlap a ab b bb) 0)
            (!= (call-leaf v512_topk_check_overlap a ab c cb) 0)
            (!= (call-leaf v512_topk_check_overlap b bb c cb) 0)) (return -1)))
  (if (= k 0) (return 0))
  (let ((r i64 0))
    (while (< r rows) (call-leaf vt-top-row x (* r n) n k largest vals idx (* r k)) (set! r (+ r 1))))
  (return 0))
