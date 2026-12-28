;;; Random requests for the prepacked BF16 planner: a 64-bit xorshift generator and the four kinds of shapes made from it.

(static-i64 state 1)

;; Seeds the generator for rounding mode number mode.
(def bf16_seed ((mode i64)) -> i64
  (static-set! state (bit-xor 0x9e3779b97f4a7c15 (* mode 0xbf58476d1ce4e5b9)))
  (return 0))

;; Next word of the generator.
(def- next () -> i64
  (let ((x i64 (static-get state)))
    (set! x (bit-xor x (shr x 12)))
    (set! x (bit-xor x (shl x 25)))
    (set! x (bit-xor x (shr x 27)))
    (static-set! state x)
    (return (* x 2685821657736338717))))

;; Stores M, N, K and the thread count of request number i in the four words at out: costs that nearly tie, panels at
;; the edge of the cache budget, shapes near 2^54 where a double drops bits, or plain sizes.
(def bf16_request ((i i64) (out (slice u8 mut))) -> i64
  (let* ((x i64 (call-leaf next))
         (nt i64 (+ 4 (bit-and x 63)))
         (kk i64 (* 2 (+ 1 (bit-and (shr x 6) 1023))))
         (m i64 0)
         (n i64 0))
    (cond
      ((= (bit-and i 7) 0)
       (let ((k0 i64 (+ 16 (bit-and (shr x 16) 4095)))) (set! m (* 4 k0)) (set! n (* 3 k0))))
      ((= (bit-and i 7) 1)
       (let ((rd i64 (+ 1 (urem (shr x 16) nt))))
         (set! m (- (+ (udiv (* 2097152 rd) kk) (bit-and (shr x 24) 3)) 1))
         (if (< m 6) (set! m 6))
         (set! n (+ 256 (bit-and (shr x 32) 4095)))))
      ((= (bit-and i 31) 2)
       (set! m (+ (shl 1 54) (bit-and x 0xfffffff)))
       (set! n (+ (shl 1 54) (bit-and (shr x 28) 0xfffffff))))
      (t
       (set! m (+ 6 (bit-and (shr x 16) 65535)))
       (set! n (+ 1 (bit-and (shr x 32) 65535)))))
    (put-u64! out 0 m)
    (put-u64! out 8 n)
    (put-u64! out 16 kk)
    (put-u64! out 24 nt)
    (return 0)))
