;;; tests/touch/leaf_s/helpers/jni_sync_fault.als -- One-time synchronization setup
;;; failure, in a fresh process per failure because pthread_once only runs once.
;;; The linker wraps pthread_once, pthread_mutex_init, pthread_key_create, and
;;; pthread_mutex_destroy into the leaves below; argv[1] picks which setup call
;;; fails (o, m, or k). The pristine bridge core object under test must then fail
;;; every call closed while destroying each rejected fresh app exactly once, and
;;; destroying nothing else. A key failure also destroys the mutex just made.
;;;
;;; Compile with --alien-s --allow-extern-c --allow-static-mut -O2 --verify-ir.

(extern-c real_once "__real_pthread_once" ((oo i64) (ff i64)) -> i32)
(extern-c real_mutex_init "__real_pthread_mutex_init" ((mm i64) (aa i64)) -> i32)
(extern-c real_key_create "__real_pthread_key_create" ((kk i64) (dd i64)) -> i32)
(extern-c real_mutex_destroy "__real_pthread_mutex_destroy" ((mm i64)) -> i32)
(extern-c c_write "write" ((fd i64) (pp (ptr u8)) (nn i64)) -> i64)
(extern-c slot_transition "slot_transition" ((hh i64) (op i64) (appo i64) (idxo i64)) -> i64)
(extern-c slots_lock "am_jni_b_slots_lock" () -> i64)

;; The chosen failure (ASCII o/m/k) and the destroy record.
(static-i64 mode 0)
(static-i64 destroys 0)
(static-i64 mutex_destroys 0)
(static-i64 last_destroyed 0)
(static-buf apps 64 :align 8)
(const-ptr-table app-addrs ((static-addr apps)))

;; One fake app address in the static block.
(def- app ((kk i64)) -> i64 (return (+ (table-ref app-addrs 0) kk)))
(def- w32 ((xx i64)) -> i64 (return (sar (shl xx 32) 32)))

;; The wrapped setup calls. Each setup call fails with EAGAIN (11) only in its
;; mode and otherwise runs the real call, so the others still succeed for real;
;; the destroy wrapper always runs the real call and counts it.
(def wrap_pthread_once ((oo i64) (ff i64)) -> i64
  (return (if (= (static-get mode) 111) 11 (call-leaf w32 (real_once oo ff)))))
(def wrap_pthread_mutex_init ((mm i64) (aa i64)) -> i64
  (return (if (= (static-get mode) 109) 11 (call-leaf w32 (real_mutex_init mm aa)))))
(def wrap_pthread_key_create ((kk i64) (dd i64)) -> i64
  (return (if (= (static-get mode) 107) 11 (call-leaf w32 (real_key_create kk dd)))))

(def wrap_pthread_mutex_destroy ((mm i64)) -> i64
  (static-set! mutex_destroys (+ (static-get mutex_destroys) 1))
  (return (call-leaf w32 (real_mutex_destroy mm))))

;; The only runtime symbol the core object needs.
(def am_app_destroy ((aa i64)) -> i64
  (static-set! last_destroyed aa)
  (static-set! destroys (+ (static-get destroys) 1))
  (return 0))

;; Typed views for reading argv and the out word in the static block.
(def- words ((aa i64)) -> (values (ptr u64) i64) (return (values aa 0)))
(def- bytes-at ((aa i64)) -> (values (ptr u8) i64) (return (values aa 0)))
(def- out-word () -> i64 (return (load-u64 apps 32)))
(def- put-out ((vv i64)) -> i64 (put-u64! apps 32 vv) (return 0))

;; Reject two fresh apps, one null install, a non-install call, and the registry
;; lock. Only the two apps may be destroyed, each exactly once and in order. The
;; non-install call hands in a stale out word, which must come back cleared, and
;; only the key failure may have destroyed a mutex.
(def jni_sync_main ((argc i64) (argv i64)) -> i32
  (if (< argc 2) (return 90))
  (let-mv ((pp (ptr u64)) (zz i64)) (call-leaf words argv)
    (let-mv ((qq (ptr u8)) (ww i64)) (call-leaf bytes-at (ptr-load-u64 pp 1))
      (static-set! mode (ptr-load-u8 qq ww))))
  (if (= (static-get mode) 0) (return 91))
  (if (!= (slot_transition (call-leaf app 0) 7 0 0) 0) (return 1))
  (if (or (!= (static-get destroys) 1) (!= (static-get last_destroyed) (call-leaf app 0))) (return 2))
  (if (!= (slot_transition (call-leaf app 16) 7 0 0) 0) (return 3))
  (if (or (!= (static-get destroys) 2) (!= (static-get last_destroyed) (call-leaf app 16))) (return 4))
  (if (!= (slot_transition 0 7 0 0) 0) (return 5))
  (call-leaf put-out 123456789)
  (if (!= (slot_transition 12345 0 (call-leaf app 32) 0) -1) (return 6))
  (if (!= (call-leaf out-word) 0) (return 9))
  (if (!= (slots_lock) 0) (return 7))
  (if (!= (static-get destroys) 2) (return 8))
  (if (!= (static-get mutex_destroys) (if (= (static-get mode) 107) 1 0)) (return 10))
  (c_write 1 (bytes "JNI_SYNC_OK\n") 12)
  (return 0))
