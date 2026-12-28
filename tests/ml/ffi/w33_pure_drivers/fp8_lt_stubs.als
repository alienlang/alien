;;; Definitions that ext/ml/rt_cublaslt_fp8.h expects from the rest of the runtime, for the header object that
;;; tests/ml/ffi/m18_fp8_lt_ffi_test.aln compiles on its own. That compile renames rt_* to stub_*. The probe never needs their work: each one refuses.

(def stub_cgraph_mark_failed ((st i64)) -> i64 (return 0))
(def stub_sk_f32_preinit ((st i64)) -> i64 (return 0))
(def stub_sk_gemm_f32 ((st i64) (a i64) (b i64) (c i64) (m i64) (n i64)) -> i64 (return 0))
(def stub_cuda_ensure_plan_recsys_mod ((st i64) (ec i64) (eb i64) (ez i64)) -> i64 (return 0))
(def stub_cr8_silu_inplace ((st i64) (x i64) (n i64) (dt i64) (ec i64) (eb i64)) -> i64 (return 0))
(def stub_streams_capture_count ((st i64)) -> i64 (return 0))
;; CUDA_ERROR_NOT_SUPPORTED, so the header falls back to cuBLASLt.
(def stub_cuda_sm90a_dense_fp8_gemm ((st i64) (a i64) (b i64) (d i64) (sa i64) (sb i64)) -> i64 (return 801))
