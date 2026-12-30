;;; The public C11 runtime API as Typed Alien-S declarations, which the compiler turns into ampk.h and
;;; module.modulemap with --emit-header --emit-modulemap --module-name Ampk --emit-struct-defs
;;; --header-portable (build_public_abi.aln runs it). These declarations define nothing: the functions
;;; live in the runtime objects. alien_s_emit_header_slice_test.aln pins every public ampk_* and
;;; AMPK_* declaration, field type, function signature and macro, while mlm_abi_pins.aln checks ABI
;;; sizes, offsets and cross-target layouts with real compilers. Constants write their names as
;;; strings because their case matters.

(header-enum ("AMPK_OK" 0) ("AMPK_ERR_ARG" 1) ("AMPK_ERR_FORMAT" 2) ("AMPK_ERR_MEMORY" 3)
  ("AMPK_ERR_UNSUPPORTED" 4) ("AMPK_ERR_NONFINITE" 5) ("AMPK_ERR_RANGE" 6) ("AMPK_ERR_MAP" 7)
  ("AMPK_ERR_BACKEND" 8) ("AMPK_ERR_MASKED" 9))
(header-enum ("AMPK_WEIGHTS_COPY" 0) ("AMPK_WEIGHTS_MAP" 1))
(header-enum ("AMPK_BACKEND_AUTO" 0) ("AMPK_BACKEND_CPU" 1) ("AMPK_BACKEND_METAL_PREFERRED" 2)
  ("AMPK_BACKEND_METAL_REQUIRED" 3))
(header-enum ("AMPK_MTL_PROF_NONE" 0) ("AMPK_MTL_PROF_STRICT" 1) ("AMPK_MTL_PROF_FTZ_V1" 2))
(header-enum ("AMPK_METAL_POLICY_ANY" 0) ("AMPK_METAL_POLICY_STRICT_ONLY" 1))
(header-define "AMPK_TOK_PARSE_SPECIAL" u32 1)
(struct-layout ampk_err (code c-int) (message (ptr c-char)))
(struct-layout ampk_reader
  (read_at (c-fn ((ctx c-ptr) (off u64) (dst (ptr u8 mut)) (n usize) (out_n (ptr usize mut))) -> c-int))
  (read_seq (c-fn ((ctx c-ptr) (dst (ptr u8 mut)) (n usize) (out_n (ptr usize mut))) -> c-int))
  (size (c-fn ((ctx c-ptr) (out_size (ptr u64 mut))) -> c-int))
  (ctx c-ptr))
(struct-layout ampk_open_opts
  (weights u32) (max_ctx u32) (threads u32) (backend u32) (memory_ceiling u64) (margin_bytes u64)
  (disable_avail_check u32) (disable_thread_pinning u32) (max_input u32) (force_tier (ptr c-char))
  (metal_profile_policy u32))
(struct-layout ampk_budget_info
  (total_bytes u64) (owned_bytes u64) (measured_bytes u64) (cgroup_bytes u64) (margin_bytes u64)
  (slab_bytes u64) (worker_stack_bytes u64) (mapped_weights_bytes u64) (eff_ctx u32) (eff_threads u32)
  (wasm_initial_extent u64) (wasm_retained_bytes u64))
(header-define "AMPK_WASM_STAGE_BYTES" u32 8388608)
(header-define "AMPK_WASM_MAX_REQ_BYTES" u32 67108864)
(header-define "AMPK_WASM_MAX_READS" u32 128)
(header-enum ("AMPK_WASM_STAGE_STRUCT" 1) ("AMPK_WASM_STAGE_GAP" 2) ("AMPK_WASM_STAGE_OPTIONAL" 3)
  ("AMPK_WASM_STAGE_WEIGHTS" 4))
(struct-layout ampk_wasm_read_req (id u32) (stage u32) (offset u64) (length u64))
(struct-layout ampk_wasm_reads (count u32) (structural_count u32) (reqs (array ampk_wasm_read_req 128)))
(struct-layout ampk_sampling
  (temperature f64) (top_k i32) (top_p f64) (min_p f64) (repetition_penalty f64) (seed u64))
(opaque-struct ampk_model)
(header-decl ampk_open_path ((path (ptr c-char)) (o (ptr ampk_open_opts)) (out (ptr (ptr ampk_model mut) mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_open_fd ((fd c-int) (o (ptr ampk_open_opts)) (out (ptr (ptr ampk_model mut) mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_open_reader ((r (ptr ampk_reader)) (o (ptr ampk_open_opts)) (out (ptr (ptr ampk_model mut) mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_budget ((r (ptr ampk_reader)) (o (ptr ampk_open_opts)) (out (ptr ampk_budget_info mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_verify_hash ((r (ptr ampk_reader)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_close ((m (ptr ampk_model mut))) -> void)
(header-decl ampk_metal_active_profile ((m (ptr ampk_model))) -> u32)
(header-decl ampk_prefill ((m (ptr ampk_model mut)) (tokens (ptr i32)) (n i32) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_sample ((m (ptr ampk_model mut)) (s (ptr ampk_sampling)) (out_token (ptr i32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_append ((m (ptr ampk_model mut)) (token i32) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_decode ((m (ptr ampk_model mut)) (s (ptr ampk_sampling)) (out_token (ptr i32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_reset ((m (ptr ampk_model mut)) (keep_pos i32) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_logits ((m (ptr ampk_model)) (out_vocab (ptr i32 mut))) -> (ptr f32))
(header-decl ampk_tokenize ((m (ptr ampk_model mut)) (text (ptr u8)) (len usize) (flags u32) (out (ptr i32 mut)) (cap i32) (out_n (ptr i32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_token_bytes ((m (ptr ampk_model)) (token i32) (bytes (ptr (ptr u8) mut)) (len (ptr usize mut))) -> c-int)
(header-decl ampk_audio_encode ((m (ptr ampk_model mut)) (pcm_16k (ptr f32)) (n_samples i32) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_vad_step ((m (ptr ampk_model mut)) (pcm_512 (ptr f32)) (out_prob (ptr f32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_vad_reset ((m (ptr ampk_model mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_image_embed ((m (ptr ampk_model mut)) (rgb8 (ptr u8)) (len usize) (w i32) (h i32) (stride i32) (out_embedding (ptr (ptr f32) mut)) (out_dim (ptr i32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasm_open_begin ((prefix (ptr u8)) (prefix_len u32) (file_size u64) (o (ptr ampk_open_opts)) (out_reads (ptr ampk_wasm_reads mut)) (out_generation (ptr u32 mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasm_stage () -> (ptr u8 mut))
(header-decl ampk_wasm_image_ingress ((out_cap (ptr u32 mut))) -> (ptr u8 mut))
(header-decl ampk_wasm_open_write ((generation u32) (request u32) (offset u32) (len u32) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasm_open_finish ((generation u32) (final_length u64) (out (ptr (ptr ampk_model mut) mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasm_open_abort ((generation u32)) -> void)
(header-decl ampk_wasm_initial_extent () -> u64)
(header-decl ampk_wasm_retained_bytes () -> u64)
(header-decl ampk_wasm_ctl_buf ((out_cap (ptr u32 mut))) -> (ptr u8 mut))
(header-decl ampk_wasm_budget_prefix ((prefix (ptr u8)) (prefix_len u32) (file_size u64) (o (ptr ampk_open_opts)) (out (ptr ampk_budget_info mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasi_open_fd ((fd i32) (o (ptr ampk_open_opts)) (out (ptr (ptr ampk_model mut) mut)) (e (ptr ampk_err mut))) -> c-int)
(header-decl ampk_wasi_load_image_rgb8 ((fd i32) (m (ptr ampk_model mut)) (out_w (ptr i32 mut)) (out_h (ptr i32 mut)) (e (ptr ampk_err mut))) -> c-int)

;; A module needs one leaf before the compiler will build it. This private one only anchors the layouts
;; above, and nothing links the object that carries it.
(def- ampk_abi_layout_bytes () -> i64 (return (sizeof ampk_wasm_reads)))
