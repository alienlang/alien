;;; Native sample loops for the embedded shootout. The runner specializes the external symbol
;;; prefix for each linked arm, so the Alien, Clang, and Rust kernels run the same loop code and
;;; cross the same extern "C" boundary. The clock lives here rather than in the controller, because
;;; a hosted foreign call switches thread state and that cost must stay outside every sample.

(extern-leaf dsp_ring_fold "arm_dsp_ring_fold" ((seed i64) (count i64)) -> i64)
(extern-leaf interlock_step "arm_interlock_step" ((st i64) (act i64)) -> i64)
(extern-leaf frame_pack_hdr "arm_frame_pack_hdr" ((msg_type i64) (seq i64) (plen i64)) -> i64)
(extern-leaf frame_verify_hdr "arm_frame_verify_hdr" ((hdr i64)) -> i64)
(extern-leaf power_duty_limit "arm_power_duty_limit" ((temp_c i64) (peak_mw i64)) -> i64)
(extern-leaf power_budget_admit "arm_power_budget_admit" ((used_mw i64) (req_mw i64) (cap_mw i64)) -> i64)

;; Read CLOCK_MONOTONIC using Linux x86-64 clock_gettime and an LP64 timespec.
(def- now ((ts (ptr i64 mut))) -> i64
  (if (!= (linux-syscall 228 1 ts) 0) (return -1))
  (return (+ (* (ptr-load-i64 ts 0) 1000000000) (ptr-load-i64 ts 1))))

;; Publish the checksum outside the measured interval and propagate either clock failure.
(def- finish ((ts (ptr i64 mut)) (start i64) (acc i64)) -> i64
  (let ((stop i64 (call-leaf now ts)))
    (ptr-put-i64! ts 2 acc)
    (return (if (or (< start 0) (< stop start)) -1 (- stop start)))))

;; Fold 2000 blocks of 50000 samples, carrying the accumulator between blocks.
(def bench_dsp ((ts (ptr i64 mut))) -> i64
  (let ((start i64 (call-leaf now ts)) (i i64 0) (acc i64 1))
    (while (< i 2000)
      (set! acc (call-leaf dsp_ring_fold acc 50000))
      (set! i (+ i 1)))
    (return (call-leaf finish ts start acc))))

;; Run 20M state transitions, summing the state after every step.
(def bench_interlock ((ts (ptr i64 mut))) -> i64
  (let ((start i64 (call-leaf now ts)) (i i64 0) (st i64 0) (acc i64 0))
    (while (< i 20000000)
      (set! st (call-leaf interlock_step st (bit-and i 7)))
      (set! acc (+ acc st))
      (set! i (+ i 1)))
    (return (call-leaf finish ts start acc))))

;; Pack and verify 4M frame headers, counting the headers that verify.
(def bench_crc ((ts (ptr i64 mut))) -> i64
  (let ((start i64 (call-leaf now ts)) (i i64 0) (acc i64 0))
    (while (< i 4000000)
      (let ((hdr i64 (call-leaf frame_pack_hdr (bit-and i 7) (bit-and i 255) (bit-and (* i 3) 255))))
        (set! acc (+ acc (call-leaf frame_verify_hdr hdr))))
      (set! i (+ i 1)))
    (return (call-leaf finish ts start acc))))

;; Admit 10M power requests against the duty limit for each temperature and peak.
(def bench_power ((ts (ptr i64 mut))) -> i64
  (let ((start i64 (call-leaf now ts)) (i i64 0) (acc i64 0))
    (while (< i 10000000)
      (let ((limit i64 (call-leaf power_duty_limit (+ 40 (bit-and i 63)) (+ 100 (bit-and i 2047)))))
        (set! acc (+ acc (call-leaf power_budget_admit (bit-and i 511) limit 1000))))
      (set! i (+ i 1)))
    (return (call-leaf finish ts start acc))))
