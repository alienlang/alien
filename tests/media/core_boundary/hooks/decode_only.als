;;; tests/media/core_boundary/hooks/decode_only.als -- Names the profile of an amm_core.c built with AMM_PROFILE=0, and stands
;;; in for the two functions which that build doesn't have. Nothing may call them there, so each one traps.

(def cb_profile () -> i64 (return 0))

(static-buf empty 1)
;; Traps on an index past the end.
(def- unreachable ((i i64)) -> i64 (return (at empty i)))

(def amm_host_alloc_meta ((ctx c-ptr) (slot i64) (n i64)) -> c-ptr (call-leaf unreachable 1) (return 0))
(def amm_test_set_fail_meta_slot ((slot i32)) -> void (call-leaf unreachable 1))
