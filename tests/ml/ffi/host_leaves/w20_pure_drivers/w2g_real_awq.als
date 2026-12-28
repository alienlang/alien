;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_real_awq.als -- 4-bit weights from end to end over the mock device made of
;;; host memory: repacking GPTQ and AWQ tensors with and without a group order, loading both from safetensors, products with
;;; a permuted input, a residual and element offsets, dequantization, and the FP8 key-value writer. Last, the program.

(extern-leaf c_pwrite "pwrite" ((fd i64) (p i64) (n i64) (at i64)) -> i64)

(def- slot2 ((a i64) (b i64)) -> i64 (return (call-leaf num2 (call-leaf slot_handle a) (call-leaf slot_handle b))))
(def- slot4 ((a i64) (b i64) (c i64) (d i64)) -> i64 (call-leaf slot2 a b) (return (call-leaf slot2 c d)))
;; The launches so far are kernel a and then kernel b.
(def- two_kernels ((a i64) (b i64)) -> i64
  (if (or (!= (call-leaf n_log) 2) (!= (call-leaf log_fn 0) (call-leaf awq_fn a))
          (!= (call-leaf log_fn 1) (call-leaf awq_fn b)))
    (call-leaf die (bytes "kernels of an AWQ command")))
  (return 0))
;; 1 if integers k to k + 2 of launch i have these values.
(def- ints3 ((i i64) (k i64) (a i64) (b i64) (c i64)) -> i64
  (return (if (and (= (call-leaf log_int i k) a) (= (call-leaf log_int i (+ k 1)) b)
                   (= (call-leaf log_int i (+ k 2)) c)) 1 0)))
(def- perm_at ((i i64)) -> i64 (return (call-leaf ld32 (+ (call-leaf gat (offsetof G perm)) (* i 4)))))

;; ---- Repacking. Slots: 1 weights, 2 zeros, 3 scales, 4 group of each column, 5 to 7 packed weights, scales and zeros, 8
;; column order. ----

;; Group of each of the 256 columns: alternating, or 128 columns each.
(def- set_groups ((alternating i64)) -> i64
  (let ((p i64 (call-leaf dev_of 4)) (k i64 0))
    (while (< k 256)
      (call-leaf st32 (+ p (* k 4)) (if (= alternating 1) (bit-and k 1) (shr k 7)))
      (set! k (+ k 1)))
    (return 0)))
;; Repack for 16 rows and 256 columns with groups of 128. order is a slot for the column order or 0.
(def- repack_gptq ((order i64) (row i64)) -> i64
  (call-leaf reset_logs)
  (call-leaf cmd (bytes "AWQ_REPACK_GPTQ")) (call-leaf slot4 1 2 3 4) (call-leaf slot2 5 6)
  (call-leaf num (call-leaf slot_handle 7))
  (call-leaf num (if (= order 0) 0 (call-leaf slot_handle order)))
  (call-leaf t_s (bytes " 16 256 128 1")) (call-leaf num row)
  (return (call-leaf must_run 1)))
(def- repacks () -> i64
  (let ((j i64 0) (want i64 0) (order i64 (call-leaf dev_of 8)) (kept i64 0))
    (call-leaf set_groups 1)
    (call-leaf repack_gptq 8 8)
    (call-leaf two_kernels 2 3)
    (if (or (!= (call-leaf log_word 0 1) order) (= (call-leaf ints3 0 0 16 256 8) 0) (= (call-leaf ints3 1 0 0 16 2) 0)
            (= (call-leaf ints3 1 3 1 24 8) 0) (!= (call-leaf gget (offsetof G n_perm)) 256))
      (call-leaf die (bytes "parameters of AWQ_REPACK_GPTQ")))
    ;; Even columns first, then odd ones.
    (while (< j 256)
      (set! want (if (< j 128) (* 2 j) (- (* 2 j) 255)))
      (if (or (!= (call-leaf ld32 (+ order (* j 4))) want) (!= (call-leaf perm_at j) want))
        (call-leaf die (bytes "column order")))
      (set! j (+ j 1)))
    ;; Without an output for the order, the command uses a temporary one and releases it or keeps it in the pool.
    (set! kept (call-leaf gget (offsetof G n_alloc)))
    (call-leaf repack_gptq 0 0)
    (if (or (= (call-leaf log_word 0 1) 0) (!= (call-leaf gget (offsetof G n_perm)) 256) (!= (call-leaf perm_at 1) 2)
            (!= (call-leaf perm_at 128) 1))
      (call-leaf die (bytes "temporary column order")))
    (if (and (!= (call-leaf gget (offsetof G n_alloc)) kept)
             (<= (call-leaf lds32 (call-leaf fat (offsetof At pool_len))) 0))
      (call-leaf die (bytes "temporary column order is leaked")))
    ;; Columns that are in order need none.
    (call-leaf set_groups 0)
    (call-leaf repack_gptq 0 0)
    (if (or (!= (call-leaf log_word 0 1) 0) (!= (call-leaf gget (offsetof G n_perm)) 0))
      (call-leaf die (bytes "order of ordered columns")))
    (call-leaf tensor 9 2 512)
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "AWQ_REPACK_AWQ")) (call-leaf slot4 9 2 3 5) (call-leaf slot2 6 7)
    (call-leaf t_s (bytes " 16 256 128 0"))
    (call-leaf must_run 1)
    (return (call-leaf two_kernels 0 1))))

;; ---- Loading from safetensors ----

;; Write the described memory to a temporary file, open it as file 1 with n tensors and return its handle. G.s 40 is the FILE.
(def- open_written ((n i64)) -> i64
  (let ((f i64 (call-leaf c_tmpfile)))
    (if (= f 0) (call-leaf die (bytes "tmpfile")))
    (if (!= (call-leaf c_fwrite (call-leaf gget (offsetof G st_mem)) 1 65536 f) 65536) (call-leaf die (bytes "fwrite")))
    (call-leaf c_fflush f)
    (call-leaf vec_put (offsetof G s) 40 f)
    (call-leaf gset (offsetof G st_shards) (call-leaf zalloc (sizeof Shard)))
    (call-leaf set_shard 0 (call-leaf c_int (call-leaf c_fileno f)))
    (return (call-leaf st_open n 1))))
(def- close_written () -> i64
  (call-leaf st_close)
  (return (call-leaf c_fclose (call-leaf vec_get (offsetof G s) 40))))
;; Name tensor i: letter, digit, then .g_idx, .qweight, .qzeros or .scales for kind 0 to 3.
(def- q_name ((letter i64) (digit i64) (kind i64)) -> i64
  (call-leaf t_reset) (call-leaf t_byte letter) (call-leaf t_byte (+ 48 digit))
  (return (cond
    ((= kind 0) (call-leaf t_s (bytes ".g_idx"))) ((= kind 1) (call-leaf t_s (bytes ".qweight")))
    ((= kind 2) (call-leaf t_s (bytes ".qzeros"))) (else (call-leaf t_s (bytes ".scales"))))))
;; Two GPTQ projections with alternating groups, p0 and p1, of 8 rows and 256 columns.
(def- gptq_file () -> i64
  (let ((k i64 0) (i i64 0) (j i64 0))
    (call-leaf st_begin 8)
    (while (< k 2)
      (set! i (* k 4))
      (call-leaf q_name 112 k 0) (call-leaf st_tensor i 9 256 0)
      (set! j 0)
      (while (< j 256) (call-leaf st32 (+ (call-leaf ten_data i) (* j 4)) (bit-and j 1)) (set! j (+ j 1)))
      (call-leaf q_name 112 k 1) (call-leaf st_tensor (+ i 1) 9 32 8)
      (call-leaf q_name 112 k 2) (call-leaf st_tensor (+ i 2) 9 2 1)
      (call-leaf q_name 112 k 3) (call-leaf st_tensor (+ i 3) 11 2 8)
      (set! k (+ k 1)))
    (return (call-leaf open_written 8))))
(def- load_gptq ((f i64)) -> i64
  (call-leaf reset_logs)
  (call-leaf cmd (bytes "AWQ_LOAD_SAFETENSORS_GPTQ")) (call-leaf num f) (call-leaf slot4 10 11 12 8)
  (call-leaf t_s (bytes " 128 1 p0 p1"))
  (return 0))
(def- gptq_load () -> i64
  (let ((f i64 (call-leaf gptq_file)) (one i64 (call-leaf alloc 4)))
    (call-leaf tensor 10 3 512) (call-leaf tensor 11 0 32) (call-leaf tensor 12 9 32)
    (call-leaf load_gptq f) (call-leaf must_run 1)
    ;; Both projections share the column order, and the second one starts at row 8.
    (if (or (!= (call-leaf n_log) 4) (!= (call-leaf log_int 0 2) 0) (!= (call-leaf log_int 2 2) 8)
            (!= (call-leaf log_word 0 1) (call-leaf dev_of 8)) (!= (call-leaf log_word 2 1) (call-leaf dev_of 8)))
      (call-leaf die (bytes "launches of a GPTQ load")))
    ;; Groups of the second projection that disagree with the first.
    (call-leaf st32 one 1)
    (call-leaf st32 (call-leaf ten_data 4) 1)
    (if (!= (call-leaf c_pwrite (call-leaf c_int (call-leaf c_fileno (call-leaf vec_get (offsetof G s) 40))) one 4
                       (+ 64 (call-leaf ten_get 4 (offsetof Tensor begin)))) 4)
      (call-leaf die (bytes "pwrite")))
    (call-leaf load_gptq f) (call-leaf must_fail 1)
    (if (or (= (call-leaf code_is (bytes "ERR_INVALID_ARG")) 0) (= (call-leaf msg_has (bytes "inconsistent g_idx")) 0))
      (call-leaf die (bytes "projections with different groups")))
    (call-leaf c_free one)
    (return (call-leaf close_written))))
;; An AWQ tensor set a0 and a symmetric GPTQ set s0 with ordered groups, zero points of 7 and scales of 2, of 16 rows and 256
;; columns.
(def- awq_file () -> i64
  (let ((j i64 0))
    (call-leaf st_begin 7)
    (call-leaf q_name 97 0 1) (call-leaf st_tensor 0 9 256 2)
    (call-leaf q_name 97 0 2) (call-leaf st_tensor 1 9 2 2)
    (call-leaf q_name 97 0 3) (call-leaf st_tensor 2 11 2 16)
    (call-leaf q_name 115 0 0) (call-leaf st_tensor 3 9 256 0)
    (while (< j 256) (call-leaf st32 (+ (call-leaf ten_data 3) (* j 4)) (shr j 7)) (set! j (+ j 1)))
    (call-leaf q_name 115 0 1) (call-leaf st_tensor 4 9 32 16)
    (call-leaf q_name 115 0 2) (call-leaf st_tensor 5 9 2 2) (call-leaf st_fill 5 4 0x77777777)
    (call-leaf q_name 115 0 3) (call-leaf st_tensor 6 11 2 16) (call-leaf st_fill 6 32 0x40000000)
    (return (call-leaf open_written 7))))
(def- awq_loads () -> i64
  (let ((f i64 (call-leaf awq_file)) (p i64 0))
    (call-leaf tensor 37 3 512) (call-leaf tensor 38 0 32) (call-leaf tensor 39 9 32)
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "AWQ_LOAD_SAFETENSORS_AWQ")) (call-leaf num f) (call-leaf slot2 37 38)
    (call-leaf num (call-leaf slot_handle 39))
    (call-leaf t_s (bytes " 128 a0")) (call-leaf must_run 1)
    (call-leaf two_kernels 0 1)
    (call-leaf tensor 40 3 256) (call-leaf tensor 41 0 8) (call-leaf tensor 42 9 8)
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "AWQ_LOAD_SAFETENSORS_AWQ_SLICED")) (call-leaf num f) (call-leaf slot2 40 41)
    (call-leaf num (call-leaf slot_handle 42)) (call-leaf t_s (bytes " 128 a0@0:8:0:128")) (call-leaf must_run 1)
    (if (or (!= (call-leaf n_log) 2) (!= (call-leaf log_fn 0) (call-leaf awq_fn 0)))
      (call-leaf die (bytes "launches of a sliced load")))
    (call-leaf tensor 43 0 16)
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "AWQ_LOAD_SYMGPTQ_W4")) (call-leaf num f) (call-leaf slot2 40 43)
    (call-leaf t_s (bytes " s0@0:16:0:128"))
    (call-leaf must_run 1)
    (set! p (call-leaf dev_of 43))
    (if (or (!= (call-leaf n_log) 1) (!= (call-leaf log_fn 0) (call-leaf awq_fn 2)) (!= (call-leaf ld32 p) 0x40000000)
            (!= (call-leaf ld32 (+ p 60)) 0x40000000))
      (call-leaf die (bytes "symmetric GPTQ load")))
    (return (call-leaf close_written))))

;; ---- Products. Slots: 13 bf16 input, 14 to 16 weights, scales and zeros, 17 residual, 18 output, 19 and 20 split work
;; space, 21 input sums, 22 f32 input, 24 f32 output. ----

;; Request a product of x and out with the column order of slot 8 and the residual at element 8. x starts at element 128 and
;; out at element 16.
(def- product ((x i64) (out i64)) -> i64
  (call-leaf reset_logs)
  (call-leaf cmd (bytes "AWQ_W4_GEMM")) (call-leaf num_at (call-leaf slot_handle x) 128) (call-leaf slot4 14 15 16 8)
  (call-leaf num_at (call-leaf slot_handle 17) 8)
  (return (call-leaf num_at (call-leaf slot_handle out) 16)))
(def- permuted_x () -> i64 (return (call-leaf ld64 (call-leaf fat (offsetof At xperm)))))
;; Two rows in two splits: permute the input, sum it by group, multiply, after clearing the semaphores.
(def- split_product () -> i64
  (let ((clear i64 (call-leaf gat (offsetof G clears))))
    (call-leaf product 13 18) (call-leaf slot2 19 20) (call-leaf num (call-leaf slot_handle 21))
    (call-leaf t_s (bytes " 2 16 256 2"))
    (call-leaf must_run 1)
    (if (or (!= (call-leaf n_log) 3) (!= (call-leaf n_clear) 1) (!= (call-leaf ld64 clear) (call-leaf dev_of 20)))
      (call-leaf die (bytes "steps of a split product")))
    (if (or (!= (call-leaf log_fn 0) (call-leaf awq_fn 4)) (!= (call-leaf log_word 0 0) (+ (call-leaf dev_of 13) 256))
            (!= (call-leaf log_word 0 1) (call-leaf permuted_x)) (!= (call-leaf log_word 0 2) (call-leaf dev_of 8))
            (= (call-leaf ints3 0 0 2 256 0) 0))
      (call-leaf die (bytes "input permutation")))
    (if (or (!= (call-leaf log_fn 1) (call-leaf awq_fn 6)) (!= (call-leaf log_word 1 0) (call-leaf permuted_x))
            (!= (call-leaf log_word 1 1) (call-leaf dev_of 21)))
      (call-leaf die (bytes "input sums")))
    (if (or (!= (call-leaf log_fn 2) (call-leaf awq_fn 8)) (!= (call-leaf log_word 2 0) (call-leaf permuted_x))
            (!= (call-leaf log_word 2 1) (call-leaf dev_of 14))
            (!= (call-leaf log_word 2 5) (+ (call-leaf dev_of 17) 16))
            (!= (call-leaf log_word 2 6) (+ (call-leaf dev_of 18) 32))
            (!= (call-leaf log_word 2 7) (call-leaf dev_of 19))
            (!= (call-leaf log_word 2 8) (call-leaf dev_of 20)))
      (call-leaf die (bytes "tensors of a split product")))
    (if (or (= (call-leaf ints3 2 0 2 16 256) 0) (!= (call-leaf log_int 2 3) 0) (!= (call-leaf log_int 2 4) 2))
      (call-leaf die (bytes "sizes of a split product")))
    (return 0)))
(def- vector_product () -> i64
  (call-leaf product 13 18) (call-leaf num2 0 0) (call-leaf num (call-leaf slot_handle 21))
  (call-leaf t_s (bytes " 1 16 256 1"))
  (call-leaf must_run 1)
  (call-leaf two_kernels 4 7)
  (if (or (!= (call-leaf n_clear) 0) (!= (call-leaf log_word 1 0) (call-leaf permuted_x))
          (!= (call-leaf log_word 1 4) (+ (call-leaf dev_of 17) 16))
          (!= (call-leaf log_word 1 5) (+ (call-leaf dev_of 18) 32)))
    (call-leaf die (bytes "tensors of a vector product")))
  (return 0))
;; f32 input and output with a bf16 residual, on a stream that DLPack users share: the command waits for its own work.
(def- float_product () -> i64
  (call-leaf put8 (call-leaf dlpack_active) 1) (call-leaf put64 (offsetof At stream) 0x99)
  (call-leaf product 22 24) (call-leaf num2 0 0) (call-leaf num 0) (call-leaf t_s (bytes " 2 16 256 1"))
  (call-leaf must_run 1)
  (call-leaf two_kernels 4 11)
  (if (or (< (call-leaf gget (offsetof G n_sync)) 2) (!= (call-leaf gget (offsetof G sync_log)) 2)
          (!= (call-leaf gget (offsetof G sync_stream)) 0x99))
    (call-leaf die (bytes "wait on a shared stream")))
  (if (or (!= (call-leaf log_word 0 0) (+ (call-leaf dev_of 22) 512)) (!= (call-leaf log_int 0 2) 1)
          (!= (call-leaf log_word 1 4) (+ (call-leaf dev_of 17) 16))
          (!= (call-leaf log_word 1 5) (+ (call-leaf dev_of 24) 64))
          (!= (call-leaf log_int 1 3) 1))
    (call-leaf die (bytes "tensors of an f32 product")))
  (call-leaf put8 (call-leaf dlpack_active) 0)
  (return (call-leaf put64 (offsetof At stream) 0)))
(def- products () -> i64
  (call-leaf tensor 13 8 640) (call-leaf tensor 14 3 512) (call-leaf tensor 15 0 32) (call-leaf tensor 16 9 32)
  (call-leaf tensor 17 8 64) (call-leaf tensor 18 8 64) (call-leaf tensor 19 0 64) (call-leaf tensor 20 3 64)
  (call-leaf tensor 21 0 4)
  (call-leaf split_product) (call-leaf vector_product)
  (call-leaf tensor 22 0 640) (call-leaf tensor 24 0 64)
  (call-leaf float_product)
  (call-leaf tensor 25 0 4096)
  (call-leaf reset_logs)
  (call-leaf cmd (bytes "AWQ_W4_DEQUANT")) (call-leaf slot4 14 15 16 8) (call-leaf num (call-leaf slot_handle 25))
  (call-leaf t_s (bytes " 16 256")) (call-leaf must_run 1)
  (if (or (!= (call-leaf n_log) 1) (!= (call-leaf log_fn 0) (call-leaf awq_fn 5))
          (!= (call-leaf log_word 0 3) (call-leaf dev_of 8)))
    (call-leaf die (bytes "dequantization")))
  (return 0))
;; Batch 2, two query heads and one key-value head of width 64, with room for four rows.
(def- kv_writer () -> i64
  (let ((i i64 26))
    (call-leaf tensor 26 8 512) (call-leaf tensor 27 8 64) (call-leaf tensor 28 8 64) (call-leaf tensor 29 0 64)
    (call-leaf tensor 30 0 64)
    (call-leaf tensor 31 2 2) (call-leaf tensor 32 8 256) (call-leaf tensor 33 9 256) (call-leaf tensor 34 9 256)
    (call-leaf tensor 35 0 4)
    (call-leaf tensor 36 0 4)
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "AWQ_QKNORM_ROPE_KV_WRITE_FP8"))
    (while (< i 37) (call-leaf num (call-leaf slot_handle i)) (set! i (+ i 1)))
    (call-leaf t_s (bytes " 2 2 1 64 4 1e-5")) (call-leaf must_run 1)
    (if (or (!= (call-leaf n_log) 1) (!= (call-leaf log_fn 0) (call-leaf awq_fn 12)))
      (call-leaf die (bytes "FP8 key-value writer")))
    (return 0)))
(def- awq_end_to_end () -> i64
  (call-leaf real_state)
  (call-leaf tensor 1 2 512) (call-leaf tensor 2 2 4) (call-leaf tensor 3 0 32) (call-leaf tensor 4 2 256)
  (call-leaf tensor 5 3 1024)
  (call-leaf tensor 6 0 48) (call-leaf tensor 7 9 48) (call-leaf tensor 8 2 256)
  (call-leaf repacks)
  (call-leaf gptq_load) (call-leaf awq_loads)
  (call-leaf products) (call-leaf kv_writer)
  (call-leaf cmd (bytes "AWQ_TRIM_SCRATCH")) (call-leaf must_run 1)
  (call-leaf free_state)
  (return (call-leaf free_device)))

;; The program. The linker names it main. An argument says that it runs under Memcheck.
(def w2g_host_main ((argc i64)) -> i64
  (call-leaf gset (offsetof G fill) (if (= (call-leaf c_int argc) 1) 1 0))
  (call-leaf gset (offsetof G g_rng) 0x123456789abcdef0)
  (call-leaf gset (offsetof G event_id) 100)
  (call-leaf gset (offsetof G nccl) (call-leaf symbol (bytes "w2s_nccl")))
  (call-leaf gset (offsetof G p2p) (call-leaf symbol (bytes "w2s_p2p")))
  (call-leaf gset (offsetof G group) (call-leaf symbol (bytes "w2s_groups")))
  (call-leaf gset (offsetof G fault_at) (call-leaf symbol (bytes "w2s_moe_fault")))
  (call-leaf check_disjoint_pairs) (call-leaf check_qm_rounding) (call-leaf check_codecs)
  (call-leaf cpu_session)
  (call-leaf check_verbs) (call-leaf check_epilogues) (call-leaf check_token)
  (call-leaf pretrain_capacity)
  (call-leaf mock_dispatch)
  (call-leaf fuzz)
  (call-leaf moe_forward) (call-leaf moe_backward) (call-leaf awq_end_to_end)
  (call-leaf t_reset) (call-leaf t_s (bytes "W2G_UBSAN_HOST_OK\n")) (call-leaf t_out 1)
  (return 0))
