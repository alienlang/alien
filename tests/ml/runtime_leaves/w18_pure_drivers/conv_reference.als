;;; Reference convolutions for cpu_pr1_ops.aln, one tap at a time. They add in 32-bit floats: the operands are small
;;; integers, so every order gives the same sum, and a padding zero times an infinite weight gives a NaN.
;;;
;;; The shape g is a row of 64-bit words: 0 batches, 1 input channels, 2 output channels, 3 and 4 input rows and columns,
;;; 5 and 6 filter rows and columns, 7 and 8 strides, 9 and 10 padding, 11 whether each channel has its own filter,
;;; 12 whether there is a bias, 13 and 14 output rows and columns.

;; Word i of the shape.
(def- dim ((g (slice u8)) (i i64)) -> i64 (return (load-u64 g (shl i 3))))

;; Adds the taps of filter channel ci to acc for the window whose top left corner is input pixel (y, x0) of plane at_in.
(def- window ((x (slice f32)) (w (slice f32)) (g (slice u8)) (acc f32) (y i64) (x0 i64) (at_in i64) (at_w i64)) -> f32
  (let ((kh i64 0)
        (kw i64 0)
        (px f32 0.0)
        (sum f32 acc)
        (h i64 (call-leaf dim g 3))
        (width i64 (call-leaf dim g 4))
        (rows i64 (call-leaf dim g 5))
        (cols i64 (call-leaf dim g 6)))
    (while (< kh rows)
      (set! kw 0)
      (while (< kw cols)
        (set! px 0.0)
        (if (and (>= (+ y kh) 0)
              (< (+ y kh) h)
              (>= (+ x0 kw) 0)
              (< (+ x0 kw) width))
          (set! px (load-f32 x (+ at_in (+ (* (+ y kh) width) (+ x0 kw))))))
        (set! sum (f32+ sum (f32* px (load-f32 w (+ at_w (+ (* kh cols) kw))))))
        (set! kw (+ kw 1)))
      (set! kh (+ kh 1)))
    (return sum)))

;; Sum of output pixel (r, c) of channel co in batch b.
(def- pixel ((x (slice f32)) (w (slice f32)) (g (slice u8)) (b i64) (co i64) (r i64) (c i64)) -> f32
  (let ((acc f32 0.0) (ci i64 0) (dw i64 (call-leaf dim g 11)) (cin i64 (call-leaf dim g 1))
        (y i64 (- (* r (call-leaf dim g 7)) (call-leaf dim g 9))) (x0 i64 (- (* c (call-leaf dim g 8)) (call-leaf dim g 10)))
        (plane i64 (* (call-leaf dim g 3) (call-leaf dim g 4))) (taps i64 (* (call-leaf dim g 5) (call-leaf dim g 6))))
    (let ((per i64 (if (= dw 1) 1 cin)))
      (while (< ci per)
        (set! acc
          (call-leaf window x w g acc y x0 (* (+ (* b cin) (if (= dw 1) co ci)) plane) (* (+ (* co per) ci) taps)))
        (set! ci (+ ci 1)))
      (return acc))))

;; Cross-correlation of the padded image x with the filters w, plus the bias.
(def ref_conv ((x (slice f32)) (w (slice f32)) (bias (slice f32)) (want (slice f32 mut)) (g (slice u8))) -> i64
  (let ((b i64 0) (co i64 0) (r i64 0) (c i64 0) (i i64 0) (v f32 0.0))
    (while (< b (call-leaf dim g 0))
      (set! co 0)
      (while (< co (call-leaf dim g 2))
        (set! r 0)
        (while (< r (call-leaf dim g 13))
          (set! c 0)
          (while (< c (call-leaf dim g 14))
            (set! v (call-leaf pixel x w g b co r c))
            (put-f32! want i (f32+ v (if (= (call-leaf dim g 12) 1) (load-f32 bias co) 0.0)))
            (set! i (+ i 1))
            (set! c (+ c 1)))
          (set! r (+ r 1)))
        (set! co (+ co 1)))
      (set! b (+ b 1)))
    (return i)))

;; Adds input pixel p of channel ci in batch b, times each weight, to output channel co. Only real inputs meet a weight.
(def- scatter ((x (slice f32)) (w (slice f32)) (want (slice f32 mut)) (g (slice u8)) (b i64) (ci i64) (co i64) (p i64)) -> i64
  (let ((k i64 0)
        (h i64 (call-leaf dim g 3))
        (width i64 (call-leaf dim g 4))
        (cols i64 (call-leaf dim g 6))
        (oh i64 (call-leaf dim g 13))
        (ow i64 (call-leaf dim g 14))
        (out i64 (call-leaf dim g 2))
        (taps i64 (* (call-leaf dim g 5) (call-leaf dim g 6)))
        (r i64 0)
        (c i64 0)
        (o i64 0))
    (let ((v f32 (load-f32 x (+ (* (+ (* b (call-leaf dim g 1)) ci) (* h width)) p))))
      (while (< k taps)
        (set! r (- (+ (udiv p width) (udiv k cols)) (call-leaf dim g 9)))
        (set! c (- (+ (urem p width) (urem k cols)) (call-leaf dim g 10)))
        (if (and (>= r 0) (< r oh) (>= c 0) (< c ow))
          (progn
            (set! o (+ (* (+ (* (+ (* b out) co) oh) r) ow) c))
            (put-f32! want o (f32+ (load-f32 want o) (f32* v (load-f32 w (+ (* (+ (* ci out) co) taps) k)))))))
        (set! k (+ k 1)))
      (return 0))))

;; Transposed convolution of x with w, plus the bias. want starts as zeros.
(def ref_conv_transposed ((x (slice f32)) (w (slice f32)) (bias (slice f32)) (want (slice f32 mut)) (g (slice u8))) -> i64
  (let ((b i64 0) (ci i64 0) (co i64 0) (p i64 0) (i i64 0) (plane i64 (* (call-leaf dim g 13) (call-leaf dim g 14))))
    (while (< b (call-leaf dim g 0))
      (set! ci 0)
      (while (< ci (call-leaf dim g 1))
        (set! co 0)
        (while (< co (call-leaf dim g 2))
          (set! p 0)
          (while (< p (* (call-leaf dim g 3) (call-leaf dim g 4)))
            (call-leaf scatter x w want g b ci co p)
            (set! p (+ p 1)))
          (set! co (+ co 1)))
        (set! ci (+ ci 1)))
      (set! b (+ b 1)))
    (while (and (= (call-leaf dim g 12) 1) (< i (len want)))
      (put-f32! want i (f32+ (load-f32 want i) (load-f32 bias (urem (udiv i plane) (call-leaf dim g 2)))))
      (set! i (+ i 1)))
    (return 0)))

;; First float of got that differs from want, or -1. Any NaN matches any other.
(def ref_mismatch ((got (slice f32)) (want (slice f32))) -> i64
  (let ((i i64 0) (a f32 0.0) (b f32 0.0))
    (while (< i (len want))
      (set! a (load-f32 got i))
      (set! b (load-f32 want i))
      (if (= (f32-ne b b) 1)
        (if (= (f32-ne a a) 0) (return i))
        (if (= (f32-ne a b) 1) (return i)))
      (set! i (+ i 1)))
    (return -1)))
