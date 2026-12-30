;;; CSR segment reductions over row-major f32 features, with no heap or libc dependency.
;;;
;;; ABI: rows, num_src, width and edges are signed counts in [0, 2^30]. The caller supplies live spans for
;;; rowptr[rows+1], indices[edges], src[num_src*width], out[rows*width] and, for the weighted operation,
;;; weights[edges]. Offsets and indices are u32 words, so an index such as 0xffffffff is simply at or above
;;; num_src and gets rejected; there are no signed or 64-bit index forms. Weights use their raw IEEE f32
;;; words. Every pointer must be non-null, even for zero sizes, but no pointer needs any particular
;;; alignment. Inputs may alias each other when they stay immutable until return.
;;;
;;; Validation checks the dimensions, nulls and byte ranges before it reads the CSR, and it then validates
;;; the whole CSR even at width zero, at zero edges and behind zero weights. The output must be disjoint
;;; from every declared input span, down to the last byte, and a span whose end reaches or passes 2^64
;;; counts as wrapping and gets rejected. Because all of this finishes before either implementation runs,
;;; a rejected call returns -1 without writing anything; a successful call returns 0.
;;;
;;; There is no init entry point and no mode to get wrong. The compiler's CPU guard caches its decision on
;;; the module's first check, which v512_gnn_has_avx512 also performs, so changing the environment after
;;; that check can't change dispatch. On Linux, exactly ALIEN_NO_AVX512=1 before the first check selects
;;; the scalar path. Widths above one use masked 16-lane vectors when the guard holds; width one stays
;;; scalar on every host.
;;;
;;; Scope: the accuracy and path-agreement promises assume the default IEEE-754 floating-point environment,
;;; with round-to-nearest-even and FTZ/DAZ off. Both paths fold each lane in CSR order in f32, so each step
;;; rounds to within half an ulp for finite, non-overflowing arithmetic, although cancellation rules out a
;;; fixed relative bound against a real-valued reduction. Weighted aggregation rounds its multiply and add
;;; separately. Mean divides in f32 by the f32-rounded degree, which matters only past 2^24 edges in one
;;; segment. Max follows the x86 rule: when either operand is a NaN or the values compare equal, it takes
;;; the newer operand, including signed zeros and a signaling NaN, whose bits it returns untouched. An empty
;;; segment writes +0.0 for every operation. Either sign of zero weight skips the source read entirely, and
;;; masked tail lanes zero the features and the weight alike, so padding sNaNs and infinities
;;; can't reach the arithmetic. Real operands still take part in IEEE arithmetic and may trap when traps
;;; are live, with trap order and partial output differing between paths. The set of floating-point
;;; exception flags isn't part of the contract, and neither are the payloads of arithmetic NaN results.
;;; Outside this scope, only argument validation and memory safety are promised.

;; Returns 1 for intersecting half-open byte ranges, or an end that reaches or passes 2^64, otherwise 0.
;; The wrap test runs before the empty test, so a wrapping span loses even against an empty neighbour.
(def v512_gnn_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Reports the cached CPU guard used by the segment dispatcher (including the Linux override).
(def v512_gnn_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Checks the whole graph and write/read disjointness before either implementation can write output.
(def- gnn-valid ((rows i64) (num_src i64) (width i64) (edges i64)
                 (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                 (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (if (or (u> rows 1073741824) (u> num_src 1073741824) (u> width 1073741824) (u> edges 1073741824)
          (ptr-null? rowptr) (ptr-null? indices) (ptr-null? src) (ptr-null? out) (ptr-null? weights))
    (return 0))
  (let ((o u64 (ptr-addr out)) (size u64 (* 4 (* rows width))) (edge-bytes u64 (* 4 edges)))
    (if (or (!= 0 (call-leaf v512_gnn_check_overlap o size (ptr-addr rowptr) (* 4 (+ rows 1))))
            (!= 0 (call-leaf v512_gnn_check_overlap o size (ptr-addr indices) edge-bytes))
            (!= 0 (call-leaf v512_gnn_check_overlap o size (ptr-addr src) (* 4 (* num_src width))))
            (and (= op 3) (!= 0 (call-leaf v512_gnn_check_overlap o size (ptr-addr weights) edge-bytes))))
      (return 0)))
  (if (!= (load-u32 rowptr 0) 0) (return 0))
  (let ((r i64 0) (prev i64 0))
    (while (< r rows)
      (set! r (+ r 1))
      (let ((end i64 (load-u32 rowptr r)))
        (if (or (< end prev) (> end edges)) (return 0))
        (set! prev end)))
    (if (!= prev edges) (return 0)))
  (let ((e i64 0))
    (while (< e edges)
      (if (>= (load-u32 indices e) num_src) (return 0))
      (set! e (+ e 1))))
  (return 1))

;; Folds one feature at a time with the same rounded operations as the vector path.
(def- gnn-scalar ((rows i64) (width i64) (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                  (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (let ((r i64 0) (begin i64 0))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))) (base i64 (* r width)) (d i64 0))
        (while (< d width)
          (let ((acc f32 (if (and (= op 2) (< begin end)) (bits->f32 0xff800000) 0.0)) (e i64 begin))
            (while (< e end)
              (let* ((w i64 (if (= op 3) (load-u32 weights e) 0x3f800000)))
                (if (!= (bit-and w 0x7fffffff) 0)
                  (let ((x f32 (load-f32 src (+ (* (load-u32 indices e) width) d))))
                    (cond ((= op 2) (set! acc (f32-max acc x)))
                          ((= op 3) (set! acc (f32+ acc (f32* (bits->f32 w) x))))
                          (else (set! acc (f32+ acc x)))))))
              (set! e (+ e 1)))
            (if (and (= op 1) (< begin end))
              (set! acc (f32/ acc (i64->f32 (- end begin)))))
            (put-f32! out (+ base d) acc))
          (set! d (+ d 1)))
        (set! begin end))
      (set! r (+ r 1))))
  (return 0))

;; Folds 16 independent features at a time. Vectors never cross a leaf call or the return cleanup.
(def- gnn-vector ((rows i64) (width i64) (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                  (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (attrs avx512)
  (let ((r i64 0) (begin i64 0))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))) (base i64 (* r width)) (d i64 0))
        (while (< d width)
          (let* ((remain i64 (- width d)) (k i64 (if (>= remain 16) 65535 (- (shl 1 remain) 1)))
                 (acc f32x16 (if (and (= op 2) (< begin end))
                                (v512-cast-i512->f32 (v512-set1-i32 0xff800000)) (v512-setzero-f32)))
                 (e i64 begin))
            (while (< e end)
              (let ((w i64 (if (= op 3) (load-u32 weights e) 0x3f800000)))
                (if (!= (bit-and w 0x7fffffff) 0)
                  (let* ((at i64 (+ (* (load-u32 indices e) width) d))
                         (x f32x16 (v512-maskz-loadu-f32 k src at)))
                    (cond ((= op 2) (set! acc (v512-max-f32 acc x)))
                          ((= op 3)
                           ;; A zeroed source lane alone is not enough: infinity times zero is invalid.
                           (let ((vw f32x16 (v512-maskz-mov-f32 k (v512-cast-i512->f32 (v512-set1-i32 w)))))
                             (set! acc (v512-add-f32 acc (v512-mul-f32 vw x)))))
                          (else (set! acc (v512-add-f32 acc x)))))))
              (set! e (+ e 1)))
            ;; Inactive sum lanes are zero, and the divisor here is nonzero in every lane.
            (if (and (= op 1) (< begin end))
              (set! acc (v512-div-f32 acc (v512-cast-i512->f32 (v512-set1-i32 (f32->bits (i64->f32 (- end begin))))))))
            (v512-mask-storeu-f32! k out (+ base d) acc))
          (set! d (+ d 16)))
        (set! begin end))
      (set! r (+ r 1))))
  (return 0))

;; Validates even empty work, and calls the vector leaf only above width one and under the CPU guard.
(def- gnn-dispatch ((rows i64) (num_src i64) (width i64) (edges i64)
                    (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                    (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (if (= (call-leaf gnn-valid rows num_src width edges rowptr indices weights src out op) 0) (return -1))
  (if (or (= rows 0) (= width 0)) (return 0))
  (if (and (> width 1) (cpu-has-avx512)) (return (call-leaf gnn-vector rows width rowptr indices weights src out op)))
  (return (call-leaf gnn-scalar rows width rowptr indices weights src out op)))

;; Sums the features of the sources listed in each CSR segment.
(def v512_csr_segment_sum_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 0)))

;; Divides each nonempty segment sum by its degree.
(def v512_csr_segment_mean_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 1)))

;; Takes the per-feature maximum in CSR order, with last-operand NaN and tie semantics.
(def v512_csr_segment_max_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 2)))

;; Sums products of nonzero edge weights and their source features.
(def v512_csr_edge_weighted_agg_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                    (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                                    (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices weights src out 3)))
