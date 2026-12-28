;;; Reads and writes fixture storage for the case tables. The generated dispatcher stages exact ABI operands separately,
;;; using raw i64 words so a case can pass a null base or a negative length through the real C ABI.

;; Word i of the table. The tag 0x2e57 above bit 40 marks an offset into the workspace.
(def- arg ((base i64) (i i64)) -> i64
  (let ((v i64 (table-ref rows i)))
    (return (if (= (shr v 40) 0x2e57) (+ base (bit-and v 0xffffffffff)) v))))

;; Loads and stores at an address inside the workspace.
(def- g8 ((m (slice u8 mut)) (base i64) (a i64)) -> i64 (return (at m (- a base))))
(def- g16 ((m (slice u8 mut)) (base i64) (a i64)) -> i64 (return (load-u16 m (- a base))))
(def- g32 ((m (slice u8 mut)) (base i64) (a i64)) -> i64 (return (load-u32 m (- a base))))
(def- g64 ((m (slice u8 mut)) (base i64) (a i64)) -> i64 (return (load-u64 m (- a base))))
(def- p8 ((m (slice u8 mut)) (base i64) (a i64) (v i64)) -> i64 (put! m (- a base) v) (return 0))
(def- p16 ((m (slice u8 mut)) (base i64) (a i64) (v i64)) -> i64 (put-u16! m (- a base) v) (return 0))
(def- p32 ((m (slice u8 mut)) (base i64) (a i64) (v i64)) -> i64 (put-u32! m (- a base) (bit-and v 0xffffffff)) (return 0))
(def- p64 ((m (slice u8 mut)) (base i64) (a i64) (v i64)) -> i64 (put-u64! m (- a base) v) (return 0))
(def- fill ((m (slice u8 mut)) (base i64) (a i64) (n i64) (v i64)) -> i64 (slice-memset! m (- a base) v n) (return 0))
(def- copy ((m (slice u8 mut)) (base i64) (d i64) (s i64) (n i64)) -> i64
  (slice-memmove! m (- d base) m (- s base) n)
  (return 0))

;; 1 iff the n bytes at a all hold v, or equal those at b.
(def- same ((m (slice u8 mut)) (base i64) (a i64) (n i64) (v i64)) -> i64
  (let ((i i64 (- a base)) (e i64 (+ (- a base) n)))
    (while (< i e) (if (!= (at m i) v) (return 0)) (set! i (+ i 1)))
    (return 1)))
(def- eq ((m (slice u8 mut)) (base i64) (a i64) (b i64) (n i64)) -> i64
  (return (if (= (slice-memcmp m (- a base) m (- b base) n) 0) 1 0)))

;; The result of the last check that wanted `any` (word 20): whole, its low half as a C int, and bit k.
(def- got ((m (slice u8 mut)) (base i64)) -> i64 (return (load-u64 m 160)))
(def- low ((m (slice u8 mut)) (base i64)) -> i64 (return (sar (shl (load-u64 m 160) 32) 32)))
(def- bit ((m (slice u8 mut)) (base i64) (k i64)) -> i64 (return (bit-and (shr (load-u64 m 160) k) 1)))

;; A digest is word 1 of the workspace, and word 0 the state of the generator that the families share.
(def- start ((m (slice u8 mut)) (seed i64)) -> i64
  (put-u64! m 0 (+ 88172645463325252 seed))
  (put-u64! m 8 0)
  (return 0))
(def- mix ((m (slice u8 mut)) (v i64)) -> i64
  (let ((h i64 (* (bit-xor (load-u64 m 8) v) 0x100000001b3)))
    (put-u64! m 8 (bit-xor h (shr h 29)))
    (return 0)))
(def- mix-words ((m (slice u8 mut)) (o i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (call-leaf mix m (load-u64 m (+ o (shl i 3)))) (set! i (+ i 1)))
    (return 0)))

;; Digest of n bytes at a, eight at a time.
(def- sum ((m (slice u8 mut)) (base i64) (a i64) (n i64)) -> i64
  (call-leaf start m 0)
  (call-leaf mix-words m (- a base) (shr n 3))
  (return (load-u64 m 8)))
