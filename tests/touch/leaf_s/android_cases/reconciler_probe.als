;;; Append this independent AMBP tape oracle to the shipped Android leaf in scratch.

(static-buf ext 24 :align 8)
(static-buf old 104 :align 8)
(static-buf new 104 :align 8)
(static-buf empty 1)
(static-buf packet 42 :align 8)
(const-table widths (array u8 16) (0 5 4 1 8 4 12 12 10 8 6 9 20 56 16 16))

;; Check every opcode width and both signed and unsigned invalid inputs.
(def- check-widths () -> i64
  (if (or (!= (call-leaf am_and_s_op_need -1) 0) (!= (call-leaf am_and_s_op_need 17) 0)
          (!= (call-leaf am_and_s_op_need 256) 0)) (return 11))
  (let ((i i64 0))
    (while (< i 16)
      (if (!= (call-leaf am_and_s_op_need i) (table-ref widths i)) (return 11))
      (set! i (+ i 1))))
  (return 0))

;; Compute staging size in bytes, independently of the leaf's word arithmetic.
(def- check-plan ((p (slice u8 mut)) (n i64) (count i64)) -> i64
  (put-u32! p 16 count)
  (let ((wire i64 (* 8 (+ 8 (sdiv n 2)))) (ops i64 (+ 32 (* 72 count))))
    (let ((need i64 (if (< ops wire) ops wire)))
      (put-u64! ext 0 77)
      (if (> need 32)
        (progn
          (if (!= (call-leaf am_and_s_plan 18 p n (- need 8) 0 ext 0 16 0 0)
                  (+ -2147483648 (sdiv need 8))) (return 12))
          (if (!= (load-u64 ext 0) 77) (return 13))))
      (if (!= (call-leaf am_and_s_plan 18 p n need 0 ext 0 16 0 0) 0) (return 14))
      (if (or (!= (load-u64 ext 0) need) (!= (load-u64 ext 8) 0) (!= (load-u64 ext 16) n)) (return 15))))
  (return 0))

;; Invalid headers take precedence over capacity without mutating the extent.
(def- check-rejects ((p (slice u8 mut))) -> i64
  (put-u32! p 16 100) (put-u64! ext 0 77)
  (if (or (!= (call-leaf am_and_s_plan 18 p 320 32 0 ext 0 15 0 0) -1)
          (!= (call-leaf am_and_s_plan 18 p 320 32 0 ext 0 129 0 0) -1)) (return 16))
  (if (!= (call-leaf am_and_s_plan 18 p 320 32 0 ext 0 16 1 0) -7) (return 17))
  (if (or (!= (call-leaf am_and_s_plan 18 p 219 32 0 ext 0 16 0 0) -6)
          (!= (call-leaf am_and_s_plan 18 p 320 31 0 ext 0 16 0 0) -9)) (return 18))
  (put-u16! p 6 0) (put-u32! p 12 8)
  (if (or (!= (call-leaf am_and_s_plan 18 p 320 32 0 ext 0 16 1 6) -8)
          (>= (call-leaf am_and_s_plan 18 p 320 32 0 ext 0 16 1 7) -100)) (return 19))
  (if (!= (load-u64 ext 0) 77) (return 13))
  (put-u16! p 6 1) (put-u32! p 12 1) (return 0))

;; Compare legacy and current dispatch for every truncation and the exact tape words.
(def- check-dispatch ((p (slice u8 mut))) -> i64
  (put-u32! p 16 1)
  (put! p 20 12)
  (put-u32! p 21 2147483649)
  (put-u32! p 25 0xffffffef)
  (put-u32! p 29 27)
  (put-u32! p 33 43)
  (put-u32! p 37 53)
  (slice-sub no-array empty 0 0)
  (let ((n i64 20))
    (while (<= n 42)
      (slice-sub wire p 0 n)
      (let ((a i64 (call-leaf am_and_s_call 2 wire old no-array n 0 16 0 0 0 0))
            (b i64 (call-leaf am_and_s_call 18 wire new no-array n 0 16 0 0 0 0)))
        (if (or (!= a b)
              (!= a
                (cond
                  ((< n 22) -6)
                  ((< n 41) -10)
                  ((= n 41) 1)
                  (t -281))))
          (return 20))
        (if (!= (slice-memcmp old 0 new 0 104) 0) (return 21)))
      (set! n (+ n 1))))
  (if (or (!= (load-u64 new 32) 0x800000010000000c) (!= (load-u64 new 40) 0x1bffffffef)
          (!= (load-u64 new 48) 0x350000002b)) (return 21))
  (return 0))

;; Cover both sides of the staging minimum over the full count range.
(def reconciler_leaf_probe () -> i64
  (put-u32! packet 0 0x50424d41) (put-u16! packet 4 1) (put-u16! packet 6 1)
  (put-u32! packet 8 1) (put-u32! packet 12 1)
  (slice-sub header packet 0 20)
  (let ((rc i64 (call-leaf check-widths)) (i i64 0) (seed i64 149))
    (if (!= rc 0) (return rc))
    (set! rc (call-leaf check-rejects header)) (if (!= rc 0) (return rc))
    (set! rc (call-leaf check-plan header 20 0)) (if (!= rc 0) (return rc))
    (set! rc (call-leaf check-plan header 4194304 65536)) (if (!= rc 0) (return rc))
    (while (< i 4096)
      (set! seed (+ (* seed 1664525) 1013904223))
      (let ((count i64 (bit-and (shr seed 16) 65535)))
        (set! rc (call-leaf check-plan header (+ 20 (+ (* 2 count) (bit-and seed 2097151))) count)))
      (if (!= rc 0) (return rc))
      (set! i (+ i 1)))
    (return (call-leaf check-dispatch packet))))
