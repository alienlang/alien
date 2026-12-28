;;; tests/ml/ffi/host_leaves/w11_pure_drivers/w2e_state.als -- Process-wide words for the host driver.
;;; Plain Alien has no mutable globals, and the mock CUDA callbacks need somewhere to record what
;;; production asked them to do. w2e_common.aln lists what each word holds.

(static-buf w2e_words 8192 :align 8)

;; Word i; an index outside the block traps.
(def w2e_word ((i i64)) -> i64
  (return (atomic-load-acq-u64 w2e_words (* i 8))))

;; Stores v in word i.
(def w2e_word_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! w2e_words (* i 8) v)
  (return 0))
