;;; AMPK worker scheduling and ownership of the caller-provided pool slab.
;;; The Alien-S host supplies pthread, futex, clock, affinity and FP control through ampk_pool_host.
;;; Cache lines: configuration at 0, generation and job at 64, claims at 128,
;;; work waiters at 192, and completion waiters at 256. Slots begin at 320,
;;; followed by worker arguments at 4416. During init the slots double as affinity scratch. The
;;; chosen 128-byte mask persists at the end of the slab.

(def xa-mlm-pool-common ()
  '(
    (extern-leaf ampk_pool_host ((base i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64)

    (struct-layout Pool
      (threads u32) (created u32) (flags u32) (fast u32)
      (spin_ns u64) (max_stack u32) (pinned u32))
    (struct-layout Job
      (generation u32) (reserved u32) (fn u64) (ctx u64) (plan u64) (total u32) (chunk u32))
    (struct-layout Slot
      (generation u64) (result u64) (anchor u64))

    ;; Common host operations carry at most two payload words.
    (def- host2 ((base i64) (op i64) (a i64) (b i64)) -> i64
      (return (call-leaf ampk_pool_host base op a b 0 0)))
    (def- host1 ((base i64) (op i64) (a i64)) -> i64
      (return (call-leaf host2 base op a 0)))

    ;; Count ready workers during init, then sequence completion wakes during dispatch.
    (def- signal_done ((slab (slice u8 mut)) (base i64)) -> i64
      (slice-sub p slab 0 5568)
      (atomic-xadd-u32! p 256 1 :seq-cst)
      (call-leaf host2 base 17 256 1)
      (return 0))

    ;; Wake every worker parked on the published generation.
    (def- wake_work ((base i64)) -> i64
      (call-leaf sync base 14)
      (call-leaf host2 base 17 64 2147483647)
      (call-leaf sync base 15)
      (return 0))

    ;; All slot indexes come from the validated thread count (at most 64).
    ;; Measure stack depth relative to the pthread entry frame and retain its maximum.
    (def ampk_pool_record_s ((p (slice u8 mut)) (tid i64) (leaf i64)) -> i64
      (if (or (= tid 0) (not (u< tid (field-get Pool threads p 0)))) (return 0))
      (let ((top i64 (field-get Slot anchor p (+ 320 (shl (bit-and tid 63) 6)))))
        (if (= top 0) (return 0))
        (let* ((distance i64 (if (u< top leaf) (- leaf top) (- top leaf)))
               (used i64 (if (u< 4294967295 distance) 4294967295 distance))
               (prev i64 (atomic-load-u32 p (offsetof Pool max_stack) :relaxed)))
          (while (u< prev used)
            (let ((observed i64 (atomic-cas-u32! p (offsetof Pool max_stack) prev used :relaxed)))
              (if (= observed prev) (break))
              (set! prev observed)))))
      (return 0))
    ;; Return the highest published stack watermark.
    (def ampk_pool_stack_s ((p (slice u8))) -> i64
      (return (atomic-load-u32 p (offsetof Pool max_stack) :acquire)))

    ;; The plan packs the initial share and, for static jobs, the remainder.
    ;; Give one extra item to each lower-numbered worker before claiming guided chunks.
    (def- chunks ((slab (slice u8 mut)) (tid i64)) -> i64
      (slice-sub p slab 0 5568)
      (let* ((plan i64 (field-get Job plan p 64))
             (initial i64 (bit-and plan 4294967295))
             (extra i64 (shr plan 32))
             (begin i64 (+ (* tid initial) (if (u< tid extra) tid extra)))
             (end i64 (+ (+ begin initial) (if (u< tid extra) 1 0)))
             (fn i64 (field-get Job fn p 64))
             (ctx i64 (field-get Job ctx p 64))
             (chunk i64 (field-get Job chunk p 64))
             (total i64 (field-get Job total p 64)))
        (while (= 1 1)
          (if (u< begin end)
            (let ((rc i64 (call-leaf ampk_pool_host 0 6 fn ctx tid (bit-or begin (shl end 32)))))
              (if (!= rc 0)
                (progn
                  ;; A cancelled cursor is beyond any u32 total, including after racing adds.
                  (if (!= chunk 0) (atomic-store-u64! p 128 0x4000000000000000 :relaxed))
                  (return rc)))))
          (if (or (= chunk 0) (not (u< (atomic-load-u64 p 128 :relaxed) total))) (break))
          (set! begin (atomic-xadd-u64! p 128 chunk :relaxed))
          (if (not (u< begin total)) (break))
          (set! end (if (u< (- total begin) chunk) total (+ begin chunk))))
        (return 0)))

    ;; Recheck completion after publishing the coordinator's sleep intent.
    (def- advance_done ((slab (slice u8)) (tid i64) (n i64) (gen i64)) -> i64
      (slice-sub p slab 0 5568)
      (while (< tid n)
        (if (!= (atomic-load-u64 p (+ 320 (shl (bit-and tid 63) 6)) :seq-cst) gen) (break))
        (set! tid (+ tid 1)))
      (return tid))

    ;; Follow the same bounded spin budget for work and completion, then sleep.
    (def- spin ((slab (slice u8)) (seen i64) (n i64)) -> i64
      (slice-sub p slab 0 5568)
      (let ((i i64 0) (tid i64 1) (start i64 0) (off i64 384)
            (fast i64 (field-get Pool fast p 0)) (budget i64 (field-get Pool spin_ns p 0)))
        (while (< i 2097152)
          (if (= n 0)
            (if (!= (atomic-load-u32 p 64 :relaxed) seen) (break))
            (while (= (atomic-load-u64 p off :relaxed) seen)
              (set! tid (+ tid 1))
              (if (= tid n) (break))
              (set! off (+ off 64))))
          (if (= tid n) (break))
          (if (>= i fast)
            (progn
              (if (= budget 0) (break))
              (if (= (bit-and i 1023) 0)
                (let ((now i64 (call-leaf host1 0 9 0)))
                  (if (or (= now 0) (u< now start)) (break))
                  (if (= start 0) (set! start now))
                  (if (not (u< (- now start) budget)) (break))))))
          (call-leaf spin_hint i)
          (set! i (+ i 1)))
        (return tid)))

    ;; Announce sleep before the seq-cst reload so dispatch cannot miss a waiter.
    (def- wait_work ((slab (slice u8 mut)) (base i64) (seen i64)) -> i64
      (slice-sub p slab 0 5568)
      (call-leaf spin p seen 0)
      (let ((g i64 (atomic-load-u32 p 64 :acquire)))
        (if (= g seen)
          (progn
            (call-leaf sync base 14)
            (atomic-xadd-u32! p 192 1 :seq-cst)
            (set! g (atomic-load-u32 p 64 :seq-cst))
            (while (= g seen)
              (call-leaf host2 base 16 64 seen)
              (set! g (atomic-load-u32 p 64 :seq-cst)))
            (atomic-xadd-u32! p 192 4294967295 :release)
            (call-leaf sync base 15)))
        (return g)))))

;; Worker startup, job dispatch, and teardown share the scheduling helpers above.
(def xa-mlm-pool-entrypoints ()
  '(
    ;; Fault in the worker's stack pages before publishing readiness. ampk_run.c asserts that the attention
    ;; callback stays within this size.
    (def- touch_stack () -> i64
      (local-buf scratch 16384)
      ;; The buffer is zero-initialized. Keep its deepest byte live for stack preflight.
      (slice-sub last scratch 0 1)
      (secure-wipe! last)
      (return 0))

    ;; Each worker publishes its return code before stamping the slot complete.
    (def ampk_pool_worker_s ((slab (slice u8 mut)) (tid i64) (base i64) (env i64)) -> i64
      (slice-sub p slab 0 5568)
      (slice-sub slot p (+ 320 (shl (bit-and tid 63) 6)) 64)
      (let ((seen i64 0)
            (flags i64 (field-get Pool flags p 0)) (canonical i64 0))
        (field-put! Slot anchor slot 0 env)
        (call-leaf place p base flags)
        (call-leaf touch_stack)
        ;; Reserve two u64 words at byte 32 of this worker's 64-byte slot.
        (set! canonical (+ base (+ 352 (shl (bit-and tid 63) 6))))
        ;; Save the inherited FP state for teardown and capture AMPK's worker state.
        (call-leaf host1 0 7 env)
        (call-leaf host1 0 7 canonical)
        (call-leaf signal_done p base)
        (while (= 1 1)
          (set! seen (call-leaf wait_work p base seen))
          (if (= seen 4294967295) (break))
          ;; Empty static shares return without a callback.
          (field-put! Slot result slot 0 (call-leaf chunks p tid))
          (atomic-store-u64! slot 0 seen :seq-cst)
          ;; Restore private FP state before accepting another job.
          (call-leaf host1 0 8 canonical)
          (if (!= (atomic-load-u32 p 260 :seq-cst) 0)
            (call-leaf signal_done p base)))
        (return (call-leaf host1 0 8 env))))

    ;; Keep the slab live until every launched worker has exited.
    (def- destroy ((slab (slice u8 mut)) (base i64) (created i64)) -> i64
      (slice-sub p slab 0 5568)
      (let ((i i64 0))
        (atomic-store-u32! p 64 4294967295 :seq-cst)
        (call-leaf wake_work base)
        (while (< i created)
          (call-leaf host1 base 5 i)
          (set! i (+ i 1)))
        (call-leaf destroy_sync base 3)
        (put-u64! p 0 0))
      (return 0))

    ;; Initialize the slab, launch workers, and wait for their placement and stack preflight.
    ;; attr is a buffer on the host's stack, so its address needs an argument register on x86-64.
    (def ampk_pool_init_s ((p (slice u8 mut)) (attr i64) (n i64) (stack i64) (flags i64)
                          (used (ptr u32 mut)) (base i64)) -> i64
      (if (<= n 1)
        (progn
          (if (not (ptr-null? used)) (ptr-put-u32! used 0 0))
          (return 0)))
      (if (or (slice-null? p) (< (len p) 5568) (> n 64) (!= (bit-and base 63) 0) (u< stack 65536)) (return 1))
      (let* ((layout i64 (call-leaf cpu_layout p base n flags))
             (available i64 (bit-and layout 4294967295)))
        ;; Clear policy and worker state, preserving the affinity mask.
        (slice-memset! p 0 0 5440)
        (put-u64! p 24 (bit-and layout -4294967296))
        (put-u64! p 0 n)
        (put-u64! p 8 (bit-or flags (shl (if (> n available) 32 2048) 32)))
        (if (<= n available) (field-put! Pool spin_ns p 0 250000)))
      (if (!= (call-leaf start_sync base) 0) (return 3))
      (let ((i i64 0) (workers i64 (- n 1)))
        (if (= (call-leaf host1 base 1 attr) 0)
          (progn
            (if (= (call-leaf host2 base 2 attr stack) 0)
              (while (< i workers)
                (let ((off i64 (+ 4416 (shl (bit-and i 63) 4))))
                  (put-u64! p off base)
                  (put-u64! p (+ off 8) (+ i 1))
                  (if (!= (call-leaf ampk_pool_host base 4 i attr (+ base off) 0) 0) (break)))
                (set! i (+ i 1))))
            (call-leaf host1 base 3 attr)))
        (put-u64! p 0 (bit-or n (shl i 32)))
        (if (< i workers)
          (progn (call-leaf destroy p base i) (return 3)))
        (call-leaf sync base 14)
        (while (= 1 1)
          (let ((seq i64 (atomic-load-u32 p 256 :seq-cst)))
            (if (>= seq workers) (break))
            (call-leaf host2 base 16 256 seq)))
        (call-leaf sync base 15))
      (if (not (ptr-null? used)) (ptr-put-u32! used 0 (call-leaf ampk_pool_stack_s p)))
      (return 0))

    ;; Execute the caller's share, then gather the ordered worker results.
    (def ampk_pool_run_s ((slab (slice u8 mut)) (total i64) (fn i64) (ctx i64) (dyn i64) (base i64)) -> i64
      (if (= fn 0) (return 1))
      (let ((n i64 (if (= (len slab) 0) 0 (field-get Pool threads slab 0))))
        (if (or (<= n 1) (<= total 1))
          (return (call-leaf ampk_pool_host 0 6 fn ctx 0 (shl total 32))))
        (slice-sub p slab 0 5568)
        (let* ((dynamic i64 (if (and (!= dyn 0) (u< n total)) 1 0))
               (initial i64 (udiv (shr total dynamic) n))
               (assigned i64 (* initial n))
               (rest i64 (- total assigned))
               ;; Keep half the work in initial shares, then use at most two claims
               ;; per participant on average to reduce traffic on the shared cursor.
               (divisor i64 (shl n 1))
               (chunk i64 (if (= dynamic 0) 0 (udiv (+ rest (- divisor 1)) divisor)))
               (extra i64 (if (= dynamic 0) rest 0))
               (gen i64 (+ 1 (atomic-load-u32 p 64 :relaxed))))
          ;; Zero is reserved for startup, and UINT32_MAX for shutdown.
          (if (= gen 4294967295) (set! gen 1))
          (field-put! Job fn p 64 fn)
          (field-put! Job ctx p 64 ctx)
          (field-put! Job plan p 64 (bit-or initial (shl extra 32)))
          (put-u64! p 96 (bit-or total (shl chunk 32)))
          (if (!= chunk 0) (atomic-store-u64! p 128 assigned :relaxed))
          (atomic-store-u32! p 64 gen :seq-cst)
          (if (!= (atomic-load-u32 p 192 :seq-cst) 0)
            (call-leaf wake_work base))
          ;; Reuse the already computed static share for the coordinator.
          (let* ((own i64 (if (= chunk 0)
                           (call-leaf ampk_pool_host 0 6 fn ctx 0 (shl (+ initial (if (= extra 0) 0 1)) 32))
                           (call-leaf chunks p 0)))
                 (tid i64 (call-leaf spin p gen n)))
            (if (< tid n)
              (progn
                (call-leaf sync base 14)
                (atomic-store-u32! p 260 1 :seq-cst)
                (while (= 1 1)
                  (let ((seq i64 (atomic-load-u32 p 256 :seq-cst)))
                    (set! tid (call-leaf advance_done p tid n gen))
                    (if (= tid n) (break))
                    (call-leaf host2 base 16 256 seq)))
                (atomic-store-u32! p 260 0 :release)
                (call-leaf sync base 15)))
            (atomic-fence :acquire)
            (if (!= own 0) (return own)))
          (let ((tid i64 1))
            (while (< tid n)
              (let ((rc i64 (field-get Slot result p (+ 320 (shl (bit-and tid 63) 6)))))
                (if (!= rc 0) (return rc)))
              (set! tid (+ tid 1))))
          (return 0))))

    ;; A one-thread or already-destroyed pool owns no host resources.
    (def ampk_pool_destroy_s ((p (slice u8 mut)) (base i64)) -> i64
      (if (> (field-get Pool threads p 0) 1) (call-leaf destroy p base (field-get Pool created p 0)))
      (return 0))))

;; Linux and Android use futexes and per-thread affinity masks.
(def xa-mlm-pool-futex ()
  '(
    ;; The kernel checks the expected futex value without a user mutex.
    (def- sync ((base i64) (op i64)) -> i64 (return 0))
    (def- start_sync ((base i64)) -> i64 (return 0))
    (def- destroy_sync ((base i64) (count i64)) -> i64 (return 0))
    (def- place ((p (slice u8)) (base i64) (flags i64)) -> i64
      (if (and (= (bit-and flags 1) 0) (!= (field-get Pool pinned p 0) 0))
        (call-leaf ampk_pool_host 0 19 (+ base 5440) 128 0 0))
      (return 0))
    ;; Collect a complete nonuniform sample for the first available CPU metric.
    (def- measure_cpus ((slab (slice u8 mut)) (base i64) (n i64) (metric i64)) -> i64
      (slice-sub p slab 0 5568)
      (let ((i i64 0) (different i64 0)
            (path i64 (+ base 3520)) (text i64 (+ base 3600)))
        (while (< i n)
          (let* ((index i64 (bit-and i 255))
                 (offset i64 (+ 1472 (shl index 3)))
                 (cpu i64 (load-u32 p (+ 448 (shl index 2)))))
            (call-leaf ampk_pool_host 0 23 path metric 0 cpu)
            (if (= (call-leaf ampk_pool_host 0 20 path text (+ base offset) 0) 0)
              (return 0))
            (if (!= (load-u64 p offset) (load-u64 p 1472)) (set! different 1)))
          (set! i (+ i 1)))
        (return different)))

    ;; The low word holds the CPU count. The high word marks a valid affinity mask.
    (def- cpu_layout ((slab (slice u8 mut)) (base i64) (threads i64) (flags i64)) -> i64
      (slice-sub p slab 0 5568)
      (let ((mask i64 (+ base 320)))
        (if (!= (call-leaf host2 0 18 mask 128) 0) (return 1))
        (if (!= (bit-and flags 1) 0) (return (call-leaf host1 0 22 mask)))
        (let ((n i64 (call-leaf ampk_pool_host 0 22 mask (+ base 448) 1024 256))
              (metric i64 0))
          ;; A full scratch list still implies at least 256 online CPUs.
          (if (< n 0) (return 256))
          (if (> n threads)
            (while (< metric 3)
              (if (= (call-leaf measure_cpus p base n metric) 1)
                (return (bit-or n (shl (call-leaf host2 base 25 n threads) 32))))
              (set! metric (+ metric 1))))
          (return n))))))

;; Darwin and other POSIX hosts wait on condition variables under a mutex.
(def xa-mlm-pool-posix ()
  '(
    (def- sync ((base i64) (op i64)) -> i64
      (return (call-leaf host1 base op 0)))
    (def- destroy_sync ((base i64) (count i64)) -> i64
      (while (> count 1)
        (set! count (- count 1))
        (call-leaf host1 base 13 (- count 1)))
      (if (= count 1) (call-leaf host1 base 11 0))
      (return 0))
    (def- start_sync ((base i64)) -> i64
      (if (!= (call-leaf host1 base 10 0) 0) (return 3))
      (let ((index i64 0))
        (while (< index 2)
          (if (!= (call-leaf host1 base 12 index) 0)
            (progn (call-leaf destroy_sync base (+ index 1)) (return 3)))
          (set! index (+ index 1))))
      (return 0))
    (def- cpu_layout ((p (slice u8 mut)) (base i64) (threads i64) (flags i64)) -> i64
      (let ((n i64 (call-leaf host1 0 18 0)))
        (return (if (< n 0) 0 n))))
    (def- place ((p (slice u8)) (base i64) (flags i64)) -> i64
      (if (= (bit-and flags 1) 0) (call-leaf host1 0 19 0))
      (return 0))))

;; Poll briefly before using the x86 pause hint for longer waits.
(def xa-mlm-pool-pause ()
  '((def- spin_hint ((i i64)) -> i64
      (if (>= i 8) (x64-pause))
      (return 0))))

;; AArch64 uses its guarded host YIELD after the initial eight polls.
(def xa-mlm-pool-yield ()
  '((def- spin_hint ((i i64)) -> i64
      (if (and (>= i 8) (= (bit-and i 7) 0))
        (call-leaf ampk_pool_host 0 21 0 0 0 0))
      (return 0))))

;; Other architectures need no special spin instruction.
(def xa-mlm-pool-no-hint ()
  '((def- spin_hint ((i i64)) -> i64 (return 0))))
