;;; Simulator-only SDK entry. Normal builds do not import the projection.

(extern-c run-projection () -> i32 "am_sdk_run_projection")

;; The live probe can replace views, so the caller must look them up again.
(def- sdk-vtable () -> i64 (return 0))
(def- sdk-smoke-check () -> i64 (return (if (= (run-projection) 0) 1 -1)))

;; Use the same launch and scroll code as the shipping app.
(def am_touch_sdk_main ((argc i64) (argv c-ptr)) -> i64
  (return (call-leaf sdk-start argc argv)))
