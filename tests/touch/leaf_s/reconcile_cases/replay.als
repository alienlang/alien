;;; Replay the runs that run_cases.aln recorded, on a target that can't run that program. checks.aln compiles this in one
;;; module with the reconcile leaf and `corpus`, the recorded words. Each run has the number of words it sets, the words
;;; of its record, a position and a value for each word it sets, its result, and a digest of the patch and of the nodes.

;; The memory of a run, laid out as in run_cases.aln.
(static-buf slab 786432)

;; Continue the digest x over n bytes from p on.
(def- digest ((p i64) (n i64) (x i64)) -> i64
  (while (> n 0)
    (set! x (mod (+ (* x 257) (at slab p)) 2147483647))
    (set! p (+ p 1))
    (set! n (- n 1)))
  (return x))

;; Run each case with its record at `words`, which has room for 33. Return the number of the first case that goes wrong,
;; or 0.
(def replay ((words (ptr u32 mut))) -> i64
  (let ((c i64 0) (k i64 1) (rc i64 0) (n i64 0) (x i64 0))
    (while (< c (len corpus))
      (set! n 786432)
      (while (> n 0)
        (set! n (- n 8))
        (put-u64! slab n 0xa5a5a5a5a5a5a5a5))
      (while (< n 20)
        (set! n (+ n 1))
        (ptr-put-u32! words (- n 1) (table-ref corpus (+ c n))))
      (set! n (table-ref corpus c))
      (set! c (+ c 21))
      (while (> n 0)
        (put-u32! slab (table-ref corpus c) (table-ref corpus (+ c 1)))
        (set! c (+ c 2))
        (set! n (- n 1)))
      (set! rc (call-leaf am_rec_s_run slab words))
      (set! x (call-leaf digest 393216 rc 1))
      (if (> rc 0) (set! x (call-leaf digest 262144 (+ (* (load-u32 slab 262148) 144) 64) x)))
      (if (or (!= (bit-and rc 0xffffffff) (table-ref corpus c)) (!= x (table-ref corpus (+ c 1)))) (return k))
      (set! c (+ c 2))
      (set! k (+ k 1)))
    (return 0)))
