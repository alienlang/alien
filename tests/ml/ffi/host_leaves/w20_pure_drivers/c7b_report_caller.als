;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_report_caller.als -- Calls the production rs_report of
;;; ext/ml/alien_recsys_e2e.c on fixed inputs. The test compares the documents that it writes with complete JSON texts.
;;; Counters, times and byte counts differ, and samples and metrics are blocks of exact size, so Memcheck sees any access
;;; past them.

;; Driver state.
(struct-layout G (txt (array u8 4096)) (txt_n i64) (fill i64) (engine i64)) ; engine is the address of the engine record

;; rs_report is static, and the C object also exports it under this name. The test generates the layouts Engine and Config of
;; its first two arguments from the debug information of that object.
(extern-leaf rs_report "rsr_report"
  ((e i64) (c i64) (start f64) (wall f64) (cpu f64) (m i64) (samples i64)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i64)

;; Inputs in halves: 25 is 12.5. 65535 stands for infinity and 65534 for NaN.
;; Times of start, wall clock and CPU, and step samples in milliseconds.
(const-table times_1 (array u16 3) (25 2400 720))
(const-table times_2 (array u16 3) (65534 0 10))
(const-table samples_1 (array u16 4) (16 2 8 4))
(const-table samples_2 (array u16 5) (65534 12 2 10 6))
;; For each of three tasks: losses, weight, predicted and observed totals, then seven classes. Task 1 of the first run has no
;; positives. The second run has an infinite loss and a task without samples.
(const-table metrics_1 (array u16 33)
  (6 8 3 2 2 6 0 0 0 0 0
   5 16 1 0 0 16 0 0 0 0 0
   15 56 6 2 2 4 6 8 10 12 14))
(const-table metrics_2 (array u16 33)
  (65535 16 10 4 4 12 0 0 0 0 0
   13 32 24 14 14 2 4 2 6 2 2
   0 0 0 0 0 0 0 0 0 0 0))

(def- half ((n i64)) -> i64
  (cond
    ((= n 65535) (return 0x7FF0000000000000))
    ((= n 65534) (return 0x7FF8000000000000))
    (else (return (f64->bits (f64/ (i64->f64 n) 2.0))))))
(def- times ((run i64)) -> i64
  (let ((p i64 (call-leaf alloc 24)) (i i64 0))
    (while (< i 3)
      (call-leaf st64 (+ p (* i 8)) (call-leaf half (if (= run 1) (table-ref times_1 i) (table-ref times_2 i))))
      (set! i (+ i 1)))
    (return p)))
(def- samples ((run i64)) -> i64
  (let ((n i64 (if (= run 1) 4 5)) (p i64 0) (i i64 0))
    (set! p (call-leaf alloc (* n 8)))
    (while (< i n)
      (call-leaf st64 (+ p (* i 8)) (call-leaf half (if (= run 1) (table-ref samples_1 i) (table-ref samples_2 i))))
      (set! i (+ i 1)))
    (return p)))
(def- metrics ((run i64)) -> i64
  (let ((p i64 (call-leaf alloc 264)) (i i64 0))
    (while (< i 33)
      (call-leaf st64 (+ p (* i 8)) (call-leaf half (if (= run 1) (table-ref metrics_1 i) (table-ref metrics_2 i))))
      (set! i (+ i 1)))
    (return p)))
;; The engine record holds the byte counts of the plan and of one batch, and whether the model has FP8 weights.
(def- set_engine ((size i64) (batch_size i64) (fp8 i64)) -> i64
  (let ((e i64 (call-leaf gget (offsetof G engine))))
    (call-leaf st64 (+ e (offsetof Engine bytes)) size)
    (call-leaf st64 (+ e (offsetof Engine batch_bytes)) batch_size)
    (return (call-leaf st8 (+ e (offsetof Engine fp8)) fp8))))
;; A configuration of its own for a run.
(def- new_config ((steps i64) (batch i64) (gpus i64) (out i64)) -> i64
  (let ((c i64 (call-leaf zalloc (sizeof Config))))
    (call-leaf st32 (+ c (offsetof Config steps)) steps) (call-leaf st32 (+ c (offsetof Config batch)) batch)
    (call-leaf st32 (+ c (offsetof Config gpu_count)) gpus) (call-leaf st64 (+ c (offsetof Config out_json)) out)
    (return c)))
;; Report run 1 or 2. rs_report reorders samples in place, so every call gets its own copies. Returns 1 if it succeeded.
(def- report ((run i64) (steps i64) (path i64)) -> i64
  (let ((ms i64 (call-leaf times run)) (m i64 (call-leaf metrics run)) (s i64 (call-leaf samples run)) (c i64 0)
        (ok i64 0))
    (set! c (if (= run 1) (call-leaf new_config steps 3 5 path) (call-leaf new_config steps 2 7 path)))
    (set! ok (bit-and (call-leaf rs_report (call-leaf gget (offsetof G engine)) c (bits->f64 (call-leaf ld64 ms))
                                 (bits->f64 (call-leaf ld64 (+ ms 8))) (bits->f64 (call-leaf ld64 (+ ms 16))) m s) 255))
    (call-leaf c_free c)
    (call-leaf c_free ms) (call-leaf c_free m) (call-leaf c_free s)
    (return ok)))

;; Entry point: paths of the first and second document, and of a file that no call may create. A fourth argument says that the
;; program runs under Memcheck.
(def rsr_main ((argc i64) (argv i64)) -> i64
  (let ((one i64 0) (two i64 0) (none i64 0))
    (if (< (call-leaf c_int argc) 4) (call-leaf die (bytes "rs_report usage")))
    (call-leaf gset (offsetof G fill) (if (= (call-leaf c_int argc) 4) 1 0))
    (set! one (call-leaf ld64 (+ argv 8))) (set! two (call-leaf ld64 (+ argv 16)))
    (set! none (call-leaf ld64 (+ argv 24)))
    (call-leaf gset (offsetof G engine) (call-leaf zalloc (sizeof Engine)))
    ;; Run 1: distinct values. Task 1 has no positives, so its ne and cal are NaN. Slot 18 is finite.
    (call-leaf set_engine 123456789 7654321 1)
    (if (!= (call-leaf report 1 4 one) 1) (call-leaf die (bytes "rs_report case 1")))
    ;; An existing output file is refused. The caller checks that its bytes did not change.
    (if (!= (call-leaf report 1 2 one) 0) (call-leaf die (bytes "rs_report existing output accepted")))
    (if (!= (call-leaf report 1 4 0) 1) (call-leaf die (bytes "rs_report case 1 stdout")))
    ;; Run 2: NaN start, zero wall time, a NaN sample, an infinite loss and a task without samples (slot 18 is NaN).
    (call-leaf set_engine 2000000000 3000000 0)
    (if (!= (call-leaf report 2 5 two) 1) (call-leaf die (bytes "rs_report case 2")))
    ;; Rejected inputs return false before any output file exists.
    (if (!= (call-leaf report 2 0 none) 0) (call-leaf die (bytes "rs_report zero steps accepted")))
    (call-leaf set_engine 576460752303423488 3000000 0)
    (if (!= (call-leaf report 2 5 none) 0) (call-leaf die (bytes "rs_report 2^59 plan bytes accepted")))
    (if (!= (call-leaf c_int (call-leaf c_open none 0)) -1)
      (call-leaf die (bytes "rs_report rejected input created a file")))
    (call-leaf c_free (call-leaf gget (offsetof G engine)))
    (call-leaf t_reset) (call-leaf t_s (bytes "C7B_RS_REPORT_OK\n")) (call-leaf t_out 1)
    (return 0)))
