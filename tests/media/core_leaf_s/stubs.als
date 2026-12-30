;;; tests/media/core_leaf_s/stubs.als -- What the pthread host calls when core_leaf_s_test.aln links it without the Alien media library: an
;;; empty runtime that counts its teardowns, and a native entry with one fixed result per command.
;;;
;;; The host calls these from its worker thread, so they are leaves with atomic words and not Alien functions. The library keeps
;;; its public symbols public here, which is why the build has no --hidden.

(static-i64 teardowns 0 :atomic)
(static-i64 fail_init 0 :atomic)
(static-buf empty_text 1)
(static-data addresses (array u64 1) ((static-addr empty_text)) :ro)

;; Makes the runtime refuse to start, and counts teardown calls.
(def amm_stub_fail_init () -> void (static-atomic-store! fail_init 1))
(def amm_stub_teardowns () -> i32 (return (static-atomic-load teardowns)))

(def amm_alien_lib_init () -> i32 (return (static-atomic-load fail_init)))
(def amm_alien_lib_thread_detach () -> i32 (static-atomic-xadd! teardowns 1) (return 0))
(def amm_alien_lib_shutdown () -> i32 (static-atomic-xadd! teardowns 1) (return 0))
(def amm_alien_last_error () -> c-ptr (return (table-ref addresses 0)))
(def amm_profile_level () -> i64 (return 1))

(def amm_native_execute ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64
  (if (= kind 1) (return 1))
  (if (= kind 2) (return -4))
  (if (= kind 3) (return -6))
  (if (= kind 4) (return -1))
  (return -2))
