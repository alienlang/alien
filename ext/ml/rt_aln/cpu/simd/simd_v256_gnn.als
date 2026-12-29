;;; Freestanding CSR message aggregation over row-major f32 features.
;;;
;;; ABI: rows, num_src, width and edges are signed counts in [0, 2^30]. Supply live spans for
;;; rowptr[rows+1], indices[edges], src[num_src*width], out[rows*width] and weights[edges] (weighted only).
;;; Indices and offsets are u32; weights are raw IEEE f32 words. All pointers must be non-null, even
;;; for empty work. Inputs may alias each other but must stay immutable; out must be disjoint from all
;;; declared input spans. A rejected call returns -1 without writing; a successful call returns 0.
;;;
;;; Initialize once before concurrent calls. The caller passes off != 0 for any non-empty ALIEN_NO_AVX2
;;; value. No libc or application-owned state is needed. Dispatch starts disabled and enabling it requires
;;; AVX2 + FMA + F16C and OS-enabled XMM/YMM state. Widths below eight always go directly to scalar.
;;;
;;; Use round-to-nearest-even with FTZ/DAZ off. Each lane folds in CSR order in f32, with a separately
;;; rounded multiply and add for weighted aggregation, and exact f32 division by the f32-rounded degree
;;; for mean. Per-step rounding error is at most half an ulp for finite, non-overflowing arithmetic;
;;; cancellation and accumulated error preclude a fixed relative bound versus a real-valued reduction.
;;; Max takes the newer operand on NaNs or ties (including signed zeros). Empty segments write +0;
;;; either sign of zero weight skips the source read. No inactive lanes are evaluated. Real operands can
;;; raise IEEE flags or traps (including invalid for NaNs on x86 max); exception order and partial output
;;; on a trap can differ between paths. NaN payloads of arithmetic results are not part of the ABI.

;; Initialize the compiler-owned dispatch word and report the resulting decision.
(def v256_gnn_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Report the same guard consulted by the kernels, not a separate live probe.
(def v256_gnn_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Return 1 for intersecting half-open byte ranges or unsigned end-address wrap, otherwise 0.
(def v256_gnn_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- -1 a)) (u> bn (- -1 b))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Divide the address budget first, so even a huge declared span is rejected before scaling it to bytes.
(def- gnn-conflicts ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (shr (- -1 a) 2)) (u> bn (shr (- -1 b) 2))) (return 1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b (* 4 bn))) (u< b (+ a (* 4 an)))) 1 0)))

;; Check declared spans before any dereference, then validate the whole CSR even for empty output.
(def- gnn-valid ((rows i64) (num_src i64) (width i64) (edges i64)
                 (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                 (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (if (or (u> rows 1073741824) (u> num_src 1073741824) (u> width 1073741824) (u> edges 1073741824)
          (ptr-null? rowptr) (ptr-null? indices) (ptr-null? src) (ptr-null? out) (ptr-null? weights))
    (return 0))
  ;; Element counts fit because each dimension is at most 2^30.
  (let ((o u64 (ptr-addr out)) (n u64 (* rows width)))
    (if (or (!= 0 (call-leaf gnn-conflicts o n (ptr-addr rowptr) (+ rows 1)))
            (!= 0 (call-leaf gnn-conflicts o n (ptr-addr indices) edges))
            (!= 0 (call-leaf gnn-conflicts o n (ptr-addr src) (* num_src width)))
            (and (= op 3) (!= 0 (call-leaf gnn-conflicts o n (ptr-addr weights) edges))))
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

;; Finish mean normalization of the vector prefix, then fold any remaining features (or the whole scalar row).
(def- gnn-scalar-row ((begin i64) (end i64) (base i64) (width i64) (start i64)
                      (indices (ptr u32)) (weights (ptr u32)) (src (ptr f32))
                      (out (ptr f32 mut)) (op i64)) -> i64
  (let* ((mean i64 (if (and (= op 1) (< begin end)) 1 0))
         (divisor f32 (if (= mean 1) (i64->f32 (- end begin)) 1.0)) (d i64 start))
    ;; Typed Alien-S has no v256 division form. Divide, do not multiply by a rounded reciprocal.
    (if (= mean 1)
      (let ((j i64 0))
        (while (< j start)
          (let ((at i64 (+ base j)))
            (put-f32! out at (f32/ (load-f32 out at) divisor)))
          (set! j (+ j 1)))))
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
        (if (= mean 1) (set! acc (f32/ acc divisor)))
        (put-f32! out (+ base d) acc))
      (set! d (+ d 1))))
  (return 0))

;; Fold eight independent features at a time, with only full, in-bounds loads and stores.
(def- gnn-vector ((rows i64) (width i64) (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                  (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (attrs avx2-fma)
  (let ((r i64 0) (begin i64 0) (last i64 (- width 8)))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))) (base i64 (* r width)) (d i64 0))
        (while (<= d last)
          (let ((acc f32x8 (if (and (= op 2) (< begin end))
                             (v256-cast-i256->f32 (v256-set1-i32 0xff800000)) (v256-setzero-f32)))
                (e i64 begin))
            (while (< e end)
              (let ((w i64 (if (= op 3) (load-u32 weights e) 0x3f800000)))
                (if (!= (bit-and w 0x7fffffff) 0)
                  (let* ((at i64 (+ (* (load-u32 indices e) width) d)) (x f32x8 (v256-loadu-f32 src at)))
                    (cond ((= op 2) (set! acc (v256-max-f32 acc x)))
                          ((= op 3)
                           (let ((vw f32x8 (v256-cast-i256->f32 (v256-set1-i32 w))))
                             (set! acc (v256-add-f32 acc (v256-mul-f32 vw x)))))
                          (else (set! acc (v256-add-f32 acc x)))))))
              (set! e (+ e 1)))
            (v256-storeu-f32 out (+ base d) acc))
          (set! d (+ d 8)))
        ;; No vectors are live here. The compiler emits vzeroupper before the scalar call.
        (if (or (< d width) (= op 1))
          (call-leaf gnn-scalar-row begin end base width d indices weights src out op))
        (set! begin end))
      (set! r (+ r 1))))
  (return 0))

;; Validate even empty work, and enter the vector leaf only under the cached CPU guard.
(def- gnn-dispatch ((rows i64) (num_src i64) (width i64) (edges i64)
                    (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                    (src (ptr f32)) (out (ptr f32 mut)) (op i64)) -> i64
  (if (= (call-leaf gnn-valid rows num_src width edges rowptr indices weights src out op) 0) (return -1))
  (if (or (= rows 0) (= width 0)) (return 0))
  (if (and (>= width 8) (cpu-has-avx2-fma))
    (return (call-leaf gnn-vector rows width rowptr indices weights src out op)))
  (let ((r i64 0) (begin i64 0))
    (while (< r rows)
      (let ((end i64 (load-u32 rowptr (+ r 1))))
        (call-leaf gnn-scalar-row begin end (* r width) width 0 indices weights src out op)
        (set! begin end))
      (set! r (+ r 1))))
  (return 0))

;; Sum the features of the sources listed in each CSR segment.
(def v256_csr_segment_sum_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 0)))

;; Divide each nonempty segment sum by its degree.
(def v256_csr_segment_mean_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 1)))

;; Take the per-feature maximum in CSR order, with last-operand NaN and tie semantics.
(def v256_csr_segment_max_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                               (rowptr (ptr u32)) (indices (ptr u32)) (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices rowptr src out 2)))

;; Sum products of nonzero edge weights and their source features.
(def v256_csr_edge_weighted_agg_f32 ((rows i64) (num_src i64) (width i64) (edges i64)
                                    (rowptr (ptr u32)) (indices (ptr u32)) (weights (ptr u32))
                                    (src (ptr f32)) (out (ptr f32 mut))) -> i64
  (return (call-leaf gnn-dispatch rows num_src width edges rowptr indices weights src out 3)))
