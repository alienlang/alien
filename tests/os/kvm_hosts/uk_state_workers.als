;;; tests/os/kvm_hosts/uk_state_workers.als -- The four threads of uk_state.aln.
;;; A standalone Alien callback won't run on a foreign pthread, so the workers are freestanding leaves. Each one
;;; takes the futex mutex 20,000 times around a shared counter, then crosses a reusable two-phase barrier 300
;;; times and checks that nobody is a round ahead or behind. Every leaf call goes through its callee-saved guard.

(extern-c g_lock ((io i64) (n i64) (addr i64) (slot i64)) -> i64 "guard_vmm_g_lock")
(extern-c g_unlock ((io i64) (n i64) (addr i64) (slot i64)) -> i64 "guard_vmm_g_unlock")
(extern-c g_barrier ((io i64) (n i64) (addr i64) (id i64) (count i64)) -> i64 "guard_vmm_g_barrier")
(extern-c k_word ((a i64) (off i64)) -> i64 "kvm_host_word")
(extern-c k_word_set ((a i64) (off i64) (v i64)) -> void "kvm_host_word_set")

;; 0 the arena, 1 the counter, 2 a worker saw a bad result, 3..6 each worker's barrier round.
(static-buf state 64 :align 64)
(static-data bases (array u64 1) ((static-addr state)) :ro)

;; State word i.
(def- st ((i i64)) -> i64 (return (k_word (table-ref bases 0) (* i 8))))
;; Stores v in state word i.
(def- st_set ((i i64) (v i64)) -> void (k_word_set (table-ref bases 0) (* i 8) v) (return))

;; One worker: the mutex counter, then the reusable barrier rounds.
(def- worker ((id i64)) -> i64
  (let ((io i64 (call-leaf st 0)) (i i64 0) (r i64 1))
    (while (< i 20000)
      (if (!= (g_lock io 454656 io 1) 0) (call-leaf st_set 2 1))
      (call-leaf st_set 1 (+ (call-leaf st 1) 1))
      (if (!= (g_unlock io 454656 io 1) 0) (call-leaf st_set 2 1))
      (set! i (+ i 1)))
    (while (<= r 300)
      (call-leaf st_set (+ id 3) r)
      (if (!= (g_barrier io 454656 io 1 4) 0) (call-leaf st_set 2 1))
      (set! i 0)
      (while (< i 4)
        (if (!= (call-leaf st (+ i 3)) r) (call-leaf st_set 2 1))
        (set! i (+ i 1)))
      (if (!= (g_barrier io 454656 io 1 4) 0) (call-leaf st_set 2 1))
      (set! r (+ r 1)))
    (return 0)))

(const-ptr-table bodies ((leaf-addr worker)))

;; Remembers the arena and answers the worker's address, for pthread_create.
(def ukw_state_setup ((io i64)) -> i64
  (call-leaf st_set 0 io)
  (return (table-ref bodies 0)))

;; The counter, then whether any worker saw a bad result.
(def ukw_state_count ((x i64)) -> i64 (return (call-leaf st 1)))
;; Whether any worker saw a bad result.
(def ukw_state_bad ((x i64)) -> i64 (return (call-leaf st 2)))
