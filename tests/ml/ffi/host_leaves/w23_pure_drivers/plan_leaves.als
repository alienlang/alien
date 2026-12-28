;;; tests/ml/ffi/host_leaves/w23_pure_drivers/plan_leaves.als -- Direct C-ABI driver of the eight planning and validation
;;; exports of ext/ml/kernels/rt_ops_plan_leaves.aln: fixed regressions, differentials against reference oracles that
;;; transcribe the int64 checks of the C code the leaf replaced, and crafted hash collisions. The process runs with FP
;;; traps on. m18_w1c_rt_ops_fs_test.aln joins this file to prelude.als and links it against the audited leaf object.
;;;
;;; Usage: driver [CASES [untimed]]. CASES defaults to 133000. `untimed` skips the verdict on the collision timings, for runs
;;; under Valgrind. Linux x86-64 with glibc only: the FE_* bits, the clock id and feenableexcept are not portable.

(extern-leaf lf_plan "mlops_copy_strided_plan"
  ((rank i64) (sh i64) (shn i64) (is i64) (isn i64) (os i64) (osn i64) (pb i64) (pbn i64)) -> i64)
(extern-leaf lf_csr "mlops_csr_validate"
  ((offs i64) (offsn i64) (nb i64) (lim i64) (vals i64) (valsn i64) (vmax i64) (flags i64)) -> i64)
(extern-leaf lf_hash "mlops_kv_slot_hash" ((flat i64) (mask i64)) -> i64)
(extern-leaf lf_copies "mlops_kv_validate_copies"
  ((c i64) (cn i64) (nc i64) (nblk i64) (bsz i64) (sb i64) (sbn i64) (db i64) (dbn i64) (nw i64)) -> i64)
(extern-leaf lf_small "mlops_kv_validate_slots_small" ((m i64) (mn i64) (nt i64) (nblk i64) (bsz i64)) -> i64)
(extern-leaf lf_bitset "mlops_kv_validate_slots_bitset"
  ((m i64) (mn i64) (nt i64) (nblk i64) (bsz i64) (bits i64) (bitsn i64)) -> i64)
(extern-leaf lf_slots "mlops_kv_validate_slots_hash"
  ((m i64) (mn i64) (nt i64) (nblk i64) (bsz i64) (ht i64) (htn i64) (cap i64)) -> i64)
(extern-leaf lf_paged "mlops_paged_attn_validate"
  ((ql i64) (qln i64) (sl i64) (sln i64) (bt i64) (btn i64) (pa i64) (pan i64)) -> i64)
(extern-leaf c_strtol "strtol" ((s i64) (end i64) (base i64)) -> i64)
(extern-leaf c_clock "clock_gettime" ((id i64) (ts i64)) -> i64)
(extern-leaf c_fe_clear "feclearexcept" ((bits i64)) -> i64)
(extern-leaf c_fe_trap "feenableexcept" ((bits i64)) -> i64)

(const-table Hostile (array i64 16)
  (0 1 -1 2 9223372036854775807 -9223372036854775808 9223372036854775806 -9223372036854775807 2147483648 2147483649
   4294967296 4611686018427387904 -4611686018427387904 1073741825 1152921504606846976 3037000499))
;; Token positions of the collision maps. -2 is the last token, -1 none.
(const-table Places (array i64 7) (0 1 63 64 2048 -2 -1))

;; Mostly values of magnitude up to `small`, sometimes a hostile one, so the common and the overflow paths both run.
(def- pick ((small i64)) -> i64
  (let ((r i64 (call-leaf rnd)) (v i64 0))
    (if (= (bit-and r 7) 0) (return (table-ref Hostile (bit-and (shr r 8) 15))))
    (set! v (urem (shr r 8) (+ small 1)))
    (if (and (!= (bit-and r 0x100000) 0) (!= (bit-and r 16) 0)) (set! v (- v (urem (shr r 3) (+ small 1)))))
    (return v)))

;; ---- Reference oracles ----

;; Wrapped product or sum, and 1 when it doesn't fit in an int64.
(def- mul_o ((a i64) (b i64)) -> (values i64 i64)
  (return (values (* a b) (if (= (mulh a b) (sar (* a b) 63)) 0 1))))
(def- add_o ((a i64) (b i64)) -> (values i64 i64)
  (let ((r i64 (+ a b))) (return (values r (shr (bit-and (bit-xor a r) (bit-xor b r)) 63)))))

(def- at8 ((p i64) (i i64)) -> i64 (return (call-leaf ld (+ p (shl i 3)))))
(def- at4 ((p i64) (i i64)) -> i64 (return (call-leaf ldi (+ p (shl i 2)))))
(def- to8 ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf st (+ p (shl i 3)) v)))
(def- to4 ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf sti (+ p (shl i 2)) v)))

;; 1, or 0 when an index bound of the strided copy leaves int64. Writes the four extents to `ext`: input min and max, then
;; output min and max. `out` is the plan block, whose words 4 and 12 on hold the normalized strides.
(def- ref_extents ((rank i64) (sh i64) (ext i64) (out i64)) -> i64
  (let ((d i64 0) (side i64 0) (span i64 0) (at i64 0))
    (while (< d rank)
      (set! span (- (call-leaf at8 sh d) 1))
      (set! side 0)
      (while (and (> span 0) (< side 2))
        (let-mv ((step i64) (over i64)) (call-leaf mul_o span (call-leaf at8 out (+ (+ 4 (* side 8)) d)))
          (if (!= over 0) (return 0))
          (set! at (+ (* side 2) (if (>= step 0) 1 0)))
          (let-mv ((sum i64) (wrap i64)) (call-leaf add_o (call-leaf at8 ext at) step)
            (if (!= wrap 0) (return 0))
            (call-leaf to8 ext at sum)))
        (set! side (+ side 1)))
      (set! d (+ d 1)))
    (return 1)))

;; The strided copy planner. cfg holds the input offset and size, then the output offset and size, in elements.
(def- ref_plan ((rank i64) (sh i64) (is i64) (os i64) (cfg i64) (out i64) (ext i64)) -> i64
  (let ((d i64 0) (n i64 0) (total i64 1) (ex i64 1) (ic i64 1) (oc i64 1))
    (while (< d rank)
      (set! n (call-leaf at8 sh d))
      (if (< n 0) (return -1))
      (call-leaf to8 out (+ 4 d) (if (> n 1) (call-leaf at8 is d) 0))
      (call-leaf to8 out (+ 12 d) (if (> n 1) (call-leaf at8 os d) 0))
      (set! d (+ d 1)))
    (set! d 0)
    (while (< d rank)
      (set! n (call-leaf at8 sh d))
      (if (= n 0) (progn (set! total 0) (break)))
      (let-mv ((p i64) (over i64)) (call-leaf mul_o total n)
        (if (!= over 0) (return -2))
        (set! total p))
      (set! d (+ d 1)))
    (if (> total (call-leaf at8 cfg 3)) (return -3))
    (call-leaf to8 out 20 total)
    (if (= total 0)
      (progn (call-leaf to8 out 21 1) (call-leaf to8 out 22 1) (call-leaf to8 out 23 0) (return 1)))
    (set! d 0)
    (while (< d 4) (call-leaf to8 ext d (call-leaf at8 cfg (bit-and d 2))) (set! d (+ d 1)))
    (if (= (call-leaf ref_extents rank sh ext out) 0) (return -4))
    (if (or (< (call-leaf at8 ext 0) 0) (>= (call-leaf at8 ext 1) (call-leaf at8 cfg 1))
            (< (call-leaf at8 ext 2) 0) (>= (call-leaf at8 ext 3) (call-leaf at8 cfg 3)))
      (return -5))
    (set! d (- rank 1))
    (while (>= d 0)
      (set! n (call-leaf at8 sh d))
      (if (> n 1)
        (progn
          (if (!= (call-leaf at8 out (+ 4 d)) ex) (set! ic 0))
          (if (!= (call-leaf at8 out (+ 12 d)) ex) (set! oc 0))
          (set! ex (* ex n))))
      (set! d (- d 1)))
    (call-leaf to8 out 21 ic)
    (call-leaf to8 out 22 oc)
    (call-leaf to8 out 23 (if (and (= oc 1) (= (call-leaf at8 cfg 2) 0) (= total (call-leaf at8 cfg 3))) 1 0))
    (return 1)))

;; Element i of an index array of 32-bit (i32 = 1) or 64-bit integers.
(def- idx ((p i64) (i32 i64) (i i64)) -> i64
  (return (if (= i32 1) (call-leaf at4 p i) (call-leaf at8 p i))))
(def- ref_csr ((offs i64) (oi32 i64) (nb i64) (lim i64) (vals i64) (vi32 i64) (vmax i64) (check i64)) -> i64
  (let* ((first i64 (call-leaf idx offs oi32 0)) (prev i64 first) (b i64 1) (c i64 0) (k i64 first))
    (if (or (< prev 0) (> prev lim)) (return -1))
    (while (<= b nb)
      (set! c (call-leaf idx offs oi32 b))
      (if (or (< c prev) (> c lim)) (return -3))
      (set! prev c)
      (set! b (+ b 1)))
    (while (and (= check 1) (< k prev))
      (set! c (call-leaf idx vals vi32 k))
      (if (or (< c 0) (>= c vmax)) (return -2))
      (set! k (+ k 1)))
    (return 1)))

;; Block copies (source, destination, tokens). The two byte maps have one byte per block.
(def- ref_copies ((c i64) (nc i64) (nblk i64) (bsz i64)) -> i64
  (let* ((from i64 (call-leaf mark)) (sm i64 (call-leaf zeroed nblk)) (dm i64 (call-leaf zeroed nblk))
         (i i64 0) (s i64 0) (d i64 0) (v i64 0) (rc i64 1))
    (while (and (< i nc) (= rc 1))
      (set! s (call-leaf at4 c (* 3 i)))
      (set! d (call-leaf at4 c (+ (* 3 i) 1)))
      (set! v (call-leaf at4 c (+ (* 3 i) 2)))
      (cond
        ((or (< s 0) (>= s nblk) (< d 0) (>= d nblk) (= s d) (< v 0) (> v bsz)) (set! rc -1))
        ((= (call-leaf ldb (+ dm d)) 1) (set! rc -2))
        (else (call-leaf stb (+ dm d) 1) (call-leaf stb (+ sm s) 1)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (and (< i nblk) (= rc 1))
      (if (and (= (call-leaf ldb (+ sm i)) 1) (= (call-leaf ldb (+ dm i)) 1)) (set! rc -3))
      (set! i (+ i 1)))
    (call-leaf drop from)
    (return rc)))

;; The SplitMix64 finalizer.
(def- mix ((z i64)) -> i64
  (set! z (* (bit-xor z (shr z 30)) 0xbf58476d1ce4e5b9))
  (set! z (* (bit-xor z (shr z 27)) 0x94d049bb133111eb))
  (return (bit-xor z (shr z 31))))

;; Slot maps of (block, offset) pairs: the first pair that is out of range (-1) or repeats an earlier one (-2).
(def- ref_slots ((m i64) (nt i64) (nblk i64) (bsz i64)) -> i64
  (let ((i i64 0) (q i64 0) (p i64 0) (o i64 0))
    (while (< i nt)
      (set! p (call-leaf at4 m (* 2 i)))
      (set! o (call-leaf at4 m (+ (* 2 i) 1)))
      (if (or (< p 0) (>= p nblk) (< o 0) (>= o bsz)) (return -1))
      (set! q 0)
      (while (< q i)
        (if (and (= (call-leaf at4 m (* 2 q)) p) (= (call-leaf at4 m (+ (* 2 q) 1)) o)) (return -2))
        (set! q (+ q 1)))
      (set! i (+ i 1)))
    (return 1)))

(static-i64 ref-total 0)
(static-i64 ref-work 0)
;; Paged attention metadata. On success ref-total is the number of query tokens and ref-work the bits of the work estimate.
(def- ref_paged ((ql i64) (sl i64) (bt i64) (batch i64) (nblk i64) (bsz i64) (maxb i64) (cap i64)) -> i64
  (let ((b i64 0) (i i64 0) (q i64 0) (s i64 0) (p i64 0) (total i64 0) (work f64 0.0))
    (while (< b batch)
      (set! q (call-leaf at4 ql b))
      (set! s (call-leaf at4 sl b))
      (if (or (< q 1) (< s q) (> s cap)) (return -1))
      (set! work (f64+ work (f64* (i64->f64 q) (i64->f64 s))))
      (let-mv ((sum i64) (over i64)) (call-leaf add_o total q)
        (if (!= over 0) (return -2))
        (set! total sum))
      (set! i 0)
      (while (< i (/ (- (+ s bsz) 1) bsz))
        (set! p (call-leaf at4 bt (+ (* b maxb) i)))
        (if (or (< p 0) (>= p nblk)) (return -3))
        (set! i (+ i 1)))
      (set! b (+ b 1)))
    (static-set! ref-total total)
    (static-set! ref-work (f64->bits work))
    (return 1)))

;; ---- Fixed regressions ----

;; A plan block of 0x5a bytes. An earlier block at this address may hold the right words, so a word that the planner forgets to
;; write must not keep them.
(def- fresh_block () -> i64
  (let ((p i64 (call-leaf raw 192))) (call-leaf c_memset p 0x5a 192) (return p)))
(static-i64 plan-block 0)
;; Plan a copy with the given shape and stride blocks. The plan block goes to plan-block.
(def- plan ((rank i64) (sh i64) (is i64) (os i64) (io i64) (inn i64) (oo i64) (on i64)) -> i64
  (let ((pb i64 (call-leaf fresh_block)))
    (static-set! plan-block pb)
    (call-leaf to8 pb 0 io) (call-leaf to8 pb 1 inn) (call-leaf to8 pb 2 oo) (call-leaf to8 pb 3 on)
    (return (call-leaf lf_plan rank sh (* rank 8) is (* rank 8) os (* rank 8) pb 192))))
(def- pbw ((i i64)) -> i64 (return (call-leaf at8 (static-get plan-block) i)))
;; One dimension, and three of them without strides.
(def- plan1 ((n i64) (is i64) (os i64) (io i64) (inn i64) (oo i64) (on i64)) -> i64
  (return (call-leaf plan 1 (call-leaf q1 n) (call-leaf q1 is) (call-leaf q1 os) io inn oo on)))
(def- plan3 ((a i64) (b i64) (c i64)) -> i64
  (return (call-leaf plan 3 (call-leaf q3 a b c) (call-leaf q3 0 0 0) (call-leaf q3 0 0 0) 0 8 0 8)))

(def- fixed_plan () -> i64
  (let* ((one i64 (call-leaf q2 1 1)) (big i64 1099511627776) (p60 i64 1152921504606846976) (p62 i64 4611686018427387904)
         (max i64 9223372036854775807) (min i64 (- -9223372036854775807 1))
         (sh i64 (call-leaf q2 3 4)) (is i64 (call-leaf q2 1 3)) (os i64 (call-leaf q2 4 1)) (pb i64 (call-leaf raw 192)))
    (call-leaf eq (call-leaf plan 2 (call-leaf q2 p62 2147483648) one one 0 8 0 8) -2 (bytes "plan shape [2^62, 2^31] -> -2 (shape overflow)"))
    (call-leaf eq (call-leaf plan1 1073741825 min 1 0 8 0 big) -4 (bytes "plan shape [2^30+1] stride INT64_MIN -> -4"))
    (call-leaf eq (call-leaf plan1 2147483649 p62 0 0 1 0 big) -4 (bytes "plan shape [2^31+1] stride 2^62 in_numel 1 -> -4"))
    (call-leaf eq (call-leaf plan3 4294967296 4294967296 5) -2
      (bytes "plan shape [2^32, 2^32, 5] (product wraps to 0) -> -2, never an empty copy"))
    (call-leaf eq (call-leaf plan3 p62 2147483648 -1) -1 (bytes "plan negative dim wins over an earlier overflow (C pass order)"))
    (call-leaf chk (if (and (= (call-leaf plan3 0 p62 p62) 1) (= (call-leaf pbw 20) 0)) 1 0)
      (bytes "plan zero dim before an overflowing tail -> empty copy"))
    (call-leaf chk (if (and (= (call-leaf plan1 0 1 1 p60 4 0 1) 1) (= (call-leaf pbw 20) 0)) 1 0)
      (bytes "plan in_off = 2^60, shape [0] -> empty copy"))
    (call-leaf eq (call-leaf plan1 1 1 1 p60 4 0 1) -5 (bytes "plan in_off = 2^60, shape [1] -> -5 (OOB)"))
    (call-leaf chk (if (and (= (call-leaf plan1 2 max 1 0 max 0 2) -5) (= (call-leaf plan1 2 max 1 -1 max 0 2) -5)) 1 0)
      (bytes "plan exact INT64_MAX bound (in_max = INT64_MAX >= in_numel)"))
    (call-leaf eq (call-leaf plan1 2 max 1 1 max 0 2) -4 (bytes "plan INT64_MAX + 1 index -> -4"))
    (call-leaf chk (if (and (= (call-leaf plan1 2 (+ min 2) 1 (- max 1) max 0 2) 1) (= (call-leaf pbw 4) (+ min 2))) 1 0)
      (bytes "plan exact in_min = 0 via INT64_MIN + 2 stride"))
    (call-leaf eq (call-leaf plan1 2 (+ min 2) 1 (- max 2) max 0 2) -5 (bytes "plan in_min = -1 -> -5"))
    (call-leaf chk (if (and (= (call-leaf plan 2 sh is os 0 12 0 12) 1) (= (call-leaf pbw 20) 12) (= (call-leaf pbw 21) 0)
                            (= (call-leaf pbw 22) 1) (= (call-leaf pbw 23) 1)) 1 0)
      (bytes "plan transpose flags"))
    (call-leaf chk (if (and (= (call-leaf plan 2 (call-leaf q2 4 1) (call-leaf q2 7 99) (call-leaf q2 1 -5) 0 64 0 4) 1)
                            (= (call-leaf pbw 5) 0) (= (call-leaf pbw 13) 0) (= (call-leaf pbw 4) 7)) 1 0)
      (bytes "plan extent-1 strides normalize to 0"))
    (call-leaf chk (if (and (= (call-leaf plan 0 sh is os 0 12 0 12) -6) (= (call-leaf plan 9 sh is os 0 12 0 12) -6)) 1 0)
      (bytes "plan rank outside [1, 8] -> -6"))
    (call-leaf to8 pb 0 0) (call-leaf to8 pb 1 12) (call-leaf to8 pb 2 0) (call-leaf to8 pb 3 12)
    (call-leaf chk (if (and (= (call-leaf lf_plan 2 sh 8 is 16 os 16 pb 192) -6)
                            (= (call-leaf lf_plan 2 sh 16 is 16 os 16 pb 184) -6)) 1 0)
      (bytes "plan short shape / plan-block slices -> -6"))
    (return 0)))

;; CSR. Any limit >= 0 is accepted, as in C, and a huge last offset is compared with the value slice before it becomes a
;; byte offset, so it never wraps into a valid one.
(def- fixed_csr () -> i64
  (let* ((of i64 (call-leaf w3 0 2 3)) (va i64 (call-leaf w3 0 1 0)) (vb i64 (call-leaf w3 0 2 0)) (o64 i64 (call-leaf q2 0 2))
         (p57 i64 144115188075855872) (max i64 9223372036854775807) (v64 i64 (call-leaf q2 (- max 1) 5))
         (far i64 (call-leaf q2 0 2305843009213693952)))
    (call-leaf eq (call-leaf lf_csr of 12 2 3 va 12 2 7) 1 (bytes "csr valid"))
    (call-leaf eq (call-leaf lf_csr of 12 2 3 vb 12 2 7) -2 (bytes "csr value index OOB"))
    (call-leaf eq (call-leaf lf_csr of 12 2 (* p57 2) vb 12 2 7) -2 (bytes "csr lim = 2^58 still finds the OOB value index"))
    (call-leaf chk (if (and (= (call-leaf lf_csr of 12 2 (- p57 1) vb 12 2 3) 1) (= (call-leaf lf_csr of 4 0 p57 0 0 0 1) 1)
                            (= (call-leaf lf_csr of 12 2 max 0 0 0 1) 1)) 1 0)
      (bytes "csr lim = 2^57 - 1, 2^57 (offsets [0]) and INT64_MAX offsets-only accepted"))
    (call-leaf chk (if (and (= (call-leaf lf_csr far 16 1 max v64 16 max 4) -1) (= (call-leaf lf_csr far 16 1 max vb 12 2 6) -1)) 1 0)
      (bytes "csr last offset 2^61 (x8 / x4 bytes wraps to 0 / 2^63) vs a 2-3 element value slice -> -1, never valid"))
    (call-leaf eq (call-leaf lf_csr o64 16 1 2 v64 16 max 4) 1 (bytes "csr i64 vmax = INT64_MAX exact"))
    (call-leaf eq (call-leaf lf_csr o64 16 1 2 v64 16 (- max 1) 4) -2 (bytes "csr i64 INT64_MAX - 1 >= vmax"))
    (call-leaf eq (call-leaf lf_csr o64 16 1 2 (call-leaf q2 (+ max 1) 0) 16 max 4) -2 (bytes "csr i64 INT64_MIN index"))
    (call-leaf eq (call-leaf lf_csr of 12 2 3 (call-leaf w3 0 -1 0) 12 1099511627776 7) -2
      (bytes "csr negative i32 index with vmax > 2^31"))
    (call-leaf eq (call-leaf lf_csr (call-leaf w3 0 3 2) 12 2 3 va 12 2 7) -3 (bytes "csr non-monotonic offset -> -3"))
    (call-leaf eq (call-leaf lf_csr (call-leaf w3 -1 2 3) 12 2 3 va 12 2 7) -1 (bytes "csr negative first offset -> -1"))
    (call-leaf chk (if (and (= (call-leaf lf_csr of 8 2 3 va 12 2 7) -1) (= (call-leaf lf_csr of 12 2 3 va 8 2 7) -1)) 1 0)
      (bytes "csr short offsets / values slice -> -1"))
    (return 0)))

;; A bitmap of 2^59 or more words must be rejected, never wrapped into a valid one.
(def- fixed_kv () -> i64
  (let* ((cv i64 (call-leaf w6 0 1 2 1 2 1)) (sb i64 (call-leaf zeroed 8)) (db i64 (call-leaf zeroed 8))
         (p59 i64 576460752303423488) (max i64 9223372036854775807)
         (m i64 (call-leaf w6 9 0 1 1 2 2)) (ht i64 (call-leaf raw 64)))
    (call-leaf eq (call-leaf lf_copies cv 24 2 4 4 sb 8 db 8 p59) -1 (bytes "kv copies nw = 2^59 -> -1"))
    (call-leaf eq (call-leaf lf_copies cv 24 2 4 4 sb 8 db 8 (+ p59 1)) -1 (bytes "kv copies nw = 2^59 + 1 -> -1"))
    (call-leaf eq (call-leaf lf_copies cv 24 2 4 4 sb 8 db 8 1) -3 (bytes "kv copies src/dst overlap -> -3"))
    (call-leaf eq (call-leaf lf_copies cv 24 72057594037927936 4 4 sb 8 db 8 1) -1 (bytes "kv copies nc = 2^56 -> -1"))
    (call-leaf eq (call-leaf lf_copies cv 24 2 65 4 sb 8 db 8 1) -1 (bytes "kv copies nblk > 64 * nw -> -1"))
    (call-leaf chk (if (and (= (call-leaf lf_hash -1 15) -1) (= (call-leaf lf_hash 3 -1) -1)) 1 0) (bytes "kv_slot_hash negative -> -1"))
    (call-leaf eq (call-leaf lf_hash max max) (bit-and (call-leaf mix max) max) (bytes "kv_slot_hash INT64_MAX"))
    ;; The caller fills the hash table, so the leaf makes no pass over it.
    (call-leaf c_memset ht 0x5a 64)
    (call-leaf chk (if (and (= (call-leaf lf_slots m 24 3 8 4 ht 64 8) -1) (= (call-leaf at8 ht 0) 0x5a5a5a5a5a5a5a5a)
                            (= (call-leaf at8 ht 7) 0x5a5a5a5a5a5a5a5a)) 1 0)
      (bytes "kv_validate_slots_hash invalid first entry -> -1, table untouched"))
    (call-leaf to4 m 0 0)
    (call-leaf c_memset ht 255 64)
    (call-leaf eq (call-leaf lf_slots m 24 3 8 4 ht 64 8) 1 (bytes "kv_validate_slots_hash valid map on a -1-filled table"))
    (call-leaf to4 m 4 0) (call-leaf to4 m 5 0)
    (call-leaf c_memset ht 255 64)
    (call-leaf eq (call-leaf lf_slots m 24 3 8 4 ht 64 8) -2 (bytes "kv_validate_slots_hash duplicate -> -2"))
    (return 0)))

;; The seven words of a paged attention block. The leaf writes the last two.
(def- paged_block ((batch i64) (nblk i64) (bsz i64) (maxb i64) (cap i64)) -> i64
  (let ((p i64 (call-leaf zeroed 56)))
    (call-leaf to8 p 0 batch) (call-leaf to8 p 1 nblk) (call-leaf to8 p 2 bsz) (call-leaf to8 p 3 maxb) (call-leaf to8 p 4 cap)
    (return p)))
(def- fixed_paged () -> i64
  (let* ((ql i64 (call-leaf w2 1 2)) (sl i64 (call-leaf w2 5 8)) (bt i64 (call-leaf w6 0 1 2 3 4 5)) (p55 i64 36028797018963968)
         (max i64 9223372036854775807) (pa i64 (call-leaf paged_block 2 8 4 3 12))
         (wide i64 (call-leaf paged_block p55 8 4 64 12)) (deep i64 (call-leaf paged_block 65 8 4 p55 12)))
    (call-leaf chk (if (and (= (call-leaf lf_paged ql 8 sl 8 bt 24 pa 56) 1) (= (call-leaf at8 pa 5) 3)) 1 0) (bytes "paged_attn valid"))
    (call-leaf to4 bt 3 8)
    (call-leaf eq (call-leaf lf_paged ql 8 sl 8 bt 24 pa 56) -3 (bytes "paged_attn block_table OOB -> -3"))
    (call-leaf to4 bt 3 3)
    (call-leaf to8 pa 2 0)
    (call-leaf eq (call-leaf lf_paged ql 8 sl 8 bt 24 pa 56) -1 (bytes "paged_attn block size 0 -> -1"))
    (call-leaf to8 pa 2 4)
    (call-leaf eq (call-leaf lf_paged ql 8 sl 8 bt 24 pa 48) -1 (bytes "paged_attn short block -> -1"))
    ;; batch * 4 * max_blk in [2^63, 2^64) wraps negative. The leaf refuses it before it reads a slice, so null slices that
    ;; claim INT64_MAX bytes are never read.
    (call-leaf chk (if (and (= (call-leaf lf_paged 0 max 0 max 0 max wide 56) -1) (= (call-leaf at8 wide 5) 0)) 1 0)
      (bytes "paged_attn batch = 2^55, max_blk = 64 (batch * rb = 2^63) -> -1"))
    (call-leaf chk (if (and (= (call-leaf lf_paged 0 max 0 max 0 max deep 56) -1) (= (call-leaf at8 deep 5) 0)) 1 0)
      (bytes "paged_attn batch = 65, max_blk = 2^55 (batch * rb = 2^63 + 2^57) -> -1"))
    (return 0)))

;; ---- Randomized differentials ----

;; 1 if n words at a and b, from word i on, are equal.
(def- same_words ((a i64) (b i64) (i i64) (n i64)) -> i64
  (return (if (= (call-leaf sx (call-leaf c_memcmp (+ a (* i 8)) (+ b (* i 8)) (* n 8))) 0) 1 0)))

(def- fuzz_plan ((cases i64)) -> i64
  (let ((from i64 0) (rank i64 0) (sh i64 0) (is i64 0) (os i64 0) (cfg i64 0) (pb i64 0) (rf i64 0) (d i64 0) (a i64 0) (same i64 0))
    (while (> cases 0)
      (set! from (call-leaf mark))
      (set! rank (+ 1 (call-leaf below 8)))
      (set! sh (call-leaf raw (* rank 8)))
      (set! is (call-leaf raw (* rank 8)))
      (set! os (call-leaf raw (* rank 8)))
      (set! d 0)
      (while (< d rank)
        (call-leaf to8 sh d (call-leaf pick 9))
        (call-leaf to8 is d (call-leaf pick 64))
        (call-leaf to8 os d (call-leaf pick 64))
        (set! d (+ d 1)))
      (set! cfg (call-leaf raw 32))
      (call-leaf to8 cfg 0 (call-leaf pick 64)) (call-leaf to8 cfg 1 (call-leaf pick 1048576))
      (call-leaf to8 cfg 2 (call-leaf pick 64)) (call-leaf to8 cfg 3 (call-leaf pick 1048576))
      (set! a (call-leaf plan rank sh is os (call-leaf at8 cfg 0) (call-leaf at8 cfg 1) (call-leaf at8 cfg 2) (call-leaf at8 cfg 3)))
      (set! pb (static-get plan-block))
      (set! rf (call-leaf fresh_block))
      (set! same (if (= a (call-leaf ref_plan rank sh is os cfg rf (call-leaf raw 32))) 1 0))
      (if (and (= same 1) (= a 1))
        (set! same (bit-and (bit-and (call-leaf same_words pb rf 4 rank) (call-leaf same_words pb rf 12 rank))
                     (call-leaf same_words pb rf 20 4))))
      (call-leaf chk same (bytes "copy_strided_plan == C planner (rc, normalized strides, total, flags)"))
      (call-leaf drop from)
      (set! cases (- cases 1)))
    (return 0)))

(def- fuzz_csr ((cases i64)) -> i64
  (let ((from i64 0) (oi i64 0) (vi i64 0) (check i64 0) (nb i64 0) (n i64 0) (vmax i64 0) (op i64 0) (vp i64 0) (cur i64 0) (k i64 0)
        (v i64 0) (ow i64 0) (vw i64 0))
    (while (> cases 0)
      (set! from (call-leaf mark))
      (set! oi (bit-and (call-leaf rnd) 1))
      (set! vi (bit-and (shr (call-leaf rnd) 1) 1))
      (set! check (if (= (bit-and (shr (call-leaf rnd) 2) 3) 0) 0 1))
      (set! nb (call-leaf below 9))
      (set! n (call-leaf below 40))
      (if (= (bit-and (call-leaf rnd) 7) 0) (set! vmax (call-leaf pick 1048576)) (set! vmax (call-leaf below 50)))
      (if (< vmax 0) (set! vmax (- 0 vmax)))
      (if (< vmax 0) (set! vmax 9223372036854775807))
      (set! ow (if (= oi 1) 4 8))
      (set! vw (if (= vi 1) 4 8))
      (set! op (call-leaf raw (* (+ nb 1) ow)))
      (set! vp (call-leaf raw (* n vw)))
      (set! cur (call-leaf below 4))
      (set! k 0)
      (while (<= k nb)
        (if (= (call-leaf one_in 23) 1) (set! v (call-leaf pick 64)) (set! v cur))
        (set! cur (+ cur (call-leaf below 6)))
        (if (= (call-leaf one_in 17) 1) (set! cur (- cur 3)))
        (if (= oi 1) (call-leaf to4 op k v) (call-leaf to8 op k v))
        (set! k (+ k 1)))
      (set! k 0)
      (while (< k n)
        (if (= (call-leaf one_in 29) 1) (set! v (call-leaf pick 1048576)) (set! v (call-leaf below (+ vmax 1))))
        (if (= vi 1) (call-leaf to4 vp k v) (call-leaf to8 vp k v))
        (set! k (+ k 1)))
      (call-leaf eq (call-leaf lf_csr op (* (+ nb 1) ow) nb n vp (* n vw) vmax (+ (+ oi (* vi 2)) (* check 4)))
        (call-leaf ref_csr op oi nb n vp vi vmax check)
        (bytes "csr_validate == C checks"))
      (call-leaf drop from)
      (set! cases (- cases 1)))
    (return 0)))

;; A hostile value in one of `odds` cases, else a value below n.
(def- mostly ((odds i64) (hostile i64) (n i64)) -> i64
  (if (= (call-leaf one_in odds) 1) (return (call-leaf pick hostile)))
  (return (call-leaf below n)))
;; A random slot map of nt entries, some out of range and some equal to the one before.
(def- slot_map ((nt i64) (nblk i64) (bsz i64)) -> i64
  (let ((m i64 (call-leaf raw (* nt 8))) (i i64 0))
    (while (< i nt)
      (call-leaf to4 m (* 2 i) (call-leaf mostly 31 200 nblk))
      (call-leaf to4 m (+ (* 2 i) 1) (call-leaf mostly 31 40 bsz))
      (if (> i 0)
        (if (= (call-leaf one_in 41) 1) (call-leaf c_memcpy (+ m (* i 8)) (- (+ m (* i 8)) 8) 8)))
      (set! i (+ i 1)))
    (return m)))
;; A hash table of cap entries, all -1.
(def- table ((cap i64)) -> i64
  (let ((p i64 (call-leaf raw (* cap 8)))) (call-leaf c_memset p 255 (* cap 8)) (return p)))
;; The table size that the runtime picks for nt tokens.
(def- table_size ((nt i64)) -> i64
  (let ((cap i64 16)) (while (< cap (* nt 2)) (set! cap (* cap 2))) (return cap)))

(def- fuzz_kv ((cases i64)) -> i64
  (let ((from i64 0) (nblk i64 0) (bsz i64 0) (nc i64 0) (nt i64 0) (c i64 0) (i i64 0) (nw i64 0) (m i64 0) (want i64 0) (cap i64 0)
        (flat i64 0) (mask i64 0))
    (while (> cases 0)
      (set! from (call-leaf mark))
      (set! nblk (+ 1 (call-leaf below 150)))
      (set! bsz (+ 1 (call-leaf below 20)))
      (set! nc (call-leaf below 10))
      (set! nt (call-leaf below 70))
      (set! c (call-leaf raw (* nc 12)))
      (set! i 0)
      (while (< i nc)
        (call-leaf to4 c (* 3 i) (call-leaf mostly 13 200 nblk))
        (call-leaf to4 c (+ (* 3 i) 1) (call-leaf mostly 13 200 nblk))
        (call-leaf to4 c (+ (* 3 i) 2) (call-leaf mostly 13 40 (+ bsz 1)))
        (set! i (+ i 1)))
      (set! nw (shr (+ nblk 63) 6))
      (call-leaf eq (call-leaf lf_copies c (* nc 12) nc nblk bsz (call-leaf zeroed (* nw 8)) (* nw 8) (call-leaf zeroed (* nw 8)) (* nw 8) nw)
        (call-leaf ref_copies c nc nblk bsz) (bytes "kv_validate_copies == C checks"))
      (set! m (call-leaf slot_map nt nblk bsz))
      (set! want (call-leaf ref_slots m nt nblk bsz))
      (if (<= nt 64) (call-leaf eq (call-leaf lf_small m (* nt 8) nt nblk bsz) want (bytes "kv_validate_slots_small == C")))
      (call-leaf eq (call-leaf lf_bitset m (* nt 8) nt nblk bsz (call-leaf zeroed 512) 512) want (bytes "kv_validate_slots_bitset == C"))
      (set! cap (call-leaf table_size nt))
      (call-leaf eq (call-leaf lf_slots m (* nt 8) nt nblk bsz (call-leaf table cap) (* cap 8) cap) want (bytes "kv_validate_slots_hash == C"))
      (set! flat (shr (call-leaf rnd) 1))
      (set! mask (shr (call-leaf rnd) 1))
      (if (= (bit-and (call-leaf rnd) 1) 1) (set! mask (bit-and mask 0xffff)))
      (call-leaf eq (call-leaf lf_hash flat mask) (bit-and (call-leaf mix flat) mask) (bytes "kv_slot_hash == SplitMix64 & mask"))
      (call-leaf drop from)
      (set! cases (- cases 1)))
    (return 0)))

(def- fuzz_paged ((cases i64)) -> i64
  (let ((from i64 0) (batch i64 0) (maxb i64 0) (bsz i64 0) (nblk i64 0) (cap i64 0) (ql i64 0) (sl i64 0) (bt i64 0) (b i64 0) (q i64 0)
        (s i64 0) (pa i64 0) (a i64 0) (same i64 0))
    (while (> cases 0)
      (set! from (call-leaf mark))
      (set! batch (+ 1 (call-leaf below 6)))
      (set! maxb (+ 1 (call-leaf below 5)))
      (set! bsz (+ 1 (call-leaf below 8)))
      (set! nblk (+ 1 (call-leaf below 20)))
      (set! cap (* maxb bsz))
      (set! ql (call-leaf raw (* batch 4)))
      (set! sl (call-leaf raw (* batch 4)))
      (set! b 0)
      (while (< b batch)
        (if (= (call-leaf one_in 17) 1) (set! q (call-leaf pick 100)) (set! q (+ 1 (call-leaf below 5))))
        (call-leaf to4 ql b q)
        (set! q (call-leaf at4 ql b))
        (if (= (call-leaf one_in 17) 1) (set! s (call-leaf pick 100))
          (set! s (+ q (call-leaf below (if (> cap q) (+ (- cap q) 1) 1)))))
        (call-leaf to4 sl b s)
        (set! b (+ b 1)))
      (set! bt (call-leaf raw (* (* batch maxb) 4)))
      (set! b 0)
      (while (< b (* batch maxb))
        (call-leaf to4 bt b (call-leaf mostly 37 100 nblk))
        (set! b (+ b 1)))
      (set! pa (call-leaf paged_block batch nblk bsz maxb cap))
      (set! a (call-leaf lf_paged ql (* batch 4) sl (* batch 4) bt (* (* batch maxb) 4) pa 56))
      (set! same (if (= a (call-leaf ref_paged ql sl bt batch nblk bsz maxb cap)) 1 0))
      (if (and (= same 1) (= a 1))
        (set! same (if (and (= (call-leaf at8 pa 5) (static-get ref-total)) (= (call-leaf at8 pa 6) (static-get ref-work))) 1 0)))
      (call-leaf chk same (bytes "paged_attn_validate == C (rc, total, attn_work bits)"))
      (call-leaf drop from)
      (set! cases (- cases 1)))
    (return 0)))

;; ---- Crafted same-bucket slot maps ----

;; Hash of a flat slot in the reference table. It has nothing in common with SplitMix64, whose collisions cost it nothing.
(def- mix2 ((z i64)) -> i64 (return (shr (* z 0x9e3779b97f4a7c15) 40)))
;; Sequential reference of ref_slots in O(nt), on a table of tcap words.
(def- ref_slots_fast ((m i64) (nt i64) (nblk i64) (bsz i64) (tab i64) (tcap i64)) -> i64
  (let ((i i64 0) (p i64 0) (o i64 0) (flat i64 0) (k i64 0) (v i64 0))
    (call-leaf c_memset tab 255 (* tcap 8))
    (while (< i nt)
      (set! p (call-leaf at4 m (* 2 i)))
      (set! o (call-leaf at4 m (+ (* 2 i) 1)))
      (if (or (< p 0) (>= p nblk) (< o 0) (>= o bsz)) (return -1))
      (set! flat (+ (* p bsz) o))
      (set! k (bit-and (call-leaf mix2 flat) (- tcap 1)))
      (set! v (call-leaf at8 tab k))
      (while (!= v -1)
        (if (= v flat) (return -2))
        (set! k (bit-and (+ k 1) (- tcap 1)))
        (set! v (call-leaf at8 tab k)))
      (call-leaf to8 tab k flat)
      (set! i (+ i 1)))
    (return 1)))
;; Plain sequential SplitMix64 linear probing, as in the C loop: O(nt^2) on these maps, the timing baseline.
(def- ref_probe ((m i64) (nt i64) (bsz i64) (ht i64) (cap i64)) -> i64
  (let ((i i64 0) (flat i64 0) (k i64 0) (v i64 0))
    (let-mv ((h (ptr u64 mut)) (z i64)) (call-leaf as_u64p ht)
      (while (< i nt)
        (set! flat (+ (* (call-leaf at4 m (* 2 i)) bsz) (call-leaf at4 m (+ (* 2 i) 1))))
        (set! k (bit-and (call-leaf mix flat) (- cap 1)))
        (set! v (ptr-load-u64 h k))
        (while (!= v -1)
          (if (= v flat) (return -2))
          (set! k (bit-and (+ k 1) (- cap 1)))
          (set! v (ptr-load-u64 h k)))
        (ptr-put-u64! h k flat)
        (set! i (+ i 1))))
    (return 1)))

;; Monotonic clock (CLOCK_MONOTONIC is 1 on Linux) in nanoseconds.
(def- now () -> i64
  (let* ((from i64 (call-leaf mark)) (ts i64 (call-leaf raw 16)) (v i64 0))
    (call-leaf c_clock 1 ts)
    (set! v (+ (* (call-leaf at8 ts 0) 1000000000) (call-leaf at8 ts 1)))
    (call-leaf drop from)
    (return v)))
;; Slot map of the first nt colliding slots.
(def- col_map ((col i64) (nt i64)) -> i64
  (let ((m i64 (call-leaf raw (* nt 8))) (i i64 0) (v i64 0))
    (while (< i nt)
      (set! v (call-leaf at8 col i))
      (call-leaf to4 m (* 2 i) (shr v 6))
      (call-leaf to4 m (+ (* 2 i) 1) (bit-and v 63))
      (set! i (+ i 1)))
    (return m)))
;; The leaf on a fresh table, against the reference.
(def- both_slots ((m i64) (nt i64) (cap i64) (tab i64) (what (slice u8))) -> i64
  (return (call-leaf eq (call-leaf lf_slots m (* nt 8) nt 16777216 64 (call-leaf table cap) (* cap 8) cap)
            (call-leaf ref_slots_fast m nt 16777216 64 tab 65536) what)))

;; Every placement of an out-of-range entry (i) and a duplicate (j): before, inside and after the budgeted probing.
(def- placements ((col i64) (tab i64) (nt i64)) -> i64
  (let ((c i64 0) (i i64 0) (j i64 0) (m i64 0) (from i64 0))
    (while (< c 98)
      (set! from (call-leaf mark))
      (set! i (table-ref Places (udiv c 14)))
      (set! j (table-ref Places (urem (udiv c 2) 7)))
      (if (= i -2) (set! i (- nt 1)))
      (if (= j -2) (set! j (- nt 1)))
      (set! m (call-leaf col_map col nt))
      (if (> j 0) (call-leaf c_memcpy (+ m (* j 8)) (+ m (* (call-leaf below j) 8)) 8))
      (if (>= i 0)
        (if (= (bit-and c 1) 1) (call-leaf to4 m (+ (* 2 i) 1) 64) (call-leaf to4 m (* 2 i) -1)))
      (call-leaf both_slots m nt (* nt 2) tab
        (bytes "kv_validate_slots_hash on all-bucket-0 maps: first error (out of range or duplicate, any order) == sequential C"))
      (call-leaf drop from)
      (set! c (+ c 1)))
    (return 0)))
;; Best of seven times of the leaf on the valid colliding map.
(def- best_time ((col i64) (nt i64)) -> i64
  (let ((from i64 (call-leaf mark)) (m i64 (call-leaf col_map col nt)) (ht i64 (call-leaf table (* nt 2))) (rep i64 0) (a i64 0) (rc i64 0)
        (best i64 1000000000000))
    (while (< rep 7)
      (call-leaf c_memset ht 255 (* nt 16))
      (set! a (call-leaf now))
      (set! rc (call-leaf lf_slots m (* nt 8) nt 16777216 64 ht (* nt 16) (* nt 2)))
      (set! a (- (call-leaf now) a))
      (call-leaf eq rc 1 (bytes "kv_validate_slots_hash all-bucket-0 valid map -> 1"))
      (if (< a best) (set! best a))
      (set! rep (+ rep 1)))
    (call-leaf drop from)
    (return best)))
;; Random mixes of bucket-0 and arbitrary slots with duplicates and out-of-range entries.
(def- mixes ((col i64) (tab i64)) -> i64
  (let ((it i64 0) (from i64 0) (nt i64 0) (m i64 0) (i i64 0) (r i64 0) (f i64 0))
    (while (< it 400)
      (set! from (call-leaf mark))
      (set! nt (+ 1 (call-leaf below 3000)))
      (set! m (call-leaf raw (* nt 8)))
      (set! i 0)
      (while (< i nt)
        (set! r (call-leaf below 100))
        (if (< r 60) (set! f (call-leaf at8 col (call-leaf below 16384))) (set! f (call-leaf below 1073741824)))
        (call-leaf to4 m (* 2 i) (shr f 6))
        (call-leaf to4 m (+ (* 2 i) 1) (bit-and f 63))
        (if (>= r 98) (call-leaf to4 m (* 2 i) (+ 16777216 (call-leaf below 3))))
        (set! i (+ i 1)))
      (call-leaf both_slots m nt (call-leaf table_size nt) tab (bytes "kv_validate_slots_hash on random bucket-0 mixes == sequential C"))
      (call-leaf drop from)
      (set! it (+ it 1)))
    (return 0)))

;; 16,384 flat slots below 2^30 whose hash ends in 15 zero bits share bucket 0 of both the 8,192- and the 32,768-entry
;; table, where plain linear probing takes O(nt^2). The leaf must keep the first error and scale O(nt log nt).
(def- collisions ((timed i64)) -> i64
  (let ((col i64 (call-leaf raw 131072)) (tab i64 (call-leaf raw 524288)) (n i64 0) (f i64 0) (small i64 0) (large i64 0) (plain i64 0)
        (rc i64 0) (ok i64 0) (m i64 0) (ht i64 0) (b i64 (call-leaf raw 512)) (e i64 0))
    (while (< n 16384)
      (if (= (bit-and (call-leaf mix f) 32767) 0) (progn (call-leaf to8 col n f) (set! n (+ n 1))))
      (set! f (+ f 1)))
    (call-leaf placements col tab 4096)
    (set! small (call-leaf best_time col 4096))
    (call-leaf placements col tab 16384)
    (set! large (call-leaf best_time col 16384))
    (call-leaf mixes col tab)
    (set! m (call-leaf col_map col 16384))
    (set! ht (call-leaf table 32768))
    (set! plain (call-leaf now))
    (set! rc (call-leaf ref_probe m 16384 64 ht 32768))
    (set! plain (- (call-leaf now) plain))
    (if (< small 1) (set! small 1))
    (set! ok (if (and (= rc 1) (or (= timed 0) (and (< large (* small 8)) (< (* large 10) plain)))) 1 0))
    (set! e (call-leaf appok b ok))
    (set! e (call-leaf app e (bytes "kv_validate_slots_hash all-bucket-0 maps: nt 4096 ")))
    (set! e (call-leaf appd e (udiv small 1000)))
    (set! e (call-leaf app e (bytes " us, nt 16384 ")))
    (set! e (call-leaf appd e (udiv large 1000)))
    (set! e (call-leaf app e (bytes " us, plain probing ")))
    (set! e (call-leaf appd e (udiv plain 1000)))
    (set! e (call-leaf app e (bytes " us")))
    (if (= timed 0) (set! e (call-leaf app e (bytes " (not judged)"))))
    (set! e (call-leaf app e (bytes "\n")))
    (call-leaf emit 1 b e)
    (call-leaf chk ok (bytes "kv_validate_slots_hash scales O(nt log nt) on crafted collisions (< 8x for 4x the tokens, > 10x under plain probing)"))
    (return 0)))

;; Runs everything. The exit status is 0 or 1.
(def plan_leaves_main ((argc i64) (argv i64)) -> i64
  (let ((n i64 133000) (b i64 0) (e i64 0))
    (set! argc (call-leaf sx argc))
    (if (> argc 1) (set! n (call-leaf c_strtol (call-leaf at8 argv 1) 0 10)))
    (call-leaf c_fe_clear 61)
    ;; FE_INVALID, FE_DIVBYZERO and FE_OVERFLOW of x86-64.
    (call-leaf c_fe_trap 13)
    (call-leaf fixed_plan)
    (call-leaf fixed_csr)
    (call-leaf fixed_kv)
    (call-leaf fixed_paged)
    (call-leaf fuzz_plan n)
    (call-leaf fuzz_csr n)
    (call-leaf fuzz_kv n)
    (call-leaf fuzz_paged n)
    (call-leaf collisions (if (> argc 2) 0 1))
    (set! b (call-leaf raw 256))
    (set! e (call-leaf app b (bytes "W1C leaf C-ABI driver: ")))
    (set! e (call-leaf appd e (static-get checks)))
    (set! e (call-leaf app e (bytes " checks, ")))
    (set! e (call-leaf appd e (static-get fails)))
    (set! e (call-leaf app e (bytes " failures\n")))
    (call-leaf emit 1 b e)
    (call-leaf drop 0)
    (return (if (= (static-get fails) 0) 0 1))))
