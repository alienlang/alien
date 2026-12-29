;;; tests/ml/ffi/cuda_leaves/w54_pure_drivers/frames_state.als -- The xorshift32 generator and the FNV-1a hash of the
;;; frame traces, which need wrapping arithmetic and one word of state.

(static-i64 state 1)

;; Seeds the generator with the low 32 bits of v.
(def w54_seed32 ((v i64)) -> i64
  (static-set! state (bit-and v 4294967295))
  (return 0))

;; Next 32-bit word modulo n.
(def w54_rnd32 ((n i64)) -> i64
  (let ((x i64 (static-get state)))
    (set! x (bit-and (bit-xor x (shl x 13)) 4294967295))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 4294967295))
    (static-set! state x)
    (return (urem x n))))

;; FNV-1a of the bytes of s, starting from h.
(def w54_hash ((h i64) (s (slice u8))) -> i64
  (let ((i i64 0) (x i64 h))
    (while (< i (len s))
      (set! x (* (bit-xor x (at s i)) 1099511628211))
      (set! i (+ i 1)))
    (return x)))

;; Fills p with 64-bit operands: mostly 0, 8 or 16, and in one case out of four 30 random bits shifted by less than 34.
(def w54_operands ((p (slice u8 mut))) -> i64
  (let ((i i64 0) (v i64 0) (large i64 0))
    (while (<= (+ i 8) (len p))
      (set! large (call-leaf w54_rnd32 4))
      (if (= large 0) (set! v (call-leaf w54_rnd32 1073741824)))
      (if (= large 0) (set! v (shl v (call-leaf w54_rnd32 34))) (set! v (* 8 (call-leaf w54_rnd32 3))))
      (put-u64! p i v)
      (set! i (+ i 8)))
    (return 0)))
