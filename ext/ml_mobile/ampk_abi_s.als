;;; ext/ml_mobile/ampk_abi_s.als -- The AMPK kernel tier and internal runtime records, in Typed Alien-S.
;;;
;;; This file is the only spelling of the runtime records. The ABI checks, the Studio layout check, the typed
;;; and pool C probes, the Metal bridge and the native bounds caller all get them from
;;; build/alien --emit-header --emit-struct-defs, because the runtime keeps no private C header any longer.
;;; mlm_abi_pins.aln holds the numbers: its ampk.h probes judge every shared layout row against this file beside
;;; the public header under each compiler, its kernels probes judge the tier and the CPU features where
;;; the remaining C tiers declare them, and the abi jobs read this file's header on its own on each target. A
;;; layout can't move on either side without failing the shared numbers.
;;;
;;; A few ampk_kernels.h spellings have no Typed Alien-S form. These records match that header in layout and
;;; calling convention, not in every C type, so the pins state each side's exact spelling where they differ. A
;;; batched kernel takes its activation array as (ptr ampk_activation) rather than a double pointer, the tier
;;; name is a const uint8_t * where C has a const char *, and the feature words are uint32_t where C says
;;; unsigned int. The runtime records answer to their own definitions alone: the Metal strings are int8_t[32],
;;; idx, has_nots, valid and the callbacks say int32_t or 32-bit results, and record_sp carries its address as
;;; a usize, which the compiler writes as size_t. The pins require size_t and uintptr_t to share a size and an
;;; alignment, since callers still pass an address there. Enum constants, macros and the prototypes of
;;; functions that other units define aren't records; the public ones stay in ampk.h, the tier ones in
;;; ampk_kernels.h, and the internal definitions carry their own compiler-written declarations.
;;; The quantized blocks below are records, so their sizes don't need a C macro either, and
;;; the abi suite builds known-answer blocks from these records and executes the shipping kernels over them.

;; Activation blocks of 32 and 256 values. A8_32 puts a binary16 scale and one sum before its bytes, while
;; A8_256 puts a binary32 scale and eight sums before its own, so the payloads start at 4 and 20.
(struct-layout ampk_a8_32_block (header (array u8 4)) (quants (array u8 32)))
(struct-layout ampk_a8_256_block (header (array u8 20)) (quants (array u8 256)))

;; Weight blocks of 32 values, each a binary16 scale before 32 signed bytes or 32 stored nibbles.
(struct-layout ampk_q4_0_block (header (array u8 2)) (quants (array u8 16)))
(struct-layout ampk_q8_0_block (header (array u8 2)) (quants (array u8 32)))

;; Weight blocks of 256 values, with the header and quant split that grouped kernels stride by. Q4_K puts its
;; header first, while Q6_K puts its quants first.
(struct-layout ampk_q4_k_block (header (array u8 16)) (quants (array u8 128)))
(struct-layout ampk_q6_k_block (quants (array u8 192)) (header (array u8 18)))

;; Saved floating-point environment, the control and status words of the contract bracket.
(struct-layout ampk_fenv_saved (control u64) (status u64))

;; One entry of the activation pointer array passed to batched kernels.
(struct-layout ampk_activation (address (ptr u8)))

;; A tier's name and its 21 kernel slots in table order (null when unsupported by a tier).
(struct-layout ampk_tier
  (name (ptr u8))
  (quant_a8_32 (c-fn ((x (ptr f32)) (k usize) (out (ptr u8 mut))) -> usize))
  (quant_a8_256 (c-fn ((x (ptr f32)) (k usize) (out (ptr u8 mut))) -> usize))
  (dot_q8_0 (c-fn ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q8_0_4r (c-fn ((w (ptr u8)) (rs usize) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> void))
  (dot_q4_0 (c-fn ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q8_0_l1 (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> usize))
  (dot_q8_0_l1_mt (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr ampk_activation)) (m usize) (nb usize)
                         (out (ptr f32 mut))) -> usize))
  (dot_q4_0_l1 (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr u8)) (nb usize) (out (ptr f32 mut))) -> usize))
  (dot_q4_0_l1_mt (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr ampk_activation)) (m usize) (nb usize)
                         (out (ptr f32 mut))) -> usize))
  (dot_q8_0_l2 (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr ampk_activation)) (m usize) (nb usize)
                      (out (ptr f32 mut))) -> usize))
  (dot_q8_0_l2_rg (c-fn ((wq (ptr u8)) (ws (ptr u8)) (qrg usize) (srg usize) (n_rg usize) (a (ptr ampk_activation))
                         (m usize) (nb usize) (out (ptr f32 mut))) -> void))
  (dot_q4_0_l2 (c-fn ((wq (ptr u8)) (ws (ptr u8)) (a (ptr ampk_activation)) (m usize) (nb usize)
                      (out (ptr f32 mut))) -> usize))
  (dot_q4_k (c-fn ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q4_k_l3 (c-fn ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q4_k_mt (c-fn ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr ampk_activation)) (m usize)
                      (nb usize) (out (ptr f32 mut))) -> usize))
  (dot_q6_k (c-fn ((w (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q6_k_l3 (c-fn ((wq (ptr u8)) (wh (ptr u8)) (a (ptr u8)) (nb usize)) -> f32))
  (dot_q6_k_mt (c-fn ((hdr (ptr u8)) (hs usize) (qs (ptr u8)) (qst usize) (a (ptr ampk_activation)) (m usize)
                      (nb usize) (out (ptr f32 mut))) -> usize))
  (dot_q4_k_4r (c-fn ((hdr (ptr u8)) (hs usize) (hrs usize) (qs (ptr u8)) (qst usize) (qrs usize) (n_rg usize)
                      (a (ptr ampk_activation)) (m usize) (nb usize) (out (ptr f32 mut))) -> void))
  (dot_q6_k_4r (c-fn ((hdr (ptr u8)) (hs usize) (hrs usize) (qs (ptr u8)) (qst usize) (qrs usize) (n_rg usize)
                      (a (ptr ampk_activation)) (m usize) (nb usize) (out (ptr f32 mut))) -> void))
  (dot_f32 (c-fn ((x (ptr f32)) (y (ptr f32)) (n usize)) -> f32)))

;; The two AArch64 hardware feature flags checked by tier dispatch.
(struct-layout ampk_cpu_features (dotprod u32) (i8mm u32))

;; Section directory entry for one package section.
(struct-layout ampk_section
  (kind u32)
  (flags u32)
  (offset u64)
  (size u64)
  (align u32))

;; Validated AMPK prefix metadata and section index table.
(struct-layout ampk_prefix_info
  (file_size u64)
  (count u32)
  (sec (array ampk_section 16))
  (idx (array i32 7))
  (unknown_optional u64)
  (meta (ptr u8)))

;; Diagnostic record emitted by prefix, tensor, and plan validators.
(struct-layout ampk_diag
  (check u32)
  (where u64))

;; Six-region slab layout and section offsets computed during model open.
(struct-layout ampk_layout
  (r0_off u64) (r0_size u64) (r0_gpu_off u64)
  (r1_off u64) (r1_size u64) (r2_off u64) (r2_size u64)
  (r3_off u64) (r3_size u64) (r4_off u64) (r4_size u64)
  (r5_off u64) (r5_size u64) (slab_size u64)
  (per_thread_scratch u64) (kv_row_bytes u64) (kv_head_stride u64)
  (kv_side_stride u64) (kv_layer_stride u64)
  (plan_work_off u64) (plan_work_size u64)
  (rank_bmp_off u64) (rank_bmp_size u64)
  (trie_off u64) (trie_size u64)
  (vocab_idx_off u64) (vocab_idx_size u64)
  (meta_off u64) (tensors_off u64) (plan_off u64) (memplan_off u64)
  (tok_off u64) (wasm_ingress_off u64) (wasm_ingress_size u64)
  (vis_ws_off u64) (vis_ws_size u64)
  (eff_ctx u32) (eff_threads u32))

;; Validated tokenizer metadata shared with the Typed Alien-S tokenizer leaves.
(struct-layout ampk_tok_info
  (sec (ptr u8)) (sec_size u64)
  (family u32) (vocab u32) (merges u32) (ranges u32)
  (blob_bytes u32) (specials u32) (special_bytes u32)
  (tok_tab_off u64) (merge_off u64) (range_off u64) (blob_off u64)
  (trie (ptr u8)) (trie_nodes u32) (has_user_defined u32)
  (vocab_idx (ptr u32)) (vocab_idx_len u32)
  (byte_tok (array i32 256)))

;; Parsed Whisper special-token inventory and suppression tables.
(struct-layout ampk_whisper_meta
  (valid u32) (vocab u32) (multilingual u32) (eot u32) (sot u32)
  (prev u32) (nots u32) (blank u32) (first_ts u32)
  (transcribe u32) (translate u32) (has_solm u32) (solm u32)
  (suppress_blank u32) (suppress_nst u32) (max_init_ts_ticks u32)
  (lang_count u32) (suppress_count u32)
  (langs (array u32 128))
  (suppress (array u32 128)))

;; Metal open diagnostics and device qualification summary.
(struct-layout ampk_metal_open_stats
  (active u32) (profile u32) (fallback_reason u32) (object_created u32)
  (residual_bytes u64) (step_metal_bytes u64)
  (gpu_family (array i8 32))
  (os_build (array i8 32))
  (allowance_bytes u64))

;; Whisper prompt grammar incremental parser state.
(struct-layout ampk_wpg_cache
  (len u32) (st u32) (hdr_len u32) (last_ts u32)
  (has_nots i32) (valid i32))

;; Decoded plan operator record passed to text and encoder dispatchers.
(struct-layout ampk_op_rec
  (op u32) (fl u32) (n_ops u32)
  (v (array u32 6))
  (i (array u32 6))
  (f0 f32))

;; Core runtime model state shared across the Typed Alien-S leaves and their probes.
(struct-layout ampk_model
  (state u32) (committed_pos u32) (eff_ctx u32) (eff_threads u32)
  (weights_mode u32) (ledger_slot u32) (has_tok u32) (max_stack_used u32)
  (slab_base (ptr u8 mut)) (slab_size u64)
  (weights_base (ptr u8)) (weights_size u64)
  (weights_map_base c-ptr) (weights_map_size u64)
  (owned_bytes u64) (budget_b u64) (budget_b_cg u64)
  (pi ampk_prefix_info) (lay ampk_layout) (tok ampk_tok_info)
  (meta_sec (ptr u8)) (tensors_sec (ptr u8)) (plan_sec (ptr u8)) (memplan_sec (ptr u8))
  (r2_static (ptr u8 mut)) (r3_kv (ptr u8 mut)) (r4_scratch (ptr u8 mut)) (r0_bounce (ptr u8 mut))
  (role_ptr (array (ptr u8 mut) 14))
  (role_size (array u64 14))
  (tier (ptr ampk_tier))
  (pool c-ptr)
  (par_run (c-fn ((pool c-ptr) (total_items u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx c-ptr)) -> i32))
  (par_run_dyn (c-fn ((pool c-ptr) (total_items u32) (fn (c-fn ((ctx c-ptr) (tid u32) (begin u32) (end u32)) -> i32)) (ctx c-ptr)) -> i32))
  (record_sp (c-fn (c-ptr u32 usize) -> void))
  (step_first_op u32) (step_op_count u32)
  (audio_first_op u32) (audio_op_count u32)
  (vad_first_op u32) (vad_op_count u32)
  (image_first_op u32) (image_op_count u32)
  (enc_state u32)
  (wm ampk_whisper_meta)
  (wpg ampk_wpg_cache)
  (wpg_tent ampk_wpg_cache)
  (wasm_ingress_ptr (ptr u8 mut)) (wasm_ingress_cap u32) (wasm_max_input u32) (wasm_ingress_valid u32)
  (ffi_tok_count i32) (ffi_emb_dim i32)
  (metal_ctx c-ptr) (metal_active u32) (metal_obj_created u32)
  (metal_stats ampk_metal_open_stats)
  (metal_exec_step (c-fn ((ptr ampk_model mut) u32 u32 i32) -> i32))
  (metal_sample_argmax (c-fn ((ptr ampk_model mut) (ptr i32 mut)) -> i32)))

;; Streaming XXH64 state of ampk_xxh64_e11_s.als: four lanes, the total length, the pending count and its bytes.
(struct-layout ampk_xxh64_state
  (v (array u64 4))
  (total u64)
  (memsize u32)
  (mem (array u8 32)))

;; The compiler needs a leaf before it will write a header, and callers can use this to name the records above.
(def ampk_abi_version () -> i64 (return 1))
