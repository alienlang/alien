;;; C ABI records of the engine, for the Typed Alien-S files that reach them by offset. compile_layout.aln puts this file
;;; before one of those. Keep field names and order as in am_runtime.h and the headers it includes.
;;; test_layout_offsets.aln checks the full field inventory, field offsets and field sizes on each supported ABI, against C
;;; or, for a record that C does not declare, against fixed numbers. C bool is u8, the busy atomic has u32 layout (not atomic
;;; access), and the forward AmApp pointer in AmExecCtx is opaque to Alien-S.
;;; A C field named _pad or _pad1 is abi_pad or abi_pad1 here, because an emitted header may not contain its macro name.

(struct-layout AmObjHdr (kind_tag u8) (arena_id u8) (flags u16) (payload_len u32))

(struct-layout AmPairObj (hdr AmObjHdr) (car u64) (cdr u64))

(struct-layout AmArena (base (ptr u8 mut)) (cap usize) (used usize) (arena_id u8))

(struct-layout AmExecCtx (app c-ptr) (arena (ptr AmArena mut)) (spaces (array (ptr AmArena) 8)) (nspaces u32)
  (depth u32) (fuel i64) (work i64) (cap_mask u32) (trap i32) (code_slot c-ptr))

(struct-layout AmAotVTable (abi_version u32) (cap_mask u32) (schema_hash u64) (schema_desc (ptr u8))
  (schema_desc_len u32) (abi_pad u32) (fn_init (c-fn ((ctx (ptr AmExecCtx mut)) (out_state (ptr u64 mut))) -> i32))
  (fn_update (c-fn ((ctx (ptr AmExecCtx mut)) (state u64) (ev u64) (out_pair (ptr u64 mut))) -> i32))
  (fn_view (c-fn ((ctx (ptr AmExecCtx mut)) (state u64) (out_vnode (ptr u64 mut))) -> i32))
  (fn_render_row (c-fn ((ctx (ptr AmExecCtx mut)) (state u64) (list_id i64) (row_idx i64) (out_vnode (ptr u64 mut))) -> i32))
  (fn_migrate (c-fn ((ctx (ptr AmExecCtx mut)) (old_amst u64) (old_schema_hex u64) (out_state (ptr u64 mut))) -> i32)))

(struct-layout AmEvHdr (flags u16) (view_epoch u32) (last_applied_frame_seq u32) (event_count u32))

(struct-layout AmEvRec (kind u8) (str_len u16) (target_node_id u32) (handler_id u32) (timestamp_ms u32) (arg0 i64)
  (arg1 i32) (arg2 i32) (arg3 i32) (arg4 i32) (arg1_u u32) (arg3_u u32) (arg4_u u32) (aux_seq u32) (str (ptr u8)))

(struct-layout AmAsyncReceipt (kind u8) (abi_pad (array u8 3)) (id u32))

(struct-layout AmTextRevReceipt (field_id u32) (rev u32))

(struct-layout AmScrollAckReceipt (list_id u32) (origin_scroll_gen u32) (sample_seq u32))

;; An entry of the open-addressed indexes in am_ios_leaf_s.aln: key 0 is empty, value 0 is missing. No C header declares it.
(struct-layout AmIosIndexEntry (key u32) (value u32))

(struct-layout AmPatchEnvelope (pending_token u64) (code_epoch u32) (measure_env_gen u32) (patch_bytes (ptr u8))
  (patch_len u32) (consumed_count u32) (consumed_async (ptr AmAsyncReceipt)) (committed_text_rev_count u32)
  (committed_text_revs (ptr AmTextRevReceipt)) (committed_scroll_ack_count u32)
  (committed_scroll_acks (ptr AmScrollAckReceipt)))

(struct-layout AmMeasureEnvelope (pending_token u64) (measure_env_gen u32) (round u16) (abi_pad u16)
  (ammq_bytes (ptr u8)) (ammq_len u32))

(struct-layout AmSlabConfig (frame_arena_bytes u32) (state_nursery_bytes u32) (old_gen_bytes u32)
  (layout_scratch_bytes u32) (patch_buf_bytes u32) (effect_buf_bytes u32) (tree_snapshot_bytes u32)
  (mmq_buf_bytes u32) (mcache_slots u32) (mcache_max_entries u32) (mcache_pool_bytes u32) (reload_amst_bytes u32)
  (bc_max_bytes u32) (bc_max_consts u32) (bc_max_strs u32) (code_str_arena_bytes u32) (bc_verify_scratch_bytes u32))

(struct-layout AmMEntry (hash u64) (str_off u32) (str_len u16) (font_id u16) (font_weight u16) (max_lines u16)
  (font_size_q4 i32) (max_w_q4 i32) (w_q4 i32) (h_q4 i32) (used u32))

(struct-layout AmMReq (req_id u32) (font_id u16) (font_weight u16) (font_size_q4 i32) (max_w_q4 i32) (max_lines u16)
  (text_len u16) (text_off u32) (hash u64) (answered u32))

(struct-layout AmAsyncSlot (kind u8) (abi_pad (array u8 3)) (id u32))

(struct-layout AmViewport (w i32) (h i32) (safe_top i32) (safe_bot i32) (scale i32) (safe_left i32) (safe_right i32)
  (keyboard_bot i32))

(struct-layout AmStagedScroll (list_id u32) (scroll_y i64) (velocity i32) (sample_seq u32) (origin_gen u32))

(struct-layout AmStagedSv (old_node_id u32) (scroll_y i64))

(struct-layout AmStagedEdit (field_id u32) (old_node_id u32) (rev u32) (text u64))

(struct-layout AmTNode (key i64) (node_id u32) (parent u32) (first_child u32) (child_count u32) (extra_off u32)
  (prop_count u16) (bind_count u16) (kind u8) (flags u8) (depth u16) (field_id u32) (list_id u32) (x i32) (y i32)
  (w i32) (h i32) (text_rev u32) (last_host_rev u32) (total_items u32) (item_h i32) (base_ov u16) (max_ov u16)
  (first_idx u32) (end_idx u32) (scroll_gen u32) (last_sample_seq u32) (jump_seq u32) (velocity i32) (eff_scroll i64)
  (max_scroll i64) (content_h i64) (req_jump_target i64) (req_jump_seq u32) (match u32))

(struct-layout AmEfWriter (buf (ptr u8 mut)) (cap u32) (len u32) (count u32))

(struct-layout AmPw (buf (ptr u8 mut)) (cap u32) (len u32) (ops u32) (count_only u8) (overflow u8))

(struct-layout AmBcHeader (magic u32) (version u16) (flags u16) (total_bytes u32) (cap_mask u32) (schema_hash u64)
  (const_count u32) (str_count u32) (fn_count u16) (entry_init u16) (entry_update u16) (entry_view u16)
  (entry_migrate u16) (entry_render_row u16) (code_words u32))

(struct-layout AmCodeSlot (loaded u8) (is_aot u8) (aot_has_render_row u8) (aot (ptr AmAotVTable)) (cap_mask u32)
  (schema_hash u64) (desc (ptr u8)) (desc_len u32) (bc (ptr u8 mut)) (bc_len u32) (hdr AmBcHeader)
  (fn_table (ptr u8)) (code (ptr u8)) (consts (ptr u64 mut)) (strs (ptr u64 mut)) (str_arena AmArena))

(struct-layout AmTurn (kind u32) (token u64) (is_full_reset u8) (want_full_reset u8) (state_changed u8)
  (compacted u8) (tree_changed u8) (has_old_tree u8) (staged_view_epoch u32) (staged_frame_seq u32)
  (staged_code_epoch u32) (staged_code_slot u32) (measure_env_gen u32) (vp AmViewport) (staged_state u64)
  (view_root u64) (frame_mark usize) (fuel_mark i64) (work_mark i64) (old_watermark usize)
  (staged_next_effect_id u32) (pending_async_count u32) (pending_async (array AmAsyncSlot 256)) (consumed_count u32)
  (text_rev_count u32) (scroll_ack_count u32) (staged_scroll_count u32) (staged_sv_count u32) (staged_edit_count u32)
  (effect_count u32) (measure_round u32) (measure_misses u32) (next_req_id u32) (mismatch_epoch u32)
  (mismatch_seq u32) (record_mismatch u8) (is_reload u8) (mcache_evicted u8) (fast_scroll_state u8) (ef AmEfWriter))

(struct-layout AmAppStats (state_bytes_copied u32) (tree_bytes_copied u32) (frame_arena_peak u32)
  (last_patch_bytes u32) (last_patch_ops u32) (old_gen_used u32) (measure_cache_hits u32) (measure_cache_misses u32))

(struct-layout AmApp (magic u32) (host_policy_mask u32) (owner_tid usize) (busy u32) (owns_slab u8)
  (slab (ptr u8 mut)) (slab_free (c-fn ((p c-ptr)) -> void)) (gc_runs u32) (gc_compactions u32) (cfg AmSlabConfig)
  (mcache_mask u32) (slab_bytes usize) (frame AmArena) (nursery (array AmArena 2)) (old_gen (array AmArena 2))
  (scratch AmArena) (patch_buf (ptr u8 mut)) (effect_buf (ptr u8 mut)) (tree_buf (array (ptr u8 mut) 2))
  (mmq_buf (ptr u8 mut)) (fwd_frame (ptr u32 mut)) (fwd_nursery (ptr u32 mut)) (fwd_old (ptr u32 mut))
  (fwd_code (array (ptr u32 mut) 2)) (verify_scratch (ptr u8 mut)) (reload_buf (ptr u8 mut))
  (mcache (ptr AmMEntry mut)) (mcache_pool (ptr u8 mut)) (mcache_pool_used u32) (mcache_count u32)
  (mcache_env_gen u32) (mcache_seed u32)
  (mreqs (array AmMReq 512)) (mreq_count u32) (mmq_len u32) (vm_regs (ptr u64 mut))
  (vm_state (array i64 514)) (ev_recs (array AmEvRec 1024)) (consumed (array AmAsyncReceipt 1024))
  (text_revs (array AmTextRevReceipt 1024)) (scroll_acks (array AmScrollAckReceipt 1024))
  (staged_scroll (array AmStagedScroll 1024)) (staged_sv (array AmStagedSv 1024))
  (staged_edit (array AmStagedEdit 1024)) (code (array AmCodeSlot 2)) (code_active u32) (state_active u32)
  (old_active u32) (tree_active u32) (has_tree u8) (force_full_reset u8) (unacked_effects u8) (profile u8)
  (committed_view_epoch u32) (next_view_epoch u32) (committed_code_epoch u32) (committed_frame_seq u32)
  (committed_measure_env_gen u32) (committed_vp AmViewport) (committed_state u64) (next_effect_id u32)
  (pending_async_count u32) (pending_async (array AmAsyncSlot 256)) (last_mismatch_epoch u32) (last_mismatch_seq u32)
  (has_mismatch u8) (effect_len u32) (staged_effect_len u32) (next_token u64) (turn_state u32) (turn AmTurn)
  (ctx AmExecCtx) (stats AmAppStats))

(struct-layout AmDevTape (ckpt_amst (array u8 65536)) (ckpt_len u32) (ckpt_schema_hash u64)
  (ckpt_desc (array u8 65536)) (ckpt_desc_len u32) (has_ckpt u8) (ev_buf (array u8 65536)) (ev_off (array u32 64))
  (ev_len (array u32 64)) (turn_count u32) (ev_used u32))

(struct-layout AmLiveReloadReport (mode u32) (fields_preserved u32) (fields_defaulted u32) (was_full_reset u32))

(struct-layout AmTapeReplayReport (turns_replayed u32) (failed_turn_idx i32) (reload AmLiveReloadReport))

(struct-layout AmReloadAuth (key (array u8 32)) (nonce_h (array u8 16)) (last_reload_seq u64) (challenge_open u8))

(struct-layout AmAmbpStreamReader (dst (ptr u8 mut)) (dst_cap u32) (dst_used u32) (view_epoch u32) (frame_seq u32)
  (total_ops u32) (expected_idx u16) (total_chunks u16) (started u8) (complete u8) (aborted u8) (full_reset u8))

(struct-layout AmAmbsHostGate (reader AmAmbpStreamReader) (dst (ptr u8 mut)) (dst_cap u32) (applied_epoch u32)
  (applied_seq u32) (inflight_epoch u32) (inflight_seq u32) (has_applied u8) (has_inflight u8) (chunk0_full_reset u8)
  (abi_pad u8))

(struct-layout AmVarList (heights (ptr i32 mut)) (bit (ptr i64 mut)) (cap u32) (count u32))

(struct-layout AmVarListWindow (first_idx u32) (end_idx u32) (window_origin_y_q4 i64) (content_h_q4 i64)
  (max_scroll_q4 i64) (clamped_scroll_q4 i64))

;; Output of a checked native-service request in the iOS test ABI, which calls the shipped parser. No C header declares it.
(struct-layout AmNativeServiceArgs (has_title u8) (has_text u8) (has_url u8)
  (title (array u8 124)) (title_len usize) (text (array u8 7808)) (text_len usize)
  (url (array u8 2056)) (url_len usize))

;; The compiler has no array-of-arrays field type. C's 64 rows of 14 u64s are contiguous.
(struct-layout AmAnimEngine (active_mask u64) (total_ticks u64) (next_gen u32) (active_count u32)
  (slots (array u64 896)))

(struct-layout AmAnimOut (node_id u32) (prop_kind u8) (value_format u8) (settled u8) (slot_index u8) (value i32))

(struct-layout AmSpringConfig (stiffness f64) (damping f64) (mass f64) (pos_eps f64) (vel_eps f64))

;; This pair is the native handle. The Wasm public ABI passes a single i64 instead.
(struct-layout AmAnimHandle (slot u16) (generation u16))

(struct-layout AmDecayConfig (decel_per_ms f64) (vel_eps f64) (min_bound f64) (max_bound f64)
  (rubber_dim f64) (rubber_coeff f64) (has_bounds u8) (bounce_back u8))

(struct-layout AmHeroRect (x f32) (y f32) (w f32) (h f32) (radius f32) (opacity f32))

(struct-layout AmIosPresentation (screen_id u32) (root_node_id u32) (pres_kind u8) (title_utf8 (ptr u8)) (title_len u16))

(struct-layout AmIosListWindow (list_id u32) (total_items u32) (first_idx u32) (end_idx u32) (item_h_q4 i32)
  (content_h_q4 i64) (logical_base_y_q4 i64) (window_origin_y_q4 i64) (restore_scroll_y_q4 i64)
  (scroll_gen u32) (jump_seq u32) (bind_incarnation u64))

;; Callback kind is the four-byte view enum; restore is a C bool in the byte slot.
(struct-layout AMUIKitOps
  (reset_all (c-fn ((ctx c-ptr)) -> i32))
  (create_view (c-fn ((ctx c-ptr) (id u32) (kind u32)) -> i32))
  (destroy_view (c-fn ((ctx c-ptr) (id u32)) -> i32))
  (set_root (c-fn ((ctx c-ptr) (id u32)) -> i32))
  (insert_child (c-fn ((ctx c-ptr) (parent u32) (child u32) (index u32)) -> i32))
  (remove_child (c-fn ((ctx c-ptr) (parent u32) (child u32)) -> i32))
  (move_child (c-fn ((ctx c-ptr) (parent u32) (child u32) (index u32)) -> i32))
  (set_frame (c-fn ((ctx c-ptr) (id u32) (x i32) (y i32) (w i32) (h i32)) -> i32))
  (set_prop_i32 (c-fn ((ctx c-ptr) (id u32) (prop u16) (value i32)) -> i32))
  (set_prop_str (c-fn ((ctx c-ptr) (id u32) (prop u16) (text (ptr u8)) (length u16)) -> i32))
  (unset_prop (c-fn ((ctx c-ptr) (id u32) (prop u16)) -> i32))
  (bind_tap (c-fn ((ctx c-ptr) (id u32) (handler u32) (epoch u32)) -> i32))
  (measure_text (c-fn ((ctx c-ptr) (font u16) (weight u16) (size i32) (max_w i32) (lines u16)
                       (text (ptr u8)) (length u16) (out_w (ptr i32 mut)) (out_h (ptr i32 mut))) -> i32))
  (bind_event (c-fn ((ctx c-ptr) (id u32) (event u8) (handler u32) (epoch u32) (incarnation u64) (scroll u32)
                     (jump u32)) -> i32))
  (present_stack (c-fn ((ctx c-ptr) (entries (ptr AmIosPresentation)) (depth u8) (epoch u32)) -> i32))
  (list_window (c-fn ((ctx c-ptr) (id u32) (window (ptr AmIosListWindow))) -> i32))
  (scroll_to (c-fn ((ctx c-ptr) (id u32) (target i64) (jump u32) (incarnation u64) (restore u8)) -> i32)))

(struct-layout AmPrimSection (id i64) (top i64) (height i64))

(struct-layout AmPrimPinned (id i64) (y i64))

;; Trees, layout input, view nodes and the private NodeIdx of the runtime.
(struct-layout AmWave3EnvBlock (safe_left i32) (safe_right i32) (keyboard_bot i32) (reserved u32))

(struct-layout AmTreeHdr (magic u32) (node_count u32) (next_node_id u32) (main_root u32)
  (present_count u32) (present_off u32) (back_bytes u32) (cap u32) (measure_env_gen u32)
  (vp_w i32) (vp_h i32) (vp_safe_top i32) (vp_safe_bot i32) (display_scale i32) (env_off u32)
  (abi_pad u32))

(struct-layout AmTProp (prop_id u16) (is_str u8) (abi_pad u8) (i32 i32) (str_off u32) (str_len u32))

(struct-layout AmTBind (ev_kind u8) (abi_pad (array u8 3)) (handler_id u32))

(struct-layout AmTPresent (screen_id u32) (root u32) (pres_kind u8) (abi_pad u8) (title_len u16)
  (title_off u32))

(struct-layout AmMKey (font_id u16) (font_weight u16) (max_lines u16) (font_size_q4 i32)
  (max_w_q4 i32) (text (ptr u8)) (text_len u16))

(struct-layout AmBcView (hdr AmBcHeader) (consts (ptr u8)) (str_pool_bytes u32)
  (str_entries (ptr u8)) (str_bytes (ptr u8)) (fn_table (ptr u8)) (code (ptr u8)) (desc (ptr u8))
  (desc_len u32))

(struct-layout AmFlexItem (base i64) (min i64) (max i64) (grow i32) (shrink i32))

(struct-layout AmLazyIn (total u32) (item_h i32) (viewport_h i32) (display_scale i32)
  (base_ov u16) (max_ov u16) (velocity i32) (committed_eff i64) (committed_max_scroll i64)
  (committed_jump_seq u32) (req_jump_seq u32) (req_jump_target i64))

(struct-layout AmLazyOut (max_scroll i64) (clamped_scroll i64) (staged_jump_seq u32)
  (gen_bumped u8) (new_jump u8) (vis_first u32) (vis_end u32) (first_idx u32) (end_idx u32)
  (content_h i64) (window_origin i64))

(struct-layout AmStrObj (hdr AmObjHdr))

(struct-layout AmVecObj (hdr AmObjHdr))

(struct-layout AmStructObj (hdr AmObjHdr) (type_tag u32) (field_count u32))

(struct-layout AmLayoutStyle (w_q4 i32) (h_q4 i32) (min_w_q4 i32) (max_w_q4 i32) (min_h_q4 i32)
  (max_h_q4 i32) (pad_top_q4 i32) (pad_right_q4 i32) (pad_bot_q4 i32) (pad_left_q4 i32)
  (gap_q4 i32) (flex_grow i32) (flex_shrink i32) (flex_basis_q4 i32) (align_items u8)
  (justify u8) (align_self u8) (layout_flags u8))

(struct-layout AmPropEntry (prop_id u16) (is_str u8) (abi_pad u8) (i32_val i32) (str_val u64))

(struct-layout AmBindEntry (ev_kind u8) (abi_pad (array u8 3)) (handler_id u32))

(struct-layout AmVNodeObj (hdr AmObjHdr) (kind u8) (prop_count u8) (bind_count u8) (flags u8)
  (child_count u32) (key i64) (field_id u32) (list_id u32) (lazy_total_items u32)
  (lazy_item_h_q4 i32) (lazy_base_overscan u16) (lazy_max_overscan u16) (scroll_target_y_q4 i64)
  (scroll_jump_seq u32) (abi_pad1 u32) (style AmLayoutStyle) (props (ptr AmPropEntry))
  (binds (ptr AmBindEntry)) (children (ptr u64)))

(struct-layout NodeIdx (built u8) (ht (ptr u32 mut)) (cap u32) (tb (ptr u8 mut))
  (ev_ht (array (ptr u32 mut) 3)) (ev_cap u32))

;; The words of one reconcile run, in the order of Rec in am_reconcile_leaf_s.als: what the runtime fills in,
;; mostly byte offsets into the slab, then what it also reads back. The rest is the leaf's own. The reconcile
;; suite compares every field of the two records.
(struct-layout AmRec
  (base u32) (old u32) (fresh u32) (mem u32) (mem_end u32) (patch u32) (cap u32) (scrolls u32) (scrolls_end u32) (views u32) (views_end u32) (edits u32) (edits_end u32) (staged u32) (ui u32)
  (work u32) (epoch u32) (next_epoch u32) (seq u32) (full u32) (ops u32)
  (inverse u32) (table u32) (mask u32) (matched u32) (moved u32) (scrolling u32) (order u32) (list u32) (listed u32) (at u32) (end u32) (sink u32))
