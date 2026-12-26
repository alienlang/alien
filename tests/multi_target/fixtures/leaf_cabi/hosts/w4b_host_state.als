;;; Process-wide state for the Wave 4B Alien hosts: 48 lock-free 64-bit words shared by the host's threads, the callbacks
;;; that the tested library enters without a user argument, and the naked witness stub in cs_x64.S.
;;; Word indices are assigned in w4b_host_util.aln; cs_x64.S writes words 0, 1 and 2.

(static-buf w4b_st 384 :align 64 :export)

;; Acquire load of word i; an index outside 0..47 traps.
(def w4b_st_get ((i i64)) -> i64
  (return (atomic-load-acq-u64 w4b_st (* i 8))))

;; Release store of word i.
(def w4b_st_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! w4b_st (* i 8) v)
  (return 0))

;; Sequentially consistent add to word i.
(def w4b_st_add ((i i64) (d i64)) -> i64
  (return (atomic-xadd-u64! w4b_st (* i 8) d)))

;; Turn a C function pointer into a plain word, so (ffi-callback ...) results can be stored and passed on.
(def w4b_fn_word ((fn i64)) -> i64
  (return fn))
