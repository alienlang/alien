;;; tests/multi_target/ffi/ffi_b_drivers/ft2_bench.als -- Zero-GC native C-ABI timing loop for fast_tramp_v2_test.

(extern-leaf nl_p6 "nl_p6" ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64)

;; Call nl_p6(i, 1, 2, 3, 4, 5) for i in [0, n) directly via C ABI and return accumulated sink.
(def ft2_bench_p6 ((n i64) (init i64)) -> i64
  (let ((i i64 0) (sink i64 init))
    (while (< i n)
      (set! sink (+ sink (call-leaf nl_p6 i 1 2 3 4 5)))
      (set! i (+ i 1)))
    (return sink)))
