;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_enter.als -- Calls the four Parquet and Arrow programs with the arguments of
;;; a record, for pq_probe.als. A module of its own: these calls pass arguments on the stack, and the IR verifier rejects
;;; that in a module with static storage, whose addresses a caller may hold in saved registers.

(extern-leaf pq_open "pqa_open"
  ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64)) -> i64)
(extern-leaf pq_window "pqw_window"
  ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64)) -> i64)
(extern-leaf pq_footer "pqw_footer"
  ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64)) -> i64)
(extern-leaf pq_batch "pqa_batch"
  ((rd i64) (rn i64) (w i64) (wn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (g i64) (gn i64)) -> i64)
(extern-leaf pq_decode_page "pqw_decode_page"
  ((p i64) (pn i64) (a i64) (an i64) (b i64) (bn i64) (c i64) (cn i64) (d i64) (dn i64) (e i64) (en i64) (f i64)
   (fn i64) (g i64) (gn i64)) -> i64)

(def- word ((a i64)) -> i64
  (let-mv ((p (ptr u64)) (z i64)) (call-leaf as_word a) (return (ptr-load-u64 p z))))
(def- as_word ((a i64)) -> (values (ptr u64) i64) (return (values a 0)))

;; The arguments of one entry: records, three (address, length) pairs, the group table, and the program. 0 is pqa_open, 1
;; pqw_window, 2 pqw_footer and 3 pqa_batch.
(struct-layout Entry
  (rd i64) (rn i64) (w i64) (wn i64) (b0 i64) (n0 i64) (b1 i64) (n1 i64) (b2 i64) (n2 i64) (g i64) (gn i64) (f i64))
(def pqe_enter ((e i64)) -> i64
  (let ((f i64 (call-leaf word (+ e (offsetof Entry f)))) (rd i64 (call-leaf word (+ e (offsetof Entry rd))))
        (rn i64 (call-leaf word (+ e (offsetof Entry rn))))
        (w i64 (call-leaf word (+ e (offsetof Entry w)))) (wn i64 (call-leaf word (+ e (offsetof Entry wn))))
        (b0 i64 (call-leaf word (+ e (offsetof Entry b0))))
        (n0 i64 (call-leaf word (+ e (offsetof Entry n0)))) (b1 i64 (call-leaf word (+ e (offsetof Entry b1))))
        (n1 i64 (call-leaf word (+ e (offsetof Entry n1))))
        (b2 i64 (call-leaf word (+ e (offsetof Entry b2)))) (n2 i64 (call-leaf word (+ e (offsetof Entry n2))))
        (g i64 (call-leaf word (+ e (offsetof Entry g))))
        (gn i64 (call-leaf word (+ e (offsetof Entry gn)))))
    (cond
      ((= f 0) (return (call-leaf pq_open rd rn w wn b0 n0 b1 n1 b2 n2 g gn)))
      ((= f 1) (return (call-leaf pq_window rd rn w wn b0 n0 b1 n1 b2 n2 g gn)))
      ((= f 2) (return (call-leaf pq_footer rd rn w wn b0 n0 b1 n1 b2 n2 g gn)))
      (else (return (call-leaf pq_batch rd rn w wn b0 n0 b1 n1 b2 n2 g gn))))))

;; Decode a page record of 1480 bytes with empty inputs and outputs.
(def pqe_empty_page ((p i64) (none i64)) -> i64
  (return (call-leaf pq_decode_page p 1480 none 0 none 0 none 0 none 0 none 0 none 0 none 0)))
