;;; One request to the in-process runtime on a thread of its own, for ffi/shared_callers/m14_qdecode_ffi_leak_cabi_test.aln.
;;; The body is Typed Alien-S because a foreign thread has no Alien heap.

(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((th i64) (ret i64)) -> i64)
;; alien_ml_ffi_rpc, under a name that the linker gives it, because a leaf cannot import a name of the ML library.
(extern-leaf ffi_rpc "worker_rpc" ((st i64) (cmd i64) (n i64) (out i64) (cap i64) (got i64)) -> i64)

;; Arguments of the call, its status, and the thread.
(struct-layout Job (st u64) (cmd u64) (cmd_len u64) (out u64) (cap u64) (got u64) (status u64) (thread u64))

;; View of an address as 64-bit words, then a load and a store.
(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- rd ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (ptr-load-u64 p z))))
(def- wr ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (ptr-put-u64! p z v) (return 0)))

;; Thread body: makes the call of job j and keeps its int status.
(def- body ((j i64)) -> i64
  (return (call-leaf wr (+ j (offsetof Job status))
            (bit-and 0xffffffff
              (call-leaf ffi_rpc (call-leaf rd (+ j (offsetof Job st))) (call-leaf rd (+ j (offsetof Job cmd)))
                         (call-leaf rd (+ j (offsetof Job cmd_len))) (call-leaf rd (+ j (offsetof Job out)))
                         (call-leaf rd (+ j (offsetof Job cap))) (call-leaf rd (+ j (offsetof Job got))))))))
(const-ptr-table bodies ((leaf-addr body)))

;; Runs job j on a new thread and waits until that has ended. Returns 0, or the status of the thread call that failed.
(def rpc_on_thread ((j i64)) -> i64
  (let ((rc i64 (bit-and 0xffffffff (call-leaf t_create (+ j (offsetof Job thread)) 0 (table-ref bodies 0) j))))
    (if (!= rc 0) (return rc))
    (return (bit-and 0xffffffff (call-leaf t_join (call-leaf rd (+ j (offsetof Job thread))) 0)))))
