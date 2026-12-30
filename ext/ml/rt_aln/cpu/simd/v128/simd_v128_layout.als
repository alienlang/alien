;;; Freestanding layout kernels for baseline x86-64 SSE2 and AArch64 NEON.
;;; Build with --allow-fp-simd --verify-ir and exactly one address selector:
;;;
;;;   --quoted-def v128-layout-x64 for --target x86-64-linux and x86-64-none
;;;   --quoted-def v128-layout-a64 for --target aarch64-linux and aarch64-none
;;;
;;; Typed Alien-S has no arch-id query, so the caller picks address validation
;;; at compile time and the selector must match --target. Omitting the
;;; selector fails closed, because the file then contains no leaves. The host owns
;;; ALIEN_NO_SIMD and passes its choice to v128_layout_init; pass the resulting
;;; token as the final kernel argument.
;;; Capacities count 32-bit words. All pointers must be non-null, even for empty work.
;;; Declared spans must not wrap. Used spans must fit in signed byte offsets.
;;; Output and input used spans must be disjoint; inputs may alias each other.
;;; A strided used span includes inter-row gaps.
;;; Kernels return -1 for invalid input, 0 for empty or scalar work, 1 if a vector ran.
;;;
;;; The x86-64 selector keeps the landed full 64-bit checks unchanged. Null
;;; means the address itself is zero, no range may wrap past 2^64, and
;;; different top bytes are different memory. Its exported overlap checker
;;; still treats an empty range as overlapping nothing, even at null.
;;;
;;; The AArch64 selector applies Top Byte Ignore (TBI), where the hardware
;;; ignores bits[63:56]. Android MTE and HWASan tags such as 0xb4 and 0xb5
;;; live in that byte, so validation untags every address copy with AND
;;; 0x00ffffffffffffff before the null, range and overlap tests below.
;;; Untagged zero counts as null and is refused even for empty work or an
;;; empty range. A declared span or checked range may end exactly at 2^56,
;;; but one byte past that limit is refused. The same low 56 bits under 0xb4
;;; versus 0xb5, or 0xb4 versus untagged, are the same memory. Memory
;;; accesses keep the caller's original tagged pointer, because only the
;;; validation copies are untagged.
;;;
;;; A wrong selector is unsafe, not merely strict. The x64 definitions on
;;; AArch64 would accept a tagged null, treat differently tagged aliases as
;;; disjoint and then overwrite an unread input, and accept a span crossing
;;; 2^56 whose accesses wrap in the low 56 bits. The a64 definitions on
;;; x86-64 would strip meaningful high bits, reject valid high ranges, and
;;; conflate distinct addresses. Only the test suite builds the a64
;;; definitions for an x86-64 host. There, kernels get tagged pointers only in
;;; refused or empty calls and do live work on the host's own addresses, and
;;; the overlap checker never dereferences any pointer.
;;; Inner quoted forms start at column zero so the test fault mutator still works.

;; Shared kernels. The matching address group below supplies the two helpers
;; that every kernel reaches through layout-span-ok and layout-disjoint, so
;; this group is extracted only as part of v128-layout-x64 or v128-layout-a64.
(def v128-layout-common ()
  '(
;; Return a dispatch token without storing process-wide mutable state.
(def v128_layout_init ((disable i64)) -> i64
  (return (if (= disable 0) 1 0)))

;; Query the caller's token; only 1 selects the baseline SIMD arm.
(def v128_layout_has_simd ((simd i64)) -> i64
  (return (if (= simd 1) 1 0)))

;; Sizes passed here have already been bounded by valid declarations. The
;; selected address group supplies v128_layout_check_overlap and layout-span-ok,
;; and these two helpers are the only pointer validation in the file.
(def- layout-disjoint ((out u64) (dn i64) (src u64) (sn i64)) -> i64
  (return (if (= (call-leaf v128_layout_check_overlap out (shl dn 2) src (shl sn 2)) 0) 1 0)))

;; Validate both declarations before testing used-span overlap.
(def- layout-pair-ok ((out u64) (out-len i64) (dn i64) (src u64) (src-len i64) (sn i64)) -> i64
  (return (if (and (= (call-leaf layout-span-ok out out-len dn) 1)
                   (= (call-leaf layout-span-ok src src-len sn) 1)
                   (= (call-leaf layout-disjoint out dn src sn) 1)) 1 0)))

;; Evaluate a clamped tap sequence at a single pixel, in tap order.
(def- layout-conv-pixel ((src (ptr f32)) (weights (ptr f32)) (origin i64) (pitch i64) (pos i64)
                         (last i64) (radius i64)) -> f32
  (let ((j i64 0) (s f32 0.0) (q i64 (- pos radius)))
    (while (<= j (* radius 2))
      (let* ((c i64 (if (< q 0) 0 (if (> q last) last q)))
             (pixel f32 (ptr-load-f32 src (+ origin (* c pitch))))
             (tap f32 (ptr-load-f32 weights j)))
        (set! s (f32+ s (f32* pixel tap))))
      (set! j (+ j 1))
      (set! q (+ q 1)))
    (return s)))

;; Handle scalar fringes or the complete row when there is no usable vector.
(def- layout-conv-row ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr f32))
                       (w i64) (h i64) (radius i64) (vertical i64) (y i64) (start i64) (end i64)) -> i64
  (let ((row i64 (* y w)) (x i64 start))
    (while (< x end)
      (ptr-put-f32! out (+ row x)
        (if (= vertical 0)
          (call-leaf layout-conv-pixel src weights row 1 x (- w 1) radius)
          (call-leaf layout-conv-pixel src weights x w y (- h 1) radius)))
      (set! x (+ x 1))))
  (return 0))

;; Run only complete in-bounds vectors. Clamp vertical taps before computing row addresses.
;; Do not fuse multiply and add: the scalar and vector arms use the same f32 rounding order.
(def- layout-conv-wide ((out (ptr f32 mut)) (src (ptr f32)) (weights (ptr f32))
                        (w i64) (h i64) (radius i64) (vertical i64) (y i64) (start i64) (end i64)) -> i64
  (let ((row i64 (* y w)) (x i64 start) (taps i64 (+ (* radius 2) 1)))
    (while (< x end)
      (let ((sum v128 (v128-splat-f32 0.0)) (j i64 0))
        (while (< j taps)
          (let* ((q i64 (+ (- y radius) j))
                 (p i64 (if (= vertical 0) (+ row (+ (- x radius) j))
                          (+ x (* w (if (< q 0) 0 (if (< q h) q (- h 1))))))))
            (let ((pixels v128 (ptr-load-v128 src p)) (tap v128 (v128-splat-f32 (ptr-load-f32 weights j))))
              (set! sum (v128-f32x4-add sum (v128-f32x4-mul pixels tap)))))
          (set! j (+ j 1)))
        (ptr-put-v128! out (+ row x) sum))
      (set! x (+ x 4))))
  (return 1))

;; Validate all spans before choosing the work interval for either axis.
(def- layout-conv ((out (ptr f32 mut)) (out-len i64) (src (ptr f32)) (src-len i64)
                    (weights (ptr f32)) (weights-len i64) (w i64) (h i64) (radius i64)
                    (vertical i64) (simd i64)) -> i64
  (if (or (u> w 1073741824) (u> h 1073741824) (u> radius 64)) (return -1))
  (let ((n i64 (* w h)) (taps i64 (+ (* radius 2) 1)))
    (if (or (= (call-leaf layout-pair-ok (ptr-addr out) out-len n (ptr-addr src) src-len n) 0)
            (= (call-leaf layout-span-ok (ptr-addr weights) weights-len taps) 0)
            (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr weights) taps) 0)) (return -1))
    (if (= n 0) (return 0)))
  (let* ((edge i64 (if (= vertical 0) radius 0)) (full i64 (bit-and (- w (* 2 edge)) -4))
         (wide i64 (if (and (= simd 1) (>= full 4)) 1 0))
         (start i64 (if (= wide 1) edge 0)) (end i64 (if (= wide 1) (+ edge full) 0)) (y i64 0))
    (while (< y h)
      (if (> start 0) (call-leaf layout-conv-row out src weights w h radius vertical y 0 start))
      (if (= wide 1) (call-leaf layout-conv-wide out src weights w h radius vertical y start end))
      (if (< end w) (call-leaf layout-conv-row out src weights w h radius vertical y end w))
      (set! y (+ y 1)))
    (return wide)))

;; Horizontal clamp-to-edge pass with unflipped taps [0, 2*radius], radius in [0,64].
(def v128_sep_conv1d_horiz_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                                (weights (ptr f32)) (weights_len i64) (w i64) (h i64) (radius i64) (simd i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 0 simd)))

;; Vertical clamp-to-edge pass with the same tap order.
(def v128_sep_conv1d_vert_f32 ((out (ptr f32 mut)) (out_len i64) (src (ptr f32)) (src_len i64)
                               (weights (ptr f32)) (weights_len i64) (w i64) (h i64) (radius i64) (simd i64)) -> i64
  (return (call-leaf layout-conv out out_len src src_len weights weights_len w h radius 1 simd)))

;; Convert three planes to BT.709 luma. A short tail never evaluates inactive lanes.
(def v128_rgb_to_luma_planar_f32 ((out (ptr f32 mut)) (out_len i64) (r (ptr f32)) (r_len i64)
                                  (g (ptr f32)) (g_len i64) (b (ptr f32)) (b_len i64) (n i64) (simd i64)) -> i64
  (if (or (u> n 1073741824)
          (= (call-leaf layout-pair-ok (ptr-addr out) out_len n (ptr-addr r) r_len n) 0)
          (= (call-leaf layout-span-ok (ptr-addr g) g_len n) 0)
          (= (call-leaf layout-span-ok (ptr-addr b) b_len n) 0)
          (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr g) n) 0)
          (= (call-leaf layout-disjoint (ptr-addr out) n (ptr-addr b) n) 0)) (return -1))
  (let ((i i64 0) (full i64 (if (= simd 1) (bit-and n -4) 0)))
    (if (> full 0)
      (let ((wr v128 (v128-splat-f32 0.2126)) (wg v128 (v128-splat-f32 0.7152)) (wb v128 (v128-splat-f32 0.0722)))
        (while (< i full)
          (ptr-put-v128! out i
            (v128-f32x4-add (v128-f32x4-add (v128-f32x4-mul (ptr-load-v128 r i) wr)
                                           (v128-f32x4-mul (ptr-load-v128 g i) wg))
              (v128-f32x4-mul (ptr-load-v128 b i) wb)))
          (set! i (+ i 4)))))
    (while (< i n)
      (ptr-put-f32! out i
        (f32+ (f32+ (f32* (ptr-load-f32 r i) 0.2126) (f32* (ptr-load-f32 g i) 0.7152))
          (f32* (ptr-load-f32 b i) 0.0722)))
      (set! i (+ i 1)))
    (return (if (> full 0) 1 0))))

;; Reinterpret checked word addresses for integer vector loads and stores, which use byte offsets.
(def- layout-byte-views ((d u64) (s u64)) -> (values (ptr u8 mut) (ptr u8))
  (return (values d s)))

;; Copy complete vectors followed by exact word loads/stores for any fringe.
(def- layout-copy ((out (ptr u32 mut)) (d i64) (src (ptr u32)) (s i64) (n i64) (simd i64)) -> i64
  (let ((i i64 0) (full i64 (if (= simd 1) (bit-and n -4) 0)))
    (if (> full 0)
      (let-mv ((db (ptr u8 mut)) (sb (ptr u8))) (call-leaf layout-byte-views (ptr-addr out) (ptr-addr src))
        (while (< i full)
          (put-v128! db (shl (+ d i) 2) (load-v128 sb (shl (+ s i) 2)))
          (set! i (+ i 4)))))
    (while (< i n)
      (ptr-put-u32! out (+ d i) (ptr-load-u32 src (+ s i)))
      (set! i (+ i 1)))
    (return (if (> full 0) 1 0))))

;; Broadcast an integer payload. Neither this path nor the word tail interprets it as a float.
(def- layout-fill ((out (ptr u32 mut)) (d i64) (n i64) (bits i64) (simd i64)) -> i64
  (let ((i i64 0) (full i64 (if (= simd 1) (bit-and n -4) 0)))
    (if (> full 0)
      (let-mv ((db (ptr u8 mut)) (unused (ptr u8))) (call-leaf layout-byte-views (ptr-addr out) 0)
        (let ((v v128 (v128-splat-i32 bits)))
          (while (<= (+ i 16) full)
            (let ((q i64 (shl (+ d i) 2)))
              (put-v128! db q v)
              (put-v128! db (+ q 16) v)
              (put-v128! db (+ q 32) v)
              (put-v128! db (+ q 48) v))
            (set! i (+ i 16)))
          (while (< i full)
            (put-v128! db (shl (+ d i) 2) v)
            (set! i (+ i 4))))))
    (while (< i n)
      (ptr-put-u32! out (+ d i) bits)
      (set! i (+ i 1)))
    (return (if (> full 0) 1 0))))

;; Fill n words with an exact IEEE-754 payload, not a numeric conversion.
(def v128_fill_f32 ((out (ptr u32 mut)) (out_len i64) (n i64) (bits i64) (simd i64)) -> i64
  (if (or (u> n 1073741824) (u> bits 0xffffffff)
          (= (call-leaf layout-span-ok (ptr-addr out) out_len n) 0)) (return -1))
  (return (call-leaf layout-fill out 0 n bits simd)))

;; Bound dimensions and the leading stride before forming the last row's end.
(def- layout-strided-size ((rows i64) (cols i64) (ld i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> ld 1073741824) (< ld cols)) (return -1))
  (return (if (or (= rows 0) (= cols 0)) 0 (+ (* (- rows 1) ld) cols))))

;; Transpose a tile of complete 4x4 blocks. Two stages of integer unpacks form columns.
(def- layout-tile-wide ((out (ptr u32 mut)) (d i64) (src (ptr u32)) (s i64)
                         (rows i64) (cols i64) (lds i64) (ldd i64)) -> i64
  (let-mv ((db (ptr u8 mut)) (sb (ptr u8))) (call-leaf layout-byte-views (ptr-addr out) (ptr-addr src))
    (let ((i i64 0) (ss i64 (shl lds 2)) (ds i64 (shl ldd 2)))
      (while (< i rows)
        (let ((j i64 0) (p i64 (shl (+ s (* i lds)) 2)) (q i64 (shl (+ d i) 2)))
          (while (< j cols)
            (let* ((a v128 (load-v128 sb p)) (b v128 (load-v128 sb (+ p ss)))
                   (c v128 (load-v128 sb (+ p (* 2 ss)))) (e v128 (load-v128 sb (+ p (* 3 ss))))
                   (ac0 v128 (v128-unpacklo-i32 a c)) (ac1 v128 (v128-unpackhi-i32 a c))
                   (be0 v128 (v128-unpacklo-i32 b e)) (be1 v128 (v128-unpackhi-i32 b e)))
              (put-v128! db q (v128-unpacklo-i32 ac0 be0))
              (put-v128! db (+ q ds) (v128-unpackhi-i32 ac0 be0))
              (put-v128! db (+ q (* 2 ds)) (v128-unpacklo-i32 ac1 be1))
              (put-v128! db (+ q (* 3 ds)) (v128-unpackhi-i32 ac1 be1)))
            (set! p (+ p 16))
            (set! q (+ q (* 4 ds)))
            (set! j (+ j 4))))
        (set! i (+ i 4)))))
  (return 1))

;; Transpose the scalar path or an incomplete edge tile without touching stride gaps.
(def- layout-tile-scalar ((out (ptr u32 mut)) (d i64) (src (ptr u32)) (s i64)
                           (rows i64) (cols i64) (lds i64) (ldd i64)) -> i64
  (let ((i i64 0))
    (while (< i rows)
      (let ((j i64 0) (p i64 (+ s (* i lds))) (q i64 (+ d i)))
        (while (< j cols)
          (ptr-put-u32! out q (ptr-load-u32 src (+ p j)))
          (set! q (+ q ldd))
          (set! j (+ j 1))))
      (set! i (+ i 1))))
  (return 0))

;; Keep the working set tiled on both arms; vectorize only complete 4x4 blocks.
(def- layout-transpose-matrix ((out (ptr u32 mut)) (base i64) (src (ptr u32))
                                (rows i64) (cols i64) (lds i64) (ldd i64) (simd i64)) -> i64
  (if (or (and (= rows 1) (= ldd 1)) (and (= cols 1) (= lds 1)))
    (return (call-leaf layout-copy out base src base (* rows cols) simd)))
  (let ((i i64 0) (arm i64 0))
    (while (< i rows)
      (let ((j i64 0) (nr i64 (if (< (- rows i) 32) (- rows i) 32)))
        (while (< j cols)
          (let* ((nc i64 (if (< (- cols j) 32) (- cols j) 32))
                 (d i64 (+ base (+ (* j ldd) i))) (s i64 (+ base (+ (* i lds) j)))
                 (vr i64 (bit-and nr -4)) (vc i64 (bit-and nc -4)))
            (if (and (= simd 1) (> vr 0) (> vc 0))
              (progn
                (set! arm (call-leaf layout-tile-wide out d src s vr vc lds ldd))
                (if (< vc nc)
                  (call-leaf layout-tile-scalar out (+ d (* vc ldd)) src (+ s vc) vr (- nc vc) lds ldd))
                (if (< vr nr)
                  (call-leaf layout-tile-scalar out (+ d vr) src (+ s (* vr lds)) (- nr vr) nc lds ldd)))
              (call-leaf layout-tile-scalar out d src s nr nc lds ldd)))
          (set! j (+ j 32))))
      (set! i (+ i 32)))
    (return arm)))

;; Transpose a row-major matrix with independent row strides in words.
(def v128_transpose_2d_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                            (rows i64) (cols i64) (lds i64) (ldd i64) (simd i64)) -> i64
  (let ((sn i64 (call-leaf layout-strided-size rows cols lds))
        (dn i64 (call-leaf layout-strided-size cols rows ldd)))
    (if (or (< sn 0) (< dn 0) (= (call-leaf layout-pair-ok (ptr-addr out) out_len dn (ptr-addr src) src_len sn) 0))
      (return -1))
    (if (= sn 0) (return 0))
    (return (call-leaf layout-transpose-matrix out 0 src rows cols lds ldd simd))))

;; Check the batch product for word and byte overflow, then transpose each batch.
(def- layout-transpose ((out (ptr u32 mut)) (out-len i64) (src (ptr u32)) (src-len i64)
                         (n i64) (c i64) (h i64) (w i64) (forward i64) (simd i64)) -> i64
  (if (or (u> n 1073741824) (u> c 1073741824) (u> h 1073741824) (u> w 1073741824)) (return -1))
  (let* ((hw i64 (* h w)) (nc i64 (* n c)) (size i64 (* nc hw)))
    (if (or (!= (umulh nc hw) 0) (u> size 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out-len size (ptr-addr src) src-len size) 0)) (return -1))
    (if (= size 0) (return 0))
    (if (or (= hw 1) (= c 1)) (return (call-leaf layout-copy out 0 src 0 size simd)))
    (let ((base i64 0) (step i64 (* c hw)) (arm i64 0)
          (rows i64 (if (= forward 1) c hw)) (cols i64 (if (= forward 1) hw c)))
      (while (< base size)
        (set! arm (call-leaf layout-transpose-matrix out base src rows cols cols rows simd))
        (set! base (+ base step)))
      (return arm))))

;; Convert [N,C,H,W] to [N,H,W,C] using exact payload words.
(def v128_nchw_to_nhwc_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64) (simd i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 1 simd)))

;; Convert [N,H,W,C] to [N,C,H,W] using exact payload words.
(def v128_nhwc_to_nchw_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                            (n i64) (c i64) (h i64) (w i64) (simd i64)) -> i64
  (return (call-leaf layout-transpose out out_len src src_len n c h w 0 simd)))

;; Copy only the live columns. Packing also writes zero into every rounded-up column.
(def- layout-panel ((out (ptr u32 mut)) (out-len i64) (src (ptr u32)) (src-len i64)
                     (rows i64) (cols i64) (stride i64) (pack i64) (simd i64)) -> i64
  (let ((strided i64 (call-leaf layout-strided-size rows cols stride)))
    (if (< strided 0) (return -1))
    (let* ((rounded i64 (bit-and (+ cols 3) -4))
           (panel i64 (if (= pack 1) (* rows rounded) (call-leaf layout-strided-size rows cols rounded)))
           (dn i64 (if (= pack 1) panel strided)) (sn i64 (if (= pack 1) strided panel)))
      (if (= (call-leaf layout-pair-ok (ptr-addr out) out-len dn (ptr-addr src) src-len sn) 0) (return -1))
      (if (= sn 0) (return 0))
      (let ((r i64 0) (arm i64 0) (lds i64 (if (= pack 1) stride rounded)) (ldd i64 (if (= pack 1) rounded stride)))
        (while (< r rows)
          (let ((d i64 (* r ldd)))
            (set! arm (call-leaf layout-copy out d src (* r lds) cols simd))
            (if (= pack 1) (call-leaf layout-fill out (+ d cols) (- rounded cols) 0 0)))
          (set! r (+ r 1)))
        (return arm)))))

;; Pack strided rows into contiguous rows rounded up to four words with +0.0 padding.
(def v128_pack_row_panel_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                              (rows i64) (cols i64) (lds i64) (simd i64)) -> i64
  (return (call-leaf layout-panel out out_len src src_len rows cols lds 1 simd)))

;; Unpack only the live columns; the final packed row need not include its padding.
(def v128_unpack_row_panel_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                                (rows i64) (cols i64) (ldd i64) (simd i64)) -> i64
  (return (call-leaf layout-panel out out_len src src_len rows cols ldd 0 simd)))

;; Pad a contiguous matrix on all four edges using exact payload words.
(def v128_pad_2d_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64) (rows i64) (cols i64)
                      (top i64) (bottom i64) (left i64) (right i64) (bits i64) (simd i64)) -> i64
  (if (or (u> rows 1073741824) (u> cols 1073741824) (u> top 1073741824) (u> bottom 1073741824)
          (u> left 1073741824) (u> right 1073741824) (u> bits 0xffffffff)) (return -1))
  (let* ((height i64 (+ rows (+ top bottom))) (width i64 (+ cols (+ left right)))
         (dn i64 (* height width)) (sn i64 (* rows cols)))
    (if (or (u> dn 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out_len dn (ptr-addr src) src_len sn) 0)) (return -1))
    (if (= dn 0) (return 0))
    (if (= sn 0) (return (call-leaf layout-fill out 0 dn bits simd)))
    (let* ((y i64 0) (d i64 (* top width)) (arm i64 (call-leaf layout-fill out 0 d bits simd)))
      (while (< y rows)
        (set! arm (bit-or arm (call-leaf layout-fill out d left bits simd)))
        (set! arm (bit-or arm (call-leaf layout-copy out (+ d left) src (* y cols) cols simd)))
        (set! arm (bit-or arm (call-leaf layout-fill out (+ (+ d left) cols) right bits simd)))
        (set! d (+ d width))
        (set! y (+ y 1)))
      (return (bit-or arm (call-leaf layout-fill out d (* bottom width) bits simd))))))

;; Permute [A,B,C] to [B,A,C], retaining each contiguous C-word group in order.
(def v128_permute_3d_f32 ((out (ptr u32 mut)) (out_len i64) (src (ptr u32)) (src_len i64)
                          (a i64) (b i64) (c i64) (simd i64)) -> i64
  (if (or (u> a 1073741824) (u> b 1073741824) (u> c 1073741824)) (return -1))
  (let* ((ab i64 (* a b)) (n i64 (* ab c)))
    (if (or (!= (umulh ab c) 0) (u> n 0x3fffffffffffffff)
            (= (call-leaf layout-pair-ok (ptr-addr out) out_len n (ptr-addr src) src_len n) 0)) (return -1))
    (if (= n 0) (return 0))
    (if (or (= a 1) (= b 1)) (return (call-leaf layout-copy out 0 src 0 n simd)))
    (if (= c 1) (return (call-leaf layout-transpose-matrix out 0 src a b b a simd)))
    (let ((y i64 0) (d i64 0) (arm i64 0))
      (while (< y b)
        (let ((x i64 0) (s i64 (* y c)))
          (while (< x a)
            (set! arm (call-leaf layout-copy out d src s c simd))
            (set! s (+ s (* b c)))
            (set! d (+ d c))
            (set! x (+ x 1))))
        (set! y (+ y 1)))
      (return arm))))
))

;; Full 64-bit address validation for x86-64 targets, unchanged from the
;; landed definitions.
(def v128-layout-x64-addr ()
  '(
;; Classify unsigned half-open byte ranges, rejecting invalid spans even if the other is empty.
(def v128_layout_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ae u64 (+ a an)) (be u64 (+ b bn)))
    (if (or (and (!= an 0) (or (= a 0) (u< ae a)))
            (and (!= bn 0) (or (= b 0) (u< be b)))) (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< a be) (u< b ae)) 1 0))))

;; Check the full declared span, bounding its word count before scaling it to bytes.
(def- layout-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (if (or (= p 0) (u> cap 0x3fffffffffffffff) (u> need 0x1fffffffffffffff) (u< cap need)) (return 0))
  (return (if (u>= (+ p (shl cap 2)) p) 1 0)))
))

;; Top Byte Ignore address validation for AArch64 targets.
(def v128-layout-a64-addr ()
  '(
;; Untag both bases before any test, because the hardware ignores the top byte.
;; Untagged zero is null even for an empty range, and comparing each length
;; with the room below 2^56 allows an end exactly there while refusing one
;; byte more, without ever forming a wrapping end address.
(def v128_layout_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (let ((ua u64 (bit-and a 0x00ffffffffffffff)) (ub u64 (bit-and b 0x00ffffffffffffff)))
    (if (or (= ua 0) (= ub 0)
            (u> an (- 0x0100000000000000 ua))
            (u> bn (- 0x0100000000000000 ub))) (return -1))
    (return (if (and (!= an 0) (!= bn 0) (u< ua (+ ub bn)) (u< ub (+ ua an))) 1 0))))

;; Untag the declared base before the null test, so a tagged null fails even
;; when the work and the capacity are both empty. The word-count bound keeps
;; cap*4 inside u64, and that byte count may use all the room below 2^56.
(def- layout-span-ok ((p u64) (cap i64) (need i64)) -> i64
  (let ((up u64 (bit-and p 0x00ffffffffffffff)))
    (if (or (= up 0) (u> cap 0x3fffffffffffffff) (u> need 0x1fffffffffffffff) (u< cap need)) (return 0))
    (return (if (u<= (shl cap 2) (- 0x0100000000000000 up)) 1 0))))
))

;; Full x86-64 module: 64-bit address validation, then the shared kernels. In the other order the compiler inlines
;; less, and the object is 112 bytes larger.
(def v128-layout-x64 () (append (v128-layout-x64-addr) (v128-layout-common)))

;; Full AArch64 module: Top Byte Ignore validation, then the same kernels.
(def v128-layout-a64 () (append (v128-layout-a64-addr) (v128-layout-common)))
