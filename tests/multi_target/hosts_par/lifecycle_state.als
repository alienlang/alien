;;; tests/multi_target/hosts_par/lifecycle_state.als -- lock-free words that lifecycle_host.als shares between its
;;; main thread, the threads it starts, and the pthread_create hook that runs on the library's own threads.
;;; Word indices are assigned in that host. Keeping the statics in this module means the host never holds
;;; static data next to memory from calloc, which the IR verifier would refuse.

(static-buf pal_words 128 :align 8)

;; Acquire load of word i; an index outside 0..15 traps.
(def pal_st_get ((i i64)) -> i64
  (return (atomic-load-acq-u64 pal_words (* i 8))))

;; Release store of word i.
(def pal_st_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! pal_words (* i 8) v)
  (return 0))

;; Sequentially consistent increment of word i, returning its old value.
(def pal_st_inc ((i i64)) -> i64
  (return (atomic-xadd-u64! pal_words (* i 8) 1)))
