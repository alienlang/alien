;;; State of the QUANT_MATMUL and Q3 traces that needs wrapping arithmetic or a fixed place: the FNV-1a hash of the trace text, the random
;;; numbers, and words that callbacks share, which may be addresses with any top byte.

(static-i64 hash 0xcbf29ce484222325)
(static-i64 kept 0)
(static-i64 random 1)
(static-buf cells 128 :align 8)

;; Word i, and a new value for it.
(def qmm_cell ((i i64)) -> i64 (return (load-u64 cells (shl i 3))))
(def qmm_cell_set ((i i64) (v i64)) -> i64 (put-u64! cells (shl i 3) v) (return 0))

;; Adds text to the trace.
(def qmm_note ((text (slice u8))) -> i64
  (let ((h i64 (static-get hash)) (i i64 0))
    (while (< i (len text))
      (set! h (* (bit-xor h (at text i)) 1099511628211))
      (set! i (+ i 1)))
    (static-set! hash h)
    (return 0)))

;; The hash of everything since the last call, which starts a new trace.
(def qmm_digest () -> i64
  (let ((h i64 (static-get hash)))
    (static-set! hash 0xcbf29ce484222325)
    (return h)))

;; Remembers the hash, or goes back to the remembered one.
(def qmm_keep () -> i64 (static-set! kept (static-get hash)) (return 0))
(def qmm_go_back () -> i64 (static-set! hash (static-get kept)) (return 0))

;; State of the random numbers, for code that makes many at once.
(def qmm_random_state () -> i64 (return (static-get random)))
;; Starts the random numbers, and the next one below n, from a 32-bit xorshift generator.
(def qmm_seed ((v i64)) -> i64 (static-set! random v) (return 0))
(def qmm_random ((n i64)) -> i64
  (let ((x i64 (static-get random)))
    (set! x (bit-and (bit-xor x (shl x 13)) 0xffffffff))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 0xffffffff))
    (static-set! random x)
    (return (urem x n))))
