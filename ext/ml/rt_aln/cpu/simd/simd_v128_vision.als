;;; Portable four-lane SSE2 / ARMv8 NEON vision kernels in freestanding Typed Alien-S.
;;; No allocation, libc, environment lookup or mutable state. Build with --allow-fp-simd --verify-ir.
;;;
;;; Buffer lengths count f32 elements, except the normalizer source, which counts bytes. Buffers must be non-null
;;; even for empty work. All declared byte ranges must fit in the address space and be disjoint before any read,
;;; write or empty return (only mean and inv_std may alias each other). The caller supplies and owns the storage.
;;; A resize workspace is seven output-width rows; give each concurrent call its own workspace.
;;;
;;; Only complete groups of four use SIMD; the tail executes the same scalar operations on live elements only.
;;; Patch copies and zero-weight resize selections preserve raw bits. Other resize pixels use separate f32
;;; multiply and add, and normalize uses f32 divide, subtract, then multiply. With round-to-nearest and gradual
;;; underflow, finite SIMD and scalar results agree bit for bit. NaN sign/payload after arithmetic is unspecified.
;;; For finite intermediates let u = 2^-24 and q = 2^-149. Against exact half-pixel interpolation, two-axis
;;; resize absolute error is bounded by 8*u*max(abs(taps)) + 8*q. Normalize absolute error against the exact
;;; byte/255 formula is bounded by 8*u*(byte/255 + abs(mean))*abs(scale) + 4*q*(1 + abs(scale)). Near cancellation
;;; there is no uniform relative bound. Active arithmetic can raise FP flags (e.g. sNaN or opposite infinities
;;; in resize, or overflow with extreme finite operands). The kernels neither change nor clear the caller's FP
;;; environment. No exception comes from a discarded tap, padded lane, bitwise copy or rejected NaN parameter.

;; ---- Argument checks ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, 0 if they do not or one is empty, and -1 if a
;; range runs past the end of the address space. Addresses and sizes are unsigned.
(def v128_vision_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (!= an 0) (if (u> (- an 1) (bit-not a)) (return -1)))
  (if (!= bn 0) (if (u> (- bn 1) (bit-not b)) (return -1)))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u<= a (+ b (- bn 1))) (u<= b (+ a (- an 1)))) 1 0)))

;; The host passes nonzero for ALIEN_NO_SIMD=1 and selects the corresponding object/implementation.
;; Like has_simd, init does not set global state. This object supplies baseline SIMD on either target.
(def v128_vision_init ((disable i64)) -> i64
  (return (if (= disable 0) (call-leaf v128_vision_has_simd) 0)))

;; Returns 1 for the SIMD build; the scalar sibling changes only this predicate.
(def v128_vision_has_simd () -> i64
  (return 1))

;; Compatibility with the v512 vision capability query.
(def v128_vision_active () -> i64
  (return (call-leaf v128_vision_has_simd)))

;; Checks the declared range BEFORE scaling an element count to bytes. Work with the last byte so a range
;; ending at UINT64_MAX is valid. Keep the v512 element-count cap, which also bounds signed index arithmetic.
(def- viz-span ((p u64) (n i64) (shift i64)) -> i64
  (if (or (= p 0) (< n 0) (> n 1152921504606846975)) (return 0))
  (if (= n 0) (return 1))
  (let ((room u64 (bit-not p)) (last u64 (- (shl 1 shift) 1)))
    (return (if (and (u>= room last) (u<= (- n 1) (shr (- room last) shift))) 1 0))))

;; Inputs have already passed viz-span; only overlap remains to be checked.
(def- viz-apart ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (return (if (= (call-leaf v128_vision_check_overlap a (shl an 2) b (shl bn 2)) 0) 1 0)))

;; Returns 1 if d is in [lo, 2^30], else 0.
(def- viz-dim ((d i64) (lo i64)) -> i64
  (return (if (and (>= d lo) (<= d 1073741824)) 1 0)))

;; Returns a * b * c if the factors are nonnegative and the product is below 2^60, else -1.
(def- viz-count ((a i64) (b i64) (c i64)) -> i64
  (if (or (< a 0) (< b 0) (< c 0)) (return -1))
  (if (or (= a 0) (= b 0) (= c 0)) (return 0))
  (if (or (!= (umulh a b) 0) (u>= (* a b) 1152921504606846976)) (return -1))
  (let ((ab i64 (* a b)))
    (if (or (!= (umulh ab c) 0) (u>= (* ab c) 1152921504606846976)) (return -1))
    (return (* ab c))))

;; Returns 1 if v is finite, else 0.
(def- viz-finite ((v f32)) -> i64
  (return (if (!= (bit-and (f32->bits v) 2139095040) 2139095040) 1 0)))

;; Copies [start, n) from src + s to dst + d bit for bit, without FP arithmetic.
(def- viz-copy-tail ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64) (start i64)) -> i64
  (let ((i i64 start))
    (while (< i n)
      (put-f32! dst (+ d i) (load-f32 src (+ s i)))
      (set! i (+ i 1)))
    (return 0)))

;; Copies full vectors and finishes with an exact scalar tail.
(def- viz-copy-v128 ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (<= (+ i 4) n)
      (ptr-put-v128! dst (+ d i) (ptr-load-v128 src (+ s i)))
      (set! i (+ i 4)))
    (return (call-leaf viz-copy-tail src s dst d n i))))

;; ---- Bilinear resize ----

;; A blended output is w0 * a + w1 * b. Unlike a + t * (b - a), this keeps two equal infinities.
;; If w1 is zero, select a without doing arithmetic on either tap.
;;
;; Rows are resized across columns first and the last two are kept, so an enlarged image computes each input row once.
;; The workspace holds seven rows of ow elements: the index of a as a u32, w0, w1, the gathered a and b, and the two
;; resized rows. b is the element after a, and bit 31 of the index marks an unused b.

;; Returns the f32 elements of workspace that v128_bilinear_resize_chw_f32 needs for output width ow, or -1 if ow is outside
;; [0, 2^30].
(def v128_resize_ws_len ((ow i64)) -> i64
  (if (= (call-leaf viz-dim ow 0) 0) (return -1))
  (return (* 7 ow)))

;; Pointer to element i of the workspace. A leaf cannot take one pointer both to read and to write, so the caller passes
;; this for the second of two separate rows.
(def- viz-row ((ws (ptr f32 mut)) (i i64)) -> (values (ptr f32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; viz-row for a row of u32.
(def- viz-row-u32 ((ws (ptr f32 mut)) (i i64)) -> (values (ptr u32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; Compute the exact half-pixel numerator over denominator 2*m. Clamping and splitting off the integer
;; part before FP conversion prevents a large coordinate from rounding onto (or away from) an integer tap.
(def- viz-coord-num ((i i64) (n i64) (m i64) (den i64)) -> i64
  (let ((x i64 (- (* (+ (* 2 i) 1) n) m))
        (top i64 (* (- n 1) den)))
    (return
      (cond
        ((< x 0) 0)
        ((> x top) top)
        (t x)))))

;; Fills the column indices, where idx is row 0 of the workspace, and the weights.
(def- viz-columns-plan ((iw i64) (ow i64) (idx (ptr u32 mut)) (ws (ptr f32 mut))) -> i64
  (let ((i i64 0) (den i64 (* 2 ow)))
    (while (< i ow)
      (let* ((x i64 (call-leaf viz-coord-num i iw ow den)) (x0 i64 (/ x den))
             (fr f64 (f64/ (i64->f64 (- x (* x0 den))) (i64->f64 den))) (w1 f32 (f64->f32 fr)))
        (put-u32! idx i (if (= (f32->bits w1) 0) (+ x0 0x80000000) x0))
        (put-f32! ws (+ ow i) (f64->f32 (f64- 1.0 fr)))
        (put-f32! ws (+ (* 2 ow) i) w1))
      (set! i (+ i 1)))
    (return 0)))

;; Blends the gathered rows starting at i; a zero second weight copies the first tap unchanged.
(def- viz-blend-row-tail ((ws (ptr f32 mut)) (n i64) (o i64) (start i64) (end i64)) -> i64
  (let ((i i64 start))
    (while (< i end)
      (let ((w1 f32 (load-f32 ws (+ (* 2 n) i))) (a f32 (load-f32 ws (+ (* 3 n) i))))
        (put-f32! ws (+ o i)
          (if (= (f32->bits w1) 0) a
            (f32+ (f32* (load-f32 ws (+ n i)) a) (f32* w1 (load-f32 ws (+ (* 4 n) i)))))))
      (set! i (+ i 1)))
    (return 0)))

;; Blend full, nondegenerate blocks. Blocks with a zero weight use the exact scalar select, never FP on a dead tap.
(def- viz-blend-row-v128 ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (let ((i i64 0) (zero v128 (v128-splat-i32 0)))
    (while (<= (+ i 4) n)
      (let ((w1 v128 (ptr-load-v128 ws (+ (* 2 n) i))))
        (if (= (v128-reduce-add-i32 (v128-i32x4-eq w1 zero)) 0)
          (ptr-put-v128! ws (+ o i)
            (v128-f32x4-add (v128-f32x4-mul (ptr-load-v128 ws (+ n i)) (ptr-load-v128 ws (+ (* 3 n) i)))
                            (v128-f32x4-mul w1 (ptr-load-v128 ws (+ (* 4 n) i)))))
          (call-leaf viz-blend-row-tail ws n o i (+ i 4))))
      (set! i (+ i 4)))
    (return (call-leaf viz-blend-row-tail ws n o i n))))

;; Gathers a and b for n outputs from the input row at src + r. An unused b is filled with zero without reading the source.
(def- viz-gather ((src (ptr f32)) (r i64) (idx (ptr u32)) (a (ptr f32 mut)) (b (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((x i64 (load-u32 idx i)))
        (if (< x 0x80000000)
          (progn
            (put-f32! a i (load-f32 src (+ r x)))
            (put-f32! b i (load-f32 src (+ (+ r x) 1))))
          (progn
            (put-f32! a i (load-f32 src (+ r (- x 0x80000000))))
            (put-f32! b i 0.0))))
      (set! i (+ i 1)))
    (return 0)))

;; Resizes the input row at src + r across columns into ws + o.
(def- viz-resize-row ((src (ptr f32)) (r i64) (ws (ptr f32 mut)) (ow i64) (o i64)) -> i64
  (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf viz-row-u32 ws 0)
    (let-mv ((a (ptr f32 mut)) (j i64)) (call-leaf viz-row ws (* 3 ow))
      (let-mv ((b (ptr f32 mut)) (k i64)) (call-leaf viz-row ws (* 4 ow))
        (call-leaf viz-gather src r idx a b ow))))
  (if (and (= (call-leaf v128_vision_has_simd) 1) (>= ow 4))
    (call-leaf viz-blend-row-v128 ws ow o)
    (call-leaf viz-blend-row-tail ws ow o 0 ow))
  (return 0))

;; Blends two rows starting at i. The caller only uses this helper for nonzero second weights.
(def- viz-blend-tail ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64)
                      (n i64) (i0 i64)) -> i64
  (let ((i i64 i0))
    (while (< i n)
      (put-f32! dst (+ o i) (f32+ (f32* w0 (load-f32 in (+ a i))) (f32* w1 (load-f32 in (+ b i)))))
      (set! i (+ i 1)))
    (return 0)))

;; Blends complete vertical groups, then uses the same f32 operations in the scalar tail.
(def- viz-blend-v128 ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64)
                      (n i64)) -> i64
  (let ((i i64 0) (v0 v128 (v128-splat-f32 w0)) (v1 v128 (v128-splat-f32 w1)))
    (while (<= (+ i 4) n)
      (ptr-put-v128! dst (+ o i)
        (v128-f32x4-add (v128-f32x4-mul v0 (ptr-load-v128 in (+ a i)))
                        (v128-f32x4-mul v1 (ptr-load-v128 in (+ b i)))))
      (set! i (+ i 4)))
    (return (call-leaf viz-blend-tail in a b w0 w1 dst o n i))))

;; Copies or blends the selected vertical rows. The second row is not read when it has zero weight.
(def- viz-blend ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((wide i64 (if (>= n 4) (call-leaf v128_vision_has_simd) 0)))
    (if (= (f32->bits w1) 0)
      (return (if (= wide 1) (call-leaf viz-copy-v128 in a dst o n) (call-leaf viz-copy-tail in a dst o n 0))))
    (return (if (= wide 1) (call-leaf viz-blend-v128 in a b w0 w1 dst o n)
                          (call-leaf viz-blend-tail in a b w0 w1 dst o n 0)))))

;; Resizes one plane at src + s to dst + d. If the width does not change, columns map to themselves and rows blend
;; straight from src.
(def- viz-resize-plane ((ih i64) (iw i64) (oh i64) (ow i64) (src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64)
                        (ws (ptr f32 mut))) -> i64
  (let ((ra i64 (* 5 ow)) (rb i64 (* 6 ow)) (ya i64 -1) (yb i64 -1) (oy i64 0) (den i64 (* 2 oh)))
    (while (< oy oh)
      (let* ((y i64 (call-leaf viz-coord-num oy ih oh den)) (y0 i64 (/ y den))
             (fr f64 (f64/ (i64->f64 (- y (* y0 den))) (i64->f64 den))) (w1 f32 (f64->f32 fr))
             (w0 f32 (f64->f32 (f64- 1.0 fr))) (o i64 (+ d (* oy ow))) (r i64 (+ s (* y0 iw))))
        (if (= iw ow)
          (call-leaf viz-blend src r (+ r iw) w0 w1 dst o ow)
          (progn
            (if (!= ya y0)
              (let ((q i64 ra) (z i64 ya))
                (set! ra rb)
                (set! ya yb)
                (set! rb q)
                (set! yb z)))
            (if (!= ya y0)
              (progn
                (call-leaf viz-resize-row src r ws ow ra)
                (set! ya y0)))
            (if (and (!= (f32->bits w1) 0) (!= yb (+ y0 1)))
              (progn
                (call-leaf viz-resize-row src (+ r iw) ws ow rb)
                (set! yb (+ y0 1))))
            (call-leaf viz-blend ws ra rb w0 w1 dst o ow))))
      (set! oy (+ oy 1)))
    (return 0)))

;; Resizes c planes of ih x iw to oh x ow with the half-pixel center mapping. An empty input is an error unless the
;; output is empty too. ws needs v128_resize_ws_len elements.
(def v128_bilinear_resize_chw_f32 ((c i64) (ih i64) (iw i64) (oh i64) (ow i64) (src (ptr f32)) (sn i64)
                                   (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (wa i64 (ptr-addr ws))
        (in i64 (call-leaf viz-count c ih iw)) (out i64 (call-leaf viz-count c oh ow))
        (tmp i64 (call-leaf v128_resize_ws_len ow)))
    (if (or (= (call-leaf viz-span sa sn 2) 0) (= (call-leaf viz-span da dn 2) 0) (= (call-leaf viz-span wa wn 2) 0)
            (= (call-leaf viz-dim c 0) 0) (= (call-leaf viz-dim ih 0) 0) (= (call-leaf viz-dim iw 0) 0)
            (= (call-leaf viz-dim oh 0) 0) (< tmp 0) (and (= in 0) (> out 0))
            (< in 0) (< out 0) (< sn in) (< dn out) (< wn tmp))
      (return -1))
    (if (or (= (call-leaf viz-apart sa sn da dn) 0) (= (call-leaf viz-apart wa wn sa sn) 0)
            (= (call-leaf viz-apart wa wn da dn) 0))
      (return -1))
    (if (= out 0) (return 0))
    (let ((p i64 0))
      (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf viz-row-u32 ws 0)
        (call-leaf viz-columns-plan iw ow idx ws))
      (while (< p c)
        (call-leaf viz-resize-plane ih iw oh ow src (* p (* ih iw)) dst (* p (* oh ow)) ws)
        (set! p (+ p 1)))
      (return 0))))

;; ---- Patchify and unpatchify ----

;; Checks a patchify or unpatchify call for a c x h x w image and patch size p. Returns -1 if it is invalid, 0 if there
;; is no work and 1 otherwise.
(def- viz-patch-check ((c i64) (h i64) (w i64) (p i64) (src i64) (sn i64) (dst i64) (dn i64)) -> i64
  (if (or (= (call-leaf viz-span src sn 2) 0) (= (call-leaf viz-span dst dn 2) 0)
          (= (call-leaf viz-dim c 0) 0) (= (call-leaf viz-dim h 0) 0) (= (call-leaf viz-dim w 0) 0)
          (= (call-leaf viz-dim p 1) 0) (!= (mod h p) 0) (!= (mod w p) 0))
    (return -1))
  (let ((n i64 (call-leaf viz-count c h w)))
    (if (or (< n 0) (< sn n) (< dn n) (= (call-leaf viz-apart src sn dst dn) 0)) (return -1))
    (return (if (= n 0) 0 1))))

;; Copies c * p * p elements per patch, patch (py, px), channel ch, patch row dy, from img at iimg to patches at ipatch.
;; forward is 1 for patchify and 0 for unpatchify.
(def- viz-patch-row ((forward i64) (c i64) (h i64) (w i64) (p i64) (py i64) (px i64) (ch i64) (dy i64)
                     (src (ptr f32)) (dst (ptr f32 mut))) -> i64
  (let* ((gw i64 (/ w p)) (pi i64 (+ (* py gw) px))
         (iimg i64 (+ (* ch (* h w)) (+ (* (+ (* py p) dy) w) (* px p))))
         (ipatch i64 (+ (* pi (* c (* p p))) (+ (* ch (* p p)) (* dy p))))
         (s i64 (if (= forward 1) iimg ipatch)) (d i64 (if (= forward 1) ipatch iimg)))
    (if (and (= (call-leaf v128_vision_has_simd) 1) (>= p 4))
      (call-leaf viz-copy-v128 src s dst d p)
      (call-leaf viz-copy-tail src s dst d p 0))
    (return 0)))

;; Runs one direction of the patch copy over every patch, channel and patch row.
(def- viz-patch-run ((forward i64) (c i64) (h i64) (w i64) (p i64) (src (ptr f32)) (dst (ptr f32 mut))) -> i64
  (let ((gh i64 (/ h p)) (gw i64 (/ w p)) (py i64 0))
    (while (< py gh)
      (let ((px i64 0))
        (while (< px gw)
          (let ((ch i64 0))
            (while (< ch c)
              (let ((dy i64 0))
                (while (< dy p)
                  (call-leaf viz-patch-row forward c h w p py px ch dy src dst)
                  (set! dy (+ dy 1))))
              (set! ch (+ ch 1))))
          (set! px (+ px 1))))
      (set! py (+ py 1)))
    (return 0)))

;; Copies a c x h x w planar image into c * p * p rows of (h / p) * (w / p) patches. Patch n = py * (w / p) + px takes
;; channel ch, patch row dy and patch column dx from image element (ch, py * p + dy, px * p + dx). Buffers must not
;; overlap.
(def v128_vit_patchify_chw_f32 ((c i64) (h i64) (w i64) (p i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut))
                                (dn i64)) -> i64
  (let ((r i64 (call-leaf viz-patch-check c h w p (ptr-addr src) sn (ptr-addr dst) dn)))
    (if (< r 1) (return r))
    (return (call-leaf viz-patch-run 1 c h w p src dst))))

;; Inverse of v128_vit_patchify_chw_f32: copies patch rows back into a c x h x w planar image. Buffers must not overlap.
(def v128_vit_unpatchify_chw_f32 ((c i64) (h i64) (w i64) (p i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut))
                                  (dn i64)) -> i64
  (let ((r i64 (call-leaf viz-patch-check c h w p (ptr-addr src) sn (ptr-addr dst) dn)))
    (if (< r 1) (return r))
    (return (call-leaf viz-patch-run 0 c h w p src dst))))

;; ---- Image normalize ----

;; Scales [i0, end) in place. This tail does not evaluate any inactive lanes.
(def- viz-scale-tail ((dst (ptr f32 mut)) (i0 i64) (end i64) (mean f32) (scale f32)) -> i64
  (let ((i i64 i0))
    (while (< i end)
      (put-f32! dst i (f32* (f32- (load-f32 dst i) mean) scale))
      (set! i (+ i 1)))
    (return 0)))

;; Subtract before multiplying, exactly like the scalar tail. Reassociating would change rounding and overflow.
(def- viz-scale-v128 ((dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (let ((m v128 (v128-splat-f32 mean)) (s v128 (v128-splat-f32 scale)) (i i64 o) (e i64 (+ o n)))
    (while (<= (+ i 4) e)
      (ptr-put-v128! dst i (v128-f32x4-mul (v128-f32x4-sub (ptr-load-v128 dst i) m) s))
      (set! i (+ i 4)))
    (return (call-leaf viz-scale-tail dst i e mean scale))))

;; Converts c * h * w bytes from src into c * h * w f32 in dst, leaving byte b / 255.0 at its CHW position. With
;; interleaved = 1, src is HWC and each byte sits at ((y * w + x) * c + ch).
(def- viz-convert ((c i64) (h i64) (w i64) (interleaved i64) (src (ptr u8)) (dst (ptr f32 mut))) -> i64
  (let ((ch i64 0))
    (while (< ch c)
      (let ((y i64 0))
        (while (< y h)
          (let ((x i64 0))
            (while (< x w)
              (let* ((plane i64 (+ (* ch (* h w)) (+ (* y w) x)))
                     (byte i64 (if (= interleaved 1)
                                   (ptr-load-u8 src (+ (* (+ (* y w) x) c) ch))
                                   (ptr-load-u8 src plane))))
                (put-f32! dst plane (f32/ (i64->f32 byte) 255.0)))
              (set! x (+ x 1))))
          (set! y (+ y 1))))
      (set! ch (+ ch 1)))
    (return 0)))

;; Converts u8 [0..255] to f32 and normalizes each channel: dst = (src / 255.0 - mean[ch]) * inv_std[ch]. With
;; interleaved = 1, src is HWC; otherwise it is planar CHW. Dst is planar CHW. Mean and inv_std need c finite elements
;; and may overlap one another, but must be disjoint from both image buffers.
(def v128_imagenet_norm_u8_to_chw_f32 ((c i64) (h i64) (w i64) (interleaved i64) (src (ptr u8)) (sn i64)
                                        (dst (ptr f32 mut)) (dn i64) (mean (ptr f32)) (mn i64) (inv_std (ptr f32))
                                        (vn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (ma i64 (ptr-addr mean)) (va i64 (ptr-addr inv_std))
        (all i64 (call-leaf viz-count c h w)))
    (if (or (= (call-leaf viz-span sa sn 0) 0) (= (call-leaf viz-span da dn 2) 0)
            (= (call-leaf viz-span ma mn 2) 0) (= (call-leaf viz-span va vn 2) 0)
            (= (call-leaf viz-dim c 0) 0) (= (call-leaf viz-dim h 0) 0) (= (call-leaf viz-dim w 0) 0)
            (and (!= interleaved 0) (!= interleaved 1)) (< mn c) (< vn c) (< all 0) (< sn all) (< dn all))
      (return -1))
    (if (or (!= (call-leaf v128_vision_check_overlap sa sn da (shl dn 2)) 0)
            (!= (call-leaf v128_vision_check_overlap sa sn ma (shl mn 2)) 0)
            (!= (call-leaf v128_vision_check_overlap sa sn va (shl vn 2)) 0)
            (= (call-leaf viz-apart da dn ma mn) 0) (= (call-leaf viz-apart da dn va vn) 0))
      (return -1))
    (let ((k i64 0))
      (while (< k c)
        (if (or (= (call-leaf viz-finite (load-f32 mean k)) 0) (= (call-leaf viz-finite (load-f32 inv_std k)) 0))
          (return -1))
        (set! k (+ k 1))))
    (if (= all 0) (return 0))
    (call-leaf viz-convert c h w interleaved src dst)
    (let* ((p i64 0) (hw i64 (* h w)) (wide i64 (if (>= hw 4) (call-leaf v128_vision_has_simd) 0)))
      (while (< p c)
        (if (= wide 1)
          (call-leaf viz-scale-v128 dst (* p hw) hw (load-f32 mean p) (load-f32 inv_std p))
          (call-leaf viz-scale-tail dst (* p hw) (* (+ p 1) hw) (load-f32 mean p) (load-f32 inv_std p)))
        (set! p (+ p 1)))
      (return 0))))
