;;; Byte work of layout_driver.aln in true i64 on every target: check stages, block addresses, 64-bit call arguments,
;;; canaries, seeded draws and digests. Pins are recorded digests over this 32,000-round seeded corpus (original C11
;;; am_layout_v2.c was last pure C11 in 438ae5eb1f, last present in e5788712fc, and deleted in 1ab316c6bc in favor of
;;; am_layout_leaf_s.aln and this suite's prior Alien prefix-sum model).

;; One digest each for corpus checks 200 to 208.
(const-table Pins (array u64 9)
  (0x05b18ee06e93139e 0xb7a4ab5528e067cd 0x7d0b6417c0607e46 0xb7dc9efac900ae1d 0xc1e18e4d714fc19a
   0xf769e2c9737a3131 0xdef507ad1f7d8519 0x7788d31d297ab34b 0xcf0f59a95c20834f))
;; The tree and the prefix sums for heights 100, 16, 50, 200 and 40.
(const-table Golden (array i64 12) (0 100 116 50 366 40 0 100 116 166 366 406))
(const-table Edges (array i64 7)
  (-9223372036854775808 9223372036854775807 0 -1 70368744177664 70368744177665 -70368744177665))

(static-i64 stage 255)
(static-i64 failed 0)
(static-i64 rng 0)
(static-buf slots 80)
(static-buf draws 96)
(static-buf digests 72)

;; A fresh run: nothing failed, empty digests and the corpus seed.
(def am_lv_reset () -> i64
  (static-set! stage 255)
  (static-set! failed 0)
  (static-set! rng 0x9d2c5680a1b3f017)
  (slice-memset! digests 0 0 72)
  (return 0))

;; The running check, its exit code if it fails or faults, and the first check that failed.
(def am_lv_stage ((k i64)) -> i64 (static-set! stage k) (return 0))
(def am_lv_current () -> i64 (return (static-get stage)))
(def am_lv_failed () -> i64 (return (static-get failed)))
(def am_lv_fail () -> i64
  (if (= (static-get failed) 0) (static-set! failed (static-get stage)))
  (return (static-get failed)))

;; Addresses of the driver's blocks.
(def am_lv_keep ((k i64) (v i64)) -> i64 (put-u64! slots (* k 8) v) (return v))
(def am_lv_slot ((k i64)) -> i64 (return (load-u64 slots (* k 8))))

;; An Alien fixnum has 61 bits and every test value far fewer, so the ends of the fixnum range stand for the ends of
;; the i64 range, and 2^57 + j for draw j.
(def- widen ((v i64)) -> i64
  (if (>= v 576460752303423488) (return (+ 9223372036854775807 (- v 1152921504606846975))))
  (if (<= v -576460752303423488) (return (+ -9223372036854775808 (- v -1152921504606846976))))
  (if (and (>= v 144115188075855872) (< v 144115188075855884))
    (return (load-u64 draws (* (- v 144115188075855872) 8))))
  (return v))

;; The inverse for a result. A wrong value that stands for nothing reads as -2, which no check expects.
(def- narrow ((x i64)) -> i64
  (if (>= x 8646911284551352320) (return (- 1152921504606846975 (- 9223372036854775807 x))))
  (if (<= x -8646911284551352320) (return (+ -1152921504606846976 (- x -9223372036854775808))))
  (if (or (>= x 576460752303423488) (<= x -576460752303423488)) (return -2))
  (return x))

;; The arguments of one host call, and reads of a 64-bit value, a golden and a small draw.
(def am_lv_args ((q (slice u8 mut)) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64)) -> i64
  (put-u64! q 0 (call-leaf widen a))
  (put-u64! q 8 (call-leaf widen b))
  (put-u64! q 16 (call-leaf widen c))
  (put-u64! q 24 (call-leaf widen d))
  (put-u64! q 32 (call-leaf widen e))
  (put-u64! q 40 (call-leaf widen f))
  (put-u64! q 48 (call-leaf widen g))
  (put-u64! q 56 (call-leaf widen h))
  (return 0))
(def am_lv_word ((p (slice u8))) -> i64 (return (call-leaf narrow (load-u64 p 0))))
(def am_lv_golden ((i i64)) -> i64 (return (table-ref Golden i)))
(def am_lv_drawn ((j i64)) -> i64 (return (call-leaf narrow (load-u64 draws (* j 8)))))

;; Poison every byte, and check whether a call left a span untouched.
(def am_lv_poison ((p (slice u8 mut))) -> i64
  (slice-memset! p 0 165 (len p)) (return 0))
(def am_lv_clean ((p (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len p)) (if (!= (at p i) 165) (return 0)) (set! i (+ i 1)))
    (return 1)))

;; Fold a value, or every 32-bit word of a block, into the digest of corpus check k, and compare it with its pin.
(def am_lv_mix ((k i64) (v i64)) -> i64
  (let* ((at i64 (* (- k 200) 8))
         (h i64 (* (bit-xor (load-u64 digests at) v) 0x100000001b3)))
    (put-u64! digests at (bit-xor h (shr h 29)))
    (return 0)))
(def am_lv_fold ((k i64) (p (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len p)) (call-leaf am_lv_mix k (load-u32 p i)) (set! i (+ i 4)))
    (return 0)))
(def am_lv_pinned ((k i64)) -> i64
  (return (if (= (load-u64 digests (* (- k 200) 8)) (table-ref Pins (- k 200))) 1 0)))

;; xorshift64, and a 64-bit value that is mostly an edge.
(def- draw () -> i64
  (let ((x i64 (static-get rng)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (static-set! rng x)
    (return x)))
(def- wild () -> i64
  (let ((v i64 (call-leaf draw)))
    (return (if (< (urem v 8) 7) (table-ref Edges (urem v 8)) (shr (call-leaf draw) 1)))))
(def- below ((n i64)) -> i64 (return (urem (call-leaf draw) n)))
(def- int32 () -> i64 (return (sar (shl (call-leaf draw) 32) 32)))

;; Draw the list dimensions before allocating the input slice.
(def am_lv_round ((r i64)) -> i64
  (let ((n i64 (call-leaf below (if (= (urem r 100) 0) 3000 40))))
    (put-u64! draws 8 (+ n (call-leaf below 3)))
    (let ((h i64 (call-leaf int32))) (put-u64! draws 16 (sar h (call-leaf below 32))))
    (return n)))
(def am_lv_seed ((seed (slice u8 mut)) (r i64)) -> i64
  (let ((i i64 0))
    (while (< i (len seed))
      (put-u32! seed i (bit-and (if (= (urem r 3) 0) (call-leaf int32) (call-leaf below 200)) 4294967295))
      (set! i (+ i 4)))
    (return 0)))

;; Query k of a list of n rows and this total: y, viewport, prefix index, overscan, the three anchor offsets, row,
;; anchor, height, scroll and half the height.
(def am_lv_draw ((n i64) (k i64) (total i64)) -> i64
  (put-u64! draws 0 (if (!= (bit-and k 1) 0) (call-leaf wild) (call-leaf below (+ total 2))))
  (put-u64! draws 8 (if (!= (bit-and k 2) 0) (call-leaf wild) (call-leaf below 6000)))
  (put-u64! draws 16 (call-leaf below (+ n 3)))
  (put-u64! draws 24 (if (!= (bit-and k 4) 0) (bit-and (call-leaf draw) 4294967295) (call-leaf below 70)))
  (put-u64! draws 32 (call-leaf wild))
  (put-u64! draws 40 (call-leaf wild))
  (put-u64! draws 48 (call-leaf wild))
  (put-u64! draws 56 (call-leaf below (+ n 1)))
  (put-u64! draws 64 (call-leaf below (+ n 2)))
  (let ((h i64 (if (!= (bit-and k 1) 0) (call-leaf int32) (call-leaf below 400))))
    (put-u64! draws 72 h)
    (put-u64! draws 88 (/ h 2)))
  (put-u64! draws 80 (if (!= (bit-and k 4) 0) (call-leaf wild) (call-leaf below (+ total 2))))
  (return 0))
