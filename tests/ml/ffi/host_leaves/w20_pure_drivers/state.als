;;; tests/ml/ffi/host_leaves/w20_pure_drivers/state.als -- The one block of mutable memory of a host leaf driver, 2 MiB of
;;; zeros. The other parts lay it out and reach it by address (drv_state in base.als).

(static-buf state 2097152 :align 64)
(static-data addrs (array u64 1) ((static-addr state)) :ro)
(def drv_state () -> i64 (return (table-ref addrs 0)))
