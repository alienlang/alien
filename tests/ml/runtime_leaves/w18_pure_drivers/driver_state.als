;;; State of the pure Alien leaf drivers that needs wrapping 64-bit arithmetic or a fixed address: the check counter, the
;;; random generators and the list of blocks that driver_kit.aln frees at the end of a scope.

(static-i64 checks 0)
(static-i64 xorshift 1)
(static-u32 lcg 1)
(static-i64 live 0)
(static-buf table 65536 :align 8)
(static-buf tallies 512 :align 8)

;; Counts n more checks and returns the total.
(def kit_checks ((n i64)) -> i64
  (static-set! checks (+ (static-get checks) n))
  (return (static-get checks)))

;; Seeds the xorshift64 generator.
(def kit_seed64 ((v i64)) -> i64
  (static-set! xorshift v)
  (return 0))

;; Next xorshift64 word.
(def kit_next64 () -> i64
  (let ((x i64 (static-get xorshift)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (static-set! xorshift x)
    (return x)))

;; Next xorshift64 word modulo n, both unsigned.
(def kit_below64 ((n i64)) -> i64 (return (urem (call-leaf kit_next64) n)))

;; Fills p with the low bytes of successive xorshift64 words.
(def kit_fill64 ((p (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i (len p))
      (put! p i (bit-and (call-leaf kit_next64) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Seeds the 32-bit linear congruential generator.
(def kit_seed32 ((v i64)) -> i64
  (static-set! lcg v)
  (return 0))

;; Next 32-bit state times mul plus add.
(def kit_next32 ((mul i64) (add i64)) -> i64
  (static-set! lcg (bit-and (+ (* (static-get lcg) mul) add) 4294967295))
  (return (static-get lcg)))

;; Remembers the block at p, which claims to be n bytes long. Returns how many are live, or -1 when the table is full.
(def kit_push ((p i64) (n i64)) -> i64
  (let ((k i64 (static-get live)))
    (if (>= k 4096) (return -1))
    (put-u64! table (shl k 4) p)
    (put-u64! table (+ (shl k 4) 8) n)
    (static-set! live (+ k 1))
    (return (+ k 1))))

;; Row of the block at p in the table, or -1.
(def- row-of ((p i64)) -> i64
  (let ((k i64 (- (static-get live) 1)))
    (while (and (>= k 0) (< k 4096))
      (if (= (load-u64 table (shl k 4)) p) (return k))
      (set! k (- k 1)))
    (return -1)))

;; Whether the block at p is remembered.
(def kit_known ((p i64)) -> i64 (return (if (>= (call-leaf row-of p) 0) 1 0)))

;; Bytes that the block at p claims, or 0 for a block nobody made.
(def kit_size ((p i64)) -> i64
  (let ((k i64 (call-leaf row-of p)))
    (if (or (< k 0) (>= k 4096)) (return 0))
    (return (load-u64 table (+ (shl k 4) 8)))))

;; Forgets the last remembered block and returns it, or 0 when only keep of them are left.
(def kit_pop ((keep i64)) -> i64
  (let ((n i64 (- (static-get live) 1)))
    (if (or (< n keep) (< n 0) (>= n 4096))
      (return 0))
    (static-set! live n)
    (return (load-u64 table (shl n 4)))))

;; How many blocks are remembered.
(def kit_live () -> i64 (return (static-get live)))
;; Adds n to tally i, which callbacks from C can reach, and returns it.
(def kit_tally ((i i64) (n i64)) -> i64
  (put-u64! tallies (shl i 3) (+ (load-u64 tallies (shl i 3)) n))
  (return (load-u64 tallies (shl i 3))))

;; Sets tally i to v.
(def kit_tally_set ((i i64) (v i64)) -> i64
  (put-u64! tallies (shl i 3) v)
  (return 0))
