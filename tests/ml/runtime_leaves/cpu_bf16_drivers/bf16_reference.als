;;; Reference BF16 conversions, tile layouts and attention tiles for bf16_cases.aln, one element at a time and written from
;;; the definitions. Every float operation rounds once to F32, and nothing is fused.
;;;
;;; A tile keeps 32 elements in each row or panel. Lengths of slices are bytes, and strides are elements.

;; Rounds F32 bits to BF16 to the nearest even value. It compares the half that goes away with the middle. A NaN becomes
;; quiet.
(def bf16_ref_round ((u i64)) -> i64
  (let ((hi i64 (bit-and (shr u 16) 0xffff)) (lo i64 (bit-and u 0xffff)))
    (if (and (= (bit-and u 0x7f800000) 0x7f800000) (!= (bit-and u 0x007fffff) 0)) (return (bit-or hi 0x40)))
    (if (or (> lo 0x8000) (and (= lo 0x8000) (= (bit-and hi 1) 1))) (return (bit-and (+ hi 1) 0xffff)))
    (return hi)))

;; Element i of the F32 array src, rounded.
(def- narrow-at ((src (slice u8)) (i i64)) -> i64 (return (call-leaf bf16_ref_round (load-u32 src (shl i 2)))))

;; Element i of the BF16 array h as a float.
(def- widen-at ((h (slice u8)) (i i64)) -> f32 (return (bits->f32 (shl (load-u16 h (shl i 1)) 16))))

;; Element i of the F32 array p.
(def- f32-at ((p (slice u8)) (i i64)) -> f32 (return (bits->f32 (load-u32 p (shl i 2)))))

;; The 1,024 floats whose upper halves start at base and whose lower half is lo, with their rounded values.
(def bf16_ref_rounding ((src (slice u8 mut)) (want (slice u8 mut)) (base i64) (lo i64)) -> i64
  (let ((i i64 0) (u i64 0))
    (while (< i 1024)
      (set! u (bit-or (shl (+ base i) 16) lo))
      (put-u32! src (shl i 2) u)
      (put-u16! want (shl i 1) (call-leaf bf16_ref_round u))
      (set! i (+ i 1)))
    (return 0)))

;; Floats and halves of many different bits for the layout checks.
(def bf16_ref_layout_inputs ((src (slice u8 mut)) (a (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (<= (+ (shl i 1) 2) (len a))
      (put-u32! src (shl i 2) (bit-and (* i 0x9e3779b9) 0xffffffff))
      (put-u16! a (shl i 1) (bit-and (+ (* i 7919) 1) 0xffff))
      (set! i (+ i 1)))
    (return 0)))

;; Halves of mixed signs and exponents, so that a sum in another order or a wider type shows.
(def bf16_ref_attention_inputs ((a (slice u8 mut)) (b (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (<= (+ (shl i 1) 2) (len a))
      (put-u16! a (shl i 1) (bit-or 0x3800 (bit-and (shr (* (+ i 1) 2654435761) 16) 0x87ff)))
      (put-u16! b (shl i 1) (bit-or 0x3800 (bit-and (shr (* (+ i 5) 2246822519) 16) 0x87ff)))
      (set! i (+ i 1)))
    (return 0)))

;; n columns of the m rows of a, each 32 elements apart, as rows of 32 with zeros behind row m.
(def bf16_ref_transpose ((a (slice u8)) (want (slice u8 mut)) (m i64) (n i64)) -> i64
  (let ((j i64 0) (r i64 0))
    (while (< j n)
      (set! r 0)
      (while (< r 32)
        (put-u16! want (shl (+ (shl j 5) r) 1) (if (< r m) (load-u16 a (shl (+ (shl r 5) j) 1)) 0))
        (set! r (+ r 1)))
      (set! j (+ j 1)))
    (return 0)))

;; m rows of src, pitch elements apart, where the columns from n on become zeros.
(def bf16_ref_convert ((src (slice u8)) (want (slice u8 mut)) (m i64) (n i64) (pitch i64)) -> i64
  (let ((i i64 0))
    (while (< i (* m pitch))
      (put-u16! want (shl i 1) (if (< (urem i pitch) n) (call-leaf narrow-at src i) 0))
      (set! i (+ i 1)))
    (return 0)))

;; Panels p to end - 1 of the n by k matrix src. A panel has 32 rows, and holds pairs of columns row by row. Each lane of
;; the result finds its own source, also in rows and in an odd last column that do not exist.
(def bf16_ref_pack ((src (slice u8)) (want (slice u8 mut)) (n i64) (k i64) (p i64) (end i64)) -> i64
  (let ((panel i64 (* 64 (shr (+ k 1) 1))) (i i64 0) (row i64 0) (col i64 0))
    (set! i (* p panel))
    (while (< i (* end panel))
      (set! row (+ (* (udiv i panel) 32) (shr (bit-and i 63) 1)))
      (set! col (+ (* (shr (urem i panel) 6) 2) (bit-and i 1)))
      (put-u16! want (shl i 1) (if (and (< row n) (< col k)) (call-leaf narrow-at src (+ (* row k) col)) 0))
      (set! i (+ i 1)))
    (return 0)))

;; Fills p with small floats of both signs, so that an output that nobody wrote shows.
(def bf16_ref_old_outputs ((p (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (<= (+ (shl i 2) 4) (len p))
      (put-u32! p (shl i 2) (f32->bits (f32* (i64->f32 (- (* 2 (urem i 29)) 27)) 0.03125)))
      (set! i (+ i 1)))
    (return 0)))

;; Products of m rows of a with n rows of b, both stride elements apart and d long, where row r sees the columns below
;; diag + r. The others become zeros.
(def bf16_ref_qk ((a (slice u8)) (b (slice u8)) (want (slice u8 mut)) (stride i64) (m i64) (n i64) (d i64) (diag i64)) -> i64
  (let ((r i64 0) (j i64 0) (k i64 0) (sum f32 0.0))
    (while (< r m)
      (set! j 0)
      (while (< j 32)
        (set! sum 0.0)
        (set! k 0)
        (while (and (< j n) (> diag (- j r)) (< k d))
          (set! sum (f32+ sum (f32* (call-leaf widen-at a (+ (* r stride) k)) (call-leaf widen-at b (+ (* j stride) k)))))
          (set! k (+ k 1)))
        (put-u32! want (shl (+ (shl r 5) j) 2) (f32->bits sum))
        (set! j (+ j 1)))
      (set! r (+ r 1)))
    (return 0)))

;; Adds the products of m rows of 32 weights w with n rows of v to the rows of want, or replaces them when zero is 1.
(def bf16_ref_wv ((w (slice u8)) (v (slice u8)) (want (slice u8 mut)) (v-stride i64) (out-stride i64) (m i64) (n i64)
                  (d i64) (zero i64)) -> i64
  (let ((r i64 0) (k i64 0) (j i64 0) (at i64 0) (sum f32 0.0))
    (while (< r m)
      (set! k 0)
      (while (< k d)
        (set! at (+ (* r out-stride) k))
        (set! sum 0.0)
        (if (= zero 0) (set! sum (call-leaf f32-at want at)))
        (set! j 0)
        (while (< j n)
          (set! sum (f32+ sum (f32* (call-leaf widen-at w (+ (shl r 5) j)) (call-leaf widen-at v (+ (* j v-stride) k)))))
          (set! j (+ j 1)))
        (put-u32! want (shl at 2) (f32->bits sum))
        (set! k (+ k 1)))
      (set! r (+ r 1)))
    (return 0)))

;; First byte of got that differs from want, or -1.
(def bf16_ref_mismatch ((got (slice u8)) (want (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len want))
      (if (!= (at got i) (at want i)) (return i))
      (set! i (+ i 1)))
    (return -1)))
