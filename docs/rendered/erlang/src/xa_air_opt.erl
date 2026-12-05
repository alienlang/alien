% [Alien pure view (erlang) | 591 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_fx_wrap/1, xa_air_opt_pow2_exp_loop/3, xa_air_opt_pow2_exp/1, xa_air_opt_pow2_val/2, xa_air_opt_u64_lt/2, xa_air_opt_list_has_eq_p/2, xa_air_opt_facts_add/2, xa_air_opt_facts_merge/2, xa_air_opt_attrs_del_loop/3, xa_air_opt_attrs_set/3, xa_air_opt_attrs_del/2, xa_air_opt_fmap_empty/0, xa_air_opt_fmap_get/2, xa_air_opt_fmap_put/3, xa_air_opt_fmap_put_once/3, xa_air_opt_fmap_add/3, xa_air_opt_fmap_add_list/3, xa_air_opt_facts_inter_loop/3, xa_air_opt_fmap_inter_loop/4, xa_air_opt_lca_walk/7, xa_air_opt_fmap_inter_delta/6, xa_air_opt_join_limit/0, xa_air_opt_fmap_inter/2, xa_air_opt_pmap_empty/0, xa_air_opt_pmap_get/2, xa_air_opt_pmap_has_p/2, xa_air_opt_pmap_put/3, xa_air_opt_pmap_add/3, xa_air_opt_pmap_inter_delta/6, xa_air_opt_pmap_inter_keys/4, xa_air_opt_pmap_inter/2, xa_air_opt_subst_resolve/3, xa_air_opt_subst_blkref/2, xa_air_opt_subst_op/2, xa_air_opt_subst_ops/3, xa_air_opt_subst_facts_need_p/2, xa_air_opt_subst_facts/3, xa_air_opt_subst_inst/2, xa_air_opt_subst_insts_loop/5, xa_air_opt_subst_term/2, xa_air_opt_apply_subst_blks/5, xa_air_opt_reg_params_vt/5, xa_air_opt_reg_dsts_vt/8, xa_air_opt_rebuild_blks_loop/8, xa_air_opt_rebuild_fn/2, xa_air_opt_rebuild_vt_loop/6, xa_air_opt_rebuild_fn_bi/3, xa_air_opt_int_in_list_p/2, xa_air_opt_ints_to_map/2, xa_air_opt_blk_succs_args/5, xa_air_opt_blk_succs_insts/7, xa_air_opt_has_handler_p/3, xa_air_opt_blk_succs_2/4, xa_air_opt_blk_succs_opt/3, xa_air_opt_blk_succs_gen/3, xa_air_opt_blk_succs/2, xa_air_opt_build_rpo_num/3, xa_air_opt_rpo_rank/2, xa_air_opt_rn_get/2, xa_air_opt_rn_has/2, xa_air_opt_rn_count/1, xa_air_opt_rn_map/2, xa_air_opt_succs_at/5, xa_air_opt_dense_cap/0, xa_air_opt_blks_rpo_opt/3, xa_air_opt_blks_rpo/2, xa_air_opt_fn_rpo/1, xa_air_opt_blks_cfg_rpo/2, xa_air_opt_pri_loop/5, xa_air_opt_blks_pri/2, xa_air_opt_fn_cfg_rpo/1, xa_air_opt_remap_rpo/3, xa_air_opt_idm_table/4, xa_air_opt_idm_init/1, xa_air_opt_prune_renum_loop/8, xa_air_opt_prune_unreachable_with_rpo/3, xa_air_opt_prune_unreachable_core/2, xa_air_opt_prune_unreachable/1, xa_air_opt_inst_eff_with_info/2, xa_air_opt_inst_eff_mask/1, xa_air_opt_protected_op_p/1, xa_air_opt_dce_pure_fast_p/1, xa_air_opt_dce_droppable_p/2, xa_air_opt_all_dsts_unused_p/2, xa_air_opt_count_uses_ops/2, xa_air_opt_inc_vars_uses/2, xa_air_opt_dec_vars_uses/2, xa_air_opt_count_uses_insts/4, xa_air_opt_count_uses_blks/4, xa_air_opt_dec_uses_ops/2, xa_air_opt_dce_filter_rev/5, xa_air_opt_dce_copy_suffix/4, xa_air_opt_dce_rev_rpo_blks/5, xa_air_opt_dce_rev_idx_blks/5, xa_air_opt_dce_loop_st/3, xa_air_opt_dce_loop/2, xa_air_opt_h_kind_to_fact/1, xa_air_opt_h_fact_tag/1, xa_air_opt_h_facts_known_tag/1, xa_air_opt_h_facts_known_kind/1, xa_air_opt_h_kind_norm/1, xa_air_opt_h_vec_subkind_p/1, xa_air_opt_h_kind_tag/1, xa_air_opt_h_known_kind_p/1, xa_air_opt_h_kind_satisfy_p/2, xa_air_opt_h_fact_satisfy_p/2, xa_air_opt_h_facts_satisfy_p/2, xa_air_opt_h_kind_disjoint_p/2, xa_air_opt_h_fact_disjoint_p/2, xa_air_opt_h_facts_disjoint_p/2, xa_air_opt_h_facts_is_nil_p/1, xa_air_opt_h_facts_non_nil_p/1, xa_air_opt_h_op_facts/2, xa_air_opt_h_seed_params/2, xa_air_opt_h_all_done_p/2, xa_air_opt_h_inter_preds_fm/3, xa_air_opt_h_inter_preds_chk/3, xa_air_opt_h_edge_param_facts/4, xa_air_opt_h_inter_param_maps/4, xa_air_opt_h_collect_in_param_facts/5, xa_air_opt_h_apply_edge_pfacts/3, xa_air_opt_h_add_carcdr_parents/4, xa_air_opt_h_branch_edge_fact/5, xa_air_opt_h_type_facts/2, xa_air_opt_h_eq_edge_facts/4, xa_air_opt_h_note_cond_src/4, xa_air_opt_h_rt_proven_fact/1, xa_air_opt_h_def_proven_fact/2, xa_air_opt_h_chk_key/2, xa_air_opt_h_b1_fold_inst/4, xa_air_opt_h_op_int_const/2, xa_air_opt_h_op_small_const_p/2, xa_air_opt_h_op_shr1_p/2, xa_air_opt_h_inter_sb_loop/4, xa_air_opt_h_inter_sb/2, xa_air_opt_h_inter_preds_meta/3, xa_air_opt_h_fix2_op_p/1, xa_air_opt_h_enrich_consumer/4, xa_air_opt_h_filter_ir_facts/2, xa_air_opt_h_attach_param_facts/4, xa_air_opt_h_has_backedge_p/3, xa_air_opt_h_find_lh_bparams/6, xa_air_opt_h_lh_scan_insts/8, xa_air_opt_h_lh_scan_rpo/10, xa_air_opt_h_filter_pm_loop/3, xa_air_opt_h_lh_update_all/7, xa_air_opt_h_lh_fixpoint/9, xa_air_opt_h_has_handler_in_edge_p/1, xa_air_opt_h_edge_live_p/3, xa_air_opt_h_live_preds/4, xa_air_opt_h_live_in_edges/4, xa_air_opt_h_decided_succ/2, xa_air_opt_h_merge_blks/5, xa_air_opt_h_cfg_loop/8, xa_air_opt_h_any_backedge_p/3, xa_air_opt_h_facts_with_rpo/2, xa_air_opt_h_facts_core/2, xa_air_opt_h_facts/1, xa_air_opt_h_resolve_cval/2, xa_air_opt_h_eval_eq/3, xa_air_opt_h_eval_fx_bin/3, xa_air_opt_h_eval_fx_cmp/3, xa_air_opt_h_eval_gen_arith/3, xa_air_opt_h_cfold_vec_read/3, xa_air_opt_h_cfold_insts/7, xa_air_opt_facts_del_unique/1, xa_air_opt_cfold_term/2, xa_air_opt_h_cfold_rpo_loop/5, xa_air_opt_h_cfold_with_rpo/4, xa_air_opt_h_cfold_core/2, xa_air_opt_h_cfold/1, xa_air_opt_dce_rpo_loop_u/5, xa_air_opt_dce_rpo_loop/4, xa_air_opt_dce_with_rpo/3, xa_air_opt_dce_core/2, xa_air_opt_dce_fn/1, xa_air_opt_h_dce/1, xa_air_opt_h_inline_fn_forbidden_attr_p/1, xa_air_opt_h_inline_dsts_unique_p/2, xa_air_opt_h_inline_params_ok_p/2, xa_air_opt_h_inline_data_ok_p/2, xa_air_opt_h_inline_inst_ok_p/4, xa_air_opt_h_inline_insts_ok_p/6, xa_air_opt_h_inline_term_ok_p/4, xa_air_opt_h_inline_term_refs_valid_p/2, xa_air_opt_h_inline_entry_has_pred_p/4, xa_air_opt_h_inline_dfs_acyclic/4, xa_air_opt_h_inline_acyclic_all_p/5, xa_air_opt_h_inline_acyclic_p/2, xa_air_opt_h_inline_multi_blks_ok_p/10, xa_air_opt_h_inline_callee_ok_p/2, xa_air_opt_h_inline_build_data_kinds/2, xa_air_opt_h_inline_build_cands/3, xa_air_opt_h_inline_args_match_p/3, xa_air_opt_h_inline_dsts_match_p/2, xa_air_opt_h_inline_subst_op/2, xa_air_opt_h_inline_subst_ops/3, xa_air_opt_h_inline_rename_fact/2, xa_air_opt_h_inline_rename_facts/3, xa_air_opt_h_inline_bind_params/9, xa_air_opt_h_inline_rename_dsts/8, xa_air_opt_h_inline_clone_insts/9, xa_air_opt_h_inline_bind_rets/6, xa_air_opt_h_inline_count_insts_blks/4, xa_air_opt_h_inline_seed_bnames/4, xa_air_opt_h_inline_alloc_bnames/6, xa_air_opt_h_inline_rename_bparams/6, xa_air_opt_h_inline_rewrite_blk_ref/3, xa_air_opt_h_inline_rewrite_term_op/3, xa_air_opt_h_inline_rewrite_term_ops/4, xa_air_opt_h_inline_clone_term/5, xa_air_opt_h_inline_clone_blks_rpo/11, xa_air_opt_h_inline_insts/23, xa_air_opt_h_inline_rpo_loop/16, xa_air_opt_vec_to_rev_list/4, xa_air_opt_h_inline_append_extra/4, xa_air_opt_h_inline_fn/2, xa_air_opt_h_inline_fns_loop/5, xa_air_opt_h_tc_devirt_ok_p/1, xa_air_opt_h_tc_devirt_blk/6, xa_air_opt_h_tc_devirt_fn_loop/10, xa_air_opt_h_tc_devirt_fn/2, xa_air_opt_h_tc_devirt_fns_loop/5, xa_air_opt_h_inline_local_fns/2, xa_air_opt_h_known_clo_origin/2, xa_air_opt_h_known_clo_call/3, xa_air_opt_h_known_clo_attrs_p/1, xa_air_opt_h_known_clo_inst/3, xa_air_opt_h_known_clo_term/3, xa_air_opt_h_known_clo_insts/7, xa_air_opt_h_scalar_tail_target/2, xa_air_opt_h_scalar_tail_term/2, xa_air_opt_h_known_clo_blks/6, xa_air_opt_h_known_clo_dead_p/3, xa_air_opt_h_known_clo_live_insts/6, xa_air_opt_h_known_clo_live_blks/6, xa_air_opt_h_known_clo_fn/2, xa_air_opt_h_known_clo_targets/2, xa_air_opt_h_known_clo_fns/3, xa_air_opt_h_known_clo_local/1, xa_air_opt_h_inline_m4b_fns/2, xa_air_opt_h_inline_mod/1, xa_air_opt_h_build_pt_map/4, xa_air_opt_h_passthru_core/1, xa_air_opt_h_pre_blkidx/4, xa_air_opt_h_fn_with_literals/2, xa_air_opt_h_fn/1, xa_air_opt_h_refold/2, xa_air_opt_h_refold_loop/5, xa_air_opt_h_term_folded_p/4, xa_air_opt_h_fns_loop/3, xa_air_opt_h_mod_opts/2, xa_air_opt_h_mod/1, xa_air_opt_l_op_tag0_p/2, xa_air_opt_u64_pow2_exp_loop/3, xa_air_opt_u64_pow2_exp/1, xa_air_opt_ceil_log2_pair/3, xa_air_opt_u64_wrap/1, xa_air_opt_i64_wrap/1, xa_air_opt_fresh_var/3, xa_air_opt_val_kind/2, xa_air_opt_match_eq7_var/2, xa_air_opt_l_op_const_i64/2, xa_air_opt_l_eval_bin/3, xa_air_opt_l_eval_cmp/3, xa_air_opt_l_same_cmp_truth/1, xa_air_opt_l_b1_fold_inst/4, xa_air_opt_l_val_has_fix_p/3, xa_air_opt_l_bin_op_p/1, xa_air_opt_l_cmp_op_p/1, xa_air_opt_l_cmp_result_p/2, xa_air_opt_l_unmask_shift_count/3, xa_air_opt_remove_nearby_block/4, xa_air_opt_loop_layout_body/4, xa_air_opt_loop_layout/5, xa_air_opt_l_fact_fit61_p/1, xa_air_opt_l_facts_fit61_p/1, xa_air_opt_l_op_fit61_p/3, xa_air_opt_l_sr_kills_mem_p/1, xa_air_opt_l_match_tag_valbits/2, xa_air_opt_l_match_add_imm/6, xa_air_opt_l_match_f64_load/4, xa_air_opt_l_update_fstore/3, xa_air_opt_l_copy_to_op/9, xa_air_opt_l_emit_udivrem_sr/10, xa_air_opt_sdiv_magic_loop/4, xa_air_opt_sdiv_magic/1, xa_air_opt_trunc_sdiv/2, xa_air_opt_trunc_srem/2, xa_air_opt_l_emit_sdivrem_sr/10, xa_air_opt_l_match_zext_b1/6, xa_air_opt_l_sr_acc/6, xa_air_opt_l_sr_term/3, xa_air_opt_l_sr_rpo_loop/14, xa_air_opt_l_sr_with_rpo_opt/4, xa_air_opt_l_sr_with_rpo/3, xa_air_opt_l_sr_core/3, xa_air_opt_l_sr/1, xa_air_opt_l_const_alloc_size/1, xa_air_opt_l_coalesce_barrier_p/1, xa_air_opt_l_strip_batch_attrs/1, xa_air_opt_l_clear_batch_inst/1, xa_air_opt_l_mark_batch_insts/5, xa_air_opt_l_flush_batch/4, xa_air_opt_l_flush_members/2, xa_air_opt_l_scan_coalesce/7, xa_air_opt_l_coalesce_blk/1, xa_air_opt_l_coalesce_blks/5, xa_air_opt_l_coalesce/1, xa_air_opt_l_passthru_target/1, xa_air_opt_l_cbr_candidate/1, xa_air_opt_l_cbr_single_uses_p/2, xa_air_opt_l_build_pt_cbr_maps/6, xa_air_opt_l_pt_cbr_scan/7, xa_air_opt_l_cbr_want_names/3, xa_air_opt_l_cbr_single_slots_p/3, xa_air_opt_l_cbr_collect/4, xa_air_opt_l_pt_cbr_maps/2, xa_air_opt_l_scan_pred_selects/6, xa_air_opt_l_resolve_blkref/4, xa_air_opt_l_thread_op/2, xa_air_opt_l_thread_ops/4, xa_air_opt_l_thread_br_arm/5, xa_air_opt_l_thread_cbr_term/4, xa_air_opt_l_thread_term/4, xa_air_opt_l_thread_insts/6, xa_air_opt_l_thread_blks_opt/8, xa_air_opt_l_thread_blks/7, xa_air_opt_l_jump_thread_core_opt/2, xa_air_opt_l_jump_thread_core/1, xa_air_opt_l_jump_thread/1, xa_air_opt_l_cfg_dce/1, xa_air_opt_gvn_nonbarrier_fast_p/1, xa_air_opt_gvn_barrier_p/2, xa_air_opt_gvn_special_attrs_p/1, xa_air_opt_gvn_special_key_p/1, xa_air_opt_tags_has_p/2, xa_air_opt_h_fix2_cmp_p/1, xa_air_opt_h_both_fix_attrs_loop/2, xa_air_opt_h_both_fix_attrs_p/1, xa_air_opt_gvn_neg_key/1, xa_air_opt_gvn_op_p/2, xa_air_opt_gvn_fxcmp_key/3, xa_air_opt_gvn_test_key/3, xa_air_opt_gvn_key/5, xa_air_opt_gvn_cands_insts/5, xa_air_opt_gvn_cands_blks_p/5, xa_air_opt_gvn_abnormal_args/3, xa_air_opt_gvn_body_preds/5, xa_air_opt_gvn_preds/4, xa_air_opt_gvn_def/2, xa_air_opt_gvn_prefix/4, xa_air_opt_gvn_in_edge/2, xa_air_opt_gvn_in_rest/4, xa_air_opt_gvn_in/3, xa_air_opt_gvn_branch/3, xa_air_opt_gvn_term/3, xa_air_opt_gvn_no_succ_p/1, xa_air_opt_gvn_no_blkref_p/1, xa_air_opt_gvn_rpo/10, xa_air_opt_gvn_preds_opt/5, xa_air_opt_gvn_opt_aux/7, xa_air_opt_gvn_opt/7, xa_air_opt_jt_pure_insts_p/3, xa_air_opt_jt_cand/2, xa_air_opt_jt_find_cands/7, xa_air_opt_jt_low3/1, xa_air_opt_jt_imm_info/2, xa_air_opt_jt_facts_info/1, xa_air_opt_jt_def_info/1, xa_air_opt_jt_param_info/2, xa_air_opt_jt_inst_info/4, xa_air_opt_jt_scan_blk/3, xa_air_opt_jt_scan_blks/3, xa_air_opt_jt_const_scan/4, xa_air_opt_jt_info/4, xa_air_opt_jt_val_facts_info/2, xa_air_opt_jt_b1/1, xa_air_opt_jt_eq_info/5, xa_air_opt_jt_and_info/2, xa_air_opt_jt_is_info/2, xa_air_opt_jt_eval_op/6, xa_air_opt_jt_opnd_ty/2, xa_air_opt_jt_aget/2, xa_air_opt_jt_args_bound_p/2, xa_air_opt_jt_subst_args/2, xa_air_opt_jt_subst_args_loop/3, xa_air_opt_jt_key_truth/3, xa_air_opt_jt_eval_insts/10, xa_air_opt_jt_cond_truth/7, xa_air_opt_jt_edge_ref/2, xa_air_opt_jt_edge_ref_loop/4, xa_air_opt_jt_bind_params/3, xa_air_opt_jt_decide_edge/9, xa_air_opt_jt_decide_preds/10, xa_air_opt_jt_decide_cands/9, xa_air_opt_jt_blk_defs/5, xa_air_opt_jt_dsts_put/3, xa_air_opt_jt_params_put/3, xa_air_opt_jt_defs_map/3, xa_air_opt_jt_use_name/4, xa_air_opt_jt_use_args/4, xa_air_opt_jt_use_ops/4, xa_air_opt_jt_use_insts/6, xa_air_opt_jt_use_blk/4, xa_air_opt_jt_use_blocks/5, xa_air_opt_jt_use_rpo/5, xa_air_opt_jt_min_rpo/3, xa_air_opt_jt_need_dom_p/2, xa_air_opt_jt_subst_sargs/5, xa_air_opt_jt_isect/5, xa_air_opt_jt_idom_preds/5, xa_air_opt_jt_idom_pass/6, xa_air_opt_jt_idom/5, xa_air_opt_jt_dom_p/4, xa_air_opt_jt_all_dom_p/4, xa_air_opt_jt_dom_ok_p/5, xa_air_opt_jt_inst_defs_map/3, xa_air_opt_jt_rename_params/6, xa_air_opt_jt_sig_args/3, xa_air_opt_jt_lift_ok_p/11, xa_air_opt_jt_valid_loop/12, xa_air_opt_jt_subst_insts_vec/5, xa_air_opt_jt_lift_tgts_map/3, xa_air_opt_jt_rewrite_args/3, xa_air_opt_jt_rep_get/2, xa_air_opt_jt_group/2, xa_air_opt_jt_apply/7, xa_air_opt_jt/5, xa_air_opt_h_pre_op_p/1, xa_air_opt_h_pre_classify/14, xa_air_opt_h_pre_preds_ok_p/3, xa_air_opt_h_pre_mark/2, xa_air_opt_h_pre_drop0/4, xa_air_opt_h_pre_hit_reps/3, xa_air_opt_h_pre_scan/12, xa_air_opt_h_pre_apply/7, xa_air_opt_h_pre_after_jt/4, xa_air_opt_gvn_jt/7, xa_air_opt_gvn/5, xa_air_opt_l_sc_add_edges_ops/5, xa_air_opt_l_sc_scan_body_insts/7, xa_air_opt_l_sc_scan_rpo/8, xa_air_opt_l_sc_fact_compat_p/2, xa_air_opt_l_sc_facts_compat_p/2, xa_air_opt_l_sc_droppable_fact_p/1, xa_air_opt_l_sc_protected_fact_p/1, xa_air_opt_l_sc_bparam_set/2, xa_air_opt_l_sc_check_param/4, xa_air_opt_l_sc_params_loop/12, xa_air_opt_l_sc_find_elim/10, xa_air_opt_l_sc_filter_mask/3, xa_air_opt_l_sc_strip_blkref/2, xa_air_opt_l_sc_strip_op/2, xa_air_opt_l_sc_strip_ops/4, xa_air_opt_l_sc_strip_term/2, xa_air_opt_l_sc_apply_rpo/6, xa_air_opt_l_sc_blk_at/3, xa_air_opt_l_sc_merge_attrs_ok_p/2, xa_air_opt_l_sc_starts_pinned_p/1, xa_air_opt_l_sc_jump_target_id/2, xa_air_opt_l_sc_merge_chain/13, xa_air_opt_l_sc_merge_rpo/9, xa_air_opt_l_sc_compact_loop/11, xa_air_opt_l_simp_cfg_core/7, xa_air_opt_l_fd_br/3, xa_air_opt_l_fd_jump/2, xa_air_opt_l_fd_has_cand_p/4, xa_air_opt_l_fd_use_ops_wl/4, xa_air_opt_l_fd_use_ops/3, xa_air_opt_l_fd_scan_eq/4, xa_air_opt_l_fd_add_want/4, xa_air_opt_l_fd_incnt_ops/3, xa_air_opt_l_fd_analyze1/6, xa_air_opt_l_fd_collect_want/8, xa_air_opt_l_fd_count_want_insts/5, xa_air_opt_l_fd_count_want/5, xa_air_opt_l_fd_blk_uses/2, xa_air_opt_l_fd_split_j1/9, xa_air_opt_l_fd_subst_map/3, xa_air_opt_l_fd_append_vec/5, xa_air_opt_l_fd_append_list/3, xa_air_opt_l_fd_subst_ops/3, xa_air_opt_l_fd_same_cond_p/3, xa_air_opt_l_fd_plain_blk_p/1, xa_air_opt_l_fd_get_blk/3, xa_air_opt_l_fd_all_vars_p/1, xa_air_opt_l_fd_param_fusable_p/1, xa_air_opt_l_fd_params_fusable_p/1, xa_air_opt_l_fd_kills_carried_p/1, xa_air_opt_l_fd_kills_carried_insts_p/3, xa_air_opt_l_fd_arms_kill_p/2, xa_air_opt_l_fd_fuse_from/12, xa_air_opt_l_fd_loop/10, xa_air_opt_l_fd_rebuild/5, xa_air_opt_l_fuse_diamonds_core/4, xa_air_opt_l_kgf_def/3, xa_air_opt_l_kgf_op/1, xa_air_opt_l_kgf_var_imm/1, xa_air_opt_l_kgf_hdr_base/1, xa_air_opt_l_kgf_memq/2, xa_air_opt_l_kgf_contra_p/3, xa_air_opt_l_kgf_cond/3, xa_air_opt_l_kgf_scan/5, xa_air_opt_l_kgf_rebuild/5, xa_air_opt_l_kgf_pairs_map/2, xa_air_opt_l_kind_guard_fold/1, xa_air_opt_l_fn/1, xa_air_opt_l_fns_loop/2, xa_air_opt_l_mod/1, xa_air_opt_st_find_fn/2, xa_air_opt_st_find_fn_loop/2, xa_air_opt_st_count_op_insts/5, xa_air_opt_st_count_op/2, xa_air_opt_st_count_op_blks/5, xa_air_opt_st_find_inst_op_loop/4, xa_air_opt_st_find_inst/2, xa_air_opt_st_find_inst_blks/4, xa_air_opt_st_count_attr_insts/7, xa_air_opt_st_count_attr/4, xa_air_opt_st_count_attr_blks/7, xa_air_opt_st_has_const_i_p/2, xa_air_opt_st_has_const_blks/4, xa_air_opt_st_has_const_insts/4, xa_air_opt_st_all_heq_true_p/3, xa_air_opt_st_jump_target/2, xa_air_opt_st_jt_bigint_p/0, xa_air_opt_st_jt_fix_word_p/0, xa_air_opt_st_jt_narrow_p/0, xa_air_opt_st_wide_blks/3, xa_air_opt_st_jt_dom/6, xa_air_opt_st_jt_wide_join_p/0, xa_air_opt_st_jt_merge_use_p/0, xa_air_opt_st_refold_e2e_p/0, xa_air_opt_st_src_folds_p/3, xa_air_opt_st_cascade_lets/3, xa_air_opt_st_repeat_str/3, xa_air_opt_st_cascade_src/1, xa_air_opt_st_refold_cascade_p/0, xa_air_opt_st_facts_dead_edge_p/0, xa_air_opt_st_refold_repeat_p/0, xa_air_opt_st_jt_entry_other_p/0, xa_air_opt_st_check/2, xa_air_opt_st_chain_blks/3, xa_air_opt_st_long_chain_p/0, xa_air_opt_st_call_specialization_p/0, xa_air_opt_st_dce_vector_p/0, xa_air_opt_st_shortcuts_p/1, xa_air_opt_st_op_shortcuts_p/0, xa_air_opt_st_gvn_precomputed_complement_p/0, xa_air_opt_st_fd_chain_p/0, xa_air_opt_selftest/0, xa_air_opt_st_w8_opt_p/0, xa_air_opt_st_w8_fd_gates_p/0, xa_air_opt_st_w8_fd_joins_kept_p/2, xa_air_opt_st_collect_fails/2]).
-export_type([xa_air_opt_int_list/0, xa_air_opt_str_list/0, xa_air_opt_use_map/0, xa_air_opt_str_set/0, xa_air_opt_int_set/0, xa_air_opt_str_map/0]).

%% List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
-type xa_air_opt_int_list() :: list(integer()).

%% List of SSA variable names used across DCE and fact-propagation passes.
-type xa_air_opt_str_list() :: list(string()).

%% SSA variable live use-count map (`vname -> refcount`) for backward DCE.
-type xa_air_opt_use_map() :: #{string() => integer()}.

%% String/SSA-name membership set used by persistent-LCA join intersections.
-type xa_air_opt_str_set() :: #{string() => boolean()}.

%% Basic-block ID membership set used by RPO and CFG reachability traversals.
-type xa_air_opt_int_set() :: #{integer() => boolean()}.

%% String-to-string lookup map alias for optimizer metadata passes.
-type xa_air_opt_str_map() :: #{string() => string()}.

%% Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
%% Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
% -spec xa_air_opt_fx_wrap(any()) -> integer().
xa_air_opt_fx_wrap(N) ->
    case al_truthy(xa_air_l_fixnum_fits(N)) of
        true -> N;
        false ->
            M = 2305843009213693952,
            R = al_mod(N, M),
            case (R >= 1152921504606846976) of
                true -> (R - M);
                false -> R
            end
    end.

%% Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
% -spec xa_air_opt_pow2_exp_loop(any(), any(), integer()) -> integer().
xa_air_opt_pow2_exp_loop(N, P, K) ->
    case (K > 60) of
        true -> -1;
        false -> case (N == P) of
            true -> K;
            false -> case (N < P) of
                true -> -1;
                false -> xa_air_opt_pow2_exp_loop(N, (P * 2), al_wrap((K + 1)))
            end
        end
    end.

%% Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
%% Used by AIR-L strength reduction to lower constant l.mul into l.shl.
% -spec xa_air_opt_pow2_exp(any()) -> integer().
xa_air_opt_pow2_exp(N) ->
    case ((not is_number(N)) orelse (N < 2)) of
        true -> -1;
        false -> xa_air_opt_pow2_exp_loop(N, 2, 1)
    end.

%% Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
% -spec xa_air_opt_pow2_val(integer(), any()) -> any().
xa_air_opt_pow2_val(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_opt_pow2_val(al_wrap((K - 1)), (Acc * 2))
    end.

%% Unsigned 64-bit less-than comparison on signed two's-complement integers.
%% Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
% -spec xa_air_opt_u64_lt(any(), any()) -> boolean().
xa_air_opt_u64_lt(A, B) ->
    case ((A >= 0) andalso (B < 0)) of
        true -> true;
        false -> case ((A < 0) andalso (B >= 0)) of
            true -> nil;
            false -> (A < B)
        end
    end.

%% Structural (equal) membership check over a list for fact deduplication and CFG queries.
% -spec xa_air_opt_list_has_eq_p(list(), any()) -> boolean().
xa_air_opt_list_has_eq_p(Xs, Item) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Item) of
            true -> true;
            false -> xa_air_opt_list_has_eq_p(al_cdr(Xs), Item)
        end
    end.

%% Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
% -spec xa_air_opt_facts_add(list(), any()) -> list().
xa_air_opt_facts_add(Facts, F) ->
    case (F =:= nil orelse F =:= []) of
        true -> Facts;
        false -> case al_truthy(xa_air_opt_list_has_eq_p(Facts, F)) of
            true -> Facts;
            false -> al_cons(F, Facts)
        end
    end.

%% Unions two fact lists into a single deduplicated fact list.
% -spec xa_air_opt_facts_merge(list(), list()) -> list().
xa_air_opt_facts_merge(Base, Extra) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> Base;
        false -> xa_air_opt_facts_merge(xa_air_opt_facts_add(Base, al_car(Extra)), al_cdr(Extra))
    end.

%% Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
% -spec xa_air_opt_attrs_del_loop(list(), string(), list()) -> list().
xa_air_opt_attrs_del_loop(Attrs, Key, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Attrs),
            case al_truthy(case (is_list(It) andalso It =/= []) of
                true ->
                    case (al_str(al_car(It)) =:= Key) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_len(Key) > 0) of
                                true ->
                                    case al_truthy(begin
                                        C = al_at(Key, 0),
                                        ((C =:= 40) orelse (C =:= 39))
                                    end) of
                                        true ->
                                            (al_str(It) =:= Key);
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                false -> (al_str(It) =:= Key)
            end) of
                true -> xa_air_opt_attrs_del_loop(al_cdr(Attrs), Key, Acc);
                false -> xa_air_opt_attrs_del_loop(al_cdr(Attrs), Key, al_cons(It, Acc))
            end
    end.

%% Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
% -spec xa_air_opt_attrs_set(list(), string(), any()) -> list().
xa_air_opt_attrs_set(Attrs, Key, Val) ->
    al_cons([Key, Val], xa_air_opt_attrs_del_loop(Attrs, Key, nil)).

%% Deletes all entries matching a key from an instruction or block attribute list.
% -spec xa_air_opt_attrs_del(list(), string()) -> list().
xa_air_opt_attrs_del(Attrs, Key) ->
    xa_air_opt_attrs_del_loop(Attrs, Key, nil).

%% Persistent-LCA fact-map: (vec hamt log depth)
%% log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
%% Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
% -spec xa_air_opt_fmap_empty() -> list().
xa_air_opt_fmap_empty() ->
    al_vec([#{}, nil, 0]).

%% Looks up the proven fact list recorded for an SSA value name in a fact-map.
% -spec xa_air_opt_fmap_get(list(), string()) -> list().
xa_air_opt_fmap_get(Fm, Vn) ->
    maps:get(Vn, al_at(Fm, 0), nil).

%% Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
% -spec xa_air_opt_fmap_put(list(), string(), list()) -> list().
xa_air_opt_fmap_put(Fm, Vn, Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> Fm;
        false ->
            M = al_at(Fm, 0),
            Nm = al_put(M, Vn, Flist),
            Nlog = al_vec([Vn, Nm, al_at(Fm, 1)]),
            al_vec([Nm, Nlog, al_wrap((al_at(Fm, 2) + 1))])
    end.

%% Records a non-empty fact list for an SSA value only if no entry already exists.
% -spec xa_air_opt_fmap_put_once(list(), string(), list()) -> list().
xa_air_opt_fmap_put_once(Fm, Vn, Flist) ->
    case ((Flist =:= nil orelse Flist =:= []) orelse maps:is_key(Vn, al_at(Fm, 0))) of
        true -> Fm;
        false -> xa_air_opt_fmap_put(Fm, Vn, Flist)
    end.

%% Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
% -spec xa_air_opt_fmap_add(list(), any(), any()) -> list().
xa_air_opt_fmap_add(Fm, Vn, F) ->
    case ((Vn =:= nil orelse Vn =:= []) orelse (F =:= nil orelse F =:= [])) of
        true -> Fm;
        false ->
            Cur = xa_air_opt_fmap_get(Fm, Vn),
            Nfl = xa_air_opt_facts_add(Cur, F),
            case (Nfl =:= Cur) of
                true -> Fm;
                false -> xa_air_opt_fmap_put(Fm, Vn, Nfl)
            end
    end.

%% Merges every fact from a list into an SSA value's entry in a fact-map.
% -spec xa_air_opt_fmap_add_list(list(), any(), list()) -> list().
xa_air_opt_fmap_add_list(Fm, Vn, Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> Fm;
        false -> xa_air_opt_fmap_add_list(xa_air_opt_fmap_add(Fm, Vn, al_car(Flist)), Vn, al_cdr(Flist))
    end.

%% Computes the set intersection of two fact lists for conservative CFG join-point merging.
% -spec xa_air_opt_facts_inter_loop(list(), list(), list()) -> list().
xa_air_opt_facts_inter_loop(Fl1, Fl2, Acc) ->
    case (Fl1 =:= nil orelse Fl1 =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fl1),
            case al_truthy(xa_air_opt_list_has_eq_p(Fl2, F)) of
                true -> xa_air_opt_facts_inter_loop(al_cdr(Fl1), Fl2, al_cons(F, Acc));
                false -> xa_air_opt_facts_inter_loop(al_cdr(Fl1), Fl2, Acc)
            end
    end.

%% Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
% -spec xa_air_opt_fmap_inter_loop(xa_air_opt_str_list(), map(), map(), list()) -> list().
xa_air_opt_fmap_inter_loop(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            Vn = al_car(Keys),
            Fl1 = maps:get(Vn, M1, nil),
            Fl2 = maps:get(Vn, M2, nil),
            case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                true -> xa_air_opt_fmap_inter_loop(al_cdr(Keys), M1, M2, Acc);
                false ->
                    Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                    xa_air_opt_fmap_inter_loop(
                        al_cdr(Keys),
                        M1,
                        M2,
                        case (Common =:= nil orelse Common =:= []) of
                            true -> Acc;
                            false -> xa_air_opt_fmap_put(Acc, Vn, Common)
                        end
                    )
            end
    end.

%% Walk two persistent update logs down to their lowest common ancestor (bounded step cap).
% -spec xa_air_opt_lca_walk(any(), integer(), any(), integer(), xa_air_opt_str_list(), xa_air_opt_str_set(), integer()) -> list().
xa_air_opt_lca_walk(L1, D1, L2, D2, K1s, K2m, Steps) ->
    case (L1 =:= L2) of
        true -> [true, L1, D1, K1s, K2m];
        false -> case (Steps >= 512) of
            true -> [nil, nil, 0, nil, nil];
            false -> case (D1 > D2) of
                true -> xa_air_opt_lca_walk(
                    al_at(L1, 2),
                    al_wrap((D1 - 1)),
                    L2,
                    D2,
                    al_cons(al_at(L1, 0), K1s),
                    K2m,
                    al_wrap((Steps + 1))
                );
                false -> case (D2 > D1) of
                    true -> xa_air_opt_lca_walk(
                        L1,
                        D1,
                        al_at(L2, 2),
                        al_wrap((D2 - 1)),
                        K1s,
                        al_put(K2m, al_at(L2, 0), true),
                        al_wrap((Steps + 1))
                    );
                    false -> xa_air_opt_lca_walk(
                        al_at(L1, 2),
                        al_wrap((D1 - 1)),
                        al_at(L2, 2),
                        al_wrap((D2 - 1)),
                        al_cons(al_at(L1, 0), K1s),
                        al_put(K2m, al_at(L2, 0), true),
                        al_wrap((Steps + 1))
                    )
                end
            end
        end
    end.

%% Intersects only the delta keys modified since the LCA of two persistent fact-maps.
% -spec xa_air_opt_fmap_inter_delta(xa_air_opt_str_list(), xa_air_opt_str_set(), xa_air_opt_str_set(), map(), map(), list()) -> list().
xa_air_opt_fmap_inter_delta(K1s, K2m, Seen, M1, M2, Acc) ->
    case (K1s =:= nil orelse K1s =:= []) of
        true -> Acc;
        false ->
            Vn = al_car(K1s),
            case ((not maps:is_key(Vn, K2m)) orelse maps:is_key(Vn, Seen)) of
                true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2m, Seen, M1, M2, Acc);
                false ->
                    Nseen = al_put(Seen, Vn, true),
                    Fl1 = maps:get(Vn, M1, nil),
                    Fl2 = maps:get(Vn, M2, nil),
                    case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                        true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2m, Nseen, M1, M2, Acc);
                        false ->
                            Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                            Cur = xa_air_opt_fmap_get(Acc, Vn),
                            case ((Common =:= nil orelse Common =:= []) orelse (Common =:= Cur)) of
                                true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2m, Nseen, M1, M2, Acc);
                                false -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2m, Nseen, M1, M2, xa_air_opt_fmap_put(Acc, Vn, Common))
                            end
                    end
            end
    end.

%% Fallback cap only when two maps share no common ancestor within 512 log steps.
% -spec xa_air_opt_join_limit() -> integer().
xa_air_opt_join_limit() ->
    1536.

%% Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
% -spec xa_air_opt_fmap_inter(list(), list()) -> list().
xa_air_opt_fmap_inter(Fm1, Fm2) ->
    case (Fm1 =:= Fm2) of
        true -> Fm1;
        false ->
            D1 = al_at(Fm1, 2),
            D2 = al_at(Fm2, 2),
            case ((D1 =:= 0) orelse (D2 =:= 0)) of
                true -> xa_air_opt_fmap_empty();
                false ->
                    M1 = al_at(Fm1, 0),
                    M2 = al_at(Fm2, 0),
                    case (M1 =:= M2) of
                        true -> Fm1;
                        false ->
                            Lca = xa_air_opt_lca_walk(al_at(Fm1, 1), D1, al_at(Fm2, 1), D2, nil, #{}, 0),
                            case al_truthy(al_nth(0, Lca)) of
                                true ->
                                    Blog = al_nth(1, Lca),
                                    Bd = al_nth(2, Lca),
                                    K1s = al_nth(3, Lca),
                                    K2m = al_nth(4, Lca),
                                    Base = case (Blog =:= nil orelse Blog =:= []) of
                                        true -> xa_air_opt_fmap_empty();
                                        false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                    end,
                                    case ((K1s =:= nil orelse K1s =:= []) orelse (al_len(K2m) =:= 0)) of
                                        true -> Base;
                                        false -> xa_air_opt_fmap_inter_delta(K1s, K2m, #{}, M1, M2, Base)
                                    end;
                                false ->
                                    N1 = al_len(M1),
                                    N2 = al_len(M2),
                                    case ((N1 > xa_air_opt_join_limit()) orelse (N2 > xa_air_opt_join_limit())) of
                                        true -> xa_air_opt_fmap_empty();
                                        false -> case (N1 =< N2) of
                                            true -> xa_air_opt_fmap_inter_loop(maps:keys(M1), M1, M2, xa_air_opt_fmap_empty());
                                            false -> xa_air_opt_fmap_inter_loop(maps:keys(M2), M2, M1, xa_air_opt_fmap_empty())
                                        end
                                    end
                            end
                    end
            end
    end.

%% Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
% -spec xa_air_opt_pmap_empty() -> list().
xa_air_opt_pmap_empty() ->
    al_vec([#{}, nil, 0]).

%% Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
% -spec xa_air_opt_pmap_get(list(), string()) -> any().
xa_air_opt_pmap_get(Pm, K) ->
    xa_sb_get(K, al_at(Pm, 0)).

%% Tests whether a key is bound in a persistent-LCA scalar map.
% -spec xa_air_opt_pmap_has_p(list(), string()) -> boolean().
xa_air_opt_pmap_has_p(Pm, K) ->
    maps:is_key(K, al_at(Pm, 0)).

%% Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
% -spec xa_air_opt_pmap_put(list(), string(), any()) -> list().
xa_air_opt_pmap_put(Pm, K, V) ->
    case maps:is_key(K, al_at(Pm, 0)) of
        true -> Pm;
        false -> xa_air_opt_pmap_add(Pm, K, V)
    end.

%% Extends a persistent scalar map when the caller already proved the key absent.
% -spec xa_air_opt_pmap_add(list(), string(), any()) -> list().
xa_air_opt_pmap_add(Pm, K, V) ->
    Nm = al_put(al_at(Pm, 0), K, V),
    Nlog = al_vec([K, Nm, al_at(Pm, 1)]),
    al_vec([Nm, Nlog, al_wrap((al_at(Pm, 2) + 1))]).

%% Intersects delta keys modified since the LCA of two persistent scalar maps.
% -spec xa_air_opt_pmap_inter_delta(xa_air_opt_str_list(), xa_air_opt_str_set(), xa_air_opt_str_set(), map(), map(), list()) -> list().
xa_air_opt_pmap_inter_delta(K1s, K2m, Seen, M1, M2, Acc) ->
    case (K1s =:= nil orelse K1s =:= []) of
        true -> Acc;
        false ->
            K = al_car(K1s),
            case ((not maps:is_key(K, K2m)) orelse maps:is_key(K, Seen)) of
                true -> xa_air_opt_pmap_inter_delta(al_cdr(K1s), K2m, Seen, M1, M2, Acc);
                false ->
                    Nseen = al_put(Seen, K, true),
                    H1 = xa_sb_get(K, M1),
                    H2 = xa_sb_get(K, M2),
                    case ((not (H1 =:= nil orelse H1 =:= [])) andalso
                        (not (H2 =:= nil orelse H2 =:= [])) andalso
                        (al_cdr(H1) =:= al_cdr(H2))) of
                        true ->
                            xa_air_opt_pmap_inter_delta(
                                al_cdr(K1s),
                                K2m,
                                Nseen,
                                M1,
                                M2,
                                xa_air_opt_pmap_put(Acc, K, al_cdr(H1))
                            );
                        false -> xa_air_opt_pmap_inter_delta(al_cdr(K1s), K2m, Nseen, M1, M2, Acc)
                    end
            end
    end.

%% Intersects two scalar maps over an explicit key list when LCA fallback triggers.
% -spec xa_air_opt_pmap_inter_keys(xa_air_opt_str_list(), map(), map(), list()) -> list().
xa_air_opt_pmap_inter_keys(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            H1 = xa_sb_get(K, M1),
            H2 = xa_sb_get(K, M2),
            case ((not (H1 =:= nil orelse H1 =:= [])) andalso
                (not (H2 =:= nil orelse H2 =:= [])) andalso
                (al_cdr(H1) =:= al_cdr(H2))) of
                true -> xa_air_opt_pmap_inter_keys(al_cdr(Keys), M1, M2, xa_air_opt_pmap_put(Acc, K, al_cdr(H1)));
                false -> xa_air_opt_pmap_inter_keys(al_cdr(Keys), M1, M2, Acc)
            end
    end.

%% Intersects two persistent-LCA scalar maps at a CFG join point.
% -spec xa_air_opt_pmap_inter(list(), list()) -> list().
xa_air_opt_pmap_inter(Pm1, Pm2) ->
    case (Pm1 =:= Pm2) of
        true -> Pm1;
        false ->
            D1 = al_at(Pm1, 2),
            D2 = al_at(Pm2, 2),
            case ((D1 =:= 0) orelse (D2 =:= 0)) of
                true -> xa_air_opt_pmap_empty();
                false ->
                    M1 = al_at(Pm1, 0),
                    M2 = al_at(Pm2, 0),
                    case (M1 =:= M2) of
                        true -> Pm1;
                        false ->
                            Lca = xa_air_opt_lca_walk(al_at(Pm1, 1), D1, al_at(Pm2, 1), D2, nil, #{}, 0),
                            case al_truthy(al_nth(0, Lca)) of
                                true ->
                                    Blog = al_nth(1, Lca),
                                    Bd = al_nth(2, Lca),
                                    K1s = al_nth(3, Lca),
                                    K2m = al_nth(4, Lca),
                                    Base = case (Blog =:= nil orelse Blog =:= []) of
                                        true -> xa_air_opt_pmap_empty();
                                        false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                    end,
                                    case ((K1s =:= nil orelse K1s =:= []) orelse (al_len(K2m) =:= 0)) of
                                        true -> Base;
                                        false -> xa_air_opt_pmap_inter_delta(K1s, K2m, #{}, M1, M2, Base)
                                    end;
                                false ->
                                    N1 = al_len(M1),
                                    N2 = al_len(M2),
                                    case ((N1 > xa_air_opt_join_limit()) orelse (N2 > xa_air_opt_join_limit())) of
                                        true -> xa_air_opt_pmap_empty();
                                        false -> case (N1 =< N2) of
                                            true -> xa_air_opt_pmap_inter_keys(maps:keys(M1), M1, M2, xa_air_opt_pmap_empty());
                                            false -> xa_air_opt_pmap_inter_keys(maps:keys(M2), M2, M1, xa_air_opt_pmap_empty())
                                        end
                                    end
                            end
                    end
            end
    end.

%% Generic operand substitution (subst maps vname -> operand)
%% Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
xa_air_opt_subst_resolve(Opnd, Subst, Steps) ->
    case ((Steps >= 64) orelse
        (not (is_list(Opnd) andalso Opnd =/= [])) orelse
        (not (al_car(Opnd) =:= var))) of
        true -> Opnd;
        false ->
            Rep = maps:get(al_nth(1, Opnd), Subst, nil),
            case (Rep =:= nil orelse Rep =:= []) of
                true -> Opnd;
                false -> xa_air_opt_subst_resolve(Rep, Subst, al_wrap((Steps + 1)))
            end
    end.

%% Rewrites a target's edge arguments only when an actual copy substitution is present.
xa_air_opt_subst_blkref(Opnd, Subst) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'blk-ref')) of
        true ->
            Args = al_nth(2, Opnd),
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            case (Args =:= Nargs) of
                true -> Opnd;
                false -> ['blk-ref', al_nth(1, Opnd), Nargs]
            end;
        false -> Opnd
    end.

%% Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
xa_air_opt_subst_op(Opnd, Subst) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> Opnd;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_opt_subst_resolve(Opnd, Subst, 0);
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_opt_subst_blkref(Opnd, Subst);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> R0 = xa_air_opt_subst_blkref(al_nth(2, Opnd), Subst),
                        case (R0 =:= al_nth(2, Opnd)) of
                            true -> Opnd;
                            false -> ['sw-arm', al_nth(1, Opnd), R0]
                        end;
                        false -> Opnd
                    end
                end
            end
    end.

%% Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
% local
xa_air_opt_subst_ops_prefix_rev(Ops, Until, Acc) ->
    case (Ops =:= Until) of
        true -> Acc;
        false -> xa_air_opt_subst_ops_prefix_rev(al_cdr(Ops), Until, al_cons(al_car(Ops), Acc))
    end.

%% Reuses unchanged operands, copying the prefix only at the first replacement.
% local
xa_air_opt_subst_ops_if_changed(Ops, Orig, Subst) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Orig;
        false ->
            Op = al_car(Ops),
            Next = xa_air_opt_subst_op(Op, Subst),
            case (Op =:= Next) of
                true -> xa_air_opt_subst_ops_if_changed(al_cdr(Ops), Orig, Subst);
                false ->
                    xa_air_opt_subst_ops(
                        al_cdr(Ops),
                        Subst,
                        al_cons(Next, xa_air_opt_subst_ops_prefix_rev(Orig, Ops, nil))
                    )
            end
    end.

%% Applies operand substitution across an instruction or terminator operand list in order.
xa_air_opt_subst_ops(Ops, Subst, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_subst_ops(al_cdr(Ops), Subst, al_cons(xa_air_opt_subst_op(al_car(Ops), Subst), Acc))
    end.

%% Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
xa_air_opt_subst_facts_need_p(Facts, Subst) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Facts)) andalso
            (al_car(al_car(Facts)) =:= "len-of") andalso
            al_pairp(al_cdr(al_car(Facts))) andalso
            maps:is_key(al_nth(1, al_car(Facts)), Subst)) of
            true -> true;
            false -> xa_air_opt_subst_facts_need_p(al_cdr(Facts), Subst)
        end
    end.

%% Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
xa_air_opt_subst_facts(Facts, Subst, Acc) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Facts),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= "len-of") andalso
                al_pairp(al_cdr(F)) andalso
                maps:is_key(al_nth(1, F), Subst)) of
                true ->
                    Rep = xa_air_opt_subst_resolve([var, al_nth(1, F)], Subst, 0),
                    xa_air_opt_subst_facts(
                        al_cdr(Facts),
                        Subst,
                        case ((is_list(Rep) andalso Rep =/= []) andalso (al_car(Rep) =:= var)) of
                            true -> al_cons(["len-of", al_car(al_cdr(Rep))], Acc);
                            false -> Acc
                        end
                    );
                false -> xa_air_opt_subst_facts(al_cdr(Facts), Subst, al_cons(F, Acc))
            end
    end.

%% Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
%% so verifier invariants hold when a refined value folds to a constant.
xa_air_opt_subst_inst(Ins, Subst) ->
    case (al_len(Subst) =:= 0) of
        true -> Ins;
        false ->
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Ib = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_cdr(Ia);
                false -> nil
            end,
            Ic = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_cdr(Ib);
                false -> nil
            end,
            Args = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_car(Ic);
                false -> nil
            end,
            Id = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_cdr(Ic);
                false -> nil
            end,
            Facts = case (is_list(Id) andalso Id =/= []) of
                true -> al_car(Id);
                false -> nil
            end,
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            Nfacts = case ((is_list(Facts) andalso Facts =/= []) andalso
                al_truthy(xa_air_opt_subst_facts_need_p(Facts, Subst))) of
                true -> xa_air_opt_subst_facts(Facts, Subst, nil);
                false -> Facts
            end,
            case ((Nargs =:= Args) andalso (Nfacts =:= Facts)) of
                true -> Ins;
                false ->
                    Op = case (is_list(Ib) andalso Ib =/= []) of
                        true -> al_car(Ib);
                        false -> nil
                    end,
                    Ie = case (is_list(Id) andalso Id =/= []) of
                        true -> al_cdr(Id);
                        false -> nil
                    end,
                    Ig = case (is_list(Ie) andalso Ie =/= []) of
                        true -> al_cdr(Ie);
                        false -> nil
                    end,
                    KeptArgs = case ((not (Args =:= Nargs)) andalso
                        (is_list(Nargs) andalso Nargs =/= []) andalso
                        ((Op =:= "h.refine") orelse (Op =:= 'h.refine')) andalso
                        (not (xa_air_v_op_tag(al_car(Nargs)) =:= var))) of
                        true -> al_cons(al_car(Args), al_cdr(Nargs));
                        false -> Nargs
                    end,
                    xa_air_mk_inst(
                        case (is_list(Ia) andalso Ia =/= []) of
                            true -> al_car(Ia);
                            false -> nil
                        end,
                        Op,
                        KeptArgs,
                        Nfacts,
                        case (is_list(Ie) andalso Ie =/= []) of
                            true -> al_car(Ie);
                            false -> nil
                        end,
                        case (is_list(Ig) andalso Ig =/= []) of
                            true -> al_car(Ig);
                            false -> nil
                        end
                    )
            end
    end.

%% Applies operand substitution to every instruction in a block's instruction vector.
xa_air_opt_subst_insts_loop(Insts, I, N, Subst, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_opt_subst_insts_loop(
                Insts,
                al_wrap((I + 1)),
                N,
                Subst,
                al_cons(xa_air_opt_subst_inst(al_at(Insts, I), Subst), Acc)
            )
    end.

%% Applies operand substitution to all operands and block-reference args of a block terminator.
xa_air_opt_subst_term(Term, Subst) ->
    case ((Term =:= nil orelse Term =:= []) orelse (al_len(Subst) =:= 0)) of
        true -> Term;
        false ->
            Args = xa_air_term_args(Term),
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            case (Nargs =:= Args) of
                true -> Term;
                false -> xa_air_mk_term(xa_air_term_op(Term), Nargs, xa_air_term_src(Term), xa_air_term_attrs(Term))
            end
    end.

%% Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
% local
% -spec xa_air_opt_subst_insts_if_changed(list(), integer(), integer(), any()) -> any().
xa_air_opt_subst_insts_if_changed(Insts, I, N, Subst) ->
    case (I >= N) of
        true -> Insts;
        false ->
            Ins = al_at(Insts, I),
            Next = xa_air_opt_subst_inst(Ins, Subst),
            case (Ins =:= Next) of
                true -> xa_air_opt_subst_insts_if_changed(Insts, al_wrap((I + 1)), N, Subst);
                false ->
                    xa_air_opt_subst_insts_loop(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Subst,
                        al_cons(Next, xa_air_opt_gvn_prefix(Insts, 0, I, nil))
                    )
            end
    end.

%% Finalizes deferred copy/elision substitutions across every instruction and terminator in a block vector.
xa_air_opt_apply_subst_blks(Blocks, B, Nb, Subst, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Ninsts = xa_air_opt_subst_insts_if_changed(Insts, 0, al_len(Insts), Subst),
            Nterm = xa_air_opt_subst_term(Term, Subst),
            Nblk = case ((Ninsts =:= Insts) andalso (Nterm =:= Term)) of
                true -> Blk;
                false ->
                    xa_air_mk_blk(
                        case (is_list(Ba) andalso Ba =/= []) of
                            true -> al_car(Ba);
                            false -> nil
                        end,
                        case (is_list(Bb) andalso Bb =/= []) of
                            true -> al_car(Bb);
                            false -> nil
                        end,
                        case (is_list(Bc) andalso Bc =/= []) of
                            true -> al_car(Bc);
                            false -> nil
                        end,
                        Ninsts,
                        Nterm,
                        case (is_list(Bf) andalso Bf =/= []) of
                            true -> al_car(Bf);
                            false -> nil
                        end
                    )
            end,
            xa_air_opt_apply_subst_blks(Blocks, al_wrap((B + 1)), Nb, Subst, al_cons(Nblk, Acc))
    end.

%% Rebuild valtbl, valord, blkidx cleanly from blocks vector
%% Registers a block's SSA parameters into the rebuilt value table and declaration-order list.
xa_air_opt_reg_params_vt(Params, BlkId, Valtbl, ValordRev, Vid) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            P = al_car(Params),
            Pname = al_nth(0, P),
            Pty = al_nth(1, P),
            Pfacts = al_nth(2, P),
            xa_air_opt_reg_params_vt(
                al_cdr(Params),
                BlkId,
                al_put(Valtbl, Pname, [Vid, Pty, Pfacts, BlkId, -1, "param"]),
                al_cons(Pname, ValordRev),
                al_wrap((Vid + 1))
            )
    end.

%% Registers an instruction's destination SSA values into the rebuilt value table with def coordinates.
xa_air_opt_reg_dsts_vt(Dsts, Op, Facts, BlkId, Idx, Valtbl, ValordRev, Vid) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            D = al_car(Dsts),
            Dname = al_nth(0, D),
            Dty = al_nth(1, D),
            xa_air_opt_reg_dsts_vt(
                al_cdr(Dsts),
                Op,
                Facts,
                BlkId,
                Idx,
                al_put(Valtbl, Dname, [Vid, Dty, Facts, BlkId, Idx, Op]),
                al_cons(Dname, ValordRev),
                al_wrap((Vid + 1))
            )
    end.

%% Scans a block's instruction vector to populate the rebuilt value table and value-order list,
%% inlining the common 0-dst and 1-dst cases to avoid per-instruction helper tuple allocation and walking
%% the air-inst spine once for dsts, op and facts instead of once per accessor call.
% local
% -spec xa_air_opt_reg_insts_vt(list(), integer(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_reg_insts_vt(Insts, I, N, BlkId, Valtbl, ValordRev, Vid) ->
    case (I >= N) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            Ins = al_at(Insts, I),
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Dsts = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_car(Ia);
                false -> nil
            end,
            case (Dsts =:= nil orelse Dsts =:= []) of
                true -> xa_air_opt_reg_insts_vt(Insts, al_wrap((I + 1)), N, BlkId, Valtbl, ValordRev, Vid);
                false -> Ib = case (is_list(Ia) andalso Ia =/= []) of
                    true -> al_cdr(Ia);
                    false -> nil
                end,
                Op = case (is_list(Ib) andalso Ib =/= []) of
                    true -> al_car(Ib);
                    false -> nil
                end,
                Ic = case (is_list(Ib) andalso Ib =/= []) of
                    true -> al_cdr(Ib);
                    false -> nil
                end,
                Id = case (is_list(Ic) andalso Ic =/= []) of
                    true -> al_cdr(Ic);
                    false -> nil
                end,
                Facts = case (is_list(Id) andalso Id =/= []) of
                    true -> al_car(Id);
                    false -> nil
                end,
                case al_null(al_cdr(Dsts)) of
                    true ->
                        D = al_car(Dsts),
                        Dname = al_nth(0, D),
                        Dty = al_nth(1, D),
                        xa_air_opt_reg_insts_vt(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            BlkId,
                            al_put(Valtbl, Dname, [Vid, Dty, Facts, BlkId, I, Op]),
                            al_cons(Dname, ValordRev),
                            al_wrap((Vid + 1))
                        );
                    false ->
                        St = xa_air_opt_reg_dsts_vt(Dsts, Op, Facts, BlkId, I, Valtbl, ValordRev, Vid),
                        xa_air_opt_reg_insts_vt(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            BlkId,
                            al_nth(0, St),
                            al_nth(1, St),
                            al_nth(2, St)
                        )
                end
            end
    end.

%% Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
xa_air_opt_rebuild_blks_loop(Blocks, B, Nb, BlkAcc, Valtbl, ValordRev, Vid, Blkidx) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), Valtbl, lists:reverse(ValordRev), Blkidx];
        false ->
            Blk0 = al_at(Blocks, B),
            Ba = case (is_list(Blk0) andalso Blk0 =/= []) of
                true -> al_cdr(Blk0);
                false -> nil
            end,
            Bid = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_car(Ba);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bname = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_car(Bb);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bparams = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_car(Bc);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Nblk = case (Bid =:= B) of
                true -> Blk0;
                false ->
                    xa_air_mk_blk(
                        B,
                        Bname,
                        Bparams,
                        Insts,
                        case (is_list(Be) andalso Be =/= []) of
                            true -> al_car(Be);
                            false -> nil
                        end,
                        begin
                            Bf = case (is_list(Be) andalso Be =/= []) of
                                true -> al_cdr(Be);
                                false -> nil
                            end,
                            case (is_list(Bf) andalso Bf =/= []) of
                                true -> al_car(Bf);
                                false -> nil
                            end
                        end
                    )
            end,
            Nblkidx = al_put(Blkidx, Bname, B),
            Stp = xa_air_opt_reg_params_vt(Bparams, B, Valtbl, ValordRev, Vid),
            Sti = xa_air_opt_reg_insts_vt(Insts, 0, al_len(Insts), B, al_nth(0, Stp), al_nth(1, Stp), al_nth(2, Stp)),
            xa_air_opt_rebuild_blks_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_cons(Nblk, BlkAcc),
                al_nth(0, Sti),
                al_nth(1, Sti),
                al_nth(2, Sti),
                Nblkidx
            )
    end.

%% Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
xa_air_opt_rebuild_fn(Fn, Blocks) ->
    Bi = xa_air_opt_rebuild_blks_loop(Blocks, 0, al_len(Blocks), nil, #{}, nil, 0, #{}),
    xa_air_mk_fn(
        xa_air_fn_name(Fn),
        xa_air_fn_params(Fn),
        xa_air_fn_rets(Fn),
        xa_air_fn_effects(Fn),
        xa_air_fn_caps(Fn),
        al_nth(0, Bi),
        al_nth(1, Bi),
        al_nth(2, Bi),
        al_nth(3, Bi),
        xa_air_fn_attrs(Fn)
    ).

%% The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
%% `(valtbl valord)`, or nil as soon as a block's id differs from its index. Walks the air-blk spine once for
%% id, params and insts.
% -spec xa_air_opt_rebuild_vt_loop(any(), integer(), integer(), any(), any(), integer()) -> any().
xa_air_opt_rebuild_vt_loop(Blocks, B, Nb, Valtbl, ValordRev, Vid) ->
    case (B >= Nb) of
        true -> [Valtbl, lists:reverse(ValordRev)];
        false ->
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            case (not (case (is_list(Ba) andalso Ba =/= []) of
                true -> al_car(Ba);
                false -> nil
            end =:= B)) of
                true -> nil;
                false ->
                    Bb = case (is_list(Ba) andalso Ba =/= []) of
                        true -> al_cdr(Ba);
                        false -> nil
                    end,
                    Bc = case (is_list(Bb) andalso Bb =/= []) of
                        true -> al_cdr(Bb);
                        false -> nil
                    end,
                    Bparams = case (is_list(Bc) andalso Bc =/= []) of
                        true -> al_car(Bc);
                        false -> nil
                    end,
                    Bd = case (is_list(Bc) andalso Bc =/= []) of
                        true -> al_cdr(Bc);
                        false -> nil
                    end,
                    Insts = case (is_list(Bd) andalso Bd =/= []) of
                        true -> al_car(Bd);
                        false -> nil
                    end,
                    Stp = xa_air_opt_reg_params_vt(Bparams, B, Valtbl, ValordRev, Vid),
                    Sti = xa_air_opt_reg_insts_vt(Insts, 0, al_len(Insts), B, al_nth(0, Stp), al_nth(1, Stp), al_nth(2, Stp)),
                    xa_air_opt_rebuild_vt_loop(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        al_nth(0, Sti),
                        al_nth(1, Sti),
                        al_nth(2, Sti)
                    )
            end
    end.

%% xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
%% valtbl and valord, falling back to the full rebuild when a block id does not match its position.
xa_air_opt_rebuild_fn_bi(Fn, Blocks, Blkidx) ->
    Vr = xa_air_opt_rebuild_vt_loop(Blocks, 0, al_len(Blocks), #{}, nil, 0),
    case (Vr =:= nil orelse Vr =:= []) of
        true -> xa_air_opt_rebuild_fn(Fn, Blocks);
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                Blocks,
                al_nth(0, Vr),
                al_nth(1, Vr),
                Blkidx,
                xa_air_fn_attrs(Fn)
            )
    end.

%% Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
%% Fast fixnum membership check over a short list of block IDs.
xa_air_opt_int_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_air_opt_int_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
xa_air_opt_ints_to_map(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_opt_ints_to_map(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
xa_air_opt_blk_succs_args(Args, Blkidx, Acc, Seen, Cnt) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Acc, Seen, Cnt];
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            Bid = case (Tag =:= 'blk-ref') of
                true -> maps:get(al_nth(1, A), Blkidx, nil);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, A),
                    case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                        true -> maps:get(al_nth(1, Bref), Blkidx, nil);
                        false -> nil
                    end;
                    false -> nil
                end
            end,
            case (Bid =:= nil orelse Bid =:= []) of
                true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, Seen, Cnt);
                false -> case (Seen =:= nil orelse Seen =:= []) of
                    true -> case al_truthy(xa_air_opt_int_in_list_p(Bid, Acc)) of
                        true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, nil, Cnt);
                        false ->
                            Nacc = al_cons(Bid, Acc),
                            Ncnt = al_wrap((Cnt + 1)),
                            Nseen = case (Ncnt >= 8) of
                                true -> xa_air_opt_ints_to_map(Nacc, #{});
                                false -> nil
                            end,
                            xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Nacc, Nseen, Ncnt)
                    end;
                    false -> case maps:is_key(Bid, Seen) of
                        true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, Seen, Cnt);
                        false -> xa_air_opt_blk_succs_args(
                            al_cdr(Args),
                            Blkidx,
                            al_cons(Bid, Acc),
                            al_put(Seen, Bid, true),
                            al_wrap((Cnt + 1))
                        )
                    end
                end
            end
    end.

%% Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
xa_air_opt_blk_succs_insts(Insts, I, N, Blkidx, Acc, Seen, Cnt) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= "h.catch.enter") orelse
                (Op =:= 'h.catch.enter') orelse
                (Op =:= "h.case") orelse
                (Op =:= 'h.case')) of
                true ->
                    Res = xa_air_opt_blk_succs_args(xa_air_inst_args(Ins), Blkidx, Acc, Seen, Cnt),
                    xa_air_opt_blk_succs_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Blkidx,
                        al_nth(0, Res),
                        al_nth(1, Res),
                        al_nth(2, Res)
                    );
                false -> xa_air_opt_blk_succs_insts(Insts, al_wrap((I + 1)), N, Blkidx, Acc, Seen, Cnt)
            end
    end.

%% Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
% local
% -spec xa_air_opt_insts_has_hcase_p(list(), integer(), integer()) -> boolean().
xa_air_opt_insts_has_hcase_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = xa_air_inst_op(al_at(Insts, I)),
            case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                true -> true;
                false -> xa_air_opt_insts_has_hcase_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
% local
% -spec xa_air_opt_rpo_has_hcase_p(any(), list()) -> boolean().
xa_air_opt_rpo_has_hcase_p(Rpo, Blocks) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, al_car(Rpo))),
            case al_truthy(xa_air_opt_insts_has_hcase_p(Insts, 0, al_len(Insts))) of
                true -> true;
                false -> xa_air_opt_rpo_has_hcase_p(al_cdr(Rpo), Blocks)
            end
    end.

%% Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
xa_air_opt_has_handler_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            case al_truthy(xa_air_opt_tags_has_p(
                case (is_list(Bf) andalso Bf =/= []) of
                    true -> al_car(Bf);
                    false -> nil
                end,
                "handler"
            )) of
                true -> true;
                false -> xa_air_opt_has_handler_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
%% exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
%% distinct target.
xa_air_opt_blk_succs_2(Args, Blkidx, S1, S2) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false -> case (S2 =:= nil orelse S2 =:= []) of
                    true -> [S1];
                    false -> [S1, S2]
                end
            end;
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> Bid = maps:get(al_nth(1, A), Blkidx, nil),
                case (Bid =:= nil orelse Bid =:= []) of
                    true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                    false -> case (S1 =:= nil orelse S1 =:= []) of
                        true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, Bid, nil);
                        false -> case (Bid =:= S1) of
                            true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                            false -> case (S2 =:= nil orelse S2 =:= []) of
                                true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, Bid);
                                false -> case (Bid =:= S2) of
                                    true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                                    false -> slow
                                end
                            end
                        end
                    end
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> slow;
                    false -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2)
                end
            end
    end.

%% Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
xa_air_opt_blk_succs_opt(Blk, Blkidx, ScanInstsP) ->
    Term = case al_truthy(ScanInstsP) of
        true -> nil;
        false -> xa_air_blk_term(Blk)
    end,
    Fast = case (al_truthy(ScanInstsP) orelse
        (Blkidx =:= nil orelse Blkidx =:= []) orelse
        (Term =:= nil orelse Term =:= [])) of
        true -> slow;
        false -> xa_air_opt_blk_succs_2(xa_air_term_args(Term), Blkidx, nil, nil)
    end,
    case (not (Fast =:= slow)) of
        true -> Fast;
        false -> xa_air_opt_blk_succs_gen(Blk, Blkidx, ScanInstsP)
    end.

%% General case of xa-air-opt-blk-succs-opt.
xa_air_opt_blk_succs_gen(Blk, Blkidx, ScanInstsP) ->
    case (Blkidx =:= nil orelse Blkidx =:= []) of
        true -> nil;
        false ->
            Term = xa_air_blk_term(Blk),
            Tres = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_opt_blk_succs_args(xa_air_term_args(Term), Blkidx, nil, nil, 0)
            end,
            Acc0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> nil;
                false -> al_nth(0, Tres)
            end,
            Seen0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> nil;
                false -> al_nth(1, Tres)
            end,
            Cnt0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> 0;
                false -> al_nth(2, Tres)
            end,
            Acc = case al_truthy(ScanInstsP) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    xa_air_opt_blk_succs_insts(Insts, 0, al_len(Insts), Blkidx, Acc0, Seen0, Cnt0);
                false -> Acc0
            end,
            case ((Acc =:= nil orelse Acc =:= []) orelse al_null(al_cdr(Acc))) of
                true -> Acc;
                false -> lists:reverse(Acc)
            end
    end.

%% Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
xa_air_opt_blk_succs(Blk, Blkidx) ->
    xa_air_opt_blk_succs_opt(Blk, Blkidx, true).

%% Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
xa_air_opt_build_rpo_num(Rpo, Idx, M) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> M;
        false -> xa_air_opt_build_rpo_num(al_cdr(Rpo), al_wrap((Idx + 1)), al_put(M, al_car(Rpo), Idx))
    end.

%% Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
%% number of reachable blocks.
% local
% !unique: V: !i64-vec, -> !i64-vec
% -spec xa_air_opt_rn_fill(any(), integer(), list(integer())) -> list(integer()).
xa_air_opt_rn_fill(Rpo, Idx, V) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> i64_vec_set(V, al_wrap((al_len(V) - 1)), Idx);
        false -> xa_air_opt_rn_fill(al_cdr(Rpo), al_wrap((Idx + 1)), i64_vec_set(V, al_car(Rpo), Idx))
    end.

%% RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
%% dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
% -spec xa_air_opt_rpo_rank(any(), integer()) -> any().
xa_air_opt_rpo_rank(Rpo, Nb) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> xa_air_opt_rn_fill(Rpo, 0, al_vec(lists:duplicate(al_wrap((Nb + 1)), -1)));
        false -> xa_air_opt_build_rpo_num(Rpo, 0, #{})
    end.

%% RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
xa_air_opt_rn_get(Rn, B) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true ->
            case (is_number(B) andalso (B >= 0) andalso (B < al_wrap((al_len(Rn) - 1)))) of
                true ->
                    R = al_at(Rn, B),
                    case (R < 0) of
                        true -> nil;
                        false -> R
                    end;
                false -> nil
            end;
        false -> maps:get(B, Rn, nil)
    end.

%% True when block `b` is reachable in a rank table.
xa_air_opt_rn_has(Rn, B) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> (not al_null(xa_air_opt_rn_get(Rn, B)));
        false -> maps:is_key(B, Rn)
    end.

%% Number of reachable blocks recorded in a rank table.
xa_air_opt_rn_count(Rn) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> al_at(Rn, al_wrap((al_len(Rn) - 1)));
        false -> al_len(Rn)
    end.

%% The block -> rank map of a rank table, for consumers outside this module (dominator construction).
xa_air_opt_rn_map(Rpo, Rn) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> xa_air_opt_build_rpo_num(Rpo, 0, #{});
        false -> Rn
    end.

%% Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
%% vector of successor lists indexed by block id, or a block -> successors map).
xa_air_opt_succs_at(Succs, S, Blocks, Blkidx, ScanInstsP) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> xa_air_opt_blk_succs_opt(al_at(Blocks, S), Blkidx, ScanInstsP);
        false -> case (is_tuple(Succs) andalso element(1, Succs) =:= al_vec) of
            true -> al_at(Succs, S);
            false -> maps:get(S, Succs, nil)
        end
    end.

%% Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
%% a saved frame whose last successor is being visited needs only its block ID.
% local
% !unique: Seen: !i64-vec
% -spec xa_air_opt_rpo_dfs_dense(any(), any(), any(), list(integer()), any(), any(), any(), any(), any()) -> any().
xa_air_opt_rpo_dfs_dense(B, Edges, Parents, Seen, Post, Blocks, Blkidx, ScanInstsP, Succs) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true ->
            Next = al_cons(B, Post),
            case (Parents =:= nil orelse Parents =:= []) of
                true -> Next;
                false ->
                    Frame = al_car(Parents),
                    case (is_list(Frame) andalso Frame =/= []) of
                        true ->
                            xa_air_opt_rpo_dfs_dense(
                                al_car(Frame),
                                al_cdr(Frame),
                                al_cdr(Parents),
                                Seen,
                                Next,
                                Blocks,
                                Blkidx,
                                ScanInstsP,
                                Succs
                            );
                        false -> xa_air_opt_rpo_dfs_dense(Frame, nil, al_cdr(Parents), Seen, Next, Blocks, Blkidx, ScanInstsP, Succs)
                    end
            end;
        false ->
            S = al_car(Edges),
            More = al_cdr(Edges),
            case (al_at(Seen, S) =:= 0) of
                true ->
                    Ss = xa_air_opt_succs_at(Succs, S, Blocks, Blkidx, ScanInstsP),
                    xa_air_opt_rpo_dfs_dense(
                        S,
                        Ss,
                        al_cons(case (More =:= nil orelse More =:= []) of
                            true -> B;
                            false -> al_cons(B, More)
                        end, Parents),
                        i64_vec_set(Seen, S, 1),
                        Post,
                        Blocks,
                        Blkidx,
                        ScanInstsP,
                        Succs
                    );
                false -> xa_air_opt_rpo_dfs_dense(B, More, Parents, Seen, Post, Blocks, Blkidx, ScanInstsP, Succs)
            end
    end.

%% For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
% local
xa_air_opt_rpo_succs(Blocks, B, Nb, Blkidx, ScanInstsP, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Ss = xa_air_opt_blk_succs_opt(al_at(Blocks, B), Blkidx, ScanInstsP),
            xa_air_opt_rpo_succs(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                ScanInstsP,
                case (Ss =:= nil orelse Ss =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, B, Ss)
                end
            )
    end.

%% Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
%% 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
% -spec xa_air_opt_dense_cap() -> integer().
xa_air_opt_dense_cap() ->
    4000.

%% Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
% local
xa_air_opt_rpo_dense(Blocks, Blkidx, ScanInstsP, Succs) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> nil;
        false ->
            S0 = xa_air_opt_succs_at(Succs, 0, Blocks, Blkidx, ScanInstsP),
            case (S0 =:= nil orelse S0 =:= []) of
                true -> [0];
                false -> case (Nb =< xa_air_opt_dense_cap()) of
                    true -> xa_air_opt_rpo_dfs_dense(
                        0,
                        S0,
                        nil,
                        i64_vec_set(al_vec(lists:duplicate(Nb, 0)), 0, 1),
                        nil,
                        Blocks,
                        Blkidx,
                        ScanInstsP,
                        Succs
                    );
                    false -> Sm = case (Succs =:= nil orelse Succs =:= []) of
                        true -> xa_air_opt_rpo_succs(Blocks, 1, Nb, Blkidx, ScanInstsP, al_put(#{}, 0, S0));
                        false -> Succs
                    end,
                    xa_air_v_dfs_rpo_loop([al_cons(0, S0)], al_put(#{}, 0, true), nil, Sm)
                end
            end
    end.

%% Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd) ->
    Rpo = xa_air_opt_rpo_dense(Blocks, Blkidx, HasHnd, nil),
    al_cons(Rpo, xa_air_opt_rpo_rank(Rpo, al_len(Blocks))).

%% Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
xa_air_opt_blks_rpo(Blocks, Blkidx) ->
    HasHnd = xa_air_opt_has_handler_p(Blocks, 0, al_len(Blocks)),
    xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd).

%% Returns the reachable RPO block list and RPO rank map for an AIR function.
xa_air_opt_fn_rpo(Fn) ->
    xa_air_opt_blks_rpo(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)).

%% Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
xa_air_opt_blks_cfg_rpo(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    Cfg = xa_air_v_build_cfg_loop(Blocks, 0, Nb, Blkidx, #{}, #{}, #{}, #{}, #{}),
    SuccsM = al_nth(1, Cfg),
    PredsM = al_nth(2, Cfg),
    S0 = maps:get(0, SuccsM, nil),
    Rpo = xa_air_v_dfs_rpo_loop([al_cons(0, S0)], al_put(#{}, 0, true), nil, SuccsM),
    RpoNum = xa_air_opt_build_rpo_num(Rpo, 0, #{}),
    Idom = xa_air_v_compute_idom_loop(Rpo, PredsM, al_put(#{}, 0, 0), RpoNum),
    [Cfg, Rpo, RpoNum, Idom].

%% Successor-list vector and predecessor map of blocks `b` down to 0, built like xa-air-v-build-cfg-desc (terminator then
%% handler edges, unique successors in first-seen order, predecessors in ascending block order).
% -spec xa_air_opt_pri_loop(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_pri_loop(Blocks, B, Blkidx, SuccAcc, PredsM) ->
    case (B < 0) of
        true -> al_cons(xa_air_list_to_vec(SuccAcc), PredsM);
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Insts = xa_air_blk_insts(Blk),
            Cres = xa_air_v_catch_edges_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, nil, nil),
            Alledges = case (Cres =:= nil orelse Cres =:= []) of
                true -> Tedges;
                false -> xa_append_fast(Tedges, al_car(Cres))
            end,
            Succs = xa_air_v_edges_to_succs(Alledges, nil),
            xa_air_opt_pri_loop(
                Blocks,
                al_wrap((B - 1)),
                Blkidx,
                al_cons(Succs, SuccAcc),
                xa_air_v_add_preds(B, Succs, PredsM)
            )
    end.

%% `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
%% edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
xa_air_opt_blks_pri(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    case (Nb > xa_air_opt_dense_cap()) of
        true ->
            Cr = xa_air_opt_blks_cfg_rpo(Blocks, Blkidx),
            [al_nth(2, al_nth(0, Cr)), al_nth(1, Cr), al_nth(3, Cr)];
        false ->
            Sp = xa_air_opt_pri_loop(Blocks, al_wrap((Nb - 1)), Blkidx, nil, #{}),
            PredsM = al_cdr(Sp),
            Rpo = xa_air_opt_rpo_dense(Blocks, Blkidx, true, al_car(Sp)),
            Idom = xa_air_v_compute_idom_loop(Rpo, PredsM, al_put(#{}, 0, 0), xa_air_opt_build_rpo_num(Rpo, 0, #{})),
            [PredsM, Rpo, Idom]
    end.

%% Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
xa_air_opt_fn_cfg_rpo(Fn) ->
    xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)).

%% Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
%% xa-air-opt-idm-fill), dropping omitted blocks in O(B).
xa_air_opt_remap_rpo(Rpo, IdMap, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_tuple(IdMap) andalso element(1, IdMap) =:= al_vec) of
            true -> Nid = al_at(IdMap, al_car(Rpo)),
            xa_air_opt_remap_rpo(
                al_cdr(Rpo),
                IdMap,
                case (Nid < 0) of
                    true -> Acc;
                    false -> al_cons(Nid, Acc)
                end
            );
            false -> Nid_1 = maps:get(al_car(Rpo), IdMap, nil),
            xa_air_opt_remap_rpo(
                al_cdr(Rpo),
                IdMap,
                case (Nid_1 =:= nil orelse Nid_1 =:= []) of
                    true -> Acc;
                    false -> al_cons(Nid_1, Acc)
                end
            )
        end
    end.

%% Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
%% `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
% local
% !unique: V: !i64-vec, -> !i64-vec
% -spec xa_air_opt_idm_fill(integer(), integer(), any(), any(), integer(), list(integer())) -> list(integer()).
xa_air_opt_idm_fill(B, Nb, RpoNum, Absorbed, Next, V) ->
    case (B >= Nb) of
        true -> V;
        false -> case (((B =:= 0) orelse al_truthy(xa_air_opt_rn_has(RpoNum, B))) andalso
            ((Absorbed =:= nil orelse Absorbed =:= []) orelse (not maps:is_key(B, Absorbed)))) of
            true -> xa_air_opt_idm_fill(
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                Absorbed,
                al_wrap((Next + 1)),
                i64_vec_set(V, B, Next)
            );
            false -> xa_air_opt_idm_fill(al_wrap((B + 1)), Nb, RpoNum, Absorbed, Next, V)
        end
    end.

%% Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
%% renumbering loop built.
% -spec xa_air_opt_idm_table(integer(), any(), any(), any()) -> any().
xa_air_opt_idm_table(Nb, RpoNum, Absorbed, IdMap) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> xa_air_opt_idm_fill(0, Nb, RpoNum, Absorbed, 0, al_vec(lists:duplicate(Nb, -1)));
        false -> IdMap
    end.

%% Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
% -spec xa_air_opt_idm_init(integer()) -> any().
xa_air_opt_idm_init(Nb) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> nil;
        false -> #{}
    end.

%% Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
%% (only into a non-nil `id-map`).
xa_air_opt_prune_renum_loop(Blocks, B, Nb, RpoNum, NextId, BlkAcc, Blkidx, IdMap) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), Blkidx, IdMap];
        false -> case ((B =:= 0) orelse al_truthy(xa_air_opt_rn_has(RpoNum, B))) of
            true -> Blk0 = al_at(Blocks, B),
            Ba = case (is_list(Blk0) andalso Blk0 =/= []) of
                true -> al_cdr(Blk0);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bname = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_car(Bb);
                false -> nil
            end,
            Nblk = case (B =:= NextId) of
                true -> Blk0;
                false ->
                    Bc = case (is_list(Bb) andalso Bb =/= []) of
                        true -> al_cdr(Bb);
                        false -> nil
                    end,
                    Bd = case (is_list(Bc) andalso Bc =/= []) of
                        true -> al_cdr(Bc);
                        false -> nil
                    end,
                    Be = case (is_list(Bd) andalso Bd =/= []) of
                        true -> al_cdr(Bd);
                        false -> nil
                    end,
                    Bf = case (is_list(Be) andalso Be =/= []) of
                        true -> al_cdr(Be);
                        false -> nil
                    end,
                    xa_air_mk_blk(
                        NextId,
                        Bname,
                        case (is_list(Bc) andalso Bc =/= []) of
                            true -> al_car(Bc);
                            false -> nil
                        end,
                        case (is_list(Bd) andalso Bd =/= []) of
                            true -> al_car(Bd);
                            false -> nil
                        end,
                        case (is_list(Be) andalso Be =/= []) of
                            true -> al_car(Be);
                            false -> nil
                        end,
                        case (is_list(Bf) andalso Bf =/= []) of
                            true -> al_car(Bf);
                            false -> nil
                        end
                    )
            end,
            xa_air_opt_prune_renum_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                al_wrap((NextId + 1)),
                al_cons(Nblk, BlkAcc),
                al_put(Blkidx, Bname, NextId),
                case (IdMap =:= nil orelse IdMap =:= []) of
                    true -> nil;
                    false -> al_put(IdMap, B, NextId)
                end
            );
            false -> xa_air_opt_prune_renum_loop(Blocks, al_wrap((B + 1)), Nb, RpoNum, NextId, BlkAcc, Blkidx, IdMap)
        end
    end.

%% Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
xa_air_opt_prune_unreachable_with_rpo(Blocks, Blkidx, RrOpt) ->
    Nb = al_len(Blocks),
    case (Nb =< 1) of
        true ->
            [
                Blocks,
                Blkidx,
                nil,
                case (Nb =:= 1) of
                    true -> [0];
                    false -> nil
                end
            ];
        false ->
            Rr0 = case (RrOpt =:= nil orelse RrOpt =:= []) of
                true -> xa_air_opt_blks_rpo(Blocks, Blkidx);
                false -> RrOpt
            end,
            Rr = case ((xa_air_opt_rn_count(al_cdr(Rr0)) < Nb) andalso
                al_truthy(xa_air_opt_rpo_has_hcase_p(al_car(Rr0), Blocks))) of
                true -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, true);
                false -> Rr0
            end,
            Rpo = al_car(Rr),
            RpoNum = al_cdr(Rr),
            case (xa_air_opt_rn_count(RpoNum) =:= Nb) of
                true -> [Blocks, Blkidx, nil, Rpo];
                false ->
                    Pr = xa_air_opt_prune_renum_loop(Blocks, 0, Nb, RpoNum, 0, nil, #{}, xa_air_opt_idm_init(Nb)),
                    Nrpo = xa_air_opt_remap_rpo(Rpo, xa_air_opt_idm_table(Nb, RpoNum, nil, al_nth(2, Pr)), nil),
                    [al_nth(0, Pr), al_nth(1, Pr), true, Nrpo]
            end
    end.

%% Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
xa_air_opt_prune_unreachable_core(Blocks, Blkidx) ->
    Pr = xa_air_opt_prune_unreachable_with_rpo(Blocks, Blkidx, nil),
    [al_nth(0, Pr), al_nth(1, Pr), al_nth(2, Pr)].

%% Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
xa_air_opt_prune_unreachable(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Pr = xa_air_opt_prune_unreachable_core(Blocks, xa_air_fn_blkidx(Fn)),
    case al_null(al_nth(2, Pr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_nth(0, Pr))
    end.

%% Effect-safe DCE (shared between H and L)
%% Computes an instruction's effects using the descriptor already looked up by the caller.
% -spec xa_air_opt_inst_eff_with_info(list(), list()) -> integer().
xa_air_opt_inst_eff_with_info(Inst, Info) ->
    Attrs = xa_air_inst_attrs(Inst),
    OpEff = xa_air_v_op_eff(Info),
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> OpEff;
        false -> (OpEff bor al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)))
    end.

%% Computes base and explicit effects; unknown opcodes conservatively have every effect.
% -spec xa_air_opt_inst_eff_mask(list()) -> integer().
xa_air_opt_inst_eff_mask(Inst) ->
    Info = xa_air_op_info(xa_air_inst_op(Inst)),
    case (Info =:= nil orelse Info =:= []) of
        true -> 511;
        false -> xa_air_opt_inst_eff_with_info(Inst, Info)
    end.

%% Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
% -spec xa_air_opt_protected_op_p(string()) -> boolean().
xa_air_opt_protected_op_p(Opstr) ->
    ((Opstr =:= "l.tag") orelse
        (Opstr =:= "h.catch.enter") orelse
        (Opstr =:= "h.catch.exit") orelse
        (Opstr =:= "h.arena.enter") orelse
        (Opstr =:= "h.arena.exit") orelse
        (Opstr =:= "h.fuel")).

%% Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
xa_air_opt_dce_pure_fast_p(Opstr) ->
    case (al_len(Opstr) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Opstr, 0),
            C2 = al_at(Opstr, 2),
            case (C0 =:= 104) of
                true -> (((C2 =:= 99) andalso (Opstr =:= "h.const")) orelse
                    ((C2 =:= 105) andalso (Opstr =:= "h.is")) orelse
                    ((C2 =:= 110) andalso (Opstr =:= "h.null?")));
                false -> case (not (C0 =:= 108)) of
                    true -> nil;
                    false -> case (C2 =:= 97) of
                        true -> ((Opstr =:= "l.add") orelse (Opstr =:= "l.and"));
                        false -> case (C2 =:= 101) of
                            true -> (Opstr =:= "l.eq");
                            false -> case (C2 =:= 102) of
                                true -> (Opstr =:= "l.fix.word");
                                false -> case (C2 =:= 103) of
                                    true -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                                    false -> case (C2 =:= 108) of
                                        true -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                                        false -> case (C2 =:= 109) of
                                            true -> (Opstr =:= "l.mul");
                                            false -> case (C2 =:= 110) of
                                                true -> ((Opstr =:= "l.ne") orelse (Opstr =:= "l.neg") orelse (Opstr =:= "l.not"));
                                                false -> case (C2 =:= 111) of
                                                    true -> (Opstr =:= "l.or");
                                                    false -> case (C2 =:= 115) of
                                                        true -> ((Opstr =:= "l.sub") orelse
                                                            (Opstr =:= "l.shl") orelse
                                                            (Opstr =:= "l.shr") orelse
                                                            (Opstr =:= "l.sar") orelse
                                                            (Opstr =:= "l.select") orelse
                                                            (Opstr =:= "l.sext"));
                                                        false -> case (C2 =:= 117) of
                                                            true -> ((Opstr =:= "l.ult") orelse
                                                                (Opstr =:= "l.ule") orelse
                                                                (Opstr =:= "l.ugt") orelse
                                                                (Opstr =:= "l.uge"));
                                                            false -> case (C2 =:= 118) of
                                                                true -> (Opstr =:= "l.val.bits");
                                                                false -> case (C2 =:= 120) of
                                                                    true -> (Opstr =:= "l.xor");
                                                                    false -> case (C2 =:= 122) of
                                                                        true -> (Opstr =:= "l.zext");
                                                                        false -> nil
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tests effects only after all destinations are known dead; retain every original DCE exclusion.
% local
xa_air_opt_dce_dead_effects_p(Inst, Single) ->
    Op = xa_air_inst_op(Inst),
    Opstr = case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end,
    case case al_truthy(Single) of
        true ->
            case al_null(xa_air_inst_attrs(Inst)) of
                true ->
                    xa_air_opt_dce_pure_fast_p(Opstr);
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not al_truthy(xa_air_opt_protected_op_p(Opstr))) andalso
                ((xa_air_opt_inst_eff_mask(Inst) band 510) =:= 0))
    end.

%% Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
%% effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
% -spec xa_air_opt_dce_droppable_p(list(), xa_air_opt_use_map()) -> boolean().
xa_air_opt_dce_droppable_p(Inst, UsesM) ->
    Dsts = xa_air_inst_dsts(Inst),
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Dsts)) of
            true -> case (not maps:is_key(al_car(al_car(Dsts)), UsesM)) of
                true ->
                    xa_air_opt_dce_dead_effects_p(Inst, true);
                false -> nil
            end;
            false -> case al_truthy(xa_air_opt_all_dsts_unused_p(Dsts, UsesM)) of
                true ->
                    xa_air_opt_dce_dead_effects_p(Inst, nil);
                false -> nil
            end
        end
    end.

%% Verifies that none of an instruction's destination SSA names appear in the live use-count map.
% -spec xa_air_opt_all_dsts_unused_p(list(), xa_air_opt_use_map()) -> boolean().
xa_air_opt_all_dsts_unused_p(Dsts, UsesM) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> true;
        false -> case maps:is_key(xa_air_v_dst_name(al_car(Dsts)), UsesM) of
            true -> nil;
            false -> xa_air_opt_all_dsts_unused_p(al_cdr(Dsts), UsesM)
        end
    end.

%% Counts uses directly from a worklist, without projecting a second list of SSA names.
% -spec xa_air_opt_count_uses_ops(list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_ops(Wl, UsesM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> UsesM;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_count_uses_ops(Rem, UsesM);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> V = al_car(al_cdr(Op)),
                        C0 = maps:get(V, UsesM, nil),
                        xa_air_opt_count_uses_ops(
                            Rem,
                            al_put(UsesM, V, case (C0 =:= nil orelse C0 =:= []) of
                                true -> 1;
                                false -> al_wrap((C0 + 1))
                            end)
                        );
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_count_uses_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                UsesM
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_count_uses_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            UsesM
                                        );
                                    false -> xa_air_opt_count_uses_ops(Rem, UsesM)
                                end;
                                false -> xa_air_opt_count_uses_ops(Rem, UsesM)
                            end
                        end
                    end
            end
    end.

%% Increments use counts in the live use-count map for each SSA variable referenced by an op.
% -spec xa_air_opt_inc_vars_uses(xa_air_opt_str_list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_inc_vars_uses(Vars, UsesM) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> UsesM;
        false ->
            V = al_car(Vars),
            C0 = maps:get(V, UsesM, nil),
            C = case (C0 =:= nil orelse C0 =:= []) of
                true -> 1;
                false -> al_wrap((C0 + 1))
            end,
            xa_air_opt_inc_vars_uses(al_cdr(Vars), al_put(UsesM, V, C))
    end.

%% Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
%% so newly dead upstream definitions are exposed within the same backward sweep.
% -spec xa_air_opt_dec_vars_uses(xa_air_opt_str_list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_dec_vars_uses(Vars, UsesM) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> UsesM;
        false ->
            V = al_car(Vars),
            C = maps:get(V, UsesM, nil),
            case (C =:= nil orelse C =:= []) of
                true -> xa_air_opt_dec_vars_uses(al_cdr(Vars), UsesM);
                false ->
                    xa_air_opt_dec_vars_uses(
                        al_cdr(Vars),
                        case (C =< 1) of
                            true -> maps:remove(V, UsesM);
                            false -> al_put(UsesM, V, al_wrap((C - 1)))
                        end
                    )
            end
    end.

%% Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
% -spec xa_air_opt_count_uses_insts(list(), integer(), integer(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_insts(Insts, I, N, UsesM) ->
    case (I >= N) of
        true -> UsesM;
        false ->
            xa_air_opt_count_uses_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_opt_count_uses_ops(xa_air_inst_args(al_at(Insts, I)), UsesM)
            )
    end.

%% Computes whole-function SSA variable use counts across all instructions and terminators.
% -spec xa_air_opt_count_uses_blks(list(), integer(), integer(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_blks(Blocks, B, Nb, UsesM) ->
    case (B >= Nb) of
        true -> UsesM;
        false ->
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            U1 = xa_air_opt_count_uses_insts(Insts, 0, al_len(Insts), UsesM),
            U2 = case (Term =:= nil orelse Term =:= []) of
                true -> U1;
                false -> xa_air_opt_count_uses_ops(xa_air_term_args(Term), U1)
            end,
            xa_air_opt_count_uses_blks(Blocks, al_wrap((B + 1)), Nb, U2)
    end.

%% Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
%% without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
% -spec xa_air_opt_dec_uses_ops(list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_dec_uses_ops(Wl, UsesM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> UsesM;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_dec_uses_ops(Rem, UsesM);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> V = al_car(al_cdr(Op)),
                        C = maps:get(V, UsesM, nil),
                        case (C =:= nil orelse C =:= []) of
                            true -> xa_air_opt_dec_uses_ops(Rem, UsesM);
                            false ->
                                xa_air_opt_dec_uses_ops(
                                    Rem,
                                    case (C =< 1) of
                                        true -> maps:remove(V, UsesM);
                                        false -> al_put(UsesM, V, al_wrap((C - 1)))
                                    end
                                )
                        end;
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_dec_uses_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                UsesM
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_dec_uses_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            UsesM
                                        );
                                    false -> xa_air_opt_dec_uses_ops(Rem, UsesM)
                                end;
                                false -> xa_air_opt_dec_uses_ops(Rem, UsesM)
                            end
                        end
                    end
            end
    end.

%% Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
%% Skips the untouched suffix until the first deletion, then builds only the shortened vector.
% -spec xa_air_opt_dce_filter_rev(list(), integer(), xa_air_opt_use_map(), list(), boolean()) -> list().
xa_air_opt_dce_filter_rev(Insts, I, UsesM, Acc, Changed) ->
    case (I < 0) of
        true ->
            [
                case al_truthy(Changed) of
                    true -> xa_air_list_to_vec(Acc);
                    false -> Insts
                end,
                UsesM,
                Changed
            ];
        false ->
            Ins = al_at(Insts, I),
            case al_truthy(xa_air_opt_dce_droppable_p(Ins, UsesM)) of
                true ->
                    xa_air_opt_dce_filter_rev(
                        Insts,
                        al_wrap((I - 1)),
                        xa_air_opt_dec_uses_ops(xa_air_inst_args(Ins), UsesM),
                        case al_truthy(Changed) of
                            true -> Acc;
                            false -> xa_air_opt_dce_copy_suffix(Insts, al_wrap((I + 1)), al_wrap((al_len(Insts) - 1)), nil)
                        end,
                        true
                    );
                false ->
                    xa_air_opt_dce_filter_rev(
                        Insts,
                        al_wrap((I - 1)),
                        UsesM,
                        case al_truthy(Changed) of
                            true -> al_cons(Ins, Acc);
                            false -> nil
                        end,
                        Changed
                    )
            end
    end.

%% Copies the already-checked suffix only when a DCE deletion requires a new vector.
% -spec xa_air_opt_dce_copy_suffix(list(), integer(), integer(), list()) -> list().
xa_air_opt_dce_copy_suffix(Insts, Start, I, Acc) ->
    case (I < Start) of
        true -> Acc;
        false -> xa_air_opt_dce_copy_suffix(Insts, Start, al_wrap((I - 1)), al_cons(al_at(Insts, I), Acc))
    end.

%% Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
% -spec xa_air_opt_dce_rev_rpo_blks(xa_air_opt_int_list(), list(), xa_air_opt_use_map(), map(), boolean()) -> list().
xa_air_opt_dce_rev_rpo_blks(RevRpo, Blocks, UsesM, BlksM, Changed) ->
    case (RevRpo =:= nil orelse RevRpo =:= []) of
        true -> [BlksM, UsesM, Changed];
        false ->
            B = al_car(RevRpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            case (N =:= 0) of
                true -> xa_air_opt_dce_rev_rpo_blks(al_cdr(RevRpo), Blocks, UsesM, BlksM, Changed);
                false ->
                    Fr = xa_air_opt_dce_filter_rev(Insts, al_wrap((N - 1)), UsesM, nil, nil),
                    Ninsts = al_nth(0, Fr),
                    Uses1 = al_nth(1, Fr),
                    Bchg = al_nth(2, Fr),
                    NblksM = case (Bchg =:= nil orelse Bchg =:= []) of
                        true -> BlksM;
                        false ->
                            al_put(BlksM, B, xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
))
                    end,
                    xa_air_opt_dce_rev_rpo_blks(
                        al_cdr(RevRpo),
                        Blocks,
                        Uses1,
                        NblksM,
                        case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
                    )
            end
    end.

%% Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
% -spec xa_air_opt_dce_rev_idx_blks(list(), integer(), xa_air_opt_use_map(), list(), boolean()) -> {any(), any()}.
xa_air_opt_dce_rev_idx_blks(Blocks, B, UsesM, Acc, Changed) ->
    case (B < 0) of
        true -> al_cons(xa_air_list_to_vec(Acc), Changed);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            case (N =:= 0) of
                true -> xa_air_opt_dce_rev_idx_blks(Blocks, al_wrap((B - 1)), UsesM, al_cons(Blk, Acc), Changed);
                false ->
                    Fr = xa_air_opt_dce_filter_rev(Insts, al_wrap((N - 1)), UsesM, nil, nil),
                    Ninsts = al_nth(0, Fr),
                    Uses1 = al_nth(1, Fr),
                    Bchg = al_nth(2, Fr),
                    Nblk = case (Bchg =:= nil orelse Bchg =:= []) of
                        true -> Blk;
                        false ->
                            xa_air_mk_blk(
                                xa_air_blk_id(Blk),
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                Ninsts,
                                xa_air_blk_term(Blk),
                                xa_air_blk_attrs(Blk)
                            )
                    end,
                    xa_air_opt_dce_rev_idx_blks(
                        Blocks,
                        al_wrap((B - 1)),
                        Uses1,
                        al_cons(Nblk, Acc),
                        case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
                    )
            end
    end.

%% Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
% -spec xa_air_opt_dce_loop_st(list(), integer(), boolean()) -> {any(), any()}.
xa_air_opt_dce_loop_st(Blocks, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            Nb = al_len(Blocks),
            UsesM = xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{}),
            Pr = xa_air_opt_dce_rev_idx_blks(Blocks, al_wrap((Nb - 1)), UsesM, nil, nil),
            case al_null(al_cdr(Pr)) of
                true -> al_cons(Blocks, AnyChanged);
                false -> xa_air_opt_dce_loop_st(al_car(Pr), al_wrap((RemIters - 1)), true)
            end
    end.

%% Runs bounded reverse-index DCE and returns only the resulting block vector.
% -spec xa_air_opt_dce_loop(list(), integer()) -> list().
xa_air_opt_dce_loop(Blocks, RemIters) ->
    al_car(xa_air_opt_dce_loop_st(Blocks, RemIters, nil)).

%% Fact matching & disjointness helpers for H
%% Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
xa_air_opt_h_kind_to_fact(K) ->
    case (K =:= "fix") of
        true -> "fix";
        false -> case (not al_null(xa_air_kind_info(K))) of
            true -> ["kind", K];
            false -> nil
        end
    end.

%% Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
xa_air_opt_h_fact_tag(F) ->
    case (F =:= "fix") of
        true -> 0;
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
            true -> al_nth(1, F);
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> Ki = xa_air_kind_info(al_nth(1, F)),
                case (Ki =:= nil orelse Ki =:= []) of
                    true -> -1;
                    false -> al_nth(1, Ki)
                end;
                false -> -1
            end
        end
    end.

%% Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
xa_air_opt_h_facts_known_tag(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> -1;
        false ->
            Tg = xa_air_opt_h_fact_tag(al_car(Flist)),
            case (Tg >= 0) of
                true -> Tg;
                false -> xa_air_opt_h_facts_known_tag(al_cdr(Flist))
            end
    end.

%% Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
xa_air_opt_h_facts_known_kind(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false ->
            F = al_car(Flist),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> al_nth(1, F);
                false -> xa_air_opt_h_facts_known_kind(al_cdr(Flist))
            end
    end.

%% Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
xa_air_opt_h_kind_norm(K) ->
    case (K =:= "str") of
        true -> "string";
        false -> case (K =:= "sym") of
            true -> "symbol";
            false -> case (K =:= "clo") of
                true -> "closure";
                false -> case (K =:= "struct") of
                    true -> "vec";
                    false -> K
                end
            end
        end
    end.

%% Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
xa_air_opt_h_vec_subkind_p(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    ((Kn =:= "vec") orelse (Kn =:= "raw-f64-struct") orelse (Kn =:= "raw-i64-struct")).

%% Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
xa_air_opt_h_kind_tag(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    case (Kn =:= "fix") of
        true -> 0;
        false -> case (Kn =:= "nil") of
            true -> 7;
            false -> Ki = xa_air_kind_info(Kn),
            case (Ki =:= nil orelse Ki =:= []) of
                true -> -1;
                false -> al_nth(1, Ki)
            end
        end
    end.

%% Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
xa_air_opt_h_known_kind_p(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    ((Kn =:= "number") orelse (Kn =:= "list") orelse (xa_air_opt_h_kind_tag(Kn) >= 0)).

%% Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
xa_air_opt_h_kind_satisfy_p(Kk, Kind) ->
    K1 = xa_air_opt_h_kind_norm(Kk),
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (K1 =:= K2) of
        true -> true;
        false -> case (K2 =:= "vec") of
            true -> xa_air_opt_h_vec_subkind_p(K1);
            false -> case (K2 =:= "list") of
                true -> ((K1 =:= "pair") orelse (K1 =:= "nil"));
                false -> case (K2 =:= "number") of
                    true -> ((K1 =:= "fix") orelse (K1 =:= "bigint") orelse (K1 =:= "f64"));
                    false -> nil
                end
            end
        end
    end.

%% Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
xa_air_opt_h_fact_satisfy_p(F, Kind) ->
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (F =:= "fix") of
        true -> ((K2 =:= "fix") orelse (K2 =:= "number"));
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
            true -> Tg = al_nth(1, F),
            case (Tg =:= 0) of
                true -> ((K2 =:= "fix") orelse (K2 =:= "number"));
                false -> case (Tg =:= 1) of
                    true -> ((K2 =:= "pair") orelse (K2 =:= "list"));
                    false -> case (Tg =:= 2) of
                        true -> (K2 =:= "string");
                        false -> case (Tg =:= 3) of
                            true -> (K2 =:= "symbol");
                            false -> case (Tg =:= 4) of
                                true -> (K2 =:= "closure");
                                false -> case (Tg =:= 6) of
                                    true -> ((K2 =:= "bigint") orelse (K2 =:= "number"));
                                    false -> case (Tg =:= 7) of
                                        true -> ((K2 =:= "list") orelse (K2 =:= "nil"));
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> xa_air_opt_h_kind_satisfy_p(al_nth(1, F), K2);
                false -> nil
            end
        end
    end.

%% Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
xa_air_opt_h_facts_satisfy_p(Flist, Kind) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_h_fact_satisfy_p(al_car(Flist), Kind)) of
            true -> true;
            false -> xa_air_opt_h_facts_satisfy_p(al_cdr(Flist), Kind)
        end
    end.

%% Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
%% so h.is can safely fold to false.
xa_air_opt_h_kind_disjoint_p(Kk, Kind) ->
    K1 = xa_air_opt_h_kind_norm(Kk),
    K2 = xa_air_opt_h_kind_norm(Kind),
    case ((not al_truthy(xa_air_opt_h_known_kind_p(K1))) orelse
        (not al_truthy(xa_air_opt_h_known_kind_p(K2)))) of
        true -> nil;
        false -> case (K1 =:= K2) of
            true -> nil;
            false -> case (K2 =:= "vec") of
                true -> (not al_truthy(xa_air_opt_h_vec_subkind_p(K1)));
                false -> case (K1 =:= "vec") of
                    true -> (not al_truthy(xa_air_opt_h_vec_subkind_p(K2)));
                    false -> case (K2 =:= "number") of
                        true -> (not ((K1 =:= "fix") orelse (K1 =:= "bigint") orelse (K1 =:= "f64")));
                        false -> case (K1 =:= "number") of
                            true -> (not ((K2 =:= "fix") orelse (K2 =:= "bigint") orelse (K2 =:= "f64")));
                            false -> case (K2 =:= "list") of
                                true -> (not ((K1 =:= "pair") orelse (K1 =:= "nil")));
                                false -> case (K1 =:= "list") of
                                    true -> (not ((K2 =:= "pair") orelse (K2 =:= "nil")));
                                    false -> Tg1 = xa_air_opt_h_kind_tag(K1),
                                    Tg2 = xa_air_opt_h_kind_tag(K2),
                                    case ((Tg1 < 0) orelse (Tg2 < 0)) of
                                        true -> nil;
                                        false -> case (not (Tg1 =:= Tg2)) of
                                            true -> true;
                                            false -> case (Tg1 =:= 5) of
                                                true -> (not (K1 =:= K2));
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
xa_air_opt_h_fact_disjoint_p(F, Kind) ->
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (F =:= "fix") of
        true -> xa_air_opt_h_kind_disjoint_p("fix", K2);
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
            true -> xa_air_opt_h_kind_disjoint_p(al_nth(1, F), K2);
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
                true -> Tg = al_nth(1, F),
                case (Tg =:= 0) of
                    true -> xa_air_opt_h_kind_disjoint_p("fix", K2);
                    false -> case (Tg =:= 1) of
                        true -> xa_air_opt_h_kind_disjoint_p("pair", K2);
                        false -> case (Tg =:= 2) of
                            true -> xa_air_opt_h_kind_disjoint_p("string", K2);
                            false -> case (Tg =:= 3) of
                                true -> xa_air_opt_h_kind_disjoint_p("symbol", K2);
                                false -> case (Tg =:= 4) of
                                    true -> xa_air_opt_h_kind_disjoint_p("closure", K2);
                                    false -> case (Tg =:= 6) of
                                        true -> xa_air_opt_h_kind_disjoint_p("bigint", K2);
                                        false -> case (Tg =:= 7) of
                                            true -> xa_air_opt_h_kind_disjoint_p("nil", K2);
                                            false -> case (Tg =:= 5) of
                                                true -> case (K2 =:= "list") of
                                                    true -> true;
                                                    false -> case (K2 =:= "number") of
                                                        true -> nil;
                                                        false -> Ktg = xa_air_opt_h_kind_tag(K2),
                                                        ((Ktg >= 0) andalso (not (Ktg =:= 5)))
                                                    end
                                                end;
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
xa_air_opt_h_facts_disjoint_p(Flist, Kind) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_h_fact_disjoint_p(al_car(Flist), Kind)) of
            true -> true;
            false -> xa_air_opt_h_facts_disjoint_p(al_cdr(Flist), Kind)
        end
    end.

%% Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
xa_air_opt_h_facts_is_nil_p(Flist) ->
    (xa_air_opt_h_facts_known_tag(Flist) =:= 7).

%% Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
xa_air_opt_h_facts_non_nil_p(Flist) ->
    case xa_air_opt_list_has_eq_p(Flist, "non-nil") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Tg = xa_air_opt_h_facts_known_tag(Flist),
                ((Tg >= 0) andalso (not (Tg =:= 7)))
            end
    end.

%% Retrieves known facts for an AIR-H operand from the fact-map or directly from immediate tags.
xa_air_opt_h_op_facts(Opnd, Fm) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_opt_fmap_get(Fm, al_nth(1, Opnd));
                false -> case (Tag =:= 'imm-nil') of
                    true -> [["tag", 7]];
                    false -> case ((Tag =:= 'imm-t') orelse (Tag =:= 'imm-sym')) of
                        true -> [["kind", "symbol"]];
                        false -> nil
                    end
                end
            end
    end.

%% Seeds a block's entry fact-map with facts already annotated on its SSA block parameters.
xa_air_opt_h_seed_params(Params, Fm) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Fm;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Pf = xa_air_v_param_facts(P),
            xa_air_opt_h_seed_params(al_cdr(Params), xa_air_opt_fmap_add_list(Fm, Nm, Pf))
    end.

%% Filter unreachable predecessors only when the rank map is supplied. The CFG already deduplicates edges.
% local
xa_air_opt_h_filter_rpreds(Preds, RpoNum, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Preds),
            xa_air_opt_h_filter_rpreds(
                al_cdr(Preds),
                RpoNum,
                case al_truthy(xa_air_opt_rn_has(RpoNum, P)) of
                    true -> al_cons(P, Acc);
                    false -> Acc
                end
            )
    end.

%% The common fully reachable CFG can share its predecessor list directly.
% local
xa_air_opt_h_rpreds(Preds, RpoNum) ->
    case ((RpoNum =:= nil orelse RpoNum =:= []) orelse (Preds =:= nil orelse Preds =:= [])) of
        true -> Preds;
        false -> case al_null(al_cdr(Preds)) of
            true -> case al_truthy(xa_air_opt_rn_has(RpoNum, al_car(Preds))) of
                true -> Preds;
                false -> nil
            end;
            false -> xa_air_opt_h_filter_rpreds(Preds, RpoNum, nil)
        end
    end.

%% Checks whether every reachable predecessor has finished single-pass RPO fact propagation.
xa_air_opt_h_all_done_p(Preds, DoneM) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Preds), DoneM)) of
            true -> nil;
            false -> xa_air_opt_h_all_done_p(al_cdr(Preds), DoneM)
        end
    end.

%% Read a saved block exit or pre-catch field. An unprocessed predecessor has no snapshot.
% local
xa_air_opt_h_exit_field(Exits, Block, Field) ->
    Snapshot = maps:get(Block, Exits, nil),
    case (Snapshot =:= nil orelse Snapshot =:= []) of
        true -> nil;
        false -> al_at(Snapshot, Field)
    end.

%% Intersects exit fact-maps across all reachable predecessors of a CFG merge block.
xa_air_opt_h_inter_preds_fm(Preds, ExitM, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Acc;
        false ->
            Pf = xa_air_opt_h_exit_field(ExitM, al_car(Preds), 0),
            xa_air_opt_h_inter_preds_fm(al_cdr(Preds), ExitM, xa_air_opt_fmap_inter(Acc, Pf))
    end.

%% Intersects exit checked-value maps across all reachable predecessors so reused checks dominate the join.
xa_air_opt_h_inter_preds_chk(Preds, Exits, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Acc;
        false ->
            Pc = xa_air_opt_h_exit_field(Exits, al_car(Preds), 1),
            xa_air_opt_h_inter_preds_chk(al_cdr(Preds), Exits, xa_air_opt_fmap_inter(Acc, Pc))
    end.

%% Projects incoming branch-argument facts from one predecessor onto the target block's parameter names.
xa_air_opt_h_edge_param_facts(ArgOps, Bparams, PredFm, AccM) ->
    case ((ArgOps =:= nil orelse ArgOps =:= []) orelse (Bparams =:= nil orelse Bparams =:= [])) of
        true -> AccM;
        false ->
            Bp = al_car(Bparams),
            Bnm = xa_air_v_param_name(Bp),
            Af = xa_air_opt_h_op_facts(al_car(ArgOps), PredFm),
            xa_air_opt_h_edge_param_facts(
                al_cdr(ArgOps),
                al_cdr(Bparams),
                PredFm,
                case (Af =:= nil orelse Af =:= []) of
                    true -> AccM;
                    false -> al_put(AccM, Bnm, Af)
                end
            )
    end.

%% Intersects incoming edge-argument fact maps across multiple predecessors for each block parameter.
xa_air_opt_h_inter_param_maps(Bparams, M1, M2, Acc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> Acc;
        false ->
            Bnm = xa_air_v_param_name(al_car(Bparams)),
            Fl1 = maps:get(Bnm, M1, nil),
            Fl2 = maps:get(Bnm, M2, nil),
            case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                true -> xa_air_opt_h_inter_param_maps(al_cdr(Bparams), M1, M2, Acc);
                false ->
                    Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                    xa_air_opt_h_inter_param_maps(
                        al_cdr(Bparams),
                        M1,
                        M2,
                        case (Common =:= nil orelse Common =:= []) of
                            true -> Acc;
                            false -> al_put(Acc, Bnm, Common)
                        end
                    )
            end
    end.

%% Collects and intersects incoming branch-argument facts across all non-handler incoming edges.
xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, Cur, HasAny) ->
    case (InEdges =:= nil orelse InEdges =:= []) of
        true ->
            case al_truthy(HasAny) of
                true -> Cur;
                false -> #{}
            end;
        false ->
            Ed = al_car(InEdges),
            Pred = al_car(Ed),
            ArgOps = al_nth(1, Ed),
            HandlerP = al_nth(2, Ed),
            Pfm = xa_air_opt_h_exit_field(ExitM, Pred, 0),
            case (al_truthy(HandlerP) orelse (ArgOps =:= nil orelse ArgOps =:= [])) of
                true -> #{};
                false -> case (Pfm =:= nil orelse Pfm =:= []) of
                    true -> xa_air_opt_h_collect_in_param_facts(al_cdr(InEdges), Bparams, ExitM, Cur, HasAny);
                    false -> Pm = xa_air_opt_h_edge_param_facts(ArgOps, Bparams, Pfm, #{}),
                    case (HasAny =:= nil orelse HasAny =:= []) of
                        true -> xa_air_opt_h_collect_in_param_facts(al_cdr(InEdges), Bparams, ExitM, Pm, true);
                        false ->
                            xa_air_opt_h_collect_in_param_facts(
                                al_cdr(InEdges),
                                Bparams,
                                ExitM,
                                xa_air_opt_h_inter_param_maps(Bparams, Cur, Pm, #{}),
                                true
                            )
                    end
                end
            end
    end.

%% Installs intersected incoming edge-argument facts for a block's parameters into its entry fact-map.
xa_air_opt_h_apply_edge_pfacts(Bparams, Pm, Fm) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> Fm;
        false ->
            Bnm = xa_air_v_param_name(al_car(Bparams)),
            Fl = maps:get(Bnm, Pm, nil),
            xa_air_opt_h_apply_edge_pfacts(
                al_cdr(Bparams),
                Pm,
                case (Fl =:= nil orelse Fl =:= []) of
                    true -> Fm;
                    false -> xa_air_opt_fmap_add_list(Fm, Bnm, Fl)
                end
            )
    end.

%% Propagates (kind pair) up the h.car/h.cdr provenance chain once a child value is proven non-nil.
xa_air_opt_h_add_carcdr_parents(V, CarcdrM, Fm, Steps) ->
    case ((Steps >= 16) orelse (al_len(CarcdrM) =:= 0)) of
        true -> Fm;
        false ->
            P = maps:get(V, CarcdrM, nil),
            case (P =:= nil orelse P =:= []) of
                true -> Fm;
                false ->
                    xa_air_opt_h_add_carcdr_parents(
                        P,
                        CarcdrM,
                        xa_air_opt_fmap_add(Fm, P, ["kind", "pair"]),
                        al_wrap((Steps + 1))
                    )
            end
    end.

%% Refines a single-predecessor block's entry fact-map along the true edge of an h.is or h.null? branch,
%% records internal `non-nil` along the false edge of an h.null? branch, propagates (kind pair) up any h.car/h.cdr
%% provenance chain when a value is proven non-nil, and on the true edge of `h.eq a b` shares each operand's type
%% facts with the other.
xa_air_opt_h_branch_edge_fact(PredBlk, CurBname, CondM, CarcdrM, Fm) ->
    Term = xa_air_blk_term(PredBlk),
    case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
        true ->
            Targs = xa_air_term_args(Term),
            COp = al_nth(0, Targs),
            TRef = al_nth(1, Targs),
            FRef = al_nth(2, Targs),
            TName = xa_air_v_op_arg1(TRef),
            FName = xa_air_v_op_arg1(FRef),
            case ((xa_air_v_op_tag(COp) =:= var) andalso (not (TName =:= FName))) of
                true ->
                    Ci = maps:get(xa_air_v_op_arg1(COp), CondM, nil),
                    case (Ci =:= nil orelse Ci =:= []) of
                        true -> Fm;
                        false -> case (CurBname =:= TName) of
                            true -> case (al_car(Ci) =:= is) of
                                true -> Kf = xa_air_opt_h_kind_to_fact(al_nth(1, Ci)),
                                Vn = al_nth(2, Ci),
                                case (Kf =:= nil orelse Kf =:= []) of
                                    true -> Fm;
                                    false ->
                                        Fm1 = xa_air_opt_fmap_add(Fm, Vn, Kf),
                                        case al_truthy(xa_air_opt_h_facts_non_nil_p([Kf])) of
                                            true -> xa_air_opt_h_add_carcdr_parents(Vn, CarcdrM, Fm1, 0);
                                            false -> Fm1
                                        end
                                end;
                                false -> case (al_car(Ci) =:= null) of
                                    true -> xa_air_opt_fmap_add(Fm, al_nth(1, Ci), ["tag", 7]);
                                    false -> case (al_car(Ci) =:= eq) of
                                        true -> xa_air_opt_h_eq_edge_facts(Fm, CarcdrM, al_nth(1, Ci), al_nth(2, Ci));
                                        false -> Fm
                                    end
                                end
                            end;
                            false -> case ((CurBname =:= FName) andalso (al_car(Ci) =:= null)) of
                                true -> Vn_1 = al_nth(1, Ci),
                                Fm1_1 = xa_air_opt_fmap_add(Fm, Vn_1, "non-nil"),
                                xa_air_opt_h_add_carcdr_parents(Vn_1, CarcdrM, Fm1_1, 0);
                                false -> Fm
                            end
                        end
                    end;
                false -> Fm
            end;
        false -> Fm
    end.

%% Keeps only representation facts (fix, kind, tag, non-nil) that hold for every word identical to a value.
xa_air_opt_h_type_facts(Flist, Acc) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> Acc;
        false ->
            F = al_car(Flist),
            xa_air_opt_h_type_facts(
                al_cdr(Flist),
                case ((F =:= "fix") orelse
                    (F =:= "non-nil") orelse
                    ((is_list(F) andalso F =/= []) andalso ((al_car(F) =:= "kind") orelse (al_car(F) =:= "tag")))) of
                    true -> al_cons(F, Acc);
                    false -> Acc
                end
            )
    end.

%% True edge of `h.eq a b`: both operands are the same word, so each var operand inherits the other's representation
%% facts, and a non-nil operand proves pair sources along both operands' h.car/h.cdr provenance chains.
xa_air_opt_h_eq_edge_facts(Fm, CarcdrM, AOp, BOp) ->
    Af = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(AOp, Fm), nil),
    Bf = xa_air_opt_h_type_facts(xa_air_opt_h_op_facts(BOp, Fm), nil),
    An = case (xa_air_v_op_tag(AOp) =:= var) of
        true -> xa_air_v_op_arg1(AOp);
        false -> nil
    end,
    Bn = case (xa_air_v_op_tag(BOp) =:= var) of
        true -> xa_air_v_op_arg1(BOp);
        false -> nil
    end,
    Fm1 = case (An =:= nil orelse An =:= []) of
        true -> Fm;
        false -> xa_air_opt_fmap_add_list(Fm, An, Bf)
    end,
    Fm2 = case (Bn =:= nil orelse Bn =:= []) of
        true -> Fm1;
        false -> xa_air_opt_fmap_add_list(Fm1, Bn, Af)
    end,
    case (al_truthy(xa_air_opt_h_facts_non_nil_p(Af)) orelse al_truthy(xa_air_opt_h_facts_non_nil_p(Bf))) of
        true ->
            Fm3 = case (An =:= nil orelse An =:= []) of
                true -> Fm2;
                false -> xa_air_opt_h_add_carcdr_parents(An, CarcdrM, Fm2, 0)
            end,
            case (Bn =:= nil orelse Bn =:= []) of
                true -> Fm3;
                false -> xa_air_opt_h_add_carcdr_parents(Bn, CarcdrM, Fm3, 0)
            end;
        false -> Fm2
    end.

%% Records the branch-condition descriptor of an `h.eq` result (keyed by its own SSA name, like the h.is and h.null?
%% descriptors) so its true edge can share facts between the operands.
xa_air_opt_h_note_cond_src(CondM, Opstr, D0, Args) ->
    case (is_list(D0) andalso
        (al_len(Opstr) =:= 4) andalso
        (Opstr =:= "h.eq") andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        ((xa_air_v_op_tag(al_nth(0, Args)) =:= var) orelse (xa_air_v_op_tag(al_nth(1, Args)) =:= var))) of
        true -> al_put(CondM, D0, [eq, al_nth(0, Args), al_nth(1, Args)]);
        false -> CondM
    end.

%% Maps known call.rt runtime primitive names to their statically guaranteed return kind/fixnum fact.
xa_air_opt_h_rt_proven_fact(Rtn) ->
    case ((Rtn =:= "rt_b_f64") orelse
        (Rtn =:= "rt_b_f64_add") orelse
        (Rtn =:= "rt_b_f64_sub") orelse
        (Rtn =:= "rt_b_f64_mul") orelse
        (Rtn =:= "rt_b_f64_div") orelse
        (Rtn =:= "rt_b_f64_sqrt") orelse
        (Rtn =:= "rt_f64_box") orelse
        (Rtn =:= "rt_b_f64_vec_ref") orelse
        (Rtn =:= "rt_b_f64_vec_sum") orelse
        (Rtn =:= "rt_b_f64_vec_dot")) of
        true -> ["kind", "f64"];
        false -> case ((Rtn =:= "rt_b_f64_to_str") orelse
            (Rtn =:= "rt_b_number_to_string") orelse
            (Rtn =:= "rt_b_substring") orelse
            (Rtn =:= "rt_b_str") orelse
            (Rtn =:= "rt_b_string_downcase") orelse
            (Rtn =:= "rt_b_string_append") orelse
            (Rtn =:= "rt_str_append2") orelse
            (Rtn =:= "rt_b_symbol_to_string") orelse
            (Rtn =:= "rt_b_string_ref") orelse
            (Rtn =:= "rt_b_string_join") orelse
            (Rtn =:= "rt_b_slice_to_string") orelse
            (Rtn =:= "rt_b_format_sexp") orelse
            (Rtn =:= "rt_b_sha256") orelse
            (Rtn =:= "rt_str_range_to_str") orelse
            (Rtn =:= "rt_b_mmap_file") orelse
            (Rtn =:= "rt_b_read_file") orelse
            (Rtn =:= "rt_b_bytes_concat")) of
            true -> ["kind", "string"];
            false -> case ((Rtn =:= "rt_b_string_length") orelse
                (Rtn =:= "rt_b_vec_len") orelse
                (Rtn =:= "rt_b_char_code") orelse
                (Rtn =:= "rt_b_char_code_at") orelse
                (Rtn =:= "rt_b_map_len") orelse
                (Rtn =:= "rt_b_f64_vec_len") orelse
                (Rtn =:= "rt_b_len") orelse
                (Rtn =:= "rt_b_length") orelse
                (Rtn =:= "rt_b_string_find") orelse
                (Rtn =:= "rt_b_bytes_skip_ws") orelse
                (Rtn =:= "rt_b_bytes_scan_atom") orelse
                (Rtn =:= "rt_b_bytes_find_byte") orelse
                (Rtn =:= "rt_b_bytes_u32_at")) of
                true -> "fix";
                false -> case ((Rtn =:= "rt_b_make_map") orelse
                    (Rtn =:= "rt_b_map_put") orelse
                    (Rtn =:= "rt_fbip_map_put") orelse
                    (Rtn =:= "rt_b_map_from_pairs") orelse
                    (Rtn =:= "rt_b_map_merge") orelse
                    (Rtn =:= "rt_b_map_del")) of
                    true -> ["kind", "map"];
                    false -> case ((Rtn =:= "rt_b_sym") orelse
                        (Rtn =:= "rt_b_string_to_symbol") orelse
                        (Rtn =:= "rt_str_range_to_sym") orelse
                        (Rtn =:= "rt_intern_buf_ptr") orelse
                        (Rtn =:= "rt_intern_buf")) of
                        true -> ["kind", "symbol"];
                        false -> case ((Rtn =:= "rt_b_f64_vec_from_list") orelse
                            (Rtn =:= "rt_b_f64_vec_set") orelse
                            (Rtn =:= "rt_fbip_f64_vec_set") orelse
                            (Rtn =:= "rt_b_f64_vec_add") orelse
                            (Rtn =:= "rt_b_f64_vec_mul") orelse
                            (Rtn =:= "rt_b_f64_vec_scale") orelse
                            (Rtn =:= "rt_b_f64_vec_axpy") orelse
                            (Rtn =:= "rt_fbip_f64_vec_axpy")) of
                            true -> ["kind", "f64-vec"];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Derives the proven output kind/fixnum/tag fact of an AIR-H defining instruction via prefix-char dispatch.
xa_air_opt_h_def_proven_fact(Opstr, Args) ->
    case (al_len(Opstr) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Opstr, 0),
            C2 = al_at(Opstr, 2),
            case (C0 =:= 99) of
                true -> case ((Opstr =:= "call.rt") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym')) of
                    true -> xa_air_opt_h_rt_proven_fact(al_str(xa_air_v_op_arg1(al_nth(0, Args))));
                    false -> nil
                end;
                false -> case (not (C0 =:= 104)) of
                    true -> nil;
                    false -> case (C2 =:= 99) of
                        true -> case (Opstr =:= "h.const") of
                            true -> A0 = al_nth(0, Args),
                            case ((xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                                al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(A0)))) of
                                true -> "fix";
                                false -> case (xa_air_v_op_tag(A0) =:= 'imm-nil') of
                                    true -> ["tag", 7];
                                    false -> case ((xa_air_v_op_tag(A0) =:= 'imm-t') orelse (xa_air_v_op_tag(A0) =:= 'imm-sym')) of
                                        true -> ["kind", "symbol"];
                                        false -> nil
                                    end
                                end
                            end;
                            false -> case (Opstr =:= "h.cons") of
                                true -> ["kind", "pair"];
                                false -> case (Opstr =:= "h.clo.new") of
                                    true -> ["kind", "closure"];
                                    false -> case (Opstr =:= "h.check") of
                                        true -> xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(al_nth(0, Args)));
                                        false -> nil
                                    end
                                end
                            end
                        end;
                        false -> case (C2 =:= 102) of
                            true -> case (Opstr =:= "h.f64.box") of
                                true -> ["kind", "f64"];
                                false -> case ((Opstr =:= "h.fx.add") orelse
                                    (Opstr =:= "h.fx.sub") orelse
                                    (Opstr =:= "h.fx.mul") orelse
                                    (Opstr =:= "h.fx.div") orelse
                                    (Opstr =:= "h.fx.mod") orelse
                                    (Opstr =:= "h.fx.and") orelse
                                    (Opstr =:= "h.fx.or") orelse
                                    (Opstr =:= "h.fx.xor") orelse
                                    (Opstr =:= "h.fx.shl") orelse
                                    (Opstr =:= "h.fx.shr")) of
                                    true -> "fix";
                                    false -> nil
                                end
                            end;
                            false -> case (C2 =:= 109) of
                                true -> case ((Opstr =:= "h.map.put") orelse (Opstr =:= "h.map.put.reuse")) of
                                    true -> ["kind", "map"];
                                    false -> nil
                                end;
                                false -> case (C2 =:= 114) of
                                    true -> case (Opstr =:= "h.refine") of
                                        true -> xa_air_v_op_arg1(al_nth(1, Args));
                                        false -> nil
                                    end;
                                    false -> case (C2 =:= 115) of
                                        true -> case (Opstr =:= "h.str.cat") of
                                            true -> ["kind", "string"];
                                            false -> case ((Opstr =:= "h.str.len") orelse (Opstr =:= "h.str.byte")) of
                                                true -> "fix";
                                                false -> nil
                                            end
                                        end;
                                        false -> case (C2 =:= 118) of
                                            true -> case (Opstr =:= "h.vec.len") of
                                                true -> "fix";
                                                false -> case ((Opstr =:= "h.vec.new") orelse (Opstr =:= "h.vec.set") orelse (Opstr =:= "h.vec.set.reuse")) of
                                                    true -> ["kind", "vec"];
                                                    false -> nil
                                                end
                                            end;
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Builds the composite "var::kind" key used to remember dominating h.check outputs for copy reuse.
xa_air_opt_h_chk_key(Vn, Kind) ->
    xa_cat3(Vn, "::", Kind).

%% Materializes a folded AIR-H b1 constant as (h.eq nil nil) for true or (h.eq nil t) for false.
xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, TruthP) ->
    Rhs = case al_truthy(TruthP) of
        true -> [['imm-nil'], ['imm-nil']];
        false -> [['imm-nil'], ['imm-t']]
    end,
    xa_air_mk_inst(Dsts, "h.eq", Rhs, nil, Src, Attrs).

%% Extracts a known 61-bit fixnum constant from an 'imm-i operand or the propagated constant-int map.
xa_air_opt_h_op_int_const(Opnd, CintM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false -> case (al_car(Opnd) =:= 'imm-i') of
            true -> V = al_nth(1, Opnd),
            case (is_number(V) andalso (not is_float(V)) andalso al_truthy(xa_air_l_fixnum_fits(V))) of
                true -> al_cons(true, V);
                false -> nil
            end;
            false -> case (al_car(Opnd) =:= var) of
                true -> xa_air_opt_pmap_get(CintM, al_nth(1, Opnd));
                false -> nil
            end
        end
    end.

%% Checks whether an operand is a constant integer in [-2^20, 2^20] for overflow-free shr1 addition proofs.
xa_air_opt_h_op_small_const_p(Opnd, CintM) ->
    C = xa_air_opt_h_op_int_const(Opnd, CintM),
    ((not (C =:= nil orelse C =:= [])) andalso
        (al_cdr(C) >= -1048576) andalso
        (al_cdr(C) =< 1048576)).

%% Checks whether a 'var operand is known to come from a fixnum right-shift by 1..60 bits.
xa_air_opt_h_op_shr1_p(Opnd, Shr1M) ->
    case (xa_air_v_op_tag(Opnd) =:= var) of
        true ->
            xa_air_opt_pmap_has_p(Shr1M, xa_air_v_op_arg1(Opnd));
        false -> nil
    end.

%% Intersects two string-keyed maps, retaining only keys present in both with equal values.
xa_air_opt_h_inter_sb_loop(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            H1 = xa_sb_get(K, M1),
            H2 = xa_sb_get(K, M2),
            case ((not (H1 =:= nil orelse H1 =:= [])) andalso
                (not (H2 =:= nil orelse H2 =:= [])) andalso
                (al_cdr(H1) =:= al_cdr(H2))) of
                true -> xa_air_opt_h_inter_sb_loop(al_cdr(Keys), M1, M2, al_put(Acc, K, al_cdr(H1)));
                false -> xa_air_opt_h_inter_sb_loop(al_cdr(Keys), M1, M2, Acc)
            end
    end.

%% Intersects two metadata maps (cint-m or shr1-m) at a CFG join, bailing out above xa-air-opt-join-limit.
xa_air_opt_h_inter_sb(M1, M2) ->
    case ((al_len(M1) =:= 0) orelse
        (al_len(M2) =:= 0) orelse
        (al_len(M1) > xa_air_opt_join_limit()) orelse
        (al_len(M2) > xa_air_opt_join_limit())) of
        true -> #{};
        false -> xa_air_opt_h_inter_sb_loop(maps:keys(M1), M1, M2, #{})
    end.

%% Intersects (cint-m . shr1-m) fixnum-range metadata pairs across all reachable predecessors.
xa_air_opt_h_inter_preds_meta(Rpreds, Exits, Cur) ->
    case (Rpreds =:= nil orelse Rpreds =:= []) of
        true -> Cur;
        false ->
            Pm = xa_air_opt_h_exit_field(Exits, al_car(Rpreds), 2),
            case (Pm =:= nil orelse Pm =:= []) of
                true -> al_cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty());
                false ->
                    xa_air_opt_h_inter_preds_meta(
                        al_cdr(Rpreds),
                        Exits,
                        al_cons(xa_air_opt_pmap_inter(al_car(Cur), al_car(Pm)), xa_air_opt_pmap_inter(al_cdr(Cur), al_cdr(Pm)))
                    )
            end
    end.

%% Intra-block AIR-H fact propagation: elides redundant h.check, folds h.is/h.null? (recording each folded test as
%% ('k truth) in cond-m, so the block loop can tell which branch edges are dead), proves shr1+small-const fixnum ops,
%% tracks h.car/h.cdr provenance, and snapshots pre-h.catch.enter facts.
% local
% -spec xa_air_opt_h_facts_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_h_facts_insts(Insts, I, N, Fm, ChkM, CondM, CarcdrM, CintM, Shr1M, Subst, PreFm, PreChk, HasCe, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Fm,
                ChkM,
                CondM,
                CintM,
                Shr1M,
                Subst,
                Chg,
                PreFm,
                PreChk,
                HasCe,
                CarcdrM
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins0 = case (al_len(Subst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, Subst)
            end,
            SubChg = (not (Ins0 =:= Orig)),
            Ia = case (is_list(Ins0) andalso Ins0 =/= []) of
                true -> al_cdr(Ins0);
                false -> nil
            end,
            Dsts = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_car(Ia);
                false -> nil
            end,
            Ib = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_cdr(Ia);
                false -> nil
            end,
            Op = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_car(Ib);
                false -> nil
            end,
            Ic = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_cdr(Ib);
                false -> nil
            end,
            Args = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_car(Ic);
                false -> nil
            end,
            Id = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_cdr(Ic);
                false -> nil
            end,
            Facts0 = case (is_list(Id) andalso Id =/= []) of
                true -> al_car(Id);
                false -> nil
            end,
            Ie = case (is_list(Id) andalso Id =/= []) of
                true -> al_cdr(Id);
                false -> nil
            end,
            Isrc = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_car(Ie);
                false -> nil
            end,
            Ig = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_cdr(Ie);
                false -> nil
            end,
            Attrs = case (is_list(Ig) andalso Ig =/= []) of
                true -> al_car(Ig);
                false -> nil
            end,
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            IsCe = ((HasCe =:= nil orelse HasCe =:= []) andalso (Opstr =:= "h.catch.enter")),
            NpreFm = case al_truthy(IsCe) of
                true -> Fm;
                false -> PreFm
            end,
            NpreChk = case al_truthy(IsCe) of
                true -> ChkM;
                false -> PreChk
            end,
            NhasCe = case HasCe of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> IsCe end,
            case ((Opstr =:= "h.check") andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args))) of
                true -> Kind = xa_air_v_op_arg1(al_nth(0, Args)),
                XOp = al_nth(1, Args),
                Xf = xa_air_opt_h_op_facts(XOp, Fm),
                CanElide = case al_truthy(xa_air_opt_h_facts_satisfy_p(Xf, Kind)) of
                    true ->
                        (not al_truthy(xa_air_opt_tags_has_p(Facts0, "unique")));
                    false -> nil
                end,
                case al_truthy(CanElide) of
                    true ->
                        case (xa_air_v_op_tag(XOp) =:= var) of
                            true ->
                                Xnm = xa_air_v_op_arg1(XOp),
                                Chkh = xa_air_opt_fmap_get(ChkM, xa_air_opt_h_chk_key(Xnm, Kind)),
                                Rep = case (Chkh =:= nil orelse Chkh =:= []) of
                                    true -> Xnm;
                                    false -> al_car(Chkh)
                                end,
                                Nsubst = al_put(Subst, D0, [var, Rep]),
                                xa_air_opt_h_facts_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Fm,
                                    ChkM,
                                    CondM,
                                    CarcdrM,
                                    CintM,
                                    Shr1M,
                                    Nsubst,
                                    NpreFm,
                                    NpreChk,
                                    NhasCe,
                                    case al_truthy(Chg) of
                                        true -> Acc;
                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                    end,
                                    true
                                );
                            false ->
                                Kf = xa_air_opt_h_kind_to_fact(Kind),
                                Nfacts = case (Kf =:= nil orelse Kf =:= []) of
                                    true -> Facts0;
                                    false -> xa_air_opt_facts_add(Facts0, Kf)
                                end,
                                Nins = xa_air_mk_inst(Dsts, "h.const", [XOp], Nfacts, Isrc, Attrs),
                                Nfm = xa_air_opt_fmap_add_list(Fm, D0, Nfacts),
                                xa_air_opt_h_facts_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Nfm,
                                    ChkM,
                                    CondM,
                                    CarcdrM,
                                    CintM,
                                    Shr1M,
                                    Subst,
                                    NpreFm,
                                    NpreChk,
                                    NhasCe,
                                    xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                                    true
                                )
                        end;
                    false ->
                        Kf_1 = xa_air_opt_h_kind_to_fact(Kind),
                        Nfacts_1 = case (Kf_1 =:= nil orelse Kf_1 =:= []) of
                            true -> Facts0;
                            false -> xa_air_opt_facts_add(Facts0, Kf_1)
                        end,
                        Fchg = (not (Nfacts_1 =:= Facts0)),
                        Nins_1 = case al_truthy(Fchg) of
                            true -> xa_air_mk_inst(Dsts, Op, Args, Nfacts_1, Isrc, Attrs);
                            false -> Ins0
                        end,
                        Fm1 = xa_air_opt_fmap_add_list(Fm, D0, Nfacts_1),
                        Xvar = case (xa_air_v_op_tag(XOp) =:= var) of
                            true -> xa_air_v_op_arg1(XOp);
                            false -> nil
                        end,
                        Fm2 = case (is_list(Xvar) andalso (not (Kf_1 =:= nil orelse Kf_1 =:= []))) of
                            true ->
                                Fm2a = xa_air_opt_fmap_add(Fm1, Xvar, Kf_1),
                                case al_truthy(xa_air_opt_h_facts_non_nil_p([Kf_1])) of
                                    true -> xa_air_opt_h_add_carcdr_parents(Xvar, CarcdrM, Fm2a, 0);
                                    false -> Fm2a
                                end;
                            false -> Fm1
                        end,
                        Nchk = case is_list(Xvar) of
                            true -> xa_air_opt_fmap_put_once(ChkM, xa_air_opt_h_chk_key(Xvar, Kind), [D0]);
                            false -> ChkM
                        end,
                        xa_air_opt_h_facts_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Fm2,
                            Nchk,
                            CondM,
                            CarcdrM,
                            CintM,
                            Shr1M,
                            Subst,
                            NpreFm,
                            NpreChk,
                            NhasCe,
                            xa_air_opt_l_sr_acc(
                                Insts,
                                I,
                                Nins_1,
                                Acc,
                                Chg,
                                case SubChg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Fchg end
                            ),
                            case Chg of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case SubChg of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Fchg end
                            end
                        )
                end;
                false -> case ((Opstr =:= "h.is") andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args))) of
                    true -> Kind_1 = xa_air_v_op_arg1(al_nth(0, Args)),
                    XOp_1 = al_nth(1, Args),
                    Xf_1 = xa_air_opt_h_op_facts(XOp_1, Fm),
                    case al_truthy(xa_air_opt_h_facts_satisfy_p(Xf_1, Kind_1)) of
                        true -> Nins_2 = xa_air_opt_h_b1_fold_inst(Dsts, Isrc, Attrs, true),
                        xa_air_opt_h_facts_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Fm,
                            ChkM,
                            al_put(CondM, D0, [k, true]),
                            CarcdrM,
                            CintM,
                            Shr1M,
                            Subst,
                            NpreFm,
                            NpreChk,
                            NhasCe,
                            xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                            true
                        );
                        false -> case al_truthy(xa_air_opt_h_facts_disjoint_p(Xf_1, Kind_1)) of
                            true -> Nins_3 = xa_air_opt_h_b1_fold_inst(Dsts, Isrc, Attrs, nil),
                            xa_air_opt_h_facts_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Fm,
                                ChkM,
                                al_put(CondM, D0, [k, nil]),
                                CarcdrM,
                                CintM,
                                Shr1M,
                                Subst,
                                NpreFm,
                                NpreChk,
                                NhasCe,
                                xa_air_opt_l_sr_acc(Insts, I, Nins_3, Acc, Chg, true),
                                true
                            );
                            false -> Ncond = case (xa_air_v_op_tag(XOp_1) =:= var) of
                                true -> al_put(CondM, D0, [is, Kind_1, xa_air_v_op_arg1(XOp_1)]);
                                false -> CondM
                            end,
                            xa_air_opt_h_facts_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Fm,
                                ChkM,
                                Ncond,
                                CarcdrM,
                                CintM,
                                Shr1M,
                                Subst,
                                NpreFm,
                                NpreChk,
                                NhasCe,
                                xa_air_opt_l_sr_acc(Insts, I, Ins0, Acc, Chg, SubChg),
                                case Chg of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> SubChg end
                            )
                        end
                    end;
                    false -> case ((Opstr =:= "h.null?") andalso
                        (is_list(Dsts) andalso Dsts =/= []) andalso
                        (is_list(Args) andalso Args =/= [])) of
                        true -> XOp_2 = al_nth(0, Args),
                        Xf_2 = xa_air_opt_h_op_facts(XOp_2, Fm),
                        case al_truthy(xa_air_opt_h_facts_is_nil_p(Xf_2)) of
                            true -> Nins_4 = xa_air_opt_h_b1_fold_inst(Dsts, Isrc, Attrs, true),
                            xa_air_opt_h_facts_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Fm,
                                ChkM,
                                al_put(CondM, D0, [k, true]),
                                CarcdrM,
                                CintM,
                                Shr1M,
                                Subst,
                                NpreFm,
                                NpreChk,
                                NhasCe,
                                xa_air_opt_l_sr_acc(Insts, I, Nins_4, Acc, Chg, true),
                                true
                            );
                            false -> case al_truthy(xa_air_opt_h_facts_non_nil_p(Xf_2)) of
                                true -> Nins_5 = xa_air_opt_h_b1_fold_inst(Dsts, Isrc, Attrs, nil),
                                xa_air_opt_h_facts_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Fm,
                                    ChkM,
                                    al_put(CondM, D0, [k, nil]),
                                    CarcdrM,
                                    CintM,
                                    Shr1M,
                                    Subst,
                                    NpreFm,
                                    NpreChk,
                                    NhasCe,
                                    xa_air_opt_l_sr_acc(Insts, I, Nins_5, Acc, Chg, true),
                                    true
                                );
                                false -> Ncond_1 = case (xa_air_v_op_tag(XOp_2) =:= var) of
                                    true -> al_put(CondM, D0, [null, xa_air_v_op_arg1(XOp_2)]);
                                    false -> CondM
                                end,
                                xa_air_opt_h_facts_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Fm,
                                    ChkM,
                                    Ncond_1,
                                    CarcdrM,
                                    CintM,
                                    Shr1M,
                                    Subst,
                                    NpreFm,
                                    NpreChk,
                                    NhasCe,
                                    xa_air_opt_l_sr_acc(Insts, I, Ins0, Acc, Chg, SubChg),
                                    case Chg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> SubChg end
                                )
                            end
                        end;
                        false -> SingleDst = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
                        Pf0 = case al_truthy(SingleDst) of
                            true -> xa_air_opt_h_def_proven_fact(Opstr, Args);
                            false -> nil
                        end,
                        Pf = case ((Pf0 =:= nil orelse Pf0 =:= []) andalso
                            al_truthy(SingleDst) andalso
                            ((Opstr =:= "h.add") orelse (Opstr =:= "h.sub")) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args))) of
                            true ->
                                A0 = al_nth(0, Args),
                                A1 = al_nth(1, Args),
                                case ((al_truthy(xa_air_opt_h_op_small_const_p(A0, CintM)) andalso
                                        al_truthy(xa_air_opt_h_op_shr1_p(A1, Shr1M))) orelse
                                    (al_truthy(xa_air_opt_h_op_small_const_p(A1, CintM)) andalso
                                        al_truthy(xa_air_opt_h_op_shr1_p(A0, Shr1M)))) of
                                    true -> "fix";
                                    false -> nil
                                end;
                            false -> Pf0
                        end,
                        Nfacts_2 = case (Pf =:= nil orelse Pf =:= []) of
                            true -> Facts0;
                            false -> xa_air_opt_facts_add(Facts0, Pf)
                        end,
                        Er = xa_air_opt_h_enrich_consumer(Opstr, Args, Attrs, Fm),
                        Nattrs = case (Er =:= nil orelse Er =:= []) of
                            true -> Attrs;
                            false -> al_car(Er)
                        end,
                        PostFact = al_cdr(Er),
                        Fchg_1 = ((not (Nfacts_2 =:= Facts0)) orelse (not (Nattrs =:= Attrs))),
                        Nins_6 = case al_truthy(Fchg_1) of
                            true -> xa_air_mk_inst(Dsts, Op, Args, Nfacts_2, Isrc, Nattrs);
                            false -> Ins0
                        end,
                        Fm1_1 = case is_list(D0) of
                            true -> xa_air_opt_fmap_add_list(Fm, D0, Nfacts_2);
                            false -> Fm
                        end,
                        Fm1p = case (PostFact =:= nil orelse PostFact =:= []) of
                            true -> Fm1_1;
                            false ->
                                V = al_car(PostFact),
                                K = al_cdr(PostFact),
                                F = xa_air_opt_fmap_add(Fm1_1, V, ["kind", K]),
                                case (K =:= "pair") of
                                    true -> xa_air_opt_h_add_carcdr_parents(V, CarcdrM, F, 0);
                                    false -> F
                                end
                        end,
                        Nfm_1 = case ((Opstr =:= "h.refine") andalso
                            is_list(D0) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                            true -> xa_air_opt_fmap_add_list(Fm1p, D0, xa_air_opt_fmap_get(Fm1p, xa_air_v_op_arg1(al_car(Args))));
                            false -> Fm1p
                        end,
                        IsAexit = (Opstr =:= "h.arena.exit"),
                        Nchk_1 = case al_truthy(IsAexit) of
                            true -> xa_air_opt_fmap_empty();
                            false -> ChkM
                        end,
                        NpreChk2 = case (al_truthy(IsAexit) andalso al_truthy(NhasCe)) of
                            true -> xa_air_opt_fmap_empty();
                            false -> NpreChk
                        end,
                        Ncarcdr = case al_truthy(IsAexit) of
                            true -> #{};
                            false -> case (al_truthy(SingleDst) andalso
                                is_list(D0) andalso
                                ((Opstr =:= "h.car") orelse (Opstr =:= "h.cdr")) andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                (xa_air_v_op_tag(al_nth(0, Args)) =:= var)) of
                                true -> al_put(CarcdrM, D0, xa_air_v_op_arg1(al_nth(0, Args)));
                                false -> case (al_truthy(SingleDst) andalso
                                    is_list(D0) andalso
                                    (Opstr =:= "h.refine") andalso
                                    (is_list(Args) andalso Args =/= []) andalso
                                    (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                                    true -> P = maps:get(xa_air_v_op_arg1(al_car(Args)), CarcdrM, nil),
                                    case (P =:= nil orelse P =:= []) of
                                        true -> CarcdrM;
                                        false -> al_put(CarcdrM, D0, P)
                                    end;
                                    false -> CarcdrM
                                end
                            end
                        end,
                        Ncint = case (is_list(D0) andalso (Opstr =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
                            true ->
                                C0 = xa_air_opt_h_op_int_const(al_nth(0, Args), CintM),
                                case (C0 =:= nil orelse C0 =:= []) of
                                    true -> CintM;
                                    false -> xa_air_opt_pmap_put(CintM, D0, al_cdr(C0))
                                end;
                            false -> CintM
                        end,
                        Nshr1 = case (is_list(D0) andalso
                            (Opstr =:= "h.fx.shr") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args))) of
                            true -> Sh = xa_air_opt_h_op_int_const(al_nth(1, Args), CintM),
                            case ((not (Sh =:= nil orelse Sh =:= [])) andalso (al_cdr(Sh) >= 1) andalso (al_cdr(Sh) =< 60)) of
                                true -> xa_air_opt_pmap_put(Shr1M, D0, true);
                                false -> Shr1M
                            end;
                            false -> case ((Opstr =:= "h.refine") andalso
                                is_list(D0) andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_truthy(xa_air_opt_h_op_shr1_p(al_car(Args), Shr1M))) of
                                true -> xa_air_opt_pmap_put(Shr1M, D0, true);
                                false -> Shr1M
                            end
                        end,
                        xa_air_opt_h_facts_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Nfm_1,
                            Nchk_1,
                            xa_air_opt_h_note_cond_src(CondM, Opstr, D0, Args),
                            Ncarcdr,
                            Ncint,
                            Nshr1,
                            Subst,
                            NpreFm,
                            NpreChk2,
                            NhasCe,
                            xa_air_opt_l_sr_acc(
                                Insts,
                                I,
                                Nins_6,
                                Acc,
                                Chg,
                                case SubChg of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> Fchg_1 end
                            ),
                            case Chg of
                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                _ ->
                                    case SubChg of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> Fchg_1 end
                            end
                        )
                    end
                end
            end
    end.

%% Checks whether an AIR-H opcode consumes two fixnum-fast-path operands (for k0/k1 fixnum attribute hints).
xa_air_opt_h_fix2_op_p(Opstr) ->
    case ((al_len(Opstr) < 3) orelse (not (al_at(Opstr, 0) =:= 104))) of
        true -> nil;
        false ->
            C2 = al_at(Opstr, 2),
            case (C2 =:= 102) of
                true -> ((Opstr =:= "h.fx.add") orelse
                    (Opstr =:= "h.fx.sub") orelse
                    (Opstr =:= "h.fx.mul") orelse
                    (Opstr =:= "h.fx.div") orelse
                    (Opstr =:= "h.fx.mod") orelse
                    (Opstr =:= "h.fx.and") orelse
                    (Opstr =:= "h.fx.or") orelse
                    (Opstr =:= "h.fx.xor") orelse
                    (Opstr =:= "h.fx.shl") orelse
                    (Opstr =:= "h.fx.shr") orelse
                    (Opstr =:= "h.fx.eq") orelse
                    (Opstr =:= "h.fx.lt") orelse
                    (Opstr =:= "h.fx.le") orelse
                    (Opstr =:= "h.fx.gt") orelse
                    (Opstr =:= "h.fx.ge"));
                false -> case (C2 =:= 97) of
                    true -> (Opstr =:= "h.add");
                    false -> case (C2 =:= 100) of
                        true -> (Opstr =:= "h.div");
                        false -> case (C2 =:= 103) of
                            true -> ((Opstr =:= "h.gt") orelse (Opstr =:= "h.ge"));
                            false -> case (C2 =:= 108) of
                                true -> ((Opstr =:= "h.lt") orelse (Opstr =:= "h.le"));
                                false -> case (C2 =:= 109) of
                                    true -> ((Opstr =:= "h.mul") orelse (Opstr =:= "h.mod"));
                                    false -> case (C2 =:= 110) of
                                        true -> (Opstr =:= "h.num.eq");
                                        false -> case (C2 =:= 115) of
                                            true -> (Opstr =:= "h.sub");
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Attaches flow-sensitive operand-kind attributes (`k0`/`k1`/`k2`/`non-nil`) from `fm` onto H-level
%% consumer instructions so H-to-L lowering elides redundant tag checks; returns `(attrs . (var . kind))`,
%% or nil to keep the existing attributes. The optional fact holds only after normal completion.
xa_air_opt_h_enrich_consumer(Opstr, Args, Attrs, Fm) ->
    case ((Args =:= nil orelse Args =:= []) orelse (al_len(Opstr) < 3)) of
        true -> nil;
        false ->
            C0 = al_at(Opstr, 0),
            C2 = al_at(Opstr, 2),
            case (C0 =:= 99) of
                true -> case ((Opstr =:= "call.rt") andalso
                    (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym') andalso
                    al_pairp(al_cdr(Args))) of
                    true ->
                        Rtn = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                        case ((Rtn =:= "rt_b_len") orelse (Rtn =:= "rt_b_at")) of
                            true -> F1 = xa_air_opt_h_op_facts(al_nth(1, Args), Fm),
                            A1 = case al_truthy(xa_air_opt_h_facts_satisfy_p(F1, "string")) of
                                true -> xa_air_opt_attrs_set(Attrs, "k1", "string");
                                false -> case al_truthy(xa_air_opt_h_facts_satisfy_p(F1, "vec")) of
                                    true -> xa_air_opt_attrs_set(Attrs, "k1", "vec");
                                    false -> Attrs
                                end
                            end,
                            A2 = case ((Rtn =:= "rt_b_at") andalso
                                al_pairp(al_cdr(al_cdr(Args))) andalso
                                al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(2, Args), Fm), "fix"))) of
                                true -> xa_air_opt_attrs_set(A1, "k2", "fix");
                                false -> A1
                            end,
                            [A2];
                            false -> case ((Rtn =:= "rt_b_f64") orelse (Rtn =:= "rt_b_f64_to_str")) of
                                true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                    true -> [xa_air_opt_attrs_set(Attrs, "k1", "fix")];
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end;
                    false -> nil
                end;
                false -> case (not (C0 =:= 104)) of
                    true -> nil;
                    false -> case (C2 =:= 99) of
                        true -> case ((Opstr =:= "h.car") orelse (Opstr =:= "h.cdr")) of
                            true ->
                                A0 = al_car(Args),
                                F0 = xa_air_opt_h_op_facts(A0, Fm),
                                V = case (xa_air_v_op_tag(A0) =:= var) of
                                    true -> xa_air_v_op_arg1(A0);
                                    false -> nil
                                end,
                                case al_truthy(xa_air_opt_h_facts_satisfy_p(F0, "pair")) of
                                    true -> [xa_air_opt_attrs_set(Attrs, "k0", "pair")];
                                    false -> case al_truthy(xa_air_opt_h_facts_non_nil_p(F0)) of
                                        true -> al_cons(xa_air_opt_attrs_set(Attrs, "non-nil", true), case (V =:= nil orelse V =:= []) of
    true -> nil;
    false -> al_cons(V, "pair")
end);
                                        false -> case al_truthy(xa_air_opt_h_facts_satisfy_p(F0, "list")) of
                                            true -> [xa_air_opt_attrs_set(Attrs, "k0", "list")];
                                            false -> case (V =:= nil orelse V =:= []) of
                                                true -> nil;
                                                false -> [Attrs | al_cons(V, "list")]
                                            end
                                        end
                                    end
                                end;
                            false -> nil
                        end;
                        false -> case (C2 =:= 118) of
                            true -> case (Opstr =:= "h.vec.len") of
                                true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "vec")) of
                                    true -> [xa_air_opt_attrs_set(Attrs, "k0", "vec")];
                                    false -> nil
                                end;
                                false -> case ((Opstr =:= "h.vec.ref") andalso al_pairp(al_cdr(Args))) of
                                    true -> A1_1 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "vec")) of
                                        true -> xa_air_opt_attrs_set(Attrs, "k0", "vec");
                                        false -> Attrs
                                    end,
                                    A2_1 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                        true -> xa_air_opt_attrs_set(A1_1, "k1", "fix");
                                        false -> A1_1
                                    end,
                                    [A2_1];
                                    false -> nil
                                end
                            end;
                            false -> case (C2 =:= 115) of
                                true -> case (Opstr =:= "h.str.len") of
                                    true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "string")) of
                                        true -> [xa_air_opt_attrs_set(Attrs, "k0", "string")];
                                        false -> nil
                                    end;
                                    false -> case ((Opstr =:= "h.str.byte") andalso al_pairp(al_cdr(Args))) of
                                        true -> A1_2 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "string")) of
                                            true -> xa_air_opt_attrs_set(Attrs, "k0", "string");
                                            false -> Attrs
                                        end,
                                        A2_2 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                            true -> xa_air_opt_attrs_set(A1_2, "k1", "fix");
                                            false -> A1_2
                                        end,
                                        [A2_2];
                                        false -> case ((Opstr =:= "h.sub") andalso al_pairp(al_cdr(Args))) of
                                            true -> A1_3 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(Attrs, "k0", "fix");
                                                false -> Attrs
                                            end,
                                            A2_3 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(A1_3, "k1", "fix");
                                                false -> A1_3
                                            end,
                                            [A2_3];
                                            false -> nil
                                        end
                                    end
                                end;
                                false -> case (C2 =:= 109) of
                                    true -> case ((Opstr =:= "h.map.get") andalso al_pairp(al_cdr(Args))) of
                                        true -> A1_4 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "map")) of
                                            true -> xa_air_opt_attrs_set(Attrs, "k0", "map");
                                            false -> Attrs
                                        end,
                                        A2_4 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "symbol")) of
                                            true -> xa_air_opt_attrs_set(A1_4, "k1", "symbol");
                                            false -> A1_4
                                        end,
                                        [A2_4];
                                        false -> case (((Opstr =:= "h.mul") orelse (Opstr =:= "h.mod")) andalso al_pairp(al_cdr(Args))) of
                                            true -> A1_5 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(Attrs, "k0", "fix");
                                                false -> Attrs
                                            end,
                                            A2_5 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(A1_5, "k1", "fix");
                                                false -> A1_5
                                            end,
                                            [A2_5];
                                            false -> nil
                                        end
                                    end;
                                    false -> case ((C2 =:= 102) andalso (Opstr =:= "h.f64.unbox")) of
                                        true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "f64")) of
                                            true -> [xa_air_opt_attrs_set(Attrs, "k0", "f64")];
                                            false -> nil
                                        end;
                                        false -> case (al_pairp(al_cdr(Args)) andalso al_truthy(xa_air_opt_h_fix2_op_p(Opstr))) of
                                            true -> A1_6 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(Attrs, "k0", "fix");
                                                false -> Attrs
                                            end,
                                            A2_6 = case al_truthy(xa_air_opt_h_facts_satisfy_p(xa_air_opt_h_op_facts(al_nth(1, Args), Fm), "fix")) of
                                                true -> xa_air_opt_attrs_set(A1_6, "k1", "fix");
                                                false -> A1_6
                                            end,
                                            [A2_6];
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Filters an internal fact list down to verifier-legal AIR facts (`"fix"` and `(kind K)`), dropping internal markers.
xa_air_opt_h_filter_ir_facts(Flist, Acc) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Flist),
            case ((F =:= "fix") orelse
                ((is_list(F) andalso F =/= []) andalso
                    (al_car(F) =:= "kind") andalso
                    al_pairp(al_cdr(F)) andalso
                    is_list(al_nth(1, F)) andalso
                    (not al_null(xa_air_kind_info(al_nth(1, F)))))) of
                true -> xa_air_opt_h_filter_ir_facts(al_cdr(Flist), al_cons(F, Acc));
                false -> xa_air_opt_h_filter_ir_facts(al_cdr(Flist), Acc)
            end
    end.

%% Merges converged IR-valid facts from `pm` onto a block's formal parameter specs; returns `(new-params . changed)`.
xa_air_opt_h_attach_param_facts(Bparams, Pm, Acc, Chg) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> al_cons(lists:reverse(Acc), Chg);
        false ->
            P = al_car(Bparams),
            Nm = xa_air_v_param_name(P),
            Ty = xa_air_v_param_type(P),
            Pf0 = xa_air_v_param_facts(P),
            Add0 = maps:get(Nm, Pm, nil),
            Add = case (Add0 =:= nil orelse Add0 =:= []) of
                true -> nil;
                false -> xa_air_opt_h_filter_ir_facts(Add0, nil)
            end,
            Pf1 = case (Add =:= nil orelse Add =:= []) of
                true -> Pf0;
                false -> xa_air_opt_facts_merge(Pf0, Add)
            end,
            Pchg = (not (Pf1 =:= Pf0)),
            xa_air_opt_h_attach_param_facts(
                al_cdr(Bparams),
                Pm,
                al_cons(case al_truthy(Pchg) of
                    true -> [Nm, Ty, Pf1];
                    false -> P
                end, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Pchg end
            )
    end.

%% Checks whether any reachable predecessor of block `b` has RPO rank >= `b`'s rank (indicating a back-edge).
xa_air_opt_h_has_backedge_p(Preds, Brank, RpoNum) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> nil;
        false ->
            Pr = xa_air_opt_rn_get(RpoNum, al_car(Preds)),
            case ((not (Pr =:= nil orelse Pr =:= [])) andalso (Pr >= Brank)) of
                true -> true;
                false -> xa_air_opt_h_has_backedge_p(al_cdr(Preds), Brank, RpoNum)
            end
    end.

%% Collects all non-entry, non-handler loop headers that carry block parameters eligible for fact fixpoint.
xa_air_opt_h_find_lh_bparams(Rpo, Blocks, PredsM, InEdgesM, RpoNum, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            case ((not (B =:= 0)) andalso
                al_pairp(xa_air_blk_params(Blk)) andalso
                (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler"))) andalso
                (not al_truthy(xa_air_opt_h_has_handler_in_edge_p(maps:get(B, InEdgesM, nil)))) andalso
                al_truthy(xa_air_opt_h_has_backedge_p(maps:get(B, PredsM, nil), xa_air_opt_rn_get(RpoNum, B), RpoNum))) of
                true -> xa_air_opt_h_find_lh_bparams(al_cdr(Rpo), Blocks, PredsM, InEdgesM, RpoNum, al_cons(B, Acc));
                false -> xa_air_opt_h_find_lh_bparams(al_cdr(Rpo), Blocks, PredsM, InEdgesM, RpoNum, Acc)
            end
    end.

%% Fast fact-only instruction scan (no IR mutation) used inside the loop-header parameter fact fixpoint.
xa_air_opt_h_lh_scan_insts(Insts, I, N, Fm, CondM, CarcdrM, PreFm, HasCe) ->
    case (I >= N) of
        true -> [Fm, CondM, PreFm, HasCe, CarcdrM];
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            Facts0 = xa_air_inst_facts(Ins),
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            IsCe = ((HasCe =:= nil orelse HasCe =:= []) andalso (Opstr =:= "h.catch.enter")),
            Npre = case al_truthy(IsCe) of
                true -> Fm;
                false -> PreFm
            end,
            Nce = case HasCe of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> IsCe end,
            case ((Opstr =:= "h.check") andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args))) of
                true -> Kf = xa_air_opt_h_kind_to_fact(xa_air_v_op_arg1(al_nth(0, Args))),
                Nf = case (Kf =:= nil orelse Kf =:= []) of
                    true -> Facts0;
                    false -> xa_air_opt_facts_add(Facts0, Kf)
                end,
                Fm1 = xa_air_opt_fmap_add_list(Fm, D0, Nf),
                Xop = al_nth(1, Args),
                Fm2 = case ((xa_air_v_op_tag(Xop) =:= var) andalso (not (Kf =:= nil orelse Kf =:= []))) of
                    true ->
                        Xv = xa_air_v_op_arg1(Xop),
                        Fm2a = xa_air_opt_fmap_add(Fm1, Xv, Kf),
                        case al_truthy(xa_air_opt_h_facts_non_nil_p([Kf])) of
                            true -> xa_air_opt_h_add_carcdr_parents(Xv, CarcdrM, Fm2a, 0);
                            false -> Fm2a
                        end;
                    false -> Fm1
                end,
                xa_air_opt_h_lh_scan_insts(Insts, al_wrap((I + 1)), N, Fm2, CondM, CarcdrM, Npre, Nce);
                false -> case ((Opstr =:= "h.is") andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args))) of
                    true -> Xop_1 = al_nth(1, Args),
                    Nc = case (xa_air_v_op_tag(Xop_1) =:= var) of
                        true -> al_put(CondM, D0, [is, xa_air_v_op_arg1(al_nth(0, Args)), xa_air_v_op_arg1(Xop_1)]);
                        false -> CondM
                    end,
                    xa_air_opt_h_lh_scan_insts(Insts, al_wrap((I + 1)), N, Fm, Nc, CarcdrM, Npre, Nce);
                    false -> case ((Opstr =:= "h.null?") andalso
                        (is_list(Dsts) andalso Dsts =/= []) andalso
                        (is_list(Args) andalso Args =/= [])) of
                        true -> Xop_2 = al_nth(0, Args),
                        Nc_1 = case (xa_air_v_op_tag(Xop_2) =:= var) of
                            true -> al_put(CondM, D0, [null, xa_air_v_op_arg1(Xop_2)]);
                            false -> CondM
                        end,
                        xa_air_opt_h_lh_scan_insts(Insts, al_wrap((I + 1)), N, Fm, Nc_1, CarcdrM, Npre, Nce);
                        false -> SingleDst = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
                        Pf = case al_truthy(SingleDst) of
                            true -> xa_air_opt_h_def_proven_fact(Opstr, Args);
                            false -> nil
                        end,
                        Nf_1 = case (Pf =:= nil orelse Pf =:= []) of
                            true -> Facts0;
                            false -> xa_air_opt_facts_add(Facts0, Pf)
                        end,
                        Fm1_1 = case is_list(D0) of
                            true -> xa_air_opt_fmap_add_list(Fm, D0, Nf_1);
                            false -> Fm
                        end,
                        Fm2_1 = case ((Opstr =:= "h.refine") andalso
                            is_list(D0) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                            true -> xa_air_opt_fmap_add_list(Fm1_1, D0, xa_air_opt_fmap_get(Fm1_1, xa_air_v_op_arg1(al_car(Args))));
                            false -> Fm1_1
                        end,
                        Fm3 = case (((Opstr =:= "h.car") orelse (Opstr =:= "h.cdr")) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                            al_truthy(xa_air_opt_h_facts_non_nil_p(xa_air_opt_h_op_facts(al_nth(0, Args), Fm2_1)))) of
                            true ->
                                Xv_1 = xa_air_v_op_arg1(al_nth(0, Args)),
                                xa_air_opt_h_add_carcdr_parents(
                                    Xv_1,
                                    CarcdrM,
                                    xa_air_opt_fmap_add(Fm2_1, Xv_1, ["kind", "pair"]),
                                    0
                                );
                            false -> Fm2_1
                        end,
                        Ncarcdr = case (al_truthy(SingleDst) andalso
                            is_list(D0) andalso
                            ((Opstr =:= "h.car") orelse (Opstr =:= "h.cdr")) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_nth(0, Args)) =:= var)) of
                            true -> al_put(CarcdrM, D0, xa_air_v_op_arg1(al_nth(0, Args)));
                            false -> case (al_truthy(SingleDst) andalso
                                is_list(D0) andalso
                                (Opstr =:= "h.refine") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                                true -> P = maps:get(xa_air_v_op_arg1(al_car(Args)), CarcdrM, nil),
                                case (P =:= nil orelse P =:= []) of
                                    true -> CarcdrM;
                                    false -> al_put(CarcdrM, D0, P)
                                end;
                                false -> CarcdrM
                            end
                        end,
                        xa_air_opt_h_lh_scan_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Fm3,
                            xa_air_opt_h_note_cond_src(CondM, Opstr, D0, Args),
                            Ncarcdr,
                            Npre,
                            Nce
                        )
                    end
                end
            end
    end.

%% Single RPO pass of the loop-header fact-only fixpoint computing block exit fact maps.
xa_air_opt_h_lh_scan_rpo(Rpo, Blocks, PredsM, InEdgesM, RpoNum, Idom, LhPfacts, ExitM, CondM, CarcdrM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> ExitM;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Bparams = xa_air_blk_params(Blk),
            Insts = xa_air_blk_insts(Blk),
            InEdges = maps:get(B, InEdgesM, nil),
            IsHandler = case xa_air_opt_h_has_handler_in_edge_p(InEdges) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler")
            end,
            Rpreds = case ((B =:= 0) orelse al_truthy(IsHandler)) of
                true -> nil;
                false -> xa_air_opt_h_rpreds(maps:get(B, PredsM, nil), RpoNum)
            end,
            AllDone = case (Rpreds =:= nil orelse Rpreds =:= []) of
                true -> nil;
                false -> xa_air_opt_h_all_done_p(Rpreds, ExitM)
            end,
            InFm = case (B =:= 0) of
                true -> xa_air_opt_h_seed_params(Bparams, xa_air_opt_fmap_empty());
                false -> case al_truthy(IsHandler) of
                    true -> Epf = xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil),
                    Pfm = xa_air_opt_h_apply_edge_pfacts(Bparams, Epf, xa_air_opt_fmap_empty()),
                    xa_air_opt_h_seed_params(Bparams, Pfm);
                    false -> case ((is_list(Rpreds) andalso Rpreds =/= []) andalso
                        al_null(al_cdr(Rpreds)) andalso
                        al_truthy(AllDone)) of
                        true -> P = al_car(Rpreds),
                        Pfm_1 = xa_air_opt_h_exit_field(ExitM, P, 0),
                        Pfm1 = xa_air_opt_h_branch_edge_fact(al_at(Blocks, P), Bname, CondM, CarcdrM, Pfm_1),
                        Epf_1 = case (Bparams =:= nil orelse Bparams =:= []) of
                            true -> #{};
                            false -> xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil)
                        end,
                        Pfm2 = case (Bparams =:= nil orelse Bparams =:= []) of
                            true -> Pfm1;
                            false -> xa_air_opt_h_apply_edge_pfacts(Bparams, Epf_1, Pfm1)
                        end,
                        case (Bparams =:= nil orelse Bparams =:= []) of
                            true -> Pfm2;
                            false -> xa_air_opt_h_seed_params(Bparams, Pfm2)
                        end;
                        false -> case ((is_list(Rpreds) andalso Rpreds =/= []) andalso al_truthy(AllDone)) of
                            true -> P0 = al_car(Rpreds),
                            Fm0 = xa_air_opt_h_exit_field(ExitM, P0, 0),
                            Fm1 = xa_air_opt_h_inter_preds_fm(al_cdr(Rpreds), ExitM, Fm0),
                            Epf_2 = case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> #{};
                                false -> xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil)
                            end,
                            Fm2 = case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> Fm1;
                                false -> xa_air_opt_h_apply_edge_pfacts(Bparams, Epf_2, Fm1)
                            end,
                            case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> Fm2;
                                false -> xa_air_opt_h_seed_params(Bparams, Fm2)
                            end;
                            false -> Dh = xa_sb_get(B, Idom),
                            Dom = case (Dh =:= nil orelse Dh =:= []) of
                                true -> 0;
                                false -> al_cdr(Dh)
                            end,
                            Pfm_2 = xa_air_opt_h_exit_field(ExitM, Dom, 3),
                            Fm1_1 = case (not (Pfm_2 =:= nil orelse Pfm_2 =:= [])) of
                                true -> Pfm_2;
                                false -> xa_air_opt_h_exit_field(ExitM, Dom, 0)
                            end,
                            Fm0_1 = case (Fm1_1 =:= nil orelse Fm1_1 =:= []) of
                                true -> xa_air_opt_fmap_empty();
                                false -> Fm1_1
                            end,
                            Lpm = maps:get(B, LhPfacts, nil),
                            Epf_3 = case (not (Lpm =:= nil orelse Lpm =:= [])) of
                                true -> Lpm;
                                false -> case (Bparams =:= nil orelse Bparams =:= []) of
                                    true -> #{};
                                    false -> xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil)
                                end
                            end,
                            Fm2_1 = case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> Fm0_1;
                                false -> xa_air_opt_h_apply_edge_pfacts(Bparams, Epf_3, Fm0_1)
                            end,
                            case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> Fm2_1;
                                false -> xa_air_opt_h_seed_params(Bparams, Fm2_1)
                            end
                        end
                    end
                end
            end,
            Sr = xa_air_opt_h_lh_scan_insts(Insts, 0, al_len(Insts), InFm, CondM, CarcdrM, nil, nil),
            Efm = al_nth(0, Sr),
            Ncond = al_nth(1, Sr),
            Ncarcdr = al_nth(4, Sr),
            Pre = case al_truthy(al_nth(3, Sr)) of
                true -> al_nth(2, Sr);
                false -> nil
            end,
            xa_air_opt_h_lh_scan_rpo(
                al_cdr(Rpo),
                Blocks,
                PredsM,
                InEdgesM,
                RpoNum,
                Idom,
                LhPfacts,
                al_put(ExitM, B, al_vec([Efm, nil, nil, Pre])),
                Ncond,
                Ncarcdr
            )
    end.

%% Filters a block-param fact map down to verifier-valid IR facts for each parameter.
xa_air_opt_h_filter_pm_loop(Bparams, Pm, Acc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> Acc;
        false ->
            Nm = xa_air_v_param_name(al_car(Bparams)),
            Fl = maps:get(Nm, Pm, nil),
            Vfl = case (Fl =:= nil orelse Fl =:= []) of
                true -> nil;
                false -> xa_air_opt_h_filter_ir_facts(Fl, nil)
            end,
            xa_air_opt_h_filter_pm_loop(
                al_cdr(Bparams),
                Pm,
                case (Vfl =:= nil orelse Vfl =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, Nm, Vfl)
                end
            )
    end.

%% Updates candidate loop-header parameter fact maps from all incoming edges (forward + back-edges).
xa_air_opt_h_lh_update_all(Lhs, Blocks, InEdgesM, ExitM, PrevM, OutM, Chg) ->
    case (Lhs =:= nil orelse Lhs =:= []) of
        true -> al_cons(OutM, Chg);
        false ->
            B = al_car(Lhs),
            Bparams = xa_air_blk_params(al_at(Blocks, B)),
            Epf0 = xa_air_opt_h_collect_in_param_facts(maps:get(B, InEdgesM, nil), Bparams, ExitM, #{}, nil),
            Epf = xa_air_opt_h_filter_pm_loop(Bparams, Epf0, #{}),
            Prev = maps:get(B, PrevM, nil),
            Same = ((not (Prev =:= nil orelse Prev =:= [])) andalso (Epf =:= Prev)),
            xa_air_opt_h_lh_update_all(
                al_cdr(Lhs),
                Blocks,
                InEdgesM,
                ExitM,
                PrevM,
                al_put(OutM, B, Epf),
                case Chg of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not al_truthy(Same))
                end
            )
    end.

%% Bounded monotonically-shrinking fixpoint proving inductive loop-header block-parameter facts.
xa_air_opt_h_lh_fixpoint(Lhs, Rpo, Blocks, PredsM, InEdgesM, RpoNum, Idom, CurM, Rem) ->
    case (Rem =< 0) of
        true -> #{};
        false ->
            ExitM = xa_air_opt_h_lh_scan_rpo(Rpo, Blocks, PredsM, InEdgesM, RpoNum, Idom, CurM, #{}, #{}, #{}),
            Ur = xa_air_opt_h_lh_update_all(Lhs, Blocks, InEdgesM, ExitM, CurM, #{}, nil),
            case al_null(al_cdr(Ur)) of
                true -> al_car(Ur);
                false ->
                    xa_air_opt_h_lh_fixpoint(
                        Lhs,
                        Rpo,
                        Blocks,
                        PredsM,
                        InEdgesM,
                        RpoNum,
                        Idom,
                        al_car(Ur),
                        al_wrap((Rem - 1))
                    )
            end
    end.

%% Checks whether any incoming CFG edge to a block is an exception-handler edge.
xa_air_opt_h_has_handler_in_edge_p(InEdges) ->
    case (InEdges =:= nil orelse InEdges =:= []) of
        true -> nil;
        false -> case al_truthy(al_nth(2, al_car(InEdges))) of
            true -> true;
            false -> xa_air_opt_h_has_handler_in_edge_p(al_cdr(InEdges))
        end
    end.

%% Tests whether the edge from processed predecessor `p` into block `bname` can be taken: `live-m` maps a block whose
%% `br` condition this fact pass folded to its only live successor's name, and a block entered only over dead edges to
%% 'none (all its out-edges are dead).
xa_air_opt_h_edge_live_p(P, LiveM, Bname) ->
    Lv = maps:get(P, LiveM, nil),
    ((Lv =:= nil orelse Lv =:= []) orelse (is_list(Lv) andalso (Lv =:= Bname))).

%% Keeps the predecessors in `ps` whose edge into block `bname` can still be taken (xa-air-opt-h-edge-live-p).
xa_air_opt_h_live_preds(Ps, LiveM, Bname, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_live_preds(
                al_cdr(Ps),
                LiveM,
                Bname,
                case al_truthy(xa_air_opt_h_edge_live_p(al_car(Ps), LiveM, Bname)) of
                    true -> al_cons(al_car(Ps), Acc);
                    false -> Acc
                end
            )
    end.

%% Keeps the incoming edges `(pred args handler-p)` of block `bname` that can still be taken.
xa_air_opt_h_live_in_edges(Eds, LiveM, Bname, Acc) ->
    case (Eds =:= nil orelse Eds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_live_in_edges(
                al_cdr(Eds),
                LiveM,
                Bname,
                case al_truthy(xa_air_opt_h_edge_live_p(al_car(al_car(Eds)), LiveM, Bname)) of
                    true -> al_cons(al_car(Eds), Acc);
                    false -> Acc
                end
            )
    end.

%% Name of the only successor a two-way `br` can take once the fact pass folded its condition (('k truth) in
%% cond-m), or nil while both edges stay live.
xa_air_opt_h_decided_succ(Term, CondM) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
        true ->
            Targs = xa_air_term_args(Term),
            COp = al_nth(0, Targs),
            TRef = al_nth(1, Targs),
            FRef = al_nth(2, Targs),
            case ((xa_air_v_op_tag(COp) =:= var) andalso
                (xa_air_v_op_tag(TRef) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(FRef) =:= 'blk-ref') andalso
                (not (xa_air_v_op_arg1(TRef) =:= xa_air_v_op_arg1(FRef)))) of
                true ->
                    Ci = maps:get(xa_air_v_op_arg1(COp), CondM, nil),
                    case (not ((is_list(Ci) andalso Ci =/= []) andalso (al_car(Ci) =:= k))) of
                        true -> nil;
                        false -> case al_truthy(al_nth(1, Ci)) of
                            true -> xa_air_v_op_arg1(TRef);
                            false -> xa_air_v_op_arg1(FRef)
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Drives AIR-H forward fact propagation in RPO order, joining predecessors, isolating catch handlers,
%% and falling back to pre-catch immediate-dominator facts at loop headers. Value, parameter and fixnum facts join
%% only predecessors whose edge is live (`live-m`), so a cascade of joins left with one live edge folds in one walk;
%% reusable check results still intersect every CFG predecessor, as they must dominate until cfold drops dead edges.
%% A single snapshot per block contains exit facts, checks, integer metadata and the optional pre-catch state.
% local
% -spec xa_air_opt_h_facts_rpo_loop(any(), list(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_h_facts_rpo_loop(Rpo, Blocks, PredsM, InEdgesM, RpoNum, Idom, LhPfacts, ExitM, CondM, CarcdrM, Subst, BlksM, LiveM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Subst, BlksM];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bname = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_car(Bb);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bparams0 = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_car(Bc);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term0 = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Battrs = case (is_list(Bf) andalso Bf =/= []) of
                true -> al_car(Bf);
                false -> nil
            end,
            Lpm = case (LhPfacts =:= nil orelse LhPfacts =:= []) of
                true -> nil;
                false -> maps:get(B, LhPfacts, nil)
            end,
            Ap = case ((Lpm =:= nil orelse Lpm =:= []) orelse (Bparams0 =:= nil orelse Bparams0 =:= [])) of
                true -> [Bparams0];
                false -> xa_air_opt_h_attach_param_facts(Bparams0, Lpm, nil, nil)
            end,
            Bparams = al_car(Ap),
            Pchg = al_cdr(Ap),
            InEdges0 = maps:get(B, InEdgesM, nil),
            IsHandler = case xa_air_opt_h_has_handler_in_edge_p(InEdges0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_opt_tags_has_p(Battrs, "handler")
            end,
            Rpreds = case ((B =:= 0) orelse al_truthy(IsHandler)) of
                true -> nil;
                false -> xa_air_opt_h_rpreds(maps:get(B, PredsM, nil), RpoNum)
            end,
            AllDone = case (Rpreds =:= nil orelse Rpreds =:= []) of
                true -> nil;
                false -> xa_air_opt_h_all_done_p(Rpreds, ExitM)
            end,
            Lpreds = case (al_truthy(AllDone) andalso (al_len(LiveM) > 0)) of
                true -> xa_air_opt_h_live_preds(Rpreds, LiveM, Bname, nil);
                false -> Rpreds
            end,
            DeadP = case al_truthy(AllDone) of true -> (Lpreds =:= nil orelse Lpreds =:= []); false -> nil end,
            Fpreds = case (al_truthy(DeadP) orelse (Lpreds =:= Rpreds)) of
                true -> Rpreds;
                false -> case (xa_list_len(Lpreds) =:= xa_list_len(Rpreds)) of
                    true -> Rpreds;
                    false -> Lpreds
                end
            end,
            InEdges = case (Fpreds =:= Rpreds) of
                true -> InEdges0;
                false -> xa_air_opt_h_live_in_edges(InEdges0, LiveM, Bname, nil)
            end,
            InMeta = case ((B =:= 0) orelse al_truthy(IsHandler)) of
                true -> al_cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty());
                false -> case ((is_list(Fpreds) andalso Fpreds =/= []) andalso
                    al_null(al_cdr(Fpreds)) andalso
                    al_truthy(AllDone)) of
                    true -> Pm = xa_air_opt_h_exit_field(ExitM, al_car(Fpreds), 2),
                    case (Pm =:= nil orelse Pm =:= []) of
                        true -> al_cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty());
                        false -> Pm
                    end;
                    false -> case ((is_list(Fpreds) andalso Fpreds =/= []) andalso al_truthy(AllDone)) of
                        true -> Pm0 = xa_air_opt_h_exit_field(ExitM, al_car(Fpreds), 2),
                        case (Pm0 =:= nil orelse Pm0 =:= []) of
                            true -> al_cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty());
                            false -> xa_air_opt_h_inter_preds_meta(al_cdr(Fpreds), ExitM, Pm0)
                        end;
                        false -> al_cons(xa_air_opt_pmap_empty(), xa_air_opt_pmap_empty())
                    end
                end
            end,
            InRes = case (B =:= 0) of
                true -> al_cons(xa_air_opt_h_seed_params(Bparams, xa_air_opt_fmap_empty()), xa_air_opt_fmap_empty());
                false -> case al_truthy(IsHandler) of
                    true -> Epf = xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil),
                    Pfm = xa_air_opt_h_apply_edge_pfacts(Bparams, Epf, xa_air_opt_fmap_empty()),
                    al_cons(xa_air_opt_h_seed_params(Bparams, Pfm), xa_air_opt_fmap_empty());
                    false -> case ((is_list(Fpreds) andalso Fpreds =/= []) andalso
                        al_null(al_cdr(Fpreds)) andalso
                        al_truthy(AllDone)) of
                        true -> P = al_car(Fpreds),
                        Pfm_1 = xa_air_opt_h_exit_field(ExitM, P, 0),
                        Pchk = case al_null(al_cdr(Rpreds)) of
                            true -> xa_air_opt_h_exit_field(ExitM, P, 1);
                            false ->
                                xa_air_opt_h_inter_preds_chk(
                                    al_cdr(Rpreds),
                                    ExitM,
                                    xa_air_opt_h_exit_field(ExitM, al_car(Rpreds), 1)
                                )
                        end,
                        Pfm1 = xa_air_opt_h_branch_edge_fact(al_at(Blocks, P), Bname, CondM, CarcdrM, Pfm_1),
                        Epf_1 = case (Bparams =:= nil orelse Bparams =:= []) of
                            true -> #{};
                            false -> xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil)
                        end,
                        Pfm2 = case (Bparams =:= nil orelse Bparams =:= []) of
                            true -> Pfm1;
                            false -> xa_air_opt_h_apply_edge_pfacts(Bparams, Epf_1, Pfm1)
                        end,
                        al_cons(case (Bparams =:= nil orelse Bparams =:= []) of
    true -> Pfm2;
    false -> xa_air_opt_h_seed_params(Bparams, Pfm2)
end, Pchk);
                        false -> case ((is_list(Fpreds) andalso Fpreds =/= []) andalso al_truthy(AllDone)) of
                            true -> P0 = al_car(Fpreds),
                            Fm0 = xa_air_opt_h_exit_field(ExitM, P0, 0),
                            Fm1 = xa_air_opt_h_inter_preds_fm(al_cdr(Fpreds), ExitM, Fm0),
                            Ck1 = xa_air_opt_h_inter_preds_chk(
                                al_cdr(Rpreds),
                                ExitM,
                                xa_air_opt_h_exit_field(ExitM, al_car(Rpreds), 1)
                            ),
                            Epf_2 = case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> #{};
                                false -> xa_air_opt_h_collect_in_param_facts(InEdges, Bparams, ExitM, #{}, nil)
                            end,
                            Fm2 = case (Bparams =:= nil orelse Bparams =:= []) of
                                true -> Fm1;
                                false -> xa_air_opt_h_apply_edge_pfacts(Bparams, Epf_2, Fm1)
                            end,
                            al_cons(case (Bparams =:= nil orelse Bparams =:= []) of
    true -> Fm2;
    false -> xa_air_opt_h_seed_params(Bparams, Fm2)
end, Ck1);
                            false -> Dh = xa_sb_get(B, Idom),
                            Dom = case (Dh =:= nil orelse Dh =:= []) of
                                true -> 0;
                                false -> al_cdr(Dh)
                            end,
                            Snapshot = maps:get(Dom, ExitM, nil),
                            Fm1_1 = case (Snapshot =:= nil orelse Snapshot =:= []) of
                                true -> nil;
                                false ->
                                    case al_at(Snapshot, 3) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            al_at(Snapshot, 0)
                                    end
                            end,
                            Ck1_1 = case (Snapshot =:= nil orelse Snapshot =:= []) of
                                true -> nil;
                                false ->
                                    case al_at(Snapshot, 4) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            al_at(Snapshot, 1)
                                    end
                            end,
                            Fm0_1 = case (Fm1_1 =:= nil orelse Fm1_1 =:= []) of
                                true -> xa_air_opt_fmap_empty();
                                false -> Fm1_1
                            end,
                            Ck0 = case (Ck1_1 =:= nil orelse Ck1_1 =:= []) of
                                true -> xa_air_opt_fmap_empty();
                                false -> Ck1_1
                            end,
                            al_cons(case (Bparams =:= nil orelse Bparams =:= []) of
    true -> Fm0_1;
    false -> xa_air_opt_h_seed_params(Bparams, Fm0_1)
end, Ck0)
                        end
                    end
                end
            end,
            Ir = xa_air_opt_h_facts_insts(
                Insts,
                0,
                al_len(Insts),
                al_car(InRes),
                al_cdr(InRes),
                CondM,
                CarcdrM,
                al_car(InMeta),
                al_cdr(InMeta),
                Subst,
                nil,
                nil,
                nil,
                nil,
                nil
            ),
            Ninsts = al_car(Ir),
            Ir1 = al_cdr(Ir),
            Efm = al_car(Ir1),
            Ir2 = al_cdr(Ir1),
            Echk = al_car(Ir2),
            Ir3 = al_cdr(Ir2),
            Ncond = al_car(Ir3),
            Ir4 = al_cdr(Ir3),
            Ecint = al_car(Ir4),
            Ir5 = al_cdr(Ir4),
            Eshr1 = al_car(Ir5),
            Ir6 = al_cdr(Ir5),
            Nsubst = al_car(Ir6),
            Ir7 = al_cdr(Ir6),
            Ichg = al_car(Ir7),
            Ir8 = al_cdr(Ir7),
            Ir9 = al_cdr(Ir8),
            Ir10 = al_cdr(Ir9),
            HasCe = al_car(Ir10),
            Ncarcdr = al_car(al_cdr(Ir10)),
            Nterm = xa_air_opt_subst_term(Term0, Nsubst),
            Bchg = case Pchg of
                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                _ ->
                    case Ichg of
                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                        _ ->
                            (not (Nterm =:= Term0))
                    end
            end,
            NblksM = case al_truthy(Bchg) of
                true -> al_put(BlksM, B, xa_air_mk_blk(B, Bname, Bparams, Ninsts, Nterm, Battrs));
                false -> BlksM
            end,
            Nlive = case al_truthy(DeadP) of
                true -> al_put(LiveM, B, none);
                false ->
                    Ls = xa_air_opt_h_decided_succ(Nterm, Ncond),
                    case (Ls =:= nil orelse Ls =:= []) of
                        true -> LiveM;
                        false -> al_put(LiveM, B, Ls)
                    end
            end,
            xa_air_opt_h_facts_rpo_loop(
                al_cdr(Rpo),
                Blocks,
                PredsM,
                InEdgesM,
                RpoNum,
                Idom,
                LhPfacts,
                al_put(ExitM, B, al_vec([
                    Efm,
                    Echk,
                    al_cons(Ecint, Eshr1),
                    case al_truthy(HasCe) of
                        true -> al_car(Ir8);
                        false -> nil
                    end,
                    case al_truthy(HasCe) of
                        true -> al_car(Ir9);
                        false -> nil
                    end
                ])),
                Ncond,
                Ncarcdr,
                Nsubst,
                NblksM,
                Nlive
            )
    end.

%% Overlays a sparse map of modified blocks onto the original block vector to build the updated vector.
xa_air_opt_h_merge_blks(Blocks, B, Nb, BlksM, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Nb1 = maps:get(B, BlksM, nil),
            xa_air_opt_h_merge_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                BlksM,
                al_cons(case (Nb1 =:= nil orelse Nb1 =:= []) of
                    true -> al_at(Blocks, B);
                    false -> Nb1
                end, Acc)
            )
    end.

%% Builds succs, preds, and in-edges for AIR-H facts, skipping instruction scans when no handler block exists.
xa_air_opt_h_cfg_loop(Blocks, B, Nb, Blkidx, HasHnd, SuccsM, PredsM, InEdgesM) ->
    case (B >= Nb) of
        true -> [SuccsM, PredsM, InEdgesM];
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Alledges = case al_truthy(HasHnd) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    Cres = xa_air_v_catch_edges_insts(Insts, 0, al_len(Insts), Blkidx, nil, #{}),
                    xa_append_fast(Tedges, al_car(Cres));
                false -> Tedges
            end,
            Succs = xa_air_v_edges_to_succs(Alledges, nil),
            xa_air_opt_h_cfg_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                HasHnd,
                al_put(SuccsM, B, Succs),
                xa_air_v_add_preds(B, Succs, PredsM),
                xa_air_v_add_in_edges(B, Alledges, InEdgesM)
            )
    end.

%% Checks in O(B) whether any reachable block has a backedge (predecessor with RPO rank >= block's rank).
xa_air_opt_h_any_backedge_p(Rpo, PredsM, RpoNum) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> nil;
        false ->
            B = al_car(Rpo),
            case al_truthy(xa_air_opt_h_has_backedge_p(maps:get(B, PredsM, nil), xa_air_opt_rn_get(RpoNum, B), RpoNum)) of
                true -> true;
                false -> xa_air_opt_h_any_backedge_p(al_cdr(Rpo), PredsM, RpoNum)
            end
    end.

%% Single-block AIR-H needs intra-block facts and substitutions but no predecessor or exit-state tables.
% local
xa_air_opt_h_facts_one(Blocks) ->
    Blk = al_at(Blocks, 0),
    Params = xa_air_blk_params(Blk),
    Insts = xa_air_blk_insts(Blk),
    Term = xa_air_blk_term(Blk),
    Rr = al_cons([0], al_put(#{}, 0, 0)),
    Ir = xa_air_opt_h_facts_insts(
        Insts,
        0,
        al_len(Insts),
        xa_air_opt_h_seed_params(Params, xa_air_opt_fmap_empty()),
        xa_air_opt_fmap_empty(),
        #{},
        #{},
        xa_air_opt_pmap_empty(),
        xa_air_opt_pmap_empty(),
        #{},
        nil,
        nil,
        nil,
        nil,
        nil
    ),
    Nt = xa_air_opt_subst_term(Term, al_nth(6, Ir)),
    case (al_truthy(al_nth(7, Ir)) orelse (not (Term =:= Nt))) of
        true ->
            [
                al_vec([xa_air_mk_blk(0, xa_air_blk_name(Blk), Params, al_car(Ir), Nt, xa_air_blk_attrs(Blk))]),
                true,
                Rr
            ];
        false -> [Blocks, nil, Rr]
    end.

%% Executes AIR-H fact propagation and guard elimination over a block vector and applies deferred substs.
%% Builds CFG without scanning instructions when no handler exists and skips idom computation on acyclic CFGs.
xa_air_opt_h_facts_with_rpo(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks, nil, nil];
        false -> case (Nb =:= 1) of
            true -> xa_air_opt_h_facts_one(Blocks);
            false -> xa_air_opt_h_facts_multi(Blocks, Blkidx, Nb)
        end
    end.

%% Propagate facts where multiple blocks can contribute incoming facts or exceptional edges.
% local
% -spec xa_air_opt_h_facts_multi(any(), any(), integer()) -> any().
xa_air_opt_h_facts_multi(Blocks, Blkidx, Nb) ->
    HasHnd = xa_air_opt_has_handler_p(Blocks, 0, Nb),
    Hcfg = xa_air_opt_h_cfg_loop(Blocks, 0, Nb, Blkidx, HasHnd, #{}, #{}, #{}),
    Rpo = xa_air_opt_rpo_dense(Blocks, Blkidx, HasHnd, al_nth(0, Hcfg)),
    RpoNum = xa_air_opt_rpo_rank(Rpo, Nb),
    RpoPair = al_cons(Rpo, RpoNum),
    PredsM = al_nth(1, Hcfg),
    InEdgesM = al_nth(2, Hcfg),
    HasLoop = xa_air_opt_h_any_backedge_p(Rpo, PredsM, RpoNum),
    Idom = case al_truthy(HasLoop) of
        true -> xa_air_v_compute_idom_loop(Rpo, PredsM, al_put(#{}, 0, 0), xa_air_opt_rn_map(Rpo, RpoNum));
        false -> #{}
    end,
    Lhs = case al_truthy(HasLoop) of
        true -> xa_air_opt_h_find_lh_bparams(Rpo, Blocks, PredsM, InEdgesM, RpoNum, nil);
        false -> nil
    end,
    LhPfacts = case (Lhs =:= nil orelse Lhs =:= []) of
        true -> nil;
        false -> xa_air_opt_h_lh_fixpoint(Lhs, Rpo, Blocks, PredsM, InEdgesM, RpoNum, Idom, #{}, 3)
    end,
    AllVis = (xa_air_opt_rn_count(RpoNum) =:= Nb),
    Res = xa_air_opt_h_facts_rpo_loop(
        Rpo,
        Blocks,
        PredsM,
        InEdgesM,
        case al_truthy(AllVis) of
            true -> nil;
            false -> RpoNum
        end,
        Idom,
        LhPfacts,
        #{},
        #{},
        #{},
        #{},
        #{},
        #{}
    ),
    Subst = al_nth(0, Res),
    BlksM = al_nth(1, Res),
    Changed = (al_len(BlksM) > 0),
    HasSubst = (al_len(Subst) > 0),
    case (al_truthy(Changed) orelse al_truthy(HasSubst)) of
        true ->
            Next = case al_truthy(Changed) of
                true -> xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil);
                false -> Blocks
            end,
            [
                case ((not al_truthy(HasSubst)) orelse al_truthy(AllVis)) of
                    true -> Next;
                    false -> xa_air_opt_apply_subst_blks(Next, 0, Nb, Subst, nil)
                end,
                true,
                RpoPair
            ];
        false -> [Blocks, nil, RpoPair]
    end.

%% Runs AIR-H fact propagation over raw block arrays and returns `(blocks . changed-p)`.
xa_air_opt_h_facts_core(Blocks, Blkidx) ->
    R = xa_air_opt_h_facts_with_rpo(Blocks, Blkidx),
    al_cons(al_nth(0, R), al_nth(1, R)).

%% Standalone AIR-H fact-propagation and redundant-check elimination pass on a function.
xa_air_opt_h_facts(Fn) ->
    R = xa_air_opt_h_facts_core(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(R)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(R))
    end.

%% H-level Constant Folding & Branch Simplification
%% Resolves an AIR-H operand to a tagged constant (nil, case-folded sym, or 61-bit fix) from immediates or cval-m.
xa_air_opt_h_resolve_cval(Opnd, CvalM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-nil') of
                true -> [nil];
                false -> case (Tag =:= 'imm-t') of
                    true -> al_cons(sym, "t");
                    false -> case (Tag =:= 'imm-sym') of
                        true -> al_cons(sym, string:lowercase(al_str(al_nth(1, Opnd))));
                        false -> case (Tag =:= 'imm-i') of
                            true -> N = al_nth(1, Opnd),
                            case al_truthy(xa_air_l_fixnum_fits(N)) of
                                true -> al_cons(fix, N);
                                false -> nil
                            end;
                            false -> case (Tag =:= var) of
                                true -> maps:get(al_nth(1, Opnd), CvalM, nil);
                                false -> case (Tag =:= 'imm-data') of
                                    true -> Literals = maps:get('literal-vecs', CvalM, nil),
                                    V = case (Literals =:= nil orelse Literals =:= []) of
                                        true -> nil;
                                        false -> maps:get(al_str(al_nth(1, Opnd)), Literals, nil)
                                    end,
                                    case (V =:= nil orelse V =:= []) of
                                        true -> nil;
                                        false -> al_cons(vec, V)
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Evaluates h.eq statically for identical SSA vars or resolved constants (folding t with sym t, case-insensitive).
xa_air_opt_h_eval_eq(AOp, BOp, CvalM) ->
    case ((xa_air_v_op_tag(AOp) =:= var) andalso
        (xa_air_v_op_tag(BOp) =:= var) andalso
        (xa_air_v_op_arg1(AOp) =:= xa_air_v_op_arg1(BOp))) of
        true -> al_cons(true, true);
        false ->
            Ca = xa_air_opt_h_resolve_cval(AOp, CvalM),
            Cb = xa_air_opt_h_resolve_cval(BOp, CvalM),
            case ((Ca =:= nil orelse Ca =:= []) orelse (Cb =:= nil orelse Cb =:= [])) of
                true -> nil;
                false ->
                    Ta = al_car(Ca),
                    Tb = al_car(Cb),
                    case (not (Ta =:= Tb)) of
                        true -> [true];
                        false -> case ((Ta =:= nil) orelse (Ta =:= true)) of
                            true -> al_cons(true, true);
                            false -> case (Ta =:= sym) of
                                true -> al_cons(true, (al_cdr(Ca) =:= al_cdr(Cb)));
                                false -> case (Ta =:= fix) of
                                    true -> al_cons(true, (al_cdr(Ca) == al_cdr(Cb)));
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Constant-folds wrapping fixnum binary ops (h.fx.*), leaving division or modulo by zero unfolded.
xa_air_opt_h_eval_fx_bin(Opstr, A, B) ->
    case (Opstr =:= "h.fx.add") of
        true -> al_cons(true, al_wrap((A + B)));
        false -> case (Opstr =:= "h.fx.sub") of
            true -> al_cons(true, al_wrap((A - B)));
            false -> case (Opstr =:= "h.fx.mul") of
                true -> al_cons(true, al_wrap((A * B)));
                false -> case (Opstr =:= "h.fx.and") of
                    true -> al_cons(true, (A band B));
                    false -> case (Opstr =:= "h.fx.or") of
                        true -> al_cons(true, (A bor B));
                        false -> case (Opstr =:= "h.fx.xor") of
                            true -> al_cons(true, (A bxor B));
                            false -> case (Opstr =:= "h.fx.shl") of
                                true -> al_cons(true, al_wrap((A bsl (B band 63))));
                                false -> case (Opstr =:= "h.fx.shr") of
                                    true -> al_cons(true, (A bsr (B band 63)));
                                    false -> case ((Opstr =:= "h.fx.div") andalso (not (B == 0))) of
                                        true -> al_cons(true, al_wrap(al_div(A, B)));
                                        false -> case ((Opstr =:= "h.fx.mod") andalso (not (B == 0))) of
                                            true -> al_cons(true, al_mod(A, B));
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Constant-folds fixnum and generic numeric comparisons on two known fixnums.
xa_air_opt_h_eval_fx_cmp(Opstr, A, B) ->
    case ((Opstr =:= "h.fx.eq") orelse (Opstr =:= "h.num.eq")) of
        true -> al_cons(true, (A == B));
        false -> case ((Opstr =:= "h.fx.lt") orelse (Opstr =:= "h.lt")) of
            true -> al_cons(true, (A < B));
            false -> case ((Opstr =:= "h.fx.le") orelse (Opstr =:= "h.le")) of
                true -> al_cons(true, (A =< B));
                false -> case ((Opstr =:= "h.fx.gt") orelse (Opstr =:= "h.gt")) of
                    true -> al_cons(true, (A > B));
                    false -> case ((Opstr =:= "h.fx.ge") orelse (Opstr =:= "h.ge")) of
                        true -> al_cons(true, (A >= B));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Constant-folds generic h.add/h.sub/h.mul on two fixnums only when the exact result fits in 61 bits
%% so BigInt-promoting arithmetic is never mis-folded.
xa_air_opt_h_eval_gen_arith(Opstr, A, B) ->
    R = case (Opstr =:= "h.add") of
        true -> (A + B);
        false -> case (Opstr =:= "h.sub") of
            true -> (A - B);
            false -> case (Opstr =:= "h.mul") of
                true -> (A * B);
                false -> nil
            end
        end
    end,
    case (is_number(R) andalso al_truthy(xa_air_l_fixnum_fits(R))) of
        true -> al_cons(true, R);
        false -> nil
    end.

%% Evaluates safe scalar projections of a boxed static vector, preserving errors on other operands.
xa_air_opt_h_cfold_vec_read(Op, Args, CvalM) ->
    A = xa_air_opt_h_resolve_cval(al_car(Args), CvalM),
    case (not (al_car(A) =:= vec)) of
        true -> nil;
        false ->
            V = al_cdr(A),
            N = al_len(V),
            case (Op =:= "h.vec.len") of
                true -> al_cons(fix, N);
                false ->
                    Idx = xa_air_opt_h_resolve_cval(al_nth(1, Args), CvalM),
                    I = al_cdr(Idx),
                    case ((al_car(Idx) =:= fix) andalso (I >= 0) andalso (I < N)) of
                        true ->
                            E = al_at(V, I),
                            case (is_number(E) andalso (not is_float(E)) andalso al_truthy(xa_air_l_fixnum_fits(E))) of
                                true -> al_cons(fix, E);
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Intra-block AIR-H constant folding for immutable vector reads, predicates, and scalar arithmetic.
xa_air_opt_h_cfold_insts(Insts, I, N, CvalM, Cb1M, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                CvalM,
                Cb1M,
                Chg
            ];
        false ->
            Ins = al_at(Insts, I),
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Dsts = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_car(Ia);
                false -> nil
            end,
            Ib = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_cdr(Ia);
                false -> nil
            end,
            Op = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_car(Ib);
                false -> nil
            end,
            Ic = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_cdr(Ib);
                false -> nil
            end,
            Args = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_car(Ic);
                false -> nil
            end,
            Id = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_cdr(Ic);
                false -> nil
            end,
            Facts = case (is_list(Id) andalso Id =/= []) of
                true -> al_car(Id);
                false -> nil
            end,
            Ie = case (is_list(Id) andalso Id =/= []) of
                true -> al_cdr(Id);
                false -> nil
            end,
            Src = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_car(Ie);
                false -> nil
            end,
            Ig = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_cdr(Ie);
                false -> nil
            end,
            Attrs = case (is_list(Ig) andalso Ig =/= []) of
                true -> al_car(Ig);
                false -> nil
            end,
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            case ((Opstr =:= "h.const") andalso is_list(D0) andalso (is_list(Args) andalso Args =/= [])) of
                true -> Cv = xa_air_opt_h_resolve_cval(al_nth(0, Args), CvalM),
                xa_air_opt_h_cfold_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    case (Cv =:= nil orelse Cv =:= []) of
                        true -> CvalM;
                        false -> al_put(CvalM, D0, Cv)
                    end,
                    Cb1M,
                    al_cons(Ins, Acc),
                    Chg
                );
                false -> case ((Opstr =:= "h.refine") andalso is_list(D0) andalso (is_list(Args) andalso Args =/= [])) of
                    true -> Cv_1 = xa_air_opt_h_resolve_cval(al_car(Args), CvalM),
                    xa_air_opt_h_cfold_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        case (al_car(Cv_1) =:= vec) of
                            true -> al_put(CvalM, D0, Cv_1);
                            false -> CvalM
                        end,
                        Cb1M,
                        al_cons(Ins, Acc),
                        Chg
                    );
                    false -> case (is_list(D0) andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        ((Opstr =:= "h.vec.len") orelse (Opstr =:= "h.vec.ref"))) of
                        true -> Cv_2 = xa_air_opt_h_cfold_vec_read(Opstr, Args, CvalM),
                        case (Cv_2 =:= nil orelse Cv_2 =:= []) of
                            true -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg);
                            false ->
                                Ni = xa_air_mk_inst(Dsts, "h.const", [['imm-i', al_cdr(Cv_2)]], ["fix"], Src, nil),
                                xa_air_opt_h_cfold_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    al_put(CvalM, D0, Cv_2),
                                    Cb1M,
                                    al_cons(Ni, Acc),
                                    true
                                )
                        end;
                        false -> case ((Opstr =:= "h.is") andalso
                            is_list(D0) andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind') andalso
                            (xa_air_v_op_arg1(al_car(Args)) =:= "vec") andalso
                            (al_car(xa_air_opt_h_resolve_cval(al_nth(1, Args), CvalM)) =:= vec)) of
                            true -> Ni_1 = xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, true),
                            xa_air_opt_h_cfold_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                CvalM,
                                al_put(Cb1M, D0, true),
                                al_cons(Ni_1, Acc),
                                true
                            );
                            false -> case ((Opstr =:= "h.null?") andalso is_list(D0) andalso (is_list(Args) andalso Args =/= [])) of
                                true -> Ca = xa_air_opt_h_resolve_cval(al_nth(0, Args), CvalM),
                                case (Ca =:= nil orelse Ca =:= []) of
                                    true -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg);
                                    false ->
                                        Truth = (al_car(Ca) =:= nil),
                                        Nins = xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, Truth),
                                        xa_air_opt_h_cfold_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            CvalM,
                                            al_put(Cb1M, D0, case al_truthy(Truth) of
                                                true -> true;
                                                false -> false
                                            end),
                                            al_cons(Nins, Acc),
                                            true
                                        )
                                end;
                                false -> case (((Opstr =:= "h.eq") orelse (Opstr =:= "h.ne")) andalso
                                    is_list(D0) andalso
                                    (is_list(Args) andalso Args =/= []) andalso
                                    al_pairp(al_cdr(Args))) of
                                    true -> Er = xa_air_opt_h_eval_eq(al_nth(0, Args), al_nth(1, Args), CvalM),
                                    case (Er =:= nil orelse Er =:= []) of
                                        true -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg);
                                        false ->
                                            Truth_1 = case (Opstr =:= "h.eq") of
                                                true -> al_cdr(Er);
                                                false -> (not al_truthy(al_cdr(Er)))
                                            end,
                                            Nins_1 = xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, Truth_1),
                                            xa_air_opt_h_cfold_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                CvalM,
                                                al_put(Cb1M, D0, case al_truthy(Truth_1) of
                                                    true -> true;
                                                    false -> false
                                                end),
                                                al_cons(Nins_1, Acc),
                                                true
                                            )
                                    end;
                                    false -> case (is_list(D0) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> Ca_1 = xa_air_opt_h_resolve_cval(al_nth(0, Args), CvalM),
                                        case ((not (Ca_1 =:= nil orelse Ca_1 =:= [])) andalso (al_car(Ca_1) =:= fix)) of
                                            true ->
                                                Cb = xa_air_opt_h_resolve_cval(al_nth(1, Args), CvalM),
                                                case ((not (Cb =:= nil orelse Cb =:= [])) andalso (al_car(Cb) =:= fix)) of
                                                    true ->
                                                        Av = al_cdr(Ca_1),
                                                        Bv = al_cdr(Cb),
                                                        Fxr = xa_air_opt_h_eval_fx_bin(Opstr, Av, Bv),
                                                        Gar = case (Fxr =:= nil orelse Fxr =:= []) of
                                                            true -> xa_air_opt_h_eval_gen_arith(Opstr, Av, Bv);
                                                            false -> Fxr
                                                        end,
                                                        case (not (Gar =:= nil orelse Gar =:= [])) of
                                                            true ->
                                                                Rv = xa_air_opt_fx_wrap(al_cdr(Gar)),
                                                                Nf = xa_air_opt_facts_add(xa_air_opt_facts_del_unique(Facts), "fix"),
                                                                Nins_2 = xa_air_mk_inst(Dsts, "h.const", [['imm-i', Rv]], Nf, Src, Attrs),
                                                                xa_air_opt_h_cfold_insts(
                                                                    Insts,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    al_put(CvalM, D0, al_cons(fix, Rv)),
                                                                    Cb1M,
                                                                    al_cons(Nins_2, Acc),
                                                                    true
                                                                );
                                                            false ->
                                                                Cmpr = xa_air_opt_h_eval_fx_cmp(Opstr, Av, Bv),
                                                                case (Cmpr =:= nil orelse Cmpr =:= []) of
                                                                    true -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg);
                                                                    false ->
                                                                        Truth_2 = al_cdr(Cmpr),
                                                                        Nins_3 = xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, Truth_2),
                                                                        xa_air_opt_h_cfold_insts(
                                                                            Insts,
                                                                            al_wrap((I + 1)),
                                                                            N,
                                                                            CvalM,
                                                                            al_put(Cb1M, D0, case al_truthy(Truth_2) of
                                                                                true -> true;
                                                                                false -> false
                                                                            end),
                                                                            al_cons(Nins_3, Acc),
                                                                            true
                                                                        )
                                                                end
                                                        end;
                                                    false -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg)
                                                end;
                                            false -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg)
                                        end;
                                        false -> xa_air_opt_h_cfold_insts(Insts, al_wrap((I + 1)), N, CvalM, Cb1M, al_cons(Ins, Acc), Chg)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Strips "unique" and "young" ownership facts when folding a defining instruction into a constant.
xa_air_opt_facts_del_unique(Facts) ->
    xa_air_opt_attrs_del_loop(xa_air_opt_attrs_del_loop(Facts, "unique", nil), "young", nil).

%% Rewrites a conditional br terminator into an unconditional jump when its b1 condition is statically known.
xa_air_opt_cfold_term(Term, Cb1M) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
        true ->
            Args = xa_air_term_args(Term),
            COp = al_nth(0, Args),
            case (xa_air_v_op_tag(COp) =:= var) of
                true ->
                    Cv = maps:get(xa_air_v_op_arg1(COp), Cb1M, nil),
                    case (Cv =:= nil orelse Cv =:= []) of
                        true -> Term;
                        false ->
                            Tgt = case (Cv =:= true) of
                                true -> al_nth(1, Args);
                                false -> al_nth(2, Args)
                            end,
                            xa_air_mk_term("jump", [Tgt], xa_air_term_src(Term), xa_air_term_attrs(Term))
                    end;
                false -> Term
            end;
        false -> Term
    end.

%% Runs AIR-H constant folding and branch simplification across blocks in RPO order.
xa_air_opt_h_cfold_rpo_loop(Rpo, Blocks, CvalM, Cb1M, BlksM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> BlksM;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_opt_h_cfold_insts(Insts, 0, al_len(Insts), CvalM, Cb1M, nil, nil),
            Ncval = al_nth(1, Ir),
            Ncb1 = al_nth(2, Ir),
            Ichg = al_nth(3, Ir),
            Term0 = xa_air_blk_term(Blk),
            Nterm = xa_air_opt_cfold_term(Term0, Ncb1),
            Bchg = case Ichg of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Nterm =:= Term0))
            end,
            NblksM = case al_truthy(Bchg) of
                true ->
                    al_put(BlksM, B, xa_air_mk_blk(
    B,
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    al_nth(0, Ir),
    Nterm,
    xa_air_blk_attrs(Blk)
));
                false -> BlksM
            end,
            xa_air_opt_h_cfold_rpo_loop(al_cdr(Rpo), Blocks, Ncval, Ncb1, NblksM)
    end.

%% Executes AIR-H constant folding and branch simplification on a block vector and merges modified blocks.
xa_air_opt_h_cfold_with_rpo(Blocks, Blkidx, RpoOpt, Literals) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks];
        false ->
            Rpo = case (Nb =:= 1) of
                true -> [0];
                false -> case (not (RpoOpt =:= nil orelse RpoOpt =:= [])) of
                    true -> RpoOpt;
                    false -> al_car(xa_air_opt_blks_rpo(Blocks, Blkidx))
                end
            end,
            Cvals = case (Literals =:= nil orelse Literals =:= []) of
                true -> #{};
                false -> al_put(#{}, 'literal-vecs', Literals)
            end,
            BlksM = xa_air_opt_h_cfold_rpo_loop(Rpo, Blocks, Cvals, #{}, #{}),
            case (al_len(BlksM) =:= 0) of
                true -> [Blocks];
                false -> al_cons(xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil), true)
            end
    end.

%% Runs AIR-H constant folding and branch simplification without a cached RPO, returning `(blocks . changed-p)`.
xa_air_opt_h_cfold_core(Blocks, Blkidx) ->
    xa_air_opt_h_cfold_with_rpo(Blocks, Blkidx, nil, nil).

%% Standalone AIR-H constant-folding and branch-simplification pass on a function.
xa_air_opt_h_cfold(Fn) ->
    R = xa_air_opt_h_cfold_core(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(R)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(R))
    end.

%% Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
xa_air_opt_dce_rpo_loop_u(Blocks, RevRpo, UsesM, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            Nb = al_len(Blocks),
            Res = xa_air_opt_dce_rev_rpo_blks(RevRpo, Blocks, UsesM, #{}, nil),
            BlksM = al_nth(0, Res),
            Uses1 = al_nth(1, Res),
            Chg = al_nth(2, Res),
            case (Chg =:= nil orelse Chg =:= []) of
                true -> al_cons(Blocks, AnyChanged);
                false ->
                    Nblocks = xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil),
                    case ((Nb =< 1) orelse (RemIters =< 1)) of
                        true -> al_cons(Nblocks, true);
                        false -> xa_air_opt_dce_rpo_loop_u(Nblocks, RevRpo, Uses1, al_wrap((RemIters - 1)), true)
                    end
            end
    end.

%% Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
xa_air_opt_dce_rpo_loop(Blocks, RevRpo, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            UsesM = xa_air_opt_count_uses_blks(Blocks, 0, al_len(Blocks), #{}),
            xa_air_opt_dce_rpo_loop_u(Blocks, RevRpo, UsesM, RemIters, AnyChanged)
    end.

%% Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
%% with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
xa_air_opt_dce_with_rpo(Blocks, Blkidx, RpoOpt) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks];
        false ->
            RevRpo = case (Nb =:= 1) of
                true -> [0];
                false -> case (not (RpoOpt =:= nil orelse RpoOpt =:= [])) of
                    true -> lists:reverse(RpoOpt);
                    false -> lists:reverse(al_car(xa_air_opt_blks_rpo(Blocks, Blkidx)))
                end
            end,
            Dr = xa_air_opt_dce_rpo_loop(Blocks, RevRpo, 1, nil),
            case al_null(al_cdr(Dr)) of
                true -> [Blocks];
                false -> al_cons(al_car(Dr), true)
            end
    end.

%% Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
% local
% !unique: Live: !map, -> !map
% -spec xa_air_opt_dce_live_ops(any(), map()) -> map().
xa_air_opt_dce_live_ops(Wl, Live) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Live;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_dce_live_ops(Rem, Live);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> xa_air_opt_dce_live_ops(Rem, al_put(Live, al_car(al_cdr(Op)), 1));
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_dce_live_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                Live
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_dce_live_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            Live
                                        );
                                    false -> xa_air_opt_dce_live_ops(Rem, Live)
                                end;
                                false -> xa_air_opt_dce_live_ops(Rem, Live)
                            end
                        end
                    end
            end
    end.

%% Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
%% In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
% local
% !unique: Live: !map
% -spec xa_air_opt_dce_live_sweep(any(), any(), map(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_dce_live_sweep(Blocks, Todo, Live, Edits, B, Insts, I, Acc, Changed, DstTail) ->
    case (I >= 0) of
        true ->
            Ins = al_at(Insts, I),
            First = (DstTail =:= start),
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Dsts = case al_truthy(First) of
                true ->
                    case (is_list(Ia) andalso Ia =/= []) of
                        true -> al_car(Ia);
                        false -> nil
                    end;
                false -> DstTail
            end,
            Unused = ((is_list(Dsts) andalso Dsts =/= []) andalso (not maps:is_key(al_car(al_car(Dsts)), Live))),
            case (al_truthy(Unused) andalso al_pairp(al_cdr(Dsts))) of
                true -> xa_air_opt_dce_live_sweep(Blocks, Todo, Live, Edits, B, Insts, I, Acc, Changed, al_cdr(Dsts));
                false -> case (al_truthy(Unused) andalso al_truthy(xa_air_opt_dce_dead_effects_p(Ins, First))) of
                    true -> xa_air_opt_dce_live_sweep(
                        Blocks,
                        Todo,
                        Live,
                        Edits,
                        B,
                        Insts,
                        al_wrap((I - 1)),
                        case al_truthy(Changed) of
                            true -> Acc;
                            false -> xa_air_opt_dce_copy_suffix(Insts, al_wrap((I + 1)), al_wrap((al_len(Insts) - 1)), nil)
                        end,
                        true,
                        start
                    );
                    false -> Ib = case (is_list(Ia) andalso Ia =/= []) of
                        true -> al_cdr(Ia);
                        false -> nil
                    end,
                    Ic = case (is_list(Ib) andalso Ib =/= []) of
                        true -> al_cdr(Ib);
                        false -> nil
                    end,
                    xa_air_opt_dce_live_sweep(
                        Blocks,
                        Todo,
                        xa_air_opt_dce_live_ops(
                            case (is_list(Ic) andalso Ic =/= []) of
                                true -> al_car(Ic);
                                false -> nil
                            end,
                            Live
                        ),
                        Edits,
                        B,
                        Insts,
                        al_wrap((I - 1)),
                        case al_truthy(Changed) of
                            true -> al_cons(Ins, Acc);
                            false -> nil
                        end,
                        Changed,
                        start
                    )
                end
            end;
        false ->
            NextEdits = case al_truthy(Changed) of
                true ->
                    Blk = al_at(Blocks, B),
                    Ba = case (is_list(Blk) andalso Blk =/= []) of
                        true -> al_cdr(Blk);
                        false -> nil
                    end,
                    Bb = case (is_list(Ba) andalso Ba =/= []) of
                        true -> al_cdr(Ba);
                        false -> nil
                    end,
                    Bc = case (is_list(Bb) andalso Bb =/= []) of
                        true -> al_cdr(Bb);
                        false -> nil
                    end,
                    Bd = case (is_list(Bc) andalso Bc =/= []) of
                        true -> al_cdr(Bc);
                        false -> nil
                    end,
                    Be = case (is_list(Bd) andalso Bd =/= []) of
                        true -> al_cdr(Bd);
                        false -> nil
                    end,
                    Bf = case (is_list(Be) andalso Be =/= []) of
                        true -> al_cdr(Be);
                        false -> nil
                    end,
                    al_put(Edits, B, xa_air_mk_blk(
    case (is_list(Ba) andalso Ba =/= []) of
        true -> al_car(Ba);
        false -> nil
    end,
    case (is_list(Bb) andalso Bb =/= []) of
        true -> al_car(Bb);
        false -> nil
    end,
    case (is_list(Bc) andalso Bc =/= []) of
        true -> al_car(Bc);
        false -> nil
    end,
    xa_air_list_to_vec(Acc),
    case (is_list(Be) andalso Be =/= []) of
        true -> al_car(Be);
        false -> nil
    end,
    case (is_list(Bf) andalso Bf =/= []) of
        true -> al_car(Bf);
        false -> nil
    end
));
                false -> Edits
            end,
            case (Todo =:= nil orelse Todo =:= []) of
                true ->
                    case (al_len(NextEdits) =:= 0) of
                        true -> [Blocks];
                        false -> al_cons(xa_air_opt_h_merge_blks(Blocks, 0, al_len(Blocks), NextEdits, nil), true)
                    end;
                false ->
                    NextB = al_car(Todo),
                    Blk_1 = al_at(Blocks, NextB),
                    Ba_1 = case (is_list(Blk_1) andalso Blk_1 =/= []) of
                        true -> al_cdr(Blk_1);
                        false -> nil
                    end,
                    Bb_1 = case (is_list(Ba_1) andalso Ba_1 =/= []) of
                        true -> al_cdr(Ba_1);
                        false -> nil
                    end,
                    Bc_1 = case (is_list(Bb_1) andalso Bb_1 =/= []) of
                        true -> al_cdr(Bb_1);
                        false -> nil
                    end,
                    Bd_1 = case (is_list(Bc_1) andalso Bc_1 =/= []) of
                        true -> al_cdr(Bc_1);
                        false -> nil
                    end,
                    NextInsts = case (is_list(Bd_1) andalso Bd_1 =/= []) of
                        true -> al_car(Bd_1);
                        false -> nil
                    end,
                    Be_1 = case (is_list(Bd_1) andalso Bd_1 =/= []) of
                        true -> al_cdr(Bd_1);
                        false -> nil
                    end,
                    Term = case (is_list(Be_1) andalso Be_1 =/= []) of
                        true -> al_car(Be_1);
                        false -> nil
                    end,
                    xa_air_opt_dce_live_sweep(
                        Blocks,
                        al_cdr(Todo),
                        case (Term =:= nil orelse Term =:= []) of
                            true -> Live;
                            false -> xa_air_opt_dce_live_ops(xa_air_term_args(Term), Live)
                        end,
                        NextEdits,
                        NextB,
                        NextInsts,
                        al_wrap((al_len(NextInsts) - 1)),
                        nil,
                        nil,
                        start
                    )
            end
    end.

%% Start the reverse SSA sweep with no open block and a private mark set.
% local
xa_air_opt_dce_live_blks(RevRpo, Blocks) ->
    xa_air_opt_dce_live_sweep(Blocks, RevRpo, #{}, #{}, -1, nil, -1, nil, nil, start).

%% DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
% local
xa_air_opt_dce_after_prune(Pr, Exceptional) ->
    Blocks = al_nth(0, Pr),
    Nb = al_len(Blocks),
    Rpo = al_nth(3, Pr),
    case ((not al_truthy(Exceptional)) andalso (Nb =:= 1)) of
        true -> xa_air_opt_dce_live_blks([0], Blocks);
        false -> case ((not al_truthy(Exceptional)) andalso
            (is_list(Rpo) andalso Rpo =/= []) andalso
            (xa_list_len(Rpo) =:= Nb)) of
            true -> xa_air_opt_dce_live_blks(lists:reverse(Rpo), Blocks);
            false -> xa_air_opt_dce_with_rpo(Blocks, al_nth(1, Pr), Rpo)
        end
    end.

%% Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
xa_air_opt_dce_core(Blocks, Blkidx) ->
    xa_air_opt_dce_with_rpo(Blocks, Blkidx, nil).

%% Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
xa_air_opt_dce_fn(Fn) ->
    Dr = xa_air_opt_dce_core(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(Dr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Dr))
    end.

%% H-level DCE & unreachable block pruning
%% Prunes CFG-unreachable blocks and runs reverse-RPO effect-safe DCE on an AIR-H function.
xa_air_opt_h_dce(Fn) ->
    xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(Fn)).

%% Bounded Leaf Inliner at AIR-H
%% Rejects AIR-H candidates with instrumentation, a special entry ABI, or dynamic return arity.
xa_air_opt_h_inline_fn_forbidden_attr_p(Fn) ->
    Attrs = xa_air_fn_attrs(Fn),
    case xa_air_v_has_attr_p(Attrs, "noinline") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_v_has_attr_p(Attrs, "entry") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_air_v_has_attr_p(Attrs, "noguard") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_air_v_has_attr_p(Attrs, "prof-fid") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xa_air_v_has_attr_p(Attrs, "trace") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xa_air_v_has_attr_p(Attrs, "noreturn") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    xa_air_v_has_attr_p(Attrs, "var-results")
                                            end
                                    end
                            end
                    end
            end
    end.

%% Checks whether any destination SSA value carries the "unique" FBIP ownership fact (blocking inlining).
xa_air_opt_h_inline_dsts_unique_p(Dsts, Valtbl) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_dst_name(al_car(Dsts)), Valtbl), "unique")) of
            true -> true;
            false -> xa_air_opt_h_inline_dsts_unique_p(al_cdr(Dsts), Valtbl)
        end
    end.

%% Verifies that none of a candidate callee's parameters carry "unique" ownership facts.
xa_air_opt_h_inline_params_ok_p(Params, Valtbl) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> true;
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            case (al_truthy(xa_air_v_has_fact_p(xa_air_v_param_facts(P), "unique")) orelse
                al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(Nm, Valtbl), "unique"))) of
                true -> nil;
                false -> xa_air_opt_h_inline_params_ok_p(al_cdr(Params), Valtbl)
            end
    end.

%% Ensures every imm-data operand in a candidate callee references immutable data, including boxed vector literals.
xa_air_opt_h_inline_data_ok_p(Args, DataKinds) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            A = al_car(Args),
            case (xa_air_v_op_tag(A) =:= 'imm-data') of
                true ->
                    Dk = maps:get(al_str(xa_air_v_op_arg1(A)), DataKinds, nil),
                    case ((Dk =:= "string") orelse (Dk =:= "symbol") orelse (Dk =:= "bigint") orelse (Dk =:= "vec")) of
                        true -> xa_air_opt_h_inline_data_ok_p(al_cdr(Args), DataKinds);
                        false -> nil
                    end;
                false -> xa_air_opt_h_inline_data_ok_p(al_cdr(Args), DataKinds)
            end
    end.

%% Checks whether an instruction is safe to clone during AIR-H inlining: no calls, scoping/closure/case/low-level ops,
%% consuming ops, unique facts, disallowed op flags, or mutable data references. `h.refine` is allowed only in
%% multi-block DAG callees (`allow-refine-p`) and only when its input is a `val`-typed `'var` (so `bind-params`
%% always preserves `'var` invariants after parameter substitution).
xa_air_opt_h_inline_inst_ok_p(Ins, Valtbl, DataKinds, AllowRefineP) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> nil;
        false ->
            Flags = xa_air_v_op_flags(Info),
            case al_truthy(xa_air_v_any_call_op_p(Opstr)) of
                true -> nil;
                false -> case (Opstr =:= "h.refine") of
                    true -> Args = xa_air_inst_args(Ins),
                    A0 = case (is_list(Args) andalso Args =/= []) of
                        true -> al_car(Args);
                        false -> nil
                    end,
                    Ty0 = case ((not (A0 =:= nil orelse A0 =:= [])) andalso (xa_air_v_op_tag(A0) =:= var)) of
                        true -> xa_air_v_op_type(A0, Valtbl);
                        false -> nil
                    end,
                    case al_truthy(AllowRefineP) of
                        true ->
                            ((not (Ty0 =:= nil orelse Ty0 =:= [])) andalso
                                (al_str(Ty0) =:= "val") andalso
                                (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) andalso
                                (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(Ins), Valtbl))));
                        false -> nil
                    end;
                    false -> case ((Opstr =:= "h.catch.enter") orelse
                        (Opstr =:= "h.catch.exit") orelse
                        (Opstr =:= "h.arena.enter") orelse
                        (Opstr =:= "h.arena.exit") orelse
                        (Opstr =:= "h.clo.new") orelse
                        (Opstr =:= "h.case") orelse
                        (Opstr =:= "l.alloca") orelse
                        (Opstr =:= "l.clo.self") orelse
                        (Opstr =:= "l.sys") orelse
                        (Opstr =:= "l.tc.load") orelse
                        (Opstr =:= "l.tc.store")) of
                        true -> nil;
                        false -> case (not ((Flags band 1510) =:= 0)) of
                            true -> nil;
                            false -> case al_truthy(xa_air_v_is_consuming_p(Ins)) of
                                true -> nil;
                                false -> case al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique")) of
                                    true -> nil;
                                    false -> case al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(Ins), Valtbl)) of
                                        true -> nil;
                                        false -> case (not al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(Ins), DataKinds))) of
                                            true -> nil;
                                            false -> true
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Verifies that every instruction in a candidate callee block passes AIR-H inline safety checks.
xa_air_opt_h_inline_insts_ok_p(Insts, I, N, Valtbl, DataKinds, AllowRefineP) ->
    case (I >= N) of
        true -> true;
        false -> case (not al_truthy(xa_air_opt_h_inline_inst_ok_p(al_at(Insts, I), Valtbl, DataKinds, AllowRefineP))) of
            true -> nil;
            false -> xa_air_opt_h_inline_insts_ok_p(Insts, al_wrap((I + 1)), N, Valtbl, DataKinds, AllowRefineP)
        end
    end.

%% Validates a candidate callee terminator: arity-matching ret, or jump/br/switch when multi-block inlining is enabled.
xa_air_opt_h_inline_term_ok_p(Term, Nrets, DataKinds, AllowCtrlP) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false ->
            Opstr = al_str(xa_air_term_op(Term)),
            Targs = xa_air_term_args(Term),
            case al_truthy(xa_air_opt_h_inline_data_ok_p(Targs, DataKinds)) of
                true ->
                    case (Opstr =:= "ret") of
                        true -> (xa_list_len(Targs) =:= Nrets);
                        false -> case (al_truthy(AllowCtrlP) andalso
                            ((Opstr =:= "jump") orelse (Opstr =:= "br") orelse (Opstr =:= "switch"))) of
                            true -> true;
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Verifies that every 'blk-ref and 'sw-arm target in a candidate terminator resolves in the callee's blkidx.
xa_air_opt_h_inline_term_refs_valid_p(Ops, Blkidx) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false ->
            Op = al_car(Ops),
            Tag = xa_air_v_op_tag(Op),
            case (Tag =:= 'blk-ref') of
                true -> case al_null(maps:get(xa_air_v_op_arg1(Op), Blkidx, nil)) of
                    true -> nil;
                    false -> xa_air_opt_h_inline_term_refs_valid_p(al_cdr(Ops), Blkidx)
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = xa_air_v_op_arg2(Op),
                    case ((not (xa_air_v_op_tag(Bref) =:= 'blk-ref')) orelse
                        al_null(maps:get(xa_air_v_op_arg1(Bref), Blkidx, nil))) of
                        true -> nil;
                        false -> xa_air_opt_h_inline_term_refs_valid_p(al_cdr(Ops), Blkidx)
                    end;
                    false -> xa_air_opt_h_inline_term_refs_valid_p(al_cdr(Ops), Blkidx)
                end
            end
    end.

%% Checks whether block 0 has any incoming CFG edge, which disqualifies entry-block splicing during multi-block inlining.
xa_air_opt_h_inline_entry_has_pred_p(Blocks, B, Nb, Blkidx) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Succs = xa_air_opt_blk_succs(al_at(Blocks, B), Blkidx),
            case al_truthy(xa_air_opt_list_has_eq_p(Succs, 0)) of
                true -> true;
                false -> xa_air_opt_h_inline_entry_has_pred_p(Blocks, al_wrap((B + 1)), Nb, Blkidx)
            end
    end.

%% Iterative three-color DFS (gray=1, black=2) detecting back-edges from one starting block in a callee CFG.
xa_air_opt_h_inline_dfs_acyclic(Stk, Color, Blocks, Blkidx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(true, Color);
        false ->
            Top = al_car(Stk),
            B = al_car(Top),
            Rem = al_cdr(Top),
            case (Rem =:= nil orelse Rem =:= []) of
                true -> xa_air_opt_h_inline_dfs_acyclic(al_cdr(Stk), al_put(Color, B, 2), Blocks, Blkidx);
                false ->
                    S = al_car(Rem),
                    Nstk = al_cons(al_cons(B, al_cdr(Rem)), al_cdr(Stk)),
                    Sc = maps:get(S, Color, nil),
                    case ((not (Sc =:= nil orelse Sc =:= [])) andalso (Sc =:= 1)) of
                        true -> al_cons(nil, Color);
                        false -> case ((not (Sc =:= nil orelse Sc =:= [])) andalso (Sc =:= 2)) of
                            true -> xa_air_opt_h_inline_dfs_acyclic(Nstk, Color, Blocks, Blkidx);
                            false -> Ss = xa_air_opt_blk_succs(al_at(Blocks, S), Blkidx),
                            xa_air_opt_h_inline_dfs_acyclic(al_cons(al_cons(S, Ss), Nstk), al_put(Color, S, 1), Blocks, Blkidx)
                        end
                    end
            end
    end.

%% Runs three-color cycle detection across all blocks of a callee to prove its CFG is a DAG.
xa_air_opt_h_inline_acyclic_all_p(B, Nb, Color, Blocks, Blkidx) ->
    case (B >= Nb) of
        true -> true;
        false -> case (not al_null(maps:get(B, Color, nil))) of
            true -> xa_air_opt_h_inline_acyclic_all_p(al_wrap((B + 1)), Nb, Color, Blocks, Blkidx);
            false -> Ss = xa_air_opt_blk_succs(al_at(Blocks, B), Blkidx),
            Dr = xa_air_opt_h_inline_dfs_acyclic([al_cons(B, Ss)], al_put(Color, B, 1), Blocks, Blkidx),
            case al_null(al_car(Dr)) of
                true -> nil;
                false -> xa_air_opt_h_inline_acyclic_all_p(al_wrap((B + 1)), Nb, al_cdr(Dr), Blocks, Blkidx)
            end
        end
    end.

%% Proves a multi-block callee is acyclic and has an entry block with no predecessors before splicing.
xa_air_opt_h_inline_acyclic_p(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    case (not al_truthy(xa_air_opt_h_inline_entry_has_pred_p(Blocks, 0, Nb, Blkidx))) of
        true ->
            xa_air_opt_h_inline_acyclic_all_p(0, Nb, #{}, Blocks, Blkidx);
        false -> nil
    end.

%% Validates the instruction budget (`max-insts` whole-callee cap), presence of at least one return, and clone
%% safety of a DAG candidate. Multiple `ret` blocks are allowed: `xa-air-opt-h-inline-clone-term` converts each
%% into a `jump post-bname <retval>`, so all rets converge on the caller's split continuation block.
xa_air_opt_h_inline_multi_blks_ok_p(Blocks, B, Nb, Nrets, Valtbl, Blkidx, DataKinds, TotInsts, RetCount, MaxInsts) ->
    case (B >= Nb) of
        true -> (RetCount >= 1);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            Ntot = al_wrap((TotInsts + Ni)),
            Term = xa_air_blk_term(Blk),
            Nret = case (al_str(xa_air_term_op(Term)) =:= "ret") of
                true -> al_wrap((RetCount + 1));
                false -> RetCount
            end,
            case ((al_wrap((Ntot + Nb)) =< MaxInsts) andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) andalso
                al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(Blk), Valtbl)) andalso
                al_truthy(xa_air_opt_h_inline_insts_ok_p(Insts, 0, Ni, Valtbl, DataKinds, true)) andalso
                al_truthy(xa_air_opt_h_inline_term_ok_p(Term, Nrets, DataKinds, true)) andalso
                al_truthy(xa_air_opt_h_inline_term_refs_valid_p(xa_air_term_args(Term), Blkidx))) of
                true ->
                    xa_air_opt_h_inline_multi_blks_ok_p(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Nrets,
                        Valtbl,
                        Blkidx,
                        DataKinds,
                        Ntot,
                        Nret,
                        MaxInsts
                    );
                false -> nil
            end
    end.

%% Classifies a small leaf or bounded acyclic decision tree for inlining under the caller's growth budget. The raised
%% `320`-inst multi-block instruction cap and the 7..48-block window apply only to pure (`caps == 0`) callees (paired
%% with a 360-inst pure caller budget in `xa-air-opt-h-inline-insts`); impure callees keep the original `<= 35`
%% per-callee cap and the `<= 6`-block window.
xa_air_opt_h_inline_callee_ok_p(Fn, DataKinds) ->
    case al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Fn)) of
        true -> nil;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Valtbl = xa_air_fn_valtbl(Fn),
            Nrets = xa_list_len(xa_air_fn_rets(Fn)),
            PureP = (xa_air_fn_caps(Fn) =:= 0),
            MaxInsts = case al_truthy(PureP) of
                true -> 320;
                false -> 35
            end,
            case (Nb =:= 1) of
                true -> Blk0 = al_at(Blocks, 0),
                Insts = xa_air_blk_insts(Blk0),
                Term = xa_air_blk_term(Blk0),
                case (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk0), "handler"))) of
                    true ->
                        case (al_len(Insts) =< 20) of
                            true ->
                                case al_truthy(xa_air_opt_h_inline_term_ok_p(Term, Nrets, DataKinds, nil)) of
                                    true ->
                                        case (xa_list_len(xa_air_blk_params(Blk0)) =:= xa_list_len(xa_air_fn_params(Fn))) of
                                            true ->
                                                case al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(Fn), Valtbl)) of
                                                    true ->
                                                        xa_air_opt_h_inline_insts_ok_p(Insts, 0, al_len(Insts), Valtbl, DataKinds, nil);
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
                false -> case ((Nb >= 2) andalso
                    (Nrets =< 1) andalso
                    ((al_truthy(PureP) andalso (Nb =< 48)) orelse (Nb =< 6))) of
                    true -> Blk0_1 = al_at(Blocks, 0),
                    Blkidx = xa_air_fn_blkidx(Fn),
                    case (xa_list_len(xa_air_blk_params(Blk0_1)) =:= xa_list_len(xa_air_fn_params(Fn))) of
                        true ->
                            case al_truthy(xa_air_opt_h_inline_multi_blks_ok_p(Blocks, 0, Nb, Nrets, Valtbl, Blkidx, DataKinds, 0, 0, MaxInsts)) of
                                true ->
                                    xa_air_opt_h_inline_acyclic_p(Blocks, Blkidx);
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Indexes static data kinds for cloning and retains boxed literal payloads for read folding.
xa_air_opt_h_inline_build_data_kinds(DataList, Acc) ->
    case (DataList =:= nil orelse DataList =:= []) of
        true -> Acc;
        false ->
            D = al_car(DataList),
            Name = al_str(al_nth(0, D)),
            Kind = al_str(al_nth(1, D)),
            Payload = al_nth(2, D),
            Next = al_put(Acc, Name, Kind),
            xa_air_opt_h_inline_build_data_kinds(
                al_cdr(DataList),
                case ((Kind =:= "vec") andalso (is_tuple(Payload) andalso element(1, Payload) =:= al_vec)) of
                    true ->
                        Old = maps:get('literal-vecs', Acc, nil),
                        al_put(Next, 'literal-vecs', al_put(case (Old =:= nil orelse Old =:= []) of
                    true -> #{};
                    false -> Old
                end, Name, Payload));
                    false -> Next
                end
            )
    end.

%% Collects all module functions passing xa-air-opt-h-inline-callee-ok-p into a callee lookup map.
xa_air_opt_h_inline_build_cands(Fns, DataKinds, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fns),
            Nacc = case al_truthy(xa_air_opt_h_inline_callee_ok_p(Fn, DataKinds)) of
                true -> al_put(Acc, xa_air_fn_name(Fn), Fn);
                false -> Acc
            end,
            xa_air_opt_h_inline_build_cands(al_cdr(Fns), DataKinds, Nacc)
    end.

%% Verifies that call-site argument count and SSA types exactly match the callee's entry parameters.
xa_air_opt_h_inline_args_match_p(Cargs, Cparams, Valtbl) ->
    case ((Cargs =:= nil orelse Cargs =:= []) andalso (Cparams =:= nil orelse Cparams =:= [])) of
        true -> true;
        false -> case ((Cargs =:= nil orelse Cargs =:= []) orelse (Cparams =:= nil orelse Cparams =:= [])) of
            true -> nil;
            false -> Aty = xa_air_v_op_type(al_car(Cargs), Valtbl),
            Pty = xa_air_v_param_type(al_car(Cparams)),
            case ((not (Aty =:= nil orelse Aty =:= [])) andalso al_truthy(xa_air_type_eq_p(Aty, Pty))) of
                true -> xa_air_opt_h_inline_args_match_p(al_cdr(Cargs), al_cdr(Cparams), Valtbl);
                false -> nil
            end
        end
    end.

%% Verifies that call-site destination count and SSA types exactly match the callee's return signature.
xa_air_opt_h_inline_dsts_match_p(Dsts, Frets) ->
    case ((Dsts =:= nil orelse Dsts =:= []) andalso (Frets =:= nil orelse Frets =:= [])) of
        true -> true;
        false -> case ((Dsts =:= nil orelse Dsts =:= []) orelse (Frets =:= nil orelse Frets =:= [])) of
            true -> nil;
            false -> case al_truthy(xa_air_type_eq_p(xa_air_v_dst_type(al_car(Dsts)), al_car(Frets))) of
                true -> xa_air_opt_h_inline_dsts_match_p(al_cdr(Dsts), al_cdr(Frets));
                false -> nil
            end
        end
    end.

%% Substitutes a cloned callee 'var operand through the inliner's fresh-name/argument map.
xa_air_opt_h_inline_subst_op(Opnd, Subst) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= var)) of
        true ->
            Rep = maps:get(al_nth(1, Opnd), Subst, nil),
            case (Rep =:= nil orelse Rep =:= []) of
                true -> Opnd;
                false -> Rep
            end;
        false -> Opnd
    end.

%% Applies the inliner's variable-renaming map across a list of cloned callee operands.
xa_air_opt_h_inline_subst_ops(Ops, Subst, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_inline_subst_ops(
                al_cdr(Ops),
                Subst,
                al_cons(xa_air_opt_h_inline_subst_op(al_car(Ops), Subst), Acc)
            )
    end.

%% Rewrites variable names inside ("len-of" v) facts on cloned instructions, dropping the fact if replaced by a non-var.
xa_air_opt_h_inline_rename_fact(F, Subst) ->
    case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "len-of") andalso al_pairp(al_cdr(F))) of
        true ->
            Rep = xa_air_opt_h_inline_subst_op([var, al_nth(1, F)], Subst),
            case (xa_air_v_op_tag(Rep) =:= var) of
                true -> ["len-of", xa_air_v_op_arg1(Rep)];
                false -> nil
            end;
        false -> F
    end.

%% Renames all variable-bearing facts on a cloned callee instruction.
xa_air_opt_h_inline_rename_facts(Facts, Subst, Acc) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nf = xa_air_opt_h_inline_rename_fact(al_car(Facts), Subst),
            xa_air_opt_h_inline_rename_facts(
                al_cdr(Facts),
                Subst,
                case (Nf =:= nil orelse Nf =:= []) of
                    true -> Acc;
                    false -> al_cons(Nf, Acc)
                end
            )
    end.

%% Binds callee parameters to call-site args, materializing h.const temps for non-var val args to keep 'var invariants.
xa_air_opt_h_inline_bind_params(Cparams, Cargs, Src, UsedNames, CurVt, Cnt, InlSubst, Acc, Emitted) ->
    case (Cparams =:= nil orelse Cparams =:= []) of
        true -> [UsedNames, CurVt, Cnt, InlSubst, Acc, Emitted];
        false ->
            P = al_car(Cparams),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Carg = al_car(Cargs),
            case (xa_air_v_op_tag(Carg) =:= var) of
                true -> xa_air_opt_h_inline_bind_params(
                    al_cdr(Cparams),
                    al_cdr(Cargs),
                    Src,
                    UsedNames,
                    CurVt,
                    Cnt,
                    al_put(InlSubst, Pname, Carg),
                    Acc,
                    Emitted
                );
                false -> case (al_str(Pty) =:= "val") of
                    true -> Fr = xa_air_opt_fresh_var((Pname ++ "_i"), Cnt, UsedNames),
                    Tname = al_car(Fr),
                    Ncnt = al_cdr(Fr),
                    Nused = al_put(UsedNames, Tname, true),
                    Pf = xa_air_opt_h_def_proven_fact("h.const", [Carg]),
                    Nfacts = case (Pf =:= nil orelse Pf =:= []) of
                        true -> nil;
                        false -> [Pf]
                    end,
                    Cins = xa_air_mk_inst([[Tname, "val"]], "h.const", [Carg], Nfacts, Src, nil),
                    NcurVt = al_put(CurVt, Tname, [-1, "val", Nfacts, -1, -1, "h.const"]),
                    Nsubst = al_put(InlSubst, Pname, [var, Tname]),
                    xa_air_opt_h_inline_bind_params(
                        al_cdr(Cparams),
                        al_cdr(Cargs),
                        Src,
                        Nused,
                        NcurVt,
                        Ncnt,
                        Nsubst,
                        al_cons(Cins, Acc),
                        al_wrap((Emitted + 1))
                    );
                    false -> xa_air_opt_h_inline_bind_params(
                        al_cdr(Cparams),
                        al_cdr(Cargs),
                        Src,
                        UsedNames,
                        CurVt,
                        Cnt,
                        al_put(InlSubst, Pname, Carg),
                        Acc,
                        Emitted
                    )
                end
            end
    end.

%% Allocates caller-unique SSA names for a cloned instruction's destinations and records them in inl-subst and valtbl.
xa_air_opt_h_inline_rename_dsts(Cdsts, InstFacts, Op, UsedNames, CurVt, Cnt, InlSubst, Acc) ->
    case (Cdsts =:= nil orelse Cdsts =:= []) of
        true -> [lists:reverse(Acc), UsedNames, CurVt, Cnt, InlSubst];
        false ->
            D = al_car(Cdsts),
            Dname = xa_air_v_dst_name(D),
            Dty = xa_air_v_dst_type(D),
            Fr = xa_air_opt_fresh_var((Dname ++ "_i"), Cnt, UsedNames),
            Ndname = al_car(Fr),
            Ncnt = al_cdr(Fr),
            Nused = al_put(UsedNames, Ndname, true),
            NcurVt = al_put(CurVt, Ndname, [-1, Dty, InstFacts, -1, -1, Op]),
            Nsubst = al_put(InlSubst, Dname, [var, Ndname]),
            xa_air_opt_h_inline_rename_dsts(
                al_cdr(Cdsts),
                InstFacts,
                Op,
                Nused,
                NcurVt,
                Ncnt,
                Nsubst,
                al_cons([Ndname, Dty], Acc)
            )
    end.

%% Clones a callee block's instructions into the caller with fresh destinations, substituted args, renamed facts, and source spans.
xa_air_opt_h_inline_clone_insts(Cinsts, I, N, CallSrc, UsedNames, CurVt, Cnt, InlSubst, Acc) ->
    case (I >= N) of
        true -> [UsedNames, CurVt, Cnt, InlSubst, Acc];
        false ->
            Cins = al_at(Cinsts, I),
            Op = xa_air_inst_op(Cins),
            Cfacts = xa_air_inst_facts(Cins),
            Nargs = xa_air_opt_h_inline_subst_ops(xa_air_inst_args(Cins), InlSubst, nil),
            Dr = xa_air_opt_h_inline_rename_dsts(
                xa_air_inst_dsts(Cins),
                Cfacts,
                Op,
                UsedNames,
                CurVt,
                Cnt,
                InlSubst,
                nil
            ),
            Ndsts = al_nth(0, Dr),
            U1 = al_nth(1, Dr),
            Vt1 = al_nth(2, Dr),
            Cnt1 = al_nth(3, Dr),
            Sub1 = al_nth(4, Dr),
            Nfacts = xa_air_opt_h_inline_rename_facts(Cfacts, Sub1, nil),
            Csrc = begin
                S = xa_air_inst_src(Cins),
                case (S =:= nil orelse S =:= []) of
                    true -> CallSrc;
                    false -> S
                end
            end,
            Nins = xa_air_mk_inst(Ndsts, Op, Nargs, Nfacts, Csrc, xa_air_inst_attrs(Cins)),
            xa_air_opt_h_inline_clone_insts(
                Cinsts,
                al_wrap((I + 1)),
                N,
                CallSrc,
                U1,
                Vt1,
                Cnt1,
                Sub1,
                al_cons(Nins, Acc)
            )
    end.

%% Wires single-block callee return values to call destinations via ret-subst (for vars) or materialized const ops (for immediates).
xa_air_opt_h_inline_bind_rets(Dsts, Srets, Src, RetSubst, Acc, Emitted) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [RetSubst, Acc, Emitted];
        false ->
            D = al_car(Dsts),
            Dname = xa_air_v_dst_name(D),
            Dty = xa_air_v_dst_type(D),
            R = al_car(Srets),
            case (xa_air_v_op_tag(R) =:= var) of
                true -> xa_air_opt_h_inline_bind_rets(
                    al_cdr(Dsts),
                    al_cdr(Srets),
                    Src,
                    al_put(RetSubst, Dname, R),
                    Acc,
                    Emitted
                );
                false -> case (al_str(Dty) =:= "val") of
                    true -> Pf = xa_air_opt_h_def_proven_fact("h.const", [R]),
                    Nfacts = case (Pf =:= nil orelse Pf =:= []) of
                        true -> nil;
                        false -> [Pf]
                    end,
                    Cins = xa_air_mk_inst([D], "h.const", [R], Nfacts, Src, nil),
                    xa_air_opt_h_inline_bind_rets(
                        al_cdr(Dsts),
                        al_cdr(Srets),
                        Src,
                        RetSubst,
                        al_cons(Cins, Acc),
                        al_wrap((Emitted + 1))
                    );
                    false -> case ((al_str(Dty) =:= "i64") andalso (xa_air_v_op_tag(R) =:= 'imm-i')) of
                        true -> Cins_1 = xa_air_mk_inst([D], "l.add", [R, ['imm-i', 0]], nil, Src, nil),
                        xa_air_opt_h_inline_bind_rets(
                            al_cdr(Dsts),
                            al_cdr(Srets),
                            Src,
                            RetSubst,
                            al_cons(Cins_1, Acc),
                            al_wrap((Emitted + 1))
                        );
                        false -> xa_air_opt_h_inline_bind_rets(
                            al_cdr(Dsts),
                            al_cdr(Srets),
                            Src,
                            al_put(RetSubst, Dname, R),
                            Acc,
                            Emitted
                        )
                    end
                end
            end
    end.

%% Sums instruction counts across a callee's blocks to enforce the per-caller 200-inst inlining budget.
xa_air_opt_h_inline_count_insts_blks(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_opt_h_inline_count_insts_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_wrap((Acc + al_len(xa_air_blk_insts(al_at(Blocks, B)))))
            )
    end.

%% Seeds the caller's used-block-name set so cloned callee blocks and split continuations never collide.
xa_air_opt_h_inline_seed_bnames(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_opt_h_inline_seed_bnames(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_put(Acc, xa_air_blk_name(al_at(Blocks, B)), true)
            )
    end.

%% Allocates fresh caller-unique block names for every block of a multi-block callee.
xa_air_opt_h_inline_alloc_bnames(Blocks, B, Nb, UsedBnames, BCnt, BnameMap) ->
    case (B >= Nb) of
        true -> [UsedBnames, BCnt, BnameMap];
        false ->
            OldBn = xa_air_blk_name(al_at(Blocks, B)),
            Fr = xa_air_opt_fresh_var((OldBn ++ "_ib"), BCnt, UsedBnames),
            NewBn = al_car(Fr),
            Ncnt = al_cdr(Fr),
            xa_air_opt_h_inline_alloc_bnames(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_put(UsedBnames, NewBn, true),
                Ncnt,
                al_put(BnameMap, OldBn, NewBn)
            )
    end.

%% Allocates fresh SSA names for a cloned non-entry callee block's parameters and updates inl-subst and valtbl.
xa_air_opt_h_inline_rename_bparams(Bparams, UsedNames, CurVt, Cnt, InlSubst, Acc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> [lists:reverse(Acc), UsedNames, CurVt, Cnt, InlSubst];
        false ->
            P = al_car(Bparams),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Pfacts = xa_air_v_param_facts(P),
            Fr = xa_air_opt_fresh_var((Pname ++ "_i"), Cnt, UsedNames),
            Npname = al_car(Fr),
            Ncnt = al_cdr(Fr),
            Nused = al_put(UsedNames, Npname, true),
            NcurVt = al_put(CurVt, Npname, [-1, Pty, Pfacts, -1, -1, "param"]),
            Nsubst = al_put(InlSubst, Pname, [var, Npname]),
            xa_air_opt_h_inline_rename_bparams(
                al_cdr(Bparams),
                Nused,
                NcurVt,
                Ncnt,
                Nsubst,
                al_cons([Npname, Pty, Pfacts], Acc)
            )
    end.

%% Remaps a cloned 'blk-ref target label through bname-map and substitutes its block-argument operands.
xa_air_opt_h_inline_rewrite_blk_ref(Opnd, InlSubst, BnameMap) ->
    OldBn = al_nth(1, Opnd),
    NewBn = maps:get(OldBn, BnameMap, nil),
    [
        'blk-ref',
        case (NewBn =:= nil orelse NewBn =:= []) of
            true -> OldBn;
            false -> NewBn
        end,
        xa_air_opt_h_inline_subst_ops(al_nth(2, Opnd), InlSubst, nil)
    ].

%% Rewrites a single terminator operand ('var, 'blk-ref, or 'sw-arm) for a cloned callee block.
xa_air_opt_h_inline_rewrite_term_op(Opnd, InlSubst, BnameMap) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> Opnd;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_opt_h_inline_subst_op(Opnd, InlSubst);
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_opt_h_inline_rewrite_blk_ref(Opnd, InlSubst, BnameMap);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> Tgt = al_nth(2, Opnd),
                        [
                            'sw-arm',
                            al_nth(1, Opnd),
                            case ((is_list(Tgt) andalso Tgt =/= []) andalso (al_car(Tgt) =:= 'blk-ref')) of
                                true -> xa_air_opt_h_inline_rewrite_blk_ref(Tgt, InlSubst, BnameMap);
                                false -> Tgt
                            end
                        ];
                        false -> Opnd
                    end
                end
            end
    end.

%% Rewrites all operands of a cloned callee block's non-return terminator.
xa_air_opt_h_inline_rewrite_term_ops(Ops, InlSubst, BnameMap, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_inline_rewrite_term_ops(
                al_cdr(Ops),
                InlSubst,
                BnameMap,
                al_cons(xa_air_opt_h_inline_rewrite_term_op(al_car(Ops), InlSubst, BnameMap), Acc)
            )
    end.

%% Clones a multi-block callee terminator, lowering ret into a jump to the caller's split continuation block.
xa_air_opt_h_inline_clone_term(Term, PostBname, CallSrc, InlSubst, BnameMap) ->
    Opstr = al_str(xa_air_term_op(Term)),
    Targs = xa_air_term_args(Term),
    Tsrc = begin
        S = xa_air_term_src(Term),
        case (S =:= nil orelse S =:= []) of
            true -> CallSrc;
            false -> S
        end
    end,
    case (Opstr =:= "ret") of
        true ->
            Srets = xa_air_opt_h_inline_subst_ops(Targs, InlSubst, nil),
            xa_air_mk_term("jump", [['blk-ref', PostBname, Srets]], Tsrc, nil);
        false ->
            xa_air_mk_term(
                xa_air_term_op(Term),
                xa_air_opt_h_inline_rewrite_term_ops(Targs, InlSubst, BnameMap, nil),
                Tsrc,
                xa_air_term_attrs(Term)
            )
    end.

%% Clones a multi-block callee's blocks in RPO order into extra-blks-m so value renamings dominate all cloned uses.
xa_air_opt_h_inline_clone_blks_rpo(Crpo, Cblocks, BnameMap, PostBname, CallSrc, UsedNames, CurVt, Cnt, InlSubst, NextBid, ExtraBlksM) ->
    case (Crpo =:= nil orelse Crpo =:= []) of
        true -> [UsedNames, CurVt, Cnt, InlSubst, NextBid, ExtraBlksM];
        false ->
            Cb = al_car(Crpo),
            Cblk = al_at(Cblocks, Cb),
            NewBn = maps:get(xa_air_blk_name(Cblk), BnameMap, nil),
            Pr = case (Cb =:= 0) of
                true -> [nil, UsedNames, CurVt, Cnt, InlSubst];
                false -> xa_air_opt_h_inline_rename_bparams(xa_air_blk_params(Cblk), UsedNames, CurVt, Cnt, InlSubst, nil)
            end,
            Nbparams = al_nth(0, Pr),
            Cinsts = xa_air_blk_insts(Cblk),
            Cl = xa_air_opt_h_inline_clone_insts(
                Cinsts,
                0,
                al_len(Cinsts),
                CallSrc,
                al_nth(1, Pr),
                al_nth(2, Pr),
                al_nth(3, Pr),
                al_nth(4, Pr),
                nil
            ),
            Ninsts = xa_air_list_to_vec(lists:reverse(al_nth(4, Cl))),
            Nterm = xa_air_opt_h_inline_clone_term(xa_air_blk_term(Cblk), PostBname, CallSrc, al_nth(3, Cl), BnameMap),
            _Th1 = Cblk,
            _Th2 = xa_air_blk_attrs(_Th1),
            _Th3 = xa_air_mk_blk(NextBid, NewBn, Nbparams, Ninsts, Nterm, _Th2),
            _Th4 = al_put(ExtraBlksM, NextBid, _Th3),
            xa_air_opt_h_inline_clone_blks_rpo(
                al_cdr(Crpo),
                Cblocks,
                BnameMap,
                PostBname,
                CallSrc,
                al_nth(0, Cl),
                al_nth(1, Cl),
                al_nth(2, Cl),
                al_nth(3, Cl),
                al_wrap((NextBid + 1)),
                _Th4
            )
    end.

%% Scans a caller block to inline eligible direct calls (enforcing caps, noinline, unique facts, types, and the 200-inst cap),
%% splicing single-block leaves inline and splitting the block around cloned multi-block DAG callees.
xa_air_opt_h_inline_insts(Insts, I, N, CallerName, CallerCaps, CandMap, CurBid, CurBname, CurBparams, CurBattrs, OrigNb, UsedNames, CurVt, Cnt, UsedBnames, BCnt, NextBid, RetSubst, Added, BlksM, ExtraBlksM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(Acc)),
                CurBid,
                CurBname,
                CurBparams,
                CurBattrs,
                UsedNames,
                CurVt,
                Cnt,
                UsedBnames,
                BCnt,
                NextBid,
                RetSubst,
                Added,
                BlksM,
                ExtraBlksM,
                Chg
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins = case (al_len(RetSubst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, RetSubst)
            end,
            SubChg = (not (Ins =:= Orig)),
            Op = xa_air_inst_op(Ins),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            Callee = case ((Opstr =:= "call") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "noinline"))) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "cap"))) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "caps"))) andalso
                (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) andalso
                (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(Dsts, CurVt)))) of
                true ->
                    Cn = al_str(xa_air_v_op_arg1(al_car(Args))),
                    case (Cn =:= CallerName) of
                        true -> nil;
                        false -> maps:get(Cn, CandMap, nil)
                    end;
                false -> nil
            end,
            case (Callee =:= nil orelse Callee =:= []) of
                true ->
                    xa_air_opt_h_inline_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        CallerName,
                        CallerCaps,
                        CandMap,
                        CurBid,
                        CurBname,
                        CurBparams,
                        CurBattrs,
                        OrigNb,
                        UsedNames,
                        CurVt,
                        Cnt,
                        UsedBnames,
                        BCnt,
                        NextBid,
                        RetSubst,
                        Added,
                        BlksM,
                        ExtraBlksM,
                        al_cons(Ins, Acc),
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> SubChg end
                    );
                false ->
                    CalleeCaps = begin
                        C = xa_air_fn_caps(Callee),
                        case is_number(C) of
                            true -> C;
                            false -> 0
                        end
                    end,
                    Cargs = al_cdr(Args),
                    Cblocks = xa_air_fn_blocks(Callee),
                    Cnb = al_len(Cblocks),
                    Cblk0 = al_at(Cblocks, 0),
                    Cparams = xa_air_blk_params(Cblk0),
                    TotCni = case (Cnb =:= 1) of
                        true -> al_len(xa_air_blk_insts(Cblk0));
                        false -> xa_air_opt_h_inline_count_insts_blks(Cblocks, 0, Cnb, 0)
                    end,
                    EstMax = al_wrap((TotCni + al_wrap((xa_list_len(Cargs) + al_wrap((xa_list_len(Dsts) + Cnb)))))),
                    RetsOk = case (Cnb =:= 1) of
                        true -> (xa_list_len(Dsts) =:= xa_list_len(xa_air_term_args(xa_air_blk_term(Cblk0))));
                        false -> ((xa_list_len(Dsts) =< 1) andalso (xa_list_len(Dsts) =:= xa_list_len(xa_air_fn_rets(Callee))))
                    end,
                    CallerBudget = case (CalleeCaps =:= 0) of
                        true -> 360;
                        false -> 200
                    end,
                    CanInline = case al_truthy(xa_air_cap_allowed_p(CalleeCaps, CallerCaps)) of
                        true ->
                            case (al_wrap((Added + EstMax)) =< CallerBudget) of
                                true ->
                                    case al_truthy(xa_air_opt_h_inline_args_match_p(Cargs, Cparams, CurVt)) of
                                        true ->
                                            case al_truthy(RetsOk) of
                                                true ->
                                                    xa_air_opt_h_inline_dsts_match_p(Dsts, xa_air_fn_rets(Callee));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    case (CanInline =:= nil orelse CanInline =:= []) of
                        true -> xa_air_opt_h_inline_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            CallerName,
                            CallerCaps,
                            CandMap,
                            CurBid,
                            CurBname,
                            CurBparams,
                            CurBattrs,
                            OrigNb,
                            UsedNames,
                            CurVt,
                            Cnt,
                            UsedBnames,
                            BCnt,
                            NextBid,
                            RetSubst,
                            Added,
                            BlksM,
                            ExtraBlksM,
                            al_cons(Ins, Acc),
                            case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SubChg end
                        );
                        false -> case (Cnb =:= 1) of
                            true -> Cinsts = xa_air_blk_insts(Cblk0),
                            Cni = al_len(Cinsts),
                            RetArgs = xa_air_term_args(xa_air_blk_term(Cblk0)),
                            Csrc = xa_air_inst_src(Ins),
                            Bp = xa_air_opt_h_inline_bind_params(Cparams, Cargs, Csrc, UsedNames, CurVt, Cnt, #{}, Acc, 0),
                            Cl = xa_air_opt_h_inline_clone_insts(
                                Cinsts,
                                0,
                                Cni,
                                Csrc,
                                al_nth(0, Bp),
                                al_nth(1, Bp),
                                al_nth(2, Bp),
                                al_nth(3, Bp),
                                al_nth(4, Bp)
                            ),
                            Srets = xa_air_opt_h_inline_subst_ops(RetArgs, al_nth(3, Cl), nil),
                            Br = xa_air_opt_h_inline_bind_rets(Dsts, Srets, Csrc, RetSubst, al_nth(4, Cl), 0),
                            NetAdded = al_wrap((al_wrap((Cni + al_wrap((al_nth(5, Bp) + al_nth(2, Br))))) - 1)),
                            xa_air_opt_h_inline_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                CallerName,
                                CallerCaps,
                                CandMap,
                                CurBid,
                                CurBname,
                                CurBparams,
                                CurBattrs,
                                OrigNb,
                                al_nth(0, Cl),
                                al_nth(1, Cl),
                                al_nth(2, Cl),
                                UsedBnames,
                                BCnt,
                                NextBid,
                                al_nth(0, Br),
                                al_wrap((Added + NetAdded)),
                                BlksM,
                                ExtraBlksM,
                                al_nth(1, Br),
                                true
                            );
                            false -> Csrc_1 = xa_air_inst_src(Ins),
                            Bp_1 = xa_air_opt_h_inline_bind_params(Cparams, Cargs, Csrc_1, UsedNames, CurVt, Cnt, #{}, Acc, 0),
                            U1 = al_nth(0, Bp_1),
                            Vt1 = al_nth(1, Bp_1),
                            Cnt1 = al_nth(2, Bp_1),
                            InlSub1 = al_nth(3, Bp_1),
                            PreAcc = al_nth(4, Bp_1),
                            BpEmit = al_nth(5, Bp_1),
                            Abn = xa_air_opt_h_inline_alloc_bnames(Cblocks, 0, Cnb, UsedBnames, BCnt, #{}),
                            Ub1 = al_nth(0, Abn),
                            Bc1 = al_nth(1, Abn),
                            BnameMap = al_nth(2, Abn),
                            PostFr = xa_air_opt_fresh_var((CurBname ++ "_post"), Bc1, Ub1),
                            PostBn = al_car(PostFr),
                            Bc2 = al_cdr(PostFr),
                            Ub2 = al_put(Ub1, PostBn, true),
                            Cb0Bn = maps:get(xa_air_blk_name(Cblk0), BnameMap, nil),
                            PreTerm = xa_air_mk_term("jump", [['blk-ref', Cb0Bn, nil]], Csrc_1, nil),
                            PreBlk = xa_air_mk_blk(
                                CurBid,
                                CurBname,
                                CurBparams,
                                xa_air_list_to_vec(lists:reverse(PreAcc)),
                                PreTerm,
                                CurBattrs
                            ),
                            BlksM1 = case (CurBid < OrigNb) of
                                true -> al_put(BlksM, CurBid, PreBlk);
                                false -> BlksM
                            end,
                            Ex1 = case (CurBid >= OrigNb) of
                                true -> al_put(ExtraBlksM, CurBid, PreBlk);
                                false -> ExtraBlksM
                            end,
                            Crpo = al_car(xa_air_opt_blks_rpo(Cblocks, xa_air_fn_blkidx(Callee))),
                            Clb = xa_air_opt_h_inline_clone_blks_rpo(
                                Crpo,
                                Cblocks,
                                BnameMap,
                                PostBn,
                                Csrc_1,
                                U1,
                                Vt1,
                                Cnt1,
                                InlSub1,
                                NextBid,
                                Ex1
                            ),
                            U2 = al_nth(0, Clb),
                            Vt2 = al_nth(1, Clb),
                            Cnt2 = al_nth(2, Clb),
                            NextBid1 = al_nth(4, Clb),
                            Ex2 = al_nth(5, Clb),
                            PostBid = NextBid1,
                            NextBid2 = al_wrap((PostBid + 1)),
                            PostParams = case (is_list(Dsts) andalso Dsts =/= []) of
                                true ->
                                    D0 = al_car(Dsts),
                                    [[xa_air_v_dst_name(D0), xa_air_v_dst_type(D0), xa_air_inst_facts(Ins)]];
                                false -> nil
                            end,
                            NetAdded_1 = al_wrap((TotCni + al_wrap((BpEmit + Cnb)))),
                            xa_air_opt_h_inline_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                CallerName,
                                CallerCaps,
                                CandMap,
                                PostBid,
                                PostBn,
                                PostParams,
                                nil,
                                OrigNb,
                                U2,
                                Vt2,
                                Cnt2,
                                Ub2,
                                Bc2,
                                NextBid2,
                                RetSubst,
                                al_wrap((Added + NetAdded_1)),
                                BlksM1,
                                Ex2,
                                nil,
                                true
                            )
                        end
                    end
            end
    end.

%% Walks caller blocks in RPO order to inline calls, rewrite terminators with ret-subst, and collect split blocks.
xa_air_opt_h_inline_rpo_loop(Rpo, Blocks, OrigNb, CallerName, CallerCaps, CandMap, UsedNames, CurVt, Cnt, UsedBnames, BCnt, NextBid, RetSubst, Added, BlksM, ExtraBlksM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [RetSubst, BlksM, ExtraBlksM, NextBid];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_opt_h_inline_insts(
                Insts,
                0,
                al_len(Insts),
                CallerName,
                CallerCaps,
                CandMap,
                B,
                xa_air_blk_name(Blk),
                xa_air_blk_params(Blk),
                xa_air_blk_attrs(Blk),
                OrigNb,
                UsedNames,
                CurVt,
                Cnt,
                UsedBnames,
                BCnt,
                NextBid,
                RetSubst,
                Added,
                BlksM,
                ExtraBlksM,
                nil,
                nil
            ),
            Ninsts = al_nth(0, Ir),
            FinBid = al_nth(1, Ir),
            FinBn = al_nth(2, Ir),
            FinBp = al_nth(3, Ir),
            FinBa = al_nth(4, Ir),
            U1 = al_nth(5, Ir),
            Vt1 = al_nth(6, Ir),
            Cnt1 = al_nth(7, Ir),
            Ub1 = al_nth(8, Ir),
            Bc1 = al_nth(9, Ir),
            Nbid1 = al_nth(10, Ir),
            Rsub1 = al_nth(11, Ir),
            Add1 = al_nth(12, Ir),
            BlksM1 = al_nth(13, Ir),
            Ex1 = al_nth(14, Ir),
            Ichg = al_nth(15, Ir),
            Term0 = xa_air_blk_term(Blk),
            Nterm = xa_air_opt_subst_term(Term0, Rsub1),
            Bchg = case Ichg of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Nterm =:= Term0))
            end,
            FinBlk = case (al_truthy(Bchg) orelse (FinBid >= OrigNb)) of
                true -> xa_air_mk_blk(FinBid, FinBn, FinBp, Ninsts, Nterm, FinBa);
                false -> nil
            end,
            NblksM = case ((FinBid < OrigNb) andalso (not (FinBlk =:= nil orelse FinBlk =:= []))) of
                true -> al_put(BlksM1, FinBid, FinBlk);
                false -> BlksM1
            end,
            Nex = case (FinBid >= OrigNb) of
                true -> al_put(Ex1, FinBid, FinBlk);
                false -> Ex1
            end,
            xa_air_opt_h_inline_rpo_loop(
                al_cdr(Rpo),
                Blocks,
                OrigNb,
                CallerName,
                CallerCaps,
                CandMap,
                U1,
                Vt1,
                Cnt1,
                Ub1,
                Bc1,
                Nbid1,
                Rsub1,
                Add1,
                NblksM,
                Nex
            )
    end.

%% Converts a block vector into a reversed list for O(N) appending of newly cloned inline blocks.
xa_air_opt_vec_to_rev_list(V, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_air_opt_vec_to_rev_list(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Acc))
    end.

%% Appends newly cloned callee and continuation blocks in ID order onto the caller's block vector.
xa_air_opt_h_inline_append_extra(B, EndB, ExtraBlksM, Acc) ->
    case (B >= EndB) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_opt_h_inline_append_extra(
                al_wrap((B + 1)),
                EndB,
                ExtraBlksM,
                al_cons(maps:get(B, ExtraBlksM, nil), Acc)
            )
    end.

%% Runs bounded leaf and small-DAG AIR-H inlining on one caller function and rebuilds metadata if modified.
xa_air_opt_h_inline_fn(Fn, CandMap) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> Fn;
        false ->
            Valtbl = begin
                V = xa_air_fn_valtbl(Fn),
                case is_map(V) of
                    true -> V;
                    false -> #{}
                end
            end,
            UsedNames = Valtbl,
            UsedBnames = xa_air_opt_h_inline_seed_bnames(Blocks, 0, Nb, #{}),
            CallerCaps = begin
                C = xa_air_fn_caps(Fn),
                case is_number(C) of
                    true -> C;
                    false -> 0
                end
            end,
            Rpo = case (Nb =:= 1) of
                true -> [0];
                false -> al_car(xa_air_opt_blks_rpo(Blocks, xa_air_fn_blkidx(Fn)))
            end,
            Rr = xa_air_opt_h_inline_rpo_loop(
                Rpo,
                Blocks,
                Nb,
                xa_air_fn_name(Fn),
                CallerCaps,
                CandMap,
                UsedNames,
                Valtbl,
                0,
                UsedBnames,
                0,
                Nb,
                #{},
                0,
                #{},
                #{}
            ),
            RetSubst = al_nth(0, Rr),
            BlksM = al_nth(1, Rr),
            ExtraBlksM = al_nth(2, Rr),
            EndBid = al_nth(3, Rr),
            case ((al_len(BlksM) =:= 0) andalso (al_len(ExtraBlksM) =:= 0) andalso (al_len(RetSubst) =:= 0)) of
                true -> Fn;
                false ->
                    Blks0 = case (al_len(BlksM) =:= 0) of
                        true -> Blocks;
                        false -> xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil)
                    end,
                    Blks1 = case (al_len(ExtraBlksM) =:= 0) of
                        true -> Blks0;
                        false ->
                            xa_air_opt_h_inline_append_extra(
                                Nb,
                                EndBid,
                                ExtraBlksM,
                                xa_air_opt_vec_to_rev_list(Blks0, 0, al_len(Blks0), nil)
                            )
                    end,
                    Blks2 = case (al_len(RetSubst) =:= 0) of
                        true -> Blks1;
                        false -> xa_air_opt_apply_subst_blks(Blks1, 0, al_len(Blks1), RetSubst, nil)
                    end,
                    xa_air_opt_rebuild_fn(Fn, Blks2)
            end
    end.

%% Applies AIR-H inlining to every function in a module's function list, preserving list identity when unchanged.
xa_air_opt_h_inline_fns_loop(Fns, Orig, CandMap, Acc, Chg) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> Orig
            end;
        false ->
            Fn = al_car(Fns),
            Nfn = xa_air_opt_h_inline_fn(Fn, CandMap),
            xa_air_opt_h_inline_fns_loop(
                al_cdr(Fns),
                Orig,
                CandMap,
                al_cons(Nfn, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nfn =:= Fn)) end
            )
    end.

%% True when `callee` is a pure, single-return, non-forbidden acyclic callee whose tailcall we may devirtualize into
%% a plain `call` + `ret` sequence (so the existing inliner can splice it into the caller's block). Multi-block pure
%% DAG callees are allowed since `cand-map` already validates acyclicity, zero calls/tailcalls, and `<= 320` insts
%% (within the 360-inst pure caller budget). Callsite additionally requires `(null attrs)` to preserve `ret-guard`.
xa_air_opt_h_tc_devirt_ok_p(Callee) ->
    ((not (Callee =:= nil orelse Callee =:= [])) andalso
        (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Callee))) andalso
        (xa_air_fn_caps(Callee) =:= 0) andalso
        (xa_list_len(xa_air_fn_rets(Callee)) =:= 1)).

%% Rewrite one caller block whose terminator is `(tailcall (sym <leaf>) args...)` to the same block with a
%% trailing `(= tcd_N val (call (sym <leaf>) args...))` instruction and a `(ret (var tcd_N))` terminator.
%% Returns `(blk used-names cnt)`; unchanged when no eligible tailcall.
xa_air_opt_h_tc_devirt_blk(Blk, CallerName, CallerRets, CandMap, UsedNames, Cnt) ->
    Term = xa_air_blk_term(Blk),
    case (Term =:= nil orelse Term =:= []) of
        true -> [Blk, UsedNames, Cnt];
        false ->
            Opstr = al_str(xa_air_term_op(Term)),
            IsTc = ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")),
            Targs = case al_truthy(IsTc) of
                true -> xa_air_term_args(Term);
                false -> nil
            end,
            First = case (is_list(Targs) andalso Targs =/= []) of
                true -> al_car(Targs);
                false -> nil
            end,
            Cnm = case (al_truthy(IsTc) andalso
                (not (First =:= nil orelse First =:= [])) andalso
                (xa_air_v_op_tag(First) =:= 'imm-sym')) of
                true -> al_str(xa_air_v_op_arg1(First));
                false -> nil
            end,
            Callee = case ((Cnm =:= nil orelse Cnm =:= []) orelse (Cnm =:= CallerName)) of
                true -> nil;
                false -> maps:get(Cnm, CandMap, nil)
            end,
            Ok = case (not (Callee =:= nil orelse Callee =:= [])) of
                true ->
                    case al_null(xa_air_term_attrs(Term)) of
                        true ->
                            case al_truthy(xa_air_opt_h_tc_devirt_ok_p(Callee)) of
                                true ->
                                    ((xa_list_len(CallerRets) =:= 1) andalso
                                        (al_car(CallerRets) =:= al_car(xa_air_fn_rets(Callee))));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (not al_truthy(Ok)) of
                true -> [Blk, UsedNames, Cnt];
                false ->
                    Dty = al_car(CallerRets),
                    Tsrc = xa_air_term_src(Term),
                    Fr = xa_air_opt_fresh_var("tcd_", Cnt, UsedNames),
                    Dname = al_car(Fr),
                    Ncnt = al_cdr(Fr),
                    Nused = al_put(UsedNames, Dname, true),
                    Dst = [Dname, Dty, nil],
                    CallIns = xa_air_mk_inst([Dst], "call", Targs, nil, Tsrc, nil),
                    OldInsts = xa_air_blk_insts(Blk),
                    Ni = al_len(OldInsts),
                    NewInsts = xa_air_list_to_vec(lists:reverse(al_cons(CallIns, xa_air_opt_vec_to_rev_list(OldInsts, 0, Ni, nil)))),
                    NewTerm = xa_air_mk_term("ret", [[var, Dname]], Tsrc, nil),
                    NewBlk = xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        NewInsts,
                        NewTerm,
                        xa_air_blk_attrs(Blk)
                    ),
                    [NewBlk, Nused, Ncnt]
            end
    end.

%% Walk every block of `fn` running `xa-air-opt-h-tc-devirt-blk`; if any changed, rebuild the function.
xa_air_opt_h_tc_devirt_fn_loop(Blocks, I, N, CallerName, CallerRets, CandMap, UsedNames, Cnt, Acc, Chg) ->
    case (I >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), Chg];
        false ->
            Blk = al_at(Blocks, I),
            Dr = xa_air_opt_h_tc_devirt_blk(Blk, CallerName, CallerRets, CandMap, UsedNames, Cnt),
            Nb = al_nth(0, Dr),
            Nused = al_nth(1, Dr),
            Ncnt = al_nth(2, Dr),
            xa_air_opt_h_tc_devirt_fn_loop(
                Blocks,
                al_wrap((I + 1)),
                N,
                CallerName,
                CallerRets,
                CandMap,
                Nused,
                Ncnt,
                al_cons(Nb, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nb =:= Blk)) end
            )
    end.

%% Apply the tailcall-to-call+ret devirtualization across one caller's blocks and rebuild metadata if changed.
xa_air_opt_h_tc_devirt_fn(Fn, CandMap) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Used = begin
        V = xa_air_fn_valtbl(Fn),
        case is_map(V) of
            true -> V;
            false -> #{}
        end
    end,
    Dr = xa_air_opt_h_tc_devirt_fn_loop(
        Blocks,
        0,
        Nb,
        xa_air_fn_name(Fn),
        xa_air_fn_rets(Fn),
        CandMap,
        Used,
        0,
        nil,
        nil
    ),
    case al_null(al_nth(1, Dr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_nth(0, Dr))
    end.

%% Devirt every function in the module list before the main inliner runs, preserving list identity when unchanged.
xa_air_opt_h_tc_devirt_fns_loop(Fns, Orig, CandMap, Acc, Chg) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> Orig
            end;
        false ->
            Fn = al_car(Fns),
            Nfn = xa_air_opt_h_tc_devirt_fn(Fn, CandMap),
            xa_air_opt_h_tc_devirt_fns_loop(
                al_cdr(Fns),
                Orig,
                CandMap,
                al_cons(Nfn, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nfn =:= Fn)) end
            )
    end.

%% Inline bounded calls among functions sharing the same data namespace, including a fused worker slice. Runs the
%% tailcall-to-call+ret devirtualization pre-pass first so tailcalls into pure leaf / multi-block pure DAG callees
%% become direct calls the inliner can splice. Rebuilds `cand-map` and runs a bounded second pass only when pass 1
%% actually changed a function so 2-hop pure DAG chains (A -> B -> C) collapse cleanly without wasting compile time.
xa_air_opt_h_inline_local_fns(Funcs, DataKinds) ->
    CandMap = xa_air_opt_h_inline_build_cands(Funcs, DataKinds, #{}),
    case (al_len(CandMap) =:= 0) of
        true -> Funcs;
        false ->
            DevirtFns = xa_air_opt_h_tc_devirt_fns_loop(Funcs, Funcs, CandMap, nil, nil),
            CandMap2 = case (DevirtFns =:= Funcs) of
                true -> CandMap;
                false -> xa_air_opt_h_inline_build_cands(DevirtFns, DataKinds, #{})
            end,
            Pass1 = xa_air_opt_h_inline_fns_loop(DevirtFns, DevirtFns, CandMap2, nil, nil),
            case (Pass1 =:= DevirtFns) of
                true -> Pass1;
                false ->
                    CandP1 = xa_air_opt_h_inline_build_cands(Pass1, DataKinds, #{}),
                    Devirt2 = case (al_len(CandP1) =:= 0) of
                        true -> Pass1;
                        false -> xa_air_opt_h_tc_devirt_fns_loop(Pass1, Pass1, CandP1, nil, nil)
                    end,
                    CandMap3 = case (Devirt2 =:= Pass1) of
                        true -> CandP1;
                        false -> xa_air_opt_h_inline_build_cands(Devirt2, DataKinds, #{})
                    end,
                    case (al_len(CandMap3) =:= 0) of
                        true -> Devirt2;
                        false -> xa_air_opt_h_inline_fns_loop(Devirt2, Devirt2, CandMap3, nil, nil)
                    end
            end
    end.

%% Resolve a statically made closure through the caller's SSA table, without following phi or mutable loads.
xa_air_opt_h_known_clo_origin(Opnd, Caller) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Ve = maps:get(xa_air_v_op_arg1(Opnd), xa_air_fn_valtbl(Caller), nil),
            case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_nth(5, Ve) =:= "h.clo.new"))) of
                true -> nil;
                false -> al_at(xa_air_blk_insts(al_at(xa_air_fn_blocks(Caller), al_nth(3, Ve))), al_nth(4, Ve))
            end
    end.

%% Recognize the fixed-arity, capture-free, scalar closure ABI that is interchangeable with a direct call.
xa_air_opt_h_known_clo_call(Args, Caller, Targets) ->
    Origin = xa_air_opt_h_known_clo_origin(al_car(Args), Caller),
    Ca = case (Origin =:= nil orelse Origin =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Origin)
    end,
    case ((Ca =:= nil orelse Ca =:= []) orelse al_pairp(al_cdr(Ca))) of
        true -> nil;
        false ->
            Callee = maps:get(xa_air_v_callee_name(Ca), Targets, nil),
            case ((not (Callee =:= nil orelse Callee =:= [])) andalso
                al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Callee), xa_air_fn_valtbl(Caller)))) of
                true -> al_cons(al_car(Ca), al_cdr(Args));
                false -> nil
            end
    end.

%% Keep only semantic-free dynamic call attributes; never bypass an explicit noinline or effect override.
xa_air_opt_h_known_clo_attrs_p(Attrs) ->
    ((Attrs =:= nil orelse Attrs =:= []) orelse
        (al_null(al_cdr(Attrs)) andalso
            al_pairp(al_car(Attrs)) andalso
            ((al_car(al_car(Attrs)) =:= "pure") orelse (al_car(Attrs) =:= ["cap", "dyn"])))).

%% Scan only instructions which might call a closure, avoiding operand/destination loads on other ops.
xa_air_opt_h_known_clo_inst(Ins, Caller, Targets) ->
    Op = xa_air_inst_op(Ins),
    case ((Op =:= "call.clo") orelse
        ((Op =:= "call.rt") andalso (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= "rt_b_funcall"))) of
        true ->
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            Cargs = case (Op =:= "call.clo") of
                true -> Args;
                false -> al_cdr(Args)
            end,
            case ((is_list(Cargs) andalso Cargs =/= []) andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (xa_air_v_dst_type(al_car(Dsts)) =:= "val") andalso
                al_truthy(xa_air_opt_h_known_clo_attrs_p(xa_air_inst_attrs(Ins)))) of
                true ->
                    Direct = xa_air_opt_h_known_clo_call(Cargs, Caller, Targets),
                    case (Direct =:= nil orelse Direct =:= []) of
                        true -> Ins;
                        false -> xa_air_mk_inst(Dsts, "call", Direct, xa_air_inst_facts(Ins), xa_air_inst_src(Ins), nil)
                    end;
                false -> Ins
            end;
        false -> Ins
    end.

%% A scalar closure target already clears the MV marker. Keep actual type guards and their error order.
xa_air_opt_h_known_clo_term(Term, Caller, Targets) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso (xa_air_term_op(Term) =:= "tailcall.clo")) of
        true ->
            Attrs = xa_air_term_attrs(Term),
            Guard = xa_air_v_get_attr(Attrs, "ret-guard"),
            Rest = case (al_pairp(al_car(Attrs)) andalso (al_car(al_car(Attrs)) =:= "ret-guard")) of
                true -> al_cdr(Attrs);
                false -> Attrs
            end,
            Direct = case al_truthy(xa_air_opt_h_known_clo_attrs_p(Rest)) of
                true -> xa_air_opt_h_known_clo_call(xa_air_term_args(Term), Caller, Targets);
                false -> nil
            end,
            case (Direct =:= nil orelse Direct =:= []) of
                true -> Term;
                false ->
                    xa_air_mk_term(
                        "tailcall",
                        Direct,
                        xa_air_term_src(Term),
                        case ((Guard =:= nil orelse Guard =:= []) orelse (al_cdr(Guard) =:= "any")) of
                            true -> nil;
                            false -> [["ret-guard", al_cdr(Guard)]]
                        end
                    )
            end;
        false -> Term
    end.

%% Rewrite known closure dispatches in one block; preserve the original vector on no change.
xa_air_opt_h_known_clo_insts(Insts, I, N, Caller, Targets, Acc, Changed) ->
    case (I >= N) of
        true ->
            case al_truthy(Changed) of
                true -> xa_air_list_to_vec(lists:reverse(Acc));
                false -> Insts
            end;
        false ->
            Ins = al_at(Insts, I),
            Next = xa_air_opt_h_known_clo_inst(Ins, Caller, Targets),
            xa_air_opt_h_known_clo_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Caller,
                Targets,
                al_cons(Next, Acc),
                case Changed of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (Ins =:= Next))
                end
            )
    end.

%% Find a local scalar tail target whose ABI already clears the multiple-value marker.
xa_air_opt_h_scalar_tail_target(Term, Targets) ->
    Op = xa_air_term_op(Term),
    case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
        true -> maps:get(xa_air_v_callee_name(xa_air_term_args(Term)), Targets, nil);
        false -> nil
    end.

%% Drop only the truncation-only guard on a fixed scalar target; preserve all real type guards.
xa_air_opt_h_scalar_tail_term(Term, Targets) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso
        (xa_air_term_attrs(Term) =:= [["ret-guard", "any"]]) andalso
        al_truthy(xa_air_opt_h_scalar_tail_target(Term, Targets))) of
        true -> xa_air_mk_term(xa_air_term_op(Term), xa_air_term_args(Term), xa_air_term_src(Term), nil);
        false -> Term
    end.

%% Collect only changed blocks so a function with no specialized calls needs no metadata rebuild.
xa_air_opt_h_known_clo_blks(Blocks, B, Nb, Caller, Targets, Changes) ->
    case (B >= Nb) of
        true -> Changes;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            I1 = xa_air_opt_h_known_clo_insts(Insts, 0, al_len(Insts), Caller, Targets, nil, nil),
            T1 = xa_air_opt_h_scalar_tail_term(xa_air_opt_h_known_clo_term(Term, Caller, Targets), Targets),
            xa_air_opt_h_known_clo_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Caller,
                Targets,
                case ((Insts =:= I1) andalso (Term =:= T1)) of
                    true -> Changes;
                    false -> al_put(Changes, B, xa_air_mk_blk(B, xa_air_blk_name(Blk), xa_air_blk_params(Blk), I1, T1, xa_air_blk_attrs(Blk)))
                end
            )
    end.

%% Drop an unused known static closure. M4b materializes it as an address, not a heap allocation.
xa_air_opt_h_known_clo_dead_p(Ins, Uses, Targets) ->
    case (xa_air_inst_op(Ins) =:= "h.clo.new") of
        true ->
            case al_null(al_cdr(xa_air_inst_args(Ins))) of
                true ->
                    case maps:is_key(xa_air_v_callee_name(xa_air_inst_args(Ins)), Targets) of
                        true ->
                            xa_air_opt_all_dsts_unused_p(xa_air_inst_dsts(Ins), Uses);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Keep every live closure and all potentially allocating captured closures in the rebuilt block.
xa_air_opt_h_known_clo_live_insts(Insts, I, N, Uses, Targets, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Insts, I),
            xa_air_opt_h_known_clo_live_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Uses,
                Targets,
                case al_truthy(xa_air_opt_h_known_clo_dead_p(Ins, Uses, Targets)) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end
            )
    end.

%% Remove now-unused static closure materializations only after counting uses across the whole rewritten CFG.
xa_air_opt_h_known_clo_live_blks(Blocks, B, Nb, Uses, Targets, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Next = xa_air_opt_h_known_clo_live_insts(Insts, 0, al_len(Insts), Uses, Targets, nil),
            xa_air_opt_h_known_clo_live_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Uses,
                Targets,
                al_cons(xa_air_mk_blk(
                    B,
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    Next,
                    xa_air_blk_term(Blk),
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

%% Keep the original function when dispatch cannot be made direct.
xa_air_opt_h_known_clo_fn(Fn, Targets) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Changes = xa_air_opt_h_known_clo_blks(Blocks, 0, Nb, Fn, Targets, #{}),
    case (al_len(Changes) =:= 0) of
        true -> Fn;
        false ->
            Rewritten = xa_air_opt_h_merge_blks(Blocks, 0, Nb, Changes, nil),
            Uses = xa_air_opt_count_uses_blks(Rewritten, 0, Nb, #{}),
            xa_air_opt_rebuild_fn(Fn, xa_air_opt_h_known_clo_live_blks(Rewritten, 0, Nb, Uses, Targets, nil))
    end.

%% Index closure targets as well as non-variadic scalar direct callees in the current namespace.
xa_air_opt_h_known_clo_targets(Funcs, Targets) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> Targets;
        false ->
            Fn = al_car(Funcs),
            Rets = xa_air_fn_rets(Fn),
            xa_air_opt_h_known_clo_targets(
                al_cdr(Funcs),
                case ((Rets =:= ["val"]) andalso
                    (xa_air_fn_caps(Fn) =:= 0) andalso
                    (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Fn)))) of
                    true -> al_put(Targets, xa_air_fn_name(Fn), Fn);
                    false -> Targets
                end
            )
    end.

%% Apply static dispatch before inlining so newly direct calls can also be spliced.
xa_air_opt_h_known_clo_fns(Funcs, Targets, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_known_clo_fns(
                al_cdr(Funcs),
                Targets,
                al_cons(xa_air_opt_h_known_clo_fn(al_car(Funcs), Targets), Acc)
            )
    end.

%% Specialize static closures among local AIR-H definitions.
xa_air_opt_h_known_clo_local(Funcs) ->
    Targets = xa_air_opt_h_known_clo_targets(Funcs, #{}),
    case (al_len(Targets) =:= 0) of
        true -> Funcs;
        false -> xa_air_opt_h_known_clo_fns(Funcs, Targets, nil)
    end.

%% Specialize known scalar calls before the existing sequential AIR-H inliner.
xa_air_opt_h_inline_m4b_fns(Funcs, DataKinds) ->
    xa_air_opt_h_inline_local_fns(xa_air_opt_h_known_clo_local(Funcs), DataKinds).

%% Module-level AIR-H inlining pass, sharing immutable data with every function.
xa_air_opt_h_inline_mod(Hmod) ->
    case (not ((is_list(Hmod) andalso Hmod =/= []) andalso (al_car(Hmod) =:= 'air-mod'))) of
        true -> Hmod;
        false ->
            Funcs = xa_air_mod_funcs(Hmod),
            DataKinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(Hmod), #{}),
            Nfuns = xa_air_opt_h_inline_local_fns(Funcs, DataKinds),
            case (Nfuns =:= Funcs) of
                true -> Hmod;
                false -> xa_air_mk_mod(xa_air_mod_name(Hmod), xa_air_mod_data(Hmod), Nfuns, xa_air_mod_attrs(Hmod))
            end
    end.

%% Public AIR-H Entry Points
%% Maps each non-entry empty passthrough block's name to its jump target, the index that drives
%% passthrough-only threading of empty join wrappers (such as `els_1 -> jump ifj_3`).
xa_air_opt_h_build_pt_map(Blocks, B, Nb, PtM) ->
    case (B >= Nb) of
        true -> PtM;
        false ->
            Blk = al_at(Blocks, B),
            Pt = case (B =:= 0) of
                true -> nil;
                false -> xa_air_opt_l_passthru_target(Blk)
            end,
            xa_air_opt_h_build_pt_map(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                case (Pt =:= nil orelse Pt =:= []) of
                    true -> PtM;
                    false -> al_put(PtM, xa_air_blk_name(Blk), Pt)
                end
            )
    end.

%% Eliminates trivial empty passthrough blocks in AIR-H before fact narrowing and GVN, so empty join
%% wrappers do not destroy branch facts or GVN availability across short-circuit `(and ...)` / `(or ...)` paths.
xa_air_opt_h_passthru_core(Blocks) ->
    Nb = al_len(Blocks),
    PtM = xa_air_opt_h_build_pt_map(Blocks, 0, Nb, #{}),
    case (al_len(PtM) =:= 0) of
        true -> [Blocks];
        false -> xa_air_opt_l_thread_blks_opt(Blocks, 0, Nb, PtM, #{}, true, nil, nil)
    end.

%% Registers newly appended PRE edge-split blocks into `blkidx` without scanning unchanged blocks.
xa_air_opt_h_pre_blkidx(Blocks, I, Nb, Blkidx) ->
    case (I >= Nb) of
        true -> Blkidx;
        false ->
            xa_air_opt_h_pre_blkidx(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                al_put(Blkidx, xa_air_blk_name(al_at(Blocks, I)), I)
            )
    end.

%% Runs the full AIR-H optimization pipeline on a single function (passthrough cleanup, fact narrowing,
%% GVN + jump threading, read-only PRE on threaded joins, constant folding, pruning, DCE, and iterative
%% refolding over any CFG whose joins lost predecessors until no further branch folds).
xa_air_opt_h_fn_with_literals(Fn, Literals) ->
    Blocks0 = xa_air_fn_blocks(Fn),
    Blkidx0 = xa_air_fn_blkidx(Fn),
    Valtbl0 = xa_air_fn_valtbl(Fn),
    Pt = xa_air_opt_h_passthru_core(Blocks0),
    Fr = xa_air_opt_h_facts_with_rpo(al_car(Pt), Blkidx0),
    Rr0 = al_nth(2, Fr),
    Nbh = al_len(al_nth(0, Fr)),
    HasHnd = case (Nbh =< 1) of
        true -> nil;
        false -> xa_air_opt_has_handler_p(al_nth(0, Fr), 0, Nbh)
    end,
    Gv = xa_air_opt_gvn_jt(al_nth(0, Fr), Blkidx0, Rr0, true, Valtbl0, HasHnd, true),
    Pre = case al_truthy(al_nth(2, Gv)) of
        true -> xa_air_opt_h_pre_after_jt(al_nth(0, Gv), Blkidx0, Valtbl0, HasHnd);
        false -> [al_nth(0, Gv)]
    end,
    PreChg = al_cdr(Pre),
    PreBlks = al_car(Pre),
    Blkidx1 = case (al_truthy(PreChg) andalso (al_len(PreBlks) > Nbh)) of
        true -> xa_air_opt_h_pre_blkidx(PreBlks, Nbh, al_len(PreBlks), Blkidx0);
        false -> Blkidx0
    end,
    GvRr = case al_truthy(PreChg) of
        true -> nil;
        false -> al_nth(3, Gv)
    end,
    Cr = xa_air_opt_h_cfold_with_rpo(
        PreBlks,
        Blkidx1,
        case (GvRr =:= nil orelse GvRr =:= []) of
            true -> nil;
            false -> al_car(GvRr)
        end,
        Literals
    ),
    Pr = xa_air_opt_prune_unreachable_with_rpo(
        al_car(Cr),
        Blkidx1,
        case (al_truthy(PreChg) orelse al_truthy(al_cdr(Cr))) of
            true -> nil;
            false -> GvRr
        end
    ),
    HasHcase = case (not al_truthy(HasHnd)) of
        true ->
            case (al_len(al_nth(0, Pr)) > 1) of
                true ->
                    case (not (al_nth(3, Pr) =:= case (GvRr =:= nil orelse GvRr =:= []) of
                        true -> nil;
                        false -> al_car(GvRr)
                    end)) of
                        true ->
                            xa_air_opt_rpo_has_hcase_p(al_nth(3, Pr), al_nth(0, Pr));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Dr = xa_air_opt_dce_after_prune(
        Pr,
        case HasHnd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> HasHcase end
    ),
    Rf = case (al_truthy(al_cdr(Pt)) orelse
        al_truthy(al_nth(2, Gv)) orelse
        al_truthy(PreChg) orelse
        al_truthy(al_cdr(Cr)) orelse
        al_truthy(al_nth(2, Pr))) of
        true ->
            xa_air_opt_h_refold_loop(
                al_car(Dr),
                al_nth(1, Pr),
                al_wrap((al_len(al_car(Dr)) + 2)),
                nil,
                Literals
            );
        false -> nil
    end,
    case ((is_list(Rf) andalso Rf =/= []) andalso al_truthy(al_nth(1, Rf))) of
        true -> xa_air_opt_rebuild_fn_bi(Fn, al_nth(0, Rf), al_nth(2, Rf));
        false -> case (al_truthy(al_cdr(Pt)) orelse
            al_truthy(al_nth(1, Fr)) orelse
            al_truthy(al_nth(1, Gv)) orelse
            al_truthy(PreChg) orelse
            al_truthy(al_cdr(Cr)) orelse
            al_truthy(al_nth(2, Pr)) orelse
            al_truthy(al_cdr(Dr))) of
            true -> xa_air_opt_rebuild_fn_bi(Fn, al_car(Dr), al_nth(1, Pr));
            false -> Fn
        end
    end.

%% Optimizes an isolated function without information about the enclosing module's data declarations.
xa_air_opt_h_fn(Fn) ->
    xa_air_opt_h_fn_with_literals(Fn, nil).

%% Further AIR-H fact rounds over a CFG that the first round threaded, folded or pruned: a join that lost predecessors
%% gives its parameters the facts of the remaining edge arguments, so type tests that only now became decidable fold,
%% and cfold, pruning and DCE drop their dead tag-dispatch blocks (whose header or field loads on a now statically known
%% kind the AIR verifier rejects). Returns (blocks . changed).
xa_air_opt_h_refold(Blocks, Blkidx) ->
    R = xa_air_opt_h_refold_loop(Blocks, Blkidx, al_wrap((al_len(Blocks) + 2)), nil, nil),
    al_cons(al_nth(0, R), al_nth(1, R)).

%% One refold round (facts, cfold, pruning, DCE), repeated while its cfold turns a `br` into a `jump` (pruning only
%% follows such a fold): a join that fold strips of a predecessor gets its new facts from the next round's fact pass.
%% Each repeat removes a `br`, so the rounds stay below the block count `fuel` starts from and reach the fixed point.
%% Returns (blocks changed blkidx), `chg` saying an earlier round changed them and `blkidx` indexing the result.
% -spec xa_air_opt_h_refold_loop(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_h_refold_loop(Blocks, Blkidx, Fuel, Chg, Literals) ->
    Fr = xa_air_opt_h_facts_with_rpo(Blocks, Blkidx),
    Rr = al_nth(2, Fr),
    case al_null(al_nth(1, Fr)) of
        true -> [Blocks, Chg, Blkidx];
        false ->
            Fb = al_nth(0, Fr),
            Cr = xa_air_opt_h_cfold_with_rpo(
                Fb,
                Blkidx,
                case (Rr =:= nil orelse Rr =:= []) of
                    true -> nil;
                    false -> al_car(Rr)
                end,
                Literals
            ),
            Pr = xa_air_opt_prune_unreachable_with_rpo(
                al_car(Cr),
                Blkidx,
                case al_truthy(al_cdr(Cr)) of
                    true -> nil;
                    false -> Rr
                end
            ),
            Dr = xa_air_opt_dce_with_rpo(al_nth(0, Pr), al_nth(1, Pr), al_nth(3, Pr)),
            case ((Fuel > 0) andalso
                (al_truthy(al_nth(2, Pr)) orelse
                    (al_truthy(al_cdr(Cr)) andalso
                        al_truthy(xa_air_opt_h_term_folded_p(Fb, al_car(Cr), 0, al_len(Fb)))))) of
                true -> xa_air_opt_h_refold_loop(al_car(Dr), al_nth(1, Pr), al_wrap((Fuel - 1)), true, Literals);
                false -> [al_car(Dr), true, al_nth(1, Pr)]
            end
    end.

%% Tests whether AIR-H constant folding turned a terminator of blocks `b`..`nb`-1 into a jump: cfold keeps every
%% terminator it does not fold `eq` to the one it read, so an identity change marks a removed CFG edge.
% -spec xa_air_opt_h_term_folded_p(any(), any(), integer(), integer()) -> any().
xa_air_opt_h_term_folded_p(Old, New, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case (not (xa_air_blk_term(al_at(Old, B)) =:= xa_air_blk_term(al_at(New, B)))) of
            true -> true;
            false -> xa_air_opt_h_term_folded_p(Old, New, al_wrap((B + 1)), Nb)
        end
    end.

%% Applies the per-function AIR-H optimization pipeline across a module's function list.
xa_air_opt_h_fns_loop(Fns, Literals, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_fns_loop(
                al_cdr(Fns),
                Literals,
                al_cons(xa_air_opt_h_fn_with_literals(al_car(Fns), Literals), Acc)
            )
    end.

%% Runs the AIR-H module optimization pipeline: optional inlining, per-function passes, a second inline+cfold
%% round so freshly-folded constants (such as devirted tailcalls now returning a `h.const (data vec_N)` leaf
%% through a 1-block pure ADT constructor) can further propagate, and an effect fixpoint.
xa_air_opt_h_mod_opts(Hmod, NoInlineP) ->
    case (not ((is_list(Hmod) andalso Hmod =/= []) andalso (al_car(Hmod) =:= 'air-mod'))) of
        true -> xa_air_err("xa-air-opt-h-mod: expected air-mod record");
        false ->
            Kinds = xa_air_opt_h_inline_build_data_kinds(xa_air_mod_data(Hmod), #{}),
            Literals = maps:get('literal-vecs', Kinds, nil),
            Hmod1 = case al_truthy(NoInlineP) of
                true -> Hmod;
                false -> xa_air_opt_h_inline_mod(Hmod)
            end,
            Fns1 = xa_air_opt_h_fns_loop(xa_air_mod_funcs(Hmod1), Literals, nil),
            Hmod2 = case al_truthy(NoInlineP) of
                true -> Hmod1;
                false -> xa_air_opt_h_inline_mod(xa_air_mk_mod(xa_air_mod_name(Hmod1), xa_air_mod_data(Hmod1), Fns1, xa_air_mod_attrs(Hmod1)))
            end,
            Fns2 = case al_truthy(NoInlineP) of
                true -> Fns1;
                false -> xa_air_opt_h_fns_loop(xa_air_mod_funcs(Hmod2), Literals, nil)
            end,
            PrivP = xa_air_v_has_attr_p(xa_air_mod_attrs(Hmod2), "privileged"),
            Fns = xa_air_l_fix_effects_opts(Fns2, PrivP),
            xa_air_ok(xa_air_mk_mod(xa_air_mod_name(Hmod2), xa_air_mod_data(Hmod2), Fns, xa_air_mod_attrs(Hmod2)))
    end.

%% Public AIR-H module optimizer entry point with bounded inlining enabled.
xa_air_opt_h_mod(Hmod) ->
    xa_air_opt_h_mod_opts(Hmod, nil).

%% Tag-0 & constant-i64 helpers
%% Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
xa_air_opt_l_op_tag0_p(Opnd, Tag0M) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> (al_mod(al_nth(1, Opnd), 8) == 0);
                false -> case (Tag =:= var) of
                    true -> maps:is_key(al_nth(1, Opnd), Tag0M);
                    false -> nil
                end
            end
    end.

%% Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
xa_air_opt_u64_pow2_exp_loop(N, P, K) ->
    case (K > 63) of
        true -> -1;
        false -> case (N == P) of
            true -> K;
            false -> case (N < P) of
                true -> -1;
                false -> xa_air_opt_u64_pow2_exp_loop(N, (P * 2), al_wrap((K + 1)))
            end
        end
    end.

%% Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
xa_air_opt_u64_pow2_exp(N) ->
    case ((not is_number(N)) orelse is_float(N) orelse (N < 2)) of
        true -> -1;
        false -> xa_air_opt_u64_pow2_exp_loop(N, 2, 1)
    end.

%% Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
xa_air_opt_ceil_log2_pair(D, P, K) ->
    case (D < P) of
        true -> al_cons(K, P);
        false -> xa_air_opt_ceil_log2_pair(D, (P * 2), al_wrap((K + 1)))
    end.

%% Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
xa_air_opt_u64_wrap(N) ->
    case (N < 0) of
        true -> (N + 18446744073709551616);
        false -> N
    end.

%% Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
xa_air_opt_i64_wrap(N) ->
    case (N >= 9223372036854775808) of
        true -> (N - 18446744073709551616);
        false -> N
    end.

%% Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
xa_air_opt_fresh_var(Pfx, Id, Valtbl) ->
    Cand = (Pfx ++ number_to_string(Id)),
    case ((not (Valtbl =:= nil orelse Valtbl =:= [])) andalso maps:is_key(Cand, Valtbl)) of
        true -> xa_air_opt_fresh_var(Pfx, al_wrap((Id + 1)), Valtbl);
        false -> al_cons(Cand, al_wrap((Id + 1)))
    end.

%% Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
xa_air_opt_val_kind(Opnd, DefM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-nil') of
                true -> 'k-nil';
                false -> case ((Tag =:= 'imm-t') orelse
                    (Tag =:= 'imm-sym') orelse
                    (Tag =:= 'imm-i') orelse
                    (Tag =:= 'imm-f') orelse
                    (Tag =:= 'imm-str') orelse
                    (Tag =:= 'imm-data')) of
                    true -> 'k-non-nil';
                    false -> case (Tag =:= var) of
                        true -> D = maps:get(al_nth(1, Opnd), DefM, nil),
                        case (D =:= nil orelse D =:= []) of
                            true -> nil;
                            false -> case (al_car(D) =:= 'const-nil') of
                                true -> 'k-nil';
                                false -> case ((al_car(D) =:= 'const-fix') orelse
                                    (al_car(D) =:= 'const-non-nil') orelse
                                    (al_car(D) =:= 'fix-word')) of
                                    true -> 'k-non-nil';
                                    false -> nil
                                end
                            end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
xa_air_opt_match_eq7_var(Opstr, Args) ->
    case (((Opstr =:= "l.eq") orelse (Opstr =:= "l.ne")) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A0 = al_nth(0, Args),
            A1 = al_nth(1, Args),
            case ((xa_air_v_op_tag(A0) =:= var) andalso
                (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(A1) == 7)) of
                true -> xa_air_v_op_arg1(A0);
                false -> case ((xa_air_v_op_tag(A1) =:= var) andalso
                    (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A0) == 7)) of
                    true -> xa_air_v_op_arg1(A1);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
xa_air_opt_l_op_const_i64(Opnd, Ci64M) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> al_cons(true, al_nth(1, Opnd));
                false -> case (Tag =:= var) of
                    true -> xa_sb_get(al_nth(1, Opnd), Ci64M);
                    false -> nil
                end
            end
    end.

%% Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops when inputs and results fit in 61-bit fixnums.
xa_air_opt_l_eval_bin(Opstr, A, B) ->
    case (not (al_truthy(xa_air_l_fixnum_fits(A)) andalso al_truthy(xa_air_l_fixnum_fits(B)))) of
        true -> nil;
        false -> case (Opstr =:= "l.add") of
            true -> R = (A + B),
            case al_truthy(xa_air_l_fixnum_fits(R)) of
                true -> al_cons(true, R);
                false -> nil
            end;
            false -> case (Opstr =:= "l.sub") of
                true -> R_1 = (A - B),
                case al_truthy(xa_air_l_fixnum_fits(R_1)) of
                    true -> al_cons(true, R_1);
                    false -> nil
                end;
                false -> case (Opstr =:= "l.mul") of
                    true -> R_2 = (A * B),
                    case al_truthy(xa_air_l_fixnum_fits(R_2)) of
                        true -> al_cons(true, R_2);
                        false -> nil
                    end;
                    false -> case (Opstr =:= "l.and") of
                        true -> al_cons(true, (A band B));
                        false -> case (Opstr =:= "l.or") of
                            true -> al_cons(true, (A bor B));
                            false -> case (Opstr =:= "l.xor") of
                                true -> al_cons(true, (A bxor B));
                                false -> case (Opstr =:= "l.sar") of
                                    true -> al_cons(true, (A bsr (B band 63)));
                                    false -> case (Opstr =:= "l.shr") of
                                        true -> case (A >= 0) of
                                            true -> al_cons(true, (A bsr (B band 63)));
                                            false -> nil
                                        end;
                                        false -> case (Opstr =:= "l.shl") of
                                            true -> S = (B band 63),
                                            case (S =:= 0) of
                                                true -> al_cons(true, A);
                                                false -> case (A == 0) of
                                                    true -> al_cons(true, 0);
                                                    false -> case (S > 60) of
                                                        true -> nil;
                                                        false -> R_3 = (A * xa_air_opt_pow2_val(S, 1)),
                                                        case al_truthy(xa_air_l_fixnum_fits(R_3)) of
                                                            true -> al_cons(true, R_3);
                                                            false -> nil
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
xa_air_opt_l_eval_cmp(Opstr, A, B) ->
    case (Opstr =:= "l.eq") of
        true -> al_cons(true, (A == B));
        false -> case (Opstr =:= "l.ne") of
            true -> al_cons(true, (not (A == B)));
            false -> case (Opstr =:= "l.lt") of
                true -> al_cons(true, (A < B));
                false -> case (Opstr =:= "l.le") of
                    true -> al_cons(true, (A =< B));
                    false -> case (Opstr =:= "l.gt") of
                        true -> al_cons(true, (A > B));
                        false -> case (Opstr =:= "l.ge") of
                            true -> al_cons(true, (A >= B));
                            false -> case (Opstr =:= "l.ult") of
                                true -> al_cons(true, xa_air_opt_u64_lt(A, B));
                                false -> case (Opstr =:= "l.ule") of
                                    true -> al_cons(true, case (A == B) of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        xa_air_opt_u64_lt(A, B)
end);
                                    false -> case (Opstr =:= "l.ugt") of
                                        true -> al_cons(true, xa_air_opt_u64_lt(B, A));
                                        false -> case (Opstr =:= "l.uge") of
                                            true -> al_cons(true, case (A == B) of
    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
    _ ->
        xa_air_opt_u64_lt(B, A)
end);
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Returns the static boolean truth value for reflexive integer comparisons (x op x).
xa_air_opt_l_same_cmp_truth(Opstr) ->
    case ((Opstr =:= "l.eq") orelse
        (Opstr =:= "l.le") orelse
        (Opstr =:= "l.ge") orelse
        (Opstr =:= "l.ule") orelse
        (Opstr =:= "l.uge")) of
        true -> al_cons(true, true);
        false -> case ((Opstr =:= "l.ne") orelse
            (Opstr =:= "l.lt") orelse
            (Opstr =:= "l.gt") orelse
            (Opstr =:= "l.ult") orelse
            (Opstr =:= "l.ugt")) of
            true -> [true];
            false -> nil
        end
    end.

%% Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
xa_air_opt_l_b1_fold_inst(Dsts, Src, Attrs, TruthP) ->
    Rhs = case al_truthy(TruthP) of
        true -> [['imm-i', 0], ['imm-i', 0]];
        false -> [['imm-i', 0], ['imm-i', 1]]
    end,
    xa_air_mk_inst(Dsts, "l.eq", Rhs, nil, Src, Attrs).

%% Checks whether a val operand carries the "fix" fact, fast-pathing direct valtbl entries without map allocation.
xa_air_opt_l_val_has_fix_p(Opnd, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Ent = xa_air_v_val_entry(Vn, Valtbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> nil;
                false -> case al_truthy(xa_air_v_has_fact_p(al_nth(2, Ent), "fix")) of
                    true -> true;
                    false -> Op0 = al_nth(5, Ent),
                    Op = case is_list(Op0) of
                        true -> Op0;
                        false -> al_str(Op0)
                    end,
                    case ((Op =:= "h.refine") orelse (Op =:= "h.check")) of
                        true -> xa_air_v_chain_has_fact_loop(Vn, "fix", Valtbl, Blocks, #{}, 0);
                        false -> nil
                    end
                end
            end
    end.

%% Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
xa_air_opt_l_bin_op_p(Opstr) ->
    case ((al_len(Opstr) < 3) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            C2 = al_at(Opstr, 2),
            case (C2 =:= 97) of
                true -> ((Opstr =:= "l.add") orelse (Opstr =:= "l.and"));
                false -> case (C2 =:= 109) of
                    true -> (Opstr =:= "l.mul");
                    false -> case (C2 =:= 111) of
                        true -> (Opstr =:= "l.or");
                        false -> case (C2 =:= 115) of
                            true -> ((Opstr =:= "l.sub") orelse
                                (Opstr =:= "l.shl") orelse
                                (Opstr =:= "l.sar") orelse
                                (Opstr =:= "l.shr"));
                            false -> case (C2 =:= 120) of
                                true -> (Opstr =:= "l.xor");
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
xa_air_opt_l_cmp_op_p(Opstr) ->
    case ((al_len(Opstr) < 3) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            C2 = al_at(Opstr, 2),
            case (C2 =:= 101) of
                true -> (Opstr =:= "l.eq");
                false -> case (C2 =:= 103) of
                    true -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                    false -> case (C2 =:= 108) of
                        true -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                        false -> case (C2 =:= 110) of
                            true -> (Opstr =:= "l.ne");
                            false -> case (C2 =:= 117) of
                                true -> ((Opstr =:= "l.ult") orelse
                                    (Opstr =:= "l.ule") orelse
                                    (Opstr =:= "l.ugt") orelse
                                    (Opstr =:= "l.uge"));
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Identify comparison results that the native backends already materialize as full-width 0 or 1.
xa_air_opt_l_cmp_result_p(Op, Valtbl) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true ->
            begin
                DefOp = al_str(al_nth(5, xa_air_v_val_entry(xa_air_v_op_arg1(Op), Valtbl))),
                case xa_air_opt_l_cmp_op_p(DefOp) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (DefOp =:= "l.fcmp")
                end
            end;
        false -> nil
    end.

%% Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
%% including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
xa_air_opt_l_unmask_shift_count(Op, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Op) =:= var)) of
        true -> Op;
        false ->
            Ent = xa_air_v_val_entry(xa_air_v_op_arg1(Op), Valtbl),
            case (not (al_str(al_nth(5, Ent)) =:= "l.and")) of
                true -> Op;
                false ->
                    Blk = xa_air_v_blk_at(Blocks, al_nth(3, Ent)),
                    Ins = xa_air_v_inst_at(xa_air_blk_insts(Blk), al_nth(4, Ent)),
                    Args = xa_air_inst_args(Ins),
                    A = al_nth(0, Args),
                    B = al_nth(1, Args),
                    case (A =:= ['imm-i', 63]) of
                        true -> B;
                        false -> case (B =:= ['imm-i', 63]) of
                            true -> A;
                            false -> Op
                        end
                    end
            end
    end.

%% Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
xa_air_opt_remove_nearby_block(Ord, Bid, Budget, Prefix) ->
    case ((Ord =:= nil orelse Ord =:= []) orelse (Budget =:= 0)) of
        true -> nil;
        false -> case (al_car(Ord) =:= Bid) of
            true -> al_cons(true, xa_rev_prepend(Prefix, al_cdr(Ord)));
            false -> xa_air_opt_remove_nearby_block(
                al_cdr(Ord),
                Bid,
                al_wrap((Budget - 1)),
                al_cons(al_car(Ord), Prefix)
            )
        end
    end.

%% Recognize a hot single-block loop whose body can fall through to the condition.
%% Leave the exit immediately after the condition so the only loop branch is the backedge.
xa_air_opt_loop_layout_body(Head, Ord, Blks, Bmap) ->
    Term = xa_air_blk_term(Head),
    Args = xa_air_term_args(Term),
    Take = al_nth(1, Args),
    case ((al_str(xa_air_term_op(Term)) =:= "br") andalso al_null(xa_air_v_op_arg2(Take))) of
        true ->
            BodyId = maps:get(xa_air_v_op_arg1(Take), Bmap, nil),
            ExitId = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), Bmap, nil),
            Rest = case ((BodyId =:= nil orelse BodyId =:= []) orelse (BodyId =:= 0)) of
                true -> nil;
                false -> xa_air_opt_remove_nearby_block(Ord, BodyId, 8, nil)
            end,
            case (al_pairp(al_cdr(Rest)) andalso (al_car(al_cdr(Rest)) =:= ExitId)) of
                true ->
                    Body = xa_air_v_blk_at(Blks, BodyId),
                    Attrs = xa_air_blk_attrs(Body),
                    Back = xa_air_blk_term(Body),
                    case (al_null(xa_air_blk_params(Body)) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "cold"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "handler"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "loop-header"))) andalso
                        (al_str(xa_air_term_op(Back)) =:= "jump") andalso
                        (xa_air_v_op_arg1(al_car(xa_air_term_args(Back))) =:= xa_air_blk_name(Head))) of
                        true -> al_cons(BodyId, al_cdr(Rest));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Rotate native block layout while leaving every CFG edge and its copies in place.
%% Record new loop-body alignment in the returned map for the x86-64 emitter.
xa_air_opt_loop_layout(Ord, Blks, Bmap, Acc, AlignM) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(lists:reverse(Acc), AlignM);
        false ->
            Bid = al_car(Ord),
            Blk = xa_air_v_blk_at(Blks, Bid),
            Attrs = xa_air_blk_attrs(Blk),
            Rot = case ((Bid > 0) andalso
                (is_list(Attrs) andalso Attrs =/= []) andalso
                al_truthy(xa_air_v_has_attr_p(Attrs, "loop-header")) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "cold"))) andalso
                (not al_truthy(xa_air_v_has_attr_p(Attrs, "handler")))) of
                true -> xa_air_opt_loop_layout_body(Blk, al_cdr(Ord), Blks, Bmap);
                false -> nil
            end,
            case (Rot =:= nil orelse Rot =:= []) of
                true -> xa_air_opt_loop_layout(al_cdr(Ord), Blks, Bmap, al_cons(Bid, Acc), AlignM);
                false ->
                    M = case (AlignM =:= nil orelse AlignM =:= []) of
                        true -> #{};
                        false -> AlignM
                    end,
                    xa_air_opt_loop_layout(
                        al_cdr(Rot),
                        Blks,
                        Bmap,
                        [Bid | al_cons(al_car(Rot), Acc)],
                        al_put(al_put(M, Bid, head), al_car(Rot), body)
                    )
            end
    end.

%% Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
xa_air_opt_l_fact_fit61_p(F) ->
    case (F =:= "fix") of
        true -> true;
        false -> case ((is_list(F) andalso F =/= []) andalso
            (al_car(F) =:= "range") andalso
            al_pairp(al_cdr(F)) andalso
            al_pairp(al_cdr(al_cdr(F)))) of
            true -> case al_truthy(xa_air_l_fixnum_fits(al_nth(1, F))) of
                true ->
                    xa_air_l_fixnum_fits(al_nth(2, F));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
xa_air_opt_l_facts_fit61_p(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_fact_fit61_p(al_car(Flist))) of
            true -> true;
            false -> xa_air_opt_l_facts_fit61_p(al_cdr(Flist))
        end
    end.

%% Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
xa_air_opt_l_op_fit61_p(Opnd, Fit61M, Valtbl) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> nil;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'imm-i') of
                true -> xa_air_l_fixnum_fits(al_nth(1, Opnd));
                false -> case (Tag =:= var) of
                    true -> Vn = al_nth(1, Opnd),
                    case maps:is_key(Vn, Fit61M) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_opt_l_facts_fit61_p(xa_air_v_val_facts(Vn, Valtbl))
                    end;
                    false -> nil
                end
            end
    end.

%% Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
xa_air_opt_l_sr_kills_mem_p(Ins) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> true;
        false ->
            Eff = xa_air_opt_inst_eff_with_info(Ins, Info),
            case xa_air_v_any_call_op_p(Opstr) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Opstr =:= "h.mv.call") orelse
                        (Opstr =:= "l.alloc.fill") orelse
                        (Opstr =:= "l.store") orelse
                        (Opstr =:= "l.storex") orelse
                        (Opstr =:= "l.store.wb") orelse
                        (Opstr =:= "l.store.rel") orelse
                        (Opstr =:= "l.store.sc") orelse
                        (Opstr =:= "l.memcpy") orelse
                        (Opstr =:= "l.memset") orelse
                        (Opstr =:= "l.tc.store") orelse
                        (Opstr =:= "v.store") orelse
                        (Opstr =:= "l.cas") orelse
                        (Opstr =:= "l.xchg") orelse
                        (Opstr =:= "l.xadd") orelse
                        (Opstr =:= "l.sys") orelse
                        (Opstr =:= "h.arena.enter") orelse
                        (Opstr =:= "h.arena.exit") orelse
                        (Opstr =:= "h.catch.enter") orelse
                        (Opstr =:= "h.catch.exit") orelse
                        ((not (Opstr =:= "l.alloc")) andalso (not ((Eff band 130) =:= 0))))
            end
    end.

%% Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
xa_air_opt_l_match_tag_valbits(XOp, DefM) ->
    case (not (xa_air_v_op_tag(XOp) =:= var)) of
        true -> nil;
        false ->
            Dx = maps:get(xa_air_v_op_arg1(XOp), DefM, nil),
            case ((not (Dx =:= nil orelse Dx =:= [])) andalso
                (al_car(Dx) =:= 'val-bits') andalso
                (xa_air_v_op_tag(al_nth(1, Dx)) =:= var)) of
                true ->
                    Dv = maps:get(xa_air_v_op_arg1(al_nth(1, Dx)), DefM, nil),
                    case ((not (Dv =:= nil orelse Dv =:= [])) andalso (al_car(Dv) =:= tag)) of
                        true -> al_cons(true, al_nth(2, Dv));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
xa_air_opt_l_match_add_imm(Opstr, A0, A1, Ca, Cb, DefM) ->
    case (((Opstr =:= "l.add") orelse (Opstr =:= "l.sub")) andalso
        (xa_air_v_op_tag(A0) =:= var) andalso
        (not (Cb =:= nil orelse Cb =:= [])) andalso
        is_number(al_cdr(Cb)) andalso
        (not is_float(al_cdr(Cb)))) of
        true -> Da = maps:get(xa_air_v_op_arg1(A0), DefM, nil),
        case ((not (Da =:= nil orelse Da =:= [])) andalso (al_car(Da) =:= 'add-imm')) of
            true ->
                D1 = al_nth(2, Da),
                K2 = al_cdr(Cb),
                Comb = case (Opstr =:= "l.add") of
                    true -> (D1 + K2);
                    false -> (D1 - K2)
                end,
                case ((Comb >= -2147483648) andalso (Comb =< 2147483647)) of
                    true -> [al_nth(1, Da), Comb];
                    false -> nil
                end;
            false -> nil
        end;
        false -> case ((Opstr =:= "l.add") andalso
            (xa_air_v_op_tag(A1) =:= var) andalso
            (not (Ca =:= nil orelse Ca =:= [])) andalso
            is_number(al_cdr(Ca)) andalso
            (not is_float(al_cdr(Ca)))) of
            true -> Db = maps:get(xa_air_v_op_arg1(A1), DefM, nil),
            case ((not (Db =:= nil orelse Db =:= [])) andalso (al_car(Db) =:= 'add-imm')) of
                true ->
                    Comb_1 = (al_nth(2, Db) + al_cdr(Ca)),
                    case ((Comb_1 >= -2147483648) andalso (Comb_1 =< 2147483647)) of
                        true -> [al_nth(1, Db), Comb_1];
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
xa_air_opt_l_match_f64_load(Args, Valtbl, DefM, FstoreM) ->
    Mops = xa_air_v_mem_operands(Args),
    Mty = al_nth(0, Mops),
    BaseOp = al_nth(1, Mops),
    OffOp = al_nth(2, Mops),
    case (((Mty =:= nil orelse Mty =:= []) orelse (al_str(Mty) =:= "f64")) andalso
        (xa_air_v_op_tag(BaseOp) =:= var) andalso
        (xa_air_v_op_tag(OffOp) =:= 'imm-i')) of
        true ->
            Bname = xa_air_v_op_arg1(BaseOp),
            Loff = xa_air_v_op_arg1(OffOp),
            Dh = maps:get(Bname, FstoreM, nil),
            case ((not (Dh =:= nil orelse Dh =:= [])) andalso (Loff == al_car(Dh))) of
                true -> al_cdr(Dh);
                false ->
                    Dv = maps:get(Bname, DefM, nil),
                    case ((not (Dv =:= nil orelse Dv =:= [])) andalso
                        (al_car(Dv) =:= tag) andalso
                        (xa_air_v_op_tag(al_nth(1, Dv)) =:= var)) of
                        true ->
                            Th = maps:get(xa_air_v_op_arg1(al_nth(1, Dv)), FstoreM, nil),
                            case ((not (Th =:= nil orelse Th =:= [])) andalso ((Loff + al_nth(2, Dv)) == al_car(Th))) of
                                true -> al_cdr(Th);
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
xa_air_opt_l_update_fstore(Args, Valtbl, AllocM) ->
    case (AllocM =:= nil orelse AllocM =:= []) of
        true -> nil;
        false ->
            Mops = xa_air_v_mem_operands(Args),
            Mty = al_nth(0, Mops),
            BaseOp = al_nth(1, Mops),
            OffOp = al_nth(2, Mops),
            ValOp = al_nth(3, Mops),
            case (((Mty =:= nil orelse Mty =:= []) orelse (al_str(Mty) =:= "f64")) andalso
                (not (ValOp =:= nil orelse ValOp =:= [])) andalso
                (al_str(xa_air_v_op_type(ValOp, Valtbl)) =:= "f64") andalso
                (xa_air_v_op_tag(BaseOp) =:= var) andalso
                (xa_air_v_op_tag(OffOp) =:= 'imm-i') andalso
                maps:is_key(xa_air_v_op_arg1(BaseOp), AllocM)) of
                true -> al_put(#{}, xa_air_v_op_arg1(BaseOp), al_cons(xa_air_v_op_arg1(OffOp), ValOp));
                false -> nil
            end
    end.

%% Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
xa_air_opt_l_copy_to_op(D0, RepOp, D0ty, Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst) ->
    IsVar = (xa_air_v_op_tag(RepOp) =:= var),
    SameTy = case al_truthy(IsVar) of
        true ->
            (al_str(xa_air_v_op_type(RepOp, Valtbl)) =:= D0ty);
        false -> nil
    end,
    IsI64Imm = ((D0ty =:= "i64") andalso (xa_air_v_op_tag(RepOp) =:= 'imm-i')),
    IsF64Imm = ((D0ty =:= "f64") andalso (xa_air_v_op_tag(RepOp) =:= 'imm-f')),
    CanSubst = case SameTy of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case IsI64Imm of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> IsF64Imm end
    end,
    Nsubst = case al_truthy(CanSubst) of
        true -> al_put(Subst, D0, RepOp);
        false -> Subst
    end,
    Ntag0 = case ((D0ty =:= "i64") andalso al_truthy(xa_air_opt_l_op_tag0_p(RepOp, Tag0M))) of
        true -> al_put(Tag0M, D0, true);
        false -> Tag0M
    end,
    Rc = xa_air_opt_l_op_const_i64(RepOp, Ci64M),
    Nci64 = case ((D0ty =:= "i64") andalso (not (Rc =:= nil orelse Rc =:= []))) of
        true -> al_put(Ci64M, D0, al_cdr(Rc));
        false -> Ci64M
    end,
    Ndef = case al_truthy(IsVar) of
        true ->
            D = maps:get(xa_air_v_op_arg1(RepOp), DefM, nil),
            case (D =:= nil orelse D =:= []) of
                true -> DefM;
                false -> al_put(DefM, D0, D)
            end;
        false -> DefM
    end,
    Nfit = case ((D0ty =:= "i64") andalso al_truthy(xa_air_opt_l_op_fit61_p(RepOp, Fit61M, Valtbl))) of
        true -> al_put(Fit61M, D0, true);
        false -> Fit61M
    end,
    [Nsubst, Ntag0, Nci64, Ndef, Nfit].

%% Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
%% l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
xa_air_opt_l_emit_udivrem_sr(IsRem, Dsts, A0, D, Facts, Src, Attrs, Valtbl, TmpId, Acc) ->
    P2k = xa_air_opt_u64_pow2_exp(D),
    case (P2k >= 1) of
        true ->
            Nins = case al_truthy(IsRem) of
                true -> xa_air_mk_inst(Dsts, "l.and", [A0, ['imm-i', (D - 1)]], Facts, Src, Attrs);
                false -> xa_air_mk_inst(Dsts, "l.shr", [A0, ['imm-i', P2k]], Facts, Src, Attrs)
            end,
            al_cons(al_cons(Nins, Acc), TmpId);
        false ->
            Lp = xa_air_opt_ceil_log2_pair(D, 2, 1),
            L = al_car(Lp),
            PL = al_cdr(Lp),
            S = al_wrap((L - 1)),
            PS = al_div(PL, 2),
            W64 = 18446744073709551616,
            P64s = (W64 * PS),
            R2 = (D - al_mod(P64s, D)),
            Nworst = ((W64 - 1) - al_mod(W64, D)),
            Use2op = ((Nworst * R2) < P64s),
            Qr = case al_truthy(IsRem) of
                true -> xa_air_opt_fresh_var("_sr_q_", TmpId, Valtbl);
                false -> al_cons(nil, TmpId)
            end,
            Qv = al_car(Qr),
            Id1 = al_cdr(Qr),
            QDsts = case al_truthy(IsRem) of
                true -> [[Qv, "i64"]];
                false -> Dsts
            end,
            QFacts = case al_truthy(IsRem) of
                true -> nil;
                false -> Facts
            end,
            QAttrs = case al_truthy(IsRem) of
                true -> nil;
                false -> Attrs
            end,
            Qres = case al_truthy(Use2op) of
                true ->
                    M2 = (al_div(P64s, D) + 1),
                    Tr1 = xa_air_opt_fresh_var("_sr_t_", Id1, Valtbl),
                    T1 = al_car(Tr1),
                    Id2 = al_cdr(Tr1),
                    I1 = xa_air_mk_inst([[T1, "i64"]], "l.umulh", [A0, ['imm-i', M2]], nil, Src, nil),
                    I2 = xa_air_mk_inst(QDsts, "l.shr", [[var, T1], ['imm-i', S]], QFacts, Src, QAttrs),
                    al_cons([I2 | al_cons(I1, Acc)], Id2);
                false ->
                    M1 = (al_div((W64 * (PL - D)), D) + 1),
                    Tr1_1 = xa_air_opt_fresh_var("_sr_t_", Id1, Valtbl),
                    T1_1 = al_car(Tr1_1),
                    Tr2 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr1_1), Valtbl),
                    T2 = al_car(Tr2),
                    Tr3 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr2), Valtbl),
                    T3 = al_car(Tr3),
                    Tr4 = xa_air_opt_fresh_var("_sr_t_", al_cdr(Tr3), Valtbl),
                    T4 = al_car(Tr4),
                    Id2_1 = al_cdr(Tr4),
                    I1_1 = xa_air_mk_inst([[T1_1, "i64"]], "l.umulh", [A0, ['imm-i', M1]], nil, Src, nil),
                    I2_1 = xa_air_mk_inst([[T2, "i64"]], "l.sub", [A0, [var, T1_1]], nil, Src, nil),
                    I3 = xa_air_mk_inst([[T3, "i64"]], "l.shr", [[var, T2], ['imm-i', 1]], nil, Src, nil),
                    I4 = xa_air_mk_inst([[T4, "i64"]], "l.add", [[var, T1_1], [var, T3]], nil, Src, nil),
                    I5 = xa_air_mk_inst(QDsts, "l.shr", [[var, T4], ['imm-i', S]], QFacts, Src, QAttrs),
                    al_cons([I5 | [I4 | [I3 | [I2_1 | al_cons(I1_1, Acc)]]]], Id2_1)
            end,
            case (not al_truthy(IsRem)) of
                true -> Qres;
                false ->
                    Qdr = xa_air_opt_fresh_var("_sr_qd_", al_cdr(Qres), Valtbl),
                    Qd = al_car(Qdr),
                    Ir1 = xa_air_mk_inst([[Qd, "i64"]], "l.mul", [[var, Qv], ['imm-i', D]], nil, Src, nil),
                    Ir2 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd]], Facts, Src, Attrs),
                    al_cons([Ir2 | al_cons(Ir1, al_car(Qres))], al_cdr(Qdr))
            end
    end.

%% Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
xa_air_opt_sdiv_magic_loop(D, Anc, P, P2) ->
    R = al_mod(P2, D),
    E = (D - R),
    case ((P >= 127) orelse ((E * Anc) < P2)) of
        true -> al_cons(al_wrap((P - 64)), al_div((P2 + E), D));
        false -> xa_air_opt_sdiv_magic_loop(D, Anc, al_wrap((P + 1)), (P2 * 2))
    end.

%% Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
xa_air_opt_sdiv_magic(D) ->
    H = 9223372036854775808,
    Anc = ((H - 1) - al_mod(H, D)),
    xa_air_opt_sdiv_magic_loop(D, Anc, 64, 18446744073709551616).

%% Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
xa_air_opt_trunc_sdiv(A, D) ->
    case (A >= 0) of
        true -> al_div(A, D);
        false -> (0 - al_div((0 - A), D))
    end.

%% Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
xa_air_opt_trunc_srem(A, D) ->
    case (A >= 0) of
        true -> al_mod(A, D);
        false -> (0 - al_mod((0 - A), D))
    end.

%% Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
%% sign-correction sequences (with a - q*d subtraction for remainder).
xa_air_opt_l_emit_sdivrem_sr(IsRem, Dsts, A0, D, Facts, Src, Attrs, Valtbl, TmpId, Acc) ->
    P2k = xa_air_opt_u64_pow2_exp(D),
    Qr = case al_truthy(IsRem) of
        true -> xa_air_opt_fresh_var("_sr_sq_", TmpId, Valtbl);
        false -> al_cons(nil, TmpId)
    end,
    Qv = al_car(Qr),
    Id1 = al_cdr(Qr),
    QDsts = case al_truthy(IsRem) of
        true -> [[Qv, "i64"]];
        false -> Dsts
    end,
    QFacts = case al_truthy(IsRem) of
        true -> nil;
        false -> Facts
    end,
    QAttrs = case al_truthy(IsRem) of
        true -> nil;
        false -> Attrs
    end,
    case (P2k >= 1) of
        true ->
            Qres = case (P2k =:= 1) of
                true ->
                    Tr1 = xa_air_opt_fresh_var("_sr_st_", Id1, Valtbl),
                    T1 = al_car(Tr1),
                    Tr2 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr1), Valtbl),
                    T2 = al_car(Tr2),
                    Id2 = al_cdr(Tr2),
                    I1 = xa_air_mk_inst([[T1, "i64"]], "l.shr", [A0, ['imm-i', 63]], nil, Src, nil),
                    I2 = xa_air_mk_inst([[T2, "i64"]], "l.add", [A0, [var, T1]], nil, Src, nil),
                    I3 = xa_air_mk_inst(QDsts, "l.sar", [[var, T2], ['imm-i', 1]], QFacts, Src, QAttrs),
                    al_cons([I3 | [I2 | al_cons(I1, Acc)]], Id2);
                false ->
                    Tr1_1 = xa_air_opt_fresh_var("_sr_st_", Id1, Valtbl),
                    T1_1 = al_car(Tr1_1),
                    Tr2_1 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr1_1), Valtbl),
                    T2_1 = al_car(Tr2_1),
                    Tr3 = xa_air_opt_fresh_var("_sr_st_", al_cdr(Tr2_1), Valtbl),
                    T3 = al_car(Tr3),
                    Id2_1 = al_cdr(Tr3),
                    I1_1 = xa_air_mk_inst([[T1_1, "i64"]], "l.sar", [A0, ['imm-i', 63]], nil, Src, nil),
                    I2_1 = xa_air_mk_inst(
                        [[T2_1, "i64"]],
                        "l.shr",
                        [[var, T1_1], ['imm-i', al_wrap((64 - P2k))]],
                        nil,
                        Src,
                        nil
                    ),
                    I3_1 = xa_air_mk_inst([[T3, "i64"]], "l.add", [A0, [var, T2_1]], nil, Src, nil),
                    I4 = xa_air_mk_inst(QDsts, "l.sar", [[var, T3], ['imm-i', P2k]], QFacts, Src, QAttrs),
                    al_cons([I4 | [I3_1 | [I2_1 | al_cons(I1_1, Acc)]]], Id2_1)
            end,
            case (not al_truthy(IsRem)) of
                true -> Qres;
                false ->
                    Qdr = xa_air_opt_fresh_var("_sr_sqd_", al_cdr(Qres), Valtbl),
                    Qd = al_car(Qdr),
                    Ir1 = xa_air_mk_inst([[Qd, "i64"]], "l.shl", [[var, Qv], ['imm-i', P2k]], nil, Src, nil),
                    Ir2 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd]], Facts, Src, Attrs),
                    al_cons([Ir2 | al_cons(Ir1, al_car(Qres))], al_cdr(Qdr))
            end;
        false ->
            Mg = xa_air_opt_sdiv_magic(D),
            S = al_car(Mg),
            Ms = xa_air_opt_i64_wrap(al_cdr(Mg)),
            Tr0 = xa_air_opt_fresh_var("_sr_sm_", Id1, Valtbl),
            T0 = al_car(Tr0),
            Id2_2 = al_cdr(Tr0),
            I0 = xa_air_mk_inst([[T0, "i64"]], "l.mulh", [A0, ['imm-i', Ms]], nil, Src, nil),
            Acc0 = al_cons(I0, Acc),
            FixPair = case (Ms < 0) of
                true ->
                    Tr1_2 = xa_air_opt_fresh_var("_sr_sm_", Id2_2, Valtbl),
                    T1_2 = al_car(Tr1_2),
                    Ia = xa_air_mk_inst([[T1_2, "i64"]], "l.add", [[var, T0], A0], nil, Src, nil),
                    [T1_2, al_cons(Ia, Acc0), al_cdr(Tr1_2)];
                false -> [T0, Acc0, Id2_2]
            end,
            V1 = al_nth(0, FixPair),
            Acc1 = al_nth(1, FixPair),
            Id3 = al_nth(2, FixPair),
            ShPair = case (S > 0) of
                true ->
                    Tr2_2 = xa_air_opt_fresh_var("_sr_sm_", Id3, Valtbl),
                    T2_2 = al_car(Tr2_2),
                    Ish = xa_air_mk_inst([[T2_2, "i64"]], "l.sar", [[var, V1], ['imm-i', S]], nil, Src, nil),
                    [T2_2, al_cons(Ish, Acc1), al_cdr(Tr2_2)];
                false -> [V1, Acc1, Id3]
            end,
            V2 = al_nth(0, ShPair),
            Acc2 = al_nth(1, ShPair),
            Id4 = al_nth(2, ShPair),
            Trs = xa_air_opt_fresh_var("_sr_ss_", Id4, Valtbl),
            Ts = al_car(Trs),
            Id5 = al_cdr(Trs),
            Isgn = xa_air_mk_inst([[Ts, "i64"]], "l.shr", [A0, ['imm-i', 63]], nil, Src, nil),
            Iq = xa_air_mk_inst(QDsts, "l.add", [[var, V2], [var, Ts]], QFacts, Src, QAttrs),
            Qres_1 = al_cons([Iq | al_cons(Isgn, Acc2)], Id5),
            case (not al_truthy(IsRem)) of
                true -> Qres_1;
                false ->
                    Qdr_1 = xa_air_opt_fresh_var("_sr_sqd_", al_cdr(Qres_1), Valtbl),
                    Qd_1 = al_car(Qdr_1),
                    Ir1_1 = xa_air_mk_inst([[Qd_1, "i64"]], "l.mul", [[var, Qv], ['imm-i', D]], nil, Src, nil),
                    Ir2_1 = xa_air_mk_inst(Dsts, "l.sub", [A0, [var, Qd_1]], Facts, Src, Attrs),
                    al_cons([Ir2_1 | al_cons(Ir1_1, al_car(Qres_1))], al_cdr(Qdr_1))
            end
    end.

%% Finds the b1 underlying an i64 zero-extension tested against a bit constant.
xa_air_opt_l_match_zext_b1(Op, A, B, Ca, Cb, DefM) ->
    case ((Op =:= "l.eq") orelse (Op =:= "l.ne")) of
        true ->
            RhsConst = ((not (Cb =:= nil orelse Cb =:= [])) andalso (xa_air_v_op_tag(A) =:= var)),
            LhsConst = ((not (Ca =:= nil orelse Ca =:= [])) andalso (xa_air_v_op_tag(B) =:= var)),
            D = case al_truthy(RhsConst) of
                true -> maps:get(xa_air_v_op_arg1(A), DefM, nil);
                false -> case al_truthy(LhsConst) of
                    true -> maps:get(xa_air_v_op_arg1(B), DefM, nil);
                    false -> nil
                end
            end,
            K = case al_truthy(RhsConst) of
                true -> Cb;
                false -> Ca
            end,
            case ((is_list(D) andalso D =/= []) andalso
                (al_car(D) =:= 'zext-b1') andalso
                (not (K =:= nil orelse K =:= [])) andalso
                ((al_cdr(K) == 0) orelse (al_cdr(K) == 1))) of
                true -> al_cons(al_nth(1, D), ((Op =:= "l.eq") =:= (al_cdr(K) == 1)));
                false -> nil
            end;
        false -> nil
    end.

%% Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, NewChg) ->
    case al_truthy(Chg) of
        true -> al_cons(Ins, Acc);
        false -> case al_truthy(NewChg) of
            true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
            false -> nil
        end
    end.

%% Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
%% tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
% local
% -spec xa_air_opt_l_sr_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_insts(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext, TmpId, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                al_nth(0, Ext),
                TmpId,
                Chg,
                ((not al_null(al_nth(1, Ext))) andalso maps:is_key("__hcase__", al_nth(1, Ext)))
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, Subst)
            end,
            SubChg = (not (Ins =:= Orig)),
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Dsts = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_car(Ia);
                false -> nil
            end,
            Ib = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_cdr(Ia);
                false -> nil
            end,
            Iop = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_car(Ib);
                false -> nil
            end,
            Ic = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_cdr(Ib);
                false -> nil
            end,
            Iargs = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_car(Ic);
                false -> nil
            end,
            Id = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_cdr(Ic);
                false -> nil
            end,
            Ifacts = case (is_list(Id) andalso Id =/= []) of
                true -> al_car(Id);
                false -> nil
            end,
            Ie = case (is_list(Id) andalso Id =/= []) of
                true -> al_cdr(Id);
                false -> nil
            end,
            Isrc = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_car(Ie);
                false -> nil
            end,
            Ig = case (is_list(Ie) andalso Ie =/= []) of
                true -> al_cdr(Ie);
                false -> nil
            end,
            Iattrs = case (is_list(Ig) andalso Ig =/= []) of
                true -> al_car(Ig);
                false -> nil
            end,
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Fit61M = al_nth(0, Ext),
            AllocM = al_nth(1, Ext),
            FstoreM = al_nth(2, Ext),
            case (not is_list(D0)) of
                true ->
                    Op = Iop,
                    Opstr = case is_list(Op) of
                        true -> Op;
                        false -> al_str(Op)
                    end,
                    Nalloc = case (Opstr =:= "h.case") of
                        true ->
                            al_put(case (AllocM =:= nil orelse AllocM =:= []) of
    true -> #{};
    false -> AllocM
end, "__hcase__", true);
                        false -> AllocM
                    end,
                    Nfstore = case (Opstr =:= "l.store") of
                        true -> xa_air_opt_l_update_fstore(Iargs, Valtbl, Nalloc);
                        false -> case ((not (FstoreM =:= nil orelse FstoreM =:= [])) andalso
                            al_truthy(xa_air_opt_l_sr_kills_mem_p(Ins))) of
                            true -> nil;
                            false -> FstoreM
                        end
                    end,
                    Next = case ((Nfstore =:= FstoreM) andalso (Nalloc =:= AllocM)) of
                        true -> Ext;
                        false -> [Fit61M, Nalloc, Nfstore]
                    end,
                    Nchg = case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> SubChg end,
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Tag0M,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        DefM,
                        Subst,
                        Next,
                        TmpId,
                        xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, SubChg),
                        Nchg
                    );
                false ->
                    Op_1 = Iop,
                    Opstr_1 = case is_list(Op_1) of
                        true -> Op_1;
                        false -> al_str(Op_1)
                    end,
                    Olen = al_len(Opstr_1),
                    C0 = case (Olen >= 3) of
                        true -> al_at(Opstr_1, 0);
                        false -> 0
                    end,
                    C2 = case (Olen >= 3) of
                        true -> al_at(Opstr_1, 2);
                        false -> 0
                    end,
                    Args0 = Iargs,
                    Count0 = case ((C0 =:= 108) andalso
                        (C2 =:= 115) andalso
                        ((Opstr_1 =:= "l.shl") orelse (Opstr_1 =:= "l.shr") orelse (Opstr_1 =:= "l.sar"))) of
                        true -> al_nth(1, Args0);
                        false -> nil
                    end,
                    Count1 = case (Count0 =:= nil orelse Count0 =:= []) of
                        true -> nil;
                        false -> xa_air_opt_l_unmask_shift_count(Count0, Valtbl, Blocks)
                    end,
                    Args = case (Count0 =:= Count1) of
                        true -> Args0;
                        false -> [al_car(Args0), xa_air_opt_subst_op(Count1, Subst)]
                    end,
                    Facts = Ifacts,
                    Attrs = Iattrs,
                    SubChg_1 = case SubChg of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (not (Args =:= Args0))
                    end,
                    Ins_1 = case (Args =:= Args0) of
                        true -> Ins;
                        false -> xa_air_mk_inst(Dsts, Op_1, Args, Facts, Isrc, Attrs)
                    end,
                    Fstore1 = case ((not (FstoreM =:= nil orelse FstoreM =:= [])) andalso
                        al_truthy(xa_air_opt_l_sr_kills_mem_p(Ins_1))) of
                        true -> nil;
                        false -> FstoreM
                    end,
                    Ext1 = case (Fstore1 =:= FstoreM) of
                        true -> Ext;
                        false -> [Fit61M, AllocM, Fstore1]
                    end,
                    AccKeep = xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, SubChg_1),
                    NchgKeep = case Chg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> SubChg_1 end,
                    case (C0 =:= 104) of
                        true -> case ((C2 =:= 99) andalso (Opstr_1 =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
                            true -> A0 = al_nth(0, Args),
                            Atag = xa_air_v_op_tag(A0),
                            case ((Atag =:= 'imm-i') andalso al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(A0)))) of
                                true -> Nval = xa_air_v_op_arg1(A0),
                                Nfacts = xa_air_opt_facts_add(Facts, "fix"),
                                Fchg = (not (Nfacts =:= Facts)),
                                Nins = case al_truthy(Fchg) of
                                    true -> xa_air_mk_inst(Dsts, Op_1, Args, Nfacts, Isrc, Attrs);
                                    false -> Ins_1
                                end,
                                Ndef = al_put(DefM, D0, ['const-fix', Nval]),
                                xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    Ndef,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    xa_air_opt_l_sr_acc(
                                        Insts,
                                        I,
                                        Nins,
                                        Acc,
                                        Chg,
                                        case SubChg_1 of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Fchg end
                                    ),
                                    case NchgKeep of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Fchg end
                                );
                                false -> case (Atag =:= 'imm-nil') of
                                    true -> Ndef_1 = al_put(DefM, D0, ['const-nil']),
                                    xa_air_opt_l_sr_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Valtbl,
                                        Blocks,
                                        Tag0M,
                                        Ci64M,
                                        Cb1M,
                                        NotB1M,
                                        Ndef_1,
                                        Subst,
                                        Ext1,
                                        TmpId,
                                        AccKeep,
                                        NchgKeep
                                    );
                                    false -> case ((Atag =:= 'imm-t') orelse
                                        (Atag =:= 'imm-sym') orelse
                                        (Atag =:= 'imm-i') orelse
                                        (Atag =:= 'imm-f') orelse
                                        (Atag =:= 'imm-str') orelse
                                        (Atag =:= 'imm-data')) of
                                        true -> Ndef_2 = al_put(DefM, D0, ['const-non-nil']),
                                        xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            Tag0M,
                                            Ci64M,
                                            Cb1M,
                                            NotB1M,
                                            Ndef_2,
                                            Subst,
                                            Ext1,
                                            TmpId,
                                            AccKeep,
                                            NchgKeep
                                        );
                                        false -> xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            Tag0M,
                                            Ci64M,
                                            Cb1M,
                                            NotB1M,
                                            DefM,
                                            Subst,
                                            Ext1,
                                            TmpId,
                                            AccKeep,
                                            NchgKeep
                                        )
                                    end
                                end
                            end;
                            false -> case ((C2 =:= 99) andalso (Opstr_1 =:= "h.case")) of
                                true -> xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    Subst,
                                    [
                                        Fit61M,
                                        al_put(case (AllocM =:= nil orelse AllocM =:= []) of
                                            true -> #{};
                                            false -> AllocM
                                        end, "__hcase__", true),
                                        Fstore1
                                    ],
                                    TmpId,
                                    AccKeep,
                                    NchgKeep
                                );
                                false -> xa_air_opt_l_sr_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Valtbl,
                                    Blocks,
                                    Tag0M,
                                    Ci64M,
                                    Cb1M,
                                    NotB1M,
                                    DefM,
                                    Subst,
                                    Ext1,
                                    TmpId,
                                    AccKeep,
                                    NchgKeep
                                )
                            end
                        end;
                        false -> case (not (C0 =:= 108)) of
                            true -> xa_air_opt_l_sr_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Valtbl,
                                Blocks,
                                Tag0M,
                                Ci64M,
                                Cb1M,
                                NotB1M,
                                DefM,
                                Subst,
                                Ext1,
                                TmpId,
                                AccKeep,
                                NchgKeep
                            );
                            false -> case ((C2 =:= 118) andalso (Opstr_1 =:= "l.val.bits") andalso (is_list(Args) andalso Args =/= [])) of
                                true -> A0_1 = al_nth(0, Args),
                                A0IsVar = (xa_air_v_op_tag(A0_1) =:= var),
                                D = case al_truthy(A0IsVar) of
                                    true -> maps:get(xa_air_v_op_arg1(A0_1), DefM, nil);
                                    false -> nil
                                end,
                                case ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'fix-word')) of
                                    true -> WOp = al_nth(1, D),
                                    case al_truthy(xa_air_opt_l_op_tag0_p(WOp, Tag0M)) of
                                        true ->
                                            Cr = xa_air_opt_l_copy_to_op(D0, WOp, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                            Next_1 = [al_nth(4, Cr), AllocM, Fstore1],
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                al_nth(1, Cr),
                                                al_nth(2, Cr),
                                                Cb1M,
                                                NotB1M,
                                                al_nth(3, Cr),
                                                al_nth(0, Cr),
                                                Next_1,
                                                TmpId,
                                                xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                true
                                            );
                                        false ->
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Ci64M,
                                                Cb1M,
                                                NotB1M,
                                                DefM,
                                                Subst,
                                                Ext1,
                                                TmpId,
                                                AccKeep,
                                                NchgKeep
                                            )
                                    end;
                                    false -> case ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'const-fix')) of
                                        true -> W = (al_nth(1, D) * 8),
                                        Nins_1 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', W], ['imm-i', 0]], Facts, Isrc, Attrs),
                                        Nsubst = al_put(Subst, D0, ['imm-i', W]),
                                        Nci64 = al_put(Ci64M, D0, W),
                                        Ntag0 = al_put(Tag0M, D0, true),
                                        Nfit = case al_truthy(xa_air_l_fixnum_fits(W)) of
                                            true -> al_put(Fit61M, D0, true);
                                            false -> Fit61M
                                        end,
                                        xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            Ntag0,
                                            Nci64,
                                            Cb1M,
                                            NotB1M,
                                            DefM,
                                            Nsubst,
                                            [Nfit, AllocM, Fstore1],
                                            TmpId,
                                            xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                                            true
                                        );
                                        false -> case ((xa_air_v_op_tag(A0_1) =:= 'imm-nil') orelse
                                            ((not (D =:= nil orelse D =:= [])) andalso (al_car(D) =:= 'const-nil'))) of
                                            true -> Nins_2 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 7], ['imm-i', 0]], Facts, Isrc, Attrs),
                                            Nsubst_1 = al_put(Subst, D0, ['imm-i', 7]),
                                            Nci64_1 = al_put(Ci64M, D0, 7),
                                            Nfit_1 = al_put(Fit61M, D0, true),
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Nci64_1,
                                                Cb1M,
                                                NotB1M,
                                                DefM,
                                                Nsubst_1,
                                                [Nfit_1, AllocM, Fstore1],
                                                TmpId,
                                                xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                                                true
                                            );
                                            false -> case al_truthy(xa_air_opt_l_val_has_fix_p(A0_1, Valtbl, Blocks)) of
                                                true -> Ntag0_1 = al_put(Tag0M, D0, true),
                                                Ndef_3 = al_put(DefM, D0, ['val-bits', A0_1]),
                                                xa_air_opt_l_sr_insts(
                                                    Insts,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    Valtbl,
                                                    Blocks,
                                                    Ntag0_1,
                                                    Ci64M,
                                                    Cb1M,
                                                    NotB1M,
                                                    Ndef_3,
                                                    Subst,
                                                    Ext1,
                                                    TmpId,
                                                    AccKeep,
                                                    NchgKeep
                                                );
                                                false -> Ndef_4 = al_put(DefM, D0, ['val-bits', A0_1]),
                                                xa_air_opt_l_sr_insts(
                                                    Insts,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    Valtbl,
                                                    Blocks,
                                                    Tag0M,
                                                    Ci64M,
                                                    Cb1M,
                                                    NotB1M,
                                                    Ndef_4,
                                                    Subst,
                                                    Ext1,
                                                    TmpId,
                                                    AccKeep,
                                                    NchgKeep
                                                )
                                            end
                                        end
                                    end
                                end;
                                false -> case ((C2 =:= 102) andalso (Opstr_1 =:= "l.fix.word") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> A0_2 = al_nth(0, Args),
                                    A0IsVar_1 = (xa_air_v_op_tag(A0_2) =:= var),
                                    D_1 = case al_truthy(A0IsVar_1) of
                                        true -> maps:get(xa_air_v_op_arg1(A0_2), DefM, nil);
                                        false -> nil
                                    end,
                                    case ((not (D_1 =:= nil orelse D_1 =:= [])) andalso
                                        (al_car(D_1) =:= 'val-bits') andalso
                                        al_truthy(xa_air_opt_l_val_has_fix_p(al_nth(1, D_1), Valtbl, Blocks))) of
                                        true -> XOp = al_nth(1, D_1),
                                        Cr_1 = xa_air_opt_l_copy_to_op(D0, XOp, "val", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                        xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            al_nth(1, Cr_1),
                                            al_nth(2, Cr_1),
                                            Cb1M,
                                            NotB1M,
                                            al_nth(3, Cr_1),
                                            al_nth(0, Cr_1),
                                            Ext1,
                                            TmpId,
                                            xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                            true
                                        );
                                        false -> case al_truthy(xa_air_opt_l_op_tag0_p(A0_2, Tag0M)) of
                                            true -> HasT0 = xa_air_opt_tags_has_p(Attrs, "tag0"),
                                            Nattrs = case al_truthy(HasT0) of
                                                true -> Attrs;
                                                false -> xa_air_opt_attrs_set(Attrs, "tag0", true)
                                            end,
                                            Nins_3 = case al_truthy(HasT0) of
                                                true -> Ins_1;
                                                false -> xa_air_mk_inst(Dsts, Op_1, Args, Facts, Isrc, Nattrs)
                                            end,
                                            Ndef_5 = al_put(DefM, D0, ['fix-word', A0_2]),
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Ci64M,
                                                Cb1M,
                                                NotB1M,
                                                Ndef_5,
                                                Subst,
                                                Ext1,
                                                TmpId,
                                                xa_air_opt_l_sr_acc(
                                                    Insts,
                                                    I,
                                                    Nins_3,
                                                    Acc,
                                                    Chg,
                                                    case SubChg_1 of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            (not al_truthy(HasT0))
                                                    end
                                                ),
                                                case NchgKeep of
                                                    AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                    _ ->
                                                        (not al_truthy(HasT0))
                                                end
                                            );
                                            false -> Ndef_6 = al_put(DefM, D0, ['fix-word', A0_2]),
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Ci64M,
                                                Cb1M,
                                                NotB1M,
                                                Ndef_6,
                                                Subst,
                                                Ext1,
                                                TmpId,
                                                AccKeep,
                                                NchgKeep
                                            )
                                        end
                                    end;
                                    false -> case ((C2 =:= 97) andalso (Opstr_1 =:= "l.alloc")) of
                                        true -> xa_air_opt_l_sr_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Valtbl,
                                            Blocks,
                                            Tag0M,
                                            Ci64M,
                                            Cb1M,
                                            NotB1M,
                                            DefM,
                                            Subst,
                                            [
                                                Fit61M,
                                                al_put(case (AllocM =:= nil orelse AllocM =:= []) of
                                                    true -> #{};
                                                    false -> AllocM
                                                end, D0, true),
                                                Fstore1
                                            ],
                                            TmpId,
                                            AccKeep,
                                            NchgKeep
                                        );
                                        false -> case ((C2 =:= 116) andalso
                                            (Opstr_1 =:= "l.tag") andalso
                                            (is_list(Args) andalso Args =/= []) andalso
                                            al_pairp(al_cdr(Args)) andalso
                                            (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
                                            true -> Ndef_7 = al_put(DefM, D0, [tag, al_nth(0, Args), xa_air_v_op_arg1(al_nth(1, Args))]),
                                            xa_air_opt_l_sr_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                Valtbl,
                                                Blocks,
                                                Tag0M,
                                                Ci64M,
                                                Cb1M,
                                                NotB1M,
                                                Ndef_7,
                                                Subst,
                                                Ext1,
                                                TmpId,
                                                AccKeep,
                                                NchgKeep
                                            );
                                            false -> case ((C2 =:= 108) andalso
                                                (Opstr_1 =:= "l.load") andalso
                                                (not (Fstore1 =:= nil orelse Fstore1 =:= [])) andalso
                                                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "f64") andalso
                                                (is_list(Args) andalso Args =/= [])) of
                                                true -> Fwd = xa_air_opt_l_match_f64_load(Args, Valtbl, DefM, Fstore1),
                                                case (Fwd =:= nil orelse Fwd =:= []) of
                                                    true ->
                                                        xa_air_opt_l_sr_insts(
                                                            Insts,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            Valtbl,
                                                            Blocks,
                                                            Tag0M,
                                                            Ci64M,
                                                            Cb1M,
                                                            NotB1M,
                                                            DefM,
                                                            Subst,
                                                            Ext1,
                                                            TmpId,
                                                            AccKeep,
                                                            NchgKeep
                                                        );
                                                    false ->
                                                        Cr_2 = xa_air_opt_l_copy_to_op(D0, Fwd, "f64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                        xa_air_opt_l_sr_insts(
                                                            Insts,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            Valtbl,
                                                            Blocks,
                                                            al_nth(1, Cr_2),
                                                            al_nth(2, Cr_2),
                                                            Cb1M,
                                                            NotB1M,
                                                            al_nth(3, Cr_2),
                                                            al_nth(0, Cr_2),
                                                            Ext1,
                                                            TmpId,
                                                            xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                            true
                                                        )
                                                end;
                                                false -> case ((C2 =:= 117) andalso
                                                    (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                    ((Opstr_1 =:= "l.udiv") orelse (Opstr_1 =:= "l.urem")) andalso
                                                    (is_list(Args) andalso Args =/= []) andalso
                                                    al_pairp(al_cdr(Args)) andalso
                                                    (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                                                    true -> A0_3 = al_nth(0, Args),
                                                    A1 = al_nth(1, Args),
                                                    Ca = xa_air_opt_l_op_const_i64(A0_3, Ci64M),
                                                    Cb = xa_air_opt_l_op_const_i64(A1, Ci64M),
                                                    D_2 = case (Cb =:= nil orelse Cb =:= []) of
                                                        true -> nil;
                                                        false -> al_cdr(Cb)
                                                    end,
                                                    DOk = ((not (D_2 =:= nil orelse D_2 =:= [])) andalso
                                                        is_number(D_2) andalso
                                                        (not is_float(D_2)) andalso
                                                        (D_2 > 0) andalso
                                                        (D_2 < 18446744073709551616)),
                                                    IsRem = (Opstr_1 =:= "l.urem"),
                                                    case (not al_truthy(DOk)) of
                                                        true -> xa_air_opt_l_sr_insts(
                                                            Insts,
                                                            al_wrap((I + 1)),
                                                            N,
                                                            Valtbl,
                                                            Blocks,
                                                            Tag0M,
                                                            Ci64M,
                                                            Cb1M,
                                                            NotB1M,
                                                            DefM,
                                                            Subst,
                                                            Ext1,
                                                            TmpId,
                                                            AccKeep,
                                                            NchgKeep
                                                        );
                                                        false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
                                                            is_number(al_cdr(Ca)) andalso
                                                            (not is_float(al_cdr(Ca))) andalso
                                                            (xa_air_opt_u64_wrap(al_cdr(Ca)) >= 0) andalso
                                                            (xa_air_opt_u64_wrap(al_cdr(Ca)) < 18446744073709551616)) of
                                                            true -> Ua = xa_air_opt_u64_wrap(al_cdr(Ca)),
                                                            Urv = case al_truthy(IsRem) of
                                                                true -> al_mod(Ua, D_2);
                                                                false -> al_div(Ua, D_2)
                                                            end,
                                                            Rv = xa_air_opt_i64_wrap(Urv),
                                                            Nins_4 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                            Nsubst_2 = al_put(Subst, D0, ['imm-i', Rv]),
                                                            Nci64_2 = al_put(Ci64M, D0, Rv),
                                                            Ntag0_2 = case (al_mod(Rv, 8) == 0) of
                                                                true -> al_put(Tag0M, D0, true);
                                                                false -> Tag0M
                                                            end,
                                                            Nfit_2 = case al_truthy(xa_air_l_fixnum_fits(Rv)) of
                                                                true -> al_put(Fit61M, D0, true);
                                                                false -> Fit61M
                                                            end,
                                                            xa_air_opt_l_sr_insts(
                                                                Insts,
                                                                al_wrap((I + 1)),
                                                                N,
                                                                Valtbl,
                                                                Blocks,
                                                                Ntag0_2,
                                                                Nci64_2,
                                                                Cb1M,
                                                                NotB1M,
                                                                DefM,
                                                                Nsubst_2,
                                                                [Nfit_2, AllocM, Fstore1],
                                                                TmpId,
                                                                xa_air_opt_l_sr_acc(Insts, I, Nins_4, Acc, Chg, true),
                                                                true
                                                            );
                                                            false -> case (D_2 == 1) of
                                                                true -> case al_truthy(IsRem) of
                                                                    true ->
                                                                        Nins_5 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                        Nsubst_3 = al_put(Subst, D0, ['imm-i', 0]),
                                                                        Nci64_3 = al_put(Ci64M, D0, 0),
                                                                        Ntag0_3 = al_put(Tag0M, D0, true),
                                                                        Nfit_3 = al_put(Fit61M, D0, true),
                                                                        xa_air_opt_l_sr_insts(
                                                                            Insts,
                                                                            al_wrap((I + 1)),
                                                                            N,
                                                                            Valtbl,
                                                                            Blocks,
                                                                            Ntag0_3,
                                                                            Nci64_3,
                                                                            Cb1M,
                                                                            NotB1M,
                                                                            DefM,
                                                                            Nsubst_3,
                                                                            [Nfit_3, AllocM, Fstore1],
                                                                            TmpId,
                                                                            xa_air_opt_l_sr_acc(Insts, I, Nins_5, Acc, Chg, true),
                                                                            true
                                                                        );
                                                                    false ->
                                                                        Nins_6 = xa_air_mk_inst(Dsts, "l.add", [A0_3, ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                        Cr_3 = xa_air_opt_l_copy_to_op(D0, A0_3, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                        xa_air_opt_l_sr_insts(
                                                                            Insts,
                                                                            al_wrap((I + 1)),
                                                                            N,
                                                                            Valtbl,
                                                                            Blocks,
                                                                            al_nth(1, Cr_3),
                                                                            al_nth(2, Cr_3),
                                                                            Cb1M,
                                                                            NotB1M,
                                                                            al_nth(3, Cr_3),
                                                                            al_nth(0, Cr_3),
                                                                            [al_nth(4, Cr_3), AllocM, Fstore1],
                                                                            TmpId,
                                                                            xa_air_opt_l_sr_acc(Insts, I, Nins_6, Acc, Chg, true),
                                                                            true
                                                                        )
                                                                end;
                                                                false -> Acc0 = case al_truthy(Chg) of
                                                                    true -> Acc;
                                                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                                                end,
                                                                Sr = xa_air_opt_l_emit_udivrem_sr(IsRem, Dsts, A0_3, D_2, Facts, Isrc, Attrs, Valtbl, TmpId, Acc0),
                                                                xa_air_opt_l_sr_insts(
                                                                    Insts,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Valtbl,
                                                                    Blocks,
                                                                    Tag0M,
                                                                    Ci64M,
                                                                    Cb1M,
                                                                    NotB1M,
                                                                    DefM,
                                                                    Subst,
                                                                    Ext1,
                                                                    al_cdr(Sr),
                                                                    al_car(Sr),
                                                                    true
                                                                )
                                                            end
                                                        end
                                                    end;
                                                    false -> case ((C2 =:= 115) andalso
                                                        (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                        ((Opstr_1 =:= "l.sdiv") orelse (Opstr_1 =:= "l.srem")) andalso
                                                        (is_list(Args) andalso Args =/= []) andalso
                                                        al_pairp(al_cdr(Args)) andalso
                                                        (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                                                        true -> A0_4 = al_nth(0, Args),
                                                        A1_1 = al_nth(1, Args),
                                                        Ca_1 = xa_air_opt_l_op_const_i64(A0_4, Ci64M),
                                                        Cb_1 = xa_air_opt_l_op_const_i64(A1_1, Ci64M),
                                                        D_3 = case (Cb_1 =:= nil orelse Cb_1 =:= []) of
                                                            true -> nil;
                                                            false -> xa_air_opt_i64_wrap(al_cdr(Cb_1))
                                                        end,
                                                        DOk_1 = ((not (D_3 =:= nil orelse D_3 =:= [])) andalso
                                                            is_number(D_3) andalso
                                                            (not is_float(D_3)) andalso
                                                            (D_3 > 0) andalso
                                                            (D_3 < 9223372036854775808)),
                                                        IsRem_1 = (Opstr_1 =:= "l.srem"),
                                                        case (not al_truthy(DOk_1)) of
                                                            true -> xa_air_opt_l_sr_insts(
                                                                Insts,
                                                                al_wrap((I + 1)),
                                                                N,
                                                                Valtbl,
                                                                Blocks,
                                                                Tag0M,
                                                                Ci64M,
                                                                Cb1M,
                                                                NotB1M,
                                                                DefM,
                                                                Subst,
                                                                Ext1,
                                                                TmpId,
                                                                AccKeep,
                                                                NchgKeep
                                                            );
                                                            false -> case ((not (Ca_1 =:= nil orelse Ca_1 =:= [])) andalso
                                                                is_number(al_cdr(Ca_1)) andalso
                                                                (not is_float(al_cdr(Ca_1)))) of
                                                                true -> Sa = xa_air_opt_i64_wrap(al_cdr(Ca_1)),
                                                                Rv_1 = case al_truthy(IsRem_1) of
                                                                    true -> xa_air_opt_trunc_srem(Sa, D_3);
                                                                    false -> xa_air_opt_trunc_sdiv(Sa, D_3)
                                                                end,
                                                                Nins_7 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv_1], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                Nsubst_4 = al_put(Subst, D0, ['imm-i', Rv_1]),
                                                                Nci64_4 = al_put(Ci64M, D0, Rv_1),
                                                                Ntag0_4 = case (al_mod(Rv_1, 8) == 0) of
                                                                    true -> al_put(Tag0M, D0, true);
                                                                    false -> Tag0M
                                                                end,
                                                                Nfit_4 = case al_truthy(xa_air_l_fixnum_fits(Rv_1)) of
                                                                    true -> al_put(Fit61M, D0, true);
                                                                    false -> Fit61M
                                                                end,
                                                                xa_air_opt_l_sr_insts(
                                                                    Insts,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Valtbl,
                                                                    Blocks,
                                                                    Ntag0_4,
                                                                    Nci64_4,
                                                                    Cb1M,
                                                                    NotB1M,
                                                                    DefM,
                                                                    Nsubst_4,
                                                                    [Nfit_4, AllocM, Fstore1],
                                                                    TmpId,
                                                                    xa_air_opt_l_sr_acc(Insts, I, Nins_7, Acc, Chg, true),
                                                                    true
                                                                );
                                                                false -> case (D_3 == 1) of
                                                                    true -> case al_truthy(IsRem_1) of
                                                                        true ->
                                                                            Nins_8 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                            Nsubst_5 = al_put(Subst, D0, ['imm-i', 0]),
                                                                            Nci64_5 = al_put(Ci64M, D0, 0),
                                                                            Ntag0_5 = al_put(Tag0M, D0, true),
                                                                            Nfit_5 = al_put(Fit61M, D0, true),
                                                                            xa_air_opt_l_sr_insts(
                                                                                Insts,
                                                                                al_wrap((I + 1)),
                                                                                N,
                                                                                Valtbl,
                                                                                Blocks,
                                                                                Ntag0_5,
                                                                                Nci64_5,
                                                                                Cb1M,
                                                                                NotB1M,
                                                                                DefM,
                                                                                Nsubst_5,
                                                                                [Nfit_5, AllocM, Fstore1],
                                                                                TmpId,
                                                                                xa_air_opt_l_sr_acc(Insts, I, Nins_8, Acc, Chg, true),
                                                                                true
                                                                            );
                                                                        false ->
                                                                            Nins_9 = xa_air_mk_inst(Dsts, "l.add", [A0_4, ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                            Cr_4 = xa_air_opt_l_copy_to_op(D0, A0_4, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                            xa_air_opt_l_sr_insts(
                                                                                Insts,
                                                                                al_wrap((I + 1)),
                                                                                N,
                                                                                Valtbl,
                                                                                Blocks,
                                                                                al_nth(1, Cr_4),
                                                                                al_nth(2, Cr_4),
                                                                                Cb1M,
                                                                                NotB1M,
                                                                                al_nth(3, Cr_4),
                                                                                al_nth(0, Cr_4),
                                                                                [al_nth(4, Cr_4), AllocM, Fstore1],
                                                                                TmpId,
                                                                                xa_air_opt_l_sr_acc(Insts, I, Nins_9, Acc, Chg, true),
                                                                                true
                                                                            )
                                                                    end;
                                                                    false -> Acc0_1 = case al_truthy(Chg) of
                                                                        true -> Acc;
                                                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                                                    end,
                                                                    Sr_1 = xa_air_opt_l_emit_sdivrem_sr(IsRem_1, Dsts, A0_4, D_3, Facts, Isrc, Attrs, Valtbl, TmpId, Acc0_1),
                                                                    xa_air_opt_l_sr_insts(
                                                                        Insts,
                                                                        al_wrap((I + 1)),
                                                                        N,
                                                                        Valtbl,
                                                                        Blocks,
                                                                        Tag0M,
                                                                        Ci64M,
                                                                        Cb1M,
                                                                        NotB1M,
                                                                        DefM,
                                                                        Subst,
                                                                        Ext1,
                                                                        al_cdr(Sr_1),
                                                                        al_car(Sr_1),
                                                                        true
                                                                    )
                                                                end
                                                            end
                                                        end;
                                                        false -> case ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                            (is_list(Args) andalso Args =/= []) andalso
                                                            al_pairp(al_cdr(Args)) andalso
                                                            al_truthy(xa_air_opt_l_bin_op_p(Opstr_1))) of
                                                            true -> A0_5 = al_nth(0, Args),
                                                            A1_2 = al_nth(1, Args),
                                                            Ca_2 = xa_air_opt_l_op_const_i64(A0_5, Ci64M),
                                                            Cb_2 = xa_air_opt_l_op_const_i64(A1_2, Ci64M),
                                                            Cfold = case ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso (not (Cb_2 =:= nil orelse Cb_2 =:= []))) of
                                                                true -> xa_air_opt_l_eval_bin(Opstr_1, al_cdr(Ca_2), al_cdr(Cb_2));
                                                                false -> nil
                                                            end,
                                                            AddRe = case ((Cfold =:= nil orelse Cfold =:= []) andalso
                                                                ((Opstr_1 =:= "l.add") orelse (Opstr_1 =:= "l.sub"))) of
                                                                true -> xa_air_opt_l_match_add_imm(Opstr_1, A0_5, A1_2, Ca_2, Cb_2, DefM);
                                                                false -> nil
                                                            end,
                                                            case (not (Cfold =:= nil orelse Cfold =:= [])) of
                                                                true -> Rv_2 = al_cdr(Cfold),
                                                                Nins_10 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv_2], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                Nsubst_6 = al_put(Subst, D0, ['imm-i', Rv_2]),
                                                                Nci64_6 = al_put(Ci64M, D0, Rv_2),
                                                                Ntag0_6 = case (al_mod(Rv_2, 8) == 0) of
                                                                    true -> al_put(Tag0M, D0, true);
                                                                    false -> Tag0M
                                                                end,
                                                                Nfit_6 = case al_truthy(xa_air_l_fixnum_fits(Rv_2)) of
                                                                    true -> al_put(Fit61M, D0, true);
                                                                    false -> Fit61M
                                                                end,
                                                                xa_air_opt_l_sr_insts(
                                                                    Insts,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Valtbl,
                                                                    Blocks,
                                                                    Ntag0_6,
                                                                    Nci64_6,
                                                                    Cb1M,
                                                                    NotB1M,
                                                                    DefM,
                                                                    Nsubst_6,
                                                                    [Nfit_6, AllocM, Fstore1],
                                                                    TmpId,
                                                                    xa_air_opt_l_sr_acc(Insts, I, Nins_10, Acc, Chg, true),
                                                                    true
                                                                );
                                                                false -> case (((Opstr_1 =:= "l.mul") andalso
                                                                        (((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso (al_cdr(Ca_2) == 0)) orelse
                                                                            ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (al_cdr(Cb_2) == 0)))) orelse
                                                                    ((Opstr_1 =:= "l.and") andalso
                                                                        (((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso (al_cdr(Ca_2) == 0)) orelse
                                                                            ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (al_cdr(Cb_2) == 0)))) orelse
                                                                    (((Opstr_1 =:= "l.sub") orelse (Opstr_1 =:= "l.xor")) andalso
                                                                        (xa_air_v_op_tag(A0_5) =:= var) andalso
                                                                        (xa_air_v_op_tag(A1_2) =:= var) andalso
                                                                        (xa_air_v_op_arg1(A0_5) =:= xa_air_v_op_arg1(A1_2)))) of
                                                                    true -> Nins_11 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                    Nsubst_7 = al_put(Subst, D0, ['imm-i', 0]),
                                                                    Nci64_7 = al_put(Ci64M, D0, 0),
                                                                    Ntag0_7 = al_put(Tag0M, D0, true),
                                                                    Nfit_7 = al_put(Fit61M, D0, true),
                                                                    xa_air_opt_l_sr_insts(
                                                                        Insts,
                                                                        al_wrap((I + 1)),
                                                                        N,
                                                                        Valtbl,
                                                                        Blocks,
                                                                        Ntag0_7,
                                                                        Nci64_7,
                                                                        Cb1M,
                                                                        NotB1M,
                                                                        DefM,
                                                                        Nsubst_7,
                                                                        [Nfit_7, AllocM, Fstore1],
                                                                        TmpId,
                                                                        xa_air_opt_l_sr_acc(Insts, I, Nins_11, Acc, Chg, true),
                                                                        true
                                                                    );
                                                                    false -> case ((((Opstr_1 =:= "l.add") orelse
                                                                                (Opstr_1 =:= "l.sub") orelse
                                                                                (Opstr_1 =:= "l.or") orelse
                                                                                (Opstr_1 =:= "l.xor")) andalso
                                                                            (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                            (al_cdr(Cb_2) == 0)) orelse
                                                                        (((Opstr_1 =:= "l.shl") orelse (Opstr_1 =:= "l.sar") orelse (Opstr_1 =:= "l.shr")) andalso
                                                                            (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                            al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_2))) andalso
                                                                            ((al_cdr(Cb_2) band 63) =:= 0)) orelse
                                                                        ((Opstr_1 =:= "l.mul") andalso
                                                                            (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                            (al_cdr(Cb_2) == 1)) orelse
                                                                        ((Opstr_1 =:= "l.and") andalso
                                                                            (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                            (al_cdr(Cb_2) == -1)) orelse
                                                                        (((Opstr_1 =:= "l.and") orelse (Opstr_1 =:= "l.or")) andalso
                                                                            (xa_air_v_op_tag(A0_5) =:= var) andalso
                                                                            (xa_air_v_op_tag(A1_2) =:= var) andalso
                                                                            (xa_air_v_op_arg1(A0_5) =:= xa_air_v_op_arg1(A1_2)))) of
                                                                        true -> Cr_5 = xa_air_opt_l_copy_to_op(D0, A0_5, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                        xa_air_opt_l_sr_insts(
                                                                            Insts,
                                                                            al_wrap((I + 1)),
                                                                            N,
                                                                            Valtbl,
                                                                            Blocks,
                                                                            al_nth(1, Cr_5),
                                                                            al_nth(2, Cr_5),
                                                                            Cb1M,
                                                                            NotB1M,
                                                                            al_nth(3, Cr_5),
                                                                            al_nth(0, Cr_5),
                                                                            [al_nth(4, Cr_5), AllocM, Fstore1],
                                                                            TmpId,
                                                                            xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                            true
                                                                        );
                                                                        false -> case ((((Opstr_1 =:= "l.add") orelse (Opstr_1 =:= "l.or") orelse (Opstr_1 =:= "l.xor")) andalso
                                                                                (not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                (al_cdr(Ca_2) == 0)) orelse
                                                                            ((Opstr_1 =:= "l.mul") andalso
                                                                                (not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                (al_cdr(Ca_2) == 1)) orelse
                                                                            ((Opstr_1 =:= "l.and") andalso
                                                                                (not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                (al_cdr(Ca_2) == -1))) of
                                                                            true -> Cr_6 = xa_air_opt_l_copy_to_op(D0, A1_2, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                            xa_air_opt_l_sr_insts(
                                                                                Insts,
                                                                                al_wrap((I + 1)),
                                                                                N,
                                                                                Valtbl,
                                                                                Blocks,
                                                                                al_nth(1, Cr_6),
                                                                                al_nth(2, Cr_6),
                                                                                Cb1M,
                                                                                NotB1M,
                                                                                al_nth(3, Cr_6),
                                                                                al_nth(0, Cr_6),
                                                                                [al_nth(4, Cr_6), AllocM, Fstore1],
                                                                                TmpId,
                                                                                xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                true
                                                                            );
                                                                            false -> case (not (AddRe =:= nil orelse AddRe =:= [])) of
                                                                                true -> XOp_1 = al_nth(0, AddRe),
                                                                                Comb = al_nth(1, AddRe),
                                                                                case (Comb == 0) of
                                                                                    true ->
                                                                                        Cr_7 = xa_air_opt_l_copy_to_op(D0, XOp_1, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                                        xa_air_opt_l_sr_insts(
                                                                                            Insts,
                                                                                            al_wrap((I + 1)),
                                                                                            N,
                                                                                            Valtbl,
                                                                                            Blocks,
                                                                                            al_nth(1, Cr_7),
                                                                                            al_nth(2, Cr_7),
                                                                                            Cb1M,
                                                                                            NotB1M,
                                                                                            al_nth(3, Cr_7),
                                                                                            al_nth(0, Cr_7),
                                                                                            [al_nth(4, Cr_7), AllocM, Fstore1],
                                                                                            TmpId,
                                                                                            xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                            true
                                                                                        );
                                                                                    false ->
                                                                                        UseSub = ((Comb < 0) andalso (Comb >= -2147483647)),
                                                                                        Nins_12 = case al_truthy(UseSub) of
                                                                                            true -> xa_air_mk_inst(Dsts, "l.sub", [XOp_1, ['imm-i', (0 - Comb)]], Facts, Isrc, Attrs);
                                                                                            false -> xa_air_mk_inst(Dsts, "l.add", [XOp_1, ['imm-i', Comb]], Facts, Isrc, Attrs)
                                                                                        end,
                                                                                        IsT0 = case al_truthy(xa_air_opt_l_op_tag0_p(XOp_1, Tag0M)) of
                                                                                            true ->
                                                                                                (al_mod(Comb, 8) == 0);
                                                                                            false -> nil
                                                                                        end,
                                                                                        Ntag0_8 = case al_truthy(IsT0) of
                                                                                            true -> al_put(Tag0M, D0, true);
                                                                                            false -> Tag0M
                                                                                        end,
                                                                                        Ndef_8 = al_put(DefM, D0, ['add-imm', XOp_1, Comb]),
                                                                                        xa_air_opt_l_sr_insts(
                                                                                            Insts,
                                                                                            al_wrap((I + 1)),
                                                                                            N,
                                                                                            Valtbl,
                                                                                            Blocks,
                                                                                            Ntag0_8,
                                                                                            Ci64M,
                                                                                            Cb1M,
                                                                                            NotB1M,
                                                                                            Ndef_8,
                                                                                            Subst,
                                                                                            Ext1,
                                                                                            TmpId,
                                                                                            xa_air_opt_l_sr_acc(Insts, I, Nins_12, Acc, Chg, true),
                                                                                            true
                                                                                        )
                                                                                end;
                                                                                false -> case ((Opstr_1 =:= "l.and") andalso
                                                                                    (((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                            (al_cdr(Cb_2) == 7) andalso
                                                                                            (not al_null(xa_air_opt_l_match_tag_valbits(A0_5, DefM)))) orelse
                                                                                        ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                            (al_cdr(Ca_2) == 7) andalso
                                                                                            (not al_null(xa_air_opt_l_match_tag_valbits(A1_2, DefM)))))) of
                                                                                    true -> Tv = case ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (al_cdr(Cb_2) == 7)) of
                                                                                        true -> xa_air_opt_l_match_tag_valbits(A0_5, DefM);
                                                                                        false -> xa_air_opt_l_match_tag_valbits(A1_2, DefM)
                                                                                    end,
                                                                                    Rv_3 = al_cdr(Tv),
                                                                                    Nins_13 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv_3], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                                    Nsubst_8 = al_put(Subst, D0, ['imm-i', Rv_3]),
                                                                                    Nci64_8 = al_put(Ci64M, D0, Rv_3),
                                                                                    Nfit_8 = al_put(Fit61M, D0, true),
                                                                                    xa_air_opt_l_sr_insts(
                                                                                        Insts,
                                                                                        al_wrap((I + 1)),
                                                                                        N,
                                                                                        Valtbl,
                                                                                        Blocks,
                                                                                        Tag0M,
                                                                                        Nci64_8,
                                                                                        Cb1M,
                                                                                        NotB1M,
                                                                                        DefM,
                                                                                        Nsubst_8,
                                                                                        [Nfit_8, AllocM, Fstore1],
                                                                                        TmpId,
                                                                                        xa_air_opt_l_sr_acc(Insts, I, Nins_13, Acc, Chg, true),
                                                                                        true
                                                                                    );
                                                                                    false -> case ((Opstr_1 =:= "l.and") andalso
                                                                                        (((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                                (al_cdr(Cb_2) >= 0) andalso
                                                                                                (al_cdr(Cb_2) =< 7) andalso
                                                                                                al_truthy(xa_air_opt_l_op_tag0_p(A0_5, Tag0M))) orelse
                                                                                            ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                                (al_cdr(Ca_2) >= 0) andalso
                                                                                                (al_cdr(Ca_2) =< 7) andalso
                                                                                                al_truthy(xa_air_opt_l_op_tag0_p(A1_2, Tag0M))))) of
                                                                                        true -> Nins_14 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', 0], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                                        Nsubst_9 = al_put(Subst, D0, ['imm-i', 0]),
                                                                                        Nci64_9 = al_put(Ci64M, D0, 0),
                                                                                        Ntag0_9 = al_put(Tag0M, D0, true),
                                                                                        Nfit_9 = al_put(Fit61M, D0, true),
                                                                                        xa_air_opt_l_sr_insts(
                                                                                            Insts,
                                                                                            al_wrap((I + 1)),
                                                                                            N,
                                                                                            Valtbl,
                                                                                            Blocks,
                                                                                            Ntag0_9,
                                                                                            Nci64_9,
                                                                                            Cb1M,
                                                                                            NotB1M,
                                                                                            DefM,
                                                                                            Nsubst_9,
                                                                                            [Nfit_9, AllocM, Fstore1],
                                                                                            TmpId,
                                                                                            xa_air_opt_l_sr_acc(Insts, I, Nins_14, Acc, Chg, true),
                                                                                            true
                                                                                        );
                                                                                        false -> case ((Opstr_1 =:= "l.sar") andalso
                                                                                            (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                            (al_cdr(Cb_2) == 3) andalso
                                                                                            (xa_air_v_op_tag(A0_5) =:= var) andalso
                                                                                            al_truthy(begin
                                                                                                Da0 = maps:get(xa_air_v_op_arg1(A0_5), DefM, nil),
                                                                                                case (not (Da0 =:= nil orelse Da0 =:= [])) of
                                                                                                    true ->
                                                                                                        case (al_car(Da0) =:= shl) of
                                                                                                            true ->
                                                                                                                case (al_nth(2, Da0) == 3) of
                                                                                                                    true ->
                                                                                                                        xa_air_opt_l_op_fit61_p(al_nth(1, Da0), Fit61M, Valtbl);
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                            false -> nil
                                                                                                        end;
                                                                                                    false -> nil
                                                                                                end
                                                                                            end)) of
                                                                                            true -> XOp_2 = al_nth(1, maps:get(xa_air_v_op_arg1(A0_5), DefM, nil)),
                                                                                            Cr_8 = xa_air_opt_l_copy_to_op(D0, XOp_2, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                                            xa_air_opt_l_sr_insts(
                                                                                                Insts,
                                                                                                al_wrap((I + 1)),
                                                                                                N,
                                                                                                Valtbl,
                                                                                                Blocks,
                                                                                                al_nth(1, Cr_8),
                                                                                                al_nth(2, Cr_8),
                                                                                                Cb1M,
                                                                                                NotB1M,
                                                                                                al_nth(3, Cr_8),
                                                                                                al_nth(0, Cr_8),
                                                                                                [al_nth(4, Cr_8), AllocM, Fstore1],
                                                                                                TmpId,
                                                                                                xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                                true
                                                                                            );
                                                                                            false -> case ((Opstr_1 =:= "l.mul") andalso
                                                                                                (((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Cb_2)) >= 1)) orelse
                                                                                                    ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Ca_2)) >= 1)))) of
                                                                                                true -> RightP = ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (xa_air_opt_pow2_exp(al_cdr(Cb_2)) >= 1)),
                                                                                                XOp_3 = case al_truthy(RightP) of
                                                                                                    true -> A0_5;
                                                                                                    false -> A1_2
                                                                                                end,
                                                                                                K = xa_air_opt_pow2_exp(
                                                                                                    case al_truthy(RightP) of
                                                                                                        true -> al_cdr(Cb_2);
                                                                                                        false -> al_cdr(Ca_2)
                                                                                                    end
                                                                                                ),
                                                                                                Nins_15 = xa_air_mk_inst(Dsts, "l.shl", [XOp_3, ['imm-i', K]], Facts, Isrc, Attrs),
                                                                                                IsT0_1 = case (K >= 3) of
                                                                                                    AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                                                    _ ->
                                                                                                        xa_air_opt_l_op_tag0_p(XOp_3, Tag0M)
                                                                                                end,
                                                                                                Ntag0_10 = case al_truthy(IsT0_1) of
                                                                                                    true -> al_put(Tag0M, D0, true);
                                                                                                    false -> Tag0M
                                                                                                end,
                                                                                                Ndef_9 = al_put(DefM, D0, [shl, XOp_3, K]),
                                                                                                xa_air_opt_l_sr_insts(
                                                                                                    Insts,
                                                                                                    al_wrap((I + 1)),
                                                                                                    N,
                                                                                                    Valtbl,
                                                                                                    Blocks,
                                                                                                    Ntag0_10,
                                                                                                    Ci64M,
                                                                                                    Cb1M,
                                                                                                    NotB1M,
                                                                                                    Ndef_9,
                                                                                                    Subst,
                                                                                                    Ext1,
                                                                                                    TmpId,
                                                                                                    xa_air_opt_l_sr_acc(Insts, I, Nins_15, Acc, Chg, true),
                                                                                                    true
                                                                                                );
                                                                                                false -> IsT0_2 = case (Opstr_1 =:= "l.shl") of
                                                                                                    true -> case case (not (Cb_2 =:= nil orelse Cb_2 =:= [])) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_2))) of
                                                                                                                true ->
                                                                                                                    ((al_cdr(Cb_2) band 63) >= 3);
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end of
                                                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                                        _ ->
                                                                                                            xa_air_opt_l_op_tag0_p(A0_5, Tag0M)
                                                                                                    end;
                                                                                                    false -> case (Opstr_1 =:= "l.mul") of
                                                                                                        true -> case xa_air_opt_l_op_tag0_p(A0_5, Tag0M) of
                                                                                                            AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                                            _ ->
                                                                                                                xa_air_opt_l_op_tag0_p(A1_2, Tag0M)
                                                                                                        end;
                                                                                                        false -> case (Opstr_1 =:= "l.and") of
                                                                                                            true -> case ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso (al_mod(al_cdr(Ca_2), 8) == 0)) of
                                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                                _ ->
                                                                                                                    case ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso (al_mod(al_cdr(Cb_2), 8) == 0)) of
                                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                                        _ ->
                                                                                                                            case al_truthy(xa_air_opt_l_op_tag0_p(A0_5, Tag0M)) of
                                                                                                                                true ->
                                                                                                                                    xa_air_opt_l_op_tag0_p(A1_2, Tag0M);
                                                                                                                                false -> nil
                                                                                                                            end
                                                                                                                    end
                                                                                                            end;
                                                                                                            false -> case ((Opstr_1 =:= "l.add") orelse
                                                                                                                (Opstr_1 =:= "l.sub") orelse
                                                                                                                (Opstr_1 =:= "l.or") orelse
                                                                                                                (Opstr_1 =:= "l.xor")) of
                                                                                                                true -> case al_truthy(xa_air_opt_l_op_tag0_p(A0_5, Tag0M)) of
                                                                                                                    true ->
                                                                                                                        xa_air_opt_l_op_tag0_p(A1_2, Tag0M);
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                                false -> nil
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end,
                                                                                                Ntag0_11 = case al_truthy(IsT0_2) of
                                                                                                    true -> al_put(Tag0M, D0, true);
                                                                                                    false -> Tag0M
                                                                                                end,
                                                                                                Ndef_10 = case ((Opstr_1 =:= "l.shl") andalso
                                                                                                    (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                                    al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_2)))) of
                                                                                                    true -> al_put(DefM, D0, [shl, A0_5, (al_cdr(Cb_2) band 63)]);
                                                                                                    false -> case ((Opstr_1 =:= "l.add") andalso
                                                                                                        (xa_air_v_op_tag(A0_5) =:= var) andalso
                                                                                                        (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                                        is_number(al_cdr(Cb_2)) andalso
                                                                                                        (not is_float(al_cdr(Cb_2))) andalso
                                                                                                        (al_str(xa_air_v_op_type(A0_5, Valtbl)) =:= "i64")) of
                                                                                                        true -> al_put(DefM, D0, ['add-imm', A0_5, al_cdr(Cb_2)]);
                                                                                                        false -> case ((Opstr_1 =:= "l.add") andalso
                                                                                                            (xa_air_v_op_tag(A1_2) =:= var) andalso
                                                                                                            (not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                                            is_number(al_cdr(Ca_2)) andalso
                                                                                                            (not is_float(al_cdr(Ca_2))) andalso
                                                                                                            (al_str(xa_air_v_op_type(A1_2, Valtbl)) =:= "i64")) of
                                                                                                            true -> al_put(DefM, D0, ['add-imm', A1_2, al_cdr(Ca_2)]);
                                                                                                            false -> case ((Opstr_1 =:= "l.sub") andalso
                                                                                                                (xa_air_v_op_tag(A0_5) =:= var) andalso
                                                                                                                (not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                                                is_number(al_cdr(Cb_2)) andalso
                                                                                                                (not is_float(al_cdr(Cb_2))) andalso
                                                                                                                (al_str(xa_air_v_op_type(A0_5, Valtbl)) =:= "i64")) of
                                                                                                                true -> al_put(DefM, D0, ['add-imm', A0_5, (0 - al_cdr(Cb_2))]);
                                                                                                                false -> DefM
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end,
                                                                                                IsF61 = case (Opstr_1 =:= "l.sar") of
                                                                                                    true -> case (not (Cb_2 =:= nil orelse Cb_2 =:= [])) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_2))) of
                                                                                                                true ->
                                                                                                                    ((al_cdr(Cb_2) band 63) >= 3);
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                    false -> case (Opstr_1 =:= "l.shr") of
                                                                                                        true -> case (not (Cb_2 =:= nil orelse Cb_2 =:= [])) of
                                                                                                            true ->
                                                                                                                case al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_2))) of
                                                                                                                    true ->
                                                                                                                        ((al_cdr(Cb_2) band 63) >= 4);
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                            false -> nil
                                                                                                        end;
                                                                                                        false -> case (Opstr_1 =:= "l.and") of
                                                                                                            true -> case ((not (Ca_2 =:= nil orelse Ca_2 =:= [])) andalso
                                                                                                                (al_cdr(Ca_2) >= 0) andalso
                                                                                                                (al_cdr(Ca_2) =< 1152921504606846975)) of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case ((not (Cb_2 =:= nil orelse Cb_2 =:= [])) andalso
                                                                                                                        (al_cdr(Cb_2) >= 0) andalso
                                                                                                                        (al_cdr(Cb_2) =< 1152921504606846975)) of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            case al_truthy(xa_air_opt_l_op_fit61_p(A0_5, Fit61M, Valtbl)) of
                                                                                                                                true ->
                                                                                                                                    xa_air_opt_l_op_fit61_p(A1_2, Fit61M, Valtbl);
                                                                                                                                false -> nil
                                                                                                                            end
                                                                                                                    end
                                                                                                            end;
                                                                                                            false -> case ((Opstr_1 =:= "l.or") orelse (Opstr_1 =:= "l.xor")) of
                                                                                                                true -> case al_truthy(xa_air_opt_l_op_fit61_p(A0_5, Fit61M, Valtbl)) of
                                                                                                                    true ->
                                                                                                                        xa_air_opt_l_op_fit61_p(A1_2, Fit61M, Valtbl);
                                                                                                                    false -> nil
                                                                                                                end;
                                                                                                                false -> nil
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end,
                                                                                                Nfit_10 = case al_truthy(IsF61) of
                                                                                                    true -> al_put(Fit61M, D0, true);
                                                                                                    false -> Fit61M
                                                                                                end,
                                                                                                Next_2 = case (Nfit_10 =:= Fit61M) of
                                                                                                    true -> Ext1;
                                                                                                    false -> [Nfit_10, AllocM, Fstore1]
                                                                                                end,
                                                                                                xa_air_opt_l_sr_insts(
                                                                                                    Insts,
                                                                                                    al_wrap((I + 1)),
                                                                                                    N,
                                                                                                    Valtbl,
                                                                                                    Blocks,
                                                                                                    Ntag0_11,
                                                                                                    Ci64M,
                                                                                                    Cb1M,
                                                                                                    NotB1M,
                                                                                                    Ndef_10,
                                                                                                    Subst,
                                                                                                    Next_2,
                                                                                                    TmpId,
                                                                                                    AccKeep,
                                                                                                    NchgKeep
                                                                                                )
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end;
                                                            false -> case (((Opstr_1 =:= "l.add.ovf") orelse (Opstr_1 =:= "l.sub.ovf") orelse (Opstr_1 =:= "l.mul.ovf")) andalso
                                                                (is_list(Args) andalso Args =/= []) andalso
                                                                al_pairp(al_cdr(Args))) of
                                                                true -> T0A = xa_air_opt_l_op_tag0_p(al_nth(0, Args), Tag0M),
                                                                T0B = xa_air_opt_l_op_tag0_p(al_nth(1, Args), Tag0M),
                                                                IsT0_3 = case (Opstr_1 =:= "l.mul.ovf") of
                                                                    true -> case T0A of AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15; _ -> T0B end;
                                                                    false -> case al_truthy(T0A) of true -> T0B; false -> nil end
                                                                end,
                                                                Ntag0_12 = case al_truthy(IsT0_3) of
                                                                    true -> al_put(Tag0M, D0, true);
                                                                    false -> Tag0M
                                                                end,
                                                                xa_air_opt_l_sr_insts(
                                                                    Insts,
                                                                    al_wrap((I + 1)),
                                                                    N,
                                                                    Valtbl,
                                                                    Blocks,
                                                                    Ntag0_12,
                                                                    Ci64M,
                                                                    Cb1M,
                                                                    NotB1M,
                                                                    DefM,
                                                                    Subst,
                                                                    Ext1,
                                                                    TmpId,
                                                                    AccKeep,
                                                                    NchgKeep
                                                                );
                                                                false -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                    al_pairp(al_cdr(Args)) andalso
                                                                    al_truthy(xa_air_opt_l_cmp_op_p(Opstr_1))) of
                                                                    true -> A0_6 = al_nth(0, Args),
                                                                    A1_3 = al_nth(1, Args),
                                                                    Ca_3 = xa_air_opt_l_op_const_i64(A0_6, Ci64M),
                                                                    Cb_3 = xa_air_opt_l_op_const_i64(A1_3, Ci64M),
                                                                    Res = case ((xa_air_v_op_tag(A0_6) =:= var) andalso
                                                                        (xa_air_v_op_tag(A1_3) =:= var) andalso
                                                                        (xa_air_v_op_arg1(A0_6) =:= xa_air_v_op_arg1(A1_3))) of
                                                                        true -> xa_air_opt_l_same_cmp_truth(Opstr_1);
                                                                        false -> case ((not (Ca_3 =:= nil orelse Ca_3 =:= [])) andalso
                                                                            (not (Cb_3 =:= nil orelse Cb_3 =:= [])) andalso
                                                                            al_truthy(xa_air_l_fixnum_fits(al_cdr(Ca_3))) andalso
                                                                            al_truthy(xa_air_l_fixnum_fits(al_cdr(Cb_3)))) of
                                                                            true -> xa_air_opt_l_eval_cmp(Opstr_1, al_cdr(Ca_3), al_cdr(Cb_3));
                                                                            false -> nil
                                                                        end
                                                                    end,
                                                                    case (not (Res =:= nil orelse Res =:= [])) of
                                                                        true ->
                                                                            Truth = al_cdr(Res),
                                                                            Nins_16 = xa_air_opt_l_b1_fold_inst(Dsts, Isrc, Attrs, Truth),
                                                                            xa_air_opt_l_sr_insts(
                                                                                Insts,
                                                                                al_wrap((I + 1)),
                                                                                N,
                                                                                Valtbl,
                                                                                Blocks,
                                                                                Tag0M,
                                                                                Ci64M,
                                                                                al_put(Cb1M, D0, case al_truthy(Truth) of
                                                                                    true -> true;
                                                                                    false -> false
                                                                                end),
                                                                                NotB1M,
                                                                                DefM,
                                                                                Subst,
                                                                                Ext1,
                                                                                TmpId,
                                                                                xa_air_opt_l_sr_acc(Insts, I, Nins_16, Acc, Chg, true),
                                                                                true
                                                                            );
                                                                        false ->
                                                                            Zb = xa_air_opt_l_match_zext_b1(Opstr_1, A0_6, A1_3, Ca_3, Cb_3, DefM),
                                                                            Eq7v = case (Zb =:= nil orelse Zb =:= []) of
                                                                                true -> xa_air_opt_match_eq7_var(Opstr_1, Args);
                                                                                false -> nil
                                                                            end,
                                                                            Vb = case (Eq7v =:= nil orelse Eq7v =:= []) of
                                                                                true -> nil;
                                                                                false -> maps:get(Eq7v, DefM, nil)
                                                                            end,
                                                                            SelOp = case ((not (Vb =:= nil orelse Vb =:= [])) andalso
                                                                                (al_car(Vb) =:= 'val-bits') andalso
                                                                                (xa_air_v_op_tag(al_nth(1, Vb)) =:= var)) of
                                                                                true -> maps:get(xa_air_v_op_arg1(al_nth(1, Vb)), DefM, nil);
                                                                                false -> nil
                                                                            end,
                                                                            case ((is_list(Zb) andalso Zb =/= []) andalso al_truthy(al_cdr(Zb))) of
                                                                                true -> xa_air_opt_l_sr_insts(
                                                                                    Insts,
                                                                                    al_wrap((I + 1)),
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    DefM,
                                                                                    al_put(Subst, D0, al_car(Zb)),
                                                                                    Ext1,
                                                                                    TmpId,
                                                                                    xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                    true
                                                                                );
                                                                                false -> case (is_list(Zb) andalso Zb =/= []) of
                                                                                    true -> xa_air_opt_l_sr_insts(
                                                                                        Insts,
                                                                                        al_wrap((I + 1)),
                                                                                        N,
                                                                                        Valtbl,
                                                                                        Blocks,
                                                                                        Tag0M,
                                                                                        Ci64M,
                                                                                        Cb1M,
                                                                                        al_put(NotB1M, D0, al_car(Zb)),
                                                                                        DefM,
                                                                                        Subst,
                                                                                        Ext1,
                                                                                        TmpId,
                                                                                        AccKeep,
                                                                                        NchgKeep
                                                                                    );
                                                                                    false -> case ((not (SelOp =:= nil orelse SelOp =:= [])) andalso
                                                                                        (al_car(SelOp) =:= 'select-bool') andalso
                                                                                        (xa_air_v_op_tag(al_nth(1, SelOp)) =:= var)) of
                                                                                        true -> FlagOp = al_nth(1, SelOp),
                                                                                        TIsNil = al_nth(2, SelOp),
                                                                                        IsEq = (Opstr_1 =:= "l.eq"),
                                                                                        case (IsEq =:= TIsNil) of
                                                                                            true ->
                                                                                                Cr_9 = xa_air_opt_l_copy_to_op(D0, FlagOp, "b1", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
                                                                                                xa_air_opt_l_sr_insts(
                                                                                                    Insts,
                                                                                                    al_wrap((I + 1)),
                                                                                                    N,
                                                                                                    Valtbl,
                                                                                                    Blocks,
                                                                                                    al_nth(1, Cr_9),
                                                                                                    al_nth(2, Cr_9),
                                                                                                    Cb1M,
                                                                                                    NotB1M,
                                                                                                    al_nth(3, Cr_9),
                                                                                                    al_nth(0, Cr_9),
                                                                                                    Ext1,
                                                                                                    TmpId,
                                                                                                    xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                                    true
                                                                                                );
                                                                                            false ->
                                                                                                xa_air_opt_l_sr_insts(
                                                                                                    Insts,
                                                                                                    al_wrap((I + 1)),
                                                                                                    N,
                                                                                                    Valtbl,
                                                                                                    Blocks,
                                                                                                    Tag0M,
                                                                                                    Ci64M,
                                                                                                    Cb1M,
                                                                                                    al_put(NotB1M, D0, FlagOp),
                                                                                                    DefM,
                                                                                                    Subst,
                                                                                                    Ext1,
                                                                                                    TmpId,
                                                                                                    AccKeep,
                                                                                                    NchgKeep
                                                                                                )
                                                                                        end;
                                                                                        false -> xa_air_opt_l_sr_insts(
                                                                                            Insts,
                                                                                            al_wrap((I + 1)),
                                                                                            N,
                                                                                            Valtbl,
                                                                                            Blocks,
                                                                                            Tag0M,
                                                                                            Ci64M,
                                                                                            Cb1M,
                                                                                            NotB1M,
                                                                                            DefM,
                                                                                            Subst,
                                                                                            Ext1,
                                                                                            TmpId,
                                                                                            AccKeep,
                                                                                            NchgKeep
                                                                                        )
                                                                                    end
                                                                                end
                                                                            end
                                                                    end;
                                                                    false -> case ((C2 =:= 115) andalso
                                                                        (Opstr_1 =:= "l.select") andalso
                                                                        (is_list(Args) andalso Args =/= []) andalso
                                                                        al_pairp(al_cdr(Args)) andalso
                                                                        al_pairp(al_cdr(al_cdr(Args)))) of
                                                                        true -> COp = al_nth(0, Args),
                                                                        Cv = case (xa_air_v_op_tag(COp) =:= var) of
                                                                            true -> maps:get(xa_air_v_op_arg1(COp), Cb1M, nil);
                                                                            false -> nil
                                                                        end,
                                                                        case (not (Cv =:= nil orelse Cv =:= [])) of
                                                                            true ->
                                                                                Arm = case (Cv =:= true) of
                                                                                    true -> al_nth(1, Args);
                                                                                    false -> al_nth(2, Args)
                                                                                end,
                                                                                Cr_10 = xa_air_opt_l_copy_to_op(
                                                                                    D0,
                                                                                    Arm,
                                                                                    al_str(xa_air_v_dst_type(al_car(Dsts))),
                                                                                    Valtbl,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    DefM,
                                                                                    Fit61M,
                                                                                    Subst
                                                                                ),
                                                                                xa_air_opt_l_sr_insts(
                                                                                    Insts,
                                                                                    al_wrap((I + 1)),
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    al_nth(1, Cr_10),
                                                                                    al_nth(2, Cr_10),
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    al_nth(3, Cr_10),
                                                                                    al_nth(0, Cr_10),
                                                                                    [al_nth(4, Cr_10), AllocM, Fstore1],
                                                                                    TmpId,
                                                                                    xa_air_opt_l_sr_acc(Insts, I, Ins_1, Acc, Chg, true),
                                                                                    true
                                                                                );
                                                                            false ->
                                                                                Tk = xa_air_opt_val_kind(al_nth(1, Args), DefM),
                                                                                Fk = xa_air_opt_val_kind(al_nth(2, Args), DefM),
                                                                                Ndef_11 = case ((not (Tk =:= nil orelse Tk =:= [])) andalso
                                                                                    (not (Fk =:= nil orelse Fk =:= [])) andalso
                                                                                    (not (Tk =:= Fk))) of
                                                                                    true -> al_put(DefM, D0, ['select-bool', COp, (Tk =:= 'k-nil')]);
                                                                                    false -> DefM
                                                                                end,
                                                                                Nfit_11 = case ((al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                                    al_truthy(xa_air_opt_l_op_fit61_p(al_nth(1, Args), Fit61M, Valtbl)) andalso
                                                                                    al_truthy(xa_air_opt_l_op_fit61_p(al_nth(2, Args), Fit61M, Valtbl))) of
                                                                                    true -> al_put(Fit61M, D0, true);
                                                                                    false -> Fit61M
                                                                                end,
                                                                                Next_3 = case (Nfit_11 =:= Fit61M) of
                                                                                    true -> Ext1;
                                                                                    false -> [Nfit_11, AllocM, Fstore1]
                                                                                end,
                                                                                xa_air_opt_l_sr_insts(
                                                                                    Insts,
                                                                                    al_wrap((I + 1)),
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    Ndef_11,
                                                                                    Subst,
                                                                                    Next_3,
                                                                                    TmpId,
                                                                                    AccKeep,
                                                                                    NchgKeep
                                                                                )
                                                                        end;
                                                                        false -> case ((C2 =:= 122) andalso
                                                                            (Opstr_1 =:= "l.zext") andalso
                                                                            (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                            (is_list(Args) andalso Args =/= [])) of
                                                                            true -> SOp = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
                                                                                true -> al_nth(1, Args);
                                                                                false -> al_car(Args)
                                                                            end,
                                                                            Cv_1 = case ((not (SOp =:= nil orelse SOp =:= [])) andalso (xa_air_v_op_tag(SOp) =:= var)) of
                                                                                true -> maps:get(xa_air_v_op_arg1(SOp), Cb1M, nil);
                                                                                false -> nil
                                                                            end,
                                                                            case (Cv_1 =:= nil orelse Cv_1 =:= []) of
                                                                                true ->
                                                                                    Sty = case (SOp =:= nil orelse SOp =:= []) of
                                                                                        true -> nil;
                                                                                        false -> al_str(xa_air_v_op_type(SOp, Valtbl))
                                                                                    end,
                                                                                    IsSmall = ((Sty =:= "b1") orelse (Sty =:= "i8") orelse (Sty =:= "i16") orelse (Sty =:= "i32")),
                                                                                    Nfit_12 = case al_truthy(IsSmall) of
                                                                                        true -> al_put(Fit61M, D0, true);
                                                                                        false -> Fit61M
                                                                                    end,
                                                                                    Ndef_12 = case ((Sty =:= "b1") andalso (xa_air_v_op_tag(SOp) =:= var)) of
                                                                                        true -> al_put(DefM, D0, ['zext-b1', SOp]);
                                                                                        false -> DefM
                                                                                    end,
                                                                                    Next_4 = case (Nfit_12 =:= Fit61M) of
                                                                                        true -> Ext1;
                                                                                        false -> [Nfit_12, AllocM, Fstore1]
                                                                                    end,
                                                                                    xa_air_opt_l_sr_insts(
                                                                                        Insts,
                                                                                        al_wrap((I + 1)),
                                                                                        N,
                                                                                        Valtbl,
                                                                                        Blocks,
                                                                                        Tag0M,
                                                                                        Ci64M,
                                                                                        Cb1M,
                                                                                        NotB1M,
                                                                                        Ndef_12,
                                                                                        Subst,
                                                                                        Next_4,
                                                                                        TmpId,
                                                                                        AccKeep,
                                                                                        NchgKeep
                                                                                    );
                                                                                false ->
                                                                                    Rv_4 = case (Cv_1 =:= true) of
                                                                                        true -> 1;
                                                                                        false -> 0
                                                                                    end,
                                                                                    Nins_17 = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv_4], ['imm-i', 0]], Facts, Isrc, Attrs),
                                                                                    Nsubst_10 = al_put(Subst, D0, ['imm-i', Rv_4]),
                                                                                    Nci64_10 = al_put(Ci64M, D0, Rv_4),
                                                                                    Nfit_13 = al_put(Fit61M, D0, true),
                                                                                    xa_air_opt_l_sr_insts(
                                                                                        Insts,
                                                                                        al_wrap((I + 1)),
                                                                                        N,
                                                                                        Valtbl,
                                                                                        Blocks,
                                                                                        Tag0M,
                                                                                        Nci64_10,
                                                                                        Cb1M,
                                                                                        NotB1M,
                                                                                        DefM,
                                                                                        Nsubst_10,
                                                                                        [Nfit_13, AllocM, Fstore1],
                                                                                        TmpId,
                                                                                        xa_air_opt_l_sr_acc(Insts, I, Nins_17, Acc, Chg, true),
                                                                                        true
                                                                                    )
                                                                            end;
                                                                            false -> case ((C2 =:= 115) andalso
                                                                                (Opstr_1 =:= "l.sext") andalso
                                                                                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "i64") andalso
                                                                                (is_list(Args) andalso Args =/= [])) of
                                                                                true -> SOp_1 = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
                                                                                    true -> al_nth(1, Args);
                                                                                    false -> al_car(Args)
                                                                                end,
                                                                                Sty_1 = case (SOp_1 =:= nil orelse SOp_1 =:= []) of
                                                                                    true -> nil;
                                                                                    false -> al_str(xa_air_v_op_type(SOp_1, Valtbl))
                                                                                end,
                                                                                IsSmall_1 = ((Sty_1 =:= "i8") orelse (Sty_1 =:= "i16") orelse (Sty_1 =:= "i32")),
                                                                                Nfit_14 = case al_truthy(IsSmall_1) of
                                                                                    true -> al_put(Fit61M, D0, true);
                                                                                    false -> Fit61M
                                                                                end,
                                                                                Next_5 = case (Nfit_14 =:= Fit61M) of
                                                                                    true -> Ext1;
                                                                                    false -> [Nfit_14, AllocM, Fstore1]
                                                                                end,
                                                                                xa_air_opt_l_sr_insts(
                                                                                    Insts,
                                                                                    al_wrap((I + 1)),
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    DefM,
                                                                                    Subst,
                                                                                    Next_5,
                                                                                    TmpId,
                                                                                    AccKeep,
                                                                                    NchgKeep
                                                                                );
                                                                                false -> xa_air_opt_l_sr_insts(
                                                                                    Insts,
                                                                                    al_wrap((I + 1)),
                                                                                    N,
                                                                                    Valtbl,
                                                                                    Blocks,
                                                                                    Tag0M,
                                                                                    Ci64M,
                                                                                    Cb1M,
                                                                                    NotB1M,
                                                                                    DefM,
                                                                                    Subst,
                                                                                    Ext1,
                                                                                    TmpId,
                                                                                    AccKeep,
                                                                                    NchgKeep
                                                                                )
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
xa_air_opt_l_sr_term(Term, NotB1M, Cb1M) ->
    T1 = case ((not (Term =:= nil orelse Term =:= [])) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (al_len(NotB1M) > 0)) of
        true ->
            Args = xa_air_term_args(Term),
            COp = al_nth(0, Args),
            case (xa_air_v_op_tag(COp) =:= var) of
                true ->
                    OrigC = maps:get(xa_air_v_op_arg1(COp), NotB1M, nil),
                    case (OrigC =:= nil orelse OrigC =:= []) of
                        true -> Term;
                        false ->
                            xa_air_mk_term(
                                "br",
                                [OrigC, al_nth(2, Args), al_nth(1, Args)],
                                xa_air_term_src(Term),
                                xa_air_term_attrs(Term)
                            )
                    end;
                false -> Term
            end;
        false -> Term
    end,
    xa_air_opt_cfold_term(T1, Cb1M).

%% Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
xa_air_opt_l_sr_rpo_loop(Rpo, Blocks, Valtbl, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Fit61M, Subst, TmpId, BlksM, CfgChg, HasHcase) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Subst, BlksM, CfgChg, HasHcase];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bname = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_car(Bb);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bparams = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_car(Bc);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            OrigTerm = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Battrs = case (is_list(Bf) andalso Bf =/= []) of
                true -> al_car(Bf);
                false -> nil
            end,
            Ir = xa_air_opt_l_sr_insts(
                Insts,
                0,
                al_len(Insts),
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                [Fit61M, nil, nil],
                TmpId,
                nil,
                nil
            ),
            Ir1 = al_cdr(Ir),
            Nt0 = al_car(Ir1),
            Ir2 = al_cdr(Ir1),
            Nci = al_car(Ir2),
            Ir3 = al_cdr(Ir2),
            Ncb1 = al_car(Ir3),
            Ir4 = al_cdr(Ir3),
            Nnotb1 = al_car(Ir4),
            Ir5 = al_cdr(Ir4),
            Ndef = al_car(Ir5),
            Ir6 = al_cdr(Ir5),
            Nsubst = al_car(Ir6),
            Ir7 = al_cdr(Ir6),
            Nfit = al_car(Ir7),
            Ir8 = al_cdr(Ir7),
            Ntmp = al_car(Ir8),
            Ir9 = al_cdr(Ir8),
            Ichg = al_car(Ir9),
            Nhcase = case HasHcase of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_car(al_cdr(Ir9))
            end,
            Term0 = case (al_len(Nsubst) =:= 0) of
                true -> OrigTerm;
                false -> xa_air_opt_subst_term(OrigTerm, Nsubst)
            end,
            Nterm = xa_air_opt_l_sr_term(Term0, Nnotb1, Ncb1),
            Tchg = (not (Nterm =:= Term0)),
            Bchg = case Ichg of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (not (Nterm =:= OrigTerm))
            end,
            NblksM = case al_truthy(Bchg) of
                true -> al_put(BlksM, B, xa_air_mk_blk(B, Bname, Bparams, al_nth(0, Ir), Nterm, Battrs));
                false -> BlksM
            end,
            xa_air_opt_l_sr_rpo_loop(
                al_cdr(Rpo),
                Blocks,
                Valtbl,
                Nt0,
                Nci,
                Ncb1,
                Nnotb1,
                Ndef,
                Nfit,
                Nsubst,
                Ntmp,
                NblksM,
                case CfgChg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Tchg end,
                Nhcase
            )
    end.

%% Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
%% Returns (blocks changed rpo-pair has-hcase).
xa_air_opt_l_sr_with_rpo_opt(Blocks, Valtbl, Blkidx, HasHnd) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks, nil, nil, nil];
        false ->
            RpoPair = case (Nb =:= 1) of
                true -> al_cons([0], al_put(#{}, 0, 0));
                false -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd)
            end,
            Rpo = al_car(RpoPair),
            Rr = xa_air_opt_l_sr_rpo_loop(Rpo, Blocks, Valtbl, #{}, #{}, #{}, #{}, #{}, #{}, #{}, 0, #{}, nil, nil),
            Subst = al_nth(0, Rr),
            BlksM = al_nth(1, Rr),
            CfgChg = al_nth(2, Rr),
            HasHcase = al_nth(3, Rr),
            case ((al_len(BlksM) =:= 0) andalso (al_len(Subst) =:= 0)) of
                true -> [Blocks, nil, RpoPair, HasHcase];
                false ->
                    Blks0 = case (al_len(BlksM) =:= 0) of
                        true -> Blocks;
                        false -> xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil)
                    end,
                    AllVis = (xa_air_opt_rn_count(al_cdr(RpoPair)) =:= Nb),
                    Blks1 = case ((al_len(Subst) =:= 0) orelse al_truthy(AllVis)) of
                        true -> Blks0;
                        false -> xa_air_opt_apply_subst_blks(Blks0, 0, al_len(Blks0), Subst, nil)
                    end,
                    [
                        Blks1,
                        true,
                        case al_truthy(CfgChg) of
                            true -> nil;
                            false -> RpoPair
                        end,
                        HasHcase
                    ]
            end
    end.

%% Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
xa_air_opt_l_sr_with_rpo(Blocks, Valtbl, Blkidx) ->
    Nb = al_len(Blocks),
    xa_air_opt_l_sr_with_rpo_opt(
        Blocks,
        Valtbl,
        Blkidx,
        case (Nb =< 1) of
            true -> nil;
            false -> xa_air_opt_has_handler_p(Blocks, 0, Nb)
        end
    ).

%% Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
xa_air_opt_l_sr_core(Blocks, Valtbl, Blkidx) ->
    Sr = xa_air_opt_l_sr_with_rpo(Blocks, Valtbl, Blkidx),
    al_cons(al_nth(0, Sr), al_nth(1, Sr)).

%% Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
xa_air_opt_l_sr(Fn) ->
    Sr = xa_air_opt_l_sr_core(xa_air_fn_blocks(Fn), xa_air_fn_valtbl(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(Sr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Sr))
    end.

%% Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
%% Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
xa_air_opt_l_const_alloc_size(Ins) ->
    Op = xa_air_inst_op(Ins),
    case (case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end =:= "l.alloc") of
        true ->
            Args = xa_air_inst_args(Ins),
            case ((is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args)) andalso
                (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-i') andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
                true ->
                    Sz = xa_air_v_op_arg1(al_nth(0, Args)),
                    case ((Sz >= 8) andalso (Sz =< xa_air_young_max()) andalso (al_mod(Sz, 8) == 0)) of
                        true -> Sz;
                        false -> -1
                    end;
                false -> -1
            end;
        false -> -1
    end.

%% Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
xa_air_opt_l_coalesce_barrier_p(Ins) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    case (Info =:= nil orelse Info =:= []) of
        true -> true;
        false ->
            Flags = xa_air_v_op_flags(Info),
            Eff = xa_air_opt_inst_eff_with_info(Ins, Info),
            case (not ((Eff band 508) =:= 0)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not ((Flags band 1001) =:= 0)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_v_any_call_op_p(Opstr) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    ((Opstr =:= "h.mv.call") orelse
                                        (Opstr =:= "l.alloc") orelse
                                        (Opstr =:= "l.alloc.fill") orelse
                                        (Opstr =:= "l.store.wb") orelse
                                        (Opstr =:= "l.memcpy") orelse
                                        (Opstr =:= "l.memset") orelse
                                        (Opstr =:= "l.tc.store") orelse
                                        (Opstr =:= "l.sys") orelse
                                        (Opstr =:= "h.arena.enter") orelse
                                        (Opstr =:= "h.arena.exit") orelse
                                        (Opstr =:= "h.catch.enter") orelse
                                        (Opstr =:= "h.catch.exit") orelse
                                        (Opstr =:= "h.fuel"))
                            end
                    end
            end
    end.

%% Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
xa_air_opt_l_strip_batch_attrs(Attrs) ->
    xa_air_opt_attrs_del(xa_air_opt_attrs_del(Attrs, "alloc-batch-total"), "alloc-batch-member").

%% Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
xa_air_opt_l_clear_batch_inst(Ins) ->
    case (al_str(xa_air_inst_op(Ins)) =:= "l.alloc") of
        true ->
            xa_air_mk_inst(
                xa_air_inst_dsts(Ins),
                xa_air_inst_op(Ins),
                xa_air_inst_args(Ins),
                xa_air_inst_facts(Ins),
                xa_air_inst_src(Ins),
                xa_air_opt_l_strip_batch_attrs(xa_air_inst_attrs(Ins))
            );
        false -> Ins
    end.

%% Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
xa_air_opt_l_mark_batch_insts(Insts, I, N, BatchMap, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = xa_air_opt_l_clear_batch_inst(al_at(Insts, I)),
            Bval = maps:get(I, BatchMap, nil),
            Nins = case (Bval =:= nil orelse Bval =:= []) of
                true -> Ins;
                false ->
                    Nattrs = case (Bval =:= member) of
                        true -> xa_air_opt_attrs_set(xa_air_inst_attrs(Ins), "alloc-batch-member", true);
                        false -> xa_air_opt_attrs_set(xa_air_inst_attrs(Ins), "alloc-batch-total", Bval)
                    end,
                    xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        xa_air_inst_op(Ins),
                        xa_air_inst_args(Ins),
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        Nattrs
                    )
            end,
            xa_air_opt_l_mark_batch_insts(Insts, al_wrap((I + 1)), N, BatchMap, al_cons(Nins, Acc))
    end.

%% Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap) ->
    case ((LeaderIdx < 0) orelse (Members =:= nil orelse Members =:= [])) of
        true -> BatchMap;
        false ->
            xa_air_opt_l_flush_members(
                Members,
                al_put(case (BatchMap =:= nil orelse BatchMap =:= []) of
                    true -> #{};
                    false -> BatchMap
                end, LeaderIdx, Total)
            )
    end.

%% Marks every follower instruction index of a coalesced allocation batch as 'member.
xa_air_opt_l_flush_members(Members, BatchMap) ->
    case (Members =:= nil orelse Members =:= []) of
        true -> BatchMap;
        false -> xa_air_opt_l_flush_members(al_cdr(Members), al_put(BatchMap, al_car(Members), member))
    end.

%% Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
xa_air_opt_l_scan_coalesce(Insts, I, N, LeaderIdx, Members, Total, BatchMap) ->
    case (I >= N) of
        true -> xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap);
        false ->
            Ins = al_at(Insts, I),
            Sz = xa_air_opt_l_const_alloc_size(Ins),
            case (Sz > 0) of
                true -> case ((LeaderIdx >= 0) andalso ((Total + Sz) =< xa_air_young_max())) of
                    true ->
                        xa_air_opt_l_scan_coalesce(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            LeaderIdx,
                            al_cons(I, Members),
                            (Total + Sz),
                            BatchMap
                        );
                    false ->
                        Bm1 = xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap),
                        xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, I, nil, Sz, Bm1)
                end;
                false -> case ((LeaderIdx >= 0) andalso al_truthy(xa_air_opt_l_coalesce_barrier_p(Ins))) of
                    true -> Bm1_1 = xa_air_opt_l_flush_batch(LeaderIdx, Members, Total, BatchMap),
                    xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, -1, nil, 0, Bm1_1);
                    false -> xa_air_opt_l_scan_coalesce(Insts, al_wrap((I + 1)), N, LeaderIdx, Members, Total, BatchMap)
                end
            end
    end.

%% Annotates coalesced allocation batches within a single basic block.
xa_air_opt_l_coalesce_blk(Blk) ->
    Insts = xa_air_blk_insts(Blk),
    N = al_len(Insts),
    case (N < 2) of
        true -> [Blk];
        false ->
            Bm = xa_air_opt_l_scan_coalesce(Insts, 0, N, -1, nil, 0, nil),
            case (Bm =:= nil orelse Bm =:= []) of
                true -> [Blk];
                false ->
                    Ninsts = xa_air_opt_l_mark_batch_insts(Insts, 0, N, Bm, nil),
                    al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
), true)
            end
    end.

%% Runs allocation-coalescing batch annotation across every block in a block vector.
xa_air_opt_l_coalesce_blks(Blocks, B, Nb, Acc, Changed) ->
    case (B >= Nb) of
        true ->
            case (Changed =:= nil orelse Changed =:= []) of
                true -> [Blocks];
                false -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), true)
            end;
        false ->
            Br = xa_air_opt_l_coalesce_blk(al_at(Blocks, B)),
            xa_air_opt_l_coalesce_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_cons(al_car(Br), Acc),
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Br) end
            )
    end.

%% Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
xa_air_opt_l_coalesce(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Cr = xa_air_opt_l_coalesce_blks(Blocks, 0, al_len(Blocks), nil, nil),
    case al_null(al_cdr(Cr)) of
        true -> Fn;
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                al_car(Cr),
                xa_air_fn_valtbl(Fn),
                xa_air_fn_valord(Fn),
                xa_air_fn_blkidx(Fn),
                xa_air_fn_attrs(Fn)
            )
    end.

%% L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
%% Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
xa_air_opt_l_passthru_target(Blk) ->
    Ba = case (is_list(Blk) andalso Blk =/= []) of
        true -> al_cdr(Blk);
        false -> nil
    end,
    Bb = case (is_list(Ba) andalso Ba =/= []) of
        true -> al_cdr(Ba);
        false -> nil
    end,
    Bc = case (is_list(Bb) andalso Bb =/= []) of
        true -> al_cdr(Bb);
        false -> nil
    end,
    Bparams = case (is_list(Bc) andalso Bc =/= []) of
        true -> al_car(Bc);
        false -> nil
    end,
    Bd = case (is_list(Bc) andalso Bc =/= []) of
        true -> al_cdr(Bc);
        false -> nil
    end,
    Binsts = case (is_list(Bd) andalso Bd =/= []) of
        true -> al_car(Bd);
        false -> nil
    end,
    case ((case (is_list(Ba) andalso Ba =/= []) of
            true -> al_car(Ba);
            false -> nil
        end =:= 0) orelse
        (is_list(Bparams) andalso Bparams =/= []) orelse
        (not (al_len(Binsts) =:= 0))) of
        true -> nil;
        false ->
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Battrs = case (is_list(Bf) andalso Bf =/= []) of
                true -> al_car(Bf);
                false -> nil
            end,
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(begin
                    Top = xa_air_term_op(Term),
                    (case is_list(Top) of
                    true -> Top;
                    false -> al_str(Top)
                end =:= "jump")
                end) andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header")))) of
                true ->
                    Tgt = al_car(Targs),
                    case ((xa_air_v_op_tag(Tgt) =:= 'blk-ref') andalso
                        (not (xa_air_v_op_arg1(Tgt) =:= case (is_list(Bb) andalso Bb =/= []) of
                            true -> al_car(Bb);
                            false -> nil
                        end))) of
                        true -> Tgt;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Finds a branch-join shape and its required single-use names before scanning any uses.
xa_air_opt_l_cbr_candidate(Blk) ->
    Bparams = xa_air_blk_params(Blk),
    Insts = xa_air_blk_insts(Blk),
    case ((xa_air_blk_id(Blk) =:= 0) orelse
        (not (is_list(Bparams) andalso Bparams =/= [])) orelse
        al_pairp(al_cdr(Bparams)) orelse
        (al_len(Insts) > 2)) of
        true -> nil;
        false ->
            Bname = xa_air_blk_name(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            Term = xa_air_blk_term(Blk),
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(begin
                    Top = xa_air_term_op(Term),
                    (case is_list(Top) of
                    true -> Top;
                    false -> al_str(Top)
                end =:= "br")
                end) andalso
                al_pairp(xa_air_term_args(Term)) andalso
                al_pairp(al_cdr(xa_air_term_args(Term))) andalso
                al_pairp(al_cdr(al_cdr(xa_air_term_args(Term)))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header")))) of
                true ->
                    Targs = xa_air_term_args(Term),
                    COp = al_nth(0, Targs),
                    TRef = al_nth(1, Targs),
                    FRef = al_nth(2, Targs),
                    case ((xa_air_v_op_tag(COp) =:= var) andalso
                        (xa_air_v_op_tag(TRef) =:= 'blk-ref') andalso
                        (xa_air_v_op_tag(FRef) =:= 'blk-ref') andalso
                        (not (xa_air_v_op_arg1(TRef) =:= Bname)) andalso
                        (not (xa_air_v_op_arg1(FRef) =:= Bname))) of
                        true ->
                            P = xa_air_v_param_name(al_car(Bparams)),
                            Pty = al_str(xa_air_v_param_type(al_car(Bparams))),
                            Cname = xa_air_v_op_arg1(COp),
                            Ni = al_len(Insts),
                            case ((Ni =:= 0) andalso (Pty =:= "b1") andalso (Cname =:= P)) of
                                true -> [['b1-direct', TRef, FRef] | [P]];
                                false -> case ((Ni =:= 2) andalso (Pty =:= "val")) of
                                    true -> I0 = al_at(Insts, 0),
                                    I1 = al_at(Insts, 1),
                                    D0s = xa_air_inst_dsts(I0),
                                    D1s = xa_air_inst_dsts(I1),
                                    case ((al_str(xa_air_inst_op(I0)) =:= "l.val.bits") andalso
                                        (is_list(D0s) andalso D0s =/= []) andalso
                                        al_null(al_cdr(D0s)) andalso
                                        (al_str(xa_air_v_dst_type(al_car(D0s))) =:= "i64") andalso
                                        (xa_air_inst_args(I0) =:= [[var, P]]) andalso
                                        (is_list(D1s) andalso D1s =/= []) andalso
                                        al_null(al_cdr(D1s)) andalso
                                        (xa_air_v_dst_name(al_car(D1s)) =:= Cname)) of
                                        true ->
                                            V1 = xa_air_v_dst_name(al_car(D0s)),
                                            Op1 = al_str(xa_air_inst_op(I1)),
                                            Eq7v = xa_air_opt_match_eq7_var(Op1, xa_air_inst_args(I1)),
                                            case (Eq7v =:= V1) of
                                                true ->
                                                    [[
    case (Op1 =:= "l.eq") of
        true -> 'val-is-nil';
        false -> 'val-not-nil'
    end,
    TRef,
    FRef
] | [P, V1, Cname]];
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Tests only the SSA names whose single-use status matters for a threading candidate.
xa_air_opt_l_cbr_single_uses_p(Names, UsesM) ->
    case (Names =:= nil orelse Names =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (maps:get(al_car(Names), UsesM, nil) =:= 1) of
                true ->
                    xa_air_opt_l_cbr_single_uses_p(al_cdr(Names), UsesM);
                false -> nil
            end
    end.

%% Shares a whole-function use count lazily across the structurally eligible branch joins.
xa_air_opt_l_build_pt_cbr_maps(Blocks, B, Nb, UsesM, PtM, CbrM) ->
    case (B >= Nb) of
        true -> al_cons(PtM, CbrM);
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Pt = xa_air_opt_l_passthru_target(Blk),
            Npt = case (Pt =:= nil orelse Pt =:= []) of
                true -> PtM;
                false -> al_put(PtM, Bname, Pt)
            end,
            Cand = case (Pt =:= nil orelse Pt =:= []) of
                true -> xa_air_opt_l_cbr_candidate(Blk);
                false -> nil
            end,
            Nu = case ((not (Cand =:= nil orelse Cand =:= [])) andalso (UsesM =:= nil orelse UsesM =:= [])) of
                true -> xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{});
                false -> UsesM
            end,
            Ncbr = case ((not (Cand =:= nil orelse Cand =:= [])) andalso
                al_truthy(xa_air_opt_l_cbr_single_uses_p(al_cdr(Cand), Nu))) of
                true -> al_put(CbrM, Bname, al_car(Cand));
                false -> CbrM
            end,
            xa_air_opt_l_build_pt_cbr_maps(Blocks, al_wrap((B + 1)), Nb, Nu, Npt, Ncbr)
    end.

%% First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
%% `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
%% Returns `(pt-m cands-rev want nw)`.
% -spec xa_air_opt_l_pt_cbr_scan(any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_pt_cbr_scan(Blocks, B, Nb, PtM, Cands, Want, Nw) ->
    case (B >= Nb) of
        true -> [PtM, Cands, Want, Nw];
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Pt = xa_air_opt_l_passthru_target(Blk),
            Cand = case (Pt =:= nil orelse Pt =:= []) of
                true -> xa_air_opt_l_cbr_candidate(Blk);
                false -> nil
            end,
            case (not (Pt =:= nil orelse Pt =:= [])) of
                true -> xa_air_opt_l_pt_cbr_scan(Blocks, al_wrap((B + 1)), Nb, al_put(PtM, Bname, Pt), Cands, Want, Nw);
                false -> case (Cand =:= nil orelse Cand =:= []) of
                    true -> xa_air_opt_l_pt_cbr_scan(Blocks, al_wrap((B + 1)), Nb, PtM, Cands, Want, Nw);
                    false -> Wr = xa_air_opt_l_cbr_want_names(al_cdr(Cand), Want, Nw),
                    xa_air_opt_l_pt_cbr_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        PtM,
                        al_cons(al_cons(Bname, Cand), Cands),
                        al_car(Wr),
                        al_cdr(Wr)
                    )
                end
            end
    end.

%% Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
% -spec xa_air_opt_l_cbr_want_names(any(), any(), integer()) -> any().
xa_air_opt_l_cbr_want_names(Names, Want, Nw) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Want, Nw);
        false -> case maps:is_key(al_car(Names), Want) of
            true -> xa_air_opt_l_cbr_want_names(al_cdr(Names), Want, Nw);
            false -> xa_air_opt_l_cbr_want_names(al_cdr(Names), al_put(Want, al_car(Names), Nw), al_wrap((Nw + 1)))
        end
    end.

%% Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
%% xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_ops(any(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_ops(Wl, Want, Cnt) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Cnt;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> K = maps:get(al_car(al_cdr(Op)), Want, nil),
                        case (K =:= nil orelse K =:= []) of
                            true -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt);
                            false -> xa_air_opt_l_cbr_count_ops(Rem, Want, i64_vec_set(Cnt, K, al_wrap((al_at(Cnt, K) + 1))))
                        end;
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_l_cbr_count_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                Want,
                                Cnt
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_l_cbr_count_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            Want,
                                            Cnt
                                        );
                                    false -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt)
                                end;
                                false -> xa_air_opt_l_cbr_count_ops(Rem, Want, Cnt)
                            end
                        end
                    end
            end
    end.

%% Counts wanted-name uses over one block's instruction arguments.
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_insts(any(), integer(), integer(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_insts(Insts, I, N, Want, Cnt) ->
    case (I >= N) of
        true -> Cnt;
        false ->
            xa_air_opt_l_cbr_count_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Want,
                xa_air_opt_l_cbr_count_ops(xa_air_inst_args(al_at(Insts, I)), Want, Cnt)
            )
    end.

%% Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
% local
% !unique: Cnt: !i64-vec, -> !i64-vec
% -spec xa_air_opt_l_cbr_count_blks(any(), integer(), integer(), any(), list(integer())) -> list(integer()).
xa_air_opt_l_cbr_count_blks(Blocks, B, Nb, Want, Cnt) ->
    case (B >= Nb) of
        true -> Cnt;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            xa_air_opt_l_cbr_count_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Want,
                xa_air_opt_l_cbr_count_ops(
                    case (Term =:= nil orelse Term =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Term)
                    end,
                    Want,
                    xa_air_opt_l_cbr_count_insts(Insts, 0, al_len(Insts), Want, Cnt)
                )
            )
    end.

%% True when every name of a candidate has exactly one use in the counter slots.
xa_air_opt_l_cbr_single_slots_p(Names, Want, Cnt) ->
    case (Names =:= nil orelse Names =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Cnt, maps:get(al_car(Names), Want, nil)) =:= 1) of
                true ->
                    xa_air_opt_l_cbr_single_slots_p(al_cdr(Names), Want, Cnt);
                false -> nil
            end
    end.

%% Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
xa_air_opt_l_cbr_collect(CandsRev, Want, Cnt, CbrM) ->
    case (CandsRev =:= nil orelse CandsRev =:= []) of
        true -> CbrM;
        false ->
            C = al_car(CandsRev),
            xa_air_opt_l_cbr_collect(
                al_cdr(CandsRev),
                Want,
                Cnt,
                case al_truthy(xa_air_opt_l_cbr_single_slots_p(al_cdr(al_cdr(C)), Want, Cnt)) of
                    true -> al_put(CbrM, al_car(C), al_car(al_cdr(C)));
                    false -> CbrM
                end
            )
    end.

%% Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
%% only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
% -spec xa_air_opt_l_pt_cbr_maps(any(), integer()) -> any().
xa_air_opt_l_pt_cbr_maps(Blocks, Nb) ->
    Sc = xa_air_opt_l_pt_cbr_scan(Blocks, 0, Nb, #{}, nil, #{}, 0),
    Cands = al_nth(1, Sc),
    Nw = al_nth(3, Sc),
    case (Cands =:= nil orelse Cands =:= []) of
        true -> al_cons(al_nth(0, Sc), #{});
        false -> case (Nw > xa_air_opt_dense_cap()) of
            true -> xa_air_opt_l_build_pt_cbr_maps(Blocks, 0, Nb, nil, #{}, #{});
            false -> Cnt = xa_air_opt_l_cbr_count_blks(
                Blocks,
                0,
                Nb,
                al_nth(2, Sc),
                al_vec(lists:duplicate(case (Nw =:= 0) of
                    true -> 1;
                    false -> Nw
                end, 0))
            ),
            al_cons(al_nth(0, Sc), xa_air_opt_l_cbr_collect(Cands, al_nth(2, Sc), Cnt, #{}))
        end
    end.

%% Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
xa_air_opt_l_scan_pred_selects(Insts, I, N, DefM, SelM, ArgOp) ->
    case (I >= N) of
        true ->
            Kind = xa_air_opt_val_kind(ArgOp, DefM),
            case (Kind =:= 'k-nil') of
                true -> 'nil-val';
                false -> case (Kind =:= 'k-non-nil') of
                    true -> 'non-nil-val';
                    false -> maps:get(xa_air_v_op_arg1(ArgOp), SelM, nil)
                end
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            D0 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            case (not is_list(D0)) of
                true -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp);
                false -> case ((Opstr =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
                    true -> Atag = xa_air_v_op_tag(al_nth(0, Args)),
                    case (Atag =:= 'imm-nil') of
                        true -> xa_air_opt_l_scan_pred_selects(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(DefM, D0, ['const-nil']),
                            SelM,
                            ArgOp
                        );
                        false -> case ((Atag =:= 'imm-t') orelse
                            (Atag =:= 'imm-sym') orelse
                            (Atag =:= 'imm-i') orelse
                            (Atag =:= 'imm-f') orelse
                            (Atag =:= 'imm-str') orelse
                            (Atag =:= 'imm-data')) of
                            true -> xa_air_opt_l_scan_pred_selects(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_put(DefM, D0, ['const-non-nil']),
                                SelM,
                                ArgOp
                            );
                            false -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp)
                        end
                    end;
                    false -> case (Opstr =:= "l.tag") of
                        true -> xa_air_opt_l_scan_pred_selects(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(DefM, D0, ['const-non-nil']),
                            SelM,
                            ArgOp
                        );
                        false -> case ((Opstr =:= "l.select") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_pairp(al_cdr(al_cdr(Args)))) of
                            true -> COp = al_nth(0, Args),
                            Tk = xa_air_opt_val_kind(al_nth(1, Args), DefM),
                            Fk = xa_air_opt_val_kind(al_nth(2, Args), DefM),
                            Nsel = case ((xa_air_v_op_tag(COp) =:= var) andalso
                                (not (Tk =:= nil orelse Tk =:= [])) andalso
                                (not (Fk =:= nil orelse Fk =:= [])) andalso
                                (not (Tk =:= Fk))) of
                                true -> al_put(SelM, D0, [COp, (Tk =:= 'k-non-nil')]);
                                false -> SelM
                            end,
                            xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, Nsel, ArgOp);
                            false -> xa_air_opt_l_scan_pred_selects(Insts, al_wrap((I + 1)), N, DefM, SelM, ArgOp)
                        end
                    end
                end
            end
    end.

%% Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
xa_air_opt_l_resolve_blkref(Bref, PtM, Visited, Steps) ->
    case ((Steps >= 32) orelse
        (not ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')))) of
        true -> Bref;
        false ->
            Bname = al_nth(1, Bref),
            Bargs = al_nth(2, Bref),
            case ((not (Bargs =:= nil orelse Bargs =:= [])) orelse maps:is_key(Bname, Visited)) of
                true -> Bref;
                false ->
                    Tgt = maps:get(Bname, PtM, nil),
                    case (Tgt =:= nil orelse Tgt =:= []) of
                        true -> Bref;
                        false -> xa_air_opt_l_resolve_blkref(Tgt, PtM, al_put(Visited, Bname, true), al_wrap((Steps + 1)))
                    end
            end
    end.

%% Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
xa_air_opt_l_thread_op(Opnd, PtM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> [Opnd];
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'blk-ref') of
                true -> Res = xa_air_opt_l_resolve_blkref(Opnd, PtM, #{}, 0),
                al_cons(Res, (not (Res =:= Opnd)));
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, Opnd),
                    Res_1 = xa_air_opt_l_resolve_blkref(Bref, PtM, #{}, 0),
                    case (Res_1 =:= Bref) of
                        true -> [Opnd];
                        false -> al_cons(['sw-arm', al_nth(1, Opnd), Res_1], true)
                    end;
                    false -> [Opnd]
                end
            end
    end.

%% Threads passthrough targets across an operand list for terminators or h.case instructions.
xa_air_opt_l_thread_ops(Ops, PtM, Acc, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(lists:reverse(Acc), Chg);
        false ->
            R = xa_air_opt_l_thread_op(al_car(Ops), PtM),
            xa_air_opt_l_thread_ops(
                al_cdr(Ops),
                PtM,
                al_cons(al_car(R), Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
xa_air_opt_l_thread_br_arm(Bref, Cname, TruthP, PtM, CbrM) ->
    case (not (xa_air_v_op_tag(Bref) =:= 'blk-ref')) of
        true -> [Bref];
        false ->
            Bname = xa_air_v_op_arg1(Bref),
            Bargs = xa_air_v_op_arg2(Bref),
            case ((is_list(Bargs) andalso Bargs =/= []) andalso
                al_null(al_cdr(Bargs)) andalso
                (xa_air_v_op_tag(al_car(Bargs)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(Bargs)) =:= Cname)) of
                true ->
                    Cbr = maps:get(Bname, CbrM, nil),
                    case ((not (Cbr =:= nil orelse Cbr =:= [])) andalso (al_nth(0, Cbr) =:= 'b1-direct')) of
                        true ->
                            Raw = case al_truthy(TruthP) of
                                true -> al_nth(1, Cbr);
                                false -> al_nth(2, Cbr)
                            end,
                            Res = case (al_len(PtM) =:= 0) of
                                true -> Raw;
                                false -> xa_air_opt_l_resolve_blkref(Raw, PtM, #{}, 0)
                            end,
                            al_cons(Res, true);
                        false -> [Bref]
                    end;
                false -> [Bref]
            end
    end.

%% Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
xa_air_opt_l_thread_cbr_term(Term, Insts, PtM, CbrM) ->
    case ((Term =:= nil orelse Term =:= []) orelse (al_len(CbrM) =:= 0)) of
        true -> [Term];
        false ->
            Top = al_str(xa_air_term_op(Term)),
            Targs = xa_air_term_args(Term),
            case ((Top =:= "br") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                al_pairp(al_cdr(Targs)) andalso
                al_pairp(al_cdr(al_cdr(Targs))) andalso
                (xa_air_v_op_tag(al_nth(0, Targs)) =:= var)) of
                true -> Cname = xa_air_v_op_arg1(al_nth(0, Targs)),
                Tr = xa_air_opt_l_thread_br_arm(al_nth(1, Targs), Cname, true, PtM, CbrM),
                Fr = xa_air_opt_l_thread_br_arm(al_nth(2, Targs), Cname, nil, PtM, CbrM),
                case (al_truthy(al_cdr(Tr)) orelse al_truthy(al_cdr(Fr))) of
                    true ->
                        al_cons(xa_air_mk_term(
    "br",
    [al_nth(0, Targs), al_car(Tr), al_car(Fr)],
    xa_air_term_src(Term),
    xa_air_term_attrs(Term)
), true);
                    false -> [Term]
                end;
                false -> case (not ((Top =:= "jump") andalso
                    (is_list(Targs) andalso Targs =/= []) andalso
                    al_null(al_cdr(Targs)) andalso
                    (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref'))) of
                    true -> [Term];
                    false -> Bref = al_car(Targs),
                    Bname = xa_air_v_op_arg1(Bref),
                    Bargs = xa_air_v_op_arg2(Bref),
                    Cbr = case ((is_list(Bargs) andalso Bargs =/= []) andalso al_null(al_cdr(Bargs))) of
                        true -> maps:get(Bname, CbrM, nil);
                        false -> nil
                    end,
                    case (Cbr =:= nil orelse Cbr =:= []) of
                        true -> [Term];
                        false ->
                            ArgOp = al_car(Bargs),
                            Ckind = al_nth(0, Cbr),
                            TRef0 = al_nth(1, Cbr),
                            FRef0 = al_nth(2, Cbr),
                            TRef = case (al_len(PtM) =:= 0) of
                                true -> TRef0;
                                false -> xa_air_opt_l_resolve_blkref(TRef0, PtM, #{}, 0)
                            end,
                            FRef = case (al_len(PtM) =:= 0) of
                                true -> FRef0;
                                false -> xa_air_opt_l_resolve_blkref(FRef0, PtM, #{}, 0)
                            end,
                            case (not (xa_air_v_op_tag(ArgOp) =:= var)) of
                                true -> [Term];
                                false -> case (Ckind =:= 'b1-direct') of
                                    true -> al_cons(xa_air_mk_term("br", [ArgOp, TRef, FRef], xa_air_term_src(Term), xa_air_term_attrs(Term)), true);
                                    false -> Si = xa_air_opt_l_scan_pred_selects(Insts, 0, al_len(Insts), #{}, #{}, ArgOp),
                                    WantNonNilForT = (Ckind =:= 'val-not-nil'),
                                    case (Si =:= nil orelse Si =:= []) of
                                        true -> [Term];
                                        false -> case ((Si =:= 'nil-val') orelse (Si =:= 'non-nil-val')) of
                                            true -> Target = case ((Si =:= 'non-nil-val') =:= WantNonNilForT) of
                                                true -> TRef;
                                                false -> FRef
                                            end,
                                            al_cons(xa_air_mk_term("jump", [Target], xa_air_term_src(Term), xa_air_term_attrs(Term)), true);
                                            false -> FlagOp = al_nth(0, Si),
                                            FlagToT = (al_nth(1, Si) =:= WantNonNilForT),
                                            al_cons(xa_air_mk_term(
    "br",
    [
        FlagOp,
        case al_truthy(FlagToT) of
            true -> TRef;
            false -> FRef
        end,
        case al_truthy(FlagToT) of
            true -> FRef;
            false -> TRef
        end
    ],
    xa_air_term_src(Term),
    xa_air_term_attrs(Term)
), true)
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
xa_air_opt_l_thread_term(Term, Insts, PtM, CbrM) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> [nil];
        false ->
            Cr = xa_air_opt_l_thread_cbr_term(Term, Insts, PtM, CbrM),
            T1 = al_car(Cr),
            Cchg = al_cdr(Cr),
            case (not (Cchg =:= nil orelse Cchg =:= [])) of
                true -> Cr;
                false ->
                    Opstr = al_str(xa_air_term_op(T1)),
                    case ((al_len(PtM) > 0) andalso
                        ((Opstr =:= "jump") orelse (Opstr =:= "br") orelse (Opstr =:= "switch"))) of
                        true ->
                            R = xa_air_opt_l_thread_ops(xa_air_term_args(T1), PtM, nil, nil),
                            case al_null(al_cdr(R)) of
                                true -> [T1];
                                false -> al_cons(xa_air_mk_term(xa_air_term_op(T1), al_car(R), xa_air_term_src(T1), xa_air_term_attrs(T1)), true)
                            end;
                        false -> [T1]
                    end
            end
    end.

%% Threads passthrough block references embedded inside h.case instructions within a block.
xa_air_opt_l_thread_insts(Insts, I, N, PtM, Acc, Chg) ->
    case ((I >= N) orelse (al_len(PtM) =:= 0)) of
        true ->
            case ((Chg =:= nil orelse Chg =:= []) orelse (al_len(PtM) =:= 0)) of
                true -> [Insts];
                false -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), Chg)
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Ir = case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                true ->
                    R = xa_air_opt_l_thread_ops(xa_air_inst_args(Ins), PtM, nil, nil),
                    case al_null(al_cdr(R)) of
                        true -> [Ins];
                        false ->
                            al_cons(xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    Op,
    al_car(R),
    xa_air_inst_facts(Ins),
    xa_air_inst_src(Ins),
    xa_air_inst_attrs(Ins)
), true)
                    end;
                false -> [Ins]
            end,
            xa_air_opt_l_thread_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                PtM,
                al_cons(al_car(Ir), Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Ir) end
            )
    end.

%% Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
xa_air_opt_l_thread_blks_opt(Blocks, B, Nb, PtM, CbrM, ScanInstsP, Acc, Chg) ->
    case (B >= Nb) of
        true -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), Chg);
        false ->
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Ir = case al_truthy(ScanInstsP) of
                true -> xa_air_opt_l_thread_insts(Insts, 0, al_len(Insts), PtM, nil, nil);
                false -> [Insts]
            end,
            Tr = xa_air_opt_l_thread_term(
                case (is_list(Be) andalso Be =/= []) of
                    true -> al_car(Be);
                    false -> nil
                end,
                Insts,
                PtM,
                CbrM
            ),
            Bchg = case al_cdr(Ir) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Tr) end,
            Nblk = case (Bchg =:= nil orelse Bchg =:= []) of
                true -> Blk;
                false ->
                    xa_air_mk_blk(
                        case (is_list(Ba) andalso Ba =/= []) of
                            true -> al_car(Ba);
                            false -> nil
                        end,
                        case (is_list(Bb) andalso Bb =/= []) of
                            true -> al_car(Bb);
                            false -> nil
                        end,
                        case (is_list(Bc) andalso Bc =/= []) of
                            true -> al_car(Bc);
                            false -> nil
                        end,
                        al_car(Ir),
                        al_car(Tr),
                        case (is_list(Bf) andalso Bf =/= []) of
                            true -> al_car(Bf);
                            false -> nil
                        end
                    )
            end,
            xa_air_opt_l_thread_blks_opt(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                PtM,
                CbrM,
                ScanInstsP,
                al_cons(Nblk, Acc),
                case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bchg end
            )
    end.

%% Applies instruction and terminator jump threading across every block in a function.
xa_air_opt_l_thread_blks(Blocks, B, Nb, PtM, CbrM, Acc, Chg) ->
    xa_air_opt_l_thread_blks_opt(Blocks, B, Nb, PtM, CbrM, true, Acc, Chg).

%% Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
xa_air_opt_l_jump_thread_core_opt(Blocks, ScanInstsP) ->
    Nb = al_len(Blocks),
    Maps = xa_air_opt_l_pt_cbr_maps(Blocks, Nb),
    PtM = al_car(Maps),
    CbrM = al_cdr(Maps),
    case ((al_len(PtM) =:= 0) andalso (al_len(CbrM) =:= 0)) of
        true -> [Blocks];
        false -> xa_air_opt_l_thread_blks_opt(Blocks, 0, Nb, PtM, CbrM, ScanInstsP, nil, nil)
    end.

%% Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
xa_air_opt_l_jump_thread_core(Blocks) ->
    xa_air_opt_l_jump_thread_core_opt(Blocks, true).

%% Standalone AIR-L jump-threading pass on a function.
xa_air_opt_l_jump_thread(Fn) ->
    Tr = xa_air_opt_l_jump_thread_core(xa_air_fn_blocks(Fn)),
    case al_null(al_cdr(Tr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Tr))
    end.

%% Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
xa_air_opt_l_cfg_dce(Fn) ->
    Blocks0 = xa_air_fn_blocks(Fn),
    Blkidx0 = xa_air_fn_blkidx(Fn),
    Tr = xa_air_opt_l_jump_thread_core(Blocks0),
    Pr = xa_air_opt_prune_unreachable_core(al_car(Tr), Blkidx0),
    Dr = xa_air_opt_dce_core(al_nth(0, Pr), al_nth(1, Pr)),
    case (al_truthy(al_cdr(Tr)) orelse al_truthy(al_nth(2, Pr)) orelse al_truthy(al_cdr(Dr))) of
        true -> xa_air_opt_rebuild_fn(Fn, al_car(Dr));
        false -> Fn
    end.

%% Fast-path predicate for common pure/read-only AIR-H and AIR-L ops that never act as GVN memory/GC barriers
%% when carrying no attribute overrides, dispatching by 1st and 3rd character to avoid xa-air-op-info scans.
xa_air_opt_gvn_nonbarrier_fast_p(Op) ->
    case (al_len(Op) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Op, 0),
            C2 = al_at(Op, 2),
            case (C0 =:= 104) of
                true -> case (C2 =:= 99) of
                    true -> ((Op =:= "h.const") orelse (Op =:= "h.car") orelse (Op =:= "h.cdr"));
                    false -> case (C2 =:= 101) of
                        true -> (Op =:= "h.eq");
                        false -> case (C2 =:= 102) of
                            true -> ((Op =:= "h.fx.add") orelse
                                (Op =:= "h.fx.sub") orelse
                                (Op =:= "h.fx.mul") orelse
                                (Op =:= "h.fx.and") orelse
                                (Op =:= "h.fx.or") orelse
                                (Op =:= "h.fx.xor") orelse
                                (Op =:= "h.fx.shl") orelse
                                (Op =:= "h.fx.shr") orelse
                                (Op =:= "h.fx.eq") orelse
                                (Op =:= "h.fx.lt") orelse
                                (Op =:= "h.fx.gt") orelse
                                (Op =:= "h.fx.le") orelse
                                (Op =:= "h.fx.ge"));
                            false -> case (C2 =:= 105) of
                                true -> (Op =:= "h.is");
                                false -> case (C2 =:= 110) of
                                    true -> (Op =:= "h.null?");
                                    false -> case (C2 =:= 114) of
                                        true -> (Op =:= "h.refine");
                                        false -> case (C2 =:= 115) of
                                            true -> ((Op =:= "h.str.len") orelse (Op =:= "h.str.byte"));
                                            false -> case (C2 =:= 118) of
                                                true -> ((Op =:= "h.vec.len") orelse (Op =:= "h.vec.ref"));
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case (not (C0 =:= 108)) of
                    true -> nil;
                    false -> case (C2 =:= 97) of
                        true -> ((Op =:= "l.add") orelse (Op =:= "l.and") orelse (Op =:= "l.add.ovf"));
                        false -> case (C2 =:= 101) of
                            true -> (Op =:= "l.eq");
                            false -> case (C2 =:= 102) of
                                true -> ((Op =:= "l.fix.word") orelse
                                    (Op =:= "l.fadd") orelse
                                    (Op =:= "l.fsub") orelse
                                    (Op =:= "l.fmul") orelse
                                    (Op =:= "l.fdiv") orelse
                                    (Op =:= "l.fsqrt") orelse
                                    (Op =:= "l.fma") orelse
                                    (Op =:= "l.fcmp"));
                                false -> case (C2 =:= 103) of
                                    true -> ((Op =:= "l.gt") orelse (Op =:= "l.ge"));
                                    false -> case (C2 =:= 108) of
                                        true -> ((Op =:= "l.load") orelse
                                            (Op =:= "l.loadx") orelse
                                            (Op =:= "l.load.imm") orelse
                                            (Op =:= "l.lt") orelse
                                            (Op =:= "l.le"));
                                        false -> case (C2 =:= 109) of
                                            true -> ((Op =:= "l.mul") orelse (Op =:= "l.mul.ovf"));
                                            false -> case (C2 =:= 110) of
                                                true -> ((Op =:= "l.ne") orelse (Op =:= "l.neg") orelse (Op =:= "l.not"));
                                                false -> case (C2 =:= 111) of
                                                    true -> (Op =:= "l.or");
                                                    false -> case (C2 =:= 115) of
                                                        true -> ((Op =:= "l.sub") orelse
                                                            (Op =:= "l.sub.ovf") orelse
                                                            (Op =:= "l.shl") orelse
                                                            (Op =:= "l.shr") orelse
                                                            (Op =:= "l.sar") orelse
                                                            (Op =:= "l.select") orelse
                                                            (Op =:= "l.sext"));
                                                        false -> case (C2 =:= 116) of
                                                            true -> ((Op =:= "l.tag") orelse (Op =:= "l.tc.load"));
                                                            false -> case (C2 =:= 117) of
                                                                true -> ((Op =:= "l.ult") orelse (Op =:= "l.ule") orelse (Op =:= "l.ugt") orelse (Op =:= "l.uge"));
                                                                false -> case (C2 =:= 118) of
                                                                    true -> (Op =:= "l.val.bits");
                                                                    false -> case (C2 =:= 120) of
                                                                        true -> (Op =:= "l.xor");
                                                                        false -> case (C2 =:= 122) of
                                                                            true -> (Op =:= "l.zext");
                                                                            false -> nil
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Reuse is bounded by calls, allocation, mutation, synchronization and GC. In particular,
%% raw l.val.bits (and raw loads from heap memory) must not be kept live across a safepoint.
xa_air_opt_gvn_barrier_p(Op, Attrs) ->
    case ((Attrs =:= nil orelse Attrs =:= []) andalso al_truthy(xa_air_opt_gvn_nonbarrier_fast_p(Op))) of
        true -> nil;
        false ->
            Info = xa_air_op_info(Op),
            case (Info =:= nil orelse Info =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not ((al_nth(4, Info) band 158) =:= 0)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (not ((al_nth(5, Info) band 193) =:= 0)) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (Op =:= "l.gc.check") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Op =:= "h.case") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    xa_air_opt_gvn_special_attrs_p(Attrs)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Explicit effects, reuse, or safepoints must not be discarded or crossed by GVN.
xa_air_opt_gvn_special_attrs_p(Attrs) ->
    case (not (is_list(Attrs) andalso Attrs =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_gvn_special_key_p(al_car(Attrs))) of
            true -> true;
            false -> xa_air_opt_gvn_special_attrs_p(al_cdr(Attrs))
        end
    end.

%% Tests one attribute entry (an atom, or a list headed by its key) against eff/effects/safepoint/reuse.
xa_air_opt_gvn_special_key_p(It) ->
    K = al_str(case (is_list(It) andalso It =/= []) of
    true -> al_car(It);
    false -> It
end),
    ((K =:= "eff") orelse (K =:= "effects") orelse (K =:= "safepoint") orelse (K =:= "reuse")).

%% Tests whether an attribute or fact list has an entry keyed `key` (an atom, or a list headed by it), matching
%% xa-air-v-has-tag-p without printing list entries.
xa_air_opt_tags_has_p(Items, Key) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> nil;
        false -> case (al_str(case al_pairp(al_car(Items)) of
            true -> al_car(al_car(Items));
            false -> al_car(Items)
        end) =:= Key) of
            true -> true;
            false -> xa_air_opt_tags_has_p(al_cdr(Items), Key)
        end
    end.

%% True for AIR-H numeric comparison opcodes that are total, NaN-free, and trap-free when both operands carry fix facts.
xa_air_opt_h_fix2_cmp_p(Op) ->
    case ((al_len(Op) < 4) orelse (not (al_at(Op, 0) =:= 104))) of
        true -> nil;
        false ->
            C2 = al_at(Op, 2),
            case (C2 =:= 108) of
                true -> ((Op =:= "h.lt") orelse (Op =:= "h.le"));
                false -> case (C2 =:= 103) of
                    true -> ((Op =:= "h.gt") orelse (Op =:= "h.ge"));
                    false -> case (C2 =:= 110) of
                        true -> (Op =:= "h.num.eq");
                        false -> case (C2 =:= 102) of
                            true -> ((Op =:= "h.fx.lt") orelse
                                (Op =:= "h.fx.le") orelse
                                (Op =:= "h.fx.gt") orelse
                                (Op =:= "h.fx.ge") orelse
                                (Op =:= "h.fx.eq"));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Scans `attrs` once to confirm both `(k0 "fix")` and `(k1 "fix")` are present (`bits`: 1=k0, 2=k1).
xa_air_opt_h_both_fix_attrs_loop(Attrs, Bits) ->
    case (Bits =:= 3) of
        true -> true;
        false -> case (not (is_list(Attrs) andalso Attrs =/= [])) of
            true -> nil;
            false -> It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso al_pairp(al_cdr(It)) andalso (al_nth(1, It) =:= "fix")) of
                true ->
                    K = case is_list(al_car(It)) of
                        true -> al_car(It);
                        false -> al_str(al_car(It))
                    end,
                    case (K =:= "k0") of
                        true -> xa_air_opt_h_both_fix_attrs_loop(al_cdr(Attrs), (Bits bor 1));
                        false -> case (K =:= "k1") of
                            true -> xa_air_opt_h_both_fix_attrs_loop(al_cdr(Attrs), (Bits bor 2));
                            false -> xa_air_opt_h_both_fix_attrs_loop(al_cdr(Attrs), Bits)
                        end
                    end;
                false -> xa_air_opt_h_both_fix_attrs_loop(al_cdr(Attrs), Bits)
            end
        end
    end.

%% True when `attrs` carries both `(k0 "fix")` and `(k1 "fix")` from AIR-H fact narrowing.
xa_air_opt_h_both_fix_attrs_p(Attrs) ->
    case (is_list(Attrs) andalso Attrs =/= []) of
        true ->
            xa_air_opt_h_both_fix_attrs_loop(Attrs, 0);
        false -> nil
    end.

%% Returns the logical complement predicate key for proven-fixnum AIR-H comparisons (`lt <-> ge`, `le <-> gt`), else nil.
xa_air_opt_gvn_neg_key(Key) ->
    case ((not is_list(Key)) orelse
        (al_len(Key) < 11) orelse
        (not (al_at(Key, 0) =:= 104)) orelse
        (not (al_at(Key, 2) =:= 102))) of
        true -> nil;
        false ->
            P = al_sub(Key, 0, 11),
            case (P =:= "h.fxcmp.lt:") of
                true -> ("h.fxcmp.ge:" ++ al_sub(Key, 11, al_len(Key)));
                false -> case (P =:= "h.fxcmp.ge:") of
                    true -> ("h.fxcmp.lt:" ++ al_sub(Key, 11, al_len(Key)));
                    false -> case (P =:= "h.fxcmp.le:") of
                        true -> ("h.fxcmp.gt:" ++ al_sub(Key, 11, al_len(Key)));
                        false -> case (P =:= "h.fxcmp.gt:") of
                            true -> ("h.fxcmp.le:" ++ al_sub(Key, 11, al_len(Key)));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Selects only single-result expressions whose reuse never creates an effect or hoists a trap,
%% dispatching by prefix character to avoid scanning all op names on every instruction.
xa_air_opt_gvn_op_p(Op, Hi) ->
    case (al_len(Op) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Op, 0),
            C2 = al_at(Op, 2),
            case al_truthy(Hi) of
                true ->
                    case (C0 =:= 104) of
                        true ->
                            case (C2 =:= 99) of
                                true -> ((Op =:= "h.car") orelse (Op =:= "h.cdr"));
                                false -> case (C2 =:= 102) of
                                    true -> ((Op =:= "h.fx.lt") orelse
                                        (Op =:= "h.fx.le") orelse
                                        (Op =:= "h.fx.gt") orelse
                                        (Op =:= "h.fx.ge") orelse
                                        (Op =:= "h.fx.eq"));
                                    false -> case (C2 =:= 103) of
                                        true -> ((Op =:= "h.gt") orelse (Op =:= "h.ge"));
                                        false -> case (C2 =:= 105) of
                                            true -> (Op =:= "h.is");
                                            false -> case (C2 =:= 108) of
                                                true -> ((Op =:= "h.lt") orelse (Op =:= "h.le"));
                                                false -> case (C2 =:= 110) of
                                                    true -> ((Op =:= "h.null?") orelse (Op =:= "h.num.eq"));
                                                    false -> case (C2 =:= 115) of
                                                        true -> ((Op =:= "h.str.len") orelse (Op =:= "h.str.byte"));
                                                        false -> case (C2 =:= 118) of
                                                            true -> (Op =:= "h.vec.len");
                                                            false -> nil
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                        false -> nil
                    end;
                false ->
                    case (C0 =:= 108) of
                        true ->
                            case (C2 =:= 97) of
                                true -> (Op =:= "l.and");
                                false -> case (C2 =:= 101) of
                                    true -> (Op =:= "l.eq");
                                    false -> case (C2 =:= 102) of
                                        true -> (Op =:= "l.fix.word");
                                        false -> case (C2 =:= 108) of
                                            true -> ((Op =:= "l.load.imm") orelse (Op =:= "l.load"));
                                            false -> case (C2 =:= 110) of
                                                true -> (Op =:= "l.ne");
                                                false -> case (C2 =:= 117) of
                                                    true -> (Op =:= "l.ult");
                                                    false -> case (C2 =:= 118) of
                                                        true -> (Op =:= "l.val.bits");
                                                        false -> nil
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                        false -> nil
                    end
            end
    end.

%% Keys a proven-fixnum AIR-H comparison under canonical `h.fxcmp.<op>:` prefixes.
xa_air_opt_gvn_fxcmp_key(Op, A, B) ->
    Atag = xa_air_v_op_tag(A),
    Btag = xa_air_v_op_tag(B),
    Ck = case ((Op =:= "h.lt") orelse (Op =:= "h.fx.lt")) of
        true -> "h.fxcmp.lt";
        false -> case ((Op =:= "h.ge") orelse (Op =:= "h.fx.ge")) of
            true -> "h.fxcmp.ge";
            false -> case ((Op =:= "h.le") orelse (Op =:= "h.fx.le")) of
                true -> "h.fxcmp.le";
                false -> case ((Op =:= "h.gt") orelse (Op =:= "h.fx.gt")) of
                    true -> "h.fxcmp.gt";
                    false -> case ((Op =:= "h.num.eq") orelse (Op =:= "h.fx.eq")) of
                        true -> "h.fxcmp.eq";
                        false -> nil
                    end
                end
            end
        end
    end,
    case (Ck =:= nil orelse Ck =:= []) of
        true -> nil;
        false -> case ((Atag =:= var) andalso (Btag =:= var)) of
            true -> An = xa_air_v_op_arg1(A),
            (Ck ++ ":v" ++ al_str(al_len(An)) ++ ":" ++ An ++ xa_air_v_op_arg1(B));
            false -> case ((Atag =:= var) andalso (Btag =:= 'imm-i')) of
                true -> (Ck ++ ":vi:" ++ xa_air_v_op_arg1(A) ++ ":" ++ al_str(xa_air_v_op_arg1(B)));
                false -> case ((Atag =:= 'imm-i') andalso (Btag =:= var)) of
                    true -> (Ck ++ ":iv:" ++ al_str(xa_air_v_op_arg1(A)) ++ ":" ++ xa_air_v_op_arg1(B));
                    false -> nil
                end
            end
        end
    end.

%% Keys equality-to-immediate and unsigned bounds tests, preserving the direction of l.ult.
xa_air_opt_gvn_test_key(Op, A, B) ->
    case ((xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_tag(B) =:= 'imm-i')) of
        true -> (Op ++ ":i" ++ al_str(xa_air_v_op_arg1(B)) ++ ":" ++ xa_air_v_op_arg1(A));
        false -> case ((not (Op =:= "l.ult")) andalso
            (xa_air_v_op_tag(B) =:= var) andalso
            (xa_air_v_op_tag(A) =:= 'imm-i')) of
            true -> (Op ++ ":i" ++ al_str(xa_air_v_op_arg1(A)) ++ ":" ++ xa_air_v_op_arg1(B));
            false -> case ((xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_tag(B) =:= var)) of
                true -> An = xa_air_v_op_arg1(A),
                (Op ++ ":v" ++ al_str(al_len(An)) ++ ":" ++ An ++ xa_air_v_op_arg1(B));
                false -> nil
            end
        end
    end.

%% Keys an eligible expression; length-prefix the arbitrary part of a two-name key.
xa_air_opt_gvn_key(Op, Args, Attrs, Hi, Valtbl) ->
    A = al_car(Args),
    B = al_car(al_cdr(Args)),
    Atag = xa_air_v_op_tag(A),
    Btag = xa_air_v_op_tag(B),
    case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso (Atag =:= var)) of
        true -> (Op ++ ":" ++ xa_air_v_op_arg1(A));
        false -> case (al_truthy(Hi) andalso (Op =:= "h.is") andalso (Atag =:= 'imm-kind') andalso (Btag =:= var)) of
            true -> (Op ++ ":" ++ xa_air_v_op_arg1(A) ++ ":" ++ xa_air_v_op_arg1(B));
            false -> case (al_truthy(Hi) andalso
                (Op =:= "h.str.byte") andalso
                (Atag =:= var) andalso
                ((Btag =:= var) orelse (Btag =:= 'imm-i'))) of
                true -> An = xa_air_v_op_arg1(A),
                case (Btag =:= var) of
                    true -> ("h.str.byte:v" ++ al_str(al_len(An)) ++ ":" ++ An ++ xa_air_v_op_arg1(B));
                    false -> ("h.str.byte:i" ++ al_str(xa_air_v_op_arg1(B)) ++ ":" ++ An)
                end;
                false -> case (al_truthy(Hi) andalso
                    al_truthy(xa_air_opt_h_fix2_cmp_p(Op)) andalso
                    al_truthy(xa_air_opt_h_both_fix_attrs_p(Attrs))) of
                    true -> xa_air_opt_gvn_fxcmp_key(Op, A, B);
                    false -> case ((not al_truthy(Hi)) andalso (Op =:= "l.and") andalso (Atag =:= var) andalso (Btag =:= 'imm-i')) of
                        true -> K = xa_air_v_op_arg1(B),
                        case (K =:= 7) of
                            true -> ("l.and:7:" ++ xa_air_v_op_arg1(A));
                            false -> case (K =:= 248) of
                                true -> ("l.and:248:" ++ xa_air_v_op_arg1(A));
                                false -> nil
                            end
                        end;
                        false -> case ((not al_truthy(Hi)) andalso ((Op =:= "l.eq") orelse (Op =:= "l.ne") orelse (Op =:= "l.ult"))) of
                            true -> xa_air_opt_gvn_test_key(Op, A, B);
                            false -> case ((not al_truthy(Hi)) andalso
                                ((Op =:= "l.load.imm") orelse (Op =:= "l.load")) andalso
                                (Atag =:= 'imm-type') andalso
                                ((Btag =:= var) orelse (Btag =:= 'imm-data')) andalso
                                (xa_air_v_op_tag(al_nth(2, Args)) =:= 'imm-i') andalso
                                ((Op =:= "l.load.imm") orelse
                                    (Btag =:= 'imm-data') orelse
                                    al_truthy(xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(B), Valtbl), "val")) orelse
                                    al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(B), Valtbl), "immutable")))) of
                                true -> Ty = xa_air_v_op_arg1(A),
                                (Op ++ case (Btag =:= var) of
    true -> ":var:";
    false -> ":data:"
end ++ al_str(xa_air_v_op_arg1(al_nth(2, Args))) ++ ":" ++ case is_list(Ty) of
    true -> Ty;
    false -> format_sexp(Ty)
end ++ ":" ++ xa_air_v_op_arg1(B));
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scans for at least two potentially reusable expressions before building predecessor maps.
xa_air_opt_gvn_cands_insts(Insts, I, N, Seen, Hi) ->
    case ((I >= N) orelse (Seen >= 2)) of
        true -> Seen;
        false ->
            Op0 = xa_air_inst_op(al_at(Insts, I)),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            xa_air_opt_gvn_cands_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case al_truthy(xa_air_opt_gvn_op_p(Op, Hi)) of
                    true -> al_wrap((Seen + 1));
                    false -> Seen
                end,
                Hi
            )
    end.

%% Avoids a dataflow pass on functions too small to have a redundant expression.
xa_air_opt_gvn_cands_blks_p(Blocks, B, Nb, Seen, Hi) ->
    case (Seen >= 2) of
        true -> true;
        false -> case (B >= Nb) of
            true -> nil;
            false -> Insts = xa_air_blk_insts(al_at(Blocks, B)),
            Nseen = xa_air_opt_gvn_cands_insts(Insts, 0, al_len(Insts), Seen, Hi),
            xa_air_opt_gvn_cands_blks_p(Blocks, al_wrap((B + 1)), Nb, Nseen, Hi)
        end
    end.

%% Source blocks are visited once, with all of a source's edges processed together. A duplicate can only be
%% the head of the predecessor list. Do not scan the accumulated fan-in of shared traps and switch targets.
% local
% -spec xa_air_opt_gvn_pred_add(any(), integer(), any()) -> any().
xa_air_opt_gvn_pred_add(S, B, M) ->
    Prev = maps:get(S, M, nil),
    case (Prev =:= handler) of
        true -> M;
        false -> case ((is_list(Prev) andalso Prev =/= []) andalso (al_car(Prev) =:= B)) of
            true -> M;
            false -> al_put(M, S, al_cons(B, Prev))
        end
    end.

%% Records a source block's blk-ref and sw-arm targets during the single RPO visit to that source.
% local
% -spec xa_air_opt_l_spred_args(any(), integer(), any(), any()) -> any().
xa_air_opt_l_spred_args(Args, B, Blkidx, SpredM) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> SpredM;
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            S = case (Tag =:= 'blk-ref') of
                true -> maps:get(al_nth(1, A), Blkidx, nil);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, A),
                    case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                        true -> maps:get(al_nth(1, Bref), Blkidx, nil);
                        false -> nil
                    end;
                    false -> nil
                end
            end,
            xa_air_opt_l_spred_args(
                al_cdr(Args),
                B,
                Blkidx,
                case (S =:= nil orelse S =:= []) of
                    true -> SpredM;
                    false -> xa_air_opt_gvn_pred_add(S, B, SpredM)
                end
            )
    end.

%% Marks body-level transfers because they do not execute the source block's normal exit.
xa_air_opt_gvn_abnormal_args(Args, Blkidx, Preds) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Preds;
        false ->
            A = al_car(Args),
            Ref = case (xa_air_v_op_tag(A) =:= 'sw-arm') of
                true -> al_nth(2, A);
                false -> A
            end,
            S = case (xa_air_v_op_tag(Ref) =:= 'blk-ref') of
                true -> maps:get(al_nth(1, Ref), Blkidx, nil);
                false -> nil
            end,
            xa_air_opt_gvn_abnormal_args(
                al_cdr(Args),
                Blkidx,
                case (S =:= nil orelse S =:= []) of
                    true -> Preds;
                    false -> al_put(Preds, S, handler)
                end
            )
    end.

%% Marks handler targets so they cannot inherit a source block's normal-exit state.
%% h.case is a body-level dispatch outside the optimizer's normal RPO model; skip GVN for that function.
xa_air_opt_gvn_body_preds(Insts, I, N, Blkidx, Preds) ->
    case (I >= N) of
        true -> Preds;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                true -> nil;
                false -> case ((Op =:= "h.catch.enter") orelse (Op =:= 'h.catch.enter')) of
                    true -> xa_air_opt_gvn_body_preds(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Blkidx,
                        xa_air_opt_gvn_abnormal_args(xa_air_inst_args(Ins), Blkidx, Preds)
                    );
                    false -> xa_air_opt_gvn_body_preds(Insts, al_wrap((I + 1)), N, Blkidx, Preds)
                end
            end
    end.

%% Builds predecessor lists from reachable blocks, rejecting unmodelled transfers in the same scan.
xa_air_opt_gvn_preds(Rpo, Blocks, Blkidx, Preds) ->
    case ((Preds =:= nil orelse Preds =:= []) orelse (Rpo =:= nil orelse Rpo =:= [])) of
        true -> Preds;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            P1 = case (Term =:= nil orelse Term =:= []) of
                true -> Preds;
                false -> xa_air_opt_l_spred_args(xa_air_term_args(Term), B, Blkidx, Preds)
            end,
            Insts = xa_air_blk_insts(Blk),
            xa_air_opt_gvn_preds(
                al_cdr(Rpo),
                Blocks,
                Blkidx,
                xa_air_opt_gvn_body_preds(Insts, 0, al_len(Insts), Blkidx, P1)
            )
    end.

%% Records a value and its guaranteed facts so reuse cannot discard a stronger SSA fact.
xa_air_opt_gvn_def(Dst, Facts) ->
    [xa_air_v_dst_name(Dst), xa_air_v_dst_type(Dst), Facts].

%% Copies an unchanged prefix into a reverse accumulator once GVN first edits a block.
xa_air_opt_gvn_prefix(Insts, I, End, Acc) ->
    case (I >= End) of
        true -> Acc;
        false -> xa_air_opt_gvn_prefix(Insts, al_wrap((I + 1)), End, al_cons(al_at(Insts, I), Acc))
    end.

%% Reuses an available definition or materializes a predicate whose outcome is known on this path.
% local
% -spec xa_air_opt_gvn_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_gvn_insts(Insts, I, N, Av, Subst, Tests, Acc, Chg, Hi, Valtbl) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Av,
                Subst,
                Tests,
                Chg
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, Subst)
            end,
            Ia = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_cdr(Ins);
                false -> nil
            end,
            Dsts0 = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_car(Ia);
                false -> nil
            end,
            Ib = case (is_list(Ia) andalso Ia =/= []) of
                true -> al_cdr(Ia);
                false -> nil
            end,
            Op0 = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_car(Ib);
                false -> nil
            end,
            Ic = case (is_list(Ib) andalso Ib =/= []) of
                true -> al_cdr(Ib);
                false -> nil
            end,
            Iargs = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_car(Ic);
                false -> nil
            end,
            Id = case (is_list(Ic) andalso Ic =/= []) of
                true -> al_cdr(Ic);
                false -> nil
            end,
            Ie = case (is_list(Id) andalso Id =/= []) of
                true -> al_cdr(Id);
                false -> nil
            end,
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Eligible = xa_air_opt_gvn_op_p(Op, Hi),
            Dsts = case al_truthy(Eligible) of
                true -> Dsts0;
                false -> nil
            end,
            One = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
            Facts = case (al_truthy(One) andalso (is_list(Id) andalso Id =/= [])) of
                true -> al_car(Id);
                false -> nil
            end,
            AvM = al_at(Av, 0),
            AvNonempty = (al_len(AvM) > 0),
            Attrs = case (al_truthy(One) orelse al_truthy(AvNonempty)) of
                true ->
                    Ig = case (is_list(Ie) andalso Ie =/= []) of
                        true -> al_cdr(Ie);
                        false -> nil
                    end,
                    case (is_list(Ig) andalso Ig =/= []) of
                        true -> al_car(Ig);
                        false -> nil
                    end;
                false -> nil
            end,
            Key = case (al_truthy(One) andalso
                ((Facts =:= nil orelse Facts =:= []) orelse
                    (not (al_truthy(xa_air_opt_tags_has_p(Facts, "unique")) orelse
                        al_truthy(xa_air_opt_tags_has_p(Facts, "young"))))) andalso
                (not al_truthy(xa_air_opt_gvn_special_attrs_p(Attrs)))) of
                true -> xa_air_opt_gvn_key(Op, Iargs, Attrs, Hi, Valtbl);
                false -> nil
            end,
            SubChg = case Chg of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Orig =:= Ins))
            end,
            case (Key =:= nil orelse Key =:= []) of
                true ->
                    Next = case (al_truthy(AvNonempty) andalso al_truthy(xa_air_opt_gvn_barrier_p(Op, Attrs))) of
                        true -> xa_air_opt_pmap_empty();
                        false -> Av
                    end,
                    Nacc = case al_truthy(Chg) of
                        true -> al_cons(Ins, Acc);
                        false -> case al_truthy(SubChg) of
                            true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                            false -> nil
                        end
                    end,
                    xa_air_opt_gvn_insts(Insts, al_wrap((I + 1)), N, Next, Subst, Tests, Nacc, SubChg, Hi, Valtbl);
                false ->
                    Dst = al_car(Dsts),
                    Name = xa_air_v_dst_name(Dst),
                    Hit = case al_truthy(AvNonempty) of
                        true -> maps:get(Key, AvM, nil);
                        false -> nil
                    end,
                    Pred = case al_truthy(Hi) of
                        true ->
                            case (Op =:= "h.is") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case (Op =:= "h.null?") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            xa_air_opt_h_fix2_cmp_p(Op)
                                    end
                            end;
                        false -> ((Op =:= "l.eq") orelse (Op =:= "l.ne") orelse (Op =:= "l.ult"))
                    end,
                    Known = case (al_truthy(Pred) andalso al_truthy(AvNonempty)) of
                        true -> al_nth(3, maps:get(("?" ++ Key), AvM, nil));
                        false -> nil
                    end,
                    case (not (Known =:= nil orelse Known =:= [])) of
                        true -> Src = case (is_list(Ie) andalso Ie =/= []) of
                            true -> al_car(Ie);
                            false -> nil
                        end,
                        Truth = (Known =:= true),
                        Prefix = case al_truthy(Chg) of
                            true -> Acc;
                            false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                        end,
                        xa_air_opt_gvn_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Av,
                            Subst,
                            al_put(Tests, Name, Known),
                            al_cons(case al_truthy(Hi) of
                                true -> xa_air_opt_h_b1_fold_inst(Dsts, Src, Attrs, Truth);
                                false -> xa_air_opt_l_b1_fold_inst(Dsts, Src, Attrs, Truth)
                            end, Prefix),
                            true,
                            Hi,
                            Valtbl
                        );
                        false -> case ((is_list(Hit) andalso Hit =/= []) andalso
                            al_truthy(xa_air_type_eq_p(xa_air_v_dst_type(Dst), al_nth(1, Hit))) andalso
                            ((Facts =:= nil orelse Facts =:= []) orelse (Facts =:= al_nth(2, Hit)))) of
                            true -> xa_air_opt_gvn_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Av,
                                al_put(Subst, Name, [var, al_car(Hit)]),
                                Tests,
                                case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                true,
                                Hi,
                                Valtbl
                            );
                            false -> Nacc_1 = case al_truthy(Chg) of
                                true -> al_cons(Ins, Acc);
                                false -> case al_truthy(SubChg) of
                                    true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                                    false -> nil
                                end
                            end,
                            xa_air_opt_gvn_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                case (Hit =:= nil orelse Hit =:= []) of
                                    true -> xa_air_opt_pmap_add(Av, Key, xa_air_opt_gvn_def(Dst, Facts));
                                    false -> Av
                                end,
                                Subst,
                                case al_truthy(Pred) of
                                    true -> al_put(Tests, Name, Key);
                                    false -> Tests
                                end,
                                Nacc_1,
                                SubChg,
                                Hi,
                                Valtbl
                            )
                        end
                    end
            end
    end.

%% Applies branch outcome (and logical complement for proven-fixnum AIR-H comparisons) on just the corresponding edge.
xa_air_opt_gvn_in_edge(State, Bname) ->
    Av = al_car(State),
    Br = al_cdr(State),
    case (Br =:= nil orelse Br =:= []) of
        true -> Av;
        false ->
            Key = al_nth(0, Br),
            Truth = case (Bname =:= al_nth(1, Br)) of
                true -> true;
                false -> case (Bname =:= al_nth(2, Br)) of
                    true -> false;
                    false -> nil
                end
            end,
            case (Truth =:= nil orelse Truth =:= []) of
                true -> Av;
                false ->
                    Def = maps:get(Key, al_at(Av, 0), nil),
                    Av1 = xa_air_opt_pmap_put(Av, ("?" ++ Key), [al_car(Def), al_nth(1, Def), al_nth(2, Def), Truth]),
                    Nkey = xa_air_opt_gvn_neg_key(Key),
                    case (Nkey =:= nil orelse Nkey =:= []) of
                        true -> Av1;
                        false ->
                            Ndef = maps:get(Nkey, al_at(Av, 0), nil),
                            Origin = case (Ndef =:= nil orelse Ndef =:= []) of
                                true -> Def;
                                false -> Ndef
                            end,
                            xa_air_opt_pmap_put(
                                Av1,
                                ("?" ++ Nkey),
                                [
                                    al_car(Origin),
                                    al_nth(1, Origin),
                                    al_nth(2, Origin),
                                    case (Truth =:= true) of
                                        true -> false;
                                        false -> true
                                    end
                                ]
                            )
                    end
            end
    end.

%% Intersects available definitions at a CFG join. An unvisited predecessor (including a backedge)
%% supplies no facts. Equality of the defining SSA name ensures every retained value dominates.
xa_air_opt_gvn_in_rest(Preds, ExitM, Bname, Av) ->
    case ((Preds =:= nil orelse Preds =:= []) orelse (al_len(al_at(Av, 0)) =:= 0)) of
        true -> Av;
        false ->
            State = maps:get(al_car(Preds), ExitM, nil),
            case (State =:= nil orelse State =:= []) of
                true -> xa_air_opt_pmap_empty();
                false ->
                    xa_air_opt_gvn_in_rest(
                        al_cdr(Preds),
                        ExitM,
                        Bname,
                        xa_air_opt_pmap_inter(Av, xa_air_opt_gvn_in_edge(State, Bname))
                    )
            end
    end.

%% Starts handler or loop-entry paths without facts not proven on each incoming edge.
xa_air_opt_gvn_in(Preds, ExitM, Bname) ->
    case (not (is_list(Preds) andalso Preds =/= [])) of
        true -> xa_air_opt_pmap_empty();
        false ->
            State = maps:get(al_car(Preds), ExitM, nil),
            case (State =:= nil orelse State =:= []) of
                true -> xa_air_opt_pmap_empty();
                false ->
                    Av0 = xa_air_opt_gvn_in_edge(State, Bname),
                    case al_null(al_cdr(Preds)) of
                        true -> Av0;
                        false -> xa_air_opt_gvn_in_rest(al_cdr(Preds), ExitM, Bname, Av0)
                    end
            end
    end.

%% Describes a branch only if its defining test is still available after walking the block.
xa_air_opt_gvn_branch(Term, Av, Tests) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (al_len(al_at(Av, 0)) > 0)) of
        true ->
            Args = xa_air_term_args(Term),
            C = al_car(Args),
            Name = case (xa_air_v_op_tag(C) =:= var) of
                true -> xa_air_v_op_arg1(C);
                false -> nil
            end,
            Key = case (Name =:= nil orelse Name =:= []) of
                true -> nil;
                false -> maps:get(Name, Tests, nil)
            end,
            Tn = xa_air_v_op_arg1(al_nth(1, Args)),
            Fn = xa_air_v_op_arg1(al_nth(2, Args)),
            case (is_list(Key) andalso
                (not (Tn =:= Fn)) andalso
                (al_car(maps:get(Key, al_at(Av, 0), nil)) =:= Name)) of
                true -> [Key, Tn, Fn];
                false -> nil
            end;
        false -> nil
    end.

%% Folds a branch using its known predicate or collapses two identical edges.
xa_air_opt_gvn_term(Term, Av, Tests) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
        true ->
            Args = xa_air_term_args(Term),
            C = al_car(Args),
            Name = case (xa_air_v_op_tag(C) =:= var) of
                true -> xa_air_v_op_arg1(C);
                false -> nil
            end,
            Key = case (Name =:= nil orelse Name =:= []) of
                true -> nil;
                false -> maps:get(Name, Tests, nil)
            end,
            AvM = al_at(Av, 0),
            Edge = case (is_list(Key) andalso (al_len(AvM) > 0)) of
                true -> maps:get(("?" ++ Key), AvM, nil);
                false -> nil
            end,
            Truth = case is_list(Key) of
                true ->
                    case (Name =:= al_car(Edge)) of
                        true -> al_nth(3, Edge);
                        false -> nil
                    end;
                false -> Key
            end,
            A = al_nth(1, Args),
            B = al_nth(2, Args),
            case ((Truth =:= true) orelse (A =:= B)) of
                true -> xa_air_mk_term("jump", [A], xa_air_term_src(Term), xa_air_term_attrs(Term));
                false -> case (Truth =:= false) of
                    true -> xa_air_mk_term("jump", [B], xa_air_term_src(Term), xa_air_term_attrs(Term));
                    false -> Term
                end
            end;
        false -> Term
    end.

%% True when a terminator names no successor block (`ret`, `trap`, tail calls): its block's exit state is never read.
xa_air_opt_gvn_no_succ_p(Term) ->
    case (Term =:= nil orelse Term =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_opt_gvn_no_blkref_p(xa_air_term_args(Term))
    end.

%% True when no operand is a `blk-ref` or `sw-arm` CFG edge.
xa_air_opt_gvn_no_blkref_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Args)) andalso
            ((al_car(al_car(Args)) =:= 'blk-ref') orelse (al_car(al_car(Args)) =:= 'sw-arm'))) of
            true -> nil;
            false -> xa_air_opt_gvn_no_blkref_p(al_cdr(Args))
        end
    end.

%% Visits reachable blocks in RPO, keeping separate availability, copy, and predicate tables. An instruction-free
%% terminal (a shared trap or bare `ret`) cannot introduce a normal or exceptional successor. Rewrite any operands but
%% skip its potentially quadratic predecessor intersection, instruction walk, and unused exit-state insertion.
% local
% -spec xa_air_opt_gvn_rpo_opt(any(), list(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_gvn_rpo_opt(Rpo, Blocks, PredM, ExitM, Subst, Tests, Edits, CfgChg, Hi, Valtbl, HasHnd) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Subst, Edits, CfgChg, ExitM, Tests];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bname = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_car(Bb);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bparams = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_car(Bc);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Insts = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_car(Bd);
                false -> nil
            end,
            Ni = al_len(Insts),
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term0 = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            Bf = case (is_list(Be) andalso Be =/= []) of
                true -> al_cdr(Be);
                false -> nil
            end,
            Battrs = case (is_list(Bf) andalso Bf =/= []) of
                true -> al_car(Bf);
                false -> nil
            end,
            case ((Ni =:= 0) andalso al_truthy(xa_air_opt_gvn_no_succ_p(Term0))) of
                true ->
                    Nt = case (al_len(Subst) =:= 0) of
                        true -> Term0;
                        false -> xa_air_opt_subst_term(Term0, Subst)
                    end,
                    Ne = case (Nt =:= Term0) of
                        true -> Edits;
                        false -> al_put(Edits, B, xa_air_mk_blk(B, Bname, Bparams, Insts, Nt, Battrs))
                    end,
                    xa_air_opt_gvn_rpo_opt(
                        al_cdr(Rpo),
                        Blocks,
                        PredM,
                        ExitM,
                        Subst,
                        Tests,
                        Ne,
                        CfgChg,
                        Hi,
                        Valtbl,
                        HasHnd
                    );
                false ->
                    Preds = case ((B =:= 0) orelse
                        (al_truthy(HasHnd) andalso al_truthy(xa_air_opt_tags_has_p(Battrs, "handler")))) of
                        true -> nil;
                        false -> maps:get(B, PredM, nil)
                    end,
                    In = xa_air_opt_gvn_in(Preds, ExitM, Bname),
                    Ir = xa_air_opt_gvn_insts(Insts, 0, Ni, In, Subst, Tests, nil, nil, Hi, Valtbl),
                    Av = al_nth(1, Ir),
                    Nsubst = al_nth(2, Ir),
                    Ntests = al_nth(3, Ir),
                    Term = case (al_len(Nsubst) =:= 0) of
                        true -> Term0;
                        false -> xa_air_opt_subst_term(Term0, Nsubst)
                    end,
                    Nterm = xa_air_opt_gvn_term(Term, Av, Ntests),
                    Nedits = case (al_truthy(al_car(al_cdr(al_cdr(al_cdr(al_cdr(Ir)))))) orelse (not (Nterm =:= Term0))) of
                        true -> al_put(Edits, B, xa_air_mk_blk(B, Bname, Bparams, al_nth(0, Ir), Nterm, Battrs));
                        false -> Edits
                    end,
                    Br = xa_air_opt_gvn_branch(Nterm, Av, Ntests),
                    xa_air_opt_gvn_rpo_opt(
                        al_cdr(Rpo),
                        Blocks,
                        PredM,
                        al_put(ExitM, B, al_cons(Av, Br)),
                        Nsubst,
                        Ntests,
                        Nedits,
                        case CfgChg of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not (Nterm =:= Term))
                        end,
                        Hi,
                        Valtbl,
                        HasHnd
                    )
            end
    end.

%% Compatibility wrapper running GVN RPO walk with handler checks enabled.
xa_air_opt_gvn_rpo(Rpo, Blocks, PredM, ExitM, Subst, Tests, Edits, CfgChg, Hi, Valtbl) ->
    xa_air_opt_gvn_rpo_opt(Rpo, Blocks, PredM, ExitM, Subst, Tests, Edits, CfgChg, Hi, Valtbl, true).

%% Builds predecessor lists from reachable blocks, skipping instruction scans when no handler/h.case is possible.
xa_air_opt_gvn_preds_opt(Rpo, Blocks, Blkidx, Preds, ScanInstsP) ->
    case ((Preds =:= nil orelse Preds =:= []) orelse (Rpo =:= nil orelse Rpo =:= [])) of
        true -> Preds;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Ba = case (is_list(Blk) andalso Blk =/= []) of
                true -> al_cdr(Blk);
                false -> nil
            end,
            Bb = case (is_list(Ba) andalso Ba =/= []) of
                true -> al_cdr(Ba);
                false -> nil
            end,
            Bc = case (is_list(Bb) andalso Bb =/= []) of
                true -> al_cdr(Bb);
                false -> nil
            end,
            Bd = case (is_list(Bc) andalso Bc =/= []) of
                true -> al_cdr(Bc);
                false -> nil
            end,
            Be = case (is_list(Bd) andalso Bd =/= []) of
                true -> al_cdr(Bd);
                false -> nil
            end,
            Term = case (is_list(Be) andalso Be =/= []) of
                true -> al_car(Be);
                false -> nil
            end,
            P1 = case (Term =:= nil orelse Term =:= []) of
                true -> Preds;
                false -> xa_air_opt_l_spred_args(xa_air_term_args(Term), B, Blkidx, Preds)
            end,
            P2 = case al_truthy(ScanInstsP) of
                true ->
                    Insts = case (is_list(Bd) andalso Bd =/= []) of
                        true -> al_car(Bd);
                        false -> nil
                    end,
                    xa_air_opt_gvn_body_preds(Insts, 0, al_len(Insts), Blkidx, P1);
                false -> P1
            end,
            xa_air_opt_gvn_preds_opt(al_cdr(Rpo), Blocks, Blkidx, P2, ScanInstsP)
    end.

%% Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p; returns (blocks changed
%% cfg-changed rpo-pair aux), preserving any RPO rebuilt here when edges did not change. aux is the
%% (exit-m tests pred-m rpo-pair cfg-changed) dataflow state for the jump threader whenever the RPO walk ran, else nil.
xa_air_opt_gvn_opt_aux(Blocks, Blkidx, RrOpt, Hi, Valtbl, HasHnd, ScanBodyP) ->
    Nb = al_len(Blocks),
    case (not al_truthy(xa_air_opt_gvn_cands_blks_p(Blocks, 0, Nb, 0, Hi))) of
        true -> [Blocks, nil, nil, RrOpt, nil];
        false ->
            RrIn = case (RrOpt =:= nil orelse RrOpt =:= []) of
                true -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd);
                false -> RrOpt
            end,
            Rpo = al_car(RrIn),
            PredM = xa_air_opt_gvn_preds_opt(
                Rpo,
                Blocks,
                Blkidx,
                #{},
                case Hi of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case HasHnd of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> ScanBodyP end
                end
            ),
            case (PredM =:= nil orelse PredM =:= []) of
                true -> [Blocks, nil, nil, RrIn, nil];
                false ->
                    Rr = xa_air_opt_gvn_rpo_opt(Rpo, Blocks, PredM, #{}, #{}, #{}, #{}, nil, Hi, Valtbl, HasHnd),
                    Subst = al_nth(0, Rr),
                    Edits = al_nth(1, Rr),
                    Aux = [al_nth(3, Rr), al_nth(4, Rr), PredM, RrIn, al_nth(2, Rr)],
                    case (al_len(Edits) =:= 0) of
                        true -> [Blocks, nil, nil, RrIn, Aux];
                        false ->
                            Merged = xa_air_opt_h_merge_blks(Blocks, 0, Nb, Edits, nil),
                            AllVis = (xa_list_len(Rpo) =:= Nb),
                            CfgChg = al_nth(2, Rr),
                            [
                                case ((al_len(Subst) =:= 0) orelse al_truthy(AllVis)) of
                                    true -> Merged;
                                    false -> xa_air_opt_apply_subst_blks(Merged, 0, Nb, Subst, nil)
                                end,
                                true,
                                CfgChg,
                                case al_truthy(CfgChg) of
                                    true -> nil;
                                    false -> RrIn
                                end,
                                Aux
                            ]
                    end
            end
    end.

%% Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p;
%% returns (blocks changed cfg-changed rpo-pair) preserving any RPO rebuilt here when edges did not change.
xa_air_opt_gvn_opt(Blocks, Blkidx, RrOpt, Hi, Valtbl, HasHnd, ScanBodyP) ->
    R = xa_air_opt_gvn_opt_aux(Blocks, Blkidx, RrOpt, Hi, Valtbl, HasHnd, ScanBodyP),
    [al_nth(0, R), al_nth(1, R), al_nth(2, R), al_nth(3, R)].

%% Jump threading over GVN facts (AIR-H and AIR-L)
%% A join instruction can be bypassed only when it is pure: no effects, no op flags, not protected, no explicit effects.
xa_air_opt_jt_pure_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Attrs = xa_air_inst_attrs(Ins),
            Info = xa_air_op_info(Op),
            case ((not (Info =:= nil orelse Info =:= [])) andalso
                (((al_nth(4, Info) =:= 0) andalso (al_nth(5, Info) =:= 0)) orelse
                    (al_truthy(xa_air_opt_h_fix2_cmp_p(Op)) andalso al_truthy(xa_air_opt_h_both_fix_attrs_p(Attrs)))) andalso
                (not al_truthy(xa_air_opt_protected_op_p(Op))) andalso
                (not al_truthy(xa_air_opt_gvn_special_attrs_p(Attrs)))) of
                true -> xa_air_opt_jt_pure_insts_p(Insts, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Returns (cond-name t-ref f-ref) when a block is a bypassable two-way join: not a handler or a loop header, at most
%% `lim` pure instructions, and a `br` on a var between two distinct blk-refs that are not the block itself.
% -spec xa_air_opt_jt_cand(any(), integer()) -> any().
xa_air_opt_jt_cand(Blk, Lim) ->
    Term = xa_air_blk_term(Blk),
    Insts = xa_air_blk_insts(Blk),
    Battrs = xa_air_blk_attrs(Blk),
    Bname = xa_air_blk_name(Blk),
    case ((not (Term =:= nil orelse Term =:= [])) andalso
        (al_str(xa_air_term_op(Term)) =:= "br") andalso
        (al_len(Insts) =< Lim) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header")))) of
        true ->
            Targs = xa_air_term_args(Term),
            C = al_nth(0, Targs),
            Tr = al_nth(1, Targs),
            Fr = al_nth(2, Targs),
            case ((xa_air_v_op_tag(C) =:= var) andalso
                (xa_air_v_op_tag(Tr) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(Fr) =:= 'blk-ref') andalso
                (not (xa_air_v_op_arg1(Tr) =:= xa_air_v_op_arg1(Fr))) andalso
                (not (xa_air_v_op_arg1(Tr) =:= Bname)) andalso
                (not (xa_air_v_op_arg1(Fr) =:= Bname)) andalso
                al_truthy(xa_air_opt_jt_pure_insts_p(Insts, 0, al_len(Insts)))) of
                true -> [xa_air_v_op_arg1(C), Tr, Fr];
                false -> nil
            end;
        false -> nil
    end.

%% Lists non-entry candidate joins: up to eight instructions at AIR-H, or no params or instructions at AIR-L.
%% Reject CFG backedges even without a loop-header attr: incoming args and GVN facts can refer to a prior
%% execution of the join, but the edge evaluator keys both executions by the same SSA names.
xa_air_opt_jt_find_cands(Blocks, B, Nb, PredM, RpoNum, Hi, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Lim = case al_truthy(Hi) of
                true -> 8;
                false -> 0
            end,
            Ps = case ((B > 0) andalso
                (al_len(xa_air_blk_insts(Blk)) =< Lim) andalso
                (al_truthy(Hi) orelse al_null(xa_air_blk_params(Blk)))) of
                true -> maps:get(B, PredM, nil);
                false -> nil
            end,
            Cand = case ((is_list(Ps) andalso Ps =/= []) andalso
                al_pairp(al_cdr(Ps)) andalso
                (not al_truthy(xa_air_opt_h_has_backedge_p(Ps, xa_air_opt_rn_get(RpoNum, B), RpoNum)))) of
                true -> xa_air_opt_jt_cand(Blk, Lim);
                false -> nil
            end,
            xa_air_opt_jt_find_cands(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                PredM,
                RpoNum,
                Hi,
                case (Cand =:= nil orelse Cand =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(B, Cand), Acc)
                end
            )
    end.

%% Low three bits (the tag) of an integer word, BigInt-safe so an out-of-range constant can never reach `fxand`.
xa_air_opt_jt_low3(N) ->
    case al_truthy(xa_air_l_fixnum_fits(N)) of
        true -> (N band 7);
        false ->
            R = al_mod(N, 8),
            case (R < 0) of
                true -> (R + 8);
                false -> R
            end
    end.

%% Value info used by threading evaluation: ('b . n) exact word bits (always fixnum-sized), ('t . k) known low-3-bit
%% tag, or nil. Reads an immediate as a raw i64 (`raw`, AIR-L ops) or as a tagged fixnum (AIR-H ops and h.const);
%% a fixnum outside +-2^57 has a tagged word beyond the fixnum range, so it yields only its tag 0.
xa_air_opt_jt_imm_info(O, Raw) ->
    Tg = xa_air_v_op_tag(O),
    case (Tg =:= 'imm-i') of
        true -> N = xa_air_v_op_arg1(O),
        case (not (is_number(N) andalso (not is_float(N)) andalso al_truthy(xa_air_l_fixnum_fits(N)))) of
            true -> nil;
            false -> case al_truthy(Raw) of
                true -> al_cons(b, N);
                false -> case ((N >= -144115188075855872) andalso (N =< 144115188075855871)) of
                    true -> al_cons(b, (N * 8));
                    false -> al_cons(true, 0)
                end
            end
        end;
        false -> case (Tg =:= 'imm-nil') of
            true -> al_cons(b, 7);
            false -> case ((Tg =:= 'imm-t') orelse (Tg =:= 'imm-sym')) of
                true -> xa_air_opt_jt_facts_info([["kind", "symbol"]]);
                false -> nil
            end
        end
    end.

%% Derives value info from a fact list (fix, tag or kind facts); a tag-7 value is exactly nil.
xa_air_opt_jt_facts_info(Flist) ->
    Tg = xa_air_opt_h_facts_known_tag(Flist),
    case (Tg =:= 7) of
        true -> al_cons(b, 7);
        false -> case (Tg >= 0) of
            true -> al_cons(true, Tg);
            false -> nil
        end
    end.

%% Value info proven by a val-producing definition: constants, pointer tagging, fixnum words, or its facts.
xa_air_opt_jt_def_info(Ins) ->
    Op0 = xa_air_inst_op(Ins),
    Op = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "h.const") andalso (is_list(Args) andalso Args =/= [])) of
        true -> Ci = xa_air_opt_jt_imm_info(al_car(Args), nil),
        case (Ci =:= nil orelse Ci =:= []) of
            true -> xa_air_opt_jt_facts_info(xa_air_inst_facts(Ins));
            false -> Ci
        end;
        false -> case ((Op =:= "l.tag") andalso
            (is_list(Args) andalso Args =/= []) andalso
            al_pairp(al_cdr(Args)) andalso
            (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
            true -> Tg = xa_air_v_op_arg1(al_nth(1, Args)),
            case (not (is_number(Tg) andalso (Tg >= 0) andalso (Tg =< 6))) of
                true -> nil;
                false -> al_cons(true, Tg)
            end;
            false -> case (Op =:= "l.fix.word") of
                true -> al_cons(true, 0);
                false -> xa_air_opt_jt_facts_info(xa_air_inst_facts(Ins))
            end
        end
    end.

%% Records value info for val block parameters carrying fix/tag/kind facts.
xa_air_opt_jt_param_info(Params, Cst) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Cst;
        false ->
            P = al_car(Params),
            Inf = case (al_str(xa_air_v_param_type(P)) =:= "val") of
                true -> xa_air_opt_jt_facts_info(xa_air_v_param_facts(P));
                false -> nil
            end,
            xa_air_opt_jt_param_info(
                al_cdr(Params),
                case (Inf =:= nil orelse Inf =:= []) of
                    true -> Cst;
                    false -> al_put(Cst, xa_air_v_param_name(P), Inf)
                end
            )
    end.

%% Records value info for every single-destination val definition in a block's instructions.
xa_air_opt_jt_inst_info(Insts, I, N, Cst) ->
    case (I >= N) of
        true -> Cst;
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Inf = case ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "val")) of
                true -> xa_air_opt_jt_def_info(Ins);
                false -> nil
            end,
            xa_air_opt_jt_inst_info(
                Insts,
                al_wrap((I + 1)),
                N,
                case (Inf =:= nil orelse Inf =:= []) of
                    true -> Cst;
                    false -> al_put(Cst, xa_air_v_dst_name(al_car(Dsts)), Inf)
                end
            )
    end.

%% Records value info for one block's parameters and instructions unless the block was already scanned.
xa_air_opt_jt_scan_blk(Blocks, B, Cst) ->
    case (not al_null(maps:get(B, Cst, nil))) of
        true -> Cst;
        false ->
            Blk = al_at(Blocks, B),
            C1 = xa_air_opt_jt_param_info(xa_air_blk_params(Blk), al_put(Cst, B, true)),
            Insts = xa_air_blk_insts(Blk),
            xa_air_opt_jt_inst_info(Insts, 0, al_len(Insts), C1)
    end.

%% Records value info for a list of block ids.
xa_air_opt_jt_scan_blks(Blocks, Bs, Cst) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Cst;
        false -> xa_air_opt_jt_scan_blks(Blocks, al_cdr(Bs), xa_air_opt_jt_scan_blk(Blocks, al_car(Bs), Cst))
    end.

%% Builds the name -> value-info map from candidate joins and their predecessors only (where edge constants are
%% defined), keeping the threader linear in the size of the candidate neighbourhoods. AIR-H only: AIR-L joins have no
%% parameters, so constant operands could not differ between incoming edges.
xa_air_opt_jt_const_scan(Cands, Blocks, PredM, Cst) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Cst;
        false ->
            B = al_car(al_car(Cands)),
            xa_air_opt_jt_const_scan(
                al_cdr(Cands),
                Blocks,
                PredM,
                xa_air_opt_jt_scan_blks(Blocks, maps:get(B, PredM, nil), xa_air_opt_jt_scan_blk(Blocks, B, Cst))
            )
    end.

%% Resolves an operand to value info: evaluated join results first, then scanned definitions, declared facts, and
%% immediates. `cst` is (info-map . valtbl).
xa_air_opt_jt_info(O, Raw, Kap, Cst) ->
    case (xa_air_v_op_tag(O) =:= var) of
        true ->
            Nm = xa_air_v_op_arg1(O),
            K = xa_air_opt_jt_aget(Kap, Nm),
            case (not (K =:= nil orelse K =:= [])) of
                true -> K;
                false -> C = maps:get(Nm, al_car(Cst), nil),
                case (C =:= nil orelse C =:= []) of
                    true -> xa_air_opt_jt_val_facts_info(Nm, al_cdr(Cst));
                    false -> C
                end
            end;
        false -> xa_air_opt_jt_imm_info(O, Raw)
    end.

%% Value info from the declared facts of a val-typed SSA name, or nil for any other type.
xa_air_opt_jt_val_facts_info(Nm, Valtbl) ->
    E = xa_air_v_val_entry(Nm, Valtbl),
    case ((is_list(E) andalso E =/= []) andalso al_truthy(xa_air_v_type_is_p(al_nth(1, E), "val"))) of
        true -> xa_air_opt_jt_facts_info(al_nth(2, E));
        false -> nil
    end.

%% Wraps a boolean as exact b1 value info.
xa_air_opt_jt_b1(V) ->
    al_cons(b, case al_truthy(V) of
    true -> 1;
    false -> 0
end).

%% Equality (`eqp`) or inequality of two operands: same var, two exact words, or a word whose tag rules out the other.
xa_air_opt_jt_eq_info(Eqp, A0, A1, A, B) ->
    Same = case ((xa_air_v_op_tag(A0) =:= var) andalso
        (xa_air_v_op_tag(A1) =:= var) andalso
        (xa_air_v_op_arg1(A0) =:= xa_air_v_op_arg1(A1))) of
        true -> yes;
        false -> case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
            true -> nil;
            false -> case ((al_car(A) =:= b) andalso (al_car(B) =:= b)) of
                true -> case (al_cdr(A) == al_cdr(B)) of
                    true -> yes;
                    false -> no
                end;
                false -> case ((al_car(A) =:= b) andalso (al_car(B) =:= true)) of
                    true -> case (xa_air_opt_jt_low3(al_cdr(A)) =:= al_cdr(B)) of
                        true -> nil;
                        false -> no
                    end;
                    false -> case ((al_car(A) =:= true) andalso (al_car(B) =:= b)) of
                        true -> case (xa_air_opt_jt_low3(al_cdr(B)) =:= al_cdr(A)) of
                            true -> nil;
                            false -> no
                        end;
                        false -> case (not (al_cdr(A) =:= al_cdr(B))) of
                            true -> no;
                            false -> nil
                        end
                    end
                end
            end
        end
    end,
    case (Same =:= nil orelse Same =:= []) of
        true -> nil;
        false -> xa_air_opt_jt_b1(
            case al_truthy(Eqp) of
                true -> (Same =:= yes);
                false -> (Same =:= no)
            end
        )
    end.

%% Bitwise and of two infos: fixnum-sized exact words fold, and masking a word with 7 yields its tag.
xa_air_opt_jt_and_info(A, B) ->
    case ((al_car(A) =:= b) andalso (al_car(B) =:= b)) of
        true -> case (al_truthy(xa_air_l_fixnum_fits(al_cdr(A))) andalso al_truthy(xa_air_l_fixnum_fits(al_cdr(B)))) of
            true -> al_cons(b, (al_cdr(A) band al_cdr(B)));
            false -> case (al_cdr(B) == 7) of
                true -> al_cons(b, xa_air_opt_jt_low3(al_cdr(A)));
                false -> case (al_cdr(A) == 7) of
                    true -> al_cons(b, xa_air_opt_jt_low3(al_cdr(B)));
                    false -> nil
                end
            end
        end;
        false -> case ((al_car(A) =:= true) andalso (al_car(B) =:= b) andalso (al_cdr(B) == 7)) of
            true -> al_cons(b, al_cdr(A));
            false -> case ((al_car(A) =:= b) andalso (al_car(B) =:= true) andalso (al_cdr(A) == 7)) of
                true -> al_cons(b, al_cdr(B));
                false -> nil
            end
        end
    end.

%% Folds `h.is kind x` from x's value info through the AIR-H fact satisfaction and disjointness rules.
xa_air_opt_jt_is_info(Kind, X) ->
    case (X =:= nil orelse X =:= []) of
        true -> nil;
        false ->
            Tg = case (al_car(X) =:= b) of
                true -> xa_air_opt_jt_low3(al_cdr(X));
                false -> al_cdr(X)
            end,
            F = case (Tg =:= 0) of
                true -> "fix";
                false -> ["tag", Tg]
            end,
            case al_truthy(xa_air_opt_h_fact_satisfy_p(F, Kind)) of
                true -> xa_air_opt_jt_b1(true);
                false -> case al_truthy(xa_air_opt_h_fact_disjoint_p(F, Kind)) of
                    true -> xa_air_opt_jt_b1(nil);
                    false -> nil
                end
            end
    end.

%% Evaluates one pure join instruction (operands already parameter-substituted) to value info, or nil when unknown.
%% `dty` is the result type and `oty` the operand type of a raw AIR-L op: arithmetic, masking and ordered comparisons
%% are evaluated only at i64, since narrower integer types wrap, and exact-word equality only on i64, val or ptr words.
%% `l.fix.word` clears the low three bits (as both backends do).
xa_air_opt_jt_eval_op(Op, Args, Kap, Cst, Dty, Oty) ->
    Raw = ((al_len(Op) > 1) andalso (al_at(Op, 0) =:= 108)),
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    A1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    A = case (A0 =:= nil orelse A0 =:= []) of
        true -> nil;
        false -> xa_air_opt_jt_info(A0, Raw, Kap, Cst)
    end,
    B = case (A1 =:= nil orelse A1 =:= []) of
        true -> nil;
        false -> xa_air_opt_jt_info(A1, Raw, Kap, Cst)
    end,
    case (Op =:= "h.const") of
        true -> A;
        false -> case (Op =:= "l.val.bits") of
            true -> case (xa_air_v_op_tag(A0) =:= var) of
                true -> A;
                false -> nil
            end;
            false -> case (Op =:= "l.fix.word") of
                true -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= b)) of
                    true -> al_cons(b, (al_cdr(A) - xa_air_opt_jt_low3(al_cdr(A))));
                    false -> al_cons(true, 0)
                end;
                false -> case (Op =:= "h.null?") of
                    true -> case (A =:= nil orelse A =:= []) of
                        true -> nil;
                        false -> case (al_car(A) =:= b) of
                            true -> xa_air_opt_jt_b1((al_cdr(A) == 7));
                            false -> xa_air_opt_jt_b1((al_cdr(A) =:= 7))
                        end
                    end;
                    false -> case (Op =:= "h.is") of
                        true -> case (xa_air_v_op_tag(A0) =:= 'imm-kind') of
                            true -> xa_air_opt_jt_is_info(xa_air_v_op_arg1(A0), B);
                            false -> nil
                        end;
                        false -> case ((Op =:= "h.eq") orelse (Op =:= "h.ne")) of
                            true -> xa_air_opt_jt_eq_info((Op =:= "h.eq"), A0, A1, A, B);
                            false -> case ((Op =:= "l.eq") orelse (Op =:= "l.ne")) of
                                true -> Ok = case xa_air_v_type_is_p(Oty, "i64") of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        case xa_air_v_type_is_p(Oty, "val") of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                xa_air_v_type_is_p(Oty, "ptr")
                                        end
                                end,
                                xa_air_opt_jt_eq_info(
                                    (Op =:= "l.eq"),
                                    A0,
                                    A1,
                                    case al_truthy(Ok) of
                                        true -> A;
                                        false -> nil
                                    end,
                                    case al_truthy(Ok) of
                                        true -> B;
                                        false -> nil
                                    end
                                );
                                false -> case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
                                    true -> nil;
                                    false -> case (Op =:= "l.and") of
                                        true -> case al_truthy(xa_air_v_type_is_p(Dty, "i64")) of
                                            true -> xa_air_opt_jt_and_info(A, B);
                                            false -> nil
                                        end;
                                        false -> case (not ((al_car(A) =:= b) andalso (al_car(B) =:= b))) of
                                            true -> nil;
                                            false -> case al_truthy(xa_air_opt_l_cmp_op_p(Op)) of
                                                true -> case al_truthy(xa_air_v_type_is_p(Oty, "i64")) of
                                                    true -> xa_air_opt_jt_b1(al_cdr(xa_air_opt_l_eval_cmp(Op, al_cdr(A), al_cdr(B))));
                                                    false -> nil
                                                end;
                                                false -> case al_truthy(xa_air_opt_l_bin_op_p(Op)) of
                                                    true -> case al_truthy(xa_air_v_type_is_p(Dty, "i64")) of
                                                        true ->
                                                            R = xa_air_opt_l_eval_bin(Op, al_cdr(A), al_cdr(B)),
                                                            case (R =:= nil orelse R =:= []) of
                                                                true -> nil;
                                                                false -> al_cons(b, al_cdr(R))
                                                            end;
                                                        false -> nil
                                                    end;
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Type of the first SSA var among an instruction's operands, or nil when it has none.
xa_air_opt_jt_opnd_ty(Args, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= var) of
            true -> xa_air_v_val_type(xa_air_v_op_arg1(al_car(Args)), Valtbl);
            false -> xa_air_opt_jt_opnd_ty(al_cdr(Args), Valtbl)
        end
    end.

%% Looks up a name in a small association list of (name . value) bindings, or nil.
xa_air_opt_jt_aget(Al, Nm) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= Nm) of
            true -> al_cdr(al_car(Al));
            false -> xa_air_opt_jt_aget(al_cdr(Al), Nm)
        end
    end.

%% Tests whether an operand list mentions a var bound in `sig`.
xa_air_opt_jt_args_bound_p(Args, Sig) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case ((xa_air_v_op_tag(al_car(Args)) =:= var) andalso
            (not al_null(xa_air_opt_jt_aget(Sig, xa_air_v_op_arg1(al_car(Args)))))) of
            true -> true;
            false -> xa_air_opt_jt_args_bound_p(al_cdr(Args), Sig)
        end
    end.

%% Substitutes join parameters (and earlier reused join results) in an operand list, keeping it when none applies.
xa_air_opt_jt_subst_args(Args, Sig) ->
    case ((Sig =:= nil orelse Sig =:= []) orelse (not al_truthy(xa_air_opt_jt_args_bound_p(Args, Sig)))) of
        true -> Args;
        false -> xa_air_opt_jt_subst_args_loop(Args, Sig, nil)
    end.

%% Rebuilds an operand list with `sig` bindings applied.
xa_air_opt_jt_subst_args_loop(Args, Sig, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            R = case (xa_air_v_op_tag(A) =:= var) of
                true -> xa_air_opt_jt_aget(Sig, xa_air_v_op_arg1(A));
                false -> nil
            end,
            xa_air_opt_jt_subst_args_loop(
                al_cdr(Args),
                Sig,
                al_cons(case (R =:= nil orelse R =:= []) of
                    true -> A;
                    false -> R
                end, Acc)
            )
    end.

%% Truth of GVN predicate `key` (or its logical complement) on the edge from a predecessor with exit state `st` into `bname`.
xa_air_opt_jt_key_truth(St, Bname, Key) ->
    E = maps:get(("?" ++ Key), al_at(al_car(St), 0), nil),
    Tr = case (is_list(E) andalso E =/= []) of
        true -> al_nth(3, E);
        false -> nil
    end,
    Br = al_cdr(St),
    case (not (Tr =:= nil orelse Tr =:= [])) of
        true -> Tr;
        false -> case ((Br =:= nil orelse Br =:= []) orelse (al_nth(1, Br) =:= al_nth(2, Br))) of
            true -> nil;
            false -> case (al_nth(0, Br) =:= Key) of
                true -> case (Bname =:= al_nth(1, Br)) of
                    true -> true;
                    false -> case (Bname =:= al_nth(2, Br)) of
                        true -> false;
                        false -> nil
                    end
                end;
                false -> Nk = xa_air_opt_gvn_neg_key(Key),
                case ((not (Nk =:= nil orelse Nk =:= [])) andalso (al_nth(0, Br) =:= Nk)) of
                    true ->
                        case (Bname =:= al_nth(1, Br)) of
                            true -> false;
                            false -> case (Bname =:= al_nth(2, Br)) of
                                true -> true;
                                false -> nil
                            end
                        end;
                    false -> nil
                end
            end
        end
    end.

%% Evaluates a join block's instructions along one edge: exact infos where computable, else GVN predicate truths and
%% available equivalent values from the predecessor's exit state `st`. `sig` and `kap` are association lists.
%% Returns (sig . kap).
xa_air_opt_jt_eval_insts(Insts, I, N, Sig, Kap, St, Bname, Hi, Valtbl, Cst) ->
    case (I >= N) of
        true -> al_cons(Sig, Kap);
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Args0 = xa_air_inst_args(Ins),
            Args = xa_air_opt_jt_subst_args(Args0, Sig),
            RawP = ((al_len(Op) > 1) andalso (al_at(Op, 0) =:= 108)),
            Info = case (D0 =:= nil orelse D0 =:= []) of
                true -> nil;
                false ->
                    xa_air_opt_jt_eval_op(
                        Op,
                        Args,
                        Kap,
                        Cst,
                        case al_truthy(RawP) of
                            true -> xa_air_v_dst_type(al_car(Dsts));
                            false -> nil
                        end,
                        case al_truthy(RawP) of
                            true -> xa_air_opt_jt_opnd_ty(Args0, Valtbl);
                            false -> nil
                        end
                    )
            end,
            Key = case (is_list(D0) andalso al_truthy(xa_air_opt_gvn_op_p(Op, Hi))) of
                true -> xa_air_opt_gvn_key(Op, Args, xa_air_inst_attrs(Ins), Hi, Valtbl);
                false -> nil
            end,
            Tr = case (Key =:= nil orelse Key =:= []) of
                true -> nil;
                false -> xa_air_opt_jt_key_truth(St, Bname, Key)
            end,
            Hit = case (Key =:= nil orelse Key =:= []) of
                true -> nil;
                false -> maps:get(Key, al_at(al_car(St), 0), nil)
            end,
            xa_air_opt_jt_eval_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case (is_list(Hit) andalso Hit =/= []) of
                    true -> al_cons([D0 | [var, al_car(Hit)]], Sig);
                    false -> Sig
                end,
                case ((not (Info =:= nil orelse Info =:= [])) andalso (is_list(Hit) andalso Hit =/= [])) of
                    true -> [al_cons(D0, Info) | al_cons(al_cons(al_car(Hit), Info), Kap)];
                    false -> case (not (Info =:= nil orelse Info =:= [])) of
                        true -> al_cons(al_cons(D0, Info), Kap);
                        false -> case (Tr =:= true) of
                            true -> al_cons(al_cons(D0, xa_air_opt_jt_b1(true)), Kap);
                            false -> case (Tr =:= false) of
                                true -> al_cons(al_cons(D0, xa_air_opt_jt_b1(nil)), Kap);
                                false -> Kap
                            end
                        end
                    end
                end,
                St,
                Bname,
                Hi,
                Valtbl,
                Cst
            )
    end.

%% Decides a join's branch condition on one edge: exact evaluated info, else the GVN predicate truth of the
%% (substituted) condition on the edge. Returns 'true, 'false or nil.
xa_air_opt_jt_cond_truth(C, Sig, Kap, Tests, St, Bname, Cst) ->
    R = xa_air_opt_jt_aget(Sig, C),
    Cop = case (R =:= nil orelse R =:= []) of
        true -> [var, C];
        false -> R
    end,
    Inf = xa_air_opt_jt_info(Cop, true, Kap, Cst),
    case ((is_list(Inf) andalso Inf =/= []) andalso (al_car(Inf) =:= b) andalso (al_cdr(Inf) == 0)) of
        true -> false;
        false -> case ((is_list(Inf) andalso Inf =/= []) andalso (al_car(Inf) =:= b) andalso (al_cdr(Inf) == 1)) of
            true -> true;
            false -> case (not (xa_air_v_op_tag(Cop) =:= var)) of
                true -> nil;
                false -> Tk = maps:get(xa_air_v_op_arg1(Cop), Tests, nil),
                case is_list(Tk) of
                    true -> xa_air_opt_jt_key_truth(St, Bname, Tk);
                    false -> case ((Tk =:= true) orelse (Tk =:= false)) of
                        true -> Tk;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Returns a predecessor terminator's single blk-ref to block `bname` (jump or br only), or nil.
xa_air_opt_jt_edge_ref(Pblk, Bname) ->
    Term = xa_air_blk_term(Pblk),
    case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false ->
            Top = al_str(xa_air_term_op(Term)),
            case (not ((Top =:= "jump") orelse (Top =:= "br"))) of
                true -> nil;
                false -> xa_air_opt_jt_edge_ref_loop(xa_air_term_args(Term), Bname, nil, 0)
            end
    end.

%% Scans terminator operands for blk-refs to `bname`, returning the ref only when there is exactly one.
% -spec xa_air_opt_jt_edge_ref_loop(any(), any(), any(), integer()) -> any().
xa_air_opt_jt_edge_ref_loop(Args, Bname, Found, Cnt) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> case (Cnt =:= 1) of
            true -> Found;
            false -> nil
        end;
        false -> case ((xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref') andalso
            (xa_air_v_op_arg1(al_car(Args)) =:= Bname)) of
            true -> xa_air_opt_jt_edge_ref_loop(al_cdr(Args), Bname, al_car(Args), al_wrap((Cnt + 1)));
            false -> xa_air_opt_jt_edge_ref_loop(al_cdr(Args), Bname, Found, Cnt)
        end
    end.

%% Binds join parameter names to a predecessor's edge arguments as an association list.
xa_air_opt_jt_bind_params(Params, Args, Sig) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Sig;
        false ->
            xa_air_opt_jt_bind_params(
                al_cdr(Params),
                al_cdr(Args),
                al_cons(al_cons(xa_air_v_param_name(al_car(Params)), al_car(Args)), Sig)
            )
    end.

%% Decides one predecessor edge into candidate `cand` = (b c t-ref f-ref): returns (p b s-ref o-name sig0) when the
%% branch outcome is known on that edge, else nil.
xa_air_opt_jt_decide_edge(P, Pref, Cand, Blk, St, Tests, Cst, Hi, Valtbl) ->
    Bparams = xa_air_blk_params(Blk),
    Pargs = xa_air_v_op_arg2(Pref),
    case (not (xa_list_len(Bparams) =:= xa_list_len(Pargs))) of
        true -> nil;
        false ->
            Sig0 = xa_air_opt_jt_bind_params(Bparams, Pargs, nil),
            Bname = xa_air_blk_name(Blk),
            Insts = xa_air_blk_insts(Blk),
            Ev = xa_air_opt_jt_eval_insts(Insts, 0, al_len(Insts), Sig0, nil, St, Bname, Hi, Valtbl, Cst),
            Truth = xa_air_opt_jt_cond_truth(al_nth(1, Cand), al_car(Ev), al_cdr(Ev), Tests, St, Bname, Cst),
            Tref = al_nth(2, Cand),
            Fref = al_nth(3, Cand),
            case (Truth =:= true) of
                true -> [P, al_car(Cand), Tref, xa_air_v_op_arg1(Fref), Sig0];
                false -> case (Truth =:= false) of
                    true -> [P, al_car(Cand), Fref, xa_air_v_op_arg1(Tref), Sig0];
                    false -> nil
                end
            end
    end.

%% Collects the decided predecessor edges of one candidate join.
xa_air_opt_jt_decide_preds(Preds, Cand, Blk, Blocks, ExitM, Tests, Cst, Hi, Valtbl, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Acc;
        false ->
            P = al_car(Preds),
            St = maps:get(P, ExitM, nil),
            Pref = case ((St =:= nil orelse St =:= []) orelse
                (al_null(xa_air_blk_params(Blk)) andalso
                    al_null(al_cdr(St)) andalso
                    (al_len(al_at(al_car(St), 0)) =:= 0))) of
                true -> nil;
                false -> xa_air_opt_jt_edge_ref(al_at(Blocks, P), xa_air_blk_name(Blk))
            end,
            Dec = case (Pref =:= nil orelse Pref =:= []) of
                true -> nil;
                false -> xa_air_opt_jt_decide_edge(P, Pref, Cand, Blk, St, Tests, Cst, Hi, Valtbl)
            end,
            xa_air_opt_jt_decide_preds(
                al_cdr(Preds),
                Cand,
                Blk,
                Blocks,
                ExitM,
                Tests,
                Cst,
                Hi,
                Valtbl,
                case (Dec =:= nil orelse Dec =:= []) of
                    true -> Acc;
                    false -> al_cons(Dec, Acc)
                end
            )
    end.

%% Collects decided edges across all candidate joins.
xa_air_opt_jt_decide_cands(Cands, Blocks, ExitM, Tests, PredM, Cst, Hi, Valtbl, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Acc;
        false ->
            Cand = al_car(Cands),
            xa_air_opt_jt_decide_cands(
                al_cdr(Cands),
                Blocks,
                ExitM,
                Tests,
                PredM,
                Cst,
                Hi,
                Valtbl,
                xa_air_opt_jt_decide_preds(
                    maps:get(al_car(Cand), PredM, nil),
                    Cand,
                    al_at(Blocks, al_car(Cand)),
                    Blocks,
                    ExitM,
                    Tests,
                    Cst,
                    Hi,
                    Valtbl,
                    Acc
                )
            )
    end.

%% Maps a block's parameter and destination names to its id.
xa_air_opt_jt_blk_defs(Insts, I, N, B, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_opt_jt_blk_defs(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                xa_air_opt_jt_dsts_put(xa_air_inst_dsts(al_at(Insts, I)), B, M)
            )
    end.

%% Maps each destination name to block id `b`.
xa_air_opt_jt_dsts_put(Dsts, B, M) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> M;
        false -> xa_air_opt_jt_dsts_put(al_cdr(Dsts), B, al_put(M, xa_air_v_dst_name(al_car(Dsts)), B))
    end.

%% Maps each block parameter name to block id `b`.
xa_air_opt_jt_params_put(Params, B, M) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> M;
        false -> xa_air_opt_jt_params_put(al_cdr(Params), B, al_put(M, xa_air_v_param_name(al_car(Params)), B))
    end.

%% Maps every name defined by a decided join (parameters and instruction results) to the join's id.
xa_air_opt_jt_defs_map(Decs, Blocks, M) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> M;
        false ->
            B = al_nth(1, al_car(Decs)),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            xa_air_opt_jt_defs_map(
                al_cdr(Decs),
                Blocks,
                xa_air_opt_jt_blk_defs(
                    Insts,
                    0,
                    al_len(Insts),
                    B,
                    xa_air_opt_jt_params_put(xa_air_blk_params(Blk), B, M)
                )
            )
    end.

%% Records block `b` as a use site of the decided join defining SSA name `nm` (other than the join itself).
xa_air_opt_jt_use_name(Nm, B, DefsM, Acc) ->
    D = maps:get(Nm, DefsM, nil),
    case ((D =:= nil orelse D =:= []) orelse (D =:= B)) of
        true -> Acc;
        false ->
            Prev = maps:get(D, Acc, nil),
            case ((is_list(Prev) andalso Prev =/= []) andalso (al_car(Prev) =:= B)) of
                true -> Acc;
                false -> al_put(Acc, D, al_cons(B, Prev))
            end
    end.

%% Records use sites for the SSA names among a blk-ref's edge arguments.
xa_air_opt_jt_use_args(Args, B, DefsM, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= var) of
            true -> xa_air_opt_jt_use_args(
                al_cdr(Args),
                B,
                DefsM,
                xa_air_opt_jt_use_name(xa_air_v_op_arg1(al_car(Args)), B, DefsM, Acc)
            );
            false -> xa_air_opt_jt_use_args(al_cdr(Args), B, DefsM, Acc)
        end
    end.

%% Records use sites for every SSA name in an operand list, including blk-ref and sw-arm edge arguments.
xa_air_opt_jt_use_ops(Ops, B, DefsM, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            xa_air_opt_jt_use_ops(
                al_cdr(Ops),
                B,
                DefsM,
                case (Tag =:= var) of
                    true -> xa_air_opt_jt_use_name(al_nth(1, Op), B, DefsM, Acc);
                    false -> case (Tag =:= 'blk-ref') of
                        true -> xa_air_opt_jt_use_args(al_nth(2, Op), B, DefsM, Acc);
                        false -> case ((Tag =:= 'sw-arm') andalso
                            al_pairp(al_nth(2, Op)) andalso
                            (al_car(al_nth(2, Op)) =:= 'blk-ref')) of
                            true -> xa_air_opt_jt_use_args(al_nth(2, al_nth(2, Op)), B, DefsM, Acc);
                            false -> Acc
                        end
                    end
                end
            )
    end.

%% Records the use sites in one block's instructions.
xa_air_opt_jt_use_insts(Insts, I, N, B, DefsM, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_opt_jt_use_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                DefsM,
                xa_air_opt_jt_use_ops(xa_air_inst_args(al_at(Insts, I)), B, DefsM, Acc)
            )
    end.

%% Records the use sites in one block's instructions and terminator.
xa_air_opt_jt_use_blk(Blocks, B, DefsM, Acc) ->
    Blk = al_at(Blocks, B),
    Insts = xa_air_blk_insts(Blk),
    A1 = xa_air_opt_jt_use_insts(Insts, 0, al_len(Insts), B, DefsM, Acc),
    Term = xa_air_blk_term(Blk),
    case (Term =:= nil orelse Term =:= []) of
        true -> A1;
        false -> xa_air_opt_jt_use_ops(xa_air_term_args(Term), B, DefsM, A1)
    end.

%% Maps each decided join id to the other blocks that use one of its names, scanning every block.
xa_air_opt_jt_use_blocks(Blocks, B, Nb, DefsM, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_opt_jt_use_blocks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                DefsM,
                xa_air_opt_jt_use_blk(Blocks, B, DefsM, Acc)
            )
    end.

%% Same map, scanning only the RPO suffix after the earliest decided join: every reachable use of a join's names
%% is dominated by that join and so follows it in RPO, and unreachable blocks stay unreachable after threading.
% -spec xa_air_opt_jt_use_rpo(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_jt_use_rpo(Rpo, Skip, Blocks, DefsM, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Acc;
        false -> case (Skip > 0) of
            true -> xa_air_opt_jt_use_rpo(al_cdr(Rpo), al_wrap((Skip - 1)), Blocks, DefsM, Acc);
            false -> xa_air_opt_jt_use_rpo(
                al_cdr(Rpo),
                0,
                Blocks,
                DefsM,
                xa_air_opt_jt_use_blk(Blocks, al_car(Rpo), DefsM, Acc)
            )
        end
    end.

%% Smallest RPO position among the decided joins.
% -spec xa_air_opt_jt_min_rpo(any(), any(), integer()) -> any().
xa_air_opt_jt_min_rpo(Decs, RpoNum, M) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> M;
        false ->
            R = xa_air_opt_rn_get(RpoNum, al_nth(1, al_car(Decs))),
            xa_air_opt_jt_min_rpo(
                al_cdr(Decs),
                RpoNum,
                case ((not (R =:= nil orelse R =:= [])) andalso (R < M)) of
                    true -> R;
                    false -> M
                end
            )
    end.

%% Tests whether some decided edge bypasses a join whose names are used outside it (a dominance check is then needed).
xa_air_opt_jt_need_dom_p(Decs, UsesM) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> nil;
        false -> case al_pairp(maps:get(al_nth(1, al_car(Decs)), UsesM, nil)) of
            true -> true;
            false -> xa_air_opt_jt_need_dom_p(al_cdr(Decs), UsesM)
        end
    end.

%% Substitutes the bypassed join's parameters in the chosen successor's edge arguments; 'bad if an argument names
%% one of the join's instruction results, which the predecessor cannot supply.
xa_air_opt_jt_subst_sargs(Args, Sig0, B, DefsM, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Nm = case (xa_air_v_op_tag(A) =:= var) of
                true -> xa_air_v_op_arg1(A);
                false -> nil
            end,
            R = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> xa_air_opt_jt_aget(Sig0, Nm)
            end,
            case (not (R =:= nil orelse R =:= [])) of
                true -> xa_air_opt_jt_subst_sargs(al_cdr(Args), Sig0, B, DefsM, al_cons(R, Acc));
                false -> case (is_list(Nm) andalso (maps:get(Nm, DefsM, nil) =:= B)) of
                    true -> bad;
                    false -> xa_air_opt_jt_subst_sargs(al_cdr(Args), Sig0, B, DefsM, al_cons(A, Acc))
                end
            end
    end.

%% Intersects two dominator-tree paths (Cooper-Harvey-Kennedy) by RPO number; -1 stands for the virtual root that
%% joins the entry and handler roots.
% -spec xa_air_opt_jt_isect(integer(), integer(), any(), any(), integer()) -> integer().
xa_air_opt_jt_isect(A, B, Idom, RpoNum, Fuel) ->
    case ((A < 0) orelse (B < 0) orelse (Fuel =< 0)) of
        true -> -1;
        false -> case (A =:= B) of
            true -> A;
            false -> case (xa_air_opt_rn_get(RpoNum, A) > xa_air_opt_rn_get(RpoNum, B)) of
                true -> Pa = maps:get(A, Idom, nil),
                case ((Pa =:= nil orelse Pa =:= []) orelse (Pa =:= A)) of
                    true -> -1;
                    false -> xa_air_opt_jt_isect(Pa, B, Idom, RpoNum, al_wrap((Fuel - 1)))
                end;
                false -> Pb = maps:get(B, Idom, nil),
                case ((Pb =:= nil orelse Pb =:= []) orelse (Pb =:= B)) of
                    true -> -1;
                    false -> xa_air_opt_jt_isect(A, Pb, Idom, RpoNum, al_wrap((Fuel - 1)))
                end
            end
        end
    end.

%% Folds the processed predecessors of a block into its immediate-dominator candidate.
% -spec xa_air_opt_jt_idom_preds(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_jt_idom_preds(Ps, Cur, Idom, RpoNum, Fuel) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Cur;
        false -> case al_null(maps:get(al_car(Ps), Idom, nil)) of
            true -> xa_air_opt_jt_idom_preds(al_cdr(Ps), Cur, Idom, RpoNum, Fuel);
            false -> case (Cur =:= nil orelse Cur =:= []) of
                true -> xa_air_opt_jt_idom_preds(al_cdr(Ps), al_car(Ps), Idom, RpoNum, Fuel);
                false -> xa_air_opt_jt_idom_preds(
                    al_cdr(Ps),
                    xa_air_opt_jt_isect(al_car(Ps), Cur, Idom, RpoNum, Fuel),
                    Idom,
                    RpoNum,
                    Fuel
                )
            end
        end
    end.

%% One RPO pass of the iterative dominator computation; returns (idom . changed). Roots (entry, handler targets)
%% are their own immediate dominators.
% -spec xa_air_opt_jt_idom_pass(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_jt_idom_pass(Rpo, PredM, Idom, RpoNum, Fuel, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(Idom, Chg);
        false ->
            B = al_car(Rpo),
            Ps = maps:get(B, PredM, nil),
            case ((B =:= 0) orelse (not (is_list(Ps) andalso Ps =/= []))) of
                true ->
                    xa_air_opt_jt_idom_pass(
                        al_cdr(Rpo),
                        PredM,
                        case al_null(maps:get(B, Idom, nil)) of
                            true -> al_put(Idom, B, B);
                            false -> Idom
                        end,
                        RpoNum,
                        Fuel,
                        Chg
                    );
                false ->
                    Nd = xa_air_opt_jt_idom_preds(Ps, nil, Idom, RpoNum, Fuel),
                    case ((Nd =:= nil orelse Nd =:= []) orelse (Nd =:= maps:get(B, Idom, nil))) of
                        true -> xa_air_opt_jt_idom_pass(al_cdr(Rpo), PredM, Idom, RpoNum, Fuel, Chg);
                        false -> xa_air_opt_jt_idom_pass(al_cdr(Rpo), PredM, al_put(Idom, B, Nd), RpoNum, Fuel, true)
                    end
            end
    end.

%% Computes immediate dominators over GVN's RPO and predecessor map, or nil if not stable within a few passes.
% -spec xa_air_opt_jt_idom(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_jt_idom(Rpo, PredM, RpoNum, Idom, Rem) ->
    R = xa_air_opt_jt_idom_pass(Rpo, PredM, Idom, RpoNum, al_wrap((xa_air_opt_rn_count(RpoNum) + 2)), nil),
    case al_null(al_cdr(R)) of
        true -> al_car(R);
        false -> case (Rem =< 1) of
            true -> nil;
            false -> xa_air_opt_jt_idom(Rpo, PredM, RpoNum, al_car(R), al_wrap((Rem - 1)))
        end
    end.

%% Tests whether `o` dominates block `x` by walking x's immediate-dominator chain.
% -spec xa_air_opt_jt_dom_p(integer(), integer(), any(), integer()) -> any().
xa_air_opt_jt_dom_p(O, X, Idom, Fuel) ->
    case (O =:= X) of
        true -> true;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> P = maps:get(X, Idom, nil),
            case ((P =:= nil orelse P =:= []) orelse (P < 0) orelse (P =:= X)) of
                true -> nil;
                false -> xa_air_opt_jt_dom_p(O, P, Idom, al_wrap((Fuel - 1)))
            end
        end
    end.

%% Tests whether every block in `us` is dominated by `o`.
% -spec xa_air_opt_jt_all_dom_p(any(), any(), any(), integer()) -> any().
xa_air_opt_jt_all_dom_p(Us, O, Idom, Fuel) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_jt_dom_p(O, al_car(Us), Idom, Fuel)) of
            true -> xa_air_opt_jt_all_dom_p(al_cdr(Us), O, Idom, Fuel);
            false -> nil
        end
    end.

%% A bypass of join `b` toward `s` keeps every outside use of b's names fresh when those uses lie in the dominator
%% subtree of the other successor `o`, `o` is entered only from `b`, and `s` is outside that subtree: any path from
%% `s` to such a use must then pass through `b`. `dm` is (idom . pred-m) over the unthreaded CFG.
xa_air_opt_jt_dom_ok_p(B, O, S, Us, Dm) ->
    Idom = al_car(Dm),
    Ops = case (O =:= nil orelse O =:= []) of
        true -> nil;
        false -> maps:get(O, al_cdr(Dm), nil)
    end,
    Fuel = al_wrap((al_len(Idom) + 2)),
    case (not (O =:= nil orelse O =:= [])) of
        true ->
            case (not (O =:= 0)) of
                true ->
                    case (not (S =:= nil orelse S =:= [])) of
                        true ->
                            case (is_list(Ops) andalso Ops =/= []) of
                                true ->
                                    case al_null(al_cdr(Ops)) of
                                        true ->
                                            case (al_car(Ops) =:= B) of
                                                true ->
                                                    case (not al_truthy(xa_air_opt_jt_dom_p(O, S, Idom, Fuel))) of
                                                        true ->
                                                            xa_air_opt_jt_all_dom_p(Us, O, Idom, Fuel);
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

%% Maps only instruction-defined names (excluding block parameters) of decided joins to their join id.
xa_air_opt_jt_inst_defs_map(Decs, Blocks, M) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> M;
        false ->
            B = al_nth(1, al_car(Decs)),
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_opt_jt_inst_defs_map(
                al_cdr(Decs),
                Blocks,
                xa_air_opt_jt_blk_defs(Insts, 0, al_len(Insts), B, M)
            )
    end.

%% Renames a join's block parameters with a fresh `__jt<bid>` suffix; returns `(renamed-params subst-map var-args)`
%% or nil if any renamed name collides with `valtbl`.
xa_air_opt_jt_rename_params(Params, Sfx, Valtbl, Pacc, Sm, Vacc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [lists:reverse(Pacc), Sm, lists:reverse(Vacc)];
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Nnm = (Nm ++ Sfx),
            case (not al_null(xa_air_v_val_entry(Nnm, Valtbl))) of
                true -> nil;
                false ->
                    Np = case al_null(xa_air_v_param_facts(P)) of
                        true -> [Nnm, xa_air_v_param_type(P)];
                        false -> [Nnm, xa_air_v_param_type(P), xa_air_v_param_facts(P)]
                    end,
                    xa_air_opt_jt_rename_params(
                        al_cdr(Params),
                        Sfx,
                        Valtbl,
                        al_cons(Np, Pacc),
                        al_put(Sm, Nm, [var, Nnm]),
                        al_cons([var, Nnm], Vacc)
                    )
            end
    end.

%% Reconstructs the predecessor's edge argument list in the exact order of `bparams` from `sig0`.
xa_air_opt_jt_sig_args(Bparams, Sig0, Acc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = xa_air_opt_jt_aget(Sig0, xa_air_v_param_name(al_car(Bparams))),
            case (V =:= nil orelse V =:= []) of
                true -> nil;
                false -> xa_air_opt_jt_sig_args(al_cdr(Bparams), Sig0, al_cons(V, Acc))
            end
    end.

%% Tests whether decided edge `p -> b -> s` qualifies for AIR-H single-pred parameter lifting:
%% `b` has parameters, zero instruction defs of `b` escape `b`, `s` is a non-handler/non-loop parameter-less
%% block whose sole predecessor is `b`, `s` dominates all outside uses of `b` and does not dominate `p`.
xa_air_opt_jt_lift_ok_p(P, B, S, Sref, Blocks, Us, InstUsesM, Cr, LiftsM, LiftTgtsM, Valtbl) ->
    Blk = al_at(Blocks, B),
    Bparams = xa_air_blk_params(Blk),
    Idom = al_car(Cr),
    Fuel = al_wrap((al_len(Idom) + 2)),
    Prev = maps:get(B, LiftsM, nil),
    case ((S =:= nil orelse S =:= []) orelse
        (S =:= 0) orelse
        (S =:= B) orelse
        (P =:= B) orelse
        (P =:= S)) of
        true -> nil;
        false -> case ((Bparams =:= nil orelse Bparams =:= []) orelse al_pairp(xa_air_v_op_arg2(Sref))) of
            true -> nil;
            false -> case (not al_null(maps:get(B, InstUsesM, nil))) of
                true -> nil;
                false -> case (not (Prev =:= nil orelse Prev =:= [])) of
                    true -> ((al_nth(0, Prev) =:= S) andalso (not al_truthy(xa_air_opt_jt_dom_p(S, P, Idom, Fuel))));
                    false -> case (maps:is_key(B, LiftTgtsM) orelse maps:is_key(S, LiftTgtsM) orelse maps:is_key(S, LiftsM)) of
                        true -> nil;
                        false -> Sblk = al_at(Blocks, S),
                        Sattrs = xa_air_blk_attrs(Sblk),
                        Sps = maps:get(S, al_cdr(Cr), nil),
                        case al_null(xa_air_blk_params(Sblk)) of
                            true ->
                                case (not al_truthy(xa_air_opt_tags_has_p(Sattrs, "handler"))) of
                                    true ->
                                        case (not al_truthy(xa_air_opt_tags_has_p(Sattrs, "loop-header"))) of
                                            true ->
                                                case (is_list(Sps) andalso Sps =/= []) of
                                                    true ->
                                                        case al_null(al_cdr(Sps)) of
                                                            true ->
                                                                case (al_car(Sps) =:= B) of
                                                                    true ->
                                                                        case (not al_truthy(xa_air_opt_jt_dom_p(S, P, Idom, Fuel))) of
                                                                            true ->
                                                                                case al_truthy(xa_air_opt_jt_all_dom_p(Us, S, Idom, Fuel)) of
                                                                                    true ->
                                                                                        (not al_null(xa_air_opt_jt_rename_params(Bparams, ("__jt" ++ al_str(B)), Valtbl, nil, #{}, nil)));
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
                        end
                    end
                end
            end
        end
    end.

%% Validates decided edges, returning `(oks . lifts-m)` where `oks` are `(p join-name new-ref)` rewrites and
%% `lifts-m` maps lifted join ids `b -> (list s renamed-params subst-m var-args sname orig-params)`.
xa_air_opt_jt_valid_loop(Decs, Blocks, Blkidx, DefsM, UsesM, InstUsesM, Cr, Hi, Valtbl, Oks, LiftsM, LiftTgtsM) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> al_cons(Oks, LiftsM);
        false ->
            Dec = al_car(Decs),
            P = al_nth(0, Dec),
            B = al_nth(1, Dec),
            SRef = al_nth(2, Dec),
            SName = xa_air_v_op_arg1(SRef),
            Nargs = xa_air_opt_jt_subst_sargs(xa_air_v_op_arg2(SRef), al_nth(4, Dec), B, DefsM, nil),
            Us = maps:get(B, UsesM, nil),
            Ok = case (Nargs =:= bad) of
                true -> nil;
                false -> case (Us =:= nil orelse Us =:= []) of
                    true -> true;
                    false -> case (Cr =:= nil orelse Cr =:= []) of
                        true -> nil;
                        false -> xa_air_opt_jt_dom_ok_p(
                            B,
                            maps:get(al_nth(3, Dec), Blkidx, nil),
                            maps:get(SName, Blkidx, nil),
                            Us,
                            Cr
                        )
                    end
                end
            end,
            case al_truthy(Ok) of
                true ->
                    xa_air_opt_jt_valid_loop(
                        al_cdr(Decs),
                        Blocks,
                        Blkidx,
                        DefsM,
                        UsesM,
                        InstUsesM,
                        Cr,
                        Hi,
                        Valtbl,
                        al_cons([P, xa_air_blk_name(al_at(Blocks, B)), ['blk-ref', SName, Nargs]], Oks),
                        LiftsM,
                        LiftTgtsM
                    );
                false ->
                    S = case (al_truthy(Hi) andalso
                        (not (Cr =:= nil orelse Cr =:= [])) andalso
                        (Nargs =:= nil orelse Nargs =:= [])) of
                        true -> maps:get(SName, Blkidx, nil);
                        false -> nil
                    end,
                    case ((not (S =:= nil orelse S =:= [])) andalso
                        al_truthy(xa_air_opt_jt_lift_ok_p(P, B, S, SRef, Blocks, Us, InstUsesM, Cr, LiftsM, LiftTgtsM, Valtbl))) of
                        true ->
                            Blk = al_at(Blocks, B),
                            Bparams = xa_air_blk_params(Blk),
                            Pargs = xa_air_opt_jt_sig_args(Bparams, al_nth(4, Dec), nil),
                            case (Pargs =:= nil orelse Pargs =:= []) of
                                true ->
                                    xa_air_opt_jt_valid_loop(
                                        al_cdr(Decs),
                                        Blocks,
                                        Blkidx,
                                        DefsM,
                                        UsesM,
                                        InstUsesM,
                                        Cr,
                                        Hi,
                                        Valtbl,
                                        Oks,
                                        LiftsM,
                                        LiftTgtsM
                                    );
                                false ->
                                    Prev = maps:get(B, LiftsM, nil),
                                    Nlifts = case (not (Prev =:= nil orelse Prev =:= [])) of
                                        true -> LiftsM;
                                        false ->
                                            Rn = xa_air_opt_jt_rename_params(Bparams, ("__jt" ++ al_str(B)), Valtbl, nil, #{}, nil),
                                            al_put(LiftsM, B, [S, al_nth(0, Rn), al_nth(1, Rn), al_nth(2, Rn), SName, Bparams])
                                    end,
                                    Ntgts = case (not (Prev =:= nil orelse Prev =:= [])) of
                                        true -> LiftTgtsM;
                                        false -> al_put(LiftTgtsM, S, B)
                                    end,
                                    xa_air_opt_jt_valid_loop(
                                        al_cdr(Decs),
                                        Blocks,
                                        Blkidx,
                                        DefsM,
                                        UsesM,
                                        InstUsesM,
                                        Cr,
                                        Hi,
                                        Valtbl,
                                        al_cons([P, xa_air_blk_name(Blk), ['blk-ref', SName, Pargs]], Oks),
                                        Nlifts,
                                        Ntgts
                                    )
                            end;
                        false ->
                            xa_air_opt_jt_valid_loop(
                                al_cdr(Decs),
                                Blocks,
                                Blkidx,
                                DefsM,
                                UsesM,
                                InstUsesM,
                                Cr,
                                Hi,
                                Valtbl,
                                Oks,
                                LiftsM,
                                LiftTgtsM
                            )
                    end
            end
    end.

%% Substitutes renamed parameters across all instructions of a lifted join block.
xa_air_opt_jt_subst_insts_vec(Insts, I, N, Sm, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_opt_jt_subst_insts_vec(
                Insts,
                al_wrap((I + 1)),
                N,
                Sm,
                al_cons(xa_air_opt_subst_inst(al_at(Insts, I), Sm), Acc)
            )
    end.

%% Builds `target-id -> orig-params` from `lifts-m` so `xa-air-opt-jt-apply` installs lifted parameters in O(1).
xa_air_opt_jt_lift_tgts_map(Ks, LiftsM, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            Ent = maps:get(al_car(Ks), LiftsM, nil),
            xa_air_opt_jt_lift_tgts_map(al_cdr(Ks), LiftsM, al_put(M, al_nth(0, Ent), al_nth(5, Ent)))
    end.

%% Replaces terminator blk-refs to bypassed joins (assoc list name -> new ref) in one operand list.
xa_air_opt_jt_rewrite_args(Args, Reps, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Hit = case (xa_air_v_op_tag(A) =:= 'blk-ref') of
                true -> xa_air_opt_jt_rep_get(Reps, xa_air_v_op_arg1(A));
                false -> nil
            end,
            xa_air_opt_jt_rewrite_args(
                al_cdr(Args),
                Reps,
                al_cons(case (Hit =:= nil orelse Hit =:= []) of
                    true -> A;
                    false -> Hit
                end, Acc)
            )
    end.

%% Looks up the replacement blk-ref recorded for a bypassed join name in a (name . ref) list.
xa_air_opt_jt_rep_get(Reps, Nm) ->
    case (Reps =:= nil orelse Reps =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Reps)) =:= Nm) of
            true -> al_cdr(al_car(Reps));
            false -> xa_air_opt_jt_rep_get(al_cdr(Reps), Nm)
        end
    end.

%% Groups threading rewrites by predecessor id: p -> assoc list (join-name . new-ref).
xa_air_opt_jt_group(Oks, M) ->
    case (Oks =:= nil orelse Oks =:= []) of
        true -> M;
        false ->
            Ok = al_car(Oks),
            P = al_nth(0, Ok),
            xa_air_opt_jt_group(
                al_cdr(Oks),
                al_put(M, P, al_cons(al_cons(al_nth(1, Ok), al_nth(2, Ok)), maps:get(P, M, nil)))
            )
    end.

%% Applies grouped terminator rewrites and any single-pred lifted parameters to the block vector,
%% rewriting terminator blk-refs before applying `sm` so threaded edges out of a lifted join rename cleanly.
xa_air_opt_jt_apply(Blocks, B, Nb, Grp, LiftsM, LtgtM, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Reps = maps:get(B, Grp, nil),
            Lift = case (LiftsM =:= nil orelse LiftsM =:= []) of
                true -> nil;
                false -> maps:get(B, LiftsM, nil)
            end,
            Lpar = case (LtgtM =:= nil orelse LtgtM =:= []) of
                true -> nil;
                false -> maps:get(B, LtgtM, nil)
            end,
            Nblk = case ((Reps =:= nil orelse Reps =:= []) andalso
                (Lift =:= nil orelse Lift =:= []) andalso
                (Lpar =:= nil orelse Lpar =:= [])) of
                true -> Blk;
                false -> case (not (Lift =:= nil orelse Lift =:= [])) of
                    true -> Nparams = al_nth(1, Lift),
                    Sm = al_nth(2, Lift),
                    Vargs = al_nth(3, Lift),
                    Sname = al_nth(4, Lift),
                    Insts = xa_air_blk_insts(Blk),
                    Ninsts = xa_air_opt_jt_subst_insts_vec(Insts, 0, al_len(Insts), Sm, nil),
                    Term0 = xa_air_blk_term(Blk),
                    Reps1 = al_cons([Sname | ['blk-ref', Sname, Vargs]], Reps),
                    Term1 = xa_air_mk_term(
                        xa_air_term_op(Term0),
                        xa_air_opt_jt_rewrite_args(xa_air_term_args(Term0), Reps1, nil),
                        xa_air_term_src(Term0),
                        xa_air_term_attrs(Term0)
                    ),
                    Nterm = xa_air_opt_subst_term(Term1, Sm),
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        Nparams,
                        Ninsts,
                        Nterm,
                        xa_air_blk_attrs(Blk)
                    );
                    false -> Term = xa_air_blk_term(Blk),
                    Nterm_1 = case (Reps =:= nil orelse Reps =:= []) of
                        true -> Term;
                        false ->
                            xa_air_mk_term(
                                xa_air_term_op(Term),
                                xa_air_opt_jt_rewrite_args(xa_air_term_args(Term), Reps, nil),
                                xa_air_term_src(Term),
                                xa_air_term_attrs(Term)
                            )
                    end,
                    Nparams_1 = case (Lpar =:= nil orelse Lpar =:= []) of
                        true -> xa_air_blk_params(Blk);
                        false -> Lpar
                    end,
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        Nparams_1,
                        xa_air_blk_insts(Blk),
                        Nterm_1,
                        xa_air_blk_attrs(Blk)
                    )
                end
            end,
            xa_air_opt_jt_apply(Blocks, al_wrap((B + 1)), Nb, Grp, LiftsM, LtgtM, al_cons(Nblk, Acc))
    end.

%% Threads every predecessor edge whose target join's branch the GVN dataflow state decides, sending it straight to
%% the known successor; returns the rewritten blocks, or nil when nothing was threaded. AIR-H also bypasses joins
%% whose names are used later (dominance-checked on GVN's unchanged CFG, lifting parameters onto a single-pred target
%% when all outside uses lie under that target).
xa_air_opt_jt(Blocks, Blkidx, Aux, Hi, Valtbl) ->
    ExitM = al_nth(0, Aux),
    Tests = al_nth(1, Aux),
    PredM = al_nth(2, Aux),
    Rr = al_nth(3, Aux),
    Nb = al_len(Blocks),
    Cands = case ((not al_truthy(Hi)) andalso (al_len(Tests) =:= 0)) of
        true -> nil;
        false -> xa_air_opt_jt_find_cands(Blocks, 0, Nb, PredM, al_cdr(Rr), Hi, nil)
    end,
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false ->
            Cst = al_cons(case al_truthy(Hi) of
    true -> xa_air_opt_jt_const_scan(Cands, Blocks, PredM, #{});
    false -> #{}
end, Valtbl),
            Decs = xa_air_opt_jt_decide_cands(Cands, Blocks, ExitM, Tests, PredM, Cst, Hi, Valtbl, nil),
            case (Decs =:= nil orelse Decs =:= []) of
                true -> nil;
                false ->
                    DefsM = xa_air_opt_jt_defs_map(Decs, Blocks, #{}),
                    RpoOk = ((not al_truthy(al_nth(4, Aux))) andalso (is_list(Rr) andalso Rr =/= [])),
                    MinRpo = case (al_truthy(RpoOk) andalso (al_len(DefsM) > 0)) of
                        true -> al_wrap((xa_air_opt_jt_min_rpo(Decs, al_cdr(Rr), Nb) + 1));
                        false -> 0
                    end,
                    UsesM = case (al_len(DefsM) =:= 0) of
                        true -> DefsM;
                        false -> case al_truthy(RpoOk) of
                            true -> xa_air_opt_jt_use_rpo(al_car(Rr), MinRpo, Blocks, DefsM, #{});
                            false -> xa_air_opt_jt_use_blocks(Blocks, 0, Nb, DefsM, #{})
                        end
                    end,
                    NeedDom = case al_truthy(Hi) of
                        true ->
                            case al_truthy(RpoOk) of true -> xa_air_opt_jt_need_dom_p(Decs, UsesM); false -> nil end;
                        false -> nil
                    end,
                    Idom = case al_truthy(NeedDom) of
                        true -> xa_air_opt_jt_idom(al_car(Rr), PredM, al_cdr(Rr), #{}, 6);
                        false -> nil
                    end,
                    Cr = case (Idom =:= nil orelse Idom =:= []) of
                        true -> nil;
                        false -> al_cons(Idom, PredM)
                    end,
                    IdefsM = case (Cr =:= nil orelse Cr =:= []) of
                        true -> #{};
                        false -> xa_air_opt_jt_inst_defs_map(Decs, Blocks, #{})
                    end,
                    IusesM = case (al_len(IdefsM) =:= 0) of
                        true -> IdefsM;
                        false -> case al_truthy(RpoOk) of
                            true -> xa_air_opt_jt_use_rpo(al_car(Rr), MinRpo, Blocks, IdefsM, #{});
                            false -> xa_air_opt_jt_use_blocks(Blocks, 0, Nb, IdefsM, #{})
                        end
                    end,
                    Vr = xa_air_opt_jt_valid_loop(Decs, Blocks, Blkidx, DefsM, UsesM, IusesM, Cr, Hi, Valtbl, nil, #{}, #{}),
                    Oks = al_car(Vr),
                    LiftsM = al_cdr(Vr),
                    case (Oks =:= nil orelse Oks =:= []) of
                        true -> nil;
                        false ->
                            HasLifts = (al_len(LiftsM) > 0),
                            LtgtM = case al_truthy(HasLifts) of
                                true -> xa_air_opt_jt_lift_tgts_map(maps:keys(LiftsM), LiftsM, #{});
                                false -> nil
                            end,
                            xa_air_opt_jt_apply(
                                Blocks,
                                0,
                                Nb,
                                xa_air_opt_jt_group(Oks, #{}),
                                case al_truthy(HasLifts) of
                                    true -> LiftsM;
                                    false -> nil
                                end,
                                LtgtM,
                                nil
                            )
                    end
            end
    end.

%% Pure read-only AIR-H opcodes eligible for first-instruction Partial Redundancy Elimination across a join.
xa_air_opt_h_pre_op_p(Op) ->
    ((Op =:= "h.str.byte") orelse
        (Op =:= "h.str.len") orelse
        (Op =:= "h.vec.len") orelse
        (Op =:= "h.car") orelse
        (Op =:= "h.cdr")).

%% Classifies every predecessor of candidate join `s` into HIT `(p . (pref . vhit))` or MISS `(p . (pref . iargs))`.
%% Returns `(hits . misses)` or nil if any predecessor cannot be safely rewritten.
xa_air_opt_h_pre_classify(Preds, Sname, Sparams, Npar, Op, Iargs0, Dty, F0, Attrs, Blocks, ExitM, Valtbl, Hits, Misses) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> al_cons(Hits, Misses);
        false ->
            P = al_car(Preds),
            St = maps:get(P, ExitM, nil),
            Pref = case (St =:= nil orelse St =:= []) of
                true -> nil;
                false -> xa_air_opt_jt_edge_ref(al_at(Blocks, P), Sname)
            end,
            case (Pref =:= nil orelse Pref =:= []) of
                true -> nil;
                false ->
                    Pargs = xa_air_v_op_arg2(Pref),
                    case (not (xa_list_len(Pargs) =:= Npar)) of
                        true -> nil;
                        false ->
                            Sig = xa_air_opt_jt_bind_params(Sparams, Pargs, nil),
                            Iargs = xa_air_opt_jt_subst_args(Iargs0, Sig),
                            Key = xa_air_opt_gvn_key(Op, Iargs, Attrs, true, Valtbl),
                            Hit = case (Key =:= nil orelse Key =:= []) of
                                true -> nil;
                                false -> maps:get(Key, al_at(al_car(St), 0), nil)
                            end,
                            case ((is_list(Hit) andalso Hit =/= []) andalso
                                al_truthy(xa_air_type_eq_p(Dty, al_nth(1, Hit))) andalso
                                ((F0 =:= nil orelse F0 =:= []) orelse (F0 =:= al_nth(2, Hit)))) of
                                true ->
                                    xa_air_opt_h_pre_classify(
                                        al_cdr(Preds),
                                        Sname,
                                        Sparams,
                                        Npar,
                                        Op,
                                        Iargs0,
                                        Dty,
                                        F0,
                                        Attrs,
                                        Blocks,
                                        ExitM,
                                        Valtbl,
                                        al_cons([P, Pref, al_car(Hit)], Hits),
                                        Misses
                                    );
                                false ->
                                    xa_air_opt_h_pre_classify(
                                        al_cdr(Preds),
                                        Sname,
                                        Sparams,
                                        Npar,
                                        Op,
                                        Iargs0,
                                        Dty,
                                        F0,
                                        Attrs,
                                        Blocks,
                                        ExitM,
                                        Valtbl,
                                        Hits,
                                        al_cons([P, Pref, Iargs], Misses)
                                    )
                            end
                    end
            end
    end.

%% Checks that no predecessor in `preds` is the PRE split block `s` itself or was already touched by an
%% earlier insertion, which is what makes inserting into every missing predecessor safe.
xa_air_opt_h_pre_preds_ok_p(Preds, S, Touched) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> true;
        false -> case ((al_car(Preds) =:= S) orelse maps:is_key(al_car(Preds), Touched)) of
            true -> nil;
            false -> xa_air_opt_h_pre_preds_ok_p(al_cdr(Preds), S, Touched)
        end
    end.

%% Marks every predecessor id in `preds` in `touched`.
xa_air_opt_h_pre_mark(Preds, Touched) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Touched;
        false -> xa_air_opt_h_pre_mark(al_cdr(Preds), al_put(Touched, al_car(Preds), true))
    end.

%% Slices instructions `i..n` of `insts` into a fresh vector (dropping instruction 0 after PRE).
xa_air_opt_h_pre_drop0(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> xa_air_opt_h_pre_drop0(Insts, al_wrap((I + 1)), N, al_cons(al_at(Insts, I), Acc))
    end.

%% Records terminator rewrites for every HIT predecessor of a PRE join (appending `(var vhit)` to the edge args).
xa_air_opt_h_pre_hit_reps(Hits, Sname, Grp) ->
    case (Hits =:= nil orelse Hits =:= []) of
        true -> Grp;
        false ->
            H = al_car(Hits),
            Ph = al_nth(0, H),
            Nargs = xa_append_fast(xa_air_v_op_arg2(al_nth(1, H)), [[var, al_nth(2, H)]]),
            Nref = ['blk-ref', Sname, Nargs],
            xa_air_opt_h_pre_hit_reps(
                al_cdr(Hits),
                Sname,
                al_put(Grp, Ph, al_cons(al_cons(Sname, Nref), maps:get(Ph, Grp, nil)))
            )
    end.

%% Scans joins `b..nb` for first-instruction read-only PRE candidates with >= 1 HIT pred and exactly 1 MISS pred.
xa_air_opt_h_pre_scan(Blocks, B, Nb, Blkidx, Valtbl, PredM, ExitM, Touched, Grp, ModS, NewBlks, NextId) ->
    case (B >= Nb) of
        true -> [Grp, ModS, lists:reverse(NewBlks)];
        false ->
            Blk = al_at(Blocks, B),
            Sparams = xa_air_blk_params(Blk),
            Insts = xa_air_blk_insts(Blk),
            Sattrs = xa_air_blk_attrs(Blk),
            Preds = case ((B > 0) andalso
                (is_list(Sparams) andalso Sparams =/= []) andalso
                (al_len(Insts) > 0) andalso
                (not maps:is_key(B, Touched)) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Sattrs, "handler"))) andalso
                (not al_truthy(xa_air_opt_tags_has_p(Sattrs, "loop-header")))) of
                true -> maps:get(B, PredM, nil);
                false -> nil
            end,
            case (not ((is_list(Preds) andalso Preds =/= []) andalso
                al_pairp(al_cdr(Preds)) andalso
                al_truthy(xa_air_opt_h_pre_preds_ok_p(Preds, B, Touched)))) of
                true ->
                    xa_air_opt_h_pre_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Valtbl,
                        PredM,
                        ExitM,
                        Touched,
                        Grp,
                        ModS,
                        NewBlks,
                        NextId
                    );
                false ->
                    Ins0 = al_at(Insts, 0),
                    Op0 = xa_air_inst_op(Ins0),
                    Op = case is_list(Op0) of
                        true -> Op0;
                        false -> al_str(Op0)
                    end,
                    Dsts = xa_air_inst_dsts(Ins0),
                    F0 = xa_air_inst_facts(Ins0),
                    Attrs = xa_air_inst_attrs(Ins0),
                    Iargs0 = xa_air_inst_args(Ins0),
                    SigChk = xa_air_opt_jt_bind_params(Sparams, Sparams, nil),
                    case (not ((is_list(Dsts) andalso Dsts =/= []) andalso
                        al_null(al_cdr(Dsts)) andalso
                        al_truthy(xa_air_opt_h_pre_op_p(Op)) andalso
                        al_truthy(xa_air_opt_jt_args_bound_p(Iargs0, SigChk)) andalso
                        ((F0 =:= nil orelse F0 =:= []) orelse
                            (not (al_truthy(xa_air_opt_tags_has_p(F0, "unique")) orelse
                                al_truthy(xa_air_opt_tags_has_p(F0, "young"))))) andalso
                        (not al_truthy(xa_air_opt_gvn_special_attrs_p(Attrs))))) of
                        true ->
                            xa_air_opt_h_pre_scan(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                Valtbl,
                                PredM,
                                ExitM,
                                Touched,
                                Grp,
                                ModS,
                                NewBlks,
                                NextId
                            );
                        false ->
                            Dst0 = al_car(Dsts),
                            D0 = xa_air_v_dst_name(Dst0),
                            Dty = xa_air_v_dst_type(Dst0),
                            Sname = xa_air_blk_name(Blk),
                            Cls = xa_air_opt_h_pre_classify(
                                Preds,
                                Sname,
                                Sparams,
                                xa_list_len(Sparams),
                                Op,
                                Iargs0,
                                Dty,
                                F0,
                                Attrs,
                                Blocks,
                                ExitM,
                                Valtbl,
                                nil,
                                nil
                            ),
                            case ((Cls =:= nil orelse Cls =:= []) orelse
                                al_null(al_car(Cls)) orelse
                                al_null(al_cdr(Cls)) orelse
                                (not al_null(al_cdr(al_cdr(Cls))))) of
                                true ->
                                    xa_air_opt_h_pre_scan(
                                        Blocks,
                                        al_wrap((B + 1)),
                                        Nb,
                                        Blkidx,
                                        Valtbl,
                                        PredM,
                                        ExitM,
                                        Touched,
                                        Grp,
                                        ModS,
                                        NewBlks,
                                        NextId
                                    );
                                false ->
                                    Hits = al_car(Cls),
                                    Miss = al_car(al_cdr(Cls)),
                                    Pm = al_nth(0, Miss),
                                    PmRef = al_nth(1, Miss),
                                    PmIargs = al_nth(2, Miss),
                                    PreName = ("__pre_" ++ al_str(B) ++ "_" ++ al_str(Pm)),
                                    Nd0 = (D0 ++ "__pre_" ++ al_str(Pm)),
                                    case (maps:is_key(PreName, Blkidx) orelse (not al_null(xa_air_v_val_entry(Nd0, Valtbl)))) of
                                        true ->
                                            xa_air_opt_h_pre_scan(
                                                Blocks,
                                                al_wrap((B + 1)),
                                                Nb,
                                                Blkidx,
                                                Valtbl,
                                                PredM,
                                                ExitM,
                                                Touched,
                                                Grp,
                                                ModS,
                                                NewBlks,
                                                NextId
                                            );
                                        false ->
                                            PreIns = xa_air_mk_inst([[Nd0, Dty]], Op, PmIargs, F0, xa_air_inst_src(Ins0), Attrs),
                                            PreArgs = xa_append_fast(xa_air_v_op_arg2(PmRef), [[var, Nd0]]),
                                            PreTerm = xa_air_mk_term("jump", [['blk-ref', Sname, PreArgs]], xa_air_inst_src(Ins0), nil),
                                            PreBlk = xa_air_mk_blk(NextId, PreName, nil, al_vec([PreIns]), PreTerm, nil),
                                            NewPar = case (F0 =:= nil orelse F0 =:= []) of
                                                true -> [D0, Dty];
                                                false -> [D0, Dty, F0]
                                            end,
                                            SNblk = xa_air_mk_blk(
                                                xa_air_blk_id(Blk),
                                                Sname,
                                                xa_append_fast(Sparams, [NewPar]),
                                                xa_air_opt_h_pre_drop0(Insts, 1, al_len(Insts), nil),
                                                xa_air_blk_term(Blk),
                                                Sattrs
                                            ),
                                            Grp1 = xa_air_opt_h_pre_hit_reps(Hits, Sname, Grp),
                                            Grp2 = al_put(Grp1, Pm, al_cons([Sname | ['blk-ref', PreName, nil]], maps:get(Pm, Grp1, nil))),
                                            Touched1 = xa_air_opt_h_pre_mark(Preds, al_put(Touched, B, true)),
                                            xa_air_opt_h_pre_scan(
                                                Blocks,
                                                al_wrap((B + 1)),
                                                Nb,
                                                Blkidx,
                                                Valtbl,
                                                PredM,
                                                ExitM,
                                                Touched1,
                                                Grp2,
                                                al_put(ModS, B, SNblk),
                                                al_cons(PreBlk, NewBlks),
                                                al_wrap((NextId + 1))
                                            )
                                    end
                            end
                    end
            end
    end.

%% Rebuilds the block vector with PRE terminator rewrites, updated joins, and appended edge-split blocks.
xa_air_opt_h_pre_apply(Blocks, B, Nb, Grp, ModS, NewBlks, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(xa_append_fast(lists:reverse(Acc), NewBlks));
        false ->
            Mblk = maps:get(B, ModS, nil),
            Blk = case (Mblk =:= nil orelse Mblk =:= []) of
                true -> al_at(Blocks, B);
                false -> Mblk
            end,
            Reps = maps:get(B, Grp, nil),
            Nblk = case (Reps =:= nil orelse Reps =:= []) of
                true -> Blk;
                false ->
                    Term = xa_air_blk_term(Blk),
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        xa_air_blk_insts(Blk),
                        xa_air_mk_term(
                            xa_air_term_op(Term),
                            xa_air_opt_jt_rewrite_args(xa_air_term_args(Term), Reps, nil),
                            xa_air_term_src(Term),
                            xa_air_term_attrs(Term)
                        ),
                        xa_air_blk_attrs(Blk)
                    )
            end,
            xa_air_opt_h_pre_apply(Blocks, al_wrap((B + 1)), Nb, Grp, ModS, NewBlks, al_cons(Nblk, Acc))
    end.

%% Runs a fresh GVN pass after AIR-H jump threading and hoists partially redundant first-instruction
%% immutable reads (`h.str.byte`/`h.str.len`/`h.vec.len`/`h.car`/`h.cdr`) off hot paths via single-edge splits.
xa_air_opt_h_pre_after_jt(Blocks, Blkidx, Valtbl, HasHnd) ->
    G = xa_air_opt_gvn_opt_aux(Blocks, Blkidx, nil, true, Valtbl, HasHnd, true),
    Gb = al_nth(0, G),
    Aux = al_nth(4, G),
    case (Aux =:= nil orelse Aux =:= []) of
        true -> al_cons(Gb, al_nth(1, G));
        false ->
            Nb = al_len(Gb),
            Pr = xa_air_opt_h_pre_scan(
                Gb,
                0,
                Nb,
                Blkidx,
                Valtbl,
                al_nth(2, Aux),
                al_nth(0, Aux),
                #{},
                #{},
                #{},
                nil,
                Nb
            ),
            case al_null(al_nth(2, Pr)) of
                true -> al_cons(Gb, al_nth(1, G));
                false -> al_cons(xa_air_opt_h_pre_apply(Gb, 0, Nb, al_nth(0, Pr), al_nth(1, Pr), al_nth(2, Pr), nil), true)
            end
    end.

%% GVN followed by one jump-threading pass over its dataflow facts; returns (blocks changed cfg-changed rpo-pair) like
%% xa-air-opt-gvn-opt, with no RPO once edges were threaded. AIR-H reports the CFG change; AIR-L reports only GVN's
%% own, so its callers skip re-running jump-thread cleanup (which finds nothing new there) yet still re-walk for pruning.
xa_air_opt_gvn_jt(Blocks, Blkidx, RrOpt, Hi, Valtbl, HasHnd, ScanBodyP) ->
    G = xa_air_opt_gvn_opt_aux(Blocks, Blkidx, RrOpt, Hi, Valtbl, HasHnd, ScanBodyP),
    Gb = al_nth(0, G),
    Aux = al_nth(4, G),
    Jb = case (Aux =:= nil orelse Aux =:= []) of
        true -> nil;
        false -> xa_air_opt_jt(Gb, Blkidx, Aux, Hi, Valtbl)
    end,
    case (Jb =:= nil orelse Jb =:= []) of
        true -> [Gb, al_nth(1, G), al_nth(2, G), al_nth(3, G)];
        false -> case al_truthy(Hi) of
            true -> [Jb, true, true, nil];
            false -> [Jb, true, al_nth(2, G), nil]
        end
    end.

%% Runs availability-driven GVN and branch folding; returns (blocks changed cfg-changed rpo-pair).
xa_air_opt_gvn(Blocks, Blkidx, RrOpt, Hi, Valtbl) ->
    Nb = al_len(Blocks),
    xa_air_opt_gvn_opt(
        Blocks,
        Blkidx,
        RrOpt,
        Hi,
        Valtbl,
        case (Nb =< 1) of
            true -> nil;
            false -> xa_air_opt_has_handler_p(Blocks, 0, Nb)
        end,
        true
    ).

%% Records every incoming blk-ref edge count, and edge arguments only for blocks that declare block parameters.
xa_air_opt_l_sc_add_edges_ops(Args, Blocks, Blkidx, InEdgesM, InCntM) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(InEdgesM, InCntM);
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            Bref = case (Tag =:= 'blk-ref') of
                true -> A;
                false -> case ((Tag =:= 'sw-arm') andalso al_pairp(al_nth(2, A)) andalso (al_car(al_nth(2, A)) =:= 'blk-ref')) of
                    true -> al_nth(2, A);
                    false -> nil
                end
            end,
            Tid = case (Bref =:= nil orelse Bref =:= []) of
                true -> nil;
                false -> maps:get(al_nth(1, Bref), Blkidx, nil)
            end,
            case (Tid =:= nil orelse Tid =:= []) of
                true -> xa_air_opt_l_sc_add_edges_ops(al_cdr(Args), Blocks, Blkidx, InEdgesM, InCntM);
                false ->
                    PrevC = maps:get(Tid, InCntM, nil),
                    Nc = case (PrevC =:= nil orelse PrevC =:= []) of
                        true -> 1;
                        false -> al_wrap((PrevC + 1))
                    end,
                    Ne = case al_pairp(xa_air_blk_params(al_at(Blocks, Tid))) of
                        true -> al_put(InEdgesM, Tid, al_cons(al_nth(2, Bref), maps:get(Tid, InEdgesM, nil)));
                        false -> InEdgesM
                    end,
                    xa_air_opt_l_sc_add_edges_ops(al_cdr(Args), Blocks, Blkidx, Ne, al_put(InCntM, Tid, Nc))
            end
    end.

%% Marks abnormal targets from h.catch.enter or h.case instructions and flags blocks containing h.catch.enter.
xa_air_opt_l_sc_scan_body_insts(Insts, I, N, B, Blkidx, AbnormalM, HasCeM) ->
    case (I >= N) of
        true -> al_cons(AbnormalM, HasCeM);
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= "h.catch.enter") orelse (Op =:= 'h.catch.enter')) of
                true -> xa_air_opt_l_sc_scan_body_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    B,
                    Blkidx,
                    xa_air_opt_gvn_abnormal_args(xa_air_inst_args(Ins), Blkidx, AbnormalM),
                    al_put(HasCeM, B, true)
                );
                false -> case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                    true -> xa_air_opt_l_sc_scan_body_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        B,
                        Blkidx,
                        xa_air_opt_gvn_abnormal_args(xa_air_inst_args(Ins), Blkidx, AbnormalM),
                        HasCeM
                    );
                    false -> xa_air_opt_l_sc_scan_body_insts(Insts, al_wrap((I + 1)), N, B, Blkidx, AbnormalM, HasCeM)
                end
            end
    end.

%% Scans reachable blocks in RPO to collect exact incoming edge lists/counts and abnormal/catch metadata.
xa_air_opt_l_sc_scan_rpo(Rpo, Blocks, Blkidx, ScanBodyP, InEdgesM, InCntM, AbnormalM, HasCeM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [InEdgesM, InCntM, AbnormalM, HasCeM];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Er = case (Term =:= nil orelse Term =:= []) of
                true -> al_cons(InEdgesM, InCntM);
                false -> xa_air_opt_l_sc_add_edges_ops(xa_air_term_args(Term), Blocks, Blkidx, InEdgesM, InCntM)
            end,
            Br = case al_truthy(ScanBodyP) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    xa_air_opt_l_sc_scan_body_insts(Insts, 0, al_len(Insts), B, Blkidx, AbnormalM, HasCeM);
                false -> al_cons(AbnormalM, HasCeM)
            end,
            xa_air_opt_l_sc_scan_rpo(
                al_cdr(Rpo),
                Blocks,
                Blkidx,
                ScanBodyP,
                al_car(Er),
                al_cdr(Er),
                al_car(Br),
                al_cdr(Br)
            )
    end.

%% Checks whether a single fact on a block parameter is safely preserved when substituted with `rep-facts` at AIR-L:
%% `"fix"` is always safe to drop; `("kind" K)` and `("tag" T)` require the exact fact on `rep-facts` (needed by atomic
%% and offset-checked ops); all other facts (ownership, immutability, range, len-of, noescape, unknown) stay protected.
xa_air_opt_l_sc_fact_compat_p(F, RepFacts) ->
    case (F =:= "fix") of
        true -> true;
        false -> case ((is_list(F) andalso F =/= []) andalso ((al_car(F) =:= "kind") orelse (al_car(F) =:= "tag"))) of
            true -> xa_air_opt_list_has_eq_p(RepFacts, F);
            false -> nil
        end
    end.

%% Checks whether every fact in `facts` is preserved by `rep-facts` during AIR-L block-parameter elimination.
xa_air_opt_l_sc_facts_compat_p(Facts, RepFacts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> true;
        false -> case (not al_truthy(xa_air_opt_l_sc_fact_compat_p(al_car(Facts), RepFacts))) of
            true -> nil;
            false -> xa_air_opt_l_sc_facts_compat_p(al_cdr(Facts), RepFacts)
        end
    end.

%% Checks whether a single fact is an AIR-L candidate (safe to inspect against `rep-facts`).
xa_air_opt_l_sc_droppable_fact_p(F) ->
    ((F =:= "fix") orelse
        ((is_list(F) andalso F =/= []) andalso ((al_car(F) =:= "kind") orelse (al_car(F) =:= "tag")))).

%% Checks whether a fact list carries any ownership, immutability, range, len-of, noescape, or unknown fact
%% that is not guaranteed to be preserved when replacing a block parameter at AIR-L.
xa_air_opt_l_sc_protected_fact_p(Facts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (not al_truthy(xa_air_opt_l_sc_droppable_fact_p(al_car(Facts)))) of
            true -> true;
            false -> xa_air_opt_l_sc_protected_fact_p(al_cdr(Facts))
        end
    end.

%% Builds a membership set of a block's formal parameter names to prevent simultaneous-param substitution cycles.
xa_air_opt_l_sc_bparam_set(Bparams, Acc) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> Acc;
        false -> xa_air_opt_l_sc_bparam_set(al_cdr(Bparams), al_put(Acc, xa_air_v_param_name(al_car(Bparams)), true))
    end.

%% Checks whether every incoming edge slot j passes either self (pname) or a single agreeing 'var name; returns rep or nil.
xa_air_opt_l_sc_check_param(Edges, J, Pname, Rep) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> Rep;
        false ->
            Arg = al_nth(J, al_car(Edges)),
            case (not (xa_air_v_op_tag(Arg) =:= var)) of
                true -> nil;
                false ->
                    Aname = xa_air_v_op_arg1(Arg),
                    case (Aname =:= Pname) of
                        true -> xa_air_opt_l_sc_check_param(al_cdr(Edges), J, Pname, Rep);
                        false -> case (Rep =:= nil orelse Rep =:= []) of
                            true -> xa_air_opt_l_sc_check_param(al_cdr(Edges), J, Pname, Aname);
                            false -> case (Rep =:= Aname) of
                                true -> xa_air_opt_l_sc_check_param(al_cdr(Edges), J, Pname, Rep);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Inspects one block's parameters for trivial single-pred or loop-invariant SSA definitions; returns (kept mask subst any-drop).
%% Path-compresses rep through subst so long trivial chains always resolve in 1 hop, and rejects immutable/const/unique/young reps.
xa_air_opt_l_sc_params_loop(Bparams, J, Edges, BpSet, BRpo, RpoNum, Valtbl, OrigBlocks, KeptAcc, MaskAcc, Subst, AnyDrop) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> [lists:reverse(KeptAcc), lists:reverse(MaskAcc), Subst, AnyDrop];
        false ->
            P = al_car(Bparams),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Pfacts = xa_air_v_param_facts(P),
            Vfacts = xa_air_v_val_facts(Pname, Valtbl),
            Rep = case (al_truthy(xa_air_opt_l_sc_protected_fact_p(Pfacts)) orelse
                al_truthy(xa_air_opt_l_sc_protected_fact_p(Vfacts))) of
                true -> nil;
                false -> xa_air_opt_l_sc_check_param(Edges, J, Pname, nil)
            end,
            RootOp = case ((not (Rep =:= nil orelse Rep =:= [])) andalso (not maps:is_key(Rep, BpSet))) of
                true -> xa_air_opt_subst_resolve([var, Rep], Subst, 0);
                false -> nil
            end,
            RootNm = case ((is_list(RootOp) andalso RootOp =/= []) andalso (al_car(RootOp) =:= var)) of
                true -> al_car(al_cdr(RootOp));
                false -> nil
            end,
            Ve = case ((not (RootNm =:= nil orelse RootNm =:= [])) andalso (not maps:is_key(RootNm, BpSet))) of
                true -> maps:get(RootNm, Valtbl, nil);
                false -> nil
            end,
            DefRpo = case (Ve =:= nil orelse Ve =:= []) of
                true -> nil;
                false -> xa_air_opt_rn_get(RpoNum, al_nth(3, Ve))
            end,
            Ok = case (not (Ve =:= nil orelse Ve =:= [])) of
                true ->
                    case (not (DefRpo =:= nil orelse DefRpo =:= [])) of
                        true ->
                            case (DefRpo < BRpo) of
                                true ->
                                    case al_truthy(xa_air_type_eq_p(Pty, al_nth(1, Ve))) of
                                        true ->
                                            case al_truthy(xa_air_opt_l_sc_facts_compat_p(Pfacts, al_nth(2, Ve))) of
                                                true ->
                                                    case al_truthy(xa_air_opt_l_sc_facts_compat_p(Vfacts, al_nth(2, Ve))) of
                                                        true ->
                                                            ((not al_truthy(xa_air_opt_tags_has_p(al_nth(2, Ve), "unique"))) andalso
                                                                (not al_truthy(xa_air_opt_tags_has_p(al_nth(2, Ve), "young"))) andalso
                                                                (not al_truthy(xa_air_v_val_immutable_p(RootNm, Valtbl, OrigBlocks))));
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
            case al_truthy(Ok) of
                true ->
                    xa_air_opt_l_sc_params_loop(
                        al_cdr(Bparams),
                        al_wrap((J + 1)),
                        Edges,
                        BpSet,
                        BRpo,
                        RpoNum,
                        Valtbl,
                        OrigBlocks,
                        KeptAcc,
                        al_cons(nil, MaskAcc),
                        al_put(Subst, Pname, RootOp),
                        true
                    );
                false ->
                    xa_air_opt_l_sc_params_loop(
                        al_cdr(Bparams),
                        al_wrap((J + 1)),
                        Edges,
                        BpSet,
                        BRpo,
                        RpoNum,
                        Valtbl,
                        OrigBlocks,
                        al_cons(P, KeptAcc),
                        al_cons(true, MaskAcc),
                        Subst,
                        AnyDrop
                    )
            end
    end.

%% Collects all trivial and loop-invariant block parameters across reachable non-entry, non-handler blocks.
xa_air_opt_l_sc_find_elim(Rpo, Blocks, OrigBlocks, InEdgesM, AbnormalM, RpoNum, Valtbl, DropM, NewBpM, Subst) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [DropM, NewBpM, Subst];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Bparams = xa_air_blk_params(Blk),
            case ((B =:= 0) orelse
                (Bparams =:= nil orelse Bparams =:= []) orelse
                maps:is_key(B, AbnormalM) orelse
                al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler"))) of
                true ->
                    xa_air_opt_l_sc_find_elim(
                        al_cdr(Rpo),
                        Blocks,
                        OrigBlocks,
                        InEdgesM,
                        AbnormalM,
                        RpoNum,
                        Valtbl,
                        DropM,
                        NewBpM,
                        Subst
                    );
                false ->
                    Edges = maps:get(B, InEdgesM, nil),
                    case (Edges =:= nil orelse Edges =:= []) of
                        true ->
                            xa_air_opt_l_sc_find_elim(
                                al_cdr(Rpo),
                                Blocks,
                                OrigBlocks,
                                InEdgesM,
                                AbnormalM,
                                RpoNum,
                                Valtbl,
                                DropM,
                                NewBpM,
                                Subst
                            );
                        false ->
                            BpSet = xa_air_opt_l_sc_bparam_set(Bparams, #{}),
                            Pr = xa_air_opt_l_sc_params_loop(
                                Bparams,
                                0,
                                Edges,
                                BpSet,
                                xa_air_opt_rn_get(RpoNum, B),
                                RpoNum,
                                Valtbl,
                                OrigBlocks,
                                nil,
                                nil,
                                Subst,
                                nil
                            ),
                            case al_null(al_nth(3, Pr)) of
                                true ->
                                    xa_air_opt_l_sc_find_elim(
                                        al_cdr(Rpo),
                                        Blocks,
                                        OrigBlocks,
                                        InEdgesM,
                                        AbnormalM,
                                        RpoNum,
                                        Valtbl,
                                        DropM,
                                        NewBpM,
                                        Subst
                                    );
                                false ->
                                    xa_air_opt_l_sc_find_elim(
                                        al_cdr(Rpo),
                                        Blocks,
                                        OrigBlocks,
                                        InEdgesM,
                                        AbnormalM,
                                        RpoNum,
                                        Valtbl,
                                        al_put(DropM, xa_air_blk_name(Blk), al_nth(1, Pr)),
                                        al_put(NewBpM, B, al_nth(0, Pr)),
                                        al_nth(2, Pr)
                                    )
                            end
                    end
            end
    end.

%% Filters a block-reference argument list according to a boolean keep-mask.
xa_air_opt_l_sc_filter_mask(Args, Mask, Acc) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Mask =:= nil orelse Mask =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_l_sc_filter_mask(
                al_cdr(Args),
                al_cdr(Mask),
                case al_truthy(al_car(Mask)) of
                    true -> al_cons(al_car(Args), Acc);
                    false -> Acc
                end
            )
    end.

%% Strips eliminated parameter slots from a single 'blk-ref operand without self-recursion.
xa_air_opt_l_sc_strip_blkref(Opnd, DropM) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'blk-ref')) of
        true ->
            Mask = maps:get(al_nth(1, Opnd), DropM, nil),
            case (Mask =:= nil orelse Mask =:= []) of
                true -> Opnd;
                false -> ['blk-ref', al_nth(1, Opnd), xa_air_opt_l_sc_filter_mask(al_nth(2, Opnd), Mask, nil)]
            end;
        false -> Opnd
    end.

%% Strips eliminated parameter slots from a single 'blk-ref or 'sw-arm operand.
xa_air_opt_l_sc_strip_op(Opnd, DropM) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> Opnd;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'blk-ref') of
                true -> xa_air_opt_l_sc_strip_blkref(Opnd, DropM);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, Opnd),
                    Nbref = xa_air_opt_l_sc_strip_blkref(Bref, DropM),
                    case (Nbref =:= Bref) of
                        true -> Opnd;
                        false -> ['sw-arm', al_nth(1, Opnd), Nbref]
                    end;
                    false -> Opnd
                end
            end
    end.

%% Strips eliminated parameter slots across a terminator's operand list, preserving identity when unchanged.
xa_air_opt_l_sc_strip_ops(Ops, DropM, Acc, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            O0 = al_car(Ops),
            O1 = xa_air_opt_l_sc_strip_op(O0, DropM),
            xa_air_opt_l_sc_strip_ops(
                al_cdr(Ops),
                DropM,
                al_cons(O1, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (O0 =:= O1)) end
            )
    end.

%% Rewrites a terminator's blk-ref argument lists to match stripped target block parameters.
xa_air_opt_l_sc_strip_term(Term, DropM) ->
    case ((Term =:= nil orelse Term =:= []) orelse (al_len(DropM) =:= 0)) of
        true -> Term;
        false ->
            Args = xa_air_term_args(Term),
            Nargs = xa_air_opt_l_sc_strip_ops(Args, DropM, nil, nil),
            case (Nargs =:= nil orelse Nargs =:= []) of
                true -> Term;
                false -> xa_air_mk_term(xa_air_term_op(Term), Nargs, xa_air_term_src(Term), xa_air_term_attrs(Term))
            end
    end.

%% Applies eliminated block params, stripped edge args, and transitive substitutions across reachable blocks.
xa_air_opt_l_sc_apply_rpo(Rpo, Blocks, DropM, NewBpM, Subst, BlksM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> BlksM;
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            HasNbp = maps:is_key(B, NewBpM),
            Bp1 = case al_truthy(HasNbp) of
                true -> maps:get(B, NewBpM, nil);
                false -> xa_air_blk_params(Blk)
            end,
            Insts0 = xa_air_blk_insts(Blk),
            Insts1 = xa_air_opt_subst_insts_if_changed(Insts0, 0, al_len(Insts0), Subst),
            Term0 = xa_air_blk_term(Blk),
            Term1 = xa_air_opt_l_sc_strip_term(Term0, DropM),
            Term2 = xa_air_opt_subst_term(Term1, Subst),
            NblksM = case (al_truthy(HasNbp) orelse (not (Insts1 =:= Insts0)) orelse (not (Term2 =:= Term0))) of
                true -> al_put(BlksM, B, xa_air_mk_blk(B, xa_air_blk_name(Blk), Bp1, Insts1, Term2, xa_air_blk_attrs(Blk)));
                false -> BlksM
            end,
            xa_air_opt_l_sc_apply_rpo(al_cdr(Rpo), Blocks, DropM, NewBpM, Subst, NblksM)
    end.

%% Looks up a block's latest version from an edit overlay map or falls back to the original block vector.
xa_air_opt_l_sc_blk_at(B, Blocks, BlksM) ->
    Eb = maps:get(B, BlksM, nil),
    case (Eb =:= nil orelse Eb =:= []) of
        true -> al_at(Blocks, B);
        false -> Eb
    end.

%% Checks whether target block tblk has compatible attributes for merging into a predecessor with cold flag cur-cold.
xa_air_opt_l_sc_merge_attrs_ok_p(Tattrs, CurCold) ->
    case (Tattrs =:= nil orelse Tattrs =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(CurCold) of
                true ->
                    case (is_list(Tattrs) andalso Tattrs =/= []) of
                        true ->
                            case al_null(al_cdr(Tattrs)) of true -> xa_air_opt_tags_has_p(Tattrs, "cold"); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Checks whether a block's first instruction is a pinned op (such as h.refine) that must stay in the leading prefix.
xa_air_opt_l_sc_starts_pinned_p(Insts) ->
    case (al_len(Insts) =< 0) of
        true -> nil;
        false ->
            Op = xa_air_inst_op(al_at(Insts, 0)),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Info = xa_air_op_info(Opstr),
            ((not (Info =:= nil orelse Info =:= [])) andalso (not ((al_nth(5, Info) band 4) =:= 0)))
    end.

%% Checks if a terminator is a parameterless unconditional jump and returns its target block ID, or nil.
xa_air_opt_l_sc_jump_target_id(Term, Blkidx) ->
    case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "jump")) of
        true ->
            Targs = xa_air_term_args(Term),
            case ((is_list(Targs) andalso Targs =/= []) andalso
                al_null(al_cdr(Targs)) andalso
                (xa_air_v_op_tag(al_car(Targs)) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(al_car(Targs)))) of
                true -> maps:get(xa_air_v_op_arg1(al_car(Targs)), Blkidx, nil);
                false -> nil
            end;
        false -> nil
    end.

%% Follows a chain of single-predecessor parameterless unconditional jumps from head block b, absorbing each target.
xa_air_opt_l_sc_merge_chain(B, CurTerm, CurCold, CurHasCe, RevAcc, Blocks, BlksM, Blkidx, InCntM, AbnormalM, HasCeM, Absorbed, MergedAny) ->
    Tid = case al_truthy(CurHasCe) of
        true -> nil;
        false -> xa_air_opt_l_sc_jump_target_id(CurTerm, Blkidx)
    end,
    case ((Tid =:= nil orelse Tid =:= []) orelse
        (Tid =:= 0) orelse
        (Tid =:= B) orelse
        maps:is_key(Tid, Absorbed) orelse
        maps:is_key(Tid, AbnormalM) orelse
        (not (maps:get(Tid, InCntM, nil) =:= 1))) of
        true -> [RevAcc, CurTerm, Absorbed, MergedAny];
        false ->
            Tblk = xa_air_opt_l_sc_blk_at(Tid, Blocks, BlksM),
            Tparams = xa_air_blk_params(Tblk),
            Tattrs = xa_air_blk_attrs(Tblk),
            Ti = xa_air_blk_insts(Tblk),
            PredNonempty = case al_truthy(MergedAny) of
                true -> (is_list(RevAcc) andalso RevAcc =/= []);
                false -> (al_len(xa_air_blk_insts(xa_air_opt_l_sc_blk_at(B, Blocks, BlksM))) > 0)
            end,
            case ((not (Tparams =:= nil orelse Tparams =:= [])) orelse
                (not al_truthy(xa_air_opt_l_sc_merge_attrs_ok_p(Tattrs, CurCold))) orelse
                (al_truthy(PredNonempty) andalso al_truthy(xa_air_opt_l_sc_starts_pinned_p(Ti)))) of
                true -> [RevAcc, CurTerm, Absorbed, MergedAny];
                false ->
                    BaseRev = case al_truthy(MergedAny) of
                        true -> RevAcc;
                        false ->
                            Bi = xa_air_blk_insts(xa_air_opt_l_sc_blk_at(B, Blocks, BlksM)),
                            xa_air_opt_vec_to_rev_list(Bi, 0, al_len(Bi), nil)
                    end,
                    Nrev = xa_air_opt_vec_to_rev_list(Ti, 0, al_len(Ti), BaseRev),
                    xa_air_opt_l_sc_merge_chain(
                        B,
                        xa_air_blk_term(Tblk),
                        CurCold,
                        maps:is_key(Tid, HasCeM),
                        Nrev,
                        Blocks,
                        BlksM,
                        Blkidx,
                        InCntM,
                        AbnormalM,
                        HasCeM,
                        al_put(Absorbed, Tid, true),
                        true
                    )
            end
    end.

%% Merges single-predecessor unconditional-jump blocks in forward RPO order (always starting at chain heads).
xa_air_opt_l_sc_merge_rpo(Rpo, Blocks, BlksM, Blkidx, InCntM, AbnormalM, HasCeM, MergedM, Absorbed) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(MergedM, Absorbed);
        false ->
            B = al_car(Rpo),
            case maps:is_key(B, Absorbed) of
                true ->
                    xa_air_opt_l_sc_merge_rpo(
                        al_cdr(Rpo),
                        Blocks,
                        BlksM,
                        Blkidx,
                        InCntM,
                        AbnormalM,
                        HasCeM,
                        MergedM,
                        Absorbed
                    );
                false ->
                    Blk = xa_air_opt_l_sc_blk_at(B, Blocks, BlksM),
                    ColdP = xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "cold"),
                    Mc = xa_air_opt_l_sc_merge_chain(
                        B,
                        xa_air_blk_term(Blk),
                        ColdP,
                        maps:is_key(B, HasCeM),
                        nil,
                        Blocks,
                        BlksM,
                        Blkidx,
                        InCntM,
                        AbnormalM,
                        HasCeM,
                        Absorbed,
                        nil
                    ),
                    case al_null(al_nth(3, Mc)) of
                        true ->
                            xa_air_opt_l_sc_merge_rpo(
                                al_cdr(Rpo),
                                Blocks,
                                BlksM,
                                Blkidx,
                                InCntM,
                                AbnormalM,
                                HasCeM,
                                MergedM,
                                Absorbed
                            );
                        false ->
                            Nblk = xa_air_mk_blk(
                                B,
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                xa_air_list_to_vec(lists:reverse(al_nth(0, Mc))),
                                al_nth(1, Mc),
                                xa_air_blk_attrs(Blk)
                            ),
                            xa_air_opt_l_sc_merge_rpo(
                                al_cdr(Rpo),
                                Blocks,
                                BlksM,
                                Blkidx,
                                InCntM,
                                AbnormalM,
                                HasCeM,
                                al_put(MergedM, B, Nblk),
                                al_nth(2, Mc)
                            )
                    end
            end
    end.

%% Compacts surviving reachable, non-absorbed blocks contiguously from 0 while recording old-to-new IDs and blkidx.
xa_air_opt_l_sc_compact_loop(Blocks, B, Nb, RpoNum, BlksM, MergedM, Absorbed, NextId, Acc, Blkidx, IdMap) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), Blkidx, IdMap];
        false -> case (((B =:= 0) orelse al_truthy(xa_air_opt_rn_has(RpoNum, B))) andalso
            (not maps:is_key(B, Absorbed))) of
            true -> Mb = maps:get(B, MergedM, nil),
            Blk0 = case (not (Mb =:= nil orelse Mb =:= [])) of
                true -> Mb;
                false -> xa_air_opt_l_sc_blk_at(B, Blocks, BlksM)
            end,
            Bname = xa_air_blk_name(Blk0),
            Nblk = case (xa_air_blk_id(Blk0) =:= NextId) of
                true -> Blk0;
                false ->
                    xa_air_mk_blk(
                        NextId,
                        Bname,
                        xa_air_blk_params(Blk0),
                        xa_air_blk_insts(Blk0),
                        xa_air_blk_term(Blk0),
                        xa_air_blk_attrs(Blk0)
                    )
            end,
            xa_air_opt_l_sc_compact_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                BlksM,
                MergedM,
                Absorbed,
                al_wrap((NextId + 1)),
                al_cons(Nblk, Acc),
                al_put(Blkidx, Bname, NextId),
                case (IdMap =:= nil orelse IdMap =:= []) of
                    true -> nil;
                    false -> al_put(IdMap, B, NextId)
                end
            );
            false -> xa_air_opt_l_sc_compact_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                BlksM,
                MergedM,
                Absorbed,
                NextId,
                Acc,
                Blkidx,
                IdMap
            )
        end
    end.

%% Recognizes a plain scalar instruction whose only destination is the requested SSA name.
% local
xa_air_opt_l_guard_def_p(Ins, Name, Op, Ty) ->
    Ds = xa_air_inst_dsts(Ins),
    ((is_list(Ds) andalso Ds =/= []) andalso
        al_null(al_cdr(Ds)) andalso
        (xa_air_v_dst_name(al_car(Ds)) =:= Name) andalso
        (xa_air_v_dst_type(al_car(Ds)) =:= Ty) andalso
        (xa_air_inst_op(Ins) =:= Op) andalso
        al_null(xa_air_inst_facts(Ins)) andalso
        al_null(xa_air_inst_attrs(Ins))).

%% Visits a nil-first list loop as pair-first instead. Only the two pure tag-test instructions move;
%% an exact nil test still distinguishes the normal loop exit from the original improper-list error.
% local
xa_air_opt_l_pair_first(Blocks, Blkidx, InCnt, Valtbl) ->
    P = al_at(Blocks, 0),
    Pi = xa_air_blk_insts(P),
    Pn = al_len(Pi),
    Pt = xa_air_blk_term(P),
    case ((Pn >= 2) andalso
        (xa_air_term_op(Pt) =:= "br") andalso
        al_null(xa_air_term_attrs(Pt)) andalso
        al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(P), "loop-header"))) of
        true ->
            Pa = xa_air_term_args(Pt),
            NilTest = al_at(Pi, al_wrap((Pn - 1))),
            N = case ((xa_air_v_op_tag(al_car(Pa)) =:= var) andalso
                al_truthy(xa_air_opt_l_guard_def_p(NilTest, xa_air_v_op_arg1(al_car(Pa)), "l.eq", "b1"))) of
                true -> xa_air_opt_l_kgf_var_imm(xa_air_inst_args(NilTest));
                false -> nil
            end,
            Second = al_nth(2, Pa),
            Sid = case ((is_list(N) andalso N =/= []) andalso
                (al_cdr(N) =:= 7) andalso
                al_null(xa_air_v_op_arg2(Second))) of
                true -> maps:get(xa_air_v_op_arg1(Second), Blkidx, nil);
                false -> nil
            end,
            case ((not (Sid =:= nil orelse Sid =:= [])) andalso
                (Sid > 0) andalso
                (maps:get(Sid, InCnt, nil) =:= 1)) of
                true ->
                    S = al_at(Blocks, Sid),
                    Si = xa_air_blk_insts(S),
                    St = xa_air_blk_term(S),
                    case (((al_len(Si) =:= 2) orelse (al_len(Si) =:= 3)) andalso
                        al_null(xa_air_blk_params(S)) andalso
                        al_null(xa_air_blk_attrs(S)) andalso
                        (xa_air_term_op(St) =:= "br") andalso
                        al_null(xa_air_term_attrs(St))) of
                        true -> xa_air_opt_l_pair_first_rewrite(P, Pi, Pn, Pa, N, S, Si, St, Blocks, Blkidx, Valtbl, NilTest);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Hoist `word & 7 == 1` past `word == 7`, moving the original nil comparison
%% only when its old terminator is the sole user.
% local
xa_air_opt_l_pair_first_rewrite(P, Pi, Pn, Pa, N, S, Si, St, Blocks, Blkidx, Valtbl, NilTest) ->
    Sn = al_len(Si),
    Ma = al_at(Si, al_wrap((Sn - 2))),
    Te = al_at(Si, al_wrap((Sn - 1))),
    Sa = xa_air_term_args(St),
    M = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(Ma)),
    C = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(Te)),
    Err = al_nth(2, Sa),
    ErrId = maps:get(xa_air_v_op_arg1(Err), Blkidx, nil),
    case ((is_list(M) andalso M =/= []) andalso
        (al_cdr(M) =:= 7) andalso
        (is_list(C) andalso C =/= []) andalso
        (al_cdr(C) =:= 1) andalso
        al_truthy(case (Sn =:= 2) of
            true -> (al_car(M) =:= al_car(N));
            false ->
                V = al_at(Si, 0),
                Pv = al_at(Pi, al_wrap((Pn - 2))),
                case al_truthy(xa_air_opt_l_guard_def_p(V, al_car(M), "l.val.bits", "i64")) of
                    true ->
                        case al_truthy(xa_air_opt_l_guard_def_p(Pv, al_car(N), "l.val.bits", "i64")) of
                            true ->
                                (xa_air_inst_args(V) =:= xa_air_inst_args(Pv));
                            false -> nil
                        end;
                    false -> nil
                end
        end) andalso
        (xa_air_v_val_type(al_car(N), Valtbl) =:= "i64") andalso
        al_truthy(xa_air_opt_l_guard_def_p(Ma, al_car(C), "l.and", "i64")) andalso
        (xa_air_v_op_tag(al_car(Sa)) =:= var) andalso
        al_truthy(xa_air_opt_l_guard_def_p(Te, xa_air_v_op_arg1(al_car(Sa)), "l.eq", "b1")) andalso
        (not (ErrId =:= nil orelse ErrId =:= [])) andalso
        (ErrId > 0) andalso
        al_truthy(begin
            B = al_at(Blocks, ErrId),
            ((al_len(xa_air_blk_insts(B)) =:= 0) andalso
                (xa_air_term_op(xa_air_blk_term(B)) =:= "trap") andalso
                (xa_air_term_args(xa_air_blk_term(B)) =:= [['imm-sym', "pair"]]))
        end) andalso
        al_truthy(begin
            Name = xa_air_v_op_arg1(al_car(Pa)),
            (maps:get(Name, xa_air_opt_l_fd_count_want(Blocks, 0, al_len(Blocks), al_put(#{}, Name, true), #{}), nil) =:= 1)
        end)) of
        true ->
            Src = xa_air_term_src(St),
            Si1 = al_vec([NilTest]),
            Pi1 = xa_air_list_to_vec(lists:reverse(xa_air_opt_vec_to_rev_list(Si, 0, Sn, xa_air_opt_vec_to_rev_list(Pi, 0, al_wrap((Pn - 1)), nil)))),
            Pt1 = xa_air_mk_term("br", [al_car(Sa), al_nth(1, Sa), al_nth(2, Pa)], Src, nil),
            St1 = xa_air_mk_term("br", [al_car(Pa), al_nth(1, Pa), Err], Src, nil),
            P1 = xa_air_mk_blk(0, xa_air_blk_name(P), xa_air_blk_params(P), Pi1, Pt1, xa_air_blk_attrs(P)),
            S1 = xa_air_mk_blk(xa_air_blk_id(S), xa_air_blk_name(S), nil, Si1, St1, ["cold"]),
            al_put(al_put(#{}, 0, P1), xa_air_blk_id(S), S1);
        false -> nil
    end.

%% Runs AIR-L trivial/loop-invariant block-parameter elimination, single-predecessor jump block merging,
%% and unreachable-block compaction; returns (blocks blkidx changed rpo-pair).
xa_air_opt_l_simp_cfg_core(Blocks, OrigBlocks, Blkidx, Valtbl, RrOpt, HasHnd, HasHcase) ->
    Nb = al_len(Blocks),
    case (Nb =< 1) of
        true ->
            [
                Blocks,
                Blkidx,
                nil,
                case (Nb =:= 1) of
                    true -> al_cons([0], al_put(#{}, 0, 0));
                    false -> nil
                end
            ];
        false ->
            Rr = case (RrOpt =:= nil orelse RrOpt =:= []) of
                true -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd);
                false -> RrOpt
            end,
            Rpo = al_car(Rr),
            RpoNum = al_cdr(Rr),
            Sc = xa_air_opt_l_sc_scan_rpo(
                Rpo,
                Blocks,
                Blkidx,
                case HasHnd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> HasHcase end,
                #{},
                #{},
                #{},
                #{}
            ),
            InEdgesM = al_nth(0, Sc),
            InCntM = al_nth(1, Sc),
            AbnormalM = al_nth(2, Sc),
            HasCeM = al_nth(3, Sc),
            Rw = case (al_truthy(HasHnd) orelse al_truthy(HasHcase)) of
                true -> nil;
                false -> xa_air_opt_l_pair_first(Blocks, Blkidx, InCntM, Valtbl)
            end,
            Bs = case (Rw =:= nil orelse Rw =:= []) of
                true -> Blocks;
                false -> xa_air_opt_h_merge_blks(Blocks, 0, Nb, Rw, nil)
            end,
            Rr1 = case (Rw =:= nil orelse Rw =:= []) of
                true -> Rr;
                false -> xa_air_opt_blks_rpo_opt(Bs, Blkidx, nil)
            end,
            Rpo1 = al_car(Rr1),
            Rn1 = al_cdr(Rr1),
            El = xa_air_opt_l_sc_find_elim(Rpo1, Bs, OrigBlocks, InEdgesM, AbnormalM, Rn1, Valtbl, #{}, #{}, #{}),
            DropM = al_nth(0, El),
            NewBpM = al_nth(1, El),
            Subst = al_nth(2, El),
            BlksM = case (al_len(DropM) =:= 0) of
                true -> #{};
                false -> xa_air_opt_l_sc_apply_rpo(Rpo1, Bs, DropM, NewBpM, Subst, #{})
            end,
            Mr = xa_air_opt_l_sc_merge_rpo(Rpo1, Bs, BlksM, Blkidx, InCntM, AbnormalM, HasCeM, #{}, #{}),
            MergedM = al_car(Mr),
            Absorbed = al_cdr(Mr),
            HasUnreach = (xa_air_opt_rn_count(Rn1) < Nb),
            case ((al_len(DropM) =:= 0) andalso (al_len(MergedM) =:= 0) andalso (not al_truthy(HasUnreach))) of
                true -> [Bs, Blkidx, (not (Rw =:= nil orelse Rw =:= [])), Rr1];
                false ->
                    Cp = xa_air_opt_l_sc_compact_loop(
                        Bs,
                        0,
                        Nb,
                        Rn1,
                        BlksM,
                        MergedM,
                        Absorbed,
                        0,
                        nil,
                        #{},
                        xa_air_opt_idm_init(Nb)
                    ),
                    Nblks = al_nth(0, Cp),
                    Nblkidx = al_nth(1, Cp),
                    IdMap = xa_air_opt_idm_table(Nb, Rn1, Absorbed, al_nth(2, Cp)),
                    Nrpo = xa_air_opt_remap_rpo(Rpo1, IdMap, nil),
                    NrpoNum = xa_air_opt_rpo_rank(Nrpo, al_len(Nblks)),
                    [Nblks, Nblkidx, true, al_cons(Nrpo, NrpoNum)]
            end
    end.

%% Extracts `(cond-var h-id c-id)` from a 0-arg `br` terminator between two distinct non-self blocks, else nil.
xa_air_opt_l_fd_br(Blk, B, Blkidx) ->
    Term = xa_air_blk_term(Blk),
    case ((Term =:= nil orelse Term =:= []) orelse
        (not (begin
            O = xa_air_term_op(Term),
            case is_list(O) of
                true -> O;
                false -> al_str(O)
            end
        end =:= "br"))) of
        true -> nil;
        false ->
            Targs = xa_air_term_args(Term),
            C = al_nth(0, Targs),
            Tr = al_nth(1, Targs),
            Fr = al_nth(2, Targs),
            case ((xa_air_v_op_tag(C) =:= var) andalso
                (xa_air_v_op_tag(Tr) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(Tr)) andalso
                (xa_air_v_op_tag(Fr) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(Fr))) of
                true ->
                    Hi = maps:get(xa_air_v_op_arg1(Tr), Blkidx, nil),
                    Ci = maps:get(xa_air_v_op_arg1(Fr), Blkidx, nil),
                    case ((not (Hi =:= nil orelse Hi =:= [])) andalso
                        (not (Ci =:= nil orelse Ci =:= [])) andalso
                        (not (Hi =:= Ci)) andalso
                        (not (Hi =:= B)) andalso
                        (not (Ci =:= B)) andalso
                        (Hi > 0) andalso
                        (Ci > 0)) of
                        true -> [xa_air_v_op_arg1(C), Hi, Ci];
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Extracts `(tgt-id . edge-args)` from an unconditional `jump` terminator, else nil.
xa_air_opt_l_fd_jump(Blk, Blkidx) ->
    Term = xa_air_blk_term(Blk),
    case ((Term =:= nil orelse Term =:= []) orelse
        (not (begin
            O = xa_air_term_op(Term),
            case is_list(O) of
                true -> O;
                false -> al_str(O)
            end
        end =:= "jump"))) of
        true -> nil;
        false ->
            R = al_car(xa_air_term_args(Term)),
            case (xa_air_v_op_tag(R) =:= 'blk-ref') of
                true ->
                    Tid = maps:get(xa_air_v_op_arg1(R), Blkidx, nil),
                    case ((not (Tid =:= nil orelse Tid =:= [])) andalso (Tid > 0)) of
                        true -> al_cons(Tid, xa_air_v_op_arg2(R));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Fast zero-map probe checking whether any block in `blocks` starts two consecutive diamond shapes
%% `P->(h1,c1)->j1->(h2,c2)->j2` whose join `j1` has at most 3 instructions.
xa_air_opt_l_fd_has_cand_p(Blocks, B, Nb, Blkidx) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Br1 = xa_air_opt_l_fd_br(al_at(Blocks, B), B, Blkidx),
            case (Br1 =:= nil orelse Br1 =:= []) of
                true -> xa_air_opt_l_fd_has_cand_p(Blocks, al_wrap((B + 1)), Nb, Blkidx);
                false ->
                    J1a = xa_air_opt_l_fd_jump(al_at(Blocks, al_nth(1, Br1)), Blkidx),
                    J1b = case (J1a =:= nil orelse J1a =:= []) of
                        true -> nil;
                        false -> xa_air_opt_l_fd_jump(al_at(Blocks, al_nth(2, Br1)), Blkidx)
                    end,
                    case ((not (J1b =:= nil orelse J1b =:= [])) andalso (al_car(J1a) =:= al_car(J1b))) of
                        true ->
                            Bj1 = al_at(Blocks, al_car(J1a)),
                            Br2 = case (al_len(xa_air_blk_insts(Bj1)) =< 3) of
                                true -> xa_air_opt_l_fd_br(Bj1, al_car(J1a), Blkidx);
                                false -> nil
                            end,
                            case (Br2 =:= nil orelse Br2 =:= []) of
                                true -> xa_air_opt_l_fd_has_cand_p(Blocks, al_wrap((B + 1)), Nb, Blkidx);
                                false ->
                                    J2a = xa_air_opt_l_fd_jump(al_at(Blocks, al_nth(1, Br2)), Blkidx),
                                    J2b = case (J2a =:= nil orelse J2a =:= []) of
                                        true -> nil;
                                        false -> xa_air_opt_l_fd_jump(al_at(Blocks, al_nth(2, Br2)), Blkidx)
                                    end,
                                    case ((not (J2b =:= nil orelse J2b =:= [])) andalso (al_car(J2a) =:= al_car(J2b))) of
                                        true -> true;
                                        false -> xa_air_opt_l_fd_has_cand_p(Blocks, al_wrap((B + 1)), Nb, Blkidx)
                                    end
                            end;
                        false -> xa_air_opt_l_fd_has_cand_p(Blocks, al_wrap((B + 1)), Nb, Blkidx)
                    end
            end
    end.

%% Tail-recursive counting worklist: `ops` is the operand list being scanned and `rest` the stack of operand lists
%% suspended at a nested blk-ref or sw-arm, keeping the nested walk free of non-tail direct self-recursion.
xa_air_opt_l_fd_use_ops_wl(Ops, Rest, Want, Um) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true ->
            case (Rest =:= nil orelse Rest =:= []) of
                true -> Um;
                false -> xa_air_opt_l_fd_use_ops_wl(al_car(Rest), al_cdr(Rest), Want, Um)
            end;
        false ->
            O = al_car(Ops),
            Tg = case (is_list(O) andalso O =/= []) of
                true -> al_car(O);
                false -> nil
            end,
            case (Tg =:= var) of
                true -> Nm = al_nth(1, O),
                case ((not (Want =:= nil orelse Want =:= [])) andalso (not maps:is_key(Nm, Want))) of
                    true -> xa_air_opt_l_fd_use_ops_wl(al_cdr(Ops), Rest, Want, Um);
                    false ->
                        C = maps:get(Nm, Um, nil),
                        xa_air_opt_l_fd_use_ops_wl(
                            al_cdr(Ops),
                            Rest,
                            Want,
                            al_put(Um, Nm, case (C =:= nil orelse C =:= []) of
                                true -> 1;
                                false -> al_wrap((C + 1))
                            end)
                        )
                end;
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_air_opt_l_fd_use_ops_wl(al_nth(2, O), al_cons(al_cdr(Ops), Rest), Want, Um);
                    false -> case ((Tg =:= 'sw-arm') andalso al_pairp(al_nth(2, O)) andalso (al_car(al_nth(2, O)) =:= 'blk-ref')) of
                        true -> xa_air_opt_l_fd_use_ops_wl(al_nth(2, al_nth(2, O)), al_cons(al_cdr(Ops), Rest), Want, Um);
                        false -> xa_air_opt_l_fd_use_ops_wl(al_cdr(Ops), Rest, Want, Um)
                    end
                end
            end
    end.

%% Increments SSA var use counts in `um` for an operand list (only for vars in `want` when `want` is non-nil).
xa_air_opt_l_fd_use_ops(Ops, Want, Um) ->
    xa_air_opt_l_fd_use_ops_wl(Ops, nil, Want, Um).

%% Records canonical unattributed `l.eq`/`l.ne` definitions in `eq-m` across one block's instructions.
xa_air_opt_l_fd_scan_eq(Insts, I, N, EqM) ->
    case (I >= N) of
        true -> EqM;
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            Eq1 = case ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                al_null(xa_air_inst_attrs(Ins)) andalso
                ((Op =:= "l.eq") orelse (Op =:= "l.ne")) andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args))) of
                true ->
                    K = xa_air_opt_gvn_test_key(Op, al_nth(0, Args), al_nth(1, Args)),
                    case (K =:= nil orelse K =:= []) of
                        true -> EqM;
                        false -> al_put(EqM, xa_air_v_dst_name(al_car(Dsts)), K)
                    end;
                false -> EqM
            end,
            xa_air_opt_l_fd_scan_eq(Insts, al_wrap((I + 1)), N, Eq1)
    end.

%% Adds single-dst names of `insts` to `want` so global use counting ignores unrelated SSA variables.
xa_air_opt_l_fd_add_want(Insts, I, N, Want) ->
    case (I >= N) of
        true -> Want;
        false ->
            Dsts = xa_air_inst_dsts(al_at(Insts, I)),
            xa_air_opt_l_fd_add_want(
                Insts,
                al_wrap((I + 1)),
                N,
                case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                    true -> al_put(Want, xa_air_v_dst_name(al_car(Dsts)), true);
                    false -> Want
                end
            )
    end.

%% Counts incoming terminator edges into each block id.
xa_air_opt_l_fd_incnt_ops(Ops, Blkidx, Ic) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Ic;
        false ->
            O = al_car(Ops),
            Tg = case (is_list(O) andalso O =/= []) of
                true -> al_car(O);
                false -> nil
            end,
            Bref = case (Tg =:= 'blk-ref') of
                true -> O;
                false -> case ((Tg =:= 'sw-arm') andalso al_pairp(al_nth(2, O)) andalso (al_car(al_nth(2, O)) =:= 'blk-ref')) of
                    true -> al_nth(2, O);
                    false -> nil
                end
            end,
            Tid = case (Bref =:= nil orelse Bref =:= []) of
                true -> nil;
                false -> maps:get(al_nth(1, Bref), Blkidx, nil)
            end,
            xa_air_opt_l_fd_incnt_ops(
                al_cdr(Ops),
                Blkidx,
                case (Tid =:= nil orelse Tid =:= []) of
                    true -> Ic;
                    false ->
                        C = maps:get(Tid, Ic, nil),
                        al_put(Ic, Tid, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
                end
            )
    end.

%% Pass 1: builds `in-cnt-m` and `eq-def-m` across all blocks without counting unrelated SSA variable uses.
xa_air_opt_l_fd_analyze1(Blocks, B, Nb, Blkidx, Ic, EqM) ->
    case (B >= Nb) of
        true -> al_cons(Ic, EqM);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            xa_air_opt_l_fd_analyze1(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                xa_air_opt_l_fd_incnt_ops(Targs, Blkidx, Ic),
                xa_air_opt_l_fd_scan_eq(Insts, 0, al_len(Insts), EqM)
            )
    end.

%% Collects dst names of candidate diamond joins `j1` whose branch condition matches their predecessor diamond's,
%% returning `(want . any-candidate)` so a 0-instruction `j1` still reports a candidate and fusion stays local.
xa_air_opt_l_fd_collect_want(Blocks, B, Nb, Blkidx, Ic, EqM, Want, Cand) ->
    case (B >= Nb) of
        true -> al_cons(Want, Cand);
        false ->
            Br1 = xa_air_opt_l_fd_br(al_at(Blocks, B), B, Blkidx),
            case (Br1 =:= nil orelse Br1 =:= []) of
                true -> xa_air_opt_l_fd_collect_want(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, EqM, Want, Cand);
                false ->
                    H1 = al_nth(1, Br1),
                    C1b = al_nth(2, Br1),
                    J1a = case ((maps:get(H1, Ic, nil) =:= 1) andalso (maps:get(C1b, Ic, nil) =:= 1)) of
                        true -> xa_air_opt_l_fd_jump(al_at(Blocks, H1), Blkidx);
                        false -> nil
                    end,
                    J1b = case (J1a =:= nil orelse J1a =:= []) of
                        true -> nil;
                        false -> xa_air_opt_l_fd_jump(al_at(Blocks, C1b), Blkidx)
                    end,
                    case ((not (J1b =:= nil orelse J1b =:= [])) andalso
                        (al_car(J1a) =:= al_car(J1b)) andalso
                        (maps:get(al_car(J1a), Ic, nil) =:= 2)) of
                        true ->
                            J1 = al_car(J1a),
                            Bj1 = al_at(Blocks, J1),
                            J1i = xa_air_blk_insts(Bj1),
                            Br2 = case (al_len(J1i) =< 3) of
                                true -> xa_air_opt_l_fd_br(Bj1, J1, Blkidx);
                                false -> nil
                            end,
                            case ((not (Br2 =:= nil orelse Br2 =:= [])) andalso
                                al_truthy(xa_air_opt_l_fd_same_cond_p(al_nth(0, Br1), al_nth(0, Br2), EqM))) of
                                true ->
                                    xa_air_opt_l_fd_collect_want(
                                        Blocks,
                                        al_wrap((B + 1)),
                                        Nb,
                                        Blkidx,
                                        Ic,
                                        EqM,
                                        xa_air_opt_l_fd_add_want(J1i, 0, al_len(J1i), Want),
                                        true
                                    );
                                false -> xa_air_opt_l_fd_collect_want(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, EqM, Want, Cand)
                            end;
                        false -> xa_air_opt_l_fd_collect_want(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, EqM, Want, Cand)
                    end
            end
    end.

%% Counts uses inside one block's instruction range `i..n`, restricted to the tiny `want` set of
%% candidate join-block SSA values so unrelated variables never enter the count map.
xa_air_opt_l_fd_count_want_insts(Insts, I, N, Want, Um) ->
    case (I >= N) of
        true -> Um;
        false ->
            xa_air_opt_l_fd_count_want_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Want,
                xa_air_opt_l_fd_use_ops(xa_air_inst_args(al_at(Insts, I)), Want, Um)
            )
    end.

%% Counts uses across all blocks restricted to `want`.
xa_air_opt_l_fd_count_want(Blocks, B, Nb, Want, Um) ->
    case (B >= Nb) of
        true -> Um;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            U1 = xa_air_opt_l_fd_count_want_insts(Insts, 0, al_len(Insts), Want, Um),
            Term = xa_air_blk_term(Blk),
            xa_air_opt_l_fd_count_want(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Want,
                case (Term =:= nil orelse Term =:= []) of
                    true -> U1;
                    false -> xa_air_opt_l_fd_use_ops(xa_air_term_args(Term), Want, U1)
                end
            )
    end.

%% Counts only candidate join definitions used by an arm; unrelated SSA values need no counts.
xa_air_opt_l_fd_blk_uses(Blk, Want) ->
    Insts = xa_air_blk_insts(Blk),
    U1 = xa_air_opt_l_fd_count_want_insts(Insts, 0, al_len(Insts), Want, #{}),
    Term = xa_air_blk_term(Blk),
    case (Term =:= nil orelse Term =:= []) of
        true -> U1;
        false -> xa_air_opt_l_fd_use_ops(xa_air_term_args(Term), Want, U1)
    end.

%% Partitions `j1`'s instructions into `(h-insts . c-insts)` (dropping the redundant `br` condition `c2`),
%% returning nil if any instruction has effects or escapes beyond a single successor arm (`h2` or `c2b`).
xa_air_opt_l_fd_split_j1(Insts, I, N, C2, Um, Uh2, Uc2, HAcc, CAcc) ->
    case (I >= N) of
        true -> al_cons(lists:reverse(HAcc), lists:reverse(CAcc));
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            D0 = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            case (D0 =:= nil orelse D0 =:= []) of
                true -> nil;
                false -> case ((D0 =:= C2) andalso (maps:get(D0, Um, nil) =:= 1)) of
                    true -> xa_air_opt_l_fd_split_j1(Insts, al_wrap((I + 1)), N, C2, Um, Uh2, Uc2, HAcc, CAcc);
                    false -> case (not (al_null(xa_air_inst_attrs(Ins)) andalso al_truthy(xa_air_opt_dce_pure_fast_p(Op)))) of
                        true -> nil;
                        false -> Tot = maps:get(D0, Um, nil),
                        Nh = maps:get(D0, Uh2, nil),
                        Nc = maps:get(D0, Uc2, nil),
                        case ((not (Nc =:= nil orelse Nc =:= [])) andalso (Nh =:= nil orelse Nh =:= []) andalso (Tot =:= Nc)) of
                            true -> xa_air_opt_l_fd_split_j1(Insts, al_wrap((I + 1)), N, C2, Um, Uh2, Uc2, HAcc, al_cons(Ins, CAcc));
                            false -> case ((not (Nh =:= nil orelse Nh =:= [])) andalso (Nc =:= nil orelse Nc =:= []) andalso (Tot =:= Nh)) of
                                true -> xa_air_opt_l_fd_split_j1(Insts, al_wrap((I + 1)), N, C2, Um, Uh2, Uc2, al_cons(Ins, HAcc), CAcc);
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Builds substitution map `param-name -> arg-op` from block parameters and edge arguments.
xa_air_opt_l_fd_subst_map(Params, Args, Sm) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Sm;
        false ->
            xa_air_opt_l_fd_subst_map(
                al_cdr(Params),
                al_cdr(Args),
                al_put(Sm, xa_air_v_param_name(al_car(Params)), al_car(Args))
            )
    end.

%% Appends vector `v` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
xa_air_opt_l_fd_append_vec(V, I, N, Sm, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(V, I),
            xa_air_opt_l_fd_append_vec(
                V,
                al_wrap((I + 1)),
                N,
                Sm,
                al_cons(case (Sm =:= nil orelse Sm =:= []) of
                    true -> Ins;
                    false -> xa_air_opt_subst_inst(Ins, Sm)
                end, Acc)
            )
    end.

%% Appends list `ls` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
xa_air_opt_l_fd_append_list(Ls, Sm, Acc) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Ls),
            xa_air_opt_l_fd_append_list(
                al_cdr(Ls),
                Sm,
                al_cons(case (Sm =:= nil orelse Sm =:= []) of
                    true -> Ins;
                    false -> xa_air_opt_subst_inst(Ins, Sm)
                end, Acc)
            )
    end.

%% Substitutes an operand list with `sm` (or returns `args` unchanged when `sm` is nil).
xa_air_opt_l_fd_subst_ops(Args, Sm, Acc) ->
    case (Sm =:= nil orelse Sm =:= []) of
        true -> Args;
        false -> case (Args =:= nil orelse Args =:= []) of
            true -> lists:reverse(Acc);
            false -> xa_air_opt_l_fd_subst_ops(al_cdr(Args), Sm, al_cons(xa_air_opt_subst_op(al_car(Args), Sm), Acc))
        end
    end.

%% True when two branch condition vars `c1` and `c2` are provably identical (`eq` or same pure `l.eq`/`l.ne` key).
xa_air_opt_l_fd_same_cond_p(C1, C2, EqM) ->
    case (C1 =:= C2) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                K1 = maps:get(C1, EqM, nil),
                ((not (K1 =:= nil orelse K1 =:= [])) andalso (K1 =:= maps:get(C2, EqM, nil)))
            end
    end.

%% True when a block has no handler or loop-header attribute.
xa_air_opt_l_fd_plain_blk_p(Blk) ->
    A = xa_air_blk_attrs(Blk),
    ((not al_truthy(xa_air_opt_tags_has_p(A, "handler"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(A, "loop-header")))).

%% Looks up current version of block `id` in `blks-m` fallback `blocks`.
xa_air_opt_l_fd_get_blk(Id, Blocks, BlksM) ->
    B = maps:get(Id, BlksM, nil),
    case (B =:= nil orelse B =:= []) of
        true -> al_at(Blocks, Id);
        false -> B
    end.

%% True when every edge argument in `args` is a `'var` operand (preserving var-only ops and `h.refine` dominance).
xa_air_opt_l_fd_all_vars_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= var) of
            true -> xa_air_opt_l_fd_all_vars_p(al_cdr(Args));
            false -> nil
        end
    end.

%% Rejects a join parameter whose value cannot be carried across the second diamond's arms once fused:
%% a `ptr` param would be re-read after an intervening safepoint (Rule P1) and any non-droppable fact
%% (`unique`, `young`, arena/immutable ownership) stops holding once the incoming value outlives the join.
xa_air_opt_l_fd_param_fusable_p(P) ->
    ((not al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(P), "ptr"))) andalso
        (not al_truthy(xa_air_opt_l_sc_protected_fact_p(xa_air_v_param_facts(P))))).

%% Gates a join's whole parameter list for fusion, symmetric with `xa-air-opt-l-sc-params-loop`'s rejections.
xa_air_opt_l_fd_params_fusable_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_l_fd_param_fusable_p(al_car(Ps))) of
            true -> xa_air_opt_l_fd_params_fusable_p(al_cdr(Ps));
            false -> nil
        end
    end.

%% True when an instruction ends the lifetime of a value a fused arm would carry past it: `h.arena.exit`
%% kills every val of the closing arena region and a consuming reuse op invalidates its unique operand.
xa_air_opt_l_fd_kills_carried_p(Ins) ->
    Op0 = xa_air_inst_op(Ins),
    Opstr = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    case (Opstr =:= "h.arena.exit") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not ((xa_air_v_op_flags(xa_air_op_info(Opstr)) band 64) =:= 0)) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_v_is_consuming_p(Ins)
            end
    end.

%% Scans `insts[i..n)` for any instruction that would kill a join-parameter value carried into the fused terminator.
xa_air_opt_l_fd_kills_carried_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_fd_kills_carried_p(al_at(Insts, I))) of
            true -> true;
            false -> xa_air_opt_l_fd_kills_carried_insts_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% True when either second-diamond arm kills a value that the join parameters would carry to the new terminator.
xa_air_opt_l_fd_arms_kill_p(H2i, C2i) ->
    case xa_air_opt_l_fd_kills_carried_insts_p(H2i, 0, al_len(H2i)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_opt_l_fd_kills_carried_insts_p(C2i, 0, al_len(C2i))
    end.

%% Attempts to fuse consecutive same-condition diamonds starting at header `p` (`c1`, `h1`, `c1b` -> `j1` -> ...).
%% Returns `(list blks-m dead-m fused-p)`.
xa_air_opt_l_fd_fuse_from(P, C1, H1, C1b, Blocks, Blkidx, Ic, Um, EqM, BlksM, DeadM, Fused) ->
    Bh1 = xa_air_opt_l_fd_get_blk(H1, Blocks, BlksM),
    Bc1 = xa_air_opt_l_fd_get_blk(C1b, Blocks, BlksM),
    J1a = xa_air_opt_l_fd_jump(Bh1, Blkidx),
    J1b = case (J1a =:= nil orelse J1a =:= []) of
        true -> nil;
        false -> xa_air_opt_l_fd_jump(Bc1, Blkidx)
    end,
    case ((J1b =:= nil orelse J1b =:= []) orelse (not (al_car(J1a) =:= al_car(J1b)))) of
        true -> [BlksM, DeadM, Fused];
        false ->
            J1 = al_car(J1a),
            Bj1 = xa_air_opt_l_fd_get_blk(J1, Blocks, BlksM),
            J1i = xa_air_blk_insts(Bj1),
            Br2 = case ((J1 =:= P) orelse
                (J1 =:= H1) orelse
                (J1 =:= C1b) orelse
                maps:is_key(J1, DeadM) orelse
                (al_len(J1i) > 3) orelse
                (not (maps:get(J1, Ic, nil) =:= 2)) orelse
                (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bj1)))) of
                true -> nil;
                false -> xa_air_opt_l_fd_br(Bj1, J1, Blkidx)
            end,
            case ((Br2 =:= nil orelse Br2 =:= []) orelse
                (not al_truthy(xa_air_opt_l_fd_same_cond_p(C1, al_nth(0, Br2), EqM)))) of
                true -> [BlksM, DeadM, Fused];
                false ->
                    C2 = al_nth(0, Br2),
                    H2 = al_nth(1, Br2),
                    C2b = al_nth(2, Br2),
                    Bh2 = xa_air_opt_l_fd_get_blk(H2, Blocks, BlksM),
                    Bc2 = xa_air_opt_l_fd_get_blk(C2b, Blocks, BlksM),
                    J2a = case (maps:is_key(H2, DeadM) orelse
                        maps:is_key(C2b, DeadM) orelse
                        maps:is_key(H2, BlksM) orelse
                        maps:is_key(C2b, BlksM) orelse
                        (H2 =:= P) orelse
                        (H2 =:= H1) orelse
                        (H2 =:= C1b) orelse
                        (C2b =:= P) orelse
                        (C2b =:= H1) orelse
                        (C2b =:= C1b) orelse
                        (not (maps:get(H2, Ic, nil) =:= 1)) orelse
                        (not (maps:get(C2b, Ic, nil) =:= 1)) orelse
                        al_pairp(xa_air_blk_params(Bh2)) orelse
                        al_pairp(xa_air_blk_params(Bc2)) orelse
                        (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bh2))) orelse
                        (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bc2)))) of
                        true -> nil;
                        false -> xa_air_opt_l_fd_jump(Bh2, Blkidx)
                    end,
                    J2b = case (J2a =:= nil orelse J2a =:= []) of
                        true -> nil;
                        false -> xa_air_opt_l_fd_jump(Bc2, Blkidx)
                    end,
                    case ((J2b =:= nil orelse J2b =:= []) orelse (not (al_car(J2a) =:= al_car(J2b)))) of
                        true -> [BlksM, DeadM, Fused];
                        false ->
                            J2 = al_car(J2a),
                            Bj2 = xa_air_opt_l_fd_get_blk(J2, Blocks, BlksM),
                            J1p = xa_air_blk_params(Bj1),
                            J2p = xa_air_blk_params(Bj2),
                            case (maps:is_key(J2, DeadM) orelse
                                maps:is_key(J2, BlksM) orelse
                                (J2 =:= P) orelse
                                (J2 =:= H1) orelse
                                (J2 =:= C1b) orelse
                                (J2 =:= J1) orelse
                                (J2 =:= H2) orelse
                                (J2 =:= C2b) orelse
                                (not (maps:get(J2, Ic, nil) =:= 2)) orelse
                                (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bj2))) orelse
                                (not (xa_list_len(J1p) =:= xa_list_len(al_cdr(J1a)))) orelse
                                (not (xa_list_len(J1p) =:= xa_list_len(al_cdr(J1b)))) orelse
                                (not (xa_list_len(J2p) =:= xa_list_len(al_cdr(J2a)))) orelse
                                (not (xa_list_len(J2p) =:= xa_list_len(al_cdr(J2b)))) orelse
                                al_truthy(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(Bh2))) orelse
                                al_truthy(xa_air_opt_l_sc_starts_pinned_p(xa_air_blk_insts(Bc2))) orelse
                                ((is_list(J1p) andalso J1p =/= []) andalso
                                    ((not al_truthy(xa_air_opt_l_fd_params_fusable_p(J1p))) orelse
                                        al_truthy(xa_air_opt_l_fd_arms_kill_p(xa_air_blk_insts(Bh2), xa_air_blk_insts(Bc2))) orelse
                                        (not (al_truthy(xa_air_opt_l_fd_all_vars_p(al_cdr(J1a))) andalso
                                            al_truthy(xa_air_opt_l_fd_all_vars_p(al_cdr(J1b)))))))) of
                                true -> [BlksM, DeadM, Fused];
                                false ->
                                    Ni = al_len(J1i),
                                    Sp = case (Ni =:= 0) of
                                        true -> [nil];
                                        false ->
                                            xa_air_opt_l_fd_split_j1(
                                                J1i,
                                                0,
                                                Ni,
                                                C2,
                                                Um,
                                                xa_air_opt_l_fd_blk_uses(Bh2, Um),
                                                xa_air_opt_l_fd_blk_uses(Bc2, Um),
                                                nil,
                                                nil
                                            )
                                    end,
                                    case (Sp =:= nil orelse Sp =:= []) of
                                        true -> [BlksM, DeadM, Fused];
                                        false ->
                                            SmH = case (J1p =:= nil orelse J1p =:= []) of
                                                true -> nil;
                                                false -> xa_air_opt_l_fd_subst_map(J1p, al_cdr(J1a), #{})
                                            end,
                                            SmC = case (J1p =:= nil orelse J1p =:= []) of
                                                true -> nil;
                                                false -> xa_air_opt_l_fd_subst_map(J1p, al_cdr(J1b), #{})
                                            end,
                                            H1i = xa_air_blk_insts(Bh1),
                                            H2i = xa_air_blk_insts(Bh2),
                                            C1i = xa_air_blk_insts(Bc1),
                                            C2i = xa_air_blk_insts(Bc2),
                                            Nh1i = xa_air_list_to_vec(
                                                lists:reverse(xa_air_opt_l_fd_append_vec(
                                                    H2i,
                                                    0,
                                                    al_len(H2i),
                                                    SmH,
                                                    xa_air_opt_l_fd_append_list(
                                                        al_car(Sp),
                                                        SmH,
                                                        xa_air_opt_l_fd_append_vec(H1i, 0, al_len(H1i), nil, nil)
                                                    )
                                                ))
                                            ),
                                            Nc1i = xa_air_list_to_vec(
                                                lists:reverse(xa_air_opt_l_fd_append_vec(
                                                    C2i,
                                                    0,
                                                    al_len(C2i),
                                                    SmC,
                                                    xa_air_opt_l_fd_append_list(
                                                        al_cdr(Sp),
                                                        SmC,
                                                        xa_air_opt_l_fd_append_vec(C1i, 0, al_len(C1i), nil, nil)
                                                    )
                                                ))
                                            ),
                                            J2name = xa_air_blk_name(Bj2),
                                            Nh1args = xa_append_fast(al_cdr(J1a), xa_air_opt_l_fd_subst_ops(al_cdr(J2a), SmH, nil)),
                                            Nc1args = xa_append_fast(al_cdr(J1b), xa_air_opt_l_fd_subst_ops(al_cdr(J2b), SmC, nil)),
                                            Nh1 = xa_air_mk_blk(
                                                xa_air_blk_id(Bh1),
                                                xa_air_blk_name(Bh1),
                                                nil,
                                                Nh1i,
                                                xa_air_mk_term("jump", [['blk-ref', J2name, Nh1args]], xa_air_term_src(xa_air_blk_term(Bh1)), nil),
                                                xa_air_blk_attrs(Bh1)
                                            ),
                                            Nc1 = xa_air_mk_blk(
                                                xa_air_blk_id(Bc1),
                                                xa_air_blk_name(Bc1),
                                                nil,
                                                Nc1i,
                                                xa_air_mk_term("jump", [['blk-ref', J2name, Nc1args]], xa_air_term_src(xa_air_blk_term(Bc1)), nil),
                                                xa_air_blk_attrs(Bc1)
                                            ),
                                            Nj2 = xa_air_mk_blk(
                                                xa_air_blk_id(Bj2),
                                                J2name,
                                                xa_append_fast(J1p, J2p),
                                                xa_air_blk_insts(Bj2),
                                                xa_air_blk_term(Bj2),
                                                xa_air_blk_attrs(Bj2)
                                            ),
                                            Bm1 = al_put(al_put(al_put(BlksM, H1, Nh1), C1b, Nc1), J2, Nj2),
                                            Dm1 = al_put(al_put(al_put(DeadM, J1, true), H2, true), C2b, true),
                                            xa_air_opt_l_fd_fuse_from(P, C1, H1, C1b, Blocks, Blkidx, Ic, Um, EqM, Bm1, Dm1, true)
                                    end
                            end
                    end
            end
    end.

%% Drives consecutive same-condition diamond fusion across all blocks `b..nb`.
xa_air_opt_l_fd_loop(Blocks, B, Nb, Blkidx, Ic, Um, EqM, BlksM, DeadM, Chg) ->
    case (B >= Nb) of
        true -> al_cons(BlksM, Chg);
        false -> case maps:is_key(B, DeadM) of
            true -> xa_air_opt_l_fd_loop(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, Um, EqM, BlksM, DeadM, Chg);
            false -> Blk = xa_air_opt_l_fd_get_blk(B, Blocks, BlksM),
            Br = xa_air_opt_l_fd_br(Blk, B, Blkidx),
            case (Br =:= nil orelse Br =:= []) of
                true -> xa_air_opt_l_fd_loop(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, Um, EqM, BlksM, DeadM, Chg);
                false ->
                    H1 = al_nth(1, Br),
                    C1b = al_nth(2, Br),
                    Bh1 = xa_air_opt_l_fd_get_blk(H1, Blocks, BlksM),
                    Bc1 = xa_air_opt_l_fd_get_blk(C1b, Blocks, BlksM),
                    case (maps:is_key(H1, DeadM) orelse
                        maps:is_key(C1b, DeadM) orelse
                        (not (maps:get(H1, Ic, nil) =:= 1)) orelse
                        (not (maps:get(C1b, Ic, nil) =:= 1)) orelse
                        al_pairp(xa_air_blk_params(Bh1)) orelse
                        al_pairp(xa_air_blk_params(Bc1)) orelse
                        (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bh1))) orelse
                        (not al_truthy(xa_air_opt_l_fd_plain_blk_p(Bc1)))) of
                        true -> xa_air_opt_l_fd_loop(Blocks, al_wrap((B + 1)), Nb, Blkidx, Ic, Um, EqM, BlksM, DeadM, Chg);
                        false ->
                            Fr = xa_air_opt_l_fd_fuse_from(B, al_nth(0, Br), H1, C1b, Blocks, Blkidx, Ic, Um, EqM, BlksM, DeadM, nil),
                            xa_air_opt_l_fd_loop(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                Ic,
                                Um,
                                EqM,
                                al_nth(0, Fr),
                                al_nth(1, Fr),
                                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, Fr) end
                            )
                    end
            end
        end
    end.

%% Rebuilds the block vector applying fused diamond updates from `blks-m`.
xa_air_opt_l_fd_rebuild(Blocks, B, Nb, BlksM, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            U = maps:get(B, BlksM, nil),
            xa_air_opt_l_fd_rebuild(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                BlksM,
                al_cons(case (U =:= nil orelse U =:= []) of
                    true -> al_at(Blocks, B);
                    false -> U
                end, Acc)
            )
    end.

%% Fuses consecutive same-condition AIR-L diamonds (such as repeated `vec-ref` mutable-vs-immutable kind checks)
%% into a single branch with straight-line hot loads and a unified cold fallback; zero-map fast exit when absent.
xa_air_opt_l_fuse_diamonds_core(Blocks, Blkidx, HasHnd, HasHcase) ->
    Nb = al_len(Blocks),
    case (al_truthy(HasHnd) orelse
        al_truthy(HasHcase) orelse
        (Nb < 7) orelse
        (not al_truthy(xa_air_opt_l_fd_has_cand_p(Blocks, 0, Nb, Blkidx)))) of
        true -> [Blocks];
        false ->
            An = xa_air_opt_l_fd_analyze1(Blocks, 0, Nb, Blkidx, #{}, #{}),
            Ic = al_car(An),
            EqM = al_cdr(An),
            Wr = xa_air_opt_l_fd_collect_want(Blocks, 0, Nb, Blkidx, Ic, EqM, #{}, nil),
            Want = al_car(Wr),
            case al_null(al_cdr(Wr)) of
                true -> [Blocks];
                false ->
                    Um = case (al_len(Want) =:= 0) of
                        true -> #{};
                        false -> xa_air_opt_l_fd_count_want(Blocks, 0, Nb, Want, #{})
                    end,
                    Lr = xa_air_opt_l_fd_loop(Blocks, 0, Nb, Blkidx, Ic, Um, EqM, #{}, #{}, nil),
                    case al_null(al_cdr(Lr)) of
                        true -> [Blocks];
                        false -> al_cons(xa_air_opt_l_fd_rebuild(Blocks, 0, Nb, al_car(Lr), nil), true)
                    end
            end
    end.

%% Kind-Contradicted Guard Folding
%% Defining instruction of SSA value `vname` from its valtbl block/index, or nil for params and unknown names.
xa_air_opt_l_kgf_def(Vname, Valtbl, Blocks) ->
    Ve = xa_air_v_val_entry(Vname, Valtbl),
    case (Ve =:= nil orelse Ve =:= []) of
        true -> nil;
        false ->
            Db = al_nth(3, Ve),
            Di = al_nth(4, Ve),
            case (is_number(Db) andalso
                is_number(Di) andalso
                (Db >= 0) andalso
                (Di >= 0) andalso
                (Db < al_len(Blocks))) of
                true ->
                    Insts = xa_air_blk_insts(al_at(Blocks, Db)),
                    case (Di < xa_air_v_ninsts(Insts)) of
                        true -> xa_air_v_inst_at(Insts, Di);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Mnemonic string of an instruction whose op may be a string or a symbol ("" for nil).
xa_air_opt_l_kgf_op(Ins) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> "";
        false ->
            Op = xa_air_inst_op(Ins),
            case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end
    end.

%% `(var-name . imm)` for a two-operand list holding one SSA var and one `imm-i` in either order, else nil.
xa_air_opt_l_kgf_var_imm(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case ((xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_tag(B) =:= 'imm-i')) of
                true -> al_cons(xa_air_v_op_arg1(A), xa_air_v_op_arg1(B));
                false -> case ((xa_air_v_op_tag(B) =:= var) andalso (xa_air_v_op_tag(A) =:= 'imm-i')) of
                    true -> al_cons(xa_air_v_op_arg1(B), xa_air_v_op_arg1(A));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Base SSA name of a raw tag-5 header read `(l.load (type i64) x (i -5))`, or nil for any other load.
xa_air_opt_l_kgf_hdr_base(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_pairp(al_cdr(al_cdr(Args))) andalso
        al_null(al_cdr(al_cdr(al_cdr(Args)))) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') andalso
        (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(2, Args)) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(al_nth(2, Args)) =:= -5)) of
        true -> xa_air_v_op_arg1(al_nth(1, Args));
        false -> nil
    end.

%% True when integer `x` is one of the subtag codes in `xs`.
xa_air_opt_l_kgf_memq(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_opt_l_kgf_memq(X, al_cdr(Xs))
        end
    end.

%% True when every value admitted by kind spec `spec` (xa-air-h2l-kind-spec, the representation test `h.is`/`h.check`
%% lower to) fails a guard comparing the masked low tag (`mask` 7) or header subtag (`mask` 248) with `want`. A family
%% kind admits each of its members: "vec" and "struct" cover subtags 104, 120 and 152 (raw structs pass `vec` checks
%% and keep their raw subtag through `vec-set`), so a raw-struct predicate on a `vec` value never folds.
xa_air_opt_l_kgf_contra_p(Spec, Mask, Want) ->
    case (not (is_list(Spec) andalso Spec =/= [])) of
        true -> nil;
        false -> case (Mask =:= 7) of
            true -> case (al_car(Spec) =:= tag) of
                true -> (not (al_cdr(Spec) =:= Want));
                false -> case (al_car(Spec) =:= subtags) of
                    true -> (not (Want =:= 5));
                    false -> case (al_car(Spec) =:= word) of
                        true -> (not ((al_cdr(Spec) band 7) =:= Want));
                        false -> nil
                    end
                end
            end;
            false -> ((al_car(Spec) =:= subtags) andalso (not al_truthy(xa_air_opt_l_kgf_memq(Want, al_cdr(Spec)))))
        end
    end.

%% Static value of branch condition `cname` when it is an H-to-L fast-path guard that the tested value's `kind`
%% fact (the verifier's h.refine chain lookup) contradicts: `(l.eq (l.and (l.val.bits x) 7) tag)` or
%% `(l.eq (l.and (l.load i64 x -5) 248) subtag)` gives 'false (`l.ne` gives 'true); nil otherwise.
xa_air_opt_l_kgf_cond(Cname, Valtbl, Blocks) ->
    Ci = xa_air_opt_l_kgf_def(Cname, Valtbl, Blocks),
    Cop = xa_air_opt_l_kgf_op(Ci),
    IsEq = (Cop =:= "l.eq"),
    case (not (al_truthy(IsEq) orelse (Cop =:= "l.ne"))) of
        true -> nil;
        false ->
            Vk = xa_air_opt_l_kgf_var_imm(xa_air_inst_args(Ci)),
            case (Vk =:= nil orelse Vk =:= []) of
                true -> nil;
                false ->
                    Mi = xa_air_opt_l_kgf_def(al_car(Vk), Valtbl, Blocks),
                    Mk = case (xa_air_opt_l_kgf_op(Mi) =:= "l.and") of
                        true -> xa_air_opt_l_kgf_var_imm(xa_air_inst_args(Mi));
                        false -> nil
                    end,
                    Mask = case (Mk =:= nil orelse Mk =:= []) of
                        true -> nil;
                        false -> al_cdr(Mk)
                    end,
                    Si = case ((Mask =:= 7) orelse (Mask =:= 248)) of
                        true -> xa_air_opt_l_kgf_def(al_car(Mk), Valtbl, Blocks);
                        false -> nil
                    end,
                    Sop = xa_air_opt_l_kgf_op(Si),
                    Sargs = case (Si =:= nil orelse Si =:= []) of
                        true -> nil;
                        false -> xa_air_inst_args(Si)
                    end,
                    X = case ((Mask =:= 7) andalso
                        (Sop =:= "l.val.bits") andalso
                        (is_list(Sargs) andalso Sargs =/= []) andalso
                        al_null(al_cdr(Sargs)) andalso
                        (xa_air_v_op_tag(al_car(Sargs)) =:= var)) of
                        true -> xa_air_v_op_arg1(al_car(Sargs));
                        false -> case ((Mask =:= 248) andalso (Sop =:= "l.load")) of
                            true -> xa_air_opt_l_kgf_hdr_base(Sargs);
                            false -> nil
                        end
                    end,
                    Kf = case (X =:= nil orelse X =:= []) of
                        true -> nil;
                        false -> xa_air_v_chain_get_fact_loop(X, "kind", Valtbl, Blocks, #{}, 0)
                    end,
                    Spec = case ((Kf =:= nil orelse Kf =:= []) orelse (not is_list(al_cdr(Kf)))) of
                        true -> nil;
                        false -> xa_air_h2l_kind_spec(al_cdr(Kf))
                    end,
                    Contra = xa_air_opt_l_kgf_contra_p(Spec, Mask, al_cdr(Vk)),
                    case (not al_truthy(Contra)) of
                        true -> nil;
                        false -> case al_truthy(IsEq) of
                            true -> false;
                            false -> true
                        end
                    end
            end
    end.

%% Collects `(block-index . folded-term)` for every `br` on a kind-contradicted guard (nil when none folds).
xa_air_opt_l_kgf_scan(Blocks, B, Nb, Valtbl, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, B)),
            Args = case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
                true -> xa_air_term_args(Term);
                false -> nil
            end,
            COp = case (is_list(Args) andalso Args =/= []) of
                true -> al_car(Args);
                false -> nil
            end,
            Cv = case (xa_air_v_op_tag(COp) =:= var) of
                true -> xa_air_opt_l_kgf_cond(xa_air_v_op_arg1(COp), Valtbl, Blocks);
                false -> nil
            end,
            xa_air_opt_l_kgf_scan(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Valtbl,
                case (Cv =:= nil orelse Cv =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(B, xa_air_opt_cfold_term(Term, al_put(#{}, xa_air_v_op_arg1(COp), Cv))), Acc)
                end
            )
    end.

%% Copies the block vector, replacing the terminator of each block listed in `fm` (a block-index -> term map).
xa_air_opt_l_kgf_rebuild(Blocks, B, Nb, Fm, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Nt = maps:get(B, Fm, nil),
            xa_air_opt_l_kgf_rebuild(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Fm,
                al_cons(case (Nt =:= nil orelse Nt =:= []) of
                    true -> Blk;
                    false ->
                        xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            xa_air_blk_params(Blk),
                            xa_air_blk_insts(Blk),
                            Nt,
                            xa_air_blk_attrs(Blk)
                        )
                end, Acc)
            )
    end.

%% Converts a `(block-index . term)` list into a block-index -> term map.
xa_air_opt_l_kgf_pairs_map(Fl, M) ->
    case (Fl =:= nil orelse Fl =:= []) of
        true -> M;
        false -> xa_air_opt_l_kgf_pairs_map(al_cdr(Fl), al_put(M, al_car(al_car(Fl)), al_cdr(al_car(Fl))))
    end.

%% Folds fast-path guards whose tested tag or header subtag contradicts the operand's kind fact into jumps to the
%% generic path, so statically dead inline fast paths (fixed-offset loads past the known kind's bounds, e.g. `at`
%% on a map or a symbol-key `get` with an f64 key) are pruned before the AIR verifier sees them. Only contradicted
%% guards fold, never a passing one, so every surviving path keeps its dynamic checks. A folding function is cleaned
%% (xa-air-opt-l-cfg-dce) at once, so a guard block left with only its dead test empties into a pass-through the main
%% pipeline threads away; a surviving empty block would reach the backend as an orphan label after its branch
%% threading, which the ACR post-RA CFG check must treat as a possible landing-pad root.
xa_air_opt_l_kind_guard_fold(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case (Nb =< 1) of
        true -> Fn;
        false ->
            Fl = xa_air_opt_l_kgf_scan(Blocks, 0, Nb, xa_air_fn_valtbl(Fn), nil),
            case (Fl =:= nil orelse Fl =:= []) of
                true -> Fn;
                false ->
                    xa_air_opt_l_cfg_dce(
                        xa_air_opt_rebuild_fn(
                            Fn,
                            xa_air_opt_l_kgf_rebuild(Blocks, 0, Nb, xa_air_opt_l_kgf_pairs_map(Fl, #{}), nil)
                        )
                    )
            end
    end.

%% Public AIR-L Entry Points
%% Main AIR-L pipeline: kind-contradicted guard folding, strength reduction, jump threading, CFG/param simplification,
%% availability GVN, consecutive same-condition diamond fusion, post-GVN CFG merge when edges changed, pruning, DCE,
%% and alloc coalescing.
xa_air_opt_l_fn(Fn0) ->
    Fn = xa_air_opt_l_kind_guard_fold(Fn0),
    Blocks0 = xa_air_fn_blocks(Fn),
    Valtbl0 = xa_air_fn_valtbl(Fn),
    Blkidx0 = xa_air_fn_blkidx(Fn),
    Nb = al_len(Blocks0),
    HasHnd = case (Nb =< 1) of
        true -> nil;
        false -> xa_air_opt_has_handler_p(Blocks0, 0, Nb)
    end,
    Sr = xa_air_opt_l_sr_with_rpo_opt(Blocks0, Valtbl0, Blkidx0, HasHnd),
    SrBlks = al_nth(0, Sr),
    SrChg = al_nth(1, Sr),
    SrRr = al_nth(2, Sr),
    HasHcase = al_nth(3, Sr),
    Tr = case (Nb =< 1) of
        true -> [SrBlks];
        false -> xa_air_opt_l_jump_thread_core_opt(SrBlks, HasHcase)
    end,
    Rr0 = case (al_truthy(al_cdr(Tr)) orelse al_truthy(HasHcase)) of
        true -> nil;
        false -> SrRr
    end,
    Sc = case (Nb =< 1) of
        true ->
            [
                al_car(Tr),
                Blkidx0,
                nil,
                case (Nb =:= 1) of
                    true -> al_cons([0], al_put(#{}, 0, 0));
                    false -> nil
                end
            ];
        false ->
            xa_air_opt_l_simp_cfg_core(
                al_car(Tr),
                Blocks0,
                Blkidx0,
                Valtbl0,
                Rr0,
                case HasHnd of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> HasHcase end,
                HasHcase
            )
    end,
    ScBlks = al_nth(0, Sc),
    ScBlkidx = al_nth(1, Sc),
    ScChg = al_nth(2, Sc),
    ScRr = al_nth(3, Sc),
    Gv = xa_air_opt_gvn_jt(ScBlks, ScBlkidx, ScRr, nil, Valtbl0, HasHnd, HasHcase),
    Tr1 = case al_truthy(al_nth(2, Gv)) of
        true -> xa_air_opt_l_jump_thread_core_opt(al_car(Gv), HasHcase);
        false -> [al_car(Gv)]
    end,
    Fd = xa_air_opt_l_fuse_diamonds_core(al_car(Tr1), ScBlkidx, HasHnd, HasHcase),
    Pr = xa_air_opt_prune_unreachable_with_rpo(
        al_car(Fd),
        ScBlkidx,
        case (al_truthy(al_cdr(Tr1)) orelse al_truthy(al_cdr(Fd))) of
            true -> nil;
            false -> al_nth(3, Gv)
        end
    ),
    Dr = xa_air_opt_dce_after_prune(
        Pr,
        case HasHnd of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasHcase end
    ),
    Cr = xa_air_opt_l_coalesce_blks(al_car(Dr), 0, al_len(al_car(Dr)), nil, nil),
    case (al_truthy(SrChg) orelse
        al_truthy(al_cdr(Tr)) orelse
        al_truthy(ScChg) orelse
        al_truthy(al_nth(1, Gv)) orelse
        al_truthy(al_cdr(Tr1)) orelse
        al_truthy(al_cdr(Fd)) orelse
        al_truthy(al_nth(2, Pr)) orelse
        al_truthy(al_cdr(Dr))) of
        true -> xa_air_opt_rebuild_fn_bi(Fn, al_car(Cr), al_nth(1, Pr));
        false -> case al_truthy(al_cdr(Cr)) of
            true -> xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                al_car(Cr),
                Valtbl0,
                xa_air_fn_valord(Fn),
                Blkidx0,
                xa_air_fn_attrs(Fn)
            );
            false -> Fn
        end
    end.

%% Applies the per-function AIR-L optimization pipeline across a module's function list.
xa_air_opt_l_fns_loop(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_l_fns_loop(al_cdr(Fns), al_cons(xa_air_opt_l_fn(al_car(Fns)), Acc))
    end.

%% Public AIR-L module optimizer entry point: optimizes all functions and recomputes effect fixpoints.
xa_air_opt_l_mod(Lmod) ->
    case (not ((is_list(Lmod) andalso Lmod =/= []) andalso (al_car(Lmod) =:= 'air-mod'))) of
        true -> xa_air_err("xa-air-opt-l-mod: expected air-mod record");
        false ->
            Fns1 = xa_air_opt_l_fns_loop(xa_air_mod_funcs(Lmod), nil),
            PrivP = xa_air_v_has_attr_p(xa_air_mod_attrs(Lmod), "privileged"),
            Fns = xa_air_l_fix_effects_opts(Fns1, PrivP),
            xa_air_ok(xa_air_mk_mod(xa_air_mod_name(Lmod), xa_air_mod_data(Lmod), Fns, xa_air_mod_attrs(Lmod)))
    end.

%% Self-test helper looking up an optimized function record by name in an AIR module.
xa_air_opt_st_find_fn(Mod, Fname) ->
    xa_air_opt_st_find_fn_loop(xa_air_mod_funcs(Mod), Fname).

%% Tail-recursive function-list search backing xa-air-opt-st-find-fn.
xa_air_opt_st_find_fn_loop(Fns, Fname) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> nil;
        false -> case (xa_air_fn_name(al_car(Fns)) =:= Fname) of
            true -> al_car(Fns);
            false -> xa_air_opt_st_find_fn_loop(al_cdr(Fns), Fname)
        end
    end.

%% Self-test helper counting instructions with a given opcode within a single block.
xa_air_opt_st_count_op_insts(Insts, I, N, Opname, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ok = (al_str(xa_air_inst_op(al_at(Insts, I))) =:= Opname),
            xa_air_opt_st_count_op_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Opname,
                case al_truthy(Ok) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Self-test helper counting total occurrences of an opcode across an AIR function.
xa_air_opt_st_count_op(Fn, Opname) ->
    xa_air_opt_st_count_op_blks(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)), Opname, 0).

%% Tail-recursive block loop backing xa-air-opt-st-count-op.
xa_air_opt_st_count_op_blks(Blocks, B, Nb, Opname, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_opt_st_count_op_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Opname,
                xa_air_opt_st_count_op_insts(Insts, 0, al_len(Insts), Opname, Acc)
            )
    end.

%% Self-test helper returning the first instruction matching an opcode name in a block.
xa_air_opt_st_find_inst_op_loop(Insts, I, N, Opname) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            case (al_str(xa_air_inst_op(Ins)) =:= Opname) of
                true -> Ins;
                false -> xa_air_opt_st_find_inst_op_loop(Insts, al_wrap((I + 1)), N, Opname)
            end
    end.

%% Self-test helper returning the first instruction matching an opcode across a function.
xa_air_opt_st_find_inst(Fn, Opname) ->
    xa_air_opt_st_find_inst_blks(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)), Opname).

%% Tail-recursive block loop backing xa-air-opt-st-find-inst.
xa_air_opt_st_find_inst_blks(Blocks, B, Nb, Opname) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            R = xa_air_opt_st_find_inst_op_loop(Insts, 0, al_len(Insts), Opname),
            case (not (R =:= nil orelse R =:= [])) of
                true -> R;
                false -> xa_air_opt_st_find_inst_blks(Blocks, al_wrap((B + 1)), Nb, Opname)
            end
    end.

%% Self-test helper counting instructions in a block matching an opcode and (key . val) attribute.
xa_air_opt_st_count_attr_insts(Insts, I, N, Opname, Key, Val, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Ah = xa_air_v_get_attr(xa_air_inst_attrs(Ins), Key),
            Ok = ((al_str(xa_air_inst_op(Ins)) =:= Opname) andalso
                (not (Ah =:= nil orelse Ah =:= [])) andalso
                (al_cdr(Ah) =:= Val)),
            xa_air_opt_st_count_attr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Opname,
                Key,
                Val,
                case al_truthy(Ok) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*).
xa_air_opt_st_count_attr(Fn, Opname, Key, Val) ->
    xa_air_opt_st_count_attr_blks(
        xa_air_fn_blocks(Fn),
        0,
        al_len(xa_air_fn_blocks(Fn)),
        Opname,
        Key,
        Val,
        0
    ).

%% Tail-recursive block loop backing xa-air-opt-st-count-attr.
xa_air_opt_st_count_attr_blks(Blocks, B, Nb, Opname, Key, Val, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_opt_st_count_attr_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Opname,
                Key,
                Val,
                xa_air_opt_st_count_attr_insts(Insts, 0, al_len(Insts), Opname, Key, Val, Acc)
            )
    end.

%% Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer.
xa_air_opt_st_has_const_i_p(Fn, Val) ->
    xa_air_opt_st_has_const_blks(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)), Val).

%% Tail-recursive block loop backing xa-air-opt-st-has-const-i-p.
xa_air_opt_st_has_const_blks(Blocks, B, Nb, Val) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_st_has_const_insts(Insts, 0, al_len(Insts), Val)) of
                true -> true;
                false -> xa_air_opt_st_has_const_blks(Blocks, al_wrap((B + 1)), Nb, Val)
            end
    end.

%% Tail-recursive instruction scan checking for (h.const (i val)) inside a single block.
xa_air_opt_st_has_const_insts(Insts, I, N, Val) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            case ((al_str(xa_air_inst_op(Ins)) =:= "h.const") andalso
                al_pairp(xa_air_inst_args(Ins)) andalso
                (xa_air_v_op_tag(al_car(xa_air_inst_args(Ins))) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_car(xa_air_inst_args(Ins))) == Val)) of
                true -> true;
                false -> xa_air_opt_st_has_const_insts(Insts, al_wrap((I + 1)), N, Val)
            end
    end.

%% Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil).
xa_air_opt_st_all_heq_true_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            case (al_str(xa_air_inst_op(Ins)) =:= "h.eq") of
                true ->
                    case (xa_air_inst_args(Ins) =:= [['imm-nil'], ['imm-nil']]) of
                        true -> xa_air_opt_st_all_heq_true_p(Insts, al_wrap((I + 1)), N);
                        false -> nil
                    end;
                false -> xa_air_opt_st_all_heq_true_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Self-test helper returning the target block name of a named block's `jump` terminator, or nil.
xa_air_opt_st_jump_target(Fn, Bname) ->
    B = maps:get(Bname, xa_air_fn_blkidx(Fn), nil),
    case (B =:= nil orelse B =:= []) of
        true -> nil;
        false ->
            Term = xa_air_blk_term(al_at(xa_air_fn_blocks(Fn), B)),
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                (al_str(xa_air_term_op(Term)) =:= "jump") andalso
                (xa_air_v_op_tag(al_car(xa_air_term_args(Term))) =:= 'blk-ref')) of
                true -> xa_air_v_op_arg1(al_car(xa_air_term_args(Term)));
                false -> nil
            end
    end.

%% Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
%% tag extraction and masking stay BigInt-safe.
xa_air_opt_st_jt_bigint_p() ->
    ((xa_air_opt_jt_imm_info(['imm-i', 144115188075855872], nil) =:= al_cons(true, 0)) andalso
        (xa_air_opt_jt_imm_info(['imm-i', -144115188075855872], nil) =:= al_cons(b, -1152921504606846976)) andalso
        al_null(xa_air_opt_jt_imm_info(['imm-i', 1152921504606846976], true)) andalso
        (xa_air_opt_jt_low3(-9223372036854775807) =:= 1) andalso
        (xa_air_opt_jt_and_info(al_cons(b, 9223372036854775807), al_cons(b, 7)) =:= al_cons(b, 7)) andalso
        al_null(xa_air_opt_jt_and_info(al_cons(b, 9223372036854775807), al_cons(b, 12)))).

%% Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise.
xa_air_opt_st_jt_fix_word_p() ->
    Cst = al_cons(#{}, #{}),
    ((xa_air_opt_jt_eval_op("l.fix.word", [['imm-i', 7]], nil, Cst, "val", nil) =:= al_cons(b, 0)) andalso
        (xa_air_opt_jt_eval_op("l.fix.word", [['imm-i', 13]], nil, Cst, "val", nil) =:= al_cons(b, 8)) andalso
        (xa_air_opt_jt_eval_op("l.fix.word", [[var, "w"]], [["w" | al_cons(true, 5)]], Cst, "val", "i64") =:= al_cons(true, 0))).

%% Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width.
xa_air_opt_st_jt_narrow_p() ->
    Cst = al_cons(#{}, #{}),
    Big = [['imm-i', 2147483647], ['imm-i', 1]],
    Cmp = [['imm-i', 2147483648], ['imm-i', 0]],
    (al_null(xa_air_opt_jt_eval_op("l.add", Big, nil, Cst, "i32", "i32")) andalso
        (xa_air_opt_jt_eval_op("l.add", Big, nil, Cst, "i64", "i64") =:= al_cons(b, 2147483648)) andalso
        al_null(xa_air_opt_jt_eval_op("l.lt", Cmp, nil, Cst, "b1", "i32")) andalso
        (xa_air_opt_jt_eval_op("l.lt", Cmp, nil, Cst, "b1", "i64") =:= al_cons(b, 0)) andalso
        al_null(xa_air_opt_jt_eval_op("l.eq", Cmp, nil, Cst, "b1", "i8"))).

%% Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
%% join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
% -spec xa_air_opt_st_wide_blks(integer(), integer(), any()) -> any().
xa_air_opt_st_wide_blks(I, N, Acc) ->
    case (I > N) of
        true -> Acc;
        false ->
            Si = al_str(I),
            Line = case (I =:= N) of
                true -> ("    (block t" ++ Si ++ " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n");
                false -> ("    (block t" ++ Si ++ " ()\n      (= (k" ++ Si ++ " val) (h.const (i " ++ Si ++ ")))\n      (= (c" ++ Si ++ " b1) (h.eq x k" ++ Si ++ "))\n      (br c" ++ Si ++ " (j y) t" ++ al_str(al_wrap((I + 1))) ++ "))\n")
            end,
            xa_air_opt_st_wide_blks(al_wrap((I + 1)), N, (Acc ++ Line))
    end.

%% Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
%% `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
% -spec xa_air_opt_st_jt_dom(any(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_st_jt_dom(Fn, Bn, On, Sn, Un, Fuel) ->
    Blocks = xa_air_fn_blocks(Fn),
    Blkidx = xa_air_fn_blkidx(Fn),
    Rr = xa_air_opt_blks_rpo_opt(Blocks, Blkidx, nil),
    Pm = xa_air_opt_gvn_preds_opt(al_car(Rr), Blocks, Blkidx, #{}, true),
    Idom = xa_air_opt_jt_idom(al_car(Rr), Pm, al_cdr(Rr), #{}, 6),
    al_cons(case (not (Idom =:= nil orelse Idom =:= [])) of
    true ->
        xa_air_opt_jt_dom_ok_p(
            maps:get(Bn, Blkidx, nil),
            maps:get(On, Blkidx, nil),
            maps:get(Sn, Blkidx, nil),
            [maps:get(Un, Blkidx, nil)],
            al_cons(Idom, Pm)
        );
    false -> nil
end, Fuel).

%% Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
%% function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
%% (no fuel spent) instead of the whole dominator chain.
xa_air_opt_st_jt_wide_join_p() ->
    N = 600,
    Src = ("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n" ++ "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n" ++ xa_air_opt_st_wide_blks(0, N, "") ++ "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n" ++ "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" ++ "    (block some () (ret v))))\n"),
    Pr = xa_air_parse_str(Src),
    Fn0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Pr), "w")
    end,
    Dr = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_jt_dom(Fn0, "j", "some", "none", "some", 100)
    end,
    Or1 = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_h_mod(al_cdr(Pr))
    end,
    Fn = case al_truthy(xa_air_err_p(Or1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Or1), "w")
    end,
    ((is_list(Dr) andalso Dr =/= []) andalso
        (al_car(Dr) =:= true) andalso
        (al_cdr(Dr) =:= 100) andalso
        (not (Fn =:= nil orelse Fn =:= [])) andalso
        (xa_air_opt_st_jump_target(Fn, ("t" ++ al_str(N))) =:= "none")).

%% Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
%% merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
xa_air_opt_st_jt_merge_use_p() ->
    Src = ("(air-module jt_merge\n" ++ "  (func m ((x val) (y val)) -> (val)\n" ++ "    (attrs (effects read trap))\n" ++ "    (block entry ((x val) (y val))\n" ++ "      (= (c0 b1) (h.is (kind pair) x))\n" ++ "      (br c0 isp notp))\n" ++ "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" ++ "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" ++ "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" ++ "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n" ++ "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n" ++ "    (block tail ((k val)) (ret v)))\n" ++ "  (func d ((x val) (y val)) -> (val)\n" ++ "    (attrs (effects read trap))\n" ++ "    (block entry ((x val) (y val))\n" ++ "      (= (c0 b1) (h.is (kind pair) x))\n" ++ "      (br c0 isp notp))\n" ++ "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" ++ "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" ++ "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" ++ "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" ++ "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n" ++ "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n" ++ "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n" ++ "    (block fj ((k val)) (ret v))))\n"),
    Pr = xa_air_parse_str(Src),
    M0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Pr), "m")
    end,
    D0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Pr), "d")
    end,
    Mr = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_jt_dom(M0, "join", "full", "empty", "tail", 100)
    end,
    Dr = case (D0 =:= nil orelse D0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_jt_dom(D0, "join", "full", "empty", "fj", 100)
    end,
    Or1 = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_h_mod(al_cdr(Pr))
    end,
    Vr = case al_truthy(xa_air_err_p(Or1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Or1))
    end,
    M1 = case al_truthy(xa_air_err_p(Or1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Or1), "m")
    end,
    D1 = case al_truthy(xa_air_err_p(Or1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Or1), "d")
    end,
    ((is_list(Mr) andalso Mr =/= []) andalso
        al_null(al_car(Mr)) andalso
        (is_list(Dr) andalso Dr =/= []) andalso
        (al_car(Dr) =:= true) andalso
        (not al_null(al_car(Vr))) andalso
        (not (M1 =:= nil orelse M1 =:= [])) andalso
        (not (D1 =:= nil orelse D1 =:= [])) andalso
        (xa_air_opt_st_jump_target(M1, "notp") =:= "join") andalso
        (xa_air_opt_st_jump_target(D1, "notp") =:= "empty")).

%% Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
%% its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
xa_air_opt_st_refold_e2e_p() ->
    H0 = xa_air_lower_str(
        "opt_refold",
        ("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))" ++ " (rf 1)")
    ),
    H1 = case al_truthy(xa_air_err_p(H0)) of
        true -> H0;
        false -> xa_air_opt_h_mod(al_cdr(H0))
    end,
    Hv = case al_truthy(xa_air_err_p(H1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(H1))
    end,
    L0 = case al_truthy(xa_air_err_p(H1)) of
        true -> H1;
        false -> xa_air_h2l_mod(al_cdr(H1))
    end,
    L1 = case al_truthy(xa_air_err_p(L0)) of
        true -> L0;
        false -> xa_air_opt_l_mod(al_cdr(L0))
    end,
    Lv = case al_truthy(xa_air_err_p(L1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(L1))
    end,
    Fn = case al_truthy(xa_air_err_p(H1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(H1), "rf")
    end,
    ((not al_null(al_car(Hv))) andalso
        (not al_null(al_car(Lv))) andalso
        (not (Fn =:= nil orelse Fn =:= [])) andalso
        (xa_air_opt_st_count_op(Fn, "h.is") =:= 0)).

%% Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
%% verify and function `fname` keeps no h.is type test.
xa_air_opt_st_src_folds_p(ModName, Src, Fname) ->
    H0 = xa_air_lower_str(ModName, Src),
    H1 = case al_truthy(xa_air_err_p(H0)) of
        true -> H0;
        false -> xa_air_opt_h_mod(al_cdr(H0))
    end,
    Hv = case al_truthy(xa_air_err_p(H1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(H1))
    end,
    L0 = case al_truthy(xa_air_err_p(H1)) of
        true -> H1;
        false -> xa_air_h2l_mod(al_cdr(H1))
    end,
    L1 = case al_truthy(xa_air_err_p(L0)) of
        true -> L0;
        false -> xa_air_opt_l_mod(al_cdr(L0))
    end,
    Lv = case al_truthy(xa_air_err_p(L1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(L1))
    end,
    Fn = case al_truthy(xa_air_err_p(H1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(H1), Fname)
    end,
    ((not al_null(al_car(Hv))) andalso
        (not al_null(al_car(Lv))) andalso
        (not (Fn =:= nil orelse Fn =:= [])) andalso
        (xa_air_opt_st_count_op(Fn, "h.is") =:= 0)).

%% Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
%% keeps a single live predecessor only once the previous stage's test folds.
% -spec xa_air_opt_st_cascade_lets(integer(), integer(), any()) -> any().
xa_air_opt_st_cascade_lets(I, N, Acc) ->
    case (I > N) of
        true -> Acc;
        false ->
            Pv = ("v" ++ al_str(al_wrap((I - 1)))),
            xa_air_opt_st_cascade_lets(
                al_wrap((I + 1)),
                N,
                (Acc ++ " (let ((v" ++ al_str(I) ++ " (if (i64-vecp " ++ Pv ++ ") y (cons " ++ Pv ++ " z))))")
            )
    end.

%% Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade).
% -spec xa_air_opt_st_repeat_str(any(), integer(), any()) -> any().
xa_air_opt_st_repeat_str(S, K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_opt_st_repeat_str(S, al_wrap((K - 1)), (Acc ++ S))
    end.

%% Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it).
% -spec xa_air_opt_st_cascade_src(integer()) -> any().
xa_air_opt_st_cascade_src(N) ->
    Vn = ("v" ++ al_str(N)),
    ("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0" ++ xa_air_opt_st_cascade_lets(1, N, "") ++ " (if (i64-vecp " ++ Vn ++ ") 1 (if (pairp " ++ Vn ++ ") (car " ++ Vn ++ ") 3))" ++ xa_air_opt_st_repeat_str(")", N, "") ++ "))) (casc nil 1 2)").

%% Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
%% type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
%% AIR-L verifies instead of rejecting a header load on a statically known pair.
xa_air_opt_st_refold_cascade_p() ->
    case al_truthy(xa_air_opt_st_src_folds_p(
        "opt_refold2",
        ("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0" ++ " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))" ++ " (worker nil 1 2)"),
        "worker"
    )) of
        true ->
            xa_air_opt_st_src_folds_p("opt_refold24", xa_air_opt_st_cascade_src(24), "casc");
        false -> nil
    end.

%% Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
%% false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
%% included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
%% `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
xa_air_opt_st_facts_dead_edge_p() ->
    Src = ("(air-module dedge\n" ++ "  (func f ((x val) (y val) (z val)) -> (val)\n" ++ "    (attrs (effects read alloc move hp trap))\n" ++ "    (block entry ((x val) (y val) (z val))\n" ++ "      (= (p val) (h.cons x y))\n" ++ "      (= (c1 b1) (h.is (kind i64-vec) p))\n" ++ "      (br c1 a b))\n" ++ "    (block a () (jump a2))\n" ++ "    (block a2 () (jump (j y)))\n" ++ "    (block b ()\n" ++ "      (= (k val) (h.check (kind pair) z))\n" ++ "      (= (q val) (h.cons p k))\n" ++ "      (jump (j q)))\n" ++ "    (block j ((v val))\n" ++ "      (= (k2 val) (h.check (kind pair) z))\n" ++ "      (= (c2 b1) (h.is (kind i64-vec) v))\n" ++ "      (br c2 t2 f2))\n" ++ "    (block t2 () (ret k2))\n" ++ "    (block f2 () (ret v)))\n" ++ "  (func g ((x val) (y val) (z val)) -> (val)\n" ++ "    (attrs (effects read alloc move hp trap))\n" ++ "    (block entry ((x val) (y val) (z val))\n" ++ "      (= (c1 b1) (h.is (kind i64-vec) x))\n" ++ "      (br c1 a b))\n" ++ "    (block a () (jump (j y)))\n" ++ "    (block b ()\n" ++ "      (= (q val) (h.cons x z))\n" ++ "      (jump (j q)))\n" ++ "    (block j ((v val))\n" ++ "      (= (c2 b1) (h.is (kind i64-vec) v))\n" ++ "      (br c2 t2 f2))\n" ++ "    (block t2 () (ret y))\n" ++ "    (block f2 () (ret v))))\n"),
    Pr = xa_air_parse_str(Src),
    M0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> al_cdr(Pr)
    end,
    F0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M0, "f")
    end,
    G0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M0, "g")
    end,
    F1 = case (F0 =:= nil orelse F0 =:= []) of
        true -> nil;
        false -> xa_air_opt_h_facts(F0)
    end,
    G1 = case (G0 =:= nil orelse G0 =:= []) of
        true -> nil;
        false -> xa_air_opt_h_facts(G0)
    end,
    Vr = case ((F1 =:= nil orelse F1 =:= []) orelse (G1 =:= nil orelse G1 =:= [])) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), [F1, G1], xa_air_mod_attrs(M0)))
    end,
    ((not al_null(al_car(Vr))) andalso
        (xa_air_opt_st_count_op(F1, "h.is") =:= 0) andalso
        (xa_air_opt_st_count_op(F1, "h.check") =:= 1) andalso
        (xa_air_opt_st_count_op(G1, "h.is") =:= 2)).

%% Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
%% constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
%% one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
xa_air_opt_st_refold_repeat_p() ->
    Src = ("(air-module rrep\n" ++ "  (func g ((x val) (y val)) -> (val)\n" ++ "    (attrs (effects read alloc move hp trap))\n" ++ "    (block entry ((x val) (y val))\n" ++ "      (= (p val) (h.cons x y))\n" ++ "      (= (cp b1) (h.is (kind pair) p))\n" ++ "      (= (k1 val) (h.const (i 1)))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c b1) (h.eq k1 k2))\n" ++ "      (br c a b))\n" ++ "    (block a () (jump (j y)))\n" ++ "    (block b () (jump (j p)))\n" ++ "    (block j ((v val))\n" ++ "      (= (c2 b1) (h.is (kind i64-vec) v))\n" ++ "      (br c2 t2 f2))\n" ++ "    (block t2 () (ret y))\n" ++ "    (block f2 () (ret v))))\n"),
    Pr = xa_air_parse_str(Src),
    M0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> al_cdr(Pr)
    end,
    F0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M0, "g")
    end,
    Rf = case (F0 =:= nil orelse F0 =:= []) of
        true -> nil;
        false -> xa_air_opt_h_refold(xa_air_fn_blocks(F0), xa_air_fn_blkidx(F0))
    end,
    F1 = case (is_list(Rf) andalso Rf =/= []) of
        true -> xa_air_opt_rebuild_fn(F0, al_car(Rf));
        false -> nil
    end,
    Vr = case (F1 =:= nil orelse F1 =:= []) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), [F1], xa_air_mod_attrs(M0)))
    end,
    ((is_list(Rf) andalso Rf =/= []) andalso
        (al_cdr(Rf) =:= true) andalso
        (not al_null(al_car(Vr))) andalso
        (xa_air_opt_st_count_op(F1, "h.is") =:= 0) andalso
        al_null(maps:get("a", xa_air_fn_blkidx(F1), nil))).

%% Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
%% here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
%% successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
xa_air_opt_st_jt_entry_other_p() ->
    Src = ("(air-module ce1\n" ++ "  (func bad_entry ((x val) (y val)) -> (val)\n" ++ "    (attrs (effects read trap div))\n" ++ "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n" ++ "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n" ++ "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n" ++ "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n" ++ "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n" ++ "    (block u () (ret k))))\n"),
    Pr = xa_air_parse_str(Src),
    V0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Pr))
    end,
    F0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Pr), "bad_entry")
    end,
    Dr = case (F0 =:= nil orelse F0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_jt_dom(F0, "join", "entry", "s", "u", 100)
    end,
    Or1 = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_h_mod(al_cdr(Pr))
    end,
    V1 = case al_truthy(xa_air_err_p(Or1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Or1))
    end,
    F1 = case al_truthy(xa_air_err_p(Or1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Or1), "bad_entry")
    end,
    ((not al_null(al_car(V0))) andalso
        (is_list(Dr) andalso Dr =/= []) andalso
        al_null(al_car(Dr)) andalso
        (not al_null(al_car(V1))) andalso
        (not (F1 =:= nil orelse F1 =:= [])) andalso
        (xa_air_opt_st_jump_target(F1, "notp") =:= "join")).

%% Converts a self-test boolean assertion into nil on pass or the check's name string on failure.
xa_air_opt_st_check(Ok, Name) ->
    case al_truthy(Ok) of
        true -> nil;
        false -> Name
    end.

%% Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops.
xa_air_opt_st_chain_blks(I, N, Acc) ->
    case (I > N) of
        true -> Acc;
        false ->
            Si = al_str(I),
            Sn = al_str(al_wrap((I + 1))),
            Line = case (I =:= N) of
                true -> ("    (block b" ++ Si ++ " ((p" ++ Si ++ " i64)) (ret p" ++ Si ++ ")))\n");
                false -> ("    (block b" ++ Si ++ " ((p" ++ Si ++ " i64)) (jump (b" ++ Sn ++ " p" ++ Si ++ ")))\n")
            end,
            xa_air_opt_st_chain_blks(al_wrap((I + 1)), N, (Acc ++ Line))
    end.

%% Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification.
xa_air_opt_st_long_chain_p() ->
    Src = ("(air-module chain68\n  (func f ((x i64)) -> (i64)\n" ++ "    (block entry ((x i64)) (jump (b1 x)))\n" ++ xa_air_opt_st_chain_blks(1, 68, "") ++ ")\n"),
    Pr = xa_air_parse_str(Src),
    Or1 = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_l_mod(al_cdr(Pr))
    end,
    Vr = case al_truthy(xa_air_err_p(Or1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Or1))
    end,
    Fn = case al_truthy(xa_air_err_p(Or1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Or1), "f")
    end,
    ((not al_null(al_car(Vr))) andalso
        (not (Fn =:= nil orelse Fn =:= [])) andalso
        (al_len(xa_air_fn_blocks(Fn)) =:= 1)).

%% Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks.
xa_air_opt_st_call_specialization_p() ->
    R = xa_air_lower_str(
        "call-test",
        ("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n" ++ "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n" ++ "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n" ++ "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n" ++ "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n" ++ "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n" ++ "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
    ),
    Fs = case al_truthy(xa_air_err_p(R)) of
        true -> nil;
        false -> xa_air_mod_funcs(al_cdr(R))
    end,
    F1 = xa_air_opt_h_known_clo_local(Fs),
    M = xa_air_mk_mod("call-test", nil, F1, nil),
    S = xa_air_opt_st_find_fn(M, "s"),
    Tt = xa_air_opt_st_find_fn(M, "tt"),
    Gg = xa_air_opt_st_find_fn(M, "gg"),
    Cap = xa_air_opt_st_find_fn(M, "cap"),
    Bad = xa_air_opt_st_find_fn(M, "bad"),
    Mv = xa_air_opt_st_find_fn(M, "mv"),
    Keep = xa_air_opt_st_find_fn(M, "keep"),
    case al_truthy(S) of
        true ->
            case al_truthy(Tt) of
                true ->
                    case al_truthy(Gg) of
                        true ->
                            case al_truthy(Cap) of
                                true ->
                                    case al_truthy(Bad) of
                                        true ->
                                            case al_truthy(Mv) of
                                                true ->
                                                    case al_truthy(Keep) of
                                                        true ->
                                                            ((xa_air_opt_st_count_op(S, "call") =:= 1) andalso
                                                                (xa_air_opt_st_count_op(S, "h.clo.new") =:= 0) andalso
                                                                (xa_air_term_op(xa_air_blk_term(al_at(xa_air_fn_blocks(Tt), 0))) =:= "tailcall") andalso
                                                                al_null(xa_air_term_attrs(xa_air_blk_term(al_at(xa_air_fn_blocks(Tt), 0)))) andalso
                                                                (xa_air_term_attrs(xa_air_blk_term(al_at(xa_air_fn_blocks(Gg), 0))) =:= [["ret-guard", "fix"]]) andalso
                                                                (xa_air_opt_st_count_op(Cap, "h.clo.new") =:= 1) andalso
                                                                (xa_air_opt_st_count_op(Bad, "h.clo.new") =:= 1) andalso
                                                                (xa_air_opt_st_count_op(Mv, "h.clo.new") =:= 1) andalso
                                                                (xa_air_opt_st_count_op(Keep, "h.clo.new") =:= 1));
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

%% Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion.
xa_air_opt_st_dce_vector_p() ->
    Keep1 = xa_air_mk_inst([["v1", "i64"]], "l.add", [['imm-i', 1], ['imm-i', 2]], nil, nil, nil),
    Dead = xa_air_mk_inst([["v2", "i64"]], "l.add", [['imm-i', 3], ['imm-i', 4]], nil, nil, nil),
    Keep2 = xa_air_mk_inst([["v3", "i64"]], "l.add", [['imm-i', 5], ['imm-i', 6]], nil, nil, nil),
    Keep3 = xa_air_mk_inst([["v4", "i64"]], "l.add", [['imm-i', 7], ['imm-i', 8]], nil, nil, nil),
    Insts = al_vec([Keep1, Dead, Keep2, Keep3]),
    Uses = #{"v1" => 1, "v3" => 1, "v4" => 1},
    Filtered = xa_air_opt_dce_filter_rev(Insts, 3, Uses, nil, nil),
    Kept = xa_air_opt_dce_filter_rev(Insts, 3, al_put(Uses, "v2", 1), nil, nil),
    ((al_car(Filtered) =:= al_vec([Keep1, Keep2, Keep3])) andalso
        (al_car(Kept) =:= Insts) andalso
        al_null(al_nth(2, Kept))).

%% Check every current shortcut member against the authoritative effects/flags, not the optimized path itself.
xa_air_opt_st_shortcuts_p(Ops) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false ->
            Op = al_car(Ops),
            Info = xa_air_op_info(Op),
            Pure = xa_air_opt_dce_pure_fast_p(Op),
            case (not (Info =:= nil orelse Info =:= [])) of
                true ->
                    case al_truthy(xa_air_opt_gvn_nonbarrier_fast_p(Op)) of
                        true ->
                            case (not al_truthy(xa_air_opt_gvn_barrier_p(Op, ['test-metadata']))) of
                                true ->
                                    case ((not al_truthy(Pure)) orelse
                                        ((al_nth(4, Info) =:= 0) andalso
                                            (al_nth(5, Info) =:= 0) andalso
                                            (not al_truthy(xa_air_opt_protected_op_p(Op))))) of
                                        true ->
                                            xa_air_opt_st_shortcuts_p(al_cdr(Ops));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset.
xa_air_opt_st_op_shortcuts_p() ->
    xa_air_opt_st_shortcuts_p(
        [
            "h.const",
            "h.car",
            "h.cdr",
            "h.eq",
            "h.fx.add",
            "h.fx.sub",
            "h.fx.mul",
            "h.fx.and",
            "h.fx.or",
            "h.fx.xor",
            "h.fx.shl",
            "h.fx.shr",
            "h.fx.eq",
            "h.fx.lt",
            "h.fx.gt",
            "h.fx.le",
            "h.fx.ge",
            "h.is",
            "h.null?",
            "h.refine",
            "h.str.len",
            "h.str.byte",
            "h.vec.len",
            "h.vec.ref",
            "l.add",
            "l.and",
            "l.add.ovf",
            "l.eq",
            "l.fix.word",
            "l.fadd",
            "l.fsub",
            "l.fmul",
            "l.fdiv",
            "l.fsqrt",
            "l.fma",
            "l.fcmp",
            "l.gt",
            "l.ge",
            "l.load",
            "l.loadx",
            "l.load.imm",
            "l.lt",
            "l.le",
            "l.mul",
            "l.mul.ovf",
            "l.ne",
            "l.neg",
            "l.not",
            "l.or",
            "l.sub",
            "l.sub.ovf",
            "l.shl",
            "l.shr",
            "l.sar",
            "l.select",
            "l.sext",
            "l.tag",
            "l.tc.load",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "l.val.bits",
            "l.xor",
            "l.zext"
        ]
    ).

%% Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge.
xa_air_opt_st_gvn_precomputed_complement_p() ->
    Lt = "h.fxcmp.lt:vi:x:0",
    Ge = "h.fxcmp.ge:vi:x:0",
    Av = xa_air_opt_pmap_add(
        xa_air_opt_pmap_add(xa_air_opt_pmap_empty(), Lt, ["lt", "b1", nil]),
        Ge,
        ["ge", "b1", nil]
    ),
    State = [Av | [Lt, "taken", "untaken"]],
    Tests = #{"lt" => Lt, "ge" => Ge},
    Term = xa_air_mk_term(
        "br",
        [[var, "ge"], ['blk-ref', "yes", [[var, "x"]]], ['blk-ref', "no", [[var, "y"]]]],
        nil,
        nil
    ),
    Yes = xa_air_opt_gvn_in_edge(State, "untaken"),
    No = xa_air_opt_gvn_in_edge(State, "taken"),
    Jyes = xa_air_opt_gvn_term(Term, Yes, Tests),
    Jno = xa_air_opt_gvn_term(Term, No, Tests),
    ((xa_air_term_op(Jyes) =:= "jump") andalso
        (xa_air_term_args(Jyes) =:= [['blk-ref', "yes", [[var, "x"]]]]) andalso
        (xa_air_term_op(Jno) =:= "jump") andalso
        (xa_air_term_args(Jno) =:= [['blk-ref', "no", [[var, "y"]]]]) andalso
        (Term =:= xa_air_opt_gvn_term(Term, xa_air_opt_pmap_inter(Yes, No), Tests))).

%% Verify that two successive fusions keep all three joins' edge values in SSA order.
xa_air_opt_st_fd_chain_p() ->
    Src = ("(air-module fd_chain\n" ++ "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n" ++ "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n" ++ "    (block h1 () (jump j1 x))\n" ++ "    (block c1 () (jump j1 y))\n" ++ "    (block j1 ((a i64)) (br test h2 c2))\n" ++ "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n" ++ "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n" ++ "    (block j2 ((b i64)) (br test h3 c3))\n" ++ "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n" ++ "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n" ++ "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))"),
    Pr = xa_air_parse_str(Src),
    M = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> al_cdr(Pr)
    end,
    Fn = case (M =:= nil orelse M =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M, "f")
    end,
    case al_truthy(Fn) of
        true ->
            case al_truthy(al_car(xa_air_verify_mod(M))) of
                true ->
                    begin
                        Idx = xa_air_fn_blkidx(Fn),
                        Fd = xa_air_opt_l_fuse_diamonds_core(xa_air_fn_blocks(Fn), Idx, nil, nil),
                        P = xa_air_opt_prune_unreachable_core(al_car(Fd), Idx),
                        F = xa_air_opt_rebuild_fn(Fn, al_nth(0, P)),
                        J = maps:get("j3", xa_air_fn_blkidx(F), nil),
                        case al_truthy(al_cdr(Fd)) of
                            true ->
                                case (al_len(xa_air_fn_blocks(F)) =:= 4) of
                                    true ->
                                        case (not (J =:= nil orelse J =:= [])) of
                                            true ->
                                                case (xa_air_blk_params(al_at(xa_air_fn_blocks(F), J)) =:= [["a", "i64", nil], ["b", "i64", nil], ["r", "i64", nil]]) of
                                                    true ->
                                                        al_car(xa_air_verify_mod(xa_air_mk_mod("fd_chain", nil, [F], nil)));
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% End-to-end optimizer self-test suite verifying AIR-H (facts, check elision, catch isolation, subkinds, cfold,
%% inlining/caps), AIR-L (strength reduction, div/rem, tag0, f64 box forwarding, jump threading, coalescing), and H->L.
xa_air_opt_selftest() ->
    HSrc = ("(air-module opt_h_test\n" ++ "  (func h_facts ((a val) (b val)) -> (val)\n" ++ "    (attrs (effects alloc trap))\n" ++ "    (block entry ((a val) (b val))\n" ++ "      (= (s val) (h.fx.add a b))\n" ++ "      (= (s2 val) (h.check (kind fix) s))\n" ++ "      (= (c0 b1) (h.is (kind fix) s2))\n" ++ "      (br c0 ok dead))\n" ++ "    (block ok ()\n" ++ "      (= (p val) (h.cons s2 b))\n" ++ "      (= (p2 val) (h.check (kind pair) p))\n" ++ "      (= (np b1) (h.null? p2))\n" ++ "      (br np dead ok2))\n" ++ "    (block ok2 ()\n" ++ "      (= (v val) (h.vec.new s2 b))\n" ++ "      (= (v2 val) (h.check (kind vec) v))\n" ++ "      (ret v2))\n" ++ "    (block dead ()\n" ++ "      (= (z val) (h.const (i 99)))\n" ++ "      (ret z)))\n" ++ "  (func h_refine_no_hoist ((x val)) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (c0 b1) (h.is (kind pair) x))\n" ++ "      (br c0 then_b else_b))\n" ++ "    (block then_b ()\n" ++ "      (= (xr val) (h.refine x (fact (kind pair))))\n" ++ "      (= (xc val) (h.check (kind pair) xr))\n" ++ "      (ret xc))\n" ++ "    (block else_b ()\n" ++ "      (= (xe val) (h.check (kind pair) x))\n" ++ "      (ret xe)))\n" ++ "  (func h_caret_names ((x val)) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (^r b1) (h.null? x))\n" ++ "      (= (r val) (h.cdr x))\n" ++ "      (br ^r none some))\n" ++ "    (block none ()\n" ++ "      (= (e val) (h.const (i 0)))\n" ++ "      (ret e))\n" ++ "    (block some () (ret r)))\n" ++ "  (func h_jt_join ((x val)) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (c0 b1) (h.is (kind pair) x))\n" ++ "      (br c0 isp notp))\n" ++ "    (block isp ()\n" ++ "      (= (hd val) (h.car x))\n" ++ "      (jump (join hd)))\n" ++ "    (block notp ()\n" ++ "      (= (nv val) (h.const nil))\n" ++ "      (jump (join nv)))\n" ++ "    (block join ((v val))\n" ++ "      (= (z b1) (h.null? v))\n" ++ "      (br z empty full))\n" ++ "    (block empty ()\n" ++ "      (= (e val) (h.const (i 0)))\n" ++ "      (ret e))\n" ++ "    (block full () (ret v)))\n" ++ "  (func h_jt_loop ((x val)) -> (val)\n" ++ "    (attrs (effects alloc move hp trap div))\n" ++ "    (block entry ((x val))\n" ++ "      (= (z val) (h.const (i 0)))\n" ++ "      (= (one val) (h.const (i 1)))\n" ++ "      (= (empty val) (h.const nil))\n" ++ "      (= (start b1) (h.eq z z))\n" ++ "      (= (gate b1) (h.null? x))\n" ++ "      (br gate skip (head start empty z)))\n" ++ "    (block skip () (ret z))\n" ++ "    (block head ((prev b1) (v val) (n val))\n" ++ "      (= (next b1) (h.null? v))\n" ++ "      (br prev body (done n)))\n" ++ "    (block body ()\n" ++ "      (= (m val) (h.add n one))\n" ++ "      (jump (head next z m)))\n" ++ "    (block done ((total val)) (ret total)))\n" ++ "  (func h_cc_chain ((x val)) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (r val) (h.cdr x))\n" ++ "      (= (z b1) (h.null? r))\n" ++ "      (br z none some))\n" ++ "    (block none ()\n" ++ "      (= (e val) (h.const (i 0)))\n" ++ "      (ret e))\n" ++ "    (block some ()\n" ++ "      (= (a val) (h.car x))\n" ++ "      (ret a)))\n" ++ "  (func h_eq_facts ((x val) (y val)) -> (val)\n" ++ "    (attrs (effects alloc trap))\n" ++ "    (block entry ((x val) (y val))\n" ++ "      (= (p val) (h.cons y y))\n" ++ "      (= (e b1) (h.eq x p))\n" ++ "      (br e same diff))\n" ++ "    (block same ()\n" ++ "      (= (a val) (h.car x))\n" ++ "      (ret a))\n" ++ "    (block diff () (ret y)))\n" ++ "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n" ++ "    (block entry ((x val) (f b1))\n" ++ "      (= (a val) (h.car x))\n" ++ "      (br f yes no))\n" ++ "    (block yes () (jump join))\n" ++ "    (block no () (jump join))\n" ++ "    (block join ()\n" ++ "      (= (b val) (h.car x))\n" ++ "      (ret a b)))\n" ++ "  (func h_gvn_false ((x val)) -> (b1)\n" ++ "    (block entry ((x val))\n" ++ "      (= (a b1) (h.is (kind pair) x))\n" ++ "      (br a yes no))\n" ++ "    (block yes () (ret a))\n" ++ "    (block no ()\n" ++ "      (= (b b1) (h.is (kind pair) x))\n" ++ "      (ret b)))\n" ++ "  (func h_cfold_wrap ((x val)) -> (val)\n" ++ "    (attrs (effects alloc trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (hi val) (h.const (i 1152921504606846975)))\n" ++ "      (= (one val) (h.const (i 1)))\n" ++ "      (= (w val) (h.fx.add hi one))\n" ++ "      (= (big val) (h.add hi one))\n" ++ "      (= (c0 b1) (h.fx.lt w one))\n" ++ "      (br c0 yes_b no_b))\n" ++ "    (block yes_b ()\n" ++ "      (= (s val) (h.fx.add w big))\n" ++ "      (ret s))\n" ++ "    (block no_b ()\n" ++ "      (ret big)))\n" ++ "  (func h_catch_keep () -> (val)\n" ++ "    (attrs (effects alloc move hp trap))\n" ++ "    (block entry ()\n" ++ "      (h.catch.enter (blk hnd))\n" ++ "      (= (c b1) (h.eq nil nil))\n" ++ "      (br c ok dead))\n" ++ "    (block ok ()\n" ++ "      (h.catch.exit)\n" ++ "      (= (r val) (h.const (i 7)))\n" ++ "      (ret r))\n" ++ "    (block dead ()\n" ++ "      (h.catch.exit)\n" ++ "      (= (d val) (h.const (i 8)))\n" ++ "      (ret d))\n" ++ "    (block hnd ((hv val)) (attrs handler)\n" ++ "      (ret hv)))\n" ++ "  (func catch_leak ((x val)) -> (val)\n" ++ "    (attrs (effects alloc move hp trap))\n" ++ "    (block entry ((x val))\n" ++ "      (h.catch.enter (blk hnd))\n" ++ "      (= (r val) (call may_throw))\n" ++ "      (= (xf val) (h.check (kind fix) x))\n" ++ "      (h.catch.exit)\n" ++ "      (ret xf))\n" ++ "    (block hnd ((hv val)) (attrs handler)\n" ++ "      (= (x2 val) (h.check (kind fix) x))\n" ++ "      (ret x2)))\n" ++ "  (func vec_subkind ((s val)) -> (b1)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((s val))\n" ++ "      (= (v val) (h.check (kind vec) s))\n" ++ "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n" ++ "      (ret is_rf)))\n" ++ "  (func h_eq_t_sym () -> (b1 b1)\n" ++ "    (block entry ()\n" ++ "      (= (ct val) (h.const t))\n" ++ "      (= (cst val) (h.const (sym t)))\n" ++ "      (= (e1 b1) (h.eq ct cst))\n" ++ "      (= (cfoo_u val) (h.const (sym FOO)))\n" ++ "      (= (cfoo_l val) (h.const (sym foo)))\n" ++ "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n" ++ "      (ret e1 e2)))\n" ++ "  (func h_inl_leaf ((x val)) -> (val)\n" ++ "    (attrs (effects alloc trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (c1 val) (h.const (i 1)))\n" ++ "      (= (r val) (h.fx.add x c1))\n" ++ "      (ret r)))\n" ++ "  (func h_inl_ret_nil ((x val)) -> (val)\n" ++ "    (block entry ((x val))\n" ++ "      (ret nil)))\n" ++ "  (func h_inl_noinline ((x val)) -> (val)\n" ++ "    (attrs noinline)\n" ++ "    (block entry ((x val))\n" ++ "      (ret x)))\n" ++ "  (func h_inl_cap_io ((x val)) -> (val)\n" ++ "    (attrs (caps io))\n" ++ "    (block entry ((x val))\n" ++ "      (ret x)))\n" ++ "  (func h_inl_2blk ((x val)) -> (val)\n" ++ "    (block entry ((x val))\n" ++ "      (jump (done x)))\n" ++ "    (block done ((y val))\n" ++ "      (ret y)))\n" ++ "  (func h_inl_diamond ((x val)) -> (val)\n" ++ "    (block entry ((x val))\n" ++ "      (= (c b1) (h.null? x))\n" ++ "      (br c tb fb))\n" ++ "    (block tb ()\n" ++ "      (= (t0 val) (h.const (i 10)))\n" ++ "      (jump (join t0)))\n" ++ "    (block fb ()\n" ++ "      (= (f0 val) (h.const (i 20)))\n" ++ "      (jump (join f0)))\n" ++ "    (block join ((res val))\n" ++ "      (ret res)))\n" ++ "  (func h_inl_loop ((x val)) -> (val)\n" ++ "    (block entry ((x val))\n" ++ "      (jump (hdr x)))\n" ++ "    (block hdr ((v val))\n" ++ "      (= (c b1) (h.null? v))\n" ++ "      (br c done hdr_loop))\n" ++ "    (block hdr_loop ()\n" ++ "      (jump (hdr v)))\n" ++ "    (block done ()\n" ++ "      (ret x)))\n" ++ "  (func h_inl_mv ((x val)) -> (val val)\n" ++ "    (block entry ((x val))\n" ++ "      (jump (done x)))\n" ++ "    (block done ((y val))\n" ++ "      (ret y x)))\n" ++ "  (func h_inl_caller ((a val) (b val)) -> (val val)\n" ++ "    (attrs (effects read write alloc move hp trap) (caps))\n" ++ "    (block entry ((a val) (b val))\n" ++ "      (= (r1 val) (call (sym h_inl_leaf) a))\n" ++ "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n" ++ "      (= (r3 val) (call (sym h_inl_noinline) r1))\n" ++ "      (= (r4 val) (call (sym h_inl_2blk) r2))\n" ++ "      (= (r5 val) (call (sym h_inl_diamond) r4))\n" ++ "      (= (r6 val) (h.cons r3 r5))\n" ++ "      (ret r6 r1)))\n" ++ "  (func h_inl_rej_multi ((x val)) -> (val val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val))\n" ++ "      (= (a val) (call (sym h_inl_loop) x))\n" ++ "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n" ++ "      (ret b c)))\n" ++ "  (func h_fxshr_add_fix ((x val)) -> (val val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x val))\n" ++ "      (= (xf val) (h.check (kind fix) x))\n" ++ "      (= (k1 val) (h.const (i 1)))\n" ++ "      (= (sh val) (h.fx.shr xf k1))\n" ++ "      (= (c1 val) (h.const (i 10)))\n" ++ "      (= (c5 val) (h.const (i 5)))\n" ++ "      (= (s1 val) (h.add sh c1))\n" ++ "      (= (s2 val) (h.sub c5 sh))\n" ++ "      (= (c2 val) (h.check (kind fix) s1))\n" ++ "      (= (c3 val) (h.check (kind fix) s2))\n" ++ "      (ret c2 c3)))\n" ++ "  (func h_inl_self ((n val)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((n val))\n" ++ "      (= (r val) (call (sym h_inl_self) n))\n" ++ "      (ret r)))\n" ++ "  (func h_inl_cap_ok ((a val)) -> (val)\n" ++ "    (attrs (effects trap) (caps io))\n" ++ "    (block entry ((a val))\n" ++ "      (= (r val) (call (sym h_inl_cap_io) a))\n" ++ "      (ret r)))\n" ++ "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n" ++ "    (attrs (effects read write alloc move hp trap div sync))\n" ++ "    (block entry ((a val) (b val))\n" ++ "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n" ++ "      (= (fc val) (h.check (kind f64) f))\n" ++ "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n" ++ "      (= (sc val) (h.check (kind string) s))\n" ++ "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n" ++ "      (= (nc val) (h.check (kind fix) n))\n" ++ "      (= (m val) (call.rt (sym rt_b_make_map)))\n" ++ "      (= (mc val) (h.check (kind map) m))\n" ++ "      (= (y val) (call.rt (sym rt_b_sym) sc))\n" ++ "      (= (yc val) (h.check (kind symbol) y))\n" ++ "      (ret fc sc nc mc yc))))\n"),
    Hp = xa_air_parse_str(HSrc),
    Hr = case al_truthy(xa_air_err_p(Hp)) of
        true -> Hp;
        false -> xa_air_opt_h_mod(al_cdr(Hp))
    end,
    Hmod = case al_truthy(xa_air_err_p(Hr)) of
        true -> nil;
        false -> al_cdr(Hr)
    end,
    Hver = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> [nil, ["parse/opt error"]];
        false -> xa_air_verify_mod(Hmod)
    end,
    FnHf = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_facts")
    end,
    FnHn = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_refine_no_hoist")
    end,
    FnHc = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_cfold_wrap")
    end,
    FnHk = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_catch_keep")
    end,
    FnCl = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "catch_leak")
    end,
    FnVs = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "vec_subkind")
    end,
    FnEq = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_eq_t_sym")
    end,
    FnInlc = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_inl_caller")
    end,
    FnInls = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_inl_self")
    end,
    FnInlio = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_inl_cap_ok")
    end,
    FnInlrj = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_inl_rej_multi")
    end,
    FnFxshr = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_fxshr_add_fix")
    end,
    FnRtf = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_rt_facts")
    end,
    ClHndInsts = case ((not (FnCl =:= nil orelse FnCl =:= [])) andalso (al_len(xa_air_fn_blocks(FnCl)) >= 2)) of
        true -> xa_air_blk_insts(al_at(xa_air_fn_blocks(FnCl), 1));
        false -> nil
    end,
    ClHndChkKept = ((not (ClHndInsts =:= nil orelse ClHndInsts =:= [])) andalso
        (xa_air_opt_st_count_op_insts(ClHndInsts, 0, al_len(ClHndInsts), "h.check", 0) =:= 1)),
    EqInsts = case ((not (FnEq =:= nil orelse FnEq =:= [])) andalso (al_len(xa_air_fn_blocks(FnEq)) >= 1)) of
        true -> xa_air_blk_insts(al_at(xa_air_fn_blocks(FnEq), 0));
        false -> nil
    end,
    RefinedFlist = [["kind", "vec"], ["kind", "raw-f64-struct"]],
    FxInst = case (FnHf =:= nil orelse FnHf =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_inst(FnHf, "h.fx.add")
    end,
    ConsInst = case (FnHf =:= nil orelse FnHf =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_inst(FnHf, "h.cons")
    end,
    VecInst = case (FnHf =:= nil orelse FnHf =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_inst(FnHf, "h.vec.new")
    end,
    LSrc = ("(air-module opt_l_test\n" ++ "  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x i64) (fv val fix))\n" ++ "      (= (w0 i64) (l.val.bits fv))\n" ++ "      (= (w1 i64) (l.mul x (i 8)))\n" ++ "      (= (w2 i64) (l.add w0 w1))\n" ++ "      (= (w3 i64) (l.add w2 (i 0)))\n" ++ "      (= (fx0 val) (l.fix.word w3))\n" ++ "      (= (rt1 i64) (l.val.bits fx0))\n" ++ "      (= (rt2 val) (l.fix.word w0))\n" ++ "      (= (dead i64) (l.add (i 10) (i 20)))\n" ++ "      (= (cmp b1) (l.lt (i 3) (i 5)))\n" ++ "      (br cmp pt deadb))\n" ++ "    (block pt ()\n" ++ "      (jump (done fx0 rt2 rt1)))\n" ++ "    (block deadb ()\n" ++ "      (= (z i64) (l.sdiv x (i 0)))\n" ++ "      (ret fv fv x))\n" ++ "    (block done ((r0 val) (r1 val) (r2 i64))\n" ++ "      (ret r0 r1 r2)))\n" ++ "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n" ++ "    (attrs (effects alloc move hp))\n" ++ "    (block entry ((a val) (b val) (c val))\n" ++ "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p1 (i 8) a)\n" ++ "      (l.store (type val) p1 (i 16) b)\n" ++ "      (= (v1 val) (l.tag p1 (i 1)))\n" ++ "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p2 (i 8) v1)\n" ++ "      (l.store (type val) p2 (i 16) c)\n" ++ "      (= (v2 val) (l.tag p2 (i 1)))\n" ++ "      (ret v2)))\n" ++ "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n" ++ "    (attrs (effects alloc move hp trap))\n" ++ "    (block entry ((a val) (b val) (d i64) (d2 i64))\n" ++ "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p1 (i 8) a)\n" ++ "      (l.store (type val) p1 (i 16) b)\n" ++ "      (= (v1 val) (l.tag p1 (i 1)))\n" ++ "      (= (q i64) (l.sdiv d d2))\n" ++ "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p2 (i 8) v1)\n" ++ "      (l.store (type val) p2 (i 16) b)\n" ++ "      (= (v2 val) (l.tag p2 (i 1)))\n" ++ "      (ret v2)))\n" ++ "  (func l_valbits_const ((x i64)) -> (i64)\n" ++ "    (block entry ((x i64))\n" ++ "      (= (c8 val) (h.const (i 8)))\n" ++ "      (= (w8 i64) (l.val.bits c8))\n" ++ "      (= (m i64) (l.mul x w8))\n" ++ "      (= (c0 val) (h.const (i 0)))\n" ++ "      (= (w0 i64) (l.val.bits c0))\n" ++ "      (= (r i64) (l.add m w0))\n" ++ "      (= (cn val) (h.const nil))\n" ++ "      (= (wn i64) (l.val.bits cn))\n" ++ "      (= (rn b1) (l.eq wn (i 7)))\n" ++ "      (br rn then_b else_b))\n" ++ "    (block then_b ()\n" ++ "      (ret r))\n" ++ "    (block else_b ()\n" ++ "      (ret x)))\n" ++ "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x i64) (y i32))\n" ++ "      (= (q8 i64) (l.udiv x (i 8)))\n" ++ "      (= (r8 i64) (l.urem x (i 8)))\n" ++ "      (= (q3 i64) (l.udiv x (i 3)))\n" ++ "      (= (r7 i64) (l.urem x (i 7)))\n" ++ "      (= (q0 i64) (l.udiv x (i 0)))\n" ++ "      (= (q32 i32) (l.udiv y (i 3)))\n" ++ "      (ret q8 r8 q3 r7 q0 q32)))\n" ++ "  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n" ++ "    (block entry ((a f64) (b f64) (flag b1))\n" ++ "      (br flag fast slow))\n" ++ "    (block fast ()\n" ++ "      (= (c b1) (l.fcmp (sym ogt) a b))\n" ++ "      (= (vt val) (h.const t))\n" ++ "      (= (vn val) (h.const nil))\n" ++ "      (= (s val) (l.select c vt vn))\n" ++ "      (jump (join s)))\n" ++ "    (block slow ()\n" ++ "      (= (k b1) (l.fcmp (sym olt) a b))\n" ++ "      (= (vt2 val) (h.const t))\n" ++ "      (= (vn2 val) (h.const nil))\n" ++ "      (= (sv val) (l.select k vt2 vn2))\n" ++ "      (jump (join sv)))\n" ++ "    (block join ((r0 val))\n" ++ "      (= (bits i64) (l.val.bits r0))\n" ++ "      (= (is_nil b1) (l.eq bits (i 7)))\n" ++ "      (br is_nil f_blk t_blk))\n" ++ "    (block t_blk ()\n" ++ "      (ret (i 1)))\n" ++ "    (block f_blk ()\n" ++ "      (ret (i 0))))\n" ++ "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n" ++ "    (block entry ((a f64) (b f64))\n" ++ "      (= (c b1) (l.fcmp (sym ogt) a b))\n" ++ "      (= (vt val) (h.const t))\n" ++ "      (= (vn val) (h.const nil))\n" ++ "      (= (s val) (l.select c vt vn))\n" ++ "      (jump (join s)))\n" ++ "    (block join ((r0 val))\n" ++ "      (= (bits i64) (l.val.bits r0))\n" ++ "      (= (is_nil b1) (l.eq bits (i 7)))\n" ++ "      (br is_nil f_blk t_blk))\n" ++ "    (block t_blk ()\n" ++ "      (ret r0))\n" ++ "    (block f_blk ()\n" ++ "      (ret r0)))\n" ++ "  (func l_tag_valbits_and7 () -> (i64)\n" ++ "    (attrs (effects alloc move hp))\n" ++ "    (block entry ()\n" ++ "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" ++ "      (= (v val) (l.tag p (i 5)))\n" ++ "      (= (b i64) (l.val.bits v))\n" ++ "      (= (tg i64) (l.and b (i 7)))\n" ++ "      (= (c b1) (l.eq tg (i 5)))\n" ++ "      (br c ok bad))\n" ++ "    (block ok ()\n" ++ "      (ret tg))\n" ++ "    (block bad ()\n" ++ "      (ret (i 0))))\n" ++ "  (func l_f64_box_fwd ((x f64)) -> (f64)\n" ++ "    (attrs (effects read write alloc move hp))\n" ++ "    (block entry ((x f64))\n" ++ "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" ++ "      (l.store (type f64) p (i 8) x)\n" ++ "      (= (v val) (l.tag p (i 5)))\n" ++ "      (= (y f64) (l.load (type f64) v (i 3)))\n" ++ "      (= (z f64) (l.fadd y x))\n" ++ "      (ret z)))\n" ++ "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n" ++ "    (attrs (effects read write alloc move hp))\n" ++ "    (block entry ((x f64) (k i64))\n" ++ "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" ++ "      (l.store (type f64) p (i 8) x)\n" ++ "      (= (v val) (l.tag p (i 5)))\n" ++ "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n" ++ "      (l.store (type i64) p2 (i 8) k)\n" ++ "      (= (v2 val) (l.tag p2 (i 5)))\n" ++ "      (= (y f64) (l.load (type f64) v (i 3)))\n" ++ "      (ret y v2)))\n" ++ "  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n" ++ "    (block entry ((b8 i8) (u i64))\n" ++ "      (= (z i64) (l.zext (type i64) b8))\n" ++ "      (= (s1 i64) (l.shl z (i 3)))\n" ++ "      (= (r1 i64) (l.sar s1 (i 3)))\n" ++ "      (= (s2 i64) (l.shl u (i 3)))\n" ++ "      (= (r2 i64) (l.sar s2 (i 3)))\n" ++ "      (ret r1 r2)))\n" ++ "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n" ++ "    (block entry ((x i64) (n i64) (w i32))\n" ++ "      (= (m i64) (l.and (i 63) n))\n" ++ "      (jump (shift)))\n" ++ "    (block shift ()\n" ++ "      (= (a i64) (l.shr x m))\n" ++ "      (= (b i32) (l.sar w m))\n" ++ "      (ret a b m)))\n" ++ "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((x i64) (fv val fix))\n" ++ "      (= (q2 i64) (l.sdiv x (i 2)))\n" ++ "      (= (r4 i64) (l.srem x (i 4)))\n" ++ "      (= (q3 i64) (l.sdiv x (i 3)))\n" ++ "      (= (r7 i64) (l.srem x (i 7)))\n" ++ "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n" ++ "      (= (wb i64) (l.val.bits fv))\n" ++ "      (= (tg0 i64) (l.and wb (i 7)))\n" ++ "      (ret q2 r4 q3 r7 q1b tg0)))\n" ++ "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n" ++ "    (block entry ((x i64))\n" ++ "      (= (a1 i64) (l.add x (i 8)))\n" ++ "      (= (a2 i64) (l.add a1 (i 16)))\n" ++ "      (= (b1 i64) (l.add x (i 10)))\n" ++ "      (= (b2 i64) (l.sub b1 (i 10)))\n" ++ "      (= (c1 i64) (l.add x (i 5)))\n" ++ "      (= (c2 i64) (l.sub c1 (i 12)))\n" ++ "      (= (d1 i64) (l.add x (i 2000000000)))\n" ++ "      (= (d2 i64) (l.add d1 (i 2000000000)))\n" ++ "      (ret a2 b2 c2 d2)))\n" ++ "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n" ++ "    (block entry ((x i64) (n i64))\n" ++ "      (= (a b1) (l.ult x n))\n" ++ "      (br a yes no))\n" ++ "    (block yes ()\n" ++ "      (= (yt b1) (l.ult x n))\n" ++ "      (br yt (out (i 1)) wrong))\n" ++ "    (block no ()\n" ++ "      (= (nt b1) (l.ult x n))\n" ++ "      (br nt wrong (out (i 2))))\n" ++ "    (block wrong () (ret (i 3)))\n" ++ "    (block out ((v i64)) (ret v)))\n" ++ "  (func l_gvn_valload ((v val)) -> (i64 i64)\n" ++ "    (block entry ((v val))\n" ++ "      (= (a i64) (l.load (type i64) v (i -5)))\n" ++ "      (= (b i64) (l.load (type i64) v (i -5)))\n" ++ "      (ret a b)))\n" ++ "  (func l_jt_noparam ((x i64)) -> (i64)\n" ++ "    (block entry ((x i64))\n" ++ "      (= (c b1) (l.eq x (i 7)))\n" ++ "      (br c pa j))\n" ++ "    (block pa ()\n" ++ "      (= (y i64) (l.add x (i 1)))\n" ++ "      (= (e b1) (l.eq y (i 9)))\n" ++ "      (br e out j))\n" ++ "    (block out () (ret y))\n" ++ "    (block j ()\n" ++ "      (= (d b1) (l.eq x (i 7)))\n" ++ "      (br d yes no))\n" ++ "    (block yes () (ret (i 1)))\n" ++ "    (block no () (ret (i 2))))\n" ++ "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n" ++ "    (block entry ((p ptr))\n" ++ "      (= (a i64) (l.load (type i64) p (i 0)))\n" ++ "      (l.store (type i64) p (i 0) (i 42))\n" ++ "      (= (b i64) (l.load (type i64) p (i 0)))\n" ++ "      (ret a b)))\n" ++ "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n" ++ "    (block entry ((v val) (flag b1))\n" ++ "      (= (a i64) (l.val.bits v))\n" ++ "      (br flag call_arm join))\n" ++ "    (block call_arm ()\n" ++ "      (= (w val) (call.rt (sym rt_b_cons) v v))\n" ++ "      (jump join))\n" ++ "    (block join ()\n" ++ "      (= (b i64) (l.val.bits v))\n" ++ "      (ret a b)))\n" ++ "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n" ++ "    (block entry ((v val (immutable)))\n" ++ "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n" ++ "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n" ++ "      (ret a b)))\n" ++ "  (func l_zext_cmp ((f b1)) -> (b1)\n" ++ "    (block entry ((f b1))\n" ++ "      (= (w i64) (l.zext (type i64) f))\n" ++ "      (= (p b1) (l.eq (i 1) w))\n" ++ "      (ret p)))\n" ++ "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n" ++ "    (block entry ((v val) (flag b1))\n" ++ "      (= (b0 i64) (l.val.bits v))\n" ++ "      (= (t0 i64) (l.and b0 (i 7)))\n" ++ "      (br flag single_p other_p))\n" ++ "    (block single_p ()\n" ++ "      (= (b1 i64) (l.val.bits v))\n" ++ "      (= (t1 i64) (l.and b1 (i 7)))\n" ++ "      (jump (join t1)))\n" ++ "    (block other_p ()\n" ++ "      (jump (join t0)))\n" ++ "    (block join ((jv i64))\n" ++ "      (= (b2 i64) (l.val.bits v))\n" ++ "      (ret jv b2)))\n" ++ "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n" ++ "    (block entry ((x val) (n i64))\n" ++ "      (jump (hdr x n)))\n" ++ "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n" ++ "      (= (c b1) (l.gt pn (i 0)))\n" ++ "      (br c body done))\n" ++ "    (block body ()\n" ++ "      (= (n1 i64) (l.sub pn (i 1)))\n" ++ "      (jump (hdr px n1)))\n" ++ "    (block done ()\n" ++ "      (ret px pn)))\n" ++ "  (func l_merge_chain ((x i64)) -> (i64)\n" ++ "    (block entry ((x i64))\n" ++ "      (= (a i64) (l.add x (i 1)))\n" ++ "      (jump (b1 a)))\n" ++ "    (block b1 ((p1 i64))\n" ++ "      (= (b i64) (l.add p1 (i 2)))\n" ++ "      (jump (b2 b)))\n" ++ "    (block b2 ((p2 i64))\n" ++ "      (ret p2)))\n" ++ "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n" ++ "    (block entry ((x i64) (f b1))\n" ++ "      (br f hot_b cold_pre))\n" ++ "    (block hot_b ()\n" ++ "      (jump cold_dst))\n" ++ "    (block cold_pre ()\n" ++ "      (ret x))\n" ++ "    (block cold_dst () (attrs cold)\n" ++ "      (ret (i 0))))\n" ++ "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n" ++ "    (attrs (effects write) (caps))\n" ++ "    (block entry ((x val (immutable)) (v val))\n" ++ "      (jump (b1 x)))\n" ++ "    (block b1 ((p val))\n" ++ "      (l.store.wb p (i 8) v)\n" ++ "      (ret p)))\n" ++ "  (func l_sc_const_keep ((v val)) -> (val)\n" ++ "    (attrs (effects write) (caps))\n" ++ "    (block entry ((v val))\n" ++ "      (= (c val) (h.const (i 0)))\n" ++ "      (jump (b1 c)))\n" ++ "    (block b1 ((p val))\n" ++ "      (l.store.wb p (i 8) v)\n" ++ "      (ret p)))\n" ++ "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n" ++ "    (attrs (effects) (caps))\n" ++ "    (block entry ((x val))\n" ++ "      (= (k i64) (l.val.bits x))\n" ++ "      (jump b1))\n" ++ "    (block b1 ()\n" ++ "      (= (rx val) (h.refine x (fact fix)))\n" ++ "      (ret rx k)))\n" ++ "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n" ++ "    (attrs (effects trap) (caps))\n" ++ "    (block entry ((x val) (a i64) (b i64))\n" ++ "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n" ++ "      (jump (t1 a)))\n" ++ "    (block t1 ((p i64))\n" ++ "      (ret p)))\n" ++ "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n" ++ "    (attrs (effects read) (caps))\n" ++ "    (block entry ((x val) (base ptr))\n" ++ "      (jump (b1 x)))\n" ++ "    (block b1 ((p val))\n" ++ "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n" ++ "      (ret n)))\n" ++ "  (func l_sc_atomic_tag ((x val)) -> (i64)\n" ++ "    (attrs (effects read sync) (caps))\n" ++ "    (block entry ((x val))\n" ++ "      (jump (b1 x)))\n" ++ "    (block b1 ((p val (tag 1)))\n" ++ "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" ++ "      (ret v)))\n" ++ "  (func l_sc_atomic_kind ((x val)) -> (i64)\n" ++ "    (attrs (effects read sync) (caps))\n" ++ "    (block entry ((x val))\n" ++ "      (jump (b1 x)))\n" ++ "    (block b1 ((p val (kind pair)))\n" ++ "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" ++ "      (ret v))))\n"),
    Lp = xa_air_parse_str(LSrc),
    Lr = case al_truthy(xa_air_err_p(Lp)) of
        true -> Lp;
        false -> xa_air_opt_l_mod(al_cdr(Lp))
    end,
    Lmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> nil;
        false -> al_cdr(Lr)
    end,
    Lver = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> [nil, ["parse/opt error"]];
        false -> xa_air_verify_mod(Lmod)
    end,
    FnLs = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_sr_tag0")
    end,
    FnLc = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_coalesce_ok")
    end,
    FnLb = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_coalesce_barrier")
    end,
    FnLvc = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_valbits_const")
    end,
    FnLud = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_udivrem_sr")
    end,
    FnCbr = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_cbr_select")
    end,
    FnCbk = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_cbr_keep_multi")
    end,
    FnLtg = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_tag_valbits_and7")
    end,
    FnLff = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_f64_box_fwd")
    end,
    FnLfb = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_f64_box_barrier")
    end,
    FnLss = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_sar_shl_61")
    end,
    FnLsd = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_sdivrem_sr")
    end,
    FnLms = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_masked_shifts")
    end,
    FnLas = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_add_sub_reassoc")
    end,
    FnLtc = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_tag_cse_spred")
    end,
    FnGvh = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_gvn_diamond")
    end,
    FnGvf = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_gvn_false")
    end,
    FnGvg = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_gvn_guard")
    end,
    FnGvs = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_gvn_store")
    end,
    FnGva = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_gvn_safepoint")
    end,
    FnGvi = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_gvn_immutable")
    end,
    FnJtj = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_jt_join")
    end,
    FnJtloop = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_jt_loop")
    end,
    FnCrt = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_caret_names")
    end,
    FnCcc = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_cc_chain")
    end,
    FnEqf = case (Hmod =:= nil orelse Hmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Hmod, "h_eq_facts")
    end,
    FnGvv = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_gvn_valload")
    end,
    FnJtl = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_jt_noparam")
    end,
    FnZb = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_zext_cmp")
    end,
    FnInvp = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_inv_bparam")
    end,
    FnMch = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_merge_chain")
    end,
    FnMcs = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_merge_cold_split")
    end,
    FnLenof = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(Lmod, "l_sc_lenof_rename")
    end,
    LenofLd = case (FnLenof =:= nil orelse FnLenof =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_inst(FnLenof, "l.load")
    end,
    ShlLvc = case (FnLvc =:= nil orelse FnLvc =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_inst(FnLvc, "l.shl")
    end,
    E2eSrc = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)",
    E2eH0 = xa_air_lower_str("opt_e2e", E2eSrc),
    E2eH1 = case al_truthy(xa_air_err_p(E2eH0)) of
        true -> E2eH0;
        false -> xa_air_opt_h_mod(al_cdr(E2eH0))
    end,
    E2eHv = case al_truthy(xa_air_err_p(E2eH1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(E2eH1))
    end,
    E2eL0 = case al_truthy(xa_air_err_p(E2eH1)) of
        true -> E2eH1;
        false -> xa_air_h2l_mod(al_cdr(E2eH1))
    end,
    E2eL1 = case al_truthy(xa_air_err_p(E2eL0)) of
        true -> E2eL0;
        false -> xa_air_opt_l_mod(al_cdr(E2eL0))
    end,
    E2eLv = case al_truthy(xa_air_err_p(E2eL1)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(E2eL1))
    end,
    FnSum2 = case al_truthy(xa_air_err_p(E2eL1)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(E2eL1), "sum2")
    end,
    CapSrc = ("(air-module cap_rej_test\n" ++ "  (func cap_callee ((x val)) -> (val)\n" ++ "    (attrs (caps io))\n" ++ "    (block entry ((x val))\n" ++ "      (ret x)))\n" ++ "  (func cap_caller ((a val)) -> (val)\n" ++ "    (attrs (effects trap) (caps))\n" ++ "    (block entry ((a val))\n" ++ "      (= (r val) (call (sym cap_callee) a))\n" ++ "      (ret r))))\n"),
    CapP = xa_air_parse_str(CapSrc),
    CapO = case al_truthy(xa_air_err_p(CapP)) of
        true -> CapP;
        false -> xa_air_opt_h_mod(al_cdr(CapP))
    end,
    FnCapRej = case al_truthy(xa_air_err_p(CapO)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(CapO), "cap_caller")
    end,
    EffSrc = ("(air-module unpriv_eff_test\n" ++ "  (func f ((a val) (b val)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div) (caps))\n" ++ "    (block entry ((a val) (b val))\n" ++ "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n" ++ "      (ret p))))\n"),
    EffP = xa_air_parse_str(EffSrc),
    EffO = case al_truthy(xa_air_err_p(EffP)) of
        true -> EffP;
        false -> xa_air_opt_l_mod(al_cdr(EffP))
    end,
    EffV = case al_truthy(xa_air_err_p(EffO)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(EffO))
    end,
    FnEffUnpriv = case al_truthy(xa_air_err_p(EffO)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(EffO), "f")
    end,
    Checks = [
        xa_air_opt_st_check(xa_air_opt_st_dce_vector_p(), "dce-vector-reuse"),
        xa_air_opt_st_check(xa_air_opt_st_op_shortcuts_p(), "op-shortcuts-match-metadata"),
        xa_air_opt_st_check(xa_air_opt_st_gvn_precomputed_complement_p(), "h-gvn-precomputed-complement"),
        xa_air_opt_st_check(xa_air_opt_st_fd_chain_p(), "l-fuse-diamond-chain"),
        xa_air_opt_st_check((not al_null(al_car(Hver))), "h-verify"),
        xa_air_opt_st_check(
            ((not (FnHf =:= nil orelse FnHf =:= [])) andalso
                (xa_air_opt_st_count_op(FnHf, "h.check") =:= 0)),
            "h-check-elided"
        ),
        xa_air_opt_st_check(
            ((not (FnHf =:= nil orelse FnHf =:= [])) andalso (al_len(xa_air_fn_blocks(FnHf)) =:= 3)),
            "h-dead-blk-pruned"
        ),
        xa_air_opt_st_check(
            case (not (FxInst =:= nil orelse FxInst =:= [])) of
                true ->
                    xa_air_v_has_fact_p(xa_air_inst_facts(FxInst), "fix");
                false -> nil
            end,
            "h-fact-fix"
        ),
        xa_air_opt_st_check(
            case (not (ConsInst =:= nil orelse ConsInst =:= [])) of
                true ->
                    xa_air_opt_list_has_eq_p(xa_air_inst_facts(ConsInst), ["kind", "pair"]);
                false -> nil
            end,
            "h-fact-pair"
        ),
        xa_air_opt_st_check(
            case (not (VecInst =:= nil orelse VecInst =:= [])) of
                true ->
                    xa_air_opt_list_has_eq_p(xa_air_inst_facts(VecInst), ["kind", "vec"]);
                false -> nil
            end,
            "h-fact-vec"
        ),
        xa_air_opt_st_check(
            ((not (FnHn =:= nil orelse FnHn =:= [])) andalso
                (xa_air_opt_st_count_op(FnHn, "h.check") =:= 1)),
            "h-no-hoist-refine"
        ),
        xa_air_opt_st_check(
            case (not (FnHc =:= nil orelse FnHc =:= [])) of
                true ->
                    xa_air_opt_st_has_const_i_p(FnHc, -1152921504606846976);
                false -> nil
            end,
            "h-fx-wrap-fold"
        ),
        xa_air_opt_st_check(
            ((not (FnHc =:= nil orelse FnHc =:= [])) andalso (xa_air_opt_st_count_op(FnHc, "h.add") =:= 1)),
            "h-bigint-kept"
        ),
        xa_air_opt_st_check(
            ((not (FnHc =:= nil orelse FnHc =:= [])) andalso (al_len(xa_air_fn_blocks(FnHc)) =:= 2)),
            "h-br-folded"
        ),
        xa_air_opt_st_check(
            ((not (FnHk =:= nil orelse FnHk =:= [])) andalso (al_len(xa_air_fn_blocks(FnHk)) =:= 3)),
            "h-catch-kept"
        ),
        xa_air_opt_st_check(
            case (not (FnCl =:= nil orelse FnCl =:= [])) of
                true ->
                    case al_truthy(ClHndChkKept) of
                        true ->
                            (xa_air_opt_st_count_op(FnCl, "h.check") =:= 2);
                        false -> nil
                    end;
                false -> nil
            end,
            "h-catch-no-leak"
        ),
        xa_air_opt_st_check(
            case (not (FnVs =:= nil orelse FnVs =:= [])) of
                true ->
                    case (xa_air_opt_st_count_op(FnVs, "h.is") =:= 1) of
                        true ->
                            case al_null(xa_air_opt_h_facts_disjoint_p([["kind", "vec"]], "raw-f64-struct")) of
                                true ->
                                    case al_truthy(xa_air_opt_h_facts_satisfy_p([["kind", "raw-f64-struct"]], "vec")) of
                                        true ->
                                            case al_truthy(xa_air_opt_h_facts_satisfy_p(RefinedFlist, "raw-f64-struct")) of
                                                true ->
                                                    xa_air_opt_h_facts_disjoint_p(RefinedFlist, "raw-i64-struct");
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
            "h-vec-subkind-sym"
        ),
        xa_air_opt_st_check(
            case (not (FnEq =:= nil orelse FnEq =:= [])) of
                true ->
                    case (not (EqInsts =:= nil orelse EqInsts =:= [])) of
                        true ->
                            case (xa_air_opt_st_count_op(FnEq, "h.eq") =:= 2) of
                                true ->
                                    xa_air_opt_st_all_heq_true_p(EqInsts, 0, al_len(EqInsts));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "h-eq-t-sym-fold"
        ),
        xa_air_opt_st_check((not al_null(al_car(Lver))), "l-verify"),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso (xa_air_opt_st_count_op(FnLs, "l.mul") =:= 0)),
            "l-sr-mul-to-shl"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso (xa_air_opt_st_count_op(FnLs, "l.shl") =:= 1)),
            "l-sr-shl-emitted"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso
                (xa_air_opt_st_count_attr(FnLs, "l.fix.word", "tag0", true) =:= 1)),
            "l-tag0-fixword"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso
                (xa_air_opt_st_count_op(FnLs, "l.val.bits") =:= 1)),
            "l-roundtrip-valbits"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso
                (xa_air_opt_st_count_op(FnLs, "l.fix.word") =:= 1)),
            "l-roundtrip-fixword"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso (al_len(xa_air_fn_blocks(FnLs)) =:= 1)),
            "l-jump-thread-prune"
        ),
        xa_air_opt_st_check(
            ((not (FnLs =:= nil orelse FnLs =:= [])) andalso ((xa_air_fn_effects(FnLs) band 32) =:= 0)),
            "l-fix-effects"
        ),
        xa_air_opt_st_check(
            ((not (FnLc =:= nil orelse FnLc =:= [])) andalso
                (xa_air_opt_st_count_attr(FnLc, "l.alloc", "alloc-batch-total", 48) =:= 1)),
            "l-coalesce-leader"
        ),
        xa_air_opt_st_check(
            ((not (FnLc =:= nil orelse FnLc =:= [])) andalso
                (xa_air_opt_st_count_attr(FnLc, "l.alloc", "alloc-batch-member", true) =:= 1)),
            "l-coalesce-member"
        ),
        xa_air_opt_st_check(
            ((not (FnLb =:= nil orelse FnLb =:= [])) andalso
                (xa_air_opt_st_count_attr(FnLb, "l.alloc", "alloc-batch-member", true) =:= 0)),
            "l-coalesce-barrier"
        ),
        xa_air_opt_st_check(
            ((not (FnLvc =:= nil orelse FnLvc =:= [])) andalso
                (xa_air_opt_st_count_op(FnLvc, "l.val.bits") =:= 0) andalso
                (xa_air_opt_st_count_op(FnLvc, "l.mul") =:= 0) andalso
                (xa_air_opt_st_count_op(FnLvc, "l.add") =:= 0)),
            "l-valbits-const-fold"
        ),
        xa_air_opt_st_check(
            ((not (ShlLvc =:= nil orelse ShlLvc =:= [])) andalso
                (al_nth(1, xa_air_inst_args(ShlLvc)) =:= ['imm-i', 6])),
            "l-valbits-const-shl6"
        ),
        xa_air_opt_st_check(
            ((not (FnLms =:= nil orelse FnLms =:= [])) andalso
                (xa_air_opt_st_count_op(FnLms, "l.and") =:= 1) andalso
                (al_nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(FnLms, "l.shr"))) =:= [var, "n"]) andalso
                (al_nth(1, xa_air_inst_args(xa_air_opt_st_find_inst(FnLms, "l.sar"))) =:= [var, "n"])),
            "l-bypass-mod64-shift-count-only"
        ),
        xa_air_opt_st_check(
            ((not (FnLvc =:= nil orelse FnLvc =:= [])) andalso (al_len(xa_air_fn_blocks(FnLvc)) =:= 1)),
            "l-valbits-nil-prune"
        ),
        xa_air_opt_st_check(
            ((not (FnSum2 =:= nil orelse FnSum2 =:= [])) andalso
                (xa_air_opt_st_count_op(FnSum2, "l.val.bits") =:= 2)),
            "e2e-sum2-const-valbits"
        ),
        xa_air_opt_st_check(
            ((not (FnLud =:= nil orelse FnLud =:= [])) andalso
                (xa_air_opt_st_count_op(FnLud, "l.udiv") =:= 2) andalso
                (xa_air_opt_st_count_op(FnLud, "l.urem") =:= 0) andalso
                (xa_air_opt_st_count_op(FnLud, "l.umulh") =:= 2) andalso
                (xa_air_opt_st_count_op(FnLud, "l.and") =:= 1)),
            "l-udivrem-sr"
        ),
        xa_air_opt_st_check(
            ((not (FnCbr =:= nil orelse FnCbr =:= [])) andalso
                (xa_air_opt_st_count_op(FnCbr, "l.select") =:= 0) andalso
                (xa_air_opt_st_count_op(FnCbr, "l.val.bits") =:= 0)),
            "l-cbr-select-elim"
        ),
        xa_air_opt_st_check(
            ((not (FnCbk =:= nil orelse FnCbk =:= [])) andalso
                (xa_air_opt_st_count_op(FnCbk, "l.select") =:= 1)),
            "l-cbr-keep-multi-use"
        ),
        xa_air_opt_st_check(xa_air_opt_st_call_specialization_p(), "h-known-call-specialization"),
        xa_air_opt_st_check(
            ((not (FnInlc =:= nil orelse FnInlc =:= [])) andalso
                (xa_air_opt_st_count_op(FnInlc, "call") =:= 1) andalso
                (al_len(xa_air_fn_blocks(FnInlc)) >= 5) andalso
                (xa_air_opt_st_count_op(FnInlc, "h.fx.add") =:= 1)),
            "h-inline-leaf-multiblk"
        ),
        xa_air_opt_st_check(
            ((not (FnInlrj =:= nil orelse FnInlrj =:= [])) andalso
                (xa_air_opt_st_count_op(FnInlrj, "call") =:= 2)),
            "h-inline-reject-loop-mv"
        ),
        xa_air_opt_st_check(
            ((not (FnFxshr =:= nil orelse FnFxshr =:= [])) andalso
                (xa_air_opt_st_count_op(FnFxshr, "h.check") =:= 1)),
            "h-fxshr-add-fix"
        ),
        xa_air_opt_st_check(
            ((not (FnInls =:= nil orelse FnInls =:= [])) andalso
                (xa_air_opt_st_count_op(FnInls, "call") =:= 1)),
            "h-inline-no-self"
        ),
        xa_air_opt_st_check(
            ((not (FnInlio =:= nil orelse FnInlio =:= [])) andalso
                (xa_air_opt_st_count_op(FnInlio, "call") =:= 0)),
            "h-inline-caps-ok"
        ),
        xa_air_opt_st_check(
            ((not (FnCapRej =:= nil orelse FnCapRej =:= [])) andalso
                (xa_air_opt_st_count_op(FnCapRej, "call") =:= 1)),
            "h-inline-caps-reject"
        ),
        xa_air_opt_st_check(
            ((not (FnRtf =:= nil orelse FnRtf =:= [])) andalso
                (xa_air_opt_st_count_op(FnRtf, "h.check") =:= 0)),
            "h-rt-proven-facts"
        ),
        xa_air_opt_st_check(
            ((not (FnLtg =:= nil orelse FnLtg =:= [])) andalso
                (xa_air_opt_st_count_op(FnLtg, "l.and") =:= 0) andalso
                (al_len(xa_air_fn_blocks(FnLtg)) =:= 1)),
            "l-tag-valbits-and7"
        ),
        xa_air_opt_st_check(
            ((not (FnLff =:= nil orelse FnLff =:= [])) andalso
                (xa_air_opt_st_count_op(FnLff, "l.load") =:= 0)),
            "l-f64-box-fwd"
        ),
        xa_air_opt_st_check(
            ((not (FnLfb =:= nil orelse FnLfb =:= [])) andalso
                (xa_air_opt_st_count_op(FnLfb, "l.load") =:= 1)),
            "l-f64-box-barrier"
        ),
        xa_air_opt_st_check(
            ((not (FnLss =:= nil orelse FnLss =:= [])) andalso
                (xa_air_opt_st_count_op(FnLss, "l.sar") =:= 1) andalso
                (xa_air_opt_st_count_op(FnLss, "l.shl") =:= 1)),
            "l-sar-shl-61"
        ),
        xa_air_opt_st_check(
            ((not (FnLsd =:= nil orelse FnLsd =:= [])) andalso
                (xa_air_opt_st_count_op(FnLsd, "l.sdiv") =:= 0) andalso
                (xa_air_opt_st_count_op(FnLsd, "l.srem") =:= 0) andalso
                (xa_air_opt_st_count_op(FnLsd, "l.mulh") =:= 3) andalso
                (xa_air_opt_st_count_op(FnLsd, "l.and") =:= 0)),
            "l-sdivrem-sr-tag0"
        ),
        xa_air_opt_st_check(
            ((not (FnLas =:= nil orelse FnLas =:= [])) andalso
                (xa_air_opt_st_count_op(FnLas, "l.add") =:= 3) andalso
                (xa_air_opt_st_count_op(FnLas, "l.sub") =:= 1)),
            "l-add-sub-reassoc"
        ),
        xa_air_opt_st_check(
            ((not (FnLtc =:= nil orelse FnLtc =:= [])) andalso
                (xa_air_opt_st_count_op(FnLtc, "l.val.bits") =:= 1) andalso
                (xa_air_opt_st_count_op(FnLtc, "l.and") =:= 1)),
            "l-tag-cse-at-join"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvh) of
                true ->
                    (xa_air_opt_st_count_op(FnGvh, "h.car") =:= 1);
                false -> nil
            end,
            "h-gvn-diamond"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvf) of
                true ->
                    ((xa_air_opt_st_count_op(FnGvf, "h.is") =:= 1) andalso
                        (xa_air_opt_st_count_op(FnGvf, "h.eq") =:= 1));
                false -> nil
            end,
            "h-gvn-false-edge"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvg) of
                true ->
                    ((xa_air_opt_st_count_op(FnGvg, "l.ult") =:= 1) andalso
                        al_null(maps:get("wrong", xa_air_fn_blkidx(FnGvg), nil)));
                false -> nil
            end,
            "l-gvn-both-bounds-edges"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvs) of
                true ->
                    (xa_air_opt_st_count_op(FnGvs, "l.load") =:= 2);
                false -> nil
            end,
            "l-gvn-mutable-load"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGva) of
                true ->
                    (xa_air_opt_st_count_op(FnGva, "l.val.bits") =:= 2);
                false -> nil
            end,
            "l-gvn-safepoint-arm"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvi) of
                true ->
                    (xa_air_opt_st_count_op(FnGvi, "l.load.imm") =:= 1);
                false -> nil
            end,
            "l-gvn-immutable-load"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnJtj) of
                true ->
                    ((xa_air_opt_st_jump_target(FnJtj, "notp") =:= "empty") andalso
                        (xa_air_opt_st_count_op(FnJtj, "h.null?") =:= 1));
                false -> nil
            end,
            "h-jt-decided-nil-edge"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnJtloop) of
                true ->
                    (xa_air_opt_st_jump_target(FnJtloop, "body") =:= "head");
                false -> nil
            end,
            "h-jt-unannotated-loop"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnCcc) of
                true ->
                    (xa_air_opt_st_count_attr(FnCcc, "h.car", "k0", "pair") =:= 1);
                false -> nil
            end,
            "h-cdr-non-nil-pair-src"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnEqf) of
                true ->
                    (xa_air_opt_st_count_attr(FnEqf, "h.car", "k0", "pair") =:= 1);
                false -> nil
            end,
            "h-eq-edge-shares-facts"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnGvv) of
                true ->
                    (xa_air_opt_st_count_op(FnGvv, "l.load") =:= 1);
                false -> nil
            end,
            "l-gvn-val-base-load"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnJtl) of
                true ->
                    (al_null(maps:get("j", xa_air_fn_blkidx(FnJtl), nil)) andalso
                        (xa_air_opt_st_count_op(FnJtl, "l.eq") =:= 2));
                false -> nil
            end,
            "l-jt-paramless-join"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnCrt) of
                true ->
                    (xa_air_opt_st_count_op(FnCrt, "h.cdr") =:= 1);
                false -> nil
            end,
            "h-caret-ssa-names"
        ),
        xa_air_opt_st_check(xa_air_opt_st_jt_bigint_p(), "jt-bigint-words"),
        xa_air_opt_st_check(xa_air_opt_st_jt_fix_word_p(), "jt-fix-word-masks"),
        xa_air_opt_st_check(xa_air_opt_st_jt_narrow_p(), "jt-narrow-int-no-fold"),
        xa_air_opt_st_check(xa_air_opt_st_jt_wide_join_p(), "jt-wide-join-region-walk"),
        xa_air_opt_st_check(xa_air_opt_st_jt_merge_use_p(), "jt-merge-use-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_e2e_p(), "h-refold-single-pred-kind"),
        xa_air_opt_st_check(xa_air_opt_st_jt_entry_other_p(), "jt-entry-other-not-threaded"),
        xa_air_opt_st_check(xa_air_opt_st_refold_cascade_p(), "h-refold-cascade-fixpoint"),
        xa_air_opt_st_check(xa_air_opt_st_refold_repeat_p(), "h-refold-repeat-after-cfold"),
        xa_air_opt_st_check(xa_air_opt_st_facts_dead_edge_p(), "h-facts-dead-edge-joins"),
        xa_air_opt_st_check(
            case al_truthy(FnZb) of
                true ->
                    ((xa_air_opt_st_count_op(FnZb, "l.zext") =:= 0) andalso
                        (xa_air_opt_st_count_op(FnZb, "l.eq") =:= 0));
                false -> nil
            end,
            "l-zext-b1-cmp"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnInvp) of
                true ->
                    (xa_list_len(xa_air_blk_params(al_at(xa_air_fn_blocks(FnInvp), 1))) =:= 1);
                false -> nil
            end,
            "l-inv-bparam-elim"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnMch) of true -> (al_len(xa_air_fn_blocks(FnMch)) =:= 1); false -> nil end,
            "l-merge-chain-1blk"
        ),
        xa_air_opt_st_check(
            case al_truthy(FnMcs) of
                true ->
                    (not al_null(maps:get("cold_dst", xa_air_fn_blkidx(FnMcs), nil)));
                false -> nil
            end,
            "l-merge-cold-kept"
        ),
        xa_air_opt_st_check(
            case al_truthy(LenofLd) of
                true ->
                    xa_air_opt_list_has_eq_p(xa_air_inst_facts(LenofLd), ["len-of", "x"]);
                false -> nil
            end,
            "l-sc-lenof-renamed"
        ),
        xa_air_opt_st_check(xa_air_opt_st_long_chain_p(), "l-sc-chain68"),
        xa_air_opt_st_check(xa_air_opt_st_w8_opt_p(), "w8-h-jt-pre-nan-l-fuse-dia"),
        xa_air_opt_st_check(xa_air_opt_st_w8_fd_gates_p(), "w8-l-fuse-dia-safety-gates"),
        xa_air_opt_st_check((not al_null(al_car(E2eHv))), "e2e-h-verify"),
        xa_air_opt_st_check((not al_null(al_car(E2eLv))), "e2e-l-verify"),
        xa_air_opt_st_check(
            ((not al_null(al_car(EffV))) andalso
                (not (FnEffUnpriv =:= nil orelse FnEffUnpriv =:= [])) andalso
                (xa_air_fn_effects(FnEffUnpriv) =:= 127)),
            "l-unpriv-callrt-no-eff-forge"
        ),
        xa_air_opt_st_check(
            begin
                Er = xa_air_opt_blks_rpo_opt(al_vec([]), nil, nil),
                (al_null(al_car(Er)) andalso (xa_air_opt_rn_count(al_cdr(Er)) =:= 0))
            end,
            "rpo-empty-blocks"
        ),
        xa_air_opt_st_check(xa_air_opt_st_hcase_kept_p(), "h-l-hcase-targets-kept")
    ],
    Fails = xa_air_opt_st_collect_fails(Checks, nil),
    case (Fails =:= nil orelse Fails =:= []) of
        true -> [true, "xa-air-opt-selftest", xa_list_len(Checks)];
        false -> [nil, "xa-air-opt-selftest", Fails]
    end.

%% Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean.
% local
xa_air_opt_st_hcase_kept_p() ->
    Src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))",
    Pr = xa_air_parse_str(Src),
    Ho = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_h_mod(al_cdr(Pr))
    end,
    Hv = case al_truthy(xa_air_err_p(Ho)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Ho))
    end,
    Hfn = case al_truthy(xa_air_err_p(Ho)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Ho), "f")
    end,
    Lo = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_l_mod(al_cdr(Pr))
    end,
    Lv = case al_truthy(xa_air_err_p(Lo)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Lo))
    end,
    Lfn = case al_truthy(xa_air_err_p(Lo)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Lo), "f")
    end,
    ((not al_null(al_car(Hv))) andalso
        (not (Hfn =:= nil orelse Hfn =:= [])) andalso
        (al_len(xa_air_fn_blocks(Hfn)) =:= 3) andalso
        (not al_null(al_car(Lv))) andalso
        (not (Lfn =:= nil orelse Lfn =:= [])) andalso
        (al_len(xa_air_fn_blocks(Lfn)) =:= 3)).

%% Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
%% comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
xa_air_opt_st_w8_opt_p() ->
    Hsrc = ("(air-module w8_h\n" ++ "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n" ++ "    (attrs (effects read trap))\n" ++ "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n" ++ "      (= (c1 b1) (h.lt i0 n))\n" ++ "      (br c1 and_2 els_1))\n" ++ "    (block and_2 ()\n" ++ "      (= (v2 val) (h.str.byte s i0))\n" ++ "      (= (v3 val) (h.const (i 59)))\n" ++ "      (= (c4 b1) (h.num.eq v2 v3))\n" ++ "      (br c4 thn_0 els_1))\n" ++ "    (block thn_0 ()\n" ++ "      (= (v5 val) (h.const (i 1)))\n" ++ "      (= (r5 val) (h.fx.add i0 v5))\n" ++ "      (jump ifj_3 r5))\n" ++ "    (block els_1 ()\n" ++ "      (jump ifj_3 i0))\n" ++ "    (block ifj_3 ((mr val))\n" ++ "      (= (c7 b1) (h.ge mr n))\n" ++ "      (br c7 thn_4 els_5))\n" ++ "    (block thn_4 ()\n" ++ "      (= (z val) (h.const (i 0)))\n" ++ "      (ret z))\n" ++ "    (block els_5 ()\n" ++ "      (= (v9 val) (h.str.byte s mr))\n" ++ "      (ret v9)))\n" ++ "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n" ++ "      (br flag e1 p3))\n" ++ "    (block p3 () (jump b2 y))\n" ++ "    (block e1 ()\n" ++ "      (= (c0 b1) (h.lt x n))\n" ++ "      (br c0 p1 p2))\n" ++ "    (block p1 () (jump b x))\n" ++ "    (block p2 () (jump b y))\n" ++ "    (block b ((mr val))\n" ++ "      (= (cb b1) (h.ge mr n))\n" ++ "      (br cb (b2 mr) s))\n" ++ "    (block s () (ret mr))\n" ++ "    (block b2 ((k val))\n" ++ "      (= (c2 b1) (h.lt k n))\n" ++ "      (br c2 t2 (o2 k)))\n" ++ "    (block t2 () (ret x))\n" ++ "    (block o2 ((r val)) (ret r)))\n" ++ "  (func nan_safe ((a val) (b val)) -> (val)\n" ++ "    (attrs (effects trap))\n" ++ "    (block entry ((a val) (b val))\n" ++ "      (= (c1 b1) (h.lt a b))\n" ++ "      (br c1 t1 f1))\n" ++ "    (block t1 ()\n" ++ "      (= (r1 val) (h.const (i 1)))\n" ++ "      (ret r1))\n" ++ "    (block f1 ()\n" ++ "      (= (c2 b1) (h.ge a b))\n" ++ "      (br c2 t2 f2))\n" ++ "    (block t2 ()\n" ++ "      (= (r2 val) (h.const (i 2)))\n" ++ "      (ret r2))\n" ++ "    (block f2 ()\n" ++ "      (= (r3 val) (h.const (i 3)))\n" ++ "      (ret r3))))"),
    Hp = xa_air_parse_str(Hsrc),
    Ho = case al_truthy(xa_air_err_p(Hp)) of
        true -> Hp;
        false -> xa_air_opt_h_mod_opts(al_cdr(Hp), true)
    end,
    Hv = case al_truthy(xa_air_err_p(Ho)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Ho))
    end,
    FPre = case al_truthy(xa_air_err_p(Ho)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Ho), "jt_pre")
    end,
    FNan = case al_truthy(xa_air_err_p(Ho)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Ho), "nan_safe")
    end,
    Lsrc = ("(air-module w8_l\n" ++ "  (func fuse_dia ((x val) (k i64)) -> (val)\n" ++ "    (attrs (effects read))\n" ++ "    (block entry ((x val) (k i64))\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (a1 val) (l.load (type val) x (i 19)))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b () (attrs cold)\n" ++ "      (= (b1 val) (l.load (type val) x (i 11)))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 val))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (a2 val) (l.load (type val) x (i 27)))\n" ++ "      (jump j2 a2))\n" ++ "    (block c2b () (attrs cold)\n" ++ "      (= (b2 val) (l.load (type val) k2 (i 0)))\n" ++ "      (jump j2 b2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p1))))"),
    Lp = xa_air_parse_str(Lsrc),
    Lo = case al_truthy(xa_air_err_p(Lp)) of
        true -> Lp;
        false -> xa_air_opt_l_mod(al_cdr(Lp))
    end,
    Lv = case al_truthy(xa_air_err_p(Lo)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Lo))
    end,
    FFd = case al_truthy(xa_air_err_p(Lo)) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(al_cdr(Lo), "fuse_dia")
    end,
    ((not (Hv =:= nil orelse Hv =:= [])) andalso
        (not al_null(al_car(Hv))) andalso
        (not (FPre =:= nil orelse FPre =:= [])) andalso
        al_null(maps:get("els_1", xa_air_fn_blkidx(FPre), nil)) andalso
        (xa_list_len(xa_air_blk_params(al_at(xa_air_fn_blocks(FPre), maps:get("els_5", xa_air_fn_blkidx(FPre), nil)))) =:= 2) andalso
        (not (FNan =:= nil orelse FNan =:= [])) andalso
        (xa_air_opt_st_count_op(FNan, "h.lt") =:= 1) andalso
        (xa_air_opt_st_count_op(FNan, "h.ge") =:= 1) andalso
        (not (Lv =:= nil orelse Lv =:= [])) andalso
        (not al_null(al_car(Lv))) andalso
        (not (FFd =:= nil orelse FFd =:= [])) andalso
        al_null(maps:get("j1", xa_air_fn_blkidx(FFd), nil)) andalso
        (xa_air_opt_st_count_op(FFd, "l.eq") =:= 1)).

%% Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
%% non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
%% reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
%% alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
xa_air_opt_st_w8_fd_gates_p() ->
    Src = ("(air-module w8_fd_gates\n" ++ "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val) (y val) (k i64))\n" ++ "      (h.arena.enter)\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b ()\n" ++ "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 val))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (v1 val) (l.load (type val) p1 (i 7)))\n" ++ "      (= (r1 val) (h.arena.exit v1))\n" ++ "      (jump j2 r1))\n" ++ "    (block c2b ()\n" ++ "      (= (v2 val) (l.load (type val) p1 (i 15)))\n" ++ "      (= (r2 val) (h.arena.exit k2))\n" ++ "      (jump j2 r2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p2)))\n" ++ "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val) (y val) (k i64))\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (a1 ptr) (l.addr x))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b ()\n" ++ "      (= (b1 ptr) (l.addr y))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 ptr))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (v1 val) (l.load (type val) p1 (i 8)))\n" ++ "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n" ++ "      (jump j2 r1))\n" ++ "    (block c2b ()\n" ++ "      (= (v2 val) (l.load (type val) p1 (i 8)))\n" ++ "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n" ++ "      (jump j2 r2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p2)))\n" ++ "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val) (idx val (fix)) (k i64))\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n" ++ "      (l.store (type i64) p0 (i 8) (i 2))\n" ++ "      (l.store (type val) p0 (i 16) x)\n" ++ "      (l.store (type val) p0 (i 24) x)\n" ++ "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b ()\n" ++ "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n" ++ "      (l.store (type i64) p0b (i 8) (i 2))\n" ++ "      (l.store (type val) p0b (i 16) x)\n" ++ "      (l.store (type val) p0b (i 24) idx)\n" ++ "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 val (unique)))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n" ++ "      (jump j2 r1))\n" ++ "    (block c2b ()\n" ++ "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" ++ "      (jump j2 r2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p2)))\n" ++ "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((x val) (y val) (k i64))\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p0 (i 8) x)\n" ++ "      (l.store (type val) p0 (i 16) y)\n" ++ "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b ()\n" ++ "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n" ++ "      (l.store (type val) p0b (i 8) y)\n" ++ "      (l.store (type val) p0b (i 16) x)\n" ++ "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 val (young)))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n" ++ "      (jump j2 r1))\n" ++ "    (block c2b ()\n" ++ "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n" ++ "      (jump j2 r2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p1)))\n" ++ "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n" ++ "    (attrs (effects read))\n" ++ "    (block entry ((x val) (y val) (k i64))\n" ++ "      (= (c1 b1) (l.eq k (i 104)))\n" ++ "      (br c1 h1 c1b))\n" ++ "    (block h1 ()\n" ++ "      (= (a1 val) (l.load (type val) x (i 19)))\n" ++ "      (jump j1 a1))\n" ++ "    (block c1b ()\n" ++ "      (= (b1 val) (l.load (type val) y (i 11)))\n" ++ "      (jump j1 b1))\n" ++ "    (block j1 ((p1 val))\n" ++ "      (= (k2 val) (h.const (i 2)))\n" ++ "      (= (c2 b1) (l.eq k (i 104)))\n" ++ "      (br c2 h2 c2b))\n" ++ "    (block h2 ()\n" ++ "      (= (r1 val) (h.refine p1 (tag 0)))\n" ++ "      (jump j2 r1))\n" ++ "    (block c2b ()\n" ++ "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" ++ "      (jump j2 r2))\n" ++ "    (block j2 ((p2 val))\n" ++ "      (ret p2))))"),
    Pr = xa_air_parse_str(Src),
    Pv = case al_truthy(xa_air_err_p(Pr)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Pr))
    end,
    Lo = case al_truthy(xa_air_err_p(Pr)) of
        true -> Pr;
        false -> xa_air_opt_l_mod(al_cdr(Pr))
    end,
    Lv = case al_truthy(xa_air_err_p(Lo)) of
        true -> [nil, nil];
        false -> xa_air_verify_mod(al_cdr(Lo))
    end,
    Names = ["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"],
    case (not al_null(al_car(Pv))) of
        true ->
            case (not al_truthy(xa_air_err_p(Lo))) of
                true ->
                    case (not al_null(al_car(Lv))) of
                        true ->
                            xa_air_opt_st_w8_fd_joins_kept_p(al_cdr(Lo), Names);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran.
xa_air_opt_st_w8_fd_joins_kept_p(M, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> Fn = xa_air_opt_st_find_fn(M, al_car(Names)),
        case ((Fn =:= nil orelse Fn =:= []) orelse al_null(maps:get("j1", xa_air_fn_blkidx(Fn), nil))) of
            true -> nil;
            false -> xa_air_opt_st_w8_fd_joins_kept_p(M, al_cdr(Names))
        end
    end.

%% Filters a list of self-test check outcomes to collect only non-nil failure names.
xa_air_opt_st_collect_fails(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_st_collect_fails(
                al_cdr(Xs),
                case al_null(al_car(Xs)) of
                    true -> Acc;
                    false -> al_cons(al_car(Xs), Acc)
                end
            )
    end.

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

al_eq(A, B) -> A =:= B.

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

