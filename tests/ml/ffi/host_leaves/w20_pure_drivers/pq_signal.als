;;; tests/ml/ffi/host_leaves/w20_pure_drivers/pq_signal.als -- Signal handler of the Parquet and Arrow reader driver. A module
;;; of its own, because taking the address of a leaf needs static data.

(extern-leaf report "pqd_report_signal" ((sig i64)) -> i64)
(extern-leaf c_signal "signal" ((sig i64) (handler i64)) -> i64)
(extern-leaf c_raise "raise" ((sig i64)) -> i64)

;; Report the signal, then let its default action end the process, so that the exit status shows it too.
(def- on_signal ((sig i64)) -> i64
  (call-leaf report sig)
  (call-leaf c_signal sig 0)
  (call-leaf c_raise sig)
  (return 0))
(static-data handlers (array u64 1) ((leaf-addr on_signal)) :ro)

;; SIGILL, SIGTRAP, SIGBUS on Linux and on Darwin, SIGFPE, SIGSEGV and SIGVTALRM.
(const-table signals (array u8 7) (4 5 7 10 8 11 26))
(def pqs_catch_signals () -> i64
  (let ((i i64 0))
    (while (< i 7) (call-leaf c_signal (table-ref signals i) (table-ref handlers 0)) (set! i (+ i 1)))
    (return 0)))
