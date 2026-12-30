;;; Native pool ABI and host services. ampk_pool_s.als owns the slab, scheduling and synchronization predicates.
;;; This unit owns the pthread objects after the slab and translates the verified leaf's operations to native calls.

(def xa-mlm-pool-host-common ()
  '(
    ;; Parameters are the words of the platform ABI, so an address is an i64 unless it is that of a stack buffer.
    (extern-c attr-init ((attr i64)) -> i32 "pthread_attr_init")
    (extern-c stack-size ((attr i64) (bytes i64)) -> i32 "pthread_attr_setstacksize")
    (extern-c attr-destroy ((attr i64)) -> i32 "pthread_attr_destroy")
    (extern-c thread-create ((thread i64) (attr i64) (entry (c-fn ((arg i64)) -> i64)) (arg i64)) -> i32 "pthread_create")
    (extern-c thread-join ((thread i64) (result i64)) -> i32 "pthread_join")
    (extern-c fenv-enter ((saved i64)) -> void "ampk_fenv_enter")
    (extern-c fenv-leave ((saved i64)) -> void "ampk_fenv_leave")
    (extern-c c-clock ((clock i32) (ts (ptr i64 mut))) -> i32 "clock_gettime")
    ;; The verified leaves of ampk_pool_s.als take the slab as its address and size.
    (extern-c state-init ((slab i64) (size i64) (attr (ptr u64 mut)) (n i64) (stack i64) (flags i64) (used i64) (base i64))
      -> i64 "ampk_pool_init_s")
    (extern-c state-run ((slab i64) (size i64) (total i64) (fn i64) (ctx i64) (dyn i64) (base i64)) -> i64 "ampk_pool_run_s")
    (extern-c state-worker ((slab i64) (size i64) (tid i64) (base i64) (env (ptr u64 mut))) -> i64 "ampk_pool_worker_s")
    (extern-c state-destroy ((slab i64) (size i64) (base i64)) -> i64 "ampk_pool_destroy_s")
    (extern-c state-record ((slab i64) (size i64) (tid i64) (addr i64)) -> i64 "ampk_pool_record_s")
    (extern-c state-stack ((slab i64) (size i64)) -> i64 "ampk_pool_stack_s")

    ;; The errno of this thread. The loop of ampk_open_api_s.als reads it too.
    (def ampk_host_errno () -> i64 (return (ptr-load-i32 (c-errno) 0)))

    ;; Call a pool task of ampk_model.par_run. A function pointer has to come from memory, so its address goes through a stack slot.
    (struct-layout Task (f (c-fn ((ctx i64) (tid u32) (begin u32) (end u32)) -> i32)))
    (def- run-task ((fn i64) (ctx i64) (tid i64) (range i64)) -> i64
      (let ((word i64 fn))
        (return (call-fn-ptr (field-get Task f (ptr-cast (ptr-cast (slot-addr word) (ptr void)) (ptr Task)))
                  ctx tid (bit-and range 4294967295) (shr range 32)))))

    ;; ABI literals are executable leaves so probes read the same values as native dispatch.
    (def- slab-bytes () -> i64 (return 5568))
    (def- cpu-offset () -> i64 (return 448))
    (def- freq-offset () -> i64 (return 1472))
    (def- mask-offset () -> i64 (return 5440))
    (def- mutex-offset () -> i64 (return 6072))
    (def- cond-bytes () -> i64 (return 48))
    (def- interrupted () -> i64 (return 4))
    (def- close-on-exec () -> i64 (return 524288))
    (def- futex-wait () -> i64 (return 128))
    (def- futex-wake () -> i64 (return 129))

    ;; pthread_create starts a worker here with its argument in the slab: the pool and the worker index. The stack buffer keeps
    ;; the FP state that the thread began with.
    (def- ampk_pool_thread ((arg i64)) -> i64
      (let ((v (slice u8) (slice-from-addr arg 16)))
        (let ((pool i64 (load-u64 v 0)) (tid i64 (load-u64 v 8)))
          (alloca-fixed env (array u64 2)
            (state-worker pool (call-leaf slab-bytes) tid pool env))))
      (return 0))

    ;; pthread_t is one word on every supported host. It starts immediately after the 64-byte-aligned slab.
    (def- thread-slot ((base i64) (i i64)) -> i64 (return (+ base (+ (call-leaf slab-bytes) (shl i 3)))))
    (def- join ((slot i64)) -> i64
      (let ((v (slice u8) (slice-from-addr slot 8))) (return (thread-join (load-u64 v 0) 0))))
    (def- clock-ns () -> i64
      (alloca-fixed ts (array i64 2)
        (if (!= (c-clock (call-leaf monotonic) ts) 0) (return 0))
        (return (+ (* (ptr-load-i64 ts 0) 1000000000) (ptr-load-i64 ts 1)))))

    ;; Keep this six-word, signed-return ABI unchanged: it is the verified object's only external call.
    (def ampk_pool_host ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (cond
        ((= op 6) (return (call-leaf run-task a b c d)))
        ((= op 1) (return (attr-init a)))
        ((= op 2) (return (stack-size a b)))
        ((= op 3) (return (attr-destroy a)))
        ((= op 4) (return (thread-create (call-leaf thread-slot base a) b (leaf-addr ampk_pool_thread) c)))
        ((= op 5) (return (call-leaf join (call-leaf thread-slot base a))))
        ((= op 7) (fenv-enter a) (return 0))
        ((= op 8) (fenv-leave a) (return 0))
        ((= op 9) (return (call-leaf clock-ns)))
        ;; x86-64 pauses in the verified object. On AArch64 this call is the pause: YIELD does nothing on a core without SMT.
        ((= op 21) (return 0)))
      (return (call-leaf host-os base op a b c d)))

    ;; The allocator still sees the original, rounded native slab size, or zero for one thread.
    (def ampk_pool_struct_bytes ((n u32)) -> i64 (return (if (> n 1) (call-leaf pool-bytes) 0)))

    ;; Supply the writable attribute scratch for exactly the duration of the verified init leaf.
    (def ampk_pool_init ((p i64) (n u32) (stack i64) (unpinned i32) (used i64)) -> i32
      (alloca-fixed attr (array u64 8)
        (return (state-init p (if (= p 0) 0 (call-leaf slab-bytes)) attr n stack (if (= unpinned 0) 0 1) used p))))

    ;; The two dispatch wrappers differ only in the guided-chunking bit.
    (def- run ((p i64) (n i64) (fn i64) (ctx i64) (dyn i64)) -> i64
      (return (state-run p (if (= p 0) 0 (call-leaf slab-bytes)) n fn ctx dyn p)))
    (def ampk_pool_run ((p i64) (n u32) (fn i64) (ctx i64)) -> i32 (return (call-leaf run p n fn ctx 0)))
    (def ampk_pool_run_dyn ((p i64) (n u32) (fn i64) (ctx i64)) -> i32 (return (call-leaf run p n fn ctx 1)))

    ;; An absent pool has no resources or stack watermark.
    (def ampk_pool_destroy ((p i64)) -> void
      (if (!= p 0) (state-destroy p (call-leaf slab-bytes) p)) (return))
    (def ampk_pool_record_sp ((p i64) (tid u32) (addr i64)) -> void
      (if (!= p 0) (state-record p (call-leaf slab-bytes) tid addr)) (return))
    (def ampk_pool_max_stack_used ((p i64)) -> u32
      (return (if (= p 0) 0 (state-stack p (call-leaf slab-bytes)))))))

;; Linux/Android keep only pthread handles beyond the slab and use the kernel's private futex queues.
(def xa-mlm-pool-host-futex ()
  '(
    (extern-c get-affinity ((pid i32) (size i64) (mask i64)) -> i32 "sched_getaffinity")
    (extern-c set-affinity ((pid i32) (size i64) (mask i64)) -> i32 "sched_setaffinity")
    (extern-c c-open ((path i64) (flags i32)) -> i32 "open" :variadic 2)
    (extern-c c-read ((fd i32) (text i64) (size i64)) -> i64 "read")
    (extern-c c-close ((fd i32)) -> i32 "close")
    (extern-c c-futex ((number i64) (addr i64) (op i64) (val i64) (timeout i64) (addr2 i64) (val3 i64)) -> i64 "syscall" :variadic 1)
    (extern-c parse-u64 ((text i64) (size i64) (from i64) (mode i64) (out i64) (out_size i64)) -> i64 "ampk_open_parse_u64")
    (extern-c collect-cpus ((mask i64) (mask_size i64) (cpus i64) (cpus_size i64) (limit i64) (most i64)) -> i64
      "ampk_pool_e3_collect_cpus")
    (extern-c fmt-sysfs ((path i64) (path_size i64) (suffix (slice u8)) (cpu i64)) -> i64 "ampk_pool_e3_fmt_sysfs")
    (extern-c select-tiers ((cpus i64) (cpus_size i64) (freqs i64) (freqs_size i64) (mask i64) (mask_size i64) (threads i64)) -> i64
      "ampk_pool_e3_select_big_tiers")

    (def- pool-bytes () -> i64 (return 6080))

    ;; Retry an interrupted read, always close the descriptor, and reject a missing/zero/invalid metric.
    (def- read-metric ((path i64) (text i64) (out i64)) -> i64
      (let ((fd i64 (c-open path (call-leaf close-on-exec))) (n i64 0))
        (if (< fd 0) (return 0))
        (while (= 1 1)
          (set! n (c-read fd text 31))
          (if (or (>= n 0) (!= (call-leaf ampk_host_errno) (call-leaf interrupted))) (break)))
        (c-close fd)
        (if (<= n 0) (return 0))
        (if (= (parse-u64 text n 0 0 out 8) 0) (return 0))
        (let ((v (slice u8) (slice-from-addr out 8))) (return (if (= (load-u64 v 0) 0) 0 1)))))

    ;; Write the path of a CPU's metric.
    (def- metric-path ((path i64) (metric i64) (cpu i64)) -> i64
      (return (cond ((= metric 0) (fmt-sysfs path 80 (bytes "/cpufreq/cpuinfo_max_freq") cpu))
                    ((= metric 1) (fmt-sysfs path 80 (bytes "/cpufreq/scaling_max_freq") cpu))
                    (else (fmt-sysfs path 80 (bytes "/cpu_capacity") cpu)))))

    ;; The last futex argument and both optional pointer arguments are zero for the two private operations.
    (def- host-os ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (return (cond
                ((or (= op 16) (= op 17)) (c-futex (call-leaf futex-number) (+ base a) (if (= op 16) (call-leaf futex-wait) (call-leaf futex-wake)) b 0 0 0))
                ((= op 18) (get-affinity 0 b a))
                ((= op 19) (set-affinity 0 b a))
                ((= op 20) (call-leaf read-metric a b c))
                ((= op 22) (collect-cpus a 128 b c 1024 d))
                ((= op 23) (call-leaf metric-path a b d))
                ((= op 25) (select-tiers (+ base (call-leaf cpu-offset)) (shl a 2) (+ base (call-leaf freq-offset)) (shl a 3)
                             (+ base (call-leaf mask-offset)) 128 b))
                (else 0))))))

;; The POSIX path parks on separate condition variables for work and completion.
(def xa-mlm-pool-host-posix ()
  '(
    (extern-c mutex-init ((mutex i64) (attr i64)) -> i32 "pthread_mutex_init")
    (extern-c mutex-destroy ((mutex i64)) -> i32 "pthread_mutex_destroy")
    (extern-c mutex-lock ((mutex i64)) -> i32 "pthread_mutex_lock")
    (extern-c mutex-unlock ((mutex i64)) -> i32 "pthread_mutex_unlock")
    (extern-c cond-init ((condvar i64) (attr i64)) -> i32 "pthread_cond_init")
    (extern-c cond-destroy ((condvar i64)) -> i32 "pthread_cond_destroy")
    (extern-c cond-wait ((condvar i64) (mutex i64)) -> i32 "pthread_cond_wait")
    (extern-c cond-signal ((condvar i64)) -> i32 "pthread_cond_signal")
    (extern-c cond-broadcast ((condvar i64)) -> i32 "pthread_cond_broadcast")
    (extern-c c-sysconf ((name i32)) -> i64 "sysconf")

    ;; Pair the completion signal with the coordinator's predicate check before it sleeps.
    (def- signal-done ((mutex i64) (done i64)) -> i64
      (mutex-lock mutex)
      (let ((rc i64 (cond-signal done)))
        (mutex-unlock mutex)
        (return rc)))

    ;; Only the coordinator broadcasts work, under the mutex it acquired through operation 14.
    (def- host-os ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (let* ((mutex i64 (+ base (call-leaf mutex-offset))) (work i64 (+ mutex (call-leaf mutex-bytes))) (done i64 (+ work (call-leaf cond-bytes)))
             (condvar i64 (if (= a 0) work done)))
        (return (cond
                  ((= op 10) (mutex-init mutex 0))
                  ((= op 11) (mutex-destroy mutex))
                  ((= op 12) (cond-init condvar 0))
                  ((= op 13) (cond-destroy condvar))
                  ((= op 14) (mutex-lock mutex))
                  ((= op 15) (mutex-unlock mutex))
                  ((= op 16) (cond-wait (if (= a 64) work done) mutex))
                  ((= op 17) (if (= a 64) (cond-broadcast work)
                               (call-leaf signal-done mutex done)))
                  ((= op 18) (c-sysconf (call-leaf online-cpus)))
                  ((= op 19) (call-leaf worker-qos))
                  (else 0)))))))

;; Darwin LP64 pthread storage and OS constants match pthread.h, time.h, unistd.h and pthread/qos.h.
(def xa-mlm-pool-host-darwin ()
  '((extern-c c-qos ((class u32) (priority i32)) -> i32 "pthread_set_qos_class_self_np")
    (extern-c c-errno () -> (ptr i32) "__error")
    (def- pool-bytes () -> i64 (return 6272))
    (def- mutex-bytes () -> i64 (return 64))
    (def- online-cpus () -> i64 (return 58))
    (def- monotonic () -> i64 (return 6))
    (def- worker-qos () -> i64 (return (c-qos 33 0)))))

;; Linux and Android use the same clock in the futex and forced-POSIX variants.
(def xa-mlm-pool-host-linux ()
  '((def- monotonic () -> i64 (return 1))
    (def- worker-qos () -> i64 (return 0))))

(def xa-mlm-pool-host-posix-x64 ()
  '((def- pool-bytes () -> i64 (return 6208)) (def- mutex-bytes () -> i64 (return 40))))
(def xa-mlm-pool-host-posix-a64 ()
  '((def- pool-bytes () -> i64 (return 6272)) (def- mutex-bytes () -> i64 (return 48))))

;; Each C library has its own name for the address of errno and its own number for _SC_NPROCESSORS_ONLN.
(def xa-mlm-pool-host-glibc ()
  '((extern-c c-errno () -> (ptr i32) "__errno_location")
    (def- online-cpus () -> i64 (return 84))))
(def xa-mlm-pool-host-bionic ()
  '((extern-c c-errno () -> (ptr i32) "__errno")
    (def- online-cpus () -> i64 (return 97))))

(def xa-mlm-pool-host-futex-x64 () '((def- futex-number () -> i64 (return 202))))
(def xa-mlm-pool-host-futex-a64 () '((def- futex-number () -> i64 (return 98))))
