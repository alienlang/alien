;;; tests/otel/lib_hosts/host_cells.als -- Ten shared words of a native host, atomic because signal handlers and threads use them.
;;; Every host names its own words.

(static-buf cells 80 :align 8)

(def cell_get ((i i64)) -> i64 (return (atomic-load-acq-u64 cells (* i 8))))
(def cell_set ((i i64) (v i64)) -> void
  (atomic-store-rel-u64! cells (* i 8) v)
  (return))
;; Adds one and returns the new value.
(def cell_count ((i i64)) -> i64 (return (+ (atomic-xadd-u64! cells (* i 8) 1) 1)))
