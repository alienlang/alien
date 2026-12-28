;;; State word and digest shared by the fake CUDA callbacks, which receive no user pointer.

(static-i64 state-word 0)

;; Keep the address of the driver's state block.
(def w28_cell_set ((p i64)) -> i64
  (static-set! state-word p)
  (return 0))

;; Address of the driver's state block, or 0 before the driver sets it.
(def w28_cell_get () -> i64 (return (static-get state-word)))

;; View an address as readable bytes.
(def- as_u8p ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; 64-bit FNV-1a of n bytes.
(def w28_fnv1a ((a i64) (n i64)) -> i64
  (let-mv ((p (ptr u8)) (z i64)) (call-leaf as_u8p a)
    (let ((h i64 0xcbf29ce484222325) (i i64 z))
      (while (< i n)
        (set! h (* (bit-xor h (ptr-load-u8 p i)) 1099511628211))
        (set! i (+ i 1)))
      (return h))))
