;;; tests/os/kvm_hosts/uk_main_workers.als -- The threads of uk_main.aln.
;;; Waiters block on a completion word, a starter runs a role's first step after 20 ms, and quitters race the exit
;;; step so only one of them can win. They're freestanding leaves because a standalone Alien callback won't run
;;; on a foreign pthread, and every leaf call goes through its callee-saved guard.

(extern-c x_join ((io i64) (n i64) (addr i64) (id i64)) -> i64 "guard_vmm_x_join")
(extern-c x_enter ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64) (j i64) (k i64) (l i64)
                   (m i64) (id i64) (r i64)) -> i64 "guard_vmm_x_enter")
(extern-c x_exit ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64) (j i64) (k i64) (l i64)
                  (m i64) (id i64) (r i64)) -> i64 "guard_vmm_x_exit")
(extern-c c_usleep ((n i32)) -> i32 "usleep")
(extern-c k_word ((a i64) (off i64)) -> i64 "kvm_host_word")
(extern-c k_word_set ((a i64) (off i64) (v i64)) -> void "kvm_host_word_set")

;; 0 the arenas, 1 what the waiters have seen.
(static-buf state 64 :align 64)
(static-data bases (array u64 1) ((static-addr state)) :ro)

;; State word i.
(def- st ((i i64)) -> i64 (return (k_word (table-ref bases 0) (* i 8))))
;; Stores v in state word i.
(def- st_set ((i i64) (v i64)) -> void (k_word_set (table-ref bases 0) (* i 8) v) (return))

;; One 15-word step over the four arenas, which lie back to back. Which is 0 for enter and 1 for exit.
(def- step ((which i64) (id i64) (r i64)) -> i64
  (let ((io i64 (call-leaf st 0)))
    (if (= which 0)
      (return (x_enter io 454656 (+ io 454656) 450560 (+ io 905216) 16384 (+ io 921600) 4096 io 0 0 0 0 id r)))
    (return (x_exit io 454656 (+ io 454656) 450560 (+ io 905216) 16384 (+ io 921600) 4096 io 0 0 0 0 id r))))

;; Waits for role 16, then says so only if the driver had already published the completion.
(def- waiter ((arg i64)) -> i64
  (let ((io i64 (call-leaf st 0)))
    (if (and (= (x_join io 454656 io 16) 0) (= (call-leaf st 1) 1))
      (call-leaf st_set 1 (+ (call-leaf st 1) 1)))
    (return 0)))

;; Runs a role first step after 20 ms, so the wait has to outlast a late thread.
(def- starter ((id i64)) -> i64
  (let ((_u i64 (c_usleep 20000)) (_s i64 (call-leaf step 0 id 0)))
    (set! _u _s))
  (return 0))

;; Races the others to end the process with its own silent code, 40 plus its id.
(def- quitter ((id i64)) -> i64
  (let ((_s i64 (call-leaf step 1 id (- (- -281474976710656 40) id)))) (set! _s 0))
  (return 0))

(const-ptr-table bodies ((leaf-addr waiter) (leaf-addr starter) (leaf-addr quitter)))

;; Remembers the arenas. Body i is 0 waiter, 1 starter or 2 quitter.
(def ukw_main_setup ((io i64)) -> void (call-leaf st_set 0 io) (return))
;; The address of thread body i.
(def ukw_main_body ((i i64)) -> i64 (return (table-ref bodies i)))
;; What the waiters have seen.
(def ukw_main_seen ((x i64)) -> i64 (return (call-leaf st 1)))
;; Publishes what the waiters should see.
(def ukw_main_seen_set ((v i64)) -> void (call-leaf st_set 1 v) (return))
