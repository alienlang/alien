;;; The open API of ampk.h for native builds, and the storage that its steps in ampk_open_host_s.als share.

;; The step takes the record from C, because its calls keep addresses in there, and the record lives until run returns.
(extern-c c-step ((record (slice u8 mut)) (rc i64) (errno i64)) -> i64 "ampk_open_step")
(extern-leaf ampk_host_errno () -> i64)
(struct-layout Call
  (f (c-fn ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64) (j i64)) -> i64)))

;; The ledger of ampk_open_layout_s.als, then { function, context } of the host memory and cgroup headroom test hooks. A
;; pthread_mutex_t or os_unfair_lock guards both. The defaults stand in for absent options.
(static-buf ampk_open_ledger 1552 :align 16 :export)
(static-buf ampk_open_hooks 32 :align 16 :export)
(static-buf ampk_open_mutex 64 :align 16 :export)
(static-buf ampk_open_defaults 64 :align 16 :export)

;; Kinds 0 to 3 are the budget and opens of ampk_open_s.als, 32 closes a model, 56 and 57 set a test hook and 58 reads
;; the ledger totals. The bits from 3 on are the first case. The record is the Host of ampk_open_host_s.als and what follows
;; it: make each call that the steps name, until they return the result of the entry. Only a failed read looks at errno.
(def- run ((a i64) (b i64) (c i64) (d i64) (kind i64)) -> i64
  (local-buf s 23584)
  (put-u64! s 0 kind) (put-u64! s 8 (shr kind 3))
  (put-u64! s 16 a) (put-u64! s 24 b) (put-u64! s 32 c) (put-u64! s 40 d)
  (let ((rc i64 0))
    (while (!= (c-step s rc (if (= rc -1) (call-leaf ampk_host_errno) 0)) 0)
      ;; A function pointer has to come from a typed field in memory.
      (let ((fn i64 (load-u64 s 0)))
        (set! rc (call-fn-ptr (field-get Call f (ptr-cast (ptr-cast (slot-addr fn) (ptr void)) (ptr Call)))
                   (load-u64 s 16) (load-u64 s 24) (load-u64 s 32) (load-u64 s 40) (load-u64 s 48)
                   (load-u64 s 56) (load-u64 s 64) (load-u64 s 72) (load-u64 s 80) (load-u64 s 88))))))
  (return (load-u64 s 0)))

;; The public API of ampk.h. The descriptor is a C int, whose upper 32 bits the caller leaves undefined.
(def ampk_budget ((reader i64) (opts i64) (out i64) (err i64)) -> i64 (return (call-leaf run reader opts out err 0)))
(def ampk_open_reader ((reader i64) (opts i64) (out i64) (err i64)) -> i64
  (return (call-leaf run reader opts out err 1)))
(def ampk_open_fd ((fd i64) (opts i64) (out i64) (err i64)) -> i64
  (return (call-leaf run (sar (shl fd 32) 32) opts out err 2)))
(def ampk_open_path ((path i64) (opts i64) (out i64) (err i64)) -> i64 (return (call-leaf run path opts out err 3)))
(def ampk_close ((m i64)) -> i64 (return (if (= m 0) 0 (call-leaf run m 0 0 0 32))))

;; Entries of the tests: headroom hooks, the ledger totals and the deepest stack of the model or its workers.
(def ampk_test_set_avail_hook ((fn i64) (ctx i64)) -> i64 (return (call-leaf run fn ctx 0 0 56)))
(def ampk_test_set_cgroup_hook ((fn i64) (ctx i64)) -> i64 (return (call-leaf run fn ctx 0 0 57)))
(def ampk_test_ledger_totals ((total i64) (cgroup i64)) -> i64 (return (call-leaf run total cgroup 0 0 58)))
(def ampk_test_model_stack_bytes ((m i64)) -> i64
  (if (= m 0) (return 0))
  (let ((v (slice u8) (slice-from-addr m 3792)))
    (let ((pool i64 (load-u64 v 2408)) (own i64 (load-u32 v 28)))
      (if (= pool 0) (return own))
      (let ((p (slice u8) (slice-from-addr pool 64)))
        (let ((used i64 (atomic-load-u32 p 24 :acquire))) (return (if (> own used) own used)))))))
