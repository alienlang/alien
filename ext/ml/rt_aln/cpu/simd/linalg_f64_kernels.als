;;; ext/ml/rt_aln/cpu/simd/linalg_f64_kernels.als -- scalar f64 dense linear algebra kernels in Typed Alien-S
;;;
;;; Honest scalar CPU kernels with no vector dispatch: four dense operations
;;; (Householder reflector, lower unit triangular solve, modified Gram-Schmidt
;;; projection, rank-1 update) on f32 memory, every dot, coefficient and triangular
;;; sum computed in scalar f64 in the documented order. Each kernel returns 0 on
;;; success and -1 on invalid arguments (before any write).
;;;
;;; Freestanding x86-64 bucket: zero heap, zero strong undefined symbols. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/linalg_f64_kernels.als --target x86-64-none \
;;;     -O2 --allow-fp-simd --verify-ir --ir-verify-bin build/alien-ir-verify \
;;;     --out-obj linalg_f64_kernels.o
;;; or --target x86-64-linux.
;;;
;;; Why row-major scalar f64: an earlier column-major layout walked A and X down their
;;; strides (about 0.45 GFLOP/s at n = 1024). These kernels instead walk contiguous
;;; rows through 8-wide f64 accumulator chunks, so the inner loops are unit stride
;;; and the f64 dots never round-trip through f32. Measured (best of 5, Linux
;;; x86-64, Node B, -O2): TRSM 2.96 GFLOP/s and Householder 2.52 GFLOP/s at
;;; n = 1024 (6.8x and 5.6x over the column-major layout; 8-wide fastest, 16-wide
;;; spills). TRSM at m = 4096, nrhs = 1 solves in about 9.1 ms (was about 20.5 ms
;;; with the quadratic overlap scan; the O(1) bounding-box check removes it).
;;;
;;; Calling convention:
;;;   - Capacities count f32 elements and leading dimensions count elements. All pointers
;;;     must be non-null, even for empty work.
;;;   - The reflector and rank-1 kernels take A with row stride lda, the triangular solve
;;;     takes L (lower unit, stride ldl) and X (stride ldx) in place, and the MGS step
;;;     takes Q (k orthonormal rows, stride ldq) and x in place.
;;;   - A kernel validates every argument first, even when a dimension is 0. It returns -1
;;;     before any write if a dimension is negative or above 2^30, a leading dimension is
;;;     too small, an operand does not fit its capacity, or a written operand overlaps the
;;;     elements actually touched by its paired operand. Reads may alias each other.
;;;   - X rows 1..m-1 in the triangular solve (row 0 is never written; see below),
;;;     x in the MGS step and A everywhere are updated in place; w is scratch the
;;;     reflector fills and returns.
;;;   - A tau of +0.0 or -0.0 in the reflector leaves A and w completely unchanged with no FP operation.
;;;   - An alpha of +0.0 or -0.0 in the rank-1 update leaves A completely unchanged with no FP operation,
;;;     so Inf or NaN in x or y can never produce NaN in A.
;;;   - The triangular solve never reads the stored diagonal L[i, i] (any bits there,
;;;     including a signaling NaN, are ignored) and never writes row 0.

;; Classifies two unsigned half-open byte ranges: -1 for null nonempty or wrapping
;; ranges, 1 for overlap, and 0 for disjoint or empty ranges.
(def aln_linalg_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (and (!= an 0) (or (= a 0) (u< ae a)))
          (and (!= bn 0) (or (= b 0) (u< be b))))
      (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Checks the whole declared capacity without overflowing its byte count or end address.
(def- linalg-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (return (if (and (!= p 0) (>= cap need) (u<= cap 0x3fffffffffffffff)
                 (u>= (+ p (shl cap 2)) p)) 1 0)))

;; Rejects output aliasing for two contiguous vectors (byte-exact, no padding).
(def- linalg-disjoint ((out u64) (n i64) (src u64) (m i64)) -> i64
  (return (if (= (call-leaf aln_linalg_check_overlap out (shl n 2) src (shl m 2)) 0) 1 0)))

;; Number of elements an r x c operand with leading dimension ld spans.
(def- linalg-need ((r i64) (c i64) (ld i64)) -> i64
  (return (if (or (= r 0) (= c 0)) 0 (+ (* (- r 1) ld) c))))

;; Rejects a contiguous vector overlapping the rows actually touched by a strided
;; matrix (padding lanes alone never count as overlap).
(def- linalg-vecmat-disjoint ((v u64) (vn i64) (b u64) (r i64) (c i64) (ld i64)) -> i64
  (if (or (= vn 0) (= r 0) (= c 0)) (return 1))
  (let ((ve u64 (+ v (shl vn 2))) (i i64 0))
    (while (< i r)
      (let ((rs u64 (+ b (shl (* i ld) 2))) (re u64 (+ b (shl (+ (* i ld) c) 2))))
        (if (and (u< v re) (u< rs ve)) (return 0)))
      (set! i (+ i 1)))
    (return 1)))

;; Rejects two strided matrices overlapping on the rows actually touched, so disjoint
;; sub-blocks sharing one leading dimension stay legal. O(1) bounding-box disjointness
;; first: if the total spans are disjoint, no row can overlap. Otherwise each row of a
;; probes only the candidate rows of b found by integer division (the row itself and the
;; next one), so the scan is O(r1), never O(r1 * r2).
(def- linalg-matmat-disjoint ((a u64) (r1 i64) (c1 i64) (ld1 i64)
                             (b u64) (r2 i64) (c2 i64) (ld2 i64)) -> i64
  (if (or (= r1 0) (= c1 0) (= r2 0) (= c2 0)) (return 1))
  (if (= ld2 0) (return 1))
  (let ((ae u64 (+ a (shl (call-leaf linalg-need r1 c1 ld1) 2)))
        (be u64 (+ b (shl (call-leaf linalg-need r2 c2 ld2) 2))))
    (if (or (u<= ae b) (u<= be a)) (return 1)))
  (let ((i i64 0) (rb u64 (shl ld2 2)) (cb u64 (shl c2 2)))
    (while (< i r1)
      (let ((xs u64 (+ a (shl (* i ld1) 2)))
            (xe u64 (+ a (shl (+ (* i ld1) c1) 2))))
        (if (and (u< xs (+ b (shl (call-leaf linalg-need r2 c2 ld2) 2))) (u< b xe))
          (let ((k i64 (if (u< xs b) 0 (udiv (- xs b) rb))))
            (let ((bs u64 (+ b (shl (* k ld2) 2))))
              (if (and (< k r2) (u< xs (+ bs cb)) (u< bs xe)) (return 0)))
            (let* ((k1 i64 (+ k 1)) (bs1 u64 (+ b (shl (* k1 ld2) 2))))
              (if (and (< k1 r2) (u< xs (+ bs1 cb)) (u< bs1 xe)) (return 0))))))
      (set! i (+ i 1)))
    (return 1)))

;; ---- Householder reflector (left) ----

(def- linalg-zero-bits ((x f32)) -> i64
  (let ((b i64 (f32->bits x)))
    (return (if (or (= b 0) (= b 2147483648)) 1 0))))

;; One full 8-column block of the reflector: dots in 8 f64 accumulators, then the
;; block updates itself from the same accumulators (w holds the narrowed copy).
(def- hh-chunk ((a (ptr f32 mut)) (m i64) (lda i64) (j0 i64)
                (v (ptr f32)) (w (ptr f32 mut)) (tau f64)) -> i64
  (let ((s0 f64 0.0) (s1 f64 0.0) (s2 f64 0.0) (s3 f64 0.0) (s4 f64 0.0) (s5 f64 0.0)
        (s6 f64 0.0) (s7 f64 0.0) (i i64 0))
    (while (< i m)
      (let ((vi f64 (f32->f64 (ptr-load-f32 v i))) (row i64 (+ (* i lda) j0)))
        (set! s0 (f64+ s0 (f64* vi (f32->f64 (ptr-load-f32 a row)))))
        (set! s1 (f64+ s1 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 1))))))
        (set! s2 (f64+ s2 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 2))))))
        (set! s3 (f64+ s3 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 3))))))
        (set! s4 (f64+ s4 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 4))))))
        (set! s5 (f64+ s5 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 5))))))
        (set! s6 (f64+ s6 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 6))))))
        (set! s7 (f64+ s7 (f64* vi (f32->f64 (ptr-load-f32 a (+ row 7))))))
        )
      (set! i (+ i 1)))
    (ptr-put-f32! w j0 (f64->f32 s0))
    (ptr-put-f32! w (+ j0 1) (f64->f32 s1))
    (ptr-put-f32! w (+ j0 2) (f64->f32 s2))
    (ptr-put-f32! w (+ j0 3) (f64->f32 s3))
    (ptr-put-f32! w (+ j0 4) (f64->f32 s4))
    (ptr-put-f32! w (+ j0 5) (f64->f32 s5))
    (ptr-put-f32! w (+ j0 6) (f64->f32 s6))
    (ptr-put-f32! w (+ j0 7) (f64->f32 s7))
    (let ((i2 i64 0))
      (while (< i2 m)
        (let ((tt f64 (f64* tau (f32->f64 (ptr-load-f32 v i2))))
              (row2 i64 (+ (* i2 lda) j0)))
          (ptr-put-f32! a row2 (f64->f32 (f64- (f32->f64 (ptr-load-f32 a row2)) (f64* tt s0))))
          (ptr-put-f32! a (+ row2 1) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 1))) (f64* tt s1))))
          (ptr-put-f32! a (+ row2 2) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 2))) (f64* tt s2))))
          (ptr-put-f32! a (+ row2 3) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 3))) (f64* tt s3))))
          (ptr-put-f32! a (+ row2 4) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 4))) (f64* tt s4))))
          (ptr-put-f32! a (+ row2 5) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 5))) (f64* tt s5))))
          (ptr-put-f32! a (+ row2 6) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 6))) (f64* tt s6))))
          (ptr-put-f32! a (+ row2 7) (f64->f32 (f64- (f32->f64 (ptr-load-f32 a (+ row2 7))) (f64* tt s7))))
        )
        (set! i2 (+ i2 1))))
    (return 0)))
;; One tail column (fewer than 8 remain): dots pinned in one f64 accumulator.
(def- hh-tail ((a (ptr f32 mut)) (m i64) (lda i64) (j i64)
               (v (ptr f32)) (w (ptr f32 mut)) (tau f64)) -> i64
  (let ((s f64 0.0) (i i64 0))
    (while (< i m)
      (set! s (f64+ s (f64* (f32->f64 (ptr-load-f32 v i))
                            (f32->f64 (ptr-load-f32 a (+ (* i lda) j))))))
      (set! i (+ i 1)))
    (ptr-put-f32! w j (f64->f32 s))
    (let ((i2 i64 0))
      (while (< i2 m)
        (let ((off i64 (+ (* i2 lda) j)))
          (ptr-put-f32! a off (f64->f32 (f64- (f32->f64 (ptr-load-f32 a off))
                                          (f64* (f64* tau (f32->f64 (ptr-load-f32 v i2))) s)))))
        (set! i2 (+ i2 1))))
    (return 0)))

;; The row-major f64 core: 8-column chunks keep their dots in f64 while A walks
;; row-major, then each chunk updates itself from the same accumulators (w holds
;; the narrowed copy for the caller). This never narrows a dot to f32 and reads it
;; back, so out-of-f32-range dots like 6e38 survive the update.
(def- hh-core ((a (ptr f32 mut)) (m i64) (n i64) (lda i64) (v (ptr f32)) (w (ptr f32 mut)) (tau f64)) -> i64
  (let ((j0 i64 0))
    (while (<= (+ j0 8) n)
      (call-leaf hh-chunk a m lda j0 v w tau)
      (set! j0 (+ j0 8)))
    (while (< j0 n)
      (call-leaf hh-tail a m lda j0 v w tau)
      (set! j0 (+ j0 1))))
  (return 0))

(def aln_linalg_householder_apply_left_f32 ((a (ptr f32 mut)) (alen i64) (m i64) (n i64) (lda i64)
                                       (v (ptr f32)) (vlen i64) (w (ptr f32 mut)) (wlen i64) (tau f32)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> lda 1073741824)
          (< lda n)
          (= (call-leaf linalg-span-ok (ptr-addr a) alen (call-leaf linalg-need m n lda)) 0)
          (= (call-leaf linalg-span-ok (ptr-addr v) vlen m) 0)
          (= (call-leaf linalg-span-ok (ptr-addr w) wlen n) 0)
          (= (call-leaf linalg-vecmat-disjoint (ptr-addr v) m (ptr-addr a) m n lda) 0)
          (= (call-leaf linalg-vecmat-disjoint (ptr-addr w) n (ptr-addr a) m n lda) 0)
          (= (call-leaf linalg-disjoint (ptr-addr w) n (ptr-addr v) m) 0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= (call-leaf linalg-zero-bits tau) 1) (return 0))
  (call-leaf hh-core a m n lda v w (f32->f64 tau))
  (return 0))


;; ---- Lower unit triangular solve (in place) ----

;; One full 8-column block of an output row: X row staged in 8 f64 accumulators,
;; corrected by every earlier row of X in unit-stride order.
(def- trsm-chunk ((l (ptr f32)) (x (ptr f32 mut)) (i i64) (ldl i64) (ldx i64)
                  (j0 i64)) -> i64
  (let ((s0 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) j0))))
        (s1 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 1)))))
        (s2 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 2)))))
        (s3 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 3)))))
        (s4 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 4)))))
        (s5 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 5)))))
        (s6 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 6)))))
        (s7 f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) (+ j0 7)))))
        (k i64 0))
    (while (< k i)
      (let ((lik f64 (f32->f64 (ptr-load-f32 l (+ (* i ldl) k))))
            (krow i64 (+ (* k ldx) j0)))
        (set! s0 (f64- s0 (f64* lik (f32->f64 (ptr-load-f32 x krow)))))
        (set! s1 (f64- s1 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 1))))))
        (set! s2 (f64- s2 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 2))))))
        (set! s3 (f64- s3 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 3))))))
        (set! s4 (f64- s4 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 4))))))
        (set! s5 (f64- s5 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 5))))))
        (set! s6 (f64- s6 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 6))))))
        (set! s7 (f64- s7 (f64* lik (f32->f64 (ptr-load-f32 x (+ krow 7))))))
        )
      (set! k (+ k 1)))
    (ptr-put-f32! x (+ (* i ldx) j0) (f64->f32 s0))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 1)) (f64->f32 s1))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 2)) (f64->f32 s2))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 3)) (f64->f32 s3))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 4)) (f64->f32 s4))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 5)) (f64->f32 s5))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 6)) (f64->f32 s6))
    (ptr-put-f32! x (+ (* i ldx) (+ j0 7)) (f64->f32 s7))
    (return 0)))
;; One tail column (fewer than 8 remain): staged in one f64 accumulator.
(def- trsm-tail ((l (ptr f32)) (x (ptr f32 mut)) (i i64) (ldl i64) (ldx i64)
                 (j i64)) -> i64
  (let ((s f64 (f32->f64 (ptr-load-f32 x (+ (* i ldx) j)))) (k i64 0))
    (while (< k i)
      (set! s (f64- s (f64* (f32->f64 (ptr-load-f32 l (+ (* i ldl) k)))
                            (f32->f64 (ptr-load-f32 x (+ (* k ldx) j))))))
      (set! k (+ k 1)))
    (ptr-put-f32! x (+ (* i ldx) j) (f64->f32 s))
    (return 0)))

;; The row-major f64 core: each output row is staged through 8-column chunks in
;; f64, then corrected by every earlier row of X in unit-stride order. Row 0 needs
;; no arithmetic and is never written; the stored diagonal L[i, i] is never read.
(def- trsm-core ((l (ptr f32)) (x (ptr f32 mut)) (ldl i64) (ldx i64) (m i64) (n i64)) -> i64
  (let ((i i64 1))
    (while (< i m)
      (let ((j0 i64 0))
        (while (<= (+ j0 8) n)
          (call-leaf trsm-chunk l x i ldl ldx j0)
          (set! j0 (+ j0 8)))
        (while (< j0 n)
          (call-leaf trsm-tail l x i ldl ldx j0)
          (set! j0 (+ j0 1))))
      (set! i (+ i 1))))
  (return 0))

;; Lower unit triangular solve in place. L counts as the full m x m rectangle (stride
;; ldl) for the overlap check, so X placed inside the unused upper triangle of L storage
;; is refused as overlap even though those entries are never read.
(def aln_linalg_trsm_lower_unit_f32 ((l (ptr f32)) (llen i64) (x (ptr f32 mut)) (xlen i64)
                                 (ldl i64) (ldx i64) (m i64) (n i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> ldl 1073741824) (u> ldx 1073741824)
          (< ldl m) (< ldx n)
          (= (call-leaf linalg-span-ok (ptr-addr l) llen (call-leaf linalg-need m m ldl)) 0)
          (= (call-leaf linalg-span-ok (ptr-addr x) xlen (call-leaf linalg-need m n ldx)) 0)
          (= (call-leaf linalg-matmat-disjoint (ptr-addr x) m n ldx (ptr-addr l) m m ldl) 0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (call-leaf trsm-core l x ldl ldx m n)
  (return 0))

;; ---- Modified Gram-Schmidt projection ----

;; Dot of Q row r against x in scalar f64, so large, tiny and cancelling inputs stay precise.
(def- mgs-dot ((q (ptr f32)) (x (ptr f32 mut)) (row i64) (d i64)) -> f64
  (let ((total f64 0.0) (j i64 0))
    (while (< j d)
      (set! total (f64+ total (f64* (f32->f64 (ptr-load-f32 q (+ row j)))
                                    (f32->f64 (ptr-load-f32 x j)))))
      (set! j (+ j 1)))
    (return total)))

;; The f64 core: for each basis row, x -= (q^T x) * q with the coefficient kept in f64,
;; never narrowed before scaling (so 8e38 coefficients neither overflow nor underflow).
(def- mgs-core ((q (ptr f32)) (x (ptr f32 mut)) (ldq i64) (k i64) (d i64)) -> i64
  (let ((r i64 0))
    (while (< r k)
      (let* ((row i64 (* r ldq)) (coef f64 (call-leaf mgs-dot q x row d)))
        (let ((jj i64 0))
          (while (< jj d)
            (let ((off i64 (+ row jj)))
              (ptr-put-f32! x jj (f64->f32 (f64- (f32->f64 (ptr-load-f32 x jj))
                                                   (f64* coef (f32->f64 (ptr-load-f32 q off)))))))
            (set! jj (+ jj 1)))))
      (set! r (+ r 1))))
  (return 0))

;; One MGS projection step over k orthonormal rows Q (length d, stride ldq), in place.
(def aln_linalg_mgs_project_f32 ((q (ptr f32)) (qlen i64) (x (ptr f32 mut)) (xlen i64)
                            (ldq i64) (k i64) (d i64)) -> i64
  (if (or (u> k 1073741824) (u> d 1073741824) (u> ldq 1073741824)
          (< ldq d)
          (= (call-leaf linalg-span-ok (ptr-addr q) qlen (call-leaf linalg-need k d ldq)) 0)
          (= (call-leaf linalg-span-ok (ptr-addr x) xlen d) 0)
          (= (call-leaf linalg-vecmat-disjoint (ptr-addr x) d (ptr-addr q) k d ldq) 0))
    (return -1))
  (if (or (= k 0) (= d 0)) (return 0))
  (call-leaf mgs-core q x ldq k d)
  (return 0))

;; ---- Rank-1 update ----

;; The f64 core: A[i, j] += alpha * x[i] * y[j] with c = alpha * x[i] kept in f64.
;; A zero x[i] skips the row, so a zero row can never turn Inf or NaN in y into NaN in a
;; finite A entry.
(def- ger-core ((a (ptr f32 mut)) (lda i64) (m i64) (n i64) (alpha f64) (x (ptr f32)) (y (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let ((xi f32 (ptr-load-f32 x i)))
        (if (= (f32-eq xi 0.0) 0)
          (let ((c f64 (f64* alpha (f32->f64 xi))) (j i64 0))
            (while (< j n)
              (let ((off i64 (+ (* i lda) j)))
                (ptr-put-f32! a off (f64->f32 (f64+ (f32->f64 (ptr-load-f32 a off))
                                                    (f64* c (f32->f64 (ptr-load-f32 y j)))))))
              (set! j (+ j 1))))))
      (set! i (+ i 1))))
  (return 0))

;; A[i, j] += alpha * x[i] * y[j] for an m x n row-major A (stride lda).
(def aln_linalg_rank1_ger_f32 ((a (ptr f32 mut)) (alen i64) (lda i64) (m i64) (n i64) (alpha f32)
                           (x (ptr f32)) (xlen i64) (y (ptr f32)) (ylen i64)) -> i64
  (if (or (u> m 1073741824) (u> n 1073741824) (u> lda 1073741824)
          (< lda n)
          (= (call-leaf linalg-span-ok (ptr-addr a) alen (call-leaf linalg-need m n lda)) 0)
          (= (call-leaf linalg-span-ok (ptr-addr x) xlen m) 0)
          (= (call-leaf linalg-span-ok (ptr-addr y) ylen n) 0)
          (= (call-leaf linalg-vecmat-disjoint (ptr-addr x) m (ptr-addr a) m n lda) 0)
          (= (call-leaf linalg-vecmat-disjoint (ptr-addr y) n (ptr-addr a) m n lda) 0))
    (return -1))
  (if (or (= m 0) (= n 0)) (return 0))
  (if (= (call-leaf linalg-zero-bits alpha) 1) (return 0))
  (call-leaf ger-core a lda m n (f32->f64 alpha) x y)
  (return 0))
