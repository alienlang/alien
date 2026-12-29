;;; tests/ml/ffi/host_leaves/w7a_pure_drivers/view_x86_64.als -- PqView by value for probe.als on x86-64, where the C ABI
;;; copies a record of 72 bytes to the stack. The other six arguments fill the registers, so its nine words follow them.

(extern-leaf pq_emit_x "w7a_pq_emit_dense" ((ty i64) (proj i64) (start i64) (n i64) (out i64) (stride i64) (v0 i64) (v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64) (v8 i64)) -> i64)

;; Calls the dense emitter and returns its C bool, which is only the low byte.
(def- emit_dense ((ty i64) (view i64) (proj i64) (start i64) (n i64) (out i64) (stride i64)) -> i64
  (return
    (bit-and
      (call-leaf pq_emit_x ty proj start n out stride
        (call-leaf w view 0) (call-leaf w view 1) (call-leaf w view 2) (call-leaf w view 3) (call-leaf w view 4)
        (call-leaf w view 5) (call-leaf w view 6) (call-leaf w view 7) (call-leaf w view 8))
      255)))
