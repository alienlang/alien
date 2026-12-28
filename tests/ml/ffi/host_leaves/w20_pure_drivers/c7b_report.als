;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_report.als -- Part 2 of the C7B leaf oracle: packing of the RecSys report.
;;; Every counter edge, every wrong length, one nonfinite value per slot, and 2048 random f64 bit patterns (NaN payloads,
;;; subnormals, DBL_MAX, -0.0), compared with the C code that the leaves replaced. Planted faults must fail a "rep" check.

(extern-leaf pack_meta "c7b_rs_report_pack_meta"
  ((times i64) (tn i64) (steps i64) (batch i64) (gpus i64) (bytes_n i64) (out i64) (n i64)) -> i64)
(extern-leaf pack_slots "c7b_rs_report_pack_slots" ((stats i64) (sn i64) (vals i64) (vn i64) (out i64) (n i64)) -> i64)

(def- finite ((bits i64)) -> i64 (return (if (= (bit-and (shr bits 52) 2047) 2047) 0 1)))
(def- u32_ok ((v i64)) -> i64 (return (if (and (>= v 0) (<= v 4294967295)) 1 0)))

;; The C initializer of the seven header words. Rejections leave out untouched.
(def- ref_meta ((times i64) (tn i64) (steps i64) (batch i64) (gpus i64) (size i64) (out i64) (n i64)) -> i64
  (if (or (= times 0) (= out 0) (!= tn 24) (!= n 56)) (return 0))
  (if (or (= (call-leaf u32_ok steps) 0) (= (call-leaf u32_ok batch) 0) (= (call-leaf u32_ok gpus) 0)) (return 0))
  (if (or (< size 0) (>= size 576460752303423488)) (return 0))
  (call-leaf c_memcpy out times 24)
  (call-leaf st64 (+ out 24) steps) (call-leaf st64 (+ out 32) batch) (call-leaf st64 (+ out 40) gpus)
  (call-leaf st64 (+ out 48) size)
  (return 1))
;; The C layout of the 19 values, 7 statistics and then 3 tasks of 4, and its test of each for a finite number.
(def- ref_slots ((stats i64) (sn i64) (vals i64) (vn i64) (out i64) (n i64)) -> i64
  (let ((mask i64 0) (i i64 0))
    (if (or (= stats 0) (= vals 0) (= out 0) (!= sn 56) (!= vn 96) (!= n 152)) (return -1))
    (call-leaf c_memcpy out stats 56)
    (call-leaf c_memcpy (+ out 56) vals 96)
    (while (< i 19)
      (set! mask (bit-or mask (shl (call-leaf finite (call-leaf ld64 (+ out (* i 8)))) i)))
      (set! i (+ i 1)))
    (return mask)))

(def- same ((a i64) (b i64) (n i64)) -> i64
  (return
    (cond
      ((= n 0) 1)
      ((= (call-leaf c_int (call-leaf c_memcmp a b n)) 0) 1)
      (t 0))))
;; The outputs start with known bytes, because a rejected call must leave them alone.
(def- filled ((n i64)) -> i64
  (let ((p i64 (call-leaf alloc n))) (if (> n 0) (call-leaf c_memset p 0xA5 n)) (return p)))
(def- meta_case ((times i64) (tn i64) (steps i64) (batch i64) (gpus i64) (size i64) (n i64)) -> i64
  (let ((want i64 (call-leaf filled n)) (got i64 (call-leaf filled n)) (in i64 (call-leaf dup times tn)) (e i64 0))
    (set! e (call-leaf ref_meta in tn steps batch gpus size want n))
    (if (!= (call-leaf pack_meta in tn steps batch gpus size got n) e) (call-leaf die (bytes "rep meta rc")))
    (if (or (= (call-leaf same got want n) 0) (= (call-leaf same in times tn) 0))
      (call-leaf die (bytes "rep meta bits")))
    (call-leaf c_free want) (call-leaf c_free in)
    (return (call-leaf c_free got))))
;; v is the address of 20 values.
(def- slot_case ((v i64) (sn i64) (vn i64) (n i64)) -> i64
  (let ((want i64 (call-leaf filled n)) (got i64 (call-leaf filled n)) (stats i64 (call-leaf dup v sn))
        (vals i64 (call-leaf dup (+ v 56) vn)) (e i64 0))
    (set! e (call-leaf ref_slots stats sn vals vn want n))
    (if (!= (call-leaf pack_slots stats sn vals vn got n) e) (call-leaf die (bytes "rep slots mask")))
    (if (= (call-leaf same got want n) 0) (call-leaf die (bytes "rep slots bits")))
    (call-leaf c_free want) (call-leaf c_free got) (call-leaf c_free stats)
    (return (call-leaf c_free vals))))

(const-table counts (array i64 9)
  (-9223372036854775808 -1 0 1 7 4294967294 4294967295 4294967296 9223372036854775807))
(const-table sizes (array i64 7) (-9223372036854775808 -1 0 1 576460752303423487 576460752303423488
                                     9223372036854775807))
(def- meta_counts ((v i64)) -> i64
  (let ((i i64 0) (j i64 0) (k i64 0) (b i64 0))
    (while (< i 9)
      (set! j 0)
      (while (< j 9)
        (set! k 0)
        (while (< k 9)
          (set! b 0)
          (while (< b 7)
            (call-leaf meta_case v 24 (table-ref counts i) (table-ref counts j) (table-ref counts k)
                (table-ref sizes b) 56)
            (set! b (+ b 1)))
          (set! k (+ k 1)))
        (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return 0)))
(def- wrong_lengths ((v i64)) -> i64
  (let ((d i64 0))
    (while (<= d 32) (call-leaf meta_case v d 3 5 2 99 56) (set! d (+ d 1)))
    (set! d 0) (while (<= d 64) (call-leaf meta_case v 24 3 5 2 99 d) (set! d (+ d 1)))
    (set! d 0) (while (<= d 64) (call-leaf slot_case v d 96 152) (set! d (+ d 1)))
    (set! d 0) (while (<= d 104) (call-leaf slot_case v 56 d 152) (set! d (+ d 1)))
    (set! d 0) (while (<= d 160) (call-leaf slot_case v 56 96 d) (set! d (+ d 1)))
    (return 0)))

(const-table special (array u64 15)
  (0 0x8000000000000000 1 0x000FFFFFFFFFFFFF 0x0010000000000000 0x7FE0000000000000 0x7FEFFFFFFFFFFFFF 0xFFEFFFFFFFFFFFFF
   0x7FF0000000000000 0xFFF0000000000000 0x7FF8000000000000 0xFFF8000000000123 0x7FF0000000000001 0x7FFFFFFFFFFFFFFF
   0x3FF0000000000000))
;; Quiet NaN, infinity and minus infinity.
(const-table nonfinite (array u64 3) (0x7FF8000000000000 0x7FF0000000000000 0xFFF0000000000000))
(def- rnd_f64 () -> i64
  (let ((r i64 (call-leaf rnd)))
    (if (= (bit-and r 1) 1) (return (call-leaf rnd)))
    (return (table-ref special (urem (shr r 8) 15)))))
(def- one_nonfinite ((v i64)) -> i64
  (let ((i i64 0) (s i64 0) (at i64 0) (was i64 0))
    (while (< i 19)
      (set! at (+ v (* i 8))) (set! was (call-leaf ld64 at)) (set! s 0)
      (while (< s 3)
        (call-leaf st64 at (table-ref nonfinite s))
        (call-leaf slot_case v 56 96 152)
        (set! s (+ s 1)))
      (call-leaf st64 at was)
      (set! i (+ i 1)))
    (return 0)))
(def- random_values ((v i64)) -> i64
  (let ((it i64 0) (i i64 0) (a i64 0) (b i64 0) (c i64 0))
    (while (< it 2048)
      (set! i 0)
      (while (< i 20) (call-leaf st64 (+ v (* i 8)) (call-leaf rnd_f64)) (set! i (+ i 1)))
      (set! a (shr (call-leaf rnd) 32)) (set! b (shr (call-leaf rnd) 32)) (set! c (shr (call-leaf rnd) 32))
      (call-leaf meta_case v 24 a b c (shr (call-leaf rnd) 5) 56)
      (call-leaf slot_case v 56 96 152)
      (set! it (+ it 1)))
    (return 0)))
(def- null_buffers () -> i64
  (let ((times i64 (call-leaf zalloc 24)) (stats i64 (call-leaf zalloc 56)) (vals i64 (call-leaf zalloc 96))
        (meta i64 (call-leaf alloc 56)) (all i64 (call-leaf alloc 152)))
    (if (!= (call-leaf pack_meta 0 24 1 1 1 1 meta 56) 0) (call-leaf die (bytes "rep null times")))
    (if (!= (call-leaf pack_meta times 24 1 1 1 1 0 56) 0) (call-leaf die (bytes "rep null meta")))
    (if (!= (call-leaf pack_slots 0 56 vals 96 all 152) -1) (call-leaf die (bytes "rep null stats")))
    (if (!= (call-leaf pack_slots stats 56 0 96 all 152) -1) (call-leaf die (bytes "rep null vals")))
    (if (!= (call-leaf pack_slots stats 56 vals 96 0 152) -1) (call-leaf die (bytes "rep null all")))
    (call-leaf c_free times) (call-leaf c_free stats) (call-leaf c_free vals) (call-leaf c_free meta)
    (return (call-leaf c_free all))))
(def- scaled ((n i64)) -> i64 (return (f64->bits (f64* (i64->f64 n) 1.25))))
(def- test_report_pack () -> i64
  (let ((v i64 (call-leaf alloc 160)) (i i64 0))
    (while (< i 20) (call-leaf st64 (+ v (* i 8)) (call-leaf scaled (+ i 1))) (set! i (+ i 1)))
    (call-leaf meta_counts v)
    (call-leaf wrong_lengths v)
    (call-leaf one_nonfinite v)
    (call-leaf random_values v)
    (call-leaf null_buffers)
    (return (call-leaf c_free v))))
