;;; Four-lane CSR segment reductions over row-major f32 features, without heap or libc.
;;;
;;; Counts are signed and in [0, 2^30]. The caller supplies live spans for rowptr[rows+1],
;;; indices[edges], src[num_src*width], out[rows*width], and weights[edges] for weighted aggregation.
;;; CSR offsets and indices are u32; weights are raw IEEE f32 words. All used pointers must be
;;; non-null, even for zero sizes. Inputs may alias each other but must remain immutable and
;;; disjoint from output. A rejected call returns -1 without writing; success returns 0.
;;;
;;; Each lane folds in CSR order in f32. Weighted aggregation rounds multiply and add separately
;;; and skips both signs of zero weight without reading features. Max selects the newer operand on
;;; NaN or a tie, including signed zeros, subject to the AArch64 packed-lane behavior below.
;;; Empty segments write +0.0; width zero still validates CSR.
;;;
;;; The current AArch64 compiler emits `fadd v, v, -0.0` on the incoming lanes before
;;; `v128-f32x4-max`. This quiets signaling NaNs (0x7f800001 becomes 0x7fc00001),
;;; flushes subnormals under flush-to-zero (FTZ), and changes +0 to -0 under round-toward-minus-infinity.
;;; The ensuing vector comparison may set FE_INVALID even for quiet NaNs. With gradual underflow
;;; and round-to-nearest-even, finite results agree bit-for-bit with scalar and x86-64.

;; Returns 1 for intersecting half-open byte ranges or an unsigned end-address wrap.
(def v128_gnn_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; SSE2 and NEON are baseline for the supported x86-64 and AArch64 targets.
(def v128_gnn_has_simd () -> i64
  (return 1))

;; Returns a caller-owned dispatch policy. Hosts pass 1 for ALIEN_NO_SIMD=1; no state is retained.
(def v128_gnn_init ((no_simd i64)) -> i64
  (return (if (= no_simd 0) (call-leaf v128_gnn_has_simd) 0)))

;; Validates the full declared spans, including unused source rows and zero-sized output.
(def- gnn-spans-valid ((rows i64) (num_src i64) (width i64) (edges i64)
                       (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                       (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (if (or (u> rows 1073741824) (u> num_src 1073741824) (u> width 1073741824) (u> edges 1073741824)
          (ptr-null? rowptr) (ptr-null? indices) (ptr-null? src) (ptr-null? out)
          (and (= op 3) (ptr-null? weights)))
    (return 0))
  (let ((o u64 (ptr-addr out)) (p u64 (ptr-addr rowptr)) (i u64 (ptr-addr indices))
        (s u64 (ptr-addr src)) (w u64 (ptr-addr weights))
        (on u64 (* rows width)) (pn u64 (+ rows 1)) (sn u64 (* num_src width)))
    ;; The count cap makes the element products safe. Check against the remaining address space
    ;; in words before converting any span to bytes or touching CSR metadata.
    (if (or (u> on (shr (- -1 o) 2)) (u> pn (shr (- -1 p) 2))
            (u> edges (shr (- -1 i) 2)) (u> sn (shr (- -1 s) 2))
            (and (= op 3) (u> edges (shr (- -1 w) 2))))
      (return 0))
    (let ((size u64 (* 4 on)) (edge_bytes u64 (* 4 edges)))
      (if (or (!= 0 (call-leaf v128_gnn_check_overlap o size p (* 4 pn)))
              (!= 0 (call-leaf v128_gnn_check_overlap o size i edge_bytes))
              (!= 0 (call-leaf v128_gnn_check_overlap o size s (* 4 sn)))
              (and (= op 3) (!= 0 (call-leaf v128_gnn_check_overlap o size w edge_bytes))))
        (return 0))))
  (return 1))

;; Walks every offset and index before either implementation can write output.
(def- gnn-csr-valid ((rows i64) (num_src i64) (edges i64) (rowptr (ptr u32)) (indices (ptr u32))) -> i64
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

;; Folds either the entire row or just the features after the last full vector.
(def- gnn-scalar ((rows i64) (width i64) (start i64) (rowptr (ptr u32)) (indices (ptr u32))
                  (weights (ptr u32)) (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (let ((r i64 0) (begin i64 0))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))) (base i64 (* r width)) (d i64 start))
        (while (< d width)
          (let ((acc f32 (if (and (= op 2) (< begin end)) (bits->f32 0xff800000) 0.0)) (e i64 begin))
            (while (< e end)
              (let ((w i64 (if (= op 3) (load-u32 weights e) 0x3f800000)))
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

;; Folds independent groups of four features, never loading or evaluating inactive tail lanes.
(def- gnn-vector ((rows i64) (width i64) (full i64) (rowptr (ptr u32)) (indices (ptr u32))
                  (weights (ptr u32)) (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (let ((r i64 0) (begin i64 0))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))) (base i64 (* r width)) (d i64 0))
        (while (< d full)
          (let ((acc f32x4 (v128-splat-f32 (if (and (= op 2) (< begin end)) (bits->f32 0xff800000) 0.0)))
                (e i64 begin))
            (while (< e end)
              (let ((w i64 (if (= op 3) (load-u32 weights e) 0x3f800000)))
                (if (!= (bit-and w 0x7fffffff) 0)
                  (let ((x f32x4 (load-v128-f32 src (+ (* (load-u32 indices e) width) d))))
                    (cond ((= op 2) (set! acc (v128-f32x4-max acc x)))
                          ((= op 3)
                           (set! acc (v128-f32x4-add acc (v128-f32x4-mul (v128-splat-f32 (bits->f32 w)) x))))
                          (else (set! acc (v128-f32x4-add acc x)))))))
              (set! e (+ e 1)))
            (let ((at i64 (+ base d)))
              ;; Portable v128 has no packed division. Divide the four rounded sums exactly,
              ;; not by a rounded reciprocal; empty segments must not execute a division.
              (if (and (= op 1) (< begin end))
                (let ((degree f32 (i64->f32 (- end begin))))
                  (put-f32! out at (f32/ (v128-extract-f32 acc 0) degree))
                  (put-f32! out (+ at 1) (f32/ (v128-extract-f32 acc 1) degree))
                  (put-f32! out (+ at 2) (f32/ (v128-extract-f32 acc 2) degree))
                  (put-f32! out (+ at 3) (f32/ (v128-extract-f32 acc 3) degree)))
                (put-v128-f32! out at acc))))
          (set! d (+ d 4)))
        (set! begin end))
      (set! r (+ r 1))))
  (return 0))

;; Configurable ABI: op 0/1/2/3 selects sum/mean/max/weighted; simd is the policy from init.
;; Weights are ignored for unweighted ops. The named entries below always use baseline SIMD.
(def v128_gnn_reduce_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                          (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                          (src (ptr f32)) (out (ptr f32 mut)) (op i64) (simd i64)) -> i64
  (if (or (u> op 3) (u> simd 1)
          (= (call-leaf gnn-spans-valid rows num_src width edges rowptr indices weights src out op) 0)
          (= (call-leaf gnn-csr-valid rows num_src edges rowptr indices) 0))
    (return -1))
  (if (or (= rows 0) (= width 0)) (return 0))
  (if (or (= simd 0) (< width 4))
    (return (call-leaf gnn-scalar rows width 0 rowptr indices weights src out op)))
  (let ((full i64 (bit-and width -4)))
    (call-leaf gnn-vector rows width full rowptr indices weights src out op)
    (if (< full width)
      (return (call-leaf gnn-scalar rows width full rowptr indices weights src out op))))
  (return 0))

;; Sums the features of the sources listed in each CSR segment.
(def v128_csr_segment_sum_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf v128_gnn_reduce_f32 rows num_src width edges rowptr indices rowptr src out 0 1)))

;; Divides each nonempty segment sum by its degree.
(def v128_csr_segment_mean_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf v128_gnn_reduce_f32 rows num_src width edges rowptr indices rowptr src out 1 1)))

;; Takes the per-feature maximum in CSR order, with the packed-lane FP caveat above.
(def v128_csr_segment_max_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf v128_gnn_reduce_f32 rows num_src width edges rowptr indices rowptr src out 2 1)))

;; Sums products of nonzero edge weights and their source features.
(def v128_csr_edge_weighted_agg_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                    (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                                    (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf v128_gnn_reduce_f32 rows num_src width edges rowptr indices weights src out 3 1)))
