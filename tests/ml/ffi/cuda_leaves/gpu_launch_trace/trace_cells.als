;;; tests/ml/ffi/cuda_leaves/gpu_launch_trace/trace_cells.als -- Zeroed memory for the state of the launch trace drivers. The
;;; table that the runner generates (table-src in runtime_fns.aln) hands out its address.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir.

(static-buf trace_cells 4194304 :align 64 :export)

;; Size of the memory in bytes.
(def trace_cells_size () -> i64 (return (len trace_cells)))
