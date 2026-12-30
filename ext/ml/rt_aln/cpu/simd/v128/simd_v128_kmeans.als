;;; ext/ml/rt_aln/cpu/simd/v128/simd_v128_kmeans.als -- portable 128-bit k-means and PQ kernels
;;;
;;; Freestanding Typed Alien-S for x86-64 (baseline SSE2) and AArch64 (baseline NEON-v2). The module has
;;; no allocation, libc, imports, statics, atomics or CPU probe, and every build has an empty nm -u. It gives
;;; the simd_v512_kmeans kernels a 4-lane v128 form: assignment, batched squared L2, batched cosine and a
;;; product-quantizer (PQ) asymmetric-distance table scan. Build with --allow-fp-simd --verify-ir and pick
;;; the address rules with a --quoted-def that matches --target, for example:
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/v128/simd_v128_kmeans.als --target x86-64-linux -O2 \
;;;     --allow-fp-simd --verify-ir --ir-verify-bin build/alien-ir-verify --quoted-def v128-kmeans-x64 \
;;;     --out-obj simd_v128_kmeans.o
;;;
;;; The caller has to match the selector to the target, because Typed Alien-S can't ask which architecture
;;; it's building for. Picking the wrong one doesn't warn you; it just validates addresses by the wrong rules:
;;;   - v128-kmeans-x64 fits x86-64-linux and x86-64-none. It's the full 64-bit rule, where only address zero
;;;     is null and a span whose last byte is 2^64 - 1 still counts as valid.
;;;   - v128-kmeans-a64 fits aarch64-linux and aarch64-none, where the hardware ignores the top byte. The
;;;     checks untag each address with addr AND 0x00ffffffffffffff first, so a tagged null such as 0xb4 or
;;;     0xb5 over zero is still null, an untagged end at exactly 2^56 passes while 2^56 + 1 doesn't, and the
;;;     same low 56 bits under 0xb4, 0xb5 or no tag name the same memory. Loads and stores keep the original
;;;     tagged pointer, since only the validation untags.
;;; Selectors aren't interchangeable: an a64 object rejects high x86-64 addresses, and an x64 object on
;;; AArch64 would miss tagged aliases and tagged nulls altogether.
;;;
;;; Calling convention and status
;;;   Each kernel takes the simd_v512_kmeans arguments in the same order, with the prefix changed to v128_ and
;;;   one caller-owned simd token added at the end. A buffer is a base and a declared element count: f32 and
;;;   u32 buffers count elements, while PQ codes count bytes. Declared ranges govern, including the unused end
;;;   of a buffer that's longer than the shape needs. Success always returns 0; no kernel returns 1 to witness
;;;   which path ran. The suite proves vector execution with atomic marks in a marked copy of this source.
;;;   v128_kmeans_init(off) returns 1 when off is 0 and 0 otherwise, so a hosted caller passes whether
;;;   ALIEN_NO_SIMD is set. simd = 1 selects the v128 leaves, simd = 0 selects scalar f64 throughout, and any
;;;   other token is refused. The token belongs to the caller, so independent modes can run at the same time.
;;;
;;; Validation, before any empty exit or write
;;;   Every kernel checks the token, dimensions in [0, 2^30], declared lengths that cover the shape and stay
;;;   at or below 2^60, output overlap against every other declared span, and each declared input and output
;;;   span on its own. Null, wrapped, tagged-null and out-of-range spans therefore fail even when a shape is
;;;   empty or a peer span is empty, and a refused call writes nothing. Inputs may alias each other. Outputs
;;;   may not alias anything, which for assignment also separates cid from dist. The cosine norms are the one
;;;   optional buffer: a null base with nlen = 0 asks the kernel to compute them, while eps must be finite and
;;;   nonnegative. Assignment also requires k > 0, as the v512 kernel does.
;;;
;;; Numerics
;;;   The vector screen reads integer lanes, clears each sign and caps the exponent byte, so a signaling NaN
;;;   can't trap in the screen and still reads as a large magnitude. L2, cosine and norm work goes wide only
;;;   when the rows it reads are at or below 2^58, which keeps every f32 difference, square and product finite;
;;;   a tiny nonzero query, a nonfinite row, a cosine row whose squared norm is under 2^-80 and an awkward
;;;   supplied norm take that row or cell through scalar f64 instead. PQ goes wide only when the whole table is
;;;   at or below 2^97. Wide L2 and cosine sums drain their f32 lanes into f64 every 256 elements, and PQ sums
;;;   drain every 64 subquantizers, so accuracy doesn't decay with the width. The suite pins both drain sizes
;;;   and the PQ screen with exact cases that fail if any of them grows. Scalar f64 is the reference shape for
;;;   small widths too: d < 16 (and k < 2 for assignment), and PQ with m < 8. For PQ with m >= 8, n >= 128
;;;   runs 4-lane v128 while n < 128 runs the exact same 64-subquantizer f32-to-f64 block sum 4-row checked tiles + per-row tail,
;;;   so PQ bits and rankings are 100% invariant under any split down to n = 1. Exact-zero cells verify
;;;   equality/zero purely on IEEE-754 integer bits (immune to FTZ/DAZ), and cosine falls back to f64 whenever
;;;   a supplied norm makes qn * sqrt(bb) > 4 * denom (preventing amplified f32 cancellation). Assignment skips
;;;   bit-identical duplicate centroids without redoing in f64; genuine near-ties and tiny distances redo in
;;;   f64 so the smallest centroid index always wins and both tokens give the same ids. Numbers precede NaN,
;;;   infinity is a number for this purpose, and all-NaN keeps id 0 and canonical quiet NaN.
;;;
;;; Floating-point contract
;;;   No input raises FE_INVALID, FE_OVERFLOW or FE_DIVBYZERO here. Finite rows are screened before f32 work,
;;;   narrow results past the f32 range are stored as infinity from their bits, and the scalar leaves classify
;;;   NaN and infinity from integer bits before they do any arithmetic. INEXACT and UNDERFLOW may still be set,
;;;   as they are by ordinary rounding. NaN data gives the canonical quiet NaN 0x7fc00000 in every cell that
;;;   reads it, signaling NaNs included, and payloads aren't preserved. The algebra itself is the usual IEEE
;;;   one: same-signed infinities at one L2 lane give NaN while any other infinite lane makes the distance
;;;   infinite, PQ infinities of both signs give NaN, and cosine follows its formula, including +0 for a zero
;;;   denominator with a numeric dot product and NaN where the formula forms 0 * Inf or Inf / Inf. Negative
;;;   supplied norms aren't repaired, since the v512 kernel doesn't repair them either.
;;;
;;; Exports: v128_kmeans_assign_f32, v128_l2_dist_batch_f32, v128_cosine_sim_batch_f32, v128_pq_adc_scan_f32,
;;; v128_kmeans_check_overlap (-1 for null, tagged null, wrap or an end past the limit; 1 when half-open spans
;;; share a byte; else 0), v128_kmeans_init, v128_kmeans_has_simd and v128_kmeans_active. The names stay clear
;;; of the layout module's, and the suite checks that against simd_v128_layout.als whenever that file is present.
;;; Inner quoted forms start at column zero, so the suite's source mutator can find each definition by name.

;; Shared kernels and arch-independent helpers. The build extracts this only as part of v128-kmeans-x64 or
;; v128-kmeans-a64, since the matching address group supplies km-null, km-span-ok and the overlap predicate.
(def v128-kmeans-common ()
  '(
;; Accept a caller token naming one of the two paths, and refuse anything else rather than guessing.
(def- km-token ((simd i64)) -> i64 (return (if (or (= simd 0) (= simd 1)) 1 0)))

;; Accept a dimension in [0, 2^30], so products of two dimensions can't pass 2^60.
(def- km-count ((n i64)) -> i64 (return (if (or (< n 0) (> n 1073741824)) 0 1)))

;; Accept a declared length that covers need elements. Capping it at 2^60 first means the byte length the
;; address checks form afterwards can't wrap.
(def- km-length ((length i64) (need i64)) -> i64
  (return (if (or (< length need) (> length 1152921504606846976)) 0 1)))

;; True when two byte spans are both valid addresses and share no byte. The predicate rejects a wrapped or
;; null span even when the other span is empty, so a peer can't hide a bad range.
(def- km-apart ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (if (= (call-leaf v128_kmeans_check_overlap a an b bn) 0) 1 0)))

;; Both architectures here have baseline v128, so off is a host policy bit rather than a CPU probe.
(def v128_kmeans_init ((off i64)) -> i64 (return (if (= off 0) 1 0)))

;; Inspect a caller-owned token. Nothing is cached, so this can't disagree with the next kernel call.
(def v128_kmeans_has_simd ((simd i64)) -> i64 (return (if (= simd 1) 1 0)))

;; Mirror has_simd under the name dispatch code already uses, with the same stateless contract.
(def v128_kmeans_active ((simd i64)) -> i64 (return (call-leaf v128_kmeans_has_simd simd)))

;; Magnitude bits of an f32, read as an integer so a signaling NaN stays quiet.
(def- km-mag ((x f32)) -> i64 (return (bit-and (f32->bits x) 0x7fffffff)))

;; True when magnitude bits name a NaN, quiet or signaling.
(def- km-nan-bits ((m i64)) -> i64 (return (if (> m 0x7f800000) 1 0)))

;; True when an f64 is a NaN, tested on its bits because a float comparison with NaN raises FE_INVALID.
(def- km-nan64 ((v f64)) -> i64
  (return (if (> (bit-and (f64->bits v) 0x7fffffffffffffff) 0x7ff0000000000000) 1 0)))

;; A row pointer at an element offset, keeping any address tag.
(def- km-at ((p (ptr f32)) (off i64)) -> (values (ptr f32) i64)
  (return (values (+ (ptr-addr p) (* off 4)) 0)))

;; Retype f32 storage as bytes for the integer screen. The address doesn't change, tags included.
(def- km-bytes ((p (ptr f32))) -> (values (ptr u8) i64) (return (values (ptr-addr p) 0)))

;; Largest capped magnitude in n values, as f32 bits. Integer lanes clear the sign and cap the top byte at
;; 0x7e, so the float maximum that follows sees only finite lanes while NaN and infinity still read large.
;; Every lane gets screened, tails included, which is what stops one huge value hiding in a short remainder.
(def- km-peak ((p (ptr f32)) (off i64) (n i64)) -> i64
  (let-mv ((w (ptr u8)) (_z i64)) (call-leaf km-bytes p)
    (let* ((ff u8x16 (v128-splat-u8 255)) (sgn u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7fff)))
           (cap u8x16 (v128-unpacklo-u8 ff (v128-splat-i16 0x7eff)))
           (m f32x4 (v128-splat-f32 0.0)) (j i64 0))
      (while (<= j (- n 8))
        (let ((v u8x16 (v128-u8x16-min (v128-u8x16-and (load-v128-u8 w (* (+ off j) 4)) sgn) cap)))
          (set! m (v128-f32x4-max m (v128-shuffle-f32 v v 228))))
        (let ((v u8x16 (v128-u8x16-min (v128-u8x16-and (load-v128-u8 w (* (+ off (+ j 4)) 4)) sgn) cap)))
          (set! m (v128-f32x4-max m (v128-shuffle-f32 v v 228))))
        (set! j (+ j 8)))
      (if (<= j (- n 4))
        (progn
          (let ((v u8x16 (v128-u8x16-min (v128-u8x16-and (load-v128-u8 w (* (+ off j) 4)) sgn) cap)))
            (set! m (v128-f32x4-max m (v128-shuffle-f32 v v 228))))
          (set! j (+ j 4))))
      (let ((top i64 (f32->bits (v128-reduce-max-f32 m))))
        (while (< j n)
          (let ((v i64 (call-leaf km-mag (load-f32 p (+ off j)))))
            (if (> v top) (set! top v)))
          (set! j (+ j 1)))
        (return top)))))

;; True when a screened peak is at most 2^58. Two such rows differ by at most 2^59, so a square or product
;; stays under 2^118 and a drained block of 256 can't leave the f32 range.
(def- km-bounded ((peak i64)) -> i64 (return (if (<= peak 0x5c800000) 1 0)))

;; True for a nonzero peak under 2^-40. Squares of such a row can underflow f32 even though the f64 answer
;; is ordinary, so the row takes the scalar leaf; an all-zero row is exact either way and doesn't count.
(def- km-tiny ((peak i64)) -> i64 (return (if (and (!= peak 0) (< peak 0x2b800000)) 1 0)))

;; Narrow an f64 result without raising anything. NaN and infinity come from their bits, and so does a finite
;; value past the round-to-nearest midpoint, which a plain conversion would flag as overflow.
(def- km-narrow ((v f64)) -> f32
  (let ((m i64 (bit-and (f64->bits v) 0x7fffffffffffffff)) (sgn i64 (bit-and (f64->bits v) 0x8000000000000000)))
    (if (> m 0x7ff0000000000000) (return (bits->f32 0x7fc00000)))
    (if (= m 0x7ff0000000000000) (return (bits->f32 (if (= sgn 0) 0x7f800000 0xff800000))))
    (if (>= m 0x47effffff0000000) (return (bits->f32 (if (= sgn 0) 0x7f800000 0xff800000))))
    (return (f64->f32 v))))

;; Squared L2 distance in f64, classifying each lane as an integer first. A NaN lane, or two infinities with
;; the same sign at one lane, makes the distance NaN; any other infinite lane makes it infinite.
(def- km-l2-64 ((x (ptr f32)) (xo i64) (c (ptr f32)) (co i64) (d i64)) -> f64
  (let ((j i64 0) (sum f64 0.0) (bad i64 0) (inf i64 0))
    (while (< j d)
      (let* ((a f32 (load-f32 x (+ xo j))) (b f32 (load-f32 c (+ co j)))
             (am i64 (bit-and (f32->bits a) 0x7fffffff)) (bm i64 (bit-and (f32->bits b) 0x7fffffff)))
        (cond
          ((and (< am 0x7f800000) (< bm 0x7f800000))
           (let ((v f64 (f64- (f32->f64 a) (f32->f64 b)))) (set! sum (f64+ sum (f64* v v)))))
          ((or (> am 0x7f800000) (> bm 0x7f800000)) (set! bad 1))
          (t (if (and (= am 0x7f800000) (= bm 0x7f800000) (= (f32->bits a) (f32->bits b)))
               (set! bad 1)
               (set! inf 1)))))
      (set! j (+ j 1)))
    (if (= bad 1) (return (bits->f64 0x7ff8000000000000)))
    (if (= inf 1) (return (bits->f64 0x7ff0000000000000)))
    (return sum)))

;; Pure integer-bit row equality (treats +0.0 == -0.0, immune to FTZ/DAZ; assumes finite screened rows).
(def- km-eq-bits ((x (ptr f32)) (xo i64) (c (ptr f32)) (co i64) (d i64)) -> i64
  (let ((j i64 0) (eq i32x4 (v128-splat-i32 0)))
    (while (<= j (- d 4))
      (let* ((u i32x4 (v128-i32x4-shl (load-v128-f32 x (+ xo j)) 0))
             (v i32x4 (v128-i32x4-shl (load-v128-f32 c (+ co j)) 0)))
        (set! eq (v128-i32x4-add eq (v128-i32x4-eq u v))))
      (set! j (+ j 4)))
    (if (!= (v128-reduce-add-i32 eq) (- 0 j))
      (let ((k i64 0))
        (while (< k j)
          (let ((a i64 (f32->bits (load-f32 x (+ xo k)))) (b i64 (f32->bits (load-f32 c (+ co k)))))
            (if (and (!= a b) (!= (bit-and (bit-or a b) 0x7fffffff) 0)) (return 0)))
          (set! k (+ k 1)))))
    (while (< j d)
      (let ((a i64 (f32->bits (load-f32 x (+ xo j)))) (b i64 (f32->bits (load-f32 c (+ co j)))))
        (if (and (!= a b) (!= (bit-and (bit-or a b) 0x7fffffff) 0)) (return 0)))
      (set! j (+ j 1)))
    (return 1)))

;; Pure integer-bit all-zero row check (treats +0.0 and -0.0 as zero, immune to FTZ/DAZ).
(def- km-zero-bits ((p (ptr f32)) (off i64) (d i64)) -> i64
  (let ((j i64 0) (zero i32x4 (v128-splat-i32 0)))
    (while (<= j (- d 4))
      (if (!= (v128-reduce-add-i32 (v128-i32x4-eq (v128-i32x4-shl (load-v128-f32 p (+ off j)) 1) zero)) -4)
        (return 0))
      (set! j (+ j 4)))
    (while (< j d)
      (if (!= (bit-and (f32->bits (load-f32 p (+ off j))) 0x7fffffff) 0) (return 0))
      (set! j (+ j 1)))
    (return 1)))
;; Squared L2 distance of two screened rows. Two f32 accumulators cover eight lanes at a time and drain into
;; f64 every 256 elements, so a long row keeps the accuracy of a short block instead of absorbing its tail.
;; Only when total == 0.0 does an integer-bit equality check run (immune to FTZ/DAZ, zero cost on normal cells).
(def- km-l2-128 ((x (ptr f32)) (xo i64) (c (ptr f32)) (co i64) (d i64)) -> f64
  (let ((j i64 0) (total f64 0.0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 256) d) (+ j 256) d)) (a0 f32x4 (v128-splat-f32 0.0))
            (a1 f32x4 (v128-splat-f32 0.0)) (tail f32 0.0))
        (while (<= j (- end 8))
          (let ((e f32x4 (v128-f32x4-sub (load-v128-f32 x (+ xo j)) (load-v128-f32 c (+ co j)))))
            (set! a0 (v128-fma-f32 a0 e e)))
          (let ((e f32x4 (v128-f32x4-sub (load-v128-f32 x (+ xo (+ j 4))) (load-v128-f32 c (+ co (+ j 4))))))
            (set! a1 (v128-fma-f32 a1 e e)))
          (set! j (+ j 8)))
        (if (<= j (- end 4))
          (progn
            (let ((e f32x4 (v128-f32x4-sub (load-v128-f32 x (+ xo j)) (load-v128-f32 c (+ co j)))))
              (set! a0 (v128-fma-f32 a0 e e)))
            (set! j (+ j 4))))
        (while (< j end)
          (let ((e f32 (f32- (load-f32 x (+ xo j)) (load-f32 c (+ co j)))))
            (set! tail (f32+ tail (f32* e e))))
          (set! j (+ j 1)))
        (set! total (f64+ total (f64+ (f32->f64 (v128-reduce-add-f32 a0))
                                      (f64+ (f32->f64 (v128-reduce-add-f32 a1)) (f32->f64 tail)))))))
    (if (= (f64-eq total 0.0) 1)
      (if (= (call-leaf km-eq-bits x xo c co d) 1) (return -1.0)))
    (return total)))

;; Store one assignment. A NaN distance arrives with id 0 and leaves as the canonical quiet NaN.
(def- km-assign-put ((cid (ptr u32 mut)) (dist (ptr f32 mut)) (i i64) (id i64) (v f64)) -> i64
  (put-u32! cid i id)
  (put-f32! dist i (call-leaf km-narrow v))
  (return 0))

;; Assign one point in f64. Only a strictly smaller distance replaces the best centroid, which is the whole
;; tie rule: equal distances keep the index that the scan reached first.
(def- km-assign-64 ((x (ptr f32)) (xo i64) (c (ptr f32)) (k i64) (d i64)
                    (cid (ptr u32 mut)) (dist (ptr f32 mut)) (i i64)) -> i64
  (let ((best f64 0.0) (id i64 0) (have i64 0) (j i64 0))
    (while (< j k)
      (let ((v f64 (call-leaf km-l2-64 x xo c (* j d) d)))
        (if (= (call-leaf km-nan64 v) 0)
          (if (or (= have 0) (= (f64-lt v best) 1))
            (progn (set! best v) (set! id j) (set! have 1)))))
      (set! j (+ j 1)))
    (if (= have 0) (return (call-leaf km-assign-put cid dist i 0 (bits->f64 0x7ff8000000000000))))
    (return (call-leaf km-assign-put cid dist i id best))))

;; Assign one screened point, tracking the runner-up as well as the best. cwide says every centroid passed a
;; single contiguous screen; without it, each centroid is screened on its own so one huge centroid doesn't
;; send the rest through f64. A tiny minimum, or a runner-up inside the margin, redoes the point in f64.
(def- km-assign-128 ((x (ptr f32)) (xo i64) (c (ptr f32)) (k i64) (d i64) (cwide i64)
                     (cid (ptr u32 mut)) (dist (ptr f32 mut)) (i i64)) -> i64
  (let ((best f64 0.0) (next f64 0.0) (id i64 0) (have i64 0) (have2 i64 0) (j i64 0))
    (while (< j k)
      (let ((v f64 (if (= (if (= cwide 1) 1 (call-leaf km-bounded (call-leaf km-peak c (* j d) d))) 1)
                     (call-leaf km-l2-128 x xo c (* j d) d)
                     (call-leaf km-l2-64 x xo c (* j d) d))))
        ;; km-l2-128 returns -1.0 iff x and c are bit-identical (treating +0 == -0). When no earlier
        ;; centroid already produced best == 0.0, this centroid strictly beats every earlier one with exact
        ;; distance 0.0 and wins without redoing in f64; if best == 0.0 was already seen (e.g. subnormal diff
        ;; under FTZ/DAZ), clamp v to 0.0 so the tiny-minimum redo below routes to km-assign-64 for exact
        ;; agreement with the scalar path under every MXCSR FTZ/DAZ mode.
        (if (= (f64-lt v 0.0) 1)
          (if (or (= have 0) (= (f64-gt best 0.0) 1))
            (return (call-leaf km-assign-put cid dist i j 0.0))
            (set! v 0.0)))
        (if (= (call-leaf km-nan64 v) 0)
          (cond
            ((= have 0) (progn (set! best v) (set! id j) (set! have 1)))
            ((= (f64-lt v best) 1) (progn (set! next best) (set! have2 1) (set! best v) (set! id j)))
            ((or (= have2 0) (= (f64-lt v next) 1))
             (if (or (= (f64-eq v best) 0) (= (call-leaf km-eq-bits c (* id d) c (* j d) d) 0))
               (progn (set! next v) (set! have2 1)))))))
      (set! j (+ j 1)))
    (if (= have 0) (return (call-leaf km-assign-put cid dist i 0 (bits->f64 0x7ff8000000000000))))
    ;; An infinite best means no finite centroid existed, so there's nothing for f64 to decide. Otherwise a
    ;; minimum at or below 2^-90 may have lost underflowed squares, and 2^-15 of margin is several times the
    ;; drained-block error, so either one hands the point to the exact scan.
    (if (and (< (f64->bits best) 0x7ff0000000000000)
             (or (= (f64-le best 8.077935669463161e-28) 1)
                 (and (= have2 1)
                      (= (f64-le next (f64+ (f64* best 1.000030517578125) 7.888609052210118e-31)) 1))))
      (return (call-leaf km-assign-64 x xo c k d cid dist i)))
    (return (call-leaf km-assign-put cid dist i id best))))

;; Nearest centroid of each of n points: cid[i] holds the id and dist[i] its squared distance. Points that
;; screen badly go through f64 on their own, so a large neighbour doesn't change another point's bits.
(def v128_kmeans_assign_f32 ((x (ptr f32)) (xlen i64) (c (ptr f32)) (clen i64) (n i64) (k i64) (d i64)
                            (cid (ptr u32 mut)) (cidlen i64) (dist (ptr f32 mut)) (dl i64) (simd i64)) -> i64
  (if (or (= (call-leaf km-token simd) 0) (= (call-leaf km-count n) 0) (= (call-leaf km-count k) 0)
          (= (call-leaf km-count d) 0) (= k 0)) (return -1))
  (if (or (= (call-leaf km-length xlen (* n d)) 0) (= (call-leaf km-length clen (* k d)) 0)
          (= (call-leaf km-length cidlen n) 0) (= (call-leaf km-length dl n) 0)) (return -1))
  (let ((xa u64 (ptr-addr x)) (ca u64 (ptr-addr c)) (ia u64 (ptr-addr cid)) (da u64 (ptr-addr dist)))
    (if (or (= (call-leaf km-span-ok xa (* xlen 4)) 0) (= (call-leaf km-span-ok ca (* clen 4)) 0)
            (= (call-leaf km-span-ok ia (* cidlen 4)) 0) (= (call-leaf km-span-ok da (* dl 4)) 0)
            (= (call-leaf km-apart ia (* cidlen 4) xa (* xlen 4)) 0)
            (= (call-leaf km-apart ia (* cidlen 4) ca (* clen 4)) 0)
            (= (call-leaf km-apart da (* dl 4) xa (* xlen 4)) 0)
            (= (call-leaf km-apart da (* dl 4) ca (* clen 4)) 0)
            (= (call-leaf km-apart ia (* cidlen 4) da (* dl 4)) 0)) (return -1)))
  (if (= n 0) (return 0))
  (let ((wide i64 (if (and (= simd 1) (>= d 16) (>= k 2)) 1 0)) (cwide i64 0) (i i64 0))
    (if (= wide 1) (set! cwide (call-leaf km-bounded (call-leaf km-peak c 0 (* k d)))))
    (while (< i n)
      (let ((peak i64 (if (= wide 1) (call-leaf km-peak x (* i d) d) 0)))
        (if (and (= wide 1) (= (call-leaf km-bounded peak) 1) (= (call-leaf km-tiny peak) 0))
          (call-leaf km-assign-128 x (* i d) c k d cwide cid dist i)
          (call-leaf km-assign-64 x (* i d) c k d cid dist i)))
      (set! i (+ i 1)))
    (return 0)))

;; out[i * n + r] is the squared L2 distance of query i and database row r. One contiguous screen covers the
;; database in the common case; when it fails, rows are screened one at a time instead of falling back whole.
(def v128_l2_dist_batch_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64) (db (ptr f32)) (dblen i64)
                            (nq i64) (n i64) (d i64) (simd i64)) -> i64
  (if (or (= (call-leaf km-token simd) 0) (= (call-leaf km-count nq) 0) (= (call-leaf km-count n) 0)
          (= (call-leaf km-count d) 0)) (return -1))
  (if (or (= (call-leaf km-length olen (* nq n)) 0)
          (= (call-leaf km-length qlen (* nq d)) 0) (= (call-leaf km-length dblen (* n d)) 0)) (return -1))
  (let ((oa u64 (ptr-addr out)) (qa u64 (ptr-addr q)) (ba u64 (ptr-addr db)))
    (if (or (= (call-leaf km-span-ok oa (* olen 4)) 0) (= (call-leaf km-span-ok qa (* qlen 4)) 0)
            (= (call-leaf km-span-ok ba (* dblen 4)) 0)
            (= (call-leaf km-apart oa (* olen 4) qa (* qlen 4)) 0)
            (= (call-leaf km-apart oa (* olen 4) ba (* dblen 4)) 0)) (return -1)))
  (if (or (= nq 0) (= n 0)) (return 0))
  (let ((wide i64 (if (and (= simd 1) (>= d 16)) 1 0)) (bwide i64 0) (i i64 0))
    (if (= wide 1) (set! bwide (call-leaf km-bounded (call-leaf km-peak db 0 (* n d)))))
    (while (< i nq)
      (let* ((peak i64 (if (= wide 1) (call-leaf km-peak q (* i d) d) 0))
             (qwide i64 (if (and (= wide 1) (= (call-leaf km-bounded peak) 1) (= (call-leaf km-tiny peak) 0)) 1 0))
             (r i64 0))
        (while (< r n)
          ;; A wide distance at or below 2^-90 may have lost underflowed squares, which matters when a long
          ;; tiny row still adds up to a subnormal, so that cell gets redone in f64.
          (let ((v f64 (if (and (= qwide 1)
                                (= (if (= bwide 1) 1 (call-leaf km-bounded (call-leaf km-peak db (* r d) d))) 1))
                         (call-leaf km-l2-128 q (* i d) db (* r d) d)
                         (call-leaf km-l2-64 q (* i d) db (* r d) d))))
            (put-f32! out (+ (* i n) r)
              (if (= (f64-lt v 0.0) 1)
                0.0
                (call-leaf km-narrow
                  (if (and (= qwide 1) (= (if (= (call-leaf km-nan64 v) 1) 0 (f64-le v 8.077935669463161e-28)) 1))
                    (call-leaf km-l2-64 q (* i d) db (* r d) d)
                    v)))))
          (set! r (+ r 1))))
      (set! i (+ i 1)))
    (return 0)))

;; One cosine in f64, with NaN and infinity classified from bits so the formula's IEEE outcome comes out
;; without ever forming it in hardware. nvbits holds a supplied norm's bits, or -1 to compute the norm.
(def- km-cos-64 ((q (ptr f32)) (eps32 f32) (db (ptr f32)) (d i64) (nvbits i64))
  -> f32
  (let ((j i64 0) (dot f64 0.0) (qq f64 0.0) (bb f64 0.0) (bad i64 0)
        (dinf i64 0) (qinf i64 0) (binf i64 0) (eps f64 (f32->f64 eps32)))
    (while (< j d)
      (let* ((a f32 (load-f32 q j)) (b f32 (load-f32 db j))
             (am i64 (bit-and (f32->bits a) 0x7fffffff)) (bm i64 (bit-and (f32->bits b) 0x7fffffff)))
        (if (and (< am 0x7f800000) (< bm 0x7f800000))
          (let ((x f64 (f32->f64 a)) (y f64 (f32->f64 b)))
            (set! dot (f64+ dot (f64* x y)))
            (set! qq (f64+ qq (f64* x x)))
            (set! bb (f64+ bb (f64* y y))))
          (progn
            ;; Norms collect every finite lane on their own side. A query lane next to an infinite database
            ;; lane still counts towards |q|, which is what decides the denominator's sign below.
            (if (< am 0x7f800000) (let ((x f64 (f32->f64 a))) (set! qq (f64+ qq (f64* x x)))))
            (if (< bm 0x7f800000) (let ((y f64 (f32->f64 b))) (set! bb (f64+ bb (f64* y y)))))
            (cond
              ((or (> am 0x7f800000) (> bm 0x7f800000)) (set! bad 1))
              (t (progn
                   (if (= am 0x7f800000) (set! qinf 1))
                   (if (= bm 0x7f800000) (set! binf 1))
                   ;; Inf times zero is NaN, and so is a dot product that's seen both infinity signs.
                   (if (or (and (= am 0x7f800000) (= bm 0)) (and (= bm 0x7f800000) (= am 0)))
                     (set! bad 1)
                     (let ((sg i64 (if (= (bit-and (bit-xor (f32->bits a) (f32->bits b)) 0x80000000) 0) 1 -1)))
                       (if (and (!= dinf 0) (!= dinf sg)) (set! bad 1) (set! dinf sg))))))))))
      (set! j (+ j 1)))
    (if (= bad 1) (return (bits->f32 0x7fc00000)))
    (if (< nvbits 0)
      (progn
        ;; An infinite lane makes a norm infinite and the dot infinite or NaN, so the quotient is NaN.
        (if (or (= qinf 1) (= binf 1)) (return (bits->f32 0x7fc00000)))
        (let ((den f64 (f64+ (f64* (f64-sqrt qq) (f64-sqrt bb)) eps)))
          (if (= (f64-eq den 0.0) 1) (return 0.0))
          (return (call-leaf km-narrow (f64/ dot den)))))
      (let* ((nv f32 (bits->f32 nvbits)) (nm i64 (call-leaf km-mag nv)) (qn f64 (f64-sqrt qq)))
        (if (= (call-leaf km-nan-bits nm) 1) (return (bits->f32 0x7fc00000)))
        (if (= nm 0x7f800000)
          (progn
            ;; 0 * Inf and Inf / Inf are NaN; a finite dot over an infinite denominator keeps its signed zero.
            (if (or (!= dinf 0) (= (f64-eq qn 0.0) 1) (= qinf 1)) (return (bits->f32 0x7fc00000)))
            (return (bits->f32
                      (if (= (if (= (bit-and (f32->bits nv) 0x80000000) 0) 0 1) (f64-lt dot 0.0))
                        0 0x80000000)))))
        (if (= qinf 1) (return (bits->f32 0x7fc00000)))
        (let ((den f64 (f64+ (f64* qn (f32->f64 nv)) eps)))
          (if (= (f64-eq den 0.0) 1) (return 0.0))
          (if (!= dinf 0)
            (return (bits->f32 (if (= (if (> dinf 0) 1 0) (f64-gt den 0.0)) 0x7f800000 0xff800000))))
          (return (call-leaf km-narrow (f64/ dot den))))))))

;; Squared norm of a screened row, drained on the same 256-element block as the distance leaves.
(def- km-sumsq-128 ((p (ptr f32)) (off i64) (d i64)) -> f64
  (let ((j i64 0) (total f64 0.0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 256) d) (+ j 256) d)) (a0 f32x4 (v128-splat-f32 0.0))
            (a1 f32x4 (v128-splat-f32 0.0)) (tail f32 0.0))
        (while (<= j (- end 8))
          (let ((v f32x4 (load-v128-f32 p (+ off j)))) (set! a0 (v128-fma-f32 a0 v v)))
          (let ((v f32x4 (load-v128-f32 p (+ off (+ j 4))))) (set! a1 (v128-fma-f32 a1 v v)))
          (set! j (+ j 8)))
        (if (<= j (- end 4))
          (progn (let ((v f32x4 (load-v128-f32 p (+ off j)))) (set! a0 (v128-fma-f32 a0 v v)))
                 (set! j (+ j 4))))
        (while (< j end)
          (let ((v f32 (load-f32 p (+ off j)))) (set! tail (f32+ tail (f32* v v))))
          (set! j (+ j 1)))
        (set! total (f64+ total (f64+ (f32->f64 (v128-reduce-add-f32 a0))
                                      (f64+ (f32->f64 (v128-reduce-add-f32 a1)) (f32->f64 tail)))))))
    (return total)))

;; Dot product and database squared norm together, since both read the database row. Computing the norm even
;; when the caller supplies one is what lets a tiny row or underestimated supplied norm fall back to f64.
;; Only when bb == 0.0 does an integer-bit all-zero check run (immune to FTZ/DAZ, zero cost on normal rows).
(def- km-dotbb-128 ((q (ptr f32)) (qo i64) (db (ptr f32)) (ro i64) (d i64)) -> (values f64 f64)
  (let ((j i64 0) (dot f64 0.0) (bb f64 0.0))
    (while (< j d)
      (let ((end i64 (if (< (+ j 256) d) (+ j 256) d)) (a0 f32x4 (v128-splat-f32 0.0))
            (b0 f32x4 (v128-splat-f32 0.0)) (td f32 0.0) (tb f32 0.0))
        (while (<= j (- end 4))
          (let ((v f32x4 (load-v128-f32 db (+ ro j))))
            (set! a0 (v128-fma-f32 a0 (load-v128-f32 q (+ qo j)) v))
            (set! b0 (v128-fma-f32 b0 v v)))
          (set! j (+ j 4)))
        (while (< j end)
          (let ((x f32 (load-f32 q (+ qo j))) (y f32 (load-f32 db (+ ro j))))
            (set! td (f32+ td (f32* x y)))
            (set! tb (f32+ tb (f32* y y))))
          (set! j (+ j 1)))
        (set! dot (f64+ dot (f64+ (f32->f64 (v128-reduce-add-f32 a0)) (f32->f64 td))))
        (set! bb (f64+ bb (f64+ (f32->f64 (v128-reduce-add-f32 b0)) (f32->f64 tb))))))
    (if (= (f64-eq bb 0.0) 1)
      (if (= (call-leaf km-zero-bits db ro d) 1) (return (values dot -1.0))))
    (return (values dot bb))))

;; One cosine cell. A wide query, an ordinary supplied norm and a screened row take the vector dot product;
;; anything else, and a row whose squared norm is too small for f32 squares, takes the f64 leaf.
(def- km-cos-cell ((q (ptr f32)) (qo i64) (db (ptr f32)) (r i64) (d i64) (norms (ptr f32)) (eps f32)
                   (qwide i64) (bwide i64) (qn f64)) -> f32
  (let ((nok i64 1) (has i64 (if (= (call-leaf km-null (ptr-addr norms)) 1) 0 1)))
    (if (and (= qwide 1) (= has 1))
      (let ((nv f32 (load-f32 norms r)))
        (if (or (> (call-leaf km-mag nv) 0x7f7fffff)
                (and (!= (bit-and (f32->bits nv) 0x80000000) 0) (!= (call-leaf km-mag nv) 0)))
          (set! nok 0))))
    (if (and (= qwide 1) (= nok 1)
             (= (if (= bwide 1) 1 (call-leaf km-bounded (call-leaf km-peak db (* r d) d))) 1))
      (let-mv ((dot f64) (bb f64)) (call-leaf km-dotbb-128 q qo db (* r d) d)
        (if (= (f64-lt bb 0.0) 1) (return 0.0))
        (if (= (f64-ge bb 8.271806125530277e-25) 1)
          (let ((den f64 (f64+ (f64* qn (if (= has 1) (f32->f64 (load-f32 norms r)) (f64-sqrt bb))) (f32->f64 eps))))
            (if (or (= has 0) (= (f64-le (f64* (f64* qn qn) bb) (f64* 16.0 (f64* den den))) 1))
              (return (if (= (f64-eq den 0.0) 1) 0.0 (call-leaf km-narrow (f64/ dot den)))))))))
    (let-mv ((qp (ptr f32)) (_a i64)) (call-leaf km-at q qo)
      (let-mv ((bp (ptr f32)) (_b i64)) (call-leaf km-at db (* r d))
        (return (call-leaf km-cos-64 qp eps bp d
                  (if (= has 1) (f32->bits (load-f32 norms r)) -1)))))))

;; out[i * n + r] = dot(q_i, db_r) / (|q_i| * |db_r| + eps), with eps finite and nonnegative. norms holds the
;; n database norms, or it's null with nlen = 0 and the kernel computes them.
(def v128_cosine_sim_batch_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64) (db (ptr f32)) (dblen i64)
                               (norms (ptr f32)) (nlen i64) (nq i64) (n i64) (d i64) (eps f32) (simd i64)) -> i64
  (if (or (= (call-leaf km-token simd) 0) (= (call-leaf km-count nq) 0) (= (call-leaf km-count n) 0)
          (= (call-leaf km-count d) 0)) (return -1))
  (if (or (= (call-leaf km-length olen (* nq n)) 0)
          (= (call-leaf km-length qlen (* nq d)) 0) (= (call-leaf km-length dblen (* n d)) 0)
          (> (call-leaf km-mag eps) 0x7f7fffff)
          (and (!= (bit-and (f32->bits eps) 0x80000000) 0) (!= (call-leaf km-mag eps) 0))) (return -1))
  (let ((oa u64 (ptr-addr out)) (qa u64 (ptr-addr q)) (ba u64 (ptr-addr db)) (na u64 (ptr-addr norms))
        (has i64 (if (= (call-leaf km-null (ptr-addr norms)) 1) 0 1)))
    (if (or (= (call-leaf km-span-ok oa (* olen 4)) 0) (= (call-leaf km-span-ok qa (* qlen 4)) 0)
            (= (call-leaf km-span-ok ba (* dblen 4)) 0)
            (= (call-leaf km-apart oa (* olen 4) qa (* qlen 4)) 0)
            (= (call-leaf km-apart oa (* olen 4) ba (* dblen 4)) 0)) (return -1))
    (if (= has 0)
      (if (!= nlen 0) (return -1))
      (if (or (= (call-leaf km-length nlen n) 0) (= (call-leaf km-span-ok na (* nlen 4)) 0)
              (= (call-leaf km-apart oa (* olen 4) na (* nlen 4)) 0)) (return -1)))
    (if (or (= nq 0) (= n 0)) (return 0))
    (let ((wide i64 (if (and (= simd 1) (>= d 16)) 1 0)) (bwide i64 0) (i i64 0))
      (if (= wide 1) (set! bwide (call-leaf km-bounded (call-leaf km-peak db 0 (* n d)))))
      (while (< i nq)
        (let* ((peak i64 (if (= wide 1) (call-leaf km-peak q (* i d) d) 0))
               (qzero i64 (if (and (= wide 1) (= peak 0) (= bwide 1) (= (call-leaf km-zero-bits q (* i d) d) 1)) 1 0))
               (qwide i64 (if (and (= wide 1) (= (call-leaf km-bounded peak) 1) (!= peak 0)
                                   (= (call-leaf km-tiny peak) 0)) 1 0))
               (qn f64 (if (= qwide 1) (f64-sqrt (call-leaf km-sumsq-128 q (* i d) d)) 0.0)) (r i64 0))
          (while (< r n)
            (let ((zfast i64 0))
              (if (= qzero 1)
                (if (= has 0)
                  (set! zfast 1)
                  (let ((nv f32 (load-f32 norms r)))
                    (if (and (<= (call-leaf km-mag nv) 0x7f7fffff)
                             (or (= (bit-and (f32->bits nv) 0x80000000) 0) (= (call-leaf km-mag nv) 0)))
                      (set! zfast 1)))))
              (if (= zfast 1)
                (put-f32! out (+ (* i n) r) 0.0)
                (put-f32! out (+ (* i n) r) (call-leaf km-cos-cell q (* i d) db r d norms eps qwide bwide qn))))
            (set! r (+ r 1))))
        (set! i (+ i 1)))
      (return 0))))

;; PQ rows [start, end) in f64. Entries are classified from bits, so infinities of both signs give NaN and a
;; signaling NaN entry can't trap on its way to the canonical one.
(def- km-pq-64 ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (start i64) (end i64) (m i64)) -> i64
  (let ((r i64 start))
    (while (< r end)
      (let ((s i64 0) (o i64 (* r m)) (sum f64 0.0) (bad i64 0) (inf i64 0))
        (while (< s m)
          (let* ((v f32 (load-f32 lut (+ (* s 256) (load-u8 codes (+ o s))))) (vm i64 (bit-and (f32->bits v) 0x7fffffff)))
            (cond
              ((< vm 0x7f800000) (set! sum (f64+ sum (f32->f64 v))))
              ((> vm 0x7f800000) (set! bad 1))
              (t (let ((sg i64 (if (= (bit-and (f32->bits v) 0x80000000) 0) 1 -1)))
                   (if (and (!= inf 0) (!= inf sg)) (set! bad 1) (set! inf sg))))))
          (set! s (+ s 1)))
        (put-f32! out r
          (cond ((= bad 1) (bits->f32 0x7fc00000))
                ((> inf 0) (bits->f32 0x7f800000))
                ((< inf 0) (bits->f32 0xff800000))
                (t (call-leaf km-narrow sum)))))
      (set! r (+ r 1)))
    (return 0)))

;; Four PQ codes at a time, one per lane. Scalar gathers build each subquantizer's four lanes with unpacks
;; (staging them in memory would stall on store forwarding), the lanes add them in f32, and the block drains
;; into four f64 totals every 64 subquantizers before the results are stored
;; back as one vector. The caller has screened the table to 2^97, so a block of 64 can't overflow f32.
(def- km-pq-128 ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (r i64) (m i64)) -> i64
  (let ((s i64 0) (t0 f64 0.0) (t1 f64 0.0) (t2 f64 0.0) (t3 f64 0.0)
        (o0 i64 (* r m)) (o1 i64 (* (+ r 1) m)) (o2 i64 (* (+ r 2) m)) (o3 i64 (* (+ r 3) m)))
    (while (< s m)
      (let ((end i64 (if (< (+ s 64) m) (+ s 64) m)) (acc f32x4 (v128-splat-f32 0.0)))
        (while (< s end)
          (let* ((base i64 (* s 256))
                 (x f32x4 (v128-unpacklo-f32 (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o0 s)))))
                                             (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o1 s)))))))
                 (y f32x4 (v128-unpacklo-f32 (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o2 s)))))
                                             (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o3 s))))))))
            (set! acc (v128-f32x4-add acc (v128-unpacklo-f64 x y))))
          (set! s (+ s 1)))
        (set! t0 (f64+ t0 (f32->f64 (v128-extract-f32 acc 0))))
        (set! t1 (f64+ t1 (f32->f64 (v128-extract-f32 acc 1))))
        (set! t2 (f64+ t2 (f32->f64 (v128-extract-f32 acc 2))))
        (set! t3 (f64+ t3 (f32->f64 (v128-extract-f32 acc 3))))))
    (let* ((x f32x4 (v128-unpacklo-f32 (v128-splat-f32 (call-leaf km-narrow t0))
                                        (v128-splat-f32 (call-leaf km-narrow t1))))
           (y f32x4 (v128-unpacklo-f32 (v128-splat-f32 (call-leaf km-narrow t2))
                                        (v128-splat-f32 (call-leaf km-narrow t3)))))
      (put-v128-f32! out r (v128-unpacklo-f64 x y)))
    (return 0)))

;; Four-row checked PQ tile matching km-pq-128's 64-subquantizer f32-to-f64 block order bit-for-bit without
;; pre-scanning the whole LUT. Integer bit bounds run before every f32 add so sNaN/Inf/>2^97 entries never
;; trap; if any lane in the tile reads an entry past 2^97 (or nonfinite), the four rows redo independently
;; through km-pq-rows so clean peer rows keep their exact 64-subquantizer f32->f64 bits.
(def- km-pq-rows ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (start i64) (end i64) (m i64)) -> i64
  (let ((r i64 start))
    (while (< r end)
      (let ((off i64 (* r m)) (t0 f64 0.0) (p i64 0) (ok i64 1))
        (while (and (< p m) (= ok 1))
          (let ((stop i64 (if (< (+ p 64) m) (+ p 64) m)) (acc f32 0.0))
            (while (and (< p stop) (= ok 1))
              (let ((v f32 (load-f32 lut (+ (* p 256) (load-u8 codes (+ off p))))))
                (if (> (bit-and (f32->bits v) 0x7fffffff) 0x70000000)
                  (set! ok 0)
                  (set! acc (f32+ acc v))))
              (set! p (+ p 1)))
            (set! t0 (f64+ t0 (f32->f64 acc)))))
        (if (= ok 1)
          (put-f32! out r (call-leaf km-narrow t0))
          (call-leaf km-pq-64 out codes lut r (+ r 1) m)))
      (set! r (+ r 1)))
    (return 0)))

(def- km-pq-128-checked ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (r i64) (m i64)) -> i64
  (let* ((bias i32x4 (v128-splat-i32 -2147483648)) (lim i32x4 (v128-splat-i32 1610612738))
         (s i64 0) (t0 f64 0.0) (t1 f64 0.0) (t2 f64 0.0) (t3 f64 0.0)
         (o0 i64 (* r m)) (o1 i64 (* (+ r 1) m)) (o2 i64 (* (+ r 2) m)) (o3 i64 (* (+ r 3) m)))
    (while (< s m)
      (let ((end i64 (if (< (+ s 64) m) (+ s 64) m)) (acc f32x4 (v128-splat-f32 0.0)))
        (while (< s end)
          (let* ((base i64 (* s 256))
                 (x f32x4 (v128-unpacklo-f32 (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o0 s)))))
                                             (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o1 s)))))))
                 (y f32x4 (v128-unpacklo-f32 (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o2 s)))))
                                             (v128-splat-f32 (load-f32 lut (+ base (load-u8 codes (+ o3 s)))))))
                 (w f32x4 (v128-unpacklo-f64 x y)))
            (if (!= (v128-reduce-add-i32 (v128-i32x4-gt lim (v128-i32x4-add (v128-i32x4-shl w 1) bias))) -4)
              (return (call-leaf km-pq-rows out codes lut r (+ r 4) m)))
            (set! acc (v128-f32x4-add acc w)))
          (set! s (+ s 1)))
        (set! t0 (f64+ t0 (f32->f64 (v128-extract-f32 acc 0))))
        (set! t1 (f64+ t1 (f32->f64 (v128-extract-f32 acc 1))))
        (set! t2 (f64+ t2 (f32->f64 (v128-extract-f32 acc 2))))
        (set! t3 (f64+ t3 (f32->f64 (v128-extract-f32 acc 3))))))
    (let* ((x f32x4 (v128-unpacklo-f32 (v128-splat-f32 (call-leaf km-narrow t0))
                                        (v128-splat-f32 (call-leaf km-narrow t1))))
           (y f32x4 (v128-unpacklo-f32 (v128-splat-f32 (call-leaf km-narrow t2))
                                        (v128-splat-f32 (call-leaf km-narrow t3)))))
      (put-v128-f32! out r (v128-unpacklo-f64 x y)))
    (return 0)))

;; Single-pass PQ scan matching km-pq-128's 64-subquantizer f32-to-f64 block order bit-for-bit without
;; scanning the whole LUT. Full 4-row tiles run through km-pq-128-checked (falling back per-row via
;; km-pq-rows if any lane touches >2^97 or nonfinite, so clean peers never change bits), and any <4 tail
;; rows run directly through km-pq-rows without overlapping completed rows.
(def- km-pq-small ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (start i64) (end i64) (m i64)) -> i64
  (let* ((n i64 (- end start)) (r i64 start) (full i64 (+ start (bit-and n -4))))
    (while (< r full)
      (call-leaf km-pq-128-checked out codes lut r m)
      (set! r (+ r 4)))
    (if (< full end) (call-leaf km-pq-rows out codes lut full end m))
    (return 0)))

;; out[i] = sum over s < m of lut[s * 256 + codes[i * m + s]], for n codes of m bytes, and m = 0 writes zeros.
;; For simd = 1 and m >= 8, n >= 128 pre-screens the whole LUT to 2^97 and runs km-pq-128, while n < 128 (or a
;; table with any entry past 2^97) runs km-pq-small in the exact same 64-subquantizer f32->f64 block
;; order, falling back to km-pq-64 only for individual rows that touch an entry past 2^97 or nonfinite.
(def v128_pq_adc_scan_f32 ((out (ptr f32 mut)) (olen i64) (codes (ptr u8)) (clen i64) (lut (ptr f32)) (llen i64)
                          (n i64) (m i64) (simd i64)) -> i64
  (if (or (= (call-leaf km-token simd) 0) (= (call-leaf km-count n) 0) (= (call-leaf km-count m) 0)) (return -1))
  (if (or (= (call-leaf km-length olen n) 0) (= (call-leaf km-length clen (* n m)) 0)
          (= (call-leaf km-length llen (* m 256)) 0)) (return -1))
  (let ((oa u64 (ptr-addr out)) (ca u64 (ptr-addr codes)) (la u64 (ptr-addr lut)))
    (if (or (= (call-leaf km-span-ok oa (* olen 4)) 0) (= (call-leaf km-span-ok ca clen) 0)
            (= (call-leaf km-span-ok la (* llen 4)) 0)
            (= (call-leaf km-apart oa (* olen 4) ca clen) 0)
            (= (call-leaf km-apart oa (* olen 4) la (* llen 4)) 0)) (return -1)))
  (if (and (= simd 1) (>= m 8))
    (if (and (>= n 128) (<= (call-leaf km-peak lut 0 (* m 256)) 0x70000000))
      (let ((r i64 0) (full i64 (bit-and n -4)))
        (while (< r full)
          (call-leaf km-pq-128 out codes lut r m)
          (set! r (+ r 4)))
        (if (< full n) (call-leaf km-pq-128 out codes lut (- n 4) m))
        (return 0))
      (return (call-leaf km-pq-small out codes lut 0 n m))))
  (call-leaf km-pq-64 out codes lut 0 n m)
  (return 0))
))

;; Full 64-bit address validation for x86-64 targets.
(def v128-kmeans-x64-addr ()
  '(
;; Only address zero is null here, so a top byte names different memory rather than a tag.
(def- km-null ((p u64)) -> i64 (return (if (= p 0) 1 0)))

;; True when a span is nonnull and doesn't wrap. The test works on the last byte, which is what lets a span
;; end at exactly 2^64 while one byte more is refused, and it runs for empty spans too.
(def- km-span-ok ((p u64) (bytes u64)) -> i64
  (if (= p 0) (return 0))
  (return (if (and (!= bytes 0) (u< (+ p (- bytes 1)) p)) 0 1)))

;; Half-open byte ranges: -1 when either is null or wraps, 1 when they share a byte, else 0. Both spans are
;; validated before the empty exit, so an empty peer can't pass a wrapped neighbour.
(def v128_kmeans_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf km-span-ok a an) 0) (= (call-leaf km-span-ok b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (if (u<= a b) (u< (- b a) an) (u< (- a b) bn)) 1 0)))
))

;; Top-byte-ignore address validation for AArch64 targets.
(def v128-kmeans-a64-addr ()
  '(
;; Null means untagged zero, which covers the 0xb4 and 0xb5 tagged nulls Android hands out.
(def- km-null ((p u64)) -> i64 (return (if (= (bit-and p 0x00ffffffffffffff) 0) 1 0)))

;; True when a span's untagged base is nonzero and its untagged end stays at or below 2^56. A huge length can
;; wrap the end back under the base, so that case gets tested as well as the limit.
(def- km-span-ok ((p u64) (bytes u64)) -> i64
  (let* ((up u64 (bit-and p 0x00ffffffffffffff)) (end u64 (+ (bit-and p 0x00ffffffffffffff) bytes)))
    (if (or (= up 0) (u< end up) (u> end 0x0100000000000000)) (return 0))
    (return 1)))

;; Half-open byte ranges under top-byte-ignore, untagged before every test. The same low 56 bits overlap
;; whether the tags are 0xb4 and 0xb5 or 0xb4 and none, and tagged nulls fail even for empty spans.
(def v128_kmeans_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= (call-leaf km-span-ok a an) 0) (= (call-leaf km-span-ok b bn) 0)) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (return (if (if (u<= ua ub) (u< (- ub ua) an) (u< (- ua ub) bn)) 1 0))))
))

;; Full x86-64 module: the shared kernels plus 64-bit address validation.
(def v128-kmeans-x64 () (append (v128-kmeans-common) (v128-kmeans-x64-addr)))

;; Full AArch64 module: the shared kernels plus top-byte-ignore address validation.
(def v128-kmeans-a64 () (append (v128-kmeans-common) (v128-kmeans-a64-addr)))
