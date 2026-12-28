;;; ext/ml/rt_aln/cpu/simd/simd_v512_ml_ops.als -- AVX-512 transformer kernels of the Pure-Alien CPU runtime
;;;
;;; LayerNorm, SwiGLU, GELU, rotary embedding and BF16 conversion in freestanding Typed Alien-S. There is no heap and no
;;; libc; the only undefined symbol is a weak environ for the CPU check. Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v512_ml_ops.als --target x86-64-linux -O2 --allow-fp-simd \
;;;     --verify-ir --out-obj simd_v512_ml_ops.o
;;;
;;; Dispatch: each kernel takes its 16-lane f32x16 path when (cpu-has-avx512) holds. Without AVX-512, or with
;;; ALIEN_NO_AVX512=1, it runs scalar f64 loops with the formulas of cpu/simd_kernels.aln, and SSE2 for BF16. Very short
;;; LayerNorm rows and RoPE heads always use the scalar loops, which are faster there.
;;;
;;; Calling convention:
;;;   - Dimensions first, then the destination, then the sources. Pointers need no alignment.
;;;   - A kernel checks every argument first, even when a dimension is 0. It returns -1 before any write if a dimension
;;;     is negative or above 2^30, a required pointer is NULL, or the destination overlaps a source in a way the kernel
;;;     does not allow. It returns 0 on success. Empty work returns 0 and touches no memory.
;;;   - dst may equal x, gate or up exactly. Any other overlap with a source is an error.
;;;   - No access leaves an operand: the last 1 to 15 elements use masked loads and stores, or shorter vectors in BF16.
;;;
;;; Range: an f32 step can overflow or underflow where the f64 fallback does not. LayerNorm, SwiGLU and RoPE therefore
;;; test the bits of their sources, which raises no floating-point exception, and use f32 only for tame values: 0 and
;;; the magnitudes below, for which no step leaves the range. All other values are wild. Only the vector of 16 elements
;;; that holds a wild value takes the f64 path, or a few more in a dense run of them.
;;;   - A fused a * b + c with c != 0 is 0 or at least 2^-48 * P, for the largest power of two P up to |c|. Either |a *
;;;     b| is below |c| / 2, or a * b is a multiple of 2^-48 * P.
;;;   - RoPE: tame products are 0 or in [2^-76, 2^126), so sums are 0 or in [2^-125, 2^127). The low ends for x and for
;;;     the cosines and sines multiply to 2^-76: see v5m-rope-rows. The high end is 2^63.
;;;   - SwiGLU: [2^-126, 2^31). No step overflows, and one underflows only if the result itself is below 2^-126. A
;;;     result next to 2^-126, where f32 rounding could decide that, takes the f64 path: see v5m-swiglu-512.
;;;   - LayerNorm: small x are always tame, unless the whole row is next to 0: see v5m-ln-center. gamma and beta depend
;;;     on each other: see v5m-ln-tables. An x from 2^31 on, or a variance out of range, changes every result of its
;;;     row, so that row takes the f64 path.
;;; GELU has no such test: for a nonzero |x| below 2^-39, a^2 or its rounding error may underflow. The result does not
;;; change, but the underflow flag can be set.
;;;
;;; v512 has no compare, shift, permute or narrowing, so three steps use other means:
;;;   - NaN lanes: min returns its second operand when either one is NaN.
;;;   - 2^k: adding k to 447 puts k + 191 into mantissa bits 15 to 22. Eight doublings move it up to the exponent field
;;;     and leave only the lowest exponent bit of 447 above it, in the sign. The result is -2^(k + 64).
;;;   - BF16 halfwords are packed and unpacked with 128-bit unpacks, so widening is the same code on both paths.

;; ---- Arguments ----

;; Returns 1 if [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and byte counts are unsigned. A range that
;; runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v512_ml_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Returns 1 when the kernels take their AVX-512 paths, else 0.
(def v512_ml_has_avx512 () -> i64
  (return (if (cpu-has-avx512) 1 0)))

;; Returns 1 if n is a valid dimension.
(def- v5m-dim-ok ((n i64)) -> i64
  (return (if (and (>= n 0) (<= n 1073741824)) 1 0)))

;; Returns 1 if n f32 values at d may be written while n values at s are read: the same range or disjoint ones.
(def- v5m-pair-ok ((d (ptr f32 mut)) (s (ptr f32)) (n i64)) -> i64
  (if (= (ptr-addr d) (ptr-addr s)) (return 1))
  (return (- 1 (call-leaf v512_ml_check_overlap (ptr-addr d) (* n 4) (ptr-addr s) (* n 4)))))

;; Returns 1 if every value in p[o .. o + n) is tame, else 0. A value is tame if its magnitude has f32 bits from `low`
;; up to, but not including, `limit`, or if it is 0 and `zero` is 1. NaN and infinity are never tame. A subnormal is
;; tame only if `low` is below 2^23: v5m-ln-tables uses 1 for a gamma with a beta that has no small value, where it is
;; safe. All other callers exclude subnormals.
;;   - With m the bits without the sign, the top bit of m + 2^31 - limit marks a large lane. The top bits of m - low
;;     and m - 1 differ only for a small lane that is not 0.
;;   - The last sum is exact: it adds a 1 or -1 per lane.
(def- v5m-tame ((p (ptr f32)) (o i64) (n i64) (low i64) (limit i64) (zero i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (mag i32x16 (v512-set1-i32 2147483647)) (big i32x16 (v512-set1-i32 (- 2147483648 limit)))
        (sub i32x16 (v512-set1-i32 (- 0 low))) (dec i32x16 (v512-set1-i32 (- 0 zero))) (acc i32x16 (v512-setzero-i512)))
    (while (<= (+ i 64) n)
      (let* ((j i64 (+ o i)) (a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p j)) mag))
             (b i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (+ j 16))) mag))
             (c i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (+ j 32))) mag))
             (d i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (+ j 48))) mag))
             (ab i32x16 (v512-or-i512 (v512-xor-i512 (v512-add-i32 a sub) (v512-add-i32 a dec))
                                      (v512-xor-i512 (v512-add-i32 b sub) (v512-add-i32 b dec))))
             (cd i32x16 (v512-or-i512 (v512-xor-i512 (v512-add-i32 c sub) (v512-add-i32 c dec))
                                      (v512-xor-i512 (v512-add-i32 d sub) (v512-add-i32 d dec)))))
        (set! a (v512-or-i512 (v512-add-i32 a big) (v512-add-i32 b big)))
        (set! c (v512-or-i512 (v512-add-i32 c big) (v512-add-i32 d big)))
        (set! acc (v512-or-i512 (v512-or-i512 acc (v512-or-i512 a c)) (v512-or-i512 ab cd))))
      (set! i (+ i 64)))
    (while (< i n)
      (let* ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535))
             (a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k p (+ o i))) mag))
             (w i32x16 (v512-or-i512 (v512-add-i32 a big) (v512-xor-i512 (v512-add-i32 a sub) (v512-add-i32 a dec)))))
        ;; Lanes past the end read as 0, which must not count if `zero` is 0.
        (set! acc (v512-or-i512 acc (v512-cast-f32->i512 (v512-maskz-mov-f32 k (v512-cast-i512->f32 w))))))
      (set! i (+ i 16)))
    (let ((ones f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 acc (v512-set1-i32 -2147483648))
                                                          (v512-cast-f32->i512 (v512-set1-f32 1.0))))))
      (return (if (= (f64-ge (f32->f64 (v512-reduce-add-f32 ones)) 16.0) 1) 1 0)))))

;; Finds the first vector with a wild lane, one that is not tame, in p[o ..] or q[r ..]. Vectors start every 16
;; elements. Returns the start in [i, n) of the first wild one, or n. i is a multiple of 16. `step` elements are tested
;; at first, then 256 at a time. In a step with a wild lane, steps of 64, 32 and 16 find its vector. A first step of 16
;; next to a wild vector keeps runs of them cheap.
(def- v5m-next-wild ((p (ptr f32)) (o i64) (q (ptr f32)) (r i64) (i i64) (n i64) (low i64) (limit i64)
                      (step i64)) -> i64
  (attrs avx512)
  (let ((next i64 256)
        (mag i32x16 (v512-set1-i32 2147483647))
        (big i32x16 (v512-set1-i32 (- 2147483648 limit)))
        (sub i32x16 (v512-set1-i32 (- 0 low)))
        (dec i32x16 (v512-set1-i32 -1))
        (top i32x16 (v512-set1-i32 -2147483648))
        (one f32x16 (v512-set1-f32 1.0)))
    (while (< i n)
      (let ((e i64 (if (< (- n i) step) n (+ i step)))
            (j i64 i)
            (acc i32x16 (v512-setzero-i512)))
        (while (<= (+ j 32) e)
          (let* ((a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (+ o j))) mag))
                 (b i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 p (+ (+ o j) 16))) mag))
                 (c i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 q (+ r j))) mag))
                 (d i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 q (+ (+ r j) 16))) mag))
                 (ab i32x16 (v512-or-i512 (v512-xor-i512 (v512-add-i32 a sub) (v512-add-i32 a dec))
                                          (v512-xor-i512 (v512-add-i32 b sub) (v512-add-i32 b dec))))
                 (cd i32x16 (v512-or-i512 (v512-xor-i512 (v512-add-i32 c sub) (v512-add-i32 c dec))
                                          (v512-xor-i512 (v512-add-i32 d sub) (v512-add-i32 d dec)))))
            (set! a (v512-or-i512 (v512-add-i32 a big) (v512-add-i32 b big)))
            (set! c (v512-or-i512 (v512-add-i32 c big) (v512-add-i32 d big)))
            (set! acc (v512-or-i512 (v512-or-i512 acc (v512-or-i512 a c)) (v512-or-i512 ab cd))))
          (set! j (+ j 32)))
        (while (< j e)
          (let* ((k i64 (if (< (- e j) 16) (- (shl 1 (- e j)) 1) 65535))
                 (a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k p (+ o j))) mag))
                 (c i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k q (+ r j))) mag)))
            (set! acc (v512-or-i512 acc (v512-or-i512 (v512-add-i32 a big) (v512-add-i32 c big))))
            (set! acc (v512-or-i512 acc (v512-or-i512 (v512-xor-i512 (v512-add-i32 a sub) (v512-add-i32 a dec))
                                                      (v512-xor-i512 (v512-add-i32 c sub) (v512-add-i32 c dec))))))
          (set! j (+ j 16)))
        (let ((ones f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 acc top) (v512-cast-f32->i512 one)))))
          (if (= (f64-ge (f32->f64 (v512-reduce-add-f32 ones)) 16.0) 1)
            (progn
              (if (= next 16) (return e))
              (set! i e)
              (set! step next))
            (progn
              (if (<= (- e i) 16) (return i))
              (set! step
                (cond
                  ((> (- e i) 64) 64)
                  ((> (- e i) 32) 32)
                  (t 16)))
              (set! next step))))))
    (return n)))

;; Log2 of the elements per bit in a map of n elements: at least 16, and at most 64 bits in all.
(def- v5m-map-shift ((n i64)) -> i64
  (let ((s i64 (- 64 (clz (shr (- n 1) 6)))))
    (return (if (< s 4) 4 s))))

;; Maps the wild vectors of p[0 .. n) and q[0 .. n) for the range [2^-38, 2^63): a bit is 1 if its elements hold one.
;; Returns the map and the span, which is the first wild vector plus 2^32 times the last one, or 0 and n if there is
;; none. Rows that share p and q then search only the parts of the span that have a 1.
(def- v5m-wild-map ((p (ptr f32)) (q (ptr f32)) (n i64)) -> (values i64 i64) (attrs avx512)
  (let ((map i64 0) (last i64 0) (s i64 (call-leaf v5m-map-shift n))
        (first i64 (call-leaf v5m-next-wild p 0 q 0 0 n 746586112 1593835520 256)))
    (let ((i i64 first))
      (while (< i n)
        (set! map (bit-or map (shl 1 (shr i s))))
        (set! last i)
        (set! i (call-leaf v5m-next-wild p 0 q 0 (+ i 16) n 746586112 1593835520 16))))
    (return (values map (+ first (shl last 32))))))

;; Returns the first wild vector of p[0 .. n) and q[0 .. n) from i on, or n, given their map and span.
(def- v5m-next-mapped ((map i64) (span i64) (p (ptr f32)) (q (ptr f32)) (i i64) (n i64)) -> i64 (attrs avx512)
  (if (<= i (bit-and span 4294967295)) (return (bit-and span 4294967295)))
  (if (> i (shr span 32)) (return n))
  (let ((s i64 (call-leaf v5m-map-shift n)) (last i64 (shr span 32)))
    (while (< i last)
      (let* ((c i64 (shr i s)) (skip i64 (ctz (shr map c))))
        (if (> skip 0) (set! i (shl (+ c skip) s)))
        (let* ((e i64 (shl (+ (+ c skip) 1) s)) (e i64 (if (< last e) last e))
               (j i64 (call-leaf v5m-next-wild p 0 q 0 i e 746586112 1593835520 16)))
          (if (< j e) (return j))
          (set! i e))))
    (return last)))

;; ---- LayerNorm ----

;; Returns 1 if every value in x[o .. o + n) is below 2^31 in magnitude, else 0. NaN and infinity give 0.
(def- v5m-ln-below ((x (ptr f32)) (o i64) (n i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (mag i32x16 (v512-set1-i32 2147483647)) (big i32x16 (v512-set1-i32 822083584))
        (acc i32x16 (v512-setzero-i512)))
    (while (<= (+ i 64) n)
      (let* ((j i64 (+ o i)) (a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x j)) mag))
             (b i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x (+ j 16))) mag))
             (c i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x (+ j 32))) mag))
             (d i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-loadu-f32 x (+ j 48))) mag)))
        (set! a (v512-or-i512 (v512-add-i32 a big) (v512-add-i32 b big)))
        (set! c (v512-or-i512 (v512-add-i32 c big) (v512-add-i32 d big)))
        (set! acc (v512-or-i512 acc (v512-or-i512 a c))))
      (set! i (+ i 64)))
    (while (< i n)
      (let ((k i64 (if (< (- n i) 16) (- (shl 1 (- n i)) 1) 65535)))
        (set! acc (v512-or-i512 acc
                    (v512-add-i32 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k x (+ o i))) mag) big))))
      (set! i (+ i 16)))
    (let ((ones f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 acc (v512-set1-i32 -2147483648))
                                                          (v512-cast-f32->i512 (v512-set1-f32 1.0))))))
      (return (if (= (f64-ge (f32->f64 (v512-reduce-add-f32 ones)) 16.0) 1) 1 0)))))

;; Sums of d and d^2 for d = x - c over n elements from o. Lanes add at most 16 values in f32 before they join the f64
;; totals.
(def- v5m-ln-moments ((x (ptr f32)) (o i64) (n i64) (c f32)) -> (values f64 f64) (attrs avx512)
  (let ((ts f64 0.0) (tq f64 0.0) (i i64 0) (vc f32x16 (v512-set1-f32 c)))
    (while (< i n)
      (let ((s0 f32x16 (v512-setzero-f32)) (s1 f32x16 (v512-setzero-f32)) (s2 f32x16 (v512-setzero-f32))
            (s3 f32x16 (v512-setzero-f32)) (q0 f32x16 (v512-setzero-f32)) (q1 f32x16 (v512-setzero-f32))
            (q2 f32x16 (v512-setzero-f32)) (q3 f32x16 (v512-setzero-f32))
            (e i64 (if (< (- n i) 1024) n (+ i 1024))))
        (while (<= (+ i 64) e)
          (let* ((j i64 (+ o i)) (d0 f32x16 (v512-sub-f32 (v512-loadu-f32 x j) vc))
                 (d1 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 16)) vc))
                 (d2 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 32)) vc))
                 (d3 f32x16 (v512-sub-f32 (v512-loadu-f32 x (+ j 48)) vc)))
            (set! s0 (v512-add-f32 s0 d0))
            (set! s1 (v512-add-f32 s1 d1))
            (set! s2 (v512-add-f32 s2 d2))
            (set! s3 (v512-add-f32 s3 d3))
            (set! q0 (v512-fmadd-f32 d0 d0 q0))
            (set! q1 (v512-fmadd-f32 d1 d1 q1))
            (set! q2 (v512-fmadd-f32 d2 d2 q2))
            (set! q3 (v512-fmadd-f32 d3 d3 q3)))
          (set! i (+ i 64)))
        (while (< i e)
          (let* ((k i64 (if (< (- e i) 16) (- (shl 1 (- e i)) 1) 65535))
                 (d f32x16 (v512-maskz-mov-f32 k (v512-sub-f32 (v512-maskz-loadu-f32 k x (+ o i)) vc))))
            (set! s0 (v512-add-f32 s0 d))
            (set! q0 (v512-fmadd-f32 d d q0)))
          (set! i (+ i 16)))
        (set! i e)
        (set! ts (f64+ ts (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 s0 s1) (v512-add-f32 s2 s3))))))
        (set! tq (f64+ tq (f32->f64 (v512-reduce-add-f32 (v512-add-f32 (v512-add-f32 q0 q1)
                                                                       (v512-add-f32 q2 q3))))))))
    (return (values ts tq))))

;; Stores ((x - c) * r + u) * g + b for elements [i, n) of the row at o. A NULL g counts as ones and a NULL b as zeros.
(def- v5m-ln-write ((dst (ptr f32 mut)) (x (ptr f32)) (o i64) (i i64) (n i64) (c f32) (r f32) (u f32)
                    (g (ptr f32)) (b (ptr f32))) -> i64 (attrs avx512)
  (let ((vc f32x16 (v512-set1-f32 c)) (vr f32x16 (v512-set1-f32 r)) (vu f32x16 (v512-set1-f32 u))
        (vg f32x16 (v512-set1-f32 1.0)) (vb f32x16 (v512-setzero-f32))
        (hg i64 (ptr-addr g)) (hb i64 (ptr-addr b)))
    (while (<= (+ i 16) n)
      (let ((z f32x16 (v512-fmadd-f32 (v512-sub-f32 (v512-loadu-f32 x (+ o i)) vc) vr vu)))
        (if (!= hg 0) (set! vg (v512-loadu-f32 g i)))
        (if (!= hb 0) (set! vb (v512-loadu-f32 b i)))
        (v512-storeu-f32! dst (+ o i) (v512-fmadd-f32 z vg vb)))
      (set! i (+ i 16)))
    (if (< i n)
      (let* ((k i64 (- (shl 1 (- n i)) 1))
             (z f32x16 (v512-fmadd-f32 (v512-sub-f32 (v512-maskz-loadu-f32 k x (+ o i)) vc) vr vu)))
        (if (!= hg 0) (set! vg (v512-maskz-loadu-f32 k g i)))
        (if (!= hb 0) (set! vb (v512-maskz-loadu-f32 k b i)))
        (v512-mask-storeu-f32! k dst (+ o i) (v512-fmadd-f32 z vg vb))))
    (return 0)))

;; Stores (x - mu) * r * g + b in scalar f64 for elements [i, n) of the row at o, each result rounded to f32 once.
(def- v5m-ln-write-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (o i64) (i i64) (n i64) (mu f64) (r f64) (g (ptr f32))
                           (b (ptr f32))) -> i64
  (while (< i n)
    (let ((v f64 (f64* (f64- (f32->f64 (ptr-load-f32 x (+ o i))) mu) r)))
      (if (!= (ptr-addr g) 0) (set! v (f64* v (f32->f64 (ptr-load-f32 g i)))))
      (if (!= (ptr-addr b) 0) (set! v (f64+ v (f32->f64 (ptr-load-f32 b i)))))
      (ptr-put-f32! dst (+ o i) (f64->f32 v)))
    (set! i (+ i 1)))
  (return 0))

;; One row in scalar f64.
(def- v5m-ln-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (o i64) (n i64) (g (ptr f32)) (b (ptr f32)) (eps f64)) -> i64
  (let ((s f64 0.0) (q f64 0.0) (i i64 0) (fn f64 (i64->f64 n)))
    (while (< i n)
      (set! s (f64+ s (f32->f64 (ptr-load-f32 x (+ o i)))))
      (set! i (+ i 1)))
    (let ((mu f64 (f64/ s fn)))
      (set! i 0)
      (while (< i n)
        (let ((d f64 (f64- (f32->f64 (ptr-load-f32 x (+ o i))) mu)))
          (set! q (f64+ q (f64* d d))))
        (set! i (+ i 1)))
      (return (call-leaf v5m-ln-write-scalar dst x o 0 n mu (f64/ 1.0 (f64-sqrt (f64+ (f64/ q fn) eps))) g b)))))

;; Returns 1 if v is 0 or at least lim in magnitude, else 0.
(def- v5m-zero-or ((v f64) (lim f64)) -> i64
  (return (if (or (= (f64-ge (f64-abs v) lim) 1) (= (f64-le (f64-abs v) 0.0) 1)) 1 0)))

;; Returns the value c that the row at o is measured from, or NaN if the row needs the f64 path. The x are below 2^31.
;; One pass around the first element gives the mean and the variance. c is the mean, moved away from 0 by about 2^-10
;; standard deviations: halving the bits of the variance gives its root within 7%. The row is accepted if |c| >= 2^-37,
;; whatever small values it holds. The shift costs no accuracy, and it keeps the offset of the mean from c far from the
;; f32 underflow range.
;; A smaller c means that the whole row is next to 0. Then all x must be tame from 2^-38 on, and c is the mean, which
;; must be 0 or at least 2^-62.
(def- v5m-ln-center ((x (ptr f32)) (o i64) (n i64)) -> f64 (attrs avx512)
  (let ((fn f64 (i64->f64 n)) (x0 f64 (f32->f64 (ptr-load-f32 x o))) (m f64 7.275957614183426e-12)
        (var f64 0.0) (w f64 0.0))
    (if (= (f64-ge (f64-abs x0) m) 1) (set! m x0))
    (let-mv ((s f64) (q f64)) (call-leaf v5m-ln-moments x o n (f64->f32 m))
      (let ((a f64 (f64/ s fn)))
        (set! var (f64-max (f64- (f64/ q fn) (f64* a a)) 0.0))
        (set! m (f64+ m a))))
    (set! w (bits->f64 (+ (shr (f64->bits var) 1) 2258555213126303744)))
    (set! w (if (= (f64-ge m 0.0) 1) (f64+ m w) (f64- m w)))
    (if (= (f64-ge (f64-abs w) 7.275957614183426e-12) 1) (return w))
    (if (= (call-leaf v5m-tame x o n 746586112 1325400064 1) 0) (return (bits->f64 -1)))
    (if (and (= (f64-eq m 0.0) 1) (= (f64-eq var 0.0) 1)) (return m))
    (let-mv ((s f64) (q f64)) (call-leaf v5m-ln-moments x o n (f64->f32 x0))
      (set! m (f64+ x0 (f64/ s fn))))
    (return (if (= (call-leaf v5m-zero-or m 2.168404344971009e-19) 1) m (bits->f64 -1)))))

;; Tells for which rows z * gamma + beta stays in range for all z of v5m-ln-rows: 1 for every row, 2 for those with |u|
;; >= 2^-18, and 0 for none.
;;   - Where beta is not 0, the fused sum is 0 or at least 2^-48 times the power of two below |beta|, whatever gamma is.
;;     A beta from 2^-77 on is therefore enough.
;;   - Where beta is 0 or missing, the product must be 0 or at least 2^-126. |z| is 0 or at least 2^-66 if |u| >= 2^-18,
;;     so a gamma from 2^-60 on is enough. For all rows |z| is 0 or at least 2^-88, which needs a gamma from 2^-38 on.
(def- v5m-ln-tables ((g (ptr f32)) (b (ptr f32)) (n i64)) -> i64 (attrs avx512)
  (if (not (ptr-null? b))
    (progn
      (if (= (call-leaf v5m-tame b 0 n 419430400 1593835520 0) 1)
        (return (if (ptr-null? g) 1 (call-leaf v5m-tame g 0 n 1 1593835520 1))))
      (if (= (call-leaf v5m-tame b 0 n 419430400 1593835520 1) 0) (return 0))))
  (if (ptr-null? g) (return 1))
  (return (* 2 (call-leaf v5m-tame g 0 n 562036736 1593835520 1))))

;; Returns a, or b if a is NULL, so that a missing gamma or beta reads as a second copy of the other one.
(def- v5m-ln-either ((a (ptr f32)) (b (ptr f32))) -> (values (ptr f32) i64)
  (return (values (if (= (ptr-addr a) 0) (ptr-addr b) (ptr-addr a)) 0)))

;; v5m-wild-map for gamma and beta, of which one may be NULL.
(def- v5m-ln-map ((g (ptr f32)) (b (ptr f32)) (n i64)) -> (values i64 i64) (attrs avx512)
  (let-mv ((p (ptr f32)) (u0 i64)) (call-leaf v5m-ln-either g b)
    (let-mv ((q (ptr f32)) (u1 i64)) (call-leaf v5m-ln-either b g)
      (let-mv ((map i64) (span i64)) (call-leaf v5m-wild-map p q n)
        (return (values map span))))))

;; Returns 1 if the rounding errors in mu and r could decide whether v5m-ln-write-scalar overflows or underflows for
;; elements [i, n), else 0: if a result is 2^127 or more, or if one may be on the other side of 2^-126 than the exact
;; one, or below 2^-126 while the exact one is 0. The f32 sums behind mu and r leave z within 2^-18 * (1 + |z|), and
;; gamma scales that error. It matters where x is next to the mean, where z * gamma and beta cancel, and for any result
;; next to 2^-126.
(def- v5m-ln-doubt ((x (ptr f32)) (o i64) (i i64) (n i64) (mu f64) (r f64) (g (ptr f32)) (b (ptr f32))) -> i64
  (while (< i n)
    (let* ((z f64 (f64* (f64- (f32->f64 (ptr-load-f32 x (+ o i))) mu) r)) (v f64 z))
      (set! z (f64* 3.814697265625e-6 (f64+ 1.0 (f64-abs z))))
      (if (!= (ptr-addr g) 0)
        (progn
          (set! v (f64* v (f32->f64 (ptr-load-f32 g i))))
          (set! z (f64* z (f64-abs (f32->f64 (ptr-load-f32 g i)))))))
      (if (!= (ptr-addr b) 0) (set! v (f64+ v (f32->f64 (ptr-load-f32 b i)))))
      (set! v (f64-abs v))
      (if (= (f64-ge v 1.7014118346046923e38) 1) (return 1))
      ;; z is now the error bound of v.
      (if (and (= (f64-lt (f64- v z) 1.1754943508222875e-38) 1) (= (f64-gt v 0.0) 1)
            (or (= (f64-le v z) 1) (= (f64-ge (f64+ v z) 1.1754943508222875e-38) 1)))
        (return 1)))
    (set! i (+ i 1)))
  (return 0))

;; Writes the row at o as v5m-ln-write does, but the wild vectors of gamma and beta in f64. `map` and `span` come from
;; v5m-ln-map. Returns 0 without writing if v5m-ln-doubt holds for a wild vector: the row then needs the exact mean.
(def- v5m-ln-write-mixed ((map i64) (span i64) (dst (ptr f32 mut)) (x (ptr f32)) (o i64) (n i64) (c f32) (r f64) (u f64)
                          (g (ptr f32)) (b (ptr f32))) -> i64 (attrs avx512)
  (let ((i i64 0) (j i64 (bit-and span 4294967295)) (mu f64 (f64- (f32->f64 c) (f64/ u r))))
    (let-mv ((p (ptr f32)) (u0 i64)) (call-leaf v5m-ln-either g b)
      (let-mv ((q (ptr f32)) (u1 i64)) (call-leaf v5m-ln-either b g)
        (while (< j n)
          (set! i (if (< (- n j) 16) n (+ j 16)))
          (if (= (call-leaf v5m-ln-doubt x o j i mu r g b) 1) (return 0))
          (set! j (call-leaf v5m-next-mapped map span p q i n)))
        (set! i 0)
        (set! j (bit-and span 4294967295))
        (while (< j n)
          (call-leaf v5m-ln-write dst x o i j c (f64->f32 r) (f64->f32 u) g b)
          (set! i (if (< (- n j) 16) n (+ j 16)))
          (call-leaf v5m-ln-write-scalar dst x o j i mu r g b)
          (set! j (call-leaf v5m-next-mapped map span p q i n)))))
    (call-leaf v5m-ln-write dst x o i n c (f64->f32 r) (f64->f32 u) g b)
    (return 1)))

;; LayerNorm on a CPU with AVX-512. For each row a second pass takes both moments around c, which gives the offset of
;; the mean from c, so a large common offset in x costs no accuracy and a constant row gives exact zeros. A row takes
;; the f64 path if an x is 2^31 or more, or if c, the offset u or r = 1 / sqrt(variance + eps) is outside its range. No
;; f32 step can otherwise overflow or underflow:
;;   - |d| = |x - c| is 0 or in [2^-62, 2^34). If |c| >= 2^-37, then |d| is at least |c| / 2, or |x| is at least |c| / 2
;;     and d is a multiple of 2^-61. Else all x are multiples of 2^-61, and c is 0 or at least 2^-62: if |c| < 2^-39,
;;     then |d| is |c| or at least 2^-39, else c is a multiple of 2^-62.
;;   - The sum of 1,024 squares is below 2^79.
;;   - |z| = |d * r + u| is 0 or in [2^-88, 2^61) for r in [2^-26, 2^26] and u = 0 or |u| >= 2^-40.
;;   - |z * gamma + beta| is 0 or in [2^-126, 2^125): see v5m-ln-tables.
(def- v5m-ln-rows ((rows i64) (n i64) (dst (ptr f32 mut)) (x (ptr f32)) (g (ptr f32)) (b (ptr f32)) (eps f64)) -> i64
  (attrs avx512)
  (let ((o i64 0) (fn f64 (i64->f64 n)) (mode i64 (call-leaf v5m-ln-tables g b n)) (map i64 0) (span i64 n))
    (while (> rows 0)
      (let ((c f64 0.0) (r f64 0.0) (u f64 0.0) (fit i64 (call-leaf v5m-ln-below x o n)))
        (if (= fit 1)
          (progn
            (set! c (call-leaf v5m-ln-center x o n))
            (let-mv ((s f64) (sq f64)) (call-leaf v5m-ln-moments x o n (f64->f32 c))
              (let ((off f64 (f64/ s fn)))
                (set! r (f64/ 1.0 (f64-sqrt (f64+ (f64- (f64/ sq fn) (f64* off off)) eps))))
                (set! u (f64-neg (f64* off r)))))
            (if (or (= (f64-ge r 1.4901161193847656e-8) 0) (= (f64-le r 67108864.0) 0)
                  (= (call-leaf v5m-zero-or u 9.094947017729282e-13) 0))
              (set! fit 0))))
        (if (and (= fit 1) (!= mode 1) (or (= mode 0) (= (f64-ge (f64-abs u) 3.814697265625e-6) 0)))
          ;; From this row on, wild vectors of gamma and beta take the f64 path.
          (let-mv ((m0 i64) (s0 i64)) (call-leaf v5m-ln-map g b n)
            (set! mode 1)
            (set! map m0)
            (set! span s0)))
        (if (= fit 1)
          (if (= map 0)
            (call-leaf v5m-ln-write dst x o 0 n (f64->f32 c) (f64->f32 r) (f64->f32 u) g b)
            (set! fit (call-leaf v5m-ln-write-mixed map span dst x o n (f64->f32 c) r u g b))))
        (if (= fit 0) (call-leaf v5m-ln-scalar dst x o n g b eps)))
      (set! o (+ o n))
      (set! rows (- rows 1)))
    (return 0)))

;; LayerNorm over `rows` contiguous rows of n elements: dst = (x - mean) / sqrt(variance + eps) * gamma + beta, with the
;; population variance. gamma and beta have n elements, or are NULL for none, and must not overlap dst. eps is any
;; finite value >= 0: a variance of f32 values is at most 2^256, so adding it cannot take even the largest f64 to
;; infinity. A row holding NaN or an infinity becomes all NaN. Rows below 16 elements use the scalar code.
(def v512_layernorm_f32 ((rows i64) (n i64) (dst (ptr f32 mut)) (x (ptr f32)) (gamma (ptr f32)) (beta (ptr f32))
                         (eps f64)) -> i64
  (if (or (= (call-leaf v5m-dim-ok rows) 0) (= (call-leaf v5m-dim-ok n) 0) (ptr-null? dst) (ptr-null? x)
        (= (f64-ge eps 0.0) 0) (= (f64-le eps 1.7976931348623157e308) 0))
    (return -1))
  (let ((total i64 (* rows n)) (row i64 0))
    (if (or (= (call-leaf v5m-pair-ok dst x total) 0)
          (and (not (ptr-null? gamma))
            (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* total 4) (ptr-addr gamma) (* n 4)) 1))
          (and (not (ptr-null? beta))
            (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* total 4) (ptr-addr beta) (* n 4)) 1)))
      (return -1))
    (if (= total 0) (return 0))
    (if (and (cpu-has-avx512) (>= n 16)) (return (call-leaf v5m-ln-rows rows n dst x gamma beta eps)))
    (while (< row rows)
      (call-leaf v5m-ln-scalar dst x (* row n) n gamma beta eps)
      (set! row (+ row 1)))
    (return 0)))

;; ---- SwiGLU and GELU ----

;; e^x for x in [-708, 709], or NaN: x = k ln2 + r with |r| <= ln2 / 2 and a degree-11 polynomial in r.
(def- v5m-exp ((x f64)) -> f64
  (let* ((m f64 (f64+ (f64* x 1.4426950408889634) 6755399441055744.0)) (k f64 (f64- m 6755399441055744.0))
         (r f64 (f64- (f64- x (f64* k 0.6931471803691238)) (f64* k 1.9082149292705877e-10)))
         (q f64 (f64* r r)) (h f64 (f64* q q))
         (a f64 (f64+ (f64+ 1.0 r) (f64* q (f64+ 0.5 (f64* r 0.16666666666666666)))))
         (b f64 (f64+ (f64+ 0.041666666666666664 (f64* r 0.008333333333333333))
                      (f64* q (f64+ 0.001388888888888889 (f64* r 0.0001984126984126984)))))
         (c f64 (f64+ (f64+ 2.48015873015873e-5 (f64* r 2.7557319223985893e-6))
                      (f64* q (f64+ 2.755731922398589e-7 (f64* r 2.505210838544172e-8))))))
    (return (f64* (bits->f64 (shl (+ (f64->bits m) 1023) 52)) (f64+ a (f64* h (f64+ b (f64* h c))))))))

;; Scalar f64 SwiGLU for elements [i0, n), each result rounded once. f64-max keeps a NaN second operand.
(def- v5m-swiglu-scalar ((i0 i64) (n i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64
  (let ((i i64 i0))
    (while (< i n)
      (let* ((z f64 (f64-max -708.0 (f32->f64 (ptr-load-f32 gate i))))
             (e f64 (call-leaf v5m-exp (f64-max -708.0 (f64-neg z)))))
        (ptr-put-f32! dst i (f64->f32 (f64* (f64/ z (f64+ 1.0 e)) (f32->f64 (ptr-load-f32 up i))))))
      (set! i (+ i 1)))
    (return 0)))

;; Returns the mask of the lanes whose top bit is set in the 16 words at w. Each load holds lanes 2h and 2h + 1.
(def- v5m-marks ((w (slice u8))) -> i64
  (let ((m i64 0) (h i64 0))
    (while (< h 8)
      (set! m (bit-or m (shl (bit-and (shr (load-u64 w (* h 8)) 31) 4294967297) (* h 2))))
      (set! h (+ h 1)))
    (return (bit-and (bit-or m (shr m 31)) 65535))))

;; 16-lane SwiGLU for elements [i0, n), with tame gate and up below 2^31. If n - i0 < 16, a keep other than 0 selects
;; the lanes to write. With z = -|x| and e = e^z, the result is (max(x, 0) * up + min(x, 0) * e * up) / (1 + e), which
;; does not cancel. e is held as -e * 2^64 until the second term has its factor up, so a silu far below the f32 range
;; keeps full precision. x is clamped at -131, where the result rounds to 0 for every such up. All products are below
;; 2^127. e^r is a degree-6 minimax polynomial with relative error 3.1e-9 for |r| <= ln2 / 2.
;; `near` must be 1 if a result could be next to 2^-126, where f32 rounding errors could decide whether it underflows.
;; The results are then computed times -2^64, which changes no bit of a normal one, and tested before they are scaled
;; back. At the first vector with one within 64 f32 steps of 2^-126, which is more than 3.8e-6 of it and far above the
;; error, the function stops before it writes that vector. It returns its start plus 2^32 times the mask of these lanes.
;; Otherwise it returns n or a little more.
(def- v5m-swiglu-512 ((i0 i64) (n i64) (keep i64) (near i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64
  (attrs avx512)
  (local-buf marks 64)
  (let ((i i64 i0) (zero f32x16 (v512-setzero-f32)) (one f32x16 (v512-set1-f32 1.0)) (lo f32x16 (v512-set1-f32 -131.0))
        (sign i32x16 (v512-set1-i32 -2147483648)) (inv f32x16 (v512-set1-f32 1.44269504))
        (magic f32x16 (v512-set1-f32 12582912.0)) (bias f32x16 (v512-set1-f32 447.0))
        (hi f32x16 (v512-set1-f32 -0.693359375)) (lw f32x16 (v512-set1-f32 0.000212194440))
        (down f32x16 (v512-set1-f32 -5.421010862427522e-20)) (grow f32x16 (v512-set1-f32 -18446744073709551616.0))
        (mag i32x16 (v512-set1-i32 2147483647)) (from i32x16 (v512-set1-i32 -545259456))
        (width i32x16 (v512-set1-i32 -128))
        (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
        (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
        (c2 f32x16 (v512-set1-f32 0.4999999403953552)))
    (while (< i n)
      (let ((k i64 65535) (x f32x16 zero) (w f32x16 zero))
        (if (<= (+ i 16) n)
          (progn
            (set! x (v512-loadu-f32 gate i))
            (set! w (v512-loadu-f32 up i)))
          (progn
            (set! k (if (= keep 0) (- (shl 1 (- n i)) 1) keep))
            (set! x (v512-maskz-loadu-f32 k gate i))
            (set! w (v512-maskz-loadu-f32 k up i))))
        (let* ((z f32x16 (v512-max-f32 lo (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 x) sign))))
               (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z inv magic) magic))
               (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi z)))
               (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias)))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 c6 r c5) r c4))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r c3) r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (neg f32x16 (v512-mul-f32 (v512-mul-f32 (v512-max-f32 lo (v512-min-f32 zero x)) e) w))
               (den f32x16 (v512-fmadd-f32 e down one)) (pos f32x16 (v512-max-f32 zero x)) (y f32x16 zero))
          (if (= near 0)
            (set! y (v512-div-f32 (v512-fmadd-f32 neg down (v512-mul-f32 pos w)) den))
            ;; With v the distance in steps from the low end of the range, the top bits of v and v - 128 differ only
            ;; inside it.
            (let* ((big f32x16 (v512-div-f32 (v512-fmadd-f32 (v512-mul-f32 pos grow) w neg) den))
                   (v i32x16 (v512-add-i32 (v512-and-i512 (v512-cast-f32->i512 big) mag) from))
                   (v i32x16 (v512-and-i512 (v512-xor-i512 v (v512-add-i32 v width)) sign))
                   (ones f32x16 (v512-cast-i512->f32 (v512-or-i512 v (v512-cast-f32->i512 one)))))
              (if (= (f64-ge (f32->f64 (v512-reduce-add-f32 ones)) 16.0) 0)
                (progn
                  (v512-storeu-i512! marks 0 v)
                  (return (+ i (shl (call-leaf v5m-marks marks) 32)))))
              (set! y (v512-mul-f32 big down))))
          (if (= k 65535)
            (v512-storeu-f32! dst i y)
            (v512-mask-storeu-f32! k dst i y))))
      (set! i (+ i 16)))
    (return i)))

;; v5m-swiglu-512 with results next to 2^-126 in f64.
(def- v5m-swiglu-near ((i i64) (n i64) (keep i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64
  (attrs avx512)
  (while (< i n)
    (let* ((stop i64 (call-leaf v5m-swiglu-512 i n keep 1 dst gate up)) (near i64 (shr stop 32)))
      (set! i (bit-and stop 4294967295))
      (if (!= near 0)
        (let* ((all i64 (if (>= (- n i) 16) 65535 (if (= keep 0) (- (shl 1 (- n i)) 1) keep)))
               (rest i64 (bit-xor all near)))
          (if (!= rest 0) (call-leaf v5m-swiglu-512 i (+ i 1) rest 0 dst gate up))
          (while (!= near 0)
            (let ((l i64 (+ i (ctz near)))) (call-leaf v5m-swiglu-scalar l (+ l 1) dst gate up))
            (set! near (bit-and near (- near 1))))
          (set! i (+ i 16))))))
  (return 0))

;; Returns the mask of the lanes in k where gate or up is wild, by the test of v5m-next-wild.
(def- v5m-swiglu-lanes ((k i64) (gate (ptr f32)) (up (ptr f32)) (i i64)) -> i64 (attrs avx512)
  (local-buf w 64)
  (let* ((mag i32x16 (v512-set1-i32 2147483647)) (big i32x16 (v512-set1-i32 822083584))
         (sub i32x16 (v512-set1-i32 -8388608)) (dec i32x16 (v512-set1-i32 -1))
         (a i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k gate i)) mag))
         (b i32x16 (v512-and-i512 (v512-cast-f32->i512 (v512-maskz-loadu-f32 k up i)) mag)))
    (v512-storeu-i512! w 0
      (v512-or-i512 (v512-or-i512 (v512-add-i32 a big) (v512-add-i32 b big))
                    (v512-or-i512 (v512-xor-i512 (v512-add-i32 a sub) (v512-add-i32 a dec))
                                  (v512-xor-i512 (v512-add-i32 b sub) (v512-add-i32 b dec)))))
    (return (call-leaf v5m-marks w))))

;; One block of v5m-swiglu-blocks, elements [i, e) of n, that may hold wild values or results next to 2^-126.
(def- v5m-swiglu-mixed ((i i64) (e i64) (n i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64
  (attrs avx512)
  (let ((j i64 (call-leaf v5m-next-wild gate 0 up 0 i e 8388608 1325400064 256)) (run i64 8))
    (while (< j e)
      (set! run (if (= i j) (* run 2) 16))
      (if (< i j) (call-leaf v5m-swiglu-near i j 0 dst gate up))
      (set! i (if (< (- e j) run) e (+ j run)))
      (if (> run 16)
        (call-leaf v5m-swiglu-scalar j i dst gate up)
        (let* ((all i64 (if (< (- n j) 16) (- (shl 1 (- n j)) 1) 65535))
               (wild i64 (call-leaf v5m-swiglu-lanes all gate up j)) (keep i64 (bit-xor all wild)))
          (if (!= keep 0) (call-leaf v5m-swiglu-near j (+ j 1) keep dst gate up))
          (while (!= wild 0)
            (let ((l i64 (+ j (ctz wild)))) (call-leaf v5m-swiglu-scalar l (+ l 1) dst gate up))
            (set! wild (bit-and wild (- wild 1))))))
      (set! j (call-leaf v5m-next-wild gate 0 up 0 i e 8388608 1325400064 16)))
    (if (< i e) (call-leaf v5m-swiglu-near i e 0 dst gate up))
    (return 0)))

;; SwiGLU on a CPU with AVX-512. Blocks of 512 elements are tested before they are computed. If every up is 0 or from
;; 2^-62 on, and every gate is 0 or in [2^-60, 45) in magnitude, then |silu(gate)| is 0 or at least 2^-61, and no result
;; is next to 2^-126. All other blocks go through v5m-swiglu-mixed. In a wild vector only the wild lanes take the f64
;; path. Each wild vector that follows another at once doubles the elements that take it whole, so that dense wild data
;; is not tested vector by vector.
(def- v5m-swiglu-blocks ((n i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64 (attrs avx512)
  (let ((i i64 0))
    (while (< i n)
      (let ((e i64 (if (< (- n i) 512) n (+ i 512))))
        (if (and (= (call-leaf v5m-tame up i (- e i) 545259520 1325400064 1) 1)
              (= (call-leaf v5m-tame gate i (- e i) 562036736 1110704128 1) 1))
          (call-leaf v5m-swiglu-512 i e 0 0 dst gate up)
          (call-leaf v5m-swiglu-mixed i e n dst gate up))
        (set! i e)))
    (return 0)))

;; dst[i] = silu(gate[i]) * up[i] for n elements, with silu(x) = x / (1 + e^-x). NaN in either input gives NaN.
(def v512_swiglu_f32 ((n i64) (dst (ptr f32 mut)) (gate (ptr f32)) (up (ptr f32))) -> i64
  (if (or (= (call-leaf v5m-dim-ok n) 0) (ptr-null? dst) (ptr-null? gate) (ptr-null? up)) (return -1))
  (if (or (= (call-leaf v5m-pair-ok dst gate n) 0) (= (call-leaf v5m-pair-ok dst up n) 0)) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf v5m-swiglu-blocks n dst gate up)))
  (return (call-leaf v5m-swiglu-scalar 0 n dst gate up)))

;; Scalar f64 GELU for elements [0, n), each result rounded once: max(x, 0) - a * Q(a) with a = |x| and Q the normal
;; upper tail, e^(-a^2 / 2) times a degree-15 polynomial in u = (a - 4.75) / (a + 4.75). Past 14.5 the tail is 0 in f32.
(def- v5m-gelu-scalar ((n i64) (dst (ptr f32 mut)) (src (ptr f32))) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let* ((x f64 (f32->f64 (ptr-load-f32 src i))) (a f64 (f64-min 14.5 (f64-abs x)))
             (u f64 (f64/ (f64- a 4.75) (f64+ a 4.75)))
             (p f64 (f64+ (f64* u -2.1088579745763422e-07) -7.206152432434636e-07))
             (p f64 (f64+ (f64* p u) 1.0274627748693893e-06))
             (p f64 (f64+ (f64* p u) 4.9389652497290185e-06))
             (p f64 (f64+ (f64* p u) -1.1983620390493728e-05))
             (p f64 (f64+ (f64* p u) -2.420405869265447e-05))
             (p f64 (f64+ (f64* p u) 0.0001508048889811993))
             (p f64 (f64+ (f64* p u) -0.00013094443693064195))
             (p f64 (f64+ (f64* p u) -0.0011930903946086593))
             (p f64 (f64+ (f64* p u) 0.006532049241522726))
             (p f64 (f64+ (f64* p u) -0.019867284972691645))
             (p f64 (f64+ (f64* p u) 0.044453673397191))
             (p f64 (f64+ (f64* p u) -0.07960503883881477))
             (p f64 (f64+ (f64* p u) 0.11848975582154637))
             (p f64 (f64+ (f64* p u) -0.1494742761522679))
             (p f64 (f64+ (f64* p u) 0.08067539917255157))
             (q f64 (f64* p (call-leaf v5m-exp (f64* -0.5 (f64* a a))))))
        (ptr-put-f32! dst i (f64->f32 (f64- (f64-max 0.0 x) (f64* a q)))))
      (set! i (+ i 1)))
    (return 0)))

;; 16-lane GELU by the scalar formula, with a degree-9 minimax polynomial of relative error 1.4e-8. a^2 can reach 210,
;; so its rounding error, which fmadd returns exactly, goes back into the reduced exponent. e^r and 2^k are as in
;; SwiGLU.
(def- v5m-gelu-512 ((n i64) (dst (ptr f32 mut)) (src (ptr f32))) -> i64 (attrs avx512)
  (let ((i i64 0) (one f32x16 (v512-set1-f32 1.0)) (half f32x16 (v512-set1-f32 0.5)) (top f32x16 (v512-set1-f32 14.5))
        (sign i32x16 (v512-set1-i32 -2147483648)) (mag i32x16 (v512-set1-i32 2147483647))
        (inv f32x16 (v512-set1-f32 1.44269504)) (magic f32x16 (v512-set1-f32 12582912.0))
        (bias f32x16 (v512-set1-f32 447.0)) (hi f32x16 (v512-set1-f32 -0.693359375))
        (lw f32x16 (v512-set1-f32 0.000212194440)) (down f32x16 (v512-set1-f32 5.421010862427522e-20))
        (mid f32x16 (v512-set1-f32 4.75))
        (c6 f32x16 (v512-set1-f32 0.0013814540579915047)) (c5 f32x16 (v512-set1-f32 0.00836874544620514))
        (c4 f32x16 (v512-set1-f32 0.04166838899254799)) (c3 f32x16 (v512-set1-f32 0.1666652113199234))
        (c2 f32x16 (v512-set1-f32 0.4999999403953552)) (q9 f32x16 (v512-set1-f32 0.00013830530224367976))
        (q8 f32x16 (v512-set1-f32 -0.00015962880570441484)) (q7 f32x16 (v512-set1-f32 -0.001190420938655734))
        (q6 f32x16 (v512-set1-f32 0.006543905474245548)) (q5 f32x16 (v512-set1-f32 -0.019867349416017532))
        (q4 f32x16 (v512-set1-f32 0.04445168003439903)) (q3 f32x16 (v512-set1-f32 -0.07960502058267593))
        (q2 f32x16 (v512-set1-f32 0.11848986893892288)) (q1 f32x16 (v512-set1-f32 -0.14947427809238434))
        (q0 f32x16 (v512-set1-f32 0.0806754007935524)) (zero f32x16 (v512-setzero-f32)))
    (while (< i n)
      (let ((k i64 65535) (x f32x16 zero))
        (if (<= (+ i 16) n)
          (progn
            (set! x (v512-loadu-f32 src i)))
          (progn
            (set! k (- (shl 1 (- n i)) 1))
            (set! x (v512-maskz-loadu-f32 k src i))))
        (let* ((a f32x16 (v512-min-f32 top (v512-cast-i512->f32 (v512-and-i512 (v512-cast-f32->i512 x) mag))))
               (nsq f32x16 (v512-mul-f32 a (v512-cast-i512->f32 (v512-or-i512 (v512-cast-f32->i512 a) sign))))
               (z f32x16 (v512-mul-f32 nsq half))
               (kf f32x16 (v512-sub-f32 (v512-fmadd-f32 z inv magic) magic))
               (r f32x16 (v512-fmadd-f32 kf lw (v512-fmadd-f32 kf hi z)))
               (r f32x16 (v512-sub-f32 r (v512-mul-f32 (v512-fmadd-f32 a a nsq) half)))
               (s i32x16 (v512-cast-f32->i512 (v512-add-f32 kf bias)))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (s i32x16 (v512-add-i32 s s))
               (p f32x16 (v512-fmadd-f32 c6 r c5))
               (p f32x16 (v512-fmadd-f32 p r c4))
               (p f32x16 (v512-fmadd-f32 p r c3))
               (p f32x16 (v512-fmadd-f32 p r c2))
               (p f32x16 (v512-fmadd-f32 (v512-fmadd-f32 p r one) r one))
               (e f32x16 (v512-mul-f32 p (v512-cast-i512->f32 s)))
               (u f32x16 (v512-div-f32 (v512-sub-f32 a mid) (v512-add-f32 a mid)))
               (q f32x16 (v512-fmadd-f32 q9 u q8))
               (q f32x16 (v512-fmadd-f32 q u q7))
               (q f32x16 (v512-fmadd-f32 q u q6))
               (q f32x16 (v512-fmadd-f32 q u q5))
               (q f32x16 (v512-fmadd-f32 q u q4))
               (q f32x16 (v512-fmadd-f32 q u q3))
               (q f32x16 (v512-fmadd-f32 q u q2))
               (q f32x16 (v512-fmadd-f32 q u q1))
               (q f32x16 (v512-fmadd-f32 q u q0))
               (tail f32x16 (v512-mul-f32 e (v512-mul-f32 a q)))
               (y f32x16 (v512-fmadd-f32 tail down (v512-max-f32 zero x))))
          (if (= k 65535)
            (v512-storeu-f32! dst i y)
            (v512-mask-storeu-f32! k dst i y))))
      (set! i (+ i 16)))
    (return 0)))

;; dst[i] = x[i] * Phi(x[i]) for n elements, the exact (erf) form of GELU and not the tanh approximation. NaN stays NaN.
(def v512_gelu_f32 ((n i64) (dst (ptr f32 mut)) (x (ptr f32))) -> i64
  (if (or (= (call-leaf v5m-dim-ok n) 0) (ptr-null? dst) (ptr-null? x)) (return -1))
  (if (= (call-leaf v5m-pair-ok dst x n) 0) (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf v5m-gelu-512 n dst x)))
  (return (call-leaf v5m-gelu-scalar n dst x)))

;; ---- Rotary embedding ----

;; Rotates the pairs (x[o + i], x[o + h + i]) by co[i] and si[i] for i in [0, n) with 16 lanes, in each of `rows` heads
;; from o on, which are 2h apart. All inputs are tame. One product of each sum is fused.
(def- v5m-rope-512 ((dst (ptr f32 mut)) (x (ptr f32)) (o i64) (h i64) (co (ptr f32)) (si (ptr f32)) (n i64) (rows i64))
    -> i64 (attrs avx512)
  (let ((sign i32x16 (v512-set1-i32 -2147483648)))
    (while (> rows 0)
      (let ((i i64 0))
        (while (<= (+ i 16) n)
          (let* ((j i64 (+ o i)) (p f32x16 (v512-loadu-f32 x j)) (q f32x16 (v512-loadu-f32 x (+ j h)))
                 (c f32x16 (v512-loadu-f32 co i)) (s f32x16 (v512-loadu-f32 si i))
                 (ns f32x16 (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 s) sign))))
            (v512-storeu-f32! dst j (v512-fmadd-f32 p c (v512-mul-f32 q ns)))
            (v512-storeu-f32! dst (+ j h) (v512-fmadd-f32 p s (v512-mul-f32 q c))))
          (set! i (+ i 16)))
        (if (< i n)
          (let* ((k i64 (- (shl 1 (- n i)) 1)) (j i64 (+ o i))
                 (p f32x16 (v512-maskz-loadu-f32 k x j)) (q f32x16 (v512-maskz-loadu-f32 k x (+ j h)))
                 (c f32x16 (v512-maskz-loadu-f32 k co i)) (s f32x16 (v512-maskz-loadu-f32 k si i))
                 (ns f32x16 (v512-cast-i512->f32 (v512-xor-i512 (v512-cast-f32->i512 s) sign))))
            (v512-mask-storeu-f32! k dst j (v512-fmadd-f32 p c (v512-mul-f32 q ns)))
            (v512-mask-storeu-f32! k dst (+ j h) (v512-fmadd-f32 p s (v512-mul-f32 q c))))))
      (set! o (+ o (* h 2)))
      (set! rows (- rows 1)))
    (return 0)))

;; Scalar f64 form of v5m-rope-512; the products are exact and each result rounds to f32 once after the f64 sum.
(def- v5m-rope-scalar ((dst (ptr f32 mut)) (x (ptr f32)) (o i64) (h i64) (co (ptr f32)) (si (ptr f32)) (i i64)
                       (n i64)) -> i64
  (while (< i n)
    (let* ((j i64 (+ o i)) (p f64 (f32->f64 (ptr-load-f32 x j))) (q f64 (f32->f64 (ptr-load-f32 x (+ j h))))
           (c f64 (f32->f64 (ptr-load-f32 co i))) (s f64 (f32->f64 (ptr-load-f32 si i))))
      (ptr-put-f32! dst j (f64->f32 (f64- (f64* p c) (f64* q s))))
      (ptr-put-f32! dst (+ j h) (f64->f32 (f64+ (f64* p s) (f64* q c)))))
    (set! i (+ i 1)))
  (return 0))

;; Returns the address of p[i].
(def- v5m-at ((p (ptr f32)) (i i64)) -> (values (ptr f32) i64)
  (return (values (+ (ptr-addr p) (* i 4)) 0)))

;; One head with 16 lanes. `map` and `span` describe the wild vectors of the cosines and sines. x is tame from
;; the magnitude bits `low` on. `tame` is 1 if all of x is, 0 if not and 2 if it has not been tested. x is searched in
;; blocks of 2,048 pairs. Only wild vectors take the f64 path, or a few more in a run of them, as in SwiGLU.
(def- v5m-rope-row ((map i64) (span i64) (dst (ptr f32 mut)) (x (ptr f32)) (o i64) (h i64) (co (ptr f32))
                    (si (ptr f32)) (low i64) (tame i64)) -> i64 (attrs avx512)
  ;; jt and jx are the next wild vectors of the table and of x, the latter among the pairs up to e.
  (let ((i i64 0) (run i64 8) (jt i64 (bit-and span 4294967295)) (e i64 (if (= tame 1) h 0))
        (jx i64 (if (= tame 1) h 0)))
    (while (< i h)
      (if (>= i e)
        (progn
          (set! e (if (< (- h i) 2048) h (+ i 2048)))
          (set! jx e)
          (if (or (= tame 0) (= (call-leaf v5m-tame x (+ o i) (- e i) low 1593835520 1) 0)
                (= (call-leaf v5m-tame x (+ (+ o h) i) (- e i) low 1593835520 1) 0))
            (set! jx (call-leaf v5m-next-wild x o x (+ o h) i e low 1593835520 256)))))
      (let ((j i64 (if (< jt jx) jt jx)))
        (set! run (if (= i j) (if (< run 1024) (* run 2) run) 16))
        (if (< i j)
          (let-mv ((ci (ptr f32)) (u0 i64)) (call-leaf v5m-at co i)
            (let-mv ((sn (ptr f32)) (u1 i64)) (call-leaf v5m-at si i)
              (call-leaf v5m-rope-512 dst x (+ o i) h ci sn (- j i) 1))))
        (set! i j)
        (if (< i e)
          (progn
            (set! i (if (< (- e i) run) e (+ i run)))
            (call-leaf v5m-rope-scalar dst x o h co si j i)
            (if (< jx i) (set! jx (call-leaf v5m-next-wild x o x (+ o h) i e low 1593835520 16)))
            (if (< jt i) (set! jt (call-leaf v5m-next-mapped map span co si i h)))))))
    (return 0)))

;; Returns the magnitude bits of the first of `low`, 2^-20 and 2^-56 from which on p[0 .. n) is tame below 2^63, or 0 if
;; it is 0 or if there is none. Blocks of 1,024 elements keep a retry short.
(def- v5m-rope-low ((p (ptr f32)) (n i64) (low i64)) -> i64 (attrs avx512)
  (let ((i i64 0))
    (while (and (< i n) (!= low 0))
      (let ((m i64 (if (< (- n i) 1024) (- n i) 1024)))
        (if (= (call-leaf v5m-tame p i m low 1593835520 1) 1)
          (set! i (+ i m))
          (set! low (if (= low 897581056) 595591168 0)))))
    (return low)))

;; All heads on a CPU with AVX-512. A product of tame values must be at least 2^-76, so there are three ways to set the
;; low ends for the cosines and sines and for x: 2^-20 and 2^-56, or 2^-56 and 2^-20, or 2^-38 for both. The first one
;; that the cosines and sines allow is used. The second one ends at the first smaller x. The third one always works, as
;; the wild vectors that it leaves take the f64 path.
;; Up to 4,096 elements share one test of x, and after a failed one, up to 512 elements until the wild value is found.
(def- v5m-rope-rows ((rows i64) (h i64) (dst (ptr f32 mut)) (x (ptr f32)) (co (ptr f32)) (si (ptr f32))) -> i64
  (attrs avx512)
  (let* ((row i64 0) (d i64 (* h 2)) (few i64 (if (> h 128) 1 (udiv 256 h))) (many i64 (if (> h 2048) 1 (udiv 2048 h)))
         (step i64 many) (hunt i64 0) (low i64 0) (map i64 0) (span i64 h))
    ;; The bits of 2^-20 and 2^-56 add up to 1493172224.
    (set! low (call-leaf v5m-rope-low si h (call-leaf v5m-rope-low co h 897581056)))
    (if (!= low 0) (set! low (- 1493172224 low)))
    (while (< row rows)
      (let* ((e i64 (if (< (- rows row) step) rows (+ row step))) (o i64 (* row d)) (m i64 (* (- e row) d))
             (tame i64 2))
        (if (and (!= low 0) (or (<= h 4096) (= low 897581056)))
          (set! tame (call-leaf v5m-tame x o m low 1593835520 1)))
        (cond
          ((and (= tame 1) (= map 0))
           (call-leaf v5m-rope-512 dst x o h co si h (- e row))
           (set! row e)
           (if (= hunt 0) (set! step many)))
          ((or (= low 0) (and (= tame 0) (= low 897581056)))
           ;; Go over to the third way.
           (set! low 746586112)
           (let-mv ((m0 i64) (s0 i64)) (call-leaf v5m-wild-map co si h)
             (set! map m0)
             (set! span s0)))
          ((and (= tame 0) (> step few))
           (set! step few)
           (set! hunt 1))
          (t
           (if (= tame 0) (set! hunt 0))
           (if (= hunt 0) (set! step many))
           (while (< row e)
             (call-leaf v5m-rope-row map span dst x (* row d) h co si low tame)
             (set! row (+ row 1)))))))
    (return 0)))

;; Rotary position embedding of `rows` contiguous heads of d elements in the half-split layout: with h = d / 2, the pair
;; (x0, x1) = (x[i], x[h + i]) becomes (x0 * cos[i] - x1 * sin[i], x0 * sin[i] + x1 * cos[i]). Every row uses the same h
;; cosines and sines, which must not overlap dst. An odd d is an error. Heads below 6 elements use the scalar code.
(def v512_rope_f32 ((rows i64) (d i64) (dst (ptr f32 mut)) (x (ptr f32)) (co (ptr f32)) (si (ptr f32))) -> i64
  (if (or (= (call-leaf v5m-dim-ok rows) 0) (= (call-leaf v5m-dim-ok d) 0) (= (bit-and d 1) 1) (ptr-null? dst)
        (ptr-null? x) (ptr-null? co) (ptr-null? si))
    (return -1))
  (let ((total i64 (* rows d)) (row i64 0) (h i64 (shr d 1)))
    (if (or (= (call-leaf v5m-pair-ok dst x total) 0)
          (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* total 4) (ptr-addr co) (* d 2)) 1)
          (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* total 4) (ptr-addr si) (* d 2)) 1))
      (return -1))
    (if (= total 0) (return 0))
    (if (and (cpu-has-avx512) (>= d 6)) (return (call-leaf v5m-rope-rows rows h dst x co si)))
    (while (< row rows)
      (call-leaf v5m-rope-scalar dst x (* row d) h co si 0 h)
      (set! row (+ row 1)))
    (return 0)))

;; ---- BF16 ----

;; Views a halfword buffer as bytes, the element type that 16-byte loads accept.
(def- v5m-bytes ((p (ptr u16))) -> (values (ptr u8) i64)
  (return (values (ptr-addr p) 0)))

;; Writable counterpart of v5m-bytes.
(def- v5m-bytes-mut ((p (ptr u16 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Writable byte view of an f32 buffer.
(def- v5m-f32-bytes-mut ((p (ptr f32 mut))) -> (values (ptr u8 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Views an f32 buffer as 32-bit words, so that scalar moves cannot change NaN bits.
(def- v5m-words ((p (ptr f32))) -> (values (ptr u32) i64)
  (return (values (ptr-addr p) 0)))

;; Writable counterpart of v5m-words.
(def- v5m-words-mut ((p (ptr f32 mut))) -> (values (ptr u32 mut) i64)
  (return (values (ptr-addr p) 0)))

;; Widens n BF16 values to f32 bit for bit, NaN payloads and subnormals included. Unpacking zeros below each halfword is
;; the whole conversion. v512 cannot move data between lanes, so both dispatch paths use this SSE2 loop.
(def v512_bf16_to_f32 ((n i64) (dst (ptr f32 mut)) (src (ptr u16))) -> i64
  (if (or (= (call-leaf v5m-dim-ok n) 0) (ptr-null? dst) (ptr-null? src)) (return -1))
  (if (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* n 4) (ptr-addr src) (* n 2)) 1) (return -1))
  (let ((i i64 0) (zero v128 (v128-splat-f32 0.0)))
    (let-mv ((sb (ptr u8)) (u0 i64)) (call-leaf v5m-bytes src)
      (let-mv ((db (ptr u8 mut)) (u1 i64)) (call-leaf v5m-f32-bytes-mut dst)
        (while (<= i (- n 8))
          (let ((v v128 (ptr-load-v128 sb (* i 2))))
            (ptr-put-v128! db (* i 4) (v128-unpacklo-i16 zero v))
            (ptr-put-v128! db (+ (* i 4) 16) (v128-unpackhi-i16 zero v)))
          (set! i (+ i 8)))))
    (let-mv ((dw (ptr u32 mut)) (u2 i64)) (call-leaf v5m-words-mut dst)
      (while (< i n)
        (ptr-put-u32! dw i (shl (ptr-load-u16 src i) 16))
        (set! i (+ i 1))))
    (return 0)))

;; Rounds m f32 values from x[o] to BF16, m a multiple of 16, and stores 4 * m bytes from byte c of d: each result is
;; the high half of its word. Rounding to nearest even adds 0x7fff plus the lowest kept bit. fmadd moves that bit from
;; 16 to 0: 2^23 + 65536 b becomes 2^23 + b. nan is the word of -inf for a number and of -FLT_MAX, one less, for a NaN.
;; A NaN gets its quiet bit and no increment, which could carry into the sign. No step depends on the DAZ or FTZ mode.
(def- v5m-bf16-round ((d (ptr u8 mut)) (c i64) (x (ptr f32)) (o i64) (m i64)) -> i64 (attrs avx512)
  (let ((i i64 0) (ninf f32x16 (v512-cast-i512->f32 (v512-set1-i32 -8388608))) (nmax i32x16 (v512-set1-i32 -8388609))
        (quiet i32x16 (v512-set1-i32 4194304)) (bit i32x16 (v512-set1-i32 65536))
        (two23 i32x16 (v512-set1-i32 1258291200)) (down f32x16 (v512-set1-f32 0.0000152587890625))
        (base f32x16 (v512-set1-f32 8388480.0)) (add i32x16 (v512-set1-i32 -1258258433)))
    (while (< i m)
      (let* ((f f32x16 (v512-loadu-f32 x (+ o i))) (u i32x16 (v512-cast-f32->i512 f))
             (nan i32x16 (v512-cast-f32->i512 (v512-min-f32 (v512-min-f32 ninf f) (v512-cast-i512->f32 nmax))))
             (odd f32x16 (v512-cast-i512->f32 (v512-or-i512 (v512-and-i512 u bit) two23)))
             (inc i32x16 (v512-add-i32 (v512-cast-f32->i512 (v512-fmadd-f32 odd down base)) add))
             (inc i32x16 (v512-and-i512 inc (v512-sub-i32 nmax nan))))
        (v512-storeu-i512! d (+ c (* i 4)) (v512-add-i32 (v512-or-i512 u (v512-and-i512 nan quiet)) inc)))
      (set! i (+ i 16)))
    (return 0)))

;; Packs the high halves of m words from byte c of d into halfwords from the same byte, m a multiple of 8. Each step
;; reads 32 bytes before it writes the 16 bytes at or before them, so no word is lost.
(def- v5m-bf16-pack ((d (ptr u8 mut)) (c i64) (m i64)) -> i64
  (let ((i i64 0))
    (while (< i m)
      (let* ((j i64 (+ c (* i 4))) (a v128 (ptr-load-v128 d j)) (b v128 (ptr-load-v128 d (+ j 16)))
             (p v128 (v128-unpacklo-i16 a b)) (q v128 (v128-unpackhi-i16 a b)))
        (ptr-put-v128! d (+ c (* i 2)) (v128-unpackhi-i16 (v128-unpacklo-i16 p q) (v128-unpackhi-i16 p q))))
      (set! i (+ i 8)))
    (return 0)))

;; Narrows elements [i0, n) with SSE2, then one at a time, with the same results as the 16-lane path. d is dst as
;; bytes and xw is x as words.
(def- v5m-bf16-narrow ((dst (ptr u16 mut)) (d (ptr u8 mut)) (x (ptr f32)) (xw (ptr u32)) (i0 i64) (n i64)) -> i64
  (let ((i i64 i0))
    (while (<= i (- n 8))
      (ptr-put-v128! d (* 2 i) (v128-unpacklo-f64 (v128-f32x4->bf16x4 (ptr-load-v128 x i))
                                                    (v128-f32x4->bf16x4 (ptr-load-v128 x (+ i 4)))))
      (set! i (+ i 8)))
    (while (< i n)
      (let* ((w i64 (ptr-load-u32 xw i)) (h i64 (shr w 16)))
        (if (> (bit-and w 2147483647) 2139095040)
          (set! h (bit-or h 64))
          (set! h (shr (+ w (+ 32767 (bit-and h 1))) 16)))
        (ptr-put-u16! dst i h))
      (set! i (+ i 1)))
    (return 0)))

;; Narrows n f32 values to BF16, rounding to nearest even. Subnormals are kept, overflow gives an infinity, and a NaN
;; keeps its sign and top payload bits and becomes quiet, as in cpu/bf16.aln.
(def v512_f32_to_bf16_rne ((n i64) (dst (ptr u16 mut)) (src (ptr f32))) -> i64
  (if (or (= (call-leaf v5m-dim-ok n) 0) (ptr-null? dst) (ptr-null? src)) (return -1))
  (if (= (call-leaf v512_ml_check_overlap (ptr-addr dst) (* n 2) (ptr-addr src) (* n 4)) 1) (return -1))
  (let ((o i64 0))
    (let-mv ((d (ptr u8 mut)) (u0 i64)) (call-leaf v5m-bytes-mut dst)
      (let-mv ((xw (ptr u32)) (u1 i64)) (call-leaf v5m-words src)
        ;; A block of m values needs 4 * m bytes of dst for its words, so it covers at most half of what is left.
        (if (cpu-has-avx512)
          (while (<= (+ o 32) n)
            (let ((m i64 (if (< (- n o) 1024) (bit-and (shr (- n o) 1) -16) 512)))
              (call-leaf v5m-bf16-round d (* o 2) src o m)
              (call-leaf v5m-bf16-pack d (* o 2) m)
              (set! o (+ o m)))))
        (return (call-leaf v5m-bf16-narrow dst d src xw o n))))))
