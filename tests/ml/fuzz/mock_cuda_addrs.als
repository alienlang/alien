;;; tests/ml/fuzz/mock_cuda_addrs.als -- Addresses of the driver's state words and of the state cells of the Pure Alien
;;; mock, for the mock CUDA drivers that build_mock_cuda.aln links over it.
;;;
;;; The mock keeps its state in one heap block, so it hands each cell out through a mbx_*_cell export rather than as a data
;;; symbol. Calling one also settles which block the mock is using, and the address stays good for the life of the process.
;;;
;;; Build: --alien-s --hidden --allow-extern-c, which the compiler doesn't combine with --verify-ir.

(extern-data words "mbx_words")
(extern-leaf stream-cell "mbx_g_stream_cell" () -> i64)
(extern-leaf ctx-fault-cell "mbx_g_mock_ctx_fault_cell" () -> i64)
(extern-leaf capture-cell "mbx_g_capture_cell" () -> i64)
(extern-leaf capture-invalid-cell "mbx_g_capture_invalid_cell" () -> i64)

;; The driver's state words, the default stream, the planted context fault, the open capture and whether it is invalid.
(def mbx_state () -> i64 (return (extern-addr words)))
(def mbx_stream () -> i64 (return (call-leaf stream-cell)))
(def mbx_ctx_fault () -> i64 (return (call-leaf ctx-fault-cell)))
(def mbx_capture () -> i64 (return (call-leaf capture-cell)))
(def mbx_capture_invalid () -> i64 (return (call-leaf capture-invalid-cell)))
