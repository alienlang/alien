;;; Scalar versions of the reference kernels in reduce_ref.als, for a CPU without AVX2 and FMA. They give the same bits for every n.

;; Maximum of the doubles with the bits a and b, as bits, or the minimum when is_max is 0. As integers, the keys have the order of
;; the numbers.
(def- pick ((is_max i64) (a i64) (b i64)) -> i64
  (let ((abs i64 0x7fffffffffffffff)
        (inf i64 0x7ff0000000000000))
    (if (or (> (bit-and a abs) inf) (> (bit-and b abs) inf)) (return 0x7ff8000000000000))
    (let ((x i64 (bit-xor a (shr (sar a 63) 1)))
          (y i64 (bit-xor b (shr (sar b 63) 1))))
      (return
        (cond
          ((= is_max 1) (if (> x y) a b))
          ((< x y) a)
          (t b))))))

(def scalar_reduce_f64 ((d (ptr f64 mut)) (x (ptr f64)) (rows i64) (n i64)) -> void
  (let ((i i64 0) (row i64 n))
    (while (< i n) (put-f64! d i (load-f64 x i)) (set! i (+ i 1)))
    (while (< row (* rows n))
      (set! i 0)
      (while (< i n)
        (put-f64! d i (bits->f64 (call-leaf pick 1 (f64->bits (load-f64 d i)) (f64->bits (load-f64 x (+ row i))))))
        (set! i (+ i 1)))
      (set! row (+ row n)))))

(def scalar_reduce_f32 ((d (ptr f32 mut)) (x (ptr f32)) (rows i64) (n i64)) -> void
  (let ((i i64 0) (row i64 n))
    (while (< i n) (put-f32! d i (load-f32 x i)) (set! i (+ i 1)))
    (while (< row (* rows n))
      (set! i 0)
      (while (< i n)
        (put-f32! d i (f64->f32 (bits->f64 (call-leaf pick 1 (f64->bits (f32->f64 (load-f32 d i)))
                                                             (f64->bits (f32->f64 (load-f32 x (+ row i))))))))
        (set! i (+ i 1)))
      (set! row (+ row n)))))

(def scalar_maxmin_f64 ((is_max i64) (a (ptr f64)) (b (ptr f64)) (step i64) (o (ptr f64 mut)) (n i64)) -> void
  (let ((i i64 0))
    (while (< i n)
      (put-f64! o i (bits->f64 (call-leaf pick is_max (f64->bits (load-f64 a i)) (f64->bits (load-f64 b (* i step))))))
      (set! i (+ i 1)))))

(def scalar_rowmax_sum ((x (ptr f32)) (rows i64) (n i64) (has_nan (ptr u8 mut))) -> f32
  (let ((sum f32 0.0) (row i64 0))
    (while (< row rows)
      (let ((m f32 (bits->f32 0xff800000)) (seen i64 0) (i i64 0))
        (while (< i n)
          (let ((v f32 (load-f32 x (+ (* row n) i))))
            (if (= (f32-eq v v) 0) (set! seen 1) (if (= (f32-gt v m) 1) (set! m v))))
          (set! i (+ i 1)))
        (ptr-put-u8! has_nan 0 seen)
        (set! sum (if (= row 0) m (f32+ sum m))))
      (set! row (+ row 1)))
    (return sum)))
