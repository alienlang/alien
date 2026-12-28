;;; A pthread_create for cpu_pr1_ops.aln that can refuse. The program's own definition wins over that of libpthread, for
;;; the runtime library too. The driver passes the call on to the real function.

(static-i64 spare -1)
(static-i64 again 11)
(extern-leaf driver_thread_create ((id i64) (attr i64) (start i64) (arg i64)) -> i64)

;; Lets n more threads start, or any number when n is negative. Refused calls return the status busy.
(def thread_limit ((n i64) (busy i64)) -> i64
  (static-set! spare n)
  (static-set! again busy)
  (return 0))

;; Starts a thread while the limit allows one.
(def pthread_create ((id i64) (attr i64) (start i64) (arg i64)) -> i64
  (let ((n i64 (static-get spare)))
    (if (= n 0) (return (static-get again)))
    (if (> n 0) (static-set! spare (- n 1)))
    (return (call-leaf driver_thread_create id attr start arg))))
