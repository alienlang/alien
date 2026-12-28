;;; bench/leaf_cabi/harness_new.als -- Appended to harness.als for an object with leaf entries. It adds the forced-slow
;;; arms: direct calls of xa_lf_slow_<c-sym>, which run_bench.aln globalizes and links under names that a leaf may import.

(extern-leaf slow_pkt "hb_slow_pkt_parse" ((p i64) (out i64)) -> i64)
(extern-leaf slow_add1 "hb_slow_add1_int_pure" ((x i64)) -> i64)
(extern-leaf slow_rd "hb_slow_read_u8" ((p i64)) -> i64)
(extern-leaf slow_wr "hb_slow_write_i32" ((p i64) (v i64)) -> i64)
(extern-leaf slow_mix "hb_slow_u64_mix" ((a i64) (b i64)) -> i64)

(def- new_layout () -> i64 (return 1))

(def- s_pkt ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_buf)) (o i64 (call-leaf at_out)))
    (while (< i n) (set! s (+ s (call-leaf slow_pkt p o))) (set! i (+ i 1)))
    (return s)))
(def- s_add1 ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n) (set! s (+ s (call-leaf slow_add1 (bit-and i 1023)))) (set! i (+ i 1)))
    (return s)))
(def- s_rd ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_buf)))
    (while (< i n) (set! s (+ s (call-leaf slow_rd p))) (set! i (+ i 1)))
    (return s)))
(def- s_wr ((n i64)) -> i64
  (let ((i i64 0) (s i64 0) (p i64 (call-leaf at_w32)))
    (while (< i n) (set! s (+ s (call-leaf slow_wr p (bit-and i 1023)))) (set! i (+ i 1)))
    (return s)))
(def- s_mix ((n i64)) -> i64
  (let ((i i64 0) (s i64 0))
    (while (< i n)
      (set! s (+ s (call-leaf slow_mix (bit-or i (shl 1 61)) (bit-or (shl i 3) (shl 1 63)))))
      (set! i (+ i 1)))
    (return s)))

;; Run forced-slow loop which, in the kernel order of the ARM lines.
(def- slow_loop ((which i64) (n i64)) -> i64
  (cond
    ((= which 0) (return (call-leaf s_pkt n)))
    ((= which 1) (return (call-leaf s_add1 n)))
    ((= which 2) (return (call-leaf s_rd n)))
    ((= which 3) (return (call-leaf s_wr n)))
    (else (return (call-leaf s_mix n)))))

;; Checks 12 and 13: every forced-slow entry returns and stores what its kernel does, called directly and from the nested
;; entry. The output word at out holds the sum that pkt_parse stored there.
(def- slow_verify ((buf i64) (out i64) (w32 i64) (ma i64) (mb i64)) -> i64
  (let ((sum i64 (call-leaf rd64 out)))
    (call-leaf wr64 out 0)
    (if (or (!= (call-leaf slow_pkt buf out) 1) (!= (call-leaf rd64 out) sum)) (return 12)))
  (if (or (!= (call-leaf slow_add1 5) 6) (!= (call-leaf slow_rd buf) (call-leaf rd8 buf))) (return 12))
  (if (or (!= (call-leaf slow_wr w32 9) 1) (!= (bit-and (call-leaf rd64 w32) 0xffffffff) 9)) (return 12))
  (if (!= (call-leaf slow_mix ma mb) (call-leaf ref_u64_mix ma mb)) (return 12))
  (static-set! nest_mode 2)
  (return (if (= (call-leaf nest_run 3) (bit-and (* (call-leaf rd8 buf) 3) 1)) 0 13)))
