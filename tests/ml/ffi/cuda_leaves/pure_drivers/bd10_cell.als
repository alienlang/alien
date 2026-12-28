;;; tests/ml/ffi/cuda_leaves/pure_drivers/bd10_cell.als -- Address of the state of the BD10 driver, for the fake driver
;;; functions that C calls without a user pointer.

(static-i64 cell 0)
(def bd10_cell_set ((p i64)) -> i64 (static-set! cell p) (return p))
(def bd10_cell_get () -> i64 (return (static-get cell)))
