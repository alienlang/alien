;;; bench/leaf_cabi/harness_base.als -- Appended to harness.als for a baseline object, which has no xa_lf_slow_<c-sym>
;;; entries: no forced-slow arm is checked, timed or reported.

(def- new_layout () -> i64 (return 0))
(def- slow_loop ((which i64) (n i64)) -> i64 (return 0))
(def- slow_verify ((buf i64) (out i64) (w32 i64) (ma i64) (mb i64)) -> i64 (return 0))
