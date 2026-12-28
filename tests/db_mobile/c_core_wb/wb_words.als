;;; Process-wide words of the white-box drivers, shared by the Alien program and the hook library on any engine thread.
;;; wb_base.aln names them.
(static-buf words 256 :align 8)

;; Word i.
(def wb_word ((i i64)) -> u64
  (return (load-u64 words (* i 8))))

;; Stores v in word i.
(def wb_set_word ((i i64) (v u64)) -> i64
  (put-u64! words (* i 8) v)
  (return 0))
