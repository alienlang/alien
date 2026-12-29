;;; tests/multi_target/ffi/ffi_b_drivers/fa_workers.als -- Zero-GC foreign pthread worker leaves for
;;; ffi_cptr_atomics_test (x86-64 pthreads + freestanding AArch64 MTTCG pthreads; --verify-ir clean).
;;; Calls into the library go through the guard_* entries of asm_guards.aln, which check the callee-saved registers.

(extern-leaf pthread_create "pthread_create" ((th (ptr u64 mut)) (attr c-ptr) (fn u64) (arg c-ptr)) -> i64)
(extern-leaf sched_yield "sched_yield" () -> i64)
(extern-leaf sut_detach "sut_lib_thread_detach" () -> i64)
(extern-leaf al_stress_xadd_u32 "guard_al_stress_xadd_u32" ((p c-ptr) (iters i64)) -> i64)
(extern-leaf al_stress_xadd_i64 "guard_al_stress_xadd_i64" ((p c-ptr) (iters i64)) -> i64)
(extern-leaf al_cas_max_u32 "guard_al_cas_max_u32" ((p c-ptr) (v i64)) -> i64)
(extern-leaf al_fc_xadd_u32 "guard_al_fc_xadd_u32" ((p c-ptr) (off i64) (d i64)) -> i64)
(extern-leaf al_spsc_push "guard_al_spsc_push" ((r c-ptr) (sample i64)) -> i64)
(extern-leaf al_mpsc_push "guard_al_mpsc_push" ((q c-ptr) (val i64)) -> i64)

;; x86-64 stress worker: arg = [p32, p64, pmax, tid]; 50k xadd-u32, 50k xadd-i64, 5k cas-max, detach.
(def fa_stress_worker ((arg (ptr u64))) -> c-ptr
  (let ((p32 u64 (ptr-load-u64 arg 0))
        (p64 u64 (ptr-load-u64 arg 1))
        (pmax u64 (ptr-load-u64 arg 2))
        (tid i64 (ptr-load-u64 arg 3))
        (i i64 1))
    (let ((_r1 i64 (call-leaf al_stress_xadd_u32 p32 50000))
          (_r2 i64 (call-leaf al_stress_xadd_i64 p64 50000)))
      (while (<= i 5000)
        (let ((_r3 i64 (call-leaf al_cas_max_u32 pmax (+ (* tid 100000) i))))
          (set! i (+ i 1)))))
    (let ((_d i64 (call-leaf sut_detach)))
      (return 0))))

;; x86-64 SPSC producer: pushes 1..100000 into ring, yielding when full, then detaches.
(def fa_spsc_producer ((ring c-ptr)) -> c-ptr
  (let ((i i64 1))
    (while (<= i 100000)
      (while (= (bit-and (call-leaf al_spsc_push ring i) 0xffffffff) 0)
        (let ((_y i64 (call-leaf sched_yield)))
          (set! i (+ i 0))))
      (set! i (+ i 1)))
    (let ((_d i64 (call-leaf sut_detach)))
      (return 0))))

;; x86-64 MPSC producer: arg = [q, tid]; pushes 10,000 items `(tid << 16) | i`, then detaches.
(def fa_mpsc_producer ((arg (ptr u64))) -> c-ptr
  (let ((q u64 (ptr-load-u64 arg 0))
        (tid i64 (ptr-load-u64 arg 1))
        (i i64 0))
    (while (< i 10000)
      (let ((item i64 (bit-or (shl tid 16) i)))
        (while (= (bit-and (call-leaf al_mpsc_push q item) 0xffffffff) 0)
          (let ((_y i64 (call-leaf sched_yield)))
            (set! i (+ i 0)))))
      (set! i (+ i 1)))
    (let ((_d i64 (call-leaf sut_detach)))
      (return 0))))

;; AArch64 4-thread MTTCG worker: arg = [p32, p64, pmax, pfc, mq, tid]; 20k xadd-u32/i64, 2k cas-max, 1k fc, 1k mpsc.
(def fa_a64_worker ((arg (ptr u64))) -> c-ptr
  (let ((p32 u64 (ptr-load-u64 arg 0))
        (p64 u64 (ptr-load-u64 arg 1))
        (pmax u64 (ptr-load-u64 arg 2))
        (pfc u64 (ptr-load-u64 arg 3))
        (mq u64 (ptr-load-u64 arg 4))
        (tid i64 (ptr-load-u64 arg 5))
        (i i64 1))
    (let ((_r1 i64 (call-leaf al_stress_xadd_u32 p32 20000))
          (_r2 i64 (call-leaf al_stress_xadd_i64 p64 20000)))
      (while (<= i 2000)
        (let ((_r3 i64 (call-leaf al_cas_max_u32 pmax (+ (* tid 100000) i))))
          (set! i (+ i 1)))))
    (set! i 0)
    (while (< i 1000)
      (let ((_r4 i64 (call-leaf al_fc_xadd_u32 pfc 0 1)))
        (set! i (+ i 1))))
    (set! i 0)
    (while (< i 1000)
      (let ((item i64 (bit-or (shl (- tid 1) 16) i)))
        (while (= (bit-and (call-leaf al_mpsc_push mq item) 0xffffffff) 0)
          (let ((_y i64 (call-leaf sched_yield)))
            (set! i (+ i 0)))))
      (set! i (+ i 1)))
    (let ((_d i64 (call-leaf sut_detach)))
      (return 0))))

(static-data WorkerFns (array u64 4)
  ((leaf-addr fa_stress_worker) (leaf-addr fa_spsc_producer) (leaf-addr fa_mpsc_producer) (leaf-addr fa_a64_worker)) :ro)

;; Spawn foreign OS pthread of kind 0..3 storing pthread_t into th_out[0].
(def fa_spawn_worker ((kind i64) (th_out (ptr u64 mut)) (arg c-ptr)) -> i64
  (if (or (< kind 0) (>= kind 4)) (return 22))
  (return (call-leaf pthread_create th_out 0 (at WorkerFns kind) arg)))
