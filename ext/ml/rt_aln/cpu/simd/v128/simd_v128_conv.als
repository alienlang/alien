;;; Portable four-lane convolution and inference normalization, in freestanding Typed Alien-S.
;;;
;;; SSE2 on x86-64 and baseline NEON on AArch64, with no storage, imports or OS queries. The ordinary exports
;;; select SIMD where useful. Hosts that read ALIEN_NO_SIMD can pass the result of v128_conv_init to the _mode
;;; exports as the final argument: 0 means scalar, 1 means SIMD. Different callers can select different modes.
;;;
;;; Dimensions (up to 2^30) precede the pointers; all tensors are dense NCHW, and pointers need not be aligned.
;;; Invalid shapes, required NULL pointers, counts above 2^60, wrapping byte ranges or forbidden overlaps return
;;; -1 before writing. Valid empty work returns 0 without accessing memory. Only the norms allow dst == x.
;;;
;;; Convolution uses cross-correlation and starts the sum with bias. Even padding multiplies by the weight, so
;;; 0 * infinity is invalid. Complete interior tiles accumulate in f32 (separate multiply and add); padding,
;;; remainder and scalar calls accumulate in f64 and round once. So the error of a tile grows with
;;; |bias| + sum |weight * x|, not with the result, and a partial sum above the f32 range gives infinity.
;;; Norm statistics and all norm tails use f64. No arithmetic is performed on unused lanes, including values
;;; deinterleaved out of a stride-2 input.

;; ---- Arguments ----

;; Returns 1 if the byte ranges [a, a + an) and [b, b + bn) share a byte, else 0. Addresses and counts are unsigned. A
;; range that runs past the end of the address space counts as overlapping; an empty range overlaps nothing.
(def v128_conv_check_overlap ((a u64) (an u64) (b u64) (bn u64)) -> i64
  (if (or (= an 0) (= bn 0)) (return 0))
  (if (or (u< (+ a (- an 1)) a) (u< (+ b (- bn 1)) b)) (return 1))
  (if (u<= a b) (return (if (u< (- b a) an) 1 0)))
  (return (if (u< (- a b) bn) 1 0)))

;; Both supported 64-bit targets provide the baseline vector instructions used here.
(def v128_conv_has_simd () -> i64
  (return 1))

;; Returns a caller-owned dispatch value; pass 1 to disable SIMD, as for ALIEN_NO_SIMD=1.
(def v128_conv_init ((disabled i64)) -> i64
  (return (if (= disabled 1) 0 (call-leaf v128_conv_has_simd))))

;; Returns 1 if lo <= v <= 2^30.
(def- v1c-in ((v i64) (lo i64)) -> i64
  (return (if (and (>= v lo) (<= v 1073741824)) 1 0)))

;; Product of two element counts, or -1 if either one is negative or the product is above 2^60.
(def- v1c-mul ((a i64) (b i64)) -> i64
  (if (or (< a 0) (< b 0)) (return -1))
  (if (or (= a 0) (= b 0)) (return 0))
  (if (> a (/ 1152921504606846976 b)) (return -1))
  (return (* a b)))

;; Output length of a convolution over w elements with kernel k, stride s, padding p on both sides and dilation d.
;; Returns 0 for an empty input without padding, and -1 for a bad argument or a kernel longer than the padded input.
(def v128_conv_out_len ((w i64) (k i64) (s i64) (p i64) (d i64)) -> i64
  (if (or (= (call-leaf v1c-in w 0) 0) (= (call-leaf v1c-in k 1) 0) (= (call-leaf v1c-in s 1) 0)
        (= (call-leaf v1c-in p 0) 0) (= (call-leaf v1c-in d 1) 0))
    (return -1))
  (let ((room i64 (- (+ w (* p 2)) (+ (* d (- k 1)) 1))))
    (if (= (+ w p) 0) (return 0))
    (if (< room 0) (return -1))
    (return (+ (/ room s) 1))))

;; Returns 1 if n f32 values at address a end within the address space.
(def- v1c-fits ((a i64) (n i64)) -> i64
  (return (if (or (= n 0) (u>= (+ a (- (* n 4) 1)) a)) 1 0)))

;; Returns 1 if dst (dn elements) and a source of sn elements both end within the address space, even when the other one
;; is empty, and are apart. A source at address 0 is absent.
(def- v1c-apart ((d i64) (dn i64) (s i64) (sn i64)) -> i64
  (if (or (= (call-leaf v1c-fits d dn) 0) (= (call-leaf v1c-fits s sn) 0)) (return 0))
  (if (= s 0) (return 1))
  (return (- 1 (call-leaf v128_conv_check_overlap d (* dn 4) s (* sn 4)))))

;; Returns 1 if n elements at d may be written while n elements at s are read: the same range or disjoint ones.
(def- v1c-inplace ((d i64) (s i64) (n i64)) -> i64
  (if (= d s) (return (call-leaf v1c-fits d n)))
  (return (call-leaf v1c-apart d n s n)))

;; Returns 1 if eps is finite and not negative. NaN fails both tests.
(def- v1c-eps ((eps f64)) -> i64
  (return (if (and (= (f64-ge eps 0.0) 1) (= (f64-le eps 1.7976931348623157e308) 1)) 1 0)))

;; Element i of p in f64, or v if p is NULL.
(def- v1c-opt ((p (ptr f32)) (i i64) (v f64)) -> f64
  (if (ptr-null? p) (return v))
  (return (f32->f64 (load-f32 p i))))

;; ---- Convolution ----

;; Writes one output, including each tap on implicit zero padding, in weight order (channel, y, x).
(def- v1c-edge ((dst (ptr f32 mut)) (out i64) (x (ptr f32)) (k (ptr f32)) (xb i64) (kb i64) (h i64) (w i64)
                (ci i64) (kh i64) (kw i64) (y i64) (q i64) (dh i64) (dw i64) (b f32)) -> i64
  (let ((c i64 0) (p i64 kb) (acc f64 (f32->f64 b)))
    (while (< c ci)
      (let ((r i64 0) (iy i64 y))
        (while (< r kh)
          (let ((t0 i64 0) (ix i64 q) (row i64 (+ xb (* iy w))))
            (while (< t0 kw)
              (let ((v f64 0.0))
                (if (and (>= iy 0) (< iy h) (>= ix 0) (< ix w))
                  (set! v (f32->f64 (load-f32 x (+ row ix)))))
                (set! acc (f64+ acc (f64* v (f32->f64 (load-f32 k p))))))
              (set! p (+ p 1))
              (set! ix (+ ix dw))
              (set! t0 (+ t0 1))))
          (set! r (+ r 1))
          (set! iy (+ iy dh))))
      (set! c (+ c 1))
      (set! xb (+ xb (* h w))))
    (put-f32! dst out (f64->f32 acc))
    (return 0)))

;; Four scalar outputs, with full taps in bounds. Flatten the tap walk without dividing at row or channel boundaries.
(def- v1c-out4 ((dst (ptr f32 mut)) (out i64) (x (ptr f32)) (k (ptr f32)) (q i64) (kb i64) (ci i64) (kh i64) (kw i64)
                (plane i64) (dy i64) (dw i64) (sw i64) (b f32)) -> i64
  (let* ((v f64 (f32->f64 b)) (a0 f64 v) (a1 f64 v) (a2 f64 v) (a3 f64 v) (i i64 0) (j i64 0) (p i64 0)
         (total i64 (* (* ci kh) kw)) (s2 i64 (* sw 2)) (s3 i64 (* sw 3))
         (row-skip i64 (- dy (* kw dw))) (plane-skip i64 (- plane (* kh dy))))
    (while (< p total)
      (let ((f f64 (f32->f64 (load-f32 k (+ kb p)))))
        (set! a0 (f64+ a0 (f64* f (f32->f64 (load-f32 x q)))))
        (set! a1 (f64+ a1 (f64* f (f32->f64 (load-f32 x (+ q sw))))))
        (set! a2 (f64+ a2 (f64* f (f32->f64 (load-f32 x (+ q s2))))))
        (set! a3 (f64+ a3 (f64* f (f32->f64 (load-f32 x (+ q s3)))))))
      (set! p (+ p 1))
      (set! i (+ i 1))
      (set! q (+ q dw))
      (if (= i kw)
        (progn
          (set! i 0)
          (set! q (+ q row-skip))
          (set! j (+ j 1))
          (if (= j kh) (progn (set! j 0) (set! q (+ q plane-skip)))))))
    (put-f32! dst out (f64->f32 a0))
    (put-f32! dst (+ out 1) (f64->f32 a1))
    (put-f32! dst (+ out 2) (f64->f32 a2))
    (put-f32! dst (+ out 3) (f64->f32 a3))
    (return 0)))

;; Eight contiguous outputs per iteration, followed by one four-lane block when it fits. All taps are in bounds.
(def- v1c-wide1 ((dst (ptr f32 mut)) (out i64) (x (ptr f32)) (k (ptr f32)) (q i64) (kb i64) (ci i64) (kh i64) (kw i64)
                 (plane i64) (dy i64) (dw i64) (width i64) (b f32)) -> i64
  (let* ((end i64 (+ out width)) (total i64 (* (* ci kh) kw)) (init v128 (v128-splat-f32 b))
         (row-skip i64 (- dy (* kw dw))) (plane-skip i64 (- plane (* kh dy))))
    (while (<= (+ out 4) end)
      (let ((full i64 (if (<= (+ out 8) end) 1 0)) (i i64 0) (j i64 0) (p i64 0) (u i64 q)
            (a0 v128 init) (a1 v128 init))
        (while (< p total)
          (let ((f v128 (v128-splat-f32 (load-f32 k (+ kb p)))))
            (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul (load-v128-f32 x u) f)))
            (if (= full 1) (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul (load-v128-f32 x (+ u 4)) f)))))
          (set! p (+ p 1))
          (set! i (+ i 1))
          (set! u (+ u dw))
          (if (= i kw)
            (progn
              (set! i 0)
              (set! u (+ u row-skip))
              (set! j (+ j 1))
              (if (= j kh) (progn (set! j 0) (set! u (+ u plane-skip)))))))
        (put-v128-f32! dst out a0)
        (if (= full 1) (put-v128-f32! dst (+ out 4) a1))
        (set! out (+ out (if (= full 1) 8 4)))
        (set! q (+ q (if (= full 1) 8 4)))))
    (return 0)))

;; Stride 2: two adjacent loads feed each shuffle [0,2,4,6]. The caller reserves the extra sample before the row end.
(def- v1c-wide2 ((dst (ptr f32 mut)) (out i64) (x (ptr f32)) (k (ptr f32)) (q i64) (kb i64) (ci i64) (kh i64) (kw i64)
                 (plane i64) (dy i64) (dw i64) (width i64) (b f32)) -> i64
  (let* ((end i64 (+ out width)) (total i64 (* (* ci kh) kw)) (init v128 (v128-splat-f32 b))
         (row-skip i64 (- dy (* kw dw))) (plane-skip i64 (- plane (* kh dy))))
    (while (<= (+ out 4) end)
      (let ((full i64 (if (<= (+ out 8) end) 1 0)) (i i64 0) (j i64 0) (p i64 0) (u i64 q)
            (a0 v128 init) (a1 v128 init))
        (while (< p total)
          (let ((f v128 (v128-splat-f32 (load-f32 k (+ kb p))))
                (a v128 (v128-shuffle-f32 (load-v128-f32 x u) (load-v128-f32 x (+ u 4)) 136)))
            (set! a0 (v128-f32x4-add a0 (v128-f32x4-mul a f)))
            (if (= full 1)
              (let ((b1 v128 (v128-shuffle-f32 (load-v128-f32 x (+ u 8)) (load-v128-f32 x (+ u 12)) 136)))
                (set! a1 (v128-f32x4-add a1 (v128-f32x4-mul b1 f))))))
          (set! p (+ p 1))
          (set! i (+ i 1))
          (set! u (+ u dw))
          (if (= i kw)
            (progn
              (set! i 0)
              (set! u (+ u row-skip))
              (set! j (+ j 1))
              (if (= j kh) (progn (set! j 0) (set! u (+ u plane-skip)))))))
        (put-v128-f32! dst out a0)
        (if (= full 1) (put-v128-f32! dst (+ out 4) a1))
        (set! out (+ out (if (= full 1) 8 4)))
        (set! q (+ q (if (= full 1) 16 8)))))
    (return 0)))

;; Subdivide a row into a wholly in-bounds interval and scalar edges. Use wide code only on complete input/output tiles.
(def- v1c-row ((dst (ptr f32 mut)) (out i64) (x (ptr f32)) (k (ptr f32)) (xb i64) (kb i64) (hw i64)
               (ci i64) (kk i64) (y i64) (pw i64) (dil i64) (sw i64) (ow i64) (b f32) (simd i64)) -> i64
  (let* ((h i64 (shr hw 32)) (w i64 (bit-and hw 4294967295)) (kh i64 (shr kk 32)) (kw i64 (bit-and kk 4294967295))
         (dh i64 (shr dil 32)) (dw i64 (bit-and dil 4294967295)) (i i64 0) (q i64 (- 0 pw)) (last i64 (- w (* (- kw 1) dw)))
         (in i64 (if (and (>= y 0) (< (+ y (* (- kh 1) dh)) h)) 1 0))
         (lo i64 (/ (+ pw (- sw 1)) sw)) (remain i64 (- (+ last pw) 1)))
    (if (and (= in 1) (> ci 0) (>= remain 0) (<= lo ow))
      (let* ((hi0 i64 (+ (/ remain sw) 1)) (hi i64 (if (< hi0 ow) hi0 ow))
             (extra i64 (if (and (= sw 2) (= (+ q (* (- hi 1) sw)) (- last 1))) 1 0))
             (count i64 (- (- hi lo) extra)) (vec-n i64 (* (/ count 4) 4)))
        (while (and (< i lo) (< i hi))
          (call-leaf v1c-edge dst (+ out i) x k xb kb h w ci kh kw y q dh dw b)
          (set! i (+ i 1))
          (set! q (+ q sw)))
        (if (and (= simd 1) (<= sw 2) (>= vec-n 4))
          (progn
            (if (= sw 1)
              (call-leaf v1c-wide1 dst (+ out i) x k (+ (+ xb (* y w)) q) kb ci kh kw (* h w) (* dh w) dw vec-n b)
              (call-leaf v1c-wide2 dst (+ out i) x k (+ (+ xb (* y w)) q) kb ci kh kw (* h w) (* dh w) dw vec-n b))
            (set! i (+ i vec-n))
            (set! q (+ q (* vec-n sw)))))
        (while (<= (+ i 4) hi)
          (call-leaf v1c-out4 dst (+ out i) x k (+ (+ xb (* y w)) q) kb ci kh kw (* h w) (* dh w) dw sw b)
          (set! i (+ i 4))
          (set! q (+ q (* 4 sw))))))
    (while (< i ow)
      (call-leaf v1c-edge dst (+ out i) x k xb kb h w ci kh kw y q dh dw b)
      (set! i (+ i 1))
      (set! q (+ q sw)))
    (return 0)))

;; NCHW convolution, weights [co][ci/g][kh][kw], optional bias [co]. Groups = 1 gives dense convolution;
;; g = ci = co gives depthwise. ci and co must each be divisible by g. Pack each pair as (height << 32) | width
;; in an unsigned 64-bit argument, including the pairs for kernel, stride, padding and dilation.
(def v128_conv2d_f32_mode ((n i64) (ci i64) (co i64) (g i64) (hw u64) (kk u64) (stride u64) (pad u64) (dil u64)
                          (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32)) (simd i64)) -> i64
  (let* ((h i64 (shr hw 32)) (w i64 (bit-and hw 4294967295)) (kh i64 (shr kk 32)) (kw i64 (bit-and kk 4294967295))
         (sh i64 (shr stride 32)) (sw i64 (bit-and stride 4294967295)) (ph i64 (shr pad 32))
         (pw i64 (bit-and pad 4294967295)) (dh i64 (shr dil 32)) (dw i64 (bit-and dil 4294967295))
         (oh i64 (call-leaf v128_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v128_conv_out_len w kw sw pw dw)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v1c-in n 0) 0) (= (call-leaf v1c-in ci 0) 0) (= (call-leaf v1c-in co 0) 0)
          (= (call-leaf v1c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (ptr-null? k))
      (return -1))
    (if (or (!= (mod ci g) 0) (!= (mod co g) 0)) (return -1))
    (let* ((cg i64 (/ ci g)) (dn i64 (call-leaf v1c-mul (call-leaf v1c-mul (call-leaf v1c-mul n co) oh) ow))
           (xn i64 (call-leaf v1c-mul (call-leaf v1c-mul (call-leaf v1c-mul n ci) h) w))
           (kn i64 (call-leaf v1c-mul (call-leaf v1c-mul (call-leaf v1c-mul co cg) kh) kw)))
      (if (or (< dn 0) (< xn 0) (< kn 0)) (return -1))
      (if (or (= (call-leaf v1c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)
            (= (call-leaf v1c-apart (ptr-addr dst) dn (ptr-addr k) kn) 0)
            (= (call-leaf v1c-apart (ptr-addr dst) dn (ptr-addr bias) co) 0))
        (return -1))
      (if (= dn 0) (return 0))
      (let ((i i64 0) (out i64 0) (cog i64 (/ co g)))
        (while (< i (* n co))
          (let* ((c i64 (mod i co)) (xb i64 (* (+ (* (/ i co) ci) (* (/ c cog) cg)) (* h w)))
                 (kb i64 (* c (* (* cg kh) kw))) (r i64 0) (y i64 (- 0 ph)) (b f32 0.0))
            (if (not (ptr-null? bias)) (set! b (load-f32 bias c)))
            (while (< r oh)
              (call-leaf v1c-row dst out x k xb kb hw cg kk y pw dil sw ow b simd)
              (set! out (+ out ow))
              (set! y (+ y sh))
              (set! r (+ r 1))))
          (set! i (+ i 1))))
      (return 0))))

;; Baseline SIMD entry for dense or grouped Conv2D.
(def v128_conv2d_f32 ((n i64) (ci i64) (co i64) (g i64) (hw u64) (kk u64) (stride u64) (pad u64) (dil u64)
                     (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (return (call-leaf v128_conv2d_f32_mode n ci co g hw kk stride pad dil dst x k bias 1)))

;; NCL convolution, weights [co][ci/g][kw], optional bias [co].
(def v128_conv1d_f32_mode ((n i64) (ci i64) (co i64) (w i64) (kw i64) (s i64) (p i64) (dil i64) (g i64)
                          (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32)) (simd i64)) -> i64
  (if (or (= (call-leaf v1c-in w 0) 0) (= (call-leaf v1c-in kw 1) 0) (= (call-leaf v1c-in s 1) 0)
        (= (call-leaf v1c-in p 0) 0) (= (call-leaf v1c-in dil 1) 0))
    (return -1))
  (return (call-leaf v128_conv2d_f32_mode n ci co g (+ 4294967296 w) (+ 4294967296 kw) (+ 4294967296 s) p
                     (+ 4294967296 dil) dst x k bias simd)))

;; Baseline SIMD entry for Conv1D, with the same arguments as v512_conv1d_f32.
(def v128_conv1d_f32 ((n i64) (ci i64) (co i64) (w i64) (kw i64) (s i64) (p i64) (dil i64) (g i64)
                     (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (return (call-leaf v128_conv1d_f32_mode n ci co w kw s p dil g dst x k bias 1)))

;; NCHW depthwise Conv2D, weights [c][kh][kw], optional bias [c]. Same ABI as v512_dwconv2d_f32.
;; Use v128_conv2d_f32_mode with ci = co = g = c (g = 1 when c = 0) for an explicit dispatch choice.
(def v128_dwconv2d_f32 ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64)
                       (pw i64) (dh i64) (dw i64) (dst (ptr f32 mut)) (x (ptr f32)) (k (ptr f32)) (bias (ptr f32))) -> i64
  (if (or (= (call-leaf v128_conv_out_len h kh sh ph dh) -1) (= (call-leaf v128_conv_out_len w kw sw pw dw) -1))
    (return -1))
  (return (call-leaf v128_conv2d_f32_mode n c c (if (= c 0) 1 c) (+ (shl h 32) w) (+ (shl kh 32) kw) (+ (shl sh 32) sw)
                     (+ (shl ph 32) pw) (+ (shl dh 32) dw) dst x k bias 1)))

;; ---- im2col ----

;; Copy a padded input row at stride sw. Loads and stores copy bits, including -0 and signaling NaNs.
(def- v1c-col-row ((dst (ptr f32 mut)) (x (ptr f32)) (out i64) (base i64) (w i64) (q i64) (ow i64) (sw i64)
                   (simd i64)) -> i64
  (let ((i i64 0))
    (while (and (< i ow) (< q 0))
      (put-f32! dst (+ out i) 0.0)
      (set! i (+ i 1))
      (set! q (+ q sw)))
    (if (and (= simd 1) (= sw 1))
      (while (and (<= (+ i 4) ow) (<= (+ q 4) w))
        (put-v128-f32! dst (+ out i) (load-v128-f32 x (+ base q)))
        (set! i (+ i 4))
        (set! q (+ q 4))))
    (while (and (< i ow) (< q w))
      (put-f32! dst (+ out i) (load-f32 x (+ base q)))
      (set! i (+ i 1))
      (set! q (+ q sw)))
    (while (< i ow)
      (put-f32! dst (+ out i) 0.0)
      (set! i (+ i 1)))
    (return 0)))

;; Lower NCHW input to [n][c][kh][kw][oh][ow] (tap-major, then spatial), with +0 on padding.
(def v128_im2col_f32_mode ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                          (dh i64) (dw i64) (dst (ptr f32 mut)) (x (ptr f32)) (simd i64)) -> i64
  (let ((oh i64 (call-leaf v128_conv_out_len h kh sh ph dh)) (ow i64 (call-leaf v128_conv_out_len w kw sw pw dw)))
    (if (or (< oh 0) (< ow 0) (= (call-leaf v1c-in n 0) 0) (= (call-leaf v1c-in c 0) 0) (ptr-null? dst) (ptr-null? x))
      (return -1))
    (let* ((taps i64 (call-leaf v1c-mul (call-leaf v1c-mul c kh) kw))
           (dn i64 (call-leaf v1c-mul (call-leaf v1c-mul (call-leaf v1c-mul n taps) oh) ow))
           (xn i64 (call-leaf v1c-mul (call-leaf v1c-mul (call-leaf v1c-mul n c) h) w)))
      (if (or (< dn 0) (< xn 0) (= (call-leaf v1c-apart (ptr-addr dst) dn (ptr-addr x) xn) 0)) (return -1))
      (if (= dn 0) (return 0))
      (let ((i i64 0) (out i64 0))
        (while (< i (* n c))
          (let ((r i64 0) (base i64 (* i (* h w))))
            (while (< r kh)
              (let ((s i64 0))
                (while (< s kw)
                  (let ((y i64 (- (* r dh) ph)) (q i64 (- (* s dw) pw)) (j i64 0))
                    (while (< j oh)
                      (if (and (>= y 0) (< y h))
                        (call-leaf v1c-col-row dst x out (+ base (* y w)) w q ow sw simd)
                        (call-leaf v1c-col-row dst x out 0 0 0 ow sw simd))
                      (set! out (+ out ow))
                      (set! y (+ y sh))
                      (set! j (+ j 1))))
                  (set! s (+ s 1))))
              (set! r (+ r 1))))
          (set! i (+ i 1))))
      (return 0))))

;; Baseline SIMD entry for tap-major lowering.
(def v128_im2col_f32 ((n i64) (c i64) (h i64) (w i64) (kh i64) (kw i64) (sh i64) (sw i64) (ph i64) (pw i64)
                     (dh i64) (dw i64) (dst (ptr f32 mut)) (x (ptr f32))) -> i64
  (return (call-leaf v128_im2col_f32_mode n c h w kh kw sh sw ph pw dh dw dst x 1)))

;; ---- Normalization ----

;; Mean and population variance of m elements from o, in f64.
(def- v1c-stats ((x (ptr f32)) (o i64) (m i64)) -> (values f64 f64)
  (let ((s f64 0.0) (q f64 0.0) (i i64 0) (fm f64 (i64->f64 m)))
    (while (< i m)
      (set! s (f64+ s (f32->f64 (load-f32 x (+ o i)))))
      (set! i (+ i 1)))
    (set! s (f64/ s fm))
    (set! i 0)
    (while (< i m)
      (let ((d f64 (f64- (f32->f64 (load-f32 x (+ o i))) s)))
        (set! q (f64+ q (f64* d d))))
      (set! i (+ i 1)))
    (return (values s (f64/ q fm)))))

;; Apply one channel. Restrict the f32 path to normal scales and to bounds that exclude intermediate overflow,
;; even with separate multiply and add on SSE2. A tile that exceeds the input bound and all subsequent values
;; go through f64. Split the mean to avoid losing its low bits when all inputs have a large common offset.
(def- v1c-channel ((d (ptr f32 mut)) (x (ptr f32)) (o i64) (m i64) (mu f64) (r f64) (g f64) (b f64) (simd i64)) -> i64
  (let ((i i64 0))
    (if (and (= simd 1) (>= m 4) (= (f64-le (f64-abs mu) 1.152921504606847e18) 1)
          (= (f64-le (f64-abs r) 1e100) 1) (= (f64-le (f64-abs g) 1.152921504606847e18) 1)
          (= (f64-le (f64-abs b) 1.152921504606847e18) 1))
      (let* ((a f64 (f64* r g)) (aa f64 (f64-abs a)) (c f32 (f64->f32 mu)) (off f64 (f64- mu (f32->f64 c)))
             (s f64 (f64- b (f64* off a))))
        (if (and (= (f64-le aa 1.152921504606847e18) 1) (= (f64-ge aa 1e-30) 1)
              (= (f64-le (f64-abs s) 1.152921504606847e18) 1) (= (f64-le (f64-abs (f64* off r)) 0.25) 1))
          (let ((vc v128 (v128-splat-f32 c)) (va v128 (v128-splat-f32 (f64->f32 a))) (vb v128 (v128-splat-f32 (f64->f32 s)))
                (lim v128 (v128-splat-i32 0x5d800000)) (ok i64 1))
            (while (and (<= (+ i 4) m) (= ok 1))
              (let* ((j i64 (+ o i)) (u v128 (load-v128-f32 x j))
                     (large v128 (v128-i32x4-gt (v128-i32x4-lshr (v128-i32x4-shl u 1) 1) lim)))
                (if (= (v128-reduce-add-i32 large) 0)
                  (progn
                    (put-v128-f32! d j (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub u vc) va) vb))
                    (set! i (+ i 4)))
                  (set! ok 0))))))))
    (while (< i m)
      (let* ((j i64 (+ o i)) (delta f64 (f64- (f32->f64 (load-f32 x j)) mu)))
        (put-f32! d j (f64->f32 (f64+ (f64* (f64* delta r) g) b))))
      (set! i (+ i 1)))
    (return 0)))

;; GroupNorm over c/g channels of length l, with optional per-channel gamma and beta and finite nonnegative eps.
(def v128_groupnorm_f32_mode ((n i64) (c i64) (l i64) (g i64) (dst (ptr f32 mut)) (x (ptr f32)) (gamma (ptr f32))
                             (beta (ptr f32)) (eps f64) (simd i64)) -> i64
  (if (or (= (call-leaf v1c-in n 0) 0) (= (call-leaf v1c-in c 0) 0) (= (call-leaf v1c-in l 0) 0)
        (= (call-leaf v1c-in g 1) 0) (ptr-null? dst) (ptr-null? x) (= (call-leaf v1c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v1c-mul (call-leaf v1c-mul n c) l)) (d i64 (ptr-addr dst)))
    (if (or (!= (mod c g) 0) (< total 0)) (return -1))
    (if (or (= (call-leaf v1c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v1c-apart d total (ptr-addr gamma) c) 0) (= (call-leaf v1c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (let* ((cg i64 (/ c g)) (m i64 (* cg l)) (i i64 0) (groups i64 (* n g)))
      (while (< i groups)
        (let ((o i64 (* i m)) (j i64 0) (c0 i64 (* (mod i g) cg)))
          (let-mv ((mu f64) (v f64)) (call-leaf v1c-stats x o m)
            (let ((r f64 (f64/ 1.0 (f64-sqrt (f64+ v eps)))))
              (while (< j cg)
                (call-leaf v1c-channel dst x (+ o (* j l)) l mu r (call-leaf v1c-opt gamma (+ c0 j) 1.0)
                           (call-leaf v1c-opt beta (+ c0 j) 0.0) simd)
                (set! j (+ j 1))))))
        (set! i (+ i 1)))
      (return 0))))

;; Baseline SIMD entry for GroupNorm.
(def v128_groupnorm_f32 ((n i64) (c i64) (l i64) (g i64) (dst (ptr f32 mut)) (x (ptr f32)) (gamma (ptr f32))
                        (beta (ptr f32)) (eps f64)) -> i64
  (return (call-leaf v128_groupnorm_f32_mode n c l g dst x gamma beta eps 1)))

;; BatchNorm inference from per-channel mean and variance, with optional gamma and beta. A negative variance plus eps
;; gives NaN; eps itself must be finite and nonnegative.
(def v128_batchnorm_f32_mode ((n i64) (c i64) (l i64) (dst (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (var (ptr f32))
                             (gamma (ptr f32)) (beta (ptr f32)) (eps f64) (simd i64)) -> i64
  (if (or (= (call-leaf v1c-in n 0) 0) (= (call-leaf v1c-in c 0) 0) (= (call-leaf v1c-in l 0) 0) (ptr-null? dst)
        (ptr-null? x) (ptr-null? mean) (ptr-null? var) (= (call-leaf v1c-eps eps) 0))
    (return -1))
  (let ((total i64 (call-leaf v1c-mul (call-leaf v1c-mul n c) l)) (d i64 (ptr-addr dst)) (i i64 0))
    (if (< total 0) (return -1))
    (if (or (= (call-leaf v1c-inplace d (ptr-addr x) total) 0)
          (= (call-leaf v1c-apart d total (ptr-addr mean) c) 0) (= (call-leaf v1c-apart d total (ptr-addr var) c) 0)
          (= (call-leaf v1c-apart d total (ptr-addr gamma) c) 0) (= (call-leaf v1c-apart d total (ptr-addr beta) c) 0))
      (return -1))
    (if (= total 0) (return 0))
    (while (< i (* n c))
      (let* ((j i64 (mod i c)) (r f64 (f64/ 1.0 (f64-sqrt (f64+ (f32->f64 (load-f32 var j)) eps)))))
        (call-leaf v1c-channel dst x (* i l) l (f32->f64 (load-f32 mean j)) r (call-leaf v1c-opt gamma j 1.0)
                   (call-leaf v1c-opt beta j 0.0) simd))
      (set! i (+ i 1)))
    (return 0)))

;; Baseline SIMD entry for BatchNorm inference.
(def v128_batchnorm_f32 ((n i64) (c i64) (l i64) (dst (ptr f32 mut)) (x (ptr f32)) (mean (ptr f32)) (var (ptr f32))
                        (gamma (ptr f32)) (beta (ptr f32)) (eps f64)) -> i64
  (return (call-leaf v128_batchnorm_f32_mode n c l dst x mean var gamma beta eps 1)))
