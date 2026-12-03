% [Alien pure view (erlang) | 527 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_l_fixnum_fits/1, xa_air_l_sym_eq/2, xa_air_l_head_name/1, xa_air_l_join_errs/2, xa_air_l_n_vals/2, xa_air_l_take_n/3, xa_air_l_map_vars/2, xa_air_l_bang_sym_p/1, xa_air_l_kw_free_p/3, xa_air_l_mk_st/4, xa_air_l_st_fn/1, xa_air_l_st_arity/1, xa_air_l_st_retcnt/1, xa_air_l_st_fnsigs/1, xa_air_l_st_datatbl/1, xa_air_l_st_datarev/1, xa_air_l_st_dataid/1, xa_air_l_st_vid/1, xa_air_l_st_bid/1, xa_air_l_st_used/1, xa_air_l_st_bname/1, xa_air_l_st_bparams/1, xa_air_l_st_binsts/1, xa_air_l_st_battrs/1, xa_air_l_st_fblks/1, xa_air_l_st_loophdr/1, xa_air_l_st_adepth/1, xa_air_l_st_cstack/1, xa_air_l_st_rcaps/1, xa_air_l_st_fncaps/1, xa_air_l_st_retguards/1, xa_air_l_st_selftgt/1, xa_air_l_st_pguards/1, xa_air_l_st_pureclop/1, xa_air_l_st_ismainp/1, xa_air_l_st_lamid/1, xa_air_l_st_lifted/1, xa_air_l_st_setqnames/1, xa_air_l_st_mutkeys/1, xa_air_l_st_mutvals/1, xa_air_l_st_mutid/1, xa_air_l_st_rootfn/1, xa_air_l_st_fbip/1, xa_air_l_st_with_cold/2, xa_air_l_st_reset_fn/9, xa_air_l_st_set_blk/5, xa_air_l_st_add_fblk/2, xa_air_l_st_set_vid/3, xa_air_l_st_set_vid_only/2, xa_air_l_st_set_vid_inst/3, xa_air_l_st_push_inst/2, xa_air_l_st_set_bid/2, xa_air_l_st_set_data/4, xa_air_l_st_set_loophdr/1, xa_air_l_st_set_adepth/2, xa_air_l_st_set_cstack/2, xa_air_l_st_add_cap/2, xa_air_l_st_set_opts/5, xa_air_l_st_set_fbip/2, xa_air_l_st_set_mut/4, xa_air_l_st_set_lam/4, xa_air_l_st_mk_lam/11, xa_air_l_st_restore_lam/4, xa_air_l_fresh_val_loop/3, xa_air_l_fresh_val/2, xa_air_l_fresh_vals_loop/4, xa_air_l_fresh_blk/2, xa_air_l_intern_data/5, xa_air_l_alloc_data/4, xa_air_l_small_vec_push/4, xa_air_l_small_sexp_p/3, xa_air_l_caps_attrs/1, xa_air_l_open_blk/4, xa_air_l_emit_inst/2, xa_air_l_close_blk/2, xa_air_l_emit1/5, xa_air_l_emit1_attrs/6, xa_air_l_emit1_facts/6, xa_air_l_mk_dst_specs/2, xa_air_l_emit_mv/6, xa_air_l_emit_0/3, xa_air_l_emit_str_const/2, xa_air_l_emit_nil/1, xa_air_l_emit_t/1, xa_air_l_emit_int/2, xa_air_l_emit_f64/2, xa_air_l_emit_pair_data/2, xa_air_l_emit_vec_data/2, xa_air_l_emit_sym/2, xa_air_l_b1_to_val/2, xa_air_l_pad_vals_loop/4, xa_air_l_guard_kind_sym/1, xa_air_l_guard_kind/1, xa_air_l_valid_ssa_nm_p/1, xa_air_l_fresh_param_name/3, xa_air_l_var_sym_str/1, xa_air_l_parse_param/1, xa_air_l_parse_params_collect/3, xa_air_l_finalize_params_loop/6, xa_air_l_parse_params_full/1, xa_air_l_parse_params_loop/4, xa_air_l_parse_one_cap/1, xa_air_l_parse_cap_list/2, xa_air_l_parse_caps/1, xa_air_l_strip_contracts/1, xa_air_l_ret_count_from_type/1, xa_air_l_ret_guards_list/3, xa_air_l_ret_guards_from_type/1, xa_air_l_let_bind_name/1, xa_air_l_special_form_p/1, xa_air_l_push_all_mode/5, xa_air_l_push_seq_mode/5, xa_air_l_bind_let_names/2, xa_air_l_bind_sym_names/2, xa_air_l_push_let_binds/6, xa_air_l_push_cond_clauses/5, xa_air_l_push_case_clauses/6, xa_air_l_push_thread_nonlast/3, xa_air_l_retcnt_capacity/1, xa_air_l_infer_call_retcnt/3, xa_air_l_infer_call_retcnt_args/4, xa_air_l_infer_retcnt_loop/4, xa_air_l_seed_param_names_set/2, xa_air_l_infer_expr_retcnt/3, xa_air_l_infer_fn_retcnt/3, xa_air_l_fnsigs_to_retmap_defs/2, xa_air_l_call_can_mv_p/4, xa_air_l_call_can_mv_p_args/5, xa_air_l_expr_can_mv_loop/3, xa_air_l_build_mv_cand_set/2, xa_air_l_filter_mv_defs/4, xa_air_l_retcnt_fp_pass/3, xa_air_l_retcnt_fp_loop/3, xa_air_l_apply_retcnt_defs/5, xa_air_l_parse_def/1, xa_air_l_resolve_retcnts/2, xa_air_l_exact_mv_loop/5, xa_air_l_exact_cands/3, xa_air_l_exact_fp_pass/5, xa_air_l_exact_fp_loop/5, xa_air_l_scan_top_loop/5, xa_air_l_validate_thread_steps/1, xa_air_l_const_vec_loop/1, xa_air_l_const_vec_elems/1, xa_air_l_quote_eval/2, xa_air_l_pred_kind/1, xa_air_l_cmp_op/1, xa_air_l_unary_h_op/1, xa_air_l_compound_pair_ops/1, xa_air_l_binary_h_op/1, xa_air_l_ternary_h_op/1, xa_air_l_rt_builtin/1, xa_air_l_fold_binop_loop/4, xa_air_l_build_list_loop/3, xa_air_l_build_map_loop/3, xa_air_l_check_let_binds/2, xa_air_l_check_mv_vars/2, xa_air_l_lookup_var/2, xa_air_l_bind_lex/4, xa_air_l_bind_parallel_env_st/3, xa_air_l_bind_mv_env_st/4, xa_air_l_bind_parallel_env/2, xa_air_l_bind_mv_env/3, xa_air_l_mut_blk_args_keys/3, xa_air_l_mut_blk_args/1, xa_air_l_put_mut_params/3, xa_air_l_open_blk_mut/4, xa_air_l_jump_term/3, xa_air_l_br_term/4, xa_air_l_apply_refine/4, xa_air_l_apply_pguards_loop/4, xa_air_l_emit_br_plain/3, xa_air_l_emit_one_retguard/3, xa_air_l_emit_pvec_retguard/2, xa_air_l_apply_retguards_loop/4, xa_air_l_tail_retguard_kind/1, xa_air_l_result_count/1, xa_air_l_emit_catch_exit/3, xa_air_l_finish_val/4, xa_air_l_ret_guards_covered_p/2, xa_air_l_return/5, xa_air_l_jump_result/5, xa_air_l_open_join_return/5, xa_air_l_res_to_vars/3, xa_air_l_pure_clo_ok_p/1, xa_air_l_clo_call_attrs/1, xa_air_l_is_case_default_p/1, xa_air_l_is_cond_default_p/3, xa_air_l_unwind_arenas_loop/3, xa_air_l_eval_seq/6, xa_air_l_eval_cond/8, xa_air_l_eval_case_keys/7, xa_air_l_step_case_clause/9, xa_air_l_step_cond_clause/8, xa_air_l_finish_args/6, xa_air_l_eval_args_last/7, xa_air_l_eval_args/6, xa_air_l_direct_callee_sym_p/3, xa_air_l_direct_callee_p/3, xa_air_l_arity_err/4, xa_air_l_plan_builtin_opts/8, xa_air_l_plan_builtin/7, xa_air_l_plan_call_opts/8, xa_air_l_plan_call/7, xa_air_l_eval_thread_step/7, xa_air_l_push_list_items/4, xa_air_l_push_cond_scan/2, xa_air_l_push_case_scan/2, xa_air_l_scan_setq_loop/2, xa_air_l_scan_setq_names/1, xa_air_l_push_bound_all/3, xa_air_l_push_let_bnd/4, xa_air_l_push_cond_bnd/3, xa_air_l_push_case_bnd/3, xa_air_l_collect_mkeys_loop/4, xa_air_l_union_mkeys_loop/3, xa_air_l_collect_setq_mkeys/3, xa_air_l_push_thread_bnd/3, xa_air_l_free_vars_loop/5, xa_air_l_seed_param_env_mut/5, xa_air_l_bind_body_params_mut/5, xa_air_l_emit_lam_caps_loop/5, xa_air_l_fresh_lam_name/3, xa_air_l_cap_vars_loop/2, xa_air_l_lower_lambda/4, xa_air_l_unbox_f64_loop/3, xa_air_l_store_raw_fields/5, xa_air_l_unwrap_tag_sym/1, xa_air_l_emit_raw_f64_struct/3, xa_air_l_unbox_i64_loop/3, xa_air_l_emit_raw_i64_struct/3, xa_air_l_emit_raw_checked_ref/4, xa_air_l_symcase_ascii_p/3, xa_air_l_symcase_byte_at/2, xa_air_l_symcase_key/3, xa_air_l_symcase_key3/4, xa_air_l_symcase_cands_loop/3, xa_air_l_symcase_clamp_cands_loop/3, xa_air_l_symcase_take/3, xa_air_l_symcase_pair_keys/5, xa_air_l_symcase_pair_keys3/6, xa_air_l_symcase_find_sels2/4, xa_air_l_symcase_find_sels1/3, xa_air_l_symcase_find_sels3/4, xa_air_l_symcase_find_sels/3, xa_air_l_symcase_next_pow2/2, xa_air_l_symcase_try_slots/5, xa_air_l_symcase_try_shifts/4, xa_air_l_symcase_try_mults/4, xa_air_l_symcase_try_ms/4, xa_air_l_symcase_solve/4, xa_air_l_case_scan_keys/4, xa_air_l_case_scan_clauses/4, xa_air_l_case_filter_rem/4, xa_air_l_case_plan/1, xa_air_l_case_alloc_arms/4, xa_air_l_symcase_emit_byte/5, xa_air_l_symcase_emit_key/7, xa_air_l_symcase_build_slots/9, xa_air_l_symcase_emit_slot_blks/4, xa_air_l_symcase_emit_nonphf/5, xa_air_l_symcase_emit/6, xa_air_l_case_fx_runs/2, xa_air_l_case_fx_merge/3, xa_air_l_case_fx_merge_pass/2, xa_air_l_case_fx_sort_loop/1, xa_air_l_case_fx_mk_arms/4, xa_air_l_case_fx_emit_bst/6, xa_air_l_case_fx_emit/7, xa_air_l_case_emit_rem_test/3, xa_air_l_case_emit_rem_chain/5, xa_air_l_step_sw_arm/10, xa_air_l_emit_case_plan/7, xa_air_l_eval_call/6, xa_air_l_fbip_var_p/4, xa_air_l_fbip_bind_map/3, xa_air_l_cmod_fbip_pnames_loop/5, xa_air_l_ap_sym/2, xa_air_l_ap_names/4, xa_air_l_ap_binds/3, xa_air_l_ap_tail_expr/2, xa_air_l_ap_elems/4, xa_air_l_ap_pairs/4, xa_air_l_ap_clause/4, xa_air_l_ap_clauses/6, xa_air_l_apply_dispatch/3, xa_air_l_apply_spread_p/3, xa_air_l_apply_spread_args/2, xa_air_l_fnsigs_retmap_keys/3, xa_air_l_fnsigs_to_retmap/1, xa_air_l_builtin_sym_p/1, xa_air_l_eval/6, xa_air_l_cont_term_pass_p/1, xa_air_l_emit_raw_struct_p/8, xa_air_l_cont/3, xa_air_l_params_add_nil_facts/2, xa_air_l_reg_params_vt/5, xa_air_l_reg_dsts_vt/8, xa_air_l_reg_insts_vt/7, xa_air_l_build_blks_loop/9, xa_air_l_seed_param_env/3, xa_air_l_has_nonnil_p/1, xa_air_l_emit_param_guards_loop/4, xa_air_l_bind_body_params_loop/4, xa_air_l_lower_def/2, xa_air_l_lower_defs_loop/3, xa_air_l_op_local_eff/8, xa_air_l_scan_insts_eff/8, xa_air_l_scan_blks_eff/8, xa_air_l_term_succs/3, xa_air_l_catch_succs/5, xa_air_l_blk_succs/2, xa_air_l_has_back_edge_dfs/5, xa_air_l_has_back_edge_fast_p/2, xa_air_l_fn_local_info/3, xa_air_l_build_fn_map/2, xa_air_l_collect_local_infos/4, xa_air_l_build_leff_adj/3, xa_air_l_has_str_p/2, xa_air_l_tarjan_pop_scc/4, xa_air_l_scc_callees_eff/3, xa_air_l_scc_compute_eff/5, xa_air_l_scc_store_eff/3, xa_air_l_tarjan_dfs/9, xa_air_l_tarjan_outer/9, xa_air_l_apply_effs/3, xa_air_l_fix_effects_opts/2, xa_air_l_fix_effects/1, xa_air_lower_mod_forms_ext/5, xa_air_l_lower_mod_forms_opts/4, xa_air_l_cmod_in_str_list_p/2, xa_air_l_cmod_tag_sym_name/1, xa_air_l_cmod_body_expr/1, xa_air_l_cmod_struct_guard_expr/3, xa_air_l_cmod_wrap_ret_guard/3, xa_air_l_cmod_has_struct_param_p/2, xa_air_l_cmod_rev_param_types/4, xa_air_l_cmod_wrap_param_guards_rev/4, xa_air_l_cmod_guard_reserved_names/0, xa_air_l_cmod_any_reserved_param_p/1, xa_air_l_cmod_guard_fresh_params/3, xa_air_l_cmod_raw_i64_ref_p/1, xa_air_l_cmod_raw_i64_ctor_p/3, xa_air_l_cmod_type_sym_name/2, xa_air_l_cmod_guard_kind_str/1, xa_air_l_cmod_collect_params/5, xa_air_l_cmod_caps_mask/2, xa_air_l_cmod_struct_ret_guard/2, xa_air_l_cmod_build_def/6, xa_air_l_cmod_scan_defs_loop/8, xa_air_l_cmod_parse_plist/4, xa_air_l_cmod_parse_opts/1, xa_air_l_scan_cmod/3, xa_air_l_cmod_pure_clo_p/2, xa_air_l_lower_mod_cmod_opts/3, xa_air_lower_mod_forms_opts/4, xa_air_lower_mod_forms/3, xa_air_lower_forms/2, xa_air_lower_str/2, xa_air_lower_to_text/2, xa_air_h2l_mk_st/3, xa_air_h2l_st_vid/1, xa_air_h2l_st_insts/1, xa_air_h2l_st_fblks/1, xa_air_h2l_st_bid/1, xa_air_h2l_st_uvals/1, xa_air_h2l_st_ublks/1, xa_air_h2l_st_subst/1, xa_air_h2l_st_bname/1, xa_air_h2l_st_bparams/1, xa_air_h2l_st_battrs/1, xa_air_h2l_st_src/1, xa_air_h2l_st_kmap/1, xa_air_h2l_st_dkmap/1, xa_air_h2l_st_f64map/1, xa_air_h2l_st_elidebox/1, xa_air_h2l_st_traptype/1, xa_air_h2l_st_with_cold/2, xa_air_h2l_st_set_vid/2, xa_air_h2l_st_set_vid_inst/3, xa_air_h2l_st_push_inst/2, xa_air_h2l_st_set_bid/2, xa_air_h2l_st_set_blk/5, xa_air_h2l_st_add_fblk/2, xa_air_h2l_st_set_src/2, xa_air_h2l_st_set_kinds/3, xa_air_h2l_st_set_f64map/2, xa_air_h2l_st_set_elidebox/2, xa_air_h2l_st_set_traptype/2, xa_air_h2l_fresh_val/1, xa_air_h2l_fresh_blk/1, xa_air_h2l_trap_find/2, xa_air_h2l_ensure_type_trap_blk/3, xa_air_h2l_finish_local_trap_blk/4, xa_air_h2l_emit_trap_blk_val/5, xa_air_h2l_open_blk/4, xa_air_h2l_emit_inst/2, xa_air_h2l_close_blk/2, xa_air_h2l_emit/5, xa_air_h2l_emit_facts/6, xa_air_h2l_emit_dst/6, xa_air_h2l_emit_fresh/4, xa_air_h2l_emit_fresh_attrs/5, xa_air_h2l_jump_term/3, xa_air_h2l_br_term/6, xa_air_h2l_emit_trap_blk/4, xa_air_h2l_build_data_kinds/2, xa_air_h2l_extract_fact_kind/1, xa_air_h2l_op_is_kind_p/3, xa_air_h2l_inst_kind/5, xa_air_h2l_seed_params/3, xa_air_h2l_seed_dsts/2, xa_air_h2l_seed_insts/7, xa_air_h2l_seed_blks/8, xa_air_h2l_rec_term_preds/4, xa_air_h2l_scan_preds/5, xa_air_h2l_prop_param_kinds/3, xa_air_h2l_prop_single_pred/7, xa_air_h2l_rec_edge_args/2, xa_air_h2l_mark_inst_blkrefs/2, xa_air_h2l_scan_inst_blkrefs/4, xa_air_h2l_scan_edges/5, xa_air_h2l_mp_edges_arity_p/2, xa_air_h2l_mp_cands/6, xa_air_h2l_mp_cset_params/3, xa_air_h2l_mp_cset/3, xa_air_h2l_mp_arg_kind/4, xa_air_h2l_mp_meet/2, xa_air_h2l_mp_edges_meet/6, xa_air_h2l_mp_update_params/7, xa_air_h2l_mp_pass/5, xa_air_h2l_mp_fix/5, xa_air_h2l_mp_merge/3, xa_air_h2l_prop_multi_pred/4, xa_air_h2l_resolve_var/3, xa_air_h2l_subst_blkref/2, xa_air_h2l_subst_op/2, xa_air_h2l_subst_ops/3, xa_air_h2l_kind_spec/1, xa_air_h2l_emit_subtag_loop/5, xa_air_h2l_emit_is_join_res/2, xa_air_h2l_emit_is/4, xa_air_h2l_const_fixnum/3, xa_air_h2l_op_known_fix_p/3, xa_air_h2l_known_vec_new_p/2, xa_air_h2l_pow2_exp_loop/2, xa_air_h2l_pow2_exp/1, xa_air_h2l_pow2_val_loop/2, xa_air_h2l_fx_unbox/3, xa_air_h2l_fx_tag_cond/5, xa_air_h2l_guard_fx2/7, xa_air_h2l_fx_bin_l_op/1, xa_air_h2l_fx_cmp_l_op/1, xa_air_h2l_emit_pow2_divmod_body/6, xa_air_h2l_floor_adjust_cond/3, xa_air_h2l_floor_adjust_const/5, xa_air_h2l_emit_floored_divmod_body/8, xa_air_h2l_emit_fx_divmod/8, xa_air_h2l_emit_fx/10, xa_air_h2l_gen_arith_info/1, xa_air_h2l_gen_cmp_info/1, xa_air_h2l_emit_gen_arith_body/10, xa_air_h2l_emit_gen_arith/9, xa_air_h2l_emit_gen_cmp/9, xa_air_h2l_emit_gen_divmod_guards/13, xa_air_h2l_emit_gen_divmod/9, xa_air_h2l_rt_op_name/2, xa_air_h2l_emit_cons/6, xa_air_h2l_emit_car_cdr/6, xa_air_h2l_emit_at_fast/6, xa_air_h2l_emit_nth/4, xa_air_h2l_nth_steps/5, xa_air_h2l_store_vec_elems/4, xa_air_h2l_emit_vec_new/5, xa_air_h2l_emit_numberp/3, xa_air_h2l_emit_vec_len/5, xa_air_h2l_box_i64_idx/2, xa_air_h2l_emit_vec_ref/9, xa_air_h2l_emit_str_len/4, xa_air_h2l_emit_str_byte/8, xa_air_h2l_eqv_imm_bits/3, xa_air_h2l_short_str_const/4, xa_air_h2l_ascii_p/3, xa_air_h2l_str_word/6, xa_air_h2l_emit_equal_str/4, xa_air_h2l_equal_str_words/8, xa_air_h2l_emit_skip_ws/6, xa_air_h2l_emit_map_get/5, xa_air_h2l_f64_bin_lop/1, xa_air_h2l_f64_cmp_pred/1, xa_air_h2l_lookup_unboxed_f64/2, xa_air_h2l_unbox_f64_chk/5, xa_air_h2l_box_f64_to/5, xa_air_h2l_emit_f64_from_fix/6, xa_air_h2l_emit_f64_dyn_unboxed/3, xa_air_h2l_emit_f64_bin/10, xa_air_h2l_emit_f64_sqrt/6, xa_air_h2l_emit_f64_cmp/8, xa_air_h2l_emit_f64_unbox/4, xa_air_h2l_box_i64_idx_op/4, xa_air_h2l_reuse_attrs/2, xa_air_h2l_const_nonneg_idx/4, xa_air_h2l_emit_f64_to_str/11, xa_air_h2l_inst/4, xa_air_h2l_inst_slow/11, xa_air_h2l_is_f64_consumer_op_p/5, xa_air_h2l_is_f64_box_cand_p/8, xa_air_h2l_scan_f64_defs_insts/10, xa_air_h2l_scan_f64_defs_blks/8, xa_air_h2l_mark_vars_stk/3, xa_air_h2l_mark_f64_arg/9, xa_air_h2l_scan_f64_uses_insts/9, xa_air_h2l_scan_f64_uses_blks/8, xa_air_h2l_build_elide_set/3, xa_air_h2l_f64_elide_set/5, xa_air_h2l_insts_loop/6, xa_air_h2l_blks_loop/5, xa_air_h2l_insts_has_region_p/3, xa_air_h2l_fn_has_region_p/3, xa_air_h2l_emit_shared_trap_blks/2, xa_air_h2l_fn_with_data/2, xa_air_h2l_fn/1, xa_air_h2l_fns_loop/3, xa_air_h2l_mod/1, xa_air_lower_to_l_mod_forms/3, xa_air_lower_to_l_forms/2, xa_air_lower_to_l_text/2]).
-export_type([xa_air_l_str_list/0, xa_air_l_sym_list/0, xa_air_l_str_pair/0, xa_air_l_str_map/0, xa_air_l_str_set/0, xa_air_l_eff_map/0]).

%% List of SSA variable names, diagnostic messages, or reserved identifier strings.
-type xa_air_l_str_list() :: list(string()).

%% List of generated or parameter symbol names in AST lowering.
-type xa_air_l_sym_list() :: list(atom()).

%% Pair of AIR-H opcode strings for compound accessor expansions (`cadr`/`cddr`/etc.).
-type xa_air_l_str_pair() :: {string(), string()}.

%% String-to-string lookup map used by lowering environments and kind maps.
-type xa_air_l_str_map() :: #{string() => string()}.

%% String membership set used by Tarjan SCC and f64 box-elision analyses.
-type xa_air_l_str_set() :: #{string() => boolean()}.

%% Function-name to effect-bitmask map used by interprocedural effect summarization.
-type xa_air_l_eff_map() :: #{string() => integer()}.

%% Check whether an integer fits in the signed 61-bit tagged fixnum range ([-2^60, 2^60-1]).
% -spec xa_air_l_fixnum_fits(any()) -> boolean().
xa_air_l_fixnum_fits(N) ->
    ((N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Test whether a value is a symbol whose print name equals the target string.
% -spec xa_air_l_sym_eq(any(), string()) -> boolean().
xa_air_l_sym_eq(S, Target) ->
    (is_atom(S) andalso (symbol_to_string(S) =:= Target)).

%% Extract the leading symbol name of a list form as a string, or nil for non-symbol heads.
xa_air_l_head_name(Expr) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
        true -> symbol_to_string(al_car(Expr));
        false -> nil
    end.

%% Concatenate verifier error entries into a single `; `-delimited diagnostic string.
% -spec xa_air_l_join_errs(any(), string()) -> string().
xa_air_l_join_errs(Errs, Acc) ->
    case (Errs =:= nil orelse Errs =:= []) of
        true -> Acc;
        false -> case (is_list(Errs) andalso Errs =/= []) of
            true -> Hd = al_car(Errs),
            S = case is_list(Hd) of
                true -> Hd;
                false -> al_str(Hd)
            end,
            Nxt = case (Acc =:= "") of
                true -> S;
                false -> xa_cat3(Acc, "; ", S)
            end,
            xa_air_l_join_errs(al_cdr(Errs), Nxt);
            false -> S_1 = case is_list(Errs) of
                true -> Errs;
                false -> al_str(Errs)
            end,
            case (Acc =:= "") of
                true -> S_1;
                false -> xa_cat3(Acc, "; ", S_1)
            end
        end
    end.

%% Build an AIR return-type list containing the requested count of `val` entries.
% -spec xa_air_l_n_vals(integer(), xa_air_l_str_list()) -> xa_air_l_str_list().
xa_air_l_n_vals(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_l_n_vals(al_wrap((N - 1)), ["val" | Acc])
    end.

%% Take the first N elements of a list, padding missing tail slots with nil.
% -spec xa_air_l_take_n(list(), integer(), list()) -> list().
xa_air_l_take_n(Xs, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> xa_air_l_take_n(nil, al_wrap((N - 1)), [nil | Acc]);
            false -> xa_air_l_take_n(al_cdr(Xs), al_wrap((N - 1)), [al_car(Xs) | Acc])
        end
    end.

%% Wrap SSA variable names into `(var <name>)` AIR instruction operands.
% -spec xa_air_l_map_vars(xa_air_l_str_list(), list()) -> list().
xa_air_l_map_vars(Vnames, Acc) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_map_vars(al_cdr(Vnames), [[var, al_car(Vnames)] | Acc])
    end.

%% Recognize `!`-prefixed capability or annotation symbols (length > 1, leading `!`).
% -spec xa_air_l_bang_sym_p(any()) -> boolean().
xa_air_l_bang_sym_p(X) ->
    case is_atom(X) of true -> begin
        S = symbol_to_string(X),
        ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33))
    end; false -> nil end.

%% Check that a syntactic keyword is not shadowed by a lexical binding or user function.
% -spec xa_air_l_kw_free_p(string(), any(), any()) -> boolean().
xa_air_l_kw_free_p(Nm, Env, FnSigs) ->
    (al_null(xa_sb_has_p(Nm, Env)) andalso al_null(xa_sb_has_p(Nm, FnSigs))).

%% State vector: 5-slot hot (vec vid insts-rev blk-hdr fblks cold) + 25-slot cold
%% Hot slots:
%%  0: next-vid          1: cur-binsts-rev    2: blk-hdr (nil or (vec bname bparams battrs))
%%  3: finished-blks-rev 4: cold (25 slots)
%% Cold slots:
%%  0: cur-fn            1: cur-arity         2: cur-ret-count     3: fn-sigs
%%  4: data-tbl          5: data-rev          6: next-data-id      7: next-bid
%%  8: used-names        9: loop-hdr-p       10: arena-depth      11: catch-stack
%%  12: req-caps         13: fn-caps          14: ret-guards       15: (self-target . pguards)
%%  16: pure-clo-p       17: is-main-p        18: next-lam-id      19: lifted-fns-rev
%%  20: setq-names       21: mut-keys         22: mut-vals         23: next-mut-id
%%  24: root-fn
xa_air_l_mk_st(FnSigs, DataTbl, DataRev, NextDataId) ->
    al_vec([0, nil, nil, nil, al_vec([nil, 0, 1, FnSigs, DataTbl, DataRev, NextDataId, 0, #{}, nil, 0, nil, 0, 0, nil, ["entry"], nil, nil, 0, nil, nil, nil, nil, 0, nil, nil])]).

%% Read the name of the function currently being lowered from cold state.
xa_air_l_st_fn(St) ->
    al_at(al_at(St, 4), 0).

%% Read the parameter count of the function currently being lowered.
xa_air_l_st_arity(St) ->
    al_at(al_at(St, 4), 1).

%% Read the declared or inferred return arity of the current function (negative means callee-forwarded).
xa_air_l_st_retcnt(St) ->
    al_at(al_at(St, 4), 2).

%% Read the module function signature map (`name -> (arity retcnt caps ret-guards)`).
xa_air_l_st_fnsigs(St) ->
    al_at(al_at(St, 4), 3).

%% Read the deduplication map from interned constant keys to module data labels.
xa_air_l_st_datatbl(St) ->
    al_at(al_at(St, 4), 4).

%% Read the reversed list of interned module data entries emitted so far.
xa_air_l_st_datarev(St) ->
    al_at(al_at(St, 4), 5).

%% Read the next sequential counter for interned module data labels.
xa_air_l_st_dataid(St) ->
    al_at(al_at(St, 4), 6).

%% Read the next SSA value counter used to mint fresh virtual register names.
xa_air_l_st_vid(St) ->
    al_at(St, 0).

%% Read the next basic-block counter used to mint fresh block labels.
xa_air_l_st_bid(St) ->
    al_at(al_at(St, 4), 7).

%% Read the set of reserved SSA names (such as parameters) that fresh value IDs must avoid.
xa_air_l_st_used(St) ->
    al_at(al_at(St, 4), 8).

%% Read the label of the currently open basic block, or nil when no block is open.
xa_air_l_st_bname(St) ->
    H = al_at(St, 2),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 0)
    end.

%% Read the SSA block-parameter list of the currently open basic block.
xa_air_l_st_bparams(St) ->
    H = al_at(St, 2),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 1)
    end.

%% Read the reversed instruction list accumulated in the currently open basic block.
xa_air_l_st_binsts(St) ->
    al_at(St, 1).

%% Read the attribute list (e.g. `cold`, `handler`) of the currently open basic block.
xa_air_l_st_battrs(St) ->
    H = al_at(St, 2),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 2)
    end.

%% Read the reversed list of finalized raw basic blocks for the current function.
xa_air_l_st_fblks(St) ->
    al_at(St, 3).

%% Read whether a self-tail-call back-edge was emitted, requiring a `loop-header` block attribute.
xa_air_l_st_loophdr(St) ->
    al_at(al_at(St, 4), 9).

%% Read the current lexical nesting depth of enclosing `with-arena` regions.
xa_air_l_st_adepth(St) ->
    al_at(al_at(St, 4), 10).

%% Read the stack of lexically enclosing `catch-return` frames for local early-return lowering.
xa_air_l_st_cstack(St) ->
    al_at(al_at(St, 4), 11).

%% Read the bitmask of capabilities dynamically required by instructions lowered in the current function.
xa_air_l_st_rcaps(St) ->
    al_at(al_at(St, 4), 12).

%% Read the declared capability bitmask of the function currently being lowered.
xa_air_l_st_fncaps(St) ->
    al_at(al_at(St, 4), 13).

%% Read the per-slot return type guard kinds enforced before returning from the current function.
xa_air_l_st_retguards(St) ->
    al_at(al_at(St, 4), 14).

%% Read the target block label for self-tail-call jumps (`entry` or `body_0` after parameter guards).
xa_air_l_st_selftgt(St) ->
    al_car(al_at(al_at(St, 4), 15)).

%% Read the per-parameter scalar guard kinds re-enforced on self-tail-call back-edges, or nil when none exist.
xa_air_l_st_pguards(St) ->
    al_cdr(al_at(al_at(St, 4), 15)).

%% Read whether closures in this module are statically verified pure (omitting `dyn` caps on calls).
xa_air_l_st_pureclop(St) ->
    al_at(al_at(St, 4), 16).

%% Read whether the function currently being lowered is the synthetic top-level entry function.
xa_air_l_st_ismainp(St) ->
    al_at(al_at(St, 4), 17).

%% Read the next sequential counter for naming lifted `lambda` functions.
xa_air_l_st_lamid(St) ->
    al_at(al_at(St, 4), 18).

%% Read the reversed list of lifted `lambda` AIR functions accumulated across the module.
xa_air_l_st_lifted(St) ->
    al_at(al_at(St, 4), 19).

%% Read the set of variable names assigned via `__xa_setq` anywhere in the current function.
xa_air_l_st_setqnames(St) ->
    al_at(al_at(St, 4), 20).

%% Read the ordered list of active mutable-variable keys threaded as implicit SSA block parameters.
xa_air_l_st_mutkeys(St) ->
    al_at(al_at(St, 4), 21).

%% Read the map from active mutable-variable keys to their current SSA value names.
xa_air_l_st_mutvals(St) ->
    al_at(al_at(St, 4), 22).

%% Read the next disambiguating ID counter for unique mutable-variable keys (`name@id`).
xa_air_l_st_mutid(St) ->
    al_at(al_at(St, 4), 23).

%% Read the enclosing top-level function name used to namespace lifted lambda symbols.
xa_air_l_st_rootfn(St) ->
    al_at(al_at(St, 4), 24).

%% Read the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`, or nil.
xa_air_l_st_fbip(St) ->
    al_at(al_at(St, 4), 25).

%% Rebuild the hot 5-slot lowering state vector with a replacement cold state vector.
xa_air_l_st_with_cold(St, Ncold) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), al_at(St, 3), Ncold]).

%% Reset per-function lowering state (blocks, counters, caps, mutables) while preserving module-wide data
%% and lifted lambdas.
xa_air_l_st_reset_fn(St, Fname, Arity, Retcnt, Used, FnCaps, RetGuards, SelfTgt, Pguards) ->
    C = al_at(St, 4),
    al_vec([0, nil, nil, nil, al_vec([Fname, Arity, Retcnt, al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), 0, Used, nil, 0, nil, 0, FnCaps, RetGuards, [SelfTgt | Pguards], al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), nil, #{}, 0, al_at(C, 24), nil])]).

%% Replace the currently open basic block header and instruction list in the lowering state.
xa_air_l_st_set_blk(St, Bname, Bparams, Binsts, Battrs) ->
    Hdr = case ((Bname =:= nil orelse Bname =:= []) andalso (Bparams =:= nil orelse Bparams =:= []) andalso (Battrs =:= nil orelse Battrs =:= [])) of
        true -> nil;
        false -> al_vec([Bname, Bparams, Battrs])
    end,
    al_vec([al_at(St, 0), Binsts, Hdr, al_at(St, 3), al_at(St, 4)]).

%% Prepend a closed raw block to the function's finished block list and clear the open block.
xa_air_l_st_add_fblk(St, Fblk) ->
    al_vec([al_at(St, 0), nil, nil, [Fblk | al_at(St, 3)], al_at(St, 4)]).

%% Update both the next SSA value counter and the reserved-names map.
xa_air_l_st_set_vid(St, Vid, Used) ->
    C = al_at(St, 4),
    al_vec([Vid, al_at(St, 1), al_at(St, 2), al_at(St, 3), al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), Used, al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])]).

%% Advance the hot SSA value counter without reallocating the cold state vector.
xa_air_l_st_set_vid_only(St, Vid) ->
    al_vec([Vid, al_at(St, 1), al_at(St, 2), al_at(St, 3), al_at(St, 4)]).

%% Atomically advance the SSA value counter and prepend an emitted instruction to the open block.
xa_air_l_st_set_vid_inst(St, Vid, Ins) ->
    al_vec([Vid, [Ins | al_at(St, 1)], al_at(St, 2), al_at(St, 3), al_at(St, 4)]).

%% Prepend an instruction onto the currently open basic block's reversed instruction list.
xa_air_l_st_push_inst(St, Ins) ->
    al_vec([al_at(St, 0), [Ins | al_at(St, 1)], al_at(St, 2), al_at(St, 3), al_at(St, 4)]).

%% Update the next basic-block ID counter in the cold lowering state.
xa_air_l_st_set_bid(St, Bid) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), Bid, al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Update the module interned-data lookup table, reversed entry list, and next data ID counter.
xa_air_l_st_set_data(St, DataTbl, DataRev, DataId) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), DataTbl, DataRev, DataId, al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Mark the current function as having a self-tail-call back-edge so its target block gets `loop-header`.
xa_air_l_st_set_loophdr(St) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), true, al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Update the active `with-arena` nesting depth in the lowering state.
xa_air_l_st_set_adepth(St, Ad) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), Ad, al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Replace the active lexical `catch-return` handler stack in the lowering state.
xa_air_l_st_set_cstack(St, Cs) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), Cs, al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Bitwise-OR a required capability bitmask into the current function's observed capability set.
xa_air_l_st_add_cap(St, CapBit) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), (al_at(C, 12) bor CapBit), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Configure per-function lowering options: immutable module-wide pure-closure mode, entry-function flag, `setq` set,
%% and root function name.
xa_air_l_st_set_opts(St, PureCloP, IsMainP, SetqNames, RootFn) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), PureCloP, IsMainP, al_at(C, 18), al_at(C, 19), SetqNames, al_at(C, 21), al_at(C, 22), al_at(C, 23), RootFn, al_at(C, 25)])).

%% Set the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`.
xa_air_l_st_set_fbip(St, FbipVars) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), FbipVars])).

%% Update the SSA mutable-variable threading state (key order, key-to-SSA map, and key counter).
xa_air_l_st_set_mut(St, MutKeys, MutVals, MutId) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), al_at(C, 18), al_at(C, 19), al_at(C, 20), MutKeys, MutVals, MutId, al_at(C, 24), al_at(C, 25)])).

%% Update module-wide function signatures, lambda counter, and lifted lambda list.
xa_air_l_st_set_lam(St, FnSigs, LamId, LiftedFns) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), FnSigs, al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), LamId, LiftedFns, al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Construct a fresh per-function lowering state for a lifted `lambda` while sharing module data and
%% lambda counters.
xa_air_l_st_mk_lam(St, LamName, Arity, Retcnt, FnSigs0, SelfTgt, Pguards, NlamId, Sq, Root0, Used0) ->
    C = al_at(St, 4),
    al_vec([0, nil, nil, nil, al_vec([LamName, Arity, Retcnt, FnSigs0, al_at(C, 4), al_at(C, 5), al_at(C, 6), 0, Used0, nil, 0, nil, 0, al_at(C, 13), nil, [SelfTgt | Pguards], al_at(C, 16), nil, NlamId, al_at(C, 19), Sq, nil, #{}, 0, Root0, nil])]).

%% Restore the enclosing function's lowering state after compiling a lambda, merging back data,
%% signatures, and lifted lambdas.
xa_air_l_st_restore_lam(St, StEnd, FnSigs1, Nlifted) ->
    C = al_at(St, 4),
    xa_air_l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), FnSigs1, xa_air_l_st_datatbl(StEnd), xa_air_l_st_datarev(StEnd), xa_air_l_st_dataid(StEnd), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10), al_at(C, 11), al_at(C, 12), al_at(C, 13), al_at(C, 14), al_at(C, 15), al_at(C, 16), al_at(C, 17), xa_air_l_st_lamid(StEnd), Nlifted, al_at(C, 20), al_at(C, 21), al_at(C, 22), al_at(C, 23), al_at(C, 24), al_at(C, 25)])).

%% Scan forward from the value counter until finding a prefixed SSA name absent from the reserved set.
xa_air_l_fresh_val_loop(Pfx, Vid, Used) ->
    Cand = (Pfx ++ number_to_string(Vid)),
    case al_null(maps:is_key(Cand, Used)) of
        true -> [Cand | al_wrap((Vid + 1))];
        false -> xa_air_l_fresh_val_loop(Pfx, al_wrap((Vid + 1)), Used)
    end.

%% Allocate a single fresh SSA variable name and advance the lowering state's value counter.
xa_air_l_fresh_val(Pfx, St) ->
    R = xa_air_l_fresh_val_loop(Pfx, xa_air_l_st_vid(St), xa_air_l_st_used(St)),
    [al_car(R) | xa_air_l_st_set_vid_only(St, al_cdr(R))].

%% Allocate a sequence of fresh SSA variable names for multi-value destinations or block parameters.
xa_air_l_fresh_vals_loop(Pfx, N, St, Acc) ->
    case (N =< 0) of
        true -> [lists:reverse(Acc) | St];
        false ->
            Vr = xa_air_l_fresh_val(Pfx, St),
            xa_air_l_fresh_vals_loop(Pfx, al_wrap((N - 1)), al_cdr(Vr), [al_car(Vr) | Acc])
    end.

%% Allocate a fresh basic-block label and advance the lowering state's block counter.
xa_air_l_fresh_blk(Pfx, St) ->
    Bid = xa_air_l_st_bid(St),
    Nm = (Pfx ++ number_to_string(Bid)),
    St1 = xa_air_l_st_set_bid(St, al_wrap((Bid + 1))),
    [Nm | St1].

%% Deduplicate a constant payload into module data, returning an existing label on hit or allocating a new entry.
xa_air_l_intern_data(Pfx, Kind, Key, Payload, St) ->
    Tbl = xa_air_l_st_datatbl(St),
    Lbl0 = maps:get(Key, Tbl, nil),
    case (not (Lbl0 =:= nil orelse Lbl0 =:= [])) of
        true -> [Lbl0 | St];
        false ->
            Did = xa_air_l_st_dataid(St),
            Lbl = (Pfx ++ number_to_string(Did)),
            Ntbl = al_put(Tbl, Key, Lbl),
            Ndata = [[Lbl, Kind, Payload] | xa_air_l_st_datarev(St)],
            St1 = xa_air_l_st_set_data(St, Ntbl, Ndata, al_wrap((Did + 1))),
            [Lbl | St1]
    end.

%% Allocate a fresh deterministic module data label without string-key deduplication (for huge literal tables).
xa_air_l_alloc_data(Pfx, Kind, Payload, St) ->
    Did = xa_air_l_st_dataid(St),
    Lbl = (Pfx ++ number_to_string(Did)),
    Ndata = [[Lbl, Kind, Payload] | xa_air_l_st_datarev(St)],
    St1 = xa_air_l_st_set_data(St, xa_air_l_st_datatbl(St), Ndata, al_wrap((Did + 1))),
    [Lbl | St1].

%% Push vector elements `i..n-1` onto the bounded-size traversal stack `stk` tail-recursively.
xa_air_l_small_vec_push(V, I, N, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xa_air_l_small_vec_push(V, al_wrap((I + 1)), N, [al_at(V, I) | Stk])
    end.

%% Tail-recursively check whether an S-expression datum (pairs and vectors) contains at most `rem` nodes.
xa_air_l_small_sexp_p(Cur, Stk, Rem) ->
    case (Rem =< 0) of
        true -> nil;
        false -> case (is_list(Cur) andalso Cur =/= []) of
            true -> xa_air_l_small_sexp_p(al_car(Cur), [al_cdr(Cur) | Stk], al_wrap((Rem - 1)));
            false -> case (is_tuple(Cur) andalso element(1, Cur) =:= al_vec) of
                true -> N = al_len(Cur),
                case (N >= Rem) of
                    true -> nil;
                    false -> case (N =:= 0) of
                        true -> case (Stk =:= nil orelse Stk =:= []) of
                            true -> true;
                            false -> xa_air_l_small_sexp_p(al_car(Stk), al_cdr(Stk), al_wrap((Rem - 1)))
                        end;
                        false -> xa_air_l_small_sexp_p(al_at(Cur, 0), xa_air_l_small_vec_push(Cur, 1, N, Stk), al_wrap((Rem - 1)))
                    end
                end;
                false -> case (Stk =:= nil orelse Stk =:= []) of
                    true -> true;
                    false -> xa_air_l_small_sexp_p(al_car(Stk), al_cdr(Stk), al_wrap((Rem - 1)))
                end
            end
        end
    end.

%% Encode a capability bitmask into AIR `cap` or `caps` instruction attributes (collapsing mask 6 to `fs`).
xa_air_l_caps_attrs(Mask) ->
    case (Mask =:= 0) of
        true -> nil;
        false -> case (Mask =:= 6) of
            true -> [["cap", "fs"]];
            false -> Names = xa_air_cap_names(Mask),
            case ((is_list(Names) andalso Names =/= []) andalso al_null(al_cdr(Names))) of
                true -> [["cap", al_car(Names)]];
                false -> [["caps", Mask]]
            end
        end
    end.

%% Open a new basic block with empty instructions, explicit parameters, and attributes.
xa_air_l_open_blk(Bname, Bparams, Battrs, St) ->
    xa_air_l_st_set_blk(St, Bname, Bparams, nil, Battrs).

%% Append a constructed AIR instruction to the currently open basic block.
xa_air_l_emit_inst(Ins, St) ->
    xa_air_l_st_push_inst(St, Ins).

%% Finalize the open basic block with a terminator, reversing its instructions into program order.
xa_air_l_close_blk(Term, St) ->
    Fblk = [xa_air_l_st_bname(St), xa_air_l_st_bparams(St), lists:reverse(xa_air_l_st_binsts(St)), Term, xa_air_l_st_battrs(St)],
    xa_air_l_st_add_fblk(St, Fblk).

%% Emit a single-result AIR instruction with a fresh SSA destination and no attributes.
xa_air_l_emit1(Pfx, Ty, Op, Args, St) ->
    Vr = xa_air_l_fresh_val_loop(Pfx, xa_air_l_st_vid(St), xa_air_l_st_used(St)),
    Vn = al_car(Vr),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, nil, nil),
    [Vn | xa_air_l_st_set_vid_inst(St, al_cdr(Vr), Ins)].

%% Emit a single-result AIR instruction with a fresh SSA destination and explicit attributes.
xa_air_l_emit1_attrs(Pfx, Ty, Op, Args, Attrs, St) ->
    Vr = xa_air_l_fresh_val_loop(Pfx, xa_air_l_st_vid(St), xa_air_l_st_used(St)),
    Vn = al_car(Vr),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, nil, Attrs),
    [Vn | xa_air_l_st_set_vid_inst(St, al_cdr(Vr), Ins)].

%% Like xa-air-l-emit1, attaching `facts` to the single destination (e.g. a callee's enforced return kind).
xa_air_l_emit1_facts(Pfx, Ty, Op, Args, Facts, St) ->
    Vr = xa_air_l_fresh_val_loop(Pfx, xa_air_l_st_vid(St), xa_air_l_st_used(St)),
    Vn = al_car(Vr),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, Facts, nil, nil),
    [Vn | xa_air_l_st_set_vid_inst(St, al_cdr(Vr), Ins)].

%% Convert SSA variable names into `(name "val")` instruction destination descriptors.
xa_air_l_mk_dst_specs(Vns, Acc) ->
    case (Vns =:= nil orelse Vns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_mk_dst_specs(al_cdr(Vns), [[al_car(Vns), "val"] | Acc])
    end.

%% Emit a multi-value AIR instruction producing multiple fresh `val` SSA destinations.
xa_air_l_emit_mv(Pfx, N, Op, Args, Attrs, St) ->
    Vr = xa_air_l_fresh_vals_loop(Pfx, N, St, nil),
    Vns = al_car(Vr),
    St1 = al_cdr(Vr),
    Dsts = xa_air_l_mk_dst_specs(Vns, nil),
    Ins = xa_air_mk_inst(Dsts, Op, Args, nil, nil, Attrs),
    [Vns | xa_air_l_emit_inst(Ins, St1)].

%% Emit a zero-result side-effecting AIR instruction (e.g. region enter/exit or store).
xa_air_l_emit_0(Op, Args, St) ->
    xa_air_l_emit_inst(xa_air_mk_inst(nil, Op, Args, nil, nil, nil), St).

%% Intern a string literal in module data and emit an `h.const` referencing its label.
xa_air_l_emit_str_const(S, St) ->
    Dr = xa_air_l_intern_data("str_", "string", ("S:" ++ S), S, St),
    xa_air_l_emit1("v", "val", "h.const", [['imm-data', al_car(Dr)]], al_cdr(Dr)).

%% Emit an `h.const` producing the immediate `nil` value.
xa_air_l_emit_nil(St) ->
    xa_air_l_emit1("v", "val", "h.const", [['imm-nil']], St).

%% Emit an `h.const` producing the immediate `t` value.
xa_air_l_emit_t(St) ->
    xa_air_l_emit1("v", "val", "h.const", [['imm-t']], St).

%% Emit an immediate `h.const` for 61-bit fixnums, or intern wider integers as `bigint` module data.
xa_air_l_emit_int(N, St) ->
    case al_truthy(xa_air_l_fixnum_fits(N)) of
        true -> xa_air_l_emit1("v", "val", "h.const", [['imm-i', N]], St);
        false ->
            Dr = xa_air_l_intern_data("bi_", "bigint", ("B:" ++ number_to_string(N)), N, St),
            xa_air_l_emit1("v", "val", "h.const", [['imm-data', al_car(Dr)]], al_cdr(Dr))
    end.

%% Intern an `f64` constant in module data and emit an `h.const` referencing its label.
xa_air_l_emit_f64(F, St) ->
    Dr = xa_air_l_intern_data("f64_", "f64", ("F:" ++ f64_to_str(F)), F, St),
    xa_air_l_emit1("v", "val", "h.const", [['imm-data', al_car(Dr)]], al_cdr(Dr)).

%% Intern a quoted cons-list constant in module data (deduplicating compact lists; avoiding megabyte key
%% formatting on giant literal tables) and emit an `h.const` referencing its label.
xa_air_l_emit_pair_data(P, St) ->
    Dr = case al_truthy(xa_air_l_small_sexp_p(P, nil, 128)) of
        true -> xa_air_l_intern_data("pair_", "pair", ("P:" ++ xa_std_format_sexp(P)), P, St);
        false -> xa_air_l_alloc_data("pair_", "pair", P, St)
    end,
    xa_air_l_emit1("v", "val", "h.const", [['imm-data', al_car(Dr)]], al_cdr(Dr)).

%% Intern a constant vector literal in module data (deduplicating compact vectors) and emit an `h.const`
%% referencing its label.
xa_air_l_emit_vec_data(V, St) ->
    Dr = case al_truthy(xa_air_l_small_sexp_p(V, nil, 128)) of
        true -> xa_air_l_intern_data("vec_", "vec", ("V:" ++ xa_std_format_sexp(V)), V, St);
        false -> xa_air_l_alloc_data("vec_", "vec", V, St)
    end,
    xa_air_l_emit1("v", "val", "h.const", [['imm-data', al_car(Dr)]], al_cdr(Dr)).

%% Emit an `h.const` producing an immediate symbol value.
xa_air_l_emit_sym(S, St) ->
    xa_air_l_emit1("v", "val", "h.const", [['imm-sym', S]], St).

%% Materialize a `b1` condition into a boxed Lisp boolean (`t` or `nil`) using a branch diamond and join block.
xa_air_l_b1_to_val(Cvar, St) ->
    Brt = xa_air_l_fresh_blk("bt_", St),
    Bt = al_car(Brt),
    Brf = xa_air_l_fresh_blk("bf_", al_cdr(Brt)),
    Bf = al_car(Brf),
    Brj = xa_air_l_fresh_blk("bj_", al_cdr(Brf)),
    Bj = al_car(Brj),
    Vr = xa_air_l_fresh_val("b_", al_cdr(Brj)),
    Rnm = al_car(Vr),
    St1 = al_cdr(Vr),
    Term = xa_air_mk_term("br", [[var, Cvar], ['blk-ref', Bt, nil], ['blk-ref', Bf, nil]], nil, nil),
    St2 = xa_air_l_close_blk(Term, St1),
    St3 = xa_air_l_open_blk(Bt, nil, nil, St2),
    Rt = xa_air_l_emit_t(St3),
    St4 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', Bj, [[var, al_car(Rt)]]]], nil, nil), al_cdr(Rt)),
    St5 = xa_air_l_open_blk(Bf, nil, nil, St4),
    Rf = xa_air_l_emit_nil(St5),
    _Th1 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', Bj, [[var, al_car(Rf)]]]], nil, nil), al_cdr(Rf)),
    _Th2 = xa_air_l_open_blk(Bj, [[Rnm, "val", nil]], nil, _Th1),
    [Rnm | _Th2].

%% Normalize a list of SSA values to a target arity by truncating or padding trailing slots with `nil`.
xa_air_l_pad_vals_loop(Vns, TargetN, St, Acc) ->
    case (TargetN =< 0) of
        true -> [lists:reverse(Acc) | St];
        false -> case (is_list(Vns) andalso Vns =/= []) of
            true -> xa_air_l_pad_vals_loop(al_cdr(Vns), al_wrap((TargetN - 1)), St, [al_car(Vns) | Acc]);
            false -> Nr = xa_air_l_emit_nil(St),
            xa_air_l_pad_vals_loop(nil, al_wrap((TargetN - 1)), al_cdr(Nr), [al_car(Nr) | Acc])
        end
    end.

%% Map a canonical lowercase type annotation name (e.g. `i64`, `str`, `fn`) to its AIR runtime guard kind.
xa_air_l_guard_kind_sym(S) ->
    Low = string:lowercase(S),
    case ((Low =:= "i64") orelse (Low =:= "int") orelse (Low =:= "fixnum") orelse (Low =:= "fix")) of
        true -> "fix";
        false -> case ((Low =:= "num") orelse (Low =:= "number")) of
            true -> "number";
            false -> case ((Low =:= "str") orelse (Low =:= "string")) of
                true -> "string";
                false -> case ((Low =:= "sym") orelse (Low =:= "symbol")) of
                    true -> "symbol";
                    false -> case ((Low =:= "vec") orelse (Low =:= "vector")) of
                        true -> "vec";
                        false -> case (Low =:= "map") of
                            true -> "map";
                            false -> case (Low =:= "pair") of
                                true -> "pair";
                                false -> case (Low =:= "list") of
                                    true -> "list";
                                    false -> case ((Low =:= "f64") orelse (Low =:= "float")) of
                                        true -> "f64";
                                        false -> case (Low =:= "pid") of
                                            true -> "pid";
                                            false -> case (Low =:= "slice") of
                                                true -> "slice";
                                                false -> case ((Low =:= "closure") orelse (Low =:= "fn") orelse (Low =:= "function")) of
                                                    true -> "closure";
                                                    false -> case ((Low =:= "f64-vec") orelse (Low =:= "i64-vec") orelse (Low =:= "f32-vec") orelse (Low =:= "i32-vec") orelse (Low =:= "u8-vec") orelse (Low =:= "bigint") orelse (Low =:= "future") orelse (Low =:= "cell") orelse (Low =:= "hnode") orelse (Low =:= "raw-f64-struct") orelse (Low =:= "raw-i64-struct")) of
                                                        true -> Low;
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
    end.

%% Extract an AIR guard kind from a parameter or return type annotation (stripping leading `!` and
%% handling compound heads).
xa_air_l_guard_kind(Typ) ->
    case is_atom(Typ) of
        true -> S = symbol_to_string(Typ),
        case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
            true -> xa_air_l_guard_kind_sym(al_sub(S, 1, al_len(S)));
            false -> xa_air_l_guard_kind_sym(S)
        end;
        false -> case is_list(Typ) of
            true -> xa_air_l_guard_kind_sym(Typ);
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso al_truthy(xa_air_proper_list_p(Typ)) andalso is_atom(al_car(Typ))) of
                true -> Hs = string:lowercase(symbol_to_string(al_car(Typ))),
                case (Hs =:= "pair") of
                    true -> "pair";
                    false -> case (Hs =:= "list") of
                        true -> "list";
                        false -> case ((Hs =:= "vec") orelse (Hs =:= "vector") orelse (Hs =:= "!vec")) of
                            true -> "vec";
                            false -> case ((Hs =:= "map") orelse (Hs =:= "!map")) of
                                true -> "map";
                                false -> nil
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Check whether a parameter name can serve directly as an AIR SSA identifier without alpha-renaming.
xa_air_l_valid_ssa_nm_p(Nm) ->
    (is_list(Nm) andalso (al_len(Nm) > 0) andalso (not (Nm =:= "t")) andalso (not (Nm =:= "nil")) andalso (not al_null(xa_air_val_ident_str(al_sym(Nm))))).

%% Synthesize a collision-free `p_<raw>_<idx>` SSA identifier for a parameter whose source name is not
%% valid in AIR.
xa_air_l_fresh_param_name(RawNm, Idx, Seen) ->
    Cand = xa_cat4("p_", RawNm, "_", number_to_string(Idx)),
    case (al_truthy(xa_air_l_valid_ssa_nm_p(Cand)) andalso al_null(xa_sb_has_p(Cand, Seen))) of
        true -> [Cand | al_wrap((Idx + 1))];
        false -> xa_air_l_fresh_param_name(RawNm, al_wrap((Idx + 1)), Seen)
    end.

%% Extract an Alien source variable name from a symbol (allowing the empty symbol `||`).
xa_air_l_var_sym_str(X) ->
    case is_atom(X) of
        true -> symbol_to_string(X);
        false -> nil
    end.

%% Parse a single untyped `x` or typed `(x Type)` parameter form into `(name . guard-kind)`.
xa_air_l_parse_param(P) ->
    case is_atom(P) of
        true -> Nm = xa_air_l_var_sym_str(P),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xa_air_err("air-lower: invalid parameter name");
            false -> xa_air_ok([Nm])
        end;
        false -> case ((is_list(P) andalso P =/= []) andalso al_truthy(xa_air_proper_list_p(P)) andalso (xa_list_len(P) >= 2)) of
            true -> Nm_1 = xa_air_l_var_sym_str(al_car(P)),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xa_air_err("air-lower: invalid typed parameter name");
                false -> xa_air_ok([Nm_1 | xa_air_l_guard_kind(al_nth(1, P))])
            end;
            false -> xa_air_err("air-lower: malformed parameter")
        end
    end.

%% Validate parameter forms in order, rejecting malformed entries and duplicate names.
xa_air_l_parse_params_collect(Ps, Seen, RawsRev) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_air_ok([lists:reverse(RawsRev) | Seen]);
        false ->
            Pr = xa_air_l_parse_param(al_car(Ps)),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> Pr;
                false ->
                    Nm = al_car(al_cdr(Pr)),
                    Gk = al_cdr(al_cdr(Pr)),
                    case al_truthy(xa_sb_has_p(Nm, Seen)) of
                        true -> xa_air_err(("air-lower: duplicate parameter " ++ Nm));
                        false -> xa_air_l_parse_params_collect(al_cdr(Ps), xa_sb_put(Nm, true, Seen), [[Nm | Gk] | RawsRev])
                    end
            end
    end.

%% Assign valid AIR SSA identifiers to parsed parameters while preserving their guard kinds and raw source names.
xa_air_l_finalize_params_loop(Raws, Seen, Idx, Pacc, Gacc, Rnacc) ->
    case (Raws =:= nil orelse Raws =:= []) of
        true -> [lists:reverse(Pacc), lists:reverse(Gacc), lists:reverse(Rnacc)];
        false ->
            It = al_car(Raws),
            RawNm = al_car(It),
            Gk = al_cdr(It),
            case al_truthy(xa_air_l_valid_ssa_nm_p(RawNm)) of
                true -> xa_air_l_finalize_params_loop(al_cdr(Raws), Seen, Idx, [[RawNm, "val", nil] | Pacc], [Gk | Gacc], [RawNm | Rnacc]);
                false ->
                    Fr = xa_air_l_fresh_param_name(RawNm, Idx, Seen),
                    SsaNm = al_car(Fr),
                    xa_air_l_finalize_params_loop(al_cdr(Raws), xa_sb_put(SsaNm, true, Seen), al_cdr(Fr), [[SsaNm, "val", nil] | Pacc], [Gk | Gacc], [RawNm | Rnacc])
            end
    end.

%% Parse a parameter list into `(ssa-params guard-kinds raw-names)` ready for entry block construction.
xa_air_l_parse_params_full(Ps) ->
    Cr = xa_air_l_parse_params_collect(Ps, #{}, nil),
    case al_truthy(xa_air_err_p(Cr)) of
        true -> Cr;
        false ->
            Raws = al_car(al_cdr(Cr)),
            Seen = al_cdr(al_cdr(Cr)),
            xa_air_ok(xa_air_l_finalize_params_loop(Raws, Seen, 0, nil, nil, nil))
    end.

%% Parse a parameter list and return only the `(ssa-params . guard-kinds)` projection.
xa_air_l_parse_params_loop(Ps, Seen, Acc, Gacc) ->
    Fr = xa_air_l_parse_params_full(Ps),
    case al_truthy(xa_air_err_p(Fr)) of
        true -> Fr;
        false -> xa_air_ok([al_nth(0, al_cdr(Fr)) | al_nth(1, al_cdr(Fr))])
    end.

%% Parse a single `!cap` symbol into its capability bitmask, rejecting removed `!pure` and unknown caps.
xa_air_l_parse_one_cap(Sym) ->
    case (not al_truthy(xa_air_l_bang_sym_p(Sym))) of
        true -> xa_air_err(("air-lower: invalid capability annotation " ++ al_str(Sym)));
        false ->
            Raw = symbol_to_string(Sym),
            Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
            Bit = xa_air_cap_bit(Low),
            case (Low =:= "pure") of
                true -> xa_air_err("air-lower: !pure is removed; functions are pure by default");
                false -> case (Bit =:= 0) of
                    true -> xa_air_err(("air-lower: unknown capability " ++ Raw));
                    false -> xa_air_ok(Bit)
                end
            end
    end.

%% Combine a list of `!cap` capability symbols into a bitwise-OR capability mask.
xa_air_l_parse_cap_list(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            Cr = xa_air_l_parse_one_cap(al_car(Xs)),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false -> xa_air_l_parse_cap_list(al_cdr(Xs), (Mask bor al_cdr(Cr)))
            end
    end.

%% Parse either a single `!cap` annotation or a non-empty list of capability annotations into a bitmask.
xa_air_l_parse_caps(C0) ->
    case is_atom(C0) of
        true -> xa_air_l_parse_one_cap(C0);
        false -> case ((is_list(C0) andalso C0 =/= []) andalso al_truthy(xa_air_proper_list_p(C0))) of
            true -> case (C0 =:= nil orelse C0 =:= []) of
                true -> xa_air_err("air-lower: empty capability list");
                false -> xa_air_l_parse_cap_list(C0, 0)
            end;
            false -> xa_air_err("air-lower: malformed capability spec")
        end
    end.

%% Drop leading `requires`, `ensures`, and `decreases` contract clauses before lowering a function body.
xa_air_l_strip_contracts(Body) ->
    case ((is_list(Body) andalso Body =/= []) andalso al_pairp(al_cdr(Body))) of
        true ->
            Hn = xa_air_l_head_name(al_car(Body)),
            case ((Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases")) of
                true -> xa_air_l_strip_contracts(al_cdr(Body));
                false -> Body
            end;
        false -> Body
    end.

%% Determine the declared return-value count from a return type (`(values ...)` arity or 1).
xa_air_l_ret_count_from_type(Rawret) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso al_truthy(xa_air_proper_list_p(Rawret)) andalso al_truthy(xa_air_l_sym_eq(al_car(Rawret), "values"))) of
        true -> xa_list_len(al_cdr(Rawret));
        false -> 1
    end.

%% Map a list of `(values ...)` return types to guard kinds, returning nil when none require runtime checks.
xa_air_l_ret_guards_list(Ts, HasAny, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true ->
            case al_truthy(HasAny) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            Gk = xa_air_l_guard_kind(al_car(Ts)),
            xa_air_l_ret_guards_list(al_cdr(Ts), case HasAny of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Gk =:= nil orelse Gk =:= [])) end, [Gk | Acc])
    end.

%% Extract per-slot return guard kinds from a scalar or `(values ...)` return type annotation.
xa_air_l_ret_guards_from_type(Rawret) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso al_truthy(xa_air_proper_list_p(Rawret)) andalso al_truthy(xa_air_l_sym_eq(al_car(Rawret), "values"))) of
        true -> xa_air_l_ret_guards_list(al_cdr(Rawret), nil, nil);
        false ->
            Gk = xa_air_l_guard_kind(Rawret),
            case (Gk =:= nil orelse Gk =:= []) of
                true -> nil;
                false -> [Gk]
            end
    end.

%% Parse a `let`/`let*` binding (`(x e)`, `((x T) e)`, or `(x !T e)`) into `(name rhs-expr)`.
xa_air_l_let_bind_name(B) ->
    case (not ((is_list(B) andalso B =/= []) andalso al_truthy(xa_air_proper_list_p(B)))) of
        true -> nil;
        false -> case ((xa_list_len(B) =:= 2) andalso is_atom(al_car(B))) of
            true -> [symbol_to_string(al_car(B)), al_nth(1, B)];
            false -> case ((xa_list_len(B) =:= 2) andalso al_pairp(al_car(B)) andalso al_truthy(xa_air_proper_list_p(al_car(B))) andalso is_atom(al_car(al_car(B)))) of
                true -> [symbol_to_string(al_car(al_car(B))), al_nth(1, B)];
                false -> case ((xa_list_len(B) =:= 3) andalso is_atom(al_car(B)) andalso al_truthy(xa_air_l_bang_sym_p(al_nth(1, B)))) of
                    true -> [symbol_to_string(al_car(B)), al_nth(2, B)];
                    false -> nil
                end
            end
        end
    end.

%% Recognize special forms that are lowered structurally rather than called as ordinary functions or `->>` steps.
xa_air_l_special_form_p(Hn) ->
    ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "__xa_uniq") orelse (Hn =:= "__xa_while") orelse (Hn =:= "__xa_setq") orelse (Hn =:= "__xa_raw_f64_struct") orelse (Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_struct") orelse (Hn =:= "__xa_raw_i64_ref") orelse (Hn =:= "lambda") orelse (Hn =:= "->>") orelse (Hn =:= "progn") orelse (Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "if") orelse (Hn =:= "cond") orelse (Hn =:= "case") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "values") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind") orelse (Hn =:= "with-arena") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "export")).

%% Push every expression in a list onto the return-count analysis worklist with the same mode and environment.
xa_air_l_push_all_mode(Exprs, Mode, Env, InCatch, Stk) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> Stk;
        false -> xa_air_l_push_all_mode(al_cdr(Exprs), Mode, Env, InCatch, [[Mode, al_car(Exprs), Env, InCatch] | Stk])
    end.

%% Push a sequential body onto the return-count worklist, analyzing only the tail form in `mode` (and
%% non-tail forms when inside `catch-return`).
xa_air_l_push_seq_mode(Exprs, Mode, Env, InCatch, Stk) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Exprs)) of
            true -> [[Mode, al_car(Exprs), Env, InCatch] | Stk];
            false -> case al_truthy(InCatch) of
                true -> xa_air_l_push_seq_mode(al_cdr(Exprs), Mode, Env, InCatch, [['scan-ret', al_car(Exprs), Env, true] | Stk]);
                false -> xa_air_l_push_seq_mode(al_cdr(Exprs), Mode, Env, InCatch, Stk)
            end
        end
    end.

%% Add all names bound by a `let` binding list into a lexical shadowing set.
xa_air_l_bind_let_names(Bs, Env) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Env;
        false ->
            Bn = xa_air_l_let_bind_name(al_car(Bs)),
            case (Bn =:= nil orelse Bn =:= []) of
                true -> xa_air_l_bind_let_names(al_cdr(Bs), Env);
                false -> xa_air_l_bind_let_names(al_cdr(Bs), xa_sb_put(al_car(Bn), true, Env))
            end
    end.

%% Add a list of symbol names (e.g. `mv-let`/`bind` targets) into a lexical shadowing set.
xa_air_l_bind_sym_names(Vs, Env) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Env;
        false ->
            Nm = xa_air_l_var_sym_str(al_car(Vs)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_air_l_bind_sym_names(al_cdr(Vs), Env);
                false -> xa_air_l_bind_sym_names(al_cdr(Vs), xa_sb_put(Nm, true, Env))
            end
    end.

%% Walk `let`/`let*` bindings for return-count inference, scanning RHS forms inside `catch-return` and
%% updating sequential shadowing.
xa_air_l_push_let_binds(Bs, SeqP, ModeRhs, Env, InCatch, Stk) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [Env | Stk];
        false ->
            Bn = xa_air_l_let_bind_name(al_car(Bs)),
            S1 = case (al_truthy(InCatch) andalso (not (Bn =:= nil orelse Bn =:= []))) of
                true -> [['scan-ret', al_nth(1, Bn), Env, true] | Stk];
                false -> Stk
            end,
            Nenv = case (al_truthy(SeqP) andalso (not (Bn =:= nil orelse Bn =:= []))) of
                true -> xa_sb_put(al_car(Bn), true, Env);
                false -> Env
            end,
            xa_air_l_push_let_binds(al_cdr(Bs), SeqP, ModeRhs, Nenv, InCatch, S1)
    end.

%% Push `cond` test and body expressions onto the return-count inference worklist.
xa_air_l_push_cond_clauses(Cls, Mode, Env, InCatch, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_cond_clauses(al_cdr(Cls), Mode, Env, InCatch, Stk);
                false ->
                    Tst = al_car(Cl),
                    Cbdy = al_cdr(Cl),
                    case (Cbdy =:= nil orelse Cbdy =:= []) of
                        true -> xa_air_l_push_cond_clauses(al_cdr(Cls), Mode, Env, InCatch, [[Mode, Tst, Env, InCatch] | Stk]);
                        false ->
                            _Th1 = case al_truthy(InCatch) of
                                true -> [['scan-ret', Tst, Env, true] | Stk];
                                false -> Stk
                            end,
                            _Th2 = xa_air_l_push_seq_mode(Cbdy, Mode, Env, InCatch, _Th1),
                            xa_air_l_push_cond_clauses(al_cdr(Cls), Mode, Env, InCatch, _Th2)
                    end
            end
    end.

%% Push `case` clause bodies onto the return-count worklist and track whether any clause has an empty body.
xa_air_l_push_case_clauses(Cls, Mode, Env, InCatch, Stk, HasEmpty) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [HasEmpty | Stk];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_case_clauses(al_cdr(Cls), Mode, Env, InCatch, Stk, HasEmpty);
                false ->
                    Cbdy = al_cdr(Cl),
                    case (Cbdy =:= nil orelse Cbdy =:= []) of
                        true -> xa_air_l_push_case_clauses(al_cdr(Cls), Mode, Env, InCatch, Stk, true);
                        false -> xa_air_l_push_case_clauses(al_cdr(Cls), Mode, Env, InCatch, xa_air_l_push_seq_mode(Cbdy, Mode, Env, InCatch, Stk), HasEmpty)
                    end
            end
    end.

%% Inside `catch-return`, queue non-final `->>` step arguments for `return-val` scanning.
xa_air_l_push_thread_nonlast(Steps, Env, Stk) ->
    case ((Steps =:= nil orelse Steps =:= []) orelse al_null(al_cdr(Steps))) of
        true -> Stk;
        false ->
            S = al_car(Steps),
            S1 = case ((is_list(S) andalso S =/= []) andalso al_truthy(xa_air_proper_list_p(S))) of
                true -> xa_air_l_push_all_mode(al_cdr(S), 'scan-ret', Env, true, Stk);
                false -> Stk
            end,
            xa_air_l_push_thread_nonlast(al_cdr(Steps), Env, S1)
    end.

%% A negative inferred count describes a function whose actual result arity
%% follows its tail callee. Its AIR signature reserves up to eight value lanes.
xa_air_l_retcnt_capacity(Rc) ->
    case (Rc < 0) of
        true -> 8;
        false -> Rc
    end.

%% Look up the inferred return-value count of a call target, returning -1 for dynamic/higher-order callees.
xa_air_l_infer_call_retcnt(Hn, Env, FnRetMap) ->
    AliasP = case (not (Hn =:= nil orelse Hn =:= [])) of true -> xa_bi_alias_p(Hn); false -> nil end,
    Name = case al_truthy(AliasP) of
        true -> xa_bi_name(Hn);
        false -> Hn
    end,
    LexicalP = case (not al_truthy(AliasP)) of true -> case (not (Name =:= nil orelse Name =:= [])) of true -> xa_sb_has_p(Name, Env); false -> nil end; false -> nil end,
    Rc = case (al_truthy(AliasP) orelse al_truthy(LexicalP) orelse (Name =:= nil orelse Name =:= [])) of
        true -> nil;
        false -> xa_sb_get_val(Name, FnRetMap)
    end,
    case (not (Rc =:= nil orelse Rc =:= [])) of
        true -> Rc;
        false -> case ((Name =:= nil orelse Name =:= []) orelse al_truthy(LexicalP) orelse (Name =:= "funcall") orelse (Name =:= "apply")) of
            true -> -1;
            false -> 1
        end
    end.

%% Infer the return-value count of a call with arguments, resolving unshadowed known-fn/builtin `funcall`/`apply` targets.
xa_air_l_infer_call_retcnt_args(Hn, Args, Env, FnRetMap) ->
    AliasP = case (not (Hn =:= nil orelse Hn =:= [])) of true -> xa_bi_alias_p(Hn); false -> nil end,
    Name = case al_truthy(AliasP) of
        true -> xa_bi_name(Hn);
        false -> Hn
    end,
    LexicalP = case (not al_truthy(AliasP)) of true -> case (not (Name =:= nil orelse Name =:= [])) of true -> xa_sb_has_p(Name, Env); false -> nil end; false -> nil end,
    Rc = case (al_truthy(AliasP) orelse al_truthy(LexicalP) orelse (Name =:= nil orelse Name =:= [])) of
        true -> nil;
        false -> xa_sb_get_val(Name, FnRetMap)
    end,
    case (not (Rc =:= nil orelse Rc =:= [])) of
        true -> Rc;
        false -> case ((not al_truthy(LexicalP)) andalso ((Name =:= "funcall") orelse (Name =:= "apply"))) of
            true -> case ((is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args))) andalso (not (al_car(Args) =:= true))) of
                true ->
                    Tnm = symbol_to_string(al_car(Args)),
                    TAlias = xa_bi_alias_p(Tnm),
                    TBase = case al_truthy(TAlias) of
                        true -> xa_bi_name(Tnm);
                        false -> Tnm
                    end,
                    case ((TBase =:= "funcall") orelse (TBase =:= "apply")) of
                        true -> -1;
                        false -> case ((not al_truthy(TAlias)) andalso al_truthy(xa_sb_has_p(TBase, Env))) of
                            true -> -1;
                            false -> case ((not al_truthy(TAlias)) andalso al_truthy(xa_sb_has_p(TBase, FnRetMap))) of
                                true -> xa_sb_get_val(TBase, FnRetMap);
                                false -> case al_truthy(xa_air_l_builtin_sym_p(TBase)) of
                                    true -> 1;
                                    false -> -1
                                end
                            end
                        end
                    end;
                false -> -1
            end;
            false -> case ((Name =:= nil orelse Name =:= []) orelse al_truthy(LexicalP)) of
                true -> -1;
                false -> 1
            end
        end
    end.

%% Worklist-driven analyzer inferring a function body's return arity (1, N, or -1 for callee-forwarded
%% dynamic arity).
xa_air_l_infer_retcnt_loop(Stk, FnRetMap, HasMv, MaxCnt) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            case al_truthy(HasMv) of
                true -> MaxCnt;
                false -> 1
            end;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Mode = al_nth(0, It),
            E = al_nth(1, It),
            Env = al_nth(2, It),
            InCatch = al_nth(3, It),
            case (not (is_list(E) andalso E =/= [])) of
                true -> Nc = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                    true -> 1;
                    false -> MaxCnt
                end,
                xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, Nc);
                false -> case (not al_truthy(xa_air_proper_list_p(E))) of
                    true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                    false -> case (not is_atom(al_car(E))) of
                        true -> case ((Mode =:= tail) orelse al_truthy(InCatch)) of
                            true -> -1;
                            false -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt)
                        end;
                        false -> Hn = symbol_to_string(al_car(E)),
                        Args = al_cdr(E),
                        case ((Hn =:= "quote") orelse (Hn =:= "lambda")) of
                            true -> Nc_1 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                true -> 1;
                                false -> MaxCnt
                            end,
                            xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, Nc_1);
                            false -> case ((Hn =:= "__xa_vec_lit") orelse (Hn =:= "__xa_while") orelse (Hn =:= "__xa_raw_f64_struct") orelse (Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_struct") orelse (Hn =:= "__xa_raw_i64_ref")) of
                                true -> S1 = case al_truthy(InCatch) of
                                    true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
                                    false -> Rem
                                end,
                                Nc_2 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                    true -> 1;
                                    false -> MaxCnt
                                end,
                                xa_air_l_infer_retcnt_loop(S1, FnRetMap, HasMv, Nc_2);
                                false -> case (Hn =:= "__xa_setq") of
                                    true -> S1_1 = case (al_truthy(InCatch) andalso al_pairp(al_cdr(Args))) of
                                        true -> [['scan-ret', al_nth(1, Args), Env, true] | Rem];
                                        false -> Rem
                                    end,
                                    Nc_3 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                        true -> 1;
                                        false -> MaxCnt
                                    end,
                                    xa_air_l_infer_retcnt_loop(S1_1, FnRetMap, HasMv, Nc_3);
                                    false -> case (Hn =:= "__xa_uniq") of
                                        true -> case al_pairp(al_cdr(Args)) of
                                            true -> xa_air_l_infer_retcnt_loop([[Mode, al_nth(1, Args), Env, InCatch] | Rem], FnRetMap, HasMv, MaxCnt);
                                            false -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt)
                                        end;
                                        false -> case (Hn =:= "values") of
                                            true -> S1_2 = case al_truthy(InCatch) of
                                                true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
                                                false -> Rem
                                            end,
                                            case (Mode =:= tail) of
                                                true ->
                                                    Nv = xa_list_len(Args),
                                                    xa_air_l_infer_retcnt_loop(S1_2, FnRetMap, true, case (Nv > MaxCnt) of
    true -> Nv;
    false -> MaxCnt
end);
                                                false -> xa_air_l_infer_retcnt_loop(S1_2, FnRetMap, HasMv, MaxCnt)
                                            end;
                                            false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                    true ->
                                                        Nc_4 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                                            true -> 1;
                                                            false -> MaxCnt
                                                        end,
                                                        xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, Nc_4);
                                                    false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(Args, Mode, Env, InCatch, Rem), FnRetMap, HasMv, MaxCnt)
                                                end;
                                                false -> case (Hn =:= "catch-return") of
                                                    true -> case (Mode =:= 'scan-ret') of
                                                        true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                        false -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, case (MaxCnt < 1) of
    true -> 1;
    false -> MaxCnt
end);
                                                            false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(Args, tail, Env, true, Rem), FnRetMap, HasMv, MaxCnt)
                                                        end
                                                    end;
                                                    false -> case (Hn =:= "return-val") of
                                                        true -> case al_truthy(InCatch) of
                                                            true ->
                                                                case (is_list(Args) andalso Args =/= []) of
                                                                    true -> xa_air_l_infer_retcnt_loop([[tail, al_car(Args), Env, true] | Rem], FnRetMap, HasMv, MaxCnt);
                                                                    false ->
                                                                        xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, case (MaxCnt < 1) of
    true -> 1;
    false -> MaxCnt
end)
                                                                end;
                                                            false -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt)
                                                        end;
                                                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                            true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                                false ->
                                                                    SeqP = (Hn =:= "let*"),
                                                                    Pr = xa_air_l_push_let_binds(al_car(Args), SeqP, 'scan-ret', Env, InCatch, Rem),
                                                                    Nenv = case al_truthy(SeqP) of
                                                                        true -> al_car(Pr);
                                                                        false -> xa_air_l_bind_let_names(al_car(Args), Env)
                                                                    end,
                                                                    S1_3 = al_cdr(Pr),
                                                                    Bdy = al_cdr(Args),
                                                                    case (Bdy =:= nil orelse Bdy =:= []) of
                                                                        true ->
                                                                            Nc_5 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                true -> 1;
                                                                                false -> MaxCnt
                                                                            end,
                                                                            xa_air_l_infer_retcnt_loop(S1_3, FnRetMap, HasMv, Nc_5);
                                                                        false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(Bdy, Mode, Nenv, InCatch, S1_3), FnRetMap, HasMv, MaxCnt)
                                                                    end
                                                            end;
                                                            false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                true -> case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args)) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                    true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                                    false ->
                                                                        Vars = al_car(Args),
                                                                        Prod = al_nth(1, Args),
                                                                        Bdy_1 = al_cdr(al_cdr(Args)),
                                                                        Nenv_1 = xa_air_l_bind_sym_names(Vars, Env),
                                                                        S1_4 = case al_truthy(InCatch) of
                                                                            true -> [['scan-ret', Prod, Env, true] | Rem];
                                                                            false -> Rem
                                                                        end,
                                                                        case (Bdy_1 =:= nil orelse Bdy_1 =:= []) of
                                                                            true ->
                                                                                Nc_6 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                    true -> 1;
                                                                                    false -> MaxCnt
                                                                                end,
                                                                                xa_air_l_infer_retcnt_loop(S1_4, FnRetMap, HasMv, Nc_6);
                                                                            false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(Bdy_1, Mode, Nenv_1, InCatch, S1_4), FnRetMap, HasMv, MaxCnt)
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "if") of
                                                                    true -> case al_null(al_cdr(Args)) of
                                                                        true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                                        false ->
                                                                            S1_5 = case al_truthy(InCatch) of
                                                                                true -> [['scan-ret', al_nth(0, Args), Env, true] | Rem];
                                                                                false -> Rem
                                                                            end,
                                                                            S2 = [[Mode, al_nth(1, Args), Env, InCatch] | S1_5],
                                                                            HasEls = al_pairp(al_cdr(al_cdr(Args))),
                                                                            S3 = case al_truthy(HasEls) of
                                                                                true -> [[Mode, al_nth(2, Args), Env, InCatch] | S2];
                                                                                false -> S2
                                                                            end,
                                                                            Nc_7 = case ((not al_truthy(HasEls)) andalso (Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                true -> 1;
                                                                                false -> MaxCnt
                                                                            end,
                                                                            xa_air_l_infer_retcnt_loop(S3, FnRetMap, HasMv, Nc_7)
                                                                    end;
                                                                    false -> case (Hn =:= "cond") of
                                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                                            true ->
                                                                                Nc_8 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                    true -> 1;
                                                                                    false -> MaxCnt
                                                                                end,
                                                                                xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, Nc_8);
                                                                            false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_cond_clauses(Args, Mode, Env, InCatch, Rem), FnRetMap, HasMv, MaxCnt)
                                                                        end;
                                                                        false -> case (Hn =:= "case") of
                                                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                                                true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                                                false ->
                                                                                    S1_6 = case al_truthy(InCatch) of
                                                                                        true -> [['scan-ret', al_car(Args), Env, true] | Rem];
                                                                                        false -> Rem
                                                                                    end,
                                                                                    Cr = xa_air_l_push_case_clauses(al_cdr(Args), Mode, Env, InCatch, S1_6, nil),
                                                                                    Nc_9 = case ((al_null(al_cdr(Args)) orelse al_truthy(al_car(Cr))) andalso (Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                        true -> 1;
                                                                                        false -> MaxCnt
                                                                                    end,
                                                                                    xa_air_l_infer_retcnt_loop(al_cdr(Cr), FnRetMap, HasMv, Nc_9)
                                                                            end;
                                                                            false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                                                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                                                    true ->
                                                                                        Nc_10 = case ((Mode =:= tail) andalso (MaxCnt < 1)) of
                                                                                            true -> 1;
                                                                                            false -> MaxCnt
                                                                                        end,
                                                                                        xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, Nc_10);
                                                                                    false -> xa_air_l_infer_retcnt_loop(xa_air_l_push_seq_mode(Args, Mode, Env, InCatch, Rem), FnRetMap, HasMv, MaxCnt)
                                                                                end;
                                                                                false -> case ((Hn =:= "->>") andalso al_truthy(InCatch) andalso al_pairp(al_cdr(Args))) of
                                                                                    true -> -1;
                                                                                    false -> case (Hn =:= "->>") of
                                                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                                                            true -> xa_air_l_infer_retcnt_loop(Rem, FnRetMap, HasMv, MaxCnt);
                                                                                            false ->
                                                                                                Init = al_car(Args),
                                                                                                Steps = al_cdr(Args),
                                                                                                case (Steps =:= nil orelse Steps =:= []) of
                                                                                                    true -> xa_air_l_infer_retcnt_loop([[Mode, Init, Env, InCatch] | Rem], FnRetMap, HasMv, MaxCnt);
                                                                                                    false ->
                                                                                                        S1_7 = case al_truthy(InCatch) of
                                                                                                            true -> [['scan-ret', Init, Env, true] | Rem];
                                                                                                            false -> Rem
                                                                                                        end,
                                                                                                        S2_1 = case al_truthy(InCatch) of
                                                                                                            true -> xa_air_l_push_thread_nonlast(Steps, Env, S1_7);
                                                                                                            false -> S1_7
                                                                                                        end,
                                                                                                        Ls = al_car(lists:reverse(Steps)),
                                                                                                        S3_1 = case (al_truthy(InCatch) andalso (is_list(Ls) andalso Ls =/= []) andalso al_truthy(xa_air_proper_list_p(Ls))) of
                                                                                                            true -> xa_air_l_push_all_mode(al_cdr(Ls), 'scan-ret', Env, true, S2_1);
                                                                                                            false -> S2_1
                                                                                                        end,
                                                                                                        Lhn = case is_atom(Ls) of
                                                                                                            true -> symbol_to_string(Ls);
                                                                                                            false -> case ((is_list(Ls) andalso Ls =/= []) andalso al_truthy(xa_air_proper_list_p(Ls)) andalso is_atom(al_car(Ls))) of
                                                                                                                true -> symbol_to_string(al_car(Ls));
                                                                                                                false -> nil
                                                                                                            end
                                                                                                        end,
                                                                                                        case (not (Mode =:= tail)) of
                                                                                                            true -> xa_air_l_infer_retcnt_loop(S3_1, FnRetMap, HasMv, MaxCnt);
                                                                                                            false ->
                                                                                                                Rc = xa_air_l_infer_call_retcnt(Lhn, Env, FnRetMap),
                                                                                                                case (Rc < 0) of
                                                                                                                    true -> -1;
                                                                                                                    false -> case (Rc =:= 1) of
                                                                                                                        true -> xa_air_l_infer_retcnt_loop(S3_1, FnRetMap, HasMv, case (MaxCnt < 1) of
    true -> 1;
    false -> MaxCnt
end);
                                                                                                                        false -> xa_air_l_infer_retcnt_loop(S3_1, FnRetMap, true, case (Rc > MaxCnt) of
    true -> Rc;
    false -> MaxCnt
end)
                                                                                                                    end
                                                                                                                end
                                                                                                        end
                                                                                                end
                                                                                        end;
                                                                                        false -> S1_8 = case al_truthy(InCatch) of
                                                                                            true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
                                                                                            false -> Rem
                                                                                        end,
                                                                                        Rc_1 = xa_air_l_infer_call_retcnt_args(Hn, Args, Env, FnRetMap),
                                                                                        Bn = case al_truthy(xa_bi_alias_p(Hn)) of
                                                                                            true -> xa_bi_name(Hn);
                                                                                            false -> Hn
                                                                                        end,
                                                                                        case (al_truthy(InCatch) andalso ((Rc_1 < 0) orelse al_truthy(xa_sb_has_p(Hn, FnRetMap)) orelse (Bn =:= "funcall") orelse (Bn =:= "apply"))) of
                                                                                            true -> -1;
                                                                                            false -> case (not (Mode =:= tail)) of
                                                                                                true -> xa_air_l_infer_retcnt_loop(S1_8, FnRetMap, HasMv, MaxCnt);
                                                                                                false -> case (Rc_1 < 0) of
                                                                                                    true -> -1;
                                                                                                    false -> case (Rc_1 =:= 1) of
                                                                                                        true -> xa_air_l_infer_retcnt_loop(S1_8, FnRetMap, HasMv, case (MaxCnt < 1) of
    true -> 1;
    false -> MaxCnt
end);
                                                                                                        false -> xa_air_l_infer_retcnt_loop(S1_8, FnRetMap, true, case (Rc_1 > MaxCnt) of
    true -> Rc_1;
    false -> MaxCnt
end)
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Seed a lexical shadowing set with parameter names from either string names or `(name ...)` descriptors.
xa_air_l_seed_param_names_set(Params, M) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> M;
        false ->
            It = al_car(Params),
            xa_air_l_seed_param_names_set(al_cdr(Params), xa_sb_put(case is_list(It) of
    true -> It;
    false -> al_nth(0, It)
end, true, M))
    end.

%% Infer the return-value arity of a single expression in tail position.
xa_air_l_infer_expr_retcnt(Expr, Env, FnRetMap) ->
    xa_air_l_infer_retcnt_loop([[tail, Expr, Env, nil]], FnRetMap, nil, 0).

%% Infer the return-value arity of a function or lambda from its tail body expression and parameter shadowing set.
xa_air_l_infer_fn_retcnt(Body, Params, FnRetMap) ->
    LastB = al_car(lists:reverse(Body)),
    Env0 = xa_air_l_seed_param_names_set(Params, #{}),
    xa_air_l_infer_expr_retcnt(LastB, Env0, FnRetMap).

%% Initialize the function return-count map from parsed top-level definition records.
xa_air_l_fnsigs_to_retmap_defs(Defs, M) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> M;
        false ->
            D = al_car(Defs),
            xa_air_l_fnsigs_to_retmap_defs(al_cdr(Defs), xa_sb_put(al_nth(0, D), al_nth(2, D), M))
    end.

%% The prefilter must admit every call the fixed-point pass could widen.
xa_air_l_call_can_mv_p(Hn, Env, MvSet, FnRetMap) ->
    case (not (xa_air_l_infer_call_retcnt(Hn, Env, FnRetMap) =:= 1)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (not (Hn =:= nil orelse Hn =:= [])) of true -> case (not al_truthy(xa_bi_alias_p(Hn))) of true -> xa_sb_has_p(Hn, MvSet); false -> nil end; false -> nil end end.

%% Prefilter helper checking whether a call (including `funcall`/`apply` of a candidate callee) may yield multiple values.
xa_air_l_call_can_mv_p_args(Hn, Args, Env, MvSet, FnRetMap) ->
    case (not (xa_air_l_infer_call_retcnt_args(Hn, Args, Env, FnRetMap) =:= 1)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case case (not (Hn =:= nil orelse Hn =:= [])) of true -> case (not al_truthy(xa_bi_alias_p(Hn))) of true -> xa_sb_has_p(Hn, MvSet); false -> nil end; false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> begin
        Bn = case ((not (Hn =:= nil orelse Hn =:= [])) andalso al_truthy(xa_bi_alias_p(Hn))) of
            true -> xa_bi_name(Hn);
            false -> Hn
        end,
        case ((Bn =:= "funcall") orelse (Bn =:= "apply")) of true -> case (is_list(Args) andalso Args =/= []) of true -> case is_atom(al_car(Args)) of true -> begin
            Tnm = symbol_to_string(al_car(Args)),
            case (not al_truthy(xa_bi_alias_p(Tnm))) of true -> xa_sb_has_p(Tnm, MvSet); false -> nil end
        end; false -> nil end; false -> nil end; false -> nil end
    end end end.

%% Fast prefilter worklist checking whether an expression can return multiple values or forward a dynamic
%% multi-value tail call.
xa_air_l_expr_can_mv_loop(Stk, MvSet, FnRetMap) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Mode = al_nth(0, It),
            E = al_nth(1, It),
            Env = al_nth(2, It),
            InCatch = al_nth(3, It),
            case ((not (is_list(E) andalso E =/= [])) orelse (not al_truthy(xa_air_proper_list_p(E)))) of
                true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                false -> case (not is_atom(al_car(E))) of
                    true -> case (Mode =:= tail) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case InCatch of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap) end end;
                    false -> Hn = symbol_to_string(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "lambda")) of
                        true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                        false -> case ((Hn =:= "__xa_vec_lit") orelse (Hn =:= "__xa_while") orelse (Hn =:= "__xa_raw_f64_struct") orelse (Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_struct") orelse (Hn =:= "__xa_raw_i64_ref")) of
                            true -> xa_air_l_expr_can_mv_loop(case al_truthy(InCatch) of
    true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
    false -> Rem
end, MvSet, FnRetMap);
                            false -> case (Hn =:= "__xa_setq") of
                                true -> xa_air_l_expr_can_mv_loop(case (al_truthy(InCatch) andalso al_pairp(al_cdr(Args))) of
    true -> [['scan-ret', al_nth(1, Args), Env, true] | Rem];
    false -> Rem
end, MvSet, FnRetMap);
                                false -> case (Hn =:= "__xa_uniq") of
                                    true -> xa_air_l_expr_can_mv_loop(case al_pairp(al_cdr(Args)) of
    true -> [[Mode, al_nth(1, Args), Env, InCatch] | Rem];
    false -> Rem
end, MvSet, FnRetMap);
                                    false -> case (Hn =:= "values") of
                                        true -> case ((Mode =:= tail) andalso (not (xa_list_len(Args) =:= 1))) of
                                            true -> true;
                                            false ->
                                                xa_air_l_expr_can_mv_loop(case al_truthy(InCatch) of
    true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
    false -> Rem
end, MvSet, FnRetMap)
                                        end;
                                        false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena") orelse (Hn =:= "and") orelse (Hn =:= "or")) of
                                            true -> xa_air_l_expr_can_mv_loop(case (Args =:= nil orelse Args =:= []) of
    true -> Rem;
    false -> xa_air_l_push_seq_mode(Args, Mode, Env, InCatch, Rem)
end, MvSet, FnRetMap);
                                            false -> case (Hn =:= "catch-return") of
                                                true -> case ((Mode =:= 'scan-ret') orelse (Args =:= nil orelse Args =:= [])) of
                                                    true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                    false -> xa_air_l_expr_can_mv_loop(xa_air_l_push_seq_mode(Args, tail, Env, true, Rem), MvSet, FnRetMap)
                                                end;
                                                false -> case (Hn =:= "return-val") of
                                                    true -> xa_air_l_expr_can_mv_loop(case (al_truthy(InCatch) andalso (is_list(Args) andalso Args =/= [])) of
    true -> [[tail, al_car(Args), Env, true] | Rem];
    false -> Rem
end, MvSet, FnRetMap);
                                                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                        true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                            true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                            false ->
                                                                SeqP = (Hn =:= "let*"),
                                                                Pr = xa_air_l_push_let_binds(al_car(Args), SeqP, 'scan-ret', Env, InCatch, Rem),
                                                                Nenv = case al_truthy(SeqP) of
                                                                    true -> al_car(Pr);
                                                                    false -> xa_air_l_bind_let_names(al_car(Args), Env)
                                                                end,
                                                                S1 = al_cdr(Pr),
                                                                Bdy = al_cdr(Args),
                                                                xa_air_l_expr_can_mv_loop(case (Bdy =:= nil orelse Bdy =:= []) of
    true -> S1;
    false -> xa_air_l_push_seq_mode(Bdy, Mode, Nenv, InCatch, S1)
end, MvSet, FnRetMap)
                                                        end;
                                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                            true -> case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args)) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                                false ->
                                                                    Nenv_1 = xa_air_l_bind_sym_names(al_car(Args), Env),
                                                                    S1_1 = case al_truthy(InCatch) of
                                                                        true -> [['scan-ret', al_nth(1, Args), Env, true] | Rem];
                                                                        false -> Rem
                                                                    end,
                                                                    Bdy_1 = al_cdr(al_cdr(Args)),
                                                                    xa_air_l_expr_can_mv_loop(case (Bdy_1 =:= nil orelse Bdy_1 =:= []) of
    true -> S1_1;
    false -> xa_air_l_push_seq_mode(Bdy_1, Mode, Nenv_1, InCatch, S1_1)
end, MvSet, FnRetMap)
                                                            end;
                                                            false -> case (Hn =:= "if") of
                                                                true -> case al_null(al_cdr(Args)) of
                                                                    true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                                    false ->
                                                                        S1_2 = case al_truthy(InCatch) of
                                                                            true -> [['scan-ret', al_nth(0, Args), Env, true] | Rem];
                                                                            false -> Rem
                                                                        end,
                                                                        S2 = [[Mode, al_nth(1, Args), Env, InCatch] | S1_2],
                                                                        S3 = case al_pairp(al_cdr(al_cdr(Args))) of
                                                                            true -> [[Mode, al_nth(2, Args), Env, InCatch] | S2];
                                                                            false -> S2
                                                                        end,
                                                                        xa_air_l_expr_can_mv_loop(S3, MvSet, FnRetMap)
                                                                end;
                                                                false -> case (Hn =:= "cond") of
                                                                    true -> xa_air_l_expr_can_mv_loop(case (Args =:= nil orelse Args =:= []) of
    true -> Rem;
    false -> xa_air_l_push_cond_clauses(Args, Mode, Env, InCatch, Rem)
end, MvSet, FnRetMap);
                                                                    false -> case (Hn =:= "case") of
                                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                                            true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                                            false ->
                                                                                S1_3 = case al_truthy(InCatch) of
                                                                                    true -> [['scan-ret', al_car(Args), Env, true] | Rem];
                                                                                    false -> Rem
                                                                                end,
                                                                                Cr = xa_air_l_push_case_clauses(al_cdr(Args), Mode, Env, InCatch, S1_3, nil),
                                                                                xa_air_l_expr_can_mv_loop(al_cdr(Cr), MvSet, FnRetMap)
                                                                        end;
                                                                        false -> case (Hn =:= "->>") of
                                                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                                                true -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap);
                                                                                false -> case al_null(al_cdr(Args)) of
                                                                                    true -> xa_air_l_expr_can_mv_loop([[Mode, al_car(Args), Env, InCatch] | Rem], MvSet, FnRetMap);
                                                                                    false -> case al_truthy(InCatch) of
                                                                                        true -> true;
                                                                                        false -> case (Mode =:= tail) of
                                                                                            true -> Step = al_car(lists:reverse(al_cdr(Args))),
                                                                                            Head = case (is_list(Step) andalso Step =/= []) of
                                                                                                true -> al_car(Step);
                                                                                                false -> Step
                                                                                            end,
                                                                                            Lhn = case is_atom(Head) of
                                                                                                true -> symbol_to_string(Head);
                                                                                                false -> nil
                                                                                            end,
                                                                                            case xa_air_l_call_can_mv_p(Lhn, Env, MvSet, FnRetMap) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap) end;
                                                                                            false -> xa_air_l_expr_can_mv_loop(Rem, MvSet, FnRetMap)
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end;
                                                                            false -> Bn = case al_truthy(xa_bi_alias_p(Hn)) of
                                                                                true -> xa_bi_name(Hn);
                                                                                false -> Hn
                                                                            end,
                                                                            case case (al_truthy(InCatch) orelse (Mode =:= tail)) of true -> xa_air_l_call_can_mv_p_args(Hn, Args, Env, MvSet, FnRetMap); false -> nil end of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case case al_truthy(InCatch) of true -> case xa_sb_has_p(Hn, FnRetMap) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> ((Bn =:= "funcall") orelse (Bn =:= "apply")) end; false -> nil end of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> xa_air_l_expr_can_mv_loop(case al_truthy(InCatch) of
    true -> xa_air_l_push_all_mode(Args, 'scan-ret', Env, true, Rem);
    false -> Rem
end, MvSet, FnRetMap) end end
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

%% Collect top-level functions lacking explicit return annotations as candidates for multi-value arity widening.
xa_air_l_build_mv_cand_set(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            xa_air_l_build_mv_cand_set(al_cdr(Defs), case (al_truthy(al_nth(5, D)) orelse al_truthy(al_nth(8, D))) of
    true -> Acc;
    false -> xa_sb_put(al_nth(0, D), true, Acc)
end)
    end.

%% Filter unannotated definitions down to those whose bodies can potentially return multiple values.
xa_air_l_filter_mv_defs(Defs, MvSet, FnRetMap, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            IsMain = al_nth(5, D),
            HasRet = al_nth(8, D),
            case (al_truthy(IsMain) orelse al_truthy(HasRet)) of
                true -> xa_air_l_filter_mv_defs(al_cdr(Defs), MvSet, FnRetMap, Acc);
                false ->
                    LastB = al_car(lists:reverse(al_nth(4, D))),
                    Env0 = xa_air_l_seed_param_names_set(al_nth(9, D), #{}),
                    Keep = xa_air_l_expr_can_mv_loop([[tail, LastB, Env0, nil]], MvSet, FnRetMap),
                    xa_air_l_filter_mv_defs(al_cdr(Defs), MvSet, FnRetMap, case al_truthy(Keep) of
    true -> [D | Acc];
    false -> Acc
end)
            end
    end.

%% Run one fixpoint pass updating inferred return counts across candidate multi-value definitions.
xa_air_l_retcnt_fp_pass(Defs, FnRetMap, Changed) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> [FnRetMap | Changed];
        false ->
            D = al_car(Defs),
            Fname = al_nth(0, D),
            Params = al_nth(9, D),
            Body = al_nth(4, D),
            IsMain = al_nth(5, D),
            HasRet = al_nth(8, D),
            case (al_truthy(IsMain) orelse al_truthy(HasRet)) of
                true -> xa_air_l_retcnt_fp_pass(al_cdr(Defs), FnRetMap, Changed);
                false ->
                    OldRc = xa_sb_get_val(Fname, FnRetMap),
                    NewRc = xa_air_l_infer_fn_retcnt(Body, Params, FnRetMap),
                    case (OldRc =:= NewRc) of
                        true -> xa_air_l_retcnt_fp_pass(al_cdr(Defs), FnRetMap, Changed);
                        false -> xa_air_l_retcnt_fp_pass(al_cdr(Defs), xa_sb_put(Fname, NewRc, FnRetMap), true)
                    end
            end
    end.

%% Iterate return-count inference until fixpoint or the iteration bound is reached.
xa_air_l_retcnt_fp_loop(Defs, FnRetMap, Iters) ->
    case (Iters =< 0) of
        true -> FnRetMap;
        false ->
            Res = xa_air_l_retcnt_fp_pass(Defs, FnRetMap, nil),
            case al_null(al_cdr(Res)) of
                true -> al_car(Res);
                false -> xa_air_l_retcnt_fp_loop(Defs, al_car(Res), al_wrap((Iters - 1)))
            end
    end.

%% Write converged return counts back into parsed definition records and the module signature table; a sig's fifth
%% element marks callees that return exactly `rc` values on every path (see `xa-air-l-exact-mv-loop`).
xa_air_l_apply_retcnt_defs(Defs, FnRetMap, ExactM, FnSigs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> [FnSigs, lists:reverse(Acc)];
        false ->
            D = al_car(Defs),
            Fname = al_nth(0, D),
            Params = al_nth(1, D),
            Rc = xa_sb_get_val(Fname, FnRetMap),
            Caps = al_nth(3, D),
            Fbip = case (xa_list_len(D) > 10) of
                true -> al_nth(10, D);
                false -> nil
            end,
            Nd = [Fname, Params, Rc, Caps, al_nth(4, D), al_nth(5, D), al_nth(6, D), al_nth(7, D), al_nth(8, D), al_nth(9, D), Fbip],
            Nsigs = xa_sb_put(Fname, [xa_list_len(Params), Rc, Caps, al_nth(7, D), xa_sb_get_val(Fname, ExactM)], FnSigs),
            xa_air_l_apply_retcnt_defs(al_cdr(Defs), FnRetMap, ExactM, Nsigs, [Nd | Acc])
    end.

%% Parse a top-level `def`/`defun` form into a normalized definition record with params, return guards,
%% caps, and stripped body.
xa_air_l_parse_def(Form) ->
    case ((not al_truthy(xa_air_proper_list_p(Form))) orelse (xa_list_len(Form) < 4)) of
        true -> xa_air_err("air-lower: malformed def form");
        false ->
            Fname = xa_air_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            Rest = al_cdr(al_cdr(al_cdr(Form))),
            case (Fname =:= nil orelse Fname =:= []) of
                true -> xa_air_err("air-lower: def name must be non-empty symbol");
                false -> case (not al_truthy(xa_air_proper_list_p(Pforms))) of
                    true -> xa_air_err("air-lower: def params must be proper list");
                    false -> Pr = xa_air_l_parse_params_full(Pforms),
                    case al_truthy(xa_air_err_p(Pr)) of
                        true -> Pr;
                        false ->
                            Pinfo = al_cdr(Pr),
                            Params = al_nth(0, Pinfo),
                            Pguards = al_nth(1, Pinfo),
                            RawPnames = al_nth(2, Pinfo),
                            HasRet = case (is_list(Rest) andalso Rest =/= []) of true -> case al_truthy(xa_air_l_sym_eq(al_car(Rest), "->")) of true -> al_pairp(al_cdr(Rest)); false -> nil end; false -> nil end,
                            Rawret = case al_truthy(HasRet) of
                                true -> al_nth(1, Rest);
                                false -> nil
                            end,
                            AfterRet = case al_truthy(HasRet) of
                                true -> al_cdr(al_cdr(Rest));
                                false -> Rest
                            end,
                            HasCap = case (is_list(AfterRet) andalso AfterRet =/= []) of true -> case al_pairp(al_cdr(AfterRet)) of true -> case xa_air_l_bang_sym_p(al_car(AfterRet)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_pairp(al_car(AfterRet)) of true -> xa_air_l_bang_sym_p(al_car(al_car(AfterRet))); false -> nil end end; false -> nil end; false -> nil end,
                            Cr = case al_truthy(HasCap) of
                                true -> xa_air_l_parse_caps(al_car(AfterRet));
                                false -> xa_air_ok(0)
                            end,
                            Body0 = case al_truthy(HasCap) of
                                true -> al_cdr(AfterRet);
                                false -> AfterRet
                            end,
                            Body = xa_air_l_strip_contracts(Body0),
                            case al_truthy(xa_air_err_p(Cr)) of
                                true -> Cr;
                                false -> case (xa_list_len(Params) > 1030) of
                                    true -> xa_air_err(("air-lower: Too many call arguments (max 1030) in " ++ Fname));
                                    false -> case (Body =:= nil orelse Body =:= []) of
                                        true -> xa_air_err(("air-lower: empty body in " ++ Fname));
                                        false -> Retcnt = case al_truthy(HasRet) of
                                            true -> xa_air_l_ret_count_from_type(Rawret);
                                            false -> 1
                                        end,
                                        Rguards = case al_truthy(HasRet) of
                                            true -> xa_air_l_ret_guards_from_type(Rawret);
                                            false -> nil
                                        end,
                                        case (Retcnt > 8) of
                                            true -> xa_air_err("values: more than 8 return values not supported");
                                            false -> xa_air_ok([Fname, Params, Retcnt, al_cdr(Cr), Body, nil, Pguards, Rguards, HasRet, RawPnames])
                                        end
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Run the multi-value prefilter and fixpoint return-arity inference across all module definitions, then find the
%% exact multi-value functions.
xa_air_l_resolve_retcnts(Defs0, Sigs0) ->
    Rm0 = xa_air_l_fnsigs_to_retmap_defs(Defs0, #{}),
    MvSet = xa_air_l_build_mv_cand_set(Defs0, #{}),
    MvDefs = xa_air_l_filter_mv_defs(Defs0, MvSet, Rm0, nil),
    Rm1 = case (MvDefs =:= nil orelse MvDefs =:= []) of
        true -> Rm0;
        false -> xa_air_l_retcnt_fp_loop(MvDefs, Rm0, al_wrap((xa_list_len(MvDefs) + 2)))
    end,
    Ex0 = xa_air_l_exact_cands(MvDefs, Rm1, #{}),
    Ex1 = case (al_len(Ex0) =:= 0) of
        true -> Ex0;
        false -> xa_air_l_exact_fp_loop(MvDefs, Rm1, Sigs0, Ex0, al_wrap((xa_list_len(MvDefs) + 2)))
    end,
    xa_air_l_apply_retcnt_defs(Defs0, Rm1, Ex1, Sigs0, nil).

%% Tail-position worklist: t when every path returns exactly `n` values (non-call tails pad to `n`; tail calls must hit an
%% exact local function of count `n`); nil for other user/imported, closure, funcall/apply, `->>` or catch tails.
xa_air_l_exact_mv_loop(Stk, N, FnRetMap, Sigs, ExactM) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_nth(1, It),
            Env = al_nth(2, It),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xa_air_l_exact_mv_loop(Rem, N, FnRetMap, Sigs, ExactM);
                false -> case ((not al_truthy(xa_air_proper_list_p(E))) orelse (not is_atom(al_car(E)))) of
                    true -> nil;
                    false -> Hn = symbol_to_string(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "lambda") orelse (Hn =:= "values") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "__xa_while") orelse (Hn =:= "__xa_setq") orelse (Hn =:= "__xa_raw_f64_struct") orelse (Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_struct") orelse (Hn =:= "__xa_raw_i64_ref")) of
                        true -> xa_air_l_exact_mv_loop(Rem, N, FnRetMap, Sigs, ExactM);
                        false -> case (Hn =:= "__xa_uniq") of
                            true -> xa_air_l_exact_mv_loop(case al_pairp(al_cdr(Args)) of
    true -> [[tail, al_nth(1, Args), Env, nil] | Rem];
    false -> Rem
end, N, FnRetMap, Sigs, ExactM);
                            false -> case ((Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "->>")) of
                                true -> nil;
                                false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena") orelse (Hn =:= "and") orelse (Hn =:= "or")) of
                                    true -> xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(Args, tail, Env, nil, Rem), N, FnRetMap, Sigs, ExactM);
                                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                        true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                            true -> nil;
                                            false -> xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(al_cdr(Args), tail, xa_air_l_bind_let_names(al_car(Args), Env), nil, Rem), N, FnRetMap, Sigs, ExactM)
                                        end;
                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                            true -> case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args)) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                true -> nil;
                                                false -> xa_air_l_exact_mv_loop(xa_air_l_push_seq_mode(al_cdr(al_cdr(Args)), tail, xa_air_l_bind_sym_names(al_car(Args), Env), nil, Rem), N, FnRetMap, Sigs, ExactM)
                                            end;
                                            false -> case (Hn =:= "if") of
                                                true -> S1 = case al_pairp(al_cdr(Args)) of
                                                    true -> [[tail, al_nth(1, Args), Env, nil] | Rem];
                                                    false -> Rem
                                                end,
                                                S2 = case (al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                    true -> [[tail, al_nth(2, Args), Env, nil] | S1];
                                                    false -> S1
                                                end,
                                                xa_air_l_exact_mv_loop(S2, N, FnRetMap, Sigs, ExactM);
                                                false -> case (Hn =:= "cond") of
                                                    true -> xa_air_l_exact_mv_loop(xa_air_l_push_cond_clauses(Args, tail, Env, nil, Rem), N, FnRetMap, Sigs, ExactM);
                                                    false -> case (Hn =:= "case") of
                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> xa_air_l_exact_mv_loop(Rem, N, FnRetMap, Sigs, ExactM);
                                                            false -> xa_air_l_exact_mv_loop(al_cdr(xa_air_l_push_case_clauses(al_cdr(Args), tail, Env, nil, Rem, nil)), N, FnRetMap, Sigs, ExactM)
                                                        end;
                                                        false -> AliasP = xa_bi_alias_p(Hn),
                                                        Bn = case al_truthy(AliasP) of
                                                            true -> xa_bi_name(Hn);
                                                            false -> Hn
                                                        end,
                                                        case ((not al_truthy(AliasP)) andalso al_truthy(xa_sb_has_p(Hn, Env))) of
                                                            true -> nil;
                                                            false -> case ((not al_truthy(AliasP)) andalso (al_truthy(xa_sb_has_p(Hn, FnRetMap)) orelse al_truthy(xa_sb_has_p(Hn, Sigs)))) of
                                                                true -> case (al_truthy(xa_sb_get_val(Hn, ExactM)) andalso (xa_sb_get_val(Hn, FnRetMap) =:= N)) of
                                                                    true -> xa_air_l_exact_mv_loop(Rem, N, FnRetMap, Sigs, ExactM);
                                                                    false -> nil
                                                                end;
                                                                false -> case ((Bn =:= "funcall") orelse (Bn =:= "apply")) of
                                                                    true -> nil;
                                                                    false -> xa_air_l_exact_mv_loop(Rem, N, FnRetMap, Sigs, ExactM)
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

%% Optimistic exact-MV candidates: unannotated non-entry definitions whose inferred return count is >= 2.
xa_air_l_exact_cands(Defs, FnRetMap, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Rc = xa_sb_get_val(al_nth(0, D), FnRetMap),
            xa_air_l_exact_cands(al_cdr(Defs), FnRetMap, case (is_number(Rc) andalso (Rc >= 2) andalso (not al_truthy(al_nth(5, D))) andalso (not al_truthy(al_nth(8, D)))) of
    true -> xa_sb_put(al_nth(0, D), true, Acc);
    false -> Acc
end)
    end.

%% One pass dropping candidates that have an inexact tail position under the current exact set.
xa_air_l_exact_fp_pass(Defs, FnRetMap, Sigs, ExactM, Changed) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> [ExactM | Changed];
        false ->
            D = al_car(Defs),
            Fname = al_nth(0, D),
            case (not al_truthy(xa_sb_get_val(Fname, ExactM))) of
                true -> xa_air_l_exact_fp_pass(al_cdr(Defs), FnRetMap, Sigs, ExactM, Changed);
                false ->
                    N = xa_sb_get_val(Fname, FnRetMap),
                    Env0 = xa_air_l_seed_param_names_set(al_nth(9, D), #{}),
                    Ok = xa_air_l_exact_mv_loop([[tail, al_car(lists:reverse(al_nth(4, D))), Env0, nil]], N, FnRetMap, Sigs, ExactM),
                    case al_truthy(Ok) of
                        true -> xa_air_l_exact_fp_pass(al_cdr(Defs), FnRetMap, Sigs, ExactM, Changed);
                        false -> xa_air_l_exact_fp_pass(al_cdr(Defs), FnRetMap, Sigs, xa_sb_put(Fname, nil, ExactM), true)
                    end
            end
    end.

%% Iterate the exact-MV pass to its greatest fixpoint (a non-converged bound falls back to no exact functions).
xa_air_l_exact_fp_loop(Defs, FnRetMap, Sigs, ExactM, Iters) ->
    case (Iters =< 0) of
        true -> #{};
        false ->
            Res = xa_air_l_exact_fp_pass(Defs, FnRetMap, Sigs, ExactM, nil),
            case al_null(al_cdr(Res)) of
                true -> al_car(Res);
                false -> xa_air_l_exact_fp_loop(Defs, FnRetMap, Sigs, al_car(Res), al_wrap((Iters - 1)))
            end
    end.

%% Partition top-level forms into function definitions and top-level statements, synthesizing the entry
%% function and resolving return arities.
xa_air_l_scan_top_loop(Forms, FnSigs, DefsRev, TopsRev, TopFnName) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            Tfn = case (is_list(TopFnName) andalso (al_len(TopFnName) > 0)) of
                true -> TopFnName;
                false -> "xa_main"
            end,
            BaseRes = case (TopsRev =:= nil orelse TopsRev =:= []) of
                true -> xa_air_ok([FnSigs, lists:reverse(DefsRev)]);
                false -> case al_truthy(xa_sb_has_p(Tfn, FnSigs)) of
                    true -> xa_air_err(("air-lower: top-level expressions conflict with existing " ++ (Tfn ++ " definition")));
                    false -> MainDef = [Tfn, nil, 1, 0, lists:reverse(TopsRev), true, nil, nil, true, nil],
                    Nsigs = xa_sb_put(Tfn, [0, 1, 0], FnSigs),
                    xa_air_ok([Nsigs, lists:reverse([MainDef | DefsRev])])
                end
            end,
            case al_truthy(xa_air_err_p(BaseRes)) of
                true -> BaseRes;
                false -> xa_air_ok(xa_air_l_resolve_retcnts(al_nth(1, al_cdr(BaseRes)), al_nth(0, al_cdr(BaseRes))))
            end;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (is_list(F) andalso F =/= []) of
                true ->
                    Hn = xa_air_l_head_name(F),
                    case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                        true -> Dr = xa_air_l_parse_def(F),
                        case al_truthy(xa_air_err_p(Dr)) of
                            true -> Dr;
                            false ->
                                D = al_cdr(Dr),
                                Fnm = al_nth(0, D),
                                case al_truthy(xa_sb_has_p(Fnm, FnSigs)) of
                                    true -> xa_air_err(("air-lower: duplicate function " ++ Fnm));
                                    false ->
                                        Nsigs_1 = xa_sb_put(Fnm, [xa_list_len(al_nth(1, D)), al_nth(2, D), al_nth(3, D), al_nth(7, D)], FnSigs),
                                        xa_air_l_scan_top_loop(Rem, Nsigs_1, [D | DefsRev], TopsRev, TopFnName)
                                end
                        end;
                        false -> case ((Hn =:= "export") orelse (Hn =:= "module") orelse (Hn =:= "import") orelse (Hn =:= "declare")) of
                            true -> xa_air_l_scan_top_loop(Rem, FnSigs, DefsRev, TopsRev, TopFnName);
                            false -> xa_air_l_scan_top_loop(Rem, FnSigs, DefsRev, [F | TopsRev], TopFnName)
                        end
                    end;
                false -> xa_air_l_scan_top_loop(Rem, FnSigs, DefsRev, [F | TopsRev], TopFnName)
            end
    end.

%% Verify that every `->>` pipeline step is a callable symbol or proper list and not a special form.
xa_air_l_validate_thread_steps(Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> xa_air_ok(true);
        false ->
            S = al_car(Steps),
            case (is_atom(S) andalso (not (S =:= nil orelse S =:= [])) andalso (not (S =:= true))) of
                true -> case al_truthy(xa_air_l_special_form_p(symbol_to_string(S))) of
                    true -> xa_air_err(("air-lower: special form not allowed as ->> step: " ++ symbol_to_string(S)));
                    false -> xa_air_l_validate_thread_steps(al_cdr(Steps))
                end;
                false -> case ((is_list(S) andalso S =/= []) andalso al_truthy(xa_air_proper_list_p(S))) of
                    true -> case (is_atom(al_car(S)) andalso al_truthy(xa_air_l_special_form_p(symbol_to_string(al_car(S))))) of
                        true -> xa_air_err(("air-lower: special form not allowed as ->> step: " ++ symbol_to_string(al_car(S))));
                        false -> xa_air_l_validate_thread_steps(al_cdr(Steps))
                    end;
                    false -> xa_air_err("air-lower: invalid ->> step")
                end
            end
    end.

%% Iteratively fold nested `__xa_vec_lit` and quoted constants into a compile-time vector when all
%% elements are constant.
xa_air_l_const_vec_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Stk),
            Rem = al_cdr(Stk),
            Todo = al_car(Fr),
            Acc = al_cdr(Fr),
            case (Todo =:= nil orelse Todo =:= []) of
                true ->
                    V = xa_air_list_to_vec(lists:reverse(Acc)),
                    case (Rem =:= nil orelse Rem =:= []) of
                        true -> [true | V];
                        false ->
                            Pfr = al_car(Rem),
                            xa_air_l_const_vec_loop([[al_car(Pfr) | [V | al_cdr(Pfr)]] | al_cdr(Rem)])
                    end;
                false ->
                    E = al_car(Todo),
                    Rest = al_cdr(Todo),
                    case ((E =:= nil orelse E =:= []) orelse (E =:= true) orelse is_number(E) orelse is_float(E) orelse is_list(E) orelse (is_tuple(E) andalso element(1, E) =:= al_vec)) of
                        true -> xa_air_l_const_vec_loop([[Rest | [E | Acc]] | Rem]);
                        false -> case ((is_list(E) andalso E =/= []) andalso al_truthy(xa_air_proper_list_p(E)) andalso is_atom(al_car(E))) of
                            true -> Hn = symbol_to_string(al_car(E)),
                            Args = al_cdr(E),
                            case ((Hn =:= "quote") andalso (xa_list_len(Args) =:= 1)) of
                                true -> xa_air_l_const_vec_loop([[Rest | [al_car(Args) | Acc]] | Rem]);
                                false -> case (Hn =:= "__xa_vec_lit") of
                                    true -> xa_air_l_const_vec_loop([[Args] | [[Rest | Acc] | Rem]]);
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
            end
    end.

%% Attempt to evaluate a `__xa_vec_lit` element list as a compile-time constant vector, or return nil if dynamic.
xa_air_l_const_vec_elems(Xs) ->
    xa_air_l_const_vec_loop([[Xs]]).

%% Lower a `quote` datum into an `h.const` immediate or interned module data reference.
xa_air_l_quote_eval(Qval, St) ->
    case (Qval =:= nil orelse Qval =:= []) of
        true -> xa_air_l_emit_nil(St);
        false -> case (Qval =:= true) of
            true -> xa_air_l_emit_t(St);
            false -> case is_number(Qval) of
                true -> xa_air_l_emit_int(Qval, St);
                false -> case is_float(Qval) of
                    true -> xa_air_l_emit_f64(Qval, St);
                    false -> case is_list(Qval) of
                        true -> xa_air_l_emit_str_const(Qval, St);
                        false -> case is_atom(Qval) of
                            true -> xa_air_l_emit_sym(symbol_to_string(Qval), St);
                            false -> case (is_tuple(Qval) andalso element(1, Qval) =:= al_vec) of
                                true -> xa_air_l_emit_vec_data(Qval, St);
                                false -> case (is_list(Qval) andalso Qval =/= []) of
                                    true -> case (al_truthy(xa_air_proper_list_p(Qval)) andalso is_atom(al_car(Qval)) andalso al_truthy(xa_air_l_sym_eq(al_car(Qval), "__xa_vec_lit"))) of
                                        true -> xa_air_l_emit_vec_data(xa_air_list_to_vec(al_cdr(Qval)), St);
                                        false -> xa_air_l_emit_pair_data(Qval, St)
                                    end;
                                    false -> xa_air_l_emit_nil(St)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Map a single-argument type predicate builtin (e.g. `pairp`, `f64p`) to its AIR `h.is` kind name.
xa_air_l_pred_kind(Hn) ->
    case (Hn =:= "pairp") of
        true -> "pair";
        false -> case (Hn =:= "stringp") of
            true -> "string";
            false -> case (Hn =:= "symbolp") of
                true -> "symbol";
                false -> case (Hn =:= "vecp") of
                    true -> "vec";
                    false -> case (Hn =:= "f64p") of
                        true -> "f64";
                        false -> case (Hn =:= "mapp") of
                            true -> "map";
                            false -> case (Hn =:= "pidp") of
                                true -> "pid";
                                false -> case (Hn =:= "slicep") of
                                    true -> "slice";
                                    false -> case (Hn =:= "functionp") of
                                        true -> "closure";
                                        false -> case (Hn =:= "i64-vecp") of
                                            true -> "i64-vec";
                                            false -> case (Hn =:= "f64-vecp") of
                                                true -> "f64-vec";
                                                false -> case (Hn =:= "f32-vecp") of
                                                    true -> "f32-vec";
                                                    false -> case (Hn =:= "i32-vecp") of
                                                        true -> "i32-vec";
                                                        false -> case (Hn =:= "u8-vecp") of
                                                            true -> "u8-vec";
                                                            false -> case (Hn =:= "futurep") of
                                                                true -> "future";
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
    end.

%% Map a binary comparison builtin (generic, fixnum, `eq`, `equal`) to its AIR-H `b1`-producing opcode.
% -spec xa_air_l_cmp_op(string()) -> any().
xa_air_l_cmp_op(Hn) ->
    case (Hn =:= "<") of
        true -> "h.lt";
        false -> case (Hn =:= "<=") of
            true -> "h.le";
            false -> case (Hn =:= ">") of
                true -> "h.gt";
                false -> case ((Hn =:= ">=") orelse (Hn =:= "__xa_contract_nonnegative")) of
                    true -> "h.ge";
                    false -> case (Hn =:= "=") of
                        true -> "h.num.eq";
                        false -> case (Hn =:= "fx<") of
                            true -> "h.fx.lt";
                            false -> case (Hn =:= "fx<=") of
                                true -> "h.fx.le";
                                false -> case (Hn =:= "fx>") of
                                    true -> "h.fx.gt";
                                    false -> case (Hn =:= "fx>=") of
                                        true -> "h.fx.ge";
                                        false -> case (Hn =:= "fx=") of
                                            true -> "h.fx.eq";
                                            false -> case (Hn =:= "eq") of
                                                true -> "h.eq";
                                                false -> case (Hn =:= "equal") of
                                                    true -> "h.equal";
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

%% Map a unary structural builtin (`car`, `cdr`, `vec-len`, `string-length`) to its AIR-H opcode.
% -spec xa_air_l_unary_h_op(string()) -> any().
xa_air_l_unary_h_op(Hn) ->
    case (Hn =:= "car") of
        true -> "h.car";
        false -> case (Hn =:= "cdr") of
            true -> "h.cdr";
            false -> case (Hn =:= "vec-len") of
                true -> "h.vec.len";
                false -> case (Hn =:= "string-length") of
                    true -> "h.str.len";
                    false -> nil
                end
            end
        end
    end.

%% Expand 2-deep cons accessors (`cadr`, `cddr`, `caar`, `cdar`) into ordered pairs of `h.car`/`h.cdr` opcodes.
% -spec xa_air_l_compound_pair_ops(string()) -> any().
xa_air_l_compound_pair_ops(Hn) ->
    case (Hn =:= "cadr") of
        true -> ["h.cdr" | "h.car"];
        false -> case (Hn =:= "cddr") of
            true -> ["h.cdr" | "h.cdr"];
            false -> case (Hn =:= "caar") of
                true -> ["h.car" | "h.car"];
                false -> case (Hn =:= "cdar") of
                    true -> ["h.car" | "h.cdr"];
                    false -> nil
                end
            end
        end
    end.

%% Map a binary fixnum, pair, vector, string-byte, or map builtin to its AIR-H opcode.
% -spec xa_air_l_binary_h_op(string()) -> any().
xa_air_l_binary_h_op(Hn) ->
    case (Hn =:= "fx+") of
        true -> "h.fx.add";
        false -> case (Hn =:= "fx*") of
            true -> "h.fx.mul";
            false -> case (Hn =:= "fx/") of
                true -> "h.fx.div";
                false -> case (Hn =:= "fxmod") of
                    true -> "h.fx.mod";
                    false -> case (Hn =:= "fxand") of
                        true -> "h.fx.and";
                        false -> case (Hn =:= "fxor") of
                            true -> "h.fx.or";
                            false -> case (Hn =:= "fxxor") of
                                true -> "h.fx.xor";
                                false -> case (Hn =:= "fxshl") of
                                    true -> "h.fx.shl";
                                    false -> case (Hn =:= "fxshr") of
                                        true -> "h.fx.shr";
                                        false -> case (Hn =:= "cons") of
                                            true -> "h.cons";
                                            false -> case (Hn =:= "mod") of
                                                true -> "h.mod";
                                                false -> case (Hn =:= "vec-ref") of
                                                    true -> "h.vec.ref";
                                                    false -> case ((Hn =:= "char-code-at") orelse (Hn =:= "byte")) of
                                                        true -> "h.str.byte";
                                                        false -> case ((Hn =:= "get") orelse (Hn =:= "map-get")) of
                                                            true -> "h.map.get";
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
    end.

%% Map a ternary container update builtin (`vec-set`, `map-put`) to its AIR-H opcode.
xa_air_l_ternary_h_op(Hn) ->
    case (Hn =:= "vec-set") of
        true -> "h.vec.set";
        false -> case (Hn =:= "map-put") of
            true -> "h.map.put";
            false -> nil
        end
    end.

%% Returns (list min-args max-args rt-name cap-or-nil) or nil
xa_air_l_rt_builtin(Hn) ->
    case (Hn =:= "len") of
        true -> [1, 1, "rt_b_len", nil];
        false -> case (Hn =:= "length") of
            true -> [1, 1, "rt_b_length", nil];
            false -> case (Hn =:= "at") of
                true -> [2, 2, "rt_b_at", nil];
                false -> case (Hn =:= "nth") of
                    true -> [2, 2, "rt_b_nth", nil];
                    false -> case (Hn =:= "elt") of
                        true -> [2, 2, "rt_b_elt", nil];
                        false -> case (Hn =:= "reverse") of
                            true -> [1, 1, "rt_b_reverse", nil];
                            false -> case (Hn =:= "append") of
                                true -> [0, -1, "rt_b_append", nil];
                                false -> case (Hn =:= "assoc") of
                                    true -> [2, 2, "rt_b_assoc", nil];
                                    false -> case (Hn =:= "member") of
                                        true -> [2, 2, "rt_b_member", nil];
                                        false -> case (Hn =:= "make-map") of
                                            true -> [0, 0, "rt_b_make_map", nil];
                                            false -> case (Hn =:= "put") of
                                                true -> [3, 3, "rt_b_put", nil];
                                                false -> case (Hn =:= "map-has") of
                                                    true -> [2, 2, "rt_b_map_has", nil];
                                                    false -> case (Hn =:= "map-del") of
                                                        true -> [2, 2, "rt_b_map_del", nil];
                                                        false -> case (Hn =:= "del") of
                                                            true -> [2, 2, "rt_b_map_del", nil];
                                                            false -> case (Hn =:= "has") of
                                                                true -> [2, 2, "rt_b_map_has", nil];
                                                                false -> case (Hn =:= "map-len") of
                                                                    true -> [1, 1, "rt_b_map_len", nil];
                                                                    false -> case (Hn =:= "map-keys") of
                                                                        true -> [1, 1, "rt_b_map_keys", nil];
                                                                        false -> case (Hn =:= "map-from-pairs") of
                                                                            true -> [1, 1, "rt_b_map_from_pairs", nil];
                                                                            false -> case (Hn =:= "map-merge") of
                                                                                true -> [2, 2, "rt_b_map_merge", nil];
                                                                                false -> case (Hn =:= "str") of
                                                                                    true -> [1, 1, "rt_b_str", nil];
                                                                                    false -> case (Hn =:= "number-to-string") of
                                                                                        true -> [1, 1, "rt_b_number_to_string", nil];
                                                                                        false -> case (Hn =:= "string-downcase") of
                                                                                            true -> [1, 1, "rt_b_string_downcase", nil];
                                                                                            false -> case (Hn =:= "string-to-symbol") of
                                                                                                true -> [1, 1, "rt_b_string_to_symbol", nil];
                                                                                                false -> case (Hn =:= "sym") of
                                                                                                    true -> [1, 1, "rt_b_sym", nil];
                                                                                                    false -> case (Hn =:= "apply") of
                                                                                                        true -> [2, -1, "rt_b_apply", "dyn"];
                                                                                                        false -> case (Hn =:= "funcall") of
                                                                                                            true -> [1, -1, "rt_b_funcall", "dyn"];
                                                                                                            false -> case (Hn =:= "symbol-to-string") of
                                                                                                                true -> [1, 1, "rt_b_symbol_to_string", nil];
                                                                                                                false -> case (Hn =:= "string-to-number") of
                                                                                                                    true -> [1, 1, "rt_b_string_to_number", nil];
                                                                                                                    false -> case (Hn =:= "string-ref") of
                                                                                                                        true -> [2, 2, "rt_b_string_ref", nil];
                                                                                                                        false -> case (Hn =:= "string-find") of
                                                                                                                            true -> [3, 3, "rt_b_string_find", nil];
                                                                                                                            false -> case (Hn =:= "string-eq-at") of
                                                                                                                                true -> [3, 3, "rt_b_string_eq_at", nil];
                                                                                                                                false -> case (Hn =:= "string-join") of
                                                                                                                                    true -> [2, 2, "rt_b_string_join", nil];
                                                                                                                                    false -> case ((Hn =:= "sub") orelse (Hn =:= "substring")) of
                                                                                                                                        true -> [3, 3, "rt_b_substring", nil];
                                                                                                                                        false -> case (Hn =:= "char-code") of
                                                                                                                                            true -> [1, 1, "rt_b_char_code", nil];
                                                                                                                                            false -> case (Hn =:= "int") of
                                                                                                                                                true -> [1, 1, "rt_b_int", nil];
                                                                                                                                                false -> case (Hn =:= "f64") of
                                                                                                                                                    true -> [1, 1, "rt_b_f64", nil];
                                                                                                                                                    false -> case (Hn =:= "f64->int") of
                                                                                                                                                        true -> [1, 1, "rt_b_f64_to_int", nil];
                                                                                                                                                        false -> case (Hn =:= "f64->str") of
                                                                                                                                                            true -> [1, 1, "rt_b_f64_to_str", nil];
                                                                                                                                                            false -> case (Hn =:= "f64+") of
                                                                                                                                                                true -> [2, 2, "rt_b_f64_add", nil];
                                                                                                                                                                false -> case (Hn =:= "f64-") of
                                                                                                                                                                    true -> [2, 2, "rt_b_f64_sub", nil];
                                                                                                                                                                    false -> case (Hn =:= "f64*") of
                                                                                                                                                                        true -> [2, 2, "rt_b_f64_mul", nil];
                                                                                                                                                                        false -> case (Hn =:= "f64/") of
                                                                                                                                                                            true -> [2, 2, "rt_b_f64_div", nil];
                                                                                                                                                                            false -> case (Hn =:= "f64sqrt") of
                                                                                                                                                                                true -> [1, 1, "rt_b_f64_sqrt", nil];
                                                                                                                                                                                false -> case (Hn =:= "f64<") of
                                                                                                                                                                                    true -> [2, 2, "rt_b_f64_lt", nil];
                                                                                                                                                                                    false -> case (Hn =:= "f64>") of
                                                                                                                                                                                        true -> [2, 2, "rt_b_f64_gt", nil];
                                                                                                                                                                                        false -> case (Hn =:= "f64=") of
                                                                                                                                                                                            true -> [2, 2, "rt_b_f64_eq", nil];
                                                                                                                                                                                            false -> case (Hn =:= "format-sexp") of
                                                                                                                                                                                                true -> [1, 1, "rt_b_format_sexp", nil];
                                                                                                                                                                                                false -> case (Hn =:= "parse-lisp") of
                                                                                                                                                                                                    true -> [1, 1, "rt_b_parse_lisp", nil];
                                                                                                                                                                                                    false -> case (Hn =:= "sha256") of
                                                                                                                                                                                                        true -> [1, 1, "rt_b_sha256", nil];
                                                                                                                                                                                                        false -> case (Hn =:= "print") of
                                                                                                                                                                                                            true -> [0, -1, "rt_b_print", "io"];
                                                                                                                                                                                                            false -> case (Hn =:= "print-err") of
                                                                                                                                                                                                                true -> [0, -1, "rt_b_print_err", "io"];
                                                                                                                                                                                                                false -> case (Hn =:= "read-line") of
                                                                                                                                                                                                                    true -> [0, 0, "rt_b_read_line", "io"];
                                                                                                                                                                                                                    false -> case (Hn =:= "proc-spawn") of
                                                                                                                                                                                                                        true -> [1, 1, "rt_b_proc_spawn", "exec"];
                                                                                                                                                                                                                        false -> case (Hn =:= "proc-write") of
                                                                                                                                                                                                                            true -> [2, 2, "rt_b_proc_write", "exec"];
                                                                                                                                                                                                                            false -> case (Hn =:= "proc-read-line") of
                                                                                                                                                                                                                                true -> [1, 1, "rt_b_proc_read_line", "exec"];
                                                                                                                                                                                                                                false -> case (Hn =:= "proc-wait") of
                                                                                                                                                                                                                                    true -> [1, 1, "rt_b_proc_wait", "exec"];
                                                                                                                                                                                                                                    false -> case (Hn =:= "sys-argv") of
                                                                                                                                                                                                                                        true -> [0, 0, "rt_b_sys_argv", "io"];
                                                                                                                                                                                                                                        false -> case (Hn =:= "cli-args") of
                                                                                                                                                                                                                                            true -> [0, 0, "rt_b_cli_args", "io"];
                                                                                                                                                                                                                                            false -> case (Hn =:= "sys-time-ns") of
                                                                                                                                                                                                                                                true -> [0, 0, "rt_b_sys_time_ns", "io"];
                                                                                                                                                                                                                                                false -> case (Hn =:= "read-file") of
                                                                                                                                                                                                                                                    true -> [1, 1, "rt_b_read_file", "fs-ro"];
                                                                                                                                                                                                                                                    false -> case (Hn =:= "write-file") of
                                                                                                                                                                                                                                                        true -> [2, 2, "rt_b_write_file", "fs-rw"];
                                                                                                                                                                                                                                                        false -> case (Hn =:= "write-stdout") of
                                                                                                                                                                                                                                                            true -> [1, 1, "rt_b_write_stdout", "io"];
                                                                                                                                                                                                                                                            false -> case (Hn =:= "append-file") of
                                                                                                                                                                                                                                                                true -> [2, 2, "rt_b_append_file", "fs-rw"];
                                                                                                                                                                                                                                                                false -> case (Hn =:= "xa-try") of
                                                                                                                                                                                                                                                                    true -> [1, 1, "rt_b_xa_try", "try"];
                                                                                                                                                                                                                                                                    false -> case (Hn =:= "__xa_b_f64") of
                                                                                                                                                                                                                                                                        true -> [1, 1, "rt_b_f64", nil];
                                                                                                                                                                                                                                                                        false -> case (Hn =:= "numberp") of
                                                                                                                                                                                                                                                                            true -> [1, 1, "rt_b_numberp", nil];
                                                                                                                                                                                                                                                                            false -> case (Hn =:= "__xa_slice_chk") of
                                                                                                                                                                                                                                                                                true -> [3, 3, "rt_slice_chk", nil];
                                                                                                                                                                                                                                                                                false -> case (Hn =:= "__xa_str_range_to_str") of
                                                                                                                                                                                                                                                                                    true -> [3, 3, "rt_str_range_to_str", nil];
                                                                                                                                                                                                                                                                                    false -> case (Hn =:= "__xa_str_range_to_sym") of
                                                                                                                                                                                                                                                                                        true -> [3, 3, "rt_str_range_to_sym", nil];
                                                                                                                                                                                                                                                                                        false -> case (Hn =:= "__xa_map_get_str_range") of
                                                                                                                                                                                                                                                                                            true -> [4, 4, "rt_map_get_str_range", nil];
                                                                                                                                                                                                                                                                                            false -> case (Hn =:= "__xa_str_range_eq") of
                                                                                                                                                                                                                                                                                                true -> [4, 4, "rt_str_range_eq", nil];
                                                                                                                                                                                                                                                                                                false -> Bi = xa_builtin_info(Hn),
                                                                                                                                                                                                                                                                                                case (Bi =:= nil orelse Bi =:= []) of
                                                                                                                                                                                                                                                                                                    true -> nil;
                                                                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                                                                        Ar = al_nth(0, Bi),
                                                                                                                                                                                                                                                                                                        Rt = al_nth(1, Bi),
                                                                                                                                                                                                                                                                                                        Rng = xa_builtin_arity_range(Hn, Ar),
                                                                                                                                                                                                                                                                                                        Cap = xa_op_required_cap(Hn),
                                                                                                                                                                                                                                                                                                        [al_car(Rng), al_cdr(Rng), Rt, Cap]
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Left-fold a variadic arithmetic operator over evaluated SSA operands using binary AIR-H instructions.
xa_air_l_fold_binop_loop(Op, Acc, Vnames, St) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> [Acc | St];
        false ->
            R = xa_air_l_emit1("v", "val", Op, [[var, Acc], [var, al_car(Vnames)]], St),
            xa_air_l_fold_binop_loop(Op, al_car(R), al_cdr(Vnames), al_cdr(R))
    end.

%% Right-fold reversed evaluated element SSA values into a linked list via `h.cons` instructions.
xa_air_l_build_list_loop(RevVs, TailV, St) ->
    case (RevVs =:= nil orelse RevVs =:= []) of
        true -> [TailV | St];
        false ->
            R = xa_air_l_emit1("p", "val", "h.cons", [[var, al_car(RevVs)], [var, TailV]], St),
            xa_air_l_build_list_loop(al_cdr(RevVs), al_car(R), al_cdr(R))
    end.

%% Sequentially insert evaluated key/value SSA pairs into a map via `h.map.put` instructions.
xa_air_l_build_map_loop(Vs, CurM, St) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> [CurM | St];
        false ->
            K = al_car(Vs),
            V = al_nth(1, Vs),
            R = xa_air_l_emit1("m", "val", "h.map.put", [[var, CurM], [var, K], [var, V]], St),
            xa_air_l_build_map_loop(al_cdr(al_cdr(Vs)), al_car(R), al_cdr(R))
    end.

%% Validate parallel `let` bindings for syntactic well-formedness and duplicate variable names.
xa_air_l_check_let_binds(Bs, Seen) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> xa_air_ok(true);
        false ->
            Bn = xa_air_l_let_bind_name(al_car(Bs)),
            case (Bn =:= nil orelse Bn =:= []) of
                true -> xa_air_err("air-lower: malformed let binding");
                false ->
                    Nm = al_car(Bn),
                    case al_truthy(xa_sb_has_p(Nm, Seen)) of
                        true -> xa_air_err(("air-lower: duplicate let binding " ++ Nm));
                        false -> xa_air_l_check_let_binds(al_cdr(Bs), xa_sb_put(Nm, true, Seen))
                    end
            end
    end.

%% Validate `mv-let`/`bind` target variable symbols, rejecting non-symbols and duplicates.
xa_air_l_check_mv_vars(Vars, Seen) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> xa_air_ok(true);
        false ->
            V = al_car(Vars),
            case (not is_atom(V)) of
                true -> xa_air_err("air-lower: mv-let/bind target must be symbol");
                false ->
                    Nm = xa_air_l_var_sym_str(V),
                    case (Nm =:= nil orelse Nm =:= []) of
                        true -> xa_air_err("air-lower: invalid mv-let/bind variable");
                        false -> case al_truthy(xa_sb_has_p(Nm, Seen)) of
                            true -> xa_air_err(("air-lower: duplicate mv-let/bind variable " ++ Nm));
                            false -> xa_air_l_check_mv_vars(al_cdr(Vars), xa_sb_put(Nm, true, Seen))
                        end
                    end
            end
    end.

%% Resolve an environment entry to its current SSA variable name, dereferencing `(mut key)` slots via state.
xa_air_l_lookup_var(Vh, St) ->
    case ((is_list(Vh) andalso Vh =/= []) andalso (al_car(Vh) =:= mut)) of
        true -> xa_sb_get_val(al_nth(1, Vh), xa_air_l_st_mutvals(St));
        false -> Vh
    end.

%% Bind a lexical variable in the environment, allocating a threaded `(mut key)` slot when the name is
%% mutated by `__xa_setq`.
xa_air_l_bind_lex(Nm, SsaVar, Env, St) ->
    Sq = xa_air_l_st_setqnames(St),
    case ((Sq =:= nil orelse Sq =:= []) orelse al_null(xa_sb_has_p(Nm, Sq))) of
        true -> [xa_sb_put(Nm, SsaVar, Env) | St];
        false ->
            Mid = xa_air_l_st_mutid(St),
            Mkey = (Nm ++ ("@" ++ number_to_string(Mid))),
            Nenv = xa_sb_put(Nm, [mut, Mkey], Env),
            St1 = xa_air_l_st_set_mut(St, xa_append_fast(xa_air_l_st_mutkeys(St), [Mkey]), xa_sb_put(Mkey, SsaVar, xa_air_l_st_mutvals(St)), al_wrap((Mid + 1))),
            [Nenv | St1]
    end.

%% Commit all evaluated parallel `let` bindings into the lexical environment and mutable-variable state.
xa_air_l_bind_parallel_env_st(Pairs, Env, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> [Env | St];
        false ->
            P = al_car(Pairs),
            Br = xa_air_l_bind_lex(al_car(P), al_cdr(P), Env, St),
            xa_air_l_bind_parallel_env_st(al_cdr(Pairs), al_car(Br), al_cdr(Br))
    end.

%% Bind `mv-let`/`bind` target variables to produced SSA values, threading mutable slots for `setq`-assigned names.
xa_air_l_bind_mv_env_st(Vars, Vnames, Env, St) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [Env | St];
        false ->
            Nm = xa_air_l_var_sym_str(al_car(Vars)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_air_l_bind_mv_env_st(al_cdr(Vars), al_cdr(Vnames), Env, St);
                false ->
                    Br = xa_air_l_bind_lex(Nm, al_car(Vnames), Env, St),
                    xa_air_l_bind_mv_env_st(al_cdr(Vars), al_cdr(Vnames), al_car(Br), al_cdr(Br))
            end
    end.

%% Bind a list of `(name . ssa-var)` pairs directly into an immutable lexical environment.
xa_air_l_bind_parallel_env(Pairs, Env) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Env;
        false ->
            P = al_car(Pairs),
            xa_air_l_bind_parallel_env(al_cdr(Pairs), xa_sb_put(al_car(P), al_cdr(P), Env))
    end.

%% Bind target variable symbols to SSA value names directly into an immutable lexical environment.
xa_air_l_bind_mv_env(Vars, Vnames, Env) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Env;
        false ->
            Nm = xa_air_l_var_sym_str(al_car(Vars)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_air_l_bind_mv_env(al_cdr(Vars), al_cdr(Vnames), Env);
                false -> xa_air_l_bind_mv_env(al_cdr(Vars), al_cdr(Vnames), xa_sb_put(Nm, al_car(Vnames), Env))
            end
    end.

%% Collect `(var <ssa>)` branch arguments for an ordered list of active mutable-variable keys.
xa_air_l_mut_blk_args_keys(Mkeys, Mvals, Acc) ->
    case (Mkeys =:= nil orelse Mkeys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Mv = xa_sb_get_val(al_car(Mkeys), Mvals),
            xa_air_l_mut_blk_args_keys(al_cdr(Mkeys), Mvals, [[var, case (Mv =:= nil orelse Mv =:= []) of
    true -> "";
    false -> Mv
end] | Acc])
    end.

%% Collect implicit branch arguments for all currently active mutable variables in state.
xa_air_l_mut_blk_args(St) ->
    Mkeys = xa_air_l_st_mutkeys(St),
    case (Mkeys =:= nil orelse Mkeys =:= []) of
        true -> nil;
        false -> xa_air_l_mut_blk_args_keys(Mkeys, xa_air_l_st_mutvals(St), nil)
    end.

%% Rebind active mutable-variable keys to the fresh SSA block parameters of a newly opened block.
xa_air_l_put_mut_params(Mkeys, Mpnames, Mvals) ->
    case ((Mkeys =:= nil orelse Mkeys =:= []) orelse (Mpnames =:= nil orelse Mpnames =:= [])) of
        true -> Mvals;
        false -> xa_air_l_put_mut_params(al_cdr(Mkeys), al_cdr(Mpnames), xa_sb_put(al_car(Mkeys), al_car(Mpnames), Mvals))
    end.

%% Open a basic block and append fresh SSA block parameters for all active mutable variables.
xa_air_l_open_blk_mut(Bname, Bparams, Battrs, St) ->
    Mkeys = xa_air_l_st_mutkeys(St),
    case (Mkeys =:= nil orelse Mkeys =:= []) of
        true -> xa_air_l_open_blk(Bname, Bparams, Battrs, St);
        false ->
            Vr = xa_air_l_fresh_vals_loop("mv_", xa_list_len(Mkeys), St, nil),
            Mpnames = al_car(Vr),
            St1 = al_cdr(Vr),
            Mparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Mpnames, nil), nil),
            Nmvals = xa_air_l_put_mut_params(Mkeys, Mpnames, xa_air_l_st_mutvals(St1)),
            St2 = xa_air_l_st_set_mut(St1, Mkeys, Nmvals, xa_air_l_st_mutid(St1)),
            xa_air_l_open_blk(Bname, xa_append_fast(Bparams, Mparams), Battrs, St2)
    end.

%% Build an unconditional `jump` terminator forwarding explicit arguments plus all active
%% mutable-variable SSA values.
xa_air_l_jump_term(Target, ArgVars, St) ->
    Vargs = xa_air_l_map_vars(ArgVars, nil),
    Margs = xa_air_l_mut_blk_args(St),
    xa_air_mk_term("jump", [['blk-ref', Target, case (Margs =:= nil orelse Margs =:= []) of
    true -> Vargs;
    false -> xa_append_fast(Vargs, Margs)
end]], nil, nil).

%% Build a conditional `br` terminator forwarding all active mutable-variable SSA values along both branches.
xa_air_l_br_term(Cvar, TBlk, FBlk, St) ->
    Margs = xa_air_l_mut_blk_args(St),
    xa_air_mk_term("br", [[var, Cvar], ['blk-ref', TBlk, Margs], ['blk-ref', FBlk, Margs]], nil, nil).

%% Emit an `h.refine` flow-sensitive type narrowing instruction at a branch target and rebind the refined variable.
xa_air_l_apply_refine(Bname, RefInfo, Env, St) ->
    case ((not (RefInfo =:= nil orelse RefInfo =:= [])) andalso (Bname =:= al_nth(0, RefInfo))) of
        true ->
            Sym = al_nth(1, RefInfo),
            OrigV = al_nth(2, RefInfo),
            Kind = al_nth(3, RefInfo),
            Rr = xa_air_l_emit1((Sym ++ "_r"), "val", "h.refine", [[var, OrigV], ['imm-fact', ["kind", Kind]]], St),
            [xa_sb_put(Sym, al_car(Rr), Env) | al_cdr(Rr)];
        false -> [Env | St]
    end.

%% Emit `h.check` runtime guards for each non-nil parameter guard slot on a self-tail-call edge so
%% recursive iterations enforce declared scalar parameter types identically to function entry.
xa_air_l_apply_pguards_loop(Vnames, Pguards, St, Acc) ->
    case ((Vnames =:= nil orelse Vnames =:= []) orelse (Pguards =:= nil orelse Pguards =:= [])) of
        true -> [xa_rev_prepend(Acc, Vnames) | St];
        false -> case al_null(al_car(Pguards)) of
            true -> xa_air_l_apply_pguards_loop(al_cdr(Vnames), al_cdr(Pguards), St, [al_car(Vnames) | Acc]);
            false -> R = xa_air_l_emit1("pg", "val", "h.check", [['imm-kind', al_car(Pguards)], [var, al_car(Vnames)]], St),
            xa_air_l_apply_pguards_loop(al_cdr(Vnames), al_cdr(Pguards), al_cdr(R), [al_car(R) | Acc])
        end
    end.

%% Build a plain conditional `br` terminator without mutable-variable block arguments for local guard checks.
xa_air_l_emit_br_plain(Cvar, TBlk, FBlk) ->
    xa_air_mk_term("br", [[var, Cvar], ['blk-ref', TBlk, nil], ['blk-ref', FBlk, nil]], nil, nil).

%% Emit one return-type guard (scalar `h.check`, boxed/raw struct kind+len+tag check, or ADT tag-range check) on `v`.
xa_air_l_emit_one_retguard(V, Gk, St) ->
    case is_list(Gk) of
        true -> xa_air_l_emit1("rg", "val", "h.check", [['imm-kind', Gk], [var, V]], St);
        false -> case ((is_list(Gk) andalso Gk =/= []) andalso (al_car(Gk) =:= adt)) of
            true -> Base = al_nth(1, Gk),
            Nvars = al_nth(2, Gk),
            Kr = xa_air_l_emit1("agk", "b1", "h.is", [['imm-kind', "vec"], [var, V]], St),
            Bl = xa_air_l_fresh_blk("agl_", al_cdr(Kr)),
            Bt = xa_air_l_fresh_blk("agt_", al_cdr(Bl)),
            Blo = xa_air_l_fresh_blk("aglo_", al_cdr(Bt)),
            Bhi = xa_air_l_fresh_blk("aghi_", al_cdr(Blo)),
            Bok = xa_air_l_fresh_blk("agok_", al_cdr(Bhi)),
            Btr = xa_air_l_fresh_blk("agtr_", al_cdr(Bok)),
            St1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Kr), al_car(Bl), al_car(Btr)), al_cdr(Btr)),
            St2 = xa_air_l_open_blk(al_car(Bl), nil, nil, St1),
            Vvr = xa_air_l_emit1("agv", "val", "h.refine", [[var, V], ['imm-fact', ["kind", "vec"]]], St2),
            Lnr = xa_air_l_emit1("agln", "val", "h.vec.len", [[var, al_car(Vvr)]], al_cdr(Vvr)),
            C1r = xa_air_l_emit_int(1, al_cdr(Lnr)),
            Lck = xa_air_l_emit1("aglk", "b1", "h.fx.ge", [[var, al_car(Lnr)], [var, al_car(C1r)]], al_cdr(C1r)),
            St3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Lck), al_car(Bt), al_car(Btr)), al_cdr(Lck)),
            St4 = xa_air_l_open_blk(al_car(Bt), nil, nil, St3),
            Z0r = xa_air_l_emit_int(0, St4),
            T0r = xa_air_l_emit1("agtg", "val", "h.vec.ref", [[var, al_car(Vvr)], [var, al_car(Z0r)]], al_cdr(Z0r)),
            Fkr = xa_air_l_emit1("agfk", "b1", "h.is", [['imm-kind', "fix"], [var, al_car(T0r)]], al_cdr(T0r)),
            St5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Fkr), al_car(Blo), al_car(Btr)), al_cdr(Fkr)),
            St6 = xa_air_l_open_blk(al_car(Blo), nil, nil, St5),
            Tfr = xa_air_l_emit1("agtf", "val", "h.refine", [[var, al_car(T0r)], ['imm-fact', "fix"]], St6),
            Cbr = xa_air_l_emit_int(Base, al_cdr(Tfr)),
            G1r = xa_air_l_emit1("agg1", "b1", "h.fx.ge", [[var, al_car(Tfr)], [var, al_car(Cbr)]], al_cdr(Cbr)),
            St7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(G1r), al_car(Bhi), al_car(Btr)), al_cdr(G1r)),
            St8 = xa_air_l_open_blk(al_car(Bhi), nil, nil, St7),
            Cer = xa_air_l_emit_int(al_wrap((Base + Nvars)), St8),
            G2r = xa_air_l_emit1("agg2", "b1", "h.fx.lt", [[var, al_car(Tfr)], [var, al_car(Cer)]], al_cdr(Cer)),
            _Th1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(G2r), al_car(Bok), al_car(Btr)), al_cdr(G2r)),
            _Th2 = xa_air_l_open_blk(al_car(Btr), nil, ["cold"], _Th1),
            _Th3 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "type"]], nil, nil), _Th2),
            _Th4 = xa_air_l_open_blk(al_car(Bok), nil, nil, _Th3),
            [al_car(Vvr) | _Th4];
            false -> case ((is_list(Gk) andalso Gk =/= []) andalso ((al_car(Gk) =:= struct) orelse (al_car(Gk) =:= 'raw-f64-struct') orelse (al_car(Gk) =:= 'raw-i64-struct'))) of
                true -> Kstr = case (al_car(Gk) =:= 'raw-f64-struct') of
                    true -> "raw-f64-struct";
                    false -> case (al_car(Gk) =:= 'raw-i64-struct') of
                        true -> "raw-i64-struct";
                        false -> "vec"
                    end
                end,
                Nf = al_nth(1, Gk),
                TsymStr = al_nth(2, Gk),
                Kr_1 = xa_air_l_emit1("sgk", "b1", "h.is", [['imm-kind', Kstr], [var, V]], St),
                Bl_1 = xa_air_l_fresh_blk("sgl_", al_cdr(Kr_1)),
                Bt_1 = xa_air_l_fresh_blk("sgt_", al_cdr(Bl_1)),
                Bok_1 = xa_air_l_fresh_blk("sgok_", al_cdr(Bt_1)),
                Btr_1 = xa_air_l_fresh_blk("sgtr_", al_cdr(Bok_1)),
                St1_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Kr_1), al_car(Bl_1), al_car(Btr_1)), al_cdr(Btr_1)),
                St2_1 = xa_air_l_open_blk(al_car(Bl_1), nil, nil, St1_1),
                Lnr_1 = xa_air_l_emit1("sgln", "val", "h.vec.len", [[var, V]], St2_1),
                Exr = xa_air_l_emit_int(al_wrap((Nf + 1)), al_cdr(Lnr_1)),
                Lck_1 = xa_air_l_emit1("sglk", "b1", "h.fx.eq", [[var, al_car(Lnr_1)], [var, al_car(Exr)]], al_cdr(Exr)),
                St3_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Lck_1), al_car(Bt_1), al_car(Btr_1)), al_cdr(Lck_1)),
                St4_1 = xa_air_l_open_blk(al_car(Bt_1), nil, nil, St3_1),
                Z0r_1 = xa_air_l_emit_int(0, St4_1),
                T0r_1 = xa_air_l_emit1("sgt0", "val", "h.vec.ref", [[var, V], [var, al_car(Z0r_1)]], al_cdr(Z0r_1)),
                Tgr = xa_air_l_quote_eval(al_sym(TsymStr), al_cdr(T0r_1)),
                Tck = xa_air_l_emit1("sgtk", "b1", "h.eq", [[var, al_car(T0r_1)], [var, al_car(Tgr)]], al_cdr(Tgr)),
                _Th1_1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Tck), al_car(Bok_1), al_car(Btr_1)), al_cdr(Tck)),
                _Th2_1 = xa_air_l_open_blk(al_car(Btr_1), nil, ["cold"], _Th1_1),
                _Th3_1 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "type"]], nil, nil), _Th2_1),
                _Th4_1 = xa_air_l_open_blk(al_car(Bok_1), nil, nil, _Th3_1),
                [V | _Th4_1];
                false -> case ((is_list(Gk) andalso Gk =/= []) andalso (al_car(Gk) =:= pvec)) of
                    true -> xa_air_l_emit_pvec_retguard(V, St);
                    false -> [V | St]
                end
            end
        end
    end.

%% Emit a full AIR-H return guard validating all `xa-pvec-ok-p` invariants (N-10) on value `v`:
%% 5-slot plain vec tagged `'__pvec`, fixnum `cnt >= 0`, fixnum `shift` in `{5,10,...,60}`,
%% 32-slot `tail` vec, and `nil` or 32-slot `root` vec.
xa_air_l_emit_pvec_retguard(V, St) ->
    Kr = xa_air_l_emit1("pvk", "b1", "h.is", [['imm-kind', "vec"], [var, V]], St),
    Bl = xa_air_l_fresh_blk("pvl_", al_cdr(Kr)),
    Bt = xa_air_l_fresh_blk("pvt_", al_cdr(Bl)),
    Bc = xa_air_l_fresh_blk("pvc_", al_cdr(Bt)),
    Bcg = xa_air_l_fresh_blk("pvcg_", al_cdr(Bc)),
    Bs = xa_air_l_fresh_blk("pvs_", al_cdr(Bcg)),
    Bsg = xa_air_l_fresh_blk("pvsg_", al_cdr(Bs)),
    Bsl = xa_air_l_fresh_blk("pvsl_", al_cdr(Bsg)),
    Bsm = xa_air_l_fresh_blk("pvsm_", al_cdr(Bsl)),
    Btl = xa_air_l_fresh_blk("pvtl_", al_cdr(Bsm)),
    Btll = xa_air_l_fresh_blk("pvtll_", al_cdr(Btl)),
    Br = xa_air_l_fresh_blk("pvr_", al_cdr(Btll)),
    Brv = xa_air_l_fresh_blk("pvrv_", al_cdr(Br)),
    Brvl = xa_air_l_fresh_blk("pvrvl_", al_cdr(Brv)),
    Bok = xa_air_l_fresh_blk("pvok_", al_cdr(Brvl)),
    Btr = xa_air_l_fresh_blk("pvtr_", al_cdr(Bok)),
    St1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Kr), al_car(Bl), al_car(Btr)), al_cdr(Btr)),
    St2 = xa_air_l_open_blk(al_car(Bl), nil, nil, St1),
    Lnr = xa_air_l_emit1("pvln", "val", "h.vec.len", [[var, V]], St2),
    C5 = xa_air_l_emit_int(5, al_cdr(Lnr)),
    Lck = xa_air_l_emit1("pvlk", "b1", "h.fx.eq", [[var, al_car(Lnr)], [var, al_car(C5)]], al_cdr(C5)),
    St3 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Lck), al_car(Bt), al_car(Btr)), al_cdr(Lck)),
    St4 = xa_air_l_open_blk(al_car(Bt), nil, nil, St3),
    C0 = xa_air_l_emit_int(0, St4),
    T0r = xa_air_l_emit1("pvt0", "val", "h.vec.ref", [[var, V], [var, al_car(C0)]], al_cdr(C0)),
    Tgr = xa_air_l_quote_eval('__pvec', al_cdr(T0r)),
    Tck = xa_air_l_emit1("pvtk", "b1", "h.eq", [[var, al_car(T0r)], [var, al_car(Tgr)]], al_cdr(Tgr)),
    St5 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Tck), al_car(Bc), al_car(Btr)), al_cdr(Tck)),
    St6 = xa_air_l_open_blk(al_car(Bc), nil, nil, St5),
    C1 = xa_air_l_emit_int(1, St6),
    Cntr = xa_air_l_emit1("pvcnt", "val", "h.vec.ref", [[var, V], [var, al_car(C1)]], al_cdr(C1)),
    Cfix = xa_air_l_emit1("pvcf", "b1", "h.is", [['imm-kind', "fix"], [var, al_car(Cntr)]], al_cdr(Cntr)),
    St7 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Cfix), al_car(Bcg), al_car(Btr)), al_cdr(Cfix)),
    St8 = xa_air_l_open_blk(al_car(Bcg), nil, nil, St7),
    Z0 = xa_air_l_emit_int(0, St8),
    Cge = xa_air_l_emit1("pvcg", "b1", "h.fx.ge", [[var, al_car(Cntr)], [var, al_car(Z0)]], al_cdr(Z0)),
    St9 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Cge), al_car(Bs), al_car(Btr)), al_cdr(Cge)),
    St10 = xa_air_l_open_blk(al_car(Bs), nil, nil, St9),
    C2 = xa_air_l_emit_int(2, St10),
    Shfr = xa_air_l_emit1("pvshf", "val", "h.vec.ref", [[var, V], [var, al_car(C2)]], al_cdr(C2)),
    Sfix = xa_air_l_emit1("pvsf", "b1", "h.is", [['imm-kind', "fix"], [var, al_car(Shfr)]], al_cdr(Shfr)),
    St11 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Sfix), al_car(Bsg), al_car(Btr)), al_cdr(Sfix)),
    St12 = xa_air_l_open_blk(al_car(Bsg), nil, nil, St11),
    K5 = xa_air_l_emit_int(5, St12),
    Sge5 = xa_air_l_emit1("pvsg5", "b1", "h.fx.ge", [[var, al_car(Shfr)], [var, al_car(K5)]], al_cdr(K5)),
    St13 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Sge5), al_car(Bsl), al_car(Btr)), al_cdr(Sge5)),
    St14 = xa_air_l_open_blk(al_car(Bsl), nil, nil, St13),
    K60 = xa_air_l_emit_int(60, St14),
    Sle60 = xa_air_l_emit1("pvsl60", "b1", "h.fx.le", [[var, al_car(Shfr)], [var, al_car(K60)]], al_cdr(K60)),
    St15 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Sle60), al_car(Bsm), al_car(Btr)), al_cdr(Sle60)),
    St16 = xa_air_l_open_blk(al_car(Bsm), nil, nil, St15),
    K60b = xa_air_l_emit_int(60, St16),
    Seq60 = xa_air_l_emit1("pvse60", "b1", "h.fx.eq", [[var, al_car(Shfr)], [var, al_car(K60b)]], al_cdr(K60b)),
    Bmask = xa_air_l_fresh_blk("pvmk_", al_cdr(Seq60)),
    St17 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Seq60), al_car(Btl), al_car(Bmask)), al_cdr(Bmask)),
    St18 = xa_air_l_open_blk(al_car(Bmask), nil, nil, St17),
    Km = xa_air_l_emit_int(37191016277640224, St18),
    K1 = xa_air_l_emit_int(1, al_cdr(Km)),
    Shr1 = xa_air_l_emit1("pvshr", "val", "h.fx.shr", [[var, al_car(Km)], [var, al_car(Shfr)]], al_cdr(K1)),
    And1 = xa_air_l_emit1("pvand", "val", "h.fx.and", [[var, al_car(Shr1)], [var, al_car(K1)]], al_cdr(Shr1)),
    Meq1 = xa_air_l_emit1("pvmeq", "b1", "h.fx.eq", [[var, al_car(And1)], [var, al_car(K1)]], al_cdr(And1)),
    St19 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Meq1), al_car(Btl), al_car(Btr)), al_cdr(Meq1)),
    St20 = xa_air_l_open_blk(al_car(Btl), nil, nil, St19),
    C4 = xa_air_l_emit_int(4, St20),
    Tlr = xa_air_l_emit1("pvtl", "val", "h.vec.ref", [[var, V], [var, al_car(C4)]], al_cdr(C4)),
    Tlvec = xa_air_l_emit1("pvtlv", "b1", "h.is", [['imm-kind', "vec"], [var, al_car(Tlr)]], al_cdr(Tlr)),
    St21 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Tlvec), al_car(Btll), al_car(Btr)), al_cdr(Tlvec)),
    St22 = xa_air_l_open_blk(al_car(Btll), nil, nil, St21),
    Tlln = xa_air_l_emit1("pvtll", "val", "h.vec.len", [[var, al_car(Tlr)]], St22),
    K32a = xa_air_l_emit_int(32, al_cdr(Tlln)),
    Tllck = xa_air_l_emit1("pvtlk", "b1", "h.fx.eq", [[var, al_car(Tlln)], [var, al_car(K32a)]], al_cdr(K32a)),
    St23 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Tllck), al_car(Br), al_car(Btr)), al_cdr(Tllck)),
    St24 = xa_air_l_open_blk(al_car(Br), nil, nil, St23),
    C3 = xa_air_l_emit_int(3, St24),
    Rtr = xa_air_l_emit1("pvrt", "val", "h.vec.ref", [[var, V], [var, al_car(C3)]], al_cdr(C3)),
    Rtnil = xa_air_l_emit1("pvrn", "b1", "h.is", [['imm-kind', "nil"], [var, al_car(Rtr)]], al_cdr(Rtr)),
    St25 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Rtnil), al_car(Bok), al_car(Brv)), al_cdr(Rtnil)),
    St26 = xa_air_l_open_blk(al_car(Brv), nil, nil, St25),
    Rtvec = xa_air_l_emit1("pvrv", "b1", "h.is", [['imm-kind', "vec"], [var, al_car(Rtr)]], St26),
    St27 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Rtvec), al_car(Brvl), al_car(Btr)), al_cdr(Rtvec)),
    St28 = xa_air_l_open_blk(al_car(Brvl), nil, nil, St27),
    Rtln = xa_air_l_emit1("pvrl", "val", "h.vec.len", [[var, al_car(Rtr)]], St28),
    K32b = xa_air_l_emit_int(32, al_cdr(Rtln)),
    Rtlck = xa_air_l_emit1("pvrlk", "b1", "h.fx.eq", [[var, al_car(Rtln)], [var, al_car(K32b)]], al_cdr(K32b)),
    _Th1 = xa_air_l_close_blk(xa_air_l_emit_br_plain(al_car(Rtlck), al_car(Bok), al_car(Btr)), al_cdr(Rtlck)),
    _Th2 = xa_air_l_open_blk(al_car(Btr), nil, ["cold"], _Th1),
    _Th3 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "type"]], nil, nil), _Th2),
    _Th4 = xa_air_l_open_blk(al_car(Bok), nil, nil, _Th3),
    [V | _Th4].

%% Emit return type guards for each non-nil guard slot before a function returns.
xa_air_l_apply_retguards_loop(Rvars, Rguards, St, Acc) ->
    case ((Rvars =:= nil orelse Rvars =:= []) orelse (Rguards =:= nil orelse Rguards =:= [])) of
        true -> [xa_rev_prepend(Acc, Rvars) | St];
        false -> case al_null(al_car(Rguards)) of
            true -> xa_air_l_apply_retguards_loop(al_cdr(Rvars), al_cdr(Rguards), St, [al_car(Rvars) | Acc]);
            false -> R = xa_air_l_emit_one_retguard(al_car(Rvars), al_car(Rguards), St),
            xa_air_l_apply_retguards_loop(al_cdr(Rvars), al_cdr(Rguards), al_cdr(R), [al_car(R) | Acc])
        end
    end.

%% Classify the current function's tail-call return guard for `rt_tail_guard`: nil (var-results, direct tailcall),
%% `"any"` (MV truncation only), `"<kind>"` (primitive type guard + truncation), or `'unsupported` (struct/ADT/MV).
xa_air_l_tail_retguard_kind(St) ->
    Rcnt = xa_air_l_st_retcnt(St),
    Rguards = xa_air_l_st_retguards(St),
    case ((Rcnt < 0) andalso (Rguards =:= nil orelse Rguards =:= [])) of
        true -> nil;
        false -> case (Rcnt =:= 1) of
            true -> case (Rguards =:= nil orelse Rguards =:= []) of
                true -> "any";
                false -> case al_null(al_cdr(Rguards)) of
                    true -> G0 = al_car(Rguards),
                    case (G0 =:= nil orelse G0 =:= []) of
                        true -> "any";
                        false -> case is_list(G0) of
                            true -> G0;
                            false -> unsupported
                        end
                    end;
                    false -> unsupported
                end
            end;
            false -> unsupported
        end
    end.

%% Extract the static or dynamic (`"call"` / join / handler) result-count metadata carried by a lowered
%% value result.
xa_air_l_result_count(Vres) ->
    Count = al_nth(3, Vres),
    case (not (Count =:= nil orelse Count =:= [])) of
        true -> Count;
        false -> case (al_car(Vres) =:= ok) of
            true -> 1;
            false -> xa_list_len(al_nth(1, Vres))
        end
    end.

%% Emit `h.catch.exit` on normal or local-return exit from `catch-return`, attaching result-count
%% metadata for multi-value handlers.
xa_air_l_emit_catch_exit(Handler, Vres, St) ->
    case (Handler =:= nil orelse Handler =:= []) of
        true -> xa_air_l_emit_0("h.catch.exit", nil, St);
        false ->
            Count = xa_air_l_result_count(Vres),
            Args = case (Count =:= "call") of
                true -> [[var, al_car(al_nth(1, Vres))]];
                false -> nil
            end,
            Attrs = [["catch-result-count", Count]],
            xa_air_l_emit_inst(xa_air_mk_inst(nil, "h.catch.exit", Args, nil, nil, Attrs), St)
    end.

%% Coerce a lowered expression result to the caller's expected value arity, or emit return guards and
%% close the block with `ret` in tail position.
xa_air_l_finish_val(Vres, InTail, WantMv, St) ->
    case ((al_car(Vres) =:= err) orelse (al_car(Vres) =:= term)) of
        true -> [Vres | St];
        false -> case (InTail =:= nil orelse InTail =:= []) of
            true -> Tag = al_car(Vres),
            case ((Tag =:= ok) andalso (WantMv > 1)) of
                true -> Pr = xa_air_l_pad_vals_loop([al_nth(1, Vres)], WantMv, St, nil),
                [[mv, al_car(Pr), nil, 1] | al_cdr(Pr)];
                false -> case ((Tag =:= mv) andalso (WantMv =:= 1)) of
                    true -> Vs = al_nth(1, Vres),
                    case (is_list(Vs) andalso Vs =/= []) of
                        true -> [[ok, al_car(Vs)] | St];
                        false ->
                            Nr = xa_air_l_emit_nil(St),
                            [[ok, al_car(Nr)] | al_cdr(Nr)]
                    end;
                    false -> [Vres | St]
                end
            end;
            false -> Rcnt = xa_air_l_st_retcnt(St),
            Vs_1 = case (al_car(Vres) =:= ok) of
                true -> [al_nth(1, Vres)];
                false -> al_nth(1, Vres)
            end,
            Pr_1 = case (Rcnt < 0) of
                true -> [Vs_1 | St];
                false -> case (xa_list_len(Vs_1) < Rcnt) of
                    true -> xa_air_l_pad_vals_loop(Vs_1, Rcnt, St, nil);
                    false -> [xa_air_l_take_n(Vs_1, Rcnt, nil) | St]
                end
            end,
            Rguards = xa_air_l_st_retguards(St),
            Gr = case (Rguards =:= nil orelse Rguards =:= []) of
                true -> Pr_1;
                false -> xa_air_l_apply_retguards_loop(al_car(Pr_1), Rguards, al_cdr(Pr_1), nil)
            end,
            Rvars = al_car(Gr),
            St1 = al_cdr(Gr),
            Attrs = case (Rcnt < 0) of
                true ->
                    case al_null(al_nth(3, Vres)) of
                        true -> al_nth(2, Vres);
                        false -> [["catch-result-count", al_nth(3, Vres)]]
                    end;
                false -> nil
            end,
            Term = xa_air_mk_term("ret", xa_air_l_map_vars(Rvars, nil), nil, Attrs),
            [[term] | xa_air_l_close_blk(Term, St1)]
        end
    end.

%% True when every non-nil caller return guard slot is implied by the callee's own (identical) declared guard,
%% i.e. a tail call may skip the caller's guard because the callee checks its result itself.
xa_air_l_ret_guards_covered_p(Caller, Callee) ->
    case (Caller =:= nil orelse Caller =:= []) of
        true -> true;
        false -> case (Callee =:= nil orelse Callee =:= []) of
            true -> nil;
            false -> case (al_null(al_car(Caller)) orelse (al_car(Caller) =:= al_car(Callee))) of
                true -> xa_air_l_ret_guards_covered_p(al_cdr(Caller), al_cdr(Callee));
                false -> nil
            end
        end
    end.

%% Finalize a lowered expression value for the current tail/multi-value context and invoke the
%% continuation machine.
xa_air_l_return(Vres, InTail, WantMv, Kstk, St) ->
    Fr = xa_air_l_finish_val(Vres, InTail, WantMv, St),
    xa_air_l_cont(al_car(Fr), Kstk, al_cdr(Fr)).

%% Emit a `jump` to a control-flow join block, attaching `catch-result-count` when joining multi-value results.
xa_air_l_jump_result(Jblk, Vals, Vres, WantMv, St) ->
    Jump = xa_air_l_jump_term(Jblk, Vals, St),
    case (WantMv =< 1) of
        true -> Jump;
        false -> xa_air_mk_term("jump", xa_air_term_args(Jump), nil, [["catch-result-count", xa_air_l_result_count(Vres)]])
    end.

%% Open a control-flow join block with fresh result parameters (plus mutable threads) and continue with
%% its merged value(s).
xa_air_l_open_join_return(Jblk, WantMv, InTail, Rem, St) ->
    Vr = xa_air_l_fresh_vals_loop("mr_", WantMv, St, nil),
    Pnames = al_car(Vr),
    Jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Pnames, nil), nil),
    St1 = xa_air_l_open_blk_mut(Jblk, Jparams, nil, al_cdr(Vr)),
    xa_air_l_return(case (WantMv =:= 1) of
    true -> [ok, al_car(Pnames)];
    false -> [mv, Pnames, nil, ["join", Jblk]]
end, InTail, WantMv, Rem, St1).

%% Normalize an `(ok v)` or `(mv vs ...)` result to an exact list of `want-n` SSA variables, padding with
%% `nil` or truncating.
xa_air_l_res_to_vars(Vres, WantN, St) ->
    Vs = case (al_car(Vres) =:= ok) of
        true -> [al_nth(1, Vres)];
        false -> al_nth(1, Vres)
    end,
    N = xa_list_len(Vs),
    case (N =:= WantN) of
        true -> [Vs | St];
        false -> case (N < WantN) of
            true -> xa_air_l_pad_vals_loop(Vs, WantN, St, nil);
            false -> [xa_air_l_take_n(Vs, WantN, nil) | St]
        end
    end.

%% Check whether indirect closure calls may be marked `pure` (verified pure closures and caller lacks the
%% `dyn` cap bit 256).
xa_air_l_pure_clo_ok_p(St) ->
    ((not al_null(xa_air_l_st_pureclop(St))) andalso ((xa_air_l_st_fncaps(St) band 256) =:= 0)).

%% Return `((pure t))` when closure calls are statically known pure, otherwise `nil`.
xa_air_l_clo_call_attrs(St) ->
    case al_truthy(xa_air_l_pure_clo_ok_p(St)) of
        true -> [["pure", true]];
        false -> nil
    end.

%% Recognize a `case` catch-all clause key (`t` or `else`).
xa_air_l_is_case_default_p(Hd) ->
    ((Hd =:= true) orelse (is_atom(Hd) andalso (symbol_to_string(Hd) =:= "else"))).

%% Recognize an unshadowed `cond` default clause test (`t`, `else`, or `otherwise`).
xa_air_l_is_cond_default_p(Tst, Env, FnSigs) ->
    case case (Tst =:= true) of true -> xa_air_l_kw_free_p("t", Env, FnSigs); false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case case is_atom(Tst) of true -> case (symbol_to_string(Tst) =:= "else") of true -> xa_air_l_kw_free_p("else", Env, FnSigs); false -> nil end; false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case is_atom(Tst) of true -> case (symbol_to_string(Tst) =:= "otherwise") of true -> xa_air_l_kw_free_p("otherwise", Env, FnSigs); false -> nil end; false -> nil end end end.

%% Emit `n` nested `h.arena.exit` instructions along a local `return-val` exit, promoting surviving
%% result values out of each arena.
xa_air_l_unwind_arenas_loop(N, Vars, St) ->
    case (N =< 0) of
        true -> [Vars | St];
        false -> case (Vars =:= nil orelse Vars =:= []) of
            true -> Nr = xa_air_l_emit_nil(St),
            Er = xa_air_l_emit1("ev", "val", "h.arena.exit", [[var, al_car(Nr)]], al_cdr(Nr)),
            xa_air_l_unwind_arenas_loop(al_wrap((N - 1)), nil, al_cdr(Er));
            false -> Er_1 = xa_air_l_emit_mv("ev", xa_list_len(Vars), "h.arena.exit", xa_air_l_map_vars(Vars, nil), nil, St),
            xa_air_l_unwind_arenas_loop(al_wrap((N - 1)), al_car(Er_1), al_cdr(Er_1))
        end
    end.

%% Lower a sequential expression list (`progn`/body), discarding non-final results and forwarding tail/MV
%% context to the last form.
xa_air_l_eval_seq(Exprs, Env, InTail, WantMv, Kstk, St) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> Nr = xa_air_l_emit_nil(St),
        xa_air_l_return([ok, al_car(Nr)], InTail, WantMv, Kstk, al_cdr(Nr));
        false -> case al_null(al_cdr(Exprs)) of
            true -> xa_air_l_eval(al_car(Exprs), Env, InTail, WantMv, Kstk, St);
            false -> xa_air_l_eval(al_car(Exprs), Env, nil, 1, [[seq, al_cdr(Exprs), Env, InTail, WantMv] | Kstk], St)
        end
    end.

%% Lower a boolean condition directly into control-flow branches
%% (`and`/`or`/`not`/`null`/comparisons/`h.is`) with type-refinement propagation.
xa_air_l_eval_cond(Test, Env, TrueBlk, FalseBlk, AllowT, AllowF, Kstk, St) ->
    case (not ((is_list(Test) andalso Test =/= []) andalso al_truthy(xa_air_proper_list_p(Test)) andalso is_atom(al_car(Test)))) of
        true -> xa_air_l_eval(Test, Env, nil, 1, [['cond-val', TrueBlk, FalseBlk, Env] | Kstk], St);
        false ->
            Hn0 = symbol_to_string(al_car(Test)),
            IsAlias = xa_bi_alias_p(Hn0),
            Hn = case al_truthy(IsAlias) of
                true -> xa_bi_name(Hn0);
                false -> Hn0
            end,
            Args = al_cdr(Test),
            FnSigs = xa_air_l_st_fnsigs(St),
            case ((not al_truthy(IsAlias)) andalso (Hn =:= "and")) of
                true -> case (Args =:= nil orelse Args =:= []) of
                    true -> St1 = xa_air_l_close_blk(xa_air_l_jump_term(TrueBlk, nil, St), St),
                    xa_air_l_cont(['cond-done', nil, true, nil, Env, Env], Kstk, St1);
                    false -> case al_null(al_cdr(Args)) of
                        true -> xa_air_l_eval_cond(al_car(Args), Env, TrueBlk, FalseBlk, AllowT, AllowF, Kstk, St);
                        false -> Br = xa_air_l_fresh_blk("and_", St),
                        Nxt = al_car(Br),
                        St1_1 = al_cdr(Br),
                        xa_air_l_eval_cond(al_car(Args), Env, Nxt, FalseBlk, true, nil, [['cond-and-next', Nxt, al_cdr(Args), Env, TrueBlk, FalseBlk, AllowT, AllowF] | Kstk], St1_1)
                    end
                end;
                false -> case ((not al_truthy(IsAlias)) andalso (Hn =:= "or")) of
                    true -> case (Args =:= nil orelse Args =:= []) of
                        true -> St1_2 = xa_air_l_close_blk(xa_air_l_jump_term(FalseBlk, nil, St), St),
                        xa_air_l_cont(['cond-done', nil, nil, true, Env, Env], Kstk, St1_2);
                        false -> case al_null(al_cdr(Args)) of
                            true -> xa_air_l_eval_cond(al_car(Args), Env, TrueBlk, FalseBlk, AllowT, AllowF, Kstk, St);
                            false -> Br_1 = xa_air_l_fresh_blk("or_", St),
                            Nxt_1 = al_car(Br_1),
                            St1_3 = al_cdr(Br_1),
                            xa_air_l_eval_cond(al_car(Args), Env, TrueBlk, Nxt_1, nil, true, [['cond-or-next', Nxt_1, al_cdr(Args), Env, TrueBlk, FalseBlk, AllowT, AllowF] | Kstk], St1_3)
                        end
                    end;
                    false -> case ((not al_truthy(IsAlias)) andalso (not al_truthy(xa_air_l_kw_free_p(Hn, Env, FnSigs)))) of
                        true -> xa_air_l_eval(Test, Env, nil, 1, [['cond-val', TrueBlk, FalseBlk, Env] | Kstk], St);
                        false -> case ((Hn =:= "not") andalso (xa_list_len(Args) =:= 1)) of
                            true -> xa_air_l_eval_cond(al_car(Args), Env, FalseBlk, TrueBlk, AllowF, AllowT, [['cond-swap'] | Kstk], St);
                            false -> case ((Hn =:= "null") andalso (xa_list_len(Args) =:= 1)) of
                                true -> xa_air_l_eval(al_car(Args), Env, nil, 1, [['cond-null', TrueBlk, FalseBlk, Env] | Kstk], St);
                                false -> case ((not al_null(xa_air_l_cmp_op(Hn))) andalso (xa_list_len(Args) =:= 2)) of
                                    true -> Cop = xa_air_l_cmp_op(Hn),
                                    xa_air_l_eval(al_car(Args), Env, nil, 1, [['cond-cmp-l', Cop, al_nth(1, Args), Env, TrueBlk, FalseBlk] | Kstk], St);
                                    false -> case ((not al_null(xa_air_l_pred_kind(Hn))) andalso (xa_list_len(Args) =:= 1)) of
                                        true -> Pk = xa_air_l_pred_kind(Hn),
                                        A0 = al_car(Args),
                                        RefSym = case (al_truthy(AllowT) andalso (not (Pk =:= "number")) andalso is_atom(A0)) of
                                            true ->
                                                Sn = symbol_to_string(A0),
                                                Vh = xa_sb_get_val(Sn, Env),
                                                case is_list(Vh) of
                                                    true -> Sn;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end,
                                        xa_air_l_eval(A0, Env, nil, 1, [['cond-is', Pk, RefSym, TrueBlk, FalseBlk, Env] | Kstk], St);
                                        false -> xa_air_l_eval(Test, Env, nil, 1, [['cond-val', TrueBlk, FalseBlk, Env] | Kstk], St)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Emit a chain of `h.null?`/`h.eq`/`h.equal` branches testing a `case` subject against one clause's literal keys.
xa_air_l_eval_case_keys(Keys, Subj, HitBlk, NextBlk, Env, Kstk, St) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            St1 = xa_air_l_close_blk(xa_air_l_jump_term(NextBlk, nil, St), St),
            xa_air_l_cont(['case-keys-done'], Kstk, St1);
        false ->
            K = al_car(Keys),
            Rem = al_cdr(Keys),
            Kr = case (K =:= nil orelse K =:= []) of
                true -> xa_air_l_emit1("c", "b1", "h.null?", [[var, Subj]], St);
                false -> case (K =:= true) of
                    true -> R0 = xa_air_l_emit_t(St),
                    R1 = xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0)]], al_cdr(R0)),
                    R1;
                    false -> case (is_number(K) andalso al_truthy(xa_air_l_fixnum_fits(K))) of
                        true -> R0_1 = xa_air_l_emit_int(K, St),
                        R1_1 = xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0_1)]], al_cdr(R0_1)),
                        R1_1;
                        false -> case is_atom(K) of
                            true -> R0_2 = xa_air_l_emit_sym(symbol_to_string(K), St),
                            R1_2 = xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0_2)]], al_cdr(R0_2)),
                            R1_2;
                            false -> R0_3 = xa_air_l_quote_eval(K, St),
                            R1_3 = xa_air_l_emit1("c", "b1", "h.equal", [[var, Subj], [var, al_car(R0_3)]], al_cdr(R0_3)),
                            R1_3
                        end
                    end
                end
            end,
            Cvar = al_car(Kr),
            St1_1 = al_cdr(Kr),
            case (Rem =:= nil orelse Rem =:= []) of
                true ->
                    St2 = xa_air_l_close_blk(xa_air_l_br_term(Cvar, HitBlk, NextBlk, St1_1), St1_1),
                    xa_air_l_cont(['case-keys-done'], Kstk, St2);
                false ->
                    Br = xa_air_l_fresh_blk("ck_", St1_1),
                    Nk = al_car(Br),
                    _Th1 = Br,
                    _Th2 = al_cdr(_Th1),
                    _Th3 = xa_air_l_close_blk(xa_air_l_br_term(Cvar, HitBlk, Nk, al_cdr(Br)), _Th2),
                    _Th4 = xa_air_l_open_blk_mut(Nk, nil, nil, _Th3),
                    xa_air_l_eval_case_keys(Rem, Subj, HitBlk, NextBlk, Env, Kstk, _Th4)
            end
    end.

%% Advance lowering through `case` clauses one by one, dispatching key tests or default/fallback `nil` arms.
xa_air_l_step_case_clause(Cls, Subj, Env, InTail, WantMv, Jblk, Jcnt, Kstk, St) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            Nr = xa_air_l_emit_nil(St),
            xa_air_l_return([ok, al_car(Nr)], InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], al_cdr(Nr));
        false ->
            Cl = al_car(Cls),
            Rem = al_cdr(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_cont([err, "air-lower: malformed case clause"], Kstk, St);
                false ->
                    Hd = al_car(Cl),
                    Body = al_cdr(Cl),
                    case al_truthy(xa_air_l_is_case_default_p(Hd)) of
                        true -> xa_air_l_eval_seq(Body, Env, InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], St);
                        false -> case ((is_list(Hd) andalso Hd =/= []) andalso (not al_truthy(xa_air_proper_list_p(Hd)))) of
                            true -> xa_air_l_cont([err, "air-lower: malformed case key list"], Kstk, St);
                            false -> Keys = case (Hd =:= nil orelse Hd =:= []) of
                                true -> nil;
                                false -> case (is_list(Hd) andalso Hd =/= []) of
                                    true -> Hd;
                                    false -> [Hd]
                                end
                            end,
                            case (Keys =:= nil orelse Keys =:= []) of
                                true -> xa_air_l_step_case_clause(Rem, Subj, Env, InTail, WantMv, Jblk, Jcnt, Kstk, St);
                                false ->
                                    Brh = xa_air_l_fresh_blk("chit_", St),
                                    HitB = al_car(Brh),
                                    Brn = xa_air_l_fresh_blk("cnxt_", al_cdr(Brh)),
                                    NxtB = al_car(Brn),
                                    St1 = al_cdr(Brn),
                                    xa_air_l_eval_case_keys(Keys, Subj, HitB, NxtB, Env, [['case-after-keys', HitB, NxtB, Body, Rem, Subj, Env, InTail, WantMv, Jblk, Jcnt] | Kstk], St1)
                            end
                        end
                    end
            end
    end.

%% Advance lowering through `cond` clauses, handling default clauses, 1-element value-returning tests,
%% and guarded test/body arms.
xa_air_l_step_cond_clause(Cls, Env, InTail, WantMv, Jblk, Jcnt, Kstk, St) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            Nr = xa_air_l_emit_nil(St),
            xa_air_l_return([ok, al_car(Nr)], InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], al_cdr(Nr));
        false ->
            Cl = al_car(Cls),
            Rem = al_cdr(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_cont([err, "air-lower: malformed cond clause"], Kstk, St);
                false ->
                    Tst = al_car(Cl),
                    Body = al_cdr(Cl),
                    case al_truthy(xa_air_l_is_cond_default_p(Tst, Env, xa_air_l_st_fnsigs(St))) of
                        true -> case (Body =:= nil orelse Body =:= []) of
                            true ->
                                Tr = xa_air_l_emit_t(St),
                                xa_air_l_return([ok, al_car(Tr)], InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], al_cdr(Tr));
                            false -> xa_air_l_eval_seq(Body, Env, InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], St)
                        end;
                        false -> case ((not (Body =:= nil orelse Body =:= [])) andalso (is_number(Tst) orelse is_list(Tst))) of
                            true -> xa_air_l_eval_seq(Body, Env, InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], St);
                            false -> case (Body =:= nil orelse Body =:= []) of
                                true -> xa_air_l_eval(Tst, Env, nil, 1, [['cond-1test', Rem, Env, InTail, WantMv, Jblk, Jcnt] | Kstk], St);
                                false -> Brt = xa_air_l_fresh_blk("cth_", St),
                                ThnB = al_car(Brt),
                                Bre = xa_air_l_fresh_blk("cel_", al_cdr(Brt)),
                                ElsB = al_car(Bre),
                                St1 = al_cdr(Bre),
                                xa_air_l_eval_cond(Tst, Env, ThnB, ElsB, true, true, [['cond-after-test', ThnB, ElsB, Body, Rem, Env, InTail, WantMv, Jblk, Jcnt] | Kstk], St1)
                            end
                        end
                    end
            end
    end.

%% Emit the AIR-H instruction or terminator for a planned primitive, raw-struct op, direct call, runtime
%% call, or closure call after all arguments are evaluated.
xa_air_l_finish_args(Tag, Data, Vnames, Env, Kstk, St) ->
    case (Tag =:= values) of
        true -> InTail = al_nth(0, Data),
        WantMv = al_nth(1, Data),
        xa_air_l_return([mv, Vnames], InTail, WantMv, Kstk, St);
        false -> case (Tag =:= 'prim-h') of
            true -> R = xa_air_l_emit1("v", "val", al_nth(0, Data), xa_air_l_map_vars(Vnames, nil), St),
            xa_air_l_return([ok, al_car(R)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R));
            false -> case (Tag =:= 'prim-pair2') of
                true -> R1 = xa_air_l_emit1("v", "val", al_nth(0, Data), [[var, al_car(Vnames)]], St),
                R2 = xa_air_l_emit1("v", "val", al_nth(1, Data), [[var, al_car(R1)]], al_cdr(R1)),
                xa_air_l_return([ok, al_car(R2)], al_nth(2, Data), al_nth(3, Data), Kstk, al_cdr(R2));
                false -> case (Tag =:= 'prim-null') of
                    true -> Rc = xa_air_l_emit1("c", "b1", "h.null?", [[var, al_car(Vnames)]], St),
                    Rb = xa_air_l_b1_to_val(al_car(Rc), al_cdr(Rc)),
                    xa_air_l_return([ok, al_car(Rb)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(Rb));
                    false -> case (Tag =:= 'prim-is') of
                        true -> Rc_1 = xa_air_l_emit1("c", "b1", "h.is", [['imm-kind', al_nth(0, Data)], [var, al_car(Vnames)]], St),
                        Rb_1 = xa_air_l_b1_to_val(al_car(Rc_1), al_cdr(Rc_1)),
                        xa_air_l_return([ok, al_car(Rb_1)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(Rb_1));
                        false -> case (Tag =:= 'val-cmp') of
                            true -> Rc_2 = xa_air_l_emit1("c", "b1", al_nth(0, Data), xa_air_l_map_vars(Vnames, nil), St),
                            Rb_2 = xa_air_l_b1_to_val(al_car(Rc_2), al_cdr(Rc_2)),
                            xa_air_l_return([ok, al_car(Rb_2)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(Rb_2));
                            false -> case (Tag =:= 'prim-add') of
                                true -> case (Vnames =:= nil orelse Vnames =:= []) of
                                    true -> R_1 = xa_air_l_emit_int(0, St),
                                    xa_air_l_return([ok, al_car(R_1)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_1));
                                    false -> case al_null(al_cdr(Vnames)) of
                                        true -> Rz = xa_air_l_emit_int(0, St),
                                        R_2 = xa_air_l_emit1("v", "val", "h.add", [[var, al_car(Vnames)], [var, al_car(Rz)]], al_cdr(Rz)),
                                        xa_air_l_return([ok, al_car(R_2)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_2));
                                        false -> R_3 = xa_air_l_fold_binop_loop("h.add", al_car(Vnames), al_cdr(Vnames), St),
                                        xa_air_l_return([ok, al_car(R_3)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_3))
                                    end
                                end;
                                false -> case (Tag =:= 'prim-sub') of
                                    true -> case al_null(al_cdr(Vnames)) of
                                        true ->
                                            Rz_1 = xa_air_l_emit_int(0, St),
                                            R_4 = xa_air_l_emit1("v", "val", "h.sub", [[var, al_car(Rz_1)], [var, al_car(Vnames)]], al_cdr(Rz_1)),
                                            xa_air_l_return([ok, al_car(R_4)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_4));
                                        false ->
                                            R_5 = xa_air_l_fold_binop_loop("h.sub", al_car(Vnames), al_cdr(Vnames), St),
                                            xa_air_l_return([ok, al_car(R_5)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_5))
                                    end;
                                    false -> case (Tag =:= 'prim-mul') of
                                        true -> case (Vnames =:= nil orelse Vnames =:= []) of
                                            true -> R_6 = xa_air_l_emit_int(1, St),
                                            xa_air_l_return([ok, al_car(R_6)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_6));
                                            false -> case al_null(al_cdr(Vnames)) of
                                                true -> Ro = xa_air_l_emit_int(1, St),
                                                R_7 = xa_air_l_emit1("v", "val", "h.mul", [[var, al_car(Vnames)], [var, al_car(Ro)]], al_cdr(Ro)),
                                                xa_air_l_return([ok, al_car(R_7)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_7));
                                                false -> R_8 = xa_air_l_fold_binop_loop("h.mul", al_car(Vnames), al_cdr(Vnames), St),
                                                xa_air_l_return([ok, al_car(R_8)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_8))
                                            end
                                        end;
                                        false -> case (Tag =:= 'prim-div') of
                                            true -> R_9 = xa_air_l_fold_binop_loop("h.div", al_car(Vnames), al_cdr(Vnames), St),
                                            xa_air_l_return([ok, al_car(R_9)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_9));
                                            false -> case (Tag =:= 'prim-fxsub') of
                                                true -> case al_null(al_cdr(Vnames)) of
                                                    true ->
                                                        Rz_2 = xa_air_l_emit_int(0, St),
                                                        R_10 = xa_air_l_emit1("v", "val", "h.fx.sub", [[var, al_car(Rz_2)], [var, al_car(Vnames)]], al_cdr(Rz_2)),
                                                        xa_air_l_return([ok, al_car(R_10)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_10));
                                                    false ->
                                                        R_11 = xa_air_l_emit1("v", "val", "h.fx.sub", xa_air_l_map_vars(Vnames, nil), St),
                                                        xa_air_l_return([ok, al_car(R_11)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_11))
                                                end;
                                                false -> case (Tag =:= 'prim-list') of
                                                    true -> case (Vnames =:= nil orelse Vnames =:= []) of
                                                        true ->
                                                            Rn = xa_air_l_emit_nil(St),
                                                            xa_air_l_return([ok, al_car(Rn)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(Rn));
                                                        false ->
                                                            Rn_1 = xa_air_l_emit_nil(St),
                                                            Rl = xa_air_l_build_list_loop(lists:reverse(Vnames), al_car(Rn_1), al_cdr(Rn_1)),
                                                            xa_air_l_return([ok, al_car(Rl)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(Rl))
                                                    end;
                                                    false -> case (Tag =:= 'prim-cat') of
                                                        true -> case (Vnames =:= nil orelse Vnames =:= []) of
                                                            true -> R_12 = xa_air_l_emit_str_const("", St),
                                                            xa_air_l_return([ok, al_car(R_12)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_12));
                                                            false -> case al_null(al_cdr(Vnames)) of
                                                                true -> Re = xa_air_l_emit_str_const("", St),
                                                                Rc_3 = xa_air_l_emit1("s", "val", "h.str.cat", [[var, al_car(Vnames)], [var, al_car(Re)]], al_cdr(Re)),
                                                                xa_air_l_return([ok, al_car(Rc_3)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(Rc_3));
                                                                false -> R_13 = xa_air_l_emit1("v", "val", "h.str.cat", xa_air_l_map_vars(Vnames, nil), St),
                                                                xa_air_l_return([ok, al_car(R_13)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(R_13))
                                                            end
                                                        end;
                                                        false -> case (Tag =:= 'prim-map') of
                                                            true -> Rm = xa_air_l_emit1("m", "val", "call.rt", [['imm-sym', "rt_b_make_map"]], St),
                                                            Rp = xa_air_l_build_map_loop(Vnames, al_car(Rm), al_cdr(Rm)),
                                                            xa_air_l_return([ok, al_car(Rp)], al_nth(0, Data), al_nth(1, Data), Kstk, al_cdr(Rp));
                                                            false -> case (Tag =:= 'prim-call-rt') of
                                                                true -> RtName = al_nth(0, Data),
                                                                Cap = al_nth(1, Data),
                                                                InTail_1 = al_nth(2, Data),
                                                                WantMv_1 = al_nth(3, Data),
                                                                Attrs = case (Cap =:= nil orelse Cap =:= []) of
                                                                    true -> nil;
                                                                    false -> [["cap", Cap]]
                                                                end,
                                                                St1 = case (Cap =:= nil orelse Cap =:= []) of
                                                                    true -> St;
                                                                    false -> xa_air_l_st_add_cap(St, xa_air_cap_bit(Cap))
                                                                end,
                                                                MvRtP = ((RtName =:= "rt_b_apply") orelse (RtName =:= "rt_b_funcall")),
                                                                Rcnt = xa_air_l_st_retcnt(St1),
                                                                EffMv = case (al_truthy(InTail_1) andalso (xa_air_l_retcnt_capacity(Rcnt) > WantMv_1)) of
                                                                    true -> xa_air_l_retcnt_capacity(Rcnt);
                                                                    false -> WantMv_1
                                                                end,
                                                                CallArgs = [['imm-sym', RtName] | xa_air_l_map_vars(Vnames, nil)],
                                                                Tg = xa_air_l_tail_retguard_kind(St1),
                                                                TgOk = ((Tg =:= nil orelse Tg =:= []) orelse is_list(Tg)),
                                                                case ((RtName =:= "rt_b_funcall") andalso (is_list(Vnames) andalso Vnames =/= []) andalso (xa_list_len(al_cdr(Vnames)) > 1030)) of
                                                                    true -> xa_air_l_cont([err, "Too many call arguments (max 1030)"], Kstk, St1);
                                                                    false -> case ((RtName =:= "rt_b_funcall") andalso (is_list(Vnames) andalso Vnames =/= []) andalso al_truthy(InTail_1) andalso al_truthy(TgOk) andalso (xa_air_l_st_adepth(St1) =:= 0) andalso al_null(xa_air_l_st_cstack(St1))) of
                                                                        true -> A0 = case (Cap =:= nil orelse Cap =:= []) of
                                                                            true -> [["pure", true]];
                                                                            false -> nil
                                                                        end,
                                                                        A1 = case is_list(Tg) of
                                                                            true -> [["ret-guard", Tg] | A0];
                                                                            false -> A0
                                                                        end,
                                                                        St2 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", xa_air_l_map_vars(Vnames, nil), nil, A1), St1),
                                                                        xa_air_l_cont([term], Kstk, St2);
                                                                        false -> case (al_truthy(MvRtP) andalso al_truthy(InTail_1) andalso al_truthy(TgOk) andalso (xa_air_l_st_adepth(St1) =:= 0) andalso al_null(xa_air_l_st_cstack(St1))) of
                                                                            true -> A1_1 = case is_list(Tg) of
                                                                                true -> [["ret-guard", Tg] | Attrs];
                                                                                false -> Attrs
                                                                            end,
                                                                            St2_1 = xa_air_l_close_blk(xa_air_mk_term("tailcall.rt", CallArgs, nil, A1_1), St1),
                                                                            xa_air_l_cont([term], Kstk, St2_1);
                                                                            false -> case (al_truthy(MvRtP) andalso (EffMv > 8)) of
                                                                                true -> xa_air_l_cont([err, "air-lower: call.rt exceeds max 8 return values"], Kstk, St1);
                                                                                false -> case (al_truthy(MvRtP) andalso (EffMv > 1)) of
                                                                                    true -> R_14 = xa_air_l_emit_mv("r", EffMv, "call.rt", CallArgs, Attrs, St1),
                                                                                    xa_air_l_return([mv, al_car(R_14), nil, "call"], InTail_1, WantMv_1, Kstk, al_cdr(R_14));
                                                                                    false -> R_15 = xa_air_l_emit1_attrs("r", "val", "call.rt", CallArgs, Attrs, St1),
                                                                                    xa_air_l_return([ok, al_car(R_15)], InTail_1, WantMv_1, Kstk, al_cdr(R_15))
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end;
                                                                false -> case (Tag =:= 'prim-error') of
                                                                    true -> case (Vnames =:= nil orelse Vnames =:= []) of
                                                                        true ->
                                                                            Rm_1 = xa_air_l_emit_str_const("error", St),
                                                                            St1_1 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "user"], [var, al_car(Rm_1)]], nil, nil), al_cdr(Rm_1)),
                                                                            xa_air_l_cont([term], Kstk, St1_1);
                                                                        false ->
                                                                            St1_2 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "user"] | xa_air_l_map_vars(Vnames, nil)], nil, nil), St),
                                                                            xa_air_l_cont([term], Kstk, St1_2)
                                                                    end;
                                                                    false -> case (Tag =:= 'raw-f64-struct') of
                                                                        true -> R_16 = xa_air_l_emit_raw_f64_struct(al_nth(0, Data), Vnames, St),
                                                                        xa_air_l_return([ok, al_car(R_16)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_16));
                                                                        false -> case (Tag =:= 'raw-i64-struct') of
                                                                            true -> R_17 = xa_air_l_emit_raw_i64_struct(al_nth(0, Data), Vnames, St),
                                                                            xa_air_l_return([ok, al_car(R_17)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_17));
                                                                            false -> case (Tag =:= 'raw-f64-ref') of
                                                                                true -> Ci = al_nth(0, Data),
                                                                                case is_number(Ci) of
                                                                                    true ->
                                                                                        R_18 = xa_air_l_emit_raw_checked_ref(120, al_nth(0, Vnames), Ci, St),
                                                                                        xa_air_l_return([ok, al_car(R_18)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_18));
                                                                                    false ->
                                                                                        R_19 = xa_air_l_emit1("rr", "val", "call.rt", [['imm-sym', "rt_b_vec_ref"] | xa_air_l_map_vars(Vnames, nil)], St),
                                                                                        xa_air_l_return([ok, al_car(R_19)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_19))
                                                                                end;
                                                                                false -> case (Tag =:= 'raw-i64-ref') of
                                                                                    true -> Ci_1 = al_nth(0, Data),
                                                                                    case is_number(Ci_1) of
                                                                                        true ->
                                                                                            R_20 = xa_air_l_emit_raw_checked_ref(152, al_nth(0, Vnames), Ci_1, St),
                                                                                            xa_air_l_return([ok, al_car(R_20)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_20));
                                                                                        false ->
                                                                                            R_21 = xa_air_l_emit1("rr", "val", "call.rt", [['imm-sym', "rt_b_vec_ref"] | xa_air_l_map_vars(Vnames, nil)], St),
                                                                                            xa_air_l_return([ok, al_car(R_21)], al_nth(1, Data), al_nth(2, Data), Kstk, al_cdr(R_21))
                                                                                    end;
                                                                                    false -> case (Tag =:= 'call-fn') of
                                                                                        true -> Fname = al_nth(0, Data),
                                                                                        Retcnt = al_nth(1, Data),
                                                                                        Fcaps = al_nth(2, Data),
                                                                                        InTail_2 = al_nth(3, Data),
                                                                                        WantMv_2 = al_nth(4, Data),
                                                                                        CalleeRg = al_nth(5, Data),
                                                                                        St0 = xa_air_l_st_add_cap(St, Fcaps),
                                                                                        EffTail = case al_truthy(InTail_2) of true -> ((xa_air_l_st_adepth(St0) =:= 0) andalso al_null(xa_air_l_st_cstack(St0))); false -> nil end,
                                                                                        HasRg = (not al_truthy(xa_air_l_ret_guards_covered_p(xa_air_l_st_retguards(St0), CalleeRg))),
                                                                                        SelfTgt = xa_air_l_st_selftgt(St0),
                                                                                        Vargs = xa_air_l_map_vars(Vnames, nil),
                                                                                        Tg_1 = xa_air_l_tail_retguard_kind(St0),
                                                                                        case (xa_list_len(Vnames) > 1030) of
                                                                                            true -> xa_air_l_cont([err, "Too many call arguments (max 1030)"], Kstk, St0);
                                                                                            false -> case (Retcnt > 8) of
                                                                                                true -> xa_air_l_cont([err, ("air-lower: call exceeds max 8 return values calling " ++ Fname)], Kstk, St0);
                                                                                                false -> case (al_truthy(EffTail) andalso (Fname =:= xa_air_l_st_fn(St0)) andalso (xa_list_len(Vnames) =:= xa_air_l_st_arity(St0))) of
                                                                                                    true -> Pguards = xa_air_l_st_pguards(St0),
                                                                                                    Pgr = case (Pguards =:= nil orelse Pguards =:= []) of
                                                                                                        true -> [Vnames | St0];
                                                                                                        false -> xa_air_l_apply_pguards_loop(Vnames, Pguards, St0, nil)
                                                                                                    end,
                                                                                                    Cvargs = xa_air_l_map_vars(al_car(Pgr), nil),
                                                                                                    _Th1 = al_cdr(Pgr),
                                                                                                    _Th2 = xa_air_l_st_set_loophdr(_Th1),
                                                                                                    _Th3 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', SelfTgt, Cvargs]], nil, nil), _Th2),
                                                                                                    xa_air_l_cont([term], Kstk, _Th3);
                                                                                                    false -> case (al_truthy(EffTail) andalso (not al_truthy(HasRg)) andalso ((Retcnt =:= xa_air_l_st_retcnt(St0)) orelse ((Retcnt >= 0) andalso ((xa_air_l_st_retcnt(St0) < 0) orelse (Retcnt =< xa_air_l_st_retcnt(St0)))))) of
                                                                                                        true -> St1_3 = xa_air_l_close_blk(xa_air_mk_term("tailcall", [['imm-sym', Fname] | Vargs], nil, nil), St0),
                                                                                                        xa_air_l_cont([term], Kstk, St1_3);
                                                                                                        false -> case (al_truthy(EffTail) andalso is_list(Tg_1)) of
                                                                                                            true -> St1_4 = xa_air_l_close_blk(xa_air_mk_term("tailcall", [['imm-sym', Fname] | Vargs], nil, [["ret-guard", Tg_1]]), St0),
                                                                                                            xa_air_l_cont([term], Kstk, St1_4);
                                                                                                            false -> case (Retcnt =:= 0) of
                                                                                                                true -> St1_5 = xa_air_l_emit_0("call", [['imm-sym', Fname] | Vargs], St0),
                                                                                                                xa_air_l_return([mv, nil], InTail_2, WantMv_2, Kstk, St1_5);
                                                                                                                false -> case (Retcnt =:= 1) of
                                                                                                                    true -> Rfact = case ((is_list(CalleeRg) andalso CalleeRg =/= []) andalso al_null(al_cdr(CalleeRg)) andalso is_list(al_car(CalleeRg))) of
                                                                                                                        true ->
                                                                                                                            case (al_car(CalleeRg) =:= "fix") of
                                                                                                                                true -> "fix";
                                                                                                                                false -> case (not al_null(xa_air_kind_info(al_car(CalleeRg)))) of
                                                                                                                                    true -> ["kind", al_car(CalleeRg)];
                                                                                                                                    false -> nil
                                                                                                                                end
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end,
                                                                                                                    R_22 = case (Rfact =:= nil orelse Rfact =:= []) of
                                                                                                                        true -> xa_air_l_emit1("r", "val", "call", [['imm-sym', Fname] | Vargs], St0);
                                                                                                                        false -> xa_air_l_emit1_facts("r", "val", "call", [['imm-sym', Fname] | Vargs], [Rfact], St0)
                                                                                                                    end,
                                                                                                                    xa_air_l_return([ok, al_car(R_22)], InTail_2, WantMv_2, Kstk, al_cdr(R_22));
                                                                                                                    false -> R_23 = xa_air_l_emit_mv("r", xa_air_l_retcnt_capacity(Retcnt), "call", [['imm-sym', Fname] | Vargs], case (al_truthy(al_nth(6, Data)) andalso (Retcnt >= 2)) of
    true -> [["mv-exact", true]];
    false -> nil
end, St0),
                                                                                                                    xa_air_l_return([mv, al_car(R_23), nil, case (Retcnt < 0) of
    true -> "call";
    false -> nil
end], InTail_2, WantMv_2, Kstk, al_cdr(R_23))
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end;
                                                                                        false -> InTail_3 = al_nth(0, Data),
                                                                                        WantMv_3 = al_nth(1, Data),
                                                                                        PureOk = xa_air_l_pure_clo_ok_p(St),
                                                                                        St0_1 = case al_truthy(PureOk) of
                                                                                            true -> St;
                                                                                            false -> xa_air_l_st_add_cap(St, 256)
                                                                                        end,
                                                                                        EffTail_1 = case al_truthy(InTail_3) of true -> ((xa_air_l_st_adepth(St0_1) =:= 0) andalso al_null(xa_air_l_st_cstack(St0_1))); false -> nil end,
                                                                                        Tg_2 = xa_air_l_tail_retguard_kind(St0_1),
                                                                                        Vargs_1 = xa_air_l_map_vars(Vnames, nil),
                                                                                        Cattrs = xa_air_l_clo_call_attrs(St0_1),
                                                                                        case ((is_list(Vnames) andalso Vnames =/= []) andalso (xa_list_len(al_cdr(Vnames)) > 1030)) of
                                                                                            true -> xa_air_l_cont([err, "Too many call arguments (max 1030)"], Kstk, St0_1);
                                                                                            false -> case (WantMv_3 > 8) of
                                                                                                true -> xa_air_l_cont([err, "air-lower: h.mv.call exceeds max 8 return values"], Kstk, St0_1);
                                                                                                false -> case (al_truthy(EffTail_1) andalso ((Tg_2 =:= nil orelse Tg_2 =:= []) orelse is_list(Tg_2))) of
                                                                                                    true -> Tattrs = case is_list(Tg_2) of
                                                                                                        true -> [["ret-guard", Tg_2] | Cattrs];
                                                                                                        false -> Cattrs
                                                                                                    end,
                                                                                                    St1_6 = xa_air_l_close_blk(xa_air_mk_term("tailcall.clo", Vargs_1, nil, Tattrs), St0_1),
                                                                                                    xa_air_l_cont([term], Kstk, St1_6);
                                                                                                    false -> case (WantMv_3 > 1) of
                                                                                                        true -> R_24 = xa_air_l_emit_mv("r", WantMv_3, "h.mv.call", Vargs_1, Cattrs, St0_1),
                                                                                                        xa_air_l_return([mv, al_car(R_24), nil, "call"], InTail_3, WantMv_3, Kstk, al_cdr(R_24));
                                                                                                        false -> R_25 = xa_air_l_emit1_attrs("r", "val", "call.clo", Vargs_1, Cattrs, St0_1),
                                                                                                        xa_air_l_return([ok, al_car(R_25)], InTail_3, WantMv_3, Kstk, al_cdr(R_25))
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
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluate call argument expressions left-to-right via the continuation stack and append pre-evaluated
%% trailing values (used by `->>`).
xa_air_l_eval_args_last(Exprs, LastVs, Env, Tag, Data, Kstk, St) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> xa_air_l_finish_args(Tag, Data, LastVs, Env, Kstk, St);
        false -> xa_air_l_eval(al_car(Exprs), Env, nil, 1, [['args-next', al_cdr(Exprs), Env, nil, Tag, Data, LastVs] | Kstk], St)
    end.

%% Evaluate call argument expressions left-to-right before dispatching to `xa-air-l-finish-args`.
xa_air_l_eval_args(Exprs, Env, Tag, Data, Kstk, St) ->
    xa_air_l_eval_args_last(Exprs, nil, Env, Tag, Data, Kstk, St).

%% Check whether a symbol passed as the callee to `apply`/`funcall` resolves to a statically known user
%% function or non-higher-order builtin whose exact capabilities are verified directly on `h.clo.new`.
xa_air_l_direct_callee_sym_p(S, Env, FnSigs) ->
    case ((not is_atom(S)) orelse (S =:= true)) of
        true -> nil;
        false ->
            Raw = symbol_to_string(S),
            IsAlias = xa_bi_alias_p(Raw),
            Nm = case al_truthy(IsAlias) of
                true -> xa_bi_name(Raw);
                false -> Raw
            end,
            case al_truthy(IsAlias) of
                true -> case al_truthy(xa_air_l_builtin_sym_p(Nm)) of true -> al_null(xa_fncap_ho_kind(Nm)); false -> nil end;
                false -> case al_truthy(xa_sb_has_p(Nm, Env)) of
                    true -> nil;
                    false -> case al_truthy(xa_sb_has_p(Nm, FnSigs)) of
                        true -> true;
                        false -> case al_truthy(xa_air_l_builtin_sym_p(Nm)) of
                            true -> al_null(xa_fncap_ho_kind(Nm));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Check whether a `funcall`/`apply` callee expression is a statically known non-HO symbol or unshadowed inline
%% `lambda` whose capabilities are checked directly on its `h.clo.new`.
xa_air_l_direct_callee_p(S, Env, FnSigs) ->
    case xa_air_l_direct_callee_sym_p(S, Env, FnSigs) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (is_list(S) andalso S =/= []) of true -> case al_truthy(xa_air_proper_list_p(S)) of true -> case al_truthy(xa_air_l_sym_eq(al_car(S), "lambda")) of true -> case al_pairp(al_cdr(S)) of true -> xa_air_l_kw_free_p("lambda", Env, FnSigs); false -> nil end; false -> nil end; false -> nil end; false -> nil end end.

%% Format a compile-time call arity mismatch error matching legacy compiler wording.
xa_air_l_arity_err(Name, Lo, Hi, Argc) ->
    xa_air_err(("Arity mismatch: " ++ (Name ++ (" expects " ++ (case (Lo =:= Hi) of
    true -> (number_to_string(Lo) ++ case (Lo =:= 1) of
    true -> " argument";
    false -> " arguments"
end);
    false -> case (Hi < 0) of
        true -> ("at least " ++ (number_to_string(Lo) ++ case (Lo =:= 1) of
    true -> " argument";
    false -> " arguments"
end));
        false -> (number_to_string(Lo) ++ (" to " ++ (number_to_string(Hi) ++ " arguments")))
    end
end ++ (", got " ++ number_to_string(Argc))))))).

%% Validate arity and select the AIR-H lowering plan (tag + metadata) for a builtin or runtime primitive call.
xa_air_l_plan_builtin_opts(FnName, Argc, Args, Env, FnSigs, InTail, WantMv, PureCloOk) ->
    case ((FnName =:= "not") orelse (FnName =:= "null")) of
        true -> case (not (Argc =:= 1)) of
            true -> xa_air_l_arity_err(FnName, 1, 1, Argc);
            false -> xa_air_ok(['prim-null', [InTail, WantMv]])
        end;
        false -> case (not al_null(xa_air_l_pred_kind(FnName))) of
            true -> case (not (Argc =:= 1)) of
                true -> xa_air_l_arity_err(FnName, 1, 1, Argc);
                false -> xa_air_ok(['prim-is', [xa_air_l_pred_kind(FnName), InTail, WantMv]])
            end;
            false -> case (not al_null(xa_air_l_cmp_op(FnName))) of
                true -> case (not (Argc =:= 2)) of
                    true -> xa_air_l_arity_err(FnName, 2, 2, Argc);
                    false -> xa_air_ok(['val-cmp', [xa_air_l_cmp_op(FnName), InTail, WantMv]])
                end;
                false -> case (FnName =:= "+") of
                    true -> xa_air_ok(['prim-add', [InTail, WantMv]]);
                    false -> case (FnName =:= "-") of
                        true -> case (Argc =:= 0) of
                            true -> xa_air_l_arity_err(FnName, 1, -1, Argc);
                            false -> xa_air_ok(['prim-sub', [InTail, WantMv]])
                        end;
                        false -> case (FnName =:= "*") of
                            true -> xa_air_ok(['prim-mul', [InTail, WantMv]]);
                            false -> case (FnName =:= "/") of
                                true -> case (not (Argc =:= 2)) of
                                    true -> xa_air_l_arity_err(FnName, 2, 2, Argc);
                                    false -> xa_air_ok(['prim-div', [InTail, WantMv]])
                                end;
                                false -> case (FnName =:= "fx-") of
                                    true -> case ((Argc < 1) orelse (Argc > 2)) of
                                        true -> xa_air_l_arity_err(FnName, 1, 2, Argc);
                                        false -> xa_air_ok(['prim-fxsub', [InTail, WantMv]])
                                    end;
                                    false -> case (not al_null(xa_air_l_unary_h_op(FnName))) of
                                        true -> case (not (Argc =:= 1)) of
                                            true -> xa_air_l_arity_err(FnName, 1, 1, Argc);
                                            false -> xa_air_ok(['prim-h', [xa_air_l_unary_h_op(FnName), InTail, WantMv]])
                                        end;
                                        false -> case (not al_null(xa_air_l_compound_pair_ops(FnName))) of
                                            true -> case (not (Argc =:= 1)) of
                                                true -> xa_air_l_arity_err(FnName, 1, 1, Argc);
                                                false ->
                                                    Ops = xa_air_l_compound_pair_ops(FnName),
                                                    xa_air_ok(['prim-pair2', [al_car(Ops), al_cdr(Ops), InTail, WantMv]])
                                            end;
                                            false -> case (not al_null(xa_air_l_binary_h_op(FnName))) of
                                                true -> case (not (Argc =:= 2)) of
                                                    true -> xa_air_l_arity_err(FnName, 2, 2, Argc);
                                                    false -> xa_air_ok(['prim-h', [xa_air_l_binary_h_op(FnName), InTail, WantMv]])
                                                end;
                                                false -> case (not al_null(xa_air_l_ternary_h_op(FnName))) of
                                                    true -> case (not (Argc =:= 3)) of
                                                        true -> xa_air_l_arity_err(FnName, 3, 3, Argc);
                                                        false -> xa_air_ok(['prim-h', [xa_air_l_ternary_h_op(FnName), InTail, WantMv]])
                                                    end;
                                                    false -> case (FnName =:= "list") of
                                                        true -> xa_air_ok(['prim-list', [InTail, WantMv]]);
                                                        false -> case (FnName =:= "vec") of
                                                            true -> xa_air_ok(['prim-h', ["h.vec.new", InTail, WantMv]]);
                                                            false -> case ((FnName =:= "cat") orelse (FnName =:= "string-append")) of
                                                                true -> xa_air_ok(['prim-cat', [InTail, WantMv]]);
                                                                false -> case (FnName =:= "map") of
                                                                    true -> case (not (al_mod(Argc, 2) =:= 0)) of
                                                                        true -> xa_air_err("air-lower: map literal requires even number of args");
                                                                        false -> xa_air_ok(['prim-map', [InTail, WantMv]])
                                                                    end;
                                                                    false -> case ((FnName =:= "error") orelse (FnName =:= "__xa_contract_fail")) of
                                                                        true -> xa_air_ok(['prim-error', nil]);
                                                                        false -> case (not al_null(xa_air_l_rt_builtin(FnName))) of
                                                                            true -> Bi = xa_air_l_rt_builtin(FnName),
                                                                            Mn = al_nth(0, Bi),
                                                                            Mx = al_nth(1, Bi),
                                                                            Rtn = al_nth(2, Bi),
                                                                            Cap0 = al_nth(3, Bi),
                                                                            Cap = case ((Cap0 =:= "dyn") andalso (al_truthy(PureCloOk) orelse ((is_list(Args) andalso Args =/= []) andalso al_truthy(xa_air_l_direct_callee_p(al_car(Args), Env, FnSigs))))) of
                                                                                true -> nil;
                                                                                false -> Cap0
                                                                            end,
                                                                            case ((Argc < Mn) orelse ((Mx >= 0) andalso (Argc > Mx))) of
                                                                                true -> xa_air_l_arity_err(FnName, Mn, Mx, Argc);
                                                                                false -> case ((Rtn =:= "rt_b_funcall") andalso (al_wrap((Argc - 1)) > 1030)) of
                                                                                    true -> xa_air_err("Too many call arguments (max 1030)");
                                                                                    false -> xa_air_ok(['prim-call-rt', [Rtn, Cap, InTail, WantMv]])
                                                                                end
                                                                            end;
                                                                            false -> case al_null(xa_builtin_info(FnName)) of
                                                                                true -> xa_air_err(("Unbound variable: " ++ FnName));
                                                                                false -> xa_air_err(("air-lower: unknown function " ++ FnName))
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
            end
        end
    end.

%% Plan a builtin call with `pure-clo-ok` disabled.
xa_air_l_plan_builtin(FnName, Argc, Args, Env, FnSigs, InTail, WantMv) ->
    xa_air_l_plan_builtin_opts(FnName, Argc, Args, Env, FnSigs, InTail, WantMv, nil).

%% Resolve a symbol call following Lisp-1 precedence: `__xa_b_` aliases, lexical bindings (closure call),
%% user functions, then builtins.
xa_air_l_plan_call_opts(FnName, Argc, Args, Env, FnSigs, InTail, WantMv, PureCloOk) ->
    case al_truthy(xa_bi_alias_p(FnName)) of
        true -> xa_air_l_plan_builtin_opts(xa_bi_name(FnName), Argc, Args, Env, FnSigs, InTail, WantMv, PureCloOk);
        false -> case al_truthy(xa_sb_has_p(FnName, Env)) of
            true -> case (Argc > 1030) of
                true -> xa_air_err("Too many call arguments (max 1030)");
                false -> xa_air_ok(['call-clo-sym', [InTail, WantMv]])
            end;
            false -> case al_truthy(xa_sb_has_p(FnName, FnSigs)) of
                true -> Sig = xa_sb_get_val(FnName, FnSigs),
                Arity = al_nth(0, Sig),
                Retcnt = al_nth(1, Sig),
                Fcaps = al_nth(2, Sig),
                case (not (Argc =:= Arity)) of
                    true -> xa_air_l_arity_err(FnName, Arity, Arity, Argc);
                    false -> case (Argc > 1030) of
                        true -> xa_air_err("Too many call arguments (max 1030)");
                        false -> xa_air_ok(['call-fn', [FnName, Retcnt, Fcaps, InTail, WantMv, al_nth(3, Sig), al_nth(4, Sig)]])
                    end
                end;
                false -> xa_air_l_plan_builtin_opts(FnName, Argc, Args, Env, FnSigs, InTail, WantMv, PureCloOk)
            end
        end
    end.

%% Plan a symbol call with `pure-clo-ok` disabled.
xa_air_l_plan_call(FnName, Argc, Args, Env, FnSigs, InTail, WantMv) ->
    xa_air_l_plan_call_opts(FnName, Argc, Args, Env, FnSigs, InTail, WantMv, nil).

%% Lower one `->>` pipeline step by planning the step callee with the threaded value appended as its
%% final argument.
xa_air_l_eval_thread_step(Step, LastV, Env, InTail, WantMv, Kstk, St) ->
    Hd = case is_atom(Step) of
        true -> Step;
        false -> al_car(Step)
    end,
    ExplicitArgs = case is_atom(Step) of
        true -> nil;
        false -> al_cdr(Step)
    end,
    Argc = al_wrap((xa_list_len(ExplicitArgs) + 1)),
    case (not is_atom(Hd)) of
        true -> xa_air_l_eval_args_last([Hd | ExplicitArgs], [LastV], Env, 'call-clo', [InTail, WantMv], Kstk, St);
        false ->
            FnName = symbol_to_string(Hd),
            Pr = xa_air_l_plan_call_opts(FnName, Argc, ExplicitArgs, Env, xa_air_l_st_fnsigs(St), InTail, WantMv, xa_air_l_pure_clo_ok_p(St)),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> xa_air_l_cont([err, al_cdr(Pr)], Kstk, St);
                false ->
                    Plan = al_cdr(Pr),
                    Tag = al_nth(0, Plan),
                    Data = al_nth(1, Plan),
                    case (Tag =:= 'call-clo-sym') of
                        true -> xa_air_l_eval_args_last([Hd | ExplicitArgs], [LastV], Env, 'call-clo', Data, Kstk, St);
                        false -> xa_air_l_eval_args_last(ExplicitArgs, [LastV], Env, Tag, Data, Kstk, St)
                    end
            end
    end.

%% Push all elements of a list onto an iterative AST scan worklist, optionally pairing each with an extra
%% tag/context.
xa_air_l_push_list_items(Xs, ItemTag, Extra, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            xa_air_l_push_list_items(al_cdr(Xs), ItemTag, Extra, [case (ItemTag =:= nil orelse ItemTag =:= []) of
    true -> al_car(Xs);
    false -> [al_car(Xs), Extra]
end | Acc])
    end.

%% Queue all `cond` clause test and body forms onto the `__xa_setq` scanner worklist.
xa_air_l_push_cond_scan(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_cond_scan(al_cdr(Cls), Acc);
                false -> xa_air_l_push_cond_scan(al_cdr(Cls), xa_air_l_push_list_items(al_cdr(Cl), nil, nil, [al_car(Cl) | Acc]))
            end
    end.

%% Queue all `case` clause body forms onto the `__xa_setq` scanner worklist.
xa_air_l_push_case_scan(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_case_scan(al_cdr(Cls), Acc);
                false -> xa_air_l_push_case_scan(al_cdr(Cls), xa_air_l_push_list_items(al_cdr(Cl), nil, nil, Acc))
            end
    end.

%% Iteratively walk a function body (stopping at `quote` and nested `lambda`) to collect all variable
%% names targeted by `__xa_setq`.
xa_air_l_scan_setq_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xa_air_proper_list_p(E)))) of
                true -> xa_air_l_scan_setq_loop(Rem, Acc);
                false -> case (not is_atom(al_car(E))) of
                    true -> xa_air_l_scan_setq_loop(xa_air_l_push_list_items(E, nil, nil, Rem), Acc);
                    false -> Hn = symbol_to_string(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "lambda")) of
                        true -> xa_air_l_scan_setq_loop(Rem, Acc);
                        false -> case (Hn =:= "__xa_setq") of
                            true -> Nm = case ((is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args))) of
                                true -> symbol_to_string(al_car(Args));
                                false -> nil
                            end,
                            Nacc = case (Nm =:= nil orelse Nm =:= []) of
                                true -> Acc;
                                false -> xa_sb_put(Nm, true, Acc)
                            end,
                            Nstk = case al_pairp(al_cdr(Args)) of
                                true -> [al_nth(1, Args) | Rem];
                                false -> Rem
                            end,
                            xa_air_l_scan_setq_loop(Nstk, Nacc);
                            false -> case (Hn =:= "case") of
                                true -> Nstk_1 = case (is_list(Args) andalso Args =/= []) of
                                    true -> [al_car(Args) | xa_air_l_push_case_scan(al_cdr(Args), Rem)];
                                    false -> Rem
                                end,
                                xa_air_l_scan_setq_loop(Nstk_1, Acc);
                                false -> case (Hn =:= "cond") of
                                    true -> xa_air_l_scan_setq_loop(xa_air_l_push_cond_scan(Args, Rem), Acc);
                                    false -> xa_air_l_scan_setq_loop(xa_air_l_push_list_items(Args, nil, nil, Rem), Acc)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Pre-scan a function or lambda body for `__xa_setq` targets, returning a name set or nil when the body
%% is purely immutable.
xa_air_l_scan_setq_names(Body) ->
    Res = xa_air_l_scan_setq_loop(Body, #{}),
    case al_null(maps:keys(Res)) of
        true -> nil;
        false -> Res
    end.

%% Push every expression in a list onto a scope-aware AST worklist paired with the current bound-names set.
xa_air_l_push_bound_all(Xs, Bnd, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_l_push_bound_all(al_cdr(Xs), Bnd, [[al_car(Xs), Bnd] | Acc])
    end.

%% Queue `let`/`let*` RHS expressions with their active bound-name set and return the extended sequential
%% binding set.
xa_air_l_push_let_bnd(Bs, SeqP, Bnd, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [Bnd | Acc];
        false ->
            Bn = xa_air_l_let_bind_name(al_car(Bs)),
            case (Bn =:= nil orelse Bn =:= []) of
                true -> xa_air_l_push_let_bnd(al_cdr(Bs), SeqP, Bnd, Acc);
                false ->
                    S1 = [[al_nth(1, Bn), Bnd] | Acc],
                    Nb = case al_truthy(SeqP) of
                        true -> xa_sb_put(al_car(Bn), true, Bnd);
                        false -> Bnd
                    end,
                    xa_air_l_push_let_bnd(al_cdr(Bs), SeqP, Nb, S1)
            end
    end.

%% Queue `cond` clause test and body forms paired with the current lexical bound-name set.
xa_air_l_push_cond_bnd(Cls, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_cond_bnd(al_cdr(Cls), Bnd, Acc);
                false -> xa_air_l_push_cond_bnd(al_cdr(Cls), Bnd, xa_air_l_push_bound_all(al_cdr(Cl), Bnd, [[al_car(Cl), Bnd] | Acc]))
            end
    end.

%% Queue `case` clause body forms paired with the current lexical bound-name set.
xa_air_l_push_case_bnd(Cls, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_l_push_case_bnd(al_cdr(Cls), Bnd, Acc);
                false -> xa_air_l_push_case_bnd(al_cdr(Cls), Bnd, xa_air_l_push_bound_all(al_cdr(Cl), Bnd, Acc))
            end
    end.

%% Walk expressions tracking lexical shadowing to find outer mutable-variable keys written by `__xa_setq`.
xa_air_l_collect_mkeys_loop(Stk, Env, Seen, AccRev) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(AccRev);
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_nth(0, It),
            Bnd = al_nth(1, It),
            case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xa_air_proper_list_p(E)))) of
                true -> xa_air_l_collect_mkeys_loop(Rem, Env, Seen, AccRev);
                false -> case (not is_atom(al_car(E))) of
                    true -> xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(E, Bnd, Rem), Env, Seen, AccRev);
                    false -> Hn = symbol_to_string(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "lambda")) of
                        true -> xa_air_l_collect_mkeys_loop(Rem, Env, Seen, AccRev);
                        false -> case (Hn =:= "__xa_setq") of
                            true -> Nm = case ((is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args))) of
                                true -> symbol_to_string(al_car(Args));
                                false -> nil
                            end,
                            Vh = case ((not (Nm =:= nil orelse Nm =:= [])) andalso al_null(xa_sb_has_p(Nm, Bnd))) of
                                true -> xa_sb_get_val(Nm, Env);
                                false -> nil
                            end,
                            Mkey = case ((is_list(Vh) andalso Vh =/= []) andalso (al_car(Vh) =:= mut)) of
                                true -> al_nth(1, Vh);
                                false -> nil
                            end,
                            AddP = ((not (Mkey =:= nil orelse Mkey =:= [])) andalso al_null(xa_sb_has_p(Mkey, Seen))),
                            Nseen = case al_truthy(AddP) of
                                true -> xa_sb_put(Mkey, true, Seen);
                                false -> Seen
                            end,
                            Nacc = case al_truthy(AddP) of
                                true -> [Mkey | AccRev];
                                false -> AccRev
                            end,
                            Nstk = case al_pairp(al_cdr(Args)) of
                                true -> [[al_nth(1, Args), Bnd] | Rem];
                                false -> Rem
                            end,
                            xa_air_l_collect_mkeys_loop(Nstk, Env, Nseen, Nacc);
                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                    true -> xa_air_l_collect_mkeys_loop(Rem, Env, Seen, AccRev);
                                    false ->
                                        SeqP = (Hn =:= "let*"),
                                        Pr = xa_air_l_push_let_bnd(al_car(Args), SeqP, Bnd, Rem),
                                        Nbnd = case al_truthy(SeqP) of
                                            true -> al_car(Pr);
                                            false -> xa_air_l_bind_let_names(al_car(Args), Bnd)
                                        end,
                                        xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(al_cdr(Args), Nbnd, al_cdr(Pr)), Env, Seen, AccRev)
                                end;
                                false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                    true -> case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args)) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                        true -> xa_air_l_collect_mkeys_loop(Rem, Env, Seen, AccRev);
                                        false ->
                                            Nbnd_1 = xa_air_l_bind_sym_names(al_car(Args), Bnd),
                                            S1 = [[al_nth(1, Args), Bnd] | Rem],
                                            xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(al_cdr(al_cdr(Args)), Nbnd_1, S1), Env, Seen, AccRev)
                                    end;
                                    false -> case (Hn =:= "case") of
                                        true -> Nstk_1 = case (is_list(Args) andalso Args =/= []) of
                                            true -> [[al_car(Args), Bnd] | xa_air_l_push_case_bnd(al_cdr(Args), Bnd, Rem)];
                                            false -> Rem
                                        end,
                                        xa_air_l_collect_mkeys_loop(Nstk_1, Env, Seen, AccRev);
                                        false -> case (Hn =:= "cond") of
                                            true -> xa_air_l_collect_mkeys_loop(xa_air_l_push_cond_bnd(Args, Bnd, Rem), Env, Seen, AccRev);
                                            false -> xa_air_l_collect_mkeys_loop(xa_air_l_push_bound_all(Args, Bnd, Rem), Env, Seen, AccRev)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Deduplicate and append mutable-variable keys while preserving first-seen order.
xa_air_l_union_mkeys_loop(Xs, Seen, AccRev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(AccRev);
        false ->
            K = al_car(Xs),
            case al_truthy(xa_sb_has_p(K, Seen)) of
                true -> xa_air_l_union_mkeys_loop(al_cdr(Xs), Seen, AccRev);
                false -> xa_air_l_union_mkeys_loop(al_cdr(Xs), xa_sb_put(K, true, Seen), [K | AccRev])
            end
    end.

%% Collect the ordered union of outer mutable-variable keys and any keys mutated within a list of expressions.
xa_air_l_collect_setq_mkeys(Exprs, Env, OuterMkeys) ->
    InitStk = xa_air_l_push_bound_all(Exprs, #{}, nil),
    Found = xa_air_l_collect_mkeys_loop(InitStk, Env, #{}, nil),
    xa_air_l_union_mkeys_loop(Found, #{}, lists:reverse(xa_air_l_union_mkeys_loop(OuterMkeys, #{}, nil))).

%% Queue `->>` step symbols and subexpressions paired with the current lexical bound-name set for
%% free-variable analysis.
xa_air_l_push_thread_bnd(Steps, Bnd, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Acc;
        false ->
            S = al_car(Steps),
            S1 = case is_atom(S) of
                true -> [[S, Bnd] | Acc];
                false -> case ((is_list(S) andalso S =/= []) andalso al_truthy(xa_air_proper_list_p(S))) of
                    true -> xa_air_l_push_bound_all(S, Bnd, Acc);
                    false -> Acc
                end
            end,
            xa_air_l_push_thread_bnd(al_cdr(Steps), Bnd, S1)
    end.

%% Compute the ordered list of captured `(name . outer-ssa)` free variables referenced inside a `lambda` body.
xa_air_l_free_vars_loop(Stk, Env, St, Seen, AccRev) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(AccRev);
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_nth(0, It),
            Bnd = al_nth(1, It),
            case is_atom(E) of
                true -> Nm = symbol_to_string(E),
                case ((not al_truthy(xa_bi_alias_p(Nm))) andalso al_null(xa_sb_has_p(Nm, Bnd)) andalso al_null(xa_sb_has_p(Nm, Seen))) of
                    true ->
                        Ev = xa_sb_get_val(Nm, Env),
                        case (not (Ev =:= nil orelse Ev =:= [])) of
                            true ->
                                Ssa = xa_air_l_lookup_var(Ev, St),
                                xa_air_l_free_vars_loop(Rem, Env, St, xa_sb_put(Nm, true, Seen), [[Nm | Ssa] | AccRev]);
                            false -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev)
                        end;
                    false -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev)
                end;
                false -> case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xa_air_proper_list_p(E)))) of
                    true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                    false -> case (not is_atom(al_car(E))) of
                        true -> xa_air_l_free_vars_loop(xa_air_l_push_bound_all(E, Bnd, Rem), Env, St, Seen, AccRev);
                        false -> Hn = symbol_to_string(al_car(E)),
                        Args = al_cdr(E),
                        case (Hn =:= "quote") of
                            true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                            false -> case (Hn =:= "lambda") of
                                true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                    true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                                    false ->
                                        Pr = xa_air_l_parse_params_full(al_car(Args)),
                                        case al_truthy(xa_air_err_p(Pr)) of
                                            true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                                            false ->
                                                Rns = al_nth(2, al_cdr(Pr)),
                                                Nbnd = xa_air_l_seed_param_names_set(Rns, Bnd),
                                                xa_air_l_free_vars_loop(xa_air_l_push_bound_all(al_cdr(Args), Nbnd, Rem), Env, St, Seen, AccRev)
                                        end
                                end;
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                    true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                        true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                                        false ->
                                            SeqP = (Hn =:= "let*"),
                                            Pr_1 = xa_air_l_push_let_bnd(al_car(Args), SeqP, Bnd, Rem),
                                            Nbnd_1 = case al_truthy(SeqP) of
                                                true -> al_car(Pr_1);
                                                false -> xa_air_l_bind_let_names(al_car(Args), Bnd)
                                            end,
                                            xa_air_l_free_vars_loop(xa_air_l_push_bound_all(al_cdr(Args), Nbnd_1, al_cdr(Pr_1)), Env, St, Seen, AccRev)
                                    end;
                                    false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                        true -> case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args)) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                            true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                                            false ->
                                                Nbnd_2 = xa_air_l_bind_sym_names(al_car(Args), Bnd),
                                                S1 = [[al_nth(1, Args), Bnd] | Rem],
                                                xa_air_l_free_vars_loop(xa_air_l_push_bound_all(al_cdr(al_cdr(Args)), Nbnd_2, S1), Env, St, Seen, AccRev)
                                        end;
                                        false -> case (Hn =:= "case") of
                                            true -> Nstk = case (is_list(Args) andalso Args =/= []) of
                                                true -> [[al_car(Args), Bnd] | xa_air_l_push_case_bnd(al_cdr(Args), Bnd, Rem)];
                                                false -> Rem
                                            end,
                                            xa_air_l_free_vars_loop(Nstk, Env, St, Seen, AccRev);
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_air_l_free_vars_loop(xa_air_l_push_cond_bnd(Args, Bnd, Rem), Env, St, Seen, AccRev);
                                                false -> case (Hn =:= "->>") of
                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                        true -> xa_air_l_free_vars_loop(Rem, Env, St, Seen, AccRev);
                                                        false -> xa_air_l_free_vars_loop([[al_car(Args), Bnd] | xa_air_l_push_thread_bnd(al_cdr(Args), Bnd, Rem)], Env, St, Seen, AccRev)
                                                    end;
                                                    false -> case (al_truthy(xa_air_l_special_form_p(Hn)) orelse al_truthy(xa_bi_alias_p(Hn))) of
                                                        true -> xa_air_l_free_vars_loop(xa_air_l_push_bound_all(Args, Bnd, Rem), Env, St, Seen, AccRev);
                                                        false -> xa_air_l_free_vars_loop(xa_air_l_push_bound_all(E, Bnd, Rem), Env, St, Seen, AccRev)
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

%% Seed a function or lambda entry environment from parameters, allocating mutable slots for any
%% parameter mutated by `__xa_setq`.
xa_air_l_seed_param_env_mut(Params, RawPnames, Env, Used, St) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env, Used, St];
        false ->
            SsaNm = al_nth(0, al_car(Params)),
            RawNm = case (is_list(RawPnames) andalso RawPnames =/= []) of
                true -> al_car(RawPnames);
                false -> SsaNm
            end,
            Br = xa_air_l_bind_lex(RawNm, SsaNm, Env, St),
            xa_air_l_seed_param_env_mut(al_cdr(Params), case (is_list(RawPnames) andalso RawPnames =/= []) of
    true -> al_cdr(RawPnames);
    false -> nil
end, al_car(Br), xa_sb_put(SsaNm, true, Used), al_cdr(Br))
    end.

%% Bind post-guard `body_0` SSA block parameters back to source parameter names, creating mutable slots
%% where needed.
xa_air_l_bind_body_params_mut(RawPnames, Bnames, Env, BparamsAcc, St) ->
    case (RawPnames =:= nil orelse RawPnames =:= []) of
        true -> [Env, lists:reverse(BparamsAcc), St];
        false ->
            RawNm = al_car(RawPnames),
            Bnm = al_car(Bnames),
            Br = xa_air_l_bind_lex(RawNm, Bnm, Env, St),
            xa_air_l_bind_body_params_mut(al_cdr(RawPnames), al_cdr(Bnames), al_car(Br), [[Bnm, "val", nil] | BparamsAcc], al_cdr(Br))
    end.

%% Emit `l.load` instructions at offsets `36 + 8*i` from `l.clo.self` to unpack captured closure
%% variables into the lambda entry environment.
xa_air_l_emit_lam_caps_loop(Caps, SelfClo, Idx, Env, St) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> [Env | St];
        false ->
            OrigNm = al_car(al_car(Caps)),
            Off = al_wrap((36 + al_wrap((8 * Idx)))),
            Lr = xa_air_l_emit1("cap", "val", "l.load", [['imm-type', "val"], [var, SelfClo], ['imm-i', Off]], St),
            Br = xa_air_l_bind_lex(OrigNm, al_car(Lr), Env, al_cdr(Lr)),
            xa_air_l_emit_lam_caps_loop(al_cdr(Caps), SelfClo, al_wrap((Idx + 1)), al_car(Br), al_cdr(Br))
    end.

%% Mint a unique lifted lambda function name `__air_lam_<root>_<id>` avoiding collisions with existing signatures.
xa_air_l_fresh_lam_name(RootFn, LamId, FnSigs) ->
    Cand = xa_cat4("__air_lam_", RootFn, "_", number_to_string(LamId)),
    case al_null(xa_sb_has_p(Cand, FnSigs)) of
        true -> [Cand | al_wrap((LamId + 1))];
        false -> xa_air_l_fresh_lam_name(RootFn, al_wrap((LamId + 1)), FnSigs)
    end.

%% Extract `(var <ssa>)` operands for captured outer values to pass into `h.clo.new`.
xa_air_l_cap_vars_loop(Caps, Acc) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_cap_vars_loop(al_cdr(Caps), [[var, al_cdr(al_car(Caps))] | Acc])
    end.

%% Lambda-lift an anonymous `(lambda params body...)` into a top-level AIR function, record it in module
%% state, and emit `h.clo.new` with its captures.
xa_air_l_lower_lambda(Pforms, Body0, Env, St) ->
    case (not al_truthy(xa_air_proper_list_p(Pforms))) of
        true -> [xa_air_err("air-lower: lambda params must be proper list") | St];
        false ->
            Pr = xa_air_l_parse_params_full(Pforms),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> [Pr | St];
                false ->
                    Pinfo = al_cdr(Pr),
                    Params = al_nth(0, Pinfo),
                    Pguards = al_nth(1, Pinfo),
                    RawPnames = al_nth(2, Pinfo),
                    Body = xa_air_l_strip_contracts(Body0),
                    case (xa_list_len(Params) > 1030) of
                        true -> [xa_air_err("air-lower: Too many call arguments (max 1030)") | St];
                        false -> case (Body =:= nil orelse Body =:= []) of
                            true -> [xa_air_err("air-lower: empty lambda body") | St];
                            false -> Bnd0 = xa_air_l_seed_param_names_set(RawPnames, #{}),
                            Caps = xa_air_l_free_vars_loop(xa_air_l_push_bound_all(Body, Bnd0, nil), Env, St, #{}, nil),
                            FnSigs0 = xa_air_l_st_fnsigs(St),
                            Root0 = begin
                                Rf = xa_air_l_st_rootfn(St),
                                case (is_list(Rf) andalso (al_len(Rf) > 0)) of
                                    true -> Rf;
                                    false ->
                                        Cf = xa_air_l_st_fn(St),
                                        case is_list(Cf) of
                                            true -> Cf;
                                            false -> "fn"
                                        end
                                end
                            end,
                            Lnr = xa_air_l_fresh_lam_name(Root0, xa_air_l_st_lamid(St), FnSigs0),
                            LamName = al_car(Lnr),
                            NlamId = al_cdr(Lnr),
                            Retcnt = xa_air_l_infer_fn_retcnt(Body, xa_append_fast(RawPnames, Caps), xa_air_l_fnsigs_to_retmap(FnSigs0)),
                            case (Retcnt > 8) of
                                true -> [xa_air_err("values: more than 8 return values not supported") | St];
                                false ->
                                    HasPguards = xa_air_l_has_nonnil_p(Pguards),
                                    SelfTgt = case al_truthy(HasPguards) of
                                        true -> "body_0";
                                        false -> "entry"
                                    end,
                                    Sq = xa_air_l_scan_setq_names(Body),
                                    Eu = xa_air_l_seed_param_env(Params, #{}, #{}),
                                    Used0 = al_cdr(Eu),
                                    StLam1 = xa_air_l_st_mk_lam(St, LamName, xa_list_len(Params), Retcnt, FnSigs0, SelfTgt, case al_truthy(HasPguards) of
    true -> Pguards;
    false -> nil
end, NlamId, Sq, Root0, Used0),
                                    StEnt0 = xa_air_l_open_blk("entry", Params, nil, StLam1),
                                    CapRes = case (Caps =:= nil orelse Caps =:= []) of
                                        true -> [#{} | StEnt0];
                                        false ->
                                            Scr = xa_air_l_emit1("sclo", "val", "l.clo.self", nil, StEnt0),
                                            xa_air_l_emit_lam_caps_loop(Caps, al_car(Scr), 0, #{}, al_cdr(Scr))
                                    end,
                                    Env1 = al_car(CapRes),
                                    StEnt1 = al_cdr(CapRes),
                                    Prep = case (not al_truthy(HasPguards)) of
                                        true ->
                                            Se = xa_air_l_seed_param_env_mut(Params, RawPnames, Env1, Used0, StEnt1),
                                            [al_nth(0, Se) | al_nth(2, Se)];
                                        false ->
                                            Gr = xa_air_l_emit_param_guards_loop(Params, Pguards, StEnt1, nil),
                                            Gvars = al_car(Gr),
                                            St1 = xa_air_l_close_blk(xa_air_l_jump_term("body_0", Gvars, al_cdr(Gr)), al_cdr(Gr)),
                                            Bvr = xa_air_l_fresh_vals_loop("bp_", xa_list_len(Params), St1, nil),
                                            Bpnames = al_car(Bvr),
                                            BpSpecs = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Bpnames, nil), nil),
                                            St2 = xa_air_l_open_blk_mut("body_0", BpSpecs, nil, al_cdr(Bvr)),
                                            Bb = xa_air_l_bind_body_params_mut(RawPnames, Bpnames, Env1, nil, St2),
                                            [al_nth(0, Bb) | al_nth(2, Bb)]
                                    end,
                                    Res = xa_air_l_eval_seq(Body, al_car(Prep), true, xa_air_l_retcnt_capacity(Retcnt), nil, al_cdr(Prep)),
                                    Vres = al_car(Res),
                                    StEnd = al_cdr(Res),
                                    case (al_car(Vres) =:= err) of
                                        true -> [xa_air_err(al_nth(1, Vres)) | St];
                                        false ->
                                            RawBlks = lists:reverse(xa_air_l_st_fblks(StEnd)),
                                            Bi = xa_air_l_build_blks_loop(RawBlks, 0, xa_air_l_st_loophdr(StEnd), SelfTgt, nil, #{}, nil, 0, #{}),
                                            Rets = xa_air_l_n_vals(xa_air_l_retcnt_capacity(Retcnt), nil),
                                            LamCaps = xa_air_l_st_rcaps(StEnd),
                                            LamFn = xa_air_mk_fn(LamName, Params, Rets, 0, LamCaps, xa_air_list_to_vec(al_nth(0, Bi)), al_nth(1, Bi), al_nth(2, Bi), al_nth(3, Bi), case (Retcnt < 0) of
    true -> ["var-results"];
    false -> nil
end),
                                            FnSigs1 = xa_sb_put(LamName, [xa_list_len(Params), Retcnt, LamCaps], xa_air_l_st_fnsigs(StEnd)),
                                            Nlifted = [LamFn | xa_air_l_st_lifted(StEnd)],
                                            StBack = xa_air_l_st_restore_lam(St, StEnd, FnSigs1, Nlifted),
                                            Cattrs = xa_air_l_caps_attrs(LamCaps),
                                            StCap = xa_air_l_st_add_cap(StBack, LamCaps),
                                            CloArgs = [['imm-sym', LamName] | xa_air_l_cap_vars_loop(Caps, nil)],
                                            Cr = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", CloArgs, Cattrs, StCap),
                                            [xa_air_ok(al_car(Cr)) | al_cdr(Cr)]
                                    end
                            end
                        end
                    end
            end
    end.

%% Emit inline tag-5/subtag-216 type guards (trapping with `type` on failure) and `l.load` f64 unboxes
%% for raw-f64-struct constructor fields.
xa_air_l_unbox_f64_loop(Vnames, St, Acc) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> [lists:reverse(Acc) | St];
        false ->
            V = al_car(Vnames),
            Wr = xa_air_l_emit1("fw", "i64", "l.val.bits", [[var, V]], St),
            Tgr = xa_air_l_emit1("ftg", "i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            Is5 = xa_air_l_emit1("f5_", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
            B5 = xa_air_l_fresh_blk("rf5_", al_cdr(Is5)),
            B216 = xa_air_l_fresh_blk("rfu_", al_cdr(B5)),
            Btrp = xa_air_l_fresh_blk("rft_", al_cdr(B216)),
            St1 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Is5)], ['blk-ref', al_car(B5), nil], ['blk-ref', al_car(Btrp), nil]], nil, nil), al_cdr(Btrp)),
            St2 = xa_air_l_open_blk(al_car(B5), nil, nil, St1),
            Hdrr = xa_air_l_emit1("fhdr", "i64", "l.load", [['imm-type', "i64"], [var, V], ['imm-i', -5]], St2),
            Subr = xa_air_l_emit1("fsub", "i64", "l.and", [[var, al_car(Hdrr)], ['imm-i', 248]], al_cdr(Hdrr)),
            Okf = xa_air_l_emit1("ff", "b1", "l.eq", [[var, al_car(Subr)], ['imm-i', 216]], al_cdr(Subr)),
            St3 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Okf)], ['blk-ref', al_car(B216), nil], ['blk-ref', al_car(Btrp), nil]], nil, nil), al_cdr(Okf)),
            St4 = xa_air_l_open_blk(al_car(Btrp), nil, ["cold"], St3),
            St5 = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "type"]], nil, nil), St4),
            St6 = xa_air_l_open_blk(al_car(B216), nil, nil, St5),
            Ur = xa_air_l_emit1("fu", "f64", "l.load", [['imm-type', "f64"], [var, V], ['imm-i', 3]], St6),
            xa_air_l_unbox_f64_loop(al_cdr(Vnames), al_cdr(Ur), [al_car(Ur) | Acc])
    end.

%% Store unboxed `f64` or `i64` field values sequentially at byte offsets `16 + 8*i` of a freshly
%% allocated raw struct.
xa_air_l_store_raw_fields(Mty, P, Uvars, Idx, St) ->
    case (Uvars =:= nil orelse Uvars =:= []) of
        true -> St;
        false ->
            St1 = xa_air_l_emit_0("l.store", [['imm-type', Mty], [var, P], ['imm-i', al_wrap((16 + al_wrap((Idx * 8))))], [var, al_car(Uvars)]], St),
            xa_air_l_store_raw_fields(Mty, P, al_cdr(Uvars), al_wrap((Idx + 1)), St1)
    end.

%% Strip an outer `(quote sym)` wrapper from a raw-struct tag argument if present.
xa_air_l_unwrap_tag_sym(TagQ) ->
    case ((is_list(TagQ) andalso TagQ =/= []) andalso al_truthy(xa_air_proper_list_p(TagQ)) andalso al_truthy(xa_air_l_sym_eq(al_car(TagQ), "quote")) andalso al_pairp(al_cdr(TagQ))) of
        true -> al_nth(1, TagQ);
        false -> TagQ
    end.

%% Lower `__xa_raw_f64_struct`: unbox f64 fields, allocate a subtag-120 object, store its tag and unboxed
%% fields, and tag as pointer 5.
xa_air_l_emit_raw_f64_struct(TagQ, Vnames, St) ->
    Ur = xa_air_l_unbox_f64_loop(Vnames, St, nil),
    Uvars = al_car(Ur),
    St1 = al_cdr(Ur),
    Tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(TagQ), St1),
    TagV = al_car(Tr),
    St2 = al_cdr(Tr),
    K = xa_list_len(Uvars),
    Totb = al_wrap((16 + al_wrap((K * 8)))),
    Hdr = al_wrap((al_wrap((Totb * 256)) + 120)),
    Pr = xa_air_l_emit1("rs", "ptr", "l.alloc", [['imm-i', Totb], ['imm-i', Hdr]], St2),
    P = al_car(Pr),
    _Th1 = xa_air_l_emit_0("l.store", [['imm-type', "val"], [var, P], ['imm-i', 8], [var, TagV]], al_cdr(Pr)),
    _Th2 = xa_air_l_store_raw_fields("f64", P, Uvars, 0, _Th1),
    xa_air_l_emit1("rfs", "val", "l.tag", [[var, P], ['imm-i', 5]], _Th2).

%% Emit inline fixnum-shift fast paths plus bignum `rt_val_to_raw_i64` / `trap i64` slow paths to unbox
%% raw-i64-struct fields.
xa_air_l_unbox_i64_loop(Vnames, St, Acc) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> [lists:reverse(Acc) | St];
        false ->
            V = al_car(Vnames),
            Wr = xa_air_l_emit1("iw", "i64", "l.val.bits", [[var, V]], St),
            W = al_car(Wr),
            Tgr = xa_air_l_emit1("itg", "i64", "l.and", [[var, W], ['imm-i', 7]], al_cdr(Wr)),
            Isf = xa_air_l_emit1("ifx", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 0]], al_cdr(Tgr)),
            Bf = xa_air_l_fresh_blk("rif_", al_cdr(Isf)),
            Bs = xa_air_l_fresh_blk("ris_", al_cdr(Bf)),
            Bd = xa_air_l_fresh_blk("rid_", al_cdr(Bs)),
            Bt = xa_air_l_fresh_blk("rit_", al_cdr(Bd)),
            Bb = xa_air_l_fresh_blk("rib_", al_cdr(Bt)),
            St1 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Isf)], ['blk-ref', al_car(Bf), nil], ['blk-ref', al_car(Bs), nil]], nil, nil), al_cdr(Bb)),
            St2 = xa_air_l_open_blk(al_car(Bf), nil, nil, St1),
            Rfr = xa_air_l_emit1("irf", "i64", "l.sar", [[var, W], ['imm-i', 3]], St2),
            St3 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bd), [[var, al_car(Rfr)]]]], nil, nil), al_cdr(Rfr)),
            St4 = xa_air_l_open_blk(al_car(Bs), nil, ["cold"], St3),
            Is6 = xa_air_l_emit1("ib6", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 6]], St4),
            St4a = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Is6)], ['blk-ref', al_car(Bb), nil], ['blk-ref', al_car(Bt), nil]], nil, nil), al_cdr(Is6)),
            St4b = xa_air_l_open_blk(al_car(Bt), nil, ["cold"], St4a),
            St4c = xa_air_l_close_blk(xa_air_mk_term("trap", [['imm-sym', "i64"], [var, V]], nil, nil), St4b),
            St4d = xa_air_l_open_blk(al_car(Bb), nil, ["cold"], St4c),
            Rsr = xa_air_l_emit1("irs", "i64", "call.rt", [['imm-sym', "rt_val_to_raw_i64"], [var, V]], St4d),
            St5 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bd), [[var, al_car(Rsr)]]]], nil, nil), al_cdr(Rsr)),
            Rvr = xa_air_l_fresh_val("iru_", St5),
            St6 = xa_air_l_open_blk(al_car(Bd), [[al_car(Rvr), "i64", nil]], nil, al_cdr(Rvr)),
            xa_air_l_unbox_i64_loop(al_cdr(Vnames), St6, [al_car(Rvr) | Acc])
    end.

%% Lower `__xa_raw_i64_struct`: unbox i64 fields, allocate a subtag-152 object, store its tag and unboxed
%% fields, and tag as pointer 5.
xa_air_l_emit_raw_i64_struct(TagQ, Vnames, St) ->
    Ur = xa_air_l_unbox_i64_loop(Vnames, St, nil),
    Rvars = al_car(Ur),
    St1 = al_cdr(Ur),
    Tr = xa_air_l_quote_eval(xa_air_l_unwrap_tag_sym(TagQ), St1),
    TagV = al_car(Tr),
    St2 = al_cdr(Tr),
    K = xa_list_len(Rvars),
    Totb = al_wrap((16 + al_wrap((K * 8)))),
    Hdr = al_wrap((al_wrap((Totb * 256)) + 152)),
    Pr = xa_air_l_emit1("rs", "ptr", "l.alloc", [['imm-i', Totb], ['imm-i', Hdr]], St2),
    P = al_car(Pr),
    _Th1 = xa_air_l_emit_0("l.store", [['imm-type', "val"], [var, P], ['imm-i', 8], [var, TagV]], al_cdr(Pr)),
    _Th2 = xa_air_l_store_raw_fields("i64", P, Rvars, 0, _Th1),
    xa_air_l_emit1("ris", "val", "l.tag", [[var, P], ['imm-i', 5]], _Th2).

%% Lower constant-index `__xa_raw_{f64,i64}_ref`: check tag/subtag/size, load and box the raw field (with
%% overflow-to-bignum for i64), or fall back to `rt_b_vec_ref`.
xa_air_l_emit_raw_checked_ref(Sub, ObjV, Ci, St) ->
    Reqb = al_wrap((16 + al_wrap((Ci * 8)))),
    Off = al_wrap((11 + al_wrap((al_wrap((Ci - 1)) * 8)))),
    Wr = xa_air_l_emit1("rw", "i64", "l.val.bits", [[var, ObjV]], St),
    Tgr = xa_air_l_emit1("rtg", "i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
    Is5 = xa_air_l_emit1("r5_", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
    Bh = xa_air_l_fresh_blk("rsh_", al_cdr(Is5)),
    Bl = xa_air_l_fresh_blk("rsl_", al_cdr(Bh)),
    Bf = xa_air_l_fresh_blk("rsf_", al_cdr(Bl)),
    Bs = xa_air_l_fresh_blk("rss_", al_cdr(Bf)),
    Bj = xa_air_l_fresh_blk("rsj_", al_cdr(Bs)),
    St1 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Is5)], ['blk-ref', al_car(Bh), nil], ['blk-ref', al_car(Bs), nil]], nil, nil), al_cdr(Bj)),
    St2 = xa_air_l_open_blk(al_car(Bh), nil, nil, St1),
    Hdrr = xa_air_l_emit1("rhdr", "i64", "l.load", [['imm-type', "i64"], [var, ObjV], ['imm-i', -5]], St2),
    Hdr = al_car(Hdrr),
    Subr = xa_air_l_emit1("rsub", "i64", "l.and", [[var, Hdr], ['imm-i', 248]], al_cdr(Hdrr)),
    Iss = xa_air_l_emit1("rsb", "b1", "l.eq", [[var, al_car(Subr)], ['imm-i', Sub]], al_cdr(Subr)),
    St3 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Iss)], ['blk-ref', al_car(Bl), nil], ['blk-ref', al_car(Bs), nil]], nil, nil), al_cdr(Iss)),
    St4 = xa_air_l_open_blk(al_car(Bl), nil, nil, St3),
    Szr = xa_air_l_emit1("rsz", "i64", "l.shr", [[var, Hdr], ['imm-i', 8]], St4),
    Szok = xa_air_l_emit1("rlen", "b1", "l.uge", [[var, al_car(Szr)], ['imm-i', Reqb]], al_cdr(Szr)),
    St5 = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Szok)], ['blk-ref', al_car(Bf), nil], ['blk-ref', al_car(Bs), nil]], nil, nil), al_cdr(Szok)),
    St6 = xa_air_l_open_blk(al_car(Bf), nil, nil, St5),
    St7 = case (Sub =:= 120) of
        true ->
            Fvr = xa_air_l_emit1("rfv", "f64", "l.load", [['imm-type', "f64"], [var, ObjV], ['imm-i', Off]], St6),
            Bpr = xa_air_l_emit1("fbp", "ptr", "l.alloc", [['imm-i', 16], ['imm-i', 4312]], al_cdr(Fvr)),
            St6a = xa_air_l_emit_0("l.store", [['imm-type', "f64"], [var, al_car(Bpr)], ['imm-i', 8], [var, al_car(Fvr)]], al_cdr(Bpr)),
            Bxr = xa_air_l_emit1("fbx", "val", "l.tag", [[var, al_car(Bpr)], ['imm-i', 5]], St6a),
            xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bj), [[var, al_car(Bxr)]]]], nil, nil), al_cdr(Bxr));
        false ->
            Rvr = xa_air_l_emit1("rrv", "i64", "l.load", [['imm-type', "i64"], [var, ObjV], ['imm-i', Off]], St6),
            Rv = al_car(Rvr),
            Shr = xa_air_l_fresh_val("rsh_", al_cdr(Rvr)),
            Ovfr = xa_air_l_fresh_val("rov_", al_cdr(Shr)),
            St6a_1 = xa_air_l_emit_inst(xa_air_mk_inst([[al_car(Shr), "i64"], [al_car(Ovfr), "b1"]], "l.mul.ovf", [[var, Rv], ['imm-i', 8]], nil, nil, nil), al_cdr(Ovfr)),
            Bo = xa_air_l_fresh_blk("rso_", St6a_1),
            Bv = xa_air_l_fresh_blk("rsv_", al_cdr(Bo)),
            St6b = xa_air_l_close_blk(xa_air_mk_term("br", [[var, al_car(Ovfr)], ['blk-ref', al_car(Bv), nil], ['blk-ref', al_car(Bo), nil]], nil, nil), al_cdr(Bv)),
            St6c = xa_air_l_open_blk(al_car(Bo), nil, nil, St6b),
            Fwr = xa_air_l_emit1("rfx", "val", "l.fix.word", [[var, al_car(Shr)]], St6c),
            St6d = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bj), [[var, al_car(Fwr)]]]], nil, nil), al_cdr(Fwr)),
            St6e = xa_air_l_open_blk(al_car(Bv), nil, ["cold"], St6d),
            Bvr = xa_air_l_emit1("rbg", "val", "call.rt", [['imm-sym', "rt_i64_to_val"], [var, Rv]], St6e),
            xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bj), [[var, al_car(Bvr)]]]], nil, nil), al_cdr(Bvr))
    end,
    St8 = xa_air_l_open_blk(al_car(Bs), nil, ["cold"], St7),
    Cir = xa_air_l_emit_int(Ci, St8),
    Svr = xa_air_l_emit1("rsv", "val", "call.rt", [['imm-sym', "rt_b_vec_ref"], [var, ObjV], [var, al_car(Cir)]], al_cdr(Cir)),
    St9 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', al_car(Bj), [[var, al_car(Svr)]]]], nil, nil), al_cdr(Svr)),
    Resr = xa_air_l_fresh_val("rr_", St9),
    St10 = xa_air_l_open_blk(al_car(Bj), [[al_car(Resr), "val", nil]], nil, al_cdr(Resr)),
    [al_car(Resr) | St10].

%% Return true when every byte of `s` from index `i` through `n - 1` is 7-bit ASCII (< 128).
xa_air_l_symcase_ascii_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) >= 128) of
            true -> nil;
            false -> xa_air_l_symcase_ascii_p(S, al_wrap((I + 1)), N)
        end
    end.

%% Sample one discriminating byte from a symbol name (`>= 0` fixed offset, `-1` last, `-2` mid, `<= -100` clamped).
xa_air_l_symcase_byte_at(S, Sel) ->
    case (Sel >= 0) of
        true -> al_at(S, Sel);
        false -> case (Sel =:= -1) of
            true -> al_at(S, al_wrap((al_len(S) - 1)));
            false -> case (Sel =< -100) of
                true -> K = al_wrap((-100 - Sel)),
                Lst = al_wrap((al_len(S) - 1)),
                al_at(S, case (K < Lst) of
    true -> K;
    false -> Lst
end);
                false -> al_at(S, (al_len(S) bsr 1))
            end
        end
    end.

%% Pack symbol length and up to two sampled bytes into a compact hash pre-key.
xa_air_l_symcase_key(S, Sel1, Sel2) ->
    N = al_len(S),
    B1 = case (Sel1 =:= nil orelse Sel1 =:= []) of
        true -> 0;
        false -> xa_air_l_symcase_byte_at(S, Sel1)
    end,
    B2 = case (Sel2 =:= nil orelse Sel2 =:= []) of
        true -> 0;
        false -> xa_air_l_symcase_byte_at(S, Sel2)
    end,
    al_wrap((al_wrap((N bsl 16)) + al_wrap((al_wrap((B1 bsl 8)) + B2)))).

%% Combine symbol length and three sampled bytes via shifts and XOR when two bytes cannot disambiguate all keys.
xa_air_l_symcase_key3(S, Sel1, Sel2, Sel3) ->
    N = al_len(S),
    B1 = xa_air_l_symcase_byte_at(S, Sel1),
    B2 = xa_air_l_symcase_byte_at(S, Sel2),
    B3 = xa_air_l_symcase_byte_at(S, Sel3),
    (((al_wrap((N bsl 18)) bxor al_wrap((B1 bsl 11))) bxor al_wrap((B2 bsl 5))) bxor B3).

%% Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint).
xa_air_l_symcase_cands_loop(Cur, Lim, Acc) ->
    case (Cur >= Lim) of
        true -> lists:reverse([-2 | [-1 | Acc]]);
        false -> xa_air_l_symcase_cands_loop(al_wrap((Cur + 1)), Lim, [Cur | Acc])
    end.

%% Build clamped byte-offset selectors `-100 - k` for offsets `k` in `cur..lim-1` to distinguish mixed-length names.
xa_air_l_symcase_clamp_cands_loop(Cur, Lim, Acc) ->
    case (Cur >= Lim) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_symcase_clamp_cands_loop(al_wrap((Cur + 1)), Lim, [al_wrap((-100 - Cur)) | Acc])
    end.

%% Take at most `n` leading elements of `xs` to bound the 3-byte selector triple search.
xa_air_l_symcase_take(Xs, N, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_symcase_take(al_cdr(Xs), al_wrap((N - 1)), [al_car(Xs) | Acc])
    end.

%% Test whether a 0-, 1-, or 2-byte selector tuple assigns a unique pre-key to every symbol entry.
xa_air_l_symcase_pair_keys(Syms, Sel1, Sel2, Seen, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Syms),
            K = xa_air_l_symcase_key(al_car(It), Sel1, Sel2),
            case al_truthy(xa_sb_has_p(K, Seen)) of
                true -> nil;
                false -> xa_air_l_symcase_pair_keys(al_cdr(Syms), Sel1, Sel2, xa_sb_put(K, true, Seen), [[K | It] | Acc])
            end
    end.

%% Test whether a 3-byte selector triple assigns a unique pre-key to every symbol entry.
xa_air_l_symcase_pair_keys3(Syms, Sel1, Sel2, Sel3, Seen, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Syms),
            K = xa_air_l_symcase_key3(al_car(It), Sel1, Sel2, Sel3),
            case al_truthy(xa_sb_has_p(K, Seen)) of
                true -> nil;
                false -> xa_air_l_symcase_pair_keys3(al_cdr(Syms), Sel1, Sel2, Sel3, xa_sb_put(K, true, Seen), [[K | It] | Acc])
            end
    end.

%% Search pairs of byte-offset selectors for a collision-free symbol pre-key.
xa_air_l_symcase_find_sels2(Syms, C1, Rem2, Allc) ->
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false -> case (Rem2 =:= nil orelse Rem2 =:= []) of
            true -> Nx = al_cdr(C1),
            case ((Nx =:= nil orelse Nx =:= []) orelse al_null(al_cdr(Nx))) of
                true -> nil;
                false -> xa_air_l_symcase_find_sels2(Syms, Nx, al_cdr(Nx), Allc)
            end;
            false -> Res = xa_air_l_symcase_pair_keys(Syms, al_car(C1), al_car(Rem2), nil, nil),
            case (not (Res =:= nil orelse Res =:= [])) of
                true -> [al_car(C1), al_car(Rem2), Res];
                false -> xa_air_l_symcase_find_sels2(Syms, C1, al_cdr(Rem2), Allc)
            end
        end
    end.

%% Try single byte-offset selectors first before falling back to 2-byte selector pairs.
xa_air_l_symcase_find_sels1(Syms, Cands, Allc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true ->
            xa_air_l_symcase_find_sels2(Syms, Allc, case (is_list(Allc) andalso Allc =/= []) of
    true -> al_cdr(Allc);
    false -> nil
end, Allc);
        false ->
            Res = xa_air_l_symcase_pair_keys(Syms, al_car(Cands), nil, nil, nil),
            case (not (Res =:= nil orelse Res =:= [])) of
                true -> [al_car(Cands), nil, Res];
                false -> xa_air_l_symcase_find_sels1(Syms, al_cdr(Cands), Allc)
            end
    end.

%% Search ordered selector triples from the candidate list for a collision-free 3-byte pre-key.
xa_air_l_symcase_find_sels3(Syms, C1, C2, C3) ->
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false -> case ((C2 =:= nil orelse C2 =:= []) orelse al_null(al_cdr(C2))) of
            true -> case al_null(al_cdr(C1)) of
                true -> nil;
                false ->
                    N2 = al_cdr(al_cdr(C1)),
                    xa_air_l_symcase_find_sels3(Syms, al_cdr(C1), N2, case (is_list(N2) andalso N2 =/= []) of
    true -> al_cdr(N2);
    false -> nil
end)
            end;
            false -> case (C3 =:= nil orelse C3 =:= []) of
                true -> xa_air_l_symcase_find_sels3(Syms, C1, al_cdr(C2), al_cdr(al_cdr(C2)));
                false -> R = xa_air_l_symcase_pair_keys3(Syms, al_car(C1), al_car(C2), al_car(C3), nil, nil),
                case (not (R =:= nil orelse R =:= [])) of
                    true -> [al_car(C1), al_car(C2), al_car(C3), R];
                    false -> xa_air_l_symcase_find_sels3(Syms, C1, C2, al_cdr(C3))
                end
            end
        end
    end.

%% Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols.
xa_air_l_symcase_find_sels(Syms, Minlen, Maxlen) ->
    Res0 = xa_air_l_symcase_pair_keys(Syms, nil, nil, nil, nil),
    case (not (Res0 =:= nil orelse Res0 =:= [])) of
        true -> [nil, nil, nil, Res0];
        false ->
            Lim = case (Minlen < 16) of
                true -> Minlen;
                false -> 16
            end,
            Clim = case (Maxlen < 16) of
                true -> Maxlen;
                false -> 16
            end,
            Cands = xa_append_fast(xa_air_l_symcase_cands_loop(0, Lim, nil), xa_air_l_symcase_clamp_cands_loop(Lim, Clim, nil)),
            R12 = xa_air_l_symcase_find_sels1(Syms, Cands, Cands),
            case (not (R12 =:= nil orelse R12 =:= [])) of
                true -> [al_car(R12), al_nth(1, R12), nil, al_nth(2, R12)];
                false ->
                    R3 = xa_air_l_symcase_pair_keys3(Syms, 0, -2, -1, nil, nil),
                    case (not (R3 =:= nil orelse R3 =:= [])) of
                        true -> [0, -2, -1, R3];
                        false ->
                            Tc = xa_air_l_symcase_take(Cands, 12, nil),
                            xa_air_l_symcase_find_sels3(Syms, Tc, case (is_list(Tc) andalso Tc =/= []) of
    true -> al_cdr(Tc);
    false -> nil
end, case ((is_list(Tc) andalso Tc =/= []) andalso al_pairp(al_cdr(Tc))) of
    true -> al_cdr(al_cdr(Tc));
    false -> nil
end)
                    end
            end
    end.

%% Round a symbol count up to the next power of two (minimum `p`) for perfect-hash table sizing.
xa_air_l_symcase_next_pow2(N, P) ->
    case (P >= N) of
        true -> P;
        false -> xa_air_l_symcase_next_pow2(N, al_wrap((P * 2)))
    end.

%% Test whether `((key * mult) >> sh) & mask` maps every symbol pre-key to a distinct table slot.
xa_air_l_symcase_try_slots(Klist, Mask, Mult, Sh, Smap) ->
    case (Klist =:= nil orelse Klist =:= []) of
        true -> Smap;
        false ->
            It = al_car(Klist),
            Key = al_car(It),
            Slot = ((al_wrap((Key * Mult)) bsr Sh) band Mask),
            case al_truthy(xa_sb_has_p(Slot, Smap)) of
                true -> nil;
                false -> xa_air_l_symcase_try_slots(al_cdr(Klist), Mask, Mult, Sh, xa_sb_put(Slot, al_cdr(It), Smap))
            end
    end.

%% Search candidate right-shift amounts for a collision-free multiplicative perfect hash.
xa_air_l_symcase_try_shifts(Klist, Mask, Mult, Shifts) ->
    case (Shifts =:= nil orelse Shifts =:= []) of
        true -> nil;
        false ->
            Sh = al_car(Shifts),
            Hit = xa_air_l_symcase_try_slots(Klist, Mask, Mult, Sh, nil),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> [Sh | Hit];
                false -> xa_air_l_symcase_try_shifts(Klist, Mask, Mult, al_cdr(Shifts))
            end
    end.

%% Search candidate hash multipliers for a collision-free slot mapping.
xa_air_l_symcase_try_mults(Klist, Mask, Mults, Shifts) ->
    case (Mults =:= nil orelse Mults =:= []) of
        true -> nil;
        false ->
            Mult = al_car(Mults),
            Hit = xa_air_l_symcase_try_shifts(Klist, Mask, Mult, Shifts),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> [Mult | Hit];
                false -> xa_air_l_symcase_try_mults(Klist, Mask, al_cdr(Mults), Shifts)
            end
    end.

%% Search candidate power-of-two table sizes (up to 256) for a minimal collision-free perfect hash.
xa_air_l_symcase_try_ms(Klist, Ms, Mults, Shifts) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false ->
            M = al_car(Ms),
            Hit = xa_air_l_symcase_try_mults(Klist, al_wrap((M - 1)), Mults, Shifts),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> [M, al_car(Hit), al_car(al_cdr(Hit)), al_cdr(al_cdr(Hit))];
                false -> xa_air_l_symcase_try_ms(Klist, al_cdr(Ms), Mults, Shifts)
            end
    end.

%% Solve an O(1) multiplicative perfect hash `(sel1 sel2 msz mult sh smap sel3)` for a symbol `case`, or nil.
xa_air_l_symcase_solve(Syms, Cnt, Minlen, Maxlen) ->
    Sels = xa_air_l_symcase_find_sels(Syms, Minlen, Maxlen),
    case (Sels =:= nil orelse Sels =:= []) of
        true -> nil;
        false ->
            Sel1 = al_car(Sels),
            Sel2 = al_nth(1, Sels),
            Sel3 = al_nth(2, Sels),
            Klist = al_nth(3, Sels),
            M0 = xa_air_l_symcase_next_pow2(Cnt, 4),
            M1 = case (al_wrap((M0 * 2)) < 256) of
                true -> al_wrap((M0 * 2));
                false -> 256
            end,
            M2 = case (al_wrap((M0 * 4)) < 256) of
                true -> al_wrap((M0 * 4));
                false -> 256
            end,
            Ms = case (M0 > 256) of
                true -> nil;
                false -> case (M0 =:= 256) of
                    true -> [256];
                    false -> case (M1 =:= M2) of
                        true -> [M0, M1];
                        false -> [M0, M1, M2]
                    end
                end
            end,
            S1 = [16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36],
            H1 = xa_air_l_symcase_try_ms(Klist, Ms, [1], [0, 8, 16, 1, 2, 4, 12, 20]),
            Sol = case (not (H1 =:= nil orelse H1 =:= [])) of
                true -> H1;
                false -> xa_air_l_symcase_try_ms(Klist, Ms, [1103515245, 1664525, 2147483629, 1597334677, 2050157723, 1839767929, 134775813, 2000000033, 1013904223, 48271], S1)
            end,
            case (Sol =:= nil orelse Sol =:= []) of
                true -> nil;
                false -> [Sel1, Sel2, al_car(Sol), al_nth(1, Sol), al_nth(2, Sol), al_nth(3, Sol), Sel3]
            end
    end.

%% Classify and deduplicate one `case` clause's keys (nil, t, PHF/non-PHF symbol, fixnum, other), keeping first match.
xa_air_l_case_scan_keys(Keys, ArmIdx, Pst, KeptP) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> [KeptP | Pst];
        false ->
            K = al_car(Keys),
            Rem = al_cdr(Keys),
            SeenSym = al_nth(0, Pst),
            SeenFx = al_nth(1, Pst),
            SeenNil = al_nth(2, Pst),
            TArm = al_nth(3, Pst),
            Pi = al_nth(4, Pst),
            Nonphf = al_nth(5, Pst),
            Fi = al_nth(6, Pst),
            AllRev = al_nth(7, Pst),
            case (K =:= nil orelse K =:= []) of
                true -> case al_truthy(SeenNil) of
                    true -> xa_air_l_case_scan_keys(Rem, ArmIdx, Pst, KeptP);
                    false -> xa_air_l_case_scan_keys(Rem, ArmIdx, [SeenSym, SeenFx, true, TArm, Pi, Nonphf, Fi, [[nil, nil, ArmIdx] | AllRev]], true)
                end;
                false -> case ((K =:= true) orelse (is_atom(K) andalso (string:lowercase(symbol_to_string(K)) =:= "t"))) of
                    true -> case (not (TArm =:= nil orelse TArm =:= [])) of
                        true -> xa_air_l_case_scan_keys(Rem, ArmIdx, Pst, KeptP);
                        false -> xa_air_l_case_scan_keys(Rem, ArmIdx, [SeenSym, SeenFx, SeenNil, ArmIdx, Pi, Nonphf, Fi, [[true, true, ArmIdx] | AllRev]], true)
                    end;
                    false -> case is_atom(K) of
                        true -> Orig = symbol_to_string(K),
                        Low = string:lowercase(Orig),
                        case al_truthy(xa_sb_has_p(Low, SeenSym)) of
                            true -> xa_air_l_case_scan_keys(Rem, ArmIdx, Pst, KeptP);
                            false ->
                                Nsym = xa_sb_put(Low, true, SeenSym),
                                Slen = al_len(Low),
                                case ((Slen >= 1) andalso (Slen < 256) andalso al_truthy(xa_air_l_symcase_ascii_p(Low, 0, Slen))) of
                                    true ->
                                        Pc = al_nth(1, Pi),
                                        Nmin = case (Pc =:= 0) of
                                            true -> Slen;
                                            false -> case (Slen < al_nth(2, Pi)) of
                                                true -> Slen;
                                                false -> al_nth(2, Pi)
                                            end
                                        end,
                                        Nmax = case (Pc =:= 0) of
                                            true -> Slen;
                                            false -> case (Slen > al_nth(3, Pi)) of
                                                true -> Slen;
                                                false -> al_nth(3, Pi)
                                            end
                                        end,
                                        Npi = [[[Low, Orig, ArmIdx] | al_nth(0, Pi)], al_wrap((Pc + 1)), Nmin, Nmax],
                                        xa_air_l_case_scan_keys(Rem, ArmIdx, [Nsym, SeenFx, SeenNil, TArm, Npi, Nonphf, Fi, [['phf-sym', Orig, ArmIdx] | AllRev]], true);
                                    false -> xa_air_l_case_scan_keys(Rem, ArmIdx, [Nsym, SeenFx, SeenNil, TArm, Pi, [[Orig, ArmIdx] | Nonphf], Fi, [['nonphf-sym', Orig, ArmIdx] | AllRev]], true)
                                end
                        end;
                        false -> case (is_number(K) andalso (not is_float(K)) andalso al_truthy(xa_air_l_fixnum_fits(K))) of
                            true -> case al_truthy(xa_sb_has_p(K, SeenFx)) of
                                true -> xa_air_l_case_scan_keys(Rem, ArmIdx, Pst, KeptP);
                                false ->
                                    Nfx = xa_sb_put(K, true, SeenFx),
                                    Fc = al_nth(1, Fi),
                                    Nmin_1 = case (Fc =:= 0) of
                                        true -> K;
                                        false -> case (K < al_nth(2, Fi)) of
                                            true -> K;
                                            false -> al_nth(2, Fi)
                                        end
                                    end,
                                    Nmax_1 = case (Fc =:= 0) of
                                        true -> K;
                                        false -> case (K > al_nth(3, Fi)) of
                                            true -> K;
                                            false -> al_nth(3, Fi)
                                        end
                                    end,
                                    Nfi = [[[K | ArmIdx] | al_nth(0, Fi)], al_wrap((Fc + 1)), Nmin_1, Nmax_1],
                                    xa_air_l_case_scan_keys(Rem, ArmIdx, [SeenSym, Nfx, SeenNil, TArm, Pi, Nonphf, Nfi, [[fix, K, ArmIdx] | AllRev]], true)
                            end;
                            false -> xa_air_l_case_scan_keys(Rem, ArmIdx, [SeenSym, SeenFx, SeenNil, TArm, Pi, Nonphf, Fi, [[other, K, ArmIdx] | AllRev]], true)
                        end
                    end
                end
            end
    end.

%% Scan `case` clauses up to the first default clause; return `(pst arms def-body)` or nil on malformed syntax.
xa_air_l_case_scan_clauses(Cls, Pst, ArmsRev, NextArm) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Pst, lists:reverse(ArmsRev), nil];
        false ->
            Cl = al_car(Cls),
            Rem = al_cdr(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> nil;
                false ->
                    Hd = al_car(Cl),
                    Body = al_cdr(Cl),
                    case al_truthy(xa_air_l_is_case_default_p(Hd)) of
                        true -> [Pst, lists:reverse(ArmsRev), Body];
                        false -> case ((is_list(Hd) andalso Hd =/= []) andalso (not al_truthy(xa_air_proper_list_p(Hd)))) of
                            true -> nil;
                            false -> Keys = case (Hd =:= nil orelse Hd =:= []) of
                                true -> nil;
                                false -> case (is_list(Hd) andalso Hd =/= []) of
                                    true -> Hd;
                                    false -> [Hd]
                                end
                            end,
                            case (Keys =:= nil orelse Keys =:= []) of
                                true -> xa_air_l_case_scan_clauses(Rem, Pst, ArmsRev, NextArm);
                                false ->
                                    Kr = xa_air_l_case_scan_keys(Keys, NextArm, Pst, nil),
                                    case al_truthy(al_car(Kr)) of
                                        true -> xa_air_l_case_scan_clauses(Rem, al_cdr(Kr), [[NextArm | Body] | ArmsRev], al_wrap((NextArm + 1)));
                                        false -> xa_air_l_case_scan_clauses(Rem, al_cdr(Kr), ArmsRev, NextArm)
                                    end
                            end
                        end
                    end
            end
    end.

%% Keep only keys that can still match in the fallback chain after tag-partitioned symbol PHF and/or fixnum dispatch.
xa_air_l_case_filter_rem(Items, UseSym, UseFx, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            Kd = al_nth(0, It),
            Rem = al_cdr(Items),
            case ((Kd =:= 'phf-sym') orelse (Kd =:= 'nonphf-sym')) of
                true -> case al_truthy(UseSym) of
                    true -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, Acc);
                    false -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, [[sym, al_nth(1, It), al_nth(2, It)] | Acc])
                end;
                false -> case (Kd =:= true) of
                    true -> case al_truthy(UseSym) of
                        true -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, Acc);
                        false -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, [It | Acc])
                    end;
                    false -> case (Kd =:= fix) of
                        true -> case al_truthy(UseFx) of
                            true -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, Acc);
                            false -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, [It | Acc])
                        end;
                        false -> xa_air_l_case_filter_rem(Rem, UseSym, UseFx, [It | Acc])
                    end
                end
            end
    end.

%% Plan fast-path `case` lowering (symbol PHF and/or fixnum switch/BST plus remaining chain), or nil to use the linear chain.
xa_air_l_case_plan(Cls) ->
    InitPst = [#{}, #{}, nil, nil, [nil, 0, 0, 0], nil, [nil, 0, 0, 0], nil],
    Sc = xa_air_l_case_scan_clauses(Cls, InitPst, nil, 0),
    case (Sc =:= nil orelse Sc =:= []) of
        true -> nil;
        false ->
            Pst = al_nth(0, Sc),
            Arms = al_nth(1, Sc),
            DefBody = al_nth(2, Sc),
            TArm = al_nth(3, Pst),
            Pi = al_nth(4, Pst),
            PhfSyms = lists:reverse(al_nth(0, Pi)),
            PhfCnt = al_nth(1, Pi),
            PhfMin = al_nth(2, Pi),
            PhfMax = al_nth(3, Pi),
            Nonphf = lists:reverse(al_nth(5, Pst)),
            Fi = al_nth(6, Pst),
            FxItems = lists:reverse(al_nth(0, Fi)),
            FxCnt = al_nth(1, Fi),
            FxMin = al_nth(2, Fi),
            FxMax = al_nth(3, Fi),
            AllItems = lists:reverse(al_nth(7, Pst)),
            Sol = case ((PhfCnt >= 4) andalso (PhfCnt =< 256)) of
                true -> xa_air_l_symcase_solve(PhfSyms, PhfCnt, PhfMin, PhfMax);
                false -> nil
            end,
            UseSym = (not (Sol =:= nil orelse Sol =:= [])),
            UseFx = (FxCnt >= 4),
            case ((not al_truthy(UseSym)) andalso (not al_truthy(UseFx))) of
                true -> nil;
                false ->
                    SymSpec = case al_truthy(UseSym) of
                        true -> [Sol, PhfMin, PhfMax, TArm, Nonphf];
                        false -> nil
                    end,
                    FxSpec = case al_truthy(UseFx) of
                        true -> [FxItems, FxCnt, FxMin, FxMax];
                        false -> nil
                    end,
                    RemItems = xa_air_l_case_filter_rem(AllItems, UseSym, UseFx, nil),
                    [Arms, DefBody, SymSpec, FxSpec, RemItems]
            end
    end.

%% Allocate one shared arm block per reachable `case` clause and return `(arm-blk-map arm-blks st)`.
xa_air_l_case_alloc_arms(Arms, AbMap, AbAcc, St) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [AbMap, lists:reverse(AbAcc), St];
        false ->
            A = al_car(Arms),
            Br = xa_air_l_fresh_blk("csa_", St),
            Ab = al_car(Br),
            xa_air_l_case_alloc_arms(al_cdr(Arms), xa_sb_put(al_car(A), Ab, AbMap), [[Ab | al_cdr(A)] | AbAcc], al_cdr(Br))
    end.

%% Emit AIR-L instructions loading and zero-extending one discriminating byte from symbol name `nm` (length `ln`).
xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel, St) ->
    case (Sel >= 0) of
        true -> Rb = xa_air_l_emit1("csb", "i8", "l.load", [['imm-type', "i8"], [var, Nm], ['imm-i', al_wrap((14 + Sel))]], St),
        xa_air_l_emit1("csbz", "i64", "l.zext", [['imm-type', "i64"], [var, al_car(Rb)]], al_cdr(Rb));
        false -> case (Sel =:= -1) of
            true -> Ri = case (Lm1Opt =:= nil orelse Lm1Opt =:= []) of
                true -> xa_air_l_emit1("csi", "i64", "l.sub", [[var, Ln], ['imm-i', 1]], St);
                false -> [Lm1Opt | St]
            end,
            Rb_1 = xa_air_l_emit1("csb", "i8", "l.loadx", [['imm-type', "i8"], [var, Nm], [var, al_car(Ri)], ['imm-i', 1], ['imm-i', 14]], al_cdr(Ri)),
            xa_air_l_emit1("csbz", "i64", "l.zext", [['imm-type', "i64"], [var, al_car(Rb_1)]], al_cdr(Rb_1));
            false -> case (Sel =< -100) of
                true -> K = al_wrap((-100 - Sel)),
                Rl = case (Lm1Opt =:= nil orelse Lm1Opt =:= []) of
                    true -> xa_air_l_emit1("csl", "i64", "l.sub", [[var, Ln], ['imm-i', 1]], St);
                    false -> [Lm1Opt | St]
                end,
                Rc = xa_air_l_emit1("csc", "b1", "l.ult", [[var, al_car(Rl)], ['imm-i', K]], al_cdr(Rl)),
                Ri_1 = xa_air_l_emit1("csi", "i64", "l.select", [[var, al_car(Rc)], [var, al_car(Rl)], ['imm-i', K]], al_cdr(Rc)),
                Rb_2 = xa_air_l_emit1("csb", "i8", "l.loadx", [['imm-type', "i8"], [var, Nm], [var, al_car(Ri_1)], ['imm-i', 1], ['imm-i', 14]], al_cdr(Ri_1)),
                xa_air_l_emit1("csbz", "i64", "l.zext", [['imm-type', "i64"], [var, al_car(Rb_2)]], al_cdr(Rb_2));
                false -> Ri_2 = xa_air_l_emit1("csi", "i64", "l.shr", [[var, Ln], ['imm-i', 1]], St),
                Rb_3 = xa_air_l_emit1("csb", "i8", "l.loadx", [['imm-type', "i8"], [var, Nm], [var, al_car(Ri_2)], ['imm-i', 1], ['imm-i', 14]], al_cdr(Ri_2)),
                xa_air_l_emit1("csbz", "i64", "l.zext", [['imm-type', "i64"], [var, al_car(Rb_3)]], al_cdr(Rb_3))
            end
        end
    end.

%% Emit AIR-L instructions computing the packed length+bytes hash pre-key matching `xa-air-l-symcase-key`/`key3`.
xa_air_l_symcase_emit_key(Nm, Ln, Lm1Opt, Sel1, Sel2, Sel3, St) ->
    case (not (Sel3 =:= nil orelse Sel3 =:= [])) of
        true ->
            K0 = xa_air_l_emit1("csk", "i64", "l.shl", [[var, Ln], ['imm-i', 18]], St),
            B1 = xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel1, al_cdr(K0)),
            S1 = xa_air_l_emit1("css", "i64", "l.shl", [[var, al_car(B1)], ['imm-i', 11]], al_cdr(B1)),
            K1 = xa_air_l_emit1("csk", "i64", "l.xor", [[var, al_car(K0)], [var, al_car(S1)]], al_cdr(S1)),
            B2 = xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel2, al_cdr(K1)),
            S2 = xa_air_l_emit1("css", "i64", "l.shl", [[var, al_car(B2)], ['imm-i', 5]], al_cdr(B2)),
            K2 = xa_air_l_emit1("csk", "i64", "l.xor", [[var, al_car(K1)], [var, al_car(S2)]], al_cdr(S2)),
            B3 = xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel3, al_cdr(K2)),
            xa_air_l_emit1("csk", "i64", "l.xor", [[var, al_car(K2)], [var, al_car(B3)]], al_cdr(B3));
        false ->
            K0_1 = xa_air_l_emit1("csk", "i64", "l.shl", [[var, Ln], ['imm-i', 16]], St),
            K1_1 = case (Sel1 =:= nil orelse Sel1 =:= []) of
                true -> K0_1;
                false ->
                    B1_1 = xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel1, al_cdr(K0_1)),
                    S1_1 = xa_air_l_emit1("css", "i64", "l.shl", [[var, al_car(B1_1)], ['imm-i', 8]], al_cdr(B1_1)),
                    xa_air_l_emit1("csk", "i64", "l.or", [[var, al_car(K0_1)], [var, al_car(S1_1)]], al_cdr(S1_1))
            end,
            case (Sel2 =:= nil orelse Sel2 =:= []) of
                true -> K1_1;
                false ->
                    B2_1 = xa_air_l_symcase_emit_byte(Nm, Ln, Lm1Opt, Sel2, al_cdr(K1_1)),
                    xa_air_l_emit1("csk", "i64", "l.or", [[var, al_car(K1_1)], [var, al_car(B2_1)]], al_cdr(B2_1))
            end
    end.

%% Build dense `sw-arm` entries for all `0..lim-1` PHF slots, allocating a verification block for each occupied slot.
xa_air_l_symcase_build_slots(Idx, Lim, Smap, AbMap, MissB, Margs, SwAcc, SbAcc, St) ->
    case (Idx >= Lim) of
        true -> [lists:reverse(SwAcc), lists:reverse(SbAcc), St];
        false ->
            Hit = xa_sb_get_val(Idx, Smap),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_air_l_symcase_build_slots(al_wrap((Idx + 1)), Lim, Smap, AbMap, MissB, Margs, [['sw-arm', Idx, ['blk-ref', MissB, Margs]] | SwAcc], SbAcc, St);
                false ->
                    Br = xa_air_l_fresh_blk("css_", St),
                    Sb = al_car(Br),
                    Ab = xa_sb_get_val(al_nth(2, Hit), AbMap),
                    xa_air_l_symcase_build_slots(al_wrap((Idx + 1)), Lim, Smap, AbMap, MissB, Margs, [['sw-arm', Idx, ['blk-ref', Sb, Margs]] | SwAcc], [[Sb, al_nth(1, Hit), Ab] | SbAcc], al_cdr(Br))
            end
    end.

%% Emit exact `h.eq` symbol verification blocks for every occupied PHF slot.
xa_air_l_symcase_emit_slot_blks(Sblks, Subj, MissB, St) ->
    case (Sblks =:= nil orelse Sblks =:= []) of
        true -> St;
        false ->
            It = al_car(Sblks),
            Sb = al_nth(0, It),
            Orig = al_nth(1, It),
            Ab = al_nth(2, It),
            St1 = xa_air_l_open_blk_mut(Sb, nil, nil, St),
            Sr = xa_air_l_emit_sym(Orig, St1),
            Er = xa_air_l_emit1("cse", "b1", "h.eq", [[var, Subj], [var, al_car(Sr)]], al_cdr(Sr)),
            St2 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Er), Ab, MissB, al_cdr(Er)), al_cdr(Er)),
            xa_air_l_symcase_emit_slot_blks(al_cdr(Sblks), Subj, MissB, St2)
    end.

%% Emit the linear `h.eq` tail chain for excluded non-PHF symbol keys (empty, >= 256 bytes, or non-ASCII).
xa_air_l_symcase_emit_nonphf(Items, Subj, AbMap, DefB, St) ->
    It = al_car(Items),
    Rem = al_cdr(Items),
    Ab = xa_sb_get_val(al_nth(1, It), AbMap),
    Sr = xa_air_l_emit_sym(al_nth(0, It), St),
    Er = xa_air_l_emit1("csne", "b1", "h.eq", [[var, Subj], [var, al_car(Sr)]], al_cdr(Sr)),
    case (Rem =:= nil orelse Rem =:= []) of
        true -> xa_air_l_close_blk(xa_air_l_br_term(al_car(Er), Ab, DefB, al_cdr(Er)), al_cdr(Er));
        false ->
            Br = xa_air_l_fresh_blk("csnt_", al_cdr(Er)),
            Nb = al_car(Br),
            _Th1 = Br,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Er), Ab, Nb, al_cdr(Br)), _Th2),
            _Th4 = xa_air_l_open_blk_mut(Nb, nil, nil, _Th3),
            xa_air_l_symcase_emit_nonphf(Rem, Subj, AbMap, DefB, _Th4)
    end.

%% Emit the O(1) symbol PHF dispatch subgraph: optional `t` check, name/len load, range check, hash, dense switch, and slot checks.
xa_air_l_symcase_emit(SymB, Subj, SymSpec, AbMap, DefB, St) ->
    Sol = al_nth(0, SymSpec),
    Minlen = al_nth(1, SymSpec),
    Maxlen = al_nth(2, SymSpec),
    TArm = al_nth(3, SymSpec),
    Nonphf = al_nth(4, SymSpec),
    Sel1 = al_nth(0, Sol),
    Sel2 = al_nth(1, Sol),
    Msz = al_nth(2, Sol),
    Mult = al_nth(3, Sol),
    Sh = al_nth(4, Sol),
    Smap = al_nth(5, Sol),
    Sel3 = al_nth(6, Sol),
    Mr = case (Nonphf =:= nil orelse Nonphf =:= []) of
        true -> [DefB | St];
        false -> xa_air_l_fresh_blk("csnp_", St)
    end,
    MissB = al_car(Mr),
    St0 = xa_air_l_open_blk_mut(SymB, nil, nil, al_cdr(Mr)),
    St1 = case (TArm =:= nil orelse TArm =:= []) of
        true -> St0;
        false ->
            Tab = xa_sb_get_val(TArm, AbMap),
            Tv = xa_air_l_emit_t(St0),
            Te = xa_air_l_emit1("cst", "b1", "h.eq", [[var, Subj], [var, al_car(Tv)]], al_cdr(Tv)),
            Bp = xa_air_l_fresh_blk("csph_", al_cdr(Te)),
            _Th1 = Bp,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Te), Tab, al_car(Bp), al_cdr(Bp)), _Th2),
            xa_air_l_open_blk_mut(al_car(Bp), nil, nil, _Th3)
    end,
    Nmr = xa_air_l_emit1("csnm", "val", "l.load", [['imm-type', "val"], [var, Subj], ['imm-i', 5]], St1),
    Nm = al_car(Nmr),
    Lnr = xa_air_l_emit1("csln", "i64", "l.load", [['imm-type', "i64"], [var, Nm], ['imm-i', 6]], al_cdr(Nmr)),
    Ln = al_car(Lnr),
    Lres = case (Minlen =:= Maxlen) of
        true ->
            R = xa_air_l_emit1("cslk", "b1", "l.eq", [[var, Ln], ['imm-i', Minlen]], al_cdr(Lnr)),
            [nil, al_car(R), al_cdr(R)];
        false ->
            Dr = xa_air_l_emit1("csld", "i64", "l.sub", [[var, Ln], ['imm-i', Minlen]], al_cdr(Lnr)),
            R_1 = xa_air_l_emit1("cslk", "b1", "l.ule", [[var, al_car(Dr)], ['imm-i', al_wrap((Maxlen - Minlen))]], al_cdr(Dr)),
            [case (Minlen =:= 1) of
    true -> al_car(Dr);
    false -> nil
end, al_car(R_1), al_cdr(R_1)]
    end,
    Lm1Opt = al_nth(0, Lres),
    LokV = al_nth(1, Lres),
    Bh = xa_air_l_fresh_blk("csh_", al_nth(2, Lres)),
    St2 = begin
        _Th1_1 = Bh,
        _Th2_1 = al_cdr(_Th1_1),
        _Th3_1 = xa_air_l_close_blk(xa_air_l_br_term(LokV, al_car(Bh), MissB, al_cdr(Bh)), _Th2_1),
        xa_air_l_open_blk_mut(al_car(Bh), nil, nil, _Th3_1)
    end,
    Sr = case ((Sel1 =:= nil orelse Sel1 =:= []) andalso (Sel2 =:= nil orelse Sel2 =:= []) andalso (Sel3 =:= nil orelse Sel3 =:= []) andalso (Mult =:= 1) andalso (Sh =:= 16)) of
        true -> [Ln | St2];
        false ->
            Kr = xa_air_l_symcase_emit_key(Nm, Ln, Lm1Opt, Sel1, Sel2, Sel3, St2),
            Pr = case (Mult =:= 1) of
                true -> Kr;
                false -> xa_air_l_emit1("csm", "i64", "l.mul", [[var, al_car(Kr)], ['imm-i', Mult]], al_cdr(Kr))
            end,
            case (Sh =:= 0) of
                true -> Pr;
                false -> xa_air_l_emit1("csh", "i64", "l.shr", [[var, al_car(Pr)], ['imm-i', Sh]], al_cdr(Pr))
            end
    end,
    Slr = xa_air_l_emit1("cssl", "i64", "l.and", [[var, al_car(Sr)], ['imm-i', al_wrap((Msz - 1))]], al_cdr(Sr)),
    Margs = xa_air_l_mut_blk_args(al_cdr(Slr)),
    Slb = xa_air_l_symcase_build_slots(0, Msz, Smap, AbMap, MissB, Margs, nil, nil, al_cdr(Slr)),
    SwArms = al_nth(0, Slb),
    Sblks = al_nth(1, Slb),
    SwTerm = xa_air_mk_term("switch", [[var, al_car(Slr)] | xa_append_fast(SwArms, [['blk-ref', MissB, Margs]])], nil, nil),
    St3 = xa_air_l_close_blk(SwTerm, al_nth(2, Slb)),
    St4 = xa_air_l_symcase_emit_slot_blks(Sblks, Subj, MissB, St3),
    case (Nonphf =:= nil orelse Nonphf =:= []) of
        true -> St4;
        false -> xa_air_l_symcase_emit_nonphf(Nonphf, Subj, AbMap, DefB, xa_air_l_open_blk_mut(MissB, nil, nil, St4))
    end.

%% Wrap each `(key . arm-idx)` pair into a singleton sorted run for bottom-up tail-recursive merge sort.
xa_air_l_case_fx_runs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_case_fx_runs(al_cdr(Xs), [[al_car(Xs)] | Acc])
    end.

%% Merge two sorted lists of `(key . arm-idx)` pairs by ascending fixnum key.
xa_air_l_case_fx_merge(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(al_car(A)) < al_car(al_car(B))) of
                true -> xa_air_l_case_fx_merge(al_cdr(A), B, [al_car(A) | Acc]);
                false -> xa_air_l_case_fx_merge(A, al_cdr(B), [al_car(B) | Acc])
            end
        end
    end.

%% Perform one pairwise merge pass over a list of sorted fixnum-key runs.
xa_air_l_case_fx_merge_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse([al_car(Runs) | Acc]);
            false -> xa_air_l_case_fx_merge_pass(al_cdr(al_cdr(Runs)), [xa_air_l_case_fx_merge(al_car(Runs), al_car(al_cdr(Runs)), nil) | Acc])
        end
    end.

%% Sort `(key . arm-idx)` runs to a single ascending list using bottom-up merge sort.
xa_air_l_case_fx_sort_loop(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_merge_pass(Runs, nil))
        end
    end.

%% Build `sw-arm` operands mapping each fixnum `(key . arm-idx)` entry to its shared arm block.
xa_air_l_case_fx_mk_arms(Items, AbMap, Margs, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            Ab = xa_sb_get_val(al_cdr(It), AbMap),
            xa_air_l_case_fx_mk_arms(al_cdr(Items), AbMap, Margs, [['sw-arm', al_car(It), ['blk-ref', Ab, Margs]] | Acc])
    end.

%% Emit a balanced binary search tree of `l.lt`/`l.eq` compares over sorted vector `arr` using an explicit worklist.
xa_air_l_case_fx_emit_bst(Work, Arr, Kv, AbMap, DefB, St) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> St;
        false ->
            Item = al_car(Work),
            Rem = al_cdr(Work),
            Blk = al_nth(0, Item),
            Lo = al_nth(1, Item),
            Hi = al_nth(2, Item),
            OpenP = al_nth(3, Item),
            N = al_wrap((Hi - Lo)),
            St0 = case al_truthy(OpenP) of
                true -> St;
                false -> xa_air_l_open_blk_mut(Blk, nil, nil, St)
            end,
            case (N =:= 1) of
                true -> E0 = al_at(Arr, Lo),
                Ab0 = xa_sb_get_val(al_cdr(E0), AbMap),
                Cr = xa_air_l_emit1("csbe", "b1", "l.eq", [[var, Kv], ['imm-i', al_car(E0)]], St0),
                St1 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Cr), Ab0, DefB, al_cdr(Cr)), al_cdr(Cr)),
                xa_air_l_case_fx_emit_bst(Rem, Arr, Kv, AbMap, DefB, St1);
                false -> case (N =:= 2) of
                    true -> E0_1 = al_at(Arr, Lo),
                    Ab0_1 = xa_sb_get_val(al_cdr(E0_1), AbMap),
                    Br1 = xa_air_l_fresh_blk("csb_", St0),
                    Cr_1 = xa_air_l_emit1("csbe", "b1", "l.eq", [[var, Kv], ['imm-i', al_car(E0_1)]], al_cdr(Br1)),
                    St1_1 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Cr_1), Ab0_1, al_car(Br1), al_cdr(Cr_1)), al_cdr(Cr_1)),
                    xa_air_l_case_fx_emit_bst([[al_car(Br1), al_wrap((Lo + 1)), Hi, nil] | Rem], Arr, Kv, AbMap, DefB, St1_1);
                    false -> Mid = al_wrap((Lo + (N bsr 1))),
                    Piv = al_car(al_at(Arr, Mid)),
                    Brl = xa_air_l_fresh_blk("csbl_", St0),
                    Brr = xa_air_l_fresh_blk("csbr_", al_cdr(Brl)),
                    Cr_2 = xa_air_l_emit1("csbl", "b1", "l.lt", [[var, Kv], ['imm-i', Piv]], al_cdr(Brr)),
                    St1_2 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Cr_2), al_car(Brl), al_car(Brr), al_cdr(Cr_2)), al_cdr(Cr_2)),
                    xa_air_l_case_fx_emit_bst([[al_car(Brl), Lo, Mid, nil] | [[al_car(Brr), Mid, Hi, nil] | Rem]], Arr, Kv, AbMap, DefB, St1_2)
                end
            end
    end.

%% Emit fixnum `case` dispatch inside `int-b`: unbox `k`, then emit a dense/small `switch` or O(log n) balanced BST.
xa_air_l_case_fx_emit(IntB, Subj, BitsOpt, FxSpec, AbMap, DefB, St) ->
    FxItems = al_nth(0, FxSpec),
    FxCnt = al_nth(1, FxSpec),
    FxMin = al_nth(2, FxSpec),
    FxMax = al_nth(3, FxSpec),
    Span = ((FxMax - FxMin) + 1),
    DenseP = ((Span > 0) andalso (Span =< 256) andalso (Span =< (al_wrap((2 * FxCnt)) + 8))),
    St0 = xa_air_l_open_blk_mut(IntB, nil, nil, St),
    Wr = case (BitsOpt =:= nil orelse BitsOpt =:= []) of
        true -> xa_air_l_emit1("sww", "i64", "l.val.bits", [[var, Subj]], St0);
        false -> [BitsOpt | St0]
    end,
    Kr = xa_air_l_emit1("swk", "i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
    case (al_truthy(DenseP) orelse (FxCnt < 8)) of
        true ->
            Margs = xa_air_l_mut_blk_args(al_cdr(Kr)),
            SwArms = xa_air_l_case_fx_mk_arms(FxItems, AbMap, Margs, nil),
            SwTerm = xa_air_mk_term("switch", [[var, al_car(Kr)] | xa_append_fast(SwArms, [['blk-ref', DefB, Margs]])], nil, nil),
            xa_air_l_close_blk(SwTerm, al_cdr(Kr));
        false ->
            Sorted = xa_air_l_case_fx_sort_loop(xa_air_l_case_fx_runs(FxItems, nil)),
            Arr = xa_air_list_to_vec(Sorted),
            xa_air_l_case_fx_emit_bst([[IntB, 0, FxCnt, true]], Arr, al_car(Kr), AbMap, DefB, al_cdr(Kr))
    end.

%% Emit one condition check (`h.null?`, `h.eq`, or `h.equal`) for a fallback-chain `case` key item.
xa_air_l_case_emit_rem_test(It, Subj, St) ->
    Kd = al_nth(0, It),
    K = al_nth(1, It),
    case (Kd =:= nil) of
        true -> xa_air_l_emit1("c", "b1", "h.null?", [[var, Subj]], St);
        false -> case (Kd =:= true) of
            true -> R0 = xa_air_l_emit_t(St),
            xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0)]], al_cdr(R0));
            false -> case (Kd =:= sym) of
                true -> R0_1 = xa_air_l_emit_sym(K, St),
                xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0_1)]], al_cdr(R0_1));
                false -> case (Kd =:= fix) of
                    true -> R0_2 = xa_air_l_emit_int(K, St),
                    xa_air_l_emit1("c", "b1", "h.eq", [[var, Subj], [var, al_car(R0_2)]], al_cdr(R0_2));
                    false -> R0_3 = xa_air_l_quote_eval(K, St),
                    xa_air_l_emit1("c", "b1", "h.equal", [[var, Subj], [var, al_car(R0_3)]], al_cdr(R0_3))
                end
            end
        end
    end.

%% Emit the remaining linear chain over keys not handled by symbol PHF or fixnum dispatch, falling through to `def-b`.
xa_air_l_case_emit_rem_chain(Items, Subj, AbMap, DefB, St) ->
    It = al_car(Items),
    Rem = al_cdr(Items),
    Ab = xa_sb_get_val(al_nth(2, It), AbMap),
    Cr = xa_air_l_case_emit_rem_test(It, Subj, St),
    case (Rem =:= nil orelse Rem =:= []) of
        true -> xa_air_l_close_blk(xa_air_l_br_term(al_car(Cr), Ab, DefB, al_cdr(Cr)), al_cdr(Cr));
        false ->
            Br = xa_air_l_fresh_blk("csr_", al_cdr(Cr)),
            Nb = al_car(Br),
            _Th1 = Br,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Cr), Ab, Nb, al_cdr(Br)), _Th2),
            _Th4 = xa_air_l_open_blk_mut(Nb, nil, nil, _Th3),
            xa_air_l_case_emit_rem_chain(Rem, Subj, AbMap, DefB, _Th4)
    end.

%% Lower each fast-path `case` arm block sequentially, finishing with the default block once all arms are emitted.
xa_air_l_step_sw_arm(ArmBlks, DefB, DefBody, Env, InTail, WantMv, Jblk, Jcnt, Kstk, St) ->
    case (ArmBlks =:= nil orelse ArmBlks =:= []) of
        true ->
            St1 = xa_air_l_open_blk_mut(DefB, nil, nil, St),
            case (DefBody =:= nil orelse DefBody =:= []) of
                true ->
                    Nr = xa_air_l_emit_nil(St1),
                    xa_air_l_return([ok, al_car(Nr)], InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], al_cdr(Nr));
                false -> xa_air_l_eval_seq(DefBody, Env, InTail, WantMv, [['cond-def-end', InTail, WantMv, Jblk, Jcnt] | Kstk], St1)
            end;
        false ->
            Arm = al_car(ArmBlks),
            Ab = al_car(Arm),
            Body = al_cdr(Arm),
            Rem = al_cdr(ArmBlks),
            St1_1 = xa_air_l_open_blk_mut(Ab, nil, nil, St),
            case (Body =:= nil orelse Body =:= []) of
                true ->
                    Nr_1 = xa_air_l_emit_nil(St1_1),
                    xa_air_l_return([ok, al_car(Nr_1)], InTail, WantMv, [['switch-after-arm', Rem, DefB, DefBody, Env, InTail, WantMv, Jblk, Jcnt] | Kstk], al_cdr(Nr_1));
                false -> xa_air_l_eval_seq(Body, Env, InTail, WantMv, [['switch-after-arm', Rem, DefB, DefBody, Env, InTail, WantMv, Jblk, Jcnt] | Kstk], St1_1)
            end
    end.

%% Lower a planned fast-path `case`: partition by scrutinee tag into symbol PHF, fixnum switch/BST, and remaining chain.
xa_air_l_emit_case_plan(Subj, Plan, Env, InTail, WantMv, Kstk, St) ->
    Arms = al_nth(0, Plan),
    DefBody = al_nth(1, Plan),
    SymSpec = al_nth(2, Plan),
    FxSpec = al_nth(3, Plan),
    RemItems = al_nth(4, Plan),
    HasSym = (not (SymSpec =:= nil orelse SymSpec =:= [])),
    HasFx = (not (FxSpec =:= nil orelse FxSpec =:= [])),
    HasRem = (not (RemItems =:= nil orelse RemItems =:= [])),
    Ar = xa_air_l_case_alloc_arms(Arms, #{}, nil, St),
    AbMap = al_nth(0, Ar),
    ArmBlks = al_nth(1, Ar),
    Brd = xa_air_l_fresh_blk("csd_", al_nth(2, Ar)),
    DefB = al_car(Brd),
    Brj = xa_air_l_fresh_blk("csj_", al_cdr(Brd)),
    Jblk = al_car(Brj),
    Brn = case al_truthy(HasRem) of
        true -> xa_air_l_fresh_blk("csn_", al_cdr(Brj));
        false -> [DefB | al_cdr(Brj)]
    end,
    NextB = al_car(Brn),
    Brs = case al_truthy(HasSym) of
        true -> xa_air_l_fresh_blk("cssy_", al_cdr(Brn));
        false -> [nil | al_cdr(Brn)]
    end,
    SymB = al_car(Brs),
    Bri = case al_truthy(HasFx) of
        true -> xa_air_l_fresh_blk("csi_", al_cdr(Brs));
        false -> [nil | al_cdr(Brs)]
    end,
    IntB = al_car(Bri),
    St1 = al_cdr(Bri),
    St2 = case (al_truthy(HasSym) andalso al_truthy(HasFx)) of
        true -> Brc = xa_air_l_fresh_blk("csci_", St1),
        ChkB = al_car(Brc),
        Wr = xa_air_l_emit1("csw", "i64", "l.val.bits", [[var, Subj]], al_cdr(Brc)),
        Tgr = xa_air_l_emit1("cstg", "i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
        Iss = xa_air_l_emit1("cssm", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 3]], al_cdr(Tgr)),
        Sa = xa_air_l_close_blk(xa_air_l_br_term(al_car(Iss), SymB, ChkB, al_cdr(Iss)), al_cdr(Iss)),
        Sb = xa_air_l_symcase_emit(SymB, Subj, SymSpec, AbMap, DefB, Sa),
        Sc = xa_air_l_open_blk_mut(ChkB, nil, nil, Sb),
        Isf = xa_air_l_emit1("csfx", "b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 0]], Sc),
        Sd = xa_air_l_close_blk(xa_air_l_br_term(al_car(Isf), IntB, NextB, al_cdr(Isf)), al_cdr(Isf)),
        xa_air_l_case_fx_emit(IntB, Subj, al_car(Wr), FxSpec, AbMap, DefB, Sd);
        false -> case al_truthy(HasSym) of
            true -> Iss_1 = xa_air_l_emit1("cssm", "b1", "h.is", [['imm-kind', "symbol"], [var, Subj]], St1),
            Sa_1 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Iss_1), SymB, NextB, al_cdr(Iss_1)), al_cdr(Iss_1)),
            xa_air_l_symcase_emit(SymB, Subj, SymSpec, AbMap, DefB, Sa_1);
            false -> Isf_1 = xa_air_l_emit1("csfx", "b1", "h.is", [['imm-kind', "fix"], [var, Subj]], St1),
            Sa_2 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Isf_1), IntB, NextB, al_cdr(Isf_1)), al_cdr(Isf_1)),
            xa_air_l_case_fx_emit(IntB, Subj, nil, FxSpec, AbMap, DefB, Sa_2)
        end
    end,
    St3 = case al_truthy(HasRem) of
        true -> xa_air_l_case_emit_rem_chain(RemItems, Subj, AbMap, DefB, xa_air_l_open_blk_mut(NextB, nil, nil, St2));
        false -> St2
    end,
    xa_air_l_step_sw_arm(ArmBlks, DefB, DefBody, Env, InTail, WantMv, Jblk, 0, Kstk, St3).

%% Lower list expressions by dispatching all special forms (`quote`, `lambda`, bindings,
%% control flow, regions, raw structs, `while`/`setq`) and function/builtin/tail-apply calls.
xa_air_l_eval_call(Expr, Env, InTail, WantMv, Kstk, St) ->
    case (not al_truthy(xa_air_proper_list_p(Expr))) of
        true -> xa_air_l_cont([err, "air-lower: improper list in call"], Kstk, St);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case (not is_atom(Hd)) of
                true ->
                    case (xa_list_len(Args) > 1030) of
                        true -> xa_air_l_cont([err, "air-lower: Too many call arguments (max 1030)"], Kstk, St);
                        false -> xa_air_l_eval_args([Hd | Args], Env, 'call-clo', [InTail, WantMv], Kstk, St)
                    end;
                false ->
                    Hn = symbol_to_string(Hd),
                    Argc = xa_list_len(Args),
                    FnSigs = xa_air_l_st_fnsigs(St),
                    case (Hn =:= "quote") of
                        true -> case (not (Argc =:= 1)) of
                            true -> xa_air_l_cont([err, "air-lower: quote expects 1 arg"], Kstk, St);
                            false ->
                                Qr = xa_air_l_quote_eval(al_car(Args), St),
                                xa_air_l_return([ok, al_car(Qr)], InTail, WantMv, Kstk, al_cdr(Qr))
                        end;
                        false -> case (Hn =:= "__xa_vec_lit") of
                            true -> Cv = xa_air_l_const_vec_elems(Args),
                            case (not (Cv =:= nil orelse Cv =:= [])) of
                                true ->
                                    R = xa_air_l_emit_vec_data(al_cdr(Cv), St),
                                    xa_air_l_return([ok, al_car(R)], InTail, WantMv, Kstk, al_cdr(R));
                                false -> xa_air_l_eval_args(Args, Env, 'prim-h', ["h.vec.new", InTail, WantMv], Kstk, St)
                            end;
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> case (Argc >= 2) of
                                    true -> xa_air_l_eval(al_nth(1, Args), Env, InTail, WantMv, Kstk, St);
                                    false -> xa_air_l_cont([err, "air-lower: malformed __xa_uniq"], Kstk, St)
                                end;
                                false -> case (Hn =:= "lambda") of
                                    true -> case (Argc < 2) of
                                        true -> xa_air_l_cont([err, "air-lower: lambda requires params and body"], Kstk, St);
                                        false ->
                                            Lr = xa_air_l_lower_lambda(al_car(Args), al_cdr(Args), Env, St),
                                            case al_truthy(xa_air_err_p(al_car(Lr))) of
                                                true -> xa_air_l_cont([err, al_cdr(al_car(Lr))], Kstk, al_cdr(Lr));
                                                false -> xa_air_l_return([ok, al_cdr(al_car(Lr))], InTail, WantMv, Kstk, al_cdr(Lr))
                                            end
                                    end;
                                    false -> case (Hn =:= "__xa_while") of
                                        true -> case (Argc < 1) of
                                            true -> xa_air_l_cont([err, "air-lower: __xa_while requires condition"], Kstk, St);
                                            false ->
                                                Brh = xa_air_l_fresh_blk("wh_", St),
                                                HdrB = al_car(Brh),
                                                Brb = xa_air_l_fresh_blk("wb_", al_cdr(Brh)),
                                                BodyB = al_car(Brb),
                                                Brx = xa_air_l_fresh_blk("wx_", al_cdr(Brb)),
                                                ExitB = al_car(Brx),
                                                St1 = al_cdr(Brx),
                                                _Th1 = St1,
                                                _Th2 = xa_air_l_close_blk(xa_air_l_jump_term(HdrB, nil, St1), _Th1),
                                                _Th3 = xa_air_l_open_blk_mut(HdrB, nil, ["loop-header"], _Th2),
                                                xa_air_l_eval_cond(al_car(Args), Env, BodyB, ExitB, true, true, [['while-after-cond', BodyB, ExitB, al_cdr(Args), Env, InTail, WantMv, HdrB] | Kstk], _Th3)
                                        end;
                                        false -> case (Hn =:= "__xa_setq") of
                                            true -> case (not ((Argc =:= 2) andalso is_atom(al_car(Args)))) of
                                                true -> xa_air_l_cont([err, "air-lower: __xa_setq requires var and expr"], Kstk, St);
                                                false ->
                                                    Nm = symbol_to_string(al_car(Args)),
                                                    Vh = xa_sb_get_val(Nm, Env),
                                                    case (not ((is_list(Vh) andalso Vh =/= []) andalso (al_car(Vh) =:= mut))) of
                                                        true -> xa_air_l_cont([err, ("air-lower: __xa_setq on non-mutable or unbound var " ++ Nm)], Kstk, St);
                                                        false -> xa_air_l_eval(al_nth(1, Args), Env, nil, 1, [['setq-val', al_nth(1, Vh), InTail, WantMv] | Kstk], St)
                                                    end
                                            end;
                                            false -> case (Hn =:= "__xa_raw_f64_struct") of
                                                true -> case (Argc < 1) of
                                                    true -> xa_air_l_cont([err, "air-lower: __xa_raw_f64_struct expects tag"], Kstk, St);
                                                    false -> xa_air_l_eval_args(al_cdr(Args), Env, 'raw-f64-struct', [al_car(Args), InTail, WantMv], Kstk, St)
                                                end;
                                                false -> case (Hn =:= "__xa_raw_i64_struct") of
                                                    true -> case (Argc < 1) of
                                                        true -> xa_air_l_cont([err, "air-lower: __xa_raw_i64_struct expects tag"], Kstk, St);
                                                        false -> xa_air_l_eval_args(al_cdr(Args), Env, 'raw-i64-struct', [al_car(Args), InTail, WantMv], Kstk, St)
                                                    end;
                                                    false -> case (Hn =:= "__xa_raw_f64_ref") of
                                                        true -> case (not (Argc =:= 2)) of
                                                            true -> xa_air_l_cont([err, "air-lower: __xa_raw_f64_ref expects 2 args"], Kstk, St);
                                                            false ->
                                                                IdxE = al_nth(1, Args),
                                                                Ci = case (is_number(IdxE) andalso (IdxE >= 1) andalso (IdxE =< 6)) of
                                                                    true -> IdxE;
                                                                    false -> nil
                                                                end,
                                                                EvalList = case (Ci =:= nil orelse Ci =:= []) of
                                                                    true -> Args;
                                                                    false -> [al_car(Args)]
                                                                end,
                                                                xa_air_l_eval_args(EvalList, Env, 'raw-f64-ref', [Ci, InTail, WantMv], Kstk, St)
                                                        end;
                                                        false -> case (Hn =:= "__xa_raw_i64_ref") of
                                                            true -> case (not (Argc =:= 2)) of
                                                                true -> xa_air_l_cont([err, "air-lower: __xa_raw_i64_ref expects 2 args"], Kstk, St);
                                                                false ->
                                                                    IdxE_1 = al_nth(1, Args),
                                                                    Ci_1 = case (is_number(IdxE_1) andalso (IdxE_1 >= 1) andalso (IdxE_1 =< 6)) of
                                                                        true -> IdxE_1;
                                                                        false -> nil
                                                                    end,
                                                                    EvalList_1 = case (Ci_1 =:= nil orelse Ci_1 =:= []) of
                                                                        true -> Args;
                                                                        false -> [al_car(Args)]
                                                                    end,
                                                                    xa_air_l_eval_args(EvalList_1, Env, 'raw-i64-ref', [Ci_1, InTail, WantMv], Kstk, St)
                                                            end;
                                                            false -> case ((Hn =:= "__xa_raw_f64_struct_p") orelse (Hn =:= "__xa_raw_i64_struct_p")) of
                                                                true -> Sub = case (Hn =:= "__xa_raw_f64_struct_p") of
                                                                    true -> 120;
                                                                    false -> 152
                                                                end,
                                                                case (not (Argc =:= 3)) of
                                                                    true -> xa_air_l_cont([err, ("air-lower: " ++ (Hn ++ " expects 3 args"))], Kstk, St);
                                                                    false ->
                                                                        Nf = al_nth(1, Args),
                                                                        TagSym = xa_air_l_unwrap_tag_sym(al_nth(2, Args)),
                                                                        case ((not is_number(Nf)) orelse is_float(Nf) orelse (Nf < 0) orelse (not al_truthy(xa_air_l_fixnum_fits((Nf + 1))))) of
                                                                            true -> xa_air_l_cont([err, ("air-lower: " ++ (Hn ++ " expects valid field count"))], Kstk, St);
                                                                            false -> case (not is_atom(TagSym)) of
                                                                                true -> xa_air_l_cont([err, ("air-lower: " ++ (Hn ++ " expects quoted symbol tag"))], Kstk, St);
                                                                                false -> xa_air_l_eval(al_nth(0, Args), Env, nil, 1, [['raw-struct-p', Sub, Nf, TagSym, InTail, WantMv] | Kstk], St)
                                                                            end
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "->>") of
                                                                    true -> case (Argc < 1) of
                                                                        true -> xa_air_l_cont([err, "air-lower: ->> requires at least 1 argument"], Kstk, St);
                                                                        false ->
                                                                            Vr = xa_air_l_validate_thread_steps(al_cdr(Args)),
                                                                            case al_truthy(xa_air_err_p(Vr)) of
                                                                                true -> xa_air_l_cont([err, al_cdr(Vr)], Kstk, St);
                                                                                false -> case al_null(al_cdr(Args)) of
                                                                                    true -> xa_air_l_eval(al_car(Args), Env, InTail, WantMv, Kstk, St);
                                                                                    false -> xa_air_l_eval(al_car(Args), Env, nil, 1, [['thread-step', al_cdr(Args), Env, InTail, WantMv] | Kstk], St)
                                                                                end
                                                                            end
                                                                    end;
                                                                    false -> case (Hn =:= "progn") of
                                                                        true -> xa_air_l_eval_seq(Args, Env, InTail, WantMv, Kstk, St);
                                                                        false -> case (Hn =:= "let") of
                                                                            true -> case (Argc < 1) of
                                                                                true -> xa_air_l_cont([err, "air-lower: let requires bindings"], Kstk, St);
                                                                                false -> case (not al_truthy(xa_air_proper_list_p(al_car(Args)))) of
                                                                                    true -> xa_air_l_cont([err, "air-lower: let bindings must be proper list"], Kstk, St);
                                                                                    false -> Cr = xa_air_l_check_let_binds(al_car(Args), #{}),
                                                                                    case al_truthy(xa_air_err_p(Cr)) of
                                                                                        true -> xa_air_l_cont([err, al_cdr(Cr)], Kstk, St);
                                                                                        false -> case al_null(al_car(Args)) of
                                                                                            true -> xa_air_l_eval_seq(al_cdr(Args), Env, InTail, WantMv, Kstk, St);
                                                                                            false -> B0 = xa_air_l_let_bind_name(al_car(al_car(Args))),
                                                                                            xa_air_l_eval(al_nth(1, B0), Env, nil, 1, [['let-rhs', al_car(B0), al_cdr(al_car(Args)), nil, al_cdr(Args), Env, InTail, WantMv] | Kstk], St)
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end;
                                                                            false -> case (Hn =:= "let*") of
                                                                                true -> case (Argc < 1) of
                                                                                    true -> xa_air_l_cont([err, "air-lower: let* requires bindings"], Kstk, St);
                                                                                    false -> case (not al_truthy(xa_air_proper_list_p(al_car(Args)))) of
                                                                                        true -> xa_air_l_cont([err, "air-lower: let* bindings must be proper list"], Kstk, St);
                                                                                        false -> case al_null(al_car(Args)) of
                                                                                            true -> xa_air_l_eval_seq(al_cdr(Args), Env, InTail, WantMv, Kstk, St);
                                                                                            false -> B0_1 = xa_air_l_let_bind_name(al_car(al_car(Args))),
                                                                                            case (B0_1 =:= nil orelse B0_1 =:= []) of
                                                                                                true -> xa_air_l_cont([err, "air-lower: malformed let* binding"], Kstk, St);
                                                                                                false ->
                                                                                                    K1 = case al_null(xa_air_l_st_setqnames(St)) of
                                                                                                        true -> Kstk;
                                                                                                        false -> [['restore-mkeys', xa_air_l_st_mutkeys(St)] | Kstk]
                                                                                                    end,
                                                                                                    xa_air_l_eval(al_nth(1, B0_1), Env, nil, 1, [['letstar-rhs', al_car(B0_1), al_cdr(al_car(Args)), al_cdr(Args), Env, InTail, WantMv] | K1], St)
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end;
                                                                                false -> case (Hn =:= "if") of
                                                                                    true -> case ((Argc < 2) orelse (Argc > 3)) of
                                                                                        true -> xa_air_l_cont([err, "air-lower: if expects 2 or 3 arguments"], Kstk, St);
                                                                                        false ->
                                                                                            Tst = al_nth(0, Args),
                                                                                            Thn = al_nth(1, Args),
                                                                                            Els = case (Argc =:= 3) of
                                                                                                true -> al_nth(2, Args);
                                                                                                false -> nil
                                                                                            end,
                                                                                            Brt = xa_air_l_fresh_blk("thn_", St),
                                                                                            ThnB = al_car(Brt),
                                                                                            Bre = xa_air_l_fresh_blk("els_", al_cdr(Brt)),
                                                                                            ElsB = al_car(Bre),
                                                                                            St1_1 = al_cdr(Bre),
                                                                                            xa_air_l_eval_cond(Tst, Env, ThnB, ElsB, true, true, [['if-after-test', ThnB, ElsB, Thn, Els, Env, InTail, WantMv] | Kstk], St1_1)
                                                                                    end;
                                                                                    false -> case (Hn =:= "cond") of
                                                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                                                            true ->
                                                                                                Nr = xa_air_l_emit_nil(St),
                                                                                                xa_air_l_return([ok, al_car(Nr)], InTail, WantMv, Kstk, al_cdr(Nr));
                                                                                            false ->
                                                                                                Brj = xa_air_l_fresh_blk("cdj_", St),
                                                                                                Jblk = al_car(Brj),
                                                                                                St1_2 = al_cdr(Brj),
                                                                                                xa_air_l_step_cond_clause(Args, Env, InTail, WantMv, Jblk, 0, Kstk, St1_2)
                                                                                        end;
                                                                                        false -> case (Hn =:= "case") of
                                                                                            true -> case (Argc < 1) of
                                                                                                true -> xa_air_l_cont([err, "air-lower: case expects subject"], Kstk, St);
                                                                                                false -> xa_air_l_eval(al_car(Args), Env, nil, 1, [['case-subj', al_cdr(Args), Env, InTail, WantMv] | Kstk], St)
                                                                                            end;
                                                                                            false -> case (Hn =:= "and") of
                                                                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                    true -> Tr = xa_air_l_emit_t(St),
                                                                                                    xa_air_l_return([ok, al_car(Tr)], InTail, WantMv, Kstk, al_cdr(Tr));
                                                                                                    false -> case al_null(al_cdr(Args)) of
                                                                                                        true -> xa_air_l_eval(al_car(Args), Env, InTail, WantMv, Kstk, St);
                                                                                                        false -> Brj_1 = xa_air_l_fresh_blk("anj_", St),
                                                                                                        Jblk_1 = al_car(Brj_1),
                                                                                                        St1_3 = al_cdr(Brj_1),
                                                                                                        xa_air_l_eval(al_car(Args), Env, nil, 1, [['and-next', al_cdr(Args), Env, InTail, WantMv, Jblk_1, 0] | Kstk], St1_3)
                                                                                                    end
                                                                                                end;
                                                                                                false -> case (Hn =:= "or") of
                                                                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                        true -> Nr_1 = xa_air_l_emit_nil(St),
                                                                                                        xa_air_l_return([ok, al_car(Nr_1)], InTail, WantMv, Kstk, al_cdr(Nr_1));
                                                                                                        false -> case al_null(al_cdr(Args)) of
                                                                                                            true -> xa_air_l_eval(al_car(Args), Env, InTail, WantMv, Kstk, St);
                                                                                                            false -> Brj_2 = xa_air_l_fresh_blk("orj_", St),
                                                                                                            Jblk_2 = al_car(Brj_2),
                                                                                                            St1_4 = al_cdr(Brj_2),
                                                                                                            xa_air_l_eval(al_car(Args), Env, nil, 1, [['or-next', al_cdr(Args), Env, InTail, WantMv, Jblk_2, 0] | Kstk], St1_4)
                                                                                                        end
                                                                                                    end;
                                                                                                    false -> case (Hn =:= "values") of
                                                                                                        true -> case (Argc > 8) of
                                                                                                            true -> xa_air_l_cont([err, "values: more than 8 return values not supported"], Kstk, St);
                                                                                                            false -> xa_air_l_eval_args(Args, Env, values, [InTail, WantMv], Kstk, St)
                                                                                                        end;
                                                                                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                                                            true -> case ((Argc < 2) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                                                                true -> xa_air_l_cont([err, "air-lower: mv-let requires var list and producer"], Kstk, St);
                                                                                                                false ->
                                                                                                                    Vars = al_car(Args),
                                                                                                                    Vr_1 = xa_air_l_check_mv_vars(Vars, #{}),
                                                                                                                    case al_truthy(xa_air_err_p(Vr_1)) of
                                                                                                                        true -> xa_air_l_cont([err, al_cdr(Vr_1)], Kstk, St);
                                                                                                                        false ->
                                                                                                                            Nv = xa_list_len(Vars),
                                                                                                                            Prod = al_nth(1, Args),
                                                                                                                            Body = al_cdr(al_cdr(Args)),
                                                                                                                            case (Nv > 8) of
                                                                                                                                true -> xa_air_l_cont([err, "air-lower: mv-let/bind exceeds max 8 values"], Kstk, St);
                                                                                                                                false ->
                                                                                                                                    xa_air_l_eval(Prod, Env, nil, case (Nv > 0) of
    true -> Nv;
    false -> 1
end, [['mvlet-prod', Vars, Nv, Body, Env, InTail, WantMv] | Kstk], St)
                                                                                                                            end
                                                                                                                    end
                                                                                                            end;
                                                                                                            false -> case (Hn =:= "with-arena") of
                                                                                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                                    true ->
                                                                                                                        Nr_2 = xa_air_l_emit_nil(St),
                                                                                                                        xa_air_l_return([ok, al_car(Nr_2)], InTail, WantMv, Kstk, al_cdr(Nr_2));
                                                                                                                    false ->
                                                                                                                        OldAd = xa_air_l_st_adepth(St),
                                                                                                                        St1_5 = xa_air_l_emit_0("h.arena.enter", nil, St),
                                                                                                                        St2 = xa_air_l_st_set_adepth(St1_5, al_wrap((OldAd + 1))),
                                                                                                                        Bmv = case al_truthy(InTail) of
                                                                                                                            true -> xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(St2));
                                                                                                                            false -> WantMv
                                                                                                                        end,
                                                                                                                        xa_air_l_eval_seq(Args, Env, nil, Bmv, [['arena-end', OldAd, InTail, WantMv] | Kstk], St2)
                                                                                                                end;
                                                                                                                false -> case (Hn =:= "catch-return") of
                                                                                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                                        true ->
                                                                                                                            Nr_3 = xa_air_l_emit_nil(St),
                                                                                                                            xa_air_l_return([ok, al_car(Nr_3)], InTail, WantMv, Kstk, al_cdr(Nr_3));
                                                                                                                        false ->
                                                                                                                            Bmv_1 = case al_truthy(InTail) of
                                                                                                                                true -> xa_air_l_retcnt_capacity(xa_air_l_st_retcnt(St));
                                                                                                                                false -> WantMv
                                                                                                                            end,
                                                                                                                            case (Bmv_1 > 8) of
                                                                                                                                true -> xa_air_l_cont([err, "air-lower: catch-return exceeds max 8 values"], Kstk, St);
                                                                                                                                false ->
                                                                                                                                    Brh_1 = xa_air_l_fresh_blk("ch_", St),
                                                                                                                                    Hblk = al_car(Brh_1),
                                                                                                                                    Brj_3 = xa_air_l_fresh_blk("cj_", al_cdr(Brh_1)),
                                                                                                                                    Jblk_3 = al_car(Brj_3),
                                                                                                                                    St1_6 = al_cdr(Brj_3),
                                                                                                                                    OldCs = xa_air_l_st_cstack(St1_6),
                                                                                                                                    CurAd = xa_air_l_st_adepth(St1_6),
                                                                                                                                    CatchMkeys = xa_air_l_st_mutkeys(St1_6),
                                                                                                                                    PreMvals = xa_air_l_st_mutvals(St1_6),
                                                                                                                                    St2_1 = xa_air_l_emit_0("h.catch.enter", [['blk-ref', Hblk, nil]], St1_6),
                                                                                                                                    Handler = case (Bmv_1 > 1) of
                                                                                                                                        true -> Hblk;
                                                                                                                                        false -> nil
                                                                                                                                    end,
                                                                                                                                    St3 = xa_air_l_st_set_cstack(St2_1, [[Jblk_3, CurAd, Bmv_1, CatchMkeys, Handler] | OldCs]),
                                                                                                                                    xa_air_l_eval_seq(Args, Env, nil, Bmv_1, [['catch-end', Hblk, Jblk_3, Bmv_1, OldCs, InTail, WantMv, CatchMkeys, PreMvals] | Kstk], St3)
                                                                                                                            end
                                                                                                                    end;
                                                                                                                    false -> case (Hn =:= "return-val") of
                                                                                                                        true -> Cs = xa_air_l_st_cstack(St),
                                                                                                                        case (Argc > 1) of
                                                                                                                            true -> xa_air_l_cont([err, "air-lower: return-val expects at most 1 arg"], Kstk, St);
                                                                                                                            false -> case (Args =:= nil orelse Args =:= []) of
                                                                                                                                true -> Nr_4 = xa_air_l_emit_nil(St),
                                                                                                                                xa_air_l_cont([ok, al_car(Nr_4)], [['ret-val-done'] | Kstk], al_cdr(Nr_4));
                                                                                                                                false -> case (not (Cs =:= nil orelse Cs =:= [])) of
                                                                                                                                    true -> Cmv = al_nth(2, al_car(Cs)),
                                                                                                                                    xa_air_l_eval(al_car(Args), Env, nil, Cmv, [['ret-val-done'] | Kstk], St);
                                                                                                                                    false -> Retm = xa_air_l_fnsigs_to_retmap(FnSigs),
                                                                                                                                    Rmv = xa_air_l_retcnt_capacity(xa_air_l_infer_expr_retcnt(al_car(Args), Env, Retm)),
                                                                                                                                    case (Rmv > 8) of
                                                                                                                                        true -> xa_air_l_cont([err, "air-lower: return-val exceeds max 8 return values"], Kstk, St);
                                                                                                                                        false -> xa_air_l_eval(al_car(Args), Env, nil, Rmv, [['ret-val-done'] | Kstk], St)
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end;
                                                                                                                        false -> Pr = xa_air_l_plan_call_opts(Hn, Argc, Args, Env, FnSigs, InTail, WantMv, xa_air_l_pure_clo_ok_p(St)),
                                                                                                                        case al_truthy(xa_air_err_p(Pr)) of
                                                                                                                            true -> xa_air_l_cont([err, al_cdr(Pr)], Kstk, St);
                                                                                                                            false ->
                                                                                                                                Plan = al_cdr(Pr),
                                                                                                                                Tag = al_nth(0, Plan),
                                                                                                                                Data = al_nth(1, Plan),
                                                                                                                                case (Tag =:= 'call-clo-sym') of
                                                                                                                                    true -> xa_air_l_eval_args([Hd | Args], Env, 'call-clo', Data, Kstk, St);
                                                                                                                                    false -> case ((Tag =:= 'prim-call-rt') andalso (al_nth(0, Data) =:= "rt_b_funcall") andalso (is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args))) andalso (not (al_car(Args) =:= true)) andalso al_truthy(begin
    Fnm = symbol_to_string(al_car(Args)),
    Sig = case (al_truthy(xa_bi_alias_p(Fnm)) orelse al_truthy(xa_sb_has_p(Fnm, Env))) of
        true -> nil;
        false -> xa_sb_get_val(Fnm, FnSigs)
    end,
    ((not (Sig =:= nil orelse Sig =:= [])) andalso (xa_list_len(al_cdr(Args)) =:= al_nth(0, Sig)))
end)) of
                                                                                                                                        true -> Fnm_1 = symbol_to_string(al_car(Args)),
                                                                                                                                        Sig_1 = xa_sb_get_val(Fnm_1, FnSigs),
                                                                                                                                        xa_air_l_eval_args(al_cdr(Args), Env, 'call-fn', [Fnm_1, al_nth(1, Sig_1), al_nth(2, Sig_1), InTail, WantMv, al_nth(3, Sig_1), al_nth(4, Sig_1)], Kstk, St);
                                                                                                                                        false -> case ((Tag =:= 'prim-call-rt') andalso (al_nth(0, Data) =:= "rt_b_apply") andalso al_truthy(InTail) andalso al_truthy(xa_air_l_apply_spread_p(Args, Env, FnSigs))) of
                                                                                                                                            true -> xa_air_l_eval([al_sym("__xa_b_funcall") | xa_air_l_apply_spread_args(Args, nil)], Env, InTail, WantMv, Kstk, St);
                                                                                                                                            false -> case ((Tag =:= 'prim-call-rt') andalso (Hn =:= "apply") andalso al_truthy(InTail) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_truthy(xa_air_proper_list_p(Args)) andalso (xa_list_len(Args) =< 7) andalso (xa_air_l_st_adepth(St) =:= 0) andalso al_null(xa_air_l_st_cstack(St)) andalso (al_truthy(xa_air_l_pure_clo_ok_p(St)) orelse (not al_null(al_nth(1, Data))) orelse al_truthy(xa_air_l_direct_callee_sym_p(al_car(Args), Env, FnSigs))) andalso al_truthy(begin
    Tg = xa_air_l_tail_retguard_kind(St),
    ((Tg =:= nil orelse Tg =:= []) orelse is_list(Tg))
end)) of
                                                                                                                                                true -> xa_air_l_eval(xa_air_l_apply_dispatch(Args, Env, FnSigs), Env, InTail, WantMv, Kstk, St);
                                                                                                                                                false -> case ((Tag =:= 'prim-call-rt') andalso (al_nth(0, Data) =:= "rt_b_f64") andalso (Argc =:= 1) andalso al_truthy(begin
    A0 = al_car(Args),
    case is_float(A0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case is_number(A0) of true -> xa_air_l_fixnum_fits(A0); false -> nil end end
end)) of
                                                                                                                                                    true -> A0_1 = al_car(Args),
                                                                                                                                                    R_1 = xa_air_l_emit_f64(case is_float(A0_1) of
    true -> A0_1;
    false -> al_f64(A0_1)
end, St),
                                                                                                                                                    xa_air_l_return([ok, al_car(R_1)], InTail, WantMv, Kstk, al_cdr(R_1));
                                                                                                                                                    false -> case ((Tag =:= 'prim-h') andalso ((al_nth(0, Data) =:= "h.fx.shl") orelse (al_nth(0, Data) =:= "h.fx.shr")) andalso (Argc =:= 2) andalso is_number(al_nth(1, Args)) andalso (not is_float(al_nth(1, Args))) andalso (not (al_nth(1, Args) =:= al_mod(al_nth(1, Args), 64)))) of
                                                                                                                                                        true -> xa_air_l_eval_args([al_car(Args), al_mod(al_nth(1, Args), 64)], Env, Tag, Data, Kstk, St);
                                                                                                                                                        false -> case ((Tag =:= 'prim-call-rt') andalso (al_nth(0, Data) =:= "rt_b_reverse") andalso (Argc =:= 1) andalso al_truthy(xa_air_l_fbip_var_p(0, al_car(Args), Env, St))) of
                                                                                                                                                            true -> xa_air_l_eval_args(Args, Env, 'prim-call-rt', ["rt_fbip_reverse", nil, InTail, WantMv], Kstk, St);
                                                                                                                                                            false -> case ((Tag =:= 'prim-h') andalso (al_nth(0, Data) =:= "h.map.put") andalso (Argc =:= 3) andalso al_truthy(xa_air_l_fbip_var_p(1, al_car(Args), Env, St))) of
                                                                                                                                                                true -> xa_air_l_eval_args(Args, Env, 'prim-call-rt', ["rt_fbip_map_put", nil, InTail, WantMv], Kstk, St);
                                                                                                                                                                false -> xa_air_l_eval_args(Args, Env, Tag, Data, Kstk, St)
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
                        end
                    end
            end
    end.

%% Test whether symbol expression `arg-expr` resolves in `env` to an unshadowed FBIP linear-ownership parameter
%% in slot `kind-idx` (0=rlin, 1=mlin) of the current function's FBIP table.
xa_air_l_fbip_var_p(KindIdx, ArgExpr, Env, St) ->
    Fb = xa_air_l_st_fbip(St),
    case ((Fb =:= nil orelse Fb =:= []) orelse (not is_atom(ArgExpr))) of
        true -> nil;
        false ->
            Fm = al_nth(KindIdx, Fb),
            case (Fm =:= nil orelse Fm =:= []) of
                true -> nil;
                false ->
                    Vh = xa_sb_get_val(symbol_to_string(ArgExpr), Env),
                    case is_list(Vh) of true -> xa_sb_has_p(Vh, Fm); false -> nil end
            end
    end.

%% Map a list of certified FBIP parameter names through the function's entry environment into SSA-name lookup maps.
xa_air_l_fbip_bind_map(Pnames, Env, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Acc;
        false ->
            Vh = xa_sb_get_val(al_car(Pnames), Env),
            xa_air_l_fbip_bind_map(al_cdr(Pnames), Env, case is_list(Vh) of
    true -> xa_sb_put(Vh, true, Acc);
    false -> Acc
end)
    end.

%% Collect certified FBIP linear-ownership parameter names `(rlin-names mlin-names)` for `fname` from `-O2` `lintbl`.
xa_air_l_cmod_fbip_pnames_loop(Fname, Pnames, Cmod, RAcc, MAcc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true ->
            case ((RAcc =:= nil orelse RAcc =:= []) andalso (MAcc =:= nil orelse MAcc =:= [])) of
                true -> nil;
                false -> [RAcc, MAcc]
            end;
        false ->
            Pn = al_car(Pnames),
            xa_air_l_cmod_fbip_pnames_loop(Fname, al_cdr(Pnames), Cmod, case al_truthy(xa_o2_param_rlin_p(Fname, Pn, Cmod)) of
    true -> [Pn | RAcc];
    false -> RAcc
end, case al_truthy(xa_o2_param_mlin_p(Fname, Pn, Cmod)) of
    true -> [Pn | MAcc];
    false -> MAcc
end)
    end.

%% Desugar of a tail (apply f p1..pk L) with runtime list L. f/p/L are evaluated once, in order.
%% Synthesize a numbered temporary symbol (`pfx + i`) used in tail `apply` desugaring.
xa_air_l_ap_sym(Pfx, I) ->
    al_sym((Pfx ++ number_to_string(I))).

%% Generate a list of `n` numbered temporary parameter symbols for tail `apply` prefix arguments.
xa_air_l_ap_names(Pfx, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_ap_names(Pfx, al_wrap((I + 1)), N, [xa_air_l_ap_sym(Pfx, I) | Acc])
    end.

%% Pair temporary symbols with prefix argument expressions into `let*` binding forms.
xa_air_l_ap_binds(Names, Exprs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_ap_binds(al_cdr(Names), al_cdr(Exprs), [[al_car(Names), al_car(Exprs)] | Acc])
    end.

%% (cdr^i lv)
%% Build nested `__xa_b_cdr` calls indexing the i-th tail of a runtime `apply` argument list.
xa_air_l_ap_tail_expr(Lv, I) ->
    case (I =:= 0) of
        true -> Lv;
        false -> xa_air_l_ap_tail_expr([al_sym("__xa_b_cdr"), Lv], al_wrap((I - 1)))
    end.

%% Build `(__xa_b_car (cdr^i lv))` extraction forms for elements `0..n-1` of a runtime `apply` list.
xa_air_l_ap_elems(Lv, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_ap_elems(Lv, al_wrap((I + 1)), N, [[al_sym("__xa_b_car"), xa_air_l_ap_tail_expr(Lv, I)] | Acc])
    end.

%% Build `(__xa_b_pairp (cdr^i lv))` guards verifying a runtime `apply` list has at least `n` cons cells.
xa_air_l_ap_pairs(Lv, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_ap_pairs(Lv, al_wrap((I + 1)), N, [[al_sym("__xa_b_pairp"), xa_air_l_ap_tail_expr(Lv, I)] | Acc])
    end.

%% Construct one `cond` branch matching an exact `n`-element runtime list and tail-calling via `__xa_b_funcall`.
xa_air_l_ap_clause(Fv, Pnames, Lv, N) ->
    [[al_sym("and") | (xa_air_l_ap_pairs(Lv, 0, N, nil) ++ [[al_sym("__xa_b_null"), xa_air_l_ap_tail_expr(Lv, N)]])], [al_sym("__xa_b_funcall") | [Fv | (Pnames ++ xa_air_l_ap_elems(Lv, 0, N, nil))]]].

%% Generate `cond` dispatch clauses for runtime `apply` list lengths from `n` up to `max`.
xa_air_l_ap_clauses(Fv, Pnames, Lv, N, Max, Acc) ->
    case (N > Max) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_ap_clauses(Fv, Pnames, Lv, al_wrap((N + 1)), Max, [xa_air_l_ap_clause(Fv, Pnames, Lv, N) | Acc])
    end.

%% Desugar a tail `(apply f p1..pk L)` into a `let*` + `cond` dispatching list lengths up to 6 total args
%% to guaranteed tail `__xa_b_funcall` calls.
xa_air_l_apply_dispatch(Args, Env, FnSigs) ->
    F = al_car(Args),
    K = al_wrap((xa_list_len(Args) - 2)),
    Ps = al_cdr(lists:reverse(al_cdr(lists:reverse(Args)))),
    Lexpr = al_car(lists:reverse(Args)),
    Direct = xa_air_l_direct_callee_sym_p(F, Env, FnSigs),
    Fsym = al_sym("__xa_ap_f"),
    Fv = case al_truthy(Direct) of
        true -> F;
        false -> Fsym
    end,
    Pnames = xa_air_l_ap_names("__xa_ap_a", 0, K, nil),
    Lv = al_sym("__xa_ap_l"),
    Binds = (case al_truthy(Direct) of
    true -> nil;
    false -> [[Fsym, F]]
end ++ (xa_air_l_ap_binds(Pnames, Ps, nil) ++ [[Lv, Lexpr]])),
    Clauses = xa_air_l_ap_clauses(Fv, Pnames, Lv, 0, al_wrap((6 - K)), nil),
    Fallback = [1, [al_sym("__xa_b_apply") | [Fv | (Pnames ++ [Lv])]]],
    [al_sym("let*"), Binds, [al_sym("cond") | (Clauses ++ [Fallback])]].

%% (apply f p... (list e...)) whose last argument is a literal (list ...) call of the builtin list
xa_air_l_apply_spread_p(Args, Env, FnSigs) ->
    case (is_list(Args) andalso Args =/= []) of true -> case al_pairp(al_cdr(Args)) of true -> case al_truthy(xa_air_proper_list_p(Args)) of true -> begin
        L = al_car(lists:reverse(Args)),
        case (is_list(L) andalso L =/= []) of true -> case al_truthy(xa_air_proper_list_p(L)) of true -> (is_atom(al_car(L)) andalso (symbol_to_string(al_car(L)) =:= "list") andalso al_null(xa_sb_has_p("list", Env)) andalso al_null(xa_sb_has_p("list", FnSigs)) andalso (al_wrap((xa_list_len(Args) + xa_list_len(al_cdr(L)))) =< 1031)); false -> nil end; false -> nil end
    end; false -> nil end; false -> nil end; false -> nil end.

%% Splice the trailing literal `(list ...)` elements directly into the preceding `apply` argument list.
xa_air_l_apply_spread_args(Args, Acc) ->
    case al_null(al_cdr(Args)) of
        true -> (lists:reverse(Acc) ++ al_cdr(al_car(Args)));
        false -> xa_air_l_apply_spread_args(al_cdr(Args), [al_car(Args) | Acc])
    end.

%% Populate a `name -> retcnt` map by iterating over all keys of the module function signature table.
xa_air_l_fnsigs_retmap_keys(Ks, FnSigs, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            Sig = xa_sb_get_val(K, FnSigs),
            xa_air_l_fnsigs_retmap_keys(al_cdr(Ks), FnSigs, xa_sb_put(K, al_nth(1, Sig), M))
    end.

%% Project the module `fn-sigs` table down to a `name -> retcnt` map for return-arity inference.
xa_air_l_fnsigs_to_retmap(FnSigs) ->
    xa_air_l_fnsigs_retmap_keys(maps:keys(FnSigs), FnSigs, #{}).

%% Check whether a symbol name denotes any recognized builtin or primitive (used for first-class builtin
%% closure references and purity checks).
xa_air_l_builtin_sym_p(Hn) ->
    ((not al_null(xa_air_l_pred_kind(Hn))) orelse (not al_null(xa_air_l_cmp_op(Hn))) orelse (not al_null(xa_air_l_unary_h_op(Hn))) orelse (not al_null(xa_air_l_compound_pair_ops(Hn))) orelse (not al_null(xa_air_l_binary_h_op(Hn))) orelse (not al_null(xa_air_l_ternary_h_op(Hn))) orelse (not al_null(xa_air_l_rt_builtin(Hn))) orelse (Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/") orelse (Hn =:= "fx-") orelse (Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "map") orelse (Hn =:= "cat") orelse (Hn =:= "string-append") orelse (Hn =:= "not") orelse (Hn =:= "null") orelse (Hn =:= "error") orelse (Hn =:= "__xa_contract_fail")).

%% Main AST expression lowering entry: emit constants, resolve variables/functions/builtins as values, or
%% dispatch list forms to `xa-air-l-eval-call`.
xa_air_l_eval(Expr, Env, InTail, WantMv, Kstk, St) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> R = xa_air_l_emit_nil(St),
        xa_air_l_return([ok, al_car(R)], InTail, WantMv, Kstk, al_cdr(R));
        false -> case ((Expr =:= true) andalso al_null(xa_sb_has_p("t", Env))) of
            true -> R_1 = xa_air_l_emit_t(St),
            xa_air_l_return([ok, al_car(R_1)], InTail, WantMv, Kstk, al_cdr(R_1));
            false -> case is_number(Expr) of
                true -> R_2 = xa_air_l_emit_int(Expr, St),
                xa_air_l_return([ok, al_car(R_2)], InTail, WantMv, Kstk, al_cdr(R_2));
                false -> case is_float(Expr) of
                    true -> R_3 = xa_air_l_emit_f64(Expr, St),
                    xa_air_l_return([ok, al_car(R_3)], InTail, WantMv, Kstk, al_cdr(R_3));
                    false -> case is_list(Expr) of
                        true -> R_4 = xa_air_l_emit_str_const(Expr, St),
                        xa_air_l_return([ok, al_car(R_4)], InTail, WantMv, Kstk, al_cdr(R_4));
                        false -> case (is_tuple(Expr) andalso element(1, Expr) =:= al_vec) of
                            true -> R_5 = xa_air_l_emit_vec_data(Expr, St),
                            xa_air_l_return([ok, al_car(R_5)], InTail, WantMv, Kstk, al_cdr(R_5));
                            false -> case is_atom(Expr) of
                                true -> Nm = symbol_to_string(Expr),
                                IsAlias = xa_bi_alias_p(Nm),
                                Bnm = case al_truthy(IsAlias) of
                                    true -> xa_bi_name(Nm);
                                    false -> Nm
                                end,
                                Vh = case al_truthy(IsAlias) of
                                    true -> nil;
                                    false -> xa_sb_get_val(Nm, Env)
                                end,
                                Fh = case al_truthy(IsAlias) of
                                    true -> nil;
                                    false -> xa_sb_get_val(Nm, xa_air_l_st_fnsigs(St))
                                end,
                                case (not (Vh =:= nil orelse Vh =:= [])) of
                                    true -> xa_air_l_return([ok, xa_air_l_lookup_var(Vh, St)], InTail, WantMv, Kstk, St);
                                    false -> case (not (Fh =:= nil orelse Fh =:= [])) of
                                        true -> Fcaps = al_nth(2, Fh),
                                        Attrs = xa_air_l_caps_attrs(Fcaps),
                                        St0 = xa_air_l_st_add_cap(St, Fcaps),
                                        R_6 = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", [['imm-sym', Nm]], Attrs, St0),
                                        xa_air_l_return([ok, al_car(R_6)], InTail, WantMv, Kstk, al_cdr(R_6));
                                        false -> case al_truthy(xa_air_l_builtin_sym_p(Bnm)) of
                                            true -> Bi = xa_air_l_rt_builtin(Bnm),
                                            Cap = case (Bi =:= nil orelse Bi =:= []) of
                                                true -> xa_op_required_cap(Bnm);
                                                false -> al_nth(3, Bi)
                                            end,
                                            Attrs_1 = case (Cap =:= nil orelse Cap =:= []) of
                                                true -> nil;
                                                false -> [["cap", Cap]]
                                            end,
                                            St0_1 = case (Cap =:= nil orelse Cap =:= []) of
                                                true -> St;
                                                false -> xa_air_l_st_add_cap(St, xa_air_cap_bit(Cap))
                                            end,
                                            R_7 = xa_air_l_emit1_attrs("clo", "val", "h.clo.new", [['imm-sym', Nm]], Attrs_1, St0_1),
                                            xa_air_l_return([ok, al_car(R_7)], InTail, WantMv, Kstk, al_cdr(R_7));
                                            false -> case (Nm =:= "t") of
                                                true -> R_8 = xa_air_l_emit_t(St),
                                                xa_air_l_return([ok, al_car(R_8)], InTail, WantMv, Kstk, al_cdr(R_8));
                                                false -> case (Nm =:= "nil") of
                                                    true -> R_9 = xa_air_l_emit_nil(St),
                                                    xa_air_l_return([ok, al_car(R_9)], InTail, WantMv, Kstk, al_cdr(R_9));
                                                    false -> xa_air_l_cont([err, ("Unbound variable: " ++ Nm)], Kstk, St)
                                                end
                                            end
                                        end
                                    end
                                end;
                                false -> case (is_list(Expr) andalso Expr =/= []) of
                                    true -> xa_air_l_eval_call(Expr, Env, InTail, WantMv, Kstk, St);
                                    false -> xa_air_l_cont([err, "air-lower: unsupported expression form"], Kstk, St)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Identify continuation frame tags that simply propagate an already-terminated (`term`) control-flow
%% result upward without emitting dead code.
xa_air_l_cont_term_pass_p(Tag) ->
    ((Tag =:= seq) orelse (Tag =:= 'args-next') orelse (Tag =:= 'thread-step') orelse (Tag =:= 'let-rhs') orelse (Tag =:= 'letstar-rhs') orelse (Tag =:= 'mvlet-prod') orelse (Tag =:= 'setq-val') orelse (Tag =:= 'cond-val') orelse (Tag =:= 'cond-null') orelse (Tag =:= 'cond-cmp-l') orelse (Tag =:= 'cond-cmp-r') orelse (Tag =:= 'cond-is') orelse (Tag =:= 'case-subj') orelse (Tag =:= 'ret-val-done') orelse (Tag =:= 'val-null') orelse (Tag =:= 'val-is') orelse (Tag =:= 'val-cmp') orelse (Tag =:= 'bin-with-val') orelse (Tag =:= pair2) orelse (Tag =:= 'raw-struct-p')).

%% Lower `__xa_raw_{f64,i64}_struct_p`: emit short-circuiting kind, length (`nf + 1`), and slot-0 tag
%% checks returning `t` or `nil`.
xa_air_l_emit_raw_struct_p(V, Sub, Nf, TagSym, InTail, WantMv, Rem, St) ->
    KindStr = case (Sub =:= 120) of
        true -> "raw-f64-struct";
        false -> "raw-i64-struct"
    end,
    Kr = xa_air_l_emit1("rk", "b1", "h.is", [['imm-kind', KindStr], [var, V]], St),
    Bl = xa_air_l_fresh_blk("rsl_", al_cdr(Kr)),
    Bt = xa_air_l_fresh_blk("rst_", al_cdr(Bl)),
    Bok = xa_air_l_fresh_blk("rso_", al_cdr(Bt)),
    Bf = xa_air_l_fresh_blk("rsf_", al_cdr(Bok)),
    Bj = xa_air_l_fresh_blk("rsj_", al_cdr(Bf)),
    St1 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Kr), al_car(Bl), al_car(Bf), al_cdr(Bj)), al_cdr(Bj)),
    St2 = xa_air_l_open_blk_mut(al_car(Bl), nil, nil, St1),
    Lnr = xa_air_l_emit1("rln", "val", "h.vec.len", [[var, V]], St2),
    Exr = xa_air_l_emit_int(al_wrap((Nf + 1)), al_cdr(Lnr)),
    Lck = xa_air_l_emit1("rlk", "b1", "h.fx.eq", [[var, al_car(Lnr)], [var, al_car(Exr)]], al_cdr(Exr)),
    St3 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Lck), al_car(Bt), al_car(Bf), al_cdr(Lck)), al_cdr(Lck)),
    St4 = xa_air_l_open_blk_mut(al_car(Bt), nil, nil, St3),
    Zr = xa_air_l_emit_int(0, St4),
    T0r = xa_air_l_emit1("rt0_", "val", "h.vec.ref", [[var, V], [var, al_car(Zr)]], al_cdr(Zr)),
    Tgr = xa_air_l_quote_eval(TagSym, al_cdr(T0r)),
    Tck = xa_air_l_emit1("rtk", "b1", "h.eq", [[var, al_car(T0r)], [var, al_car(Tgr)]], al_cdr(Tgr)),
    St5 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Tck), al_car(Bok), al_car(Bf), al_cdr(Tck)), al_cdr(Tck)),
    St6 = xa_air_l_open_blk_mut(al_car(Bok), nil, nil, St5),
    Tvr = xa_air_l_emit_t(St6),
    St7 = xa_air_l_close_blk(xa_air_l_jump_term(al_car(Bj), [al_car(Tvr)], al_cdr(Tvr)), al_cdr(Tvr)),
    St8 = xa_air_l_open_blk_mut(al_car(Bf), nil, nil, St7),
    Nvr = xa_air_l_emit_nil(St8),
    St9 = xa_air_l_close_blk(xa_air_l_jump_term(al_car(Bj), [al_car(Nvr)], al_cdr(Nvr)), al_cdr(Nvr)),
    Vr = xa_air_l_fresh_vals_loop("mr_", 1, St9, nil),
    Pnames = al_car(Vr),
    Jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Pnames, nil), nil),
    St10 = xa_air_l_open_blk_mut(al_car(Bj), Jparams, nil, al_cdr(Vr)),
    xa_air_l_return([ok, al_car(Pnames)], InTail, WantMv, Rem, St10).

%% Tail-recursive continuation-machine dispatcher resuming every suspended lowering step
%% (`seq`, args, `->>`, bindings, `setq`, `while`, conditionals, `with-arena`, `catch-return`).
xa_air_l_cont(Vres, Kstk, St) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> [Vres | St];
        false -> case (al_car(Vres) =:= err) of
            true -> [Vres | St];
            false -> Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Tag = al_car(Fr),
            case ((al_car(Vres) =:= term) andalso al_truthy(xa_air_l_cont_term_pass_p(Tag))) of
                true -> xa_air_l_cont(Vres, Rem, St);
                false -> case (Tag =:= 'restore-mkeys') of
                    true -> St1 = xa_air_l_st_set_mut(St, al_nth(1, Fr), xa_air_l_st_mutvals(St), xa_air_l_st_mutid(St)),
                    xa_air_l_cont(Vres, Rem, St1);
                    false -> case (Tag =:= seq) of
                        true -> xa_air_l_eval_seq(al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr), Rem, St);
                        false -> case (Tag =:= 'args-next') of
                            true -> Todo = al_nth(1, Fr),
                            Env = al_nth(2, Fr),
                            Done = [al_nth(1, Vres) | al_nth(3, Fr)],
                            Ctag = al_nth(4, Fr),
                            Cdata = al_nth(5, Fr),
                            LastVs = al_nth(6, Fr),
                            case (Todo =:= nil orelse Todo =:= []) of
                                true -> xa_air_l_finish_args(Ctag, Cdata, xa_append_fast(lists:reverse(Done), LastVs), Env, Rem, St);
                                false -> xa_air_l_eval(al_car(Todo), Env, nil, 1, [['args-next', al_cdr(Todo), Env, Done, Ctag, Cdata, LastVs] | Rem], St)
                            end;
                            false -> case (Tag =:= 'thread-step') of
                                true -> Steps = al_nth(1, Fr),
                                Env_1 = al_nth(2, Fr),
                                InTail = al_nth(3, Fr),
                                WantMv = al_nth(4, Fr),
                                Step = al_car(Steps),
                                Rsteps = al_cdr(Steps),
                                case (Rsteps =:= nil orelse Rsteps =:= []) of
                                    true -> xa_air_l_eval_thread_step(Step, al_nth(1, Vres), Env_1, InTail, WantMv, Rem, St);
                                    false -> xa_air_l_eval_thread_step(Step, al_nth(1, Vres), Env_1, nil, 1, [['thread-step', Rsteps, Env_1, InTail, WantMv] | Rem], St)
                                end;
                                false -> case (Tag =:= 'let-rhs') of
                                    true -> Nm = al_nth(1, Fr),
                                    Todo_1 = al_nth(2, Fr),
                                    Done_1 = [[Nm | al_nth(1, Vres)] | al_nth(3, Fr)],
                                    Body = al_nth(4, Fr),
                                    Env_2 = al_nth(5, Fr),
                                    InTail_1 = al_nth(6, Fr),
                                    WantMv_1 = al_nth(7, Fr),
                                    case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                        true ->
                                            OldMkeys = xa_air_l_st_mutkeys(St),
                                            Br = xa_air_l_bind_parallel_env_st(lists:reverse(Done_1), Env_2, St),
                                            Nenv = al_car(Br),
                                            St1_1 = al_cdr(Br),
                                            Rem1 = case (xa_list_len(xa_air_l_st_mutkeys(St1_1)) =:= xa_list_len(OldMkeys)) of
                                                true -> Rem;
                                                false -> [['restore-mkeys', OldMkeys] | Rem]
                                            end,
                                            xa_air_l_eval_seq(Body, Nenv, InTail_1, WantMv_1, Rem1, St1_1);
                                        false ->
                                            Bn = xa_air_l_let_bind_name(al_car(Todo_1)),
                                            xa_air_l_eval(al_nth(1, Bn), Env_2, nil, 1, [['let-rhs', al_car(Bn), al_cdr(Todo_1), Done_1, Body, Env_2, InTail_1, WantMv_1] | Rem], St)
                                    end;
                                    false -> case (Tag =:= 'letstar-rhs') of
                                        true -> Nm_1 = al_nth(1, Fr),
                                        Todo_2 = al_nth(2, Fr),
                                        Body_1 = al_nth(3, Fr),
                                        Br_1 = xa_air_l_bind_lex(Nm_1, al_nth(1, Vres), al_nth(4, Fr), St),
                                        Nenv_1 = al_car(Br_1),
                                        St1_2 = al_cdr(Br_1),
                                        InTail_2 = al_nth(5, Fr),
                                        WantMv_2 = al_nth(6, Fr),
                                        case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                            true -> xa_air_l_eval_seq(Body_1, Nenv_1, InTail_2, WantMv_2, Rem, St1_2);
                                            false ->
                                                Bn_1 = xa_air_l_let_bind_name(al_car(Todo_2)),
                                                case (Bn_1 =:= nil orelse Bn_1 =:= []) of
                                                    true -> xa_air_l_cont([err, "air-lower: malformed let* binding"], Rem, St1_2);
                                                    false -> xa_air_l_eval(al_nth(1, Bn_1), Nenv_1, nil, 1, [['letstar-rhs', al_car(Bn_1), al_cdr(Todo_2), Body_1, Nenv_1, InTail_2, WantMv_2] | Rem], St1_2)
                                                end
                                        end;
                                        false -> case (Tag =:= 'mvlet-prod') of
                                            true -> Vars = al_nth(1, Fr),
                                            Nv = al_nth(2, Fr),
                                            Body_2 = al_nth(3, Fr),
                                            Env_3 = al_nth(4, Fr),
                                            InTail_3 = al_nth(5, Fr),
                                            WantMv_3 = al_nth(6, Fr),
                                            Pr = xa_air_l_res_to_vars(Vres, Nv, St),
                                            OldMkeys_1 = xa_air_l_st_mutkeys(al_cdr(Pr)),
                                            Br_2 = xa_air_l_bind_mv_env_st(Vars, al_car(Pr), Env_3, al_cdr(Pr)),
                                            Nenv_2 = al_car(Br_2),
                                            St1_3 = al_cdr(Br_2),
                                            Rem1_1 = case (xa_list_len(xa_air_l_st_mutkeys(St1_3)) =:= xa_list_len(OldMkeys_1)) of
                                                true -> Rem;
                                                false -> [['restore-mkeys', OldMkeys_1] | Rem]
                                            end,
                                            xa_air_l_eval_seq(Body_2, Nenv_2, InTail_3, WantMv_3, Rem1_1, St1_3);
                                            false -> case (Tag =:= 'setq-val') of
                                                true -> Mkey = al_nth(1, Fr),
                                                InTail_4 = al_nth(2, Fr),
                                                WantMv_4 = al_nth(3, Fr),
                                                V = al_nth(1, Vres),
                                                St1_4 = xa_air_l_st_set_mut(St, xa_air_l_st_mutkeys(St), xa_sb_put(Mkey, V, xa_air_l_st_mutvals(St)), xa_air_l_st_mutid(St)),
                                                xa_air_l_return([ok, V], InTail_4, WantMv_4, Rem, St1_4);
                                                false -> case (Tag =:= 'while-after-cond') of
                                                    true -> case (al_car(Vres) =:= term) of
                                                        true -> xa_air_l_cont(Vres, Rem, St);
                                                        false ->
                                                            BodyB = al_nth(1, Fr),
                                                            ExitB = al_nth(2, Fr),
                                                            Body_3 = al_nth(3, Fr),
                                                            InTail_5 = al_nth(5, Fr),
                                                            WantMv_5 = al_nth(6, Fr),
                                                            HdrB = al_nth(7, Fr),
                                                            Rinfo = al_nth(1, Vres),
                                                            Ht = al_nth(2, Vres),
                                                            Hf = al_nth(3, Vres),
                                                            Tenv = al_nth(4, Vres),
                                                            Fenv = al_nth(5, Vres),
                                                            case al_truthy(Ht) of
                                                                true -> St1_5 = xa_air_l_open_blk_mut(BodyB, nil, nil, St),
                                                                Ar = xa_air_l_apply_refine(BodyB, Rinfo, Tenv, St1_5),
                                                                xa_air_l_eval_seq(Body_3, al_car(Ar), nil, 1, [['while-after-body', HdrB, ExitB, Hf, InTail_5, WantMv_5, Fenv, Rinfo] | Rem], al_cdr(Ar));
                                                                false -> case al_truthy(Hf) of
                                                                    true -> St1_6 = xa_air_l_open_blk_mut(ExitB, nil, nil, St),
                                                                    Ar_1 = xa_air_l_apply_refine(ExitB, Rinfo, Fenv, St1_6),
                                                                    Nr = xa_air_l_emit_nil(al_cdr(Ar_1)),
                                                                    xa_air_l_return([ok, al_car(Nr)], InTail_5, WantMv_5, Rem, al_cdr(Nr));
                                                                    false -> xa_air_l_cont([term], Rem, St)
                                                                end
                                                            end
                                                    end;
                                                    false -> case (Tag =:= 'while-after-body') of
                                                        true -> HdrB_1 = al_nth(1, Fr),
                                                        ExitB_1 = al_nth(2, Fr),
                                                        Hf_1 = al_nth(3, Fr),
                                                        InTail_6 = al_nth(4, Fr),
                                                        WantMv_6 = al_nth(5, Fr),
                                                        St1_7 = case (al_car(Vres) =:= term) of
                                                            true -> St;
                                                            false -> xa_air_l_close_blk(xa_air_l_jump_term(HdrB_1, nil, St), St)
                                                        end,
                                                        case (Hf_1 =:= nil orelse Hf_1 =:= []) of
                                                            true -> xa_air_l_cont([term], Rem, St1_7);
                                                            false ->
                                                                St2 = xa_air_l_open_blk_mut(ExitB_1, nil, nil, St1_7),
                                                                Nr_1 = xa_air_l_emit_nil(St2),
                                                                xa_air_l_return([ok, al_car(Nr_1)], InTail_6, WantMv_6, Rem, al_cdr(Nr_1))
                                                        end;
                                                        false -> case (Tag =:= 'cond-swap') of
                                                            true -> case (al_car(Vres) =:= term) of
                                                                true -> xa_air_l_cont(Vres, Rem, St);
                                                                false -> xa_air_l_cont(['cond-done', al_nth(1, Vres), al_nth(3, Vres), al_nth(2, Vres), al_nth(5, Vres), al_nth(4, Vres)], Rem, St)
                                                            end;
                                                            false -> case (Tag =:= 'cond-val') of
                                                                true -> Tv = al_nth(1, Vres),
                                                                Tb = al_nth(1, Fr),
                                                                Fb = al_nth(2, Fr),
                                                                Env_4 = al_nth(3, Fr),
                                                                Rc = xa_air_l_emit1("c", "b1", "h.null?", [[var, Tv]], St),
                                                                St1_8 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc), Fb, Tb, al_cdr(Rc)), al_cdr(Rc)),
                                                                xa_air_l_cont(['cond-done', nil, true, true, Env_4, Env_4], Rem, St1_8);
                                                                false -> case (Tag =:= 'cond-null') of
                                                                    true -> Tv_1 = al_nth(1, Vres),
                                                                    Tb_1 = al_nth(1, Fr),
                                                                    Fb_1 = al_nth(2, Fr),
                                                                    Env_5 = al_nth(3, Fr),
                                                                    Rc_1 = xa_air_l_emit1("c", "b1", "h.null?", [[var, Tv_1]], St),
                                                                    St1_9 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_1), Tb_1, Fb_1, al_cdr(Rc_1)), al_cdr(Rc_1)),
                                                                    xa_air_l_cont(['cond-done', nil, true, true, Env_5, Env_5], Rem, St1_9);
                                                                    false -> case (Tag =:= 'cond-cmp-l') of
                                                                        true -> Cop = al_nth(1, Fr),
                                                                        E2 = al_nth(2, Fr),
                                                                        Env_6 = al_nth(3, Fr),
                                                                        Tb_2 = al_nth(4, Fr),
                                                                        Fb_2 = al_nth(5, Fr),
                                                                        xa_air_l_eval(E2, Env_6, nil, 1, [['cond-cmp-r', Cop, al_nth(1, Vres), Tb_2, Fb_2, Env_6] | Rem], St);
                                                                        false -> case (Tag =:= 'cond-cmp-r') of
                                                                            true -> Cop_1 = al_nth(1, Fr),
                                                                            V1 = al_nth(2, Fr),
                                                                            V2 = al_nth(1, Vres),
                                                                            Tb_3 = al_nth(3, Fr),
                                                                            Fb_3 = al_nth(4, Fr),
                                                                            Env_7 = al_nth(5, Fr),
                                                                            Rc_2 = xa_air_l_emit1("c", "b1", Cop_1, [[var, V1], [var, V2]], St),
                                                                            St1_10 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_2), Tb_3, Fb_3, al_cdr(Rc_2)), al_cdr(Rc_2)),
                                                                            xa_air_l_cont(['cond-done', nil, true, true, Env_7, Env_7], Rem, St1_10);
                                                                            false -> case (Tag =:= 'cond-is') of
                                                                                true -> Pk = al_nth(1, Fr),
                                                                                RefSym = al_nth(2, Fr),
                                                                                Tb_4 = al_nth(3, Fr),
                                                                                Fb_4 = al_nth(4, Fr),
                                                                                Env_8 = al_nth(5, Fr),
                                                                                Va = al_nth(1, Vres),
                                                                                Rc_3 = xa_air_l_emit1("c", "b1", "h.is", [['imm-kind', Pk], [var, Va]], St),
                                                                                St1_11 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_3), Tb_4, Fb_4, al_cdr(Rc_3)), al_cdr(Rc_3)),
                                                                                Rinfo_1 = case (RefSym =:= nil orelse RefSym =:= []) of
                                                                                    true -> nil;
                                                                                    false -> [Tb_4, RefSym, Va, Pk]
                                                                                end,
                                                                                xa_air_l_cont(['cond-done', Rinfo_1, true, true, Env_8, Env_8], Rem, St1_11);
                                                                                false -> case (Tag =:= 'cond-and-next') of
                                                                                    true -> case (al_car(Vres) =:= term) of
                                                                                        true -> xa_air_l_cont(Vres, Rem, St);
                                                                                        false -> case al_null(al_nth(2, Vres)) of
                                                                                            true -> xa_air_l_cont(['cond-done', nil, nil, al_nth(3, Vres), al_nth(3, Fr), al_nth(3, Fr)], Rem, St);
                                                                                            false -> Nxt = al_nth(1, Fr),
                                                                                            Args = al_nth(2, Fr),
                                                                                            Env_9 = al_nth(3, Fr),
                                                                                            Tb_5 = al_nth(4, Fr),
                                                                                            Fb_5 = al_nth(5, Fr),
                                                                                            At = al_nth(6, Fr),
                                                                                            Af = al_nth(7, Fr),
                                                                                            Rinfo_2 = al_nth(1, Vres),
                                                                                            HadF = al_nth(3, Vres),
                                                                                            St1_12 = xa_air_l_open_blk_mut(Nxt, nil, nil, St),
                                                                                            Ar_2 = xa_air_l_apply_refine(Nxt, Rinfo_2, al_nth(4, Vres), St1_12),
                                                                                            Env1 = al_car(Ar_2),
                                                                                            St2_1 = al_cdr(Ar_2),
                                                                                            case al_null(al_cdr(Args)) of
                                                                                                true -> xa_air_l_eval_cond(al_car(Args), Env1, Tb_5, Fb_5, At, nil, [['cond-join-hf', HadF, Env_9] | Rem], St2_1);
                                                                                                false ->
                                                                                                    Br_3 = xa_air_l_fresh_blk("and_", St2_1),
                                                                                                    Nxt2 = al_car(Br_3),
                                                                                                    xa_air_l_eval_cond(al_car(Args), Env1, Nxt2, Fb_5, true, nil, [['cond-and-next', Nxt2, al_cdr(Args), Env1, Tb_5, Fb_5, At, Af] | [['cond-join-hf', HadF, Env_9] | Rem]], al_cdr(Br_3))
                                                                                            end
                                                                                        end
                                                                                    end;
                                                                                    false -> case (Tag =:= 'cond-or-next') of
                                                                                        true -> case (al_car(Vres) =:= term) of
                                                                                            true -> xa_air_l_cont(Vres, Rem, St);
                                                                                            false -> case al_null(al_nth(3, Vres)) of
                                                                                                true -> xa_air_l_cont(['cond-done', nil, al_nth(2, Vres), nil, al_nth(3, Fr), al_nth(3, Fr)], Rem, St);
                                                                                                false -> Nxt_1 = al_nth(1, Fr),
                                                                                                Args_1 = al_nth(2, Fr),
                                                                                                Env_10 = al_nth(3, Fr),
                                                                                                Tb_6 = al_nth(4, Fr),
                                                                                                Fb_6 = al_nth(5, Fr),
                                                                                                At_1 = al_nth(6, Fr),
                                                                                                Af_1 = al_nth(7, Fr),
                                                                                                Rinfo_3 = al_nth(1, Vres),
                                                                                                HadT = al_nth(2, Vres),
                                                                                                St1_13 = xa_air_l_open_blk_mut(Nxt_1, nil, nil, St),
                                                                                                Ar_3 = xa_air_l_apply_refine(Nxt_1, Rinfo_3, al_nth(5, Vres), St1_13),
                                                                                                Env1_1 = al_car(Ar_3),
                                                                                                St2_2 = al_cdr(Ar_3),
                                                                                                case al_null(al_cdr(Args_1)) of
                                                                                                    true -> xa_air_l_eval_cond(al_car(Args_1), Env1_1, Tb_6, Fb_6, nil, Af_1, [['cond-join-ht', HadT, Env_10] | Rem], St2_2);
                                                                                                    false ->
                                                                                                        Br_4 = xa_air_l_fresh_blk("or_", St2_2),
                                                                                                        Nxt2_1 = al_car(Br_4),
                                                                                                        xa_air_l_eval_cond(al_car(Args_1), Env1_1, Tb_6, Nxt2_1, nil, true, [['cond-or-next', Nxt2_1, al_cdr(Args_1), Env1_1, Tb_6, Fb_6, At_1, Af_1] | [['cond-join-ht', HadT, Env_10] | Rem]], al_cdr(Br_4))
                                                                                                end
                                                                                            end
                                                                                        end;
                                                                                        false -> case (Tag =:= 'cond-join-hf') of
                                                                                            true -> HadF_1 = al_nth(1, Fr),
                                                                                            OrigEnv = al_nth(2, Fr),
                                                                                            case (al_car(Vres) =:= term) of
                                                                                                true ->
                                                                                                    case al_truthy(HadF_1) of
                                                                                                        true -> xa_air_l_cont(['cond-done', nil, nil, true, OrigEnv, OrigEnv], Rem, St);
                                                                                                        false -> xa_air_l_cont(Vres, Rem, St)
                                                                                                    end;
                                                                                                false -> xa_air_l_cont(['cond-done', al_nth(1, Vres), al_nth(2, Vres), case HadF_1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(3, Vres) end, al_nth(4, Vres), OrigEnv], Rem, St)
                                                                                            end;
                                                                                            false -> case (Tag =:= 'cond-join-ht') of
                                                                                                true -> HadT_1 = al_nth(1, Fr),
                                                                                                OrigEnv_1 = al_nth(2, Fr),
                                                                                                case (al_car(Vres) =:= term) of
                                                                                                    true ->
                                                                                                        case al_truthy(HadT_1) of
                                                                                                            true -> xa_air_l_cont(['cond-done', nil, true, nil, OrigEnv_1, OrigEnv_1], Rem, St);
                                                                                                            false -> xa_air_l_cont(Vres, Rem, St)
                                                                                                        end;
                                                                                                    false -> xa_air_l_cont(['cond-done', al_nth(1, Vres), case HadT_1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> al_nth(2, Vres) end, al_nth(3, Vres), OrigEnv_1, al_nth(5, Vres)], Rem, St)
                                                                                                end;
                                                                                                false -> case (Tag =:= 'if-after-test') of
                                                                                                    true -> case (al_car(Vres) =:= term) of
                                                                                                        true -> xa_air_l_cont(Vres, Rem, St);
                                                                                                        false ->
                                                                                                            ThnB = al_nth(1, Fr),
                                                                                                            ElsB = al_nth(2, Fr),
                                                                                                            Thn = al_nth(3, Fr),
                                                                                                            Els = al_nth(4, Fr),
                                                                                                            InTail_7 = al_nth(6, Fr),
                                                                                                            WantMv_7 = al_nth(7, Fr),
                                                                                                            Rinfo_4 = al_nth(1, Vres),
                                                                                                            Ht_1 = al_nth(2, Vres),
                                                                                                            Hf_2 = al_nth(3, Vres),
                                                                                                            Tenv_1 = al_nth(4, Vres),
                                                                                                            Fenv_1 = al_nth(5, Vres),
                                                                                                            case (al_truthy(Ht_1) andalso al_truthy(Hf_2)) of
                                                                                                                true -> St1_14 = xa_air_l_open_blk_mut(ThnB, nil, nil, St),
                                                                                                                Ar_4 = xa_air_l_apply_refine(ThnB, Rinfo_4, Tenv_1, St1_14),
                                                                                                                xa_air_l_eval(Thn, al_car(Ar_4), InTail_7, WantMv_7, [['if-after-then', ElsB, Els, Fenv_1, Rinfo_4, InTail_7, WantMv_7] | Rem], al_cdr(Ar_4));
                                                                                                                false -> case al_truthy(Ht_1) of
                                                                                                                    true -> St1_15 = xa_air_l_open_blk_mut(ThnB, nil, nil, St),
                                                                                                                    Ar_5 = xa_air_l_apply_refine(ThnB, Rinfo_4, Tenv_1, St1_15),
                                                                                                                    xa_air_l_eval(Thn, al_car(Ar_5), InTail_7, WantMv_7, Rem, al_cdr(Ar_5));
                                                                                                                    false -> case al_truthy(Hf_2) of
                                                                                                                        true -> St1_16 = xa_air_l_open_blk_mut(ElsB, nil, nil, St),
                                                                                                                        Ar_6 = xa_air_l_apply_refine(ElsB, Rinfo_4, Fenv_1, St1_16),
                                                                                                                        xa_air_l_eval(Els, al_car(Ar_6), InTail_7, WantMv_7, Rem, al_cdr(Ar_6));
                                                                                                                        false -> xa_air_l_cont([term], Rem, St)
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                    end;
                                                                                                    false -> case (Tag =:= 'if-after-then') of
                                                                                                        true -> ElsB_1 = al_nth(1, Fr),
                                                                                                        Els_1 = al_nth(2, Fr),
                                                                                                        Env_11 = al_nth(3, Fr),
                                                                                                        Rinfo_5 = al_nth(4, Fr),
                                                                                                        InTail_8 = al_nth(5, Fr),
                                                                                                        WantMv_8 = al_nth(6, Fr),
                                                                                                        case (al_truthy(InTail_8) orelse (al_car(Vres) =:= term)) of
                                                                                                            true ->
                                                                                                                St1_17 = xa_air_l_open_blk_mut(ElsB_1, nil, nil, St),
                                                                                                                Ar_7 = xa_air_l_apply_refine(ElsB_1, Rinfo_5, Env_11, St1_17),
                                                                                                                xa_air_l_eval(Els_1, al_car(Ar_7), InTail_8, WantMv_8, [['if-after-else', nil, nil, WantMv_8] | Rem], al_cdr(Ar_7));
                                                                                                            false ->
                                                                                                                Brj = xa_air_l_fresh_blk("ifj_", St),
                                                                                                                Jblk = al_car(Brj),
                                                                                                                Pr_1 = xa_air_l_res_to_vars(Vres, WantMv_8, al_cdr(Brj)),
                                                                                                                Tvs = al_car(Pr_1),
                                                                                                                St1_18 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk, Tvs, Vres, WantMv_8, al_cdr(Pr_1)), al_cdr(Pr_1)),
                                                                                                                St2_3 = xa_air_l_open_blk_mut(ElsB_1, nil, nil, St1_18),
                                                                                                                Ar_8 = xa_air_l_apply_refine(ElsB_1, Rinfo_5, Env_11, St2_3),
                                                                                                                xa_air_l_eval(Els_1, al_car(Ar_8), nil, WantMv_8, [['if-after-else', Jblk, true, WantMv_8] | Rem], al_cdr(Ar_8))
                                                                                                        end;
                                                                                                        false -> case (Tag =:= 'if-after-else') of
                                                                                                            true -> Jblk_1 = al_nth(1, Fr),
                                                                                                            ThnJoined = al_nth(2, Fr),
                                                                                                            WantMv_9 = al_nth(3, Fr),
                                                                                                            case (ThnJoined =:= nil orelse ThnJoined =:= []) of
                                                                                                                true -> xa_air_l_cont(Vres, Rem, St);
                                                                                                                false -> case (al_car(Vres) =:= term) of
                                                                                                                    true -> xa_air_l_open_join_return(Jblk_1, WantMv_9, nil, Rem, St);
                                                                                                                    false -> Pr_2 = xa_air_l_res_to_vars(Vres, WantMv_9, St),
                                                                                                                    Evs = al_car(Pr_2),
                                                                                                                    St1_19 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_1, Evs, Vres, WantMv_9, al_cdr(Pr_2)), al_cdr(Pr_2)),
                                                                                                                    xa_air_l_open_join_return(Jblk_1, WantMv_9, nil, Rem, St1_19)
                                                                                                                end
                                                                                                            end;
                                                                                                            false -> case (Tag =:= 'cond-after-test') of
                                                                                                                true -> case (al_car(Vres) =:= term) of
                                                                                                                    true ->
                                                                                                                        InTail_9 = al_nth(6, Fr),
                                                                                                                        WantMv_10 = al_nth(7, Fr),
                                                                                                                        Jblk_2 = al_nth(8, Fr),
                                                                                                                        Jcnt = al_nth(9, Fr),
                                                                                                                        case ((InTail_9 =:= nil orelse InTail_9 =:= []) andalso (Jcnt > 0)) of
                                                                                                                            true -> xa_air_l_open_join_return(Jblk_2, WantMv_10, nil, Rem, St);
                                                                                                                            false -> xa_air_l_cont(Vres, Rem, St)
                                                                                                                        end;
                                                                                                                    false ->
                                                                                                                        ThnB_1 = al_nth(1, Fr),
                                                                                                                        ElsB_2 = al_nth(2, Fr),
                                                                                                                        Body_4 = al_nth(3, Fr),
                                                                                                                        Remcls = al_nth(4, Fr),
                                                                                                                        InTail_10 = al_nth(6, Fr),
                                                                                                                        WantMv_11 = al_nth(7, Fr),
                                                                                                                        Jblk_3 = al_nth(8, Fr),
                                                                                                                        Jcnt_1 = al_nth(9, Fr),
                                                                                                                        Rinfo_6 = al_nth(1, Vres),
                                                                                                                        Ht_2 = al_nth(2, Vres),
                                                                                                                        Hf_3 = al_nth(3, Vres),
                                                                                                                        Tenv_2 = al_nth(4, Vres),
                                                                                                                        Fenv_2 = al_nth(5, Vres),
                                                                                                                        case (al_truthy(Ht_2) andalso al_truthy(Hf_3)) of
                                                                                                                            true -> St1_20 = xa_air_l_open_blk_mut(ThnB_1, nil, nil, St),
                                                                                                                            Ar_9 = xa_air_l_apply_refine(ThnB_1, Rinfo_6, Tenv_2, St1_20),
                                                                                                                            xa_air_l_eval_seq(Body_4, al_car(Ar_9), InTail_10, WantMv_11, [['cond-after-body', ElsB_2, Remcls, Fenv_2, Rinfo_6, InTail_10, WantMv_11, Jblk_3, Jcnt_1] | Rem], al_cdr(Ar_9));
                                                                                                                            false -> case al_truthy(Ht_2) of
                                                                                                                                true -> St1_21 = xa_air_l_open_blk_mut(ThnB_1, nil, nil, St),
                                                                                                                                Ar_10 = xa_air_l_apply_refine(ThnB_1, Rinfo_6, Tenv_2, St1_21),
                                                                                                                                xa_air_l_eval_seq(Body_4, al_car(Ar_10), InTail_10, WantMv_11, [['cond-def-end', InTail_10, WantMv_11, Jblk_3, Jcnt_1] | Rem], al_cdr(Ar_10));
                                                                                                                                false -> case al_truthy(Hf_3) of
                                                                                                                                    true -> St1_22 = xa_air_l_open_blk_mut(ElsB_2, nil, nil, St),
                                                                                                                                    Ar_11 = xa_air_l_apply_refine(ElsB_2, Rinfo_6, Fenv_2, St1_22),
                                                                                                                                    xa_air_l_step_cond_clause(Remcls, al_car(Ar_11), InTail_10, WantMv_11, Jblk_3, Jcnt_1, Rem, al_cdr(Ar_11));
                                                                                                                                    false -> xa_air_l_cont([term], Rem, St)
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                end;
                                                                                                                false -> case (Tag =:= 'cond-after-body') of
                                                                                                                    true -> ElsB_3 = al_nth(1, Fr),
                                                                                                                    Remcls_1 = al_nth(2, Fr),
                                                                                                                    Env_12 = al_nth(3, Fr),
                                                                                                                    Rinfo_7 = al_nth(4, Fr),
                                                                                                                    InTail_11 = al_nth(5, Fr),
                                                                                                                    WantMv_12 = al_nth(6, Fr),
                                                                                                                    Jblk_4 = al_nth(7, Fr),
                                                                                                                    Jcnt_2 = al_nth(8, Fr),
                                                                                                                    case (al_truthy(InTail_11) orelse (al_car(Vres) =:= term)) of
                                                                                                                        true ->
                                                                                                                            St1_23 = xa_air_l_open_blk_mut(ElsB_3, nil, nil, St),
                                                                                                                            Ar_12 = xa_air_l_apply_refine(ElsB_3, Rinfo_7, Env_12, St1_23),
                                                                                                                            xa_air_l_step_cond_clause(Remcls_1, al_car(Ar_12), InTail_11, WantMv_12, Jblk_4, Jcnt_2, Rem, al_cdr(Ar_12));
                                                                                                                        false ->
                                                                                                                            Pr_3 = xa_air_l_res_to_vars(Vres, WantMv_12, St),
                                                                                                                            St1_24 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_4, al_car(Pr_3), Vres, WantMv_12, al_cdr(Pr_3)), al_cdr(Pr_3)),
                                                                                                                            St2_4 = xa_air_l_open_blk_mut(ElsB_3, nil, nil, St1_24),
                                                                                                                            Ar_13 = xa_air_l_apply_refine(ElsB_3, Rinfo_7, Env_12, St2_4),
                                                                                                                            xa_air_l_step_cond_clause(Remcls_1, al_car(Ar_13), nil, WantMv_12, Jblk_4, al_wrap((Jcnt_2 + 1)), Rem, al_cdr(Ar_13))
                                                                                                                    end;
                                                                                                                    false -> case (Tag =:= 'cond-1test') of
                                                                                                                        true -> Remcls_2 = al_nth(1, Fr),
                                                                                                                        Env_13 = al_nth(2, Fr),
                                                                                                                        InTail_12 = al_nth(3, Fr),
                                                                                                                        WantMv_13 = al_nth(4, Fr),
                                                                                                                        Jblk_5 = al_nth(5, Fr),
                                                                                                                        Jcnt_3 = al_nth(6, Fr),
                                                                                                                        case (al_car(Vres) =:= term) of
                                                                                                                            true ->
                                                                                                                                case ((InTail_12 =:= nil orelse InTail_12 =:= []) andalso (Jcnt_3 > 0)) of
                                                                                                                                    true -> xa_air_l_open_join_return(Jblk_5, WantMv_13, nil, Rem, St);
                                                                                                                                    false -> xa_air_l_cont(Vres, Rem, St)
                                                                                                                                end;
                                                                                                                            false ->
                                                                                                                                Tv_2 = al_nth(1, Vres),
                                                                                                                                Brh = xa_air_l_fresh_blk("ch1_", St),
                                                                                                                                Hblk = al_car(Brh),
                                                                                                                                Brn = xa_air_l_fresh_blk("cn1_", al_cdr(Brh)),
                                                                                                                                Nblk = al_car(Brn),
                                                                                                                                Rc_4 = xa_air_l_emit1("c", "b1", "h.null?", [[var, Tv_2]], al_cdr(Brn)),
                                                                                                                                St1_25 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_4), Nblk, Hblk, al_cdr(Rc_4)), al_cdr(Rc_4)),
                                                                                                                                St2_5 = xa_air_l_open_blk_mut(Hblk, nil, nil, St1_25),
                                                                                                                                case al_truthy(InTail_12) of
                                                                                                                                    true ->
                                                                                                                                        _Th1 = St2_5,
                                                                                                                                        _Th2 = xa_air_l_finish_val([ok, Tv_2], true, WantMv_13, _Th1),
                                                                                                                                        _Th3 = al_cdr(_Th2),
                                                                                                                                        _Th4 = xa_air_l_open_blk_mut(Nblk, nil, nil, _Th3),
                                                                                                                                        xa_air_l_step_cond_clause(Remcls_2, Env_13, true, WantMv_13, Jblk_5, Jcnt_3, Rem, _Th4);
                                                                                                                                    false ->
                                                                                                                                        Pr_4 = xa_air_l_res_to_vars([ok, Tv_2], WantMv_13, St2_5),
                                                                                                                                        _Th1_1 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_5, al_car(Pr_4), [ok, Tv_2], WantMv_13, al_cdr(Pr_4)), al_cdr(Pr_4)),
                                                                                                                                        _Th2_1 = xa_air_l_open_blk_mut(Nblk, nil, nil, _Th1_1),
                                                                                                                                        xa_air_l_step_cond_clause(Remcls_2, Env_13, nil, WantMv_13, Jblk_5, al_wrap((Jcnt_3 + 1)), Rem, _Th2_1)
                                                                                                                                end
                                                                                                                        end;
                                                                                                                        false -> case ((Tag =:= 'cond-arm-end') orelse (Tag =:= 'cond-def-end') orelse (Tag =:= 'case-arm-end')) of
                                                                                                                            true -> InTail_13 = case (Tag =:= 'cond-arm-end') of
                                                                                                                                true -> al_nth(3, Fr);
                                                                                                                                false -> al_nth(1, Fr)
                                                                                                                            end,
                                                                                                                            WantMv_14 = case (Tag =:= 'cond-arm-end') of
                                                                                                                                true -> al_nth(4, Fr);
                                                                                                                                false -> al_nth(2, Fr)
                                                                                                                            end,
                                                                                                                            Jblk_6 = case (Tag =:= 'cond-arm-end') of
                                                                                                                                true -> al_nth(5, Fr);
                                                                                                                                false -> al_nth(3, Fr)
                                                                                                                            end,
                                                                                                                            Jcnt_4 = case (Tag =:= 'cond-arm-end') of
                                                                                                                                true -> al_nth(6, Fr);
                                                                                                                                false -> al_nth(4, Fr)
                                                                                                                            end,
                                                                                                                            Res = case (Tag =:= 'cond-arm-end') of
                                                                                                                                true -> al_nth(1, Fr);
                                                                                                                                false -> Vres
                                                                                                                            end,
                                                                                                                            case (al_car(Res) =:= term) of
                                                                                                                                true -> case (Jcnt_4 =:= 0) of
                                                                                                                                    true -> xa_air_l_cont(Res, Rem, St);
                                                                                                                                    false -> xa_air_l_open_join_return(Jblk_6, WantMv_14, InTail_13, Rem, St)
                                                                                                                                end;
                                                                                                                                false -> case (Jcnt_4 =:= 0) of
                                                                                                                                    true -> xa_air_l_return(Res, InTail_13, WantMv_14, Rem, St);
                                                                                                                                    false -> Pr_5 = xa_air_l_res_to_vars(Res, WantMv_14, St),
                                                                                                                                    St1_26 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_6, al_car(Pr_5), Res, WantMv_14, al_cdr(Pr_5)), al_cdr(Pr_5)),
                                                                                                                                    xa_air_l_open_join_return(Jblk_6, WantMv_14, InTail_13, Rem, St1_26)
                                                                                                                                end
                                                                                                                            end;
                                                                                                                            false -> case (Tag =:= 'case-subj') of
                                                                                                                                true -> Cls = al_nth(1, Fr),
                                                                                                                                Env_14 = al_nth(2, Fr),
                                                                                                                                InTail_14 = al_nth(3, Fr),
                                                                                                                                WantMv_15 = al_nth(4, Fr),
                                                                                                                                Subj = al_nth(1, Vres),
                                                                                                                                case (Cls =:= nil orelse Cls =:= []) of
                                                                                                                                    true ->
                                                                                                                                        Nr_2 = xa_air_l_emit_nil(St),
                                                                                                                                        xa_air_l_return([ok, al_car(Nr_2)], InTail_14, WantMv_15, Rem, al_cdr(Nr_2));
                                                                                                                                    false ->
                                                                                                                                        Plan = xa_air_l_case_plan(Cls),
                                                                                                                                        case (not (Plan =:= nil orelse Plan =:= [])) of
                                                                                                                                            true -> xa_air_l_emit_case_plan(Subj, Plan, Env_14, InTail_14, WantMv_15, Rem, St);
                                                                                                                                            false ->
                                                                                                                                                Brj_1 = xa_air_l_fresh_blk("csj_", St),
                                                                                                                                                xa_air_l_step_case_clause(Cls, Subj, Env_14, InTail_14, WantMv_15, al_car(Brj_1), 0, Rem, al_cdr(Brj_1))
                                                                                                                                        end
                                                                                                                                end;
                                                                                                                                false -> case (Tag =:= 'switch-after-arm') of
                                                                                                                                    true -> RemArms = al_nth(1, Fr),
                                                                                                                                    DefB = al_nth(2, Fr),
                                                                                                                                    DefBody = al_nth(3, Fr),
                                                                                                                                    Env_15 = al_nth(4, Fr),
                                                                                                                                    InTail_15 = al_nth(5, Fr),
                                                                                                                                    WantMv_16 = al_nth(6, Fr),
                                                                                                                                    Jblk_7 = al_nth(7, Fr),
                                                                                                                                    Jcnt_5 = al_nth(8, Fr),
                                                                                                                                    case (al_truthy(InTail_15) orelse (al_car(Vres) =:= term)) of
                                                                                                                                        true -> xa_air_l_step_sw_arm(RemArms, DefB, DefBody, Env_15, InTail_15, WantMv_16, Jblk_7, Jcnt_5, Rem, St);
                                                                                                                                        false ->
                                                                                                                                            Pr_6 = xa_air_l_res_to_vars(Vres, WantMv_16, St),
                                                                                                                                            St1_27 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_7, al_car(Pr_6), Vres, WantMv_16, al_cdr(Pr_6)), al_cdr(Pr_6)),
                                                                                                                                            xa_air_l_step_sw_arm(RemArms, DefB, DefBody, Env_15, nil, WantMv_16, Jblk_7, al_wrap((Jcnt_5 + 1)), Rem, St1_27)
                                                                                                                                    end;
                                                                                                                                    false -> case (Tag =:= 'case-after-keys') of
                                                                                                                                        true -> HitB = al_nth(1, Fr),
                                                                                                                                        NxtB = al_nth(2, Fr),
                                                                                                                                        Body_5 = al_nth(3, Fr),
                                                                                                                                        Remcls_3 = al_nth(4, Fr),
                                                                                                                                        Subj_1 = al_nth(5, Fr),
                                                                                                                                        Env_16 = al_nth(6, Fr),
                                                                                                                                        InTail_16 = al_nth(7, Fr),
                                                                                                                                        WantMv_17 = al_nth(8, Fr),
                                                                                                                                        Jblk_8 = al_nth(9, Fr),
                                                                                                                                        Jcnt_6 = al_nth(10, Fr),
                                                                                                                                        St1_28 = xa_air_l_open_blk_mut(HitB, nil, nil, St),
                                                                                                                                        case (Body_5 =:= nil orelse Body_5 =:= []) of
                                                                                                                                            true ->
                                                                                                                                                Nr_3 = xa_air_l_emit_nil(St1_28),
                                                                                                                                                xa_air_l_return([ok, al_car(Nr_3)], InTail_16, WantMv_17, [['case-after-body', NxtB, Remcls_3, Subj_1, Env_16, InTail_16, WantMv_17, Jblk_8, Jcnt_6] | Rem], al_cdr(Nr_3));
                                                                                                                                            false -> xa_air_l_eval_seq(Body_5, Env_16, InTail_16, WantMv_17, [['case-after-body', NxtB, Remcls_3, Subj_1, Env_16, InTail_16, WantMv_17, Jblk_8, Jcnt_6] | Rem], St1_28)
                                                                                                                                        end;
                                                                                                                                        false -> case (Tag =:= 'case-after-body') of
                                                                                                                                            true -> NxtB_1 = al_nth(1, Fr),
                                                                                                                                            Remcls_4 = al_nth(2, Fr),
                                                                                                                                            Subj_2 = al_nth(3, Fr),
                                                                                                                                            Env_17 = al_nth(4, Fr),
                                                                                                                                            InTail_17 = al_nth(5, Fr),
                                                                                                                                            WantMv_18 = al_nth(6, Fr),
                                                                                                                                            Jblk_9 = al_nth(7, Fr),
                                                                                                                                            Jcnt_7 = al_nth(8, Fr),
                                                                                                                                            case (al_truthy(InTail_17) orelse (al_car(Vres) =:= term)) of
                                                                                                                                                true ->
                                                                                                                                                    St1_29 = xa_air_l_open_blk_mut(NxtB_1, nil, nil, St),
                                                                                                                                                    xa_air_l_step_case_clause(Remcls_4, Subj_2, Env_17, InTail_17, WantMv_18, Jblk_9, Jcnt_7, Rem, St1_29);
                                                                                                                                                false ->
                                                                                                                                                    Pr_7 = xa_air_l_res_to_vars(Vres, WantMv_18, St),
                                                                                                                                                    _Th1_2 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_9, al_car(Pr_7), Vres, WantMv_18, al_cdr(Pr_7)), al_cdr(Pr_7)),
                                                                                                                                                    _Th2_2 = xa_air_l_open_blk_mut(NxtB_1, nil, nil, _Th1_2),
                                                                                                                                                    xa_air_l_step_case_clause(Remcls_4, Subj_2, Env_17, nil, WantMv_18, Jblk_9, al_wrap((Jcnt_7 + 1)), Rem, _Th2_2)
                                                                                                                                            end;
                                                                                                                                            false -> case (Tag =:= 'and-next') of
                                                                                                                                                true -> Todo_3 = al_nth(1, Fr),
                                                                                                                                                Env_18 = al_nth(2, Fr),
                                                                                                                                                InTail_18 = al_nth(3, Fr),
                                                                                                                                                WantMv_19 = al_nth(4, Fr),
                                                                                                                                                Jblk_10 = al_nth(5, Fr),
                                                                                                                                                Jcnt_8 = al_nth(6, Fr),
                                                                                                                                                case (al_car(Vres) =:= term) of
                                                                                                                                                    true ->
                                                                                                                                                        case (al_truthy(InTail_18) orelse (Jcnt_8 =:= 0)) of
                                                                                                                                                            true -> xa_air_l_cont(Vres, Rem, St);
                                                                                                                                                            false -> xa_air_l_open_join_return(Jblk_10, WantMv_19, nil, Rem, St)
                                                                                                                                                        end;
                                                                                                                                                    false ->
                                                                                                                                                        V_1 = al_nth(1, Vres),
                                                                                                                                                        Rc_5 = xa_air_l_emit1("c", "b1", "h.null?", [[var, V_1]], St),
                                                                                                                                                        Brf = xa_air_l_fresh_blk("af_", al_cdr(Rc_5)),
                                                                                                                                                        Fblk = al_car(Brf),
                                                                                                                                                        Brn_1 = xa_air_l_fresh_blk("an_", al_cdr(Brf)),
                                                                                                                                                        Nblk_1 = al_car(Brn_1),
                                                                                                                                                        St1_30 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_5), Fblk, Nblk_1, al_cdr(Brn_1)), al_cdr(Brn_1)),
                                                                                                                                                        St2_6 = xa_air_l_open_blk_mut(Fblk, nil, nil, St1_30),
                                                                                                                                                        case al_truthy(InTail_18) of
                                                                                                                                                            true ->
                                                                                                                                                                Fr1 = xa_air_l_finish_val([ok, V_1], true, WantMv_19, St2_6),
                                                                                                                                                                St3 = xa_air_l_open_blk_mut(Nblk_1, nil, nil, al_cdr(Fr1)),
                                                                                                                                                                case al_null(al_cdr(Todo_3)) of
                                                                                                                                                                    true -> xa_air_l_eval(al_car(Todo_3), Env_18, true, WantMv_19, Rem, St3);
                                                                                                                                                                    false -> xa_air_l_eval(al_car(Todo_3), Env_18, nil, 1, [['and-next', al_cdr(Todo_3), Env_18, true, WantMv_19, Jblk_10, Jcnt_8] | Rem], St3)
                                                                                                                                                                end;
                                                                                                                                                            false ->
                                                                                                                                                                Pr_8 = xa_air_l_res_to_vars([ok, V_1], WantMv_19, St2_6),
                                                                                                                                                                St3_1 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_10, al_car(Pr_8), [ok, V_1], WantMv_19, al_cdr(Pr_8)), al_cdr(Pr_8)),
                                                                                                                                                                St4 = xa_air_l_open_blk_mut(Nblk_1, nil, nil, St3_1),
                                                                                                                                                                case al_null(al_cdr(Todo_3)) of
                                                                                                                                                                    true -> xa_air_l_eval(al_car(Todo_3), Env_18, nil, WantMv_19, [['cond-def-end', nil, WantMv_19, Jblk_10, al_wrap((Jcnt_8 + 1))] | Rem], St4);
                                                                                                                                                                    false -> xa_air_l_eval(al_car(Todo_3), Env_18, nil, 1, [['and-next', al_cdr(Todo_3), Env_18, nil, WantMv_19, Jblk_10, al_wrap((Jcnt_8 + 1))] | Rem], St4)
                                                                                                                                                                end
                                                                                                                                                        end
                                                                                                                                                end;
                                                                                                                                                false -> case (Tag =:= 'or-next') of
                                                                                                                                                    true -> Todo_4 = al_nth(1, Fr),
                                                                                                                                                    Env_19 = al_nth(2, Fr),
                                                                                                                                                    InTail_19 = al_nth(3, Fr),
                                                                                                                                                    WantMv_20 = al_nth(4, Fr),
                                                                                                                                                    Jblk_11 = al_nth(5, Fr),
                                                                                                                                                    Jcnt_9 = al_nth(6, Fr),
                                                                                                                                                    case (al_car(Vres) =:= term) of
                                                                                                                                                        true ->
                                                                                                                                                            case (al_truthy(InTail_19) orelse (Jcnt_9 =:= 0)) of
                                                                                                                                                                true -> xa_air_l_cont(Vres, Rem, St);
                                                                                                                                                                false -> xa_air_l_open_join_return(Jblk_11, WantMv_20, nil, Rem, St)
                                                                                                                                                            end;
                                                                                                                                                        false ->
                                                                                                                                                            V_2 = al_nth(1, Vres),
                                                                                                                                                            Rc_6 = xa_air_l_emit1("c", "b1", "h.null?", [[var, V_2]], St),
                                                                                                                                                            Brh_1 = xa_air_l_fresh_blk("oh_", al_cdr(Rc_6)),
                                                                                                                                                            Hblk_1 = al_car(Brh_1),
                                                                                                                                                            Brn_2 = xa_air_l_fresh_blk("on_", al_cdr(Brh_1)),
                                                                                                                                                            Nblk_2 = al_car(Brn_2),
                                                                                                                                                            St1_31 = xa_air_l_close_blk(xa_air_l_br_term(al_car(Rc_6), Nblk_2, Hblk_1, al_cdr(Brn_2)), al_cdr(Brn_2)),
                                                                                                                                                            St2_7 = xa_air_l_open_blk_mut(Hblk_1, nil, nil, St1_31),
                                                                                                                                                            case al_truthy(InTail_19) of
                                                                                                                                                                true ->
                                                                                                                                                                    Fr1_1 = xa_air_l_finish_val([ok, V_2], true, WantMv_20, St2_7),
                                                                                                                                                                    St3_2 = xa_air_l_open_blk_mut(Nblk_2, nil, nil, al_cdr(Fr1_1)),
                                                                                                                                                                    case al_null(al_cdr(Todo_4)) of
                                                                                                                                                                        true -> xa_air_l_eval(al_car(Todo_4), Env_19, true, WantMv_20, Rem, St3_2);
                                                                                                                                                                        false -> xa_air_l_eval(al_car(Todo_4), Env_19, nil, 1, [['or-next', al_cdr(Todo_4), Env_19, true, WantMv_20, Jblk_11, Jcnt_9] | Rem], St3_2)
                                                                                                                                                                    end;
                                                                                                                                                                false ->
                                                                                                                                                                    Pr_9 = xa_air_l_res_to_vars([ok, V_2], WantMv_20, St2_7),
                                                                                                                                                                    St3_3 = xa_air_l_close_blk(xa_air_l_jump_result(Jblk_11, al_car(Pr_9), [ok, V_2], WantMv_20, al_cdr(Pr_9)), al_cdr(Pr_9)),
                                                                                                                                                                    St4_1 = xa_air_l_open_blk_mut(Nblk_2, nil, nil, St3_3),
                                                                                                                                                                    case al_null(al_cdr(Todo_4)) of
                                                                                                                                                                        true -> xa_air_l_eval(al_car(Todo_4), Env_19, nil, WantMv_20, [['cond-def-end', nil, WantMv_20, Jblk_11, al_wrap((Jcnt_9 + 1))] | Rem], St4_1);
                                                                                                                                                                        false -> xa_air_l_eval(al_car(Todo_4), Env_19, nil, 1, [['or-next', al_cdr(Todo_4), Env_19, nil, WantMv_20, Jblk_11, al_wrap((Jcnt_9 + 1))] | Rem], St4_1)
                                                                                                                                                                    end
                                                                                                                                                            end
                                                                                                                                                    end;
                                                                                                                                                    false -> case (Tag =:= 'arena-end') of
                                                                                                                                                        true -> OldAd = al_nth(1, Fr),
                                                                                                                                                        InTail_20 = al_nth(2, Fr),
                                                                                                                                                        WantMv_21 = al_nth(3, Fr),
                                                                                                                                                        St1_32 = xa_air_l_st_set_adepth(St, OldAd),
                                                                                                                                                        case (al_car(Vres) =:= term) of
                                                                                                                                                            true -> xa_air_l_cont(Vres, Rem, St1_32);
                                                                                                                                                            false ->
                                                                                                                                                                Vs = case (al_car(Vres) =:= ok) of
                                                                                                                                                                    true -> [al_nth(1, Vres)];
                                                                                                                                                                    false -> al_nth(1, Vres)
                                                                                                                                                                end,
                                                                                                                                                                Nvs = xa_list_len(Vs),
                                                                                                                                                                case (Nvs =:= 0) of
                                                                                                                                                                    true ->
                                                                                                                                                                        Nr_4 = xa_air_l_emit_nil(St1_32),
                                                                                                                                                                        Er = xa_air_l_emit1("ev", "val", "h.arena.exit", [[var, al_car(Nr_4)]], al_cdr(Nr_4)),
                                                                                                                                                                        xa_air_l_return([mv, nil], InTail_20, WantMv_21, Rem, al_cdr(Er));
                                                                                                                                                                    false ->
                                                                                                                                                                        Attrs = case (Nvs > 1) of
                                                                                                                                                                            true -> [["catch-result-count", xa_air_l_result_count(Vres)]];
                                                                                                                                                                            false -> nil
                                                                                                                                                                        end,
                                                                                                                                                                        Er_1 = xa_air_l_emit_mv("ev", Nvs, "h.arena.exit", xa_air_l_map_vars(Vs, nil), Attrs, St1_32),
                                                                                                                                                                        xa_air_l_return(case (Nvs =:= 1) of
    true -> [ok, al_car(al_car(Er_1))];
    false -> [mv, al_car(Er_1), nil, "call"]
end, InTail_20, WantMv_21, Rem, al_cdr(Er_1))
                                                                                                                                                                end
                                                                                                                                                        end;
                                                                                                                                                        false -> case (Tag =:= 'catch-end') of
                                                                                                                                                            true -> Hblk_2 = al_nth(1, Fr),
                                                                                                                                                            Jblk_12 = al_nth(2, Fr),
                                                                                                                                                            Bmv = al_nth(3, Fr),
                                                                                                                                                            OldCs = al_nth(4, Fr),
                                                                                                                                                            InTail_21 = al_nth(5, Fr),
                                                                                                                                                            WantMv_22 = al_nth(6, Fr),
                                                                                                                                                            CatchMkeys = al_nth(7, Fr),
                                                                                                                                                            PreMvals = al_nth(8, Fr),
                                                                                                                                                            St1_33 = xa_air_l_st_set_cstack(St, OldCs),
                                                                                                                                                            St2_8 = case (al_car(Vres) =:= term) of
                                                                                                                                                                true -> St1_33;
                                                                                                                                                                false ->
                                                                                                                                                                    Pr_10 = xa_air_l_res_to_vars(Vres, Bmv, St1_33),
                                                                                                                                                                    Handler = case (Bmv > 1) of
                                                                                                                                                                        true -> Hblk_2;
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end,
                                                                                                                                                                    StEx = xa_air_l_emit_catch_exit(Handler, Vres, al_cdr(Pr_10)),
                                                                                                                                                                    Vargs = xa_air_l_map_vars(al_car(Pr_10), nil),
                                                                                                                                                                    Margs = case (CatchMkeys =:= nil orelse CatchMkeys =:= []) of
                                                                                                                                                                        true -> nil;
                                                                                                                                                                        false -> xa_air_l_mut_blk_args_keys(CatchMkeys, xa_air_l_st_mutvals(StEx), nil)
                                                                                                                                                                    end,
                                                                                                                                                                    Jargs = case (Margs =:= nil orelse Margs =:= []) of
                                                                                                                                                                        true -> Vargs;
                                                                                                                                                                        false -> xa_append_fast(Vargs, Margs)
                                                                                                                                                                    end,
                                                                                                                                                                    xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', Jblk_12, Jargs]], nil, nil), StEx)
                                                                                                                                                            end,
                                                                                                                                                            Hvr = xa_air_l_fresh_vals_loop("ch_", Bmv, St2_8, nil),
                                                                                                                                                            Hpnames = al_car(Hvr),
                                                                                                                                                            Hparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Hpnames, nil), nil),
                                                                                                                                                            St3_4 = xa_air_l_open_blk(Hblk_2, Hparams, ["handler"], al_cdr(Hvr)),
                                                                                                                                                            Hvargs = xa_air_l_map_vars(Hpnames, nil),
                                                                                                                                                            Hmargs = case (CatchMkeys =:= nil orelse CatchMkeys =:= []) of
                                                                                                                                                                true -> nil;
                                                                                                                                                                false -> xa_air_l_mut_blk_args_keys(CatchMkeys, PreMvals, nil)
                                                                                                                                                            end,
                                                                                                                                                            Hjargs = case (Hmargs =:= nil orelse Hmargs =:= []) of
                                                                                                                                                                true -> Hvargs;
                                                                                                                                                                false -> xa_append_fast(Hvargs, Hmargs)
                                                                                                                                                            end,
                                                                                                                                                            St4_2 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', Jblk_12, Hjargs]], nil, nil), St3_4),
                                                                                                                                                            St4m = xa_air_l_st_set_mut(St4_2, CatchMkeys, xa_air_l_st_mutvals(St4_2), xa_air_l_st_mutid(St4_2)),
                                                                                                                                                            Vr = xa_air_l_fresh_vals_loop("cr_", Bmv, St4m, nil),
                                                                                                                                                            Pnames = al_car(Vr),
                                                                                                                                                            Jparams = xa_air_l_params_add_nil_facts(xa_air_l_mk_dst_specs(Pnames, nil), nil),
                                                                                                                                                            St5 = xa_air_l_open_blk_mut(Jblk_12, Jparams, nil, al_cdr(Vr)),
                                                                                                                                                            xa_air_l_return(case (Bmv =:= 1) of
    true -> [ok, al_car(Pnames)];
    false -> [mv, Pnames, [["catch-result-handler", Hblk_2]], ["handler", Hblk_2]]
end, InTail_21, WantMv_22, Rem, St5);
                                                                                                                                                            false -> case (Tag =:= 'ret-val-done') of
                                                                                                                                                                true -> Cs = xa_air_l_st_cstack(St),
                                                                                                                                                                case (Cs =:= nil orelse Cs =:= []) of
                                                                                                                                                                    true ->
                                                                                                                                                                        Vs_1 = case (al_car(Vres) =:= ok) of
                                                                                                                                                                            true -> [al_nth(1, Vres)];
                                                                                                                                                                            false -> al_nth(1, Vres)
                                                                                                                                                                        end,
                                                                                                                                                                        case (xa_list_len(Vs_1) > 8) of
                                                                                                                                                                            true -> xa_air_l_cont([err, "air-lower: h.catch-ret exceeds max 8 return values"], Rem, St);
                                                                                                                                                                            false ->
                                                                                                                                                                                St1_34 = xa_air_l_close_blk(xa_air_mk_term("h.catch-ret", xa_air_l_map_vars(Vs_1, nil), nil, case al_null(al_nth(3, Vres)) of
    true -> nil;
    false -> [["catch-result-count", al_nth(3, Vres)]]
end), St),
                                                                                                                                                                                xa_air_l_cont([term], Rem, St1_34)
                                                                                                                                                                        end;
                                                                                                                                                                    false ->
                                                                                                                                                                        Cf = al_car(Cs),
                                                                                                                                                                        Jblk_13 = al_nth(0, Cf),
                                                                                                                                                                        CatchAd = al_nth(1, Cf),
                                                                                                                                                                        CatchMv = al_nth(2, Cf),
                                                                                                                                                                        CatchMkeys_1 = al_nth(3, Cf),
                                                                                                                                                                        CurAd = xa_air_l_st_adepth(St),
                                                                                                                                                                        UnwindCnt = al_wrap((CurAd - CatchAd)),
                                                                                                                                                                        Pr_11 = xa_air_l_res_to_vars(Vres, CatchMv, St),
                                                                                                                                                                        Ur = xa_air_l_unwind_arenas_loop(UnwindCnt, al_car(Pr_11), al_cdr(Pr_11)),
                                                                                                                                                                        St1_35 = xa_air_l_emit_catch_exit(al_nth(4, Cf), Vres, al_cdr(Ur)),
                                                                                                                                                                        Vargs_1 = xa_air_l_map_vars(al_car(Ur), nil),
                                                                                                                                                                        Margs_1 = case (CatchMkeys_1 =:= nil orelse CatchMkeys_1 =:= []) of
                                                                                                                                                                            true -> nil;
                                                                                                                                                                            false -> xa_air_l_mut_blk_args_keys(CatchMkeys_1, xa_air_l_st_mutvals(St1_35), nil)
                                                                                                                                                                        end,
                                                                                                                                                                        Jargs_1 = case (Margs_1 =:= nil orelse Margs_1 =:= []) of
                                                                                                                                                                            true -> Vargs_1;
                                                                                                                                                                            false -> xa_append_fast(Vargs_1, Margs_1)
                                                                                                                                                                        end,
                                                                                                                                                                        St2_9 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', Jblk_13, Jargs_1]], nil, nil), St1_35),
                                                                                                                                                                        xa_air_l_cont([term], Rem, St2_9)
                                                                                                                                                                end;
                                                                                                                                                                false -> case (Tag =:= 'raw-struct-p') of
                                                                                                                                                                    true -> xa_air_l_emit_raw_struct_p(al_nth(1, Vres), al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr), al_nth(5, Fr), Rem, St);
                                                                                                                                                                    false -> xa_air_l_cont([err, "air-lower: unknown continuation frame"], Rem, St)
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Upgrade `(name type)` destination specs into `(name type nil)` block-parameter triples with empty fact lists.
xa_air_l_params_add_nil_facts(Dsts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Dsts),
            xa_air_l_params_add_nil_facts(al_cdr(Dsts), [[al_nth(0, D), al_nth(1, D), nil] | Acc])
    end.

%% Register a basic block's SSA parameters into the function value table (`valtbl`) and definition-order
%% list (`valord`).
xa_air_l_reg_params_vt(Params, BlkId, Valtbl, ValordRev, Vid) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            P = al_car(Params),
            Pname = al_nth(0, P),
            Pty = al_nth(1, P),
            Pfacts = al_nth(2, P),
            xa_air_l_reg_params_vt(al_cdr(Params), BlkId, al_put(Valtbl, Pname, [Vid, Pty, Pfacts, BlkId, -1, "param"]), [Pname | ValordRev], al_wrap((Vid + 1)))
    end.

%% Register an instruction's SSA destinations into the function value table and definition-order list.
xa_air_l_reg_dsts_vt(Dsts, Op, Facts, BlkId, Idx, Valtbl, ValordRev, Vid) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            D = al_car(Dsts),
            Dname = al_nth(0, D),
            Dty = al_nth(1, D),
            xa_air_l_reg_dsts_vt(al_cdr(Dsts), Op, Facts, BlkId, Idx, al_put(Valtbl, Dname, [Vid, Dty, Facts, BlkId, Idx, Op]), [Dname | ValordRev], al_wrap((Vid + 1)))
    end.

%% Iterate over a block's instruction vector to populate `valtbl` and `valord`, inlining the common 0-dst and
%% 1-dst cases directly without tuple allocation.
xa_air_l_reg_insts_vt(Insts, I, N, BlkId, Valtbl, ValordRev, Vid) ->
    case (I >= N) of
        true -> [Valtbl, ValordRev, Vid];
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            case (Dsts =:= nil orelse Dsts =:= []) of
                true -> xa_air_l_reg_insts_vt(Insts, al_wrap((I + 1)), N, BlkId, Valtbl, ValordRev, Vid);
                false -> case al_null(al_cdr(Dsts)) of
                    true -> D = al_car(Dsts),
                    Dname = al_car(D),
                    xa_air_l_reg_insts_vt(Insts, al_wrap((I + 1)), N, BlkId, al_put(Valtbl, Dname, [Vid, al_car(al_cdr(D)), xa_air_inst_facts(Ins), BlkId, I, xa_air_inst_op(Ins)]), [Dname | ValordRev], al_wrap((Vid + 1)));
                    false -> St = xa_air_l_reg_dsts_vt(Dsts, xa_air_inst_op(Ins), xa_air_inst_facts(Ins), BlkId, I, Valtbl, ValordRev, Vid),
                    xa_air_l_reg_insts_vt(Insts, al_wrap((I + 1)), N, BlkId, al_nth(0, St), al_nth(1, St), al_nth(2, St))
                end
            end
    end.

%% Finalize raw lowered blocks into indexed AIR block records, attaching `loop-header` where needed and
%% building `valtbl`, `valord`, and `blkidx`.
xa_air_l_build_blks_loop(RawBlks, BlkId, Loophdr, SelfTgt, BlkAcc, Valtbl, ValordRev, Vid, Blkidx) ->
    case (RawBlks =:= nil orelse RawBlks =:= []) of
        true -> [lists:reverse(BlkAcc), Valtbl, lists:reverse(ValordRev), Blkidx];
        false ->
            Rb = al_car(RawBlks),
            Bname = al_nth(0, Rb),
            Bparams = al_nth(1, Rb),
            InstsVec = xa_air_list_to_vec(al_nth(2, Rb)),
            Term = al_nth(3, Rb),
            Battrs0 = al_nth(4, Rb),
            Battrs = case (al_truthy(Loophdr) andalso (Bname =:= SelfTgt)) of
                true -> ["loop-header" | Battrs0];
                false -> Battrs0
            end,
            Blk = xa_air_mk_blk(BlkId, Bname, Bparams, InstsVec, Term, Battrs),
            Nblkidx = al_put(Blkidx, Bname, BlkId),
            Stp = case (Bparams =:= nil orelse Bparams =:= []) of
                true -> [Valtbl, ValordRev, Vid];
                false -> xa_air_l_reg_params_vt(Bparams, BlkId, Valtbl, ValordRev, Vid)
            end,
            Sti = xa_air_l_reg_insts_vt(InstsVec, 0, al_len(InstsVec), BlkId, al_nth(0, Stp), al_nth(1, Stp), al_nth(2, Stp)),
            xa_air_l_build_blks_loop(al_cdr(RawBlks), al_wrap((BlkId + 1)), Loophdr, SelfTgt, [Blk | BlkAcc], al_nth(0, Sti), al_nth(1, Sti), al_nth(2, Sti), Nblkidx)
    end.

%% Populate an identity lexical environment and reserved-name set from a function's SSA parameter specs.
xa_air_l_seed_param_env(Params, Env, Used) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env | Used];
        false ->
            Nm = al_nth(0, al_car(Params)),
            xa_air_l_seed_param_env(al_cdr(Params), al_put(Env, Nm, Nm), al_put(Used, Nm, true))
    end.

%% Check whether a guard-kind list contains at least one non-nil runtime check.
xa_air_l_has_nonnil_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Xs))) of
            true -> true;
            false -> xa_air_l_has_nonnil_p(al_cdr(Xs))
        end
    end.

%% Emit `h.check` instructions in the entry block for each typed parameter guard, passing checked SSA
%% values into `body_0`.
xa_air_l_emit_param_guards_loop(Params, Pguards, St, ArgAcc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [lists:reverse(ArgAcc) | St];
        false ->
            Pnm = al_nth(0, al_car(Params)),
            Gk = al_car(Pguards),
            case (Gk =:= nil orelse Gk =:= []) of
                true -> xa_air_l_emit_param_guards_loop(al_cdr(Params), al_cdr(Pguards), St, [Pnm | ArgAcc]);
                false ->
                    R = xa_air_l_emit1((Pnm ++ "_g"), "val", "h.check", [['imm-kind', Gk], [var, Pnm]], St),
                    xa_air_l_emit_param_guards_loop(al_cdr(Params), al_cdr(Pguards), al_cdr(R), [al_car(R) | ArgAcc])
            end
    end.

%% Map original parameter names to post-guard `body_0` SSA parameter names and construct `body_0`'s
%% block-parameter specs.
xa_air_l_bind_body_params_loop(Params, Bnames, Env, BparamsAcc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env | lists:reverse(BparamsAcc)];
        false ->
            Pnm = al_nth(0, al_car(Params)),
            Bnm = al_car(Bnames),
            xa_air_l_bind_body_params_loop(al_cdr(Params), al_cdr(Bnames), xa_sb_put(Pnm, Bnm, Env), [[Bnm, "val", nil] | BparamsAcc])
    end.

%% Lower one top-level function definition into a complete AIR-H function record, including parameter
%% guards, body lowering, and block finalization.
xa_air_l_lower_def(DefItem, St) ->
    Fname = al_nth(0, DefItem),
    Params = al_nth(1, DefItem),
    Retcnt = al_nth(2, DefItem),
    Caps = al_nth(3, DefItem),
    Body = al_nth(4, DefItem),
    IsMain = al_nth(5, DefItem),
    Pguards = al_nth(6, DefItem),
    Rguards = al_nth(7, DefItem),
    RawPnames = al_nth(9, DefItem),
    FbipPnames = case (xa_list_len(DefItem) > 10) of
        true -> al_nth(10, DefItem);
        false -> nil
    end,
    case (xa_list_len(Params) > 1030) of
        true -> [xa_air_err(("air-lower: Too many call arguments (max 1030) in " ++ Fname)) | St];
        false -> case (Retcnt > 8) of
            true -> [xa_air_err("values: more than 8 return values not supported") | St];
            false -> HasPguards = xa_air_l_has_nonnil_p(Pguards),
            SelfTgt = case al_truthy(HasPguards) of
                true -> "body_0";
                false -> "entry"
            end,
            Sq = xa_air_l_scan_setq_names(Body),
            Eu0 = xa_air_l_seed_param_env(Params, #{}, #{}),
            Used0 = al_cdr(Eu0),
            St0 = xa_air_l_st_reset_fn(St, Fname, xa_list_len(Params), Retcnt, Used0, Caps, Rguards, SelfTgt, case al_truthy(HasPguards) of
    true -> Pguards;
    false -> nil
end),
            St0a = xa_air_l_st_set_opts(St0, xa_air_l_st_pureclop(St0), IsMain, Sq, Fname),
            StEnt = xa_air_l_open_blk("entry", Params, nil, St0a),
            Prep = case (not al_truthy(HasPguards)) of
                true ->
                    Eu = xa_air_l_seed_param_env_mut(Params, RawPnames, #{}, Used0, StEnt),
                    [al_nth(0, Eu) | al_nth(2, Eu)];
                false ->
                    Gr = xa_air_l_emit_param_guards_loop(Params, Pguards, StEnt, nil),
                    Gvars = al_car(Gr),
                    St1 = xa_air_l_close_blk(xa_air_mk_term("jump", [['blk-ref', "body_0", xa_air_l_map_vars(Gvars, nil)]], nil, nil), al_cdr(Gr)),
                    Bvr = xa_air_l_fresh_vals_loop("bp_", xa_list_len(Params), St1, nil),
                    Bpnames = al_car(Bvr),
                    St2 = al_cdr(Bvr),
                    Bb = xa_air_l_bind_body_params_mut(RawPnames, Bpnames, #{}, nil, St2),
                    St3 = xa_air_l_open_blk("body_0", al_nth(1, Bb), nil, al_nth(2, Bb)),
                    [al_nth(0, Bb) | St3]
            end,
            StBody = case (FbipPnames =:= nil orelse FbipPnames =:= []) of
                true -> al_cdr(Prep);
                false ->
                    Env0 = al_car(Prep),
                    Rm = case al_null(al_nth(0, FbipPnames)) of
                        true -> nil;
                        false -> xa_air_l_fbip_bind_map(al_nth(0, FbipPnames), Env0, #{})
                    end,
                    Mm = case al_null(al_nth(1, FbipPnames)) of
                        true -> nil;
                        false -> xa_air_l_fbip_bind_map(al_nth(1, FbipPnames), Env0, #{})
                    end,
                    xa_air_l_st_set_fbip(al_cdr(Prep), [Rm, Mm])
            end,
            Res = xa_air_l_eval_seq(Body, al_car(Prep), true, xa_air_l_retcnt_capacity(Retcnt), nil, StBody),
            Vres = al_car(Res),
            St2_1 = al_cdr(Res),
            case (al_car(Vres) =:= err) of
                true -> [xa_air_err(al_nth(1, Vres)) | St2_1];
                false ->
                    RawBlks = lists:reverse(xa_air_l_st_fblks(St2_1)),
                    Bi = xa_air_l_build_blks_loop(RawBlks, 0, xa_air_l_st_loophdr(St2_1), SelfTgt, nil, #{}, nil, 0, #{}),
                    Rets = xa_air_l_n_vals(xa_air_l_retcnt_capacity(Retcnt), nil),
                    FinalCaps = case al_truthy(IsMain) of
                        true -> xa_air_l_st_rcaps(St2_1);
                        false -> Caps
                    end,
                    Fn = xa_air_mk_fn(Fname, Params, Rets, 0, FinalCaps, xa_air_list_to_vec(al_nth(0, Bi)), al_nth(1, Bi), al_nth(2, Bi), al_nth(3, Bi), case (Retcnt < 0) of
    true -> ["var-results"];
    false -> nil
end),
                    [xa_air_ok(Fn) | St2_1]
            end
        end
    end.

%% Lower all top-level module definitions in order, appending any lifted lambda functions and finalized
%% module data entries.
xa_air_l_lower_defs_loop(Defs, St, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            Lifted = lists:reverse(xa_air_l_st_lifted(St)),
            AllFns = xa_append_fast(lists:reverse(Acc), Lifted),
            xa_air_ok([AllFns | lists:reverse(xa_air_l_st_datarev(St))]);
        false ->
            R = xa_air_l_lower_def(al_car(Defs), St),
            Fres = al_car(R),
            St1 = al_cdr(R),
            case al_truthy(xa_air_err_p(Fres)) of
                true -> Fres;
                false -> xa_air_l_lower_defs_loop(al_cdr(Defs), St1, [al_cdr(Fres) | Acc])
            end
    end.

%% Accumulate the local effect bitmask of one AIR op/terminator (including non-tail call trap bit 32 and
%% self-recursion divergence bit 64) and record intra-module callees. Explicit `(eff ...)` overrides on
%% `call.rt`/`tailcall.rt` are honored only when `priv-p` is true, matching `xa-air-v-check-op-caps-eff`.
xa_air_l_op_local_eff(Op, Args, Attrs, FnName, FnMap, PrivP, AccEff, Callees) ->
    Opstr = al_str(Op),
    Info = xa_air_op_info(Op),
    OpEff = xa_air_v_op_eff(Info),
    AttrEff = al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)),
    RgAttr = xa_air_v_get_attr(Attrs, "ret-guard"),
    RgTrap = case ((not (RgAttr =:= nil orelse RgAttr =:= [])) andalso (not (al_cdr(RgAttr) =:= "any"))) of
        true -> 32;
        false -> 0
    end,
    case al_truthy(xa_air_v_call_op_p(Opstr)) of
        true -> Cname = xa_air_v_callee_name(Args),
        IsNontail = ((Opstr =:= "call") orelse (Opstr =:= "call.u")),
        CallTrap = (case al_truthy(IsNontail) of
    true -> 32;
    false -> 0
end bor RgTrap),
        RecDiv = case (Cname =:= FnName) of
            true -> 64;
            false -> 0
        end,
        Ch = case (Cname =:= nil orelse Cname =:= []) of
            true -> nil;
            false -> xa_sb_has_p(Cname, FnMap)
        end,
        case (Ch =:= nil orelse Ch =:= []) of
            true -> [(((AccEff bor OpEff) bor AttrEff) bor CallTrap) | Callees];
            false -> [(((AccEff bor AttrEff) bor CallTrap) bor RecDiv) | [Cname | Callees]]
        end;
        false -> case ((Opstr =:= "call.rt") orelse (Opstr =:= "tailcall.rt")) of
            true -> CallTrap_1 = (case (Opstr =:= "call.rt") of
    true -> 32;
    false -> 0
end bor RgTrap),
            Ae = xa_air_v_attr_eff_mask(Attrs, 0, nil),
            UseEff = case (al_truthy(PrivP) andalso al_truthy(al_car(Ae))) of
                true -> al_cdr(Ae);
                false -> (OpEff bor al_cdr(Ae))
            end,
            [((AccEff bor UseEff) bor CallTrap_1) | Callees];
            false -> case ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")) of
                true -> [(((AccEff bor OpEff) bor AttrEff) bor 32) | Callees];
                false -> [(((AccEff bor OpEff) bor AttrEff) bor RgTrap) | Callees]
            end
        end
    end.

%% Scan a block's instruction vector to aggregate local effects and intra-module call targets.
xa_air_l_scan_insts_eff(Insts, I, N, FnName, FnMap, PrivP, Eff, Callees) ->
    case (I >= N) of
        true -> [Eff | Callees];
        false ->
            Ins = al_at(Insts, I),
            R = xa_air_l_op_local_eff(xa_air_inst_op(Ins), xa_air_inst_args(Ins), xa_air_inst_attrs(Ins), FnName, FnMap, PrivP, Eff, Callees),
            xa_air_l_scan_insts_eff(Insts, al_wrap((I + 1)), N, FnName, FnMap, PrivP, al_car(R), al_cdr(R))
    end.

%% Scan all blocks and terminators of a function to collect its local effect bitmask and intra-module callee list.
xa_air_l_scan_blks_eff(Blocks, B, Nb, FnName, FnMap, PrivP, Eff, Callees) ->
    case (B >= Nb) of
        true -> [Eff | Callees];
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R1 = xa_air_l_scan_insts_eff(Insts, 0, al_len(Insts), FnName, FnMap, PrivP, Eff, Callees),
            Term = xa_air_blk_term(Blk),
            R2 = case (Term =:= nil orelse Term =:= []) of
                true -> R1;
                false -> xa_air_l_op_local_eff(xa_air_term_op(Term), xa_air_term_args(Term), xa_air_term_attrs(Term), FnName, FnMap, PrivP, al_car(R1), al_cdr(R1))
            end,
            xa_air_l_scan_blks_eff(Blocks, al_wrap((B + 1)), Nb, FnName, FnMap, PrivP, al_car(R2), al_cdr(R2))
    end.

%% Extract successor block indices referenced by `blk-ref` and `sw-arm` operands of a block terminator.
xa_air_l_term_succs(Args, Blkidx, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            A = al_car(Args),
            Tag = xa_air_v_op_tag(A),
            case (Tag =:= 'blk-ref') of
                true -> B = xa_sb_get_val(xa_air_v_op_arg1(A), Blkidx),
                xa_air_l_term_succs(al_cdr(Args), Blkidx, case (B =:= nil orelse B =:= []) of
    true -> Acc;
    false -> [B | Acc]
end);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = xa_air_v_op_arg2(A),
                    case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                        true ->
                            B_1 = xa_sb_get_val(xa_air_v_op_arg1(Bref), Blkidx),
                            xa_air_l_term_succs(al_cdr(Args), Blkidx, case (B_1 =:= nil orelse B_1 =:= []) of
    true -> Acc;
    false -> [B_1 | Acc]
end);
                        false -> xa_air_l_term_succs(al_cdr(Args), Blkidx, Acc)
                    end;
                    false -> xa_air_l_term_succs(al_cdr(Args), Blkidx, Acc)
                end
            end
    end.

%% Extract exception/handler successor block indices referenced by `h.catch.enter` instructions in a block.
xa_air_l_catch_succs(Insts, I, N, Blkidx, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Inst = al_at(Insts, I),
            Op = xa_air_inst_op(Inst),
            Opstr = al_str(Op),
            Flags = xa_air_v_op_flags(xa_air_op_info(Op)),
            case ((not ((Flags band 128) =:= 0)) orelse (Opstr =:= "h.catch.enter")) of
                true ->
                    Args = xa_air_inst_args(Inst),
                    A0 = case (is_list(Args) andalso Args =/= []) of
                        true -> al_car(Args);
                        false -> nil
                    end,
                    B = case ((not (A0 =:= nil orelse A0 =:= [])) andalso (xa_air_v_op_tag(A0) =:= 'blk-ref')) of
                        true -> xa_sb_get_val(xa_air_v_op_arg1(A0), Blkidx);
                        false -> nil
                    end,
                    xa_air_l_catch_succs(Insts, al_wrap((I + 1)), N, Blkidx, case (B =:= nil orelse B =:= []) of
    true -> Acc;
    false -> [B | Acc]
end);
                false -> xa_air_l_catch_succs(Insts, al_wrap((I + 1)), N, Blkidx, Acc)
            end
    end.

%% Collect all CFG successor block indices of a block from both `h.catch.enter` handlers and its terminator.
xa_air_l_blk_succs(Blk, Blkidx) ->
    Insts = xa_air_blk_insts(Blk),
    Term = xa_air_blk_term(Blk),
    Acc0 = xa_air_l_catch_succs(Insts, 0, al_len(Insts), Blkidx, nil),
    case (Term =:= nil orelse Term =:= []) of
        true -> Acc0;
        false -> xa_air_l_term_succs(xa_air_term_args(Term), Blkidx, Acc0)
    end.

%% Iterative DFS over a function's CFG detecting any cycle/back-edge (which implies potential divergence).
xa_air_l_has_back_edge_dfs(Stk, Vis, OnStk, Blocks, Blkidx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Top = al_car(Stk),
            B = al_car(Top),
            Rem = al_cdr(Top),
            case (Rem =:= nil orelse Rem =:= []) of
                true -> xa_air_l_has_back_edge_dfs(al_cdr(Stk), Vis, maps:remove(B, OnStk), Blocks, Blkidx);
                false ->
                    S = al_car(Rem),
                    Nstk = [[B | al_cdr(Rem)] | al_cdr(Stk)],
                    case al_truthy(xa_sb_has_p(S, OnStk)) of
                        true -> true;
                        false -> case al_null(xa_sb_has_p(S, Vis)) of
                            true -> xa_air_l_has_back_edge_dfs([[S | xa_air_l_blk_succs(al_at(Blocks, S), Blkidx)] | Nstk], xa_sb_put(S, true, Vis), xa_sb_put(S, true, OnStk), Blocks, Blkidx);
                            false -> xa_air_l_has_back_edge_dfs(Nstk, Vis, OnStk, Blocks, Blkidx)
                        end
                    end
            end
    end.

%% Test whether a function's CFG reachable from block 0 contains a loop back-edge.
xa_air_l_has_back_edge_fast_p(Blocks, Blkidx) ->
    S0 = xa_air_l_blk_succs(al_at(Blocks, 0), Blkidx),
    case (S0 =:= nil orelse S0 =:= []) of
        true -> nil;
        false -> xa_air_l_has_back_edge_dfs([[0 | S0]], xa_sb_put(0, true, #{}), xa_sb_put(0, true, #{}), Blocks, Blkidx)
    end.

%% Compute `(fn-name local-eff callees)` for one AIR function, adding divergence bit 64 when its CFG has
%% a back-edge.
xa_air_l_fn_local_info(Fn, FnMap, PrivP) ->
    Fname = xa_air_fn_name(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    R = xa_air_l_scan_blks_eff(Blocks, 0, Nb, Fname, FnMap, PrivP, 0, nil),
    Leff0 = al_car(R),
    LoopDiv = case ((Nb =< 0) orelse (not ((Leff0 band 64) =:= 0))) of
        true -> 0;
        false -> case al_truthy(xa_air_l_has_back_edge_fast_p(Blocks, Blkidx)) of
            true -> 64;
            false -> 0
        end
    end,
    [Fname, (Leff0 bor LoopDiv), al_cdr(R)].

%% Index all AIR functions in a module by name for intra-module call lookup during effect analysis.
xa_air_l_build_fn_map(Fns, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false ->
            Fn = al_car(Fns),
            xa_air_l_build_fn_map(al_cdr(Fns), xa_sb_put(xa_air_fn_name(Fn), Fn, M))
    end.

%% Compute local effect masks and callee lists for every function in the module.
xa_air_l_collect_local_infos(Fns, FnMap, PrivP, InfoAcc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(InfoAcc);
        false -> xa_air_l_collect_local_infos(al_cdr(Fns), FnMap, PrivP, [xa_air_l_fn_local_info(al_car(Fns), FnMap, PrivP) | InfoAcc])
    end.

%% Split per-function local info records into separate `name -> local-eff` and call-graph adjacency maps.
xa_air_l_build_leff_adj(Infos, LeffM, AdjM) ->
    case (Infos =:= nil orelse Infos =:= []) of
        true -> [LeffM | AdjM];
        false ->
            Info = al_car(Infos),
            xa_air_l_build_leff_adj(al_cdr(Infos), xa_sb_put(al_nth(0, Info), al_nth(1, Info), LeffM), xa_sb_put(al_nth(0, Info), al_nth(2, Info), AdjM))
    end.

%% Linear membership test for a string in a callee list (used to detect direct self-recursion cycles).
% -spec xa_air_l_has_str_p(xa_air_l_str_list(), string()) -> boolean().
xa_air_l_has_str_p(Xs, Target) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Target) of
            true -> true;
            false -> xa_air_l_has_str_p(al_cdr(Xs), Target)
        end
    end.

%% Pop nodes off Tarjan's SCC stack down to the component root and remove them from the on-stack set.
% -spec xa_air_l_tarjan_pop_scc(xa_air_l_str_list(), xa_air_l_str_set(), string(), xa_air_l_str_list()) -> list().
xa_air_l_tarjan_pop_scc(SccStk, OnScc, Root, SccAcc) ->
    case (SccStk =:= nil orelse SccStk =:= []) of
        true -> [SccAcc, nil, OnScc];
        false ->
            X = al_car(SccStk),
            RemStk = al_cdr(SccStk),
            On1 = maps:remove(X, OnScc),
            Acc1 = [X | SccAcc],
            case (X =:= Root) of
                true -> [Acc1, RemStk, On1];
                false -> xa_air_l_tarjan_pop_scc(RemStk, On1, Root, Acc1)
            end
    end.

%% Bitwise-OR the already-solved effect summaries of all outgoing callees from a node in an SCC.
% -spec xa_air_l_scc_callees_eff(xa_air_l_str_list(), xa_air_l_eff_map(), integer()) -> integer().
xa_air_l_scc_callees_eff(Callees, EffM, Acc) ->
    case (Callees =:= nil orelse Callees =:= []) of
        true -> Acc;
        false ->
            E = xa_sb_get_val(al_car(Callees), EffM),
            xa_air_l_scc_callees_eff(al_cdr(Callees), EffM, case (E =:= nil orelse E =:= []) of
    true -> Acc;
    false -> (Acc bor E)
end)
    end.

%% Compute the combined effect bitmask for an entire strongly connected component from its local effects
%% and outgoing callee summaries.
xa_air_l_scc_compute_eff(Nodes, LeffM, AdjM, EffM, Acc) ->
    case (Nodes =:= nil orelse Nodes =:= []) of
        true -> Acc;
        false ->
            U = al_car(Nodes),
            Le = xa_sb_get_val(U, LeffM),
            Ah = xa_sb_get(U, AdjM),
            Acc1 = case (Le =:= nil orelse Le =:= []) of
                true -> Acc;
                false -> (Acc bor Le)
            end,
            Acc2 = case (Ah =:= nil orelse Ah =:= []) of
                true -> Acc1;
                false -> xa_air_l_scc_callees_eff(al_cdr(Ah), EffM, Acc1)
            end,
            xa_air_l_scc_compute_eff(al_cdr(Nodes), LeffM, AdjM, EffM, Acc2)
    end.

%% Record the solved SCC effect summary for every function belonging to the component.
xa_air_l_scc_store_eff(Nodes, SccEff, EffM) ->
    case (Nodes =:= nil orelse Nodes =:= []) of
        true -> EffM;
        false -> xa_air_l_scc_store_eff(al_cdr(Nodes), SccEff, xa_sb_put(al_car(Nodes), SccEff, EffM))
    end.

%% Iterative Tarjan's SCC traversal over the call graph, solving effect summaries bottom-up and marking
%% cyclic SCCs with divergence bit 64.
xa_air_l_tarjan_dfs(DfsStk, LeffM, AdjM, IdxM, LowM, NextIdx, SccStk, OnScc, EffM) ->
    case (DfsStk =:= nil orelse DfsStk =:= []) of
        true -> [IdxM, LowM, NextIdx, SccStk, OnScc, EffM];
        false ->
            Top = al_car(DfsStk),
            U = al_nth(0, Top),
            Rem = al_nth(1, Top),
            case (is_list(Rem) andalso Rem =/= []) of
                true ->
                    V = al_car(Rem),
                    Dfs1 = [[U, al_cdr(Rem)] | al_cdr(DfsStk)],
                    VIdx = xa_sb_get_val(V, IdxM),
                    case (VIdx =:= nil orelse VIdx =:= []) of
                        true -> Ah = xa_sb_get(V, AdjM),
                        Vc = case (Ah =:= nil orelse Ah =:= []) of
                            true -> nil;
                            false -> al_cdr(Ah)
                        end,
                        xa_air_l_tarjan_dfs([[V, Vc] | Dfs1], LeffM, AdjM, xa_sb_put(V, NextIdx, IdxM), xa_sb_put(V, NextIdx, LowM), al_wrap((NextIdx + 1)), [V | SccStk], xa_sb_put(V, true, OnScc), EffM);
                        false -> case al_truthy(xa_sb_has_p(V, OnScc)) of
                            true -> ULow = xa_sb_get_val(U, LowM),
                            Low1 = case (VIdx < ULow) of
                                true -> xa_sb_put(U, VIdx, LowM);
                                false -> LowM
                            end,
                            xa_air_l_tarjan_dfs(Dfs1, LeffM, AdjM, IdxM, Low1, NextIdx, SccStk, OnScc, EffM);
                            false -> xa_air_l_tarjan_dfs(Dfs1, LeffM, AdjM, IdxM, LowM, NextIdx, SccStk, OnScc, EffM)
                        end
                    end;
                false ->
                    RemDfs = al_cdr(DfsStk),
                    UIdx = xa_sb_get_val(U, IdxM),
                    ULow_1 = xa_sb_get_val(U, LowM),
                    Low1_1 = case (is_list(RemDfs) andalso RemDfs =/= []) of
                        true ->
                            P = al_nth(0, al_car(RemDfs)),
                            PLow = xa_sb_get_val(P, LowM),
                            case (ULow_1 < PLow) of
                                true -> xa_sb_put(P, ULow_1, LowM);
                                false -> LowM
                            end;
                        false -> LowM
                    end,
                    case (not (ULow_1 =:= UIdx)) of
                        true -> xa_air_l_tarjan_dfs(RemDfs, LeffM, AdjM, IdxM, Low1_1, NextIdx, SccStk, OnScc, EffM);
                        false ->
                            Pr = xa_air_l_tarjan_pop_scc(SccStk, OnScc, U, nil),
                            Nodes = al_nth(0, Pr),
                            SccStk1 = al_nth(1, Pr),
                            OnScc1 = al_nth(2, Pr),
                            CycP = case al_pairp(al_cdr(Nodes)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> begin
                                Ah_1 = xa_sb_get(U, AdjM),
                                case (not (Ah_1 =:= nil orelse Ah_1 =:= [])) of true -> xa_air_l_has_str_p(al_cdr(Ah_1), U); false -> nil end
                            end end,
                            BaseEff = case al_truthy(CycP) of
                                true -> 64;
                                false -> 0
                            end,
                            SccEff = xa_air_l_scc_compute_eff(Nodes, LeffM, AdjM, EffM, BaseEff),
                            EffM1 = xa_air_l_scc_store_eff(Nodes, SccEff, EffM),
                            xa_air_l_tarjan_dfs(RemDfs, LeffM, AdjM, IdxM, Low1_1, NextIdx, SccStk1, OnScc1, EffM1)
                    end
            end
    end.

%% Drive Tarjan's SCC effect propagation across all unvisited functions in the module.
xa_air_l_tarjan_outer(Infos, LeffM, AdjM, IdxM, LowM, NextIdx, SccStk, OnScc, EffM) ->
    case (Infos =:= nil orelse Infos =:= []) of
        true -> EffM;
        false ->
            U = al_nth(0, al_car(Infos)),
            case al_truthy(xa_sb_has_p(U, IdxM)) of
                true -> xa_air_l_tarjan_outer(al_cdr(Infos), LeffM, AdjM, IdxM, LowM, NextIdx, SccStk, OnScc, EffM);
                false ->
                    Ah = xa_sb_get(U, AdjM),
                    Uc = case (Ah =:= nil orelse Ah =:= []) of
                        true -> nil;
                        false -> al_cdr(Ah)
                    end,
                    St = xa_air_l_tarjan_dfs([[U, Uc]], LeffM, AdjM, xa_sb_put(U, NextIdx, IdxM), xa_sb_put(U, NextIdx, LowM), al_wrap((NextIdx + 1)), [U | SccStk], xa_sb_put(U, true, OnScc), EffM),
                    xa_air_l_tarjan_outer(al_cdr(Infos), LeffM, AdjM, al_nth(0, St), al_nth(1, St), al_nth(2, St), al_nth(3, St), al_nth(4, St), al_nth(5, St))
            end
    end.

%% Rebuild each AIR function record with its converged interprocedural effect summary bitmask.
xa_air_l_apply_effs(Fns, EffM, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Fname = xa_air_fn_name(Fn),
            Eff = xa_sb_get_val(Fname, EffM),
            Nfn = xa_air_mk_fn(Fname, xa_air_fn_params(Fn), xa_air_fn_rets(Fn), Eff, xa_air_fn_caps(Fn), xa_air_fn_blocks(Fn), xa_air_fn_valtbl(Fn), xa_air_fn_valord(Fn), xa_air_fn_blkidx(Fn), xa_air_fn_attrs(Fn)),
            xa_air_l_apply_effs(al_cdr(Fns), EffM, [Nfn | Acc])
    end.

%% Run the call-graph SCC effect summary fixpoint pass with explicit privilege flag (`priv-p`).
xa_air_l_fix_effects_opts(Fns, PrivP) ->
    FnMap = xa_air_l_build_fn_map(Fns, #{}),
    Infos = xa_air_l_collect_local_infos(Fns, FnMap, PrivP, nil),
    Maps = xa_air_l_build_leff_adj(Infos, #{}, #{}),
    EffM = xa_air_l_tarjan_outer(Infos, al_car(Maps), al_cdr(Maps), #{}, #{}, 0, nil, #{}, #{}),
    xa_air_l_apply_effs(Fns, EffM, nil).

%% Run the call-graph SCC effect summary fixpoint pass (unprivileged default) and attach effect masks to all functions.
xa_air_l_fix_effects(Fns) ->
    xa_air_l_fix_effects_opts(Fns, nil).

%% Lower a module's top-level S-expression forms into an AIR-H module, supporting custom entry name,
%% pure-closure flag, and external function signatures.
xa_air_lower_mod_forms_ext(ModName, Forms, TopFnName, PureCloVerified, ExtSigs) ->
    Mn = begin
        S = xa_air_ident_str(ModName),
        case is_list(S) of
            true -> S;
            false -> "module"
        end
    end,
    Tfn = case (TopFnName =:= nil orelse TopFnName =:= []) of
        true -> "xa_main";
        false -> case (is_list(TopFnName) andalso (al_len(TopFnName) > 0)) of
            true -> TopFnName;
            false -> Ts = xa_air_ident_str(TopFnName),
            case is_list(Ts) of
                true -> Ts;
                false -> "xa_main"
            end
        end
    end,
    case (not al_truthy(xa_air_proper_list_p(Forms))) of
        true -> xa_air_err("air-lower: forms must be a proper list");
        false ->
            Sr = xa_air_l_scan_top_loop(Forms, case (ExtSigs =:= nil orelse ExtSigs =:= []) of
    true -> #{};
    false -> ExtSigs
end, nil, nil, Tfn),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> Sr;
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    Defs = al_nth(1, al_cdr(Sr)),
                    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, 0),
                    St0a = xa_air_l_st_set_opts(St0, PureCloVerified, nil, nil, Tfn),
                    Lr = xa_air_l_lower_defs_loop(Defs, St0a, nil),
                    case al_truthy(xa_air_err_p(Lr)) of
                        true -> Lr;
                        false ->
                            Fns0 = al_car(al_cdr(Lr)),
                            Data = al_cdr(al_cdr(Lr)),
                            Fns = xa_air_l_fix_effects(Fns0),
                            xa_air_ok(xa_air_mk_mod(Mn, Data, Fns, ["target-independent"]))
                    end
            end
    end.

%% Internal wrapper forwarding module-form lowering with no external signatures.
xa_air_l_lower_mod_forms_opts(ModName, Forms, TopFnName, PureCloVerified) ->
    xa_air_lower_mod_forms_ext(ModName, Forms, TopFnName, PureCloVerified, nil).

%% Test whether a string appears in a list of strings (used for reserved-name and capability-list checks).
% -spec xa_air_l_cmod_in_str_list_p(string(), xa_air_l_str_list()) -> boolean().
xa_air_l_cmod_in_str_list_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_l_cmod_in_str_list_p(S, al_cdr(Xs))
        end
    end.

%% Convert a compiler-module `struct:<name>` type string into its runtime tag symbol name `__struct_<name>`.
% -spec xa_air_l_cmod_tag_sym_name(string()) -> string().
xa_air_l_cmod_tag_sym_name(Pt) ->
    Low = string:lowercase(Pt),
    case ((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "struct:")) of
        true -> ("__struct_" ++ al_sub(Low, 7, al_len(Low)));
        false -> ("__struct_" ++ Low)
    end.

%% Collapse a function body expression list into a single expression (wrapping multi-form bodies in `progn`).
% -spec xa_air_l_cmod_body_expr(list()) -> any().
xa_air_l_cmod_body_expr(Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Body)) of
            true -> al_car(Body);
            false -> [progn | Body]
        end
    end.

%% Synthesize a source-level runtime guard expression validating a struct (boxed or raw-f64/raw-i64) or
%% ADT value against its tag and arity.
xa_air_l_cmod_struct_guard_expr(VarSym, Pt, Cmod) ->
    case (not is_list(Pt)) of
        true -> nil;
        false -> case (Pt =:= "pvec") of
            true -> ['and', ['__xa_b_vecp', VarSym], ['__xa_b_fx=', ['__xa_b_vec-len', VarSym], 5], ['__xa_b_eq', ['__xa_b_vec-ref', VarSym, 0], [quote, '__pvec']], ['let', [['__air_pcnt', ['__xa_b_vec-ref', VarSym, 1]], ['__air_pshf', ['__xa_b_vec-ref', VarSym, 2]], ['__air_proot', ['__xa_b_vec-ref', VarSym, 3]], ['__air_ptail', ['__xa_b_vec-ref', VarSym, 4]]], ['and', ['__xa_b_numberp', '__air_pcnt'], ['__xa_b_>=', '__air_pcnt', 0], ['__xa_b_<=', '__air_pcnt', 1152921504606846975], ['__xa_b_numberp', '__air_pshf'], ['__xa_b_>=', '__air_pshf', 5], ['__xa_b_<=', '__air_pshf', 60], ['if', ['__xa_b_fx=', '__air_pshf', 60], true, ['__xa_b_fx=', ['__xa_b_fxand', ['__xa_b_fxshr', 37191016277640224, '__air_pshf'], 1], 1]], ['__xa_b_vecp', '__air_ptail'], ['__xa_b_fx=', ['__xa_b_vec-len', '__air_ptail'], 32], ['or', ['__xa_b_null', '__air_proot'], ['and', ['__xa_b_vecp', '__air_proot'], ['__xa_b_fx=', ['__xa_b_vec-len', '__air_proot'], 32]]]]]];
            false -> Nf = xa_typ_struct_nf(Pt, Cmod),
            case is_number(Nf) of
                true -> Tsym = al_sym(xa_air_l_cmod_tag_sym_name(Pt)),
                case (al_truthy(xa_typ_struct_all_f64_p(Pt, Cmod)) andalso (Nf >= 1)) of
                    true -> ['__xa_raw_f64_struct_p', VarSym, Nf, [quote, Tsym]];
                    false -> case (al_truthy(xa_typ_struct_all_i64_p(Pt, Cmod)) andalso (Nf >= 1)) of
                        true -> ['__xa_raw_i64_struct_p', VarSym, Nf, [quote, Tsym]];
                        false -> ['and', ['__xa_b_vecp', VarSym], ['__xa_b_fx=', ['__xa_b_vec-len', VarSym], (Nf + 1)], ['__xa_b_eq', ['__xa_b_vec-ref', VarSym, 0], [quote, Tsym]]]
                    end
                end;
                false -> case ((not al_null(xa_typ_data_rec(Pt, Cmod))) orelse ((al_len(Pt) >= 4) andalso (al_sub(Pt, 0, 4) =:= "adt:"))) of
                    true -> Dpt = case ((al_len(Pt) >= 4) andalso (al_sub(Pt, 0, 4) =:= "adt:")) of
                        true -> ("data:" ++ al_sub(Pt, 4, al_len(Pt)));
                        false -> Pt
                    end,
                    Drec = xa_typ_data_rec(Dpt, Cmod),
                    case (Drec =:= nil orelse Drec =:= []) of
                        true -> nil;
                        false ->
                            Base = al_car(Drec),
                            Nvars = xa_list_len(al_nth(1, Drec)),
                            ['and', ['__xa_b_vecp', VarSym], ['__xa_b_fx>=', ['__xa_b_vec-len', VarSym], 1], ['let', [['__air_tag', ['__xa_b_vec-ref', VarSym, 0]]], ['and', ['__xa_b_numberp', '__air_tag'], ['__xa_b_>=', '__air_tag', Base], ['__xa_b_<', '__air_tag', (Base + Nvars)]]]]
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Wrap a compiler-module function body in a `let` checking its struct/ADT return guard before returning.
xa_air_l_cmod_wrap_ret_guard(Body, Rtype, Cmod) ->
    G = xa_air_l_cmod_struct_guard_expr('__air_ret', Rtype, Cmod),
    case (G =:= nil orelse G =:= []) of
        true -> Body;
        false -> [['let', [['__air_ret', xa_air_l_cmod_body_expr(Body)]], ['if', G, '__air_ret', ['__xa_b_error', "Runtime type error\n"]]]]
    end.

%% Check whether any parameter in a compiler-module function signature requires a synthesized struct/ADT
%% runtime guard.
xa_air_l_cmod_has_struct_param_p(Ptypes, Cmod) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> nil;
        false ->
            Pt = al_car(Ptypes),
            case (is_list(Pt) andalso (not al_null(xa_air_l_cmod_struct_guard_expr(p, Pt, Cmod)))) of
                true -> true;
                false -> xa_air_l_cmod_has_struct_param_p(al_cdr(Ptypes), Cmod)
            end
    end.

%% Zip parameter symbols with their declared types in reverse order for inside-out guard wrapping.
% -spec xa_air_l_cmod_rev_param_types(list(), list(), list(), list()) -> {list(), list()}.
xa_air_l_cmod_rev_param_types(Params, Ptypes, Pacc, Tacc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Pacc | Tacc];
        false ->
            Pt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                true -> al_car(Ptypes);
                false -> 0
            end,
            Npt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                true -> al_cdr(Ptypes);
                false -> nil
            end,
            xa_air_l_cmod_rev_param_types(al_cdr(Params), Npt, [al_car(Params) | Pacc], [Pt | Tacc])
    end.

%% Wrap a function body in nested `if` runtime struct/ADT parameter guards preserving left-to-right check order.
% -spec xa_air_l_cmod_wrap_param_guards_rev(list(), list(), list(), any()) -> list().
xa_air_l_cmod_wrap_param_guards_rev(Rparams, Rptypes, Body, Cmod) ->
    case ((Rparams =:= nil orelse Rparams =:= []) orelse (Rptypes =:= nil orelse Rptypes =:= [])) of
        true -> Body;
        false ->
            P = al_car(Rparams),
            Pt = al_car(Rptypes),
            G = xa_air_l_cmod_struct_guard_expr(P, Pt, Cmod),
            Nbody = case (G =:= nil orelse G =:= []) of
                true -> Body;
                false -> [['if', G, xa_air_l_cmod_body_expr(Body), ['__xa_b_error', "Runtime type error\n"]]]
            end,
            xa_air_l_cmod_wrap_param_guards_rev(al_cdr(Rparams), al_cdr(Rptypes), Nbody, Cmod)
    end.

%% The struct/ADT guards are emitted as source calls to `__xa_b_*` aliases and special forms (and bind
%% `__air_ret`/`__air_tag`). A user parameter with one of these names would capture them, so such params
%% are alpha-renamed first.
% -spec xa_air_l_cmod_guard_reserved_names() -> xa_air_l_str_list().
xa_air_l_cmod_guard_reserved_names() ->
    ["__xa_b_vecp", "__xa_b_vec-len", "__xa_b_vec-ref", "__xa_b_eq", "__xa_b_fx=", "__xa_b_fx>=", "__xa_b_numberp", "__xa_b_>=", "__xa_b_<", "__xa_b_<=", "__xa_b_fxand", "__xa_b_fxshr", "__xa_b_null", "__xa_b_error", "and", "or", "if", "let", "quote", "__air_ret", "__air_tag", "__air_pcnt", "__air_pshf", "__air_proot", "__air_ptail", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p"].

%% Check whether any parameter name collides with the builtins/temporaries referenced by synthesized
%% struct/ADT guards.
% -spec xa_air_l_cmod_any_reserved_param_p(list()) -> boolean().
xa_air_l_cmod_any_reserved_param_p(Params) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false -> case (is_atom(al_car(Params)) andalso al_truthy(xa_air_l_cmod_in_str_list_p(al_str(al_car(Params)), xa_air_l_cmod_guard_reserved_names()))) of
            true -> true;
            false -> xa_air_l_cmod_any_reserved_param_p(al_cdr(Params))
        end
    end.

%% Generate fresh `__xa_gp<idx>` alpha-renamed parameter symbols so guard expressions cannot be shadowed
%% by user parameters.
% -spec xa_air_l_cmod_guard_fresh_params(list(), integer(), xa_air_l_sym_list()) -> xa_air_l_sym_list().
xa_air_l_cmod_guard_fresh_params(Params, Idx, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_l_cmod_guard_fresh_params(al_cdr(Params), (Idx + 1), [al_sym(("__xa_gp" ++ al_str(Idx))) | Acc])
    end.

%% Recognize a single-expression body calling `__xa_raw_i64_ref` (whose i64 result can be a bignum,
%% skipping a fixnum-only return guard).
% -spec xa_air_l_cmod_raw_i64_ref_p(list()) -> boolean().
xa_air_l_cmod_raw_i64_ref_p(Body) ->
    case ((is_list(Body) andalso Body =/= []) andalso al_null(al_cdr(Body))) of
        true ->
            E = al_car(Body),
            ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)) andalso (al_str(al_car(E)) =:= "__xa_raw_i64_ref"));
        false -> nil
    end.

%% Recognize a raw-i64-struct constructor or single-field `vec-set` updater whose `i64` parameters accept
%% bignums within 64-bit range.
xa_air_l_cmod_raw_i64_ctor_p(Rtype, Body, Cmod) ->
    case al_null(xa_typ_struct_all_i64_p(Rtype, Cmod)) of
        true -> nil;
        false -> case ((is_list(Body) andalso Body =/= []) andalso al_null(al_cdr(Body))) of
            true -> E = al_car(Body),
            case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E))) of
                true ->
                    Hn = al_str(al_car(E)),
                    case (Hn =:= "__xa_raw_i64_struct") of
                        true -> true;
                        false -> case (Hn =:= "vec-set") of
                            true -> ((xa_list_len(al_cdr(E)) =:= 3) andalso is_atom(al_nth(1, E)) andalso is_number(al_nth(2, E)) andalso is_atom(al_nth(3, E)));
                            false -> nil
                        end
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Map a compiler-module type code (`1` -> `i64`, primitive type string) to a scalar AIR guard name,
%% excluding `any`/`bool`/struct/ADT types.
xa_air_l_cmod_type_sym_name(Tc, Allowbig) ->
    case (al_truthy(Allowbig) andalso (Tc =:= 1)) of
        true -> nil;
        false -> case ((Tc =:= nil orelse Tc =:= []) orelse (Tc =:= 0) orelse (Tc =:= "bool") orelse (Tc =:= "pvec")) of
            true -> nil;
            false -> case (Tc =:= 1) of
                true -> "i64";
                false -> case is_list(Tc) of
                    true -> case (((al_len(Tc) >= 7) andalso (al_sub(Tc, 0, 7) =:= "struct:")) orelse ((al_len(Tc) >= 4) andalso (al_sub(Tc, 0, 4) =:= "adt:"))) of
                        true -> nil;
                        false -> Tc
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Map a type string (stripping any leading `!`) to its canonical AIR guard kind.
xa_air_l_cmod_guard_kind_str(S) ->
    case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
        true -> xa_air_l_guard_kind_sym(al_sub(S, 1, al_len(S)));
        false -> xa_air_l_guard_kind_sym(S)
    end.

%% Validate compiler-module function parameters and pair each name with its scalar AIR guard kind.
xa_air_l_cmod_collect_params(Ps, Ptypes, Allowbig, Seen, RawsRev) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_air_ok([lists:reverse(RawsRev) | Seen]);
        false ->
            P = al_car(Ps),
            case (not is_atom(P)) of
                true -> xa_air_err("air-lower: malformed parameter");
                false ->
                    Nm = xa_air_l_var_sym_str(P),
                    case (Nm =:= nil orelse Nm =:= []) of
                        true -> xa_air_err("air-lower: invalid parameter name");
                        false -> case al_truthy(xa_sb_has_p(Nm, Seen)) of
                            true -> xa_air_err(("air-lower: duplicate parameter " ++ Nm));
                            false -> Pt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                                true -> al_car(Ptypes);
                                false -> 0
                            end,
                            Npt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                                true -> al_cdr(Ptypes);
                                false -> nil
                            end,
                            Ts = xa_air_l_cmod_type_sym_name(Pt, Allowbig),
                            Gk = case (Ts =:= nil orelse Ts =:= []) of
                                true -> nil;
                                false -> xa_air_l_cmod_guard_kind_str(Ts)
                            end,
                            xa_air_l_cmod_collect_params(al_cdr(Ps), Npt, Allowbig, xa_sb_put(Nm, true, Seen), [[Nm | Gk] | RawsRev])
                        end
                    end
            end
    end.

%% Convert a compiler-module function's list of declared capability strings into an AIR capability bitmask.
xa_air_l_cmod_caps_mask(Dcaps, Mask) ->
    case (Dcaps =:= nil orelse Dcaps =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            Raw = al_car(Dcaps),
            Low = string:lowercase(Raw),
            Bit = xa_air_cap_bit(Low),
            case (Low =:= "pure") of
                true -> xa_air_err("air-lower: !pure is removed; functions are pure by default");
                false -> case (Bit =:= 0) of
                    true -> xa_air_err(("air-lower: unknown capability !" ++ Raw));
                    false -> xa_air_l_cmod_caps_mask(al_cdr(Dcaps), (Mask bor Bit))
                end
            end
    end.

%% Build a structured return-guard descriptor for a struct (`struct`/`raw-f64-struct`/`raw-i64-struct`),
%% persistent vector (`pvec`), or ADT return type.
xa_air_l_cmod_struct_ret_guard(Pt, Cmod) ->
    case (not is_list(Pt)) of
        true -> nil;
        false -> case (Pt =:= "pvec") of
            true -> [pvec];
            false -> Nf = xa_typ_struct_nf(Pt, Cmod),
            case is_number(Nf) of
                true -> Tsym = xa_air_l_cmod_tag_sym_name(Pt),
                case (al_truthy(xa_typ_struct_all_f64_p(Pt, Cmod)) andalso (Nf >= 1)) of
                    true -> ['raw-f64-struct', Nf, Tsym];
                    false -> case (al_truthy(xa_typ_struct_all_i64_p(Pt, Cmod)) andalso (Nf >= 1)) of
                        true -> ['raw-i64-struct', Nf, Tsym];
                        false -> [struct, Nf, Tsym]
                    end
                end;
                false -> case ((not al_null(xa_typ_data_rec(Pt, Cmod))) orelse ((al_len(Pt) >= 4) andalso (al_sub(Pt, 0, 4) =:= "adt:"))) of
                    true -> Dpt = case ((al_len(Pt) >= 4) andalso (al_sub(Pt, 0, 4) =:= "adt:")) of
                        true -> ("data:" ++ al_sub(Pt, 4, al_len(Pt)));
                        false -> Pt
                    end,
                    Drec = xa_typ_data_rec(Dpt, Cmod),
                    case (Drec =:= nil orelse Drec =:= []) of
                        true -> nil;
                        false -> [adt, al_car(Drec), xa_list_len(al_nth(1, Drec))]
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Convert one compiled-module (`cmod`) function record into an AIR-lowerable def record with struct/ADT
%% guards, tracing, and caps.
xa_air_l_cmod_build_def(Fname, Frec, Cmod, Ftypes, Fncaps, Tfn) ->
    case (Fname =:= "xa-std-lparen") of
        true -> xa_air_ok(["xa-std-lparen", nil, 1, 0, [xa_std_lparen()], nil, nil, nil, nil, nil]);
        false -> case (Fname =:= "xa-std-rparen") of
            true -> xa_air_ok(["xa-std-rparen", nil, 1, 0, [xa_std_rparen()], nil, nil, nil, nil, nil]);
            false -> Oparams0 = al_nth(2, Frec),
            Body0 = al_nth(3, Frec),
            Obody1 = case (Body0 =:= nil orelse Body0 =:= []) of
                true -> [nil];
                false -> Body0
            end,
            Fthit = case (Ftypes =:= nil orelse Ftypes =:= []) of
                true -> nil;
                false -> xa_sb_get(Fname, Ftypes)
            end,
            Ptypes = case (Fthit =:= nil orelse Fthit =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Fthit))
            end,
            Rtype = case (Fthit =:= nil orelse Fthit =:= []) of
                true -> 0;
                false -> al_cdr(al_cdr(Fthit))
            end,
            Sguard = xa_air_l_cmod_struct_ret_guard(Rtype, Cmod),
            GuardP = xa_air_l_cmod_has_struct_param_p(Ptypes, Cmod),
            RenameP = case al_truthy(GuardP) of true -> xa_air_l_cmod_any_reserved_param_p(Oparams0); false -> nil end,
            Params0 = case al_truthy(RenameP) of
                true -> xa_air_l_cmod_guard_fresh_params(Oparams0, 0, nil);
                false -> Oparams0
            end,
            Body1 = case al_truthy(RenameP) of
                true -> [['let' | [xa_trace_param_bnds(Oparams0, Params0, nil) | Obody1]]];
                false -> Obody1
            end,
            TracedP = case (not (Tfn =:= nil orelse Tfn =:= [])) of true -> xa_trace_matches_p(Tfn, Fname); false -> nil end,
            Tr = case al_truthy(TracedP) of
                true -> xa_maybe_trace_fn(Fname, Params0, Body1, Cmod);
                false -> [Params0 | Body1]
            end,
            UseParams = al_car(Tr),
            Body3 = al_cdr(Tr),
            Body4 = case al_null(xa_air_l_cmod_has_struct_param_p(Ptypes, Cmod)) of
                true -> Body3;
                false ->
                    Rp = xa_air_l_cmod_rev_param_types(UseParams, Ptypes, nil, nil),
                    xa_air_l_cmod_wrap_param_guards_rev(al_car(Rp), al_cdr(Rp), Body3, Cmod)
            end,
            Body = xa_air_l_strip_contracts(Body4),
            Allowbig = xa_air_l_cmod_raw_i64_ctor_p(Rtype, Obody1, Cmod),
            Pr = xa_air_l_cmod_collect_params(UseParams, Ptypes, Allowbig, #{}, nil),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> Pr;
                false -> case (xa_list_len(UseParams) > 1030) of
                    true -> xa_air_err(("air-lower: Too many call arguments (max 1030) in " ++ Fname));
                    false -> case (Body =:= nil orelse Body =:= []) of
                        true -> xa_air_err(("air-lower: empty body in " ++ Fname));
                        false -> Chit = case (Fncaps =:= nil orelse Fncaps =:= []) of
                            true -> nil;
                            false -> xa_sb_get(Fname, Fncaps)
                        end,
                        Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                            true -> nil;
                            false -> al_cdr(Chit)
                        end,
                        Dcaps0 = case (Cspec =:= nil orelse Cspec =:= []) of
                            true -> nil;
                            false -> al_car(Cspec)
                        end,
                        NeedIo = case (not (Tfn =:= nil orelse Tfn =:= [])) of true -> case TracedP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((al_len(Fname) < 7) orelse (not (al_sub(Fname, 0, 7) =:= "xa-std-"))) end; false -> nil end,
                        Dcaps = case (al_truthy(NeedIo) andalso al_null(xa_air_l_cmod_in_str_list_p("io", Dcaps0))) of
                            true -> ["io" | Dcaps0];
                            false -> Dcaps0
                        end,
                        Cr = case (Dcaps =:= nil orelse Dcaps =:= []) of
                            true -> xa_air_ok(0);
                            false -> xa_air_l_cmod_caps_mask(Dcaps, 0)
                        end,
                        case al_truthy(xa_air_err_p(Cr)) of
                            true -> Cr;
                            false ->
                                Pinfo = xa_air_l_finalize_params_loop(al_car(al_cdr(Pr)), al_cdr(al_cdr(Pr)), 0, nil, nil, nil),
                                RsymStr = case (not (Sguard =:= nil orelse Sguard =:= [])) of
                                    true -> nil;
                                    false -> case ((Rtype =:= 1) andalso al_truthy(xa_air_l_cmod_raw_i64_ref_p(Obody1))) of
                                        true -> nil;
                                        false -> case (((Rtype =:= 0) orelse (Rtype =:= "bool")) andalso (xa_cmod_declared_retcnt(Fname, Cmod) =:= 1)) of
                                            true -> "any";
                                            false -> xa_air_l_cmod_type_sym_name(Rtype, nil)
                                        end
                                    end
                                end,
                                HasRet = ((not (Sguard =:= nil orelse Sguard =:= [])) orelse (not (RsymStr =:= nil orelse RsymStr =:= []))),
                                Rgk = case (not (Sguard =:= nil orelse Sguard =:= [])) of
                                    true -> Sguard;
                                    false -> case al_truthy(HasRet) of
                                        true -> xa_air_l_cmod_guard_kind_str(RsymStr);
                                        false -> nil
                                    end
                                end,
                                Rguards = case (Rgk =:= nil orelse Rgk =:= []) of
                                    true -> nil;
                                    false -> [Rgk]
                                end,
                                FbipPn = case al_truthy(xa_cmod_o2_p(Cmod)) of
                                    true -> xa_air_l_cmod_fbip_pnames_loop(Fname, al_nth(2, Pinfo), Cmod, nil, nil);
                                    false -> nil
                                end,
                                xa_air_ok([Fname, al_nth(0, Pinfo), 1, al_cdr(Cr), Body, nil, al_nth(1, Pinfo), Rguards, HasRet, al_nth(2, Pinfo), FbipPn])
                        end
                    end
                end
            end
        end
    end.

%% Iterate over a compiler module's ordered function names to build normalized AIR def records and
%% signature entries.
xa_air_l_cmod_scan_defs_loop(Names, Funs, Cmod, Ftypes, Fncaps, Tfn, FnSigs, DefsRev) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> xa_air_ok([FnSigs | DefsRev]);
        false ->
            Fname = al_car(Names),
            Fhit = xa_sb_get(Fname, Funs),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> xa_air_l_cmod_scan_defs_loop(al_cdr(Names), Funs, Cmod, Ftypes, Fncaps, Tfn, FnSigs, DefsRev);
                false -> case al_truthy(xa_sb_has_p(Fname, FnSigs)) of
                    true -> xa_air_err(("air-lower: duplicate function " ++ Fname));
                    false -> Dr = xa_air_l_cmod_build_def(Fname, al_cdr(Fhit), Cmod, Ftypes, Fncaps, Tfn),
                    case al_truthy(xa_air_err_p(Dr)) of
                        true -> Dr;
                        false ->
                            D = al_cdr(Dr),
                            Nsigs = xa_sb_put(Fname, [xa_list_len(al_nth(1, D)), al_nth(2, D), al_nth(3, D), al_nth(7, D)], FnSigs),
                            xa_air_l_cmod_scan_defs_loop(al_cdr(Names), Funs, Cmod, Ftypes, Fncaps, Tfn, Nsigs, [D | DefsRev])
                    end
                end
            end
    end.

%% Parse keyword-style `cmod` lowering options (`mod-name`, `pure-clo`, `ext-sigs`) from a property list.
xa_air_l_cmod_parse_plist(Xs, Mn, Pc, Es) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> [Mn, Pc, Es];
        false ->
            K = string:lowercase(al_str(al_car(Xs))),
            V = al_car(al_cdr(Xs)),
            case ((K =:= "mod-name") orelse (K =:= ":mod-name")) of
                true -> xa_air_l_cmod_parse_plist(al_cdr(al_cdr(Xs)), case is_list(V) of
    true -> V;
    false -> Mn
end, Pc, Es);
                false -> case ((K =:= "pure-clo") orelse (K =:= ":pure-clo") orelse (K =:= "pure-clo-verified") orelse (K =:= ":pure-clo-verified")) of
                    true -> xa_air_l_cmod_parse_plist(al_cdr(al_cdr(Xs)), Mn, V, Es);
                    false -> case ((K =:= "ext-sigs") orelse (K =:= ":ext-sigs")) of
                        true -> xa_air_l_cmod_parse_plist(al_cdr(al_cdr(Xs)), Mn, Pc, V);
                        false -> xa_air_l_cmod_parse_plist(al_cdr(al_cdr(Xs)), Mn, Pc, Es)
                    end
                end
            end
    end.

%% Normalize flexible `cmod` lowering options (nil, bool, map, plist, or positional list) into `(mod-name
%% pure-clo ext-sigs)`.
xa_air_l_cmod_parse_opts(Opts) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> ["module", nil, nil];
        false -> case (Opts =:= true) of
            true -> ["module", true, nil];
            false -> case is_map(Opts) of
                true -> Mn = maps:get("mod-name", Opts, nil),
                [case is_list(Mn) of
    true -> Mn;
    false -> "module"
end, maps:get("pure-clo", Opts, nil), maps:get("ext-sigs", Opts, nil)];
                false -> case (is_list(Opts) andalso Opts =/= []) of
                    true -> case is_atom(al_car(Opts)) of
                        true -> xa_air_l_cmod_parse_plist(Opts, "module", nil, nil);
                        false ->
                            Mn_1 = al_nth(0, Opts),
                            [case is_list(Mn_1) of
    true -> Mn_1;
    false -> "module"
end, case al_pairp(al_cdr(Opts)) of
    true -> al_nth(1, Opts);
    false -> nil
end, case (al_pairp(al_cdr(Opts)) andalso al_pairp(al_cdr(al_cdr(Opts)))) of
    true -> al_nth(2, Opts);
    false -> nil
end]
                    end;
                    false -> ["module", (not (Opts =:= nil orelse Opts =:= [])), nil]
                end
            end
        end
    end.

%% Extract function definitions and top-level forms from a compiler module (`cmod`), append `xa_main`,
%% and resolve return arities.
xa_air_l_scan_cmod(Cmod, TopFn, ExtSigs) ->
    Tfn = case (TopFn =:= nil orelse TopFn =:= []) of
        true -> "xa_main";
        false -> case (is_list(TopFn) andalso (al_len(TopFn) > 0)) of
            true -> TopFn;
            false -> Ts = xa_air_ident_str(TopFn),
            case is_list(Ts) of
                true -> Ts;
                false -> "xa_main"
            end
        end
    end,
    Tt = xa_cmod_typtbl(Cmod),
    Ftypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    Dr = xa_air_l_cmod_scan_defs_loop(xa_cmod_xcmfunord(Cmod), xa_cmod_xcmfuns(Cmod), Cmod, Ftypes, xa_cmod_fncaps(Cmod), xa_cmod_trace_fn(Cmod), case (ExtSigs =:= nil orelse ExtSigs =:= []) of
    true -> #{};
    false -> ExtSigs
end, nil),
    case al_truthy(xa_air_err_p(Dr)) of
        true -> Dr;
        false ->
            FnSigs0 = al_car(al_cdr(Dr)),
            DefsRev = al_cdr(al_cdr(Dr)),
            Tops = xa_cmod_xcmtops(Cmod),
            case (Tops =:= nil orelse Tops =:= []) of
                true -> xa_air_ok(xa_air_l_resolve_retcnts(lists:reverse(DefsRev), FnSigs0));
                false -> xa_air_l_scan_top_loop(Tops, FnSigs0, DefsRev, nil, Tfn)
            end
    end.

%% Determine module-wide `pureclop` for `cmod` lowering: true only when requested and `xa-check-fn-caps-mod`
%% recorded `" ?xe " = 0` (no escaping effectful closures) in `xcmglobs`.
xa_air_l_cmod_pure_clo_p(Cmod, PureCloVerified) ->
    case (PureCloVerified =:= nil orelse PureCloVerified =:= []) of
        true -> nil;
        false ->
            Globs = xa_cmod_xcmglobs(Cmod),
            Hit = case (Globs =:= nil orelse Globs =:= []) of
                true -> nil;
                false -> xa_sb_get(" ?xe ", Globs)
            end,
            ((not (Hit =:= nil orelse Hit =:= [])) andalso (al_cdr(Hit) =:= 0))
    end.

%% Lower an entire compiler module (`cmod`) into a target-independent AIR-H module with converged
%% interprocedural effects.
xa_air_l_lower_mod_cmod_opts(Cmod, TopFn, Opts) ->
    Op = xa_air_l_cmod_parse_opts(Opts),
    ModName = al_nth(0, Op),
    PureCloVerified = xa_air_l_cmod_pure_clo_p(Cmod, al_nth(1, Op)),
    ExtSigs = al_nth(2, Op),
    Mn = begin
        S = xa_air_ident_str(ModName),
        case is_list(S) of
            true -> S;
            false -> "module"
        end
    end,
    Tfn = case (TopFn =:= nil orelse TopFn =:= []) of
        true -> "xa_main";
        false -> case (is_list(TopFn) andalso (al_len(TopFn) > 0)) of
            true -> TopFn;
            false -> Ts = xa_air_ident_str(TopFn),
            case is_list(Ts) of
                true -> Ts;
                false -> "xa_main"
            end
        end
    end,
    Sr = xa_air_l_scan_cmod(Cmod, Tfn, ExtSigs),
    case al_truthy(xa_air_err_p(Sr)) of
        true -> Sr;
        false ->
            FnSigs = al_nth(0, al_cdr(Sr)),
            Defs = al_nth(1, al_cdr(Sr)),
            St0 = xa_air_l_mk_st(FnSigs, #{}, nil, 0),
            St0a = xa_air_l_st_set_opts(St0, PureCloVerified, nil, nil, Tfn),
            Lr = xa_air_l_lower_defs_loop(Defs, St0a, nil),
            case al_truthy(xa_air_err_p(Lr)) of
                true -> Lr;
                false ->
                    Fns0 = al_car(al_cdr(Lr)),
                    Data = al_cdr(al_cdr(Lr)),
                    Fns = xa_air_l_fix_effects(Fns0),
                    xa_air_ok(xa_air_mk_mod(Mn, Data, Fns, ["target-independent"]))
            end
    end.

%% Public API: lower module forms to AIR-H with a custom entry function name and pure-closure verification flag.
xa_air_lower_mod_forms_opts(ModName, Forms, TopFnName, PureCloVerified) ->
    xa_air_lower_mod_forms_ext(ModName, Forms, TopFnName, PureCloVerified, nil).

%% Public API: lower module forms to AIR-H with a custom entry function name.
xa_air_lower_mod_forms(ModName, Forms, TopFnName) ->
    xa_air_lower_mod_forms_opts(ModName, Forms, TopFnName, nil).

%% Public API: lower module forms to AIR-H using the default `xa_main` entry function name.
xa_air_lower_forms(ModName, Forms) ->
    xa_air_lower_mod_forms(ModName, Forms, "xa_main").

%% Public API: parse an ALIEN source string and lower it into an AIR-H module.
xa_air_lower_str(ModName, Src) ->
    case (not is_list(Src)) of
        true -> xa_air_err("air-lower: expected string source");
        false ->
            Forms = xa_std_parse_lisp(Src),
            xa_air_lower_forms(ModName, Forms)
    end.

%% Public API: parse, lower to AIR-H, verify, and pretty-print the module as AIR text.
xa_air_lower_to_text(ModName, Src) ->
    Lr = xa_air_lower_str(ModName, Src),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> Lr;
        false ->
            Mod = al_cdr(Lr),
            Vr = xa_air_verify_mod(Mod),
            case al_null(al_car(Vr)) of
                true -> xa_air_err(xa_air_l_join_errs(al_nth(1, Vr), ""));
                false -> xa_air_ok(xa_air_print_mod(Mod))
            end
    end.

%% State vector: 4-slot hot (vec vid insts-rev blks cold) + 11-slot cold
%% Hot slots:
%%  0: next-vid       1: cur-binsts-rev  2: fblks-rev       3: cold (11 slots)
%% Cold slots:
%%  0: next-bid       1: used-vals       2: used-blks       3: subst
%%  4: blk-hdr (nil or (vec bname bparams battrs))
%%  5: cur-src        6: kind-map        7: data-kind-map   8: f64-unbox-map
%%  9: elide-box-set 10: trap-type (nil or (cons bid src))
xa_air_h2l_mk_st(UsedVals, UsedBlks, Subst) ->
    al_vec([0, nil, nil, al_vec([0, UsedVals, UsedBlks, Subst, nil, nil, #{}, #{}, #{}, #{}, nil])]).

%% Read the next SSA value counter for fresh `l_*` AIR-L virtual registers.
xa_air_h2l_st_vid(St) ->
    al_at(St, 0).

%% Read the reversed instruction list accumulated in the currently open AIR-L block.
xa_air_h2l_st_insts(St) ->
    al_at(St, 1).

%% Read the reversed list of finalized raw AIR-L basic blocks for the current function.
xa_air_h2l_st_fblks(St) ->
    al_at(St, 2).

%% Read the next basic-block counter for fresh `lb_*` AIR-L block labels.
xa_air_h2l_st_bid(St) ->
    al_at(al_at(St, 3), 0).

%% Read the set of pre-existing SSA value names in the function that fresh `l_*` names must skip.
xa_air_h2l_st_uvals(St) ->
    al_at(al_at(St, 3), 1).

%% Read the set of pre-existing basic-block labels in the function that fresh `lb_*` names must skip.
xa_air_h2l_st_ublks(St) ->
    al_at(al_at(St, 3), 2).

%% Read the variable substitution map collapsing eliminated `h.refine`/`h.check` results to their source
%% SSA values.
xa_air_h2l_st_subst(St) ->
    al_at(al_at(St, 3), 3).

%% Read the label of the currently open AIR-L basic block, or nil when closed.
xa_air_h2l_st_bname(St) ->
    H = al_at(al_at(St, 3), 4),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 0)
    end.

%% Read the SSA block-parameter list of the currently open AIR-L basic block.
xa_air_h2l_st_bparams(St) ->
    H = al_at(al_at(St, 3), 4),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 1)
    end.

%% Read the attribute list of the currently open AIR-L basic block.
xa_air_h2l_st_battrs(St) ->
    H = al_at(al_at(St, 3), 4),
    case (H =:= nil orelse H =:= []) of
        true -> nil;
        false -> al_at(H, 2)
    end.

%% Read the source-location metadata attached to the AIR-H instruction currently being lowered.
xa_air_h2l_st_src(St) ->
    al_at(al_at(St, 3), 5).

%% Read the SSA value-to-kind map used to elide redundant tag checks during H->L lowering.
xa_air_h2l_st_kmap(St) ->
    al_at(al_at(St, 3), 6).

%% Read the module data-label-to-kind map used to infer constant kinds from `imm-data` operands.
xa_air_h2l_st_dkmap(St) ->
    al_at(al_at(St, 3), 7).

%% Read the per-block map from boxed `val` f64 destinations to their live unboxed `f64` SSA counterparts.
xa_air_h2l_st_f64map(St) ->
    al_at(al_at(St, 3), 8).

%% Read the set of f64-producing SSA destinations whose heap box allocation can be elided safely.
xa_air_h2l_st_elidebox(St) ->
    al_at(al_at(St, 3), 9).

%% Read the shared per-function trap-block alist `(kind bid . src)`, or `'no-share` inside arena/catch regions.
xa_air_h2l_st_traptype(St) ->
    al_at(al_at(St, 3), 10).

%% Rebuild the hot 4-slot H->L state vector with a replacement cold state vector.
xa_air_h2l_st_with_cold(St, Ncold) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), Ncold]).

%% Advance the hot `l_*` SSA value counter in the H->L state.
xa_air_h2l_st_set_vid(St, Vid) ->
    al_vec([Vid, al_at(St, 1), al_at(St, 2), al_at(St, 3)]).

%% Atomically advance the `l_*` SSA value counter and prepend an emitted AIR-L instruction.
xa_air_h2l_st_set_vid_inst(St, Vid, Ins) ->
    al_vec([Vid, [Ins | al_at(St, 1)], al_at(St, 2), al_at(St, 3)]).

%% Prepend a lowered AIR-L instruction onto the currently open block's reversed instruction list.
xa_air_h2l_st_push_inst(St, Ins) ->
    al_vec([al_at(St, 0), [Ins | al_at(St, 1)], al_at(St, 2), al_at(St, 3)]).

%% Update the next `lb_*` basic-block ID counter in the cold H->L state.
xa_air_h2l_st_set_bid(St, Bid) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([Bid, al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10)])).

%% Replace the currently open AIR-L block header and instruction list.
xa_air_h2l_st_set_blk(St, Bname, Bparams, Binsts, Battrs) ->
    C = al_at(St, 3),
    Hdr = case ((Bname =:= nil orelse Bname =:= []) andalso (Bparams =:= nil orelse Bparams =:= []) andalso (Battrs =:= nil orelse Battrs =:= [])) of
        true -> nil;
        false -> al_vec([Bname, Bparams, Battrs])
    end,
    Nc = al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), Hdr, al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10)]),
    al_vec([al_at(St, 0), Binsts, al_at(St, 2), Nc]).

%% Append a closed raw AIR-L block to the finished list and clear the open block header and instructions.
xa_air_h2l_st_add_fblk(St, Fblk) ->
    C = al_at(St, 3),
    Nc = al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), nil, al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10)]),
    al_vec([al_at(St, 0), nil, [Fblk | al_at(St, 2)], Nc]).

%% Set the current source-location tag propagated to all AIR-L instructions emitted for the active H instruction.
xa_air_h2l_st_set_src(St, Src) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), Src, al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), al_at(C, 10)])).

%% Install the precomputed SSA `kind-map` and module `data-kind-map` into the H->L state.
xa_air_h2l_st_set_kinds(St, KindMap, DataMap) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), KindMap, DataMap, al_at(C, 8), al_at(C, 9), al_at(C, 10)])).

%% Replace the intra-block boxed-to-unboxed `f64` tracking map (reset at block boundaries).
xa_air_h2l_st_set_f64map(St, F64map) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), F64map, al_at(C, 9), al_at(C, 10)])).

%% Install the precomputed set of f64 destinations whose heap boxing can be elided.
xa_air_h2l_st_set_elidebox(St, Elidebox) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), Elidebox, al_at(C, 10)])).

%% Update the shared trap-block registry (or set `'no-share` for functions containing regions).
xa_air_h2l_st_set_traptype(St, Tt) ->
    C = al_at(St, 3),
    xa_air_h2l_st_with_cold(St, al_vec([al_at(C, 0), al_at(C, 1), al_at(C, 2), al_at(C, 3), al_at(C, 4), al_at(C, 5), al_at(C, 6), al_at(C, 7), al_at(C, 8), al_at(C, 9), Tt])).

%% Allocate a fresh `l_*` SSA variable name avoiding all pre-existing value names in the function.
xa_air_h2l_fresh_val(St) ->
    R = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(St), xa_air_h2l_st_uvals(St)),
    [al_car(R) | xa_air_h2l_st_set_vid(St, al_cdr(R))].

%% Allocate a fresh `lb_*` basic-block label avoiding all pre-existing block labels in the function.
xa_air_h2l_fresh_blk(St) ->
    R = xa_air_l_fresh_val_loop("lb_", xa_air_h2l_st_bid(St), xa_air_h2l_st_ublks(St)),
    [al_car(R) | xa_air_h2l_st_set_bid(St, al_cdr(R))].

%% Look up an existing shared trap block entry by trap kind in the function's trap alist.
xa_air_h2l_trap_find(Kind, Lst) ->
    case (Lst =:= nil orelse Lst =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Lst)) =:= Kind) of
            true -> al_car(Lst);
            false -> xa_air_h2l_trap_find(Kind, al_cdr(Lst))
        end
    end.

%% Shared per-function trap blocks, one per trap kind (an alist of (kind bid . src)); 'no-share inside regions.
xa_air_h2l_ensure_type_trap_blk(Kind, Src, St) ->
    Cur = xa_air_h2l_st_traptype(St),
    Ent = case (is_list(Cur) andalso Cur =/= []) of
        true -> xa_air_h2l_trap_find(Kind, Cur);
        false -> nil
    end,
    case (is_list(Ent) andalso Ent =/= []) of
        true -> [al_car(al_cdr(Ent)) | St];
        false -> case (Cur =:= 'no-share') of
            true -> xa_air_h2l_fresh_blk(St);
            false -> Brt = xa_air_h2l_fresh_blk(St),
            Tblk = al_car(Brt),
            [Tblk | xa_air_h2l_st_set_traptype(al_cdr(Brt), [[Kind | [Tblk | Src]] | Cur])]
        end
    end.

%% Emit a local cold trap block immediately when trap-block sharing is disabled (`'no-share`); no-op when shared.
xa_air_h2l_finish_local_trap_blk(Kind, Tblk, Src, St) ->
    case (xa_air_h2l_st_traptype(St) =:= 'no-share') of
        true -> xa_air_h2l_emit_trap_blk(Tblk, Kind, Src, St);
        false -> St
    end.

%% Trap block carrying the offending value (kind "i64": typed-i64 guard failure needs the value's type for the message).
%% Always emitted locally (the value is only in scope here), right after the branch that targets it.
xa_air_h2l_emit_trap_blk_val(Bname, TrapKind, Vop, Src, St) ->
    _Th1 = St,
    _Th2 = xa_air_h2l_open_blk(Bname, nil, ["cold"], _Th1),
    xa_air_h2l_close_blk(xa_air_mk_term("trap", [['imm-sym', TrapKind], Vop], Src, nil), _Th2).

%% Open an AIR-L basic block with empty instructions, explicit parameters, and attributes.
xa_air_h2l_open_blk(Bname, Bparams, Battrs, St) ->
    xa_air_h2l_st_set_blk(St, Bname, Bparams, nil, Battrs).

%% Append a pre-constructed AIR-L instruction to the currently open block.
xa_air_h2l_emit_inst(Ins, St) ->
    xa_air_h2l_st_push_inst(St, Ins).

%% Finalize the currently open AIR-L basic block with a terminator, reversing instructions into order.
xa_air_h2l_close_blk(Term, St) ->
    Fblk = [xa_air_h2l_st_bname(St), xa_air_h2l_st_bparams(St), lists:reverse(xa_air_h2l_st_insts(St)), Term, xa_air_h2l_st_battrs(St)],
    xa_air_h2l_st_add_fblk(St, Fblk).

%% Emit an AIR-L instruction carrying the current source location and empty fact list.
xa_air_h2l_emit(Dsts, Op, Args, Attrs, St) ->
    xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, Op, Args, nil, xa_air_h2l_st_src(St), Attrs), St).

%% Emit an AIR-L instruction preserving explicit type/aliasing facts and attributes.
xa_air_h2l_emit_facts(Dsts, Op, Args, Facts, Attrs, St) ->
    xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, Op, Args, Facts, xa_air_h2l_st_src(St), Attrs), St).

%% Emit a single-destination AIR-L instruction writing into an already-named SSA variable.
xa_air_h2l_emit_dst(Dname, Ty, Op, Args, Attrs, St) ->
    xa_air_h2l_emit([[Dname, Ty]], Op, Args, Attrs, St).

%% Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with no attributes.
xa_air_h2l_emit_fresh(Ty, Op, Args, St) ->
    Vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(St), xa_air_h2l_st_uvals(St)),
    Vn = al_car(Vr),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, xa_air_h2l_st_src(St), nil),
    [Vn | xa_air_h2l_st_set_vid_inst(St, al_cdr(Vr), Ins)].

%% Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with explicit attributes.
xa_air_h2l_emit_fresh_attrs(Ty, Op, Args, Attrs, St) ->
    Vr = xa_air_l_fresh_val_loop("l_", xa_air_h2l_st_vid(St), xa_air_h2l_st_uvals(St)),
    Vn = al_car(Vr),
    Ins = xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, xa_air_h2l_st_src(St), Attrs),
    [Vn | xa_air_h2l_st_set_vid_inst(St, al_cdr(Vr), Ins)].

%% Construct an unconditional AIR-L `jump` terminator forwarding SSA variable arguments.
xa_air_h2l_jump_term(Target, ArgVars, Src) ->
    xa_air_mk_term("jump", [['blk-ref', Target, xa_air_l_map_vars(ArgVars, nil)]], Src, nil).

%% Construct a conditional AIR-L `br` terminator forwarding branch arguments to both target blocks.
xa_air_h2l_br_term(CondV, TBlk, TArgs, FBlk, FArgs, Src) ->
    xa_air_mk_term("br", [[var, CondV], ['blk-ref', TBlk, xa_air_l_map_vars(TArgs, nil)], ['blk-ref', FBlk, xa_air_l_map_vars(FArgs, nil)]], Src, nil).

%% Emit a standalone cold basic block terminating immediately with `(trap <kind>)`.
xa_air_h2l_emit_trap_blk(Bname, TrapKind, Src, St) ->
    _Th1 = St,
    _Th2 = xa_air_h2l_open_blk(Bname, nil, ["cold"], _Th1),
    xa_air_h2l_close_blk(xa_air_mk_term("trap", [['imm-sym', TrapKind]], Src, nil), _Th2).

%% Fact / kind helpers for H->L
%% Map each module data label to its runtime kind string (`string`, `f64`, `vec`, `pair`, `bigint`); a string
%% payload of at most 32 bytes is also kept under "$s:<label>" for `xa-air-h2l-short-str-const`.
xa_air_h2l_build_data_kinds(Data, Acc) ->
    case (Data =:= nil orelse Data =:= []) of
        true -> Acc;
        false ->
            D = al_car(Data),
            xa_air_h2l_build_data_kinds(al_cdr(Data), case ((is_list(D) andalso D =/= []) andalso al_pairp(al_cdr(D)) andalso is_list(al_nth(0, D))) of
    true ->
        Acc1 = xa_sb_put(al_nth(0, D), al_str(al_nth(1, D)), Acc),
        case ((al_str(al_nth(1, D)) =:= "string") andalso al_pairp(al_cdr(al_cdr(D))) andalso is_list(al_nth(2, D)) andalso (al_len(al_nth(2, D)) =< 32)) of
            true -> xa_sb_put(("$s:" ++ al_nth(0, D)), al_nth(2, D), Acc1);
            false -> Acc1
        end;
    false -> Acc
end)
    end.

%% Extract the first recognized runtime kind name from an AIR fact list (`"pair"`, `("kind" "pair")`, or the
%% fixnum fact `"fix"`, which maps to kind "fix").
xa_air_h2l_extract_fact_kind(Facts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false ->
            F = al_car(Facts),
            case is_list(F) of
                true -> case ((F =:= "fix") orelse (not al_null(xa_air_kind_info(F)))) of
                    true -> F;
                    false -> xa_air_h2l_extract_fact_kind(al_cdr(Facts))
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso (al_str(al_car(F)) =:= "kind") andalso al_pairp(al_cdr(F))) of
                    true -> al_str(al_nth(1, F));
                    false -> xa_air_h2l_extract_fact_kind(al_cdr(Facts))
                end
            end
    end.

%% Check whether a variable operand is recorded as having `target-kind` in the function's kind map.
xa_air_h2l_op_is_kind_p(OrigOp, KindMap, TargetKind) ->
    ((xa_air_v_op_tag(OrigOp) =:= var) andalso (xa_sb_get_val(xa_air_v_op_arg1(OrigOp), KindMap) =:= TargetKind)).

%% Infer the static runtime kind produced by an AIR-H instruction from its facts, opcode, constant
%% payload, or runtime callee.
xa_air_h2l_inst_kind(Op, Args, Facts, KindMap, DataMap) ->
    Fk = xa_air_h2l_extract_fact_kind(Facts),
    case (not (Fk =:= nil orelse Fk =:= [])) of
        true -> Fk;
        false -> case (Op =:= "h.refine") of
            true -> F1 = case al_pairp(al_cdr(Args)) of
                true -> xa_air_v_op_arg1(al_nth(1, Args));
                false -> nil
            end,
            Rk = case (F1 =:= nil orelse F1 =:= []) of
                true -> nil;
                false -> xa_air_h2l_extract_fact_kind([F1])
            end,
            case (not (Rk =:= nil orelse Rk =:= [])) of
                true -> Rk;
                false -> case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                    true -> xa_sb_get_val(xa_air_v_op_arg1(al_car(Args)), KindMap);
                    false -> nil
                end
            end;
            false -> case (Op =:= "h.check") of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> al_str(xa_air_v_op_arg1(al_nth(0, Args)));
                    false -> nil
                end;
                false -> case (Op =:= "h.const") of
                    true -> case (Args =:= nil orelse Args =:= []) of
                        true -> nil;
                        false ->
                            Tg = xa_air_v_op_tag(al_nth(0, Args)),
                            case (Tg =:= 'imm-i') of
                                true -> "fix";
                                false -> case (Tg =:= 'imm-nil') of
                                    true -> "nil";
                                    false -> case (Tg =:= 'imm-sym') of
                                        true -> "symbol";
                                        false -> case (Tg =:= 'imm-str') of
                                            true -> "string";
                                            false -> case (Tg =:= 'imm-data') of
                                                true -> xa_sb_get_val(al_str(xa_air_v_op_arg1(al_nth(0, Args))), DataMap);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                    end;
                    false -> case (Op =:= "h.cons") of
                        true -> "pair";
                        false -> case (Op =:= "h.vec.new") of
                            true -> "vec";
                            false -> case (Op =:= "h.f64.box") of
                                true -> "f64";
                                false -> case ((Op =:= "h.map.put") orelse (Op =:= "h.map.put.reuse")) of
                                    true -> "map";
                                    false -> case ((not al_null(xa_air_h2l_fx_bin_l_op(Op))) orelse (not al_null(xa_air_h2l_fx_cmp_l_op(Op))) orelse (Op =:= "h.fx.mul") orelse (Op =:= "h.fx.shl") orelse (Op =:= "h.fx.shr") orelse (Op =:= "h.fx.div") orelse (Op =:= "h.fx.mod") orelse (Op =:= "l.fix.word") orelse (Op =:= "h.vec.len") orelse (Op =:= "h.str.len") orelse (Op =:= "h.str.byte")) of
                                        true -> case (not al_null(xa_air_h2l_fx_cmp_l_op(Op))) of
                                            true -> nil;
                                            false -> "fix"
                                        end;
                                        false -> case (Op =:= "call.rt") of
                                            true -> Rtn = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym')) of
                                                true -> al_str(xa_air_v_op_arg1(al_nth(0, Args)));
                                                false -> nil
                                            end,
                                            case ((Rtn =:= "rt_b_f64_add") orelse (Rtn =:= "rt_b_f64_sub") orelse (Rtn =:= "rt_b_f64_mul") orelse (Rtn =:= "rt_b_f64_div") orelse (Rtn =:= "rt_b_f64_sqrt") orelse (Rtn =:= "rt_b_f64")) of
                                                true -> "f64";
                                                false -> case ((Rtn =:= "rt_b_make_map") orelse (Rtn =:= "rt_b_map_put") orelse (Rtn =:= "rt_fbip_map_put") orelse (Rtn =:= "rt_b_map_from_pairs") orelse (Rtn =:= "rt_b_map_merge") orelse (Rtn =:= "rt_b_map_del")) of
                                                    true -> "map";
                                                    false -> case ((Rtn =:= "rt_b_sym") orelse (Rtn =:= "rt_b_string_to_symbol") orelse (Rtn =:= "rt_str_range_to_sym")) of
                                                        true -> "symbol";
                                                        false -> case ((Rtn =:= "rt_b_f64_to_str") orelse (Rtn =:= "rt_b_str") orelse (Rtn =:= "rt_str_append2") orelse (Rtn =:= "rt_b_string_append") orelse (Rtn =:= "rt_b_number_to_string") orelse (Rtn =:= "rt_b_symbol_to_string") orelse (Rtn =:= "rt_b_mmap_file") orelse (Rtn =:= "rt_b_read_file") orelse (Rtn =:= "rt_b_bytes_concat")) of
                                                            true -> "string";
                                                            false -> case ((Rtn =:= "rt_b_vec") orelse (Rtn =:= "rt_b_vec_set") orelse (Rtn =:= "rt_fbip_vec_set")) of
                                                                true -> "vec";
                                                                false -> case ((Rtn =:= "rt_b_len") orelse (Rtn =:= "rt_b_length") orelse (Rtn =:= "rt_b_vec_len") orelse (Rtn =:= "rt_b_string_length") orelse (Rtn =:= "rt_b_bytes_skip_ws") orelse (Rtn =:= "rt_b_bytes_scan_atom") orelse (Rtn =:= "rt_b_bytes_find_byte") orelse (Rtn =:= "rt_b_bytes_u32_at")) of
                                                                    true -> "fix";
                                                                    false -> nil
                                                                end
                                                            end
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

%% Seed used-vals, used-blks, h.refine/h.check subst map, and kind-map.
%% Record block/function parameter names in `used-vals` and seed `kind-map` from any parameter type facts.
xa_air_h2l_seed_params(Ps, Uvals, KindMap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Uvals | KindMap];
        false ->
            P = al_car(Ps),
            Pnm = al_nth(0, P),
            Pk = xa_air_h2l_extract_fact_kind(al_nth(2, P)),
            Nkm = case (Pk =:= nil orelse Pk =:= []) of
                true -> KindMap;
                false -> al_put(KindMap, Pnm, Pk)
            end,
            xa_air_h2l_seed_params(al_cdr(Ps), al_put(Uvals, Pnm, true), Nkm)
    end.

%% Mark all destination SSA names of an instruction as occupied in `used-vals`.
xa_air_h2l_seed_dsts(Dsts, Uvals) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Uvals;
        false -> xa_air_h2l_seed_dsts(al_cdr(Dsts), al_put(Uvals, al_nth(0, al_car(Dsts)), true))
    end.

%% Pre-scan a block's instructions to populate `used-vals`, `h.refine`/`h.check` substitution aliases,
%% and inferred value kinds.
xa_air_h2l_seed_insts(Insts, I, N, Uvals, Subst, KindMap, DataMap) ->
    case (I >= N) of
        true -> [Uvals, Subst, KindMap];
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            case (Dsts =:= nil orelse Dsts =:= []) of
                true -> xa_air_h2l_seed_insts(Insts, al_wrap((I + 1)), N, Uvals, Subst, KindMap, DataMap);
                false -> case al_null(al_cdr(Dsts)) of
                    true -> Dnm = al_car(al_car(Dsts)),
                    Op0 = xa_air_inst_op(Ins),
                    Op = case is_list(Op0) of
                        true -> Op0;
                        false -> al_str(Op0)
                    end,
                    Args = xa_air_inst_args(Ins),
                    Facts = xa_air_inst_facts(Ins),
                    Nu = al_put(Uvals, Dnm, true),
                    Ns = case ((Op =:= "h.refine") andalso (is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                        true -> al_put(Subst, Dnm, xa_air_v_op_arg1(al_car(Args)));
                        false -> case ((Op =:= "h.check") andalso al_pairp(al_cdr(Args)) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                            true -> al_put(Subst, Dnm, xa_air_v_op_arg1(al_nth(1, Args)));
                            false -> Subst
                        end
                    end,
                    Ik = xa_air_h2l_inst_kind(Op, Args, Facts, KindMap, DataMap),
                    Nkm = case (Ik =:= nil orelse Ik =:= []) of
                        true -> KindMap;
                        false -> al_put(KindMap, Dnm, Ik)
                    end,
                    xa_air_h2l_seed_insts(Insts, al_wrap((I + 1)), N, Nu, Ns, Nkm, DataMap);
                    false -> xa_air_h2l_seed_insts(Insts, al_wrap((I + 1)), N, xa_air_h2l_seed_dsts(Dsts, Uvals), Subst, KindMap, DataMap)
                end
            end
    end.

%% Pre-scan all blocks of a function to build `used-vals`, `used-blks`, `subst`, and initial `kind-map`
%% before H->L lowering.
xa_air_h2l_seed_blks(Blocks, B, Nb, Uvals, Ublks, Subst, KindMap, DataMap) ->
    case (B >= Nb) of
        true -> [Uvals, Ublks, Subst, KindMap];
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Bps = xa_air_blk_params(Blk),
            Pr = case (Bps =:= nil orelse Bps =:= []) of
                true -> [Uvals | KindMap];
                false -> xa_air_h2l_seed_params(Bps, Uvals, KindMap)
            end,
            U1 = al_car(Pr),
            Km1 = al_cdr(Pr),
            Ub1 = al_put(Ublks, Bname, true),
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_h2l_seed_insts(Insts, 0, al_len(Insts), U1, Subst, Km1, DataMap),
            xa_air_h2l_seed_blks(Blocks, al_wrap((B + 1)), Nb, al_nth(0, Ir), Ub1, al_nth(1, Ir), al_nth(2, Ir), DataMap)
    end.

%% Count incoming CFG predecessors per block from terminator `blk-ref`/`sw-arm` operands and record the
%% first predecessor's edge arguments.
xa_air_h2l_rec_term_preds(Ops, PredB, Pcnts, Pinfo) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> [Pcnts | Pinfo];
        false ->
            Opnd = al_car(Ops),
            case (xa_air_v_op_tag(Opnd) =:= 'blk-ref') of
                true -> Tname = al_nth(1, Opnd),
                Targs = al_nth(2, Opnd),
                Ch = maps:get(Tname, Pcnts, nil),
                Nc = case (Ch =:= nil orelse Ch =:= []) of
                    true -> 1;
                    false -> al_wrap((Ch + 1))
                end,
                xa_air_h2l_rec_term_preds(al_cdr(Ops), PredB, al_put(Pcnts, Tname, Nc), case (Nc =:= 1) of
    true -> al_put(Pinfo, Tname, [PredB | Targs]);
    false -> Pinfo
end);
                false -> case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'sw-arm')) of
                    true -> Bref = al_nth(2, Opnd),
                    xa_air_h2l_rec_term_preds([Bref | al_cdr(Ops)], PredB, Pcnts, Pinfo);
                    false -> xa_air_h2l_rec_term_preds(al_cdr(Ops), PredB, Pcnts, Pinfo)
                end
            end
    end.

%% Scan all block terminators in a function to collect per-block predecessor counts and
%% single-predecessor edge arguments.
xa_air_h2l_scan_preds(Blocks, B, Nb, Pcnts, Pinfo) ->
    case (B >= Nb) of
        true -> [Pcnts | Pinfo];
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Pr = case (Term =:= nil orelse Term =:= []) of
                true -> [Pcnts | Pinfo];
                false -> xa_air_h2l_rec_term_preds(xa_air_term_args(Term), B, Pcnts, Pinfo)
            end,
            xa_air_h2l_scan_preds(Blocks, al_wrap((B + 1)), Nb, al_car(Pr), al_cdr(Pr))
    end.

%% Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
%% arguments to target block parameters.
xa_air_h2l_prop_param_kinds(Params, Args, KindMap) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> KindMap;
        false ->
            Pnm = al_nth(0, al_car(Params)),
            A = al_car(Args),
            Ak = case (xa_air_v_op_tag(A) =:= 'imm-i') of
                true -> "fix";
                false -> case (xa_air_v_op_tag(A) =:= var) of
                    true -> xa_sb_get_val(xa_air_v_op_arg1(A), KindMap);
                    false -> nil
                end
            end,
            Nkm = case ((not (Ak =:= nil orelse Ak =:= [])) andalso al_null(xa_sb_has_p(Pnm, KindMap))) of
                true -> xa_sb_put(Pnm, Ak, KindMap);
                false -> KindMap
            end,
            xa_air_h2l_prop_param_kinds(al_cdr(Params), al_cdr(Args), Nkm)
    end.

%% Propagate value kinds across non-handler single-predecessor forward edges (such as `entry -> body_0`
%% after parameter guards); blocks also named by an instruction operand (`irefs`: h.case arms, catch handlers)
%% have predecessors the terminator count misses and are skipped.
xa_air_h2l_prop_single_pred(Blocks, B, Nb, Pcnts, Pinfo, Irefs, KindMap) ->
    case (B >= Nb) of
        true -> KindMap;
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Ps = xa_air_blk_params(Blk),
            Ch = xa_sb_get_val(Bname, Pcnts),
            IsHnd = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"),
            Nkm = case ((not al_truthy(IsHnd)) andalso (is_list(Ps) andalso Ps =/= []) andalso (not (Ch =:= nil orelse Ch =:= [])) andalso (Ch =:= 1) andalso al_null(xa_sb_get_val(Bname, Irefs))) of
                true ->
                    Ih = xa_sb_get_val(Bname, Pinfo),
                    PredB = al_car(Ih),
                    Eargs = al_cdr(Ih),
                    case ((PredB < B) andalso (xa_list_len(Ps) =:= xa_list_len(Eargs))) of
                        true -> xa_air_h2l_prop_param_kinds(Ps, Eargs, KindMap);
                        false -> KindMap
                    end;
                false -> KindMap
            end,
            xa_air_h2l_prop_single_pred(Blocks, al_wrap((B + 1)), Nb, Pcnts, Pinfo, Irefs, Nkm)
    end.

%% Record every terminator edge into each block: target name -> list of edge argument lists (jump/br/switch arms).
xa_air_h2l_rec_edge_args(Ops, Emap) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Emap;
        false ->
            Opnd = al_car(Ops),
            case (xa_air_v_op_tag(Opnd) =:= 'blk-ref') of
                true -> Tname = al_nth(1, Opnd),
                xa_air_h2l_rec_edge_args(al_cdr(Ops), xa_sb_put(Tname, [al_nth(2, Opnd) | xa_sb_get_val(Tname, Emap)], Emap));
                false -> case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'sw-arm')) of
                    true -> xa_air_h2l_rec_edge_args([al_nth(2, Opnd) | al_cdr(Ops)], Emap);
                    false -> xa_air_h2l_rec_edge_args(al_cdr(Ops), Emap)
                end
            end
    end.

%% Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
%% handlers, h.case arms) to `acc`.
xa_air_h2l_mark_inst_blkrefs(Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            O = al_car(Ops),
            case (xa_air_v_op_tag(O) =:= 'blk-ref') of
                true -> xa_air_h2l_mark_inst_blkrefs(al_cdr(Ops), xa_sb_put(al_nth(1, O), true, Acc));
                false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'sw-arm')) of
                    true -> xa_air_h2l_mark_inst_blkrefs([al_nth(2, O) | al_cdr(Ops)], Acc);
                    false -> xa_air_h2l_mark_inst_blkrefs(al_cdr(Ops), Acc)
                end
            end
    end.

%% Fold xa-air-h2l-mark-inst-blkrefs over a block's instruction vector.
xa_air_h2l_scan_inst_blkrefs(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_air_h2l_scan_inst_blkrefs(Insts, al_wrap((I + 1)), N, xa_air_h2l_mark_inst_blkrefs(xa_air_inst_args(al_at(Insts, I)), Acc))
    end.

%% One scan of all blocks: (terminator edge map . set of blocks referenced by instruction operands).
xa_air_h2l_scan_edges(Blocks, B, Nb, Emap, Irefs) ->
    case (B >= Nb) of
        true -> [Emap | Irefs];
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Insts = xa_air_blk_insts(Blk),
            Nemap = case (Term =:= nil orelse Term =:= []) of
                true -> Emap;
                false -> xa_air_h2l_rec_edge_args(xa_air_term_args(Term), Emap)
            end,
            Nirefs = xa_air_h2l_scan_inst_blkrefs(Insts, 0, al_len(Insts), Irefs),
            xa_air_h2l_scan_edges(Blocks, al_wrap((B + 1)), Nb, Nemap, Nirefs)
    end.

%% True iff every recorded edge passes exactly np arguments.
xa_air_h2l_mp_edges_arity_p(Edges, Np) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> true;
        false -> case (xa_list_len(al_car(Edges)) =:= Np) of
            true -> xa_air_h2l_mp_edges_arity_p(al_cdr(Edges), Np);
            false -> nil
        end
    end.

%% Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
%% that no instruction operand names and whose recorded edges all pass one argument per param.
xa_air_h2l_mp_cands(Blocks, B, Nb, Emap, Irefs, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Ps = xa_air_blk_params(Blk),
            Edges = xa_sb_get_val(Bname, Emap),
            Ok = case (is_list(Ps) andalso Ps =/= []) of true -> case (is_list(Edges) andalso Edges =/= []) of true -> case (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) of true -> case al_null(xa_sb_get_val(Bname, Irefs)) of true -> xa_air_h2l_mp_edges_arity_p(Edges, xa_list_len(Ps)); false -> nil end; false -> nil end; false -> nil end; false -> nil end,
            xa_air_h2l_mp_cands(Blocks, al_wrap((B + 1)), Nb, Emap, Irefs, case al_truthy(Ok) of
    true -> [[Bname, Ps, Edges] | Acc];
    false -> Acc
end)
    end.

%% Add the val-typed params of one candidate block that have no kind yet to the candidate set.
xa_air_h2l_mp_cset_params(Ps, KindMap, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Pnm = al_nth(0, al_car(Ps)),
            xa_air_h2l_mp_cset_params(al_cdr(Ps), KindMap, case (al_truthy(xa_sb_has_p(Pnm, KindMap)) orelse (not (al_str(al_nth(1, al_car(Ps))) =:= "val"))) of
    true -> Acc;
    false -> xa_sb_put(Pnm, true, Acc)
end)
    end.

%% Set of all not-yet-kinded params of the candidate blocks.
xa_air_h2l_mp_cset(Cands, KindMap, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Acc;
        false -> xa_air_h2l_mp_cset(al_cdr(Cands), KindMap, xa_air_h2l_mp_cset_params(al_nth(1, al_car(Cands)), KindMap, Acc))
    end.

%% Kind of one edge argument under the current assumption: "fix", 'top (undecided candidate param) or 'none.
%% Only the fixnum kind is propagated (fixnum literals count); every other kind is treated as unknown.
xa_air_h2l_mp_arg_kind(A, KindMap, Cset, Pk) ->
    Tg = xa_air_v_op_tag(A),
    case (Tg =:= 'imm-i') of
        true -> case al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(A))) of
            true -> "fix";
            false -> none
        end;
        false -> case (Tg =:= var) of
            true -> Vn = xa_air_v_op_arg1(A),
            K = xa_sb_get_val(Vn, KindMap),
            case (not (K =:= nil orelse K =:= [])) of
                true -> case (K =:= "fix") of
                    true -> "fix";
                    false -> none
                end;
                false -> case al_truthy(xa_sb_has_p(Vn, Pk)) of
                    true -> xa_sb_get_val(Vn, Pk);
                    false -> case al_truthy(xa_sb_has_p(Vn, Cset)) of
                        true -> top;
                        false -> none
                    end
                end
            end;
            false -> none
        end
    end.

%% Lattice meet: 'top is the identity, 'none absorbs, two different kinds meet to 'none.
xa_air_h2l_mp_meet(Acc, K) ->
    case (K =:= top) of
        true -> Acc;
        false -> case (Acc =:= top) of
            true -> K;
            false -> case ((Acc =:= none) orelse (K =:= none)) of
                true -> none;
                false -> case (Acc =:= K) of
                    true -> Acc;
                    false -> none
                end
            end
        end
    end.

%% Meet of argument j over every edge.
xa_air_h2l_mp_edges_meet(Edges, J, KindMap, Cset, Pk, Acc) ->
    case ((Edges =:= nil orelse Edges =:= []) orelse (Acc =:= none)) of
        true -> Acc;
        false -> xa_air_h2l_mp_edges_meet(al_cdr(Edges), J, KindMap, Cset, Pk, xa_air_h2l_mp_meet(Acc, xa_air_h2l_mp_arg_kind(al_nth(J, al_car(Edges)), KindMap, Cset, Pk)))
    end.

%% Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> none).
xa_air_h2l_mp_update_params(Ps, J, Edges, KindMap, Cset, Pk, Changed) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Pk | Changed];
        false ->
            Pnm = al_nth(0, al_car(Ps)),
            case (not al_truthy(xa_sb_has_p(Pnm, Cset))) of
                true -> xa_air_h2l_mp_update_params(al_cdr(Ps), al_wrap((J + 1)), Edges, KindMap, Cset, Pk, Changed);
                false ->
                    Cur = case al_truthy(xa_sb_has_p(Pnm, Pk)) of
                        true -> xa_sb_get_val(Pnm, Pk);
                        false -> top
                    end,
                    Nk = xa_air_h2l_mp_edges_meet(Edges, J, KindMap, Cset, Pk, top),
                    case ((Nk =:= top) orelse (Nk =:= Cur)) of
                        true -> xa_air_h2l_mp_update_params(al_cdr(Ps), al_wrap((J + 1)), Edges, KindMap, Cset, Pk, Changed);
                        false -> xa_air_h2l_mp_update_params(al_cdr(Ps), al_wrap((J + 1)), Edges, KindMap, Cset, xa_sb_put(Pnm, Nk, Pk), true)
                    end
            end
    end.

%% One pass over all candidate blocks; returns (pk . changed).
xa_air_h2l_mp_pass(Cands, KindMap, Cset, Pk, Changed) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [Pk | Changed];
        false ->
            C = al_car(Cands),
            R = xa_air_h2l_mp_update_params(al_nth(1, C), 0, al_nth(2, C), KindMap, Cset, Pk, Changed),
            xa_air_h2l_mp_pass(al_cdr(Cands), KindMap, Cset, al_car(R), al_cdr(R))
    end.

%% Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing.
xa_air_h2l_mp_fix(Cands, KindMap, Cset, Pk, Iters) ->
    R = xa_air_h2l_mp_pass(Cands, KindMap, Cset, Pk, nil),
    case al_null(al_cdr(R)) of
        true -> al_car(R);
        false -> case (Iters =< 0) of
            true -> #{};
            false -> xa_air_h2l_mp_fix(Cands, KindMap, Cset, al_car(R), al_wrap((Iters - 1)))
        end
    end.

%% Copy the params that settled on a concrete kind into the kind map.
xa_air_h2l_mp_merge(Ks, Pk, KindMap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> KindMap;
        false ->
            K = xa_sb_get_val(al_car(Ks), Pk),
            xa_air_h2l_mp_merge(al_cdr(Ks), Pk, case is_list(K) of
    true -> xa_sb_put(al_car(Ks), K, KindMap);
    false -> KindMap
end)
    end.

%% Edge-based fixnum kinds for params of multi-predecessor blocks (loop headers, joins): a param is fix iff every
%% incoming terminator edge passes a fix value, with params passed around a cycle optimistically assumed fix until
%% some edge disagrees (`sc` is the xa-air-h2l-scan-edges result). Lets h2l drop fixnum tag checks on loop-carried
%% typed accumulators and counters.
xa_air_h2l_prop_multi_pred(Blocks, Nb, Sc, KindMap) ->
    Cands = xa_air_h2l_mp_cands(Blocks, 1, Nb, al_car(Sc), al_cdr(Sc), nil),
    Cset = xa_air_h2l_mp_cset(Cands, KindMap, #{}),
    case (al_len(Cset) =:= 0) of
        true -> KindMap;
        false ->
            Pk = xa_air_h2l_mp_fix(Cands, KindMap, Cset, #{}, al_wrap((al_wrap((2 * al_len(Cset))) + 2))),
            xa_air_h2l_mp_merge(maps:keys(Pk), Pk, KindMap)
    end.

%% Chase the `h.refine`/`h.check` substitution map up to 64 hops to find the underlying SSA value name.
xa_air_h2l_resolve_var(Vn, Subst, Steps) ->
    case (Steps >= 64) of
        true -> Vn;
        false ->
            Nv = xa_sb_get_val(Vn, Subst),
            case (Nv =:= nil orelse Nv =:= []) of
                true -> Vn;
                false -> xa_air_h2l_resolve_var(Nv, Subst, al_wrap((Steps + 1)))
            end
    end.

%% Rewrite SSA variable arguments inside a `blk-ref` operand through the substitution map.
xa_air_h2l_subst_blkref(Opnd, Subst) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'blk-ref')) of
        true -> ['blk-ref', al_nth(1, Opnd), xa_air_h2l_subst_ops(al_nth(2, Opnd), Subst, nil)];
        false -> Opnd
    end.

%% Rewrite a single AIR operand (`var`, `blk-ref`, or `sw-arm`) through the `h.refine`/`h.check` substitution map.
xa_air_h2l_subst_op(Opnd, Subst) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> Opnd;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> [var, xa_air_h2l_resolve_var(al_nth(1, Opnd), Subst, 0)];
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_h2l_subst_blkref(Opnd, Subst);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> ['sw-arm', al_nth(1, Opnd), xa_air_h2l_subst_blkref(al_nth(2, Opnd), Subst)];
                        false -> Opnd
                    end
                end
            end
    end.

%% Apply `xa-air-h2l-subst-op` across a list of instruction or terminator operands.
xa_air_h2l_subst_ops(Ops, Subst, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_h2l_subst_ops(al_cdr(Ops), Subst, [xa_air_h2l_subst_op(al_car(Ops), Subst) | Acc])
    end.

%% Kind classification for h.is / h.check
%% Classify an AIR kind name into its low-level representation test: exact word (`nil`), 3-bit low tag,
%% heap header subtag list, `list`, or `number`.
xa_air_h2l_kind_spec(K) ->
    case (K =:= "nil") of
        true -> [word | 7];
        false -> case (K =:= "fix") of
            true -> [tag | 0];
            false -> case (K =:= "pair") of
                true -> [tag | 1];
                false -> case ((K =:= "string") orelse (K =:= "str")) of
                    true -> [tag | 2];
                    false -> case ((K =:= "symbol") orelse (K =:= "sym")) of
                        true -> [tag | 3];
                        false -> case ((K =:= "closure") orelse (K =:= "clo")) of
                            true -> [tag | 4];
                            false -> case (K =:= "bigint") of
                                true -> [tag | 6];
                                false -> case (K =:= "number") of
                                    true -> [number];
                                    false -> case (K =:= "list") of
                                        true -> [list];
                                        false -> case (K =:= "cell") of
                                            true -> [subtags | [40]];
                                            false -> case (K =:= "f64-vec") of
                                                true -> [subtags | [56]];
                                                false -> case (K =:= "pid") of
                                                    true -> [subtags | [72]];
                                                    false -> case (K =:= "f32-vec") of
                                                        true -> [subtags | [88]];
                                                        false -> case ((K =:= "vec") orelse (K =:= "struct")) of
                                                            true -> [subtags | [104, 120, 152]];
                                                            false -> case (K =:= "raw-f64-struct") of
                                                                true -> [subtags | [120]];
                                                                false -> case (K =:= "i64-vec") of
                                                                    true -> [subtags | [136]];
                                                                    false -> case (K =:= "raw-i64-struct") of
                                                                        true -> [subtags | [152]];
                                                                        false -> case (K =:= "map") of
                                                                            true -> [subtags | [168]];
                                                                            false -> case (K =:= "future") of
                                                                                true -> [subtags | [176]];
                                                                                false -> case (K =:= "i32-vec") of
                                                                                    true -> [subtags | [184]];
                                                                                    false -> case (K =:= "slice") of
                                                                                        true -> [subtags | [200]];
                                                                                        false -> case (K =:= "f64") of
                                                                                            true -> [subtags | [216]];
                                                                                            false -> case (K =:= "hnode") of
                                                                                                true -> [subtags | [232]];
                                                                                                false -> case (K =:= "u8-vec") of
                                                                                                    true -> [subtags | [248]];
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit a short-circuiting chain of `l.eq` branches checking an object's masked header subtag against one
%% or more valid subtag codes.
xa_air_h2l_emit_subtag_loop(Subv, Subtags, Jblk, Src, St) ->
    St1 = al_car(Subtags),
    Rem = al_cdr(Subtags),
    case (Rem =:= nil orelse Rem =:= []) of
        true ->
            Cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Subv], ['imm-i', St1]], St),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Cr)], Src), al_cdr(Cr)),
            St2;
        false ->
            Cr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Subv], ['imm-i', St1]], St),
            Brn = xa_air_h2l_fresh_blk(al_cdr(Cr_1)),
            Nblk = al_car(Brn),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Cr_1), Jblk, [al_car(Cr_1)], Nblk, nil, Src), al_cdr(Brn)),
            _Th2 = xa_air_h2l_open_blk(Nblk, nil, nil, _Th1),
            xa_air_h2l_emit_subtag_loop(Subv, Rem, Jblk, Src, _Th2)
    end.

%% Choose the destination `b1` SSA variable name for a multi-block `h.is` join block (reusing `dst-opt`
%% or allocating fresh).
xa_air_h2l_emit_is_join_res(DstOpt, St) ->
    case (DstOpt =:= nil orelse DstOpt =:= []) of
        true -> xa_air_h2l_fresh_val(St);
        false -> [DstOpt | St]
    end.

%% Lower an `h.is` / `h.check` runtime kind test into AIR-L low-tag, word, or tag-5 header subtag comparisons.
xa_air_h2l_emit_is(Kind, XOp, DstOpt, St) ->
    Spec = xa_air_h2l_kind_spec(Kind),
    Src = xa_air_h2l_st_src(St),
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
    Wv = al_car(Wr),
    St1 = al_cdr(Wr),
    case (Spec =:= nil orelse Spec =:= []) of
        true -> case (DstOpt =:= nil orelse DstOpt =:= []) of
            true -> xa_air_h2l_emit_fresh("b1", "l.eq", [['imm-i', 0], ['imm-i', 1]], St1);
            false -> [DstOpt | xa_air_h2l_emit_dst(DstOpt, "b1", "l.eq", [['imm-i', 0], ['imm-i', 1]], nil, St1)]
        end;
        false -> case (al_car(Spec) =:= word) of
            true -> case (DstOpt =:= nil orelse DstOpt =:= []) of
                true -> xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Wv], ['imm-i', al_cdr(Spec)]], St1);
                false -> [DstOpt | xa_air_h2l_emit_dst(DstOpt, "b1", "l.eq", [[var, Wv], ['imm-i', al_cdr(Spec)]], nil, St1)]
            end;
            false -> case (al_car(Spec) =:= tag) of
                true -> Tr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, Wv], ['imm-i', 7]], St1),
                Tv = al_car(Tr),
                St2 = al_cdr(Tr),
                case (DstOpt =:= nil orelse DstOpt =:= []) of
                    true -> xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tv], ['imm-i', al_cdr(Spec)]], St2);
                    false -> [DstOpt | xa_air_h2l_emit_dst(DstOpt, "b1", "l.eq", [[var, Tv], ['imm-i', al_cdr(Spec)]], nil, St2)]
                end;
                false -> case (al_car(Spec) =:= list) of
                    true -> Nr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Wv], ['imm-i', 7]], St1),
                    IsNil = al_car(Nr),
                    Brp = xa_air_h2l_fresh_blk(al_cdr(Nr)),
                    Pblk = al_car(Brp),
                    Brj = xa_air_h2l_fresh_blk(al_cdr(Brp)),
                    Jblk = al_car(Brj),
                    St2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(IsNil, Jblk, [IsNil], Pblk, nil, Src), al_cdr(Brj)),
                    St3 = xa_air_h2l_open_blk(Pblk, nil, nil, St2_1),
                    Tr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, Wv], ['imm-i', 7]], St3),
                    Pr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tr_1)], ['imm-i', 1]], al_cdr(Tr_1)),
                    St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Pr)], Src), al_cdr(Pr)),
                    Rr = xa_air_h2l_emit_is_join_res(DstOpt, St4),
                    Rv = al_car(Rr),
                    [Rv | xa_air_h2l_open_blk(Jblk, [[Rv, "b1", nil]], nil, al_cdr(Rr))];
                    false -> case (al_car(Spec) =:= subtags) of
                        true -> Tr_2 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, Wv], ['imm-i', 7]], St1),
                        T5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tr_2)], ['imm-i', 5]], al_cdr(Tr_2)),
                        IsT5 = al_car(T5r),
                        Brh = xa_air_h2l_fresh_blk(al_cdr(T5r)),
                        Hblk = al_car(Brh),
                        Brj_1 = xa_air_h2l_fresh_blk(al_cdr(Brh)),
                        Jblk_1 = al_car(Brj_1),
                        St2_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(IsT5, Hblk, nil, Jblk_1, [IsT5], Src), al_cdr(Brj_1)),
                        St3_1 = xa_air_h2l_open_blk(Hblk, nil, nil, St2_2),
                        Hr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', -5]], St3_1),
                        Sr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hr)], ['imm-i', 248]], al_cdr(Hr)),
                        St4_1 = xa_air_h2l_emit_subtag_loop(al_car(Sr), al_cdr(Spec), Jblk_1, Src, al_cdr(Sr)),
                        Rr_1 = xa_air_h2l_emit_is_join_res(DstOpt, St4_1),
                        Rv_1 = al_car(Rr_1),
                        [Rv_1 | xa_air_h2l_open_blk(Jblk_1, [[Rv_1, "b1", nil]], nil, al_cdr(Rr_1))];
                        false -> Tr_3 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, Wv], ['imm-i', 7]], St1),
                        Tg = al_car(Tr_3),
                        Fr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tg], ['imm-i', 0]], al_cdr(Tr_3)),
                        IsFix = al_car(Fr),
                        Brb = xa_air_h2l_fresh_blk(al_cdr(Fr)),
                        Bblk = al_car(Brb),
                        Br5 = xa_air_h2l_fresh_blk(al_cdr(Brb)),
                        T5blk = al_car(Br5),
                        Brh_1 = xa_air_h2l_fresh_blk(al_cdr(Br5)),
                        Hblk_1 = al_car(Brh_1),
                        Brj_2 = xa_air_h2l_fresh_blk(al_cdr(Brh_1)),
                        Jblk_2 = al_car(Brj_2),
                        St2_3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(IsFix, Jblk_2, [IsFix], Bblk, nil, Src), al_cdr(Brj_2)),
                        St3_2 = xa_air_h2l_open_blk(Bblk, nil, nil, St2_3),
                        Bir = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tg], ['imm-i', 6]], St3_2),
                        St4_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bir), Jblk_2, [al_car(Bir)], T5blk, nil, Src), al_cdr(Bir)),
                        St5 = xa_air_h2l_open_blk(T5blk, nil, nil, St4_2),
                        T5r_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tg], ['imm-i', 5]], St5),
                        St6 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(T5r_1), Hblk_1, nil, Jblk_2, [al_car(T5r_1)], Src), al_cdr(T5r_1)),
                        St7 = xa_air_h2l_open_blk(Hblk_1, nil, nil, St6),
                        Hr_1 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', -5]], St7),
                        Sr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hr_1)], ['imm-i', 248]], al_cdr(Hr_1)),
                        F64r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Sr_1)], ['imm-i', 216]], al_cdr(Sr_1)),
                        St8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_2, [al_car(F64r)], Src), al_cdr(F64r)),
                        Rr_2 = xa_air_h2l_emit_is_join_res(DstOpt, St8),
                        Rv_2 = al_car(Rr_2),
                        [Rv_2 | xa_air_h2l_open_blk(Jblk_2, [[Rv_2, "b1", nil]], nil, al_cdr(Rr_2))]
                    end
                end
            end
        end
    end.

%% Constant fixnum, known-fixnum, and power-of-2 helpers
%% Resolve an SSA operand back to its compile-time 61-bit fixnum immediate `(t . n)` if defined by
%% `h.const`, else nil.
xa_air_h2l_const_fixnum(Opnd, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
            case (Ve =:= nil orelse Ve =:= []) of
                true -> nil;
                false ->
                    DefOp = al_str(al_nth(5, Ve)),
                    DefBlk = al_nth(3, Ve),
                    DefIdx = al_nth(4, Ve),
                    case ((DefOp =:= "h.const") andalso (DefBlk >= 0) andalso (DefIdx >= 0)) of
                        true ->
                            Blk = xa_air_v_blk_at(Blocks, DefBlk),
                            Inst = xa_air_v_inst_at(xa_air_blk_insts(Blk), DefIdx),
                            Iargs = xa_air_inst_args(Inst),
                            case ((is_list(Iargs) andalso Iargs =/= []) andalso (xa_air_v_op_tag(al_car(Iargs)) =:= 'imm-i')) of
                                true ->
                                    N = xa_air_v_op_arg1(al_car(Iargs)),
                                    case (is_number(N) andalso (not is_float(N)) andalso al_truthy(xa_air_l_fixnum_fits(N))) of
                                        true -> [true | N];
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Check whether an operand is statically known to hold a tagged fixnum via immediate, `fix` fact chain,
%% or `h.const`.
xa_air_h2l_op_known_fix_p(Opnd, Valtbl, Blocks) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= 'imm-i') of
        true -> xa_air_l_fixnum_fits(xa_air_v_op_arg1(Opnd));
        false -> case (Tg =:= var) of
            true -> Vn = xa_air_v_op_arg1(Opnd),
            case xa_air_v_chain_has_fact_loop(Vn, "fix", Valtbl, Blocks, #{}, 0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not al_null(xa_air_h2l_const_fixnum(Opnd, Valtbl, Blocks))) end;
            false -> nil
        end
    end.

%% Check whether an SSA operand is directly produced by `h.vec.new` (guaranteeing standard boxed vector
%% layout, subtag 104).
xa_air_h2l_known_vec_new_p(Opnd, Valtbl) ->
    case (xa_air_v_op_tag(Opnd) =:= var) of true -> begin
        Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
        ((not (Ve =:= nil orelse Ve =:= [])) andalso (al_str(al_nth(5, Ve)) =:= "h.vec.new"))
    end; false -> nil end.

%% Repeatedly divide by 2 to find the exponent `k` (<= 59) of a power-of-two integer, or return -1.
% -spec xa_air_h2l_pow2_exp_loop(any(), integer()) -> integer().
xa_air_h2l_pow2_exp_loop(N, K) ->
    case (K > 59) of
        true -> -1;
        false -> case (N == 1) of
            true -> K;
            false -> case (not (al_mod(N, 2) == 0)) of
                true -> -1;
                false -> xa_air_h2l_pow2_exp_loop(al_div(N, 2), al_wrap((K + 1)))
            end
        end
    end.

%% Return `k >= 1` when `n` is a positive integer power of two (`2^k`), or -1 otherwise.
% -spec xa_air_h2l_pow2_exp(any()) -> integer().
xa_air_h2l_pow2_exp(N) ->
    case ((not is_number(N)) orelse is_float(N) orelse (N =< 1)) of
        true -> -1;
        false -> xa_air_h2l_pow2_exp_loop(N, 0)
    end.

%% Compute `2^k` iteratively for building power-of-two modulo bitmasks.
% -spec xa_air_h2l_pow2_val_loop(integer(), any()) -> any().
xa_air_h2l_pow2_val_loop(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_h2l_pow2_val_loop(al_wrap((K - 1)), (Acc * 2))
    end.

%% Extract a tagged fixnum operand's 64-bit bit pattern (folded to `n * 8` when constant, or via `l.val.bits`).
xa_air_h2l_fx_unbox(Opnd, Cnst, St) ->
    case (not (Cnst =:= nil orelse Cnst =:= [])) of
        true -> [['imm-i', (al_cdr(Cnst) * 8)] | St];
        false ->
            R = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Opnd], St),
            [[var, al_car(R)] | al_cdr(R)]
    end.

%% Emit the minimal low-3-bit tag-zero check covering only operands not statically proven to be fixnums.
xa_air_h2l_fx_tag_cond(WaOp, WbOp, AFix, BFix, St) ->
    case (al_truthy(AFix) andalso al_truthy(BFix)) of
        true -> [nil | St];
        false -> case al_truthy(AFix) of
            true -> Andr = xa_air_h2l_emit_fresh("i64", "l.and", [WbOp, ['imm-i', 7]], St),
            Okr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Andr)], ['imm-i', 0]], al_cdr(Andr)),
            [al_car(Okr) | al_cdr(Okr)];
            false -> case al_truthy(BFix) of
                true -> Andr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [WaOp, ['imm-i', 7]], St),
                Okr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Andr_1)], ['imm-i', 0]], al_cdr(Andr_1)),
                [al_car(Okr_1) | al_cdr(Okr_1)];
                false -> Orr = xa_air_h2l_emit_fresh("i64", "l.or", [WaOp, WbOp], St),
                Andr_2 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Orr)], ['imm-i', 7]], al_cdr(Orr)),
                Okr_2 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Andr_2)], ['imm-i', 0]], al_cdr(Andr_2)),
                [al_car(Okr_2) | al_cdr(Okr_2)]
            end
        end
    end.

%% Fixnum guard + op lowering for h.fx.*
%% Unbox two `h.fx.*` operands and emit a branch to an `int` type-trap block if either operand lacks a
%% static fixnum proof.
xa_air_h2l_guard_fx2(AOp, BOp, AFix, BFix, AConst, BConst, St) ->
    Src = xa_air_h2l_st_src(St),
    Ar = xa_air_h2l_fx_unbox(AOp, AConst, St),
    WaOp = al_car(Ar),
    Br = xa_air_h2l_fx_unbox(BOp, BConst, al_cdr(Ar)),
    WbOp = al_car(Br),
    Cr = xa_air_h2l_fx_tag_cond(WaOp, WbOp, AFix, BFix, al_cdr(Br)),
    OkV = al_car(Cr),
    St1 = al_cdr(Cr),
    case (OkV =:= nil orelse OkV =:= []) of
        true -> [WaOp, WbOp, St1];
        false ->
            Bro = xa_air_h2l_fresh_blk(St1),
            Oblk = al_car(Bro),
            Brt = xa_air_h2l_ensure_type_trap_blk("int", Src, al_cdr(Bro)),
            Tblk = al_car(Brt),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(OkV, Oblk, nil, Tblk, nil, Src), al_cdr(Brt)),
            _Th2 = xa_air_h2l_finish_local_trap_blk("int", Tblk, Src, _Th1),
            _Th3 = xa_air_h2l_open_blk(Oblk, nil, nil, _Th2),
            [WaOp, WbOp, _Th3]
    end.

%% Map fixnum arithmetic/bitwise AIR-H opcodes whose tagged-word representations operate directly (`add`,
%% `sub`, `and`, `or`, `xor`) to AIR-L ops.
xa_air_h2l_fx_bin_l_op(Op) ->
    case (Op =:= "h.fx.add") of
        true -> "l.add";
        false -> case (Op =:= "h.fx.sub") of
            true -> "l.sub";
            false -> case (Op =:= "h.fx.and") of
                true -> "l.and";
                false -> case (Op =:= "h.fx.or") of
                    true -> "l.or";
                    false -> case (Op =:= "h.fx.xor") of
                        true -> "l.xor";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Map fixnum comparison AIR-H opcodes (`h.fx.eq`/`lt`/`le`/`gt`/`ge`) to signed AIR-L integer comparisons.
xa_air_h2l_fx_cmp_l_op(Op) ->
    case (Op =:= "h.fx.eq") of
        true -> "l.eq";
        false -> case (Op =:= "h.fx.lt") of
            true -> "l.lt";
            false -> case (Op =:= "h.fx.le") of
                true -> "l.le";
                false -> case (Op =:= "h.fx.gt") of
                    true -> "l.gt";
                    false -> case (Op =:= "h.fx.ge") of
                        true -> "l.ge";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Emit strength-reduced floored division (`sar k` + mask `-8`) or modulo (`and (2^k - 1)*8`) on tagged
%% fixnum words for power-of-two divisors.
xa_air_h2l_emit_pow2_divmod_body(IsDiv, WaOp, K, DstOpt, Attrs, St) ->
    Rr = case al_truthy(IsDiv) of
        true ->
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [WaOp, ['imm-i', K]], St),
            xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Sr)], ['imm-i', -8]], al_cdr(Sr));
        false ->
            Mask = ((xa_air_h2l_pow2_val_loop(K, 1) - 1) * 8),
            xa_air_h2l_emit_fresh("i64", "l.and", [WaOp, ['imm-i', Mask]], St)
    end,
    Fattrs = case al_truthy(xa_air_v_has_attr_p(Attrs, "tag0")) of
        true -> Attrs;
        false -> [["tag0", true] | Attrs]
    end,
    case (DstOpt =:= nil orelse DstOpt =:= []) of
        true -> xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Rr)]], Fattrs, al_cdr(Rr));
        false -> xa_air_h2l_emit_dst(DstOpt, "val", "l.fix.word", [[var, al_car(Rr)]], Fattrs, al_cdr(Rr))
    end.

%% Condition for adjusting a truncated quotient/remainder to the floored one (variable divisor): `rem` is non-zero
%% with the opposite sign of the divisor. Returns (b1-var . st).
xa_air_h2l_floor_adjust_cond(Rem, BuOp, St) ->
    Rnzr = xa_air_h2l_emit_fresh("b1", "l.ne", [[var, Rem], ['imm-i', 0]], St),
    Xrr = xa_air_h2l_emit_fresh("i64", "l.xor", [[var, Rem], BuOp], al_cdr(Rnzr)),
    Oppr = xa_air_h2l_emit_fresh("b1", "l.lt", [[var, al_car(Xrr)], ['imm-i', 0]], al_cdr(Xrr)),
    Z1r = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Rnzr)]], al_cdr(Oppr)),
    Z2r = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Oppr)]], al_cdr(Z1r)),
    Adjr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Z1r)], [var, al_car(Z2r)]], al_cdr(Z2r)),
    xa_air_h2l_emit_fresh("b1", "l.ne", [[var, al_car(Adjr)], ['imm-i', 0]], al_cdr(Adjr)).

%% Branch-free floor fix for a constant divisor d != 0: m = (d > 0 ? rem : -rem) >> 63 is -1 iff rem's sign opposes d
%% (|rem| < |d|, no overflow); the floored result is q + m or rem + (m & d). Returns (i64-var . st).
xa_air_h2l_floor_adjust_const(IsDiv, Q, Rem, D, St) ->
    Tr = case (D > 0) of
        true -> [Rem | St];
        false -> xa_air_h2l_emit_fresh("i64", "l.sub", [['imm-i', 0], [var, Rem]], St)
    end,
    Mr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Tr)], ['imm-i', 63]], al_cdr(Tr)),
    case al_truthy(IsDiv) of
        true -> xa_air_h2l_emit_fresh("i64", "l.add", [[var, Q], [var, al_car(Mr)]], al_cdr(Mr));
        false ->
            Ar = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Mr)], ['imm-i', D]], al_cdr(Mr)),
            xa_air_h2l_emit_fresh("i64", "l.add", [[var, Rem], [var, al_car(Ar)]], al_cdr(Ar))
    end.

%% Lower general fixnum floored division or modulo using signed `l.sdiv`/`l.srem` with branchless
%% sign-mismatch floor adjustment.
xa_air_h2l_emit_floored_divmod_body(IsDiv, WaOp, WbOp, AConst, BConst, DstOpt, Attrs, St) ->
    Aur = case (not (AConst =:= nil orelse AConst =:= [])) of
        true -> [['imm-i', al_cdr(AConst)] | St];
        false ->
            R = xa_air_h2l_emit_fresh("i64", "l.sar", [WaOp, ['imm-i', 3]], St),
            [[var, al_car(R)] | al_cdr(R)]
    end,
    AuOp = al_car(Aur),
    Bur = case (not (BConst =:= nil orelse BConst =:= [])) of
        true -> [['imm-i', al_cdr(BConst)] | al_cdr(Aur)];
        false ->
            R_1 = xa_air_h2l_emit_fresh("i64", "l.sar", [WbOp, ['imm-i', 3]], al_cdr(Aur)),
            [[var, al_car(R_1)] | al_cdr(R_1)]
    end,
    BuOp = al_car(Bur),
    Qrr = case al_truthy(IsDiv) of
        true ->
            Qr = xa_air_h2l_emit_fresh("i64", "l.sdiv", [AuOp, BuOp], al_cdr(Bur)),
            Qv = al_car(Qr),
            Pr = xa_air_h2l_emit_fresh("i64", "l.mul", [[var, Qv], BuOp], al_cdr(Qr)),
            Rr = xa_air_h2l_emit_fresh("i64", "l.sub", [AuOp, [var, al_car(Pr)]], al_cdr(Pr)),
            [Qv, al_car(Rr), al_cdr(Rr)];
        false ->
            Rr_1 = xa_air_h2l_emit_fresh("i64", "l.srem", [AuOp, BuOp], al_cdr(Bur)),
            [nil, al_car(Rr_1), al_cdr(Rr_1)]
    end,
    Q = al_nth(0, Qrr),
    Rem = al_nth(1, Qrr),
    Selr = case ((not (BConst =:= nil orelse BConst =:= [])) andalso (not (al_cdr(BConst) == 0))) of
        true -> xa_air_h2l_floor_adjust_const(IsDiv, Q, Rem, al_cdr(BConst), al_nth(2, Qrr));
        false ->
            Needr = xa_air_h2l_floor_adjust_cond(Rem, BuOp, al_nth(2, Qrr)),
            Altr = case al_truthy(IsDiv) of
                true -> xa_air_h2l_emit_fresh("i64", "l.sub", [[var, Q], ['imm-i', 1]], al_cdr(Needr));
                false -> xa_air_h2l_emit_fresh("i64", "l.add", [[var, Rem], BuOp], al_cdr(Needr))
            end,
            Basev = case al_truthy(IsDiv) of
                true -> Q;
                false -> Rem
            end,
            xa_air_h2l_emit_fresh("i64", "l.select", [[var, al_car(Needr)], [var, al_car(Altr)], [var, Basev]], al_cdr(Altr))
    end,
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Selr)], ['imm-i', 3]], al_cdr(Selr)),
    Fattrs = case al_truthy(xa_air_v_has_attr_p(Attrs, "tag0")) of
        true -> Attrs;
        false -> [["tag0", true] | Attrs]
    end,
    case (DstOpt =:= nil orelse DstOpt =:= []) of
        true -> xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Shr)]], Fattrs, al_cdr(Shr));
        false -> xa_air_h2l_emit_dst(DstOpt, "val", "l.fix.word", [[var, al_car(Shr)]], Fattrs, al_cdr(Shr))
    end.

%% Lower `h.fx.div`/`h.fx.mod` with a zero-divisor `div0` trap check (skipped for non-zero constants) and
%% power-of-two fast path.
xa_air_h2l_emit_fx_divmod(IsDiv, WaOp, WbOp, AConst, BConst, Dst, Attrs, St) ->
    Src = xa_air_h2l_st_src(St),
    Nb = case (BConst =:= nil orelse BConst =:= []) of
        true -> nil;
        false -> al_cdr(BConst)
    end,
    P2k = case (Nb =:= nil orelse Nb =:= []) of
        true -> -1;
        false -> xa_air_h2l_pow2_exp(Nb)
    end,
    IsPow2Fast = case (P2k >= 1) of true -> case IsDiv of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (P2k =< 28) end; false -> nil end,
    StBody = case ((not (Nb =:= nil orelse Nb =:= [])) andalso (not (Nb == 0))) of
        true -> St;
        false ->
            Nzr = xa_air_h2l_emit_fresh("b1", "l.ne", [WbOp, ['imm-i', 0]], St),
            Brd = xa_air_h2l_fresh_blk(al_cdr(Nzr)),
            Dblk = al_car(Brd),
            Br0 = xa_air_h2l_fresh_blk(al_cdr(Brd)),
            Zblk = al_car(Br0),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nzr), Dblk, nil, Zblk, nil, Src), al_cdr(Br0)),
            _Th2 = xa_air_h2l_emit_trap_blk(Zblk, "div0", Src, _Th1),
            xa_air_h2l_open_blk(Dblk, nil, nil, _Th2)
    end,
    case al_truthy(IsPow2Fast) of
        true -> xa_air_h2l_emit_pow2_divmod_body(IsDiv, WaOp, P2k, Dst, Attrs, StBody);
        false -> xa_air_h2l_emit_floored_divmod_body(IsDiv, WaOp, WbOp, AConst, BConst, Dst, Attrs, StBody)
    end.

%% Lower any `h.fx.*` arithmetic, bitwise, shift, comparison, or divmod instruction into guarded AIR-L
%% integer operations.
xa_air_h2l_emit_fx(Op, AOp, BOp, Dst, Attrs, AFix, BFix, AConst, BConst, St) ->
    Gr = xa_air_h2l_guard_fx2(AOp, BOp, AFix, BFix, AConst, BConst, St),
    WaOp = al_nth(0, Gr),
    WbOp = al_nth(1, Gr),
    St1 = al_nth(2, Gr),
    Binop = xa_air_h2l_fx_bin_l_op(Op),
    Cmpop = xa_air_h2l_fx_cmp_l_op(Op),
    T0Attrs = case al_truthy(xa_air_v_has_attr_p(Attrs, "tag0")) of
        true -> Attrs;
        false -> [["tag0", true] | Attrs]
    end,
    case (not (Binop =:= nil orelse Binop =:= [])) of
        true -> Rr = xa_air_h2l_emit_fresh("i64", Binop, [WaOp, WbOp], St1),
        xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Rr)]], T0Attrs, al_cdr(Rr));
        false -> case (not (Cmpop =:= nil orelse Cmpop =:= [])) of
            true -> xa_air_h2l_emit_dst(Dst, "b1", Cmpop, [WaOp, WbOp], Attrs, St1);
            false -> case (Op =:= "h.fx.mul") of
                true -> Rr_1 = case (not (AConst =:= nil orelse AConst =:= [])) of
                    true -> xa_air_h2l_emit_fresh("i64", "l.mul", [['imm-i', al_cdr(AConst)], WbOp], St1);
                    false -> case (not (BConst =:= nil orelse BConst =:= [])) of
                        true -> xa_air_h2l_emit_fresh("i64", "l.mul", [WaOp, ['imm-i', al_cdr(BConst)]], St1);
                        false -> Aur = xa_air_h2l_emit_fresh("i64", "l.sar", [WaOp, ['imm-i', 3]], St1),
                        xa_air_h2l_emit_fresh("i64", "l.mul", [[var, al_car(Aur)], WbOp], al_cdr(Aur))
                    end
                end,
                xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Rr_1)]], T0Attrs, al_cdr(Rr_1));
                false -> case (Op =:= "h.fx.shl") of
                    true -> Sr = case (not (BConst =:= nil orelse BConst =:= [])) of
                        true -> [['imm-i', al_cdr(BConst)] | St1];
                        false ->
                            R = xa_air_h2l_emit_fresh("i64", "l.sar", [WbOp, ['imm-i', 3]], St1),
                            [[var, al_car(R)] | al_cdr(R)]
                    end,
                    Rr_2 = xa_air_h2l_emit_fresh("i64", "l.shl", [WaOp, al_car(Sr)], al_cdr(Sr)),
                    xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Rr_2)]], T0Attrs, al_cdr(Rr_2));
                    false -> case (Op =:= "h.fx.shr") of
                        true -> Aur_1 = case (not (AConst =:= nil orelse AConst =:= [])) of
                            true -> [['imm-i', al_cdr(AConst)] | St1];
                            false ->
                                R_1 = xa_air_h2l_emit_fresh("i64", "l.sar", [WaOp, ['imm-i', 3]], St1),
                                [[var, al_car(R_1)] | al_cdr(R_1)]
                        end,
                        Sr_1 = case (not (BConst =:= nil orelse BConst =:= [])) of
                            true -> [['imm-i', al_cdr(BConst)] | al_cdr(Aur_1)];
                            false ->
                                R_2 = xa_air_h2l_emit_fresh("i64", "l.sar", [WbOp, ['imm-i', 3]], al_cdr(Aur_1)),
                                [[var, al_car(R_2)] | al_cdr(R_2)]
                        end,
                        Rur = xa_air_h2l_emit_fresh("i64", "l.sar", [al_car(Aur_1), al_car(Sr_1)], al_cdr(Sr_1)),
                        Rr_3 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Rur)], ['imm-i', 3]], al_cdr(Rur)),
                        xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Rr_3)]], T0Attrs, al_cdr(Rr_3));
                        false -> xa_air_h2l_emit_fx_divmod((Op =:= "h.fx.div"), WaOp, WbOp, AConst, BConst, Dst, Attrs, St1)
                    end
                end
            end
        end
    end.

%% Generic arithmetic (h.add / h.sub / h.mul) and comparisons (h.lt / h.le / h.gt / h.ge / h.num.eq)
%% Map generic `h.add`/`h.sub`/`h.mul` to `(overflow-l-op runtime-fallback is-mul)` descriptors.
xa_air_h2l_gen_arith_info(Op) ->
    case (Op =:= "h.add") of
        true -> ["l.add.ovf", "rt_add2", nil];
        false -> case (Op =:= "h.sub") of
            true -> ["l.sub.ovf", "rt_sub2", nil];
            false -> case (Op =:= "h.mul") of
                true -> ["l.mul.ovf", "rt_mul2", true];
                false -> nil
            end
        end
    end.

%% Map generic numeric comparisons (`h.lt`/`le`/`gt`/`ge`/`h.num.eq`) to `(l-cmp-op runtime-fallback)` descriptors.
xa_air_h2l_gen_cmp_info(Op) ->
    case (Op =:= "h.lt") of
        true -> ["l.lt", "rt_b_lt"];
        false -> case (Op =:= "h.le") of
            true -> ["l.le", "rt_b_le"];
            false -> case (Op =:= "h.gt") of
                true -> ["l.gt", "rt_b_gt"];
                false -> case (Op =:= "h.ge") of
                    true -> ["l.ge", "rt_b_ge"];
                    false -> case (Op =:= "h.num.eq") of
                        true -> ["l.eq", "rt_b_num_eq"];
                        false -> nil
                    end
                end
            end
        end
    end.

%% Emit the fixnum fast-path overflow-checked arithmetic op (`l.add/sub/mul.ovf`) branching to the slow
%% path on signed overflow.
xa_air_h2l_emit_gen_arith_body(OvfOp, IsMul, WaOp, WbOp, AConst, BConst, Oblk, Sblk, Src, St) ->
    Lr = case (not al_truthy(IsMul)) of
        true -> [WaOp, WbOp, St];
        false -> case (not (AConst =:= nil orelse AConst =:= [])) of
            true -> [['imm-i', al_cdr(AConst)], WbOp, St];
            false -> case (not (BConst =:= nil orelse BConst =:= [])) of
                true -> [WaOp, ['imm-i', al_cdr(BConst)], St];
                false -> Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [WaOp, ['imm-i', 3]], St),
                [[var, al_car(Sr)], WbOp, al_cdr(Sr)]
            end
        end
    end,
    Lhs = al_nth(0, Lr),
    Rhs = al_nth(1, Lr),
    St1 = al_nth(2, Lr),
    Rwr = xa_air_h2l_fresh_val(St1),
    Rw = al_car(Rwr),
    Ovfr = xa_air_h2l_fresh_val(al_cdr(Rwr)),
    Ovf = al_car(Ovfr),
    _Th1 = xa_air_h2l_emit([[Rw, "i64"], [Ovf, "b1"]], OvfOp, [Lhs, Rhs], nil, al_cdr(Ovfr)),
    _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(Ovf, Sblk, nil, Oblk, nil, Src), _Th1),
    [Rw | _Th2].

%% Lower generic `h.add`/`h.sub`/`h.mul` into an inline fixnum fast path with overflow check and cold
%% runtime fallback (`rt_add2`/`sub2`/`mul2`).
xa_air_h2l_emit_gen_arith(Info, AOp, BOp, Dst, AFix, BFix, AConst, BConst, St) ->
    OvfOp = al_nth(0, Info),
    RtLbl = al_nth(1, Info),
    IsMul = al_nth(2, Info),
    Src = xa_air_h2l_st_src(St),
    Ar = xa_air_h2l_fx_unbox(AOp, AConst, St),
    WaOp = al_car(Ar),
    Br = xa_air_h2l_fx_unbox(BOp, BConst, al_cdr(Ar)),
    WbOp = al_car(Br),
    Cr = xa_air_h2l_fx_tag_cond(WaOp, WbOp, AFix, BFix, al_cdr(Br)),
    OkV = al_car(Cr),
    St1 = al_cdr(Cr),
    Bro = xa_air_h2l_fresh_blk(St1),
    Oblk = al_car(Bro),
    Brs = xa_air_h2l_fresh_blk(al_cdr(Bro)),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St2 = case (OkV =:= nil orelse OkV =:= []) of
        true -> al_cdr(Brj);
        false ->
            Brf = xa_air_h2l_fresh_blk(al_cdr(Brj)),
            Fblk = al_car(Brf),
            S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(OkV, Fblk, nil, Sblk, nil, Src), al_cdr(Brf)),
            xa_air_h2l_open_blk(Fblk, nil, nil, S0)
    end,
    Bdr = xa_air_h2l_emit_gen_arith_body(OvfOp, IsMul, WaOp, WbOp, AConst, BConst, Oblk, Sblk, Src, St2),
    Rw = al_car(Bdr),
    St5 = al_cdr(Bdr),
    St6 = xa_air_h2l_open_blk(Oblk, nil, nil, St5),
    Fvr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, Rw]], [["tag0", true]], St6),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fvr)], Src), al_cdr(Fvr)),
    St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', RtLbl], AOp, BOp], St8),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St9).

%% Lower generic numeric comparisons into an inline fixnum comparison fast path with cold runtime
%% fallback for bignums/f64.
xa_air_h2l_emit_gen_cmp(Info, AOp, BOp, Dst, AFix, BFix, AConst, BConst, St) ->
    Lcmp = al_nth(0, Info),
    RtLbl = al_nth(1, Info),
    Src = xa_air_h2l_st_src(St),
    Ar = xa_air_h2l_fx_unbox(AOp, AConst, St),
    WaOp = al_car(Ar),
    Br = xa_air_h2l_fx_unbox(BOp, BConst, al_cdr(Ar)),
    WbOp = al_car(Br),
    Cr = xa_air_h2l_fx_tag_cond(WaOp, WbOp, AFix, BFix, al_cdr(Br)),
    OkV = al_car(Cr),
    St1 = al_cdr(Cr),
    case (OkV =:= nil orelse OkV =:= []) of
        true -> xa_air_h2l_emit_dst(Dst, "b1", Lcmp, [WaOp, WbOp], nil, St1);
        false ->
            Brf = xa_air_h2l_fresh_blk(St1),
            Fblk = al_car(Brf),
            Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(OkV, Fblk, nil, Sblk, nil, Src), al_cdr(Brj)),
            St3 = xa_air_h2l_open_blk(Fblk, nil, nil, St2),
            Fcr = xa_air_h2l_emit_fresh("b1", Lcmp, [WaOp, WbOp], St3),
            St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fcr)], Src), al_cdr(Fcr)),
            St5 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St4),
            Srr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', RtLbl], AOp, BOp], St5),
            Swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[var, al_car(Srr)]], al_cdr(Srr)),
            Scr = xa_air_h2l_emit_fresh("b1", "l.ne", [[var, al_car(Swr)], ['imm-i', 7]], al_cdr(Swr)),
            St6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Scr)], Src), al_cdr(Scr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "b1", nil]], nil, St6)
    end.

%% Emit the chained fast-path guards (fixnum tags, non-zero divisor, and `INT_MIN / -1` overflow) routing
%% edge cases to the runtime fallback.
xa_air_h2l_emit_gen_divmod_guards(WaOp, WbOp, AFix, BFix, AConst, Nb, NeedTag, NeedNz, NeedOvf, Fblk, Sblk, Src, St) ->
    St1 = case (not al_truthy(NeedTag)) of
        true -> St;
        false ->
            Cr = xa_air_h2l_fx_tag_cond(WaOp, WbOp, AFix, BFix, St),
            OkV = al_car(Cr),
            case (al_truthy(NeedNz) orelse al_truthy(NeedOvf)) of
                true ->
                    Br = xa_air_h2l_fresh_blk(al_cdr(Cr)),
                    Nxblk = al_car(Br),
                    S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(OkV, Nxblk, nil, Sblk, nil, Src), al_cdr(Br)),
                    xa_air_h2l_open_blk(Nxblk, nil, nil, S0);
                false -> xa_air_h2l_close_blk(xa_air_h2l_br_term(OkV, Fblk, nil, Sblk, nil, Src), al_cdr(Cr))
            end
    end,
    St2 = case (not al_truthy(NeedNz)) of
        true -> St1;
        false ->
            Nzr = xa_air_h2l_emit_fresh("b1", "l.ne", [WbOp, ['imm-i', 0]], St1),
            case al_truthy(NeedOvf) of
                true ->
                    Br_1 = xa_air_h2l_fresh_blk(al_cdr(Nzr)),
                    Ovblk = al_car(Br_1),
                    S0_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nzr), Ovblk, nil, Sblk, nil, Src), al_cdr(Br_1)),
                    xa_air_h2l_open_blk(Ovblk, nil, nil, S0_1);
                false -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nzr), Fblk, nil, Sblk, nil, Src), al_cdr(Nzr))
            end
    end,
    case (not al_truthy(NeedOvf)) of
        true -> St2;
        false -> case ((not (Nb =:= nil orelse Nb =:= [])) andalso (Nb == -1)) of
            true -> Nminr = xa_air_h2l_emit_fresh("b1", "l.ne", [WaOp, ['imm-i', -9223372036854775808]], St2),
            xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nminr), Fblk, nil, Sblk, nil, Src), al_cdr(Nminr));
            false -> Ism1r = xa_air_h2l_emit_fresh("b1", "l.eq", [WbOp, ['imm-i', -8]], St2),
            Brm = xa_air_h2l_fresh_blk(al_cdr(Ism1r)),
            M1blk = al_car(Brm),
            S0_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ism1r), M1blk, nil, Fblk, nil, Src), al_cdr(Brm)),
            S1 = xa_air_h2l_open_blk(M1blk, nil, ["cold"], S0_2),
            Nminr_1 = xa_air_h2l_emit_fresh("b1", "l.ne", [WaOp, ['imm-i', -9223372036854775808]], S1),
            xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nminr_1), Fblk, nil, Sblk, nil, Src), al_cdr(Nminr_1))
        end
    end.

%% Lower generic `h.div`/`h.mod` using power-of-two or floored fixnum fast paths with cold
%% `rt_div2`/`rt_mod2` fallback for bignums, zero, or overflow.
xa_air_h2l_emit_gen_divmod(IsDiv, AOp, BOp, Dst, AFix, BFix, AConst, BConst, St) ->
    Src = xa_air_h2l_st_src(St),
    RtLbl = case al_truthy(IsDiv) of
        true -> "rt_div2";
        false -> "rt_mod2"
    end,
    Nb = case (BConst =:= nil orelse BConst =:= []) of
        true -> nil;
        false -> al_cdr(BConst)
    end,
    P2k = case (Nb =:= nil orelse Nb =:= []) of
        true -> -1;
        false -> xa_air_h2l_pow2_exp(Nb)
    end,
    IsPow2Fast = case (P2k >= 1) of true -> case IsDiv of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (P2k =< 28) end; false -> nil end,
    case ((not (Nb =:= nil orelse Nb =:= [])) andalso (Nb == 0)) of
        true -> xa_air_h2l_emit_dst(Dst, "val", "call.rt", [['imm-sym', RtLbl], AOp, BOp], nil, St);
        false -> case al_truthy(IsPow2Fast) of
            true -> Ar = xa_air_h2l_fx_unbox(AOp, AConst, St),
            WaOp = al_car(Ar),
            St1 = al_cdr(Ar),
            case al_truthy(AFix) of
                true -> xa_air_h2l_emit_pow2_divmod_body(IsDiv, WaOp, P2k, Dst, nil, St1);
                false ->
                    Andr = xa_air_h2l_emit_fresh("i64", "l.and", [WaOp, ['imm-i', 7]], St1),
                    Fxr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Andr)], ['imm-i', 0]], al_cdr(Andr)),
                    Brf = xa_air_h2l_fresh_blk(al_cdr(Fxr)),
                    Fblk = al_car(Brf),
                    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
                    Sblk = al_car(Brs),
                    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
                    Jblk = al_car(Brj),
                    St2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Fxr), Fblk, nil, Sblk, nil, Src), al_cdr(Brj)),
                    St3 = xa_air_h2l_open_blk(Fblk, nil, nil, St2),
                    Rr = xa_air_h2l_emit_pow2_divmod_body(IsDiv, WaOp, P2k, nil, nil, St3),
                    St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Rr)], Src), al_cdr(Rr)),
                    St5 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St4),
                    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', RtLbl], AOp, BOp], St5),
                    St6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
                    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St6)
            end;
            false -> Ar_1 = xa_air_h2l_fx_unbox(AOp, AConst, St),
            WaOp_1 = al_car(Ar_1),
            Br = xa_air_h2l_fx_unbox(BOp, BConst, al_cdr(Ar_1)),
            WbOp = al_car(Br),
            St1_1 = al_cdr(Br),
            NeedTag = (not (al_truthy(AFix) andalso al_truthy(BFix))),
            NeedNz = (Nb =:= nil orelse Nb =:= []),
            NeedOvf = (((Nb =:= nil orelse Nb =:= []) orelse (Nb == -1)) andalso ((AConst =:= nil orelse AConst =:= []) orelse (al_cdr(AConst) == -1152921504606846976))),
            case ((not al_truthy(NeedTag)) andalso (not al_truthy(NeedNz)) andalso (not al_truthy(NeedOvf))) of
                true -> xa_air_h2l_emit_floored_divmod_body(IsDiv, WaOp_1, WbOp, AConst, BConst, Dst, nil, St1_1);
                false ->
                    Brf_1 = xa_air_h2l_fresh_blk(St1_1),
                    Fblk_1 = al_car(Brf_1),
                    Brs_1 = xa_air_h2l_fresh_blk(al_cdr(Brf_1)),
                    Sblk_1 = al_car(Brs_1),
                    Brj_1 = xa_air_h2l_fresh_blk(al_cdr(Brs_1)),
                    Jblk_1 = al_car(Brj_1),
                    St2_1 = xa_air_h2l_emit_gen_divmod_guards(WaOp_1, WbOp, AFix, BFix, AConst, Nb, NeedTag, NeedNz, NeedOvf, Fblk_1, Sblk_1, Src, al_cdr(Brj_1)),
                    St3_1 = xa_air_h2l_open_blk(Fblk_1, nil, nil, St2_1),
                    Rr_1 = xa_air_h2l_emit_floored_divmod_body(IsDiv, WaOp_1, WbOp, AConst, BConst, nil, nil, St3_1),
                    St4_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_1, [al_car(Rr_1)], Src), al_cdr(Rr_1)),
                    St5_1 = xa_air_h2l_open_blk(Sblk_1, nil, ["cold"], St4_1),
                    Svr_1 = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', RtLbl], AOp, BOp], St5_1),
                    St6_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_1, [al_car(Svr_1)], Src), al_cdr(Svr_1)),
                    xa_air_h2l_open_blk(Jblk_1, [[Dst, "val", nil]], nil, St6_1)
            end
        end
    end.

%% Direct runtime-mapped H ops (fallback for larger vec.new or ops without inline fast paths)
xa_air_h2l_rt_op_name(Op, Nargs) ->
    case (Op =:= "h.div") of
        true -> "rt_div2";
        false -> case (Op =:= "h.mod") of
            true -> "rt_mod2";
            false -> case (Op =:= "h.vec.len") of
                true -> "rt_b_vec_len";
                false -> case (Op =:= "h.vec.new") of
                    true -> "rt_b_vec";
                    false -> case (Op =:= "h.vec.ref") of
                        true -> "rt_b_vec_ref";
                        false -> case (Op =:= "h.vec.set") of
                            true -> "rt_b_vec_set";
                            false -> case (Op =:= "h.vec.set.reuse") of
                                true -> "rt_fbip_vec_set";
                                false -> case (Op =:= "h.str.len") of
                                    true -> "rt_b_string_length";
                                    false -> case (Op =:= "h.str.byte") of
                                        true -> "rt_b_char_code_at";
                                        false -> case (Op =:= "h.str.cat") of
                                            true -> case (Nargs =:= 2) of
                                                true -> "rt_str_append2";
                                                false -> "rt_b_string_append"
                                            end;
                                            false -> case (Op =:= "h.map.get") of
                                                true -> "rt_b_map_get";
                                                false -> case (Op =:= "h.map.put") of
                                                    true -> "rt_b_map_put";
                                                    false -> case (Op =:= "h.map.put.reuse") of
                                                        true -> "rt_fbip_map_put";
                                                        false -> case (Op =:= "h.rev.reuse") of
                                                            true -> "rt_fbip_reverse";
                                                            false -> case (Op =:= "h.f64.box") of
                                                                true -> "rt_f64_box";
                                                                false -> case (Op =:= "h.f64.unbox") of
                                                                    true -> "rt_f64_unbox";
                                                                    false -> case (Op =:= "h.fuel") of
                                                                        true -> "rt_sandbox_tick";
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

%% Pair alloc / car / cdr
%% Lower `h.cons` into a 24-byte `l.alloc` (header 6152), car/cdr stores at offsets 8 and 16, and tag-1
%% pointer tagging.
xa_air_h2l_emit_cons(AOp, BOp, Dst, Facts, Attrs, St) ->
    Pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [['imm-i', 24], ['imm-i', 6152]], St),
    P = al_car(Pr),
    _Th1 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "val"], [var, P], ['imm-i', 8], AOp], nil, al_cdr(Pr)),
    _Th2 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "val"], [var, P], ['imm-i', 16], BOp], nil, _Th1),
    xa_air_h2l_emit_facts([[Dst, "val"]], "l.tag", [[var, P], ['imm-i', 1]], Facts, Attrs, _Th2).

%% Lower `h.car`/`h.cdr` into a direct `l.load` when known-pair, a tag-1 trap-pair check when proven
%% non-nil, otherwise check tag 1, return `nil` on `nil` (word 7), or trap `pair`.
xa_air_h2l_emit_car_cdr(Off, XOp, Dst, KnownPair, NonNilP, St) ->
    case al_truthy(KnownPair) of
        true -> xa_air_h2l_emit_dst(Dst, "val", "l.load", [['imm-type', "val"], XOp, ['imm-i', Off]], nil, St);
        false -> case al_truthy(NonNilP) of
            true -> Src = xa_air_h2l_st_src(St),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            Ipr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 1]], al_cdr(Tgr)),
            Brp = xa_air_h2l_fresh_blk(al_cdr(Ipr)),
            Pblk = al_car(Brp),
            Brt = xa_air_h2l_ensure_type_trap_blk("pair", Src, al_cdr(Brp)),
            Tblk = al_car(Brt),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ipr), Pblk, nil, Tblk, nil, Src), al_cdr(Brt)),
            _Th2 = xa_air_h2l_finish_local_trap_blk("pair", Tblk, Src, _Th1),
            _Th3 = xa_air_h2l_open_blk(Pblk, nil, nil, _Th2),
            xa_air_h2l_emit_dst(Dst, "val", "l.load", [['imm-type', "val"], XOp, ['imm-i', Off]], nil, _Th3);
            false -> Src_1 = xa_air_h2l_st_src(St),
            Wr_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            W = al_car(Wr_1),
            Tgr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, W], ['imm-i', 7]], al_cdr(Wr_1)),
            Ipr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr_1)], ['imm-i', 1]], al_cdr(Tgr_1)),
            Brp_1 = xa_air_h2l_fresh_blk(al_cdr(Ipr_1)),
            Pblk_1 = al_car(Brp_1),
            Brc = xa_air_h2l_fresh_blk(al_cdr(Brp_1)),
            Cblk = al_car(Brc),
            Brn = xa_air_h2l_fresh_blk(al_cdr(Brc)),
            Nblk = al_car(Brn),
            Brt_1 = xa_air_h2l_ensure_type_trap_blk("pair", Src_1, al_cdr(Brn)),
            Tblk_1 = al_car(Brt_1),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brt_1)),
            Jblk = al_car(Brj),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ipr_1), Pblk_1, nil, Cblk, nil, Src_1), al_cdr(Brj)),
            St2 = xa_air_h2l_open_blk(Pblk_1, nil, nil, St1),
            Lr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], XOp, ['imm-i', Off]], St2),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Lr)], Src_1), al_cdr(Lr)),
            St4 = xa_air_h2l_open_blk(Cblk, nil, ["cold"], St3),
            Inr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, W], ['imm-i', 7]], St4),
            St5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Inr), Nblk, nil, Tblk_1, nil, Src_1), al_cdr(Inr)),
            St5b = xa_air_h2l_finish_local_trap_blk("pair", Tblk_1, Src_1, St5),
            St6 = xa_air_h2l_open_blk(Nblk, nil, ["cold"], St5b),
            Rnr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], St6),
            _Th1_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Rnr)], Src_1), al_cdr(Rnr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, _Th1_1)
        end
    end.

%% Lower `(at x i)` of unknown kind: a plain vector (tag 5, subtag 104) with a fixnum 0 <= i < len loads inline; any
%% other value or index takes a cold `rt_b_at` call, so results and errors are unchanged.
xa_air_h2l_emit_at_fast(XOp, IOp, ConstK, KnownFix, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Brs = xa_air_h2l_fresh_blk(St),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Brj)),
    Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
    I5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
    Brh = xa_air_h2l_fresh_blk(al_cdr(I5r)),
    St1 = begin
        _Th1 = al_cdr(Brh),
        _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I5r), al_car(Brh), nil, Sblk, nil, Src), _Th1),
        xa_air_h2l_open_blk(al_car(Brh), nil, nil, _Th2)
    end,
    Hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', -5]], St1),
    Subr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr)], ['imm-i', 248]], al_cdr(Hdrr)),
    Isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr)], ['imm-i', 104]], al_cdr(Subr)),
    Brl = xa_air_h2l_fresh_blk(al_cdr(Isr)),
    St2 = begin
        _Th1_1 = al_cdr(Brl),
        _Th2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), al_car(Brl), nil, Sblk, nil, Src), _Th1_1),
        xa_air_h2l_open_blk(al_car(Brl), nil, nil, _Th2_1)
    end,
    St3 = case ((not (ConstK =:= nil orelse ConstK =:= [])) orelse al_truthy(KnownFix)) of
        true -> St2;
        false ->
            Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St2),
            Itr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir)], ['imm-i', 7]], al_cdr(Wir)),
            Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr)], ['imm-i', 0]], al_cdr(Itr)),
            Bri = xa_air_h2l_fresh_blk(al_cdr(Ifr)),
            _Th1_2 = al_cdr(Bri),
            _Th2_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), al_car(Bri), nil, Sblk, nil, Src), _Th1_2),
            xa_air_h2l_open_blk(al_car(Bri), nil, nil, _Th2_2)
    end,
    Uir = case (not (ConstK =:= nil orelse ConstK =:= [])) of
        true -> [['imm-i', ConstK] | St3];
        false ->
            Wir_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St3),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir_1)], ['imm-i', 3]], al_cdr(Wir_1)),
            [[var, al_car(Sr)] | al_cdr(Sr)]
    end,
    UiOp = al_car(Uir),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 3]], al_cdr(Uir)),
    Bndr = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
    Brf = xa_air_h2l_fresh_blk(al_cdr(Bndr)),
    St4 = begin
        _Th1_3 = al_cdr(Brf),
        _Th2_3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), al_car(Brf), nil, Sblk, nil, Src), _Th1_3),
        xa_air_h2l_open_blk(al_car(Brf), nil, nil, _Th2_3)
    end,
    Er = case (not (ConstK =:= nil orelse ConstK =:= [])) of
        true -> xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], XOp, ['imm-i', (11 + (8 * ConstK))]], St4);
        false -> xa_air_h2l_emit_fresh("val", "l.loadx", [['imm-type', "val"], XOp, UiOp, ['imm-i', 8], ['imm-i', 11]], St4)
    end,
    St5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Er)], Src), al_cdr(Er)),
    St6 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St5),
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_at"], XOp, IOp], St6),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St7).

%% Lower `(nth k lst)` for a constant 0 <= k <= 3 inline: k pair-guarded cdr steps then a pair-guarded car, any
%% non-pair yielding nil, exactly rt_b_nth's walk for a non-negative fixnum index; no allocation or call.
xa_air_h2l_emit_nth(K, LstOp, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Brn = xa_air_h2l_fresh_blk(St),
    Nblk = al_car(Brn),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brn)),
    Jblk = al_car(Brj),
    R = xa_air_h2l_nth_steps(K, LstOp, Nblk, Src, al_cdr(Brj)),
    Lr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], al_car(R), ['imm-i', 7]], al_cdr(R)),
    St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Lr)], Src), al_cdr(Lr)),
    St2 = xa_air_h2l_open_blk(Nblk, nil, nil, St1),
    Rnr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], St2),
    _Th1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Rnr)], Src), al_cdr(Rnr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, _Th1).

%% Emit the pair guard on `cur-op` (a non-pair jumps to `nblk`) and, while `k` > 0, a cdr step; returns the operand
%% known to be a pair, with the state positioned after its guard.
xa_air_h2l_nth_steps(K, CurOp, Nblk, Src, St) ->
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [CurOp], St),
    Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
    Ipr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 1]], al_cdr(Tgr)),
    Brp = xa_air_h2l_fresh_blk(al_cdr(Ipr)),
    St1 = begin
        _Th1 = al_cdr(Brp),
        _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ipr), al_car(Brp), nil, Nblk, nil, Src), _Th1),
        xa_air_h2l_open_blk(al_car(Brp), nil, nil, _Th2)
    end,
    case (K =:= 0) of
        true -> [CurOp | St1];
        false ->
            Dr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], CurOp, ['imm-i', 15]], St1),
            xa_air_h2l_nth_steps(al_wrap((K - 1)), [var, al_car(Dr)], Nblk, Src, al_cdr(Dr))
    end.

%% Inline vec.new / vec.len / vec.ref / str.len / str.byte
%% Emit sequential `l.store` instructions writing vector element operands at byte offsets `16 + 8*i`.
xa_air_h2l_store_vec_elems(P, Elems, Idx, St) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> St;
        false ->
            St1 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "val"], [var, P], ['imm-i', al_wrap((16 + al_wrap((Idx * 8))))], al_car(Elems)], nil, St),
            xa_air_h2l_store_vec_elems(P, al_cdr(Elems), al_wrap((Idx + 1)), St1)
    end.

%% Lower small `h.vec.new` (<= 12 elems) inline via `l.alloc` (subtag 104), length store at offset 8,
%% element stores, and tag 5.
xa_air_h2l_emit_vec_new(Args, Dst, Facts, Attrs, St) ->
    N = xa_list_len(Args),
    Totb = al_wrap((16 + al_wrap((N * 8)))),
    Hdr = al_wrap((al_wrap((Totb * 256)) + 104)),
    Pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [['imm-i', Totb], ['imm-i', Hdr]], St),
    P = al_car(Pr),
    _Th1 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "i64"], [var, P], ['imm-i', 8], ['imm-i', N]], nil, al_cdr(Pr)),
    _Th2 = xa_air_h2l_store_vec_elems(P, Args, 0, _Th1),
    xa_air_h2l_emit_facts([[Dst, "val"]], "l.tag", [[var, P], ['imm-i', 5]], Facts, Attrs, _Th2).

%% Lower `rt_b_numberp` inline as `(tag == 0 || tag == 6)` (fixnum or bigint, excluding f64) into a
%% boolean `val` via `l.select` so AIR-L jump-threading eliminates the select in branch positions.
xa_air_h2l_emit_numberp(XOp, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
    Tr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
    Tg = al_car(Tr),
    F0r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tg], ['imm-i', 0]], al_cdr(Tr)),
    Is0 = al_car(F0r),
    Br6 = xa_air_h2l_fresh_blk(al_cdr(F0r)),
    B6 = al_car(Br6),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Br6)),
    Jblk = al_car(Brj),
    St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(Is0, Jblk, [Is0], B6, nil, Src), al_cdr(Brj)),
    St2 = xa_air_h2l_open_blk(B6, nil, nil, St1),
    F6r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, Tg], ['imm-i', 6]], St2),
    St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(F6r)], Src), al_cdr(F6r)),
    Vr = xa_air_h2l_fresh_val(St3),
    Rv = al_car(Vr),
    St4 = xa_air_h2l_open_blk(Jblk, [[Rv, "b1", nil]], nil, al_cdr(Vr)),
    Tvr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-t']], St4),
    Nvr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], al_cdr(Tvr)),
    xa_air_h2l_emit_dst(Dst, "val", "l.select", [[var, Rv], [var, al_car(Tvr)], [var, al_car(Nvr)]], nil, al_cdr(Nvr)).

%% Lower `h.vec.len` inline for known `h.vec.new` (direct load), known `vec` (subtag 104 vs raw-struct
%% 120/152 with zero runtime fallback), or general values falling back to `rt_b_vec_len`.
xa_air_h2l_emit_vec_len(VOp, Dst, KnownVecNew, KnownVec, St) ->
    case al_truthy(KnownVecNew) of
        true -> Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', 3]], St),
        Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr)], ['imm-i', 3]], al_cdr(Lr)),
        xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr));
        false -> case al_truthy(KnownVec) of
            true -> Src = xa_air_h2l_st_src(St),
            Hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', -5]], St),
            Subr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr)], ['imm-i', 248]], al_cdr(Hdrr)),
            Isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr)], ['imm-i', 104]], al_cdr(Subr)),
            Brf = xa_air_h2l_fresh_blk(al_cdr(Isr)),
            Fblk = al_car(Brf),
            Brrb = xa_air_h2l_fresh_blk(al_cdr(Brf)),
            Rblk = al_car(Brrb),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brrb)),
            Jblk = al_car(Brj),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Fblk, nil, Rblk, nil, Src), al_cdr(Brj)),
            St2 = xa_air_h2l_open_blk(Fblk, nil, nil, St1),
            Lr_1 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', 3]], St2),
            Shr_1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr_1)], ['imm-i', 3]], al_cdr(Lr_1)),
            Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Shr_1)]], [["tag0", true]], al_cdr(Shr_1)),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St4 = xa_air_h2l_open_blk(Rblk, nil, ["cold"], St3),
            Szr = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, al_car(Hdrr)], ['imm-i', 8]], St4),
            Sub8 = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Szr)], ['imm-i', 8]], al_cdr(Szr)),
            Fwr0 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Sub8)]], [["tag0", true]], al_cdr(Sub8)),
            St5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr0)], Src), al_cdr(Fwr0)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St5);
            false -> Src_1 = xa_air_h2l_st_src(St),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [VOp], St),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
            Brh = xa_air_h2l_fresh_blk(al_cdr(I5r)),
            Hblk = al_car(Brh),
            Brr = xa_air_h2l_fresh_blk(al_cdr(Brh)),
            Rcblk = al_car(Brr),
            Brr2 = xa_air_h2l_fresh_blk(al_cdr(Brr)),
            Rc2blk = al_car(Brr2),
            Brrb_1 = xa_air_h2l_fresh_blk(al_cdr(Brr2)),
            Rblk_1 = al_car(Brrb_1),
            Brf_1 = xa_air_h2l_fresh_blk(al_cdr(Brrb_1)),
            Fblk_1 = al_car(Brf_1),
            Brs = xa_air_h2l_fresh_blk(al_cdr(Brf_1)),
            Sblk = al_car(Brs),
            Brj_1 = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk_1 = al_car(Brj_1),
            St1_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I5r), Hblk, nil, Sblk, nil, Src_1), al_cdr(Brj_1)),
            St2_1 = xa_air_h2l_open_blk(Hblk, nil, nil, St1_1),
            Hdrr_1 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', -5]], St2_1),
            Subr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr_1)], ['imm-i', 248]], al_cdr(Hdrr_1)),
            Isr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 104]], al_cdr(Subr_1)),
            St2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr_1), Fblk_1, nil, Rcblk, nil, Src_1), al_cdr(Isr_1)),
            St2b = xa_air_h2l_open_blk(Rcblk, nil, nil, St2a),
            I120r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 120]], St2b),
            St2b2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I120r), Rblk_1, nil, Rc2blk, nil, Src_1), al_cdr(I120r)),
            St2b3 = xa_air_h2l_open_blk(Rc2blk, nil, nil, St2b2),
            I152r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 152]], St2b3),
            St2c = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I152r), Rblk_1, nil, Sblk, nil, Src_1), al_cdr(I152r)),
            St2d = xa_air_h2l_open_blk(Rblk_1, nil, nil, St2c),
            Szr_1 = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, al_car(Hdrr_1)], ['imm-i', 8]], St2d),
            Sub8_1 = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Szr_1)], ['imm-i', 8]], al_cdr(Szr_1)),
            Fwr0_1 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Sub8_1)]], [["tag0", true]], al_cdr(Sub8_1)),
            St3_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_1, [al_car(Fwr0_1)], Src_1), al_cdr(Fwr0_1)),
            St4_1 = xa_air_h2l_open_blk(Fblk_1, nil, nil, St3_1),
            Lr_2 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', 3]], St4_1),
            Shr_2 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr_2)], ['imm-i', 3]], al_cdr(Lr_2)),
            Fwr_1 = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Shr_2)]], [["tag0", true]], al_cdr(Shr_2)),
            St5_1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_1, [al_car(Fwr_1)], Src_1), al_cdr(Fwr_1)),
            St6 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St5_1),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_vec_len"], VOp], St6),
            St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk_1, [al_car(Svr)], Src_1), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk_1, [[Dst, "val", nil]], nil, St7)
        end
    end.

%% Re-box an unboxed `i64` index operand as a tagged fixnum `val` for slow-path runtime calls, clamping
%% overflowing indices out of bounds.
xa_air_h2l_box_i64_idx(IdxOp, St) ->
    case (xa_air_v_op_tag(IdxOp) =:= 'imm-i') of
        true ->
            N = xa_air_v_op_arg1(IdxOp),
            Sn = case (is_number(N) andalso (not is_float(N)) andalso al_truthy(xa_air_l_fixnum_fits(N))) of
                true -> N;
                false -> 1152921504606846975
            end,
            Cr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-i', Sn]], St),
            [[var, al_car(Cr)] | al_cdr(Cr)];
        false ->
            Shvr = xa_air_h2l_fresh_val(St),
            Ovvr = xa_air_h2l_fresh_val(al_cdr(Shvr)),
            St1 = xa_air_h2l_emit([[al_car(Shvr), "i64"], [al_car(Ovvr), "b1"]], "l.mul.ovf", [IdxOp, ['imm-i', 8]], nil, al_cdr(Ovvr)),
            Selr = xa_air_h2l_emit_fresh("i64", "l.select", [[var, al_car(Ovvr)], ['imm-i', 9223372036854775800], [var, al_car(Shvr)]], St1),
            Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Selr)]], [["tag0", true]], al_cdr(Selr)),
            [[var, al_car(Fwr)] | al_cdr(Fwr)]
    end.

%% Lower `h.vec.ref` into inline tag/subtag/bounds checks and `l.load`/`l.loadx` (skipping tag-5 checks
%% when `known-vec`, trapping `bounds` directly for known-nonneg constant OOB, and omitting cold
%% `rt_b_vec_ref` when unreachable).
xa_air_h2l_emit_vec_ref(VOp, IdxOp, IsI64Idx, KnownFixIdx, KnownVecNew, KnownVec, ConstK, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    HasConstK = (not (ConstK =:= nil orelse ConstK =:= [])),
    IdxKnown = case IsI64Idx of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case KnownFixIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasConstK end end,
    NoSblk = case case al_truthy(KnownVecNew) of true -> HasConstK; false -> nil end of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case al_truthy(KnownVec) of true -> case al_truthy(HasConstK) of true -> (ConstK =:= 0); false -> nil end; false -> nil end end,
    Brf = xa_air_h2l_fresh_blk(St),
    Fblk = al_car(Brf),
    Brs = case al_truthy(NoSblk) of
        true -> [nil | al_cdr(Brf)];
        false -> xa_air_h2l_fresh_blk(al_cdr(Brf))
    end,
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St1 = al_cdr(Brj),
    St4 = case al_truthy(KnownVecNew) of
        true -> case al_truthy(IdxKnown) of
            true -> St1;
            false ->
                Brl = xa_air_h2l_fresh_blk(St1),
                Lblk = al_car(Brl),
                Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], al_cdr(Brl)),
                Itr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir)], ['imm-i', 7]], al_cdr(Wir)),
                Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr)], ['imm-i', 0]], al_cdr(Itr)),
                S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), Lblk, nil, Sblk, nil, Src), al_cdr(Ifr)),
                xa_air_h2l_open_blk(Lblk, nil, nil, S0)
        end;
        false -> case al_truthy(KnownVec) of
            true -> Brl_1 = xa_air_h2l_fresh_blk(St1),
            Lblk_1 = al_car(Brl_1),
            Hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', -5]], al_cdr(Brl_1)),
            Subr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr)], ['imm-i', 248]], al_cdr(Hdrr)),
            Isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr)], ['imm-i', 104]], al_cdr(Subr)),
            S2 = case (al_truthy(HasConstK) andalso (ConstK =:= 0)) of
                true -> Br0 = xa_air_h2l_fresh_blk(al_cdr(Isr)),
                R0blk = al_car(Br0),
                S2a = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Lblk_1, nil, R0blk, nil, Src), al_cdr(Br0)),
                S2d = xa_air_h2l_open_blk(R0blk, nil, ["cold"], S2a),
                Er0 = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], VOp, ['imm-i', 3]], S2d),
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Er0)], Src), al_cdr(Er0));
                false -> case al_truthy(IdxKnown) of
                    true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Lblk_1, nil, Sblk, nil, Src), al_cdr(Isr));
                    false -> Brix = xa_air_h2l_fresh_blk(al_cdr(Isr)),
                    Ixblk = al_car(Brix),
                    S2a_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Ixblk, nil, Sblk, nil, Src), al_cdr(Brix)),
                    S2b = xa_air_h2l_open_blk(Ixblk, nil, nil, S2a_1),
                    Wir_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], S2b),
                    Itr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir_1)], ['imm-i', 7]], al_cdr(Wir_1)),
                    Ifr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr_1)], ['imm-i', 0]], al_cdr(Itr_1)),
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr_1), Lblk_1, nil, Sblk, nil, Src), al_cdr(Ifr_1))
                end
            end,
            xa_air_h2l_open_blk(Lblk_1, nil, nil, S2);
            false -> Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [VOp], St1),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
            Brh = xa_air_h2l_fresh_blk(al_cdr(I5r)),
            Hblk = al_car(Brh),
            Brl_2 = xa_air_h2l_fresh_blk(al_cdr(Brh)),
            Lblk_2 = al_car(Brl_2),
            S0_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I5r), Hblk, nil, Sblk, nil, Src), al_cdr(Brl_2)),
            S1 = xa_air_h2l_open_blk(Hblk, nil, nil, S0_1),
            Hdrr_1 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', -5]], S1),
            Subr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr_1)], ['imm-i', 248]], al_cdr(Hdrr_1)),
            Isr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 104]], al_cdr(Subr_1)),
            S2_1 = case (al_truthy(HasConstK) andalso (ConstK =:= 0)) of
                true -> Brr = xa_air_h2l_fresh_blk(al_cdr(Isr_1)),
                RchkBlk = al_car(Brr),
                Brr2 = xa_air_h2l_fresh_blk(al_cdr(Brr)),
                Rchk2Blk = al_car(Brr2),
                Br0_1 = xa_air_h2l_fresh_blk(al_cdr(Brr2)),
                R0blk_1 = al_car(Br0_1),
                S2a_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr_1), Lblk_2, nil, RchkBlk, nil, Src), al_cdr(Br0_1)),
                S2b_1 = xa_air_h2l_open_blk(RchkBlk, nil, nil, S2a_2),
                I120r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 120]], S2b_1),
                S2b2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I120r), R0blk_1, nil, Rchk2Blk, nil, Src), al_cdr(I120r)),
                S2b3 = xa_air_h2l_open_blk(Rchk2Blk, nil, nil, S2b2),
                I152r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr_1)], ['imm-i', 152]], S2b3),
                S2c = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I152r), R0blk_1, nil, Sblk, nil, Src), al_cdr(I152r)),
                S2d_1 = xa_air_h2l_open_blk(R0blk_1, nil, nil, S2c),
                Er0_1 = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], VOp, ['imm-i', 3]], S2d_1),
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Er0_1)], Src), al_cdr(Er0_1));
                false -> case al_truthy(IdxKnown) of
                    true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr_1), Lblk_2, nil, Sblk, nil, Src), al_cdr(Isr_1));
                    false -> Brix_1 = xa_air_h2l_fresh_blk(al_cdr(Isr_1)),
                    Ixblk_1 = al_car(Brix_1),
                    S2a_3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr_1), Ixblk_1, nil, Sblk, nil, Src), al_cdr(Brix_1)),
                    S2b_2 = xa_air_h2l_open_blk(Ixblk_1, nil, nil, S2a_3),
                    Wir_2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], S2b_2),
                    Itr_2 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir_2)], ['imm-i', 7]], al_cdr(Wir_2)),
                    Ifr_2 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr_2)], ['imm-i', 0]], al_cdr(Itr_2)),
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr_2), Lblk_2, nil, Sblk, nil, Src), al_cdr(Ifr_2))
                end
            end,
            xa_air_h2l_open_blk(Lblk_2, nil, nil, S2_1)
        end
    end,
    Uir = case al_truthy(HasConstK) of
        true -> [['imm-i', ConstK] | St4];
        false -> case al_truthy(IsI64Idx) of
            true -> [IdxOp | St4];
            false -> Wir_3 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], St4),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir_3)], ['imm-i', 3]], al_cdr(Wir_3)),
            [[var, al_car(Sr)] | al_cdr(Sr)]
        end
    end,
    UiOp = al_car(Uir),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', 3]], al_cdr(Uir)),
    Bndr = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
    St5 = case al_truthy(HasConstK) of
        true ->
            Brt = xa_air_h2l_ensure_type_trap_blk("bounds", Src, al_cdr(Bndr)),
            Tblk = al_car(Brt),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), Fblk, nil, Tblk, nil, Src), al_cdr(Brt)),
            xa_air_h2l_finish_local_trap_blk("bounds", Tblk, Src, _Th1);
        false -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), Fblk, nil, Sblk, nil, Src), al_cdr(Bndr))
    end,
    St6 = xa_air_h2l_open_blk(Fblk, nil, nil, St5),
    Er = case al_truthy(HasConstK) of
        true -> xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], VOp, ['imm-i', (11 + (8 * ConstK))]], St6);
        false -> xa_air_h2l_emit_fresh("val", "l.loadx", [['imm-type', "val"], VOp, UiOp, ['imm-i', 8], ['imm-i', 11]], St6)
    end,
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Er)], Src), al_cdr(Er)),
    St9 = case al_truthy(NoSblk) of
        true -> St7;
        false ->
            St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
            Boxr = case al_truthy(IsI64Idx) of
                true -> xa_air_h2l_box_i64_idx(IdxOp, St8);
                false -> [IdxOp | St8]
            end,
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_vec_ref"], VOp, al_car(Boxr)], al_cdr(Boxr)),
            xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr))
    end,
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St9).

%% Lower `h.str.len` into a direct offset-6 length load shifted to fixnum when known-string, or tag-2
%% check with cold `rt_b_string_length` fallback.
xa_air_h2l_emit_str_len(SOp, Dst, KnownStr, St) ->
    case al_truthy(KnownStr) of
        true ->
            Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], St),
            Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr)], ['imm-i', 3]], al_cdr(Lr)),
            xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr));
        false ->
            Src = xa_air_h2l_st_src(St),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [SOp], St),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 2]], al_cdr(Tgr)),
            Brf = xa_air_h2l_fresh_blk(al_cdr(I2r)),
            Fblk = al_car(Brf),
            Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Fblk, nil, Sblk, nil, Src), al_cdr(Brj)),
            St2 = xa_air_h2l_open_blk(Fblk, nil, nil, St1),
            Lr_1 = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], St2),
            Shr_1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Lr_1)], ['imm-i', 3]], al_cdr(Lr_1)),
            Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Shr_1)]], [["tag0", true]], al_cdr(Shr_1)),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St4 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St3),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_string_length"], SOp], St4),
            St5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St5)
    end.

%% Lower `h.str.byte` into inline tag-2/fixnum/bounds checks and byte `l.load`/`l.loadx` at offset 14,
%% with cold `rt_b_char_code_at` fallback.
xa_air_h2l_emit_str_byte(SOp, IdxOp, IsI64Idx, KnownStr, KnownFixIdx, ConstK, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    HasConstK = (not (ConstK =:= nil orelse ConstK =:= [])),
    IdxKnown = case IsI64Idx of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case KnownFixIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasConstK end end,
    Brf = xa_air_h2l_fresh_blk(St),
    Fblk = al_car(Brf),
    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St1 = al_cdr(Brj),
    St4 = case (al_truthy(KnownStr) andalso al_truthy(IdxKnown)) of
        true -> St1;
        false -> case al_truthy(KnownStr) of
            true -> Brl = xa_air_h2l_fresh_blk(St1),
            Lblk = al_car(Brl),
            Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], al_cdr(Brl)),
            Itr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir)], ['imm-i', 7]], al_cdr(Wir)),
            Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr)], ['imm-i', 0]], al_cdr(Itr)),
            S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), Lblk, nil, Sblk, nil, Src), al_cdr(Ifr)),
            xa_air_h2l_open_blk(Lblk, nil, nil, S0);
            false -> Brl_1 = xa_air_h2l_fresh_blk(St1),
            Lblk_1 = al_car(Brl_1),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [SOp], al_cdr(Brl_1)),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 2]], al_cdr(Tgr)),
            S0_1 = case al_truthy(IdxKnown) of
                true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Lblk_1, nil, Sblk, nil, Src), al_cdr(I2r));
                false ->
                    Brix = xa_air_h2l_fresh_blk(al_cdr(I2r)),
                    Ixblk = al_car(Brix),
                    S0a = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Ixblk, nil, Sblk, nil, Src), al_cdr(Brix)),
                    S0b = xa_air_h2l_open_blk(Ixblk, nil, nil, S0a),
                    Wir_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], S0b),
                    Itr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir_1)], ['imm-i', 7]], al_cdr(Wir_1)),
                    Ifr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr_1)], ['imm-i', 0]], al_cdr(Itr_1)),
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr_1), Lblk_1, nil, Sblk, nil, Src), al_cdr(Ifr_1))
            end,
            xa_air_h2l_open_blk(Lblk_1, nil, nil, S0_1)
        end
    end,
    Uir = case al_truthy(HasConstK) of
        true -> [['imm-i', ConstK] | St4];
        false -> case al_truthy(IsI64Idx) of
            true -> [IdxOp | St4];
            false -> Wir_2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], St4),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir_2)], ['imm-i', 3]], al_cdr(Wir_2)),
            [[var, al_car(Sr)] | al_cdr(Sr)]
        end
    end,
    UiOp = al_car(Uir),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], al_cdr(Uir)),
    Bndr = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
    St5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), Fblk, nil, Sblk, nil, Src), al_cdr(Bndr)),
    St6 = xa_air_h2l_open_blk(Fblk, nil, nil, St5),
    B8r = case al_truthy(HasConstK) of
        true -> xa_air_h2l_emit_fresh("i8", "l.load", [['imm-type', "i8"], SOp, ['imm-i', (14 + ConstK)]], St6);
        false -> xa_air_h2l_emit_fresh("i8", "l.loadx", [['imm-type', "i8"], SOp, UiOp, ['imm-i', 1], ['imm-i', 14]], St6)
    end,
    Zr = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(B8r)]], al_cdr(B8r)),
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr)], ['imm-i', 3]], al_cdr(Zr)),
    Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr)),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
    St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
    Boxr = case al_truthy(IsI64Idx) of
        true -> xa_air_h2l_box_i64_idx(IdxOp, St8);
        false -> [IdxOp | St8]
    end,
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_char_code_at"], SOp, al_car(Boxr)], al_cdr(Boxr)),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St9).

%% Tagged bits of an `h.const` fixnum or nil operand, or nil: `equal` against such a value is word identity, since
%% rt_equal_bool treats equal words as equal for these kinds and differing words (any tag) as unequal.
xa_air_h2l_eqv_imm_bits(Opnd, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            C = xa_air_h2l_const_fixnum(Opnd, Valtbl, Blocks),
            case (is_list(C) andalso C =/= []) of
                true -> (al_cdr(C) * 8);
                false ->
                    Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
                    case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_str(al_nth(5, Ve)) =:= "h.const")) orelse (not is_number(al_nth(3, Ve))) orelse (not is_number(al_nth(4, Ve))) orelse (al_nth(3, Ve) < 0) orelse (al_nth(4, Ve) < 0)) of
                        true -> nil;
                        false ->
                            Iargs = xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve))),
                            case ((is_list(Iargs) andalso Iargs =/= []) andalso (xa_air_v_op_tag(al_car(Iargs)) =:= 'imm-nil')) of
                                true -> 7;
                                false -> nil
                            end
                    end
            end
    end.

%% The payload of a short ASCII string constant operand (a var defined by `h.const` of string data kept in the
%% data-kind map, see xa-air-h2l-build-data-kinds), or nil.
xa_air_h2l_short_str_const(Opnd, Valtbl, Blocks, Dkmap) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
            case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_str(al_nth(5, Ve)) =:= "h.const")) orelse (not is_number(al_nth(3, Ve))) orelse (not is_number(al_nth(4, Ve))) orelse (al_nth(3, Ve) < 0) orelse (al_nth(4, Ve) < 0)) of
                true -> nil;
                false ->
                    Inst = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve)),
                    Iargs = xa_air_inst_args(Inst),
                    S = case ((is_list(Iargs) andalso Iargs =/= []) andalso (xa_air_v_op_tag(al_car(Iargs)) =:= 'imm-data')) of
                        true -> xa_sb_get_val(("$s:" ++ al_str(xa_air_v_op_arg1(al_car(Iargs)))), Dkmap);
                        false -> nil
                    end,
                    case (is_list(S) andalso al_truthy(xa_air_h2l_ascii_p(S, 0, al_len(S)))) of
                        true -> S;
                        false -> nil
                    end
            end
    end.

%% True when every byte of `s` from index `i` is 7-bit ASCII.
xa_air_h2l_ascii_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) >= 128) of
            true -> nil;
            false -> xa_air_h2l_ascii_p(S, al_wrap((I + 1)), N)
        end
    end.

%% Little-endian word of the bytes of `s` from `off` (at most 8, fewer at the end; `mul` = 256^k); ASCII keeps it
%% below 2^63.
xa_air_h2l_str_word(S, Off, K, N, Mul, Acc) ->
    case ((K >= 8) orelse (al_wrap((Off + K)) >= N)) of
        true -> Acc;
        false -> xa_air_h2l_str_word(S, Off, al_wrap((K + 1)), N, (Mul * 256), (Acc + (al_at(S, al_wrap((Off + K))) * Mul)))
    end.

%% Lower `(equal x "lit")` (short ASCII literal) inline as rt_equal_bool's string case: tag 2, equal length, equal data
%% words (last one masked); each failing check passes its false condition to the join. No allocation or call.
xa_air_h2l_emit_equal_str(XOp, S, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Brj = xa_air_h2l_fresh_blk(St),
    Jblk = al_car(Brj),
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Brj)),
    Tr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
    Cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tr)], ['imm-i', 2]], al_cdr(Tr)),
    Brl = xa_air_h2l_fresh_blk(al_cdr(Cr)),
    St1 = begin
        _Th1 = al_cdr(Brl),
        _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Cr), al_car(Brl), nil, Jblk, [al_car(Cr)], Src), _Th1),
        xa_air_h2l_open_blk(al_car(Brl), nil, nil, _Th2)
    end,
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 6]], St1),
    N = al_len(S),
    Er = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Lr)], ['imm-i', N]], al_cdr(Lr)),
    St2 = xa_air_h2l_equal_str_words(XOp, S, 0, N, al_car(Er), Jblk, Src, al_cdr(Er)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "b1", nil]], nil, St2).

%% Emit the word compares of xa-air-h2l-emit-equal-str from byte `off`; `cv` is the previous check's condition.
xa_air_h2l_equal_str_words(XOp, S, Off, N, Cv, Jblk, Src, St) ->
    case (Off >= N) of
        true -> xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [Cv], Src), St);
        false ->
            Brw = xa_air_h2l_fresh_blk(St),
            St1 = begin
                _Th1 = al_cdr(Brw),
                _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(Cv, al_car(Brw), nil, Jblk, [Cv], Src), _Th1),
                xa_air_h2l_open_blk(al_car(Brw), nil, nil, _Th2)
            end,
            Rem = al_wrap((N - Off)),
            Wr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', al_wrap((14 + Off))]], St1),
            Mr = case (Rem >= 8) of
                true -> Wr;
                false -> xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', al_wrap((al_wrap((1 bsl al_wrap((8 * Rem)))) - 1))]], al_cdr(Wr))
            end,
            Er = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Mr)], ['imm-i', xa_air_h2l_str_word(S, Off, 0, N, 1, 0)]], al_cdr(Mr)),
            xa_air_h2l_equal_str_words(XOp, S, al_wrap((Off + 8)), N, al_car(Er), Jblk, Src, al_cdr(Er))
    end.

%% Lower `bytes-skip-ws` inline for token boundaries (byte at idx > 32 -> idx; one space then > 32 -> idx + 1); every
%% other case takes a cold `rt_b_bytes_skip_ws` call, so results and errors are unchanged.
xa_air_h2l_emit_skip_ws(SOp, IOp, KnownStr, KnownFix, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    INm = xa_air_v_op_arg1(IOp),
    Brs = xa_air_h2l_fresh_blk(St),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St1 = case al_truthy(KnownStr) of
        true -> al_cdr(Brj);
        false ->
            Brn = xa_air_h2l_fresh_blk(al_cdr(Brj)),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [SOp], al_cdr(Brn)),
            Tr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            Cr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tr)], ['imm-i', 2]], al_cdr(Tr)),
            _Th1 = al_cdr(Cr),
            _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Cr), al_car(Brn), nil, Sblk, nil, Src), _Th1),
            xa_air_h2l_open_blk(al_car(Brn), nil, nil, _Th2)
    end,
    Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IOp], St1),
    WiOp = [var, al_car(Wir)],
    St2 = case al_truthy(KnownFix) of
        true -> al_cdr(Wir);
        false ->
            Brn_1 = xa_air_h2l_fresh_blk(al_cdr(Wir)),
            Tr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [WiOp, ['imm-i', 7]], al_cdr(Brn_1)),
            Cr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tr_1)], ['imm-i', 0]], al_cdr(Tr_1)),
            _Th1_1 = al_cdr(Cr_1),
            _Th2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Cr_1), al_car(Brn_1), nil, Sblk, nil, Src), _Th1_1),
            xa_air_h2l_open_blk(al_car(Brn_1), nil, nil, _Th2_1)
    end,
    Posr = xa_air_h2l_emit_fresh("i64", "l.sar", [WiOp, ['imm-i', 3]], St2),
    PosOp = [var, al_car(Posr)],
    Lenr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], al_cdr(Posr)),
    LenOp = [var, al_car(Lenr)],
    In0r = xa_air_h2l_emit_fresh("b1", "l.ult", [PosOp, LenOp], al_cdr(Lenr)),
    Br0 = xa_air_h2l_fresh_blk(al_cdr(In0r)),
    B0blk = al_car(Br0),
    St3 = begin
        _Th1_2 = al_cdr(Br0),
        _Th2_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(In0r), B0blk, nil, Sblk, nil, Src), _Th1_2),
        xa_air_h2l_open_blk(B0blk, nil, nil, _Th2_2)
    end,
    C0r = xa_air_h2l_emit_fresh("i8", "l.loadx", [['imm-type', "i8"], SOp, PosOp, ['imm-i', 1], ['imm-i', 14]], St3),
    Z0r = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(C0r)]], al_cdr(C0r)),
    Z0Op = [var, al_car(Z0r)],
    G0r = xa_air_h2l_emit_fresh("b1", "l.gt", [Z0Op, ['imm-i', 32]], al_cdr(Z0r)),
    Brsp = xa_air_h2l_fresh_blk(al_cdr(G0r)),
    Spblk = al_car(Brsp),
    St4 = begin
        _Th1_3 = al_cdr(Brsp),
        _Th2_3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(G0r), Jblk, [INm], Spblk, nil, Src), _Th1_3),
        xa_air_h2l_open_blk(Spblk, nil, nil, _Th2_3)
    end,
    E0r = xa_air_h2l_emit_fresh("b1", "l.eq", [Z0Op, ['imm-i', 32]], St4),
    Brn1 = xa_air_h2l_fresh_blk(al_cdr(E0r)),
    N1blk = al_car(Brn1),
    St5 = begin
        _Th1_4 = al_cdr(Brn1),
        _Th2_4 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(E0r), N1blk, nil, Sblk, nil, Src), _Th1_4),
        xa_air_h2l_open_blk(N1blk, nil, nil, _Th2_4)
    end,
    P1r = xa_air_h2l_emit_fresh("i64", "l.add", [PosOp, ['imm-i', 1]], St5),
    P1Op = [var, al_car(P1r)],
    In1r = xa_air_h2l_emit_fresh("b1", "l.ult", [P1Op, LenOp], al_cdr(P1r)),
    Br1 = xa_air_h2l_fresh_blk(al_cdr(In1r)),
    B1blk = al_car(Br1),
    St6 = begin
        _Th1_5 = al_cdr(Br1),
        _Th2_5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(In1r), B1blk, nil, Sblk, nil, Src), _Th1_5),
        xa_air_h2l_open_blk(B1blk, nil, nil, _Th2_5)
    end,
    C1r = xa_air_h2l_emit_fresh("i8", "l.loadx", [['imm-type', "i8"], SOp, P1Op, ['imm-i', 1], ['imm-i', 14]], St6),
    Z1r = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(C1r)]], al_cdr(C1r)),
    G1r = xa_air_h2l_emit_fresh("b1", "l.gt", [[var, al_car(Z1r)], ['imm-i', 32]], al_cdr(Z1r)),
    Bra = xa_air_h2l_fresh_blk(al_cdr(G1r)),
    Ablk = al_car(Bra),
    St7 = begin
        _Th1_6 = al_cdr(Bra),
        _Th2_6 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(G1r), Ablk, nil, Sblk, nil, Src), _Th1_6),
        xa_air_h2l_open_blk(Ablk, nil, nil, _Th2_6)
    end,
    W8r = xa_air_h2l_emit_fresh("i64", "l.add", [WiOp, ['imm-i', 8]], St7),
    Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, al_car(W8r)]], [["tag0", true]], al_cdr(W8r)),
    St8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
    St9 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St8),
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_bytes_skip_ws"], SOp, IOp], St9),
    St10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St10).

%% Inline 1-level HAMT root lookup for h.map.get when map kind is known
xa_air_h2l_emit_map_get(MOp, KOp, KnownSym, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Bre = xa_air_h2l_fresh_blk(St),
    Eblk = al_car(Bre),
    Brh = xa_air_h2l_fresh_blk(al_cdr(Bre)),
    Hblk = al_car(Brh),
    Brm = xa_air_h2l_fresh_blk(al_cdr(Brh)),
    Mblk = al_car(Brm),
    Brsl = xa_air_h2l_fresh_blk(al_cdr(Brm)),
    Slotblk = al_car(Brsl),
    Brp = xa_air_h2l_fresh_blk(al_cdr(Brsl)),
    Pairblk = al_car(Brp),
    Brv = xa_air_h2l_fresh_blk(al_cdr(Brp)),
    Valblk = al_car(Brv),
    Brss = xa_air_h2l_fresh_blk(al_cdr(Brv)),
    SblkSym = al_car(Brss),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brss)),
    Jblk = al_car(Brj),
    Rootr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], MOp, ['imm-i', 11]], al_cdr(Brj)),
    Root = al_car(Rootr),
    Rwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[var, Root]], al_cdr(Rootr)),
    Ier = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Rwr)], ['imm-i', 7]], al_cdr(Rwr)),
    St1 = case al_truthy(KnownSym) of
        true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ier), Eblk, nil, Hblk, nil, Src), al_cdr(Ier));
        false ->
            Brc = xa_air_h2l_fresh_blk(al_cdr(Ier)),
            Cblk = al_car(Brc),
            Brsr = xa_air_h2l_fresh_blk(al_cdr(Brc)),
            SblkRaw = al_car(Brsr),
            S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ier), Eblk, nil, Cblk, nil, Src), al_cdr(Brsr)),
            S1 = xa_air_h2l_open_blk(Cblk, nil, nil, S0),
            Kwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [KOp], S1),
            Ktgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Kwr)], ['imm-i', 7]], al_cdr(Kwr)),
            Isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Ktgr)], ['imm-i', 3]], al_cdr(Ktgr)),
            S2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Hblk, nil, SblkRaw, nil, Src), al_cdr(Isr)),
            S3 = xa_air_h2l_open_blk(SblkRaw, nil, ["cold"], S2),
            Rvr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_map_get_raw"], MOp, KOp], S3),
            xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Rvr)], Src), al_cdr(Rvr))
    end,
    St2 = xa_air_h2l_open_blk(Hblk, nil, nil, St1),
    Hr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], KOp, ['imm-i', 13]], St2),
    Bmr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], [var, Root], ['imm-i', 3]], al_cdr(Hr)),
    Colr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Bmr)], ['imm-i', 4294967296]], al_cdr(Bmr)),
    Ncr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Colr)], ['imm-i', 0]], al_cdr(Colr)),
    St3 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ncr), Mblk, nil, SblkSym, nil, Src), al_cdr(Ncr)),
    St4 = xa_air_h2l_open_blk(Mblk, nil, nil, St3),
    Idx5r = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hr)], ['imm-i', 31]], St4),
    Bitr = xa_air_h2l_emit_fresh("i64", "l.shl", [['imm-i', 1], [var, al_car(Idx5r)]], al_cdr(Idx5r)),
    Presr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Bmr)], [var, al_car(Bitr)]], al_cdr(Bitr)),
    Hasr = xa_air_h2l_emit_fresh("b1", "l.ne", [[var, al_car(Presr)], ['imm-i', 0]], al_cdr(Presr)),
    St5 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Hasr), Slotblk, nil, Eblk, nil, Src), al_cdr(Hasr)),
    St6 = xa_air_h2l_open_blk(Slotblk, nil, nil, St5),
    Maskr = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Bitr)], ['imm-i', 1]], St6),
    Maskedr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Bmr)], [var, al_car(Maskr)]], al_cdr(Maskr)),
    Slotr = xa_air_h2l_emit_fresh("i64", "l.popcnt", [[var, al_car(Maskedr)]], al_cdr(Maskedr)),
    Entr = xa_air_h2l_emit_fresh("val", "l.loadx", [['imm-type', "val"], [var, Root], [var, al_car(Slotr)], ['imm-i', 8], ['imm-i', 11]], al_cdr(Slotr)),
    Ewr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[var, al_car(Entr)]], al_cdr(Entr)),
    Etgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Ewr)], ['imm-i', 7]], al_cdr(Ewr)),
    Ispr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Etgr)], ['imm-i', 1]], al_cdr(Etgr)),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ispr), Pairblk, nil, SblkSym, nil, Src), al_cdr(Ispr)),
    St8 = xa_air_h2l_open_blk(Pairblk, nil, nil, St7),
    Ekr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], [var, al_car(Entr)], ['imm-i', 7]], St8),
    Ekwr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[var, al_car(Ekr)]], al_cdr(Ekr)),
    Kwr2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [KOp], al_cdr(Ekwr)),
    Kmr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Ekwr)], [var, al_car(Kwr2)]], al_cdr(Kwr2)),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Kmr), Valblk, nil, Eblk, nil, Src), al_cdr(Kmr)),
    St10 = xa_air_h2l_open_blk(Valblk, nil, nil, St9),
    Vr = xa_air_h2l_emit_fresh("val", "l.load", [['imm-type', "val"], [var, al_car(Entr)], ['imm-i', 15]], St10),
    St11 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Vr)], Src), al_cdr(Vr)),
    St12 = xa_air_h2l_open_blk(Eblk, nil, nil, St11),
    Nilr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], St12),
    St13 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Nilr)], Src), al_cdr(Nilr)),
    St14 = xa_air_h2l_open_blk(SblkSym, nil, ["cold"], St13),
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_map_get_sym_raw"], MOp, KOp], St14),
    St15 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St15).

%% Inline f64 math, comparisons & box/unbox
%% Map binary f64 runtime builtin names (`rt_b_f64_{add,sub,mul,div}`) to their AIR-L floating-point opcodes.
xa_air_h2l_f64_bin_lop(Rtn) ->
    case (Rtn =:= "rt_b_f64_add") of
        true -> "l.fadd";
        false -> case (Rtn =:= "rt_b_f64_sub") of
            true -> "l.fsub";
            false -> case (Rtn =:= "rt_b_f64_mul") of
                true -> "l.fmul";
                false -> case (Rtn =:= "rt_b_f64_div") of
                    true -> "l.fdiv";
                    false -> nil
                end
            end
        end
    end.

%% Map f64 comparison runtime builtin names (`rt_b_f64_{lt,gt,eq}`) to ordered `l.fcmp` predicates
%% (`olt`/`ogt`/`oeq`).
xa_air_h2l_f64_cmp_pred(Rtn) ->
    case (Rtn =:= "rt_b_f64_lt") of
        true -> "olt";
        false -> case (Rtn =:= "rt_b_f64_gt") of
            true -> "ogt";
            false -> case (Rtn =:= "rt_b_f64_eq") of
                true -> "oeq";
                false -> nil
            end
        end
    end.

%% Look up whether a boxed `val` operand has an already-live unboxed `f64` SSA register in the current
%% block's `f64-unbox-map`.
xa_air_h2l_lookup_unboxed_f64(XOp, St) ->
    case (xa_air_v_op_tag(XOp) =:= var) of
        true -> xa_sb_get_val(xa_air_v_op_arg1(XOp), xa_air_h2l_st_f64map(St));
        false -> nil
    end.

%% Obtain an unboxed `f64` SSA value by reusing `f64-unbox-map`, directly loading offset 3 if known-f64,
%% or checking tag 5 / subtag 216 before loading.
xa_air_h2l_unbox_f64_chk(XOp, KnownF64, FailBlk, Src, St) ->
    Uv = xa_air_h2l_lookup_unboxed_f64(XOp, St),
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> [Uv | St];
        false -> case al_truthy(KnownF64) of
            true -> xa_air_h2l_emit_fresh("f64", "l.load", [['imm-type', "f64"], XOp, ['imm-i', 3]], St);
            false -> Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I5r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 5]], al_cdr(Tgr)),
            Brh = xa_air_h2l_fresh_blk(al_cdr(I5r)),
            Hblk = al_car(Brh),
            Bro = xa_air_h2l_fresh_blk(al_cdr(Brh)),
            Oblk = al_car(Bro),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I5r), Hblk, nil, FailBlk, nil, Src), al_cdr(Bro)),
            St2 = xa_air_h2l_open_blk(Hblk, nil, nil, St1),
            Hdrr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', -5]], St2),
            Subr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Hdrr)], ['imm-i', 248]], al_cdr(Hdrr)),
            Isr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Subr)], ['imm-i', 216]], al_cdr(Subr)),
            _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Isr), Oblk, nil, FailBlk, nil, Src), al_cdr(Isr)),
            _Th2 = xa_air_h2l_open_blk(Oblk, nil, nil, _Th1),
            xa_air_h2l_emit_fresh("f64", "l.load", [['imm-type', "f64"], XOp, ['imm-i', 3]], _Th2)
        end
    end.

%% Box an `f64` SSA value into a 16-byte tag-5/header-4312 heap object, recording it in `f64-unbox-map`
%% and skipping allocation when in `elide-box-set`.
xa_air_h2l_box_f64_to(Fvar, Dst, Facts, Attrs, St) ->
    case (Dst =:= nil orelse Dst =:= []) of
        true ->
            Pr = xa_air_h2l_emit_fresh("ptr", "l.alloc", [['imm-i', 16], ['imm-i', 4312]], St),
            P = al_car(Pr),
            St1 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "f64"], [var, P], ['imm-i', 8], [var, Fvar]], nil, al_cdr(Pr)),
            xa_air_h2l_emit_fresh("val", "l.tag", [[var, P], ['imm-i', 5]], St1);
        false ->
            StRec = xa_air_h2l_st_set_f64map(St, xa_sb_put(Dst, Fvar, xa_air_h2l_st_f64map(St))),
            case al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elidebox(StRec))) of
                true -> [Dst | StRec];
                false ->
                    Pr_1 = xa_air_h2l_emit_fresh("ptr", "l.alloc", [['imm-i', 16], ['imm-i', 4312]], StRec),
                    P_1 = al_car(Pr_1),
                    St1_1 = xa_air_h2l_emit(nil, "l.store", [['imm-type', "f64"], [var, P_1], ['imm-i', 8], [var, Fvar]], nil, al_cdr(Pr_1)),
                    [Dst | xa_air_h2l_emit_facts([[Dst, "val"]], "l.tag", [[var, P_1], ['imm-i', 5]], Facts, Attrs, St1_1)]
            end
    end.

%% Lower `(f64 x)` on a known fixnum via `l.cvt.f64.i64` followed by (potentially elided) f64 boxing.
xa_air_h2l_emit_f64_from_fix(XOp, AConst, Dst, Facts, Attrs, St) ->
    Fr = case (not (AConst =:= nil orelse AConst =:= [])) of
        true -> xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [['imm-i', al_cdr(AConst)]], St);
        false ->
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[var, al_car(Sr)]], al_cdr(Sr))
    end,
    al_cdr(xa_air_h2l_box_f64_to(al_car(Fr), Dst, Facts, Attrs, al_cdr(Fr))).

%% Lower an elided-box `(f64 x)` on a dynamic value directly into an unboxed `f64` join value (inline
%% fixnum convert or cold `rt_b_f64` + unbox).
xa_air_h2l_emit_f64_dyn_unboxed(NumOp, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [NumOp], St),
    W = al_car(Wr),
    Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, W], ['imm-i', 7]], al_cdr(Wr)),
    Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 0]], al_cdr(Tgr)),
    Brf = xa_air_h2l_fresh_blk(al_cdr(Ifr)),
    Fblk = al_car(Brf),
    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    Fvr = xa_air_h2l_fresh_val(al_cdr(Brj)),
    FRes = al_car(Fvr),
    St1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), Fblk, nil, Sblk, nil, Src), al_cdr(Fvr)),
    St2 = xa_air_h2l_open_blk(Fblk, nil, nil, St1),
    Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, W], ['imm-i', 3]], St2),
    Cvr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[var, al_car(Sr)]], al_cdr(Sr)),
    St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Cvr)], Src), al_cdr(Cvr)),
    St4 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St3),
    Bvr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_f64"], NumOp], St4),
    Uvr = xa_air_h2l_emit_fresh("f64", "call.rt", [['imm-sym', "rt_f64_unbox"], [var, al_car(Bvr)]], al_cdr(Bvr)),
    St5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Uvr)], Src), al_cdr(Uvr)),
    St6 = xa_air_h2l_open_blk(Jblk, [[FRes, "f64", nil]], nil, St5),
    xa_air_h2l_st_set_f64map(St6, xa_sb_put(Dst, FRes, xa_air_h2l_st_f64map(St6))).

%% Lower `rt_b_f64_{add,sub,mul,div}` into inline unbox + `l.fadd/fsub/fmul/fdiv` + box (eliding
%% guards/boxing when proven safe), with cold runtime fallback.
xa_air_h2l_emit_f64_bin(Lop, Rtn, AOp, BOp, Ka, Kb, Dst, Facts, Attrs, St) ->
    Ka1 = case Ka of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not al_null(xa_air_h2l_lookup_unboxed_f64(AOp, St))) end,
    Kb1 = case Kb of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (not al_null(xa_air_h2l_lookup_unboxed_f64(BOp, St))) end,
    case (al_truthy(Ka1) andalso al_truthy(Kb1)) of
        true ->
            Src = xa_air_h2l_st_src(St),
            Ar = xa_air_h2l_unbox_f64_chk(AOp, true, nil, Src, St),
            Br = xa_air_h2l_unbox_f64_chk(BOp, true, nil, Src, al_cdr(Ar)),
            Vr = xa_air_h2l_emit_fresh("f64", Lop, [[var, al_car(Ar)], [var, al_car(Br)]], al_cdr(Br)),
            al_cdr(xa_air_h2l_box_f64_to(al_car(Vr), Dst, Facts, Attrs, al_cdr(Vr)));
        false ->
            Src_1 = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Ar_1 = xa_air_h2l_unbox_f64_chk(AOp, Ka1, Sblk, Src_1, al_cdr(Brj)),
            Br_1 = xa_air_h2l_unbox_f64_chk(BOp, Kb1, Sblk, Src_1, al_cdr(Ar_1)),
            Vr_1 = xa_air_h2l_emit_fresh("f64", Lop, [[var, al_car(Ar_1)], [var, al_car(Br_1)]], al_cdr(Br_1)),
            Bxr = xa_air_h2l_box_f64_to(al_car(Vr_1), nil, nil, nil, al_cdr(Vr_1)),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Bxr)], Src_1), al_cdr(Bxr)),
            St2 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St1),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], AOp, BOp], St2),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src_1), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St3)
    end.

%% Lower `rt_b_f64_sqrt` into inline unbox + `l.fsqrt` + box, falling back to the runtime call if the
%% operand is not known f64.
xa_air_h2l_emit_f64_sqrt(AOp, Ka, Dst, Facts, Attrs, St) ->
    Ka1 = case Ka of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not al_null(xa_air_h2l_lookup_unboxed_f64(AOp, St))) end,
    case al_truthy(Ka1) of
        true ->
            Ar = xa_air_h2l_unbox_f64_chk(AOp, true, nil, xa_air_h2l_st_src(St), St),
            Vr = xa_air_h2l_emit_fresh("f64", "l.fsqrt", [[var, al_car(Ar)]], al_cdr(Ar)),
            al_cdr(xa_air_h2l_box_f64_to(al_car(Vr), Dst, Facts, Attrs, al_cdr(Vr)));
        false ->
            Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Ar_1 = xa_air_h2l_unbox_f64_chk(AOp, nil, Sblk, Src, al_cdr(Brj)),
            Vr_1 = xa_air_h2l_emit_fresh("f64", "l.fsqrt", [[var, al_car(Ar_1)]], al_cdr(Ar_1)),
            Bxr = xa_air_h2l_box_f64_to(al_car(Vr_1), nil, nil, nil, al_cdr(Vr_1)),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Bxr)], Src), al_cdr(Bxr)),
            St2 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St1),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_f64_sqrt"], AOp], St2),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St3)
    end.

%% Lower `rt_b_f64_{lt,gt,eq}` into inline unbox + `l.fcmp` + `l.select` of `t`/`nil`, with cold runtime
%% fallback on non-f64 inputs.
xa_air_h2l_emit_f64_cmp(Pred, Rtn, AOp, BOp, Ka, Kb, Dst, St) ->
    Ka1 = case Ka of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not al_null(xa_air_h2l_lookup_unboxed_f64(AOp, St))) end,
    Kb1 = case Kb of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (not al_null(xa_air_h2l_lookup_unboxed_f64(BOp, St))) end,
    case (al_truthy(Ka1) andalso al_truthy(Kb1)) of
        true ->
            Src = xa_air_h2l_st_src(St),
            Ar = xa_air_h2l_unbox_f64_chk(AOp, true, nil, Src, St),
            Br = xa_air_h2l_unbox_f64_chk(BOp, true, nil, Src, al_cdr(Ar)),
            Cr = xa_air_h2l_emit_fresh("b1", "l.fcmp", [['imm-sym', Pred], [var, al_car(Ar)], [var, al_car(Br)]], al_cdr(Br)),
            Tvr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-t']], al_cdr(Cr)),
            Nvr = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], al_cdr(Tvr)),
            xa_air_h2l_emit_dst(Dst, "val", "l.select", [[var, al_car(Cr)], [var, al_car(Tvr)], [var, al_car(Nvr)]], nil, al_cdr(Nvr));
        false ->
            Src_1 = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Ar_1 = xa_air_h2l_unbox_f64_chk(AOp, Ka1, Sblk, Src_1, al_cdr(Brj)),
            Br_1 = xa_air_h2l_unbox_f64_chk(BOp, Kb1, Sblk, Src_1, al_cdr(Ar_1)),
            Cr_1 = xa_air_h2l_emit_fresh("b1", "l.fcmp", [['imm-sym', Pred], [var, al_car(Ar_1)], [var, al_car(Br_1)]], al_cdr(Br_1)),
            Tvr_1 = xa_air_h2l_emit_fresh("val", "h.const", [['imm-t']], al_cdr(Cr_1)),
            Nvr_1 = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], al_cdr(Tvr_1)),
            Selr = xa_air_h2l_emit_fresh("val", "l.select", [[var, al_car(Cr_1)], [var, al_car(Tvr_1)], [var, al_car(Nvr_1)]], al_cdr(Nvr_1)),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Selr)], Src_1), al_cdr(Selr)),
            St2 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St1),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], AOp, BOp], St2),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src_1), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St3)
    end.

%% Lower `h.f64.unbox` by forwarding a cached unboxed `f64`, loading offset 3 for known f64, or guarding
%% with cold `rt_f64_unbox` fallback.
xa_air_h2l_emit_f64_unbox(XOp, KnownF64, Dst, St) ->
    Uv = xa_air_h2l_lookup_unboxed_f64(XOp, St),
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> xa_air_h2l_emit_dst(Dst, "f64", "l.fsub", [[var, Uv], ['imm-f', "0.0"]], nil, St);
        false -> case al_truthy(KnownF64) of
            true -> xa_air_h2l_emit_dst(Dst, "f64", "l.load", [['imm-type', "f64"], XOp, ['imm-i', 3]], nil, St);
            false -> Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Fr = xa_air_h2l_unbox_f64_chk(XOp, nil, Sblk, Src, al_cdr(Brj)),
            St1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fr)], Src), al_cdr(Fr)),
            St2 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St1),
            Svr = xa_air_h2l_emit_fresh("f64", "call.rt", [['imm-sym', "rt_f64_unbox"], XOp], St2),
            St3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "f64", nil]], nil, St3)
        end
    end.

%% Re-box an `i64` index operand back to `val` before lowering container ops (`h.vec.ref`/`set`,
%% `h.str.byte`) to runtime fallback calls.
xa_air_h2l_box_i64_idx_op(Op, Args, Valtbl, St) ->
    case (((Op =:= "h.vec.ref") orelse (Op =:= "h.vec.set") orelse (Op =:= "h.vec.set.reuse") orelse (Op =:= "h.str.byte")) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "i64")) of
        true ->
            Br = xa_air_h2l_box_i64_idx(al_nth(1, Args), St),
            Vop = al_car(Br),
            Nargs = case al_pairp(al_cdr(al_cdr(Args))) of
                true -> [al_nth(0, Args) | [Vop | al_cdr(al_cdr(Args))]];
                false -> [al_nth(0, Args), Vop]
            end,
            [Nargs | al_cdr(Br)];
        false -> [Args | St]
    end.

%% Ensure FBIP in-place reuse ops (`*.reuse`) retain a `("reuse" t)` attribute when lowered to `call.rt`.
xa_air_h2l_reuse_attrs(Op, Attrs) ->
    case (((Op =:= "h.vec.set.reuse") orelse (Op =:= "h.map.put.reuse") orelse (Op =:= "h.rev.reuse")) andalso al_null(xa_air_v_get_attr(Attrs, "reuse")) andalso (not al_truthy(xa_air_v_in_list_p("reuse", Attrs)))) of
        true -> [["reuse", true] | Attrs];
        false -> Attrs
    end.

%% Extract a compile-time non-negative index within `[0, max-k]` from an `i64` immediate or constant
%% fixnum for direct-offset loads.
xa_air_h2l_const_nonneg_idx(IdxOp, IsI64, BConst, MaxK) ->
    case al_truthy(IsI64) of
        true -> case (xa_air_v_op_tag(IdxOp) =:= 'imm-i') of
            true ->
                K = xa_air_v_op_arg1(IdxOp),
                case (is_number(K) andalso (not is_float(K)) andalso (K >= 0) andalso (K =< MaxK)) of
                    true -> K;
                    false -> nil
                end;
            false -> nil
        end;
        false -> case ((not (BConst =:= nil orelse BConst =:= [])) andalso (al_cdr(BConst) >= 0) andalso (al_cdr(BConst) =< MaxK)) of
            true -> al_cdr(BConst);
            false -> nil
        end
    end.

%% Lower `rt_b_f64_to_str` to `rt_f64_to_str_raw` when the input is an unboxed/known f64 or known fixnum,
%% avoiding intermediate boxing.
xa_air_h2l_emit_f64_to_str(Ins, Args, OrigArgs, Dsts, Facts, Attrs, Kmap, Kfix1, BConst, Src, St) ->
    A0 = al_nth(1, Args),
    Oa0 = case ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_pairp(al_cdr(OrigArgs))) of
        true -> al_nth(1, OrigArgs);
        false -> A0
    end,
    Uv = xa_air_h2l_lookup_unboxed_f64(A0, St),
    Kf = case xa_air_h2l_op_is_kind_p(Oa0, Kmap, "f64") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_air_h2l_op_is_kind_p(A0, Kmap, "f64") end,
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> xa_air_h2l_emit_facts(Dsts, "call.rt", [['imm-sym', "rt_f64_to_str_raw"], [var, Uv]], Facts, Attrs, St);
        false -> case al_truthy(Kf) of
            true -> Fr = xa_air_h2l_emit_fresh("f64", "l.load", [['imm-type', "f64"], A0, ['imm-i', 3]], St),
            xa_air_h2l_emit_facts(Dsts, "call.rt", [['imm-sym', "rt_f64_to_str_raw"], [var, al_car(Fr)]], Facts, Attrs, al_cdr(Fr));
            false -> case al_truthy(Kfix1) of
                true -> Fr_1 = case (not (BConst =:= nil orelse BConst =:= [])) of
                    true -> xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [['imm-i', al_cdr(BConst)]], St);
                    false ->
                        Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [A0], St),
                        Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
                        xa_air_h2l_emit_fresh("f64", "l.cvt.f64.i64", [[var, al_car(Sr)]], al_cdr(Sr))
                end,
                xa_air_h2l_emit_facts(Dsts, "call.rt", [['imm-sym', "rt_f64_to_str_raw"], [var, al_car(Fr_1)]], Facts, Attrs, al_cdr(Fr_1));
                false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St)
            end
        end
    end.

%% Dispatch one AIR-H instruction -> AIR-L, fast-pathing pass-through (`l.*`, `h.const`, `call`, `call.clo`)
%% and simple H-ops before computing arithmetic/kind/constant metadata needed only by numeric/indexing ops.
xa_air_h2l_inst(Ins, Valtbl, Blocks, St) ->
    Op0 = xa_air_inst_op(Ins),
    Op = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    Dsts = xa_air_inst_dsts(Ins),
    Subst = xa_air_h2l_st_subst(St),
    OrigArgs = xa_air_inst_args(Ins),
    Args = case (al_len(Subst) =:= 0) of
        true -> OrigArgs;
        false -> xa_air_h2l_subst_ops(OrigArgs, Subst, nil)
    end,
    Facts = xa_air_inst_facts(Ins),
    Src = xa_air_inst_src(Ins),
    Attrs = xa_air_inst_attrs(Ins),
    St0 = xa_air_h2l_st_set_src(St, Src),
    case (((al_len(Op) >= 2) andalso (al_at(Op, 0) =:= 108) andalso (al_at(Op, 1) =:= 46)) orelse (Op =:= "h.const") orelse (Op =:= "call") orelse (Op =:= "call.clo")) of
        true -> xa_air_h2l_emit_inst(case (Args =:= OrigArgs) of
    true -> Ins;
    false -> xa_air_mk_inst(Dsts, Op0, Args, Facts, Src, Attrs)
end, St0);
        false -> case (Op =:= "h.refine") of
            true -> A0 = al_nth(0, Args),
            case (xa_air_v_op_tag(A0) =:= var) of
                true -> St0;
                false ->
                    D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
                        true -> xa_air_v_dst_type(al_car(Dsts));
                        false -> nil
                    end,
                    Ty = case (D0ty =:= nil orelse D0ty =:= []) of
                        true -> "val";
                        false -> D0ty
                    end,
                    case (Ty =:= "i64") of
                        true -> xa_air_h2l_emit_facts(Dsts, "l.add", [A0, ['imm-i', 0]], Facts, Attrs, St0);
                        false -> xa_air_h2l_emit_facts(Dsts, "h.const", [A0], Facts, Attrs, St0)
                    end
            end;
            false -> case (Op =:= "h.check") of
                true -> Kind = xa_air_v_op_arg1(al_nth(0, Args)),
                XOp = al_nth(1, Args),
                IsVar = (xa_air_v_op_tag(XOp) =:= var),
                Imr = case al_truthy(IsVar) of
                    true -> [nil | St0];
                    false -> xa_air_h2l_emit_fresh("val", "h.const", [XOp], St0)
                end,
                ChkOp = case al_truthy(IsVar) of
                    true -> XOp;
                    false -> [var, al_car(Imr)]
                end,
                Ir = xa_air_h2l_emit_is(Kind, ChkOp, nil, al_cdr(Imr)),
                Cvar = al_car(Ir),
                Bro = xa_air_h2l_fresh_blk(al_cdr(Ir)),
                Oblk = al_car(Bro),
                I64P = (Kind =:= "fix"),
                Brt = case al_truthy(I64P) of
                    true -> xa_air_h2l_fresh_blk(al_cdr(Bro));
                    false -> xa_air_h2l_ensure_type_trap_blk("type", Src, al_cdr(Bro))
                end,
                Tblk = al_car(Brt),
                St1 = case al_truthy(I64P) of
                    true ->
                        _Th1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(Cvar, Oblk, nil, Tblk, nil, Src), al_cdr(Brt)),
                        _Th2 = xa_air_h2l_emit_trap_blk_val(Tblk, "i64", ChkOp, Src, _Th1),
                        xa_air_h2l_open_blk(Oblk, nil, nil, _Th2);
                    false ->
                        _Th1_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(Cvar, Oblk, nil, Tblk, nil, Src), al_cdr(Brt)),
                        _Th2_1 = xa_air_h2l_finish_local_trap_blk("type", Tblk, Src, _Th1_1),
                        xa_air_h2l_open_blk(Oblk, nil, nil, _Th2_1)
                end,
                case al_truthy(IsVar) of
                    true -> St1;
                    false -> xa_air_h2l_emit_facts(Dsts, "h.const", [XOp], Facts, Attrs, St1)
                end;
                false -> case (Op =:= "h.null?") of
                    true -> Dst = case (is_list(Dsts) andalso Dsts =/= []) of
                        true -> al_nth(0, al_car(Dsts));
                        false -> nil
                    end,
                    Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [al_nth(0, Args)], St0),
                    xa_air_h2l_emit_dst(Dst, "b1", "l.eq", [[var, al_car(Wr)], ['imm-i', 7]], Attrs, al_cdr(Wr));
                    false -> case ((Op =:= "h.eq") orelse (Op =:= "h.ne")) of
                        true -> Dst_1 = case (is_list(Dsts) andalso Dsts =/= []) of
                            true -> al_nth(0, al_car(Dsts));
                            false -> nil
                        end,
                        Lcmp = case (Op =:= "h.eq") of
                            true -> "l.eq";
                            false -> "l.ne"
                        end,
                        Ar = xa_air_h2l_emit_fresh("i64", "l.val.bits", [al_nth(0, Args)], St0),
                        Br = xa_air_h2l_emit_fresh("i64", "l.val.bits", [al_nth(1, Args)], al_cdr(Ar)),
                        xa_air_h2l_emit_dst(Dst_1, "b1", Lcmp, [[var, al_car(Ar)], [var, al_car(Br)]], Attrs, al_cdr(Br));
                        false -> case (Op =:= "h.is") of
                            true -> Dst_2 = case (is_list(Dsts) andalso Dsts =/= []) of
                                true -> al_nth(0, al_car(Dsts));
                                false -> nil
                            end,
                            Kind_1 = xa_air_v_op_arg1(al_nth(0, Args)),
                            XOp_1 = al_nth(1, Args),
                            al_cdr(xa_air_h2l_emit_is(Kind_1, XOp_1, Dst_2, St0));
                            false -> case (Op =:= "h.cons") of
                                true -> xa_air_h2l_emit_cons(al_nth(0, Args), al_nth(1, Args), case (is_list(Dsts) andalso Dsts =/= []) of
    true -> al_nth(0, al_car(Dsts));
    false -> nil
end, Facts, Attrs, St0);
                                false -> case (Op =:= "h.equal") of
                                    true -> Dst_3 = case (is_list(Dsts) andalso Dsts =/= []) of
                                        true -> al_nth(0, al_car(Dsts));
                                        false -> nil
                                    end,
                                    HasA0 = (is_list(Args) andalso Args =/= []),
                                    HasA1 = case al_truthy(HasA0) of true -> al_pairp(al_cdr(Args)); false -> nil end,
                                    Dkm = xa_air_h2l_st_dkmap(St0),
                                    Kb1 = case al_truthy(HasA1) of
                                        true -> xa_air_h2l_eqv_imm_bits(al_nth(1, Args), Valtbl, Blocks);
                                        false -> nil
                                    end,
                                    Kb0 = case ((Kb1 =:= nil orelse Kb1 =:= []) andalso al_truthy(HasA0)) of
                                        true -> xa_air_h2l_eqv_imm_bits(al_nth(0, Args), Valtbl, Blocks);
                                        false -> nil
                                    end,
                                    S1 = case al_truthy(HasA1) of
                                        true -> xa_air_h2l_short_str_const(al_nth(1, Args), Valtbl, Blocks, Dkm);
                                        false -> nil
                                    end,
                                    S0 = case ((S1 =:= nil orelse S1 =:= []) andalso al_truthy(HasA0)) of
                                        true -> xa_air_h2l_short_str_const(al_nth(0, Args), Valtbl, Blocks, Dkm);
                                        false -> nil
                                    end,
                                    case ((not (Kb1 =:= nil orelse Kb1 =:= [])) andalso al_truthy(HasA0) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= var)) of
                                        true -> Wr_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [al_nth(0, Args)], St0),
                                        xa_air_h2l_emit_dst(Dst_3, "b1", "l.eq", [[var, al_car(Wr_1)], ['imm-i', Kb1]], Attrs, al_cdr(Wr_1));
                                        false -> case ((not (Kb0 =:= nil orelse Kb0 =:= [])) andalso al_truthy(HasA1) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                                            true -> Wr_2 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [al_nth(1, Args)], St0),
                                            xa_air_h2l_emit_dst(Dst_3, "b1", "l.eq", [[var, al_car(Wr_2)], ['imm-i', Kb0]], Attrs, al_cdr(Wr_2));
                                            false -> case ((not (S1 =:= nil orelse S1 =:= [])) andalso al_truthy(HasA0) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= var)) of
                                                true -> xa_air_h2l_emit_equal_str(al_nth(0, Args), S1, Dst_3, St0);
                                                false -> case ((not (S0 =:= nil orelse S0 =:= [])) andalso al_truthy(HasA1) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                                                    true -> xa_air_h2l_emit_equal_str(al_nth(1, Args), S0, Dst_3, St0);
                                                    false -> Srr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_equal"] | Args], St0),
                                                    Swr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [[var, al_car(Srr)]], al_cdr(Srr)),
                                                    xa_air_h2l_emit_dst(Dst_3, "b1", "l.ne", [[var, al_car(Swr)], ['imm-i', 7]], Attrs, al_cdr(Swr))
                                                end
                                            end
                                        end
                                    end;
                                    false -> case ((Op =:= "h.vec.new") andalso (xa_list_len(Args) =< 12)) of
                                        true -> xa_air_h2l_emit_vec_new(Args, case (is_list(Dsts) andalso Dsts =/= []) of
    true -> al_nth(0, al_car(Dsts));
    false -> nil
end, Facts, Attrs, St0);
                                        false -> xa_air_h2l_inst_slow(Ins, Op, Dsts, OrigArgs, Args, Facts, Src, Attrs, Valtbl, Blocks, St0)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower arithmetic, comparison, container-access, f64, and `call.rt` AIR-H ops requiring kind/constant analysis.
xa_air_h2l_inst_slow(Ins, Op, Dsts, OrigArgs, Args, Facts, Src, Attrs, Valtbl, Blocks, St0) ->
    Kmap = xa_air_h2l_st_kmap(St0),
    Dst = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> al_nth(0, al_car(Dsts));
        false -> nil
    end,
    D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_air_v_dst_type(al_car(Dsts));
        false -> nil
    end,
    Rtn = xa_air_h2l_rt_op_name(Op, xa_list_len(Args)),
    Gai = xa_air_h2l_gen_arith_info(Op),
    Gci = xa_air_h2l_gen_cmp_info(Op),
    HasA0 = (is_list(Args) andalso Args =/= []),
    HasA1 = case al_truthy(HasA0) of true -> al_pairp(al_cdr(Args)); false -> nil end,
    AConst = case al_truthy(HasA0) of
        true -> xa_air_h2l_const_fixnum(al_nth(0, Args), Valtbl, Blocks);
        false -> nil
    end,
    BConst = case al_truthy(HasA1) of
        true -> xa_air_h2l_const_fixnum(al_nth(1, Args), Valtbl, Blocks);
        false -> nil
    end,
    Ak0h = xa_air_v_get_attr(Attrs, "k0"),
    Ak0 = case (Ak0h =:= nil orelse Ak0h =:= []) of
        true -> nil;
        false -> al_cdr(Ak0h)
    end,
    Ak1h = xa_air_v_get_attr(Attrs, "k1"),
    Ak1 = case (Ak1h =:= nil orelse Ak1h =:= []) of
        true -> nil;
        false -> al_cdr(Ak1h)
    end,
    Ak2h = xa_air_v_get_attr(Attrs, "k2"),
    Ak2 = case (Ak2h =:= nil orelse Ak2h =:= []) of
        true -> nil;
        false -> al_cdr(Ak2h)
    end,
    Kfix0 = case (Ak0 =:= "fix") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "fix"); false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case al_truthy(HasA0) of true -> case xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "fix") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xa_air_h2l_op_known_fix_p(al_nth(0, Args), Valtbl, Blocks) end; false -> nil end end end,
    Kfix1 = case (Ak1 =:= "fix") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> case al_pairp(al_cdr(OrigArgs)) of true -> xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "fix"); false -> nil end; false -> nil end of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case al_truthy(HasA1) of true -> case xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "fix") of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> xa_air_h2l_op_known_fix_p(al_nth(1, Args), Valtbl, Blocks) end; false -> nil end end end,
    case (not al_null(xa_air_h2l_fx_bin_l_op(Op))) of
        true -> xa_air_h2l_emit_fx(Op, al_nth(0, Args), al_nth(1, Args), Dst, Attrs, Kfix0, Kfix1, AConst, BConst, St0);
        false -> case (not al_null(xa_air_h2l_fx_cmp_l_op(Op))) of
            true -> xa_air_h2l_emit_fx(Op, al_nth(0, Args), al_nth(1, Args), Dst, Attrs, Kfix0, Kfix1, AConst, BConst, St0);
            false -> case ((Op =:= "h.fx.mul") orelse (Op =:= "h.fx.shl") orelse (Op =:= "h.fx.shr") orelse (Op =:= "h.fx.div") orelse (Op =:= "h.fx.mod")) of
                true -> xa_air_h2l_emit_fx(Op, al_nth(0, Args), al_nth(1, Args), Dst, Attrs, Kfix0, Kfix1, AConst, BConst, St0);
                false -> case (not (Gai =:= nil orelse Gai =:= [])) of
                    true -> xa_air_h2l_emit_gen_arith(Gai, al_nth(0, Args), al_nth(1, Args), Dst, Kfix0, Kfix1, AConst, BConst, St0);
                    false -> case (not (Gci =:= nil orelse Gci =:= [])) of
                        true -> xa_air_h2l_emit_gen_cmp(Gci, al_nth(0, Args), al_nth(1, Args), Dst, Kfix0, Kfix1, AConst, BConst, St0);
                        false -> case ((Op =:= "h.div") orelse (Op =:= "h.mod")) of
                            true -> xa_air_h2l_emit_gen_divmod((Op =:= "h.div"), al_nth(0, Args), al_nth(1, Args), Dst, Kfix0, Kfix1, AConst, BConst, St0);
                            false -> case ((Op =:= "h.car") orelse (Op =:= "h.cdr")) of
                                true -> Kp = case (Ak0 =:= "pair") of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "pair"); false -> nil end of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "pair"); false -> nil end end end,
                                Nn = (not al_null(xa_air_v_get_attr(Attrs, "non-nil"))),
                                xa_air_h2l_emit_car_cdr(case (Op =:= "h.car") of
    true -> 7;
    false -> 15
end, al_nth(0, Args), Dst, Kp, Nn, St0);
                                false -> case (Op =:= "h.vec.len") of
                                    true -> Kvn = xa_air_h2l_known_vec_new_p(al_nth(0, Args), Valtbl),
                                    Kv = case Kvn of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> case (Ak0 =:= "vec") of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "vec"); false -> nil end of AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "vec"); false -> nil end end end end,
                                    xa_air_h2l_emit_vec_len(al_nth(0, Args), Dst, Kvn, Kv, St0);
                                    false -> case (Op =:= "h.vec.ref") of
                                        true -> IsI64 = (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "i64"),
                                        Kvn_1 = xa_air_h2l_known_vec_new_p(al_nth(0, Args), Valtbl),
                                        Kv_1 = case Kvn_1 of AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12; _ -> case (Ak0 =:= "vec") of AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "vec"); false -> nil end of AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "vec"); false -> nil end end end end,
                                        Ck = xa_air_h2l_const_nonneg_idx(al_nth(1, Args), IsI64, BConst, 268435454),
                                        xa_air_h2l_emit_vec_ref(al_nth(0, Args), al_nth(1, Args), IsI64, Kfix1, Kvn_1, Kv_1, Ck, Dst, St0);
                                        false -> case (Op =:= "h.str.len") of
                                            true -> Ks = case (Ak0 =:= "string") of AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "string"); false -> nil end of AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "string"); false -> nil end end end,
                                            xa_air_h2l_emit_str_len(al_nth(0, Args), Dst, Ks, St0);
                                            false -> case (Op =:= "h.str.byte") of
                                                true -> Ks_1 = case (Ak0 =:= "string") of AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "string"); false -> nil end of AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "string"); false -> nil end end end,
                                                IsI64_1 = (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "i64"),
                                                Ck_1 = xa_air_h2l_const_nonneg_idx(al_nth(1, Args), IsI64_1, BConst, 2147483600),
                                                xa_air_h2l_emit_str_byte(al_nth(0, Args), al_nth(1, Args), IsI64_1, Ks_1, Kfix1, Ck_1, Dst, St0);
                                                false -> case ((Op =:= "h.map.get") andalso ((Ak0 =:= "map") orelse ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_truthy(xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "map"))) orelse (al_truthy(HasA0) andalso al_truthy(xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "map"))))) of
                                                    true -> Ksym = case (Ak1 =:= "symbol") of AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> case al_pairp(al_cdr(OrigArgs)) of true -> case xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "symbol") of AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "sym") end; false -> nil end; false -> nil end of AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21; _ -> case al_truthy(HasA1) of true -> case xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "symbol") of AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "sym") end; false -> nil end end end,
                                                    xa_air_h2l_emit_map_get(al_nth(0, Args), al_nth(1, Args), Ksym, Dst, St0);
                                                    false -> case ((Op =:= "h.f64.box") andalso (xa_list_len(Args) =:= 1) andalso (xa_air_v_op_type(al_nth(0, Args), Valtbl) =:= "f64") andalso ((D0ty =:= nil orelse D0ty =:= []) orelse (D0ty =:= "val"))) of
                                                        true -> Fv = case (xa_air_v_op_tag(al_nth(0, Args)) =:= var) of
                                                            true -> xa_air_v_op_arg1(al_nth(0, Args));
                                                            false -> nil
                                                        end,
                                                        case (Fv =:= nil orelse Fv =:= []) of
                                                            true -> xa_air_h2l_emit_facts(Dsts, "call.rt", [['imm-sym', "rt_f64_box"] | Args], Facts, Attrs, St0);
                                                            false -> al_cdr(xa_air_h2l_box_f64_to(Fv, Dst, Facts, Attrs, St0))
                                                        end;
                                                        false -> case ((Op =:= "h.f64.unbox") andalso (xa_list_len(Args) =:= 1) andalso (xa_air_v_op_type(al_nth(0, Args), Valtbl) =:= "val") andalso (D0ty =:= "f64")) of
                                                            true -> Kf = case (Ak0 =:= "f64") of AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23; _ -> case case (is_list(OrigArgs) andalso OrigArgs =/= []) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, OrigArgs), Kmap, "f64"); false -> nil end of AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24; _ -> case al_truthy(HasA0) of true -> xa_air_h2l_op_is_kind_p(al_nth(0, Args), Kmap, "f64"); false -> nil end end end,
                                                            xa_air_h2l_emit_f64_unbox(al_nth(0, Args), Kf, Dst, St0);
                                                            false -> case ((Op =:= "call.rt") andalso (is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts)) andalso ((D0ty =:= nil orelse D0ty =:= []) orelse (D0ty =:= "val")) andalso al_null(xa_air_v_get_attr(Attrs, "cap")) andalso (is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym')) of
                                                                true -> Cname = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                                                                Blop = xa_air_h2l_f64_bin_lop(Cname),
                                                                Cpred = xa_air_h2l_f64_cmp_pred(Cname),
                                                                case ((Cname =:= "rt_b_numberp") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                                                    true -> xa_air_h2l_emit_numberp(al_nth(1, Args), Dst, St0);
                                                                    false -> case ((Cname =:= "rt_b_len") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                                                        true -> A0 = al_nth(1, Args),
                                                                        Oa0 = case ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_pairp(al_cdr(OrigArgs))) of
                                                                            true -> al_nth(1, OrigArgs);
                                                                            false -> A0
                                                                        end,
                                                                        Ks_2 = case (Ak1 =:= "string") of AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25; _ -> case xa_air_h2l_op_is_kind_p(Oa0, Kmap, "string") of AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26; _ -> case xa_air_h2l_op_is_kind_p(Oa0, Kmap, "str") of AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27; _ -> case xa_air_h2l_op_is_kind_p(A0, Kmap, "string") of AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28; _ -> xa_air_h2l_op_is_kind_p(A0, Kmap, "str") end end end end,
                                                                        Kvn_2 = xa_air_h2l_known_vec_new_p(A0, Valtbl),
                                                                        Kv_2 = case Kvn_2 of AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29; _ -> case (Ak1 =:= "vec") of AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30; _ -> case xa_air_h2l_op_is_kind_p(Oa0, Kmap, "vec") of AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31; _ -> xa_air_h2l_op_is_kind_p(A0, Kmap, "vec") end end end,
                                                                        case al_truthy(Ks_2) of
                                                                            true -> xa_air_h2l_emit_str_len(A0, Dst, true, St0);
                                                                            false -> case al_truthy(Kv_2) of
                                                                                true -> xa_air_h2l_emit_vec_len(A0, Dst, Kvn_2, true, St0);
                                                                                false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St0)
                                                                            end
                                                                        end;
                                                                        false -> case ((Cname =:= "rt_b_nth") andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_tag(al_nth(2, Args)) =:= var) andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") andalso al_truthy(begin
    C = xa_air_h2l_const_fixnum(al_nth(1, Args), Valtbl, Blocks),
    ((is_list(C) andalso C =/= []) andalso (al_cdr(C) >= 0) andalso (al_cdr(C) =< 3))
end)) of
                                                                            true -> xa_air_h2l_emit_nth(al_cdr(xa_air_h2l_const_fixnum(al_nth(1, Args), Valtbl, Blocks)), al_nth(2, Args), Dst, St0);
                                                                            false -> case ((Cname =:= "rt_b_at") andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                                                                                true -> A0_1 = al_nth(1, Args),
                                                                                A1 = al_nth(2, Args),
                                                                                Oa0_1 = case ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_pairp(al_cdr(OrigArgs))) of
                                                                                    true -> al_nth(1, OrigArgs);
                                                                                    false -> A0_1
                                                                                end,
                                                                                Ks_3 = case (Ak1 =:= "string") of AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32; _ -> case xa_air_h2l_op_is_kind_p(Oa0_1, Kmap, "string") of AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33; _ -> case xa_air_h2l_op_is_kind_p(Oa0_1, Kmap, "str") of AlOr_34 when AlOr_34 =/= nil, AlOr_34 =/= false -> AlOr_34; _ -> case xa_air_h2l_op_is_kind_p(A0_1, Kmap, "string") of AlOr_35 when AlOr_35 =/= nil, AlOr_35 =/= false -> AlOr_35; _ -> xa_air_h2l_op_is_kind_p(A0_1, Kmap, "str") end end end end,
                                                                                Kvn_3 = xa_air_h2l_known_vec_new_p(A0_1, Valtbl),
                                                                                Kv_3 = case Kvn_3 of AlOr_36 when AlOr_36 =/= nil, AlOr_36 =/= false -> AlOr_36; _ -> case (Ak1 =:= "vec") of AlOr_37 when AlOr_37 =/= nil, AlOr_37 =/= false -> AlOr_37; _ -> case xa_air_h2l_op_is_kind_p(Oa0_1, Kmap, "vec") of AlOr_38 when AlOr_38 =/= nil, AlOr_38 =/= false -> AlOr_38; _ -> xa_air_h2l_op_is_kind_p(A0_1, Kmap, "vec") end end end,
                                                                                C2 = xa_air_h2l_const_fixnum(A1, Valtbl, Blocks),
                                                                                Kf2 = case (Ak2 =:= "fix") of AlOr_39 when AlOr_39 =/= nil, AlOr_39 =/= false -> AlOr_39; _ -> case (not (C2 =:= nil orelse C2 =:= [])) of AlOr_40 when AlOr_40 =/= nil, AlOr_40 =/= false -> AlOr_40; _ -> case xa_air_h2l_op_is_kind_p(A1, Kmap, "fix") of AlOr_41 when AlOr_41 =/= nil, AlOr_41 =/= false -> AlOr_41; _ -> xa_air_h2l_op_known_fix_p(A1, Valtbl, Blocks) end end end,
                                                                                Ck_2 = xa_air_h2l_const_nonneg_idx(A1, nil, C2, 268435454),
                                                                                case al_truthy(Ks_3) of
                                                                                    true -> xa_air_h2l_emit_str_byte(A0_1, A1, nil, true, Kf2, Ck_2, Dst, St0);
                                                                                    false -> case al_truthy(Kv_3) of
                                                                                        true -> xa_air_h2l_emit_vec_ref(A0_1, A1, nil, Kf2, Kvn_3, true, Ck_2, Dst, St0);
                                                                                        false -> case ((xa_air_v_op_tag(A0_1) =:= var) andalso (xa_air_v_op_tag(A1) =:= var) andalso (not (Dst =:= nil orelse Dst =:= []))) of
                                                                                            true -> xa_air_h2l_emit_at_fast(A0_1, A1, Ck_2, Kf2, Dst, St0);
                                                                                            false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St0)
                                                                                        end
                                                                                    end
                                                                                end;
                                                                                false -> case ((Cname =:= "rt_b_bytes_skip_ws") andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso (xa_air_v_op_tag(al_nth(2, Args)) =:= var) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                                                                                    true -> A0_2 = al_nth(1, Args),
                                                                                    A1_1 = al_nth(2, Args),
                                                                                    Oa0_2 = case ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_pairp(al_cdr(OrigArgs))) of
                                                                                        true -> al_nth(1, OrigArgs);
                                                                                        false -> A0_2
                                                                                    end,
                                                                                    Oa1 = case ((is_list(OrigArgs) andalso OrigArgs =/= []) andalso al_pairp(al_cdr(OrigArgs)) andalso al_pairp(al_cdr(al_cdr(OrigArgs)))) of
                                                                                        true -> al_nth(2, OrigArgs);
                                                                                        false -> A1_1
                                                                                    end,
                                                                                    Ks_4 = case (Ak1 =:= "string") of AlOr_42 when AlOr_42 =/= nil, AlOr_42 =/= false -> AlOr_42; _ -> case xa_air_h2l_op_is_kind_p(Oa0_2, Kmap, "string") of AlOr_43 when AlOr_43 =/= nil, AlOr_43 =/= false -> AlOr_43; _ -> case xa_air_h2l_op_is_kind_p(Oa0_2, Kmap, "str") of AlOr_44 when AlOr_44 =/= nil, AlOr_44 =/= false -> AlOr_44; _ -> case xa_air_h2l_op_is_kind_p(A0_2, Kmap, "string") of AlOr_45 when AlOr_45 =/= nil, AlOr_45 =/= false -> AlOr_45; _ -> xa_air_h2l_op_is_kind_p(A0_2, Kmap, "str") end end end end,
                                                                                    Kf_1 = case (Ak2 =:= "fix") of AlOr_46 when AlOr_46 =/= nil, AlOr_46 =/= false -> AlOr_46; _ -> case xa_air_h2l_op_is_kind_p(Oa1, Kmap, "fix") of AlOr_47 when AlOr_47 =/= nil, AlOr_47 =/= false -> AlOr_47; _ -> case xa_air_h2l_op_is_kind_p(A1_1, Kmap, "fix") of AlOr_48 when AlOr_48 =/= nil, AlOr_48 =/= false -> AlOr_48; _ -> xa_air_h2l_op_known_fix_p(A1_1, Valtbl, Blocks) end end end,
                                                                                    xa_air_h2l_emit_skip_ws(A0_2, A1_1, Ks_4, Kf_1, Dst, St0);
                                                                                    false -> case ((Cname =:= "rt_b_f64") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                                                                        true -> case al_truthy(Kfix1) of
                                                                                            true -> xa_air_h2l_emit_f64_from_fix(al_nth(1, Args), BConst, Dst, Facts, Attrs, St0);
                                                                                            false -> case ((not (Dst =:= nil orelse Dst =:= [])) andalso al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elidebox(St0)))) of
                                                                                                true -> xa_air_h2l_emit_f64_dyn_unboxed(al_nth(1, Args), Dst, St0);
                                                                                                false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St0)
                                                                                            end
                                                                                        end;
                                                                                        false -> case ((Cname =:= "rt_b_f64_to_str") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                                                                            true -> xa_air_h2l_emit_f64_to_str(Ins, Args, OrigArgs, Dsts, Facts, Attrs, Kmap, Kfix1, BConst, Src, St0);
                                                                                            false -> case ((not (Blop =:= nil orelse Blop =:= [])) andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                                                                                                true -> Ka = case xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "f64") of AlOr_49 when AlOr_49 =/= nil, AlOr_49 =/= false -> AlOr_49; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "f64") end,
                                                                                                Kb = case xa_air_h2l_op_is_kind_p(al_nth(2, OrigArgs), Kmap, "f64") of AlOr_50 when AlOr_50 =/= nil, AlOr_50 =/= false -> AlOr_50; _ -> xa_air_h2l_op_is_kind_p(al_nth(2, Args), Kmap, "f64") end,
                                                                                                xa_air_h2l_emit_f64_bin(Blop, Cname, al_nth(1, Args), al_nth(2, Args), Ka, Kb, Dst, Facts, Attrs, St0);
                                                                                                false -> case ((Cname =:= "rt_b_f64_sqrt") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                                                                                    true -> Ka_1 = case xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "f64") of AlOr_51 when AlOr_51 =/= nil, AlOr_51 =/= false -> AlOr_51; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "f64") end,
                                                                                                    xa_air_h2l_emit_f64_sqrt(al_nth(1, Args), Ka_1, Dst, Facts, Attrs, St0);
                                                                                                    false -> case ((not (Cpred =:= nil orelse Cpred =:= [])) andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                                                                                                        true -> Ka_2 = case xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "f64") of AlOr_52 when AlOr_52 =/= nil, AlOr_52 =/= false -> AlOr_52; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "f64") end,
                                                                                                        Kb_1 = case xa_air_h2l_op_is_kind_p(al_nth(2, OrigArgs), Kmap, "f64") of AlOr_53 when AlOr_53 =/= nil, AlOr_53 =/= false -> AlOr_53; _ -> xa_air_h2l_op_is_kind_p(al_nth(2, Args), Kmap, "f64") end,
                                                                                                        xa_air_h2l_emit_f64_cmp(Cpred, Cname, al_nth(1, Args), al_nth(2, Args), Ka_2, Kb_1, Dst, St0);
                                                                                                        false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St0)
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end;
                                                                false -> case (not (Rtn =:= nil orelse Rtn =:= [])) of
                                                                    true -> Br = xa_air_h2l_box_i64_idx_op(Op, Args, Valtbl, St0),
                                                                    Rargs = al_car(Br),
                                                                    St1 = al_cdr(Br),
                                                                    Rattrs = xa_air_h2l_reuse_attrs(Op, Attrs),
                                                                    xa_air_h2l_emit_facts(Dsts, "call.rt", [['imm-sym', Rtn] | Rargs], Facts, Rattrs, St1);
                                                                    false -> xa_air_h2l_emit_inst(xa_air_mk_inst(Dsts, xa_air_inst_op(Ins), Args, Facts, Src, Attrs), St0)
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

%% Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, or
%% `'bin`) that can read `f64-unbox-map` directly.
xa_air_h2l_is_f64_consumer_op_p(Op, Args, Dsts, Attrs, Valtbl) ->
    case ((Op =:= "h.f64.unbox") andalso (xa_list_len(Args) =:= 1) andalso (is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts)) andalso (xa_air_v_op_type(al_nth(0, Args), Valtbl) =:= "val") andalso (xa_air_v_dst_type(al_car(Dsts)) =:= "f64")) of
        true -> unbox;
        false -> case ((Op =:= "call.rt") andalso (is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts)) andalso al_truthy(begin
    D0ty = xa_air_v_dst_type(al_car(Dsts)),
    ((D0ty =:= nil orelse D0ty =:= []) orelse (D0ty =:= "val"))
end) andalso al_null(xa_air_v_get_attr(Attrs, "cap")) andalso (is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym')) of
            true -> Cname = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
            case ((Cname =:= "rt_b_f64_sqrt") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                true -> sqrt;
                false -> case ((Cname =:= "rt_b_f64_to_str") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                    true -> 'f64-to-str';
                    false -> case (((not al_null(xa_air_h2l_f64_bin_lop(Cname))) orelse (not al_null(xa_air_h2l_f64_cmp_pred(Cname)))) andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                        true -> bin;
                        false -> nil
                    end
                end
            end;
            false -> nil
        end
    end.

%% Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, or
%% `rt_b_f64`) eligible for box elision.
xa_air_h2l_is_f64_box_cand_p(Op, Args, OrigArgs, Dsts, Attrs, Valtbl, Blocks, Kmap) ->
    case (not ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts)))) of
        true -> nil;
        false ->
            D0ty = xa_air_v_dst_type(al_car(Dsts)),
            case ((Op =:= "h.f64.box") andalso (xa_list_len(Args) =:= 1) andalso (xa_air_v_op_type(al_nth(0, Args), Valtbl) =:= "f64") andalso ((D0ty =:= nil orelse D0ty =:= []) orelse (D0ty =:= "val")) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= var)) of
                true -> true;
                false -> case ((Op =:= "call.rt") andalso ((D0ty =:= nil orelse D0ty =:= []) orelse (D0ty =:= "val")) andalso al_null(xa_air_v_get_attr(Attrs, "cap")) andalso (is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-sym')) of
                    true -> Cname = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                    case ((not al_null(xa_air_h2l_f64_bin_lop(Cname))) andalso (xa_list_len(Args) =:= 3) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                        true -> case (al_truthy(xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "f64")) orelse al_truthy(xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "f64"))) of true -> case xa_air_h2l_op_is_kind_p(al_nth(2, OrigArgs), Kmap, "f64") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_air_h2l_op_is_kind_p(al_nth(2, Args), Kmap, "f64") end; false -> nil end;
                        false -> case ((Cname =:= "rt_b_f64_sqrt") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                            true -> case xa_air_h2l_op_is_kind_p(al_nth(1, OrigArgs), Kmap, "f64") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_air_h2l_op_is_kind_p(al_nth(1, Args), Kmap, "f64") end;
                            false -> case ((Cname =:= "rt_b_f64") andalso (xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                true -> true;
                                false -> nil
                            end
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% Record each single-dest instruction's defining block index and collect candidate f64-boxing SSA names.
xa_air_h2l_scan_f64_defs_insts(Insts, I, N, B, Valtbl, Blocks, Subst, Kmap, DefBlk, Cands) ->
    case (I >= N) of
        true -> [DefBlk | Cands];
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true ->
                    Dst = al_nth(0, al_car(Dsts)),
                    Op = al_str(xa_air_inst_op(Ins)),
                    OrigArgs = xa_air_inst_args(Ins),
                    Args = xa_air_h2l_subst_ops(OrigArgs, Subst, nil),
                    Ndb = xa_sb_put(Dst, B, DefBlk),
                    Ncands = case al_truthy(xa_air_h2l_is_f64_box_cand_p(Op, Args, OrigArgs, Dsts, xa_air_inst_attrs(Ins), Valtbl, Blocks, Kmap)) of
                        true -> [Dst | Cands];
                        false -> Cands
                    end,
                    xa_air_h2l_scan_f64_defs_insts(Insts, al_wrap((I + 1)), N, B, Valtbl, Blocks, Subst, Kmap, Ndb, Ncands);
                false -> xa_air_h2l_scan_f64_defs_insts(Insts, al_wrap((I + 1)), N, B, Valtbl, Blocks, Subst, Kmap, DefBlk, Cands)
            end
    end.

%% Scan all blocks of a function to map SSA definitions to block indices and gather f64 box-elision candidates.
xa_air_h2l_scan_f64_defs_blks(Blocks, B, Nb, Valtbl, Subst, Kmap, DefBlk, Cands) ->
    case (B >= Nb) of
        true -> [DefBlk | Cands];
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            R = xa_air_h2l_scan_f64_defs_insts(Insts, 0, al_len(Insts), B, Valtbl, Blocks, Subst, Kmap, DefBlk, Cands),
            xa_air_h2l_scan_f64_defs_blks(Blocks, al_wrap((B + 1)), Nb, Valtbl, Subst, Kmap, al_car(R), al_cdr(R))
    end.

%% Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
%% requiring a boxed representation.
xa_air_h2l_mark_vars_stk(Stk, Subst, MustBox) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> MustBox;
        false ->
            Opnd = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(Opnd) andalso Opnd =/= [])) of
                true -> xa_air_h2l_mark_vars_stk(Rem, Subst, MustBox);
                false ->
                    Tag = al_car(Opnd),
                    case (Tag =:= var) of
                        true -> Vn = al_nth(1, Opnd),
                        Rv = xa_air_h2l_resolve_var(Vn, Subst, 0),
                        Mb1 = xa_sb_put(Vn, true, MustBox),
                        xa_air_h2l_mark_vars_stk(Rem, Subst, case (Rv =:= Vn) of
    true -> Mb1;
    false -> xa_sb_put(Rv, true, Mb1)
end);
                        false -> case (Tag =:= 'blk-ref') of
                            true -> xa_air_h2l_mark_vars_stk(xa_append_fast(al_nth(2, Opnd), Rem), Subst, MustBox);
                            false -> case (Tag =:= 'sw-arm') of
                                true -> xa_air_h2l_mark_vars_stk([al_nth(2, Opnd) | Rem], Subst, MustBox);
                                false -> xa_air_h2l_mark_vars_stk(Rem, Subst, MustBox)
                            end
                        end
                    end
            end
    end.

%% Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
%% substitution alias, or pairs with a non-f64 sibling.
xa_air_h2l_mark_f64_arg(Opnd, OrigOpnd, B, OtherOp, OtherOrigOp, IsBin, DefBlk, Kmap, MustBox) ->
    Mb0 = case ((xa_air_v_op_tag(OrigOpnd) =:= var) andalso ((not (xa_air_v_op_tag(Opnd) =:= var)) orelse (not (xa_air_v_op_arg1(OrigOpnd) =:= xa_air_v_op_arg1(Opnd))))) of
        true -> xa_sb_put(xa_air_v_op_arg1(OrigOpnd), true, MustBox);
        false -> MustBox
    end,
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> Mb0;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Db = xa_sb_get_val(Vn, DefBlk),
            case ((Db =:= nil orelse Db =:= []) orelse (not (Db =:= B))) of
                true -> xa_sb_put(Vn, true, Mb0);
                false -> case (al_truthy(IsBin) andalso (not (al_truthy(xa_air_h2l_op_is_kind_p(OtherOrigOp, Kmap, "f64")) orelse al_truthy(xa_air_h2l_op_is_kind_p(OtherOp, Kmap, "f64"))))) of
                    true -> xa_sb_put(Vn, true, Mb0);
                    false -> Mb0
                end
            end
    end.

%% Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
%% as `must-box`.
xa_air_h2l_scan_f64_uses_insts(Insts, I, N, B, Valtbl, Subst, DefBlk, Kmap, MustBox) ->
    case (I >= N) of
        true -> MustBox;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Dsts = xa_air_inst_dsts(Ins),
            OrigArgs = xa_air_inst_args(Ins),
            Args = xa_air_h2l_subst_ops(OrigArgs, Subst, nil),
            Ckind = xa_air_h2l_is_f64_consumer_op_p(Op, Args, Dsts, xa_air_inst_attrs(Ins), Valtbl),
            Nmb = case (Ckind =:= unbox) of
                true -> xa_air_h2l_mark_f64_arg(al_nth(0, Args), al_nth(0, OrigArgs), B, nil, nil, nil, DefBlk, Kmap, MustBox);
                false -> case (Ckind =:= sqrt) of
                    true -> xa_air_h2l_mark_f64_arg(al_nth(1, Args), al_nth(1, OrigArgs), B, nil, nil, nil, DefBlk, Kmap, MustBox);
                    false -> case (Ckind =:= 'f64-to-str') of
                        true -> xa_air_h2l_mark_f64_arg(al_nth(1, Args), al_nth(1, OrigArgs), B, nil, nil, nil, DefBlk, Kmap, MustBox);
                        false -> case (Ckind =:= bin) of
                            true -> Mb1 = xa_air_h2l_mark_f64_arg(al_nth(1, Args), al_nth(1, OrigArgs), B, al_nth(2, Args), al_nth(2, OrigArgs), true, DefBlk, Kmap, MustBox),
                            xa_air_h2l_mark_f64_arg(al_nth(2, Args), al_nth(2, OrigArgs), B, al_nth(1, Args), al_nth(1, OrigArgs), true, DefBlk, Kmap, Mb1);
                            false -> xa_air_h2l_mark_vars_stk(OrigArgs, Subst, MustBox)
                        end
                    end
                end
            end,
            xa_air_h2l_scan_f64_uses_insts(Insts, al_wrap((I + 1)), N, B, Valtbl, Subst, DefBlk, Kmap, Nmb)
    end.

%% Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
%% box-elision analysis.
xa_air_h2l_scan_f64_uses_blks(Blocks, B, Nb, Valtbl, Subst, DefBlk, Kmap, MustBox) ->
    case (B >= Nb) of
        true -> MustBox;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Mb1 = xa_air_h2l_scan_f64_uses_insts(Insts, 0, al_len(Insts), B, Valtbl, Subst, DefBlk, Kmap, MustBox),
            Term = xa_air_blk_term(Blk),
            Mb2 = case (Term =:= nil orelse Term =:= []) of
                true -> Mb1;
                false -> xa_air_h2l_mark_vars_stk(xa_air_term_args(Term), Subst, Mb1)
            end,
            xa_air_h2l_scan_f64_uses_blks(Blocks, al_wrap((B + 1)), Nb, Valtbl, Subst, DefBlk, Kmap, Mb2)
    end.

%% Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`.
% -spec xa_air_h2l_build_elide_set(xa_air_l_str_list(), xa_air_l_str_set(), xa_air_l_str_set()) -> xa_air_l_str_set().
xa_air_h2l_build_elide_set(Cands, MustBox, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Acc;
        false ->
            V = al_car(Cands),
            xa_air_h2l_build_elide_set(al_cdr(Cands), MustBox, case maps:is_key(V, MustBox) of
    true -> Acc;
    false -> al_put(Acc, V, true)
end)
    end.

%% Compute the set of f64-producing SSA destinations used exclusively by same-block inline f64 consumers
%% so their heap boxing can be skipped.
% -spec xa_air_h2l_f64_elide_set(list(), integer(), any(), any(), any()) -> xa_air_l_str_set().
xa_air_h2l_f64_elide_set(Blocks, Nb, Valtbl, Subst, Kmap) ->
    Dr = xa_air_h2l_scan_f64_defs_blks(Blocks, 0, Nb, Valtbl, Subst, Kmap, #{}, nil),
    Cands = al_cdr(Dr),
    case (Cands =:= nil orelse Cands =:= []) of
        true -> #{};
        false ->
            Mb = xa_air_h2l_scan_f64_uses_blks(Blocks, 0, Nb, Valtbl, Subst, al_car(Dr), Kmap, #{}),
            xa_air_h2l_build_elide_set(Cands, Mb, #{})
    end.

%% Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L.
xa_air_h2l_insts_loop(Insts, I, N, Valtbl, Blocks, St) ->
    case (I >= N) of
        true -> St;
        false -> xa_air_h2l_insts_loop(Insts, al_wrap((I + 1)), N, Valtbl, Blocks, xa_air_h2l_inst(al_at(Insts, I), Valtbl, Blocks, St))
    end.

%% Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block and
%% substituting terminator operands.
xa_air_h2l_blks_loop(Blocks, B, Nb, Valtbl, St) ->
    case (B >= Nb) of
        true -> St;
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Bparams = xa_air_blk_params(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            St1 = xa_air_h2l_st_set_f64map(xa_air_h2l_open_blk(Bname, Bparams, Battrs, St), #{}),
            St2 = xa_air_h2l_insts_loop(Insts, 0, al_len(Insts), Valtbl, Blocks, St1),
            Nterm = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_mk_term(xa_air_term_op(Term), xa_air_h2l_subst_ops(xa_air_term_args(Term), xa_air_h2l_st_subst(St2), nil), xa_air_term_src(Term), xa_air_term_attrs(Term))
            end,
            xa_air_h2l_blks_loop(Blocks, al_wrap((B + 1)), Nb, Valtbl, xa_air_h2l_close_blk(Nterm, St2))
    end.

%% Check whether a block contains any arena or catch region enter/exit instruction.
% -spec xa_air_h2l_insts_has_region_p(list(), integer(), integer()) -> boolean().
xa_air_h2l_insts_has_region_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            case ((Op =:= "h.arena.enter") orelse (Op =:= "h.arena.exit") orelse (Op =:= "h.catch.enter") orelse (Op =:= "h.catch.exit")) of
                true -> true;
                false -> xa_air_h2l_insts_has_region_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Check whether a function contains any region or handler block (which disables shared trap blocks
%% across region boundaries).
% -spec xa_air_h2l_fn_has_region_p(list(), integer(), integer()) -> boolean().
xa_air_h2l_fn_has_region_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse al_truthy(xa_air_h2l_insts_has_region_p(Insts, 0, al_len(Insts)))) of
                true -> true;
                false -> xa_air_h2l_fn_has_region_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Append all deferred per-function shared cold trap blocks at the end of the lowered function.
xa_air_h2l_emit_shared_trap_blks(Ents, St) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> St;
        false ->
            E = al_car(Ents),
            xa_air_h2l_emit_shared_trap_blks(al_cdr(Ents), xa_air_h2l_emit_trap_blk(al_car(al_cdr(E)), al_car(E), al_cdr(al_cdr(E)), St))
    end.

%% Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
%% elision, lower all blocks, and rebuild indices.
xa_air_h2l_fn_with_data(Fn, DataMap) ->
    Fparams = xa_air_fn_params(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    U0r = xa_air_h2l_seed_params(Fparams, #{}, #{}),
    Sr = xa_air_h2l_seed_blks(Blocks, 0, Nb, al_car(U0r), #{}, #{}, al_cdr(U0r), DataMap),
    Preds = xa_air_h2l_scan_preds(Blocks, 0, Nb, #{}, #{}),
    Escan = xa_air_h2l_scan_edges(Blocks, 0, Nb, #{}, #{}),
    Kmap1 = xa_air_h2l_prop_multi_pred(Blocks, Nb, Escan, xa_air_h2l_prop_single_pred(Blocks, 1, Nb, al_car(Preds), al_cdr(Preds), al_cdr(Escan), al_nth(3, Sr))),
    Valtbl = xa_air_fn_valtbl(Fn),
    ElideM = xa_air_h2l_f64_elide_set(Blocks, Nb, Valtbl, al_nth(2, Sr), Kmap1),
    HasReg = xa_air_h2l_fn_has_region_p(Blocks, 0, Nb),
    St0a = xa_air_h2l_st_set_elidebox(xa_air_h2l_st_set_kinds(xa_air_h2l_mk_st(al_nth(0, Sr), al_nth(1, Sr), al_nth(2, Sr)), Kmap1, DataMap), ElideM),
    St0 = case al_truthy(HasReg) of
        true -> xa_air_h2l_st_set_traptype(St0a, 'no-share');
        false -> St0a
    end,
    St1 = xa_air_h2l_blks_loop(Blocks, 0, Nb, Valtbl, St0),
    Tt = xa_air_h2l_st_traptype(St1),
    St2 = case (is_list(Tt) andalso Tt =/= []) of
        true -> xa_air_h2l_emit_shared_trap_blks(Tt, St1);
        false -> St1
    end,
    RawBlks = lists:reverse(xa_air_h2l_st_fblks(St2)),
    Bi = xa_air_l_build_blks_loop(RawBlks, 0, nil, nil, nil, #{}, nil, 0, #{}),
    xa_air_mk_fn(xa_air_fn_name(Fn), Fparams, xa_air_fn_rets(Fn), xa_air_fn_effects(Fn), xa_air_fn_caps(Fn), xa_air_list_to_vec(al_nth(0, Bi)), al_nth(1, Bi), al_nth(2, Bi), al_nth(3, Bi), xa_air_fn_attrs(Fn)).

%% Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map.
xa_air_h2l_fn(Fn) ->
    xa_air_h2l_fn_with_data(Fn, #{}).

%% Legalize every function in a module from AIR-H to AIR-L in order.
xa_air_h2l_fns_loop(Fns, DataMap, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_h2l_fns_loop(al_cdr(Fns), DataMap, [xa_air_h2l_fn_with_data(al_car(Fns), DataMap) | Acc])
    end.

%% Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
%% lowered functions.
xa_air_h2l_mod(Hmod) ->
    DataMap = xa_air_h2l_build_data_kinds(xa_air_mod_data(Hmod), #{}),
    Fns1 = xa_air_h2l_fns_loop(xa_air_mod_funcs(Hmod), DataMap, nil),
    PrivP = xa_air_v_has_attr_p(xa_air_mod_attrs(Hmod), "privileged"),
    Fns = xa_air_l_fix_effects_opts(Fns1, PrivP),
    xa_air_ok(xa_air_mk_mod(xa_air_mod_name(Hmod), xa_air_mod_data(Hmod), Fns, xa_air_mod_attrs(Hmod))).

%% Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module.
xa_air_lower_to_l_mod_forms(ModName, Forms, TopFnName) ->
    Hr = xa_air_lower_mod_forms(ModName, Forms, TopFnName),
    case al_truthy(xa_air_err_p(Hr)) of
        true -> Hr;
        false ->
            Hmod = al_cdr(Hr),
            Vr1 = xa_air_verify_mod(Hmod),
            case al_null(al_car(Vr1)) of
                true -> xa_air_err(xa_air_l_join_errs(al_nth(1, Vr1), ""));
                false ->
                    Lr = xa_air_h2l_mod(Hmod),
                    case al_truthy(xa_air_err_p(Lr)) of
                        true -> Lr;
                        false ->
                            Lmod = al_cdr(Lr),
                            Vr2 = xa_air_verify_mod(Lmod),
                            case al_null(al_car(Vr2)) of
                                true -> xa_air_err(xa_air_l_join_errs(al_nth(1, Vr2), ""));
                                false -> xa_air_ok(Lmod)
                            end
                    end
            end
    end.

%% Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name.
xa_air_lower_to_l_forms(ModName, Forms) ->
    xa_air_lower_to_l_mod_forms(ModName, Forms, "xa_main").

%% Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text.
xa_air_lower_to_l_text(ModName, Src) ->
    case (not is_list(Src)) of
        true -> xa_air_err("air-lower: expected string source");
        false ->
            Forms = xa_std_parse_lisp(Src),
            Lr = xa_air_lower_to_l_forms(ModName, Forms),
            case al_truthy(xa_air_err_p(Lr)) of
                true -> Lr;
                false -> xa_air_ok(xa_air_print_mod(al_cdr(Lr)))
            end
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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) -> float(X);
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> float(al_int(S))
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

