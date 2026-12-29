;;; ext/ml/rt_aln/cpu/simd/simd_v256_vision.als -- AVX2+FMA3 vision kernels of the Pure-Alien CPU runtime
;;;
;;; Bilinear resize, ViT patchify and unpatchify, and fused ImageNet normalize over planar images.
;;; Freestanding Typed Alien-S: no allocation, no libc, and zero undefined symbols (`nm -u` is empty). The CPU check needs no environ; a C caller passes getenv("ALIEN_NO_AVX2") as off to v256_vision_init.
;;; The independent .als CPUID probe used by the parity suite never reads /proc/cpuinfo and never calls the kernel under test.
;;; Build with
;;;   build/alien --file ext/ml/rt_aln/cpu/simd/simd_v256_vision.als --target x86-64-linux -O2 --allow-fp-simd --verify-ir \
;;;     --out-obj simd_v256_vision.o
;;;
;;; Each kernel runs eight f32 lanes when (cpu-has-avx2-fma) holds and scalar code otherwise, except the u8 to f32
;;; conversion of the normalizer, which is a scalar byte loop on both paths; only the (x - mean) * inv_std scale is
;;; vectorized. ALIEN_NO_AVX2=1 selects the scalar code. The wide resize blends with the same separate multiply
;;; then add as scalar (v256-mul-f32 then v256-add-f32, never a fused multiply-add), so wide and scalar agree bit
;;; for bit at every column and width, including subnormals, with no underflow divergence between a block lane and
;;; a tail lane. The wide scale subtracts first and multiplies second, exactly like scalar, so wide and scalar agree
;;; bit for bit (0 ULP), neither overflows where the other does not. For inputs in [-4, 4] with unit-scale means
;;; and inv_std at most 10, |out - ref| <= 1e-5 * (1 + |ref|). For arbitrary large canceling inputs (8509.13 and
;;; -2836.69, 1000 and -9000, or inv_std = 1e6 near mean) the f32 error grows as O(eps_f32 * (|a| + |b|)) and
;;; O(eps_f32 * |inv_std|). Both resize paths meet the same bound.
;;; Patchify and unpatchify are plain copies, so they are bit-exact, including -0.0 and every NaN payload. The resize workspace is an L1 scratch of seven rows;
;;; only the two resized rows and the index/weight rows are touched per output row, the rest of a large caller
;;; workspace is untouched.
;;;
;;; Calling convention:
;;;   - A buffer is (pointer, length). f32 lengths count elements; the u8 source counts bytes. Images are planar CHW.
;;;   - A kernel checks every argument first, even when there is no work. It returns -1 before any write if a pointer is
;;;     null, a length is negative or too short, a dimension is outside [0, 2^30], a patch, flag or scale is invalid, or
;;;     two buffers overlap where that is not allowed. It returns 0 on success, and for empty work.
;;;   - v256_bilinear_resize_chw_f32 needs a caller workspace of v256_resize_ws_len f32 elements, which no other buffer
;;;     or thread may use during the call. Split channels across threads with one workspace each.

;; ---- Argument checks ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, 0 if they do not or one is empty, and -1 if a
;; range runs past the end of the address space. Addresses and sizes are unsigned.
(def v256_vision_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (!= an 0) (if (u> (- an 1) (bit-not a)) (return -1)))
  (if (!= bn 0) (if (u> (- bn 1) (bit-not b)) (return -1)))
  (if (or (= an 0) (= bn 0)) (return 0))
  (return (if (and (u<= a (+ b (- bn 1))) (u<= b (+ a (- an 1)))) 1 0)))

;; Returns 1 if the kernels take the AVX2+FMA3 path in this process, else 0.
(def v256_vision_active () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Runs the CPUID probe once: off nonzero leaves the cache at 0 (scalar only). Returns the live probe 0 or 1.
(def v256_vision_init ((off i64)) -> i64
  (cpu-features-init! off)
  (return (cpu-probe-avx2-fma)))

;; Returns 1 if the kernels take the AVX2+FMA3 path in this process, else 0.
(def v256_vision_has_avx2 () -> i64
  (return (if (cpu-has-avx2-fma) 1 0)))

;; Returns 1 if x is a safe element count (0 <= x <= 2^60 - 1, so x * 4 cannot wrap), else 0.
(def- viz-len ((x i64)) -> i64
  (return (if (and (>= x 0) (<= x 1152921504606846975)) 1 0)))

;; Returns 1 if two f32 buffers are apart, else 0. Element counts are below 2^60.
(def- viz-apart ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (return (if (= (call-leaf v256_vision_check_overlap a (shl an 2) b (shl bn 2)) 0) 1 0)))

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

;; ---- Bilinear resize ----

;; An output is w0 * a + w1 * b with w0 + w1 = 1. Unlike a + t * (b - a), this keeps two equal infinities. If w1 is 0,
;; b is not used, so an infinity or NaN that has no weight cannot leak in as 0 * inf.
;;
;; Rows are resized across columns first and the last two are kept, so an enlarged image computes each input row once.
;; The workspace holds seven rows of ow elements: the index of a as a u32, w0, w1, the gathered a and b, and the two
;; resized rows. b is the element after a, and bit 31 of the index marks an unused b.

;; Returns the f32 elements of workspace that v256_bilinear_resize_chw_f32 needs for output width ow, or -1 if ow is outside
;; [0, 2^30].
(def v256_resize_ws_len ((ow i64)) -> i64
  (if (= (call-leaf viz-dim ow 0) 0) (return -1))
  (return (* 7 ow)))

;; Pointer to element i of the workspace. A leaf cannot take one pointer both to read and to write, so the caller passes
;; this for the second of two separate rows.
(def- viz-row ((ws (ptr f32 mut)) (i i64)) -> (values (ptr f32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; viz-row for a row of u32.
(def- viz-row-u32 ((ws (ptr f32 mut)) (i i64)) -> (values (ptr u32 mut) i64)
  (return (values (+ (ptr-addr ws) (shl i 2)) i)))

;; Center source position of output i when n elements become m, clamped to [0, n - 1], with pixel centers half a unit
;; from the edge.
(def- viz-coord ((i i64) (n i64) (m i64)) -> f64
  (let* ((x f64 (f64- (f64/ (f64* (f64+ (i64->f64 i) 0.5) (i64->f64 n)) (i64->f64 m)) 0.5))
         (top f64 (i64->f64 (- n 1))))
    (if (= (f64-lt x 0.0) 1) (return 0.0))
    (if (= (f64-gt x top) 1) (return top))
    (return x)))

;; Fills the column indices, where idx is row 0 of the workspace, and the weights.
(def- viz-columns-plan ((iw i64) (ow i64) (idx (ptr u32 mut)) (ws (ptr f32 mut))) -> i64
  (let ((i i64 0))
    (while (< i ow)
      (let* ((x f64 (call-leaf viz-coord i iw ow)) (x0 i64 (f64->i64 x)) (fr f64 (f64- x (i64->f64 x0)))
             (w1 f32 (f64->f32 fr)))
        (put-u32! idx i (if (= (f32-eq w1 0.0) 1) (+ x0 0x80000000) x0))
        (put-f32! ws (+ ow i) (f64->f32 (f64- 1.0 fr)))
        (put-f32! ws (+ (* 2 ow) i) w1))
      (set! i (+ i 1)))
    (return 0)))

;; out = w0 * a + w1 * b over the workspace rows, for n elements at ws + o.
(def- viz-blend-row ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! ws (+ o i) (f32+ (f32* (load-f32 ws (+ n i)) (load-f32 ws (+ (* 3 n) i)))
                                 (f32* (load-f32 ws (+ (* 2 n) i)) (load-f32 ws (+ (* 4 n) i)))))
      (set! i (+ i 1)))
    (return 0)))

;; AVX2 form of viz-blend-row: 8-lane blocks plus a scalar tail, all with separate multiply then add so blocks, tail
;; and scalar agree bit for bit at every column. A fused multiply-add rounds once while separate ops round twice,
;; which would make a pixel depend on whether its column fell in a block or the tail.
(def- viz-blend-row-v256 ((ws (ptr f32 mut)) (n i64) (o i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 ws (+ o i) (v256-add-f32 (v256-mul-f32 (v256-loadu-f32 ws (+ n i)) (v256-loadu-f32 ws (+ (* 3 n) i))) (v256-mul-f32 (v256-loadu-f32 ws (+ (* 2 n) i)) (v256-loadu-f32 ws (+ (* 4 n) i)))))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! ws (+ o i) (f32+ (f32* (load-f32 ws (+ n i)) (load-f32 ws (+ (* 3 n) i))) (f32* (load-f32 ws (+ (* 2 n) i)) (load-f32 ws (+ (* 4 n) i)))))
      (set! i (+ i 1)))
    (return 0)))

;; Gathers a and b for n outputs from the input row at src + r. An unused b reads as -0, which leaves a unchanged.
(def- viz-gather ((src (ptr f32)) (r i64) (idx (ptr u32)) (a (ptr f32 mut)) (b (ptr f32 mut)) (n i64)) -> i64
  (let ((i i64 0) (none f32 (bits->f32 0x80000000)))
    (while (< i n)
      (let ((x i64 (load-u32 idx i)))
        (if (< x 0x80000000)
          (progn
            (put-f32! a i (load-f32 src (+ r x)))
            (put-f32! b i (load-f32 src (+ (+ r x) 1))))
          (progn
            (put-f32! a i (load-f32 src (+ r (- x 0x80000000))))
            (put-f32! b i none))))
      (set! i (+ i 1)))
    (return 0)))

;; Resizes the input row at src + r across columns into ws + o.
(def- viz-resize-row ((src (ptr f32)) (r i64) (ws (ptr f32 mut)) (ow i64) (o i64)) -> i64
  (let-mv ((idx (ptr u32 mut)) (i i64)) (call-leaf viz-row-u32 ws 0)
    (let-mv ((a (ptr f32 mut)) (j i64)) (call-leaf viz-row ws (* 3 ow))
      (let-mv ((b (ptr f32 mut)) (k i64)) (call-leaf viz-row ws (* 4 ow))
        (call-leaf viz-gather src r idx a b ow))))
  (if (and (cpu-has-avx2-fma) (> ow 2))
    (call-leaf viz-blend-row-v256 ws ow o)
    (call-leaf viz-blend-row ws ow o))
  (return 0))

;; dst[o + i] = w0 * in[a + i] + w1 * in[b + i] for n elements. w1 = 0 copies a and does not read b.
(def- viz-blend ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (if (= (f32-eq w1 0.0) 1)
      (while (< i n)
        (put-f32! dst (+ o i) (load-f32 in (+ a i)))
        (set! i (+ i 1)))
      (while (< i n)
        (put-f32! dst (+ o i) (f32+ (f32* w0 (load-f32 in (+ a i))) (f32* w1 (load-f32 in (+ b i)))))
        (set! i (+ i 1))))
    (return 0)))

;; AVX2 form of viz-blend: 8-lane blocks plus a scalar tail, all with separate multiply then add so blocks, tail
;; and scalar agree bit for bit at every column. A fused multiply-add rounds once while separate ops round twice,
;; which would make a pixel depend on whether its column fell in a block or the tail.
;; When w1 is 0 the blocks copy a and the tail copies a, never reading b.
(def- viz-blend-v256 ((in (ptr f32)) (a i64) (b i64) (w0 f32) (w1 f32) (dst (ptr f32 mut)) (o i64) (n i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0))
    (if (= (f32-eq w1 0.0) 1)
      (progn
        (while (<= (+ i 8) n)
          (v256-storeu-f32 dst (+ o i) (v256-loadu-f32 in (+ a i)))
          (set! i (+ i 8)))
        (while (< i n)
          (put-f32! dst (+ o i) (load-f32 in (+ a i)))
          (set! i (+ i 1))))
      (let ((v0 f32x8 (v256-set1-f32 w0)) (v1 f32x8 (v256-set1-f32 w1)))
        (while (<= (+ i 8) n)
          (v256-storeu-f32 dst (+ o i) (v256-add-f32 (v256-mul-f32 v0 (v256-loadu-f32 in (+ a i))) (v256-mul-f32 v1 (v256-loadu-f32 in (+ b i)))))
          (set! i (+ i 8)))
        (while (< i n)
          (put-f32! dst (+ o i) (f32+ (f32* w0 (load-f32 in (+ a i))) (f32* w1 (load-f32 in (+ b i)))))
          (set! i (+ i 1)))))
    (return 0)))

;; Resizes one plane at src + s to dst + d. If the width does not change, columns map to themselves and rows blend
;; straight from src.
(def- viz-resize-plane ((ih i64) (iw i64) (oh i64) (ow i64) (src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64)
                        (ws (ptr f32 mut))) -> i64
  (let ((ra i64 (* 5 ow)) (rb i64 (* 6 ow)) (ya i64 -1) (yb i64 -1) (oy i64 0))
    (while (< oy oh)
      (let* ((y f64 (call-leaf viz-coord oy ih oh)) (y0 i64 (f64->i64 y)) (fr f64 (f64- y (i64->f64 y0)))
             (w1 f32 (f64->f32 fr)) (w0 f32 (f64->f32 (f64- 1.0 fr))) (o i64 (+ d (* oy ow))) (r i64 (+ s (* y0 iw))))
        (if (= iw ow)
          (if (and (cpu-has-avx2-fma) (> ow 2))
            (call-leaf viz-blend-v256 src r (+ r iw) w0 w1 dst o ow)
            (call-leaf viz-blend src r (+ r iw) w0 w1 dst o ow))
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
            (if (and (= (f32-eq w1 0.0) 0) (!= yb (+ y0 1)))
              (progn
                (call-leaf viz-resize-row src (+ r iw) ws ow rb)
                (set! yb (+ y0 1))))
            (if (and (cpu-has-avx2-fma) (> ow 2))
              (call-leaf viz-blend-v256 ws ra rb w0 w1 dst o ow)
              (call-leaf viz-blend ws ra rb w0 w1 dst o ow)))))
      (set! oy (+ oy 1)))
    (return 0)))

;; Resizes c planes of ih x iw to oh x ow with the half-pixel center mapping. An empty input is an error unless the
;; output is empty too. ws needs v256_resize_ws_len elements.
(def v256_bilinear_resize_chw_f32 ((c i64) (ih i64) (iw i64) (oh i64) (ow i64) (src (ptr f32)) (sn i64)
                                   (dst (ptr f32 mut)) (dn i64) (ws (ptr f32 mut)) (wn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (wa i64 (ptr-addr ws))
        (in i64 (call-leaf viz-count c ih iw)) (out i64 (call-leaf viz-count c oh ow))
        (tmp i64 (call-leaf v256_resize_ws_len ow)))
    (if (or (= (call-leaf viz-len sn) 0) (= (call-leaf viz-len dn) 0) (= (call-leaf viz-len wn) 0))
      (return -1))
    (if (or (= sa 0) (= da 0) (= wa 0) (< sn 0) (< dn 0) (= (call-leaf viz-dim c 0) 0) (= (call-leaf viz-dim ih 0) 0)
          (= (call-leaf viz-dim iw 0) 0) (= (call-leaf viz-dim oh 0) 0) (= (call-leaf viz-dim ow 0) 0) (< tmp 0)
          (and (= in 0) (> out 0))
          (< in 0) (< out 0) (< sn in) (< dn out) (< wn tmp) (= (call-leaf viz-apart sa sn da dn) 0)
          (= (call-leaf viz-apart wa wn sa sn) 0) (= (call-leaf viz-apart wa wn da dn) 0))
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

;; Copies n elements from src + s to dst + d, bit for bit.
(def- viz-copy ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! dst (+ d i) (load-f32 src (+ s i)))
      (set! i (+ i 1)))
    (return 0)))

;; AVX2+FMA3 form of viz-copy: 8-lane blocks plus a scalar tail, bit-exact.
(def- viz-copy-v256 ((src (ptr f32)) (s i64) (dst (ptr f32 mut)) (d i64) (n i64)) -> i64
  (attrs avx2-fma)
  (let ((i i64 0))
    (while (<= (+ i 8) n)
      (v256-storeu-f32 dst (+ d i) (v256-loadu-f32 src (+ s i)))
      (set! i (+ i 8)))
    (while (< i n)
      (put-f32! dst (+ d i) (load-f32 src (+ s i)))
      (set! i (+ i 1)))
    (return 0)))

;; Checks a patchify or unpatchify call for a c x h x w image and patch size p. Returns -1 if it is invalid, 0 if there
;; is no work and 1 otherwise.
(def- viz-patch-check ((c i64) (h i64) (w i64) (p i64) (src i64) (sn i64) (dst i64) (dn i64)) -> i64
  (if (or (= (call-leaf viz-len sn) 0) (= (call-leaf viz-len dn) 0)) (return -1))
  (if (or (= src 0) (= dst 0) (< sn 0) (< dn 0) (= (call-leaf viz-dim c 0) 0) (= (call-leaf viz-dim h 0) 0)
        (= (call-leaf viz-dim w 0) 0) (= (call-leaf viz-dim p 1) 0) (!= (mod h p) 0) (!= (mod w p) 0))
    (return -1))
  (let ((n i64 (call-leaf viz-count c h w)))
    (if (or (< n 0) (< sn n) (< dn n) (= (call-leaf viz-apart src sn dst dn) 0)) (return -1))
    (if (or (= c 0) (= h 0) (= w 0)) (return 0))
    (return 1)))

;; Copies c * p * p elements per patch, patch (py, px), channel ch, patch row dy, from img at iimg to patches at ipatch.
;; forward is 1 for patchify and 0 for unpatchify.
(def- viz-patch-row ((forward i64) (c i64) (h i64) (w i64) (p i64) (py i64) (px i64) (ch i64) (dy i64)
                     (src (ptr f32)) (dst (ptr f32 mut))) -> i64
  (let* ((gw i64 (/ w p)) (pi i64 (+ (* py gw) px))
         (iimg i64 (+ (* ch (* h w)) (+ (* (+ (* py p) dy) w) (* px p))))
         (ipatch i64 (+ (* pi (* c (* p p))) (+ (* ch (* p p)) (* dy p))))
         (s i64 (if (= forward 1) iimg ipatch)) (d i64 (if (= forward 1) ipatch iimg)))
    (if (and (cpu-has-avx2-fma) (> p 2))
      (call-leaf viz-copy-v256 src s dst d p)
      (call-leaf viz-copy src s dst d p))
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
(def v256_vit_patchify_chw_f32 ((c i64) (h i64) (w i64) (p i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut))
                                (dn i64)) -> i64
  (let ((r i64 (call-leaf viz-patch-check c h w p (ptr-addr src) sn (ptr-addr dst) dn)))
    (if (< r 1) (return r))
    (return (call-leaf viz-patch-run 1 c h w p src dst))))

;; Inverse of v256_vit_patchify_chw_f32: copies patch rows back into a c x h x w planar image. Buffers must not overlap.
(def v256_vit_unpatchify_chw_f32 ((c i64) (h i64) (w i64) (p i64) (src (ptr f32)) (sn i64) (dst (ptr f32 mut))
                                  (dn i64)) -> i64
  (let ((r i64 (call-leaf viz-patch-check c h w p (ptr-addr src) sn (ptr-addr dst) dn)))
    (if (< r 1) (return r))
    (return (call-leaf viz-patch-run 0 c h w p src dst))))

;; ---- Image normalize ----

;; dst[o + i] = (dst[o + i] - mean) * scale for n elements.
(def- viz-scale ((dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (let ((i i64 o) (e i64 (+ o n)))
    (while (< i e)
      (put-f32! dst i (f32* (f32- (load-f32 dst i) mean) scale))
      (set! i (+ i 1)))
    (return 0)))

;; AVX2+FMA3 form of viz-scale as (x - mean) * scale with a separate subtract then multiply in 8-lane blocks
;; (v256-sub-f32 then v256-mul-f32) plus a scalar tail (f32- then f32*), so it matches the scalar separate sub+mul
;; bit for bit and shares the scalar no-overflow invariant: (x - mean) never exceeds 1 when x is in [0, 1] and mean
;; is finite in the normalizer, so the multiply overflows only where scalar does. In particular pixel 1 with mean
;; f32(-4e-8) and scale FLT_MAX gives FLT_MAX, where x * scale - mean * scale would overflow to Inf. The scalar
;; tail only touches lanes with work, so no inactive lane can raise FE_OVERFLOW, even when scale is FLT_MAX.
(def- viz-scale-v256 ((dst (ptr f32 mut)) (o i64) (n i64) (mean f32) (scale f32)) -> i64
  (attrs avx2-fma)
  (let ((m f32x8 (v256-set1-f32 mean)) (s f32x8 (v256-set1-f32 scale)) (i i64 o) (e i64 (+ o n)))
    (while (<= (+ i 8) e)
      (v256-storeu-f32 dst i (v256-mul-f32 (v256-sub-f32 (v256-loadu-f32 dst i) m) s))
      (set! i (+ i 8)))
    (while (< i e)
      (put-f32! dst i (f32* (f32- (load-f32 dst i) mean) scale))
      (set! i (+ i 1)))
    (return 0)))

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

;; Returns the overlap of byte ranges [a, a + an) and [b, b + bn).
(def- viz-overlap-bytes ((a i64) (an i64) (b i64) (bn i64)) -> i64
  (return (call-leaf v256_vision_check_overlap a an b bn)))

;; Converts u8 [0..255] to f32 and normalizes each channel: dst = (src / 255.0 - mean[ch]) * inv_std[ch]. With
;; interleaved = 1, src is HWC; otherwise it is planar CHW. Dst is planar CHW. Mean and inv_std need c finite elements.
;; Buffers must not overlap.
(def v256_imagenet_norm_u8_to_chw_f32 ((c i64) (h i64) (w i64) (interleaved i64) (src (ptr u8)) (sn i64)
                                        (dst (ptr f32 mut)) (dn i64) (mean (ptr f32)) (mn i64) (inv_std (ptr f32))
                                        (vn i64)) -> i64
  (let ((sa i64 (ptr-addr src)) (da i64 (ptr-addr dst)) (ma i64 (ptr-addr mean)) (va i64 (ptr-addr inv_std))
        (all i64 (call-leaf viz-count c h w)))
    (if (or (= (call-leaf viz-len sn) 0) (= (call-leaf viz-len dn) 0) (= (call-leaf viz-len mn) 0) (= (call-leaf viz-len vn) 0))
      (return -1))
    (if (or (= sa 0) (= da 0) (= ma 0) (= va 0) (< sn 0) (< dn 0) (= (call-leaf viz-dim c 0) 0)
          (= (call-leaf viz-dim h 0) 0) (= (call-leaf viz-dim w 0) 0) (and (!= interleaved 0) (!= interleaved 1))
          (< mn c) (< vn c) (< all 0) (< sn all) (< dn all))
      (return -1))
    (if (or (!= (call-leaf viz-overlap-bytes sa sn da (shl dn 2)) 0)
          (!= (call-leaf viz-overlap-bytes da (shl dn 2) ma (shl mn 2)) 0)
          (!= (call-leaf viz-overlap-bytes da (shl dn 2) va (shl vn 2)) 0)
          (!= (call-leaf viz-overlap-bytes sa sn ma (shl mn 2)) 0)
          (!= (call-leaf viz-overlap-bytes sa sn va (shl vn 2)) 0))
      (return -1))
    (let ((k i64 0))
      (while (< k c)
        (if (or (= (call-leaf viz-finite (load-f32 mean k)) 0) (= (call-leaf viz-finite (load-f32 inv_std k)) 0))
          (return -1))
        (set! k (+ k 1))))
    (if (= all 0) (return 0))
    (call-leaf viz-convert c h w interleaved src dst)
    (let ((p i64 0) (k i64 0) (hw i64 (* h w)))
      (while (< p c)
        (if (cpu-has-avx2-fma)
          (call-leaf viz-scale-v256 dst (* p hw) hw (load-f32 mean k) (load-f32 inv_std k))
          (call-leaf viz-scale dst (* p hw) hw (load-f32 mean k) (load-f32 inv_std k)))
        (set! k (if (= (+ k 1) c) 0 (+ k 1)))
        (set! p (+ p 1)))
      (return 0))))
