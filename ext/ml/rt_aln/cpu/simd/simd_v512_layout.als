;;; Freestanding x86-64 tensor kernels. Build with --allow-fp-simd and --verify-ir.
;;; Capacities count f32 elements. All pointers must be non-null, even for empty work.
;;; Only the used byte ranges are checked for aliasing: reads may alias each other, but
;;; writes must be disjoint. Callers own the live storage and may split work across threads.
;;; Returns -1 for invalid arguments, 0 for empty work or fallback, and 1 for the wide arm.

;; Classifies two unsigned half-open byte ranges: -1 for null nonempty or wrapping
;; ranges, 1 for overlap, and 0 for disjoint or empty ranges.
(def v512_layout_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (and (!= an 0) (or (= a 0) (u< ae a)))
          (and (!= bn 0) (or (= b 0) (u< be b))))
      (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Checks the whole declared capacity without overflowing its byte count or end address.
(def- layout-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (return (if (and (!= p 0) (>= cap need) (u<= cap 0x3fffffffffffffff)
                 (u>= (+ p (shl cap 2)) p)) 1 0)))

;; Rejects output aliasing using only the elements that the kernel will touch.
(def- layout-disjoint ((out u64) (n i64) (src u64) (m i64)) -> i64
  (return (if (= (call-leaf v512_layout_check_overlap out (shl n 2) src (shl m 2)) 0) 1 0)))

;; Evaluates one clamp-to-edge tap sequence in the same f32 order as the wide arm.
;; origin and pitch select a row or column. The kernel words are read without FP conversion.
(def- layout-conv-pixel ((src (ptr f32)) (weights (ptr u32)) (origin i64) (pitch i64) (pos i64)
                         (last i64) (radius i64)) -> f32
  (let ((j i64 0) (s f32 0.0) (q i64 (- pos radius)))
    (while (<= j (* radius 2))
      (let ((c i64 (if (< q 0) 0 (if (> q last) last q))))
        (set! s (f32+ s (f32* (ptr-load-f32 src (+ origin (* c pitch)))
                              (bits->f32 (ptr-load-u32 weights j))))))
      (set! j (+ j 1))
      (set! q (+ q 1)))
    (return s)))

;; Runs along x. The left fringe is scalar (no cross-lane permute); at the right
;; edge the vector combines in-bounds lanes with copies of the final pixel.
(def- layout-horiz-wide ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr u32))
                          (w i64) (h i64) (radius i64)) -> i64
  (attrs avx512)
  (let ((y i64 0) (row i64 0) (taps i64 (+ (* radius 2) 1)))
    (while (< y h)
      (let ((x i64 0))
        (while (and (< x radius) (< x w))
          (ptr-put-f32! out (+ row x) (call-leaf layout-conv-pixel src weights row 1 x (- w 1) radius))
          (set! x (+ x 1)))
        (while (<= (+ (+ x radius) 16) w)
          (let ((sum f32x16 (v512-setzero-f32)) (j i64 0) (p i64 (+ row (- x radius))))
            (while (< j taps)
              (let ((coeff f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 weights j)))))
                (set! sum (v512-add-f32 sum (v512-mul-f32 (v512-loadu-f32 src (+ p j)) coeff))))
              (set! j (+ j 1)))
            (v512-storeu-f32! out (+ row x) sum))
          (set! x (+ x 16)))
        (while (< x w)
          (let* ((lanes i64 (if (< (- w x) 16) (- w x) 16))
                 (mask i64 (- (shl 1 lanes) 1))
                 (edge f32x16 (v512-cast-i512->f32
                                (v512-set1-i32 (f32->bits (ptr-load-f32 src (+ row (- w 1)))))))
                 (sum f32x16 (v512-setzero-f32)) (j i64 0))
            (while (< j taps)
              (let* ((q i64 (+ (- x radius) j)) (avail i64 (- w q))
                     (n i64 (if (< avail 0) 0 (if (< avail lanes) avail lanes)))
                     (keep i64 (- (shl 1 n) 1))
                     (pixels f32x16 (v512-maskz-mov-f32 (bit-xor mask keep) edge))
                     (coeff f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 weights j)))))
                (if (!= keep 0)
                  (set! pixels (v512-cast-i512->f32
                                 (v512-or-i512 (v512-cast-f32->i512 pixels)
                                   (v512-cast-f32->i512 (v512-maskz-loadu-f32 keep src (+ row q)))))))
                ;; Zero both inactive operands, including an infinite or signaling-NaN coefficient.
                (set! sum (v512-add-f32 sum (v512-mul-f32 pixels (v512-maskz-mov-f32 mask coeff)))))
              (set! j (+ j 1)))
            (v512-mask-storeu-f32! mask out (+ row x) sum))
          (set! x (+ x 16))))
      (set! row (+ row w))
      (set! y (+ y 1)))
    (return 1)))

;; Runs along y with contiguous x lanes. Clamp the row before forming its byte address.
(def- layout-vert-wide ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr u32))
                         (w i64) (h i64) (radius i64)) -> i64
  (attrs avx512)
  (let ((y i64 0) (row i64 0) (taps i64 (+ (* radius 2) 1))
        (full i64 (bit-and w -16)) (mask i64 (- (shl 1 (bit-and w 15)) 1)))
    (while (< y h)
      (let ((x i64 0))
        (while (< x full)
          (let ((sum f32x16 (v512-setzero-f32)) (j i64 0) (q i64 (- y radius)))
            (while (< j taps)
              (let* ((p i64 (+ x (* w (if (< q 0) 0 (if (< q h) q (- h 1))))))
                     (coeff f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 weights j)))))
                (set! sum (v512-add-f32 sum (v512-mul-f32 (v512-loadu-f32 src p) coeff))))
              (set! j (+ j 1))
              (set! q (+ q 1)))
            (v512-storeu-f32! out (+ row x) sum))
          (set! x (+ x 16)))
        (if (!= mask 0)
          (let ((sum f32x16 (v512-setzero-f32)) (j i64 0) (q i64 (- y radius)))
            (while (< j taps)
              (let* ((p i64 (+ x (* w (if (< q 0) 0 (if (< q h) q (- h 1))))))
                     (coeff f32x16 (v512-cast-i512->f32 (v512-set1-i32 (ptr-load-u32 weights j)))))
                (set! sum (v512-add-f32 sum (v512-mul-f32 (v512-maskz-loadu-f32 mask src p)
                                              (v512-maskz-mov-f32 mask coeff)))))
              (set! j (+ j 1))
              (set! q (+ q 1)))
            (v512-mask-storeu-f32! mask out (+ row x) sum))))
      (set! row (+ row w))
      (set! y (+ y 1)))
    (return 1)))

;; Validates and dispatches either pass over a contiguous row-major w-by-h image.
(def- layout-conv ((out (ptr f32 mut)) (out-len i64) (src (ptr f32)) (src-len i64)
                    (weights (ptr u32)) (weights-len i64) (w i64) (h i64) (radius i64) (vertical i64)) -> i64
  (if (or (u> w 1073741824) (u> h 1073741824) (u> radius 64)) (return -1))
  (let ((n i64 (* w h)) (taps i64 (+ (* radius 2) 1)))
    (if (or (= (call-leaf layout-span-ok (ptr-addr out) out-len n) 0)
          (= (call-leaf layout-span-ok (ptr-addr src) src-len n) 0)
          (= (call-leaf layout-span-ok (ptr-addr weights) weights-len taps) 0)
          (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr src) n) 0)
          (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr weights) taps) 0))
      (return -1))
    (if (= n 0) (return 0)))
  (if (cpu-has-avx512)
    (if (= vertical 0)
      (return (call-leaf layout-horiz-wide out src weights w h radius))
      (return (call-leaf layout-vert-wide out src weights w h radius))))
  (let ((y i64 0) (row i64 0))
    (while (< y h)
      (let ((x i64 0))
        (while (< x w)
          (ptr-put-f32! out (+ row x)
            (if (= vertical 0)
              (call-leaf layout-conv-pixel src weights row 1 x (- w 1) radius)
              (call-leaf layout-conv-pixel src weights x w y (- h 1) radius)))
          (set! x (+ x 1))))
      (set! row (+ row w))
      (set! y (+ y 1))))
  (return 0))

;; Horizontal pass, using unflipped f32 taps [0, 2*radius] with radius in [0, 64].
(def v512_sep_conv1d_horiz_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                                (weights (ptr u32)) (weights_len i64) (w i64) (h i64) (radius i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 0)))

;; Vertical pass, using the same tap order and clamp-to-edge convention.
(def v512_sep_conv1d_vert_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                               (weights (ptr u32)) (weights_len i64) (w i64) (h i64) (radius i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 1)))

;; BT.709 using separate f32 multiply/add, matching the fallback's rounding order.
(def- layout-luma-wide ((out (ptr f32 mut)) (r (ptr f32)) (g (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((wr f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3e59b3d0)))
        (wg f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3f371759)))
        (wb f32x16 (v512-cast-i512->f32 (v512-set1-i32 0x3d93dd98)))
        (i i64 0))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! out i
        (v512-add-f32 (v512-add-f32 (v512-mul-f32 (v512-loadu-f32 r i) wr)
                                    (v512-mul-f32 (v512-loadu-f32 g i) wg))
          (v512-mul-f32 (v512-loadu-f32 b i) wb)))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((mask i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! mask out i
          (v512-add-f32 (v512-add-f32 (v512-mul-f32 (v512-maskz-loadu-f32 mask r i) wr)
                                      (v512-mul-f32 (v512-maskz-loadu-f32 mask g i) wg))
            (v512-mul-f32 (v512-maskz-loadu-f32 mask b i) wb)))))
    (return 1)))

;; Converts three contiguous non-interleaved planes to one BT.709 luma plane.
(def v512_rgb_to_luma_planar_f32 ((out (ptr f32 mut)) (out_len i64) (r (ptr f32)) (r_len i64)
                                  (g (ptr f32)) (g_len i64) (b (ptr f32)) (b_len i64) (n i64)) -> i64
  (if (or (u> n 1073741824)
        (= (call-leaf layout-span-ok (ptr-addr out) out_len n) 0)
        (= (call-leaf layout-span-ok (ptr-addr r) r_len n) 0)
        (= (call-leaf layout-span-ok (ptr-addr g) g_len n) 0)
        (= (call-leaf layout-span-ok (ptr-addr b) b_len n) 0)
        (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr r) n) 0)
        (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr g) n) 0)
        (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr b) n) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf layout-luma-wide out r g b n)))
  (let ((i i64 0))
    (while (< i n)
      (ptr-put-f32! out i
        (f32+ (f32+ (f32* (ptr-load-f32 r i) 0.2126) (f32* (ptr-load-f32 g i) 0.7152))
          (f32* (ptr-load-f32 b i) 0.0722)))
      (set! i (+ i 1))))
  (return 0))

;; Transposes a cache tile. The available v512 ops have no lane permutation, so
;; nondegenerate tiles use 4x4 register unpacks on the wide arm, with scalar fringes.
(def- layout-tile ((out (ptr f32 mut)) (src (ptr f32)) (d i64) (s i64) (rows i64) (cols i64)
                    (lds i64) (ldd i64) (wide i64)) -> i64
  (let ((i i64 0))
    (if (!= wide 0)
      (while (<= (+ i 4) rows)
        (let ((j i64 0) (si i64 (+ s (* i lds))))
          (while (<= (+ j 4) cols)
            (let* ((p i64 (+ si j)) (q i64 (+ (+ d (* j ldd)) i))
                   (a f32x4 (load-v128-f32 src p)) (b f32x4 (load-v128-f32 src (+ p lds)))
                   (c f32x4 (load-v128-f32 src (+ p (* 2 lds))))
                   (e f32x4 (load-v128-f32 src (+ p (* 3 lds))))
                   (ab0 f32x4 (v128-unpacklo-f32 a b)) (ab1 f32x4 (v128-unpackhi-f32 a b))
                   (ce0 f32x4 (v128-unpacklo-f32 c e)) (ce1 f32x4 (v128-unpackhi-f32 c e)))
              (put-v128-f32! out q (v128-unpacklo-f64 ab0 ce0))
              (put-v128-f32! out (+ q ldd) (v128-unpackhi-f64 ab0 ce0))
              (put-v128-f32! out (+ q (* 2 ldd)) (v128-unpacklo-f64 ab1 ce1))
              (put-v128-f32! out (+ q (* 3 ldd)) (v128-unpackhi-f64 ab1 ce1)))
            (set! j (+ j 4)))
          (while (< j cols)
            (let ((p i64 (+ si j)) (q i64 (+ (+ d (* j ldd)) i)))
              (ptr-put-f32! out q (ptr-load-f32 src p))
              (ptr-put-f32! out (+ q 1) (ptr-load-f32 src (+ p lds)))
              (ptr-put-f32! out (+ q 2) (ptr-load-f32 src (+ p (* 2 lds))))
              (ptr-put-f32! out (+ q 3) (ptr-load-f32 src (+ p (* 3 lds)))))
            (set! j (+ j 1))))
        (set! i (+ i 4))))
    (while (< i rows)
      (let ((j i64 0) (si i64 (+ s (* i lds))))
        (while (< j cols)
          (ptr-put-f32! out (+ (+ d (* j ldd)) i) (ptr-load-f32 src (+ si j)))
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; A transpose with either matrix axis equal to one is a contiguous copy.
(def- layout-copy-wide ((out (ptr f32 mut)) (src (ptr f32)) (n i64)) -> i64
  (attrs avx512)
  (let ((i i64 0))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! out i (v512-loadu-f32 src i))
      (set! i (+ i 16)))
    (if (< i n)
      (let ((mask i64 (- (shl 1 (- n i)) 1)))
        (v512-mask-storeu-f32! mask out i (v512-maskz-loadu-f32 mask src i)))))
  (return 1))

;; Validates N, C, H, W and their product before transposing each batch in 32x32 tiles.
(def- layout-transpose ((out (ptr f32 mut)) (out-len i64) (src (ptr f32)) (src-len i64)
                         (n i64) (c i64) (h i64) (w i64) (to-nhwc i64)) -> i64
  (if (or (u> n 1073741824) (u> c 1073741824) (u> h 1073741824) (u> w 1073741824)) (return -1))
  (let* ((hw i64 (* h w)) (nc i64 (* n c))
         (size i64 (* nc hw)))
    (if (or (!= (umulh nc hw) 0) (u> size 0x3fffffffffffffff)
          (= (call-leaf layout-span-ok (ptr-addr out) out-len size) 0)
          (= (call-leaf layout-span-ok (ptr-addr src) src-len size) 0)
          (= (call-leaf layout-disjoint (ptr-addr out) size (ptr-addr src) size) 0))
      (return -1))
    (if (= size 0) (return 0))
    (if (and (cpu-has-avx512) (or (= hw 1) (= c 1)))
      (return (call-leaf layout-copy-wide out src size)))
    (let ((wide i64 (if (cpu-has-avx512) 1 0)) (batch i64 0) (base i64 0)
          (rows i64 (if (= to-nhwc 1) c hw)) (cols i64 (if (= to-nhwc 1) hw c)))
      (while (< batch n)
        (let ((i i64 0))
          (while (< i rows)
            (let ((j i64 0) (nr i64 (if (< (- rows i) 32) (- rows i) 32)))
              (while (< j cols)
                (call-leaf layout-tile out src (+ (+ base (* j rows)) i) (+ (+ base (* i cols)) j)
                           nr (if (< (- cols j) 32) (- cols j) 32) cols rows wide)
                (set! j (+ j 32))))
            (set! i (+ i 32))))
        (set! base (+ base (* rows cols)))
        (set! batch (+ batch 1)))
      (return wide))))

;; Converts contiguous [N,C,H,W] to contiguous [N,H,W,C] without FP arithmetic.
(def v512_nchw_to_nhwc_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 1)))

;; Converts contiguous [N,H,W,C] to contiguous [N,C,H,W] without FP arithmetic.
(def v512_nhwc_to_nchw_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 0)))

;; Writes four cache lines per full iteration, then a masked final partial line.
(def- layout-fill-wide ((out (ptr f32 mut)) (n i64) (bits i64)) -> i64
  (attrs avx512)
  (let ((v f32x16 (v512-cast-i512->f32 (v512-set1-i32 bits))) (i i64 0))
    (while (<= (+ i 64) n)
      (v512-storeu-f32! out i v)
      (v512-storeu-f32! out (+ i 16) v)
      (v512-storeu-f32! out (+ i 32) v)
      (v512-storeu-f32! out (+ i 48) v)
      (set! i (+ i 64)))
    (while (<= (+ i 16) n)
      (v512-storeu-f32! out i v)
      (set! i (+ i 16)))
    (if (< i n)
      (v512-mask-storeu-f32! (- (shl 1 (- n i)) 1) out i v)))
  (return 1))

;; Fills n f32 elements from an unsigned 32-bit IEEE-754 payload (not a numeric conversion).
(def v512_fill_f32 ((out (ptr f32 mut)) (out_len i64) (n i64) (bits i64)) -> i64
  (if (or (u> n 1073741824) (u> bits 0xffffffff)
        (= (call-leaf layout-span-ok (ptr-addr out) out_len n) 0))
    (return -1))
  (if (= n 0) (return 0))
  (if (cpu-has-avx512) (return (call-leaf layout-fill-wide out n bits)))
  (let ((v f32 (bits->f32 bits)) (i i64 0))
    (let ((tile f32x4 (v128-splat-f32 v)))
      (while (<= (+ i 4) n)
        (put-v128-f32! out i tile)
        (set! i (+ i 4))))
    (while (< i n)
      (ptr-put-f32! out i v)
      (set! i (+ i 1))))
  (return 0))
