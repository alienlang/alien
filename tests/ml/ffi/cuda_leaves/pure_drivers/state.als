;;; tests/ml/ffi/cuda_leaves/pure_drivers/state.als -- The one block of mutable memory of the ETBE driver, 2 MiB of zeros. The
;;; other modules lay it out and reach it by address (drv_state in base.als).

(static-buf state 2097152 :align 4096)
(static-data addrs (array u64 1) ((static-addr state)) :ro)
(def drv_state () -> i64 (return (table-ref addrs 0)))
