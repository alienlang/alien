;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_state.als -- State of the W2G host driver and its mock CUDA, cuBLAS and
;;; NCCL. The driver and the mocks are two modules, which both start with base.als and this part.

;; Logs of the mocks. A cleared byte count, a matrix product, a kernel launch, and the span list of one stage.
(struct-layout Clear (dst u64) (val u64) (n u64))
(struct-layout Gemm (bf16 i64) (opb i64) (opa i64) (n i64) (m i64) (k i64) (b u64) (a u64) (c u64))
(struct-layout Launch (fn u64) (gx i64) (gy i64) (bx i64) (word (array u64 10)) (int (array i64 14)))
(struct-layout Spans (count i64) (span (array u64 396))) ; 132 spans of source, destination and bytes

(struct-layout G
  (txt (array u8 8192)) (txt_n i64) (fill i64) (g_rng i64)
  ;; Dispatch buffers of the test that runs, each a block of its own: payload, error code and message, and the runtime state.
  (pay i64) (ec i64) (eb i64) (rs i64) (moe i64)
  ;; Addresses of static data of the runtime: its NCCL functions, those of its peer transfers, process group 0 and the armed fault.
  (nccl i64) (p2p i64) (group i64) (fault_at i64)
  ;; The simple mock: launches, the last one, the launch that fails (0 for none), the next fake address, and the scales that
  ;; were uploaded to two fake device addresses.
  (n_launch i64) (last_gx i64) (last_fn i64) (fail_at i64) (next_alloc i64)
  (sgu (array u8 2048)) (sdn (array u8 2048)) (n_sgu i64) (n_sdn i64)
  ;; The real-memory mock.
  (n_alloc i64) (allocs (array u64 512)) (n_clear i64) (clears (array u64 192)) (n_gemm i64) (gemm_fail i64)
  (gemms (array u64 576)) (n_log i64) (logs (array u64 3584)) (n_spans i64) (spans (array u64 6352))
  (real_moe i64) (real_awq i64)  ; addresses of the kernel tables, 0 while the real-memory mock is not in use
  (counts (array i32 16)) (rank_counts (array i32 32))
  (ep_mode i64)                  ; metadata of the other ranks: 0 normal, 1 empty, 2 another width on rank 2
  (n_preflight i64) (n_meta i64) (n_send i64) (n_recv i64) (n_dtod i64) (n_sync i64) (n_group i64) (sync_log i64)
  (sync_stream i64) (pf_ops (array i64 16)) (pf_seqs (array i64 16)) (perm (array u8 2048)) (n_perm i64) (event_id i64)
  ;; Safetensors file being described: next data offset, tensors, name pool and its length, shard memory.
  (st_off i64) (st_tensors i64) (st_names i64) (st_npos i64) (st_mem i64) (st_shards i64) (st_by i64) (st_state i64)
  ;; Values of the tests that later checks need.
  (h (array u64 16)) (s (array i64 48)))

(def- vec_get ((base i64) (i i64)) -> i64 (return (call-leaf gget (+ base (* i 8)))))
(def- vec_put ((base i64) (i i64) (v i64)) -> i64 (return (call-leaf gset (+ base (* i 8)) v)))
