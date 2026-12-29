;;; tests/ml/fuzz/mock_cuda_cells.als -- The zeroed state words of a mock CUDA driver: 3 and a table of 4096 streams.
;;; build_mock_cuda.aln links it into the library, and mock_cuda_addrs.als hands out its address.
;;;
;;; Build: --alien-s --hidden --allow-static-mut --verify-ir.

(static-buf mbx_words 32792 :align 64 :export)

;; Size of the words in bytes.
(def mbx_words_size () -> i64 (return (len mbx_words)))
