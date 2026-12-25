;;; tests/media/sdk_c_state.als -- Typed Alien-S lock-free atomic context slot for tests/media/sdk_c_driver.aln
;;;
;;; Publishes the DriverCtx pointer between the Pure-Alien driver (sdk_c_driver.aln) and the foreign-pthread
;;; worker library (sdk_c_worker.aln) with C11 release/acquire atomic ordering (and __tsan_atomic64_* hooks when
;;; built with --tsan-atomics), keeping zero GC-managed state shared across pthreads.

(static-i64 g-sdkb-ctx 0 :atomic)

;; Publishes the DriverCtx address with release ordering.
(def sdkb_ctx_ptr_set ((p i64)) -> i64
  (static-atomic-store-rel! g-sdkb-ctx p)
  (return 0))

;; Loads the published DriverCtx address with acquire ordering.
(def sdkb_ctx_ptr_get () -> i64
  (return (static-atomic-load-acq g-sdkb-ctx)))
