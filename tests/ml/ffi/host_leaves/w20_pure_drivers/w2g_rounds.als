;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_rounds.als -- Buffers of one round of leaf calls. Each has a block of its
;;; exact size, so Memcheck and guard pages see any access past it, and free_round releases them together. G.s has a count and
;;; up to 47 addresses.

(def- keep ((p i64)) -> i64
  (let ((n i64 (call-leaf vec_get (offsetof G s) 0)))
    (if (>= n 47) (call-leaf die (bytes "too many buffers in a round")))
    (call-leaf vec_put (offsetof G s) (+ n 1) p)
    (call-leaf vec_put (offsetof G s) 0 (+ n 1))
    (return p)))
;; An output, whose contents nobody has written yet, and a record of zeros for inputs and for what a leaf updates in place.
(def- room ((n i64)) -> i64 (return (call-leaf keep (call-leaf alloc n))))
(def- zeros ((n i64)) -> i64 (return (call-leaf keep (call-leaf zalloc n))))
(def- free_round () -> i64
  (let ((n i64 (call-leaf vec_get (offsetof G s) 0)))
    (while (> n 0) (call-leaf c_free (call-leaf vec_get (offsetof G s) n)) (set! n (- n 1)))
    (return (call-leaf vec_put (offsetof G s) 0 0))))
