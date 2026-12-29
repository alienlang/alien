;;; Pseudo-random test data for dcn_driver.aln. The generator needs wrapping 64-bit products, and every value goes through
;;; an f32 before it is rounded to its type.

(static-i64 seed 1)

;; Typed views of an address.
(def- p16 ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; Starts a new sequence.
(def halves_seed ((s i64)) -> i64 (static-set! seed s) (return 0))

;; Next value in [-scale, scale), from xorshift64*.
(def- next ((scale f64)) -> f32
  (let ((s i64 (static-get seed)))
    (set! s (bit-xor s (shr s 12)))
    (set! s (bit-xor s (shl s 25)))
    (set! s (bit-xor s (shr s 27)))
    (static-set! seed s)
    (return (f64->f32 (f64* (f64- (f64* (f64/ (i64->f64 (shr
                                                          (* s 2685821657736338717) 11)) 9007199254740992.0) 2.0) 1.0) scale)))))

;; Stores x as element i at p: runtime type code 8 is bf16, 7 is f16 with subnormals flushed to zero, and 0 is f32.
(def- store ((p i64) (i i64) (code i64) (x f32)) -> i64
  (if (= code 0)
    (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf p32 p) (ptr-put-u32! q i (bit-and (f32->bits x) 0xffffffff)) (return 0)))
  (let ((h i64 (if (= code 8) (f32->bf16-bits x) (f32->f16-bits x))))
    (if (and (= code 7) (< (bit-and (f32->bits x) 0x7fffffff) 0x38800000)) (set! h (bit-and h 32768)))
    (let-mv ((q (ptr u16 mut)) (z i64)) (call-leaf p16 p) (ptr-put-u16! q i h) (return 0))))

;; Fills n elements at p with values below the scale sp. With q, elements of p and q alternate in the sequence.
(def halves_fill ((p i64) (q i64) (n i64) (code i64) (sp f64) (sq f64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (call-leaf store p i code (call-leaf next sp))
      (if (!= q 0) (call-leaf store q i code (call-leaf next sq)))
      (set! i (+ i 1)))
    (return 0)))
