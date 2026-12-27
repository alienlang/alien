;;; bench/touch/engine_fake_clock.als -- Deterministic clock for `run_touch_bench.aln --self-check`. engine_probe.aln
;;; advances it by a fixed cost per engine call, so exact latencies show which calls ran inside a timed interval.

(static-i64 reads 0 :atomic)
(static-i64 spent 0 :atomic)
(static-i64 steps 0 :atomic)
(static-i64 bad 0 :atomic) ; 1 + number of the read that fails, 0 for none

;; Stand-in for clock_gettime. Read number n returns n * n ns plus everything spent so far, so the interval between
;; reads 2j and 2j + 1 lasts 4j + 1 ns plus the cost of the calls inside it. The result is normalized, with tv_nsec in
;; 0..999999999 even when a fault has spent a negative amount, as a real clock's would be.
(def bench_fake_clock ((clock i64) (ts (ptr i64 mut))) -> i64
  (let ((n i64 (static-atomic-xadd! reads 1)))
    (if (= (static-atomic-load-acq bad) (+ n 1)) (return -1))
    (let ((total i64 (+ (* n n) (static-atomic-load-acq spent))) (sec i64 0) (nsec i64 0))
      (set! sec (/ total 1000000000))
      (set! nsec (mod total 1000000000))
      (if (< nsec 0) (progn (set! sec (- sec 1)) (set! nsec (+ nsec 1000000000))))
      (ptr-put-i64! ts 0 sec)
      (ptr-put-i64! ts 1 nsec)
      (return 0))))

;; How many reads the process has made, so a probe can name the read it is about to answer.
(def bench_fake_reads () -> i64
  (return (static-atomic-load-acq reads)))

;; Spend `cost` ns, count `step` (0 or 1) more turns and return how many turns the process has started.
(def bench_fake_call ((cost i64) (step i64)) -> i64
  (let ((before i64 (static-atomic-xadd! spent cost)))
    (return (+ (static-atomic-xadd! steps step) step))))

;; Make one clock read fail: the next one, or the one after `skip` more. Works once per process.
(def bench_fake_break ((skip i64)) -> i64
  (return (static-atomic-xadd! bad (+ (static-atomic-load-acq reads) (+ skip 1)))))
