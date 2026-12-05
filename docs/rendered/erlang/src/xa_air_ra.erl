% [Alien pure view (erlang) | 771 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ra_to_vec/1, xa_air_ra_vlen/1, xa_air_ra_vref/2, xa_air_ra_in_list_p/2, xa_air_ra_add_unique/2, xa_air_ra_filter_neq/3, xa_air_ra_map_from_list_loop/3, xa_air_ra_map_from_list/1, xa_air_ra_wl_set_loop/2, xa_air_ra_align_up/2, xa_air_ra_max2/2, xa_air_ra_min2/2, xa_air_ra_q_empty_p/1, xa_air_ra_q_push/2, xa_air_ra_q_push_list/2, xa_air_ra_q_pop/1, xa_air_ra_iset_union_loop/3, xa_air_ra_iset_union/2, xa_air_ra_iset_diff_loop/3, xa_air_ra_iset_diff/2, xa_air_ra_iset_ud_loop/4, xa_air_ra_iset_union_diff/3, xa_air_ra_iset_eq_p/2, xa_air_ra_iset_has_p/2, xa_air_ra_bm_andnot/2, xa_air_ra_bm_from_list_loop/2, xa_air_ra_bm_to_list_loop/3, xa_air_ra_bm_to_list_rev/3, xa_air_ra_bm_to_list/1, xa_air_ra_cmp_int_lt/2, xa_air_ra_cmp_iv_start_lt/2, xa_air_ra_cmp_pair_car_lt/2, xa_air_ra_cmp_str_lt/2, xa_air_ra_cmp_lt/3, xa_air_ra_msort_merge_by/4, xa_air_ra_msort_merge/4, xa_air_ra_msort_wrap/2, xa_air_ra_msort_pass_by/3, xa_air_ra_msort_outer_by/2, xa_air_ra_nat_asc/4, xa_air_ra_nat_desc/4, xa_air_ra_nat_runs/3, xa_air_ra_csort_asc/3, xa_air_ra_csort_desc/3, xa_air_ra_csort_runs/2, xa_air_ra_csort_merge/3, xa_air_ra_csort_pass/2, xa_air_ra_csort_outer/1, xa_air_ra_sort_car/1, xa_air_ra_ev_drop_eq/2, xa_air_ra_ev_first/2, xa_air_ra_ev_tied/3, xa_air_ra_ev_uniq/3, xa_air_ra_sort_by/2, xa_air_ra_ivsort_runs/2, xa_air_ra_msort_pass/3, xa_air_ra_msort_outer/2, xa_air_ra_sort/2, xa_air_ra_dedup_sorted_int_loop/4, xa_air_ra_isort_asc/3, xa_air_ra_isort_desc/3, xa_air_ra_isort_runs/2, xa_air_ra_isort_merge/3, xa_air_ra_isort_pass/2, xa_air_ra_isort_outer/1, xa_air_ra_isort/1, xa_air_ra_iset_from_list/1, xa_air_ra_heap_lt/4, xa_air_ra_heap_up/2, xa_air_ra_heap_down/3, xa_air_ra_heap_merge/2, xa_air_ra_heap_push/3, xa_air_ra_heap_min_key/1, xa_air_ra_heap_min_val/1, xa_air_ra_heap_pop/1, xa_air_ra_vec_any_between_loop/5, xa_air_ra_vec_any_between_p/3, xa_air_ra_vec_first_gt/4, xa_air_ra_vec_has_p/2, xa_air_ra_mk_target/11, xa_air_ra_tgt_idx_pools/3, xa_air_ra_tgt_idx_list/3, xa_air_ra_tgt_idx_mask/3, xa_air_ra_tgt_pool_masks/2, xa_air_ra_idx_list_mask/2, xa_air_ra_tgt_name/1, xa_air_ra_tgt_root/1, xa_air_ra_tgt_rawsave/1, xa_air_ra_tgt_scratch/1, xa_air_ra_tgt_fp/1, xa_air_ra_tgt_fpsave/1, xa_air_ra_tgt_pinned/1, xa_air_ra_tgt_reserved/1, xa_air_ra_tgt_stack_align/1, xa_air_ra_tgt_args/1, xa_air_ra_tgt_rets/1, xa_air_ra_tgt_val_unprot/1, xa_air_ra_tgt_raw_unprot/1, xa_air_ra_tgt_fp_unprot/1, xa_air_ra_tgt_all_caller/1, xa_air_ra_tgt_reg_names/1, xa_air_ra_tgt_reg_idx_map/1, xa_air_ra_tgt_caller_mask/1, xa_air_ra_tgt_idx_pools_vec/1, xa_air_ra_tgt_pool_mask_vec/1, xa_air_ra_tgt_is_root_p/2, xa_air_ra_tgt_is_rawsave_p/2, xa_air_ra_tgt_is_scratch_p/2, xa_air_ra_tgt_is_fp_p/2, xa_air_ra_tgt_is_fpsave_p/2, xa_air_ra_tgt_is_pinned_p/2, xa_air_ra_tgt_is_reserved_p/2, xa_air_ra_tgt_reg_class/2, xa_air_ra_target_x64/0, xa_air_ra_target_x64_r15/0, xa_air_ra_target_win64/0, xa_air_ra_target_for_x64_td/1, xa_air_ra_target_a64/0, xa_air_ra_mk_vreg/3, xa_air_ra_vreg_id/1, xa_air_ra_vreg_name/1, xa_air_ra_vreg_rep/1, xa_air_ra_mk_use/2, xa_air_ra_mk_def/2, xa_air_ra_opnd_vid/1, xa_air_ra_opnd_con/1, xa_air_ra_mk_minst/5, xa_air_ra_minst_op/1, xa_air_ra_minst_uses/1, xa_air_ra_minst_defs/1, xa_air_ra_minst_clobbers/1, xa_air_ra_minst_flags/1, xa_air_ra_mk_mblk/7, xa_air_ra_mk_mblk_h/8, xa_air_ra_mk_mblk_hc/9, xa_air_ra_mk_mblk_hn/10, xa_air_ra_mk_mblk_hca/10, xa_air_ra_mblk_id/1, xa_air_ra_mblk_name/1, xa_air_ra_mblk_cold_p/1, xa_air_ra_mblk_params/1, xa_air_ra_mblk_minsts/1, xa_air_ra_mblk_succs/1, xa_air_ra_mblk_edge_copies/1, xa_air_ra_mblk_handler_p/1, xa_air_ra_mblk_catch_enters/1, xa_air_ra_mblk_has_norm_succs_p/1, xa_air_ra_mblk_norm_succs/1, xa_air_ra_mk_mfn/6, xa_air_ra_mfn_name/1, xa_air_ra_mfn_vregs/1, xa_air_ra_mfn_blks/1, xa_air_ra_mfn_has_safepoint/1, xa_air_ra_mfn_has_catch/1, xa_air_ra_mfn_attrs/1, xa_air_ra_norm_rep/1, xa_air_ra_norm_rep_slow/1, xa_air_ra_rep_kind/1, xa_air_ra_vmap_get/2, xa_air_ra_vrep_get/2, xa_air_ra_bridge_vregs_v/2, xa_air_ra_bridge_vregs_scan/6, xa_air_ra_bridge_vmap_loop/3, xa_air_ra_bridge_vregs_loop/6, xa_air_ra_bridge_blk_map_loop/4, xa_air_ra_bridge_param_vids/3, xa_air_ra_bridge_blk_param_vids_loop/5, xa_air_ra_bridge_is_h_gc_op_p/1, xa_air_ra_bridge_is_flag_def_op_p/1, xa_air_ra_bridge_is_x64_2addr_p/1, xa_air_ra_bridge_dst_vids/3, xa_air_ra_bridge_build_uses_raw/12, xa_air_ra_bridge_build_defs/12, xa_air_ra_bridge_raw_arg0_var_p/1, xa_air_ra_bridge_inst/4, xa_air_ra_bridge_insts_loop/7, xa_air_ra_bridge_edge_pairs/4, xa_air_ra_bridge_blk_refs_loop/6, xa_air_ra_bridge_hcase_refs_insts/8, xa_air_ra_bridge_catch_step_insts/8, xa_air_ra_bridge_catch_succs/3, xa_air_ra_bridge_catch_wl_push/5, xa_air_ra_bridge_catch_prop_handlers/4, xa_air_ra_bridge_catch_wl/6, xa_air_ra_bridge_catch_enters_insts/5, xa_air_ra_bridge_any_flag_p/2, xa_air_ra_bridge_blocks_loop/12, xa_air_ra_blocks_have_handler_p/3, xa_air_ra_from_air_fn/2, xa_air_ra_str_has_p/2, xa_air_ra_all_digits_p/3, xa_air_ra_cold_name_p/1, xa_air_ra_rpo_cold_blk_p/1, xa_air_ra_rpo_cold_vec_loop/4, xa_air_ra_rpo_split_succs/4, xa_air_ra_bset_new/1, xa_air_ra_bset_has/2, xa_air_ra_bset_add/2, xa_air_ra_bset_del/2, xa_air_ra_rpo_path_child/2, xa_air_ra_rpo_heads_loop/6, xa_air_ra_rpo_mem_p/2, xa_air_ra_rpo_loop_split/4, xa_air_ra_rpo_order_succs/5, xa_air_ra_rpo_dfs_loop/7, xa_air_ra_rpo_unreached_loop/7, xa_air_ra_rpo_partition_cold/4, xa_air_ra_rpo_order/1, xa_air_ra_rpo_order_cv/2, xa_air_ra_liv_opnds_vids/2, xa_air_ra_liv_scan_uses/4, xa_air_ra_liv_scan_defs/3, xa_air_ra_liv_scan_use_opnds/4, xa_air_ra_liv_scan_def_opnds/3, xa_air_ra_liv_blk_ud_insts/7, xa_air_ra_memq_int/2, xa_air_ra_liv_small_uses/3, xa_air_ra_liv_small_defs/2, xa_air_ra_liv_small_ud_insts/5, xa_air_ra_liv_bs_scan_uses/5, xa_air_ra_liv_bs_scan_defs/4, xa_air_ra_liv_bs_ud_insts/8, xa_air_ra_liv_blk_ud/2, xa_air_ra_liv_ec_srcs/2, xa_air_ra_alist_get_int/2, xa_air_ra_alist_put_int/4, xa_air_ra_liv_ec_map_loop/2, xa_air_ra_lp_nsucc/4, xa_air_ra_lp_edges_succs/5, xa_air_ra_lp_edges/4, xa_air_ra_lp_dat/3, xa_air_ra_lp_ends/6, xa_air_ra_liv_preds_pv/2, xa_air_ra_lp_start/2, xa_air_ra_pa_new/1, xa_air_ra_pa_rep/3, xa_air_ra_pa_ref/2, xa_air_ra_pa_set/3, xa_air_ra_pa_to_vec/4, xa_air_ra_liv_precompute_loop/8, xa_air_ra_liv_wl_init/2, xa_air_ra_liv_q_push_pv/6, xa_air_ra_liv_compute_out/6, xa_air_ra_liv_wl_loop/13, xa_air_ra_liv_vregs_bm_ok_p/3, xa_air_ra_liv_bm_scan_uses/3, xa_air_ra_liv_bm_scan_defs/2, xa_air_ra_liv_bm_blk_ud_insts/6, xa_air_ra_liv_bm_ec_srcs/2, xa_air_ra_liv_bm_ec_map_loop/2, xa_air_ra_liv_bm_precompute_loop/8, xa_air_ra_liv_st_wl/2, xa_air_ra_liv_bm_decode/5, xa_air_ra_liveness_general/3, xa_air_ra_liv_vregs_lim_ok_p/4, xa_air_ra_liv_bm2_scan_uses/5, xa_air_ra_liv_bm2_scan_defs/3, xa_air_ra_liv_bm2_blk_ud/8, xa_air_ra_bm2_from_list/3, xa_air_ra_liv_bm2_ec_srcs/3, xa_air_ra_liv_bm2_ec_map/2, xa_air_ra_liv_bm2_precompute/8, xa_air_ra_liv_bm2_decode/5, xa_air_ra_liv_bm4_scan_uses/9, xa_air_ra_liv_bm4_scan_defs/5, xa_air_ra_liv_bm4_blk_ud/12, xa_air_ra_bm4_from_list/5, xa_air_ra_liv_bm4_ec_srcs/5, xa_air_ra_liv_bm4_ec_map/2, xa_air_ra_liv_bm4_precompute/8, xa_air_ra_liv_bm4_decode/5, xa_air_ra_liveness_general_ha/4, xa_air_ra_liveness/3, xa_air_ra_iv_vid/1, xa_air_ra_iv_rep/1, xa_air_ra_iv_start/1, xa_air_ra_iv_end/1, xa_air_ra_iv_crosses_sp/1, xa_air_ra_iv_crosses_call/1, xa_air_ra_iv_fixed/1, xa_air_ra_iv_tied/1, xa_air_ra_iv_arena_born/1, xa_air_ra_iv_must_spill/1, xa_air_ra_iv_xp/1, xa_air_ra_iv_ein/1, xa_air_ra_iv_eout/1, xa_air_ra_iv_ranges/1, xa_air_ra_iv_croot/1, xa_air_ra_iv_tied2/1, xa_air_ra_iv_class/1, xa_air_ra_ivinfo_ivs/1, xa_air_ra_ivinfo_flag_ranges/1, xa_air_ra_ivinfo_safepoints/1, xa_air_ra_ivinfo_calls/1, xa_air_ra_ivinfo_clobbers/1, xa_air_ra_ivinfo_arena_exits/1, xa_air_ra_ivinfo_blk_spans/1, xa_air_ra_ivinfo_must_spill_m/1, xa_air_ra_ivinfo_flag_clobs/1, xa_air_ra_ivinfo_csps/1, xa_air_ra_ivinfo_soft/1, xa_air_ra_ivinfo_clob_map/1, xa_air_ra_arena_id_key/2, xa_air_ra_assign_arena_ids_insts/6, xa_air_ra_assign_arena_ids_blks/5, xa_air_ra_arena_blk_step/9, xa_air_ra_arena_prop_handlers/6, xa_air_ra_arena_prop_succs/8, xa_air_ra_arena_wl_loop/7, xa_air_ra_arena_stk_eq_p/2, xa_air_ra_arena_snap_conflict_p/4, xa_air_ra_arena_hsnap_conflict_blk/3, xa_air_ra_arena_succ_conflict_blk/4, xa_air_ra_arena_conflict_blk/6, xa_air_ra_arena_cfg_probe/1, xa_air_ra_compute_arena_cfg/2, xa_air_ra_compute_must_spill_loop/4, xa_air_ra_iv_extend_span/3, xa_air_ra_iv_note_start/3, xa_air_ra_iv_note_start_min/3, xa_air_ra_iv_note_start_vids/3, xa_air_ra_iv_extend_uses/5, xa_air_ra_iv_extend_defs/9, xa_air_ra_iv_mark_vids_arena/3, xa_air_ra_opnds_plain_p/1, xa_air_ra_walk_soft_uses/3, xa_air_ra_op_hint_kind/3, xa_air_ra_x64_hint_kind/1, xa_air_ra_copy_op_p/1, xa_air_ra_iv_copy_hint/3, xa_air_ra_iv_walk_blks/26, xa_air_ra_iv_note_end/4, xa_air_ra_iv_note_end_vids/4, xa_air_ra_iv_note_end_uses/4, xa_air_ra_iv_note_end_max/4, xa_air_ra_iv_note_end_defs/4, xa_air_ra_iv_rev_insts/5, xa_air_ra_iv_rev_blks/7, xa_air_ra_xp_clob_poss/2, xa_air_ra_xp_positions/3, xa_air_ra_xp_drop_below/2, xa_air_ra_xp_kinds/5, xa_air_ra_xp_range_scan/7, xa_air_ra_xp_ranges/6, xa_air_ra_xp_context/4, xa_air_ra_csp_positions/4, xa_air_ra_csp_insts/5, xa_air_ra_ec_partner_pairs/3, xa_air_ra_ec_partner_ecs/3, xa_air_ra_ec_partner_maps/4, xa_air_ra_rng_add/3, xa_air_ra_rng_open/3, xa_air_ra_rng_close/4, xa_air_ra_alist_del_int/3, xa_air_ra_lm_alist_to_map/2, xa_air_ra_lm_get/2, xa_air_ra_lm_put/4, xa_air_ra_lm_del/2, xa_air_ra_lm_keys_al/2, xa_air_ra_lm_keys/1, xa_air_ra_rngl_params/6, xa_air_ra_rngl_transfer/3, xa_air_ra_rngl_close_ins/7, xa_air_ra_rng_open_vids/3, xa_air_ra_rngl_boundary_fast/5, xa_air_ra_rngl_close_ins_fast/3, xa_air_ra_rngl_boundary/9, xa_air_ra_rngl_leftovers/6, xa_air_ra_rng_blks/7, xa_air_ra_rng_build/5, xa_air_ra_rng_union/3, xa_air_ra_lseg_take/3, xa_air_ra_ranges_max_hi/2, xa_air_ra_rng_join/2, xa_air_ra_rng_final/1, xa_air_ra_ranges_across_p/2, xa_air_ra_cc_want/3, xa_air_ra_cc_count_list/2, xa_air_ra_cc_cnt/2, xa_air_ra_cc_valid_p/3, xa_air_ra_cc_follow/4, xa_air_ra_cc_roots_loop/4, xa_air_ra_ccd_ok_p/3, xa_air_ra_cc_roots/4, xa_air_ra_st_level/5, xa_air_ra_st_build_loop/3, xa_air_ra_st_build/1, xa_air_ra_ilog2/2, xa_air_ra_st_query/3, xa_air_ra_xq_packed_vals/8, xa_air_ra_xq_pos_masks/7, xa_air_ra_xq_context/4, xa_air_ra_xq_ranges_packed/4, xa_air_ra_xq_ranges/6, xa_air_ra_xq_csps/3, xa_air_ra_xq_csps_scan/4, xa_air_ra_iv_crosses_any_p/1, xa_air_ra_ev_to_map/3, xa_air_ra_build_intervals_core/5, xa_air_ra_build_intervals_tgt_opt/7, xa_air_ra_build_intervals_tgt/6, xa_air_ra_build_intervals/4, xa_air_ra_parcopy_slot_p/1, xa_air_ra_parcopy_starts_with_p/2, xa_air_ra_parcopy_digit_p/1, xa_air_ra_parcopy_fp_reg_p/1, xa_air_ra_parcopy_simd_loc_p/1, xa_air_ra_len_le_p/2, xa_air_ra_parcopy_validate_l/3, xa_air_ra_parcopy_validate/3, xa_air_ra_parcopy_filter_self/2, xa_air_ra_parcopy_fp_simd_p/1, xa_air_ra_parcopy_has_simd_p/1, xa_air_ra_parcopy_has_ymm_p/1, xa_air_ra_parcopy_seed/4, xa_air_ra_parcopy_expand/5, xa_air_ra_parcopy_partition/1, xa_air_ra_parcopy_src_counts/2, xa_air_ra_parcopy_find_ready/3, xa_air_ra_parcopy_read_p/2, xa_air_ra_parcopy_find_ready_l/3, xa_air_ra_parcopy_find_slot_pair/1, xa_air_ra_parcopy_rewrite_src/4, xa_air_ra_parcopy_emit_mov/4, xa_air_ra_parcopy_loop/7, xa_air_ra_parcopy_run_part/4, xa_air_ra_resolve_parcopy/2, xa_air_ra_res_mode/1, xa_air_ra_res_target_name/1, xa_air_ra_res_loc_map/1, xa_air_ra_res_loc_vec/1, xa_air_ra_res_counted_p/1, xa_air_ra_res_n_gc_slots/1, xa_air_ra_res_saved_roots/1, xa_air_ra_res_saved_rawsave/1, xa_air_ra_res_saved_fpsave/1, xa_air_ra_res_raw_bytes/1, xa_air_ra_res_total_frame_bytes/1, xa_air_ra_res_scrub_plan/1, xa_air_ra_res_parcopies/1, xa_air_ra_res_moves/1, xa_air_ra_res_order/1, xa_air_ra_res_ivinfo/1, xa_air_ra_res_save_plan/1, xa_air_ra_gc_slot_p/1, xa_air_ra_raw_slot_p/1, xa_air_ra_any_slot_p/1, xa_air_ra_in_flag_pre_p/2, xa_air_ra_in_flag_post_p/2, xa_air_ra_advance_fr/2, xa_air_ra_in_flag_pre_sorted_p/2, xa_air_ra_in_flag_post_sorted_p/2, xa_air_ra_clob_add_regs/3, xa_air_ra_clob_add_explicit/6, xa_air_ra_clob_filter_sps/3, xa_air_ra_strict_asc_loop/2, xa_air_ra_ensure_iset/1, xa_air_ra_clob_finalize_regs/3, xa_air_ra_build_clob_map/4, xa_air_ra_soft_group/2, xa_air_ra_clob_map_with_soft/2, xa_air_ra_reg_clobbered_p/4, xa_air_ra_reg_clobbered_at_loop/4, xa_air_ra_reg_clobbered_at_p/3, xa_air_ra_iv_clobbered_p/3, xa_air_ra_ranges_meet_p/2, xa_air_ra_ranges_meet1_p/3, xa_air_ra_lx_fits1_p/3, xa_air_ra_lx_fits_p/3, xa_air_ra_lx_fits_class_p/4, xa_air_ra_lx_copy_fits_p/4, xa_air_ra_occ_live/3, xa_air_ra_occ_drop/3, xa_air_ra_soft_hit_p/3, xa_air_ra_lx_free_pass/7, xa_air_ra_lx_pick_free/7, xa_air_ra_expire_slots/3, xa_air_ra_alloc_slot/5, xa_air_ra_ls_spill_iv/2, xa_air_ra_lx_evict_and_take/5, xa_air_ra_pack_spill_slots/10, xa_air_ra_lx_spill_homes/2, xa_air_ra_ord_pos_loop/3, xa_air_ra_be_succs_loop/5, xa_air_ra_collect_backedges/5, xa_air_ra_loop_depth/3, xa_air_ra_w_add/3, xa_air_ra_w_opnds/3, xa_air_ra_w_vids/3, xa_air_ra_w_ec_pairs/3, xa_air_ra_w_ecs/3, xa_air_ra_w_insts/5, xa_air_ra_w_blk_bw/3, xa_air_ra_w_blks/6, xa_air_ra_w_dense_len/4, xa_air_ra_compute_weights/3, xa_air_ra_iv_weight/2, xa_air_ra_iv_density/2, xa_air_ra_lx_assign/5, xa_air_ra_evict_one_w/4, xa_air_ra_lx_find_evict/11, xa_air_ra_lx_weights/1, xa_air_ra_lx_with_weights/2, xa_air_ra_iv_pref/1, xa_air_ra_vid_rep/2, xa_air_ra_param_prefs/6, xa_air_ra_add_prefs/4, xa_air_ra_prefer_entry_params/3, xa_air_ra_lx_partner/8, xa_air_ra_lx_partner_idxs/4, xa_air_ra_lx_count_eq/3, xa_air_ra_lx_partner_best/8, xa_air_ra_lx_context/5, xa_air_ra_lx_pos_masks/4, xa_air_ra_lx_pos_masks_v/4, xa_air_ra_lx_soft_vec/5, xa_air_ra_lx_clob_mask/2, xa_air_ra_lx_xp_mask/5, xa_air_ra_lx_span_mask/5, xa_air_ra_lx_cand_code/2, xa_air_ra_lx_cand_idx/3, xa_air_ra_lx_evict_or_spill/5, xa_air_ra_ls_step/3, xa_air_ra_lx_step_live/6, xa_air_ra_lx_step_hints/9, xa_air_ra_lx_step_rest/9, xa_air_ra_ls_loop/3, xa_air_ra_lx_init_st/2, xa_air_ra_lx_nils/2, xa_air_ra_collect_used_regs_map/5, xa_air_ra_filter_ordered_used/3, xa_air_ra_offset_gc_loc_map/7, xa_air_ra_lower_uses/5, xa_air_ra_lower_defs/7, xa_air_ra_lower_insts/7, xa_air_ra_lower_constraints_blks/6, xa_air_ra_raw_layout_stats/5, xa_air_ra_mk_saved_root_slots/3, xa_air_ra_live_across_ae_locs/4, xa_air_ra_scrub_locs_for_ae/8, xa_air_ra_build_scrub_plan/5, xa_air_ra_find_pos_blk_rest/3, xa_air_ra_ae_mark_uses/3, xa_air_ra_ae_kill_vids/2, xa_air_ra_ae_mscan/6, xa_air_ra_ae_mark_ec_pairs/3, xa_air_ra_ae_mark_ecs/3, xa_air_ra_ae_push_succs/3, xa_air_ra_ae_unseen/3, xa_air_ra_ae_seen_add/2, xa_air_ra_ae_pass_loop/7, xa_air_ra_ae_post_cstk_pre/5, xa_air_ra_ae_post_abn_suf/6, xa_air_ra_ae_post_succs/3, xa_air_ra_ae_add_live_vids/3, xa_air_ra_ae_add_ec_pairs/2, xa_air_ra_ae_add_ecs/3, xa_air_ra_ae_succs_live_out/5, xa_air_ra_ae_bwd_scan/4, xa_air_ra_ae_exact_live_locs/7, xa_air_ra_ae_any_abn_p/4, xa_air_ra_build_scrub_plan_abn/11, xa_air_ra_ae_live_pass/8, xa_air_ra_ae_span_cands/5, xa_air_ra_ae_live_locs/3, xa_air_ra_ae_count_insts/4, xa_air_ra_build_scrub_plan_fast_cs/11, xa_air_ra_build_scrub_plan_fast/10, xa_air_ra_parcopy_tag_loc/3, xa_air_ra_map_ec_pairs/4, xa_air_ra_resolve_blk_ecs/6, xa_air_ra_resolve_all_parcopies/6, xa_air_ra_offset_gc_loc_only/5, xa_air_ra_build_simd_vrep_map/4, xa_air_ra_has_any_ecs_p/2, xa_air_ra_build_vrep_map/4, xa_air_ra_span_csps_loop/4, xa_air_ra_span_csps/3, xa_air_ra_save_add/4, xa_air_ra_save_group/7, xa_air_ra_ranges_keep_across/3, xa_air_ra_save_assign/6, xa_air_ra_save_plan_loop/7, xa_air_ra_build_save_plan/6, xa_air_ra_filter_mask_used/4, xa_air_ra_finalize_frame_and_res_opts/12, xa_air_ra_finalize_frame_and_res_used/13, xa_air_ra_finalize_frame_and_res_live/14, xa_air_ra_finalize_frame_and_res_opt/11, xa_air_ra_finalize_frame_and_res/10, xa_air_ra_scan_allocas_insts/5, xa_air_ra_scan_allocas_blks/5, xa_air_ra_scan_allocas/1, xa_air_ra_single_blk_p/1, xa_air_ra_uses_has_unfixed_p/1, xa_air_ra_insts_may_stage_p/3, xa_air_ra_blks_may_stage_p/3, xa_air_ra_mfn_may_stage_p/1, xa_air_ra_minsts_no_live_in_p/4, xa_air_ra_opnds_defined_p/2, xa_air_ra_opnds_add_defs/2, xa_air_ra_sinkable_exit_p/3, xa_air_ra_sink_exits_loop/5, xa_air_ra_lin_order/1, xa_air_ra_unique_preds_loop/5, xa_air_ra_unique_preds_succs/5, xa_air_ra_trap_cands/4, xa_air_ra_hoistable_trap_p/4, xa_air_ra_minsts_flag_p/4, xa_air_ra_trap_hoist_map/9, xa_air_ra_hoist_traps_loop/5, xa_air_ra_allocate_opts/3, xa_air_ra_allocate/2, xa_air_ra_fast_mark_ecs/2, xa_air_ra_fast_mark_ec_pairs/2, xa_air_ra_fast_scan_uses/13, xa_air_ra_fast_scan_defs/13, xa_air_ra_fast_scan_insts/25, xa_air_ra_fast_scan_params/12, xa_air_ra_fast_scan_blks/21, xa_air_ra_fast_pick_local/4, xa_air_ra_fast_assign_safe/19, xa_air_ra_allocate_fast_opts/3, xa_air_ra_allocate_fast/2, xa_air_ra_chk_loc_allowed_p/6, xa_air_ra_chk_saved_roots_set/3, xa_air_ra_chk_all_present/4, xa_air_ra_chk_loc_vec/6, xa_air_ra_chk_ivs_loop/13, xa_air_ra_chk_bucket_sorted/5, xa_air_ra_chk_adj_pairs/2, xa_air_ra_chk_adj_blks/4, xa_air_ra_chk_adj_ecs/2, xa_air_ra_chk_all_buckets/4, xa_air_ra_chk_saved_root_slots_order/3, xa_air_ra_chk_moves_flags/3, xa_air_ra_chk_flag_clobs/2, xa_air_ra_chk_index_moves/2, xa_air_ra_chk_inst_uses_con/5, xa_air_ra_chk_inst_defs_con/6, xa_air_ra_chk_constraints_insts/7, xa_air_ra_chk_constraints_blks/6, xa_air_ra_chk_ae_find/2, xa_air_ra_chk_ae_missing/4, xa_air_ra_chk_ae_live/4, xa_air_ra_chk_arena_h_edges/5, xa_air_ra_chk_arena_succ_edges/6, xa_air_ra_chk_arena_cfg_blks/7, xa_air_ra_chk_arena_exits/7, xa_air_ra_chk_parcopy_movs/2, xa_air_ra_chk_parcopies/2, xa_air_ra_chk_sum_raw_sizes/4, xa_air_ra_chk_plan_has_p/3, xa_air_ra_chk_precise_vids/13, xa_air_ra_chk_live_kill/2, xa_air_ra_chk_live_gen/2, xa_air_ra_chk_cc_count_opnds/2, xa_air_ra_chk_cc_count_vids/2, xa_air_ra_chk_cc_count_insts/4, xa_air_ra_chk_cc_count/3, xa_air_ra_chk_cc_src_insts/5, xa_air_ra_chk_cc_src/4, xa_air_ra_chk_cc_follow/4, xa_air_ra_chk_cc_roots_loop/3, xa_air_ra_chk_cc_roots/2, xa_air_ra_chk_cls/2, xa_air_ra_chk_occ_foe/6, xa_air_ra_chk_live_count/3, xa_air_ra_chk_def_interf/9, xa_air_ra_chk_early_uses/6, xa_air_ra_chk_early_interf/5, xa_air_ra_chk_list_drop/3, xa_air_ra_chk_occ_kill/3, xa_air_ra_chk_occ_gen/7, xa_air_ra_chk_opnd_vids/2, xa_air_ra_chk_param_interf/8, xa_air_ra_chk_coloc/6, xa_air_ra_chk_plan_ents/8, xa_air_ra_chk_ae_live_locs/5, xa_air_ra_chk_precise_insts/15, xa_air_ra_chk_precise_blks/14, xa_air_ra_chk_save_plan/8, xa_air_ra_chk_save_slots/8, xa_air_ra_chk_plan_raw_sizes/2, xa_air_ra_chk_pairs_raw_sizes/2, xa_air_ra_chk_owned_slots/5, xa_air_ra_chk_gc_floor/5, xa_air_ra_chk_plan_map/2, xa_air_ra_check_result/3, xa_air_ra_check_result_core/4, xa_air_ra_gen_rep_for/1, xa_air_ra_gen_blk_vregs/4, xa_air_ra_gen_blk_insts/8, xa_air_ra_gen_vid_list/3, xa_air_ra_gen_stress_loop/10, xa_air_ra_gen_stress_mfn/2, xa_air_ra_count_parcopy_movs/2, xa_air_ra_cc_chain_insts/3, xa_air_ra_cc_chain_vregs/3, xa_air_ra_cc_chain_mfn/1, xa_air_ra_cc_chain_ok_p/2, xa_air_ra_bench_run/2, xa_air_ra_sim_parcopy_apply/2, xa_air_ra_sim_init_env/2, xa_air_ra_sim_verify_copies/3, xa_air_ra_sim_no_mem2mem/1, xa_air_ra_sim_parcopy_check_p/2, xa_air_ra_find_scrub_entry/2, xa_air_ra_has_move_kind_p/2, xa_air_ra_chain_insts/3, xa_air_ra_chain_src/1, xa_air_ra_chain_cls_agree_p/2, xa_air_ra_chain_check/2, xa_air_ra_spill_homes_test/0, xa_air_ra_mk_liv_test_vregs/3, xa_air_ra_liv_multi_ok_p/1, xa_air_ra_compact_crossing_test/1, xa_air_ra_ae_with_rid/2, xa_air_ra_ae_scrubs_p/3, xa_air_ra_ae_scrubs_locs_p/3, xa_air_ra_arena_edge_hnd/2, xa_air_ra_arena_edge_ret/1, xa_air_ra_arena_edge_mfn/3, xa_air_ra_arena_edge_fixture/1, xa_air_ra_arena_edge_air/1, xa_air_ra_arena_edge_refusal/1, xa_air_ra_arena_edge_air_blame/2, xa_air_ra_arena_edge_refused_p/2, xa_air_ra_arena_audit_tests/2, xa_air_ra_bench_suite/0]).
-export_type([xa_air_ra_reg_list/0, xa_air_ra_iset/0, xa_air_ra_int_vec/0, xa_air_ra_reg_idx_map/0, xa_air_ra_int_set/0, xa_air_ra_str_set/0, xa_air_ra_int_map/0, xa_air_ra_int_pair/0, xa_air_ra_span_map/0, xa_air_ra_queue/1, xa_air_ra_cmp/1]).

%% List of physical register names for target register descriptors and ABI pools.
-type xa_air_ra_reg_list() :: list(string()).

%% Canonical sorted ascending deduplicated integer set used by liveness and CFG passes.
-type xa_air_ra_iset() :: list(integer()).

%% Sorted integer position vector used for safepoint, call, and clobber binary searches.
-type xa_air_ra_int_vec() :: list(integer()).

%% Register-name to 0-based index map used by target descriptors.
-type xa_air_ra_reg_idx_map() :: #{string() => integer()}.

%% Integer membership set used by worklists and handler must-spill maps.
-type xa_air_ra_int_set() :: #{integer() => boolean()}.

%% String/register membership set used for physical register tracking.
-type xa_air_ra_str_set() :: #{string() => boolean()}.

%% Integer-to-integer map alias (e.g. block order positions, raw slot sizes).
-type xa_air_ra_int_map() :: #{integer() => integer()}.

%% Pair of fixnum integers (e.g. `[start . end]` live spans and slot tallies).
-type xa_air_ra_int_pair() :: {integer(), integer()}.

%% Map from vreg ID to its `[start . end]` linear live-interval span pair.
-type xa_air_ra_span_map() :: #{integer() => xa_air_ra_int_pair()}.

%% Amortized-O(1) two-list FIFO queue `(cons front back)` parameterized by element type.
-type xa_air_ra_queue(A) :: {list(A), list(A)}.

%% Checked strict-less-than comparator function type for polymorphic sorting.
-type xa_air_ra_cmp(A) :: fun((A, A) -> boolean()).

%% Normalizes a list or vector into a vector for O(1) indexed access in RA passes.
% -spec xa_air_ra_to_vec(any()) -> list().
xa_air_ra_to_vec(Xs) ->
    case (is_tuple(Xs) andalso element(1, Xs) =:= al_vec) of
        true -> Xs;
        false -> xa_air_list_to_vec(Xs)
    end.

%% Returns the element count of either a vector or a plain list.
% -spec xa_air_ra_vlen(any()) -> integer().
xa_air_ra_vlen(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> al_len(V);
        false -> xa_list_len(V)
    end.

%% Indexed element lookup that works uniformly over vectors and lists.
% -spec xa_air_ra_vref(any(), integer()) -> any().
xa_air_ra_vref(V, I) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> al_at(V, I);
        false -> al_nth(I, V)
    end.

%% Structural membership predicate over a list using `equal`.
% -spec xa_air_ra_in_list_p(A, list(A)) -> boolean().
xa_air_ra_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_ra_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Prepends an element to a list only if an `equal` entry is not already present.
% -spec xa_air_ra_add_unique(A, list(A)) -> list(A).
xa_air_ra_add_unique(X, Xs) ->
    case al_truthy(xa_air_ra_in_list_p(X, Xs)) of
        true -> Xs;
        false -> al_cons(X, Xs)
    end.

%% Tail-recursively drops all elements `equal` to the target while preserving order.
% -spec xa_air_ra_filter_neq(A, list(A), list(A)) -> list(A).
xa_air_ra_filter_neq(X, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (X =:= al_car(Xs)) of
            true -> xa_air_ra_filter_neq(X, al_cdr(Xs), Acc);
            false -> xa_air_ra_filter_neq(X, al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Accumulator loop indexing list elements to their 0-based positions for O(1) class lookup.
% -spec xa_air_ra_map_from_list_loop(list(A), integer(), #{A => integer()}) -> #{A => integer()}.
xa_air_ra_map_from_list_loop(Xs, Idx, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_ra_map_from_list_loop(al_cdr(Xs), al_wrap((Idx + 1)), al_put(M, al_car(Xs), Idx))
    end.

%% Builds an element-to-index map from a register or symbol list for fast membership tests.
% -spec xa_air_ra_map_from_list(list(A)) -> #{A => integer()}.
xa_air_ra_map_from_list(Xs) ->
    xa_air_ra_map_from_list_loop(Xs, 0, #{}).

%% Inserts every item of a list into a boolean set map used by worklists and checks.
% -spec xa_air_ra_wl_set_loop(list(A), #{A => boolean()}) -> #{A => boolean()}.
xa_air_ra_wl_set_loop(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_ra_wl_set_loop(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Rounds a byte size up to the next multiple of the required stack alignment boundary.
% -spec xa_air_ra_align_up(integer(), integer()) -> integer().
xa_air_ra_align_up(N, Align) ->
    case ((Align =< 1) orelse (N =< 0)) of
        true ->
            case (N < 0) of
                true -> 0;
                false -> N
            end;
        false ->
            Rem = al_mod(N, Align),
            case (Rem =:= 0) of
                true -> N;
                false -> al_wrap((N + al_wrap((Align - Rem))))
            end
    end.

%% Fixnum maximum used for extending live-interval endpoints and frame alignment.
% -spec xa_air_ra_max2(integer(), integer()) -> integer().
xa_air_ra_max2(A, B) ->
    case (A >= B) of
        true -> A;
        false -> B
    end.

%% Fixnum minimum used for tracking earliest live-interval start positions.
% -spec xa_air_ra_min2(integer(), integer()) -> integer().
xa_air_ra_min2(A, B) ->
    case (A =< B) of
        true -> A;
        false -> B
    end.

%% Two-list FIFO queue: (cons front back)
%% Returns true when both front and back stacks of the amortized-O(1) FIFO queue are empty.
% -spec xa_air_ra_q_empty_p(xa_air_ra_queue(A)) -> boolean().
xa_air_ra_q_empty_p(Q) ->
    (al_null(al_car(Q)) andalso al_null(al_cdr(Q))).

%% Enqueues an item at the back of the two-list FIFO worklist queue in O(1).
% -spec xa_air_ra_q_push(A, xa_air_ra_queue(A)) -> xa_air_ra_queue(A).
xa_air_ra_q_push(X, Q) ->
    [al_car(Q) | al_cons(X, al_cdr(Q))].

%% Enqueues every element of a list in order onto the FIFO worklist queue.
% -spec xa_air_ra_q_push_list(list(A), xa_air_ra_queue(A)) -> xa_air_ra_queue(A).
xa_air_ra_q_push_list(Xs, Q) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Q;
        false -> xa_air_ra_q_push_list(al_cdr(Xs), xa_air_ra_q_push(al_car(Xs), Q))
    end.

%% Dequeues the head item and returns `(cons item next-queue)`, reversing the back stack when needed.
% -spec xa_air_ra_q_pop(xa_air_ra_queue(A)) -> {A, xa_air_ra_queue(A)}.
xa_air_ra_q_pop(Q) ->
    Front = al_car(Q),
    Back = al_cdr(Q),
    case (not (Front =:= nil orelse Front =:= [])) of
        true -> [al_car(Front) | al_cons(al_cdr(Front), Back)];
        false ->
            Nf = lists:reverse(Back),
            [al_car(Nf) | al_cons(al_cdr(Nf), Front)]
    end.

%% Sorted ascending integer lists (deduplicated)
%% Two-pointer merge loop computing the deduplicated union of two sorted integer sets.
% -spec xa_air_ra_iset_union_loop(xa_air_ra_iset(), xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_union_loop(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> X = al_car(A),
            Y = al_car(B),
            case (X < Y) of
                true -> xa_air_ra_iset_union_loop(al_cdr(A), B, al_cons(X, Acc));
                false -> case (X > Y) of
                    true -> xa_air_ra_iset_union_loop(A, al_cdr(B), al_cons(Y, Acc));
                    false -> xa_air_ra_iset_union_loop(al_cdr(A), al_cdr(B), al_cons(X, Acc))
                end
            end
        end
    end.

%% Computes the sorted set union of two deduplicated integer lists for dataflow liveness.
% -spec xa_air_ra_iset_union(xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_union(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> xa_air_ra_iset_union_loop(A, B, nil)
        end
    end.

%% Two-pointer merge loop subtracting sorted integer set `b` from `a`.
% -spec xa_air_ra_iset_diff_loop(xa_air_ra_iset(), xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_diff_loop(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> lists:reverse(Acc);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> X = al_car(A),
            Y = al_car(B),
            case (X < Y) of
                true -> xa_air_ra_iset_diff_loop(al_cdr(A), B, al_cons(X, Acc));
                false -> case (X > Y) of
                    true -> xa_air_ra_iset_diff_loop(A, al_cdr(B), Acc);
                    false -> xa_air_ra_iset_diff_loop(al_cdr(A), al_cdr(B), Acc)
                end
            end
        end
    end.

%% Computes the sorted set difference `a \ b` used for live-out minus block defs/params.
% -spec xa_air_ra_iset_diff(xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_diff(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> nil;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> xa_air_ra_iset_diff_loop(A, B, nil)
        end
    end.

%% Merge loop of xa-air-ra-iset-union-diff: `x` the remaining set to keep, `a` the remaining set to filter by the
%% sorted set `b`, `out` the reversed result.
% -spec xa_air_ra_iset_ud_loop(xa_air_ra_iset(), xa_air_ra_iset(), xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_ud_loop(X, A, B, Out) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Out, X);
        false ->
            V = al_car(A),
            case ((is_list(B) andalso B =/= []) andalso (al_car(B) < V)) of
                true -> xa_air_ra_iset_ud_loop(X, A, al_cdr(B), Out);
                false -> case ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= V)) of
                    true -> xa_air_ra_iset_ud_loop(X, al_cdr(A), al_cdr(B), Out);
                    false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) < V)) of
                        true -> xa_air_ra_iset_ud_loop(al_cdr(X), A, B, al_cons(al_car(X), Out));
                        false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= V)) of
                            true -> xa_air_ra_iset_ud_loop(al_cdr(X), al_cdr(A), B, al_cons(V, Out));
                            false -> xa_air_ra_iset_ud_loop(X, al_cdr(A), B, al_cons(V, Out))
                        end
                    end
                end
            end
    end.

%% Computes `x U (a \ b)` on sorted deduplicated integer sets in one merge pass (the liveness transfer function
%% without the intermediate difference list).
% -spec xa_air_ra_iset_union_diff(xa_air_ra_iset(), xa_air_ra_iset(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_union_diff(X, A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> X;
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_air_ra_iset_union(X, A);
            false -> case (X =:= nil orelse X =:= []) of
                true -> xa_air_ra_iset_diff(A, B);
                false -> xa_air_ra_iset_ud_loop(X, A, B, nil)
            end
        end
    end.

%% Linear equality check on canonical sorted integer sets for liveness fixpoint detection.
% -spec xa_air_ra_iset_eq_p(xa_air_ra_iset(), xa_air_ra_iset()) -> boolean().
xa_air_ra_iset_eq_p(A, B) ->
    case ((A =:= nil orelse A =:= []) andalso (B =:= nil orelse B =:= [])) of
        true -> true;
        false -> case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
            true -> nil;
            false -> case (al_car(A) =:= al_car(B)) of
                true -> xa_air_ra_iset_eq_p(al_cdr(A), al_cdr(B));
                false -> nil
            end
        end
    end.

%% Early-exit membership test on a sorted ascending integer set.
% -spec xa_air_ra_iset_has_p(xa_air_ra_iset(), integer()) -> boolean().
xa_air_ra_iset_has_p(A, X) ->
    case (A =:= nil orelse A =:= []) of
        true -> nil;
        false -> case (al_car(A) =:= X) of
            true -> true;
            false -> case (al_car(A) > X) of
                true -> nil;
                false -> xa_air_ra_iset_has_p(al_cdr(A), X)
            end
        end
    end.

%% 60-bit fixnum bitmask helpers (valid for element IDs in 0..59)
%% Computes bitwise `a & ~b` on 60-bit fixnum bitmasks for fast small-CFG liveness.
% -spec xa_air_ra_bm_andnot(integer(), integer()) -> integer().
xa_air_ra_bm_andnot(A, B) ->
    (A bxor (A band B)).

%% Encodes integer IDs into a 60-bit bitmask, returning `-1` if any ID falls outside `0..59`.
% -spec xa_air_ra_bm_from_list_loop(list(), integer()) -> integer().
xa_air_ra_bm_from_list_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            case ((not is_number(X)) orelse (X < 0) orelse (X >= 60)) of
                true -> -1;
                false -> xa_air_ra_bm_from_list_loop(al_cdr(Xs), (Acc bor al_wrap((1 bsl (X band 63)))))
            end
    end.

%% Extracts set bit indices from a bitmask into an ascending integer list, skipping 8 zero bits at a time.
% -spec xa_air_ra_bm_to_list_loop(integer(), integer(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_bm_to_list_loop(M, V, Acc) ->
    case (M =:= 0) of
        true -> lists:reverse(Acc);
        false -> case ((M band 255) =:= 0) of
            true -> xa_air_ra_bm_to_list_loop((M bsr 8), al_wrap((V + 8)), Acc);
            false -> case ((M band 15) =:= 0) of
                true -> xa_air_ra_bm_to_list_loop((M bsr 4), al_wrap((V + 4)), Acc);
                false -> xa_air_ra_bm_to_list_loop(
                    (M bsr 1),
                    al_wrap((V + 1)),
                    case (not ((M band 1) =:= 0)) of
                        true -> al_cons(V, Acc);
                        false -> Acc
                    end
                )
            end
        end
    end.

%% Conses the set bit indices of bitmask `m`, biased by the current bit offset `v`, onto `acc` and returns it
%% unreversed (descending order), for callers that already hold a reversed accumulator.
% -spec xa_air_ra_bm_to_list_rev(integer(), integer(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_bm_to_list_rev(M, V, Acc) ->
    case (M =:= 0) of
        true -> Acc;
        false -> case ((M band 255) =:= 0) of
            true -> xa_air_ra_bm_to_list_rev((M bsr 8), al_wrap((V + 8)), Acc);
            false -> case ((M band 15) =:= 0) of
                true -> xa_air_ra_bm_to_list_rev((M bsr 4), al_wrap((V + 4)), Acc);
                false -> xa_air_ra_bm_to_list_rev(
                    (M bsr 1),
                    al_wrap((V + 1)),
                    case (not ((M band 1) =:= 0)) of
                        true -> al_cons(V, Acc);
                        false -> Acc
                    end
                )
            end
        end
    end.

%% Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list.
% -spec xa_air_ra_bm_to_list(any()) -> xa_air_ra_iset().
xa_air_ra_bm_to_list(M) ->
    case ((M =:= nil orelse M =:= []) orelse (M =:= 0)) of
        true -> nil;
        false -> xa_air_ra_bm_to_list_loop(M, 0, nil)
    end.

%% Tail-recursive bottom-up merge sort
%% Strict-less-than comparator for ascending integer sorting.
% -spec xa_air_ra_cmp_int_lt(integer(), integer()) -> boolean().
xa_air_ra_cmp_int_lt(A, B) ->
    (A < B).

%% Strict-less-than comparator ordering live intervals by start position, breaking ties by vreg ID.
% -spec xa_air_ra_cmp_iv_start_lt(list(), list()) -> boolean().
xa_air_ra_cmp_iv_start_lt(A, B) ->
    Sa = al_at(A, 2),
    Sb = al_at(B, 2),
    case (Sa =:= Sb) of
        true -> (al_at(A, 0) < al_at(B, 0));
        false -> (Sa < Sb)
    end.

%% Strict-less-than comparator ordering pairs by their integer `car`.
% -spec xa_air_ra_cmp_pair_car_lt({any(), any()}, {any(), any()}) -> boolean().
xa_air_ra_cmp_pair_car_lt(A, B) ->
    (al_car(A) < al_car(B)).

%% Strict-less-than comparator ordering strings via fast length-first reverse-byte order.
% -spec xa_air_ra_cmp_str_lt(string(), string()) -> boolean().
xa_air_ra_cmp_str_lt(A, B) ->
    (xa_str_cmp(A, B) < 0).

%% Dispatches strict-less-than comparison for merge sort across ints, interval starts, pairs, and strings.
% -spec xa_air_ra_cmp_lt(any(), any(), any()) -> boolean().
xa_air_ra_cmp_lt(CmpKind, A, B) ->
    case (CmpKind =:= int) of
        true -> xa_air_ra_cmp_int_lt(A, B);
        false -> case (CmpKind =:= 'iv-start') of
            true -> xa_air_ra_cmp_iv_start_lt(A, B);
            false -> case (CmpKind =:= 'pair-car-int') of
                true -> xa_air_ra_cmp_pair_car_lt(A, B);
                false -> case (CmpKind =:= str) of
                    true -> xa_air_ra_cmp_str_lt(A, B);
                    false -> nil
                end
            end
        end
    end.

%% Tail-recursive stable merge of two sorted runs under a checked comparator function.
% -spec xa_air_ra_msort_merge_by(list(A), list(A), xa_air_ra_cmp(A), list(A)) -> list(A).
xa_air_ra_msort_merge_by(Xs, Ys, Lt, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Acc, Ys);
        false -> case (Ys =:= nil orelse Ys =:= []) of
            true -> xa_rev_prepend(Acc, Xs);
            false -> case al_truthy(Lt(al_car(Ys), al_car(Xs))) of
                true -> xa_air_ra_msort_merge_by(Xs, al_cdr(Ys), Lt, al_cons(al_car(Ys), Acc));
                false -> xa_air_ra_msort_merge_by(al_cdr(Xs), Ys, Lt, al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Tail-recursive stable merge of two sorted runs under the selected comparator kind.
% -spec xa_air_ra_msort_merge(list(), list(), any(), list()) -> list().
xa_air_ra_msort_merge(A, B, CmpKind, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case al_truthy(xa_air_ra_cmp_lt(CmpKind, al_car(B), al_car(A))) of
                true -> xa_air_ra_msort_merge(A, al_cdr(B), CmpKind, al_cons(al_car(B), Acc));
                false -> xa_air_ra_msort_merge(al_cdr(A), B, CmpKind, al_cons(al_car(A), Acc))
            end
        end
    end.

%% Wraps each input element into a singleton run to seed bottom-up merge sort.
% -spec xa_air_ra_msort_wrap(list(A), list(list(A))) -> list(list(A)).
xa_air_ra_msort_wrap(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_msort_wrap(al_cdr(Xs), al_cons([al_car(Xs)], Acc))
    end.

%% Merges adjacent pairs of sorted runs for one bottom-up merge-sort level using a checked comparator.
% -spec xa_air_ra_msort_pass_by(list(list(A)), xa_air_ra_cmp(A), list(list(A))) -> list(list(A)).
xa_air_ra_msort_pass_by(Runs, Lt, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_air_ra_msort_pass_by(
                al_cdr(al_cdr(Runs)),
                Lt,
                al_cons(xa_air_ra_msort_merge_by(al_car(Runs), al_car(al_cdr(Runs)), Lt, nil), Acc)
            )
        end
    end.

%% Repeatedly merges runs until a single fully sorted list remains under a checked comparator.
% -spec xa_air_ra_msort_outer_by(list(list(A)), xa_air_ra_cmp(A)) -> list(A).
xa_air_ra_msort_outer_by(Runs, Lt) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_air_ra_msort_outer_by(xa_air_ra_msort_pass_by(Runs, Lt, nil), Lt)
        end
    end.

%% Collects an ascending run (no element less than its predecessor) from `xs` after `prev`, reversed in `acc`;
%% returns `(reversed-run . rest)`.
% -spec xa_air_ra_nat_asc(list(A), xa_air_ra_cmp(A), any(), list(A)) -> {any(), any()}.
xa_air_ra_nat_asc(Xs, Lt, Prev, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_truthy(Lt(al_car(Xs), Prev))) of
        true -> al_cons(Acc, Xs);
        false -> xa_air_ra_nat_asc(al_cdr(Xs), Lt, al_car(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Collects a strictly descending run from `xs` after `prev` (accumulating it in ascending order); returns
%% `(ascending-run . rest)`.
% -spec xa_air_ra_nat_desc(list(A), xa_air_ra_cmp(A), any(), list(A)) -> {any(), any()}.
xa_air_ra_nat_desc(Xs, Lt, Prev, Acc) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(Lt(al_car(Xs), Prev))) of
        true -> xa_air_ra_nat_desc(al_cdr(Xs), Lt, al_car(Xs), al_cons(al_car(Xs), Acc));
        false -> al_cons(Acc, Xs)
    end.

%% Splits `xs` into its maximal natural runs, each ascending (strictly descending runs are reversed, so equal elements
%% keep their order), returned in order: nearly sorted input (intervals by start, mostly ascending vreg lists) yields a
%% few long runs instead of one singleton run per element.
% -spec xa_air_ra_nat_runs(list(A), xa_air_ra_cmp(A), list(list(A))) -> list(list(A)).
xa_air_ra_nat_runs(Xs, Lt, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_cdr(Xs)) andalso al_truthy(Lt(al_car(al_cdr(Xs)), al_car(Xs)))) of
            true -> R = xa_air_ra_nat_desc(al_cdr(Xs), Lt, al_car(Xs), [al_car(Xs)]),
            xa_air_ra_nat_runs(al_cdr(R), Lt, al_cons(al_car(R), Acc));
            false -> R_1 = xa_air_ra_nat_asc(al_cdr(Xs), Lt, al_car(Xs), [al_car(Xs)]),
            xa_air_ra_nat_runs(al_cdr(R_1), Lt, al_cons(lists:reverse(al_car(R_1)), Acc))
        end
    end.

%% Collects an ascending run of pairs by integer `car` from `xs` after car `prev`, reversed in `acc`;
%% returns `(reversed-run . rest)`.
xa_air_ra_csort_asc(Xs, Prev, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (al_car(al_car(Xs)) < Prev)) of
        true -> al_cons(Acc, Xs);
        false -> xa_air_ra_csort_asc(al_cdr(Xs), al_car(al_car(Xs)), al_cons(al_car(Xs), Acc))
    end.

%% Collects a strictly descending run of pairs by integer `car` (accumulated ascending); returns `(run . rest)`.
xa_air_ra_csort_desc(Xs, Prev, Acc) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso (al_car(al_car(Xs)) < Prev)) of
        true -> xa_air_ra_csort_desc(al_cdr(Xs), al_car(al_car(Xs)), al_cons(al_car(Xs), Acc));
        false -> al_cons(Acc, Xs)
    end.

%% Natural runs of a pair list by integer `car`, each ascending, in order.
xa_air_ra_csort_runs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_cdr(Xs)) andalso (al_car(al_car(al_cdr(Xs))) < al_car(al_car(Xs)))) of
            true -> R = xa_air_ra_csort_desc(al_cdr(Xs), al_car(al_car(Xs)), [al_car(Xs)]),
            xa_air_ra_csort_runs(al_cdr(R), al_cons(al_car(R), Acc));
            false -> R_1 = xa_air_ra_csort_asc(al_cdr(Xs), al_car(al_car(Xs)), [al_car(Xs)]),
            xa_air_ra_csort_runs(al_cdr(R_1), al_cons(lists:reverse(al_car(R_1)), Acc))
        end
    end.

%% Stable merge of two pair lists ascending by integer `car` (ties keep `a` first).
xa_air_ra_csort_merge(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(al_car(B)) < al_car(al_car(A))) of
                true -> xa_air_ra_csort_merge(A, al_cdr(B), al_cons(al_car(B), Acc));
                false -> xa_air_ra_csort_merge(al_cdr(A), B, al_cons(al_car(A), Acc))
            end
        end
    end.

%% One pairwise merge pass over the runs.
xa_air_ra_csort_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_air_ra_csort_pass(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_air_ra_csort_merge(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Merges the runs until one remains.
xa_air_ra_csort_outer(Runs) ->
    case al_null(al_cdr(Runs)) of
        true -> al_car(Runs);
        false -> xa_air_ra_csort_outer(xa_air_ra_csort_pass(Runs, nil))
    end.

%% Stable natural merge sort of pairs by integer `car`, specialized (no comparator call) for the interval walk's
%% vid-keyed hint events.
xa_air_ra_sort_car(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xa_air_ra_csort_outer(xa_air_ra_csort_runs(Xs, nil))
    end.

%% Drops the leading events of `vid`.
xa_air_ra_ev_drop_eq(Evs, Vid) ->
    case ((is_list(Evs) andalso Evs =/= []) andalso (al_car(al_car(Evs)) =:= Vid)) of
        true -> xa_air_ra_ev_drop_eq(al_cdr(Evs), Vid);
        false -> Evs
    end.

%% Value of the first leading event of `vid`, or nil.
xa_air_ra_ev_first(Evs, Vid) ->
    case ((is_list(Evs) andalso Evs =/= []) andalso (al_car(al_car(Evs)) =:= Vid)) of
        true -> al_cdr(al_car(Evs));
        false -> nil
    end.

%% Folds the leading tied-hint events of `vid` in program order: `(vid . src)` (a tied def) sets the hint, `(vid src)`
%% (a pure copy) sets it only while unset.
xa_air_ra_ev_tied(Evs, Vid, Acc) ->
    case ((is_list(Evs) andalso Evs =/= []) andalso (al_car(al_car(Evs)) =:= Vid)) of
        true ->
            X = al_cdr(al_car(Evs)),
            xa_air_ra_ev_tied(
                al_cdr(Evs),
                Vid,
                case (is_list(X) andalso X =/= []) of
                    true ->
                        case (Acc =:= nil orelse Acc =:= []) of
                            true -> al_car(X);
                            false -> Acc
                        end;
                    false -> X
                end
            );
        false -> Acc
    end.

%% Folds the leading partner events of `vid` in program order into a list of distinct partners (newest first).
xa_air_ra_ev_uniq(Evs, Vid, Acc) ->
    case ((is_list(Evs) andalso Evs =/= []) andalso (al_car(al_car(Evs)) =:= Vid)) of
        true -> xa_air_ra_ev_uniq(al_cdr(Evs), Vid, xa_air_ra_add_unique(al_cdr(al_car(Evs)), Acc));
        false -> Acc
    end.

%% Stable, polymorphic tail-recursive natural merge sort parameterized by a checked comparator (adjacent natural runs
%% merge pairwise until one remains).
% -spec xa_air_ra_sort_by(list(A), xa_air_ra_cmp(A)) -> list(A).
xa_air_ra_sort_by(Xs, Lt) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xa_air_ra_msort_outer_by(xa_air_ra_nat_runs(Xs, Lt, nil), Lt)
    end.

%% Merge intervals by (start, vreg ID), keeping the left run first on exact ties. This is the hot merge
%% path; avoid dispatching a comparator closure for each pair of interval heads.
% local
% -spec xa_air_ra_ivsort_merge(list(), list(), list()) -> list().
xa_air_ra_ivsort_merge(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> Av = al_car(A),
            Bv = al_car(B),
            Ap = al_at(Av, 2),
            Bp = al_at(Bv, 2),
            case ((Bp < Ap) orelse ((Bp =:= Ap) andalso (al_at(Bv, 0) < al_at(Av, 0)))) of
                true -> xa_air_ra_ivsort_merge(A, al_cdr(B), al_cons(Bv, Acc));
                false -> xa_air_ra_ivsort_merge(al_cdr(A), B, al_cons(Av, Acc))
            end
        end
    end.

%% Collects an ascending run of intervals (none ordered before its predecessor by (start, vreg ID), the order of
%% xa-air-ra-cmp-iv-start-lt) from `xs` after `prev`, reversed in `acc`; returns `(reversed-run . rest)`.
% local
% -spec xa_air_ra_ivsort_asc(any(), any(), integer(), any()) -> any().
xa_air_ra_ivsort_asc(Xs, Prev, Sp, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Acc, Xs);
        false ->
            X = al_car(Xs),
            Sx = al_at(X, 2),
            case ((Sx < Sp) orelse ((Sx =:= Sp) andalso (al_at(X, 0) < al_at(Prev, 0)))) of
                true -> al_cons(Acc, Xs);
                false -> xa_air_ra_ivsort_asc(al_cdr(Xs), X, Sx, al_cons(X, Acc))
            end
    end.

%% Collects a strictly descending run of intervals by (start, vreg ID) (accumulated ascending); returns `(run . rest)`.
% local
% -spec xa_air_ra_ivsort_desc(any(), any(), integer(), any()) -> any().
xa_air_ra_ivsort_desc(Xs, Prev, Sp, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Acc, Xs);
        false ->
            X = al_car(Xs),
            Sx = al_at(X, 2),
            case ((Sx < Sp) orelse ((Sx =:= Sp) andalso (al_at(X, 0) < al_at(Prev, 0)))) of
                true -> xa_air_ra_ivsort_desc(al_cdr(Xs), X, Sx, al_cons(X, Acc));
                false -> al_cons(Acc, Xs)
            end
    end.

%% Natural ascending runs of an interval list by (start, vreg ID), in order: xa-air-ra-nat-runs specialized to the
%% interval order so the hot interval sort makes no comparator call per element.
xa_air_ra_ivsort_runs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X0 = al_car(Xs),
            Rest = al_cdr(Xs),
            S0 = al_at(X0, 2),
            case ((is_list(Rest) andalso Rest =/= []) andalso
                al_truthy(begin
                    X1 = al_car(Rest),
                    S1 = al_at(X1, 2),
                    ((S1 < S0) orelse ((S1 =:= S0) andalso (al_at(X1, 0) < al_at(X0, 0))))
                end)) of
                true ->
                    R = xa_air_ra_ivsort_desc(Rest, X0, S0, [X0]),
                    xa_air_ra_ivsort_runs(al_cdr(R), al_cons(al_car(R), Acc));
                false ->
                    R_1 = xa_air_ra_ivsort_asc(Rest, X0, S0, [X0]),
                    xa_air_ra_ivsort_runs(al_cdr(R_1), al_cons(lists:reverse(al_car(R_1)), Acc))
            end
    end.

%% Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
% -spec xa_air_ra_msort_pass(list(), any(), list()) -> list().
xa_air_ra_msort_pass(Runs, CmpKind, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> A = al_car(Runs),
            Tail = al_cdr(Runs),
            B = al_car(Tail),
            Ab = case (CmpKind =:= 'iv-start') of
                true -> xa_air_ra_ivsort_merge(A, B, nil);
                false -> xa_air_ra_msort_merge(A, B, CmpKind, nil)
            end,
            xa_air_ra_msort_pass(al_cdr(Tail), CmpKind, al_cons(Ab, Acc))
        end
    end.

%% Repeatedly merges runs until a single fully sorted list remains.
% -spec xa_air_ra_msort_outer(list(), any()) -> list().
xa_air_ra_msort_outer(Runs, CmpKind) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_air_ra_msort_outer(xa_air_ra_msort_pass(Runs, CmpKind, nil), CmpKind)
        end
    end.

%% Stable, tail-recursive bottom-up merge sort used to order intervals and integer sets.
% -spec xa_air_ra_sort(list(), any()) -> list().
xa_air_ra_sort(Xs, CmpKind) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> case (CmpKind =:= int) of
            true -> xa_air_ra_sort_by(Xs, fun xa_air_ra_cmp_int_lt/2);
            false -> case (CmpKind =:= 'iv-start') of
                true -> xa_air_ra_msort_outer(xa_air_ra_ivsort_runs(Xs, nil), CmpKind);
                false -> case (CmpKind =:= 'pair-car-int') of
                    true -> xa_air_ra_sort_by(Xs, fun xa_air_ra_cmp_pair_car_lt/2);
                    false -> case (CmpKind =:= str) of
                        true -> xa_air_ra_sort_by(Xs, fun xa_air_ra_cmp_str_lt/2);
                        false -> xa_air_ra_msort_outer(xa_air_ra_msort_wrap(Xs, nil), CmpKind)
                    end
                end
            end
        end
    end.

%% Collapses adjacent duplicate integers in an already-sorted list.
% -spec xa_air_ra_dedup_sorted_int_loop(xa_air_ra_iset(), integer(), boolean(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_dedup_sorted_int_loop(Xs, Prev, HasPrev, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (al_truthy(HasPrev) andalso (X =:= Prev)) of
                true -> xa_air_ra_dedup_sorted_int_loop(al_cdr(Xs), Prev, HasPrev, Acc);
                false -> xa_air_ra_dedup_sorted_int_loop(al_cdr(Xs), X, true, al_cons(X, Acc))
            end
    end.

%% Collects an ascending (non-decreasing) integer run from `xs` after `prev`, reversed in `acc`; returns
%% `(reversed-run . rest)`.
xa_air_ra_isort_asc(Xs, Prev, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (al_car(Xs) < Prev)) of
        true -> al_cons(Acc, Xs);
        false -> xa_air_ra_isort_asc(al_cdr(Xs), al_car(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Collects a strictly descending integer run (accumulated ascending); returns `(run . rest)`.
xa_air_ra_isort_desc(Xs, Prev, Acc) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso (al_car(Xs) < Prev)) of
        true -> xa_air_ra_isort_desc(al_cdr(Xs), al_car(Xs), al_cons(al_car(Xs), Acc));
        false -> al_cons(Acc, Xs)
    end.

%% Natural ascending runs of an integer list, in order.
xa_air_ra_isort_runs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_cdr(Xs)) andalso (al_car(al_cdr(Xs)) < al_car(Xs))) of
            true -> R = xa_air_ra_isort_desc(al_cdr(Xs), al_car(Xs), [al_car(Xs)]),
            xa_air_ra_isort_runs(al_cdr(R), al_cons(al_car(R), Acc));
            false -> R_1 = xa_air_ra_isort_asc(al_cdr(Xs), al_car(Xs), [al_car(Xs)]),
            xa_air_ra_isort_runs(al_cdr(R_1), al_cons(lists:reverse(al_car(R_1)), Acc))
        end
    end.

%% Merge of two ascending integer lists.
xa_air_ra_isort_merge(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(B) < al_car(A)) of
                true -> xa_air_ra_isort_merge(A, al_cdr(B), al_cons(al_car(B), Acc));
                false -> xa_air_ra_isort_merge(al_cdr(A), B, al_cons(al_car(A), Acc))
            end
        end
    end.

%% One pairwise merge pass over integer runs.
xa_air_ra_isort_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_air_ra_isort_pass(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_air_ra_isort_merge(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Merges integer runs until one remains.
xa_air_ra_isort_outer(Runs) ->
    case al_null(al_cdr(Runs)) of
        true -> al_car(Runs);
        false -> xa_air_ra_isort_outer(xa_air_ra_isort_pass(Runs, nil))
    end.

%% Ascending natural merge sort of an integer list, specialized (no comparator call) for vreg sets.
xa_air_ra_isort(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xa_air_ra_isort_outer(xa_air_ra_isort_runs(Xs, nil))
    end.

%% Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
% -spec xa_air_ra_iset_from_list(xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_iset_from_list(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> xa_air_ra_dedup_sorted_int_loop(xa_air_ra_isort(Xs), 0, nil, nil)
    end.

%% Iterative tail-recursive skew min-heap: node = (vec key val left right)
%% Min-heap ordering comparator breaking key ties deterministically on numeric values.
% -spec xa_air_ra_heap_lt(integer(), any(), integer(), any()) -> boolean().
xa_air_ra_heap_lt(K1, V1, K2, V2) ->
    case (K1 =:= K2) of
        true ->
            case (is_number(V1) andalso is_number(V2)) of
                true -> (V1 < V2);
                false -> nil
            end;
        false -> (K1 < K2)
    end.

%% Rebuilds skew-heap nodes along the merge spine while swapping children to preserve amortized balance.
% -spec xa_air_ra_heap_up(any(), list()) -> any().
xa_air_ra_heap_up(Acc, Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Fr = al_car(Stk),
            xa_air_ra_heap_up(al_vec([al_at(Fr, 0), al_at(Fr, 1), Acc, al_at(Fr, 2)]), al_cdr(Stk))
    end.

%% Iteratively descends the right spines of two skew heaps onto an explicit continuation stack.
% -spec xa_air_ra_heap_down(any(), any(), list()) -> any().
xa_air_ra_heap_down(H1, H2, Stk) ->
    case (H1 =:= nil orelse H1 =:= []) of
        true -> xa_air_ra_heap_up(H2, Stk);
        false -> case (H2 =:= nil orelse H2 =:= []) of
            true -> xa_air_ra_heap_up(H1, Stk);
            false -> case al_truthy(xa_air_ra_heap_lt(al_at(H1, 0), al_at(H1, 1), al_at(H2, 0), al_at(H2, 1))) of
                true -> xa_air_ra_heap_down(
                    al_at(H1, 3),
                    H2,
                    al_cons(al_vec([al_at(H1, 0), al_at(H1, 1), al_at(H1, 2)]), Stk)
                );
                false -> xa_air_ra_heap_down(
                    H1,
                    al_at(H2, 3),
                    al_cons(al_vec([al_at(H2, 0), al_at(H2, 1), al_at(H2, 2)]), Stk)
                )
            end
        end
    end.

%% Merges two skew min-heaps in amortized O(log n) for spill-slot expiration and recycling.
xa_air_ra_heap_merge(H1, H2) ->
    case (H1 =:= nil orelse H1 =:= []) of
        true -> H2;
        false -> case (H2 =:= nil orelse H2 =:= []) of
            true -> H1;
            false -> xa_air_ra_heap_down(H1, H2, nil)
        end
    end.

%% Inserts a `(key, val)` entry into the skew min-heap by merging a singleton node.
% -spec xa_air_ra_heap_push(any(), integer(), any()) -> list().
xa_air_ra_heap_push(H, K, V) ->
    xa_air_ra_heap_merge(H, al_vec([K, V, nil, nil])).

%% Reads the minimum key at the root of a non-empty skew min-heap.
% -spec xa_air_ra_heap_min_key(list()) -> integer().
xa_air_ra_heap_min_key(H) ->
    al_at(H, 0).

%% Reads the payload value associated with the root of a non-empty skew min-heap.
% -spec xa_air_ra_heap_min_val(list()) -> any().
xa_air_ra_heap_min_val(H) ->
    al_at(H, 1).

%% Removes the minimum root node by merging its left and right sub-heaps.
% -spec xa_air_ra_heap_pop(list()) -> any().
xa_air_ra_heap_pop(H) ->
    xa_air_ra_heap_merge(al_at(H, 2), al_at(H, 3)).

%% Binary search on sorted int vector: returns t iff any x in v satisfies lo < x < hi
% -spec xa_air_ra_vec_any_between_loop(xa_air_ra_int_vec(), integer(), integer(), integer(), integer()) -> boolean().
xa_air_ra_vec_any_between_loop(V, Lo, Hi, L, R) ->
    case (L > R) of
        true -> nil;
        false ->
            Mid = (al_wrap((L + R)) bsr 1),
            X = al_at(V, Mid),
            case (X =< Lo) of
                true -> xa_air_ra_vec_any_between_loop(V, Lo, Hi, al_wrap((Mid + 1)), R);
                false -> case (X >= Hi) of
                    true -> xa_air_ra_vec_any_between_loop(V, Lo, Hi, L, al_wrap((Mid - 1)));
                    false -> true
                end
            end
    end.

%% Entry point checking via binary search whether any sorted position lies strictly inside `(lo, hi)`.
%% Used to detect safepoint, call, and register-clobber crossings over a live interval.
% -spec xa_air_ra_vec_any_between_p(any(), integer(), integer()) -> boolean().
xa_air_ra_vec_any_between_p(V, Lo, Hi) ->
    case ((V =:= nil orelse V =:= []) orelse (al_len(V) =:= 0) orelse (al_wrap((Lo + 1)) >= Hi)) of
        true -> nil;
        false -> xa_air_ra_vec_any_between_loop(V, Lo, Hi, 0, al_wrap((al_len(V) - 1)))
    end.

%% Binary search over sorted int vector index range [l, r): index of the first element strictly greater than `x`
%% (`r` when none is).
% -spec xa_air_ra_vec_first_gt(xa_air_ra_int_vec(), integer(), integer(), integer()) -> integer().
xa_air_ra_vec_first_gt(V, X, L, R) ->
    case (L >= R) of
        true -> L;
        false ->
            Mid = (al_wrap((L + R)) bsr 1),
            case (al_at(V, Mid) =< X) of
                true -> xa_air_ra_vec_first_gt(V, X, al_wrap((Mid + 1)), R);
                false -> xa_air_ra_vec_first_gt(V, X, L, Mid)
            end
    end.

%% Membership test on a sorted int vector (nil or empty vectors contain nothing).
% -spec xa_air_ra_vec_has_p(any(), integer()) -> boolean().
xa_air_ra_vec_has_p(V, X) ->
    case ((V =:= nil orelse V =:= []) orelse (al_len(V) =:= 0)) of
        true -> nil;
        false ->
            K = xa_air_ra_vec_first_gt(V, al_wrap((X - 1)), 0, al_len(V)),
            ((K < al_len(V)) andalso (al_at(V, K) =:= X))
    end.

%% Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools, plus the
%% register numbering the linear scan works in (slots 23..27: index -> name vector, name -> index map, caller-saved
%% mask, and the nine candidate pools as index lists with their masks, see xa-air-ra-lx-cand-code).
% -spec xa_air_ra_mk_target(string(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), xa_air_ra_reg_list(), integer(), xa_air_ra_reg_list(), xa_air_ra_reg_list()) -> list().
xa_air_ra_mk_target(Name, Root, Rawsave, Scratch, Fp, Fpsave, Pinned, Reserved, StackAlign, Args, Rets) ->
    Names = xa_append_fast(Root, xa_append_fast(Rawsave, xa_append_fast(Scratch, xa_append_fast(Fp, Fpsave)))),
    _Lim = case (xa_list_len(Names) > 60) of
        true -> error(("air-ra: more than 60 allocatable registers on " ++ Name));
        false -> nil
    end,
    IdxM = xa_air_ra_map_from_list(Names),
    Pools = [
        Root,
        xa_append_fast(Scratch, Root),
        Rawsave,
        xa_append_fast(Rawsave, Root),
        xa_append_fast(Scratch, Rawsave),
        xa_append_fast(xa_append_fast(Scratch, Rawsave), Root),
        Fpsave,
        xa_append_fast(Fp, Fpsave),
        Fp
    ],
    Ipools = xa_air_ra_tgt_idx_pools(Pools, IdxM, nil),
    al_vec([
        'ra-target',
        Name,
        Root,
        Rawsave,
        Scratch,
        Fp,
        Fpsave,
        Pinned,
        Reserved,
        StackAlign,
        Args,
        Rets,
        xa_air_ra_map_from_list(Root),
        xa_air_ra_map_from_list(Rawsave),
        xa_air_ra_map_from_list(Scratch),
        xa_air_ra_map_from_list(Fp),
        xa_air_ra_map_from_list(Fpsave),
        xa_air_ra_map_from_list(Pinned),
        xa_air_ra_map_from_list(Reserved),
        xa_append_fast(Scratch, Root),
        xa_append_fast(Scratch, Rawsave),
        xa_append_fast(Fp, Fpsave),
        xa_append_fast(Scratch, Fp),
        xa_air_list_to_vec(Names),
        IdxM,
        xa_air_ra_tgt_idx_mask(xa_append_fast(Scratch, Fp), IdxM, 0),
        xa_air_list_to_vec(Ipools),
        xa_air_list_to_vec(xa_air_ra_tgt_pool_masks(Ipools, nil))
    ]).

%% Register indices of every name list in `pools`, in order (names outside the numbering are dropped).
xa_air_ra_tgt_idx_pools(Pools, IdxM, Acc) ->
    case (Pools =:= nil orelse Pools =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_tgt_idx_pools(
                al_cdr(Pools),
                IdxM,
                al_cons(xa_air_ra_tgt_idx_list(al_car(Pools), IdxM, nil), Acc)
            )
    end.

%% Register indices of a name list, in order.
xa_air_ra_tgt_idx_list(Regs, IdxM, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I = maps:get(al_car(Regs), IdxM, nil),
            xa_air_ra_tgt_idx_list(
                al_cdr(Regs),
                IdxM,
                case (I =:= nil orelse I =:= []) of
                    true -> Acc;
                    false -> al_cons(I, Acc)
                end
            )
    end.

%% Fixnum register mask of a name list.
xa_air_ra_tgt_idx_mask(Regs, IdxM, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false ->
            I = maps:get(al_car(Regs), IdxM, nil),
            xa_air_ra_tgt_idx_mask(
                al_cdr(Regs),
                IdxM,
                case (I =:= nil orelse I =:= []) of
                    true -> Acc;
                    false -> (Acc bor al_wrap((1 bsl (I band 63))))
                end
            )
    end.

%% Fixnum masks of index lists.
xa_air_ra_tgt_pool_masks(Ipools, Acc) ->
    case (Ipools =:= nil orelse Ipools =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_tgt_pool_masks(al_cdr(Ipools), al_cons(xa_air_ra_idx_list_mask(al_car(Ipools), 0), Acc))
    end.

%% Fixnum mask of a register index list.
xa_air_ra_idx_list_mask(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_ra_idx_list_mask(al_cdr(Xs), (Acc bor al_wrap((1 bsl (al_car(Xs) band 63)))))
    end.

%% Accessor for the target architecture name (e.g. `"x86-64"` or `"aarch64"`).
% -spec xa_air_ra_tgt_name(list()) -> string().
xa_air_ra_tgt_name(Tgt) ->
    al_at(Tgt, 1).

%% Accessor for callee-saved GPRs scanned as GC roots across safepoints.
% -spec xa_air_ra_tgt_root(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_root(Tgt) ->
    al_at(Tgt, 2).

%% Accessor for callee-saved GPRs reserved for raw non-GC integers across calls/safepoints.
% -spec xa_air_ra_tgt_rawsave(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_rawsave(Tgt) ->
    al_at(Tgt, 3).

%% Accessor for caller-saved GPRs clobbered across calls and safepoints.
% -spec xa_air_ra_tgt_scratch(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_scratch(Tgt) ->
    al_at(Tgt, 4).

%% Accessor for caller-saved FP/SIMD registers clobbered across calls and safepoints.
% -spec xa_air_ra_tgt_fp(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_fp(Tgt) ->
    al_at(Tgt, 5).

%% Accessor for callee-saved FP registers preserved across calls and safepoints.
% -spec xa_air_ra_tgt_fpsave(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_fpsave(Tgt) ->
    al_at(Tgt, 6).

%% Accessor for ABI/runtime-pinned registers (e.g. heap/frame/stack pointers) never allocatable.
% -spec xa_air_ra_tgt_pinned(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_pinned(Tgt) ->
    al_at(Tgt, 7).

%% Accessor for dedicated scratch registers reserved for parallel-copy cycle breaking and fixups.
% -spec xa_air_ra_tgt_reserved(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_reserved(Tgt) ->
    al_at(Tgt, 8).

%% Accessor for the target's minimum stack frame alignment in bytes (8 on x86-64, 16 on AArch64).
% -spec xa_air_ra_tgt_stack_align(list()) -> integer().
xa_air_ra_tgt_stack_align(Tgt) ->
    al_at(Tgt, 9).

%% Accessor for the ordered integer ABI argument registers used when lowering call uses.
% -spec xa_air_ra_tgt_args(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_args(Tgt) ->
    al_at(Tgt, 10).

%% Accessor for the ordered integer ABI return registers used when lowering call/ret defs.
% -spec xa_air_ra_tgt_rets(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_rets(Tgt) ->
    al_at(Tgt, 11).

%% Accessor for the pre-concatenated `scratch + root` register pool for non-crossing GC values.
% -spec xa_air_ra_tgt_val_unprot(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_val_unprot(Tgt) ->
    al_at(Tgt, 19).

%% Accessor for the pre-concatenated `scratch + rawsave` register pool for non-crossing raw ints.
% -spec xa_air_ra_tgt_raw_unprot(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_raw_unprot(Tgt) ->
    al_at(Tgt, 20).

%% Accessor for the pre-concatenated `fp + fpsave` register pool for non-crossing FP values.
% -spec xa_air_ra_tgt_fp_unprot(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_fp_unprot(Tgt) ->
    al_at(Tgt, 21).

%% Accessor for the pre-concatenated `scratch + fp` caller-saved register clobber list.
% -spec xa_air_ra_tgt_all_caller(list()) -> xa_air_ra_reg_list().
xa_air_ra_tgt_all_caller(Tgt) ->
    al_at(Tgt, 22).

%% Accessor for the allocatable register names by linear-scan register index (root, rawsave, scratch, fp, fpsave).
% -spec xa_air_ra_tgt_reg_names(list()) -> list().
xa_air_ra_tgt_reg_names(Tgt) ->
    al_at(Tgt, 23).

%% Accessor for the register name -> linear-scan index map.
% -spec xa_air_ra_tgt_reg_idx_map(list()) -> any().
xa_air_ra_tgt_reg_idx_map(Tgt) ->
    al_at(Tgt, 24).

%% Accessor for the fixnum mask of the caller-saved registers (scratch and fp) a call or default safepoint clobbers.
% -spec xa_air_ra_tgt_caller_mask(list()) -> integer().
xa_air_ra_tgt_caller_mask(Tgt) ->
    al_at(Tgt, 25).

%% Accessor for the nine candidate pools as register index lists (see xa-air-ra-lx-cand-code for the numbering).
% -spec xa_air_ra_tgt_idx_pools_vec(list()) -> list().
xa_air_ra_tgt_idx_pools_vec(Tgt) ->
    al_at(Tgt, 26).

%% Accessor for the fixnum masks of the nine candidate pools.
% -spec xa_air_ra_tgt_pool_mask_vec(list()) -> list().
xa_air_ra_tgt_pool_mask_vec(Tgt) ->
    al_at(Tgt, 27).

%% O(1) predicate testing whether a physical register belongs to the target's GC root class.
% -spec xa_air_ra_tgt_is_root_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_root_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 12)).

%% O(1) predicate testing whether a physical register belongs to the callee-saved raw GPR class.
% -spec xa_air_ra_tgt_is_rawsave_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_rawsave_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 13)).

%% O(1) predicate testing whether a physical register belongs to the caller-saved GPR class.
% -spec xa_air_ra_tgt_is_scratch_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_scratch_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 14)).

%% O(1) predicate testing whether a physical register belongs to the caller-saved FP/SIMD class.
% -spec xa_air_ra_tgt_is_fp_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_fp_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 15)).

%% O(1) predicate testing whether a physical register belongs to the callee-saved FP class.
% -spec xa_air_ra_tgt_is_fpsave_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_fpsave_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 16)).

%% O(1) predicate testing whether a physical register is runtime-pinned and forbidden to RA.
% -spec xa_air_ra_tgt_is_pinned_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_pinned_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 17)).

%% O(1) predicate testing whether a physical register is reserved for lowering temporaries.
% -spec xa_air_ra_tgt_is_reserved_p(list(), any()) -> boolean().
xa_air_ra_tgt_is_reserved_p(Tgt, R) ->
    maps:is_key(R, al_at(Tgt, 18)).

%% Classifies a physical register name into its target register class symbol for legality checks.
% -spec xa_air_ra_tgt_reg_class(list(), any()) -> atom().
xa_air_ra_tgt_reg_class(Tgt, R) ->
    case al_truthy(xa_air_ra_tgt_is_root_p(Tgt, R)) of
        true -> root;
        false -> case al_truthy(xa_air_ra_tgt_is_rawsave_p(Tgt, R)) of
            true -> rawsave;
            false -> case al_truthy(xa_air_ra_tgt_is_scratch_p(Tgt, R)) of
                true -> scratch;
                false -> case al_truthy(xa_air_ra_tgt_is_fp_p(Tgt, R)) of
                    true -> fp;
                    false -> case al_truthy(xa_air_ra_tgt_is_fpsave_p(Tgt, R)) of
                        true -> fpsave;
                        false -> case al_truthy(xa_air_ra_tgt_is_pinned_p(Tgt, R)) of
                            true -> pinned;
                            false -> case al_truthy(xa_air_ra_tgt_is_reserved_p(Tgt, R)) of
                                true -> reserved;
                                false -> unknown
                            end
                        end
                    end
                end
            end
        end
    end.

%% Defines the x86-64 target register descriptor (root `rbx/r14/r15`, pinned `r12/r13/rbp/rsp`, reserved `r11`).
xa_air_ra_target_x64() ->
    xa_air_ra_mk_target(
        "x86-64",
        ["rbx", "r14", "r15"],
        nil,
        ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"],
        [
            "xmm0",
            "xmm1",
            "xmm2",
            "xmm3",
            "xmm4",
            "xmm5",
            "xmm6",
            "xmm7",
            "xmm8",
            "xmm9",
            "xmm10",
            "xmm11",
            "xmm12",
            "xmm13",
            "xmm14",
            "xmm15"
        ],
        nil,
        ["r12", "r13", "rbp", "rsp"],
        ["r11"],
        8,
        ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
        ["rax", "rdx", "rcx", "r8"]
    ).

%% Defines the x86-64 r15-pinned-TC descriptor (x86-64 Android: root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`).
xa_air_ra_target_x64_r15() ->
    xa_air_ra_mk_target(
        "x86-64",
        ["rbx", "r14"],
        nil,
        ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"],
        [
            "xmm0",
            "xmm1",
            "xmm2",
            "xmm3",
            "xmm4",
            "xmm5",
            "xmm6",
            "xmm7",
            "xmm8",
            "xmm9",
            "xmm10",
            "xmm11",
            "xmm12",
            "xmm13",
            "xmm14",
            "xmm15"
        ],
        nil,
        ["r12", "r13", "r15", "rbp", "rsp"],
        ["r11"],
        8,
        ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
        ["rax", "rdx", "rcx", "r8"]
    ).

%% Defines the Windows x64 descriptor (root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`, volatile FP `xmm0..xmm5` only).
xa_air_ra_target_win64() ->
    xa_air_ra_mk_target(
        "x86-64",
        ["rbx", "r14"],
        nil,
        ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"],
        ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"],
        nil,
        ["r12", "r13", "r15", "rbp", "rsp"],
        ["r11"],
        8,
        ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
        ["rax", "rdx", "rcx", "r8"]
    ).

%% Select the appropriate x86-64 RA target descriptor for a canonical target descriptor (or nil for default Linux).
xa_air_ra_target_for_x64_td(Td) ->
    case ((not (Td =:= nil orelse Td =:= [])) andalso al_truthy(xa_tgt_win64_abi_p(Td))) of
        true -> xa_air_ra_target_win64();
        false -> case ((not (Td =:= nil orelse Td =:= [])) andalso al_truthy(xa_tgt_tc_r15_p(Td))) of
            true -> xa_air_ra_target_x64_r15();
            false -> xa_air_ra_target_x64()
        end
    end.

%% Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`).
xa_air_ra_target_a64() ->
    xa_air_ra_mk_target(
        "aarch64",
        ["x19", "x20", "x21", "x22"],
        ["x23", "x24", "x25"],
        [
            "x0",
            "x1",
            "x2",
            "x3",
            "x4",
            "x5",
            "x6",
            "x7",
            "x8",
            "x9",
            "x10",
            "x11",
            "x12",
            "x13",
            "x14",
            "x15"
        ],
        [
            "d0",
            "d1",
            "d2",
            "d3",
            "d4",
            "d5",
            "d6",
            "d7",
            "d16",
            "d17",
            "d18",
            "d19",
            "d20",
            "d21",
            "d22",
            "d23",
            "d24",
            "d25",
            "d26",
            "d27",
            "d28",
            "d29"
        ],
        ["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"],
        ["x26", "x27", "x28", "x29", "x30", "sp", "x18"],
        ["x16", "x17"],
        16,
        ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"],
        ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]
    ).

%% vreg: (vec vid name rep-type)
%% Constructs a virtual register record after normalizing its AIR representation type.
xa_air_ra_mk_vreg(Vid, Name, RepType) ->
    al_vec([Vid, Name, xa_air_ra_norm_rep(RepType)]).

%% Accessor for the dense integer virtual register ID.
xa_air_ra_vreg_id(V) ->
    al_at(V, 0).

%% Accessor for the source AIR variable name associated with a vreg.
xa_air_ra_vreg_name(V) ->
    al_at(V, 1).

%% Accessor for the normalized representation string (`"val"`, `"i64"`, `"f64"`, `"ptr"`, `"b1"`, `"simd"`).
xa_air_ra_vreg_rep(V) ->
    al_at(V, 2).

%% use / def operands
%% Constructs an instruction use operand pairing a vreg ID with its register constraint.
xa_air_ra_mk_use(Vid, Constraint) ->
    al_vec([use, Vid, Constraint]).

%% Constructs an instruction def operand pairing a vreg ID with its register/tied/early constraint.
xa_air_ra_mk_def(Vid, Constraint) ->
    al_vec([def, Vid, Constraint]).

%% Accessor for the vreg ID inside a MIR use or def operand.
xa_air_ra_opnd_vid(O) ->
    al_at(O, 1).

%% Accessor for the allocation constraint (`'any`, `'fp`, `'scratch`, `'early`, `(fixed r)`, `(tied i)`) on an operand.
xa_air_ra_opnd_con(O) ->
    al_at(O, 2).

%% minst: (vec op uses defs clobbers flags)
%% flags bitmask: 1=safepoint, 2=call, 4=flag-def, 8=flag-use,
%%                16=arena-enter, 32=arena-exit, 64=catch-enter, 128=catch-exit
xa_air_ra_mk_minst(Op, Uses, Defs, Clobbers, Flags) ->
    al_vec([Op, Uses, Defs, Clobbers, Flags]).

%% Accessor for the MIR instruction opcode string.
xa_air_ra_minst_op(Mi) ->
    al_at(Mi, 0).

%% Accessor for the MIR instruction's list of use operands.
xa_air_ra_minst_uses(Mi) ->
    al_at(Mi, 1).

%% Accessor for the MIR instruction's list of def operands.
xa_air_ra_minst_defs(Mi) ->
    al_at(Mi, 2).

%% Accessor for the list of physical registers explicitly clobbered by a MIR instruction.
xa_air_ra_minst_clobbers(Mi) ->
    al_at(Mi, 3).

%% Accessor for the MIR instruction's effect/control bitmask (safepoint, call, flags, arena, catch).
xa_air_ra_minst_flags(Mi) ->
    al_at(Mi, 4).

%% mblk: (vec bid name cold-p params minsts succs edge-copies handler-p)
%% Constructs a standard (non-handler) MIR basic block with its instructions stored as a vector.
xa_air_ra_mk_mblk(Bid, Name, ColdP, Params, Minsts, Succs, EdgeCopies) ->
    al_vec([Bid, Name, ColdP, Params, xa_air_ra_to_vec(Minsts), Succs, EdgeCopies, nil]).

%% Constructs a MIR basic block with an explicit catch-handler flag for must-spill enforcement.
xa_air_ra_mk_mblk_h(Bid, Name, ColdP, HandlerP, Params, Minsts, Succs, EdgeCopies) ->
    al_vec([
        Bid,
        Name,
        ColdP,
        Params,
        xa_air_ra_to_vec(Minsts),
        Succs,
        EdgeCopies,
        (not (HandlerP =:= nil orelse HandlerP =:= []))
    ]).

%% Constructs a MIR basic block with an explicit catch-handler flag and optional `h.catch.enter` target list
%% `((inst-idx . handler-bid) ...)` so arena-CFG analysis snapshots each handler's entry stack at `h.catch.enter`.
%% Every successor of a block built here is a normal successor; one with abnormal catch edges uses
%% xa-air-ra-mk-mblk-hca.
xa_air_ra_mk_mblk_hc(Bid, Name, ColdP, HandlerP, Params, Minsts, Succs, EdgeCopies, CatchEnters) ->
    case (is_list(CatchEnters) andalso CatchEnters =/= []) of
        true ->
            al_vec([
                Bid,
                Name,
                ColdP,
                Params,
                xa_air_ra_to_vec(Minsts),
                Succs,
                EdgeCopies,
                (not (HandlerP =:= nil orelse HandlerP =:= [])),
                CatchEnters
            ]);
        false ->
            al_vec([
                Bid,
                Name,
                ColdP,
                Params,
                xa_air_ra_to_vec(Minsts),
                Succs,
                EdgeCopies,
                (not (HandlerP =:= nil orelse HandlerP =:= []))
            ])
    end.

%% Constructs a MIR basic block whose normal successors `norm-succs` (ascending, a subset of `succs`) are given
%% explicitly, for hand-built fixtures: `succs` minus `norm-succs` are abnormal catch edges, and slot 9 keeps the
%% normal successors only when some successor is reached solely by such an edge.
xa_air_ra_mk_mblk_hn(Bid, Name, ColdP, HandlerP, Params, Minsts, Succs, NormSuccs, EdgeCopies, CatchEnters) ->
    case (not ((NormSuccs =:= Succs) orelse al_truthy(xa_air_ra_iset_eq_p(NormSuccs, Succs)))) of
        true -> xa_air_ra_mk_mblk_hca(
            Bid,
            Name,
            ColdP,
            HandlerP,
            Params,
            Minsts,
            Succs,
            EdgeCopies,
            CatchEnters,
            NormSuccs
        );
        false -> xa_air_ra_mk_mblk_hc(Bid, Name, ColdP, HandlerP, Params, Minsts, Succs, EdgeCopies, CatchEnters)
    end.

%% Constructs a MIR basic block carrying both `catch-enters` and the exact normal successor list `norm-succs`
%% (excluding abnormal catch-unwind edges) whenever abnormal edges are present on the block.
xa_air_ra_mk_mblk_hca(Bid, Name, ColdP, HandlerP, Params, Minsts, Succs, EdgeCopies, CatchEnters, NormSuccs) ->
    al_vec([
        Bid,
        Name,
        ColdP,
        Params,
        xa_air_ra_to_vec(Minsts),
        Succs,
        EdgeCopies,
        (not (HandlerP =:= nil orelse HandlerP =:= [])),
        CatchEnters,
        NormSuccs
    ]).

%% Accessor for the dense integer block ID.
xa_air_ra_mblk_id(B) ->
    al_at(B, 0).

%% Accessor for the symbolic/string block label name.
xa_air_ra_mblk_name(B) ->
    al_at(B, 1).

%% Accessor for the cold-block attribute used to push slow paths to the end of RPO layout.
xa_air_ra_mblk_cold_p(B) ->
    al_at(B, 2).

%% Accessor for the block's SSA parameter vreg IDs.
xa_air_ra_mblk_params(B) ->
    al_at(B, 3).

%% Accessor for the block's vector of MIR instructions (including its lowered terminator).
xa_air_ra_mblk_minsts(B) ->
    al_at(B, 4).

%% Accessor for the block's sorted successor block IDs (including abnormal catch edges).
xa_air_ra_mblk_succs(B) ->
    al_at(B, 5).

%% Accessor for outgoing SSA block-argument parallel copies `((succ-bid ((dst . src) ...)) ...)`.
xa_air_ra_mblk_edge_copies(B) ->
    al_at(B, 6).

%% Returns true if the block carries the catch-handler flag at index 7.
xa_air_ra_mblk_handler_p(B) ->
    al_at(B, 7).

%% Returns the ascending `((inst-idx . handler-bid) ...)` list of `h.catch.enter` targets in `b`, or nil.
xa_air_ra_mblk_catch_enters(B) ->
    case (al_len(B) > 8) of
        true -> al_at(B, 8);
        false -> nil
    end.

%% Returns true when the block carries an explicit normal-successor list (slot 9) separate from abnormal catch edges.
xa_air_ra_mblk_has_norm_succs_p(B) ->
    (al_len(B) > 9).

%% Returns the block's normal CFG successor IDs (excluding abnormal catch-unwind edges when slot 9 is populated).
xa_air_ra_mblk_norm_succs(B) ->
    case (al_len(B) > 9) of
        true -> al_at(B, 9);
        false -> al_at(B, 5)
    end.

%% mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
%% Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
xa_air_ra_mk_mfn(Name, Vregs, Blks, HasSafepoint, HasCatch, Attrs) ->
    al_vec([
        'ra-mfn',
        Name,
        xa_air_ra_to_vec(Vregs),
        xa_air_ra_to_vec(Blks),
        HasSafepoint,
        HasCatch,
        Attrs
    ]).

%% Accessor for the MIR function name.
xa_air_ra_mfn_name(F) ->
    al_at(F, 1).

%% Accessor for the MIR function's vreg descriptor vector.
xa_air_ra_mfn_vregs(F) ->
    al_at(F, 2).

%% Accessor for the MIR function's MIR basic block vector.
xa_air_ra_mfn_blks(F) ->
    al_at(F, 3).

%% Accessor for whether the function contains any safepoint (forcing a GC-counted frame).
xa_air_ra_mfn_has_safepoint(F) ->
    al_at(F, 4).

%% Accessor for whether the function uses exception catching (forcing full callee-saved preservation).
xa_air_ra_mfn_has_catch(F) ->
    al_at(F, 5).

%% Accessor for the function-level AIR attributes propagated onto the MIR function.
xa_air_ra_mfn_attrs(F) ->
    al_at(F, 6).

%% Canonicalizes AIR value types (including narrow ints, f32/f64, and vector forms) to allocator rep strings.
%% Already-canonical lowercase spellings (the common case) return without allocating a downcased copy.
xa_air_ra_norm_rep(Ty) ->
    case is_list(Ty) of
        true -> case (Ty =:= "val") of
            true -> "val";
            false -> case (Ty =:= "i64") of
                true -> "i64";
                false -> case (Ty =:= "ptr") of
                    true -> "ptr";
                    false -> case (Ty =:= "f64") of
                        true -> "f64";
                        false -> case (Ty =:= "b1") of
                            true -> "b1";
                            false -> xa_air_ra_norm_rep_slow(Ty)
                        end
                    end
                end
            end
        end;
        false -> case is_atom(Ty) of
            true -> xa_air_ra_norm_rep(string:lowercase(symbol_to_string(Ty)));
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso ((al_car(Ty) =:= vec) orelse (al_car(Ty) =:= v))) of
                true -> "simd";
                false -> "val"
            end
        end
    end.

%% Case-insensitive fallback of `xa-air-ra-norm-rep` for string types outside the canonical fast path.
xa_air_ra_norm_rep_slow(Ty) ->
    S = string:lowercase(Ty),
    case (S =:= "val") of
        true -> "val";
        false -> case ((S =:= "i64") orelse (S =:= "i32") orelse (S =:= "i16") orelse (S =:= "i8")) of
            true -> "i64";
            false -> case ((S =:= "f64") orelse (S =:= "f32")) of
                true -> "f64";
                false -> case (S =:= "ptr") of
                    true -> "ptr";
                    false -> case (S =:= "b1") of
                        true -> "b1";
                        false -> case (S =:= "simd") of
                            true -> "simd";
                            false -> "val"
                        end
                    end
                end
            end
        end
    end.

%% Maps a normalized rep string into the allocator's four register/spill classes: `val`, `fp`, `simd`, or `raw-int`.
xa_air_ra_rep_kind(Rep) ->
    Nr = xa_air_ra_norm_rep(Rep),
    case (Nr =:= "val") of
        true -> val;
        false -> case (Nr =:= "f64") of
            true -> fp;
            false -> case (Nr =:= "simd") of
                true -> simd;
                false -> 'raw-int'
            end
        end
    end.

%% Vreg id of AIR variable `nm` in a name table: a name -> id map, or a function value table whose `(vid ty ...)` entries
%% carry the bridge ids (see `xa-air-ra-bridge-vregs-v`); nil when absent.
xa_air_ra_vmap_get(Vmap, Nm) ->
    V = maps:get(Nm, Vmap, nil),
    case (is_list(V) andalso V =/= []) of
        true -> al_car(V);
        false -> V
    end.

%% Representation of vreg `vid` in a rep table: a vector indexed by vreg id, or a vid -> rep map; nil when absent.
xa_air_ra_vrep_get(Vrep, Vid) ->
    case (is_tuple(Vrep) andalso element(1, Vrep) =:= al_vec) of
        true ->
            case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < al_len(Vrep))) of
                true -> al_at(Vrep, Vid);
                false -> nil
            end;
        false -> maps:get(Vid, Vrep, nil)
    end.

%% Bridge vregs for the ordered variables `vars` with no map insert per variable: `(list vmap vrep vregs)` with the same
%% ids as `xa-air-ra-bridge-vregs-loop`, where vrep is the rep vector indexed by vreg id and vmap is `valtbl` itself
%% when its entries already carry every variable's position as their id (a freshly rebuilt table holding exactly the
%% variables), else a name -> id map. Read both through `xa-air-ra-vmap-get` and `xa-air-ra-vrep-get`.
xa_air_ra_bridge_vregs_v(Vars, Valtbl) ->
    R = xa_air_ra_bridge_vregs_scan(Vars, Valtbl, 0, true, nil, nil),
    [
        case (al_truthy(al_at(R, 0)) andalso
            (not (Valtbl =:= nil orelse Valtbl =:= [])) andalso
            (al_len(Valtbl) =:= al_at(R, 1))) of
            true -> Valtbl;
            false -> xa_air_ra_bridge_vmap_loop(Vars, 0, #{})
        end,
        xa_air_list_to_vec(lists:reverse(al_at(R, 2))),
        xa_air_list_to_vec(lists:reverse(al_at(R, 3)))
    ].

%% One pass of `xa-air-ra-bridge-vregs-v`: `(vec ok n reps-rev vregs-rev)`, `ok` while each variable's value-table
%% entry holds its own position as the id.
xa_air_ra_bridge_vregs_scan(Vars, Valtbl, Vid, Ok, Reps, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> al_vec([Ok, Vid, Reps, Acc]);
        false ->
            Nm = al_car(Vars),
            Ent = case (Valtbl =:= nil orelse Valtbl =:= []) of
                true -> nil;
                false -> maps:get(Nm, Valtbl, nil)
            end,
            Ty = al_nth(1, Ent),
            Rep = xa_air_ra_norm_rep(
                case (Ty =:= nil orelse Ty =:= []) of
                    true -> "val";
                    false -> Ty
                end
            ),
            xa_air_ra_bridge_vregs_scan(
                al_cdr(Vars),
                Valtbl,
                al_wrap((Vid + 1)),
                case al_truthy(Ok) of
                    true ->
                        ((is_list(Ent) andalso Ent =/= []) andalso (al_car(Ent) =:= Vid));
                    false -> nil
                end,
                al_cons(Rep, Reps),
                al_cons(al_vec([Vid, Nm, Rep]), Acc)
            )
    end.

%% Name -> vreg id map of the ordered variables `vars` (a later duplicate name keeps the later id).
xa_air_ra_bridge_vmap_loop(Vars, Vid, Vmap) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Vmap;
        false -> xa_air_ra_bridge_vmap_loop(al_cdr(Vars), al_wrap((Vid + 1)), al_put(Vmap, al_car(Vars), Vid))
    end.

%% AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
%% Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
xa_air_ra_bridge_vregs_loop(Vars, Valtbl, Vid, Vmap, VrepM, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [Vmap, VrepM, xa_air_list_to_vec(lists:reverse(Acc))];
        false ->
            Nm = al_car(Vars),
            Ty = al_nth(1, case (Valtbl =:= nil orelse Valtbl =:= []) of
    true -> nil;
    false -> maps:get(Nm, Valtbl, nil)
end),
            Rep = xa_air_ra_norm_rep(
                case (Ty =:= nil orelse Ty =:= []) of
                    true -> "val";
                    false -> Ty
                end
            ),
            xa_air_ra_bridge_vregs_loop(
                al_cdr(Vars),
                Valtbl,
                al_wrap((Vid + 1)),
                al_put(Vmap, Nm, Vid),
                al_put(VrepM, Vid, Rep),
                al_cons(al_vec([Vid, Nm, Rep]), Acc)
            )
    end.

%% Maps every AIR block label name to its dense integer block ID.
xa_air_ra_bridge_blk_map_loop(Blocks, I, N, Bmap) ->
    case (I >= N) of
        true -> Bmap;
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Bname = xa_air_blk_name(Blk),
            xa_air_ra_bridge_blk_map_loop(Blocks, al_wrap((I + 1)), N, al_put(Bmap, Bname, I))
    end.

%% Resolves an AIR block's formal parameter names to their assigned MIR vreg IDs.
xa_air_ra_bridge_param_vids(Params, Vmap, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = xa_air_v_param_name(al_car(Params)),
            Vid = xa_air_ra_vmap_get(Vmap, Nm),
            xa_air_ra_bridge_param_vids(
                al_cdr(Params),
                Vmap,
                case (Vid =:= nil orelse Vid =:= []) of
                    true -> Acc;
                    false -> al_cons(Vid, Acc)
                end
            )
    end.

%% Builds a block-indexed vector of formal parameter vreg ID lists for edge-copy construction.
xa_air_ra_bridge_blk_param_vids_loop(Blocks, I, N, Vmap, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            xa_air_ra_bridge_blk_param_vids_loop(
                Blocks,
                al_wrap((I + 1)),
                N,
                Vmap,
                al_cons(xa_air_ra_bridge_param_vids(xa_air_blk_params(Blk), Vmap, nil), Acc)
            )
    end.

%% Classifies high-level AIR heap/runtime ops that may trigger GC and therefore act as safepoints.
xa_air_ra_bridge_is_h_gc_op_p(Opstr) ->
    ((Opstr =:= "h.cons") orelse
        (Opstr =:= "h.vec.new") orelse
        (Opstr =:= "h.vec.set") orelse
        (Opstr =:= "h.vec.set.reuse") orelse
        (Opstr =:= "h.map.put") orelse
        (Opstr =:= "h.map.put.reuse") orelse
        (Opstr =:= "h.rev.reuse") orelse
        (Opstr =:= "h.str.cat") orelse
        (Opstr =:= "h.struct.new") orelse
        (Opstr =:= "h.clo.new") orelse
        (Opstr =:= "h.f64.box") orelse
        (Opstr =:= "h.add") orelse
        (Opstr =:= "h.sub") orelse
        (Opstr =:= "h.mul") orelse
        (Opstr =:= "h.div") orelse
        (Opstr =:= "h.mod") orelse
        (Opstr =:= "h.equal") orelse
        (Opstr =:= "l.alloc") orelse
        (Opstr =:= "l.alloc.fill") orelse
        (Opstr =:= "h.car") orelse
        (Opstr =:= "h.cdr") orelse
        (Opstr =:= "h.vec.ref") orelse
        (Opstr =:= "h.map.get") orelse
        (Opstr =:= "h.catch.exit")).

%% Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags.
xa_air_ra_bridge_is_flag_def_op_p(Opstr) ->
    ((Opstr =:= "l.add.ovf") orelse
        (Opstr =:= "l.sub.ovf") orelse
        (Opstr =:= "l.mul.ovf") orelse
        (Opstr =:= "l.add.c") orelse
        (Opstr =:= "l.sub.c") orelse
        (Opstr =:= "l.eq") orelse
        (Opstr =:= "l.ne") orelse
        (Opstr =:= "l.lt") orelse
        (Opstr =:= "l.le") orelse
        (Opstr =:= "l.gt") orelse
        (Opstr =:= "l.ge") orelse
        (Opstr =:= "l.ult") orelse
        (Opstr =:= "l.ule") orelse
        (Opstr =:= "l.ugt") orelse
        (Opstr =:= "l.uge") orelse
        (Opstr =:= "l.fcmp") orelse
        (Opstr =:= "h.is") orelse
        (Opstr =:= "h.null?") orelse
        (Opstr =:= "h.lt") orelse
        (Opstr =:= "h.le") orelse
        (Opstr =:= "h.gt") orelse
        (Opstr =:= "h.ge") orelse
        (Opstr =:= "h.eq") orelse
        (Opstr =:= "h.ne")).

%% Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def.
xa_air_ra_bridge_is_x64_2addr_p(Opstr) ->
    ((Opstr =:= "l.add") orelse
        (Opstr =:= "l.sub") orelse
        (Opstr =:= "l.and") orelse
        (Opstr =:= "l.or") orelse
        (Opstr =:= "l.xor") orelse
        (Opstr =:= "l.shl") orelse
        (Opstr =:= "l.shr") orelse
        (Opstr =:= "l.sar") orelse
        (Opstr =:= "l.add.ovf") orelse
        (Opstr =:= "l.sub.ovf") orelse
        (Opstr =:= "h.fx.add") orelse
        (Opstr =:= "h.fx.sub") orelse
        (Opstr =:= "h.fx.and") orelse
        (Opstr =:= "h.fx.or") orelse
        (Opstr =:= "h.fx.xor") orelse
        (Opstr =:= "l.fadd") orelse
        (Opstr =:= "l.fsub") orelse
        (Opstr =:= "l.fmul") orelse
        (Opstr =:= "l.fdiv")).

%% Resolves an AIR instruction's destination names to their MIR vreg IDs.
xa_air_ra_bridge_dst_vids(Dsts, Vmap, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = xa_air_ra_vmap_get(Vmap, xa_air_v_dst_name(al_car(Dsts))),
            xa_air_ra_bridge_dst_vids(
                al_cdr(Dsts),
                Vmap,
                case (Vid =:= nil orelse Vid =:= []) of
                    true -> Acc;
                    false -> al_cons(Vid, Acc)
                end
            )
    end.

%% Build uses preserving raw argument positions!
%% For calls: handles closure arg0 (`clo-reg`) + separate GPR vs FP arg register indices.
xa_air_ra_bridge_build_uses_raw(RawArgs, RawIdx, Vmap, VrepM, Opstr, Target, CallP, CloCallP, X64P, Gidx, Fidx, Acc) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(RawArgs),
            case (not (xa_air_v_op_tag(A) =:= var)) of
                true ->
                    xa_air_ra_bridge_build_uses_raw(
                        al_cdr(RawArgs),
                        al_wrap((RawIdx + 1)),
                        Vmap,
                        VrepM,
                        Opstr,
                        Target,
                        CallP,
                        CloCallP,
                        X64P,
                        Gidx,
                        Fidx,
                        Acc
                    );
                false ->
                    Vid = xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(A)),
                    case (Vid =:= nil orelse Vid =:= []) of
                        true ->
                            xa_air_ra_bridge_build_uses_raw(
                                al_cdr(RawArgs),
                                al_wrap((RawIdx + 1)),
                                Vmap,
                                VrepM,
                                Opstr,
                                Target,
                                CallP,
                                CloCallP,
                                X64P,
                                Gidx,
                                Fidx,
                                Acc
                            );
                        false ->
                            Rep0 = xa_air_ra_vrep_get(VrepM, Vid),
                            Rep = case (Rep0 =:= nil orelse Rep0 =:= []) of
                                true -> "val";
                                false -> Rep0
                            end,
                            Rk = xa_air_ra_rep_kind(Rep),
                            Targs = xa_air_ra_tgt_args(Target),
                            Tfp = xa_air_ra_tgt_fp(Target),
                            CloReg = case al_truthy(X64P) of
                                true -> "r10";
                                false -> "x9"
                            end,
                            SdivP = ((Opstr =:= "l.sdiv") orelse
                                (Opstr =:= "l.udiv") orelse
                                (Opstr =:= "l.srem") orelse
                                (Opstr =:= "l.urem")),
                            MulhP = ((Opstr =:= "l.mulh") orelse (Opstr =:= "l.umulh")),
                            ShiftP = ((Opstr =:= "l.shl") orelse (Opstr =:= "l.shr") orelse (Opstr =:= "l.sar")),
                            Con = case (al_truthy(CloCallP) andalso (RawIdx =:= 0)) of
                                true -> [fixed, CloReg];
                                false -> case al_truthy(CallP) of
                                    true -> case (Rk =:= fp) of
                                        true -> case (Fidx < 8) of
                                            true -> [fixed, al_nth(Fidx, Tfp)];
                                            false -> fp
                                        end;
                                        false -> case (Rk =:= simd) of
                                            true -> fp;
                                            false -> case (Gidx < xa_list_len(Targs)) of
                                                true -> [fixed, al_nth(Gidx, Targs)];
                                                false -> any
                                            end
                                        end
                                    end;
                                    false -> case (al_truthy(X64P) andalso (al_truthy(SdivP) orelse al_truthy(MulhP)) andalso (RawIdx =:= 0)) of
                                        true -> [fixed, "rax"];
                                        false -> case (al_truthy(X64P) andalso al_truthy(SdivP) andalso (RawIdx =:= 1)) of
                                            true -> scratch;
                                            false -> case (al_truthy(X64P) andalso al_truthy(ShiftP) andalso (RawIdx =:= 1)) of
                                                true -> [fixed, "rcx"];
                                                false -> case ((Rk =:= fp) orelse (Rk =:= simd)) of
                                                    true -> fp;
                                                    false -> any
                                                end
                                            end
                                        end
                                    end
                                end
                            end,
                            Gidx1 = case (al_truthy(CallP) andalso
                                (not (al_truthy(CloCallP) andalso (RawIdx =:= 0))) andalso
                                (not (Rk =:= fp)) andalso
                                (not (Rk =:= simd))) of
                                true -> al_wrap((Gidx + 1));
                                false -> Gidx
                            end,
                            Fidx1 = case (al_truthy(CallP) andalso (Rk =:= fp)) of
                                true -> al_wrap((Fidx + 1));
                                false -> Fidx
                            end,
                            xa_air_ra_bridge_build_uses_raw(
                                al_cdr(RawArgs),
                                al_wrap((RawIdx + 1)),
                                Vmap,
                                VrepM,
                                Opstr,
                                Target,
                                CallP,
                                CloCallP,
                                X64P,
                                Gidx1,
                                Fidx1,
                                al_cons(xa_air_ra_mk_use(Vid, Con), Acc)
                            )
                    end
            end
    end.

%% Build defs separating GPR vs FP return regs and checking raw arg0 for tied0
xa_air_ra_bridge_build_defs(Dvids, Idx, VrepM, Opstr, Target, CallP, RetP, Tied0Ok, X64P, Gidx, Fidx, Acc) ->
    case (Dvids =:= nil orelse Dvids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Dvids),
            Rep0 = xa_air_ra_vrep_get(VrepM, Vid),
            Rep = case (Rep0 =:= nil orelse Rep0 =:= []) of
                true -> "val";
                false -> Rep0
            end,
            Rk = xa_air_ra_rep_kind(Rep),
            Trets = xa_air_ra_tgt_rets(Target),
            Tfp = xa_air_ra_tgt_fp(Target),
            SdivP = ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.udiv")),
            SremP = ((Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")),
            MulhP = ((Opstr =:= "l.mulh") orelse (Opstr =:= "l.umulh")),
            Con = case ((Idx =:= 0) andalso al_truthy(X64P) andalso al_truthy(SdivP)) of
                true -> [fixed, "rax"];
                false -> case ((Idx =:= 0) andalso al_truthy(X64P) andalso (al_truthy(SremP) orelse al_truthy(MulhP))) of
                    true -> [fixed, "rdx"];
                    false -> case ((Idx =:= 0) andalso al_truthy(Tied0Ok)) of
                        true -> [tied, 0];
                        false -> case (al_truthy(CallP) orelse al_truthy(RetP)) of
                            true -> case (Rk =:= fp) of
                                true -> case (Fidx < 8) of
                                    true -> [fixed, al_nth(Fidx, Tfp)];
                                    false -> fp
                                end;
                                false -> case (Rk =:= simd) of
                                    true -> fp;
                                    false -> case (Gidx < xa_list_len(Trets)) of
                                        true -> [fixed, al_nth(Gidx, Trets)];
                                        false -> any
                                    end
                                end
                            end;
                            false -> case ((Rk =:= fp) orelse (Rk =:= simd)) of
                                true -> fp;
                                false -> any
                            end
                        end
                    end
                end
            end,
            Gidx1 = case ((al_truthy(CallP) orelse al_truthy(RetP)) andalso
                (not (Rk =:= fp)) andalso
                (not (Rk =:= simd))) of
                true -> al_wrap((Gidx + 1));
                false -> Gidx
            end,
            Fidx1 = case ((al_truthy(CallP) orelse al_truthy(RetP)) andalso (Rk =:= fp)) of
                true -> al_wrap((Fidx + 1));
                false -> Fidx
            end,
            xa_air_ra_bridge_build_defs(
                al_cdr(Dvids),
                al_wrap((Idx + 1)),
                VrepM,
                Opstr,
                Target,
                CallP,
                RetP,
                Tied0Ok,
                X64P,
                Gidx1,
                Fidx1,
                al_cons(xa_air_ra_mk_def(Vid, Con), Acc)
            )
    end.

%% Checks whether raw argument 0 is a variable operand so x86-64 two-address ops can legally tie def0 to use0.
xa_air_ra_bridge_raw_arg0_var_p(RawArgs) ->
    ((is_list(RawArgs) andalso RawArgs =/= []) andalso (xa_air_v_op_tag(al_car(RawArgs)) =:= var)).

%% Lowers one AIR instruction into a MIR instruction with ABI constraints, clobber sets, and effect flags.
xa_air_ra_bridge_inst(Ins, Vmap, VrepM, Target) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    X64P = (xa_air_ra_tgt_name(Target) =:= "x86-64"),
    RawArgs = xa_air_inst_args(Ins),
    DefVids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(Ins), Vmap, nil),
    Attrs = xa_air_inst_attrs(Ins),
    CallP = xa_air_v_any_call_op_p(Opstr),
    ExtCallP = (Opstr =:= "call.ext"),
    ExtRawP = (Opstr =:= "call.ext.raw"),
    CloCallP = ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")),
    NgAttr = xa_air_v_get_attr(Attrs, "nogc"),
    Aeres = xa_air_v_attr_eff_mask(Attrs, 0, nil),
    NogcCallP = case ExtRawP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Opstr =:= "call.rt") andalso
                (not (NgAttr =:= nil orelse NgAttr =:= [])) andalso
                (not al_null(al_cdr(NgAttr))) andalso
                ((al_cdr(Aeres) band 28) =:= 0) andalso
                al_null(xa_air_v_has_attr_p(Attrs, "safepoint")))
    end,
    ArenaEnterP = (Opstr =:= "h.arena.enter"),
    ArenaExitP = (Opstr =:= "h.arena.exit"),
    CatchEnterP = (Opstr =:= "h.catch.enter"),
    CatchExitP = (Opstr =:= "h.catch.exit"),
    SafepointP = case case al_truthy(CallP) of true -> (not al_truthy(NogcCallP)); false -> nil end of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case ArenaExitP of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case CatchEnterP of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            case CatchExitP of
                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                _ ->
                                    xa_air_ra_bridge_is_h_gc_op_p(Opstr)
                            end
                    end
            end
    end,
    FlagDefP = xa_air_ra_bridge_is_flag_def_op_p(Opstr),
    FlagUseP = (Opstr =:= "l.select"),
    F0 = case al_truthy(SafepointP) of
        true -> 1;
        false -> 0
    end,
    F1 = case al_truthy(CallP) of
        true -> (F0 bor 2);
        false -> F0
    end,
    F2 = case al_truthy(FlagDefP) of
        true -> (F1 bor 4);
        false -> F1
    end,
    F3 = case al_truthy(FlagUseP) of
        true -> (F2 bor 8);
        false -> F2
    end,
    F4 = case al_truthy(ArenaEnterP) of
        true -> (F3 bor 16);
        false -> F3
    end,
    F5 = case al_truthy(ArenaExitP) of
        true -> (F4 bor 32);
        false -> F4
    end,
    F6 = case al_truthy(CatchEnterP) of
        true -> (F5 bor 64);
        false -> F5
    end,
    Flags = case al_truthy(CatchExitP) of
        true -> (F6 bor 128);
        false -> F6
    end,
    SdivP = ((Opstr =:= "l.sdiv") orelse
        (Opstr =:= "l.udiv") orelse
        (Opstr =:= "l.srem") orelse
        (Opstr =:= "l.urem")),
    MulClobP = ((Opstr =:= "l.mulh") orelse
        (Opstr =:= "l.umulh") orelse
        (Opstr =:= "l.mul.ovf") orelse
        (Opstr =:= "h.fx.div") orelse
        (Opstr =:= "h.fx.mod")),
    SysP = (Opstr =:= "l.sys"),
    Clobbers = case al_truthy(ExtCallP) of
        true -> (xa_air_ra_tgt_all_caller(Target) ++ xa_air_ra_tgt_root(Target));
        false -> case (al_truthy(CallP) orelse
            al_truthy(ArenaExitP) orelse
            al_truthy(SafepointP) orelse
            al_truthy(ArenaEnterP)) of
            true -> xa_air_ra_tgt_all_caller(Target);
            false -> case (al_truthy(X64P) andalso al_truthy(SysP)) of
                true -> ["rax", "rcx", "r11"];
                false -> case al_truthy(SysP) of
                    true -> xa_air_ra_tgt_scratch(Target);
                    false -> case (al_truthy(X64P) andalso (al_truthy(SdivP) orelse al_truthy(MulClobP))) of
                        true -> ["rax", "rdx"];
                        false -> nil
                    end
                end
            end
        end
    end,
    Uses = xa_air_ra_bridge_build_uses_raw(
        RawArgs,
        0,
        Vmap,
        VrepM,
        Opstr,
        Target,
        CallP,
        CloCallP,
        X64P,
        0,
        0,
        nil
    ),
    Tied0Ok = case al_truthy(X64P) of
        true ->
            case al_truthy(xa_air_ra_bridge_is_x64_2addr_p(Opstr)) of
                true ->
                    case al_truthy(xa_air_ra_bridge_raw_arg0_var_p(RawArgs)) of
                        true ->
                            ((is_list(Uses) andalso Uses =/= []) andalso (is_list(DefVids) andalso DefVids =/= []));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Defs = xa_air_ra_bridge_build_defs(DefVids, 0, VrepM, Opstr, Target, CallP, nil, Tied0Ok, X64P, 0, 0, nil),
    xa_air_ra_mk_minst(Opstr, Uses, Defs, Clobbers, Flags).

%% Lowers all body instructions of an AIR block into an ordered list of MIR instructions.
xa_air_ra_bridge_insts_loop(Insts, I, N, Vmap, VrepM, Target, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_bridge_insts_loop(
                Insts,
                al_wrap((I + 1)),
                N,
                Vmap,
                VrepM,
                Target,
                al_cons(xa_air_ra_bridge_inst(xa_air_v_inst_at(Insts, I), Vmap, VrepM, Target), Acc)
            )
    end.

%% Zips successor block parameter vregs with branch variable arguments to form `(dst . src)` edge-copy pairs.
xa_air_ra_bridge_edge_pairs(Params, Args, Vmap, Acc) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            Pvid = al_car(Params),
            Aop = al_car(Args),
            case (xa_air_v_op_tag(Aop) =:= var) of
                true ->
                    Vid = xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(Aop)),
                    case (Vid =:= nil orelse Vid =:= []) of
                        true -> xa_air_ra_bridge_edge_pairs(al_cdr(Params), al_cdr(Args), Vmap, Acc);
                        false -> xa_air_ra_bridge_edge_pairs(al_cdr(Params), al_cdr(Args), Vmap, al_cons(al_cons(Pvid, Vid), Acc))
                    end;
                false -> xa_air_ra_bridge_edge_pairs(al_cdr(Params), al_cdr(Args), Vmap, Acc)
            end
    end.

%% Extracts successor block IDs and edge-copy lists from branch/switch target operands.
xa_air_ra_bridge_blk_refs_loop(Xs, Bmap, Bpvids, Vmap, SuccsAcc, EcAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(SuccsAcc), lists:reverse(EcAcc));
        false ->
            It = al_car(Xs),
            Bref = case (xa_air_v_op_tag(It) =:= 'sw-arm') of
                true -> xa_air_v_op_arg2(It);
                false -> It
            end,
            case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                true ->
                    Bname = xa_air_v_op_arg1(Bref),
                    Bargs = xa_air_v_op_arg2(Bref),
                    Sbid = maps:get(Bname, Bmap, nil),
                    case (Sbid =:= nil orelse Sbid =:= []) of
                        true -> xa_air_ra_bridge_blk_refs_loop(al_cdr(Xs), Bmap, Bpvids, Vmap, SuccsAcc, EcAcc);
                        false ->
                            Sparams = case ((is_tuple(Bpvids) andalso element(1, Bpvids) =:= al_vec) andalso (Sbid < al_len(Bpvids))) of
                                true -> al_at(Bpvids, Sbid);
                                false -> nil
                            end,
                            Pairs = xa_air_ra_bridge_edge_pairs(Sparams, Bargs, Vmap, nil),
                            xa_air_ra_bridge_blk_refs_loop(
                                al_cdr(Xs),
                                Bmap,
                                Bpvids,
                                Vmap,
                                al_cons(Sbid, SuccsAcc),
                                case (Pairs =:= nil orelse Pairs =:= []) of
                                    true -> EcAcc;
                                    false -> al_cons([Sbid, Pairs], EcAcc)
                                end
                            )
                    end;
                false -> xa_air_ra_bridge_blk_refs_loop(al_cdr(Xs), Bmap, Bpvids, Vmap, SuccsAcc, EcAcc)
            end
    end.

%% Scans block body instructions for `h.case` dispatch ops to collect their target successors and edge copies.
xa_air_ra_bridge_hcase_refs_insts(Insts, I, N, Bmap, Bpvids, Vmap, SuccsAcc, EcAcc) ->
    case (I >= N) of
        true -> al_cons(SuccsAcc, EcAcc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Ins)),
            case (Opstr =:= "h.case") of
                true ->
                    Refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(Ins), Bmap, Bpvids, Vmap, nil, nil),
                    xa_air_ra_bridge_hcase_refs_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Bmap,
                        Bpvids,
                        Vmap,
                        xa_append_fast(SuccsAcc, al_car(Refs)),
                        xa_append_fast(EcAcc, al_cdr(Refs))
                    );
                false -> xa_air_ra_bridge_hcase_refs_insts(Insts, al_wrap((I + 1)), N, Bmap, Bpvids, Vmap, SuccsAcc, EcAcc)
            end
    end.

%% Compute catch handler targets & active catch stack per block on air-fn
%% Simulates `h.catch.enter`/`h.catch.exit` stack updates across a block and records abnormal edges to active handlers.
xa_air_ra_bridge_catch_step_insts(Insts, I, N, Bmap, Cstk, AbnAcc, HtargetsAcc, PushedFull) ->
    case (I >= N) of
        true -> [Cstk, AbnAcc, HtargetsAcc];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Ins)),
            case (Opstr =:= "h.catch.enter") of
                true -> Refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(Ins), Bmap, al_vec([]), #{}, nil, nil),
                Hid = case al_pairp(al_car(Refs)) of
                    true -> al_car(al_car(Refs));
                    false -> nil
                end,
                case (Hid =:= nil orelse Hid =:= []) of
                    true ->
                        xa_air_ra_bridge_catch_step_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Bmap,
                            Cstk,
                            AbnAcc,
                            HtargetsAcc,
                            PushedFull
                        );
                    false ->
                        xa_air_ra_bridge_catch_step_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Bmap,
                            al_cons(Hid, Cstk),
                            al_cons(Hid, AbnAcc),
                            al_cons([Hid, Cstk], HtargetsAcc),
                            nil
                        )
                end;
                false -> case (Opstr =:= "h.catch.exit") of
                    true -> xa_air_ra_bridge_catch_step_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Bmap,
                        case (is_list(Cstk) andalso Cstk =/= []) of
                            true -> al_cdr(Cstk);
                            false -> nil
                        end,
                        AbnAcc,
                        HtargetsAcc,
                        nil
                    );
                    false -> CallP = xa_air_v_any_call_op_p(Opstr),
                    case (al_truthy(CallP) andalso (is_list(Cstk) andalso Cstk =/= [])) of
                        true ->
                            case al_truthy(PushedFull) of
                                true -> xa_air_ra_bridge_catch_step_insts(Insts, al_wrap((I + 1)), N, Bmap, Cstk, AbnAcc, HtargetsAcc, true);
                                false ->
                                    xa_air_ra_bridge_catch_step_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Bmap,
                                        Cstk,
                                        xa_append_fast(Cstk, AbnAcc),
                                        HtargetsAcc,
                                        true
                                    )
                            end;
                        false ->
                            xa_air_ra_bridge_catch_step_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Bmap,
                                Cstk,
                                AbnAcc,
                                HtargetsAcc,
                                PushedFull
                            )
                    end
                end
            end
    end.

%% Collects normal CFG successors of an AIR block for forward catch-stack propagation.
xa_air_ra_bridge_catch_succs(Blocks, Blk, Bmap) ->
    Insts = xa_air_blk_insts(Blk),
    Term = xa_air_blk_term(Blk),
    Hr = xa_air_ra_bridge_hcase_refs_insts(Insts, 0, xa_air_v_ninsts(Insts), Bmap, al_vec([]), #{}, nil, nil),
    Tr = case (Term =:= nil orelse Term =:= []) of
        true -> [nil];
        false -> xa_air_ra_bridge_blk_refs_loop(xa_air_term_args(Term), Bmap, al_vec([]), #{}, nil, nil)
    end,
    xa_air_ra_iset_from_list(xa_append_fast(al_car(Hr), al_car(Tr))).

%% Seeds unvisited successor blocks onto the catch-stack BFS worklist with the outgoing catch stack.
xa_air_ra_bridge_catch_wl_push(Targets, Cstk, CstkIn, Q, Vis) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> [CstkIn, Q, Vis];
        false ->
            Tb = al_car(Targets),
            case (not maps:is_key(Tb, Vis)) of
                true ->
                    xa_air_ra_bridge_catch_wl_push(
                        al_cdr(Targets),
                        Cstk,
                        al_put(CstkIn, Tb, Cstk),
                        xa_air_ra_q_push(Tb, Q),
                        al_put(Vis, Tb, true)
                    );
                false -> xa_air_ra_bridge_catch_wl_push(al_cdr(Targets), Cstk, CstkIn, Q, Vis)
            end
    end.

%% Enqueues newly discovered catch handler blocks with the enclosing catch stack active before `h.catch.enter`.
xa_air_ra_bridge_catch_prop_handlers(Htargets, CstkIn, Q, Vis) ->
    case (Htargets =:= nil orelse Htargets =:= []) of
        true -> [CstkIn, Q, Vis];
        false ->
            H = al_car(Htargets),
            Res = xa_air_ra_bridge_catch_wl_push([al_nth(0, H)], al_nth(1, H), CstkIn, Q, Vis),
            xa_air_ra_bridge_catch_prop_handlers(
                al_cdr(Htargets),
                al_nth(0, Res),
                al_nth(1, Res),
                al_nth(2, Res)
            )
    end.

%% Runs forward BFS over the AIR CFG to compute abnormal control-flow edges from throwing blocks to active handlers.
xa_air_ra_bridge_catch_wl(Q, Vis, Blocks, Bmap, CstkIn, AbnEdgesM) ->
    case al_truthy(xa_air_ra_q_empty_p(Q)) of
        true -> AbnEdgesM;
        false ->
            Pop = xa_air_ra_q_pop(Q),
            Bid = al_car(Pop),
            Q1 = al_cdr(Pop),
            Blk = xa_air_v_blk_at(Blocks, Bid),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            TmOp = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            Stk0 = maps:get(Bid, CstkIn, nil),
            Sr = xa_air_ra_bridge_catch_step_insts(Insts, 0, xa_air_v_ninsts(Insts), Bmap, Stk0, nil, nil, nil),
            Stk1 = al_nth(0, Sr),
            Abn0 = al_nth(1, Sr),
            Htargets = al_nth(2, Sr),
            Abn2 = case ((is_list(Stk1) andalso Stk1 =/= []) andalso (TmOp =:= "h.catch-ret")) of
                true -> xa_append_fast(Stk1, Abn0);
                false -> Abn0
            end,
            AbnM1 = case (Abn2 =:= nil orelse Abn2 =:= []) of
                true -> AbnEdgesM;
                false -> al_put(AbnEdgesM, Bid, xa_air_ra_iset_from_list(Abn2))
            end,
            Succs = xa_air_ra_bridge_catch_succs(Blocks, Blk, Bmap),
            Pr1 = xa_air_ra_bridge_catch_wl_push(Succs, Stk1, CstkIn, Q1, Vis),
            Pr2 = xa_air_ra_bridge_catch_prop_handlers(Htargets, al_nth(0, Pr1), al_nth(1, Pr1), al_nth(2, Pr1)),
            xa_air_ra_bridge_catch_wl(al_nth(1, Pr2), al_nth(2, Pr2), Blocks, Bmap, al_nth(0, Pr2), AbnM1)
    end.

%% Scans AIR block body instructions for `h.catch.enter` sites and returns `(inst-idx . handler-bid)` pairs in order.
xa_air_ra_bridge_catch_enters_insts(Insts, I, N, Bmap, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= 'h.catch.enter') orelse (Op =:= "h.catch.enter")) of
                true ->
                    Refs = xa_air_ra_bridge_blk_refs_loop(xa_air_inst_args(Ins), Bmap, al_vec([]), #{}, nil, nil),
                    Hid = case al_pairp(al_car(Refs)) of
                        true -> al_car(al_car(Refs));
                        false -> nil
                    end,
                    xa_air_ra_bridge_catch_enters_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Bmap,
                        case (Hid =:= nil orelse Hid =:= []) of
                            true -> Acc;
                            false -> al_cons(al_cons(I, Hid), Acc)
                        end
                    );
                false -> xa_air_ra_bridge_catch_enters_insts(Insts, al_wrap((I + 1)), N, Bmap, Acc)
            end
    end.

%% Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
xa_air_ra_bridge_any_flag_p(Minsts, Mask) ->
    case (Minsts =:= nil orelse Minsts =:= []) of
        true -> nil;
        false -> case (not ((al_at(al_car(Minsts), 4) band Mask) =:= 0)) of
            true -> true;
            false -> xa_air_ra_bridge_any_flag_p(al_cdr(Minsts), Mask)
        end
    end.

%% Lowers every AIR block (body, terminator, normal/abnormal successors, edge copies) and tracks function-wide safepoint/catch flags.
xa_air_ra_bridge_blocks_loop(Blocks, I, N, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, BlkAcc, SpP, CatchP) ->
    case (I >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), SpP, CatchP];
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Bname = xa_air_blk_name(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            ColdP = xa_air_v_has_attr_p(Battrs, "cold"),
            HandlerP = xa_air_v_has_attr_p(Battrs, "handler"),
            Params = al_at(Bpvids, I),
            Insts = xa_air_blk_insts(Blk),
            MinstsBody = xa_air_ra_bridge_insts_loop(Insts, 0, xa_air_v_ninsts(Insts), Vmap, VrepM, Target, nil),
            Tm = xa_air_blk_term(Blk),
            TmOp = al_str(xa_air_term_op(Tm)),
            TmArgs = xa_air_term_args(Tm),
            TcallP = xa_air_v_tailcall_op_p(TmOp),
            CloTcallP = (TmOp =:= "tailcall.clo"),
            RetP = (TmOp =:= "ret"),
            BrP = (TmOp =:= "br"),
            CretP = (TmOp =:= "h.catch-ret"),
            UserTrapP = ((TmOp =:= "trap") andalso
                (is_list(TmArgs) andalso TmArgs =/= []) andalso
                (xa_air_v_op_arg1(al_car(TmArgs)) =:= "user")),
            X64P = (xa_air_ra_tgt_name(Target) =:= "x86-64"),
            TmUses = xa_air_ra_bridge_build_uses_raw(
                TmArgs,
                0,
                Vmap,
                VrepM,
                TmOp,
                Target,
                case RetP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> TcallP end,
                CloTcallP,
                X64P,
                0,
                0,
                nil
            ),
            TmFlags = (case al_truthy(BrP) of
    true -> 8;
    false -> 0
end bor case (al_truthy(CretP) orelse al_truthy(UserTrapP)) of
    true -> 1;
    false -> 0
end),
            TmMinst = xa_air_ra_mk_minst(TmOp, TmUses, nil, nil, TmFlags),
            Minsts = xa_append_fast(MinstsBody, [TmMinst]),
            HcaseRefs = xa_air_ra_bridge_hcase_refs_insts(Insts, 0, xa_air_v_ninsts(Insts), Bmap, Bpvids, Vmap, nil, nil),
            Trefs = xa_air_ra_bridge_blk_refs_loop(TmArgs, Bmap, Bpvids, Vmap, nil, nil),
            AbnSuccs = maps:get(I, AbnEdgesM, nil),
            NormSuccs = xa_air_ra_iset_from_list(xa_append_fast(al_car(HcaseRefs), al_car(Trefs))),
            Succs = case (AbnSuccs =:= nil orelse AbnSuccs =:= []) of
                true -> NormSuccs;
                false -> xa_air_ra_iset_union(AbnSuccs, NormSuccs)
            end,
            Ecs = xa_append_fast(al_cdr(HcaseRefs), al_cdr(Trefs)),
            HasCe = xa_air_ra_bridge_any_flag_p(MinstsBody, 64),
            CeTargets = case al_truthy(HasCe) of
                true -> xa_air_ra_bridge_catch_enters_insts(Insts, 0, xa_air_v_ninsts(Insts), Bmap, nil);
                false -> nil
            end,
            BlkCatch = case HandlerP of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case HasCe of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_air_ra_bridge_any_flag_p(Minsts, 128) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    CretP
                            end
                    end
            end,
            BlkSp = case BlkCatch of
                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                _ ->
                    xa_air_ra_bridge_any_flag_p(Minsts, 1)
            end,
            Mblk = case (AbnSuccs =:= nil orelse AbnSuccs =:= []) of
                true -> xa_air_ra_mk_mblk_hc(I, Bname, ColdP, HandlerP, Params, Minsts, Succs, Ecs, CeTargets);
                false -> xa_air_ra_mk_mblk_hca(I, Bname, ColdP, HandlerP, Params, Minsts, Succs, Ecs, CeTargets, NormSuccs)
            end,
            xa_air_ra_bridge_blocks_loop(
                Blocks,
                al_wrap((I + 1)),
                N,
                Bmap,
                Bpvids,
                Vmap,
                VrepM,
                AbnEdgesM,
                Target,
                al_cons(Mblk, BlkAcc),
                case SpP of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> BlkSp end,
                case CatchP of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> BlkCatch end
            )
    end.

%% Fast pre-check detecting whether any AIR block has the `handler` attribute so non-catching functions skip catch BFS.
xa_air_ra_blocks_have_handler_p(Blocks, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(Blocks, I)), "handler")) of
            true -> true;
            false -> xa_air_ra_blocks_have_handler_p(Blocks, al_wrap((I + 1)), N)
        end
    end.

%% Top-level AIR-to-MIR bridge producing a complete `ra-mfn` ready for RPO, liveness, and register allocation.
xa_air_ra_from_air_fn(AirFn, Target) ->
    Blocks = xa_air_fn_blocks(AirFn),
    Nblks = xa_air_v_nblks(Blocks),
    Valtbl = xa_air_fn_valtbl(AirFn),
    Vars = xa_air_v_ordered_vars(AirFn),
    Vr = xa_air_ra_bridge_vregs_loop(Vars, Valtbl, 0, #{}, #{}, nil),
    Vmap = al_nth(0, Vr),
    VrepM = al_nth(1, Vr),
    Vregs = al_nth(2, Vr),
    Bmap = xa_air_ra_bridge_blk_map_loop(Blocks, 0, Nblks, #{}),
    Bpvids = xa_air_ra_bridge_blk_param_vids_loop(Blocks, 0, Nblks, Vmap, nil),
    AbnEdgesM = case ((Nblks =:= 0) orelse (not al_truthy(xa_air_ra_blocks_have_handler_p(Blocks, 0, Nblks)))) of
        true -> #{};
        false ->
            xa_air_ra_bridge_catch_wl(
                xa_air_ra_q_push(0, [nil]),
                al_put(#{}, 0, true),
                Blocks,
                Bmap,
                al_put(#{}, 0, nil),
                #{}
            )
    end,
    Bres = xa_air_ra_bridge_blocks_loop(
        Blocks,
        0,
        Nblks,
        Bmap,
        Bpvids,
        Vmap,
        VrepM,
        AbnEdgesM,
        Target,
        nil,
        nil,
        nil
    ),
    xa_air_ra_mk_mfn(
        xa_air_fn_name(AirFn),
        Vregs,
        al_nth(0, Bres),
        al_nth(1, Bres),
        al_nth(2, Bres),
        xa_air_fn_attrs(AirFn)
    ).

%% Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search).
xa_air_ra_str_has_p(Hay, Needle) ->
    (string_find(Hay, Needle, 0) >= 0).

%% True when all bytes of `s` from index `i` to `n` are ASCII digits `0..9`.
xa_air_ra_all_digits_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xa_air_ra_all_digits_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Fast negative filter for compiler-generated `<2..3 lowercase letters>_<digits>` block names (such as `lb_0`,
%% `cth_1`, `cel_2`, `thn_0`, `els_1`, `ifj_3`, `and_2`, `or_3`, `entry`) that cannot contain slow/err/trap/oob/fail.
xa_air_ra_cold_name_p(Nm) ->
    N = al_len(Nm),
    case (N < 3) of
        true -> nil;
        false -> case ((N =:= 5) andalso (Nm =:= "entry")) of
            true -> nil;
            false -> case ((N >= 4) andalso (al_at(Nm, 2) =:= 95) andalso al_truthy(xa_air_ra_all_digits_p(Nm, 3, N))) of
                true -> nil;
                false -> case ((N >= 5) andalso
                    (al_at(Nm, 3) =:= 95) andalso
                    al_truthy(xa_air_ra_all_digits_p(Nm, 4, N)) andalso
                    al_truthy(begin
                        C0 = al_at(Nm, 0),
                        ((not (C0 =:= 101)) andalso
                            (not (C0 =:= 69)) andalso
                            (not (C0 =:= 111)) andalso
                            (not (C0 =:= 79)))
                    end)) of
                    true -> nil;
                    false -> Low = string:lowercase(Nm),
                    case xa_air_ra_str_has_p(Low, "slow") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_air_ra_str_has_p(Low, "err") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xa_air_ra_str_has_p(Low, "trap") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case xa_air_ra_str_has_p(Low, "oob") of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    xa_air_ra_str_has_p(Low, "fail")
                                            end
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
xa_air_ra_rpo_cold_blk_p(Blk) ->
    case al_at(Blk, 2) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_at(Blk, 7) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        Minsts = al_at(Blk, 4),
                        Nm = al_len(Minsts),
                        TmOp = case (Nm > 0) of
                            true -> al_at(al_at(Minsts, al_wrap((Nm - 1))), 0);
                            false -> ""
                        end,
                        case xa_air_v_tailcall_op_p(TmOp) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                case (TmOp =:= "trap") of
                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                    _ ->
                                        begin
                                            Bn = al_at(Blk, 1),
                                            xa_air_ra_cold_name_p(
                                                case is_list(Bn) of
                                                    true -> Bn;
                                                    false -> al_str(Bn)
                                                end
                                            )
                                        end
                                end
                        end
                    end
            end
    end.

%% Evaluates `xa-air-ra-rpo-cold-blk-p` once per block into a vector so successor ordering never re-derives it per edge.
xa_air_ra_rpo_cold_vec_loop(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_rpo_cold_vec_loop(
                Blks,
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_ra_rpo_cold_blk_p(al_at(Blks, I)), Acc)
            )
    end.

%% Orders DFS successors with cold blocks pushed first so reverse postorder places hot paths before cold paths
%% (`cold-v` holds the precomputed per-block cold predicate).
xa_air_ra_rpo_split_succs(Succs, ColdV, HotAcc, ColdAcc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> xa_append_fast(lists:reverse(ColdAcc), lists:reverse(HotAcc));
        false ->
            S = al_car(Succs),
            ColdP = case (S >= 0) of
                true ->
                    case (S < al_len(ColdV)) of true -> al_at(ColdV, S); false -> nil end;
                false -> nil
            end,
            case al_truthy(ColdP) of
                true -> xa_air_ra_rpo_split_succs(al_cdr(Succs), ColdV, HotAcc, al_cons(S, ColdAcc));
                false -> xa_air_ra_rpo_split_succs(al_cdr(Succs), ColdV, al_cons(S, HotAcc), ColdAcc)
            end
    end.

%% Block-id sets for the DFS walks: a fixnum bitmask when the function has at most 60 blocks, else a persistent
%% i64-vec of 32-bit words (an update copies only nblks/32 words, no map node).
xa_air_ra_bset_new(Nblks) ->
    case (Nblks =< 60) of
        true -> 0;
        false -> al_vec(lists:duplicate(al_wrap(((Nblks bsr 5) + 1)), 0))
    end.

%% True when block `b` is in block set `bs`.
xa_air_ra_bset_has(Bs, B) ->
    case is_number(Bs) of
        true -> (not ((Bs band al_wrap((1 bsl (B band 63)))) =:= 0));
        false -> (not ((al_at(Bs, (B bsr 5)) band al_wrap((1 bsl ((B band 31) band 63)))) =:= 0))
    end.

%% Block set `bs` with `b` added.
xa_air_ra_bset_add(Bs, B) ->
    case is_number(Bs) of
        true -> (Bs bor al_wrap((1 bsl (B band 63))));
        false ->
            W = (B bsr 5),
            i64_vec_set(Bs, W, (al_at(Bs, W) bor al_wrap((1 bsl ((B band 31) band 63)))))
    end.

%% Block set `bs` with `b` removed.
xa_air_ra_bset_del(Bs, B) ->
    case is_number(Bs) of
        true -> xa_air_ra_bm_andnot(Bs, al_wrap((1 bsl (B band 63))));
        false ->
            W = (B bsr 5),
            i64_vec_set(Bs, W, xa_air_ra_bm_andnot(al_at(Bs, W), al_wrap((1 bsl ((B band 31) band 63)))))
    end.

%% Returns the DFS-path successor of loop header `hd` on the explicit stack (frames top first): the block of the
%% frame directly above hd's frame, i.e. the successor of hd whose subtree just closed a back edge to hd.
xa_air_ra_rpo_path_child(Frames, Hd) ->
    case (Frames =:= nil orelse Frames =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Frames)) =:= Hd) of
            true -> Hd;
            false -> case (al_pairp(al_cdr(Frames)) andalso (al_car(al_car(al_cdr(Frames))) =:= Hd)) of
                true -> al_car(al_car(Frames));
                false -> xa_air_ra_rpo_path_child(al_cdr(Frames), Hd)
            end
        end
    end.

%% Finds loop headers by an explicit-stack DFS from entry: a successor still on the stack closes a back edge, and the
%% header's successor on the current DFS path is recorded as inside the loop (`heads`: header -> in-loop successors).
xa_air_ra_rpo_heads_loop(Stk, Blks, Nblks, Vis, Onstk, Heads) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Heads;
        false ->
            Top = al_car(Stk),
            RemStk = al_cdr(Stk),
            Bid = al_car(Top),
            RemSuccs = al_cdr(Top),
            case (RemSuccs =:= nil orelse RemSuccs =:= []) of
                true -> xa_air_ra_rpo_heads_loop(RemStk, Blks, Nblks, Vis, xa_air_ra_bset_del(Onstk, Bid), Heads);
                false ->
                    S = al_car(RemSuccs),
                    Nstk = al_cons(al_cons(Bid, al_cdr(RemSuccs)), RemStk),
                    case ((S < 0) orelse (S >= Nblks)) of
                        true -> xa_air_ra_rpo_heads_loop(Nstk, Blks, Nblks, Vis, Onstk, Heads);
                        false -> case al_truthy(xa_air_ra_bset_has(Onstk, S)) of
                            true -> Child = xa_air_ra_rpo_path_child(Nstk, S),
                            Cur = maps:get(S, Heads, nil),
                            xa_air_ra_rpo_heads_loop(
                                Nstk,
                                Blks,
                                Nblks,
                                Vis,
                                Onstk,
                                al_put(Heads, S, case (Child =:= nil orelse Child =:= []) of
                                    true -> Cur;
                                    false -> al_cons(Child, Cur)
                                end)
                            );
                            false -> case al_truthy(xa_air_ra_bset_has(Vis, S)) of
                                true -> xa_air_ra_rpo_heads_loop(Nstk, Blks, Nblks, Vis, Onstk, Heads);
                                false -> xa_air_ra_rpo_heads_loop(
                                    al_cons(al_cons(S, al_at(al_at(Blks, S), 5)), Nstk),
                                    Blks,
                                    Nblks,
                                    xa_air_ra_bset_add(Vis, S),
                                    xa_air_ra_bset_add(Onstk, S),
                                    Heads
                                )
                            end
                        end
                    end
            end
    end.

%% Membership test of a block id in a small id list.
xa_air_ra_rpo_mem_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_air_ra_rpo_mem_p(X, al_cdr(Xs))
        end
    end.

%% Splits a loop header's successors into those outside the loop and the in-loop ones (recorded DFS path children).
xa_air_ra_rpo_loop_split(Succs, Inl, OutAcc, InAcc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> xa_append_fast(lists:reverse(OutAcc), lists:reverse(InAcc));
        false ->
            S = al_car(Succs),
            case al_truthy(xa_air_ra_rpo_mem_p(S, Inl)) of
                true -> xa_air_ra_rpo_loop_split(al_cdr(Succs), Inl, OutAcc, al_cons(S, InAcc));
                false -> xa_air_ra_rpo_loop_split(al_cdr(Succs), Inl, al_cons(S, OutAcc), InAcc)
            end
    end.

%% DFS successor order of block `bid`: cold successors first, then hot ones; at a loop header the successors leaving
%% the loop precede those inside it, so reverse postorder lays the loop body out right after its header (intervals of
%% loop-carried values then cover only the loop, not the code after it).
xa_air_ra_rpo_order_succs(Bid, Blks, ColdV, Heads, Nblks) ->
    Ss = xa_air_ra_rpo_split_succs(al_at(al_at(Blks, Bid), 5), ColdV, nil, nil),
    case ((is_list(Ss) andalso Ss =/= []) andalso al_pairp(al_cdr(Ss)) andalso maps:is_key(Bid, Heads)) of
        true -> xa_air_ra_rpo_loop_split(Ss, maps:get(Bid, Heads, nil), nil, nil);
        false -> Ss
    end.

%% Iterative explicit-stack DFS building reverse postorder over reachable CFG blocks.
xa_air_ra_rpo_dfs_loop(Stk, Blks, ColdV, Heads, Nblks, Vis, Rpo) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Vis, Rpo);
        false ->
            Top = al_car(Stk),
            RemStk = al_cdr(Stk),
            Bid = al_car(Top),
            RemSuccs = al_cdr(Top),
            case (RemSuccs =:= nil orelse RemSuccs =:= []) of
                true -> xa_air_ra_rpo_dfs_loop(RemStk, Blks, ColdV, Heads, Nblks, Vis, al_cons(Bid, Rpo));
                false ->
                    S = al_car(RemSuccs),
                    Nstk = al_cons(al_cons(Bid, al_cdr(RemSuccs)), RemStk),
                    case ((S >= 0) andalso (S < Nblks) andalso (not al_truthy(xa_air_ra_bset_has(Vis, S)))) of
                        true ->
                            Ssuccs = xa_air_ra_rpo_order_succs(S, Blks, ColdV, Heads, Nblks),
                            xa_air_ra_rpo_dfs_loop(
                                al_cons(al_cons(S, Ssuccs), Nstk),
                                Blks,
                                ColdV,
                                Heads,
                                Nblks,
                                xa_air_ra_bset_add(Vis, S),
                                Rpo
                            );
                        false -> xa_air_ra_rpo_dfs_loop(Nstk, Blks, ColdV, Heads, Nblks, Vis, Rpo)
                    end
            end
    end.

%% Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span.
xa_air_ra_rpo_unreached_loop(I, Nblks, Blks, ColdV, Heads, Vis, Acc) ->
    case (I >= Nblks) of
        true -> Acc;
        false -> case (not al_truthy(xa_air_ra_bset_has(Vis, I))) of
            true -> Ssuccs = xa_air_ra_rpo_order_succs(I, Blks, ColdV, Heads, Nblks),
            Res = xa_air_ra_rpo_dfs_loop(
                [al_cons(I, Ssuccs)],
                Blks,
                ColdV,
                Heads,
                Nblks,
                xa_air_ra_bset_add(Vis, I),
                nil
            ),
            xa_air_ra_rpo_unreached_loop(
                al_wrap((I + 1)),
                Nblks,
                Blks,
                ColdV,
                Heads,
                al_car(Res),
                xa_append_fast(Acc, al_cdr(Res))
            );
            false -> xa_air_ra_rpo_unreached_loop(al_wrap((I + 1)), Nblks, Blks, ColdV, Heads, Vis, Acc)
        end
    end.

%% Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks.
xa_air_ra_rpo_partition_cold(Order, Blks, HotAcc, ColdAcc) ->
    case (Order =:= nil orelse Order =:= []) of
        true -> xa_append_fast(lists:reverse(HotAcc), lists:reverse(ColdAcc));
        false ->
            Bid = al_car(Order),
            ColdP = al_at(al_at(Blks, Bid), 2),
            case al_truthy(ColdP) of
                true -> xa_air_ra_rpo_partition_cold(al_cdr(Order), Blks, HotAcc, al_cons(Bid, ColdAcc));
                false -> xa_air_ra_rpo_partition_cold(al_cdr(Order), Blks, al_cons(Bid, HotAcc), ColdAcc)
            end
    end.

%% Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
xa_air_ra_rpo_order(Mfn) ->
    Blks = al_at(Mfn, 3),
    xa_air_ra_rpo_order_cv(Mfn, xa_air_ra_rpo_cold_vec_loop(Blks, 0, al_len(Blks), nil)).

%% In-place block set of `nblks` (more than 60) blocks holding block 0.
% local
% !unique: -> !i64-vec
% -spec xa_air_ra_bset_u0(any()) -> list(integer()).
xa_air_ra_bset_u0(Nblks) ->
    i64_vec_set(al_vec(lists:duplicate(al_wrap(((Nblks bsr 5) + 1)), 0)), 0, 1).

%% xa-air-ra-rpo-heads-loop over in-place block sets (`vis`, `onstk`: unique bsets of more than 60 blocks).
% local
% !unique: Vis: !i64-vec, Onstk: !i64-vec
% -spec xa_air_ra_rpo_heads_loop_u(any(), any(), any(), list(integer()), list(integer()), any()) -> any().
xa_air_ra_rpo_heads_loop_u(Stk, Blks, Nblks, Vis, Onstk, Heads) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Heads;
        false ->
            Top = al_car(Stk),
            RemStk = al_cdr(Stk),
            Bid = al_car(Top),
            RemSuccs = al_cdr(Top),
            case (RemSuccs =:= nil orelse RemSuccs =:= []) of
                true ->
                    xa_air_ra_rpo_heads_loop_u(
                        RemStk,
                        Blks,
                        Nblks,
                        Vis,
                        i64_vec_set(
                            Onstk,
                            (Bid bsr 5),
                            xa_air_ra_bm_andnot(al_at(Onstk, (Bid bsr 5)), al_wrap((1 bsl ((Bid band 31) band 63))))
                        ),
                        Heads
                    );
                false ->
                    S = al_car(RemSuccs),
                    Nstk = al_cons(al_cons(Bid, al_cdr(RemSuccs)), RemStk),
                    case ((S < 0) orelse (S >= Nblks)) of
                        true -> xa_air_ra_rpo_heads_loop_u(Nstk, Blks, Nblks, Vis, Onstk, Heads);
                        false -> case (not ((al_at(Onstk, (S bsr 5)) band al_wrap((1 bsl ((S band 31) band 63)))) =:= 0)) of
                            true -> Child = xa_air_ra_rpo_path_child(Nstk, S),
                            Cur = maps:get(S, Heads, nil),
                            xa_air_ra_rpo_heads_loop_u(
                                Nstk,
                                Blks,
                                Nblks,
                                Vis,
                                Onstk,
                                al_put(Heads, S, case (Child =:= nil orelse Child =:= []) of
                                    true -> Cur;
                                    false -> al_cons(Child, Cur)
                                end)
                            );
                            false -> case (not ((al_at(Vis, (S bsr 5)) band al_wrap((1 bsl ((S band 31) band 63)))) =:= 0)) of
                                true -> xa_air_ra_rpo_heads_loop_u(Nstk, Blks, Nblks, Vis, Onstk, Heads);
                                false -> xa_air_ra_rpo_heads_loop_u(
                                    al_cons(al_cons(S, al_at(al_at(Blks, S), 5)), Nstk),
                                    Blks,
                                    Nblks,
                                    i64_vec_set(Vis, (S bsr 5), (al_at(Vis, (S bsr 5)) bor al_wrap((1 bsl ((S band 31) band 63))))),
                                    i64_vec_set(Onstk, (S bsr 5), (al_at(Onstk, (S bsr 5)) bor al_wrap((1 bsl ((S band 31) band 63))))),
                                    Heads
                                )
                            end
                        end
                    end
            end
    end.

%% xa-air-ra-rpo-dfs-loop then xa-air-ra-rpo-unreached-loop over an in-place visited set `vis` (more than 60 blocks):
%% a finished traversal `rpo` is appended to `acc`, then the next unvisited block from `i` on starts another; returns
%% the whole order.
% local
% !unique: Vis: !i64-vec
% -spec xa_air_ra_rpo_dfs_all_u(any(), any(), any(), any(), any(), any(), list(integer()), any(), any()) -> any().
xa_air_ra_rpo_dfs_all_u(Stk, I, Blks, ColdV, Heads, Nblks, Vis, Rpo, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            Acc1 = case (Rpo =:= nil orelse Rpo =:= []) of
                true -> Acc;
                false -> xa_append_fast(Acc, Rpo)
            end,
            case (I >= Nblks) of
                true -> Acc1;
                false -> case ((al_at(Vis, (I bsr 5)) band al_wrap((1 bsl ((I band 31) band 63)))) =:= 0) of
                    true -> xa_air_ra_rpo_dfs_all_u(
                        [al_cons(I, xa_air_ra_rpo_order_succs(I, Blks, ColdV, Heads, Nblks))],
                        al_wrap((I + 1)),
                        Blks,
                        ColdV,
                        Heads,
                        Nblks,
                        i64_vec_set(Vis, (I bsr 5), (al_at(Vis, (I bsr 5)) bor al_wrap((1 bsl ((I band 31) band 63))))),
                        nil,
                        Acc1
                    );
                    false -> xa_air_ra_rpo_dfs_all_u(nil, al_wrap((I + 1)), Blks, ColdV, Heads, Nblks, Vis, nil, Acc1)
                end
            end;
        false ->
            Top = al_car(Stk),
            RemStk = al_cdr(Stk),
            Bid = al_car(Top),
            RemSuccs = al_cdr(Top),
            case (RemSuccs =:= nil orelse RemSuccs =:= []) of
                true -> xa_air_ra_rpo_dfs_all_u(RemStk, I, Blks, ColdV, Heads, Nblks, Vis, al_cons(Bid, Rpo), Acc);
                false ->
                    S = al_car(RemSuccs),
                    Nstk = al_cons(al_cons(Bid, al_cdr(RemSuccs)), RemStk),
                    case ((S >= 0) andalso
                        (S < Nblks) andalso
                        ((al_at(Vis, (S bsr 5)) band al_wrap((1 bsl ((S band 31) band 63)))) =:= 0)) of
                        true ->
                            xa_air_ra_rpo_dfs_all_u(
                                al_cons(al_cons(S, xa_air_ra_rpo_order_succs(S, Blks, ColdV, Heads, Nblks)), Nstk),
                                I,
                                Blks,
                                ColdV,
                                Heads,
                                Nblks,
                                i64_vec_set(Vis, (S bsr 5), (al_at(Vis, (S bsr 5)) bor al_wrap((1 bsl ((S band 31) band 63))))),
                                Rpo,
                                Acc
                            );
                        false -> xa_air_ra_rpo_dfs_all_u(Nstk, I, Blks, ColdV, Heads, Nblks, Vis, Rpo, Acc)
                    end
            end
    end.

%% xa-air-ra-rpo-order with the per-block cold predicates `cold-v` already computed (in-place visited and on-stack
%% sets above 60 blocks).
xa_air_ra_rpo_order_cv(Mfn, ColdV) ->
    Blks = al_at(Mfn, 3),
    Nblks = al_len(Blks),
    case (Nblks =:= 0) of
        true -> nil;
        false -> case (Nblks > 60) of
            true -> Heads = xa_air_ra_rpo_heads_loop_u(
                [al_cons(0, al_at(al_at(Blks, 0), 5))],
                Blks,
                Nblks,
                xa_air_ra_bset_u0(Nblks),
                xa_air_ra_bset_u0(Nblks),
                #{}
            ),
            S0 = xa_air_ra_rpo_order_succs(0, Blks, ColdV, Heads, Nblks),
            xa_air_ra_rpo_dfs_all_u(
                [al_cons(0, S0)],
                1,
                Blks,
                ColdV,
                Heads,
                Nblks,
                xa_air_ra_bset_u0(Nblks),
                nil,
                nil
            );
            false -> S00 = xa_air_ra_bset_add(xa_air_ra_bset_new(Nblks), 0),
            Heads_1 = xa_air_ra_rpo_heads_loop([al_cons(0, al_at(al_at(Blks, 0), 5))], Blks, Nblks, S00, S00, #{}),
            S0_1 = xa_air_ra_rpo_order_succs(0, Blks, ColdV, Heads_1, Nblks),
            Res0 = xa_air_ra_rpo_dfs_loop([al_cons(0, S0_1)], Blks, ColdV, Heads_1, Nblks, S00, nil),
            ReachRpo = al_cdr(Res0),
            AllRpo = xa_air_ra_rpo_unreached_loop(1, Nblks, Blks, ColdV, Heads_1, al_car(Res0), ReachRpo),
            AllRpo
        end
    end.

%% Extracts all vreg IDs from a MIR operand list for per-block use/def scanning.
xa_air_ra_liv_opnds_vids(Opnds, Acc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Acc;
        false -> xa_air_ra_liv_opnds_vids(al_cdr(Opnds), al_cons(al_at(al_car(Opnds), 1), Acc))
    end.

%% Records upward-exposed uses (vregs read before being defined earlier in the same block).
xa_air_ra_liv_scan_uses(Uvids, DefM, UseM, UseAcc) ->
    case (Uvids =:= nil orelse Uvids =:= []) of
        true -> al_cons(UseM, UseAcc);
        false ->
            V = al_car(Uvids),
            case ((not maps:is_key(V, DefM)) andalso (not maps:is_key(V, UseM))) of
                true -> xa_air_ra_liv_scan_uses(al_cdr(Uvids), DefM, al_put(UseM, V, true), al_cons(V, UseAcc));
                false -> xa_air_ra_liv_scan_uses(al_cdr(Uvids), DefM, UseM, UseAcc)
            end
    end.

%% Records vregs defined within a block so later uses in the block are not marked upward-exposed.
xa_air_ra_liv_scan_defs(Dvids, DefM, DefAcc) ->
    case (Dvids =:= nil orelse Dvids =:= []) of
        true -> al_cons(DefM, DefAcc);
        false ->
            V = al_car(Dvids),
            case (not maps:is_key(V, DefM)) of
                true -> xa_air_ra_liv_scan_defs(al_cdr(Dvids), al_put(DefM, V, true), al_cons(V, DefAcc));
                false -> xa_air_ra_liv_scan_defs(al_cdr(Dvids), DefM, DefAcc)
            end
    end.

%% Records upward-exposed uses directly from MIR use operands without allocating an intermediate vid list.
xa_air_ra_liv_scan_use_opnds(Opnds, DefM, UseM, UseAcc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(UseM, UseAcc);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not maps:is_key(V, DefM)) andalso (not maps:is_key(V, UseM))) of
                true -> xa_air_ra_liv_scan_use_opnds(al_cdr(Opnds), DefM, al_put(UseM, V, true), al_cons(V, UseAcc));
                false -> xa_air_ra_liv_scan_use_opnds(al_cdr(Opnds), DefM, UseM, UseAcc)
            end
    end.

%% Records block definitions directly from MIR def operands without allocating an intermediate vid list.
xa_air_ra_liv_scan_def_opnds(Opnds, DefM, DefAcc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(DefM, DefAcc);
        false ->
            V = al_at(al_car(Opnds), 1),
            case (not maps:is_key(V, DefM)) of
                true -> xa_air_ra_liv_scan_def_opnds(al_cdr(Opnds), al_put(DefM, V, true), al_cons(V, DefAcc));
                false -> xa_air_ra_liv_scan_def_opnds(al_cdr(Opnds), DefM, DefAcc)
            end
    end.

%% Computes a block's sorted `(use-set . def-set)` summary by scanning its MIR instructions forward.
xa_air_ra_liv_blk_ud_insts(Minsts, I, N, UseM, DefM, UseAcc, DefAcc) ->
    case (I >= N) of
        true -> al_cons(xa_air_ra_iset_from_list(UseAcc), xa_air_ra_iset_from_list(DefAcc));
        false ->
            Mi = al_at(Minsts, I),
            R1 = xa_air_ra_liv_scan_use_opnds(al_at(Mi, 1), DefM, UseM, UseAcc),
            R2 = xa_air_ra_liv_scan_def_opnds(al_at(Mi, 2), DefM, DefAcc),
            xa_air_ra_liv_blk_ud_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                al_car(R1),
                al_car(R2),
                al_cdr(R1),
                al_cdr(R2)
            )
    end.

%% True when integer `x` occurs in list `xs`.
xa_air_ra_memq_int(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_air_ra_memq_int(X, al_cdr(Xs))
        end
    end.

%% Prepends the use operands of `opnds` not defined earlier in the block (`defs`, a plain list) to `acc`.
xa_air_ra_liv_small_uses(Opnds, Defs, Acc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Acc;
        false ->
            V = al_at(al_car(Opnds), 1),
            xa_air_ra_liv_small_uses(
                al_cdr(Opnds),
                Defs,
                case al_truthy(xa_air_ra_memq_int(V, Defs)) of
                    true -> Acc;
                    false -> al_cons(V, Acc)
                end
            )
    end.

%% Prepends the def operands of `opnds` to `acc`.
xa_air_ra_liv_small_defs(Opnds, Acc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Acc;
        false -> xa_air_ra_liv_small_defs(al_cdr(Opnds), al_cons(al_at(al_car(Opnds), 1), Acc))
    end.

%% Small-block form of xa-air-ra-liv-blk-ud-insts with plain lists for the def set (a short block's linear membership
%% test beats map updates); the final sorted sets are identical.
xa_air_ra_liv_small_ud_insts(Minsts, I, N, UseAcc, DefAcc) ->
    case (I >= N) of
        true -> al_cons(xa_air_ra_iset_from_list(UseAcc), xa_air_ra_iset_from_list(DefAcc));
        false ->
            Mi = al_at(Minsts, I),
            xa_air_ra_liv_small_ud_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                xa_air_ra_liv_small_uses(al_at(Mi, 1), DefAcc, UseAcc),
                xa_air_ra_liv_small_defs(al_at(Mi, 2), DefAcc)
            )
    end.

%% Bitset form of xa-air-ra-liv-scan-use-opnds over vreg ids `0..lim-1` (`use-s` / `def-s`: block sets, see
%% xa-air-ra-bset-has); returns `(use-s . use-acc)`, or nil at an operand id that is not a fixnum in range.
xa_air_ra_liv_bs_scan_uses(Opnds, Lim, DefS, UseS, UseAcc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(UseS, UseAcc);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= Lim)) of
                true -> nil;
                false -> case (al_truthy(xa_air_ra_bset_has(DefS, V)) orelse al_truthy(xa_air_ra_bset_has(UseS, V))) of
                    true -> xa_air_ra_liv_bs_scan_uses(al_cdr(Opnds), Lim, DefS, UseS, UseAcc);
                    false -> xa_air_ra_liv_bs_scan_uses(
                        al_cdr(Opnds),
                        Lim,
                        DefS,
                        xa_air_ra_bset_add(UseS, V),
                        al_cons(V, UseAcc)
                    )
                end
            end
    end.

%% Bitset form of xa-air-ra-liv-scan-def-opnds; returns `(def-s . def-acc)`, or nil at an out-of-range operand id.
xa_air_ra_liv_bs_scan_defs(Opnds, Lim, DefS, DefAcc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(DefS, DefAcc);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= Lim)) of
                true -> nil;
                false -> case al_truthy(xa_air_ra_bset_has(DefS, V)) of
                    true -> xa_air_ra_liv_bs_scan_defs(al_cdr(Opnds), Lim, DefS, DefAcc);
                    false -> xa_air_ra_liv_bs_scan_defs(al_cdr(Opnds), Lim, xa_air_ra_bset_add(DefS, V), al_cons(V, DefAcc))
                end
            end
    end.

%% Bitset form of xa-air-ra-liv-blk-ud-insts (a set update copies lim/32 words instead of a map path); nil when an
%% operand id falls outside `0..lim-1`.
xa_air_ra_liv_bs_ud_insts(Minsts, I, N, Lim, UseS, DefS, UseAcc, DefAcc) ->
    case (I >= N) of
        true -> al_cons(xa_air_ra_iset_from_list(UseAcc), xa_air_ra_iset_from_list(DefAcc));
        false ->
            Mi = al_at(Minsts, I),
            R1 = xa_air_ra_liv_bs_scan_uses(al_at(Mi, 1), Lim, DefS, UseS, UseAcc),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> nil;
                false ->
                    R2 = xa_air_ra_liv_bs_scan_defs(al_at(Mi, 2), Lim, DefS, DefAcc),
                    case (R2 =:= nil orelse R2 =:= []) of
                        true -> nil;
                        false ->
                            xa_air_ra_liv_bs_ud_insts(
                                Minsts,
                                al_wrap((I + 1)),
                                N,
                                Lim,
                                al_car(R1),
                                al_car(R2),
                                al_cdr(R1),
                                al_cdr(R2)
                            )
                    end
            end
    end.

%% A block's sorted `(use-set . def-set)`: lists for blocks of at most 12 instructions, beyond them block sets over the
%% vreg ids `0..lim-1` when `lim` is positive and every operand id is in range, else maps.
xa_air_ra_liv_blk_ud(Minsts, Lim) ->
    N = al_len(Minsts),
    case (N =< 12) of
        true -> xa_air_ra_liv_small_ud_insts(Minsts, 0, N, nil, nil);
        false ->
            R = case (Lim > 0) of
                true ->
                    xa_air_ra_liv_bs_ud_insts(
                        Minsts,
                        0,
                        N,
                        Lim,
                        xa_air_ra_bset_new(Lim),
                        xa_air_ra_bset_new(Lim),
                        nil,
                        nil
                    );
                false -> nil
            end,
            case (R =:= nil orelse R =:= []) of
                true -> xa_air_ra_liv_blk_ud_insts(Minsts, 0, N, #{}, #{}, nil, nil);
                false -> R
            end
    end.

%% Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge.
xa_air_ra_liv_ec_srcs(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false -> xa_air_ra_liv_ec_srcs(al_cdr(Pairs), al_cons(al_cdr(al_car(Pairs)), Acc))
    end.

%% Value of integer key `k` in association list `al`, or nil.
xa_air_ra_alist_get_int(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> al_cdr(al_car(Al));
            false -> xa_air_ra_alist_get_int(K, al_cdr(Al))
        end
    end.

%% Association list `al` with integer key `k` bound to `v` (an existing binding is replaced where it stands).
xa_air_ra_alist_put_int(K, V, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> al_cons(al_cons(K, V), lists:reverse(Acc));
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> xa_rev_prepend(Acc, al_cons(al_cons(K, V), al_cdr(Al)));
            false -> xa_air_ra_alist_put_int(K, V, al_cdr(Al), al_cons(al_car(Al), Acc))
        end
    end.

%% Builds a per-successor association list of sorted edge-copy source vreg sets for a block (a block has few
%% successors, so a list beats a map).
xa_air_ra_liv_ec_map_loop(Ecs, EcMap) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> EcMap;
        false ->
            E = al_car(Ecs),
            Sbid = al_nth(0, E),
            Srcs = xa_air_ra_iset_from_list(xa_air_ra_liv_ec_srcs(al_nth(1, E), nil)),
            Prev = xa_air_ra_alist_get_int(Sbid, EcMap),
            Merged = case (Prev =:= nil orelse Prev =:= []) of
                true -> Srcs;
                false -> xa_air_ra_iset_union(Prev, Srcs)
            end,
            xa_air_ra_liv_ec_map_loop(al_cdr(Ecs), xa_air_ra_alist_put_int(Sbid, Merged, EcMap, nil))
    end.

%% Total length of the successor lists of blocks `i..n-1`: an upper bound on the predecessor entries.
xa_air_ra_lp_nsucc(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_ra_lp_nsucc(
                Blks,
                al_wrap((I + 1)),
                N,
                al_wrap((Acc + xa_list_len(al_at(al_at(Blks, I), 5))))
            )
    end.

%% Counts block `b1 - 1` once in `pv[s]` for each in-range successor `s` of `succs`.
% local
% !unique: Pv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lp_count_succs(any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_lp_count_succs(Succs, B1, N, Pv) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Pv;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N) andalso (not (al_at(Pv, al_wrap((N + S))) =:= B1))) of
                true ->
                    xa_air_ra_lp_count_succs(
                        al_cdr(Succs),
                        B1,
                        N,
                        i64_vec_set(i64_vec_set(Pv, S, al_wrap((al_at(Pv, S) + 1))), al_wrap((N + S)), B1)
                    );
                false -> xa_air_ra_lp_count_succs(al_cdr(Succs), B1, N, Pv)
            end
    end.

%% Predecessor counts from the successor lists of blocks `i..n-1`.
% local
% !unique: Pv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lp_count(any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_lp_count(Blks, I, N, Pv) ->
    case (I >= N) of
        true -> Pv;
        false ->
            xa_air_ra_lp_count(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_air_ra_lp_count_succs(al_at(al_at(Blks, I), 5), al_wrap((I + 1)), N, Pv)
            )
    end.

%% Replaces the counts of blocks `i..n-1` by their first entry index (`acc`: the running total), clearing the scratch.
% local
% !unique: Pv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lp_starts(list(integer()), any(), any(), any()) -> list(integer()).
xa_air_ra_lp_starts(Pv, I, N, Acc) ->
    case (I >= N) of
        true -> Pv;
        false ->
            C = al_at(Pv, I),
            xa_air_ra_lp_starts(
                i64_vec_set(i64_vec_set(Pv, I, Acc), al_wrap((N + I)), 0),
                al_wrap((I + 1)),
                N,
                al_wrap((Acc + C))
            )
    end.

%% Appends block `b1 - 1` to the entries of each in-range successor `s` of `succs` (`pv[s]`: its next free entry).
% local
% !unique: Pv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lp_fill_succs(any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_lp_fill_succs(Succs, B1, N, Pv) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Pv;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N) andalso (not (al_at(Pv, al_wrap((N + S))) =:= B1))) of
                true ->
                    K = al_at(Pv, S),
                    xa_air_ra_lp_fill_succs(
                        al_cdr(Succs),
                        B1,
                        N,
                        i64_vec_set(
                            i64_vec_set(
                                i64_vec_set(Pv, al_wrap((al_wrap((2 * N)) + K)), al_wrap((B1 - 1))),
                                S,
                                al_wrap((K + 1))
                            ),
                            al_wrap((N + S)),
                            B1
                        )
                    );
                false -> xa_air_ra_lp_fill_succs(al_cdr(Succs), B1, N, Pv)
            end
    end.

%% Fills the predecessor entries from the successor lists of blocks `i..n-1`.
% local
% !unique: Pv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lp_fill(any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_lp_fill(Blks, I, N, Pv) ->
    case (I >= N) of
        true -> Pv;
        false ->
            xa_air_ra_lp_fill(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_air_ra_lp_fill_succs(al_at(al_at(Blks, I), 5), al_wrap((I + 1)), N, Pv)
            )
    end.

%% Prepends `(s . b)` for each in-range successor `s` of `succs` (block `b`) not already listed earlier in `succs`
%% (`seen`: the successors emitted for `b` so far).
xa_air_ra_lp_edges_succs(Succs, B, N, Seen, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N) andalso (not al_truthy(xa_air_ra_memq_int(S, Seen)))) of
                true -> xa_air_ra_lp_edges_succs(al_cdr(Succs), B, N, al_cons(S, Seen), al_cons(al_cons(S, B), Acc));
                false -> xa_air_ra_lp_edges_succs(al_cdr(Succs), B, N, Seen, Acc)
            end
    end.

%% The `(succ . pred)` CFG edges of blocks `i..n-1` in ascending predecessor order (reversed in `acc` until done).
xa_air_ra_lp_edges(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_lp_edges(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_air_ra_lp_edges_succs(al_at(al_at(Blks, I), 5), I, N, nil, Acc)
            )
    end.

%% Predecessors of the edges `es` (sorted by successor), in order, consed onto `tail`.
xa_air_ra_lp_dat(Es, Acc, Tail) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> xa_rev_prepend(Acc, Tail);
        false -> xa_air_ra_lp_dat(al_cdr(Es), al_cons(al_cdr(al_car(Es)), Acc), Tail)
    end.

%% Entry end offsets of blocks `s..n-1` from the edges `es` sorted by successor (`k`: the running end, `acc`: the reversed
%% ends so far), consed onto `tail`.
xa_air_ra_lp_ends(Es, S, N, K, Acc, Tail) ->
    case (S >= N) of
        true -> xa_rev_prepend(Acc, Tail);
        false -> case ((is_list(Es) andalso Es =/= []) andalso (al_car(al_car(Es)) =:= S)) of
            true -> xa_air_ra_lp_ends(al_cdr(Es), S, N, al_wrap((K + 1)), Acc, Tail);
            false -> xa_air_ra_lp_ends(Es, al_wrap((S + 1)), N, K, al_cons(K, Acc), Tail)
        end
    end.

%% Predecessor table of the `n` blocks of `blks` (see the section comment).
xa_air_ra_liv_preds_pv(Blks, N) ->
    Nsucc = xa_air_ra_lp_nsucc(Blks, 0, N, 0),
    case ((Nsucc > 6) andalso (al_wrap((al_wrap((2 * N)) + Nsucc)) =< 4000)) of
        true ->
            xa_air_ra_lp_fill(
                Blks,
                0,
                N,
                xa_air_ra_lp_starts(
                    xa_air_ra_lp_count(Blks, 0, N, al_vec(lists:duplicate(al_wrap((al_wrap((2 * N)) + Nsucc)), 0))),
                    0,
                    N,
                    0
                )
            );
        false ->
            Es = xa_air_ra_sort_car(xa_air_ra_lp_edges(Blks, 0, N, nil)),
            al_vec(xa_air_ra_lp_ends(Es, 0, N, 0, nil, xa_air_ra_pa_rep(0, N, xa_air_ra_lp_dat(Es, nil, nil))))
    end.

%% Index (relative to `2 * nblks`) of the first predecessor entry of block `b` in table `pv`.
xa_air_ra_lp_start(Pv, B) ->
    case (B =:= 0) of
        true -> 0;
        false -> al_at(Pv, al_wrap((B - 1)))
    end.

%% In-place fill of a fresh block-set word vector with the blocks of `bs` (the word form of xa-air-ra-bset-add).
% local
% !unique: W: !i64-vec, -> !i64-vec
% -spec xa_air_ra_bset_fill(any(), list(integer())) -> list(integer()).
xa_air_ra_bset_fill(Bs, W) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> W;
        false ->
            B = al_car(Bs),
            K = (B bsr 5),
            xa_air_ra_bset_fill(
                al_cdr(Bs),
                i64_vec_set(W, K, (al_at(W, K) bor al_wrap((1 bsl ((B band 31) band 63)))))
            )
    end.

%% Persistent block-indexed arrays of the general liveness solver: a vector of 32-slot chunk vectors, so an update
%% copies one chunk and the chunk vector instead of a map path. `n` nil entries, all chunks sharing one empty chunk.
xa_air_ra_pa_new(N) ->
    xa_air_list_to_vec(xa_air_ra_pa_rep(xa_air_list_to_vec(xa_air_ra_lx_nils(32, nil)), (al_wrap((N + 31)) bsr 5), nil)).

%% `k` copies of `x` consed onto `acc`.
xa_air_ra_pa_rep(X, K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_ra_pa_rep(X, al_wrap((K - 1)), al_cons(X, Acc))
    end.

%% Entry `i` of persistent array `pa`.
xa_air_ra_pa_ref(Pa, I) ->
    al_at(al_at(Pa, (I bsr 5)), (I band 31)).

%% Persistent array `pa` with entry `i` set to `v`.
xa_air_ra_pa_set(Pa, I, V) ->
    C = (I bsr 5),
    vec_set(Pa, C, vec_set(al_at(Pa, C), (I band 31), V)).

%% Block-indexed vector of the entries `[i, n)` of persistent array `pa`.
xa_air_ra_pa_to_vec(Pa, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> xa_air_ra_pa_to_vec(Pa, al_wrap((I + 1)), N, al_cons(xa_air_ra_pa_ref(Pa, I), Acc))
    end.

%% Precomputes per-block use, def, param and edge-copy tables before the general liveness worklist (`lim`: the vreg id
%% bound of the block-set use/def scan, 0 for maps).
xa_air_ra_liv_precompute_loop(Blks, I, Nblks, Lim, UseAcc, DefAcc, ParamAcc, EcAcc) ->
    case (I >= Nblks) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(UseAcc)),
                xa_air_list_to_vec(lists:reverse(DefAcc)),
                xa_air_list_to_vec(lists:reverse(ParamAcc)),
                xa_air_list_to_vec(lists:reverse(EcAcc))
            ];
        false ->
            Blk = al_at(Blks, I),
            Minsts = al_at(Blk, 4),
            Ud = xa_air_ra_liv_blk_ud(Minsts, Lim),
            PIset = xa_air_ra_iset_from_list(al_at(Blk, 3)),
            EcMap = xa_air_ra_liv_ec_map_loop(al_at(Blk, 6), nil),
            xa_air_ra_liv_precompute_loop(
                Blks,
                al_wrap((I + 1)),
                Nblks,
                Lim,
                al_cons(al_car(Ud), UseAcc),
                al_cons(al_cdr(Ud), DefAcc),
                al_cons(PIset, ParamAcc),
                al_cons(EcMap, EcAcc)
            )
    end.

%% Initial queued-block set of the liveness worklists holding the blocks of `bs`: a fixnum bitmask for at most 60
%% blocks, else a block-set word vector (xa-air-ra-bset-has).
xa_air_ra_liv_wl_init(Bs, Nblks) ->
    case (Nblks =< 60) of
        true -> xa_air_ra_bm_from_list_loop(Bs, 0);
        false -> xa_air_ra_bset_fill(Bs, al_vec(lists:duplicate(al_wrap(((Nblks bsr 5) + 1)), 0)))
    end.

%% Enqueues the predecessor entries `pv[base + k]` (`k` in [k, e)) not already in the queued-block set `in-wl`; returns
%% `(cons q in-wl)`.
xa_air_ra_liv_q_push_pv(Pv, Base, K, E, Q, InWl) ->
    case (K >= E) of
        true -> al_cons(Q, InWl);
        false ->
            B = al_at(Pv, al_wrap((Base + K))),
            case al_truthy(xa_air_ra_bset_has(InWl, B)) of
                true -> xa_air_ra_liv_q_push_pv(Pv, Base, al_wrap((K + 1)), E, Q, InWl);
                false ->
                    xa_air_ra_liv_q_push_pv(
                        Pv,
                        Base,
                        al_wrap((K + 1)),
                        E,
                        xa_air_ra_q_push(B, Q),
                        xa_air_ra_bset_add(InWl, B)
                    )
            end
    end.

%% Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets
%% (`live-in`: a persistent array, xa-air-ra-pa-ref).
xa_air_ra_liv_compute_out(Succs, Nblks, LiveIn, ParamVec, EcMap, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < Nblks)) of
                true ->
                    SIn = xa_air_ra_pa_ref(LiveIn, S),
                    EcSrcs = xa_air_ra_alist_get_int(S, EcMap),
                    Acc1 = case (SIn =:= nil orelse SIn =:= []) of
                        true -> Acc;
                        false -> xa_air_ra_iset_union_diff(Acc, SIn, al_at(ParamVec, S))
                    end,
                    xa_air_ra_liv_compute_out(
                        al_cdr(Succs),
                        Nblks,
                        LiveIn,
                        ParamVec,
                        EcMap,
                        case (EcSrcs =:= nil orelse EcSrcs =:= []) of
                            true -> Acc1;
                            false -> xa_air_ra_iset_union(Acc1, EcSrcs)
                        end
                    );
                false -> xa_air_ra_liv_compute_out(al_cdr(Succs), Nblks, LiveIn, ParamVec, EcMap, Acc)
            end
    end.

%% Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints (persistent arrays) with an iteration
%% cap against DoS; predecessors come from the table `pv`, queued blocks are the block set `in-wl`.
xa_air_ra_liv_wl_loop(Q, InWl, Blks, Nblks, UseVec, DefVec, ParamVec, EcVec, Pv, LiveIn, LiveOut, Iters, MaxIters) ->
    case al_truthy(xa_air_ra_q_empty_p(Q)) of
        true -> [LiveIn, LiveOut, Iters, nil];
        false -> case ((MaxIters > 0) andalso (Iters >= MaxIters)) of
            true -> [LiveIn, LiveOut, Iters, true];
            false -> Pop = xa_air_ra_q_pop(Q),
            Bid = al_car(Pop),
            Q1 = al_cdr(Pop),
            InWl1 = xa_air_ra_bset_del(InWl, Bid),
            Blk = al_at(Blks, Bid),
            NewOut = xa_air_ra_liv_compute_out(al_at(Blk, 5), Nblks, LiveIn, ParamVec, al_at(EcVec, Bid), nil),
            OldIn = xa_air_ra_pa_ref(LiveIn, Bid),
            OldOut = xa_air_ra_pa_ref(LiveOut, Bid),
            OutSame = xa_air_ra_iset_eq_p(OldOut, NewOut),
            KeepIn = case al_truthy(OutSame) of true -> (not (OldIn =:= nil orelse OldIn =:= [])); false -> nil end,
            NewIn = case al_truthy(KeepIn) of
                true -> OldIn;
                false -> xa_air_ra_iset_union_diff(al_at(UseVec, Bid), NewOut, al_at(DefVec, Bid))
            end,
            LiveOut1 = case al_truthy(OutSame) of
                true -> LiveOut;
                false -> xa_air_ra_pa_set(LiveOut, Bid, NewOut)
            end,
            case (al_truthy(KeepIn) orelse al_truthy(xa_air_ra_iset_eq_p(OldIn, NewIn))) of
                true ->
                    xa_air_ra_liv_wl_loop(
                        Q1,
                        InWl1,
                        Blks,
                        Nblks,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        LiveIn,
                        LiveOut1,
                        al_wrap((Iters + 1)),
                        MaxIters
                    );
                false ->
                    Pr = xa_air_ra_liv_q_push_pv(
                        Pv,
                        al_wrap((2 * Nblks)),
                        xa_air_ra_lp_start(Pv, Bid),
                        al_at(Pv, Bid),
                        Q1,
                        InWl1
                    ),
                    xa_air_ra_liv_wl_loop(
                        al_car(Pr),
                        al_cdr(Pr),
                        Blks,
                        Nblks,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        xa_air_ra_pa_set(LiveIn, Bid, NewIn),
                        LiveOut1,
                        al_wrap((Iters + 1)),
                        MaxIters
                    )
            end
        end
    end.

%% Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
xa_air_ra_liv_vregs_bm_ok_p(Vregs, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < 60)) of
                true -> xa_air_ra_liv_vregs_bm_ok_p(Vregs, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Accumulates upward-exposed uses into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
xa_air_ra_liv_bm_scan_uses(Opnds, DefBm, UseBm) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> UseBm;
        false -> case (UseBm < 0) of
            true -> -1;
            false -> V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 60)) of
                true -> -1;
                false ->
                    Bit = al_wrap((1 bsl (V band 63))),
                    case ((DefBm band Bit) =:= 0) of
                        true -> xa_air_ra_liv_bm_scan_uses(al_cdr(Opnds), DefBm, (UseBm bor Bit));
                        false -> xa_air_ra_liv_bm_scan_uses(al_cdr(Opnds), DefBm, UseBm)
                    end
            end
        end
    end.

%% Accumulates block definitions into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
xa_air_ra_liv_bm_scan_defs(Opnds, DefBm) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> DefBm;
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 60)) of
                true -> -1;
                false -> xa_air_ra_liv_bm_scan_defs(al_cdr(Opnds), (DefBm bor al_wrap((1 bsl (V band 63)))))
            end
    end.

%% Scans one block's instructions into `(use-bm def-bm has-arena)` bitmasks, returning `nil` if any vreg ID >= 60.
xa_air_ra_liv_bm_blk_ud_insts(Minsts, I, N, UseBm, DefBm, HasA) ->
    case (I >= N) of
        true -> [UseBm, DefBm, HasA];
        false ->
            Mi = al_at(Minsts, I),
            Ha = case HasA of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not ((al_at(Mi, 4) band 16) =:= 0))
            end,
            Ubm = xa_air_ra_liv_bm_scan_uses(al_at(Mi, 1), DefBm, UseBm),
            case (Ubm < 0) of
                true -> nil;
                false ->
                    Dbm = xa_air_ra_liv_bm_scan_defs(al_at(Mi, 2), DefBm),
                    case (Dbm < 0) of
                        true -> nil;
                        false -> xa_air_ra_liv_bm_blk_ud_insts(Minsts, al_wrap((I + 1)), N, Ubm, Dbm, Ha)
                    end
            end
    end.

%% Encodes outgoing edge-copy source vregs into a 60-bit bitmask for the fast liveness path.
xa_air_ra_liv_bm_ec_srcs(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            V = al_cdr(al_car(Pairs)),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 60)) of
                true -> -1;
                false -> xa_air_ra_liv_bm_ec_srcs(al_cdr(Pairs), (Acc bor al_wrap((1 bsl (V band 63)))))
            end
    end.

%% Builds a per-successor association list of edge-copy source bitmasks (`(vec)` when the block has no edge copies),
%% returning `nil` if fallback to general sets is needed.
xa_air_ra_liv_bm_ec_map_loop(Ecs, EcMap) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true ->
            case (EcMap =:= nil orelse EcMap =:= []) of
                true -> al_vec([]);
                false -> EcMap
            end;
        false ->
            E = al_car(Ecs),
            Sbid = al_nth(0, E),
            Srcs = xa_air_ra_liv_bm_ec_srcs(al_nth(1, E), 0),
            case (Srcs < 0) of
                true -> nil;
                false ->
                    Prev = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(Sbid, EcMap)
                    end,
                    Merged = case (Prev =:= nil orelse Prev =:= []) of
                        true -> Srcs;
                        false -> (Prev bor Srcs)
                    end,
                    xa_air_ra_liv_bm_ec_map_loop(
                        al_cdr(Ecs),
                        xa_air_ra_alist_put_int(
                            Sbid,
                            Merged,
                            case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                                true -> nil;
                                false -> EcMap
                            end,
                            nil
                        )
                    )
            end
    end.

%% Precomputes bitmask use/def/param/edge-copy tables and arena presence for small-vreg functions; returns
%% `(use-vec def-vec param-vec ec-vec has-arena)` or nil when an id needs the general solver.
xa_air_ra_liv_bm_precompute_loop(Blks, I, Nblks, UseAcc, DefAcc, ParamAcc, EcAcc, HasA) ->
    case (I >= Nblks) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(UseAcc)),
                xa_air_list_to_vec(lists:reverse(DefAcc)),
                xa_air_list_to_vec(lists:reverse(ParamAcc)),
                xa_air_list_to_vec(lists:reverse(EcAcc)),
                HasA
            ];
        false ->
            Blk = al_at(Blks, I),
            Minsts = al_at(Blk, 4),
            Ud = xa_air_ra_liv_bm_blk_ud_insts(Minsts, 0, al_len(Minsts), 0, 0, HasA),
            case (Ud =:= nil orelse Ud =:= []) of
                true -> nil;
                false ->
                    PBm = xa_air_ra_bm_from_list_loop(al_at(Blk, 3), 0),
                    case (PBm < 0) of
                        true -> nil;
                        false ->
                            EcMap = xa_air_ra_liv_bm_ec_map_loop(al_at(Blk, 6), nil),
                            case (EcMap =:= nil orelse EcMap =:= []) of
                                true -> nil;
                                false ->
                                    xa_air_ra_liv_bm_precompute_loop(
                                        Blks,
                                        al_wrap((I + 1)),
                                        Nblks,
                                        al_cons(al_nth(0, Ud), UseAcc),
                                        al_cons(al_nth(1, Ud), DefAcc),
                                        al_cons(PBm, ParamAcc),
                                        al_cons(EcMap, EcAcc),
                                        al_nth(2, Ud)
                                    )
                            end
                    end
            end
    end.

%% Initial bitmask-solver state: `2W*n + n + W` zeros with the queued flags of `bs` set when `wl` is -1.
% local
% !unique: -> !i64-vec
% -spec xa_air_ra_liv_st_new(any(), any(), any(), any()) -> list(integer()).
xa_air_ra_liv_st_new(Bs, Wl, W, N) ->
    St = al_vec(lists:duplicate(al_wrap((al_wrap((al_wrap((al_wrap((2 * W)) * N)) + N)) + W)), 0)),
    case (Wl < 0) of
        true -> xa_air_ra_liv_st_flags(Bs, al_wrap((al_wrap((2 * W)) * N)), St);
        false -> St
    end.

%% Sets the queued flags (base slot `base`) of the blocks of `bs`.
% local
% !unique: St: !i64-vec, -> !i64-vec
% -spec xa_air_ra_liv_st_flags(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_liv_st_flags(Bs, Base, St) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> St;
        false -> xa_air_ra_liv_st_flags(al_cdr(Bs), Base, i64_vec_set(St, al_wrap((Base + al_car(Bs))), 1))
    end.

%% Initial queued set `wl` of a bitmask solver: the fixnum mask of `bs` for at most 60 blocks, else -1 (flags in `st`).
xa_air_ra_liv_st_wl(Bs, Nblks) ->
    case (Nblks =< 60) of
        true ->
            B0 = xa_air_ra_bm_from_list_loop(Bs, 0),
            case (B0 < 0) of
                true -> -1;
                false -> B0
            end;
        false -> -1
    end.

%% 60-bit live-out of a block: ORs `(live-in(S) & ~params(S)) | ec-srcs(B->S)` over its successors `succs` into the
%% scratch slot `st[3n]`.
% local
% !unique: St: !i64-vec, -> !i64-vec
% -spec xa_air_ra_liv_bm_out(any(), any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_liv_bm_out(Succs, N, ParamVec, EcMap, Acc, St) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> i64_vec_set(St, al_wrap((3 * N)), Acc);
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N)) of
                true ->
                    Ec0 = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(S, EcMap)
                    end,
                    EdgeLive = (xa_air_ra_bm_andnot(al_at(St, S), al_at(ParamVec, S)) bor case (Ec0 =:= nil orelse Ec0 =:= []) of
    true -> 0;
    false -> Ec0
end),
                    xa_air_ra_liv_bm_out(al_cdr(Succs), N, ParamVec, EcMap, (Acc bor EdgeLive), St);
                false -> xa_air_ra_liv_bm_out(al_cdr(Succs), N, ParamVec, EcMap, Acc, St)
            end
    end.

%% 60-bit worklist (see the section comment): one state read per successor and at most two writes per work item.
% local
% !unique: St: !i64-vec
% -spec xa_air_ra_liv_bm_wl_loop(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), list(integer()), any(), any()) -> any().
xa_air_ra_liv_bm_wl_loop(Q, Wl, K, E, Blks, N, UseVec, DefVec, ParamVec, EcVec, Pv, St, Iters, MaxIters) ->
    case (K < E) of
        true -> B = al_at(Pv, al_wrap((al_wrap((2 * N)) + K))),
        case (Wl >= 0) of
            true -> Bit = al_wrap((1 bsl (B band 63))),
            case ((Wl band Bit) =:= 0) of
                true ->
                    xa_air_ra_liv_bm_wl_loop(
                        xa_air_ra_q_push(B, Q),
                        (Wl bor Bit),
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    );
                false ->
                    xa_air_ra_liv_bm_wl_loop(
                        Q,
                        Wl,
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    )
            end;
            false -> case (al_at(St, al_wrap((al_wrap((2 * N)) + B))) =:= 0) of
                true -> xa_air_ra_liv_bm_wl_loop(
                    xa_air_ra_q_push(B, Q),
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    i64_vec_set(St, al_wrap((al_wrap((2 * N)) + B)), 1),
                    Iters,
                    MaxIters
                );
                false -> xa_air_ra_liv_bm_wl_loop(
                    Q,
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    St,
                    Iters,
                    MaxIters
                )
            end
        end;
        false -> case al_truthy(xa_air_ra_q_empty_p(Q)) of
            true -> [St, Iters, nil];
            false -> case ((MaxIters > 0) andalso (Iters >= MaxIters)) of
                true -> [St, Iters, true];
                false -> Pop = xa_air_ra_q_pop(Q),
                Bid = al_car(Pop),
                Q1 = al_cdr(Pop),
                St1 = case (Wl < 0) of
                    true -> i64_vec_set(St, al_wrap((al_wrap((2 * N)) + Bid)), 0);
                    false -> St
                end,
                St2 = xa_air_ra_liv_bm_out(al_at(al_at(Blks, Bid), 5), N, ParamVec, al_at(EcVec, Bid), 0, St1),
                NewOut = al_at(St2, al_wrap((3 * N))),
                NewIn = (al_at(UseVec, Bid) bor xa_air_ra_bm_andnot(NewOut, al_at(DefVec, Bid))),
                SameIn = (NewIn =:= al_at(St2, Bid)),
                St3 = case (al_truthy(SameIn) andalso (NewOut =:= al_at(St2, al_wrap((N + Bid))))) of
                    true -> St2;
                    false -> i64_vec_set(i64_vec_set(St2, Bid, NewIn), al_wrap((N + Bid)), NewOut)
                end,
                Wl1 = case (Wl < 0) of
                    true -> Wl;
                    false -> xa_air_ra_bm_andnot(Wl, al_wrap((1 bsl (Bid band 63))))
                end,
                case al_truthy(SameIn) of
                    true ->
                        xa_air_ra_liv_bm_wl_loop(
                            Q1,
                            Wl1,
                            0,
                            0,
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St3,
                            al_wrap((Iters + 1)),
                            MaxIters
                        );
                    false ->
                        xa_air_ra_liv_bm_wl_loop(
                            Q1,
                            Wl1,
                            xa_air_ra_lp_start(Pv, Bid),
                            al_at(Pv, Bid),
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St3,
                            al_wrap((Iters + 1)),
                            MaxIters
                        )
                end
            end
        end
    end.

%% Decodes the live-in and live-out masks of blocks [i, n) of a 60-bit solver state `st` in one pass.
xa_air_ra_liv_bm_decode(I, N, St, Ins, Outs) ->
    case (I >= N) of
        true -> al_cons(xa_air_list_to_vec(lists:reverse(Ins)), xa_air_list_to_vec(lists:reverse(Outs)));
        false ->
            xa_air_ra_liv_bm_decode(
                al_wrap((I + 1)),
                N,
                St,
                al_cons(xa_air_ra_bm_to_list(al_at(St, I)), Ins),
                al_cons(xa_air_ra_bm_to_list(al_at(St, al_wrap((N + I)))), Outs)
            )
    end.

%% General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
xa_air_ra_liveness_general(Mfn, Order, MaxIters) ->
    Blks = al_at(Mfn, 3),
    Nblks = al_len(Blks),
    Vregs = al_at(Mfn, 2),
    Nv = al_len(Vregs),
    Lim = case ((Nv =< 1024) andalso al_truthy(xa_air_ra_liv_vregs_lim_ok_p(Vregs, 0, Nv, Nv))) of
        true -> Nv;
        false -> 0
    end,
    Pre = xa_air_ra_liv_precompute_loop(Blks, 0, Nblks, Lim, nil, nil, nil, nil),
    InitFront = lists:reverse(Order),
    EffMax = case (is_number(MaxIters) andalso (MaxIters > 0)) of
        true -> MaxIters;
        false -> al_wrap((Nblks * 32))
    end,
    Res = xa_air_ra_liv_wl_loop(
        [InitFront],
        xa_air_ra_liv_wl_init(InitFront, Nblks),
        Blks,
        Nblks,
        al_nth(0, Pre),
        al_nth(1, Pre),
        al_nth(2, Pre),
        al_nth(3, Pre),
        xa_air_ra_liv_preds_pv(Blks, Nblks),
        xa_air_ra_pa_new(Nblks),
        xa_air_ra_pa_new(Nblks),
        0,
        EffMax
    ),
    [
        xa_air_ra_pa_to_vec(al_nth(0, Res), 0, Nblks, nil),
        xa_air_ra_pa_to_vec(al_nth(1, Res), 0, Nblks, nil),
        al_nth(2, Res),
        al_nth(3, Res),
        true
    ].

%% Checks whether all vregs carry valid IDs in `0..lim-1` so a fixed-width bitmask liveness solver applies.
xa_air_ra_liv_vregs_lim_ok_p(Vregs, I, N, Lim) ->
    case (I >= N) of
        true -> true;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < Lim)) of
                true -> xa_air_ra_liv_vregs_lim_ok_p(Vregs, al_wrap((I + 1)), N, Lim);
                false -> nil
            end
    end.

%% 2-word (120-bit) bitmask liveness helpers for functions with 61..120 vregs.
%% Scans instruction use operands into a 2-word `(lo . hi)` use bitmask, skipping vregs already defined in the block.
xa_air_ra_liv_bm2_scan_uses(Opnds, D0, D1, U0, U1) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(U0, U1);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 120)) of
                true -> nil;
                false -> case (V < 60) of
                    true -> Bit = al_wrap((1 bsl (V band 63))),
                    xa_air_ra_liv_bm2_scan_uses(
                        al_cdr(Opnds),
                        D0,
                        D1,
                        case ((D0 band Bit) =:= 0) of
                            true -> (U0 bor Bit);
                            false -> U0
                        end,
                        U1
                    );
                    false -> Bit_1 = al_wrap((1 bsl (al_wrap((V - 60)) band 63))),
                    xa_air_ra_liv_bm2_scan_uses(
                        al_cdr(Opnds),
                        D0,
                        D1,
                        U0,
                        case ((D1 band Bit_1) =:= 0) of
                            true -> (U1 bor Bit_1);
                            false -> U1
                        end
                    )
                end
            end
    end.

%% Scans instruction def operands into a 2-word `(lo . hi)` def bitmask.
xa_air_ra_liv_bm2_scan_defs(Opnds, D0, D1) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_cons(D0, D1);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 120)) of
                true -> nil;
                false -> case (V < 60) of
                    true -> xa_air_ra_liv_bm2_scan_defs(al_cdr(Opnds), (D0 bor al_wrap((1 bsl (V band 63)))), D1);
                    false -> xa_air_ra_liv_bm2_scan_defs(
                        al_cdr(Opnds),
                        D0,
                        (D1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63))))
                    )
                end
            end
    end.

%% Computes 2-word `(use-pair def-pair has-arena)` for one block's instructions.
xa_air_ra_liv_bm2_blk_ud(Minsts, I, N, U0, U1, D0, D1, HasA) ->
    case (I >= N) of
        true -> [al_cons(U0, U1), al_cons(D0, D1), HasA];
        false ->
            Mi = al_at(Minsts, I),
            Ha = case HasA of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not ((al_at(Mi, 4) band 16) =:= 0))
            end,
            Ur = xa_air_ra_liv_bm2_scan_uses(al_at(Mi, 1), D0, D1, U0, U1),
            case (Ur =:= nil orelse Ur =:= []) of
                true -> nil;
                false ->
                    Dr = xa_air_ra_liv_bm2_scan_defs(al_at(Mi, 2), D0, D1),
                    case (Dr =:= nil orelse Dr =:= []) of
                        true -> nil;
                        false ->
                            xa_air_ra_liv_bm2_blk_ud(
                                Minsts,
                                al_wrap((I + 1)),
                                N,
                                al_car(Ur),
                                al_cdr(Ur),
                                al_car(Dr),
                                al_cdr(Dr),
                                Ha
                            )
                    end
            end
    end.

%% Encodes a list of vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
xa_air_ra_bm2_from_list(Xs, W0, W1) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(W0, W1);
        false ->
            V = al_car(Xs),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 120)) of
                true -> nil;
                false -> case (V < 60) of
                    true -> xa_air_ra_bm2_from_list(al_cdr(Xs), (W0 bor al_wrap((1 bsl (V band 63)))), W1);
                    false -> xa_air_ra_bm2_from_list(al_cdr(Xs), W0, (W1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63)))))
                end
            end
    end.

%% Encodes edge-copy source vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
xa_air_ra_liv_bm2_ec_srcs(Pairs, W0, W1) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_cons(W0, W1);
        false ->
            V = al_cdr(al_car(Pairs)),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 120)) of
                true -> nil;
                false -> case (V < 60) of
                    true -> xa_air_ra_liv_bm2_ec_srcs(al_cdr(Pairs), (W0 bor al_wrap((1 bsl (V band 63)))), W1);
                    false -> xa_air_ra_liv_bm2_ec_srcs(al_cdr(Pairs), W0, (W1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63)))))
                end
            end
    end.

%% Builds a per-successor assoc list of 2-word edge-copy source bitmasks, or nil if out-of-range.
xa_air_ra_liv_bm2_ec_map(Ecs, EcMap) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true ->
            case (EcMap =:= nil orelse EcMap =:= []) of
                true -> al_vec([]);
                false -> EcMap
            end;
        false ->
            E = al_car(Ecs),
            Sbid = al_nth(0, E),
            Srcs = xa_air_ra_liv_bm2_ec_srcs(al_nth(1, E), 0, 0),
            case (Srcs =:= nil orelse Srcs =:= []) of
                true -> nil;
                false ->
                    Prev = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(Sbid, EcMap)
                    end,
                    Merged = case (Prev =:= nil orelse Prev =:= []) of
                        true -> Srcs;
                        false -> al_cons((al_car(Prev) bor al_car(Srcs)), (al_cdr(Prev) bor al_cdr(Srcs)))
                    end,
                    xa_air_ra_liv_bm2_ec_map(
                        al_cdr(Ecs),
                        xa_air_ra_alist_put_int(
                            Sbid,
                            Merged,
                            case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                                true -> nil;
                                false -> EcMap
                            end,
                            nil
                        )
                    )
            end
    end.

%% Precomputes 2-word bitmask tables and arena presence across all blocks; returns
%% `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
xa_air_ra_liv_bm2_precompute(Blks, I, Nblks, UseAcc, DefAcc, ParamAcc, EcAcc, HasA) ->
    case (I >= Nblks) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(UseAcc)),
                xa_air_list_to_vec(lists:reverse(DefAcc)),
                xa_air_list_to_vec(lists:reverse(ParamAcc)),
                xa_air_list_to_vec(lists:reverse(EcAcc)),
                HasA
            ];
        false ->
            Blk = al_at(Blks, I),
            Minsts = al_at(Blk, 4),
            Ud = xa_air_ra_liv_bm2_blk_ud(Minsts, 0, al_len(Minsts), 0, 0, 0, 0, HasA),
            case (Ud =:= nil orelse Ud =:= []) of
                true -> nil;
                false ->
                    PBm = xa_air_ra_bm2_from_list(al_at(Blk, 3), 0, 0),
                    case (PBm =:= nil orelse PBm =:= []) of
                        true -> nil;
                        false ->
                            EcMap = xa_air_ra_liv_bm2_ec_map(al_at(Blk, 6), nil),
                            case (EcMap =:= nil orelse EcMap =:= []) of
                                true -> nil;
                                false ->
                                    xa_air_ra_liv_bm2_precompute(
                                        Blks,
                                        al_wrap((I + 1)),
                                        Nblks,
                                        al_cons(al_nth(0, Ud), UseAcc),
                                        al_cons(al_nth(1, Ud), DefAcc),
                                        al_cons(PBm, ParamAcc),
                                        al_cons(EcMap, EcAcc),
                                        al_nth(2, Ud)
                                    )
                            end
                    end
            end
    end.

%% 120-bit live-out of a block over its successors `succs` (live-in words `st[2s]`, `st[2s+1]`) into the scratch
%% slots `st[5n]`, `st[5n+1]`.
% local
% !unique: St: !i64-vec, -> !i64-vec
% -spec xa_air_ra_liv_bm2_out(any(), any(), any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_liv_bm2_out(Succs, N, ParamVec, EcMap, A0, A1, St) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> i64_vec_set(i64_vec_set(St, al_wrap((5 * N)), A0), al_wrap((al_wrap((5 * N)) + 1)), A1);
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N)) of
                true ->
                    Sp = al_at(ParamVec, S),
                    Ec = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(S, EcMap)
                    end,
                    E0 = (xa_air_ra_bm_andnot(al_at(St, al_wrap((2 * S))), al_car(Sp)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_car(Ec)
end),
                    E1 = (xa_air_ra_bm_andnot(al_at(St, al_wrap((al_wrap((2 * S)) + 1))), al_cdr(Sp)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_cdr(Ec)
end),
                    xa_air_ra_liv_bm2_out(al_cdr(Succs), N, ParamVec, EcMap, (A0 bor E0), (A1 bor E1), St);
                false -> xa_air_ra_liv_bm2_out(al_cdr(Succs), N, ParamVec, EcMap, A0, A1, St)
            end
    end.

%% 120-bit worklist (see the bitmask solver section comment, W = 2).
% local
% !unique: St: !i64-vec
% -spec xa_air_ra_liv_bm2_wl_loop(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), list(integer()), any(), any()) -> any().
xa_air_ra_liv_bm2_wl_loop(Q, Wl, K, E, Blks, N, UseVec, DefVec, ParamVec, EcVec, Pv, St, Iters, MaxIters) ->
    case (K < E) of
        true -> B = al_at(Pv, al_wrap((al_wrap((2 * N)) + K))),
        case (Wl >= 0) of
            true -> Bit = al_wrap((1 bsl (B band 63))),
            case ((Wl band Bit) =:= 0) of
                true ->
                    xa_air_ra_liv_bm2_wl_loop(
                        xa_air_ra_q_push(B, Q),
                        (Wl bor Bit),
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    );
                false ->
                    xa_air_ra_liv_bm2_wl_loop(
                        Q,
                        Wl,
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    )
            end;
            false -> case (al_at(St, al_wrap((al_wrap((4 * N)) + B))) =:= 0) of
                true -> xa_air_ra_liv_bm2_wl_loop(
                    xa_air_ra_q_push(B, Q),
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    i64_vec_set(St, al_wrap((al_wrap((4 * N)) + B)), 1),
                    Iters,
                    MaxIters
                );
                false -> xa_air_ra_liv_bm2_wl_loop(
                    Q,
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    St,
                    Iters,
                    MaxIters
                )
            end
        end;
        false -> case al_truthy(xa_air_ra_q_empty_p(Q)) of
            true -> [St, Iters, nil];
            false -> case ((MaxIters > 0) andalso (Iters >= MaxIters)) of
                true -> [St, Iters, true];
                false -> Pop = xa_air_ra_q_pop(Q),
                Bid = al_car(Pop),
                Q1 = al_cdr(Pop),
                St1 = case (Wl < 0) of
                    true -> i64_vec_set(St, al_wrap((al_wrap((4 * N)) + Bid)), 0);
                    false -> St
                end,
                St2 = xa_air_ra_liv_bm2_out(al_at(al_at(Blks, Bid), 5), N, ParamVec, al_at(EcVec, Bid), 0, 0, St1),
                No0 = al_at(St2, al_wrap((5 * N))),
                No1 = al_at(St2, al_wrap((al_wrap((5 * N)) + 1))),
                Uv = al_at(UseVec, Bid),
                Dv = al_at(DefVec, Bid),
                Ni0 = (al_car(Uv) bor xa_air_ra_bm_andnot(No0, al_car(Dv))),
                Ni1 = (al_cdr(Uv) bor xa_air_ra_bm_andnot(No1, al_cdr(Dv))),
                Ib = al_wrap((2 * Bid)),
                Ob = al_wrap((al_wrap((2 * N)) + Ib)),
                InSame = ((Ni0 =:= al_at(St2, Ib)) andalso (Ni1 =:= al_at(St2, al_wrap((Ib + 1))))),
                OutSame = ((No0 =:= al_at(St2, Ob)) andalso (No1 =:= al_at(St2, al_wrap((Ob + 1))))),
                St3 = case al_truthy(OutSame) of
                    true -> St2;
                    false -> i64_vec_set(i64_vec_set(St2, Ob, No0), al_wrap((Ob + 1)), No1)
                end,
                St4 = case al_truthy(InSame) of
                    true -> St3;
                    false -> i64_vec_set(i64_vec_set(St3, Ib, Ni0), al_wrap((Ib + 1)), Ni1)
                end,
                Wl1 = case (Wl < 0) of
                    true -> Wl;
                    false -> xa_air_ra_bm_andnot(Wl, al_wrap((1 bsl (Bid band 63))))
                end,
                case al_truthy(InSame) of
                    true ->
                        xa_air_ra_liv_bm2_wl_loop(
                            Q1,
                            Wl1,
                            0,
                            0,
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St4,
                            al_wrap((Iters + 1)),
                            MaxIters
                        );
                    false ->
                        xa_air_ra_liv_bm2_wl_loop(
                            Q1,
                            Wl1,
                            xa_air_ra_lp_start(Pv, Bid),
                            al_at(Pv, Bid),
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St4,
                            al_wrap((Iters + 1)),
                            MaxIters
                        )
                end
            end
        end
    end.

%% Decodes the 2-word sets of blocks [i, n) at word base `base` of a 120-bit solver state `st` into canonical
%% ascending integer-set lists (a block vector).
xa_air_ra_liv_bm2_decode(St, Base, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            K = al_wrap((Base + al_wrap((2 * I)))),
            xa_air_ra_liv_bm2_decode(
                St,
                Base,
                al_wrap((I + 1)),
                N,
                al_cons(lists:reverse(xa_air_ra_bm_to_list_rev(
                    al_at(St, al_wrap((K + 1))),
                    60,
                    xa_air_ra_bm_to_list_rev(al_at(St, K), 0, nil)
                )), Acc)
            )
    end.

%% 4-word (240-bit) bitmask liveness helpers for functions with 121..240 vregs (zero inner loops).
%% Scans use operands into a 4-word `(vec u0 u1 u2 u3)` bitmask, skipping vregs already defined in the block.
xa_air_ra_liv_bm4_scan_uses(Opnds, D0, D1, D2, D3, U0, U1, U2, U3) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_vec([U0, U1, U2, U3]);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 240)) of
                true -> nil;
                false -> case (V < 120) of
                    true -> case (V < 60) of
                        true ->
                            Bit = al_wrap((1 bsl (V band 63))),
                            xa_air_ra_liv_bm4_scan_uses(
                                al_cdr(Opnds),
                                D0,
                                D1,
                                D2,
                                D3,
                                case ((D0 band Bit) =:= 0) of
                                    true -> (U0 bor Bit);
                                    false -> U0
                                end,
                                U1,
                                U2,
                                U3
                            );
                        false ->
                            Bit_1 = al_wrap((1 bsl (al_wrap((V - 60)) band 63))),
                            xa_air_ra_liv_bm4_scan_uses(
                                al_cdr(Opnds),
                                D0,
                                D1,
                                D2,
                                D3,
                                U0,
                                case ((D1 band Bit_1) =:= 0) of
                                    true -> (U1 bor Bit_1);
                                    false -> U1
                                end,
                                U2,
                                U3
                            )
                    end;
                    false -> case (V < 180) of
                        true -> Bit_2 = al_wrap((1 bsl (al_wrap((V - 120)) band 63))),
                        xa_air_ra_liv_bm4_scan_uses(
                            al_cdr(Opnds),
                            D0,
                            D1,
                            D2,
                            D3,
                            U0,
                            U1,
                            case ((D2 band Bit_2) =:= 0) of
                                true -> (U2 bor Bit_2);
                                false -> U2
                            end,
                            U3
                        );
                        false -> Bit_3 = al_wrap((1 bsl (al_wrap((V - 180)) band 63))),
                        xa_air_ra_liv_bm4_scan_uses(
                            al_cdr(Opnds),
                            D0,
                            D1,
                            D2,
                            D3,
                            U0,
                            U1,
                            U2,
                            case ((D3 band Bit_3) =:= 0) of
                                true -> (U3 bor Bit_3);
                                false -> U3
                            end
                        )
                    end
                end
            end
    end.

%% Scans def operands into a 4-word `(vec d0 d1 d2 d3)` bitmask.
xa_air_ra_liv_bm4_scan_defs(Opnds, D0, D1, D2, D3) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_vec([D0, D1, D2, D3]);
        false ->
            V = al_at(al_car(Opnds), 1),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 240)) of
                true -> nil;
                false -> case (V < 120) of
                    true -> case (V < 60) of
                        true -> xa_air_ra_liv_bm4_scan_defs(al_cdr(Opnds), (D0 bor al_wrap((1 bsl (V band 63)))), D1, D2, D3);
                        false ->
                            xa_air_ra_liv_bm4_scan_defs(
                                al_cdr(Opnds),
                                D0,
                                (D1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63)))),
                                D2,
                                D3
                            )
                    end;
                    false -> case (V < 180) of
                        true -> xa_air_ra_liv_bm4_scan_defs(
                            al_cdr(Opnds),
                            D0,
                            D1,
                            (D2 bor al_wrap((1 bsl (al_wrap((V - 120)) band 63)))),
                            D3
                        );
                        false -> xa_air_ra_liv_bm4_scan_defs(
                            al_cdr(Opnds),
                            D0,
                            D1,
                            D2,
                            (D3 bor al_wrap((1 bsl (al_wrap((V - 180)) band 63))))
                        )
                    end
                end
            end
    end.

%% Computes 4-word `(use-vec def-vec has-arena)` for one block's instructions.
xa_air_ra_liv_bm4_blk_ud(Minsts, I, N, U0, U1, U2, U3, D0, D1, D2, D3, HasA) ->
    case (I >= N) of
        true -> [al_vec([U0, U1, U2, U3]), al_vec([D0, D1, D2, D3]), HasA];
        false ->
            Mi = al_at(Minsts, I),
            Ha = case HasA of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not ((al_at(Mi, 4) band 16) =:= 0))
            end,
            Ur = xa_air_ra_liv_bm4_scan_uses(al_at(Mi, 1), D0, D1, D2, D3, U0, U1, U2, U3),
            case (Ur =:= nil orelse Ur =:= []) of
                true -> nil;
                false ->
                    Dr = xa_air_ra_liv_bm4_scan_defs(al_at(Mi, 2), D0, D1, D2, D3),
                    case (Dr =:= nil orelse Dr =:= []) of
                        true -> nil;
                        false ->
                            xa_air_ra_liv_bm4_blk_ud(
                                Minsts,
                                al_wrap((I + 1)),
                                N,
                                al_at(Ur, 0),
                                al_at(Ur, 1),
                                al_at(Ur, 2),
                                al_at(Ur, 3),
                                al_at(Dr, 0),
                                al_at(Dr, 1),
                                al_at(Dr, 2),
                                al_at(Dr, 3),
                                Ha
                            )
                    end
            end
    end.

%% Encodes integer IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
xa_air_ra_bm4_from_list(Xs, W0, W1, W2, W3) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([W0, W1, W2, W3]);
        false ->
            V = al_car(Xs),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 240)) of
                true -> nil;
                false -> case (V < 120) of
                    true -> case (V < 60) of
                        true -> xa_air_ra_bm4_from_list(al_cdr(Xs), (W0 bor al_wrap((1 bsl (V band 63)))), W1, W2, W3);
                        false ->
                            xa_air_ra_bm4_from_list(
                                al_cdr(Xs),
                                W0,
                                (W1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63)))),
                                W2,
                                W3
                            )
                    end;
                    false -> case (V < 180) of
                        true -> xa_air_ra_bm4_from_list(
                            al_cdr(Xs),
                            W0,
                            W1,
                            (W2 bor al_wrap((1 bsl (al_wrap((V - 120)) band 63)))),
                            W3
                        );
                        false -> xa_air_ra_bm4_from_list(
                            al_cdr(Xs),
                            W0,
                            W1,
                            W2,
                            (W3 bor al_wrap((1 bsl (al_wrap((V - 180)) band 63))))
                        )
                    end
                end
            end
    end.

%% Encodes edge-copy source vreg IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
xa_air_ra_liv_bm4_ec_srcs(Pairs, W0, W1, W2, W3) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_vec([W0, W1, W2, W3]);
        false ->
            V = al_cdr(al_car(Pairs)),
            case ((not is_number(V)) orelse (V < 0) orelse (V >= 240)) of
                true -> nil;
                false -> case (V < 120) of
                    true -> case (V < 60) of
                        true -> xa_air_ra_liv_bm4_ec_srcs(al_cdr(Pairs), (W0 bor al_wrap((1 bsl (V band 63)))), W1, W2, W3);
                        false ->
                            xa_air_ra_liv_bm4_ec_srcs(
                                al_cdr(Pairs),
                                W0,
                                (W1 bor al_wrap((1 bsl (al_wrap((V - 60)) band 63)))),
                                W2,
                                W3
                            )
                    end;
                    false -> case (V < 180) of
                        true -> xa_air_ra_liv_bm4_ec_srcs(
                            al_cdr(Pairs),
                            W0,
                            W1,
                            (W2 bor al_wrap((1 bsl (al_wrap((V - 120)) band 63)))),
                            W3
                        );
                        false -> xa_air_ra_liv_bm4_ec_srcs(
                            al_cdr(Pairs),
                            W0,
                            W1,
                            W2,
                            (W3 bor al_wrap((1 bsl (al_wrap((V - 180)) band 63))))
                        )
                    end
                end
            end
    end.

%% Builds a per-successor assoc list of 4-word edge-copy source bitmasks, or nil if out-of-range.
xa_air_ra_liv_bm4_ec_map(Ecs, EcMap) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true ->
            case (EcMap =:= nil orelse EcMap =:= []) of
                true -> al_vec([]);
                false -> EcMap
            end;
        false ->
            E = al_car(Ecs),
            Sbid = al_nth(0, E),
            Srcs = xa_air_ra_liv_bm4_ec_srcs(al_nth(1, E), 0, 0, 0, 0),
            case (Srcs =:= nil orelse Srcs =:= []) of
                true -> nil;
                false ->
                    Prev = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(Sbid, EcMap)
                    end,
                    Merged = case (Prev =:= nil orelse Prev =:= []) of
                        true -> Srcs;
                        false ->
                            al_vec([
                                (al_at(Prev, 0) bor al_at(Srcs, 0)),
                                (al_at(Prev, 1) bor al_at(Srcs, 1)),
                                (al_at(Prev, 2) bor al_at(Srcs, 2)),
                                (al_at(Prev, 3) bor al_at(Srcs, 3))
                            ])
                    end,
                    xa_air_ra_liv_bm4_ec_map(
                        al_cdr(Ecs),
                        xa_air_ra_alist_put_int(
                            Sbid,
                            Merged,
                            case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                                true -> nil;
                                false -> EcMap
                            end,
                            nil
                        )
                    )
            end
    end.

%% Precomputes 4-word bitmask tables and arena presence across all blocks; returns
%% `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
xa_air_ra_liv_bm4_precompute(Blks, I, Nblks, UseAcc, DefAcc, ParamAcc, EcAcc, HasA) ->
    case (I >= Nblks) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(UseAcc)),
                xa_air_list_to_vec(lists:reverse(DefAcc)),
                xa_air_list_to_vec(lists:reverse(ParamAcc)),
                xa_air_list_to_vec(lists:reverse(EcAcc)),
                HasA
            ];
        false ->
            Blk = al_at(Blks, I),
            Minsts = al_at(Blk, 4),
            Ud = xa_air_ra_liv_bm4_blk_ud(Minsts, 0, al_len(Minsts), 0, 0, 0, 0, 0, 0, 0, 0, HasA),
            case (Ud =:= nil orelse Ud =:= []) of
                true -> nil;
                false ->
                    PBm = xa_air_ra_bm4_from_list(al_at(Blk, 3), 0, 0, 0, 0),
                    case (PBm =:= nil orelse PBm =:= []) of
                        true -> nil;
                        false ->
                            EcMap = xa_air_ra_liv_bm4_ec_map(al_at(Blk, 6), nil),
                            case (EcMap =:= nil orelse EcMap =:= []) of
                                true -> nil;
                                false ->
                                    xa_air_ra_liv_bm4_precompute(
                                        Blks,
                                        al_wrap((I + 1)),
                                        Nblks,
                                        al_cons(al_nth(0, Ud), UseAcc),
                                        al_cons(al_nth(1, Ud), DefAcc),
                                        al_cons(PBm, ParamAcc),
                                        al_cons(EcMap, EcAcc),
                                        al_nth(2, Ud)
                                    )
                            end
                    end
            end
    end.

%% 240-bit live-out of a block over its successors `succs` (live-in words `st[4s..4s+3]`) into the scratch slots
%% `st[9n..9n+3]`.
% local
% !unique: St: !i64-vec, -> !i64-vec
% -spec xa_air_ra_liv_bm4_out(any(), any(), any(), any(), any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_liv_bm4_out(Succs, N, ParamVec, EcMap, A0, A1, A2, A3, St) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true ->
            X = al_wrap((9 * N)),
            i64_vec_set(
                i64_vec_set(i64_vec_set(i64_vec_set(St, X, A0), al_wrap((X + 1)), A1), al_wrap((X + 2)), A2),
                al_wrap((X + 3)),
                A3
            );
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < N)) of
                true ->
                    Sp = al_at(ParamVec, S),
                    Ec = case (is_tuple(EcMap) andalso element(1, EcMap) =:= al_vec) of
                        true -> nil;
                        false -> xa_air_ra_alist_get_int(S, EcMap)
                    end,
                    B = al_wrap((4 * S)),
                    E0 = (xa_air_ra_bm_andnot(al_at(St, B), al_at(Sp, 0)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_at(Ec, 0)
end),
                    E1 = (xa_air_ra_bm_andnot(al_at(St, al_wrap((B + 1))), al_at(Sp, 1)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_at(Ec, 1)
end),
                    E2 = (xa_air_ra_bm_andnot(al_at(St, al_wrap((B + 2))), al_at(Sp, 2)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_at(Ec, 2)
end),
                    E3 = (xa_air_ra_bm_andnot(al_at(St, al_wrap((B + 3))), al_at(Sp, 3)) bor case (Ec =:= nil orelse Ec =:= []) of
    true -> 0;
    false -> al_at(Ec, 3)
end),
                    xa_air_ra_liv_bm4_out(
                        al_cdr(Succs),
                        N,
                        ParamVec,
                        EcMap,
                        (A0 bor E0),
                        (A1 bor E1),
                        (A2 bor E2),
                        (A3 bor E3),
                        St
                    );
                false -> xa_air_ra_liv_bm4_out(al_cdr(Succs), N, ParamVec, EcMap, A0, A1, A2, A3, St)
            end
    end.

%% 240-bit worklist (see the bitmask solver section comment, W = 4).
% local
% !unique: St: !i64-vec
% -spec xa_air_ra_liv_bm4_wl_loop(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), list(integer()), any(), any()) -> any().
xa_air_ra_liv_bm4_wl_loop(Q, Wl, K, E, Blks, N, UseVec, DefVec, ParamVec, EcVec, Pv, St, Iters, MaxIters) ->
    case (K < E) of
        true -> B = al_at(Pv, al_wrap((al_wrap((2 * N)) + K))),
        case (Wl >= 0) of
            true -> Bit = al_wrap((1 bsl (B band 63))),
            case ((Wl band Bit) =:= 0) of
                true ->
                    xa_air_ra_liv_bm4_wl_loop(
                        xa_air_ra_q_push(B, Q),
                        (Wl bor Bit),
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    );
                false ->
                    xa_air_ra_liv_bm4_wl_loop(
                        Q,
                        Wl,
                        al_wrap((K + 1)),
                        E,
                        Blks,
                        N,
                        UseVec,
                        DefVec,
                        ParamVec,
                        EcVec,
                        Pv,
                        St,
                        Iters,
                        MaxIters
                    )
            end;
            false -> case (al_at(St, al_wrap((al_wrap((8 * N)) + B))) =:= 0) of
                true -> xa_air_ra_liv_bm4_wl_loop(
                    xa_air_ra_q_push(B, Q),
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    i64_vec_set(St, al_wrap((al_wrap((8 * N)) + B)), 1),
                    Iters,
                    MaxIters
                );
                false -> xa_air_ra_liv_bm4_wl_loop(
                    Q,
                    Wl,
                    al_wrap((K + 1)),
                    E,
                    Blks,
                    N,
                    UseVec,
                    DefVec,
                    ParamVec,
                    EcVec,
                    Pv,
                    St,
                    Iters,
                    MaxIters
                )
            end
        end;
        false -> case al_truthy(xa_air_ra_q_empty_p(Q)) of
            true -> [St, Iters, nil];
            false -> case ((MaxIters > 0) andalso (Iters >= MaxIters)) of
                true -> [St, Iters, true];
                false -> Pop = xa_air_ra_q_pop(Q),
                Bid = al_car(Pop),
                Q1 = al_cdr(Pop),
                St1 = case (Wl < 0) of
                    true -> i64_vec_set(St, al_wrap((al_wrap((8 * N)) + Bid)), 0);
                    false -> St
                end,
                St2 = xa_air_ra_liv_bm4_out(al_at(al_at(Blks, Bid), 5), N, ParamVec, al_at(EcVec, Bid), 0, 0, 0, 0, St1),
                X = al_wrap((9 * N)),
                No0 = al_at(St2, X),
                No1 = al_at(St2, al_wrap((X + 1))),
                No2 = al_at(St2, al_wrap((X + 2))),
                No3 = al_at(St2, al_wrap((X + 3))),
                Uv = al_at(UseVec, Bid),
                Dv = al_at(DefVec, Bid),
                Ni0 = (al_at(Uv, 0) bor xa_air_ra_bm_andnot(No0, al_at(Dv, 0))),
                Ni1 = (al_at(Uv, 1) bor xa_air_ra_bm_andnot(No1, al_at(Dv, 1))),
                Ni2 = (al_at(Uv, 2) bor xa_air_ra_bm_andnot(No2, al_at(Dv, 2))),
                Ni3 = (al_at(Uv, 3) bor xa_air_ra_bm_andnot(No3, al_at(Dv, 3))),
                Ib = al_wrap((4 * Bid)),
                Ob = al_wrap((al_wrap((4 * N)) + Ib)),
                InSame = ((Ni0 =:= al_at(St2, Ib)) andalso
                    (Ni1 =:= al_at(St2, al_wrap((Ib + 1)))) andalso
                    (Ni2 =:= al_at(St2, al_wrap((Ib + 2)))) andalso
                    (Ni3 =:= al_at(St2, al_wrap((Ib + 3))))),
                OutSame = ((No0 =:= al_at(St2, Ob)) andalso
                    (No1 =:= al_at(St2, al_wrap((Ob + 1)))) andalso
                    (No2 =:= al_at(St2, al_wrap((Ob + 2)))) andalso
                    (No3 =:= al_at(St2, al_wrap((Ob + 3))))),
                St3 = case al_truthy(OutSame) of
                    true -> St2;
                    false ->
                        i64_vec_set(
                            i64_vec_set(i64_vec_set(i64_vec_set(St2, Ob, No0), al_wrap((Ob + 1)), No1), al_wrap((Ob + 2)), No2),
                            al_wrap((Ob + 3)),
                            No3
                        )
                end,
                St4 = case al_truthy(InSame) of
                    true -> St3;
                    false ->
                        i64_vec_set(
                            i64_vec_set(i64_vec_set(i64_vec_set(St3, Ib, Ni0), al_wrap((Ib + 1)), Ni1), al_wrap((Ib + 2)), Ni2),
                            al_wrap((Ib + 3)),
                            Ni3
                        )
                end,
                Wl1 = case (Wl < 0) of
                    true -> Wl;
                    false -> xa_air_ra_bm_andnot(Wl, al_wrap((1 bsl (Bid band 63))))
                end,
                case al_truthy(InSame) of
                    true ->
                        xa_air_ra_liv_bm4_wl_loop(
                            Q1,
                            Wl1,
                            0,
                            0,
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St4,
                            al_wrap((Iters + 1)),
                            MaxIters
                        );
                    false ->
                        xa_air_ra_liv_bm4_wl_loop(
                            Q1,
                            Wl1,
                            xa_air_ra_lp_start(Pv, Bid),
                            al_at(Pv, Bid),
                            Blks,
                            N,
                            UseVec,
                            DefVec,
                            ParamVec,
                            EcVec,
                            Pv,
                            St4,
                            al_wrap((Iters + 1)),
                            MaxIters
                        )
                end
            end
        end
    end.

%% Decodes the 4-word sets of blocks [i, n) at word base `base` of a 240-bit solver state `st` into canonical
%% ascending integer-set lists (a block vector).
xa_air_ra_liv_bm4_decode(St, Base, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            K = al_wrap((Base + al_wrap((4 * I)))),
            xa_air_ra_liv_bm4_decode(
                St,
                Base,
                al_wrap((I + 1)),
                N,
                al_cons(lists:reverse(xa_air_ra_bm_to_list_rev(
                    al_at(St, al_wrap((K + 3))),
                    180,
                    xa_air_ra_bm_to_list_rev(
                        al_at(St, al_wrap((K + 2))),
                        120,
                        xa_air_ra_bm_to_list_rev(
                            al_at(St, al_wrap((K + 1))),
                            60,
                            xa_air_ra_bm_to_list_rev(al_at(St, K), 0, nil)
                        )
                    )
                )), Acc)
            )
    end.

%% General-solver liveness of `mfn` reporting the arena presence `has-a` found by a bitmask precompute (the fallback of
%% the bitmask solvers for functions whose state vector would exceed the in-place size cap).
xa_air_ra_liveness_general_ha(Mfn, Order, MaxIters, HasA) ->
    G = xa_air_ra_liveness_general(Mfn, Order, MaxIters),
    [al_nth(0, G), al_nth(1, G), al_nth(2, G), al_nth(3, G), HasA].

%% Top-level liveness entry point dispatching to 60-bit, 120-bit, or 240-bit bitmask solvers before falling back
%% to sorted integer sets; returns `(live-in live-out iters truncated-p has-arena-p)`. A bitmask solver keeps its
%% in-place state vector within 4000 slots (larger vectors leave the nursery, where every in-place update copies).
xa_air_ra_liveness(Mfn, Order, MaxIters) ->
    Blks = al_at(Mfn, 3),
    Nblks = al_len(Blks),
    Vregs = al_at(Mfn, 2),
    Nv = al_len(Vregs),
    case (Nblks =:= 0) of
        true -> [al_vec([]), al_vec([]), 0, nil, nil];
        false -> case ((Nv =< 60) andalso al_truthy(xa_air_ra_liv_vregs_bm_ok_p(Vregs, 0, Nv))) of
            true -> Pre = xa_air_ra_liv_bm_precompute_loop(Blks, 0, Nblks, nil, nil, nil, nil, nil),
            case (Pre =:= nil orelse Pre =:= []) of
                true -> xa_air_ra_liveness_general(Mfn, Order, MaxIters);
                false -> case (Nblks > 1333) of
                    true -> xa_air_ra_liveness_general_ha(Mfn, Order, MaxIters, al_nth(4, Pre));
                    false -> InitFront = lists:reverse(Order),
                    Wl = xa_air_ra_liv_st_wl(InitFront, Nblks),
                    EffMax = case (is_number(MaxIters) andalso (MaxIters > 0)) of
                        true -> MaxIters;
                        false -> al_wrap((Nblks * 32))
                    end,
                    Res = xa_air_ra_liv_bm_wl_loop(
                        [InitFront],
                        Wl,
                        0,
                        0,
                        Blks,
                        Nblks,
                        al_nth(0, Pre),
                        al_nth(1, Pre),
                        al_nth(2, Pre),
                        al_nth(3, Pre),
                        xa_air_ra_liv_preds_pv(Blks, Nblks),
                        xa_air_ra_liv_st_new(InitFront, Wl, 1, Nblks),
                        0,
                        EffMax
                    ),
                    Sets = xa_air_ra_liv_bm_decode(0, Nblks, al_nth(0, Res), nil, nil),
                    [al_car(Sets), al_cdr(Sets), al_nth(1, Res), al_nth(2, Res), al_nth(4, Pre)]
                end
            end;
            false -> case ((Nv =< 120) andalso al_truthy(xa_air_ra_liv_vregs_lim_ok_p(Vregs, 0, Nv, 120))) of
                true -> Pre_1 = xa_air_ra_liv_bm2_precompute(Blks, 0, Nblks, nil, nil, nil, nil, nil),
                case (Pre_1 =:= nil orelse Pre_1 =:= []) of
                    true -> xa_air_ra_liveness_general(Mfn, Order, MaxIters);
                    false -> case (Nblks > 799) of
                        true -> xa_air_ra_liveness_general_ha(Mfn, Order, MaxIters, al_nth(4, Pre_1));
                        false -> InitFront_1 = lists:reverse(Order),
                        Wl_1 = xa_air_ra_liv_st_wl(InitFront_1, Nblks),
                        EffMax_1 = case (is_number(MaxIters) andalso (MaxIters > 0)) of
                            true -> MaxIters;
                            false -> al_wrap((Nblks * 32))
                        end,
                        Res_1 = xa_air_ra_liv_bm2_wl_loop(
                            [InitFront_1],
                            Wl_1,
                            0,
                            0,
                            Blks,
                            Nblks,
                            al_nth(0, Pre_1),
                            al_nth(1, Pre_1),
                            al_nth(2, Pre_1),
                            al_nth(3, Pre_1),
                            xa_air_ra_liv_preds_pv(Blks, Nblks),
                            xa_air_ra_liv_st_new(InitFront_1, Wl_1, 2, Nblks),
                            0,
                            EffMax_1
                        ),
                        St = al_nth(0, Res_1),
                        [
                            xa_air_ra_liv_bm2_decode(St, 0, 0, Nblks, nil),
                            xa_air_ra_liv_bm2_decode(St, al_wrap((2 * Nblks)), 0, Nblks, nil),
                            al_nth(1, Res_1),
                            al_nth(2, Res_1),
                            al_nth(4, Pre_1)
                        ]
                    end
                end;
                false -> case ((Nv =< 240) andalso al_truthy(xa_air_ra_liv_vregs_lim_ok_p(Vregs, 0, Nv, 240))) of
                    true -> Pre_2 = xa_air_ra_liv_bm4_precompute(Blks, 0, Nblks, nil, nil, nil, nil, nil),
                    case (Pre_2 =:= nil orelse Pre_2 =:= []) of
                        true -> xa_air_ra_liveness_general(Mfn, Order, MaxIters);
                        false -> case (Nblks > 443) of
                            true -> xa_air_ra_liveness_general_ha(Mfn, Order, MaxIters, al_nth(4, Pre_2));
                            false -> InitFront_2 = lists:reverse(Order),
                            Wl_2 = xa_air_ra_liv_st_wl(InitFront_2, Nblks),
                            EffMax_2 = case (is_number(MaxIters) andalso (MaxIters > 0)) of
                                true -> MaxIters;
                                false -> al_wrap((Nblks * 32))
                            end,
                            Res_2 = xa_air_ra_liv_bm4_wl_loop(
                                [InitFront_2],
                                Wl_2,
                                0,
                                0,
                                Blks,
                                Nblks,
                                al_nth(0, Pre_2),
                                al_nth(1, Pre_2),
                                al_nth(2, Pre_2),
                                al_nth(3, Pre_2),
                                xa_air_ra_liv_preds_pv(Blks, Nblks),
                                xa_air_ra_liv_st_new(InitFront_2, Wl_2, 4, Nblks),
                                0,
                                EffMax_2
                            ),
                            St_1 = al_nth(0, Res_2),
                            [
                                xa_air_ra_liv_bm4_decode(St_1, 0, 0, Nblks, nil),
                                xa_air_ra_liv_bm4_decode(St_1, al_wrap((4 * Nblks)), 0, Nblks, nil),
                                al_nth(1, Res_2),
                                al_nth(2, Res_2),
                                al_nth(4, Pre_2)
                            ]
                        end
                    end;
                    false -> xa_air_ra_liveness_general(Mfn, Order, MaxIters)
                end
            end
        end
    end.

%% Accessor for the virtual register ID of a live interval.
xa_air_ra_iv_vid(Iv) ->
    al_at(Iv, 0).

%% Accessor for the normalized representation string of a live interval.
xa_air_ra_iv_rep(Iv) ->
    al_at(Iv, 1).

%% Accessor for the first linear program position where the interval is live (`-1` if unreferenced).
xa_air_ra_iv_start(Iv) ->
    al_at(Iv, 2).

%% Accessor for the last linear program position where the interval is live.
xa_air_ra_iv_end(Iv) ->
    al_at(Iv, 3).

%% Accessor for whether the interval strictly spans at least one GC safepoint position.
xa_air_ra_iv_crosses_sp(Iv) ->
    al_at(Iv, 4).

%% Accessor for whether the interval strictly spans at least one call position.
xa_air_ra_iv_crosses_call(Iv) ->
    al_at(Iv, 5).

%% Accessor for the interval's first fixed physical-register preference hint, or `nil`.
xa_air_ra_iv_fixed(Iv) ->
    al_at(Iv, 6).

%% Accessor for the source vreg ID that this interval prefers to coalesce with for two-address ops.
xa_air_ra_iv_tied(Iv) ->
    al_at(Iv, 7).

%% Accessor for the positive arena region ID where this vreg was defined (nil when not arena-born), used for arena-exit scrubbing.
xa_air_ra_iv_arena_born(Iv) ->
    al_at(Iv, 8).

%% Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
xa_air_ra_iv_must_spill(Iv) ->
    al_at(Iv, 9).

%% Accessor for crossed call, safepoint and clobber positions. Checked intervals carry a list; allocator records
%% carry nil, `crossed` or `csp` (includes a cold safepoint); `span` means only the linear span is known.
xa_air_ra_iv_xp(Iv) ->
    case (al_len(Iv) > 11) of
        true -> al_at(Iv, 11);
        false -> span
    end.

%% Accessor for the vregs edge-copied into this interval's block parameter (its copy sources), or nil.
xa_air_ra_iv_ein(Iv) ->
    case (al_len(Iv) > 12) of
        true -> al_at(Iv, 12);
        false -> nil
    end.

%% Accessor for the block parameters this interval's vreg is edge-copied into, or nil.
xa_air_ra_iv_eout(Iv) ->
    case (al_len(Iv) > 13) of
        true -> al_at(Iv, 13);
        false -> nil
    end.

%% Accessor for the exact live ranges `((lo . hi) ...)` (ascending, disjoint, closed), or the single span range when the
%% record carries none (single-block and fast-allocator intervals).
xa_air_ra_iv_ranges(Iv) ->
    Rs = case (al_len(Iv) > 14) of
        true -> al_at(Iv, 14);
        false -> nil
    end,
    case (Rs =:= nil orelse Rs =:= []) of
        true -> [al_cons(al_at(Iv, 2), al_at(Iv, 3))];
        false -> Rs
    end.

%% Accessor for the copy-class root: the single-def vreg whose bits this pure re-typing copy holds, or nil.
xa_air_ra_iv_croot(Iv) ->
    case (al_len(Iv) > 15) of
        true -> al_at(Iv, 15);
        false -> nil
    end.

%% Secondary tie of an interval (x86-64 commutative ops): the second operand, whose register the destination takes
%% when the first operand's is busy (the backend then operates on it in place), or nil.
xa_air_ra_iv_tied2(Iv) ->
    case (al_len(Iv) > 17) of
        true -> al_at(Iv, 17);
        false -> nil
    end.

%% Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID.
xa_air_ra_iv_class(Iv) ->
    R = xa_air_ra_iv_croot(Iv),
    case (R =:= nil orelse R =:= []) of
        true -> al_at(Iv, 0);
        false -> R
    end.

%% Accessor for the list of all built live intervals inside an `ra-ivinfo` bundle.
xa_air_ra_ivinfo_ivs(Info) ->
    al_at(Info, 1).

%% Accessor for the list of `(start . end)` hardware condition-flag live ranges.
xa_air_ra_ivinfo_flag_ranges(Info) ->
    al_at(Info, 2).

%% Accessor for the ordered list of linear safepoint instruction positions.
xa_air_ra_ivinfo_safepoints(Info) ->
    al_at(Info, 3).

%% Accessor for the ordered list of linear non-tail call instruction positions.
xa_air_ra_ivinfo_calls(Info) ->
    al_at(Info, 4).

%% Accessor for explicit `(pos . reg-list)` clobber records collected during interval numbering.
xa_air_ra_ivinfo_clobbers(Info) ->
    al_at(Info, 5).

%% Accessor for `(ae-pos res-vids closing-rid)` descriptors driving arena-exit root scrubbing.
xa_air_ra_ivinfo_arena_exits(Info) ->
    al_at(Info, 6).

%% Accessor for the map from block ID to `(blk-start . blk-end)` linear position bounds.
xa_air_ra_ivinfo_blk_spans(Info) ->
    al_at(Info, 7).

%% Accessor for the set map of vregs forced to spill due to catch-handler live-in requirements.
xa_air_ra_ivinfo_must_spill_m(Info) ->
    al_at(Info, 8).

%% Accessor for linear positions where a MIR op illegally clobbers live hardware flags.
xa_air_ra_ivinfo_flag_clobs(Info) ->
    al_at(Info, 9).

%% Accessor for the ascending cold-safepoint positions (nil for bundles built before the full interval walk).
xa_air_ra_ivinfo_csps(Info) ->
    case (al_len(Info) > 10) of
        true -> al_at(Info, 10);
        false -> nil
    end.

%% Accessor for the soft fixed-operand uses `(reg pos . vid)` of non-call instructions, latest first (nil for bundles
%% built without the interval walk).
xa_air_ra_ivinfo_soft(Info) ->
    case (al_len(Info) > 11) of
        true -> al_at(Info, 11);
        false -> nil
    end.

%% Accessor for the clobber structure built with the intervals for a target (records in compact crossing form with
%% clobber masks), or nil for the checker's bundles.
xa_air_ra_ivinfo_clob_map(Info) ->
    case (al_len(Info) > 12) of
        true -> al_at(Info, 12);
        false -> nil
    end.

%% Assign unique deterministic integer region IDs (1, 2, ...) to each arena-enter site (bid . idx)
%% Packs a `(bid, inst-idx)` arena-enter coordinate into a unique integer map key.
xa_air_ra_arena_id_key(Bid, Idx) ->
    al_wrap((al_wrap((Bid * 65536)) + Idx)).

%% Scans one block's instructions and assigns sequential positive region IDs to each `h.arena.enter` site.
xa_air_ra_assign_arena_ids_insts(Minsts, I, N, Bid, NextRid, IdMap) ->
    case (I >= N) of
        true -> al_cons(NextRid, IdMap);
        false ->
            Fl = al_at(al_at(Minsts, I), 4),
            case (not ((Fl band 16) =:= 0)) of
                true ->
                    xa_air_ra_assign_arena_ids_insts(
                        Minsts,
                        al_wrap((I + 1)),
                        N,
                        Bid,
                        al_wrap((NextRid + 1)),
                        al_put(IdMap, xa_air_ra_arena_id_key(Bid, I), NextRid)
                    );
                false -> xa_air_ra_assign_arena_ids_insts(Minsts, al_wrap((I + 1)), N, Bid, NextRid, IdMap)
            end
    end.

%% Assigns deterministic integer arena region IDs across all blocks of a MIR function.
xa_air_ra_assign_arena_ids_blks(Blks, I, N, NextRid, IdMap) ->
    case (I >= N) of
        true -> IdMap;
        false ->
            Blk = al_at(Blks, I),
            Minsts = al_at(Blk, 4),
            R = xa_air_ra_assign_arena_ids_insts(Minsts, 0, al_len(Minsts), I, NextRid, IdMap),
            xa_air_ra_assign_arena_ids_blks(Blks, al_wrap((I + 1)), N, al_car(R), al_cdr(R))
    end.

%% Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car).
%% Steps enclosing arena and catch stacks through a block's instructions, snapshotting `(hid astk cstk)` at each
%% `h.catch.enter` site (`ce-rem`: ascending `(inst-idx . handler-bid)`); returns `(vec astk cstk snapshots)`.
xa_air_ra_arena_blk_step(Minsts, I, N, Bid, IdMap, Astk, Cstk, CeRem, HAcc) ->
    case (I >= N) of
        true -> al_vec([Astk, Cstk, lists:reverse(HAcc)]);
        false ->
            Fl = xa_air_ra_minst_flags(al_at(Minsts, I)),
            CeHit = ((is_list(CeRem) andalso CeRem =/= []) andalso (al_car(al_car(CeRem)) =:= I)),
            CeNext = case al_truthy(CeHit) of
                true -> al_cdr(CeRem);
                false -> CeRem
            end,
            HAcc1 = case al_truthy(CeHit) of
                true -> al_cons([al_cdr(al_car(CeRem)), Astk, Cstk], HAcc);
                false -> HAcc
            end,
            Cstk1 = case al_truthy(CeHit) of
                true -> al_cons(al_cdr(al_car(CeRem)), Cstk);
                false -> case (not ((Fl band 128) =:= 0)) of
                    true -> case (is_list(Cstk) andalso Cstk =/= []) of
                        true -> al_cdr(Cstk);
                        false -> nil
                    end;
                    false -> Cstk
                end
            end,
            Astk1 = case (not ((Fl band 16) =:= 0)) of
                true -> Rid0 = maps:get(xa_air_ra_arena_id_key(Bid, I), IdMap, nil),
                Rid = case (Rid0 =:= nil orelse Rid0 =:= []) of
                    true -> 1;
                    false -> Rid0
                end,
                al_cons(Rid, Astk);
                false -> case (not ((Fl band 32) =:= 0)) of
                    true -> case (is_list(Astk) andalso Astk =/= []) of
                        true -> al_cdr(Astk);
                        false -> nil
                    end;
                    false -> Astk
                end
            end,
            xa_air_ra_arena_blk_step(Minsts, al_wrap((I + 1)), N, Bid, IdMap, Astk1, Cstk1, CeNext, HAcc1)
    end.

%% Propagates handler entry arena and catch stacks captured at `h.catch.enter` sites to unvisited handlers.
xa_air_ra_arena_prop_handlers(HEdges, Nblks, ArenaIn, CstkIn, Q, Vis) ->
    case (HEdges =:= nil orelse HEdges =:= []) of
        true -> al_vec([ArenaIn, CstkIn, Q, Vis]);
        false ->
            He = al_car(HEdges),
            S = al_nth(0, He),
            HAstk = al_nth(1, He),
            HCstk = al_nth(2, He),
            case ((S >= 0) andalso (S < Nblks) andalso (not maps:is_key(S, Vis))) of
                true ->
                    xa_air_ra_arena_prop_handlers(
                        al_cdr(HEdges),
                        Nblks,
                        al_put(ArenaIn, S, HAstk),
                        al_put(CstkIn, S, HCstk),
                        xa_air_ra_q_push(S, Q),
                        al_put(Vis, S, true)
                    );
                false -> xa_air_ra_arena_prop_handlers(al_cdr(HEdges), Nblks, ArenaIn, CstkIn, Q, Vis)
            end
    end.

%% Propagates a block's exit arena and catch stacks to unvisited normal CFG successors on the BFS queue. Its
%% abnormal catch edges are not among them: their handlers enter with the snapshot of their own `h.catch.enter`.
xa_air_ra_arena_prop_succs(Succs, OutAstk, OutCstk, Nblks, ArenaIn, CstkIn, Q, Vis) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> al_vec([ArenaIn, CstkIn, Q, Vis]);
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < Nblks) andalso (not maps:is_key(S, Vis))) of
                true ->
                    xa_air_ra_arena_prop_succs(
                        al_cdr(Succs),
                        OutAstk,
                        OutCstk,
                        Nblks,
                        al_put(ArenaIn, S, OutAstk),
                        al_put(CstkIn, S, OutCstk),
                        xa_air_ra_q_push(S, Q),
                        al_put(Vis, S, true)
                    );
                false -> xa_air_ra_arena_prop_succs(al_cdr(Succs), OutAstk, OutCstk, Nblks, ArenaIn, CstkIn, Q, Vis)
            end
    end.

%% Forward CFG BFS computing each reachable block's entry arena region stack and active catch stack.
xa_air_ra_arena_wl_loop(Q, Vis, Blks, Nblks, IdMap, ArenaIn, CstkIn) ->
    case al_truthy(xa_air_ra_q_empty_p(Q)) of
        true -> al_cons(ArenaIn, CstkIn);
        false ->
            Pop = xa_air_ra_q_pop(Q),
            Bid = al_car(Pop),
            Q1 = al_cdr(Pop),
            Blk = al_at(Blks, Bid),
            InAstk = maps:get(Bid, ArenaIn, nil),
            InCstk = maps:get(Bid, CstkIn, nil),
            Minsts = xa_air_ra_mblk_minsts(Blk),
            Step = xa_air_ra_arena_blk_step(
                Minsts,
                0,
                al_len(Minsts),
                Bid,
                IdMap,
                InAstk,
                InCstk,
                xa_air_ra_mblk_catch_enters(Blk),
                nil
            ),
            R1 = xa_air_ra_arena_prop_handlers(al_at(Step, 2), Nblks, ArenaIn, CstkIn, Q1, Vis),
            Res = xa_air_ra_arena_prop_succs(
                xa_air_ra_mblk_norm_succs(Blk),
                al_at(Step, 0),
                al_at(Step, 1),
                Nblks,
                al_at(R1, 0),
                al_at(R1, 1),
                al_at(R1, 2),
                al_at(R1, 3)
            ),
            xa_air_ra_arena_wl_loop(
                al_at(Res, 2),
                al_at(Res, 3),
                Blks,
                Nblks,
                IdMap,
                al_at(Res, 0),
                al_at(Res, 1)
            )
    end.

%% True when two arena region stacks are the same list of region ids.
xa_air_ra_arena_stk_eq_p(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> (B =:= nil orelse B =:= []);
        false -> case (B =:= nil orelse B =:= []) of
            true -> nil;
            false -> case (not (al_car(A) =:= al_car(B))) of
                true -> nil;
                false -> xa_air_ra_arena_stk_eq_p(al_cdr(A), al_cdr(B))
            end
        end
    end.

%% True when target block `s` is in range and was either never reached by the forward pass or reached with a
%% different region stack than `stk`, leaving its entry region undetermined.
xa_air_ra_arena_snap_conflict_p(S, Stk, Nblks, ArenaIn) ->
    ((S >= 0) andalso
        (S < Nblks) andalso
        ((not maps:is_key(S, ArenaIn)) orelse
            (not al_truthy(xa_air_ra_arena_stk_eq_p(maps:get(S, ArenaIn, nil), Stk))))).

%% Returns the first handler block id whose `h.catch.enter` snapshot disagrees with its recorded entry stack, or nil.
xa_air_ra_arena_hsnap_conflict_blk(Hsnaps, Nblks, ArenaIn) ->
    case (Hsnaps =:= nil orelse Hsnaps =:= []) of
        true -> nil;
        false ->
            He = al_car(Hsnaps),
            S = al_nth(0, He),
            case al_truthy(xa_air_ra_arena_snap_conflict_p(S, al_nth(1, He), Nblks, ArenaIn)) of
                true -> S;
                false -> xa_air_ra_arena_hsnap_conflict_blk(al_cdr(Hsnaps), Nblks, ArenaIn)
            end
    end.

%% Returns the first normal successor block id whose recorded entry stack is missing or disagrees with `stk`, or nil.
%% A jump, branch or back edge into a handler is checked like any other edge; an abnormal catch edge is not in the
%% list, since its unwind leaves from inside the block and xa-air-ra-arena-hsnap-conflict-blk settles its snapshot.
xa_air_ra_arena_succ_conflict_blk(Succs, Stk, Nblks, ArenaIn) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> nil;
        false ->
            S = al_car(Succs),
            case ((S < 0) orelse (S >= Nblks)) of
                true -> xa_air_ra_arena_succ_conflict_blk(al_cdr(Succs), Stk, Nblks, ArenaIn);
                false -> case ((not maps:is_key(S, ArenaIn)) orelse
                    (not al_truthy(xa_air_ra_arena_stk_eq_p(maps:get(S, ArenaIn, nil), Stk)))) of
                    true -> S;
                    false -> xa_air_ra_arena_succ_conflict_blk(al_cdr(Succs), Stk, Nblks, ArenaIn)
                end
            end
    end.

%% Returns the target block id of the first merge reached with two different arena region stacks, else nil.
%% Checks `h.catch.enter` snapshots and normal edges (xa-air-ra-mblk-norm-succs) strictly over reached blocks, so an
%% unreachable `h.catch.enter` exempts nothing and no normal edge into a handler is skipped.
xa_air_ra_arena_conflict_blk(Blks, I, Nblks, IdMap, ArenaIn, CstkIn) ->
    case (I >= Nblks) of
        true -> nil;
        false -> case (not maps:is_key(I, ArenaIn)) of
            true -> xa_air_ra_arena_conflict_blk(Blks, al_wrap((I + 1)), Nblks, IdMap, ArenaIn, CstkIn);
            false -> Blk = al_at(Blks, I),
            Minsts = xa_air_ra_mblk_minsts(Blk),
            Step = xa_air_ra_arena_blk_step(
                Minsts,
                0,
                al_len(Minsts),
                I,
                IdMap,
                maps:get(I, ArenaIn, nil),
                maps:get(I, CstkIn, nil),
                xa_air_ra_mblk_catch_enters(Blk),
                nil
            ),
            Hc = xa_air_ra_arena_hsnap_conflict_blk(al_at(Step, 2), Nblks, ArenaIn),
            case (not (Hc =:= nil orelse Hc =:= [])) of
                true -> Hc;
                false ->
                    Sc = xa_air_ra_arena_succ_conflict_blk(xa_air_ra_mblk_norm_succs(Blk), al_at(Step, 0), Nblks, ArenaIn),
                    case (not (Sc =:= nil orelse Sc =:= [])) of
                        true -> Sc;
                        false -> xa_air_ra_arena_conflict_blk(Blks, al_wrap((I + 1)), Nblks, IdMap, ArenaIn, CstkIn)
                    end
            end
        end
    end.

%% Runs the forward region pass over a MIR block vector and returns `(id-map arena-in conflict-bid cstk-in)` without
%% refusing anything, so the allocator can raise the refusal while self-tests and checkers inspect conflicts cleanly.
xa_air_ra_arena_cfg_probe(Blks) ->
    Nblks = al_len(Blks),
    case (Nblks =:= 0) of
        true -> [#{}, #{}, nil, #{}];
        false ->
            IdMap = xa_air_ra_assign_arena_ids_blks(Blks, 0, Nblks, 1, #{}),
            case (al_len(IdMap) =:= 0) of
                true -> [IdMap, #{}, nil, #{}];
                false ->
                    InitQ = xa_air_ra_q_push(0, [nil]),
                    InitVis = al_put(#{}, 0, true),
                    Wl = xa_air_ra_arena_wl_loop(
                        InitQ,
                        InitVis,
                        Blks,
                        Nblks,
                        IdMap,
                        al_put(#{}, 0, nil),
                        al_put(#{}, 0, nil)
                    ),
                    ArenaIn = al_car(Wl),
                    CstkIn = al_cdr(Wl),
                    [IdMap, ArenaIn, xa_air_ra_arena_conflict_blk(Blks, 0, Nblks, IdMap, ArenaIn, CstkIn), CstkIn]
            end
    end.

%% Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites, raising
%% when an edge disagrees about its target's stack. Guessing the first stack seen leaves dead roots of the other
%% region rooted into rewound memory, and widening every region into one lets the fast allocator zero live values.
xa_air_ra_compute_arena_cfg(Blks, Order) ->
    Pr = xa_air_ra_arena_cfg_probe(Blks),
    Bid = al_nth(2, Pr),
    case (Bid =:= nil orelse Bid =:= []) of
        true -> al_cons(al_nth(0, Pr), al_nth(1, Pr));
        false -> error(("air-ra: ambiguous arena region stack at block " ++ (al_str(Bid) ++ (" (" ++ (al_str(xa_air_ra_mblk_name(al_at(Blks, Bid))) ++ "): it is reached with two different enclosing with-arena regions")))))
    end.

%% Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
xa_air_ra_compute_must_spill_loop(Blks, Ord, LiveIn, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            case al_truthy(al_at(Blk, 7)) of
                true ->
                    Lin = al_at(LiveIn, Bid),
                    Ps = xa_air_ra_iset_from_list(al_at(Blk, 3)),
                    Nonp = xa_air_ra_iset_diff(Lin, Ps),
                    xa_air_ra_compute_must_spill_loop(Blks, al_cdr(Ord), LiveIn, xa_air_ra_wl_set_loop(Nonp, M));
                false -> xa_air_ra_compute_must_spill_loop(Blks, al_cdr(Ord), LiveIn, M)
            end
    end.

%% Widens a vreg's `[start, end]` linear span to include `pos`, initializing it if first seen.
% -spec xa_air_ra_iv_extend_span(integer(), integer(), xa_air_ra_span_map()) -> xa_air_ra_span_map().
xa_air_ra_iv_extend_span(Vid, Pos, Spans) ->
    Sp = maps:get(Vid, Spans, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> al_put(Spans, Vid, al_cons(Pos, Pos));
        false ->
            S0 = al_car(Sp),
            E0 = al_cdr(Sp),
            case ((Pos >= S0) andalso (Pos =< E0)) of
                true -> Spans;
                false -> al_put(Spans, Vid, al_cons(xa_air_ra_min2(S0, Pos), xa_air_ra_max2(E0, Pos)))
            end
    end.

%% Records a vreg's span start at its first sighting; the forward interval walk visits positions in non-decreasing
%% order, so the first sighting is the minimum (span ends are found by the reverse pass `xa-air-ra-iv-rev-blks`).
% -spec xa_air_ra_iv_note_start(integer(), integer(), xa_air_ra_int_map()) -> xa_air_ra_int_map().
xa_air_ra_iv_note_start(Vid, Pos, Starts) ->
    case maps:is_key(Vid, Starts) of
        true -> Starts;
        false -> al_put(Starts, Vid, Pos)
    end.

%% Start update for an early-clobber def at `ipos`: the only event that can sit below an already-recorded start,
%% namely a normal def (`ipos+1`) of the same vreg listed earlier in the same instruction; keeps the minimum.
xa_air_ra_iv_note_start_min(Vid, Pos, Starts) ->
    Cur = maps:get(Vid, Starts, nil),
    case ((Cur =:= nil orelse Cur =:= []) orelse (Pos < Cur)) of
        true -> al_put(Starts, Vid, Pos);
        false -> Starts
    end.

%% Records span starts for every vreg ID in a list (such as block live-in or live-out sets) at `pos`.
% -spec xa_air_ra_iv_note_start_vids(xa_air_ra_iset(), integer(), xa_air_ra_int_map()) -> xa_air_ra_int_map().
xa_air_ra_iv_note_start_vids(Vids, Pos, Starts) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Starts;
        false -> xa_air_ra_iv_note_start_vids(al_cdr(Vids), Pos, xa_air_ra_iv_note_start(al_car(Vids), Pos, Starts))
    end.

%% Records span starts (when `st-p`) for an instruction's use operands at `ipos` and prepends a `(vid . reg)` event
%% to `fixed-ev` per fixed-register use (the first one per vreg in program order becomes its preference).
xa_air_ra_iv_extend_uses(Uses, Ipos, StP, Spans, FixedEv) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> al_cons(Spans, FixedEv);
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            Sp1 = case al_truthy(StP) of
                true -> xa_air_ra_iv_note_start(Vid, Ipos, Spans);
                false -> Spans
            end,
            Fe1 = case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> al_cons(al_cons(Vid, al_nth(1, Con)), FixedEv);
                false -> FixedEv
            end,
            xa_air_ra_iv_extend_uses(al_cdr(Uses), Ipos, StP, Sp1, Fe1)
    end.

%% Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise), fixed and
%% tied hint events (`(vid . reg)`, `(vid . src)`), and arena metadata.
xa_air_ra_iv_extend_defs(Defs, Uses, Ipos, CurRid, StP, Spans, FixedEv, TiedEv, ArenaM) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_vec([Spans, FixedEv, TiedEv, ArenaM]);
        false ->
            D = al_car(Defs),
            Vid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Sp1 = case (not al_truthy(StP)) of
                true -> Spans;
                false -> case (Con =:= early) of
                    true -> xa_air_ra_iv_note_start_min(Vid, Dpos, Spans);
                    false -> xa_air_ra_iv_note_start(Vid, Dpos, Spans)
                end
            end,
            Fm1 = case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> al_cons(al_cons(Vid, al_nth(1, Con)), FixedEv);
                false -> FixedEv
            end,
            Tm1 = case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= tied) andalso al_pairp(al_cdr(Con))) of
                true ->
                    Uidx = al_nth(1, Con),
                    case (is_number(Uidx) andalso (Uidx >= 0) andalso (Uidx < xa_list_len(Uses))) of
                        true -> al_cons(al_cons(Vid, al_at(al_nth(Uidx, Uses), 1)), TiedEv);
                        false -> TiedEv
                    end;
                false -> TiedEv
            end,
            Am1 = case (not (CurRid =:= nil orelse CurRid =:= [])) of
                true -> al_put(ArenaM, Vid, CurRid);
                false -> ArenaM
            end,
            xa_air_ra_iv_extend_defs(al_cdr(Defs), Uses, Ipos, CurRid, StP, Sp1, Fm1, Tm1, Am1)
    end.

%% Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry.
xa_air_ra_iv_mark_vids_arena(Vids, Rid, ArenaM) ->
    case ((Vids =:= nil orelse Vids =:= []) orelse (Rid =:= nil orelse Rid =:= [])) of
        true -> ArenaM;
        false -> xa_air_ra_iv_mark_vids_arena(al_cdr(Vids), Rid, al_put(ArenaM, al_car(Vids), Rid))
    end.

%% True when no operand of `opnds` carries a pair constraint (`(fixed r)` / `(tied k)`), so the interval walk has no
%% hint to record for them.
xa_air_ra_opnds_plain_p(Opnds) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> true;
        false -> case al_pairp(al_at(al_car(Opnds), 2)) of
            true -> nil;
            false -> xa_air_ra_opnds_plain_p(al_cdr(Opnds))
        end
    end.

%% Prepends `(reg pos . vid)` for every fixed-register use among `uses` at `ipos` (soft fixed-operand clobbers of a
%% non-call instruction, see xa-air-ra-clob-map-with-soft).
xa_air_ra_walk_soft_uses(Uses, Ipos, Acc) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Acc;
        false ->
            U = al_car(Uses),
            Con = al_at(U, 2),
            xa_air_ra_walk_soft_uses(
                al_cdr(Uses),
                Ipos,
                case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                    true -> al_cons([al_nth(1, Con) | al_cons(Ipos, al_at(U, 1))], Acc);
                    false -> Acc
                end
            )
    end.

%% Linearly numbers one block's instructions (2 slots per inst) while tracking spans, fixed/tied hint events (newest
%% first), flag ranges/clobbers, safepoints, calls, arena exits, and (fused into the same pass) cold-safepoint positions
%% `csp-acc`, soft fixed-operand uses `soft-acc`, defined vregs `dlist` and the candidate pure copies `cand-l`.
% local
% -spec xa_air_ra_iv_walk_insts(list(), integer(), integer(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_ra_iv_walk_insts(Minsts, I, N, BlkStart, Bid, IdMap, Astk, StP, Spans, FixedEv, TiedEv, ArenaM, Cand, FlagOpen, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc, CspAcc, SoftAcc, Dlist, CandL, X64P, ColdP, Tied2Ev) ->
    case (I >= N) of
        true ->
            BlkEnd = al_wrap((BlkStart + al_wrap((2 * al_wrap((N + 1)))))),
            FrAcc1 = case (FlagOpen =:= nil orelse FlagOpen =:= []) of
                true -> FrAcc;
                false -> al_cons(al_cons(FlagOpen, BlkEnd), FrAcc)
            end,
            al_vec([
                BlkEnd,
                Spans,
                FixedEv,
                TiedEv,
                ArenaM,
                FrAcc1,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc,
                Cand,
                CspAcc,
                SoftAcc,
                Dlist,
                CandL,
                Tied2Ev
            ]);
        false ->
            Mi = al_at(Minsts, I),
            Clobs = al_at(Mi, 3),
            Fl = al_at(Mi, 4),
            case ((Fl =:= 0) andalso
                (Clobs =:= nil orelse Clobs =:= []) andalso
                (Astk =:= nil orelse Astk =:= [])) of
                true ->
                    Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
                    Uses = al_at(Mi, 1),
                    Defs = al_at(Mi, 2),
                    Ur = case ((Uses =:= nil orelse Uses =:= []) orelse
                        ((not al_truthy(StP)) andalso
                            al_truthy(case al_null(al_cdr(Uses)) of
                                true -> (not al_pairp(al_at(al_car(Uses), 2)));
                                false -> xa_air_ra_opnds_plain_p(Uses)
                            end))) of
                        true -> nil;
                        false -> xa_air_ra_iv_extend_uses(Uses, Ipos, StP, Spans, FixedEv)
                    end,
                    Sp1 = case (Ur =:= nil orelse Ur =:= []) of
                        true -> Spans;
                        false -> al_car(Ur)
                    end,
                    Fm1 = case ((Ur =:= nil orelse Ur =:= []) orelse al_truthy(ColdP)) of
                        true -> FixedEv;
                        false -> al_cdr(Ur)
                    end,
                    Dr = case ((Defs =:= nil orelse Defs =:= []) orelse
                        ((not al_truthy(StP)) andalso
                            al_truthy(case al_null(al_cdr(Defs)) of
                                true -> (not al_pairp(al_at(al_car(Defs), 2)));
                                false -> xa_air_ra_opnds_plain_p(Defs)
                            end))) of
                        true -> nil;
                        false -> xa_air_ra_iv_extend_defs(Defs, Uses, Ipos, nil, StP, Sp1, Fm1, TiedEv, ArenaM)
                    end,
                    OneDef = ((is_list(Defs) andalso Defs =/= []) andalso al_null(al_cdr(Defs))),
                    Ohk = case (al_truthy(OneDef) andalso (is_list(Uses) andalso Uses =/= [])) of
                        true -> xa_air_ra_op_hint_kind(al_at(Mi, 0), X64P, al_null(al_cdr(Uses)));
                        false -> 0
                    end,
                    CopyP = (Ohk =:= 4),
                    Hk0 = case al_truthy(CopyP) of
                        true -> 0;
                        false -> Ohk
                    end,
                    Hk = case (Hk0 =:= 0) of
                        true -> 0;
                        false -> case (not al_pairp(al_at(al_car(Defs), 2))) of
                            true -> Hk0;
                            false -> case ((Hk0 =:= 2) andalso al_pairp(al_cdr(Uses))) of
                                true -> 2;
                                false -> 0
                            end
                        end
                    end,
                    Tm1 = case (Dr =:= nil orelse Dr =:= []) of
                        true -> TiedEv;
                        false -> al_at(Dr, 2)
                    end,
                    Tm2 = case (al_truthy(CopyP) orelse (Hk =:= 1) orelse (Hk =:= 3)) of
                        true -> xa_air_ra_iv_copy_hint(Uses, Defs, Tm1);
                        false -> Tm1
                    end,
                    T2e = case ((Hk >= 2) andalso
                        al_pairp(al_cdr(Uses)) andalso
                        (not (al_at(al_car(Uses), 1) =:= al_at(al_car(al_cdr(Uses)), 1)))) of
                        true -> al_cons(al_cons(al_at(al_car(Defs), 1), al_at(al_car(al_cdr(Uses)), 1)), Tied2Ev);
                        false -> Tied2Ev
                    end,
                    CandNewP = case al_truthy(CopyP) of
                        true ->
                            (not (al_at(al_car(Defs), 1) =:= al_at(al_car(Uses), 1)));
                        false -> nil
                    end,
                    xa_air_ra_iv_walk_insts(
                        Minsts,
                        al_wrap((I + 1)),
                        N,
                        BlkStart,
                        Bid,
                        IdMap,
                        Astk,
                        StP,
                        case (Dr =:= nil orelse Dr =:= []) of
                            true -> Sp1;
                            false -> al_at(Dr, 0)
                        end,
                        case (Dr =:= nil orelse Dr =:= []) of
                            true -> Fm1;
                            false -> al_at(Dr, 1)
                        end,
                        Tm2,
                        case (Dr =:= nil orelse Dr =:= []) of
                            true -> ArenaM;
                            false -> al_at(Dr, 3)
                        end,
                        case al_truthy(CandNewP) of
                            true -> al_put(Cand, al_at(al_car(Defs), 1), al_at(al_car(Uses), 1));
                            false -> Cand
                        end,
                        FlagOpen,
                        FrAcc,
                        SpAcc,
                        CallAcc,
                        ClobAcc,
                        AeAcc,
                        FclobAcc,
                        CspAcc,
                        case (Ur =:= nil orelse Ur =:= []) of
                            true -> SoftAcc;
                            false -> xa_air_ra_walk_soft_uses(Uses, Ipos, SoftAcc)
                        end,
                        case (Defs =:= nil orelse Defs =:= []) of
                            true -> Dlist;
                            false -> case al_truthy(OneDef) of
                                true -> al_cons(al_at(al_car(Defs), 1), Dlist);
                                false -> xa_air_ra_liv_small_defs(Defs, Dlist)
                            end
                        end,
                        case al_truthy(CandNewP) of
                            true -> al_cons(al_at(al_car(Defs), 1), CandL);
                            false -> CandL
                        end,
                        X64P,
                        ColdP,
                        T2e
                    );
                false ->
                    Ipos_1 = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
                    Uses_1 = al_at(Mi, 1),
                    Defs_1 = al_at(Mi, 2),
                    TcallP = case ((Fl band 3) =:= 0) of
                        true -> nil;
                        false -> xa_air_v_tailcall_op_p(al_at(Mi, 0))
                    end,
                    SpP = ((not al_truthy(TcallP)) andalso (not ((Fl band 1) =:= 0)) andalso ((Fl band 256) =:= 0)),
                    CallP = ((not al_truthy(TcallP)) andalso (not ((Fl band 2) =:= 0))),
                    FdefP = (not ((Fl band 4) =:= 0)),
                    FuseP = (not ((Fl band 8) =:= 0)),
                    AenterP = (not ((Fl band 16) =:= 0)),
                    AexitP = (not ((Fl band 32) =:= 0)),
                    FclobAcc1 = case ((not (FlagOpen =:= nil orelse FlagOpen =:= [])) andalso
                        (not al_truthy(FuseP)) andalso
                        (al_truthy(FdefP) orelse
                            al_truthy(CallP) orelse
                            ((is_list(Clobs) andalso Clobs =/= []) andalso al_truthy(xa_air_ra_in_list_p("flags", Clobs))))) of
                        true -> al_cons(Ipos_1, FclobAcc);
                        false -> FclobAcc
                    end,
                    FrAcc1_1 = case (al_truthy(FuseP) andalso (not (FlagOpen =:= nil orelse FlagOpen =:= []))) of
                        true -> al_cons(al_cons(FlagOpen, Ipos_1), FrAcc);
                        false -> FrAcc
                    end,
                    FlagOpen1 = case al_truthy(FdefP) of
                        true -> Ipos_1;
                        false -> case al_truthy(FuseP) of
                            true -> nil;
                            false -> FlagOpen
                        end
                    end,
                    ClosingRid = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                        true -> al_car(Astk);
                        false -> nil
                    end,
                    AstkAfterExit = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                        true -> al_cdr(Astk);
                        false -> Astk
                    end,
                    DefRid = case (is_list(AstkAfterExit) andalso AstkAfterExit =/= []) of
                        true -> al_car(AstkAfterExit);
                        false -> nil
                    end,
                    Ur_1 = case ((Uses_1 =:= nil orelse Uses_1 =:= []) orelse
                        ((not al_truthy(StP)) andalso
                            ((al_truthy(ColdP) andalso (not ((Fl band 2) =:= 0))) orelse
                                al_truthy(case al_null(al_cdr(Uses_1)) of
                                    true -> (not al_pairp(al_at(al_car(Uses_1), 2)));
                                    false -> xa_air_ra_opnds_plain_p(Uses_1)
                                end)))) of
                        true -> nil;
                        false -> xa_air_ra_iv_extend_uses(Uses_1, Ipos_1, StP, Spans, FixedEv)
                    end,
                    Sp1_1 = case (Ur_1 =:= nil orelse Ur_1 =:= []) of
                        true -> Spans;
                        false -> al_car(Ur_1)
                    end,
                    Fm1_1 = case ((Ur_1 =:= nil orelse Ur_1 =:= []) orelse al_truthy(ColdP)) of
                        true -> FixedEv;
                        false -> al_cdr(Ur_1)
                    end,
                    Dr_1 = case ((Defs_1 =:= nil orelse Defs_1 =:= []) orelse
                        ((not al_truthy(StP)) andalso
                            (DefRid =:= nil orelse DefRid =:= []) andalso
                            al_truthy(case al_null(al_cdr(Defs_1)) of
                                true -> (not al_pairp(al_at(al_car(Defs_1), 2)));
                                false -> xa_air_ra_opnds_plain_p(Defs_1)
                            end))) of
                        true -> nil;
                        false -> xa_air_ra_iv_extend_defs(Defs_1, Uses_1, Ipos_1, DefRid, StP, Sp1_1, Fm1_1, TiedEv, ArenaM)
                    end,
                    OneDef_1 = ((is_list(Defs_1) andalso Defs_1 =/= []) andalso al_null(al_cdr(Defs_1))),
                    Ohk_1 = case (al_truthy(OneDef_1) andalso (is_list(Uses_1) andalso Uses_1 =/= [])) of
                        true -> xa_air_ra_op_hint_kind(al_at(Mi, 0), X64P, al_null(al_cdr(Uses_1)));
                        false -> 0
                    end,
                    CopyP_1 = (Ohk_1 =:= 4),
                    Hk0_1 = case al_truthy(CopyP_1) of
                        true -> 0;
                        false -> Ohk_1
                    end,
                    Hk_1 = case (Hk0_1 =:= 0) of
                        true -> 0;
                        false -> case (not al_pairp(al_at(al_car(Defs_1), 2))) of
                            true -> Hk0_1;
                            false -> case ((Hk0_1 =:= 2) andalso al_pairp(al_cdr(Uses_1))) of
                                true -> 2;
                                false -> 0
                            end
                        end
                    end,
                    Sp2 = case (Dr_1 =:= nil orelse Dr_1 =:= []) of
                        true -> Sp1_1;
                        false -> al_at(Dr_1, 0)
                    end,
                    Fm2 = case (Dr_1 =:= nil orelse Dr_1 =:= []) of
                        true -> Fm1_1;
                        false -> al_at(Dr_1, 1)
                    end,
                    Tm1_1 = case (Dr_1 =:= nil orelse Dr_1 =:= []) of
                        true -> TiedEv;
                        false -> al_at(Dr_1, 2)
                    end,
                    Tm2_1 = case (al_truthy(CopyP_1) orelse (Hk_1 =:= 1) orelse (Hk_1 =:= 3)) of
                        true -> xa_air_ra_iv_copy_hint(Uses_1, Defs_1, Tm1_1);
                        false -> Tm1_1
                    end,
                    T2e_1 = case ((Hk_1 >= 2) andalso
                        al_pairp(al_cdr(Uses_1)) andalso
                        (not (al_at(al_car(Uses_1), 1) =:= al_at(al_car(al_cdr(Uses_1)), 1)))) of
                        true -> al_cons(al_cons(al_at(al_car(Defs_1), 1), al_at(al_car(al_cdr(Uses_1)), 1)), Tied2Ev);
                        false -> Tied2Ev
                    end,
                    CandNewP_1 = case al_truthy(CopyP_1) of
                        true ->
                            (not (al_at(al_car(Defs_1), 1) =:= al_at(al_car(Uses_1), 1)));
                        false -> nil
                    end,
                    Cand1 = case al_truthy(CandNewP_1) of
                        true -> al_put(Cand, al_at(al_car(Defs_1), 1), al_at(al_car(Uses_1), 1));
                        false -> Cand
                    end,
                    Am2 = case (Dr_1 =:= nil orelse Dr_1 =:= []) of
                        true -> ArenaM;
                        false -> al_at(Dr_1, 3)
                    end,
                    AstkNext = case al_truthy(AenterP) of
                        true ->
                            Rid0 = maps:get(xa_air_ra_arena_id_key(Bid, I), IdMap, nil),
                            Rid = case (Rid0 =:= nil orelse Rid0 =:= []) of
                                true -> 1;
                                false -> Rid0
                            end,
                            al_cons(Rid, AstkAfterExit);
                        false -> AstkAfterExit
                    end,
                    SpAcc1 = case al_truthy(SpP) of
                        true -> al_cons(Ipos_1, SpAcc);
                        false -> SpAcc
                    end,
                    CallAcc1 = case al_truthy(CallP) of
                        true -> al_cons(Ipos_1, CallAcc);
                        false -> CallAcc
                    end,
                    ClobAcc1 = case (Clobs =:= nil orelse Clobs =:= []) of
                        true -> ClobAcc;
                        false -> al_cons(al_cons(Ipos_1, Clobs), ClobAcc)
                    end,
                    AeAcc1 = case al_truthy(AexitP) of
                        true -> al_cons([Ipos_1, xa_air_ra_liv_opnds_vids(Defs_1, nil), ClosingRid], AeAcc);
                        false -> AeAcc
                    end,
                    CspAcc1 = case ((Fl band 256) =:= 0) of
                        true -> CspAcc;
                        false -> al_cons(Ipos_1, CspAcc)
                    end,
                    SoftAcc1 = case ((not ((Fl band 2) =:= 0)) orelse (Ur_1 =:= nil orelse Ur_1 =:= [])) of
                        true -> SoftAcc;
                        false -> xa_air_ra_walk_soft_uses(Uses_1, Ipos_1, SoftAcc)
                    end,
                    Dlist1 = case (Defs_1 =:= nil orelse Defs_1 =:= []) of
                        true -> Dlist;
                        false -> case al_truthy(OneDef_1) of
                            true -> al_cons(al_at(al_car(Defs_1), 1), Dlist);
                            false -> xa_air_ra_liv_small_defs(Defs_1, Dlist)
                        end
                    end,
                    xa_air_ra_iv_walk_insts(
                        Minsts,
                        al_wrap((I + 1)),
                        N,
                        BlkStart,
                        Bid,
                        IdMap,
                        AstkNext,
                        StP,
                        Sp2,
                        Fm2,
                        Tm2_1,
                        Am2,
                        Cand1,
                        FlagOpen1,
                        FrAcc1_1,
                        SpAcc1,
                        CallAcc1,
                        ClobAcc1,
                        AeAcc1,
                        FclobAcc1,
                        CspAcc1,
                        SoftAcc1,
                        Dlist1,
                        case al_truthy(CandNewP_1) of
                            true -> al_cons(al_at(al_car(Defs_1), 1), CandL);
                            false -> CandL
                        end,
                        X64P,
                        ColdP,
                        T2e_1
                    )
            end
    end.

%% Fused single-dispatch hint classification for a single-def instruction: 4 for pure re-typing copies (when 1 use),
%% 1 for x86-64 unary in-place ops, 2 for x86-64 commutative ALU ops, 3 for x86-64 l.mul, else 0.
xa_air_ra_op_hint_kind(Op, X64P, OneUseP) ->
    N = al_len(Op),
    case ((N < 4) orelse (not (al_at(Op, 0) =:= 108)) orelse (not (al_at(Op, 1) =:= 46))) of
        true -> 0;
        false ->
            C = al_at(Op, 2),
            case (al_truthy(OneUseP) andalso
                (N >= 10) andalso
                (((C =:= 118) andalso ((Op =:= "l.val.bits") orelse (Op =:= "l.val.from.i64"))) orelse
                    ((C =:= 105) andalso (Op =:= "l.i64.to.ptr")) orelse
                    ((C =:= 112) andalso (Op =:= "l.ptr.to.i64")))) of
                true -> 4;
                false -> case (not al_truthy(X64P)) of
                    true -> 0;
                    false -> case (C =:= 97) of
                        true -> case ((Op =:= "l.add") orelse (Op =:= "l.and")) of
                            true -> 2;
                            false -> 0
                        end;
                        false -> case (C =:= 111) of
                            true -> case (Op =:= "l.or") of
                                true -> 2;
                                false -> 0
                            end;
                            false -> case (C =:= 120) of
                                true -> case (Op =:= "l.xor") of
                                    true -> 2;
                                    false -> 0
                                end;
                                false -> case (C =:= 109) of
                                    true -> case (Op =:= "l.mul") of
                                        true -> 3;
                                        false -> 0
                                    end;
                                    false -> case (C =:= 110) of
                                        true -> case ((Op =:= "l.not") orelse (Op =:= "l.neg")) of
                                            true -> 1;
                                            false -> 0
                                        end;
                                        false -> case (C =:= 98) of
                                            true -> case (Op =:= "l.bswap") of
                                                true -> 1;
                                                false -> 0
                                            end;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% x86-64 two-address hint kind of an AIR-L op: 1 when the backend copies operand 0 into the destination before an
%% in-place unary op (`l.not`, `l.neg`, `l.bswap`), 2 for commutative ALU ops it can also apply in place to operand 1
%% (`l.add`, `l.and`, `l.or`, `l.xor`, already tied to operand 0), 3 for `l.mul` (both), else 0.
xa_air_ra_x64_hint_kind(Op) ->
    case ((al_len(Op) < 4) orelse (not (al_at(Op, 0) =:= 108)) orelse (not (al_at(Op, 1) =:= 46))) of
        true -> 0;
        false ->
            C = al_at(Op, 2),
            case (C =:= 97) of
                true -> case ((Op =:= "l.add") orelse (Op =:= "l.and")) of
                    true -> 2;
                    false -> 0
                end;
                false -> case (C =:= 111) of
                    true -> case (Op =:= "l.or") of
                        true -> 2;
                        false -> 0
                    end;
                    false -> case (C =:= 120) of
                        true -> case (Op =:= "l.xor") of
                            true -> 2;
                            false -> 0
                        end;
                        false -> case (C =:= 109) of
                            true -> case (Op =:= "l.mul") of
                                true -> 3;
                                false -> 0
                            end;
                            false -> case (C =:= 110) of
                                true -> case ((Op =:= "l.not") orelse (Op =:= "l.neg")) of
                                    true -> 1;
                                    false -> 0
                                end;
                                false -> case (C =:= 98) of
                                    true -> case (Op =:= "l.bswap") of
                                        true -> 1;
                                        false -> 0
                                    end;
                                    false -> 0
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing).
xa_air_ra_copy_op_p(Op) ->
    ((al_len(Op) >= 10) andalso
        (al_at(Op, 0) =:= 108) andalso
        ((Op =:= "l.i64.to.ptr") orelse
            (Op =:= "l.ptr.to.i64") orelse
            (Op =:= "l.val.bits") orelse
            (Op =:= "l.val.from.i64"))).

%% Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
%% register, which linear scan can reuse when the source's interval ends at this instruction (no move). Prepends a
%% `(dv uv)` event, which applies only while the def has no tied hint yet (see xa-air-ra-ev-tied).
xa_air_ra_iv_copy_hint(Uses, Defs, TiedEv) ->
    Dv = al_at(al_car(Defs), 1),
    Uv = al_at(al_car(Uses), 1),
    case (is_number(Dv) andalso is_number(Uv) andalso (Uv >= 0)) of
        true -> al_cons([Dv | [Uv]], TiedEv);
        false -> TiedEv
    end.

%% Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
%% metadata, the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots; `cand-l` lists their defs), cold
%% safepoints, soft fixed-operand uses, the defined vregs (parameters included) for copy-class def counting and, for
%% x86-64 (`x64-p`), two-address hints (secondary ties in `tied2-ev`).
xa_air_ra_iv_walk_blks(Ord, Blks, LiveIn, LiveOut, IdMap, ArenaIn, CurPos, StP, Spans, FixedEv, TiedEv, ArenaM, Cand, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc, BlkSpans, CspAcc, SoftAcc, Dlist, CandL, X64P, Tied2Ev) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true ->
            al_vec([
                Spans,
                FixedEv,
                TiedEv,
                ArenaM,
                lists:reverse(FrAcc),
                lists:reverse(SpAcc),
                lists:reverse(CallAcc),
                lists:reverse(ClobAcc),
                lists:reverse(AeAcc),
                lists:reverse(FclobAcc),
                BlkSpans,
                Cand,
                lists:reverse(CspAcc),
                SoftAcc,
                Dlist,
                CandL,
                CurPos,
                Tied2Ev
            ]);
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            BlkStart = CurPos,
            Params = al_at(Blk, 3),
            Minsts = al_at(Blk, 4),
            Astk = case (al_len(ArenaIn) =:= 0) of
                true -> nil;
                false -> maps:get(Bid, ArenaIn, nil)
            end,
            InRid = case (is_list(Astk) andalso Astk =/= []) of
                true -> al_car(Astk);
                false -> nil
            end,
            Sp1 = case al_truthy(StP) of
                true ->
                    xa_air_ra_iv_note_start_vids(
                        Params,
                        BlkStart,
                        xa_air_ra_iv_note_start_vids(al_at(LiveIn, Bid), BlkStart, Spans)
                    );
                false -> Spans
            end,
            Am0 = xa_air_ra_iv_mark_vids_arena(Params, InRid, ArenaM),
            Wres = xa_air_ra_iv_walk_insts(
                Minsts,
                0,
                al_len(Minsts),
                BlkStart,
                Bid,
                IdMap,
                Astk,
                StP,
                Sp1,
                FixedEv,
                TiedEv,
                Am0,
                Cand,
                nil,
                FrAcc,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc,
                CspAcc,
                SoftAcc,
                xa_rev_prepend(Params, Dlist),
                CandL,
                X64P,
                al_at(Blk, 2),
                Tied2Ev
            ),
            BlkEnd = al_at(Wres, 0),
            Sp2 = case al_truthy(StP) of
                true -> xa_air_ra_iv_note_start_vids(al_at(LiveOut, Bid), BlkEnd, al_at(Wres, 1));
                false -> al_at(Wres, 1)
            end,
            Bs1 = al_put(BlkSpans, Bid, al_cons(BlkStart, BlkEnd)),
            xa_air_ra_iv_walk_blks(
                al_cdr(Ord),
                Blks,
                LiveIn,
                LiveOut,
                IdMap,
                ArenaIn,
                BlkEnd,
                StP,
                Sp2,
                al_at(Wres, 2),
                al_at(Wres, 3),
                al_at(Wres, 4),
                al_at(Wres, 11),
                al_at(Wres, 5),
                al_at(Wres, 6),
                al_at(Wres, 7),
                al_at(Wres, 8),
                al_at(Wres, 9),
                al_at(Wres, 10),
                Bs1,
                al_at(Wres, 12),
                al_at(Wres, 13),
                al_at(Wres, 14),
                al_at(Wres, 15),
                X64P,
                al_at(Wres, 16)
            )
    end.

%% Records a vreg's final `(start . end)` span at its first sighting in the reverse walk (= its last forward position).
xa_air_ra_iv_note_end(Vid, Pos, Starts, Spans) ->
    case maps:is_key(Vid, Spans) of
        true -> Spans;
        false -> al_put(Spans, Vid, al_cons(maps:get(Vid, Starts, nil), Pos))
    end.

%% Reverse-walk span ends for every vreg ID in a list at `pos`.
xa_air_ra_iv_note_end_vids(Vids, Pos, Starts, Spans) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Spans;
        false ->
            xa_air_ra_iv_note_end_vids(
                al_cdr(Vids),
                Pos,
                Starts,
                xa_air_ra_iv_note_end(al_car(Vids), Pos, Starts, Spans)
            )
    end.

%% Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses).
xa_air_ra_iv_note_end_uses(Uses, Pos, Starts, Spans) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Spans;
        false ->
            xa_air_ra_iv_note_end_uses(
                al_cdr(Uses),
                Pos,
                Starts,
                xa_air_ra_iv_note_end(al_at(al_car(Uses), 1), Pos, Starts, Spans)
            )
    end.

%% Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
%% namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
xa_air_ra_iv_note_end_max(Vid, Pos, Starts, Spans) ->
    Cur = maps:get(Vid, Spans, nil),
    case (Cur =:= nil orelse Cur =:= []) of
        true -> al_put(Spans, Vid, al_cons(maps:get(Vid, Starts, nil), Pos));
        false -> case (al_cdr(Cur) < Pos) of
            true -> al_put(Spans, Vid, al_cons(al_car(Cur), Pos));
            false -> Spans
        end
    end.

%% Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise).
xa_air_ra_iv_note_end_defs(Defs, Ipos, Starts, Spans) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Spans;
        false ->
            D = al_car(Defs),
            xa_air_ra_iv_note_end_defs(
                al_cdr(Defs),
                Ipos,
                Starts,
                case (al_at(D, 2) =:= early) of
                    true -> xa_air_ra_iv_note_end(al_at(D, 1), Ipos, Starts, Spans);
                    false -> xa_air_ra_iv_note_end_max(al_at(D, 1), al_wrap((Ipos + 1)), Starts, Spans)
                end
            )
    end.

%% Visits one block's instructions last-to-first (defs before uses) recording span ends.
xa_air_ra_iv_rev_insts(Minsts, I, BlkStart, Starts, Spans) ->
    case (I < 0) of
        true -> Spans;
        false ->
            Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
            Mi = al_at(Minsts, I),
            S1 = xa_air_ra_iv_note_end_defs(al_at(Mi, 2), Ipos, Starts, Spans),
            xa_air_ra_iv_rev_insts(
                Minsts,
                al_wrap((I - 1)),
                BlkStart,
                Starts,
                xa_air_ra_iv_note_end_uses(al_at(Mi, 1), Ipos, Starts, S1)
            )
    end.

%% Reverse of the forward interval walk over `rord` (reversed block order): live-out, instructions, params
%% (`blk-start+1`), live-in; yields each vreg's `(min . max)` position span with one map insert per vreg.
xa_air_ra_iv_rev_blks(Rord, Blks, LiveIn, LiveOut, BlkSpans, Starts, Spans) ->
    case (Rord =:= nil orelse Rord =:= []) of
        true -> Spans;
        false ->
            Bid = al_car(Rord),
            Blk = al_at(Blks, Bid),
            Bs = maps:get(Bid, BlkSpans, nil),
            BlkStart = al_car(Bs),
            Minsts = al_at(Blk, 4),
            S1 = xa_air_ra_iv_note_end_vids(al_at(LiveOut, Bid), al_cdr(Bs), Starts, Spans),
            S2 = xa_air_ra_iv_rev_insts(Minsts, al_wrap((al_len(Minsts) - 1)), BlkStart, Starts, S1),
            S3 = xa_air_ra_iv_note_end_vids(al_at(Blk, 3), al_wrap((BlkStart + 1)), Starts, S2),
            xa_air_ra_iv_rev_blks(
                al_cdr(Rord),
                Blks,
                LiveIn,
                LiveOut,
                BlkSpans,
                Starts,
                xa_air_ra_iv_note_end_vids(al_at(LiveIn, Bid), BlkStart, Starts, S3)
            )
    end.

%% Positions of the `(pos . regs)` explicit clobber records, in record order.
xa_air_ra_xp_clob_poss(ClobList, Acc) ->
    case (ClobList =:= nil orelse ClobList =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_xp_clob_poss(al_cdr(ClobList), al_cons(al_car(al_car(ClobList)), Acc))
    end.

%% Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers.
xa_air_ra_xp_positions(SpList, CallList, ClobList) ->
    xa_air_ra_iset_union(
        xa_air_ra_iset_union(xa_air_ra_ensure_iset(SpList), xa_air_ra_ensure_iset(CallList)),
        xa_air_ra_ensure_iset(xa_air_ra_xp_clob_poss(ClobList, nil))
    ).

%% Drops the elements below `p` from the front of an ascending list.
xa_air_ra_xp_drop_below(Xs, P) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso (al_car(Xs) < P)) of
        true -> xa_air_ra_xp_drop_below(al_cdr(Xs), P);
        false -> Xs
    end.

%% Merges position kinds: bit 0 is a safepoint, bit 1 a call, bit 2 a cold safepoint, and bit 3 any crossing.
%% The last bit preserves explicit-clobber-only positions in the compact interval record.
xa_air_ra_xp_kinds(Ips, Sps, Calls, Csps, Acc) ->
    case (Ips =:= nil orelse Ips =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ips),
            S1 = xa_air_ra_xp_drop_below(Sps, P),
            C1 = xa_air_ra_xp_drop_below(Calls, P),
            K1 = xa_air_ra_xp_drop_below(Csps, P),
            xa_air_ra_xp_kinds(
                al_cdr(Ips),
                S1,
                C1,
                K1,
                al_cons(((case ((is_list(S1) andalso S1 =/= []) andalso (al_car(S1) =:= P)) of
                    true -> 9;
                    false -> 8
                end bor case ((is_list(C1) andalso C1 =/= []) andalso (al_car(C1) =:= P)) of
                    true -> 2;
                    false -> 0
                end) bor case ((is_list(K1) andalso K1 =/= []) andalso (al_car(K1) =:= P)) of
                    true -> 4;
                    false -> 0
                end), Acc)
            )
    end.

%% Collects the positions ipv[k..] below `hi`, OR-ing their kind bits; returns `(bits . positions-reversed)`.
xa_air_ra_xp_range_scan(Hi, Ipv, Kv, K, N, Bits, Acc) ->
    case ((K >= N) orelse (al_at(Ipv, K) >= Hi)) of
        true -> al_cons(Bits, Acc);
        false ->
            xa_air_ra_xp_range_scan(
                Hi,
                Ipv,
                Kv,
                al_wrap((K + 1)),
                N,
                (Bits bor al_at(Kv, K)),
                al_cons(al_at(Ipv, K), Acc)
            )
    end.

%% Crossing scan of one vreg over its ascending live ranges `rs`: the interesting positions strictly inside a range.
%% Returns `(kind-bits . positions)`, positions ascending.
xa_air_ra_xp_ranges(Rs, Ipv, Kv, N, Bits, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> al_cons(Bits, lists:reverse(Acc));
        false ->
            R = xa_air_ra_xp_range_scan(
                al_cdr(al_car(Rs)),
                Ipv,
                Kv,
                xa_air_ra_vec_first_gt(Ipv, al_car(al_car(Rs)), 0, N),
                N,
                Bits,
                Acc
            ),
            xa_air_ra_xp_ranges(al_cdr(Rs), Ipv, Kv, N, al_car(R), al_cdr(R))
    end.

%% Builds the crossing context `(vec ipv kv)` (interesting positions and their kind bits) from the interval walk
%% results, or nil when the function has no call, safepoint or clobbering instruction. Cold-safepoint positions
%% (`csp-list`) get kind bit 4.
xa_air_ra_xp_context(SpList, CallList, ClobList, CspList) ->
    Sps = xa_air_ra_ensure_iset(SpList),
    Calls = xa_air_ra_ensure_iset(CallList),
    Csps = xa_air_ra_ensure_iset(CspList),
    Ips = xa_air_ra_iset_union(xa_air_ra_xp_positions(Sps, Calls, ClobList), Csps),
    case (Ips =:= nil orelse Ips =:= []) of
        true -> nil;
        false ->
            al_vec([
                xa_air_list_to_vec(Ips),
                xa_air_list_to_vec(xa_air_ra_xp_kinds(Ips, Sps, Calls, Csps, nil))
            ])
    end.

%% Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
%% out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
xa_air_ra_csp_positions(Ord, Blks, BlkSpans, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bid = al_car(Ord),
            Bs = maps:get(Bid, BlkSpans, nil),
            Minsts = al_at(al_at(Blks, Bid), 4),
            xa_air_ra_csp_positions(
                al_cdr(Ord),
                Blks,
                BlkSpans,
                case (Bs =:= nil orelse Bs =:= []) of
                    true -> Acc;
                    false -> xa_air_ra_csp_insts(Minsts, 0, al_len(Minsts), al_car(Bs), Acc)
                end
            )
    end.

%% Prepends the positions of one block's cold-safepoint instructions (reversed accumulation).
xa_air_ra_csp_insts(Minsts, I, N, BlkStart, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_ra_csp_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                BlkStart,
                case ((al_at(al_at(Minsts, I), 4) band 256) =:= 0) of
                    true -> Acc;
                    false -> al_cons(al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))), Acc)
                end
            )
    end.

%% Prepends the partner events of one edge-copy list (`(dst . src)` to `ein`, `(src . dst)` to `eout`; self-copies
%% skipped).
xa_air_ra_ec_partner_pairs(Pairs, Ein, Eout) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_cons(Ein, Eout);
        false ->
            D = al_car(al_car(Pairs)),
            Sv = al_cdr(al_car(Pairs)),
            case (D =:= Sv) of
                true -> xa_air_ra_ec_partner_pairs(al_cdr(Pairs), Ein, Eout);
                false ->
                    xa_air_ra_ec_partner_pairs(
                        al_cdr(Pairs),
                        al_cons(al_cons(D, Sv), Ein),
                        al_cons(al_cons(Sv, D), Eout)
                    )
            end
    end.

%% Prepends the partner events of every pair of one block's outgoing edge-copy lists.
xa_air_ra_ec_partner_ecs(Ecs, Ein, Eout) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> al_cons(Ein, Eout);
        false ->
            R = xa_air_ra_ec_partner_pairs(al_nth(1, al_car(Ecs)), Ein, Eout),
            xa_air_ra_ec_partner_ecs(al_cdr(Ecs), al_car(R), al_cdr(R))
    end.

%% Edge-copy partner events over the block order, each list sorted by vid (program order kept per vid): `(ein . eout)`
%% with `(param . vreg copied into it)` and `(vreg . param it is copied into)` events (copy-coalescing hints for linear
%% scan, folded per vreg by xa-air-ra-ev-uniq).
xa_air_ra_ec_partner_maps(Ord, Blks, Ein, Eout) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(xa_air_ra_sort_car(lists:reverse(Ein)), xa_air_ra_sort_car(lists:reverse(Eout)));
        false ->
            R = xa_air_ra_ec_partner_ecs(al_at(al_at(Blks, al_car(Ord)), 6), Ein, Eout),
            xa_air_ra_ec_partner_maps(al_cdr(Ord), Blks, al_car(R), al_cdr(R))
    end.

%% Prepends range [lo, hi] to the ascending ranges `rest` (all after it), merging when the first one starts at hi+1.
xa_air_ra_rng_add(Lo, Hi, Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso (al_wrap((Hi + 1)) >= al_car(al_car(Rest)))) of
        true -> al_cons(al_cons(Lo, xa_air_ra_max2(Hi, al_cdr(al_car(Rest)))), al_cdr(Rest));
        false -> al_cons(al_cons(Lo, Hi), Rest)
    end.

%% Opens a run of `vid` ending at `hi` (its last position in the current block).
xa_air_ra_rng_open(Vid, Hi, Rng) ->
    Ent = maps:get(Vid, Rng, nil),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> al_put(Rng, Vid, al_vec([true, Hi, nil, Hi]));
        false -> case al_truthy(al_at(Ent, 0)) of
            true -> Rng;
            false -> al_put(Rng, Vid, al_vec([true, Hi, al_at(Ent, 2), al_at(Ent, 3)]))
        end
    end.

%% Closes `vid`'s open run at `lo`; with no open run, adds [lo, hi0] (a dead def or parameter) unless already covered.
xa_air_ra_rng_close(Vid, Lo, Hi0, Rng) ->
    Ent = maps:get(Vid, Rng, nil),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> al_put(Rng, Vid, al_vec([nil, 0, [al_cons(Lo, Hi0)], Hi0]));
        false -> case al_truthy(al_at(Ent, 0)) of
            true -> al_put(Rng, Vid, al_vec([nil, 0, xa_air_ra_rng_add(Lo, al_at(Ent, 1), al_at(Ent, 2)), al_at(Ent, 3)]));
            false -> case (al_pairp(al_at(Ent, 2)) andalso
                (al_car(al_car(al_at(Ent, 2))) =< Lo) andalso
                (Hi0 =< al_cdr(al_car(al_at(Ent, 2))))) of
                true -> Rng;
                false -> al_put(Rng, Vid, al_vec([nil, 0, xa_air_ra_rng_add(Lo, Hi0, al_at(Ent, 2)), al_at(Ent, 3)]))
            end
        end
    end.

%% Removes key `k` from a small association list `al` (preserving order of remaining entries).
xa_air_ra_alist_del_int(K, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> xa_rev_prepend(Acc, al_cdr(Al));
            false -> xa_air_ra_alist_del_int(K, al_cdr(Al), al_cons(al_car(Al), Acc))
        end
    end.

%% Converts a small `(vid . pos)` association list into a map once local open runs exceed 16.
xa_air_ra_lm_alist_to_map(Al, M) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> M;
        false -> xa_air_ra_lm_alist_to_map(al_cdr(Al), al_put(M, al_car(al_car(Al)), al_cdr(al_car(Al))))
    end.

%% Looks up `vid` in hybrid block-local map `lm` (nil, small assoc list, or map).
xa_air_ra_lm_get(Lm, Vid) ->
    case (Lm =:= nil orelse Lm =:= []) of
        true -> nil;
        false -> case (is_list(Lm) andalso Lm =/= []) of
            true -> xa_air_ra_alist_get_int(Vid, Lm);
            false -> maps:get(Vid, Lm, nil)
        end
    end.

%% Inserts absent `vid -> pos` into hybrid block-local map `lm` (promoting to map past 16 entries).
xa_air_ra_lm_put(Lm, Nlm, Vid, Pos) ->
    case ((Lm =:= nil orelse Lm =:= []) orelse (is_list(Lm) andalso Lm =/= [])) of
        true -> case (Nlm < 16) of
            true -> al_cons(al_cons(Vid, Pos), Lm);
            false -> al_put(xa_air_ra_lm_alist_to_map(Lm, #{}), Vid, Pos)
        end;
        false -> al_put(Lm, Vid, Pos)
    end.

%% Deletes `vid` from hybrid block-local map `lm`.
xa_air_ra_lm_del(Lm, Vid) ->
    case (Lm =:= nil orelse Lm =:= []) of
        true -> nil;
        false -> case (is_list(Lm) andalso Lm =/= []) of
            true -> xa_air_ra_alist_del_int(Vid, Lm, nil);
            false -> maps:remove(Vid, Lm)
        end
    end.

%% Collects the vreg keys of the association-list form `al` of a hybrid block-local map onto `acc`.
xa_air_ra_lm_keys_al(Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false -> xa_air_ra_lm_keys_al(al_cdr(Al), al_cons(al_car(al_car(Al)), Acc))
    end.

%% Returns all keys currently held in hybrid block-local map `lm`.
xa_air_ra_lm_keys(Lm) ->
    case (Lm =:= nil orelse Lm =:= []) of
        true -> nil;
        false -> case (is_list(Lm) andalso Lm =/= []) of
            true -> xa_air_ra_lm_keys_al(Lm, nil);
            false -> maps:keys(Lm)
        end
    end.

%% Backward walk over one block, closing defs before opening uses at each instruction. Keep both
%% operand cursors to load each MIR instruction once. `i` counts instructions not yet loaded.
% local
% -spec xa_air_ra_rngl_insts(list(), integer(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_ra_rngl_insts(Minsts, I, Defs, Uses, Ipos, Rng, Lm, Nlm, Lout) ->
    case (is_list(Defs) andalso Defs =/= []) of
        true -> D = al_car(Defs),
        Vid = al_at(D, 1),
        P = case (al_at(D, 2) =:= early) of
            true -> Ipos;
            false -> al_wrap((Ipos + 1))
        end,
        H = case (Nlm =:= 0) of
            true -> nil;
            false -> xa_air_ra_lm_get(Lm, Vid)
        end,
        case (H =:= nil orelse H =:= []) of
            true ->
                xa_air_ra_rngl_insts(
                    Minsts,
                    I,
                    al_cdr(Defs),
                    Uses,
                    Ipos,
                    xa_air_ra_rng_close(Vid, P, P, Rng),
                    Lm,
                    Nlm,
                    Lout
                );
            false ->
                xa_air_ra_rngl_insts(
                    Minsts,
                    I,
                    al_cdr(Defs),
                    Uses,
                    Ipos,
                    Rng,
                    xa_air_ra_lm_del(Lm, Vid),
                    al_wrap((Nlm - 1)),
                    al_cons([Vid | al_cons(P, H)], Lout)
                )
        end;
        false -> case (is_list(Uses) andalso Uses =/= []) of
            true -> Vid_1 = al_at(al_car(Uses), 1),
            case ((Nlm > 0) andalso (not al_null(xa_air_ra_lm_get(Lm, Vid_1)))) of
                true -> xa_air_ra_rngl_insts(Minsts, I, nil, al_cdr(Uses), Ipos, Rng, Lm, Nlm, Lout);
                false ->
                    Ent = maps:get(Vid_1, Rng, nil),
                    case ((not (Ent =:= nil orelse Ent =:= [])) andalso al_truthy(al_at(Ent, 0))) of
                        true -> xa_air_ra_rngl_insts(Minsts, I, nil, al_cdr(Uses), Ipos, Rng, Lm, Nlm, Lout);
                        false ->
                            xa_air_ra_rngl_insts(
                                Minsts,
                                I,
                                nil,
                                al_cdr(Uses),
                                Ipos,
                                Rng,
                                xa_air_ra_lm_put(Lm, Nlm, Vid_1, Ipos),
                                al_wrap((Nlm + 1)),
                                Lout
                            )
                    end
            end;
            false -> case (I =< 0) of
                true -> al_vec([Rng, Lm, Nlm, Lout]);
                false -> J = al_wrap((I - 1)),
                Mi = al_at(Minsts, J),
                xa_air_ra_rngl_insts(Minsts, J, al_at(Mi, 2), al_at(Mi, 1), al_wrap((Ipos - 2)), Rng, Lm, Nlm, Lout)
            end
        end
    end.

%% Closes the runs of the block parameters `ps` at block start `bs` (a never-sighted one covers [bs, bs+1]); returns
%% `(vec rng lm nlm lout)`.
xa_air_ra_rngl_params(Ps, Bs, Rng, Lm, Nlm, Lout) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_vec([Rng, Lm, Nlm, Lout]);
        false ->
            V = al_car(Ps),
            H = case (Nlm =:= 0) of
                true -> nil;
                false -> xa_air_ra_lm_get(Lm, V)
            end,
            case (H =:= nil orelse H =:= []) of
                true ->
                    xa_air_ra_rngl_params(
                        al_cdr(Ps),
                        Bs,
                        xa_air_ra_rng_close(V, Bs, al_wrap((Bs + 1)), Rng),
                        Lm,
                        Nlm,
                        Lout
                    );
                false ->
                    xa_air_ra_rngl_params(
                        al_cdr(Ps),
                        Bs,
                        Rng,
                        xa_air_ra_lm_del(Lm, V),
                        al_wrap((Nlm - 1)),
                        al_cons([V | al_cons(Bs, H)], Lout)
                    )
            end
    end.

%% Moves the local run of `vid` opened at `h` into `rng` (it continues into the previous block).
xa_air_ra_rngl_transfer(Vid, H, Rng) ->
    Ent = maps:get(Vid, Rng, nil),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> al_put(Rng, Vid, al_vec([true, H, nil, H]));
        false -> al_put(Rng, Vid, al_vec([true, H, al_at(Ent, 2), xa_air_ra_max2(H, al_at(Ent, 3))]))
    end.

%% Closes at `bs` the runs of the live-in vregs `a` that are not live out of the previous block (local runs emit a
%% segment; parameters are already closed); returns `(vec rng lout nloc)`, `nloc` counting the local runs closed.
xa_air_ra_rngl_close_ins(A, Bs, Params, Rng, Lm, Lout, Nloc) ->
    case (A =:= nil orelse A =:= []) of
        true -> al_vec([Rng, Lout, Nloc]);
        false ->
            V = al_car(A),
            H = case (Lm =:= nil orelse Lm =:= []) of
                true -> nil;
                false -> xa_air_ra_lm_get(Lm, V)
            end,
            case (not (H =:= nil orelse H =:= [])) of
                true -> xa_air_ra_rngl_close_ins(
                    al_cdr(A),
                    Bs,
                    Params,
                    Rng,
                    Lm,
                    al_cons([V | al_cons(Bs, H)], Lout),
                    al_wrap((Nloc + 1))
                );
                false -> case ((not (Params =:= nil orelse Params =:= [])) andalso al_truthy(xa_air_ra_memq_int(V, Params))) of
                    true -> xa_air_ra_rngl_close_ins(al_cdr(A), Bs, Params, Rng, Lm, Lout, Nloc);
                    false -> xa_air_ra_rngl_close_ins(al_cdr(A), Bs, Params, xa_air_ra_rng_close(V, Bs, Bs, Rng), Lm, Lout, Nloc)
                end
            end
    end.

%% Opens runs for every vreg of `vids` at `hi`.
xa_air_ra_rng_open_vids(Vids, Hi, Rng) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Rng;
        false -> xa_air_ra_rng_open_vids(al_cdr(Vids), Hi, xa_air_ra_rng_open(al_car(Vids), Hi, Rng))
    end.

%% Fast-path block boundary when `lm` is empty and the block has no parameters (zero `lm` or `params` checks).
xa_air_ra_rngl_boundary_fast(A, B, Bs, Hi, Rng) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_air_ra_rng_open_vids(B, Hi, Rng);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_air_ra_rngl_close_ins_fast(A, Bs, Rng);
            false -> case (al_car(A) =:= al_car(B)) of
                true -> xa_air_ra_rngl_boundary_fast(al_cdr(A), al_cdr(B), Bs, Hi, Rng);
                false -> case (al_car(A) < al_car(B)) of
                    true -> xa_air_ra_rngl_boundary_fast(al_cdr(A), B, Bs, Hi, xa_air_ra_rng_close(al_car(A), Bs, Bs, Rng));
                    false -> xa_air_ra_rngl_boundary_fast(A, al_cdr(B), Bs, Hi, xa_air_ra_rng_open(al_car(B), Hi, Rng))
                end
            end
        end
    end.

%% Fast-path close of live-in vregs `a` at `bs` when `lm` and `params` are both empty.
xa_air_ra_rngl_close_ins_fast(A, Bs, Rng) ->
    case (A =:= nil orelse A =:= []) of
        true -> Rng;
        false -> xa_air_ra_rngl_close_ins_fast(al_cdr(A), Bs, xa_air_ra_rng_close(al_car(A), Bs, Bs, Rng))
    end.

%% Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there (local runs `lm`) with the
%% sorted live-out set `b` of the block before it (ending at `hi` + 1). A run in both stays open (a local one moves into
%% `rng`), one only live-in closes at `bs`, a vreg only live-out opens a run at `hi`. Returns `(vec rng lout nloc)`.
xa_air_ra_rngl_boundary(A, B, Bs, Hi, Params, Rng, Lm, Lout, Nloc) ->
    case (A =:= nil orelse A =:= []) of
        true -> al_vec([xa_air_ra_rng_open_vids(B, Hi, Rng), Lout, Nloc]);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_air_ra_rngl_close_ins(A, Bs, Params, Rng, Lm, Lout, Nloc);
            false -> case (al_car(A) =:= al_car(B)) of
                true -> V = al_car(A),
                H = case (Lm =:= nil orelse Lm =:= []) of
                    true -> nil;
                    false -> xa_air_ra_lm_get(Lm, V)
                end,
                case (not (H =:= nil orelse H =:= [])) of
                    true -> xa_air_ra_rngl_boundary(
                        al_cdr(A),
                        al_cdr(B),
                        Bs,
                        Hi,
                        Params,
                        xa_air_ra_rngl_transfer(V, H, Rng),
                        Lm,
                        Lout,
                        al_wrap((Nloc + 1))
                    );
                    false -> case ((not (Params =:= nil orelse Params =:= [])) andalso al_truthy(xa_air_ra_memq_int(V, Params))) of
                        true -> xa_air_ra_rngl_boundary(
                            al_cdr(A),
                            al_cdr(B),
                            Bs,
                            Hi,
                            Params,
                            xa_air_ra_rng_open(V, Hi, Rng),
                            Lm,
                            Lout,
                            Nloc
                        );
                        false -> xa_air_ra_rngl_boundary(al_cdr(A), al_cdr(B), Bs, Hi, Params, Rng, Lm, Lout, Nloc)
                    end
                end;
                false -> case (al_car(A) < al_car(B)) of
                    true -> V_1 = al_car(A),
                    H_1 = case (Lm =:= nil orelse Lm =:= []) of
                        true -> nil;
                        false -> xa_air_ra_lm_get(Lm, V_1)
                    end,
                    case (not (H_1 =:= nil orelse H_1 =:= [])) of
                        true -> xa_air_ra_rngl_boundary(
                            al_cdr(A),
                            B,
                            Bs,
                            Hi,
                            Params,
                            Rng,
                            Lm,
                            al_cons([V_1 | al_cons(Bs, H_1)], Lout),
                            al_wrap((Nloc + 1))
                        );
                        false -> case ((not (Params =:= nil orelse Params =:= [])) andalso al_truthy(xa_air_ra_memq_int(V_1, Params))) of
                            true -> xa_air_ra_rngl_boundary(al_cdr(A), B, Bs, Hi, Params, Rng, Lm, Lout, Nloc);
                            false -> xa_air_ra_rngl_boundary(
                                al_cdr(A),
                                B,
                                Bs,
                                Hi,
                                Params,
                                xa_air_ra_rng_close(V_1, Bs, Bs, Rng),
                                Lm,
                                Lout,
                                Nloc
                            )
                        end
                    end;
                    false -> xa_air_ra_rngl_boundary(
                        A,
                        al_cdr(B),
                        Bs,
                        Hi,
                        Params,
                        xa_air_ra_rng_open(al_car(B), Hi, Rng),
                        Lm,
                        Lout,
                        Nloc
                    )
                end
            end
        end
    end.

%% Local runs of `ks` (keys of `lm`) not in the sorted live-in set `ins` (only with inconsistent liveness): they stay
%% open into the previous block (moved into `rng`), or close at position 0 after the entry block (`entry-p`, segments).
xa_air_ra_rngl_leftovers(Ks, Ins, Lm, EntryP, Rng, Lout) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Rng, Lout);
        false -> case al_truthy(xa_air_ra_memq_int(al_car(Ks), Ins)) of
            true -> xa_air_ra_rngl_leftovers(al_cdr(Ks), Ins, Lm, EntryP, Rng, Lout);
            false -> case al_truthy(EntryP) of
                true -> xa_air_ra_rngl_leftovers(
                    al_cdr(Ks),
                    Ins,
                    Lm,
                    EntryP,
                    Rng,
                    al_cons([al_car(Ks) | al_cons(0, xa_air_ra_lm_get(Lm, al_car(Ks)))], Lout)
                );
                false -> xa_air_ra_rngl_leftovers(
                    al_cdr(Ks),
                    Ins,
                    Lm,
                    EntryP,
                    xa_air_ra_rngl_transfer(al_car(Ks), xa_air_ra_lm_get(Lm, al_car(Ks)), Rng),
                    Lout
                )
            end
        end
    end.

%% Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before),
%% threading the range map `rng` and the local segments `lout`; returns `(rng . lout)`.
xa_air_ra_rng_blks(Rord, Blks, LiveIn, LiveOut, BlkSpans, Rng, Lout) ->
    case (Rord =:= nil orelse Rord =:= []) of
        true -> al_cons(Rng, Lout);
        false ->
            Bid = al_car(Rord),
            Bs = al_car(maps:get(Bid, BlkSpans, nil)),
            Blk = al_at(Blks, Bid),
            Minsts = al_at(Blk, 4),
            N = al_len(Minsts),
            Params = al_at(Blk, 3),
            R1 = case (N =:= 0) of
                true -> al_vec([Rng, nil, 0, Lout]);
                false ->
                    xa_air_ra_rngl_insts(
                        Minsts,
                        N,
                        nil,
                        nil,
                        al_wrap((Bs + al_wrap((2 * al_wrap((N + 1)))))),
                        Rng,
                        nil,
                        0,
                        Lout
                    )
            end,
            R2 = case (Params =:= nil orelse Params =:= []) of
                true -> R1;
                false -> xa_air_ra_rngl_params(Params, Bs, al_at(R1, 0), al_at(R1, 1), al_at(R1, 2), al_at(R1, 3))
            end,
            Rng2 = al_at(R2, 0),
            Lm = al_at(R2, 1),
            Nlm = al_at(R2, 2),
            Lout2 = al_at(R2, 3),
            Ins = al_at(LiveIn, Bid),
            Nxt = al_cdr(Rord),
            case ((Nlm =:= 0) andalso (Params =:= nil orelse Params =:= [])) of
                true ->
                    Rng3 = case (Nxt =:= nil orelse Nxt =:= []) of
                        true -> xa_air_ra_rngl_close_ins_fast(Ins, Bs, Rng2);
                        false -> xa_air_ra_rngl_boundary_fast(Ins, al_at(LiveOut, al_car(Nxt)), Bs, al_wrap((Bs - 1)), Rng2)
                    end,
                    xa_air_ra_rng_blks(Nxt, Blks, LiveIn, LiveOut, BlkSpans, Rng3, Lout2);
                false ->
                    R3 = case (Nxt =:= nil orelse Nxt =:= []) of
                        true -> xa_air_ra_rngl_close_ins(Ins, Bs, Params, Rng2, Lm, Lout2, 0);
                        false ->
                            xa_air_ra_rngl_boundary(
                                Ins,
                                al_at(LiveOut, al_car(Nxt)),
                                Bs,
                                al_wrap((Bs - 1)),
                                Params,
                                Rng2,
                                Lm,
                                Lout2,
                                0
                            )
                    end,
                    R4 = case (al_at(R3, 2) < Nlm) of
                        true ->
                            xa_air_ra_rngl_leftovers(
                                xa_air_ra_lm_keys(Lm),
                                Ins,
                                Lm,
                                (Nxt =:= nil orelse Nxt =:= []),
                                al_at(R3, 0),
                                al_at(R3, 1)
                            );
                        false -> al_cons(al_at(R3, 0), al_at(R3, 1))
                    end,
                    xa_air_ra_rng_blks(Nxt, Blks, LiveIn, LiveOut, BlkSpans, al_car(R4), al_cdr(R4))
            end
    end.

%% Live ranges of a multi-block function (see the section comment): `(rng . segs)`, the range map of the runs crossing
%% a block boundary and the block-local segments `(vid lo . hi)` sorted by vid (ascending positions per vid).
xa_air_ra_rng_build(Rord, Blks, LiveIn, LiveOut, BlkSpans) ->
    B0 = al_car(Rord),
    R = xa_air_ra_rng_blks(
        Rord,
        Blks,
        LiveIn,
        LiveOut,
        BlkSpans,
        xa_air_ra_rng_open_vids(al_at(LiveOut, B0), al_wrap((al_cdr(maps:get(B0, BlkSpans, nil)) - 1)), #{}),
        nil
    ),
    al_cons(al_car(R), xa_air_ra_sort_car(al_cdr(R))).

%% Union of two ascending range lists, merging overlapping or adjacent (hi + 1 >= lo) ranges.
xa_air_ra_rng_union(A, B, Acc) ->
    case ((A =:= nil orelse A =:= []) andalso (B =:= nil orelse B =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            TakeA = ((B =:= nil orelse B =:= []) orelse
                ((is_list(A) andalso A =/= []) andalso (al_car(al_car(A)) =< al_car(al_car(B))))),
            R = case al_truthy(TakeA) of
                true -> al_car(A);
                false -> al_car(B)
            end,
            xa_air_ra_rng_union(
                case al_truthy(TakeA) of
                    true -> al_cdr(A);
                    false -> A
                end,
                case al_truthy(TakeA) of
                    true -> B;
                    false -> al_cdr(B)
                end,
                case ((is_list(Acc) andalso Acc =/= []) andalso (al_wrap((al_cdr(al_car(Acc)) + 1)) >= al_car(R))) of
                    true -> al_cons(al_cons(al_car(al_car(Acc)), xa_air_ra_max2(al_cdr(al_car(Acc)), al_cdr(R))), al_cdr(Acc));
                    false -> al_cons(R, Acc)
                end
            )
    end.

%% The leading local segments of `vid` in `segs` as an ascending range list (in reverse in `acc` until done).
xa_air_ra_lseg_take(Segs, Vid, Acc) ->
    case ((is_list(Segs) andalso Segs =/= []) andalso (al_car(al_car(Segs)) =:= Vid)) of
        true -> xa_air_ra_lseg_take(al_cdr(Segs), Vid, al_cons(al_cdr(al_car(Segs)), Acc));
        false -> lists:reverse(Acc)
    end.

%% Largest end of the ranges `rs`, at least `m`.
xa_air_ra_ranges_max_hi(Rs, M) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> M;
        false -> xa_air_ra_ranges_max_hi(al_cdr(Rs), xa_air_ra_max2(M, al_cdr(al_car(Rs))))
    end.

%% Ranges and last position `(rs . emax)` of a vreg from its range map entry `rent` (or nil) and its block-local
%% segments `locs` (an ascending range list, or nil).
xa_air_ra_rng_join(Rent, Locs) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> case (Rent =:= nil orelse Rent =:= []) of
            true -> nil;
            false -> al_cons(xa_air_ra_rng_final(Rent), al_at(Rent, 3))
        end;
        false -> case (Rent =:= nil orelse Rent =:= []) of
            true -> case al_null(al_cdr(Locs)) of
                true -> al_cons(Locs, al_cdr(al_car(Locs)));
                false ->
                    U = xa_air_ra_rng_union(Locs, nil, nil),
                    al_cons(U, xa_air_ra_ranges_max_hi(U, -1))
            end;
            false -> al_cons(xa_air_ra_rng_union(xa_air_ra_rng_final(Rent), Locs, nil), xa_air_ra_ranges_max_hi(Locs, al_at(Rent, 3)))
        end
    end.

%% Final ascending ranges of a range map entry (a still-open run closes at position 0).
xa_air_ra_rng_final(Ent) ->
    case al_truthy(al_at(Ent, 0)) of
        true -> xa_air_ra_rng_add(0, al_at(Ent, 1), al_at(Ent, 2));
        false -> al_at(Ent, 2)
    end.

%% True when some range of `rs` holds position `p` strictly inside it (the vreg is live across an instruction at `p`).
xa_air_ra_ranges_across_p(Rs, P) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Rs)) >= P) of
            true -> nil;
            false -> case (al_cdr(al_car(Rs)) > P) of
                true -> true;
                false -> xa_air_ra_ranges_across_p(al_cdr(Rs), P)
            end
        end
    end.

%% Initializes zero counts for both ends of every candidate copy in `ds` so `cc-count-list` uses one lookup per def.
xa_air_ra_cc_want(Ds, Cand, M) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> M;
        false ->
            xa_air_ra_cc_want(
                al_cdr(Ds),
                Cand,
                al_put(al_put(M, al_car(Ds), 0), maps:get(al_car(Ds), Cand, nil), 0)
            )
    end.

%% Definition counts of the tracked vregs (pre-seeded to 0 in `cnt`) among the defined vregs `dlist`.
xa_air_ra_cc_count_list(Dlist, Cnt) ->
    case (Dlist =:= nil orelse Dlist =:= []) of
        true -> Cnt;
        false ->
            V = al_car(Dlist),
            C = maps:get(V, Cnt, nil),
            xa_air_ra_cc_count_list(
                al_cdr(Dlist),
                case (C =:= nil orelse C =:= []) of
                    true -> Cnt;
                    false -> al_put(Cnt, V, al_wrap((C + 1)))
                end
            )
    end.

%% Definition count of tracked vreg `v` in `cnt`, a map or a dense i64-vec (-1 for an untracked id); nil if untracked.
xa_air_ra_cc_cnt(Cnt, V) ->
    case (is_tuple(Cnt) andalso element(1, Cnt) =:= al_vec) of
        true ->
            C = al_at(Cnt, V),
            case (C < 0) of
                true -> nil;
                false -> C
            end;
        false -> maps:get(V, Cnt, nil)
    end.

%% True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once.
xa_air_ra_cc_valid_p(D, Cand, Cnt) ->
    U = maps:get(D, Cand, nil),
    ((not (U =:= nil orelse U =:= [])) andalso
        (xa_air_ra_cc_cnt(Cnt, D) =:= 1) andalso
        (xa_air_ra_cc_cnt(Cnt, U) =:= 1)).

%% Class root of qualifying copy `v`: follows copy sources while they qualify, at most `k` hops (the checker's
%% xa-air-ra-chk-cc-follow bound); nil when the chain is longer, which leaves the copy a class of its own.
xa_air_ra_cc_follow(V, Cand, Cnt, K) ->
    case (not al_truthy(xa_air_ra_cc_valid_p(V, Cand, Cnt))) of
        true -> V;
        false -> case (K =< 0) of
            true -> nil;
            false -> xa_air_ra_cc_follow(maps:get(V, Cand, nil), Cand, Cnt, al_wrap((K - 1)))
        end
    end.

%% Prepends root events `(d . root)` for the qualifying copies among `ds` (copies whose root lies more than 64 hops away
%% get none).
xa_air_ra_cc_roots_loop(Ds, Cand, Cnt, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false -> case al_truthy(xa_air_ra_cc_valid_p(al_car(Ds), Cand, Cnt)) of
            true -> R = xa_air_ra_cc_follow(al_car(Ds), Cand, Cnt, 64),
            xa_air_ra_cc_roots_loop(
                al_cdr(Ds),
                Cand,
                Cnt,
                case (R =:= nil orelse R =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(al_car(Ds), R), Acc)
                end
            );
            false -> xa_air_ra_cc_roots_loop(al_cdr(Ds), Cand, Cnt, Acc)
        end
    end.

%% True when every candidate copy def of `ds` and its source (`cand`) is a fixnum vreg id in `0..n-1`, so the
%% definition counts fit a dense vector.
xa_air_ra_ccd_ok_p(Ds, Cand, N) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false ->
            D = al_car(Ds),
            U = maps:get(al_car(Ds), Cand, nil),
            case (is_number(D) andalso
                (D >= 0) andalso
                (D < N) andalso
                is_number(U) andalso
                (U >= 0) andalso
                (U < N)) of
                true -> xa_air_ra_ccd_ok_p(al_cdr(Ds), Cand, N);
                false -> nil
            end
    end.

%% Dense xa-air-ra-cc-want: seeds the counts of both ends of every candidate copy of `ds` to 0 (untracked ids hold -1).
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_ra_ccd_want(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_ccd_want(Ds, Cand, Cnt) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Cnt;
        false ->
            xa_air_ra_ccd_want(
                al_cdr(Ds),
                Cand,
                i64_vec_set(i64_vec_set(Cnt, al_car(Ds), 0), maps:get(al_car(Ds), Cand, nil), 0)
            )
    end.

%% Dense xa-air-ra-cc-count-list: counts the definitions in `dlist` of the tracked vreg ids below `n`, in place.
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_ra_ccd_count(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_ccd_count(Dlist, N, Cnt) ->
    case (Dlist =:= nil orelse Dlist =:= []) of
        true -> Cnt;
        false ->
            V = al_car(Dlist),
            case (is_number(V) andalso (V >= 0) andalso (V < N) andalso (al_at(Cnt, V) >= 0)) of
                true -> xa_air_ra_ccd_count(al_cdr(Dlist), N, i64_vec_set(Cnt, V, al_wrap((al_at(Cnt, V) + 1))));
                false -> xa_air_ra_ccd_count(al_cdr(Dlist), N, Cnt)
            end
    end.

%% Materializes only the single-definition copy links. Subsequent walks need no map lookups or count checks.
% local
% !unique: Links: !i64-vec, -> !i64-vec
% -spec xa_air_ra_ccd_links(any(), any(), list(integer()), list(integer())) -> list(integer()).
xa_air_ra_ccd_links(Ds, Cand, Cnt, Links) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Links;
        false ->
            D = al_car(Ds),
            U = maps:get(D, Cand, nil),
            xa_air_ra_ccd_links(
                al_cdr(Ds),
                Cand,
                Cnt,
                case ((al_at(Cnt, D) =:= 1) andalso (al_at(Cnt, U) =:= 1)) of
                    true -> i64_vec_set(Links, D, U);
                    false -> Links
                end
            )
    end.

%% Same 64-hop cutoff as the checker, including cycles and exactly-64-hop paths to a terminal root.
% local
% -spec xa_air_ra_ccd_follow(integer(), list(integer()), integer()) -> integer().
xa_air_ra_ccd_follow(V, Links, K) ->
    U = al_at(Links, V),
    case (U < 0) of
        true -> V;
        false -> case (K =< 0) of
            true -> -1;
            false -> xa_air_ra_ccd_follow(U, Links, al_wrap((K - 1)))
        end
    end.

%% Looks up qualifying copy roots in the dense link table; emits events in the same order as the sparse walk.
% local
% -spec xa_air_ra_ccd_roots(any(), list(integer()), any()) -> any().
xa_air_ra_ccd_roots(Ds, Links, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false ->
            D = al_car(Ds),
            U = al_at(Links, D),
            R = case (U < 0) of
                true -> -1;
                false -> xa_air_ra_ccd_follow(U, Links, 63)
            end,
            xa_air_ra_ccd_roots(
                al_cdr(Ds),
                Links,
                case (R < 0) of
                    true -> Acc;
                    false -> al_cons(al_cons(D, R), Acc)
                end
            )
    end.

%% Copy-class roots as vid-sorted `(vid . root)` events from the candidate copies `cand` (`d -> u`: a copy op with one
%% def and one use, collected by the interval walk with their defs in `cand-l`). Use dense tables only for in-range IDs
%% and sufficiently many candidates to amortize initialization; preserve the sparse walk for all other cases.
xa_air_ra_cc_roots(Cand, CandL, Dlist, N) ->
    case (CandL =:= nil orelse CandL =:= []) of
        true -> nil;
        false ->
            xa_air_ra_sort_car(
                case ((N =< 4000) andalso al_truthy(xa_air_ra_ccd_ok_p(CandL, Cand, N))) of
                    true ->
                        Cnt = xa_air_ra_ccd_count(Dlist, N, xa_air_ra_ccd_want(CandL, Cand, al_vec(lists:duplicate(N, -1)))),
                        case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(CandL))))) of
                            true ->
                                xa_air_ra_ccd_roots(
                                    CandL,
                                    xa_air_ra_ccd_links(CandL, Cand, Cnt, al_vec(lists:duplicate(N, -1))),
                                    nil
                                );
                            false -> xa_air_ra_cc_roots_loop(CandL, Cand, Cnt, nil)
                        end;
                    false ->
                        xa_air_ra_cc_roots_loop(
                            CandL,
                            Cand,
                            xa_air_ra_cc_count_list(Dlist, xa_air_ra_cc_want(CandL, Cand, #{})),
                            nil
                        )
                end
            )
    end.

%% Next sparse-table level from `v`: `w[i] = v[i] | v[i + half]` for i in [0, n - half).
xa_air_ra_st_level(V, Half, I, N, Acc) ->
    case (al_wrap((I + Half)) >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_st_level(
                V,
                Half,
                al_wrap((I + 1)),
                N,
                al_cons((al_at(V, I) bor al_at(V, al_wrap((I + Half)))), Acc)
            )
    end.

%% Remaining levels from `prev` (level j-1, `half` = 2^(j-1)) while the next one is non-empty.
xa_air_ra_st_build_loop(Prev, Half, Acc) ->
    case (Half >= al_len(Prev)) of
        true -> lists:reverse(Acc);
        false ->
            W = xa_air_ra_st_level(Prev, Half, 0, al_len(Prev), nil),
            xa_air_ra_st_build_loop(W, al_wrap((Half * 2)), al_cons(W, Acc))
    end.

%% Range-OR sparse table of fixnum vector `v`: a vector of levels, level j holding the OR of each window of 2^j elements.
xa_air_ra_st_build(V) ->
    xa_air_list_to_vec(xa_air_ra_st_build_loop(V, 1, [V])).

%% floor(log2 n) for n >= 1.
xa_air_ra_ilog2(N, Acc) ->
    case (N =< 1) of
        true -> Acc;
        false -> xa_air_ra_ilog2((N bsr 1), al_wrap((Acc + 1)))
    end.

%% OR of the table's base elements [lo, hi) (lo < hi) from two overlapping power-of-two windows,
%% fast-pathing lengths 1 and 2 without computing ilog2.
xa_air_ra_st_query(St, Lo, Hi) ->
    D = al_wrap((Hi - Lo)),
    case (D =:= 1) of
        true -> al_at(al_at(St, 0), Lo);
        false -> case (D =:= 2) of
            true -> Lv0 = al_at(St, 0),
            (al_at(Lv0, Lo) bor al_at(Lv0, al_wrap((Lo + 1))));
            false -> J = xa_air_ra_ilog2(D, 0),
            Lv = al_at(St, J),
            (al_at(Lv, Lo) bor al_at(Lv, al_wrap((Hi - al_wrap((1 bsl (J band 63)))))))
        end
    end.

%% Packs kind bits (low 4 bits) and clobber register mask (bits 4..) per interesting position into one 61-bit fixnum.
xa_air_ra_xq_packed_vals(Ipv, Kv, K, N, CspV, PosMask, Caller, Acc) ->
    case (K >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            P = al_at(Ipv, K),
            M0 = case al_truthy(xa_air_ra_vec_has_p(CspV, P)) of
                true -> Caller;
                false -> 0
            end,
            Pm = case (PosMask =:= nil orelse PosMask =:= []) of
                true -> nil;
                false -> maps:get(P, PosMask, nil)
            end,
            Mk = case (Pm =:= nil orelse Pm =:= []) of
                true -> M0;
                false -> (M0 bor Pm)
            end,
            xa_air_ra_xq_packed_vals(
                Ipv,
                Kv,
                al_wrap((K + 1)),
                N,
                CspV,
                PosMask,
                Caller,
                al_cons((al_wrap((Mk bsl 4)) bor al_at(Kv, K)), Acc)
            )
    end.

%% Clobber masks of the interesting positions `ipv[k..n)`: every caller-saved register at a call or default safepoint
%% (`csp-v`), plus the registers explicitly clobbered there (`pos-mask`, nil when none).
xa_air_ra_xq_pos_masks(Ipv, K, N, CspV, PosMask, Caller, Acc) ->
    case (K >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            P = al_at(Ipv, K),
            M0 = case al_truthy(xa_air_ra_vec_has_p(CspV, P)) of
                true -> Caller;
                false -> 0
            end,
            Pm = case (PosMask =:= nil orelse PosMask =:= []) of
                true -> nil;
                false -> maps:get(P, PosMask, nil)
            end,
            xa_air_ra_xq_pos_masks(
                Ipv,
                al_wrap((K + 1)),
                N,
                CspV,
                PosMask,
                Caller,
                al_cons(case (Pm =:= nil orelse Pm =:= []) of
                    true -> M0;
                    false -> (M0 bor Pm)
                end, Acc)
            )
    end.

%% Fills the next-position table in place for positions `p..maxp`: `nv[p]` is the index of the first interesting
%% position of `ipv` above `p`.
% local
% !unique: Nv: !i64-vec, -> !i64-vec
% -spec xa_air_ra_xq_next_fill(list(integer()), any(), any(), any(), any(), any()) -> list(integer()).
xa_air_ra_xq_next_fill(Nv, Ipv, N, K, P, Maxp) ->
    case (P > Maxp) of
        true -> Nv;
        false -> case ((K < N) andalso (al_at(Ipv, K) =< P)) of
            true -> xa_air_ra_xq_next_fill(Nv, Ipv, N, al_wrap((K + 1)), P, Maxp);
            false -> xa_air_ra_xq_next_fill(i64_vec_set(Nv, P, K), Ipv, N, K, al_wrap((P + 1)), Maxp)
        end
    end.

%% Compact crossing context `(vec ipv n table-a table-b nil next-v)`, `next-v` an i64-vec: when the target has <= 56
%% numbered registers (both x86-64 and AArch64), packs `(mask << 4) | kind` into one sparse table (`table-b = nil`) to
%% halve build/query work.
xa_air_ra_xq_context(Xpc, ClobMap, Target, Maxp) ->
    Ipv = al_at(Xpc, 0),
    Kv = al_at(Xpc, 1),
    N = al_len(Ipv),
    ExpM = al_at(ClobMap, 2),
    PosMask = case (al_len(ExpM) =:= 0) of
        true -> nil;
        false -> xa_air_ra_lx_pos_masks(maps:keys(ExpM), ExpM, xa_air_ra_tgt_reg_idx_map(Target), #{})
    end,
    CspV = al_at(ClobMap, 1),
    Caller = xa_air_ra_tgt_caller_mask(Target),
    NextV = xa_air_ra_xq_next_fill(
        al_vec(lists:duplicate(case (Maxp < 0) of
            true -> 0;
            false -> al_wrap((Maxp + 1))
        end, 0)),
        Ipv,
        N,
        0,
        0,
        Maxp
    ),
    case (al_len(xa_air_ra_tgt_reg_names(Target)) =< 56) of
        true ->
            al_vec([
                Ipv,
                N,
                xa_air_ra_st_build(xa_air_ra_xq_packed_vals(Ipv, Kv, 0, N, CspV, PosMask, Caller, nil)),
                nil,
                nil,
                NextV
            ]);
        false ->
            al_vec([
                Ipv,
                N,
                xa_air_ra_st_build(Kv),
                xa_air_ra_st_build(xa_air_ra_xq_pos_masks(Ipv, 0, N, CspV, PosMask, Caller, nil)),
                nil,
                NextV
            ])
    end.

%% Queries the packed `(mask << 4) | kind` sparse table over ascending live ranges, accumulating OR in `acc`.
xa_air_ra_xq_ranges_packed(Rs, Nv, Pt, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true ->
            case (Acc =:= 0) of
                true -> nil;
                false -> al_cons((Acc band 15), (Acc bsr 4))
            end;
        false ->
            R0 = al_car(Rs),
            Lo = al_car(R0),
            Hi = al_cdr(R0),
            case (al_wrap((Hi - Lo)) < 2) of
                true -> xa_air_ra_xq_ranges_packed(al_cdr(Rs), Nv, Pt, Acc);
                false ->
                    K0 = al_at(Nv, Lo),
                    K1 = al_at(Nv, al_wrap((Hi - 1))),
                    xa_air_ra_xq_ranges_packed(
                        al_cdr(Rs),
                        Nv,
                        Pt,
                        case (K0 < K1) of
                            true -> (Acc bor xa_air_ra_st_query(Pt, K0, K1));
                            false -> Acc
                        end
                    )
            end
    end.

%% Queries the kinds and clobber mask strictly inside the live ranges; returns `(bits . mask)` or nil.
%% When `mt` is nil, `kt` is a single packed `(mask << 4) | kind` sparse table.
xa_air_ra_xq_ranges(Rs, Nv, Kt, Mt, Bits, Mask) ->
    case (Mt =:= nil orelse Mt =:= []) of
        true -> case ((is_list(Rs) andalso Rs =/= []) andalso al_null(al_cdr(Rs))) of
            true ->
                R0 = al_car(Rs),
                Lo = al_car(R0),
                Hi = al_cdr(R0),
                case (al_wrap((Hi - Lo)) < 2) of
                    true -> nil;
                    false ->
                        K0 = al_at(Nv, Lo),
                        K1 = al_at(Nv, al_wrap((Hi - 1))),
                        case (K0 < K1) of
                            true ->
                                Pv = xa_air_ra_st_query(Kt, K0, K1),
                                case (Pv =:= 0) of
                                    true -> nil;
                                    false -> al_cons((Pv band 15), (Pv bsr 4))
                                end;
                            false -> nil
                        end
                end;
            false -> xa_air_ra_xq_ranges_packed(Rs, Nv, Kt, 0)
        end;
        false -> case (Rs =:= nil orelse Rs =:= []) of
            true -> case (Bits =:= 0) of
                true -> nil;
                false -> al_cons(Bits, Mask)
            end;
            false -> Lo_1 = al_car(al_car(Rs)),
            Hi_1 = al_cdr(al_car(Rs)),
            case (al_wrap((Hi_1 - Lo_1)) < 2) of
                true -> xa_air_ra_xq_ranges(al_cdr(Rs), Nv, Kt, Mt, Bits, Mask);
                false ->
                    K0_1 = al_at(Nv, Lo_1),
                    K1_1 = al_at(Nv, al_wrap((Hi_1 - 1))),
                    case (K0_1 < K1_1) of
                        true ->
                            xa_air_ra_xq_ranges(
                                al_cdr(Rs),
                                Nv,
                                Kt,
                                Mt,
                                (Bits bor xa_air_ra_st_query(Kt, K0_1, K1_1)),
                                (Mask bor xa_air_ra_st_query(Mt, K0_1, K1_1))
                            );
                        false -> xa_air_ra_xq_ranges(al_cdr(Rs), Nv, Kt, Mt, Bits, Mask)
                    end
            end
        end
    end.

%% Cold-safepoint positions of the sorted vector `cv` strictly inside the ascending ranges `rs`, ascending.
xa_air_ra_xq_csps(Rs, Cv, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_xq_csps(
                al_cdr(Rs),
                Cv,
                xa_air_ra_xq_csps_scan(
                    Cv,
                    xa_air_ra_vec_first_gt(Cv, al_car(al_car(Rs)), 0, al_len(Cv)),
                    al_cdr(al_car(Rs)),
                    Acc
                )
            )
    end.

%% Prepends the positions `cv[k..]` below `hi`.
xa_air_ra_xq_csps_scan(Cv, K, Hi, Acc) ->
    case ((K >= al_len(Cv)) orelse (al_at(Cv, K) >= Hi)) of
        true -> Acc;
        false -> xa_air_ra_xq_csps_scan(Cv, al_wrap((K + 1)), Hi, al_cons(al_at(Cv, K), Acc))
    end.

%% True when the interval is live across some call, safepoint or clobbering instruction (compact, list or span form).
xa_air_ra_iv_crosses_any_p(Iv) ->
    (not al_null(xa_air_ra_iv_xp(Iv))).

%% Folds vid-sorted hint events into a map `vid -> hint` (`kind`: 'first, 'tied, 'uniq or 'segs; the fallback for vregs
%% whose ids are not their indices).
xa_air_ra_ev_to_map(Evs, Kind, M) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> M;
        false ->
            Vid = al_car(al_car(Evs)),
            V = case (Kind =:= tied) of
                true -> xa_air_ra_ev_tied(Evs, Vid, nil);
                false -> case (Kind =:= uniq) of
                    true -> xa_air_ra_ev_uniq(Evs, Vid, nil);
                    false -> case (Kind =:= segs) of
                        true -> xa_air_ra_lseg_take(Evs, Vid, nil);
                        false -> xa_air_ra_ev_first(Evs, Vid)
                    end
                end
            end,
            xa_air_ra_ev_to_map(
                xa_air_ra_ev_drop_eq(Evs, Vid),
                Kind,
                case (V =:= nil orelse V =:= []) of
                    true -> M;
                    false -> al_put(M, Vid, V)
                end
            )
    end.

%% Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions
%% (compact form with a clobber mask when `xq-mode` is set: `xq` the compact context, or nil without interesting
%% positions; such records also carry the secondary tie in slot 17). The fixed/tied/edge-copy/copy-root/secondary-tie
%% hints `fe te ie oe ce t2e` and the local range segments `le` are vid-sorted event lists zipped in vreg order while
%% `zip-p` (returning 'restart at the first vreg whose id is not its index), else maps of the folded hints.
% local
% -spec xa_air_ra_iv_build_list_loop(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_ra_iv_build_list_loop(Vregs, I, N, Spans, ArenaM, MustSpillM, Xpc, Rng, HasArena, HasMs, XqMode, Xq, ZipP, Fe, Te, Ie, Oe, Ce, Le, T2e, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Vr = al_at(Vregs, I),
            Vid = al_at(Vr, 0),
            Rep = al_at(Vr, 2),
            Rent = case (Rng =:= nil orelse Rng =:= []) of
                true -> nil;
                false -> maps:get(Vid, Rng, nil)
            end,
            LP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Le) andalso Le =/= []) andalso (al_car(al_car(Le)) =:= Vid));
                false -> nil
            end,
            Locs = case al_truthy(LP) of
                true -> xa_air_ra_lseg_take(Le, Vid, nil);
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Le, nil)
                end
            end,
            Rj = case (Rng =:= nil orelse Rng =:= []) of
                true -> nil;
                false -> xa_air_ra_rng_join(Rent, Locs)
            end,
            Rr = case (Rj =:= nil orelse Rj =:= []) of
                true -> nil;
                false -> al_car(Rj)
            end,
            Sph = case (Rng =:= nil orelse Rng =:= []) of
                true -> maps:get(Vid, Spans, nil);
                false -> nil
            end,
            S = case (is_list(Rr) andalso Rr =/= []) of
                true -> al_car(al_car(Rr));
                false -> case (Sph =:= nil orelse Sph =:= []) of
                    true -> -1;
                    false -> al_car(Sph)
                end
            end,
            E = case (is_list(Rr) andalso Rr =/= []) of
                true -> al_cdr(Rj);
                false -> case (Sph =:= nil orelse Sph =:= []) of
                    true -> -1;
                    false -> al_cdr(Sph)
                end
            end,
            Rs = case (is_list(Rr) andalso Rr =/= []) of
                true -> Rr;
                false -> case (S < 0) of
                    true -> nil;
                    false -> [al_cons(S, E)]
                end
            end,
            Xr = case al_truthy(XqMode) of
                true -> case ((Xq =:= nil orelse Xq =:= []) orelse (S < 0)) of
                    true -> nil;
                    false -> xa_air_ra_xq_ranges(Rs, al_at(Xq, 5), al_at(Xq, 2), al_at(Xq, 3), 0, 0)
                end;
                false -> case ((Xpc =:= nil orelse Xpc =:= []) orelse (S < 0)) of
                    true -> [0];
                    false -> Ipv = al_at(Xpc, 0),
                    xa_air_ra_xp_ranges(Rs, Ipv, al_at(Xpc, 1), al_len(Ipv), 0, nil)
                end
            end,
            Kbits = case (Xr =:= nil orelse Xr =:= []) of
                true -> 0;
                false -> al_car(Xr)
            end,
            CrossSp = (not ((Kbits band 1) =:= 0)),
            CrossCall = ((not ((Kbits band 2) =:= 0)) orelse
                ((not ((Kbits band 4) =:= 0)) andalso (xa_air_ra_rep_kind(Rep) =:= simd))),
            Xp = case al_truthy(XqMode) of
                true ->
                    case (Xr =:= nil orelse Xr =:= []) of
                        true -> nil;
                        false -> case ((Kbits band 4) =:= 0) of
                            true -> crossed;
                            false -> csp
                        end
                    end;
                false -> al_cdr(Xr)
            end,
            FP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Fe) andalso Fe =/= []) andalso (al_car(al_car(Fe)) =:= Vid));
                false -> nil
            end,
            TP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Te) andalso Te =/= []) andalso (al_car(al_car(Te)) =:= Vid));
                false -> nil
            end,
            IP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Ie) andalso Ie =/= []) andalso (al_car(al_car(Ie)) =:= Vid));
                false -> nil
            end,
            OP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Oe) andalso Oe =/= []) andalso (al_car(al_car(Oe)) =:= Vid));
                false -> nil
            end,
            CP = case al_truthy(ZipP) of
                true ->
                    ((is_list(Ce) andalso Ce =/= []) andalso (al_car(al_car(Ce)) =:= Vid));
                false -> nil
            end,
            Fh = case al_truthy(FP) of
                true -> al_cdr(al_car(Fe));
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Fe, nil)
                end
            end,
            Th = case al_truthy(TP) of
                true -> xa_air_ra_ev_tied(Te, Vid, nil);
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Te, nil)
                end
            end,
            Ah = case al_truthy(HasArena) of
                true -> maps:get(Vid, ArenaM, nil);
                false -> nil
            end,
            Msh = case al_truthy(HasMs) of
                true -> maps:is_key(Vid, MustSpillM);
                false -> nil
            end,
            Ein = case al_truthy(IP) of
                true -> xa_air_ra_ev_uniq(Ie, Vid, nil);
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Ie, nil)
                end
            end,
            Eout = case al_truthy(OP) of
                true -> xa_air_ra_ev_uniq(Oe, Vid, nil);
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Oe, nil)
                end
            end,
            Cr = case al_truthy(CP) of
                true -> al_cdr(al_car(Ce));
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, Ce, nil)
                end
            end,
            T2P = case al_truthy(ZipP) of
                true ->
                    ((is_list(T2e) andalso T2e =/= []) andalso (al_car(al_car(T2e)) =:= Vid));
                false -> nil
            end,
            T2 = case al_truthy(T2P) of
                true -> al_cdr(al_car(T2e));
                false -> case al_truthy(ZipP) of
                    true -> nil;
                    false -> maps:get(Vid, T2e, nil)
                end
            end,
            case (al_truthy(ZipP) andalso (not (Vid =:= I))) of
                true -> restart;
                false ->
                    xa_air_ra_iv_build_list_loop(
                        Vregs,
                        al_wrap((I + 1)),
                        N,
                        Spans,
                        ArenaM,
                        MustSpillM,
                        Xpc,
                        Rng,
                        HasArena,
                        HasMs,
                        XqMode,
                        Xq,
                        ZipP,
                        case al_truthy(FP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Fe), Vid);
                            false -> Fe
                        end,
                        case al_truthy(TP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Te), Vid);
                            false -> Te
                        end,
                        case al_truthy(IP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Ie), Vid);
                            false -> Ie
                        end,
                        case al_truthy(OP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Oe), Vid);
                            false -> Oe
                        end,
                        case al_truthy(CP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Ce), Vid);
                            false -> Ce
                        end,
                        case al_truthy(LP) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(Le), Vid);
                            false -> Le
                        end,
                        case al_truthy(T2P) of
                            true -> xa_air_ra_ev_drop_eq(al_cdr(T2e), Vid);
                            false -> T2e
                        end,
                        al_cons(case al_truthy(XqMode) of
                            true ->
                                al_vec([
                                    Vid,
                                    Rep,
                                    S,
                                    E,
                                    CrossSp,
                                    CrossCall,
                                    Fh,
                                    Th,
                                    Ah,
                                    Msh,
                                    nil,
                                    Xp,
                                    Ein,
                                    Eout,
                                    Rs,
                                    Cr,
                                    case (Xr =:= nil orelse Xr =:= []) of
                                        true -> 0;
                                        false -> al_cdr(Xr)
                                    end,
                                    T2
                                ]);
                            false -> al_vec([Vid, Rep, S, E, CrossSp, CrossCall, Fh, Th, Ah, Msh, nil, Xp, Ein, Eout, Rs, Cr])
                        end, Acc)
                    )
            end
    end.

%% Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
xa_air_ra_build_intervals_core(Mfn, Order, LiveIn, LiveOut, SingleBlkP) ->
    xa_air_ra_build_intervals_tgt(Mfn, Order, LiveIn, LiveOut, SingleBlkP, nil).

%% xa-air-ra-build-intervals-core for the allocator of `target` (nil: the checker's explicit records): the records get
%% the compact crossing form with clobber masks and the bundle carries the clobber structure (slot 12).
%% When `has-arena-p` is nil, skips the whole-function arena-CFG scan.
xa_air_ra_build_intervals_tgt_opt(Mfn, Order, LiveIn, LiveOut, SingleBlkP, Target, HasArenaP) ->
    Vregs = al_at(Mfn, 2),
    Blks = al_at(Mfn, 3),
    Acfg = case (not al_truthy(HasArenaP)) of
        true -> al_cons(#{}, #{});
        false -> case al_truthy(SingleBlkP) of
            true -> Minsts0 = al_at(al_at(Blks, 0), 4),
            al_cons(al_cdr(xa_air_ra_assign_arena_ids_insts(Minsts0, 0, al_len(Minsts0), 0, 1, #{})), #{});
            false -> xa_air_ra_compute_arena_cfg(Blks, Order)
        end
    end,
    IdMap = al_car(Acfg),
    ArenaIn = al_cdr(Acfg),
    MustSpillM = case (al_truthy(SingleBlkP) orelse al_null(al_at(Mfn, 5))) of
        true -> #{};
        false -> xa_air_ra_compute_must_spill_loop(Blks, Order, LiveIn, #{})
    end,
    X64P = ((not (Target =:= nil orelse Target =:= [])) andalso (xa_air_ra_tgt_name(Target) =:= "x86-64")),
    Wres = xa_air_ra_iv_walk_blks(
        Order,
        Blks,
        LiveIn,
        LiveOut,
        IdMap,
        ArenaIn,
        0,
        SingleBlkP,
        #{},
        nil,
        nil,
        #{},
        #{},
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        #{},
        nil,
        nil,
        nil,
        nil,
        X64P,
        nil
    ),
    ArenaM = al_at(Wres, 3),
    FrList = al_at(Wres, 4),
    SpList = al_at(Wres, 5),
    CallList = al_at(Wres, 6),
    ClobList = al_at(Wres, 7),
    AeList = al_at(Wres, 8),
    FclobList = al_at(Wres, 9),
    BlkSpans = al_at(Wres, 10),
    Rngs = case al_truthy(SingleBlkP) of
        true -> nil;
        false -> xa_air_ra_rng_build(lists:reverse(Order), Blks, LiveIn, LiveOut, BlkSpans)
    end,
    Rng = case al_truthy(SingleBlkP) of
        true -> nil;
        false -> al_car(Rngs)
    end,
    Segs = case al_truthy(SingleBlkP) of
        true -> nil;
        false -> al_cdr(Rngs)
    end,
    Spans1 = case al_truthy(SingleBlkP) of
        true -> xa_air_ra_iv_rev_blks(lists:reverse(Order), Blks, LiveIn, LiveOut, BlkSpans, al_at(Wres, 0), #{});
        false -> nil
    end,
    CspList = al_at(Wres, 12),
    Xpc = xa_air_ra_xp_context(SpList, CallList, ClobList, CspList),
    ClobMap = case (Target =:= nil orelse Target =:= []) of
        true -> nil;
        false -> xa_air_ra_build_clob_map(Target, SpList, CallList, ClobList)
    end,
    Xq = case ((Target =:= nil orelse Target =:= []) orelse (Xpc =:= nil orelse Xpc =:= [])) of
        true -> nil;
        false -> xa_air_ra_xq_context(Xpc, ClobMap, Target, al_at(Wres, 16))
    end,
    Ecp = case al_truthy(SingleBlkP) of
        true -> [nil];
        false -> xa_air_ra_ec_partner_maps(Order, Blks, nil, nil)
    end,
    FixedEv = xa_air_ra_sort_car(lists:reverse(al_at(Wres, 1))),
    TiedEv = xa_air_ra_sort_car(lists:reverse(al_at(Wres, 2))),
    Tied2Ev = xa_air_ra_sort_car(lists:reverse(al_at(Wres, 17))),
    Croots = xa_air_ra_cc_roots(al_at(Wres, 11), al_at(Wres, 15), al_at(Wres, 14), al_len(Vregs)),
    Nv = al_len(Vregs),
    HasArena = (al_len(ArenaM) > 0),
    HasMs = (al_len(MustSpillM) > 0),
    Ivs0 = xa_air_ra_iv_build_list_loop(
        Vregs,
        0,
        Nv,
        Spans1,
        ArenaM,
        MustSpillM,
        Xpc,
        Rng,
        HasArena,
        HasMs,
        (not (Target =:= nil orelse Target =:= [])),
        Xq,
        true,
        FixedEv,
        TiedEv,
        al_car(Ecp),
        al_cdr(Ecp),
        Croots,
        Segs,
        Tied2Ev,
        nil
    ),
    Ivs = case (Ivs0 =:= restart) of
        true ->
            xa_air_ra_iv_build_list_loop(
                Vregs,
                0,
                Nv,
                Spans1,
                ArenaM,
                MustSpillM,
                Xpc,
                Rng,
                HasArena,
                HasMs,
                (not (Target =:= nil orelse Target =:= [])),
                Xq,
                nil,
                xa_air_ra_ev_to_map(FixedEv, first, #{}),
                xa_air_ra_ev_to_map(TiedEv, tied, #{}),
                xa_air_ra_ev_to_map(al_car(Ecp), uniq, #{}),
                xa_air_ra_ev_to_map(al_cdr(Ecp), uniq, #{}),
                xa_air_ra_ev_to_map(Croots, first, #{}),
                xa_air_ra_ev_to_map(Segs, segs, #{}),
                xa_air_ra_ev_to_map(Tied2Ev, first, #{}),
                nil
            );
        false -> Ivs0
    end,
    al_vec([
        'ra-ivinfo',
        Ivs,
        FrList,
        SpList,
        CallList,
        ClobList,
        AeList,
        BlkSpans,
        MustSpillM,
        FclobList,
        CspList,
        al_at(Wres, 13),
        ClobMap
    ]).

%% Compatibility wrapper for `xa-air-ra-build-intervals-tgt-opt` with arena scanning enabled.
xa_air_ra_build_intervals_tgt(Mfn, Order, LiveIn, LiveOut, SingleBlkP, Target) ->
    xa_air_ra_build_intervals_tgt_opt(Mfn, Order, LiveIn, LiveOut, SingleBlkP, Target, true).

%% Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`.
xa_air_ra_build_intervals(Mfn, Order, LiveIn, LiveOut) ->
    xa_air_ra_build_intervals_core(Mfn, Order, LiveIn, LiveOut, nil).

%% Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`).
xa_air_ra_parcopy_slot_p(Loc) ->
    ((is_list(Loc) andalso Loc =/= []) andalso
        ((al_car(Loc) =:= 'gc-slot') orelse
            (al_car(Loc) =:= 'raw-slot') orelse
            (al_car(Loc) =:= 'simd-slot') orelse
            (al_car(Loc) =:= 'scratch-slot'))).

%% Prefix-matching helper used to classify FP and SIMD register names (non-allocating).
xa_air_ra_parcopy_starts_with_p(S, Pfx) ->
    string_eq_at(S, 0, Pfx).

%% Checks whether an ASCII code point is a decimal digit `'0'..'9'`.
xa_air_ra_parcopy_digit_p(Cc) ->
    ((Cc >= 48) andalso (Cc =< 57)).

%% Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64).
xa_air_ra_parcopy_fp_reg_p(Loc) ->
    case is_list(Loc) of
        true ->
            case xa_air_ra_parcopy_starts_with_p(Loc, "xmm") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_len(Loc) >= 2) of
                        true ->
                            case (al_at(Loc, 0) =:= 100) of
                                true ->
                                    xa_air_ra_parcopy_digit_p(al_at(Loc, 1));
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs).
xa_air_ra_parcopy_simd_loc_p(Loc) ->
    case (is_list(Loc) andalso Loc =/= []) of
        true -> ((al_car(Loc) =:= 'simd-slot') orelse
            ((al_car(Loc) =:= 'raw-slot') andalso
                al_pairp(al_cdr(al_cdr(Loc))) andalso
                (al_nth(2, Loc) =:= simd)));
        false -> case is_list(Loc) of
            true -> case xa_air_ra_parcopy_starts_with_p(Loc, "ymm") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_ra_parcopy_starts_with_p(Loc, "zmm") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (al_len(Loc) >= 2) of
                                true ->
                                    case ((al_at(Loc, 0) =:= 113) orelse (al_at(Loc, 0) =:= 118)) of
                                        true ->
                                            xa_air_ra_parcopy_digit_p(al_at(Loc, 1));
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end;
            false -> nil
        end
    end.

%% True when the list `xs` has at most `k` elements; walks at most k+1 cells.
xa_air_ra_len_le_p(Xs, K) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (K =< 0) of
            true -> nil;
            false -> xa_air_ra_len_le_p(al_cdr(Xs), al_wrap((K - 1)))
        end
    end.

%% xa-air-ra-parcopy-validate for a short copy list: the destinations seen so far live in a list compared with `equal`,
%% as the map keys compare, so the verdict and its order are unchanged without hashing every location.
xa_air_ra_parcopy_validate_l(Copies, TmpReg, Seen) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> nil;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            case ((D =:= TmpReg) orelse (S =:= TmpReg)) of
                true -> [err, ("parcopy tmp-reg conflict: " ++ format_sexp(TmpReg))];
                false -> case al_truthy(xa_air_ra_in_list_p(D, Seen)) of
                    true -> [err, ("parcopy duplicate destination: " ++ format_sexp(D))];
                    false -> xa_air_ra_parcopy_validate_l(al_cdr(Copies), TmpReg, al_cons(D, Seen))
                end
            end
    end.

%% Rejects parallel copies that touch the reserved cycle-break temp register or assign the same destination twice.
xa_air_ra_parcopy_validate(Copies, TmpReg, Dsts) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> nil;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            case ((D =:= TmpReg) orelse (S =:= TmpReg)) of
                true -> [err, ("parcopy tmp-reg conflict: " ++ format_sexp(TmpReg))];
                false -> case maps:is_key(D, Dsts) of
                    true -> [err, ("parcopy duplicate destination: " ++ format_sexp(D))];
                    false -> xa_air_ra_parcopy_validate(al_cdr(Copies), TmpReg, al_put(Dsts, D, true))
                end
            end
    end.

%% Drops trivial `dst == src` identity moves before parallel-copy scheduling.
xa_air_ra_parcopy_filter_self(Copies, Acc) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            case (D =:= S) of
                true -> xa_air_ra_parcopy_filter_self(al_cdr(Copies), Acc);
                false -> xa_air_ra_parcopy_filter_self(al_cdr(Copies), al_cons(P, Acc))
            end
    end.

%% Classifies any location belonging to the unified FP/SIMD register-and-slot partition: SIMD slots and the register
%% names `xmm*`/`ymm*`/`zmm*` and `d`/`q`/`v` followed by a digit (`simd-loc-p` or `fp-reg-p`, dispatched on the
%% first character so general-purpose register names cost one test).
xa_air_ra_parcopy_fp_simd_p(Loc) ->
    case (is_list(Loc) andalso Loc =/= []) of
        true -> xa_air_ra_parcopy_simd_loc_p(Loc);
        false -> case is_list(Loc) of
            true -> N = al_len(Loc),
            case (N =:= 0) of
                true -> nil;
                false ->
                    C0 = al_at(Loc, 0),
                    case (C0 =:= 120) of
                        true -> xa_air_ra_parcopy_starts_with_p(Loc, "xmm");
                        false -> case (C0 =:= 121) of
                            true -> xa_air_ra_parcopy_starts_with_p(Loc, "ymm");
                            false -> case (C0 =:= 122) of
                                true -> xa_air_ra_parcopy_starts_with_p(Loc, "zmm");
                                false -> case ((C0 =:= 113) orelse (C0 =:= 118) orelse (C0 =:= 100)) of
                                    true -> case (N >= 2) of true -> xa_air_ra_parcopy_digit_p(al_at(Loc, 1)); false -> nil end;
                                    false -> nil
                                end
                            end
                        end
                    end
            end;
            false -> nil
        end
    end.

%% Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries.
xa_air_ra_parcopy_has_simd_p(Copies) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> nil;
        false -> case (al_truthy(xa_air_ra_parcopy_simd_loc_p(al_car(al_car(Copies)))) orelse
            al_truthy(xa_air_ra_parcopy_simd_loc_p(al_cdr(al_car(Copies))))) of
            true -> true;
            false -> xa_air_ra_parcopy_has_simd_p(al_cdr(Copies))
        end
    end.

%% Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
%% must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
xa_air_ra_parcopy_has_ymm_p(Copies) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> nil;
        false -> case ((is_list(al_car(al_car(Copies))) andalso
                al_truthy(xa_air_ra_parcopy_starts_with_p(al_car(al_car(Copies)), "ymm"))) orelse
            (is_list(al_cdr(al_car(Copies))) andalso
                al_truthy(xa_air_ra_parcopy_starts_with_p(al_cdr(al_car(Copies)), "ymm")))) of
            true -> true;
            false -> xa_air_ra_parcopy_has_ymm_p(al_cdr(Copies))
        end
    end.

%% Splits parallel copies into initial FP/SIMD and GPR buckets while seeding the set of FP/SIMD-touched locations.
xa_air_ra_parcopy_seed(Copies, FpLocs, FpSimdAcc, GprAcc) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> [FpLocs, FpSimdAcc, lists:reverse(GprAcc)];
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            case (al_truthy(xa_air_ra_parcopy_fp_simd_p(D)) orelse al_truthy(xa_air_ra_parcopy_fp_simd_p(S))) of
                true ->
                    xa_air_ra_parcopy_seed(
                        al_cdr(Copies),
                        al_put(al_put(FpLocs, D, true), S, true),
                        al_cons(P, FpSimdAcc),
                        GprAcc
                    );
                false -> xa_air_ra_parcopy_seed(al_cdr(Copies), FpLocs, FpSimdAcc, al_cons(P, GprAcc))
            end
    end.

%% Iterates transitive closure over shared slots so any move touching an FP/SIMD-connected slot stays in the FP/SIMD partition.
xa_air_ra_parcopy_expand(Rem, FpLocs, FpSimdAcc, GprAcc, Changed) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true ->
            case al_truthy(Changed) of
                true -> xa_air_ra_parcopy_expand(lists:reverse(GprAcc), FpLocs, FpSimdAcc, nil, nil);
                false -> [lists:reverse(GprAcc), lists:reverse(FpSimdAcc)]
            end;
        false ->
            P = al_car(Rem),
            D = al_car(P),
            S = al_cdr(P),
            case (maps:is_key(D, FpLocs) orelse maps:is_key(S, FpLocs)) of
                true ->
                    xa_air_ra_parcopy_expand(
                        al_cdr(Rem),
                        al_put(al_put(FpLocs, D, true), S, true),
                        al_cons(P, FpSimdAcc),
                        GprAcc,
                        true
                    );
                false -> xa_air_ra_parcopy_expand(al_cdr(Rem), FpLocs, FpSimdAcc, al_cons(P, GprAcc), Changed)
            end
    end.

%% Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together); without an
%% FP/SIMD move no location can join that partition, so the closure is skipped.
xa_air_ra_parcopy_partition(Copies) ->
    Seeded = xa_air_ra_parcopy_seed(Copies, #{}, nil, nil),
    case al_null(al_nth(1, Seeded)) of
        true -> [al_nth(2, Seeded), nil];
        false -> xa_air_ra_parcopy_expand(al_nth(2, Seeded), al_nth(0, Seeded), al_nth(1, Seeded), nil, nil)
    end.

%% Counts how many pending parallel copies still read each source location to find safe overwrite targets.
xa_air_ra_parcopy_src_counts(Rem, Counts) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> Counts;
        false ->
            S = al_cdr(al_car(Rem)),
            C0 = maps:get(S, Counts, nil),
            C = case (C0 =:= nil orelse C0 =:= []) of
                true -> 0;
                false -> C0
            end,
            xa_air_ra_parcopy_src_counts(al_cdr(Rem), al_put(Counts, S, al_wrap((C + 1))))
    end.

%% Finds a pending copy whose destination has zero remaining readers so it can be emitted without clobbering live inputs.
xa_air_ra_parcopy_find_ready(Rem, Counts, PrevRev) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> nil;
        false ->
            P = al_car(Rem),
            D = al_car(P),
            C0 = maps:get(D, Counts, nil),
            C = case (C0 =:= nil orelse C0 =:= []) of
                true -> 0;
                false -> C0
            end,
            case (C =:= 0) of
                true -> al_cons(P, xa_rev_prepend(PrevRev, al_cdr(Rem)));
                false -> xa_air_ra_parcopy_find_ready(al_cdr(Rem), Counts, al_cons(P, PrevRev))
            end
    end.

%% True when some pending copy of `rem` reads location `d`.
xa_air_ra_parcopy_read_p(Rem, D) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Rem)) =:= D) of
            true -> true;
            false -> xa_air_ra_parcopy_read_p(al_cdr(Rem), D)
        end
    end.

%% xa-air-ra-parcopy-find-ready for a short pending list `all`: a copy is ready when no pending copy reads its
%% destination (a zero source count), found by scanning instead of building the count map; same pick and order.
xa_air_ra_parcopy_find_ready_l(Rem, All, PrevRev) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> nil;
        false ->
            P = al_car(Rem),
            case al_truthy(xa_air_ra_parcopy_read_p(All, al_car(P))) of
                true -> xa_air_ra_parcopy_find_ready_l(al_cdr(Rem), All, al_cons(P, PrevRev));
                false -> al_cons(P, xa_rev_prepend(PrevRev, al_cdr(Rem)))
            end
    end.

%% Picks a slot-targeted copy within a cycle so x86-64 can break memory cycles via `scratch-slot` instead of starving `r11`.
xa_air_ra_parcopy_find_slot_pair(Rem) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_ra_parcopy_slot_p(al_car(al_car(Rem)))) of
            true -> al_car(Rem);
            false -> xa_air_ra_parcopy_find_slot_pair(al_cdr(Rem))
        end
    end.

%% Redirects all pending copies reading `old-src` to read from the cycle-break temporary `new-src`.
xa_air_ra_parcopy_rewrite_src(Rem, OldSrc, NewSrc, Acc) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Rem),
            case (al_cdr(P) =:= OldSrc) of
                true -> xa_air_ra_parcopy_rewrite_src(al_cdr(Rem), OldSrc, NewSrc, al_cons(al_cons(al_car(P), NewSrc), Acc));
                false -> xa_air_ra_parcopy_rewrite_src(al_cdr(Rem), OldSrc, NewSrc, al_cons(P, Acc))
            end
    end.

%% Emit move lowering mem-to-mem via `mem-tmp` (never emitting mem-to-mem directly!)
xa_air_ra_parcopy_emit_mov(Dst, Src, MemTmp, Acc) ->
    case (al_truthy(xa_air_ra_parcopy_slot_p(Dst)) andalso al_truthy(xa_air_ra_parcopy_slot_p(Src))) of
        true -> [[mov, Dst, MemTmp] | al_cons([mov, MemTmp, Src], Acc)];
        false -> al_cons([mov, Dst, Src], Acc)
    end.

%% Sequentializes a register-class copy partition by emitting ready moves and breaking remaining cycles with bounded steps.
xa_air_ra_parcopy_loop(Rem, CycleTmp, MemTmp, SlotCycleTmp, Steps, MaxSteps, Acc) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Steps >= MaxSteps) of
            true -> [err, "parcopy iteration cap exceeded"];
            false -> Ready = case al_truthy(xa_air_ra_len_le_p(Rem, 8)) of
                true -> xa_air_ra_parcopy_find_ready_l(Rem, Rem, nil);
                false -> xa_air_ra_parcopy_find_ready(Rem, xa_air_ra_parcopy_src_counts(Rem, #{}), nil)
            end,
            case (not (Ready =:= nil orelse Ready =:= [])) of
                true ->
                    P = al_car(Ready),
                    Nrem = al_cdr(Ready),
                    xa_air_ra_parcopy_loop(
                        Nrem,
                        CycleTmp,
                        MemTmp,
                        SlotCycleTmp,
                        al_wrap((Steps + 1)),
                        MaxSteps,
                        xa_air_ra_parcopy_emit_mov(al_car(P), al_cdr(P), MemTmp, Acc)
                    );
                false ->
                    SlotP = xa_air_ra_parcopy_find_slot_pair(Rem),
                    UseSlotBreak = ((not (SlotP =:= nil orelse SlotP =:= [])) andalso
                        (not (SlotCycleTmp =:= nil orelse SlotCycleTmp =:= []))),
                    P0 = case al_truthy(UseSlotBreak) of
                        true -> SlotP;
                        false -> al_car(Rem)
                    end,
                    D0 = al_car(P0),
                    Ctmp = case al_truthy(UseSlotBreak) of
                        true -> SlotCycleTmp;
                        false -> CycleTmp
                    end,
                    Nrem_1 = xa_air_ra_parcopy_rewrite_src(Rem, D0, Ctmp, nil),
                    Acc1 = xa_air_ra_parcopy_emit_mov(Ctmp, D0, MemTmp, Acc),
                    xa_air_ra_parcopy_loop(Nrem_1, CycleTmp, MemTmp, SlotCycleTmp, al_wrap((Steps + 1)), MaxSteps, Acc1)
            end
        end
    end.

%% Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound.
xa_air_ra_parcopy_run_part(Part, CycleTmp, MemTmp, SlotCycleTmp) ->
    case (Part =:= nil orelse Part =:= []) of
        true -> nil;
        false ->
            xa_air_ra_parcopy_loop(
                Part,
                CycleTmp,
                MemTmp,
                SlotCycleTmp,
                0,
                al_wrap((4 * al_wrap((1 + xa_list_len(Part))))),
                nil
            )
    end.

%% Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves.
xa_air_ra_resolve_parcopy(Copies, TmpReg) ->
    Verr = case al_truthy(xa_air_ra_len_le_p(Copies, 8)) of
        true -> xa_air_ra_parcopy_validate_l(Copies, TmpReg, nil);
        false -> xa_air_ra_parcopy_validate(Copies, TmpReg, #{})
    end,
    case (not (Verr =:= nil orelse Verr =:= [])) of
        true -> Verr;
        false ->
            Filtered = xa_air_ra_parcopy_filter_self(Copies, nil),
            case (Filtered =:= nil orelse Filtered =:= []) of
                true -> nil;
                false -> case al_null(al_cdr(Filtered)) of
                    true -> D = al_car(al_car(Filtered)),
                    S = al_cdr(al_car(Filtered)),
                    lists:reverse(xa_air_ra_parcopy_emit_mov(
    D,
    S,
    case (not (al_truthy(xa_air_ra_parcopy_fp_simd_p(D)) orelse al_truthy(xa_air_ra_parcopy_fp_simd_p(S)))) of
        true -> case (TmpReg =:= "x16") of
            true -> "x17";
            false -> TmpReg
        end;
        false -> case (al_truthy(xa_air_ra_parcopy_simd_loc_p(D)) orelse al_truthy(xa_air_ra_parcopy_simd_loc_p(S))) of
            true -> ['simd-tmp2'];
            false -> ['fp-tmp2']
        end
    end,
    nil
));
                    false -> Parts = xa_air_ra_parcopy_partition(Filtered),
                    GprPart = al_nth(0, Parts),
                    FpSimdPart = al_nth(1, Parts),
                    IsA64 = (TmpReg =:= "x16"),
                    GprMemTmp = case al_truthy(IsA64) of
                        true -> "x17";
                        false -> TmpReg
                    end,
                    GprSlotTmp = case al_truthy(IsA64) of
                        true -> nil;
                        false -> ['scratch-slot']
                    end,
                    RGpr = xa_air_ra_parcopy_run_part(GprPart, TmpReg, GprMemTmp, GprSlotTmp),
                    case ((is_list(RGpr) andalso RGpr =/= []) andalso (al_car(RGpr) =:= err)) of
                        true -> RGpr;
                        false ->
                            HasYmm = xa_air_ra_parcopy_has_ymm_p(FpSimdPart),
                            HasSimd = xa_air_ra_parcopy_has_simd_p(FpSimdPart),
                            FpCycleTmp = case al_truthy(HasYmm) of
                                true -> ['ymm-tmp'];
                                false -> case al_truthy(HasSimd) of
                                    true -> ['simd-tmp'];
                                    false -> ['fp-tmp']
                                end
                            end,
                            FpMemTmp = case al_truthy(HasSimd) of
                                true -> ['simd-tmp2'];
                                false -> ['fp-tmp2']
                            end,
                            RFpSimd = xa_air_ra_parcopy_run_part(FpSimdPart, FpCycleTmp, FpMemTmp, nil),
                            case ((is_list(RFpSimd) andalso RFpSimd =/= []) andalso (al_car(RFpSimd) =:= err)) of
                                true -> RFpSimd;
                                false -> xa_append_fast(RGpr, RFpSimd)
                            end
                    end
                end
            end
    end.

%% Result record:
%% (vec 'ra-result mode target-name loc-map loc-vec counted-p n-gc-slots
%%      saved-roots saved-rawsave saved-fpsave raw-bytes total-frame-bytes
%%      scrub-plan parcopies moves order ivinfo save-plan)
%% Accessor for the allocator mode (`'full` or `'fast`) recorded in an `ra-result`.
xa_air_ra_res_mode(R) ->
    al_at(R, 1).

%% Accessor for the target architecture name recorded in an `ra-result`.
xa_air_ra_res_target_name(R) ->
    al_at(R, 2).

%% Accessor for the vreg-ID-to-location map (physical register or stack slot) in an `ra-result`.
xa_air_ra_res_loc_map(R) ->
    al_at(R, 3).

%% Accessor for the dense vreg-index-ordered location vector in an `ra-result`.
xa_air_ra_res_loc_vec(R) ->
    al_at(R, 4).

%% Accessor for whether the function requires a GC-counted root frame.
xa_air_ra_res_counted_p(R) ->
    al_at(R, 5).

%% Accessor for the total number of GC root slots (saved roots plus GC spills and alignment padding).
xa_air_ra_res_n_gc_slots(R) ->
    al_at(R, 6).

%% Accessor for callee-saved root registers (paired with GC slot indices when counted, bare names otherwise).
xa_air_ra_res_saved_roots(R) ->
    al_at(R, 7).

%% Accessor for callee-saved raw GPRs that must be preserved in the raw frame area.
xa_air_ra_res_saved_rawsave(R) ->
    al_at(R, 8).

%% Accessor for callee-saved FP registers that must be preserved in the raw frame area.
xa_air_ra_res_saved_fpsave(R) ->
    al_at(R, 9).

%% Accessor for the aligned byte size of the non-GC raw spill and callee-save frame area.
xa_air_ra_res_raw_bytes(R) ->
    al_at(R, 10).

%% Accessor for the aligned total stack frame size (GC header + GC slots + raw area).
xa_air_ra_res_total_frame_bytes(R) ->
    al_at(R, 11).

%% Accessor for the per-`h.arena.exit` list of dead root locations to zero before releasing an arena.
xa_air_ra_res_scrub_plan(R) ->
    al_at(R, 12).

%% Accessor for the resolved per-edge sequentialized move lists for all CFG block arguments.
xa_air_ra_res_parcopies(R) ->
    al_at(R, 13).

%% Accessor for pre/post-instruction constraint fixup, reload, spill, and tied-copy move records.
xa_air_ra_res_moves(R) ->
    al_at(R, 14).

%% Accessor for the RPO block order used to linearize and allocate the function.
xa_air_ra_res_order(R) ->
    al_at(R, 15).

%% Accessor for the `ra-ivinfo` interval and instruction metadata bundle.
xa_air_ra_res_ivinfo(R) ->
    al_at(R, 16).

%% Accessor for the cold-safepoint save plan `((pos (reg save-loc rk) ...) ...)` (ascending positions; nil if none).
xa_air_ra_res_save_plan(R) ->
    case (al_len(R) > 17) of
        true -> al_at(R, 17);
        false -> nil
    end.

%% Returns true if a location is a GC-traced stack slot `(gc-slot idx)`.
xa_air_ra_gc_slot_p(Loc) ->
    ((is_list(Loc) andalso Loc =/= []) andalso (al_car(Loc) =:= 'gc-slot')).

%% Returns true if a location is an untraced raw stack slot `(raw-slot idx)`.
xa_air_ra_raw_slot_p(Loc) ->
    ((is_list(Loc) andalso Loc =/= []) andalso (al_car(Loc) =:= 'raw-slot')).

%% Returns true if a location is either a GC stack slot or a raw stack slot.
xa_air_ra_any_slot_p(Loc) ->
    case xa_air_ra_gc_slot_p(Loc) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_ra_raw_slot_p(Loc)
    end.

%% Flag-liveness checks:
%% pre-inst moves (reload, fixup-in, tied-copy) at ipos: fstart < ipos <= fend
%% post-inst moves (spill, fixup-out) at dpos: fstart < dpos < fend
xa_air_ra_in_flag_pre_p(Pos, FlagRanges) ->
    case (FlagRanges =:= nil orelse FlagRanges =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Fr = al_car(FlagRanges),
            ((al_car(Fr) < Pos) andalso (Pos =< al_cdr(Fr)))
        end) of
            true -> true;
            false -> xa_air_ra_in_flag_pre_p(Pos, al_cdr(FlagRanges))
        end
    end.

%% Checks via linear scan whether a post-instruction move at `pos` lies strictly inside any live condition-flag range.
xa_air_ra_in_flag_post_p(Pos, FlagRanges) ->
    case (FlagRanges =:= nil orelse FlagRanges =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Fr = al_car(FlagRanges),
            ((al_car(Fr) < Pos) andalso (Pos < al_cdr(Fr)))
        end) of
            true -> true;
            false -> xa_air_ra_in_flag_post_p(Pos, al_cdr(FlagRanges))
        end
    end.

%% Advances a sorted flag-range cursor past ranges that ended strictly before `pos` for amortized-O(1) queries.
xa_air_ra_advance_fr(Pos, Frs) ->
    case ((is_list(Frs) andalso Frs =/= []) andalso (al_cdr(al_car(Frs)) < Pos)) of
        true -> xa_air_ra_advance_fr(Pos, al_cdr(Frs));
        false -> Frs
    end.

%% Fast sorted-cursor flag-liveness test (`fstart < pos <= fend`) for pre-instruction moves.
xa_air_ra_in_flag_pre_sorted_p(Pos, Frs) ->
    case (Frs =:= nil orelse Frs =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Frs),
            case (al_car(Fr) >= Pos) of
                true -> nil;
                false -> case (Pos =< al_cdr(Fr)) of
                    true -> true;
                    false -> xa_air_ra_in_flag_pre_sorted_p(Pos, al_cdr(Frs))
                end
            end
    end.

%% Fast sorted-cursor flag-liveness test (`fstart < pos < fend`) for post-instruction moves.
xa_air_ra_in_flag_post_sorted_p(Pos, Frs) ->
    case (Frs =:= nil orelse Frs =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Frs),
            case (al_car(Fr) >= Pos) of
                true -> nil;
                false -> case (Pos < al_cdr(Fr)) of
                    true -> true;
                    false -> xa_air_ra_in_flag_post_sorted_p(Pos, al_cdr(Frs))
                end
            end
    end.

%% Build compact clobber structure: (vec target call-sp-vec explicit-clob-map)
%% Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
%% for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
xa_air_ra_clob_add_regs(Regs, Pos, Cmap) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Cmap;
        false ->
            R = al_car(Regs),
            Cur = maps:get(R, Cmap, nil),
            xa_air_ra_clob_add_regs(al_cdr(Regs), Pos, al_put(Cmap, R, al_cons(Pos, Cur)))
    end.

%% Records instruction-specific clobber lists and tracks which positions supplied explicit clobbers.
xa_air_ra_clob_add_explicit(ClobList, TgtAll, AllPtr, AllPos, Cmap, PosM) ->
    case (ClobList =:= nil orelse ClobList =:= []) of
        true -> [Cmap, PosM, lists:reverse(AllPos)];
        false ->
            It = al_car(ClobList),
            Pos = al_car(It),
            Regs = al_cdr(It),
            case ((not (AllPtr =:= nil orelse AllPtr =:= [])) andalso (Regs =:= AllPtr)) of
                true -> xa_air_ra_clob_add_explicit(
                    al_cdr(ClobList),
                    TgtAll,
                    AllPtr,
                    al_cons(Pos, AllPos),
                    Cmap,
                    al_put(PosM, Pos, true)
                );
                false -> case (Regs =:= TgtAll) of
                    true -> xa_air_ra_clob_add_explicit(
                        al_cdr(ClobList),
                        TgtAll,
                        Regs,
                        al_cons(Pos, AllPos),
                        Cmap,
                        al_put(PosM, Pos, true)
                    );
                    false -> xa_air_ra_clob_add_explicit(
                        al_cdr(ClobList),
                        TgtAll,
                        AllPtr,
                        AllPos,
                        xa_air_ra_clob_add_regs(Regs, Pos, Cmap),
                        al_put(PosM, Pos, true)
                    )
                end
            end
    end.

%% Applies default caller-saved clobbers at safepoints that did not declare an explicit clobber list.
xa_air_ra_clob_filter_sps(Sps, ExplicitPosM, Acc) ->
    case (Sps =:= nil orelse Sps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Sps),
            case maps:is_key(P, ExplicitPosM) of
                true -> xa_air_ra_clob_filter_sps(al_cdr(Sps), ExplicitPosM, Acc);
                false -> xa_air_ra_clob_filter_sps(al_cdr(Sps), ExplicitPosM, al_cons(P, Acc))
            end
    end.

%% Checks whether an integer list is already strictly ascending after `prev`.
xa_air_ra_strict_asc_loop(Xs, Prev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (al_car(Xs) =< Prev) of
            true -> nil;
            false -> xa_air_ra_strict_asc_loop(al_cdr(Xs), al_car(Xs))
        end
    end.

%% Normalizes an integer list into a strictly ascending sorted set, returning it unchanged when already canonical.
xa_air_ra_ensure_iset(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> Xs;
            false -> case al_truthy(xa_air_ra_strict_asc_loop(al_cdr(Xs), al_car(Xs))) of
                true -> Xs;
                false -> xa_air_ra_iset_from_list(Xs)
            end
        end
    end.

%% Sorts, deduplicates, and converts each register's clobber positions into a binary-searchable vector.
xa_air_ra_clob_finalize_regs(Regs, Cmap, Out) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Out;
        false ->
            R = al_car(Regs),
            H = maps:get(R, Cmap, nil),
            case (H =:= nil orelse H =:= []) of
                true -> xa_air_ra_clob_finalize_regs(al_cdr(Regs), Cmap, Out);
                false ->
                    Sorted = xa_air_ra_iset_from_list(H),
                    xa_air_ra_clob_finalize_regs(al_cdr(Regs), Cmap, al_put(Out, R, xa_air_list_to_vec(Sorted)))
            end
    end.

%% Builds the per-physical-register sorted clobber position table from calls, safepoints, and explicit clobbers.
xa_air_ra_build_clob_map(Target, Safepoints, Calls, ClobList) ->
    HasExp = (not (ClobList =:= nil orelse ClobList =:= [])),
    TgtAll = xa_air_ra_tgt_all_caller(Target),
    Er = case al_truthy(HasExp) of
        true -> xa_air_ra_clob_add_explicit(ClobList, TgtAll, nil, nil, #{}, #{});
        false -> [#{}, #{}, nil]
    end,
    ExpRaw = al_nth(0, Er),
    ExpPosM = al_nth(1, Er),
    AllPos = al_nth(2, Er),
    DefSps = case al_truthy(HasExp) of
        true -> xa_air_ra_clob_filter_sps(Safepoints, ExpPosM, nil);
        false -> Safepoints
    end,
    Csp0 = xa_air_ra_iset_union(xa_air_ra_ensure_iset(Calls), xa_air_ra_ensure_iset(DefSps)),
    CspList = case (AllPos =:= nil orelse AllPos =:= []) of
        true -> Csp0;
        false -> xa_air_ra_iset_union(Csp0, xa_air_ra_ensure_iset(AllPos))
    end,
    CspVec = case (CspList =:= nil orelse CspList =:= []) of
        true -> nil;
        false -> xa_air_list_to_vec(CspList)
    end,
    ExpOut = case (al_len(ExpRaw) =:= 0) of
        true -> #{};
        false -> xa_air_ra_clob_finalize_regs(maps:keys(ExpRaw), ExpRaw, #{})
    end,
    al_vec([Target, CspVec, ExpOut]).

%% Groups soft fixed-operand uses `(reg pos . vid)` (latest first) into `reg -> ((pos . vid) ...)` lists in ascending
%% position order.
xa_air_ra_soft_group(Evs, M) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> M;
        false ->
            Ev = al_car(Evs),
            R = al_car(Ev),
            xa_air_ra_soft_group(al_cdr(Evs), al_put(M, R, al_cons(al_cdr(Ev), maps:get(R, M, nil))))
    end.

%% Extends a clobber structure with the soft fixed-operand map built from the interval walk's soft uses `soft-l`
%% (element 3; unchanged when there is none).
xa_air_ra_clob_map_with_soft(ClobMap, SoftL) ->
    case (SoftL =:= nil orelse SoftL =:= []) of
        true -> ClobMap;
        false -> al_vec([al_at(ClobMap, 0), al_at(ClobMap, 1), al_at(ClobMap, 2), xa_air_ra_soft_group(SoftL, #{})])
    end.

%% Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`.
xa_air_ra_reg_clobbered_p(Preg, S, E, ClobMap) ->
    case (S < 0) of
        true -> nil;
        false ->
            Tgt = al_at(ClobMap, 0),
            CspV = al_at(ClobMap, 1),
            ExpM = al_at(ClobMap, 2),
            case ((not (CspV =:= nil orelse CspV =:= [])) andalso
                (al_truthy(xa_air_ra_tgt_is_scratch_p(Tgt, Preg)) orelse
                    al_truthy(xa_air_ra_tgt_is_fp_p(Tgt, Preg))) andalso
                al_truthy(xa_air_ra_vec_any_between_p(CspV, S, E))) of
                true -> true;
                false -> case (al_len(ExpM) =:= 0) of
                    true -> nil;
                    false -> V = maps:get(Preg, ExpM, nil),
                    case (V =:= nil orelse V =:= []) of
                        true -> nil;
                        false -> xa_air_ra_vec_any_between_p(V, S, E)
                    end
                end
            end
    end.

%% Walks crossed positions `ps`: a call or default safepoint (in `csp-v`) clobbers every scratch/FP register (`all-p`),
%% an explicit clobber list only the registers indexed in `ev`.
xa_air_ra_reg_clobbered_at_loop(Ps, AllP, CspV, Ev) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case (al_truthy(AllP) andalso al_truthy(xa_air_ra_vec_has_p(CspV, al_car(Ps)))) of
            true -> true;
            false -> case ((not (Ev =:= nil orelse Ev =:= [])) andalso al_truthy(xa_air_ra_vec_has_p(Ev, al_car(Ps)))) of
                true -> true;
                false -> xa_air_ra_reg_clobbered_at_loop(al_cdr(Ps), AllP, CspV, Ev)
            end
        end
    end.

%% True when physical register `preg` is clobbered at any of the positions in `ps`.
xa_air_ra_reg_clobbered_at_p(Preg, Ps, ClobMap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false ->
            Tgt = al_at(ClobMap, 0),
            CspV = al_at(ClobMap, 1),
            ExpM = al_at(ClobMap, 2),
            AllP = case (not (CspV =:= nil orelse CspV =:= [])) of
                true ->
                    case xa_air_ra_tgt_is_scratch_p(Tgt, Preg) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_ra_tgt_is_fp_p(Tgt, Preg)
                    end;
                false -> nil
            end,
            xa_air_ra_reg_clobbered_at_loop(
                Ps,
                AllP,
                CspV,
                case (al_len(ExpM) =:= 0) of
                    true -> nil;
                    false -> maps:get(Preg, ExpM, nil)
                end
            )
    end.

%% True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
%% known, else any clobber strictly inside its linear span.
xa_air_ra_iv_clobbered_p(Preg, Iv, ClobMap) ->
    Xp = xa_air_ra_iv_xp(Iv),
    case (Xp =:= span) of
        true -> xa_air_ra_reg_clobbered_p(Preg, al_at(Iv, 2), al_at(Iv, 3), ClobMap);
        false -> xa_air_ra_reg_clobbered_at_p(Preg, Xp, ClobMap)
    end.

%% True when two ascending closed range lists `((lo . hi) ...)` share a position.
xa_air_ra_ranges_meet_p(A, B) ->
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
        true -> nil;
        false -> case (al_cdr(al_car(A)) < al_car(al_car(B))) of
            true -> xa_air_ra_ranges_meet_p(al_cdr(A), B);
            false -> case (al_cdr(al_car(B)) < al_car(al_car(A))) of
                true -> xa_air_ra_ranges_meet_p(A, al_cdr(B));
                false -> true
            end
        end
    end.

%% True when ascending range list `a` intersects single closed range `[lo, hi]`.
xa_air_ra_ranges_meet1_p(A, Lo, Hi) ->
    case (A =:= nil orelse A =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(A)) < Lo) of
            true -> xa_air_ra_ranges_meet1_p(al_cdr(A), Lo, Hi);
            false -> case (al_car(al_car(A)) =< Hi) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Fast-path occupancy fit check for a single closed range `[lo, hi]`.
xa_air_ra_lx_fits1_p(Occ, Lo, Hi) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> true;
        false ->
            E0 = al_car(Occ),
            Oend = al_car(E0),
            case (Oend < Lo) of
                true -> xa_air_ra_lx_fits1_p(al_cdr(Occ), Lo, Hi);
                false ->
                    Ors = al_car(al_cdr(E0)),
                    case al_null(al_cdr(Ors)) of
                        true -> case (al_car(al_car(Ors)) =< Hi) of
                            true -> nil;
                            false -> xa_air_ra_lx_fits1_p(al_cdr(Occ), Lo, Hi)
                        end;
                        false -> case al_truthy(xa_air_ra_ranges_meet1_p(Ors, Lo, Hi)) of
                            true -> nil;
                            false -> xa_air_ra_lx_fits1_p(al_cdr(Occ), Lo, Hi)
                        end
                    end
            end
    end.

%% True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`.
xa_air_ra_lx_fits_p(Occ, Rs, S) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> true;
        false -> case ((is_list(Rs) andalso Rs =/= []) andalso al_null(al_cdr(Rs))) of
            true -> xa_air_ra_lx_fits1_p(Occ, al_car(al_car(Rs)), al_cdr(al_car(Rs)));
            false -> case ((al_car(al_car(Occ)) >= S) andalso
                al_truthy(xa_air_ra_ranges_meet_p(al_car(al_cdr(al_car(Occ))), Rs))) of
                true -> nil;
                false -> xa_air_ra_lx_fits_p(al_cdr(Occ), Rs, S)
            end
        end
    end.

%% True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits).
xa_air_ra_lx_fits_class_p(Occ, Rs, S, Cls) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> true;
        false -> case ((al_car(al_car(Occ)) >= S) andalso
            (not (xa_air_ra_iv_class(al_cdr(al_cdr(al_car(Occ)))) =:= Cls)) andalso
            al_truthy(xa_air_ra_ranges_meet_p(al_car(al_cdr(al_car(Occ))), Rs))) of
            true -> nil;
            false -> xa_air_ra_lx_fits_class_p(al_cdr(Occ), Rs, S, Cls)
        end
    end.

%% True when pure copy `iv` may take its source's register (occupancy `occ`): it is live across no call, safepoint or
%% clobber (so no save plan or scrub ever sees two co-located copies) and conflicts only with members of its copy class.
xa_air_ra_lx_copy_fits_p(Occ, Iv, Rs, S) ->
    R = xa_air_ra_iv_croot(Iv),
    case (not (R =:= nil orelse R =:= [])) of
        true ->
            case (not al_truthy(xa_air_ra_iv_crosses_any_p(Iv))) of
                true ->
                    xa_air_ra_lx_fits_class_p(Occ, Rs, S, R);
                false -> nil
            end;
        false -> nil
    end.

%% Unexpired occupants (span end at or after `s`) of an occupancy list (reversed).
xa_air_ra_occ_live(Occ, S, Acc) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> Acc;
        false -> case (al_car(al_car(Occ)) < S) of
            true -> xa_air_ra_occ_live(al_cdr(Occ), S, Acc);
            false -> case ((Acc =:= nil orelse Acc =:= []) andalso al_null(al_cdr(Occ))) of
                true -> Occ;
                false -> xa_air_ra_occ_live(al_cdr(Occ), S, al_cons(al_car(Occ), Acc))
            end
        end
    end.

%% Returns nil for no conflict, the only conflicting occupancy record, or 'many. Eviction can never
%% take a second conflicting occupant, so stop there instead of materializing and traversing a list.
% local
xa_air_ra_lx_conflict(Occ, Rs, S, First) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> First;
        false -> case ((al_car(al_car(Occ)) >= S) andalso
            al_truthy(xa_air_ra_ranges_meet_p(al_car(al_cdr(al_car(Occ))), Rs))) of
            true -> case (First =:= nil orelse First =:= []) of
                true -> xa_air_ra_lx_conflict(al_cdr(Occ), Rs, S, al_car(Occ));
                false -> many
            end;
            false -> xa_air_ra_lx_conflict(al_cdr(Occ), Rs, S, First)
        end
    end.

%% Occupancy list without the entry `ent` (identity), reversed.
xa_air_ra_occ_drop(Occ, Ent, Acc) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> Acc;
        false -> case (al_car(Occ) =:= Ent) of
            true -> xa_air_ra_occ_drop(al_cdr(Occ), Ent, Acc);
            false -> xa_air_ra_occ_drop(al_cdr(Occ), Ent, al_cons(al_car(Occ), Acc))
        end
    end.

%% True when an ascending `(pos . vid)` list holds a position strictly inside a range of `rs` that belongs to another vreg.
xa_air_ra_soft_hit_p(Ps, Vid, Rs) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Rs =:= nil orelse Rs =:= [])) of
        true -> nil;
        false -> case (al_cdr(al_car(Rs)) =< al_car(al_car(Ps))) of
            true -> xa_air_ra_soft_hit_p(Ps, Vid, al_cdr(Rs));
            false -> case (al_car(al_car(Rs)) >= al_car(al_car(Ps))) of
                true -> xa_air_ra_soft_hit_p(al_cdr(Ps), Vid, Rs);
                false -> case (al_cdr(al_car(Ps)) =:= Vid) of
                    true -> xa_air_ra_soft_hit_p(al_cdr(Ps), Vid, Rs);
                    false -> true
                end
            end
        end
    end.

%% First register of index list `cands` that interval `vid` (ranges `rs`, start `s`, clobber mask `cm`) fits in and is
%% unclobbered at, skipping soft fixed-operand clobbers (a variable shift count in rcx: the backend saves and restores
%% that register around the instruction) when `softv` (index -> ascending `(pos . vid)` list) is given; -1 if none.
xa_air_ra_lx_free_pass(Cands, Active, Rs, S, Cm, Softv, Vid) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> -1;
        false ->
            I = al_car(Cands),
            case (((Cm band al_wrap((1 bsl (I band 63)))) =:= 0) andalso
                al_truthy(begin
                    Occ = al_at(Active, I),
                    case (Occ =:= nil orelse Occ =:= []) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_ra_lx_fits_p(Occ, Rs, S)
                    end
                end) andalso
                ((Softv =:= nil orelse Softv =:= []) orelse
                    al_truthy(begin
                        Ps = al_at(Softv, I),
                        ((Ps =:= nil orelse Ps =:= []) orelse (not al_truthy(xa_air_ra_soft_hit_p(Ps, Vid, Rs))))
                    end))) of
                true -> I;
                false -> xa_air_ra_lx_free_pass(al_cdr(Cands), Active, Rs, S, Cm, Softv, Vid)
            end
    end.

%% Free candidate register index for an interval, preferring one without soft fixed-operand clobbers; -1 if none.
xa_air_ra_lx_pick_free(Cands, Active, Rs, S, Cm, Softv, Vid) ->
    case (Softv =:= nil orelse Softv =:= []) of
        true -> xa_air_ra_lx_free_pass(Cands, Active, Rs, S, Cm, nil, Vid);
        false ->
            I = xa_air_ra_lx_free_pass(Cands, Active, Rs, S, Cm, Softv, Vid),
            case (I < 0) of
                true -> xa_air_ra_lx_free_pass(Cands, Active, Rs, S, Cm, nil, Vid);
                false -> I
            end
    end.

%% Moves stack slots whose active intervals ended strictly before `s` from the active min-heap to the free-slot heap.
xa_air_ra_expire_slots(ActHeap, FreeHeap, S) ->
    case ((ActHeap =:= nil orelse ActHeap =:= []) orelse (xa_air_ra_heap_min_key(ActHeap) >= S)) of
        true -> al_cons(ActHeap, FreeHeap);
        false ->
            Slot = xa_air_ra_heap_min_val(ActHeap),
            xa_air_ra_expire_slots(xa_air_ra_heap_pop(ActHeap), xa_air_ra_heap_push(FreeHeap, Slot, Slot), S)
    end.

%% Allocates the lowest-indexed recycled stack slot available at `s`, or allocates a fresh slot index.
xa_air_ra_alloc_slot(ActHeap, FreeHeap, NextIdx, S, E) ->
    Exp = xa_air_ra_expire_slots(ActHeap, FreeHeap, S),
    Act1 = al_car(Exp),
    Free1 = al_cdr(Exp),
    case (not (Free1 =:= nil orelse Free1 =:= [])) of
        true ->
            Slot = xa_air_ra_heap_min_val(Free1),
            Free2 = xa_air_ra_heap_pop(Free1),
            Act2 = xa_air_ra_heap_push(Act1, E, Slot),
            [Slot, Act2, Free2, NextIdx];
        false ->
            Act2_1 = xa_air_ra_heap_push(Act1, E, NextIdx),
            [NextIdx, Act2_1, Free1, al_wrap((NextIdx + 1))]
    end.

%% Linear scan records register locations immediately and queues spills for a separate, start-ordered slot pass.
%% An eviction spills the occupant's whole interval, including its history before the current scan position.
%% State: `(vec loc-map active spills wst used)`; only a weighted eviction materializes the lazy spill weights.
xa_air_ra_ls_spill_iv(Iv, St) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_cons(Iv, al_at(St, 2)), al_at(St, 3), al_at(St, 4)]).

%% Assigns a register to `iv`, spilling the one non-fixed interfering occupant when necessary.
xa_air_ra_lx_evict_and_take(Iv, Rs, I, Nm, St) ->
    S = al_at(Iv, 2),
    Occ = al_at(al_at(St, 1), I),
    Ent = xa_air_ra_lx_conflict(Occ, Rs, S, nil),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> xa_air_ra_lx_assign(Iv, Rs, I, Nm, St);
        false -> case (Ent =:= many) of
            true -> nil;
            false -> Other = al_cdr(al_cdr(Ent)),
            case (not al_null(al_at(Other, 6))) of
                true -> nil;
                false ->
                    Active = al_put(al_at(St, 1), I, xa_air_ra_occ_drop(Occ, Ent, nil)),
                    Evicted = al_vec([
                        maps:remove(al_at(Other, 0), al_at(St, 0)),
                        Active,
                        al_at(St, 2),
                        al_at(St, 3),
                        al_at(St, 4)
                    ]),
                    xa_air_ra_ls_spill_iv(Other, xa_air_ra_lx_assign(Iv, Rs, I, Nm, Evicted))
            end
        end
    end.

%% Pack spill homes by closed intervals, never reusing a slot at a touching boundary. Keep traced and raw homes separate.
%% Doing this after all evictions gives every spill the same reuse opportunities, regardless of discovery order.
xa_air_ra_pack_spill_slots(Ivs, AllowGcP, Locs, Ga, Gf, Gn, Ra, Rf, Rn, Sizes) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> al_vec([Locs, Gn, Rn, Sizes]);
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            S = al_at(Iv, 2),
            E = al_at(Iv, 3),
            case (al_truthy(AllowGcP) andalso (Rk =:= val)) of
                true ->
                    A = xa_air_ra_alloc_slot(Ga, Gf, Gn, S, E),
                    xa_air_ra_pack_spill_slots(
                        al_cdr(Ivs),
                        AllowGcP,
                        al_put(Locs, Vid, ['gc-slot', al_car(A)]),
                        al_nth(1, A),
                        al_nth(2, A),
                        al_nth(3, A),
                        Ra,
                        Rf,
                        Rn,
                        Sizes
                    );
                false ->
                    A_1 = xa_air_ra_alloc_slot(Ra, Rf, Rn, S, E),
                    Slot = al_car(A_1),
                    xa_air_ra_pack_spill_slots(
                        al_cdr(Ivs),
                        AllowGcP,
                        al_put(Locs, Vid, ['raw-slot', Slot]),
                        Ga,
                        Gf,
                        Gn,
                        al_nth(1, A_1),
                        al_nth(2, A_1),
                        al_nth(3, A_1),
                        case (Rk =:= simd) of
                            true -> al_put(Sizes, Slot, 16);
                            false -> Sizes
                        end
                    )
            end
    end.

%% Build the final spill map only after register choices are fixed; keep the no-spill path allocation-free.
xa_air_ra_lx_spill_homes(St, AllowGcP) ->
    Spills = al_at(St, 2),
    Locs = al_at(St, 0),
    case (Spills =:= nil orelse Spills =:= []) of
        true -> al_vec([Locs, 0, 0, #{}]);
        false ->
            xa_air_ra_pack_spill_slots(
                xa_air_ra_sort(Spills, 'iv-start'),
                AllowGcP,
                Locs,
                nil,
                nil,
                0,
                nil,
                nil,
                0,
                #{}
            )
    end.

%% Builds a map from block ID to RPO position index for back-edge detection.
xa_air_ra_ord_pos_loop(Ord, Idx, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false -> xa_air_ra_ord_pos_loop(al_cdr(Ord), al_wrap((Idx + 1)), al_put(M, al_car(Ord), Idx))
    end.

%% Appends backward CFG edges `(hdr-pos . latch-pos)` and marks loop-header block IDs for one block's successors.
xa_air_ra_be_succs_loop(Succs, SrcPos, OrdPos, BeAcc, HdrM) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> al_cons(BeAcc, HdrM);
        false ->
            Sbid = al_car(Succs),
            Spos = maps:get(Sbid, OrdPos, nil),
            case ((not (Spos =:= nil orelse Spos =:= [])) andalso (Spos =< SrcPos)) of
                true ->
                    xa_air_ra_be_succs_loop(
                        al_cdr(Succs),
                        SrcPos,
                        OrdPos,
                        al_cons(al_cons(Spos, SrcPos), BeAcc),
                        al_put(HdrM, Sbid, true)
                    );
                false -> xa_air_ra_be_succs_loop(al_cdr(Succs), SrcPos, OrdPos, BeAcc, HdrM)
            end
    end.

%% Collects all backward RPO index ranges `(lo . hi)` and loop-header block IDs across `order`.
xa_air_ra_collect_backedges(Ord, Blks, OrdPos, BeAcc, HdrM) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(BeAcc, HdrM);
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            SrcPos = maps:get(Bid, OrdPos, nil),
            Sr = xa_air_ra_be_succs_loop(al_at(Blk, 5), SrcPos, OrdPos, BeAcc, HdrM),
            xa_air_ra_collect_backedges(al_cdr(Ord), Blks, OrdPos, al_car(Sr), al_cdr(Sr))
    end.

%% Counts enclosing back-edge spans containing RPO index `pos` (clamped at depth 2).
xa_air_ra_loop_depth(Pos, Backedges, Depth) ->
    case ((Backedges =:= nil orelse Backedges =:= []) orelse (Depth >= 2)) of
        true -> Depth;
        false ->
            Be = al_car(Backedges),
            case ((al_car(Be) =< Pos) andalso (Pos =< al_cdr(Be))) of
                true -> xa_air_ra_loop_depth(Pos, al_cdr(Backedges), al_wrap((Depth + 1)));
                false -> xa_air_ra_loop_depth(Pos, al_cdr(Backedges), Depth)
            end
    end.

%% Adds `delta` to `vid`'s accumulated spill weight in `wm`.
xa_air_ra_w_add(Vid, Delta, Wm) ->
    Cur = maps:get(Vid, Wm, nil),
    al_put(Wm, Vid, case (Cur =:= nil orelse Cur =:= []) of
    true -> Delta;
    false -> al_wrap((Cur + Delta))
end).

%% Adds `delta` spill weight for every operand vreg in `opnds`.
xa_air_ra_w_opnds(Opnds, Delta, Wm) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Wm;
        false -> xa_air_ra_w_opnds(al_cdr(Opnds), Delta, xa_air_ra_w_add(al_at(al_car(Opnds), 1), Delta, Wm))
    end.

%% Adds `delta` spill weight for every vreg ID in `vids`.
xa_air_ra_w_vids(Vids, Delta, Wm) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Wm;
        false -> xa_air_ra_w_vids(al_cdr(Vids), Delta, xa_air_ra_w_add(al_car(Vids), Delta, Wm))
    end.

%% Adds `delta` spill weight for source and destination vregs of edge-copy pairs.
xa_air_ra_w_ec_pairs(Pairs, Delta, Wm) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Wm;
        false ->
            P = al_car(Pairs),
            xa_air_ra_w_ec_pairs(
                al_cdr(Pairs),
                Delta,
                xa_air_ra_w_add(al_car(P), Delta, xa_air_ra_w_add(al_cdr(P), Delta, Wm))
            )
    end.

%% Adds `delta` spill weight across all outgoing edge copies of a block.
xa_air_ra_w_ecs(Ecs, Delta, Wm) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> Wm;
        false -> xa_air_ra_w_ecs(al_cdr(Ecs), Delta, xa_air_ra_w_ec_pairs(al_nth(1, al_car(Ecs)), Delta, Wm))
    end.

%% Accumulates per-vreg spill weights across one block's MIR instructions.
xa_air_ra_w_insts(Minsts, I, N, Bw, Wm) ->
    case (I >= N) of
        true -> Wm;
        false ->
            Mi = al_at(Minsts, I),
            _Th1 = Wm,
            _Th2 = xa_air_ra_w_opnds(al_at(Mi, 1), Bw, _Th1),
            _Th3 = xa_air_ra_w_opnds(al_at(Mi, 2), Bw, _Th2),
            xa_air_ra_w_insts(Minsts, al_wrap((I + 1)), N, Bw, _Th3)
    end.

%% Loop-depth weight of block `blk` at RPO index `pos`: 1 when cold, else 8 / 128 / 2048 at depth 0 / 1 / 2+.
xa_air_ra_w_blk_bw(Blk, Pos, Backedges) ->
    case al_truthy(al_at(Blk, 2)) of
        true -> 1;
        false -> case (Backedges =:= nil orelse Backedges =:= []) of
            true -> 8;
            false -> D = xa_air_ra_loop_depth(Pos, Backedges, 0),
            case (D =:= 0) of
                true -> 8;
                false -> case (D =:= 1) of
                    true -> 128;
                    false -> 2048
                end
            end
        end
    end.

%% Accumulates loop-depth-weighted spill costs for all vregs across `order`.
xa_air_ra_w_blks(Ord, Blks, OrdPos, Backedges, HdrM, Wm) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Wm;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Bw = xa_air_ra_w_blk_bw(Blk, maps:get(Bid, OrdPos, nil), Backedges),
            Params = al_at(Blk, 3),
            Wm0 = case ((is_list(Params) andalso Params =/= []) andalso maps:is_key(Bid, HdrM)) of
                true -> xa_air_ra_w_vids(Params, al_wrap((2 * Bw)), Wm);
                false -> xa_air_ra_w_vids(Params, Bw, Wm)
            end,
            Minsts = al_at(Blk, 4),
            _Th1 = Wm0,
            _Th2 = xa_air_ra_w_insts(Minsts, 0, al_len(Minsts), Bw, _Th1),
            _Th3 = xa_air_ra_w_ecs(al_at(Blk, 6), Bw, _Th2),
            xa_air_ra_w_blks(al_cdr(Ord), Blks, OrdPos, Backedges, HdrM, _Th3)
    end.

%% Dense twin of xa-air-ra-w-add on a unique vid-indexed weight vector, updated in place. A vid outside the vector
%% names no vreg record (the length covers every vreg id), so it owns no interval and its weight is never read.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_add(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_add(Vid, Delta, Wm) ->
    case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < al_len(Wm))) of
        true -> i64_vec_set(Wm, Vid, al_wrap((al_at(Wm, Vid) + Delta)));
        false -> Wm
    end.

%% Dense twin of xa-air-ra-w-opnds (operand vids read in place, each added as xa-air-ra-wv-add does).
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_opnds(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_opnds(Opnds, Delta, Wm) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Wm;
        false ->
            Vid = al_at(al_car(Opnds), 1),
            case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < al_len(Wm))) of
                true -> xa_air_ra_wv_opnds(al_cdr(Opnds), Delta, i64_vec_set(Wm, Vid, al_wrap((al_at(Wm, Vid) + Delta))));
                false -> xa_air_ra_wv_opnds(al_cdr(Opnds), Delta, Wm)
            end
    end.

%% Dense twin of xa-air-ra-w-vids.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_vids(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_vids(Vids, Delta, Wm) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Wm;
        false -> xa_air_ra_wv_vids(al_cdr(Vids), Delta, xa_air_ra_wv_add(al_car(Vids), Delta, Wm))
    end.

%% Dense twin of xa-air-ra-w-ec-pairs.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_ec_pairs(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_ec_pairs(Pairs, Delta, Wm) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Wm;
        false ->
            P = al_car(Pairs),
            xa_air_ra_wv_ec_pairs(
                al_cdr(Pairs),
                Delta,
                xa_air_ra_wv_add(al_car(P), Delta, xa_air_ra_wv_add(al_cdr(P), Delta, Wm))
            )
    end.

%% Dense twin of xa-air-ra-w-ecs.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_ecs(any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_ecs(Ecs, Delta, Wm) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> Wm;
        false -> xa_air_ra_wv_ecs(al_cdr(Ecs), Delta, xa_air_ra_wv_ec_pairs(al_nth(1, al_car(Ecs)), Delta, Wm))
    end.

%% Dense twin of xa-air-ra-w-insts (uses and defs of each MIR instruction).
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_insts(any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_insts(Minsts, I, N, Bw, Wm) ->
    case (I >= N) of
        true -> Wm;
        false ->
            Mi = al_at(Minsts, I),
            xa_air_ra_wv_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                Bw,
                xa_air_ra_wv_opnds(al_at(Mi, 2), Bw, xa_air_ra_wv_opnds(al_at(Mi, 1), Bw, Wm))
            )
    end.

%% Dense twin of xa-air-ra-w-blks: the same sums (accumulation order is irrelevant) without a map update per operand.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_blks(any(), any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_blks(Ord, Blks, OrdPos, Backedges, HdrM, Wm) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Wm;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Bw = xa_air_ra_w_blk_bw(Blk, maps:get(Bid, OrdPos, nil), Backedges),
            Params = al_at(Blk, 3),
            Minsts = al_at(Blk, 4),
            xa_air_ra_wv_blks(
                al_cdr(Ord),
                Blks,
                OrdPos,
                Backedges,
                HdrM,
                xa_air_ra_wv_ecs(
                    al_at(Blk, 6),
                    Bw,
                    xa_air_ra_wv_insts(
                        Minsts,
                        0,
                        al_len(Minsts),
                        Bw,
                        xa_air_ra_wv_vids(
                            Params,
                            case ((is_list(Params) andalso Params =/= []) andalso maps:is_key(Bid, HdrM)) of
                                true -> al_wrap((2 * Bw));
                                false -> Bw
                            end,
                            Wm
                        )
                    )
                )
            )
    end.

%% Dense weight-vector length (one past the largest vreg id), or -1 when an id is not a non-negative fixnum or the ids
%% are too sparse to index densely (the map-based weights then apply).
xa_air_ra_w_dense_len(Vregs, I, N, Hi) ->
    case (I >= N) of
        true ->
            case (Hi > al_wrap((al_wrap((4 * N)) + 1024))) of
                true -> -1;
                false -> Hi
            end;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            case (is_number(Vid) andalso (Vid >= 0)) of
                true ->
                    xa_air_ra_w_dense_len(
                        Vregs,
                        al_wrap((I + 1)),
                        N,
                        case (Vid >= Hi) of
                            true -> al_wrap((Vid + 1));
                            false -> Hi
                        end
                    );
                false -> -1
            end
    end.

%% Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction: a dense vid-indexed vector
%% when the vreg ids of `vregs` allow it (the normal case), else a map.
xa_air_ra_compute_weights(Order, Blks, Vregs) ->
    OrdPos = xa_air_ra_ord_pos_loop(Order, 0, #{}),
    Ber = xa_air_ra_collect_backedges(Order, Blks, OrdPos, nil, #{}),
    N = case (is_tuple(Vregs) andalso element(1, Vregs) =:= al_vec) of
        true -> xa_air_ra_w_dense_len(Vregs, 0, al_len(Vregs), 0);
        false -> -1
    end,
    case (N < 0) of
        true -> xa_air_ra_w_blks(Order, Blks, OrdPos, al_car(Ber), al_cdr(Ber), #{});
        false -> xa_air_ra_wv_blks(Order, Blks, OrdPos, al_car(Ber), al_cdr(Ber), al_vec(lists:duplicate(N, 0)))
    end.

%% Reads the accumulated spill weight for `vid` from a dense weight vector or map, defaulting to 0 when no weight
%% table is active.
xa_air_ra_iv_weight(Vid, WeightM) ->
    case (WeightM =:= nil orelse WeightM =:= []) of
        true -> 0;
        false -> case (is_tuple(WeightM) andalso element(1, WeightM) =:= al_vec) of
            true -> case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < al_len(WeightM))) of
                true -> al_at(WeightM, Vid);
                false -> 0
            end;
            false -> W = maps:get(Vid, WeightM, nil),
            case (W =:= nil orelse W =:= []) of
                true -> 0;
                false -> W
            end
        end
    end.

%% Computes the smoothed spill-density `weight * 1024 / (16 + max(0, e - s))` (with block weights
%% 1/8/128/2048 for cold/depth0/depth1/depth2+) for linear-scan eviction decisions.
xa_air_ra_iv_density(Iv, WeightM) ->
    case (WeightM =:= nil orelse WeightM =:= []) of
        true -> 0;
        false ->
            W = xa_air_ra_iv_weight(al_at(Iv, 0), WeightM),
            case (W =< 0) of
                true -> 0;
                false ->
                    S = al_at(Iv, 2),
                    E = al_at(Iv, 3),
                    Span = case (E > S) of
                        true -> al_wrap((16 + al_wrap((E - S))));
                        false -> 16
                    end,
                    al_wrap(al_div(al_wrap((W * 1024)), Span))
            end
    end.

%% Binds `iv` to register index `i` (name `nm`) in `loc-map` and adds it, with its live ranges `rs`, to the register's
%% occupants (expired ones dropped; an unreferenced interval occupies nothing).
xa_air_ra_lx_assign(Iv, Rs, I, Nm, St) ->
    S = al_at(Iv, 2),
    Active = al_at(St, 1),
    Ar1 = case (S < 0) of
        true -> Active;
        false -> al_put(Active, I, al_cons([al_at(Iv, 3) | al_cons(Rs, Iv)], xa_air_ra_occ_live(al_at(Active, I), S, nil)))
    end,
    al_vec([
        al_put(al_at(St, 0), al_at(Iv, 0), Nm),
        Ar1,
        al_at(St, 2),
        al_at(St, 3),
        (al_at(St, 4) bor al_wrap((1 bsl (I band 63))))
    ]).

%% Density of the sole non-fixed conflict `ent` when spilling it is worthwhile, or -1 when
%% `ent` is nil, 'many, fixed, or too valuable to evict.
xa_air_ra_evict_one_w(Ent, E, IvW, WeightM) ->
    case ((not (is_list(Ent) andalso Ent =/= [])) orelse (not al_null(al_at(al_cdr(al_cdr(Ent)), 6)))) of
        true -> -1;
        false ->
            Oend = al_car(Ent),
            Ow = xa_air_ra_iv_density(al_cdr(al_cdr(Ent)), WeightM),
            case (((Oend > E) andalso (Ow =< IvW)) orelse (al_wrap((Ow * 2)) < IvW)) of
                true -> Ow;
                false -> -1
            end
    end.

%% Spill-density eviction heuristic: among unclobbered candidate registers where the interval conflicts with exactly one
%% non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties); -1
%% when none qualifies.
xa_air_ra_lx_find_evict(Cands, Active, Rs, S, Cm, E, IvW, WeightM, Best, BestW, BestEnd) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Best;
        false ->
            I = al_car(Cands),
            Ent = case ((Cm band al_wrap((1 bsl (I band 63)))) =:= 0) of
                true -> xa_air_ra_lx_conflict(al_at(Active, I), Rs, S, nil);
                false -> nil
            end,
            Ow = xa_air_ra_evict_one_w(Ent, E, IvW, WeightM),
            case ((Ow >= 0) andalso
                ((Best < 0) orelse (Ow < BestW) orelse ((Ow =:= BestW) andalso (al_car(Ent) > BestEnd)))) of
                true -> xa_air_ra_lx_find_evict(al_cdr(Cands), Active, Rs, S, Cm, E, IvW, WeightM, I, Ow, al_car(Ent));
                false -> xa_air_ra_lx_find_evict(al_cdr(Cands), Active, Rs, S, Cm, E, IvW, WeightM, Best, BestW, BestEnd)
            end
    end.

%% Spill weights of a linear-scan state, computed on first use from its lazy `(vec 'lazy order blks vregs)` marker
%% (most functions never evict, so they never pay for the weights); nil when the state carries no weights.
xa_air_ra_lx_weights(St) ->
    W = al_at(St, 3),
    case (is_tuple(W) andalso element(1, W) =:= al_vec) of
        true ->
            xa_air_ra_compute_weights(
                al_at(W, 1),
                al_at(W, 2),
                case (al_len(W) > 3) of
                    true -> al_at(W, 3);
                    false -> nil
                end
            );
        false -> W
    end.

%% The state with its weight slot holding the materialized spill weight map.
xa_air_ra_lx_with_weights(St, Wm) ->
    case (Wm =:= al_at(St, 3)) of
        true -> St;
        false -> al_put(St, 3, Wm)
    end.

%% Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`.
xa_air_ra_iv_pref(Iv) ->
    al_at(Iv, 10).

%% Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees.
xa_air_ra_vid_rep(Vregs, Vid) ->
    case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < al_len(Vregs))) of
        true ->
            Vr = al_at(Vregs, Vid),
            case (al_at(Vr, 0) =:= Vid) of
                true -> al_at(Vr, 2);
                false -> nil
            end;
        false -> nil
    end.

%% Maps entry-block parameter vregs to their incoming registers: GPR-class params take the target's integer
%% argument registers in order, FP/SIMD params the first 8 FP registers (the backends' entry ABI split).
%% A parameter whose representation is unknown stops the mapping (no guesses past it).
xa_air_ra_param_prefs(Params, Vregs, Target, Gidx, Fidx, M) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> M;
        false ->
            Vid = al_car(Params),
            Rep = xa_air_ra_vid_rep(Vregs, Vid),
            case (Rep =:= nil orelse Rep =:= []) of
                true -> M;
                false ->
                    Rk = xa_air_ra_rep_kind(Rep),
                    FpP = ((Rk =:= fp) orelse (Rk =:= simd)),
                    Args = xa_air_ra_tgt_args(Target),
                    Reg = case al_truthy(FpP) of
                        true -> case (Fidx < 8) of
                            true -> al_nth(Fidx, xa_air_ra_tgt_fp(Target));
                            false -> nil
                        end;
                        false -> case (Gidx < xa_list_len(Args)) of
                            true -> al_nth(Gidx, Args);
                            false -> nil
                        end
                    end,
                    xa_air_ra_param_prefs(
                        al_cdr(Params),
                        Vregs,
                        Target,
                        case al_truthy(FpP) of
                            true -> Gidx;
                            false -> al_wrap((Gidx + 1))
                        end,
                        case al_truthy(FpP) of
                            true -> al_wrap((Fidx + 1));
                            false -> Fidx
                        end,
                        case (Reg =:= nil orelse Reg =:= []) of
                            true -> M;
                            false -> al_put(M, Vid, Reg)
                        end
                    )
            end
    end.

%% Stores a soft register preference in slot 10 of the intervals in pref-m, copying only the list prefix
%% up to the last annotated interval (left counts the preferences still to place).
xa_air_ra_add_prefs(Ivs, PrefM, Left, Acc) ->
    case ((Ivs =:= nil orelse Ivs =:= []) orelse (Left =< 0)) of
        true -> xa_rev_prepend(Acc, Ivs);
        false ->
            Iv = al_car(Ivs),
            P = maps:get(al_at(Iv, 0), PrefM, nil),
            case (P =:= nil orelse P =:= []) of
                true -> xa_air_ra_add_prefs(al_cdr(Ivs), PrefM, Left, al_cons(Iv, Acc));
                false -> xa_air_ra_add_prefs(al_cdr(Ivs), PrefM, al_wrap((Left - 1)), al_cons(al_put(Iv, 10, P), Acc))
            end
    end.

%% Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
xa_air_ra_prefer_entry_params(Ivs, Mfn, Target) ->
    Blks = al_at(Mfn, 3),
    Params = case (al_len(Blks) > 0) of
        true -> al_at(al_at(Blks, 0), 3);
        false -> nil
    end,
    PrefM = case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false -> xa_air_ra_param_prefs(Params, al_at(Mfn, 2), Target, 0, 0, #{})
    end,
    case ((PrefM =:= nil orelse PrefM =:= []) orelse (al_len(PrefM) =:= 0)) of
        true -> Ivs;
        false -> xa_air_ra_add_prefs(Ivs, PrefM, al_len(PrefM), nil)
    end.

%% Copy-coalescing register hint (index) for `iv`: among the registers of its edge-copy partners (the sources copied
%% into this block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most
%% partners (each partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1
%% never meets the parameter's ranges); -1 when none qualifies.
xa_air_ra_lx_partner(Iv, Cmask, Active, Rs, S, Cm, LocMap, IdxM) ->
    Ein = xa_air_ra_iv_ein(Iv),
    Eout = xa_air_ra_iv_eout(Iv),
    case ((Ein =:= nil orelse Ein =:= []) andalso (Eout =:= nil orelse Eout =:= [])) of
        true -> -1;
        false ->
            Locs = case (Eout =:= nil orelse Eout =:= []) of
                true -> xa_air_ra_lx_partner_idxs(Ein, LocMap, IdxM, nil);
                false ->
                    xa_air_ra_lx_partner_idxs(
                        Eout,
                        LocMap,
                        IdxM,
                        case (Ein =:= nil orelse Ein =:= []) of
                            true -> nil;
                            false -> xa_air_ra_lx_partner_idxs(Ein, LocMap, IdxM, nil)
                        end
                    )
            end,
            case (Locs =:= nil orelse Locs =:= []) of
                true -> -1;
                false ->
                    Eligible = xa_air_ra_bm_andnot(Cmask, Cm),
                    case (Eligible =:= 0) of
                        true -> -1;
                        false -> case al_null(al_cdr(Locs)) of
                            true -> I = al_car(Locs),
                            case ((not ((Eligible band al_wrap((1 bsl (I band 63)))) =:= 0)) andalso
                                al_truthy(xa_air_ra_lx_fits_p(al_at(Active, I), Rs, S))) of
                                true -> I;
                                false -> -1
                            end;
                            false -> Counts = case al_null(al_nth(8, Locs)) of
                                true -> Locs;
                                false ->
                                    A = al_vec(lists:duplicate(al_len(Active), 0)),
                                    xa_air_ra_lx_partner_hist(Locs, A)
                            end,
                            xa_air_ra_lx_partner_best(lists:reverse(Locs), Counts, Eligible, Active, Rs, S, -1, 0)
                        end
                    end
            end
    end.

%% Prepends the register indices of the partners `ps` held in registers to `acc`.
xa_air_ra_lx_partner_idxs(Ps, LocMap, IdxM, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            L = maps:get(al_car(Ps), LocMap, nil),
            I = case is_list(L) of
                true -> maps:get(L, IdxM, nil);
                false -> nil
            end,
            xa_air_ra_lx_partner_idxs(
                al_cdr(Ps),
                LocMap,
                IdxM,
                case (I =:= nil orelse I =:= []) of
                    true -> Acc;
                    false -> al_cons(I, Acc)
                end
            )
    end.

%% Number of occurrences of register index `x` in a short partner list.
xa_air_ra_lx_count_eq(X, Xs, K) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> K;
        false -> case (X =:= al_car(Xs)) of
            true -> xa_air_ra_lx_count_eq(X, al_cdr(Xs), al_wrap((K + 1)));
            false -> xa_air_ra_lx_count_eq(X, al_cdr(Xs), K)
        end
    end.

%% Count a large fan-in once in a dense register-indexed histogram. The vector is unique while building it.
% local
% !unique: Counts: !i64-vec, -> !i64-vec
% -spec xa_air_ra_lx_partner_hist(any(), list(integer())) -> list(integer()).
xa_air_ra_lx_partner_hist(Ps, Counts) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Counts;
        false ->
            I = al_car(Ps),
            N = al_at(Counts, I),
            xa_air_ra_lx_partner_hist(al_cdr(Ps), i64_vec_set(Counts, I, al_wrap((N + 1))))
    end.

%% Visit only the first occurrence of each eligible register. A strict count comparison preserves
%% the original edge order as the tie breaker, including when some candidate registers do not fit.
xa_air_ra_lx_partner_best(Ps, All, Eligible, Active, Rs, S, Best, BestK) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Eligible =:= 0)) of
        true -> Best;
        false ->
            I = al_car(Ps),
            Bit = al_wrap((1 bsl (I band 63))),
            case ((Eligible band Bit) =:= 0) of
                true -> xa_air_ra_lx_partner_best(al_cdr(Ps), All, Eligible, Active, Rs, S, Best, BestK);
                false ->
                    K = case (is_list(All) andalso All =/= []) of
                        true -> xa_air_ra_lx_count_eq(I, All, 0);
                        false -> al_at(All, I)
                    end,
                    RestMask = al_wrap((Eligible - Bit)),
                    case ((K > BestK) andalso al_truthy(xa_air_ra_lx_fits_p(al_at(Active, I), Rs, S))) of
                        true -> xa_air_ra_lx_partner_best(al_cdr(Ps), All, RestMask, Active, Rs, S, I, K);
                        false -> xa_air_ra_lx_partner_best(al_cdr(Ps), All, RestMask, Active, Rs, S, Best, BestK)
                    end
            end
    end.

%% Linear-scan context `(vec target clob-map allow-gc-p allow-raw-root-p names idx-map pools pool-masks csp-v pos-mask
%% caller-mask softv)`: the register numbering of `target`, the clobber structure's call/default-safepoint vector, its
%% explicit clobbers as position -> register mask (nil when none, or when `masks-p`: every record carries its clobber
%% mask) and its soft fixed-operand uses by register index (nil when none).
xa_air_ra_lx_context(Target, ClobMap, AllowGcP, AllowRawRootP, MasksP) ->
    Names = xa_air_ra_tgt_reg_names(Target),
    IdxM = xa_air_ra_tgt_reg_idx_map(Target),
    ExpM = al_at(ClobMap, 2),
    SoftM = case (al_len(ClobMap) > 3) of
        true -> al_at(ClobMap, 3);
        false -> nil
    end,
    al_vec([
        Target,
        ClobMap,
        AllowGcP,
        AllowRawRootP,
        Names,
        IdxM,
        xa_air_ra_tgt_idx_pools_vec(Target),
        xa_air_ra_tgt_pool_mask_vec(Target),
        al_at(ClobMap, 1),
        case (al_truthy(MasksP) orelse (al_len(ExpM) =:= 0)) of
            true -> nil;
            false -> xa_air_ra_lx_pos_masks(maps:keys(ExpM), ExpM, IdxM, #{})
        end,
        xa_air_ra_tgt_caller_mask(Target),
        case ((SoftM =:= nil orelse SoftM =:= []) orelse (al_len(SoftM) =:= 0)) of
            true -> nil;
            false -> xa_air_ra_lx_soft_vec(0, al_len(Names), Names, SoftM, nil)
        end
    ]).

%% Adds the register bit of every numbered register in `regs` at each of its explicit clobber positions (`exp-m`:
%% register -> ascending position vector) to the position -> register mask map `m`.
xa_air_ra_lx_pos_masks(Regs, ExpM, IdxM, M) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> M;
        false ->
            I = maps:get(al_car(Regs), IdxM, nil),
            xa_air_ra_lx_pos_masks(
                al_cdr(Regs),
                ExpM,
                IdxM,
                case (I =:= nil orelse I =:= []) of
                    true -> M;
                    false -> xa_air_ra_lx_pos_masks_v(maps:get(al_car(Regs), ExpM, nil), 0, al_wrap((1 bsl (I band 63))), M)
                end
            )
    end.

%% Adds register bit `bit` at every position of vector `v` from index `k`.
xa_air_ra_lx_pos_masks_v(V, K, Bit, M) ->
    case (K >= al_len(V)) of
        true -> M;
        false ->
            P = al_at(V, K),
            C = maps:get(P, M, nil),
            xa_air_ra_lx_pos_masks_v(
                V,
                al_wrap((K + 1)),
                Bit,
                al_put(M, P, case (C =:= nil orelse C =:= []) of
                    true -> Bit;
                    false -> (C bor Bit)
                end)
            )
    end.

%% Vector of the soft fixed-operand `(pos . vid)` lists by register index (registers `names[i..n)`).
xa_air_ra_lx_soft_vec(I, N, Names, SoftM, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_lx_soft_vec(
                al_wrap((I + 1)),
                N,
                Names,
                SoftM,
                al_cons(maps:get(al_at(Names, I), SoftM, nil), Acc)
            )
    end.

%% Fixnum mask of the registers clobbered where `iv` is live across an instruction: its hole-aware crossed positions
%% against the calls and default safepoints (every caller-saved register) and the explicit per-position clobbers; a
%% span-only record (xp = `span`) falls back to the per-register span test.
xa_air_ra_lx_clob_mask(Iv, Cx) ->
    Xp = xa_air_ra_iv_xp(Iv),
    case (al_len(Iv) > 16) of
        true -> al_at(Iv, 16);
        false -> case (Xp =:= nil orelse Xp =:= []) of
            true -> 0;
            false -> case (Xp =:= span) of
                true -> xa_air_ra_lx_span_mask(Iv, al_at(Cx, 1), al_at(Cx, 4), 0, 0);
                false -> xa_air_ra_lx_xp_mask(Xp, al_at(Cx, 8), al_at(Cx, 9), al_at(Cx, 10), 0)
            end
        end
    end.

%% Clobber mask over ascending crossed positions `xp` (`csp-v`: call/default-safepoint positions clobbering the caller
%% mask `caller`; `pos-mask`: explicit clobbers by position, or nil).
xa_air_ra_lx_xp_mask(Xp, CspV, PosMask, Caller, Acc) ->
    case (Xp =:= nil orelse Xp =:= []) of
        true -> Acc;
        false ->
            P = al_car(Xp),
            A1 = case al_truthy(xa_air_ra_vec_has_p(CspV, P)) of
                true -> (Acc bor Caller);
                false -> Acc
            end,
            Pm = case (PosMask =:= nil orelse PosMask =:= []) of
                true -> nil;
                false -> maps:get(P, PosMask, nil)
            end,
            xa_air_ra_lx_xp_mask(
                al_cdr(Xp),
                CspV,
                PosMask,
                Caller,
                case (Pm =:= nil orelse Pm =:= []) of
                    true -> A1;
                    false -> (A1 bor Pm)
                end
            )
    end.

%% Span-only clobber mask: bit i is set when xa-air-ra-reg-clobbered-p holds for register `names[i]` over the span.
xa_air_ra_lx_span_mask(Iv, ClobMap, Names, I, Acc) ->
    case (I >= al_len(Names)) of
        true -> Acc;
        false ->
            xa_air_ra_lx_span_mask(
                Iv,
                ClobMap,
                Names,
                al_wrap((I + 1)),
                case al_truthy(xa_air_ra_reg_clobbered_p(al_at(Names, I), al_at(Iv, 2), al_at(Iv, 3), ClobMap)) of
                    true -> (Acc bor al_wrap((1 bsl (I band 63))));
                    false -> Acc
                end
            )
    end.

%% Candidate pool number of an interval (nil: spill), indexing the target's pool vectors: 0 val crossing, 1 val, 2/3
%% raw crossing (without/with the root registers), 4/5 raw (without/with the root registers), 6 fp crossing, 7 fp,
%% 8 simd; must-spill intervals and SIMD values crossing a call or safepoint get none. Raw values crossing a call or
%% safepoint never use scratch or fp; `allow-raw-root-p` (no safepoints, no staging) unlocks the root registers.
xa_air_ra_lx_cand_code(Iv, AllowRawRootP) ->
    case al_truthy(al_at(Iv, 9)) of
        true -> nil;
        false ->
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            ProtectedP = case al_at(Iv, 4) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_at(Iv, 5)
            end,
            case (Rk =:= val) of
                true -> case al_truthy(ProtectedP) of
                    true -> 0;
                    false -> 1
                end;
                false -> case (Rk =:= 'raw-int') of
                    true -> case al_truthy(ProtectedP) of
                        true -> case al_truthy(AllowRawRootP) of
                            true -> 3;
                            false -> 2
                        end;
                        false -> case al_truthy(AllowRawRootP) of
                            true -> 5;
                            false -> 4
                        end
                    end;
                    false -> case (Rk =:= fp) of
                        true -> case al_truthy(ProtectedP) of
                            true -> 6;
                            false -> 7
                        end;
                        false -> case (Rk =:= simd) of
                            true -> case al_truthy(ProtectedP) of
                                true -> nil;
                                false -> 8
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Register index of name `r` when it is a candidate (mask `cmask`), else -1.
xa_air_ra_lx_cand_idx(R, IdxM, Cmask) ->
    case (R =:= nil orelse R =:= []) of
        true -> -1;
        false ->
            I = maps:get(R, IdxM, nil),
            case ((not (I =:= nil orelse I =:= [])) andalso
                (not ((Cmask band al_wrap((1 bsl (I band 63)))) =:= 0))) of
                true -> I;
                false -> -1
            end
    end.

%% Evicts for `iv` into register index `ev` (xa-air-ra-lx-evict-and-take), spilling `iv` when `ev` is -1 or the eviction
%% is refused.
xa_air_ra_lx_evict_or_spill(Iv, Rs, Ev, Cx, St) ->
    case (Ev < 0) of
        true -> xa_air_ra_ls_spill_iv(Iv, St);
        false ->
            R = xa_air_ra_lx_evict_and_take(Iv, Rs, Ev, al_at(al_at(Cx, 4), Ev), St),
            case (R =:= nil orelse R =:= []) of
                true -> xa_air_ra_ls_spill_iv(Iv, St);
                false -> R
            end
    end.

%% Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, edge-copy partners, entry-parameter
%% preferences, free registers and density eviction, in that order.
xa_air_ra_ls_step(Iv, Cx, St) ->
    S = al_at(Iv, 2),
    Code = xa_air_ra_lx_cand_code(Iv, al_at(Cx, 3)),
    Cands = case (Code =:= nil orelse Code =:= []) of
        true -> nil;
        false -> al_at(al_at(Cx, 6), Code)
    end,
    case (Cands =:= nil orelse Cands =:= []) of
        true -> xa_air_ra_ls_spill_iv(Iv, St);
        false -> case (S < 0) of
            true -> xa_air_ra_lx_assign(Iv, nil, al_car(Cands), al_at(al_at(Cx, 4), al_car(Cands)), St);
            false -> xa_air_ra_lx_step_live(Iv, S, Cands, al_at(al_at(Cx, 7), Code), Cx, St)
        end
    end.

%% ls-step for a referenced interval with candidate index list `cands` (mask `cmask`): the fixed hint first.
xa_air_ra_lx_step_live(Iv, S, Cands, Cmask, Cx, St) ->
    E = al_at(Iv, 3),
    Rs = xa_air_ra_iv_ranges(Iv),
    Cm = xa_air_ra_lx_clob_mask(Iv, Cx),
    Active = al_at(St, 1),
    Names = al_at(Cx, 4),
    Fi = xa_air_ra_lx_cand_idx(al_at(Iv, 6), al_at(Cx, 5), Cmask),
    case ((Fi >= 0) andalso ((Cm band al_wrap((1 bsl (Fi band 63)))) =:= 0)) of
        true ->
            case al_truthy(xa_air_ra_lx_fits_p(al_at(Active, Fi), Rs, S)) of
                true -> xa_air_ra_lx_assign(Iv, Rs, Fi, al_at(Names, Fi), St);
                false ->
                    Alt = xa_air_ra_lx_pick_free(Cands, Active, Rs, S, Cm, al_at(Cx, 11), al_at(Iv, 0)),
                    case (Alt >= 0) of
                        true -> xa_air_ra_lx_assign(Iv, Rs, Alt, al_at(Names, Alt), St);
                        false ->
                            Wm = xa_air_ra_lx_weights(St),
                            St1 = xa_air_ra_lx_with_weights(St, Wm),
                            IvW = xa_air_ra_iv_density(Iv, Wm),
                            Fconf = xa_air_ra_lx_conflict(al_at(Active, Fi), Rs, S, nil),
                            Ev = case (xa_air_ra_evict_one_w(Fconf, E, IvW, Wm) >= 0) of
                                true -> Fi;
                                false -> xa_air_ra_lx_find_evict(Cands, Active, Rs, S, Cm, E, IvW, Wm, -1, 0, -1)
                            end,
                            xa_air_ra_lx_evict_or_spill(Iv, Rs, Ev, Cx, St1)
                    end
            end;
        false -> xa_air_ra_lx_step_hints(Iv, S, E, Rs, Cm, Cands, Cmask, Cx, St)
    end.

%% Hint tiers after the fixed hint: the tied source's register (a pure copy may also share it), then the secondary tie's
%% (x86-64 commutative ops), then xa-air-ra-lx-step-rest.
xa_air_ra_lx_step_hints(Iv, S, E, Rs, Cm, Cands, Cmask, Cx, St) ->
    Active = al_at(St, 1),
    LocMap = al_at(St, 0),
    Names = al_at(Cx, 4),
    IdxM = al_at(Cx, 5),
    Tied = al_at(Iv, 7),
    Tloc = case (Tied =:= nil orelse Tied =:= []) of
        true -> nil;
        false -> maps:get(Tied, LocMap, nil)
    end,
    Ti = case is_list(Tloc) of
        true -> xa_air_ra_lx_cand_idx(Tloc, IdxM, Cmask);
        false -> -1
    end,
    case ((Ti >= 0) andalso
        ((Cm band al_wrap((1 bsl (Ti band 63)))) =:= 0) andalso
        al_truthy(begin
            Tocc = al_at(Active, Ti),
            case xa_air_ra_lx_fits_p(Tocc, Rs, S) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_ra_lx_copy_fits_p(Tocc, Iv, Rs, S)
            end
        end)) of
        true -> xa_air_ra_lx_assign(Iv, Rs, Ti, al_at(Names, Ti), St);
        false ->
            T2 = xa_air_ra_iv_tied2(Iv),
            T2loc = case (T2 =:= nil orelse T2 =:= []) of
                true -> nil;
                false -> maps:get(T2, LocMap, nil)
            end,
            T2i = case is_list(T2loc) of
                true -> xa_air_ra_lx_cand_idx(T2loc, IdxM, Cmask);
                false -> -1
            end,
            case ((T2i >= 0) andalso
                ((Cm band al_wrap((1 bsl (T2i band 63)))) =:= 0) andalso
                al_truthy(xa_air_ra_lx_fits_p(al_at(Active, T2i), Rs, S))) of
                true -> xa_air_ra_lx_assign(Iv, Rs, T2i, al_at(Names, T2i), St);
                false -> xa_air_ra_lx_step_rest(Iv, S, E, Rs, Cm, Cands, Cmask, Cx, St)
            end
    end.

%% Hint tiers after the ties: an edge-copy partner's register, the entry-parameter preference, then a free candidate,
%% else density eviction or a spill.
xa_air_ra_lx_step_rest(Iv, S, E, Rs, Cm, Cands, Cmask, Cx, St) ->
    Active = al_at(St, 1),
    Names = al_at(Cx, 4),
    IdxM = al_at(Cx, 5),
    Pp = xa_air_ra_lx_partner(Iv, Cmask, Active, Rs, S, Cm, al_at(St, 0), IdxM),
    case (Pp >= 0) of
        true -> xa_air_ra_lx_assign(Iv, Rs, Pp, al_at(Names, Pp), St);
        false ->
            Pf = xa_air_ra_lx_cand_idx(al_at(Iv, 10), IdxM, Cmask),
            case ((Pf >= 0) andalso
                ((Cm band al_wrap((1 bsl (Pf band 63)))) =:= 0) andalso
                al_truthy(xa_air_ra_lx_fits_p(al_at(Active, Pf), Rs, S))) of
                true -> xa_air_ra_lx_assign(Iv, Rs, Pf, al_at(Names, Pf), St);
                false ->
                    R = xa_air_ra_lx_pick_free(Cands, Active, Rs, S, Cm, al_at(Cx, 11), al_at(Iv, 0)),
                    case (R >= 0) of
                        true -> xa_air_ra_lx_assign(Iv, Rs, R, al_at(Names, R), St);
                        false ->
                            Wm = xa_air_ra_lx_weights(St),
                            St1 = xa_air_ra_lx_with_weights(St, Wm),
                            IvW = xa_air_ra_iv_density(Iv, Wm),
                            Ev = xa_air_ra_lx_find_evict(Cands, Active, Rs, S, Cm, E, IvW, Wm, -1, 0, -1),
                            xa_air_ra_lx_evict_or_spill(Iv, Rs, Ev, Cx, St1)
                    end
            end
    end.

%% Drives the linear-scan allocator across all intervals sorted by start position.
xa_air_ra_ls_loop(SortedIvs, Cx, St) ->
    case (SortedIvs =:= nil orelse SortedIvs =:= []) of
        true -> St;
        false -> xa_air_ra_ls_loop(al_cdr(SortedIvs), Cx, xa_air_ra_ls_step(al_car(SortedIvs), Cx, St))
    end.

%% Initial linear-scan state for `target` (one empty occupancy list per numbered register) with weight slot `wst`.
xa_air_ra_lx_init_st(Target, Wst) ->
    al_vec([
        #{},
        xa_air_list_to_vec(xa_air_ra_lx_nils(al_len(xa_air_ra_tgt_reg_names(Target)), nil)),
        nil,
        Wst,
        0
    ]).

%% A list of `n` nils.
xa_air_ra_lx_nils(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_ra_lx_nils(al_wrap((N - 1)), al_cons(nil, Acc))
    end.

%% Collects the set of all physical registers actually assigned to at least one vreg.
% -spec xa_air_ra_collect_used_regs_map(list(), integer(), integer(), map(), xa_air_ra_str_set()) -> xa_air_ra_str_set().
xa_air_ra_collect_used_regs_map(Vregs, I, N, LocMap, UsedM) ->
    case (I >= N) of
        true -> UsedM;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            Loc = maps:get(Vid, LocMap, nil),
            case is_list(Loc) of
                true -> xa_air_ra_collect_used_regs_map(Vregs, al_wrap((I + 1)), N, LocMap, al_put(UsedM, Loc, true));
                false -> xa_air_ra_collect_used_regs_map(Vregs, al_wrap((I + 1)), N, LocMap, UsedM)
            end
    end.

%% Filters a target callee-saved register list down to registers used by the allocation, preserving canonical ABI order.
% -spec xa_air_ra_filter_ordered_used(xa_air_ra_reg_list(), xa_air_ra_str_set(), xa_air_ra_reg_list()) -> xa_air_ra_reg_list().
xa_air_ra_filter_ordered_used(Regs, UsedM, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = al_car(Regs),
            case maps:is_key(R, UsedM) of
                true -> xa_air_ra_filter_ordered_used(al_cdr(Regs), UsedM, al_cons(R, Acc));
                false -> xa_air_ra_filter_ordered_used(al_cdr(Regs), UsedM, Acc)
            end
    end.

%% Shifts spilled `(gc-slot i)` indices up by `k` to reserve low GC slots `0..k-1` for callee-saved root registers.
xa_air_ra_offset_gc_loc_map(Vregs, I, N, K, LocMap, AccM, AccList) ->
    case (I >= N) of
        true -> al_cons(AccM, xa_air_list_to_vec(lists:reverse(AccList)));
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            Loc = maps:get(Vid, LocMap, nil),
            Nloc = case ((K > 0) andalso al_truthy(xa_air_ra_gc_slot_p(Loc))) of
                true -> ['gc-slot', al_wrap((K + al_nth(1, Loc)))];
                false -> Loc
            end,
            xa_air_ra_offset_gc_loc_map(
                Vregs,
                al_wrap((I + 1)),
                N,
                K,
                LocMap,
                al_put(AccM, Vid, Nloc),
                al_cons(Nloc, AccList)
            )
    end.

%% Post-allocation constraint-lowering pass over every minst (shared by BOTH allocate and allocate-fast!):
%% - Pre-inst: (use vid (fixed preg)) where loc != preg -> (ipos, vid, 'fixup-in, preg, loc, in-fl-pre, 'mov-noflags)
%% - Pre-inst: (use vid any/...) where loc is a slot -> (ipos, vid, 'reload, 'scratch-tmp, loc, in-fl-pre, 'mov-noflags)
%% - Pre-inst: (def dvid (tied use-idx)) where loc(dvid) != loc(uvid) -> (ipos, dvid, 'tied-copy, loc(dvid), loc(uvid), in-fl-pre, 'mov-noflags)
%% - Post-inst: (def dvid (fixed preg)) where loc != preg -> (dpos, dvid, 'fixup-out, loc, preg, in-fl-post, 'mov-noflags)
%% - Post-inst: (def dvid non-fixed) where loc is a slot -> (dpos, dvid, 'spill, loc, 'scratch-tmp, in-fl-post, 'mov-noflags)
xa_air_ra_lower_uses(Uses, Ipos, LocMap, InFlPre, Acc) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Acc;
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            Loc = maps:get(Vid, LocMap, nil),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> Preg = al_nth(1, Con),
                case (Loc =:= Preg) of
                    true -> xa_air_ra_lower_uses(al_cdr(Uses), Ipos, LocMap, InFlPre, Acc);
                    false ->
                        xa_air_ra_lower_uses(
                            al_cdr(Uses),
                            Ipos,
                            LocMap,
                            InFlPre,
                            al_cons([Ipos, Vid, 'fixup-in', Preg, Loc, InFlPre, 'mov-noflags'], Acc)
                        )
                end;
                false -> case al_truthy(xa_air_ra_any_slot_p(Loc)) of
                    true -> xa_air_ra_lower_uses(
                        al_cdr(Uses),
                        Ipos,
                        LocMap,
                        InFlPre,
                        al_cons([Ipos, Vid, reload, 'scratch-tmp', Loc, InFlPre, 'mov-noflags'], Acc)
                    );
                    false -> xa_air_ra_lower_uses(al_cdr(Uses), Ipos, LocMap, InFlPre, Acc)
                end
            end
    end.

%% Emits pre-inst `tied-copy` moves and post-inst `fixup-out`/`spill` moves for each instruction's def operands.
xa_air_ra_lower_defs(Defs, Uses, Ipos, LocMap, FrCur, InFlPre, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Dvid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Dloc = maps:get(Dvid, LocMap, nil),
            InFlPost = xa_air_ra_in_flag_post_sorted_p(Dpos, FrCur),
            Acc1 = case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= tied) andalso al_pairp(al_cdr(Con))) of
                true ->
                    Uidx = al_nth(1, Con),
                    case (is_number(Uidx) andalso (Uidx >= 0) andalso (Uidx < xa_list_len(Uses))) of
                        true ->
                            Uvid = al_at(al_nth(Uidx, Uses), 1),
                            Uloc = maps:get(Uvid, LocMap, nil),
                            case (Dloc =:= Uloc) of
                                true -> Acc;
                                false -> al_cons([Ipos, Dvid, 'tied-copy', Dloc, Uloc, InFlPre, 'mov-noflags'], Acc)
                            end;
                        false -> Acc
                    end;
                false -> Acc
            end,
            Acc2 = case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> Preg = al_nth(1, Con),
                case (Dloc =:= Preg) of
                    true -> Acc1;
                    false -> al_cons([Dpos, Dvid, 'fixup-out', Dloc, Preg, InFlPost, 'mov-noflags'], Acc1)
                end;
                false -> case al_truthy(xa_air_ra_any_slot_p(Dloc)) of
                    true -> al_cons([Dpos, Dvid, spill, Dloc, 'scratch-tmp', InFlPost, 'mov-noflags'], Acc1);
                    false -> Acc1
                end
            end,
            xa_air_ra_lower_defs(al_cdr(Defs), Uses, Ipos, LocMap, FrCur, InFlPre, Acc2)
    end.

%% Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness.
xa_air_ra_lower_insts(Minsts, I, N, Bstart, LocMap, FrCur, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, FrCur);
        false ->
            Ipos = al_wrap((Bstart + al_wrap((2 * al_wrap((I + 1)))))),
            FrCur1 = xa_air_ra_advance_fr(Ipos, FrCur),
            Mi = al_at(Minsts, I),
            Uses = al_at(Mi, 1),
            Defs = al_at(Mi, 2),
            InFlPre = xa_air_ra_in_flag_pre_sorted_p(Ipos, FrCur1),
            _Th1 = Acc,
            _Th2 = xa_air_ra_lower_uses(Uses, Ipos, LocMap, InFlPre, _Th1),
            _Th3 = xa_air_ra_lower_defs(Defs, Uses, Ipos, LocMap, FrCur1, InFlPre, _Th2),
            xa_air_ra_lower_insts(Minsts, al_wrap((I + 1)), N, Bstart, LocMap, FrCur1, _Th3)
    end.

%% Runs the post-allocation constraint-lowering pass across all blocks in RPO order.
xa_air_ra_lower_constraints_blks(Blks, Ord, BlkSpans, LocMap, FrCur, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Bstart = al_car(maps:get(Bid, BlkSpans, nil)),
            Minsts = al_at(Blk, 4),
            Ir = xa_air_ra_lower_insts(Minsts, 0, al_len(Minsts), Bstart, LocMap, FrCur, Acc),
            xa_air_ra_lower_constraints_blks(Blks, al_cdr(Ord), BlkSpans, LocMap, al_cdr(Ir), al_car(Ir))
    end.

%% Segregate 16-byte SIMD slots on 16-byte boundaries before 8-byte scalar slots
xa_air_ra_raw_layout_stats(I, RawNext, RawSizes, N16, N8) ->
    case (I >= RawNext) of
        true -> al_cons(N16, N8);
        false ->
            Sz0 = maps:get(I, RawSizes, nil),
            Sz = case (Sz0 =:= nil orelse Sz0 =:= []) of
                true -> 8;
                false -> Sz0
            end,
            case (Sz > 8) of
                true -> xa_air_ra_raw_layout_stats(al_wrap((I + 1)), RawNext, RawSizes, al_wrap((N16 + 1)), N8);
                false -> xa_air_ra_raw_layout_stats(al_wrap((I + 1)), RawNext, RawSizes, N16, al_wrap((N8 + 1)))
            end
    end.

%% Pairs each saved GC root register with its dedicated low GC slot index `0..k-1`.
xa_air_ra_mk_saved_root_slots(Roots, Idx, Acc) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_mk_saved_root_slots(
                al_cdr(Roots),
                al_wrap((Idx + 1)),
                al_cons(al_cons(Idx, al_car(Roots)), Acc)
            )
    end.

%% Region-based arena-exit scrub plan:
%% - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (inside one of their live ranges) (NEVER res-vids!)
%% - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
%%               not live across ae-pos.
xa_air_ra_live_across_ae_locs(Ivs, AePos, LocMap, AccM) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> AccM;
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            S = al_at(Iv, 2),
            LiveP = case (S >= 0) of
                true ->
                    case (S < AePos) of
                        true ->
                            xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(Iv), AePos);
                        false -> nil
                    end;
                false -> nil
            end,
            case (al_truthy(LiveP) andalso (Rk =:= val)) of
                true ->
                    Loc = maps:get(Vid, LocMap, nil),
                    case (not (Loc =:= nil orelse Loc =:= [])) of
                        true -> xa_air_ra_live_across_ae_locs(al_cdr(Ivs), AePos, LocMap, al_put(AccM, Loc, true));
                        false -> xa_air_ra_live_across_ae_locs(al_cdr(Ivs), AePos, LocMap, AccM)
                    end;
                false -> xa_air_ra_live_across_ae_locs(al_cdr(Ivs), AePos, LocMap, AccM)
            end
    end.

%% Collects GC slots and root registers holding dead `val` vregs born in `closing-rid` that must be zeroed at arena exit.
xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, Seen, Acc) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            AbRid = al_at(Iv, 8),
            MatchesRegion = ((not (AbRid =:= nil orelse AbRid =:= [])) andalso
                ((ClosingRid =:= nil orelse ClosingRid =:= []) orelse (AbRid =:= ClosingRid))),
            case (al_truthy(MatchesRegion) andalso
                (Rk =:= val) andalso
                (not al_truthy(xa_air_ra_in_list_p(Vid, ResVids)))) of
                true ->
                    Loc = maps:get(Vid, LocMap, nil),
                    case (Loc =:= nil orelse Loc =:= []) of
                        true -> xa_air_ra_scrub_locs_for_ae(al_cdr(Ivs), ClosingRid, ResVids, LiveLocs, LocMap, Target, Seen, Acc);
                        false ->
                            Scrubbable = case xa_air_ra_gc_slot_p(Loc) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case is_list(Loc) of true -> xa_air_ra_tgt_is_root_p(Target, Loc); false -> nil end
                            end,
                            case (al_truthy(Scrubbable) andalso
                                (not maps:is_key(Loc, LiveLocs)) andalso
                                (not maps:is_key(Loc, Seen))) of
                                true ->
                                    xa_air_ra_scrub_locs_for_ae(
                                        al_cdr(Ivs),
                                        ClosingRid,
                                        ResVids,
                                        LiveLocs,
                                        LocMap,
                                        Target,
                                        al_put(Seen, Loc, true),
                                        al_cons(Loc, Acc)
                                    );
                                false -> xa_air_ra_scrub_locs_for_ae(al_cdr(Ivs), ClosingRid, ResVids, LiveLocs, LocMap, Target, Seen, Acc)
                            end
                    end;
                false -> xa_air_ra_scrub_locs_for_ae(al_cdr(Ivs), ClosingRid, ResVids, LiveLocs, LocMap, Target, Seen, Acc)
            end
    end.

%% Builds the `(ae-pos scrub-locs)` scrub plan for every `h.arena.exit` instruction in the function.
xa_air_ra_build_scrub_plan(AeList, Ivs, LocMap, Target, Acc) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ae = al_car(AeList),
            AePos = al_nth(0, Ae),
            ResVids = al_nth(1, Ae),
            ClosingRid = al_nth(2, Ae),
            LiveLocs = xa_air_ra_live_across_ae_locs(Ivs, AePos, LocMap, #{}),
            ScrubLocs = xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, #{}, nil),
            xa_air_ra_build_scrub_plan(al_cdr(AeList), Ivs, LocMap, Target, al_cons([AePos, ScrubLocs], Acc))
    end.

%% Returns the suffix of `ord` whose first block's linear span `[lo, hi)` contains `pos` (nil when none does).
%% Arena exits are visited in ascending position order, so each lookup resumes from the previous suffix (O(B + E)).
xa_air_ra_find_pos_blk_rest(Ord, BlkSpans, Pos) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> nil;
        false ->
            Sp = maps:get(al_car(Ord), BlkSpans, nil),
            case ((not (Sp =:= nil orelse Sp =:= [])) andalso (Pos >= al_car(Sp)) andalso (Pos < al_cdr(Sp))) of
                true -> Ord;
                false -> xa_air_ra_find_pos_blk_rest(al_cdr(Ord), BlkSpans, Pos)
            end
    end.

%% Moves the pending arena-exit candidates read by `opnds` from `pend` into `live`; returns `(vec pend live)`.
xa_air_ra_ae_mark_uses(Opnds, Pend, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> al_vec([Pend, Live]);
        false ->
            V = al_at(al_car(Opnds), 1),
            case maps:is_key(V, Pend) of
                true -> xa_air_ra_ae_mark_uses(al_cdr(Opnds), maps:remove(V, Pend), al_put(Live, V, true));
                false -> xa_air_ra_ae_mark_uses(al_cdr(Opnds), Pend, Live)
            end
    end.

%% Drops the pending candidates redefined by `opnds` (block params or defs): they are dead on this path.
xa_air_ra_ae_kill_vids(Vids, Pend) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Pend;
        false -> case maps:is_key(al_car(Vids), Pend) of
            true -> xa_air_ra_ae_kill_vids(al_cdr(Vids), maps:remove(al_car(Vids), Pend));
            false -> xa_air_ra_ae_kill_vids(al_cdr(Vids), Pend)
        end
    end.

%% Scans `minsts[i..n-1]` once for every pending candidate (uses before defs, like the exact checker), stopping early
%% when nothing is pending; returns `(vec pend live steps)`.
xa_air_ra_ae_mscan(Minsts, I, N, Pend, Live, Steps) ->
    case ((I >= N) orelse (al_len(Pend) =:= 0)) of
        true -> al_vec([Pend, Live, Steps]);
        false ->
            Mi = al_at(Minsts, I),
            Ul = xa_air_ra_ae_mark_uses(al_at(Mi, 1), Pend, Live),
            P1 = xa_air_ra_ae_kill_vids(xa_air_ra_liv_opnds_vids(al_at(Mi, 2), nil), al_at(Ul, 0)),
            xa_air_ra_ae_mscan(Minsts, al_wrap((I + 1)), N, P1, al_at(Ul, 1), al_wrap((Steps + 1)))
    end.

%% Moves pending candidates read as sources by the outgoing edge-copy pairs `pairs` into `live`; returns `(vec pend live)`.
xa_air_ra_ae_mark_ec_pairs(Pairs, Pend, Live) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_vec([Pend, Live]);
        false ->
            V = al_cdr(al_car(Pairs)),
            case maps:is_key(V, Pend) of
                true -> xa_air_ra_ae_mark_ec_pairs(al_cdr(Pairs), maps:remove(V, Pend), al_put(Live, V, true));
                false -> xa_air_ra_ae_mark_ec_pairs(al_cdr(Pairs), Pend, Live)
            end
    end.

%% Applies every outgoing edge-copy list of a block (they read at block end) to the pending set; returns `(vec pend live)`.
xa_air_ra_ae_mark_ecs(Ecs, Pend, Live) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> al_vec([Pend, Live]);
        false ->
            R = xa_air_ra_ae_mark_ec_pairs(al_nth(1, al_car(Ecs)), Pend, Live),
            xa_air_ra_ae_mark_ecs(al_cdr(Ecs), al_at(R, 0), al_at(R, 1))
    end.

%% Pushes `(succ . pend)` worklist entries for every successor of a block that still has pending candidates.
xa_air_ra_ae_push_succs(Succs, Pend, Wl) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Wl;
        false -> xa_air_ra_ae_push_succs(al_cdr(Succs), Pend, al_cons(al_cons(al_car(Succs), Pend), Wl))
    end.

%% Returns the keys `ks` of a pending set that were not yet propagated through a block entry (`seen-b` may be nil).
xa_air_ra_ae_unseen(Ks, SeenB, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case ((not (SeenB =:= nil orelse SeenB =:= [])) andalso maps:is_key(al_car(Ks), SeenB)) of
            true -> xa_air_ra_ae_unseen(al_cdr(Ks), SeenB, Acc);
            false -> xa_air_ra_ae_unseen(al_cdr(Ks), SeenB, al_put(Acc, al_car(Ks), true))
        end
    end.

%% Adds the keys `ks` to the per-block seen set `seen-b` (nil when empty).
xa_air_ra_ae_seen_add(Ks, SeenB) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> SeenB;
        false ->
            xa_air_ra_ae_seen_add(
                al_cdr(Ks),
                al_put(case (SeenB =:= nil orelse SeenB =:= []) of
                    true -> #{};
                    false -> SeenB
                end, al_car(Ks), true)
            )
    end.

%% Forward worklist of one arena exit's liveness pass: each `(bid . pend)` entry only propagates candidates not yet seen
%% at that block entry, so every (block, candidate) pair is scanned at most once. Returns `(vec live steps)`, or nil once
%% `steps` exceeds `budget` (the caller then falls back to the linear-span check).
xa_air_ra_ae_pass_loop(Blks, Wl, Seen, Live, Ncand, Steps, Budget) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (al_len(Live) >= Ncand)) of
        true -> al_vec([Live, Steps]);
        false -> case (Steps > Budget) of
            true -> nil;
            false -> Ent = al_car(Wl),
            B = al_car(Ent),
            SeenB = maps:get(B, Seen, nil),
            New = xa_air_ra_ae_unseen(maps:keys(al_cdr(Ent)), SeenB, #{}),
            case (al_len(New) =:= 0) of
                true -> xa_air_ra_ae_pass_loop(Blks, al_cdr(Wl), Seen, Live, Ncand, al_wrap((Steps + 1)), Budget);
                false ->
                    Blk = al_at(Blks, B),
                    Seen1 = al_put(Seen, B, xa_air_ra_ae_seen_add(maps:keys(New), SeenB)),
                    P0 = xa_air_ra_ae_kill_vids(al_at(Blk, 3), New),
                    Minsts = al_at(Blk, 4),
                    Sc = xa_air_ra_ae_mscan(Minsts, 0, al_len(Minsts), P0, Live, al_wrap((Steps + 1))),
                    Ec = xa_air_ra_ae_mark_ecs(al_at(Blk, 6), al_at(Sc, 0), al_at(Sc, 1)),
                    Pend = al_at(Ec, 0),
                    xa_air_ra_ae_pass_loop(
                        Blks,
                        case (al_len(Pend) =:= 0) of
                            true -> al_cdr(Wl);
                            false -> xa_air_ra_ae_push_succs(al_at(Blk, 5), Pend, al_cdr(Wl))
                        end,
                        Seen1,
                        al_at(Ec, 1),
                        Ncand,
                        al_at(Sc, 2),
                        Budget
                    )
            end
        end
    end.

%% Steps the active catch stack through `minsts[i..lim-1]` (before an arena exit) and returns `(cstk . ce-rem)`.
xa_air_ra_ae_post_cstk_pre(Minsts, I, Lim, Cstk, CeRem) ->
    case (I >= Lim) of
        true -> al_cons(Cstk, CeRem);
        false ->
            Fl = xa_air_ra_minst_flags(al_at(Minsts, I)),
            CeHit = ((is_list(CeRem) andalso CeRem =/= []) andalso (al_car(al_car(CeRem)) =:= I)),
            CeNext = case al_truthy(CeHit) of
                true -> al_cdr(CeRem);
                false -> CeRem
            end,
            Cstk1 = case al_truthy(CeHit) of
                true -> al_cons(al_cdr(al_car(CeRem)), Cstk);
                false -> case (not ((Fl band 128) =:= 0)) of
                    true -> case (is_list(Cstk) andalso Cstk =/= []) of
                        true -> al_cdr(Cstk);
                        false -> nil
                    end;
                    false -> Cstk
                end
            end,
            xa_air_ra_ae_post_cstk_pre(Minsts, al_wrap((I + 1)), Lim, Cstk1, CeNext)
    end.

%% Collects abnormal handler targets reachable from `minsts[i..n-1]` (strictly after an arena exit).
xa_air_ra_ae_post_abn_suf(Minsts, I, N, Cstk, CeRem, AbnAcc) ->
    case (I >= N) of
        true -> AbnAcc;
        false ->
            Mi = al_at(Minsts, I),
            Fl = xa_air_ra_minst_flags(Mi),
            CeHit = ((is_list(CeRem) andalso CeRem =/= []) andalso (al_car(al_car(CeRem)) =:= I)),
            CeNext = case al_truthy(CeHit) of
                true -> al_cdr(CeRem);
                false -> CeRem
            end,
            case al_truthy(CeHit) of
                true -> Hid = al_cdr(al_car(CeRem)),
                xa_air_ra_ae_post_abn_suf(
                    Minsts,
                    al_wrap((I + 1)),
                    N,
                    al_cons(Hid, Cstk),
                    CeNext,
                    al_cons(Hid, AbnAcc)
                );
                false -> case (not ((Fl band 128) =:= 0)) of
                    true -> xa_air_ra_ae_post_abn_suf(
                        Minsts,
                        al_wrap((I + 1)),
                        N,
                        case (is_list(Cstk) andalso Cstk =/= []) of
                            true -> al_cdr(Cstk);
                            false -> nil
                        end,
                        CeNext,
                        AbnAcc
                    );
                    false -> case ((is_list(Cstk) andalso Cstk =/= []) andalso
                        ((not ((Fl band 2) =:= 0)) orelse (al_at(Mi, 0) =:= "h.catch-ret"))) of
                        true -> xa_air_ra_ae_post_abn_suf(Minsts, al_wrap((I + 1)), N, Cstk, CeNext, xa_append_fast(Cstk, AbnAcc));
                        false -> xa_air_ra_ae_post_abn_suf(Minsts, al_wrap((I + 1)), N, Cstk, CeNext, AbnAcc)
                    end
                end
            end
    end.

%% Exact successor list reachable strictly after instruction index `i0 - 1` (`h.arena.exit`) in a block carrying
%% abnormal catch edges: all normal successors plus handlers active at calls or catches in `minsts[i0..n-1]`.
xa_air_ra_ae_post_succs(Blk, InCstk, I0) ->
    Minsts = xa_air_ra_mblk_minsts(Blk),
    N = al_len(Minsts),
    ILim = case (I0 < 0) of
        true -> 0;
        false -> case (I0 > N) of
            true -> N;
            false -> I0
        end
    end,
    Pre = xa_air_ra_ae_post_cstk_pre(Minsts, 0, ILim, InCstk, xa_air_ra_mblk_catch_enters(Blk)),
    Abn = xa_air_ra_ae_post_abn_suf(Minsts, ILim, N, al_car(Pre), al_cdr(Pre), nil),
    Ns = xa_air_ra_mblk_norm_succs(Blk),
    case (Abn =:= nil orelse Abn =:= []) of
        true -> Ns;
        false -> xa_air_ra_iset_union(Ns, xa_air_ra_iset_from_list(Abn))
    end.

%% Adds every vreg in `vids` not in `excl` to live map `m`.
xa_air_ra_ae_add_live_vids(Vids, Excl, M) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> M;
        false -> case maps:is_key(al_car(Vids), Excl) of
            true -> xa_air_ra_ae_add_live_vids(al_cdr(Vids), Excl, M);
            false -> xa_air_ra_ae_add_live_vids(al_cdr(Vids), Excl, al_put(M, al_car(Vids), true))
        end
    end.

%% Adds edge-copy source vregs from `pairs` into live map `m`.
xa_air_ra_ae_add_ec_pairs(Pairs, M) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> M;
        false -> xa_air_ra_ae_add_ec_pairs(al_cdr(Pairs), al_put(M, al_cdr(al_car(Pairs)), true))
    end.

%% Adds outgoing edge-copy sources for edges targeting any block in `ps-m` into live map `m`.
xa_air_ra_ae_add_ecs(Ecs, PsM, M) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> M;
        false ->
            E = al_car(Ecs),
            xa_air_ra_ae_add_ecs(
                al_cdr(Ecs),
                PsM,
                case maps:is_key(al_nth(0, E), PsM) of
                    true -> xa_air_ra_ae_add_ec_pairs(al_nth(1, E), M);
                    false -> M
                end
            )
    end.

%% Builds the exact live-out map for successors `succs` (excluding each successor's formal block parameters).
xa_air_ra_ae_succs_live_out(Succs, Blks, Nblks, LiveIn, M) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> M;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso (S < Nblks) andalso (S < al_len(LiveIn))) of
                true ->
                    Lin = al_at(LiveIn, S),
                    Pm = xa_air_ra_wl_set_loop(al_at(al_at(Blks, S), 3), #{}),
                    xa_air_ra_ae_succs_live_out(
                        al_cdr(Succs),
                        Blks,
                        Nblks,
                        LiveIn,
                        xa_air_ra_ae_add_live_vids(Lin, Pm, M)
                    );
                false -> xa_air_ra_ae_succs_live_out(al_cdr(Succs), Blks, Nblks, LiveIn, M)
            end
    end.

%% Backward live-set scan over `minsts[i..stop]` (from block end down to `stop = i_ae + 1`).
xa_air_ra_ae_bwd_scan(Minsts, I, Stop, Live) ->
    case (I < Stop) of
        true -> Live;
        false ->
            Mi = al_at(Minsts, I),
            _Th1 = Live,
            _Th2 = xa_air_ra_chk_live_kill(al_at(Mi, 2), _Th1),
            _Th3 = xa_air_ra_chk_live_gen(al_at(Mi, 1), _Th2),
            xa_air_ra_ae_bwd_scan(Minsts, al_wrap((I - 1)), Stop, _Th3)
    end.

%% Exact locations of `val` vregs truly live across `h.arena.exit` at index `i-ae` in a block carrying abnormal catch
%% edges, excluding handlers that are no longer reachable from the block suffix `minsts[i-ae+1..n-1]`.
xa_air_ra_ae_exact_live_locs(Blks, Bid, IAe, LiveIn, CstkIn, LocMap, VrepM) ->
    Blk = al_at(Blks, Bid),
    Minsts = al_at(Blk, 4),
    N = al_len(Minsts),
    I0 = al_wrap((IAe + 1)),
    Ps = xa_air_ra_ae_post_succs(Blk, maps:get(Bid, CstkIn, nil), I0),
    PsM = xa_air_ra_wl_set_loop(Ps, #{}),
    Lo0 = xa_air_ra_ae_succs_live_out(Ps, Blks, al_len(Blks), LiveIn, #{}),
    Lo1 = xa_air_ra_ae_add_ecs(al_at(Blk, 6), PsM, Lo0),
    LiveAfter = xa_air_ra_ae_bwd_scan(Minsts, al_wrap((N - 1)), I0, Lo1),
    Dset = case ((IAe >= 0) andalso (IAe < N)) of
        true -> xa_air_ra_chk_live_gen(al_at(al_at(Minsts, IAe), 2), #{});
        false -> #{}
    end,
    xa_air_ra_chk_ae_live_locs(maps:keys(LiveAfter), Dset, LocMap, VrepM, #{}).

%% True when any `h.arena.exit` in `ae-list` resides in a block carrying abnormal catch edges (slot 9 present).
xa_air_ra_ae_any_abn_p(AeList, Blks, OrdRem, BlkSpans) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> nil;
        false ->
            Ord1 = xa_air_ra_find_pos_blk_rest(OrdRem, BlkSpans, al_nth(0, al_car(AeList))),
            case (Ord1 =:= nil orelse Ord1 =:= []) of
                true -> xa_air_ra_ae_any_abn_p(al_cdr(AeList), Blks, OrdRem, BlkSpans);
                false -> case al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_at(Blks, al_car(Ord1)))) of
                    true -> true;
                    false -> xa_air_ra_ae_any_abn_p(al_cdr(AeList), Blks, Ord1, BlkSpans)
                end
            end
    end.

%% Builds the full-allocator scrub plan when at least one `h.arena.exit` shares a block with abnormal catch edges,
%% using exact post-exit suffix liveness there so dead arena-born roots are scrubbed after an earlier `h.catch.exit`.
xa_air_ra_build_scrub_plan_abn(AeList, Blks, OrdRem, BlkSpans, Ivs, LocMap, Target, LiveIn, CstkIn, VrepM, Acc) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ae = al_car(AeList),
            AePos = al_nth(0, Ae),
            ResVids = al_nth(1, Ae),
            ClosingRid = al_nth(2, Ae),
            Ord1 = xa_air_ra_find_pos_blk_rest(OrdRem, BlkSpans, AePos),
            AeBid = case (Ord1 =:= nil orelse Ord1 =:= []) of
                true -> nil;
                false -> al_car(Ord1)
            end,
            LiveLocs = case ((not (AeBid =:= nil orelse AeBid =:= [])) andalso
                al_truthy(xa_air_ra_mblk_has_norm_succs_p(al_at(Blks, AeBid)))) of
                true ->
                    xa_air_ra_ae_exact_live_locs(
                        Blks,
                        AeBid,
                        al_wrap((al_wrap(al_div(al_wrap((AePos - al_car(maps:get(AeBid, BlkSpans, nil)))), 2)) - 1)),
                        LiveIn,
                        CstkIn,
                        LocMap,
                        VrepM
                    );
                false -> xa_air_ra_live_across_ae_locs(Ivs, AePos, LocMap, #{})
            end,
            ScrubLocs = xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, #{}, nil),
            xa_air_ra_build_scrub_plan_abn(
                al_cdr(AeList),
                Blks,
                case (Ord1 =:= nil orelse Ord1 =:= []) of
                    true -> OrdRem;
                    false -> Ord1
                end,
                BlkSpans,
                Ivs,
                LocMap,
                Target,
                LiveIn,
                CstkIn,
                VrepM,
                al_cons([AePos, ScrubLocs], Acc)
            )
    end.

%% One exact forward liveness pass for ALL candidates `cands` (vid -> t) of the arena exit at `ae-pos` in block `ae-bid`:
%% scans the rest of the exit block from the instruction after the exit, then the reachable CFG (filtering abnormal
%% catch edges that are no longer reachable from the block suffix). Returns `(vec live steps)`, or nil on budget exhaust.
xa_air_ra_ae_live_pass(Blks, AeBid, AeBs, AePos, Cands, CstkIn, Steps, Budget) ->
    Blk = al_at(Blks, AeBid),
    Minsts = al_at(Blk, 4),
    N = al_len(Minsts),
    I0 = al_wrap(al_div(al_wrap((AePos - AeBs)), 2)),
    Sc = xa_air_ra_ae_mscan(
        Minsts,
        case (I0 < 0) of
            true -> 0;
            false -> I0
        end,
        N,
        Cands,
        #{},
        al_wrap((Steps + 1))
    ),
    Ec = xa_air_ra_ae_mark_ecs(al_at(Blk, 6), al_at(Sc, 0), al_at(Sc, 1)),
    Pend = al_at(Ec, 0),
    case (al_len(Pend) =:= 0) of
        true -> al_vec([al_at(Ec, 1), al_at(Sc, 2)]);
        false ->
            Ps = case al_truthy(xa_air_ra_mblk_has_norm_succs_p(Blk)) of
                true -> xa_air_ra_ae_post_succs(Blk, maps:get(AeBid, CstkIn, nil), I0);
                false -> al_at(Blk, 5)
            end,
            case (Ps =:= nil orelse Ps =:= []) of
                true -> al_vec([al_at(Ec, 1), al_at(Sc, 2)]);
                false ->
                    xa_air_ra_ae_pass_loop(
                        Blks,
                        xa_air_ra_ae_push_succs(Ps, Pend, nil),
                        #{},
                        al_at(Ec, 1),
                        al_len(Cands),
                        al_at(Sc, 2),
                        Budget
                    )
            end
    end.

%% Collects the `val` vregs whose linear span crosses `ae-pos` as `(vec cands vid->loc)` liveness candidates.
xa_air_ra_ae_span_cands(Ivs, AePos, LocMap, Cands, Locs) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> al_vec([Cands, Locs]);
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            S = al_at(Iv, 2),
            Loc = maps:get(Vid, LocMap, nil),
            case ((S >= 0) andalso
                (S < AePos) andalso
                (xa_air_ra_rep_kind(al_at(Iv, 1)) =:= val) andalso
                (not (Loc =:= nil orelse Loc =:= [])) andalso
                al_truthy(xa_air_ra_ranges_across_p(xa_air_ra_iv_ranges(Iv), AePos))) of
                true ->
                    xa_air_ra_ae_span_cands(
                        al_cdr(Ivs),
                        AePos,
                        LocMap,
                        al_put(Cands, Vid, true),
                        al_put(Locs, Vid, Loc)
                    );
                false -> xa_air_ra_ae_span_cands(al_cdr(Ivs), AePos, LocMap, Cands, Locs)
            end
    end.

%% Maps the live candidate vids `ks` to the set of their locations.
xa_air_ra_ae_live_locs(Ks, Locs, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_air_ra_ae_live_locs(al_cdr(Ks), Locs, al_put(Acc, maps:get(al_car(Ks), Locs, nil), true))
    end.

%% Total MIR instruction count of `blks[i..n-1]`, sizing the fast scrub-plan step budget.
xa_air_ra_ae_count_insts(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_ra_ae_count_insts(
                Blks,
                al_wrap((I + 1)),
                N,
                al_wrap((Acc + al_wrap((1 + al_len(al_at(al_at(Blks, I), 4))))))
            )
    end.

%% Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with exact forward liveness and catch-stack-aware
%% abnormal edge filtering (`cstk-in`), sharing one O(N) step budget across all exits.
xa_air_ra_build_scrub_plan_fast_cs(AeList, Blks, OrdRem, BlkSpans, Ivs, LocMap, Target, CstkIn, Steps, Budget, Acc) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ae = al_car(AeList),
            AePos = al_nth(0, Ae),
            ResVids = al_nth(1, Ae),
            ClosingRid = al_nth(2, Ae),
            Ord1 = xa_air_ra_find_pos_blk_rest(OrdRem, BlkSpans, AePos),
            AeBid = case (Ord1 =:= nil orelse Ord1 =:= []) of
                true -> nil;
                false -> al_car(Ord1)
            end,
            Cl = xa_air_ra_ae_span_cands(Ivs, AePos, LocMap, #{}, #{}),
            Cands = al_at(Cl, 0),
            Pass = case ((AeBid =:= nil orelse AeBid =:= []) orelse (Steps > Budget) orelse (al_len(Cands) =:= 0)) of
                true -> nil;
                false ->
                    xa_air_ra_ae_live_pass(
                        Blks,
                        AeBid,
                        al_car(maps:get(AeBid, BlkSpans, nil)),
                        AePos,
                        Cands,
                        CstkIn,
                        Steps,
                        Budget
                    )
            end,
            LiveLocs = case (not (Pass =:= nil orelse Pass =:= [])) of
                true -> xa_air_ra_ae_live_locs(maps:keys(al_at(Pass, 0)), al_at(Cl, 1), #{});
                false -> case (al_len(Cands) =:= 0) of
                    true -> #{};
                    false -> xa_air_ra_live_across_ae_locs(Ivs, AePos, LocMap, #{})
                end
            end,
            Steps1 = case (not (Pass =:= nil orelse Pass =:= [])) of
                true -> al_at(Pass, 1);
                false -> case ((AeBid =:= nil orelse AeBid =:= []) orelse (al_len(Cands) =:= 0)) of
                    true -> Steps;
                    false -> al_wrap((Budget + 1))
                end
            end,
            ScrubLocs = xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, #{}, nil),
            xa_air_ra_build_scrub_plan_fast_cs(
                al_cdr(AeList),
                Blks,
                case (Ord1 =:= nil orelse Ord1 =:= []) of
                    true -> OrdRem;
                    false -> Ord1
                end,
                BlkSpans,
                Ivs,
                LocMap,
                Target,
                CstkIn,
                Steps1,
                Budget,
                al_cons([AePos, ScrubLocs], Acc)
            )
    end.

%% Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with one exact forward liveness pass per arena exit,
%% so cold/catch siblings laid out after an exit never suppress its scrubs. All passes share one step budget linear in the
%% function size (keeping the fallback allocator strictly O(N)); exits left once it runs out use the linear-span check.
xa_air_ra_build_scrub_plan_fast(AeList, Blks, OrdRem, BlkSpans, Ivs, LocMap, Target, Steps, Budget, Acc) ->
    xa_air_ra_build_scrub_plan_fast_cs(
        AeList,
        Blks,
        OrdRem,
        BlkSpans,
        Ivs,
        LocMap,
        Target,
        #{},
        Steps,
        Budget,
        Acc
    ).

%% Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
%% Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
xa_air_ra_parcopy_tag_loc(Vid, Loc, VrepM) ->
    case (al_truthy(xa_air_ra_raw_slot_p(Loc)) andalso (not (VrepM =:= nil orelse VrepM =:= []))) of
        true ->
            Rep = xa_air_ra_vrep_get(VrepM, Vid),
            case ((not (Rep =:= nil orelse Rep =:= [])) andalso (Rep =:= "simd")) of
                true -> ['simd-slot', al_nth(1, Loc)];
                false -> Loc
            end;
        false -> Loc
    end.

%% Maps `(dst-vid . src-vid)` edge-copy pairs into allocated physical locations with SIMD slot tagging.
xa_air_ra_map_ec_pairs(Pairs, LocMap, VrepM, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Pairs),
            Dvid = al_car(P),
            Svid = al_cdr(P),
            Dloc = maps:get(Dvid, LocMap, nil),
            Sloc = maps:get(Svid, LocMap, nil),
            case ((not (Dloc =:= nil orelse Dloc =:= [])) andalso (not (Sloc =:= nil orelse Sloc =:= []))) of
                true ->
                    xa_air_ra_map_ec_pairs(
                        al_cdr(Pairs),
                        LocMap,
                        VrepM,
                        al_cons(al_cons(xa_air_ra_parcopy_tag_loc(Dvid, Dloc, VrepM), xa_air_ra_parcopy_tag_loc(Svid, Sloc, VrepM)), Acc)
                    );
                false -> xa_air_ra_map_ec_pairs(al_cdr(Pairs), LocMap, VrepM, Acc)
            end
    end.

%% Resolves every outgoing SSA edge-copy list of one block into sequentialized move lists.
xa_air_ra_resolve_blk_ecs(Ecs, Bid, LocMap, VrepM, TmpReg, Acc) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> Acc;
        false ->
            E = al_car(Ecs),
            Sbid = al_nth(0, E),
            LocPairs = xa_air_ra_map_ec_pairs(al_nth(1, E), LocMap, VrepM, nil),
            Movs = xa_air_ra_resolve_parcopy(LocPairs, TmpReg),
            xa_air_ra_resolve_blk_ecs(al_cdr(Ecs), Bid, LocMap, VrepM, TmpReg, al_cons([Bid, Sbid, Movs], Acc))
    end.

%% Resolves all CFG edge-copies across the function in RPO order using the target's reserved temp register.
xa_air_ra_resolve_all_parcopies(Ord, Blks, LocMap, VrepM, TmpReg, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Acc1 = xa_air_ra_resolve_blk_ecs(al_at(Blk, 6), Bid, LocMap, VrepM, TmpReg, Acc),
            xa_air_ra_resolve_all_parcopies(al_cdr(Ord), Blks, LocMap, VrepM, TmpReg, Acc1)
    end.

%% Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots.
xa_air_ra_offset_gc_loc_only(Vregs, I, N, K, LocMap) ->
    case (I >= N) of
        true -> LocMap;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            Loc = maps:get(Vid, LocMap, nil),
            case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                true ->
                    xa_air_ra_offset_gc_loc_only(
                        Vregs,
                        al_wrap((I + 1)),
                        N,
                        K,
                        al_put(LocMap, Vid, ['gc-slot', al_wrap((K + al_nth(1, Loc)))])
                    );
                false -> xa_air_ra_offset_gc_loc_only(Vregs, al_wrap((I + 1)), N, K, LocMap)
            end
    end.

%% Builds a sparse vreg-ID map containing only `"simd"` entries for fast edge-copy slot tagging.
xa_air_ra_build_simd_vrep_map(Vregs, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Vr = al_at(Vregs, I),
            Rep = al_at(Vr, 2),
            case (Rep =:= "simd") of
                true -> xa_air_ra_build_simd_vrep_map(Vregs, al_wrap((I + 1)), N, al_put(M, al_at(Vr, 0), Rep));
                false -> xa_air_ra_build_simd_vrep_map(Vregs, al_wrap((I + 1)), N, M)
            end
    end.

%% Returns true if any block in `ord` carries parallel edge copies requiring resolution.
xa_air_ra_has_any_ecs_p(Ord, Blks) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> nil;
        false -> case (not al_null(al_at(al_at(Blks, al_car(Ord)), 6))) of
            true -> true;
            false -> xa_air_ra_has_any_ecs_p(al_cdr(Ord), Blks)
        end
    end.

%% Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution.
xa_air_ra_build_vrep_map(Vregs, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Vr = al_at(Vregs, I),
            xa_air_ra_build_vrep_map(Vregs, al_wrap((I + 1)), N, al_put(M, al_at(Vr, 0), al_at(Vr, 2)))
    end.

%% Cold-safepoint positions strictly inside the linear span (s, e), for span-only (fast allocator) intervals.
xa_air_ra_span_csps_loop(V, K, E, Acc) ->
    case ((K >= al_len(V)) orelse (al_at(V, K) >= E)) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_span_csps_loop(V, al_wrap((K + 1)), E, al_cons(al_at(V, K), Acc))
    end.

%% Cold-safepoint positions an interval with only a linear span (s, e) may be live across.
xa_air_ra_span_csps(CspV, S, E) ->
    case (S < 0) of
        true -> nil;
        false -> xa_air_ra_span_csps_loop(CspV, xa_air_ra_vec_first_gt(CspV, S, 0, al_len(CspV)), E, nil)
    end.

%% Adds save entry `ent` under every cold-safepoint position of `ps` (`csp-m`: the cold-safepoint position set, or nil
%% when every position of `ps` is known to be one).
xa_air_ra_save_add(Ps, CspM, Ent, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false -> case ((CspM =:= nil orelse CspM =:= []) orelse maps:is_key(al_car(Ps), CspM)) of
            true -> xa_air_ra_save_add(
                al_cdr(Ps),
                CspM,
                Ent,
                al_put(M, al_car(Ps), al_cons(Ent, maps:get(al_car(Ps), M, nil)))
            );
            false -> xa_air_ra_save_add(al_cdr(Ps), CspM, Ent, M)
        end
    end.

%% Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
%% live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
%% through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`. Span and compact
%% (`csp`) records draw their positions from `csp-v` itself; only an explicit crossed-position list needs the position
%% set `csp-m` of `csps`, built on first use (nil until then).
xa_air_ra_save_group(Ivs, Csps, CspM, CspV, LocMap, Target, M) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> M;
        false ->
            Iv = al_car(Ivs),
            Xp0 = xa_air_ra_iv_xp(Iv),
            Xp = case (Xp0 =:= crossed) of
                true -> nil;
                false -> Xp0
            end,
            Vid = al_at(Iv, 0),
            Loc = case (Xp =:= nil orelse Xp =:= []) of
                true -> nil;
                false -> maps:get(Vid, LocMap, nil)
            end,
            case (is_list(Loc) andalso
                (al_truthy(xa_air_ra_tgt_is_scratch_p(Target, Loc)) orelse
                    al_truthy(xa_air_ra_tgt_is_fp_p(Target, Loc)))) of
                true ->
                    ListP = ((not (Xp =:= span)) andalso (not (Xp =:= csp))),
                    Cm = case (al_truthy(ListP) andalso (CspM =:= nil orelse CspM =:= [])) of
                        true -> xa_air_ra_wl_set_loop(Csps, #{});
                        false -> CspM
                    end,
                    xa_air_ra_save_group(
                        al_cdr(Ivs),
                        Csps,
                        Cm,
                        CspV,
                        LocMap,
                        Target,
                        xa_air_ra_save_add(
                            xa_air_ra_ranges_keep_across(
                                case (Xp =:= span) of
                                    true -> xa_air_ra_span_csps(CspV, al_at(Iv, 2), al_at(Iv, 3));
                                    false -> case (Xp =:= csp) of
                                        true -> xa_air_ra_xq_csps(xa_air_ra_iv_ranges(Iv), CspV, nil);
                                        false -> Xp
                                    end
                                end,
                                xa_air_ra_iv_ranges(Iv),
                                nil
                            ),
                            case al_truthy(ListP) of
                                true -> Cm;
                                false -> nil
                            end,
                            [Vid, Loc, xa_air_ra_rep_kind(al_at(Iv, 1))],
                            M
                        )
                    );
                false -> xa_air_ra_save_group(al_cdr(Ivs), Csps, CspM, CspV, LocMap, Target, M)
            end
    end.

%% The positions of ascending `ps` lying strictly inside some range of `rs`, in order.
xa_air_ra_ranges_keep_across(Ps, Rs, Acc) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Rs =:= nil orelse Rs =:= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_cdr(al_car(Rs)) =< al_car(Ps)) of
            true -> xa_air_ra_ranges_keep_across(Ps, al_cdr(Rs), Acc);
            false -> case (al_car(al_car(Rs)) >= al_car(Ps)) of
                true -> xa_air_ra_ranges_keep_across(al_cdr(Ps), Rs, Acc);
                false -> xa_air_ra_ranges_keep_across(al_cdr(Ps), Rs, al_cons(al_car(Ps), Acc))
            end
        end
    end.

%% Assigns one position's save slots: `val` entries take GC save slots gc-base.., other scalars raw save slots
%% raw-base..; returns `(pairs kv kr)` with pairs `((loc save-loc rk) ...)`. A SIMD entry fails closed (SIMD values
%% never stay in registers across a cold safepoint).
xa_air_ra_save_assign(Ents, GcBase, RawBase, Kv, Kr, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> [lists:reverse(Acc), Kv, Kr];
        false ->
            Ent = al_car(Ents),
            Loc = al_nth(1, Ent),
            Rk = al_nth(2, Ent),
            case (Rk =:= val) of
                true -> xa_air_ra_save_assign(
                    al_cdr(Ents),
                    GcBase,
                    RawBase,
                    al_wrap((Kv + 1)),
                    Kr,
                    al_cons([Loc, ['gc-slot', al_wrap((GcBase + Kv))], Rk], Acc)
                );
                false -> case (Rk =:= simd) of
                    true -> error(("air-ra: SIMD register live across a cold safepoint: " ++ Loc));
                    false -> xa_air_ra_save_assign(
                        al_cdr(Ents),
                        GcBase,
                        RawBase,
                        Kv,
                        al_wrap((Kr + 1)),
                        al_cons([Loc, ['raw-slot', al_wrap((RawBase + Kr))], Rk], Acc)
                    )
                end
            end
    end.

%% Builds the save plan over ascending cold-safepoint positions: `(plan k-gc k-raw)` with plan
%% `((pos (loc save-loc rk) ...) ...)` and the save slot counts (maximum over positions; slots are shared).
xa_air_ra_save_plan_loop(Poss, Grp, GcBase, RawBase, Kg, Kr, Acc) ->
    case (Poss =:= nil orelse Poss =:= []) of
        true -> [lists:reverse(Acc), Kg, Kr];
        false ->
            Ents = maps:get(al_car(Poss), Grp, nil),
            case (Ents =:= nil orelse Ents =:= []) of
                true -> xa_air_ra_save_plan_loop(al_cdr(Poss), Grp, GcBase, RawBase, Kg, Kr, Acc);
                false ->
                    R = xa_air_ra_save_assign(lists:reverse(Ents), GcBase, RawBase, 0, 0, nil),
                    xa_air_ra_save_plan_loop(
                        al_cdr(Poss),
                        Grp,
                        GcBase,
                        RawBase,
                        xa_air_ra_max2(Kg, al_nth(1, R)),
                        xa_air_ra_max2(Kr, al_nth(2, R)),
                        al_cons(al_cons(al_car(Poss), al_nth(0, R)), Acc)
                    )
            end
    end.

%% Save plan of a finished allocation (`(plan k-gc k-raw)`, all empty without cold safepoints); `gc-base` is the
%% first free final GC slot index (after saved roots and GC spill slots), `raw-base` the first free raw slot.
xa_air_ra_build_save_plan(Csps, Ivs, LocMap, Target, GcBase, RawBase) ->
    case (Csps =:= nil orelse Csps =:= []) of
        true -> [nil, 0, 0];
        false ->
            Grp = xa_air_ra_save_group(Ivs, Csps, nil, xa_air_list_to_vec(Csps), LocMap, Target, #{}),
            case (al_len(Grp) =:= 0) of
                true -> [nil, 0, 0];
                false -> xa_air_ra_save_plan_loop(Csps, Grp, GcBase, RawBase, 0, 0, nil)
            end
    end.

%% Callee-saved registers of `regs` (canonical order kept) set in the linear scan's used-register mask.
xa_air_ra_filter_mask_used(Regs, IdxM, Mask, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I = maps:get(al_car(Regs), IdxM, nil),
            xa_air_ra_filter_mask_used(
                al_cdr(Regs),
                IdxM,
                Mask,
                case ((not (I =:= nil orelse I =:= [])) andalso
                    (not ((Mask band al_wrap((1 bsl (I band 63)))) =:= 0))) of
                    true -> al_cons(al_car(Regs), Acc);
                    false -> Acc
                end
            )
    end.

%% Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
xa_air_ra_finalize_frame_and_res_opts(Mode, Mfn, Target, Order, Ivinfo, Ivs, LocMap, GcNext, RawNext, RawSizes, SkipParcopyP, NeedMovesP) ->
    xa_air_ra_finalize_frame_and_res_used(
        Mode,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        LocMap,
        GcNext,
        RawNext,
        RawSizes,
        SkipParcopyP,
        NeedMovesP,
        nil
    ).

%% xa-air-ra-finalize-frame-and-res-opts with the linear scan's used-register mask `used-mask` (nil: derive the used
%% registers from `loc-map`).
xa_air_ra_finalize_frame_and_res_used(Mode, Mfn, Target, Order, Ivinfo, Ivs, LocMap, GcNext, RawNext, RawSizes, SkipParcopyP, NeedMovesP, UsedMask) ->
    xa_air_ra_finalize_frame_and_res_live(
        Mode,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        LocMap,
        GcNext,
        RawNext,
        RawSizes,
        SkipParcopyP,
        NeedMovesP,
        UsedMask,
        nil
    ).

%% Frame finalizer with optional `live-in` table for exact post-`h.arena.exit` scrubbing in catch-bearing blocks.
xa_air_ra_finalize_frame_and_res_live(Mode, Mfn, Target, Order, Ivinfo, Ivs, LocMap, GcNext, RawNext, RawSizes, SkipParcopyP, NeedMovesP, UsedMask, LiveIn) ->
    Vregs = al_at(Mfn, 2),
    Nv = al_len(Vregs),
    Blks = al_at(Mfn, 3),
    HasCatch = (not al_null(al_at(Mfn, 5))),
    HasSp = case (not al_null(al_at(Mfn, 4))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(xa_air_ra_ivinfo_safepoints(Ivinfo))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_null(xa_air_ra_ivinfo_csps(Ivinfo))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case HasCatch of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> (GcNext > 0) end
                    end
            end
    end,
    UsedM = case (al_truthy(HasCatch) orelse is_number(UsedMask)) of
        true -> nil;
        false -> xa_air_ra_collect_used_regs_map(Vregs, 0, Nv, LocMap, #{})
    end,
    IdxM = xa_air_ra_tgt_reg_idx_map(Target),
    SavedRootNames = case al_truthy(HasCatch) of
        true -> xa_air_ra_tgt_root(Target);
        false -> case is_number(UsedMask) of
            true -> xa_air_ra_filter_mask_used(xa_air_ra_tgt_root(Target), IdxM, UsedMask, nil);
            false -> xa_air_ra_filter_ordered_used(xa_air_ra_tgt_root(Target), UsedM, nil)
        end
    end,
    SavedRawsave = case al_truthy(HasCatch) of
        true -> xa_air_ra_tgt_rawsave(Target);
        false -> case is_number(UsedMask) of
            true -> xa_air_ra_filter_mask_used(xa_air_ra_tgt_rawsave(Target), IdxM, UsedMask, nil);
            false -> xa_air_ra_filter_ordered_used(xa_air_ra_tgt_rawsave(Target), UsedM, nil)
        end
    end,
    SavedFpsave = case al_truthy(HasCatch) of
        true -> xa_air_ra_tgt_fpsave(Target);
        false -> case is_number(UsedMask) of
            true -> xa_air_ra_filter_mask_used(xa_air_ra_tgt_fpsave(Target), IdxM, UsedMask, nil);
            false -> xa_air_ra_filter_ordered_used(xa_air_ra_tgt_fpsave(Target), UsedM, nil)
        end
    end,
    KRoots = xa_list_len(SavedRootNames),
    CountedP = (not (HasSp =:= nil orelse HasSp =:= [])),
    KShift = case al_truthy(CountedP) of
        true -> KRoots;
        false -> 0
    end,
    Splan = xa_air_ra_build_save_plan(
        xa_air_ra_ivinfo_csps(Ivinfo),
        Ivs,
        LocMap,
        Target,
        al_wrap((KShift + GcNext)),
        RawNext
    ),
    _SplanOk = case ((not al_truthy(CountedP)) andalso (al_nth(1, Splan) > 0)) of
        true -> error("air-ra: cold-safepoint GC save slots need a counted frame");
        false -> nil
    end,
    GcNextS = al_wrap((GcNext + al_nth(1, Splan))),
    RawNextS = al_wrap((RawNext + al_nth(2, Splan))),
    LocPair = case al_truthy(NeedMovesP) of
        true -> xa_air_ra_offset_gc_loc_map(Vregs, 0, Nv, KShift, LocMap, #{}, nil);
        false ->
            [case ((KShift > 0) andalso (GcNext > 0)) of
    true -> xa_air_ra_offset_gc_loc_only(Vregs, 0, Nv, KShift, LocMap);
    false -> LocMap
end]
    end,
    FinalLocMap = al_car(LocPair),
    FinalLocVec = al_cdr(LocPair),
    Align = xa_air_ra_tgt_stack_align(Target),
    NGcRaw = case al_truthy(CountedP) of
        true -> al_wrap((KRoots + GcNextS));
        false -> 0
    end,
    NGcSlots = case (al_truthy(CountedP) andalso (Align =:= 16) andalso (al_mod(al_wrap((1 + NGcRaw)), 2) =:= 1)) of
        true -> al_wrap((NGcRaw + 1));
        false -> NGcRaw
    end,
    SavedRoots = case al_truthy(CountedP) of
        true -> xa_air_ra_mk_saved_root_slots(SavedRootNames, 0, nil);
        false -> SavedRootNames
    end,
    Rlay = xa_air_ra_raw_layout_stats(0, RawNextS, RawSizes, 0, 0),
    N16 = al_car(Rlay),
    N8 = al_cdr(Rlay),
    EffAlign = case (N16 > 0) of
        true -> xa_air_ra_max2(16, Align);
        false -> Align
    end,
    SpillRawBytes = al_wrap((al_wrap((16 * N16)) + al_wrap((8 * N8)))),
    SaveRawBytes = al_wrap((8 * al_wrap((case al_truthy(CountedP) of
    true -> 0;
    false -> KRoots
end + al_wrap((xa_list_len(SavedRawsave) + xa_list_len(SavedFpsave))))))),
    RawBytes = xa_air_ra_align_up(al_wrap((SpillRawBytes + SaveRawBytes)), EffAlign),
    HdrGcBytes = case al_truthy(CountedP) of
        true -> al_wrap((8 * al_wrap((1 + NGcSlots))));
        false -> 0
    end,
    TotalFrameBytes = xa_air_ra_align_up(al_wrap((HdrGcBytes + RawBytes)), EffAlign),
    FlagRanges = xa_air_ra_ivinfo_flag_ranges(Ivinfo),
    BlkSpans = xa_air_ra_ivinfo_blk_spans(Ivinfo),
    Moves = case al_truthy(NeedMovesP) of
        true -> xa_air_ra_lower_constraints_blks(Blks, Order, BlkSpans, FinalLocMap, FlagRanges, nil);
        false -> nil
    end,
    AeList = xa_air_ra_ivinfo_arena_exits(Ivinfo),
    ScrubPlan = case (AeList =:= nil orelse AeList =:= []) of
        true -> nil;
        false -> case (Mode =:= fast) of
            true -> CstkIn = case al_truthy(xa_air_ra_ae_any_abn_p(AeList, Blks, Order, BlkSpans)) of
                true -> al_nth(3, xa_air_ra_arena_cfg_probe(Blks));
                false -> #{}
            end,
            xa_air_ra_build_scrub_plan_fast_cs(
                AeList,
                Blks,
                Order,
                BlkSpans,
                Ivs,
                FinalLocMap,
                Target,
                CstkIn,
                0,
                al_wrap((4096 + al_wrap((64 * xa_air_ra_ae_count_insts(Blks, 0, al_len(Blks), 0))))),
                nil
            );
            false -> case ((not (LiveIn =:= nil orelse LiveIn =:= [])) andalso
                al_truthy(xa_air_ra_ae_any_abn_p(AeList, Blks, Order, BlkSpans))) of
                true -> xa_air_ra_build_scrub_plan_abn(
                    AeList,
                    Blks,
                    Order,
                    BlkSpans,
                    Ivs,
                    FinalLocMap,
                    Target,
                    LiveIn,
                    al_nth(3, xa_air_ra_arena_cfg_probe(Blks)),
                    xa_air_ra_build_vrep_map(Vregs, 0, Nv, #{}),
                    nil
                );
                false -> xa_air_ra_build_scrub_plan(AeList, Ivs, FinalLocMap, Target, nil)
            end
        end
    end,
    Parcopies = case (al_truthy(SkipParcopyP) orelse (not al_truthy(xa_air_ra_has_any_ecs_p(Order, Blks)))) of
        true -> nil;
        false ->
            Resv = xa_air_ra_tgt_reserved(Target),
            TmpReg = case (Resv =:= nil orelse Resv =:= []) of
                true -> "r11";
                false -> al_car(Resv)
            end,
            VrepM = xa_air_ra_build_simd_vrep_map(Vregs, 0, Nv, #{}),
            xa_air_ra_resolve_all_parcopies(Order, Blks, FinalLocMap, VrepM, TmpReg, nil)
    end,
    al_vec([
        'ra-result',
        Mode,
        xa_air_ra_tgt_name(Target),
        FinalLocMap,
        FinalLocVec,
        CountedP,
        NGcSlots,
        SavedRoots,
        SavedRawsave,
        SavedFpsave,
        RawBytes,
        TotalFrameBytes,
        ScrubPlan,
        Parcopies,
        Moves,
        Order,
        Ivinfo,
        al_nth(0, Splan)
    ]).

%% Finalizes frame layout and RA result with optional parcopy skipping while always building move lists.
xa_air_ra_finalize_frame_and_res_opt(Mode, Mfn, Target, Order, Ivinfo, Ivs, LocMap, GcNext, RawNext, RawSizes, SkipParcopyP) ->
    xa_air_ra_finalize_frame_and_res_opts(
        Mode,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        LocMap,
        GcNext,
        RawNext,
        RawSizes,
        SkipParcopyP,
        true
    ).

%% Standard frame-finalization entry point with full edge-copy resolution enabled.
xa_air_ra_finalize_frame_and_res(Mode, Mfn, Target, Order, Ivinfo, Ivs, LocMap, GcNext, RawNext, RawSizes) ->
    xa_air_ra_finalize_frame_and_res_opts(
        Mode,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        LocMap,
        GcNext,
        RawNext,
        RawSizes,
        nil,
        true
    ).

%% Accumulates 16-byte-aligned stack offsets for constant-sized `l.alloca` instructions in one AIR block.
xa_air_ra_scan_allocas_insts(Insts, I, N, Tot, OffsM) ->
    case (I >= N) of
        true -> al_cons(Tot, OffsM);
        false ->
            Inst = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Inst)),
            case (Opstr =:= "l.alloca") of
                true ->
                    Dsts = xa_air_inst_dsts(Inst),
                    Args = xa_air_inst_args(Inst),
                    D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                        true -> xa_air_v_dst_name(al_car(Dsts));
                        false -> nil
                    end,
                    A0 = case (is_list(Args) andalso Args =/= []) of
                        true -> al_car(Args);
                        false -> nil
                    end,
                    Sz = case ((not (A0 =:= nil orelse A0 =:= [])) andalso (xa_air_v_op_tag(A0) =:= 'imm-i')) of
                        true -> xa_air_v_op_arg1(A0);
                        false -> 0
                    end,
                    Asz = case (Sz > 0) of
                        true -> xa_air_ra_align_up(Sz, 16);
                        false -> 0
                    end,
                    case ((not (D0 =:= nil orelse D0 =:= [])) andalso (Asz > 0)) of
                        true ->
                            xa_air_ra_scan_allocas_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((Tot + Asz)),
                                al_put(OffsM, D0, Tot)
                            );
                        false -> xa_air_ra_scan_allocas_insts(Insts, al_wrap((I + 1)), N, Tot, OffsM)
                    end;
                false -> xa_air_ra_scan_allocas_insts(Insts, al_wrap((I + 1)), N, Tot, OffsM)
            end
    end.

%% Scans all AIR blocks to compute total static `l.alloca` bytes and per-destination stack offsets.
xa_air_ra_scan_allocas_blks(Blocks, B, Nb, Tot, OffsM) ->
    case (B >= Nb) of
        true -> al_cons(Tot, OffsM);
        false ->
            Blk = xa_air_v_blk_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Res = xa_air_ra_scan_allocas_insts(Insts, 0, xa_air_v_ninsts(Insts), Tot, OffsM),
            xa_air_ra_scan_allocas_blks(Blocks, al_wrap((B + 1)), Nb, al_car(Res), al_cdr(Res))
    end.

%% Entry point computing `(total-bytes . dst-offset-map)` for fixed-size `l.alloca` buffers in an AIR function.
xa_air_ra_scan_allocas(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_air_ra_scan_allocas_blks(Blocks, 0, xa_air_v_nblks(Blocks), 0, #{}).

%% Detects trivial single-block functions (no edges, edge copies, or catch) that can bypass RPO and liveness.
xa_air_ra_single_blk_p(Mfn) ->
    Blks = al_at(Mfn, 3),
    case (not (al_len(Blks) =:= 1)) of
        true -> nil;
        false ->
            Blk0 = al_at(Blks, 0),
            (al_null(al_at(Blk0, 5)) andalso
                al_null(al_at(Blk0, 6)) andalso
                al_null(al_at(Mfn, 5)) andalso
                (not al_truthy(al_at(Blk0, 7))))
    end.

%% Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
xa_air_ra_uses_has_unfixed_p(Uses) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> nil;
        false ->
            Con = al_at(al_car(Uses), 2),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> xa_air_ra_uses_has_unfixed_p(al_cdr(Uses));
                false -> true
            end
    end.

%% Checks whether any instruction in a block may need backend staging slots (which prevents unlocking root regs for raw ints).
xa_air_ra_insts_may_stage_p(Minsts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Mi = al_at(Minsts, I),
            Op = al_at(Mi, 0),
            Fl = al_at(Mi, 4),
            case ((Op =:= "tailcall.clo") orelse
                ((Op =:= "tailcall.rt") andalso
                    ((not ((Fl band 1) =:= 0)) orelse al_truthy(xa_air_ra_uses_has_unfixed_p(al_at(Mi, 1))))) orelse
                ((Op =:= "trap") andalso (not ((Fl band 1) =:= 0))) orelse
                (Op =:= "call.clo") orelse
                ((Op =:= "call.rt") andalso al_truthy(xa_air_ra_uses_has_unfixed_p(al_at(Mi, 1)))) orelse
                (Op =:= "h.mv.call") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.clo.new") orelse
                (Op =:= "l.alloc") orelse
                (Op =:= "l.alloc.fill")) of
                true -> true;
                false -> xa_air_ra_insts_may_stage_p(Minsts, al_wrap((I + 1)), N)
            end
    end.

%% Scans all MIR blocks to detect whether any instruction requires backend argument/call staging.
xa_air_ra_blks_may_stage_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Minsts = al_at(al_at(Blks, I), 4),
            case al_truthy(xa_air_ra_insts_may_stage_p(Minsts, 0, al_len(Minsts))) of
                true -> true;
                false -> xa_air_ra_blks_may_stage_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Returns true if the MIR function contains ops that may stage through root-reserved areas.
xa_air_ra_mfn_may_stage_p(Mfn) ->
    Blks = al_at(Mfn, 3),
    xa_air_ra_blks_may_stage_p(Blks, 0, al_len(Blks)).

%% True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
xa_air_ra_minsts_no_live_in_p(Minsts, I, N, Defs) ->
    case (I >= N) of
        true -> true;
        false ->
            Mi = al_at(Minsts, I),
            case al_truthy(xa_air_ra_opnds_defined_p(al_at(Mi, 1), Defs)) of
                true ->
                    xa_air_ra_minsts_no_live_in_p(
                        Minsts,
                        al_wrap((I + 1)),
                        N,
                        xa_air_ra_opnds_add_defs(al_at(Mi, 2), Defs)
                    );
                false -> nil
            end
    end.

%% True when every operand's vreg is in the `defs` set.
xa_air_ra_opnds_defined_p(Opnds, Defs) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> true;
        false -> case maps:is_key(al_at(al_car(Opnds), 1), Defs) of
            true -> xa_air_ra_opnds_defined_p(al_cdr(Opnds), Defs);
            false -> nil
        end
    end.

%% Adds every operand's vreg to the `defs` set.
xa_air_ra_opnds_add_defs(Opnds, Defs) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Defs;
        false -> xa_air_ra_opnds_add_defs(al_cdr(Opnds), al_put(Defs, al_at(al_car(Opnds), 1), true))
    end.

%% A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
%% never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
xa_air_ra_sinkable_exit_p(Blk, Bid, ColdV) ->
    case (not (Bid =:= 0)) of
        true ->
            case al_null(al_at(Blk, 5)) of
                true ->
                    case al_null(al_at(Blk, 3)) of
                        true ->
                            case (not al_truthy(al_at(Blk, 7))) of
                                true ->
                                    case al_truthy(al_at(ColdV, Bid)) of
                                        true ->
                                            begin
                                                Minsts = al_at(Blk, 4),
                                                xa_air_ra_minsts_no_live_in_p(Minsts, 0, al_len(Minsts), #{})
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Stable partition of a block order into the kept blocks followed by the sinkable exit blocks.
xa_air_ra_sink_exits_loop(Ord, Blks, ColdV, Keep, Sink) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true ->
            case (Sink =:= nil orelse Sink =:= []) of
                true -> lists:reverse(Keep);
                false -> xa_append_fast(lists:reverse(Keep), lists:reverse(Sink))
            end;
        false ->
            Bid = al_car(Ord),
            case al_truthy(xa_air_ra_sinkable_exit_p(al_at(Blks, Bid), Bid, ColdV)) of
                true -> xa_air_ra_sink_exits_loop(al_cdr(Ord), Blks, ColdV, Keep, al_cons(Bid, Sink));
                false -> xa_air_ra_sink_exits_loop(al_cdr(Ord), Blks, ColdV, al_cons(Bid, Keep), Sink)
            end
    end.

%% RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
%% traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
xa_air_ra_lin_order(Mfn) ->
    Blks = al_at(Mfn, 3),
    ColdV = xa_air_ra_rpo_cold_vec_loop(Blks, 0, al_len(Blks), nil),
    Ord0 = xa_air_ra_sink_exits_loop(xa_air_ra_rpo_order_cv(Mfn, ColdV), Blks, ColdV, nil, nil),
    Cands = xa_air_ra_trap_cands(Ord0, Blks, ColdV, nil),
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Ord0;
        false ->
            Nb = al_len(Blks),
            Want = xa_air_ra_liv_wl_init(Cands, Nb),
            Preds = xa_air_ra_unique_preds_loop(Blks, 0, Nb, Want, #{}),
            E0 = xa_air_ra_bset_new(Nb),
            Hm = xa_air_ra_trap_hoist_map(Ord0, Blks, Want, Preds, ColdV, E0, E0, #{}, 0),
            case (al_at(Hm, 0) =:= 0) of
                true -> Ord0;
                false -> xa_air_ra_hoist_traps_loop(Ord0, al_at(Hm, 1), al_at(Hm, 2), al_at(Hm, 3), nil)
            end
    end.

%% Maps each block id of the block set `want` (xa-air-ra-bset-new) to its only predecessor, or -1 when it has several
%% (from every block's successor list).
xa_air_ra_unique_preds_loop(Blks, I, N, Want, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_ra_unique_preds_loop(
                Blks,
                al_wrap((I + 1)),
                N,
                Want,
                xa_air_ra_unique_preds_succs(al_at(al_at(Blks, I), 5), I, N, Want, M)
            )
    end.

%% Records predecessor `p` for each successor in `succs` that is a block id below `n` in the block set `want` (a second
%% distinct predecessor turns the entry into -1).
xa_air_ra_unique_preds_succs(Succs, P, N, Want, M) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> M;
        false ->
            S = al_car(Succs),
            case (not ((S >= 0) andalso (S < N) andalso al_truthy(xa_air_ra_bset_has(Want, S)))) of
                true -> xa_air_ra_unique_preds_succs(al_cdr(Succs), P, N, Want, M);
                false ->
                    Cur = maps:get(S, M, nil),
                    xa_air_ra_unique_preds_succs(
                        al_cdr(Succs),
                        P,
                        N,
                        Want,
                        case (Cur =:= nil orelse Cur =:= []) of
                            true -> al_put(M, S, P);
                            false -> case (Cur =:= P) of
                                true -> M;
                                false -> al_put(M, S, -1)
                            end
                        end
                    )
            end
    end.

%% The blocks of `ord` passing the predecessor-independent tests of xa-air-ra-hoistable-trap-p (cold `trap` exits
%% without successors, parameters or handler role), consed onto `acc`.
xa_air_ra_trap_cands(Ord, Blks, ColdV, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Acc;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Minsts = al_at(Blk, 4),
            Nm = al_len(Minsts),
            xa_air_ra_trap_cands(
                al_cdr(Ord),
                Blks,
                ColdV,
                case ((not (Bid =:= 0)) andalso
                    (Nm > 0) andalso
                    al_truthy(al_at(ColdV, Bid)) andalso
                    al_null(al_at(Blk, 5)) andalso
                    al_null(al_at(Blk, 3)) andalso
                    (not al_truthy(al_at(Blk, 7))) andalso
                    (al_at(al_at(Minsts, al_wrap((Nm - 1))), 0) =:= "trap")) of
                    true -> al_cons(Bid, Acc);
                    false -> Acc
                end
            )
    end.

%% A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
%% no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
xa_air_ra_hoistable_trap_p(Blk, Bid, Preds, ColdV) ->
    Minsts = al_at(Blk, 4),
    Nm = al_len(Minsts),
    Tm = case (Nm > 0) of
        true -> al_at(Minsts, al_wrap((Nm - 1)));
        false -> nil
    end,
    P = maps:get(Bid, Preds, nil),
    case (not (Bid =:= 0)) of
        true ->
            case (not (Tm =:= nil orelse Tm =:= [])) of
                true ->
                    case (al_at(Tm, 0) =:= "trap") of
                        true ->
                            case al_null(al_at(Blk, 5)) of
                                true ->
                                    case al_null(al_at(Blk, 3)) of
                                        true ->
                                            case (not al_truthy(al_at(Blk, 7))) of
                                                true ->
                                                    case al_truthy(al_at(ColdV, Bid)) of
                                                        true ->
                                                            (is_number(P) andalso
                                                                (P >= 0) andalso
                                                                (not al_truthy(xa_air_ra_minsts_flag_p(Minsts, 0, Nm, 243))) andalso
                                                                (not al_truthy(xa_air_ra_minsts_no_live_in_p(Minsts, 0, Nm, #{}))));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags.
xa_air_ra_minsts_flag_p(Minsts, I, N, Mask) ->
    case (I >= N) of
        true -> nil;
        false -> case (not ((al_at(al_at(Minsts, I), 4) band Mask) =:= 0)) of
            true -> true;
            false -> xa_air_ra_minsts_flag_p(Minsts, al_wrap((I + 1)), N, Mask)
        end
    end.

%% Hoisted trap blocks of `ord` as `(vec k hs ps pm)`: their count `k`, their block set `hs`, the block set `ps` of the
%% predecessors to place traps right after and, per such predecessor, the traps (`pm`); only the candidate blocks of the
%% block set `want` (xa-air-ra-trap-cands) can pass xa-air-ra-hoistable-trap-p.
xa_air_ra_trap_hoist_map(Ord, Blks, Want, Preds, ColdV, Hs, Ps, Pm, K) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_vec([K, Hs, Ps, Pm]);
        false ->
            Bid = al_car(Ord),
            case (al_truthy(xa_air_ra_bset_has(Want, Bid)) andalso
                al_truthy(xa_air_ra_hoistable_trap_p(al_at(Blks, Bid), Bid, Preds, ColdV))) of
                true ->
                    P = maps:get(Bid, Preds, nil),
                    xa_air_ra_trap_hoist_map(
                        al_cdr(Ord),
                        Blks,
                        Want,
                        Preds,
                        ColdV,
                        xa_air_ra_bset_add(Hs, Bid),
                        case al_truthy(xa_air_ra_bset_has(Ps, P)) of
                            true -> Ps;
                            false -> xa_air_ra_bset_add(Ps, P)
                        end,
                        al_put(Pm, P, al_cons(Bid, maps:get(P, Pm, nil))),
                        al_wrap((K + 1))
                    );
                false -> xa_air_ra_trap_hoist_map(al_cdr(Ord), Blks, Want, Preds, ColdV, Hs, Ps, Pm, K)
            end
    end.

%% Rebuilds the block order without the hoisted traps (block set `hs`), placing each predecessor's traps (`pm`, keyed
%% by the block set `ps`) right after it.
xa_air_ra_hoist_traps_loop(Ord, Hs, Ps, Pm, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bid = al_car(Ord),
            case al_truthy(xa_air_ra_bset_has(Hs, Bid)) of
                true -> xa_air_ra_hoist_traps_loop(al_cdr(Ord), Hs, Ps, Pm, Acc);
                false ->
                    Hl = case al_truthy(xa_air_ra_bset_has(Ps, Bid)) of
                        true -> maps:get(Bid, Pm, nil);
                        false -> nil
                    end,
                    xa_air_ra_hoist_traps_loop(
                        al_cdr(Ord),
                        Hs,
                        Ps,
                        Pm,
                        case (Hl =:= nil orelse Hl =:= []) of
                            true -> al_cons(Bid, Acc);
                            false -> xa_append_fast(Hl, al_cons(Bid, Acc))
                        end
                    )
            end
    end.

%% Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
xa_air_ra_allocate_opts(Mfn, Target, NeedMovesP) ->
    case al_truthy(xa_air_ra_single_blk_p(Mfn)) of
        true ->
            Order = [0],
            EmptyV = xa_air_list_to_vec([nil]),
            Ivinfo = xa_air_ra_build_intervals_tgt(Mfn, Order, EmptyV, EmptyV, true, Target),
            Ivs = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(Ivinfo), Mfn, Target),
            SortedIvs = xa_air_ra_sort(Ivs, 'iv-start'),
            ClobMap = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(Ivinfo), xa_air_ra_ivinfo_soft(Ivinfo)),
            AllowGcP = ((not al_null(al_at(Mfn, 4))) orelse
                (not al_null(xa_air_ra_ivinfo_safepoints(Ivinfo))) orelse
                (not al_null(xa_air_ra_ivinfo_csps(Ivinfo)))),
            AllowRawRootP = ((not al_truthy(AllowGcP)) andalso (not al_truthy(xa_air_ra_mfn_may_stage_p(Mfn)))),
            St = xa_air_ra_ls_loop(
                SortedIvs,
                xa_air_ra_lx_context(Target, ClobMap, AllowGcP, AllowRawRootP, true),
                xa_air_ra_lx_init_st(Target, nil)
            ),
            Homes = xa_air_ra_lx_spill_homes(St, AllowGcP),
            xa_air_ra_finalize_frame_and_res_used(
                full,
                Mfn,
                Target,
                Order,
                Ivinfo,
                Ivs,
                al_at(Homes, 0),
                al_at(Homes, 1),
                al_at(Homes, 2),
                al_at(Homes, 3),
                true,
                NeedMovesP,
                al_at(St, 4)
            );
        false ->
            Order_1 = xa_air_ra_lin_order(Mfn),
            Liv = xa_air_ra_liveness(Mfn, Order_1, 0),
            case (not al_null(al_nth(3, Liv))) of
                true -> xa_air_ra_allocate_fast_opts(Mfn, Target, NeedMovesP);
                false ->
                    LiveIn = al_nth(0, Liv),
                    LiveOut = al_nth(1, Liv),
                    HasArenaP = case (xa_list_len(Liv) > 4) of
                        true -> al_nth(4, Liv);
                        false -> true
                    end,
                    Ivinfo_1 = xa_air_ra_build_intervals_tgt_opt(Mfn, Order_1, LiveIn, LiveOut, nil, Target, HasArenaP),
                    Ivs_1 = xa_air_ra_prefer_entry_params(xa_air_ra_ivinfo_ivs(Ivinfo_1), Mfn, Target),
                    SortedIvs_1 = xa_air_ra_sort(Ivs_1, 'iv-start'),
                    ClobMap_1 = xa_air_ra_clob_map_with_soft(xa_air_ra_ivinfo_clob_map(Ivinfo_1), xa_air_ra_ivinfo_soft(Ivinfo_1)),
                    AllowGcP_1 = ((not al_null(al_at(Mfn, 4))) orelse
                        (not al_null(al_at(Mfn, 5))) orelse
                        (not al_null(xa_air_ra_ivinfo_safepoints(Ivinfo_1))) orelse
                        (not al_null(xa_air_ra_ivinfo_csps(Ivinfo_1)))),
                    AllowRawRootP_1 = ((not al_truthy(AllowGcP_1)) andalso (not al_truthy(xa_air_ra_mfn_may_stage_p(Mfn)))),
                    St_1 = xa_air_ra_ls_loop(
                        SortedIvs_1,
                        xa_air_ra_lx_context(Target, ClobMap_1, AllowGcP_1, AllowRawRootP_1, true),
                        xa_air_ra_lx_init_st(Target, al_vec([lazy, Order_1, al_at(Mfn, 3), al_at(Mfn, 2)]))
                    ),
                    Homes_1 = xa_air_ra_lx_spill_homes(St_1, AllowGcP_1),
                    xa_air_ra_finalize_frame_and_res_live(
                        full,
                        Mfn,
                        Target,
                        Order_1,
                        Ivinfo_1,
                        Ivs_1,
                        al_at(Homes_1, 0),
                        al_at(Homes_1, 1),
                        al_at(Homes_1, 2),
                        al_at(Homes_1, 3),
                        nil,
                        NeedMovesP,
                        al_at(St_1, 4),
                        LiveIn
                    )
            end
    end.

%% Full linear-scan register allocator entry point with move-list generation enabled.
xa_air_ra_allocate(Mfn, Target) ->
    xa_air_ra_allocate_opts(Mfn, Target, true).

%% Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
xa_air_ra_fast_mark_ecs(Ecs, CrossM) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> CrossM;
        false ->
            Pairs = al_nth(1, al_car(Ecs)),
            xa_air_ra_fast_mark_ecs(al_cdr(Ecs), xa_air_ra_fast_mark_ec_pairs(Pairs, CrossM))
    end.

%% Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
xa_air_ra_fast_mark_ec_pairs(Pairs, CrossM) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> CrossM;
        false ->
            P = al_car(Pairs),
            Cm1 = al_put(al_put(CrossM, al_cdr(P), true), al_car(P), true),
            xa_air_ra_fast_mark_ec_pairs(al_cdr(Pairs), Cm1)
    end.

%% Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
xa_air_ra_fast_scan_uses(Uses, Ipos, Bid, SpCnt, CallCnt, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, FixedM, Spans) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> [CrossM, SpCrossM, CallCrossM, FixedM, Spans];
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            Db = maps:get(Vid, DefBlk, nil),
            CrossP = ((Db =:= nil orelse Db =:= []) orelse (not (Db =:= Bid))),
            Cm1 = case al_truthy(CrossP) of
                true -> al_put(CrossM, Vid, true);
                false -> CrossM
            end,
            Dsp = maps:get(Vid, DefSpM, nil),
            Dc = maps:get(Vid, DefCallM, nil),
            Spm1 = case ((not (Dsp =:= nil orelse Dsp =:= [])) andalso (SpCnt > Dsp)) of
                true -> al_put(SpCrossM, Vid, true);
                false -> SpCrossM
            end,
            Clm1 = case ((not (Dc =:= nil orelse Dc =:= [])) andalso (CallCnt > Dc)) of
                true -> al_put(CallCrossM, Vid, true);
                false -> CallCrossM
            end,
            Fm1 = case ((is_list(Con) andalso Con =/= []) andalso
                (al_car(Con) =:= fixed) andalso
                (not maps:is_key(Vid, FixedM))) of
                true -> al_put(FixedM, Vid, al_nth(1, Con));
                false -> FixedM
            end,
            Sp1 = xa_air_ra_iv_extend_span(Vid, Ipos, Spans),
            xa_air_ra_fast_scan_uses(
                al_cdr(Uses),
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                DefBlk,
                Cm1,
                Spm1,
                Clm1,
                DefSpM,
                DefCallM,
                Fm1,
                Sp1
            )
    end.

%% Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
xa_air_ra_fast_scan_defs(Defs, Ipos, Bid, SpCnt, CallCnt, CurRid, DefBlk, CrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> [DefBlk, CrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans];
        false ->
            D = al_car(Defs),
            Vid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Cm1 = case maps:is_key(Vid, DefBlk) of
                true -> al_put(CrossM, Vid, true);
                false -> CrossM
            end,
            Db1 = al_put(DefBlk, Vid, Bid),
            Dsp1 = al_put(DefSpM, Vid, SpCnt),
            Dc1 = al_put(DefCallM, Vid, CallCnt),
            Am1 = case (not (CurRid =:= nil orelse CurRid =:= [])) of
                true -> al_put(ArenaM, Vid, CurRid);
                false -> ArenaM
            end,
            Fm1 = case ((is_list(Con) andalso Con =/= []) andalso
                (al_car(Con) =:= fixed) andalso
                (not maps:is_key(Vid, FixedM))) of
                true -> al_put(FixedM, Vid, al_nth(1, Con));
                false -> FixedM
            end,
            Sp1 = xa_air_ra_iv_extend_span(Vid, Dpos, Spans),
            xa_air_ra_fast_scan_defs(
                al_cdr(Defs),
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                CurRid,
                Db1,
                Cm1,
                Dsp1,
                Dc1,
                Am1,
                Fm1,
                Sp1
            )
    end.

%% Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
xa_air_ra_fast_scan_insts(Minsts, I, N, BlkStart, Bid, IdMap, SpCnt, CallCnt, Astk, FlagOpen, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc) ->
    case (I >= N) of
        true ->
            BlkEnd = al_wrap((BlkStart + al_wrap((2 * al_wrap((N + 1)))))),
            FrAcc1 = case (FlagOpen =:= nil orelse FlagOpen =:= []) of
                true -> FrAcc;
                false -> al_cons(al_cons(FlagOpen, BlkEnd), FrAcc)
            end,
            [
                BlkEnd,
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                DefSpM,
                DefCallM,
                ArenaM,
                FixedM,
                Spans,
                FrAcc1,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc
            ];
        false ->
            Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
            Mi = al_at(Minsts, I),
            Uses = al_at(Mi, 1),
            Defs = al_at(Mi, 2),
            Clobs = al_at(Mi, 3),
            Fl = al_at(Mi, 4),
            TcallP = case ((Fl band 3) =:= 0) of
                true -> nil;
                false -> xa_air_v_tailcall_op_p(al_at(Mi, 0))
            end,
            SpP = ((not al_truthy(TcallP)) andalso (not ((Fl band 1) =:= 0))),
            CallP = ((not al_truthy(TcallP)) andalso (not ((Fl band 2) =:= 0))),
            FdefP = (not ((Fl band 4) =:= 0)),
            FuseP = (not ((Fl band 8) =:= 0)),
            AenterP = (not ((Fl band 16) =:= 0)),
            AexitP = (not ((Fl band 32) =:= 0)),
            FclobAcc1 = case ((not (FlagOpen =:= nil orelse FlagOpen =:= [])) andalso
                (not al_truthy(FuseP)) andalso
                (al_truthy(FdefP) orelse al_truthy(CallP) orelse al_truthy(xa_air_ra_in_list_p("flags", Clobs)))) of
                true -> al_cons(Ipos, FclobAcc);
                false -> FclobAcc
            end,
            FrAcc1_1 = case (al_truthy(FuseP) andalso (not (FlagOpen =:= nil orelse FlagOpen =:= []))) of
                true -> al_cons(al_cons(FlagOpen, Ipos), FrAcc);
                false -> FrAcc
            end,
            FlagOpen1 = case al_truthy(FdefP) of
                true -> Ipos;
                false -> case al_truthy(FuseP) of
                    true -> nil;
                    false -> FlagOpen
                end
            end,
            Ur = xa_air_ra_fast_scan_uses(
                Uses,
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                DefSpM,
                DefCallM,
                FixedM,
                Spans
            ),
            Cross1 = al_nth(0, Ur),
            SpCross1 = al_nth(1, Ur),
            CallCross1 = al_nth(2, Ur),
            Fixed1 = al_nth(3, Ur),
            Spans1 = al_nth(4, Ur),
            SpCnt1 = case al_truthy(SpP) of
                true -> al_wrap((SpCnt + 1));
                false -> SpCnt
            end,
            CallCnt1 = case al_truthy(CallP) of
                true -> al_wrap((CallCnt + 1));
                false -> CallCnt
            end,
            ClosingRid = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                true -> al_car(Astk);
                false -> nil
            end,
            AstkAfterExit = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                true -> al_cdr(Astk);
                false -> Astk
            end,
            DefRid = case (is_list(AstkAfterExit) andalso AstkAfterExit =/= []) of
                true -> al_car(AstkAfterExit);
                false -> nil
            end,
            Dr = xa_air_ra_fast_scan_defs(
                Defs,
                Ipos,
                Bid,
                SpCnt1,
                CallCnt1,
                DefRid,
                DefBlk,
                Cross1,
                DefSpM,
                DefCallM,
                ArenaM,
                Fixed1,
                Spans1
            ),
            DefBlk1 = al_nth(0, Dr),
            Cross2 = al_nth(1, Dr),
            DefSp1 = al_nth(2, Dr),
            DefCall1 = al_nth(3, Dr),
            Arena1 = al_nth(4, Dr),
            Fixed2 = al_nth(5, Dr),
            Spans2 = al_nth(6, Dr),
            AstkNext = case al_truthy(AenterP) of
                true ->
                    Rid0 = maps:get(xa_air_ra_arena_id_key(Bid, I), IdMap, nil),
                    Rid = case (Rid0 =:= nil orelse Rid0 =:= []) of
                        true -> 1;
                        false -> Rid0
                    end,
                    al_cons(Rid, AstkAfterExit);
                false -> AstkAfterExit
            end,
            SpAcc1 = case al_truthy(SpP) of
                true -> al_cons(Ipos, SpAcc);
                false -> SpAcc
            end,
            CallAcc1 = case al_truthy(CallP) of
                true -> al_cons(Ipos, CallAcc);
                false -> CallAcc
            end,
            ClobAcc1 = case (Clobs =:= nil orelse Clobs =:= []) of
                true -> ClobAcc;
                false -> al_cons(al_cons(Ipos, Clobs), ClobAcc)
            end,
            AeAcc1 = case al_truthy(AexitP) of
                true -> al_cons([Ipos, xa_air_ra_liv_opnds_vids(Defs, nil), ClosingRid], AeAcc);
                false -> AeAcc
            end,
            xa_air_ra_fast_scan_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                BlkStart,
                Bid,
                IdMap,
                SpCnt1,
                CallCnt1,
                AstkNext,
                FlagOpen1,
                DefBlk1,
                Cross2,
                SpCross1,
                CallCross1,
                DefSp1,
                DefCall1,
                Arena1,
                Fixed2,
                Spans2,
                FrAcc1_1,
                SpAcc1,
                CallAcc1,
                ClobAcc1,
                AeAcc1,
                FclobAcc1
            )
    end.

%% Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
xa_air_ra_fast_scan_params(Params, Bid, SpCnt, CallCnt, BlkStart, InRid, DefBlk, CrossM, DefSpM, DefCallM, ArenaM, Spans) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [DefBlk, CrossM, DefSpM, DefCallM, ArenaM, Spans];
        false ->
            Vid = al_car(Params),
            Sp1 = xa_air_ra_iv_extend_span(
                Vid,
                BlkStart,
                xa_air_ra_iv_extend_span(Vid, al_wrap((BlkStart + 1)), Spans)
            ),
            xa_air_ra_fast_scan_params(
                al_cdr(Params),
                Bid,
                SpCnt,
                CallCnt,
                BlkStart,
                InRid,
                al_put(DefBlk, Vid, Bid),
                al_put(CrossM, Vid, true),
                al_put(DefSpM, Vid, SpCnt),
                al_put(DefCallM, Vid, CallCnt),
                case (not (InRid =:= nil orelse InRid =:= [])) of
                    true -> al_put(ArenaM, Vid, InRid);
                    false -> ArenaM
                end,
                Sp1
            )
    end.

%% Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
xa_air_ra_fast_scan_blks(Blks, Ord, IdMap, ArenaIn, CurPos, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc, BlkSpans) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true ->
            [
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                ArenaM,
                FixedM,
                Spans,
                lists:reverse(FrAcc),
                lists:reverse(SpAcc),
                lists:reverse(CallAcc),
                lists:reverse(ClobAcc),
                lists:reverse(AeAcc),
                lists:reverse(FclobAcc),
                BlkSpans
            ];
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            BlkStart = CurPos,
            Astk = maps:get(Bid, ArenaIn, nil),
            InRid = case (is_list(Astk) andalso Astk =/= []) of
                true -> al_car(Astk);
                false -> nil
            end,
            Pr = xa_air_ra_fast_scan_params(
                al_at(Blk, 3),
                Bid,
                0,
                0,
                BlkStart,
                InRid,
                DefBlk,
                CrossM,
                DefSpM,
                DefCallM,
                ArenaM,
                Spans
            ),
            Cm1 = xa_air_ra_fast_mark_ecs(al_at(Blk, 6), al_nth(1, Pr)),
            Minsts = al_at(Blk, 4),
            Ir = xa_air_ra_fast_scan_insts(
                Minsts,
                0,
                al_len(Minsts),
                BlkStart,
                Bid,
                IdMap,
                0,
                0,
                Astk,
                nil,
                al_nth(0, Pr),
                Cm1,
                SpCrossM,
                CallCrossM,
                al_nth(2, Pr),
                al_nth(3, Pr),
                al_nth(4, Pr),
                FixedM,
                al_nth(5, Pr),
                FrAcc,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc
            ),
            BlkEnd = al_nth(0, Ir),
            Bs1 = al_put(BlkSpans, Bid, al_cons(BlkStart, BlkEnd)),
            xa_air_ra_fast_scan_blks(
                Blks,
                al_cdr(Ord),
                IdMap,
                ArenaIn,
                BlkEnd,
                al_nth(1, Ir),
                al_nth(2, Ir),
                al_nth(3, Ir),
                al_nth(4, Ir),
                al_nth(5, Ir),
                al_nth(6, Ir),
                al_nth(7, Ir),
                al_nth(8, Ir),
                al_nth(9, Ir),
                al_nth(10, Ir),
                al_nth(11, Ir),
                al_nth(12, Ir),
                al_nth(13, Ir),
                al_nth(14, Ir),
                al_nth(15, Ir),
                Bs1
            )
    end.

%% Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
xa_air_ra_fast_pick_local(Pool, S, E, ClobMap) ->
    case (Pool =:= nil orelse Pool =:= []) of
        true -> nil;
        false ->
            R = al_car(Pool),
            case al_truthy(xa_air_ra_reg_clobbered_p(R, S, E, ClobMap)) of
                true -> xa_air_ra_fast_pick_local(al_cdr(Pool), S, E, ClobMap);
                false -> al_cons(R, al_cdr(Pool))
            end
    end.

%% Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
xa_air_ra_fast_assign_safe(Vregs, I, N, Target, CrossM, SpCrossM, CallCrossM, ArenaM, FixedM, Spans, DefBlk, ClobMap, AllowGcP, LocMap, GcNext, RawNext, RawSizes, IvAcc, BlkPools) ->
    case (I >= N) of
        true -> [LocMap, GcNext, RawNext, RawSizes, lists:reverse(IvAcc)];
        false ->
            Vr = al_at(Vregs, I),
            Vid = al_at(Vr, 0),
            Rep = al_at(Vr, 2),
            Rk = xa_air_ra_rep_kind(Rep),
            Sph = maps:get(Vid, Spans, nil),
            S = case (Sph =:= nil orelse Sph =:= []) of
                true -> -1;
                false -> al_car(Sph)
            end,
            E = case (Sph =:= nil orelse Sph =:= []) of
                true -> -1;
                false -> al_cdr(Sph)
            end,
            CrossBlkP = maps:is_key(Vid, CrossM),
            CrossSpP = case CrossBlkP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    maps:is_key(Vid, SpCrossM)
            end,
            CrossCallP = case CrossBlkP of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    maps:is_key(Vid, CallCrossM)
            end,
            AbRid = maps:get(Vid, ArenaM, nil),
            Fixed = maps:get(Vid, FixedM, nil),
            Iv = al_vec([Vid, Rep, S, E, CrossSpP, CrossCallP, Fixed, nil, AbRid, CrossBlkP, nil, span]),
            MyBlk0 = maps:get(Vid, DefBlk, nil),
            MyBlk = case (MyBlk0 =:= nil orelse MyBlk0 =:= []) of
                true -> -1;
                false -> MyBlk0
            end,
            Ph = maps:get(MyBlk, BlkPools, nil),
            Lscr = case (Ph =:= nil orelse Ph =:= []) of
                true -> xa_air_ra_tgt_scratch(Target);
                false -> al_car(Ph)
            end,
            Lfp = case (Ph =:= nil orelse Ph =:= []) of
                true -> xa_air_ra_tgt_fp(Target);
                false -> al_cdr(Ph)
            end,
            case (al_truthy(CrossBlkP) orelse al_truthy(CrossSpP) orelse al_truthy(CrossCallP) orelse (S < 0)) of
                true -> case (al_truthy(AllowGcP) andalso (Rk =:= val)) of
                    true ->
                        xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, ['gc-slot', GcNext]),
                            al_wrap((GcNext + 1)),
                            RawNext,
                            RawSizes,
                            al_cons(Iv, IvAcc),
                            BlkPools
                        );
                    false ->
                        Sz = case (Rk =:= simd) of
                            true -> 16;
                            false -> 8
                        end,
                        xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, ['raw-slot', RawNext]),
                            GcNext,
                            al_wrap((RawNext + 1)),
                            al_put(RawSizes, RawNext, Sz),
                            al_cons(Iv, IvAcc),
                            BlkPools
                        )
                end;
                false -> case ((Rk =:= fp) orelse (Rk =:= simd)) of
                    true -> Pick = xa_air_ra_fast_pick_local(Lfp, S, E, ClobMap),
                    case (not (Pick =:= nil orelse Pick =:= [])) of
                        true ->
                            xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, al_car(Pick)),
                                GcNext,
                                RawNext,
                                RawSizes,
                                al_cons(Iv, IvAcc),
                                al_put(BlkPools, MyBlk, al_cons(Lscr, al_cdr(Pick)))
                            );
                        false ->
                            Sz_1 = case (Rk =:= simd) of
                                true -> 16;
                                false -> 8
                            end,
                            xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['raw-slot', RawNext]),
                                GcNext,
                                al_wrap((RawNext + 1)),
                                al_put(RawSizes, RawNext, Sz_1),
                                al_cons(Iv, IvAcc),
                                BlkPools
                            )
                    end;
                    false -> Pick_1 = xa_air_ra_fast_pick_local(Lscr, S, E, ClobMap),
                    case (not (Pick_1 =:= nil orelse Pick_1 =:= [])) of
                        true -> xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, al_car(Pick_1)),
                            GcNext,
                            RawNext,
                            RawSizes,
                            al_cons(Iv, IvAcc),
                            al_put(BlkPools, MyBlk, al_cons(al_cdr(Pick_1), Lfp))
                        );
                        false -> case (al_truthy(AllowGcP) andalso (Rk =:= val)) of
                            true -> xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['gc-slot', GcNext]),
                                al_wrap((GcNext + 1)),
                                RawNext,
                                RawSizes,
                                al_cons(Iv, IvAcc),
                                BlkPools
                            );
                            false -> xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['raw-slot', RawNext]),
                                GcNext,
                                al_wrap((RawNext + 1)),
                                al_put(RawSizes, RawNext, 8),
                                al_cons(Iv, IvAcc),
                                BlkPools
                            )
                        end
                    end
                end
            end
    end.

%% Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
xa_air_ra_allocate_fast_opts(Mfn, Target, NeedMovesP) ->
    Blks = al_at(Mfn, 3),
    Vregs = al_at(Mfn, 2),
    Order = xa_air_ra_lin_order(Mfn),
    Acfg = xa_air_ra_compute_arena_cfg(Blks, Order),
    IdMap = al_car(Acfg),
    ArenaIn = al_cdr(Acfg),
    Scan = xa_air_ra_fast_scan_blks(
        Blks,
        Order,
        IdMap,
        ArenaIn,
        0,
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        #{}
    ),
    DefBlk = al_nth(0, Scan),
    CrossM = al_nth(1, Scan),
    SpCrossM = al_nth(2, Scan),
    CallCrossM = al_nth(3, Scan),
    ArenaM = al_nth(4, Scan),
    FixedM = al_nth(5, Scan),
    Spans = al_nth(6, Scan),
    FrList = al_nth(7, Scan),
    SpList = al_nth(8, Scan),
    CallList = al_nth(9, Scan),
    ClobList = al_nth(10, Scan),
    AeList = al_nth(11, Scan),
    FclobList = al_nth(12, Scan),
    BlkSpans = al_nth(13, Scan),
    ClobMap = xa_air_ra_build_clob_map(Target, SpList, CallList, ClobList),
    Csps = xa_air_ra_csp_positions(Order, Blks, BlkSpans, nil),
    AllowGcP = ((not al_null(al_at(Mfn, 4))) orelse
        (not al_null(al_at(Mfn, 5))) orelse
        (not (SpList =:= nil orelse SpList =:= [])) orelse
        (not (Csps =:= nil orelse Csps =:= []))),
    Ares = xa_air_ra_fast_assign_safe(
        Vregs,
        0,
        al_len(Vregs),
        Target,
        CrossM,
        SpCrossM,
        CallCrossM,
        ArenaM,
        FixedM,
        Spans,
        DefBlk,
        ClobMap,
        AllowGcP,
        #{},
        0,
        0,
        #{},
        nil,
        #{}
    ),
    Ivs = al_nth(4, Ares),
    Ivinfo = al_vec([
        'ra-ivinfo',
        Ivs,
        FrList,
        SpList,
        CallList,
        ClobList,
        AeList,
        BlkSpans,
        #{},
        FclobList,
        Csps
    ]),
    xa_air_ra_finalize_frame_and_res_opts(
        fast,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        al_nth(0, Ares),
        al_nth(1, Ares),
        al_nth(2, Ares),
        al_nth(3, Ares),
        nil,
        NeedMovesP
    ).

%% Fast O(N) sandbox register allocator entry point with move-list generation enabled.
xa_air_ra_allocate_fast(Mfn, Target) ->
    xa_air_ra_allocate_fast_opts(Mfn, Target, true).

%% Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
%% Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
xa_air_ra_chk_loc_allowed_p(Rk, CrossSp, CrossCall, CountedP, Loc, Target) ->
    case (Rk =:= val) of
        true -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
            true -> CountedP;
            false -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                true -> (not al_truthy(CountedP));
                false -> case is_list(Loc) of
                    true -> Cls = xa_air_ra_tgt_reg_class(Target, Loc),
                    case (Cls =:= root) of
                        true -> true;
                        false -> case (Cls =:= scratch) of
                            true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
        end;
        false -> case (Rk =:= 'raw-int') of
            true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                true -> true;
                false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                    true -> nil;
                    false -> case is_list(Loc) of
                        true -> Cls_1 = xa_air_ra_tgt_reg_class(Target, Loc),
                        case (Cls_1 =:= rawsave) of
                            true -> true;
                            false -> case (Cls_1 =:= root) of
                                true -> (not al_truthy(CountedP));
                                false -> case (Cls_1 =:= scratch) of
                                    true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                    false -> nil
                                end
                            end
                        end;
                        false -> nil
                    end
                end
            end;
            false -> case (Rk =:= fp) of
                true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                    true -> true;
                    false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                        true -> nil;
                        false -> case is_list(Loc) of
                            true -> Cls_2 = xa_air_ra_tgt_reg_class(Target, Loc),
                            case (Cls_2 =:= fpsave) of
                                true -> true;
                                false -> case (Cls_2 =:= fp) of
                                    true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> case (Rk =:= simd) of
                    true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                        true -> true;
                        false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                            true -> nil;
                            false -> case is_list(Loc) of
                                true -> Cls_3 = xa_air_ra_tgt_reg_class(Target, Loc),
                                ((Cls_3 =:= fp) andalso (not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                false -> nil
                            end
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
xa_air_ra_chk_saved_roots_set(SavedRoots, CountedP, M) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> M;
        false ->
            It = al_car(SavedRoots),
            R = case (al_truthy(CountedP) andalso (is_list(It) andalso It =/= [])) of
                true -> al_cdr(It);
                false -> It
            end,
            xa_air_ra_chk_saved_roots_set(al_cdr(SavedRoots), CountedP, al_put(M, R, true))
    end.

%% Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
xa_air_ra_chk_all_present(Regs, SavedM, Label, Errs) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Errs;
        false ->
            R = al_car(Regs),
            case (not maps:is_key(R, SavedM)) of
                true ->
                    xa_air_ra_chk_all_present(
                        al_cdr(Regs),
                        SavedM,
                        Label,
                        al_cons((Label ++ (": missing saved reg " ++ R)), Errs)
                    );
                false -> xa_air_ra_chk_all_present(al_cdr(Regs), SavedM, Label, Errs)
            end
    end.

%% Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
xa_air_ra_chk_loc_vec(Vregs, I, N, LocVec, LocMap, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            Mloc = maps:get(Vid, LocMap, nil),
            Vloc = al_at(LocVec, I),
            case (Mloc =:= Vloc) of
                true -> xa_air_ra_chk_loc_vec(Vregs, al_wrap((I + 1)), N, LocVec, LocMap, Errs);
                false ->
                    xa_air_ra_chk_loc_vec(
                        Vregs,
                        al_wrap((I + 1)),
                        N,
                        LocVec,
                        LocMap,
                        al_cons(("loc-vec mismatch at index " ++ al_str(I)), Errs)
                    )
            end
    end.

%% Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
xa_air_ra_chk_ivs_loop(Ivs, LocMap, Target, CountedP, KRoots, NGcSlots, SavedRootM, SavedRawM, SavedFpM, ClobMap, Buckets, RawSizes, Errs) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> [Buckets, RawSizes, Errs];
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            S = al_at(Iv, 2),
            E = al_at(Iv, 3),
            CrossSp = al_at(Iv, 4),
            CrossCall = al_at(Iv, 5),
            MustSpill = al_at(Iv, 9),
            Loc = maps:get(Vid, LocMap, nil),
            case (Loc =:= nil orelse Loc =:= []) of
                true ->
                    xa_air_ra_chk_ivs_loop(
                        al_cdr(Ivs),
                        LocMap,
                        Target,
                        CountedP,
                        KRoots,
                        NGcSlots,
                        SavedRootM,
                        SavedRawM,
                        SavedFpM,
                        ClobMap,
                        Buckets,
                        RawSizes,
                        al_cons(("missing allocation for vreg " ++ al_str(Vid)), Errs)
                    );
                false ->
                    Errs1 = case (is_list(Loc) andalso
                        (al_truthy(xa_air_ra_tgt_is_pinned_p(Target, Loc)) orelse
                            al_truthy(xa_air_ra_tgt_is_reserved_p(Target, Loc)))) of
                        true -> al_cons(("pinned/reserved reg assigned to vreg " ++ (al_str(Vid) ++ (": " ++ Loc))), Errs);
                        false -> Errs
                    end,
                    Errs2 = case (not al_truthy(xa_air_ra_chk_loc_allowed_p(Rk, CrossSp, CrossCall, CountedP, Loc, Target))) of
                        true -> al_cons(("R1/R2 violation on vreg " ++ (al_str(Vid) ++ (" loc=" ++ format_sexp(Loc)))), Errs1);
                        false -> Errs1
                    end,
                    Errs3 = case (al_truthy(MustSpill) andalso (not al_truthy(xa_air_ra_any_slot_p(Loc)))) of
                        true -> al_cons(("catch handler live-in not spilled for vreg " ++ al_str(Vid)), Errs2);
                        false -> Errs2
                    end,
                    Errs4 = case is_list(Loc) of
                        true ->
                            case (al_truthy(xa_air_ra_tgt_is_root_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedRootM))) of
                                true -> al_cons(("R4 violation: used root reg not in saved-roots: " ++ Loc), Errs3);
                                false -> case (al_truthy(xa_air_ra_tgt_is_rawsave_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedRawM))) of
                                    true -> al_cons(("used rawsave reg not in saved-rawsave: " ++ Loc), Errs3);
                                    false -> case (al_truthy(xa_air_ra_tgt_is_fpsave_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedFpM))) of
                                        true -> al_cons(("used fpsave reg not in saved-fpsave: " ++ Loc), Errs3);
                                        false -> Errs3
                                    end
                                end
                            end;
                        false -> Errs3
                    end,
                    Errs5 = case (al_truthy(xa_air_ra_gc_slot_p(Loc)) andalso
                        ((not al_truthy(CountedP)) orelse (al_nth(1, Loc) < KRoots) orelse (al_nth(1, Loc) >= NGcSlots))) of
                        true -> al_cons(("R4 violation: gc-slot out of range or collides with saved-roots: " ++ format_sexp(Loc)), Errs4);
                        false -> Errs4
                    end,
                    Errs6 = case (is_list(Loc) andalso (S >= 0) andalso al_truthy(xa_air_ra_iv_clobbered_p(Loc, Iv, ClobMap))) of
                        true -> al_cons(("clobber violation on vreg " ++ (al_str(Vid) ++ (" reg=" ++ Loc))), Errs5);
                        false -> Errs5
                    end,
                    RawSizes1 = case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                        true ->
                            Slot = al_nth(1, Loc),
                            Sz = case (Rk =:= simd) of
                                true -> 16;
                                false -> 8
                            end,
                            PrevSz0 = maps:get(Slot, RawSizes, nil),
                            PrevSz = case (PrevSz0 =:= nil orelse PrevSz0 =:= []) of
                                true -> 0;
                                false -> PrevSz0
                            end,
                            case (Sz > PrevSz) of
                                true -> al_put(RawSizes, Slot, Sz);
                                false -> RawSizes
                            end;
                        false -> RawSizes
                    end,
                    Buckets1 = case ((S >= 0) andalso (not is_list(Loc))) of
                        true ->
                            Cur = maps:get(Loc, Buckets, nil),
                            al_put(Buckets, Loc, al_cons(Iv, Cur));
                        false -> Buckets
                    end,
                    xa_air_ra_chk_ivs_loop(
                        al_cdr(Ivs),
                        LocMap,
                        Target,
                        CountedP,
                        KRoots,
                        NGcSlots,
                        SavedRootM,
                        SavedRawM,
                        SavedFpM,
                        ClobMap,
                        Buckets1,
                        RawSizes1,
                        Errs6
                    )
            end
    end.

%% Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
%% slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
%% `(param . source)` pairs), which shares the register by making that edge copy a self-move.
xa_air_ra_chk_bucket_sorted(SortedIvs, PrevIv, Loc, AdjM, Errs) ->
    case (SortedIvs =:= nil orelse SortedIvs =:= []) of
        true -> Errs;
        false ->
            Cur = al_car(SortedIvs),
            case ((not (PrevIv =:= nil orelse PrevIv =:= [])) andalso
                (al_at(Cur, 2) =< al_at(PrevIv, 3)) andalso
                (not ((al_at(Cur, 2) =:= al_at(PrevIv, 3)) andalso
                    maps:is_key(al_cons(al_at(Cur, 0), al_at(PrevIv, 0)), AdjM)))) of
                true ->
                    xa_air_ra_chk_bucket_sorted(
                        al_cdr(SortedIvs),
                        case (al_at(Cur, 3) >= al_at(PrevIv, 3)) of
                            true -> Cur;
                            false -> PrevIv
                        end,
                        Loc,
                        AdjM,
                        al_cons(("overlap at loc " ++ (format_sexp(Loc) ++ (" between vregs " ++ (al_str(al_at(PrevIv, 0)) ++ (" and " ++ al_str(al_at(Cur, 0))))))), Errs)
                    );
                false ->
                    xa_air_ra_chk_bucket_sorted(
                        al_cdr(SortedIvs),
                        case ((PrevIv =:= nil orelse PrevIv =:= []) orelse (al_at(Cur, 3) >= al_at(PrevIv, 3))) of
                            true -> Cur;
                            false -> PrevIv
                        end,
                        Loc,
                        AdjM,
                        Errs
                    )
            end
    end.

%% Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
xa_air_ra_chk_adj_pairs(Pairs, M) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> M;
        false -> case (al_car(al_car(Pairs)) =:= al_cdr(al_car(Pairs))) of
            true -> xa_air_ra_chk_adj_pairs(al_cdr(Pairs), M);
            false -> xa_air_ra_chk_adj_pairs(
                al_cdr(Pairs),
                al_put(M, al_cons(al_car(al_car(Pairs)), al_cdr(al_car(Pairs))), true)
            )
        end
    end.

%% Builds the `(param . source)` edge-copy pair set over all blocks.
xa_air_ra_chk_adj_blks(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_ra_chk_adj_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_air_ra_chk_adj_ecs(al_at(al_at(Blks, I), 6), M)
            )
    end.

%% Adds one block's edge-copy lists to the pair set.
xa_air_ra_chk_adj_ecs(Ecs, M) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> M;
        false -> xa_air_ra_chk_adj_ecs(al_cdr(Ecs), xa_air_ra_chk_adj_pairs(al_nth(1, al_car(Ecs)), M))
    end.

%% Runs non-overlap verification across every physical register and stack slot bucket.
xa_air_ra_chk_all_buckets(Keys, Buckets, AdjM, Errs) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(Keys),
            Ivs = maps:get(Loc, Buckets, nil),
            Sorted = xa_air_ra_sort(Ivs, 'iv-start'),
            Errs1 = xa_air_ra_chk_bucket_sorted(Sorted, nil, Loc, AdjM, Errs),
            xa_air_ra_chk_all_buckets(al_cdr(Keys), Buckets, AdjM, Errs1)
    end.

%% Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
xa_air_ra_chk_saved_root_slots_order(SavedRoots, Idx, Errs) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> Errs;
        false ->
            It = al_car(SavedRoots),
            case ((is_list(It) andalso It =/= []) andalso (al_car(It) =:= Idx)) of
                true -> xa_air_ra_chk_saved_root_slots_order(al_cdr(SavedRoots), al_wrap((Idx + 1)), Errs);
                false ->
                    xa_air_ra_chk_saved_root_slots_order(
                        al_cdr(SavedRoots),
                        al_wrap((Idx + 1)),
                        al_cons(("R4 violation: saved-root slot mismatch at index " ++ al_str(Idx)), Errs)
                    )
            end
    end.

%% Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
xa_air_ra_chk_moves_flags(Moves, FlagRanges, Errs) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> Errs;
        false ->
            Mv = al_car(Moves),
            Pos = al_nth(0, Mv),
            Kind = al_nth(2, Mv),
            InFlFlag = al_nth(5, Mv),
            Flav = al_nth(6, Mv),
            IsPre = ((Kind =:= reload) orelse (Kind =:= 'fixup-in') orelse (Kind =:= 'tied-copy')),
            NeedNoflags = case al_truthy(IsPre) of
                true -> xa_air_ra_in_flag_pre_p(Pos, FlagRanges);
                false -> xa_air_ra_in_flag_post_p(Pos, FlagRanges)
            end,
            case (al_truthy(NeedNoflags) andalso
                ((not al_truthy(InFlFlag)) orelse (not (Flav =:= 'mov-noflags')))) of
                true ->
                    xa_air_ra_chk_moves_flags(
                        al_cdr(Moves),
                        FlagRanges,
                        al_cons(("flag-liveness violation at pos " ++ al_str(Pos)), Errs)
                    );
                false -> xa_air_ra_chk_moves_flags(al_cdr(Moves), FlagRanges, Errs)
            end
    end.

%% Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
xa_air_ra_chk_flag_clobs(Fclobs, Errs) ->
    case (Fclobs =:= nil orelse Fclobs =:= []) of
        true -> Errs;
        false ->
            xa_air_ra_chk_flag_clobs(
                al_cdr(Fclobs),
                al_cons(("flag-clobbering MIR op inside flag-live range at pos " ++ al_str(al_car(Fclobs))), Errs)
            )
    end.

%% Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
xa_air_ra_chk_index_moves(Moves, M) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> M;
        false ->
            Mv = al_car(Moves),
            K = [al_nth(0, Mv), al_nth(1, Mv), al_nth(2, Mv)],
            xa_air_ra_chk_index_moves(al_cdr(Moves), al_put(M, K, Mv))
    end.

%% Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
xa_air_ra_chk_inst_uses_con(Uses, Ipos, LocMap, MvMap, Errs) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Errs;
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true ->
                    Preg = al_nth(1, Con),
                    Loc = maps:get(Vid, LocMap, nil),
                    case (Loc =:= Preg) of
                        true -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs);
                        false ->
                            Mv = maps:get([Ipos, Vid, 'fixup-in'], MvMap, nil),
                            case ((not (Mv =:= nil orelse Mv =:= [])) andalso
                                (al_nth(3, Mv) =:= Preg) andalso
                                (al_nth(4, Mv) =:= Loc)) of
                                true -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs);
                                false ->
                                    xa_air_ra_chk_inst_uses_con(
                                        al_cdr(Uses),
                                        Ipos,
                                        LocMap,
                                        MvMap,
                                        al_cons(("fixed use constraint unlowered for vreg " ++ (al_str(Vid) ++ (" at pos " ++ al_str(Ipos)))), Errs)
                                    )
                            end
                    end;
                false -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs)
            end
    end.

%% Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
xa_air_ra_chk_inst_defs_con(Defs, Uses, Ipos, LocMap, MvMap, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            D = al_car(Defs),
            Dvid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Dloc = maps:get(Dvid, LocMap, nil),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> Preg = al_nth(1, Con),
                case (Dloc =:= Preg) of
                    true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                    false ->
                        Mv = maps:get([Dpos, Dvid, 'fixup-out'], MvMap, nil),
                        case ((not (Mv =:= nil orelse Mv =:= [])) andalso
                            (al_nth(3, Mv) =:= Dloc) andalso
                            (al_nth(4, Mv) =:= Preg)) of
                            true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                            false ->
                                xa_air_ra_chk_inst_defs_con(
                                    al_cdr(Defs),
                                    Uses,
                                    Ipos,
                                    LocMap,
                                    MvMap,
                                    al_cons(("fixed def constraint unlowered for vreg " ++ (al_str(Dvid) ++ (" at pos " ++ al_str(Dpos)))), Errs)
                                )
                        end
                end;
                false -> case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= tied) andalso al_pairp(al_cdr(Con))) of
                    true -> Uidx = al_nth(1, Con),
                    case (is_number(Uidx) andalso (Uidx >= 0) andalso (Uidx < xa_list_len(Uses))) of
                        true ->
                            Uvid = al_at(al_nth(Uidx, Uses), 1),
                            Uloc = maps:get(Uvid, LocMap, nil),
                            case (Dloc =:= Uloc) of
                                true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                                false ->
                                    Mv_1 = maps:get([Ipos, Dvid, 'tied-copy'], MvMap, nil),
                                    case ((not (Mv_1 =:= nil orelse Mv_1 =:= [])) andalso
                                        (al_nth(3, Mv_1) =:= Dloc) andalso
                                        (al_nth(4, Mv_1) =:= Uloc)) of
                                        true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                                        false ->
                                            xa_air_ra_chk_inst_defs_con(
                                                al_cdr(Defs),
                                                Uses,
                                                Ipos,
                                                LocMap,
                                                MvMap,
                                                al_cons(("tied def constraint unlowered for vreg " ++ (al_str(Dvid) ++ (" at pos " ++ al_str(Ipos)))), Errs)
                                            )
                                    end
                            end;
                        false -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs)
                    end;
                    false -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs)
                end
            end
    end.

%% Audits operand constraint satisfaction across every instruction in one basic block.
xa_air_ra_chk_constraints_insts(Minsts, I, N, Bstart, LocMap, MvMap, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Ipos = al_wrap((Bstart + al_wrap((2 * al_wrap((I + 1)))))),
            Mi = al_at(Minsts, I),
            Uses = al_at(Mi, 1),
            Defs = al_at(Mi, 2),
            _Th1 = Errs,
            _Th2 = xa_air_ra_chk_inst_uses_con(Uses, Ipos, LocMap, MvMap, _Th1),
            _Th3 = xa_air_ra_chk_inst_defs_con(Defs, Uses, Ipos, LocMap, MvMap, _Th2),
            xa_air_ra_chk_constraints_insts(Minsts, al_wrap((I + 1)), N, Bstart, LocMap, MvMap, _Th3)
    end.

%% Audits operand constraint lowering across all blocks in RPO order.
xa_air_ra_chk_constraints_blks(Blks, Ord, BlkSpans, LocMap, MvMap, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Errs;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Bh = maps:get(Bid, BlkSpans, nil),
            Bstart = case (Bh =:= nil orelse Bh =:= []) of
                true -> 0;
                false -> al_car(Bh)
            end,
            Minsts = al_at(Blk, 4),
            xa_air_ra_chk_constraints_blks(
                Blks,
                al_cdr(Ord),
                BlkSpans,
                LocMap,
                MvMap,
                xa_air_ra_chk_constraints_insts(Minsts, 0, al_len(Minsts), Bstart, LocMap, MvMap, Errs)
            )
    end.

%% Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
xa_air_ra_chk_ae_find(AePos, ScrubPlan) ->
    case (ScrubPlan =:= nil orelse ScrubPlan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(ScrubPlan)) =:= AePos) of
            true -> al_car(ScrubPlan);
            false -> xa_air_ra_chk_ae_find(AePos, al_cdr(ScrubPlan))
        end
    end.

%% Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
xa_air_ra_chk_ae_missing(Expected, ScrubM, AePos, Errs) ->
    case (Expected =:= nil orelse Expected =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(Expected),
            case (not maps:is_key(Loc, ScrubM)) of
                true ->
                    xa_air_ra_chk_ae_missing(
                        al_cdr(Expected),
                        ScrubM,
                        AePos,
                        al_cons(("arena-exit scrub missing loc " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(AePos)))), Errs)
                    );
                false -> xa_air_ra_chk_ae_missing(al_cdr(Expected), ScrubM, AePos, Errs)
            end
    end.

%% Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
xa_air_ra_chk_ae_live(ScrubLocs, LiveLocs, AePos, Errs) ->
    case (ScrubLocs =:= nil orelse ScrubLocs =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(ScrubLocs),
            case maps:is_key(Loc, LiveLocs) of
                true ->
                    xa_air_ra_chk_ae_live(
                        al_cdr(ScrubLocs),
                        LiveLocs,
                        AePos,
                        al_cons(("arena-exit scrub overwrites live loc " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(AePos)))), Errs)
                    );
                false -> xa_air_ra_chk_ae_live(al_cdr(ScrubLocs), LiveLocs, AePos, Errs)
            end
    end.

%% Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
xa_air_ra_chk_arena_h_edges(HEdges, Bid, Nblks, ArenaIn, Errs) ->
    case (HEdges =:= nil orelse HEdges =:= []) of
        true -> Errs;
        false ->
            He = al_car(HEdges),
            Hid = al_nth(0, He),
            HStk = al_nth(1, He),
            case ((Hid >= 0) andalso
                (Hid < Nblks) andalso
                ((not maps:is_key(Hid, ArenaIn)) orelse (not (maps:get(Hid, ArenaIn, nil) =:= HStk)))) of
                true ->
                    xa_air_ra_chk_arena_h_edges(
                        al_cdr(HEdges),
                        Bid,
                        Nblks,
                        ArenaIn,
                        al_cons(("arena-cfg handler stack mismatch from block " ++ (al_str(Bid) ++ (" to " ++ al_str(Hid)))), Errs)
                    );
                false -> xa_air_ra_chk_arena_h_edges(al_cdr(HEdges), Bid, Nblks, ArenaIn, Errs)
            end
    end.

%% Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
%% entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
xa_air_ra_chk_arena_succ_edges(Succs, Bid, OutStk, Nblks, ArenaIn, Errs) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Errs;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso
                (S < Nblks) andalso
                ((not maps:is_key(S, ArenaIn)) orelse (not (maps:get(S, ArenaIn, nil) =:= OutStk)))) of
                true ->
                    xa_air_ra_chk_arena_succ_edges(
                        al_cdr(Succs),
                        Bid,
                        OutStk,
                        Nblks,
                        ArenaIn,
                        al_cons(("arena-cfg edge stack mismatch from block " ++ (al_str(Bid) ++ (" to " ++ al_str(S)))), Errs)
                    );
                false -> xa_air_ra_chk_arena_succ_edges(al_cdr(Succs), Bid, OutStk, Nblks, ArenaIn, Errs)
            end
    end.

%% Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
xa_air_ra_chk_arena_cfg_blks(Ord, Blks, Nblks, IdMap, ArenaIn, CstkIn, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Errs;
        false ->
            Bid = al_car(Ord),
            case (not maps:is_key(Bid, ArenaIn)) of
                true -> xa_air_ra_chk_arena_cfg_blks(al_cdr(Ord), Blks, Nblks, IdMap, ArenaIn, CstkIn, Errs);
                false ->
                    Blk = al_at(Blks, Bid),
                    Minsts = xa_air_ra_mblk_minsts(Blk),
                    Step = xa_air_ra_arena_blk_step(
                        Minsts,
                        0,
                        al_len(Minsts),
                        Bid,
                        IdMap,
                        maps:get(Bid, ArenaIn, nil),
                        maps:get(Bid, CstkIn, nil),
                        xa_air_ra_mblk_catch_enters(Blk),
                        nil
                    ),
                    _Th1 = Errs,
                    _Th2 = xa_air_ra_chk_arena_h_edges(al_at(Step, 2), Bid, Nblks, ArenaIn, _Th1),
                    _Th3 = xa_air_ra_chk_arena_succ_edges(
                        xa_air_ra_mblk_norm_succs(Blk),
                        Bid,
                        al_at(Step, 0),
                        Nblks,
                        ArenaIn,
                        _Th2
                    ),
                    xa_air_ra_chk_arena_cfg_blks(al_cdr(Ord), Blks, Nblks, IdMap, ArenaIn, CstkIn, _Th3)
            end
    end.

%% Independent region-based scrub verification
%% Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
%% val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
xa_air_ra_chk_arena_exits(AeList, ScrubPlan, Ivs, LocMap, Target, AeM, Errs) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> Errs;
        false ->
            Ae = al_car(AeList),
            AePos = al_nth(0, Ae),
            ResVids = al_nth(1, Ae),
            ClosingRid = al_nth(2, Ae),
            Lm0 = maps:get(AePos, AeM, nil),
            LiveLocs = case (Lm0 =:= nil orelse Lm0 =:= []) of
                true -> #{};
                false -> Lm0
            end,
            Expected = xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, #{}, nil),
            Entry = xa_air_ra_chk_ae_find(AePos, ScrubPlan),
            case (Entry =:= nil orelse Entry =:= []) of
                true ->
                    xa_air_ra_chk_arena_exits(
                        al_cdr(AeList),
                        ScrubPlan,
                        Ivs,
                        LocMap,
                        Target,
                        AeM,
                        al_cons(("missing scrub-plan entry for arena-exit at pos " ++ al_str(AePos)), Errs)
                    );
                false ->
                    Slocs = al_nth(1, Entry),
                    Sm = xa_air_ra_wl_set_loop(Slocs, #{}),
                    _Th1 = Errs,
                    _Th2 = xa_air_ra_chk_ae_missing(Expected, Sm, AePos, _Th1),
                    _Th3 = xa_air_ra_chk_ae_live(Slocs, LiveLocs, AePos, _Th2),
                    xa_air_ra_chk_arena_exits(al_cdr(AeList), ScrubPlan, Ivs, LocMap, Target, AeM, _Th3)
            end
    end.

%% Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
xa_air_ra_chk_parcopy_movs(Movs, Errs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> Errs;
        false ->
            M = al_car(Movs),
            case ((is_list(M) andalso M =/= []) andalso
                (al_car(M) =:= mov) andalso
                al_truthy(xa_air_ra_parcopy_slot_p(al_nth(1, M))) andalso
                al_truthy(xa_air_ra_parcopy_slot_p(al_nth(2, M)))) of
                true -> xa_air_ra_chk_parcopy_movs(al_cdr(Movs), al_cons("parcopy emitted illegal mem-to-mem mov", Errs));
                false -> xa_air_ra_chk_parcopy_movs(al_cdr(Movs), Errs)
            end
    end.

%% Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
xa_air_ra_chk_parcopies(Pcs, Errs) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> Errs;
        false ->
            Movs = al_nth(2, al_car(Pcs)),
            case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                true -> xa_air_ra_chk_parcopies(al_cdr(Pcs), al_cons(("parcopy error: " ++ al_nth(1, Movs)), Errs));
                false -> xa_air_ra_chk_parcopies(al_cdr(Pcs), xa_air_ra_chk_parcopy_movs(Movs, Errs))
            end
    end.

%% Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
% -spec xa_air_ra_chk_sum_raw_sizes(xa_air_ra_iset(), xa_air_ra_int_map(), integer(), integer()) -> xa_air_ra_int_pair().
xa_air_ra_chk_sum_raw_sizes(Keys, RawSizes, N16, N8) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_cons(N16, N8);
        false ->
            Sz = maps:get(al_car(Keys), RawSizes, nil),
            case (Sz > 8) of
                true -> xa_air_ra_chk_sum_raw_sizes(al_cdr(Keys), RawSizes, al_wrap((N16 + 1)), N8);
                false -> xa_air_ra_chk_sum_raw_sizes(al_cdr(Keys), RawSizes, N16, al_wrap((N8 + 1)))
            end
    end.

%% True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
xa_air_ra_chk_plan_has_p(Ents, Loc, Rk) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> nil;
        false -> case ((al_nth(0, al_car(Ents)) =:= Loc) andalso (al_nth(2, al_car(Ents)) =:= Rk)) of
            true -> true;
            false -> xa_air_ra_chk_plan_has_p(al_cdr(Ents), Loc, Rk)
        end
    end.

%% Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
%% or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
%% caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
xa_air_ra_chk_precise_vids(Vids, Defs, SpP, CallP, CspP, Clobs, Ents, LocMap, VrepM, Target, CountedP, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Errs;
        false ->
            Vid = al_car(Vids),
            Loc = maps:get(Vid, LocMap, nil),
            Rk = xa_air_ra_rep_kind(maps:get(Vid, VrepM, nil)),
            CsaveP = case al_truthy(CspP) of
                true ->
                    case is_list(Loc) of
                        true ->
                            case xa_air_ra_tgt_is_scratch_p(Target, Loc) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_air_ra_tgt_is_fp_p(Target, Loc)
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Errs1 = case ((Loc =:= nil orelse Loc =:= []) orelse maps:is_key(Vid, Defs)) of
                true -> Errs;
                false -> case ((al_truthy(SpP) orelse
                        al_truthy(CallP) orelse
                        (al_truthy(CspP) andalso (not al_truthy(CsaveP)))) andalso
                    (not al_truthy(xa_air_ra_chk_loc_allowed_p(
                        Rk,
                        case SpP of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> CspP end,
                        CallP,
                        CountedP,
                        Loc,
                        Target
                    )))) of
                    true -> al_cons(("live-across violation on vreg " ++ (al_str(Vid) ++ (" loc=" ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                    false -> case (is_list(Loc) andalso al_truthy(xa_air_ra_in_list_p(Loc, Clobs))) of
                        true -> al_cons(("live-across clobber of vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                        false -> case (al_truthy(CsaveP) andalso
                            ((Rk =:= simd) orelse (not al_truthy(xa_air_ra_chk_plan_has_p(Ents, Loc, Rk))))) of
                            true -> al_cons(("cold-safepoint save missing for vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                            false -> Errs
                        end
                    end
                end
            end,
            xa_air_ra_chk_precise_vids(
                al_cdr(Vids),
                Defs,
                SpP,
                CallP,
                CspP,
                Clobs,
                Ents,
                LocMap,
                VrepM,
                Target,
                CountedP,
                Ipos,
                Errs1
            )
    end.

%% Removes the vregs of `opnds` from the live set map.
xa_air_ra_chk_live_kill(Opnds, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Live;
        false -> xa_air_ra_chk_live_kill(al_cdr(Opnds), maps:remove(al_at(al_car(Opnds), 1), Live))
    end.

%% Adds the vregs of `opnds` to the live set map.
xa_air_ra_chk_live_gen(Opnds, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Live;
        false -> xa_air_ra_chk_live_gen(al_cdr(Opnds), al_put(Live, al_at(al_car(Opnds), 1), true))
    end.

%% Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
xa_air_ra_chk_cc_count_opnds(Opnds, M) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> M;
        false ->
            V = al_at(al_car(Opnds), 1),
            C = maps:get(V, M, nil),
            xa_air_ra_chk_cc_count_opnds(
                al_cdr(Opnds),
                al_put(M, V, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% Adds one definition to the count of every vreg in `vids` (block parameters).
xa_air_ra_chk_cc_count_vids(Vids, M) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> M;
        false ->
            C = maps:get(al_car(Vids), M, nil),
            xa_air_ra_chk_cc_count_vids(
                al_cdr(Vids),
                al_put(M, al_car(Vids), case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% Definition counts of minsts[i..n).
xa_air_ra_chk_cc_count_insts(Minsts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_ra_chk_cc_count_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                xa_air_ra_chk_cc_count_opnds(al_at(al_at(Minsts, I), 2), M)
            )
    end.

%% Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
%% order `ord` (the blocks the allocator numbers).
xa_air_ra_chk_cc_count(Ord, Blks, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Blk = al_at(Blks, al_car(Ord)),
            xa_air_ra_chk_cc_count(
                al_cdr(Ord),
                Blks,
                xa_air_ra_chk_cc_count_insts(
                    al_at(Blk, 4),
                    0,
                    al_len(al_at(Blk, 4)),
                    xa_air_ra_chk_cc_count_vids(al_at(Blk, 3), M)
                )
            )
    end.

%% Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
xa_air_ra_chk_cc_src_insts(Minsts, I, N, Cnt, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Mi = al_at(Minsts, I),
            Defs = al_at(Mi, 2),
            Uses = al_at(Mi, 1),
            D = case ((is_list(Defs) andalso Defs =/= []) andalso al_null(al_cdr(Defs))) of
                true -> al_at(al_car(Defs), 1);
                false -> nil
            end,
            U = case ((is_list(Uses) andalso Uses =/= []) andalso al_null(al_cdr(Uses))) of
                true -> al_at(al_car(Uses), 1);
                false -> nil
            end,
            xa_air_ra_chk_cc_src_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                Cnt,
                case ((not (D =:= nil orelse D =:= [])) andalso
                    (not (U =:= nil orelse U =:= [])) andalso
                    (not (D =:= U)) andalso
                    (maps:get(D, Cnt, nil) =:= 1) andalso
                    (maps:get(U, Cnt, nil) =:= 1) andalso
                    al_truthy(xa_air_ra_copy_op_p(al_at(Mi, 0)))) of
                    true -> al_put(M, D, U);
                    false -> M
                end
            )
    end.

%% Direct copy sources over the blocks of `ord`.
xa_air_ra_chk_cc_src(Ord, Blks, Cnt, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Minsts = al_at(al_at(Blks, al_car(Ord)), 4),
            xa_air_ra_chk_cc_src(
                al_cdr(Ord),
                Blks,
                Cnt,
                xa_air_ra_chk_cc_src_insts(Minsts, 0, al_len(Minsts), Cnt, M)
            )
    end.

%% Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
xa_air_ra_chk_cc_follow(V0, V, Src, K) ->
    U = maps:get(V, Src, nil),
    case (U =:= nil orelse U =:= []) of
        true -> V;
        false -> case (K =< 0) of
            true -> V0;
            false -> xa_air_ra_chk_cc_follow(V0, U, Src, al_wrap((K - 1)))
        end
    end.

%% Root map `vid -> root` for every copy in `ds`.
xa_air_ra_chk_cc_roots_loop(Ds, Src, M) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> M;
        false ->
            xa_air_ra_chk_cc_roots_loop(
                al_cdr(Ds),
                Src,
                al_put(M, al_car(Ds), xa_air_ra_chk_cc_follow(al_car(Ds), al_car(Ds), Src, 64))
            )
    end.

%% The checker's copy-class root map of `mfn` over its linear block order `ord`.
xa_air_ra_chk_cc_roots(Mfn, Ord) ->
    Blks = al_at(Mfn, 3),
    Src = xa_air_ra_chk_cc_src(Ord, Blks, xa_air_ra_chk_cc_count(Ord, Blks, #{}), #{}),
    xa_air_ra_chk_cc_roots_loop(maps:keys(Src), Src, #{}).

%% Copy class of `v` (its root, or itself).
xa_air_ra_chk_cls(V, Ccm) ->
    R = maps:get(V, Ccm, nil),
    case (R =:= nil orelse R =:= []) of
        true -> V;
        false -> R
    end.

%% A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
xa_air_ra_chk_occ_foe(Ws, V, Cls, Live, Dset, Ccm) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> nil;
        false -> case ((not (al_car(Ws) =:= V)) andalso
            maps:is_key(al_car(Ws), Live) andalso
            (not maps:is_key(al_car(Ws), Dset)) andalso
            (not (xa_air_ra_chk_cls(al_car(Ws), Ccm) =:= Cls))) of
            true -> al_car(Ws);
            false -> xa_air_ra_chk_occ_foe(al_cdr(Ws), V, Cls, Live, Dset, Ccm)
        end
    end.

%% Number of live vregs among `ws`.
xa_air_ra_chk_live_count(Ws, Live, K) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> K;
        false -> case maps:is_key(al_car(Ws), Live) of
            true -> xa_air_ra_chk_live_count(al_cdr(Ws), Live, al_wrap((K + 1)));
            false -> xa_air_ra_chk_live_count(al_cdr(Ws), Live, K)
        end
    end.

%% Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
%% location.
xa_air_ra_chk_def_interf(Defs, Dset, Live, Occ, LocMap, Ccm, Seen, Ipos, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            D = al_at(al_car(Defs), 1),
            Loc = maps:get(D, LocMap, nil),
            W = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> xa_air_ra_chk_occ_foe(maps:get(Loc, Occ, nil), D, xa_air_ra_chk_cls(D, Ccm), Live, Dset, Ccm)
            end,
            Errs1 = case (Loc =:= nil orelse Loc =:= []) of
                true -> Errs;
                false -> case maps:is_key(Loc, Seen) of
                    true -> al_cons(("interference: two defs share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))), Errs);
                    false -> case (not (W =:= nil orelse W =:= [])) of
                        true -> al_cons(("interference: def of vreg " ++ (al_str(D) ++ (" overwrites live vreg " ++ (al_str(W) ++ (" in " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))))), Errs);
                        false -> Errs
                    end
                end
            end,
            xa_air_ra_chk_def_interf(
                al_cdr(Defs),
                Dset,
                Live,
                Occ,
                LocMap,
                Ccm,
                case (Loc =:= nil orelse Loc =:= []) of
                    true -> Seen;
                    false -> al_put(Seen, Loc, true)
                end,
                Ipos,
                Errs1
            )
    end.

%% Reports an early-clobber def sharing the location of another vreg the same instruction reads.
xa_air_ra_chk_early_uses(D, Dloc, Uses, LocMap, Ipos, Errs) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Errs;
        false -> case ((not (al_at(al_car(Uses), 1) =:= D)) andalso
            (maps:get(al_at(al_car(Uses), 1), LocMap, nil) =:= Dloc)) of
            true -> xa_air_ra_chk_early_uses(
                D,
                Dloc,
                al_cdr(Uses),
                LocMap,
                Ipos,
                al_cons(("interference: early-clobber def of vreg " ++ (al_str(D) ++ (" shares a use location at pos " ++ al_str(Ipos)))), Errs)
            );
            false -> xa_air_ra_chk_early_uses(D, Dloc, al_cdr(Uses), LocMap, Ipos, Errs)
        end
    end.

%% Applies xa-air-ra-chk-early-uses to every early-clobber def.
xa_air_ra_chk_early_interf(Defs, Uses, LocMap, Ipos, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            xa_air_ra_chk_early_interf(
                al_cdr(Defs),
                Uses,
                LocMap,
                Ipos,
                case ((al_at(al_car(Defs), 2) =:= early) andalso
                    (not al_null(maps:get(al_at(al_car(Defs), 1), LocMap, nil)))) of
                    true ->
                        xa_air_ra_chk_early_uses(
                            al_at(al_car(Defs), 1),
                            maps:get(al_at(al_car(Defs), 1), LocMap, nil),
                            Uses,
                            LocMap,
                            Ipos,
                            Errs
                        );
                    false -> Errs
                end
            )
    end.

%% List `ws` without `v`.
xa_air_ra_chk_list_drop(Ws, V, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false -> case (al_car(Ws) =:= V) of
            true -> xa_air_ra_chk_list_drop(al_cdr(Ws), V, Acc);
            false -> xa_air_ra_chk_list_drop(al_cdr(Ws), V, al_cons(al_car(Ws), Acc))
        end
    end.

%% Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
xa_air_ra_chk_occ_kill(Defs, Occ, LocMap) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Occ;
        false ->
            D = al_at(al_car(Defs), 1),
            Loc = maps:get(D, LocMap, nil),
            Ws = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> maps:get(Loc, Occ, nil)
            end,
            xa_air_ra_chk_occ_kill(
                al_cdr(Defs),
                case (Ws =:= nil orelse Ws =:= []) of
                    true -> Occ;
                    false ->
                        Ws1 = xa_air_ra_chk_list_drop(Ws, D, nil),
                        case (Ws1 =:= nil orelse Ws1 =:= []) of
                            true -> maps:remove(Loc, Occ);
                            false -> al_put(Occ, Loc, Ws1)
                        end
                end,
                LocMap
            )
    end.

%% Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
%% copy class; returns `(occ . errs)`.
xa_air_ra_chk_occ_gen(Vids, Live, Occ, LocMap, Ccm, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> al_cons(Occ, Errs);
        false ->
            V = al_car(Vids),
            Loc = maps:get(V, LocMap, nil),
            case (Loc =:= nil orelse Loc =:= []) of
                true -> xa_air_ra_chk_occ_gen(al_cdr(Vids), Live, Occ, LocMap, Ccm, Ipos, Errs);
                false ->
                    Ws = maps:get(Loc, Occ, nil),
                    W = xa_air_ra_chk_occ_foe(Ws, V, xa_air_ra_chk_cls(V, Ccm), Live, #{}, Ccm),
                    Occ1 = case al_truthy(xa_air_ra_in_list_p(V, Ws)) of
                        true -> Occ;
                        false -> al_put(Occ, Loc, al_cons(V, Ws))
                    end,
                    xa_air_ra_chk_occ_gen(
                        al_cdr(Vids),
                        Live,
                        Occ1,
                        LocMap,
                        Ccm,
                        Ipos,
                        case (W =:= nil orelse W =:= []) of
                            true -> Errs;
                            false -> al_cons(("interference: live vregs " ++ (al_str(W) ++ (" and " ++ (al_str(V) ++ (" share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))))), Errs)
                        end
                    )
            end
    end.

%% Use-operand vreg IDs of `opnds`.
xa_air_ra_chk_opnd_vids(Opnds, Acc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Acc;
        false -> xa_air_ra_chk_opnd_vids(al_cdr(Opnds), al_cons(al_at(al_car(Opnds), 1), Acc))
    end.

%% Reports block parameters sharing a location with each other or with another vreg live at the block start.
xa_air_ra_chk_param_interf(Params, Live, Occ, LocMap, Ccm, Seen, Bstart, Errs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Errs;
        false ->
            P = al_car(Params),
            Loc = maps:get(P, LocMap, nil),
            W = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> xa_air_ra_chk_occ_foe(maps:get(Loc, Occ, nil), P, -1, Live, #{}, Ccm)
            end,
            Errs1 = case (Loc =:= nil orelse Loc =:= []) of
                true -> Errs;
                false -> case maps:is_key(Loc, Seen) of
                    true -> al_cons(("interference: two block parameters share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Bstart)))), Errs);
                    false -> case (not (W =:= nil orelse W =:= [])) of
                        true -> al_cons(("interference: block parameter " ++ (al_str(P) ++ (" overwrites live vreg " ++ (al_str(W) ++ (" in " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Bstart)))))))), Errs);
                        false -> Errs
                    end
                end
            end,
            xa_air_ra_chk_param_interf(
                al_cdr(Params),
                Live,
                Occ,
                LocMap,
                Ccm,
                case (Loc =:= nil orelse Loc =:= []) of
                    true -> Seen;
                    false -> al_put(Seen, Loc, true)
                end,
                Bstart,
                Errs1
            )
    end.

%% Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
%% clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
xa_air_ra_chk_coloc(Vids, Live, Occ, LocMap, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Errs;
        false ->
            Loc = maps:get(al_car(Vids), LocMap, nil),
            xa_air_ra_chk_coloc(
                al_cdr(Vids),
                Live,
                Occ,
                LocMap,
                Ipos,
                case ((not (Loc =:= nil orelse Loc =:= [])) andalso
                    (xa_air_ra_chk_live_count(maps:get(Loc, Occ, nil), Live, 0) > 1)) of
                    true -> al_cons(("interference: co-located copies live across pos " ++ (al_str(Ipos) ++ (" in " ++ format_sexp(Loc)))), Errs);
                    false -> Errs
                end
            )
    end.

%% Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
%% vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
xa_air_ra_chk_plan_ents(Ents, Dset, Live, Occ, VrepM, Seen, Ipos, Errs) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Errs;
        false ->
            Reg = al_nth(0, al_car(Ents)),
            Rk = al_nth(2, al_car(Ents)),
            Ws = maps:get(Reg, Occ, nil),
            W = case (is_list(Ws) andalso Ws =/= []) of
                true -> al_car(Ws);
                false -> nil
            end,
            Bad = case maps:is_key(Reg, Seen) of
                true -> "register saved twice";
                false -> case ((W =:= nil orelse W =:= []) orelse
                    (not al_null(al_cdr(Ws))) orelse
                    (not maps:is_key(W, Live)) orelse
                    maps:is_key(W, Dset)) of
                    true -> "saved register holds no single live-across vreg";
                    false -> case (not (xa_air_ra_rep_kind(maps:get(W, VrepM, nil)) =:= Rk)) of
                        true -> "save kind differs from the live vreg's";
                        false -> nil
                    end
                end
            end,
            xa_air_ra_chk_plan_ents(
                al_cdr(Ents),
                Dset,
                Live,
                Occ,
                VrepM,
                al_put(Seen, Reg, true),
                Ipos,
                case (Bad =:= nil orelse Bad =:= []) of
                    true -> Errs;
                    false -> al_cons(("cold-safepoint plan: " ++ (Bad ++ (" (" ++ (al_str(Reg) ++ (") at pos " ++ al_str(Ipos)))))), Errs)
                end
            )
    end.

%% Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
xa_air_ra_chk_ae_live_locs(Vids, Dset, LocMap, VrepM, M) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> M;
        false ->
            V = al_car(Vids),
            Loc = maps:get(V, LocMap, nil),
            xa_air_ra_chk_ae_live_locs(
                al_cdr(Vids),
                Dset,
                LocMap,
                VrepM,
                case ((not (Loc =:= nil orelse Loc =:= [])) andalso
                    (not maps:is_key(V, Dset)) andalso
                    (xa_air_ra_rep_kind(maps:get(V, VrepM, nil)) =:= val)) of
                    true -> al_put(M, Loc, true);
                    false -> M
                end
            )
    end.

%% Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
%% non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
%% caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
%% save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
%% liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
xa_air_ra_chk_precise_insts(Minsts, I, BlkStart, Live, Occ, LocMap, VrepM, Target, CountedP, AllCaller, PlanM, Ccm, AeM, AbnCtx, Errs) ->
    case (I < 0) of
        true -> al_vec([Errs, Live, Occ, AeM]);
        false ->
            Mi = al_at(Minsts, I),
            Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
            Fl = al_at(Mi, 4),
            TcallP = case ((Fl band 3) =:= 0) of
                true -> nil;
                false -> xa_air_v_tailcall_op_p(al_at(Mi, 0))
            end,
            CspP = (not ((Fl band 256) =:= 0)),
            SpP = ((not al_truthy(TcallP)) andalso (not al_truthy(CspP)) andalso (not ((Fl band 1) =:= 0))),
            CallP = ((not al_truthy(TcallP)) andalso (not ((Fl band 2) =:= 0))),
            Clobs0 = al_at(Mi, 3),
            Clobs = case (al_truthy(CallP) orelse (al_truthy(SpP) andalso (Clobs0 =:= nil orelse Clobs0 =:= []))) of
                true -> AllCaller;
                false -> Clobs0
            end,
            Defs = al_at(Mi, 2),
            Uses = al_at(Mi, 1),
            Dset = xa_air_ra_chk_live_gen(Defs, #{}),
            SpecialP = case (not (Clobs =:= nil orelse Clobs =:= [])) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case SpP of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case CallP of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case CspP of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            (not ((Fl band 32) =:= 0))
                                    end
                            end
                    end
            end,
            Errs1 = case (not al_truthy(SpecialP)) of
                true -> Errs;
                false ->
                    _Th1 = Errs,
                    _Th2 = xa_air_ra_chk_precise_vids(
                        maps:keys(Live),
                        Dset,
                        SpP,
                        CallP,
                        CspP,
                        Clobs,
                        case al_truthy(CspP) of
                            true -> maps:get(Ipos, PlanM, nil);
                            false -> nil
                        end,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        Ipos,
                        _Th1
                    ),
                    xa_air_ra_chk_coloc(maps:keys(Live), xa_air_ra_chk_live_kill(Defs, Live), Occ, LocMap, Ipos, _Th2)
            end,
            Errs2 = begin
                _Th1_1 = Errs1,
                _Th2_1 = xa_air_ra_chk_def_interf(Defs, Dset, Live, Occ, LocMap, Ccm, #{}, Ipos, _Th1_1),
                xa_air_ra_chk_early_interf(Defs, Uses, LocMap, Ipos, _Th2_1)
            end,
            Errs3 = case al_truthy(CspP) of
                true -> xa_air_ra_chk_plan_ents(maps:get(Ipos, PlanM, nil), Dset, Live, Occ, VrepM, #{}, Ipos, Errs2);
                false -> Errs2
            end,
            AeM1 = case ((Fl band 32) =:= 0) of
                true -> AeM;
                false ->
                    al_put(AeM, Ipos, case (not (AbnCtx =:= nil orelse AbnCtx =:= [])) of
    true ->
        xa_air_ra_ae_exact_live_locs(
            al_nth(0, AbnCtx),
            al_nth(1, AbnCtx),
            I,
            al_nth(2, AbnCtx),
            al_nth(3, AbnCtx),
            LocMap,
            VrepM
        );
    false -> xa_air_ra_chk_ae_live_locs(maps:keys(Live), Dset, LocMap, VrepM, #{})
end)
            end,
            Live1 = xa_air_ra_chk_live_kill(Defs, Live),
            Live2 = xa_air_ra_chk_live_gen(Uses, Live1),
            Og = xa_air_ra_chk_occ_gen(
                xa_air_ra_chk_opnd_vids(Uses, nil),
                Live2,
                xa_air_ra_chk_occ_kill(Defs, Occ, LocMap),
                LocMap,
                Ccm,
                Ipos,
                Errs3
            ),
            xa_air_ra_chk_precise_insts(
                Minsts,
                al_wrap((I - 1)),
                BlkStart,
                Live2,
                al_car(Og),
                LocMap,
                VrepM,
                Target,
                CountedP,
                AllCaller,
                PlanM,
                Ccm,
                AeM1,
                AbnCtx,
                al_cdr(Og)
            )
    end.

%% Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
%% liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
xa_air_ra_chk_precise_blks(Ord, Blks, BlkSpans, LiveIn, LiveOut, CstkIn, LocMap, VrepM, Target, CountedP, PlanM, Ccm, AeM, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(Errs, AeM);
        false ->
            Bid = al_car(Ord),
            Bs = maps:get(Bid, BlkSpans, nil),
            Blk = al_at(Blks, Bid),
            Minsts = al_at(Blk, 4),
            Lo = case (Bid < al_len(LiveOut)) of
                true -> al_at(LiveOut, Bid);
                false -> nil
            end,
            case (Bs =:= nil orelse Bs =:= []) of
                true ->
                    xa_air_ra_chk_precise_blks(
                        al_cdr(Ord),
                        Blks,
                        BlkSpans,
                        LiveIn,
                        LiveOut,
                        CstkIn,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        PlanM,
                        Ccm,
                        AeM,
                        Errs
                    );
                false ->
                    Live0 = xa_air_ra_wl_set_loop(Lo, #{}),
                    Og = xa_air_ra_chk_occ_gen(Lo, Live0, #{}, LocMap, Ccm, al_cdr(Bs), Errs),
                    AbnCtx = case al_truthy(xa_air_ra_mblk_has_norm_succs_p(Blk)) of
                        true -> [Blks, Bid, LiveIn, CstkIn];
                        false -> nil
                    end,
                    R = xa_air_ra_chk_precise_insts(
                        Minsts,
                        al_wrap((al_len(Minsts) - 1)),
                        al_car(Bs),
                        Live0,
                        al_car(Og),
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        xa_air_ra_tgt_all_caller(Target),
                        PlanM,
                        Ccm,
                        AeM,
                        AbnCtx,
                        al_cdr(Og)
                    ),
                    Errs1 = xa_air_ra_chk_param_interf(
                        al_at(Blk, 3),
                        al_at(R, 1),
                        al_at(R, 2),
                        LocMap,
                        Ccm,
                        #{},
                        al_car(Bs),
                        al_at(R, 0)
                    ),
                    xa_air_ra_chk_precise_blks(
                        al_cdr(Ord),
                        Blks,
                        BlkSpans,
                        LiveIn,
                        LiveOut,
                        CstkIn,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        PlanM,
                        Ccm,
                        al_at(R, 3),
                        Errs1
                    )
            end
    end.

%% Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
%% (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
%% two saves of one position, every saved register caller-saved.
xa_air_ra_chk_save_plan(Plan, Prev, CspM, GcFloor, NGcSlots, OwnedM, Target, Errs) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> Errs;
        false ->
            Ent = al_car(Plan),
            Pos = al_car(Ent),
            _Th1 = case (Pos =< Prev) of
                true -> al_cons(("save plan position out of order: " ++ al_str(Pos)), Errs);
                false -> case (not maps:is_key(Pos, CspM)) of
                    true -> al_cons(("save plan position is no cold safepoint: " ++ al_str(Pos)), Errs);
                    false -> Errs
                end
            end,
            _Th2 = xa_air_ra_chk_save_slots(al_cdr(Ent), GcFloor, NGcSlots, OwnedM, Target, #{}, Pos, _Th1),
            xa_air_ra_chk_save_plan(al_cdr(Plan), Pos, CspM, GcFloor, NGcSlots, OwnedM, Target, _Th2)
    end.

%% Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
xa_air_ra_chk_save_slots(Pairs, GcFloor, NGcSlots, OwnedM, Target, Seen, Pos, Errs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Errs;
        false ->
            Reg = al_nth(0, al_car(Pairs)),
            Sl = al_nth(1, al_car(Pairs)),
            Rk = al_nth(2, al_car(Pairs)),
            Bad = case (not (is_list(Reg) andalso
                (al_truthy(xa_air_ra_tgt_is_scratch_p(Target, Reg)) orelse
                    al_truthy(xa_air_ra_tgt_is_fp_p(Target, Reg))))) of
                true -> "saved register not caller-saved";
                false -> case maps:is_key(Sl, Seen) of
                    true -> "shared save slot";
                    false -> case maps:is_key(Sl, OwnedM) of
                        true -> "save slot owned by a vreg";
                        false -> case (Rk =:= val) of
                            true -> case (al_truthy(xa_air_ra_gc_slot_p(Sl)) andalso
                                (al_nth(1, Sl) >= GcFloor) andalso
                                (al_nth(1, Sl) < NGcSlots)) of
                                true -> nil;
                                false -> "val save outside the GC save area"
                            end;
                            false -> case (al_truthy(xa_air_ra_raw_slot_p(Sl)) andalso (al_nth(1, Sl) >= 0)) of
                                true -> nil;
                                false -> "raw save not in a raw slot"
                            end
                        end
                    end
                end
            end,
            xa_air_ra_chk_save_slots(
                al_cdr(Pairs),
                GcFloor,
                NGcSlots,
                OwnedM,
                Target,
                al_put(Seen, Sl, true),
                Pos,
                case (Bad =:= nil orelse Bad =:= []) of
                    true -> Errs;
                    false -> al_cons((Bad ++ (" at pos " ++ al_str(Pos))), Errs)
                end
            )
    end.

%% Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
%% cover them too.
xa_air_ra_chk_plan_raw_sizes(Plan, M) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> M;
        false -> xa_air_ra_chk_plan_raw_sizes(al_cdr(Plan), xa_air_ra_chk_pairs_raw_sizes(al_cdr(al_car(Plan)), M))
    end.

%% Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
xa_air_ra_chk_pairs_raw_sizes(Pairs, M) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> M;
        false -> case (al_truthy(xa_air_ra_raw_slot_p(al_nth(1, al_car(Pairs)))) andalso
            (not maps:is_key(al_nth(1, al_nth(1, al_car(Pairs))), M))) of
            true -> xa_air_ra_chk_pairs_raw_sizes(al_cdr(Pairs), al_put(M, al_nth(1, al_nth(1, al_car(Pairs))), 8));
            false -> xa_air_ra_chk_pairs_raw_sizes(al_cdr(Pairs), M)
        end
    end.

%% Collects every stack slot location assigned to a vreg.
xa_air_ra_chk_owned_slots(Vregs, I, N, LocMap, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Loc = maps:get(al_at(al_at(Vregs, I), 0), LocMap, nil),
            xa_air_ra_chk_owned_slots(
                Vregs,
                al_wrap((I + 1)),
                N,
                LocMap,
                case al_truthy(xa_air_ra_any_slot_p(Loc)) of
                    true -> al_put(M, Loc, true);
                    false -> M
                end
            )
    end.

%% One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
xa_air_ra_chk_gc_floor(Vregs, I, N, LocMap, Floor) ->
    case (I >= N) of
        true -> Floor;
        false ->
            Loc = maps:get(al_at(al_at(Vregs, I), 0), LocMap, nil),
            xa_air_ra_chk_gc_floor(
                Vregs,
                al_wrap((I + 1)),
                N,
                LocMap,
                case (al_truthy(xa_air_ra_gc_slot_p(Loc)) andalso (al_nth(1, Loc) >= Floor)) of
                    true -> al_wrap((al_nth(1, Loc) + 1));
                    false -> Floor
                end
            )
    end.

%% Indexes a save plan by position.
xa_air_ra_chk_plan_map(Plan, M) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> M;
        false -> xa_air_ra_chk_plan_map(al_cdr(Plan), al_put(M, al_car(al_car(Plan)), al_cdr(al_car(Plan))))
    end.

%% Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
%% Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
%% must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
xa_air_ra_check_result(Mfn, Target, Res) ->
    Pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(Mfn)),
    Bid = al_nth(2, Pr),
    case (Bid =:= nil orelse Bid =:= []) of
        true -> xa_air_ra_check_result_core(Mfn, Target, Res, Pr);
        false -> [nil, [("arena-cfg ambiguous region stack at block " ++ al_str(Bid))]]
    end.

%% Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
xa_air_ra_check_result_core(Mfn, Target, Res, Pr) ->
    Order = xa_air_ra_lin_order(Mfn),
    Liv = xa_air_ra_liveness(Mfn, Order, 0),
    Errs0 = case (not al_null(al_nth(3, Liv))) of
        true -> ["liveness worklist truncated before fixpoint"];
        false -> nil
    end,
    Ivinfo = xa_air_ra_build_intervals(Mfn, Order, al_nth(0, Liv), al_nth(1, Liv)),
    Ivs = xa_air_ra_ivinfo_ivs(Ivinfo),
    ClobMap = xa_air_ra_build_clob_map(
        Target,
        xa_air_ra_ivinfo_safepoints(Ivinfo),
        xa_air_ra_ivinfo_calls(Ivinfo),
        xa_air_ra_ivinfo_clobbers(Ivinfo)
    ),
    Vregs = al_at(Mfn, 2),
    Nv = al_len(Vregs),
    LocMap = xa_air_ra_res_loc_map(Res),
    LocVec = xa_air_ra_res_loc_vec(Res),
    CountedP = xa_air_ra_res_counted_p(Res),
    NGcSlots = xa_air_ra_res_n_gc_slots(Res),
    SavedRoots = xa_air_ra_res_saved_roots(Res),
    SavedRawsave = xa_air_ra_res_saved_rawsave(Res),
    SavedFpsave = xa_air_ra_res_saved_fpsave(Res),
    KRoots = xa_list_len(SavedRoots),
    SavedRootM = xa_air_ra_chk_saved_roots_set(SavedRoots, CountedP, #{}),
    SavedRawM = xa_air_ra_wl_set_loop(SavedRawsave, #{}),
    SavedFpM = xa_air_ra_wl_set_loop(SavedFpsave, #{}),
    RawBytes = xa_air_ra_res_raw_bytes(Res),
    TotBytes = xa_air_ra_res_total_frame_bytes(Res),
    Align = xa_air_ra_tgt_stack_align(Target),
    HasCatch = (not al_null(al_at(Mfn, 5))),
    HasSp = case (not al_null(al_at(Mfn, 4))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(xa_air_ra_ivinfo_safepoints(Ivinfo))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_null(xa_air_ra_ivinfo_csps(Ivinfo))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            HasCatch
                    end
            end
    end,
    Errs1 = case al_truthy(CountedP) of
        true -> xa_air_ra_chk_saved_root_slots_order(SavedRoots, 0, Errs0);
        false -> case (not (NGcSlots =:= 0)) of
            true -> al_cons("uncounted frame must have n-gc-slots = 0", Errs0);
            false -> Errs0
        end
    end,
    Errs2 = case (al_truthy(HasSp) andalso (not al_truthy(CountedP))) of
        true -> al_cons("safepointing/catch function must have counted frame", Errs1);
        false -> Errs1
    end,
    Errs3 = case al_truthy(HasCatch) of
        true ->
            _Th1 = Errs2,
            _Th2 = xa_air_ra_chk_all_present(xa_air_ra_tgt_root(Target), SavedRootM, "has-catch root", _Th1),
            _Th3 = xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(Target), SavedRawM, "has-catch rawsave", _Th2),
            xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(Target), SavedFpM, "has-catch fpsave", _Th3);
        false -> Errs2
    end,
    Errs4 = case ((not (is_tuple(LocVec) andalso element(1, LocVec) =:= al_vec)) orelse
        (not (al_len(LocVec) =:= Nv))) of
        true -> al_cons("loc-vec length mismatch", Errs3);
        false -> xa_air_ra_chk_loc_vec(Vregs, 0, Nv, LocVec, LocMap, Errs3)
    end,
    Chk = xa_air_ra_chk_ivs_loop(
        Ivs,
        LocMap,
        Target,
        CountedP,
        KRoots,
        NGcSlots,
        SavedRootM,
        SavedRawM,
        SavedFpM,
        ClobMap,
        #{},
        #{},
        Errs4
    ),
    Buckets = al_nth(0, Chk),
    RawSizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(Res), al_nth(1, Chk)),
    Errs5 = al_nth(2, Chk),
    Rstats = xa_air_ra_chk_sum_raw_sizes(maps:keys(RawSizes), RawSizes, 0, 0),
    N16 = al_car(Rstats),
    N8 = al_cdr(Rstats),
    EffAlign = case (N16 > 0) of
        true -> xa_air_ra_max2(16, Align);
        false -> Align
    end,
    SaveRawBytes = al_wrap((8 * al_wrap((case al_truthy(CountedP) of
    true -> 0;
    false -> KRoots
end + al_wrap((xa_list_len(SavedRawsave) + xa_list_len(SavedFpsave))))))),
    ReqRaw = xa_air_ra_align_up(
        al_wrap((al_wrap((16 * N16)) + al_wrap((al_wrap((8 * N8)) + SaveRawBytes)))),
        EffAlign
    ),
    HdrGcBytes = case al_truthy(CountedP) of
        true -> al_wrap((8 * al_wrap((1 + NGcSlots))));
        false -> 0
    end,
    Errs6 = case (not (al_mod(RawBytes, EffAlign) =:= 0)) of
        true -> al_cons(("raw-bytes not aligned to " ++ al_str(EffAlign)), Errs5);
        false -> Errs5
    end,
    Errs7 = case (RawBytes < ReqRaw) of
        true -> al_cons(("raw-bytes too small: " ++ (al_str(RawBytes) ++ (" < " ++ al_str(ReqRaw)))), Errs6);
        false -> Errs6
    end,
    Errs8 = case (TotBytes < al_wrap((HdrGcBytes + RawBytes))) of
        true -> al_cons("total-frame-bytes smaller than hdr+gc+raw", Errs7);
        false -> Errs7
    end,
    Errs9 = case ((Align =:= 16) andalso (not (al_mod(TotBytes, 16) =:= 0))) of
        true -> al_cons("A64 total frame bytes not 16-byte aligned", Errs8);
        false -> Errs8
    end,
    Errs10 = case ((Align =:= 16) andalso al_truthy(CountedP) andalso (not (al_mod(HdrGcBytes, 16) =:= 0))) of
        true -> al_cons("A64 counted GC area not 16-byte aligned", Errs9);
        false -> Errs9
    end,
    Errs11 = xa_air_ra_chk_all_buckets(
        maps:keys(Buckets),
        Buckets,
        xa_air_ra_chk_adj_blks(al_at(Mfn, 3), 0, al_len(al_at(Mfn, 3)), #{}),
        Errs10
    ),
    Errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(Res), xa_air_ra_ivinfo_flag_ranges(Ivinfo), Errs11),
    Errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(Ivinfo), Errs12),
    MvMap = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(Res), #{}),
    Errs14 = xa_air_ra_chk_constraints_blks(
        al_at(Mfn, 3),
        Order,
        xa_air_ra_ivinfo_blk_spans(Ivinfo),
        LocMap,
        MvMap,
        Errs13
    ),
    Errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(Res), Errs14),
    Plan = xa_air_ra_res_save_plan(Res),
    OwnedM = xa_air_ra_chk_owned_slots(Vregs, 0, Nv, LocMap, #{}),
    GcFloor = xa_air_ra_chk_gc_floor(Vregs, 0, Nv, LocMap, KRoots),
    AcfgIdMap = al_nth(0, Pr),
    AcfgArenaIn = al_nth(1, Pr),
    AcfgCstkIn = al_nth(3, Pr),
    Prec = xa_air_ra_chk_precise_blks(
        Order,
        al_at(Mfn, 3),
        xa_air_ra_ivinfo_blk_spans(Ivinfo),
        al_nth(0, Liv),
        al_nth(1, Liv),
        AcfgCstkIn,
        LocMap,
        xa_air_ra_build_vrep_map(Vregs, 0, Nv, #{}),
        Target,
        CountedP,
        xa_air_ra_chk_plan_map(Plan, #{}),
        xa_air_ra_chk_cc_roots(Mfn, Order),
        #{},
        Errs15
    ),
    Errs16a = xa_air_ra_chk_arena_exits(
        xa_air_ra_ivinfo_arena_exits(Ivinfo),
        xa_air_ra_res_scrub_plan(Res),
        Ivs,
        LocMap,
        Target,
        al_cdr(Prec),
        al_car(Prec)
    ),
    Errs16 = case (al_len(AcfgIdMap) =:= 0) of
        true -> Errs16a;
        false ->
            xa_air_ra_chk_arena_cfg_blks(
                Order,
                xa_air_ra_mfn_blks(Mfn),
                al_len(xa_air_ra_mfn_blks(Mfn)),
                AcfgIdMap,
                AcfgArenaIn,
                AcfgCstkIn,
                Errs16a
            )
    end,
    Errs18 = xa_air_ra_chk_save_plan(
        Plan,
        -1,
        xa_air_ra_wl_set_loop(
            xa_air_ra_csp_positions(Order, al_at(Mfn, 3), xa_air_ra_ivinfo_blk_spans(Ivinfo), nil),
            #{}
        ),
        GcFloor,
        NGcSlots,
        OwnedM,
        Target,
        Errs16
    ),
    FinalErrs = lists:reverse(Errs18),
    [(FinalErrs =:= nil orelse FinalErrs =:= []), FinalErrs].

%% Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
xa_air_ra_gen_rep_for(Idx) ->
    M = al_mod(Idx, 10),
    case (M < 5) of
        true -> "val";
        false -> case (M < 8) of
            true -> "i64";
            false -> case (M =:= 8) of
                true -> "f64";
                false -> "simd"
            end
        end
    end.

%% Synthesizes a block's batch of typed virtual register descriptors for stress testing.
xa_air_ra_gen_blk_vregs(Vid, Count, BaseIdx, Acc) ->
    case (Count =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Rep = xa_air_ra_gen_rep_for(al_wrap((BaseIdx + Count))),
            Vr = xa_air_ra_mk_vreg(Vid, ("v" ++ al_str(Vid)), Rep),
            xa_air_ra_gen_blk_vregs(al_wrap((Vid + 1)), al_wrap((Count - 1)), BaseIdx, al_cons(Vr, Acc))
    end.

%% Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
xa_air_ra_gen_blk_insts(Vids, LiveVal, LiveI64, LiveF64, LiveSimd, Bid, InArena, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Vids),
            Rest = al_cdr(Vids),
            Idx = al_wrap((Bid + Vid)),
            Rep = xa_air_ra_gen_rep_for(Vid),
            IsLast = (Rest =:= nil orelse Rest =:= []),
            case (al_truthy(InArena) andalso al_truthy(IsLast) andalso (al_mod(Bid, 10) =:= 7)) of
                true -> xa_air_ra_gen_blk_insts(
                    Rest,
                    Vid,
                    LiveI64,
                    LiveF64,
                    LiveSimd,
                    Bid,
                    nil,
                    al_cons(xa_air_ra_mk_minst(
                        "h.arena.exit",
                        [xa_air_ra_mk_use(LiveVal, any)],
                        [xa_air_ra_mk_def(Vid, any)],
                        nil,
                        33
                    ), Acc)
                );
                false -> case ((not al_truthy(InArena)) andalso
                    (Acc =:= nil orelse Acc =:= []) andalso
                    (al_mod(Bid, 10) =:= 4)) of
                    true -> xa_air_ra_gen_blk_insts(
                        Rest,
                        Vid,
                        LiveI64,
                        LiveF64,
                        LiveSimd,
                        Bid,
                        true,
                        [xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(LiveVal, any)], [xa_air_ra_mk_def(Vid, any)], nil, 1) | al_cons(xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16), Acc)]
                    );
                    false -> case (Rep =:= "val") of
                        true -> IsCall = (al_mod(Idx, 5) =:= 0),
                        IsSp = (al_mod(Idx, 3) =:= 0),
                        xa_air_ra_gen_blk_insts(
                            Rest,
                            Vid,
                            LiveI64,
                            LiveF64,
                            LiveSimd,
                            Bid,
                            InArena,
                            al_cons(xa_air_ra_mk_minst(
                                case al_truthy(IsCall) of
                                    true -> "call";
                                    false -> case al_truthy(IsSp) of
                                        true -> "h.cons";
                                        false -> "h.car"
                                    end
                                end,
                                [xa_air_ra_mk_use(LiveVal, any)],
                                [xa_air_ra_mk_def(Vid, any)],
                                nil,
                                case al_truthy(IsCall) of
                                    true -> 3;
                                    false -> case al_truthy(IsSp) of
                                        true -> 1;
                                        false -> 0
                                    end
                                end
                            ), Acc)
                        );
                        false -> case (Rep =:= "i64") of
                            true -> IsFdef = case al_truthy(IsLast) of true -> (al_mod(Bid, 10) =:= 4); false -> nil end,
                            xa_air_ra_gen_blk_insts(
                                Rest,
                                LiveVal,
                                Vid,
                                LiveF64,
                                LiveSimd,
                                Bid,
                                InArena,
                                al_cons(xa_air_ra_mk_minst(
                                    case al_truthy(IsFdef) of
                                        true -> "l.add.ovf";
                                        false -> "l.add"
                                    end,
                                    [xa_air_ra_mk_use(LiveI64, any)],
                                    [xa_air_ra_mk_def(Vid, any)],
                                    nil,
                                    case al_truthy(IsFdef) of
                                        true -> 4;
                                        false -> 0
                                    end
                                ), Acc)
                            );
                            false -> case (Rep =:= "f64") of
                                true -> xa_air_ra_gen_blk_insts(
                                    Rest,
                                    LiveVal,
                                    LiveI64,
                                    Vid,
                                    LiveSimd,
                                    Bid,
                                    InArena,
                                    al_cons(xa_air_ra_mk_minst("l.fadd", [xa_air_ra_mk_use(LiveF64, fp)], [xa_air_ra_mk_def(Vid, fp)], nil, 0), Acc)
                                );
                                false -> xa_air_ra_gen_blk_insts(
                                    Rest,
                                    LiveVal,
                                    LiveI64,
                                    LiveF64,
                                    Vid,
                                    Bid,
                                    InArena,
                                    al_cons(xa_air_ra_mk_minst("v.add", [xa_air_ra_mk_use(LiveSimd, fp)], [xa_air_ra_mk_def(Vid, fp)], nil, 0), Acc)
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
% -spec xa_air_ra_gen_vid_list(integer(), integer(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_gen_vid_list(Start, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_gen_vid_list(al_wrap((Start + 1)), al_wrap((Cnt - 1)), al_cons(Start, Acc))
    end.

%% Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
xa_air_ra_gen_stress_loop(Bid, NBlks, Vpb, NextVid, LiveVal, LiveI64, LiveF64, LiveSimd, VregAcc, BlkAcc) ->
    case (Bid >= NBlks) of
        true ->
            xa_air_ra_mk_mfn(
                "stress_fn",
                xa_air_list_to_vec(lists:reverse(VregAcc)),
                xa_air_list_to_vec(lists:reverse(BlkAcc)),
                true,
                nil,
                nil
            );
        false ->
            IsEntry = (Bid =:= 0),
            RemBlks = al_wrap((NBlks - Bid)),
            Mod10 = al_mod(Bid, 10),
            IsLoopHdr = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 2) andalso (RemBlks >= 3)),
            IsLoopBody = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 3) andalso (Bid >= 3)),
            IsDiamondSplit = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 4) andalso (RemBlks >= 4)),
            IsDiamondJoin = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 7)),
            IsCold = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 9) andalso (al_wrap((Bid + 1)) < NBlks)),
            NParams = case al_truthy(IsEntry) of
                true -> 4;
                false -> case (al_truthy(IsLoopHdr) orelse al_truthy(IsDiamondJoin)) of
                    true -> 2;
                    false -> 0
                end
            end,
            NBody = xa_air_ra_max2(2, al_wrap((Vpb - NParams))),
            Pvids = xa_air_ra_gen_vid_list(NextVid, NParams, nil),
            Bvids = xa_air_ra_gen_vid_list(al_wrap((NextVid + NParams)), NBody, nil),
            PVregs = case al_truthy(IsEntry) of
                true -> [
                    xa_air_ra_mk_vreg(al_nth(0, Pvids), "p_val", "val"),
                    xa_air_ra_mk_vreg(al_nth(1, Pvids), "p_i64", "i64"),
                    xa_air_ra_mk_vreg(al_nth(2, Pvids), "p_f64", "f64"),
                    xa_air_ra_mk_vreg(al_nth(3, Pvids), "p_simd", "simd")
                ];
                false -> case (NParams =:= 2) of
                    true -> [
                        xa_air_ra_mk_vreg(al_nth(0, Pvids), ("p" ++ al_str(al_nth(0, Pvids))), "val"),
                        xa_air_ra_mk_vreg(al_nth(1, Pvids), ("p" ++ al_str(al_nth(1, Pvids))), "val")
                    ];
                    false -> nil
                end
            end,
            BVregs = xa_air_ra_gen_blk_vregs(al_wrap((NextVid + NParams)), NBody, Bid, nil),
            Lv0 = case al_truthy(IsEntry) of
                true -> al_nth(0, Pvids);
                false -> case (NParams =:= 2) of
                    true -> al_nth(0, Pvids);
                    false -> LiveVal
                end
            end,
            Li0 = case al_truthy(IsEntry) of
                true -> al_nth(1, Pvids);
                false -> LiveI64
            end,
            Lf0 = case al_truthy(IsEntry) of
                true -> al_nth(2, Pvids);
                false -> LiveF64
            end,
            Ls0 = case al_truthy(IsEntry) of
                true -> al_nth(3, Pvids);
                false -> LiveSimd
            end,
            InArena0 = (Mod10 =:= 7),
            BodyInsts = xa_air_ra_gen_blk_insts(Bvids, Lv0, Li0, Lf0, Ls0, Bid, InArena0, nil),
            LastBvid = al_nth(al_wrap((NBody - 1)), Bvids),
            RetInst = case (al_wrap((Bid + 1)) =:= NBlks) of
                true -> [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(Lv0, any)], nil, nil, 0)];
                false ->
                    [
                        xa_air_ra_mk_minst(
                            case al_truthy(IsDiamondSplit) of
                                true -> "br";
                                false -> "jump"
                            end,
                            [xa_air_ra_mk_use(LastBvid, any)],
                            nil,
                            nil,
                            case al_truthy(IsDiamondSplit) of
                                true -> 8;
                                false -> 0
                            end
                        )
                    ]
            end,
            Minsts = xa_append_fast(BodyInsts, RetInst),
            NextBid = al_wrap((Bid + 1)),
            Succs = case (NextBid =:= NBlks) of
                true -> nil;
                false -> case al_truthy(IsLoopBody) of
                    true -> [al_wrap((Bid - 1)), NextBid];
                    false -> case al_truthy(IsDiamondSplit) of
                        true -> [NextBid, al_wrap((Bid + 2))];
                        false -> case ((Mod10 =:= 5) andalso (al_wrap((Bid + 2)) < NBlks)) of
                            true -> [al_wrap((Bid + 2))];
                            false -> [NextBid]
                        end
                    end
                end
            end,
            Ecs = case al_truthy(IsLoopBody) of
                true -> HdrP0 = al_wrap((NextVid - Vpb)),
                HdrP1 = al_wrap((HdrP0 + 1)),
                [[al_wrap((Bid - 1)), [al_cons(HdrP0, HdrP1), al_cons(HdrP1, HdrP0)]]];
                false -> case ((al_mod(NextBid, 10) =:= 2) andalso (al_wrap((NextBid + 3)) =< NBlks)) of
                    true -> Np0 = al_wrap((NextVid + al_wrap((NParams + NBody)))),
                    Np1 = al_wrap((Np0 + 1)),
                    [[NextBid, [al_cons(Np0, Lv0), al_cons(Np1, Lv0)]]];
                    false -> case ((al_mod(NextBid, 10) =:= 7) andalso (NextBid < NBlks)) of
                        true -> Np0_1 = al_wrap((NextVid + al_wrap((NParams + NBody)))),
                        Np1_1 = al_wrap((Np0_1 + 1)),
                        [[NextBid, [al_cons(Np0_1, Lv0), al_cons(Np1_1, Lv0)]]];
                        false -> case ((Mod10 =:= 5) andalso
                            (al_wrap((Bid + 2)) < NBlks) andalso
                            (al_mod(al_wrap((Bid + 2)), 10) =:= 7)) of
                            true -> Np0_2 = al_wrap((NextVid + al_wrap((NParams + al_wrap((NBody + Vpb)))))),
                            Np1_2 = al_wrap((Np0_2 + 1)),
                            [[al_wrap((Bid + 2)), [al_cons(Np0_2, Lv0), al_cons(Np1_2, Lv0)]]];
                            false -> nil
                        end
                    end
                end
            end,
            Blk = xa_air_ra_mk_mblk(Bid, ("b" ++ al_str(Bid)), IsCold, Pvids, Minsts, Succs, Ecs),
            VregAcc1 = xa_rev_prepend(BVregs, xa_rev_prepend(PVregs, VregAcc)),
            xa_air_ra_gen_stress_loop(
                al_wrap((Bid + 1)),
                NBlks,
                Vpb,
                al_wrap((NextVid + al_wrap((NParams + NBody)))),
                Lv0,
                Li0,
                Lf0,
                Ls0,
                VregAcc1,
                al_cons(Blk, BlkAcc)
            )
    end.

%% Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
xa_air_ra_gen_stress_mfn(NBlks, VregsPerBlk) ->
    Nb = xa_air_ra_max2(6, NBlks),
    Vpb = xa_air_ra_max2(4, VregsPerBlk),
    xa_air_ra_gen_stress_loop(0, Nb, Vpb, 0, 0, 1, 2, 3, nil, nil).

%% Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
%% Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
xa_air_ra_count_parcopy_movs(Pcs, Acc) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> Acc;
        false -> xa_air_ra_count_parcopy_movs(al_cdr(Pcs), al_wrap((Acc + xa_list_len(al_nth(2, al_car(Pcs))))))
    end.

%% `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
xa_air_ra_cc_chain_insts(I, N, Acc) ->
    case (I > N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_cc_chain_insts(
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_ra_mk_minst(
                    "l.val.bits",
                    [xa_air_ra_mk_use(al_wrap((I - 1)), any)],
                    [xa_air_ra_mk_def(I, any)],
                    nil,
                    0
                ), Acc)
            )
    end.

%% Vregs `0..n` of the copy-chain test function.
xa_air_ra_cc_chain_vregs(I, N, Acc) ->
    case (I > N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_cc_chain_vregs(
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_ra_mk_vreg(I, ("c" ++ number_to_string(I)), "i64"), Acc)
            )
    end.

%% Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
%% away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
%% singletons in both the allocator and the checker.
xa_air_ra_cc_chain_mfn(N) ->
    xa_air_ra_mk_mfn(
        "cc_chain",
        xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(0, N, nil)),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0],
                    xa_air_list_to_vec(xa_append_fast(xa_air_ra_cc_chain_insts(1, N, nil), [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)])),
                    [1],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "exit",
                    nil,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(N, any), xa_air_ra_mk_use(0, any)], nil, nil, 0)]),
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ).

%% True when the full allocation of the `n`-copy chain passes the checker on `target`.
xa_air_ra_cc_chain_ok_p(N, Target) ->
    Mfn = xa_air_ra_cc_chain_mfn(N),
    (not al_null(al_nth(0, xa_air_ra_check_result(Mfn, Target, xa_air_ra_allocate(Mfn, Target))))).

%% Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
% local
xa_air_ra_ccd_parity_p(Cand, Ds, Defs, N, Expected) ->
    Cnt = xa_air_ra_ccd_count(Defs, N, xa_air_ra_ccd_want(Ds, Cand, al_vec(lists:duplicate(N, -1)))),
    Links = xa_air_ra_ccd_links(Ds, Cand, Cnt, al_vec(lists:duplicate(N, -1))),
    Dense = xa_air_ra_sort_car(xa_air_ra_ccd_roots(Ds, Links, nil)),
    SparseCnt = xa_air_ra_cc_count_list(Defs, xa_air_ra_cc_want(Ds, Cand, #{})),
    Sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(Ds, Cand, SparseCnt, nil)),
    ((Dense =:= Sparse) andalso (Dense =:= Expected)).

%% Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
% local
% -spec xa_air_ra_ccd_test_chain(integer(), any(), any(), any()) -> any().
xa_air_ra_ccd_test_chain(D, Cand, Ds, Expected) ->
    case (D =:= 0) of
        true -> xa_air_ra_ccd_parity_p(Cand, Ds, al_cons(0, Ds), 66, Expected);
        false ->
            xa_air_ra_ccd_test_chain(
                al_wrap((D - 1)),
                al_put(Cand, D, al_wrap((D - 1))),
                al_cons(D, Ds),
                case (D =< 64) of
                    true -> al_cons(al_cons(D, 0), Expected);
                    false -> Expected
                end
            )
    end.

%% Exercise the hop boundary, a cycle, and links with redefined or missing sources.
% local
xa_air_ra_ccd_test_p() ->
    case al_truthy(xa_air_ra_ccd_test_chain(65, #{}, nil, nil)) of
        true ->
            xa_air_ra_ccd_parity_p(
                #{0 => 1, 1 => 2, 2 => 3, 3 => 4, 4 => 5, 6 => 7, 7 => 6, 8 => 9},
                [0, 1, 2, 3, 4, 6, 7, 8],
                [0, 1, 2, 3, 4, 5, 5, 6, 7, 8],
                10,
                [[0 | 4], [1 | 4], [2 | 4], [3 | 4]]
            );
        false -> nil
    end.

%% Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
xa_air_ra_bench_run(Mfn, Target) ->
    RFull = xa_air_ra_allocate(Mfn, Target),
    CFull = xa_air_ra_check_result(Mfn, Target, RFull),
    RFast = xa_air_ra_allocate_fast(Mfn, Target),
    CFast = xa_air_ra_check_result(Mfn, Target, RFast),
    [
        al_nth(0, CFull),
        al_nth(0, CFast),
        al_len(al_at(Mfn, 2)),
        al_len(al_at(Mfn, 3)),
        xa_air_ra_res_n_gc_slots(RFull),
        xa_air_ra_res_n_gc_slots(RFast),
        xa_air_ra_res_raw_bytes(RFull),
        xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(RFull), 0),
        al_nth(1, CFull),
        al_nth(1, CFast)
    ].

%% Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
xa_air_ra_sim_parcopy_apply(Movs, Env) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> Env;
        false ->
            M = al_car(Movs),
            Dst = al_nth(1, M),
            Src = al_nth(2, M),
            Val = case maps:is_key(Src, Env) of
                true -> maps:get(Src, Env, nil);
                false -> Src
            end,
            xa_air_ra_sim_parcopy_apply(al_cdr(Movs), al_put(Env, Dst, Val))
    end.

%% Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
xa_air_ra_sim_init_env(Copies, Env) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> Env;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            E1 = case maps:is_key(D, Env) of
                true -> Env;
                false -> al_put(Env, D, ("V_" ++ format_sexp(D)))
            end,
            E2 = case maps:is_key(S, E1) of
                true -> E1;
                false -> al_put(E1, S, ("V_" ++ format_sexp(S)))
            end,
            xa_air_ra_sim_init_env(al_cdr(Copies), E2)
    end.

%% Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
xa_air_ra_sim_verify_copies(Copies, InitEnv, EndEnv) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> true;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            Want = maps:get(S, InitEnv, nil),
            Got = maps:get(D, EndEnv, nil),
            case (Want =:= Got) of
                true -> xa_air_ra_sim_verify_copies(al_cdr(Copies), InitEnv, EndEnv);
                false -> nil
            end
    end.

%% Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
xa_air_ra_sim_no_mem2mem(Movs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Movs)) andalso
            (al_car(al_car(Movs)) =:= mov) andalso
            al_truthy(xa_air_ra_parcopy_slot_p(al_nth(1, al_car(Movs)))) andalso
            al_truthy(xa_air_ra_parcopy_slot_p(al_nth(2, al_car(Movs))))) of
            true -> nil;
            false -> xa_air_ra_sim_no_mem2mem(al_cdr(Movs))
        end
    end.

%% End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
xa_air_ra_sim_parcopy_check_p(Copies, TmpReg) ->
    Movs = xa_air_ra_resolve_parcopy(Copies, TmpReg),
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> nil;
        false ->
            InitEnv = xa_air_ra_sim_init_env(Copies, #{}),
            EndEnv = xa_air_ra_sim_parcopy_apply(Movs, InitEnv),
            case al_truthy(xa_air_ra_sim_no_mem2mem(Movs)) of
                true ->
                    xa_air_ra_sim_verify_copies(Copies, InitEnv, EndEnv);
                false -> nil
            end
    end.

%% Test helper retrieving the scrub-location list at a given `h.arena.exit` position from a scrub plan.
xa_air_ra_find_scrub_entry(AePos, Plan) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Plan)) =:= AePos) of
            true -> al_nth(1, al_car(Plan));
            false -> xa_air_ra_find_scrub_entry(AePos, al_cdr(Plan))
        end
    end.

%% Test helper checking whether an allocation's move list contains at least one move of a given kind.
xa_air_ra_has_move_kind_p(Moves, Kind) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> nil;
        false -> case (al_nth(2, al_car(Moves)) =:= Kind) of
            true -> true;
            false -> xa_air_ra_has_move_kind_p(al_cdr(Moves), Kind)
        end
    end.

%% Self-test: the chain links c1..cN (l.i64.to.ptr / l.ptr.to.i64 alternately, each copying the previous) from `i`.
xa_air_ra_chain_insts(I, N, Acc) ->
    case (I > N) of
        true -> Acc;
        false ->
            xa_air_ra_chain_insts(
                al_wrap((I + 1)),
                N,
                (Acc ++ ("(= (c" ++ (al_str(I) ++ (case ((I band 1) =:= 1) of
                    true -> " ptr) (l.i64.to.ptr ";
                    false -> " i64) (l.ptr.to.i64 "
                end ++ (case (I =:= 1) of
                    true -> "x";
                    false -> ("c" ++ al_str(al_wrap((I - 1))))
                end ++ ")) ")))))
            )
    end.

%% Self-test: AIR source of a function chaining `n` pure re-typing copies of its parameter `x`, with `x` and the last
%% link both live at the end (every link overlaps `x`, so copy classes decide whether a link may share its register).
xa_air_ra_chain_src(N) ->
    ("(func copy_chain ((x i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((x i64)) " ++ (xa_air_ra_chain_insts(1, N, "") ++ (case ((N band 1) =:= 0) of
    true -> ("(= (s i64) (l.add x c" ++ (al_str(N) ++ ")) "));
    false -> ("(= (r i64) (l.load (type i64) c" ++ (al_str(N) ++ " (i 0))) (= (s i64) (l.add x r)) "))
end ++ "(ret s)))"))).

%% Self-test: true when every interval's copy class (allocator) equals the checker's class of its vreg.
xa_air_ra_chain_cls_agree_p(Ivs, Ccm) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> true;
        false -> case (xa_air_ra_iv_class(al_car(Ivs)) =:= xa_air_ra_chk_cls(al_at(al_car(Ivs), 0), Ccm)) of
            true -> xa_air_ra_chain_cls_agree_p(al_cdr(Ivs), Ccm);
            false -> nil
        end
    end.

%% Self-test: a copy chain of `n` links allocates and passes the post-RA check on `target` (full and fast allocators),
%% and the allocator's copy classes equal the checker's (both stop a chain at 64 hops).
xa_air_ra_chain_check(N, Target) ->
    Fn = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_chain_src(N))))),
    Mfn = xa_air_ra_from_air_fn(Fn, Target),
    Res = xa_air_ra_allocate(Mfn, Target),
    Fast = xa_air_ra_allocate_fast(Mfn, Target),
    case al_truthy(al_nth(0, xa_air_ra_check_result(Mfn, Target, Res))) of
        true ->
            case al_truthy(al_nth(0, xa_air_ra_check_result(Mfn, Target, Fast))) of
                true ->
                    xa_air_ra_chain_cls_agree_p(
                        xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(Res)),
                        xa_air_ra_chk_cc_roots(Mfn, xa_air_ra_res_order(Res))
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
xa_air_ra_spill_homes_test() ->
    Gc0 = al_vec([0, "val", 0, 2]),
    Raw0 = al_vec([1, "i64", 1, 2]),
    Gc1 = al_vec([2, "val", 2, 4]),
    Gc2 = al_vec([3, "val", 3, 4]),
    Simd0 = al_vec([4, "simd", 3, 4]),
    St = al_vec([#{}, nil, [Gc1, Simd0, Gc2, Raw0, Gc0], nil, 0]),
    Homes = xa_air_ra_lx_spill_homes(St, true),
    Locs = al_at(Homes, 0),
    ((al_at(Homes, 1) =:= 2) andalso
        (al_at(Homes, 2) =:= 1) andalso
        (maps:get(0, al_at(Homes, 3), nil) =:= 16) andalso
        (maps:get(0, Locs, nil) =:= maps:get(3, Locs, nil)) andalso
        (not (maps:get(0, Locs, nil) =:= maps:get(2, Locs, nil))) andalso
        (maps:get(1, Locs, nil) =:= maps:get(4, Locs, nil)) andalso
        (not (maps:get(0, Locs, nil) =:= maps:get(1, Locs, nil)))).

%% Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
xa_air_ra_mk_liv_test_vregs(I, Nv, Acc) ->
    case (I >= Nv) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_mk_liv_test_vregs(
                al_wrap((I + 1)),
                Nv,
                al_cons(xa_air_ra_mk_vreg(I, ("v" ++ al_str(I)), "i64"), Acc)
            )
    end.

%% Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
xa_air_ra_liv_multi_ok_p(Nv) ->
    Hi = al_wrap((Nv - 1)),
    Mid = al_wrap(al_div(Nv, 2)),
    B0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        nil,
        [0],
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(Mid, any)], nil, 0),
                xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(Mid, any)], nil, nil, 0)
            ]
        ),
        [1, 2],
        nil
    ),
    B1 = xa_air_ra_mk_mblk(
        1,
        "loop",
        nil,
        [1],
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_minst(
                    "l.add",
                    [xa_air_ra_mk_use(1, any), xa_air_ra_mk_use(Mid, any)],
                    [xa_air_ra_mk_def(Hi, any)],
                    nil,
                    0
                ),
                xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(Hi, any)], nil, nil, 0)
            ]
        ),
        [1, 2],
        [[1, [al_cons(1, Hi)]]]
    ),
    B2 = xa_air_ra_mk_mblk(
        2,
        "done",
        nil,
        nil,
        xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(Hi, any)], nil, nil, 0)]),
        nil,
        nil
    ),
    Mfn = xa_air_ra_mk_mfn(
        "liv_multi",
        xa_air_ra_mk_liv_test_vregs(0, Nv, nil),
        al_vec([B0, B1, B2]),
        nil,
        nil,
        nil
    ),
    Ord = [0, 1, 2],
    Lbm = xa_air_ra_liveness(Mfn, Ord, 0),
    Lgn = xa_air_ra_liveness_general(Mfn, Ord, 0),
    ((al_nth(0, Lbm) =:= al_nth(0, Lgn)) andalso (al_nth(1, Lbm) =:= al_nth(1, Lgn))).

%% A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
xa_air_ra_compact_crossing_test(Target) ->
    Clobs = [al_cons(2, xa_air_ra_tgt_reserved(Target))],
    Xpc = xa_air_ra_xp_context(nil, nil, Clobs, nil),
    Xq = xa_air_ra_xq_context(Xpc, xa_air_ra_build_clob_map(Target, nil, nil, Clobs), Target, 4),
    Next = al_at(Xq, 5),
    Kinds = al_at(Xq, 2),
    Masks = al_at(Xq, 3),
    ((xa_air_ra_xq_ranges([al_cons(0, 4)], Next, Kinds, Masks, 0, 0) =:= al_cons(8, 0)) andalso
        al_null(xa_air_ra_xq_ranges([al_cons(2, 4)], Next, Kinds, Masks, 0, 0))).

%% The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
xa_air_ra_ae_with_rid(Aes, Rid) ->
    case (Aes =:= nil orelse Aes =:= []) of
        true -> nil;
        false -> case (al_nth(2, al_car(Aes)) =:= Rid) of
            true -> al_car(Aes);
            false -> xa_air_ra_ae_with_rid(al_cdr(Aes), Rid)
        end
    end.

%% True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
%% how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
xa_air_ra_ae_scrubs_p(Res, Ae, Vids) ->
    Entry = xa_air_ra_chk_ae_find(al_nth(0, Ae), xa_air_ra_res_scrub_plan(Res)),
    case (Entry =:= nil orelse Entry =:= []) of
        true -> nil;
        false -> xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(Res), al_nth(1, Entry), Vids)
    end.

%% Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
xa_air_ra_ae_scrubs_locs_p(LocMap, Locs, Vids) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> true;
        false -> case al_null(maps:get(al_car(Vids), LocMap, nil)) of
            true -> nil;
            false -> case (not al_truthy(xa_air_ra_in_list_p(maps:get(al_car(Vids), LocMap, nil), Locs))) of
                true -> nil;
                false -> xa_air_ra_ae_scrubs_locs_p(LocMap, Locs, al_cdr(Vids))
            end
        end
    end.

%% The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
xa_air_ra_arena_edge_hnd(Bid, Succ) ->
    xa_air_ra_mk_mblk_h(
        Bid,
        "hnd",
        true,
        true,
        nil,
        [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
        [Succ],
        nil
    ).

%% The returning exit block (id `bid`) of the arena-edge fixtures.
xa_air_ra_arena_edge_ret(Bid) ->
    xa_air_ra_mk_mblk(Bid, "exit", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil).

%% An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
xa_air_ra_arena_edge_mfn(Nm, Blocks, Blame) ->
    al_cons(xa_air_ra_mk_mfn(
    Nm,
    xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "ev0", "val"), xa_air_ra_mk_vreg(1, "ev1", "val")]),
    xa_air_list_to_vec(Blocks),
    true,
    true,
    nil
), Blame).

%% Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
%% `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
%% abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
%% closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
%% jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
%% unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
%% opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
%% the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
%% after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
xa_air_ra_arena_edge_fixture(Which) ->
    Ce = xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 65),
    Cx = xa_air_ra_mk_minst("h.catch.exit", nil, nil, nil, 129),
    Ae = xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
    Ax = xa_air_ra_mk_minst("h.arena.exit", nil, nil, nil, 33),
    Call = xa_air_ra_mk_minst("call", nil, nil, nil, 3),
    Jmp = xa_air_ra_mk_minst("jump", nil, nil, nil, 0),
    Br = xa_air_ra_mk_minst("br", nil, nil, nil, 0),
    case (Which =:= "diamond") of
        true -> xa_air_ra_arena_edge_mfn(
            "arena_edge_diamond",
            [
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    nil,
                    nil,
                    nil,
                    [Ce, Call, Cx, Br],
                    [1, 2, 3],
                    [1, 2],
                    nil,
                    [al_cons(0, 3)]
                ),
                xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                xa_air_ra_mk_mblk(2, "right", nil, nil, [Jmp], [4], nil),
                xa_air_ra_arena_edge_hnd(3, 4),
                xa_air_ra_arena_edge_ret(4)
            ],
            3
        );
        false -> case (Which =:= "loop") of
            true -> xa_air_ra_arena_edge_mfn(
                "arena_edge_loop",
                [
                    xa_air_ra_mk_mblk_hn(
                        0,
                        "entry",
                        nil,
                        nil,
                        nil,
                        [Ce, Call, Cx, Jmp],
                        [1, 2],
                        [2],
                        nil,
                        [al_cons(0, 1)]
                    ),
                    xa_air_ra_arena_edge_hnd(1, 2),
                    xa_air_ra_mk_mblk(2, "body", nil, nil, [Ae, Call, Br], [1, 3], nil),
                    xa_air_ra_arena_edge_ret(3)
                ],
                1
            );
            false -> case (Which =:= "open") of
                true -> xa_air_ra_arena_edge_mfn(
                    "arena_edge_open",
                    [
                        xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Br], [1, 2, 3], [1, 2], nil, [al_cons(0, 3)]),
                        xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                        xa_air_ra_mk_mblk(2, "right", nil, nil, [Cx, Jmp], [4], nil),
                        xa_air_ra_arena_edge_hnd(3, 4),
                        xa_air_ra_arena_edge_ret(4)
                    ],
                    3
                );
                false -> case (Which =:= "reenter") of
                    true -> xa_air_ra_arena_edge_mfn(
                        "arena_edge_reenter",
                        [
                            xa_air_ra_mk_mblk_hn(
                                0,
                                "entry",
                                nil,
                                nil,
                                nil,
                                [Ce, Call, Cx, Ae, Jmp],
                                [1],
                                [1],
                                nil,
                                [al_cons(0, 1)]
                            ),
                            xa_air_ra_arena_edge_hnd(1, 2),
                            xa_air_ra_arena_edge_ret(2)
                        ],
                        1
                    );
                    false -> case (Which =:= "unreached") of
                        true -> xa_air_ra_arena_edge_mfn(
                            "arena_edge_unreached",
                            [
                                xa_air_ra_mk_mblk(0, "entry", nil, nil, [Br], [1, 2], nil),
                                xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                                xa_air_ra_mk_mblk(2, "right", nil, nil, [Jmp], [3], nil),
                                xa_air_ra_mk_mblk_h(
                                    3,
                                    "hnd",
                                    true,
                                    true,
                                    nil,
                                    [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)],
                                    nil,
                                    nil
                                ),
                                xa_air_ra_mk_mblk_hn(4, "dead", nil, nil, nil, [Ce, Jmp], [3], [3], nil, [al_cons(0, 3)])
                            ],
                            3
                        );
                        false -> case (Which =:= "m3") of
                            true -> xa_air_ra_arena_edge_mfn(
                                "arena_edge_m3",
                                [
                                    xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Ae, Call, Jmp], [1], [1], nil, [al_cons(0, 1)]),
                                    xa_air_ra_arena_edge_hnd(1, 2),
                                    xa_air_ra_arena_edge_ret(2)
                                ],
                                1
                            );
                            false -> case (Which =:= "m4") of
                                true -> xa_air_ra_arena_edge_mfn(
                                    "arena_edge_m4",
                                    [
                                        xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Ae, Jmp], [1], [1], nil, [al_cons(0, 1)]),
                                        xa_air_ra_arena_edge_hnd(1, 2),
                                        xa_air_ra_arena_edge_ret(2)
                                    ],
                                    1
                                );
                                false -> case (Which =:= "m1") of
                                    true -> xa_air_ra_arena_edge_mfn(
                                        "arena_edge_m1",
                                        [
                                            xa_air_ra_mk_mblk_hn(
                                                0,
                                                "entry",
                                                nil,
                                                nil,
                                                nil,
                                                [Ae, Ce, Call, Cx, Ax, Jmp],
                                                [1, 2],
                                                [2],
                                                nil,
                                                [al_cons(1, 1)]
                                            ),
                                            xa_air_ra_mk_mblk_h(1, "hnd", true, true, nil, [Ax, Jmp], [2], nil),
                                            xa_air_ra_arena_edge_ret(2)
                                        ],
                                        nil
                                    );
                                    false -> case (Which =:= "m2") of
                                        true -> xa_air_ra_arena_edge_mfn(
                                            "arena_edge_m2",
                                            [
                                                xa_air_ra_mk_mblk_hn(
                                                    0,
                                                    "entry",
                                                    nil,
                                                    nil,
                                                    nil,
                                                    [Ce, Call, Cx, Ae, Jmp],
                                                    [1, 2],
                                                    [2],
                                                    nil,
                                                    [al_cons(0, 1)]
                                                ),
                                                xa_air_ra_arena_edge_hnd(1, 3),
                                                xa_air_ra_mk_mblk(2, "b1", nil, nil, [Ax, Jmp], [3], nil),
                                                xa_air_ra_arena_edge_ret(3)
                                            ],
                                            nil
                                        );
                                        false -> xa_air_ra_arena_edge_mfn(
                                            "arena_edge_closed",
                                            [
                                                xa_air_ra_mk_mblk_hn(
                                                    0,
                                                    "entry",
                                                    nil,
                                                    nil,
                                                    nil,
                                                    [
                                                        Ce,
                                                        Ae,
                                                        xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(0, any)], nil, 3),
                                                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 33),
                                                        Cx,
                                                        Jmp
                                                    ],
                                                    [1, 2],
                                                    [2],
                                                    nil,
                                                    [al_cons(0, 1)]
                                                ),
                                                xa_air_ra_arena_edge_hnd(1, 2),
                                                xa_air_ra_mk_mblk(2, "join", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil)
                                            ],
                                            nil
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
%% inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
%% the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
xa_air_ra_arena_edge_air(Which) ->
    Hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ",
    Tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))",
    case (Which =:= "m1") of
        true -> (Hd ++ "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)" ++ " (= (z val) (h.arena.exit y)) (jump join))" ++ " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))");
        false -> case (Which =:= "m2") of
            true -> (Hd ++ "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))" ++ " (block b1 () (= (z val) (h.arena.exit x)) (jump join))" ++ Tl);
            false -> case (Which =:= "m3") of
                true -> (Hd ++ "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))" ++ Tl);
                false -> case (Which =:= "m5") of
                    true -> (Hd ++ "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))" ++ Tl);
                    false -> (Hd ++ "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))" ++ Tl)
                end
            end
        end
    end.

%% Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
%% `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
%% returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
%% arena-CFG refusal instead, which a regression test observes through `--call`.
xa_air_ra_arena_edge_refusal(Which) ->
    FastP = case (al_len(Which) > 5) of true -> string_eq_at(Which, 0, "fast-"); false -> nil end,
    A64P = case (al_len(Which) > 4) of true -> string_eq_at(Which, 0, "a64-"); false -> nil end,
    N0 = case al_truthy(FastP) of
        true -> al_sub(Which, 5, al_len(Which));
        false -> case al_truthy(A64P) of
            true -> al_sub(Which, 4, al_len(Which));
            false -> Which
        end
    end,
    AirP = case (al_len(N0) > 4) of true -> string_eq_at(N0, 0, "air-"); false -> nil end,
    Name = case al_truthy(AirP) of
        true -> al_sub(N0, 4, al_len(N0));
        false -> N0
    end,
    Tgt = case al_truthy(A64P) of
        true -> xa_air_ra_target_a64();
        false -> xa_air_ra_target_x64()
    end,
    Mfn = case al_truthy(AirP) of
        true ->
            xa_air_ra_from_air_fn(
                al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_arena_edge_air(Name))))),
                Tgt
            );
        false -> al_car(xa_air_ra_arena_edge_fixture(Name))
    end,
    Res = case al_truthy(FastP) of
        true -> xa_air_ra_allocate_fast(Mfn, Tgt);
        false -> xa_air_ra_allocate(Mfn, Tgt)
    end,
    xa_air_ra_check_result(Mfn, Tgt, Res).

%% The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
%% AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
xa_air_ra_arena_edge_air_blame(Which, Target) ->
    al_nth(2, xa_air_ra_arena_cfg_probe(
    xa_air_ra_mfn_blks(
        xa_air_ra_from_air_fn(
            al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_arena_edge_air(Which))))),
            Target
        )
    )
)).

%% True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
%% ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
xa_air_ra_arena_edge_refused_p(Which, Target) ->
    Fx = xa_air_ra_arena_edge_fixture(Which),
    Chk = xa_air_ra_check_result(al_car(Fx), Target, nil),
    ((not al_null(al_cdr(Fx))) andalso
        (al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(al_car(Fx)))) =:= al_cdr(Fx)) andalso
        al_null(al_nth(0, Chk)) andalso
        (al_nth(1, Chk) =:= [("arena-cfg ambiguous region stack at block " ++ al_str(al_cdr(Fx)))])).

%% Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
%% handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
%% arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
xa_air_ra_arena_audit_tests(Tx64, Ta64) ->
    Vregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "av0", "val"),
            xa_air_ra_mk_vreg(1, "av1", "val"),
            xa_air_ra_mk_vreg(2, "av2", "val"),
            xa_air_ra_mk_vreg(3, "av3", "val")
        ]
    ),
    MDeadCe = xa_air_ra_mk_mfn(
        "audit_dead_ce",
        Vregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, nil, [xa_air_ra_mk_minst("br", nil, nil, nil, 0)], [1, 2], nil),
                xa_air_ra_mk_mblk(
                    1,
                    "left",
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [3],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    2,
                    "right",
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [3],
                    nil
                ),
                xa_air_ra_mk_mblk_h(
                    3,
                    "hjoin",
                    nil,
                    true,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 33),
                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(1, any)], nil, nil, 0)
                    ],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "dead_ce",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 64),
                        xa_air_ra_mk_minst("ret", nil, nil, nil, 0)
                    ],
                    [3],
                    nil,
                    nil,
                    [al_cons(0, 3)]
                )
            ]
        ),
        true,
        true,
        nil
    ),
    DeadCeBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MDeadCe))),
    BCe = xa_air_ra_mk_mblk_hn(
        1,
        "ce_blk",
        nil,
        nil,
        nil,
        [
            xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 64),
            xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(0, any)], nil, 3),
            xa_air_ra_mk_minst("h.catch.exit", nil, nil, nil, 128),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any)], nil, nil, 0)
        ],
        [3],
        nil,
        nil,
        [al_cons(0, 3)]
    ),
    BBad = xa_air_ra_mk_mblk(
        2,
        "bad_norm",
        nil,
        nil,
        [
            xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
            xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
        ],
        [3],
        nil
    ),
    BHnd = xa_air_ra_mk_mblk_h(
        3,
        "hblk",
        nil,
        true,
        nil,
        [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)],
        nil,
        nil
    ),
    MOrd12 = xa_air_ra_mk_mfn(
        "audit_ord12",
        Vregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, nil, [xa_air_ra_mk_minst("br", nil, nil, nil, 0)], [1, 2], nil),
                BCe,
                BBad,
                BHnd
            ]
        ),
        true,
        true,
        nil
    ),
    MOrd21 = xa_air_ra_mk_mfn(
        "audit_ord21",
        Vregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, nil, [xa_air_ra_mk_minst("br", nil, nil, nil, 0)], [2, 1], nil),
                BCe,
                BBad,
                BHnd
            ]
        ),
        true,
        true,
        nil
    ),
    Ord12Bid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MOrd12))),
    Ord21Bid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MOrd21))),
    AirNorm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))",
    AirJump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))",
    MNorm = xa_air_ra_from_air_fn(al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirNorm)))), Tx64),
    MJump = xa_air_ra_from_air_fn(al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirJump)))), Tx64),
    NormBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MNorm))),
    JumpBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MJump))),
    ChkNorm = xa_air_ra_check_result(MNorm, Tx64, nil),
    ChkJump = xa_air_ra_check_result(MJump, Tx64, nil),
    AirCeAe = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))",
    AfCa = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirCeAe)))),
    MxCa = xa_air_ra_from_air_fn(AfCa, Tx64),
    MaCa = xa_air_ra_from_air_fn(AfCa, Ta64),
    RxF = xa_air_ra_allocate(MxCa, Tx64),
    RxQ = xa_air_ra_allocate_fast(MxCa, Tx64),
    RaF = xa_air_ra_allocate(MaCa, Ta64),
    RaQ = xa_air_ra_allocate_fast(MaCa, Ta64),
    AexF = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RxF))),
    AexQ = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RxQ))),
    AeaF = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RaF))),
    AeaQ = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RaQ))),
    Sp0 = xa_air_ra_res_scrub_plan(RxF),
    BadSp = al_cons([al_nth(0, al_car(Sp0)), nil], al_cdr(Sp0)),
    BadRx = al_vec([
        'ra-result',
        full,
        "x86-64",
        xa_air_ra_res_loc_map(RxF),
        xa_air_ra_res_loc_vec(RxF),
        xa_air_ra_res_counted_p(RxF),
        xa_air_ra_res_n_gc_slots(RxF),
        xa_air_ra_res_saved_roots(RxF),
        xa_air_ra_res_saved_rawsave(RxF),
        xa_air_ra_res_saved_fpsave(RxF),
        xa_air_ra_res_raw_bytes(RxF),
        xa_air_ra_res_total_frame_bytes(RxF),
        BadSp,
        xa_air_ra_res_parcopies(RxF),
        xa_air_ra_res_moves(RxF),
        xa_air_ra_res_order(RxF),
        xa_air_ra_res_ivinfo(RxF),
        xa_air_ra_res_save_plan(RxF)
    ]),
    case (DeadCeBid =:= 3) of
        true ->
            case (Ord12Bid =:= 3) of
                true ->
                    case (Ord21Bid =:= 3) of
                        true ->
                            case (NormBid =:= 2) of
                                true ->
                                    case (JumpBid =:= 3) of
                                        true ->
                                            case al_null(al_nth(0, ChkNorm)) of
                                                true ->
                                                    case al_null(al_nth(0, ChkJump)) of
                                                        true ->
                                                            case al_truthy(al_car(xa_air_verify_fn(AfCa, nil, #{}))) of
                                                                true ->
                                                                    case al_truthy(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, RxF))) of
                                                                        true ->
                                                                            case al_truthy(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, RxQ))) of
                                                                                true ->
                                                                                    case al_truthy(al_nth(0, xa_air_ra_check_result(MaCa, Ta64, RaF))) of
                                                                                        true ->
                                                                                            case al_truthy(al_nth(0, xa_air_ra_check_result(MaCa, Ta64, RaQ))) of
                                                                                                true ->
                                                                                                    case al_null(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, BadRx))) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_air_ra_ae_scrubs_p(RxF, AexF, [2, 3])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_air_ra_ae_scrubs_p(RxQ, AexQ, [2, 3])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_air_ra_ae_scrubs_p(RaF, AeaF, [2, 3])) of
                                                                                                                                true ->
                                                                                                                                    xa_air_ra_ae_scrubs_p(RaQ, AeaQ, [2, 3]);
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
xa_air_ra_bench_suite() ->
    Tx64 = xa_air_ra_target_x64(),
    Ta64 = xa_air_ra_target_a64(),
    Pc1 = xa_air_ra_sim_parcopy_check_p(
        [al_cons("rax", "rbx"), al_cons("rbx", "rax"), al_cons("rcx", "rax"), al_cons("rdx", "rdx")],
        "r11"
    ),
    Pc2 = xa_air_ra_sim_parcopy_check_p(
        [
            al_cons("x0", "x1"),
            al_cons("x1", "x2"),
            al_cons("x2", "x0"),
            [['gc-slot', 0] | ['gc-slot', 1]],
            [['gc-slot', 1] | ['gc-slot', 0]]
        ],
        "x16"
    ),
    Pc3 = xa_air_ra_sim_parcopy_check_p(
        [
            [['gc-slot', 0] | ['gc-slot', 1]],
            [['gc-slot', 1] | ['gc-slot', 0]],
            al_cons("xmm0", "xmm1"),
            al_cons("xmm1", "xmm0"),
            [['simd-slot', 0] | ['simd-slot', 1]],
            [['simd-slot', 1] | ['simd-slot', 0]]
        ],
        "r11"
    ),
    PcA64SimdFpMovs = xa_air_ra_resolve_parcopy([al_cons(['simd-slot', 0], "d0"), al_cons("d0", "d1")], "x16"),
    PcA64SimdFpOk = case (PcA64SimdFpMovs =:= [[mov, ['simd-slot', 0], "d0"], [mov, "d0", "d1"]]) of
        true ->
            case al_truthy(xa_air_ra_sim_parcopy_check_p(
                [al_cons(['simd-slot', 0], "d0"), al_cons("d0", "d1"), al_cons("d1", "d0")],
                "x16"
            )) of
                true ->
                    case al_truthy(xa_air_ra_sim_parcopy_check_p(
                        [["d0" | ['raw-slot', 0]], [['raw-slot', 0] | ['raw-slot', 1]]],
                        "x16"
                    )) of
                        true ->
                            (xa_air_ra_resolve_parcopy([al_cons(['simd-slot', 0], "xmm0"), al_cons("xmm0", "xmm1")], "r11") =:= [[mov, ['simd-slot', 0], "xmm0"], [mov, "xmm0", "xmm1"]]);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    PcErrTmp = (al_car(xa_air_ra_resolve_parcopy([al_cons("rax", "r11")], "r11")) =:= err),
    PcErrDup = (al_car(xa_air_ra_resolve_parcopy([al_cons("rax", "rbx"), al_cons("rax", "rcx")], "r11")) =:= err),
    AirSrc = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))",
    AirFn = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirSrc)))),
    MfnX64 = xa_air_ra_from_air_fn(AirFn, Tx64),
    MfnA64 = xa_air_ra_from_air_fn(AirFn, Ta64),
    BAirX64 = xa_air_ra_bench_run(MfnX64, Tx64),
    BAirA64 = xa_air_ra_bench_run(MfnA64, Ta64),
    Avregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "v_outer", "val"),
            xa_air_ra_mk_vreg(1, "v_a1", "val"),
            xa_air_ra_mk_vreg(2, "v_a2_cold", "val"),
            xa_air_ra_mk_vreg(3, "v_res2", "val"),
            xa_air_ra_mk_vreg(4, "v_res1", "val")
        ]
    ),
    Ab0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        nil,
        [0],
        [
            xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
            xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 1),
            xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
            xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(1, any)], nil, nil, 0)
        ],
        [2, 1],
        nil
    ),
    Ab1 = xa_air_ra_mk_mblk(
        1,
        "inner_cold",
        true,
        nil,
        [
            xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(2, any)], nil, 1),
            xa_air_ra_mk_minst("call", nil, nil, nil, 3),
            xa_air_ra_mk_minst("h.car", [xa_air_ra_mk_use(2, any)], nil, nil, 0),
            xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
        ],
        [2],
        nil
    ),
    Ab2 = xa_air_ra_mk_mblk(
        2,
        "exits",
        nil,
        nil,
        [
            xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(3, any)], nil, 33),
            xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(3, any)], [xa_air_ra_mk_def(4, any)], nil, 33),
            xa_air_ra_mk_minst(
                "h.cons",
                [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(4, any)],
                [xa_air_ra_mk_def(4, any)],
                nil,
                1
            ),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(4, any)], nil, nil, 0)
        ],
        nil,
        nil
    ),
    Amfn = xa_air_ra_mk_mfn("nested_arena_cold", Avregs, xa_air_list_to_vec([Ab0, Ab1, Ab2]), true, nil, nil),
    ArX64 = xa_air_ra_allocate(Amfn, Tx64),
    AcX64 = xa_air_ra_check_result(Amfn, Tx64, ArX64),
    ArFast = xa_air_ra_allocate_fast(Amfn, Tx64),
    AcFast = xa_air_ra_check_result(Amfn, Tx64, ArFast),
    V2Loc = maps:get(2, xa_air_ra_res_loc_map(ArX64), nil),
    V0Loc = maps:get(0, xa_air_ra_res_loc_map(ArX64), nil),
    V1Loc = maps:get(1, xa_air_ra_res_loc_map(ArX64), nil),
    Ae0Scrubs = al_nth(1, al_nth(0, xa_air_ra_res_scrub_plan(ArX64))),
    ArenaNestedOk = case al_truthy(al_nth(0, AcX64)) of
        true ->
            case al_truthy(al_nth(0, AcFast)) of
                true ->
                    case al_truthy(xa_air_ra_in_list_p(V2Loc, Ae0Scrubs)) of
                        true ->
                            ((not al_truthy(xa_air_ra_in_list_p(V0Loc, Ae0Scrubs))) andalso
                                (not al_truthy(xa_air_ra_in_list_p(V1Loc, Ae0Scrubs))));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Hvregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "hv0", "val"),
            xa_air_ra_mk_vreg(1, "hv_in", "val"),
            xa_air_ra_mk_vreg(2, "hvd", "val"),
            xa_air_ra_mk_vreg(3, "hv_t", "val"),
            xa_air_ra_mk_vreg(4, "hv_h", "val"),
            xa_air_ra_mk_vreg(5, "hv_c", "val"),
            xa_air_ra_mk_vreg(6, "hv_e", "val")
        ]
    ),
    Hb0Insts = [
        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
        xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(0, any)], nil, 3),
        xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 64),
        xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(5, any)], nil, 3),
        xa_air_ra_mk_minst(
            "call",
            [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(5, any)],
            [xa_air_ra_mk_def(1, any)],
            nil,
            3
        ),
        xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(1, any)], nil, nil, 0)
    ],
    Hb1 = xa_air_ra_mk_mblk_h(
        1,
        "hblk",
        nil,
        true,
        [4],
        [
            xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(2, any)], nil, 3),
            xa_air_ra_mk_minst("call", [xa_air_ra_mk_use(4, any)], [xa_air_ra_mk_def(3, any)], nil, 3),
            xa_air_ra_mk_minst(
                "call",
                [xa_air_ra_mk_use(2, any), xa_air_ra_mk_use(3, any)],
                [xa_air_ra_mk_def(1, any)],
                nil,
                3
            ),
            xa_air_ra_mk_minst("jump", [xa_air_ra_mk_use(1, any)], nil, nil, 0)
        ],
        [2],
        nil
    ),
    Hb2 = xa_air_ra_mk_mblk(
        2,
        "join",
        nil,
        [1],
        [
            xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(6, any)], nil, 33),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(6, any)], nil, nil, 0)
        ],
        nil,
        nil
    ),
    HmfnCe = xa_air_ra_mk_mfn(
        "arena_handler_def_ce",
        Hvregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, Hb0Insts, [1, 2], [2], nil, [al_cons(2, 1)]),
                Hb1,
                Hb2
            ]
        ),
        true,
        true,
        nil
    ),
    HmfnNo = xa_air_ra_mk_mfn(
        "arena_handler_def_no_ce",
        Hvregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk_h(0, "entry", nil, nil, nil, Hb0Insts, [1, 2], nil), Hb1, Hb2]),
        true,
        true,
        nil
    ),
    HrCe = xa_air_ra_allocate(HmfnCe, Tx64),
    HrNo = xa_air_ra_allocate(HmfnNo, Tx64),
    HaeCe = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(HrCe)), 1),
    HaeNo = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(HrNo)), 1),
    ArenaHandlerOk = case al_truthy(al_nth(0, xa_air_ra_check_result(HmfnCe, Tx64, HrCe))) of
        true ->
            case al_truthy(al_nth(0, xa_air_ra_check_result(HmfnNo, Tx64, HrNo))) of
                true ->
                    case (not (HaeCe =:= nil orelse HaeCe =:= [])) of
                        true ->
                            case (not (HaeNo =:= nil orelse HaeNo =:= [])) of
                                true ->
                                    case al_truthy(xa_air_ra_ae_scrubs_p(HrCe, HaeCe, [0, 2])) of
                                        true ->
                                            case al_truthy(xa_air_ra_ae_scrubs_p(HrNo, HaeNo, [0, 2])) of
                                                true ->
                                                    case al_null(al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(HmfnCe)))) of
                                                        true ->
                                                            case al_null(al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(HmfnNo)))) of
                                                                true ->
                                                                    case (al_nth(2, xa_air_ra_arena_cfg_probe(
                                                                        xa_air_list_to_vec(
                                                                            [
                                                                                xa_air_ra_mk_mblk(0, "entry", nil, nil, [xa_air_ra_mk_minst("br", nil, nil, nil, 0)], [1, 2], nil),
                                                                                xa_air_ra_mk_mblk(
                                                                                    1,
                                                                                    "left",
                                                                                    nil,
                                                                                    nil,
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                                                                                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                                                                                    ],
                                                                                    [3],
                                                                                    nil
                                                                                ),
                                                                                xa_air_ra_mk_mblk(
                                                                                    2,
                                                                                    "right",
                                                                                    nil,
                                                                                    nil,
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                                                                                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                                                                                    ],
                                                                                    [3],
                                                                                    nil
                                                                                ),
                                                                                xa_air_ra_mk_mblk(
                                                                                    3,
                                                                                    "join",
                                                                                    nil,
                                                                                    [1],
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(6, any)], nil, 33),
                                                                                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(6, any)], nil, nil, 0)
                                                                                    ],
                                                                                    nil,
                                                                                    nil
                                                                                )
                                                                            ]
                                                                        )
                                                                    )) =:= 3) of
                                                                        true ->
                                                                            xa_air_ra_arena_audit_tests(Tx64, Ta64);
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    ArenaEdgeOk = case al_truthy(xa_air_ra_arena_edge_refused_p("diamond", Tx64)) of
        true ->
            case al_truthy(xa_air_ra_arena_edge_refused_p("loop", Tx64)) of
                true ->
                    case al_truthy(xa_air_ra_arena_edge_refused_p("open", Ta64)) of
                        true ->
                            case al_truthy(xa_air_ra_arena_edge_refused_p("reenter", Tx64)) of
                                true ->
                                    case al_truthy(xa_air_ra_arena_edge_refused_p("unreached", Ta64)) of
                                        true ->
                                            case al_truthy(xa_air_ra_arena_edge_refused_p("m3", Tx64)) of
                                                true ->
                                                    case al_truthy(xa_air_ra_arena_edge_refused_p("m4", Ta64)) of
                                                        true ->
                                                            ((xa_air_ra_arena_edge_air_blame("m5", Tx64) =:= 2) andalso
                                                                (xa_air_ra_arena_edge_air_blame("m5", Ta64) =:= 2) andalso
                                                                al_null(xa_air_ra_arena_edge_air_blame("m2", Tx64)) andalso
                                                                (xa_air_ra_arena_edge_refusal("closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("fast-closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("a64-closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("m1") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("fast-m2") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("air-m1") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("a64-air-m2") =:= [true, nil]));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    AirCatch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))",
    AfCatch = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirCatch)))),
    McX64 = xa_air_ra_from_air_fn(AfCatch, Tx64),
    McA64 = xa_air_ra_from_air_fn(AfCatch, Ta64),
    RcX64 = xa_air_ra_allocate(McX64, Tx64),
    RcA64 = xa_air_ra_allocate(McA64, Ta64),
    RcFast = xa_air_ra_allocate_fast(McX64, Tx64),
    CcX64 = xa_air_ra_check_result(McX64, Tx64, RcX64),
    CcA64 = xa_air_ra_check_result(McA64, Ta64, RcA64),
    CcFast = xa_air_ra_check_result(McX64, Tx64, RcFast),
    CatchOk = case al_truthy(al_nth(0, CcX64)) of
        true ->
            case al_truthy(al_nth(0, CcA64)) of
                true ->
                    case al_truthy(al_nth(0, CcFast)) of
                        true ->
                            case al_truthy(xa_air_ra_res_counted_p(RcX64)) of
                                true ->
                                    case (xa_list_len(xa_air_ra_res_saved_roots(RcA64)) =:= 4) of
                                        true ->
                                            case (xa_list_len(xa_air_ra_res_saved_rawsave(RcA64)) =:= 3) of
                                                true ->
                                                    case (xa_list_len(xa_air_ra_res_saved_fpsave(RcA64)) =:= 8) of
                                                        true ->
                                                            xa_air_ra_gc_slot_p(maps:get(0, xa_air_ra_res_loc_map(RcX64), nil));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Lvregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "i64"),
            xa_air_ra_mk_vreg(2, "c", "f64")
        ]
    ),
    Linsts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(0, any)], nil, 1),
            xa_air_ra_mk_minst(
                "ret",
                [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any), xa_air_ra_mk_use(2, fp)],
                nil,
                nil,
                0
            )
        ]
    ),
    RawSpMfn = xa_air_ra_mk_mfn(
        "raw_across_sp",
        Lvregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, [0, 1, 2], Linsts, nil, nil)]),
        true,
        nil,
        nil
    ),
    RspX64 = xa_air_ra_allocate(RawSpMfn, Tx64),
    RspA64 = xa_air_ra_allocate(RawSpMfn, Ta64),
    RawSpOk = case al_truthy(al_nth(0, xa_air_ra_check_result(RawSpMfn, Tx64, RspX64))) of
        true ->
            case al_truthy(al_nth(0, xa_air_ra_check_result(RawSpMfn, Ta64, RspA64))) of
                true ->
                    case al_truthy(xa_air_ra_raw_slot_p(maps:get(1, xa_air_ra_res_loc_map(RspX64), nil))) of
                        true ->
                            xa_air_ra_raw_slot_p(maps:get(2, xa_air_ra_res_loc_map(RspX64), nil));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    UnrMfn = xa_air_ra_mk_mfn(
        "unreach",
        xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v0", "val")]),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, [0], [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)], [2], nil),
                xa_air_ra_mk_mblk(1, "dead", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil),
                xa_air_ra_mk_mblk(
                    2,
                    "exit",
                    nil,
                    nil,
                    [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any)], nil, nil, 0)],
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ),
    UnrOrd = xa_air_ra_rpo_order(UnrMfn),
    RpoOk = (UnrOrd =:= [0, 2, 1]),
    RX64 = xa_air_ra_allocate(MfnX64, Tx64),
    BadLm = al_put(xa_air_ra_res_loc_map(RX64), 1, "rax"),
    BadRes = al_vec([
        'ra-result',
        full,
        "x86-64",
        BadLm,
        xa_air_ra_res_loc_vec(RX64),
        true,
        xa_air_ra_res_n_gc_slots(RX64),
        xa_air_ra_res_saved_roots(RX64),
        nil,
        nil,
        xa_air_ra_res_raw_bytes(RX64),
        xa_air_ra_res_total_frame_bytes(RX64),
        xa_air_ra_res_scrub_plan(RX64),
        xa_air_ra_res_parcopies(RX64),
        xa_air_ra_res_moves(RX64),
        xa_air_ra_res_order(RX64),
        xa_air_ra_res_ivinfo(RX64)
    ]),
    NegChk = xa_air_ra_check_result(MfnX64, Tx64, BadRes),
    AirAlloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))",
    AfAlloca = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirAlloca)))),
    AlScan = xa_air_ra_scan_allocas(AfAlloca),
    AlTot = al_car(AlScan),
    AlM = al_cdr(AlScan),
    MaX64 = xa_air_ra_from_air_fn(AfAlloca, Tx64),
    MaA64 = xa_air_ra_from_air_fn(AfAlloca, Ta64),
    BaX64 = xa_air_ra_bench_run(MaX64, Tx64),
    BaA64 = xa_air_ra_bench_run(MaA64, Ta64),
    AllocaOk = case (AlTot =:= 48) of
        true ->
            case maps:is_key("b0", AlM) of
                true ->
                    case (maps:get("b0", AlM, nil) =:= 0) of
                        true ->
                            case maps:is_key("b1", AlM) of
                                true ->
                                    case (maps:get("b1", AlM, nil) =:= 32) of
                                        true ->
                                            case al_truthy(al_nth(0, BaX64)) of
                                                true ->
                                                    case al_truthy(al_nth(1, BaX64)) of
                                                        true ->
                                                            case al_truthy(al_nth(0, BaA64)) of true -> al_nth(1, BaA64); false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Stress = xa_air_ra_gen_stress_mfn(100, 10),
    BStressX64 = xa_air_ra_bench_run(Stress, Tx64),
    BStressA64 = xa_air_ra_bench_run(Stress, Ta64),
    AirTcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))",
    AfTc = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirTcall)))),
    MtcX64 = xa_air_ra_from_air_fn(AfTc, Tx64),
    RtcX64 = xa_air_ra_allocate(MtcX64, Tx64),
    CtcX64 = xa_air_ra_check_result(MtcX64, Tx64, RtcX64),
    TcOrd = xa_air_ra_res_order(RtcX64),
    TcIvs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(RtcX64)),
    TcOk = case al_truthy(al_nth(0, CtcX64)) of
        true ->
            ((TcOrd =:= [0, 2, 1]) andalso
                al_null(xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(RtcX64))) andalso
                al_null(al_at(al_nth(1, TcIvs), 5)));
        false -> nil
    end,
    NgVregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")]),
    NgInsts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst(
                "call.rt",
                [xa_air_ra_mk_use(0, [fixed, "rdi"])],
                [xa_air_ra_mk_def(0, [fixed, "rax"])],
                xa_air_ra_tgt_all_caller(Tx64),
                2
            ),
            xa_air_ra_mk_minst(
                "l.add",
                [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any)],
                [xa_air_ra_mk_def(0, any)],
                nil,
                0
            ),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, [fixed, "rax"])], nil, nil, 0)
        ]
    ),
    NgMfn = xa_air_ra_mk_mfn(
        "nogc_raw_root",
        NgVregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, [0, 1], NgInsts, nil, nil)]),
        nil,
        nil,
        nil
    ),
    RngX64 = xa_air_ra_allocate(NgMfn, Tx64),
    CngX64 = xa_air_ra_check_result(NgMfn, Tx64, RngX64),
    LocB = maps:get(1, xa_air_ra_res_loc_map(RngX64), nil),
    BadNgRes = al_vec([
        'ra-result',
        full,
        "x86-64",
        xa_air_ra_res_loc_map(RngX64),
        xa_air_ra_res_loc_vec(RngX64),
        true,
        1,
        [al_cons(0, LocB)],
        nil,
        nil,
        0,
        16,
        nil,
        nil,
        nil,
        xa_air_ra_res_order(RngX64),
        xa_air_ra_res_ivinfo(RngX64)
    ]),
    NegRawRoot = xa_air_ra_check_result(NgMfn, Tx64, BadNgRes),
    RawRootOk = case al_truthy(al_nth(0, CngX64)) of
        true ->
            case (not al_truthy(xa_air_ra_res_counted_p(RngX64))) of
                true ->
                    case is_list(LocB) of
                        true ->
                            case al_truthy(xa_air_ra_tgt_is_root_p(Tx64, LocB)) of
                                true ->
                                    case al_truthy(xa_air_ra_in_list_p(LocB, xa_air_ra_res_saved_roots(RngX64))) of
                                        true ->
                                            al_null(al_nth(0, NegRawRoot));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    LivBm = xa_air_ra_liveness(MtcX64, TcOrd, 0),
    LivGen = xa_air_ra_liveness_general(MtcX64, TcOrd, 0),
    LivEqOk = case (al_nth(0, LivBm) =:= al_nth(0, LivGen)) of
        true ->
            case (al_nth(1, LivBm) =:= al_nth(1, LivGen)) of
                true ->
                    case al_truthy(xa_air_ra_liv_multi_ok_p(90)) of
                        true ->
                            xa_air_ra_liv_multi_ok_p(180);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    CsMfn = xa_air_ra_mk_mfn(
        "csp_neg",
        xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0],
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(1, any)], ["rax", "rcx"], 257),
                            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any)], nil, nil, 0)
                        ]
                    ),
                    nil,
                    nil
                )
            ]
        ),
        true,
        nil,
        nil
    ),
    CsRes = xa_air_ra_allocate(CsMfn, Tx64),
    CsReg = maps:get(0, xa_air_ra_res_loc_map(CsRes), nil),
    CsBad = al_vec([
        'ra-result',
        full,
        "x86-64",
        xa_air_ra_res_loc_map(CsRes),
        xa_air_ra_res_loc_vec(CsRes),
        xa_air_ra_res_counted_p(CsRes),
        xa_air_ra_res_n_gc_slots(CsRes),
        xa_air_ra_res_saved_roots(CsRes),
        nil,
        nil,
        0,
        xa_air_ra_res_total_frame_bytes(CsRes),
        xa_air_ra_res_scrub_plan(CsRes),
        xa_air_ra_res_parcopies(CsRes),
        xa_air_ra_res_moves(CsRes),
        xa_air_ra_res_order(CsRes),
        xa_air_ra_res_ivinfo(CsRes),
        [[2 | [[CsReg, ['raw-slot', -5], 'raw-int']]]]
    ]),
    BsMfn = xa_air_ra_mk_mfn(
        "csp_bare",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "v", "val"),
                xa_air_ra_mk_vreg(1, "n", "i64"),
                xa_air_ra_mk_vreg(2, "p", "ptr")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0, 1],
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(2, any)], ["rax", "rcx"], 256),
                            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any)], nil, nil, 0)
                        ]
                    ),
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ),
    BsRes = xa_air_ra_allocate(BsMfn, Tx64),
    BsBad = al_vec([
        'ra-result',
        full,
        "x86-64",
        al_put(al_put(al_put(#{}, 0, ['raw-slot', 0]), 1, "rbx"), 2, "rax"),
        al_vec([['raw-slot', 0], "rbx", "rax"]),
        nil,
        0,
        ["rbx"],
        nil,
        nil,
        16,
        16,
        nil,
        nil,
        nil,
        [0],
        xa_air_ra_build_intervals_core(BsMfn, [0], al_vec([nil]), al_vec([nil]), true),
        nil
    ]),
    CspOk = case al_truthy(al_nth(0, xa_air_ra_check_result(CsMfn, Tx64, CsRes))) of
        true ->
            case is_list(CsReg) of
                true ->
                    case al_null(al_nth(0, xa_air_ra_check_result(CsMfn, Tx64, CsBad))) of
                        true ->
                            case al_truthy(al_nth(0, xa_air_ra_check_result(BsMfn, Tx64, BsRes))) of
                                true ->
                                    case al_truthy(xa_air_ra_res_counted_p(BsRes)) of
                                        true ->
                                            al_null(al_nth(0, xa_air_ra_check_result(BsMfn, Tx64, BsBad)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    CcChainOk = case al_truthy(xa_air_ra_ccd_test_p()) of
        true ->
            case al_truthy(xa_air_ra_cc_chain_ok_p(64, Tx64)) of
                true ->
                    case al_truthy(xa_air_ra_cc_chain_ok_p(65, Tx64)) of
                        true ->
                            case al_truthy(xa_air_ra_cc_chain_ok_p(64, Ta64)) of
                                true ->
                                    xa_air_ra_cc_chain_ok_p(65, Ta64);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    FastAeMfn = xa_air_ra_mk_mfn(
        "fast_ae_cold",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "a", "val"),
                xa_air_ra_mk_vreg(1, "b", "val"),
                xa_air_ra_mk_vreg(2, "r", "val")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    nil,
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(0, any)], nil, 257),
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(1, any)], nil, 257),
                            xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(0, any)], nil, nil, 0)
                        ]
                    ),
                    [1, 2],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "mid",
                    nil,
                    nil,
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(2, any)], nil, 33),
                            xa_air_ra_mk_minst("jmp", nil, nil, nil, 0)
                        ]
                    ),
                    [3],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    2,
                    "cold",
                    true,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(1, any)], nil, nil, 0)]),
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk(
                    3,
                    "exit",
                    nil,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, any)], nil, nil, 0)]),
                    nil,
                    nil
                )
            ]
        ),
        true,
        nil,
        nil
    ),
    FastAeX64 = xa_air_ra_allocate_fast(FastAeMfn, Tx64),
    FastAeA64 = xa_air_ra_allocate_fast(FastAeMfn, Ta64),
    FastAeChkX64 = xa_air_ra_check_result(FastAeMfn, Tx64, FastAeX64),
    FastAeChkA64 = xa_air_ra_check_result(FastAeMfn, Ta64, FastAeA64),
    FastAeIv = xa_air_ra_res_ivinfo(FastAeX64),
    FastAeLinPlan = xa_air_ra_build_scrub_plan(
        xa_air_ra_ivinfo_arena_exits(FastAeIv),
        xa_air_ra_ivinfo_ivs(FastAeIv),
        xa_air_ra_res_loc_map(FastAeX64),
        Tx64,
        nil
    ),
    FastAeB0Plan = xa_air_ra_build_scrub_plan_fast(
        xa_air_ra_ivinfo_arena_exits(FastAeIv),
        al_at(FastAeMfn, 3),
        xa_air_ra_res_order(FastAeX64),
        xa_air_ra_ivinfo_blk_spans(FastAeIv),
        xa_air_ra_ivinfo_ivs(FastAeIv),
        xa_air_ra_res_loc_map(FastAeX64),
        Tx64,
        0,
        0,
        nil
    ),
    FastAeOk = case (xa_air_ra_res_order(FastAeX64) =:= [0, 1, 3, 2]) of
        true ->
            case (xa_air_ra_res_order(FastAeA64) =:= [0, 1, 3, 2]) of
                true ->
                    case al_truthy(al_nth(0, FastAeChkX64)) of
                        true ->
                            case al_truthy(al_nth(0, FastAeChkA64)) of
                                true ->
                                    ((FastAeB0Plan =:= FastAeLinPlan) andalso
                                        (not (xa_air_ra_res_scrub_plan(FastAeX64) =:= FastAeLinPlan)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    CeArMfn = xa_air_ra_mk_mfn(
        "catch_arena_snap",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "d0", "val"),
                xa_air_ra_mk_vreg(1, "in_r", "val"),
                xa_air_ra_mk_vreg(2, "out_r", "val")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(0, any)], nil, 257),
                        xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 65),
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [1, 4],
                    [1],
                    nil,
                    [al_cons(2, 4)]
                ),
                xa_air_ra_mk_mblk_hn(
                    1,
                    "inner_a",
                    nil,
                    nil,
                    nil,
                    [xa_air_ra_mk_minst("call", nil, nil, nil, 3), xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
                    [2, 4],
                    [2],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    2,
                    "inner_b",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 33),
                        xa_air_ra_mk_minst("h.catch.exit", nil, nil, nil, 129),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [3],
                    [3],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    3,
                    "join_exit",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(2, any)], nil, 33),
                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, any)], nil, nil, 0)
                    ],
                    nil,
                    nil,
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "catch_h",
                    true,
                    true,
                    nil,
                    [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
                    [3],
                    [3],
                    nil,
                    nil
                )
            ]
        ),
        true,
        true,
        nil
    ),
    CeArCfg = xa_air_ra_compute_arena_cfg(xa_air_ra_mfn_blks(CeArMfn), xa_air_ra_lin_order(CeArMfn)),
    CeArX64 = xa_air_ra_allocate(CeArMfn, Tx64),
    CeArA64 = xa_air_ra_allocate(CeArMfn, Ta64),
    CeArFx64 = xa_air_ra_allocate_fast(CeArMfn, Tx64),
    CeArFa64 = xa_air_ra_allocate_fast(CeArMfn, Ta64),
    CeArOk = case (maps:get(4, al_cdr(CeArCfg), nil) =:= [1]) of
        true ->
            case (maps:get(3, al_cdr(CeArCfg), nil) =:= [1]) of
                true ->
                    case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Tx64, CeArX64))) of
                        true ->
                            case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Ta64, CeArA64))) of
                                true ->
                                    case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Tx64, CeArFx64))) of
                                        true ->
                                            case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Ta64, CeArFa64))) of
                                                true ->
                                                    case al_truthy(xa_air_ra_in_list_p(
                                                        maps:get(0, xa_air_ra_res_loc_map(CeArX64), nil),
                                                        al_nth(1, al_nth(1, xa_air_ra_res_scrub_plan(CeArX64)))
                                                    )) of
                                                        true ->
                                                            xa_air_ra_in_list_p(
                                                                maps:get(0, xa_air_ra_res_loc_map(CeArA64), nil),
                                                                al_nth(1, al_nth(1, xa_air_ra_res_scrub_plan(CeArA64)))
                                                            );
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    [
        case al_truthy(Pc1) of
            true ->
                case al_truthy(Pc2) of
                    true ->
                        case al_truthy(Pc3) of
                            true ->
                                case al_truthy(PcA64SimdFpOk) of
                                    true ->
                                        case al_truthy(PcErrTmp) of
                                            true ->
                                                case al_truthy(PcErrDup) of
                                                    true ->
                                                        case al_truthy(al_nth(0, BAirX64)) of
                                                            true ->
                                                                case al_truthy(al_nth(1, BAirX64)) of
                                                                    true ->
                                                                        case al_truthy(al_nth(0, BAirA64)) of
                                                                            true ->
                                                                                case al_truthy(al_nth(1, BAirA64)) of
                                                                                    true ->
                                                                                        case al_truthy(ArenaNestedOk) of
                                                                                            true ->
                                                                                                case al_truthy(ArenaHandlerOk) of
                                                                                                    true ->
                                                                                                        case al_truthy(ArenaEdgeOk) of
                                                                                                            true ->
                                                                                                                case al_truthy(CatchOk) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(RawSpOk) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(RpoOk) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(AllocaOk) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(TcOk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(RawRootOk) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(LivEqOk) of
                                                                                                                                                                    true ->
                                                                                                                                                                        case al_truthy(CspOk) of
                                                                                                                                                                            true ->
                                                                                                                                                                                case al_truthy(CcChainOk) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        case al_truthy(FastAeOk) of
                                                                                                                                                                                            true ->
                                                                                                                                                                                                case al_truthy(CeArOk) of
                                                                                                                                                                                                    true ->
                                                                                                                                                                                                        case al_truthy(xa_air_ra_spill_homes_test()) of
                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                case al_truthy(xa_air_ra_compact_crossing_test(Tx64)) of
                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                        case al_truthy(xa_air_ra_compact_crossing_test(Ta64)) of
                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                case al_null(al_nth(0, NegChk)) of
                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                        case al_truthy(al_nth(0, BStressX64)) of
                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                case al_truthy(al_nth(1, BStressX64)) of
                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                        case al_truthy(al_nth(0, BStressA64)) of true -> al_nth(1, BStressA64); false -> nil end;
                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                end;
                                                                                                                                                                                                            false -> nil
                                                                                                                                                                                                        end;
                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                end;
                                                                                                                                                                                            false -> nil
                                                                                                                                                                                        end;
                                                                                                                                                                                    false -> nil
                                                                                                                                                                                end;
                                                                                                                                                                            false -> nil
                                                                                                                                                                        end;
                                                                                                                                                                    false -> nil
                                                                                                                                                                end;
                                                                                                                                                            false -> nil
                                                                                                                                                        end;
                                                                                                                                                    false -> nil
                                                                                                                                                end;
                                                                                                                                            false -> nil
                                                                                                                                        end;
                                                                                                                                    false -> nil
                                                                                                                                end;
                                                                                                                            false -> nil
                                                                                                                        end;
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                            false -> nil
                                                                                                        end;
                                                                                                    false -> nil
                                                                                                end;
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        [parcopy, Pc1, Pc2, Pc3, PcA64SimdFpOk, PcErrTmp, PcErrDup],
        ['air-x64', al_nth(0, BAirX64), al_nth(1, BAirX64), al_nth(4, BAirX64)],
        ['air-a64', al_nth(0, BAirA64), al_nth(1, BAirA64), al_nth(4, BAirA64)],
        ['nested-arena', ArenaNestedOk],
        ['arena-handler', ArenaHandlerOk],
        ['arena-edge', ArenaEdgeOk],
        ['catch', CatchOk],
        ['raw-sp', RawSpOk],
        [rpo, RpoOk],
        [alloca, AllocaOk],
        ['tailcall-rpo', TcOk],
        ['raw-root', RawRootOk],
        ['liv-bm-eq', LivEqOk],
        ['cc-chain', CcChainOk],
        ['fast-ae', FastAeOk, FastAeChkX64, FastAeChkA64],
        ['catch-arena-snap', CeArOk],
        ['neg-caught', al_null(al_nth(0, NegChk))],
        ['stress-x64', BStressX64],
        ['stress-a64', BStressA64]
    ].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

