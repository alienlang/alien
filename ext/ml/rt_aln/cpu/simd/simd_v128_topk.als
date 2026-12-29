;;; Freestanding ANN scans and deterministic selection. Baseline x86-64 SSE2
;;; and AArch64 NEON; the caller enables FP/SIMD and owns the dispatch token.
;;; SIMD starts at 12 elements for L2/IP and 16 for cosine and extrema
;;; (including Top-1). Thresholds were measured on x86-64 only and were not
;;; tuned on AArch64 hardware.
;;; Build with --allow-fp-simd --verify-ir. No heap, libc, or mutable globals.
;;; All lengths count elements; dimensions are in [0, 2^30]. The caller supplies
;;; naturally aligned, accessible spans even for unused capacity. All pointers
;;; must be nonnull. Complete declared spans must not wrap; a writable span
;;; must not overlap any other span, even if the overlapping capacity is unused.
;;; Read-only query and database spans may alias. Invalid calls do not access
;;; memory. Empty scans write nothing for N=0 and N positive zeros for D=0.
;;;
;;; Selection: numeric values precede all NaNs in either direction, signed zeros
;;; tie, and ties go to the lowest index (also for all-NaN input). Selected bits
;;; are copied unchanged. Ordering uses integer operations, so even sNaNs do
;;; not raise FP exceptions and subnormal ordering does not depend on FP mode.
;;; Scans: f32 blocks of at most 128 elements, f64 tails and block totals.
;;; With masked exceptions, nonfinite or near-overflow L2/IP totals and tiny,
;;; huge, or nonfinite cosine norms are recomputed in f64. NaN propagates, even
;;; against a zero vector; otherwise a zero cosine norm gives +0. Scan NaN
;;; payloads and signed zeros are not promised, nor is bitwise SIMD/scalar
;;; parity. Error is normwise, not relative to cancellation. Assumes nearest
;;; rounding and gradual underflow. Scan arithmetic (including speculative
;;; f32 work before recomputation) can raise FP exceptions if traps are enabled.

;; Construct a caller-owned token: the host passes nonzero for ALIEN_NO_SIMD=1.
(def v128_topk_init ((off i64)) -> i64
  (return (if (= off 0) 1 0)))

;; Only the enabled token selects the baseline vector kernels.
(def v128_topk_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Half-open byte ranges with representable endpoints, checked before emptiness.
(def v128_topk_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- 0xffffffffffffffff a)) (u> bn (- 0xffffffffffffffff b))) (return -1))
  (return (if (and (!= an 0) (!= bn 0) (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Convert remaining address space to elements, never the untrusted length to
;; bytes, until this check succeeds. Unsigned comparison also rejects n < 0.
(def- vt-fits ((a u64) (n i64) (shift i64)) -> i64
  (return (if (and (!= a 0) (u<= n (shr (- 0xffffffffffffffff a) shift))) 1 0)))

;; Validate declared capacities, not just the active scan products.
(def- vt-scan-valid ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                     (db (ptr f32)) (dblen i64) (n i64) (d i64)) -> i64
  (if (or (u> n 1073741824) (u> d 1073741824)
          (< olen n) (< qlen d) (< dblen (* n d))) (return 0))
  (let ((o u64 (ptr-addr out)) (a u64 (ptr-addr q)) (b u64 (ptr-addr db)))
    (if (or (= (call-leaf vt-fits o olen 2) 0) (= (call-leaf vt-fits a qlen 2) 0)
            (= (call-leaf vt-fits b dblen 2) 0)) (return 0))
    (return (if (and (= (call-leaf v128_topk_check_overlap o (* olen 4) a (* qlen 4)) 0)
                     (= (call-leaf v128_topk_check_overlap o (* olen 4) b (* dblen 4)) 0)) 1 0))))

;; Classify arithmetic results without an ordered FP compare on a NaN.
(def- vt-is-nan ((x f64)) -> i64
  (return (if (u> (bit-and (f64->bits x) 0x7fffffffffffffff) 0x7ff0000000000000) 1 0)))

;; Both scan paths use the same f64 cosine denominator and zero-norm rules.
(def- vt-cos-result ((dot f64) (qn f64) (dn f64)) -> f32
  (if (or (= (call-leaf vt-is-nan dot) 1) (= (call-leaf vt-is-nan qn) 1)
          (= (call-leaf vt-is-nan dn) 1)) (return (bits->f32 0x7fc00000)))
  (if (or (= (f64-eq qn 0.0) 1) (= (f64-eq dn 0.0) 1)) (return 0.0))
  (return (f64->f32 (f64/ dot (f64* (f64-sqrt qn) (f64-sqrt dn))))))

;; Full scalar row: widen before arithmetic, including on the overflow fallback.
(def- vt-scalar ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32
  (let ((i i64 0) (sum f64 0.0) (qn f64 0.0) (dn f64 0.0))
    (while (< i d)
      (let ((a f64 (f32->f64 (load-f32 q i))) (b f64 (f32->f64 (load-f32 db (+ off i)))))
        (if (= mode 0)
          (let ((v f64 (f64- a b))) (set! sum (f64+ sum (f64* v v))))
          (set! sum (f64+ sum (f64* a b))))
        (if (= mode 2)
          (progn (set! qn (f64+ qn (f64* a a))) (set! dn (f64+ dn (f64* b b))))))
      (set! i (+ i 1)))
    (if (= mode 2) (return (call-leaf vt-cos-result sum qn dn)))
    (return (f64->f32 sum))))

;; Unaligned vector loads only for complete blocks; the last 0..3 elements are
;; accumulated in f64. Separate mul/add keeps the same arithmetic on SSE2/NEON.
(def- vt-vector ((q (ptr f32)) (db (ptr f32)) (off i64) (d i64) (mode i64)) -> f32
  (let ((j i64 0) (full i64 (bit-and d -4)) (sum f64 0.0) (qn f64 0.0) (dn f64 0.0))
    (while (< j full)
      (let ((end i64 (if (< (+ j 128) full) (+ j 128) full))
            (s v128 (v128-splat-f32 0.0)) (aq v128 (v128-splat-f32 0.0)) (ab v128 (v128-splat-f32 0.0)))
        (while (< j end)
          (let ((a v128 (load-v128-f32 q j)) (b v128 (load-v128-f32 db (+ off j))))
            (if (= mode 0)
              (let ((v v128 (v128-f32x4-sub a b))) (set! s (v128-f32x4-add s (v128-f32x4-mul v v))))
              (set! s (v128-f32x4-add s (v128-f32x4-mul a b))))
            (if (= mode 2)
              (progn (set! aq (v128-f32x4-add aq (v128-f32x4-mul a a)))
                     (set! ab (v128-f32x4-add ab (v128-f32x4-mul b b))))))
          (set! j (+ j 4)))
        (set! sum (f64+ sum (f32->f64 (v128-reduce-add-f32 s))))
        (if (= mode 2)
          (progn (set! qn (f64+ qn (f32->f64 (v128-reduce-add-f32 aq))))
                 (set! dn (f64+ dn (f32->f64 (v128-reduce-add-f32 ab))))))))
    (while (< j d)
      (let ((a f64 (f32->f64 (load-f32 q j))) (b f64 (f32->f64 (load-f32 db (+ off j)))))
        (if (= mode 0)
          (let ((v f64 (f64- a b))) (set! sum (f64+ sum (f64* v v))))
          (set! sum (f64+ sum (f64* a b))))
        (if (= mode 2)
          (progn (set! qn (f64+ qn (f64* a a))) (set! dn (f64+ dn (f64* b b))))))
      (set! j (+ j 1)))
    (if (= mode 2)
      (progn
        (if (and (= (call-leaf vt-is-nan qn) 0) (= (call-leaf vt-is-nan dn) 0)
                 (= (f64-ge qn 1e-25) 1) (= (f64-le qn 1e35) 1)
                 (= (f64-ge dn 1e-25) 1) (= (f64-le dn 1e35) 1))
          (return (call-leaf vt-cos-result sum qn dn)))
        (return (call-leaf vt-scalar q db off d mode))))
    ;; The margin also avoids basing the overflow decision on f32 rounding
    ;; near FLT_MAX. The unsigned bit test includes both infinities and NaNs.
    (if (u>= (bit-and (f64->bits sum) 0x7fffffffffffffff) (f64->bits 3.4028e38))
      (return (call-leaf vt-scalar q db off d mode)))
    (return (f64->f32 sum))))

;; Dispatch shorter rows to scalar. D=0 does not read either input.
(def- vt-scan ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
               (db (ptr f32)) (dblen i64) (n i64) (d i64) (mode i64) (simd i64)) -> i64
  (if (= (call-leaf vt-scan-valid out olen q qlen db dblen n d) 0) (return -1))
  (let ((i i64 0) (wide i64 (if (and (= simd 1) (>= d (if (= mode 2) 16 12))) 1 0)))
    (while (< i n)
      (put-f32! out i (if (= wide 1) (call-leaf vt-vector q db (* i d) d mode)
                       (call-leaf vt-scalar q db (* i d) d mode)))
      (set! i (+ i 1))))
  (return 0))

;; Squared Euclidean distance to each contiguous database row.
(def v128_batch_l2_sq_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                          (db (ptr f32)) (dblen i64) (n i64) (d i64) (simd i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 0 simd)))

;; Inner product with each contiguous database row.
(def v128_batch_ip_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                       (db (ptr f32)) (dblen i64) (n i64) (d i64) (simd i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 1 simd)))

;; Cosine similarity to each contiguous database row.
(def v128_batch_cosine_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64)
                           (db (ptr f32)) (dblen i64) (n i64) (d i64) (simd i64)) -> i64
  (return (call-leaf vt-scan out olen q qlen db dblen n d 2 simd)))

;; Larger composite keys win. The high word sorts IEEE values and the low
;; word makes the lowest index win, independently of lane or traversal order.
(def- vt-key ((bits i64) (i i64) (largest i64)) -> u64
  (let ((mag i64 (bit-and bits 0x7fffffff)) (key i64 0))
    (if (<= mag 0x7f800000)
      (progn
        (if (= mag 0) (set! bits 0))
        (set! key (if (< bits 0x80000000) (bit-or bits 0x80000000) (bit-xor bits 0xffffffff)))
        (if (= largest 0) (set! key (bit-xor key 0xffffffff)))))
    (return (bit-or (shl key 32) (- 0xffffffff i)))))

;; Full blocks: track four lane winners using signed integer ordering (the
;; scalar high word biased by INT32_MIN). Strict comparison keeps lane ties.
(def- vt-lanes ((x (ptr f32)) (off i64) (full i64) (largest i64)) -> u64
  ;; Byte add with zero reinterprets integer lanes for the bytewise bit ops.
  (let* ((zero v128 (v128-splat-u8 0)) (ones v128 (v128-splat-u8 255))
         (mag v128 (v128-i8x16-add (v128-splat-i32 0x7fffffff) zero)) (inf v128 (v128-splat-i32 0x7f800000))
         (bottom v128 (v128-i8x16-add (v128-splat-i32 0x80000000) zero))
         (flip v128 (v128-splat-u8 (* 255 (- 1 largest))))
         (step v128 (v128-splat-i32 4)) (score v128 bottom) (i i64 0)
         (at v128 (v128-insert-i32 (v128-insert-i32 (v128-insert-i32 zero 1 1) 2 2) 3 3))
         (where v128 (v128-i8x16-add at zero)))
    (while (< i full)
      (let* ((v v128 (load-v128-u8 x (+ off i))) (absbits v128 (v128-u8x16-and v mag))
             (nan v128 (v128-i8x16-add (v128-i32x4-gt absbits inf) zero))
             (z v128 (v128-i8x16-add (v128-i32x4-eq absbits zero) zero))
             (bits v128 (v128-u8x16-and v (v128-u8x16-xor z ones)))
             (sign v128 (v128-u8x16-and (v128-i8x16-add (v128-i32x4-ashr bits 31) zero) mag))
             (numeric v128 (v128-u8x16-xor (v128-u8x16-xor bits sign) flip))
             (key v128 (v128-u8x16-xor numeric (v128-u8x16-and nan (v128-u8x16-xor numeric bottom))))
             (pick v128 (v128-i8x16-add (v128-i32x4-gt key score) zero)))
        (set! score (v128-u8x16-xor score (v128-u8x16-and pick (v128-u8x16-xor score key))))
        (set! where (v128-u8x16-xor where (v128-u8x16-and pick (v128-u8x16-xor where (v128-i8x16-add at zero))))))
      (set! at (v128-i32x4-add at step))
      (set! i (+ i 4)))
    (let ((i0 i64 (v128-extract-i32 where 0)) (i1 i64 (v128-extract-i32 where 1))
          (i2 i64 (v128-extract-i32 where 2)) (i3 i64 (v128-extract-i32 where 3)))
      (let ((k0 u64 (call-leaf vt-key (f32->bits (load-f32 x (+ off i0))) i0 largest))
            (k1 u64 (call-leaf vt-key (f32->bits (load-f32 x (+ off i1))) i1 largest))
            (k2 u64 (call-leaf vt-key (f32->bits (load-f32 x (+ off i2))) i2 largest))
            (k3 u64 (call-leaf vt-key (f32->bits (load-f32 x (+ off i3))) i3 largest)))
        (let ((lo u64 (if (u> k0 k1) k0 k1)) (hi u64 (if (u> k2 k3) k2 k3)))
          (return (if (u> lo hi) lo hi)))))))

;; Called only for nonempty rows; handle short rows and vector tails in scalar order.
(def- vt-first ((x (ptr f32)) (off i64) (n i64) (largest i64) (simd i64)) -> i64
  (let* ((full i64 (if (and (= simd 1) (>= n 16)) (bit-and n -4) 0)) (i i64 full)
         (winner u64 (if (> full 0) (call-leaf vt-lanes x off full largest) 0)))
    (while (< i n)
      (let ((key u64 (call-leaf vt-key (f32->bits (load-f32 x (+ off i))) i largest)))
        (if (u> key winner) (set! winner key)))
      (set! i (+ i 1)))
    (return (- 0xffffffff (bit-and winner 0xffffffff)))))

;; An extremum writes one f32. Rejection and empty calls both return -1.
(def- vt-arg ((x (ptr f32)) (xlen i64) (n i64) (best (ptr f32 mut)) (simd i64) (largest i64)) -> i64
  (if (or (u> n 1073741824) (< xlen n)) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr best)))
    (if (or (= (call-leaf vt-fits a xlen 2) 0) (= (call-leaf vt-fits b 1 2) 0)) (return -1))
    (if (!= (call-leaf v128_topk_check_overlap a (* xlen 4) b 4) 0) (return -1)))
  (if (= n 0) (return -1))
  (let ((i i64 (call-leaf vt-first x 0 n largest simd)))
    (put-f32! best 0 (load-f32 x i))
    (return i)))

;; Return the first maximum index and copy the exact input value to best.
(def v128_argmax_f32 ((x (ptr f32)) (xlen i64) (n i64) (best (ptr f32 mut)) (simd i64)) -> i64
  (return (call-leaf vt-arg x xlen n best simd 1)))

;; Return the first minimum index and copy the exact input value to best.
(def v128_argmin_f32 ((x (ptr f32)) (xlen i64) (n i64) (best (ptr f32 mut)) (simd i64)) -> i64
  (return (call-leaf vt-arg x xlen n best simd 0)))

;; Sift a min-heap of composite keys whose root is the worst retained value.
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

;; O(N log K + K log K) with no scratch outside the K index slots. Heap-sort
;; puts the best keys first; then decode indices and copy the original bits.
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
      (let ((ix i64 (- 0xffffffff (bit-and (load-u64 idx (+ off i)) 0xffffffff))))
        (put-u64! idx (+ off i) ix) (put-f32! vals (+ off i) (load-f32 x (+ xo ix))))
      (set! i (+ i 1)))
    (return 0)))

;; Sorted Top-K per row. K=1 shares the SIMD extremum; K>1 uses the scalar heap.
;; K=0 or rows=0 writes nothing after validating every declared span.
(def v128_topk_rows_f32 ((x (ptr f32)) (xlen i64) (rows i64) (n i64) (k i64) (largest i64)
                        (vals (ptr f32 mut)) (vlen i64) (idx (ptr u64 mut)) (ilen i64) (simd i64)) -> i64
  (if (or (u> rows 1073741824) (u> n 1073741824) (u> k n) (u> largest 1)
          (< xlen (* rows n)) (< vlen (* rows k)) (< ilen (* rows k))) (return -1))
  (let ((a u64 (ptr-addr x)) (b u64 (ptr-addr vals)) (c u64 (ptr-addr idx)))
    (if (or (= (call-leaf vt-fits a xlen 2) 0) (= (call-leaf vt-fits b vlen 2) 0)
            (= (call-leaf vt-fits c ilen 3) 0)) (return -1))
    (let ((ab u64 (* xlen 4)) (bb u64 (* vlen 4)) (cb u64 (* ilen 8)))
      (if (or (!= (call-leaf v128_topk_check_overlap a ab b bb) 0)
              (!= (call-leaf v128_topk_check_overlap a ab c cb) 0)
              (!= (call-leaf v128_topk_check_overlap b bb c cb) 0)) (return -1))))
  (if (= k 0) (return 0))
  (let ((r i64 0))
    (while (< r rows)
      (if (= k 1)
        (let ((i i64 (call-leaf vt-first x (* r n) n largest simd)))
          (put-u64! idx r i) (put-f32! vals r (load-f32 x (+ (* r n) i))))
        (call-leaf vt-top-row x (* r n) n k largest vals idx (* r k)))
      (set! r (+ r 1))))
  (return 0))
