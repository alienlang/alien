;;; Entry shared by the empty and rooted Apple -dead_strip footprint links.

;; Use the platform C entry ABI without linking an Alien runtime into the measurement.
(def ampk_footprint_main ((argc i64)) -> i64
  (return (if (= (bit-and argc 0xffffffff) 0) 1 0)))
