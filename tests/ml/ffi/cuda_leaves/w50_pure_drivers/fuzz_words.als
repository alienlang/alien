;;; The random stream of the leaf fuzz tests: xorshift64* words, half of them replaced by values at the edges of sizes,
;;; lengths and addresses.

(static-i64 state 1)

(const-table Edges (array i64 26)
  (0 1 2 3 5 7 8 16 32 48 56 64 72 104 112 255 256 65535 65536 2147483647 2147483648 4294967295 281474976710656 -9223372036854775808 -256 -1))

;; Starts the stream.
(def fuzz_seed ((v i64)) -> i64
  (static-set! state v)
  (return 0))

;; Next word.
(def fuzz_next () -> i64
  (let ((x i64 (static-get state)))
    (set! x (bit-xor x (shr x 12)))
    (set! x (bit-xor x (shl x 25)))
    (set! x (bit-xor x (shr x 27)))
    (static-set! state x)
    (return (* x 2685821657736338717))))

;; Next argument: an edge value or a random word.
(def fuzz_pick () -> i64
  (let ((r i64 (call-leaf fuzz_next)))
    (if (= (bit-and r 1) 1) (return (table-ref edges (urem (shr r 1) 26))))
    (return r)))

;; Fills p, a whole number of words, one word in four from the edge values.
(def fuzz_fill ((p (slice u8 mut))) -> i64
  (let ((i i64 0) (v i64 0))
    (while (<= i (- (len p) 8))
      (if (= (bit-and (call-leaf fuzz_next) 3) 0) (set! v (call-leaf fuzz_pick)) (set! v (call-leaf fuzz_next)))
      (put-u64! p i v)
      (set! i (+ i 8)))
    (return 0)))
