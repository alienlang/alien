;;; tests/db_mobile/c_core/adm_test_state.als -- What the native db_mobile suites need and plain Alien does not have, on Linux:
;;; static storage of sixteen process-wide words, and system calls without a variadic C function. adm_test_ffi.aln lists the owners
;;; of the words. A suite and the --lib objects linked to it share them. adm_test_state_apple.als is this file for macOS.

(static-buf adm_t_words 128 :align 8)

;; Word i; an index outside 0..15 traps.
(def adm_t_word ((i i64)) -> i64
  (return (atomic-load-acq-u64 adm_t_words (* i 8))))

;; Stores v in word i.
(def adm_t_word_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! adm_t_words (* i 8) v)
  (return 0))

;; System call nr; the second argument is a pointer, or a number for a call that has none there. Failures are -errno.
(def adm_t_syscall ((nr i64) (a i64) (p c-ptr) (b i64) (c i64)) -> i64
  (return (linux-syscall nr a p b c)))
