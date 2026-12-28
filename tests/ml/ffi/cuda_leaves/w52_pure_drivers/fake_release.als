;;; The context release of fake_libcuda.als, linked only into the complete library.

(def cu_device_primary_ctx_release ((dev i64)) -> i64 (attrs (link-name "cuDevicePrimaryCtxRelease")) (return 0))
