;;; tests/multi_target/android/worker_detach_state.als -- five lock-free words that worker_detach_host.aln shares between
;;; its main thread and the hook that runs on the library's pool workers. Word indices are assigned in that host.

(static-buf wd_words 40 :align 8)

;; Acquire load of word i; an index outside 0..4 traps.
(def wd_get ((i i64)) -> i64
  (return (atomic-load-acq-u64 wd_words (* i 8))))

;; Release store of word i.
(def wd_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! wd_words (* i 8) v)
  (return 0))

;; Sequentially consistent increment of word i.
(def wd_inc ((i i64)) -> i64
  (return (atomic-xadd-u64! wd_words (* i 8) 1)))
