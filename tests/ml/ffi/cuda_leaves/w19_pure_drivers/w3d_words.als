;;; Arguments of the W3D leaf fuzz tests: xorshift64* words, half of them values at the edges of sizes, lengths and addresses.

(static-i64 state 1)

(const-table Edges (array i64 26)
  (0 1 2 4 8 16 32 48 56 64 72 88 96 128 255 256 65535 65536 2147483647 2147483648 4294967295 2147483648 4294967296
     -9223372036854775808
   -2 -1))

;; Starts the stream.
(def w3d_seed ((v i64)) -> i64 (static-set! state v) (return 0))

;; Next word.
(def w3d_next () -> i64
  (let ((x i64 (static-get state)))
    (set! x (bit-xor x (shr x 12)))
    (set! x (bit-xor x (shl x 25)))
    (set! x (bit-xor x (shr x 27)))
    (static-set! state x)
    (return (* x 2685821657736338717))))

;; Next argument: an edge value or a random word.
(def w3d_pick () -> i64
  (let ((r i64 (call-leaf w3d_next)))
    (if (= (bit-and r 1) 1) (return (table-ref edges (urem (shr r 1) 26))))
    (return r)))

;; Fills p, whole words, one in four with an argument and the others with random ones.
(def w3d_fill ((p (slice u8 mut))) -> i64
  (let ((i i64 0) (n i64 (len p)))
    (while (<= (+ i 8) n)
      (let ((v i64 (if (= (bit-and (call-leaf w3d_next) 3) 0) (call-leaf w3d_pick) (call-leaf w3d_next))))
        (put-u64! p i v))
      (set! i (+ i 8)))
    (return i)))
