;;; The task of pool_fp_driver.aln. It is a leaf because the thread pool of the runtime calls it from its worker threads.

(extern-leaf round_mode "fegetround" () -> i64)
(extern-leaf fp_control "c_rt_mxcsr_get" () -> i64)

(def- words ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))

;; Stores the rounding mode and the FP control word of thread tid in the two words that it has at records.
(def pool_fp_probe ((records i64) (tid i64) (threads i64)) -> i64
  (let-mv ((r (ptr u64 mut)) (z i64)) (call-leaf words (+ records (shl (bit-and tid 0xffffffff) 4)))
    (ptr-put-u64! r z (bit-and (call-leaf round_mode) 0xffffffff))
    (ptr-put-u64! r (+ z 1) (bit-and (call-leaf fp_control) 0xffffffff))
    (return 0)))

;; Address of the task.
(const-ptr-table task ((leaf-addr pool_fp_probe)))
(def pool_fp_probe_address () -> i64 (return (table-ref task 0)))
