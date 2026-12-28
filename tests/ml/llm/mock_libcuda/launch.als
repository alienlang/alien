;;; tests/ml/llm/mock_libcuda/launch.als -- Part 5 of the mock CUDA driver: PTX libraries, kernels, launches, graph capture
;;; and L2 persistence.

;; ---- PTX libraries ----

;; Address of `.visible .entry NAME(` in PTX text, or 0.
(def- find_entry ((ptx i64) (name i64)) -> i64
  (local-buf pat 128)
  (let ((i i64 0) (c i64 (call-leaf ldb name)))
    (slice-memcpy! pat 0 (bytes ".visible .entry ") 0 16)
    (while (and (!= c 0) (< i 110))
      (put! pat (+ i 16) c)
      (set! i (+ i 1))
      (set! c (call-leaf ldb (+ name i))))
    (put! pat (+ i 16) 40)
    (return (call-leaf c_strstr ptx pat))))

;; First byte c at or after p, or the address of the final 0.
(def- skip_to ((p i64) (c i64)) -> i64
  (let ((x i64 (call-leaf ldb p)))
    (while (and (!= x c) (!= x 0))
      (set! p (+ p 1))
      (set! x (call-leaf ldb p)))
    (return p)))

;; 1 if n bytes at p start with the literal.
(def- starts ((p i64) (n i64) (lit (slice u8))) -> i64
  (if (< n (len lit)) (return 0))
  (return (if (= (call-leaf c_memmem p (len lit) lit) p) 1 0)))

;; Record the kind of each parameter of kernel row k: 1 for a 64-bit pointer, 2 for a 128-byte struct of pointers, else 0.
(def- parse_params ((k i64) (p i64)) -> i64
  (let ((np i64 0)
        (e i64 0)
        (kind i64 0)
        (c i64 0))
    (set! p (+ (call-leaf skip_to p 40) 1))
    (while (< np 64)
      (set! c (call-leaf ldb p))
      (while (or (= c 32) (= c 9) (= c 10))
        (set! p (+ p 1))
        (set! c (call-leaf ldb p)))
      (if (or (= c 0) (= c 41)) (break))
      (set! e (call-leaf skip_to p 10))
      (set! kind 0)
      (cond
        ((= (call-leaf starts p (- e p) (bytes ".param .u64")) 1) (set! kind 1))
        ((= (call-leaf starts p (- e p) (bytes ".param .align 8 .b8")) 1)
          (if (!= (call-leaf c_memmem p (- e p) (bytes "[128]")) 0) (set! kind 2))))
      (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p (+ k (offsetof Kern kinds)))
        (ptr-put-u8! b np kind))
      (set! np (+ np 1))
      (set! p e))
    (return (call-leaf sto (+ k (offsetof Kern np)) np))))

;; Bytes of static shared memory that the entry at p declares.
;; A scalar counts as 8 bytes, the widest type, and an array without a size as 0. Any other array size that isn't a plain
;; decimal number counts as more than any limit, so a launch is refused rather than checked against a wrong size.
(def- parse_smem ((p i64)) -> i64
  (let ((end i64 (+ p (call-leaf c_strlen p)))
        (nxt i64 0)
        (tot i64 0)
        (v i64 0)
        (c i64 0))
    (set! nxt (call-leaf c_memmem (+ p 16) (- (- end p) 16) (bytes ".visible .entry ")))
    (if (!= nxt 0) (set! end nxt))
    (set! p (call-leaf c_memmem p (- end p) (bytes ".shared ")))
    (while (!= p 0)
      (set! p (+ p 8))
      (set! v 0)
      (set! nxt p)
      (set! c (call-leaf ldb nxt))
      (while (and (!= c 0) (!= c 91) (!= c 59))
        (set! nxt (+ nxt 1))
        (set! c (call-leaf ldb nxt)))
      (if (or (= c 0) (u>= nxt end)) (break))
      (if (= c 59)
        (set! v 8)
        (progn
          (set! nxt (+ nxt 1))
          (set! c (call-leaf ldb nxt))
          (while (and (> c 0) (<= c 32))
            (set! nxt (+ nxt 1))
            (set! c (call-leaf ldb nxt)))
          (if (and (!= c 93) (or (< c 48) (> c 57))) (return 1073741824))))
      (while (and (>= c 48) (<= c 57))
        (set! v (+ (* v 10) (- c 48)))
        (set! nxt (+ nxt 1))
        (set! c (call-leaf ldb nxt)))
      (set! tot (+ tot v))
      (set! p (call-leaf c_memmem p (- end p) (bytes ".shared "))))
    (return tot)))

(def culibraryloaddata ((lib i64) (code i64) (jo i64) (jv i64) (nj i64) (lo i64) (lv i64) (nl i64)) -> i64
  (let ((id i64 0))
    (if (or (= (call-leaf ctx) 0) (= code 0)) (return 201))
    (if (!= (call-leaf c_memmem code (call-leaf c_strlen code) (bytes ".target sm_90a")) 0)
      (if (= (call-leaf inj 18) 1)
        (progn
          (call-leaf xadd (call-leaf at_trace 13) 1)
          (return 222))))
    (call-leaf lock)
    (set! id (call-leaf hit (offsetof St nlibs)))
    (if (>= id 16) (progn (call-leaf unlock) (return 2)))
    (call-leaf sto (call-leaf at_lib id) (call-leaf c_strdup code))
    (call-leaf unlock)
    (call-leaf sto lib (+ 20480 id))
    (call-leaf hit (offsetof St libs_loaded))
    (return 0)))

;; Row of kernel `name` in library `lid`, added on first use, or 0 when the table is full. The caller holds the lock.
(def- kern_row ((lid i64) (name i64) (entry i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf get (offsetof St nkerns))) (row i64 (call-leaf at_kern 0)) (c i64 0))
    (while (< i n)
      (if (= (call-leaf ld (+ row (offsetof Kern lib))) lid)
        (if (= (call-leaf c_strcmp row name) 0) (return row)))
      (set! row (+ row 176))
      (set! i (+ i 1)))
    (if (>= n 256) (return 0))
    (set! i (call-leaf c_strlen name))
    (call-leaf c_memcpy row name (if (< i 79) i 79))
    (call-leaf sto (+ row (offsetof Kern lib)) lid)
    (call-leaf sto (+ row (offsetof Kern smem)) (call-leaf parse_smem entry))
    (call-leaf sto (+ row (offsetof Kern optin)) 49152)
    (call-leaf parse_params row entry)
    (call-leaf put (offsetof St nkerns) (+ n 1))
    (return row)))
(def culibrarygetkernel ((out i64) (lib i64) (name i64)) -> i64
  (let ((lid i64 (- lib 20480)) (ptx i64 0) (entry i64 0) (row i64 0))
    (if (or (= name 0) (not (u< lid 16))) (return 1))
    (set! ptx (call-leaf ld (call-leaf at_lib lid)))
    (if (= ptx 0) (return 1))
    (set! entry (call-leaf find_entry ptx name))
    (if (= entry 0) (return 500))
    (call-leaf lock)
    (set! row (call-leaf kern_row lid name entry))
    (call-leaf unlock)
    (if (= row 0) (return 2))
    (return (call-leaf sto out row))))
;; Attribute 8 raises the shared memory a launch may use.
(def cukernelsetattribute ((attr i64) (val i64) (k i64) (dev i64)) -> i64
  (if (= k 0) (return 1))
  (if (= (call-leaf sx attr) 8) (call-leaf sto (+ k (offsetof Kern optin)) (bit-and val 0xffffffff)))
  (return 0))
;; Encode a 2D TMA descriptor: aligned output, a supported type, a live base, and at least 16 x 16 boxes.
(def cutensormapencodetiled ((tm i64) (dt i64) (rk i64) (gp i64) (gd i64) (gs i64) (bd i64) (es i64) (il i64) (sw i64) (l2 i64)
                             (oob i64)) -> i64
  (let ((d i64 (call-leaf sx dt)))
    (if (= (call-leaf ctx) 0) (return 201))
    (if (or (= tm 0) (!= (bit-and tm 63) 0)) (return 1))
    (if (and (!= d 0) (!= d 6) (!= d 9))
      (return 1))
    (if (!= (call-leaf sx rk) 2) (return 1))
    (if (or (= gp 0) (= gd 0) (= gs 0) (= bd 0) (= es 0))
      (return 1))
    (if (= (call-leaf check_range gp 16) 0) (return 1))
    (if (!= (bit-and (call-leaf ld gs) 15) 0) (return 1))
    (if (or (u< (bit-and (call-leaf ldi bd) 0xffffffff) 16) (u< (bit-and (call-leaf ldi (+ bd 4)) 0xffffffff) 16)) (return 1))
    (call-leaf c_memset tm 165 128)
    (call-leaf hit (offsetof St tma_enc))
    (return 0)))

;; ---- Launch ----

;; 1 if a kernel name is the literal, or contains it.
(def- is ((fn i64) (n i64) (lit (slice u8))) -> i64
  (return (if (= n (len lit)) (call-leaf starts fn n lit) 0)))
(def- has ((fn i64) (n i64) (lit (slice u8))) -> i64
  (return (if (!= (call-leaf c_memmem fn n lit) 0) 1 0)))
;; Add 1 to a counter if yes is 1.
(def- hit_if ((yes i64) (o i64)) -> i64
  (if (= yes 1) (call-leaf hit o))
  (return 0))

;; Record the buffers that a launch on stream s uses. A pointer into a buffer with pending legacy-stream DMA is a race on a
;; non-blocking stream, which has no order with the legacy stream: that launch fails.
(def- track_args ((k i64) (s i64) (pp i64)) -> i64
  (let ((i i64 0) (j i64 0) (np i64 (call-leaf ld (+ k (offsetof Kern np)))) (kind i64 0) (a i64 0))
    (if (= (bit-and (call-leaf ld (+ s (offsetof Stream flags))) 1) 1)
      (while (< i np)
        (if (= (call-leaf ldb (+ (+ k (offsetof Kern kinds)) i)) 1)
          (if (= (call-leaf ldma_hit (call-leaf pu pp i)) 1)
            (progn
              (call-leaf hit (offsetof St viol_ldma))
              (return 700))))
        (set! i (+ i 1))))
    (set! i 0)
    (while (< i np)
      (set! kind (call-leaf ldb (+ (+ k (offsetof Kern kinds)) i)))
      (set! a (call-leaf ld (+ pp (shl i 3))))
      (if (and (= kind 1) (!= a 0)) (call-leaf sref_record s (call-leaf ld a)))
      (if (and (= kind 2) (!= a 0))
        (progn
          (set! j 0)
          (while (< j 16)
            (call-leaf sref_record s (call-leaf ld (+ a (shl j 3))))
            (set! j (+ j 1)))))
      (set! i (+ i 1)))
    (return 0)))

;; 1 if a, b and c are three different addresses.
(def- distinct ((a i64) (b i64) (c i64)) -> i64
  (return
    (if (and (!= a b) (!= b c) (!= a c))
      1
      0)))

;; Check the arguments of kernels that must not alias or that need live outputs, and count launches by kernel family.
;; Returns 1 for bad arguments.
(def- count_launch ((fn i64) (n i64) (gy i64) (pp i64)) -> i64
  (let ((casc i64 (call-leaf is fn n (bytes "k_gqa_flash_decode_cascade"))))
    (if (= (call-leaf has fn n (bytes "hopper_wgmma")) 1)
      (progn
        (if (or (= (call-leaf check_range (call-leaf pu pp 0) 2) 0) (!= (bit-and (call-leaf ld (+ pp 112)) 63) 0)) (return 1))
        (call-leaf hit (offsetof St hop_launches))))
    (call-leaf hit_if (call-leaf has fn n (bytes "awq_")) (offsetof St awq_launches))
    (if (= (call-leaf is fn n (bytes "k_bf16_to_f16_vec")) 1)
      (progn
        (if (or (= (call-leaf check_range (call-leaf pu pp 0) 2) 0) (= (call-leaf check_range (call-leaf pu pp 1) 2) 0)) (return 1))
        (call-leaf hit (offsetof St bf16_f16))))
    (call-leaf hit_if (bit-or (call-leaf is fn n (bytes "k_splitk_reduce_m1")) (call-leaf is fn n (bytes "k_marlin_splitk_reduce")))
      (offsetof St sk_reduce))
    (call-leaf hit_if (bit-or (call-leaf has fn n (bytes "gqa_")) (call-leaf has fn n (bytes "prefill_"))) (offsetof St attn_launches))
    (if (or (= casc 1) (= (call-leaf is fn n (bytes "k_gqa_flash_decode_splitk")) 1))
      (progn
        (if (= (call-leaf distinct (call-leaf pu pp 0) (call-leaf pu pp 1) (call-leaf pu pp 2)) 0) (return 1))
        (if (or (= (call-leaf check_range (call-leaf pu pp 0) 4) 0)
              (= (call-leaf check_range (call-leaf pu pp 1) 4) 0)
              (= (call-leaf check_range (call-leaf pu pp 2) 4) 0))
          (return 1))
        (call-leaf hit_if casc (offsetof St casc_launches))))
    (if (= (call-leaf is fn n (bytes "k_gqa_flash_decode_reduce")) 1)
      (if (= (call-leaf distinct (call-leaf pu pp 2) (call-leaf pu pp 3) (call-leaf pu pp 4)) 0) (return 1)))
    (call-leaf hit_if (call-leaf is fn n (bytes "k_detect_shared_prefix")) (offsetof St pfx_launches))
    (if (= (call-leaf is fn n (bytes "k_paged_flash_prefill_gqa4")) 1)
      (if (> gy (call-leaf get (offsetof St pref_max_gy))) (call-leaf put (offsetof St pref_max_gy) gy)))
    (if (= (call-leaf is fn n (bytes "k_qknorm_rope_kv_scatter")) 1)
      (progn
        (if (= (call-leaf pu pp 0) (call-leaf pu pp 2)) (return 1))
        (call-leaf hit (offsetof St rope_launches))))
    (call-leaf hit_if (call-leaf is fn n (bytes "k_silu_mul")) (offsetof St silu_launches))
    (call-leaf hit_if (call-leaf has fn n (bytes "fsm_")) (offsetof St fsm_launches))
    (call-leaf hit_if (call-leaf is fn n (bytes "k_spec_verify_accept")) (offsetof St spec_launches))
    (return 0)))

;; k_probe_sm90a_feat: whether the device runs sm_90a code.
(def- run_probe ((pp i64)) -> i64
  (let ((v i64 (call-leaf get (offsetof St sm90a_probe))))
    (if (= (call-leaf inj 22) 1) (call-leaf as_mock_inject 1 1))
    (if (< v 0)
      (set! v (if (and (= (call-leaf get (offsetof St sm_maj)) 9) (= (call-leaf get (offsetof St sm_min)) 0)) 1 0)))
    (return (call-leaf stoi (call-leaf pu pp 0) v))))
;; k_selftest_u64_reader: note the result words, which the writer fills in.
(def- run_u64_reader ((s i64) (pp i64)) -> i64
  (let ((torn i64 (call-leaf pu pp 3)) (obs i64 (call-leaf pu pp 4)) (trans i64 (call-leaf pu pp 5)))
    (call-leaf xadd (call-leaf at_trace 8) 1)
    (if (!= (call-leaf pu pp 2) 0) (call-leaf stoi (call-leaf pu pp 2) 1))
    (if (!= torn 0) (call-leaf stoi torn 1))
    (if (!= obs 0) (call-leaf sto obs 0))
    (if (!= trans 0) (call-leaf stoi trans 0))
    (call-leaf lock)
    (call-leaf put (offsetof St u64_flag) (call-leaf pu pp 0))
    (call-leaf put (offsetof St u64_torn) torn)
    (call-leaf put (offsetof St u64_obs) obs)
    (call-leaf put (offsetof St u64_trans) trans)
    (call-leaf put (offsetof St u64_r_st) s)
    (call-leaf put (offsetof St u64_r_buf) (call-leaf pu pp 0))
    (call-leaf unlock)
    (return 0)))
;; k_selftest_u64_writer: publish 2^32 and complete the waiting reader. A test can ask for a torn read (1) or for a reader
;; that saw no intermediate value (2).
(def- run_u64_writer ((s i64) (pp i64)) -> i64
  (let ((flag i64 (call-leaf pu pp 0))
        (ready i64 (call-leaf pu pp 2))
        (torn i64 0)
        (obs i64 0)
        (trans i64 0)
        (mode i64 0))
    (call-leaf xadd (call-leaf at_trace 9) 1)
    (if (!= flag 0) (call-leaf sto flag 4294967296))
    (if (!= (call-leaf pu pp 1) 0) (call-leaf stoi (call-leaf pu pp 1) 1))
    (call-leaf lock)
    (call-leaf put (offsetof St u64_w_st) s)
    (call-leaf put (offsetof St u64_w_buf) flag)
    (set! torn (call-leaf get (offsetof St u64_torn)))
    (set! obs (call-leaf get (offsetof St u64_obs)))
    (set! trans (call-leaf get (offsetof St u64_trans)))
    (set! mode (call-leaf get (offsetof St corrupt_u64)))
    (if (and (!= ready 0) (= (call-leaf get (offsetof St u64_flag)) flag))
      (if (and (!= (call-leaf ldi ready) 0) (!= torn 0) (!= obs 0) (!= trans 0))
        (progn
          (call-leaf stoi torn (if (= mode 1) 1 0))
          (call-leaf sto obs (if (= mode 1) 4294967295 4294967296))
          (call-leaf stoi trans (cond ((= mode 1) 2) ((= mode 2) 0) (else 4))))))
    (call-leaf unlock)
    (return 0)))
;; k_tp_embed_tokens: a row that takes its token from the previous step waits for that step's generation, and aborts (2) if
;; the flag has not reached it. Returns 1 for aliased arguments.
(def- run_tp_embed ((pp i64)) -> i64
  (let ((d i64 (call-leaf pu pp 2))
        (mt i64 (call-leaf pu pp 3))
        (pf i64 (call-leaf pu pp 4))
        (hab i64 (call-leaf pu pp 6))
        (r i64 0)
        (nt i64 0)
        (gen i64 0))
    (if (= pf hab) (return 1))
    (if (and (!= d 0) (!= mt 0) (!= pf 0) (!= hab 0))
      (progn
        (set! nt (call-leaf ldi (+ d 8)))
        (if (> nt 4096) (set! nt 4096))
        (while (< r nt)
          (if (>= (call-leaf ldi (+ (+ d 49260) (shl r 2))) 0)
            (progn
              (set! gen (call-leaf ld (+ mt 8)))
              (call-leaf put (offsetof St tp_wait_gen) gen)
              (if (u< (call-leaf ld pf) gen) (call-leaf stoi hab 2))
              (break)))
          (set! r (+ r 1)))))
    (call-leaf hit (offsetof St tp_launches))
    (return 0)))
;; k_reduce_global_argmax: token 0 for every logits row, then publish the generation.
(def- run_argmax ((pp i64)) -> i64
  (let ((sh i64 (call-leaf pu pp 0)) (ds i64 (call-leaf pu pp 1)) (fl i64 (call-leaf pu pp 2)) (d i64 (call-leaf pu pp 5))
        (mt i64 (call-leaf pu pp 6)) (nr i64 0) (r i64 0))
    (if (!= d 0) (set! nr (call-leaf ldi (+ d 20))))
    (while (and (< r nr) (< r 256))
      (if (!= sh 0) (call-leaf stoi (+ sh (shl r 2)) 0))
      (if (!= ds 0) (call-leaf stoi (+ ds (shl r 2)) 0))
      (set! r (+ r 1)))
    (if (and (!= fl 0) (!= mt 0)) (call-leaf sto fl (call-leaf ld mt)))
    (return 0)))

;; Self-test and tensor-parallel kernels, then their counters. Returns 1 for bad arguments.
(def- run_tp ((fn i64) (n i64) (s i64) (pp i64)) -> i64
  (let ((argmax i64 (call-leaf is fn n (bytes "k_reduce_global_argmax"))))
    (cond
      ((= (call-leaf is fn n (bytes "k_selftest_u64_reader")) 1) (call-leaf run_u64_reader s pp))
      ((= (call-leaf is fn n (bytes "k_selftest_u64_writer")) 1) (call-leaf run_u64_writer s pp))
      ((= (call-leaf is fn n (bytes "k_selftest_dma_gen")) 1) (call-leaf emul_dma_gen pp))
      ((= (call-leaf is fn n (bytes "k_publish_u64_flag")) 1)
        (call-leaf xadd (call-leaf at_trace 4) 1)
        (if (and (!= (call-leaf pu pp 0) 0) (!= (call-leaf pu pp 1) 0))
          (call-leaf sto (call-leaf pu pp 0) (call-leaf ld (call-leaf pu pp 1)))))
      ((= (call-leaf is fn n (bytes "k_tp_embed_tokens")) 1)
        (if (= (call-leaf run_tp_embed pp) 1) (return 1))))
    (call-leaf hit_if (call-leaf has fn n (bytes "hfma2_sm90a_")) (offsetof St m1_sm90a))
    (call-leaf hit_if (call-leaf has fn n (bytes "hfma2_indep_")) (offsetof St m1_indep))
    (call-leaf hit_if (call-leaf has fn n (bytes "hfma2_collab_")) (offsetof St m1_collab))
    (call-leaf hit_if
      (bit-or (bit-or (bit-or (call-leaf has fn n (bytes "add_multi_")) (call-leaf has fn n (bytes "selftest_")))
                (bit-or (call-leaf is fn n (bytes "k_tp_ar_add_rmsnorm")) (call-leaf is fn n (bytes "k_local_argmax_row"))))
        argmax)
      (offsetof St tp_launches))
    (if (= argmax 1) (call-leaf run_argmax pp))
    (return 0)))

;; k_awq_repack, and the armed failure of the synchronization that follows it.
(def- run_awq_repack ((pp i64)) -> i64
  (let ((n i64 0))
    (call-leaf emul_awq_repack pp)
    (if (> (call-leaf get (offsetof St awq_arm)) 0)
      (progn
        (set! n (call-leaf xchg (+ (call-leaf st) (offsetof St awq_arm)) 0))
        (call-leaf kbusy_add (call-leaf pu pp 3))
        (call-leaf kbusy_add (call-leaf pu pp 4))
        (call-leaf kbusy_add (call-leaf pu pp 5))
        (call-leaf as_mock_inject 1 n)))
    (return 0)))
;; k_marlin_splitk_reduce, only for a descriptor launch of moderate size.
(def- run_marlin_reduce ((pp i64)) -> i64
  (let ((mb i64 0)
        (n i64 0))
    (if (or (= (call-leaf ld (+ pp 24)) 0) (= (call-leaf pu pp 2) 0)) (return 0))
    (set! mb (call-leaf pint pp 3))
    (set! n (call-leaf pint pp 4))
    (if (and (<= n 8192)
          (<= (* (shl (* n mb) 2) (call-leaf pint pp 5)) 16777216)
          (<= (call-leaf ntok pp 2) mb))
      (call-leaf emul_marlin_reduce pp))
    (return 0)))
;; k_silu_mul, only when the whole input is live.
(def- run_silu ((pp i64)) -> i64
  (let ((nt i64 (call-leaf ntok pp 3)) (gu i64 (call-leaf pu pp 2)))
    (if (or (<= nt 0) (= gu 0)) (return 0))
    (if (= (call-leaf check_range gu (shl (* nt (call-leaf pint pp 4)) 2)) 1) (call-leaf emul_silu_mul pp))
    (return 0)))
;; k_qknorm_rope_kv_scatter, only for up to four tokens and with its tables.
(def- run_qknorm_rope ((pp i64)) -> i64
  (let ((nt i64 (call-leaf ntok pp 7)))
    (if (and (> nt 0)
          (<= nt 4)
          (!= (call-leaf pu pp 5) 0)
          (!= (call-leaf pu pp 6) 0))
      (call-leaf emul_qknorm_rope pp))
    (return 0)))
;; k_fsm_apply_mask_bf16: count launches, and those whose descriptor has an active mask.
(def- run_fsm_mask ((pp i64)) -> i64
  (let ((d i64 (call-leaf pu pp 4)))
    (call-leaf hit (offsetof St fsm_mask))
    (if (!= d 0)
      (if (!= (call-leaf ldi (+ d 36)) 0) (call-leaf hit (offsetof St fsm_mask_act))))
    (return 0)))

;; Run the CPU version of a model kernel. Kernels without one only count.
(def- run_model ((fn i64) (n i64) (pp i64)) -> i64
  (cond
    ((= (call-leaf is fn n (bytes "k_sample_rows")) 1)
      (call-leaf emul_sample_rows pp)
      (call-leaf stamp_logits pp))
    ((= (call-leaf is fn n (bytes "k_sample_rows_tp_finite")) 1) (call-leaf emul_sample_rows pp))
    ((= (call-leaf is fn n (bytes "k_awq_repack")) 1) (call-leaf run_awq_repack pp))
    ((= (call-leaf is fn n (bytes "k_awq_dequant_to_fp32")) 1) (call-leaf emul_awq_dequant pp))
    ((= (call-leaf is fn n (bytes "k_splitk_reduce_add_rmsnorm")) 1) (call-leaf emul_fused_rms pp))
    ((= (call-leaf is fn n (bytes "k_add_rmsnorm")) 1)
      (if (and (!= (call-leaf pu pp 5) 0) (<= (call-leaf ntok pp 5) 4096)) (call-leaf emul_add_rms pp)))
    ((= (call-leaf is fn n (bytes "k_marlin_splitk_reduce")) 1) (call-leaf run_marlin_reduce pp))
    ((= (call-leaf is fn n (bytes "k_splitk_reduce_silu_f16")) 1) (call-leaf emul_splitk_silu pp))
    ((= (call-leaf is fn n (bytes "k_silu_mul")) 1) (call-leaf run_silu pp))
    ((= (call-leaf is fn n (bytes "k_splitk_reduce_rope_kv_scatter")) 1) (call-leaf emul_splitk_rope pp))
    ((= (call-leaf is fn n (bytes "k_qknorm_rope_kv_scatter")) 1) (call-leaf run_qknorm_rope pp))
    ((= (call-leaf is fn n (bytes "k_apply_block_deltas")) 1)
      (if (!= (call-leaf pu pp 1) 0) (call-leaf emul_apply_deltas pp)))
    ((= (call-leaf is fn n (bytes "k_fsm_apply_mask_bf16")) 1) (call-leaf run_fsm_mask pp)))
  (return 0))

(def culaunchkernel ((k i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (sm i64) (s i64) (pp i64) (ex i64)) -> i64
  (let ((n i64 0)
        (smem i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (if (or (= k 0) (= pp 0) (= (call-leaf sx gx) 0) (= (call-leaf sx gy) 0))
      (return 1))
    (if (= (call-leaf inj 4) 1) (return 700))
    (if (!= s 0)
      (if (= (call-leaf track_args k s pp) 700) (return 700)))
    (call-leaf flush)
    (set! smem (+ (call-leaf ld (+ k (offsetof Kern smem))) (bit-and sm 0xffffffff)))
    (if (and (> smem 49152) (> smem (call-leaf ld (+ k (offsetof Kern optin))))) (return 1))
    (call-leaf hit (offsetof St launches))
    (set! n (call-leaf c_strlen k))
    (if (= (call-leaf count_launch k n (call-leaf sx gy) pp) 1) (return 1))
    (if (= (call-leaf is k n (bytes "k_probe_sm90a_feat")) 1) (return (call-leaf run_probe pp)))
    (if (= (call-leaf run_tp k n s pp) 1) (return 1))
    (return (call-leaf run_model k n pp))))

;; ---- Graphs ----

(def custreambegincapture_v2 ((s i64) (m i64)) -> i64
  (if (or (= (call-leaf ctx) 0) (= s 0)) (return 201))
  (call-leaf hit (offsetof St g_beg_calls))
  (if (!= (call-leaf get (offsetof St fail_cap)) 0) (return 700))
  (if (= (call-leaf take_at (offsetof St fail_g_beg)) 1) (return 700))
  (call-leaf sto (+ s (offsetof Stream capturing)) 1)
  (return (call-leaf sto (+ s (offsetof Stream cap_n)) 0)))
;; New graph with a copy of n buffer addresses, or 0.
(def- new_graph ((c i64) (n i64) (ptrs i64)) -> i64
  (let ((g i64 (call-leaf calloc 1 2064)))
    (if (= g 0) (return 0))
    (call-leaf sto (+ g (offsetof Graph ctx)) c)
    (call-leaf sto (+ g (offsetof Graph n)) n)
    (call-leaf c_memcpy (+ g (offsetof Graph ptrs)) ptrs (shl n 3))
    (return g)))
(def custreamendcapture ((s i64) (out i64)) -> i64
  (let ((g i64 0))
    (if (or (= (call-leaf ctx) 0) (= s 0) (= out 0))
      (return 201))
    (call-leaf take_res)
    (call-leaf sto (+ s (offsetof Stream capturing)) 0)
    (if (= (call-leaf take_at (offsetof St fail_g_end)) 1) (progn (call-leaf sto out 0) (return 901)))
    (set! g (call-leaf new_graph 0 (call-leaf ld (+ s (offsetof Stream cap_n))) (+ s (offsetof Stream ptrs))))
    (if (= g 0) (return 2))
    (call-leaf sto out g)
    (call-leaf hit (offsetof St live_graphs))
    (call-leaf hit (offsetof St g_captures))
    (return 0)))
;; Kind 25 fails without a handle. Kind 24 fails but returns one, which the caller must destroy.
(def cugraphinstantiatewithflags ((out i64) (g i64) (f i64)) -> i64
  (let ((x i64 0))
    (call-leaf take_res)
    (if (or (= (call-leaf ctx) 0) (= g 0) (= out 0))
      (return 201))
    (if (= (call-leaf take_at (offsetof St fail_g_inst)) 1) (progn (call-leaf sto out 0) (return 902)))
    (if (= (call-leaf inj 25) 1) (progn (call-leaf sto out 0) (return 2)))
    (set! x (call-leaf new_graph (call-leaf ctx) (call-leaf ld (+ g (offsetof Graph n))) (+ g (offsetof Graph ptrs))))
    (if (= x 0) (return 2))
    (call-leaf sto out x)
    (call-leaf hit (offsetof St live_gexecs))
    (return (if (= (call-leaf inj 24) 1) 700 0))))
(def cugraphlaunch ((x i64) (s i64)) -> i64
  (let ((i i64 0) (n i64 0) (rc i64 (call-leaf get (offsetof St fail_glaunch))))
    (if (or (= (call-leaf ctx) 0) (= x 0)) (return 201))
    (if (!= rc 0) (return rc))
    (if (= (call-leaf take_at (offsetof St fail_g_launch)) 1) (return 903))
    (set! n (call-leaf ld (+ x (offsetof Graph n))))
    (while (< i n)
      (call-leaf sref_add s (call-leaf ctx) (call-leaf ld (+ (+ x (offsetof Graph ptrs)) (shl i 3))))
      (set! i (+ i 1)))
    (call-leaf flush)
    (call-leaf hit (offsetof St graph_launches))
    (return 0)))
(def cugraphdestroy ((g i64)) -> i64
  (if (= g 0) (return 400))
  (call-leaf c_free g)
  (call-leaf drop (offsetof St live_graphs))
  (return 0))
(def cugraphexecdestroy ((x i64)) -> i64
  (if (= x 0) (return 400))
  (if (!= (call-leaf ctx) 0) (call-leaf foreign (call-leaf ld (+ x (offsetof Graph ctx)))))
  (if (= (call-leaf take_at (offsetof St fail_g_del)) 1) (return 700))
  (call-leaf c_free x)
  (call-leaf drop (offsetof St live_gexecs))
  (return 0))

;; ---- L2 persistence ----

;; Limit 6 is the persisting L2 cache size of the context's device. A skip count comes before its failure count.
(def cuctxgetlimit ((val i64) (lim i64)) -> i64
  (let ((d i64 (call-leaf cur_dev)))
    (if (< d 0) (return 201))
    (if (= val 0) (return 1))
    (if (!= (call-leaf sx lim) 6) (return (call-leaf sto val 0)))
    (if (= (call-leaf take_at (offsetof St skip_l2_get)) 0)
      (if (= (call-leaf take_at (offsetof St fail_l2_get)) 1) (return 1)))
    (return (call-leaf sto val (call-leaf lda (call-leaf at_l2 d))))))
;; The driver may round a limit up, to a multiple of l2_round here.
(def cuctxsetlimit ((lim i64) (val i64)) -> i64
  (let ((d i64 (call-leaf cur_dev)) (g i64 0))
    (if (< d 0) (return 201))
    (if (!= (call-leaf sx lim) 6) (return 0))
    (call-leaf hit (offsetof St l2_sets))
    (if (= (call-leaf take_at (offsetof St skip_l2_set)) 0)
      (if (= (call-leaf take_at (offsetof St fail_l2_set)) 1) (return 1)))
    (set! g (call-leaf get (offsetof St l2_round)))
    (if (and (!= g 0) (!= val 0)) (set! val (* (udiv (- (+ val g) 1) g) g)))
    (return (call-leaf sta (call-leaf at_l2 d) val))))
(def cuctxresetpersistingl2cache () -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (call-leaf hit (offsetof St l2_resets))
  (return (call-leaf take_at (offsetof St fail_l2_rst))))
;; Attribute 1 is the access policy window. Its size is the second word of the value.
(def custreamsetattribute ((s i64) (attr i64) (val i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (or (= s 0) (= val 0)) (return 1))
  (if (= (call-leaf sx attr) 1)
    (progn
      (if (= (call-leaf take_at (offsetof St fail_l2_win)) 1) (return 1))
      (call-leaf put (offsetof St l2_win_bytes) (call-leaf ld (+ val 8)))
      (call-leaf hit (offsetof St l2_win_sets))))
  (return 0))
