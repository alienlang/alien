;;; tests/ml/runtime_leaves/w7_tbe_pure_drivers/w7_host_state.als -- What the white-box driver needs
;;; and hosted Alien does not have: process-wide words.
;;;
;;; Word 0 counts down to the allocation the driver wants to fail. The production code calls the
;;; driver's posix_memalign stand-in with no context to carry that count in, so it has to live here.

(static-buf w7_words 64 :align 8)

;; Word i; an index outside 0..7 traps.
(def w7_word ((i i64)) -> i64
  (return (atomic-load-acq-u64 w7_words (* i 8))))

;; Stores v in word i.
(def w7_word_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! w7_words (* i 8) v)
  (return 0))

