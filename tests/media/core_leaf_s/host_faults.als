;;; tests/media/core_leaf_s/host_faults.als -- Allocation faults and thread bodies for host_fault_driver.aln.
;;;
;;; The suite renames the host's calloc and free to the amm_fault_* pair here. A driver can then fail the Nth
;;; host allocation after a point it chooses, while its own buffers and the leaf keep the real heap. Thread
;;; bodies live here too, because Alien functions don't run on threads a test creates. The driver also
;;; interposes the pthread key functions, so a library it loads has to show the test which destructor it
;;; registered and how often it created or deleted a key, and so the test can fail one publication or deletion.

(static-i64 fail_in 0 :atomic)
(static-i64 dl_done 0 :atomic)
(static-i64 dl_release 0 :atomic)
(static-i64 thread_rc 0 :atomic)
(static-i64 key_creates 0 :atomic)
(static-i64 key_destructor 0 :atomic)
(static-i64 key_deletes 0 :atomic)
(static-i64 key_delete_attempts 0 :atomic)
(static-i64 fail_key_delete 0 :atomic)
(static-i64 fail_setspecific 0 :atomic)
(static-i64 fail_key_create 0 :atomic)
(static-i64 key_create_attempts 0 :atomic)
(static-i64 thread_deletes 0 :atomic)
(static-i64 calloc_calls 0 :atomic)

(extern-c real-calloc ((n u64) (size u64)) -> c-ptr "calloc")
(extern-c real-free ((p c-ptr)) -> void "free")
(extern-c c-yield () -> i32 "sched_yield")
(extern-c sdk-shutdown () -> i32 "amm_shutdown")
(extern-c sdk-encode ((in i64) (n u64) (w u32) (h u32) (pf u32) (fmt u32) (q i64) (lim i64) (out i64) (olen i64))
              -> i32 "amm_encode")
(extern-c sdk-last-error () -> c-ptr "amm_last_error")
(extern-c c-dlsym ((h i64) (sym (ptr u8))) -> (c-fn ((key i64) (destroy i64)) -> i32) "dlsym")
(const-cstr key-create-name "pthread_key_create")
(const-cstr key-delete-name "pthread_key_delete")
(const-cstr setspecific-name "pthread_setspecific")

;; The C library's own pthread_key_create. RTLD_NEXT is -1 on both Linux and Darwin.
(def- real-key-create () -> (c-fn ((key i64) (destroy i64)) -> i32) (return (c-dlsym -1 key-create-name)))

;; Record the destructor a host registers and pass the call on. This has to be a leaf, because a thread the
;; driver creates is usually the one that builds a context.
(def pthread_key_create ((key i64) (destroy i64)) -> i32
  (static-atomic-xadd! key_create_attempts 1)
  (if (= (static-atomic-load fail_key_create) 1)
    (progn (static-atomic-store! fail_key_create 0) (return 11)))
  (static-atomic-store! key_destructor destroy)
  (let ((real (c-fn ((key i64) (destroy i64)) -> i32) (call-leaf real-key-create)))
    (if (ptr-null? real) (return -1))
    (let ((rc i64 (call-fn-ptr real key destroy)))
      (if (= rc 0) (static-atomic-xadd! key_creates 1))
      (return rc))))


;; The C library's own pthread_key_delete.
(def- real-key-delete () -> (c-fn ((key i64) (destroy i64)) -> i32) (return (c-dlsym -1 key-delete-name)))

;; Record one key deletion attempt and pass it on unless the test asked this one to fail with EINVAL. Only a
;; real success counts as a deletion, because a failed attempt mustn't look like balanced ownership.
(def pthread_key_delete ((key i64)) -> i32
  (static-atomic-xadd! key_delete_attempts 1)
  (if (= (static-atomic-load fail_key_delete) 1)
    (progn (static-atomic-store! fail_key_delete 0) (return 22)))
  (let ((real (c-fn ((key i64) (destroy i64)) -> i32) (call-leaf real-key-delete)))
    (if (ptr-null? real) (return -1))
    (let ((rc i64 (call-fn-ptr real key 0)))
      (if (= rc 0) (static-atomic-xadd! key_deletes 1))
      (return rc))))

;; The C library's own pthread_setspecific.
(def- real-setspecific () -> (c-fn ((key i64) (destroy i64)) -> i32) (return (c-dlsym -1 setspecific-name)))

;; Pass a publication on unless the test asked this one to fail with ENOMEM, as a C library does where it
;; can't allocate second-level thread-specific storage for the key.
(def pthread_setspecific ((key i64) (p i64)) -> i32
  (if (= (static-atomic-load fail_setspecific) 1)
    (progn (static-atomic-store! fail_setspecific 0) (return 12)))
  (let ((real (c-fn ((key i64) (destroy i64)) -> i32) (call-leaf real-setspecific)))
    (if (ptr-null? real) (return -1))
    (return (call-fn-ptr real key p))))

;; How many keys hosts in this process created, and the destructor the last one registered.
(def amm_fault_key_creates () -> i64 (return (static-atomic-load key_creates)))
(def amm_fault_key_destructor () -> i64 (return (static-atomic-load key_destructor)))
(def amm_fault_key_deletes () -> i64 (return (static-atomic-load key_deletes)))
(def amm_fault_key_delete_attempts () -> i64 (return (static-atomic-load key_delete_attempts)))
(def amm_fault_thread_deletes () -> i64 (return (static-atomic-load thread_deletes)))
(def amm_fault_fail_key_delete () -> void (static-atomic-store! fail_key_delete 1))
(def amm_fault_fail_setspecific () -> void (static-atomic-store! fail_setspecific 1))
(def amm_fault_fail_key_create () -> void (static-atomic-store! fail_key_create 1))
(def amm_fault_key_create_attempts () -> i64 (return (static-atomic-load key_create_attempts)))
(def amm_fault_calloc_calls () -> i64 (return (static-atomic-load calloc_calls)))

;; Fail the Nth host calloc from now, where 1 is the next one. Zero disables the fault.
(def amm_fault_fail_at ((n i64)) -> void (static-atomic-store! fail_in n))

(def amm_fault_calloc ((n u64) (size u64)) -> c-ptr
  (static-atomic-xadd! calloc_calls 1)
  (let ((left i64 (static-atomic-load fail_in)))
    (if (> left 0)
      (progn
        (static-atomic-store! fail_in (- left 1))
        (if (= left 1) (return 0))))
    (return (real-calloc n size))))

(def amm_fault_free ((p c-ptr)) -> void (real-free p))

;; The result a thread body recorded, and the flags that pace the unload test.
(def amm_fault_thread_rc () -> i64 (return (static-atomic-load thread_rc)))
(def amm_fault_dl_done () -> i64 (return (static-atomic-load dl_done)))
(def amm_fault_dl_release () -> void (static-atomic-store! dl_release 1))

;; Reset the flags that pace one unload round. The thread argument holds the loaded function and buffers.
(def amm_fault_dl_reset () -> void
  (static-atomic-store! dl_done 0)
  (static-atomic-store! dl_release 0))

;; A loaded orientation call: the function dlsym found, then its input and output.
(struct-layout DlCall (fn (c-fn ((in i64) (n u64) (out i64)) -> i32)) (in i64) (out i64))

;; Shut the SDK down on a thread that has no error text yet, after making that allocation fail. The worker
;; must still drain.
(def- shutdown-thread ((arg c-ptr)) -> c-ptr
  (static-atomic-store! fail_in 1)
  (static-atomic-store! thread_rc (sdk-shutdown))
  (return 0))

;; Call into a loaded library, report that this thread holds its error text, then wait to be released. The
;; driver joins this thread before shutdown and unloading, which is the quiescent order the README promises.
(def- dl-thread ((arg c-ptr)) -> c-ptr
  (let ((call (ptr DlCall) (ptr-cast arg (ptr DlCall))))
    (static-atomic-store! thread_rc
                          (call-fn-ptr (field-get DlCall fn call) (field-get DlCall in call) 4
                                       (field-get DlCall out call)))
    (static-atomic-store! dl_done 1)
    (while (= (static-atomic-load dl_release) 0) (c-yield))
    (return 0)))

;; A cold encode call: its input, output slots and somewhere for the diagnostic the thread reads back.
(struct-layout ColdCall (in i64) (enc i64) (elen i64) (text c-ptr))

;; Encode on a thread that has called nothing, with the argument vector allocation failing, then copy the
;; diagnostic before exit. Recording the deletions at that point shows whether the cold slot kept its key alive.
(def- cold-thread ((arg c-ptr)) -> c-ptr
  (let ((call (ptr ColdCall) (ptr-cast arg (ptr ColdCall))))
    (static-atomic-store! fail_in 1)
    (static-atomic-store! thread_rc
                          (sdk-encode (field-get ColdCall in call) 12 2 2 2 1 75 0
                                      (field-get ColdCall enc call) (field-get ColdCall elen call)))
    (let* ((text c-ptr (sdk-last-error)) (i i64 0))
      (while (and (< i 63) (!= (ptr-load-u8 (ptr-cast text (ptr u8 mut)) i) 0))
        (ptr-put-u8! (ptr-cast (field-get ColdCall text call) (ptr u8 mut)) i
                     (ptr-load-u8 (ptr-cast text (ptr u8 mut)) i))
        (set! i (+ i 1))))
    (static-atomic-store! thread_deletes (static-atomic-load key_deletes))
    (return 0)))

(static-data threads (array u64 3) ((leaf-addr shutdown-thread) (leaf-addr dl-thread) (leaf-addr cold-thread)) :ro)

;; Address of thread body i, for pthread_create in the driver.
(def amm_fault_thread_addr ((i i64)) -> c-ptr (return (table-ref threads i)))
