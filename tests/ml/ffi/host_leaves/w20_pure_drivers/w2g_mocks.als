;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_mocks.als -- Mock CUDA, cuBLAS and NCCL functions that the C dispatch code
;;; calls through function pointers, and the signal handler of the driver. The first set counts launches and hands out fake
;;; addresses. The second set (r_*) uses host memory as device memory, and logs clears, matrix products, launches and
;;; collectives. C passes narrow integers with undefined upper bits, which c_int and masks remove.

(extern-leaf c_posix_memalign "posix_memalign" ((out i64) (align i64) (n i64)) -> i64)
(extern-leaf c_memmove "memmove" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_signal "signal" ((sig i64) (handler i64)) -> i64)
(extern-leaf c_raise "raise" ((sig i64)) -> i64)

;; ---- Launch counter ----

(def w2m_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (sm i64) (st i64) (p i64) (ex i64)) ->
     i64
  (let ((n i64 (+ (call-leaf gget (offsetof G n_launch)) 1)))
    (call-leaf gset (offsetof G n_launch) n)
    (call-leaf gset (offsetof G last_gx) (bit-and gx 0xffffffff))
    (call-leaf gset (offsetof G last_fn) fn)
    (return (if (= n (call-leaf gget (offsetof G fail_at))) 1 0))))
(def w2m_ok () -> i64 (return 0))
(def w2m_alloc ((out i64) (n i64)) -> i64
  (let ((at i64 (call-leaf gget (offsetof G next_alloc))))
    (call-leaf st64 out at)
    (return (call-leaf gset (offsetof G next_alloc) (+ (+ at (bit-and (+ n 255) (bit-not 255))) 256)))))
;; Uploads to the two scale tensors are kept.
(def w2m_htod_async ((d i64) (s i64) (n i64) (st i64)) -> i64
  (if (and (= d 0x310000) (<= n 2048))
    (progn (call-leaf c_memcpy (call-leaf gat (offsetof G sgu)) s n) (call-leaf gadd (offsetof G n_sgu) 1)))
  (if (and (= d 0x330000) (<= n 2048))
    (progn (call-leaf c_memcpy (call-leaf gat (offsetof G sdn)) s n) (call-leaf gadd (offsetof G n_sdn) 1)))
  (return 0))

;; ---- Host memory as device memory ----

(def w2m_r_alloc ((out i64) (n i64)) -> i64
  (let ((size i64 (if (= n 0) 64 n)) (k i64 (call-leaf gget (offsetof G n_alloc))))
    (if (>= k 512) (call-leaf die (bytes "too many mock allocations")))
    (if (!= (call-leaf c_int (call-leaf c_posix_memalign out 256 size)) 0) (call-leaf die (bytes "posix_memalign")))
    (call-leaf c_memset (call-leaf ld64 out) 0 size)
    (call-leaf vec_put (offsetof G allocs) k (call-leaf ld64 out))
    (return (call-leaf gset (offsetof G n_alloc) (+ k 1)))))
(def w2m_r_free ((p i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf gget (offsetof G n_alloc))))
    (while (< i n)
      (if (= (call-leaf vec_get (offsetof G allocs) i) p)
        (progn
          (call-leaf vec_put (offsetof G allocs) i (call-leaf vec_get (offsetof G allocs) (- n 1)))
          (call-leaf gset (offsetof G n_alloc) (- n 1))
          (call-leaf c_free p)
          (return 0)))
      (set! i (+ i 1)))
    (return 0)))
;; Copies between host and device, with or without a stream argument.
(def w2m_r_copy ((d i64) (s i64) (n i64)) -> i64
  (if (!= n 0) (call-leaf c_memcpy d s n))
  (return 0))
(def w2m_r_dtod ((d i64) (s i64) (n i64)) -> i64
  (call-leaf gadd (offsetof G n_dtod) 1)
  (if (!= n 0) (call-leaf c_memmove d s n))
  (return 0))
(def- log_clear ((d i64) (v i64) (n i64)) -> i64
  (let ((k i64 (call-leaf gget (offsetof G n_clear))) (r i64 0))
    (set! r (+ (call-leaf gat (offsetof G clears)) (* k (sizeof Clear))))
    (if (< k 64)
      (progn
        (call-leaf st64 (+ r (offsetof Clear dst)) d) (call-leaf st64 (+ r (offsetof Clear val)) (bit-and v 255))
        (call-leaf st64 (+ r (offsetof Clear n)) n)))
    (return (call-leaf gset (offsetof G n_clear) (+ k 1)))))
(def w2m_r_memset ((d i64) (v i64) (n i64) (st i64)) -> i64
  (call-leaf log_clear d v n)
  (if (!= n 0) (call-leaf c_memset d (bit-and v 255) n))
  (return 0))
(def w2m_r_memset32 ((d i64) (v i64) (n i64) (st i64)) -> i64
  (let ((i i64 0))
    (call-leaf log_clear d v (* n 4))
    (while (< i n) (call-leaf st32 (+ d (* i 4)) v) (set! i (+ i 1)))
    (return 0)))
(def w2m_r_sync ((st i64)) -> i64
  (call-leaf gadd (offsetof G n_sync) 1)
  (call-leaf gset (offsetof G sync_stream) st)
  (return (call-leaf gset (offsetof G sync_log) (call-leaf gget (offsetof G n_log)))))
(def w2m_r_event ((out i64) (flags i64)) -> i64
  (call-leaf gadd (offsetof G event_id) 1)
  (return (call-leaf st64 out (call-leaf gget (offsetof G event_id)))))

;; ---- Launches with effects. p is the array of parameter addresses. ----

(def- arg64 ((p i64) (i i64)) -> i64 (return (call-leaf ld64 (call-leaf ld64 (+ p (* i 8))))))
(def- arg32 ((p i64) (i i64)) -> i64 (return (call-leaf ld32 (call-leaf ld64 (+ p (* i 8))))))
;; Log parameters i.. as addresses into words, or as 32-bit integers.
(def- log_words ((r i64) (p i64) (i i64) (n i64)) -> i64
  (let ((k i64 0))
    (while (< k n)
      (call-leaf st64 (+ r (+ (offsetof Launch word) (* k 8))) (call-leaf arg64 p (+ i k))) (set! k (+ k 1)))
    (return 0)))
(def- log_ints ((r i64) (at i64) (p i64) (i i64) (n i64)) -> i64
  (let ((k i64 0))
    (while (< k n)
      (call-leaf st64 (+ r (+ (offsetof Launch int) (* (+ at k) 8))) (call-leaf arg32 p (+ i k))) (set! k (+ k 1)))
    (return 0)))
;; The router writes this rank's expert counts.
(def- run_router ((p i64)) -> i64
  (let ((d i64 (call-leaf arg64 p 4)) (n i64 (call-leaf arg32 p 6)) (i i64 0))
    (while (and (< i n) (< i 16))
      (call-leaf st32 (+ d (* i 4)) (call-leaf ld32 (+ (call-leaf gat (offsetof G counts)) (* i 4))))
      (set! i (+ i 1)))
    (return 0)))
;; The prefix sum of the counts.
(def- run_offsets ((p i64)) -> i64
  (let ((c i64 (call-leaf arg64 p 0)) (d i64 (call-leaf arg64 p 2)) (n i64 (call-leaf arg32 p 5)) (i i64 0) (sum i64 0))
    (call-leaf st32 d 0)
    (while (< i n)
      (set! sum (+ sum (call-leaf ld32 (+ c (* i 4)))))
      (set! i (+ i 1))
      (call-leaf st32 (+ d (* i 4)) sum))
    (return 0)))
(def- keep_spans ((p i64) (count i64)) -> i64
  (let ((k i64 (call-leaf gget (offsetof G n_spans))) (r i64 0))
    (set! r (+ (call-leaf gat (offsetof G spans)) (* k (sizeof Spans))))
    (if (< k 16)
      (progn (call-leaf st64 r count) (call-leaf c_memcpy (+ r (offsetof Spans span)) (call-leaf ld64 p) 3168)))
    (return (call-leaf gset (offsetof G n_spans) (+ k 1)))))
;; The weight permutation that a repack kernel sees.
(def- keep_perm ((p i64)) -> i64
  (let ((d i64 (call-leaf arg64 p 1)) (k i64 (call-leaf arg32 p 4)))
    (call-leaf gset (offsetof G n_perm) 0)
    (if (and (!= d 0) (<= k 512))
      (progn (call-leaf c_memcpy (call-leaf gat (offsetof G perm)) d (* k 4)) (call-leaf gset (offsetof G n_perm) k)))
    (return 0)))
(def- moe_launch ((r i64) (k i64) (gy i64) (p i64)) -> i64
  (cond
    ((or (= k 0) (= k 1)) (call-leaf run_router p))
    ((= k 3) (call-leaf run_offsets p))
    ((= k 18) (call-leaf log_ints r 0 p 9 1))
    ((and (>= k 19) (<= k 22)) (call-leaf log_words r p 0 2))
    ((= k 23) (call-leaf keep_spans p gy)))
  (return 0))
(def- awq_launch ((r i64) (k i64) (p i64)) -> i64
  (cond
    ((= k 2) (call-leaf log_words r p 0 3) (call-leaf log_ints r 0 p 3 3) (call-leaf keep_perm p))
    ((= k 3) (call-leaf log_words r p 0 2) (call-leaf log_ints r 0 p 2 1) (call-leaf log_ints r 1 p 5 5))
    ((= k 4) (call-leaf log_words r p 0 3) (call-leaf log_ints r 0 p 3 3))
    ((= k 5) (call-leaf log_words r p 0 5) (call-leaf log_ints r 0 p 5 3))
    ((= k 6) (call-leaf log_words r p 0 2) (call-leaf log_ints r 0 p 2 2))
    ((= k 7) (call-leaf log_words r p 0 6) (call-leaf log_ints r 0 p 6 3))
    ((= k 8) (call-leaf log_words r p 0 9) (call-leaf log_ints r 0 p 9 5))
    ((= k 11) (call-leaf log_words r p 0 6) (call-leaf log_ints r 0 p 6 4)))
  (return 0))
;; Entry of fn in a table of n kernels, or -1.
(def- kernel_index ((base i64) (n i64) (fn i64)) -> i64
  (let ((i i64 0))
    (if (= base 0) (return -1))
    (while (< i n) (if (= (call-leaf ld64 (+ base (* i 8))) fn) (return i)) (set! i (+ i 1)))
    (return -1)))
(def w2m_r_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (sm i64) (st i64) (p i64) (ex i64))
     -> i64
  (let ((k i64 (call-leaf gget (offsetof G n_log))) (r i64 0) (i i64 0) (y i64 (bit-and gy 0xffffffff)))
    (if (>= k 128) (call-leaf die (bytes "too many mock launches")))
    (set! r (+ (call-leaf gat (offsetof G logs)) (* k (sizeof Launch))))
    (call-leaf gset (offsetof G n_log) (+ k 1))
    (call-leaf c_memset r 0 (sizeof Launch))
    (call-leaf st64 (+ r (offsetof Launch fn)) fn) (call-leaf st64 (+ r (offsetof Launch gx)) (bit-and gx 0xffffffff))
    (call-leaf st64 (+ r (offsetof Launch gy)) y) (call-leaf st64 (+ r (offsetof Launch bx)) (bit-and bx 0xffffffff))
    (set! i (call-leaf kernel_index (call-leaf gget (offsetof G real_moe)) 24 fn))
    (if (>= i 0) (return (call-leaf moe_launch r i y p)))
    (return (call-leaf awq_launch r (call-leaf kernel_index (call-leaf gget (offsetof G real_awq)) 13 fn) p))))

;; ---- cuBLAS ----

(def- log_gemm ((bf16 i64) (opb i64) (opa i64) (n i64) (m i64) (k i64) (b i64) (a i64) (c i64)) -> i64
  (let ((i i64 (call-leaf gget (offsetof G n_gemm))) (r i64 0))
    (if (>= i 64) (call-leaf die (bytes "too many mock matrix products")))
    (set! r (+ (call-leaf gat (offsetof G gemms)) (* i (sizeof Gemm))))
    (call-leaf st64 (+ r (offsetof Gemm bf16)) bf16) (call-leaf st64 (+ r (offsetof Gemm opb)) (call-leaf c_int opb))
    (call-leaf st64 (+ r (offsetof Gemm opa)) (call-leaf c_int opa))
    (call-leaf st64 (+ r (offsetof Gemm n)) (call-leaf c_int n))
    (call-leaf st64 (+ r (offsetof Gemm m)) (call-leaf c_int m))
    (call-leaf st64 (+ r (offsetof Gemm k)) (call-leaf c_int k))
    (call-leaf st64 (+ r (offsetof Gemm b)) b) (call-leaf st64 (+ r (offsetof Gemm a)) a)
    (call-leaf st64 (+ r (offsetof Gemm c)) c)
    (call-leaf gset (offsetof G n_gemm) (+ i 1))
    (return (if (= (+ i 1) (call-leaf gget (offsetof G gemm_fail))) 13 0))))
(def w2m_r_sgemm ((h i64) (opb i64) (opa i64) (n i64) (m i64) (k i64) (alpha i64) (b i64) (ldb i64) (a i64) (lda i64)
                  (beta i64)
                  (c i64) (ldc i64)) -> i64
  (return (call-leaf log_gemm 0 opb opa n m k b a c)))
;; cublasGemmEx has three more arguments, which it leaves alone. The caller removes them.
(def w2m_r_gemm_ex ((h i64) (opb i64) (opa i64) (n i64) (m i64) (k i64) (alpha i64) (b i64) (bt i64) (ldb i64) (a i64)
                    (at i64)
                    (lda i64) (beta i64) (c i64) (ct i64)) -> i64
  (return (call-leaf log_gemm 1 opb opa n m k b a c)))

;; ---- NCCL ----

;; Metadata of rank r: this rank's header, with other counts for the eight experts.
(def- rank_meta ((d i64) (s i64) (r i64) (n i64)) -> i64
  (let ((mode i64 (call-leaf gget (offsetof G ep_mode))))
    (call-leaf c_memcpy d s n)
    (if (= mode 1)
      (progn (call-leaf st32 (+ d 16) 0) (call-leaf c_memset (+ d 20) 0 32))
      (call-leaf c_memcpy (+ d 20) (+ (call-leaf gat (offsetof G rank_counts)) (* r 32)) 32))
    (if (and (= mode 2) (= r 2)) (call-leaf st32 (+ d 4) (+ (call-leaf ld32 (+ d 4)) 16)))
    (return 0)))
;; Data type 1 is a byte and 2 an int. Preflight records have 32 bytes, and expert metadata has 133 ints.
(def w2m_r_all_gather ((s i64) (d i64) (n i64) (dt i64) (comm i64) (st i64)) -> i64
  (let ((ty i64 (call-leaf c_int dt)) (r i64 0) (k i64 (call-leaf gget (offsetof G n_preflight))))
    (cond
      ((and (= ty 1) (= n 32))
       (if (< k 16)
         (progn
           (call-leaf vec_put (offsetof G pf_ops) k (call-leaf lds32 (+ s 4)))
           (call-leaf vec_put (offsetof G pf_seqs) k (call-leaf ld64 (+ s 8)))))
       (call-leaf gset (offsetof G n_preflight) (+ k 1))
       (while (< r 4) (call-leaf c_memcpy (+ d (* r n)) s n) (set! r (+ r 1))))
      ((and (= ty 2) (= n 133))
       (call-leaf gadd (offsetof G n_meta) 1)
       (while (< r 4) (call-leaf rank_meta (+ d (* r 532)) s r 532) (set! r (+ r 1)))))
    (return 0)))
(def w2m_r_group_start () -> i64 (return (call-leaf gadd (offsetof G n_group) 1)))
(def w2m_r_send () -> i64 (return (call-leaf gadd (offsetof G n_send) 1)))
(def w2m_r_recv () -> i64 (return (call-leaf gadd (offsetof G n_recv) 1)))
(def w2m_r_async_error ((comm i64) (out i64)) -> i64 (return (call-leaf st32 out 0)))

;; ---- Signals ----

;; Report, then let the default action end the process.
(def w2m_on_signal ((sig i64)) -> i64
  (call-leaf t_reset) (call-leaf t_s (bytes "W2G_FUZZ_FATAL_SIG\n")) (call-leaf t_out 2)
  (call-leaf c_signal sig 0)
  (call-leaf c_raise sig)
  (return 0))

;; ---- Addresses, in the order that w2g_host.als names them ----

(static-data mocks (array u64 21)
  ((leaf-addr w2m_ok) (leaf-addr w2m_launch) (leaf-addr w2m_alloc) (leaf-addr w2m_htod_async)
   (leaf-addr w2m_r_launch) (leaf-addr w2m_r_alloc) (leaf-addr w2m_r_free) (leaf-addr w2m_r_copy) (leaf-addr w2m_r_dtod)
   (leaf-addr w2m_r_memset) (leaf-addr w2m_r_memset32) (leaf-addr w2m_r_sync) (leaf-addr w2m_r_event)
   (leaf-addr w2m_r_sgemm) (leaf-addr w2m_r_gemm_ex) (leaf-addr w2m_r_all_gather) (leaf-addr w2m_r_group_start)
   (leaf-addr w2m_r_send) (leaf-addr w2m_r_recv) (leaf-addr w2m_r_async_error) (leaf-addr w2m_on_signal)) :ro)
(def w2m_address ((k i64)) -> i64 (return (table-ref mocks k)))
