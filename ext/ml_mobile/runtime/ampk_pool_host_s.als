;;; Native pool ABI and host services. ampk_pool_s.als owns the slab, scheduling and synchronization predicates.
;;; This unit owns the pthread objects after the slab and translates the verified leaf's operations to native calls.

(def xa-mlm-pool-host-common ()
  '(
    (extern-leaf ampk_pool_call ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (fn i64)) -> i64)
    (extern-leaf ampk_pool_call_buf ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64)
                                    (scratch (slice u8 mut)) (fn i64)) -> i64)
    (extern-leaf ampk_pool_task ((fn i64) (ctx i64) (tid i64) (range i64)) -> i64)
    (extern-data attr-init "pthread_attr_init")
    (extern-data stack-size "pthread_attr_setstacksize")
    (extern-data attr-destroy "pthread_attr_destroy")
    (extern-data thread-create "pthread_create")
    (extern-data thread-join "pthread_join")
    (extern-data thread-entry "ampk_pool_thread")
    (extern-data fenv-enter "ampk_fenv_enter")
    (extern-data fenv-leave "ampk_fenv_leave")
    (extern-data c-clock "clock_gettime")
    (extern-data state-init "ampk_pool_init_s")
    (extern-data state-run "ampk_pool_run_s")
    (extern-data state-destroy "ampk_pool_destroy_s")
    (extern-data state-record "ampk_pool_record_s")
    (extern-data state-stack "ampk_pool_stack_s")

    ;; Forward up to four words in the platform integer ABI; extract int results where their sign matters.
    (def- call4 ((fn i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (return (call-leaf ampk_pool_call a b c d 0 0 0 fn)))
    (def- signed-int ((v i64)) -> i64 (return (sar (shl v 32) 32)))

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

    ;; pthread_t is one word on every supported host. It starts immediately after the 64-byte-aligned slab.
    (def- thread-slot ((base i64) (i i64)) -> i64 (return (+ base (+ (call-leaf slab-bytes) (shl i 3)))))
    (def- clock-ns () -> i64
      (local-buf ts 16)
      (if (!= (call-leaf signed-int (call-leaf ampk_pool_call_buf (call-leaf monotonic) -1 0 0 0 0 ts
                                     (extern-addr c-clock))) 0) (return 0))
      (return (+ (* (load-u64 ts 0) 1000000000) (load-u64 ts 8))))

    ;; Keep this six-word, signed-return ABI unchanged: it is the verified object's only external call.
    (def ampk_pool_host ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (cond
        ((= op 6) (return (call-leaf ampk_pool_task a b c d)))
        ((= op 1) (return (call-leaf signed-int (call-leaf call4 (extern-addr attr-init) a 0 0 0))))
        ((= op 2) (return (call-leaf signed-int (call-leaf call4 (extern-addr stack-size) a b 0 0))))
        ((= op 3) (return (call-leaf signed-int (call-leaf call4 (extern-addr attr-destroy) a 0 0 0))))
        ((= op 4) (return (call-leaf signed-int (call-leaf call4 (extern-addr thread-create)
                                                  (call-leaf thread-slot base a) b (extern-addr thread-entry) c))))
        ((= op 5) (let ((slot (slice u8) (slice-from-addr (call-leaf thread-slot base a) 8)))
                    (return (call-leaf signed-int (call-leaf call4 (extern-addr thread-join) (load-u64 slot 0) 0 0 0)))))
        ((or (= op 7) (= op 8)) (call-leaf call4 (if (= op 7) (extern-addr fenv-enter) (extern-addr fenv-leave)) a 0 0 0)
                                   (return 0))
        ((= op 9) (return (call-leaf clock-ns)))
        ((= op 21) (return (call-leaf spin-yield))))
      (return (call-leaf host-os base op a b c d)))

    ;; The allocator still sees the original, rounded native slab size, or zero for one thread.
    (def ampk_pool_struct_bytes ((n u32)) -> i64 (return (if (> n 1) (call-leaf pool-bytes) 0)))

    ;; Supply the writable attribute scratch for exactly the duration of the verified init leaf.
    (def ampk_pool_init ((p i64) (n u32) (stack i64) (unpinned i32) (used i64)) -> i32
      (local-buf attr 64)
      (return (call-leaf ampk_pool_call_buf p (if (= p 0) 0 (call-leaf slab-bytes)) n stack (if (= unpinned 0) 0 1) used attr
                (extern-addr state-init))))

    ;; The two dispatch wrappers differ only in the guided-chunking bit.
    (def- run ((p i64) (n i64) (fn i64) (ctx i64) (dyn i64)) -> i64
      (return (call-leaf ampk_pool_call p (if (= p 0) 0 (call-leaf slab-bytes)) n fn ctx dyn p (extern-addr state-run))))
    (def ampk_pool_run ((p i64) (n u32) (fn i64) (ctx i64)) -> i32 (return (call-leaf run p n fn ctx 0)))
    (def ampk_pool_run_dyn ((p i64) (n u32) (fn i64) (ctx i64)) -> i32 (return (call-leaf run p n fn ctx 1)))

    ;; An absent pool has no resources or stack watermark.
    (def ampk_pool_destroy ((p i64)) -> void
      (if (!= p 0) (call-leaf call4 (extern-addr state-destroy) p (call-leaf slab-bytes) p 0)) (return))
    (def ampk_pool_record_sp ((p i64) (tid u32) (addr i64)) -> void
      (if (!= p 0) (call-leaf call4 (extern-addr state-record) p (call-leaf slab-bytes) tid addr)) (return))
    (def ampk_pool_max_stack_used ((p i64)) -> u32
      (return (if (= p 0) 0 (call-leaf call4 (extern-addr state-stack) p (call-leaf slab-bytes) 0 0))))))

;; Linux/Android keep only pthread handles beyond the slab and use the kernel's private futex queues.
(def xa-mlm-pool-host-futex ()
  '(
    (extern-data c-syscall "syscall")
    (extern-data get-affinity "sched_getaffinity")
    (extern-data set-affinity "sched_setaffinity")
    (extern-data c-open "open")
    (extern-data c-read "read")
    (extern-data c-close "close")
    (extern-data parse-u64 "ampk_open_parse_u64")
    (extern-data collect-cpus "ampk_pool_e3_collect_cpus")
    (extern-data fmt-sysfs "ampk_pool_e3_fmt_sysfs")
    (extern-data select-tiers "ampk_pool_e3_select_big_tiers")
    (const-bytes suffixes "/cpufreq/cpuinfo_max_freq/cpufreq/scaling_max_freq/cpu_capacity")
    (const-ptr-table suffix-addr ((const-addr suffixes)))

    (def- pool-bytes () -> i64 (return 6080))

    ;; Retry an interrupted read, always close the descriptor, and reject a missing/zero/invalid metric.
    (def- read-metric ((path i64) (text i64) (out i64)) -> i64
      (let ((fd i64 (call-leaf signed-int (call-leaf call4 (extern-addr c-open) path (call-leaf close-on-exec) 0 0))) (n i64 0))
        (if (< fd 0) (return 0))
        (while (= 1 1)
          (set! n (call-leaf call4 (extern-addr c-read) fd text 31 0))
          (if (or (>= n 0) (!= (call-leaf host-errno) (call-leaf interrupted))) (break)))
        (call-leaf call4 (extern-addr c-close) fd 0 0 0)
        (if (<= n 0) (return 0))
        (if (= (call-leaf ampk_pool_call text n 0 0 out 8 0 (extern-addr parse-u64)) 0) (return 0))
        (let ((v (slice u8) (slice-from-addr out 8))) (return (if (= (load-u64 v 0) 0) 0 1)))))

    ;; The last futex argument and both optional pointer arguments are zero for the two private operations.
    (def- host-os ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (return (cond
                ((or (= op 16) (= op 17)) (call-leaf futex (+ base a) (if (= op 16) (call-leaf futex-wait) (call-leaf futex-wake)) b))
                ((= op 18) (call-leaf signed-int (call-leaf call4 (extern-addr get-affinity) 0 b a 0)))
                ((= op 19) (call-leaf signed-int (call-leaf call4 (extern-addr set-affinity) 0 b a 0)))
                ((= op 20) (call-leaf read-metric a b c))
                ((= op 22) (call-leaf ampk_pool_call a 128 b c 1024 d 0 (extern-addr collect-cpus)))
                ((= op 23) (call-leaf ampk_pool_call a 80 (+ (table-ref suffix-addr 0) (* 25 b))
                             (if (= b 2) 13 25) d 0 0 (extern-addr fmt-sysfs)))
                ((= op 25) (call-leaf ampk_pool_call (+ base (call-leaf cpu-offset)) (shl a 2) (+ base (call-leaf freq-offset)) (shl a 3)
                             (+ base (call-leaf mask-offset)) 128 b (extern-addr select-tiers)))
                (else 0))))))

;; The POSIX path parks on separate condition variables for work and completion.
(def xa-mlm-pool-host-posix ()
  '(
    (extern-data mutex-init "pthread_mutex_init")
    (extern-data mutex-destroy "pthread_mutex_destroy")
    (extern-data mutex-lock "pthread_mutex_lock")
    (extern-data mutex-unlock "pthread_mutex_unlock")
    (extern-data cond-init "pthread_cond_init")
    (extern-data cond-destroy "pthread_cond_destroy")
    (extern-data cond-wait "pthread_cond_wait")
    (extern-data cond-signal "pthread_cond_signal")
    (extern-data cond-broadcast "pthread_cond_broadcast")
    (extern-data c-sysconf "sysconf")

    ;; Pair the completion signal with the coordinator's predicate check before it sleeps.
    (def- signal-done ((mutex i64) (done i64)) -> i64
      (call-leaf call4 (extern-addr mutex-lock) mutex 0 0 0)
      (let ((rc i64 (call-leaf signed-int (call-leaf call4 (extern-addr cond-signal) done 0 0 0))))
        (call-leaf call4 (extern-addr mutex-unlock) mutex 0 0 0)
        (return rc)))

    ;; Only the coordinator broadcasts work, under the mutex it acquired through operation 14.
    (def- host-os ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
      (let* ((mutex i64 (+ base (call-leaf mutex-offset))) (work i64 (+ mutex (call-leaf mutex-bytes))) (done i64 (+ work (call-leaf cond-bytes)))
             (condvar i64 (if (= a 0) work done)))
        (return (cond
                  ((= op 10) (call-leaf signed-int (call-leaf call4 (extern-addr mutex-init) mutex 0 0 0)))
                  ((= op 11) (call-leaf signed-int (call-leaf call4 (extern-addr mutex-destroy) mutex 0 0 0)))
                  ((= op 12) (call-leaf signed-int (call-leaf call4 (extern-addr cond-init) condvar 0 0 0)))
                  ((= op 13) (call-leaf signed-int (call-leaf call4 (extern-addr cond-destroy) condvar 0 0 0)))
                  ((= op 14) (call-leaf signed-int (call-leaf call4 (extern-addr mutex-lock) mutex 0 0 0)))
                  ((= op 15) (call-leaf signed-int (call-leaf call4 (extern-addr mutex-unlock) mutex 0 0 0)))
                  ((= op 16) (call-leaf signed-int (call-leaf call4 (extern-addr cond-wait)
                                                    (if (= a 64) work done) mutex 0 0)))
                  ((= op 17) (if (= a 64) (call-leaf signed-int (call-leaf call4 (extern-addr cond-broadcast) work 0 0 0))
                               (call-leaf signal-done mutex done)))
                  ((= op 18) (call-leaf call4 (extern-addr c-sysconf) (call-leaf online-cpus) 0 0 0))
                  ((= op 19) (call-leaf worker-qos))
                  (else 0)))))))

;; Darwin LP64 pthread storage and OS constants match pthread.h, time.h, unistd.h and pthread/qos.h.
(def xa-mlm-pool-host-darwin ()
  '((extern-data c-qos "pthread_set_qos_class_self_np")
    (def- pool-bytes () -> i64 (return 6272))
    (def- mutex-bytes () -> i64 (return 64))
    (def- online-cpus () -> i64 (return 58))
    (def- monotonic () -> i64 (return 6))
    (def- worker-qos () -> i64 (return (call-leaf signed-int (call-leaf call4 (extern-addr c-qos) 33 0 0 0))))))

;; Linux uses the same clock and sysconf values in the futex and forced-POSIX variants.
(def xa-mlm-pool-host-linux ()
  '((def- monotonic () -> i64 (return 1))
    (def- online-cpus () -> i64 (return 84))
    (def- worker-qos () -> i64 (return 0))))

(def xa-mlm-pool-host-posix-x64 ()
  '((def- pool-bytes () -> i64 (return 6208)) (def- mutex-bytes () -> i64 (return 40))))
(def xa-mlm-pool-host-posix-a64 ()
  '((def- pool-bytes () -> i64 (return 6272)) (def- mutex-bytes () -> i64 (return 48))))

(def xa-mlm-pool-host-glibc ()
  '((extern-data c-errno "__errno_location")))
(def xa-mlm-pool-host-bionic ()
  '((extern-data c-errno "__errno")))
(def xa-mlm-pool-host-errno ()
  '((def- host-errno () -> i64
      (let ((p (slice u8) (slice-from-addr (call-leaf call4 (extern-addr c-errno) 0 0 0 0) 4)))
        (return (load-u32 p 0))))))

;; x86-64's pause is in the verified object; AArch64's YIELD has no Typed Alien-S intrinsic yet.
(def xa-mlm-pool-host-x64 () '((def- spin-yield () -> i64 (return 0))))
(def xa-mlm-pool-host-a64 ()
  '((extern-data c-yield "ampk_pool_yield")
    (def- spin-yield () -> i64 (call-leaf call4 (extern-addr c-yield) 0 0 0 0) (return 0))))

(def xa-mlm-pool-host-futex-x64 ()
  '((def- futex-number () -> i64 (return 202))
    (def- futex ((addr i64) (op i64) (val i64)) -> i64
      (return (call-leaf ampk_pool_call (call-leaf futex-number) addr op val 0 0 0 (extern-addr c-syscall))))))
(def xa-mlm-pool-host-futex-a64 ()
  '((def- futex-number () -> i64 (return 98))
    (def- futex ((addr i64) (op i64) (val i64)) -> i64
      (return (call-leaf ampk_pool_call (call-leaf futex-number) addr op val 0 0 0 (extern-addr c-syscall))))))
