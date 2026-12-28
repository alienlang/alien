;;; UIKit registry key operations. The host supplies the byte span, key spacing and
;;; member offset; this leaf never reads or writes the ARC values.

;; Home bucket of a 32-bit key under the registry's power-of-two mask.
(def- node-hash ((key i64) (mask i64)) -> i64
  (let* ((k1 i64 (bit-xor key (shr key 16))) (k2 i64 (bit-and (* k1 2146121005) 4294967295)))
    (return (bit-and (bit-xor k2 (shr k2 15)) mask))))

;; Probe for the key or the empty bucket ending its chain.
(def- node-probe ((e (slice u8)) (stride i64) (cap i64) (key i64)) -> i64
  (let ((mask i64 (- cap 1)) (i i64 (call-leaf node-hash key (- cap 1))) (steps i64 0))
    (while (< steps cap)
      (let ((k i64 (load-u32 e (* i stride))))
        (if (or (= k 0) (= k key)) (return i)))
      (set! i (bit-and (+ i 1) mask))
      (set! steps (+ steps 1)))
    (return -1)))

;; Move the next eligible key into the hole, or clear the hole at chain end.
(def- node-shift ((e (slice u8 mut)) (stride i64) (cap i64) (hole i64)) -> i64
  (let ((mask i64 (- cap 1)) (i i64 (bit-and (+ hole 1) (- cap 1))) (steps i64 1))
    (while (< steps cap)
      (let ((k i64 (load-u32 e (* i stride))))
        (if (= k 0) (break))
        (let ((h i64 (call-leaf node-hash k mask)))
          (if (< (bit-and (- hole h) mask) (bit-and (- i h) mask))
            (progn (put-u32! e (* hole stride) k) (return i)))))
      (set! i (bit-and (+ i 1) mask))
      (set! steps (+ steps 1)))
    (put-u32! e (* hole stride) 0)
    (return -1)))

;; First occupied bucket at or after i, or -1 at the end.
(def- node-next ((e (slice u8)) (stride i64) (cap i64) (i i64)) -> i64
  (while (< i cap)
    (if (!= (load-u32 e (* i stride)) 0) (return i))
    (set! i (+ i 1)))
  (return -1))

;; Mode 0 probes for ID a, 1 repairs erase hole a, and 2 walks from bucket a.
;; The slice begins at the first key, not necessarily at the start of its record.
(def am_uikit_s_node_index ((e (slice u8 mut)) (cap i64) (stride i64) (a i64) (op i64)) -> i64
  (if (or (slice-null? e) (< cap 1) (> cap 2147483648) (!= (bit-and cap (- cap 1)) 0)
          (< stride 4) (> stride 2147483647) (< (len e) (+ (* (- cap 1) stride) 4))) (return -1))
  (cond
    ((and (= op 0) (>= a 1) (<= a 4294967295)) (return (call-leaf node-probe e stride cap a)))
    ((and (= op 1) (>= a 0) (< a cap)) (return (call-leaf node-shift e stride cap a)))
    ((and (= op 2) (>= a 0) (<= a cap)) (return (call-leaf node-next e stride cap a)))
    (t (return -1))))

;; Keep at least half the table empty; 0 means no growth, -1 means no room.
(def am_uikit_s_map_cap ((count i64) (cap i64)) -> i64
  (if (or (< count 0) (> count 4294967295) (< cap 0) (> cap 2147483648) (!= (bit-and cap (- cap 1)) 0)) (return -1))
  (cond
    ((< count (shr cap 1)) (return 0))
    ((= cap 0) (return 16))
    ((= cap 2147483648) (return -1))
    (t (return (shl cap 1)))))
