;;; Thread bodies of train_driver.aln. Threads that the driver starts are native ones, on which hosted Alien code does not
;;; run. Each takes the address of a block of 64-bit words: the engine handle, its result, and for the second body the ids of
;;; a buffer and a memory statistic.

(extern-leaf c_self "pthread_self" () -> i64)
(extern-leaf c_cancel "pthread_cancel" ((thread i64)) -> i64)
(extern-leaf c_testcancel "pthread_testcancel" () -> i64)
(extern-leaf destroy "at_ffi_destroy" ((h i64)) -> i64)
(extern-leaf buffer_capacity "at_ffi_window_buf_cap" ((h i64) (field i64)) -> i64)
(extern-leaf vram_stat "at_ffi_vram_stat" ((h i64) (field i64)) -> i64)
(extern-leaf sync_engine "at_ffi_sync" ((h i64)) -> i64)

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- word ((block i64) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ block (* 8 i))) (return (ptr-load-u64 p z))))
(def- finish ((block i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ block 8)) (ptr-put-u64! p z v) (return 0)))

;; Destroys the engine. Word 1 is the status.
(def- destroy_body ((block i64)) -> i64
  (return (call-leaf finish block (call-leaf destroy (call-leaf word block 0)))))

;; Asks for a capacity and a statistic and drains the engine while a cancellation of this thread is pending. Word 1 says
;; whether all three worked.
(def- cancel_body ((block i64)) -> i64
  (let ((h i64 (call-leaf word block 0)) (capacity i64 0) (bytes i64 0) (rc i64 0))
    (call-leaf c_cancel (call-leaf c_self))
    (set! capacity (call-leaf buffer_capacity h (call-leaf word block 2)))
    (set! bytes (call-leaf vram_stat h (call-leaf word block 3)))
    (set! rc (call-leaf sync_engine h))
    (call-leaf finish block (if (and (> capacity 0) (> bytes 0) (= rc 0)) 1 0))
    (call-leaf c_testcancel)
    (return 0)))

(const-ptr-table bodies ((leaf-addr destroy_body) (leaf-addr cancel_body)))
;; Address of thread body i for pthread_create.
(def train_thread_body ((i i64)) -> i64 (return (table-ref bodies i)))
