;;; tests/db_mobile/c_core/adm_test_state_apple.als -- adm_test_state.als for macOS, where the suites make no system calls.

(static-buf adm_t_words 128 :align 8)

;; Word i; an index outside 0..15 traps.
(def adm_t_word ((i i64)) -> i64
  (return (atomic-load-acq-u64 adm_t_words (* i 8))))

;; Stores v in word i.
(def adm_t_word_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! adm_t_words (* i 8) v)
  (return 0))

;; There is no Linux system call: -ENOSYS.
(def adm_t_syscall ((_nr i64) (_a i64) (_p c-ptr) (_b i64) (_c i64)) -> i64
  (return -78))
