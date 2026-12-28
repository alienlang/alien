;;; C ABI imports specific to the app targets. Common imports come from host_c.als.

(extern-c app-main ((argc i32) (argv c-ptr) (principal i64) (delegate i64)) -> i32 "UIApplicationMain")
(extern-c sdk-host-link () -> i64 "am_sdk_s_uikit_host")
(extern-c sdk-queue () -> i64 "am_sdk_s_main_queue")
(extern-c sdk-slab ((i i64)) -> i64 "am_sdk_s_slab")
(extern-c dispose-class ((c i64)) -> void "objc_disposeClassPair")
(extern-c app-home () -> i64 "NSHomeDirectory")
(extern-c app-now () -> f64 "CACurrentMediaTime")
(extern-c app-puts ((text (ptr u8))) -> i32 "puts")
(extern-c app-flush ((file i64)) -> i32 "fflush")
(extern-c app-visible-step ((state i64) (rect i64) (alpha f64) (flags i64)) -> i64 "am_uikit_s_visible_step")
(extern-c app-sort ((samples (ptr f64 mut)) (n i64)) -> i64 "am_uikit_s_sort_samples")
;; Integer fixed-point fields keep the wire format locale-independent. The two fixed
;; arguments are the slice (lowered to a pointer and capacity) and the format.
(extern-c app-format ((out (slice u8 mut)) (fmt (ptr u8)) (warm i64) (runs i64) (turns i64) (accepted i64)
  (p50 i64) (p50frac i64) (p95 i64) (p95frac i64) (p99 i64) (p99frac i64)) -> i32 "snprintf" :variadic 2)
