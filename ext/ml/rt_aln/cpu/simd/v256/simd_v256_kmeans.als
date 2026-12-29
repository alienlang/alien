;;; Freestanding AVX2 K-means assignment, batched squared L2 and cosine, and
;;; product-quantizer table scans. Build with --allow-fp-simd --verify-ir for
;;; x86-64-linux or x86-64-none. No imports, heap, or user-defined mutable state.
;;;
;;; Initialize once before starting workers. Native dispatch needs AVX2 + FMA3
;;; + F16C and OS-enabled YMM state. Both paths assume round-to-nearest (RNE),
;;; with FTZ/DAZ off. A Linux host passes off=1 for any non-empty ALIEN_NO_AVX2
;;; value, or off=0 otherwise. Without init the private probe word starts at 0.
;;;
;;; Every pointer/element-count pair declares a complete span, not just the
;;; prefix touched by the call. Inputs may alias; outputs must be disjoint from
;;; all other spans. Return -1 without writing on invalid arguments, 0 for
;;; scalar/empty work, or 1 for wide dispatch (individual work may use f64).
;;; Within a dispatch arm, a row's result is independent of other rows and
;;; of how the batch is split, provided each part stays on that arm.
;;;
;;; On finite inputs we avoid invalid, overflow and divide-by-zero, including
;;; when narrowing would overflow (store infinity by its bits). Underflow and
;;; inexact are possible. Nonfinite input can raise invalid (e.g. signaling NaN
;;; or Inf - Inf); NaN payloads are not specified. Large or nonfinite vector
;;; and table entries use f64. The wide path is limited to 8 <= d <= 2^20 (or
;;; 8 <= m <= 512 for PQ); narrower rows go directly to the scalar path.
;;;
;;; With u = 2^-24 and gamma(t) = t*u/(1-t*u), normal wide L2 and accepted
;;; assignment distances have relative error below 2*(floor(d/8)+20)*u.
;;; The cosine dot has absolute error bounded by gamma(floor(d/8)+20) times
;;; the sum of absolute products, plus d*2^-149 for gradual underflow. Norm
;;; rounding and division add error; a small supplied norm can amplify it.
;;; The PQ f32 sum has absolute error at most gamma(m) times the sum of the
;;; absolute lookups. Neither cosine nor PQ has a relative bound near zero.

;; Test two half-open byte ranges: -1 when a range wraps, 1 when they share a
;; byte, else 0. An empty range overlaps nothing but still may not wrap.
(def v256_kmeans_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (u> an (- 0xffffffffffffffff a)) (u> bn (- 0xffffffffffffffff b))) (return -1))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u< a (+ b bn)) (u< b (+ a an))) 1 0)))

;; Initialize the compiler-owned feature word before making concurrent calls.
(def v256_kmeans_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Report the per-object dispatch decision (0 until initialized).
(def v256_kmeans_has_avx2 () -> i64 (return (if (cpu-has-avx2-fma) 1 0)))

;; Validate the declared end address in elements, before any byte multiplication.
;; The inherited 2^60 element cap also keeps all validated byte counts signed-safe.
(def- vk-span ((addr u64) (length i64) (need i64) (stride i64)) -> i64
  (if (or (< length need) (> length 1152921504606846976)) (return 0))
  (let ((room u64 (- 0xffffffffffffffff addr)))
    (return (if (u> length (if (= stride 4) (shr room 2) room)) 0 1))))

;; Counts are bounded here so every later product of two counts and an element
;; size stays below 2^63.
(def- vk-count ((n i64)) -> i64 (return (if (or (< n 0) (> n 1073741824)) 0 1)))

;; The validated byte spans cannot wrap. True when they share no byte.
(def- vk-apart ((a u64) (an i64) (b u64) (bn i64)) -> i64
  (return (if (or (= an 0) (= bn 0) (u>= a (+ b bn)) (u>= b (+ a an))) 1 0)))

;; Narrow to f32 without raising overflow: from FLT_MAX plus half an ulp on,
;; store the infinity by its bits. NaN passes through.
(def- vk-narrow ((v f64)) -> f32
  (let ((lim f64 (bits->f64 0x47effffff0000000)))
    (if (= (f64-ge v lim) 1) (return (bits->f32 0x7f800000)))
    (if (= (f64-le v (f64-neg lim)) 1) (return (bits->f32 0xff800000)))
    (return (f64->f32 v))))

;; Squared L2 distance of one pair in f64. Stop at a 16-element boundary once
;; the partial sum reaches limit; a NaN limit disables that.
(def- vk-l2-row64 ((x (ptr f32)) (xo i64) (c (ptr f32)) (co i64) (d i64) (limit f64)) -> f64
  (let ((j i64 0) (sum f64 0.0))
    (while (< j d)
      (let ((e i64 (if (< (+ j 16) d) (+ j 16) d)))
        (while (< j e)
          (let ((v f64 (f64- (f32->f64 (load-f32 x (+ xo j))) (f32->f64 (load-f32 c (+ co j))))))
            (set! sum (f64+ sum (f64* v v))))
          (set! j (+ j 1))))
      (if (= (f64-ge sum limit) 1) (return sum)))
    (return sum)))

;; Pre-splatted little-endian integer lanes: sign mask, 2^47 bound, 2^96 bound.
;; Loading them avoids the backend's register `vbroadcastss` for i32 splats.
(static-data vk-bounds (array u8 96)
  (255 255 255 127 255 255 255 127 255 255 255 127 255 255 255 127
   255 255 255 127 255 255 255 127 255 255 255 127 255 255 255 127
   0 0 0 87 0 0 0 87 0 0 0 87 0 0 0 87 0 0 0 87 0 0 0 87 0 0 0 87 0 0 0 87
   0 0 128 111 0 0 128 111 0 0 128 111 0 0 128 111 0 0 128 111 0 0 128 111 0 0 128 111 0 0 128 111) :ro)

;; Loading the zero in each assignment tile keeps YMM values out of its back edge.
(static-data vk-zero (array u8 32)
  (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0) :ro)

;; Test absolute f32 bit patterns, including all NaNs and infinities, without
;; touching the FP environment. The final scalar loop has at most seven values.
(def- vk-bounded ((p (ptr f32)) (off i64) (n i64) (limit i64)) -> i64 (attrs avx2-fma)
  (let ((m0 i32x8 (v256-setzero-i256)) (m1 i32x8 (v256-setzero-i256))
        (abs i32x8 (v256-loadu-i256 vk-bounds 0))
        (cap i32x8 (v256-loadu-i256 vk-bounds (if (= limit 0x57000000) 32 64)))
        (j i64 off) (end i64 (+ off n)))
    (while (<= j (- end 16))
      (set! m0 (v256-max-i32 m0 (v256-and-i256 abs (v256-cast-f32->i256 (v256-loadu-f32 p j)))))
      (set! m1 (v256-max-i32 m1 (v256-and-i256 abs (v256-cast-f32->i256 (v256-loadu-f32 p (+ j 8))))))
      (set! j (+ j 16)))
    (if (<= j (- end 8))
      (progn
        (set! m0 (v256-max-i32 m0 (v256-and-i256 abs (v256-cast-f32->i256 (v256-loadu-f32 p j)))))
        (set! j (+ j 8))))
    (if (!= (v256-movemask-i8 (v256-cmpgt-i32 (v256-max-i32 m0 m1) cap)) 0) (return 0))
    (while (< j end)
      (if (> (bit-and (f32->bits (load-f32 p j)) 0x7fffffff) limit) (return 0))
      (set! j (+ j 1)))
    (return 1)))

;; ---- k-means assignment ----

;; Assign one point in f64: lowest distance, then lowest id. Numbers precede NaN,
;; and a point whose distances are all NaN keeps id 0 and a NaN distance.
(def- vk-assign64 ((x (ptr f32)) (xo i64) (c (ptr f32)) (k i64) (d i64)
                   (cid (ptr u32 mut)) (dist (ptr f32 mut)) (i i64)) -> i64
  (let ((best f64 (bits->f64 0x7ff8000000000000)) (id i64 0) (j i64 0))
    (while (< j k)
      (let ((v f64 (call-leaf vk-l2-row64 x xo c (* j d) d best)))
        (if (or (= (f64-lt v best) 1) (and (= (f64-ne best best) 1) (= (f64-eq v v) 1)))
          (progn (set! best v) (set! id j))))
      (set! j (+ j 1)))
    (put-u32! cid i id)
    (put-f32! dist i (call-leaf vk-narrow best))
    (return 0)))

;; Return b * 2^32 + id, or -1 when f32 cannot decide: a NaN or infinite minimum,
;; one below 2^-95, where underflowed squares could matter, or a runner-up within
;; the error bound. b and n are the bits of the lowest two distances.
(def- vk-decide ((b i64) (n i64) (id i64) (d i64)) -> i64
  (if (or (< b 0x10000000) (>= b 0x7f800000)) (return -1))
  ;; Allow 4x the per-distance bound, including scalar tail and f64 reference rounding.
  (if (< n 0x7f800000)
    (let ((g f64 (f64+ 1.0 (f64* (i64->f64 (+ (/ d 8) 20)) 4.76837158203125e-7))))
      (if (= (f64-le (f32->f64 (bits->f32 n)) (f64* (f32->f64 (bits->f32 b)) g)) 1) (return -1))))
  (return (bit-or (shl b 32) id)))

;; Assign a bounded point four centroids at a time, repeating the first centroid
;; in incomplete tiles. Extract all halves before reducing, so the compiler can
;; emit vzeroupper before the first legacy SSE instruction.
(def- vk-assign32 ((x (ptr f32)) (xo i64) (c (ptr f32)) (k i64) (d i64)) -> i64 (attrs avx2-fma)
  (let ((r i64 0) (id i64 0) (best i64 0x7fffffff) (next i64 0x7fffffff) (full i64 (- d 8)))
    (while (< r k)
      (let* ((r1 i64 (if (< (+ r 1) k) (+ r 1) r)) (r2 i64 (if (< (+ r 2) k) (+ r 2) r))
             (r3 i64 (if (< (+ r 3) k) (+ r 3) r))
             (o0 i64 (* r d)) (o1 i64 (* r1 d)) (o2 i64 (* r2 d)) (o3 i64 (* r3 d)) (j i64 0)
             (zero f32x8 (v256-loadu-f32 vk-zero 0))
             (a0 f32x8 zero) (a1 f32x8 zero) (a2 f32x8 zero) (a3 f32x8 zero))
        (while (<= j full)
          (let* ((v f32x8 (v256-loadu-f32 x (+ xo j)))
                 (e0 f32x8 (v256-sub-f32 v (v256-loadu-f32 c (+ o0 j))))
                 (e1 f32x8 (v256-sub-f32 v (v256-loadu-f32 c (+ o1 j))))
                 (e2 f32x8 (v256-sub-f32 v (v256-loadu-f32 c (+ o2 j))))
                 (e3 f32x8 (v256-sub-f32 v (v256-loadu-f32 c (+ o3 j)))))
            (set! a0 (v256-fmadd-f32 e0 e0 a0)) (set! a1 (v256-fmadd-f32 e1 e1 a1))
            (set! a2 (v256-fmadd-f32 e2 e2 a2)) (set! a3 (v256-fmadd-f32 e3 e3 a3)))
          (set! j (+ j 8)))
        (let* ((l0 v128 (v256-extractf128-f32 a0 0)) (h0 v128 (v256-extractf128-f32 a0 1))
               (l1 v128 (v256-extractf128-f32 a1 0)) (h1 v128 (v256-extractf128-f32 a1 1))
               (l2 v128 (v256-extractf128-f32 a2 0)) (h2 v128 (v256-extractf128-f32 a2 1))
               (l3 v128 (v256-extractf128-f32 a3 0)) (h3 v128 (v256-extractf128-f32 a3 1))
               (p0 v128 (v128-f32x4-add l0 h0)) (p1 v128 (v128-f32x4-add l1 h1))
               (p2 v128 (v128-f32x4-add l2 h2)) (p3 v128 (v128-f32x4-add l3 h3))
               (u0 v128 (v128-f32x4-add p0 (v128-shuffle-f32 p0 p0 245)))
               (u1 v128 (v128-f32x4-add p1 (v128-shuffle-f32 p1 p1 245)))
               (u2 v128 (v128-f32x4-add p2 (v128-shuffle-f32 p2 p2 245)))
               (u3 v128 (v128-f32x4-add p3 (v128-shuffle-f32 p3 p3 245)))
               (s0 f32 (f32+ (v128-f32x4-extract u0 0) (v128-f32x4-extract u0 2)))
               (s1 f32 (f32+ (v128-f32x4-extract u1 0) (v128-f32x4-extract u1 2)))
               (s2 f32 (f32+ (v128-f32x4-extract u2 0) (v128-f32x4-extract u2 2)))
               (s3 f32 (f32+ (v128-f32x4-extract u3 0) (v128-f32x4-extract u3 2))))
          (while (< j d)
            (let ((v f32 (load-f32 x (+ xo j))))
              (let ((e f32 (f32- v (load-f32 c (+ o0 j))))) (set! s0 (f32+ s0 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 c (+ o1 j))))) (set! s1 (f32+ s1 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 c (+ o2 j))))) (set! s2 (f32+ s2 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 c (+ o3 j))))) (set! s3 (f32+ s3 (f32* e e)))))
            (set! j (+ j 1)))
          ;; Nonnegative distances are ordered by their raw bits.
          (let ((v i64 (f32->bits s0)))
            (if (< v next) (if (< v best) (progn (set! next best) (set! best v) (set! id r)) (set! next v))))
          (if (> r1 r)
            (let ((v i64 (f32->bits s1)))
              (if (< v next) (if (< v best) (progn (set! next best) (set! best v) (set! id r1)) (set! next v)))))
          (if (> r2 r)
            (let ((v i64 (f32->bits s2)))
              (if (< v next) (if (< v best) (progn (set! next best) (set! best v) (set! id r2)) (set! next v)))))
          (if (> r3 r)
            (let ((v i64 (f32->bits s3)))
              (if (< v next) (if (< v best) (progn (set! next best) (set! best v) (set! id r3)) (set! next v)))))))
      (set! r (+ r 4)))
    (return (call-leaf vk-decide best next id d))))

;; Bound the centroids once, then bound each point before its f32 attempt.
(def- vk-assign-wide ((x (ptr f32)) (c (ptr f32)) (n i64) (k i64) (d i64) (cid (ptr u32 mut)) (dist (ptr f32 mut))) -> i64
  (attrs avx2-fma)
  (let ((i i64 0) (ok i64 (call-leaf vk-bounded c 0 (* k d) 0x57000000)))
    (while (< i n)
      (let ((xo i64 (* i d)) (v i64 -1))
        (if (and (= ok 1) (= (call-leaf vk-bounded x xo d 0x57000000) 1))
          (set! v (call-leaf vk-assign32 x xo c k d)))
        (if (= v -1) (call-leaf vk-assign64 x xo c k d cid dist i)
          (progn (put-u32! cid i (bit-and v 0xffffffff)) (put-f32! dist i (bits->f32 (shr v 32))))))
      (set! i (+ i 1)))
    (return 1)))

;; Nearest centroid of each of n points: cid[i] is the i32 id, dist[i] the squared
;; distance. Ties take the lowest id, and both dispatch paths give the same ids.
(def v256_kmeans_assign_f32 ((x (ptr f32)) (xlen i64) (c (ptr f32)) (clen i64) (n i64) (k i64) (d i64)
                            (cid (ptr u32 mut)) (cidlen i64) (dist (ptr f32 mut)) (dlen i64)) -> i64
  (if (or (ptr-null? x) (ptr-null? c) (ptr-null? cid) (ptr-null? dist)
          (= (call-leaf vk-count n) 0) (= (call-leaf vk-count k) 0) (= (call-leaf vk-count d) 0) (= k 0)) (return -1))
  (let ((xa u64 (ptr-addr x)) (ca u64 (ptr-addr c)) (ia u64 (ptr-addr cid)) (da u64 (ptr-addr dist)))
    (if (or (= (call-leaf vk-span xa xlen (* n d) 4) 0) (= (call-leaf vk-span ca clen (* k d) 4) 0)
            (= (call-leaf vk-span ia cidlen n 4) 0) (= (call-leaf vk-span da dlen n 4) 0)
            (= (call-leaf vk-apart ia (* cidlen 4) xa (* xlen 4)) 0)
            (= (call-leaf vk-apart ia (* cidlen 4) ca (* clen 4)) 0)
            (= (call-leaf vk-apart da (* dlen 4) xa (* xlen 4)) 0)
            (= (call-leaf vk-apart da (* dlen 4) ca (* clen 4)) 0)
            (= (call-leaf vk-apart ia (* cidlen 4) da (* dlen 4)) 0)) (return -1)))
  (if (= n 0) (return 0))
  ;; One point against fewer than 16 centroid values is not worth the setup.
  (if (and (>= d 8) (<= d 1048576) (or (> n 1) (>= (* k d) 16)) (cpu-has-avx2-fma))
    (return (call-leaf vk-assign-wide x c n k d cid dist)))
  (let ((i i64 0))
    (while (< i n)
      (call-leaf vk-assign64 x (* i d) c k d cid dist i)
      (set! i (+ i 1))))
  (return 0))

;; ---- Batched squared L2 ----

;; Rows per cache block: about 16 KiB of database, a multiple of four in [4, 64].
(def- vk-block ((d i64)) -> i64
  (let ((r i64 (bit-and (/ 4096 d) -4)))
    (return
      (cond
        ((< r 4) 4)
        ((> r 64) 64)
        (t r)))))

;; At this scale, f32 square underflow can materially affect relative error.
(def- vk-l2-put ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64)
                 (db (ptr f32)) (r i64) (d i64) (sum f32)) -> i64
  (if (< (f32->bits sum) 0x10000000)
    (set! sum (call-leaf vk-narrow (call-leaf vk-l2-row64 q qo db (* r d) d (bits->f64 0x7ff8000000000000)))))
  (put-f32! out (+ oo r) sum)
  (return 0))

;; One query against rows [start, end), four at a time with one accumulator each.
;; Short tiles repeat a row, so every row sees the same operations in any batch.
(def- vk-l2-rows ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (start i64) (end i64)
                  (d i64)) -> i64 (attrs avx2-fma)
  (let ((r i64 start) (full i64 (- d 8)))
    (while (< r end)
      (let* ((r1 i64 (if (< (+ r 1) end) (+ r 1) r)) (r2 i64 (if (< (+ r 2) end) (+ r 2) r))
             (r3 i64 (if (< (+ r 3) end) (+ r 3) r))
             (o0 i64 (* r d)) (o1 i64 (* r1 d)) (o2 i64 (* r2 d)) (o3 i64 (* r3 d)) (j i64 0)
             (zero f32x8 (v256-cast-i256->f32 (v256-set1-i32 0)))
             (a0 f32x8 zero) (a1 f32x8 zero) (a2 f32x8 zero) (a3 f32x8 zero))
        (while (<= j full)
          (let* ((v f32x8 (v256-loadu-f32 q (+ qo j)))
                 (e0 f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o0 j))))
                 (e1 f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o1 j))))
                 (e2 f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o2 j))))
                 (e3 f32x8 (v256-sub-f32 v (v256-loadu-f32 db (+ o3 j)))))
            (set! a0 (v256-fmadd-f32 e0 e0 a0)) (set! a1 (v256-fmadd-f32 e1 e1 a1))
            (set! a2 (v256-fmadd-f32 e2 e2 a2)) (set! a3 (v256-fmadd-f32 e3 e3 a3)))
          (set! j (+ j 8)))
        (let* ((l0 v128 (v256-extractf128-f32 a0 0)) (h0 v128 (v256-extractf128-f32 a0 1))
               (l1 v128 (v256-extractf128-f32 a1 0)) (h1 v128 (v256-extractf128-f32 a1 1))
               (l2 v128 (v256-extractf128-f32 a2 0)) (h2 v128 (v256-extractf128-f32 a2 1))
               (l3 v128 (v256-extractf128-f32 a3 0)) (h3 v128 (v256-extractf128-f32 a3 1))
               (p0 v128 (v128-f32x4-add l0 h0)) (p1 v128 (v128-f32x4-add l1 h1))
               (p2 v128 (v128-f32x4-add l2 h2)) (p3 v128 (v128-f32x4-add l3 h3))
               (u0 v128 (v128-f32x4-add p0 (v128-shuffle-f32 p0 p0 245)))
               (u1 v128 (v128-f32x4-add p1 (v128-shuffle-f32 p1 p1 245)))
               (u2 v128 (v128-f32x4-add p2 (v128-shuffle-f32 p2 p2 245)))
               (u3 v128 (v128-f32x4-add p3 (v128-shuffle-f32 p3 p3 245)))
               (s0 f32 (f32+ (v128-f32x4-extract u0 0) (v128-f32x4-extract u0 2)))
               (s1 f32 (f32+ (v128-f32x4-extract u1 0) (v128-f32x4-extract u1 2)))
               (s2 f32 (f32+ (v128-f32x4-extract u2 0) (v128-f32x4-extract u2 2)))
               (s3 f32 (f32+ (v128-f32x4-extract u3 0) (v128-f32x4-extract u3 2))))
          (while (< j d)
            (let ((v f32 (load-f32 q (+ qo j))))
              (let ((e f32 (f32- v (load-f32 db (+ o0 j))))) (set! s0 (f32+ s0 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 db (+ o1 j))))) (set! s1 (f32+ s1 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 db (+ o2 j))))) (set! s2 (f32+ s2 (f32* e e))))
              (let ((e f32 (f32- v (load-f32 db (+ o3 j))))) (set! s3 (f32+ s3 (f32* e e)))))
            (set! j (+ j 1)))
          (call-leaf vk-l2-put out oo q qo db r d s0)
          (if (> r1 r) (call-leaf vk-l2-put out oo q qo db r1 d s1))
          (if (> r2 r) (call-leaf vk-l2-put out oo q qo db r2 d s2))
          (if (> r3 r) (call-leaf vk-l2-put out oo q qo db r3 d s3))))
      (set! r (+ r 4)))
    (return 0)))

;; One query against rows [start, end) in f64, narrowed once per row.
(def- vk-l2-rows64 ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (start i64) (end i64)
                    (d i64)) -> i64
  (let ((r i64 start))
    (while (< r end)
      (put-f32! out (+ oo r)
        (call-leaf vk-narrow (call-leaf vk-l2-row64 q qo db (* r d) d (bits->f64 0x7ff8000000000000))))
      (set! r (+ r 1)))
    (return 0)))

;; One query against rows [start, end), deciding between f32 and f64 row by row.
(def- vk-l2-mixed ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (start i64) (end i64)
                   (d i64)) -> i64 (attrs avx2-fma)
  (let ((r i64 start) (qok i64 (call-leaf vk-bounded q qo d 0x57000000)))
    (while (< r end)
      (if (and (= qok 1) (= (call-leaf vk-bounded db (* r d) d 0x57000000) 1))
        (call-leaf vk-l2-rows out oo q qo db r (+ r 1) d)
        (call-leaf vk-l2-rows64 out oo q qo db r (+ r 1) d))
      (set! r (+ r 1)))
    (return 0)))

;; Take up to 32 queries at a time, so they stay in L2. Bound each database block
;; while loading it into L1, then scan it once per query.
(def- vk-l2-wide ((out (ptr f32 mut)) (q (ptr f32)) (db (ptr f32)) (nq i64) (n i64) (d i64)) -> i64 (attrs avx2-fma)
  (let ((g i64 0) (step i64 (call-leaf vk-block d)))
    (while (< g nq)
      (let* ((ge i64 (if (< (+ g 32) nq) (+ g 32) nq)) (r i64 0) (qok i64 (call-leaf vk-bounded q (* g d) (* (- ge g) d) 0x57000000)))
        (while (< r n)
          (let ((end i64 (if (< (+ r step) n) (+ r step) n)) (i i64 g) (ok i64 qok))
            (if (= (call-leaf vk-bounded db (* r d) (* (- end r) d) 0x57000000) 0) (set! ok 0))
            (while (< i ge)
              (if (= ok 1)
                (call-leaf vk-l2-rows out (* i n) q (* i d) db r end d)
                (call-leaf vk-l2-mixed out (* i n) q (* i d) db r end d))
              (set! i (+ i 1)))
            (set! r end)))
        (set! g ge)))
    (return 1)))

;; out[i * n + r] = squared L2 distance of query i and database row r.
(def v256_l2_dist_batch_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64) (db (ptr f32)) (dblen i64)
                            (nq i64) (n i64) (d i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? q) (ptr-null? db)
          (= (call-leaf vk-count nq) 0) (= (call-leaf vk-count n) 0) (= (call-leaf vk-count d) 0)) (return -1))
  (let ((oa u64 (ptr-addr out)) (qa u64 (ptr-addr q)) (ba u64 (ptr-addr db)))
    (if (or (= (call-leaf vk-span oa olen (* nq n) 4) 0) (= (call-leaf vk-span qa qlen (* nq d) 4) 0)
            (= (call-leaf vk-span ba dblen (* n d) 4) 0)
            (= (call-leaf vk-apart oa (* olen 4) qa (* qlen 4)) 0)
            (= (call-leaf vk-apart oa (* olen 4) ba (* dblen 4)) 0)) (return -1)))
  (if (or (= nq 0) (= n 0)) (return 0))
  (if (and (>= d 8) (<= d 1048576) (>= (* n d) 16) (cpu-has-avx2-fma))
    (return (call-leaf vk-l2-wide out q db nq n d)))
  (let ((i i64 0))
    (while (< i nq)
      (call-leaf vk-l2-rows64 out (* i n) q (* i d) db 0 n d)
      (set! i (+ i 1))))
  (return 0))

;; ---- Batched cosine similarity ----

;; One cosine in f64. norms may be null; a supplied norm replaces the row's own.
;; A zero denominator gives 0 unless the dot product is NaN.
(def- vk-cos-row64 ((q (ptr f32)) (qo i64) (db (ptr f32)) (r i64) (d i64) (norms (ptr f32)) (eps f64)) -> f32
  (let ((j i64 0) (o i64 (* r d)) (dot f64 0.0) (qq f64 0.0) (bb f64 0.0))
    (while (< j d)
      (let ((a f64 (f32->f64 (load-f32 q (+ qo j)))) (b f64 (f32->f64 (load-f32 db (+ o j)))))
        (set! dot (f64+ dot (f64* a b))) (set! qq (f64+ qq (f64* a a))) (set! bb (f64+ bb (f64* b b))))
      (set! j (+ j 1)))
    (let* ((bn f64 (if (ptr-null? norms) (f64-sqrt bb) (f32->f64 (load-f32 norms r))))
           (den f64 (f64+ (f64* (f64-sqrt qq) bn) eps)))
      (if (and (= (f64-eq den 0.0) 1) (= (f64-eq dot dot) 1)) (return 0.0))
      (return (call-leaf vk-narrow (f64/ dot den))))))

;; Store four norms, replacing one below 2^-40 or NaN by -1.
(def- vk-norms-put ((tab (slice u8 mut) :borrowed) (n0 f64) (n1 f64) (n2 f64) (n3 f64)) -> i64
  (if (< (len tab) 32) (return -1))
  (put-f64! tab 0 (if (= (f64-ge n0 9.094947017729282e-13) 1) n0 -1.0))
  (put-f64! tab 8 (if (= (f64-ge n1 9.094947017729282e-13) 1) n1 -1.0))
  (put-f64! tab 16 (if (= (f64-ge n2 9.094947017729282e-13) 1) n2 -1.0))
  (put-f64! tab 24 (if (= (f64-ge n3 9.094947017729282e-13) 1) n3 -1.0))
  (return 0))

;; Take norms r to r + 3 from the caller's array, under the same checks.
(def- vk-norms-given ((tab (slice u8 mut) :borrowed) (norms (ptr f32)) (r i64) (end i64)) -> i64
  (return (call-leaf vk-norms-put tab (f32->f64 (load-f32 norms r))
    (f32->f64 (load-f32 norms (if (< (+ r 1) end) (+ r 1) r))) (f32->f64 (load-f32 norms (if (< (+ r 2) end) (+ r 2) r)))
    (f32->f64 (load-f32 norms (if (< (+ r 3) end) (+ r 3) r))))))

;; Norms of rows r to r + 3 as f64 in tab, or -1 for a row below 2^-40 or NaN,
;; which leaves that row to f64. The caller has bounded the rows by 2^47. Rows
;; from end on repeat row r.
(def- vk-norms4 ((tab (slice u8 mut) :borrowed) (db (ptr f32)) (r i64) (end i64) (d i64)) -> i64 (attrs avx2-fma)
  (if (< (len tab) 32) (return -1))
  (let ((n0 f64 0.0) (n1 f64 0.0) (n2 f64 0.0) (n3 f64 0.0)
        (r1 i64 (if (< (+ r 1) end) (+ r 1) r)) (r2 i64 (if (< (+ r 2) end) (+ r 2) r))
        (r3 i64 (if (< (+ r 3) end) (+ r 3) r)) (full i64 (- d 8)))
    (let* ((o0 i64 (* r d)) (o1 i64 (* r1 d)) (o2 i64 (* r2 d)) (o3 i64 (* r3 d)) (j i64 0)
           (zero f32x8 (v256-cast-i256->f32 (v256-set1-i32 0)))
           (a0 f32x8 zero) (a1 f32x8 zero) (a2 f32x8 zero) (a3 f32x8 zero))
      (while (<= j full)
        (let ((v f32x8 (v256-loadu-f32 db (+ o0 j)))) (set! a0 (v256-fmadd-f32 v v a0)))
        (let ((v f32x8 (v256-loadu-f32 db (+ o1 j)))) (set! a1 (v256-fmadd-f32 v v a1)))
        (let ((v f32x8 (v256-loadu-f32 db (+ o2 j)))) (set! a2 (v256-fmadd-f32 v v a2)))
        (let ((v f32x8 (v256-loadu-f32 db (+ o3 j)))) (set! a3 (v256-fmadd-f32 v v a3)))
        (set! j (+ j 8)))
      (let* ((l0 v128 (v256-extractf128-f32 a0 0)) (h0 v128 (v256-extractf128-f32 a0 1))
             (l1 v128 (v256-extractf128-f32 a1 0)) (h1 v128 (v256-extractf128-f32 a1 1))
             (l2 v128 (v256-extractf128-f32 a2 0)) (h2 v128 (v256-extractf128-f32 a2 1))
             (l3 v128 (v256-extractf128-f32 a3 0)) (h3 v128 (v256-extractf128-f32 a3 1))
             (p0 v128 (v128-f32x4-add l0 h0)) (p1 v128 (v128-f32x4-add l1 h1))
             (p2 v128 (v128-f32x4-add l2 h2)) (p3 v128 (v128-f32x4-add l3 h3))
             (u0 v128 (v128-f32x4-add p0 (v128-shuffle-f32 p0 p0 245)))
             (u1 v128 (v128-f32x4-add p1 (v128-shuffle-f32 p1 p1 245)))
             (u2 v128 (v128-f32x4-add p2 (v128-shuffle-f32 p2 p2 245)))
             (u3 v128 (v128-f32x4-add p3 (v128-shuffle-f32 p3 p3 245)))
             (s0 f32 (f32+ (v128-f32x4-extract u0 0) (v128-f32x4-extract u0 2)))
             (s1 f32 (f32+ (v128-f32x4-extract u1 0) (v128-f32x4-extract u1 2)))
             (s2 f32 (f32+ (v128-f32x4-extract u2 0) (v128-f32x4-extract u2 2)))
             (s3 f32 (f32+ (v128-f32x4-extract u3 0) (v128-f32x4-extract u3 2))))
        (while (< j d)
          (let ((v f32 (load-f32 db (+ o0 j)))) (set! s0 (f32+ s0 (f32* v v))))
          (let ((v f32 (load-f32 db (+ o1 j)))) (set! s1 (f32+ s1 (f32* v v))))
          (let ((v f32 (load-f32 db (+ o2 j)))) (set! s2 (f32+ s2 (f32* v v))))
          (let ((v f32 (load-f32 db (+ o3 j)))) (set! s3 (f32+ s3 (f32* v v))))
          (set! j (+ j 1)))
        (set! n0 (f64-sqrt (f32->f64 s0)))
        (set! n1 (f64-sqrt (f32->f64 s1)))
        (set! n2 (f64-sqrt (f32->f64 s2)))
        (set! n3 (f64-sqrt (f32->f64 s3)))))
    (return (call-leaf vk-norms-put tab n0 n1 n2 n3))))

;; Finish the cosine whose f32 dot product is at out[i], or redo the pair in f64
;; when its row norm is marked -1.
(def- vk-cos-put ((out (ptr f32 mut)) (i i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (r i64) (d i64) (norms (ptr f32))
                  (qn f64) (bn f64) (eps f64)) -> i64
  (if (= (f64-lt bn 0.0) 1)
    (put-f32! out i (call-leaf vk-cos-row64 q qo db r d norms eps))
    (put-f32! out i (f64->f32 (f64/ (f32->f64 (load-f32 out i)) (f64+ (f64* qn bn) eps)))))
  (return 0))

;; Query norm qn against rows r to r + 3 with norms n0 to n3. Rows from end on
;; repeat row r. The dot product is at most qn * 2^57 for rows bounded by 2^47 and
;; the norms are at least 2^-40, so every quotient is far inside the f32 range.
(def- vk-cos-tile ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (r i64) (end i64) (d i64)
                   (norms (ptr f32)) (qn f64) (n0 f64) (n1 f64) (n2 f64) (n3 f64) (eps f64)) -> i64 (attrs avx2-fma)
  (let ((full i64 (- d 8))
        (r1 i64 (if (< (+ r 1) end) (+ r 1) r)) (r2 i64 (if (< (+ r 2) end) (+ r 2) r))
        (r3 i64 (if (< (+ r 3) end) (+ r 3) r)) (s0 f32 0.0) (s1 f32 0.0) (s2 f32 0.0) (s3 f32 0.0))
    (let* ((o0 i64 (* r d)) (o1 i64 (* r1 d)) (o2 i64 (* r2 d)) (o3 i64 (* r3 d)) (j i64 0)
           (zero f32x8 (v256-cast-i256->f32 (v256-set1-i32 0)))
           (a0 f32x8 zero) (a1 f32x8 zero) (a2 f32x8 zero) (a3 f32x8 zero))
      (while (<= j full)
        (let ((v f32x8 (v256-loadu-f32 q (+ qo j))))
          (set! a0 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o0 j)) a0))
          (set! a1 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o1 j)) a1))
          (set! a2 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o2 j)) a2))
          (set! a3 (v256-fmadd-f32 v (v256-loadu-f32 db (+ o3 j)) a3)))
        (set! j (+ j 8)))
      (let* ((l0 v128 (v256-extractf128-f32 a0 0)) (h0 v128 (v256-extractf128-f32 a0 1))
             (l1 v128 (v256-extractf128-f32 a1 0)) (h1 v128 (v256-extractf128-f32 a1 1))
             (l2 v128 (v256-extractf128-f32 a2 0)) (h2 v128 (v256-extractf128-f32 a2 1))
             (l3 v128 (v256-extractf128-f32 a3 0)) (h3 v128 (v256-extractf128-f32 a3 1))
             (p0 v128 (v128-f32x4-add l0 h0)) (p1 v128 (v128-f32x4-add l1 h1))
             (p2 v128 (v128-f32x4-add l2 h2)) (p3 v128 (v128-f32x4-add l3 h3))
             (u0 v128 (v128-f32x4-add p0 (v128-shuffle-f32 p0 p0 245)))
             (u1 v128 (v128-f32x4-add p1 (v128-shuffle-f32 p1 p1 245)))
             (u2 v128 (v128-f32x4-add p2 (v128-shuffle-f32 p2 p2 245)))
             (u3 v128 (v128-f32x4-add p3 (v128-shuffle-f32 p3 p3 245))))
        (set! s0 (f32+ (v128-f32x4-extract u0 0) (v128-f32x4-extract u0 2)))
        (set! s1 (f32+ (v128-f32x4-extract u1 0) (v128-f32x4-extract u1 2)))
        (set! s2 (f32+ (v128-f32x4-extract u2 0) (v128-f32x4-extract u2 2)))
        (set! s3 (f32+ (v128-f32x4-extract u3 0) (v128-f32x4-extract u3 2))))
      (while (< j d)
        (let ((v f32 (load-f32 q (+ qo j))))
          (set! s0 (f32+ s0 (f32* v (load-f32 db (+ o0 j)))))
          (set! s1 (f32+ s1 (f32* v (load-f32 db (+ o1 j)))))
          (set! s2 (f32+ s2 (f32* v (load-f32 db (+ o2 j)))))
          (set! s3 (f32+ s3 (f32* v (load-f32 db (+ o3 j))))))
        (set! j (+ j 1))))
    ;; Common case: four good norms, so four positive denominators.
    (if (= (f64-gt (f64-min (f64-min n0 n1) (f64-min n2 n3)) 0.0) 1)
      (progn
        (put-f32! out (+ oo r3) (f64->f32 (f64/ (f32->f64 s3) (f64+ (f64* qn n3) eps))))
        (put-f32! out (+ oo r2) (f64->f32 (f64/ (f32->f64 s2) (f64+ (f64* qn n2) eps))))
        (put-f32! out (+ oo r1) (f64->f32 (f64/ (f32->f64 s1) (f64+ (f64* qn n1) eps))))
        (put-f32! out (+ oo r) (f64->f32 (f64/ (f32->f64 s0) (f64+ (f64* qn n0) eps))))
        (return 0)))
    (put-f32! out (+ oo r3) s3) (put-f32! out (+ oo r2) s2) (put-f32! out (+ oo r1) s1) (put-f32! out (+ oo r) s0)
    (call-leaf vk-cos-put out (+ oo r) q qo db r d norms qn n0 eps)
    (if (> r1 r) (call-leaf vk-cos-put out (+ oo r1) q qo db r1 d norms qn n1 eps))
    (if (> r2 r) (call-leaf vk-cos-put out (+ oo r2) q qo db r2 d norms qn n2 eps))
    (if (> r3 r) (call-leaf vk-cos-put out (+ oo r3) q qo db r3 d norms qn n3 eps))
    (return 0)))

;; One query against rows [start, end) in f64.
(def- vk-cos-rows64 ((out (ptr f32 mut)) (oo i64) (q (ptr f32)) (qo i64) (db (ptr f32)) (start i64) (end i64) (d i64)
                     (norms (ptr f32)) (eps f64)) -> i64
  (let ((r i64 start))
    (while (< r end)
      (put-f32! out (+ oo r) (call-leaf vk-cos-row64 q qo db r d norms eps))
      (set! r (+ r 1)))
    (return 0)))

;; Database rows [start, end), one cache block, against queries [g, ge). Each row
;; norm is computed once per call. A query's own norm waits in the last cell of
;; its output row, which the last tile reads before it overwrites it.
(def- vk-cos-block ((out (ptr f32 mut)) (q (ptr f32)) (db (ptr f32)) (norms (ptr f32)) (g i64) (ge i64) (n i64)
                    (start i64) (end i64) (d i64) (eps f64)) -> i64 (attrs avx2-fma)
  (local-buf tab 32)
  (let ((r i64 start))
    (while (< r end)
      (if (ptr-null? norms) (call-leaf vk-norms4 tab db r end d) (call-leaf vk-norms-given tab norms r end))
      (let ((n0 f64 (load-f64 tab 0)) (n1 f64 (load-f64 tab 8)) (n2 f64 (load-f64 tab 16)) (n3 f64 (load-f64 tab 24))
            (i i64 g) (e i64 (if (< (+ r 4) end) (+ r 4) end)))
        (while (< i ge)
          (let ((qn f64 (f32->f64 (load-f32 out (+ (* i n) (- n 1))))))
            (if (= (f64-lt qn 0.0) 1)
              (call-leaf vk-cos-rows64 out (* i n) q (* i d) db r e d norms eps)
              (call-leaf vk-cos-tile out (* i n) q (* i d) db r e d norms qn n0 n1 n2 n3 eps)))
          (set! i (+ i 1))))
      (set! r (+ r 4)))
    (return 0)))

;; Leave the norm of queries [g, ge) in the last cells of their output rows. An
;; unbounded query gets -1, like one with a tiny norm, and goes through f64.
(def- vk-query-norms ((out (ptr f32 mut)) (q (ptr f32)) (g i64) (ge i64) (n i64) (d i64)) -> i64 (attrs avx2-fma)
  (local-buf tab 32)
  (let ((i i64 g))
    (while (< i ge)
      (put-f64! tab 0 -1.0)
      (if (= (call-leaf vk-bounded q (* i d) d 0x57000000) 1) (call-leaf vk-norms4 tab q i (+ i 1) d))
      (put-f32! out (+ (* i n) (- n 1)) (f64->f32 (load-f64 tab 0)))
      (set! i (+ i 1)))
    (return 0)))

;; Same query groups and database blocks as the L2 scan. A block that fails the
;; magnitude check is split into rows, and only the failing rows go through f64.
(def- vk-cos-wide ((out (ptr f32 mut)) (q (ptr f32)) (db (ptr f32)) (norms (ptr f32)) (nq i64) (n i64) (d i64)
                   (eps f64)) -> i64 (attrs avx2-fma)
  (let ((g i64 0) (step i64 (call-leaf vk-block d)))
    (while (< g nq)
      (let ((ge i64 (if (< (+ g 32) nq) (+ g 32) nq)) (r i64 0))
        (call-leaf vk-query-norms out q g ge n d)
        (while (< r n)
          (let ((end i64 (if (< (+ r step) n) (+ r step) n)))
            (if (= (call-leaf vk-bounded db (* r d) (* (- end r) d) 0x57000000) 1)
              (progn (call-leaf vk-cos-block out q db norms g ge n r end d eps) (set! r end))
              (while (< r end)
                (if (= (call-leaf vk-bounded db (* r d) d 0x57000000) 1)
                  (call-leaf vk-cos-block out q db norms g ge n r (+ r 1) d eps)
                  (let ((i i64 g))
                    (while (< i ge)
                      (call-leaf vk-cos-rows64 out (* i n) q (* i d) db r (+ r 1) d norms eps)
                      (set! i (+ i 1)))))
                (set! r (+ r 1))))))
        (set! g ge)))
    (return 1)))

;; out[i * n + r] = dot(q_i, db_r) / (|q_i| * |db_r| + eps), eps finite and >= 0.
;; norms holds the n database norms, or is null with nlen = 0 to compute them.
;; A zero denominator gives +0 unless the dot product is NaN.
(def v256_cosine_sim_batch_f32 ((out (ptr f32 mut)) (olen i64) (q (ptr f32)) (qlen i64) (db (ptr f32)) (dblen i64)
                               (norms (ptr f32)) (nlen i64) (nq i64) (n i64) (d i64) (eps f32)) -> i64
  (if (or (ptr-null? out) (ptr-null? q) (ptr-null? db)
          (= (call-leaf vk-count nq) 0) (= (call-leaf vk-count n) 0) (= (call-leaf vk-count d) 0)) (return -1))
  (let ((eb i64 (f32->bits eps)))
    (if (or (> eb 0x80000000) (>= (bit-and eb 0x7fffffff) 0x7f800000)) (return -1)))
  (let ((oa u64 (ptr-addr out)) (qa u64 (ptr-addr q)) (ba u64 (ptr-addr db)))
    (if (or (= (call-leaf vk-span oa olen (* nq n) 4) 0) (= (call-leaf vk-span qa qlen (* nq d) 4) 0)
            (= (call-leaf vk-span ba dblen (* n d) 4) 0)
            (= (call-leaf vk-apart oa (* olen 4) qa (* qlen 4)) 0)
            (= (call-leaf vk-apart oa (* olen 4) ba (* dblen 4)) 0)) (return -1))
    (if (ptr-null? norms)
      (if (!= nlen 0) (return -1))
      (if (or (= (call-leaf vk-span (ptr-addr norms) nlen n 4) 0)
              (= (call-leaf vk-apart oa (* olen 4) (ptr-addr norms) (* nlen 4)) 0)) (return -1))))
  (if (or (= nq 0) (= n 0)) (return 0))
  (if (and (>= d 8) (<= d 1048576) (>= (* n d) 128) (cpu-has-avx2-fma))
    (return (call-leaf vk-cos-wide out q db norms nq n d (f32->f64 eps))))
  (let ((i i64 0))
    (while (< i nq)
      (call-leaf vk-cos-rows64 out (* i n) q (* i d) db 0 n d norms (f32->f64 eps))
      (set! i (+ i 1))))
  (return 0))

;; ---- Product-quantizer table scan ----

;; Rows [start, end) in f64: sum lut[s * 256 + code[s]] over the m subquantizers.
(def- vk-pq-rows64 ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (start i64) (end i64) (m i64)) -> i64
  (let ((r i64 start))
    (while (< r end)
      (let ((s i64 0) (o i64 (* r m)) (sum f64 0.0))
        (while (< s m)
          (set! sum (f64+ sum (f32->f64 (load-f32 lut (+ (* s 256) (load-u8 codes (+ o s)))))))
          (set! s (+ s 1)))
        (put-f32! out r (call-leaf vk-narrow sum)))
      (set! r (+ r 1)))
    (return 0)))

;; Retype a table of f32 as raw words: integer moves copy entries (and signaling
;; NaNs) unchanged and leave the vector ports free.
(def- vk-words ((p (ptr f32)) (off i64)) -> (values (ptr u32) i64)
  (return (values (+ (ptr-addr p) (* off 4)) 0)))

;; Add four successive subquantizers to eight independent row lanes.
(def- vk-pq-four ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr u32)) (start i64) (end i64) (m i64) (s i64)) -> i64
  (attrs avx2-fma)
  (local-buf buf 128)
  (let ((r i64 start))
    (while (< r end)
      (let ((o i64 (+ (* r m) s)))
        (put-u32! buf 0 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 4 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 8 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 12 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 16 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 20 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 24 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 28 (load-u32 lut (load-u8 codes o)))
        (set! o (+ (* r m) (+ s 1)))
        (put-u32! buf 32 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 36 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 40 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 44 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 48 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 52 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 56 (load-u32 lut (+ 256 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 60 (load-u32 lut (+ 256 (load-u8 codes o))))
        (set! o (+ (* r m) (+ s 2)))
        (put-u32! buf 64 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 68 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 72 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 76 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 80 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 84 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 88 (load-u32 lut (+ 512 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 92 (load-u32 lut (+ 512 (load-u8 codes o))))
        (set! o (+ (* r m) (+ s 3)))
        (put-u32! buf 96 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 100 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 104 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 108 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 112 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 116 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 120 (load-u32 lut (+ 768 (load-u8 codes o)))) (set! o (+ o m))
        (put-u32! buf 124 (load-u32 lut (+ 768 (load-u8 codes o))))
        (let ((acc f32x8 (v256-cast-i256->f32 (v256-set1-i32 0))))
          (if (> s 0) (set! acc (v256-loadu-f32 out r)))
          (set! acc (v256-add-f32 acc (v256-loadu-f32 buf 0)))
          (set! acc (v256-add-f32 acc (v256-loadu-f32 buf 32)))
          (set! acc (v256-add-f32 acc (v256-loadu-f32 buf 64)))
          (v256-storeu-f32 out r (v256-add-f32 acc (v256-loadu-f32 buf 96)))))
      (set! r (+ r 8)))
    (return 0)))

;; Add one remaining subquantizer to eight independent row lanes.
(def- vk-pq-one ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr u32)) (start i64) (end i64) (m i64) (s i64)) -> i64
  (attrs avx2-fma)
  (local-buf buf 32)
  (let ((r i64 start))
    (while (< r end)
      (let ((o i64 (+ (* r m) s)))
        (put-u32! buf 0 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 4 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 8 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 12 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 16 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 20 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 24 (load-u32 lut (load-u8 codes o))) (set! o (+ o m))
        (put-u32! buf 28 (load-u32 lut (load-u8 codes o)))
        (let ((acc f32x8 (v256-cast-i256->f32 (v256-set1-i32 0))))
          (if (> s 0) (set! acc (v256-loadu-f32 out r)))
          (v256-storeu-f32 out r (v256-add-f32 acc (v256-loadu-f32 buf 0)))))
      (set! r (+ r 8)))
    (return 0)))

;; Rows [start, end), a multiple of 8.
(def- vk-pq-block ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (start i64) (end i64) (m i64)) -> i64
  (attrs avx2-fma)
  (let ((s i64 0))
    (while (< s m)
      (let-mv ((words (ptr u32)) (_z i64)) (call-leaf vk-words lut (* s 256))
        (if (<= s (- m 4))
          (progn (call-leaf vk-pq-four out codes words start end m s) (set! s (+ s 4)))
          (progn (call-leaf vk-pq-one out codes words start end m s) (set! s (+ s 1))))))
    (return 0)))

;; 2^96 bounds every table entry so no f32 sum can overflow. Cover an odd
;; final tile by repeating at most seven rows, keeping their arithmetic identical.
(def- vk-pq-wide ((out (ptr f32 mut)) (codes (ptr u8)) (lut (ptr f32)) (n i64) (m i64)) -> i64 (attrs avx2-fma)
  (if (= (call-leaf vk-bounded lut 0 (* m 256) 0x6f800000) 0)
    (progn (call-leaf vk-pq-rows64 out codes lut 0 n m) (return 1)))
  (let ((r i64 0) (full i64 (bit-and n -8)))
    (while (< r full)
      (let ((e i64 (if (< (+ r 256) full) (+ r 256) full)))
        (call-leaf vk-pq-block out codes lut r e m)
        (set! r e)))
    (if (< full n) (call-leaf vk-pq-block out codes lut (- n 8) n m)))
  (return 1))

;; out[i] = sum over s < m of lut[s * 256 + codes[i * m + s]], for n codes of m
;; bytes. m = 0 writes zeros. The wide path needs at least 64 codes and 8 to 512
;; subquantizers; the upper bound keeps the table within 512 KiB.
(def v256_pq_adc_scan_f32 ((out (ptr f32 mut)) (olen i64) (codes (ptr u8)) (clen i64) (lut (ptr f32)) (llen i64)
                          (n i64) (m i64)) -> i64
  (if (or (ptr-null? out) (ptr-null? codes) (ptr-null? lut)
          (= (call-leaf vk-count n) 0) (= (call-leaf vk-count m) 0)) (return -1))
  (let ((oa u64 (ptr-addr out)) (ca u64 (ptr-addr codes)) (la u64 (ptr-addr lut)))
    (if (or (= (call-leaf vk-span oa olen n 4) 0) (= (call-leaf vk-span ca clen (* n m) 1) 0)
            (= (call-leaf vk-span la llen (* m 256) 4) 0)
            (= (call-leaf vk-apart oa (* olen 4) ca clen) 0)
            (= (call-leaf vk-apart oa (* olen 4) la (* llen 4)) 0)) (return -1)))
  (if (and (>= n 64) (>= m 8) (<= m 512) (cpu-has-avx2-fma)) (return (call-leaf vk-pq-wide out codes lut n m)))
  (call-leaf vk-pq-rows64 out codes lut 0 n m)
  (return 0))
