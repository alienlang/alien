;;; Measured loops of the Linux syscall baseline (linux_baseline.aln): a raw SYSCALL round trip
;;; and sched_yield, both timed with lfence and rdtsc. Neither loop calls libc, so no wrapper
;;; stands between the count and the kernel; x64-syscall0 carries the Linux x86-64 numbers that
;;; kvm_uapi_locks.aln pins against the host headers.

;; lfence, then rdtsc: earlier work has finished before the counter is read.
(def- rdtsc_fenced () -> i64
  (fence-acq)
  (return (x64-rdtsc)))

;; n raw getppid calls. The result is not read, because the call is the measurement.
(def- loop_getppid ((n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((r i64 (x64-syscall0 110 0)))
        (set! i (+ i 1))))
    (return 0)))

;; n sched_yield calls, made the same way.
(def- loop_yield ((n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (let ((r i64 (x64-syscall0 24 0)))
        (set! i (+ i 1))))
    (return 0)))

;; Best cycles a call over five rounds of n. Each round reads the counter, runs getppid, reads
;; it again, runs yield and reads it a third time, so the two figures share the middle reading.
;; The yield figure lands in out[0..8) and the syscall figure is the result, because a leaf
;; returns one word.
(def linux_baseline_measure ((n i64) (out (slice u8 mut))) -> i64
  (if (or (<= n 0) (< (len out) 8)) (return 0))
  (let ((best_sys i64 -1) (best_yield i64 -1) (round i64 0))
    (while (< round 5)
      (let ((t0 i64 (call-leaf rdtsc_fenced)))
        (call-leaf loop_getppid n)
        (let ((t1 i64 (call-leaf rdtsc_fenced)))
          (call-leaf loop_yield n)
          (let ((t2 i64 (call-leaf rdtsc_fenced)))
            (let ((sys i64 (udiv (- t1 t0) n)) (yld i64 (udiv (- t2 t1) n)))
              (if (u< sys best_sys) (set! best_sys sys))
              (if (u< yld best_yield) (set! best_yield yld))))))
      (set! round (+ round 1)))
    (put-u64! out 0 best_yield)
    (return best_sys)))
