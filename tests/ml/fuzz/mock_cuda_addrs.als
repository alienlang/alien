;;; tests/ml/fuzz/mock_cuda_addrs.als -- Addresses of the driver's state words and of the static variables of
;;; ext/ml/mock_libcuda.c, for the mock CUDA drivers that build_mock_cuda.aln links over it.
;;;
;;; Build: --alien-s --hidden --allow-extern-c, which the compiler doesn't combine with --verify-ir.

(extern-data words "mbx_words")
(extern-data stream "mbx_g_stream")
(extern-data ctx-fault "mbx_g_mock_ctx_fault")
(extern-data capture "mbx_g_capture")
(extern-data capture-invalid "mbx_g_capture_invalid")

;; The driver's state words, the default stream, the planted context fault, the open capture and whether it is invalid.
(def mbx_state () -> i64 (return (extern-addr words)))
(def mbx_stream () -> i64 (return (extern-addr stream)))
(def mbx_ctx_fault () -> i64 (return (extern-addr ctx-fault)))
(def mbx_capture () -> i64 (return (extern-addr capture)))
(def mbx_capture_invalid () -> i64 (return (extern-addr capture-invalid)))
