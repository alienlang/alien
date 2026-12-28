;;; Native sample loops. The runner specializes the external symbol prefix for each linked arm.

(extern-leaf cmp_bytes "as_cmp_bytes" ((a (slice u8)) (b (slice u8))) -> i64)
(extern-leaf eq_bytes "as_eq_bytes" ((a (slice u8)) (b (slice u8))) -> i64)
(extern-leaf find_byte "as_find_byte" ((p (slice u8)) (start i64) (target i64)) -> i64)
(extern-leaf scan_dec_exp "as_scan_dec_exp" ((p (slice u8)) (pos i64)) -> i64)
(extern-leaf crc32c_sw "as_crc32c_sw" ((p (slice u8))) -> i64)

;; Read CLOCK_MONOTONIC_RAW using Linux x86-64 clock_gettime and an LP64 timespec.
(def- now ((ts (ptr i64 mut))) -> i64
  (if (!= (linux-syscall 228 4 ts) 0) (return -1))
  (return (+ (* (ptr-load-i64 ts 0) 1000000000) (ptr-load-i64 ts 1))))

;; Publish the reduction outside the measured interval and propagate either clock failure.
(def- finish ((ts (ptr i64 mut)) (start i64) (acc i64)) -> i64
  (let ((stop i64 (call-leaf now ts)))
    (ptr-put-i64! ts 2 acc)
    (return (if (or (< start 0) (< stop start)) -1 (- stop start)))))

;; Measure the late unsigned mismatch on the same 256-byte span as the reference.
(def bench_cmp_bytes ((p (slice u8)) (n i64) (ts (ptr i64 mut))) -> i64
  (slice-sub a p 0 256)
  (slice-sub b p 512 256)
  (let ((start i64 (call-leaf now ts)) (remaining i64 n) (acc i64 0))
    (while (> remaining 0)
      (set! acc (+ acc (call-leaf cmp_bytes a b)))
      (set! remaining (- remaining 1)))
    (return (call-leaf finish ts start acc))))

;; Measure equality across two separate buffers.
(def bench_eq_bytes ((p (slice u8)) (n i64) (ts (ptr i64 mut))) -> i64
  (slice-sub a p 0 256)
  (slice-sub b p 1024 256)
  (let ((start i64 (call-leaf now ts)) (remaining i64 n) (acc i64 0))
    (while (> remaining 0)
      (set! acc (+ acc (call-leaf eq_bytes a b)))
      (set! remaining (- remaining 1)))
    (return (call-leaf finish ts start acc))))

;; Measure the byte search with a hit at offset 253.
(def bench_find_byte ((p (slice u8)) (n i64) (ts (ptr i64 mut))) -> i64
  (slice-sub bytes p 1536 256)
  (let ((start i64 (call-leaf now ts)) (remaining i64 n) (acc i64 0))
    (while (> remaining 0)
      (set! acc (+ acc (call-leaf find_byte bytes 0 254)))
      (set! remaining (- remaining 1)))
    (return (call-leaf finish ts start acc))))

;; Cycle through eight 32-byte exponent slots. Each descriptor holds a five-bit length and a position byte.
(def bench_scan_dec_exp ((p (slice u8)) (n i64) (ts (ptr i64 mut))) -> i64
  (slice-sub cases p 2624 256)
  (slice-sub specs p 2880 16)
  (let ((start i64 (call-leaf now ts)) (i i64 0) (acc i64 0))
    (while (< i n)
      (let* ((j i64 (bit-and i 7)) (spec i64 (load-u16 specs (* j 2))))
        (slice-sub bytes cases (* j 32) (bit-and spec 31))
        (set! acc (+ acc (call-leaf scan_dec_exp bytes (shr spec 8)))))
      (set! i (+ i 1)))
    (return (call-leaf finish ts start acc))))

;; Measure software CRC32C while retaining the original XOR reduction.
(def bench_crc32c_sw ((p (slice u8)) (n i64) (ts (ptr i64 mut))) -> i64
  (slice-sub bytes p 2048 256)
  (let ((start i64 (call-leaf now ts)) (remaining i64 n) (acc i64 0))
    (while (> remaining 0)
      (set! acc (bit-xor acc (call-leaf crc32c_sw bytes)))
      (set! remaining (- remaining 1)))
    (return (call-leaf finish ts start acc))))
