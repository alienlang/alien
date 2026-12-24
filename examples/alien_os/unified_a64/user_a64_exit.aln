;;; The service loop is the EL0 entry point. On completion, issue SYS_EXIT with its
;;; result and no stale arguments. A kernel returning from SYS_EXIT must not resume it.
(def a64_user_exit ((status i64)) -> i64
  (let ((rc i64 (a64-svc0 0 status 0 0 0)))
    (while (= 1 1))
    (return rc)))
