;;; The one public function of the objects and libraries in which m18_w8b_cuda_core_fs_test.aln looks for the CUDA core leaves.
;;; It calls a leaf of each module, so its object has a relocation and an undefined symbol for each. Nothing runs it.

(extern-leaf w8b_ck_grid3d_decode ((n i64) (bx i64) (by i64) (out (slice u8 mut))) -> i64)
(extern-leaf w8b_stm_park_grow ((count i64) (cap i64)) -> i64)
(extern-leaf w8b_cg_cu_caps ((cu (slice u8)) (a i64) (b i64)) -> i64)

;; Sum of the three results.
(def w8b_probe_entry ((n i64) (buf (slice u8 mut))) -> i64
  (let ((grid i64 (call-leaf w8b_ck_grid3d_decode n 4 8 buf)) (grown i64 (call-leaf w8b_stm_park_grow n 64)))
    (return (+ (+ grid grown) (call-leaf w8b_cg_cu_caps buf 1 0)))))
