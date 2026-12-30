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

;; The variables of the SDK that touch_kit_symbols.als names. test_touch_kit_ios.aln gives them their C names with --defsym, and start of the double
;; gives them their values: the stack block's class is 4242, the queue and the timer's type are known by their address, and the host's class is made in its word.
(static-i64 kit_v1 0 :export)
(static-i64 kit_v2 4242 :export)
(static-i64 kit_v3 0 :export)
(static-i64 kit_v4 0 :export)
(static-i64 kit_v5 0 :export)
(static-i64 kit_v6 0 :export)
(static-i64 kit_v7 0 :export)
(static-i64 kit_v8 0 :export)
(static-i64 kit_v9 0 :export)
(static-i64 kit_v10 0 :export)
(static-i64 kit_v11 0 :export)
(static-i64 kit_v12 0 :export)
(extern-data v0 "objc_msgSend")
(extern-data v1 "_dispatch_main_q")
(extern-data v2 "_NSConcreteStackBlock")
(extern-data v3 "_dispatch_source_type_timer")
(extern-data v4 "OBJC_CLASS_$_AMUIKitViewController")
(extern-data v5 "kSecClass")
(extern-data v6 "kSecClassGenericPassword")
(extern-data v7 "kSecAttrService")
(extern-data v8 "kSecAttrAccount")
(extern-data v9 "kSecValueData")
(extern-data v10 "kSecAttrAccessible")
(extern-data v11 "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly")
(extern-data v12 "kCFAllocatorNull")
;; The address of variable i by its C name, which is what word i of touch_kit_symbols.als has to be.
(def kit_var ((i i64)) -> i64
  (return (cond ((= i 0) (extern-addr v0)) ((= i 1) (extern-addr v1)) ((= i 2) (extern-addr v2)) ((= i 3) (extern-addr v3)) ((= i 4) (extern-addr v4))
                ((= i 5) (extern-addr v5)) ((= i 6) (extern-addr v6)) ((= i 7) (extern-addr v7)) ((= i 8) (extern-addr v8)) ((= i 9) (extern-addr v9))
                ((= i 10) (extern-addr v10)) ((= i 11) (extern-addr v11)) (t (extern-addr v12)))))
;; The Kit's calls of am_touch_kit_s_sym come here. An image with a host of its own has another word 4, which kit_image sets.
(extern-c real_symbol ((i i64)) -> i64 "am_touch_kit_s_sym")
(static-i64 image-host 0)
(def kit_image ((c i64)) -> i64 (static-set! image-host c) (return c))
(def kit_symbol ((i i64)) -> i64 (return (if (and (= i 4) (!= (static-get image-host) 0)) (static-get image-host) (real_symbol i))))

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
