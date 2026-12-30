;;; Checks half_dots and half_sums, the private binary16 kernels of the text leaf, against one scalar loop per result.
;;; kernels_bitexact/harness.aln appends this file to the text leaf of each target. Shapes cover 1 to 4 activation rows, every
;;; tail, unaligned rows, and an infinity, NaN, subnormal or zero in each lane.

(def- tile_f32 ((a i64) (b i64)) -> (values (ptr f32 mut) (ptr f32 mut)) (return (values a b)))
(def- tile_u16 ((a i64) (b i64)) -> (values (ptr u16 mut) (ptr u32 mut)) (return (values a b)))
(def- tile_cell ((a i64) (v i64)) -> i64
  (let-mv ((_p (ptr u16 mut)) (o (ptr u32 mut))) (call-leaf tile_u16 a a)
    (ptr-put-u32! o 0 (bit-and v 0xffffffff))
    (if (= (sizeof Cell) 8) (ptr-put-u32! o 1 (shr v 32)))
    (return 0)))

;; Whether the binary32 value at a has the bits of want. Any NaN matches any other.
(def- tile_same ((a i64) (want f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (_p (ptr f32 mut))) (call-leaf tile_f32 a a)
    (let ((got f32 (load-f32 p 0)))
      (if (and (= (f32-eq got got) 0) (= (f32-eq want want) 0)) (return 1))
      (return (if (= (f32->bits got) (f32->bits want)) 1 0)))))

;; Sum of n products: binary16 values ws bytes apart at w by binary32 values xs bytes apart at x. Value i goes to partial
;; i & mask at t, and the 8 partials fold pairwise.
(def- tile_want ((w i64) (ws i64) (x i64) (xs i64) (n i64) (mask i64) (ta i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (_p (ptr f32 mut))) (call-leaf tile_f32 ta ta)
    (let ((i i64 0))
      (while (< i 8) (put-f32! p (bit-and i 7) 0.0) (set! i (+ i 1)))
      (set! i 0)
      (while (< i n)
        (let-mv ((y (ptr f32 mut)) (_y (ptr f32 mut))) (call-leaf tile_f32 (+ x (* i xs)) 0)
          (let ((k i64 (bit-and (bit-and i mask) 7)))
            (put-f32! p k (f32+ (load-f32 p k) (f32* (call-leaf half_at (+ w (* i ws))) (load-f32 y 0))))))
        (set! i (+ i 1)))
      (return (f32+ (f32+ (f32+ (load-f32 p 0) (load-f32 p 1)) (f32+ (load-f32 p 2) (load-f32 p 3)))
                    (f32+ (f32+ (load-f32 p 4) (load-f32 p 5)) (f32+ (load-f32 p 6) (load-f32 p 7))))))))

;; Fill 2,048 finite binary16 values at w and 1,024 binary32 values at x from a seed.
(def- tile_fill ((w i64) (x i64) (seed i64)) -> i64
  (let ((i i64 0) (s i64 seed))
    (while (< i 2048)
      (set! s (bit-and (+ (* s 1664525) 1013904223) 0xffffffff))
      (let-mv ((o (ptr u16 mut)) (y (ptr u32 mut))) (call-leaf tile_u16 (+ w (shl i 1)) (+ x (shl (bit-and i 1023) 2)))
        (let ((h i64 (shr s 16)))
          (if (= (bit-and h 0x7c00) 0x7c00) (set! h (bit-xor h 0x4000)))
          (ptr-put-u16! o 0 h))
        ;; Magnitudes from 0.5 to 8 with either sign.
        (ptr-put-u32! y 0 (+ 0x3f000000 (bit-or (bit-and s 0x01ffffff) (shl (bit-and s 0x40000000) 1)))))
      (set! i (+ i 1)))
    (return s)))

;; Compare one tile and one block of sums for m activation rows of n lanes. 6 weight rows start at w, 2 * n + 2 bytes apart,
;; and weight odd replaces lane `at` of row 3. Returns 0, or 1 + the number of the first wrong result.
(def- tile_case ((w i64) (x i64) (ya i64) (ta i64) (m i64) (n i64) (at i64) (odd i64)) -> i64
  (let* ((ps i64 (+ (shl n 1) 2)) (spot i64 (+ w (+ (* 3 ps) (shl at 1)))) (k i64 0) (r i64 0) (old i64 0) (bad i64 0)
         (lanes i64 (bit-and n -8)))
    (let-mv ((o (ptr u16 mut)) (_o (ptr u32 mut))) (call-leaf tile_u16 spot 0)
      (set! old (ptr-load-u16 o 0))
      (ptr-put-u16! o 0 odd))
    (while (< k m)
      (call-leaf tile_cell (+ (- ya (* 16 (sizeof Cell))) (* k (sizeof Cell))) (+ x (* k 260)))
      (set! k (+ k 1)))
    (call-leaf half_dots w ps 6 m n ya 7)
    (set! k 0)
    (while (< k m)
      (set! r 0)
      (while (< r 6)
        (let ((want f32 (call-leaf tile_want (+ w (* r ps)) 2 (+ x (* k 260)) 4 n 7 ta)) (i i64 (+ (* k 7) r)))
          (if (and (= bad 0) (= (call-leaf tile_same (+ ya (shl i 2)) want) 0)) (set! bad (+ i 1))))
        (set! r (+ r 1)))
      (set! k (+ k 1)))
    (call-leaf half_sums w ps x 6 m lanes ya)
    (set! k 0)
    (while (< k m)
      (set! r 0)
      (while (< r lanes)
        (let ((want f32 (call-leaf tile_want (+ w (shl r 1)) ps (+ x (shl k 8)) 4 6 0 ta)) (i i64 (+ (shl k 6) r)))
          (if (and (= bad 0) (= (call-leaf tile_same (+ ya (shl i 2)) want) 0)) (set! bad (+ i 101))))
        (set! r (+ r 1)))
      (set! k (+ k 1)))
    (let-mv ((o (ptr u16 mut)) (_o (ptr u32 mut))) (call-leaf tile_u16 spot 0) (ptr-put-u16! o 0 old))
    (return bad)))

;; Run every case in 16 KiB of storage at a, aligned to 16. Returns 0, or 10000 * n + 1000 * m + the result of the first
;; case that fails.
(def check ((a i64)) -> i64
  (let ((n i64 1) (m i64 1) (at i64 0) (w i64 (+ a 1)) (x i64 (+ a 4800)) (ya i64 (+ a 9216)))
    (call-leaf tile_fill w x 1)
    (while (<= n 40)
      (set! m 1)
      (while (<= m 4)
        (set! at 0)
        (while (< at n)
          (let ((kind i64 0))
            (while (< kind 5)
              (let ((bad i64 (call-leaf tile_case w x ya (+ a 12288) m n at
                               (cond ((= kind 0) 0x7c00) ((= kind 1) 0xfc00) ((= kind 2) 0x7e01) ((= kind 3) 0x8001) (t 0x8000)))))
                (if (!= bad 0) (return (+ (+ (* n 10000) (* m 1000)) bad))))
              (set! kind (+ kind 1))))
          (set! at (+ at 1)))
        (set! m (+ m 1)))
      (set! n (+ n 1)))
    (return 0)))
