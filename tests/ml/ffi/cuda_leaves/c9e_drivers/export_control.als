;;; The one public function of the shared library that m18_c9e_pass2_cuda_dist_fs_test.aln links to look for leaked leaf
;;; symbols. It calls a leaf, so the linker must resolve one and keep it hidden.

(extern-leaf dma_order "c9e_dma_order" ((capturing i64) (recording i64) (previous i64) (done i64)) -> i64)

(def ml_probe_control () -> i64 (return (call-leaf dma_order 1 1 0 0)))
