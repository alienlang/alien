;;; tests/ml/recsys_perf/dcn_dlrm/w31_pure_drivers/dcn_reference.als
;;; Numeric side of the wide DCN driver: BF16 and binary16 conversions, the random inputs, and double-precision references for
;;; each kernel with element-wise error counts. Arrays are caller-owned blocks passed by address; "half" selects binary16 (1) or
;;; BF16 (0), and counts are elements. Sums of squared errors go to a caller-owned f64 array, so tolerances stay in the driver.
;;;
;;; Build: --alien-s --allow-fp-simd --verify-ir.

;; Typed views of an address.
(def- h16 ((p i64)) -> (values (ptr u16 mut) i64) (return (values p 0)))
(def- s32 ((p i64)) -> (values (ptr f32 mut) i64) (return (values p 0)))
(def- d64 ((p i64)) -> (values (ptr f64 mut) i64) (return (values p 0)))
(def- w64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))

;; f32 to BF16, rounding to nearest with ties to even.
(def- to-bf16 ((x f32)) -> i64
  (let ((u i64 (bit-and (f32->bits x) 0xffffffff)))
    (return (bit-and (shr (bit-and (+ u (+ 0x7fff (bit-and (shr u 16) 1))) 0xffffffff) 16) 0xffff))))

;; f32 to binary16 for the inputs used here: underflow becomes a signed zero and overflow infinity.
(def- to-half ((x f32)) -> i64
  (let* ((u i64 (bit-and (f32->bits x) 0xffffffff)) (s i64 (bit-and (shr u 16) 0x8000)) (e i64 (- (bit-and (shr u 23) 0xff) 112))
         (m i64 (bit-and u 0x7fffff)))
    (if (<= e 0) (return s))
    (if (>= e 31) (return (bit-or s 0x7c00)))
    (return (bit-or s (bit-or (shl e 10) (shr (+ m (+ 0xfff (bit-and (shr m 13) 1))) 13))))))

;; binary16 to f32; subnormals read as signed zeros.
(def- from-half ((h i64)) -> f32
  (let* ((s i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 0x1f)) (m i64 (bit-and h 0x3ff)))
    (return (bits->f32 (if (= e 0) s (bit-or s (bit-or (shl (+ e 112) 23) (shl m 13))))))))

;; Encodes and decodes one element.
(def- enc ((x f32) (half i64)) -> i64
  (if (= half 1) (return (call-leaf to-half x)))
  (return (call-leaf to-bf16 x)))
(def- dec ((h i64) (half i64)) -> f32
  (if (= half 1) (return (call-leaf from-half h)))
  (return (bits->f32 (shl h 16))))

;; Next value of the 64-bit linear congruential generator at state, uniform in [-scale, scale).
(def- draw ((state i64) (scale f32)) -> f32
  (let-mv ((st (ptr u64 mut)) (z i64)) (call-leaf w64 state)
    (let ((x i64 (+ (* (ptr-load-u64 st z) 6364136223846793005) 1442695040888963407)))
      (ptr-put-u64! st z x)
      (return (f32* (f64->f32 (f64- (f64* (f64* (i64->f64 (shr x 11)) (bits->f64 0x3ca0000000000000)) 2.0) 1.0)) scale)))))

;; Fills dst with n random elements.
(def dcn_fill ((dst i64) (n i64) (state i64) (scale f32) (half i64)) -> i64
  (let-mv ((d (ptr u16 mut)) (z i64)) (call-leaf h16 dst)
    (let ((i i64 z))
      (while (< i n)
        (ptr-put-u16! d i (call-leaf enc (call-leaf draw state scale) half))
        (set! i (+ i 1)))
      (return 0))))

;; Fills a and b with n random elements each, drawing one for a and one for b in turn.
(def dcn_fill_pair ((a i64) (b i64) (n i64) (state i64) (scale f32) (half i64)) -> i64
  (let-mv ((da (ptr u16 mut)) (z i64)) (call-leaf h16 a)
    (let-mv ((db (ptr u16 mut)) (y i64)) (call-leaf h16 b)
      (let ((i i64 z))
        (while (< i n)
          (ptr-put-u16! da i (call-leaf enc (call-leaf draw state scale) half))
          (ptr-put-u16! db i (call-leaf enc (call-leaf draw state scale) half))
          (set! i (+ i 1)))
        (return y)))))

;; Fills f with n random f32 values, and h with their encodings unless it is 0.
(def dcn_fill_f32 ((f i64) (h i64) (n i64) (state i64) (scale f32) (half i64)) -> i64
  (let-mv ((df (ptr f32 mut)) (z i64)) (call-leaf s32 f)
    (let-mv ((dh (ptr u16 mut)) (y i64)) (call-leaf h16 h)
      (let ((i i64 z))
        (while (< i n)
          (let ((v f32 (call-leaf draw state scale)))
            (ptr-put-f32! df i v)
            (if (!= h 0) (ptr-put-u16! dh i (call-leaf enc v half))))
          (set! i (+ i 1)))
        (return y)))))

;; Decodes n elements of src into dst.
(def dcn_decode ((dst i64) (src i64) (n i64) (half i64)) -> i64
  (let-mv ((d (ptr f32 mut)) (z i64)) (call-leaf s32 dst)
    (let-mv ((s (ptr u16 mut)) (y i64)) (call-leaf h16 src)
      (let ((i i64 z))
        (while (< i n)
          (ptr-put-f32! d i (call-leaf dec (ptr-load-u16 s i) half))
          (set! i (+ i 1)))
        (return y)))))

;; Fills n halfwords or floats with one value.
(def dcn_set_u16 ((p i64) (n i64) (v i64)) -> i64
  (let-mv ((d (ptr u16 mut)) (z i64)) (call-leaf h16 p)
    (let ((i i64 z)) (while (< i n) (ptr-put-u16! d i (bit-and v 0xffff)) (set! i (+ i 1))) (return 0))))
(def dcn_set_f32 ((p i64) (n i64) (v f32)) -> i64
  (let-mv ((d (ptr f32 mut)) (z i64)) (call-leaf s32 p)
    (let ((i i64 z)) (while (< i n) (ptr-put-f32! d i v) (set! i (+ i 1))) (return 0))))

;; Counts elements of [0, n) that differ from v; a NaN always differs.
(def dcn_differ_u16 ((p i64) (n i64) (v i64)) -> i64
  (let-mv ((d (ptr u16 mut)) (z i64)) (call-leaf h16 p)
    (let ((i i64 z) (bad i64 0))
      (while (< i n) (if (!= (ptr-load-u16 d i) v) (set! bad (+ bad 1))) (set! i (+ i 1)))
      (return bad))))
(def dcn_differ_f32 ((p i64) (n i64) (v f32)) -> i64
  (let-mv ((d (ptr f32 mut)) (z i64)) (call-leaf s32 p)
    (let ((i i64 z) (bad i64 0))
      (while (< i n) (if (= (f32-eq (ptr-load-f32 d i) v) 0) (set! bad (+ bad 1))) (set! i (+ i 1)))
      (return bad))))

;; Writes a sawtooth ((i - from) mod period - half-period) * scale into [from, from + n) of total floats, and 3.25 around it.
(def dcn_fill_wave ((p i64) (total i64) (from i64) (n i64) (period i64) (mid i64) (scale f32)) -> i64
  (let-mv ((d (ptr f32 mut)) (z i64)) (call-leaf s32 p)
    (let ((i i64 z))
      (while (< i total)
        (if (and (>= i from) (< i (+ from n)))
          (ptr-put-f32! d i (f32* (i64->f32 (- (urem (- i from) (if (<= period 0) 1 period)) mid)) scale))
          (ptr-put-f32! d i 3.25))
        (set! i (+ i 1)))
      (return 0))))

;; Row r of a times column c of b in double precision. b holds one row of k per column when nk is 1, else k rows of n.
(def- dot ((a i64) (b i64) (r i64) (c i64) (n i64) (k i64) (half i64) (nk i64)) -> f64
  (let-mv ((pa (ptr u16 mut)) (z i64)) (call-leaf h16 a)
    (let-mv ((pb (ptr u16 mut)) (y i64)) (call-leaf h16 b)
      (let ((acc f64 0.0) (i i64 z) (row i64 (* r k)))
        (while (< i k)
          (set! acc (f64+ acc (f64* (f32->f64 (call-leaf dec (ptr-load-u16 pa (+ row i)) half))
                                    (f32->f64 (call-leaf dec (ptr-load-u16 pb (if (= nk 1) (+ (* c k) i) (+ (+ (* i n) c) y))) half)))))
          (set! i (+ i 1)))
        (return acc)))))

;; Element i of a 16-bit array as a double.
(def- elt ((p i64) (i i64) (half i64)) -> f64
  (let-mv ((d (ptr u16 mut)) (z i64)) (call-leaf h16 p) (return (f32->f64 (call-leaf dec (ptr-load-u16 d (+ i z)) half)))))

;; Element i of an f32 array as a double.
(def- elt32 ((p i64) (i i64)) -> f64
  (let-mv ((d (ptr f32 mut)) (z i64)) (call-leaf s32 p) (return (f32->f64 (ptr-load-f32 d (+ i z))))))

;; Adds v to element i of a double array.
(def- add-to ((p i64) (i i64) (v f64)) -> i64
  (let-mv ((d (ptr f64 mut)) (z i64)) (call-leaf d64 p) (ptr-put-f64! d i (f64+ (ptr-load-f64 d i) v)) (return z)))

;; Adds the squared error and squared reference to sums[at] and sums[at + 1]; returns 1 when got misses ref by more than the
;; element tolerance atol + rtol * |ref|.
(def- score ((sums i64) (at-i i64) (got f64) (ref f64) (atol f64) (rtol f64)) -> i64
  (let ((d f64 (f64-abs (f64- got ref))))
    (call-leaf add-to sums at-i (f64* d d))
    (call-leaf add-to sums (+ at-i 1) (f64* ref ref))
    (return (if (= (f64-gt d (f64+ atol (f64* rtol (f64-abs ref)))) 1) 1 0))))

;; Element tolerances of the forward and gradient kernels.
(def- atol-of ((half i64)) -> f64 (if (= half 1) (return 0.008)) (return 0.035))
(def- rtol-of ((half i64)) -> f64 (if (= half 1) (return 0.01)) (return 0.03))

;; Forward kernel: out = x0 * (a b + bias) + res, and yb = a b + bias when yb is not 0. Returns the elements out of tolerance;
;; sums receives the squared errors and references of out (0, 1) and yb (2, 3).
(def dcn_check_forward ((a i64) (b i64) (bias i64) (x0 i64) (res i64) (out i64) (yb i64) (m i64) (n i64) (k i64) (half i64) (nk i64)
                        (bias16 i64) (sums i64)) -> i64
  (let ((r i64 0) (bad i64 0))
    (while (< r m)
      (let ((c i64 0))
        (while (< c n)
          (let* ((bi f64 0.0) (at-i i64 (+ (* r n) c)))
            (if (= bias16 1) (set! bi (call-leaf elt bias c half)) (set! bi (call-leaf elt32 bias c)))
            (let* ((y f64 (f64+ (call-leaf dot a b r c n k half nk) bi))
                   (ref f64 (f64+ (f64* (call-leaf elt x0 at-i half) y) (call-leaf elt res at-i half))))
              (set! bad (+ bad (call-leaf score sums 0 (call-leaf elt out at-i half) ref (call-leaf atol-of half) (call-leaf rtol-of half))))
              (if (!= yb 0)
                (set! bad (+ bad (call-leaf score sums 2 (call-leaf elt yb at-i half) y (call-leaf atol-of half) (call-leaf rtol-of half)))))))
          (set! c (+ c 1))))
      (set! r (+ r 1)))
    (return bad)))

;; Gradient kernel: gp = a b + res and dy = gp * x0. dbref starts as the incoming bias gradient and gains the column sums of dy.
;; Returns the elements of dy, and of gp when it is not 0, out of tolerance; sums receives dy (0, 1) and gp (2, 3).
(def dcn_check_backward ((a i64) (b i64) (res i64) (x0 i64) (dy i64) (gp i64) (dbref i64) (m i64) (n i64) (k i64) (half i64) (nk i64)
                         (sums i64)) -> i64
  (let ((r i64 0) (bad i64 0))
    (while (< r m)
      (let ((c i64 0))
        (while (< c n)
          (let* ((at-i i64 (+ (* r n) c)) (g f64 (f64+ (call-leaf dot a b r c n k half nk) (call-leaf elt res at-i half)))
                 (d f64 (f64* g (call-leaf elt x0 at-i half))))
            (call-leaf add-to dbref c d)
            (set! bad (+ bad (call-leaf score sums 0 (call-leaf elt dy at-i half) d (call-leaf atol-of half) (call-leaf rtol-of half))))
            (if (!= gp 0)
              (set! bad (+ bad (call-leaf score sums 2 (call-leaf elt gp at-i half) g (call-leaf atol-of half) (call-leaf rtol-of half))))))
          (set! c (+ c 1))))
      (set! r (+ r 1)))
    (return bad)))

;; Bias gradient: compares n floats with dbref; returns those out of tolerance, with squared errors and references in sums (4, 5).
(def dcn_check_bias_grad ((got i64) (dbref i64) (n i64) (half i64) (sums i64)) -> i64
  (let-mv ((ref (ptr f64 mut)) (z i64)) (call-leaf d64 dbref)
    (let ((c i64 z) (bad i64 0) (atol f64 0.25) (rtol f64 0.035))
      (if (= half 1) (progn (set! atol 0.05) (set! rtol 0.015)))
      (while (< c n)
        (set! bad (+ bad (call-leaf score sums 4 (call-leaf elt32 got c) (ptr-load-f64 ref c) atol rtol)))
        (set! c (+ c 1)))
      (return bad))))

;; Weight gradient: got = fa^T fb over k rows, checked at every mstep-th row and nstep-th column; sums receives (0, 1).
(def dcn_check_weight_grad ((fa i64) (fb i64) (got i64) (m i64) (n i64) (k i64) (mstep i64) (nstep i64) (half i64) (sums i64)) -> i64
  (let-mv ((pa (ptr f32 mut)) (z i64)) (call-leaf s32 fa)
    (let-mv ((pb (ptr f32 mut)) (y i64)) (call-leaf s32 fb)
      (let ((r i64 z))
        (while (< r m)
          (let ((c i64 y))
            (while (< c n)
              (let ((acc f64 0.0) (i i64 0))
                (while (< i k)
                  (set! acc (f64+ acc (f64* (f32->f64 (ptr-load-f32 pa (+ (* i m) r))) (f32->f64 (ptr-load-f32 pb (+ (* i n) c))))))
                  (set! i (+ i 1)))
                (let ((d f64 (f64- (call-leaf elt got (+ (* r n) c) half) acc)))
                  (call-leaf add-to sums 0 (f64* d d))
                  (call-leaf add-to sums 1 (f64* acc acc))))
              (set! c (+ c nstep))))
          (set! r (+ r mstep)))
        (return 0)))))

;; Forward f32 kernel over arrays that start at their first element. Returns 1 + the index of the first element whose error is
;; not at most 1e-4 (1 + |ref|), or 0.
(def dcn_check_f32 ((a i64) (b i64) (bias i64) (x0 i64) (res i64) (out i64) (m i64) (n i64) (k i64)) -> i64
  (let-mv ((pa (ptr f32 mut)) (z i64)) (call-leaf s32 a)
    (let-mv ((pb (ptr f32 mut)) (y i64)) (call-leaf s32 b)
      (let ((r i64 z))
        (while (< r m)
          (let ((c i64 y))
            (while (< c n)
              (let ((acc f64 0.0) (i i64 0) (at-i i64 (+ (* r n) c)))
                (while (< i k)
                  (set! acc (f64+ acc (f64* (f32->f64 (ptr-load-f32 pa (+ (* r k) i))) (f32->f64 (ptr-load-f32 pb (+ (* c k) i))))))
                  (set! i (+ i 1)))
                (let ((ref f64 (f64+ (f64* (call-leaf elt32 x0 at-i) (f64+ acc (call-leaf elt32 bias c))) (call-leaf elt32 res at-i))))
                  (if (= (f64-le (f64-abs (f64- (call-leaf elt32 out at-i) ref)) (f64* 0.0001 (f64+ 1.0 (f64-abs ref)))) 0)
                    (return (+ at-i 1)))))
              (set! c (+ c 1))))
          (set! r (+ r 1)))
        (return 0)))))
