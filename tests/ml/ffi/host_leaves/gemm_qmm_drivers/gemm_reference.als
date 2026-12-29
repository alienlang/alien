;; Target: x86-64
;;; References for the packed CPU GEMM engines, one element at a time, and the epilogue that the engines call on their own threads.
;;; The engines need AVX-512, so callers know that the CPU has it.

;; Next state of the random numbers of trace.als after x.
(def- next ((x i64)) -> i64
  (set! x (bit-and (bit-xor x (shl x 13)) 0xffffffff))
  (set! x (bit-xor x (shr x 17)))
  (return (bit-and (bit-xor x (shl x 5)) 0xffffffff)))

;; Fills n floats from random state x on: whole numbers from -8 to 8, or multiples of 2^-16 below 8. Returns the last state.
(def gemm_fill ((p (ptr f32 mut)) (n i64) (whole i64) (x i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (set! x (call-leaf next x))
      (ptr-put-f32! p i (if (= whole 1) (i64->f32 (- (urem x 17) 8)) (f32/ (i64->f32 (- (urem x 1048576) 524288)) 65536.0)))
      (set! i (+ i 1)))
    (return x)))
;; The same for bfloat16, which has the upper half of the bits. Whole numbers up to 8 fit exactly.
(def gemm_fill_bf16 ((p (ptr u16 mut)) (n i64) (x i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (set! x (call-leaf next x))
      (ptr-put-u16! p i (bit-and (shr (f32->bits (i64->f32 (- (urem x 17) 8))) 16) 65535))
      (set! i (+ i 1)))
    (return x)))

;; want[r, j] is the sum of a[r, q] * w[j, q], added in the order of q and rounded once per step.
(def gemm_products ((a (ptr f32)) (w (ptr f32)) (want (ptr f32 mut)) (m i64) (n i64) (k i64)) -> i64 (attrs avx512)
  (let ((r i64 0) (j i64 0) (q i64 0))
    (while (< r m)
      (set! j 0)
      (while (< j n)
        (let ((sum f32x16 (v512-setzero-f32)))
          (set! q 0)
          (while (< q k)
            (set! sum (v512-fmadd-f32 (v512-set1-f32 (ptr-load-f32 a (+ (* r k) q))) (v512-set1-f32 (ptr-load-f32 w (+ (* j k) q))) sum))
            (set! q (+ q 1)))
          (v512-mask-storeu-f32! 1 want (+ (* r n) j) sum))
        (set! j (+ j 1)))
      (set! r (+ r 1)))
    (return 0)))

;; A bfloat16 as a float, and a finite float as a bfloat16, rounded to nearest and to even on a tie.
(def- wide ((v i64)) -> f32 (return (bits->f32 (shl v 16))))
(def- narrow ((v f32)) -> i64
  (let ((b i64 (bit-and (f32->bits v) 0xffffffff)))
    (return (shr (+ b (+ 32767 (bit-and (shr b 16) 1))) 16))))
;; The bfloat16 product of a and b. ta and tb say that an operand has its rows and columns swapped.
(def gemm_products_bf16 ((a (ptr u16)) (b (ptr u16)) (want (ptr u16 mut)) (m i64) (n i64) (k i64) (ta i64) (tb i64)) -> i64
  (let ((r i64 0) (j i64 0) (q i64 0) (sum f32 0.0))
    (while (< r m)
      (set! j 0)
      (while (< j n)
        (set! q 0)
        (set! sum 0.0)
        (while (< q k)
          (set! sum (f32+ sum (f32* (call-leaf wide (ptr-load-u16 a (if (= ta 1) (+ (* q m) r) (+ (* r k) q))))
                                    (call-leaf wide (ptr-load-u16 b (if (= tb 1) (+ (* j k) q) (+ (* q n) j)))))))
          (set! q (+ q 1)))
        (ptr-put-u16! want (+ (* r n) j) (call-leaf narrow sum))
        (set! j (+ j 1)))
      (set! r (+ r 1)))
    (return 0)))

;; The epilogue gets five words: the columns, and the addresses of the output, the reference, a count of visits per element and the count
;; of wrong elements.
(def- words ((address i64)) -> (values (ptr u32 mut) i64) (return (values address 0)))
(def- word-at ((address i64) (i i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf words address) (return (ptr-load-u32 p (+ i z)))))
(def- add-one ((address i64) (i i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf words address) (return (atomic-xadd-u32! p (+ i z) 1))))
;; Compares columns c0 to c1 - 1 of all rows and counts each element. Several threads do this at once.
(def gemm_seen ((x (ptr u64)) (rows i64) (c0 i64) (c1 i64)) -> i64
  (let ((r i64 0) (at i64 0) (end i64 0) (n i64 (ptr-load-u64 x 0)) (got i64 (ptr-load-u64 x 1)) (want i64 (ptr-load-u64 x 2))
        (times i64 (ptr-load-u64 x 3)))
    (while (< r rows)
      (set! at (+ (* r n) c0))
      (set! end (+ (* r n) c1))
      (while (< at end)
        (if (!= (call-leaf word-at got at) (call-leaf word-at want at)) (call-leaf add-one (ptr-load-u64 x 4) 0))
        (call-leaf add-one times at)
        (set! at (+ at 1)))
      (set! r (+ r 1)))
    (return 0)))
