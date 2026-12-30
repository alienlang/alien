
;;; Readers and Metal calls of a 64-bit target. The ABIs ignore the upper half of the i64 that a C int or uint32_t
;;; arrives in.

(struct-layout RunReaderBytes (b (array u8 32)))
(struct-layout RunCall (fn (c-fn ((a i64) (b i64) (c i64) (d i64) (e i64)) -> i32)))
;; A loop for a few tokens, which spares the runtime the only call of memcpy.
(extern-c copy ((d i64) (s i64) (n i64)) -> void "ampk_run_copy")
(extern-c run-greedy ((m (ptr RunModelBytes)) (mn i64) (s i64) (n i64)) -> i64 "ampk_run_greedy")

;; Call the function whose address is stored at cell. The ABIs ignore arguments that it does not have.
(def ampk_run_invoke ((a i64) (b i64) (c i64) (d i64) (e i64) (cell c-ptr)) -> i64
  (return (call-fn-ptr (field-get RunCall fn (ptr-cast cell (ptr RunCall))) a b c d e)))

;; Store the size of a package at out. Returns 0, or a message number for an incomplete reader or a failed call.
(def- read-size ((r (ptr RunReaderBytes)) (out i64)) -> i64
  (if (ptr-null? r) (return 33))
  (field-slice v RunReaderBytes b r)
  (if (or (= (load-u64 v 16) 0) (= (bit-or (load-u64 v 0) (load-u64 v 8)) 0)) (return 33))
  (return (if (= (call-leaf ampk_run_invoke (load-u64 v 24) out 0 0 0 (+ (ptr-addr r) 16)) 0) 0 34)))

;; Read n bytes at off. Returns 1, or 0 when the first read finds the end, else -1.
(def- read-all ((r (ptr RunReaderBytes)) (off i64) (dst i64) (n i64)) -> i64
  (local-buf got 8)
  (field-slice v RunReaderBytes b r)
  (let ((ctx i64 (load-u64 v 24)) (count i64 (run-at got 0)) (at i64 (load-u64 v 0)) (first i64 0) (k i64 0))
    (while (!= n 0)
      (put-u64! got 0 0)
      (if (!= (if (= at 0) (call-leaf ampk_run_invoke ctx dst n count 0 (+ (ptr-addr r) 8))
                (call-leaf ampk_run_invoke ctx off dst n count (ptr-addr r))) 0) (return -1))
      (set! k (load-u64 got 0))
      (if (= k 0) (return first))
      (if (u> k n) (return -1))
      (set! first -1)
      (set! off (+ off k))
      (set! dst (+ dst k))
      (set! n (- n k)))
    (return 1)))

;; Run n tokens at pos on Metal when it is active, else on the CPU.
(def- step ((m (ptr RunModelBytes mut)) (pos i64) (n i64) (last i64)) -> i64
  (field-slice v RunModelBytes b m)
  (if (or (= (field-get RunModel metal_active v 0) 0) (= (field-get RunModel metal_exec_step v 0) 0))
    (return (exec-step m pos n last)))
  (return (call-leaf ampk_run_invoke (ptr-addr m) pos n last 0 (+ (ptr-addr m) (offsetof RunModel metal_exec_step)))))

;; Let Metal pick the largest logit of a greedy sample. Returns -1 when the CPU has to sample.
(def- metal-sample ((m (ptr RunModelBytes)) (s i64) (out i64)) -> i64
  (field-slice v RunModelBytes b m)
  (if (or (= (field-get RunModel metal_sample_argmax v 0) 0) (= (run-greedy m (sizeof RunModel) s 48) 0)) (return -1))
  (return (call-leaf ampk_run_invoke (ptr-addr m) out 0 0 0 (+ (ptr-addr m) (offsetof RunModel metal_sample_argmax)))))
;; Tell the pool how deep the stack of a worker may reach.
(def- record-sp ((m i64) (tid i64) (at i64)) -> i64
  (let ((v (slice u8) (slice-from-addr m (sizeof RunModel))))
    (if (or (= tid 0) (= (field-get RunModel record_sp v 0) 0) (= (field-get RunModel pool v 0) 0)) (return 0))
    (return (call-leaf ampk_run_invoke (field-get RunModel pool v 0) tid at 0 0 (+ m (offsetof RunModel record_sp))))))
