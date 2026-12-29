;;; tests/multi_target/ffi/ffi_b_drivers/w5_satc_buf.als -- 80 KiB canary buffer for Group 9 standalone TC anchor
;;; checks (covers full ~74 KiB TC layout if caller r15/x28 were mistakenly treated as an Alien TC).

(static-buf g_satc_buf 81920 :align 64 :export)

;; Count non-zero bytes in g_satc_buf[0..81920).
(def satc_buf_dirty () -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i 81920)
      (if (!= (load-u8 g_satc_buf i) 0)
        (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))
