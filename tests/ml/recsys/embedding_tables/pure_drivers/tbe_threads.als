;;; tests/ml/recsys/embedding_tables/pure_drivers/tbe_threads.als
;;; Runs the thread body of tbe_sweep.als twice at the same time. This is a module of its own behind base.als, because the address
;;; of a leaf is static data, and the IR verifier follows such data through every call of a module that has some.

(extern-leaf session "tbe_session_thread" ((arg i64)) -> i64)
(def- body ((arg i64)) -> i64 (return (call-leaf session arg)))
(static-data bodies (array u64 1) ((leaf-addr body)) :ro)

;; Runs both threads with arg. Returns 0 when each started and ran to its end.
(def tbe_run_two ((arg i64)) -> i64
  (let ((ths i64 (call-leaf raw 16)) (lost i64 0))
    (if (!= (call-leaf t_create ths 0 (table-ref bodies 0) arg) 0) (return 1))
    (if (= (call-leaf t_create (+ ths 8) 0 (table-ref bodies 0) arg) 0) (set! lost (call-leaf t_join (call-leaf ld64 ths 1) 0))
        (set! lost 1))
    (if (!= (call-leaf t_join (call-leaf ld64 ths 0) 0) 0) (set! lost 1))
    (call-leaf c_free ths)
    (return lost)))
