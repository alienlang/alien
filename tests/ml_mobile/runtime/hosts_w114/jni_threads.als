;;; The foreign threads of rt_jni_test.aln --adversarial, the JVM functions that they are given, and the two runtime calls that
;;; the bridge makes through this file. A real pthread cannot enter Alien's GC runtime, so none of this does.
;;; Conditions impose the schedule, not sleeps: the threads take turns by phase, and the worker stops inside a real prefill
;;; until the test has tried to close and to use the same model.

(extern-leaf mutex_lock "pthread_mutex_lock" ((mu i64)) -> i32)
(extern-leaf mutex_unlock "pthread_mutex_unlock" ((mu i64)) -> i32)
(extern-leaf cond_wait "pthread_cond_wait" ((cv i64) (mu i64)) -> i32)
(extern-leaf cond_broadcast "pthread_cond_broadcast" ((cv i64)) -> i32)
(extern-leaf real_prefill "ampk_prefill" ((m i64) (tokens i64) (n i64) (err i64)) -> i32)
(extern-leaf real_close "ampk_close" ((m i64)) -> i64)
(extern-leaf native_append "Java_com_alienlang_ampk_Ampk_nativeAppend" ((env i64) (cls i64) (h i64) (token i64)) -> i32)
(extern-leaf native_reset "Java_com_alienlang_ampk_Ampk_nativeReset" ((env i64) (cls i64) (h i64) (keep i64)) -> i32)
(extern-leaf native_prefill "Java_com_alienlang_ampk_Ampk_nativePrefill" ((env i64) (cls i64) (h i64) (buf i64) (n i64)) -> i32)
(extern-leaf native_last_error "Java_com_alienlang_ampk_Ampk_nativeLastError" ((env i64) (cls i64)) -> i64)

;; Shared by all threads and guarded by its mutex: whether prefill stops (gate), has stopped (entered) and may go on (go).
;; The pthread slots are as large as mlm_abi_pins.aln allows.
(struct-layout Shared (mutex (array u64 8)) (condvar (array u64 8)) (phase u32) (gate u32) (entered u32) (go u32) (closes u32))

;; One thread. It starts with its own JNIEnv, so the address of the record is the environment. buf is a direct buffer.
(struct-layout Thread (table u64) (text (array u8 160)) (handle u64) (bad u32) (rc i32) (buf_at u64) (buf_len u64))

;; The address of the Shared record, or 0 while no test of the threads runs. The bridge's other tests pass through here too.
(static-i64 shared_at 0)

;; Views of a raw address.
(def- words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- longs ((addr i64)) -> (values (ptr u64) i64) (return (values addr 0)))
(def- bytes_at ((addr i64)) -> (values (ptr u8 mut) i64) (return (values addr 0)))

(def- lock () -> i64 (return (call-leaf mutex_lock (static-get shared_at))))
(def- unlock () -> i64 (return (call-leaf mutex_unlock (static-get shared_at))))
(def- wait_change () -> i64
  (return (call-leaf cond_wait (+ (static-get shared_at) (offsetof Shared condvar)) (static-get shared_at))))
(def- announce () -> i64 (return (call-leaf cond_broadcast (+ (static-get shared_at) (offsetof Shared condvar)))))

;; Read or write one u32 of the shared record.
(def- get ((off i64)) -> i64
  (let-mv ((w (ptr u32 mut)) (unused i64)) (call-leaf words (static-get shared_at))
    (return (ptr-load-u32 w (shr off 2)))))
(def- set ((off i64) (v i64)) -> i64
  (let-mv ((w (ptr u32 mut)) (unused i64)) (call-leaf words (static-get shared_at))
    (ptr-put-u32! w (shr off 2) v)
    (return 0)))

;; Wait until the threads have reached phase p.
(def- wait_phase ((p i64)) -> i64
  (call-leaf lock)
  (while (< (call-leaf get (offsetof Shared phase)) p) (call-leaf wait_change))
  (return (call-leaf unlock)))

;; Move on to phase p. The phase never goes back.
(def aj_signal ((p i64)) -> i64
  (call-leaf lock)
  (if (< (call-leaf get (offsetof Shared phase)) p) (call-leaf set (offsetof Shared phase) p))
  (call-leaf announce)
  (return (call-leaf unlock)))

;; Use the zeroed record at addr, whose mutex and condition the caller has initialized. 0 ends the test.
(def aj_install ((addr i64)) -> i64 (static-set! shared_at addr) (return 0))

;; Make the next prefill stop, wait until it has, let it go on, and stop no later one.
(def aj_gate ((on i64)) -> i64
  (call-leaf lock)
  (call-leaf set (offsetof Shared gate) on)
  (return (call-leaf unlock)))
(def aj_await_entered () -> i64
  (call-leaf lock)
  (while (= (call-leaf get (offsetof Shared entered)) 0) (call-leaf wait_change))
  (return (call-leaf unlock)))
(def aj_release () -> i64
  (call-leaf lock)
  (call-leaf set (offsetof Shared go) 1)
  (call-leaf announce)
  (return (call-leaf unlock)))

;; How many models the bridge has closed.
(def aj_closes () -> i64
  (call-leaf lock)
  (let ((n i64 (call-leaf get (offsetof Shared closes)))) (call-leaf unlock) (return n)))

;; The ampk_prefill and ampk_close of the bridge.
(def aj_prefill ((m i64) (tokens i64) (n i64) (err i64)) -> i32
  (if (= (static-get shared_at) 0) (return (call-leaf real_prefill m tokens n err)))
  (call-leaf lock)
  (if (and (!= (call-leaf get (offsetof Shared gate)) 0) (= (call-leaf get (offsetof Shared entered)) 0))
    (progn
      (call-leaf set (offsetof Shared entered) 1)
      (call-leaf announce)
      (while (= (call-leaf get (offsetof Shared go)) 0) (call-leaf wait_change))))
  (call-leaf unlock)
  (return (call-leaf real_prefill m tokens n err)))
(def aj_close ((m i64)) -> i64
  (if (= (static-get shared_at) 0) (return (call-leaf real_close m)))
  (call-leaf lock)
  (call-leaf set (offsetof Shared closes) (+ (call-leaf get (offsetof Shared closes)) 1))
  (call-leaf unlock)
  (return (call-leaf real_close m)))

;; NewStringUTF: copy at most 159 bytes into the environment's own record.
(def- new_string ((env i64) (src i64)) -> i64
  (let-mv ((from (ptr u8 mut)) (unused i64)) (call-leaf bytes_at src)
    (let-mv ((to (ptr u8 mut)) (unused2 i64)) (call-leaf bytes_at (+ env (offsetof Thread text)))
      (let ((i i64 0))
        (while (and (< i 159) (!= (ptr-load-u8 from i) 0))
          (ptr-put-u8! to i (ptr-load-u8 from i))
          (set! i (+ i 1)))
        (ptr-put-u8! to i 0)
        (return (+ env (offsetof Thread text)))))))

;; ExceptionCheck, GetDirectBufferAddress and GetDirectBufferCapacity. A buffer is its address and its length.
(def- no_exception ((env i64)) -> i64 (return 0))
(def- buffer_address ((env i64) (buf i64)) -> i64
  (let-mv ((p (ptr u64)) (unused i64)) (call-leaf longs buf) (return (ptr-load-u64 p 0))))
(def- buffer_length ((env i64) (buf i64)) -> i64
  (let-mv ((p (ptr u64)) (unused i64)) (call-leaf longs buf) (return (ptr-load-u64 p 1))))

(const-bytes invalid-handle "invalid handle")
(const-bytes invalid-prefill "invalid prefill args")

;; Whether nativeLastError gives this environment exactly the text `want`, or no text for n = 0.
(def- last_is ((env i64) (want (slice u8)) (n i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (unused i64)) (call-leaf bytes_at (call-leaf native_last_error env 0))
    (let ((i i64 0))
      (if (> n (len want)) (return 0))
      (while (< i n)
        (if (!= (ptr-load-u8 p i) (at want i)) (return 0))
        (set! i (+ i 1)))
      (return (if (= (ptr-load-u8 p n) 0) 1 0)))))

;; Record a check that failed.
(def- expect ((env i64) (ok i64)) -> i64
  (let-mv ((w (ptr u32 mut)) (unused i64)) (call-leaf words env)
    (if (= ok 0) (ptr-put-u32! w (shr (offsetof Thread bad) 2) 1))
    (return 0)))

(def- handle_of ((env i64)) -> i64
  (let-mv ((p (ptr u64)) (unused i64)) (call-leaf longs env) (return (ptr-load-u64 p (shr (offsetof Thread handle) 3)))))

;; Thread A fails first, keeps its text while B fails, and clears it with a call that succeeds.
(def- thread_a ((env i64)) -> i64
  (call-leaf expect env (if (= (call-leaf native_append env 0 0 0) 1) 1 0))
  (call-leaf expect env (call-leaf last_is env invalid-handle 14))
  (call-leaf aj_signal 1)
  (call-leaf wait_phase 2)
  (call-leaf expect env (call-leaf last_is env invalid-handle 14))
  (call-leaf expect env (if (= (call-leaf native_reset env 0 (call-leaf handle_of env) 0) 0) 1 0))
  (call-leaf expect env (call-leaf last_is env invalid-handle 0))
  (call-leaf aj_signal 3)
  (call-leaf wait_phase 4)
  (return 0))

;; Thread B starts without a text, fails in its own way, and keeps that text after A has cleared its own.
(def- thread_b ((env i64)) -> i64
  (call-leaf wait_phase 1)
  (call-leaf expect env (call-leaf last_is env invalid-prefill 0))
  (call-leaf expect env (if (= (call-leaf native_prefill env 0 (call-leaf handle_of env) 0 1) 1) 1 0))
  (call-leaf expect env (call-leaf last_is env invalid-prefill 20))
  (call-leaf aj_signal 2)
  (call-leaf wait_phase 3)
  (call-leaf expect env (call-leaf last_is env invalid-prefill 20))
  (call-leaf aj_signal 4)
  (return 0))

;; The worker prefills three tokens and holds the model's lease while it is stopped.
(def- worker ((env i64)) -> i64
  (let ((rc i64 (call-leaf native_prefill env 0 (call-leaf handle_of env) (+ env (offsetof Thread buf_at)) 3)))
    (let-mv ((w (ptr u32 mut)) (unused i64)) (call-leaf words env)
      (ptr-put-u32! w (shr (offsetof Thread rc) 2) (bit-and rc 0xffffffff)))
    (call-leaf expect env (call-leaf last_is env invalid-handle 0))
    (return 0)))

;; Addresses for the JVM table and pthread_create, by number: the four JVM functions in the order above, then A, B, worker.
(static-data entries (array u64 7)
  ((leaf-addr new_string) (leaf-addr no_exception) (leaf-addr buffer_address) (leaf-addr buffer_length)
   (leaf-addr thread_a) (leaf-addr thread_b) (leaf-addr worker)) :ro)
(def aj_entry ((i i64)) -> u64 (return (table-ref entries i)))
