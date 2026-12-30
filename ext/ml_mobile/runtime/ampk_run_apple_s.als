
;;; The device model and OS build of an Apple host, unless a test sets them.
(extern-c sysctl ((name (ptr u8)) (out i64) (size (ptr u64 mut)) (new i64) (new_size i64)) -> i32 "sysctlbyname")
(const-cstr model-key "hw.machine") ; @ios
(const-cstr model-key "hw.model") ; @macos
(const-cstr build-key "kern.osversion")
(def- probe-id ((key (slice u8)) (out (slice u8 mut) :borrowed)) -> i64
  (local-buf size 8)
  (put-u64! size 0 63)
  (let* ((at i64 (run-at out 0)) (rc i64 (sysctl key at size 0 0)) (n i64 (load-u64 size 0)))
    (put! out (if (and (= rc 0) (u< n 64)) n 0) 0)
    (return at)))
;; The strings stay in the caller's dev and os, 64 bytes each, so calls share nothing.
(def- host-ids ((env (slice u8 mut) :borrowed) (dev (slice u8 mut) :borrowed) (os (slice u8 mut) :borrowed)) -> i64
  (if (= (bit-or (field-get RunHooks has_override_entry env 0)
                 (bit-or (load-u64 env (offsetof RunHooks device_model)) (load-u64 env (offsetof RunHooks os_build)))) 0)
    (progn
      (put-u64! env (offsetof RunHooks device_model) (call-leaf probe-id model-key dev))
      (put-u64! env (offsetof RunHooks os_build) (call-leaf probe-id build-key os))))
  (return 0))
