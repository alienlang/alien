;;; State of a trace driver that the driver calls it records change too: numbered cells, the digest of the trace, the digest
;;; of errno and the FP exception flags, and the generator of the mutations. trace_kit.aln names the cells.

(static-buf cells 512 :align 8)
(static-i64 trace_digest 0)
(static-i64 flag_digest 0)
(static-u32 xorshift 1)

;; Reads and writes cell i.
(def trace_cell ((i i64)) -> i64 (return (load-u64 cells (shl i 3))))
(def trace_cell_set ((i i64) (v i64)) -> i64
  (put-u64! cells (shl i 3) v)
  (return v))

;; FNV-1a of the bytes s, continued from h.
(def trace_hash ((h i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (set! h (* (bit-xor h (at s i)) 1099511628211))
      (set! i (+ i 1)))
    (return h)))

;; Starts a case: both digests at the FNV offset basis, and the generator at seed.
(def trace_start ((seed i64)) -> i64
  (static-set! trace_digest 0xcbf29ce484222325)
  (static-set! flag_digest 0xcbf29ce484222325)
  (static-set! xorshift (bit-and seed 0xffffffff))
  (return 0))

;; Adds text to the trace, the C string at p, and one word to the flags.
(def trace_text ((s (slice u8))) -> i64
  (static-set! trace_digest (call-leaf trace_hash (static-get trace_digest) s))
  (return 0))
(def trace_name ((p (ptr u8))) -> i64
  (let ((h i64 (static-get trace_digest)) (i i64 0))
    (while (!= (ptr-load-u8 p i) 0)
      (set! h (* (bit-xor h (ptr-load-u8 p i)) 1099511628211))
      (set! i (+ i 1)))
    (static-set! trace_digest h)
    (return 0)))
(def trace_flags ((v i64)) -> i64
  (static-set! flag_digest (* (bit-xor (static-get flag_digest) v) 1099511628211))
  (return 0))

;; Number of the row that starts with the C string name, among n rows `stride` bytes apart, or -1. The search starts after the
;; row it found last, because a module looks its kernels up in one order.
(static-i64 found 0)
(def trace_find ((rows (ptr u8)) (stride i64) (n i64) (name (ptr u8))) -> i64
  (let ((tries i64 0) (row i64 (static-get found)) (i i64 0))
    (while (< tries n)
      (set! row (if (>= (+ row 1) n) 0 (+ row 1)))
      (set! i 0)
      (while (and (= (ptr-load-u8 rows (+ (* row stride) i)) (ptr-load-u8 name i)) (!= (ptr-load-u8 name i) 0)) (set! i (+ i 1)))
      (if (= (ptr-load-u8 rows (+ (* row stride) i)) (ptr-load-u8 name i))
        (progn (static-set! found row) (return row)))
      (set! tries (+ tries 1)))
    (return -1)))

;; The digest of the trace, or that of the flags.
(def trace_result ((flags i64)) -> i64
  (return (if (= flags 0) (static-get trace_digest) (static-get flag_digest))))

;; Next 32-bit xorshift word modulo n.
(def trace_random ((n i64)) -> i64
  (let ((x i64 (static-get xorshift)))
    (set! x (bit-and (bit-xor x (shl x 13)) 0xffffffff))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 0xffffffff))
    (static-set! xorshift x)
    (return (urem x n))))
