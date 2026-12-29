;;; tests/otel/lib_hosts/rollback_host.als -- Native host whose first alien_lib_init fails, because host_fail_init tells the library
;;; to overflow its stack. The second one must find the runtime as clean as at the start.

(extern-leaf lib_init "c_alien_lib_init" () -> i32)
(extern-leaf lib_thread_detach "c_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "c_alien_lib_shutdown" () -> i32)
(extern-leaf rb_check () -> i64)

(static-i64 fail 1)

;; What the library asks while it starts.
(def host_fail_init () -> i64 (return (static-get fail)))

;; Entry of the program. Returns 0, or the number of the first check that failed.
(def host_main () -> i32
  (if (= (call-leaf lib_init) 0) (return 1))
  (static-set! fail 0)
  (if (!= (call-leaf lib_init) 0) (return 2))
  (if (!= (call-leaf rb_check) 1) (return 3))
  (if (!= (call-leaf lib_thread_detach) 0) (return 4))
  (if (!= (call-leaf lib_shutdown) 0) (return 5))
  (return 0))
