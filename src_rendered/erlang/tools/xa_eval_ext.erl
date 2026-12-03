% [Alien pure view (erlang) | 775 fns, 0 structs | 138 effectful]
% effects: sys-exec=4, xa-jit-call=1, spawn=3, pmap=1, io=9
-module(alien_mod).
-export([xae_ok_sentinel/0, xae_ret_sentinel/0, xae_err_sentinel/0, xae_mv_sentinel/0, xae_future_sentinel/0, xae_raise/1, xae_raise_nonl/1, xae_err_text/1, xae_mvp/1, xae_single/1, xae_fix61p/1, xae_to_fix61/1, xae_clo_flags/5, xae_make_clo_t/10, xae_make_clo_cd/8, xae_make_clo_c/7, xae_make_clo/5, xae_make_builtin/1, xae_make_future_id/2, xae_make_future/1, xae_futurep/1, xae_genv_bindings/1, xae_genv_node/1, xae_genv_peers/1, xae_genv_crashed/1, xae_genv_is_child/1, xae_genv_structs/1, xae_genv_stash/1, xae_genv_id/1, xae_genv_depth/1, xae_genv_ctr/1, xae_genv_chk/1, xae_genv_fcache/1, xae_genv_barrier/1, xae_genv_try_depth/1, xae_genv_nest_try/1, xae_genv_arena_depth/1, xae_genv_hot_redef/1, xae_genv_with_bindings/2, xae_genv_with_node/2, xae_genv_with_peers/2, xae_genv_with_crashed/2, xae_genv_with_structs/2, xae_genv_with_stash/2, xae_genv_with_depth/2, xae_genv_with_ctr/2, xae_genv_with_chk/2, xae_genv_with_fcache/2, xae_genv_with_barrier/2, xae_genv_with_try_depth/2, xae_genv_with_nest_try/2, xae_genv_with_arena_depth/2, xae_lenv_find/2, xae_unbound_sentinel/0, xae_env_lookup/3, xae_hot_bi_p/1, xae_env_define_global/3, xae_list_all_p/2, xae_list_any_p/2, xae_list_map_acc/3, xae_proper_list_len_loop/2, xae_check_proper_list/2, xae_type_name/1, xae_arity_display_name/1, xae_raise_arity/3, xae_raise_arity_min/3, xae_len_gt_p/2, xae_arity0/2, xae_arity1/2, xae_arity2/2, xae_arity3/2, xae_arity4/2, xae_expect_int/2, xae_expect_idx/2, xae_expect_i64/2, xae_expect_str/2, xae_expect_vec/2, xae_expect_map/2, xae_expect_pid/2, xae_expect_slice/2, xae_expect_f64num/2, xae_check_str_list/2, xae_check_str_list_long/1, xae_check_sym_list/2, xae_esc_char/2, xae_esc_loop/4, xae_escape_str/1, xae_is_quote_form/1, xae_collect_list/2, xae_push_rev_elems/2, xae_push_vec_elems/3, xae_fmt_loop/2, xae_format_sexp/1, xae_spaces_loop/2, xae_spaces/1, xae_fmt_list_sep/3, xae_fmt_pretty_items/4, xae_format_pretty/2, xae_format_program_loop/2, xae_format_program/1, xae_is_ws/1, xae_is_delim/1, xae_skip_comment/3, xae_scan_atom/3, xae_unesc_char/2, xae_scan_str/6, xae_tok_loop/4, xae_all_digits/3, xae_is_int_str/1, xae_fl_digits/3, xae_fl_exp_end/3, xae_fl_lit_p/1, xae_parse_atom/1, xae_wrap_quotes/2, xae_dot_marker/0, xae_dot_p/1, xae_undot/1, xae_fix_dots/2, xae_build_dotted_rev/2, xae_has_dot_penult/1, xae_close_frame/2, xae_parse_attach/5, xae_parse_loop/4, xae_intern_toks/3, xae_skip_shebang/2, xae_parse_lisp/1, xae_push_vec_work/3, xae_push_map_work/3, xae_pure_loop/1, xae_is_pure_p/1, xae_check_pure/2, xae_pid_node_id/1, xae_pid_local_id/1, xae_snap_clo/2, xae_snap_lenv/3, xae_snap_fn/1, xae_snap_genv_loop/3, xae_snap_genv/1, xae_restore_lenv/3, xae_restore_val/2, xae_restore_genv_loop/3, xae_actor_entry/4, xae_recv_raw_blocking/1, xae_recv_raw_timeout/2, xae_recv_mbox_until/2, xae_recv_loop/1, xae_recv_timeout_loop/2, xae_max_depth/1, xae_sync_depth/2, xae_unsync_depth/3, xae_eval_nt_raw_d/4, xae_eval_nt_raw/3, xae_eval_nt_d/4, xae_eval_nt/3, xae_apply_nt/3, xae_apply_task/3, xae_apply_task_nt/3, xae_eval_seq_d/4, xae_eval_seq/3, xae_eval_args_loop_d/5, xae_eval_args_d/4, xae_eval_args/3, xae_extract_bind_lhs/1, xae_eval_let_bnds/6, xae_bind_pairs/2, xae_eval_letstar_bnds/3, xae_bind_mv_vars/3, xae_case_match_list/2, xae_case_check_datums/1, xae_case_proper_p/1, xae_case_float_key_p/1, xae_cond_default_p/3, xae_eval_let_bnds_hd/4, xae_eval_catch/3, xae_eval_with_arena_d/4, xae_eval_with_arena/3, xae_bind_params_loop/5, xae_bind_params/4, xae_large_apply_builtin_p/1, xae_callee_apply_name/1, xae_raise_apply_limit/1, xae_walk_apply_tail/3, xae_walk_apply_tail_unbounded/2, xae_flatten_apply_args/4, xae_check_contract_list/5, xae_check_decreases_list/4, xae_bind_params_fast/4, xae_dispatch_builtin_d/4, xae_apply_tail_d/4, xae_apply_tail/3, xae_match_list_elems/4, xae_match_vec_elems/6, xae_match_or_pats/4, xae_struct_lookup/2, xae_is_adt_variant_sym_p/2, xae_is_adt_match_p/2, xae_norm_top_pat/2, xae_match_pat/4, xae_pat_check_dups_list/3, xae_pat_check_dups_or/4, xae_pat_check_dups/3, xae_pat_or_vars/3, xae_pat_or_vars_list/3, xae_var_keys_in_p/2, xae_pat_check_or_alts/3, xae_pat_check_ors/2, xae_pat_check_ors_list/2, xae_split_match_clause/1, xae_validate_match_clauses/3, xae_eval_match_clauses_d/6, xae_eval_match_clauses/5, xae_known_type_sym_p/1, xae_atomic_type_sym_p/1, xae_type_fbip_base_p/1, xae_sym_bang_p/1, xae_check_bang_type/1, xae_validate_type_expr_list/2, xae_validate_type_expr_bangs_in/2, xae_validate_type_expr_bangs/1, xae_builtin_type_ctor_p/1, xae_parse_tparams_loop/4, xae_parse_type_hdr/2, xae_def_hdr_name/1, xae_parse_fn_hdr/1, xae_parse_type_alias_hdr/1, xae_split_mod_prefix_loop/3, xae_split_mod_prefix/1, xae_lookup_tdecl_arity/2, xae_lookup_alias/2, xae_alias_refs_list/4, xae_alias_refs_loop/4, xae_alias_check_dfs_list/4, xae_alias_check_dfs/4, xae_alias_check_all/3, xae_validate_type_list/4, xae_validate_type_expr/4, xae_bind_tparam_sub/4, xae_expand_type_list_in/9, xae_expand_type_in/6, xae_expand_type/5, xae_validate_and_expand_type/3, xae_validate_qq_vec_types/6, xae_validate_qq_types/4, xae_validate_cond_types/3, xae_validate_let_bnds_types/3, xae_validate_case_types/3, xae_validate_match_types/4, xae_validate_exprs_types/3, xae_validate_expr_types/3, xae_validate_top_types/2, xae_unbang_type_str/1, xae_type_expr_list_p/3, xae_type_expr_p/3, xae_ret_mentions_result_loop/1, xae_ret_mentions_result_p/1, xae_ret_pred_head_p/1, xae_split_ret_refinement/3, xae_cap_name_valid_p/1, xae_check_one_cap/1, xae_check_cap_list_loop/1, xae_check_cap_spec/1, xae_split_defun_cap/1, xae_rev_append/2, xae_split_contracts_loop/4, xae_strip_param_types_loop/5, xae_strip_param_types/4, xae_parse_params_with_reqs_loop/6, xae_reject_typed_binders/1, xae_parse_params_with_reqs/4, xae_struct_pt/1, xae_norm_sym_type/1, xae_norm_type/3, xae_values_type_p/1, xae_ret_marker/3, xae_fix64p/1, xae_type_ok_p/3, xae_check_ptypes/4, xae_check_rets/4, xae_pt_trivial_p/1, xae_pt_remove/3, xae_eval_seq_rt_d/6, xae_eval_seq_rt/5, xae_params_ptypes/3, xae_all_trivial_p/1, xae_field_texpr_p/3, xae_defstruct_raw_fields/3, xae_field_pts/3, xae_all_i64_pts_p/1, xae_raw_i64_pts/1, xae_opt_pts/1, xae_collect_sym_strs/2, xae_smap_add_all_tparams/2, xae_tparam_set/2, xae_defstruct_fields_loop/7, xae_eval_defstruct/2, xae_data_hash_loop/4, xae_data_base_tag/1, xae_data_fields_loop/8, xae_data_validate_loop/7, xae_data_commit_loop/6, xae_eval_data/2, xae_eval_type/2, xae_parse_recv_clauses_loop/4, xae_recv_match_adt_p/2, xae_recv_check_pcls/3, xae_recv_reconcile_loop/5, xae_recv_reconcile/5, xae_recv_match_first_arm_d/8, xae_recv_match_loop_d/10, xae_eval_recv_match_d/4, xae_eval_recv_match/3, xae_eval_call_slow/5, xae_hot_unshadowed_p/3, xae_eval_special_d/5, xae_eval_and_d/4, xae_eval_or_d/4, xae_eval_cond_clauses_d/4, xae_eval_case_clauses_d/5, xae_eval_special/4, xae_eval_qq_vec_loop/7, xae_eval_qq/4, xae_proper_list_p/1, xae_thread_bad_head_p/1, xae_thread_validate_step/1, xae_thread_validate_steps/1, xae_thread_build_step/2, xae_eval_thread_steps_d/5, xae_eval_thread_steps/4, xae_eval_raw_d/4, xae_eval_raw/3, xae_eval/2, xae_bmac_wrap_arg/3, xae_bmac_build/7, xae_safe_car/2, xae_safe_cdr/2, xae_b_car/2, xae_b_cdr/2, xae_b_cadr/2, xae_b_cddr/2, xae_b_caar/2, xae_b_cdar/2, xae_b_list/2, xae_b_functionp/2, xae_append_check_prefix/1, xae_append_chk_long_rev/1, xae_b_append/2, xae_nth_walk/2, xae_b_nth/2, xae_b_elt/2, xae_expect_f64/2, xae_add_loop/2, xae_f64_add_loop/2, xae_b_add/2, xae_sub_loop/2, xae_f64_sub_loop/2, xae_b_sub/2, xae_mul_loop/2, xae_f64_mul_loop/2, xae_b_mul/2, xae_b_div/2, xae_b_mod/2, xae_b_lt/2, xae_b_gt/2, xae_b_num_eq/2, xae_b_string_append/2, xae_b_symbol_to_string/2, xae_b_string_eq_at/2, xae_b_string_find/2, xae_check_join_list/1, xae_b_string_join/2, xae_b_funcall/2, xae_b_apply/2, xae_b_read_file/2, xae_b_parse_lisp/2, xae_b_try_parse_lisp/2, xae_b_xa_std_parse_lisp_try/2, xae_fmt_print_items/3, xae_b_print/2, xae_b_print_err/2, xae_b_error/2, xae_b_vec/2, xae_b_bytes_concat/2, xae_b_bytes_patch_u32/2, xae_b_fx_sub/2, xae_b_fx_div/2, xae_b_fx_mod/2, xae_b_spawn/2, xae_b_make_pid/2, xae_b_send/2, xae_b_recv/2, xae_b_recv_timeout/2, xae_b_node_listen/2, xae_b_node_connect/2, xae_mod_alpha_p/1, xae_mod_rest_p/1, xae_mod_valid_seg_loop/3, xae_mod_valid_seg_p/1, xae_mod_valid_name_loop/5, xae_mod_valid_name_p/1, xae_mod_last_slash/3, xae_mod_has_forms_p/1, xae_mod_check_no_slash_sym/2, xae_mod_add_struct_defs/3, xae_mod_add_data_var_defs/3, xae_mod_add_data_vars/4, xae_mod_add_exports_loop/3, xae_mod_field_texpr_p/3, xae_mod_raw_struct_fields/3, xae_mod_scan_body/6, xae_mod_verify_exports/4, xae_mod_macro_names/2, xae_mod_collect_loop/5, xae_mod_parse_only_list/4, xae_mod_parse_imp_opts/6, xae_mod_bind_unqual_keys/6, xae_mod_process_import/6, xae_mod_is_exported_type_p/3, xae_mod_is_adt_ctor_p/3, xae_mod_rw_sym/4, xae_mod_env_tpset/1, xae_mod_env_with_tpset/2, xae_mod_rw_type/3, xae_mod_rw_type_list/4, xae_mod_pat_eval/4, xae_mod_subpat_eval/4, xae_mod_pat_list/4, xae_mod_add_syms_lex/2, xae_mod_rw_bnd_pair/3, xae_mod_rw_bnd_names/2, xae_mod_rw_let_bnds/6, xae_mod_rw_cond_cls/4, xae_mod_rw_case_cls/4, xae_mod_rw_match_cls/5, xae_mod_rw_params/3, xae_mod_rw_params_loop/4, xae_mfl_consume_p/1, xae_mfl_derive_p/1, xae_mfl_lookup_p/1, xae_mfl_memq/2, xae_mfl_name_in_p/2, xae_mfl_names_in_p/2, xae_mfl_quote_form_p/1, xae_mfl_definer_quote_p/1, xae_mfl_sub/4, xae_mfl_list/4, xae_mfl_call_form_p/1, xae_mfl_any_quote_p/1, xae_mfl_lookup_args_in/5, xae_mfl_lookup_args/4, xae_mfl_list_args/3, xae_mfl_qq_loop/4, xae_mfl_clauses/4, xae_mfl_body_clauses/4, xae_mfl_let_bnds/3, xae_mfl_call/7, xae_mfl_expr/4, xae_mfl_body_loop/3, xae_mfl_def_body/1, xae_mfl_specs/2, xae_mfl_has_macro_p/1, xae_mfl_pass/3, xae_mfl_grow/2, xae_mfl_nodes/2, xae_mfl_fix/2, xae_mfl_module/1, xae_mtp_hole_p/1, xae_mtp_hole/3, xae_mtp_opaque/3, xae_mtp_sym/3, xae_mtp_bind/2, xae_mtp_rev_onto/2, xae_mtp_sub/4, xae_mtp_list_loop/5, xae_mtp_list/4, xae_mtp_params_ok/1, xae_mtp_rw_type_list/4, xae_mtp_rw_type/3, xae_mtp_hdr_tps_ok/1, xae_mtp_hdr_ok/1, xae_mtp_hdr_tpset/2, xae_mtp_rw_hdr_list/4, xae_mtp_rw_hdr/3, xae_mtp_rw_ret/4, xae_mtp_params_loop/6, xae_mtp_lambda/4, xae_mtp_def/4, xae_mtp_bnds_ok/1, xae_mtp_bnds_loop/7, xae_mtp_let/4, xae_mtp_bind_form/4, xae_mtp_cond_cls/5, xae_mtp_case_cls/5, xae_mtp_pat_has_hole/1, xae_mtp_pat_syms/2, xae_mtp_match_cls/6, xae_mtp_call_head/3, xae_mtp_expr/4, xae_mtp_def_names/2, xae_mod_tpl_root/3, xae_mod_rw_qq_vec/7, xae_mod_rw_qq/4, xae_mod_rw_csym/4, xae_mod_rw_expr/3, xae_mod_rw_exprs_loop/4, xae_mod_rw_exprs/3, xae_mod_all_types_map/1, xae_mod_collect_typs_unqual/4, xae_mod_lookup_type_arity/4, xae_mod_type_expr_list_p/5, xae_mod_type_expr_p/5, xae_mod_rw_ret_sig/3, xae_mod_rw_contracts_body/4, xae_mod_env_mt/1, xae_mfl_copyset/3, xae_mod_rw_def_form/2, xae_mod_rw_struct_fields/4, xae_mod_rw_data_vars/5, xae_mod_rw_top_hdr/2, xae_mod_rw_def_copy/2, xae_mod_rw_top_list/4, xae_mod_add_privs_for/4, xae_mod_build_privmap_loop/3, xae_mod_priv_of_fn/1, xae_mod_chk_priv_stk/3, xae_mod_enforce_privs_loop/3, xae_expand_modules_with_privs/1, xae_expand_modules/1, xae_prescan_collect_loop/5, xae_prescan_validate_aliases/2, xae_prescan_type_decls_soft/2, xae_prescan_type_decls_loop/2, xae_pv_plen/2, xae_pv_member/2, xae_pv_internal_op_p/1, xae_pv_xa_pfx_p/1, xae_pv_licm_pfx_p/1, xae_pv_bad_bind_p/2, xae_pv_bad_val_sym_p/1, xae_pv_bad_op_head_p/1, xae_pv_forbid/1, xae_pv_case_else_p/1, xae_pv_shape_special_p/1, xae_pv_shape_let_bnds/2, xae_pv_shape_params/1, xae_pv_shape_case_cls/2, xae_pv_shape_cond_cls/1, xae_pv_shape_match_cls/1, xae_pv_shape_form_b/3, xae_pv_shape_form_a/3, xae_pv_shape_form/2, xae_pv_shape_form_c/2, xae_pv_decl/1, xae_pv_decl_list/1, xae_pv_exprs/2, xae_pv_clauses_bodies/1, xae_pv_clauses_all/1, xae_pv_recv_clauses/1, xae_pv_let_bnds/1, xae_pv_syms_or_exprs/2, xae_pv_typed_params/1, xae_pv_param_list_p/1, xae_pv_def_form/1, xae_pv_form_b/3, xae_pv_qq_list/2, xae_pv_qq_vec/4, xae_pv_qq_walk/2, xae_pv_binder_name/1, xae_pv_dup_binders/4, xae_pv_dup_let_bnds/3, xae_pv_case_key_tag/1, xae_pv_case_keys/2, xae_pv_case_dups/2, xae_pv_dup_form/2, xae_pv_form/4, xae_pv_expr/2, xae_prevalidate/1, xae_pvi_qq_list/2, xae_pvi_qq_vec/4, xae_pvi_qq_walk/2, xae_pvi_let_bnds/1, xae_pvi_list/1, xae_pvi_mac_params/1, xae_pvi_def_params/1, xae_pvi_expr/1, xae_pvi_forms/1, xae_eval_forms_loop/3, xae_mac_bind_one/2, xae_mac_bind_ps/2, xae_has_defmacro_p/1, xae_mac_cap_spec_p/1, xae_mac_xam_pfx_p/1, xae_mac_reserved_p/1, xae_mac_mgid_loop/4, xae_mac_mg_collect/2, xae_mac_ids_put/2, xae_mac_derived_p/4, xae_mac_chk_out_loop/6, xae_mac_chk_no_xam/1, xae_mac_parse_params/4, xae_mac_rw_gs_vec/5, xae_mac_rw_gs/3, xae_mac_parse_mg_id/4, xae_mac_mg_ids/2, xae_mac_max_mg/2, xae_mac_uses_code_qq_vec/6, xae_mac_uses_code_qq/4, xae_mac_push_lex/3, xae_mac_uses_let_bnds/5, xae_mac_uses_case_cls/3, xae_mac_uses_match_cls/4, xae_mac_uses_code/2, xae_mac_uses_any/2, xae_mac_collect_set/2, xae_mac_bind_args/5, xae_mac_apply/5, xae_mac_exp_list/7, xae_mac_exp_qq_vec/10, xae_mac_exp_qq/7, xae_mac_exp_let_bnds/9, xae_mac_exp_cond/7, xae_mac_exp_case/7, xae_mac_push_any/2, xae_mac_pat_lex/2, xae_mac_exp_match/8, xae_mac_exp_tsteps/7, xae_mac_exp_expr/7, xae_mac_exp_top_mac/6, xae_mac_exp_params/7, xae_mac_wrap_mtop_onto/3, xae_mac_exp_top_loop/6, xae_mac_def_has_cap_p/1, xae_mac_blocked_pass/3, xae_mac_blocked_closure/2, xae_mac_try_eval/2, xae_mac_prep_wave/4, xae_mac_chk_fn_clash/2, xae_mac_run_waves/3, xae_mod_chk_all_privs_pre/2, xae_nfl_has_f64/1, xae_nfl_push_vec_elems/4, xae_nfl_rev_kids/2, xae_nfl_pk3/6, xae_nfl_list_len/2, xae_nfl_list_tail/1, xae_nfl_pop_n/3, xae_nfl_f64_atom/2, xae_nfl_vec_mode/1, xae_nfl_modes/2, xae_nfl_visit_pair/4, xae_nfl_visit/4, xae_nfl_loop/2, xae_norm_f64_lits/1, xae_mh_copy_form_p/1, xae_mh_strip_loop/2, xae_eval_program/2, xae_b_xa_jit_call/2, xae_b_sys_exec/2, xae_b_proc_spawn/2, xae_b_proc_write/2, xae_b_proc_read_line/2, xae_b_proc_wait/2, xae_pmap_loop/4, xae_b_pmap/2, xae_b_force/2, xae_pmap_vec_loop/6, xae_b_pmap_vec/2, xae_pfold_step/5, xae_pfold_list_loop/5, xae_pfold_elem/3, xae_pfold_idx_loop/8, xae_pfold_k/1, xae_pfold_chunks/11, xae_pfold_run/7, xae_b_pfold/2, xae_b_slice/2, xae_b_slice_eq/2, xae_check_alist/2, xae_b_map_from_pairs/2, xae_check_f64num_list/2, xae_expect_f64vec/2, xae_b_f64_vec_from_list/2, xae_b_f64_vec_axpy/2, xae_expect_i64vec/2, xae_expect_i64_elem/1, xae_check_i64_list/1, xae_b_i64_vec_make/2, xae_b_i64_vec_from_list/2, xae_b_i64_vec_set/2, xae_expect_f32vec/2, xae_expect_i32vec/2, xae_expect_u8vec/2, xae_expect_i32/2, xae_expect_u8/2, xae_check_i32_list/3, xae_check_u8_list/3, xae_check_f32_list/3, xae_b_f32_vec_make/2, xae_b_f32_vec_from_list/2, xae_b_i32_vec_make/2, xae_b_i32_vec_from_list/2, xae_i32_dot_loop/5, xae_b_i32_vec_dot/2, xae_b_u8_vec_make/2, xae_b_u8_vec_from_list/2, xae_b_u8_vec_find/2, xae_b_f64/2, xae_expect_pvec/2, xae_b_xa_pvec_ok_p/2, xae_b_xa_pvec_len/2, xae_b_xa_pvec_ref/2, xae_map_kv_loop/2, xae_b_map/2, xae_b_len/2, xae_b_at/2, xae_b_put/2, xae_b_str/2, xae_b_sym/2, xae_b_int/2, xae_b_byte/2, xae_b_map_get_or/2, xae_b_vec_get_or/2, xae_b_pvec_get_or/2, xae_b_list_head_or/2, xae_probe_native_nest_try/0, xae_try_unwrap/2, xae_b_xa_try/2, xae_dispatch_pure_2/3, xae_dispatch_pure_1/3, xae_dispatch_builtin/3, xae_reg_builtins/2, xae_make_env_ex/1, xae_del_syms/2, xae_make_pure_env/0, xae_make_env/0, xae_make_env_ct/0, xae_try_run_ex/2, xae_try_run/2, xae_try_call/3, xae_try_parse_args/1, xae_assert_ok/3, xae_assert_run_ex/4, xae_assert_run/4, xae_assert_err/3, xae_test_vec/0, xae_test_mv/0, xae_test_fx/0, xae_test_case/0, xae_test_pmap/0, xae_test_bytes/0, xae_test_str/0, xae_test_vis/0, xae_assert_err_msg/4, xae_test_jit/0, xae_test_actor/0, xae_run_dist_node2/3, xae_dist_child_runner/5, xae_test_dist/0, xae_test_dist_try/1, xae_test_dist_at/1, xae_test_sys/0, xae_test_v2/0, xae_test_sprint234/0, xae_run_suite_by_name/1, xae_parity_state_reuse/0, xae_parity_error_wording/0, xae_test_parity/0, xae_parity_wave2_typing/0, xae_run_all_suites/3, xae_run_self_test/0, xae_cli_parse/9, xae_print_result/2, xae_cli_eval_file/5, xae_cli_eval_expr/3, xae_usage_line/0, xa_cli_main/0, al_toplevel/0]).
-export_type([xae_str_list/0, xae_sym_list/0, xae_str_set/0, xae_str_map/0, xae_str_int_map/0, xae_sym_map/0, xae_str_pair/0, xae_lenv/0, xae_tagged_list/0, xae_callable/0, xae_try_res/0, xae_pred/1]).

%% List of strings (escaped chunks, formatted lines, exports, CLI argv, suite names).
-type xae_str_list() :: list(string()).

%% List of symbols (builtin names, parameter lists, symbol key lists).
-type xae_sym_list() :: list(atom()).

%% Set of string keys (type params, alias DFS sets, module export/def sets, lexical shadow sets).
-type xae_str_set() :: #{string() => boolean()}.

%% String-to-string lookup table (module privacy maps).
-type xae_str_map() :: #{string() => string()}.

%% String-to-integer lookup table (module type-arity maps, macro gensym ownership maps).
-type xae_str_int_map() :: #{string() => integer()}.

%% Symbol-keyed table holding arbitrary evaluator values (global bindings, struct/type registry).
-type xae_sym_map() :: #{atom() => any()}.

%% Pair of strings (module prefix and local name).
-type xae_str_pair() :: {string(), string()}.

%% Lexical environment association list mapping bound symbols to runtime values.
-type xae_lenv() :: list({atom(), any()}).

%% Token stream or iterative formatter work stack of tagged items (tag-code . payload).
-type xae_tagged_list() :: list({integer(), any()}).

%% Interpreted callable (closure, builtin, or future) represented as a 0-arg descriptor thunk.
-type xae_callable() :: fun(() -> list()).

%% Result pair from high-level try helpers: (ok-bool . value-or-error-msg).
-type xae_try_res() :: {boolean(), any()}.

%% Polymorphic predicate function type used by higher-order list helpers.
-type xae_pred(A) :: fun((A) -> boolean()).

%% Unforgeable marker tagging normal return values inside catch-return envelopes.
xae_ok_sentinel() ->
    nil.

%% Unforgeable marker tagging (return-val ...) unwind envelopes inside catch-return.
xae_ret_sentinel() ->
    nil.

%% Unforgeable marker tagging raised runtime errors across catch-return boundaries.
xae_err_sentinel() ->
    nil.

%% Unforgeable cons-head marker distinguishing packed multi-values from ordinary lists.
xae_mv_sentinel() ->
    nil.

%% Unforgeable vector-slot-0 marker identifying interpreted future thunks.
xae_future_sentinel() ->
    nil.

%% Unwinds evaluation to the enclosing evaluator boundary with an error envelope.
% -spec xae_raise(string()) -> any().
xae_raise(Msg) ->
    throw({al_return, [fun xae_err_sentinel/0 | Msg]}).

%% Errors the compiled runtime reports WITHOUT a trailing newline (user (error ...) and parse-lisp errors): xa-try must return
%% exactly the same string as compiled code, so these are carried as #(nonl msg) and unwrapped at the boundaries.
% -spec xae_raise_nonl(string()) -> any().
xae_raise_nonl(Msg) ->
    throw({al_return, [fun xae_err_sentinel/0 | al_vec([nonl, Msg])]}).

%% Unwraps the raw error string from either a plain message or a #(nonl msg) wrapper.
xae_err_text(M) ->
    case (is_tuple(M) andalso element(1, M) =:= al_vec) of
        true -> al_at(M, 1);
        false -> M
    end.

%% Recognizes packed multi-value envelopes produced by (values ...) with 2+ results.
% -spec xae_mvp(any()) -> boolean().
xae_mvp(V) ->
    ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= fun xae_mv_sentinel/0)).

%% Truncates a multi-value envelope to its primary (first) value for single-value contexts.
xae_single(V) ->
    case al_truthy(xae_mvp(V)) of
        true -> al_list_head_or(al_cdr(V), nil);
        false -> V
    end.

%% Checks whether an integer fits in Alien's signed 61-bit tagged fixnum range.
xae_fix61p(N) ->
    ((N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Wraps an arbitrary-precision integer modulo 2^61 into signed 61-bit fixnum range.
xae_to_fix61(N) ->
    case al_truthy(xae_fix61p(N)) of
        true -> N;
        false ->
            M = al_mod(N, 2305843009213693952),
            case (M >= 1152921504606846976) of
                true -> (M - 2305843009213693952);
                false -> M
            end
    end.

%% Interpreted closures and builtins are represented as native 0-arg pure closures
%% returning a descriptor vector, so native functionp/vecp/pairp/mapp/pidp/eq/equal
%% all behave with 100% exact parity without tag collisions or escaping effects.
%% Precomputes closure dispatch bitmask: bit0=has-contracts, bit1=has-ptypes, bit2=has-ret-type.
% -spec xae_clo_flags(any(), any(), any(), any(), any()) -> integer().
xae_clo_flags(Reqs, Ens, Decs, Ptypes, Rt) ->
    F0 = case ((not (Reqs =:= nil orelse Reqs =:= [])) orelse (not (Ens =:= nil orelse Ens =:= [])) orelse (not (Decs =:= nil orelse Decs =:= []))) of
        true -> 1;
        false -> 0
    end,
    F1 = case (not (Ptypes =:= nil orelse Ptypes =:= [])) of
        true -> (F0 bor 2);
        false -> F0
    end,
    HasRt = ((not (Rt =:= nil orelse Rt =:= [])) andalso ((Rt =:= "any") orelse (Rt =:= "bool") orelse (not al_truthy(xae_pt_trivial_p(Rt))))),
    case al_truthy(HasRt) of
        true -> (F1 bor 4);
        false -> F1
    end.

%% Builds an interpreted closure carrying contracts plus parameter/return runtime type guards in a uniform 12-slot vector.
% -spec xae_make_clo_t(any(), any(), xae_lenv(), list(), any(), any(), any(), any(), any(), any()) -> xae_callable().
xae_make_clo_t(Params, Body, Lenv, Genv, Name, Reqs, Ens, Decs, Ptypes, Rt) ->
    Desc = al_vec(['xae-clo', Params, Body, Lenv, Genv, Name, Reqs, Ens, Decs, Ptypes, Rt, xae_clo_flags(Reqs, Ens, Decs, Ptypes, Rt)]),
    fun() -> Desc end.

%% Builds an interpreted closure with requires, ensures, and decreases contracts (no runtime type guards).
% -spec xae_make_clo_cd(any(), any(), xae_lenv(), list(), any(), any(), any(), any()) -> xae_callable().
xae_make_clo_cd(Params, Body, Lenv, Genv, Name, Reqs, Ens, Decs) ->
    xae_make_clo_t(Params, Body, Lenv, Genv, Name, Reqs, Ens, Decs, nil, nil).

%% Builds an interpreted closure with requires/ensures contracts and no decreases or type guards.
% -spec xae_make_clo_c(any(), any(), xae_lenv(), list(), any(), any(), any()) -> xae_callable().
xae_make_clo_c(Params, Body, Lenv, Genv, Name, Reqs, Ens) ->
    xae_make_clo_cd(Params, Body, Lenv, Genv, Name, Reqs, Ens, nil).

%% Builds a plain interpreted closure with no contracts or runtime type annotations.
% -spec xae_make_clo(any(), any(), xae_lenv(), list(), any()) -> xae_callable().
xae_make_clo(Params, Body, Lenv, Genv, Name) ->
    xae_make_clo_c(Params, Body, Lenv, Genv, Name, nil, nil).

%% Wraps a builtin name in a zero-arg descriptor closure for uniform functionp/eq parity.
% -spec xae_make_builtin(atom()) -> xae_callable().
xae_make_builtin(Bname) ->
    Desc = al_vec(['xae-builtin', Bname]),
    fun() -> Desc end.

%% Wraps a thunk closure and memoization id in a future descriptor closure.
% -spec xae_make_future_id(integer(), any()) -> xae_callable().
xae_make_future_id(Fid, Val) ->
    Desc = al_vec([fun xae_future_sentinel/0, Val, Fid]),
    fun() -> Desc end.

%% Wraps a restored or uncached thunk in a future descriptor closure with id -1.
% -spec xae_make_future(any()) -> xae_callable().
xae_make_future(Val) ->
    xae_make_future_id(-1, Val).

%% Recognizes interpreted future objects without misclassifying ordinary closures.
% -spec xae_futurep(any()) -> boolean().
xae_futurep(V) ->
    case al_truthy(functionp(V)) of true -> begin
        Desc = V(),
        ((is_tuple(Desc) andalso element(1, Desc) =:= al_vec) andalso (al_len(Desc) >= 2) andalso (al_at(Desc, 0) =:= fun xae_future_sentinel/0))
    end; false -> nil end.

%% genv = (vec bindings node peers crashed is-child structs stash env-id depth ctr chk fcache barrier try-depth nest-try)
%% Reads the global symbol-to-value binding map from evaluator state.
% -spec xae_genv_bindings(list()) -> xae_sym_map().
xae_genv_bindings(Genv) ->
    al_at(Genv, 0).

%% Reads the local distributed-actor node descriptor from evaluator state.
% -spec xae_genv_node(list()) -> any().
xae_genv_node(Genv) ->
    al_at(Genv, 1).

%% Reads the map of connected remote actor peer nodes from evaluator state.
% -spec xae_genv_peers(list()) -> map().
xae_genv_peers(Genv) ->
    al_at(Genv, 2).

%% Reads the set of child actor pids that reported internal crash tags.
% -spec xae_genv_crashed(list()) -> map().
xae_genv_crashed(Genv) ->
    al_at(Genv, 3).

%% Returns whether this evaluator instance runs inside a spawned child actor thread.
% -spec xae_genv_is_child(list()) -> boolean().
xae_genv_is_child(Genv) ->
    al_at(Genv, 4).

%% Reads the struct/ADT descriptor and type-declaration registry from evaluator state.
% -spec xae_genv_structs(list()) -> xae_sym_map().
xae_genv_structs(Genv) ->
    al_at(Genv, 5).

%% Reads the selective-receive mailbox stash of unmatched actor messages.
% -spec xae_genv_stash(list()) -> list(any()).
xae_genv_stash(Genv) ->
    al_at(Genv, 6).

%% Reads the unique environment identity used to detect cross-environment closure calls.
% -spec xae_genv_id(list()) -> any().
xae_genv_id(Genv) ->
    al_at(Genv, 7).

%% Reads the current non-tail evaluation nesting depth for recursion-limit enforcement.
% -spec xae_genv_depth(list()) -> integer().
xae_genv_depth(Genv) ->
    al_at(Genv, 8).

%% Reads whether --check-contracts runtime contract checking is enabled.
% -spec xae_genv_ctr(list()) -> boolean().
xae_genv_ctr(Genv) ->
    al_at(Genv, 9).

%% Reads the (depth . pending-return-types) frame used for O(1)-stack typed tail calls.
% -spec xae_genv_chk(list()) -> any().
xae_genv_chk(Genv) ->
    al_at(Genv, 10).

%% Reads the (next-id . results-map) future memoization cache from evaluator state.
% -spec xae_genv_fcache(list()) -> any().
xae_genv_fcache(Genv) ->
    al_at(Genv, 11).

%% 12: task barrier flag (t while evaluating a pmap/pmap-vec/pfold/force/par-let task body outside any catch-return of that body)
% -spec xae_genv_barrier(list()) -> boolean().
xae_genv_barrier(Genv) ->
    al_at(Genv, 12).

%% Reads the current xa-try nesting depth from evaluator state (0 outside xa-try).
% -spec xae_genv_try_depth(list()) -> integer().
xae_genv_try_depth(Genv) ->
    al_at(Genv, 13).

%% Reads the cached native xa-try nestability probe result (0 unchecked, 1 nestable, -1 not nestable).
% -spec xae_genv_nest_try(list()) -> integer().
xae_genv_nest_try(Genv) ->
    al_at(Genv, 14).

%% Reads the active with-arena nesting depth (capped at 64 for compiled-runtime parity).
% -spec xae_genv_arena_depth(list()) -> integer().
xae_genv_arena_depth(Genv) ->
    al_at(Genv, 15).

%% Returns non-zero once any hot pure builtin has been globally redefined, disabling direct fast paths.
% -spec xae_genv_hot_redef(list()) -> integer().
xae_genv_hot_redef(Genv) ->
    al_at(Genv, 16).

%% Returns updated evaluator state with a replaced global binding map.
% -spec xae_genv_with_bindings(list(), xae_sym_map()) -> list().
xae_genv_with_bindings(Genv, Nb) ->
    al_put(Genv, 0, Nb).

%% Returns updated evaluator state with a replaced local distributed node descriptor.
% -spec xae_genv_with_node(list(), any()) -> list().
xae_genv_with_node(Genv, Nn) ->
    al_put(Genv, 1, Nn).

%% Returns updated evaluator state with a replaced remote actor peer table.
% -spec xae_genv_with_peers(list(), map()) -> list().
xae_genv_with_peers(Genv, Np) ->
    al_put(Genv, 2, Np).

%% Returns updated evaluator state with a replaced crashed-child pid set.
% -spec xae_genv_with_crashed(list(), map()) -> list().
xae_genv_with_crashed(Genv, Nc) ->
    al_put(Genv, 3, Nc).

%% Returns updated evaluator state with a replaced struct/ADT metadata registry.
% -spec xae_genv_with_structs(list(), xae_sym_map()) -> list().
xae_genv_with_structs(Genv, Ns) ->
    al_put(Genv, 5, Ns).

%% Returns updated evaluator state with a replaced selective-receive message stash.
% -spec xae_genv_with_stash(list(), list(any())) -> list().
xae_genv_with_stash(Genv, Nst) ->
    al_put(Genv, 6, Nst).

%% Returns updated evaluator state with a replaced non-tail recursion depth counter.
% -spec xae_genv_with_depth(list(), integer()) -> list().
xae_genv_with_depth(Genv, Nd) ->
    al_put(Genv, 8, Nd).

%% Returns updated evaluator state with contract-checking mode toggled.
% -spec xae_genv_with_ctr(list(), boolean()) -> list().
xae_genv_with_ctr(Genv, Nc) ->
    al_put(Genv, 9, Nc).

%% Returns updated evaluator state with a replaced pending typed-return check frame.
% -spec xae_genv_with_chk(list(), any()) -> list().
xae_genv_with_chk(Genv, Nck) ->
    al_put(Genv, 10, Nck).

%% Returns updated evaluator state with a replaced future memoization cache.
% -spec xae_genv_with_fcache(list(), any()) -> list().
xae_genv_with_fcache(Genv, Nfc) ->
    al_put(Genv, 11, Nfc).

%% Returns updated evaluator state with the parallel-task catch-return barrier flag updated.
% -spec xae_genv_with_barrier(list(), boolean()) -> list().
xae_genv_with_barrier(Genv, Nb) ->
    al_put(Genv, 12, Nb).

%% Returns updated evaluator state with a replaced xa-try nesting depth.
% -spec xae_genv_with_try_depth(list(), integer()) -> list().
xae_genv_with_try_depth(Genv, Td) ->
    al_put(Genv, 13, Td).

%% Returns updated evaluator state with a replaced native xa-try nestability cache flag.
% -spec xae_genv_with_nest_try(list(), integer()) -> list().
xae_genv_with_nest_try(Genv, Nt) ->
    al_put(Genv, 14, Nt).

%% Returns updated evaluator state with the active with-arena nesting depth updated.
% -spec xae_genv_with_arena_depth(list(), integer()) -> list().
xae_genv_with_arena_depth(Genv, Nad) ->
    al_put(Genv, 15, Nad).

%% Searches lexical bindings by symbol identity. Two entries per turn reduce loop overhead on misses.
% -spec xae_lenv_find(K, list({K, V})) -> any().
xae_lenv_find(Sym, Lenv) ->
    case (Lenv =:= nil orelse Lenv =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Lenv),
            Rest = al_cdr(Lenv),
            case (al_car(Ent) =:= Sym) of
                true -> Ent;
                false -> case (Rest =:= nil orelse Rest =:= []) of
                    true -> nil;
                    false -> Next = al_car(Rest),
                    case (al_car(Next) =:= Sym) of
                        true -> Next;
                        false -> xae_lenv_find(Sym, al_cdr(Rest))
                    end
                end
            end
    end.

%% Private missing-binding marker keeps bound nil distinct from an absent global.
xae_unbound_sentinel() ->
    nil.

%% Resolves lexical bindings first and tests absence with one global HAMT lookup.
% -spec xae_env_lookup(atom(), xae_lenv(), list()) -> any().
xae_env_lookup(Sym, Lenv, Genv) ->
    Ent = xae_lenv_find(Sym, Lenv),
    case al_truthy(Ent) of
        true -> al_cdr(Ent);
        false ->
            V = al_map_get_or(xae_genv_bindings(Genv), Sym, fun xae_unbound_sentinel/0),
            case (not (V =:= fun xae_unbound_sentinel/0)) of
                true -> V;
                false -> case (Sym =:= true) of
                    true -> true;
                    false -> xae_raise(("Unbound symbol: " ++ al_str(Sym)))
                end
            end
    end.

%% Returns t iff sym is one of the hot pure builtins eligible for unshadowed direct dispatch in xae-eval-special-d.
% -spec xae_hot_bi_p(atom()) -> boolean().
xae_hot_bi_p(Sym) ->
    case Sym of
        AlCase_1 when AlCase_1 =:= '='; AlCase_1 =:= '-'; AlCase_1 =:= '+'; AlCase_1 =:= '*'; AlCase_1 =:= '<'; AlCase_1 =:= '>'; AlCase_1 =:= '<='; AlCase_1 =:= '>='; AlCase_1 =:= cons; AlCase_1 =:= car; AlCase_1 =:= cdr; AlCase_1 =:= list; AlCase_1 =:= apply; AlCase_1 =:= funcall; AlCase_1 =:= null; AlCase_1 =:= 'not'; AlCase_1 =:= eq; AlCase_1 =:= 'fx+'; AlCase_1 =:= 'fx-'; AlCase_1 =:= 'fx='; AlCase_1 =:= 'fx<'; AlCase_1 =:= 'fx>'; AlCase_1 =:= 'fx<='; AlCase_1 =:= 'fx>='; AlCase_1 =:= 'f64+'; AlCase_1 =:= 'f64-' -> true;
        _ -> nil
    end.

%% Inserts or overwrites a top-level symbol binding in the threaded global environment, invalidating hot-builtin fast paths if needed.
% -spec xae_env_define_global(atom(), any(), list()) -> list().
xae_env_define_global(Sym, Val, Genv) ->
    G1 = xae_genv_with_bindings(Genv, al_put(xae_genv_bindings(Genv), Sym, Val)),
    case ((xae_genv_hot_redef(G1) =:= 0) andalso al_truthy(xae_hot_bi_p(Sym))) of
        true -> al_put(G1, 16, 1);
        false -> G1
    end.

%% Tests whether every element of a proper list satisfies a predicate (tail-recursive).
% -spec xae_list_all_p(xae_pred(A), list(A)) -> boolean().
xae_list_all_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xae_list_all_p(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Tests whether any element of a proper list satisfies a predicate (tail-recursive).
% -spec xae_list_any_p(xae_pred(A), list(A)) -> boolean().
xae_list_any_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> true;
            false -> xae_list_any_p(Pred, al_cdr(Xs))
        end
    end.

%% Maps a function over a proper list using an accumulator (tail-recursive).
% -spec xae_list_map_acc(fun((A) -> B), list(A), list(B)) -> list(B).
xae_list_map_acc(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_list_map_acc(F, al_cdr(Xs), [F(al_car(Xs)) | Acc])
    end.

%% Counts elements of a proper list tail-recursively, returning -1 on improper/dotted tails.
% -spec xae_proper_list_len_loop(any(), integer()) -> integer().
xae_proper_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_proper_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Verifies a value is a proper list and returns its length, raising a formatted error otherwise.
% -spec xae_check_proper_list(any(), string()) -> integer().
xae_check_proper_list(Xs, Who) ->
    N = xae_proper_list_len_loop(Xs, 0),
    case (N < 0) of
        true -> xae_raise((Who ++ ": expected proper list, got " ++ xae_format_sexp(Xs)));
        false -> N
    end.

%% Maps a runtime value to the compiler-parity type name used in error diagnostics.
% -spec xae_type_name(any()) -> string().
xae_type_name(V) ->
    case (V =:= nil orelse V =:= []) of
        true -> "nil";
        false -> case is_number(V) of
            true -> "integer";
            false -> case (is_list(V) andalso V =/= []) of
                true -> "pair";
                false -> case is_list(V) of
                    true -> "string";
                    false -> case is_atom(V) of
                        true -> "symbol";
                        false -> case al_truthy(xae_futurep(V)) of
                            true -> "object";
                            false -> case al_truthy(functionp(V)) of
                                true -> "function";
                                false -> case is_float(V) of
                                    true -> "f64";
                                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                        true -> "vec";
                                        false -> case is_map(V) of
                                            true -> "map";
                                            false -> case al_truthy(slicep(V)) of
                                                true -> "slice";
                                                false -> case is_pid(V) of
                                                    true -> "pid";
                                                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                        true -> "i64-vec";
                                                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                            true -> "f64-vec";
                                                            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                                true -> "f32-vec";
                                                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                                    true -> "i32-vec";
                                                                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                                        true -> "u8-vec";
                                                                        false -> "object"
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

%% Normalizes anonymous lambda/future/empty names to "function" for arity mismatch messages.
% -spec xae_arity_display_name(any()) -> string().
xae_arity_display_name(FnName) ->
    case ((FnName =:= nil orelse FnName =:= []) orelse (FnName =:= "") orelse (FnName =:= "<lambda>") orelse (FnName =:= "<future>")) of
        true -> "function";
        false -> FnName
    end.

%% Raises an exact-arity mismatch error matching the compiled runtime's diagnostic format.
% -spec xae_raise_arity(any(), integer(), integer()) -> any().
xae_raise_arity(FnName, Expected, Got) ->
    xae_raise(("Arity mismatch: " ++ xae_arity_display_name(FnName) ++ " expects " ++ al_str(Expected) ++ case (Expected =:= 1) of
    true -> " argument, got ";
    false -> " arguments, got "
end ++ al_str(Got))).

%% Raises a minimum-arity mismatch error for variadic callables like funcall and apply.
% -spec xae_raise_arity_min(any(), integer(), integer()) -> any().
xae_raise_arity_min(FnName, MinN, Got) ->
    xae_raise(("Arity mismatch: " ++ xae_arity_display_name(FnName) ++ " expects at least " ++ al_str(MinN) ++ case (MinN =:= 1) of
    true -> " argument, got ";
    false -> " arguments, got "
end ++ al_str(Got))).

%% Tests whether a list has strictly more than a threshold number of pairs without scanning the full tail.
% -spec xae_len_gt_p(any(), integer()) -> boolean().
xae_len_gt_p(Xs, Lim) ->
    case (Lim =< 0) of
        true -> (is_list(Xs) andalso Xs =/= []);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_len_gt_p(al_cdr(Xs), al_wrap((Lim - 1)));
            false -> nil
        end
    end.

%% Enforces zero-argument arity for nullary builtins.
xae_arity0(Args, Name) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> xae_raise_arity("function", 0, xae_proper_list_len_loop(Args, 0))
    end.

%% Enforces unary arity and extracts the single argument for 1-arg builtins.
xae_arity1(Args, Name) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
        true -> al_car(Args);
        false -> xae_raise_arity("function", 1, xae_proper_list_len_loop(Args, 0))
    end.

%% Enforces binary arity for 2-arg builtins.
xae_arity2(Args, Name) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args)))) of
        true -> Args;
        false -> xae_raise_arity("function", 2, xae_proper_list_len_loop(Args, 0))
    end.

%% Enforces ternary arity for 3-arg builtins.
xae_arity3(Args, Name) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args))) andalso al_null(al_cdr(al_cdr(al_cdr(Args))))) of
        true -> Args;
        false -> xae_raise_arity("function", 3, xae_proper_list_len_loop(Args, 0))
    end.

%% Enforces 4-argument arity for 4-arg builtins.
xae_arity4(Args, Name) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args))) andalso al_pairp(al_cdr(al_cdr(al_cdr(Args)))) andalso al_null(al_cdr(al_cdr(al_cdr(al_cdr(Args)))))) of
        true -> Args;
        false -> xae_raise_arity("function", 4, xae_proper_list_len_loop(Args, 0))
    end.

%% Validates that a builtin argument is an integer (fixnum or BigInt).
xae_expect_int(V, Name) ->
    case is_number(V) of
        true -> V;
        false -> xae_raise("Expected integer")
    end.

%% Validates that an index argument is a 61-bit fixnum, rejecting BigInt indices for AOT parity.
xae_expect_idx(V, Name) ->
    case (is_number(V) andalso al_truthy(xae_fix61p(V))) of
        true -> V;
        false -> xae_raise("Expected integer")
    end.

%% Validates that a value is an integer within signed 64-bit raw i64 range, raising overflow or type error.
xae_expect_i64(V, Name) ->
    case al_truthy(xae_fix64p(V)) of
        true -> V;
        false -> case is_number(V) of
            true -> xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
            false -> xae_raise(("Type error: expected i64, got " ++ xae_type_name(V)))
        end
    end.

%% Validates that a builtin argument is a string.
xae_expect_str(V, Name) ->
    case is_list(V) of
        true -> V;
        false -> xae_raise("Expected string")
    end.

%% Validates that an argument is a vector, matching compiled runtime error messages per caller builtin.
xae_expect_vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> case ((Name =:= "vec-ref") orelse (Name =:= "vec-set")) of
            true -> xae_raise((Name ++ " expects vec, got " ++ xae_type_name(V)));
            false -> case (Name =:= "vec-len") of
                true -> xae_raise("Index out of bounds");
                false -> case (Name =:= "pmap-vec") of
                    true -> xae_raise("Runtime type error");
                    false -> xae_raise("Expected vector")
                end
            end
        end
    end.

%% Validates that a builtin argument is a map.
xae_expect_map(V, Name) ->
    case is_map(V) of
        true -> V;
        false -> xae_raise("Expected map")
    end.

%% Validates that a builtin argument is an actor pid.
xae_expect_pid(V, Name) ->
    case is_pid(V) of
        true -> V;
        false -> xae_raise("Expected pid")
    end.

%% Validates that a builtin argument is a byte slice.
xae_expect_slice(V, Name) ->
    case al_truthy(slicep(V)) of
        true -> V;
        false -> xae_raise("Expected slice")
    end.

%% Validates that an argument is numeric (f64 or integer) with caller-specific type error parity.
xae_expect_f64num(V, Name) ->
    case (is_float(V) orelse is_number(V)) of
        true -> V;
        false -> case ((Name =:= "f64-vec-from-list") orelse (Name =:= "f64-vec-set")) of
            true -> xae_raise(("expected an f64 value, got " ++ xae_type_name(V)));
            false -> xae_raise("Expected integer")
        end
    end.

%% Validates that a proper list contains only strings.
xae_check_str_list(Xs, Who) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_expect_str(al_car(Xs), Who),
            xae_check_str_list(al_cdr(Xs), Who);
            false -> xae_raise((Who ++ " expects proper list of strings"))
        end
    end.

%% Validates string elements for >1030-arg string-append calls with compiler-parity diagnostics.
xae_check_str_list_long(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case is_list(al_car(Xs)) of
                true -> xae_check_str_list_long(al_cdr(Xs));
                false -> xae_raise(("string-append expects strings, got " ++ xae_type_name(al_car(Xs))))
            end;
            false -> xae_raise("Expected string")
        end
    end.

%% Validates that a proper list contains only symbols (used by export and macro forms).
xae_check_sym_list(Xs, Who) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case is_atom(al_car(Xs)) of
                true -> xae_check_sym_list(al_cdr(Xs), Who);
                false -> xae_raise((Who ++ " expects symbol, got " ++ xae_format_sexp(al_car(Xs))))
            end;
            false -> xae_raise((Who ++ " expects proper list of symbols"))
        end
    end.

%% Maps escapable ASCII control/quote/backslash byte codes to their Lisp string-literal escapes.
% -spec xae_esc_char(integer(), string()) -> string().
xae_esc_char(Cc, Ch) ->
    case Cc of
        92 -> "\\\\";
        34 -> "\\\"";
        10 -> "\\n";
        9 -> "\\t";
        13 -> "\\r";
        _ -> Ch
    end.

%% Tail-recursively scans string bytes and wraps the escaped text in double quotes.
% -spec xae_esc_loop(string(), integer(), integer(), xae_str_list()) -> string().
xae_esc_loop(S, Idx, Lim, Acc) ->
    case (Idx >= Lim) of
        true -> bytes_concat(lists:reverse(["\"" | Acc]));
        false ->
            Cc = al_at(S, Idx),
            Rep = case ((Cc =:= 92) orelse (Cc =:= 34) orelse (Cc =:= 10) orelse (Cc =:= 9) orelse (Cc =:= 13)) of
                true -> xae_esc_char(Cc, "");
                false -> string_ref(S, Idx)
            end,
            xae_esc_loop(S, al_wrap((Idx + 1)), Lim, [Rep | Acc])
    end.

%% Formats a string as a double-quoted Lisp literal with standard backslash escapes.
% -spec xae_escape_str(string()) -> string().
xae_escape_str(S) ->
    xae_esc_loop(S, 0, al_len(S), ["\""]).

%% Recognizes 2-element (quote x) lists so the formatter prints them using shorthand 'x syntax.
% -spec xae_is_quote_form(any()) -> boolean().
xae_is_quote_form(V) ->
    ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= quote) andalso al_pairp(al_cdr(V)) andalso al_null(al_cdr(al_cdr(V)))).

%% Splits a pair chain into reversed proper elements and its final tail (nil or dotted cdr).
% -spec xae_collect_list(any(), list(any())) -> {list(any()), any()}.
xae_collect_list(Cur, Acc) ->
    case (is_list(Cur) andalso Cur =/= []) of
        true -> xae_collect_list(al_cdr(Cur), [al_car(Cur) | Acc]);
        false -> [Acc | Cur]
    end.

%% Pushes reversed list elements separated by spaces onto the iterative formatter work stack.
% -spec xae_push_rev_elems(list(any()), xae_tagged_list()) -> xae_tagged_list().
xae_push_rev_elems(Relems, Stk) ->
    case (Relems =:= nil orelse Relems =:= []) of
        true -> Stk;
        false ->
            S1 = [[1 | al_car(Relems)] | Stk],
            Nxt = al_cdr(Relems),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false -> xae_push_rev_elems(Nxt, [[0 | " "] | S1])
            end
    end.

%% Pushes vector elements in index order separated by spaces onto the iterative formatter stack.
% -spec xae_push_vec_elems(list(), integer(), xae_tagged_list()) -> xae_tagged_list().
xae_push_vec_elems(V, Idx, Stk) ->
    case (Idx < 0) of
        true -> Stk;
        false ->
            S1 = [[1 | al_at(V, Idx)] | Stk],
            case (Idx =:= 0) of
                true -> S1;
                false -> xae_push_vec_elems(V, al_wrap((Idx - 1)), [[0 | " "] | S1])
            end
    end.

%% Stack-driven iterative S-expression serializer matching native format-sexp plus #<fn>/#<future>.
% -spec xae_fmt_loop(xae_tagged_list(), xae_str_list()) -> string().
xae_fmt_loop(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> bytes_concat(lists:reverse(Out));
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            Item = al_cdr(Top),
            case (Tag =:= 0) of
                true -> xae_fmt_loop(Rem, [Item | Out]);
                false -> case (Item =:= nil orelse Item =:= []) of
                    true -> xae_fmt_loop(Rem, ["nil" | Out]);
                    false -> case is_atom(Item) of
                        true -> xae_fmt_loop(Rem, [xa_std_sym_repr(al_str(Item)) | Out]);
                        false -> case is_number(Item) of
                            true -> xae_fmt_loop(Rem, [al_str(Item) | Out]);
                            false -> case is_list(Item) of
                                true -> xae_fmt_loop(Rem, [xae_escape_str(Item) | Out]);
                                false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                                    true -> N = al_len(Item),
                                    S1 = [[0 | ")"] | Rem],
                                    S2 = xae_push_vec_elems(Item, al_wrap((N - 1)), S1),
                                    xae_fmt_loop(S2, ["#(" | Out]);
                                    false -> case is_map(Item) of
                                        true -> xae_fmt_loop(Rem, [("#<map:" ++ al_str(al_len(Item)) ++ ">") | Out]);
                                        false -> case is_pid(Item) of
                                            true -> xae_fmt_loop(Rem, [format_sexp(Item) | Out]);
                                            false -> case is_float(Item) of
                                                true -> xae_fmt_loop(Rem, [al_str(Item) | Out]);
                                                false -> case ((is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec)) of
                                                    true -> xae_fmt_loop(Rem, [format_sexp(Item) | Out]);
                                                    false -> case al_truthy(slicep(Item)) of
                                                        true -> xae_fmt_loop(Rem, [xae_escape_str(al_str(Item)) | Out]);
                                                        false -> case al_truthy(functionp(Item)) of
                                                            true -> xae_fmt_loop(Rem, [case al_truthy(xae_futurep(Item)) of
    true -> "#<future>";
    false -> "#<fn>"
end | Out]);
                                                            false -> case (is_list(Item) andalso Item =/= []) of
                                                                true -> case al_truthy(xae_is_quote_form(Item)) of
                                                                    true -> xae_fmt_loop([[1 | al_car(al_cdr(Item))] | Rem], ["'" | Out]);
                                                                    false ->
                                                                        Col = xae_collect_list(Item, nil),
                                                                        Relems = al_car(Col),
                                                                        Tail = al_cdr(Col),
                                                                        S1_1 = [[0 | ")"] | Rem],
                                                                        S2_1 = case (Tail =:= nil orelse Tail =:= []) of
                                                                            true -> S1_1;
                                                                            false -> [[0 | " . "] | [[1 | Tail] | S1_1]]
                                                                        end,
                                                                        S3 = xae_push_rev_elems(Relems, S2_1),
                                                                        xae_fmt_loop(S3, ["(" | Out])
                                                                end;
                                                                false -> xae_fmt_loop(Rem, ["#<obj>" | Out])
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

%% Formats any Alien runtime value into its canonical S-expression string representation.
% -spec xae_format_sexp(any()) -> string().
xae_format_sexp(Val) ->
    xae_fmt_loop([[1 | Val]], nil).

%% Tail-recursively builds an indentation string using 8-space chunks to minimize consing.
% -spec xae_spaces_loop(integer(), xae_str_list()) -> string().
xae_spaces_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 8) of
            true -> xae_spaces_loop(al_wrap((N - 8)), ["        " | Acc]);
            false -> xae_spaces_loop(al_wrap((N - 1)), [" " | Acc])
        end
    end.

%% Returns a string of n ASCII spaces for pretty-printer indentation.
% -spec xae_spaces(integer()) -> string().
xae_spaces(N) ->
    xae_spaces_loop(N, nil).

%% Formats a list of values with xae-format-sexp joined by a fixed separator string.
% -spec xae_fmt_list_sep(list(any()), string(), xae_str_list()) -> string().
xae_fmt_list_sep(Xs, Sep, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = xae_format_sexp(al_car(Xs)),
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> bytes_concat(lists:reverse([S | Acc]));
                false -> xae_fmt_list_sep(Nxt, Sep, [Sep | [S | Acc]])
            end
    end.

%% Formats each sub-form with xae-format-pretty prefixed by a newline-plus-indent pad.
% -spec xae_fmt_pretty_items(list(any()), integer(), string(), xae_str_list()) -> string().
xae_fmt_pretty_items(Xs, Ind, Pad, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = (Pad ++ xae_format_pretty(al_car(Xs), Ind)),
            xae_fmt_pretty_items(al_cdr(Xs), Ind, Pad, [S | Acc])
    end.

%% 88-column pretty printer for def/let/par-let/if/progn forms matching native format-program.
% -spec xae_format_pretty(any(), integer()) -> string().
xae_format_pretty(Val, Ind) ->
    case ((is_list(Val) andalso Val =/= []) andalso ((al_car(Val) =:= defun) orelse (al_car(Val) =:= 'defun-local') orelse (al_car(Val) =:= def) orelse (al_car(Val) =:= 'def-'))) of
        true ->
            N = xae_proper_list_len_loop(Val, 0),
            case (N >= 4) of
                true ->
                    Kw = al_str(al_car(Val)),
                    Nm = xae_format_sexp(al_nth(1, Val)),
                    Ps = al_nth(2, Val),
                    Pstr = xae_format_sexp(Ps),
                    Body = al_cdr(al_cdr(al_cdr(Val))),
                    Hdr = ("(" ++ Kw ++ " " ++ Nm ++ " " ++ Pstr),
                    Flat = (Hdr ++ " " ++ xae_fmt_list_sep(Body, " ", nil) ++ ")"),
                    case (al_wrap((al_len(Flat) + Ind)) =< 88) of
                        true -> Flat;
                        false ->
                            Nind = al_wrap((Ind + 2)),
                            Pad = ("\n" ++ xae_spaces(Nind)),
                            (Hdr ++ xae_fmt_pretty_items(Body, Nind, Pad, nil) ++ ")")
                    end;
                false -> xae_format_sexp(Val)
            end;
        false ->
            Flat_1 = xae_format_sexp(Val),
            case ((al_wrap((al_len(Flat_1) + Ind)) =< 88) orelse (not (is_list(Val) andalso Val =/= []))) of
                true -> Flat_1;
                false ->
                    N_1 = xae_proper_list_len_loop(Val, 0),
                    case (N_1 < 0) of
                        true -> Flat_1;
                        false ->
                            Hd = al_car(Val),
                            Nind_1 = al_wrap((Ind + 2)),
                            Pad_1 = ("\n" ++ xae_spaces(Nind_1)),
                            case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso (N_1 >= 3) andalso al_pairp(al_nth(1, Val))) of
                                true -> Kw_1 = al_str(Hd),
                                Bnds = al_nth(1, Val),
                                Bindind = al_wrap((Ind + case (Hd =:= 'let') of
    true -> 6;
    false -> 10
end)),
                                Bpad = ("\n" ++ xae_spaces(Bindind)),
                                FirstB = xae_format_pretty(al_car(Bnds), Bindind),
                                RestB = xae_fmt_pretty_items(al_cdr(Bnds), Bindind, Bpad, nil),
                                Body_1 = al_cdr(al_cdr(Val)),
                                ("(" ++ Kw_1 ++ " (" ++ FirstB ++ RestB ++ ")" ++ xae_fmt_pretty_items(Body_1, Nind_1, Pad_1, nil) ++ ")");
                                false -> case ((Hd =:= 'if') andalso ((N_1 =:= 3) orelse (N_1 =:= 4))) of
                                    true -> Tst = xae_format_pretty(al_nth(1, Val), al_wrap((Ind + 4))),
                                    Thn = xae_format_pretty(al_nth(2, Val), Nind_1),
                                    case (N_1 =:= 4) of
                                        true -> ("(if " ++ Tst ++ Pad_1 ++ Thn ++ Pad_1 ++ xae_format_pretty(al_nth(3, Val), Nind_1) ++ ")");
                                        false -> ("(if " ++ Tst ++ Pad_1 ++ Thn ++ ")")
                                    end;
                                    false -> case ((Hd =:= progn) andalso (N_1 >= 2)) of
                                        true -> ("(progn" ++ xae_fmt_pretty_items(al_cdr(Val), Nind_1, Pad_1, nil) ++ ")");
                                        false -> Flat_1
                                    end
                                end
                            end
                    end
            end
    end.

%% Formats top-level forms separated by blank lines with a single trailing newline.
% -spec xae_format_program_loop(list(any()), xae_str_list()) -> string().
xae_format_program_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> bytes_concat(lists:reverse(["\n" | Acc]));
        false ->
            S = xae_format_pretty(al_car(Forms), 0),
            Nxt = al_cdr(Forms),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> xae_format_program_loop(Nxt, [S | Acc]);
                false -> xae_format_program_loop(Nxt, ["\n\n" | [S | Acc]])
            end
    end.

%% Validates a proper list of forms and pretty-prints them as a complete Alien source file.
% -spec xae_format_program(any()) -> string().
xae_format_program(Forms) ->
    xae_check_proper_list(Forms, "format-program"),
    case (Forms =:= nil orelse Forms =:= []) of
        true -> "";
        false -> xae_format_program_loop(Forms, nil)
    end.

%% Tests whether an ASCII byte code is S-expression whitespace (space, tab, LF, CR).
% -spec xae_is_ws(integer()) -> boolean().
xae_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Tests whether an ASCII byte code terminates an unquoted atom token.
% -spec xae_is_delim(integer()) -> boolean().
xae_is_delim(Cc) ->
    case xae_is_ws(Cc) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((Cc =:= 40) orelse (Cc =:= 41) orelse (Cc =:= 59) orelse (Cc =:= 34) orelse (Cc =:= 39) orelse (Cc =:= 44) orelse (Cc =:= 96)) end.

%% Advances the scanner index past a semicolon line comment up to the terminating newline or EOF.
% -spec xae_skip_comment(string(), integer(), integer()) -> integer().
xae_skip_comment(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false -> case (al_at(S, Idx) =:= 10) of
            true -> Idx;
            false -> xae_skip_comment(S, al_wrap((Idx + 1)), N)
        end
    end.

%% Advances the scanner index across an unquoted symbol or numeric atom until the next delimiter.
% -spec xae_scan_atom(string(), integer(), integer()) -> integer().
xae_scan_atom(S, Idx, N) ->
    case (Idx >= N) of
        true -> Idx;
        false -> case al_truthy(xae_is_delim(al_at(S, Idx))) of
            true -> Idx;
            false -> xae_scan_atom(S, al_wrap((Idx + 1)), N)
        end
    end.

%% Translates backslash escape characters inside string and |symbol| literals.
% -spec xae_unesc_char(integer(), string()) -> string().
xae_unesc_char(Cc, Ch) ->
    case Cc of
        110 -> "\n";
        116 -> "\t";
        114 -> "\r";
        34 -> "\"";
        92 -> "\\";
        _ -> Ch
    end.

%% Scans a quoted string or |...| escaped symbol until its matching terminator, raising on EOF.
% -spec xae_scan_str(string(), integer(), integer(), integer(), xae_str_list(), integer()) -> {integer(), string()}.
xae_scan_str(S, Idx, N, SegStart, Acc, Term) ->
    case (Idx >= N) of
        true ->
            xae_raise(case (Term =:= 34) of
    true -> "Unterminated string literal";
    false -> "Unterminated |symbol|"
end);
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= Term) of
                true -> Acc2 = case (Idx > SegStart) of
                    true -> [al_sub(S, SegStart, Idx) | Acc];
                    false -> Acc
                end,
                [al_wrap((Idx + 1)) | bytes_concat(lists:reverse(Acc2))];
                false -> case ((Cc =:= 92) andalso (al_wrap((Idx + 1)) < N)) of
                    true -> Acc2_1 = case (Idx > SegStart) of
                        true -> [al_sub(S, SegStart, Idx) | Acc];
                        false -> Acc
                    end,
                    Ncc = al_at(S, al_wrap((Idx + 1))),
                    Rep = case ((Ncc =:= 110) orelse (Ncc =:= 116) orelse (Ncc =:= 114) orelse (Ncc =:= 34) orelse (Ncc =:= 92)) of
                        true -> xae_unesc_char(Ncc, "");
                        false -> string_ref(S, al_wrap((Idx + 1)))
                    end,
                    xae_scan_str(S, al_wrap((Idx + 2)), N, al_wrap((Idx + 2)), [Rep | Acc2_1], Term);
                    false -> xae_scan_str(S, al_wrap((Idx + 1)), N, SegStart, Acc, Term)
                end
            end
    end.

%% Token kinds: 1=LPAREN, 2=RPAREN, 3=QUOTE, 4=STR, 5=ATOM, 6=HASH_LPAREN, 7=QUASIQUOTE, 8=UNQUOTE, 9=UNQUOTE_SPLICING, 10=|SYMBOL|
%% Lexes Alien source text into tagged tokens covering parens, #(...), quotes, strings, |syms|, and atoms.
% -spec xae_tok_loop(string(), integer(), integer(), xae_tagged_list()) -> xae_tagged_list().
xae_tok_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false ->
            Cc = al_at(S, Idx),
            case al_truthy(xae_is_ws(Cc)) of
                true -> xae_tok_loop(S, al_wrap((Idx + 1)), N, Acc);
                false -> case (Cc =:= 59) of
                    true -> xae_tok_loop(S, xae_skip_comment(S, al_wrap((Idx + 1)), N), N, Acc);
                    false -> case ((Cc =:= 35) andalso (al_wrap((Idx + 1)) < N) andalso (al_at(S, al_wrap((Idx + 1))) =:= 40)) of
                        true -> xae_tok_loop(S, al_wrap((Idx + 2)), N, [[6] | Acc]);
                        false -> case (Cc =:= 40) of
                            true -> xae_tok_loop(S, al_wrap((Idx + 1)), N, [[1] | Acc]);
                            false -> case (Cc =:= 41) of
                                true -> xae_tok_loop(S, al_wrap((Idx + 1)), N, [[2] | Acc]);
                                false -> case (Cc =:= 39) of
                                    true -> xae_tok_loop(S, al_wrap((Idx + 1)), N, [[3] | Acc]);
                                    false -> case (Cc =:= 96) of
                                        true -> xae_tok_loop(S, al_wrap((Idx + 1)), N, [[7] | Acc]);
                                        false -> case (Cc =:= 44) of
                                            true -> case ((al_wrap((Idx + 1)) < N) andalso (al_at(S, al_wrap((Idx + 1))) =:= 64)) of
                                                true -> xae_tok_loop(S, al_wrap((Idx + 2)), N, [[9] | Acc]);
                                                false -> xae_tok_loop(S, al_wrap((Idx + 1)), N, [[8] | Acc])
                                            end;
                                            false -> case (Cc =:= 34) of
                                                true -> Res = xae_scan_str(S, al_wrap((Idx + 1)), N, al_wrap((Idx + 1)), nil, 34),
                                                xae_tok_loop(S, al_car(Res), N, [[4 | al_cdr(Res)] | Acc]);
                                                false -> case (Cc =:= 124) of
                                                    true -> Res_1 = xae_scan_str(S, al_wrap((Idx + 1)), N, al_wrap((Idx + 1)), nil, 124),
                                                    xae_tok_loop(S, al_car(Res_1), N, [[10 | al_cdr(Res_1)] | Acc]);
                                                    false -> End = xae_scan_atom(S, Idx, N),
                                                    xae_tok_loop(S, End, N, [[5 | al_sub(S, Idx, End)] | Acc])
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

%% Checks whether every byte in a string slice is an ASCII decimal digit.
% -spec xae_all_digits(string(), integer(), integer()) -> boolean().
xae_all_digits(S, Idx, N) ->
    case (Idx >= N) of
        true -> true;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc < 48) orelse (Cc > 57)) of
                true -> nil;
                false -> xae_all_digits(S, al_wrap((Idx + 1)), N)
            end
    end.

%% Recognizes optional-minus decimal integer literals for exact Fixnum/BigInt parsing.
% -spec xae_is_int_str(string()) -> boolean().
xae_is_int_str(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false ->
            C0 = al_at(S, 0),
            case ((C0 =:= 45) andalso (N > 1)) of
                true -> xae_all_digits(S, 1, N);
                false -> xae_all_digits(S, 0, N)
            end
    end.

%% f64 literal token: [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent (1.5 -0.5 1e5 1.0e+22);
%% "1." ".5" "1e" "e5" "1.2.3" "0x1f" "a.b" stay symbols. Same grammar as the runtime reader / xa-std-fl-lit-p.
%% Advances past a run of ASCII decimal digits while matching the f64 literal grammar.
% -spec xae_fl_digits(string(), integer(), integer()) -> integer().
xae_fl_digits(S, I, N) ->
    case (I >= N) of
        true -> I;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xae_fl_digits(S, (I + 1), N);
                false -> I
            end
    end.

%% Parses an optional [eE][+-]?D+ float exponent suffix, returning -1 if the exponent has no digits.
% -spec xae_fl_exp_end(string(), integer(), integer()) -> integer().
xae_fl_exp_end(S, I, N) ->
    case ((I < N) andalso ((al_at(S, I) =:= 101) orelse (al_at(S, I) =:= 69))) of
        true ->
            J = case (((I + 1) < N) andalso ((al_at(S, (I + 1)) =:= 45) orelse (al_at(S, (I + 1)) =:= 43))) of
                true -> (I + 2);
                false -> (I + 1)
            end,
            K = xae_fl_digits(S, J, N),
            case (K =:= J) of
                true -> -1;
                false -> K
            end;
        false -> I
    end.

%% Validates the runtime f64 literal grammar so invalid forms like 1. or .5 remain symbols.
% -spec xae_fl_lit_p(string()) -> boolean().
xae_fl_lit_p(S) ->
    N = al_len(S),
    C0 = case (N > 0) of
        true -> al_at(S, 0);
        false -> 0
    end,
    I1 = case ((C0 =:= 45) orelse (C0 =:= 43)) of
        true -> 1;
        false -> 0
    end,
    E1 = xae_fl_digits(S, I1, N),
    case (E1 =:= I1) of
        true -> nil;
        false ->
            Dot = ((E1 < N) andalso (al_at(S, E1) =:= 46)),
            E2 = case al_truthy(Dot) of
                true -> xae_fl_digits(S, (E1 + 1), N);
                false -> E1
            end,
            case (al_truthy(Dot) andalso (E2 =:= (E1 + 1))) of
                true -> nil;
                false ->
                    E3 = xae_fl_exp_end(S, E2, N),
                    case (E3 =:= N) of true -> case Dot of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (E3 > E2) end; false -> nil end
            end
    end.

%% Converts a bare atom token into nil, t, Fixnum/BigInt, f64, dotted-pair sentinel, or symbol.
% -spec xae_parse_atom(string()) -> any().
xae_parse_atom(S) ->
    Low = string:lowercase(S),
    case (Low =:= "nil") of
        true -> nil;
        false -> case (Low =:= "t") of
            true -> true;
            false -> case al_truthy(xae_is_int_str(S)) of
                true -> al_int(S);
                false -> case al_truthy(xae_fl_lit_p(S)) of
                    true -> al_f64(S);
                    false -> case (S =:= ".") of
                        true -> xae_dot_marker();
                        false -> al_sym(S)
                    end
                end
            end
        end
    end.

%% Applies stacked prefix reader macros (', `, ,, ,@) around a parsed datum from innermost outward.
% -spec xae_wrap_quotes(any(), list(integer())) -> any().
xae_wrap_quotes(Val, Qs) ->
    case (Qs =:= nil orelse Qs =:= []) of
        true -> Val;
        false ->
            Q = al_car(Qs),
            case (Q =:= 7) of
                true -> xae_wrap_quotes([quasiquote, Val], al_cdr(Qs));
                false -> case (Q =:= 8) of
                    true -> xae_wrap_quotes([unquote, Val], al_cdr(Qs));
                    false -> case (Q =:= 9) of
                        true -> xae_wrap_quotes(['unquote-splicing', Val], al_cdr(Qs));
                        false -> xae_wrap_quotes([quote, Val], al_cdr(Qs))
                    end
                end
            end
    end.

%% A bare unescaped "." token is the dotted-pair marker (an f64 NaN: no token can produce one); the quoted tokens |.| and
%% (quote .) are ordinary symbols. A marker that is not the penultimate item of a list turns back into the symbol '.
% -spec xae_dot_marker() -> float().
xae_dot_marker() ->
    (0.0 / 0.0).

%% Detects the NaN dotted-pair sentinel produced exclusively by an unescaped bare "." token.
% -spec xae_dot_p(any()) -> boolean().
xae_dot_p(X) ->
    (is_float(X) andalso (not (X == X))).

%% Converts a non-structural dotted-pair sentinel back into the ordinary symbol '.
xae_undot(X) ->
    case al_truthy(xae_dot_p(X)) of
        true -> '.';
        false -> X
    end.

%% Reverses accumulated frame elements while restoring any non-structural dot sentinels to symbols.
% -spec xae_fix_dots(list(any()), list(any())) -> list(any()).
xae_fix_dots(Ritems, Acc) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Acc;
        false -> xae_fix_dots(al_cdr(Ritems), [xae_undot(al_car(Ritems)) | Acc])
    end.

%% Reverses elements before a penultimate dot onto the dotted tail cdr.
% -spec xae_build_dotted_rev(list(any()), any()) -> any().
xae_build_dotted_rev(Ritems, Acc) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Acc;
        false -> xae_build_dotted_rev(al_cdr(Ritems), [xae_undot(al_car(Ritems)) | Acc])
    end.

%% Checks whether a reversed frame ends with the valid dotted-pair pattern (a ... . b).
% -spec xae_has_dot_penult(list(any())) -> boolean().
xae_has_dot_penult(Ritems) ->
    case (is_list(Ritems) andalso Ritems =/= []) of true -> case al_pairp(al_cdr(Ritems)) of true -> case al_pairp(al_cdr(al_cdr(Ritems))) of true -> xae_dot_p(al_car(al_cdr(Ritems))); false -> nil end; false -> nil end; false -> nil end.

%% Finalizes a closed list or #(...) vector frame, rejecting dotted pairs inside vector literals.
% -spec xae_close_frame(integer(), list(any())) -> any().
xae_close_frame(Fkind, Ritems) ->
    case (Fkind =:= 2) of
        true -> case al_truthy(xae_has_dot_penult(Ritems)) of
            true -> xae_raise("Dotted pair syntax not allowed inside vector literal");
            false -> al_apply(vec, xae_fix_dots(Ritems, nil))
        end;
        false -> case al_truthy(xae_has_dot_penult(Ritems)) of
            true -> xae_build_dotted_rev(al_cdr(al_cdr(Ritems)), xae_undot(al_car(Ritems)));
            false -> xae_fix_dots(Ritems, nil)
        end
    end.

%% Wraps a completed datum in any pending prefix quotes and appends it to the active parser frame.
% -spec xae_parse_attach(any(), list(list(any())), list(integer()), list(list(integer())), xae_tagged_list()) -> list(any()).
xae_parse_attach(Val, Stk, Kstk, Qstk, Toks) ->
    Qs = al_car(Qstk),
    W = xae_wrap_quotes(case (not (Qs =:= nil orelse Qs =:= [])) of
    true -> xae_undot(Val);
    false -> Val
end, Qs),
    Nstk = [[W | al_car(Stk)] | al_cdr(Stk)],
    Nqstk = [nil | al_cdr(Qstk)],
    xae_parse_loop(Toks, Nstk, Kstk, Nqstk).

%% kstk kinds: 0=TOP, 1=LIST, 2=VEC
%% Iterative shift-reduce S-expression parser enforcing balanced frames, quotes, and dotted-pair rules.
% -spec xae_parse_loop(xae_tagged_list(), list(list(any())), list(integer()), list(list(integer()))) -> list(any()).
xae_parse_loop(Toks, Stk, Kstk, Qstk) ->
    case (Toks =:= nil orelse Toks =:= []) of
        true ->
            case (al_pairp(al_cdr(Stk)) orelse (not al_null(al_car(Qstk)))) of
                true -> xae_raise("Unclosed '(' or '#(' or dangling quote");
                false -> xae_fix_dots(al_car(Stk), nil)
            end;
        false ->
            Tok = al_car(Toks),
            Rem = al_cdr(Toks),
            Kind = al_car(Tok),
            Val = al_cdr(Tok),
            case Kind of
                3 -> xae_parse_loop(Rem, Stk, Kstk, [[3 | al_car(Qstk)] | al_cdr(Qstk)]);
                7 -> xae_parse_loop(Rem, Stk, Kstk, [[7 | al_car(Qstk)] | al_cdr(Qstk)]);
                8 -> xae_parse_loop(Rem, Stk, Kstk, [[8 | al_car(Qstk)] | al_cdr(Qstk)]);
                9 -> xae_parse_loop(Rem, Stk, Kstk, [[9 | al_car(Qstk)] | al_cdr(Qstk)]);
                1 -> xae_parse_loop(Rem, [nil | Stk], [1 | Kstk], [nil | Qstk]);
                6 -> xae_parse_loop(Rem, [nil | Stk], [2 | Kstk], [nil | Qstk]);
                2 -> case al_null(al_cdr(Stk)) of
                    true -> xae_raise("Unexpected ')'");
                    false -> case (not al_null(al_car(Qstk))) of
                        true -> xae_raise("Dangling quote before ')'");
                        false -> Closed = xae_close_frame(al_car(Kstk), al_car(Stk)),
                        xae_parse_attach(Closed, al_cdr(Stk), al_cdr(Kstk), al_cdr(Qstk), Rem)
                    end
                end;
                4 -> xae_parse_attach(Val, Stk, Kstk, Qstk, Rem);
                10 -> xae_parse_attach(al_sym(Val), Stk, Kstk, Qstk, Rem);
                _ -> xae_parse_attach(xae_parse_atom(Val), Stk, Kstk, Qstk, Rem)
            end
    end.

%% The compiler merges identical string / BigInt literals into one constant, so
%% (eq "ab" "ab") is t in compiled code: intern literals per source text.
% -spec xae_intern_toks(xae_tagged_list(), map(), xae_tagged_list()) -> xae_tagged_list().
xae_intern_toks(Toks, M, Acc) ->
    case (Toks =:= nil orelse Toks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Tok = al_car(Toks),
            Kind = al_car(Tok),
            Val = al_cdr(Tok),
            case (Kind =:= 4) of
                true -> Hit = maps:get(Val, M, nil),
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> xae_intern_toks(al_cdr(Toks), al_put(M, Val, [Val]), [Tok | Acc]);
                    false -> xae_intern_toks(al_cdr(Toks), M, [[4 | al_car(Hit)] | Acc])
                end;
                false -> case ((Kind =:= 5) andalso (al_len(Val) >= 19) andalso al_truthy(xae_is_int_str(Val))) of
                    true -> N = al_int(Val),
                    Key = [big, Val],
                    Hit_1 = maps:get(Key, M, nil),
                    case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                        true -> xae_intern_toks(al_cdr(Toks), al_put(M, Key, [N]), [[4 | N] | Acc]);
                        false -> xae_intern_toks(al_cdr(Toks), M, [[4 | al_car(Hit_1)] | Acc])
                    end;
                    false -> xae_intern_toks(al_cdr(Toks), M, [Tok | Acc])
                end
            end
    end.

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
% -spec xae_skip_shebang(string(), integer()) -> integer().
xae_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = xae_skip_comment(S, 2, N),
            case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end;
        false -> 0
    end.

%% Tokenizes, interns string/BigInt literals for eq parity, and parses Alien source into a form list.
% -spec xae_parse_lisp(string()) -> list(any()).
xae_parse_lisp(Src) ->
    N = al_len(Src),
    Start = xae_skip_shebang(Src, N),
    Toks = xae_intern_toks(xae_tok_loop(Src, Start, N, nil), #{}, nil),
    xae_parse_loop(Toks, [nil], [0], [nil]).

%% Pushes vector elements onto an iterative work stack.
% -spec xae_push_vec_work(list(A), integer(), list(A)) -> list(A).
xae_push_vec_work(V, Idx, Stk) ->
    case (Idx < 0) of
        true -> Stk;
        false -> xae_push_vec_work(V, al_wrap((Idx - 1)), [al_at(V, Idx) | Stk])
    end.

%% Pushes map keys and values onto an iterative work stack.
% -spec xae_push_map_work(#{K => V}, list(K), list(any())) -> list(any()).
xae_push_map_work(M, Ks, Stk) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Stk;
        false ->
            K0 = al_car(Ks),
            xae_push_map_work(M, al_cdr(Ks), [K0 | [maps:get(K0, M, nil) | Stk]])
    end.

%% Iteratively verifies that a value graph contains only pure immutable data (no closures or futures).
% -spec xae_pure_loop(list(any())) -> boolean().
xae_pure_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((Item =:= nil orelse Item =:= []) orelse is_number(Item) orelse is_list(Item) orelse is_atom(Item) orelse is_pid(Item) orelse is_float(Item) orelse al_truthy(slicep(Item)) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec) orelse (is_tuple(Item) andalso element(1, Item) =:= al_vec)) of
                true -> xae_pure_loop(Rem);
                false -> case (is_list(Item) andalso Item =/= []) of
                    true -> xae_pure_loop([al_car(Item) | [al_cdr(Item) | Rem]]);
                    false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                        true -> xae_pure_loop(xae_push_vec_work(Item, al_wrap((al_len(Item) - 1)), Rem));
                        false -> case is_map(Item) of
                            true -> xae_pure_loop(xae_push_map_work(Item, maps:keys(Item), Rem));
                            false -> case al_truthy(xae_futurep(Item)) of
                                true -> nil;
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Returns true iff a value and all nested containers are pure immutable values safe to send across actors.
% -spec xae_is_pure_p(any()) -> boolean().
xae_is_pure_p(Val) ->
    xae_pure_loop([Val]).

%% Enforces pure immutability for actor message sends and spawn args, raising a descriptive error on failure.
% -spec xae_check_pure(any(), string()) -> any().
xae_check_pure(Val, Who) ->
    case al_truthy(xae_is_pure_p(Val)) of
        true -> Val;
        false -> xae_raise((Who ++ ": value is not pure immutable: " ++ xae_format_sexp(Val)))
    end.

%% Extracts the numeric node id from a formatted #<pid node.local> value.
% -spec xae_pid_node_id(pid()) -> integer().
xae_pid_node_id(Pid) ->
    S = format_sexp(Pid),
    Dot = string_find(S, ".", 6),
    al_int(al_sub(S, 6, Dot)).

%% Extracts the numeric local actor id from a formatted #<pid node.local> value.
% -spec xae_pid_local_id(pid()) -> integer().
xae_pid_local_id(Pid) ->
    S = format_sexp(Pid),
    Dot = string_find(S, ".", 6),
    N = al_len(S),
    al_int(al_sub(S, al_wrap((Dot + 1)), al_wrap((N - 1)))).

%% Serializes an interpreted closure descriptor and its captured lexical snapshot into a pure vector for spawn.
% -spec xae_snap_clo(list(), xae_lenv()) -> list().
xae_snap_clo(Desc, Sub) ->
    al_vec([sc, al_at(Desc, 1), al_at(Desc, 2), Sub, al_at(Desc, 5), al_at(Desc, 6), al_at(Desc, 7), al_vec_get_or(Desc, 9, nil), al_vec_get_or(Desc, 10, nil)]).

%% Snapshots pure values, builtins, futures, and closures (up to bounded depth) from a lexical env for child actors.
% -spec xae_snap_lenv(xae_lenv(), integer(), xae_lenv()) -> xae_lenv().
xae_snap_lenv(Lenv, Depth, Acc) ->
    case (Lenv =:= nil orelse Lenv =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Lenv),
            Sym = al_car(Ent),
            V = al_cdr(Ent),
            case al_truthy(xae_futurep(V)) of
                true -> case (Depth > 0) of
                    true ->
                        Tdesc = (al_at(V(), 1))(),
                        Sub = xae_snap_lenv(al_at(Tdesc, 3), al_wrap((Depth - 1)), nil),
                        xae_snap_lenv(al_cdr(Lenv), Depth, [[Sym | al_vec([sfut, xae_snap_clo(Tdesc, Sub)])] | Acc]);
                    false -> xae_snap_lenv(al_cdr(Lenv), Depth, Acc)
                end;
                false -> case al_truthy(xae_is_pure_p(V)) of
                    true -> xae_snap_lenv(al_cdr(Lenv), Depth, [[Sym | al_vec([sv, V])] | Acc]);
                    false -> case al_truthy(functionp(V)) of
                        true -> Desc = V(),
                        case (al_at(Desc, 0) =:= 'xae-builtin') of
                            true -> xae_snap_lenv(al_cdr(Lenv), Depth, [[Sym | al_vec([sb, al_at(Desc, 1)])] | Acc]);
                            false -> case ((al_at(Desc, 0) =:= 'xae-clo') andalso (Depth > 0)) of
                                true -> Sub_1 = xae_snap_lenv(al_at(Desc, 3), al_wrap((Depth - 1)), nil),
                                xae_snap_lenv(al_cdr(Lenv), Depth, [[Sym | xae_snap_clo(Desc, Sub_1)] | Acc]);
                                false -> xae_snap_lenv(al_cdr(Lenv), Depth, Acc)
                            end
                        end;
                        false -> xae_snap_lenv(al_cdr(Lenv), Depth, Acc)
                    end
                end
            end
    end.

%% Serializes a top-level builtin or closure value into a sendable snapshot vector for actor spawn.
% -spec xae_snap_fn(xae_callable()) -> list().
xae_snap_fn(Fn) ->
    Desc = Fn(),
    case (al_at(Desc, 0) =:= 'xae-builtin') of
        true -> al_vec([sb, al_at(Desc, 1)]);
        false -> xae_snap_clo(Desc, xae_snap_lenv(al_at(Desc, 3), 4, nil))
    end.

%% Serializes non-default global bindings into pure snapshot entries transferable across OS-thread actors.
% -spec xae_snap_genv_loop(xae_sym_map(), xae_sym_list(), xae_sym_map()) -> xae_sym_map().
xae_snap_genv_loop(M, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Sym = al_car(Ks),
            V = maps:get(Sym, M, nil),
            case al_truthy(functionp(V)) of
                true -> Desc = V(),
                case (al_at(Desc, 0) =:= fun xae_future_sentinel/0) of
                    true -> xae_snap_genv_loop(M, al_cdr(Ks), al_put(Acc, Sym, al_vec([sfut, xae_snap_fn(al_at(Desc, 1))])));
                    false -> case (al_at(Desc, 0) =:= 'xae-builtin') of
                        true -> case (al_at(Desc, 1) =:= Sym) of
                            true -> xae_snap_genv_loop(M, al_cdr(Ks), Acc);
                            false -> xae_snap_genv_loop(M, al_cdr(Ks), al_put(Acc, Sym, al_vec([sb, al_at(Desc, 1)])))
                        end;
                        false -> Sub = xae_snap_lenv(al_at(Desc, 3), 4, nil),
                        xae_snap_genv_loop(M, al_cdr(Ks), al_put(Acc, Sym, xae_snap_clo(Desc, Sub)))
                    end
                end;
                false -> case al_truthy(xae_is_pure_p(V)) of
                    true -> xae_snap_genv_loop(M, al_cdr(Ks), al_put(Acc, Sym, al_vec([sv, V])));
                    false -> xae_snap_genv_loop(M, al_cdr(Ks), Acc)
                end
            end
    end.

%% Bundles global bindings, node/peer state, struct metadata, and contract mode for spawning a child actor.
% -spec xae_snap_genv(list()) -> list().
xae_snap_genv(Genv) ->
    M = xae_genv_bindings(Genv),
    al_vec([xae_snap_genv_loop(M, maps:keys(M), #{}), xae_genv_node(Genv), xae_genv_peers(Genv), xae_genv_structs(Genv), xae_genv_ctr(Genv)]).

%% Reconstructs a live lexical environment from a spawned actor's serialized closure snapshot.
% -spec xae_restore_lenv(xae_lenv(), list(), xae_lenv()) -> xae_lenv().
xae_restore_lenv(Entries, Genv, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Entries),
            Sym = al_car(Ent),
            Val = xae_restore_val(al_cdr(Ent), Genv),
            xae_restore_lenv(al_cdr(Entries), Genv, [[Sym | Val] | Acc])
    end.

%% Materializes a serialized pure value, builtin, future, or closure snapshot inside a child actor's genv.
% -spec xae_restore_val(list(), list()) -> any().
xae_restore_val(Sval, Genv) ->
    Tag = al_at(Sval, 0),
    case (Tag =:= sv) of
        true -> al_at(Sval, 1);
        false -> case (Tag =:= sfut) of
            true -> xae_make_future(xae_restore_val(al_at(Sval, 1), Genv));
            false -> case (Tag =:= sb) of
                true -> maps:get(al_at(Sval, 1), xae_genv_bindings(Genv), nil);
                false -> Rlenv = xae_restore_lenv(al_at(Sval, 3), Genv, nil),
                Reqs = al_vec_get_or(Sval, 5, nil),
                Ens = al_vec_get_or(Sval, 6, nil),
                xae_make_clo_t(al_at(Sval, 1), al_at(Sval, 2), Rlenv, Genv, al_at(Sval, 4), Reqs, Ens, nil, al_vec_get_or(Sval, 7, nil), al_vec_get_or(Sval, 8, nil))
            end
        end
    end.

%% Populates a newly spawned child actor's global environment from the parent's binding snapshot.
% -spec xae_restore_genv_loop(xae_sym_map(), xae_sym_list(), list()) -> list().
xae_restore_genv_loop(SnapMap, Ks, Genv) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Genv;
        false ->
            Sym = al_car(Ks),
            Val = xae_restore_val(maps:get(Sym, SnapMap, nil), Genv),
            Ng = xae_env_define_global(Sym, Val, Genv),
            xae_restore_genv_loop(SnapMap, al_cdr(Ks), Ng)
    end.

%% Top-level zero-capture entry point invoked by native OS-thread (spawn ...)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_actor_entry(FnSnap, Args, GenvSnap, SpawnerPid) ->
    Cg0 = xae_make_env_ex(true),
    Cg1 = xae_genv_with_node(Cg0, al_at(GenvSnap, 1)),
    Cg2 = xae_genv_with_peers(Cg1, al_at(GenvSnap, 2)),
    Cg3 = xae_genv_with_structs(Cg2, al_at(GenvSnap, 3)),
    Cg4 = xae_genv_with_ctr(Cg3, al_at(GenvSnap, 4)),
    Smap = al_at(GenvSnap, 0),
    Cgenv = xae_restore_genv_loop(Smap, maps:keys(Smap), Cg4),
    Fn = xae_restore_val(FnSnap, Cgenv),
    Res = try
        {values, V, _Ng} = xae_apply_tail(Fn, Args, Cgenv),
        [fun xae_ok_sentinel/0 | V]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> nil;
        false -> error("actor-crash")
    end,
    nil.

%% Blocking mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
% !caps: !actors
xae_recv_raw_blocking(Genv) ->
    {values, receive AlMsg_1 -> AlMsg_1 end, Genv}.

%% Timed mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
% !caps: !actors
xae_recv_raw_timeout(Ms, Genv) ->
    {values, receive AlMsg_1 -> AlMsg_1 after Ms -> nil end, Genv}.

%% Polls the actor mailbox until a monotonic nanosecond deadline (or indefinitely if negative) for recv-match.
% !caps: (!io !actors)
xae_recv_mbox_until(Deadline, Genv) ->
    case (Deadline < 0) of
        true -> {values, [ok | receive AlMsg_1 -> AlMsg_1 end], Genv};
        false -> case (Deadline == 0) of
            true -> {values, receive AlMsg_2 -> AlMsg_2 after 0 -> nil end, Genv};
            false -> Rem = (Deadline - sys_time_ns()),
            case (Rem =< 0) of
                true -> {values, nil, Genv};
                false ->
                    Wms0 = al_div(Rem, 1000000),
                    Wms = case (Wms0 =< 0) of
                        true -> 1;
                        false -> Wms0
                    end,
                    Hit = receive AlMsg_3 -> AlMsg_3 after Wms -> nil end,
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xae_recv_mbox_until(Deadline, Genv);
                        false -> {values, Hit, Genv}
                    end
            end
        end
    end.

%% Serves (recv) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
% !caps: !actors
xae_recv_loop(Genv) ->
    xae_recv_raw_blocking(Genv).

%% Serves (recv-timeout) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
% !caps: !actors
xae_recv_timeout_loop(Ms, Genv) ->
    xae_recv_raw_timeout(Ms, Genv).

%% Returns the non-tail recursion ceiling (lower in child actor threads with smaller OS stacks).
xae_max_depth(Genv) ->
    case al_truthy(al_at(Genv, 4)) of
        true -> 2500;
        false -> 12000
    end.

%% Syncs unboxed depth `d` into genv slot 8 only when crossing from the fast `-d` evaluator into a cold helper.
% -spec xae_sync_depth(list(), integer()) -> list().
xae_sync_depth(Genv, D) ->
    case (D =:= xae_genv_depth(Genv)) of
        true -> Genv;
        false -> xae_genv_with_depth(Genv, D)
    end.

%% Restores original genv slot 8 after a cold helper returns `(values v ng)` from a depth-synced call.
% -spec xae_unsync_depth(list(), list(), list()) -> list().
xae_unsync_depth(Genv, GSync, Ng) ->
    case (Ng =:= GSync) of
        true -> Genv;
        false ->
            D0 = xae_genv_depth(Genv),
            case (D0 =:= xae_genv_depth(Ng)) of
                true -> Ng;
                false -> xae_genv_with_depth(Ng, D0)
            end
    end.

%% Fast non-tail evaluation threading unboxed depth `d` without allocating a genv copy per subexpression.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_nt_raw_d(any(), any(), any(), integer()) -> any().
xae_eval_nt_raw_d(Expr, Lenv, Genv, D) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case (D >= xae_max_depth(Genv)) of
                true -> xae_raise("Maximum recursion depth exceeded");
                false -> xae_eval_raw_d(Expr, Lenv, Genv, al_wrap((D + 1)))
            end;
        false -> xae_eval_raw_d(Expr, Lenv, Genv, D)
    end.

%% Non-tail evaluation: bounds native recursion depth (clean LispError instead of
%% SIGSEGV) and isolates pending typed-return checks of the enclosing tail chain.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_nt_raw(Expr, Lenv, Genv) ->
    xae_eval_nt_raw_d(Expr, Lenv, Genv, xae_genv_depth(Genv)).

%% Fast single-value non-tail evaluation threading unboxed depth `d` (bound variables never hold multi-value envelopes).
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_nt_d(any(), any(), any(), integer()) -> any().
xae_eval_nt_d(Expr, Lenv, Genv, D) ->
    case is_atom(Expr) of
        true -> {values, xae_env_lookup(Expr, Lenv, Genv), Genv};
        false -> case (is_list(Expr) andalso Expr =/= []) of
            true -> case (D >= xae_max_depth(Genv)) of
                true -> xae_raise("Maximum recursion depth exceeded");
                false ->
                    {values, V, Ng} = xae_eval_raw_d(Expr, Lenv, Genv, al_wrap((D + 1))),
                    {values, xae_single(V), Ng}
            end;
            false -> {values, Expr, Genv}
        end
    end.

%% Evaluates atoms directly and truncates any multi-value expression result to its first value.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_nt(Expr, Lenv, Genv) ->
    xae_eval_nt_d(Expr, Lenv, Genv, xae_genv_depth(Genv)).

%% Non-tail closure application from a builtin (pmap, xa-try, ...).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_apply_nt(Fn, Args, Genv) ->
    D = xae_genv_depth(Genv),
    case (D >= xae_max_depth(Genv)) of
        true -> xae_raise("Maximum recursion depth exceeded");
        false ->
            {values, V, Ng} = xae_apply_tail_d(Fn, Args, Genv, al_wrap((D + 1))),
            {values, xae_single(V), Ng}
    end.

%% Task boundary (pmap, pmap-vec, pfold, force, par-let): like the compiled runtime's task barrier a (return-val ...) inside a task body
%% cannot unwind into the caller's catch-return; it raises "return-val outside catch-return" (a plain error) instead. This is a flag in
%% the evaluator state (not a native catch-return record, so deep pmap recursion does not use up the catch-return table): set while a
%% task body runs, cleared inside a catch-return of that body, checked by return-val.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_apply_task(Fn, Args, Genv) ->
    B0 = xae_genv_barrier(Genv),
    {values, V, Ng} = xae_apply_tail(Fn, Args, xae_genv_with_barrier(Genv, true)),
    {values, V, xae_genv_with_barrier(Ng, B0)}.

%% Applies a parallel-task body in non-tail position under both the recursion-depth cap and task barrier.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_apply_task_nt(Fn, Args, Genv) ->
    D = xae_genv_depth(Genv),
    case (D >= xae_max_depth(Genv)) of
        true -> xae_raise("Maximum recursion depth exceeded");
        false ->
            {values, V, Ng} = xae_apply_task(Fn, Args, xae_genv_with_depth(Genv, al_wrap((D + 1)))),
            {values, xae_single(V), xae_genv_with_depth(Ng, D)}
    end.

%% Evaluates an implicit progn body sequentially with explicit unboxed depth `d`, preserving tail position on the last form.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_seq_d(any(), any(), any(), integer()) -> any().
xae_eval_seq_d(Forms, Lenv, Genv, D) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, nil, Genv};
        false -> case al_null(al_cdr(Forms)) of
            true -> xae_eval_raw_d(al_car(Forms), Lenv, Genv, D);
            false -> {values, _V, Ng} = xae_eval_nt_raw_d(al_car(Forms), Lenv, Genv, D),
            xae_eval_seq_d(al_cdr(Forms), Lenv, Ng, D)
        end
    end.

%% Evaluates an implicit progn body sequentially, preserving tail position and multi-values for the last form.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_seq(Forms, Lenv, Genv) ->
    xae_eval_seq_d(Forms, Lenv, Genv, xae_genv_depth(Genv)).

%% Evaluates call arguments left-to-right in single-value non-tail context with unboxed depth `d`.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_args_loop_d(any(), any(), any(), integer(), any()) -> any().
xae_eval_args_loop_d(Exprs, Lenv, Genv, D, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, lists:reverse(Acc), Genv};
        false -> case (is_list(Exprs) andalso Exprs =/= []) of
            true -> {values, V, Ng} = xae_eval_nt_d(al_car(Exprs), Lenv, Genv, D),
            xae_eval_args_loop_d(al_cdr(Exprs), Lenv, Ng, D, [V | Acc]);
            false -> xae_raise("Malformed argument list")
        end
    end.

%% Builds short (0..3) call argument lists directly with unboxed depth `d`, preserving left-to-right effects and errors.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_args_d(any(), any(), any(), integer()) -> any().
xae_eval_args_d(Exprs, Lenv, Genv, D) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, nil, Genv};
        false -> case (is_list(Exprs) andalso Exprs =/= []) of
            true -> {values, A, Ng1} = xae_eval_nt_d(al_car(Exprs), Lenv, Genv, D),
            R1 = al_cdr(Exprs),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> {values, [A], Ng1};
                false -> case (is_list(R1) andalso R1 =/= []) of
                    true -> {values, B, Ng2} = xae_eval_nt_d(al_car(R1), Lenv, Ng1, D),
                    R2 = al_cdr(R1),
                    case (R2 =:= nil orelse R2 =:= []) of
                        true -> {values, [A, B], Ng2};
                        false -> case (is_list(R2) andalso R2 =/= []) of
                            true -> {values, C, Ng3} = xae_eval_nt_d(al_car(R2), Lenv, Ng2, D),
                            R3 = al_cdr(R2),
                            case (R3 =:= nil orelse R3 =:= []) of
                                true -> {values, [A, B, C], Ng3};
                                false -> xae_eval_args_loop_d(R3, Lenv, Ng3, D, [C, B, A])
                            end;
                            false -> xae_raise("Malformed argument list")
                        end
                    end;
                    false -> xae_raise("Malformed argument list")
                end
            end;
            false -> xae_raise("Malformed argument list")
        end
    end.

%% Builds short call argument lists directly while preserving left-to-right effects and errors.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_args(Exprs, Lenv, Genv) ->
    xae_eval_args_d(Exprs, Lenv, Genv, xae_genv_depth(Genv)).

%% Parses a let/let* binding LHS (bare symbol or typed pair), validating any ! uniqueness annotation.
xae_extract_bind_lhs(Lhs) ->
    case is_atom(Lhs) of
        true -> Lhs;
        false -> case ((is_list(Lhs) andalso Lhs =/= []) andalso is_atom(al_car(Lhs)) andalso al_pairp(al_cdr(Lhs)) andalso al_null(al_cdr(al_cdr(Lhs)))) of
            true -> _Chk = xae_validate_type_expr_bangs(al_car(al_cdr(Lhs))),
            al_car(Lhs);
            false -> nil
        end
    end.

%% Evaluates parallel let/par-let binding initializers while rejecting case-insensitive duplicate binding names.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_let_bnds(Bnds, Lenv, Genv, Acc, Seen, Who) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, lists:reverse(Acc), Genv};
        false -> case (is_list(Bnds) andalso Bnds =/= []) of
            true -> B = al_car(Bnds),
            Vsym = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true -> xae_extract_bind_lhs(al_car(B));
                false -> nil
            end,
            case (not (Vsym =:= nil orelse Vsym =:= [])) of
                true ->
                    Key = string:lowercase(al_str(Vsym)),
                    case maps:is_key(Key, Seen) of
                        true -> xae_raise(("Duplicate binding " ++ al_str(Vsym) ++ " in " ++ Who));
                        false ->
                            {values, V, Ng} = xae_eval_nt(al_car(al_cdr(B)), Lenv, Genv),
                            xae_eval_let_bnds(al_cdr(Bnds), Lenv, Ng, [[Vsym | V] | Acc], al_put(Seen, Key, true), Who)
                    end;
                false -> xae_raise(("Invalid " ++ Who ++ " binding: " ++ xae_format_sexp(B)))
            end;
            false -> xae_raise(("Malformed " ++ Who ++ " bindings list"))
        end
    end.

%% Prepends evaluated binding pairs in order, reusing the immutable entries.
% -spec xae_bind_pairs(list({K, V}), list({K, V})) -> list({K, V}).
xae_bind_pairs(Pairs, Lenv) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Lenv;
        false -> xae_bind_pairs(al_cdr(Pairs), [al_car(Pairs) | Lenv])
    end.

%% Evaluates sequential let* bindings left-to-right, extending the lexical environment after each initializer.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_letstar_bnds(Bnds, Lenv, Genv) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Lenv, Genv};
        false -> case (is_list(Bnds) andalso Bnds =/= []) of
            true -> B = al_car(Bnds),
            Vsym = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true -> xae_extract_bind_lhs(al_car(B));
                false -> nil
            end,
            case (not (Vsym =:= nil orelse Vsym =:= [])) of
                true ->
                    {values, V, Ng} = xae_eval_nt(al_car(al_cdr(B)), Lenv, Genv),
                    xae_eval_letstar_bnds(al_cdr(Bnds), [[Vsym | V] | Lenv], Ng);
                false -> xae_raise(("Invalid let* binding: " ++ xae_format_sexp(B)))
            end;
            false -> xae_raise("Malformed let* bindings list")
        end
    end.

%% Binds mv-let/bind target variables to positional multi-values, padding missing values with nil.
% -spec xae_bind_mv_vars(xae_sym_list(), list(any()), xae_lenv()) -> xae_lenv().
xae_bind_mv_vars(Vars, Mvals, Lenv) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Lenv;
        false ->
            V = al_list_head_or(Mvals, nil),
            Rm = case (is_list(Mvals) andalso Mvals =/= []) of
                true -> al_cdr(Mvals);
                false -> nil
            end,
            xae_bind_mv_vars(al_cdr(Vars), Rm, [[al_car(Vars) | V] | Lenv])
    end.

%% Checks whether a case key equals any datum in a clause's datum list.
xae_case_match_list(Key, Datums) ->
    case (Datums =:= nil orelse Datums =:= []) of
        true -> nil;
        false -> case (is_list(Datums) andalso Datums =/= []) of
            true -> case (Key =:= al_car(Datums)) of
                true -> true;
                false -> xae_case_match_list(Key, al_cdr(Datums))
            end;
            false -> xae_raise("Malformed case datum list")
        end
    end.

%% Validates that a case clause datum list is a proper list before matching.
xae_case_check_datums(Ds) ->
    case al_truthy(xae_case_proper_p(Ds)) of
        true -> Ds;
        false -> xae_raise("Malformed case datum list")
    end.

%% Proper-list predicate specialized for validating case clause datum lists.
xae_case_proper_p(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case (is_list(Ds) andalso Ds =/= []) of
            true -> xae_case_proper_p(al_cdr(Ds));
            false -> nil
        end
    end.

%% Detects disallowed f64 literals in a case clause head or datum list for AOT compiler parity.
xae_case_float_key_p(Chd) ->
    case is_float(Chd) of
        true -> true;
        false -> case (is_list(Chd) andalso Chd =/= []) of
            true -> case is_float(al_car(Chd)) of
                true -> true;
                false -> xae_case_float_key_p(al_cdr(Chd))
            end;
            false -> nil
        end
    end.

%% Recognizes unshadowed t, else, or otherwise cond tests so shadowed variables still evaluate normally.
xae_cond_default_p(Tst, Lenv, Genv) ->
    case (Tst =:= true) of
        true -> al_null(xae_lenv_find(true, Lenv));
        false -> case ((Tst =:= 'else') orelse (Tst =:= otherwise)) of
            true -> (al_null(xae_lenv_find(Tst, Lenv)) andalso (not maps:is_key(Tst, xae_genv_bindings(Genv))));
            false -> nil
        end
    end.

%% par-let bindings are tasks in the compiled runtime: a (return-val ...) inside one raises "return-val outside catch-return".
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_let_bnds_hd(Hd, Bnds, Lenv, Genv) ->
    case (Hd =:= 'par-let') of
        true ->
            B0 = xae_genv_barrier(Genv),
            {values, Pairs, Ng} = xae_eval_let_bnds(Bnds, Lenv, xae_genv_with_barrier(Genv, true), nil, #{}, al_str(Hd)),
            {values, Pairs, xae_genv_with_barrier(Ng, B0)};
        false -> xae_eval_let_bnds(Bnds, Lenv, Genv, nil, #{}, al_str(Hd))
    end.

%% Evaluates a catch-return block, clearing the task barrier inside and restoring depth/type-check/barrier/arena state on exit.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_catch(Body, Lenv, Genv) ->
    D0 = xae_genv_depth(Genv),
    C0 = xae_genv_chk(Genv),
    B0 = xae_genv_barrier(Genv),
    A0 = xae_genv_arena_depth(Genv),
    Caught = try
        {values, V, Ng} = xae_eval_nt_raw([progn | Body], Lenv, xae_genv_with_barrier(Genv, nil)),
        al_vec([fun xae_ok_sentinel/0, V, Ng])
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_tuple(Caught) andalso element(1, Caught) =:= al_vec) andalso (al_len(Caught) =:= 3) andalso ((al_at(Caught, 0) =:= fun xae_ok_sentinel/0) orelse (al_at(Caught, 0) =:= fun xae_ret_sentinel/0))) of
        true -> {values, al_at(Caught, 1), xae_genv_with_arena_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(Caught, 2), D0), C0), B0), A0)};
        false -> throw({al_return, Caught})
    end.

%% Evaluates a with-arena body non-tail with explicit depth `d`, enforcing the 64-level nesting limit and restoring depth on exit.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_with_arena_d(any(), any(), any(), integer()) -> any().
xae_eval_with_arena_d(Args, Lenv, Genv, D) ->
    Ad = xae_genv_arena_depth(Genv),
    case (Ad >= 64) of
        true -> xae_raise_nonl("with-arena nesting depth exceeded");
        false ->
            Deeper = xae_genv_with_arena_depth(Genv, al_wrap((Ad + 1))),
            {values, V, Ng} = xae_eval_seq_d(Args, Lenv, Deeper, D),
            {values, V, case (Ng =:= Deeper) of
    true -> Genv;
    false -> xae_genv_with_arena_depth(Ng, Ad)
end}
    end.

%% Evaluates a with-arena body non-tail while enforcing the 64-level nesting limit and restoring depth on exit.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_with_arena(Args, Lenv, Genv) ->
    xae_eval_with_arena_d(Args, Lenv, Genv, xae_genv_depth(Genv)).

%% Binds positional call arguments to parameter names while enforcing exact arity.
% -spec xae_bind_params_loop(xae_sym_list(), list(any()), xae_lenv(), any(), integer()) -> xae_lenv().
xae_bind_params_loop(Params, Args, Lenv, FnName, NDone) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> case (Args =:= nil orelse Args =:= []) of
            true -> Lenv;
            false -> xae_raise_arity(FnName, NDone, al_wrap((NDone + xae_proper_list_len_loop(Args, 0))))
        end;
        false -> case (Args =:= nil orelse Args =:= []) of
            true -> xae_raise_arity(FnName, al_wrap((NDone + xae_proper_list_len_loop(Params, 0))), NDone);
            false -> xae_bind_params_loop(al_cdr(Params), al_cdr(Args), [[al_car(Params) | al_car(Args)] | Lenv], FnName, al_wrap((NDone + 1)))
        end
    end.

%% Entry helper binding a closure's formal parameters to its evaluated call arguments.
% -spec xae_bind_params(xae_sym_list(), list(any()), xae_lenv(), any()) -> xae_lenv().
xae_bind_params(Params, Args, Lenv, FnName) ->
    xae_bind_params_loop(Params, Args, Lenv, FnName, 0).

%% Identifies variadic builtins (+, *, list, vec, append, string-append, cat) exempt from the 1030-arg apply cap.
% -spec xae_large_apply_builtin_p(any()) -> boolean().
xae_large_apply_builtin_p(Fn) ->
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> nil;
        false ->
            Desc = Fn(),
            case (al_at(Desc, 0) =:= 'xae-builtin') of
                true ->
                    Bn = al_at(Desc, 1),
                    ((Bn =:= '+') orelse (Bn =:= '*') orelse (Bn =:= list) orelse (Bn =:= vec) orelse (Bn =:= append) orelse (Bn =:= 'string-append') orelse (Bn =:= cat));
                false -> nil
            end
    end.

%% Extracts the display name of an apply target for argument-limit mismatch diagnostics.
% -spec xae_callee_apply_name(xae_callable()) -> string().
xae_callee_apply_name(Fn) ->
    Desc = Fn(),
    case (al_at(Desc, 0) =:= 'xae-clo') of
        true -> xae_arity_display_name(al_at(Desc, 5));
        false -> "function"
    end.

%% Raises the compiled-runtime-parity error when apply exceeds 1030 arguments on a non-exempt callable.
xae_raise_apply_limit(Fn) ->
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> xae_raise("Not callable");
        false -> xae_raise(("Arity mismatch: apply of " ++ xae_callee_apply_name(Fn) ++ " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"))
    end.

%% Validates the final apply list argument is proper, checking the 1030-arg cap lazily only if length reaches 1031.
% -spec xae_walk_apply_tail(any(), integer(), any()) -> any().
xae_walk_apply_tail(Cur, Cnt, Fn) ->
    case (Cur =:= nil orelse Cur =:= []) of
        true -> Cnt;
        false -> case (is_list(Cur) andalso Cur =/= []) of
            true -> Ncnt = al_wrap((Cnt + 1)),
            case (Ncnt =:= 1031) of
                true ->
                    case al_truthy(xae_large_apply_builtin_p(Fn)) of
                        true -> xae_walk_apply_tail_unbounded(al_cdr(Cur), Ncnt);
                        false -> xae_raise_apply_limit(Fn)
                    end;
                false -> xae_walk_apply_tail(al_cdr(Cur), Ncnt, Fn)
            end;
            false -> xae_raise(("apply expects a proper list as its last argument, got " ++ xae_type_name(Cur)))
        end
    end.

%% Validates properness of an apply tail list beyond 1030 args for exempt variadic builtins.
% -spec xae_walk_apply_tail_unbounded(any(), integer()) -> any().
xae_walk_apply_tail_unbounded(Cur, Cnt) ->
    case (Cur =:= nil orelse Cur =:= []) of
        true -> Cnt;
        false -> case (is_list(Cur) andalso Cur =/= []) of
            true -> xae_walk_apply_tail_unbounded(al_cdr(Cur), al_wrap((Cnt + 1)));
            false -> xae_raise(("apply expects a proper list as its last argument, got " ++ xae_type_name(Cur)))
        end
    end.

%% Flattens apply's prefix arguments with its validated final list, fast-pathing 0 and 1 prefix args.
% -spec xae_flatten_apply_args(any(), any(), any(), integer()) -> any().
xae_flatten_apply_args(Fn, Xs, Acc, Npfx) ->
    case al_null(al_cdr(Xs)) of
        true ->
            LastL = al_car(Xs),
            _Chk0 = case ((Npfx > 1030) andalso (not al_truthy(xae_large_apply_builtin_p(Fn)))) of
                true -> xae_raise_apply_limit(Fn);
                false -> nil
            end,
            _Tot = case (Npfx > 1030) of
                true -> xae_walk_apply_tail_unbounded(LastL, Npfx);
                false -> xae_walk_apply_tail(LastL, Npfx, Fn)
            end,
            case (Acc =:= nil orelse Acc =:= []) of
                true -> LastL;
                false -> case al_null(al_cdr(Acc)) of
                    true -> [al_car(Acc) | LastL];
                    false -> xae_rev_append(Acc, LastL)
                end
            end;
        false -> xae_flatten_apply_args(Fn, al_cdr(Xs), [al_car(Xs) | Acc], al_wrap((Npfx + 1)))
    end.

%% Evaluates requires or ensures contract predicates under --check-contracts, raising on any falsy clause.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_check_contract_list(Exprs, Lenv, Genv, Kind, Cname) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, true, Genv};
        false ->
            E = al_car(Exprs),
            {values, V, Ng} = xae_eval_nt(E, Lenv, Genv),
            case al_truthy(V) of
                true -> xae_check_contract_list(al_cdr(Exprs), Lenv, Ng, Kind, Cname);
                false -> xae_raise(("Contract violation (" ++ Kind ++ ") in " ++ Cname ++ ": " ++ xae_format_sexp(E)))
            end
    end.

%% Evaluates decreases termination measures under --check-contracts, requiring non-negative integer values.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_check_decreases_list(Exprs, Lenv, Genv, Cname) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, true, Genv};
        false ->
            E = al_car(Exprs),
            {values, V, Ng} = xae_eval_nt(E, Lenv, Genv),
            case (is_number(V) andalso (V >= 0)) of
                true -> xae_check_decreases_list(al_cdr(Exprs), Lenv, Ng, Cname);
                false -> xae_raise(("Contract violation (decreases) in " ++ Cname ++ ": " ++ xae_format_sexp(E)))
            end
    end.

%% Fast-path parameter binder for 0, 1, 2, and 3 positional args before falling back to xae-bind-params-loop.
% -spec xae_bind_params_fast(xae_sym_list(), list(any()), xae_lenv(), any()) -> xae_lenv().
xae_bind_params_fast(Params, Args, Lenv, FnName) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> case (Args =:= nil orelse Args =:= []) of
            true -> Lenv;
            false -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0)
        end;
        false -> case (Args =:= nil orelse Args =:= []) of
            true -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0);
            false -> case al_null(al_cdr(Params)) of
                true -> case al_null(al_cdr(Args)) of
                    true -> [[al_car(Params) | al_car(Args)] | Lenv];
                    false -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0)
                end;
                false -> case al_null(al_cdr(Args)) of
                    true -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0);
                    false -> case al_null(al_cdr(al_cdr(Params))) of
                        true -> case al_null(al_cdr(al_cdr(Args))) of
                            true -> [[al_car(al_cdr(Params)) | al_car(al_cdr(Args))] | [[al_car(Params) | al_car(Args)] | Lenv]];
                            false -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0)
                        end;
                        false -> case al_null(al_cdr(al_cdr(Args))) of
                            true -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0);
                            false -> case al_null(al_cdr(al_cdr(al_cdr(Params)))) of
                                true -> case al_null(al_cdr(al_cdr(al_cdr(Args)))) of
                                    true -> [[al_car(al_cdr(al_cdr(Params))) | al_car(al_cdr(al_cdr(Args)))] | [[al_car(al_cdr(Params)) | al_car(al_cdr(Args))] | [[al_car(Params) | al_car(Args)] | Lenv]]];
                                    false -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0)
                                end;
                                false -> xae_bind_params_loop(Params, Args, Lenv, FnName, 0)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Dispatches the hottest pure builtins directly without syncing depth into genv, falling back to xae-dispatch-builtin.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_dispatch_builtin_d(atom(), any(), any(), integer()) -> any().
xae_dispatch_builtin_d(Bname, ArgVals, Genv, D) ->
    case Bname of
        '=' -> {values, xae_b_num_eq(ArgVals, Genv), Genv};
        '-' -> {values, xae_b_sub(ArgVals, Genv), Genv};
        '+' -> {values, xae_b_add(ArgVals, Genv), Genv};
        '*' -> {values, xae_b_mul(ArgVals, Genv), Genv};
        cons -> {values, xae_b_cons(ArgVals, Genv), Genv};
        car -> {values, xae_b_car(ArgVals, Genv), Genv};
        cdr -> {values, xae_b_cdr(ArgVals, Genv), Genv};
        list -> {values, xae_b_list(ArgVals, Genv), Genv};
        null -> {values, xae_b_null(ArgVals, Genv), Genv};
        'not' -> {values, xae_b_not(ArgVals, Genv), Genv};
        eq -> {values, xae_b_eq(ArgVals, Genv), Genv};
        '<' -> {values, xae_b_lt(ArgVals, Genv), Genv};
        '>' -> {values, xae_b_gt(ArgVals, Genv), Genv};
        '<=' -> {values, xae_b_le(ArgVals, Genv), Genv};
        '>=' -> {values, xae_b_ge(ArgVals, Genv), Genv};
        'fx+' -> {values, xae_b_fx_add(ArgVals, Genv), Genv};
        'fx-' -> {values, xae_b_fx_sub(ArgVals, Genv), Genv};
        'fx*' -> {values, xae_b_fx_mul(ArgVals, Genv), Genv};
        'fx=' -> {values, xae_b_fx_eq(ArgVals, Genv), Genv};
        'fx<' -> {values, xae_b_fx_lt(ArgVals, Genv), Genv};
        'fx>' -> {values, xae_b_fx_gt(ArgVals, Genv), Genv};
        'fx<=' -> {values, xae_b_fx_le(ArgVals, Genv), Genv};
        'fx>=' -> {values, xae_b_fx_ge(ArgVals, Genv), Genv};
        pairp -> {values, xae_b_pairp(ArgVals, Genv), Genv};
        equal -> {values, xae_b_equal(ArgVals, Genv), Genv};
        cadr -> {values, xae_b_cadr(ArgVals, Genv), Genv};
        cddr -> {values, xae_b_cddr(ArgVals, Genv), Genv};
        mod -> {values, xae_b_mod(ArgVals, Genv), Genv};
        AlCase_1 when AlCase_1 =:= get; AlCase_1 =:= 'map-get' -> {values, xae_b_map_get(ArgVals, Genv), Genv};
        put -> {values, xae_b_put(ArgVals, Genv), Genv};
        'map-put' -> {values, xae_b_map_put(ArgVals, Genv), Genv};
        numberp -> {values, xae_b_numberp(ArgVals, Genv), Genv};
        symbolp -> {values, xae_b_symbolp(ArgVals, Genv), Genv};
        _ -> GSync = xae_sync_depth(Genv, D),
        {values, V, Ng} = xae_dispatch_builtin(Bname, ArgVals, GSync),
        {values, V, xae_unsync_depth(Genv, GSync, Ng)}
    end.

%% Tail-applies builtins or interpreted closures with explicit unboxed depth `d` and single descriptor lookup.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_apply_tail_d(any(), any(), any(), integer()) -> any().
xae_apply_tail_d(Fn, ArgVals, Genv, D) ->
    case (not al_truthy(functionp(Fn))) of
        true -> xae_raise("Not callable");
        false ->
            Desc = Fn(),
            Kind = al_at(Desc, 0),
            case (Kind =:= 'xae-clo') of
                true -> Params = al_at(Desc, 1),
                Body = al_at(Desc, 2),
                Clenv = al_at(Desc, 3),
                Cgenv = al_at(Desc, 4),
                Cname = al_at(Desc, 5),
                Flags = al_at(Desc, 11),
                SameEnv = (xae_genv_id(Cgenv) =:= xae_genv_id(Genv)),
                case ((Flags =:= 0) andalso al_truthy(SameEnv)) of
                    true -> xae_eval_seq_d(Body, xae_bind_params_fast(Params, ArgVals, Clenv, Cname), Genv, D);
                    false ->
                        Reqs = al_at(Desc, 6),
                        Ens = al_at(Desc, 7),
                        Decs = al_at(Desc, 8),
                        Ptypes = al_at(Desc, 9),
                        Rt = al_at(Desc, 10),
                        UseGenv = case al_truthy(SameEnv) of
                            true -> Genv;
                            false -> xae_genv_with_arena_depth(xae_genv_with_nest_try(xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_depth(Cgenv, D), xae_genv_barrier(Genv)), xae_genv_try_depth(Genv)), xae_genv_nest_try(Genv)), xae_genv_arena_depth(Genv))
                        end,
                        ChkCtr = xae_genv_ctr(UseGenv),
                        HasRt = (not ((Flags band 4) =:= 0)),
                        CallLenv = xae_bind_params_fast(Params, ArgVals, Clenv, Cname),
                        case (not ((Flags band 2) =:= 0)) of
                            true -> xae_check_ptypes(Ptypes, ArgVals, xae_genv_structs(UseGenv), Cname);
                            false -> nil
                        end,
                        case (((ChkCtr =:= nil orelse ChkCtr =:= []) orelse ((Flags band 1) =:= 0)) andalso al_truthy(SameEnv)) of
                            true ->
                                case al_truthy(HasRt) of
                                    true -> xae_eval_seq_rt_d(Body, CallLenv, UseGenv, Rt, Cname, D);
                                    false -> xae_eval_seq_d(Body, CallLenv, UseGenv, D)
                                end;
                            false ->
                                GSync = xae_sync_depth(UseGenv, D),
                                {values, _Rq, Ng1} = case ((Reqs =:= nil orelse Reqs =:= []) orelse (ChkCtr =:= nil orelse ChkCtr =:= [])) of
                                    true -> {values, true, GSync};
                                    false -> xae_check_contract_list(Reqs, CallLenv, GSync, "requires", Cname)
                                end,
                                {values, _Dc, Ng2} = case ((Decs =:= nil orelse Decs =:= []) orelse (ChkCtr =:= nil orelse ChkCtr =:= [])) of
                                    true -> {values, true, Ng1};
                                    false -> xae_check_decreases_list(Decs, CallLenv, Ng1, Cname)
                                end,
                                case ((Ens =:= nil orelse Ens =:= []) orelse (ChkCtr =:= nil orelse ChkCtr =:= [])) of
                                    true ->
                                        case al_truthy(SameEnv) of
                                            true ->
                                                Ng2u = xae_unsync_depth(Genv, GSync, Ng2),
                                                case al_truthy(HasRt) of
                                                    true -> xae_eval_seq_rt_d(Body, CallLenv, Ng2u, Rt, Cname, D);
                                                    false -> xae_eval_seq_d(Body, CallLenv, Ng2u, D)
                                                end;
                                            false ->
                                                {values, Res, _Ng3} = case al_truthy(HasRt) of
                                                    true -> xae_eval_seq_rt_d(Body, CallLenv, Ng2, Rt, Cname, D);
                                                    false -> xae_eval_seq_d(Body, CallLenv, Ng2, D)
                                                end,
                                                {values, Res, Genv}
                                        end;
                                    false ->
                                        {values, Res_1, Ng3} = case al_truthy(HasRt) of
                                            true -> xae_eval_seq_rt_d(Body, CallLenv, Ng2, Rt, Cname, D);
                                            false -> xae_eval_seq_d(Body, CallLenv, Ng2, D)
                                        end,
                                        Sres = xae_single(Res_1),
                                        EnsLenv = [[result | Sres] | CallLenv],
                                        {values, _En, Ng4} = xae_check_contract_list(Ens, EnsLenv, Ng3, "ensures", Cname),
                                        {values, Res_1, case al_truthy(SameEnv) of
    true -> xae_unsync_depth(Genv, GSync, Ng4);
    false -> Genv
end}
                                end
                        end
                end;
                false -> case (Kind =:= 'xae-builtin') of
                    true -> Bname = al_at(Desc, 1),
                    case (Bname =:= funcall) of
                        true -> case (ArgVals =:= nil orelse ArgVals =:= []) of
                            true -> xae_raise_arity_min("funcall", 1, 0);
                            false -> xae_apply_tail_d(al_car(ArgVals), al_cdr(ArgVals), Genv, D)
                        end;
                        false -> case (Bname =:= apply) of
                            true -> case ((ArgVals =:= nil orelse ArgVals =:= []) orelse al_null(al_cdr(ArgVals))) of
                                true -> xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(ArgVals, 0));
                                false -> xae_apply_tail_d(al_car(ArgVals), xae_flatten_apply_args(al_car(ArgVals), al_cdr(ArgVals), nil, 0), Genv, D)
                            end;
                            false -> xae_dispatch_builtin_d(Bname, ArgVals, Genv, D)
                        end
                    end;
                    false -> xae_raise("Not callable")
                end
            end
    end.

%% Tail-applies builtins or interpreted closures, enforcing arity, runtime type guards, contracts, and typed TCO.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_apply_tail(Fn, ArgVals, Genv) ->
    xae_apply_tail_d(Fn, ArgVals, Genv, xae_genv_depth(Genv)).

%% Matches a fixed-length (list ...) pattern element-by-element against a runtime list value.
xae_match_list_elems(Pats, Val, Lenv, Genv) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> case (Val =:= nil orelse Val =:= []) of
            true -> [true | Lenv];
            false -> nil
        end;
        false -> case (not (is_list(Val) andalso Val =/= [])) of
            true -> nil;
            false -> R1 = xae_match_pat(al_car(Pats), al_car(Val), Lenv, Genv),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> nil;
                false -> xae_match_list_elems(al_cdr(Pats), al_cdr(Val), al_cdr(R1), Genv)
            end
        end
    end.

%% Matches positional sub-patterns against vector or struct/ADT payload slots starting at a given index.
xae_match_vec_elems(Pats, Val, Idx, N, Lenv, Genv) ->
    case (Idx >= N) of
        true -> [true | Lenv];
        false ->
            R1 = xae_match_pat(al_car(Pats), al_at(Val, Idx), Lenv, Genv),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> nil;
                false -> xae_match_vec_elems(al_cdr(Pats), Val, al_wrap((Idx + 1)), N, al_cdr(R1), Genv)
            end
    end.

%% Evaluates an (or ...) pattern left-to-right, returning bindings from the first matching alternative.
xae_match_or_pats(Pats, Val, Lenv, Genv) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> nil;
        false ->
            R1 = xae_match_pat(al_car(Pats), Val, Lenv, Genv),
            case al_truthy(R1) of
                true -> R1;
                false -> xae_match_or_pats(al_cdr(Pats), Val, Lenv, Genv)
            end
    end.

%% Looks up a struct or ADT variant descriptor in the registry with case-insensitive symbol fallback.
% -spec xae_struct_lookup(any(), xae_sym_map()) -> any().
xae_struct_lookup(S, Smap) ->
    case maps:get(S, Smap, nil) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case is_atom(S) of
        true -> maps:get(al_sym(string:lowercase(al_str(S))), Smap, nil);
        false -> nil
    end end.

%% Tests whether a symbol names a registered ADT variant (identified by an integer variant tag).
% -spec xae_is_adt_variant_sym_p(any(), xae_sym_map()) -> boolean().
xae_is_adt_variant_sym_p(S, Smap) ->
    case (not is_atom(S)) of
        true -> nil;
        false ->
            St = xae_struct_lookup(S, Smap),
            ((not (St =:= nil orelse St =:= [])) andalso is_number(al_car(St)))
    end.

%% Determines whether a match form targets an ADT so exhaustiveness, wildcard, and t/else rules match AOT.
% -spec xae_is_adt_match_p(any(), xae_sym_map()) -> boolean().
xae_is_adt_match_p(Cls, Smap) ->
    case ((Cls =:= nil orelse Cls =:= []) orelse (not (is_list(Cls) andalso Cls =/= []))) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_is_adt_match_p(al_cdr(Cls), Smap);
                false ->
                    Pat = al_car(Cl),
                    case ((is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat))) of
                        true -> case al_truthy(xae_is_adt_variant_sym_p(al_car(Pat), Smap)) of
                            true -> true;
                            false -> xae_is_adt_match_p(al_cdr(Cls), Smap)
                        end;
                        false -> case is_atom(Pat) of
                            true -> Sn = string:lowercase(al_str(Pat)),
                            case ((Sn =:= "_") orelse (Sn =:= "else") orelse (Sn =:= "t") orelse (Sn =:= "nil")) of
                                true -> xae_is_adt_match_p(al_cdr(Cls), Smap);
                                false -> case al_truthy(xae_is_adt_variant_sym_p(Pat, Smap)) of
                                    true -> true;
                                    false -> xae_is_adt_match_p(al_cdr(Cls), Smap)
                                end
                            end;
                            false -> xae_is_adt_match_p(al_cdr(Cls), Smap)
                        end
                    end
            end
    end.

%% Normalizes a bare top-level else clause head to the non-binding wildcard _ in every match and recv-match
%% (top-level t only in ADT matches), like the compiler; an else nested in a pattern is an ordinary variable.
xae_norm_top_pat(Pat, IsAdt) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (string:lowercase(al_str(Pat)) =:= "else")) of
        true -> '_';
        false -> case (al_truthy(IsAdt) andalso (Pat =:= true)) of
            true -> '_';
            false -> Pat
        end
    end.

%% Matches a single pattern (literal, variable, wildcard, list, cons, vec, or, struct, ADT variant) against a value.
xae_match_pat(Pat, Val, Lenv, Genv) ->
    case (Pat =:= nil orelse Pat =:= []) of
        true -> case (Val =:= nil orelse Val =:= []) of
            true -> [true | Lenv];
            false -> nil
        end;
        false -> case (Pat =:= true) of
            true -> case (Val =:= true) of
                true -> [true | Lenv];
                false -> nil
            end;
            false -> case (is_number(Pat) orelse is_list(Pat)) of
                true -> case (Val =:= Pat) of
                    true -> [true | Lenv];
                    false -> nil
                end;
                false -> case is_atom(Pat) of
                    true -> case (Pat =:= '_') of
                        true -> [true | Lenv];
                        false -> case (Pat =:= nil) of
                            true -> case (Val =:= nil orelse Val =:= []) of
                                true -> [true | Lenv];
                                false -> nil
                            end;
                            false -> case (Pat =:= true) of
                                true -> case (Val =:= true) of
                                    true -> [true | Lenv];
                                    false -> nil
                                end;
                                false -> St = xae_struct_lookup(Pat, xae_genv_structs(Genv)),
                                case ((not (St =:= nil orelse St =:= [])) andalso is_number(al_car(St))) of
                                    true ->
                                        Vtag = al_car(St),
                                        Nf = al_cdr(St),
                                        case (not (Nf =:= 0)) of
                                            true -> xae_raise(("match: wrong arity for variant " ++ al_str(Pat)));
                                            false -> case ((is_tuple(Val) andalso element(1, Val) =:= al_vec) andalso (al_len(Val) =:= 1) andalso is_number(al_at(Val, 0)) andalso (al_at(Val, 0) =:= Vtag)) of
                                                true -> [true | Lenv];
                                                false -> nil
                                            end
                                        end;
                                    false -> [true | [[Pat | Val] | Lenv]]
                                end
                            end
                        end
                    end;
                    false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                        true -> case (Val =:= Pat) of
                            true -> [true | Lenv];
                            false -> nil
                        end;
                        false -> Hd = al_car(Pat),
                        Pargs = al_cdr(Pat),
                        case (not is_atom(Hd)) of
                            true -> xae_raise("match: invalid pattern");
                            false -> case (Hd =:= quote) of
                                true -> case ((is_list(Pargs) andalso Pargs =/= []) andalso (Val =:= al_car(Pargs))) of
                                    true -> [true | Lenv];
                                    false -> nil
                                end;
                                false -> case (Hd =:= '__xa_vec_lit') of
                                    true -> case (Val =:= al_apply(vec, Pargs)) of
                                        true -> [true | Lenv];
                                        false -> nil
                                    end;
                                    false -> case (Hd =:= list) of
                                        true -> xae_match_list_elems(Pargs, Val, Lenv, Genv);
                                        false -> case (Hd =:= cons) of
                                            true -> case (not ((is_list(Pargs) andalso Pargs =/= []) andalso al_pairp(al_cdr(Pargs)) andalso al_null(al_cdr(al_cdr(Pargs))))) of
                                                true -> xae_raise("match: cons pattern expects 2 args");
                                                false -> case (not (is_list(Val) andalso Val =/= [])) of
                                                    true -> nil;
                                                    false -> R1 = xae_match_pat(al_car(Pargs), al_car(Val), Lenv, Genv),
                                                    case (R1 =:= nil orelse R1 =:= []) of
                                                        true -> nil;
                                                        false -> xae_match_pat(al_car(al_cdr(Pargs)), al_cdr(Val), al_cdr(R1), Genv)
                                                    end
                                                end
                                            end;
                                            false -> case (Hd =:= vec) of
                                                true -> K = xae_proper_list_len_loop(Pargs, 0),
                                                case ((is_tuple(Val) andalso element(1, Val) =:= al_vec) andalso (al_len(Val) =:= K)) of
                                                    true -> xae_match_vec_elems(Pargs, Val, 0, K, Lenv, Genv);
                                                    false -> nil
                                                end;
                                                false -> case (Hd =:= 'or') of
                                                    true -> xae_match_or_pats(Pargs, Val, Lenv, Genv);
                                                    false -> St_1 = xae_struct_lookup(Hd, xae_genv_structs(Genv)),
                                                    case (St_1 =:= nil orelse St_1 =:= []) of
                                                        true -> xae_raise(("match: unknown pattern head: " ++ al_str(Hd)));
                                                        false ->
                                                            Tag = al_car(St_1),
                                                            Nf_1 = al_cdr(St_1),
                                                            Np = xae_proper_list_len_loop(Pargs, 0),
                                                            case (not (Np =:= Nf_1)) of
                                                                true -> xae_raise(("match: wrong arity for struct " ++ al_str(Hd)));
                                                                false -> case ((is_tuple(Val) andalso element(1, Val) =:= al_vec) andalso (al_len(Val) =:= al_wrap((Nf_1 + 1))) andalso (al_at(Val, 0) =:= Tag)) of
                                                                    true -> xae_match_vec_elems(Pargs, Val, 1, al_wrap((Nf_1 + 1)), Lenv, Genv);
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

%% Checks a sequence of sub-patterns for duplicate bound variable names.
xae_pat_check_dups_list(Pats, Genv, Seen) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Seen;
        false -> case (not (is_list(Pats) andalso Pats =/= [])) of
            true -> xae_raise("match: invalid pattern list");
            false -> xae_pat_check_dups_list(al_cdr(Pats), Genv, xae_pat_check_dups(al_car(Pats), Genv, Seen))
        end
    end.

%% Checks duplicate variables within each (or ...) alternative against the shared outer seen set.
xae_pat_check_dups_or(Pats, Genv, BaseSeen, MergedSeen) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> MergedSeen;
        false -> case (not (is_list(Pats) andalso Pats =/= [])) of
            true -> xae_raise("match: invalid or pattern");
            false -> Bseen = xae_pat_check_dups(al_car(Pats), Genv, BaseSeen),
            xae_pat_check_dups_or(al_cdr(Pats), Genv, BaseSeen, map_merge(MergedSeen, Bseen))
        end
    end.

%% Rejects duplicate pattern variable bindings within a match arm for compiler parity.
xae_pat_check_dups(Pat, Genv, Seen) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> Seen;
        false -> case is_atom(Pat) of
            true -> case ((Pat =:= '_') orelse (Pat =:= nil) orelse (Pat =:= true)) of
                true -> Seen;
                false ->
                    St = xae_struct_lookup(Pat, xae_genv_structs(Genv)),
                    case ((not (St =:= nil orelse St =:= [])) andalso is_number(al_car(St))) of
                        true -> Seen;
                        false -> case maps:is_key(Pat, Seen) of
                            true -> xae_raise(("Match error: duplicate pattern variable " ++ al_str(Pat)));
                            false -> al_put(Seen, Pat, true)
                        end
                    end
            end;
            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                true -> Seen;
                false -> Hd = al_car(Pat),
                Pargs = al_cdr(Pat),
                case (not is_atom(Hd)) of
                    true -> xae_raise("match: invalid pattern");
                    false -> case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit')) of
                        true -> Seen;
                        false -> case (Hd =:= 'or') of
                            true -> xae_pat_check_dups_or(Pargs, Genv, Seen, Seen);
                            false -> xae_pat_check_dups_list(Pargs, Genv, Seen)
                        end
                    end
                end
            end
        end
    end.

%% Collects the variables one or-pattern alternative binds (a nested or-pattern contributes its first
%% alternative), mirroring the compiler's binder-consistency rule.
xae_pat_or_vars(Pat, Genv, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> case ((Pat =:= '_') orelse (Pat =:= nil) orelse (Pat =:= true)) of
                true -> Acc;
                false ->
                    St = xae_struct_lookup(Pat, xae_genv_structs(Genv)),
                    case ((not (St =:= nil orelse St =:= [])) andalso is_number(al_car(St))) of
                        true -> Acc;
                        false -> al_put(Acc, Pat, true)
                    end
            end;
            false -> case ((not (is_list(Pat) andalso Pat =/= [])) orelse (not is_atom(al_car(Pat)))) of
                true -> Acc;
                false -> case ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit')) of
                    true -> Acc;
                    false -> case (al_car(Pat) =:= 'or') of
                        true -> case al_pairp(al_cdr(Pat)) of
                            true -> xae_pat_or_vars(al_car(al_cdr(Pat)), Genv, Acc);
                            false -> Acc
                        end;
                        false -> xae_pat_or_vars_list(al_cdr(Pat), Genv, Acc)
                    end
                end
            end
        end
    end.

%% Folds xae-pat-or-vars over the sub-patterns of a compound pattern.
xae_pat_or_vars_list(Pats, Genv, Acc) ->
    case (is_list(Pats) andalso Pats =/= []) of
        true -> xae_pat_or_vars_list(al_cdr(Pats), Genv, xae_pat_or_vars(al_car(Pats), Genv, Acc));
        false -> Acc
    end.

%% Tests whether every key of a variable list is present in a variable map.
xae_var_keys_in_p(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Ks), M) of
            true -> xae_var_keys_in_p(al_cdr(Ks), M);
            false -> nil
        end
    end.

%% Rejects an or-pattern alternative whose bound variables differ from the first alternative's.
xae_pat_check_or_alts(Alts, Genv, Ref) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> true;
        false ->
            Vs = xae_pat_or_vars(al_car(Alts), Genv, #{}),
            case ((al_len(Vs) =:= al_len(Ref)) andalso al_truthy(xae_var_keys_in_p(maps:keys(Vs), Ref))) of
                true -> xae_pat_check_or_alts(al_cdr(Alts), Genv, Ref);
                false -> xae_raise("Match error: or-pattern alternatives must bind identical variables")
            end
    end.

%% Validates every or-pattern nested anywhere in a match pattern (non-empty proper list, identical binders),
%% raising the compiler's diagnostics.
xae_pat_check_ors(Pat, Genv) ->
    case ((not (is_list(Pat) andalso Pat =/= [])) orelse (not is_atom(al_car(Pat)))) of
        true -> true;
        false -> case ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit')) of
            true -> true;
            false -> case (al_car(Pat) =:= 'or') of
                true ->
                    case (al_null(al_cdr(Pat)) orelse (xae_proper_list_len_loop(al_cdr(Pat), 0) < 0)) of
                        true -> xae_raise("Match error: invalid or-pattern");
                        false -> xae_pat_check_or_alts(al_cdr(al_cdr(Pat)), Genv, xae_pat_or_vars(al_car(al_cdr(Pat)), Genv, #{}))
                    end;
                false -> true
            end,
            xae_pat_check_ors_list(al_cdr(Pat), Genv)
        end
    end.

%% Applies xae-pat-check-ors to each sub-pattern of a compound pattern.
xae_pat_check_ors_list(Pats, Genv) ->
    case (is_list(Pats) andalso Pats =/= []) of
        true ->
            xae_pat_check_ors(al_car(Pats), Genv),
            xae_pat_check_ors_list(al_cdr(Pats), Genv);
        false -> true
    end.

%% Parses a match clause into #(pat has-guard guard-expr body-forms), validating optional :when guards.
xae_split_match_clause(Cl) ->
    case ((not (is_list(Cl) andalso Cl =/= [])) orelse (xae_proper_list_len_loop(Cl, 0) < 0)) of
        true -> xae_raise("Match error: invalid match clause");
        false ->
            Pat = al_car(Cl),
            Crest = al_cdr(Cl),
            case ((is_list(Crest) andalso Crest =/= []) andalso is_atom(al_car(Crest)) andalso (string:lowercase(al_str(al_car(Crest))) =:= ":when")) of
                true ->
                    case (not al_pairp(al_cdr(Crest))) of
                        true -> xae_raise("Match error: :when expects guard expression");
                        false -> case (not al_pairp(al_cdr(al_cdr(Crest)))) of
                            true -> xae_raise("Match error: missing body after :when guard");
                            false -> al_vec([Pat, true, al_car(al_cdr(Crest)), al_cdr(al_cdr(Crest))])
                        end
                    end;
                false -> al_vec([Pat, nil, true, Crest])
            end
    end.

%% Validates all match arms up front for syntax, duplicate binders, and unreachable arms after ADT wildcards.
xae_validate_match_clauses(Cls, Genv, IsAdt) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false -> case (not (is_list(Cls) andalso Cls =/= [])) of
            true -> xae_raise("Malformed match clauses");
            false -> Sc = xae_split_match_clause(al_car(Cls)),
            Pat = al_at(Sc, 0),
            Npat = xae_norm_top_pat(Pat, IsAdt),
            xae_pat_check_dups(Npat, Genv, #{}),
            xae_pat_check_ors(Npat, Genv),
            case (al_truthy(IsAdt) andalso (not al_truthy(al_at(Sc, 1))) andalso (Npat =:= '_') andalso al_pairp(al_cdr(Cls))) of
                true -> xae_raise("Match error: unreachable arm after wildcard");
                false -> xae_validate_match_clauses(al_cdr(Cls), Genv, IsAdt)
            end
        end
    end.

%% Evaluates match arms in order with explicit unboxed depth `d`, preserving tail-call optimization for arm bodies.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_match_clauses_d(any(), any(), any(), any(), any(), integer()) -> any().
xae_eval_match_clauses_d(Scrut, Cls, Lenv, Genv, IsAdt, D) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> case al_truthy(IsAdt) of
            true -> xae_raise("Match failure");
            false -> {values, nil, Genv}
        end;
        false -> case (not (is_list(Cls) andalso Cls =/= [])) of
            true -> xae_raise("Malformed match clauses");
            false -> Sc = xae_split_match_clause(al_car(Cls)),
            Pat = al_at(Sc, 0),
            Hasg = al_at(Sc, 1),
            Guard = al_at(Sc, 2),
            Body = al_at(Sc, 3),
            Res = xae_match_pat(xae_norm_top_pat(Pat, IsAdt), Scrut, Lenv, Genv),
            case (Res =:= nil orelse Res =:= []) of
                true -> xae_eval_match_clauses_d(Scrut, al_cdr(Cls), Lenv, Genv, IsAdt, D);
                false -> case (not al_truthy(Hasg)) of
                    true -> case (Body =:= nil orelse Body =:= []) of
                        true -> {values, nil, Genv};
                        false -> xae_eval_seq_d(Body, al_cdr(Res), Genv, D)
                    end;
                    false -> {values, Gv, Ng} = xae_eval_nt_d(Guard, al_cdr(Res), Genv, D),
                    case al_truthy(Gv) of
                        true ->
                            case (Body =:= nil orelse Body =:= []) of
                                true -> {values, nil, Ng};
                                false -> xae_eval_seq_d(Body, al_cdr(Res), Ng, D)
                            end;
                        false -> xae_eval_match_clauses_d(Scrut, al_cdr(Cls), Lenv, Ng, IsAdt, D)
                    end
                end
            end
        end
    end.

%% Evaluates match arms in order with optional :when guards, raising Match failure on unmatched ADT scrutinees.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_match_clauses(Scrut, Cls, Lenv, Genv, IsAdt) ->
    xae_eval_match_clauses_d(Scrut, Cls, Lenv, Genv, IsAdt, xae_genv_depth(Genv)).

%% Recognizes built-in Alien type names and reserved keywords that cannot be used as generic type parameters.
xae_known_type_sym_p(Sym) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(Sym)),
            ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum") orelse (S =:= "f64") orelse (S =:= "float") orelse (S =:= "bool") orelse (S =:= "boolean") orelse (S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol") orelse (S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec") orelse (S =:= "vec") orelse (S =:= "vector") orelse (S =:= "pvec") orelse (S =:= "map") orelse (S =:= "pid") orelse (S =:= "any") orelse (S =:= "t") orelse (S =:= "nil") orelse (S =:= "_") orelse (S =:= "list") orelse (S =:= "pair") orelse (S =:= "fn") orelse (S =:= "function") orelse (S =:= "values") orelse (S =:= "struct") orelse (S =:= "data") orelse (S =:= "type") orelse (S =:= "module") orelse (S =:= "import"))
    end.

%% Recognizes built-in atomic type names valid bare in type positions (excluding declaration keywords).
xae_atomic_type_sym_p(Sym) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(Sym)),
            ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum") orelse (S =:= "f64") orelse (S =:= "float") orelse (S =:= "bool") orelse (S =:= "boolean") orelse (S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol") orelse (S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec") orelse (S =:= "vec") orelse (S =:= "vector") orelse (S =:= "pvec") orelse (S =:= "map") orelse (S =:= "pid") orelse (S =:= "any") orelse (S =:= "t") orelse (S =:= "nil") orelse (S =:= "_") orelse (S =:= "list") orelse (S =:= "pair") orelse (S =:= "fn") orelse (S =:= "function"))
    end.

%% Lists the container base types eligible for ! uniqueness/FBIP annotations.
xae_type_fbip_base_p(S) ->
    ((S =:= "vec") orelse (S =:= "map") orelse (S =:= "i64-vec") orelse (S =:= "f64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec")).

%% Tests whether a symbol starts with '!' (used for capability and uniqueness type annotations).
xae_sym_bang_p(X) ->
    case is_atom(X) of true -> begin
        S = al_str(X),
        ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
    end; false -> nil end.

%% Validates a !-prefixed uniqueness type annotation and returns its lowercase base container name.
xae_check_bang_type(Typ) ->
    S = case is_list(Typ) of
        true -> Typ;
        false -> al_str(Typ)
    end,
    Base = case (al_len(S) > 1) of
        true -> string:lowercase(al_sub(S, 1, al_len(S)));
        false -> ""
    end,
    case al_truthy(xae_type_fbip_base_p(Base)) of
        true -> Base;
        false -> xae_raise("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
    end.

%% Validates every type expression element in a proper type argument list with the given allow-bang policy.
xae_validate_type_expr_list(Xs, AllowBang) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_validate_type_expr_bangs_in(al_car(Xs), AllowBang),
            xae_validate_type_expr_list(al_cdr(Xs), AllowBang);
            false -> xae_raise("Type error: malformed type argument list")
        end
    end.

%% Validates !-uniqueness annotations (disallowing nested !), container arities, and non-type/reserved/wildcard args inside type expressions.
xae_validate_type_expr_bangs_in(Texpr, AllowBang) ->
    case (Texpr =:= nil orelse Texpr =:= []) of
        true -> case al_truthy(AllowBang) of
            true -> true;
            false -> xae_raise("Type error: invalid type argument nil")
        end;
        false -> case is_atom(Texpr) of
            true -> case al_truthy(xae_sym_bang_p(Texpr)) of
                true -> case al_truthy(AllowBang) of
                    true ->
                        xae_check_bang_type(Texpr),
                        true;
                    false -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
                end;
                false -> case (not al_truthy(AllowBang)) of
                    true -> S = string:lowercase(al_str(Texpr)),
                    case ((S =:= "values") orelse (S =:= "struct") orelse (S =:= "data") orelse (S =:= "type") orelse (S =:= "module") orelse (S =:= "import") orelse (S =:= "_") orelse (S =:= "nil") orelse (S =:= "t")) of
                        true -> xae_raise(("Type error: invalid type argument " ++ S));
                        false -> true
                    end;
                    false -> true
                end
            end;
            false -> case (is_list(Texpr) andalso Texpr =/= []) of
                true -> case (is_atom(al_car(Texpr)) andalso (not al_null(al_car(Texpr))) andalso (xae_proper_list_len_loop(Texpr, 0) >= 0)) of
                    true ->
                        Hd = al_car(Texpr),
                        Args = al_cdr(Texpr),
                        Isb = xae_sym_bang_p(Hd),
                        S_1 = case al_truthy(Isb) of
                            true -> xae_check_bang_type(Hd);
                            false -> string:lowercase(al_str(Hd))
                        end,
                        N = xae_proper_list_len_loop(Args, 0),
                        case (al_truthy(Isb) andalso (not al_truthy(AllowBang))) of
                            true -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level");
                            false -> case (al_truthy(Isb) andalso (S_1 =:= "vec")) of
                                true -> case (not (N =:= 1)) of
                                    true -> xae_raise("Type error: !vec expects 1 type argument");
                                    false -> xae_validate_type_expr_list(Args, nil)
                                end;
                                false -> case (al_truthy(Isb) andalso (S_1 =:= "map")) of
                                    true -> case (not (N =:= 2)) of
                                        true -> xae_raise("Type error: !map expects 2 type arguments");
                                        false -> xae_validate_type_expr_list(Args, nil)
                                    end;
                                    false -> case al_truthy(Isb) of
                                        true -> xae_raise(("Type error: uniqueness annotation !" ++ S_1 ++ " cannot be parameterized"));
                                        false -> case ((S_1 =:= "vec") orelse (S_1 =:= "list") orelse (S_1 =:= "pvec")) of
                                            true -> case (not (N =:= 1)) of
                                                true -> xae_raise(("Type error: " ++ S_1 ++ " expects 1 type argument"));
                                                false -> xae_validate_type_expr_list(Args, nil)
                                            end;
                                            false -> case ((S_1 =:= "map") orelse (S_1 =:= "pair")) of
                                                true -> case (not (N =:= 2)) of
                                                    true -> xae_raise(("Type error: " ++ S_1 ++ " expects 2 type arguments"));
                                                    false -> xae_validate_type_expr_list(Args, nil)
                                                end;
                                                false -> case (S_1 =:= "values") of
                                                    true -> case (N < 1) of
                                                        true -> xae_raise("Type error: values expects at least 1 type argument");
                                                        false -> xae_validate_type_expr_list(Args, nil)
                                                    end;
                                                    false -> case (S_1 =:= "struct") of
                                                        true -> case ((not (N =:= 1)) orelse (not is_atom(al_car(Args))) orelse al_null(al_car(Args))) of
                                                            true -> xae_raise("Type error: invalid struct type specifier");
                                                            false -> true
                                                        end;
                                                        false -> case ((S_1 =:= "fn") orelse (S_1 =:= "function")) of
                                                            true -> case ((not (N =:= 2)) orelse (xae_proper_list_len_loop(al_car(Args), 0) < 0)) of
                                                                true -> xae_raise(("Type error: invalid " ++ S_1 ++ " type specifier"));
                                                                false ->
                                                                    xae_validate_type_expr_list(al_car(Args), nil),
                                                                    xae_validate_type_expr_bangs_in(al_car(al_cdr(Args)), nil)
                                                            end;
                                                            false -> xae_validate_type_expr_list(Args, nil)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                    false -> xae_raise(("Type error: invalid type expression " ++ xae_format_sexp(Texpr)))
                end;
                false -> case al_truthy(AllowBang) of
                    true -> xae_raise(("Type error: invalid type expression " ++ xae_format_sexp(Texpr)));
                    false -> xae_raise(("Type error: invalid type argument " ++ xae_format_sexp(Texpr)))
                end
            end
        end
    end.

%% Top-level entry validating !-uniqueness annotations and container type arguments inside a type expression.
xae_validate_type_expr_bangs(Texpr) ->
    xae_validate_type_expr_bangs_in(Texpr, true).

%% Recognizes built-in parameterized type constructors (vec, list, map, pair, values, fn, struct).
xae_builtin_type_ctor_p(S) ->
    ((S =:= "vec") orelse (S =:= "pvec") orelse (S =:= "list") orelse (S =:= "map") orelse (S =:= "pair") orelse (S =:= "values") orelse (S =:= "fn") orelse (S =:= "struct")).

%% Validates and lowercases generic type parameters, rejecting reserved names, slashes, !-prefixes, and duplicates.
xae_parse_tparams_loop(Ps, Nstr, Seen, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case (not is_atom(P)) of
                true -> xae_raise(("Type error: invalid type parameter " ++ al_str(P) ++ " in " ++ Nstr));
                false ->
                    Raw = al_str(P),
                    Low = string:lowercase(Raw),
                    case ((al_len(Raw) =:= 0) orelse (al_at(Raw, 0) =:= 33) orelse (string_find(Raw, "/", 0) >= 0) orelse al_truthy(xae_known_type_sym_p(P))) of
                        true -> xae_raise(("Type error: invalid type parameter " ++ Raw ++ " in " ++ Nstr));
                        false -> case maps:is_key(Low, Seen) of
                            true -> xae_raise(("Type error: duplicate type parameter " ++ Low ++ " in " ++ Nstr));
                            false -> xae_parse_tparams_loop(al_cdr(Ps), Nstr, al_put(Seen, Low, true), [Low | Acc])
                        end
                    end
            end
    end.

%% Parses a struct or data type header (bare name or generic (Name T ...)) into #(name arity tparams).
xae_parse_type_hdr(Hdr, Errpfx) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> al_vec([string:lowercase(al_str(Hdr)), 0, nil]);
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso (xae_proper_list_len_loop(Hdr, 0) >= 0) andalso is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr)))) of
            true -> Nstr = string:lowercase(al_str(al_car(Hdr))),
            case (not al_pairp(al_cdr(Hdr))) of
                true -> xae_raise(("Type error: generic " ++ Nstr ++ " expects at least 1 type parameter"));
                false ->
                    Tps = xae_parse_tparams_loop(al_cdr(Hdr), Nstr, #{}, nil),
                    al_vec([Nstr, xae_proper_list_len_loop(Tps, 0), Tps])
            end;
            false -> xae_raise((Errpfx ++ ": expected type name"))
        end
    end.

%% Extracts the function or type name symbol from a plain symbol or generic (Name T ...) header, or nil if invalid.
xae_def_hdr_name(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> Hdr;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr)))) of
            true -> al_car(Hdr);
            false -> nil
        end
    end.

%% Parses a def/def-/defun/defun-local header (name or (name tp1 ...)) into #(name-sym tparams tpset), rejecting invalid headers.
xae_parse_fn_hdr(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> al_vec([Hdr, nil, #{}]);
        false -> case (is_list(Hdr) andalso Hdr =/= []) of
            true -> case (xae_proper_list_len_loop(Hdr, 0) < 0) of
                true -> xae_raise("Type error: malformed generic function header");
                false -> case ((not is_atom(al_car(Hdr))) orelse al_null(al_car(Hdr))) of
                    true -> xae_raise("Type error: invalid generic function header");
                    false -> case (not al_pairp(al_cdr(Hdr))) of
                        true -> xae_raise(("Type error: generic " ++ string:lowercase(al_str(al_car(Hdr))) ++ " expects at least 1 type parameter"));
                        false -> Nstr = string:lowercase(al_str(al_car(Hdr))),
                        Tps = xae_parse_tparams_loop(al_cdr(Hdr), Nstr, #{}, nil),
                        al_vec([al_car(Hdr), Tps, xae_tparam_set(Tps, #{})])
                    end
                end
            end;
            false -> xae_raise("defun requires name, params, and body")
        end
    end.

%% Parses a (type Alias ...) or (type (Alias tp1 ...) ...) header into #(name arity tparams), rejecting reserved or invalid names.
xae_parse_type_alias_hdr(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> Raw = al_str(Hdr),
        Low = string:lowercase(Raw),
        case ((al_len(Raw) =:= 0) orelse al_truthy(xae_sym_bang_p(Hdr)) orelse al_truthy(xae_known_type_sym_p(Hdr))) of
            true -> xae_raise(("Type error: invalid type alias name " ++ Raw));
            false -> al_vec([Low, 0, nil])
        end;
        false -> case (is_list(Hdr) andalso Hdr =/= []) of
            true -> case (xae_proper_list_len_loop(Hdr, 0) < 0) of
                true -> xae_raise("Type error: malformed type alias header");
                false -> case ((not is_atom(al_car(Hdr))) orelse al_null(al_car(Hdr))) of
                    true -> xae_raise("Type error: invalid type alias header");
                    false -> Raw_1 = al_str(al_car(Hdr)),
                    Low_1 = string:lowercase(Raw_1),
                    case ((al_len(Raw_1) =:= 0) orelse al_truthy(xae_sym_bang_p(al_car(Hdr))) orelse al_truthy(xae_known_type_sym_p(al_car(Hdr)))) of
                        true -> xae_raise(("Type error: invalid type alias name " ++ Raw_1));
                        false -> case (not al_pairp(al_cdr(Hdr))) of
                            true -> xae_raise(("Type error: generic " ++ Low_1 ++ " expects at least 1 type parameter"));
                            false -> Tps = xae_parse_tparams_loop(al_cdr(Hdr), Low_1, #{}, nil),
                            al_vec([Low_1, xae_proper_list_len_loop(Tps, 0), Tps])
                        end
                    end
                end
            end;
            false -> xae_raise("Type error: invalid type alias header")
        end
    end.

%% Scans for the rightmost '/' in a qualified name to separate module prefix from local type name.
% -spec xae_split_mod_prefix_loop(string(), integer(), integer()) -> xae_str_pair().
xae_split_mod_prefix_loop(S, I, Last) ->
    case (I >= al_len(S)) of
        true ->
            case (Last < 0) of
                true -> ["" | S];
                false -> [al_sub(S, 0, al_wrap((Last + 1))) | al_sub(S, al_wrap((Last + 1)), al_len(S))]
            end;
        false ->
            xae_split_mod_prefix_loop(S, al_wrap((I + 1)), case (al_at(S, I) =:= 47) of
    true -> I;
    false -> Last
end)
    end.

%% Splits a possibly module-qualified type name into (prefix-with-slash . base-name).
% -spec xae_split_mod_prefix(string()) -> xae_str_pair().
xae_split_mod_prefix(S) ->
    xae_split_mod_prefix_loop(S, 0, -1).

%% Queries the registered generic type-parameter arity for a declared struct, data type, or type alias.
% -spec xae_lookup_tdecl_arity(string(), xae_sym_map()) -> any().
xae_lookup_tdecl_arity(Nm, Smap) ->
    Hit = maps:get(al_sym(("__typ_decl:" ++ Nm)), Smap, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> Hit;
        false -> nil
    end.

%% Looks up a registered type alias record #(tparams rhs) by lowercase name, returning nil when absent.
% -spec xae_lookup_alias(string(), xae_sym_map()) -> any().
xae_lookup_alias(Nm, Smap) ->
    maps:get(al_sym(("__typ_alias:" ++ Nm)), Smap, nil).

%% Collects all alias names referenced across a list of type expressions for cycle detection.
% -spec xae_alias_refs_list(any(), xae_str_set(), xae_sym_map(), xae_str_list()) -> xae_str_list().
xae_alias_refs_list(Xs, Tpset, Smap, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> xae_alias_refs_list(al_cdr(Xs), Tpset, Smap, xae_alias_refs_loop(al_car(Xs), Tpset, Smap, Acc))
    end.

%% Walks a type expression collecting every referenced type alias name while ignoring bound type parameters.
% -spec xae_alias_refs_loop(any(), xae_str_set(), xae_sym_map(), xae_str_list()) -> xae_str_list().
xae_alias_refs_loop(Texpr, Tpset, Smap, Acc) ->
    case (Texpr =:= nil orelse Texpr =:= []) of
        true -> Acc;
        false -> case is_atom(Texpr) of
            true -> case al_truthy(xae_sym_bang_p(Texpr)) of
                true -> Acc;
                false ->
                    S = string:lowercase(al_str(Texpr)),
                    case (maps:is_key(S, Tpset) orelse al_null(xae_lookup_alias(S, Smap))) of
                        true -> Acc;
                        false -> [S | Acc]
                    end
            end;
            false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso (xae_proper_list_len_loop(Texpr, 0) >= 0) andalso is_atom(al_car(Texpr)) andalso (not al_null(al_car(Texpr)))) of
                true -> Hd = al_car(Texpr),
                Hs = string:lowercase(al_str(Hd)),
                Args = al_cdr(Texpr),
                Acc1 = case (al_truthy(xae_sym_bang_p(Hd)) orelse al_null(xae_lookup_alias(Hs, Smap))) of
                    true -> Acc;
                    false -> [Hs | Acc]
                end,
                case (((Hs =:= "fn") orelse (Hs =:= "function")) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args)))) of
                    true -> xae_alias_refs_loop(al_car(al_cdr(Args)), Tpset, Smap, xae_alias_refs_list(al_car(Args), Tpset, Smap, Acc1));
                    false -> xae_alias_refs_list(Args, Tpset, Smap, Acc1)
                end;
                false -> case (is_list(Texpr) andalso Texpr =/= []) of
                    true -> xae_alias_refs_loop(al_cdr(Texpr), Tpset, Smap, xae_alias_refs_loop(al_car(Texpr), Tpset, Smap, Acc));
                    false -> Acc
                end
            end
        end
    end.

%% Runs DFS cycle detection over a list of alias dependency names, threading the completed-node set.
% -spec xae_alias_check_dfs_list(xae_str_list(), xae_str_set(), xae_str_set(), xae_sym_map()) -> xae_str_set().
xae_alias_check_dfs_list(Refs, Visiting, Done, Smap) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Done;
        false -> xae_alias_check_dfs_list(al_cdr(Refs), Visiting, xae_alias_check_dfs(al_car(Refs), Visiting, Done, Smap), Smap)
    end.

%% Detects direct or mutual cycles in type alias definitions via DFS and raises a Type error on cycles.
% -spec xae_alias_check_dfs(string(), xae_str_set(), xae_str_set(), xae_sym_map()) -> xae_str_set().
xae_alias_check_dfs(Nm, Visiting, Done, Smap) ->
    case maps:is_key(Nm, Visiting) of
        true -> xae_raise(("Type error: cyclic type alias " ++ Nm));
        false -> case maps:is_key(Nm, Done) of
            true -> Done;
            false -> Arec = xae_lookup_alias(Nm, Smap),
            case (Arec =:= nil orelse Arec =:= []) of
                true -> al_put(Done, Nm, true);
                false ->
                    Tpset = xae_tparam_set(al_at(Arec, 0), #{}),
                    Rhs = al_at(Arec, 1),
                    Refs = xae_alias_refs_loop(Rhs, Tpset, Smap, nil),
                    Done1 = xae_alias_check_dfs_list(Refs, al_put(Visiting, Nm, true), Done, Smap),
                    al_put(Done1, Nm, true)
            end
        end
    end.

%% Checks all registered type alias names in a batch for direct or mutual dependency cycles.
% -spec xae_alias_check_all(xae_str_list(), xae_str_set(), xae_sym_map()) -> xae_str_set().
xae_alias_check_all(Names, Done, Smap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Done;
        false -> xae_alias_check_all(al_cdr(Names), xae_alias_check_dfs(al_car(Names), #{}, Done, Smap), Smap)
    end.

%% Validates every element of a type argument list against declared types, arities, and in-scope type parameters.
xae_validate_type_list(Xs, Smap, Tpset, Intarg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_validate_type_expr(al_car(Xs), Smap, Tpset, Intarg),
            xae_validate_type_list(al_cdr(Xs), Smap, Tpset, Intarg);
            false -> xae_raise("Type error: malformed type argument list")
        end
    end.

%% Strictly validates a surface type expression: !-uniqueness, builtin/user/alias arities, fn types, and scoped type params.
xae_validate_type_expr(Texpr, Smap, Tpset, Intarg) ->
    case (Texpr =:= nil orelse Texpr =:= []) of
        true -> case al_truthy(Intarg) of
            true -> xae_raise("Type error: invalid type argument nil");
            false -> true
        end;
        false -> case is_atom(Texpr) of
            true -> S = string:lowercase(al_str(Texpr)),
            case al_truthy(xae_sym_bang_p(Texpr)) of
                true -> case al_truthy(Intarg) of
                    true -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level");
                    false ->
                        xae_check_bang_type(Texpr),
                        true
                end;
                false -> case al_truthy(xae_atomic_type_sym_p(Texpr)) of
                    true -> case (al_truthy(Intarg) andalso ((S =:= "t") orelse (S =:= "nil") orelse (S =:= "_"))) of
                        true -> xae_raise(("Type error: invalid type argument " ++ S));
                        false -> true
                    end;
                    false -> case al_truthy(xae_known_type_sym_p(Texpr)) of
                        true -> xae_raise(("Type error: invalid type expression " ++ S));
                        false -> case maps:is_key(S, Tpset) of
                            true -> true;
                            false -> Ar = xae_lookup_tdecl_arity(S, Smap),
                            case (Ar =:= nil orelse Ar =:= []) of
                                true -> xae_raise(("Type error: unknown type " ++ S));
                                false -> case (Ar =:= 0) of
                                    true -> true;
                                    false -> xae_raise(("Type error: type " ++ S ++ " expects " ++ al_str(Ar) ++ case (Ar =:= 1) of
    true -> " type argument, got 0";
    false -> " type arguments, got 0"
end))
                                end
                            end
                        end
                    end
                end
            end;
            false -> case (is_list(Texpr) andalso Texpr =/= []) of
                true -> case (not ((xae_proper_list_len_loop(Texpr, 0) >= 0) andalso is_atom(al_car(Texpr)) andalso (not al_null(al_car(Texpr))))) of
                    true -> xae_raise(("Type error: invalid type expression " ++ xae_format_sexp(Texpr)));
                    false ->
                        Hd = al_car(Texpr),
                        Args = al_cdr(Texpr),
                        Isb = xae_sym_bang_p(Hd),
                        S_1 = case al_truthy(Isb) of
                            true -> xae_check_bang_type(Hd);
                            false -> string:lowercase(al_str(Hd))
                        end,
                        N = xae_proper_list_len_loop(Args, 0),
                        case (al_truthy(Isb) andalso al_truthy(Intarg)) of
                            true -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level");
                            false -> case (al_truthy(Isb) andalso (S_1 =:= "vec")) of
                                true -> case (not (N =:= 1)) of
                                    true -> xae_raise("Type error: !vec expects 1 type argument");
                                    false -> xae_validate_type_expr(al_car(Args), Smap, Tpset, true)
                                end;
                                false -> case (al_truthy(Isb) andalso (S_1 =:= "map")) of
                                    true -> case (not (N =:= 2)) of
                                        true -> xae_raise("Type error: !map expects 2 type arguments");
                                        false -> xae_validate_type_list(Args, Smap, Tpset, true)
                                    end;
                                    false -> case al_truthy(Isb) of
                                        true -> xae_raise(("Type error: uniqueness annotation !" ++ S_1 ++ " cannot be parameterized"));
                                        false -> case ((S_1 =:= "vec") orelse (S_1 =:= "list") orelse (S_1 =:= "pvec")) of
                                            true -> case (not (N =:= 1)) of
                                                true -> xae_raise(("Type error: " ++ S_1 ++ " expects 1 type argument"));
                                                false -> xae_validate_type_expr(al_car(Args), Smap, Tpset, true)
                                            end;
                                            false -> case ((S_1 =:= "map") orelse (S_1 =:= "pair")) of
                                                true -> case (not (N =:= 2)) of
                                                    true -> xae_raise(("Type error: " ++ S_1 ++ " expects 2 type arguments"));
                                                    false -> xae_validate_type_list(Args, Smap, Tpset, true)
                                                end;
                                                false -> case (S_1 =:= "values") of
                                                    true -> case (N < 1) of
                                                        true -> xae_raise("Type error: values expects at least 1 type argument");
                                                        false -> xae_validate_type_list(Args, Smap, Tpset, true)
                                                    end;
                                                    false -> case (S_1 =:= "struct") of
                                                        true -> case ((not (N =:= 1)) orelse (not is_atom(al_car(Args))) orelse al_null(al_car(Args))) of
                                                            true -> xae_raise("Type error: invalid struct type specifier");
                                                            false -> true
                                                        end;
                                                        false -> case ((S_1 =:= "fn") orelse (S_1 =:= "function")) of
                                                            true -> case ((not (N =:= 2)) orelse (xae_proper_list_len_loop(al_car(Args), 0) < 0)) of
                                                                true -> xae_raise(("Type error: invalid " ++ S_1 ++ " type specifier"));
                                                                false ->
                                                                    xae_validate_type_list(al_car(Args), Smap, Tpset, true),
                                                                    xae_validate_type_expr(al_car(al_cdr(Args)), Smap, Tpset, true)
                                                            end;
                                                            false -> Ar_1 = xae_lookup_tdecl_arity(S_1, Smap),
                                                            case (not (Ar_1 =:= nil orelse Ar_1 =:= [])) of
                                                                true -> case (not (N =:= Ar_1)) of
                                                                    true ->
                                                                        xae_raise(("Type error: type " ++ S_1 ++ " expects " ++ al_str(Ar_1) ++ case (Ar_1 =:= 1) of
    true -> " type argument, got ";
    false -> " type arguments, got "
end ++ al_str(N)));
                                                                    false -> xae_validate_type_list(Args, Smap, Tpset, true)
                                                                end;
                                                                false -> case al_truthy(xae_known_type_sym_p(Hd)) of
                                                                    true -> xae_raise(("Type error: type " ++ S_1 ++ " expects 0 type arguments, got " ++ al_str(N)));
                                                                    false -> xae_raise(("Type error: unknown parameterized type " ++ S_1))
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
                end;
                false -> xae_raise(("Type error: invalid type expression " ++ xae_format_sexp(Texpr)))
            end
        end
    end.

%% Builds a simultaneous type-parameter substitution map pairing each formal tparam string with (expanded-type . node-size).
xae_bind_tparam_sub(Tps, Args, Szs, Acc) ->
    case ((Tps =:= nil orelse Tps =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false -> xae_bind_tparam_sub(al_cdr(Tps), al_cdr(Args), al_cdr(Szs), al_put(Acc, al_car(Tps), [al_car(Args) | al_car(Szs)]))
    end.

%% Expands all type aliases across a list of type expressions while threading expanded node sizes and the shared budget.
xae_expand_type_list_in(Xs, Smap, Tpset, Submap, Visiting, Budget, Eacc, Szacc, TotSz) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Eacc), lists:reverse(Szacc), TotSz, Budget};
        false ->
            {values, Et, Sz, B1} = xae_expand_type_in(al_car(Xs), Smap, Tpset, Submap, Visiting, Budget),
            xae_expand_type_list_in(al_cdr(Xs), Smap, Tpset, Submap, Visiting, B1, [Et | Eacc], [Sz | Szacc], al_wrap((TotSz + Sz)))
    end.

%% Hygienically expands type aliases with simultaneous substitution, cycle detection, and a shared 4096-node budget.
xae_expand_type_in(Texpr, Smap, Tpset, Submap, Visiting, Budget) ->
    case (Budget =< 0) of
        true -> xae_raise("Type error: type alias expansion limit exceeded");
        false ->
            B0 = al_wrap((Budget - 1)),
            case (Texpr =:= nil orelse Texpr =:= []) of
                true -> {values, nil, 1, B0};
                false -> case is_atom(Texpr) of
                    true -> case al_truthy(xae_sym_bang_p(Texpr)) of
                        true -> {values, Texpr, 1, B0};
                        false ->
                            S = string:lowercase(al_str(Texpr)),
                            case maps:is_key(S, Submap) of
                                true -> Ent = maps:get(S, Submap, nil),
                                Sz = al_cdr(Ent),
                                case (Budget < Sz) of
                                    true -> xae_raise("Type error: type alias expansion limit exceeded");
                                    false -> {values, al_car(Ent), Sz, al_wrap((Budget - Sz))}
                                end;
                                false -> case maps:is_key(S, Tpset) of
                                    true -> {values, Texpr, 1, B0};
                                    false -> Arec = xae_lookup_alias(S, Smap),
                                    case (Arec =:= nil orelse Arec =:= []) of
                                        true -> {values, Texpr, 1, B0};
                                        false ->
                                            Tps = al_at(Arec, 0),
                                            Rhs = al_at(Arec, 1),
                                            case (not (Tps =:= nil orelse Tps =:= [])) of
                                                true -> Want = xae_proper_list_len_loop(Tps, 0),
                                                xae_raise(("Type error: type " ++ S ++ " expects " ++ al_str(Want) ++ case (Want =:= 1) of
    true -> " type argument, got 0";
    false -> " type arguments, got 0"
end));
                                                false -> case maps:is_key(S, Visiting) of
                                                    true -> xae_raise(("Type error: cyclic type alias " ++ S));
                                                    false -> xae_expand_type_in(Rhs, Smap, #{}, #{}, al_put(Visiting, S, true), B0)
                                                end
                                            end
                                    end
                                end
                            end
                    end;
                    false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso is_atom(al_car(Texpr)) andalso (not al_null(al_car(Texpr)))) of
                        true -> Hd = al_car(Texpr),
                        Args = al_cdr(Texpr),
                        Hs = string:lowercase(al_str(Hd)),
                        case ((Hs =:= "fn") orelse (Hs =:= "function")) of
                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args)))) of
                                true ->
                                    {values, Eparams, _Pszs, Psz, B1} = xae_expand_type_list_in(al_car(Args), Smap, Tpset, Submap, Visiting, B0, nil, nil, 0),
                                    {values, Eret, Rsz, B2} = xae_expand_type_in(al_car(al_cdr(Args)), Smap, Tpset, Submap, Visiting, B1),
                                    {values, [Hd, Eparams, Eret], al_wrap((1 + al_wrap((Psz + Rsz)))), B2};
                                false -> {values, Texpr, 1, B0}
                            end;
                            false -> case (Hs =:= "struct") of
                                true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso is_atom(al_car(Args))) of
                                    true ->
                                        {values, Et, Esz, B1_1} = xae_expand_type_in(al_car(Args), Smap, Tpset, Submap, Visiting, B0),
                                        {values, case is_atom(Et) of
    true -> [Hd, Et];
    false -> Et
end, al_wrap((1 + Esz)), B1_1};
                                    false -> {values, Texpr, 1, B0}
                                end;
                                false -> Arec_1 = case al_truthy(xae_sym_bang_p(Hd)) of
                                    true -> nil;
                                    false -> xae_lookup_alias(Hs, Smap)
                                end,
                                case (Arec_1 =:= nil orelse Arec_1 =:= []) of
                                    true ->
                                        {values, Eargs, _Szs, Asz, B1_2} = xae_expand_type_list_in(Args, Smap, Tpset, Submap, Visiting, B0, nil, nil, 0),
                                        {values, [Hd | Eargs], al_wrap((1 + Asz)), B1_2};
                                    false ->
                                        Tps_1 = al_at(Arec_1, 0),
                                        Rhs_1 = al_at(Arec_1, 1),
                                        Want_1 = xae_proper_list_len_loop(Tps_1, 0),
                                        Got = xae_proper_list_len_loop(Args, 0),
                                        case (not (Want_1 =:= Got)) of
                                            true ->
                                                xae_raise(("Type error: type " ++ Hs ++ " expects " ++ al_str(Want_1) ++ case (Want_1 =:= 1) of
    true -> " type argument, got ";
    false -> " type arguments, got "
end ++ al_str(Got)));
                                            false ->
                                                {values, Eargs_1, Eszs, _Asz, B1_3} = xae_expand_type_list_in(Args, Smap, Tpset, Submap, Visiting, B0, nil, nil, 0),
                                                case maps:is_key(Hs, Visiting) of
                                                    true -> xae_raise(("Type error: cyclic type alias " ++ Hs));
                                                    false -> xae_expand_type_in(Rhs_1, Smap, #{}, xae_bind_tparam_sub(Tps_1, Eargs_1, Eszs, #{}), al_put(Visiting, Hs, true), B1_3)
                                                end
                                        end
                                end
                            end
                        end;
                        false -> {values, Texpr, 1, B0}
                    end
                end
            end
    end.

%% Entry point expanding all type aliases in a type expression under a bounded 4096-node expansion budget.
xae_expand_type(Texpr, Smap, Tpset, Submap, Visiting) ->
    {values, Et, _Sz, _Rem} = xae_expand_type_in(Texpr, Smap, Tpset, Submap, Visiting, 4096),
    Et.

%% Validates a surface type expression, expands all type aliases, and re-validates the expanded target type.
xae_validate_and_expand_type(Texpr, Smap, Tpset) ->
    xae_validate_type_expr(Texpr, Smap, Tpset, nil),
    Et = xae_expand_type(Texpr, Smap, Tpset, #{}, #{}),
    xae_validate_type_expr(Et, Smap, Tpset, nil),
    Et.

%% Walks elements of a quasiquoted vector literal to validate typed let annotations inside depth-0 unquote holes.
xae_validate_qq_vec_types(V, I, N, Depth, Smap, Tpset) ->
    case (I >= N) of
        true -> true;
        false ->
            xae_validate_qq_types(al_at(V, I), Depth, Smap, Tpset),
            xae_validate_qq_vec_types(V, al_wrap((I + 1)), N, Depth, Smap, Tpset)
    end.

%% Walks quasiquote templates (lists and vectors) to validate typed let annotations inside depth-0 unquote holes.
xae_validate_qq_types(Form, Depth, Smap, Tpset) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xae_validate_qq_vec_types(Form, 0, al_len(Form), Depth, Smap, Tpset);
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> true;
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso al_truthy(begin
    Hn = string:lowercase(al_str(Hd)),
    ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"))
end) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true -> xae_validate_expr_types(al_car(Tl), Smap, Tpset);
                    false -> xae_validate_qq_types(al_car(Tl), al_wrap((Depth - 1)), Smap, Tpset)
                end;
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                    true -> xae_validate_qq_types(al_car(Tl), al_wrap((Depth + 1)), Smap, Tpset);
                    false -> xae_validate_qq_types(Hd, Depth, Smap, Tpset),
                    xae_validate_qq_types(Tl, Depth, Smap, Tpset)
                end
            end
        end
    end.

%% Validates typed let annotations across both test and body expressions of every cond clause.
xae_validate_cond_types(Cls, Smap, Tpset) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xae_validate_exprs_types(Cl, Smap, Tpset);
                false -> xae_validate_expr_types(Cl, Smap, Tpset)
            end,
            xae_validate_cond_types(al_cdr(Cls), Smap, Tpset)
    end.

%% Validates type annotations and initializer expressions across a let/let*/par-let binding list.
xae_validate_let_bnds_types(Bnds, Smap, Tpset) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true ->
                    Lhs = al_car(B),
                    case ((is_list(Lhs) andalso Lhs =/= []) andalso is_atom(al_car(Lhs)) andalso al_pairp(al_cdr(Lhs)) andalso al_null(al_cdr(al_cdr(Lhs)))) of
                        true -> xae_validate_and_expand_type(al_car(al_cdr(Lhs)), Smap, Tpset);
                        false -> true
                    end,
                    xae_validate_expr_types(al_car(al_cdr(B)), Smap, Tpset);
                false -> true
            end,
            xae_validate_let_bnds_types(al_cdr(Bnds), Smap, Tpset)
    end.

%% Validates typed let annotations inside case clause bodies while skipping literal datum keys.
xae_validate_case_types(Cls, Smap, Tpset) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xae_validate_exprs_types(al_cdr(Cl), Smap, Tpset);
                false -> true
            end,
            xae_validate_case_types(al_cdr(Cls), Smap, Tpset)
    end.

%% Validates typed let annotations inside match/recv-match guards, bodies, and :after timeouts while skipping patterns.
xae_validate_match_types(Cls, Isrecv, Smap, Tpset) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    Pat = al_car(Cl),
                    Rem = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso (is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso al_pairp(al_cdr(Pat))) of
                        true -> xae_validate_expr_types(al_car(al_cdr(Pat)), Smap, Tpset),
                        xae_validate_exprs_types(Rem, Smap, Tpset);
                        false -> case ((is_list(Rem) andalso Rem =/= []) andalso is_atom(al_car(Rem)) andalso (string:lowercase(al_str(al_car(Rem))) =:= ":when") andalso al_pairp(al_cdr(Rem))) of
                            true -> xae_validate_exprs_types(al_cdr(Rem), Smap, Tpset);
                            false -> xae_validate_exprs_types(Rem, Smap, Tpset)
                        end
                    end;
                false -> true
            end,
            xae_validate_match_types(al_cdr(Cls), Isrecv, Smap, Tpset)
    end.

%% Recursively validates typed let annotations across a list of expressions under the active function tpset.
xae_validate_exprs_types(Exprs, Smap, Tpset) ->
    case (not (is_list(Exprs) andalso Exprs =/= [])) of
        true -> true;
        false ->
            xae_validate_expr_types(al_car(Exprs), Smap, Tpset),
            xae_validate_exprs_types(al_cdr(Exprs), Smap, Tpset)
    end.

%% Walks an expression tree to enforce scoped type-parameter and alias validation on all nested typed let forms.
xae_validate_expr_types(Expr, Smap, Tpset) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> true;
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case (not is_atom(Hd)) of
                true -> xae_validate_exprs_types(Expr, Smap, Tpset);
                false ->
                    Hn = string:lowercase(al_str(Hd)),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> true;
                        false -> case (Hn =:= "quasiquote") of
                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                true -> xae_validate_qq_types(al_car(Args), 0, Smap, Tpset);
                                false -> true
                            end;
                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        xae_validate_let_bnds_types(al_car(Args), Smap, Tpset),
                                        xae_validate_exprs_types(al_cdr(Args), Smap, Tpset);
                                    false -> true
                                end;
                                false -> case ((Hn =:= "lambda") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                    true -> case (is_list(Args) andalso Args =/= []) of
                                        true -> xae_validate_exprs_types(al_cdr(Args), Smap, Tpset);
                                        false -> true
                                    end;
                                    false -> case (Hn =:= "case") of
                                        true -> case (is_list(Args) andalso Args =/= []) of
                                            true ->
                                                xae_validate_expr_types(al_car(Args), Smap, Tpset),
                                                xae_validate_case_types(al_cdr(Args), Smap, Tpset);
                                            false -> true
                                        end;
                                        false -> case (Hn =:= "cond") of
                                            true -> xae_validate_cond_types(Args, Smap, Tpset);
                                            false -> case (Hn =:= "match") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true ->
                                                        xae_validate_expr_types(al_car(Args), Smap, Tpset),
                                                        xae_validate_match_types(al_cdr(Args), nil, Smap, Tpset);
                                                    false -> true
                                                end;
                                                false -> case (Hn =:= "recv-match") of
                                                    true -> xae_validate_match_types(Args, true, Smap, Tpset);
                                                    false -> case (Hn =:= "type") of
                                                        true -> xae_raise("Type error: type alias declaration must be at top level or inside a module");
                                                        false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "export")) of
                                                            true -> true;
                                                            false -> xae_validate_exprs_types(Args, Smap, Tpset)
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

%% Validates typed let annotations in top-level expressions (descending into top-level progn) using an empty tpset.
xae_validate_top_types(Forms, Smap) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> true;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))) andalso (string:lowercase(al_str(al_car(F))) =:= "progn") andalso al_truthy(xae_proper_list_p(F))) of
                true -> xae_validate_top_types(al_cdr(F), Smap);
                false -> case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))) andalso (string:lowercase(al_str(al_car(F))) =:= "type")) of
                    true -> true;
                    false -> xae_validate_expr_types(F, Smap, #{})
                end
            end,
            xae_validate_top_types(al_cdr(Forms), Smap)
    end.

%% Lowercases a type symbol and strips any leading '!' uniqueness sigil.
xae_unbang_type_str(Sym) ->
    S = string:lowercase(al_str(Sym)),
    case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
        true -> al_sub(S, 1, al_len(S));
        false -> S
    end.

%% Checks that every element of a list is a well-formed type expression.
xae_type_expr_list_p(Xs, Smap, Tpset) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xae_type_expr_p(al_car(Xs), Smap, Tpset))) of
            true -> xae_type_expr_list_p(al_cdr(Xs), Smap, Tpset);
            false -> nil
        end
    end.

%% Recognizes valid type expressions so return-type refinements (T pred) are not confused with parameterized types.
xae_type_expr_p(Expr, Smap, Tpset) ->
    case is_atom(Expr) of
        true -> S = xae_unbang_type_str(Expr),
        case xae_known_type_sym_p(Expr) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case case al_truthy(xae_sym_bang_p(Expr)) of true -> xae_type_fbip_base_p(S); false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case maps:is_key(string:lowercase(al_str(Expr)), Tpset) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> begin
            Ar = xae_lookup_tdecl_arity(S, Smap),
            ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar =:= 0))
        end end end end;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso (xae_proper_list_len_loop(Expr, 0) >= 0) andalso is_atom(al_car(Expr)) andalso (not al_null(al_car(Expr))) andalso (not (al_car(Expr) =:= true))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            RawS = string:lowercase(al_str(Hd)),
            IsBang = xae_sym_bang_p(Hd),
            S_1 = xae_unbang_type_str(Hd),
            N = xae_proper_list_len_loop(Args, 0),
            case (al_truthy(IsBang) andalso (S_1 =:= "vec")) of
                true -> case (N =:= 1) of true -> xae_type_expr_p(al_car(Args), Smap, Tpset); false -> nil end;
                false -> case (al_truthy(IsBang) andalso (S_1 =:= "map")) of
                    true -> case (N =:= 2) of true -> xae_type_expr_list_p(Args, Smap, Tpset); false -> nil end;
                    false -> case al_truthy(IsBang) of
                        true -> nil;
                        false -> case ((S_1 =:= "list") orelse (S_1 =:= "vec") orelse (S_1 =:= "pvec")) of
                            true -> case (N =:= 1) of true -> xae_type_expr_p(al_car(Args), Smap, Tpset); false -> nil end;
                            false -> case ((S_1 =:= "map") orelse (S_1 =:= "pair")) of
                                true -> case (N =:= 2) of true -> xae_type_expr_list_p(Args, Smap, Tpset); false -> nil end;
                                false -> case (S_1 =:= "values") of
                                    true -> xae_type_expr_list_p(Args, Smap, Tpset);
                                    false -> case (S_1 =:= "struct") of
                                        true -> case (N =:= 1) of true -> xae_type_expr_p(al_car(Args), Smap, Tpset); false -> nil end;
                                        false -> case ((S_1 =:= "fn") orelse (S_1 =:= "function")) of
                                            true -> case (N =:= 2) of true -> case (xae_proper_list_len_loop(al_car(Args), 0) >= 0) of true -> case al_truthy(xae_type_expr_list_p(al_car(Args), Smap, Tpset)) of true -> xae_type_expr_p(al_car(al_cdr(Args)), Smap, Tpset); false -> nil end; false -> nil end; false -> nil end;
                                            false -> Ar_1 = xae_lookup_tdecl_arity(RawS, Smap),
                                            case (not (Ar_1 =:= nil orelse Ar_1 =:= [])) of true -> case (Ar_1 > 0) of true -> case (N =:= Ar_1) of true -> xae_type_expr_list_p(Args, Smap, Tpset); false -> nil end; false -> nil end; false -> nil end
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
    end.

%% Explicit-stack walk checking whether a return-annotation subform contains an unquoted reference to result.
xae_ret_mentions_result_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_atom(Expr) andalso (not (Expr =:= nil orelse Expr =:= []))) of
                true -> case (string:lowercase(al_str(Expr)) =:= "result") of
                    true -> true;
                    false -> xae_ret_mentions_result_loop(Rem)
                end;
                false -> case (is_list(Expr) andalso Expr =/= []) of
                    true -> Hd = al_car(Expr),
                    case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= [])) andalso al_truthy(begin
    Hn = string:lowercase(al_str(Hd)),
    ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit"))
end)) of
                        true -> xae_ret_mentions_result_loop(Rem);
                        false -> xae_ret_mentions_result_loop([Hd | [al_cdr(Expr) | Rem]])
                    end;
                    false -> xae_ret_mentions_result_loop(Rem)
                end
            end
    end.

%% Detects whether a return-annotation subform mentions result, distinguishing refinement predicates from type args.
xae_ret_mentions_result_p(Expr) ->
    xae_ret_mentions_result_loop([Expr]).

%% Recognizes known refinement predicate head operators to distinguish (list (= x 999)) from invalid (vec (Bogus)).
xae_ret_pred_head_p(P0) ->
    case (is_list(P0) andalso P0 =/= []) of true -> case is_atom(al_car(P0)) of true -> case (not al_null(al_car(P0))) of true -> begin
        S = string:lowercase(al_str(al_car(P0))),
        ((S =:= "=") orelse (S =:= "<") orelse (S =:= ">") orelse (S =:= "<=") orelse (S =:= ">=") orelse (S =:= "fx=") orelse (S =:= "fx<") orelse (S =:= "fx>") orelse (S =:= "fx<=") orelse (S =:= "fx>=") orelse (S =:= "f64=") orelse (S =:= "f64<") orelse (S =:= "f64>") orelse (S =:= "f64<=") orelse (S =:= "f64>=") orelse (S =:= "and") orelse (S =:= "or") orelse (S =:= "not") orelse (S =:= "eq") orelse (S =:= "equal") orelse (S =:= "null") orelse (S =:= "pairp") orelse (S =:= "vecp") orelse (S =:= "pvecp") orelse (S =:= "mapp") orelse (S =:= "numberp") orelse (S =:= "stringp") orelse (S =:= "symbolp"))
    end; false -> nil end; false -> nil end; false -> nil end.

%% Separates a declared return type from an optional refinement predicate (T pred) attached to -> annotations.
xae_split_ret_refinement(Rawret, Smap, Tpset) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso (xae_proper_list_len_loop(Rawret, 0) =:= 2)) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            ResTp = maps:is_key("result", Tpset),
            HasRes = case (not al_truthy(ResTp)) of true -> xae_ret_mentions_result_p(P0); false -> nil end,
            case ((not al_truthy(ResTp)) andalso (P0 =:= result)) of
                true -> [T0 | P0];
                false -> case (not (is_list(P0) andalso P0 =/= [])) of
                    true -> [Rawret];
                    false -> case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                        true -> Ts = string:lowercase(al_str(T0)),
                        case ((Ts =:= "values") orelse (Ts =:= "fn") orelse (Ts =:= "function") orelse (Ts =:= "struct")) of
                            true -> [Rawret];
                            false -> case ((Ts =:= "list") orelse (Ts =:= "vec") orelse (Ts =:= "pvec") orelse (Ts =:= "!vec") orelse (Ts =:= "map") orelse (Ts =:= "!map") orelse (Ts =:= "pair")) of
                                true -> case (al_truthy(HasRes) orelse al_truthy(xae_ret_pred_head_p(P0))) of
                                    true -> [T0 | P0];
                                    false -> [Rawret]
                                end;
                                false -> Ar = xae_lookup_tdecl_arity(Ts, Smap),
                                case ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar > 0)) of
                                    true -> case ((Ar =:= 1) andalso (not al_truthy(HasRes)) andalso al_truthy(xae_type_expr_p(P0, Smap, Tpset))) of
                                        true -> [Rawret];
                                        false -> case al_truthy(HasRes) of
                                            true -> [T0 | P0];
                                            false -> [Rawret]
                                        end
                                    end;
                                    false -> case al_truthy(xae_type_expr_p(Rawret, Smap, Tpset)) of
                                        true -> [Rawret];
                                        false -> [T0 | P0]
                                    end
                                end
                            end
                        end;
                        false -> [T0 | P0]
                    end
                end
            end;
        false -> [Rawret]
    end.

%% Validates lowercase capability names against Alien's supported capability set.
xae_cap_name_valid_p(Low) ->
    ((Low =:= "io") orelse (Low =:= "fs-ro") orelse (Low =:= "fs-rw") orelse (Low =:= "fs") orelse (Low =:= "net") orelse (Low =:= "exec") orelse (Low =:= "actors") orelse (Low =:= "jit") orelse (Low =:= "try") orelse (Low =:= "dyn")).

%% Validates a single !cap annotation, explicitly rejecting the removed !pure annotation.
xae_check_one_cap(Sym) ->
    case (not is_atom(Sym)) of
        true -> xae_raise(("Unknown capability annotation: " ++ xae_format_sexp(Sym)));
        false ->
            Raw = al_str(Sym),
            case ((al_len(Raw) < 2) orelse (not (al_at(Raw, 0) =:= 33))) of
                true -> xae_raise(("Unknown capability annotation: " ++ Raw));
                false ->
                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                    case (Low =:= "pure") of
                        true -> xae_raise("Capability error: functions are pure by default; !pure is removed");
                        false -> case al_truthy(xae_cap_name_valid_p(Low)) of
                            true -> Low;
                            false -> xae_raise(("Unknown capability annotation: " ++ Raw))
                        end
                    end
            end
    end.

%% Validates every capability symbol inside a parenthesized (!cap1 !cap2 ...) capability list.
xae_check_cap_list_loop(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> xae_raise("Unknown capability annotation: invalid capability list");
            false -> xae_check_one_cap(al_car(Xs)),
            xae_check_cap_list_loop(al_cdr(Xs))
        end
    end.

%% Validates either a single capability symbol or a list of capability symbols on a function definition.
xae_check_cap_spec(C0) ->
    case is_atom(C0) of
        true -> xae_check_one_cap(C0),
        true;
        false -> case (is_list(C0) andalso C0 =/= []) of
            true -> xae_check_cap_list_loop(C0);
            false -> xae_raise("Unknown capability annotation: invalid capability spec")
        end
    end.

%% Consumes and validates an optional capability specification immediately before a function's contracts/body.
xae_split_defun_cap(Rest) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true ->
            C0 = al_car(Rest),
            case (al_truthy(xae_sym_bang_p(C0)) orelse ((is_list(C0) andalso C0 =/= []) andalso al_truthy(xae_sym_bang_p(al_car(C0))))) of
                true ->
                    xae_check_cap_spec(C0),
                    al_cdr(Rest);
                false -> Rest
            end;
        false -> Rest
    end.

%% Tail-recursively prepends reversed list elements onto a target list.
% -spec xae_rev_append(list(A), list(A)) -> list(A).
xae_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xae_rev_append(al_cdr(Rxs), [al_car(Rxs) | Tail])
    end.

%% Peels leading (requires ...), (ensures ...), and (decreases ...) clauses off a function body.
xae_split_contracts_loop(Forms, ReqsRev, EnsRev, DecsRev) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso al_pairp(al_cdr(Forms)) andalso al_pairp(al_car(Forms)) andalso is_atom(al_car(al_car(Forms)))) of
        true ->
            Hd = string:lowercase(al_str(al_car(al_car(Forms)))),
            case (Hd =:= "requires") of
                true -> xae_split_contracts_loop(al_cdr(Forms), xae_rev_append(al_cdr(al_car(Forms)), ReqsRev), EnsRev, DecsRev);
                false -> case (Hd =:= "ensures") of
                    true -> xae_split_contracts_loop(al_cdr(Forms), ReqsRev, xae_rev_append(al_cdr(al_car(Forms)), EnsRev), DecsRev);
                    false -> case (Hd =:= "decreases") of
                        true -> xae_split_contracts_loop(al_cdr(Forms), ReqsRev, EnsRev, xae_rev_append(al_cdr(al_car(Forms)), DecsRev));
                        false -> al_vec([lists:reverse(ReqsRev), lists:reverse(EnsRev), lists:reverse(DecsRev), Forms])
                    end
                end
            end;
        false -> al_vec([lists:reverse(ReqsRev), lists:reverse(EnsRev), lists:reverse(DecsRev), Forms])
    end.

%% Strips type annotations from parameter or field declarations while validating and expanding types in scope.
% -spec xae_strip_param_types_loop(any(), string(), xae_sym_map(), xae_str_set(), xae_sym_list()) -> xae_sym_list().
xae_strip_param_types_loop(Xs, Who, Smap, Tpset, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> P = al_car(Xs),
            case is_atom(P) of
                true -> xae_strip_param_types_loop(al_cdr(Xs), Who, Smap, Tpset, [P | Acc]);
                false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_null(al_cdr(al_cdr(P)))) of
                    true -> xae_validate_and_expand_type(al_car(al_cdr(P)), Smap, Tpset),
                    xae_strip_param_types_loop(al_cdr(Xs), Who, Smap, Tpset, [al_car(P) | Acc]);
                    false -> xae_raise((Who ++ " expects symbol or (name type), got " ++ xae_format_sexp(P)))
                end
            end;
            false -> xae_raise((Who ++ " expects proper list"))
        end
    end.

%% Extracts bare parameter/field symbol names from an optionally typed declaration list.
% -spec xae_strip_param_types(any(), string(), xae_sym_map(), xae_str_set()) -> xae_sym_list().
xae_strip_param_types(Xs, Who, Smap, Tpset) ->
    xae_strip_param_types_loop(Xs, Who, Smap, Tpset, nil).

%% Parses def/lambda parameters of shape x, (x T), or refined (x T pred), validating types and collecting inline requires.
xae_parse_params_with_reqs_loop(Xs, Who, Smap, Tpset, Pacc, Racc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(Pacc) | lists:reverse(Racc)];
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> P = al_car(Xs),
            case is_atom(P) of
                true -> xae_parse_params_with_reqs_loop(al_cdr(Xs), Who, Smap, Tpset, [P | Pacc], Racc);
                false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_null(al_cdr(al_cdr(P)))) of
                    true -> xae_validate_and_expand_type(al_car(al_cdr(P)), Smap, Tpset),
                    xae_parse_params_with_reqs_loop(al_cdr(Xs), Who, Smap, Tpset, [al_car(P) | Pacc], Racc);
                    false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P))))) of
                        true -> xae_validate_and_expand_type(al_car(al_cdr(P)), Smap, Tpset),
                        xae_parse_params_with_reqs_loop(al_cdr(Xs), Who, Smap, Tpset, [al_car(P) | Pacc], [al_nth(2, P) | Racc]);
                        false -> xae_raise((Who ++ " expects symbol, (name type), or (name type pred), got " ++ xae_format_sexp(P)))
                    end
                end
            end;
            false -> xae_raise((Who ++ " expects proper list"))
        end
    end.

%% Rejects typed parameter forms in lambda/mv-let/bind for parity with the AOT compiler.
xae_reject_typed_binders(Ps) ->
    case (is_list(Ps) andalso Ps =/= []) of
        true ->
            case al_pairp(al_car(Ps)) of
                true -> xae_raise("Malformed lambda form: typed parameters are not supported in lambda/bind");
                false -> xae_reject_typed_binders(al_cdr(Ps))
            end;
        false -> true
    end.

%% Extracts parameter names and any inline refinement predicates from a function parameter list.
xae_parse_params_with_reqs(Xs, Who, Smap, Tpset) ->
    xae_parse_params_with_reqs_loop(Xs, Who, Smap, Tpset, nil, nil).

%% Runtime type descriptors (mirror of the compiler's normalised types):
%%   0 any / 1 i64 (fixnum) / "i64raw" (raw all-i64 struct field: any int64)
%%   "f64" "bool" "str" "sym" "slice" "f64-vec" "i64-vec" "f32-vec" "i32-vec"
%%   "u8-vec" "vec" "map" "pid" "pair" "list" "fn"
%%   (name-sym . dtype-key-sym)  struct / data type reference
%% Constructs the (name-sym . __dtype:name) runtime type descriptor pair for struct/ADT checks.
% -spec xae_struct_pt(string()) -> {atom(), atom()}.
xae_struct_pt(S) ->
    [al_sym(S) | al_sym(("__dtype:" ++ S))].

%% Normalizes a lowercase atomic type name into the evaluator's compact runtime type descriptor.
xae_norm_sym_type(S) ->
    case ((S =:= "any") orelse (S =:= "t") orelse (S =:= "nil") orelse (S =:= "_")) of
        true -> 0;
        false -> case ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum")) of
            true -> 1;
            false -> case ((S =:= "f64") orelse (S =:= "float")) of
                true -> "f64";
                false -> case ((S =:= "bool") orelse (S =:= "boolean")) of
                    true -> "bool";
                    false -> case ((S =:= "str") orelse (S =:= "string")) of
                        true -> "str";
                        false -> case ((S =:= "sym") orelse (S =:= "symbol")) of
                            true -> "sym";
                            false -> case ((S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec")) of
                                true -> S;
                                false -> case ((S =:= "vec") orelse (S =:= "vector")) of
                                    true -> "vec";
                                    false -> case ((S =:= "pvec") orelse (S =:= "map") orelse (S =:= "pid") orelse (S =:= "pair") orelse (S =:= "list")) of
                                        true -> S;
                                        false -> case ((S =:= "fn") orelse (S =:= "function")) of
                                            true -> "fn";
                                            false -> xae_struct_pt(S)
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

%% Normalizes a surface type expression (expanding aliases, stripping !, and erasing generic type params) into a runtime descriptor.
xae_norm_type(Typ0, Tpset, Smap) ->
    Typ = xae_expand_type(Typ0, Smap, Tpset, #{}, #{}),
    case (Typ =:= nil orelse Typ =:= []) of
        true -> 0;
        false -> case is_atom(Typ) of
            true -> S = string:lowercase(al_str(Typ)),
            case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
                true -> xae_norm_sym_type(al_sub(S, 1, al_len(S)));
                false -> case maps:is_key(S, Tpset) of
                    true -> 0;
                    false -> xae_norm_sym_type(S)
                end
            end;
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso is_atom(al_car(Typ))) of
                true -> Hs = xae_unbang_type_str(al_car(Typ)),
                case ((Hs =:= "vec") orelse (Hs =:= "pvec") orelse (Hs =:= "list") orelse (Hs =:= "map") orelse (Hs =:= "pair")) of
                    true -> Hs;
                    false -> case ((Hs =:= "fn") orelse (Hs =:= "function")) of
                        true -> "fn";
                        false -> case (Hs =:= "values") of
                            true -> 0;
                            false -> case ((Hs =:= "struct") andalso al_pairp(al_cdr(Typ)) andalso is_atom(al_car(al_cdr(Typ)))) of
                                true -> xae_struct_pt(string:lowercase(al_str(al_car(al_cdr(Typ)))));
                                false -> xae_struct_pt(Hs)
                            end
                        end
                    end
                end;
                false -> 0
            end
        end
    end.

%% Return-type marker of a declared `-> T`: the normalised type, or "any" for a declared type that needs no check
%% (any/t/nil/bool-like) so the function still truncates its result to ONE value like the compiled modes do;
%% `-> (values ...)` declares multiple results and keeps them (marker nil).
%% Recognizes a (values ...) return-type annotation so multiple return values are not truncated.
xae_values_type_p(Typ) ->
    ((is_list(Typ) andalso Typ =/= []) andalso is_atom(al_car(Typ)) andalso (string:lowercase(al_str(al_car(Typ))) =:= "values")).

%% Produces the return-type check marker for a -> annotation, expanding aliases and preserving multi-values for -> (values ...).
xae_ret_marker(Typ0, Tpset, Smap) ->
    Typ = xae_expand_type(Typ0, Smap, Tpset, #{}, #{}),
    case al_truthy(xae_values_type_p(Typ)) of
        true -> nil;
        false ->
            Nt = xae_norm_type(Typ, Tpset, Smap),
            case (Nt =:= 0) of
                true -> "any";
                false -> Nt
            end
    end.

%% Checks whether an integer fits in signed 64-bit two's-complement raw i64 range.
xae_fix64p(V) ->
    (is_number(V) andalso (V >= -9223372036854775808) andalso (V =< 9223372036854775807)).

%% Evaluates a normalized runtime type guard against a value, matching AOT struct, ADT, and fixnum/raw-i64 checks.
xae_type_ok_p(Pt, V, Smap) ->
    case (Pt =:= 0) of
        true -> true;
        false -> case (Pt =:= "any") of
            true -> true;
            false -> case (Pt =:= 1) of
                true -> case is_number(V) of true -> xae_fix61p(V); false -> nil end;
                false -> case (is_list(Pt) andalso Pt =/= []) of
                    true -> St = maps:get(al_car(Pt), Smap, nil),
                    case ((not (St =:= nil orelse St =:= [])) andalso is_atom(al_car(St))) of
                        true -> ((is_tuple(V) andalso element(1, V) =:= al_vec) andalso (al_len(V) =:= al_wrap((al_cdr(St) + 1))) andalso (al_at(V, 0) =:= al_car(St)));
                        false ->
                            Dt = maps:get(al_cdr(Pt), Smap, nil),
                            case (Dt =:= nil orelse Dt =:= []) of
                                true -> true;
                                false ->
                                    case (is_tuple(V) andalso element(1, V) =:= al_vec) of true -> case (al_len(V) >= 1) of true -> begin
                                        Tg = al_at(V, 0),
                                        case is_number(Tg) of true -> case al_truthy(xae_fix61p(Tg)) of true -> ((Tg >= al_car(Dt)) andalso (Tg < al_wrap((al_car(Dt) + al_cdr(Dt))))); false -> nil end; false -> nil end
                                    end; false -> nil end; false -> nil end
                            end
                    end;
                    false -> case (Pt =:= "f64") of
                        true -> is_float(V);
                        false -> case (Pt =:= "str") of
                            true -> is_list(V);
                            false -> case (Pt =:= "sym") of
                                true -> is_atom(V);
                                false -> case (Pt =:= "bool") of
                                    true -> true;
                                    false -> case (Pt =:= "list") of
                                        true -> ((V =:= nil orelse V =:= []) orelse (is_list(V) andalso V =/= []));
                                        false -> case (Pt =:= "pair") of
                                            true -> (is_list(V) andalso V =/= []);
                                            false -> case (Pt =:= "fn") of
                                                true -> case al_truthy(functionp(V)) of true -> (not al_truthy(xae_futurep(V))); false -> nil end;
                                                false -> case (Pt =:= "vec") of
                                                    true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                    false -> case (Pt =:= "pvec") of
                                                        true -> al_vecp(V);
                                                        false -> case (Pt =:= "map") of
                                                            true -> is_map(V);
                                                            false -> case (Pt =:= "slice") of
                                                                true -> slicep(V);
                                                                false -> case (Pt =:= "pid") of
                                                                    true -> is_pid(V);
                                                                    false -> case (Pt =:= "i64-vec") of
                                                                        true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                                        false -> case (Pt =:= "f32-vec") of
                                                                            true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                                            false -> case (Pt =:= "i32-vec") of
                                                                                true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                                                false -> case (Pt =:= "u8-vec") of
                                                                                    true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                                                    false -> case (Pt =:= "f64-vec") of
                                                                                        true -> (is_tuple(V) andalso element(1, V) =:= al_vec);
                                                                                        false -> case (Pt =:= "i64raw") of
                                                                                            true -> xae_fix64p(V);
                                                                                            false -> true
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

%% Checks all typed call arguments against parameter descriptors, raising compiler-parity overflow or type errors.
xae_check_ptypes(Pts, Vals, Smap, Cname) ->
    case ((Pts =:= nil orelse Pts =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> true;
        false -> case al_truthy(xae_type_ok_p(al_car(Pts), al_car(Vals), Smap)) of
            true -> xae_check_ptypes(al_cdr(Pts), al_cdr(Vals), Smap, Cname);
            false -> case (al_car(Pts) =:= 1) of
                true -> case is_number(al_car(Vals)) of
                    true -> xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)");
                    false -> xae_raise(("Type error: expected i64, got " ++ xae_type_name(al_car(Vals))))
                end;
                false -> case (al_car(Pts) =:= "i64raw") of
                    true -> case is_number(al_car(Vals)) of
                        true -> xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
                        false -> xae_raise(("Type error: expected i64, got " ++ xae_type_name(al_car(Vals))))
                    end;
                    false -> xae_raise("Runtime type error")
                end
            end
        end
    end.

%% Checks a function's return value against all accumulated tail-chain return-type descriptors.
xae_check_rets(Pend, V, Smap, Cname) ->
    case (Pend =:= nil orelse Pend =:= []) of
        true -> true;
        false -> case al_truthy(xae_type_ok_p(al_car(Pend), V, Smap)) of
            true -> xae_check_rets(al_cdr(Pend), V, Smap, Cname);
            false -> case (al_car(Pend) =:= 1) of
                true -> case is_number(V) of
                    true -> xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)");
                    false -> xae_raise(("Type error: expected i64, got " ++ xae_type_name(V)))
                end;
                false -> case (al_car(Pend) =:= "i64raw") of
                    true -> case is_number(V) of
                        true -> xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
                        false -> xae_raise(("Type error: expected i64, got " ++ xae_type_name(V)))
                    end;
                    false -> xae_raise("Runtime type error")
                end
            end
        end
    end.

%% Identifies type descriptors (nil, any/0, bool) that impose no runtime representation check.
% -spec xae_pt_trivial_p(any()) -> boolean().
xae_pt_trivial_p(Pt) ->
    ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")).

%% Removes existing occurrences of `pt` from a tail frame's pending return-type list for move-to-front dedup.
% -spec xae_pt_remove(any(), list(), list()) -> list().
xae_pt_remove(Pt, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Pt =:= al_car(Xs)) of
            true -> xae_pt_remove(Pt, al_cdr(Xs), Acc);
            false -> xae_pt_remove(Pt, al_cdr(Xs), [al_car(Xs) | Acc])
        end
    end.

%% Typed return with tail-call preservation using explicit unboxed depth `d` so self-tail loops avoid genv copies,
%% moving each tail return type to the front (deduplicated) to preserve exact inner-to-outer error ordering.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_seq_rt_d(any(), any(), any(), any(), any(), integer()) -> any().
xae_eval_seq_rt_d(Body, Lenv, Cgenv, Rt, Cname, D) ->
    Cur = xae_genv_chk(Cgenv),
    case ((not (Cur =:= nil orelse Cur =:= [])) andalso (al_car(Cur) =:= D)) of
        true -> Ps = al_cdr(Cur),
        G1 = case ((is_list(Ps) andalso Ps =/= []) andalso (Rt =:= al_car(Ps))) of
            true -> Cgenv;
            false -> xae_genv_with_chk(Cgenv, [D | [Rt | xae_pt_remove(Rt, Ps, nil)]])
        end,
        xae_eval_seq_d(Body, Lenv, G1, D);
        false -> case (D >= xae_max_depth(Cgenv)) of
            true -> xae_raise("Maximum recursion depth exceeded");
            false -> Nd = al_wrap((D + 1)),
            G1_1 = xae_genv_with_chk(Cgenv, [Nd | [Rt]]),
            {values, Res, Ng} = xae_eval_seq_d(Body, Lenv, G1_1, Nd),
            PendPair = xae_genv_chk(Ng),
            Pend = case ((is_list(PendPair) andalso PendPair =/= []) andalso (al_car(PendPair) =:= Nd)) of
                true -> al_cdr(PendPair);
                false -> [Rt]
            end,
            Ng1 = case (Ng =:= G1_1) of
                true -> Cgenv;
                false -> xae_genv_with_chk(Ng, Cur)
            end,
            xae_check_rets(Pend, xae_single(Res), xae_genv_structs(Ng1), Cname),
            {values, xae_single(Res), Ng1}
        end
    end.

%% Typed return wrapper delegating to xae-eval-seq-rt-d at genv's stored depth.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_seq_rt(Body, Lenv, Cgenv, Rt, Cname) ->
    xae_eval_seq_rt_d(Body, Lenv, Cgenv, Rt, Cname, xae_genv_depth(Cgenv)).

%% Extracts normalized runtime type descriptors for each parameter in a function signature.
xae_params_ptypes(Xs, Tpset, Smap) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true ->
            [case (al_pairp(al_car(Xs)) andalso al_pairp(al_cdr(al_car(Xs)))) of
    true -> xae_norm_type(al_car(al_cdr(al_car(Xs))), Tpset, Smap);
    false -> 0
end | xae_params_ptypes(al_cdr(Xs), Tpset, Smap)];
        false -> nil
    end.

%% Checks whether every parameter type descriptor is untyped (0) so call-time type checks can be skipped.
% -spec xae_all_trivial_p(list(any())) -> boolean().
xae_all_trivial_p(Pts) ->
    xae_list_all_p(fun(Pt) -> (Pt =:= 0) end, Pts).

%% Heuristic distinguishing a single typed struct field (f T) from a list of untyped field names.
xae_field_texpr_p(Texpr, Tpset, Smap) ->
    case al_truthy(xae_known_type_sym_p(Texpr)) of
        true -> true;
        false -> case al_truthy(xae_sym_bang_p(Texpr)) of
            true -> xae_check_bang_type(Texpr),
            true;
            false -> case is_atom(Texpr) of
                true -> Low = string:lowercase(al_str(Texpr)),
                ((string_find(Low, "/", 0) >= 0) orelse maps:is_key(Low, Tpset) orelse (not al_null(maps:get(Texpr, Smap, nil))) orelse (not al_null(maps:get(al_sym(Low), Smap, nil))) orelse (not al_null(maps:get(al_sym(("__typ_decl:" ++ Low)), Smap, nil))));
                false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso (xae_proper_list_len_loop(Texpr, 0) >= 0) andalso is_atom(al_car(Texpr))) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end.

%% Normalizes both (struct S (f1 f2)) and (struct S f1 f2) field-list syntaxes into a uniform field list.
xae_defstruct_raw_fields(R2, Tpset, Smap) ->
    case (R2 =:= nil orelse R2 =:= []) of
        true -> nil;
        false -> case (al_null(al_cdr(R2)) andalso (al_null(al_car(R2)) orelse al_pairp(al_car(R2)))) of
            true -> F0 = al_car(R2),
            case (F0 =:= nil orelse F0 =:= []) of
                true -> nil;
                false -> case (is_atom(al_car(F0)) andalso al_pairp(al_cdr(F0)) andalso al_null(al_cdr(al_cdr(F0))) andalso al_truthy(xae_field_texpr_p(al_car(al_cdr(F0)), Tpset, Smap))) of
                    true -> [F0];
                    false -> F0
                end
            end;
            false -> R2
        end
    end.

%% Extracts normalized runtime type descriptors for each declared struct or ADT variant field.
xae_field_pts(RawFields, Tpset, Smap) ->
    case (is_list(RawFields) andalso RawFields =/= []) of
        true ->
            [case (al_pairp(al_car(RawFields)) andalso al_pairp(al_cdr(al_car(RawFields)))) of
    true -> xae_norm_type(al_car(al_cdr(al_car(RawFields))), Tpset, Smap);
    false -> 0
end | xae_field_pts(al_cdr(RawFields), Tpset, Smap)];
        false -> nil
    end.

%% Detects unboxed all-i64 structs (1..6 fields, non-generic) whose fields accept full 64-bit raw i64s in AOT.
% -spec xae_all_i64_pts_p(list(any())) -> boolean().
xae_all_i64_pts_p(Pts) ->
    xae_list_all_p(fun(Pt) -> (Pt =:= 1) end, Pts).

%% Replaces fixnum-i64 descriptors with "i64raw" descriptors for unboxed all-i64 struct constructors and updaters.
% -spec xae_raw_i64_pts(list(any())) -> xae_str_list().
xae_raw_i64_pts(Pts) ->
    xae_list_map_acc(fun(_P) -> "i64raw" end, Pts, nil).

%% Returns nil when all parameter descriptors are trivial so closures omit unnecessary runtime type checks.
% -spec xae_opt_pts(list(any())) -> list(any()).
xae_opt_pts(Pts) ->
    case al_truthy(xae_all_trivial_p(Pts)) of
        true -> nil;
        false -> Pts
    end.

%% Extracts lowercase symbol strings from a generic struct/data tparam list without raising on malformed items.
% -spec xae_collect_sym_strs(any(), xae_str_list()) -> xae_str_list().
xae_collect_sym_strs(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs)))) of
            true -> xae_collect_sym_strs(al_cdr(Xs), [string:lowercase(al_str(al_car(Xs))) | Acc]);
            false -> xae_collect_sym_strs(al_cdr(Xs), Acc)
        end
    end.

%% Records generic struct/data type-parameter strings in smap under '__all_tparams (matching compiler legacy implicit scope).
% -spec xae_smap_add_all_tparams(xae_sym_map(), xae_str_list()) -> xae_sym_map().
xae_smap_add_all_tparams(Smap, Tps) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> Smap;
        false ->
            Cur = al_map_get_or(Smap, '__all_tparams', #{}),
            al_put(Smap, '__all_tparams', xae_tparam_set(Tps, Cur))
    end.

%% Builds a lookup set map from a list of keys to erase generic type parameters during normalization.
% -spec xae_tparam_set(list(K), #{K => boolean()}) -> #{K => boolean()}.
xae_tparam_set(Tps, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> Acc;
        false -> xae_tparam_set(al_cdr(Tps), al_put(Acc, al_car(Tps), true))
    end.

%% Defines typed struct-field accessor (S-f) and functional updater (S-with-f) closures in global scope.
xae_defstruct_fields_loop(Nstr, Fields, Idx, Genv, Pts, Cpts, Rawi64) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Genv;
        false ->
            Fstr = al_str(al_car(Fields)),
            Accsym = al_sym((Nstr ++ "-" ++ Fstr)),
            Updsym = al_sym((Nstr ++ "-with-" ++ Fstr)),
            Stpt = xae_struct_pt(Nstr),
            G1 = xae_env_define_global(Accsym, xae_make_clo_t([v], [['vec-ref', v, Idx]], nil, Genv, al_str(Accsym), nil, nil, nil, [Stpt], case al_truthy(Rawi64) of
    true -> "i64raw";
    false -> al_car(Pts)
end), Genv),
            G2 = xae_env_define_global(Updsym, xae_make_clo_t([v, nv], [['vec-set', v, Idx, nv]], nil, G1, al_str(Updsym), nil, nil, nil, [Stpt, al_car(Cpts)], nil), G1),
            xae_defstruct_fields_loop(Nstr, al_cdr(Fields), al_wrap((Idx + 1)), G2, al_cdr(Pts), al_cdr(Cpts), Rawi64)
    end.

%% Evaluates (struct/defstruct ...), registering metadata and binding constructor, predicate, accessors, and updaters.
xae_eval_defstruct(Args, Genv) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> xae_raise("defstruct requires struct name");
        false ->
            Hinfo = xae_parse_type_hdr(al_car(Args), "Struct error"),
            Nstr = al_at(Hinfo, 0),
            Ntparams = al_at(Hinfo, 1),
            Tparams = al_at(Hinfo, 2),
            Tpset = xae_tparam_set(Tparams, #{}),
            Sname = al_sym(Nstr),
            Smap = xae_genv_structs(Genv),
            Smap0 = xae_smap_add_all_tparams(al_put(Smap, al_sym(("__typ_decl:" ++ Nstr)), Ntparams), Tparams),
            R2 = al_cdr(Args),
            RawFields = xae_defstruct_raw_fields(R2, Tpset, Smap0),
            Fields = xae_strip_param_types(RawFields, "defstruct", Smap0, Tpset),
            Nf = xae_proper_list_len_loop(Fields, 0),
            Pts = xae_field_pts(RawFields, Tpset, Smap0),
            Rawi64 = case (Ntparams =:= 0) of true -> case (Nf >= 1) of true -> case (Nf =< 6) of true -> xae_all_i64_pts_p(Pts); false -> nil end; false -> nil end; false -> nil end,
            Cpts = case al_truthy(Rawi64) of
                true -> xae_raw_i64_pts(Pts);
                false -> Pts
            end,
            Tag = al_sym(("__struct_" ++ Nstr)),
            Mp = xae_split_mod_prefix(Nstr),
            Mksym = al_sym((al_car(Mp) ++ "make-" ++ al_cdr(Mp))),
            Predsym = al_sym((Nstr ++ "-p")),
            Smap1 = al_put(Smap0, Sname, [Tag | Nf]),
            G1 = xae_genv_with_structs(Genv, Smap1),
            G2 = xae_env_define_global(Mksym, xae_make_clo_t(Fields, [[vec | [[quote, Tag] | Fields]]], nil, G1, al_str(Mksym), nil, nil, nil, xae_opt_pts(Cpts), nil), G1),
            G3 = xae_env_define_global(Predsym, xae_make_clo([v], [['and', [vecp, v], ['and', ['fx=', ['vec-len', v], al_wrap((Nf + 1))], [eq, ['vec-ref', v, 0], [quote, Tag]]]]], nil, G2, al_str(Predsym)), G2),
            G4 = xae_defstruct_fields_loop(Nstr, Fields, 1, G3, Pts, Cpts, Rawi64),
            {values, Sname, G4}
    end.

%% Computes the polynomial rolling hash over an ADT type name matching the compiler's variant tag base.
xae_data_hash_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xae_data_hash_loop(S, al_wrap((I + 1)), N, al_mod(((Acc * 31) + al_at(S, I)), 100000))
    end.

%% Derives an ADT's deterministic integer base tag (1000 + hash*64) reserving a 64-tag slot per type.
xae_data_base_tag(Tlow) ->
    H = xae_data_hash_loop(Tlow, 0, al_len(Tlow), 7),
    (1000 + (al_mod(H, 100000) * 64)).

%% Defines variant-checked field accessor closures (V-f) for one ADT variant in global scope.
xae_data_fields_loop(Vlow, Fields, Idx, Nf, Vtag, Genv, Pts, Tpt) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Genv;
        false ->
            Fstr = string:lowercase(al_str(al_car(Fields))),
            Accsym = al_sym((Vlow ++ "-" ++ Fstr)),
            Chk = ['and', [vecp, v], ['and', ['fx=', ['vec-len', v], al_wrap((Nf + 1))], ['and', [numberp, ['vec-ref', v, 0]], ['fx=', ['vec-ref', v, 0], Vtag]]]],
            Body = ['if', Chk, ['vec-ref', v, Idx], [error, (Vlow ++ "-" ++ Fstr ++ ": wrong variant")]],
            G1 = xae_env_define_global(Accsym, xae_make_clo_t([v], [Body], nil, Genv, al_str(Accsym), nil, nil, nil, [Tpt], al_car(Pts)), Genv),
            xae_data_fields_loop(Vlow, al_cdr(Fields), al_wrap((Idx + 1)), Nf, Vtag, G1, al_cdr(Pts), Tpt)
    end.

%% Validates ADT variant declarations up front (max 64 variants, unique names, valid field types) before mutating genv.
xae_data_validate_loop(Tstr, Variants, K, Smap, Seen, Acc, Tpset) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not (is_list(Variants) andalso Variants =/= [])) of
            true -> xae_raise("data: malformed variant list");
            false -> case (K >= 64) of
                true -> xae_raise(("Data error: too many variants (max 64) in " ++ Tstr));
                false -> V = al_car(Variants),
                case (not (is_atom(V) orelse ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))))) of
                    true -> xae_raise(("data: malformed variant " ++ xae_format_sexp(V)));
                    false ->
                        VsymRaw = case is_atom(V) of
                            true -> V;
                            false -> al_car(V)
                        end,
                        Vlow = string:lowercase(al_str(VsymRaw)),
                        Vsym = al_sym(Vlow),
                        case (maps:is_key(Vlow, Seen) orelse (not al_null(maps:get(Vsym, Smap, nil)))) of
                            true -> xae_raise(("Data error: duplicate variant name " ++ Vlow));
                            false ->
                                RawFields = case (is_list(V) andalso V =/= []) of
                                    true -> al_cdr(V);
                                    false -> nil
                                end,
                                Fields = xae_strip_param_types(RawFields, "data", Smap, Tpset),
                                xae_data_validate_loop(Tstr, al_cdr(Variants), al_wrap((K + 1)), Smap, al_put(Seen, Vlow, true), [al_vec([Vsym, Fields, xae_field_pts(RawFields, Tpset, Smap)]) | Acc], Tpset)
                        end
                end
            end
        end
    end.

%% Registers each validated ADT variant tag and defines its constructor, variant predicate, and field accessors.
xae_data_commit_loop(Vspecs, BaseTag, K, Genv, AritiesRev, Tpt) ->
    case (Vspecs =:= nil orelse Vspecs =:= []) of
        true -> {values, lists:reverse(AritiesRev), Genv};
        false ->
            Spec = al_car(Vspecs),
            VsymRaw = al_at(Spec, 0),
            Vlow = string:lowercase(al_str(VsymRaw)),
            Vsym = al_sym(Vlow),
            Fields = al_at(Spec, 1),
            Fpts = al_at(Spec, 2),
            Nf = xae_proper_list_len_loop(Fields, 0),
            Vtag = (BaseTag + K),
            Vpredsym = al_sym((Vlow ++ "-p")),
            G1 = xae_genv_with_structs(Genv, al_put(xae_genv_structs(Genv), Vsym, [Vtag | Nf])),
            G2 = xae_env_define_global(Vsym, xae_make_clo_t(Fields, [[vec | [Vtag | Fields]]], nil, G1, Vlow, nil, nil, nil, xae_opt_pts(Fpts), nil), G1),
            G3 = xae_env_define_global(Vpredsym, xae_make_clo([v], [['and', [vecp, v], ['and', ['fx=', ['vec-len', v], al_wrap((Nf + 1))], ['and', [numberp, ['vec-ref', v, 0]], ['fx=', ['vec-ref', v, 0], Vtag]]]]], nil, G2, al_str(Vpredsym)), G2),
            G4 = xae_data_fields_loop(Vlow, Fields, 1, Nf, Vtag, G3, Fpts, Tpt),
            xae_data_commit_loop(al_cdr(Vspecs), BaseTag, al_wrap((K + 1)), G4, [Nf | AritiesRev], Tpt)
    end.

%% Evaluates (data ...), checking duplicate/hash-collision tags and defining the type predicate plus all variants.
xae_eval_data(Args, Genv) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> xae_raise("data requires type name");
        false ->
            Hinfo = xae_parse_type_hdr(al_car(Args), "Data error"),
            Tlow = al_at(Hinfo, 0),
            Ntparams = al_at(Hinfo, 1),
            Tname = al_sym(Tlow),
            BaseTag = xae_data_base_tag(Tlow),
            Bkey = al_sym(("__data_base:" ++ al_str(BaseTag))),
            Smap = xae_genv_structs(Genv),
            Bhit = maps:get(Bkey, Smap, nil),
            case (not (Bhit =:= nil orelse Bhit =:= [])) of
                true ->
                    case (Bhit =:= Tlow) of
                        true -> xae_raise(("Data error: duplicate data type " ++ Tlow));
                        false -> xae_raise(("Data error: tag hash collision for " ++ Tlow))
                    end;
                false ->
                    Smap0 = xae_smap_add_all_tparams(al_put(Smap, al_sym(("__typ_decl:" ++ Tlow)), Ntparams), al_at(Hinfo, 2)),
                    Vspecs = xae_data_validate_loop(Tlow, al_cdr(Args), 0, Smap0, #{}, nil, xae_tparam_set(al_at(Hinfo, 2), #{})),
                    G1 = xae_genv_with_structs(Genv, al_put(al_put(Smap0, Bkey, Tlow), al_sym(("__dtype:" ++ Tlow)), [BaseTag | xae_proper_list_len_loop(Vspecs, 0)])),
                    {values, Arities, G2} = xae_data_commit_loop(Vspecs, BaseTag, 0, G1, nil, xae_struct_pt(Tlow)),
                    Nv = xae_proper_list_len_loop(Arities, 0),
                    Tpredsym = al_sym((Tlow ++ "-p")),
                    G3 = case (Nv =:= 0) of
                        true -> xae_env_define_global(Tpredsym, xae_make_clo([v], [nil], nil, G2, al_str(Tpredsym)), G2);
                        false ->
                            Avec = al_apply(vec, Arities),
                            xae_env_define_global(Tpredsym, xae_make_clo([v], [['and', [vecp, v], ['and', ['fx>=', ['vec-len', v], 1], ['and', [numberp, ['vec-ref', v, 0]], ['let', [[idx, ['fx-', ['vec-ref', v, 0], BaseTag]]], ['and', ['fx>=', idx, 0], ['and', ['fx<', idx, Nv], ['fx=', ['vec-len', v], ['fx+', ['vec-ref', [quote, Avec], idx], 1]]]]]]]]], nil, G2, al_str(Tpredsym)), G2)
                    end,
                    {values, Tname, G3}
            end
    end.

%% Evaluates a (type Alias Target) or (type (Alias T ...) Target) declaration as a no-op returning nil after validation.
xae_eval_type(Args, Genv) ->
    case (not (xae_proper_list_len_loop(Args, 0) =:= 2)) of
        true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
        false ->
            Hinfo = xae_parse_type_alias_hdr(al_car(Args)),
            Aname = al_at(Hinfo, 0),
            Ntparams = al_at(Hinfo, 1),
            Tparams = al_at(Hinfo, 2),
            Rhs = al_car(al_cdr(Args)),
            Smap = xae_genv_structs(Genv),
            Prev = xae_lookup_alias(Aname, Smap),
            Decl = xae_lookup_tdecl_arity(Aname, Smap),
            case ((not (Prev =:= nil orelse Prev =:= [])) andalso (al_at(Prev, 0) =:= Tparams) andalso (al_at(Prev, 1) =:= Rhs)) of
                true -> {values, nil, Genv};
                false -> case (not (Prev =:= nil orelse Prev =:= [])) of
                    true -> xae_raise(("Type error: duplicate type alias " ++ Aname));
                    false -> case (not (Decl =:= nil orelse Decl =:= [])) of
                        true -> xae_raise(("Type error: duplicate type definition " ++ Aname));
                        false -> Smap1 = al_put(al_put(Smap, al_sym(("__typ_decl:" ++ Aname)), Ntparams), al_sym(("__typ_alias:" ++ Aname)), al_vec([Tparams, Rhs])),
                        _Cyc = xae_alias_check_dfs(Aname, #{}, #{}, Smap1),
                        _Val = xae_validate_and_expand_type(Rhs, Smap1, xae_tparam_set(Tparams, #{})),
                        {values, nil, xae_genv_with_structs(Genv, Smap1)}
                    end
                end
            end
    end.

%% Parses recv-match clauses and optional trailing ((:after ms) body...) timeout arm.
xae_parse_recv_clauses_loop(Clauses, SeenAfter, Pcls, AfterSpec) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            case ((Pcls =:= nil orelse Pcls =:= []) andalso (SeenAfter =:= nil orelse SeenAfter =:= [])) of
                true -> xae_raise("recv-match: expected at least one clause");
                false -> al_vec([lists:reverse(Pcls), SeenAfter, AfterSpec])
            end;
        false ->
            Cl = al_car(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_raise("recv-match: invalid clause");
                false -> case al_truthy(SeenAfter) of
                    true -> xae_raise("recv-match: :after clause must be last");
                    false -> C0 = al_car(Cl),
                    case (is_atom(C0) andalso (string:lowercase(al_str(C0)) =:= ":after")) of
                        true -> xae_raise("recv-match: :after clause must be ((:after timeout-ms) body...)");
                        false -> case ((is_list(C0) andalso C0 =/= []) andalso is_atom(al_car(C0)) andalso (string:lowercase(al_str(al_car(C0))) =:= ":after")) of
                            true -> case ((not al_pairp(al_cdr(C0))) orelse (not al_null(al_cdr(al_cdr(C0))))) of
                                true -> xae_raise("recv-match: :after expects 1 timeout expression");
                                false -> xae_parse_recv_clauses_loop(al_cdr(Clauses), true, Pcls, [al_car(al_cdr(C0)) | al_cdr(Cl)])
                            end;
                            false -> Sc = xae_split_match_clause(Cl),
                            xae_parse_recv_clauses_loop(al_cdr(Clauses), nil, [Sc | Pcls], AfterSpec)
                        end
                    end
                end
            end
    end.

%% Detects whether any recv-match arm mentions an ADT variant to apply ADT pattern rules.
xae_recv_match_adt_p(Pcls, Smap) ->
    case (Pcls =:= nil orelse Pcls =:= []) of
        true -> nil;
        false ->
            Pat = al_at(al_car(Pcls), 0),
            case al_truthy(xae_is_adt_match_p([[Pat]], Smap)) of
                true -> true;
                false -> xae_recv_match_adt_p(al_cdr(Pcls), Smap)
            end
    end.

%% Checks all parsed recv-match clauses up front for duplicate pattern binders and asymmetric or-patterns.
xae_recv_check_pcls(Pcls, Genv, IsAdt) ->
    case (Pcls =:= nil orelse Pcls =:= []) of
        true -> true;
        false ->
            Npat = xae_norm_top_pat(al_at(al_car(Pcls), 0), IsAdt),
            xae_pat_check_dups(Npat, Genv, #{}),
            xae_pat_check_ors(Npat, Genv),
            xae_recv_check_pcls(al_cdr(Pcls), Genv, IsAdt)
    end.

%% Reconciles host TLS[65480] after a :when guard touched the mailbox, matching the skipped prefix first so
%% duplicate eq messages preserve exact FIFO order and consumed peeked messages are flagged stolen.
xae_recv_reconcile_loop(Sf, Pre, Cur, Msg, Post) ->
    case (not (is_list(Cur) andalso Cur =/= [])) of
        true -> {values, nil, Post, true};
        false -> case ((is_list(Sf) andalso Sf =/= []) andalso (al_car(Cur) =:= al_car(Sf))) of
            true -> xae_recv_reconcile_loop(al_cdr(Sf), [al_car(Cur) | Pre], al_cdr(Cur), Msg, Post);
            false -> case (is_list(Sf) andalso Sf =/= []) of
                true -> xae_recv_reconcile_loop(al_cdr(Sf), Pre, Cur, Msg, Post);
                false -> case (al_car(Cur) =:= Msg) of
                    true -> {values, Pre, al_cdr(Cur), nil};
                    false -> xae_recv_reconcile_loop(nil, [al_car(Cur) | Pre], al_cdr(Cur), Msg, Post)
                end
            end
        end
    end.

%% Reconciles post-guard host stash against the pre-guard snapshot with an O(1) fast path when unchanged.
xae_recv_reconcile(Post, Saved, SkRev, Msg, Q) ->
    case (Post =:= Saved) of
        true -> {values, SkRev, Q, nil};
        false ->
            xae_recv_reconcile_loop(case (SkRev =:= nil orelse SkRev =:= []) of
    true -> nil;
    false -> lists:reverse(SkRev)
end, nil, Post, Msg, Post)
    end.

%% Tries recv-match arms and their :when guards against one message using unboxed depth `d`, preserving
%% host TLS[65480] FIFO stash across guard unwinds and threading genv updates across falsy guards.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_recv_match_first_arm_d(any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xae_recv_match_first_arm_d(Pcls, Msg, Lenv, Genv, IsAdt, SkRev, Q, D) ->
    case (Pcls =:= nil orelse Pcls =:= []) of
        true -> {values, nil, Genv, SkRev, Q, nil};
        false ->
            Sc = al_car(Pcls),
            Pat = al_at(Sc, 0),
            Hasg = al_at(Sc, 1),
            Guard = al_at(Sc, 2),
            Body = al_at(Sc, 3),
            Res = xae_match_pat(xae_norm_top_pat(Pat, IsAdt), Msg, Lenv, Genv),
            case (Res =:= nil orelse Res =:= []) of
                true -> xae_recv_match_first_arm_d(al_cdr(Pcls), Msg, Lenv, Genv, IsAdt, SkRev, Q, D);
                false -> case (not al_truthy(Hasg)) of
                    true -> {values, [al_cdr(Res) | Body], Genv, SkRev, Q, nil};
                    false -> Saved = xae_rev_append(SkRev, [Msg | Q]),
                    a___xa_recv_stash_put(Saved),
                    {values, Gv, Ng} = xae_eval_nt_d(Guard, al_cdr(Res), Genv, D),
                    Post = a___xa_recv_stash_take(),
                    {values, Nsk, Nq, Stolen} = xae_recv_reconcile(Post, Saved, SkRev, Msg, Q),
                    case al_truthy(Gv) of
                        true -> {values, [al_cdr(Res) | Body], Ng, Nsk, Nq, Stolen};
                        false -> case al_truthy(Stolen) of
                            true -> {values, nil, Ng, Nsk, Nq, true};
                            false -> xae_recv_match_first_arm_d(al_cdr(Pcls), Msg, Lenv, Ng, IsAdt, Nsk, Nq, D)
                        end
                    end
                end
            end
    end.

%% Scans host TLS[65480] stashed then newly arriving mailbox messages with explicit depth `d`, preserving
%% FIFO stash across xa-try/catch-return/guard unwinds and tail-call optimization for matched bodies.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_recv_match_loop_d(any(), any(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xae_recv_match_loop_d(Pcls, IsAdt, Deadline, Q, SkRev, HasAfter, Abody, Lenv, Genv, D) ->
    case (is_list(Q) andalso Q =/= []) of
        true ->
            Msg = al_car(Q),
            Nq = al_cdr(Q),
            {values, Hit, Ng, Nsk, Nq2, Stolen} = xae_recv_match_first_arm_d(Pcls, Msg, Lenv, Genv, IsAdt, SkRev, Nq, D),
            case al_truthy(Hit) of
                true ->
                    a___xa_recv_stash_put(xae_rev_append(Nsk, Nq2)),
                    case al_null(al_cdr(Hit)) of
                        true -> {values, nil, Ng};
                        false -> xae_eval_seq_d(al_cdr(Hit), al_car(Hit), Ng, D)
                    end;
                false ->
                    xae_recv_match_loop_d(Pcls, IsAdt, Deadline, Nq2, case al_truthy(Stolen) of
    true -> Nsk;
    false -> [Msg | Nsk]
end, HasAfter, Abody, Lenv, Ng, D)
            end;
        false ->
            {values, Got, Ng1} = xae_recv_mbox_until(Deadline, Genv),
            case (Got =:= nil orelse Got =:= []) of
                true ->
                    a___xa_recv_stash_put(case (SkRev =:= nil orelse SkRev =:= []) of
    true -> nil;
    false -> lists:reverse(SkRev)
end),
                    case (Abody =:= nil orelse Abody =:= []) of
                        true -> {values, nil, Ng1};
                        false -> xae_eval_seq_d(Abody, Lenv, Ng1, D)
                    end;
                false ->
                    Msg_1 = al_cdr(Got),
                    {values, Hit_1, Ng2, Nsk_1, Nq2_1, Stolen_1} = xae_recv_match_first_arm_d(Pcls, Msg_1, Lenv, Ng1, IsAdt, SkRev, nil, D),
                    case al_truthy(Hit_1) of
                        true ->
                            a___xa_recv_stash_put(xae_rev_append(Nsk_1, Nq2_1)),
                            case al_null(al_cdr(Hit_1)) of
                                true -> {values, nil, Ng2};
                                false -> xae_eval_seq_d(al_cdr(Hit_1), al_car(Hit_1), Ng2, D)
                            end;
                        false ->
                            xae_recv_match_loop_d(Pcls, IsAdt, Deadline, Nq2_1, case al_truthy(Stolen_1) of
    true -> Nsk_1;
    false -> [Msg_1 | Nsk_1]
end, HasAfter, Abody, Lenv, Ng2, D)
                    end
            end
    end.

%% Evaluates selective actor receive (recv-match ...) with explicit depth `d`, host TLS[65480] stash
%% preservation across unwinds, fixnum :after timeout parity, and TCO for arm bodies.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_recv_match_d(any(), any(), any(), integer()) -> any().
xae_eval_recv_match_d(Clauses, Lenv, Genv, D) ->
    Parsed = xae_parse_recv_clauses_loop(Clauses, nil, nil, nil),
    Pcls = al_at(Parsed, 0),
    HasAfter = al_at(Parsed, 1),
    Aspec = al_at(Parsed, 2),
    IsAdt = xae_recv_match_adt_p(Pcls, xae_genv_structs(Genv)),
    xae_recv_check_pcls(Pcls, Genv, IsAdt),
    {values, Ams, Ng1} = case al_truthy(HasAfter) of
        true ->
            {values, Av, Ng0} = xae_eval_nt_d(al_car(Aspec), Lenv, Genv, D),
            Iv = xae_expect_int(Av, "recv-match :after"),
            case al_truthy(xae_fix61p(Iv)) of
                true -> {values, Iv, Ng0};
                false -> xae_raise("Expected integer")
            end;
        false -> {values, -1, Genv}
    end,
    Deadline = case (not al_truthy(HasAfter)) of
        true -> -1;
        false -> case (Ams =< 0) of
            true -> 0;
            false -> Cms = case (Ams > 1000000000) of
                true -> 1000000000;
                false -> Ams
            end,
            (sys_time_ns() + (Cms * 1000000))
        end
    end,
    Abody = case al_truthy(HasAfter) of
        true -> al_cdr(Aspec);
        false -> nil
    end,
    Q = a___xa_recv_stash_take(),
    xae_recv_match_loop_d(Pcls, IsAdt, Deadline, Q, nil, HasAfter, Abody, Lenv, Ng1, D).

%% Evaluates selective actor receive (recv-match ...) with pattern guards, mailbox stashing, and bounded timeouts.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_recv_match(Clauses, Lenv, Genv) ->
    xae_eval_recv_match_d(Clauses, Lenv, Genv, xae_genv_depth(Genv)).

%% Standard symbol-head function call path (used when a hot builtin is shadowed, redefined, or called with non-fast arity).
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_call_slow(any(), any(), any(), any(), integer()) -> any().
xae_eval_call_slow(Hd, Args, Lenv, Genv, D) ->
    Fn = xae_env_lookup(Hd, Lenv, Genv),
    {values, ArgVals, Ng1} = xae_eval_args_d(Args, Lenv, Genv, D),
    xae_apply_tail_d(Fn, ArgVals, Ng1, D).

%% Returns t iff hot builtin symbol hd has neither been globally redefined nor lexically shadowed in lenv.
% -spec xae_hot_unshadowed_p(atom(), xae_lenv(), list()) -> boolean().
xae_hot_unshadowed_p(Hd, Lenv, Genv) ->
    ((xae_genv_hot_redef(Genv) =:= 0) andalso al_null(xae_lenv_find(Hd, Lenv))).

%% Dispatches Alien special forms via O(1) `case` with explicit unboxed depth `d`, preserving Wave 1+2 typing and direct unshadowed hot-builtin fast paths.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_special_d(any(), any(), any(), any(), integer()) -> any().
xae_eval_special_d(Hd, Args, Lenv, Genv, D) ->
    case Hd of
        'if' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args))) orelse (al_pairp(al_cdr(al_cdr(Args))) andalso (not al_null(al_cdr(al_cdr(al_cdr(Args))))))) of
            true -> xae_raise("Malformed if");
            false ->
                {values, Cv, Ng1} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                case al_truthy(Cv) of
                    true -> xae_eval_raw_d(al_car(al_cdr(Args)), Lenv, Ng1, D);
                    false ->
                        Rest2 = al_cdr(al_cdr(Args)),
                        case (is_list(Rest2) andalso Rest2 =/= []) of
                            true -> xae_eval_raw_d(al_car(Rest2), Lenv, Ng1, D);
                            false -> {values, nil, Ng1}
                        end
                end
        end;
        '=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('=', Lenv, Genv))) of
            true ->
                {values, A, Ng1_1} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B, Ng2} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_1, D),
                case (is_number(A) andalso is_number(B)) of
                    true -> {values, (A == B), Ng2};
                    false -> {values, xae_b_num_eq([A, B], Ng2), Ng2}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '-' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('-', Lenv, Genv))) of
            true ->
                {values, A_1, Ng1_2} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_1, Ng2_1} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_2, D),
                case (is_number(A_1) andalso is_number(B_1)) of
                    true -> {values, (A_1 - B_1), Ng2_1};
                    false -> {values, xae_b_sub([A_1, B_1], Ng2_1), Ng2_1}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '+' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('+', Lenv, Genv))) of
            true ->
                {values, A_2, Ng1_3} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_2, Ng2_2} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_3, D),
                case (is_number(A_2) andalso is_number(B_2)) of
                    true -> {values, (A_2 + B_2), Ng2_2};
                    false -> {values, xae_b_add([A_2, B_2], Ng2_2), Ng2_2}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '*' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('*', Lenv, Genv))) of
            true ->
                {values, A_3, Ng1_4} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_3, Ng2_3} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_4, D),
                case (is_number(A_3) andalso is_number(B_3)) of
                    true -> {values, (A_3 * B_3), Ng2_3};
                    false -> {values, xae_b_mul([A_3, B_3], Ng2_3), Ng2_3}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '<' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('<', Lenv, Genv))) of
            true ->
                {values, A_4, Ng1_5} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_4, Ng2_4} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_5, D),
                case (is_number(A_4) andalso is_number(B_4)) of
                    true -> {values, (A_4 < B_4), Ng2_4};
                    false -> {values, xae_b_lt([A_4, B_4], Ng2_4), Ng2_4}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '>' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('>', Lenv, Genv))) of
            true ->
                {values, A_5, Ng1_6} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_5, Ng2_5} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_6, D),
                case (is_number(A_5) andalso is_number(B_5)) of
                    true -> {values, (A_5 > B_5), Ng2_5};
                    false -> {values, xae_b_gt([A_5, B_5], Ng2_5), Ng2_5}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '<=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('<=', Lenv, Genv))) of
            true ->
                {values, A_6, Ng1_7} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_6, Ng2_6} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_7, D),
                case (is_number(A_6) andalso is_number(B_6)) of
                    true -> {values, (A_6 =< B_6), Ng2_6};
                    false -> {values, xae_b_le([A_6, B_6], Ng2_6), Ng2_6}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        '>=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('>=', Lenv, Genv))) of
            true ->
                {values, A_7, Ng1_8} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_7, Ng2_7} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_8, D),
                case (is_number(A_7) andalso is_number(B_7)) of
                    true -> {values, (A_7 >= B_7), Ng2_7};
                    false -> {values, xae_b_ge([A_7, B_7], Ng2_7), Ng2_7}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        cons -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p(cons, Lenv, Genv))) of
            true ->
                {values, A_8, Ng1_9} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_8, Ng2_8} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_9, D),
                {values, [A_8 | B_8], Ng2_8};
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        car -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xae_hot_unshadowed_p(car, Lenv, Genv))) of
            true ->
                {values, A_9, Ng1_10} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, xae_safe_car(A_9, "car"), Ng1_10};
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        cdr -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xae_hot_unshadowed_p(cdr, Lenv, Genv))) of
            true ->
                {values, A_10, Ng1_11} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, xae_safe_cdr(A_10, "cdr"), Ng1_11};
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        list -> case al_truthy(xae_hot_unshadowed_p(list, Lenv, Genv)) of
            true -> xae_eval_args_d(Args, Lenv, Genv, D);
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        AlCase_1 when AlCase_1 =:= null; AlCase_1 =:= 'not' -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xae_hot_unshadowed_p(Hd, Lenv, Genv))) of
            true ->
                {values, A_11, Ng1_12} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, (A_11 =:= nil orelse A_11 =:= []), Ng1_12};
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        eq -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p(eq, Lenv, Genv))) of
            true ->
                {values, A_12, Ng1_13} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_9, Ng2_9} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_13, D),
                {values, (A_12 =:= B_9), Ng2_9};
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        funcall -> case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xae_hot_unshadowed_p(funcall, Lenv, Genv))) of
            true ->
                {values, Fn, Ng1_14} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, Avals, Ng2_10} = xae_eval_args_d(al_cdr(Args), Lenv, Ng1_14, D),
                xae_apply_tail_d(Fn, Avals, Ng2_10, D);
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        apply -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_truthy(xae_hot_unshadowed_p(apply, Lenv, Genv))) of
            true ->
                case al_null(al_cdr(al_cdr(Args))) of
                    true ->
                        {values, Fn_1, Ng1_15} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                        {values, LastL, Ng2_11} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_15, D),
                        _Tot = xae_walk_apply_tail(LastL, 0, Fn_1),
                        xae_apply_tail_d(Fn_1, LastL, Ng2_11, D);
                    false ->
                        {values, Fn_2, Ng1_16} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                        {values, RestVals, Ng2_12} = xae_eval_args_d(al_cdr(Args), Lenv, Ng1_16, D),
                        xae_apply_tail_d(Fn_2, xae_flatten_apply_args(Fn_2, RestVals, nil, 0), Ng2_12, D)
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'f64+' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('f64+', Lenv, Genv))) of
            true ->
                {values, A_13, Ng1_17} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_10, Ng2_13} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_17, D),
                case (is_float(A_13) andalso is_float(B_10)) of
                    true -> {values, (A_13 + B_10), Ng2_13};
                    false -> {values, xae_b_f64_add([A_13, B_10], Ng2_13), Ng2_13}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'f64-' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('f64-', Lenv, Genv))) of
            true ->
                {values, A_14, Ng1_18} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_11, Ng2_14} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_18, D),
                case (is_float(A_14) andalso is_float(B_11)) of
                    true -> {values, (A_14 - B_11), Ng2_14};
                    false -> {values, xae_b_f64_sub([A_14, B_11], Ng2_14), Ng2_14}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx+' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx+', Lenv, Genv))) of
            true ->
                {values, A_15, Ng1_19} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_12, Ng2_15} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_19, D),
                case (is_number(A_15) andalso al_truthy(xae_fix61p(A_15)) andalso is_number(B_12) andalso al_truthy(xae_fix61p(B_12))) of
                    true -> {values, al_wrap((A_15 + B_12)), Ng2_15};
                    false -> {values, xae_b_fx_add([A_15, B_12], Ng2_15), Ng2_15}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx-' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx-', Lenv, Genv))) of
            true ->
                {values, A_16, Ng1_20} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_13, Ng2_16} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_20, D),
                case (is_number(A_16) andalso al_truthy(xae_fix61p(A_16)) andalso is_number(B_13) andalso al_truthy(xae_fix61p(B_13))) of
                    true -> {values, al_wrap((A_16 - B_13)), Ng2_16};
                    false -> {values, xae_b_fx_sub([A_16, B_13], Ng2_16), Ng2_16}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx=', Lenv, Genv))) of
            true ->
                {values, A_17, Ng1_21} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_14, Ng2_17} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_21, D),
                case (is_number(A_17) andalso al_truthy(xae_fix61p(A_17)) andalso is_number(B_14) andalso al_truthy(xae_fix61p(B_14))) of
                    true -> {values, (A_17 =:= B_14), Ng2_17};
                    false -> {values, xae_b_fx_eq([A_17, B_14], Ng2_17), Ng2_17}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx<' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx<', Lenv, Genv))) of
            true ->
                {values, A_18, Ng1_22} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_15, Ng2_18} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_22, D),
                case (is_number(A_18) andalso al_truthy(xae_fix61p(A_18)) andalso is_number(B_15) andalso al_truthy(xae_fix61p(B_15))) of
                    true -> {values, (A_18 < B_15), Ng2_18};
                    false -> {values, xae_b_fx_lt([A_18, B_15], Ng2_18), Ng2_18}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx>' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx>', Lenv, Genv))) of
            true ->
                {values, A_19, Ng1_23} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_16, Ng2_19} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_23, D),
                case (is_number(A_19) andalso al_truthy(xae_fix61p(A_19)) andalso is_number(B_16) andalso al_truthy(xae_fix61p(B_16))) of
                    true -> {values, (A_19 > B_16), Ng2_19};
                    false -> {values, xae_b_fx_gt([A_19, B_16], Ng2_19), Ng2_19}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx<=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx<=', Lenv, Genv))) of
            true ->
                {values, A_20, Ng1_24} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_17, Ng2_20} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_24, D),
                case (is_number(A_20) andalso al_truthy(xae_fix61p(A_20)) andalso is_number(B_17) andalso al_truthy(xae_fix61p(B_17))) of
                    true -> {values, (A_20 =< B_17), Ng2_20};
                    false -> {values, xae_b_fx_le([A_20, B_17], Ng2_20), Ng2_20}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        'fx>=' -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xae_hot_unshadowed_p('fx>=', Lenv, Genv))) of
            true ->
                {values, A_21, Ng1_25} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                {values, B_18, Ng2_21} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Ng1_25, D),
                case (is_number(A_21) andalso al_truthy(xae_fix61p(A_21)) andalso is_number(B_18) andalso al_truthy(xae_fix61p(B_18))) of
                    true -> {values, (A_21 >= B_18), Ng2_21};
                    false -> {values, xae_b_fx_ge([A_21, B_18], Ng2_21), Ng2_21}
                end;
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        quote -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
            true -> {values, al_car(Args), Genv};
            false -> xae_raise("quote expects 1 arg")
        end;
        'let' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
            true -> xae_raise("Malformed let");
            false ->
                Bnds = al_car(Args),
                case ((is_list(Bnds) andalso Bnds =/= []) andalso al_null(al_cdr(Bnds)) andalso al_pairp(al_car(Bnds)) andalso is_atom(al_car(al_car(Bnds))) andalso al_pairp(al_cdr(al_car(Bnds))) andalso al_null(al_cdr(al_cdr(al_car(Bnds))))) of
                    true ->
                        B_19 = al_car(Bnds),
                        {values, V, Ng1_26} = xae_eval_nt_d(al_car(al_cdr(B_19)), Lenv, Genv, D),
                        xae_eval_seq_d(al_cdr(Args), [[al_car(B_19) | V] | Lenv], Ng1_26, D);
                    false ->
                        GSync = xae_sync_depth(Genv, D),
                        {values, Pairs, Ng1_27} = xae_eval_let_bnds_hd('let', Bnds, Lenv, GSync),
                        Nlenv = xae_bind_pairs(Pairs, Lenv),
                        xae_eval_seq_d(al_cdr(Args), Nlenv, xae_unsync_depth(Genv, GSync, Ng1_27), D)
                end
        end;
        'par-let' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
            true -> xae_raise("Malformed par-let");
            false ->
                GSync_1 = xae_sync_depth(Genv, D),
                {values, Pairs_1, Ng1_28} = xae_eval_let_bnds_hd('par-let', al_car(Args), Lenv, GSync_1),
                Nlenv_1 = xae_bind_pairs(Pairs_1, Lenv),
                xae_eval_seq_d(al_cdr(Args), Nlenv_1, xae_unsync_depth(Genv, GSync_1, Ng1_28), D)
        end;
        values -> {values, Vals, Ng1_29} = xae_eval_args_d(Args, Lenv, Genv, D),
        case (Vals =:= nil orelse Vals =:= []) of
            true -> {values, nil, Ng1_29};
            false -> case al_null(al_cdr(Vals)) of
                true -> {values, al_car(Vals), Ng1_29};
                false -> {values, [fun xae_mv_sentinel/0 | Vals], Ng1_29}
            end
        end;
        AlCase_2 when AlCase_2 =:= 'mv-let'; AlCase_2 =:= bind -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args))) orelse (not al_pairp(al_cdr(al_cdr(Args))))) of
            true -> xae_raise("mv-let requires vars, producer, and body");
            false ->
                Vars = begin
                    xae_reject_typed_binders(al_car(Args)),
                    xae_strip_param_types(al_car(Args), "mv-let", xae_genv_structs(Genv), #{})
                end,
                ProdE = al_car(al_cdr(Args)),
                Body = al_cdr(al_cdr(Args)),
                {values, Prod, Ng1_30} = xae_eval_nt_raw_d(ProdE, Lenv, Genv, D),
                Mvals = case al_truthy(xae_mvp(Prod)) of
                    true -> al_cdr(Prod);
                    false -> [Prod]
                end,
                Nlenv_2 = xae_bind_mv_vars(Vars, Mvals, Lenv),
                xae_eval_seq_d(Body, Nlenv_2, Ng1_30, D)
        end;
        progn -> xae_eval_seq_d(Args, Lenv, Genv, D);
        'with-arena' -> xae_eval_with_arena_d(Args, Lenv, Genv, D);
        'and' -> xae_eval_and_d(Args, Lenv, Genv, D);
        'or' -> xae_eval_or_d(Args, Lenv, Genv, D);
        'cond' -> xae_eval_cond_clauses_d(Args, Lenv, Genv, D);
        'case' -> case (not (is_list(Args) andalso Args =/= [])) of
            true -> xae_raise("case requires a key expression");
            false ->
                {values, Kv, Ng1_31} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                xae_eval_case_clauses_d(Kv, al_cdr(Args), Lenv, Ng1_31, D)
        end;
        lambda -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
            true -> xae_raise("lambda requires params and body");
            false ->
                _Tb = xae_reject_typed_binders(al_car(Args)),
                Pinfo = xae_parse_params_with_reqs(al_car(Args), "lambda", xae_genv_structs(Genv), #{}),
                Params = al_car(Pinfo),
                Preqs = al_cdr(Pinfo),
                Body_1 = al_cdr(Args),
                {values, xae_make_clo_cd(Params, Body_1, Lenv, Genv, "<lambda>", Preqs, nil, nil), Genv}
        end;
        'let*' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
            true -> xae_raise("let* requires bindings and body");
            false ->
                GSync_2 = xae_sync_depth(Genv, D),
                {values, Nlenv_3, Ng1_32} = xae_eval_letstar_bnds(al_car(Args), Lenv, GSync_2),
                xae_eval_seq_d(al_cdr(Args), Nlenv_3, xae_unsync_depth(Genv, GSync_2, Ng1_32), D)
        end;
        future -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
            true ->
                Fc = xae_genv_fcache(Genv),
                Fid = al_car(Fc),
                Ng = xae_genv_with_fcache(Genv, [al_wrap((Fid + 1)) | al_cdr(Fc)]),
                {values, xae_make_future_id(Fid, xae_make_clo(nil, [al_car(Args)], Lenv, Genv, "<future>")), Ng};
            false -> xae_raise("future expects 1 arg")
        end;
        quasiquote -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
            true ->
                GSync_3 = xae_sync_depth(Genv, D),
                {values, V_1, Ng1_33} = xae_eval_qq(al_car(Args), 0, Lenv, GSync_3),
                {values, V_1, xae_unsync_depth(Genv, GSync_3, Ng1_33)};
            false -> xae_raise("quasiquote expects 1 arg")
        end;
        unquote -> xae_raise("unquote (,) outside quasiquote");
        'unquote-splicing' -> xae_raise("unquote-splicing (,@) outside quasiquote");
        '->>' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_truthy(xae_proper_list_p(Args)))) of
            true -> xae_raise("Syntax error: ->> requires at least 1 argument");
            false -> case al_null(al_cdr(Args)) of
                true -> xae_eval_raw_d(al_car(Args), Lenv, Genv, D);
                false -> _Chk = xae_thread_validate_steps(al_cdr(Args)),
                {values, V0, Ng1_34} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                xae_eval_thread_steps_d(al_cdr(Args), V0, Lenv, Ng1_34, D)
            end
        end;
        AlCase_3 when AlCase_3 =:= defvar; AlCase_3 =:= setq; AlCase_3 =:= while -> xae_raise(("Pure error: Alien is strictly pure; " ++ al_str(Hd) ++ " is not supported"));
        'catch-return' -> GSync_4 = xae_sync_depth(Genv, D),
        {values, V_2, Ng1_35} = xae_eval_catch(Args, Lenv, GSync_4),
        {values, V_2, xae_unsync_depth(Genv, GSync_4, Ng1_35)};
        'return-val' -> GSync_5 = xae_sync_depth(Genv, D),
        {values, V_3, Ng1_36} = case (is_list(Args) andalso Args =/= []) of
            true -> xae_eval_raw(al_car(Args), Lenv, GSync_5);
            false -> {values, nil, GSync_5}
        end,
        case al_truthy(xae_genv_barrier(Ng1_36)) of
            true -> xae_raise("return-val outside catch-return");
            false -> throw({al_return, al_vec([fun xae_ret_sentinel/0, V_3, Ng1_36])})
        end;
        AlCase_4 when AlCase_4 =:= defun; AlCase_4 =:= 'defun-local'; AlCase_4 =:= def; AlCase_4 =:= 'def-' -> case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args))) orelse (not al_pairp(al_cdr(al_cdr(Args))))) of
            true -> xae_raise("defun requires name, params, and body");
            false ->
                Hinfo = xae_parse_fn_hdr(al_car(Args)),
                Fname = al_at(Hinfo, 0),
                Smap = xae_genv_structs(Genv),
                Tpset = case al_null(al_at(Hinfo, 1)) of
                    true -> al_map_get_or(Smap, '__all_tparams', #{});
                    false -> al_at(Hinfo, 2)
                end,
                Pinfo_1 = xae_parse_params_with_reqs(al_car(al_cdr(Args)), "defun", Smap, Tpset),
                Params_1 = al_car(Pinfo_1),
                Preqs_1 = al_cdr(Pinfo_1),
                After = al_cdr(al_cdr(Args)),
                HasRet = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->")),
                Rawret = case al_truthy(HasRet) of
                    true ->
                        case (al_pairp(al_cdr(After)) andalso al_pairp(al_cdr(al_cdr(After)))) of
                            true -> al_car(al_cdr(After));
                            false -> xae_raise("defun -> requires return type and body")
                        end;
                    false -> nil
                end,
                Rpair = case al_truthy(HasRet) of
                    true -> xae_split_ret_refinement(Rawret, Smap, Tpset);
                    false -> [nil]
                end,
                _Retchk = case al_truthy(HasRet) of
                    true -> xae_validate_and_expand_type(al_car(Rpair), Smap, Tpset);
                    false -> true
                end,
                Rpred = al_cdr(Rpair),
                After1 = case al_truthy(HasRet) of
                    true -> al_cdr(al_cdr(After));
                    false -> After
                end,
                Rem = xae_split_defun_cap(After1),
                Cinfo = xae_split_contracts_loop(Rem, nil, nil, nil),
                Reqs = (Preqs_1 ++ al_at(Cinfo, 0)),
                Ens0 = al_at(Cinfo, 1),
                Ens = case (Rpred =:= nil orelse Rpred =:= []) of
                    true -> Ens0;
                    false -> [Rpred | Ens0]
                end,
                Decs = al_at(Cinfo, 2),
                Body_2 = al_at(Cinfo, 3),
                _Bchk = xae_validate_exprs_types(Body_2, Smap, Tpset),
                _Qchk = xae_validate_exprs_types(Reqs, Smap, Tpset),
                _Echk = xae_validate_exprs_types(Ens, Smap, Tpset),
                _Dchk = xae_validate_exprs_types(Decs, Smap, Tpset),
                Clo = xae_make_clo_t(Params_1, Body_2, Lenv, Genv, al_str(Fname), Reqs, Ens, Decs, xae_opt_pts(xae_params_ptypes(al_car(al_cdr(Args)), Tpset, Smap)), case al_truthy(HasRet) of
    true -> xae_ret_marker(al_car(Rpair), Tpset, Smap);
    false -> nil
end),
                Ng_1 = xae_env_define_global(Fname, Clo, Genv),
                {values, Fname, Ng_1}
        end;
        export -> xae_check_sym_list(Args, "export"),
        {values, nil, Genv};
        AlCase_5 when AlCase_5 =:= defstruct; AlCase_5 =:= struct -> xae_eval_defstruct(Args, Genv);
        data -> xae_eval_data(Args, Genv);
        type -> xae_eval_type(Args, Genv);
        match -> case (not (is_list(Args) andalso Args =/= [])) of
            true -> xae_raise("match requires a scrutinee expression");
            false ->
                {values, Scrut, Ng1_37} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
                Cls = al_cdr(Args),
                IsAdt = xae_is_adt_match_p(Cls, xae_genv_structs(Ng1_37)),
                xae_validate_match_clauses(Cls, Ng1_37, IsAdt),
                xae_eval_match_clauses_d(Scrut, Cls, Lenv, Ng1_37, IsAdt, D)
        end;
        'recv-match' -> xae_eval_recv_match_d(Args, Lenv, Genv, D);
        module -> xae_raise("Module error: module must be at top level");
        import -> xae_raise("Module error: import must be at top level");
        '__xa_vec_lit' -> {values, al_apply(vec, Args), Genv};
        '__xa_b_xa-try' -> {values, ArgVals, Ng1_38} = xae_eval_args_d(Args, Lenv, Genv, D),
        xae_dispatch_builtin_d('xa-try', ArgVals, Ng1_38, D);
        '__xa_b_error' -> {values, ArgVals_1, Ng1_39} = xae_eval_args_d(Args, Lenv, Genv, D),
        xae_dispatch_builtin_d(error, ArgVals_1, Ng1_39, D);
        AlCase_6 when AlCase_6 =:= fxshl; AlCase_6 =:= fxshr -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso is_number(al_car(al_cdr(Args))) andalso (not al_truthy(xae_fix61p(al_car(al_cdr(Args)))))) of
            true -> xae_eval_raw_d([Hd, al_car(Args), al_mod(al_car(al_cdr(Args)), 64)], Lenv, Genv, D);
            false -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
        end;
        _ -> xae_eval_call_slow(Hd, Args, Lenv, Genv, D)
    end.

%% Short-circuiting logical conjunction threading unboxed depth `d` and preserving tail position on the final form.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_and_d(any(), any(), any(), integer()) -> any().
xae_eval_and_d(Args, Lenv, Genv, D) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, true, Genv};
        false -> case al_null(al_cdr(Args)) of
            true -> xae_eval_raw_d(al_car(Args), Lenv, Genv, D);
            false -> {values, V, Ng} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
            case (V =:= nil orelse V =:= []) of
                true -> {values, nil, Ng};
                false -> xae_eval_and_d(al_cdr(Args), Lenv, Ng, D)
            end
        end
    end.

%% Short-circuiting logical disjunction threading unboxed depth `d` and preserving tail position on the final form.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_or_d(any(), any(), any(), integer()) -> any().
xae_eval_or_d(Args, Lenv, Genv, D) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, nil, Genv};
        false -> case al_null(al_cdr(Args)) of
            true -> xae_eval_raw_d(al_car(Args), Lenv, Genv, D);
            false -> {values, V, Ng} = xae_eval_nt_d(al_car(Args), Lenv, Genv, D),
            case al_truthy(V) of
                true -> {values, V, Ng};
                false -> xae_eval_or_d(al_cdr(Args), Lenv, Ng, D)
            end
        end
    end.

%% Evaluates cond clauses sequentially with explicit unboxed depth `d` and tail-position body evaluation.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_cond_clauses_d(any(), any(), any(), integer()) -> any().
xae_eval_cond_clauses_d(Cls, Lenv, Genv, D) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, nil, Genv};
        false -> case (is_list(Cls) andalso Cls =/= []) of
            true -> Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_raise("Empty cond clause");
                false ->
                    Tst = al_car(Cl),
                    Body = al_cdr(Cl),
                    case al_truthy(xae_cond_default_p(Tst, Lenv, Genv)) of
                        true ->
                            case (Body =:= nil orelse Body =:= []) of
                                true -> {values, true, Genv};
                                false -> xae_eval_seq_d(Body, Lenv, Genv, D)
                            end;
                        false ->
                            {values, Cv, Ng} = xae_eval_nt_d(Tst, Lenv, Genv, D),
                            case al_truthy(Cv) of
                                true ->
                                    case (Body =:= nil orelse Body =:= []) of
                                        true -> {values, Cv, Ng};
                                        false -> xae_eval_seq_d(Body, Lenv, Ng, D)
                                    end;
                                false -> xae_eval_cond_clauses_d(al_cdr(Cls), Lenv, Ng, D)
                            end
                    end
            end;
            false -> xae_raise("Malformed cond clauses")
        end
    end.

%% Dispatches case clauses in order with explicit unboxed depth `d` and tail-position body evaluation.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_case_clauses_d(any(), any(), any(), any(), integer()) -> any().
xae_eval_case_clauses_d(Key, Cls, Lenv, Genv, D) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, nil, Genv};
        false -> case (is_list(Cls) andalso Cls =/= []) of
            true -> Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_raise("Empty or malformed case clause");
                false ->
                    Chd = al_car(Cl),
                    Cbody = al_cdr(Cl),
                    Hit = case ((Chd =:= 'else') orelse (Chd =:= true)) of
                        true -> true;
                        false -> case al_truthy(xae_case_float_key_p(Chd)) of
                            true -> xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
                            false -> case (is_list(Chd) andalso Chd =/= []) of
                                true -> xae_case_match_list(Key, xae_case_check_datums(Chd));
                                false -> case (Chd =:= nil orelse Chd =:= []) of
                                    true -> nil;
                                    false -> (Key =:= Chd)
                                end
                            end
                        end
                    end,
                    case al_truthy(Hit) of
                        true ->
                            case (Cbody =:= nil orelse Cbody =:= []) of
                                true -> {values, nil, Genv};
                                false -> xae_eval_seq_d(Cbody, Lenv, Genv, D)
                            end;
                        false -> xae_eval_case_clauses_d(Key, al_cdr(Cls), Lenv, Genv, D)
                    end
            end;
            false -> xae_raise("Malformed case clauses")
        end
    end.

%% Dispatches all Alien special forms and falls back to symbol lookup plus tail-call application.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_special(Hd, Args, Lenv, Genv) ->
    xae_eval_special_d(Hd, Args, Lenv, Genv, xae_genv_depth(Genv)).

%% Evaluates quasiquoted vector elements at nesting depth, handling ,@ splicing at depth 0.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_qq_vec_loop(V, I, N, Depth, Lenv, Genv, Acc) ->
    case (I >= N) of
        true -> {values, al_apply(vec, lists:reverse(Acc)), Genv};
        false ->
            El = al_at(V, I),
            case ((Depth =:= 0) andalso (is_list(El) andalso El =/= []) andalso (al_car(El) =:= 'unquote-splicing')) of
                true ->
                    case (not (al_pairp(al_cdr(El)) andalso al_null(al_cdr(al_cdr(El))))) of
                        true -> xae_raise("Malformed unquote-splicing: expects 1 argument");
                        false ->
                            {values, Sp, Ng1} = xae_eval_nt(al_car(al_cdr(El)), Lenv, Genv),
                            xae_check_proper_list(Sp, "unquote-splicing"),
                            xae_eval_qq_vec_loop(V, al_wrap((I + 1)), N, Depth, Lenv, Ng1, (lists:reverse(Sp) ++ Acc))
                    end;
                false ->
                    {values, Ev, Ng1_1} = xae_eval_qq(El, Depth, Lenv, Genv),
                    xae_eval_qq_vec_loop(V, al_wrap((I + 1)), N, Depth, Lenv, Ng1_1, [Ev | Acc])
            end
    end.

%% Evaluates quasiquote templates tracking nesting depth for nested `, ,, and ,@ forms and vector literals.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_qq(Form, Depth, Lenv, Genv) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xae_eval_qq_vec_loop(Form, 0, al_len(Form), Depth, Lenv, Genv, nil);
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> {values, Form, Genv};
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case ((Depth =:= 0) andalso (Hd =:= '__xa_vec_lit')) of
                true -> {values, Els, Ng} = xae_eval_qq(Tl, 0, Lenv, Genv),
                xae_check_proper_list(Els, "quasiquote vector"),
                {values, al_apply(vec, Els), Ng};
                false -> case (Hd =:= unquote) of
                    true -> case (not ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)))) of
                        true -> xae_raise("Malformed unquote: expects 1 argument");
                        false -> case (Depth =:= 0) of
                            true -> xae_eval_nt(al_car(Tl), Lenv, Genv);
                            false -> {values, V, Ng_1} = xae_eval_qq(al_car(Tl), al_wrap((Depth - 1)), Lenv, Genv),
                            {values, [unquote, V], Ng_1}
                        end
                    end;
                    false -> case (Hd =:= 'unquote-splicing') of
                        true -> case (not ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)))) of
                            true -> xae_raise("Malformed unquote-splicing: expects 1 argument");
                            false -> case (Depth =:= 0) of
                                true -> xae_raise("unquote-splicing (,@) only valid inside list quasiquote");
                                false -> {values, V_1, Ng_2} = xae_eval_qq(al_car(Tl), al_wrap((Depth - 1)), Lenv, Genv),
                                {values, ['unquote-splicing', V_1], Ng_2}
                            end
                        end;
                        false -> case (Hd =:= quasiquote) of
                            true -> case (not ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)))) of
                                true -> xae_raise("Malformed quasiquote: expects 1 argument");
                                false ->
                                    {values, V_2, Ng_3} = xae_eval_qq(al_car(Tl), al_wrap((Depth + 1)), Lenv, Genv),
                                    {values, [quasiquote, V_2], Ng_3}
                            end;
                            false -> case ((Depth =:= 0) andalso (is_list(Hd) andalso Hd =/= []) andalso (al_car(Hd) =:= 'unquote-splicing')) of
                                true -> case (not (al_pairp(al_cdr(Hd)) andalso al_null(al_cdr(al_cdr(Hd))))) of
                                    true -> xae_raise("Malformed unquote-splicing: expects 1 argument");
                                    false ->
                                        {values, Sp, Ng1} = xae_eval_nt(al_car(al_cdr(Hd)), Lenv, Genv),
                                        xae_check_proper_list(Sp, "unquote-splicing"),
                                        {values, Rest, Ng2} = xae_eval_qq(Tl, 0, Lenv, Ng1),
                                        {values, (Sp ++ Rest), Ng2}
                                end;
                                false -> {values, A, Ng1_1} = xae_eval_qq(Hd, Depth, Lenv, Genv),
                                {values, D, Ng2_1} = xae_eval_qq(Tl, Depth, Lenv, Ng1_1),
                                {values, [A | D], Ng2_1}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Returns true iff a value is nil or a nil-terminated pair chain.
xae_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Rejects special forms and reserved keywords as ->> thread-last step heads for compiler parity.
xae_thread_bad_head_p(Hn) ->
    ((Hn =:= "quote") orelse (Hn =:= "quasiquote") orelse (Hn =:= "unquote") orelse (Hn =:= "unquote-splicing") orelse (Hn =:= "defmacro") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "if") orelse (Hn =:= "cond") orelse (Hn =:= "case") orelse (Hn =:= "match") orelse (Hn =:= "recv-match") orelse (Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind") orelse (Hn =:= "lambda") orelse (Hn =:= "progn") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type") orelse (Hn =:= "module") orelse (Hn =:= "import") orelse (Hn =:= "export") orelse (Hn =:= "setq") orelse (Hn =:= "defvar") orelse (Hn =:= "while") orelse (Hn =:= "with-arena") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values") orelse (Hn =:= "future") orelse (Hn =:= "map") orelse (Hn =:= "->>")).

%% Validates that a single ->> pipeline step is a callable symbol or proper list with an allowed head.
xae_thread_validate_step(Step) ->
    case is_atom(Step) of
        true -> case ((Step =:= nil orelse Step =:= []) orelse al_truthy(xae_thread_bad_head_p(string:lowercase(al_str(Step))))) of
            true -> xae_raise(("Invalid ->> step: " ++ xae_format_sexp(Step)));
            false -> true
        end;
        false -> case ((is_list(Step) andalso Step =/= []) andalso al_truthy(xae_proper_list_p(Step))) of
            true -> Shd = al_car(Step),
            case ((is_list(Shd) andalso Shd =/= []) orelse (is_atom(Shd) andalso (not al_truthy(xae_thread_bad_head_p(string:lowercase(al_str(Shd))))))) of
                true -> true;
                false -> xae_raise(("Invalid ->> step: " ++ xae_format_sexp(Step)))
            end;
            false -> xae_raise(("Invalid ->> step: " ++ xae_format_sexp(Step)))
        end
    end.

%% Validates every step in a ->> pipeline before evaluating its seed expression.
xae_thread_validate_steps(Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> true;
        false ->
            xae_thread_validate_step(al_car(Steps)),
            xae_thread_validate_steps(al_cdr(Steps))
    end.

%% Rewrites one ->> step by appending the quoted prior result as its final argument.
xae_thread_build_step(Step, Val) ->
    _Chk = xae_thread_validate_step(Step),
    Qval = [quote, Val],
    case is_atom(Step) of
        true -> [Step, Qval];
        false -> (Step ++ [Qval])
    end.

%% Evaluates a ->> pipeline step-by-step with explicit unboxed depth `d`, preserving tail position on the final step.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_thread_steps_d(any(), any(), any(), any(), integer()) -> any().
xae_eval_thread_steps_d(Steps, Val, Lenv, Genv, D) ->
    case al_null(al_cdr(Steps)) of
        true -> xae_eval_raw_d(xae_thread_build_step(al_car(Steps), Val), Lenv, Genv, D);
        false ->
            {values, Nv, Ng1} = xae_eval_nt_d(xae_thread_build_step(al_car(Steps), Val), Lenv, Genv, D),
            xae_eval_thread_steps_d(al_cdr(Steps), Nv, Lenv, Ng1, D)
    end.

%% Evaluates a ->> pipeline step-by-step while preserving tail position for the final step.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_thread_steps(Steps, Val, Lenv, Genv) ->
    xae_eval_thread_steps_d(Steps, Val, Lenv, Genv, xae_genv_depth(Genv)).

%% Core tail-position expression evaluator threading unboxed depth `d` without per-subexpression genv copies.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_eval_raw_d(any(), any(), any(), integer()) -> any().
xae_eval_raw_d(Expr, Lenv, Genv, D) ->
    case is_atom(Expr) of
        true -> {values, xae_env_lookup(Expr, Lenv, Genv), Genv};
        false -> case (not (is_list(Expr) andalso Expr =/= [])) of
            true -> {values, Expr, Genv};
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case is_atom(Hd) of
                true -> xae_eval_special_d(Hd, Args, Lenv, Genv, D);
                false ->
                    {values, Fn, Ng1} = xae_eval_nt_d(Hd, Lenv, Genv, D),
                    {values, ArgVals, Ng2} = xae_eval_args_d(Args, Lenv, Ng1, D),
                    xae_apply_tail_d(Fn, ArgVals, Ng2, D)
            end
        end
    end.

%% Core tail-position expression evaluator returning raw values (including multi-value envelopes) and updated genv.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_raw(Expr, Lenv, Genv) ->
    xae_eval_raw_d(Expr, Lenv, Genv, xae_genv_depth(Genv)).

%% Top-level single-value expression evaluator in an empty lexical environment.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval(Expr, Genv) ->
    xae_eval_nt(Expr, nil, Genv).

%% Wraps a generated builtin argument expression in the matching xae-expect-* runtime type guard.
xae_bmac_wrap_arg(Expr, Kind, Bname) ->
    case Kind of
        any -> Expr;
        str -> ['xae-expect-str', Expr, Bname];
        int -> ['xae-expect-int', Expr, Bname];
        idx -> ['xae-expect-idx', Expr, Bname];
        vec -> ['xae-expect-vec', Expr, Bname];
        map -> ['xae-expect-map', Expr, Bname];
        pid -> ['xae-expect-pid', Expr, Bname];
        slice -> ['xae-expect-slice', Expr, Bname];
        f64 -> ['xae-expect-f64', Expr, Bname];
        f64num -> ['xae-expect-f64num', Expr, Bname];
        'f64num-f64' -> [f64, ['xae-expect-f64num', Expr, Bname]];
        f64vec -> ['xae-expect-f64vec', Expr, Bname];
        i64vec -> ['xae-expect-i64vec', Expr, Bname];
        f32vec -> ['xae-expect-f32vec', Expr, Bname];
        i32vec -> ['xae-expect-i32vec', Expr, Bname];
        u8vec -> ['xae-expect-u8vec', Expr, Bname];
        i32 -> ['xae-expect-i32', Expr, Bname];
        u8 -> ['xae-expect-u8', Expr, Bname];
        pvec -> ['xae-expect-pvec', Expr, Bname];
        _ -> error(("Unknown xae-def-b arg kind: " ++ al_str(Kind)))
    end.

%% Builds a 0-to-3-arg builtin handler def with arity checking, argument guards, and optional capability annotation.
xae_bmac_build(Fname, Bname, Caps, Op, Kinds, Asym, Gsym) ->
    Body = case (Kinds =:= nil orelse Kinds =:= []) of
        true -> [['xae-arity0', Asym, Bname], [Op]];
        false -> case al_null(al_cdr(Kinds)) of
            true -> [[Op, xae_bmac_wrap_arg(['xae-arity1', Asym, Bname], al_car(Kinds), Bname)]];
            false -> case al_null(al_cdr(al_cdr(Kinds))) of
                true -> [['xae-arity2', Asym, Bname], [Op, xae_bmac_wrap_arg([car, Asym], al_car(Kinds), Bname), xae_bmac_wrap_arg([cadr, Asym], al_car(al_cdr(Kinds)), Bname)]];
                false -> case al_null(al_cdr(al_cdr(al_cdr(Kinds)))) of
                    true -> [['xae-arity3', Asym, Bname], [Op, xae_bmac_wrap_arg([car, Asym], al_car(Kinds), Bname), xae_bmac_wrap_arg([cadr, Asym], al_car(al_cdr(Kinds)), Bname), xae_bmac_wrap_arg([nth, 2, Asym], al_nth(2, Kinds), Bname)]];
                    false -> error(("Unsupported xae-def-b arity for " ++ Bname))
                end
            end
        end
    end,
    case (Caps =:= nil orelse Caps =:= []) of
        true -> [def | [Fname | [[Asym, Gsym] | Body]]];
        false -> [def | [Fname | [[Asym, Gsym] | [Caps | Body]]]]
    end.

%% Defines a pure 0-to-3-arg builtin handler delegating to a native Alien primitive after arity/type checks.
% @macro
xae_def_b(Fname, Bname, Op, Kinds) ->
    xae_bmac_build(Fname, Bname, nil, Op, Kinds, 'a#', 'g#').

%% Defines a capability-annotated 0-to-3-arg builtin handler delegating to a native Alien primitive.
% @macro
xae_def_b_cap(Fname, Bname, Caps, Op, Kinds) ->
    xae_bmac_build(Fname, Bname, Caps, Op, Kinds, 'a#', 'g#').

%% Defines a 2-arg indexed-read builtin supporting negative indexing and caller-specific out-of-bounds errors.
% @macro
xae_def_b_ref(Fname, Bname, Ckind, Ikind, LenFn, RefFn) ->
    Asym = 'a#',
    Gsym = 'g#',
    CExpr = xae_bmac_wrap_arg([car, Asym], Ckind, Bname),
    IExpr = xae_bmac_wrap_arg([cadr, Asym], Ikind, Bname),
    IsPvec = (Bname =:= "pvec-ref"),
    OobExpr = case al_truthy(IsPvec) of
        true -> ['xae-raise-nonl', "pvec-ref: index out of bounds"];
        false -> ['xae-raise', "Index out of bounds"]
    end,
    [def, Fname, [Asym, Gsym], ['xae-arity2', Asym, Bname], ['let*', [['v#', CExpr], ['idx#', IExpr], ['n#', [LenFn, 'v#']], ['ridx#', ['if', ['<', 'idx#', 0], ['+', 'idx#', 'n#'], 'idx#']]], ['if', ['or', ['<', 'ridx#', 0], ['>=', 'ridx#', 'n#']], OobExpr, [RefFn, 'v#', 'ridx#']]]].

%% Defines a 3-arg indexed-write builtin supporting negative indexing and caller-specific out-of-bounds errors.
% @macro
xae_def_b_set(Fname, Bname, Ckind, Vkind, LenFn, SetFn) ->
    Asym = 'a#',
    Gsym = 'g#',
    CExpr = xae_bmac_wrap_arg([car, Asym], Ckind, Bname),
    IExpr = ['xae-expect-int', [cadr, Asym], Bname],
    VExpr = xae_bmac_wrap_arg([nth, 2, Asym], Vkind, Bname),
    IsPvec = (Bname =:= "pvec-set"),
    OobExpr = case al_truthy(IsPvec) of
        true -> ['xae-raise-nonl', "pvec-set: index out of bounds"];
        false -> ['xae-raise', "Index out of bounds"]
    end,
    [def, Fname, [Asym, Gsym], ['xae-arity3', Asym, Bname], ['let*', [['v#', CExpr], ['idx#', IExpr], ['val#', VExpr], ['n#', [LenFn, 'v#']], ['ridx#', ['if', ['<', 'idx#', 0], ['+', 'idx#', 'n#'], 'idx#']]], ['if', ['or', ['<', 'ridx#', 0], ['>=', 'ridx#', 'n#']], OobExpr, [SetFn, 'v#', 'ridx#', 'val#']]]].

%% Defines a binary typed-vector builtin that checks equal vector lengths before delegating to the native op.
% @macro
xae_def_b_veclen2(Fname, Bname, Vkind, LenFn, Op) ->
    Asym = 'a#',
    Gsym = 'g#',
    AExpr = xae_bmac_wrap_arg([car, Asym], Vkind, Bname),
    BExpr = xae_bmac_wrap_arg([cadr, Asym], Vkind, Bname),
    Mm = case ((Bname =:= "f32-vec-add") orelse (Bname =:= "i32-vec-add")) of
        true -> (Bname ++ " length mismatch");
        false -> "Index out of bounds"
    end,
    [def, Fname, [Asym, Gsym], ['xae-arity2', Asym, Bname], ['let', [['x#', AExpr], ['y#', BExpr]], ['if', ['not', ['fx=', [LenFn, 'x#'], [LenFn, 'y#']]], ['xae-raise', Mm], [Op, 'x#', 'y#']]]].

%% Defines a fixed-width binary byte-buffer reader checking offset + width bounds against string length.
% @macro
xae_def_b_bytes_at(Fname, Bname, Width, Op) ->
    [def, Fname, ['a#', 'g#'], ['xae-arity2', 'a#', Bname], ['let*', [['s#', ['xae-expect-str', [car, 'a#'], Bname]], ['off#', [cadr, 'a#']], ['n#', [len, 's#']]], ['if', ['or', ['not', ['and', [numberp, 'off#'], ['xae-fix61p', 'off#']]], ['<', 'off#', 0], ['>', ['+', 'off#', Width], 'n#']], ['xae-raise', "Index out of bounds"], [Op, 's#', 'off#']]]].

%% Implements nil-tolerant car matching compiled runtime semantics (nil -> nil, non-pair -> error).
xae_safe_car(X, Who) ->
    case (X =:= nil orelse X =:= []) of
        true -> nil;
        false -> case (is_list(X) andalso X =/= []) of
            true -> al_car(X);
            false -> xae_raise("Expected pair")
        end
    end.

%% Implements nil-tolerant cdr matching compiled runtime semantics (nil -> nil, non-pair -> error).
xae_safe_cdr(X, Who) ->
    case (X =:= nil orelse X =:= []) of
        true -> nil;
        false -> case (is_list(X) andalso X =/= []) of
            true -> al_cdr(X);
            false -> xae_raise("Expected pair")
        end
    end.

%% Builtin handler for car with nil-tolerance and non-pair error parity.
xae_b_car(Args, Genv) ->
    xae_safe_car(xae_arity1(Args, "car"), "car").

%% Builtin handler for cdr with nil-tolerance and non-pair error parity.
xae_b_cdr(Args, Genv) ->
    xae_safe_cdr(xae_arity1(Args, "cdr"), "cdr").

%% Builtin handler for cadr composing nil-tolerant cdr then car.
xae_b_cadr(Args, Genv) ->
    xae_safe_car(xae_safe_cdr(xae_arity1(Args, "cadr"), "cadr"), "cadr").

%% Builtin handler for cddr composing two nil-tolerant cdr steps.
xae_b_cddr(Args, Genv) ->
    xae_safe_cdr(xae_safe_cdr(xae_arity1(Args, "cddr"), "cddr"), "cddr").

%% Builtin handler for caar composing two nil-tolerant car steps.
xae_b_caar(Args, Genv) ->
    xae_safe_car(xae_safe_car(xae_arity1(Args, "caar"), "caar"), "caar").

%% Builtin handler for cdar composing nil-tolerant car then cdr.
xae_b_cdar(Args, Genv) ->
    xae_safe_cdr(xae_safe_car(xae_arity1(Args, "cdar"), "cdar"), "cdar").

%% Builtin handler for list returning its evaluated argument list directly.
xae_b_list(Args, Genv) ->
    Args.

%% Builtin handler for functionp that excludes interpreted futures from matching as functions.
xae_b_functionp(Args, Genv) ->
    V = xae_arity1(Args, "functionp"),
    case al_truthy(functionp(V)) of true -> (not al_truthy(xae_futurep(V))); false -> nil end.

%% Validates that all non-final arguments to append are proper lists.
xae_append_check_prefix(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> true;
        false ->
            xae_check_proper_list(al_car(Xs), "append"),
            xae_append_check_prefix(al_cdr(Xs))
    end.

%% Checks prefix arguments for >1030-arg append calls with compiled-runtime type error parity.
xae_append_chk_long_rev(Rxs) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> true;
        false ->
            A = al_car(Rxs),
            case ((A =:= nil orelse A =:= []) orelse (is_list(A) andalso A =/= [])) of
                true -> xae_append_chk_long_rev(al_cdr(Rxs));
                false -> xae_raise(("append expects lists, got " ++ xae_type_name(A)))
            end
    end.

%% Builtin handler for append matching compiled non-list tolerance for <=1030 args and strict checks above.
xae_b_append(Args, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case al_truthy(xae_len_gt_p(Args, 1030)) of
            true -> xae_append_chk_long_rev(al_cdr(lists:reverse(Args))),
            al_apply(append, Args);
            false -> al_apply(append, Args)
        end
    end.

%% Walks a list up to index idx, tolerating non-list tails by returning nil for out-of-range positions.
xae_nth_walk(Idx, Cur) ->
    case ((Idx =< 0) orelse (not (is_list(Cur) andalso Cur =/= []))) of
        true ->
            case ((Idx == 0) andalso (is_list(Cur) andalso Cur =/= [])) of
                true -> al_car(Cur);
                false -> nil
            end;
        false -> xae_nth_walk((Idx - 1), al_cdr(Cur))
    end.

%% Builtin handler for nth rejecting BigInt indices and returning nil for negative or out-of-bounds indices.
xae_b_nth(Args, Genv) ->
    xae_arity2(Args, "nth"),
    Idx = xae_expect_idx(al_car(Args), "nth"),
    Lst = al_car(al_cdr(Args)),
    case (Idx < 0) of
        true -> nil;
        false -> xae_nth_walk(Idx, Lst)
    end.

%% Builtin handler for polymorphic sequence indexing across vectors, strings (with negative index), and lists.
xae_b_elt(Args, Genv) ->
    xae_arity2(Args, "elt"),
    Seq = al_car(Args),
    Idx = xae_expect_idx(al_car(al_cdr(Args)), "elt"),
    case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
        true -> xae_b_vec_ref(Args, Genv);
        false -> case is_list(Seq) of
            true -> N = al_len(Seq),
            Ridx = case (Idx < 0) of
                true -> (Idx + N);
                false -> Idx
            end,
            case ((Ridx < 0) orelse (Ridx >= N)) of
                true -> xae_raise("Index out of bounds");
                false -> string_ref(Seq, Ridx)
            end;
            false -> case (Idx < 0) of
                true -> nil;
                false -> xae_nth_walk(Idx, Seq)
            end
        end
    end.

%% Validates that a value is an f64 float, raising a descriptive type error otherwise.
xae_expect_f64(V, Name) ->
    case is_float(V) of
        true -> V;
        false -> xae_raise(("expected an f64 value, got " ++ xae_type_name(V)))
    end.

%% Accumulates variadic integer addition while type-checking each operand.
xae_add_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_add_loop(al_cdr(Xs), (Acc + xae_expect_int(al_car(Xs), "+")))
    end.

%% Accumulates variadic f64 addition after binary float dispatch.
xae_f64_add_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_f64_add_loop(al_cdr(Xs), (Acc + xae_expect_f64(al_car(Xs), "+")))
    end.

%% Builtin handler for + supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 addition.
xae_b_add(Args, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> 0;
        false -> case al_null(al_cdr(Args)) of
            true -> xae_expect_int(al_car(Args), "+");
            false -> case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
                true -> xae_f64_add_loop(al_cdr(al_cdr(Args)), (al_car(Args) + al_car(al_cdr(Args))));
                false -> xae_add_loop(Args, 0)
            end
        end
    end.

%% Accumulates variadic integer subtraction while type-checking each operand.
xae_sub_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_sub_loop(al_cdr(Xs), (Acc - xae_expect_int(al_car(Xs), "-")))
    end.

%% Accumulates variadic f64 subtraction after binary float dispatch.
xae_f64_sub_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_f64_sub_loop(al_cdr(Xs), (Acc - xae_expect_f64(al_car(Xs), "-")))
    end.

%% Builtin handler for - supporting unary integer negation and variadic integer or f64 subtraction.
xae_b_sub(Args, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xae_raise("Arity mismatch");
        false ->
            A0 = al_car(Args),
            case al_null(al_cdr(Args)) of
                true -> (0 - xae_expect_int(A0, "-"));
                false -> case (is_float(A0) andalso is_float(al_car(al_cdr(Args)))) of
                    true -> xae_f64_sub_loop(al_cdr(al_cdr(Args)), (A0 - al_car(al_cdr(Args))));
                    false -> xae_sub_loop(al_cdr(Args), xae_expect_int(A0, "-"))
                end
            end
    end.

%% Accumulates variadic integer multiplication while type-checking each operand.
xae_mul_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_mul_loop(al_cdr(Xs), (Acc * xae_expect_int(al_car(Xs), "*")))
    end.

%% Accumulates variadic f64 multiplication after binary float dispatch.
xae_f64_mul_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_f64_mul_loop(al_cdr(Xs), (Acc * xae_expect_f64(al_car(Xs), "*")))
    end.

%% Builtin handler for * supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 products.
xae_b_mul(Args, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> 1;
        false -> case al_null(al_cdr(Args)) of
            true -> xae_expect_int(al_car(Args), "*");
            false -> case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
                true -> xae_f64_mul_loop(al_cdr(al_cdr(Args)), (al_car(Args) * al_car(al_cdr(Args))));
                false -> xae_mul_loop(Args, 1)
            end
        end
    end.

%% Builtin handler for / dispatching f64 division vs exact integer division with zero-divisor error.
xae_b_div(Args, Genv) ->
    xae_arity2(Args, "/"),
    case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
        true -> (al_car(Args) / al_car(al_cdr(Args)));
        false ->
            A = xae_expect_int(al_car(Args), "/"),
            B = xae_expect_int(al_car(al_cdr(Args)), "/"),
            case (B == 0) of
                true -> xae_raise("Division by zero");
                false -> al_div(A, B)
            end
    end.

%% Builtin handler for mod enforcing integer operands and raising Division by zero on 0 divisor.
xae_b_mod(Args, Genv) ->
    xae_arity2(Args, "mod"),
    A = xae_expect_int(al_car(Args), "mod"),
    B = xae_expect_int(al_car(al_cdr(Args)), "mod"),
    case (B == 0) of
        true -> xae_raise("Division by zero");
        false -> al_mod(A, B)
    end.

%% Builtin handler for < dispatching f64 comparison when both operands are f64, else integer comparison.
xae_b_lt(Args, Genv) ->
    xae_arity2(Args, "<"),
    case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
        true -> (al_car(Args) < al_car(al_cdr(Args)));
        false -> (xae_expect_int(al_car(Args), "<") < xae_expect_int(al_car(al_cdr(Args)), "<"))
    end.

%% Builtin handler for > dispatching f64 comparison when both operands are f64, else integer comparison.
xae_b_gt(Args, Genv) ->
    xae_arity2(Args, ">"),
    case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
        true -> (al_car(Args) > al_car(al_cdr(Args)));
        false -> (xae_expect_int(al_car(Args), ">") > xae_expect_int(al_car(al_cdr(Args)), ">"))
    end.

%% Builtin handler for = dispatching IEEE f64= when both operands are f64, else integer equality.
xae_b_num_eq(Args, Genv) ->
    xae_arity2(Args, "="),
    case (is_float(al_car(Args)) andalso is_float(al_car(al_cdr(Args)))) of
        true -> (al_car(Args) == al_car(al_cdr(Args)));
        false -> (xae_expect_int(al_car(Args), "=") == xae_expect_int(al_car(al_cdr(Args)), "="))
    end.

%% Builtin handler for string-append using compiler-parity >1030-arg diagnostics and bytes-concat.
xae_b_string_append(Args, Genv) ->
    case al_truthy(xae_len_gt_p(Args, 1030)) of
        true -> xae_check_str_list_long(Args);
        false -> xae_check_str_list(Args, "string-append")
    end,
    bytes_concat(Args).

%% Builtin handler for symbol-to-string mapping nil to "nil" and rejecting non-symbols with Runtime type error.
xae_b_symbol_to_string(Args, Genv) ->
    X = xae_arity1(Args, "symbol-to-string"),
    case (X =:= nil orelse X =:= []) of
        true -> "nil";
        false -> case is_atom(X) of
            true -> al_str(X);
            false -> xae_raise("Runtime type error")
        end
    end.

%% Builtin handler for string-eq-at returning nil for negative or BigInt offsets instead of trapping.
xae_b_string_eq_at(Args, Genv) ->
    xae_arity3(Args, "string-eq-at"),
    S = xae_expect_str(al_car(Args), "string-eq-at"),
    Off = xae_expect_int(al_car(al_cdr(Args)), "string-eq-at"),
    Pat = xae_expect_str(al_nth(2, Args), "string-eq-at"),
    case ((Off < 0) orelse (not al_truthy(xae_fix61p(Off)))) of
        true -> nil;
        false -> string_eq_at(S, Off, Pat)
    end.

%% Builtin handler for string-find rejecting BigInt start indices and clamping negative starts to 0.
xae_b_string_find(Args, Genv) ->
    xae_arity3(Args, "string-find"),
    S = xae_expect_str(al_car(Args), "string-find"),
    Pat = xae_expect_str(al_car(al_cdr(Args)), "string-find"),
    St = xae_expect_idx(al_nth(2, Args), "string-find"),
    Rst = case (St < 0) of
        true -> 0;
        false -> St
    end,
    string_find(S, Pat, Rst).

%% Validates a proper list of strings for string-join and bytes-concat with compiler-parity errors.
xae_check_join_list(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case is_list(al_car(Xs)) of
                true -> xae_check_join_list(al_cdr(Xs));
                false -> xae_raise("Expected string")
            end;
            false -> xae_raise("Expected pair")
        end
    end.

%% Builtin handler for string-join checking separator and string-list types before delegating natively.
xae_b_string_join(Args, Genv) ->
    xae_arity2(Args, "string-join"),
    Xs = al_car(Args),
    Sep = al_car(al_cdr(Args)),
    case (not is_list(Sep)) of
        true -> xae_raise("Expected string");
        false ->
            xae_check_join_list(Xs),
            string_join(Xs, Sep)
    end.

%% Builtin handler for funcall enforcing >=1 argument and tail-applying the target callable.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_funcall(Args, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xae_raise_arity_min("funcall", 1, 0);
        false -> xae_apply_tail(al_car(Args), al_cdr(Args), Genv)
    end.

%% Builtin handler for apply flattening prefix args with the final list under the 1030-arg limit.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_apply(Args, Genv) ->
    case ((Args =:= nil orelse Args =:= []) orelse al_null(al_cdr(Args))) of
        true -> xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(Args, 0));
        false -> xae_apply_tail(al_car(Args), xae_flatten_apply_args(al_car(Args), al_cdr(Args), nil, 0), Genv)
    end.

%% Builtin handler for read-file verifying file existence via sys-stat before reading bytes.
% !caps: !fs-ro
xae_b_read_file(Args, Genv) ->
    P = xae_expect_str(xae_arity1(Args, "read-file"), "read-file"),
    case al_null(sys_stat(P)) of
        true -> xae_raise(("read-file failed: " ++ P));
        false -> read_file(P)
    end.

%% Builtin handler for parse-lisp wrapping reader errors via xae-raise-nonl for compiled xa-try parity.
xae_b_parse_lisp(Args, Genv) ->
    Src = xae_expect_str(xae_arity1(Args, "parse-lisp"), "parse-lisp"),
    Res = try
        [fun xae_ok_sentinel/0 | xae_parse_lisp(Src)]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> al_cdr(Res);
        false -> xae_raise_nonl(xae_err_text(al_cdr(Res)))
    end.

%% Builtin handler for pure try-parse-lisp returning #(ok forms) or #(err msg) without !try.
xae_b_try_parse_lisp(Args, Genv) ->
    Src = xae_expect_str(xae_arity1(Args, "try-parse-lisp"), "try-parse-lisp"),
    Res = try
        [fun xae_ok_sentinel/0 | xae_parse_lisp(Src)]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> al_vec([ok, al_cdr(Res)]);
        false -> al_vec([err, xae_err_text(al_cdr(Res))])
    end.

%% Private stdlib twin of `try-parse-lisp` (reserved by the compiler; lib/result.aln's parse-lisp-result calls it).
xae_b_xa_std_parse_lisp_try(Args, Genv) ->
    xae_b_try_parse_lisp(Args, Genv).

%% Formats print/print-err/error arguments space-separated (strings unquoted) and tracks the last value.
xae_fmt_print_items(Args, Acc, Last) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [string_join(lists:reverse(Acc), " ") | Last];
        false ->
            X = al_car(Args),
            S = case is_list(X) of
                true -> X;
                false -> xae_format_sexp(X)
            end,
            xae_fmt_print_items(al_cdr(Args), [S | Acc], X)
    end.

%% Builtin handler for print writing space-separated formatted args to stdout and returning the last value.
% !caps: !io
xae_b_print(Args, Genv) ->
    Res = xae_fmt_print_items(Args, nil, nil),
    print(al_car(Res)),
    al_cdr(Res).

%% Builtin handler for print-err writing space-separated formatted args to stderr and returning the last value.
% !caps: !io
xae_b_print_err(Args, Genv) ->
    Res = xae_fmt_print_items(Args, nil, nil),
    print_err(al_car(Res)),
    al_cdr(Res).

%% Builtin handler for user (error ...) raising a no-trailing-newline error matching compiled runtime output.
xae_b_error(Args, Genv) ->
    Res = xae_fmt_print_items(Args, nil, nil),
    xae_raise_nonl(al_car(Res)).

%% Builtin handler for vec constructing an immutable vector from arbitrary evaluated arguments.
xae_b_vec(Args, Genv) ->
    al_apply(vec, Args).

%% Builtin handler for bytes-concat validating a proper list of byte strings before concatenating.
xae_b_bytes_concat(Args, Genv) ->
    Xs = xae_arity1(Args, "bytes-concat"),
    xae_check_join_list(Xs),
    bytes_concat(Xs).

%% Builtin handler for bytes-patch-u32 checking 4-byte bounds and masking BigInt values mod 2^32.
xae_b_bytes_patch_u32(Args, Genv) ->
    xae_arity3(Args, "bytes-patch-u32"),
    S = xae_expect_str(al_car(Args), "bytes-patch-u32"),
    Off = xae_expect_int(al_car(al_cdr(Args)), "bytes-patch-u32"),
    U32 = xae_expect_int(al_nth(2, Args), "bytes-patch-u32"),
    N = al_len(S),
    case ((Off < 0) orelse ((Off + 4) > N)) of
        true -> xae_raise("Index out of bounds");
        false ->
            bytes_patch_u32(S, Off, case al_truthy(xae_fix61p(U32)) of
    true -> U32;
    false -> al_mod(U32, 4294967296)
end)
    end.

%% Builtin handler for fx- supporting both unary negation and binary 61-bit fixnum subtraction.
xae_b_fx_sub(Args, Genv) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
        true -> al_wrap((-(xae_expect_idx(al_car(Args), "fx-"))));
        false -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args)))) of
            true -> al_wrap((xae_expect_idx(al_car(Args), "fx-") - xae_expect_idx(al_car(al_cdr(Args)), "fx-")));
            false -> xae_raise("Arity mismatch")
        end
    end.

%% Builtin handler for fx/ enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
xae_b_fx_div(Args, Genv) ->
    xae_arity2(Args, "fx/"),
    A = xae_expect_idx(al_car(Args), "fx/"),
    B = xae_expect_idx(al_car(al_cdr(Args)), "fx/"),
    case (B =:= 0) of
        true -> xae_raise("Division by zero");
        false -> al_wrap(al_div(A, B))
    end.

%% Builtin handler for fxmod enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
xae_b_fx_mod(Args, Genv) ->
    xae_arity2(Args, "fxmod"),
    A = xae_expect_idx(al_car(Args), "fxmod"),
    B = xae_expect_idx(al_car(al_cdr(Args)), "fxmod"),
    case (B =:= 0) of
        true -> xae_raise("Division by zero");
        false -> al_mod(A, B)
    end.

%% Builtin handler for spawn snapshotting callable and genv to launch a real OS-thread actor running xae-actor-entry.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_spawn(Args, Genv) ->
    xae_arity2(Args, "spawn"),
    Fn = al_car(Args),
    AList = al_car(al_cdr(Args)),
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> xae_raise("Not callable");
        false ->
            xae_check_proper_list(AList, "spawn"),
            xae_check_pure(AList, "spawn"),
            FnSnap = xae_snap_fn(Fn),
            GenvSnap = xae_snap_genv(Genv),
            spawn(fun() -> xae_actor_entry(FnSnap, AList, GenvSnap, self()) end)
    end.

%% Builtin handler for make-pid validating unsigned 32-bit node and local actor ids before constructing a pid.
% !caps: !net
xae_b_make_pid(Args, Genv) ->
    xae_arity2(Args, "make-pid"),
    Nid = al_car(Args),
    Lid = al_car(al_cdr(Args)),
    case ((not is_number(Nid)) orelse (not is_number(Lid)) orelse (Nid < 0) orelse (Lid < 0) orelse (Nid > 4294967295) orelse (Lid > 4294967295)) of
        true -> xae_raise("make-pid expects node and local ids in 0..4294967295");
        false -> make_pid(Nid, Lid)
    end.

%% Builtin handler for send enforcing pure payload immutability and connected-peer checks for remote nodes.
% !caps: !actors
xae_b_send(Args, Genv) ->
    xae_arity2(Args, "send"),
    Pid = xae_expect_pid(al_car(Args), "send"),
    Msg = al_car(al_cdr(Args)),
    xae_check_pure(Msg, "send"),
    case (not al_truthy(xae_genv_is_child(Genv))) of
        true ->
            Tnid = xae_pid_node_id(Pid),
            Lnid = xae_pid_node_id(self()),
            case ((not (Tnid == Lnid)) andalso (not maps:is_key(Tnid, xae_genv_peers(Genv)))) of
                true -> xae_raise(("send: remote node " ++ al_str(Tnid) ++ " is not connected"));
                false -> nil
            end;
        false -> nil
    end,
    (Pid ! Msg).

%% Builtin handler for recv pulling from the selective-receive stash or blocking on the actor mailbox.
% !caps: !actors
xae_b_recv(Args, Genv) ->
    xae_arity0(Args, "recv"),
    xae_recv_loop(Genv).

%% Builtin handler for recv-timeout rejecting BigInt timeouts and draining the stash before waiting.
% !caps: !actors
xae_b_recv_timeout(Args, Genv) ->
    Ms = xae_expect_int(xae_arity1(Args, "recv-timeout"), "recv-timeout"),
    case al_truthy(xae_fix61p(Ms)) of
        true -> xae_recv_timeout_loop(Ms, Genv);
        false -> xae_raise("Expected integer")
    end.

%% Security: the interpreter delegates to the host runtime's node-listen / node-connect, so it speaks the identical
%% authenticated transport: 127.0.0.1-only bind (opt-in ALIEN_NODE_BIND), mandatory env ALIEN_NODE_COOKIE (>= 16 bytes)
%% and the mutual HMAC-SHA256 challenge-response handshake (the cookie never crosses the wire) before any frame
%% (see src/xa_rt_actors.aln, rt_nsec_*); sha256 / hmac-sha256 are the same host builtins.
% !caps: !net
xae_b_node_listen(Args, Genv) ->
    xae_arity2(Args, "node-listen"),
    Nid = xae_expect_int(al_car(Args), "node-listen"),
    Port = xae_expect_int(al_car(al_cdr(Args)), "node-listen"),
    case ((Nid < 0) orelse (Port < 0) orelse (Port > 65535)) of
        true -> xae_raise("node-listen expects valid node-id and port 0..65535");
        false ->
            R = node_listen(Nid, Port),
            {values, R, xae_genv_with_node(Genv, Nid)}
    end.

%% Builtin handler for node-connect validating peer id/port, opening authenticated TCP link, and recording peer in genv.
% !caps: !net
xae_b_node_connect(Args, Genv) ->
    xae_arity3(Args, "node-connect"),
    Peer = xae_expect_int(al_car(Args), "node-connect"),
    Host = xae_expect_str(al_car(al_cdr(Args)), "node-connect"),
    Port = xae_expect_int(al_nth(2, Args), "node-connect"),
    case ((Peer < 0) orelse (Port =< 0) orelse (Port > 65535)) of
        true -> xae_raise("node-connect expects valid peer-node-id and port 1..65535");
        false ->
            R = node_connect(Peer, Host, Port),
            {values, R, xae_genv_with_peers(Genv, al_put(xae_genv_peers(Genv), Peer, true))}
    end.

%% Checks whether an ASCII byte code is a valid leading identifier character (A-Z, a-z, _).
xae_mod_alpha_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Checks whether an ASCII byte code is valid inside a module/alias segment (alphanumeric, _, -).
xae_mod_rest_p(C) ->
    case xae_mod_alpha_p(C) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((C >= 48) andalso (C =< 57)) orelse (C =:= 45)) end.

%% Scans remaining bytes of a module alias segment to ensure all match xae-mod-rest-p.
xae_mod_valid_seg_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xae_mod_rest_p(al_at(S, I))) of
            true -> xae_mod_valid_seg_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Validates a single 1..64 char module alias identifier starting with an ASCII letter or underscore.
xae_mod_valid_seg_p(S) ->
    case is_list(S) of true -> case (al_len(S) >= 1) of true -> case (al_len(S) =< 64) of true -> case al_truthy(xae_mod_alpha_p(al_at(S, 0))) of true -> xae_mod_valid_seg_loop(S, 1, al_len(S)); false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Validates dot-separated module path segments (at most 8 segments, each starting with alpha/_).
xae_mod_valid_name_loop(S, I, N, Dotstart, SegCnt) ->
    case (I >= N) of
        true -> ((I > Dotstart) andalso (SegCnt =< 8));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case ((I =:= Dotstart) orelse (SegCnt >= 8)) of
                    true -> nil;
                    false -> xae_mod_valid_name_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_wrap((SegCnt + 1)))
                end;
                false -> case (I =:= Dotstart) of
                    true -> case al_truthy(xae_mod_alpha_p(C)) of
                        true -> xae_mod_valid_name_loop(S, al_wrap((I + 1)), N, Dotstart, SegCnt);
                        false -> nil
                    end;
                    false -> case al_truthy(xae_mod_rest_p(C)) of
                        true -> xae_mod_valid_name_loop(S, al_wrap((I + 1)), N, Dotstart, SegCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Validates a dotted module name (1..64 bytes, 1..8 valid segments) for AOT module parity.
xae_mod_valid_name_p(S) ->
    case is_list(S) of true -> case (al_len(S) >= 1) of true -> case (al_len(S) =< 64) of true -> xae_mod_valid_name_loop(S, 0, al_len(S), 0, 1); false -> nil end; false -> nil end; false -> nil end.

%% Finds the byte index of the rightmost '/' in a string, or -1 if unqualified.
% -spec xae_mod_last_slash(string(), integer(), integer()) -> integer().
xae_mod_last_slash(S, I, Last) ->
    case (I >= al_len(S)) of
        true -> Last;
        false ->
            xae_mod_last_slash(S, al_wrap((I + 1)), case (al_at(S, I) =:= 47) of
    true -> I;
    false -> Last
end)
    end.

%% Fast-path check testing whether a top-level form list contains any module or import declarations.
% -spec xae_mod_has_forms_p(list(any())) -> boolean().
xae_mod_has_forms_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "module") orelse (Hn =:= "import")) of
                        true -> true;
                        false -> xae_mod_has_forms_p(al_cdr(Forms))
                    end;
                false -> xae_mod_has_forms_p(al_cdr(Forms))
            end
    end.

%% Validates a module-local identifier symbol, rejecting any '/' character and returning lowercase text.
% -spec xae_mod_check_no_slash_sym(any(), string()) -> string().
xae_mod_check_no_slash_sym(Sym, What) ->
    case (not is_atom(Sym)) of
        true -> xae_raise(("Module error: expected identifier for " ++ What));
        false ->
            S = al_str(Sym),
            case (string_find(S, "/", 0) >= 0) of
                true -> xae_raise(("Module error: identifier cannot contain '/': " ++ S));
                false -> string:lowercase(S)
            end
    end.

%% Registers generated struct field accessors (S-f) and updaters (S-with-f) in a module's local def table.
% -spec xae_mod_add_struct_defs(string(), any(), xae_str_set()) -> xae_str_set().
xae_mod_add_struct_defs(Nstr, Fields, Defmap) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Defmap;
        false -> case (not (is_list(Fields) andalso Fields =/= [])) of
            true -> xae_raise(("Module error: invalid field list in struct " ++ Nstr));
            false -> F0 = al_car(Fields),
            Fsym = case (is_list(F0) andalso F0 =/= []) of
                true -> al_car(F0);
                false -> F0
            end,
            Fnm = string:lowercase(al_str(Fsym)),
            D1 = al_put(Defmap, (Nstr ++ "-" ++ Fnm), true),
            D2 = al_put(D1, (Nstr ++ "-with-" ++ Fnm), true),
            xae_mod_add_struct_defs(Nstr, al_cdr(Fields), D2)
        end
    end.

%% Registers generated ADT variant field accessors (V-f) in a module's local def table.
% -spec xae_mod_add_data_var_defs(string(), any(), xae_str_set()) -> xae_str_set().
xae_mod_add_data_var_defs(Vname, Fspecs, Defmap) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> Defmap;
        false -> case (not (is_list(Fspecs) andalso Fspecs =/= [])) of
            true -> xae_raise(("Module error: invalid field list in variant " ++ Vname));
            false -> F0 = al_car(Fspecs),
            Fsym = case (is_list(F0) andalso F0 =/= []) of
                true -> al_car(F0);
                false -> F0
            end,
            Fnm = string:lowercase(al_str(Fsym)),
            xae_mod_add_data_var_defs(Vname, al_cdr(Fspecs), al_put(Defmap, (Vname ++ "-" ++ Fnm), true))
        end
    end.

%% Registers ADT variant constructors, predicates, accessors, and nullary/ctor tags for a module's data decl.
% -spec xae_mod_add_data_vars(string(), any(), xae_str_set(), #{string() => atom()}) -> {xae_str_set(), #{string() => atom()}}.
xae_mod_add_data_vars(Tname, Vars, Defmap, Adtset) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [Defmap | Adtset];
        false -> case (not (is_list(Vars) andalso Vars =/= [])) of
            true -> xae_raise(("Module error: invalid variant list in data type " ++ Tname));
            false -> V = al_car(Vars),
            Vsym = case is_atom(V) of
                true -> V;
                false -> case (is_list(V) andalso V =/= []) of
                    true -> al_car(V);
                    false -> nil
                end
            end,
            Vn = xae_mod_check_no_slash_sym(Vsym, ("variant of " ++ Tname)),
            Fspecs = case is_atom(V) of
                true -> nil;
                false -> al_cdr(V)
            end,
            _Chk = case al_truthy(xae_proper_list_p(Fspecs)) of
                true -> true;
                false -> xae_raise(("Module error: invalid field list in variant " ++ Vn ++ " of " ++ Tname))
            end,
            D1 = al_put(al_put(Defmap, Vn, true), (Vn ++ "-p"), true),
            D2 = xae_mod_add_data_var_defs(Vn, Fspecs, D1),
            A1 = al_put(Adtset, Vn, case (Fspecs =:= nil orelse Fspecs =:= []) of
    true -> nullary;
    false -> ctor
end),
            xae_mod_add_data_vars(Tname, al_cdr(Vars), D2, A1)
        end
    end.

%% Collects validated lowercase symbol names from an (export ...) form inside a module body.
% -spec xae_mod_add_exports_loop(list(any()), string(), xae_str_list()) -> xae_str_list().
xae_mod_add_exports_loop(Syms, Mname, Exps) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Exps;
        false ->
            Nm = xae_mod_check_no_slash_sym(al_car(Syms), ("export in module " ++ Mname)),
            xae_mod_add_exports_loop(al_cdr(Syms), Mname, [Nm | Exps])
    end.

%% Module-pass heuristic distinguishing a typed struct field (f T) from an untyped field name list.
% -spec xae_mod_field_texpr_p(any(), xae_str_set(), xae_str_int_map()) -> boolean().
xae_mod_field_texpr_p(Texpr, Tpset, Typmap) ->
    case al_truthy(xae_known_type_sym_p(Texpr)) of
        true -> true;
        false -> case al_truthy(xae_sym_bang_p(Texpr)) of
            true -> xae_check_bang_type(Texpr),
            true;
            false -> case is_atom(Texpr) of
                true -> Low = string:lowercase(al_str(Texpr)),
                ((string_find(Low, "/", 0) >= 0) orelse maps:is_key(Low, Tpset) orelse maps:is_key(Low, Typmap));
                false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso (xae_proper_list_len_loop(Texpr, 0) >= 0) andalso is_atom(al_car(Texpr))) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end.

%% Normalizes parenthesized vs flat struct field lists during module definition scanning.
xae_mod_raw_struct_fields(R2, Tpset, Typmap) ->
    case (R2 =:= nil orelse R2 =:= []) of
        true -> nil;
        false -> case (al_null(al_cdr(R2)) andalso (al_null(al_car(R2)) orelse al_pairp(al_car(R2)))) of
            true -> F0 = al_car(R2),
            case (F0 =:= nil orelse F0 =:= []) of
                true -> nil;
                false -> case (is_atom(al_car(F0)) andalso al_pairp(al_cdr(F0)) andalso al_null(al_cdr(al_cdr(F0))) andalso al_truthy(xae_mod_field_texpr_p(al_car(al_cdr(F0)), Tpset, Typmap))) of
                    true -> [F0];
                    false -> F0
                end
            end;
            false -> R2
        end
    end.

%% Scans a module body to collect exports, local definitions, type arities, and ADT constructors, rejecting nested modules/defvar.
xae_mod_scan_body(Body, Mname, Exps, Defmap, Typmap, Adtset) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> al_vec([lists:reverse(Exps), Defmap, Typmap, Adtset]);
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "module") of
                        true -> xae_raise("Module error: nested modules are not allowed");
                        false -> case (Hn =:= "export") of
                            true -> case (xae_proper_list_len_loop(F, 0) < 0) of
                                true -> xae_raise(("Module error: invalid export form in module " ++ Mname));
                                false -> xae_mod_scan_body(al_cdr(Body), Mname, xae_mod_add_exports_loop(al_cdr(F), Mname, Exps), Defmap, Typmap, Adtset)
                            end;
                            false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                                true -> case (not al_pairp(al_cdr(F))) of
                                    true -> xae_raise(("Module error: malformed definition in module " ++ Mname));
                                    false ->
                                        Hinfo = xae_parse_fn_hdr(al_car(al_cdr(F))),
                                        Nm = xae_mod_check_no_slash_sym(al_at(Hinfo, 0), (Hn ++ " in module " ++ Mname)),
                                        xae_mod_scan_body(al_cdr(Body), Mname, Exps, al_put(Defmap, Nm, true), Typmap, Adtset)
                                end;
                                false -> case (Hn =:= "defmacro") of
                                    true -> case (not al_pairp(al_cdr(F))) of
                                        true -> xae_raise(("Module error: malformed definition in module " ++ Mname));
                                        false ->
                                            Nm_1 = xae_mod_check_no_slash_sym(al_car(al_cdr(F)), (Hn ++ " in module " ++ Mname)),
                                            xae_mod_scan_body(al_cdr(Body), Mname, Exps, al_put(Defmap, Nm_1, true), Typmap, Adtset)
                                    end;
                                    false -> case (Hn =:= "type") of
                                        true -> case (not (xae_proper_list_len_loop(F, 0) =:= 3)) of
                                            true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
                                            false ->
                                                Hinfo_1 = xae_parse_type_alias_hdr(al_car(al_cdr(F))),
                                                Aname = al_at(Hinfo_1, 0),
                                                Ntparams = al_at(Hinfo_1, 1),
                                                _Chk = case (string_find(Aname, "/", 0) >= 0) of
                                                    true -> xae_raise(("Module error: type alias name cannot contain '/': " ++ Aname));
                                                    false -> true
                                                end,
                                                xae_mod_scan_body(al_cdr(Body), Mname, Exps, al_put(Defmap, Aname, true), al_put(Typmap, Aname, Ntparams), Adtset)
                                        end;
                                        false -> case (Hn =:= "defvar") of
                                            true -> xae_raise("Pure error: Alien is strictly pure; defvar is not supported");
                                            false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                                true -> case ((not al_pairp(al_cdr(F))) orelse (not al_truthy(xae_proper_list_p(F)))) of
                                                    true -> xae_raise(("Module error: invalid struct in module " ++ Mname));
                                                    false ->
                                                        Hinfo_2 = xae_parse_type_hdr(al_car(al_cdr(F)), "Struct error"),
                                                        Sname = al_at(Hinfo_2, 0),
                                                        Ntparams_1 = al_at(Hinfo_2, 1),
                                                        _Chk_1 = case (string_find(Sname, "/", 0) >= 0) of
                                                            true -> xae_raise(("Module error: struct name cannot contain '/': " ++ Sname));
                                                            false -> true
                                                        end,
                                                        Tpset = xae_tparam_set(al_at(Hinfo_2, 2), #{}),
                                                        Fields = xae_mod_raw_struct_fields(al_cdr(al_cdr(F)), Tpset, Typmap),
                                                        _Fchk = case al_truthy(xae_proper_list_p(Fields)) of
                                                            true -> true;
                                                            false -> xae_raise(("Module error: invalid struct fields in module " ++ Mname))
                                                        end,
                                                        D0 = al_put(al_put(al_put(Defmap, Sname, true), ("make-" ++ Sname), true), (Sname ++ "-p"), true),
                                                        D1 = xae_mod_add_struct_defs(Sname, Fields, D0),
                                                        xae_mod_scan_body(al_cdr(Body), Mname, Exps, D1, al_put(Typmap, Sname, Ntparams_1), Adtset)
                                                end;
                                                false -> case (Hn =:= "data") of
                                                    true -> case ((not al_pairp(al_cdr(F))) orelse (not al_truthy(xae_proper_list_p(F)))) of
                                                        true -> xae_raise(("Module error: invalid data type in module " ++ Mname));
                                                        false ->
                                                            Hinfo_3 = xae_parse_type_hdr(al_car(al_cdr(F)), "Data error"),
                                                            Tname = al_at(Hinfo_3, 0),
                                                            Ntparams_2 = al_at(Hinfo_3, 1),
                                                            _Chk_2 = case (string_find(Tname, "/", 0) >= 0) of
                                                                true -> xae_raise(("Module error: data name cannot contain '/': " ++ Tname));
                                                                false -> true
                                                            end,
                                                            D0_1 = al_put(al_put(Defmap, Tname, true), (Tname ++ "-p"), true),
                                                            Res = xae_mod_add_data_vars(Tname, al_cdr(al_cdr(F)), D0_1, Adtset),
                                                            xae_mod_scan_body(al_cdr(Body), Mname, Exps, al_car(Res), al_put(Typmap, Tname, Ntparams_2), al_cdr(Res))
                                                    end;
                                                    false -> xae_mod_scan_body(al_cdr(Body), Mname, Exps, Defmap, Typmap, Adtset)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end;
                false -> xae_mod_scan_body(al_cdr(Body), Mname, Exps, Defmap, Typmap, Adtset)
            end
    end.

%% Verifies every symbol named in (export ...) is actually defined in the module and builds the export map.
% -spec xae_mod_verify_exports(xae_str_list(), xae_str_set(), string(), xae_str_set()) -> xae_str_set().
xae_mod_verify_exports(Exps, Defmap, Mname, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Acc;
        false ->
            E = al_car(Exps),
            case (not maps:is_key(E, Defmap)) of
                true -> xae_raise(("Module error: exported symbol " ++ E ++ " is not defined in module " ++ Mname));
                false -> xae_mod_verify_exports(al_cdr(Exps), Defmap, Mname, al_put(Acc, E, true))
            end
    end.

%% Collects lowercase names of all defmacro definitions inside a module body for import conflict checks.
% -spec xae_mod_macro_names(any(), xae_str_set()) -> xae_str_set().
xae_mod_macro_names(Body, Acc) ->
    case (not (is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (string:lowercase(al_str(al_car(F))) =:= "defmacro") andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                true -> xae_mod_macro_names(al_cdr(Body), al_put(Acc, string:lowercase(al_str(al_car(al_cdr(F)))), true));
                false -> xae_mod_macro_names(al_cdr(Body), Acc)
            end
    end.

%% First pass over a program indexing all modules and top-level definitions/types/ADTs before rewriting.
xae_mod_collect_loop(Forms, Modmap, Topdefs, Toptypes, Topadt) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_vec([Modmap, Topdefs, Toptypes, Topadt]);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "module") of
                        true -> case ((xae_proper_list_len_loop(F, 0) < 0) orelse (not al_pairp(al_cdr(F))) orelse (not is_atom(al_car(al_cdr(F))))) of
                            true -> xae_raise("Module error: expected (module name ...)");
                            false ->
                                Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                                case (not al_truthy(xae_mod_valid_name_p(Mname))) of
                                    true -> xae_raise(("Module error: invalid module name " ++ al_str(al_car(al_cdr(F)))));
                                    false -> case maps:is_key(Mname, Modmap) of
                                        true -> xae_raise(("Module error: duplicate module " ++ Mname));
                                        false -> Sc = xae_mod_scan_body(al_cdr(al_cdr(F)), Mname, nil, #{}, #{}, #{}),
                                        Expmap = xae_mod_verify_exports(al_at(Sc, 0), al_at(Sc, 1), Mname, #{}),
                                        Mrec = al_vec([Expmap, al_at(Sc, 1), al_at(Sc, 2), al_at(Sc, 3), xae_mod_macro_names(al_cdr(al_cdr(F)), #{})]),
                                        xae_mod_collect_loop(al_cdr(Forms), al_put(Modmap, Mname, Mrec), Topdefs, Toptypes, Topadt)
                                    end
                                end
                        end;
                        false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                            true -> case al_pairp(al_cdr(F)) of
                                true ->
                                    Hinfo = xae_parse_fn_hdr(al_car(al_cdr(F))),
                                    Nm = xae_mod_check_no_slash_sym(al_at(Hinfo, 0), Hn),
                                    xae_mod_collect_loop(al_cdr(Forms), Modmap, al_put(Topdefs, Nm, true), Toptypes, Topadt);
                                false -> xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, Toptypes, Topadt)
                            end;
                            false -> case (Hn =:= "defmacro") of
                                true -> case al_pairp(al_cdr(F)) of
                                    true ->
                                        Nm_1 = xae_mod_check_no_slash_sym(al_car(al_cdr(F)), Hn),
                                        xae_mod_collect_loop(al_cdr(Forms), Modmap, al_put(Topdefs, Nm_1, true), Toptypes, Topadt);
                                    false -> xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, Toptypes, Topadt)
                                end;
                                false -> case (Hn =:= "type") of
                                    true -> case (not (xae_proper_list_len_loop(F, 0) =:= 3)) of
                                        true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
                                        false ->
                                            Hinfo_1 = xae_parse_type_alias_hdr(al_car(al_cdr(F))),
                                            Aname = al_at(Hinfo_1, 0),
                                            Ntparams = al_at(Hinfo_1, 1),
                                            _Chk = case (string_find(Aname, "/", 0) >= 0) of
                                                true -> xae_raise(("Module error: identifier cannot contain '/': " ++ Aname));
                                                false -> true
                                            end,
                                            xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, al_put(Toptypes, Aname, Ntparams), Topadt)
                                    end;
                                    false -> case (Hn =:= "defvar") of
                                        true -> xae_raise("Pure error: Alien is strictly pure; defvar is not supported");
                                        false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                            true -> case ((not al_pairp(al_cdr(F))) orelse (not al_truthy(xae_proper_list_p(F)))) of
                                                true -> xae_raise("Struct error: invalid struct form");
                                                false ->
                                                    Hinfo_2 = xae_parse_type_hdr(al_car(al_cdr(F)), "Struct error"),
                                                    Sname = al_at(Hinfo_2, 0),
                                                    Ntparams_1 = al_at(Hinfo_2, 1),
                                                    _Chk_1 = case (string_find(Sname, "/", 0) >= 0) of
                                                        true -> xae_raise(("Module error: identifier cannot contain '/': " ++ Sname));
                                                        false -> true
                                                    end,
                                                    xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, al_put(Toptypes, Sname, Ntparams_1), Topadt)
                                            end;
                                            false -> case (Hn =:= "data") of
                                                true -> case ((not al_pairp(al_cdr(F))) orelse (not al_truthy(xae_proper_list_p(F)))) of
                                                    true -> xae_raise("Data error: invalid data form");
                                                    false ->
                                                        Hinfo_3 = xae_parse_type_hdr(al_car(al_cdr(F)), "Data error"),
                                                        Tname = al_at(Hinfo_3, 0),
                                                        Ntparams_2 = al_at(Hinfo_3, 1),
                                                        _Chk_2 = case (string_find(Tname, "/", 0) >= 0) of
                                                            true -> xae_raise(("Module error: identifier cannot contain '/': " ++ Tname));
                                                            false -> true
                                                        end,
                                                        Res = xae_mod_add_data_vars(Tname, al_cdr(al_cdr(F)), Topdefs, Topadt),
                                                        xae_mod_collect_loop(al_cdr(Forms), Modmap, al_car(Res), al_put(Toptypes, Tname, Ntparams_2), al_cdr(Res))
                                                end;
                                                false -> xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, Toptypes, Topadt)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end;
                false -> xae_mod_collect_loop(al_cdr(Forms), Modmap, Topdefs, Toptypes, Topadt)
            end
    end.

%% Validates every symbol in an import's :only (...) list against the target module's exports.
% -spec xae_mod_parse_only_list(list(any()), string(), xae_str_set(), xae_str_set()) -> xae_str_set().
xae_mod_parse_only_list(Syms, Tname, Expmap, Onlyset) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Onlyset;
        false ->
            S = xae_mod_check_no_slash_sym(al_car(Syms), (":only import of " ++ Tname)),
            case (not maps:is_key(S, Expmap)) of
                true -> xae_raise(("Module error: symbol " ++ S ++ " is not exported by module " ++ Tname));
                false -> xae_mod_parse_only_list(al_cdr(Syms), Tname, Expmap, al_put(Onlyset, S, true))
            end
    end.

%% Parses optional :as alias and :only (...) modifiers on an (import ...) form, rejecting duplicates or unknown keys.
xae_mod_parse_imp_opts(Opts, Tname, Expmap, Alias, Onlyset, Hasonly) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> al_vec([Alias, Onlyset, Hasonly]);
        false ->
            Kw = al_car(Opts),
            case (not is_atom(Kw)) of
                true -> xae_raise(("Module error: invalid import option in import of " ++ Tname));
                false ->
                    Ks = string:lowercase(al_str(Kw)),
                    case (Ks =:= ":as") of
                        true -> case (not (Alias =:= nil orelse Alias =:= [])) of
                            true -> xae_raise(("Module error: duplicate :as option in import of " ++ Tname));
                            false -> case ((not al_pairp(al_cdr(Opts))) orelse (not is_atom(al_car(al_cdr(Opts))))) of
                                true -> xae_raise(("Module error: invalid :as option in import of " ++ Tname));
                                false -> Al = string:lowercase(al_str(al_car(al_cdr(Opts)))),
                                case (not al_truthy(xae_mod_valid_seg_p(Al))) of
                                    true -> xae_raise(("Module error: invalid import alias " ++ al_str(al_car(al_cdr(Opts)))));
                                    false -> xae_mod_parse_imp_opts(al_cdr(al_cdr(Opts)), Tname, Expmap, Al, Onlyset, Hasonly)
                                end
                            end
                        end;
                        false -> case (Ks =:= ":only") of
                            true -> case (al_truthy(Hasonly) orelse (not al_pairp(al_cdr(Opts))) orelse (xae_proper_list_len_loop(al_car(al_cdr(Opts)), 0) < 0)) of
                                true -> xae_raise(("Module error: invalid :only option in import of " ++ Tname));
                                false ->
                                    Os = xae_mod_parse_only_list(al_car(al_cdr(Opts)), Tname, Expmap, #{}),
                                    xae_mod_parse_imp_opts(al_cdr(al_cdr(Opts)), Tname, Expmap, Alias, Os, true)
                            end;
                            false -> xae_raise(("Module error: unknown import option " ++ Ks))
                        end
                    end
            end
    end.

%% Binds unqualified imported names while rejecting conflicts with local defs, top-level macros, or other imports.
% -spec xae_mod_bind_unqual_keys(xae_str_list(), string(), any(), xae_str_set(), #{string() => xae_str_pair()}, xae_str_set()) -> #{string() => xae_str_pair()}.
xae_mod_bind_unqual_keys(Keys, Tname, Curmod, Localdefs, Unqual, Macset) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Unqual;
        false ->
            K = al_car(Keys),
            case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso maps:is_key(K, Localdefs)) of
                true -> xae_raise(("Module error: ambiguous import of " ++ K ++ " conflicts with local definition in " ++ Curmod));
                false ->
                    Prev = maps:get(K, Unqual, nil),
                    Nq = (Tname ++ "/" ++ K),
                    case ((Curmod =:= nil orelse Curmod =:= []) andalso maps:is_key(K, Localdefs) andalso maps:is_key(K, Macset)) of
                        true -> xae_raise(("Module error: local definition of " ++ K ++ " conflicts with imported macro " ++ Nq));
                        false -> nil
                    end,
                    case ((not (Prev =:= nil orelse Prev =:= [])) andalso (not (al_cdr(Prev) =:= Nq))) of
                        true -> xae_raise(("Module error: ambiguous unqualified import of " ++ K ++ " from " ++ al_car(Prev) ++ " and " ++ Tname));
                        false -> xae_mod_bind_unqual_keys(al_cdr(Keys), Tname, Curmod, Localdefs, al_put(Unqual, K, [Tname | Nq]), Macset)
                    end
            end
    end.

%% Validates an (import ...) declaration against modmap and updates unqualified bindings and alias tables.
xae_mod_process_import(Impform, Curmod, Localdefs, Unqual, Aliases, Modmap) ->
    case ((xae_proper_list_len_loop(Impform, 0) < 0) orelse (not al_pairp(al_cdr(Impform))) orelse (not is_atom(al_car(al_cdr(Impform))))) of
        true -> xae_raise("Module error: invalid import declaration");
        false ->
            Tname = string:lowercase(al_str(al_car(al_cdr(Impform)))),
            case (not al_truthy(xae_mod_valid_name_p(Tname))) of
                true -> xae_raise(("Module error: invalid module name " ++ al_str(al_car(al_cdr(Impform)))));
                false -> case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso (Tname =:= Curmod)) of
                    true -> xae_raise(("Module error: module cannot import itself: " ++ Curmod));
                    false -> Mrec = maps:get(Tname, Modmap, nil),
                    case (Mrec =:= nil orelse Mrec =:= []) of
                        true -> xae_raise(("Module error: unknown module " ++ Tname));
                        false ->
                            Expmap = al_at(Mrec, 0),
                            Opts = xae_mod_parse_imp_opts(al_cdr(al_cdr(Impform)), Tname, Expmap, nil, #{}, nil),
                            Alias = al_at(Opts, 0),
                            Onlyset = al_at(Opts, 1),
                            Hasonly = al_at(Opts, 2),
                            Allowed = case al_truthy(Hasonly) of
                                true -> Onlyset;
                                false -> Expmap
                            end,
                            Qallowed = case (Alias =:= nil orelse Alias =:= []) of
                                true -> Expmap;
                                false -> Allowed
                            end,
                            Apfx = case (Alias =:= nil orelse Alias =:= []) of
                                true -> Tname;
                                false -> Alias
                            end,
                            Aprev = maps:get(Apfx, Aliases, nil),
                            case ((not (Aprev =:= nil orelse Aprev =:= [])) andalso (not (al_at(Aprev, 0) =:= Tname))) of
                                true -> xae_raise(("Module error: duplicate import alias " ++ Apfx));
                                false ->
                                    Naliases = al_put(Aliases, Apfx, al_vec([Tname, Qallowed, Expmap])),
                                    case (Alias =:= nil orelse Alias =:= []) of
                                        true ->
                                            Nunqual = xae_mod_bind_unqual_keys(maps:keys(Allowed), Tname, Curmod, Localdefs, Unqual, al_at(Mrec, 4)),
                                            [Nunqual | Naliases];
                                        false -> [Unqual | Naliases]
                                    end
                            end
                    end
                end
            end
    end.

%% Checks whether a symbol is both exported and declared as a struct/data type by a given module.
% -spec xae_mod_is_exported_type_p(string(), string(), #{string() => list()}) -> boolean().
xae_mod_is_exported_type_p(Tmod, Nm, Modmap) ->
    Mrec = maps:get(Tmod, Modmap, nil),
    case (Mrec =:= nil orelse Mrec =:= []) of
        true -> nil;
        false -> (maps:is_key(Nm, al_at(Mrec, 0)) andalso maps:is_key(Nm, al_at(Mrec, 2)))
    end.

%% Checks whether an unqualified name resolves to a local or imported nullary ADT variant constructor.
xae_mod_is_adt_ctor_p(Nm, Unqual, Env) ->
    Curmod = al_at(Env, 0),
    Adtset = al_at(Env, 3),
    Modmap = al_at(Env, 6),
    case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso (maps:get(Nm, Adtset, nil) =:= nullary)) of
        true -> true;
        false ->
            Uhit = maps:get(Nm, Unqual, nil),
            case (Uhit =:= nil orelse Uhit =:= []) of
                true -> nil;
                false ->
                    Mrec = maps:get(al_car(Uhit), Modmap, nil),
                    case (Mrec =:= nil orelse Mrec =:= []) of
                        true -> nil;
                        false -> (maps:is_key(Nm, al_at(Mrec, 0)) andalso (maps:get(Nm, al_at(Mrec, 3), nil) =:= nullary))
                    end
            end
    end.

%% Qualifies a free symbol reference using lexical shadowing, alias/module lookup, and export visibility rules.
xae_mod_rw_sym(S, Lex, Istype, Env) ->
    case (not is_atom(S)) of
        true -> S;
        false ->
            Nm = string:lowercase(al_str(S)),
            case ((Nm =:= "/") orelse (Nm =:= "fx/") orelse (Nm =:= "f64/") orelse maps:is_key(Nm, Lex)) of
                true -> S;
                false ->
                    Curmod = al_at(Env, 0),
                    Defmap = al_at(Env, 1),
                    Typmap = al_at(Env, 2),
                    Unqual = al_at(Env, 4),
                    Aliases = al_at(Env, 5),
                    Modmap = al_at(Env, 6),
                    Sl = xae_mod_last_slash(Nm, 0, -1),
                    case (Sl >= 0) of
                        true -> Pfx = al_sub(Nm, 0, Sl),
                        Mem = al_sub(Nm, al_wrap((Sl + 1)), al_len(Nm)),
                        case ((al_len(Pfx) =:= 0) orelse (al_len(Mem) =:= 0)) of
                            true -> xae_raise(("Module error: invalid qualified symbol " ++ Nm));
                            false ->
                                Ahit = maps:get(Pfx, Aliases, nil),
                                case (Ahit =:= nil orelse Ahit =:= []) of
                                    true ->
                                        Mrec = maps:get(Pfx, Modmap, nil),
                                        case (Mrec =:= nil orelse Mrec =:= []) of
                                            true -> xae_raise(("Module error: undefined alias " ++ Pfx ++ " in " ++ Nm));
                                            false -> case (not maps:is_key(Mem, al_at(Mrec, 0))) of
                                                true -> xae_raise(("Module error: symbol " ++ Mem ++ " is not exported by module " ++ Pfx));
                                                false -> xae_raise(("Module error: module " ++ Pfx ++ " is not imported for " ++ Nm))
                                            end
                                        end;
                                    false ->
                                        Tm = al_at(Ahit, 0),
                                        case (not maps:is_key(Mem, al_at(Ahit, 2))) of
                                            true -> xae_raise(("Module error: symbol " ++ Mem ++ " is not exported by module " ++ Tm));
                                            false -> case (not maps:is_key(Mem, al_at(Ahit, 1))) of
                                                true -> xae_raise(("Module error: symbol " ++ Mem ++ " is not imported from module " ++ Tm));
                                                false -> al_sym((Tm ++ "/" ++ Mem))
                                            end
                                        end
                                end
                        end;
                        false -> case al_truthy(Istype) of
                            true -> case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso maps:is_key(Nm, Typmap)) of
                                true -> al_sym((Curmod ++ "/" ++ Nm));
                                false ->
                                    Uhit = maps:get(Nm, Unqual, nil),
                                    case ((not (Uhit =:= nil orelse Uhit =:= [])) andalso al_truthy(xae_mod_is_exported_type_p(al_car(Uhit), Nm, Modmap))) of
                                        true -> al_sym(al_cdr(Uhit));
                                        false -> S
                                    end
                            end;
                            false -> case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso maps:is_key(Nm, Defmap)) of
                                true -> al_sym((Curmod ++ "/" ++ Nm));
                                false -> Uhit_1 = maps:get(Nm, Unqual, nil),
                                case (not (Uhit_1 =:= nil orelse Uhit_1 =:= [])) of
                                    true -> al_sym(al_cdr(Uhit_1));
                                    false -> S
                                end
                            end
                        end
                    end
            end
    end.

%% Reads the active function type-parameter set stored on slot 11 of a module rewrite env, or an empty map.
% -spec xae_mod_env_tpset(list()) -> xae_str_set().
xae_mod_env_tpset(Env) ->
    al_vec_get_or(Env, 11, #{}).

%% Returns a copy of a module rewrite env with its active function type-parameter set replaced on slot 11.
% -spec xae_mod_env_with_tpset(list(), xae_str_set()) -> list().
xae_mod_env_with_tpset(Env, Tpset) ->
    al_vec([al_at(Env, 0), al_at(Env, 1), al_at(Env, 2), al_at(Env, 3), al_at(Env, 4), al_at(Env, 5), al_at(Env, 6), al_at(Env, 7), al_at(Env, 8), al_at(Env, 9), al_at(Env, 10), Tpset]).

%% Qualifies user-defined struct/data/alias type names inside a type expression while leaving ! types and generics intact.
xae_mod_rw_type(Texpr, Tpset, Env) ->
    case (Texpr =:= nil orelse Texpr =:= []) of
        true -> nil;
        false -> case is_atom(Texpr) of
            true -> S = al_str(Texpr),
            case ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33)) of
                true -> Texpr;
                false -> xae_mod_rw_sym(Texpr, Tpset, true, Env)
            end;
            false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso (xae_proper_list_len_loop(Texpr, 0) >= 0)) of
                true -> xae_mod_rw_type_list(Texpr, Tpset, Env, nil);
                false -> Texpr
            end
        end
    end.

%% Maps xae-mod-rw-type across argument type expressions inside a compound type form.
xae_mod_rw_type_list(Xs, Tpset, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_mod_rw_type_list(al_cdr(Xs), Tpset, Env, [xae_mod_rw_type(al_car(Xs), Tpset, Env) | Acc])
    end.

%% Rewrites pattern constructor heads/nullary ADT variants to qualified names while collecting pattern-bound variables
%% (a bare top-level else clause head binds nothing; an else nested in a pattern is a variable, like the compiler).
xae_mod_pat_eval(Pat, Headp, Env, Pvars) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (string:lowercase(al_str(Pat)) =:= "else")) of
        true -> [Pat | Pvars];
        false -> xae_mod_subpat_eval(Pat, Headp, Env, Pvars)
    end.

%% Rewrites one (sub-)pattern for xae-mod-pat-eval, collecting every bound variable (else included).
xae_mod_subpat_eval(Pat, Headp, Env, Pvars) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> [Pat | Pvars];
        false -> case is_atom(Pat) of
            true -> Sn = string:lowercase(al_str(Pat)),
            case ((Sn =:= "_") orelse (Sn =:= "nil") orelse (Sn =:= "t")) of
                true -> [Pat | Pvars];
                false -> case al_truthy(Headp) of
                    true -> [xae_mod_rw_sym(Pat, #{}, nil, Env) | Pvars];
                    false -> case ((xae_mod_last_slash(Sn, 0, -1) >= 0) orelse al_truthy(xae_mod_is_adt_ctor_p(Sn, al_at(Env, 4), Env))) of
                        true -> [xae_mod_rw_sym(Pat, #{}, nil, Env) | Pvars];
                        false -> [Pat | al_put(Pvars, Sn, true)]
                    end
                end
            end;
            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                true -> [Pat | Pvars];
                false -> Hd = al_car(Pat),
                case (not is_atom(Hd)) of
                    true -> [Pat | Pvars];
                    false ->
                        Hn = string:lowercase(al_str(Hd)),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> [Pat | Pvars];
                            false ->
                                Nhd = case ((Hn =:= "cons") orelse (Hn =:= "vec") orelse (Hn =:= "list") orelse (Hn =:= "or")) of
                                    true -> Hd;
                                    false -> xae_mod_rw_sym(Hd, #{}, nil, Env)
                                end,
                                Res = xae_mod_pat_list(al_cdr(Pat), Env, Pvars, nil),
                                [[Nhd | al_car(Res)] | al_cdr(Res)]
                        end
                end
            end
        end
    end.

%% Rewrites a list of sub-patterns left-to-right, threading accumulated pattern variable bindings.
xae_mod_pat_list(Xs, Env, Pvars, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(Acc) | Pvars];
        false ->
            R1 = xae_mod_subpat_eval(al_car(Xs), nil, Env, Pvars),
            xae_mod_pat_list(al_cdr(Xs), Env, al_cdr(R1), [al_car(R1) | Acc])
    end.

%% Adds parameter or binding variable names (bare or typed pairs) into a lexical shadowing map.
% -spec xae_mod_add_syms_lex(list(any()), xae_str_set()) -> xae_str_set().
xae_mod_add_syms_lex(Xs, Lex) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Lex;
        false ->
            X = al_car(Xs),
            S = case (is_list(X) andalso X =/= []) of
                true -> al_car(X);
                false -> X
            end,
            Nlex = case is_atom(S) of
                true -> al_put(Lex, string:lowercase(al_str(S)), true);
                false -> Lex
            end,
            xae_mod_add_syms_lex(al_cdr(Xs), Nlex)
    end.

%% Rewrites the optional type annotation on a let/let* binding LHS without renaming the bound variable.
xae_mod_rw_bnd_pair(B, Lex, Env) ->
    case (is_list(B) andalso B =/= []) of
        true ->
            Lhs = al_car(B),
            case (is_list(Lhs) andalso Lhs =/= []) of
                true -> [al_car(Lhs), xae_mod_rw_type(al_car(al_cdr(Lhs)), xae_mod_env_tpset(Env), Env)];
                false -> Lhs
            end;
        false -> B
    end.

%% Extracts the variable symbols from a reversed list of rewritten let binding pairs.
xae_mod_rw_bnd_names(Rbnds, Acc) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Lhs = al_car(al_car(Rbnds)),
            S = case (is_list(Lhs) andalso Lhs =/= []) of
                true -> al_car(Lhs);
                false -> Lhs
            end,
            xae_mod_rw_bnd_names(al_cdr(Rbnds), [S | Acc])
    end.

%% Rewrites let/par-let/let* binding initializers and returns rewritten bindings plus the extended lexical map.
xae_mod_rw_let_bnds(Bnds, Lex, Baselex, Isstar, Env, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            Rbnds = lists:reverse(Acc),
            [Rbnds | case al_truthy(Isstar) of
    true -> Lex;
    false -> xae_mod_add_syms_lex(xae_mod_rw_bnd_names(Rbnds, nil), Baselex)
end];
        false ->
            B = al_car(Bnds),
            Nlhs = xae_mod_rw_bnd_pair(B, Lex, Env),
            Nrhs = xae_mod_rw_expr(al_car(al_cdr(B)), Lex, Env),
            Vname = string:lowercase(al_str(case (is_list(Nlhs) andalso Nlhs =/= []) of
    true -> al_car(Nlhs);
    false -> Nlhs
end)),
            Nlex = case al_truthy(Isstar) of
                true -> al_put(Lex, Vname, true);
                false -> Lex
            end,
            xae_mod_rw_let_bnds(al_cdr(Bnds), Nlex, Baselex, Isstar, Env, [[Nlhs, Nrhs] | Acc])
    end.

%% Rewrites test and body expressions across every clause of a cond form.
xae_mod_rw_cond_cls(Cls, Lex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_mod_rw_cond_cls(al_cdr(Cls), Lex, Env, [xae_mod_rw_exprs(al_car(Cls), Lex, Env) | Acc])
    end.

%% Rewrites case clause bodies while leaving literal datum keys untouched.
xae_mod_rw_case_cls(Cls, Lex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cl = al_car(Cls),
            xae_mod_rw_case_cls(al_cdr(Cls), Lex, Env, [[al_car(Cl) | xae_mod_rw_exprs(al_cdr(Cl), Lex, Env)] | Acc])
    end.

%% Rewrites match and recv-match clauses (including :after timeouts) with per-arm pattern-bound lexical scopes.
xae_mod_rw_match_cls(Cls, Isrecv, Lex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cl = al_car(Cls),
            case (al_truthy(Isrecv) andalso al_pairp(al_car(Cl)) andalso is_atom(al_car(al_car(Cl))) andalso (string:lowercase(al_str(al_car(al_car(Cl)))) =:= ":after")) of
                true ->
                    A0 = al_car(Cl),
                    Nt = xae_mod_rw_expr(al_car(al_cdr(A0)), Lex, Env),
                    Nb = xae_mod_rw_exprs(al_cdr(Cl), Lex, Env),
                    xae_mod_rw_match_cls(al_cdr(Cls), Isrecv, Lex, Env, [[[':after', Nt] | Nb] | Acc]);
                false ->
                    Pr = xae_mod_pat_eval(al_car(Cl), nil, Env, Lex),
                    Npat = al_car(Pr),
                    Clex = al_cdr(Pr),
                    Nb_1 = xae_mod_rw_exprs(al_cdr(Cl), Clex, Env),
                    xae_mod_rw_match_cls(al_cdr(Cls), Isrecv, Lex, Env, [[Npat | Nb_1] | Acc])
            end
    end.

%% Extends lexical scope with function parameter names and rewrites parameter type/refinement expressions.
xae_mod_rw_params(Ps, Lex, Env) ->
    Nlex = xae_mod_add_syms_lex(Ps, Lex),
    [xae_mod_rw_params_loop(Ps, Nlex, Env, nil) | Nlex].

%% Rewrites parameter type annotations and optional refinement predicates for each parameter entry.
xae_mod_rw_params_loop(Ps, Lex, Env, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case (is_list(P) andalso P =/= []) of
                true ->
                    Nt = xae_mod_rw_type(al_car(al_cdr(P)), xae_mod_env_tpset(Env), Env),
                    case (al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                        true ->
                            Np = xae_mod_rw_expr(al_nth(2, P), Lex, Env),
                            xae_mod_rw_params_loop(al_cdr(Ps), Lex, Env, [[al_car(P), Nt, Np] | Acc]);
                        false -> xae_mod_rw_params_loop(al_cdr(Ps), Lex, Env, [[al_car(P), Nt] | Acc])
                    end;
                false -> xae_mod_rw_params_loop(al_cdr(Ps), Lex, Env, [P | Acc])
            end
    end.

%% ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
%% whose result reaches a macro result) can become part of an expansion ----
%% fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
%% not positively know to be consumed as data). The only constructs that stop the flow are listed in
%% xae-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
%% the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
%% templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
%% set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
%% Identifies data-consuming primitives (comparisons, predicates, math, string builders) that halt template flow.
xae_mfl_consume_p(Hn) ->
    ((Hn =:= "equal") orelse (Hn =:= "eq") orelse (Hn =:= "null") orelse (Hn =:= "not") orelse (Hn =:= "pairp") orelse (Hn =:= "symbolp") orelse (Hn =:= "numberp") orelse (Hn =:= "stringp") orelse (Hn =:= "atom") orelse (Hn =:= "length") orelse (Hn =:= "len") orelse (Hn =:= "has") orelse (Hn =:= "map-has") orelse (Hn =:= "str") orelse (Hn =:= "cat") orelse (Hn =:= "format-sexp") orelse (Hn =:= "error") orelse (Hn =:= "=") orelse (Hn =:= "<") orelse (Hn =:= ">") orelse (Hn =:= "<=") orelse (Hn =:= ">=") orelse (Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/") orelse (Hn =:= "mod") orelse (Hn =:= "fx=") orelse (Hn =:= "fx<") orelse (Hn =:= "fx>") orelse (Hn =:= "fx<=") orelse (Hn =:= "fx>=") orelse (Hn =:= "fx+") orelse (Hn =:= "fx-")).

%% results are (parts of) their arguments: the arguments flow when the call's value does
xae_mfl_derive_p(Hn) ->
    ((Hn =:= "car") orelse (Hn =:= "cdr") orelse (Hn =:= "cadr") orelse (Hn =:= "cddr") orelse (Hn =:= "caar") orelse (Hn =:= "nth") orelse (Hn =:= "first") orelse (Hn =:= "second") orelse (Hn =:= "third") orelse (Hn =:= "rest") orelse (Hn =:= "last")).

%% Recognizes lookup primitives (assoc, member, map-get, get) whose quoted probe keys are data, not templates.
xae_mfl_lookup_p(Hn) ->
    ((Hn =:= "assoc") orelse (Hn =:= "member") orelse (Hn =:= "map-get") orelse (Hn =:= "get")).

%% Pointer-identity membership test used to recognize flow-tagged AST template nodes without structural equality.
% -spec xae_mfl_memq(A, list(A)) -> boolean().
xae_mfl_memq(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xae_mfl_memq(X, al_cdr(Xs))
        end
    end.

%% Checks whether a symbol's lowercase name is in the set of flowing variable/helper names.
xae_mfl_name_in_p(V, Fv) ->
    (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not al_null(maps:get(string:lowercase(al_str(V)), Fv, nil)))).

%% Checks whether any variable in a bind/mv-let target list is in the flowing-names set.
xae_mfl_names_in_p(Vs, Fv) ->
    case al_null((is_list(Vs) andalso Vs =/= [])) of
        true -> nil;
        false -> case al_truthy(xae_mfl_name_in_p(al_car(Vs), Fv)) of
            true -> true;
            false -> xae_mfl_names_in_p(al_cdr(Vs), Fv)
        end
    end.

%% Recognizes (quote ...) AST nodes during macro template flow analysis.
xae_mfl_quote_form_p(X) ->
    ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X)) andalso (string:lowercase(al_str(al_car(X))) =:= "quote") andalso al_pairp(al_cdr(X))).

%% Recognizes quoted def/defun/def-/defun-local/defmacro keywords so emitted definition names stay use-site local.
xae_mfl_definer_quote_p(X) ->
    case al_truthy(xae_mfl_quote_form_p(X)) of true -> case is_atom(al_nth(1, X)) of true -> begin
        S = string:lowercase(al_str(al_nth(1, X))),
        ((S =:= "def") orelse (S =:= "defun") orelse (S =:= "def-") orelse (S =:= "defun-local") orelse (S =:= "defmacro"))
    end; false -> nil end; false -> nil end.

%% Mutual-recursion helper dispatching sub-expression flow analysis to xae-mfl-expr.
xae_mfl_sub(E, Fl, Fv, Acc) ->
    xae_mfl_expr(E, Fl, Fv, Acc).

%% Runs flow analysis across every expression in a list with a uniform flowing flag.
xae_mfl_list(Xs, Fl, Fv, Acc) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xae_mfl_list(al_cdr(Xs), Fl, Fv, xae_mfl_sub(al_car(Xs), Fl, Fv, Acc));
        false -> Acc
    end.

%% lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
%% a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
%% plain probe, so it is not a template and the helpers building it keep their run-time values
%% Recognizes non-quote call expressions when detecting computed lookup tables probed by quoted keys.
xae_mfl_call_form_p(X) ->
    ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X)) andalso (not al_truthy(xae_mfl_quote_form_p(X)))).

%% Checks whether any argument to a lookup call is a quoted probe literal.
xae_mfl_any_quote_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xae_mfl_quote_form_p(al_car(Xs))) of
            true -> true;
            false -> xae_mfl_any_quote_p(al_cdr(Xs))
        end
    end.

%% Analyzes lookup arguments so quoted probes and computed tables probed by quoted keys do not flow as templates.
xae_mfl_lookup_args_in(Xs, Fl, Qp, Fv, Acc) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xae_mfl_lookup_args_in(al_cdr(Xs), Fl, Qp, Fv, xae_mfl_sub(al_car(Xs), case al_truthy(Fl) of true -> ((not al_truthy(xae_mfl_quote_form_p(al_car(Xs)))) andalso (not (al_truthy(Qp) andalso al_truthy(xae_mfl_call_form_p(al_car(Xs)))))); false -> nil end, Fv, Acc));
        false -> Acc
    end.

%% Entry wrapper analyzing assoc/member/map-get/get arguments for data-vs-template flow.
xae_mfl_lookup_args(Xs, Fl, Fv, Acc) ->
    xae_mfl_lookup_args_in(Xs, Fl, xae_mfl_any_quote_p(Xs), Fv, Acc).

%% (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
xae_mfl_list_args(Xs, Fv, Acc) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xae_mfl_definer_quote_p(al_car(Xs))) andalso al_pairp(al_cdr(Xs))) of
        true -> xae_mfl_list(al_cdr(al_cdr(Xs)), true, Fv, xae_mfl_sub(al_nth(1, Xs), (not al_truthy(xae_mfl_quote_form_p(al_nth(1, Xs)))), Fv, Acc));
        false -> xae_mfl_list(Xs, true, Fv, Acc)
    end.

%% Iterative quasiquote walker that propagates flow into depth-0 unquote holes except under quoted holes ',x.
xae_mfl_qq_loop(Stk, Fl, Fv, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Top = al_car(Stk),
            Q = al_car(Top),
            Depth = al_cdr(Top),
            Rem = al_cdr(Stk),
            case al_null((is_list(Q) andalso Q =/= [])) of
                true -> xae_mfl_qq_loop(Rem, Fl, Fv, Acc);
                false ->
                    Hd = al_car(Q),
                    Tl = al_cdr(Q),
                    case (is_atom(Hd) andalso ((string:lowercase(al_str(Hd)) =:= "unquote") orelse (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> case (Depth =:= 0) of
                            true -> xae_mfl_qq_loop(Rem, Fl, Fv, xae_mfl_sub(al_car(Tl), Fl, Fv, Acc));
                            false -> xae_mfl_qq_loop([[al_car(Tl) | (Depth - 1)] | Rem], Fl, Fv, Acc)
                        end;
                        false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> xae_mfl_qq_loop([[al_car(Tl) | (Depth + 1)] | Rem], Fl, Fv, Acc);
                            false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quote") andalso (Depth =:= 0) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl)) andalso al_truthy(xae_mtp_hole_p(al_car(Tl)))) of
                                true -> xae_mfl_qq_loop(Rem, Fl, Fv, xae_mfl_sub(al_nth(1, al_car(Tl)), nil, Fv, Acc));
                                false -> xae_mfl_qq_loop([[Hd | Depth] | [[Tl | Depth] | Rem]], Fl, Fv, Acc)
                            end
                        end
                    end
            end
    end.

%% Analyzes cond clauses treating tests as non-flowing conditions and trailing bodies as flowing with the cond.
xae_mfl_clauses(Cls, Fl, Fv, Acc) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            xae_mfl_clauses(al_cdr(Cls), Fl, Fv, case al_null((is_list(Cl) andalso Cl =/= [])) of
    true -> Acc;
    false -> case al_null(al_pairp(al_cdr(Cl))) of
        true -> xae_mfl_sub(al_car(Cl), Fl, Fv, Acc);
        false -> xae_mfl_list(al_cdr(Cl), Fl, Fv, xae_mfl_sub(al_car(Cl), nil, Fv, Acc))
    end
end)
    end.

%% Analyzes case/match/recv-match arm bodies while ignoring pattern/key heads.
xae_mfl_body_clauses(Cls, Fl, Fv, Acc) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            Cl = al_car(Cls),
            xae_mfl_body_clauses(al_cdr(Cls), Fl, Fv, case (is_list(Cl) andalso Cl =/= []) of
    true -> xae_mfl_list(al_cdr(Cl), Fl, Fv, Acc);
    false -> Acc
end)
    end.

%% Propagates flow to a let binding's initializer only if the bound variable itself is in the flowing-names set.
xae_mfl_let_bnds(Bnds, Fv, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            xae_mfl_let_bnds(al_cdr(Bnds), Fv, case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
    true ->
        xae_mfl_sub(al_nth(1, B), xae_mfl_name_in_p(case al_pairp(al_car(B)) of
    true -> al_car(al_car(B));
    false -> al_car(B)
end, Fv), Fv, Acc);
    false -> Acc
end)
    end.

%% Records flowing call nodes/callee names and routes argument flow according to consume/derive/lookup/list rules.
xae_mfl_call(E, Hd, Hn, Tl, Fl, Fv, Acc) ->
    Acc1 = case (al_truthy(Fl) andalso (not (Hd =:= nil orelse Hd =:= []))) of
        true -> [E | [Hn | Acc]];
        false -> Acc
    end,
    case al_truthy(xae_mfl_consume_p(Hn)) of
        true -> xae_mfl_list(Tl, nil, Fv, Acc1);
        false -> case al_truthy(xae_mfl_derive_p(Hn)) of
            true -> xae_mfl_list(Tl, Fl, Fv, Acc1);
            false -> case al_truthy(xae_mfl_lookup_p(Hn)) of
                true -> xae_mfl_lookup_args(Tl, Fl, Fv, Acc1);
                false -> case ((Hn =:= "map-get-or") orelse (Hn =:= "get-or")) of
                    true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_cdr(Tl))) of
                        true ->
                            Acc2 = xae_mfl_lookup_args([al_car(Tl), al_car(al_cdr(Tl))], Fl, Fv, Acc1),
                            xae_mfl_list(al_cdr(al_cdr(Tl)), Fl, Fv, Acc2);
                        false -> xae_mfl_list(Tl, Fl, Fv, Acc1)
                    end;
                    false -> case (Hn =:= "list") of
                        true -> xae_mfl_list_args(Tl, Fv, Acc1);
                        false -> xae_mfl_list(Tl, true, Fv, Acc1)
                    end
                end
            end
        end
    end.

%% Core flow-analysis visitor collecting quasiquote/quoted-symbol template nodes and flowing variable/helper names.
xae_mfl_expr(E, Fl, Fv, Acc) ->
    case is_atom(E) of
        true -> case (al_truthy(Fl) andalso (not (E =:= nil orelse E =:= []))) of
            true -> [string:lowercase(al_str(E)) | Acc];
            false -> Acc
        end;
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> Acc;
            false -> Hd = al_car(E),
            Tl = al_cdr(E),
            case al_null(is_atom(Hd)) of
                true -> xae_mfl_list(E, true, Fv, Acc);
                false ->
                    Hn = string:lowercase(al_str(Hd)),
                    case (Hn =:= "__xa_vec_lit") of
                        true -> Acc;
                        false -> case (Hn =:= "quote") of
                            true -> case (al_truthy(Fl) andalso (is_list(Tl) andalso Tl =/= []) andalso is_atom(al_car(Tl)) andalso (not al_null(al_car(Tl)))) of
                                true -> [E | Acc];
                                false -> Acc
                            end;
                            false -> case (Hn =:= "quasiquote") of
                                true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                    true ->
                                        xae_mfl_qq_loop([[al_car(Tl) | 0]], Fl, Fv, case al_truthy(Fl) of
    true -> [E | Acc];
    false -> Acc
end);
                                    false -> Acc
                                end;
                                false -> case (Hn =:= "if") of
                                    true -> case (is_list(Tl) andalso Tl =/= []) of
                                        true -> xae_mfl_list(al_cdr(Tl), Fl, Fv, xae_mfl_sub(al_car(Tl), nil, Fv, Acc));
                                        false -> Acc
                                    end;
                                    false -> case (Hn =:= "cond") of
                                        true -> xae_mfl_clauses(Tl, Fl, Fv, Acc);
                                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                                            true -> case (is_list(Tl) andalso Tl =/= []) of
                                                true -> xae_mfl_list(al_cdr(Tl), Fl, Fv, xae_mfl_let_bnds(al_car(Tl), Fv, Acc));
                                                false -> Acc
                                            end;
                                            false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                                                true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_cdr(Tl))) of
                                                    true -> xae_mfl_list(al_cdr(al_cdr(Tl)), Fl, Fv, xae_mfl_sub(al_nth(1, Tl), xae_mfl_names_in_p(al_car(Tl), Fv), Fv, Acc));
                                                    false -> Acc
                                                end;
                                                false -> case (Hn =:= "lambda") of
                                                    true -> case (is_list(Tl) andalso Tl =/= []) of
                                                        true -> xae_mfl_list(al_cdr(Tl), Fl, Fv, Acc);
                                                        false -> Acc
                                                    end;
                                                    false -> case (Hn =:= "case") of
                                                        true -> case (is_list(Tl) andalso Tl =/= []) of
                                                            true -> xae_mfl_body_clauses(al_cdr(Tl), Fl, Fv, xae_mfl_sub(al_car(Tl), nil, Fv, Acc));
                                                            false -> Acc
                                                        end;
                                                        false -> case (Hn =:= "match") of
                                                            true -> case (is_list(Tl) andalso Tl =/= []) of
                                                                true -> xae_mfl_body_clauses(al_cdr(Tl), Fl, Fv, xae_mfl_sub(al_car(Tl), true, Fv, Acc));
                                                                false -> Acc
                                                            end;
                                                            false -> case (Hn =:= "recv-match") of
                                                                true -> xae_mfl_body_clauses(Tl, Fl, Fv, Acc);
                                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn") orelse (Hn =:= "values") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "with-arena") orelse (Hn =:= "future") orelse (Hn =:= "->>")) of
                                                                    true -> xae_mfl_list(Tl, Fl, Fv, Acc);
                                                                    false -> xae_mfl_call(E, Hd, Hn, Tl, Fl, Fv, Acc)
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

%% Analyzes a function/macro body so only the final tail expression flows into its return value.
xae_mfl_body_loop(Xs, Fv, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case al_null(al_pairp(al_cdr(Xs))) of
            true -> xae_mfl_sub(al_car(Xs), true, Fv, Acc);
            false -> xae_mfl_body_loop(al_cdr(Xs), Fv, xae_mfl_sub(al_car(Xs), nil, Fv, Acc))
        end
    end.

%% body forms of a (def name params [-> ret] [!caps] body...) form
xae_mfl_def_body(F) ->
    After = al_cdr(al_cdr(al_cdr(F))),
    Hasret = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->")),
    After1 = case al_truthy(Hasret) of
        true -> al_cdr(al_cdr(After));
        false -> After
    end,
    Hascap = case (is_list(After1) andalso After1 =/= []) of true -> case al_pairp(al_cdr(After1)) of true -> case xae_sym_bang_p(al_car(After1)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_pairp(al_car(After1)) of true -> xae_sym_bang_p(al_car(al_car(After1))); false -> nil end end; false -> nil end; false -> nil end,
    case al_truthy(Hascap) of
        true -> al_cdr(After1);
        false -> After1
    end.

%% the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
%% helper functions only when some flowing position names them (name in fv)
xae_mfl_specs(Forms, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            xae_mfl_specs(al_cdr(Forms), case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
    true ->
        Hn = string:lowercase(al_str(al_car(F))),
        case ((Hn =:= "defmacro") andalso is_atom(al_nth(1, F))) of
            true -> [[true, "", al_cdr(al_cdr(al_cdr(F)))] | Acc];
            false -> case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso (not al_null(xae_def_hdr_name(al_nth(1, F))))) of
                true -> [[nil, string:lowercase(al_str(xae_def_hdr_name(al_nth(1, F)))), xae_mfl_def_body(F)] | Acc];
                false -> Acc
            end
        end;
    false -> Acc
end)
    end.

%% Checks whether a module defines at least one defmacro so hygiene flow analysis can be skipped otherwise.
xae_mfl_has_macro_p(Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> nil;
        false -> case al_truthy(al_car(al_car(Specs))) of
            true -> true;
            false -> xae_mfl_has_macro_p(al_cdr(Specs))
        end
    end.

%% Runs one flow-analysis pass over all module macros and any helper functions currently marked flowing.
xae_mfl_pass(Specs, Fv, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> Acc;
        false ->
            Sp = al_car(Specs),
            xae_mfl_pass(al_cdr(Specs), Fv, case (al_truthy(al_nth(0, Sp)) orelse (not al_null(maps:get(al_nth(1, Sp), Fv, nil)))) of
    true -> xae_mfl_body_loop(al_nth(2, Sp), Fv, Acc);
    false -> Acc
end)
    end.

%% Adds newly discovered flowing variable and helper names into the fixpoint set fv.
xae_mfl_grow(Acc, Fv) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Fv;
        false -> case (is_list(al_car(Acc)) andalso al_null(maps:get(al_car(Acc), Fv, nil))) of
            true -> xae_mfl_grow(al_cdr(Acc), al_put(Fv, al_car(Acc), true));
            false -> xae_mfl_grow(al_cdr(Acc), Fv)
        end
    end.

%% Filters collected flow-analysis entries down to the pair AST nodes representing hygienic templates.
xae_mfl_nodes(Acc, Out) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Out;
        false -> case al_pairp(al_car(Acc)) of
            true -> xae_mfl_nodes(al_cdr(Acc), [al_car(Acc) | Out]);
            false -> xae_mfl_nodes(al_cdr(Acc), Out)
        end
    end.

%% Iterates flow-analysis passes until the flowing-names set reaches a fixpoint, returning (fv . template-nodes).
xae_mfl_fix(Specs, Fv) ->
    Acc = xae_mfl_pass(Specs, Fv, nil),
    Nf = xae_mfl_grow(Acc, Fv),
    case (Nf =:= Fv) of
        true -> [Fv | xae_mfl_nodes(Acc, nil)];
        false -> xae_mfl_fix(Specs, Nf)
    end.

%% (flowing-names . template-nodes) of a module body (list of forms)
xae_mfl_module(Forms) ->
    Specs = xae_mfl_specs(Forms, nil),
    case al_truthy(xae_mfl_has_macro_p(Specs)) of
        true -> xae_mfl_fix(Specs, #{});
        false -> [#{}]
    end.

%% ---- scope-aware template walker ----
%% Recognizes unary (unquote ...) and (unquote-splicing ...) holes inside a quasiquote template.
xae_mtp_hole_p(X) ->
    case (is_list(X) andalso X =/= []) of true -> case is_atom(al_car(X)) of true -> case al_pairp(al_cdr(X)) of true -> case al_null(al_cdr(al_cdr(X))) of true -> begin
        Hn = string:lowercase(al_str(al_car(X))),
        ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"))
    end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Rewrites the expression inside an unquote/unquote-splicing hole using the macro's own lexical scope.
xae_mtp_hole(X, Mlex, Env) ->
    [al_car(X), xae_mod_rw_expr(al_nth(1, X), Mlex, Env)].

%% template data / unsupported shapes: nothing is renamed, only unquote holes are processed
xae_mtp_opaque(F, Mlex, Env) ->
    xae_mod_rw_qq(F, 0, Mlex, Env).

%% Qualifies a free template symbol in the defining module, leaving unknown-prefix slash symbols untouched.
xae_mtp_sym(S, Sc, Env) ->
    Nm = string:lowercase(al_str(S)),
    Sl = xae_mod_last_slash(Nm, 0, -1),
    case ((Sl >= 0) andalso ((Sl =< 0) orelse al_null(maps:get(al_sub(Nm, 0, Sl), al_at(Env, 5), nil)))) of
        true -> S;
        false -> xae_mod_rw_sym(S, Sc, nil, Env)
    end.

%% Records a template-introduced binder (skipping &rest and unquote holes) into the template lexical scope.
xae_mtp_bind(X, Sc) ->
    S = case ((is_list(X) andalso X =/= []) andalso al_null(xae_mtp_hole_p(X))) of
        true -> al_car(X);
        false -> X
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= [])) andalso (not (string:lowercase(al_str(S)) =:= "&rest"))) of
        true -> al_put(Sc, string:lowercase(al_str(S)), true);
        false -> Sc
    end.

%% Reverses accumulated template elements onto a possibly dotted tail without losing improper-list shape.
xae_mtp_rev_onto(Acc, Tail) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Tail;
        false -> xae_mtp_rev_onto(al_cdr(Acc), [al_car(Acc) | Tail])
    end.

%% Mutual-recursion helper dispatching template sub-form rewriting to xae-mtp-expr.
xae_mtp_sub(F, Sc, Mlex, Env) ->
    xae_mtp_expr(F, Sc, Mlex, Env).

%% Rewrites a sequence of template expressions while preserving dotted tails and tail unquote holes.
xae_mtp_list_loop(Xs, Sc, Mlex, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> xae_mtp_rev_onto(Acc, Xs);
            false -> case al_truthy(xae_mtp_hole_p(Xs)) of
                true -> xae_mtp_rev_onto(Acc, xae_mtp_hole(Xs, Mlex, Env));
                false -> xae_mtp_list_loop(al_cdr(Xs), Sc, Mlex, Env, [xae_mtp_sub(al_car(Xs), Sc, Mlex, Env) | Acc])
            end
        end
    end.

%% Rewrites a list of template sub-expressions under the current template and macro lexical scopes.
xae_mtp_list(Xs, Sc, Mlex, Env) ->
    xae_mtp_list_loop(Xs, Sc, Mlex, Env, nil).

%% names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
%% typed pairs (name type [default]) and unquote holes
xae_mtp_params_ok(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> case al_truthy(xae_mtp_hole_p(Ps)) of
                true -> true;
                false -> P = al_car(Ps),
                case (is_atom(P) orelse al_truthy(xae_mtp_hole_p(P)) orelse ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_truthy(xae_proper_list_p(P)) andalso (xae_proper_list_len_loop(P, 0) =< 3))) of
                    true -> xae_mtp_params_ok(al_cdr(Ps));
                    false -> nil
                end
            end
        end
    end.

%% Maps xae-mtp-rw-type across compound type arguments inside a hygienic macro template.
xae_mtp_rw_type_list(Xs, Mlex, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_mtp_rw_type_list(al_cdr(Xs), Mlex, Env, [xae_mtp_rw_type(al_car(Xs), Mlex, Env) | Acc])
    end.

%% Rewrites a type expression inside a macro template, honoring unquote holes and active generic tparams.
xae_mtp_rw_type(Texpr, Mlex, Env) ->
    case (Texpr =:= nil orelse Texpr =:= []) of
        true -> nil;
        false -> case al_truthy(xae_mtp_hole_p(Texpr)) of
            true -> xae_mtp_hole(Texpr, Mlex, Env);
            false -> case is_atom(Texpr) of
                true -> xae_mod_rw_type(Texpr, xae_mod_env_tpset(Env), Env);
                false -> case ((is_list(Texpr) andalso Texpr =/= []) andalso al_truthy(xae_proper_list_p(Texpr))) of
                    true -> xae_mtp_rw_type_list(Texpr, Mlex, Env, nil);
                    false -> xae_mtp_opaque(Texpr, Mlex, Env)
                end
            end
        end
    end.

%% Checks that every type parameter entry in a template generic def header is a non-nil symbol or unquote hole.
xae_mtp_hdr_tps_ok(Tps) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> true;
        false -> case al_null((is_list(Tps) andalso Tps =/= [])) of
            true -> nil;
            false -> case ((is_atom(al_car(Tps)) andalso (not al_null(al_car(Tps)))) orelse al_truthy(xae_mtp_hole_p(al_car(Tps)))) of
                true -> xae_mtp_hdr_tps_ok(al_cdr(Tps));
                false -> nil
            end
        end
    end.

%% Checks whether a template def header is a valid plain name, unquote hole, or generic (name tp1 ...) list.
xae_mtp_hdr_ok(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xae_mtp_hole_p(Hdr) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (is_list(Hdr) andalso Hdr =/= []) of true -> case al_truthy(xae_proper_list_p(Hdr)) of true -> case al_pairp(al_cdr(Hdr)) of true -> case ((is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr)))) orelse al_truthy(xae_mtp_hole_p(al_car(Hdr)))) of true -> xae_mtp_hdr_tps_ok(al_cdr(Hdr)); false -> nil end; false -> nil end; false -> nil end; false -> nil end end end.

%% Collects literal type-parameter names from a template generic def header into a tpset map.
% -spec xae_mtp_hdr_tpset(any(), xae_str_set()) -> xae_str_set().
xae_mtp_hdr_tpset(Tps, Acc) ->
    case al_null((is_list(Tps) andalso Tps =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Tps)) andalso (not al_null(al_car(Tps)))) of
            true -> xae_mtp_hdr_tpset(al_cdr(Tps), al_put(Acc, string:lowercase(al_str(al_car(Tps))), true));
            false -> xae_mtp_hdr_tpset(al_cdr(Tps), Acc)
        end
    end.

%% Rewrites unquote holes inside a generic template def header while leaving literal name and tparams intact.
xae_mtp_rw_hdr_list(Xs, Mlex, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            xae_mtp_rw_hdr_list(al_cdr(Xs), Mlex, Env, [case al_truthy(xae_mtp_hole_p(X)) of
    true -> xae_mtp_hole(X, Mlex, Env);
    false -> X
end | Acc])
    end.

%% Rewrites a plain or generic template def header, processing only unquote holes.
xae_mtp_rw_hdr(Hdr, Mlex, Env) ->
    case al_truthy(xae_mtp_hole_p(Hdr)) of
        true -> xae_mtp_hole(Hdr, Mlex, Env);
        false -> case (is_list(Hdr) andalso Hdr =/= []) of
            true -> xae_mtp_rw_hdr_list(Hdr, Mlex, Env, nil);
            false -> Hdr
        end
    end.

%% Rewrites a template def's -> return type or (T pred) refinement hygienically under the def's tpset and scope.
xae_mtp_rw_ret(Rawret, Sc, Mlex, Env) ->
    case al_truthy(xae_mtp_hole_p(Rawret)) of
        true -> xae_mtp_hole(Rawret, Mlex, Env);
        false ->
            Typs = xae_mod_all_types_map(Env),
            Aliases = al_at(Env, 5),
            Modmap = al_at(Env, 6),
            Tpset = xae_mod_env_tpset(Env),
            case ((is_list(Rawret) andalso Rawret =/= []) andalso (xae_proper_list_len_loop(Rawret, 0) =:= 2)) of
                true ->
                    T0 = al_car(Rawret),
                    P0 = al_car(al_cdr(Rawret)),
                    ResTp = maps:is_key("result", Tpset),
                    HasRes = case (not al_truthy(ResTp)) of true -> xae_ret_mentions_result_p(P0); false -> nil end,
                    case al_truthy(xae_mtp_hole_p(P0)) of
                        true -> xae_mtp_rw_type(Rawret, Mlex, Env);
                        false -> case ((not al_truthy(ResTp)) andalso (P0 =:= result)) of
                            true -> [xae_mtp_rw_type(T0, Mlex, Env), xae_mtp_sub(P0, Sc, Mlex, Env)];
                            false -> case (not (is_list(P0) andalso P0 =/= [])) of
                                true -> xae_mtp_rw_type(Rawret, Mlex, Env);
                                false -> case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                                    true -> Ts = string:lowercase(al_str(T0)),
                                    case ((Ts =:= "values") orelse (Ts =:= "fn") orelse (Ts =:= "function") orelse (Ts =:= "struct")) of
                                        true -> xae_mtp_rw_type(Rawret, Mlex, Env);
                                        false -> case ((Ts =:= "list") orelse (Ts =:= "vec") orelse (Ts =:= "pvec") orelse (Ts =:= "!vec") orelse (Ts =:= "map") orelse (Ts =:= "!map") orelse (Ts =:= "pair")) of
                                            true -> case (al_truthy(HasRes) orelse al_truthy(xae_ret_pred_head_p(P0))) of
                                                true -> [xae_mtp_rw_type(T0, Mlex, Env), xae_mtp_sub(P0, Sc, Mlex, Env)];
                                                false -> xae_mtp_rw_type(Rawret, Mlex, Env)
                                            end;
                                            false -> Ar = xae_mod_lookup_type_arity(Ts, Typs, Aliases, Modmap),
                                            case ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar > 0)) of
                                                true -> case ((Ar =:= 1) andalso (not al_truthy(HasRes)) andalso al_truthy(xae_mod_type_expr_p(P0, Typs, Aliases, Modmap, Tpset))) of
                                                    true -> xae_mtp_rw_type(Rawret, Mlex, Env);
                                                    false -> case al_truthy(HasRes) of
                                                        true -> [xae_mtp_rw_type(T0, Mlex, Env), xae_mtp_sub(P0, Sc, Mlex, Env)];
                                                        false -> xae_mtp_rw_type(Rawret, Mlex, Env)
                                                    end
                                                end;
                                                false -> case al_truthy(xae_mod_type_expr_p(Rawret, Typs, Aliases, Modmap, Tpset)) of
                                                    true -> xae_mtp_rw_type(Rawret, Mlex, Env);
                                                    false -> [xae_mtp_rw_type(T0, Mlex, Env), xae_mtp_sub(P0, Sc, Mlex, Env)]
                                                end
                                            end
                                        end
                                    end;
                                    false -> [xae_mtp_rw_type(T0, Mlex, Env), xae_mtp_sub(P0, Sc, Mlex, Env)]
                                end
                            end
                        end
                    end;
                false -> xae_mtp_rw_type(Rawret, Mlex, Env)
            end
    end.

%% Rewrites template parameter list entries (types, defaults, unquote holes) while extending template binder scope.
xae_mtp_params_loop(Ps, Sc, Nsc, Mlex, Env, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [lists:reverse(Acc) | Nsc];
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> [xae_mtp_rev_onto(Acc, Ps) | Nsc];
            false -> case al_truthy(xae_mtp_hole_p(Ps)) of
                true -> [xae_mtp_rev_onto(Acc, xae_mtp_hole(Ps, Mlex, Env)) | Nsc];
                false -> P = al_car(Ps),
                xae_mtp_params_loop(al_cdr(Ps), Sc, xae_mtp_bind(P, Nsc), Mlex, Env, [case al_truthy(xae_mtp_hole_p(P)) of
    true -> xae_mtp_hole(P, Mlex, Env);
    false -> case (is_list(P) andalso P =/= []) of
        true -> case al_pairp(al_cdr(al_cdr(P))) of
            true -> [al_car(P), xae_mtp_rw_type(al_nth(1, P), Mlex, Env), xae_mtp_sub(al_nth(2, P), Sc, Mlex, Env)];
            false -> [al_car(P), xae_mtp_rw_type(al_nth(1, P), Mlex, Env)]
        end;
        false -> P
    end
end | Acc])
            end
        end
    end.

%% Scope-aware template rewriter for (lambda params body...), falling back to opaque on non-standard shapes.
xae_mtp_lambda(F, Sc, Mlex, Env) ->
    case (al_pairp(al_cdr(F)) andalso al_truthy(xae_mtp_params_ok(al_nth(1, F)))) of
        true ->
            Pr = xae_mtp_params_loop(al_nth(1, F), Sc, Sc, Mlex, Env, nil),
            [al_car(F) | [al_car(Pr) | xae_mtp_list(al_cdr(al_cdr(F)), al_cdr(Pr), Mlex, Env)]];
        false -> xae_mtp_opaque(F, Mlex, Env)
    end.

%% (def name|(name tp1 ...) params [-> ret] [!caps] body...) emitted by a template: name/tparams belong to use site; params scope body
xae_mtp_def(F, Sc, Mlex, Env) ->
    Hdr = case al_pairp(al_cdr(F)) of
        true -> al_nth(1, F);
        false -> nil
    end,
    After = case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
        true -> al_cdr(al_cdr(al_cdr(F)));
        false -> nil
    end,
    case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_truthy(xae_mtp_hdr_ok(Hdr)) andalso al_truthy(xae_mtp_params_ok(al_nth(2, F)))) of
        true ->
            Hasret = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->")),
            Retok = ((not al_truthy(Hasret)) orelse (al_pairp(al_cdr(After)) andalso al_pairp(al_cdr(al_cdr(After))))),
            case (not al_truthy(Retok)) of
                true -> xae_mtp_opaque(F, Mlex, Env);
                false ->
                    Tpset = case ((is_list(Hdr) andalso Hdr =/= []) andalso (not al_truthy(xae_mtp_hole_p(Hdr)))) of
                        true -> xae_mtp_hdr_tpset(al_cdr(Hdr), #{});
                        false -> #{}
                    end,
                    Env1 = xae_mod_env_with_tpset(Env, Tpset),
                    Pr = xae_mtp_params_loop(al_nth(2, F), Sc, al_put(Sc, "result", true), Mlex, Env1, nil),
                    Sc1 = al_cdr(Pr),
                    Nhdr = xae_mtp_rw_hdr(Hdr, Mlex, Env),
                    Nret = case al_truthy(Hasret) of
                        true -> xae_mtp_rw_ret(al_car(al_cdr(After)), Sc1, Mlex, Env1);
                        false -> nil
                    end,
                    After1 = case al_truthy(Hasret) of
                        true -> al_cdr(al_cdr(After));
                        false -> After
                    end,
                    Hascap = case (is_list(After1) andalso After1 =/= []) of true -> case al_pairp(al_cdr(After1)) of true -> case xae_sym_bang_p(al_car(After1)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_pairp(al_car(After1)) of true -> xae_sym_bang_p(al_car(al_car(After1))); false -> nil end end; false -> nil end; false -> nil end,
                    Rem = case al_truthy(Hascap) of
                        true -> al_cdr(After1);
                        false -> After1
                    end,
                    Nbody = xae_mtp_list(Rem, Sc1, Mlex, Env1),
                    Wcap = case al_truthy(Hascap) of
                        true -> [al_car(After1) | Nbody];
                        false -> Nbody
                    end,
                    Nrest = case al_truthy(Hasret) of
                        true -> [al_car(After) | [Nret | Wcap]];
                        false -> Wcap
                    end,
                    [al_car(F) | [Nhdr | [al_car(Pr) | Nrest]]]
            end;
        false -> xae_mtp_opaque(F, Mlex, Env)
    end.

%% Validates that a template let/let* binding list has standard symbol, hole, or (lhs init) entries.
xae_mtp_bnds_ok(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> nil;
            false -> B = al_car(Bnds),
            case ((is_atom(B) andalso (not (B =:= nil orelse B =:= []))) orelse al_truthy(xae_mtp_hole_p(B)) orelse ((is_list(B) andalso B =/= []) andalso al_truthy(xae_proper_list_p(B)) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B))) andalso (is_atom(al_car(B)) orelse al_truthy(xae_mtp_hole_p(al_car(B))) orelse (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B))) andalso al_pairp(al_cdr(al_car(B))) andalso al_null(al_cdr(al_cdr(al_car(B)))))))) of
                true -> xae_mtp_bnds_ok(al_cdr(Bnds));
                false -> nil
            end
        end
    end.

%% rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
xae_mtp_bnds_loop(Bnds, Sc, Isstar, Nsc, Mlex, Env, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> [lists:reverse(Acc) | Nsc];
        false -> B = al_car(Bnds),
        case al_truthy(xae_mtp_hole_p(B)) of
            true -> xae_mtp_bnds_loop(al_cdr(Bnds), Sc, Isstar, Nsc, Mlex, Env, [xae_mtp_hole(B, Mlex, Env) | Acc]);
            false -> case (is_list(B) andalso B =/= []) of
                true -> Lhs = al_car(B),
                Init = xae_mtp_sub(al_nth(1, B), case al_truthy(Isstar) of
    true -> Nsc;
    false -> Sc
end, Mlex, Env),
                Nlhs = case al_truthy(xae_mtp_hole_p(Lhs)) of
                    true -> xae_mtp_hole(Lhs, Mlex, Env);
                    false -> case (is_list(Lhs) andalso Lhs =/= []) of
                        true -> [al_car(Lhs), xae_mtp_rw_type(al_nth(1, Lhs), Mlex, Env)];
                        false -> Lhs
                    end
                end,
                xae_mtp_bnds_loop(al_cdr(Bnds), Sc, Isstar, xae_mtp_bind(Lhs, Nsc), Mlex, Env, [[Nlhs, Init] | Acc]);
                false -> xae_mtp_bnds_loop(al_cdr(Bnds), Sc, Isstar, xae_mtp_bind(B, Nsc), Mlex, Env, [B | Acc])
            end
        end
    end.

%% Scope-aware template rewriter for let/let*/par-let, propagating sequential vs parallel binder scopes.
xae_mtp_let(F, Sc, Mlex, Env) ->
    Bnds = al_nth(1, F),
    case al_null(al_pairp(al_cdr(F))) of
        true -> xae_mtp_opaque(F, Mlex, Env);
        false -> case al_truthy(xae_mtp_hole_p(Bnds)) of
            true -> [al_car(F) | [xae_mtp_hole(Bnds, Mlex, Env) | xae_mtp_list(al_cdr(al_cdr(F)), Sc, Mlex, Env)]];
            false -> case al_truthy(xae_mtp_bnds_ok(Bnds)) of
                true -> Isstar = (string:lowercase(al_str(al_car(F))) =:= "let*"),
                Br = xae_mtp_bnds_loop(Bnds, Sc, Isstar, Sc, Mlex, Env, nil),
                [al_car(F) | [al_car(Br) | xae_mtp_list(al_cdr(al_cdr(F)), al_cdr(Br), Mlex, Env)]];
                false -> xae_mtp_opaque(F, Mlex, Env)
            end
        end
    end.

%% Scope-aware template rewriter for (bind/mv-let vars producer body...), scoping vars only over body.
xae_mtp_bind_form(F, Sc, Mlex, Env) ->
    case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_truthy(xae_mtp_params_ok(al_nth(1, F)))) of
        true ->
            Pr = xae_mtp_params_loop(al_nth(1, F), Sc, Sc, Mlex, Env, nil),
            [al_car(F) | [al_car(Pr) | [xae_mtp_sub(al_nth(2, F), Sc, Mlex, Env) | xae_mtp_list(al_cdr(al_cdr(al_cdr(F))), al_cdr(Pr), Mlex, Env)]]];
        false -> xae_mtp_opaque(F, Mlex, Env)
    end.

%% Rewrites template cond clauses while preserving unquote holes and dotted tails.
xae_mtp_cond_cls(Cls, Sc, Mlex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> xae_mtp_rev_onto(Acc, Cls);
            false -> case al_truthy(xae_mtp_hole_p(Cls)) of
                true -> xae_mtp_rev_onto(Acc, xae_mtp_hole(Cls, Mlex, Env));
                false -> Cl = al_car(Cls),
                xae_mtp_cond_cls(al_cdr(Cls), Sc, Mlex, Env, [case al_truthy(xae_mtp_hole_p(Cl)) of
    true -> xae_mtp_hole(Cl, Mlex, Env);
    false -> xae_mtp_list(Cl, Sc, Mlex, Env)
end | Acc])
            end
        end
    end.

%% Rewrites template case clauses keeping datum keys opaque (holes only) and rewriting arm bodies.
xae_mtp_case_cls(Cls, Sc, Mlex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> xae_mtp_rev_onto(Acc, Cls);
            false -> case al_truthy(xae_mtp_hole_p(Cls)) of
                true -> xae_mtp_rev_onto(Acc, xae_mtp_hole(Cls, Mlex, Env));
                false -> Cl = al_car(Cls),
                xae_mtp_case_cls(al_cdr(Cls), Sc, Mlex, Env, [case al_truthy(xae_mtp_hole_p(Cl)) of
    true -> xae_mtp_hole(Cl, Mlex, Env);
    false -> case (is_list(Cl) andalso Cl =/= []) of
        true -> [xae_mtp_opaque(al_car(Cl), Mlex, Env) | xae_mtp_list(al_cdr(Cl), Sc, Mlex, Env)];
        false -> Cl
    end
end | Acc])
            end
        end
    end.

%% Iteratively detects whether a match pattern contains any unquote/unquote-splicing hole.
xae_mtp_pat_has_hole(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_truthy(xae_mtp_hole_p(al_car(Stk))) of
            true -> true;
            false -> case al_pairp(al_car(Stk)) of
                true -> xae_mtp_pat_has_hole([al_car(al_car(Stk)) | [al_cdr(al_car(Stk)) | al_cdr(Stk)]]);
                false -> xae_mtp_pat_has_hole(al_cdr(Stk))
            end
        end
    end.

%% variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
xae_mtp_pat_syms(Stk, Sc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Sc;
        false -> case is_atom(al_car(Stk)) of
            true -> S = string:lowercase(al_str(al_car(Stk))),
            case (al_null(al_car(Stk)) orelse (S =:= "_") orelse (S =:= "t")) of
                true -> xae_mtp_pat_syms(al_cdr(Stk), Sc);
                false -> xae_mtp_pat_syms(al_cdr(Stk), al_put(Sc, S, true))
            end;
            false -> case al_pairp(al_car(Stk)) of
                true -> P = al_car(Stk),
                case (is_atom(al_car(P)) andalso ((string:lowercase(al_str(al_car(P))) =:= "quote") orelse (string:lowercase(al_str(al_car(P))) =:= "__xa_vec_lit"))) of
                    true -> xae_mtp_pat_syms(al_cdr(Stk), Sc);
                    false ->
                        xae_mtp_pat_syms([case is_atom(al_car(P)) of
    true -> al_cdr(P);
    false -> al_car(P)
end | [case is_atom(al_car(P)) of
    true -> nil;
    false -> al_cdr(P)
end | al_cdr(Stk)]], Sc)
                end;
                false -> xae_mtp_pat_syms(al_cdr(Stk), Sc)
            end
        end
    end.

%% Rewrites template match/recv-match clauses (including :after and hole-carrying patterns) with per-arm scopes.
xae_mtp_match_cls(Cls, Isrecv, Sc, Mlex, Env, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> xae_mtp_rev_onto(Acc, Cls);
            false -> case al_truthy(xae_mtp_hole_p(Cls)) of
                true -> xae_mtp_rev_onto(Acc, xae_mtp_hole(Cls, Mlex, Env));
                false -> Cl = al_car(Cls),
                xae_mtp_match_cls(al_cdr(Cls), Isrecv, Sc, Mlex, Env, [case al_truthy(xae_mtp_hole_p(Cl)) of
    true -> xae_mtp_hole(Cl, Mlex, Env);
    false -> case al_null((is_list(Cl) andalso Cl =/= [])) of
        true -> Cl;
        false -> case (al_truthy(Isrecv) andalso al_pairp(al_car(Cl)) andalso is_atom(al_car(al_car(Cl))) andalso (string:lowercase(al_str(al_car(al_car(Cl)))) =:= ":after") andalso al_pairp(al_cdr(al_car(Cl)))) of
            true -> [[al_car(al_car(Cl)), xae_mtp_sub(al_nth(1, al_car(Cl)), Sc, Mlex, Env)] | xae_mtp_list(al_cdr(Cl), Sc, Mlex, Env)];
            false -> case al_truthy(xae_mtp_pat_has_hole([al_car(Cl)])) of
                true -> [xae_mtp_opaque(al_car(Cl), Mlex, Env) | xae_mtp_list(al_cdr(Cl), xae_mtp_pat_syms([al_car(Cl)], Sc), Mlex, Env)];
                false -> Pr = xae_mod_pat_eval(al_car(Cl), nil, Env, Sc),
                [al_car(Pr) | xae_mtp_list(al_cdr(Cl), al_cdr(Pr), Mlex, Env)]
            end
        end
    end
end | Acc])
            end
        end
    end.

%% Qualifies a macro-template call head, rewriting unshadowed xa-try/error builtins to unshadowable __xa_b_* aliases.
xae_mtp_call_head(S, Sc, Env) ->
    R = xae_mtp_sym(S, Sc, Env),
    case (is_atom(R) andalso (R =:= S) andalso (not (S =:= nil orelse S =:= []))) of
        true ->
            Nm = string:lowercase(al_str(S)),
            case (al_null(maps:is_key(Nm, Sc)) andalso ((Nm =:= "xa-try") orelse (Nm =:= "error"))) of
                true -> al_sym(("__xa_b_" ++ Nm));
                false -> R
            end;
        false -> R
    end.

%% Main scope-aware quasiquote template rewriter qualifying free module symbols without capturing template binders.
xae_mtp_expr(F, Sc, Mlex, Env) ->
    case (is_tuple(F) andalso element(1, F) =:= al_vec) of
        true -> xae_mtp_opaque(F, Mlex, Env);
        false -> case al_null((is_list(F) andalso F =/= [])) of
            true -> case (is_atom(F) andalso (not (F =:= nil orelse F =:= []))) of
                true -> xae_mtp_sym(F, Sc, Env);
                false -> F
            end;
            false -> case al_truthy(xae_mtp_hole_p(F)) of
                true -> xae_mtp_hole(F, Mlex, Env);
                false -> case al_null(xae_proper_list_p(F)) of
                    true -> xae_mtp_opaque(F, Mlex, Env);
                    false -> case al_null(is_atom(al_car(F))) of
                        true -> xae_mtp_list(F, Sc, Mlex, Env);
                        false -> Hn = string:lowercase(al_str(al_car(F))),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "quasiquote") orelse (Hn =:= "unquote") orelse (Hn =:= "unquote-splicing") orelse (Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type") orelse (Hn =:= "module") orelse (Hn =:= "import") orelse (Hn =:= "export")) of
                            true -> xae_mtp_opaque(F, Mlex, Env);
                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                                true -> xae_mtp_let(F, Sc, Mlex, Env);
                                false -> case (Hn =:= "lambda") of
                                    true -> xae_mtp_lambda(F, Sc, Mlex, Env);
                                    false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                                        true -> xae_mtp_bind_form(F, Sc, Mlex, Env);
                                        false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "defmacro")) of
                                            true -> xae_mtp_def(F, Sc, Mlex, Env);
                                            false -> case (Hn =:= "cond") of
                                                true -> [al_car(F) | xae_mtp_cond_cls(al_cdr(F), Sc, Mlex, Env, nil)];
                                                false -> case (Hn =:= "case") of
                                                    true -> case al_pairp(al_cdr(F)) of
                                                        true -> [al_car(F) | [xae_mtp_sub(al_nth(1, F), Sc, Mlex, Env) | xae_mtp_case_cls(al_cdr(al_cdr(F)), Sc, Mlex, Env, nil)]];
                                                        false -> F
                                                    end;
                                                    false -> case (Hn =:= "match") of
                                                        true -> case al_pairp(al_cdr(F)) of
                                                            true -> [al_car(F) | [xae_mtp_sub(al_nth(1, F), Sc, Mlex, Env) | xae_mtp_match_cls(al_cdr(al_cdr(F)), nil, Sc, Mlex, Env, nil)]];
                                                            false -> F
                                                        end;
                                                        false -> case (Hn =:= "recv-match") of
                                                            true -> [al_car(F) | xae_mtp_match_cls(al_cdr(F), true, Sc, Mlex, Env, nil)];
                                                            false -> case ((Hn =:= "if") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn") orelse (Hn =:= "__xa_while") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values") orelse (Hn =:= "with-arena") orelse (Hn =:= "future") orelse (Hn =:= "->>")) of
                                                                true -> [al_car(F) | xae_mtp_list(al_cdr(F), Sc, Mlex, Env)];
                                                                false -> [xae_mtp_call_head(al_car(F), Sc, Env) | xae_mtp_list(al_cdr(F), Sc, Mlex, Env)]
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

%% names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
xae_mtp_def_names(Stk, Sc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Sc;
        false -> case al_null(al_pairp(al_car(Stk))) of
            true -> xae_mtp_def_names(al_cdr(Stk), Sc);
            false -> X = al_car(Stk),
            Hd = al_car(X),
            Hn = case is_atom(Hd) of
                true -> string:lowercase(al_str(Hd));
                false -> ""
            end,
            Dnm = case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "defmacro")) andalso al_pairp(al_cdr(X))) of
                true -> xae_def_hdr_name(al_nth(1, X));
                false -> nil
            end,
            Sc2 = case (not (Dnm =:= nil orelse Dnm =:= [])) of
                true -> al_put(Sc, string:lowercase(al_str(Dnm)), true);
                false -> Sc
            end,
            xae_mtp_def_names([al_car(X) | [al_cdr(X) | al_cdr(Stk)]], Sc2)
        end
    end.

%% Entry point for hygienic module template rewriting, pre-seeding scope with use-site def names in the template.
xae_mod_tpl_root(Form, Mlex, Env) ->
    xae_mtp_expr(Form, xae_mtp_def_names([Form], #{}), Mlex, Env).

%% Rewrites expressions inside unquote holes within a quasiquoted vector literal.
xae_mod_rw_qq_vec(V, I, N, Depth, Lex, Env, Acc) ->
    case (I >= N) of
        true -> al_apply(vec, lists:reverse(Acc));
        false -> xae_mod_rw_qq_vec(V, al_wrap((I + 1)), N, Depth, Lex, Env, [xae_mod_rw_qq(al_at(V, I), Depth, Lex, Env) | Acc])
    end.

%% Non-template quasiquote rewriter that leaves template data untouched and rewrites only depth-0 unquote holes.
xae_mod_rw_qq(Form, Depth, Lex, Env) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xae_mod_rw_qq_vec(Form, 0, al_len(Form), Depth, Lex, Env, nil);
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> Form;
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso ((string:lowercase(al_str(Hd)) =:= "unquote") orelse (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true -> [Hd, xae_mod_rw_expr(al_car(Tl), Lex, Env)];
                    false -> [Hd, xae_mod_rw_qq(al_car(Tl), al_wrap((Depth - 1)), Lex, Env)]
                end;
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                    true -> [Hd, xae_mod_rw_qq(al_car(Tl), al_wrap((Depth + 1)), Lex, Env)];
                    false -> [xae_mod_rw_qq(Hd, Depth, Lex, Env) | xae_mod_rw_qq(Tl, Depth, Lex, Env)]
                end
            end
        end
    end.

%% macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
%% macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
xae_mod_rw_csym(S, Lex, Env, Callp) ->
    R = xae_mod_rw_sym(S, Lex, nil, Env),
    case (al_truthy(Callp) andalso (al_len(Env) > 10) andalso (not al_null(al_at(Env, 7))) andalso (not al_null(al_at(Env, 0))) andalso is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
        true ->
            Nm = string:lowercase(al_str(S)),
            case ((not maps:is_key(Nm, Lex)) andalso maps:is_key(Nm, al_at(Env, 10)) andalso (string:lowercase(al_str(R)) =:= (al_at(Env, 0) ++ "/" ++ Nm))) of
                true -> al_sym((al_at(Env, 0) ++ "/__xa_mh_" ++ Nm));
                false -> R
            end;
        false -> R
    end.

%% Rewrites a module expression, qualifying free symbols, handling hygienic macro templates, and rejecting pure violations.
xae_mod_rw_expr(Expr, Lex, Env) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true ->
            case is_atom(Expr) of
                true -> xae_mod_rw_csym(Expr, Lex, Env, true);
                false -> Expr
            end;
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case (not is_atom(Hd)) of
                true -> xae_mod_rw_exprs(Expr, Lex, Env);
                false ->
                    Hn = string:lowercase(al_str(Hd)),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> case ((Hn =:= "quote") andalso (al_len(Env) > 7) andalso (not al_null(al_at(Env, 7))) andalso (is_list(Args) andalso Args =/= []) andalso al_truthy(xae_mfl_memq(Expr, al_at(Env, 8)))) of
                            true -> [Hd, xae_mtp_sym(al_car(Args), #{}, Env)];
                            false -> Expr
                        end;
                        false -> case (Hn =:= "quasiquote") of
                            true -> case (not ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)))) of
                                true -> xae_raise("Malformed quasiquote: expects 1 argument");
                                false ->
                                    [Hd, case ((al_len(Env) > 7) andalso (not al_null(al_at(Env, 7))) andalso al_truthy(xae_mfl_memq(Expr, al_at(Env, 8)))) of
    true -> xae_mod_tpl_root(al_car(Args), Lex, Env);
    false -> xae_mod_rw_qq(al_car(Args), 0, Lex, Env)
end]
                            end;
                            false -> case (Hn =:= "module") of
                                true -> xae_raise("Module error: module must be at top level");
                                false -> case (Hn =:= "import") of
                                    true -> xae_raise("Module error: import must be at top level");
                                    false -> case (Hn =:= "type") of
                                        true -> xae_raise("Type error: type alias declaration must be at top level or inside a module");
                                        false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
                                            true -> Br = xae_mod_rw_let_bnds(al_car(Args), Lex, Lex, (Hn =:= "let*"), Env, nil),
                                            Rbnds = al_car(Br),
                                            Blex = al_cdr(Br),
                                            [Hd | [Rbnds | xae_mod_rw_exprs(al_cdr(Args), Blex, Env)]];
                                            false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                true -> Nlex = xae_mod_add_syms_lex(al_car(Args), Lex),
                                                [Hd | [al_car(Args) | [xae_mod_rw_expr(al_car(al_cdr(Args)), Lex, Env) | xae_mod_rw_exprs(al_cdr(al_cdr(Args)), Nlex, Env)]]];
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Pr = xae_mod_rw_params(al_car(Args), Lex, Env),
                                                    [Hd | [al_car(Pr) | xae_mod_rw_exprs(al_cdr(Args), al_cdr(Pr), Env)]];
                                                    false -> case (Hn =:= "case") of
                                                        true -> [Hd | [xae_mod_rw_expr(al_car(Args), Lex, Env) | xae_mod_rw_case_cls(al_cdr(Args), Lex, Env, nil)]];
                                                        false -> case (Hn =:= "cond") of
                                                            true -> [Hd | xae_mod_rw_cond_cls(Args, Lex, Env, nil)];
                                                            false -> case (Hn =:= "match") of
                                                                true -> [Hd | [xae_mod_rw_expr(al_car(Args), Lex, Env) | xae_mod_rw_match_cls(al_cdr(Args), nil, Lex, Env, nil)]];
                                                                false -> case (Hn =:= "recv-match") of
                                                                    true -> [Hd | xae_mod_rw_match_cls(Args, true, Lex, Env, nil)];
                                                                    false -> case ((Hn =:= "if") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values") orelse (Hn =:= "with-arena") orelse (Hn =:= "future") orelse (Hn =:= "->>")) of
                                                                        true -> [Hd | xae_mod_rw_exprs(Args, Lex, Env)];
                                                                        false -> case ((Hn =:= "setq") orelse (Hn =:= "defvar") orelse (Hn =:= "while")) of
                                                                            true -> xae_raise(("Pure error: Alien is strictly pure; " ++ Hn ++ " is not supported"));
                                                                            false -> Nhd = xae_mod_rw_csym(Hd, Lex, Env, xae_mfl_memq(Expr, al_at(Env, 8))),
                                                                            [Nhd | xae_mod_rw_exprs(Args, Lex, Env)]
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

%% Tail-recursively applies xae-mod-rw-expr across a list of expressions.
xae_mod_rw_exprs_loop(Xs, Lex, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_mod_rw_exprs_loop(al_cdr(Xs), Lex, Env, [xae_mod_rw_expr(al_car(Xs), Lex, Env) | Acc])
    end.

%% Rewrites a list of module expressions under the current lexical shadowing map.
xae_mod_rw_exprs(Xs, Lex, Env) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> xae_mod_rw_exprs_loop(Xs, Lex, Env, nil)
    end.

%% Merges local module type arities with exported types brought in via unqualified imports.
% -spec xae_mod_all_types_map(list()) -> xae_str_int_map().
xae_mod_all_types_map(Env) ->
    Typmap = al_at(Env, 2),
    Unqual = al_at(Env, 4),
    Modmap = al_at(Env, 6),
    xae_mod_collect_typs_unqual(maps:keys(Unqual), Unqual, Modmap, Typmap).

%% Populates a type-arity map with every unqualified-imported symbol that names an exported struct or data type.
% -spec xae_mod_collect_typs_unqual(xae_str_list(), #{string() => xae_str_pair()}, #{string() => list()}, xae_str_int_map()) -> xae_str_int_map().
xae_mod_collect_typs_unqual(Ks, Unqual, Modmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            Tmod = al_car(maps:get(K, Unqual, nil)),
            case al_truthy(xae_mod_is_exported_type_p(Tmod, K, Modmap)) of
                true ->
                    Mrec = maps:get(Tmod, Modmap, nil),
                    Ar0 = case (Mrec =:= nil orelse Mrec =:= []) of
                        true -> 0;
                        false -> maps:get(K, al_at(Mrec, 2), nil)
                    end,
                    Ar = case is_number(Ar0) of
                        true -> Ar0;
                        false -> 0
                    end,
                    xae_mod_collect_typs_unqual(al_cdr(Ks), Unqual, Modmap, al_put(Acc, K, Ar));
                false -> xae_mod_collect_typs_unqual(al_cdr(Ks), Unqual, Modmap, Acc)
            end
    end.

%% Resolves the generic parameter arity of a local or alias/module-qualified type name.
xae_mod_lookup_type_arity(Hs, Typs, Aliases, Modmap) ->
    Sl = xae_mod_last_slash(Hs, 0, -1),
    case ((Sl > 0) andalso (al_wrap((Sl + 1)) < al_len(Hs))) of
        true ->
            Pfx = al_sub(Hs, 0, Sl),
            Mem = al_sub(Hs, al_wrap((Sl + 1)), al_len(Hs)),
            Ah = case (Aliases =:= nil orelse Aliases =:= []) of
                true -> nil;
                false -> maps:get(Pfx, Aliases, nil)
            end,
            Tm = case (Ah =:= nil orelse Ah =:= []) of
                true -> Pfx;
                false -> al_at(Ah, 0)
            end,
            Mrec = case (Modmap =:= nil orelse Modmap =:= []) of
                true -> nil;
                false -> maps:get(Tm, Modmap, nil)
            end,
            case (Mrec =:= nil orelse Mrec =:= []) of
                true -> nil;
                false -> maps:get(Mem, al_at(Mrec, 2), nil)
            end;
        false -> maps:get(Hs, Typs, nil)
    end.

%% Checks that every argument in a module-level compound type expression is a valid type expression.
xae_mod_type_expr_list_p(Xs, Typs, Aliases, Modmap, Tpset) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xae_mod_type_expr_p(al_car(Xs), Typs, Aliases, Modmap, Tpset))) of
            true -> xae_mod_type_expr_list_p(al_cdr(Xs), Typs, Aliases, Modmap, Tpset);
            false -> nil
        end
    end.

%% Module-pass predicate distinguishing valid type expressions from return-type refinement pairs (T pred).
xae_mod_type_expr_p(Expr, Typs, Aliases, Modmap, Tpset) ->
    case is_atom(Expr) of
        true -> Ls = xae_unbang_type_str(Expr),
        case xae_known_type_sym_p(Expr) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case case al_truthy(xae_sym_bang_p(Expr)) of true -> xae_type_fbip_base_p(Ls); false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case maps:is_key(string:lowercase(al_str(Expr)), Tpset) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> begin
            Ar = xae_mod_lookup_type_arity(Ls, Typs, Aliases, Modmap),
            ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar =:= 0))
        end end end end;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso (xae_proper_list_len_loop(Expr, 0) >= 0) andalso is_atom(al_car(Expr)) andalso (not al_null(al_car(Expr))) andalso (not (al_car(Expr) =:= true))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            RawS = string:lowercase(al_str(Hd)),
            IsBang = xae_sym_bang_p(Hd),
            S = xae_unbang_type_str(Hd),
            N = xae_proper_list_len_loop(Args, 0),
            case (al_truthy(IsBang) andalso (S =:= "vec")) of
                true -> case (N =:= 1) of true -> xae_mod_type_expr_p(al_car(Args), Typs, Aliases, Modmap, Tpset); false -> nil end;
                false -> case (al_truthy(IsBang) andalso (S =:= "map")) of
                    true -> case (N =:= 2) of true -> xae_mod_type_expr_list_p(Args, Typs, Aliases, Modmap, Tpset); false -> nil end;
                    false -> case al_truthy(IsBang) of
                        true -> nil;
                        false -> case ((S =:= "list") orelse (S =:= "vec") orelse (S =:= "pvec")) of
                            true -> case (N =:= 1) of true -> xae_mod_type_expr_p(al_car(Args), Typs, Aliases, Modmap, Tpset); false -> nil end;
                            false -> case ((S =:= "map") orelse (S =:= "pair")) of
                                true -> case (N =:= 2) of true -> xae_mod_type_expr_list_p(Args, Typs, Aliases, Modmap, Tpset); false -> nil end;
                                false -> case (S =:= "values") of
                                    true -> xae_mod_type_expr_list_p(Args, Typs, Aliases, Modmap, Tpset);
                                    false -> case (S =:= "struct") of
                                        true -> case (N =:= 1) of true -> xae_mod_type_expr_p(al_car(Args), Typs, Aliases, Modmap, Tpset); false -> nil end;
                                        false -> case ((S =:= "fn") orelse (S =:= "function")) of
                                            true -> case (N =:= 2) of true -> case (xae_proper_list_len_loop(al_car(Args), 0) >= 0) of true -> case al_truthy(xae_mod_type_expr_list_p(al_car(Args), Typs, Aliases, Modmap, Tpset)) of true -> xae_mod_type_expr_p(al_car(al_cdr(Args)), Typs, Aliases, Modmap, Tpset); false -> nil end; false -> nil end; false -> nil end;
                                            false -> Ar_1 = xae_mod_lookup_type_arity(RawS, Typs, Aliases, Modmap),
                                            case (not (Ar_1 =:= nil orelse Ar_1 =:= [])) of true -> case (Ar_1 > 0) of true -> case (N =:= Ar_1) of true -> xae_mod_type_expr_list_p(Args, Typs, Aliases, Modmap, Tpset); false -> nil end; false -> nil end; false -> nil end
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
    end.

%% Rewrites a function's -> return type and optional refinement predicate (binding result in scope).
xae_mod_rw_ret_sig(Rawret, Lex, Env) ->
    Typs = xae_mod_all_types_map(Env),
    Aliases = al_at(Env, 5),
    Modmap = al_at(Env, 6),
    Tpset = xae_mod_env_tpset(Env),
    case ((is_list(Rawret) andalso Rawret =/= []) andalso (xae_proper_list_len_loop(Rawret, 0) =:= 2)) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            ResTp = maps:is_key("result", Tpset),
            HasRes = case (not al_truthy(ResTp)) of true -> xae_ret_mentions_result_p(P0); false -> nil end,
            case ((not al_truthy(ResTp)) andalso (P0 =:= result)) of
                true -> [xae_mod_rw_type(T0, Tpset, Env), xae_mod_rw_expr(P0, al_put(Lex, "result", true), Env)];
                false -> case (not (is_list(P0) andalso P0 =/= [])) of
                    true -> xae_mod_rw_type(Rawret, Tpset, Env);
                    false -> case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                        true -> Ts = string:lowercase(al_str(T0)),
                        case ((Ts =:= "values") orelse (Ts =:= "fn") orelse (Ts =:= "function") orelse (Ts =:= "struct")) of
                            true -> xae_mod_rw_type(Rawret, Tpset, Env);
                            false -> case ((Ts =:= "list") orelse (Ts =:= "vec") orelse (Ts =:= "pvec") orelse (Ts =:= "!vec") orelse (Ts =:= "map") orelse (Ts =:= "!map") orelse (Ts =:= "pair")) of
                                true -> case (al_truthy(HasRes) orelse al_truthy(xae_ret_pred_head_p(P0))) of
                                    true -> [xae_mod_rw_type(T0, Tpset, Env), xae_mod_rw_expr(P0, al_put(Lex, "result", true), Env)];
                                    false -> xae_mod_rw_type(Rawret, Tpset, Env)
                                end;
                                false -> Ar = xae_mod_lookup_type_arity(Ts, Typs, Aliases, Modmap),
                                case ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar > 0)) of
                                    true -> case ((Ar =:= 1) andalso (not al_truthy(HasRes)) andalso al_truthy(xae_mod_type_expr_p(P0, Typs, Aliases, Modmap, Tpset))) of
                                        true -> xae_mod_rw_type(Rawret, Tpset, Env);
                                        false -> case al_truthy(HasRes) of
                                            true -> [xae_mod_rw_type(T0, Tpset, Env), xae_mod_rw_expr(P0, al_put(Lex, "result", true), Env)];
                                            false -> xae_mod_rw_type(Rawret, Tpset, Env)
                                        end
                                    end;
                                    false -> case al_truthy(xae_mod_type_expr_p(Rawret, Typs, Aliases, Modmap, Tpset)) of
                                        true -> xae_mod_rw_type(Rawret, Tpset, Env);
                                        false -> [xae_mod_rw_type(T0, Tpset, Env), xae_mod_rw_expr(P0, al_put(Lex, "result", true), Env)]
                                    end
                                end
                            end
                        end;
                        false -> [xae_mod_rw_type(T0, Tpset, Env), xae_mod_rw_expr(P0, al_put(Lex, "result", true), Env)]
                    end
                end
            end;
        false -> xae_mod_rw_type(Rawret, Tpset, Env)
    end.

%% Rewrites leading requires/decreases/ensures contract clauses (binding result in ensures) followed by body forms.
xae_mod_rw_contracts_body(Xs, Lex, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Xs),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "ensures") of
                        true -> xae_mod_rw_contracts_body(al_cdr(Xs), Lex, Env, [[al_car(F) | xae_mod_rw_exprs(al_cdr(F), al_put(Lex, "result", true), Env)] | Acc]);
                        false -> case ((Hn =:= "requires") orelse (Hn =:= "decreases")) of
                            true -> xae_mod_rw_contracts_body(al_cdr(Xs), Lex, Env, [[al_car(F) | xae_mod_rw_exprs(al_cdr(F), Lex, Env)] | Acc]);
                            false -> (lists:reverse(Acc) ++ xae_mod_rw_exprs(Xs, Lex, Env))
                        end
                    end;
                false -> (lists:reverse(Acc) ++ xae_mod_rw_exprs(Xs, Lex, Env))
            end
    end.

%% the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
xae_mod_env_mt(Env) ->
    al_vec([al_at(Env, 0), al_at(Env, 1), al_at(Env, 2), al_at(Env, 3), al_at(Env, 4), al_at(Env, 5), al_at(Env, 6), true, al_at(Env, 8), al_at(Env, 9), al_at(Env, 10), xae_mod_env_tpset(Env)]).

%% names of the module's function definitions that some flowing position names (they get a macro-time copy)
xae_mfl_copyset(Forms, Fv, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            xae_mfl_copyset(al_cdr(Forms), Fv, begin
    Dnm = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_truthy(begin
    Hn = string:lowercase(al_str(al_car(F))),
    ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local"))
end)) of
        true -> xae_def_hdr_name(al_car(al_cdr(F)));
        false -> nil
    end,
    case ((not (Dnm =:= nil orelse Dnm =:= [])) andalso maps:is_key(string:lowercase(al_str(Dnm)), Fv)) of
        true -> al_put(Acc, string:lowercase(al_str(Dnm)), true);
        false -> Acc
    end
end)
    end.

%% Rewrites a def/defun/def-/defun-local definition, qualifying its name, params, return sig, contracts, and body.
xae_mod_rw_def_form(F, Env) ->
    Curmod = al_at(Env, 0),
    Hdr = al_car(al_cdr(F)),
    Hinfo = xae_parse_fn_hdr(Hdr),
    Fnm = al_at(Hinfo, 0),
    Tparams = al_at(Hinfo, 1),
    Tpset = al_at(Hinfo, 2),
    Nfnm = case (Curmod =:= nil orelse Curmod =:= []) of
        true -> Fnm;
        false -> al_sym((Curmod ++ "/" ++ string:lowercase(al_str(Fnm))))
    end,
    Nhdr = case (Tparams =:= nil orelse Tparams =:= []) of
        true -> Nfnm;
        false -> [Nfnm | al_cdr(Hdr)]
    end,
    Env1 = xae_mod_env_with_tpset(Env, Tpset),
    Pr = xae_mod_rw_params(al_nth(2, F), #{}, Env1),
    Nparams = al_car(Pr),
    Lex0 = al_cdr(Pr),
    After = al_cdr(al_cdr(al_cdr(F))),
    Hasret = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->")),
    Nret = case al_truthy(Hasret) of
        true -> xae_mod_rw_ret_sig(al_car(al_cdr(After)), Lex0, Env1);
        false -> nil
    end,
    After1 = case al_truthy(Hasret) of
        true -> al_cdr(al_cdr(After));
        false -> After
    end,
    Hascap = case (is_list(After1) andalso After1 =/= []) of true -> case al_pairp(al_cdr(After1)) of true -> case xae_sym_bang_p(al_car(After1)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_pairp(al_car(After1)) of true -> xae_sym_bang_p(al_car(al_car(After1))); false -> nil end end; false -> nil end; false -> nil end,
    Rawcap = case al_truthy(Hascap) of
        true -> al_car(After1);
        false -> nil
    end,
    Rem = case al_truthy(Hascap) of
        true -> al_cdr(After1);
        false -> After1
    end,
    Nbody = xae_mod_rw_contracts_body(Rem, Lex0, Env1, nil),
    Withcap = case al_truthy(Hascap) of
        true -> [Rawcap | Nbody];
        false -> Nbody
    end,
    Nrest = case al_truthy(Hasret) of
        true -> ['->' | [Nret | Withcap]];
        false -> Withcap
    end,
    [al_car(F) | [Nhdr | [Nparams | Nrest]]].

%% Rewrites field type annotations inside a module struct or ADT variant declaration.
xae_mod_rw_struct_fields(Fields, Tpset, Env, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Fields),
            case ((is_list(Sp) andalso Sp =/= []) andalso al_pairp(al_cdr(Sp))) of
                true -> xae_mod_rw_struct_fields(al_cdr(Fields), Tpset, Env, [[al_car(Sp), xae_mod_rw_type(al_car(al_cdr(Sp)), Tpset, Env)] | Acc]);
                false -> xae_mod_rw_struct_fields(al_cdr(Fields), Tpset, Env, [Sp | Acc])
            end
    end.

%% Rewrites ADT variant constructors and field types, qualifying variant names with the enclosing module.
xae_mod_rw_data_vars(Vars, Curmod, Tpset, Env, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Vars),
            case is_atom(V) of
                true ->
                    Vn = string:lowercase(al_str(V)),
                    Nv = case (Curmod =:= nil orelse Curmod =:= []) of
                        true -> V;
                        false -> al_sym((Curmod ++ "/" ++ Vn))
                    end,
                    xae_mod_rw_data_vars(al_cdr(Vars), Curmod, Tpset, Env, [Nv | Acc]);
                false ->
                    Vn_1 = string:lowercase(al_str(al_car(V))),
                    Nv_1 = case (Curmod =:= nil orelse Curmod =:= []) of
                        true -> al_car(V);
                        false -> al_sym((Curmod ++ "/" ++ Vn_1))
                    end,
                    Rfs = xae_mod_rw_struct_fields(al_cdr(V), Tpset, Env, nil),
                    xae_mod_rw_data_vars(al_cdr(Vars), Curmod, Tpset, Env, [[Nv_1 | Rfs] | Acc])
            end
    end.

%% Qualifies a bare or generic struct/data header type name with the enclosing module prefix.
xae_mod_rw_top_hdr(Hdr, Curmod) ->
    case (Curmod =:= nil orelse Curmod =:= []) of
        true -> Hdr;
        false -> case is_atom(Hdr) of
            true -> al_sym((Curmod ++ "/" ++ string:lowercase(al_str(Hdr))));
            false -> [al_sym((Curmod ++ "/" ++ string:lowercase(al_str(al_car(Hdr))))) | al_cdr(Hdr)]
        end
    end.

%% the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
xae_mod_rw_def_copy(F, Env) ->
    Curmod = al_at(Env, 0),
    Hdr = al_car(al_cdr(F)),
    Fnm = xae_def_hdr_name(Hdr),
    Lowfn = case (Fnm =:= nil orelse Fnm =:= []) of
        true -> "";
        false -> string:lowercase(al_str(Fnm))
    end,
    case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso (not (Fnm =:= nil orelse Fnm =:= [])) andalso (al_len(Env) > 10) andalso maps:is_key(Lowfn, al_at(Env, 10))) of
        true ->
            Mhsym = al_sym(("__xa_mh_" ++ Lowfn)),
            Mhhdr = case (is_list(Hdr) andalso Hdr =/= []) of
                true -> [Mhsym | al_cdr(Hdr)];
                false -> Mhsym
            end,
            Cf = xae_mod_rw_def_form([al_car(F) | [Mhhdr | al_cdr(al_cdr(F))]], xae_mod_env_mt(Env)),
            ['defun-local' | al_cdr(Cf)];
        false -> nil
    end.

%% Flattens modules and imports into top-level qualified forms, emitting macro-time helper copies and __xa_mod_top wrappers.
xae_mod_rw_top_list(Forms, Env, Stk, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            case (Stk =:= nil orelse Stk =:= []) of
                true -> lists:reverse(Acc);
                false ->
                    Top = al_car(Stk),
                    xae_mod_rw_top_list(al_cdr(Top), al_car(Top), al_cdr(Stk), Acc)
            end;
        false ->
            F = al_car(Forms),
            Curmod = al_at(Env, 0),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "module") of
                        true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        Mrec = maps:get(Mname, al_at(Env, 6), nil),
                        Mfl = xae_mfl_module(al_cdr(al_cdr(F))),
                        Menv = al_vec([Mname, al_at(Mrec, 1), al_at(Mrec, 2), al_at(Mrec, 3), #{}, #{}, al_at(Env, 6), nil, al_cdr(Mfl), al_car(Mfl), case (al_len(al_car(Mfl)) =:= 0) of
    true -> #{};
    false -> xae_mfl_copyset(al_cdr(al_cdr(F)), al_car(Mfl), #{})
end]),
                        xae_mod_rw_top_list(al_cdr(al_cdr(F)), Menv, [[Env | al_cdr(Forms)] | Stk], Acc);
                        false -> case (Hn =:= "import") of
                            true -> Res = xae_mod_process_import(F, Curmod, al_at(Env, 1), al_at(Env, 4), al_at(Env, 5), al_at(Env, 6)),
                            Nenv = al_vec([Curmod, al_at(Env, 1), al_at(Env, 2), al_at(Env, 3), al_car(Res), al_cdr(Res), al_at(Env, 6), nil, al_at(Env, 8), al_at(Env, 9), al_at(Env, 10)]),
                            xae_mod_rw_top_list(al_cdr(Forms), Nenv, Stk, Acc);
                            false -> case (Hn =:= "export") of
                                true -> case (Curmod =:= nil orelse Curmod =:= []) of
                                    true -> xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [F | Acc]);
                                    false -> xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, Acc)
                                end;
                                false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                                    true -> Cp = xae_mod_rw_def_copy(F, Env),
                                    xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, case (Cp =:= nil orelse Cp =:= []) of
    true -> [xae_mod_rw_def_form(F, Env) | Acc];
    false -> [Cp | [xae_mod_rw_def_form(F, Env) | Acc]]
end);
                                    false -> case (Hn =:= "defmacro") of
                                        true -> case ((not al_truthy(xae_proper_list_p(F))) orelse (xae_proper_list_len_loop(F, 0) < 4) orelse (not is_atom(al_car(al_cdr(F))))) of
                                            true -> xae_raise("Malformed defmacro");
                                            false ->
                                                Fnm = al_car(al_cdr(F)),
                                                Nfnm = case (Curmod =:= nil orelse Curmod =:= []) of
                                                    true -> Fnm;
                                                    false -> al_sym((Curmod ++ "/" ++ string:lowercase(al_str(Fnm))))
                                                end,
                                                Ps = al_nth(2, F),
                                                Mlex = xae_mac_bind_ps(Ps, #{}),
                                                Menv2 = case (Curmod =:= nil orelse Curmod =:= []) of
                                                    true -> Env;
                                                    false -> xae_mod_env_mt(Env)
                                                end,
                                                Nbody = xae_mod_rw_exprs(al_cdr(al_cdr(al_cdr(F))), Mlex, Menv2),
                                                xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [[defmacro | [Nfnm | [Ps | Nbody]]] | Acc])
                                        end;
                                        false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
                                            true -> Hinfo = xae_parse_type_hdr(al_car(al_cdr(F)), "Struct error"),
                                            Tpset = xae_tparam_set(al_at(Hinfo, 2), #{}),
                                            Typs = xae_mod_all_types_map(Env),
                                            Fields = xae_mod_raw_struct_fields(al_cdr(al_cdr(F)), Tpset, Typs),
                                            Nhdr = xae_mod_rw_top_hdr(al_car(al_cdr(F)), Curmod),
                                            Nfs = xae_mod_rw_struct_fields(Fields, Tpset, Env, nil),
                                            xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [[al_car(F) | [Nhdr | Nfs]] | Acc]);
                                            false -> case (Hn =:= "data") of
                                                true -> Hinfo_1 = xae_parse_type_hdr(al_car(al_cdr(F)), "Data error"),
                                                Tpset_1 = xae_tparam_set(al_at(Hinfo_1, 2), #{}),
                                                Nhdr_1 = xae_mod_rw_top_hdr(al_car(al_cdr(F)), Curmod),
                                                Nvs = xae_mod_rw_data_vars(al_cdr(al_cdr(F)), Curmod, Tpset_1, Env, nil),
                                                xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [[data | [Nhdr_1 | Nvs]] | Acc]);
                                                false -> case (Hn =:= "type") of
                                                    true -> case (not (xae_proper_list_len_loop(F, 0) =:= 3)) of
                                                        true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
                                                        false ->
                                                            Hinfo_2 = xae_parse_type_alias_hdr(al_car(al_cdr(F))),
                                                            Tpset_2 = xae_tparam_set(al_at(Hinfo_2, 2), #{}),
                                                            Nhdr_2 = xae_mod_rw_top_hdr(al_car(al_cdr(F)), Curmod),
                                                            Nrhs = xae_mod_rw_type(al_nth(2, F), Tpset_2, Env),
                                                            xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [[type, Nhdr_2, Nrhs] | Acc])
                                                    end;
                                                    false -> case (Hn =:= "defvar") of
                                                        true -> xae_raise("Pure error: Alien is strictly pure; defvar is not supported");
                                                        false -> Rw = xae_mod_rw_expr(F, #{}, Env),
                                                        Outf = case (Curmod =:= nil orelse Curmod =:= []) of
                                                            true -> Rw;
                                                            false -> ['__xa_mod_top', Curmod, Rw]
                                                        end,
                                                        xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [Outf | Acc])
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end;
                false ->
                    Rw_1 = xae_mod_rw_expr(F, #{}, Env),
                    Outf_1 = case (Curmod =:= nil orelse Curmod =:= []) of
                        true -> Rw_1;
                        false -> ['__xa_mod_top', Curmod, Rw_1]
                    end,
                    xae_mod_rw_top_list(al_cdr(Forms), Env, Stk, [Outf_1 | Acc])
            end
    end.

%% Records all non-exported module definitions as qualified private keys mapped to their owning module.
% -spec xae_mod_add_privs_for(string(), xae_str_list(), xae_str_set(), xae_str_map()) -> xae_str_map().
xae_mod_add_privs_for(Mname, Ks, Expmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            D = al_car(Ks),
            case maps:is_key(D, Expmap) of
                true -> xae_mod_add_privs_for(Mname, al_cdr(Ks), Expmap, Acc);
                false -> xae_mod_add_privs_for(Mname, al_cdr(Ks), Expmap, al_put(Acc, (Mname ++ "/" ++ D), Mname))
            end
    end.

%% Builds the global map of private qualified module symbols used to enforce encapsulation after macro expansion.
% -spec xae_mod_build_privmap_loop(xae_str_list(), #{string() => list()}, xae_str_map()) -> xae_str_map().
xae_mod_build_privmap_loop(Mns, Modmap, Acc) ->
    case (Mns =:= nil orelse Mns =:= []) of
        true -> Acc;
        false ->
            Mn = al_car(Mns),
            Mrec = maps:get(Mn, Modmap, nil),
            Expmap = al_at(Mrec, 0),
            Defmap = al_at(Mrec, 1),
            xae_mod_build_privmap_loop(al_cdr(Mns), Modmap, xae_mod_add_privs_for(Mn, maps:keys(Defmap), Expmap, Acc))
    end.

%% Extracts the owning module prefix from a qualified function name, or nil for top-level definitions.
% -spec xae_mod_priv_of_fn(string()) -> any().
xae_mod_priv_of_fn(Fnm) ->
    Low = string:lowercase(Fnm),
    Sl = xae_mod_last_slash(Low, 0, -1),
    case (Sl < 0) of
        true -> nil;
        false -> al_sub(Low, 0, Sl)
    end.

%% Iteratively scans an AST tree and raises a Module error if any private symbol is referenced outside its owning module.
% -spec xae_mod_chk_priv_stk(list(any()), xae_str_map(), any()) -> boolean().
xae_mod_chk_priv_stk(Stk, Privmap, Ownmod) ->
    case ((al_len(Privmap) =:= 0) orelse (Stk =:= nil orelse Stk =:= [])) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Low = string:lowercase(al_str(X)),
                Pmod = maps:get(Low, Privmap, nil),
                case ((not (Pmod =:= nil orelse Pmod =:= [])) andalso ((Ownmod =:= nil orelse Ownmod =:= []) orelse (not (Pmod =:= Ownmod)))) of
                    true ->
                        Sl = xae_mod_last_slash(Low, 0, -1),
                        Mem = case (Sl < 0) of
                            true -> Low;
                            false -> al_sub(Low, al_wrap((Sl + 1)), al_len(Low))
                        end,
                        xae_raise(("Module error: symbol " ++ Mem ++ " is not exported by module " ++ Pmod));
                    false -> xae_mod_chk_priv_stk(Rem, Privmap, Ownmod)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mod_chk_priv_stk([al_car(X) | [al_cdr(X) | Rem]], Privmap, Ownmod);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mod_chk_priv_stk(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Privmap, Ownmod);
                        false -> xae_mod_chk_priv_stk(Rem, Privmap, Ownmod)
                    end
                end
            end
    end.

%% Enforces module privacy across all top-level forms and unwraps internal __xa_mod_top ownership markers.
% -spec xae_mod_enforce_privs_loop(list(any()), xae_str_map(), list(any())) -> list(any()).
xae_mod_enforce_privs_loop(Forms, Privmap, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_null(al_cdr(al_cdr(al_cdr(F))))) of
                        true -> Own = al_car(al_cdr(F)),
                        Inn = al_nth(2, F),
                        _Ok = xae_mod_chk_priv_stk([Inn], Privmap, Own),
                        xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [Inn | Acc]);
                        false -> case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                            true -> Own_1 = xae_mod_priv_of_fn(al_str(xae_def_hdr_name(al_car(al_cdr(F))))),
                            _Ok_1 = xae_mod_chk_priv_stk(al_cdr(al_cdr(F)), Privmap, Own_1),
                            xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [F | Acc]);
                            false -> case ((Hn =:= "type") andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                                true -> Own_2 = xae_mod_priv_of_fn(al_str(xae_def_hdr_name(al_car(al_cdr(F))))),
                                _Ok_2 = xae_mod_chk_priv_stk(al_cdr(al_cdr(F)), Privmap, Own_2),
                                xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [F | Acc]);
                                false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) of
                                    true -> xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [F | Acc]);
                                    false -> _Ok_3 = xae_mod_chk_priv_stk([F], Privmap, nil),
                                    xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [F | Acc])
                                end
                            end
                        end
                    end;
                false ->
                    _Ok_4 = xae_mod_chk_priv_stk([F], Privmap, nil),
                    xae_mod_enforce_privs_loop(al_cdr(Forms), Privmap, [F | Acc])
            end
    end.

%% Runs module collection, rewriting, and privacy-map construction, returning (rewritten-forms . privmap).
xae_expand_modules_with_privs(Forms) ->
    Col = xae_mod_collect_loop(Forms, #{}, #{}, #{}, #{}),
    Modmap = al_at(Col, 0),
    Privmap = xae_mod_build_privmap_loop(maps:keys(Modmap), Modmap, #{}),
    Env0 = al_vec([nil, al_at(Col, 1), al_at(Col, 2), al_at(Col, 3), #{}, #{}, Modmap, nil, nil, #{}, #{}]),
    Rewritten = xae_mod_rw_top_list(Forms, Env0, nil, nil),
    [Rewritten | Privmap].

%% Expands all module/import forms and immediately enforces module export privacy.
xae_expand_modules(Forms) ->
    Pr = xae_expand_modules_with_privs(Forms),
    xae_mod_enforce_privs_loop(al_car(Pr), al_cdr(Pr), nil).

%% Pass 1 of type prescanning: indexes struct, data, and type alias arities/bodies while rejecting alias name collisions.
xae_prescan_collect_loop(Forms, Smap, SdSeen, AlSeen, AlNames) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Smap | lists:reverse(AlNames)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "progn") andalso al_truthy(xae_proper_list_p(F))) of
                        true -> xae_prescan_collect_loop((al_cdr(F) ++ al_cdr(Forms)), Smap, SdSeen, AlSeen, AlNames);
                        false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) of
                            true -> Hdr = al_car(al_cdr(F)),
                            case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
                                true -> Nm = string:lowercase(al_str(Hdr)),
                                case maps:is_key(Nm, AlSeen) of
                                    true -> xae_raise(("Type error: duplicate type definition " ++ Nm));
                                    false -> xae_prescan_collect_loop(al_cdr(Forms), al_put(Smap, al_sym(("__typ_decl:" ++ Nm)), 0), al_put(SdSeen, Nm, true), AlSeen, AlNames)
                                end;
                                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr))) andalso (xae_proper_list_len_loop(al_cdr(Hdr), 0) > 0)) of
                                    true -> Nm_1 = string:lowercase(al_str(al_car(Hdr))),
                                    Ar = xae_proper_list_len_loop(al_cdr(Hdr), 0),
                                    Tps = xae_collect_sym_strs(al_cdr(Hdr), nil),
                                    case maps:is_key(Nm_1, AlSeen) of
                                        true -> xae_raise(("Type error: duplicate type definition " ++ Nm_1));
                                        false -> xae_prescan_collect_loop(al_cdr(Forms), xae_smap_add_all_tparams(al_put(Smap, al_sym(("__typ_decl:" ++ Nm_1)), Ar), Tps), al_put(SdSeen, Nm_1, true), AlSeen, AlNames)
                                    end;
                                    false -> xae_prescan_collect_loop(al_cdr(Forms), Smap, SdSeen, AlSeen, AlNames)
                                end
                            end;
                            false -> case (Hn =:= "type") of
                                true -> case (not (xae_proper_list_len_loop(F, 0) =:= 3)) of
                                    true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
                                    false ->
                                        Hinfo = xae_parse_type_alias_hdr(al_car(al_cdr(F))),
                                        Nm_2 = al_at(Hinfo, 0),
                                        Ar_1 = al_at(Hinfo, 1),
                                        Tps_1 = al_at(Hinfo, 2),
                                        Rhs = al_nth(2, F),
                                        case maps:is_key(Nm_2, AlSeen) of
                                            true -> xae_raise(("Type error: duplicate type alias " ++ Nm_2));
                                            false -> case maps:is_key(Nm_2, SdSeen) of
                                                true -> xae_raise(("Type error: duplicate type definition " ++ Nm_2));
                                                false -> Sm1 = al_put(al_put(Smap, al_sym(("__typ_decl:" ++ Nm_2)), Ar_1), al_sym(("__typ_alias:" ++ Nm_2)), al_vec([Tps_1, Rhs])),
                                                xae_prescan_collect_loop(al_cdr(Forms), Sm1, SdSeen, al_put(AlSeen, Nm_2, true), [Nm_2 | AlNames])
                                            end
                                        end
                                end;
                                false -> xae_prescan_collect_loop(al_cdr(Forms), Smap, SdSeen, AlSeen, AlNames)
                            end
                        end
                    end;
                false -> xae_prescan_collect_loop(al_cdr(Forms), Smap, SdSeen, AlSeen, AlNames)
            end
    end.

%% Pass 2 of type prescanning: validates every collected type alias RHS for boundness, arities, and expanded validity.
xae_prescan_validate_aliases(AlNames, Smap) ->
    case (AlNames =:= nil orelse AlNames =:= []) of
        true -> true;
        false ->
            Arec = xae_lookup_alias(al_car(AlNames), Smap),
            case (not (Arec =:= nil orelse Arec =:= [])) of
                true -> xae_validate_and_expand_type(al_at(Arec, 1), Smap, xae_tparam_set(al_at(Arec, 0), #{}));
                false -> true
            end,
            xae_prescan_validate_aliases(al_cdr(AlNames), Smap)
    end.

%% Lenient type prescan for intermediate macro-expansion waves where macro-emitted types may not yet be expanded.
xae_prescan_type_decls_soft(Forms, Smap) ->
    Res = try
        [fun xae_ok_sentinel/0 | al_car(xae_prescan_collect_loop(Forms, Smap, #{}, #{}, nil))]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> al_cdr(Res);
        false -> Smap
    end.

%% Pre-populates struct, data, and type alias declarations into smap and verifies alias acyclicity and well-formedness.
xae_prescan_type_decls_loop(Forms, Smap) ->
    Res = xae_prescan_collect_loop(Forms, Smap, #{}, #{}, nil),
    Sm1 = al_car(Res),
    AlNames = al_cdr(Res),
    case (not (AlNames =:= nil orelse AlNames =:= [])) of
        true ->
            xae_alias_check_all(AlNames, #{}, Sm1),
            xae_prescan_validate_aliases(AlNames, Sm1);
        false -> true
    end,
    Sm1.

%% Up-front program validation (parity with the compiler's xa-check-no-internal-ops): the whole program is walked
%% before anything runs, so malformed special-form shapes (let/case/cond/lambda/... anywhere in a body, reachable or not),
%% duplicate else clauses and forbidden internal compiler names are rejected exactly like the compilers do.
%% Returns proper list length or -1 for improper tails during up-front AST validation.
xae_pv_plen(Xs, N) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xae_pv_plen(al_cdr(Xs), (N + 1));
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> N;
            false -> -1
        end
    end.

%% String-equality membership check over small fixed keyword and internal-op lists.
% -spec xae_pv_member(string(), xae_str_list()) -> boolean().
xae_pv_member(S, Names) ->
    xae_list_any_p(fun(Nm) -> (S =:= Nm) end, Names).

%% Recognizes compiler-internal __xa_* operator names forbidden in user code.
xae_pv_internal_op_p(Hn) ->
    xae_pv_member(Hn, ["__xa_raw_f64_struct", "__xa_raw_f64_ref", "__xa_raw_i64_struct", "__xa_raw_i64_ref", "__xa_recv_stash_take", "__xa_recv_stash_put", "__xa_recv_deadline", "__xa_recv_mbox_raw", "__xa_uniq", "__xa_while", "__xa_setq", "__xa_str_range_to_sym", "__xa_map_get_str_range", "__xa_mod_priv_meta", "__xa_mod_top", "__xa_contract_fail", "__xa_contract_nonnegative", "__xa_str_range_eq", "__xa_str_range_to_str", "__xa_slice_chk", "__xa_struct_meta", "__xa_data_meta", "__xa_par_run", "__xa_future", "__xa_par_vec", "__xa_par_ref"]).

%% Checks whether a symbol name carries the reserved __xa_ compiler prefix.
xae_pv_xa_pfx_p(S) ->
    ((al_len(S) >= 5) andalso (al_sub(string:lowercase(S), 0, 5) =:= "__xa_")).

%% Checks whether a symbol name carries the __xa_licm_ loop-invariant code motion prefix allowed in let/setq.
xae_pv_licm_pfx_p(S) ->
    ((al_len(S) >= 10) andalso (al_sub(string:lowercase(S), 0, 10) =:= "__xa_licm_")).

%% Rejects forbidden internal names (__xa_*, __xam_*, quote, __xa_vec_lit) in binder positions.
xae_pv_bad_bind_p(S, AllowLicm) ->
    Low = string:lowercase(S),
    case ((Low =:= "quote") orelse (Low =:= "__xa_vec_lit")) of
        true -> true;
        false -> case al_truthy(xae_pv_internal_op_p(Low)) of
            true -> true;
            false -> case al_truthy(xae_mac_xam_pfx_p(Low)) of
                true -> true;
                false -> case al_truthy(xae_pv_xa_pfx_p(Low)) of
                    true -> case al_truthy(AllowLicm) of
                        true -> al_null(xae_pv_licm_pfx_p(Low));
                        false -> true
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Rejects forbidden internal compiler symbols appearing in expression value positions.
xae_pv_bad_val_sym_p(S) ->
    Low = string:lowercase(S),
    case (Low =:= "__xa_vec_lit") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xae_pv_internal_op_p(Low) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xae_mac_xam_pfx_p(Low) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case al_truthy(xae_pv_xa_pfx_p(Low)) of true -> al_null(xae_pv_licm_pfx_p(Low)); false -> nil end end end end.

%% Rejects forbidden internal compiler symbols in call-head position (permitting __xa_vec_lit and safe hygienic builtin aliases).
xae_pv_bad_op_head_p(S) ->
    Low = string:lowercase(S),
    case xae_pv_internal_op_p(Low) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xae_mac_xam_pfx_p(Low) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case al_truthy(xae_pv_xa_pfx_p(Low)) of true -> ((not (Low =:= "__xa_vec_lit")) andalso (not (Low =:= "__xa_b_xa-try")) andalso (not (Low =:= "__xa_b_error"))); false -> nil end end end.

%% Raises the compiler-parity error for forbidden internal compiler operators in user code.
xae_pv_forbid(S) ->
    xae_raise(("Forbidden internal compiler op in user code: " ++ S)).

%% Recognizes case default clause heads else and t for duplicate-else detection.
xae_pv_case_else_p(Hd) ->
    case al_null(is_atom(Hd)) of
        true -> nil;
        false ->
            Nm = al_str(Hd),
            ((Nm =:= "else") orelse (Nm =:= "t"))
    end.

%% Identifies special forms whose argument list shape is validated up front before execution.
xae_pv_shape_special_p(Hn) ->
    xae_pv_member(Hn, ["if", "let", "par-let", "let*", "quote", "setq", "while", "lambda", "bind", "mv-let", "case", "cond", "defvar", "match", "def", "defun", "def-", "defun-local", "type", "return-val", "progn", "and", "or", "with-arena", "catch-return", "values", "future", "->>"]).

%% Validates that every let/par-let/let* binding entry is a proper 2-element (lhs init) pair.
xae_pv_shape_let_bnds(Bnds, Hn) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> xae_raise(("Malformed " ++ Hn ++ " bindings list"));
            false -> B = al_car(Bnds),
            N = case (is_list(B) andalso B =/= []) of
                true -> xae_pv_plen(B, 0);
                false -> -1
            end,
            case ((N =:= 2) andalso al_null(al_null(al_car(B))) andalso (is_atom(al_car(B)) orelse (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B)))))) of
                true -> xae_pv_shape_let_bnds(al_cdr(Bnds), Hn);
                false -> xae_raise(("Invalid " ++ Hn ++ " binding: " ++ xae_format_sexp(B)))
            end
        end
    end.

%% Validates that a parameter/binder list is a proper list of non-nil symbols or (name ...) pairs.
xae_pv_shape_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> xae_raise("Malformed argument list");
            false -> P = al_car(Ps),
            case ((is_atom(P) andalso al_null((P =:= nil orelse P =:= []))) orelse ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)))) of
                true -> xae_pv_shape_params(al_cdr(Ps));
                false -> xae_raise("Malformed argument list")
            end
        end
    end.

%% Validates case clause shapes, proper datum lists, and rejects duplicate else/t clauses.
xae_pv_shape_case_cls(Cls, Seen) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xae_raise("Malformed case clauses");
                false -> case (xae_pv_plen(Cl, 0) < 1) of
                    true -> xae_raise("Malformed case clauses");
                    false -> case (al_pairp(al_car(Cl)) andalso (xae_pv_plen(al_car(Cl), 0) < 0)) of
                        true -> xae_raise("Malformed case datum list");
                        false -> case al_truthy(xae_pv_case_else_p(al_car(Cl))) of
                            true -> case al_truthy(Seen) of
                                true -> xae_raise("Duplicate else clause in case");
                                false -> xae_pv_shape_case_cls(al_cdr(Cls), true)
                            end;
                            false -> xae_pv_shape_case_cls(al_cdr(Cls), Seen)
                        end
                    end
                end
            end
    end.

%% Validates that every cond clause is a non-empty proper list.
xae_pv_shape_cond_cls(Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (Cl =:= nil orelse Cl =:= []) of
                true -> xae_raise("Empty cond clause");
                false -> case (xae_pv_plen(Cl, 0) < 1) of
                    true -> xae_raise("Malformed cond clauses");
                    false -> xae_pv_shape_cond_cls(al_cdr(Cls))
                end
            end
    end.

%% Validates that every match clause is a non-empty proper list.
xae_pv_shape_match_cls(Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false -> case (xae_pv_plen(al_car(Cls), 0) < 1) of
            true -> xae_raise("Malformed match clauses");
            false -> xae_pv_shape_match_cls(al_cdr(Cls))
        end
    end.

%% Validates arity and sub-clause structure for case, cond, defvar, match, def*, return-val, future, and ->>.
xae_pv_shape_form_b(Hn, Args, N) ->
    case (Hn =:= "case") of
        true -> case (N < 1) of
            true -> xae_raise("case requires a key expression");
            false -> xae_pv_shape_case_cls(al_cdr(Args), nil)
        end;
        false -> case (Hn =:= "cond") of
            true -> xae_pv_shape_cond_cls(Args);
            false -> case (Hn =:= "defvar") of
                true -> case ((N =:= 2) andalso is_atom(al_car(Args)) andalso al_null(al_null(al_car(Args)))) of
                    true -> true;
                    false -> xae_raise("defvar requires name and value")
                end;
                false -> case (Hn =:= "match") of
                    true -> case (N < 1) of
                        true -> xae_raise("match requires a scrutinee expression");
                        false -> xae_pv_shape_match_cls(al_cdr(Args))
                    end;
                    false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                        true -> case (N < 3) of
                            true -> xae_raise("defun requires name, params, and body");
                            false ->
                                _H = xae_parse_fn_hdr(al_car(Args)),
                                xae_pv_shape_params(al_nth(1, Args))
                        end;
                        false -> case (Hn =:= "type") of
                            true -> case (not (N =:= 2)) of
                                true -> xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
                                false ->
                                    _H_1 = xae_parse_type_alias_hdr(al_car(Args)),
                                    true
                            end;
                            false -> case (Hn =:= "return-val") of
                                true -> case (N > 1) of
                                    true -> xae_raise("return-val expects at most 1 arg");
                                    false -> true
                                end;
                                false -> case (Hn =:= "future") of
                                    true -> case (N =:= 1) of
                                        true -> true;
                                        false -> xae_raise("future expects 1 arg")
                                    end;
                                    false -> case (Hn =:= "->>") of
                                        true -> case (N < 1) of
                                            true -> xae_raise("Syntax error: ->> requires at least 1 argument");
                                            false -> xae_thread_validate_steps(al_cdr(Args))
                                        end;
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

%% Validates arity and binder structure for if, let*, quote, setq, while, lambda, and bind/mv-let.
xae_pv_shape_form_a(Hn, Args, N) ->
    case (Hn =:= "if") of
        true -> case ((N < 2) orelse (N > 3)) of
            true -> xae_raise("Malformed if");
            false -> true
        end;
        false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
            true -> case (N < 2) of
                true -> xae_raise(("Malformed " ++ Hn));
                false -> xae_pv_shape_let_bnds(al_car(Args), Hn)
            end;
            false -> case (Hn =:= "quote") of
                true -> case (N =:= 1) of
                    true -> true;
                    false -> xae_raise("quote expects 1 arg")
                end;
                false -> case (Hn =:= "setq") of
                    true -> case al_null((N =:= 2)) of
                        true -> xae_raise("Malformed setq");
                        false -> case (is_atom(al_car(Args)) andalso al_null(al_null(al_car(Args)))) of
                            true -> true;
                            false -> xae_raise(("setq target must be symbol: " ++ xae_format_sexp(al_car(Args))))
                        end
                    end;
                    false -> case (Hn =:= "while") of
                        true -> case (N < 1) of
                            true -> xae_raise("Malformed while");
                            false -> true
                        end;
                        false -> case (Hn =:= "lambda") of
                            true -> case (N < 2) of
                                true -> xae_raise("lambda requires params and body");
                                false ->
                                    _R = xae_reject_typed_binders(al_car(Args)),
                                    xae_pv_shape_params(al_car(Args))
                            end;
                            false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                                true -> case (N < 3) of
                                    true -> xae_raise("mv-let requires vars, producer, and body");
                                    false ->
                                        _R_1 = xae_reject_typed_binders(al_car(Args)),
                                        xae_pv_shape_params(al_car(Args))
                                end;
                                false -> xae_pv_shape_form_b(Hn, Args, N)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Rejects impure setq/while/defvar up front and delegates remaining special-form shape checks.
xae_pv_shape_form(Hn, Args) ->
    case ((Hn =:= "setq") orelse (Hn =:= "while") orelse (Hn =:= "defvar")) of
        true -> xae_raise(("Pure error: Alien is strictly pure; " ++ Hn ++ " is not supported"));
        false -> xae_pv_shape_form_c(Hn, Args)
    end.

%% Verifies proper argument lists on recognized special forms before dispatching shape validation.
xae_pv_shape_form_c(Hn, Args) ->
    case al_truthy(xae_pv_shape_special_p(Hn)) of
        true ->
            N = xae_pv_plen(Args, 0),
            case (N < 0) of
                true -> xae_raise(("Malformed " ++ Hn ++ ": improper argument list"));
                false -> xae_pv_shape_form_a(Hn, Args, N)
            end;
        false -> true
    end.

%% declarations (type names, binder heads): every symbol is checked as a binder name
xae_pv_decl(D) ->
    case is_atom(D) of
        true -> case al_truthy(xae_pv_bad_bind_p(al_str(D), nil)) of
            true -> xae_pv_forbid(al_str(D));
            false -> true
        end;
        false -> case (is_list(D) andalso D =/= []) of
            true -> xae_pv_decl_list(D);
            false -> true
        end
    end.

%% Walks a declaration list or dotted pair validating every symbol with xae-pv-decl.
xae_pv_decl_list(D) ->
    case (is_list(D) andalso D =/= []) of
        true -> _A = xae_pv_decl(al_car(D)),
        xae_pv_decl_list(al_cdr(D));
        false -> case (D =:= nil orelse D =:= []) of
            true -> true;
            false -> xae_pv_decl(D)
        end
    end.

%% Recursively runs up-front program validation over every expression in a list.
xae_pv_exprs(Xs, Istop) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> _A = xae_pv_expr(al_car(Xs), Istop),
        xae_pv_exprs(al_cdr(Xs), Istop);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> true;
            false -> xae_pv_expr(Xs, Istop)
        end
    end.

%% Validates only the body expressions of case/match clauses (skipping literal keys/patterns).
xae_pv_clauses_bodies(Cls) ->
    case (is_list(Cls) andalso Cls =/= []) of
        true ->
            Cl = al_car(Cls),
            _A = case (is_list(Cl) andalso Cl =/= []) of
                true -> xae_pv_exprs(al_cdr(Cl), nil);
                false -> xae_pv_expr(Cl, nil)
            end,
            xae_pv_clauses_bodies(al_cdr(Cls));
        false -> true
    end.

%% Validates both test and body expressions of every cond clause.
xae_pv_clauses_all(Cls) ->
    case (is_list(Cls) andalso Cls =/= []) of
        true ->
            Cl = al_car(Cls),
            _A = case (is_list(Cl) andalso Cl =/= []) of
                true -> xae_pv_exprs(Cl, nil);
                false -> xae_pv_expr(Cl, nil)
            end,
            xae_pv_clauses_all(al_cdr(Cls));
        false -> true
    end.

%% Validates recv-match clause timeouts (:after), guards (:when), and bodies while skipping pattern heads.
xae_pv_recv_clauses(Cls) ->
    case (is_list(Cls) andalso Cls =/= []) of
        true ->
            Cl = al_car(Cls),
            _A = case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xae_pv_expr(Cl, nil);
                false ->
                    Pat = al_car(Cl),
                    case ((is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (string:lowercase(al_str(al_car(Pat))) =:= ":after")) of
                        true ->
                            _B = xae_pv_exprs(al_cdr(Pat), nil),
                            xae_pv_exprs(al_cdr(Cl), nil);
                        false ->
                            Rest = al_cdr(Cl),
                            xae_pv_exprs(case ((is_list(Rest) andalso Rest =/= []) andalso is_atom(al_car(Rest)) andalso (string:lowercase(al_str(al_car(Rest))) =:= ":when")) of
    true -> al_cdr(Rest);
    false -> Rest
end, nil)
                    end
            end,
            xae_pv_recv_clauses(al_cdr(Cls));
        false -> true
    end.

%% Validates let/par-let/let* binding names against forbidden internal symbols and checks initializer expressions.
xae_pv_let_bnds(Bnds) ->
    case (is_list(Bnds) andalso Bnds =/= []) of
        true ->
            B = al_car(Bnds),
            _A = case (is_list(B) andalso B =/= []) of
                true -> V = al_car(B),
                _N = case is_atom(V) of
                    true -> case al_truthy(xae_pv_bad_bind_p(al_str(V), true)) of
                        true -> xae_pv_forbid(al_str(V));
                        false -> true
                    end;
                    false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                        true -> _H = case al_truthy(xae_pv_bad_bind_p(al_str(al_car(V)), true)) of
                            true -> xae_pv_forbid(al_str(al_car(V)));
                            false -> true
                        end,
                        xae_pv_decl_list(al_cdr(V));
                        false -> case (is_list(V) andalso V =/= []) of
                            true -> xae_pv_decl(V);
                            false -> true
                        end
                    end
                end,
                xae_pv_exprs(al_cdr(B), nil);
                false -> case (is_atom(B) andalso al_truthy(xae_pv_bad_bind_p(al_str(B), true))) of
                    true -> xae_pv_forbid(al_str(B));
                    false -> true
                end
            end,
            xae_pv_let_bnds(al_cdr(Bnds));
        false -> true
    end.

%% Validates lambda/mv-let/bind/export binder lists against forbidden internal symbols.
xae_pv_syms_or_exprs(Xs, AllowLicm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> case is_atom(Xs) of
                true ->
                    case al_truthy(xae_pv_bad_bind_p(al_str(Xs), AllowLicm)) of
                        true -> xae_pv_forbid(al_str(Xs));
                        false -> true
                    end;
                false -> xae_pv_expr(Xs, nil)
            end;
            false -> X = al_car(Xs),
            _A = case is_atom(X) of
                true ->
                    case al_truthy(xae_pv_bad_bind_p(al_str(X), AllowLicm)) of
                        true -> xae_pv_forbid(al_str(X));
                        false -> true
                    end;
                false -> xae_pv_expr(X, nil)
            end,
            xae_pv_syms_or_exprs(al_cdr(Xs), AllowLicm)
        end
    end.

%% Validates def/defun typed parameter lists (plain, (name type), or (name type pred)) against forbidden internal names.
xae_pv_typed_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> case (is_atom(Ps) andalso al_truthy(xae_pv_bad_bind_p(al_str(Ps), nil))) of
                true -> xae_pv_forbid(al_str(Ps));
                false -> true
            end;
            false -> P = al_car(Ps),
            _A = case is_atom(P) of
                true -> case al_truthy(xae_pv_bad_bind_p(al_str(P), nil)) of
                    true -> xae_pv_forbid(al_str(P));
                    false -> true
                end;
                false -> case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P))))) of
                    true -> _N = case is_atom(al_car(P)) of
                        true ->
                            case al_truthy(xae_pv_bad_bind_p(al_str(al_car(P)), nil)) of
                                true -> xae_pv_forbid(al_str(al_car(P)));
                                false -> true
                            end;
                        false -> xae_pv_decl(al_car(P))
                    end,
                    _T = xae_pv_decl(al_car(al_cdr(P))),
                    xae_pv_expr(al_nth(2, P), nil);
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> xae_pv_decl(P);
                        false -> true
                    end
                end
            end,
            xae_pv_typed_params(al_cdr(Ps))
        end
    end.

%% Checks whether a def parameter list has valid bare-symbol, (name type), or (name type pred) entries.
xae_pv_param_list_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> P = al_car(Ps),
            case (is_atom(P) orelse ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_null(al_cdr(al_cdr(P)))) orelse ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P)))))) of
                true -> xae_pv_param_list_p(al_cdr(Ps));
                false -> nil
            end
        end
    end.

%% Validates a top-level def/defun name (or generic header), parameter list, optional -> return type, and body expressions.
xae_pv_def_form(Args) ->
    Fn = case (is_list(Args) andalso Args =/= []) of
        true -> xae_def_hdr_name(al_car(Args));
        false -> nil
    end,
    case ((not (Fn =:= nil orelse Fn =:= [])) andalso al_pairp(al_cdr(Args)) andalso al_truthy(xae_pv_param_list_p(al_nth(1, Args)))) of
        true ->
            _F = case al_truthy(xae_pv_bad_bind_p(al_str(Fn), nil)) of
                true -> xae_pv_forbid(al_str(Fn));
                false -> true
            end,
            _Tp = case al_pairp(al_car(Args)) of
                true -> xae_pv_decl_list(al_cdr(al_car(Args)));
                false -> true
            end,
            _P = xae_pv_typed_params(al_nth(1, Args)),
            Rest = al_cdr(al_cdr(Args)),
            case ((is_list(Rest) andalso Rest =/= []) andalso is_atom(al_car(Rest)) andalso (al_str(al_car(Rest)) =:= "->") andalso al_pairp(al_cdr(Rest))) of
                true ->
                    _R = xae_pv_decl(al_nth(1, Rest)),
                    xae_pv_exprs(al_cdr(al_cdr(Rest)), nil);
                false -> xae_pv_exprs(Rest, nil)
            end;
        false -> xae_pv_exprs(Args, nil)
    end.

%% Dispatches AST validation for lambda, bind, setq/defvar, top-level defs, struct/data/type, export, and module forms.
xae_pv_form_b(Hn, Args, Istop) ->
    case ((Hn =:= "lambda") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind")) of
        true -> case (is_list(Args) andalso Args =/= []) of
            true ->
                _A = xae_pv_syms_or_exprs(al_car(Args), nil),
                xae_pv_exprs(al_cdr(Args), nil);
            false -> xae_pv_exprs(Args, nil)
        end;
        false -> case ((Hn =:= "setq") orelse (Hn =:= "defvar")) of
            true -> case ((is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args))) of
                true ->
                    case al_truthy(xae_pv_bad_bind_p(al_str(al_car(Args)), (Hn =:= "setq"))) of
                        true -> xae_pv_forbid(al_str(al_car(Args)));
                        false -> xae_pv_exprs(al_cdr(Args), nil)
                    end;
                false -> xae_pv_exprs(Args, nil)
            end;
            false -> case (al_truthy(Istop) andalso (Hn =:= "progn")) of
                true -> xae_pv_exprs(Args, true);
                false -> case (al_truthy(Istop) andalso ((Hn =:= "defun") orelse (Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local"))) of
                    true -> xae_pv_def_form(Args);
                    false -> case (al_truthy(Istop) andalso ((Hn =:= "defstruct") orelse (Hn =:= "struct") orelse (Hn =:= "data") orelse (Hn =:= "type"))) of
                        true -> xae_pv_decl_list(Args);
                        false -> case ((not al_truthy(Istop)) andalso (Hn =:= "type")) of
                            true -> xae_raise("Type error: type alias declaration must be at top level or inside a module");
                            false -> case (al_truthy(Istop) andalso (Hn =:= "export")) of
                                true -> xae_pv_syms_or_exprs(Args, nil);
                                false -> case (al_truthy(Istop) andalso (Hn =:= "module")) of
                                    true -> xae_pv_exprs(case (is_list(Args) andalso Args =/= []) of
    true -> al_cdr(Args);
    false -> Args
end, true);
                                    false -> xae_pv_exprs(Args, nil)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Walks elements of a quasiquote list during up-front program validation.
xae_pv_qq_list(Xs, Depth) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> _A = xae_pv_qq_walk(al_car(Xs), Depth),
        xae_pv_qq_list(al_cdr(Xs), Depth);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> true;
            false -> xae_pv_qq_walk(Xs, Depth)
        end
    end.

%% Walks elements of a quasiquote vector during up-front program validation.
xae_pv_qq_vec(V, I, N, Depth) ->
    case (I >= N) of
        true -> true;
        false ->
            _A = xae_pv_qq_walk(al_at(V, I), Depth),
            xae_pv_qq_vec(V, al_wrap((I + 1)), N, Depth)
    end.

%% Tracks quasiquote nesting depth so only depth-0 unquote/unquote-splicing holes are validated as code.
xae_pv_qq_walk(E, Depth) ->
    case (is_tuple(E) andalso element(1, E) =:= al_vec) of
        true -> xae_pv_qq_vec(E, 0, al_len(E), Depth);
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> true;
            false -> Hd = al_car(E),
            Tl = al_cdr(E),
            case is_atom(Hd) of
                true ->
                    Hn = string:lowercase(al_str(Hd)),
                    case (((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> case (Depth =:= 0) of
                            true -> xae_pv_expr(al_car(Tl), nil);
                            false -> xae_pv_qq_walk(al_car(Tl), al_wrap((Depth - 1)))
                        end;
                        false -> case ((Hn =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> xae_pv_qq_walk(al_car(Tl), al_wrap((Depth + 1)));
                            false -> _A = xae_pv_qq_walk(Hd, Depth),
                            xae_pv_qq_list(Tl, Depth)
                        end
                    end;
                false ->
                    _A_1 = xae_pv_qq_walk(Hd, Depth),
                    xae_pv_qq_list(Tl, Depth)
            end
        end
    end.

%% Duplicate binder / case-key checks (mirror of the compiler's xa-chk-dup-form; same messages)
%% Extracts the bare symbol name from a plain or (name ...) binder form for duplicate-binder checking.
xae_pv_binder_name(B) ->
    case is_atom(B) of
        true -> B;
        false -> case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B))) of
            true -> al_car(B);
            false -> nil
        end
    end.

%% Rejects case-insensitive duplicate parameter or variable names in def/lambda/bind/mv-let forms.
xae_pv_dup_binders(Xs, Seen, What, Ctx) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false ->
            Nm = xae_pv_binder_name(al_car(Xs)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xae_pv_dup_binders(al_cdr(Xs), Seen, What, Ctx);
                false ->
                    Key = string:lowercase(al_str(Nm)),
                    case maps:is_key(Key, Seen) of
                        true -> xae_raise(("Duplicate " ++ What ++ " " ++ al_str(Nm) ++ " in " ++ Ctx));
                        false -> xae_pv_dup_binders(al_cdr(Xs), al_put(Seen, Key, true), What, Ctx)
                    end
            end
    end.

%% Rejects case-insensitive duplicate binding names in let and par-let forms.
xae_pv_dup_let_bnds(Bnds, Seen, Hn) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> true;
        false ->
            B = al_car(Bnds),
            Nm = case (is_list(B) andalso B =/= []) of
                true -> xae_pv_binder_name(al_car(B));
                false -> xae_pv_binder_name(B)
            end,
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xae_pv_dup_let_bnds(al_cdr(Bnds), Seen, Hn);
                false ->
                    Key = string:lowercase(al_str(Nm)),
                    case maps:is_key(Key, Seen) of
                        true -> xae_raise(("Duplicate binding " ++ al_str(Nm) ++ " in " ++ Hn));
                        false -> xae_pv_dup_let_bnds(al_cdr(Bnds), al_put(Seen, Key, true), Hn)
                    end
            end
    end.

%% Encodes a case datum with a type prefix (y:/n:/s:/o:) so distinct types with matching string forms do not collide.
xae_pv_case_key_tag(K) ->
    case (K =:= nil orelse K =:= []) of
        true -> "o:nil";
        false -> case is_atom(K) of
            true -> ("y:" ++ string:lowercase(al_str(K)));
            false -> case is_number(K) of
                true -> ("n:" ++ al_str(K));
                false -> case is_list(K) of
                    true -> ("s:" ++ K);
                    false -> ("o:" ++ al_str(K))
                end
            end
        end
    end.

%% Checks a clause's case keys against already-seen tags, raising on duplicate case keys.
xae_pv_case_keys(Ks, Seen) ->
    case al_null((is_list(Ks) andalso Ks =/= [])) of
        true -> Seen;
        false ->
            Tag = xae_pv_case_key_tag(al_car(Ks)),
            case maps:is_key(Tag, Seen) of
                true ->
                    xae_raise(("Duplicate case key " ++ case al_null(al_car(Ks)) of
    true -> "nil";
    false -> al_str(al_car(Ks))
end));
                false -> xae_pv_case_keys(al_cdr(Ks), al_put(Seen, Tag, true))
            end
    end.

%% Scans all non-else clauses of a case form to reject duplicate datum keys across arms.
xae_pv_case_dups(Cls, Seen) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_null(xae_pv_case_else_p(al_car(Cl)))) of
                true ->
                    Hd = al_car(Cl),
                    xae_pv_case_dups(al_cdr(Cls), xae_pv_case_keys(case (is_list(Hd) andalso Hd =/= []) of
    true -> Hd;
    false -> case (Hd =:= nil orelse Hd =:= []) of
        true -> nil;
        false -> [Hd]
    end
end, Seen));
                false -> xae_pv_case_dups(al_cdr(Cls), Seen)
            end
    end.

%% Dispatches up-front duplicate binder and duplicate case-key checks for binding and case forms.
xae_pv_dup_form(Hn, Args) ->
    case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
        true -> Fn = case (is_list(Args) andalso Args =/= []) of
            true -> xae_def_hdr_name(al_car(Args));
            false -> nil
        end,
        case ((not (Fn =:= nil orelse Fn =:= [])) andalso al_pairp(al_cdr(Args))) of
            true -> xae_pv_dup_binders(al_nth(1, Args), #{}, "parameter", al_str(Fn));
            false -> true
        end;
        false -> case (Hn =:= "lambda") of
            true -> case (is_list(Args) andalso Args =/= []) of
                true -> xae_pv_dup_binders(al_car(Args), #{}, "parameter", "lambda");
                false -> true
            end;
            false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> xae_pv_dup_binders(al_car(Args), #{}, "variable", Hn);
                    false -> true
                end;
                false -> case ((Hn =:= "let") orelse (Hn =:= "par-let")) of
                    true -> case (is_list(Args) andalso Args =/= []) of
                        true -> xae_pv_dup_let_bnds(al_car(Args), #{}, Hn);
                        false -> true
                    end;
                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                        true -> xae_pv_case_dups(al_cdr(Args), #{});
                        false -> true
                    end
                end
            end
        end
    end.

%% Validates one special form or call expression for shape, duplicates, forbidden ops, and sub-expressions.
xae_pv_form(Hd, Hn, Args, Istop) ->
    _Shape = xae_pv_shape_form(Hn, Args),
    _Dup = case (Hn =:= "quote") of
        true -> true;
        false -> xae_pv_dup_form(Hn, Args)
    end,
    case (Hn =:= "quote") of
        true -> true;
        false -> case (Hn =:= "quasiquote") of
            true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                true -> xae_pv_qq_walk(al_car(Args), 0);
                false -> xae_raise("quasiquote expects 1 arg")
            end;
            false -> case (Hn =:= "__xa_vec_lit") of
                true -> case (xae_pv_plen(Args, 0) < 0) of
                    true -> xae_raise("Malformed vector literal: improper argument list");
                    false -> true
                end;
                false -> case al_truthy(xae_pv_bad_op_head_p(Hn)) of
                    true -> xae_pv_forbid(al_str(Hd));
                    false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
                        true -> case (is_list(Args) andalso Args =/= []) of
                            true ->
                                _A = xae_pv_let_bnds(al_car(Args)),
                                xae_pv_exprs(al_cdr(Args), nil);
                            false -> xae_pv_exprs(Args, nil)
                        end;
                        false -> case (Hn =:= "cond") of
                            true -> xae_pv_clauses_all(Args);
                            false -> case ((Hn =:= "case") orelse (Hn =:= "match")) of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        _A_1 = xae_pv_expr(al_car(Args), nil),
                                        xae_pv_clauses_bodies(al_cdr(Args));
                                    false -> xae_pv_exprs(Args, nil)
                                end;
                                false -> case (Hn =:= "recv-match") of
                                    true -> xae_pv_recv_clauses(Args);
                                    false -> xae_pv_form_b(Hn, Args, Istop)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Recursively validates a single expression node for forbidden symbols and malformed special forms.
xae_pv_expr(E, Istop) ->
    case is_atom(E) of
        true -> case (al_null((E =:= nil orelse E =:= [])) andalso al_truthy(xae_pv_bad_val_sym_p(al_str(E)))) of
            true -> xae_pv_forbid(al_str(E));
            false -> true
        end;
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> true;
            false -> case is_atom(al_car(E)) of
                true -> xae_pv_form(al_car(E), string:lowercase(al_str(al_car(E))), al_cdr(E), Istop);
                false -> xae_pv_exprs(E, nil)
            end
        end
    end.

%% Entry point running full up-front compiler-parity program validation across top-level forms.
xae_prevalidate(Forms) ->
    xae_pv_exprs(Forms, true).

%% Pre-macro internal-op scan (runs even when defmacro is present so unexpanded
%% defmacro bodies, discarded macro args, and def/def- __xam_* names are checked).
%% Walks a quasiquote list during the pre-macro internal-op scan.
xae_pvi_qq_list(Xs, Depth) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> _A = xae_pvi_qq_walk(al_car(Xs), Depth),
        xae_pvi_qq_list(al_cdr(Xs), Depth);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> true;
            false -> xae_pvi_qq_walk(Xs, Depth)
        end
    end.

%% Walks a quasiquote vector during the pre-macro internal-op scan.
xae_pvi_qq_vec(V, I, N, Depth) ->
    case (I >= N) of
        true -> true;
        false ->
            _A = xae_pvi_qq_walk(al_at(V, I), Depth),
            xae_pvi_qq_vec(V, al_wrap((I + 1)), N, Depth)
    end.

%% Tracks quasiquote nesting depth during the pre-macro scan to check depth-0 unquote holes for forbidden ops.
xae_pvi_qq_walk(E, Depth) ->
    case (is_tuple(E) andalso element(1, E) =:= al_vec) of
        true -> xae_pvi_qq_vec(E, 0, al_len(E), Depth);
        false -> case al_null((is_list(E) andalso E =/= [])) of
            true -> true;
            false -> Hd = al_car(E),
            Tl = al_cdr(E),
            case is_atom(Hd) of
                true ->
                    Hn = string:lowercase(al_str(Hd)),
                    case (((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> case (Depth =:= 0) of
                            true -> xae_pvi_expr(al_car(Tl));
                            false -> xae_pvi_qq_walk(al_car(Tl), al_wrap((Depth - 1)))
                        end;
                        false -> case ((Hn =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> xae_pvi_qq_walk(al_car(Tl), al_wrap((Depth + 1)));
                            false -> _A = xae_pvi_qq_walk(Hd, Depth),
                            xae_pvi_qq_list(Tl, Depth)
                        end
                    end;
                false ->
                    _A_1 = xae_pvi_qq_walk(Hd, Depth),
                    xae_pvi_qq_list(Tl, Depth)
            end
        end
    end.

%% Checks let/par-let/let* bindings for forbidden __xa_/__xam_ symbols before macro expansion runs.
xae_pvi_let_bnds(Bnds) ->
    case (is_list(Bnds) andalso Bnds =/= []) of
        true ->
            B = al_car(Bnds),
            _A = case (is_list(B) andalso B =/= []) of
                true -> V = al_car(B),
                _N = case is_atom(V) of
                    true -> case al_truthy(xae_pv_bad_bind_p(al_str(V), true)) of
                        true -> xae_pv_forbid(al_str(V));
                        false -> true
                    end;
                    false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                        true -> _H = case al_truthy(xae_pv_bad_bind_p(al_str(al_car(V)), true)) of
                            true -> xae_pv_forbid(al_str(al_car(V)));
                            false -> true
                        end,
                        xae_pv_decl_list(al_cdr(V));
                        false -> case (is_list(V) andalso V =/= []) of
                            true -> xae_pv_decl(V);
                            false -> true
                        end
                    end
                end,
                xae_pvi_list(al_cdr(B));
                false -> case (is_atom(B) andalso al_truthy(xae_pv_bad_bind_p(al_str(B), true))) of
                    true -> xae_pv_forbid(al_str(B));
                    false -> true
                end
            end,
            xae_pvi_let_bnds(al_cdr(Bnds));
        false -> true
    end.

%% Runs the pre-macro internal-op scan across every form in a list.
xae_pvi_list(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> _A = xae_pvi_expr(al_car(Xs)),
        xae_pvi_list(al_cdr(Xs));
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> true;
            false -> xae_pvi_expr(Xs)
        end
    end.

%% Rejects forbidden internal prefixes in defmacro parameter lists before macro registration.
xae_pvi_mac_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case is_atom(Ps) of
            true -> Low = string:lowercase(al_str(Ps)),
            case (al_truthy(xae_pv_xa_pfx_p(Low)) orelse al_truthy(xae_mac_xam_pfx_p(Low)) orelse al_truthy(xae_pv_internal_op_p(Low))) of
                true -> xae_pv_forbid(al_str(Ps));
                false -> true
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> _A = xae_pvi_mac_params(al_car(Ps)),
                xae_pvi_mac_params(al_cdr(Ps));
                false -> true
            end
        end
    end.

%% Rejects forbidden internal prefixes in def/defun parameter names, types, and refinement predicates pre-macro.
xae_pvi_def_params(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case is_atom(Ps) of
            true -> case al_truthy(xae_pv_bad_bind_p(al_str(Ps), nil)) of
                true -> xae_pv_forbid(al_str(Ps));
                false -> true
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> P = al_car(Ps),
                _A = case is_atom(P) of
                    true -> case al_truthy(xae_pv_bad_bind_p(al_str(P), nil)) of
                        true -> xae_pv_forbid(al_str(P));
                        false -> true
                    end;
                    false -> case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                        true -> _N = case is_atom(al_car(P)) of
                            true ->
                                case al_truthy(xae_pv_bad_bind_p(al_str(al_car(P)), nil)) of
                                    true -> xae_pv_forbid(al_str(al_car(P)));
                                    false -> true
                                end;
                            false -> xae_pv_decl(al_car(P))
                        end,
                        _T = xae_pv_decl(al_car(al_cdr(P))),
                        xae_pvi_list(al_cdr(al_cdr(P)));
                        false -> case (is_list(P) andalso P =/= []) of
                            true -> xae_pv_decl(P);
                            false -> true
                        end
                    end
                end,
                xae_pvi_def_params(al_cdr(Ps));
                false -> true
            end
        end
    end.

%% Pre-macro AST walker rejecting forbidden internal ops and malformed quote/quasiquote/vector literals even in unexpanded code.
xae_pvi_expr(E) ->
    case is_atom(E) of
        true -> case ((not (E =:= nil orelse E =:= [])) andalso al_truthy(xae_pv_bad_val_sym_p(al_str(E)))) of
            true -> xae_pv_forbid(al_str(E));
            false -> true
        end;
        false -> case (not (is_list(E) andalso E =/= [])) of
            true -> true;
            false -> case is_atom(al_car(E)) of
                true -> Hd = al_car(E),
                Hn = string:lowercase(al_str(Hd)),
                Tl = al_cdr(E),
                case (Hn =:= "quote") of
                    true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> true;
                        false -> xae_raise("Malformed quote: expects 1 argument")
                    end;
                    false -> case (Hn =:= "__xa_vec_lit") of
                        true -> case (xae_pv_plen(Tl, 0) < 0) of
                            true -> xae_raise("Malformed vector literal: improper argument list");
                            false -> true
                        end;
                        false -> case (Hn =:= "quasiquote") of
                            true -> case ((is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                true -> xae_pvi_qq_walk(al_car(Tl), 0);
                                false -> xae_raise("quasiquote expects 1 arg")
                            end;
                            false -> case al_truthy(xae_pv_bad_op_head_p(Hn)) of
                                true -> xae_pv_forbid(al_str(Hd));
                                false -> case ((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) of
                                    true -> case (is_list(Tl) andalso Tl =/= []) of
                                        true ->
                                            _A = xae_pvi_let_bnds(al_car(Tl)),
                                            xae_pvi_list(al_cdr(Tl));
                                        false -> xae_pvi_list(Tl)
                                    end;
                                    false -> case (Hn =:= "defmacro") of
                                        true -> _N = case ((is_list(Tl) andalso Tl =/= []) andalso is_atom(al_car(Tl)) andalso al_truthy(xae_pv_bad_bind_p(al_str(al_car(Tl)), nil))) of
                                            true -> xae_pv_forbid(al_str(al_car(Tl)));
                                            false -> true
                                        end,
                                        case ((is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_cdr(Tl))) of
                                            true ->
                                                _P = xae_pvi_mac_params(al_car(al_cdr(Tl))),
                                                xae_pvi_list(al_cdr(al_cdr(Tl)));
                                            false ->
                                                xae_pvi_list(case (is_list(Tl) andalso Tl =/= []) of
    true -> al_cdr(Tl);
    false -> Tl
end)
                                        end;
                                        false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                                            true -> Fn = case (is_list(Tl) andalso Tl =/= []) of
                                                true -> xae_def_hdr_name(al_car(Tl));
                                                false -> nil
                                            end,
                                            _N_1 = case ((not (Fn =:= nil orelse Fn =:= [])) andalso al_truthy(xae_pv_bad_bind_p(al_str(Fn), nil))) of
                                                true -> xae_pv_forbid(al_str(Fn));
                                                false -> true
                                            end,
                                            _Tp = case ((is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_car(Tl))) of
                                                true -> xae_pv_decl_list(al_cdr(al_car(Tl)));
                                                false -> true
                                            end,
                                            case ((is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_cdr(Tl))) of
                                                true ->
                                                    _P_1 = xae_pvi_def_params(al_car(al_cdr(Tl))),
                                                    xae_pvi_list(al_cdr(al_cdr(Tl)));
                                                false ->
                                                    xae_pvi_list(case (is_list(Tl) andalso Tl =/= []) of
    true -> al_cdr(Tl);
    false -> Tl
end)
                                            end;
                                            false -> case (Hn =:= "type") of
                                                true -> xae_pv_decl_list(Tl);
                                                false -> xae_pvi_list(Tl)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> xae_pvi_list(E)
            end
        end
    end.

%% Entry point running the pre-macro internal-op scan over a raw program before defmacro expansion.
xae_pvi_forms(Forms) ->
    xae_pvi_list(Forms).

%% Evaluates a sequence of top-level forms in order, threading genv and returning the final form's value.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_forms_loop(Forms, Genv, Last) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, Last, Genv};
        false ->
            {values, V, Ng} = xae_eval(al_car(Forms), Genv),
            xae_eval_forms_loop(al_cdr(Forms), Ng, V)
    end.

%% Adds one non-&rest parameter or binding symbol into a macro-shadowing lexical map.
xae_mac_bind_one(P, Lex) ->
    S = case (is_list(P) andalso P =/= []) of
        true -> al_car(P);
        false -> P
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= [])) andalso (not (S =:= '&rest'))) of
        true -> al_put(Lex, string:lowercase(al_str(S)), true);
        false -> Lex
    end.

%% Adds a proper or dotted parameter list into a macro-shadowing lexical map.
xae_mac_bind_ps(Ps, Lex) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Lex;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> xae_mac_bind_ps(al_cdr(Ps), xae_mac_bind_one(al_car(Ps), Lex));
            false -> xae_mac_bind_one(Ps, Lex)
        end
    end.

%% Fast-path check testing whether a program (including inside modules) defines any defmacro.
xae_has_defmacro_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso is_atom(al_car(al_car(Forms)))) of
            true -> Hn = string:lowercase(al_str(al_car(al_car(Forms)))),
            case (Hn =:= "defmacro") of
                true -> true;
                false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(al_car(Forms))) andalso al_pairp(al_cdr(al_cdr(al_car(Forms))))) of
                    true -> case xae_has_defmacro_p(al_cdr(al_cdr(al_car(Forms)))) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xae_has_defmacro_p(al_cdr(Forms)) end;
                    false -> xae_has_defmacro_p(al_cdr(Forms))
                end
            end;
            false -> xae_has_defmacro_p(al_cdr(Forms))
        end
    end.

%% Detects !cap annotations on defmacro bodies so impure macros can be rejected.
xae_mac_cap_spec_p(X) ->
    case xae_sym_bang_p(X) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (is_list(X) andalso X =/= []) of true -> xae_sym_bang_p(al_car(X)); false -> nil end end.

%% Checks whether a symbol carries the reserved __xam_ internal macro-expander prefix.
xae_mac_xam_pfx_p(S) ->
    Low = string:lowercase(S),
    ((al_len(Low) >= 6) andalso (al_sub(Low, 0, 6) =:= "__xam_")).

%% Lists special forms, contract/proof keywords, and reserved prefixes that cannot be named by defmacro.
xae_mac_reserved_p(Hn) ->
    ((Hn =:= "nil") orelse (Hn =:= "t") orelse (Hn =:= "quote") orelse (Hn =:= "quasiquote") orelse (Hn =:= "unquote") orelse (Hn =:= "unquote-splicing") orelse (Hn =:= "if") orelse (Hn =:= "cond") orelse (Hn =:= "case") orelse (Hn =:= "match") orelse (Hn =:= "recv-match") orelse (Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind") orelse (Hn =:= "lambda") orelse (Hn =:= "progn") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "defmacro") orelse (Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type") orelse (Hn =:= "module") orelse (Hn =:= "import") orelse (Hn =:= "export") orelse (Hn =:= "law") orelse (Hn =:= "bidi-law") orelse (Hn =:= "verify-theorem") orelse (Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases") orelse (Hn =:= "setq") orelse (Hn =:= "defvar") orelse (Hn =:= "while") orelse (Hn =:= "with-arena") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values") orelse (Hn =:= "future") orelse (Hn =:= "map") orelse (Hn =:= "->>") orelse ((al_len(Hn) >= 5) andalso (al_sub(Hn, 0, 5) =:= "__xa_")) orelse ((al_len(Hn) >= 6) andalso (al_sub(Hn, 0, 6) =:= "__xam_")) orelse ((al_len(Hn) >= 7) andalso (al_sub(Hn, 0, 7) =:= "xa-std-"))).

%% Parses the numeric expansion id out of a __mg_<id>_... gensym name, returning -1 if malformed.
xae_mac_mgid_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> -1;
        false ->
            C = al_at(S, I),
            case (C =:= 95) of
                true -> case (I > 5) of
                    true -> Acc;
                    false -> -1
                end;
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> xae_mac_mgid_loop(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                    false -> -1
                end
            end
    end.

%% Collects all __mg_<id>_... gensym symbols passed into a macro via its arguments as legitimate pass-throughs.
% -spec xae_mac_mg_collect(list(any()), xae_str_set()) -> xae_str_set().
xae_mac_mg_collect(Stk, Am) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Am;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> S = string:lowercase(al_str(X)),
                case ((al_len(S) >= 7) andalso (al_sub(S, 0, 5) =:= "__mg_") andalso (xae_mac_mgid_loop(S, 5, al_len(S), 0) >= 0)) of
                    true -> xae_mac_mg_collect(Rem, al_put(Am, S, true));
                    false -> xae_mac_mg_collect(Rem, Am)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mac_mg_collect([al_car(X) | [al_cdr(X) | Rem]], Am);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_mg_collect(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Am);
                        false -> xae_mac_mg_collect(Rem, Am)
                    end
                end
            end
    end.

%% Macro output may only contain gensym-prefixed (__mg_<id>_...) symbols that this expansion generated itself
%% (id == its own expansion id) or that were handed to it in its arguments; anything else is a forged name.
%% Inserts a list of allowed keys into a membership set map.
% -spec xae_mac_ids_put(list(K), #{K => boolean()}) -> #{K => boolean()}.
xae_mac_ids_put(Ids, Am) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> Am;
        false -> xae_mac_ids_put(al_cdr(Ids), al_put(Am, al_car(Ids), true))
    end.

%% a name derived from a received/defined gensym: the full name followed by a suffix whose first character is not alphanumeric
% -spec xae_mac_derived_p(string(), xae_str_set(), integer(), integer()) -> boolean().
xae_mac_derived_p(S, Am, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
    C = al_at(S, I),
    (not (((C >= 48) andalso (C =< 57)) orelse ((C >= 97) andalso (C =< 122)) orelse ((C >= 65) andalso (C =< 90))))
end) of
            true -> case maps:is_key(al_sub(S, 0, I), Am) of
                true -> true;
                false -> xae_mac_derived_p(S, Am, al_wrap((I + 1)), N)
            end;
            false -> xae_mac_derived_p(S, Am, al_wrap((I + 1)), N)
        end
    end.

%% Audits macro expansion output, rejecting emitted __xa_/__xam_ internals and forged/colliding __mg_ gensyms; returns updated global gensym map.
% -spec xae_mac_chk_out_loop(list(any()), any(), any(), any(), xae_str_list(), #{string() => any()}) -> #{string() => any()}.
xae_mac_chk_out_loop(Stk, Args, Mid, Am, Dids, Gm) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Gm;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> S = string:lowercase(al_str(X)),
                case (((al_len(S) >= 5) andalso (al_sub(S, 0, 5) =:= "__xa_")) orelse ((al_len(S) >= 6) andalso (al_sub(S, 0, 6) =:= "__xam_"))) of
                    true -> xae_raise(("Macro output cannot emit internal symbol " ++ al_str(X)));
                    false -> case ((al_len(S) >= 7) andalso (al_sub(S, 0, 5) =:= "__mg_")) of
                        true -> Id = xae_mac_mgid_loop(S, 5, al_len(S), 0),
                        case (Id < 0) of
                            true -> xae_mac_chk_out_loop(Rem, Args, Mid, Am, Dids, Gm);
                            false -> case (Id == Mid) of
                                true -> xae_mac_chk_out_loop(Rem, Args, Mid, Am, Dids, al_put(Gm, S, Mid));
                                false -> Am2 = case is_number(Am) of
                                    true -> xae_mac_ids_put(Dids, xae_mac_mg_collect([Args], #{}));
                                    false -> Am
                                end,
                                case maps:is_key(S, Am2) of
                                    true -> xae_mac_chk_out_loop(Rem, Args, Mid, Am2, Dids, Gm);
                                    false -> case (al_truthy(xae_mac_derived_p(S, Am2, 7, al_len(S))) andalso al_truthy(begin
    Ow = maps:get(S, Gm, nil),
    ((Ow =:= nil orelse Ow =:= []) orelse (Ow =:= Mid))
end)) of
                                        true -> xae_mac_chk_out_loop(Rem, Args, Mid, Am2, Dids, al_put(Gm, S, Mid));
                                        false -> xae_raise(("Macro output cannot emit reserved gensym symbol " ++ al_str(X)))
                                    end
                                end
                            end
                        end;
                        false -> xae_mac_chk_out_loop(Rem, Args, Mid, Am, Dids, Gm)
                    end
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> case (is_atom(al_car(X)) andalso al_truthy(begin
    Sh = string:lowercase(al_str(al_car(X))),
    ((Sh =:= "__xa_vec_lit") orelse (Sh =:= "__xa_b_xa-try") orelse (Sh =:= "__xa_b_error"))
end)) of
                        true -> xae_mac_chk_out_loop([al_cdr(X) | Rem], Args, Mid, Am, Dids, Gm);
                        false -> xae_mac_chk_out_loop([al_car(X) | [al_cdr(X) | Rem]], Args, Mid, Am, Dids, Gm)
                    end;
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_chk_out_loop(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Args, Mid, Am, Dids, Gm);
                        false -> xae_mac_chk_out_loop(Rem, Args, Mid, Am, Dids, Gm)
                    end
                end
            end
    end.

%% Verifies user source code contains no forbidden __xam_ internal macro symbols.
xae_mac_chk_no_xam(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> case al_truthy(xae_mac_xam_pfx_p(al_str(X))) of
                    true -> xae_raise(("Forbidden internal macro symbol in user code: " ++ al_str(X)));
                    false -> xae_mac_chk_no_xam(Rem)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mac_chk_no_xam([al_car(X) | [al_cdr(X) | Rem]]);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_chk_no_xam(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem));
                        false -> xae_mac_chk_no_xam(Rem)
                    end
                end
            end
    end.

%% Parses defmacro fixed and &rest/dotted parameters, rejecting reserved, internal, and duplicate names.
xae_mac_parse_params(Ps, Seen, Fixed, Mname) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [lists:reverse(Fixed)];
        false -> case is_atom(Ps) of
            true -> Pn = string:lowercase(al_str(Ps)),
            case ((Pn =:= "nil") orelse (Pn =:= "t") orelse (Pn =:= "&rest") orelse al_truthy(xae_mac_xam_pfx_p(Pn)) orelse al_truthy(xae_pv_bad_bind_p(Pn, nil))) of
                true -> xae_raise(("Invalid defmacro rest parameter in " ++ Mname));
                false -> case maps:is_key(Pn, Seen) of
                    true -> xae_raise(("Duplicate defmacro parameter " ++ Pn ++ " in " ++ Mname));
                    false -> [lists:reverse(Fixed) | Ps]
                end
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> P = al_car(Ps),
                Tl = al_cdr(Ps),
                case (al_null(is_atom(P)) orelse (P =:= nil orelse P =:= []) orelse (P =:= true)) of
                    true -> xae_raise(("Invalid defmacro parameter in " ++ Mname));
                    false ->
                        Pn_1 = string:lowercase(al_str(P)),
                        case (Pn_1 =:= "&rest") of
                            true -> case ((not (is_list(Tl) andalso Tl =/= [])) orelse (not al_null(al_cdr(Tl))) orelse (not is_atom(al_car(Tl))) orelse al_null(al_car(Tl)) orelse (al_car(Tl) =:= true)) of
                                true -> xae_raise(("Malformed &rest parameter in defmacro " ++ Mname));
                                false ->
                                    Rn = string:lowercase(al_str(al_car(Tl))),
                                    case ((Rn =:= "&rest") orelse al_truthy(xae_mac_xam_pfx_p(Rn)) orelse al_truthy(xae_pv_bad_bind_p(Rn, nil))) of
                                        true -> xae_raise(("Invalid &rest parameter name in defmacro " ++ Mname));
                                        false -> case maps:is_key(Rn, Seen) of
                                            true -> xae_raise(("Duplicate defmacro parameter " ++ Rn ++ " in " ++ Mname));
                                            false -> [lists:reverse(Fixed) | al_car(Tl)]
                                        end
                                    end
                            end;
                            false -> case (al_truthy(xae_mac_xam_pfx_p(Pn_1)) orelse al_truthy(xae_pv_bad_bind_p(Pn_1, nil))) of
                                true -> xae_raise(("Invalid defmacro parameter " ++ Pn_1 ++ " in " ++ Mname));
                                false -> case maps:is_key(Pn_1, Seen) of
                                    true -> xae_raise(("Duplicate defmacro parameter " ++ Pn_1 ++ " in " ++ Mname));
                                    false -> xae_mac_parse_params(Tl, al_put(Seen, Pn_1, true), [P | Fixed], Mname)
                                end
                            end
                        end
                end;
                false -> xae_raise(("Malformed parameter list in defmacro " ++ Mname))
            end
        end
    end.

%% Rewrites auto-gensym foo# symbols inside quasiquoted vectors within a defmacro body.
xae_mac_rw_gs_vec(V, I, N, Depth, Acc) ->
    case (I >= N) of
        true -> al_apply(vec, lists:reverse(Acc));
        false -> xae_mac_rw_gs_vec(V, al_wrap((I + 1)), N, Depth, [xae_mac_rw_gs(al_at(V, I), true, Depth) | Acc])
    end.

%% Rewrites depth-0 quasiquoted foo# symbols into ,(sym (cat "__mg_" (str __xam_mid) "_foo")) hygiene forms.
xae_mac_rw_gs(Form, InQq, Depth) ->
    case is_atom(Form) of
        true -> case (al_truthy(InQq) andalso (Depth =:= 0)) of
            true ->
                St = al_str(Form),
                N = al_len(St),
                case ((N >= 2) andalso (al_at(St, al_wrap((N - 1))) =:= 35)) of
                    true -> [unquote, [sym, [cat, "__mg_", [str, '__xam_mid'], ("_" ++ al_sub(St, 0, al_wrap((N - 1))))]]];
                    false -> Form
                end;
            false -> Form
        end;
        false -> case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
            true -> case al_truthy(InQq) of
                true -> xae_mac_rw_gs_vec(Form, 0, al_len(Form), Depth, nil);
                false -> Form
            end;
            false -> case (not (is_list(Form) andalso Form =/= [])) of
                true -> Form;
                false -> Hd = al_car(Form),
                Tl = al_cdr(Form),
                case (not al_truthy(InQq)) of
                    true -> case (is_atom(Hd) andalso al_truthy(begin
    Hn = string:lowercase(al_str(Hd)),
    ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit"))
end)) of
                        true -> Form;
                        false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> [Hd, xae_mac_rw_gs(al_car(Tl), true, 0)];
                            false -> [xae_mac_rw_gs(Hd, nil, 0) | xae_mac_rw_gs(Tl, nil, 0)]
                        end
                    end;
                    false -> case (is_atom(Hd) andalso al_truthy(begin
    Hn_1 = string:lowercase(al_str(Hd)),
    ((Hn_1 =:= "unquote") orelse (Hn_1 =:= "unquote-splicing"))
end) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                        true -> case (Depth =:= 0) of
                            true -> [Hd, xae_mac_rw_gs(al_car(Tl), nil, 0)];
                            false -> [Hd, xae_mac_rw_gs(al_car(Tl), true, al_wrap((Depth - 1)))]
                        end;
                        false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                            true -> [Hd, xae_mac_rw_gs(al_car(Tl), true, al_wrap((Depth + 1)))];
                            false -> [xae_mac_rw_gs(Hd, true, Depth) | xae_mac_rw_gs(Tl, true, Depth)]
                        end
                    end
                end
            end
        end
    end.

%% Parses the numeric expansion id from a __mg_<id>_... symbol while scanning macro definitions and inputs.
xae_mac_parse_mg_id(S, I, N, Acc) ->
    case (I >= N) of
        true -> -1;
        false ->
            C = al_at(S, I),
            case (C =:= 95) of
                true -> case (I > 5) of
                    true -> Acc;
                    false -> -1
                end;
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> xae_mac_parse_mg_id(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                    false -> -1
                end
            end
    end.

%% Collects all pre-existing __mg_<id>_... symbol names embedded in a defmacro's own definition body.
xae_mac_mg_ids(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> S = string:lowercase(al_str(X)),
                N = al_len(S),
                V = case ((N > 6) andalso (al_sub(S, 0, 5) =:= "__mg_")) of
                    true -> xae_mac_parse_mg_id(S, 5, N, 0);
                    false -> -1
                end,
                xae_mac_mg_ids(Rem, case (V >= 0) of
    true -> [S | Acc];
    false -> Acc
end);
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mac_mg_ids([al_car(X) | [al_cdr(X) | Rem]], Acc);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_mg_ids(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Acc);
                        false -> xae_mac_mg_ids(Rem, Acc)
                    end
                end
            end
    end.

%% Finds the highest __mg_<id>_... expansion id already present in source so fresh gensym ids never collide.
xae_mac_max_mg(Stk, Best) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Best;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> S = string:lowercase(al_str(X)),
                N = al_len(S),
                case ((N > 6) andalso (al_sub(S, 0, 5) =:= "__mg_")) of
                    true ->
                        V = xae_mac_parse_mg_id(S, 5, N, 0),
                        xae_mac_max_mg(Rem, case (V > Best) of
    true -> V;
    false -> Best
end);
                    false -> xae_mac_max_mg(Rem, Best)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mac_max_mg([al_car(X) | [al_cdr(X) | Rem]], Best);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_max_mg(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Best);
                        false -> xae_mac_max_mg(Rem, Best)
                    end
                end
            end
    end.

%% Checks whether any depth-0 unquote hole inside a quasiquoted vector references a macro in mset.
xae_mac_uses_code_qq_vec(V, I, N, Depth, Mset, Lex) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xae_mac_uses_code_qq(al_at(V, I), Depth, Mset, Lex)) of
            true -> true;
            false -> xae_mac_uses_code_qq_vec(V, al_wrap((I + 1)), N, Depth, Mset, Lex)
        end
    end.

%% Walks a quasiquote template to detect unshadowed macro references inside evaluated unquote holes.
xae_mac_uses_code_qq(Form, Depth, Mset, Lex) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xae_mac_uses_code_qq_vec(Form, 0, al_len(Form), Depth, Mset, Lex);
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> nil;
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso al_truthy(begin
    Hn = string:lowercase(al_str(Hd)),
    ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"))
end) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true -> xae_mac_uses_code([[al_car(Tl) | Lex]], Mset);
                    false -> xae_mac_uses_code_qq(al_car(Tl), al_wrap((Depth - 1)), Mset, Lex)
                end;
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                    true -> xae_mac_uses_code_qq(al_car(Tl), al_wrap((Depth + 1)), Mset, Lex);
                    false -> case xae_mac_uses_code_qq(Hd, Depth, Mset, Lex) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xae_mac_uses_code_qq(Tl, Depth, Mset, Lex) end
                end
            end
        end
    end.

%% Pushes each sub-expression paired with the current lexical map onto the macro-usage search work stack.
xae_mac_push_lex(Xs, Lex, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_mac_push_lex(al_cdr(Xs), Lex, [[al_car(Xs) | Lex] | Stk]);
            false -> [[Xs | Lex] | Stk]
        end
    end.

%% Pushes let/let*/par-let initializers with appropriate shadowing maps onto the macro-usage work stack.
xae_mac_uses_let_bnds(Bnds, Lex, Blex, IsStar, Stk) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> [Stk | Blex];
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true ->
                    xae_mac_uses_let_bnds(al_cdr(Bnds), Lex, xae_mac_bind_one(al_car(B), Blex), IsStar, [[al_car(al_cdr(B)) | case al_truthy(IsStar) of
    true -> Blex;
    false -> Lex
end] | Stk]);
                false ->
                    Nb = case (is_list(B) andalso B =/= []) of
                        true -> xae_mac_bind_one(al_car(B), Blex);
                        false -> xae_mac_bind_one(B, Blex)
                    end,
                    xae_mac_uses_let_bnds(al_cdr(Bnds), Lex, Nb, IsStar, Stk)
            end
    end.

%% Pushes case clause bodies (skipping literal keys) onto the macro-usage work stack.
xae_mac_uses_case_cls(Cls, Lex, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xae_mac_uses_case_cls(al_cdr(Cls), Lex, case (is_list(Cl) andalso Cl =/= []) of
    true -> xae_mac_push_lex(al_cdr(Cl), Lex, Stk);
    false -> Stk
end)
    end.

%% Pushes match/recv-match arm bodies (and :after timeouts) with pattern-bound shadowing onto the work stack.
xae_mac_uses_match_cls(Cls, Isrecv, Lex, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_mac_uses_match_cls(al_cdr(Cls), Isrecv, Lex, Stk);
                false ->
                    Pat = al_car(Cl),
                    Crem = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso (is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso al_pairp(al_cdr(Pat))) of
                        true -> xae_mac_uses_match_cls(al_cdr(Cls), Isrecv, Lex, [[al_car(al_cdr(Pat)) | Lex] | xae_mac_push_lex(Crem, Lex, Stk)]);
                        false ->
                            Nlex = xae_mac_pat_lex([Pat], Lex),
                            xae_mac_uses_match_cls(al_cdr(Cls), Isrecv, Lex, xae_mac_push_lex(Crem, Nlex, Stk))
                    end
            end
    end.

%% Scope-aware check testing whether an AST contains any unshadowed reference to a macro in mset.
xae_mac_uses_code(Stk, Mset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            X = al_car(It),
            Lex = al_cdr(It),
            case is_atom(X) of
                true -> Sn = string:lowercase(al_str(X)),
                case (maps:is_key(Sn, Mset) andalso (not maps:is_key(Sn, Lex))) of
                    true -> true;
                    false -> xae_mac_uses_code(Rem, Mset)
                end;
                false -> case (not (is_list(X) andalso X =/= [])) of
                    true -> xae_mac_uses_code(Rem, Mset);
                    false -> case (not is_atom(al_car(X))) of
                        true -> xae_mac_uses_code(xae_mac_push_lex(X, Lex, Rem), Mset);
                        false -> Hd = al_car(X),
                        Tl = al_cdr(X),
                        Hn = string:lowercase(al_str(al_car(X))),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> xae_mac_uses_code(Rem, Mset);
                            false -> case ((Hn =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                                true -> case al_truthy(xae_mac_uses_code_qq(al_car(Tl), 0, Mset, Lex)) of
                                    true -> true;
                                    false -> xae_mac_uses_code(Rem, Mset)
                                end;
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso (is_list(Tl) andalso Tl =/= [])) of
                                    true -> Pr = xae_mac_uses_let_bnds(al_car(Tl), Lex, Lex, (Hn =:= "let*"), Rem),
                                    xae_mac_uses_code(xae_mac_push_lex(al_cdr(Tl), al_cdr(Pr), al_car(Pr)), Mset);
                                    false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso (is_list(Tl) andalso Tl =/= []) andalso al_pairp(al_cdr(Tl))) of
                                        true -> Nlex = xae_mac_bind_ps(al_car(Tl), Lex),
                                        xae_mac_uses_code([[al_car(al_cdr(Tl)) | Lex] | xae_mac_push_lex(al_cdr(al_cdr(Tl)), Nlex, Rem)], Mset);
                                        false -> case ((Hn =:= "lambda") andalso (is_list(Tl) andalso Tl =/= [])) of
                                            true -> xae_mac_uses_code(xae_mac_push_lex(al_cdr(Tl), xae_mac_bind_ps(al_car(Tl), Lex), Rem), Mset);
                                            false -> case ((Hn =:= "case") andalso (is_list(Tl) andalso Tl =/= [])) of
                                                true -> xae_mac_uses_code([[al_car(Tl) | Lex] | xae_mac_uses_case_cls(al_cdr(Tl), Lex, Rem)], Mset);
                                                false -> case ((Hn =:= "match") andalso (is_list(Tl) andalso Tl =/= [])) of
                                                    true -> xae_mac_uses_code([[al_car(Tl) | Lex] | xae_mac_uses_match_cls(al_cdr(Tl), nil, Lex, Rem)], Mset);
                                                    false -> case (Hn =:= "recv-match") of
                                                        true -> xae_mac_uses_code(xae_mac_uses_match_cls(Tl, true, Lex, Rem), Mset);
                                                        false -> xae_mac_uses_code([[Hd | Lex] | xae_mac_push_lex(Tl, Lex, Rem)], Mset)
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

%% Fast syntactic pre-check testing whether any symbol in an AST matches a registered macro name.
% -spec xae_mac_uses_any(list(any()), xae_str_set()) -> boolean().
xae_mac_uses_any(Stk, Mset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> case maps:is_key(string:lowercase(al_str(X)), Mset) of
                    true -> true;
                    false -> xae_mac_uses_any(Rem, Mset)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xae_mac_uses_any([al_car(X) | [al_cdr(X) | Rem]], Mset);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xae_mac_uses_any(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), Rem), Mset);
                        false -> xae_mac_uses_any(Rem, Mset)
                    end
                end
            end
    end.

%% Pre-scans top-level defmacro forms to validate names, purity, uniqueness, and parameters before expansion.
% -spec xae_mac_collect_set(list(any()), xae_str_set()) -> xae_str_set().
xae_mac_collect_set(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (string:lowercase(al_str(al_car(F))) =:= "defmacro")) of
                true ->
                    case ((not al_truthy(xae_proper_list_p(F))) orelse (xae_proper_list_len_loop(F, 0) < 4) orelse (not is_atom(al_car(al_cdr(F))))) of
                        true -> xae_raise("Malformed defmacro");
                        false ->
                            Mn = string:lowercase(al_str(al_car(al_cdr(F)))),
                            Body = al_cdr(al_cdr(al_cdr(F))),
                            case al_truthy(xae_mac_reserved_p(Mn)) of
                                true -> xae_raise(("Cannot define defmacro with reserved name: " ++ Mn));
                                false -> case maps:is_key(Mn, Acc) of
                                    true -> xae_raise(("Duplicate defmacro: " ++ Mn));
                                    false -> case (al_pairp(al_cdr(Body)) andalso al_truthy(xae_mac_cap_spec_p(al_car(Body)))) of
                                        true -> xae_raise(("defmacro must be pure; capability annotations are not allowed on " ++ Mn));
                                        false -> _P = xae_mac_parse_params(al_nth(2, F), #{}, nil, Mn),
                                        xae_mac_collect_set(al_cdr(Forms), al_put(Acc, Mn, true))
                                    end
                                end
                            end
                    end;
                false -> xae_mac_collect_set(al_cdr(Forms), Acc)
            end
    end.

%% Binds macro call arguments to fixed parameters and an optional &rest parameter, raising on arity mismatch.
xae_mac_bind_args(Fixed, RestSym, Args, Lenv, Mname) ->
    case (Fixed =:= nil orelse Fixed =:= []) of
        true -> case (RestSym =:= nil orelse RestSym =:= []) of
            true ->
                case (Args =:= nil orelse Args =:= []) of
                    true -> Lenv;
                    false -> xae_raise(("Macro " ++ Mname ++ " arity mismatch"))
                end;
            false -> [[RestSym | Args] | Lenv]
        end;
        false -> case (not (is_list(Args) andalso Args =/= [])) of
            true -> xae_raise(("Macro " ++ Mname ++ " expects more arguments"));
            false -> xae_mac_bind_args(al_cdr(Fixed), RestSym, al_cdr(Args), [[al_car(Fixed) | al_car(Args)] | Lenv], Mname)
        end
    end.

%% Executes one defmacro invocation in the sandboxed macro env with a fresh __xam_mid and audits its output against gm.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_apply(Mrec, Args, Mid, Menv, Gm) ->
    Mname = al_at(Mrec, 0),
    Fixed = al_at(Mrec, 1),
    RestSym = al_at(Mrec, 2),
    Body = al_at(Mrec, 3),
    Lenv0 = [['__xam_mid' | Mid]],
    Nargs = xae_proper_list_len_loop(Args, 0),
    Nfix = xae_proper_list_len_loop(Fixed, 0),
    _Arity = case (Nargs < 0) of
        true -> true;
        false -> case ((RestSym =:= nil orelse RestSym =:= []) andalso (not (Nargs =:= Nfix))) of
            true -> xae_raise(("Macro " ++ Mname ++ " expects " ++ al_str(Nfix) ++ " arg(s)"));
            false -> case ((not (RestSym =:= nil orelse RestSym =:= [])) andalso (Nargs < Nfix)) of
                true -> xae_raise(("Macro " ++ Mname ++ " expects at least " ++ al_str(Nfix) ++ " arg(s)"));
                false -> true
            end
        end
    end,
    Lenv = xae_mac_bind_args(Fixed, RestSym, Args, Lenv0, Mname),
    {values, Res, _Ng} = xae_eval_nt(Body, Lenv, Menv),
    Gm2 = xae_mac_chk_out_loop([Res], Args, Mid, 0, al_vec_get_or(Mrec, 4, nil), Gm),
    {values, Res, Gm2}.

%% Macro-expands a list of expressions left-to-right, threading the gensym counter and total expansion budget.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_list(Xs, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            {values, V, M1, T1} = xae_mac_exp_expr(al_car(Xs), Mmap, Lex, 0, Mid, Tot, Menv),
            xae_mac_exp_list(al_cdr(Xs), Mmap, Lex, M1, T1, Menv, [V | Acc])
    end.

%% Macro-expands unquote holes inside a quasiquoted vector literal.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_qq_vec(V, I, N, Depth, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (I >= N) of
        true -> {values, al_apply(vec, lists:reverse(Acc)), Mid, Tot};
        false ->
            {values, Ev, M1, T1} = xae_mac_exp_qq(al_at(V, I), Depth, Mmap, Lex, Mid, Tot, Menv),
            xae_mac_exp_qq_vec(V, al_wrap((I + 1)), N, Depth, Mmap, Lex, M1, T1, Menv, [Ev | Acc])
    end.

%% Macro-expands only depth-0 unquote/unquote-splicing holes inside quasiquote templates.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_qq(Form, Depth, Mmap, Lex, Mid, Tot, Menv) ->
    case (is_tuple(Form) andalso element(1, Form) =:= al_vec) of
        true -> xae_mac_exp_qq_vec(Form, 0, al_len(Form), Depth, Mmap, Lex, Mid, Tot, Menv, nil);
        false -> case (not (is_list(Form) andalso Form =/= [])) of
            true -> {values, Form, Mid, Tot};
            false -> Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso al_truthy(begin
    Hn = string:lowercase(al_str(Hd)),
    ((Hn =:= "unquote") orelse (Hn =:= "unquote-splicing"))
end) andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true ->
                        {values, V, M1, T1} = xae_mac_exp_expr(al_car(Tl), Mmap, Lex, 0, Mid, Tot, Menv),
                        {values, [Hd, V], M1, T1};
                    false ->
                        {values, V_1, M1_1, T1_1} = xae_mac_exp_qq(al_car(Tl), al_wrap((Depth - 1)), Mmap, Lex, Mid, Tot, Menv),
                        {values, [Hd, V_1], M1_1, T1_1}
                end;
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso (is_list(Tl) andalso Tl =/= []) andalso al_null(al_cdr(Tl))) of
                    true -> {values, V_2, M1_2, T1_2} = xae_mac_exp_qq(al_car(Tl), al_wrap((Depth + 1)), Mmap, Lex, Mid, Tot, Menv),
                    {values, [Hd, V_2], M1_2, T1_2};
                    false -> {values, A, M1_3, T1_3} = xae_mac_exp_qq(Hd, Depth, Mmap, Lex, Mid, Tot, Menv),
                    {values, D, M2, T2} = xae_mac_exp_qq(Tl, Depth, Mmap, Lex, M1_3, T1_3, Menv),
                    {values, [A | D], M2, T2}
                end
            end
        end
    end.

%% Macro-expands let/let*/par-let initializers while tracking sequential vs parallel lexical shadowing of macros.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_let_bnds(Bnds, Mmap, Lex, Blex, IsStar, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> {values, lists:reverse(Acc), Blex, Mid, Tot};
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true -> {values, V, M1, T1} = xae_mac_exp_expr(al_car(al_cdr(B)), Mmap, case al_truthy(IsStar) of
    true -> Blex;
    false -> Lex
end, 0, Mid, Tot, Menv),
                xae_mac_exp_let_bnds(al_cdr(Bnds), Mmap, Lex, xae_mac_bind_one(al_car(B), Blex), IsStar, M1, T1, Menv, [[al_car(B), V] | Acc]);
                false -> case ((is_list(B) andalso B =/= []) andalso al_null(al_cdr(B))) of
                    true -> xae_mac_exp_let_bnds(al_cdr(Bnds), Mmap, Lex, xae_mac_bind_one(al_car(B), Blex), IsStar, Mid, Tot, Menv, [B | Acc]);
                    false -> case is_atom(B) of
                        true -> xae_mac_exp_let_bnds(al_cdr(Bnds), Mmap, Lex, xae_mac_bind_one(B, Blex), IsStar, Mid, Tot, Menv, [B | Acc]);
                        false -> xae_mac_exp_let_bnds(al_cdr(Bnds), Mmap, Lex, Blex, IsStar, Mid, Tot, Menv, [B | Acc])
                    end
                end
            end
    end.

%% Macro-expands test and body forms across all clauses of a cond expression.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_cond(Cls, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    {values, Ncl, M1, T1} = xae_mac_exp_list(Cl, Mmap, Lex, Mid, Tot, Menv, nil),
                    xae_mac_exp_cond(al_cdr(Cls), Mmap, Lex, M1, T1, Menv, [Ncl | Acc]);
                false -> xae_mac_exp_cond(al_cdr(Cls), Mmap, Lex, Mid, Tot, Menv, [Cl | Acc])
            end
    end.

%% Macro-expands body expressions of case clauses while leaving datum keys unexpanded.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_case(Cls, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    {values, Nb, M1, T1} = xae_mac_exp_list(al_cdr(Cl), Mmap, Lex, Mid, Tot, Menv, nil),
                    xae_mac_exp_case(al_cdr(Cls), Mmap, Lex, M1, T1, Menv, [[al_car(Cl) | Nb] | Acc]);
                false -> xae_mac_exp_case(al_cdr(Cls), Mmap, Lex, Mid, Tot, Menv, [Cl | Acc])
            end
    end.

%% Pushes all elements (and dotted tail) of a pattern list onto the pattern-binder extraction stack.
xae_mac_push_any(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_mac_push_any(al_cdr(Xs), [al_car(Xs) | Stk]);
            false -> [Xs | Stk]
        end
    end.

%% Extracts pattern-bound variable names into the lexical map so macro calls shadowed by match vars are skipped.
xae_mac_pat_lex(Stk, Lex) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Lex;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((P =:= nil orelse P =:= []) orelse (P =:= true) orelse is_number(P) orelse is_list(P)) of
                true -> xae_mac_pat_lex(Rem, Lex);
                false -> case is_atom(P) of
                    true -> S = string:lowercase(al_str(P)),
                    case ((S =:= "_") orelse (S =:= "else")) of
                        true -> xae_mac_pat_lex(Rem, Lex);
                        false -> xae_mac_pat_lex(Rem, al_put(Lex, S, true))
                    end;
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> case (is_atom(al_car(P)) andalso ((al_car(P) =:= quote) orelse (al_car(P) =:= '__xa_vec_lit'))) of
                            true -> xae_mac_pat_lex(Rem, Lex);
                            false -> xae_mac_pat_lex(xae_mac_push_any(al_cdr(P), Rem), Lex)
                        end;
                        false -> xae_mac_pat_lex(Rem, Lex)
                    end
                end
            end
    end.

%% Macro-expands match/recv-match guards, bodies, and :after timeouts under per-arm pattern-bound scopes.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_match(Cls, Isrecv, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl)))) of
                true -> xae_mac_exp_match(al_cdr(Cls), Isrecv, Mmap, Lex, Mid, Tot, Menv, [Cl | Acc]);
                false ->
                    Pat = al_car(Cl),
                    Crem = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso (is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso al_pairp(al_cdr(Pat))) of
                        true ->
                            {values, Nt, M1, T1} = xae_mac_exp_expr(al_car(al_cdr(Pat)), Mmap, Lex, 0, Mid, Tot, Menv),
                            {values, Nb, M2, T2} = xae_mac_exp_list(Crem, Mmap, Lex, M1, T1, Menv, nil),
                            xae_mac_exp_match(al_cdr(Cls), Isrecv, Mmap, Lex, M2, T2, Menv, [[[al_car(Pat), Nt] | Nb] | Acc]);
                        false ->
                            Nlex = xae_mac_pat_lex([Pat], Lex),
                            case (is_atom(al_car(Crem)) andalso (string:lowercase(al_str(al_car(Crem))) =:= ":when") andalso al_pairp(al_cdr(Crem)) andalso al_pairp(al_cdr(al_cdr(Crem)))) of
                                true ->
                                    {values, Ng, M1_1, T1_1} = xae_mac_exp_expr(al_car(al_cdr(Crem)), Mmap, Nlex, 0, Mid, Tot, Menv),
                                    {values, Nb_1, M2_1, T2_1} = xae_mac_exp_list(al_cdr(al_cdr(Crem)), Mmap, Nlex, M1_1, T1_1, Menv, nil),
                                    xae_mac_exp_match(al_cdr(Cls), Isrecv, Mmap, Lex, M2_1, T2_1, Menv, [[Pat | [al_car(Crem) | [Ng | Nb_1]]] | Acc]);
                                false ->
                                    {values, Nb_2, M1_2, T1_2} = xae_mac_exp_list(Crem, Mmap, Nlex, Mid, Tot, Menv, nil),
                                    xae_mac_exp_match(al_cdr(Cls), Isrecv, Mmap, Lex, M1_2, T1_2, Menv, [[Pat | Nb_2] | Acc])
                            end
                    end
            end
    end.

%% Macro-expands ->> pipeline steps: expands arguments for symbol-headed steps and head+arguments for compound-headed steps.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_tsteps(Sts, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Sts) andalso Sts =/= [])) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            St = al_car(Sts),
            case ((is_list(St) andalso St =/= []) andalso is_atom(al_car(St))) of
                true -> {values, Na, M1, T1} = xae_mac_exp_list(al_cdr(St), Mmap, Lex, Mid, Tot, Menv, nil),
                xae_mac_exp_tsteps(al_cdr(Sts), Mmap, Lex, M1, T1, Menv, [[al_car(St) | Na] | Acc]);
                false -> case ((is_list(St) andalso St =/= []) andalso al_pairp(al_car(St)) andalso al_truthy(xae_proper_list_p(St))) of
                    true -> {values, Ns, M1_1, T1_1} = xae_mac_exp_list(St, Mmap, Lex, Mid, Tot, Menv, nil),
                    xae_mac_exp_tsteps(al_cdr(Sts), Mmap, Lex, M1_1, T1_1, Menv, [Ns | Acc]);
                    false -> xae_mac_exp_tsteps(al_cdr(Sts), Mmap, Lex, Mid, Tot, Menv, [St | Acc])
                end
            end
    end.

%% Core recursive macro expander enforcing lexical shadowing, depth limit (256), and total count limit (200,000).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_expr(Expr, Mmap, Lex, Step, Mid, Tot, Menv) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> {values, Expr, Mid, Tot};
        false -> case ((Step =:= 0) andalso (not al_truthy(xae_mac_uses_any([Expr], Mmap)))) of
            true -> {values, Expr, Mid, Tot};
            false -> case (not al_truthy(xae_proper_list_p(Expr))) of
                true -> case (is_atom(al_car(Expr)) andalso al_truthy(begin
    Hn = string:lowercase(al_str(al_car(Expr))),
    (maps:is_key(Hn, Mmap) andalso (not maps:is_key(Hn, Lex)))
end)) of
                    true -> xae_raise(("Malformed macro call: improper argument list in " ++ al_str(al_car(Expr))));
                    false -> {values, Expr, Mid, Tot}
                end;
                false -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                case (not is_atom(Hd)) of
                    true -> xae_mac_exp_list(Expr, Mmap, Lex, Mid, Tot, Menv, nil);
                    false ->
                        Hn_1 = string:lowercase(al_str(Hd)),
                        case ((Hn_1 =:= "quote") orelse (Hn_1 =:= "__xa_vec_lit")) of
                            true -> {values, Expr, Mid, Tot};
                            false -> case ((Hn_1 =:= "quasiquote") andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                true -> {values, V, M1, T1} = xae_mac_exp_qq(al_car(Args), 0, Mmap, Lex, Mid, Tot, Menv),
                                {values, [Hd, V], M1, T1};
                                false -> case (((Hn_1 =:= "let") orelse (Hn_1 =:= "let*") orelse (Hn_1 =:= "par-let")) andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> {values, Nb, Blex, M1_1, T1_1} = xae_mac_exp_let_bnds(al_car(Args), Mmap, Lex, Lex, (Hn_1 =:= "let*"), Mid, Tot, Menv, nil),
                                    {values, Nbody, M2, T2} = xae_mac_exp_list(al_cdr(Args), Mmap, Blex, M1_1, T1_1, Menv, nil),
                                    {values, [Hd | [Nb | Nbody]], M2, T2};
                                    false -> case (((Hn_1 =:= "bind") orelse (Hn_1 =:= "mv-let")) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> {values, Np, M1_2, T1_2} = xae_mac_exp_expr(al_car(al_cdr(Args)), Mmap, Lex, 0, Mid, Tot, Menv),
                                        {values, Nbody_1, M2_1, T2_1} = xae_mac_exp_list(al_cdr(al_cdr(Args)), Mmap, xae_mac_bind_ps(al_car(Args), Lex), M1_2, T1_2, Menv, nil),
                                        {values, [Hd | [al_car(Args) | [Np | Nbody_1]]], M2_1, T2_1};
                                        false -> case ((Hn_1 =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> {values, Nbody_2, M1_3, T1_3} = xae_mac_exp_list(al_cdr(Args), Mmap, xae_mac_bind_ps(al_car(Args), Lex), Mid, Tot, Menv, nil),
                                            {values, [Hd | [al_car(Args) | Nbody_2]], M1_3, T1_3};
                                            false -> case (Hn_1 =:= "cond") of
                                                true -> {values, Ncls, M1_4, T1_4} = xae_mac_exp_cond(Args, Mmap, Lex, Mid, Tot, Menv, nil),
                                                {values, [Hd | Ncls], M1_4, T1_4};
                                                false -> case ((Hn_1 =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                    true -> {values, Nk, M1_5, T1_5} = xae_mac_exp_expr(al_car(Args), Mmap, Lex, 0, Mid, Tot, Menv),
                                                    {values, Ncls_1, M2_2, T2_2} = xae_mac_exp_case(al_cdr(Args), Mmap, Lex, M1_5, T1_5, Menv, nil),
                                                    {values, [Hd | [Nk | Ncls_1]], M2_2, T2_2};
                                                    false -> case ((Hn_1 =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                        true -> {values, Ns, M1_6, T1_6} = xae_mac_exp_expr(al_car(Args), Mmap, Lex, 0, Mid, Tot, Menv),
                                                        {values, Ncls_2, M2_3, T2_3} = xae_mac_exp_match(al_cdr(Args), nil, Mmap, Lex, M1_6, T1_6, Menv, nil),
                                                        {values, [Hd | [Ns | Ncls_2]], M2_3, T2_3};
                                                        false -> case (Hn_1 =:= "recv-match") of
                                                            true -> {values, Ncls_3, M1_7, T1_7} = xae_mac_exp_match(Args, true, Mmap, Lex, Mid, Tot, Menv, nil),
                                                            {values, [Hd | Ncls_3], M1_7, T1_7};
                                                            false -> case ((Hn_1 =:= "->>") andalso (is_list(Args) andalso Args =/= [])) of
                                                                true -> {values, Nf, M1_8, T1_8} = xae_mac_exp_expr(al_car(Args), Mmap, Lex, 0, Mid, Tot, Menv),
                                                                {values, Nsts, M2_4, T2_4} = xae_mac_exp_tsteps(al_cdr(Args), Mmap, Lex, M1_8, T1_8, Menv, nil),
                                                                {values, [Hd | [Nf | Nsts]], M2_4, T2_4};
                                                                false -> case (maps:is_key(Hn_1, Mmap) andalso (not maps:is_key(Hn_1, Lex))) of
                                                                    true -> case (Step >= 256) of
                                                                        true -> xae_raise(("Macro expansion depth limit exceeded in " ++ Hn_1));
                                                                        false -> case (al_car(Tot) >= 200000) of
                                                                            true -> xae_raise("Macro expansion count limit exceeded");
                                                                            false -> {values, Ex, Gm2} = xae_mac_apply(maps:get(Hn_1, Mmap, nil), Args, Mid, Menv, al_cdr(Tot)),
                                                                            xae_mac_exp_expr(Ex, Mmap, Lex, al_wrap((Step + 1)), (Mid + 1), [al_wrap((al_car(Tot) + 1)) | Gm2], Menv)
                                                                        end
                                                                    end;
                                                                    false -> {values, Na, M1_9, T1_9} = xae_mac_exp_list(Args, Mmap, Lex, Mid, Tot, Menv, nil),
                                                                    {values, [Hd | Na], M1_9, T1_9}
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

%% Repeatedly expands a top-level macro call until its head is no longer a macro, enforcing depth/count limits.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_top_mac(F, Mmap, Step, Mid, Tot, Menv) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso maps:is_key(string:lowercase(al_str(al_car(F))), Mmap)) of
        true ->
            Hn = string:lowercase(al_str(al_car(F))),
            case (not al_truthy(xae_proper_list_p(F))) of
                true -> xae_raise(("Malformed macro call in " ++ Hn));
                false -> case (Step >= 256) of
                    true -> xae_raise(("Macro expansion depth limit exceeded in " ++ Hn));
                    false -> case (al_car(Tot) >= 200000) of
                        true -> xae_raise("Macro expansion count limit exceeded");
                        false -> {values, Ex, Gm2} = xae_mac_apply(maps:get(Hn, Mmap, nil), al_cdr(F), Mid, Menv, al_cdr(Tot)),
                        xae_mac_exp_top_mac(Ex, Mmap, al_wrap((Step + 1)), (Mid + 1), [al_wrap((al_car(Tot) + 1)) | Gm2], Menv)
                    end
                end
            end;
        false -> {values, F, Mid, Tot}
    end.

%% Macro-expands inline refinement predicates on typed (name type pred) parameters.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_params(Ps, Mmap, Lex, Mid, Tot, Menv, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso (xae_proper_list_len_loop(P, 0) =:= 3)) of
                true ->
                    {values, Np, M1, T1} = xae_mac_exp_expr(al_nth(2, P), Mmap, Lex, 0, Mid, Tot, Menv),
                    xae_mac_exp_params(al_cdr(Ps), Mmap, Lex, M1, T1, Menv, [[al_car(P), al_car(al_cdr(P)), Np] | Acc]);
                false -> xae_mac_exp_params(al_cdr(Ps), Mmap, Lex, Mid, Tot, Menv, [P | Acc])
            end
    end.

%% Re-wraps macro-expanded forms emitted inside a module body with __xa_mod_top ownership tags.
xae_mac_wrap_mtop_onto(Own, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xae_mac_wrap_mtop_onto(Own, al_cdr(Xs), [['__xa_mod_top', Own, al_car(Xs)] | Acc])
    end.

%% Expands top-level forms (splicing progn outputs, rejecting emitted modules, and expanding defs/laws).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_exp_top_loop(Todo, Mmap, Mid, Tot, Menv, Acc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> {values, lists:reverse(Acc), Mid, Tot};
        false ->
            F = al_car(Todo),
            Rem = al_cdr(Todo),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "module") of
                        true -> xae_raise("Macro expansion cannot emit (module ...) declarations");
                        false -> case (Hn =:= "defmacro") of
                            true -> case (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))) andalso maps:is_key(string:lowercase(al_str(al_car(al_cdr(F)))), Mmap)) of
                                true -> xae_mac_exp_top_loop(Rem, Mmap, Mid, Tot, Menv, Acc);
                                false -> case (al_truthy(xae_mac_uses_any([F], Mmap)) andalso (xae_proper_list_len_loop(F, 0) >= 4)) of
                                    true -> Mlex = xae_mac_bind_ps(al_nth(2, F), #{}),
                                    {values, Nb, M1, T1} = xae_mac_exp_list(al_cdr(al_cdr(al_cdr(F))), Mmap, Mlex, Mid, Tot, Menv, nil),
                                    xae_mac_exp_top_loop(Rem, Mmap, M1, T1, Menv, [[al_car(F) | [al_car(al_cdr(F)) | [al_nth(2, F) | Nb]]] | Acc]);
                                    false -> xae_mac_exp_top_loop(Rem, Mmap, Mid, Tot, Menv, [F | Acc])
                                end
                            end;
                            false -> case maps:is_key(Hn, Mmap) of
                                true -> {values, Ef, M1_1, T1_1} = xae_mac_exp_top_mac(F, Mmap, 0, Mid, Tot, Menv),
                                case ((is_list(Ef) andalso Ef =/= []) andalso is_atom(al_car(Ef)) andalso (string:lowercase(al_str(al_car(Ef))) =:= "progn") andalso al_truthy(xae_proper_list_p(Ef))) of
                                    true -> xae_mac_exp_top_loop((al_cdr(Ef) ++ Rem), Mmap, M1_1, T1_1, Menv, Acc);
                                    false -> xae_mac_exp_top_loop([Ef | Rem], Mmap, M1_1, T1_1, Menv, Acc)
                                end;
                                false -> case ((Hn =:= "progn") andalso al_truthy(xae_proper_list_p(F))) of
                                    true -> xae_mac_exp_top_loop((al_cdr(F) ++ Rem), Mmap, Mid, Tot, Menv, Acc);
                                    false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type") orelse (Hn =:= "export")) of
                                        true -> xae_mac_exp_top_loop(Rem, Mmap, Mid, Tot, Menv, [F | Acc]);
                                        false -> case (not al_truthy(xae_mac_uses_any([F], Mmap))) of
                                            true -> xae_mac_exp_top_loop(Rem, Mmap, Mid, Tot, Menv, [F | Acc]);
                                            false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) =:= 3)) of
                                                true -> Own = al_car(al_cdr(F)),
                                                Inn = al_nth(2, F),
                                                {values, Eout, M1_2, T1_2} = xae_mac_exp_top_loop([Inn], Mmap, Mid, Tot, Menv, nil),
                                                xae_mac_exp_top_loop(Rem, Mmap, M1_2, T1_2, Menv, xae_mac_wrap_mtop_onto(Own, Eout, Acc));
                                                false -> case (((Hn =:= "law") orelse (Hn =:= "bidi-law") orelse (Hn =:= "verify-theorem")) andalso (xae_proper_list_len_loop(F, 0) =:= 5)) of
                                                    true -> Lex = xae_mac_bind_ps(al_nth(2, F), #{}),
                                                    {values, E1, M1_3, T1_3} = xae_mac_exp_expr(al_nth(3, F), Mmap, Lex, 0, Mid, Tot, Menv),
                                                    {values, E2, M2, T2} = xae_mac_exp_expr(al_nth(4, F), Mmap, Lex, 0, M1_3, T1_3, Menv),
                                                    xae_mac_exp_top_loop(Rem, Mmap, M2, T2, Menv, [[al_car(F), al_car(al_cdr(F)), al_nth(2, F), E1, E2] | Acc]);
                                                    false -> case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                                                        true -> Ps = al_nth(2, F),
                                                        Lex_1 = xae_mac_bind_ps(Ps, #{}),
                                                        After = al_cdr(al_cdr(al_cdr(F))),
                                                        HasRet = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->") andalso al_pairp(al_cdr(After)) andalso al_pairp(al_cdr(al_cdr(After)))),
                                                        After1 = case al_truthy(HasRet) of
                                                            true -> al_cdr(al_cdr(After));
                                                            false -> After
                                                        end,
                                                        HasCap = case (is_list(After1) andalso After1 =/= []) of true -> case al_pairp(al_cdr(After1)) of true -> xae_mac_cap_spec_p(al_car(After1)); false -> nil end; false -> nil end,
                                                        Body = case al_truthy(HasCap) of
                                                            true -> al_cdr(After1);
                                                            false -> After1
                                                        end,
                                                        {values, Nps, M0, T0} = xae_mac_exp_params(Ps, Mmap, Lex_1, Mid, Tot, Menv, nil),
                                                        {values, Nret, M1_4, T1_4} = case (al_truthy(HasRet) andalso al_pairp(al_car(al_cdr(After))) andalso (xae_proper_list_len_loop(al_car(al_cdr(After)), 0) =:= 2) andalso al_pairp(al_car(al_cdr(al_car(al_cdr(After)))))) of
                                                            true ->
                                                                {values, Rp, Mr, Tr} = xae_mac_exp_expr(al_car(al_cdr(al_car(al_cdr(After)))), Mmap, al_put(Lex_1, "result", true), 0, M0, T0, Menv),
                                                                {values, [al_car(al_car(al_cdr(After))), Rp], Mr, Tr};
                                                            false ->
                                                                {values, case al_truthy(HasRet) of
    true -> al_car(al_cdr(After));
    false -> nil
end, M0, T0}
                                                        end,
                                                        {values, Nb_1, M2_1, T2_1} = xae_mac_exp_list(Body, Mmap, Lex_1, M1_4, T1_4, Menv, nil),
                                                        Wcap = case al_truthy(HasCap) of
                                                            true -> [al_car(After1) | Nb_1];
                                                            false -> Nb_1
                                                        end,
                                                        Wret = case al_truthy(HasRet) of
                                                            true -> [al_car(After) | [Nret | Wcap]];
                                                            false -> Wcap
                                                        end,
                                                        Nf = [al_car(F) | [al_car(al_cdr(F)) | [Nps | Wret]]],
                                                        xae_mac_exp_top_loop(Rem, Mmap, M2_1, T2_1, Menv, [Nf | Acc]);
                                                        false -> {values, Ef_1, M1_5, T1_5} = xae_mac_exp_expr(F, Mmap, #{}, 0, Mid, Tot, Menv),
                                                        xae_mac_exp_top_loop(Rem, Mmap, M1_5, T1_5, Menv, [Ef_1 | Acc])
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end;
                false -> xae_mac_exp_top_loop(Rem, Mmap, Mid, Tot, Menv, [F | Acc])
            end
    end.

%% Checks whether a def/defun carries a capability annotation so impure helpers are excluded from the macro env.
xae_mac_def_has_cap_p(F) ->
    After = al_cdr(al_cdr(al_cdr(F))),
    HasRet = ((is_list(After) andalso After =/= []) andalso is_atom(al_car(After)) andalso (string:lowercase(al_str(al_car(After))) =:= "->") andalso al_pairp(al_cdr(After)) andalso al_pairp(al_cdr(al_cdr(After)))),
    After1 = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(After));
        false -> After
    end,
    case (is_list(After1) andalso After1 =/= []) of true -> case al_pairp(al_cdr(After1)) of true -> xae_mac_cap_spec_p(al_car(After1)); false -> nil end; false -> nil end.

%% Single pass marking helper functions as blocked if they reference any currently blocked macro or helper.
xae_mac_blocked_pass(Forms, Blocked, Changed) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Blocked | Changed];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                        true ->
                            Nm = string:lowercase(al_str(xae_def_hdr_name(al_car(al_cdr(F))))),
                            Hlex = xae_mac_bind_ps(al_nth(2, F), #{}),
                            case ((not maps:is_key(Nm, Blocked)) andalso al_truthy(xae_mac_uses_code(xae_mac_push_lex(al_cdr(al_cdr(al_cdr(F))), Hlex, nil), Blocked))) of
                                true -> xae_mac_blocked_pass(al_cdr(Forms), al_put(Blocked, Nm, true), true);
                                false -> xae_mac_blocked_pass(al_cdr(Forms), Blocked, Changed)
                            end;
                        false -> xae_mac_blocked_pass(al_cdr(Forms), Blocked, Changed)
                    end;
                false -> xae_mac_blocked_pass(al_cdr(Forms), Blocked, Changed)
            end
    end.

%% Computes the transitive closure of definitions depending on active macros so wave expansion orders dependencies.
xae_mac_blocked_closure(Forms, Blocked) ->
    R = xae_mac_blocked_pass(Forms, Blocked, nil),
    case al_truthy(al_cdr(R)) of
        true -> xae_mac_blocked_closure(Forms, al_car(R));
        false -> al_car(R)
    end.

%% Evaluates a pure helper or type form into the sandboxed macro env, skipping forms that depend on unexpanded macro types.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_try_eval(F, Menv) ->
    Res = try
        {values, _V, Ng} = xae_eval(F, Menv),
        [fun xae_ok_sentinel/0 | Ng]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> al_cdr(Res);
        false -> Menv
    end.

%% Registers unblocked defmacros and evaluates unblocked pure helpers/types into the sandboxed macro environment.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_prep_wave(Forms, Blocked, Menv, Mmap) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, Menv, Mmap};
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (Hn =:= "defmacro") of
                        true -> Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        RawBody = al_cdr(al_cdr(al_cdr(F))),
                        Body0 = case al_null(al_cdr(RawBody)) of
                            true -> al_car(RawBody);
                            false -> [progn | RawBody]
                        end,
                        Mlex = xae_mac_bind_ps(al_nth(2, F), #{}),
                        case al_truthy(xae_mac_uses_code([[Body0 | Mlex]], Blocked)) of
                            true -> xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, Mmap);
                            false ->
                                _Nx = xae_mac_chk_no_xam([F]),
                                Ps = xae_mac_parse_params(al_nth(2, F), #{}, nil, Mname),
                                Body1 = xae_mac_rw_gs(Body0, nil, 0),
                                xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, al_put(Mmap, Mname, al_vec([Mname, al_car(Ps), al_cdr(Ps), Body1, xae_mac_mg_ids([Body0], nil)])))
                        end;
                        false -> case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                            true -> Fnm = case al_pairp(al_cdr(F)) of
                                true -> xae_def_hdr_name(al_car(al_cdr(F)));
                                false -> nil
                            end,
                            Nm = case (not (Fnm =:= nil orelse Fnm =:= [])) of
                                true -> string:lowercase(al_str(Fnm));
                                false -> ""
                            end,
                            case (al_truthy(xae_mac_xam_pfx_p(Nm)) orelse al_truthy(xae_mac_def_has_cap_p(F)) orelse (al_pairp(al_cdr(al_cdr(F))) andalso al_pairp(al_cdr(al_cdr(al_cdr(F)))) andalso al_truthy(xae_mac_uses_code(xae_mac_push_lex(al_cdr(al_cdr(al_cdr(F))), xae_mac_bind_ps(al_nth(2, F), #{}), nil), Blocked)))) of
                                true -> xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, Mmap);
                                false -> xae_mac_prep_wave(al_cdr(Forms), Blocked, xae_mac_try_eval(F, Menv), Mmap)
                            end;
                            false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type")) of
                                true -> case al_truthy(xae_mac_uses_code([[F | #{}]], Blocked)) of
                                    true -> xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, Mmap);
                                    false -> xae_mac_prep_wave(al_cdr(Forms), Blocked, xae_mac_try_eval(F, Menv), Mmap)
                                end;
                                false -> xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, Mmap)
                            end
                        end
                    end;
                false -> xae_mac_prep_wave(al_cdr(Forms), Blocked, Menv, Mmap)
            end
    end.

%% Rejects programs that define the same symbol as both a function and a defmacro.
xae_mac_chk_fn_clash(Forms, Mset) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> true;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Nm = string:lowercase(al_str(xae_def_hdr_name(al_car(al_cdr(F))))),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso maps:is_key(Nm, Mset)) of
                        true -> xae_raise(("Name defined as both a function and a macro: " ++ Nm));
                        false -> xae_mac_chk_fn_clash(al_cdr(Forms), Mset)
                    end;
                false -> xae_mac_chk_fn_clash(al_cdr(Forms), Mset)
            end
    end.

%% Iterates multi-wave macro expansion (up to 16 meta-passes) until no defmacro forms remain or a cycle is detected.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_mac_run_waves(Forms, StartId, PassNum) ->
    case (not al_truthy(xae_has_defmacro_p(Forms))) of
        true -> Forms;
        false -> case (PassNum >= 16) of
            true -> xae_raise("Macro expansion meta-pass limit exceeded (max 16)");
            false -> AllMset = xae_mac_collect_set(Forms, #{}),
            _Clash = xae_mac_chk_fn_clash(Forms, AllMset),
            Blocked = xae_mac_blocked_closure(Forms, AllMset),
            Menv0 = xae_make_pure_env(),
            Menv1 = xae_genv_with_structs(Menv0, xae_prescan_type_decls_soft(Forms, xae_genv_structs(Menv0))),
            {values, Menv, Mmap} = xae_mac_prep_wave(Forms, Blocked, Menv1, #{}),
            case (al_len(Mmap) =:= 0) of
                true -> xae_raise("Macro dependency cycle: no defmacro can expand without another active defmacro");
                false ->
                    {values, Nforms, Nid, _Tot} = xae_mac_exp_top_loop(Forms, Mmap, StartId, [0 | xae_mac_mg_collect([Forms], #{})], Menv, nil),
                    xae_mac_run_waves(Nforms, Nid, al_wrap((PassNum + 1)))
            end
        end
    end.

%% Pre-macro privacy audit checking that no form (including defmacro bodies) references another module's private symbols.
xae_mod_chk_all_privs_pre(Forms, Privmap) ->
    case ((al_len(Privmap) =:= 0) orelse (Forms =:= nil orelse Forms =:= [])) of
        true -> true;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_null(al_cdr(al_cdr(al_cdr(F))))) of
                        true -> xae_mod_chk_priv_stk([al_nth(2, F)], Privmap, al_car(al_cdr(F))),
                        xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap);
                        false -> case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "defmacro")) andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                            true -> xae_mod_chk_priv_stk(al_cdr(al_cdr(F)), Privmap, xae_mod_priv_of_fn(al_str(xae_def_hdr_name(al_car(al_cdr(F)))))),
                            xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap);
                            false -> case ((Hn =:= "type") andalso al_pairp(al_cdr(F)) andalso (not al_null(xae_def_hdr_name(al_car(al_cdr(F)))))) of
                                true -> xae_mod_chk_priv_stk(al_cdr(al_cdr(F)), Privmap, xae_mod_priv_of_fn(al_str(xae_def_hdr_name(al_car(al_cdr(F)))))),
                                xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap);
                                false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) of
                                    true -> xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap);
                                    false -> xae_mod_chk_priv_stk([F], Privmap, nil),
                                    xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap)
                                end
                            end
                        end
                    end;
                false ->
                    xae_mod_chk_priv_stk([F], Privmap, nil),
                    xae_mod_chk_all_privs_pre(al_cdr(Forms), Privmap)
            end
    end.

%% Normalize f64 literals in code position -> (quote <f64>) before macro expansion
%% (matching the compiler's xa-norm-vec-lits AST view while keeping vecp as vecp).
%% Iteratively scans an AST to check whether any f64 literal is present before running normalization.
xae_nfl_has_f64(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xae_nfl_has_f64([al_car(X) | [al_cdr(X) | al_cdr(Stk)]]);
                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                    true -> xae_nfl_has_f64(xae_push_vec_work(X, al_wrap((al_len(X) - 1)), al_cdr(Stk)));
                    false -> case is_float(X) of
                        true -> true;
                        false -> xae_nfl_has_f64(al_cdr(Stk))
                    end
                end
            end
    end.

%% Pushes vector elements in index order paired with their normalization mode onto the iterative f64-literal stack.
xae_nfl_push_vec_elems(V, I, Mode, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xae_nfl_push_vec_elems(V, al_wrap((I - 1)), Mode, [[Mode | al_at(V, I)] | Acc])
    end.

%% Collects pair-chain elements in reverse order for iterative f64-literal AST traversal.
xae_nfl_rev_kids(X, Acc) ->
    case (is_list(X) andalso X =/= []) of
        true -> xae_nfl_rev_kids(al_cdr(X), [al_car(X) | Acc]);
        false -> Acc
    end.

%% Pushes reversed list children onto the f64-literal normalization stack with distinct modes for positions 0, 1, and >=2.
xae_nfl_pk3(Rev, I, Ma, Mb, Mc, Stk) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Stk;
        false ->
            xae_nfl_pk3(al_cdr(Rev), al_wrap((I - 1)), Ma, Mb, Mc, [[case (I =:= 0) of
    true -> Ma;
    false -> case (I =:= 1) of
        true -> Mb;
        false -> Mc
    end
end | al_car(Rev)] | Stk])
    end.

%% Counts cons cells along the spine of a possibly improper list for iterative f64-literal reconstruction.
xae_nfl_list_len(X, N) ->
    case (is_list(X) andalso X =/= []) of
        true -> xae_nfl_list_len(al_cdr(X), al_wrap((N + 1)));
        false -> N
    end.

%% Returns the terminating tail (nil or dotted cdr) of a pair chain for f64-literal reconstruction.
xae_nfl_list_tail(X) ->
    case (is_list(X) andalso X =/= []) of
        true -> xae_nfl_list_tail(al_cdr(X));
        false -> X
    end.

%% Pops n reconstructed child values from a value stack onto a target tail (list or dotted atom).
% -spec xae_nfl_pop_n(integer(), list(), any()) -> {any(), any()}.
xae_nfl_pop_n(N, Vals, Acc) ->
    case (N =:= 0) of
        true -> [Acc | Vals];
        false -> xae_nfl_pop_n(al_wrap((N - 1)), al_cdr(Vals), [al_car(Vals) | Acc])
    end.

%% Wraps an f64 literal as (quote x) in code position, leaves it bare in quoted data, and rejects it as a case key.
xae_nfl_f64_atom(Kind, X) ->
    case (Kind =:= 4) of
        true -> X;
        false -> case (Kind =:= 6) of
            true -> xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
            false -> [quote, X]
        end
    end.

%% Keeps case-key rejection mode inside vectors while treating all other vector contents as quoted data.
xae_nfl_vec_mode(Kind) ->
    case (Kind =:= 6) of
        true -> Kind;
        false -> 4
    end.

%% Selects child traversal modes (code, quoted data, case clause, case key) based on parent mode and head symbol.
xae_nfl_modes(Kind, Hn) ->
    case (Kind =:= 4) of
        true -> [4, 4, 4];
        false -> case (Kind =:= 6) of
            true -> [6, 6, 6];
            false -> case (Kind =:= 5) of
                true -> [6, 1, 1];
                false -> case (Hn =:= "quote") of
                    true -> [1, 4, 4];
                    false -> case (Hn =:= "case") of
                        true -> [1, 1, 5];
                        false -> case (Hn =:= "__xa_vec_lit") of
                            true -> [4, 4, 4];
                            false -> [1, 1, 1]
                        end
                    end
                end
            end
        end
    end.

%% Expands a pair node into child work items and a reconstruction frame on the iterative f64-literal normalizer stack.
xae_nfl_visit_pair(Kind, X, Stk, Vals) ->
    N = xae_nfl_list_len(X, 0),
    Tl = xae_nfl_list_tail(X),
    Hn = case is_atom(al_car(X)) of
        true -> string:lowercase(al_str(al_car(X)));
        false -> ""
    end,
    Md = xae_nfl_modes(Kind, Hn),
    Stk1 = case ((not (Tl =:= nil orelse Tl =:= [])) andalso ((Kind =:= 4) orelse ((Kind =:= 6) andalso is_float(Tl)))) of
        true -> [[al_nth(2, Md) | Tl] | [[7 | N] | Stk]];
        false -> [[2 | [N | Tl]] | Stk]
    end,
    xae_nfl_loop(xae_nfl_pk3(xae_nfl_rev_kids(X, nil), al_wrap((N - 1)), al_car(Md), al_nth(1, Md), al_nth(2, Md), Stk1), Vals).

%% Dispatches a single node (pair, vector, f64, or other atom) during iterative f64-literal normalization.
xae_nfl_visit(Kind, X, Stk, Vals) ->
    case (is_list(X) andalso X =/= []) of
        true -> xae_nfl_visit_pair(Kind, X, Stk, Vals);
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> N = al_len(X),
            xae_nfl_loop(xae_nfl_push_vec_elems(X, al_wrap((N - 1)), xae_nfl_vec_mode(Kind), [[3 | N] | Stk]), Vals);
            false -> case is_float(X) of
                true -> xae_nfl_loop(Stk, [xae_nfl_f64_atom(Kind, X) | Vals]);
                false -> xae_nfl_loop(Stk, [X | Vals])
            end
        end
    end.

%% Iterative stack machine normalizing code-position f64 literals to (quote <f64>) and rejecting float case keys.
xae_nfl_loop(Stk, Vals) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_car(Vals);
        false ->
            Fr = al_car(Stk),
            Kind = al_car(Fr),
            X = al_cdr(Fr),
            case (Kind =:= 2) of
                true -> Pr = xae_nfl_pop_n(al_car(X), Vals, al_cdr(X)),
                xae_nfl_loop(al_cdr(Stk), [al_car(Pr) | al_cdr(Pr)]);
                false -> case (Kind =:= 3) of
                    true -> Pr_1 = xae_nfl_pop_n(X, Vals, nil),
                    xae_nfl_loop(al_cdr(Stk), [al_apply(vec, al_car(Pr_1)) | al_cdr(Pr_1)]);
                    false -> case (Kind =:= 7) of
                        true -> Pr_2 = xae_nfl_pop_n(X, al_cdr(Vals), al_car(Vals)),
                        xae_nfl_loop(al_cdr(Stk), [al_car(Pr_2) | al_cdr(Pr_2)]);
                        false -> xae_nfl_visit(Kind, X, al_cdr(Stk), Vals)
                    end
                end
            end
    end.

%% Fast-path entry normalizing code-position f64 literals only when the program actually contains an f64 value.
xae_norm_f64_lits(Forms) ->
    case al_truthy(xae_nfl_has_f64([Forms])) of
        true -> xae_nfl_loop([[1 | Forms]], nil);
        false -> Forms
    end.

%% macro-time helper copies only serve the macro expansion: drop them from the expanded program
xae_mh_copy_form_p(F) ->
    Fnm = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
        true -> xae_def_hdr_name(al_car(al_cdr(F)));
        false -> nil
    end,
    case (not (Fnm =:= nil orelse Fnm =:= [])) of true -> case al_truthy(begin
    Hn = string:lowercase(al_str(al_car(F))),
    ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local"))
end) of true -> (string_find(string:lowercase(al_str(Fnm)), "/__xa_mh_", 0) >= 0); false -> nil end; false -> nil end.

%% Strips temporary /__xa_mh_* macro-time helper copies out of the form list after macro expansion completes.
xae_mh_strip_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xae_mh_copy_form_p(al_car(Forms))) of
            true -> xae_mh_strip_loop(al_cdr(Forms), Acc);
            false -> xae_mh_strip_loop(al_cdr(Forms), [al_car(Forms) | Acc])
        end
    end.

%% Full program pipeline: normalize f64 lits, prevalidate, expand modules & macros, enforce privacy, prescan types, and eval.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_eval_program(Forms0, Genv) ->
    Forms = xae_norm_f64_lits(Forms0),
    _Nxam = case al_truthy(xae_has_defmacro_p(Forms)) of
        true -> xae_mac_chk_no_xam(Forms);
        false -> true
    end,
    Hasmac = xae_has_defmacro_p(Forms),
    _Pv0 = case al_truthy(Hasmac) of
        true -> xae_pvi_forms(Forms);
        false -> xae_prevalidate(Forms)
    end,
    Hasm = xae_mod_has_forms_p(Forms),
    Mpr = case al_truthy(Hasm) of
        true -> xae_expand_modules_with_privs(Forms);
        false -> [Forms | #{}]
    end,
    Expanded0 = al_car(Mpr),
    Privmap = al_cdr(Mpr),
    _Pchk0 = case al_truthy(Hasm) of
        true -> xae_mod_chk_all_privs_pre(Expanded0, Privmap);
        false -> true
    end,
    Expanded1 = case al_truthy(xae_has_defmacro_p(Expanded0)) of
        true -> xae_mac_run_waves(Expanded0, (xae_mac_max_mg([Expanded0], 0) + 1), 0);
        false -> Expanded0
    end,
    Expanded = case al_truthy(Hasm) of
        true -> xae_mod_enforce_privs_loop(xae_mh_strip_loop(Expanded1, nil), Privmap, nil);
        false -> Expanded1
    end,
    _Pv1 = case al_truthy(Hasmac) of
        true -> xae_prevalidate(Expanded);
        false -> true
    end,
    Smap1 = xae_prescan_type_decls_loop(Expanded, xae_genv_structs(Genv)),
    _Tchk = xae_validate_top_types(Expanded, Smap1),
    G1 = xae_genv_with_structs(Genv, Smap1),
    xae_eval_forms_loop(Expanded, G1, nil).

%% Builtin handler for xa-jit-call evaluating forms in a fresh isolated env and invoking only a newly defined user closure.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_xa_jit_call(Args, Genv) ->
    xae_arity3(Args, "xa-jit-call"),
    Forms = al_car(Args),
    FnName = xae_expect_str(al_car(al_cdr(Args)), "xa-jit-call"),
    CallArgs = al_nth(2, Args),
    xae_check_proper_list(Forms, "xa-jit-call"),
    xae_check_proper_list(CallArgs, "xa-jit-call"),
    JitEnv0 = xae_genv_with_nest_try(xae_genv_with_try_depth(xae_make_env(), xae_genv_try_depth(Genv)), xae_genv_nest_try(Genv)),
    FnSym = al_sym(FnName),
    Bm0 = xae_genv_bindings(JitEnv0),
    PreVal = al_map_get_or(Bm0, FnSym, fun xae_ok_sentinel/0),
    {values, _Res, JitEnv1} = xae_eval_program(Forms, JitEnv0),
    Bm1 = xae_genv_bindings(JitEnv1),
    case (not maps:is_key(FnSym, Bm1)) of
        true -> xae_raise(("Unknown user function in xa-jit-call: " ++ FnName));
        false ->
            Fn = maps:get(FnSym, Bm1, nil),
            case ((Fn =:= PreVal) orelse (not al_truthy(functionp(Fn))) orelse (not (al_at(Fn(), 0) =:= 'xae-clo'))) of
                true -> xae_raise(("Unknown user function in xa-jit-call: " ++ FnName));
                false ->
                    {values, Cres, _JitEnv2} = xae_apply_tail(Fn, CallArgs, JitEnv1),
                    xae_single(Cres)
            end
    end.

%% Builtin handler for sys-exec validating a non-empty string argv list and string stdin before executing.
% !caps: !exec
xae_b_sys_exec(Args, Genv) ->
    xae_arity2(Args, "sys-exec"),
    Argv = al_car(Args),
    StdinS = xae_expect_str(al_car(al_cdr(Args)), "sys-exec"),
    case (not (is_list(Argv) andalso Argv =/= [])) of
        true -> xae_raise("sys-exec expects non-empty argv list");
        false ->
            xae_check_str_list(Argv, "sys-exec"),
            sys_exec(Argv, StdinS)
    end.

%% Builtin handler for proc-spawn delegating argv validation to the host runtime so every error message (Expected pair,
%% Expected string, NUL byte, >256 args) is byte-identical to the compiled backends.
% !caps: !exec
xae_b_proc_spawn(Args, Genv) ->
    proc_spawn(xae_arity1(Args, "proc-spawn")).

%% Builtin handler for proc-write delegating to the host runtime, which validates the handle before the data argument
%% exactly like the compiled backends (binary-safe string write, or nil to close the child's stdin).
% !caps: !exec
xae_b_proc_write(Args, Genv) ->
    xae_arity2(Args, "proc-write"),
    proc_write(al_car(Args), al_car(al_cdr(Args))).

%% Builtin handler for proc-read-line reading one dynamic newline-delimited line from child stdout.
% !caps: !exec
xae_b_proc_read_line(Args, Genv) ->
    H = xae_arity1(Args, "proc-read-line"),
    proc_read_line(H).

%% Builtin handler for proc-wait closing stdin, draining stdout to EOF, reaping the child, and returning normalized exit status.
% !caps: !exec
xae_b_proc_wait(Args, Genv) ->
    H = xae_arity1(Args, "proc-wait"),
    proc_wait(H).

%% Sequentially evaluates pmap over a proper list under the non-tail task barrier, preserving compiled error parity.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pmap_loop(Fn, Xs, Genv, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Acc), Genv};
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> {values, V, Ng} = xae_apply_task_nt(Fn, [al_car(Xs)], Genv),
            xae_pmap_loop(Fn, al_cdr(Xs), Ng, [V | Acc]);
            false -> xae_raise("pmap expects proper list")
        end
    end.

%% Builtin handler for pmap validating a callable function (excluding futures) and mapping over a proper list.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_pmap(Args, Genv) ->
    xae_arity2(Args, "pmap"),
    Fn = al_car(Args),
    Xs = al_car(al_cdr(Args)),
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> xae_raise("Not callable");
        false -> xae_pmap_loop(Fn, Xs, Genv, nil)
    end.

%% Builtin handler for force evaluating a future thunk under the task barrier and memoizing the result by future id.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_force(Args, Genv) ->
    F = xae_arity1(Args, "force"),
    case al_truthy(xae_futurep(F)) of
        true ->
            Desc = F(),
            Thunk = al_at(Desc, 1),
            Fid = al_vec_get_or(Desc, 2, -1),
            Fc = xae_genv_fcache(Genv),
            Cmap = al_cdr(Fc),
            case ((Fid >= 0) andalso maps:is_key(Fid, Cmap)) of
                true -> {values, maps:get(Fid, Cmap, nil), Genv};
                false ->
                    {values, V, Ng} = xae_apply_task(Thunk, nil, Genv),
                    Sv = xae_single(V),
                    Fc2 = xae_genv_fcache(Ng),
                    Ng2 = case (Fid >= 0) of
                        true -> xae_genv_with_fcache(Ng, [al_car(Fc2) | al_put(al_cdr(Fc2), Fid, Sv)]);
                        false -> Ng
                    end,
                    {values, Sv, Ng2}
            end;
        false -> xae_raise(("force expects future, got " ++ xae_format_sexp(F)))
    end.

%% Maps a callable across vector elements under the task barrier, returning a new immutable vector.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pmap_vec_loop(Fn, V, I, N, Genv, Acc) ->
    case (I >= N) of
        true -> {values, al_apply(vec, lists:reverse(Acc)), Genv};
        false ->
            {values, Val, Ng} = xae_apply_task(Fn, [al_at(V, I)], Genv),
            xae_pmap_vec_loop(Fn, V, al_wrap((I + 1)), N, Ng, [xae_single(Val) | Acc])
    end.

%% Builtin handler for pmap-vec validating callable and vector arguments before running task-isolated mapping.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_pmap_vec(Args, Genv) ->
    xae_arity2(Args, "pmap-vec"),
    Fn = al_car(Args),
    V = xae_expect_vec(al_car(al_cdr(Args)), "pmap-vec"),
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> xae_raise("Not callable");
        false -> xae_pmap_vec_loop(Fn, V, 0, al_len(V), Genv, nil)
    end.

%% Evaluates one pfold element by applying fn then combine under the task barrier.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pfold_step(Fn, Combine, El, Acc, Genv) ->
    {values, Mapped, Ng1} = xae_apply_task(Fn, [El], Genv),
    {values, Nacc, Ng2} = xae_apply_task(Combine, [Acc, xae_single(Mapped)], Ng1),
    {values, xae_single(Nacc), Ng2}.

%% Folds a proper list left-to-right with xae-pfold-step under the task barrier.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pfold_list_loop(Fn, Combine, Xs, Acc, Genv) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, Acc, Genv};
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> {values, Nacc, Ng} = xae_pfold_step(Fn, Combine, al_car(Xs), Acc, Genv),
            xae_pfold_list_loop(Fn, Combine, al_cdr(Xs), Nacc, Ng);
            false -> xae_raise("pfold expects proper list")
        end
    end.

%% Reads element i from a generic or packed typed vector (vec, i64, f64, f32, i32, u8) for pfold.
xae_pfold_elem(Coll, Kind, I) ->
    case Kind of
        vec -> al_at(Coll, I);
        i64 -> al_at(Coll, I);
        f64 -> f64_vec_ref(Coll, I);
        f32 -> al_at(Coll, I);
        i32 -> al_at(Coll, I);
        _ -> al_at(Coll, I)
    end.

%% Folds a contiguous chunk [i, n) of an indexed collection using xae-pfold-step.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pfold_idx_loop(Fn, Combine, Coll, Kind, I, N, Acc, Genv) ->
    case (I >= N) of
        true -> {values, Acc, Genv};
        false ->
            {values, Nacc, Ng} = xae_pfold_step(Fn, Combine, xae_pfold_elem(Coll, Kind, I), Acc, Genv),
            xae_pfold_idx_loop(Fn, Combine, Coll, Kind, al_wrap((I + 1)), N, Nacc, Ng)
    end.

%% Computes the chunk count floor(n/32) clamped to [1, 4096], matching the compiled runtime's pfold reduction tree.
xae_pfold_k(N) ->
    K = al_div(N, 32),
    case (K < 1) of
        true -> 1;
        false -> case (K > 4096) of
            true -> 4096;
            false -> K
        end
    end.

%% Reduces chunks independently from init and merges chunk totals with combine to mirror compiled pfold associativity.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pfold_chunks(Fn, Combine, Init, Coll, Kind, N, K, J, Lo, Total, Genv) ->
    case (J >= K) of
        true -> {values, Total, Genv};
        false ->
            Hi = al_div(((J + 1) * N), K),
            {values, R, G1} = xae_pfold_idx_loop(Fn, Combine, Coll, Kind, Lo, Hi, Init, Genv),
            case (J == 0) of
                true -> xae_pfold_chunks(Fn, Combine, Init, Coll, Kind, N, K, (J + 1), Hi, R, G1);
                false ->
                    {values, Nt, G2} = xae_apply_task(Combine, [Total, xae_single(R)], G1),
                    xae_pfold_chunks(Fn, Combine, Init, Coll, Kind, N, K, (J + 1), Hi, xae_single(Nt), G2)
            end
    end.

%% Dispatches chunked pfold reduction over an indexed collection, returning init directly when empty.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_pfold_run(Fn, Combine, Init, Coll, Kind, N, Genv) ->
    case (N =< 0) of
        true -> {values, Init, Genv};
        false -> xae_pfold_chunks(Fn, Combine, Init, Coll, Kind, N, xae_pfold_k(N), 0, 0, nil, Genv)
    end.

%% Builtin handler for pfold validating callables and dispatching across vec, packed vectors, and proper lists.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_pfold(Args, Genv) ->
    xae_arity4(Args, "pfold"),
    Fn = al_car(Args),
    Combine = al_car(al_cdr(Args)),
    Init = al_nth(2, Args),
    Coll = al_nth(3, Args),
    case ((not al_truthy(functionp(Fn))) orelse al_truthy(xae_futurep(Fn))) of
        true -> xae_raise("Not callable");
        false -> case ((not al_truthy(functionp(Combine))) orelse al_truthy(xae_futurep(Combine))) of
            true -> xae_raise("Not callable");
            false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                true -> xae_pfold_run(Fn, Combine, Init, Coll, vec, al_len(Coll), Genv);
                false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                    true -> xae_pfold_run(Fn, Combine, Init, Coll, i64, al_len(Coll), Genv);
                    false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                        true -> xae_pfold_run(Fn, Combine, Init, Coll, f32, al_len(Coll), Genv);
                        false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                            true -> xae_pfold_run(Fn, Combine, Init, Coll, i32, al_len(Coll), Genv);
                            false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                                true -> xae_pfold_run(Fn, Combine, Init, Coll, u8, al_len(Coll), Genv);
                                false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                                    true -> xae_pfold_run(Fn, Combine, Init, Coll, f64, f64_vec_len(Coll), Genv);
                                    false -> case ((Coll =:= nil orelse Coll =:= []) orelse (is_list(Coll) andalso Coll =/= [])) of
                                        true -> xae_check_proper_list(Coll, "pfold"),
                                        xae_pfold_run(Fn, Combine, Init, al_apply(vec, Coll), vec, al_len(Coll), Genv);
                                        false -> xae_raise(("pfold expects vec, packed vec, or proper list, got " ++ xae_format_sexp(Coll)))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Builtin handler for slice validating string/slice bounds (0 <= start <= end <= len) before creating a sub-slice.
xae_b_slice(Args, Genv) ->
    xae_arity3(Args, "slice"),
    Src = al_car(Args),
    N = case is_list(Src) of
        true -> al_len(Src);
        false -> case al_truthy(slicep(Src)) of
            true -> al_len(Src);
            false -> xae_raise("Expected string")
        end
    end,
    St = xae_expect_int(al_car(al_cdr(Args)), "slice"),
    En = xae_expect_int(al_nth(2, Args), "slice"),
    case ((St < 0) orelse (St > En) orelse (En > N)) of
        true -> xae_raise("Index out of bounds");
        false -> al_sub(Src, St, En)
    end.

%% Builtin handler for slice-eq comparing byte contents of any combination of strings and slices.
xae_b_slice_eq(Args, Genv) ->
    xae_arity2(Args, "slice-eq"),
    A = al_car(Args),
    B = al_car(al_cdr(Args)),
    case ((is_list(A) orelse al_truthy(slicep(A))) andalso (is_list(B) orelse al_truthy(slicep(B)))) of
        true -> slice_eq(A, B);
        false -> xae_raise("Expected string")
    end.

%% Validates that a value is a proper list of cons pairs for map-from-pairs.
xae_check_alist(Xs, Who) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_pairp(al_car(Xs))) of
            true -> xae_check_alist(al_cdr(Xs), Who);
            false -> xae_raise((Who ++ ": expected proper list of pairs"))
        end
    end.

%% Builtin handler for map-from-pairs returning an empty map for non-list inputs and validating alists otherwise.
xae_b_map_from_pairs(Args, Genv) ->
    Ps = xae_arity1(Args, "map-from-pairs"),
    case ((Ps =:= nil orelse Ps =:= []) orelse (is_list(Ps) andalso Ps =/= [])) of
        true ->
            xae_check_alist(Ps, "map-from-pairs"),
            map_from_pairs(Ps);
        false -> #{}
    end.

%% Validates a proper list of f64 or integer values for f64-vec-from-list.
xae_check_f64num_list(Xs, Who) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_expect_f64num(al_car(Xs), Who),
            xae_check_f64num_list(al_cdr(Xs), Who);
            false -> xae_raise("Expected pair")
        end
    end.

%% Validates that a builtin argument is a packed f64-vec.
xae_expect_f64vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> xae_raise(("f64-vec operation expects an f64-vec, got " ++ xae_type_name(V)))
    end.

%% Builtin handler for f64-vec-from-list checking numeric list elements before constructing a packed f64-vec.
xae_b_f64_vec_from_list(Args, Genv) ->
    Xs = xae_arity1(Args, "f64-vec-from-list"),
    xae_check_f64num_list(Xs, "f64-vec-from-list"),
    f64_vec_from_list(Xs).

%% Builtin handler for f64-vec-axpy verifying scalar f64 and matching vector lengths before computing a*x + y.
xae_b_f64_vec_axpy(Args, Genv) ->
    xae_arity3(Args, "f64-vec-axpy"),
    A = xae_expect_f64(al_car(Args), "f64-vec-axpy"),
    X = xae_expect_f64vec(al_car(al_cdr(Args)), "f64-vec-axpy"),
    Y = xae_expect_f64vec(al_car(al_cdr(al_cdr(Args))), "f64-vec-axpy"),
    case (not (f64_vec_len(X) =:= f64_vec_len(Y))) of
        true -> xae_raise("Index out of bounds");
        false -> f64_vec_axpy(A, X, Y)
    end.

%% Validates that a builtin argument is a packed i64-vec.
xae_expect_i64vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> xae_raise(("i64-vec operation expects an i64-vec, got " ++ xae_type_name(V)))
    end.

%% Checks a packed i64 lane before calling the native builtin, preserving its integer error.
xae_expect_i64_elem(V) ->
    case al_truthy(xae_fix64p(V)) of
        true -> V;
        false -> xae_raise("Expected integer")
    end.

%% Validates a proper list of signed 64-bit integers for i64-vec-from-list.
xae_check_i64_list(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xae_expect_i64_elem(al_car(Xs)),
            xae_check_i64_list(al_cdr(Xs));
            false -> xae_raise("Expected pair")
        end
    end.

%% Builtin handler for i64-vec-make enforcing size 0..33554432 and a signed 64-bit fill value.
xae_b_i64_vec_make(Args, Genv) ->
    xae_arity2(Args, "i64-vec-make"),
    N = xae_expect_idx(al_car(Args), "i64-vec-make"),
    case ((N < 0) orelse (N > 33554432)) of
        true -> xae_raise("Vector size out of range (valid sizes are 0 to 33554432 elements)");
        false ->
            Fill = xae_expect_i64_elem(al_car(al_cdr(Args))),
            al_vec(lists:duplicate(N, Fill))
    end.

%% Builtin handler for i64-vec-from-list checking signed 64-bit elements before constructing a packed i64-vec.
xae_b_i64_vec_from_list(Args, Genv) ->
    Xs = xae_arity1(Args, "i64-vec-from-list"),
    xae_check_i64_list(Xs),
    al_vec(Xs).

%% Builtin handler for i64-vec-set supporting negative fixnum indices and signed 64-bit elements.
xae_b_i64_vec_set(Args, Genv) ->
    xae_arity3(Args, "i64-vec-set"),
    V = xae_expect_i64vec(al_car(Args), "i64-vec-set"),
    Idx = xae_expect_idx(al_car(al_cdr(Args)), "i64-vec-set"),
    N = al_len(V),
    Ridx = case (Idx < 0) of
        true -> (Idx + N);
        false -> Idx
    end,
    case ((Ridx < 0) orelse (Ridx >= N)) of
        true -> xae_raise("Index out of bounds");
        false ->
            Val = xae_expect_i64_elem(al_nth(2, Args)),
            i64_vec_set(V, Ridx, Val)
    end.

%% Validates that a builtin argument is a packed f32-vec.
xae_expect_f32vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> xae_raise(("f32-vec operation expects an f32-vec, got " ++ xae_type_name(V)))
    end.

%% Validates that a builtin argument is a packed i32-vec.
xae_expect_i32vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> xae_raise(("i32-vec operation expects an i32-vec, got " ++ xae_type_name(V)))
    end.

%% Validates that a builtin argument is a packed u8-vec.
xae_expect_u8vec(V, Name) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> V;
        false -> xae_raise(("u8-vec operation expects a u8-vec, got " ++ xae_type_name(V)))
    end.

%% Validates that a value is an integer within signed 32-bit range (-2^31..2^31-1).
xae_expect_i32(V, Name) ->
    N = xae_expect_int(V, Name),
    case ((N >= -2147483648) andalso (N =< 2147483647)) of
        true -> N;
        false -> xae_raise("i32 element out of range (expected -2147483648..2147483647)")
    end.

%% Validates that a value is an integer within unsigned byte range (0..255).
xae_expect_u8(V, Name) ->
    N = xae_expect_int(V, Name),
    case ((N >= 0) andalso (N =< 255)) of
        true -> N;
        false -> xae_raise("u8 element out of range (expected 0..255)")
    end.

%% Validates a proper list of i32 elements within the 134,217,724-element i32-vec cap.
xae_check_i32_list(Xs, Who, Cnt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case (Cnt >= 134217724) of
                true -> xae_raise((Who ++ ": list exceeds max i32-vec length"));
                false ->
                    xae_expect_i32(al_car(Xs), Who),
                    xae_check_i32_list(al_cdr(Xs), Who, (Cnt + 1))
            end;
            false -> xae_raise("Expected pair")
        end
    end.

%% Validates a proper list of u8 bytes within the 268,435,456-element u8-vec cap.
xae_check_u8_list(Xs, Who, Cnt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case (Cnt >= 268435456) of
                true -> xae_raise((Who ++ ": list exceeds max u8-vec length"));
                false ->
                    xae_expect_u8(al_car(Xs), Who),
                    xae_check_u8_list(al_cdr(Xs), Who, (Cnt + 1))
            end;
            false -> xae_raise("Expected pair")
        end
    end.

%% Validates a proper list of numeric f32 elements within the 134,217,724-element f32-vec cap.
xae_check_f32_list(Xs, Who, Cnt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case (Cnt >= 134217724) of
                true -> xae_raise((Who ++ ": list exceeds max f32-vec length"));
                false ->
                    xae_expect_f64num(al_car(Xs), Who),
                    xae_check_f32_list(al_cdr(Xs), Who, (Cnt + 1))
            end;
            false -> xae_raise("Expected pair")
        end
    end.

%% Builtin handler for f32-vec-make enforcing size 0..134217724 and numeric fill value.
xae_b_f32_vec_make(Args, Genv) ->
    xae_arity2(Args, "f32-vec-make"),
    N = xae_expect_idx(al_car(Args), "f32-vec-make"),
    case ((N < 0) orelse (N > 134217724)) of
        true -> xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)");
        false ->
            Fill = xae_expect_f64num(al_car(al_cdr(Args)), "f32-vec-make"),
            al_vec(lists:duplicate(N, Fill))
    end.

%% Builtin handler for f32-vec-from-list checking list length and element types before building an f32-vec.
xae_b_f32_vec_from_list(Args, Genv) ->
    Xs = xae_arity1(Args, "f32-vec-from-list"),
    xae_check_f32_list(Xs, "f32-vec-from-list", 0),
    al_vec(Xs).

%% Builtin handler for i32-vec-make enforcing size 0..134217724 and signed 32-bit fill value.
xae_b_i32_vec_make(Args, Genv) ->
    xae_arity2(Args, "i32-vec-make"),
    N = xae_expect_idx(al_car(Args), "i32-vec-make"),
    case ((N < 0) orelse (N > 134217724)) of
        true -> xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)");
        false ->
            Fill = xae_expect_i32(al_car(al_cdr(Args)), "i32-vec-make"),
            al_vec(lists:duplicate(N, Fill))
    end.

%% Builtin handler for i32-vec-from-list checking list length and i32 element range before building an i32-vec.
xae_b_i32_vec_from_list(Args, Genv) ->
    Xs = xae_arity1(Args, "i32-vec-from-list"),
    xae_check_i32_list(Xs, "i32-vec-from-list", 0),
    al_vec(Xs).

%% i32-vec-dot is exact (mathematical integer, BigInt when needed).
xae_i32_dot_loop(A, B, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xae_i32_dot_loop(A, B, al_wrap((I + 1)), N, (Acc + (al_at(A, I) * al_at(B, I))))
    end.

%% Builtin handler for i32-vec-dot checking equal lengths and computing an exact arbitrary-precision dot product.
xae_b_i32_vec_dot(Args, Genv) ->
    xae_arity2(Args, "i32-vec-dot"),
    A = xae_expect_i32vec(al_car(Args), "i32-vec-dot"),
    B = xae_expect_i32vec(al_car(al_cdr(Args)), "i32-vec-dot"),
    case (not (al_len(A) =:= al_len(B))) of
        true -> xae_raise("Index out of bounds");
        false -> xae_i32_dot_loop(A, B, 0, al_len(A), 0)
    end.

%% Builtin handler for u8-vec-make enforcing size 0..268435456 and byte fill value in 0..255.
xae_b_u8_vec_make(Args, Genv) ->
    xae_arity2(Args, "u8-vec-make"),
    N = xae_expect_idx(al_car(Args), "u8-vec-make"),
    case ((N < 0) orelse (N > 268435456)) of
        true -> xae_raise("Vector size out of range (valid sizes are 0 to 268435456 elements)");
        false ->
            Fill = xae_expect_u8(al_car(al_cdr(Args)), "u8-vec-make"),
            al_vec(lists:duplicate(N, Fill))
    end.

%% Builtin handler for u8-vec-from-list checking list length and byte element range before building a u8-vec.
xae_b_u8_vec_from_list(Args, Genv) ->
    Xs = xae_arity1(Args, "u8-vec-from-list"),
    xae_check_u8_list(Xs, "u8-vec-from-list", 0),
    al_vec(Xs).

%% Builtin handler for u8-vec-find checking target byte range and start offset in 0..len before scanning.
xae_b_u8_vec_find(Args, Genv) ->
    xae_arity3(Args, "u8-vec-find"),
    V = xae_expect_u8vec(al_car(Args), "u8-vec-find"),
    B = xae_expect_u8(al_car(al_cdr(Args)), "u8-vec-find"),
    St = xae_expect_int(al_nth(2, Args), "u8-vec-find"),
    N = al_len(V),
    case ((St < 0) orelse (St > N)) of
        true -> xae_raise("Index out of bounds");
        false -> u8_vec_find(V, B, St)
    end.

%% Builtin handler for f64 converting an integer, f64, or numeric string into an IEEE-754 f64.
xae_b_f64(Args, Genv) ->
    V = xae_arity1(Args, "f64"),
    case (is_number(V) orelse is_float(V) orelse is_list(V)) of
        true -> al_f64(V);
        false -> xae_raise("Expected integer")
    end.

%% Validates that a builtin argument is a persistent vector (pvec), raising a nonl error matching AOT.
xae_expect_pvec(V, Name) ->
    case al_truthy(al_vecp(V)) of
        true -> V;
        false -> xae_raise_nonl((Name ++ ": expected pvec"))
    end.

%% Private stdlib twin of `pvecp` (reserved by the compiler; lib/result.aln calls it so user overrides cannot hijack it).
xae_b_xa_pvec_ok_p(Args, Genv) ->
    xae_b_pvecp(Args, Genv).

%% Private stdlib twin of `pvec-len` used by lib/result.aln (same checks and messages as the public builtin).
xae_b_xa_pvec_len(Args, Genv) ->
    xae_b_pvec_len(Args, Genv).

%% Private stdlib twin of `pvec-ref` used by lib/result.aln (same checks and messages as the public builtin).
xae_b_xa_pvec_ref(Args, Genv) ->
    xae_b_pvec_ref(Args, Genv).

%% Builds a persistent map from flat alternating key/value arguments, raising on odd argument counts.
xae_map_kv_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Xs)) of
            true -> xae_raise("map expects even number of key/value arguments");
            false -> xae_map_kv_loop(al_cdr(al_cdr(Xs)), al_put(Acc, al_car(Xs), al_car(al_cdr(Xs))))
        end
    end.

%% Builtin handler for variadic (map k1 v1 ...) map construction.
xae_b_map(Args, Genv) ->
    xae_map_kv_loop(Args, #{}).

%% Builtin handler for polymorphic len across nil, strings, vecs, packed vecs, maps, slices, pvecs, and lists.
xae_b_len(Args, Genv) ->
    X = xae_arity1(Args, "len"),
    case (X =:= nil orelse X =:= []) of
        true -> 0;
        false -> case is_list(X) of
            true -> al_len(X);
            false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> al_len(X);
                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                    true -> al_len(X);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> f64_vec_len(X);
                        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                            true -> al_len(X);
                            false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                                true -> al_len(X);
                                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                                    true -> al_len(X);
                                    false -> case is_map(X) of
                                        true -> al_len(X);
                                        false -> case al_truthy(slicep(X)) of
                                            true -> al_len(X);
                                            false -> case al_truthy(al_vecp(X)) of
                                                true -> al_len(X);
                                                false -> case (is_list(X) andalso X =/= []) of
                                                    true -> al_len(X);
                                                    false -> xae_raise(("len expects str, vec, map, slice, or list, got " ++ xae_type_name(X)))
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

%% Builtin handler for polymorphic at dispatching indexed access across vecs, packed vecs, pvecs, slices, strings, and lists.
xae_b_at(Args, Genv) ->
    xae_arity2(Args, "at"),
    Seq = al_car(Args),
    case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
        true -> xae_b_vec_ref(Args, Genv);
        false -> case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
            true -> xae_b_i64_vec_ref(Args, Genv);
            false -> case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
                true -> xae_b_f64_vec_ref(Args, Genv);
                false -> case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
                    true -> xae_b_f32_vec_ref(Args, Genv);
                    false -> case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
                        true -> xae_b_i32_vec_ref(Args, Genv);
                        false -> case (is_tuple(Seq) andalso element(1, Seq) =:= al_vec) of
                            true -> xae_b_u8_vec_ref(Args, Genv);
                            false -> case al_truthy(al_vecp(Seq)) of
                                true -> xae_b_pvec_ref(Args, Genv);
                                false -> case al_truthy(slicep(Seq)) of
                                    true -> xae_b_slice_ref(Args, Genv);
                                    false -> case is_list(Seq) of
                                        true -> xae_b_char_code_at(Args, Genv);
                                        false -> case ((is_list(Seq) andalso Seq =/= []) orelse (Seq =:= nil orelse Seq =:= [])) of
                                            true -> Idx = xae_expect_idx(al_car(al_cdr(Args)), "at"),
                                            case (Idx < 0) of
                                                true -> nil;
                                                false -> xae_nth_walk(Idx, Seq)
                                            end;
                                            false -> xae_raise(("at expects str, list, vec, typed vec, or slice, got " ++ xae_type_name(Seq)))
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

%% Builtin handler for polymorphic put dispatching functional update across maps, vecs, packed vecs, and pvecs.
xae_b_put(Args, Genv) ->
    xae_arity3(Args, "put"),
    Col = al_car(Args),
    case is_map(Col) of
        true -> al_put(Col, al_car(al_cdr(Args)), al_nth(2, Args));
        false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
            true -> xae_b_vec_set(Args, Genv);
            false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
                true -> xae_b_i64_vec_set(Args, Genv);
                false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
                    true -> xae_b_f32_vec_set(Args, Genv);
                    false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
                        true -> xae_b_i32_vec_set(Args, Genv);
                        false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
                            true -> xae_b_u8_vec_set(Args, Genv);
                            false -> case al_truthy(al_vecp(Col)) of
                                true -> xae_b_pvec_set(Args, Genv);
                                false -> case (is_tuple(Col) andalso element(1, Col) =:= al_vec) of
                                    true -> xae_b_f64_vec_set(Args, Genv);
                                    false -> xae_raise(("put expects vec, typed vec, f64-vec, or map, got " ++ xae_type_name(Col)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Builtin handler for polymorphic str converting atoms directly and falling back to xae-format-sexp for containers.
xae_b_str(Args, Genv) ->
    X = xae_arity1(Args, "str"),
    case is_list(X) of
        true -> X;
        false -> case (X =:= nil orelse X =:= []) of
            true -> "nil";
            false -> case (X =:= true) of
                true -> "t";
                false -> case is_atom(X) of
                    true -> al_str(X);
                    false -> case is_number(X) of
                        true -> al_str(X);
                        false -> case is_float(X) of
                            true -> al_str(X);
                            false -> case al_truthy(slicep(X)) of
                                true -> al_str(X);
                                false -> xae_format_sexp(X)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Builtin handler for sym interning a symbol from a symbol, string, or byte slice.
xae_b_sym(Args, Genv) ->
    X = xae_arity1(Args, "sym"),
    case is_atom(X) of
        true -> X;
        false -> case is_list(X) of
            true -> al_sym(X);
            false -> case al_truthy(slicep(X)) of
                true -> al_sym(X);
                false -> xae_raise(("sym expects str, sym, or slice, got " ++ xae_type_name(X)))
            end
        end
    end.

%% Builtin handler for int converting integers, f64s, or lenient decimal strings into integers.
xae_b_int(Args, Genv) ->
    X = xae_arity1(Args, "int"),
    case is_number(X) of
        true -> X;
        false -> case is_float(X) of
            true -> al_int(X);
            false -> case is_list(X) of
                true -> al_int(X);
                false -> xae_raise(("int expects integer, str, or f64, got " ++ xae_type_name(X)))
            end
        end
    end.

%% Builtin handler for byte aliasing 2-arg char-code-at string byte indexing.
xae_b_byte(Args, Genv) ->
    xae_arity2(Args, "byte"),
    xae_b_char_code_at(Args, Genv).

%% Builtin handler for 3-arg map-get-or / get-or returning the stored value (including nil) when present or default otherwise.
xae_b_map_get_or(Args, Genv) ->
    xae_arity3(Args, "map-get-or"),
    M = al_car(Args),
    K = al_car(al_cdr(Args)),
    Default = al_nth(2, Args),
    case (not is_map(M)) of
        true -> xae_raise_nonl("map-get-or: expected map");
        false -> al_map_get_or(M, K, Default)
    end.

%% Builtin handler for 3-arg vec-get-or supporting negative indices and returning default when out of bounds.
xae_b_vec_get_or(Args, Genv) ->
    xae_arity3(Args, "vec-get-or"),
    V = al_car(Args),
    I = al_car(al_cdr(Args)),
    Default = al_nth(2, Args),
    case (not (is_tuple(V) andalso element(1, V) =:= al_vec)) of
        true -> xae_raise_nonl("vec-get-or: expected vec");
        false -> case (not is_number(I)) of
            true -> xae_raise_nonl("vec-get-or: expected integer index");
            false -> al_vec_get_or(V, I, Default)
        end
    end.

%% Builtin handler for 3-arg pvec-get-or supporting negative indices and returning default when out of bounds.
xae_b_pvec_get_or(Args, Genv) ->
    xae_arity3(Args, "pvec-get-or"),
    V = al_car(Args),
    I = al_car(al_cdr(Args)),
    Default = al_nth(2, Args),
    case (not al_truthy(al_vecp(V))) of
        true -> xae_raise_nonl("pvec-get-or: expected pvec");
        false -> case (not is_number(I)) of
            true -> xae_raise_nonl("pvec-get-or: expected integer index");
            false -> al_vec_get_or(V, I, Default)
        end
    end.

%% Builtin handler for 2-arg list-head-or returning car on pairs, default on nil, or raising on non-lists.
xae_b_list_head_or(Args, Genv) ->
    xae_arity2(Args, "list-head-or"),
    Xs = al_car(Args),
    Default = al_car(al_cdr(Args)),
    case (is_list(Xs) andalso Xs =/= []) of
        true -> al_car(Xs);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Default;
            false -> xae_raise_nonl("list-head-or: expected list")
        end
    end.

%% Probes once whether the host compiled runtime supports native nested xa-try (1 yes, -1 no).
% !caps: !try
xae_probe_native_nest_try() ->
    P = al_try(fun() -> al_try(fun() -> true end) end),
    case ((is_tuple(P) andalso element(1, P) =:= al_vec) andalso (al_at(P, 0) =:= ok) andalso al_vecp(al_at(P, 1)) andalso (al_at(al_at(P, 1), 0) =:= ok)) of
        true -> 1;
        false -> -1
    end.

%% (xa-try thunk) -> #(ok v) | #(err msg); catches evaluator errors and native
%% runtime errors alike (used for batch differential testing). Nestable both
%% before and after native nestable xa-try lands.
%% Translates native xa-try + catch-return envelopes into #(ok v) or #(err msg) with AOT newline parity and state restoration.
xae_try_unwrap(R, Genv) ->
    D0 = xae_genv_depth(Genv),
    C0 = xae_genv_chk(Genv),
    B0 = xae_genv_barrier(Genv),
    Td0 = xae_genv_try_depth(Genv),
    case (al_at(R, 0) =:= ok) of
        true ->
            Res = al_at(R, 1),
            case ((is_tuple(Res) andalso element(1, Res) =:= al_vec) andalso (al_len(Res) =:= 3) andalso (al_at(Res, 0) =:= fun xae_ok_sentinel/0)) of
                true -> {values, al_vec([ok, al_at(Res, 1)]), xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(Res, 2), D0), C0), B0), Td0)};
                false -> case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_err_sentinel/0)) of
                    true -> {values, al_vec([err, case al_vecp(al_cdr(Res)) of
    true -> al_at(al_cdr(Res), 1);
    false -> (al_cdr(Res) ++ "\n")
end]), Genv};
                    false -> case ((is_tuple(Res) andalso element(1, Res) =:= al_vec) andalso (al_len(Res) =:= 3) andalso (al_at(Res, 0) =:= fun xae_ret_sentinel/0)) of
                        true -> {values, al_vec([err, "return-val outside catch-return\n"]), Genv};
                        false -> throw({al_return, Res})
                    end
                end
            end;
        false -> {values, R, Genv}
    end.

%% Builtin handler for nestable xa-try catching both evaluator-raised and native runtime errors into #(ok v) or #(err msg).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_b_xa_try(Args, Genv) ->
    F = xae_arity1(Args, "xa-try"),
    case ((not al_truthy(functionp(F))) orelse al_truthy(xae_futurep(F))) of
        true -> xae_raise("xa-try expects a 0-arg function");
        false ->
            Td = xae_genv_try_depth(Genv),
            Nc0 = xae_genv_nest_try(Genv),
            Nc = case ((Td =:= 0) andalso (Nc0 =:= 0)) of
                true -> xae_probe_native_nest_try();
                false -> Nc0
            end,
            G0 = case (Nc =:= Nc0) of
                true -> Genv;
                false -> xae_genv_with_nest_try(Genv, Nc)
            end,
            Igenv = xae_genv_with_try_depth(xae_genv_with_barrier(G0, nil), al_wrap((Td + 1))),
            case ((Td > 0) andalso (not (Nc =:= 1))) of
                true ->
                    xae_try_unwrap(al_vec([ok, try
    {values, V, Ng} = xae_apply_nt(F, nil, Igenv),
    al_vec([fun xae_ok_sentinel/0, V, Ng])
catch
    throw:{al_return, AlRv_1} -> AlRv_1
end]), G0);
                false ->
                    xae_try_unwrap(al_try(fun() -> try
        {values, V_1, Ng_1} = xae_apply_nt(F, nil, Igenv),
        al_vec([fun xae_ok_sentinel/0, V_1, Ng_1])
    catch
        throw:{al_return, AlRv_2} -> AlRv_2
    end end), G0)
            end
    end.

%% Second-stage pure builtin case dispatcher covering fixnum ops, slices, packed vectors, f64, pvec, and 1-token aliases.
xae_dispatch_pure_2(Bname, ArgVals, Genv) ->
    case Bname of
        'fx+' -> xae_b_fx_add(ArgVals, Genv);
        'fx-' -> xae_b_fx_sub(ArgVals, Genv);
        'fx*' -> xae_b_fx_mul(ArgVals, Genv);
        'fx/' -> xae_b_fx_div(ArgVals, Genv);
        fxmod -> xae_b_fx_mod(ArgVals, Genv);
        'fx<' -> xae_b_fx_lt(ArgVals, Genv);
        'fx>' -> xae_b_fx_gt(ArgVals, Genv);
        'fx<=' -> xae_b_fx_le(ArgVals, Genv);
        'fx>=' -> xae_b_fx_ge(ArgVals, Genv);
        'fx=' -> xae_b_fx_eq(ArgVals, Genv);
        fxand -> xae_b_fxand(ArgVals, Genv);
        fxor -> xae_b_fxor(ArgVals, Genv);
        fxxor -> xae_b_fxxor(ArgVals, Genv);
        fxshl -> xae_b_fxshl(ArgVals, Genv);
        fxshr -> xae_b_fxshr(ArgVals, Genv);
        'bytes-skip-ws' -> xae_b_bytes_skip_ws(ArgVals, Genv);
        'bytes-scan-atom' -> xae_b_bytes_scan_atom(ArgVals, Genv);
        'bytes-find-byte' -> xae_b_bytes_find_byte(ArgVals, Genv);
        'bytes-i64-at' -> xae_b_bytes_i64_at(ArgVals, Genv);
        slice -> xae_b_slice(ArgVals, Genv);
        slicep -> xae_b_slicep(ArgVals, Genv);
        'slice-len' -> xae_b_slice_len(ArgVals, Genv);
        'slice-ref' -> xae_b_slice_ref(ArgVals, Genv);
        'slice-to-string' -> xae_b_slice_to_string(ArgVals, Genv);
        'slice-to-symbol' -> xae_b_slice_to_symbol(ArgVals, Genv);
        'slice-eq' -> xae_b_slice_eq(ArgVals, Genv);
        'map-from-pairs' -> xae_b_map_from_pairs(ArgVals, Genv);
        'map-merge' -> xae_b_map_merge(ArgVals, Genv);
        'f64-vec-from-list' -> xae_b_f64_vec_from_list(ArgVals, Genv);
        'f64-vec-len' -> xae_b_f64_vec_len(ArgVals, Genv);
        'f64-vec-ref' -> xae_b_f64_vec_ref(ArgVals, Genv);
        'f64-vec-set' -> xae_b_f64_vec_set(ArgVals, Genv);
        'f64-vec-dot' -> xae_b_f64_vec_dot(ArgVals, Genv);
        'f64-vec-add' -> xae_b_f64_vec_add(ArgVals, Genv);
        'f64-vec-mul' -> xae_b_f64_vec_mul(ArgVals, Genv);
        'f64-vec-scale' -> xae_b_f64_vec_scale(ArgVals, Genv);
        'f64-vec-sum' -> xae_b_f64_vec_sum(ArgVals, Genv);
        'f64-vecp' -> xae_b_f64_vecp(ArgVals, Genv);
        'f64-vec-axpy' -> xae_b_f64_vec_axpy(ArgVals, Genv);
        'i64-vec-make' -> xae_b_i64_vec_make(ArgVals, Genv);
        'i64-vec-from-list' -> xae_b_i64_vec_from_list(ArgVals, Genv);
        'i64-vec-len' -> xae_b_i64_vec_len(ArgVals, Genv);
        'i64-vec-ref' -> xae_b_i64_vec_ref(ArgVals, Genv);
        'i64-vec-set' -> xae_b_i64_vec_set(ArgVals, Genv);
        'i64-vec-sum' -> xae_b_i64_vec_sum(ArgVals, Genv);
        'i64-vecp' -> xae_b_i64_vecp(ArgVals, Genv);
        'f32-vec-make' -> xae_b_f32_vec_make(ArgVals, Genv);
        'f32-vec-from-list' -> xae_b_f32_vec_from_list(ArgVals, Genv);
        'f32-vecp' -> xae_b_f32_vecp(ArgVals, Genv);
        'f32-vec-len' -> xae_b_f32_vec_len(ArgVals, Genv);
        'f32-vec-ref' -> xae_b_f32_vec_ref(ArgVals, Genv);
        'f32-vec-set' -> xae_b_f32_vec_set(ArgVals, Genv);
        'f32-vec-dot' -> xae_b_f32_vec_dot(ArgVals, Genv);
        'f32-vec-add' -> xae_b_f32_vec_add(ArgVals, Genv);
        'f32-vec-scale' -> xae_b_f32_vec_scale(ArgVals, Genv);
        'f32-vec-sum' -> xae_b_f32_vec_sum(ArgVals, Genv);
        'i32-vec-make' -> xae_b_i32_vec_make(ArgVals, Genv);
        'i32-vec-from-list' -> xae_b_i32_vec_from_list(ArgVals, Genv);
        'i32-vecp' -> xae_b_i32_vecp(ArgVals, Genv);
        'i32-vec-len' -> xae_b_i32_vec_len(ArgVals, Genv);
        'i32-vec-ref' -> xae_b_i32_vec_ref(ArgVals, Genv);
        'i32-vec-set' -> xae_b_i32_vec_set(ArgVals, Genv);
        'i32-vec-add' -> xae_b_i32_vec_add(ArgVals, Genv);
        'i32-vec-dot' -> xae_b_i32_vec_dot(ArgVals, Genv);
        'i32-vec-sum' -> xae_b_i32_vec_sum(ArgVals, Genv);
        'u8-vec-make' -> xae_b_u8_vec_make(ArgVals, Genv);
        'u8-vec-from-list' -> xae_b_u8_vec_from_list(ArgVals, Genv);
        'u8-vecp' -> xae_b_u8_vecp(ArgVals, Genv);
        'u8-vec-len' -> xae_b_u8_vec_len(ArgVals, Genv);
        'u8-vec-ref' -> xae_b_u8_vec_ref(ArgVals, Genv);
        'u8-vec-set' -> xae_b_u8_vec_set(ArgVals, Genv);
        'u8-vec-find' -> xae_b_u8_vec_find(ArgVals, Genv);
        'u8-vec-sum' -> xae_b_u8_vec_sum(ArgVals, Genv);
        f64 -> xae_b_f64(ArgVals, Genv);
        'f64->int' -> xae_b_f64_to_int(ArgVals, Genv);
        'f64->str' -> xae_b_f64_to_str(ArgVals, Genv);
        f64p -> xae_b_f64p(ArgVals, Genv);
        'f64+' -> xae_b_f64_add(ArgVals, Genv);
        'f64-' -> xae_b_f64_sub(ArgVals, Genv);
        'f64*' -> xae_b_f64_mul(ArgVals, Genv);
        'f64/' -> xae_b_f64_div(ArgVals, Genv);
        f64sqrt -> xae_b_f64sqrt(ArgVals, Genv);
        'f64<' -> xae_b_f64_lt(ArgVals, Genv);
        'f64>' -> xae_b_f64_gt(ArgVals, Genv);
        'f64=' -> xae_b_f64_eq(ArgVals, Genv);
        'pvec-empty' -> xae_b_pvec_empty(ArgVals, Genv);
        pvecp -> xae_b_pvecp(ArgVals, Genv);
        'pvec-len' -> xae_b_pvec_len(ArgVals, Genv);
        'pvec-ref' -> xae_b_pvec_ref(ArgVals, Genv);
        'pvec-set' -> xae_b_pvec_set(ArgVals, Genv);
        'pvec-push' -> xae_b_pvec_push(ArgVals, Genv);
        'xa-pvec-ok-p' -> xae_b_xa_pvec_ok_p(ArgVals, Genv);
        'xa-pvec-len' -> xae_b_xa_pvec_len(ArgVals, Genv);
        'xa-pvec-ref' -> xae_b_xa_pvec_ref(ArgVals, Genv);
        map -> xae_b_map(ArgVals, Genv);
        len -> xae_b_len(ArgVals, Genv);
        at -> xae_b_at(ArgVals, Genv);
        put -> xae_b_put(ArgVals, Genv);
        str -> xae_b_str(ArgVals, Genv);
        sym -> xae_b_sym(ArgVals, Genv);
        int -> xae_b_int(ArgVals, Genv);
        cat -> xae_b_string_append(ArgVals, Genv);
        sub -> xae_b_substring(ArgVals, Genv);
        byte -> xae_b_byte(ArgVals, Genv);
        get -> xae_b_map_get(ArgVals, Genv);
        has -> xae_b_map_has(ArgVals, Genv);
        del -> xae_b_map_del(ArgVals, Genv);
        'map-get-or' -> xae_b_map_get_or(ArgVals, Genv);
        'get-or' -> xae_b_map_get_or(ArgVals, Genv);
        'vec-get-or' -> xae_b_vec_get_or(ArgVals, Genv);
        'pvec-get-or' -> xae_b_pvec_get_or(ArgVals, Genv);
        'list-head-or' -> xae_b_list_head_or(ArgVals, Genv);
        'try-parse-lisp' -> xae_b_try_parse_lisp(ArgVals, Genv);
        'xa-std-parse-lisp-try' -> xae_b_xa_std_parse_lisp_try(ArgVals, Genv);
        futurep -> xae_b_futurep(ArgVals, Genv);
        _ -> xae_raise(("Unknown builtin: " ++ al_str(Bname)))
    end.

%% First-stage pure builtin case dispatcher covering pairs, arithmetic, strings, vecs, maps, bytes, and formatting.
xae_dispatch_pure_1(Bname, ArgVals, Genv) ->
    case Bname of
        cons -> xae_b_cons(ArgVals, Genv);
        car -> xae_b_car(ArgVals, Genv);
        cdr -> xae_b_cdr(ArgVals, Genv);
        cadr -> xae_b_cadr(ArgVals, Genv);
        cddr -> xae_b_cddr(ArgVals, Genv);
        caar -> xae_b_caar(ArgVals, Genv);
        cdar -> xae_b_cdar(ArgVals, Genv);
        list -> xae_b_list(ArgVals, Genv);
        null -> xae_b_null(ArgVals, Genv);
        'not' -> xae_b_not(ArgVals, Genv);
        pairp -> xae_b_pairp(ArgVals, Genv);
        symbolp -> xae_b_symbolp(ArgVals, Genv);
        stringp -> xae_b_stringp(ArgVals, Genv);
        numberp -> xae_b_numberp(ArgVals, Genv);
        functionp -> xae_b_functionp(ArgVals, Genv);
        eq -> xae_b_eq(ArgVals, Genv);
        equal -> xae_b_equal(ArgVals, Genv);
        append -> xae_b_append(ArgVals, Genv);
        reverse -> xae_b_reverse(ArgVals, Genv);
        length -> xae_b_length(ArgVals, Genv);
        nth -> xae_b_nth(ArgVals, Genv);
        elt -> xae_b_elt(ArgVals, Genv);
        assoc -> xae_b_assoc(ArgVals, Genv);
        member -> xae_b_member(ArgVals, Genv);
        '+' -> xae_b_add(ArgVals, Genv);
        '-' -> xae_b_sub(ArgVals, Genv);
        '*' -> xae_b_mul(ArgVals, Genv);
        '/' -> xae_b_div(ArgVals, Genv);
        mod -> xae_b_mod(ArgVals, Genv);
        '<' -> xae_b_lt(ArgVals, Genv);
        '>' -> xae_b_gt(ArgVals, Genv);
        '<=' -> xae_b_le(ArgVals, Genv);
        '>=' -> xae_b_ge(ArgVals, Genv);
        '=' -> xae_b_num_eq(ArgVals, Genv);
        'string-length' -> xae_b_string_length(ArgVals, Genv);
        'string-ref' -> xae_b_string_ref(ArgVals, Genv);
        substring -> xae_b_substring(ArgVals, Genv);
        'string-append' -> xae_b_string_append(ArgVals, Genv);
        'string-downcase' -> xae_b_string_downcase(ArgVals, Genv);
        sha256 -> xae_b_sha256(ArgVals, Genv);
        'hmac-sha256' -> xae_b_hmac_sha256(ArgVals, Genv);
        'char-code' -> xae_b_char_code(ArgVals, Genv);
        'string-to-symbol' -> xae_b_string_to_symbol(ArgVals, Genv);
        'symbol-to-string' -> xae_b_symbol_to_string(ArgVals, Genv);
        'string-to-number' -> xae_b_string_to_number(ArgVals, Genv);
        'number-to-string' -> xae_b_number_to_string(ArgVals, Genv);
        'format-sexp' -> xae_b_format_sexp(ArgVals, Genv);
        'format-program' -> xae_b_format_program(ArgVals, Genv);
        'parse-lisp' -> xae_b_parse_lisp(ArgVals, Genv);
        error -> xae_b_error(ArgVals, Genv);
        vec -> xae_b_vec(ArgVals, Genv);
        'vec-ref' -> xae_b_vec_ref(ArgVals, Genv);
        'vec-set' -> xae_b_vec_set(ArgVals, Genv);
        'vec-len' -> xae_b_vec_len(ArgVals, Genv);
        vecp -> xae_b_vecp(ArgVals, Genv);
        'make-map' -> xae_b_make_map(ArgVals, Genv);
        'map-get' -> xae_b_map_get(ArgVals, Genv);
        'map-put' -> xae_b_map_put(ArgVals, Genv);
        'map-del' -> xae_b_map_del(ArgVals, Genv);
        'map-has' -> xae_b_map_has(ArgVals, Genv);
        'map-len' -> xae_b_map_len(ArgVals, Genv);
        'map-keys' -> xae_b_map_keys(ArgVals, Genv);
        mapp -> xae_b_mapp(ArgVals, Genv);
        'bytes-byte' -> xae_b_bytes_byte(ArgVals, Genv);
        'bytes-u32' -> xae_b_bytes_u32(ArgVals, Genv);
        'bytes-u64' -> xae_b_bytes_u64(ArgVals, Genv);
        'bytes-concat' -> xae_b_bytes_concat(ArgVals, Genv);
        'bytes-patch-u32' -> xae_b_bytes_patch_u32(ArgVals, Genv);
        'bytes-u32-at' -> xae_b_bytes_u32_at(ArgVals, Genv);
        'bytes-u64-at' -> xae_b_bytes_u64_at(ArgVals, Genv);
        'char-code-at' -> xae_b_char_code_at(ArgVals, Genv);
        'string-eq-at' -> xae_b_string_eq_at(ArgVals, Genv);
        'string-find' -> xae_b_string_find(ArgVals, Genv);
        'string-join' -> xae_b_string_join(ArgVals, Genv);
        pidp -> xae_b_pidp(ArgVals, Genv);
        _ -> xae_dispatch_pure_2(Bname, ArgVals, Genv)
    end.

%% Top-level builtin dispatcher handling effectful, state-threading, and higher-order builtins before pure fallback.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_dispatch_builtin(Bname, ArgVals, Genv) ->
    case Bname of
        funcall -> xae_b_funcall(ArgVals, Genv);
        apply -> xae_b_apply(ArgVals, Genv);
        'read-file' -> {values, xae_b_read_file(ArgVals, Genv), Genv};
        'mmap-file' -> {values, xae_b_read_file(ArgVals, Genv), Genv};
        'write-file' -> {values, xae_b_write_file(ArgVals, Genv), Genv};
        'write-stdout' -> {values, xae_b_write_stdout(ArgVals, Genv), Genv};
        'append-file' -> {values, xae_b_append_file(ArgVals, Genv), Genv};
        'read-line' -> {values, xae_b_read_line(ArgVals, Genv), Genv};
        'cli-args' -> {values, xae_b_cli_args(ArgVals, Genv), Genv};
        print -> {values, xae_b_print(ArgVals, Genv), Genv};
        'print-err' -> {values, xae_b_print_err(ArgVals, Genv), Genv};
        'bytes-write-file' -> {values, xae_b_bytes_write_file(ArgVals, Genv), Genv};
        spawn -> {values, xae_b_spawn(ArgVals, Genv), Genv};
        self -> {values, xae_b_self(ArgVals, Genv), Genv};
        'make-pid' -> {values, xae_b_make_pid(ArgVals, Genv), Genv};
        send -> {values, xae_b_send(ArgVals, Genv), Genv};
        recv -> xae_b_recv(ArgVals, Genv);
        'recv-timeout' -> xae_b_recv_timeout(ArgVals, Genv);
        monitor -> {values, xae_b_monitor(ArgVals, Genv), Genv};
        'node-listen' -> xae_b_node_listen(ArgVals, Genv);
        'node-connect' -> xae_b_node_connect(ArgVals, Genv);
        'xa-jit-call' -> {values, xae_b_xa_jit_call(ArgVals, Genv), Genv};
        'sys-argv' -> {values, xae_b_sys_argv(ArgVals, Genv), Genv};
        'sys-stat' -> {values, xae_b_sys_stat(ArgVals, Genv), Genv};
        'sys-lstat' -> {values, xae_b_sys_lstat(ArgVals, Genv), Genv};
        'sys-readlink' -> {values, xae_b_sys_readlink(ArgVals, Genv), Genv};
        'sys-getcwd' -> {values, xae_b_sys_getcwd(ArgVals, Genv), Genv};
        'sys-mkdir' -> {values, xae_b_sys_mkdir(ArgVals, Genv), Genv};
        'sys-rename' -> {values, xae_b_sys_rename(ArgVals, Genv), Genv};
        'sys-unlink' -> {values, xae_b_sys_unlink(ArgVals, Genv), Genv};
        'sys-time-ns' -> {values, xae_b_sys_time_ns(ArgVals, Genv), Genv};
        'sys-readdir' -> {values, xae_b_sys_readdir(ArgVals, Genv), Genv};
        'sys-exec' -> {values, xae_b_sys_exec(ArgVals, Genv), Genv};
        'proc-spawn' -> {values, xae_b_proc_spawn(ArgVals, Genv), Genv};
        'proc-write' -> {values, xae_b_proc_write(ArgVals, Genv), Genv};
        'proc-read-line' -> {values, xae_b_proc_read_line(ArgVals, Genv), Genv};
        'proc-wait' -> {values, xae_b_proc_wait(ArgVals, Genv), Genv};
        pmap -> xae_b_pmap(ArgVals, Genv);
        'xa-try' -> xae_b_xa_try(ArgVals, Genv);
        'pmap-vec' -> xae_b_pmap_vec(ArgVals, Genv);
        pfold -> xae_b_pfold(ArgVals, Genv);
        force -> xae_b_force(ArgVals, Genv);
        _ -> {values, xae_dispatch_pure_1(Bname, ArgVals, Genv), Genv}
    end.

%% Registers a list of builtin symbol names as descriptor closures in the global binding map.
% -spec xae_reg_builtins(xae_sym_map(), xae_sym_list()) -> xae_sym_map().
xae_reg_builtins(M, Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> M;
        false ->
            Sym = al_car(Specs),
            xae_reg_builtins(al_put(M, Sym, xae_make_builtin(Sym)), al_cdr(Specs))
    end.

%% Constructs a fresh full evaluator genv populated with all 115+ builtins and child-actor flag.
% -spec xae_make_env_ex(boolean()) -> list().
xae_make_env_ex(IsChild) ->
    M0 = #{},
    M1 = xae_reg_builtins(M0, [cons, car, cdr, cadr, cddr, caar, cdar, list, null, 'not', pairp, symbolp, stringp, numberp, functionp, eq, equal, append, reverse, length, nth, elt, assoc, member, '+', '-', '*', '/', mod, '<', '>', '<=', '>=', '=', 'string-length', 'string-ref', substring, 'string-append', 'string-downcase', sha256, 'hmac-sha256', 'char-code', 'string-to-symbol', 'symbol-to-string', 'string-to-number', 'number-to-string', funcall, apply, 'read-file', 'mmap-file', 'write-file', 'write-stdout', 'append-file', 'read-line', 'cli-args', 'format-sexp', 'format-program', 'parse-lisp', print, 'print-err', error]),
    M2 = xae_reg_builtins(M1, [vec, 'vec-ref', 'vec-set', 'vec-len', vecp, 'make-map', 'map-get', 'map-put', 'map-del', 'map-has', 'map-len', 'map-keys', mapp, 'bytes-byte', 'bytes-u32', 'bytes-u64', 'bytes-concat', 'bytes-patch-u32', 'bytes-write-file', 'bytes-u32-at', 'bytes-u64-at', 'char-code-at', 'string-eq-at', 'string-find', 'string-join', 'fx+', 'fx-', 'fx*', 'fx/', fxmod, 'fx<', 'fx>', 'fx<=', 'fx>=', 'fx=', fxand, fxor, fxxor, fxshl, fxshr, spawn, self, pidp, 'make-pid', send, recv, 'recv-timeout', monitor, 'node-listen', 'node-connect', 'xa-jit-call', 'sys-argv', 'sys-stat', 'sys-lstat', 'sys-readlink', 'sys-getcwd', 'sys-mkdir', 'sys-rename', 'sys-unlink', 'sys-time-ns', 'sys-readdir', 'sys-exec', 'proc-spawn', 'proc-write', 'proc-read-line', 'proc-wait', pmap, 'pmap-vec', pfold, force, futurep, 'bytes-skip-ws', 'bytes-scan-atom', 'bytes-find-byte', 'bytes-i64-at', slice, slicep, 'slice-len', 'slice-ref', 'slice-to-string', 'slice-to-symbol', 'slice-eq', 'map-from-pairs', 'map-merge', 'f64-vec-from-list', 'f64-vec-len', 'f64-vec-ref', 'f64-vec-set', 'f64-vec-dot', 'f64-vec-add', 'f64-vec-mul', 'f64-vec-scale', 'f64-vec-sum', 'f64-vecp', 'f64-vec-axpy', 'i64-vec-make', 'i64-vec-from-list', 'i64-vec-len', 'i64-vec-ref', 'i64-vec-set', 'i64-vec-sum', 'i64-vecp', 'f32-vec-make', 'f32-vec-from-list', 'f32-vecp', 'f32-vec-len', 'f32-vec-ref', 'f32-vec-set', 'f32-vec-dot', 'f32-vec-add', 'f32-vec-scale', 'f32-vec-sum', 'i32-vec-make', 'i32-vec-from-list', 'i32-vecp', 'i32-vec-len', 'i32-vec-ref', 'i32-vec-set', 'i32-vec-add', 'i32-vec-dot', 'i32-vec-sum', 'u8-vec-make', 'u8-vec-from-list', 'u8-vecp', 'u8-vec-len', 'u8-vec-ref', 'u8-vec-set', 'u8-vec-find', 'u8-vec-sum', f64, 'f64->int', 'f64->str', f64p, 'f64+', 'f64-', 'f64*', 'f64/', f64sqrt, 'f64<', 'f64>', 'f64=', 'pvec-empty', pvecp, 'pvec-len', 'pvec-ref', 'pvec-set', 'pvec-push', 'xa-pvec-ok-p', 'xa-pvec-len', 'xa-pvec-ref', 'xa-std-parse-lisp-try', map, len, at, put, str, sym, int, cat, sub, byte, 'xa-try', get, has, del, 'map-get-or', 'get-or', 'vec-get-or', 'pvec-get-or', 'list-head-or', 'try-parse-lisp']),
    al_vec([M2, 0, #{}, #{}, IsChild, #{}, nil, ['env-id' | IsChild], 0, nil, nil, [0 | #{}], nil, 0, 0, 0, 0]).

%% Removes a list of keys from a map (used to strip impure builtins from macro environments).
% -spec xae_del_syms(#{K => V}, list(K)) -> #{K => V}.
xae_del_syms(M, Syms) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xae_del_syms(maps:remove(al_car(Syms), M), al_cdr(Syms))
    end.

%% Constructs a sandboxed pure evaluator environment for macro expansion by stripping all IO/FS/net/actor/JIT builtins.
% -spec xae_make_pure_env() -> list().
xae_make_pure_env() ->
    Env = xae_make_env_ex(nil),
    Bm = xae_del_syms(xae_genv_bindings(Env), ['read-file', 'mmap-file', 'write-file', 'write-stdout', 'append-file', 'read-line', 'cli-args', print, 'print-err', 'bytes-write-file', spawn, self, 'make-pid', send, recv, 'recv-timeout', monitor, 'node-listen', 'node-connect', 'xa-jit-call', 'sys-argv', 'sys-stat', 'sys-lstat', 'sys-readlink', 'sys-getcwd', 'sys-mkdir', 'sys-rename', 'sys-unlink', 'sys-time-ns', 'sys-readdir', 'sys-exec', 'proc-spawn', 'proc-write', 'proc-read-line', 'proc-wait', 'xa-try']),
    xae_genv_with_bindings(Env, Bm).

%% Constructs a fresh top-level evaluator environment with default (non-contract-checking) settings.
% -spec xae_make_env() -> list().
xae_make_env() ->
    xae_make_env_ex(nil).

%% Contracts (requires/ensures/decreases/refinements) are only checked when
%% enabled (CLI --check-contracts), matching the compiled default.
% -spec xae_make_env_ct() -> list().
xae_make_env_ct() ->
    xae_genv_with_ctr(xae_make_env_ex(nil), true).

%% Returns (values ok-p val-or-err new-genv).
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_try_run_ex(string(), list()) -> any().
xae_try_run_ex(Src, Genv) ->
    Res = try
        Forms = xae_parse_lisp(Src),
        {values, V, Ng} = xae_eval_program(Forms, Genv),
        al_vec([fun xae_ok_sentinel/0, V, Ng])
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_tuple(Res) andalso element(1, Res) =:= al_vec) andalso (al_len(Res) =:= 3) andalso (al_at(Res, 0) =:= fun xae_ok_sentinel/0)) of
        true -> {values, true, al_at(Res, 1), al_at(Res, 2)};
        false -> case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_err_sentinel/0)) of
            true -> {values, nil, xae_err_text(al_cdr(Res)), Genv};
            false -> {values, nil, "Uncaught return-val outside catch-return", Genv}
        end
    end.

%% Returns (cons t value) on success, or (cons nil err-msg) on interpreter error.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_try_run(string(), list()) -> xae_try_res().
xae_try_run(Src, Genv) ->
    {values, Ok, V, _Ng} = xae_try_run_ex(Src, Genv),
    [Ok | V].

%% Invokes a named global function with pre-parsed args inside catch-return, returning (t . val) or (nil . err).
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_try_call(list(), string(), list(any())) -> xae_try_res().
xae_try_call(Genv, FnName, CallArgs) ->
    Res = try
        Fn = xae_env_lookup(al_sym(FnName), nil, Genv),
        {values, V, _Ng} = xae_apply_tail(Fn, CallArgs, Genv),
        [fun xae_ok_sentinel/0 | xae_single(V)]
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> [true | al_cdr(Res)];
        false -> case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_err_sentinel/0)) of
            true -> [nil | xae_err_text(al_cdr(Res))];
            false -> [nil | "Uncaught return-val outside catch-return"]
        end
    end.

%% Parses the CLI --args string and validates it is a single proper list S-expression.
% -spec xae_try_parse_args(string()) -> xae_try_res().
xae_try_parse_args(ArgsStr) ->
    Res = try
        Forms = xae_parse_lisp(ArgsStr),
        case ((is_list(Forms) andalso Forms =/= []) andalso al_null(al_cdr(Forms))) of
            true ->
                Al = al_car(Forms),
                xae_check_proper_list(Al, "cli --args"),
                [fun xae_ok_sentinel/0 | Al];
            false -> xae_raise("--args must be a single proper list S-expression")
        end
    catch
        throw:{al_return, AlRv_1} -> AlRv_1
    end,
    case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= fun xae_ok_sentinel/0)) of
        true -> [true | al_cdr(Res)];
        false -> [nil | xae_err_text(al_cdr(Res))]
    end.

%% Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
% !caps: !io
xae_assert_ok(Label, Got, Exp) ->
    case (Got =:= Exp) of
        true -> true;
        false ->
            print("FAIL", Label, "GOT:", xae_format_sexp(Got), "EXP:", xae_format_sexp(Exp)),
            nil
    end.

%% Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_run_ex(Label, Src, Exp, Genv) ->
    {values, Ok, V, Ng} = xae_try_run_ex(Src, Genv),
    case al_truthy(Ok) of
        true -> {values, xae_assert_ok(Label, V, Exp), Ng};
        false ->
            print("FAIL", Label, "UNEXPECTED ERROR:", V),
            {values, nil, Ng}
    end.

%% Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_run(Label, Src, Exp, Genv) ->
    {values, Ok, _Ng} = xae_assert_run_ex(Label, Src, Exp, Genv),
    Ok.

%% Self-test helper asserting that evaluating Alien source raises an interpreter error.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_err(Label, Src, Genv) ->
    R = xae_try_run(Src, Genv),
    case al_null(al_car(R)) of
        true -> true;
        false ->
            print("FAIL", Label, "EXPECTED ERROR, GOT:", xae_format_sexp(al_cdr(R))),
            nil
    end.

%% Suite 1: Flat Immutable Vectors (vec)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_vec() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_run("vec-main", "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))", [true, true, nil, nil, truthy, 0, 3, 3, 2, 3, 1, 3, 3, 1, 99, 2, 77, 3, true, nil, true, true, true, "#()", "#(1 2 3)", "#(1 (a #(2 3)) \"hi\")", "(#() #(1 2 3))", "(#(1 2 3) . #())", found, true], Env)) of true -> case al_truthy(xae_assert_ok("vec-quote-fmt", xae_format_sexp(al_car(xae_parse_lisp("'#(1 2 #(3))"))), "'#(1 2 #(3))")) of true -> case al_truthy(xae_assert_run("vec-quote-eval", "'#(1 2 #(3))", al_vec([1, 2, al_vec([3])]), xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-oob-pos", "(vec-ref #(1 2) 2)", xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-oob-neg", "(vec-ref #(1 2) -3)", xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-nonvec", "(vec-ref '(1 2) 0)", xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-set-empty", "(vec-set #() 0 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-len-nonvec", "(vec-len '(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("vec-dotted", "#(1 . 2)", xae_make_env())) of true -> xae_assert_err("vec-unclosed", "#(1 2", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 2: Multiple Return Values (mv)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_mv() ->
    Env = xae_make_env(),
    {values, Ok1, Env1} = xae_assert_run_ex("mv-main", "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1)))", [[3, 2], [10, 11, 12, 13], [nil, nil], [42, nil, nil], [10, 11], [2, 1, nil, nil, nil], [99, nil], discarded, 13, 3, good, good, 88, 2, 7, [5, 0, 5], [-1, -2, -3], [4, 8, 12], [3, 5], [11, 22, 33], [44, 55, 66], [0, 200010000, 200010001]], Env),
    case al_truthy(Ok1) of true -> case al_truthy(xae_assert_run("mv-top", "(values 101 202 303)", 101, xae_make_env())) of true -> case al_truthy(xae_assert_run("mv-empty", "(values)", nil, xae_make_env())) of true -> begin
        C = xae_try_call(Env1, "divmod", [17, 5]),
        case al_truthy(al_car(C)) of true -> xae_assert_ok("mv-call", al_cdr(C), 3); false -> nil end
    end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_fx() ->
    Max61 = 1152921504606846975,
    Min61 = -1152921504606846976,
    case al_truthy(xae_assert_run("fx-main", "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))", [35, Min61, Max61, -42, Min61, -2, -4, 1, -4, -1, true, nil, true, nil, true, nil, true, nil, true, nil, 255, 8, 14, 6, -1, Min61, 0, 1, -4, -1, -1, 1, -19, 12], xae_make_env())) of true -> case al_truthy(xae_assert_err("fx-div0", "(fx/ 1 0)", xae_make_env())) of true -> case al_truthy(xae_assert_err("fx-mod0", "(fxmod 1 0)", xae_make_env())) of true -> xae_assert_err("fx-badtype", "(fx+ \"a\" 1)", xae_make_env()); false -> nil end; false -> nil end; false -> nil end.

%% Suite 4: Dispatch Special Form (case)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_case() ->
    xae_assert_run("case-main", "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))", [1, 'two-or-three', 2, 20, 'fallback-else', 'fallback-t', nil, 'vec-hit', 'matched-t-sym', [10, 20], 'matched-nil', 'single-zero'], xae_make_env()).

%% Suite 5: Pure Immutable Persistent Maps (pmap)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_pmap() ->
    case al_truthy(xae_assert_run("pmap-main", "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))", [true, nil, nil, truthy, "#<map:0>", "#<map:6>", "(#<map:5>)", 0, nil, 1, nil, 'pair-val', 'pair-val-2', a, b, nil, "forty-two", 100, 'vec-val', true, nil, nil, nil, 6, 5, 5, true, nil, 5, true, true, nil, 'found-map-key', 'pid-val'], xae_make_env())) of true -> case al_truthy(xae_assert_run("pmap-stress", "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))", [500, 250, 0, nil, 248004, nil, 249001, 249001, 250], xae_make_env())) of true -> case al_truthy(xae_assert_err("pmap-badtype", "(map-get '(1) 'a)", xae_make_env())) of true -> case al_truthy(xae_assert_err("pmap-no-tbl", "(make-tbl)", xae_make_env())) of true -> xae_assert_err("pmap-no-tblp", "(tblp nil)", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 6: Pure Immutable Byte Operations (bytes)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_bytes() ->
    Tmp = ("/tmp/xae_bytes_" ++ al_str(sys_time_ns()) ++ ".bin"),
    Code = ("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"" ++ Tmp ++ "\" 493))\n                         (st (sys-stat \"" ++ Tmp ++ "\"))\n                         (raw (read-file \"" ++ Tmp ++ "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))"),
    Ok = case al_truthy(xae_assert_run("bytes-main", Code, [16, 16, 0, 0, 255, 255, nil, 0, 4294967295, 72623859790382856, true, 493, 4, 72, 195, 2, 195, 169, "", true], xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-patch-short", "(bytes-patch-u32 \"abc\" 0 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-patch-neg", "(bytes-patch-u32 \"abcd\" -1 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-patch-oob", "(bytes-patch-u32 \"abcd\" 1 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-u32at-oob", "(bytes-u32-at \"abc\" 0)", xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-u64at-oob", "(bytes-u64-at \"abcdefg\" 0)", xae_make_env())) of true -> case al_truthy(xae_assert_err("bytes-no-buf", "(make-buf)", xae_make_env())) of true -> xae_assert_err("bytes-no-bufp", "(bufp nil)", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    sys_unlink(Tmp),
    Ok.

%% Suite 7: Zero-Alloc String Builtins (str)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_str() ->
    case al_truthy(xae_assert_run("str-main", "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))", [65, 67, 67, 65, true, true, nil, nil, true, nil, 0, 7, 0, -1, -1, "a-b-c", "solo", ""], xae_make_env())) of true -> case al_truthy(xae_assert_err("str-oob-pos", "(char-code-at \"ab\" 2)", xae_make_env())) of true -> xae_assert_err("str-oob-neg", "(char-code-at \"ab\" -3)", xae_make_env()); false -> nil end; false -> nil end.

%% Suite 8: Visibility Special Forms (vis)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_vis() ->
    Env = xae_make_env(),
    {values, Ok1, Env1} = xae_assert_run_ex("vis-main", "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))", [nil, 114, 105], Env),
    case al_truthy(Ok1) of true -> begin
        C1 = xae_try_call(Env1, "public-fn", [10]),
        C2 = xae_try_call(Env1, "secret-helper", [10]),
        case al_truthy(al_car(C1)) of true -> case al_truthy(xae_assert_ok("vis-c1", al_cdr(C1), 120)) of true -> case al_truthy(al_car(C2)) of true -> xae_assert_ok("vis-c2", al_cdr(C2), 110); false -> nil end; false -> nil end; false -> nil end
    end; false -> nil end.

%% Suite 9: In-Process JIT Builtin (jit)
%% Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_err_msg(Label, Src, Substr, Genv) ->
    R = xae_try_run(Src, Genv),
    case (al_null(al_car(R)) andalso is_list(al_cdr(R)) andalso (string_find(al_cdr(R), Substr, 0) >= 0)) of
        true -> true;
        false ->
            print("FAIL", Label, "EXPECTED ERR CONTAINING:", Substr, "GOT:", xae_format_sexp(R)),
            nil
    end.

%% Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_jit() ->
    case al_truthy(xae_assert_run("jit-main", "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))", [[10, 25, 1, 35], 999, 81, hello], xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("jit-no-host-sys-exec", "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Unknown user function in xa-jit-call", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("jit-no-host-read-file", "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))", "Unknown user function in xa-jit-call", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("jit-no-host-write-file", "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))", "Unknown user function in xa-jit-call", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("jit-no-defvar", "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Pure error", xae_make_env())) of true -> xae_assert_err_msg("jit-unknown-user-fn", "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))", "Unknown user function in xa-jit-call", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 10: Erlang-Style Multicore Actors (actor)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_actor() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_run("actor-main", "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))", [true, nil, truthy, true, nil, "#<pid:0.1>", "#<pid:3.42>", ping, ping, nil, [ok], 123, [ok | 123], "(ok . 123)", nil, 9, 16, 25, 36, true, true, [done | go], true, true, true, true, true, true, true, true], Env)) of true -> case al_truthy(xae_assert_err("actor-send-clo", "(send (self) (lambda (x) x))", Env)) of true -> case al_truthy(xae_assert_err("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", Env)) of true -> case al_truthy(xae_assert_err("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", Env)) of true -> case al_truthy(xae_assert_err("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", Env)) of true -> xae_assert_err("actor-spawn-bad", "(spawn 123 nil)", Env); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
%% Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
%% Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_run_dist_node2(P1Str, P2Str, ElidStr) ->
    Env2 = xae_make_env(),
    Code = ("(let* ((ok-l (node-listen 2 " ++ P2Str ++ "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" " ++ P1Str ++ "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 " ++ ElidStr ++ ")))\n                    (send target-main (list 'ready-n2 (self) " ++ P2Str ++ "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))"),
    R = xae_try_run(Code, Env2),
    ErrUnconn = xae_try_run("(send (make-pid 99 1) 'nope)", Env2),
    case (al_truthy(al_car(R)) andalso al_null(al_car(ErrUnconn)) andalso (al_cdr(R) =:= [true, true, "#<pid:2.1>", ok, ok, 'echo-from', true, 6, 195, 169])) of
        true ->
            print("DIST_NODE2_PASS"),
            0;
        false ->
            print("DIST_NODE2_FAIL", xae_format_sexp(R), xae_format_sexp(ErrUnconn)),
            1
    end.

%% Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
% !caps: (!exec !actors)
xae_dist_child_runner(Parent, Exe, P1S, P2S, ElidS) ->
    Res = sys_exec([Exe, "--dist-node2", P1S, P2S, ElidS], ""),
    (Parent ! ['child-done' | Res]).

%% Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
%% connections cannot steal them; a bind collision is retried on a fresh port pair.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist() ->
    xae_test_dist_try(3).

%% Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist_try(Left) ->
    case al_truthy(xae_test_dist_at(al_wrap((19000 + al_mod((sys_time_ns() bsr 7), 990))))) of
        true -> true;
        false -> case (Left > 1) of
            true -> xae_test_dist_try(al_wrap((Left - 1)));
            false -> nil
        end
    end.

%% Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist_at(Base) ->
    Exe = al_car(sys_argv()),
    P1 = Base,
    P2 = al_wrap((Base + 1)),
    P1S = al_str(P1),
    P2S = al_str(P2),
    Env1 = xae_make_env(),
    {values, InitOk, InitVal, Env2} = xae_try_run_ex(("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 " ++ P1S ++ "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"), Env1),
    case (not al_truthy(InitOk)) of
        true ->
            print("FAIL dist-init", InitVal),
            nil;
        false ->
            OkL = al_nth(0, InitVal),
            Me1S = al_nth(1, InitVal),
            EchoPid = al_nth(2, InitVal),
            ElidS = al_str(xae_pid_local_id(EchoPid)),
            Driver = spawn(fun() -> xae_dist_child_runner(self(), Exe, P1S, P2S, ElidS) end),
            {values, N2Ok, N2Val, Env3} = xae_try_run_ex("(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))", Env2),
            ChildMsg = receive AlMsg_1 -> AlMsg_1 after 5000 -> nil end,
            COk = ((is_list(ChildMsg) andalso ChildMsg =/= []) andalso al_pairp(al_cdr(ChildMsg)) andalso (al_car(al_cdr(ChildMsg)) =:= 'child-done')),
            CRes = case al_truthy(COk) of
                true -> al_cdr(al_cdr(ChildMsg));
                false -> nil
            end,
            CRc = case al_truthy(COk) of
                true -> al_nth(0, CRes);
                false -> -1
            end,
            COut = case al_truthy(COk) of
                true -> al_nth(1, CRes);
                false -> ""
            end,
            case al_truthy(xae_assert_ok("dist-ok-l", OkL, true)) of true -> case al_truthy(xae_assert_ok("dist-me1", Me1S, "#<pid:1.1>")) of true -> case al_truthy(xae_assert_ok("dist-n1-rx", case al_truthy(N2Ok) of true -> N2Val; false -> nil end, [true, [ok | ['direct-hi', make_pid(2, 1), 777]]])) of true -> case al_truthy(xae_assert_ok("dist-child-rc", CRc, 0)) of true -> case al_truthy(xae_assert_ok("dist-child-out", (string_find(COut, "DIST_NODE2_PASS", 0) >= 0), true)) of true -> xae_assert_err("dist-unconn", "(send (make-pid 99 1) 'nope)", Env3); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
    end.

%% Suite 12: OS Builtins (sys)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sys() ->
    Dir = ("/tmp/xae_sys_" ++ al_str(sys_time_ns())),
    F1 = (Dir ++ "/alpha.txt"),
    F2 = (Dir ++ "/beta.txt"),
    Code = ("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (mk (sys-mkdir \"" ++ Dir ++ "\"))\n                         (st-d (sys-stat \"" ++ Dir ++ "\"))\n                         (wf (write-file \"" ++ F1 ++ "\" \"hello-sys\"))\n                         (st-f (sys-stat \"" ++ F1 ++ "\"))\n                         (rd1 (sys-readdir \"" ++ Dir ++ "\"))\n                         (rn (sys-rename \"" ++ F1 ++ "\" \"" ++ F2 ++ "\"))\n                         (st-old (sys-stat \"" ++ F1 ++ "\"))\n                         (st-new (sys-stat \"" ++ F2 ++ "\"))\n                         (rd2 (sys-readdir \"" ++ Dir ++ "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"" ++ F2 ++ "\"))\n                         (st-gone (sys-stat \"" ++ F2 ++ "\"))\n                         (t1 (sys-time-ns)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)))"),
    Ok = xae_assert_run("sys-main", Code, [true, true, true, true, 9, nil, true, true, nil, 9, true, [0, "pipe-ok", ""], true, nil, true], xae_make_env()),
    sys_unlink(F1),
    sys_unlink(F2),
    sys_exec(["/bin/rmdir", Dir], ""),
    Ok.

%% Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_v2() ->
    case al_truthy(xae_assert_run("v2-main", "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))", [3, 3, 2, -1, -7, true, 3, 114, "Bar", bar, true, 1, 9, 3, true, 3, "1.5", "2.0", true, true, true, 2, "1.5", "16.0", true, 2, 10, 99, 20, [1, 4, 9, 16], true, 7, true, 6, true, 42, true, 9, 30, 15, 7, 15], xae_make_env())) of true -> case al_truthy(xae_assert_run("v2-short-syntax", "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))", [true, 9, 15, 12, 0, 2, 10, true, 30, nil, 99, 3, 5, 4, 2, 0, 3, 101, 111, 20, 101, "42", "1.5", "abc", "hi", "ell", foo, ell, bar, 42, 3, 7, "abcd", "bcd", 66, 67, "4.0", "3.5", "-2.5", "7.0", "3.5", true, true, true], xae_make_env())) of true -> case al_truthy(xae_assert_run("v2-contracts-and-wave1", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))", [5, 1, 10, 7, 4, true, nil, 3, 25, 10, 4, 10, 45, 4, 3, 99, "10.0", "13.0", "8.0", "6.5", "9.0"], xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-contract-requires-err", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("v2-contract-off-by-default", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))", [10, -1, -4], xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-contract-ensures-err", "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("v2-data-decreases-axpy", "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))", [true, true, nil, true, nil, true, 7, 10, 42, 15, "14.0", ""], xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-contract-decreases-err", "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("v2-adt-0field-match", "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))", [42, 77], xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))", xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))", xae_make_env())) of true -> case al_truthy(xae_assert_run("v2-match-valid-or-pvar", "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))", 7, xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-data-dup-variant", "(data Dup (A) (A))", xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))", xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))", xae_make_env())) of true -> case al_truthy(xae_assert_run("v2-adt-top-t-wildcard-vs-nested", "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))", [2, 2, 1, 2], xae_make_env())) of true -> case al_truthy(xae_assert_err("v2-data-hash-collision", "(data aaaa (V1)) (data dlbz (V2))", xae_make_env())) of true -> xae_assert_err("v2-data-over-64-variants", "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sprint234() ->
    case al_truthy(xae_assert_run("sp234-packed-vecs", "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))", [true, nil, 3, "1.5", "4.0", "-1.0", "14.25", "14.0", "9.0", true, 2, -2147483648, -2147483647, -5, 4294967294, 4294976562, true, 5, 255, 0, 1, 3, -1, 595, 3, 2, 5, "3.5", -5, 200, 77, 123, true, nil, true, [true, 3, 595]], xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-u8-find-neg", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-u8-find-oob", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-u8-oob-val", "(u8-vec-make 2 256)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-i32-oob-val", "(i32-vec-from-list '(2147483648))", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-f32-len-mis", "(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-arena-caps-gen-ref-when", "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))", [5, 12, 12, 103, -1, 14, 0, true, true, true, 6], xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-bad-param-ref", "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_err("sp234-bad-ret-ref", "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_err("sp234-bad-cap", "(def f (x) (!pure !io) x)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-reject-pure-cap", "(def f (x) !pure x)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-reject-defvar", "(defvar g 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-reject-setq", "(let ((x 1)) (setq x 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-reject-while", "(while nil 1)", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-accept-dyn-cap", "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)", 42, xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-bad-bang", "(def f ((x !i64)) x)", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-bigint-str-idx-and-arena-depth", "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))", [al_vec([err, "Expected integer\n"]), al_vec([err, "Expected integer\n"]), 7, al_vec([err, "with-arena nesting depth exceeded"]), 9, 7], xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-recv-match", "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))", [20, empty, 10, [ok | 3], 42, "hi"], xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-module-import", "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))", [7, 0], xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-mod-unexported", "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-parlet-future-pmapvec-pfold", "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))", [42, [20, true, true, nil, nil, nil, "#<future>", true, nil, 20, 20, [3, 2, 1], 15, 40, 9, 6, "4.0", "4.0"]], xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-force-non-future", "(force 42)", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-force-lazy-err", "(let ((f (future (/ 1 0)))) (force f))", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-call-future", "((future 1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-pmapvec-non-vec", "(pmap-vec (lambda (x) x) '(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-pfold-dotted", "(pfold (lambda (x) x) + 0 '(1 . 2))", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-future-memo", "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))", true, xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-future-send-reject", "(send (self) (future 42))", xae_make_env())) of true -> case al_truthy(xae_assert_run("sp234-future-spawn-capture", "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))", 42, xae_make_env())) of true -> case al_truthy(xae_assert_err("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)", xae_make_env())) of true -> xae_assert_err("sp234-let-dup", "(let ((x 1) (x 2)) x)", xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Dispatches a single built-in self-test suite by short name across all 15 verification suites.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_run_suite_by_name(Nm) ->
    case (Nm =:= "vec") of
        true -> xae_test_vec();
        false -> case (Nm =:= "mv") of
            true -> xae_test_mv();
            false -> case (Nm =:= "fx") of
                true -> xae_test_fx();
                false -> case (Nm =:= "case") of
                    true -> xae_test_case();
                    false -> case (Nm =:= "pmap") of
                        true -> xae_test_pmap();
                        false -> case (Nm =:= "bytes") of
                            true -> xae_test_bytes();
                            false -> case (Nm =:= "str") of
                                true -> xae_test_str();
                                false -> case (Nm =:= "vis") of
                                    true -> xae_test_vis();
                                    false -> case (Nm =:= "jit") of
                                        true -> xae_test_jit();
                                        false -> case (Nm =:= "actor") of
                                            true -> xae_test_actor();
                                            false -> case (Nm =:= "dist") of
                                                true -> xae_test_dist();
                                                false -> case (Nm =:= "sys") of
                                                    true -> xae_test_sys();
                                                    false -> case (Nm =:= "v2") of
                                                        true -> xae_test_v2();
                                                        false -> case (Nm =:= "sprint234") of
                                                            true -> xae_test_sprint234();
                                                            false -> case (Nm =:= "parity") of
                                                                true -> xae_test_parity();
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

%% An error (or return-val unwinding) must not leave stale recursion-depth /
%% pending-return-check state behind in a reused environment.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_parity_state_reuse() ->
    {values, Ok, _V, Env} = xae_try_run_ex("(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (def tt ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (tt (- n 1)))))", xae_make_env()),
    case al_truthy(Ok) of true -> case al_truthy(xae_assert_err("par-state-1", "(deep 1000000)", Env)) of true -> case al_truthy(xae_assert_err("par-state-2", "(tt 1000000)", Env)) of true -> case al_truthy(xae_assert_err("par-state-3", "(tt \"x\")", Env)) of true -> xae_assert_run("par-state-4", "(list (deep 3000) (tt 3000) (catch-return (+ 1 (return-val 5))))", [3000, 3000, 5], Env); false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Suite 15: compiled-runtime parity regressions (reference evaluator must agree with AOT)
%% Error-message wording parity with the compiled runtime (DF-7 / DF-11 / apply limit / arity / string-append).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_parity_error_wording() ->
    xae_assert_run("par-err-wording", "(def id (x) x)\n     (def two (a b) (+ a b))\n     (def ti ((x i64)) (+ x 1))\n     (def il (n acc) (if (<= n 0) acc (il (- n 1) (cons n acc))))\n     (def rt-msg (e) (if (and (vecp e) (eq (at e 0) 'err)) (at e 1) e))\n     (list\n       (rt-msg (xa-try (lambda () (parse-lisp (id nil)))))\n       (rt-msg (xa-try (lambda () (apply two (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (lambda (x) x) 1 (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (id car) (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply string-append (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply cat (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply append (il 1 nil) (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (string-append (id 5) \"a\"))))\n       (rt-msg (xa-try (lambda () (cat (id 5)))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1 2 3))))\n       (rt-msg (xa-try (lambda () (funcall (lambda (a) a)))))\n       (rt-msg (xa-try (lambda () ((id (lambda (a) a)) 1 2))))\n       (rt-msg (xa-try (lambda () (apply (id two) (cons 1 2)))))\n       (rt-msg (xa-try (lambda () ((id 5) 1))))\n       (rt-msg (xa-try (lambda () (ti (id \"s\")))))\n       (rt-msg (xa-try (lambda () (vec-ref (vec 1 2) (id 5)))))\n       (rt-msg (xa-try (lambda () (+ 1 (id \"a\")))))\n       (rt-msg (xa-try (lambda () (map-get (id 5) 1))))\n       (rt-msg (xa-try (lambda () (i64-vec-make (id -1) 0))))\n       (rt-msg (xa-try (lambda () (u8-vec-make (id 999999999) 0))))\n       (rt-msg (xa-try (lambda () (i64-vec-ref (id (vec 1)) 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-sum (id 5)))))\n       (rt-msg (xa-try (lambda () (u8-vec-ref (id \"s\") 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-scale (f64-vec-from-list (list 1.5)) (id 2)))))\n       (rt-msg (xa-try (lambda () (f64-vec-axpy (id \"s\") (f64-vec-from-list (list 1.5)) (f64-vec-from-list (list 1.5))))))\n       (rt-msg (xa-try (lambda () (len (id 5)))))\n       (rt-msg (xa-try (lambda () (error \"user boom\")))))", ["Expected string\n", "Arity mismatch: apply of two with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n", "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n", "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n", "string-append expects strings, got integer\n", "string-append expects strings, got integer\n", "append expects lists, got integer\n", "Expected string\n", "Expected string\n", "Arity mismatch: two expects 2 arguments, got 1\n", "Arity mismatch: two expects 2 arguments, got 3\n", "Arity mismatch: function expects 1 argument, got 0\n", "Arity mismatch: function expects 1 argument, got 2\n", "apply expects a proper list as its last argument, got integer\n", "Not callable\n", "Type error: expected i64, got string\n", "Index out of bounds\n", "Expected integer\n", "Expected map\n", "Vector size out of range (valid sizes are 0 to 33554432 elements)\n", "Vector size out of range (valid sizes are 0 to 268435456 elements)\n", "i64-vec operation expects an i64-vec, got vec\n", "f64-vec operation expects an f64-vec, got integer\n", "u8-vec operation expects a u8-vec, got string\n", "expected an f64 value, got integer\n", "expected an f64 value, got string\n", "len expects str, vec, map, slice, or list, got integer\n", "user boom"], xae_make_env()).

%% Suite 15 self-test covering compiled-runtime parity: non-list tolerance, lenient int, BigInt indices, typed guards, TCO, macros, and error wording.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_parity() ->
    case al_truthy(xae_assert_run("par-seq-nonlist", "(list (at \"abc\" 0) (at \"abc\" -1) (at (list 1 2 3) -1) (at (list 1 2 3) 1) (length (cons 1 2)) (length 5) (length \"abc\") (length nil) (append 1 (list 2)) (append (cons 1 2) (list 3)) (reverse (cons 1 2)) (reverse 5) (char-code \"\") (char-code \"A\") (len (cons 1 2)))", [97, 99, nil, 2, 1, 0, 3, 0, [2], [1, 3], [1], nil, 0, 65, 1], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-int-lenient", "(list (int \"12\") (int \"abc\") (int \"\") (int \"12abc\") (int \" 12\") (int \"-\") (int \"1.5\") (int \"+5\") (int \"-0\") (int \"00012\") (int \"--5\") (int \"99999999999999999999999\") (int \"-123456789012345678901234567890x\") (string-to-number \"12\") (string-to-number \"abc\") (string-to-number \"-5\") (string-to-number \"+5\") (string-to-number \"1e3\") (string-to-number \"\"))", [12, 0, 0, 12, 12, 0, 1, 5, 0, 12, 0, 99999999999999999999999, -123456789012345678901234567890, 12, 0, -5, 5, 1, 0], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-lenient-lists", "(list (f64->str 1) (f64->int 7) (f64-vec-ref (f64-vec-from-list (list 1 2 3)) -1) (mapp (map-from-pairs 5)) (eq \"ab\" \"ab\") (eq 100000000000000000000 100000000000000000000) (eq (cat \"a\" \"b\") \"ab\"))", ["1.0", 7, al_f64("3.0"), true, true, true, nil], xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-bytes-concat-nonlist", "(bytes-concat 5)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-bytes-concat-improper", "(bytes-concat (cons \"a\" 5))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-string-join-nonlist", "(string-join 5 \",\")", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-string-join-improper", "(string-join (cons \"a\" 5) \",\")", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-a", "(slice-eq 1 \"a\")", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-b", "(slice-eq \"a\" 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-nth", "(nth 100000000000000000000 (list 1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-sub", "(sub \"hello\" 0 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-substring", "(substring \"hello\" 100000000000000000000 2)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-string-find", "(string-find \"hello\" \"l\" 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-elt", "(elt (list 1) 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-at", "(at (list 1) 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-fx+", "(fx+ 1 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-fxshl-dynamic", "(let ((n 100000000000000000000)) (fxshl 1 n))", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-bigidx-fxshl-literal-masked", "(fxshl 1 100000000000000000003)", 8, xae_make_env())) of true -> case al_truthy(xae_assert_run("par-bigidx-fxshr-literal-neg-masked", "(fxshr -1024 -100000000000000000001)", -1, xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-fx<", "(fx< 0 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-bytes-find-byte", "(bytes-find-byte \"hello\" 100000000000000000000 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-bigidx-bytes-skip-ws", "(bytes-skip-ws \"hello\" 100000000000000000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-f64-vec-scale-int", "(f64-vec-scale (f64-vec-from-list (list (f64 1))) 5)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-f64-vec-axpy-int", "(f64-vec-axpy 1 (f64-vec-from-list (list (f64 1))) (f64-vec-from-list (list (f64 1))))", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-i32-dot-exact", "(list (i32-vec-dot (i32-vec-from-list (list 2147483647 2147483647 2147483647)) (i32-vec-from-list (list 2147483647 2147483647 2147483647))) (i32-vec-dot (i32-vec-from-list (list -2147483648 -2147483648)) (i32-vec-from-list (list -2147483648 -2147483648))))", [13835058042397261827, 9223372036854775808], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-typed-ok", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (lit-n (Lit 5)) (lit-n (add-l (Add (Lit 1) (Lit 2)))) (nm-s (Nm \"a\")) (fl-f (Fl (f64 2))) (ls-x (Ls nil)) (ls-x (Ls (list 1))) (pt-x (make-pt 3 \"a\")) (pt-s (pt-with-s (make-pt 3 \"a\") \"b\")) (iq-a (make-iq 1152921504606846976)) (fv-v (make-fv (f64-vec-from-list nil))) (zero-p (Zero)))", [5, 1, "a", al_f64("2.0"), nil, [1], 3, "b", 1152921504606846976, f64_vec_from_list(nil), true], xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-str", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id \"s\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-nil", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id nil))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id 1152921504606846976))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-nested", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Add (Lit 1) (id 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-str-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Nm (id 5))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-f64", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Fl (id 5))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-data-ctor-list", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Ls (id 1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-struct-ctor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt (id \"x\") \"a\")", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-struct-ctor2", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt 1 (id 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-struct-with", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-with-x (make-pt 1 \"a\") (id \"z\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-raw-i64-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-iq (id 100000000000000000000))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-f64vec-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-fv (id \"hello\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-forged-accessor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id (vec-set (Lit 5) 1 \"evil\")))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-forged-add", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (add-l (id (vec-set (Add (Lit 1) (Lit 2)) 1 5)))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-forged-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (vec-set (make-pt 1 \"a\") 1 \"evil\")))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-wrong-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (Lit 1)))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-wrong-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id 5))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-param", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f1 ((x i64)) x) (f1 (id \"a\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-param-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f2 ((p Pt)) 1) (f2 (id (Lit 1)))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-param-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f3 ((e Expr)) 1) (f3 (id nil))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-return", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f4 (x) -> i64 x) (f4 (id \"a\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-typed-return-tail", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f5 (x) -> i64 (f6 x)) (def f6 (x) -> str x) (f5 (id 5))", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-typed-match-unchecked", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (match (id (vec-set (Lit 5) 1 \"evil\")) ((Lit n) n) (_ 0)) (let ((p (id 7))) p))", ["evil", 7], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-typed-tco", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def lp ((n i64) (acc i64)) -> i64 (if (= n 0) acc (lp (- n 1) (+ acc 1)))) (def ev1 ((n i64)) -> i64 (if (= n 0) 0 (od1 (- n 1)))) (def od1 ((n i64)) -> i64 (if (= n 0) 1 (ev1 (- n 1)))) (list (lp 300000 0) (ev1 300001))", [300000, 1], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-deep-ok", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 3000)", 3000, xae_make_env())) of true -> case al_truthy(xae_assert_err("par-deep-overflow", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-unary-sub-f64", "(- (f64 \"1.5\"))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-if-extra-args", "(if t 1 2 3)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-deep-overflow-let", "(def deep (n) (if (= n 0) 0 (let ((r (deep (- n 1)))) (+ r 1)))) (deep 1000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-deep-overflow-typed", "(def deep ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-deep-overflow-pmap", "(def deep (n) (if (= n 0) 0 (+ 1 (car (pmap deep (list (- n 1))))))) (deep 1000000)", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-deep-recovers", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (list (vec-ref (xa-try (lambda () (deep 1000000))) 0) (deep 100))", [err, 100], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-xa-try", "(list (vec-ref (xa-try (lambda () (car 5))) 0) (xa-try (lambda () 7)) (vec-ref (xa-try (lambda () (vec-ref (vec 1) 5))) 0) (vec-ref (xa-try (lambda () (nth 100000000000000000000 (list 1)))) 0))", [err, al_vec([ok, 7]), err, err], xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mod-9seg", "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mac-vec-out-mtop", "(defmacro bad () (vec (sym \"__xa_mod_top\"))) (bad)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mac-vec-out-vlit", "(defmacro bad2 () (vec (sym \"__xa_vec_lit\"))) (bad2)", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mac-vec-rw-gs", "(defmacro m (v) `(let ((a# 10)) (list #(a# ,v) a#))) (let ((r (m 20))) (list (vecp (car r)) (symbolp (vec-ref (car r) 0)) (not (equal (vec-ref (car r) 0) 'a#)) (vec-ref (car r) 1) (cadr r)))", [true, true, true, 20, 10], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mac-max-mg-bigint", "(defmacro m () `(let ((a# 99)) (list 'a# a#))) (let ((__mg_1000000000000000_a 42) (v #(__mg_1000000000000000_a)) (r (m))) (list __mg_1000000000000000_a (not (eq (car r) (vec-ref v 0))) (cadr r)))", [42, true, 99], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mac-uses-code-qq-vec", "(defmacro m1 (x) `(+ ,x 1)) (defmacro m2 (y) `#(,(m1 y))) (m2 41)", al_vec([42]), xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mac-uses-any-vec", "(defmacro inc (x) `(+ ,x 1)) `#(1 ,(inc 41) ,@(list (inc 2)))", al_vec([1, 42, 3]), xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mod-rw-qq-vec", "(module m (export f) (def- h () 42) (def f () `#(,(h)))) (import m) (m/f)", al_vec([42]), xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-unused-mac", "(defmacro unused () __xa_raw_i64_ref) 42", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-drop-mac", "(defmacro drop (x) 42) (drop __xa_raw_i64_ref)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-qq-vec", "(defmacro id (x) x) `#(,__xa_raw_i64_ref)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-def-xam", "(def __xam_bad () 1) 42", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-defminus-xam", "(def- __xam_bad () 1) 42", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-preval-vec-xam", "(defmacro id (x) x) #(__xam_bad)", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mac-param-quote", "(defmacro m (quote) 1) 42", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mac-param-rest-quote", "(defmacro m (&rest quote) 1) 42", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-mac-param-dot-quote", "(defmacro m (a . quote) 1) 42", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mac-f64-ast", "(defmacro m (x) (f64p x)) (list (m 2.0) (m '2.0))", [nil, nil], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-qq-f64", "(list (f64p (car `(2.0))) (f64p (car `(,2.0))) (f64p (vec-ref `#(2.0) 0)))", [nil, true, true], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-stdlib-get-or", "(let ((m (map 'a 1 'b nil)) (v #(10 20 30)) (pv (pvec-push (pvec-push (pvec-empty) 7) 8)))\n         (list\n           (map-get-or m 'a 99)\n           (map-get-or m 'b 99)\n           (map-get-or m 'c 99)\n           (get-or m 'a 99)\n           (get-or m 'b 99)\n           (get-or m 'c 99)\n           (vec-get-or v 0 -1)\n           (vec-get-or v -1 -1)\n           (vec-get-or v 3 -1)\n           (vec-get-or v -4 -1)\n           (vec-get-or v 100000000000000000000 -1)\n           (vec-get-or #() 0 -1)\n           (pvec-get-or pv 0 -1)\n           (pvec-get-or pv -1 -1)\n           (pvec-get-or pv 2 -1)\n           (pvec-get-or pv -3 -1)\n           (pvec-get-or (pvec-empty) 0 -1)\n           (list-head-or '(5 6) -1)\n           (list-head-or nil -1)\n           (list-head-or (cons 9 10) -1)\n           (try-parse-lisp \"(+ 1 2) 3\")\n           (vec-ref (try-parse-lisp \"(1 2\") 0)))", [1, nil, 99, 1, nil, 99, 10, 30, -1, -1, -1, -1, 7, 8, -1, -1, -1, 5, -1, 9, al_vec([ok, [['+', 1, 2], 3]]), err], xae_make_pure_env())) of true -> case al_truthy(xae_assert_run("par-stdlib-get-or-errs", "(list\n         (xa-try (lambda () (map-get-or 5 'a 0)))\n         (xa-try (lambda () (get-or 5 'a 0)))\n         (xa-try (lambda () (vec-get-or '(1) 0 0)))\n         (xa-try (lambda () (vec-get-or #(1) \"x\" 0)))\n         (xa-try (lambda () (pvec-get-or #(1) 0 0)))\n         (xa-try (lambda () (pvec-get-or (pvec-empty) \"x\" 0)))\n         (xa-try (lambda () (list-head-or 42 0)))\n         (xa-try (lambda () (try-parse-lisp 123)))\n         (equal (vec-ref (try-parse-lisp \"(a b\") 1)\n                (vec-ref (xa-try (lambda () (parse-lisp \"(a b\"))) 1)))", [al_vec([err, "map-get-or: expected map"]), al_vec([err, "map-get-or: expected map"]), al_vec([err, "vec-get-or: expected vec"]), al_vec([err, "vec-get-or: expected integer index"]), al_vec([err, "pvec-get-or: expected pvec"]), al_vec([err, "pvec-get-or: expected integer index"]), al_vec([err, "list-head-or: expected list"]), al_vec([err, "Expected string\n"]), true], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-xa-try-nested", "(list\n         (xa-try (lambda () (xa-try (lambda () (error \"inner\")))))\n         (xa-try (lambda () (xa-try (lambda () (xa-try (lambda () 42))))))\n         (xa-try (lambda ()\n                   (let ((r1 (xa-try (lambda () (error \"e1\"))))\n                         (r2 (xa-try (lambda () 7))))\n                     (list r1 r2))))\n         (xa-try (lambda ()\n                   (let ((_ (xa-try (lambda () 1))))\n                     (error \"outer\"))))\n         (catch-return\n           (xa-try (lambda ()\n                     (xa-try (lambda () (return-val 99)))))))", [al_vec([ok, al_vec([err, "inner"])]), al_vec([ok, al_vec([ok, al_vec([ok, 42])])]), al_vec([ok, [al_vec([err, "e1"]), al_vec([ok, 7])]]), al_vec([err, "outer"]), al_vec([ok, al_vec([err, "return-val outside catch-return\n"])])], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-param-containers", "(struct Box (vs (vec i64)) (pv (pvec i64)) (mp (map str i64)) (pr (pair str i64)) (ls (list i64)))\n       (data Cont (CV (v (!vec i64))) (CM (m (!map str i64))) (CP (pv (pvec i64))))\n       (def f-uv ((v (!vec i64))) -> (!vec i64) (vec-set v 0 99))\n       (def f-um ((m (!map str i64))) -> (!map str i64) (map-put m \"k\" 7))\n       (def f-pv ((p (pvec i64))) -> (pvec i64) (pvec-push p 5))\n       (def f-ls ((xs (list i64)) (pr (pair str i64))) -> (pair str i64) (cons (car pr) (list-head-or xs 0)))\n       (let* (((v (!vec i64)) #(1 2))\n              ((m (!map str i64)) (map \"a\" 1))\n              ((p (pvec i64)) (pvec-push (pvec-empty) 3))\n              (b (make-box v p m (cons \"x\" 4) '(10 20))))\n         (list (vec-ref (f-uv v) 0)\n               (map-get (f-um m) \"k\")\n               (pvec-len (f-pv p))\n               (f-ls (box-ls b) (box-pr b))\n               (cv-p (CV v))\n               (cm-p (CM m))\n               (cp-p (CP p))))", [99, 7, 2, ["x" | 10], true, true, true], xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-uv", "(def f ((v (!vec i64))) -> (!vec i64) v) (f '(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-um", "(def f ((m (!map str i64))) -> (!map str i64) m) (f #(1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-pv", "(def f ((p (pvec i64))) -> (pvec i64) p) (f #(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-bang-list", "(def f ((xs (!list i64))) xs) (f '(1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-arity-uvec", "(def f ((v (!vec i64 str))) v) (f #(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-arity-umap", "(def f ((m (!map i64))) m) (f (map 'a 1))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-bang-i64vec", "(def f ((v (!i64-vec i64))) v) (f \"bad\")", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-arity-vec", "(def f ((v (vec i64 str))) v) (f #(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-container-bad-arity-map", "(struct S (m (map i64))) 1", xae_make_env())) of true -> case al_truthy(xae_assert_err("par-param-function-type-check", "(def f ((g (function (i64) i64))) g) (f 123)", xae_make_env())) of true -> case al_truthy(xae_assert_run("par-mod-mac-map-get-or-default", "(module M\n         (def helper (x) (+ x 10))\n         (def- mk (x) `(helper ,x))\n         (defmacro m1 (x) (map-get-or (map 'a 1) 'missing `(helper ,x)))\n         (defmacro m2 (x) (get-or (map 'a 1) 'missing (mk x)))\n         (export helper m1 m2))\n       (import M :only (m1 m2))\n       (list (m1 5) (m2 7))", [15, 17], xae_make_env())) of true -> case al_truthy(xae_assert_run("par-xa-try-nested-jit-call", "(xa-try (lambda ()\n         (xa-jit-call '((def f () !try (xa-try (lambda () (error \"inner\"))))) \"f\" nil)))", al_vec([ok, al_vec([err, "inner"])]), xae_make_env())) of true -> case al_truthy(xae_parity_state_reuse()) of true -> case al_truthy(xae_parity_error_wording()) of true -> xae_parity_wave2_typing(); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Verifies Wave 2 Haskell-style typing parity: generic fn tparams, scoped tparams, type aliases, cycles, modules, and fn types.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_parity_wave2_typing() ->
    case al_truthy(xae_assert_run("w2-generic-defs", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n         (let (((fst a) (car p))\n               ((snd b) (cdr p)))\n           (cons snd fst)))\n       (def- (id a) ((x a)) -> a x)\n       (defun (wrap-pair a b) ((x a) (y b)) -> (pair a b) (cons x y))\n       (defun-local (second-of a b) ((p (pair a b))) -> b (cdr p))\n       (list\n         (swap (cons 1 \"hi\"))\n         (id 42)\n         (id \"ok\")\n         (wrap-pair 'k 9)\n         (second-of (cons \"a\" 7)))", [["hi" | 1], 42, "ok", [k | 9], 7], xae_make_env())) of true -> case al_truthy(xae_assert_err("w2-generic-swap-param-guard", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n       (swap 42)", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-tparam-no-leak-param", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 ((x a)) -> a x)\n       (fn2 1)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-tparam-no-leak-ret", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 (x) -> a x)\n       (fn2 1)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-tparam-no-leak-body-let", "(def (fn1 a) ((x a)) -> a (let (((y a) x)) y))\n       (def fn2 (x) (let (((y a) x)) y))\n       (fn1 1)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-tparam-unbound-in-own-let", "(def (fn1 a) ((x a)) -> a (let (((y b) x)) y))\n       (fn1 1)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-tparam-no-leak-top-let", "(def (fn1 a) ((x a)) -> a x)\n       (let (((y a) 1)) y)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-empty", "(def (f) (x) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-dup", "(def (f a a) ((x a)) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-dup-case", "(def (f a A) ((x a)) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-i64", "(def (f i64) ((x i64)) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-type", "(def (f type) ((x type)) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-bang", "(def (f !vec) (x) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-slash", "(def (f m/a) (x) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-nonsym", "(def (f 123) (x) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-bad-hdr-improper", "(def (f a . b) (x) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-type-alias-noop", "(type Score i64)", nil, xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-type-aliases-core", "(type Score i64)\n       (type Env (map str Score))\n       (type (Table v) (map str v))\n       (type (Pair2 a) (pair a a))\n       (type Quad (Pair2 (Pair2 Score)))\n       (type (Multi a b) (values a b))\n       (struct Record (hi Score) (env Env))\n       (data Entry (EScore (s Score)) (EEmpty))\n       (def add-score ((a Score) (b Score)) -> Score (+ a b))\n       (def (tbl-get v) ((t (Table v)) (k str)) -> v (map-get t k))\n       (def (mk-pair2 a) ((x a)) -> (Pair2 a) (cons x x))\n       (def (dup2 a) ((x a)) -> (Multi a a) (values x x))\n       (let* (((e Env) (map \"x\" 10))\n              ((q Quad) (cons (cons 1 2) (cons 3 4)))\n              (r (make-record 99 e))\n              (en (EScore 7)))\n         (bind (u v) (dup2 5)\n           (list (add-score 3 4)\n                 (tbl-get e \"x\")\n                 (mk-pair2 8)\n                 (car (car q))\n                 (record-hi r)\n                 (escore-s en)\n                 (+ u v))))", [7, 10, [8 | 8], 1, 99, 7, 10], xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-param-guard", "(type Score i64)\n       (def inc-score ((s Score)) -> Score (+ s 1))\n       (inc-score \"bad\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-ret-guard", "(type Score i64)\n       (def bad-ret (x) -> Score x)\n       (bad-ret \"nope\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err("w2-alias-env-param-guard", "(type Env (map str i64))\n       (def f ((e Env)) -> Env e)\n       (f '(1 2))", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-struct-field-guard", "(type Score i64)\n       (struct S (x Score))\n       (make-s \"bad\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-data-field-guard", "(type Score i64)\n       (data D (DS (x Score)))\n       (DS \"bad\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-cycle-direct", "(type Loop (list Loop))\n       1", "Type error: cyclic type alias", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-cycle-self", "(type A A)\n       1", "Type error: cyclic type alias", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-cycle-mutual", "(type A (vec B))\n       (type B (map str A))\n       1", "Type error: cyclic type alias", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-cycle-param", "(type (F a) (G a))\n       (type (G b) (pair b (F b)))\n       1", "Type error: cyclic type alias", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-arity-too-many", "(type (Table v) (map str v))\n       (def f ((t (Table i64 str))) t)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-arity-bare", "(type (Table v) (map str v))\n       (def f ((t Table)) t)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-arity-on-zero", "(type Score i64)\n       (def f ((s (Score i64))) s)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-unbound-rhs", "(type (Bad a) (pair a b))\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-malformed-arity", "(type OnlyName)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-empty-tparams", "(type (Bad) i64)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-builtin-name", "(type i64 str)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-module-aliases-and-generic-defs", "(module M\n         (export Env Table Score swap put-tbl bump)\n         (type PrivInt i64)\n         (type Score PrivInt)\n         (type Env (map str Score))\n         (type (Table v) (map str v))\n         (def (swap a b) ((p (pair a b))) -> (pair b a)\n           (cons (cdr p) (car p)))\n         (def (put-tbl v) ((t (Table v)) (k str) (x v)) -> (Table v)\n           (map-put t k x))\n         (def bump ((s PrivInt)) -> Score (+ s 1)))\n       (import M :as m)\n       (import M :only (Env swap))\n       (def read-env ((e m/Env) (k str)) -> m/Score (map-get e k))\n       (let* (((e Env) (m/put-tbl (map) \"a\" 10))\n              (sw1 (m/swap (cons 1 \"x\")))\n              (sw2 (swap (cons \"y\" 2))))\n         (list (read-env e \"a\") (m/bump 41) sw1 sw2))", [10, 42, ["x" | 1], [2 | "y"]], xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-module-alias-guard", "(module M\n         (export Score bump)\n         (type Score i64)\n         (def bump ((s Score)) -> Score (+ s 1)))\n       (import M :as m)\n       (m/bump \"bad\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-module-private-alias-blocked", "(module M\n         (export pub)\n         (type Priv i64)\n         (def pub () 1))\n       (import M :as m)\n       (def f ((x m/Priv)) x)\n       1", "Module error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-fn-types-with-tparams-and-aliases", "(type Score i64)\n       (type (Mapper a b) (fn (a) b))\n       (type (Thunk a) (fn () a))\n       (def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (def (apply-mapper a b) ((f (Mapper a b)) (x a)) -> b (f x))\n       (def (run-thunk a) ((f (fn () a))) -> a (f))\n       (def (run-thunk-alias a) ((f (Thunk a))) -> a (f))\n       (def (combine a b c) ((f (fn (a b) c)) (x a) (y b)) -> c (f x y))\n       (def apply-nested ((f (fn ((pair Score str)) (list Score))) (p (pair Score str))) -> (list Score)\n         (f p))\n       (list\n         (apply-fn (lambda (n) (+ n 1)) 41)\n         (apply-mapper (lambda (s) (len s)) \"hello\")\n         (run-thunk (lambda () 99))\n         (run-thunk-alias (lambda () \"ok\"))\n         (combine (lambda (x y) (cons y x)) 1 \"a\")\n         (apply-nested (lambda (p) (list (car p) (+ (car p) 1))) (cons 10 \"k\")))", [42, 5, 99, "ok", ["a" | 1], [10, 11]], xae_make_env())) of true -> case al_truthy(xae_assert_err("w2-fn-type-param-guard", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (apply-fn 123 1)", xae_make_env())) of true -> case al_truthy(xae_assert_err("w2-fn-thunk-param-guard", "(def (run-thunk a) ((f (fn () a))) -> a (f))\n       (run-thunk 123)", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-fn-type-malformed-noparen", "(def f ((g (fn i64 i64))) g)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-fn-type-malformed-arity", "(def f ((g (fn (i64)))) g)\n       1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-nested-bang-uvec-umap", "(def f ((v (!vec (!map str i64)))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-uvec", "(def f ((v (vec (!vec i64)))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-bare", "(def f ((v (vec !vec))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-nested-bang-let", "(let (((v (vec !vec)) #(1))) v)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-nested-bang-via-alias", "(type UVec (!vec i64)) (def f ((xs (list UVec))) xs) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-int", "(def f ((v (vec 1))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-str", "(def f ((xs (list \"foo\"))) xs) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-values", "(def f ((v (vec values))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-wild", "(def f ((xs (list _))) xs) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-nil", "(def f ((p (pair nil i64))) p) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-container-arg-t", "(def f ((v (vec t))) v) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bogus", "(def f () -> (vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bad-arity", "(def f () -> (vec (vec i64 str)) #(1)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-ret-pvec-bogus", "(def f () -> (pvec (Bogus)) (pvec-empty)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-ret-uvec-bogus", "(def f () -> (!vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m5-mod-ret-vec-bogus", "(module M (export f) (def f () -> (vec (Bogus)) #(1))) (import M) (M/f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-m5-ret-refinement-still-works", "(def f ((x i64)) -> (list (= x 5)) (list x))\n       (def g () -> (vec (> (vec-len result) 0)) #(1 2))\n       (list (f 5) (vec-len (g)))", [[5], 2], xae_make_env_ct())) of true -> case al_truthy(xae_assert_err("w2-m5-ret-refinement-enforced", "(def f ((x i64)) -> (list (= x 5)) (list x)) (f 6)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("w2-macro-emitted-alias", "(defmacro mk-alias (n ty) `(type ,n ,ty))\n       (mk-alias Score i64)\n       (def (id a) ((x a)) -> a x)\n       (def f ((s Score)) -> Score (+ (id s) 1))\n       (f 41)", 42, xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-h1-tparam-named-result", "(struct (Box a) (val a))\n       (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n       (def (g result) ((x (list result))) -> (list result) x)\n       (list (vec-ref (box-val (f (make-box #(10 20)))) 1) (car (g '(7 8))))", [20, 7], xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("w2-h1-mod-tparam-named-result", "(module M\n         (export Box make-box box-val f g)\n         (struct (Box a) (val a))\n         (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n         (def (g result) ((x (list result))) -> (list result) x))\n       (import M)\n       (list (vec-ref (box-val (f (make-box #(3 4)))) 0) (cadr (g '(5 6))))", [3, 6], xae_make_env_ct())) of true -> case al_truthy(xae_assert_run("w2-h2-mod-macro-generic-def-hygiene", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (type a str)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (let (((fst a) (car p))\n                    ((snd b) (cdr p))\n                    ((n Score) (helper s)))\n                (cons snd n)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 99 \"ok\") 41)", ["ok" | 42], xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-h2-mod-macro-generic-def-alias-guard", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (cons (cdr p) (helper s)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 1 \"ok\") \"bad\")", "Type error: expected i64", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m1-ret-map-bogus", "(def f () -> (map (Bogus)) (map)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m1-ret-pair-bogus", "(def f () -> (pair (Bogus)) (cons 1 2)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m1-ret-umap-bogus", "(def f () -> (!map (Bogus)) (map)) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m1-mod-ret-map-bogus", "(module M (export f) (def f () -> (map (Bogus)) (map))) (import M) (M/f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-m1-ret-map-refinement-ok", "(def f () -> (map (> (len result) 0)) (map \"k\" 1)) (map-get (f) \"k\")", 1, xae_make_env_ct())) of true -> case al_truthy(xae_assert_err("w2-m1-ret-map-refinement-enforced", "(def f () -> (map (> (len result) 0)) (map)) (f)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-def", "(def f () (type Bad i64) 1) (f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-let", "(let ((x 1)) (type Bad i64) x)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-mod-def", "(module M (export f) (def f () (type Bad i64) 1)) (import M) (M/f)", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m2-progn-struct-type-collision", "(progn (struct Foo (x i64)) (type Foo str)) 1", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-m2-progn-top-type-ok", "(progn (type Score i64) (let (((x Score) 42)) x))", 42, xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m3-cond-def-clause-type", "(let ((def t)) (cond (def (let (((y UnknownType) 1)) y))))", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_err_msg("w2-m3-qq-vec-unquote-type", "`#(,(let (((y UnknownType) 1)) y))", "Type error:", xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-m3-qq-vec-generic-tparam-ok", "(def (f a) ((x a)) `#(,(let (((y a) x)) y))) (f 7)", al_vec([7]), xae_make_env())) of true -> case al_truthy(xae_assert_run("w2-l1-ret-pred-f64-le-ge", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f64>= (a b) (or (f64> a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 1) (f64 2))) '(1))\n       (def g () -> (list (f64>= (f64 2) (f64 1))) '(2))\n       (list (car (f)) (car (g)))", [1, 2], xae_make_env_ct())) of true -> case al_truthy(xae_assert_err("w2-l1-ret-pred-f64-le-enforced", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 3) (f64 2))) '(1))\n       (f)", xae_make_env_ct())) of true -> case al_truthy(xae_assert_err_msg("w2-alias-exp-blowup-budget", "(type (D0 a) (pair a a))\n       (type (D1 a) (D0 (D0 a)))\n       (type (D2 a) (D1 (D1 a)))\n       (type (D3 a) (D2 (D2 a)))\n       (type (D4 a) (D3 (D3 a)))\n       (type (D5 a) (D4 (D4 a)))\n       (def f ((x (D5 i64))) x)\n       1", "Type error: type alias expansion limit exceeded", xae_make_env())) of true -> xae_assert_run("thread-compound-head-macro-parity", "(defmacro add10 (x) `(+ ,x 10))\n       (defmacro get-adder (k) `(lambda (x) (+ ,k x)))\n       (list\n         (->> 1 ((lambda (a b) (add10 (+ a b))) (add10 2)))\n         (->> 10 ((get-adder 5))))", [23, 15], xae_make_env()); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Runs the list of self-test suite names, tallying passes and failures and printing the aggregate summary.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_run_all_suites(xae_str_list(), xae_str_list(), xae_str_list()) -> integer().
xae_run_all_suites(Suites, Passed, Failed) ->
    case (Suites =:= nil orelse Suites =:= []) of
        true ->
            case (Failed =:= nil orelse Failed =:= []) of
                true ->
                    print(("xa_eval_ext self-test PASS (15/15 suites: " ++ string_join(lists:reverse(Passed), ", ") ++ ")")),
                    0;
                false ->
                    print(("xa_eval_ext self-test FAIL (failed: " ++ string_join(lists:reverse(Failed), ", ") ++ ")")),
                    1
            end;
        false ->
            Nm = al_car(Suites),
            Ok = xae_run_suite_by_name(Nm),
            case al_truthy(Ok) of
                true -> xae_run_all_suites(al_cdr(Suites), [Nm | Passed], Failed);
                false -> xae_run_all_suites(al_cdr(Suites), Passed, [Nm | Failed])
            end
    end.

%% Runs all 15 built-in reference-evaluator verification suites for CLI --self-test.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_run_self_test() -> integer().
xae_run_self_test() ->
    xae_run_all_suites(["vec", "mv", "fx", "case", "pmap", "bytes", "str", "vis", "jit", "actor", "dist", "sys", "v2", "sprint234", "parity"], nil, nil).

%% Parse flags once so a path or argument that spells --check-contracts stays data.
% -spec xae_cli_parse(xae_str_list(), any(), any(), any(), any(), boolean(), any(), any(), boolean()) -> list().
xae_cli_parse(Argv, Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts) ->
    case (Argv =:= nil orelse Argv =:= []) of
        true -> al_vec([Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts]);
        false ->
            A = al_car(Argv),
            Rem = al_cdr(Argv),
            case (A =:= "--") of
                true -> al_vec([Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts]);
                false -> case ((A =:= "--gc-size") orelse (A =:= "--gc-thresh")) of
                    true -> case (is_list(Rem) andalso Rem =/= []) of
                        true -> xae_cli_parse(al_cdr(Rem), Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts);
                        false -> al_vec([err, ("Missing value for " ++ A)])
                    end;
                    false -> case ((A =:= "--gc-stats") orelse (A =:= "--profile")) of
                        true -> xae_cli_parse(Rem, Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts);
                        false -> case (A =:= "--check-contracts") of
                            true -> xae_cli_parse(Rem, Mode, EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, true);
                            false -> case ((A =:= "--help") orelse (A =:= "-h")) of
                                true -> al_vec([help]);
                                false -> case (A =:= "--self-test") of
                                    true -> xae_cli_parse(Rem, 'self-test', EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts);
                                    false -> case (A =:= "--raw") of
                                        true -> xae_cli_parse(Rem, Mode, EvalFile, CallFn, ArgsStr, true, EvalExpr, DistArgs, Contracts);
                                        false -> case (A =:= "--eval-file") of
                                            true -> case (is_list(Rem) andalso Rem =/= []) of
                                                true -> xae_cli_parse(al_cdr(Rem), 'eval-file', al_car(Rem), CallFn, ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts);
                                                false -> al_vec([err, "Missing path for --eval-file"])
                                            end;
                                            false -> case (A =:= "--call") of
                                                true -> case (is_list(Rem) andalso Rem =/= []) of
                                                    true -> xae_cli_parse(al_cdr(Rem), Mode, EvalFile, al_car(Rem), ArgsStr, RawFlag, EvalExpr, DistArgs, Contracts);
                                                    false -> al_vec([err, "Missing fn for --call"])
                                                end;
                                                false -> case (A =:= "--args") of
                                                    true -> case (is_list(Rem) andalso Rem =/= []) of
                                                        true -> xae_cli_parse(al_cdr(Rem), Mode, EvalFile, CallFn, al_car(Rem), RawFlag, EvalExpr, DistArgs, Contracts);
                                                        false -> al_vec([err, "Missing sexp for --args"])
                                                    end;
                                                    false -> case (A =:= "--eval") of
                                                        true -> case (is_list(Rem) andalso Rem =/= []) of
                                                            true -> xae_cli_parse(al_cdr(Rem), 'eval-expr', EvalFile, CallFn, ArgsStr, RawFlag, al_car(Rem), DistArgs, Contracts);
                                                            false -> al_vec([err, "Missing expr for --eval"])
                                                        end;
                                                        false -> case (A =:= "--dist-node2") of
                                                            true -> case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(Rem)) andalso al_pairp(al_cdr(al_cdr(Rem)))) of
                                                                true -> xae_cli_parse(al_cdr(al_cdr(al_cdr(Rem))), 'dist-node2', EvalFile, CallFn, ArgsStr, RawFlag, EvalExpr, [al_car(Rem), al_car(al_cdr(Rem)), al_nth(2, Rem)], Contracts);
                                                                false -> al_vec([err, "Missing args for --dist-node2"])
                                                            end;
                                                            false -> al_vec([err, ("Unknown CLI option: " ++ A)])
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

%% Prints an evaluation result either raw (for strings under --raw) or formatted via xae-format-sexp.
% !caps: !io
xae_print_result(Val, RawFlag) ->
    case (al_truthy(RawFlag) andalso is_list(Val)) of
        true -> print(Val);
        false -> print(xae_format_sexp(Val))
    end.

%% Loads and evaluates a source file from disk, optionally invoking --call with parsed --args, and returns a process exit code.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_cli_eval_file(any(), any(), any(), any(), boolean()) -> any().
xae_cli_eval_file(Path, CallFn, ArgsStr, RawFlag, Contracts) ->
    case al_null(sys_stat(Path)) of
        true ->
            print("Error: file not found:", Path),
            1;
        false ->
            Src = read_file(Path),
            Env = case al_truthy(Contracts) of
                true -> xae_make_env_ct();
                false -> xae_make_env()
            end,
            {values, LoadOk, LoadVal, Env1} = xae_try_run_ex(Src, Env),
            case (not al_truthy(LoadOk)) of
                true -> print("LispError:", LoadVal),
                1;
                false -> case (CallFn =:= nil orelse CallFn =:= []) of
                    true -> xae_print_result(LoadVal, RawFlag),
                    0;
                    false -> ParsedA = case (ArgsStr =:= nil orelse ArgsStr =:= []) of
                        true -> [true];
                        false -> xae_try_parse_args(ArgsStr)
                    end,
                    case (not al_truthy(al_car(ParsedA))) of
                        true ->
                            print("LispError:", al_cdr(ParsedA)),
                            1;
                        false ->
                            CallR = xae_try_call(Env1, CallFn, al_cdr(ParsedA)),
                            case (not al_truthy(al_car(CallR))) of
                                true ->
                                    print("LispError:", al_cdr(CallR)),
                                    1;
                                false ->
                                    xae_print_result(al_cdr(CallR), RawFlag),
                                    0
                            end
                    end
                end
            end
    end.

%% Evaluates an inline --eval expression string (honoring --check-contracts and --raw) and returns a process exit code.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_cli_eval_expr(any(), any(), boolean()) -> any().
xae_cli_eval_expr(Src, RawFlag, Contracts) ->
    Env = case al_truthy(Contracts) of
        true -> xae_make_env_ct();
        false -> xae_make_env()
    end,
    R = xae_try_run(Src, Env),
    case al_truthy(al_car(R)) of
        true ->
            xae_print_result(al_cdr(R), RawFlag),
            0;
        false ->
            print("LispError:", al_cdr(R)),
            1
    end.

%% Returns the canonical CLI usage line for alien-eval.
% -spec xae_usage_line() -> string().
xae_usage_line() ->
    "Usage: alien-eval --self-test | --eval-file <path> [--call <fn>] [--args <sexp>] [--raw] [--check-contracts] | --eval <expr> [--raw] [--check-contracts] | --help".

%% Standalone CLI entry point for alien-eval dispatching self-test, file/expr evaluation, distributed test worker, and help.
% !caps: (!io !fs !net !exec !actors !jit !try)
xa_cli_main() ->
    Cfg = xae_cli_parse(al_cdr(sys_argv()), nil, nil, nil, nil, nil, nil, nil, nil),
    Mode = al_at(Cfg, 0),
    case (Mode =:= 'self-test') of
        true -> xae_run_self_test();
        false -> case (Mode =:= 'eval-file') of
            true -> xae_cli_eval_file(al_at(Cfg, 1), al_at(Cfg, 2), al_at(Cfg, 3), al_at(Cfg, 4), al_at(Cfg, 7));
            false -> case (Mode =:= 'eval-expr') of
                true -> xae_cli_eval_expr(al_at(Cfg, 5), al_at(Cfg, 4), al_at(Cfg, 7));
                false -> case (Mode =:= 'dist-node2') of
                    true -> Da = al_at(Cfg, 6),
                    xae_run_dist_node2(al_nth(0, Da), al_nth(1, Da), al_nth(2, Da));
                    false -> case (Mode =:= err) of
                        true -> print("Error:", al_at(Cfg, 1)),
                        1;
                        false -> case (Mode =:= help) of
                            true -> print(xae_usage_line()),
                            0;
                            false -> print(xae_usage_line()),
                            1
                        end
                    end
                end
            end
        end
    end.

al_toplevel() ->
    xae_def_b('xae-b-cons', "cons", cons, any, any),
    xae_def_b('xae-b-null', "null", null, any),
    xae_def_b('xae-b-not', "not", 'not', any),
    xae_def_b('xae-b-pairp', "pairp", pairp, any),
    xae_def_b('xae-b-symbolp', "symbolp", symbolp, any),
    xae_def_b('xae-b-stringp', "stringp", stringp, any),
    xae_def_b('xae-b-numberp', "numberp", numberp, any),
    xae_def_b('xae-b-eq', "eq", eq, any, any),
    xae_def_b('xae-b-equal', "equal", equal, any, any),
    xae_def_b('xae-b-reverse', "reverse", reverse, any),
    xae_def_b('xae-b-length', "length", length, any),
    xae_def_b('xae-b-assoc', "assoc", assoc, any, any),
    xae_def_b('xae-b-member', "member", member, any, any),
    xae_def_b('xae-b-le', "<=", '<=', int, int),
    xae_def_b('xae-b-ge', ">=", '>=', int, int),
    xae_def_b('xae-b-string-length', "string-length", len, str),
    xae_def_b_ref('xae-b-string-ref', "string-ref", str, idx, len, 'string-ref'),
    xae_def_b('xae-b-substring', "substring", sub, str, idx, idx),
    xae_def_b('xae-b-sha256', "sha256", sha256, str),
    xae_def_b('xae-b-hmac-sha256', "hmac-sha256", 'hmac-sha256', str, str),
    xae_def_b('xae-b-string-downcase', "string-downcase", 'string-downcase', str),
    xae_def_b('xae-b-char-code', "char-code", 'char-code', str),
    xae_def_b('xae-b-string-to-symbol', "string-to-symbol", sym, str),
    xae_def_b('xae-b-string-to-number', "string-to-number", int, str),
    xae_def_b('xae-b-number-to-string', "number-to-string", str, int),
    xae_def_b_ref('xae-b-char-code-at', "char-code-at", str, idx, len, at),
    xae_def_b_cap('xae-b-write-file', "write-file", '!fs', 'write-file', str, str),
    xae_def_b_cap('xae-b-write-stdout', "write-stdout", '!io', 'write-stdout', str),
    xae_def_b_cap('xae-b-append-file', "append-file", '!fs', 'append-file', str, str),
    xae_def_b_cap('xae-b-read-line', "read-line", '!io', 'read-line'),
    xae_def_b_cap('xae-b-cli-args', "cli-args", '!io', 'cli-args'),
    xae_def_b('xae-b-format-sexp', "format-sexp", fun xae_format_sexp/1, any),
    xae_def_b('xae-b-format-program', "format-program", fun xae_format_program/1, any),
    xae_def_b_ref('xae-b-vec-ref', "vec-ref", vec, int, len, at),
    xae_def_b_set('xae-b-vec-set', "vec-set", vec, any, len, put),
    xae_def_b('xae-b-vec-len', "vec-len", len, vec),
    xae_def_b('xae-b-vecp', "vecp", vecp, any),
    xae_def_b('xae-b-make-map', "make-map", map),
    xae_def_b('xae-b-map-get', "map-get", get, map, any),
    xae_def_b('xae-b-map-put', "map-put", put, map, any, any),
    xae_def_b('xae-b-map-del', "map-del", del, map, any),
    xae_def_b('xae-b-map-has', "map-has", has, map, any),
    xae_def_b('xae-b-map-len', "map-len", len, map),
    xae_def_b('xae-b-map-keys', "map-keys", 'map-keys', map),
    xae_def_b('xae-b-mapp', "mapp", mapp, any),
    xae_def_b('xae-b-bytes-byte', "bytes-byte", 'bytes-byte', int),
    xae_def_b('xae-b-bytes-u32', "bytes-u32", 'bytes-u32', int),
    xae_def_b('xae-b-bytes-u64', "bytes-u64", 'bytes-u64', int),
    xae_def_b_cap('xae-b-bytes-write-file', "bytes-write-file", '!fs', 'bytes-write-file', str, str, idx),
    xae_def_b_bytes_at('xae-b-bytes-u32-at', "bytes-u32-at", 4, 'bytes-u32-at'),
    xae_def_b_bytes_at('xae-b-bytes-u64-at', "bytes-u64-at", 8, 'bytes-u64-at'),
    xae_def_b('xae-b-fx-add', "fx+", 'fx+', idx, idx),
    xae_def_b('xae-b-fx-mul', "fx*", 'fx*', idx, idx),
    xae_def_b('xae-b-fx-lt', "fx<", 'fx<', idx, idx),
    xae_def_b('xae-b-fx-gt', "fx>", 'fx>', idx, idx),
    xae_def_b('xae-b-fx-le', "fx<=", 'fx<=', idx, idx),
    xae_def_b('xae-b-fx-ge', "fx>=", 'fx>=', idx, idx),
    xae_def_b('xae-b-fx-eq', "fx=", 'fx=', idx, idx),
    xae_def_b('xae-b-fxand', "fxand", fxand, idx, idx),
    xae_def_b('xae-b-fxor', "fxor", fxor, idx, idx),
    xae_def_b('xae-b-fxxor', "fxxor", fxxor, idx, idx),
    xae_def_b('xae-b-fxshl', "fxshl", fxshl, idx, idx),
    xae_def_b('xae-b-fxshr', "fxshr", fxshr, idx, idx),
    xae_def_b_cap('xae-b-self', "self", '!actors', self),
    xae_def_b('xae-b-pidp', "pidp", pidp, any),
    xae_def_b_cap('xae-b-monitor', "monitor", '!actors', monitor, pid),
    xae_def_b_cap('xae-b-sys-argv', "sys-argv", '!io', 'sys-argv'),
    xae_def_b_cap('xae-b-sys-stat', "sys-stat", '!fs-ro', 'sys-stat', str),
    xae_def_b_cap('xae-b-sys-lstat', "sys-lstat", '!fs-ro', 'sys-lstat', str),
    xae_def_b_cap('xae-b-sys-readlink', "sys-readlink", '!fs-ro', 'sys-readlink', str),
    xae_def_b_cap('xae-b-sys-getcwd', "sys-getcwd", '!fs-ro', 'sys-getcwd'),
    xae_def_b_cap('xae-b-sys-mkdir', "sys-mkdir", '!fs', 'sys-mkdir', str),
    xae_def_b_cap('xae-b-sys-rename', "sys-rename", '!fs', 'sys-rename', str, str),
    xae_def_b_cap('xae-b-sys-unlink', "sys-unlink", '!fs', 'sys-unlink', str),
    xae_def_b_cap('xae-b-sys-time-ns', "sys-time-ns", '!io', 'sys-time-ns'),
    xae_def_b_cap('xae-b-sys-readdir', "sys-readdir", '!fs-ro', 'sys-readdir', str),
    xae_def_b('xae-b-futurep', "futurep", fun xae_futurep/1, any),
    xae_def_b('xae-b-bytes-skip-ws', "bytes-skip-ws", 'bytes-skip-ws', str, idx),
    xae_def_b('xae-b-bytes-scan-atom', "bytes-scan-atom", 'bytes-scan-atom', str, idx),
    xae_def_b('xae-b-bytes-find-byte', "bytes-find-byte", 'bytes-find-byte', str, idx, idx),
    xae_def_b_bytes_at('xae-b-bytes-i64-at', "bytes-i64-at", 8, 'bytes-i64-at'),
    xae_def_b('xae-b-slicep', "slicep", slicep, any),
    xae_def_b('xae-b-slice-len', "slice-len", len, slice),
    xae_def_b_ref('xae-b-slice-ref', "slice-ref", slice, int, len, at),
    xae_def_b('xae-b-slice-to-string', "slice-to-string", str, slice),
    xae_def_b('xae-b-slice-to-symbol', "slice-to-symbol", sym, slice),
    xae_def_b('xae-b-map-merge', "map-merge", 'map-merge', map, map),
    xae_def_b('xae-b-f64-vecp', "f64-vecp", 'f64-vecp', any),
    xae_def_b('xae-b-f64-vec-len', "f64-vec-len", 'f64-vec-len', f64vec),
    xae_def_b_ref('xae-b-f64-vec-ref', "f64-vec-ref", f64vec, idx, 'f64-vec-len', 'f64-vec-ref'),
    xae_def_b_set('xae-b-f64-vec-set', "f64-vec-set", f64vec, 'f64num-f64', 'f64-vec-len', 'f64-vec-set'),
    xae_def_b_veclen2('xae-b-f64-vec-dot', "f64-vec-dot", f64vec, 'f64-vec-len', 'f64-vec-dot'),
    xae_def_b_veclen2('xae-b-f64-vec-add', "f64-vec-add", f64vec, 'f64-vec-len', 'f64-vec-add'),
    xae_def_b_veclen2('xae-b-f64-vec-mul', "f64-vec-mul", f64vec, 'f64-vec-len', 'f64-vec-mul'),
    xae_def_b('xae-b-f64-vec-scale', "f64-vec-scale", 'f64-vec-scale', f64vec, f64),
    xae_def_b('xae-b-f64-vec-sum', "f64-vec-sum", 'f64-vec-sum', f64vec),
    xae_def_b('xae-b-i64-vecp', "i64-vecp", 'i64-vecp', any),
    xae_def_b('xae-b-i64-vec-len', "i64-vec-len", 'i64-vec-len', i64vec),
    xae_def_b_ref('xae-b-i64-vec-ref', "i64-vec-ref", i64vec, int, 'i64-vec-len', 'i64-vec-ref'),
    xae_def_b('xae-b-i64-vec-sum', "i64-vec-sum", 'i64-vec-sum', i64vec),
    xae_def_b('xae-b-f32-vecp', "f32-vecp", 'f32-vecp', any),
    xae_def_b('xae-b-f32-vec-len', "f32-vec-len", 'f32-vec-len', f32vec),
    xae_def_b_ref('xae-b-f32-vec-ref', "f32-vec-ref", f32vec, int, 'f32-vec-len', 'f32-vec-ref'),
    xae_def_b_set('xae-b-f32-vec-set', "f32-vec-set", f32vec, f64num, 'f32-vec-len', 'f32-vec-set'),
    xae_def_b_veclen2('xae-b-f32-vec-dot', "f32-vec-dot", f32vec, 'f32-vec-len', 'f32-vec-dot'),
    xae_def_b_veclen2('xae-b-f32-vec-add', "f32-vec-add", f32vec, 'f32-vec-len', 'f32-vec-add'),
    xae_def_b('xae-b-f32-vec-scale', "f32-vec-scale", 'f32-vec-scale', f32vec, f64num),
    xae_def_b('xae-b-f32-vec-sum', "f32-vec-sum", 'f32-vec-sum', f32vec),
    xae_def_b('xae-b-i32-vecp', "i32-vecp", 'i32-vecp', any),
    xae_def_b('xae-b-i32-vec-len', "i32-vec-len", 'i32-vec-len', i32vec),
    xae_def_b_ref('xae-b-i32-vec-ref', "i32-vec-ref", i32vec, int, 'i32-vec-len', 'i32-vec-ref'),
    xae_def_b_set('xae-b-i32-vec-set', "i32-vec-set", i32vec, i32, 'i32-vec-len', 'i32-vec-set'),
    xae_def_b_veclen2('xae-b-i32-vec-add', "i32-vec-add", i32vec, 'i32-vec-len', 'i32-vec-add'),
    xae_def_b('xae-b-i32-vec-sum', "i32-vec-sum", 'i32-vec-sum', i32vec),
    xae_def_b('xae-b-u8-vecp', "u8-vecp", 'u8-vecp', any),
    xae_def_b('xae-b-u8-vec-len', "u8-vec-len", 'u8-vec-len', u8vec),
    xae_def_b_ref('xae-b-u8-vec-ref', "u8-vec-ref", u8vec, int, 'u8-vec-len', 'u8-vec-ref'),
    xae_def_b_set('xae-b-u8-vec-set', "u8-vec-set", u8vec, u8, 'u8-vec-len', 'u8-vec-set'),
    xae_def_b('xae-b-u8-vec-sum', "u8-vec-sum", 'u8-vec-sum', u8vec),
    xae_def_b('xae-b-f64-to-int', "f64->int", 'f64->int', f64num),
    xae_def_b('xae-b-f64-to-str', "f64->str", 'f64->str', f64num),
    xae_def_b('xae-b-f64p', "f64p", f64p, any),
    xae_def_b('xae-b-f64-add', "f64+", 'f64+', f64num, f64num),
    xae_def_b('xae-b-f64-sub', "f64-", 'f64-', f64num, f64num),
    xae_def_b('xae-b-f64-mul', "f64*", 'f64*', f64num, f64num),
    xae_def_b('xae-b-f64-div', "f64/", 'f64/', f64num, f64num),
    xae_def_b('xae-b-f64sqrt', "f64sqrt", f64sqrt, f64num),
    xae_def_b('xae-b-f64-lt', "f64<", 'f64<', f64num, f64num),
    xae_def_b('xae-b-f64-gt', "f64>", 'f64>', f64num, f64num),
    xae_def_b('xae-b-f64-eq', "f64=", 'f64=', f64num, f64num),
    xae_def_b('xae-b-pvec-empty', "pvec-empty", 'pvec-empty'),
    xae_def_b('xae-b-pvecp', "pvecp", pvecp, any),
    xae_def_b('xae-b-pvec-len', "pvec-len", 'pvec-len', pvec),
    xae_def_b_ref('xae-b-pvec-ref', "pvec-ref", pvec, int, 'pvec-len', 'pvec-ref'),
    xae_def_b_set('xae-b-pvec-set', "pvec-set", pvec, any, 'pvec-len', 'pvec-set'),
    xae_def_b('xae-b-pvec-push', "pvec-push", 'pvec-push', pvec, any).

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

