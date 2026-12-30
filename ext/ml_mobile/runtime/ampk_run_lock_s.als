
;;; The locks of a hosted target: one around the open of a Metal backend, one around the test hooks.
(extern-c mutex-lock ((mutex i64)) -> i32 "pthread_mutex_lock")
(extern-c mutex-unlock ((mutex i64)) -> i32 "pthread_mutex_unlock")

;; Two static pthread mutexes of at most 64 bytes. Apple's PTHREAD_MUTEX_INITIALIZER starts with a signature, and the one
;; of Linux and Android is zero.
(static-data mutexes (array u8 128) (0xa7 0xab 0xaa 0x32 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0xa7 0xab 0xaa 0x32 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0) :align 16) ; @apple
(static-buf mutexes 128 :align 16) ; @linux
(def- lock ((off i64)) -> i64 (return (mutex-lock (run-at mutexes off))))
(def- unlock ((off i64)) -> i64 (return (mutex-unlock (run-at mutexes off))))
(def ampk_metal_open_lock () -> void (call-leaf lock 0))
(def ampk_metal_open_unlock () -> void (call-leaf unlock 0))
