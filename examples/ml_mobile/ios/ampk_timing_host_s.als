;;; examples/ml_mobile/ios/ampk_timing_host_s.als -- Command line and verdict of the Apple charged-bound host.
;;; Freestanding and hidden. Link it with ampk_timing_host.aln, never into libampk.a.

;; Mirrors host_cfg in ampk_timing_host.aln. `option` is the option still waiting for its value and `seen` is nonzero
;; after the first argument that follows the model path.
(struct-layout HostCfg
  (path u64) (threads u32) (weights u32) (ceiling u64) (r1_bytes u64) (r1_spread u64)
  (drop_free_mb u64) (drop_discard_mb u64) (option u32) (seen u32))

;; Options that take a value, numbered from 1.
(const-bytes HOST_OPTIONS "--threads
--weights
--ceiling
--r1
--r1-spread
--drop-free-mb
--drop-discard-mb
")

;; Number of the option that equals arg, or 0.
(def- host_option ((arg (slice u8))) -> i64
  (let ((row i64 1) (i i64 0) (n i64 0) (same i64 1))
    (while (< i (len HOST_OPTIONS))
      (let ((c i64 (at HOST_OPTIONS i)))
        (if (= c 10)
          (progn
            (if (and (= same 1) (= n (len arg))) (return row))
            (set! row (+ row 1))
            (set! n 0)
            (set! same 1))
          (progn
            (if (or (>= n (len arg)) (< n 0)) (set! same 0) (if (!= (at arg n) c) (set! same 0)))
            (set! n (+ n 1)))))
      (set! i (+ i 1)))
    (return 0)))

;; Store the decimal arg at byte offset off of cfg, as u32 or u64. Returns 0 unless it is all digits and in lo..hi unsigned.
(def- host_number ((cfg (slice u8 mut)) (off i64) (wide i64) (arg (slice u8)) (lo i64) (hi i64)) -> i64
  (let ((v i64 0) (i i64 0))
    (if (<= (len arg) 0) (return 0))
    (while (< i (len arg))
      (let ((d i64 (- (at arg i) 48)))
        (if (or (< d 0) (> d 9) (!= (umulh v 10) 0) (u> (* v 10) (- -1 d))) (return 0))
        (set! v (+ (* v 10) d)))
      (set! i (+ i 1)))
    (if (or (u< v lo) (u> v hi)) (return 0))
    (if (!= wide 0) (put-u64! cfg off v) (put-u32! cfg off (bit-and v 4294967295)))
    (return 1)))

;; Read the value of --weights: copy (0) or map (1).
(def- host_weights ((cfg (slice u8 mut)) (arg (slice u8))) -> i64
  (if (= (len arg) 4)
    (if (= (load-u32 arg 0) 2037411683) (progn (field-put! HostCfg weights cfg 0 0) (return 1))))
  (if (= (len arg) 3)
    (if (and (= (at arg 0) 109) (= (at arg 1) 97) (= (at arg 2) 112))
      (progn (field-put! HostCfg weights cfg 0 1) (return 1))))
  (return 0))

;; Read the next argument after the model path into cfg: an option, its value, or first of all a bare thread count.
;; Returns 0 for an invalid one. A nonzero `option` after the last argument means that its value is missing.
(def ampk_host_arg ((cfg (slice u8 mut)) (arg (slice u8))) -> i64
  (if (or (slice-null? cfg) (slice-null? arg) (!= (len cfg) (sizeof HostCfg))) (return 0))
  (let ((o i64 (field-get HostCfg option cfg 0)) (first i64 (field-get HostCfg seen cfg 0)))
    (field-put! HostCfg seen cfg 0 1)
    (field-put! HostCfg option cfg 0 0)
    (if (= o 0)
      (let ((next i64 (call-leaf host_option arg)))
        (field-put! HostCfg option cfg 0 (bit-and next 7))
        (if (or (!= next 0) (!= first 0)) (return (if (!= next 0) 1 0)))
        (set! o 1)))
    (if (= o 1) (return (call-leaf host_number cfg (offsetof HostCfg threads) 0 arg 1 64)))
    (if (= o 2) (return (call-leaf host_weights cfg arg)))
    (if (= o 3) (return (call-leaf host_number cfg (offsetof HostCfg ceiling) 1 arg 1 -1)))
    (if (= o 4) (return (call-leaf host_number cfg (offsetof HostCfg r1_bytes) 1 arg 0 -1)))
    (if (= o 5) (return (call-leaf host_number cfg (offsetof HostCfg r1_spread) 1 arg 0 -1)))
    (if (= o 6) (return (call-leaf host_number cfg (offsetof HostCfg drop_free_mb) 1 arg 0 1024)))
    (return (call-leaf host_number cfg (offsetof HostCfg drop_discard_mb) 1 arg 0 1024))))

;; Unsigned sum that stays at the maximum instead of wrapping.
(def- host_add ((a i64) (b i64)) -> i64
  (return (if (u> a (- -1 b)) -1 (+ a b))))

;; Judge one run (docs/designs/ml/alien-ml-mobile-design.md, Section 7.4). Writes the baseline tolerance (spread plus 1 MiB)
;; and the peak's excursion above the baseline to out. Returns 3 when the baseline dropped by more than the tolerance, 1
;; when the excursion exceeds the budget, else 0. Without a full record it is 3 as well.
(def ampk_host_verdict ((out (slice u8 mut)) (pre i64) (r1 i64) (spread i64) (peak i64) (post i64) (budget i64)) -> i64
  (if (or (slice-null? out) (!= (len out) 16)) (return 3))
  (let ((tol i64 (call-leaf host_add spread 1048576)) (over i64 (if (u> peak pre) (- peak pre) 0)))
    (put-u64! out 0 tol)
    (put-u64! out 8 over)
    (if (u< (call-leaf host_add post tol) (call-leaf host_add pre r1)) (return 3))
    (return (if (u> over budget) 1 0))))
