;;; Delayed deterministic engine boundary for the joined-record lifetime regression.
(extern-c stub-poll ((fds i64) (n u64) (ms i32)) -> i32 "poll")
(def am_app_step ((app c-ptr) (ev c-ptr) (n u64) (pe c-ptr) (me c-ptr)) -> i32
  (stub-poll 0 0 20)
  (return -20))
(def am_app_commit ((app c-ptr) (token u64)) -> i32 (return -20))
(def am_app_ack_effects ((app c-ptr)) -> i32 (return -20))
(def am_app_destroy ((app c-ptr)) -> void (return))
