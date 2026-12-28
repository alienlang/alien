;;; Deterministic inputs and f64 reference passes for the DCN tensor-core driver. Matrices are row-major.
;;; Number kinds: 0 f32, 1 bf16, 2 f16.

(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- as_f64p ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))

;; f32 to bf16 or f16 bits, round to nearest even. Tiny f16 values become zero and large ones infinity.
(def- half_bits ((kind i64) (x f32)) -> i64
  (let ((u i64 (f32->bits x)))
    (if (= kind 1) (return (bit-and (shr (+ (+ u 0x7fff) (bit-and (shr u 16) 1)) 16) 65535)))
    (let* ((s i64 (bit-and (shr u 16) 0x8000)) (e i64 (- (bit-and (shr u 23) 255) 112)) (m i64 (bit-and u 0x7fffff))
           (r i64 (shr m 13)))
      (if (<= e 0) (return s))
      (if (>= e 31) (return (bit-or s 0x7c00)))
      (if (and (!= (bit-and m 0x1000) 0) (or (!= (bit-and m 0xfff) 0) (!= (bit-and m 0x2000) 0)))
        (set! r (+ r 1)))
      (if (= r 0x400) (progn (set! r 0) (set! e (+ e 1))))
      (return (bit-or (bit-or s (shl e 10)) r)))))

;; bf16 or f16 bits to f64, exactly.
(def- half_value ((kind i64) (h i64)) -> f64
  (if (= kind 1) (return (f32->f64 (bits->f32 (shl h 16)))))
  (let ((s i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 31)) (m i64 (bit-and h 1023)))
    (if (= e 0)
      (if (= m 0) (return (f32->f64 (bits->f32 s)))
        (progn
          (set! e 1)
          (while (= (bit-and m 1024) 0)
            (set! m (shl m 1))
            (set! e (- e 1)))
          (set! m (bit-and m 1023)))))
    (if (= e 31) (return (f32->f64 (bits->f32 (bit-or (bit-or s 0x7f800000) (shl m 13))))))
    (return (f32->f64 (bits->f32 (bit-or (bit-or s (shl (+ e 112) 23)) (shl m 13)))))))

;; Next number in [-scale, scale) from the xorshift64* state at `state`.
(def- draw ((state i64) (scale f64)) -> f32
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p state)
    (let ((x i64 (ptr-load-u64 p z)))
      (set! x (bit-xor x (shr x 12)))
      (set! x (bit-xor x (shl x 25)))
      (set! x (bit-xor x (shr x 27)))
      (ptr-put-u64! p z x)
      (return (f64->f32 (f64* (f64- (f64* (f64/ (i64->f64 (shr (* x 2685821657736338717) 11)) 9007199254740992.0) 2.0)
                                    1.0)
                              scale))))))

;; Fill n numbers of one kind.
(def tc_fill ((dst i64) (n i64) (kind i64) (state i64) (scale f64)) -> i64
  (let-mv ((h (ptr u16 mut)) (zh i64)) (call-leaf as_u16p dst)
    (let-mv ((f (ptr f32 mut)) (zf i64)) (call-leaf as_f32p dst)
      (let ((i i64 0))
        (while (< i n)
          (if (= kind 0)
            (ptr-put-f32! f (+ zf i) (call-leaf draw state scale))
            (ptr-put-u16! h (+ zh i) (call-leaf half_bits kind (call-leaf draw state scale))))
          (set! i (+ i 1)))
        (return 0)))))

;; Fill two half arrays with alternating draws.
(def tc_fill_pair ((a i64) (b i64) (n i64) (kind i64) (state i64) (sa f64) (sb f64)) -> i64
  (let-mv ((p (ptr u16 mut)) (zp i64)) (call-leaf as_u16p a)
    (let-mv ((q (ptr u16 mut)) (zq i64)) (call-leaf as_u16p b)
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-u16! p (+ zp i) (call-leaf half_bits kind (call-leaf draw state sa)))
          (ptr-put-u16! q (+ zq i) (call-leaf half_bits kind (call-leaf draw state sb)))
          (set! i (+ i 1)))
        (return 0)))))

;; Widen n numbers of one kind to f64.
(def tc_widen ((dst i64) (src i64) (n i64) (kind i64)) -> i64
  (let-mv ((d (ptr f64 mut)) (zd i64)) (call-leaf as_f64p dst)
    (let-mv ((h (ptr u16 mut)) (zh i64)) (call-leaf as_u16p src)
      (let-mv ((f (ptr f32 mut)) (zf i64)) (call-leaf as_f32p src)
        (let ((i i64 0))
          (while (< i n)
            (ptr-put-f64! d (+ zd i)
                          (if (= kind 0) (f32->f64 (ptr-load-f32 f (+ zf i)))
                            (call-leaf half_value kind (ptr-load-u16 h (+ zh i)))))
            (set! i (+ i 1)))
          (return 0))))))

;; ---- Reference passes over f64 arrays ----

;; Load or store element i of an f64 array.
(def- ld ((a i64) (i i64)) -> f64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (return (ptr-load-f64 p (+ z i)))))
(def- st ((a i64) (i i64) (v f64)) -> i64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (ptr-put-f64! p (+ z i) v) (return 0)))

;; start plus the dot product of n elements, added in order.
(def- dot ((start f64) (a i64) (b i64) (n i64)) -> f64
  (let-mv ((p (ptr f64 mut)) (zp i64)) (call-leaf as_f64p a)
    (let-mv ((q (ptr f64 mut)) (zq i64)) (call-leaf as_f64p b)
      (let ((acc f64 start) (i i64 0))
        (while (< i n)
          (set! acc (f64+ acc (f64* (ptr-load-f64 p (+ zp i)) (ptr-load-f64 q (+ zq i)))))
          (set! i (+ i 1)))
        (return acc)))))

;; Add k times src to dst.
(def- axpy ((dst i64) (src i64) (k f64) (n i64)) -> i64
  (let-mv ((d (ptr f64 mut)) (zd i64)) (call-leaf as_f64p dst)
    (let-mv ((s (ptr f64 mut)) (zs i64)) (call-leaf as_f64p src)
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f64! d (+ zd i)
                        (f64+ (ptr-load-f64 d (+ zd i)) (f64* k (ptr-load-f64 s (+ zs i)))))
          (set! i (+ i 1)))
        (return 0)))))

;; out = start + x * W for one row of n elements. With by-row set, element j uses row j of W; otherwise it uses
;; column j. Both orders add the products by rising index, so rounding matches the plain triple loop.
(def- row_product ((out i64) (start i64) (x i64) (w i64) (by_row i64) (n i64)) -> i64
  (let ((j i64 0))
    (if (= by_row 1)
      (while (< j n)
        (call-leaf st out j (call-leaf dot (call-leaf ld start j) x (+ w (shl (* j n) 3)) n))
        (set! j (+ j 1)))
      (progn
        (while (< j n)
          (call-leaf st out j (call-leaf ld start j))
          (set! j (+ j 1)))
        (set! j 0)
        (while (< j n)
          (call-leaf axpy out (+ w (shl (* j n) 3)) (call-leaf ld x j) n)
          (set! j (+ j 1)))))
    (return 0)))

;; One forward layer over b rows: y = bias + x * W, then next = x0 * y + x.
(def tc_forward ((y i64) (next i64) (x i64) (x0 i64) (w i64) (bias i64) (tb i64) (b i64) (n i64)) -> i64
  (let ((r i64 0) (o i64 0) (i i64 0))
    (while (< r b)
      (set! o (shl (* r n) 3))
      (call-leaf row_product (+ y o) bias (+ x o) w tb n)
      (set! i 0)
      (while (< i n)
        (call-leaf st (+ next o) i
                   (f64+ (f64* (call-leaf ld (+ x0 o) i) (call-leaf ld (+ y o) i)) (call-leaf ld (+ x o) i)))
        (set! i (+ i 1)))
      (set! r (+ r 1)))
    (return 0)))

;; dst = a * b, plus the old dst when keep is 1.
(def tc_product ((dst i64) (a i64) (b i64) (n i64) (keep i64)) -> i64
  (let ((i i64 0) (v f64 0.0))
    (while (< i n)
      (set! v (f64* (call-leaf ld a i) (call-leaf ld b i)))
      (call-leaf st dst i (if (= keep 1) (f64+ (call-leaf ld dst i) v) v))
      (set! i (+ i 1)))
    (return 0)))

;; dst = dst + src.
(def tc_add ((dst i64) (src i64) (n i64)) -> i64 (return (call-leaf axpy dst src 1.0 n)))

;; Add each of the b rows of src to sums.
(def tc_column_sums ((sums i64) (src i64) (b i64) (n i64)) -> i64
  (let ((r i64 0))
    (while (< r b)
      (call-leaf axpy sums (+ src (shl (* r n) 3)) 1.0 n)
      (set! r (+ r 1)))
    (return 0)))

;; One backward layer over b rows: next = start + dy * transpose(W).
(def tc_backward ((next i64) (start i64) (dy i64) (w i64) (tb i64) (b i64) (n i64)) -> i64
  (let ((r i64 0) (o i64 0))
    (while (< r b)
      (set! o (shl (* r n) 3))
      (call-leaf row_product (+ next o) (+ start o) (+ dy o) w (- 1 tb) n)
      (set! r (+ r 1)))
    (return 0)))

;; Add the outer product of each row pair to dw: dw[i][j] += rows[i] * cols[j].
(def tc_outer ((dw i64) (rows i64) (cols i64) (b i64) (n i64)) -> i64
  (let ((r i64 0) (o i64 0) (i i64 0))
    (while (< r b)
      (set! o (shl (* r n) 3))
      (set! i 0)
      (while (< i n)
        (call-leaf axpy (+ dw (shl (* i n) 3)) (+ cols o) (call-leaf ld (+ rows o) i) n)
        (set! i (+ i 1)))
      (set! r (+ r 1)))
    (return 0)))

;; ---- Comparisons ----

;; Larger of the running maximum and |a - b|. A NaN difference counts as 1e300, so it fails every bound.
(def- worst ((m f64) (a f64) (b f64)) -> f64
  (let ((d f64 (f64-abs (f64- a b))))
    (if (!= (f64-eq d d) 1) (return 1.0e300))
    (return (if (= (f64-gt d m) 1) d m))))

;; Largest difference between two arrays of n numbers. ka and kb are number kinds, or 3 for f64. A zero b
;; stands for an array of zeros.
(def tc_max_diff ((a i64) (ka i64) (b i64) (kb i64) (n i64)) -> f64
  (let ((i i64 0) (m f64 0.0))
    (while (< i n)
      (set! m (call-leaf worst m (call-leaf value a ka i) (if (= b 0) 0.0 (call-leaf value b kb i))))
      (set! i (+ i 1)))
    (return m)))

;; Element i of an array of the given kind.
(def- value ((a i64) (kind i64) (i i64)) -> f64
  (if (= kind 3) (return (call-leaf ld a i)))
  (if (= kind 0)
    (let-mv ((f (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (f32->f64 (ptr-load-f32 f (+ z i))))))
  (let-mv ((h (ptr u16 mut)) (z i64)) (call-leaf as_u16p a)
    (return (call-leaf half_value kind (ptr-load-u16 h (+ z i))))))

;; Largest error of o = x0 * (bias + a * transpose(b)) + r over an m by n output with inner size k. Sides
;; longer than 32 are sampled every 7 elements. Half arrays have one kind and the bias is f32.
(def tc_fwd_error ((a i64) (b i64) (bias i64) (x0 i64) (r i64) (o i64) (kind i64) (m i64) (n i64) (k i64)) -> f64
  (let ((i i64 0) (j i64 0) (c i64 0) (at i64 0) (acc f64 0.0) (bad f64 0.0)
        (di i64 (if (> m 32) 7 1)) (dj i64 (if (> n 32) 7 1)))
    (while (< i m)
      (set! j 0)
      (while (< j n)
        (set! acc (call-leaf value bias 0 j))
        (set! c 0)
        (while (< c k)
          (set! acc (f64+ acc (f64* (call-leaf value a kind (+ (* i k) c)) (call-leaf value b kind (+ (* j k) c)))))
          (set! c (+ c 1)))
        (set! at (+ (* i n) j))
        (set! acc (f64+ (f64* (call-leaf value x0 kind at) acc) (call-leaf value r kind at)))
        (set! bad (call-leaf worst bad (call-leaf value o kind at) acc))
        (set! j (+ j dj)))
      (set! i (+ i di)))
    (return bad)))
