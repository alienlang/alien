;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_trace.als -- Where every byte of an ETBE trace goes. A module of its own, because
;;; the IR verifier follows each chain of calls in a module that has static data, and every fake driver function ends here.

(def etbe_trace_flush () -> i64
  (call-leaf c_write 1 (call-leaf gat (offsetof G out)) (call-leaf gget (offsetof G out_n)))
  (return (call-leaf gset (offsetof G out_n) 0)))
;; Print one byte of a traced case.
(def etbe_trace_show ((c i64)) -> i64
  (if (= (call-leaf gget (offsetof G print)) 0) (return 0))
  (let ((n i64 (call-leaf gget (offsetof G out_n))))
    (call-leaf st8 (call-leaf gat (+ (offsetof G out) n)) c)
    (call-leaf gset (offsetof G out_n) (+ n 1))
    (if (= (+ n 1) (countof G out)) (call-leaf etbe_trace_flush))
    (return 0)))
;; Take one byte into the digest, FNV-1a with 64 bits, and print it.
(def etbe_trace_byte ((c i64)) -> i64
  (call-leaf gset (offsetof G h) (* (bit-xor (call-leaf gget (offsetof G h)) c) 1099511628211))
  (return (call-leaf etbe_trace_show c)))
