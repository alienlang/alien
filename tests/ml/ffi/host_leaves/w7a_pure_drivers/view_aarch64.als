;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/view_aarch64.als -- PqView by value for probe.als on AArch64, where the C ABI
;;; passes the address of a copy for a record of more than 16 bytes. No check uses a view again, so it is its own copy.

(extern-leaf pq_emit_x "w7a_pq_emit_dense" ((ty i64) (view i64) (proj i64) (start i64) (n i64) (out i64) (stride i64)) -> i64)

;; Calls the dense emitter and returns its C bool, which is only the low byte.
(def- emit_dense ((ty i64) (view i64) (proj i64) (start i64) (n i64) (out i64) (stride i64)) -> i64
  (return (bit-and (call-leaf pq_emit_x ty view proj start n out stride) 255)))
