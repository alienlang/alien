;;; Freestanding x86-64 layout kernels. Build with --allow-fp-simd --verify-ir.
;;; Call v256_layout_init before publishing work to other threads; the default is scalar.
;;; Native dispatch requires AVX2 + FMA + F16C and OS-enabled YMM state. Pass off=1
;;; if ALIEN_NO_AVX2 has any non-empty value (including "yes"), otherwise pass off=0.
;;; Capacities are counts of four-byte elements. Even empty spans need non-null pointers.
;;; The full declared spans must not wrap. The output's used span must not overlap an
;;; input's used span; reads may alias. A strided used span includes gaps between rows.
;;; Copies and fills preserve every bit, including -0.0 and signaling/quiet NaN payloads.
;;; Kernels return -1 for invalid input, 0 for no work or scalar, and 1 for AVX2 work.

;; Configure dispatch once, before any concurrent readers. The host owns the env lookup.
(def v256_layout_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return 0))

;; Report whether startup enabled the AVX2 arm.
(def v256_layout_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Classifies two unsigned half-open byte ranges: -1 for null nonempty or wrapping
;; ranges, 1 for overlap, and 0 for disjoint or empty ranges.
(def v256_layout_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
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
  (return (if (= (call-leaf v256_layout_check_overlap out (shl n 2) src (shl m 2)) 0) 1 0)))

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

;; Shared scalar fringe (and scalar fallback) for either convolution pass on one row.
(def- layout-conv-row ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr u32))
                        (w i64) (h i64) (radius i64) (vertical i64) (y i64) (start i64) (end i64)) -> i64
  (let ((row i64 (* y w)) (x i64 start))
    (while (< x end)
      (ptr-put-f32! out (+ row x)
        (if (= vertical 0)
          (call-leaf layout-conv-pixel src weights row 1 x (- w 1) radius)
          (call-leaf layout-conv-pixel src weights x w y (- h 1) radius)))
      (set! x (+ x 1))))
  (return 0))

;; Run only complete in-bounds vectors; the caller handles both scalar fringes after
;; VZEROUPPER on return. Vertical taps clamp the row before forming any address.
(def- layout-conv-row-wide ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr u32))
                             (w i64) (h i64) (radius i64) (vertical i64) (y i64) (start i64) (end i64)) -> i64
  (attrs avx2-fma)
  (local-buf words 32)
  (let ((row i64 (* y w)) (x i64 start) (taps i64 (+ (* radius 2) 1)))
    (while (< x end)
      (let ((sum f32x8 (v256-setzero-f32)) (j i64 0))
        (while (< j taps)
          (let* ((q i64 (+ (- y radius) j))
                 (p i64 (if (= vertical 0) (+ row (+ (- x radius) j))
                          (+ x (* w (if (< q 0) 0 (if (< q h) q (- h 1)))))))
                 (half v128 (v128-splat-i32 (ptr-load-u32 weights j))))
            (put-v128! words 0 half)
            (put-v128! words 16 half)
            (set! sum (v256-add-f32 sum (v256-mul-f32 (v256-loadu-f32 src p)
                                           (v256-cast-i256->f32 (v256-loadu-i256 words 0))))))
          (set! j (+ j 1)))
        (v256-storeu-f32 out (+ row x) sum))
      (set! x (+ x 8))))
  (return 1))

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
  (let* ((start i64 (if (= vertical 0) radius 0))
         (full i64 (bit-and (- w (* 2 start)) -8)) (end i64 (+ start full)) (y i64 0))
    (if (and (>= full 8) (cpu-has-avx2-fma))
      (progn
        (while (< y h)
          (call-leaf layout-conv-row-wide out src weights w h radius vertical y start end)
          (if (!= start 0) (call-leaf layout-conv-row out src weights w h radius vertical y 0 start))
          (if (< end w) (call-leaf layout-conv-row out src weights w h radius vertical y end w))
          (set! y (+ y 1)))
        (return 1)))
    (while (< y h)
      (call-leaf layout-conv-row out src weights w h radius vertical y 0 w)
      (set! y (+ y 1))))
  (return 0))

;; Horizontal pass, using unflipped f32 taps [0, 2*radius] with radius in [0, 64].
(def v256_sep_conv1d_horiz_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                                (weights (ptr u32)) (weights_len i64) (w i64) (h i64) (radius i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 0)))

;; Vertical pass, using the same tap order and clamp-to-edge convention.
(def v256_sep_conv1d_vert_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                               (weights (ptr u32)) (weights_len i64) (w i64) (h i64) (radius i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 1)))

;; Integer representations of the three BT.709 coefficients, broadcast to eight lanes.
(const-table layout-luma-weights (array u8 96)
  (208 179 89 62 208 179 89 62 208 179 89 62 208 179 89 62
   208 179 89 62 208 179 89 62 208 179 89 62 208 179 89 62
   89 23 55 63 89 23 55 63 89 23 55 63 89 23 55 63
   89 23 55 63 89 23 55 63 89 23 55 63 89 23 55 63
   152 221 147 61 152 221 147 61 152 221 147 61 152 221 147 61
   152 221 147 61 152 221 147 61 152 221 147 61 152 221 147 61))

;; BT.709 uses separate multiply and add, matching the scalar rounding order.
(def- layout-luma-wide ((out (ptr f32 mut)) (r (ptr f32)) (g (ptr f32)) (b (ptr f32)) (n i64)) -> i64
  (attrs avx2-fma)
  (let ((wr f32x8 (v256-cast-i256->f32 (v256-loadu-i256 layout-luma-weights 0)))
        (wg f32x8 (v256-cast-i256->f32 (v256-loadu-i256 layout-luma-weights 32)))
        (wb f32x8 (v256-cast-i256->f32 (v256-loadu-i256 layout-luma-weights 64)))
        (i i64 0))
    (while (< i n)
      (v256-storeu-f32 out i
        (v256-add-f32 (v256-add-f32 (v256-mul-f32 (v256-loadu-f32 r i) wr)
                                    (v256-mul-f32 (v256-loadu-f32 g i) wg))
          (v256-mul-f32 (v256-loadu-f32 b i) wb)))
      (set! i (+ i 8))))
  (return 1))

;; Converts three contiguous non-interleaved planes to one BT.709 luma plane.
(def v256_rgb_to_luma_planar_f32 ((out (ptr f32 mut)) (out_len i64) (r (ptr f32)) (r_len i64)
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
  (let ((i i64 0) (arm i64 0))
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (progn
        (set! i (bit-and n -8))
        (set! arm (call-leaf layout-luma-wide out r g b i))))
    (while (< i n)
      (ptr-put-f32! out i
        (f32+ (f32+ (f32* (ptr-load-f32 r i) 0.2126) (f32* (ptr-load-f32 g i) 0.7152))
          (f32* (ptr-load-f32 b i) 0.0722)))
      (set! i (+ i 1)))
    (return arm)))


;; Validate both declarations before checking the used byte ranges for aliasing.
(def- layout-pair-ok ((out u64) (out-len i64) (dn i64) (src u64) (src-len i64) (sn i64)) -> i64
  (return (if (and (!= (call-leaf layout-span-ok out out-len dn) 0)
                   (!= (call-leaf layout-span-ok src src-len sn) 0)
                   (!= (call-leaf layout-disjoint out dn src sn) 0)) 1 0)))

;; Bounded dimensions and a validated leading stride make the last row's end safe.
(def- layout-strided-size ((rows i64) (cols i64) (ld i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> ld 1073741824) (< ld cols)) (return -1))
  (return (if (or (= rows 0) (= cols 0)) 0 (+ (* (- rows 1) ld) cols))))

;; Copy a whole number of 32-byte vectors, four at a time on long segments.
(def- layout-copy-wide ((out (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64) (n i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 32) n)
      (let ((p i64 (+ s i)) (q i64 (+ d i)))
        (v256-storeu-i256 out q (v256-loadu-i256 src p))
        (v256-storeu-i256 out (+ q 8) (v256-loadu-i256 src (+ p 8)))
        (v256-storeu-i256 out (+ q 16) (v256-loadu-i256 src (+ p 16)))
        (v256-storeu-i256 out (+ q 24) (v256-loadu-i256 src (+ p 24))))
      (set! i (+ i 32)))
    (while (< i n)
      (v256-storeu-i256 out (+ d i) (v256-loadu-i256 src (+ s i)))
      (set! i (+ i 8))))
  (return 1))

;; Short copies use the same scalar loop as the tail. The wide leaf clears YMM
;; upper halves before returning, so the scalar loop never inherits dirty state.
(def- layout-copy ((out (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64) (n i64)) -> i64
  (let ((i i64 0) (arm i64 0))
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (progn
        (set! i (bit-and n -8))
        (set! arm (call-leaf layout-copy-wide out d src s i))))
    (while (< i n)
      (ptr-put-f32! out (+ d i) (ptr-load-f32 src (+ s i)))
      (set! i (+ i 1)))
    (return arm)))

;; Build an integer payload vector without a floating-point broadcast. The
;; SSE2 integer dword splat plus two stack stores supplies all eight lanes.
(def- layout-fill-wide ((out (ptr f32 mut)) (d i64) (n i64) (bits i64)) -> i64
  (attrs avx2-fma)
  (local-buf words 32)
  (let ((half v128 (v128-splat-i32 bits)))
    (put-v128! words 0 half)
    (put-v128! words 16 half))
  (let ((v i64x4 (v256-loadu-i256 words 0)) (i i64 0))
    (while (<= (+ i 32) n)
      (let ((q i64 (+ d i)))
        (v256-storeu-i256 out q v)
        (v256-storeu-i256 out (+ q 8) v)
        (v256-storeu-i256 out (+ q 16) v)
        (v256-storeu-i256 out (+ q 24) v))
      (set! i (+ i 32)))
    (while (< i n)
      (v256-storeu-i256 out (+ d i) v)
      (set! i (+ i 8))))
  (return 1))

;; Fill only complete vectors in the AVX2 leaf and write the rest as u32 words.
(def- layout-fill ((out (ptr f32 mut)) (d i64) (n i64) (bits i64)) -> i64
  (let ((i i64 0) (arm i64 0))
    (if (and (>= n 8) (cpu-has-avx2-fma))
      (progn
        (set! i (bit-and n -8))
        (set! arm (call-leaf layout-fill-wide out d i bits))))
    (while (< i n)
      (ptr-put-f32! out (+ d i) (bits->f32 bits))
      (set! i (+ i 1)))
    (return arm)))

;; Fill n f32 elements with an exact unsigned IEEE-754 word, not a numeric conversion.
(def v256_fill_f32 ((out (ptr f32 mut)) (out_len i64) (n i64) (bits i64)) -> i64
  (if (or (u> n 1073741824) (u> bits 0xffffffff)
          (= (call-leaf layout-span-ok (ptr-addr out) out_len n) 0)) (return -1))
  (return (call-leaf layout-fill out 0 n bits)))

;; A checked f32 output span may also be addressed in bytes for integer XMM stores.
(def- layout-byte-ptr ((addr i64)) -> (values (ptr u8 mut) i64)
  (return (values addr 0)))

;; Transpose 4x8 tiles. Each integer unpack first pairs rows 0/2 and 1/3;
;; unpacking those pairs again places the four words of a column in row order.
(def- layout-transpose-block ((out (ptr u8 mut)) (d i64) (src (ptr f32)) (s i64)
                               (ldd i64) (lds i64) (cols i64)) -> i64
  (attrs avx2-fma)
  (let ((j i64 0))
    (while (< j cols)
      (let* ((p i64 (+ s j)) (q i64 (+ d (* j ldd)))
             (a i64x4 (v256-loadu-i256 src p)) (b i64x4 (v256-loadu-i256 src (+ p lds)))
             (c i64x4 (v256-loadu-i256 src (+ p (* 2 lds)))) (e i64x4 (v256-loadu-i256 src (+ p (* 3 lds))))
             (a0 v128 (v256-extracti128-i256 a 0)) (b0 v128 (v256-extracti128-i256 b 0))
             (c0 v128 (v256-extracti128-i256 c 0)) (e0 v128 (v256-extracti128-i256 e 0))
             (a1 v128 (v256-extracti128-i256 a 1)) (b1 v128 (v256-extracti128-i256 b 1))
             (c1 v128 (v256-extracti128-i256 c 1)) (e1 v128 (v256-extracti128-i256 e 1))
             (ac0 v128 (v128-unpacklo-i32 a0 c0)) (ac1 v128 (v128-unpackhi-i32 a0 c0))
             (be0 v128 (v128-unpacklo-i32 b0 e0)) (be1 v128 (v128-unpackhi-i32 b0 e0))
             (ac2 v128 (v128-unpacklo-i32 a1 c1)) (ac3 v128 (v128-unpackhi-i32 a1 c1))
             (be2 v128 (v128-unpacklo-i32 b1 e1)) (be3 v128 (v128-unpackhi-i32 b1 e1)))
        (put-v128! out (shl q 2) (v128-unpacklo-i32 ac0 be0))
        (put-v128! out (shl (+ q ldd) 2) (v128-unpackhi-i32 ac0 be0))
        (put-v128! out (shl (+ q (* 2 ldd)) 2) (v128-unpacklo-i32 ac1 be1))
        (put-v128! out (shl (+ q (* 3 ldd)) 2) (v128-unpackhi-i32 ac1 be1))
        (put-v128! out (shl (+ q (* 4 ldd)) 2) (v128-unpacklo-i32 ac2 be2))
        (put-v128! out (shl (+ q (* 5 ldd)) 2) (v128-unpackhi-i32 ac2 be2))
        (put-v128! out (shl (+ q (* 6 ldd)) 2) (v128-unpacklo-i32 ac3 be3))
        (put-v128! out (shl (+ q (* 7 ldd)) 2) (v128-unpackhi-i32 ac3 be3)))
      (set! j (+ j 8))))
  (return 1))

;; Transpose a subrectangle of a matrix (also the scalar-only implementation).
(def- layout-transpose-scalar ((out (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64)
                                (ldd i64) (lds i64) (rows i64) (cols i64)) -> i64
  (let ((i i64 0))
    (while (< i rows)
      (let ((j i64 0) (p i64 (+ s (* i lds))) (q i64 (+ d i)))
        (while (< j cols)
          (ptr-put-f32! out q (ptr-load-f32 src (+ p j)))
          (set! q (+ q ldd))
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Dispatch full tiles only for axes >= 8, with scalar right and bottom fringes.
(def- layout-transpose-matrix ((out (ptr f32 mut)) (d i64) (src (ptr f32)) (s i64)
                                (ldd i64) (lds i64) (rows i64) (cols i64)) -> i64
  (if (or (and (= rows 1) (= ldd 1)) (and (= cols 1) (= lds 1)))
    (return (call-leaf layout-copy out d src s (* rows cols))))
  (if (and (>= rows 8) (>= cols 8) (cpu-has-avx2-fma))
    (let-mv ((bytes (ptr u8 mut)) (unused i64)) (call-leaf layout-byte-ptr (ptr-addr out))
      (let ((i i64 0) (full i64 (bit-and cols -8)))
        (while (<= (+ i 4) rows)
          (let ((p i64 (+ s (* i lds))) (q i64 (+ d i)))
            (call-leaf layout-transpose-block bytes q src p ldd lds full)
            (if (< full cols)
              (call-leaf layout-transpose-scalar out (+ q (* full ldd)) src (+ p full) ldd lds 4 (- cols full))))
          (set! i (+ i 4)))
        (if (< i rows)
          (call-leaf layout-transpose-scalar out (+ d i) src (+ s (* i lds)) ldd lds (- rows i) cols))
        (return 1))))
  (return (call-leaf layout-transpose-scalar out d src s ldd lds rows cols)))

;; Transpose an out-of-place row-major matrix with independent row strides.
(def v256_transpose_2d_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                            (rows i64) (cols i64) (lds i64) (ldd i64)) -> i64
  (let ((sn i64 (call-leaf layout-strided-size rows cols lds))
        (dn i64 (call-leaf layout-strided-size cols rows ldd)))
    (if (or (< sn 0) (< dn 0) (= (call-leaf layout-pair-ok (ptr-addr out) out_len dn (ptr-addr src) src_len sn) 0))
      (return -1))
    (if (= sn 0) (return 0))
    (return (call-leaf layout-transpose-matrix out 0 src 0 ldd lds rows cols))))

;; Check the count before computing bytes; then treat each batch as its own matrix.
(def- layout-transpose ((out (ptr f32 mut)) (out-len i64) (src (ptr f32)) (src-len i64)
                         (n i64) (c i64) (h i64) (w i64) (forward i64)) -> i64
  (if (or (u> n 1073741824) (u> c 1073741824) (u> h 1073741824) (u> w 1073741824)) (return -1))
  (let* ((hw i64 (* h w)) (nc i64 (* n c)) (size i64 (* nc hw)))
    (if (or (!= (umulh nc hw) 0) (u> size 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out-len size (ptr-addr src) src-len size) 0)) (return -1))
    (if (= size 0) (return 0))
    (if (or (= hw 1) (= c 1)) (return (call-leaf layout-copy out 0 src 0 size)))
    (let ((base i64 0) (step i64 (* c hw)) (arm i64 0)
          (rows i64 (if (= forward 1) c hw)) (cols i64 (if (= forward 1) hw c)))
      (while (< base size)
        (set! arm (call-leaf layout-transpose-matrix out base src base rows cols rows cols))
        (set! base (+ base step)))
      (return arm))))

;; Convert contiguous [N,C,H,W] to contiguous [N,H,W,C], using raw 32-bit payloads.
(def v256_nchw_to_nhwc_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 1)))

;; Convert contiguous [N,H,W,C] to contiguous [N,C,H,W], using raw 32-bit payloads.
(def v256_nhwc_to_nchw_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 0)))

;; Copy rows between strided and lane-padded panels after checking both spans.
(def- layout-panel ((out (ptr f32 mut)) (out-len i64) (src (ptr f32)) (src-len i64)
                     (rows i64) (cols i64) (stride i64) (pack i64)) -> i64
  (if (u> cols 1073741824) (return -1))
  (let* ((rounded i64 (bit-and (+ cols 7) -8)) (strided i64 (call-leaf layout-strided-size rows cols stride))
         (packed i64 (if (= pack 1) (* rows rounded) (call-leaf layout-strided-size rows cols rounded)))
         (dn i64 (if (= pack 1) packed strided)) (sn i64 (if (= pack 1) strided packed)))
    (if (or (< strided 0) (< packed 0)
            (= (call-leaf layout-pair-ok (ptr-addr out) out-len dn (ptr-addr src) src-len sn) 0)) (return -1))
    (if (= sn 0) (return 0))
    (let ((r i64 0) (arm i64 0) (lds i64 (if (= pack 1) stride rounded)) (ldd i64 (if (= pack 1) rounded stride)))
      (while (< r rows)
        (let ((d i64 (* r ldd)))
          (set! arm (call-leaf layout-copy out d src (* r lds) cols))
          (if (= pack 1) (call-leaf layout-fill out (+ d cols) (- rounded cols) 0)))
        (set! r (+ r 1)))
      (return arm))))

;; Pack rows with a leading stride into contiguous rows rounded up to 8 lanes.
;; Each new padding word has the exact +0.0 encoding.
(def v256_pack_row_panel_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                              (rows i64) (cols i64) (lds i64)) -> i64
  (return (call-leaf layout-panel out out_len src src_len rows cols lds 1)))

;; Unpack only the live columns from each lane-padded row; do not write stride gaps.
(def v256_unpack_row_panel_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                                (rows i64) (cols i64) (ldd i64)) -> i64
  (return (call-leaf layout-panel out out_len src src_len rows cols ldd 0)))

;; Pad a contiguous matrix with exact constant words on all four edges.
(def v256_pad_2d_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64) (rows i64) (cols i64)
                      (top i64) (bottom i64) (left i64) (right i64) (bits i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> top 1073741824) (u> bottom 1073741824)
          (u> left 1073741824) (u> right 1073741824) (u> bits 0xffffffff)) (return -1))
  (let* ((height i64 (+ rows (+ top bottom))) (width i64 (+ cols (+ left right)))
         (dn i64 (* height width)) (sn i64 (* rows cols)))
    (if (or (u> dn 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out_len dn (ptr-addr src) src_len sn) 0)) (return -1))
    (if (= dn 0) (return 0))
    (if (= sn 0) (return (call-leaf layout-fill out 0 dn bits)))
    (let ((y i64 0) (d i64 (* top width)) (arm i64 (call-leaf layout-fill out 0 (* top width) bits)))
      (while (< y rows)
        (set! arm (bit-or arm (call-leaf layout-fill out d left bits)))
        (set! arm (bit-or arm (call-leaf layout-copy out (+ d left) src (* y cols) cols)))
        (set! arm (bit-or arm (call-leaf layout-fill out (+ (+ d left) cols) right bits)))
        (set! d (+ d width))
        (set! y (+ y 1)))
      (return (bit-or arm (call-leaf layout-fill out d (* bottom width) bits))))))

;; Permute [A,B,C] to [B,A,C], copying each contiguous C-word group intact.
(def v256_permute_3d_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                          (a i64) (b i64) (c i64)) -> i64
  (if (or (u> a 1073741824) (u> b 1073741824) (u> c 1073741824)) (return -1))
  (let* ((ab i64 (* a b)) (n i64 (* ab c)))
    (if (or (!= (umulh ab c) 0) (u> n 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out_len n (ptr-addr src) src_len n) 0)) (return -1))
    (if (= n 0) (return 0))
    (if (or (= a 1) (= b 1)) (return (call-leaf layout-copy out 0 src 0 n)))
    (if (= c 1) (return (call-leaf layout-transpose-matrix out 0 src 0 a b a b)))
    (let ((y i64 0) (d i64 0) (arm i64 0))
      (while (< y b)
        (let ((x i64 0) (s i64 (* y c)))
          (while (< x a)
            (set! arm (call-leaf layout-copy out d src s c))
            (set! s (+ s (* b c)))
            (set! d (+ d c))
            (set! x (+ x 1))))
        (set! y (+ y 1)))
      (return arm))))
