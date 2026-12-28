;;; Test-only C ABI for the hosted projection's checks of native app geometry.

;; Use the same visibility walk as the readiness check.
(def am_sdk_sim_visible ((v i64) (window i64)) -> i64
  (let ((mem i64 (c_calloc 1 (sizeof Host))))
    (if (= mem 0) (return 0))
    (let ((h (ptr Host mut) (call-leaf to-host mem)))
      (call-leaf init-geometry h)
      (let ((ok i64 (call-leaf visible-in h v window)))
        (c_free mem)
        (return ok)))))

;; Use the same synchronous turn as the measurement itself.
(def am_sdk_sim_scroll ((v i64) (i i64) (n i64)) -> i64
  (let ((mem i64 (c_calloc 1 (sizeof Host))))
    (if (= mem 0) (return 0))
    (let ((h (ptr Host mut) (call-leaf to-host mem)))
      (call-leaf init-geometry h)
      (if (!= (call-leaf scroller h v) 0) (call-leaf scroll-turn h v i n))
      (c_free mem)
      (return 0))))
