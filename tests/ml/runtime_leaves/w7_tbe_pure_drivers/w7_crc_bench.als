;;; tests/ml/runtime_leaves/w7_tbe_pure_drivers/w7_crc_bench.als -- The timed CRC32C loop of the leaf
;;; driver.
;;;
;;; A hosted loop would put a foreign call and a closure between every eight bytes, so the small-buffer
;;; throughput it reported would be the driver's rather than the leaf's. This loop is Typed Alien-S and
;;; calls the leaf directly, which is the same shape the production caller has.

(extern-leaf crc_up "w7_ann_crc32c_sw_update" ((c i64) (p i64) (n i64) (tb i64) (tn i64)) -> i64)

;; CRC32C of the n bytes at p, reps times over, carrying the state through so no call is dead.
(def w7_crc_bench ((sc i64) (p i64) (n i64) (tb i64) (reps i64)) -> i64
  (let* ((i i64 0) (c i64 sc))
    (while (< i reps)
      (set! c (call-leaf crc_up c p n tb 4096))
      (set! i (+ i 1)))
    (return c)))
