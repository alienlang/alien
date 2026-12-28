;;; tests/ml/llm/serve_abi_driver/guarded.als -- Calls of the engine with a foreign CUDA context current.
;;;
;;; ctx.NAME calls NAME and checks that the caller's context comes back unchanged. The C ABI promises that on every path,
;;; including the failing ones.

(def- ctx.compile_lit ((schema (slice u8)) (h i64)) -> i64
  (return (call-leaf restored (bytes "compile_lit") (call-leaf foreign) (call-leaf compile_lit schema h))))
(def- ctx.engine_clear_seq_slot ((eng c-ptr) (seq_slot i64)) -> i64
  (return (call-leaf restored (bytes "as_engine_clear_seq_slot") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_clear_seq_slot eng seq_slot)))))
(def- ctx.engine_copy_logits_fp32 ((eng c-ptr) (logit_row i64) (dst_host_fp32 c-ptr) (vocab_size i64)) -> i64
  (return (call-leaf restored (bytes "as_engine_copy_logits_fp32") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_copy_logits_fp32 eng logit_row dst_host_fp32 vocab_size)))))
(def- ctx.engine_create_ex ((model_dir c-ptr) (gpu_mem_util f32) (max_kv_blocks i64) (enable_graphs i64) (tp_cfg c-ptr) (out_info c-ptr) (out_tp_info c-ptr)) -> c-ptr
  (return (call-leaf restored (bytes "as_engine_create_ex") (call-leaf foreign)
              (call-leaf as_engine_create_ex model_dir gpu_mem_util max_kv_blocks enable_graphs tp_cfg out_info
                  out_tp_info))))
(def- ctx.engine_get_tp_info ((eng c-ptr) (out_tp_info c-ptr)) -> i64
  (return (call-leaf restored (bytes "as_engine_get_tp_info") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_get_tp_info eng out_tp_info)))))
(def- ctx.engine_launch_step ((eng c-ptr) (slot i64)) -> i64
  (return (call-leaf restored (bytes "as_engine_launch_step") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_launch_step eng slot)))))
(def- ctx.engine_poll_step ((eng c-ptr) (slot i64)) -> i64
  (return (call-leaf restored (bytes "as_engine_poll_step") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_poll_step eng slot)))))
(def- ctx.engine_test_sample_rows ((logits_bf16_bits c-ptr) (num_rows i64) (vocab_size i64) (sample_temp c-ptr) (sample_top_p c-ptr) (sample_top_k c-ptr) (sample_seed c-ptr) (sample_abs_pos c-ptr) (out_sampled_tokens c-ptr)) -> i64
  (return (call-leaf restored (bytes "as_engine_test_sample_rows") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_test_sample_rows logits_bf16_bits num_rows vocab_size
                                 sample_temp sample_top_p sample_top_k sample_seed sample_abs_pos
                                 out_sampled_tokens)))))
(def- ctx.engine_verify_awq_dequant ((eng c-ptr) (layer_idx i64) (ref_fp32_q_weight c-ptr) (rows i64) (cols i64)) -> f32
  (return (call-leaf restored_f32 (bytes "as_engine_verify_awq_dequant") (call-leaf foreign)
              (call-leaf as_engine_verify_awq_dequant eng layer_idx ref_fp32_q_weight rows cols))))
(def- ctx.engine_verify_awq_gemm ((eng c-ptr) (layer_idx i64) (proj_id i64) (m i64) (x_fp32 c-ptr) (y_out c-ptr)) -> i64
  (return (call-leaf restored (bytes "as_engine_verify_awq_gemm") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_verify_awq_gemm eng layer_idx proj_id m x_fp32 y_out)))))
(def- ctx.engine_verify_awq_proj ((eng c-ptr) (layer_idx i64) (proj_id i64) (ref_fp32 c-ptr) (rows i64) (cols i64)) -> f32
  (return (call-leaf restored_f32 (bytes "as_engine_verify_awq_proj") (call-leaf foreign)
              (call-leaf as_engine_verify_awq_proj eng layer_idx proj_id ref_fp32 rows cols))))
(def- ctx.engine_verify_fused_epilogues () -> i64
  (return (call-leaf restored (bytes "as_engine_verify_fused_epilogues") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_verify_fused_epilogues)))))
(def- ctx.engine_verify_tp_parity ((eng c-ptr) (num_hidden_rows i64) (num_logits_rows i64) (out_mismatch_bits c-ptr) (out_nonfinite_count c-ptr)) -> i64
  (return (call-leaf restored (bytes "as_engine_verify_tp_parity") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_verify_tp_parity eng num_hidden_rows num_logits_rows
                                 out_mismatch_bits out_nonfinite_count)))))
(def- ctx.engine_wait_step ((eng c-ptr) (slot i64)) -> i64
  (return (call-leaf restored (bytes "as_engine_wait_step") (call-leaf foreign)
              (call-leaf int (call-leaf as_engine_wait_step eng slot)))))
(def- ctx.ffi_clear_seq_slot ((handle i64) (seq_slot i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_clear_seq_slot") (call-leaf foreign)
              (call-leaf as_ffi_clear_seq_slot handle seq_slot))))
(def- ctx.ffi_create ((model_dir c-ptr) (mem_util_milli i64) (max_kv_blocks i64) (enable_graphs i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_create") (call-leaf foreign)
              (call-leaf as_ffi_create model_dir mem_util_milli max_kv_blocks enable_graphs))))
(def- ctx.ffi_fsm_release ((handle i64) (schema_id i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_fsm_release") (call-leaf foreign)
              (call-leaf as_ffi_fsm_release handle schema_id))))
(def- ctx.ffi_launch ((handle i64) (slot i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_launch") (call-leaf foreign)
              (call-leaf as_ffi_launch handle slot))))
(def- ctx.ffi_wait ((handle i64) (slot i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_wait") (call-leaf foreign) (call-leaf as_ffi_wait handle slot))))
