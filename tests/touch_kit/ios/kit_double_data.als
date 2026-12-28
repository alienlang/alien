;;; tests/touch_kit/ios/kit_double_data.als -- What the double keeps between calls: the address of the state of kit_double.aln, and a place on a stack.

(static-i64 state 0)
(def kit_state_get () -> i64 (return (static-get state)))
(def kit_state_set ((p i64)) -> i64 (static-set! state p) (return p))
;; The decoder of strings as the Kit calls it here. It notes where a name of a request goes, which is a buffer on the parser's stack.
(static-i64 name-at 0)
(extern-c real_string ((b i64) (n i64) (out i64) (cap i64) (io i64)) -> i64 "am_nsv_string")
(def kit_string ((b i64) (n i64) (out i64) (cap i64) (io i64)) -> i64
  (if (= cap 32) (static-set! name-at out))
  (return (real_string b n out cap io)))
;; That place, and a new value for it.
(def kit_name_at ((p i64)) -> i64 (let ((was i64 (static-get name-at))) (static-set! name-at p) (return was)))

;; objc_sync_enter and objc_sync_exit: one lock for all objects, that its thread can take again. Type 1 is PTHREAD_MUTEX_RECURSIVE of Linux.
(extern-c sync_calloc ((n i64) (size i64)) -> i64 "calloc")
(extern-c sync_attr_init ((a i64)) -> i32 "pthread_mutexattr_init")
(extern-c sync_attr_type ((a i64) (type i32)) -> i32 "pthread_mutexattr_settype")
(extern-c sync_init ((m i64) (a i64)) -> i32 "pthread_mutex_init")
(extern-c sync_lock ((m i64)) -> i32 "pthread_mutex_lock")
(extern-c sync_unlock ((m i64)) -> i32 "pthread_mutex_unlock")
(static-i64 sync-mutex 0)
(static-i64 sync-depth 0)
(def- sync-get () -> i64
  (if (= (static-get sync-mutex) 0)
    (let ((m i64 (sync_calloc 1 128)))
      (sync_attr_init (+ m 64)) (sync_attr_type (+ m 64) 1) (sync_init m (+ m 64))
      (static-set! sync-mutex m)))
  (return (static-get sync-mutex)))
(def objc_sync_enter ((o i64)) -> i64 (sync_lock (call-leaf sync-get)) (static-set! sync-depth (+ (static-get sync-depth) 1)) (return 0))
(def objc_sync_exit ((o i64)) -> i64 (static-set! sync-depth (- (static-get sync-depth) 1)) (sync_unlock (call-leaf sync-get)) (return 0))
;; How many calls are inside.
(def kit_sync_depth () -> i64 (return (static-get sync-depth)))
