;;; tests/ml/ffi/w26_pure_drivers/host_words.als -- Process-wide words for hosted Alien drivers, which have no mutable globals.
;;; Fake driver callbacks find their records here. Each driver names the words it uses.

(static-buf drv_words 512 :align 8)

;; Word i of 64; an index outside the block traps.
(def drv_word ((i i64)) -> i64
  (return (load-u64 drv_words (* i 8))))

;; Stores v in word i.
(def drv_word_set ((i i64) (v i64)) -> i64
  (put-u64! drv_words (* i 8) v)
  (return 0))
